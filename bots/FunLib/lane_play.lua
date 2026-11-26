-- Laning for every position.
--
-- Harass (all positions): short "fight windows" (bot.forceFightUntil, read by
-- J.IsGoingOnSomeone) so hero files cast their spells on the lane enemy.
-- Supports trade freely and go for the enemy support first, then the core once
-- the support is gone. Cores only harass when no last hit is pending.
--
-- Support lane Think (pos 4/5, replaces the default laning Think for them):
-- right-click harass, deny, no last hits while a core ally is near, stay out
-- of enemy tower range, and pull the next wave into our camp when our wave
-- is about to crash into the enemy tower.

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Objectives = require(GetScriptDirectory()..'/FunLib/objectives')
local okER, EnemyRoles = pcall(require, GetScriptDirectory()..'/FunLib/enemy_role_estimation')
if not okER then EnemyRoles = nil end

local X = {}

-- The bot's lane. Heroes with the replacement laning logic (Hoodwink, Elder
-- Titan, Dark Willow, IO, Marci...) get theirs from it: the engine's lane
-- assignment isn't reliable for them.
function X.Lane(bot)
	if bot._laneSwap and DotaTime() < bot._laneSwap.untilT then return bot._laneSwap.lane end
	if bot._laneOverrideFn then
		local ok, lane = pcall(bot._laneOverrideFn)
		if ok and lane then return lane end
	end
	return bot:GetAssignedLane()
end


local HARASS_TIME = 1.5
local SUPPORT_HARASS_TIME = 2.5  -- supports keep hitting the enemy core
local SUPPORT_HARASS_GAP = 0.8
local CORE_HARASS_GAP = 3.0
local LANING_END = 10 * 60
local PULL_FROM, PULL_UNTIL = 2 * 60, 10 * 60
local PULL_GAP = 50
local PULL_TIMEOUT = 40

local TIER1 = { [LANE_TOP] = TOWER_TOP_1, [LANE_MID] = TOWER_MID_1, [LANE_BOT] = TOWER_BOT_1 }

local function Log(bot, msg) print('[Lane] '..bot:GetUnitName()..': '..msg) end
local function Dist(a, b) return (a - b):Length2D() end
local function Hull(u)
	local ok, r = pcall(function() return u:GetBoundingRadius() end)
	return (ok and r) or 24
end

local function RealHeroes(enemy, loc, radius)
	local list = {}
	for _, h in pairs(GetUnitList(enemy and UNIT_LIST_ENEMY_HEROES or UNIT_LIST_ALLIED_HEROES)) do
		if J.IsValidHero(h) and not h:IsIllusion() and not J.IsSuspiciousIllusion(h) and Dist(h:GetLocation(), loc) <= radius then
			table.insert(list, h)
		end
	end
	return list
end

local function EnemyTowerNear(loc, radius)
	for _, id in pairs(TIER1) do
		local t = GetTower(GetOpposingTeam(), id)
		if t and Dist(t:GetLocation(), loc) < radius then return t end
	end
	for _, id in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 }) do
		local t = GetTower(GetOpposingTeam(), id)
		if t and Dist(t:GetLocation(), loc) < radius then return t end
	end
	return nil
end

-- Their tower is busy with our creeps: it shoots one of ours and two of
-- ours stand in its range (or one healthy one). Then its range is safe for
-- last hits and for hitting the tower itself - not for hitting a hero, which
-- turns it on us. Dragon Knight left every creep under their T1 to it and
-- never hit the tower while our wave tanked it (9105606782).
local function TowerTanked(tw)
	if not tw then return false end
	local okT, tgt = pcall(function() return tw:GetAttackTarget() end)
	if not okT or not tgt or tgt:IsNull() then return false end
	local okH, isHero = pcall(function() return tgt:IsHero() end)
	if not okH or isHero or tgt:GetTeam() ~= GetTeam() then return false end
	local n, strong = 0, false
	for _, c in pairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}) do
		if c and not c:IsNull() and c:IsAlive() and Dist(c:GetLocation(), tw:GetLocation()) < 750 then
			n = n + 1
			if J.GetHP(c) > 0.5 then strong = true end
		end
	end
	return n >= 2 or (n == 1 and strong)
end
-- EnemyTowerNear, but a tower busy with our creeps doesn't count.
local function UnsafeTowerNear(loc, radius)
	local tw = EnemyTowerNear(loc, radius)
	if tw and TowerTanked(tw) then return nil end
	return tw
end

local function IsSupport(bot) return J.GetPosition(bot) >= 4 end

local function EnemyPos(h)
	if not EnemyRoles then return nil end
	local ok, p = pcall(EnemyRoles.GetEnemyPosition, h:GetPlayerID())
	return ok and p or nil
end

local function LastHitPending(bot)
	local dmg = bot:GetAttackDamage()
	for _, c in pairs(bot:GetNearbyLaneCreeps(bot:GetAttackRange() + 250, true)) do
		if J.IsValid(c) and c:GetHealth() < dmg * 1.4 then return true end
	end
	return false
end

local function CoreAllyNear(bot, radius)
	for _, a in ipairs(RealHeroes(false, bot:GetLocation(), radius)) do
		if a ~= bot and J.GetPosition(a) <= 3 then return true end
	end
	return false
end

--------------------------------------------------------------------------------
-- Harass
--------------------------------------------------------------------------------

-- An enemy hero healing on a Salve, Clarity or Bottle: any damage cancels
-- it, a hit is worth more than usual (the bots never broke one).
local REGEN_MODS = { 'modifier_flask_healing', 'modifier_clarity_potion', 'modifier_bottle_regeneration' }
local function IsBreakableRegen(e)
	for _, m in ipairs(REGEN_MODS) do
		local ok, has = pcall(function() return e:HasModifier(m) end)
		if ok and has then return true end
	end
	return false
end
X.IsBreakableRegen = IsBreakableRegen

local function PickHarassTarget(bot)
	local myLoc = bot:GetLocation()
	local reach = math.max(bot:GetAttackRange() + 300, 750)
	local list = {}
	for _, e in ipairs(RealHeroes(true, myLoc, reach)) do
		if J.CanBeAttacked(e) and not EnemyTowerNear(e:GetLocation(), 750) then table.insert(list, e) end
	end
	if #list == 0 then return nil end
	-- Healing on a consumable: break it first.
	for _, e in ipairs(list) do
		if IsBreakableRegen(e) then return e end
	end
	if IsSupport(bot) then
		-- The enemy core first (deny its farm), the lowest HP one if several;
		-- their support when no core is in reach.
		local best, low = nil, math.huge
		for _, e in ipairs(list) do
			local p = EnemyPos(e)
			if (not p or p <= 3) and e:GetHealth() < low then best, low = e, e:GetHealth() end
		end
		if best then return best end
	end
	table.sort(list, function(a, b) return Dist(a:GetLocation(), myLoc) < Dist(b:GetLocation(), myLoc) end)
	return list[1]
end

-- Share of our HP the enemies around could take in ~2 s (their tower too).
function X.TradeRisk(bot, enemies)
	-- The exchange decides first: when they can't kill us within 4 s, or we
	-- kill first, there's nothing to fear (WK wouldn't walk up to his creeps
	-- next to a Legion Commander who was no threat to him).
	-- Alone against two: the exchange isn't the measure, their harass is
	-- (Viper alone at the top vs Gyrocopter and Disruptor walked up at full
	-- HP - "they kill us in 4+ s" - and died at 0:54 and 1:22, bot vs bot
	-- 9105159777).
	local alone = #enemies >= 2 and #RealHeroes(false, bot:GetLocation(), 1200) <= 1
	if Objectives and Objectives.Combat and #enemies > 0 and not alone then
		local c = Objectives.Combat(bot)
		if c and (c.ttkThem > 4 or c.ttkUs <= c.ttkThem) then return 0 end
	end
	local dmg = 0
	for _, e in ipairs(enemies) do
		local ok, d = pcall(function() return e:GetEstimatedDamageToTarget(true, bot, 2.0, DAMAGE_TYPE_ALL) end)
		if ok and d then dmg = dmg + d end
	end
	if UnsafeTowerNear(bot:GetLocation(), 850) then dmg = dmg + 300 end
	local r = dmg / math.max(1, bot:GetHealth())
	-- Alone vs two: back from the wave, in only for a creep about to die.
	if alone then r = math.max(r, 0.65) end
	return r
end

-- Called from mode_laning_generic.GetDesire every frame.
function X.Harass(bot)
	if bot:GetActiveMode() ~= BOT_MODE_LANING then return end
	local t = DotaTime()
	if t < 0 or t > LANING_END then return end
	if (bot.forceFightUntil or -math.huge) > t then return end
	if bot._pull then return end
	-- An enemy in reach healing on a Salve/Clarity/Bottle: one hit cancels it
	-- - now, whatever the harass gap (not under their tower, not into two).
	if J.GetHP(bot) > 0.35 and not EnemyTowerNear(bot:GetLocation(), 850) then
		local reach = bot:GetAttackRange() + 250
		for _, e in ipairs(RealHeroes(true, bot:GetLocation(), reach)) do
			if IsBreakableRegen(e) and J.CanBeAttacked(e) and not EnemyTowerNear(e:GetLocation(), 750)
			and #RealHeroes(true, bot:GetLocation(), 1200) <= #RealHeroes(false, bot:GetLocation(), 1200) + 1 then
				if t - (bot._breakLogT or -math.huge) > 20 then
					bot._breakLogT = t
					Log(bot, 'breaks '..e:GetUnitName()..'\'s regen')
				end
				bot.forceFightUntil = t + 1.0
				bot._harassNext = t + 1.0 + CORE_HARASS_GAP
				bot._harassTarget = e
				bot:SetTarget(e)
				return
			end
		end
	end
	if (bot._harassNext or -math.huge) > t then return end

	local support = IsSupport(bot)
	if J.GetHP(bot) < (support and 0.4 or 0.5) then return end
	if EnemyTowerNear(bot:GetLocation(), 850) then return end
	if not support and LastHitPending(bot) then return end
	-- Hitting a hero pulls the enemy creeps: not into a full wave when hurt.
	if #bot:GetNearbyLaneCreeps(500, true) > 2 and J.GetHP(bot) < 0.7 then return end
	-- Not alone into two.
	local enemies = RealHeroes(true, bot:GetLocation(), 1200)
	local allies = RealHeroes(false, bot:GetLocation(), 1200)
	if #enemies > #allies + 1 then return end

	local target = PickHarassTarget(bot)
	if not target then return end
	if not support and J.GetHP(target) > J.GetHP(bot) + 0.15 then return end
	-- A melee core walks into their wave to hit a hero: not with 2+ of their
	-- creeps by the target (they all turn on us; Riki and Spectre lost half
	-- their HP in the first minute, bot vs bot 9105279794).
	if not support and bot:GetAttackRange() < 350 then
		local n = 0
		for _, c in pairs(bot:GetNearbyLaneCreeps(1200, true)) do
			if J.IsValid(c) and GetUnitToUnitDistance(c, target) < 500 then n = n + 1 end
		end
		if n >= 2 then return end
	end
	-- Not into a trade we'd lose: a harass is a short trade, so what counts is
	-- the enemies' burst over ~2 s (the 4 s all-in estimate made supports
	-- skip almost every trade at low levels).
	if X.TradeRisk(bot, enemies) > (support and 0.75 or 0.6) then return end

	local window = support and SUPPORT_HARASS_TIME or HARASS_TIME
	bot.forceFightUntil = t + window
	bot._harassNext = t + window + (support and SUPPORT_HARASS_GAP or CORE_HARASS_GAP)
	bot._harassTarget = target
	bot:SetTarget(target)
end

--------------------------------------------------------------------------------
-- Pulls
--------------------------------------------------------------------------------

local function PullCamp(bot)
	if bot._pullCamp ~= nil then return bot._pullCamp or nil end
	bot._pullCamp = false
	local lane = X.Lane(bot)
	local tower = TIER1[lane] and GetTower(GetTeam(), TIER1[lane])
	if not tower or lane == LANE_MID then return nil end
	local best, bestDist = nil, 3000
	for _, camp in pairs(GetNeutralSpawners and GetNeutralSpawners() or {}) do
		if camp and camp.location and camp.team == GetTeam() and camp.type ~= 'ancient' then
			local d = Dist(camp.location, tower:GetLocation())
			if d < bestDist then best, bestDist = camp, d end
		end
	end
	if best then
		bot._pullCamp = best
		Log(bot, string.format('pull camp (%s) at (%d, %d)', tostring(best.type), best.location.x, best.location.y))
	end
	return best
end

local function ShouldPull(bot)
	local t = DotaTime()
	if t < PULL_FROM or t > PULL_UNTIL then return false end
	if t < (bot._pullNext or 0) then return false end
	-- Two failed pulls: stay with the core (Undying failed 7 of 7, up to 40 s
	-- each, Spectre alone against Batrider and Wraith King: 1 last hit by
	-- 3:00, 24 by 10:00, bot vs bot 9105159777).
	if (bot._pullFails or 0) >= 2 then return false end
	local pos, lane = J.GetPosition(bot), X.Lane(bot)
	local safe = GetTeam() == TEAM_RADIANT and LANE_BOT or LANE_TOP
	if not ((pos == 5 and lane == safe) or (pos == 4 and lane ~= safe and lane ~= LANE_MID)) then return false end
	if J.GetHP(bot) < 0.5 then return false end
	local camp = PullCamp(bot)
	if not camp then return false end

	-- Our wave is about to crash into the enemy tower; never when the
	-- creeps already fight under our own tower.
	local front = GetLaneFrontLocation(GetTeam(), lane, 0)
	local enemyT1 = GetTower(GetOpposingTeam(), TIER1[lane])
	local ownT1 = GetTower(GetTeam(), TIER1[lane])
	if not enemyT1 then return false end
	if ownT1 and Dist(front, ownT1:GetLocation()) < 1300 then return false end
	if Dist(front, enemyT1:GetLocation()) > 1700 then return false end
	if #RealHeroes(true, camp.location, 1200) > 0 then return false end
	-- Not with two enemy heroes at our core: leaving makes it a 1 v 2.
	for _, a in ipairs(RealHeroes(false, bot:GetLocation(), 2500)) do
		if a ~= bot and J.GetPosition(a) <= 3 and #RealHeroes(true, a:GetLocation(), 1400) >= 2 then return false end
	end
	return true
end

local function NearestOwnLaneCreep(bot, radius)
	local best, bd = nil, math.huge
	for _, c in pairs(bot:GetNearbyLaneCreeps(radius, false)) do
		if J.IsValid(c) then
			local d = GetUnitToUnitDistance(bot, c)
			if d < bd then best, bd = c, d end
		end
	end
	return best
end

local function EndPull(bot, why)
	if why then Log(bot, 'pull: '..why) end
	if why == 'done' then bot._pullFails = 0
	elseif why == 'enemies, aborted' or why == 'timeout' or why == 'camp is empty' or why == 'no wave to pull into' then
		bot._pullFails = (bot._pullFails or 0) + 1
	end
	bot._pull = nil
	bot._pullNext = DotaTime() + PULL_GAP
end

-- Returns true when it issued an action.
local function ThinkPull(bot)
	local P = bot._pull
	local t = DotaTime()
	if #RealHeroes(true, bot:GetLocation(), 900) > 0 or J.GetHP(bot) < 0.4 then EndPull(bot, 'enemies, aborted') return false end
	if t > P.startT + PULL_TIMEOUT then EndPull(bot, 'timeout') return false end
	local campLoc = P.camp.location

	if P.state == 'go' then
		if GetUnitToLocationDistance(bot, campLoc) > 450 then
			bot:Action_MoveToLocation(campLoc)
			return true
		end
		P.state = 'wait'
	end

	if P.state == 'wait' then
		local neutrals = bot:GetNearbyNeutralCreeps(900)
		if #neutrals == 0 and GetUnitToLocationDistance(bot, campLoc) < 500 then EndPull(bot, 'camp is empty') return false end
		-- Hit the camp when our next wave walks by it (the camp follows us into
		-- the wave); timings by the clock broke when the map changed.
		local wave = NearestOwnLaneCreep(bot, 1600)
		if #neutrals > 0 and wave and Dist(wave:GetLocation(), campLoc) < 1400 then
			P.state = 'aggro'
			P.aggroT = t
			P.neutral = neutrals[1]
			Log(bot, 'pulling the camp into our wave')
		else
			-- Wait out of the camp's aggro range, on the side of our lane.
			local tower = GetTower(GetTeam(), TIER1[X.Lane(bot)])
			local side = (tower and tower:GetLocation() or J.GetTeamFountain()) - campLoc
			if side:Length2D() < 1 then side = Vector(1, 0, 0) end
			local spot = campLoc + side:Normalized() * 450
			if GetUnitToLocationDistance(bot, spot) > 80 then bot:Action_MoveToLocation(spot) end
			return true
		end
	end

	if P.state == 'aggro' then
		local n = P.neutral
		if J.IsValid(n) and t < P.aggroT + 1.5 and not n:WasRecentlyDamagedByHero(bot, 1.0) then
			bot:Action_AttackUnit(n, true)
			return true
		end
		P.state = 'drag'
		P.dragT = t
	end

	if P.state == 'drag' then
		local creep = NearestOwnLaneCreep(bot, 1600)
		if creep then
			-- Neutrals reached our creeps: they fight, the wave is pulled.
			for _, n in pairs(bot:GetNearbyNeutralCreeps(900)) do
				if J.IsValid(n) and GetUnitToUnitDistance(n, creep) < 300 then EndPull(bot, 'done') return false end
			end
			bot:Action_MoveToLocation(creep:GetLocation())
			return true
		end
		if t > P.dragT + 6 then EndPull(bot, 'no wave to pull into') return false end
		local tower = GetTower(GetTeam(), TIER1[X.Lane(bot)])
		bot:Action_MoveToLocation(tower and tower:GetLocation() or J.GetTeamFountain())
		return true
	end
	return false
end

--------------------------------------------------------------------------------
-- Support lane Think
--------------------------------------------------------------------------------

function X.UseSupportThink(bot)
	return IsSupport(bot) and X.Lane(bot) ~= LANE_MID
end

local function BestDeny(bot)
	local dmg = bot:GetAttackDamage()
	for _, c in pairs(bot:GetNearbyLaneCreeps(bot:GetAttackRange() + 300, false)) do
		if J.IsValid(c) and J.GetHP(c) < 0.5 and c:GetHealth() <= dmg and J.CanBeAttacked(c) then return c end
	end
	return nil
end

local function BestLastHit(bot)
	local dmg = bot:GetAttackDamage()
	for _, c in pairs(bot:GetNearbyLaneCreeps(bot:GetAttackRange() + 300, true)) do
		if J.IsValid(c) and J.CanBeAttacked(c)
		and J.WillKillTarget(c, dmg, DAMAGE_TYPE_PHYSICAL, J.GetAttackProDelayTime(bot, c)) then
			return c
		end
	end
	return nil
end

-- Is an allied core (pos 1-3) of this lane alive and in it (within 2500 of
-- the bot, or of our wave)?
function X.LaneCoreHere(bot)
	local lane = X.Lane(bot)
	local front = GetLaneFrontLocation(GetTeam(), lane, 0)
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m and m ~= bot and m:IsAlive() and J.GetPosition(m) <= 3 and m:GetAssignedLane() == lane
		and (GetUnitToUnitDistance(m, bot) < 2500 or GetUnitToLocationDistance(m, front) < 2500) then
			return true
		end
	end
	return false
end

-- Hold a spot without auto-attacking: an idle hero hits the creeps around
-- it (taking the core's last hits and pushing the lane), so keep stepping
-- around the spot instead of standing still.
function X.StandAt(bot, loc)
	if GetUnitToLocationDistance(bot, loc) > 150 then
		bot:Action_MoveToLocation(loc)
	else
		bot:Action_MoveToLocation(loc + RandomVector(80))
	end
end

function X.SupportThink(bot)
	if J.CanNotUseAction(bot) then return end
	local t = DotaTime()
	local lane = X.Lane(bot)

	-- Pull.
	if not bot._pull and ShouldPull(bot) then
		bot._pull = { camp = PullCamp(bot), state = 'go', startT = t }
		Log(bot, 'wave is at the enemy tower, going to pull')
	end
	if bot._pull and ThinkPull(bot) then return end

	-- Our core is dead or away from the lane: play the lane as the core does
	-- (last hits next to the wave, harass), instead of waiting at the tower.
	if not X.LaneCoreHere(bot) and J.GetHP(bot) > 0.4 then
		X.CoreThink(bot)
		return
	end

	-- Our core is being hit by an enemy hero: on that hero (right clicks;
	-- the spells come from the hero file through the target), when the
	-- fight there isn't lost. Crystal Maiden cast nothing on a Pudge killing
	-- her Gyrocopter (9105594922).
	do
		local core
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m and m ~= bot and m:IsAlive() and J.GetPosition(m) <= 3 and GetUnitToUnitDistance(m, bot) < 1400 then core = m break end
		end
		if core and core:WasRecentlyDamagedByAnyHero(2.0) and J.GetHP(bot) > 0.3 then
			local attacker, ad
			for _, e in ipairs(RealHeroes(true, core:GetLocation(), 900)) do
				if core:WasRecentlyDamagedByHero(e, 2.0) and J.CanBeAttacked(e) and not EnemyTowerNear(e:GetLocation(), 700) then
					local d = GetUnitToUnitDistance(bot, e)
					if not ad or d < ad then attacker, ad = e, d end
				end
			end
			local okF, ratio = true, 1
			if attacker and Objectives.FightAt then okF, ratio = pcall(Objectives.FightAt, attacker:GetLocation(), bot) end
			if attacker and ad < bot:GetAttackRange() + 700 and (not okF or (ratio or 0) >= 0.6) then
				if t - (bot._saveLogT or -math.huge) > 10 then
					bot._saveLogT = t
					Log(bot, 'helps '..core:GetUnitName()..' against '..attacker:GetUnitName())
				end
				bot.forceFightUntil = t + 2.0
				bot._harassTarget = attacker
				bot:SetTarget(attacker)
				bot:Action_AttackUnit(attacker, true)
				return
			end
		end
	end

	-- Harass window: right-click the target (spells come from the hero file).
	local target = bot._harassTarget
	if (bot.forceFightUntil or -math.huge) > t and J.IsValidHero(target) and J.CanBeAttacked(target)
	and GetUnitToUnitDistance(bot, target) < bot:GetAttackRange() + 600
	and not EnemyTowerNear(target:GetLocation(), 750) then
		bot:Action_AttackUnit(target, true)
		return
	end

	-- Out of enemy tower range.
	local tower = EnemyTowerNear(bot:GetLocation(), 800)
	if tower then
		bot:Action_MoveToLocation(bot:GetLocation() + (bot:GetLocation() - tower:GetLocation()):Normalized() * 300)
		return
	end

	local deny = BestDeny(bot)
	if deny then
		bot:Action_AttackUnit(deny, true)
		return
	end

	-- Last hits belong to the core while it's in the lane.
	if not X.LaneCoreHere(bot) then
		local lh = BestLastHit(bot)
		if lh then
			bot:Action_AttackUnit(lh, true)
			return
		end
	end

	-- Zone the enemy core: stand at our attack range from it (on our side)
	-- when the trade is safe, so every last hit it goes for costs it HP.
	local enemies = RealHeroes(true, bot:GetLocation(), 1600)
	local core
	for _, e in ipairs(enemies) do
		local p = EnemyPos(e)
		if (not p or p <= 3) and not EnemyTowerNear(e:GetLocation(), 800) then core = e break end
	end
	if core and J.GetHP(bot) > 0.45 and X.TradeRisk(bot, enemies) < 0.5 then
		local away = (bot:GetLocation() - core:GetLocation())
		if away:Length2D() < 1 then away = Vector(1, 0, 0) end
		local spot = core:GetLocation() + away:Normalized() * (bot:GetAttackRange() + 30)
		X.StandAt(bot, spot)
		return
	end

	-- Stand a little behind our wave, between it and the enemy heroes.
	local range = math.max(bot:GetAttackRange(), 300)
	local back = #enemies > 0 and -(range + 100) or -250
	local loc = GetLaneFrontLocation(GetTeam(), lane, back)
	local enemyFront = GetLaneFrontLocation(GetOpposingTeam(), lane, back)
	if GetLaneFrontAmount(GetOpposingTeam(), lane, false) < GetLaneFrontAmount(GetTeam(), lane, false) then
		loc = enemyFront
	end
	X.StandAt(bot, loc)
end

--------------------------------------------------------------------------------
-- Melee core lane Think (pos 1/3 melee): the default laning kept melee cores
-- too far from the creeps to last hit.
--------------------------------------------------------------------------------

-- Every core in its lane (pos 1-3, melee and ranged, mid too). It was melee
-- pos 1/3 only, and the ranged cores and mids last hit with the engine's
-- laning: at 10:00 Luna and Invoker had 13 last hits each (a human carry in
-- the same game 56).
function X.UseCoreThink(bot)
	local pos = J.GetPosition(bot)
	return pos >= 1 and pos <= 3
end

-- Time to turn to face `u` (about 0.17 s for a half turn at a common turn
-- rate); the attack can't start before it.
function X.TurnTime(bot, u)
	local ok, facing = pcall(function() return bot:GetFacing() end)
	if not ok or not facing then return 0 end
	local v = u:GetLocation() - bot:GetLocation()
	local want = math.deg(math.atan2(v.y, v.x))
	local diff = math.abs(((want - facing) + 540) % 360 - 180)
	return diff / 180 * 0.17
end

-- Last-hit accounting: creeps we swung at for a last hit against last hits
-- we actually got, printed once a minute ("[Diag] X last hits: ...").
function X.NoteLastHitTry(bot, c, dmg, delay)
	bot._lhTried = bot._lhTried or {}
	bot._lhTried[c] = true
	-- The swing, to check in 1.5 s whether we got it.
	bot._lhSwings = bot._lhSwings or {}
	if not bot._lhSwings[c] then
		local lh = 0
		pcall(function() lh = bot:GetLastHits() end)
		local incoming = 0
		pcall(function() incoming = J.GetTotalAttackWillRealDamage(c, delay or 0) end)
		local real, name = dmg or 0, '?'
		pcall(function() real = c:GetActualIncomingDamage(dmg or 0, DAMAGE_TYPE_PHYSICAL) end)
		pcall(function() name = string.gsub(c:GetUnitName() or '?', 'npc_dota_', '') end)
		bot._lhSwings[c] = { t = DotaTime(), hp = c:GetHealth(), dmg = dmg or 0, delay = delay or 0, lh = lh,
			incoming = incoming, real = real, name = name, dist = GetUnitToUnitDistance(bot, c) }
	end
end

-- Swings 1.5 s old: a creep that died without a last hit of ours is a miss,
-- printed with the numbers the swing was made on.
local function CheckSwings(bot)
	if not bot._lhSwings then return end
	local t = DotaTime()
	local lh = 0
	pcall(function() lh = bot:GetLastHits() end)
	for c, w in pairs(bot._lhSwings) do
		if t - w.t > 1.5 then
			local dead = c:IsNull() or not c:IsAlive()
			if dead and lh <= w.lh then
				print(string.format('[Diag] %s missed %s: HP %d at the swing, our hit %d (%d before armor), others %d within %.2f s, %d away',
					bot:GetUnitName(), w.name, w.hp, w.real, w.dmg, w.incoming, w.delay, w.dist))
			end
			bot._lhSwings[c] = nil
		end
	end
end

function X.LastHitStats(bot, t)
	CheckSwings(bot)
	local lh = 0
	pcall(function() lh = bot:GetLastHits() end)
	local st = bot._lhStats
	if not st then
		bot._lhStats = { t = t, lh = lh }
		bot._lhTried = {}
		return
	end
	if t - st.t >= 60 then
		local tried = 0
		for _ in pairs(bot._lhTried or {}) do tried = tried + 1 end
		print(string.format('[Diag] %s last hits %d:00-%d:00: went for %d, got %d', bot:GetUnitName(),
			math.floor(st.t / 60), math.floor(t / 60), tried, lh - st.lh))
		bot._lhStats = { t = t, lh = lh }
		bot._lhTried = {}
	end
end

-- Our swing kills `c` when it lands: our hit plus only part of the other
-- hits predicted before it lands (70%, 50% when the swing takes over 0.9 s).
-- The full prediction swung too early: "HP 139 at the swing, our hit 52,
-- others 89 within 1.64 s" - the others' hits came late and the creep lived
-- (44 such misses in 9102358727, the cores had ~30 last hits at 10:00).
-- Hits still to come from what attacks the creep now: the forecast counts
-- projectiles in flight and swings already started only. Over a long wait
-- (our attack on cooldown, ~1 s) the wave swings again: Kez swung at a
-- creep of 15 HP with his 80 from 40 away, "others 0 within 1.05 s", and
-- the wave took it (9106490293; 3 misses by 5:00, 10 last hits).
local function ExpectedHits(c, delay)
	local sum = 0
	local cl = c:GetLocation()
	for _, lt in ipairs({ UNIT_LIST_ALLIED_CREEPS, UNIT_LIST_ENEMY_CREEPS, UNIT_LIST_ALLIED_HEROES, UNIT_LIST_ENEMY_HEROES }) do
		for _, u in pairs(GetUnitList(lt) or {}) do
			if u and not u:IsNull() and u:IsAlive() and u ~= c then
				local okT, tgt = pcall(function() return u:GetAttackTarget() end)
				if okT and tgt == c and (u:GetLocation() - cl):Length2D() < 900 then
					local okA, dmg = pcall(function() return u:GetAttackDamage() end)
					local okS, spa = pcall(function() return u:GetSecondsPerAttack() end)
					if okA and dmg and okS and spa and spa > 0 then
						local n = math.floor(delay / spa)
						-- a swing due within the wait (one at least past half a period)
						if n == 0 and delay > spa * 0.5 then n = 1 end
						local okR, real = pcall(function() return c:GetActualIncomingDamage(dmg, DAMAGE_TYPE_PHYSICAL) end)
						sum = sum + n * ((okR and real) or dmg)
					end
				end
			end
		end
	end
	return sum
end
X._ExpectedHits = ExpectedHits

function X.KillsOnSwing(c, dmg, delay, ownOnly)
	local regen = 0
	pcall(function() regen = c:GetHealthRegen() or 0 end)
	local hp = c:GetHealth() + regen * delay + 0.8
	local others = 0
	pcall(function() others = J.GetTotalAttackWillRealDamage(c, delay) or 0 end)
	-- A long wait: the attackers' coming swings too; if they take it first,
	-- no swing now (wait by it for the next window).
	if delay > 0.5 then
		local okE, exp = pcall(ExpectedHits, c, delay * 0.85)
		if okE and exp and math.max(others, exp) >= hp - 1 then return false end
	end
	local okD, ours = pcall(function() return c:GetActualIncomingDamage(dmg, DAMAGE_TYPE_PHYSICAL) end)
	if not okD or not ours then return J.WillKillTarget(c, dmg, DAMAGE_TYPE_PHYSICAL, delay) end
	-- Only the other hits that land well before ours (the first 60% of the
	-- swing) can take it first. "Dies without us" on all the hits within the
	-- swing kept ranged cores from swinging at all: with a 0.8-1 s swing and
	-- projectile the wave's hits always summed past the creep's HP (Shadow
	-- Fiend went for 6 of his 51 last hits by 10:00, no misses, bot vs bot
	-- 9104356633).
	local early = 0
	pcall(function() early = J.GetTotalAttackWillRealDamage(c, delay * 0.6) or 0 end)
	early = math.min(early, others)
	if early >= hp - 1 then return false end -- dies before our hit lands
	if ours > hp then return true end
	if ownOnly then return false end
	-- Short of it alone: those early hits make up the rest. DK missed at HP
	-- 82 with our hit 78 and "others 22 within 1.01 s" counted at 70% (bot vs
	-- bot 9102944605): those hits landed after ours.
	-- With a margin: Abaddon swung at a ranged creep of 89 with his 73 and
	-- 'early' hits making 90, they landed late and he missed (9105594922).
	return ours + early * 0.75 > hp + 3
end

function X.CoreThink(bot)
	if J.CanNotUseAction(bot) then return end
	local t = DotaTime()
	local lane = X.Lane(bot)
	local range = bot:GetAttackRange()
	local dmg = bot:GetAttackDamage()
	-- The low roll, not the average: an attack at "HP <= average damage" fails
	-- about half the time on the close calls and the next creep hit takes it.
	local var = 0
	pcall(function() var = bot:GetBaseDamageVariance() or 0 end)
	dmg = dmg - math.max(0, var) * 0.5
	local qb = bot:FindItemSlot('item_quelling_blade')
	if qb >= 0 and bot:GetItemSlotType(qb) == ITEM_SLOT_TYPE_MAIN then dmg = dmg + (range > 350 and 4 or 8) end
	X.LastHitStats(bot, t)
	local enemies = RealHeroes(true, bot:GetLocation(), 1400)
	-- Far from our own lane (after a bounty rune by mid): go there first, no
	-- last hits on another core's lane (Gyrocopter stayed at mid taking the
	-- mid creeps).
	local ownFront = GetLaneFrontLocation(GetTeam(), lane, 0)
	if ownFront and J.GetPosition(bot) <= 3 and GetUnitToLocationDistance(bot, ownFront) > 2500 then
		bot:Action_MoveToLocation(ownFront)
		return
	end
	local risk = X.TradeRisk(bot, enemies)

	-- Creeps our tower is shooting: their HP drops in tower-shot chunks, so
	-- "dies to one hit now" comes too late (WK lost three last hits under his
	-- tower). Hit now when the tower's next shot then leaves it in one-hit
	-- range; wait next to it when the tower's shot does that on its own.
	local myTower
	local okT, towers = pcall(function() return bot:GetNearbyTowers(1100, false) end)
	for _, tw in pairs(okT and towers or {}) do
		if tw and not tw:IsNull() and tw:IsAlive() then myTower = tw break end
	end
	if myTower then
		local tgt = myTower:GetAttackTarget()
		local towerDmg = myTower:GetAttackDamage() or 0
		if tgt and not tgt:IsNull() and tgt:IsAlive() and tgt:GetTeam() == GetOpposingTeam() and not tgt:IsHero()
		and GetUnitToUnitDistance(bot, tgt) < 900 and J.CanBeAttacked(tgt) then
			local hp = tgt:GetHealth()
			if hp <= dmg then
				bot:Action_AttackUnit(tgt, true)
				return
			end
			local afterTower = hp - towerDmg
			local afterHit = hp - dmg - towerDmg
			if afterTower > dmg and afterHit > 0 and afterHit <= dmg then
				bot:Action_AttackUnit(tgt, true) -- the prep hit
				return
			end
			if GetUnitToUnitDistance(bot, tgt) > range + 50 then
				bot:Action_MoveToLocation(tgt:GetLocation())
				return
			end
			if afterTower > 0 and afterTower <= dmg then
				bot:Action_ClearActions(true) -- wait for the tower's shot
				return
			end
		end
	end

	-- Last hits first: a creep we kill now (DK chased Troll toward his tower
	-- in a harass window and lost two last hits and a deny).
	local walkTo, waitFor
	-- A last-hit swing just ordered: let it land. The attack time updates as
	-- the swing starts, the cooldown check below then read "on cooldown" and
	-- cleared the order mid-swing (deliberate last hits fell from 32 to 4-8
	-- per core in the first 10 minutes, bot vs bot 9103133622).
	if bot._lhSwing and DotaTime() - bot._lhSwing.t < 1.2 and J.IsValid(bot._lhSwing.c) and bot._lhSwing.c:IsAlive() then
		return
	end
	-- Still on attack cooldown: the swing would start late and the HP
	-- forecast over 1.1-1.3 s missed (Ember missed 4 of 9 in two minutes,
	-- 120-150 away, bot vs bot 9103068510). Wait next to the creep and
	-- decide once the attack can start.
	local cdLeft = 0
	pcall(function()
		local point = bot:GetAttackPoint() / math.max(0.1, bot:GetAttackSpeed())
		local idle = bot:GetSecondsPerAttack() - point
		cdLeft = math.max(0, idle - (GameTime() - bot:GetLastAttackTime()))
	end)
	for _, c in pairs(bot:GetNearbyLaneCreeps(800, true)) do
		if J.IsValid(c) and J.CanBeAttacked(c) and not UnsafeTowerNear(c:GetLocation(), 700) then
			local delay = J.GetAttackProDelayTime(bot, c) + X.TurnTime(bot, c)
			-- The step in, if any: Abaddon swung from 245 (a melee reach of
			-- ~200), the hit landed late and the wave took the creep (HP 30,
			-- others 40 within 0.91 s; 9105594922).
			local gap = GetUnitToUnitDistance(bot, c) - (range + Hull(bot) + Hull(c))
			if gap > 0 then delay = delay + gap / math.max(250, bot:GetCurrentMovementSpeed()) end
			-- On cooldown: the swing lands late, so only our own hit counts (the
			-- others' share missed for Ember); never a wait instead of a swing.
			-- From within range only: a swing from 500-750 away (Spectre, melee,
			-- from 685; Gyrocopter from 699 and 741) is a walk first and the
			-- creep dies meanwhile (bot vs bot 9105159777). Out of range the
			-- walk-in below brings us next to it.
			local inReach = GetUnitToUnitDistance(bot, c) <= range + Hull(bot) + Hull(c) + 60
			if inReach and X.KillsOnSwing(c, dmg, delay, cdLeft > 0.25) then
				X.NoteLastHitTry(bot, c, dmg, delay)
				bot._lhSwing = { t = DotaTime(), c = c }
				bot:Action_AttackUnit(c, true)
				return
			end
			if c:GetHealth() < dmg * 2.2 and (not walkTo or c:GetHealth() < walkTo:GetHealth()) then walkTo = c end
		end
	end
	-- A creep nobody hits: its HP stands still and the wait for its last hit
	-- never ends (PA stood by the ranged creep taking Windranger's arrows
	-- and walked to the fountain; bot vs bot 9105560137). Stalled 1.2 s:
	-- hit it down ourselves when two hits kill it, and don't count it as a
	-- last hit coming up.
	local stalled = false
	if walkTo then
		local w = bot._lhWatch
		local hp = walkTo:GetHealth()
		if not w or w.c ~= walkTo or hp < w.hp - 1 then
			bot._lhWatch = { c = walkTo, hp = hp, t = t }
		elseif t - w.t > 1.2 then
			stalled = true
		end
		if stalled and hp <= dmg * 2 and cdLeft <= 0.25
		and GetUnitToUnitDistance(bot, walkTo) <= range + Hull(bot) + Hull(walkTo) + 60 then
			bot._lhWatch = nil
			bot:Action_AttackUnit(walkTo, true)
			return
		end
	end
	-- A deny now beats a hit on a hero too.
	for _, c in pairs(bot:GetNearbyLaneCreeps(range + 150, false)) do
		if J.IsValid(c) and J.GetHP(c) < 0.5 and c:GetHealth() <= dmg and J.CanBeAttacked(c) then
			bot:Action_AttackUnit(c, true)
			return
		end
	end

	-- Harass window (set by X.Harass): hit a hero in range, no chasing and
	-- nothing near their tower, unless it's a kill (under 35% HP).
	local target = bot._harassTarget
	if (bot.forceFightUntil or -math.huge) > t and J.IsValidHero(target) and J.CanBeAttacked(target) then
		local kill = J.GetHP(target) < 0.35
		local d = GetUnitToUnitDistance(bot, target)
		if (kill and d < range + 400 and not EnemyTowerNear(target:GetLocation(), 750))
		or (IsBreakableRegen(target) and d < range + 300 and not EnemyTowerNear(target:GetLocation(), 750))
		or (d < range + 80 and not EnemyTowerNear(target:GetLocation(), 900) and not walkTo) then
			bot:Action_AttackUnit(target, true)
			return
		end
	end
	-- Being harassed (an enemy hero hit us in the last 2 s): hit back when it
	-- is in our range, else step out of its attack range, unless a last hit
	-- is about to drop. TradeRisk says 0 when they can't kill us in 4 s, so
	-- WK stood still and took every Crystal Maiden attack.
	local harasser, hd
	for _, e in ipairs(enemies) do
		if bot:WasRecentlyDamagedByHero(e, 2.0) then
			local d = GetUnitToUnitDistance(bot, e)
			if not hd or d < hd then harasser, hd = e, d end
		end
	end
	if harasser and J.GetHP(bot) < 0.95 then
		-- Hitting a hero next to their wave draws its creeps: at levels 1-3
		-- that's most of the damage (Riki at 43% HP by 0:37 against Legion
		-- Commander and Windranger, Spectre at 47% by 1:00 - "rule 7", hit
		-- by creeps while on a hero; 10 and 16 last hits at 10:00, bot vs
		-- bot 9105279794). Hit back only with few of their creeps around,
		-- or healthier than the harasser by a margin.
		local theirCreeps = #bot:GetNearbyLaneCreeps(500, true)
		local aggroOk = theirCreeps <= 1 or (J.GetHP(bot) > 0.7 and J.GetHP(bot) > J.GetHP(harasser) + 0.2)
		local alone = #enemies >= 2 and #RealHeroes(false, bot:GetLocation(), 1200) <= 1
		if hd <= range + 60 and risk < 0.6 and aggroOk and not alone and J.CanBeAttacked(harasser) and not EnemyTowerNear(harasser:GetLocation(), 900) then
			bot:Action_AttackUnit(harasser, true)
			return
		end
		-- Only when the harass really costs (under 75% HP, or more hurt than
		-- the harasser), and not with a deny or last hit coming up: DK stepped
		-- out of Invoker's range every 20 s at 96% HP and denied nothing.
		-- Not a creep that stopped dropping, nor a wait under the harass
		-- at half HP.
		local soon = walkTo ~= nil and not stalled and J.GetHP(bot) >= 0.5
		for _, c in pairs(bot:GetNearbyLaneCreeps(range + 400, false)) do
			if J.IsValid(c) and J.GetHP(c) < 0.5 and c:GetHealth() < dmg * 2 then soon = true end
		end
		local costly = J.GetHP(bot) < 0.75 or J.GetHP(bot) + 0.15 < J.GetHP(harasser)
		-- Harassed again and again: off his sight on our high ground. A step
		-- just out of range had the harasser follow and hit again - Kez in
		-- mid stepped out of Nature's Prophet's range 6 times in 5 minutes at
		-- 40-49% HP (9106490293). From the second step-out in 30 s, or under
		-- 50% HP: to the first passable spot toward our tower one height
		-- level above the harasser (no vision up a cliff), 5 s, then back
		-- for the next creep.
		if costly and not soon then
			bot._harassSteps = bot._harassSteps or {}
			local recent = 0
			for _, st in ipairs(bot._harassSteps) do if t - st < 30 then recent = recent + 1 end end
			if (recent >= 2 or J.GetHP(bot) < 0.5) and GetHeightLevel and t > (bot._hideUntil or -math.huge) + 6 then
				local okH, hh = pcall(GetHeightLevel, harasser:GetLocation())
				local home = GetLaneFrontLocation(GetTeam(), lane, -1600)
				local dir = home - bot:GetLocation()
				local len = math.max(1, dir:Length2D())
				dir = dir / len
				local spot
				for d = 300, 1800, 150 do
					local p = bot:GetLocation() + dir * d
					local okP, pass = pcall(IsLocationPassable, p)
					local okL, h = pcall(GetHeightLevel, p)
					if okP and pass and okL and okH and h and hh and h > hh and not EnemyTowerNear(p, 900) then spot = p break end
				end
				if spot then
					bot._hideUntil, bot._hideSpot = t + 5, spot
					print(string.format('[Lane] %s hides on the high ground from %s (%d step-outs in 30 s, %d%% HP)',
						bot:GetUnitName(), harasser:GetUnitName(), recent, J.GetHP(bot) * 100))
				end
			end
		end
		if (bot._hideUntil or -math.huge) > t and bot._hideSpot and not soon then
			bot:Action_MoveToLocation(bot._hideSpot)
			return
		end
		if costly and not soon then
			local er = 600
			pcall(function() er = harasser:GetAttackRange() end)
			local away = bot:GetLocation() - harasser:GetLocation()
			if away:Length2D() < 1 then away = Vector(1, 0, 0) end
			if hd < er + 200 then
				if t - (bot._harassedLogT or -math.huge) > 20 then
					bot._harassedLogT = t
					print('[Diag] '..bot:GetUnitName()..' harassed by '..harasser:GetUnitName()..': steps out of its range')
				end
				local spot = harasser:GetLocation() + away:Normalized() * (er + 250)
				if EnemyTowerNear(spot, 850) then spot = GetLaneFrontLocation(GetTeam(), lane, -1300) end
				bot._harassSteps = bot._harassSteps or {}
				if t - (bot._harassSteps[#bot._harassSteps] or -math.huge) > 3 then
					table.insert(bot._harassSteps, t)
					if #bot._harassSteps > 6 then table.remove(bot._harassSteps, 1) end
				end
				bot:Action_MoveToLocation(spot)
				return
			end
		end
	end
	-- A trade we'd lose keeps us back, unless no enemy hero is near that creep
	-- (Chaos Knight at 36% HP stood 500 behind his wave for 5 s at 2:40
	-- while two creeps died to it, Bristleback and Spirit Breaker away).
	local freeCreep = false
	if walkTo and risk >= 0.8 and J.GetHP(bot) > 0.25 then
		freeCreep = #RealHeroes(true, walkTo:GetLocation(), 750) == 0
	end
	-- A creep about to die (under 1.4 hits) is worth some harass, the ranged
	-- one more so: Legion Commander stood 500 back at 4:00 and left the
	-- ranged creep to the wave. Not into a kill (risk over 1.0-1.2) or under
	-- 40% HP.
	local worth = false
	if walkTo and not freeCreep and J.GetHP(bot) > 0.4 and walkTo:GetHealth() < dmg * 1.4 then
		local ranged = string.find(walkTo:GetUnitName() or '', 'ranged') ~= nil
		worth = risk < (ranged and 1.2 or 1.0)
	end
	if walkTo and (risk < 0.8 or freeCreep or worth) then
		-- Stand in range and face it, like a player shuffling by the creep:
		-- bots stood a step out of range or turned away and lost the turn
		-- and the walk-in on the last hit (Arc Warden missed the flag
		-- bearer).
		local d = GetUnitToUnitDistance(bot, walkTo)
		local want = math.max(100, range - 40)
		if d > want + 40 then
			local dir = (bot:GetLocation() - walkTo:GetLocation())
			if dir:Length2D() < 1 then dir = Vector(1, 0, 0) end
			bot:Action_MoveToLocation(walkTo:GetLocation() + dir:Normalized() * want)
		elseif X.TurnTime(bot, walkTo) > 0.06 then
			local toward = walkTo:GetLocation() - bot:GetLocation()
			bot:Action_MoveToLocation(bot:GetLocation() + toward:Normalized() * 20)
		end
		return -- stay next to it for the last hit
	end

	-- Denies.
	for _, c in pairs(bot:GetNearbyLaneCreeps(range + 300, false)) do
		if J.IsValid(c) and J.GetHP(c) < 0.5 and c:GetHealth() <= dmg and J.CanBeAttacked(c) then
			bot:Action_AttackUnit(c, true)
			return
		end
	end

	-- Nobody to trade with (no enemy hero within 1400) or the laning stage is
	-- over: clear the wave instead of waiting for last hits. Medusa stood in
	-- an enemy wave for seconds ("stands still 5 s in mode laning") hitting
	-- nothing until each creep was low enough.
	if (#enemies == 0 or (not J.IsInLaningPhase() and risk < 0.6)) and not UnsafeTowerNear(bot:GetLocation(), 850) then
		local weakest
		for _, c in pairs(bot:GetNearbyLaneCreeps(range + 300, true)) do
			if J.IsValid(c) and J.CanBeAttacked(c) and not UnsafeTowerNear(c:GetLocation(), 800)
			and (not weakest or c:GetHealth() < weakest:GetHealth()) then weakest = c end
		end
		if weakest then
			bot:Action_AttackUnit(weakest, true)
			return
		end
	end

	-- Their tower busy with our wave, nothing to last hit and no enemy hero
	-- close: hit the tower.
	do
		local tw = EnemyTowerNear(bot:GetLocation(), range + 400)
		if tw and not walkTo and TowerTanked(tw) and J.GetHP(bot) > 0.5 and #RealHeroes(true, bot:GetLocation(), 800) == 0
		and J.CanBeAttacked(tw) then
			bot:Action_AttackUnit(tw, true)
			return
		end
	end

	-- Out of enemy tower range.
	local tower = UnsafeTowerNear(bot:GetLocation(), 800)
	if tower then
		bot:Action_MoveToLocation(bot:GetLocation() + (bot:GetLocation() - tower:GetLocation()):Normalized() * 300)
		return
	end

	-- Next to our wave's front; further back only when a trade would hurt.
	-- Never a spot in their tower's range: with our wave at their tower the
	-- front is under it, and DK went back and forth between it and "out of
	-- tower range" on Radiant's mid high ground until he died.
	local back = risk < 0.6 and -(range + 50) or -500
	local loc = GetLaneFrontLocation(GetTeam(), lane, back)
	for _, b in ipairs({ -700, -1000, -1300, -1600 }) do
		if not UnsafeTowerNear(loc, 850) then break end
		loc = GetLaneFrontLocation(GetTeam(), lane, math.min(back, b))
	end
	if GetUnitToLocationDistance(bot, loc) > 150 then
		bot:Action_MoveToLocation(loc + RandomVector(50))
	end
end

return X
