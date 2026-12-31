-- ============================================================================
-- mode_evasive_maneuvers_generic.lua (Slot 19: BOT_MODE_EVASIVE_MANEUVERS)
-- Safe Lua implementation of CDOTA_BotMode_EvasiveManeuvers:
--   * evadeType = 0: Bloodseeker Rupture -> stop moving immediately
--   * evadeType = 1: Persistent ground AOE debuffs -> 12-angle passable exit vector (320..600u)
--     (NOTE: NEVER call GetAvoidanceZones() in Bot VM Lua! Verified in Dota 2 7.42 server.dll
--      @ 0x2c4eb30 -> 0x2c12c71: GetAvoidanceZones omits a NULL check on resolved caster handle
--      before `lea rcx, [rax+0xae0]`, causing an instant 0xC0000005 crash reading 0x00000b08
--      whenever any avoidance zone has a NULL/expired caster!)
--   * evadeType = 2: Incoming Enemy Linear Projectiles -> perpendicular normal side-step
--     (Verified NULL-safe in 7.42 server.dll @ 0x2c51271: `test rsi, rsi; jz +0x10`.)
-- ============================================================================

local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local evadeType = -1 -- 0 = rupture, 1 = aoe zone, 2 = linear projectile
local dodgeTargetLoc = nil
local zoneHoldUntil = -90
local zoneHoldLoc = nil

local _cachedEvadeBounds = nil
local function GetSafeEvadeBounds()
	if _cachedEvadeBounds ~= nil then
		return _cachedEvadeBounds
	end
	if type(GetWorldBounds) == 'function' then
		local ok, b1, b2, b3, b4 = pcall(GetWorldBounds)
		if ok then
			local minX, minY, maxX, maxY
			if type(b1) == 'table' then
				minX, minY, maxX, maxY = b1[1], b1[2], b1[3], b1[4]
			elseif type(b1) == 'number' and type(b2) == 'number' and type(b3) == 'number' and type(b4) == 'number' then
				minX, minY, maxX, maxY = b1, b2, b3, b4
			end
			if type(minX) == 'number' and type(minY) == 'number'
			and type(maxX) == 'number' and type(maxY) == 'number'
			and maxX > minX + 4000 and maxY > minY + 4000 then
				_cachedEvadeBounds = { minX + 64, minY + 64, maxX - 64, maxY - 64 }
				return _cachedEvadeBounds
			end
		end
	end
	_cachedEvadeBounds = { -8450, -8450, 8450, 8450 }
	return _cachedEvadeBounds
end

local function ClampToMap(v)
	if v == nil then return nil end
	local b = GetSafeEvadeBounds()
	local x = math.max(b[1], math.min(b[3], v.x))
	local y = math.max(b[2], math.min(b[4], v.y))
	return Vector(x, y, v.z or 128)
end

local ANGLES_RAD = {
	0,
	math.rad(30), math.rad(-30),
	math.rad(60), math.rad(-60),
	math.rad(90), math.rad(-90),
	math.rad(120), math.rad(-120),
	math.rad(150), math.rad(-150),
	math.pi,
}

local function Rotate2D(dx, dy, rad)
	local c = math.cos(rad)
	local s = math.sin(rad)
	return dx * c - dy * s, dx * s + dy * c
end

local function FindSafeExitFromZone(botLoc, center, radius)
	local dx = botLoc.x - center.x
	local dy = botLoc.y - center.y
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1.0 then
		local f = J.GetTeamFountain()
		if f ~= nil then
			dx = f.x - botLoc.x
			dy = f.y - botLoc.y
			len = math.sqrt(dx * dx + dy * dy)
		end
		if len < 1.0 then dx, dy, len = 1, 0, 1 end
	end
	dx, dy = dx / len, dy / len

	local fountain = J.GetTeamFountain()
	local bestPt = nil
	local bestScore = -999999

	for _, stepDist in ipairs({ 600, 450, 320 }) do
		for _, ang in ipairs(ANGLES_RAD) do
			local rx, ry = Rotate2D(dx, dy, ang)
			local cand = ClampToMap(Vector(botLoc.x + rx * stepDist, botLoc.y + ry * stepDist, botLoc.z))
			if IsLocationPassable(cand) then
				local dCenter = J.GetDistance(cand, center)
				if dCenter > radius + 140 then
					local enemiesNear = #J.GetEnemiesNearLoc(cand, 700)
					local fountainBonus = fountain ~= nil and (-J.GetDistance(cand, fountain) / 12000) or 0
					local score = dCenter - enemiesNear * 450 + fountainBonus * 100
					if score > bestScore then
						bestScore = score
						bestPt = cand
					end
				end
			end
		end
		if bestPt ~= nil then return bestPt end
	end
	return ClampToMap(J.VectorAway(botLoc, center, math.max(400, radius + 140)))
end

local function EvaluateLinearProjectileDodge(botLoc)
	if GetLinearProjectiles == nil then return 0, nil end
	local myTeam = GetTeam()
	local projs = GetLinearProjectiles()
	if projs == nil then return 0, nil end

	for _, p in pairs(projs) do
		if p ~= nil and p.location ~= nil and p.velocity ~= nil then
			local isEnemyProj = true
			if p.playerid ~= nil and GetTeamForPlayer ~= nil then
				isEnemyProj = (GetTeamForPlayer(p.playerid) ~= myTeam)
			end
			if isEnemyProj then
				local vx, vy = p.velocity.x or 0, p.velocity.y or 0
				local speed = math.sqrt(vx * vx + vy * vy)
				if speed > 80 then
					local ux, uy = vx / speed, vy / speed
					local rx = botLoc.x - p.location.x
					local ry = botLoc.y - p.location.y
					local along = rx * ux + ry * uy
					if along > 0 and along < speed * 2.0 then
						local tImpact = along / speed
						if tImpact >= 0.08 and tImpact <= 1.8 then
							-- Signed perpendicular distance to ray
							local perp = rx * (-uy) + ry * ux
							local hitWidth = (p.radius or 100) + 95
							if math.abs(perp) < hitWidth then
								local sign = (perp >= 0) and 1 or -1
								local nx, ny = -uy * sign, ux * sign
								for _, step in ipairs({ 320, 480, 620 }) do
									local cand = ClampToMap(Vector(botLoc.x + nx * step, botLoc.y + ny * step, botLoc.z))
									if IsLocationPassable(cand) then
										return 0.88, cand
									end
								end
								-- Fallback opposite side if blocked by cliff/trees
								for _, step in ipairs({ 320, 480 }) do
									local cand = ClampToMap(Vector(botLoc.x - nx * step, botLoc.y - ny * step, botLoc.z))
									if IsLocationPassable(cand) then
										return 0.84, cand
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return 0, nil
end

local GROUND_AOE_DEBUFFS = {
	'modifier_jakiro_macropyre_burn',
	'modifier_alchemist_acid_spray',
	'modifier_sniper_shrapnel_slow',
	'modifier_enigma_midnight_pulse',
	'modifier_underlord_firestorm_burn',
	'modifier_viper_nethertoxin',
	'modifier_disruptor_static_storm',
	'modifier_warlock_upheaval',
	'modifier_sandking_sand_storm_slow',
	'modifier_ancient_apparition_ice_vortex',
}

local function HasGroundAoeDebuff()
	for i = 1, #GROUND_AOE_DEBUFFS do
		if bot:HasModifier(GROUND_AOE_DEBUFFS[i]) then
			return true
		end
	end
	return false
end

function GetDesire()
	if not bot:IsAlive() or bot:IsInvulnerable() or bot:IsIllusion() or bot:IsMagicImmune() then
		evadeType = -1
		dodgeTargetLoc = nil
		zoneHoldLoc = nil
		zoneHoldUntil = -90
		return BOT_MODE_DESIRE_NONE
	end

	local prevEvadeType = evadeType
	local bestDesire = 0
	evadeType = -1
	dodgeTargetLoc = nil
	local botLoc = bot:GetLocation()

	-- 1. evadeType = 0: Bloodseeker Rupture -> stop moving!
	if bot:HasModifier('modifier_bloodseeker_rupture') and not bot:HasModifier('modifier_fountain_aura_buff') then
		local rupDesire = Clamp(J.GetHP(bot), 0.40, 0.90)
		if rupDesire > bestDesire then
			bestDesire = rupDesire
			evadeType = 0
			dodgeTargetLoc = botLoc
		end
	end

	-- 2. evadeType = 1: Crash-safe stationary ground AOE evasion (via bot debuffs, NEVER GetAvoidanceZones()).
	-- Mode-independent teamfight cap: during ANY post-laning clash (>=2 allies or >=2 enemies), NEVER let
	-- EVAD override ATK(0.95), DEFEND(0.90-0.96), ROAM(0.90-0.95), or RET(0.85+) — even when <45% HP!
	local now = DotaTime()
	local botHp = J.GetHP(bot)
	local actMode = bot:GetActiveMode()
	local nearAlliesE = #(bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE) or {})
	local nearEnemiesE = #(bot:GetNearbyHeroes(1400, true, BOT_MODE_NONE) or {})
	local bInTeamFight = (not J.IsInLaningPhase()) and (nearAlliesE >= 2 or nearEnemiesE >= 2)
	local wasEvadingZone = (actMode == BOT_MODE_EVASIVE_MANEUVERS and prevEvadeType == 1)
	local insideAnyZone = HasGroundAoeDebuff()
		and (botHp < 0.88 or bot:WasRecentlyDamagedByAnyHero(1.5))
	if insideAnyZone then
		local zDesire = bInTeamFight and ((botHp < 0.45) and 0.55 or 0.72) or 0.87
		if zDesire > bestDesire then
			bestDesire = zDesire
			evadeType = 1
			if wasEvadingZone and zoneHoldLoc ~= nil and J.GetDistance(botLoc, zoneHoldLoc) > 100 then
				dodgeTargetLoc = zoneHoldLoc
			else
				local enemies = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE) or {}
				local hazardCenter = (enemies[1] ~= nil and J.IsValidHero(enemies[1])) and enemies[1]:GetLocation() or botLoc
				dodgeTargetLoc = FindSafeExitFromZone(botLoc, hazardCenter, 280)
				zoneHoldLoc = dodgeTargetLoc
			end
			zoneHoldUntil = now + 0.45
		end
	elseif wasEvadingZone and not bInTeamFight and zoneHoldLoc ~= nil and now < zoneHoldUntil and J.GetDistance(botLoc, zoneHoldLoc) > 100 then
		if 0.82 > bestDesire then
			bestDesire = 0.82
			evadeType = 1
			dodgeTargetLoc = zoneHoldLoc
		end
	else
		zoneHoldLoc = nil
		zoneHoldUntil = -90
	end

	-- 3. evadeType = 2: Incoming enemy linear skillshot projectiles (Hook, Arrow, Powershot, Wave, etc.)
	local pDesire, pLoc = EvaluateLinearProjectileDodge(botLoc)
	if pDesire > 0 and bInTeamFight then
		pDesire = math.min(pDesire, (botHp < 0.45) and 0.55 or 0.72)
	end
	if pDesire > bestDesire and pLoc ~= nil then
		bestDesire = pDesire
		evadeType = 2
		dodgeTargetLoc = pLoc
	end

	return bestDesire
end

function OnStart()
end

function OnEnd()
	evadeType = -1
	dodgeTargetLoc = nil
	zoneHoldLoc = nil
	zoneHoldUntil = -90
end

function Think()
	if not bot:IsAlive() or J.CanNotUseActionExceptQueue(bot) then return end

	if evadeType == 0 then
		bot:Action_ClearActions(true)
		return
	end

	if dodgeTargetLoc ~= nil then
		if evadeType == 2 and bot.Action_MoveDirectly ~= nil then
			bot:Action_MoveDirectly(dodgeTargetLoc)
		else
			bot:Action_MoveToLocation(dodgeTargetLoc)
		end
	end
end
