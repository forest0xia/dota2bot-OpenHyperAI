-- FunLib/laning/native_laning.lua (Patch 7.42 Valve CDOTA_BotMode_Laning 100%-Lua port)
local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local StackPull = require(GetScriptDirectory() .. '/FunLib/aba_stack_pull')
local M, STATE_BY_PID = {}, {}
local REGEN_MODIFIERS = { 'modifier_clarity_potion', 'modifier_flask_healing', 'modifier_bottle_regeneration' }
local UNKILLABLE_HARASS_MODIFIERS = {
	'modifier_abaddon_borrowed_time', 'modifier_necrolyte_reapers_scythe',
	'modifier_skeleton_king_reincarnation_scepter_active', 'modifier_ursa_enrage',
	'modifier_item_aeon_disk_buff', 'modifier_troll_warlord_battle_trance',
	'modifier_winter_wyvern_cold_embrace', 'modifier_item_blade_mail_reflect',
}
local CREEP_SOAK_THRESHOLDS = { 250, 400, 500, 600, 700, 800, 900, 1000, 1100, 1200 }
local function SafeNumber(val, fallback) return (type(val) == 'number' and val == val) and val or fallback end

function M.CreateState()
	return {
		assignedLane = nil, lastAssignedRole = nil,
		tangoDesire = BOT_ACTION_DESIRE_NONE, tangoTarget = nil, tangoSlot = -1,
		nextLaneMoveTime = -100, lastAnchorLoc = nil, lastHoldCreep = nil, lastThreat = nil,
		attackRange = 150, baseDamage = 50, creepDamage = 50, isRanged = false,
	}
end

local function GetState(bot, state)
	if state ~= nil then return state end
	local pid = (bot ~= nil and not bot:IsNull() and bot.GetPlayerID) and bot:GetPlayerID() or -1
	local s = STATE_BY_PID[pid]
	if s == nil then s = M.CreateState(); STATE_BY_PID[pid] = s end
	return s
end

-- Role, Lane & Unit Helpers
function M.GetBotTargetLane(bot, state)
	if bot == nil or bot:IsNull() then return LANE_MID end
	local gm = GetGameMode()
	if gm == GAMEMODE_1V1MID or gm == GAMEMODE_MO then return LANE_MID end

	local s = GetState(bot, state)
	local pid = bot.GetPlayerID and bot:GetPlayerID() or nil
	if pid ~= nil and J.Role ~= nil and J.Role._laneOverrides ~= nil and J.Role._laneOverrides[pid] ~= nil then
		s.assignedLane = J.Role._laneOverrides[pid]
		return s.assignedLane
	end

	-- aba_global_overrides syncs bot:GetAssignedLane() directly with Role.RoleAssignment / !pos swaps.
	local engineLane = bot:GetAssignedLane()
	if engineLane == LANE_TOP or engineLane == LANE_MID or engineLane == LANE_BOT then
		s.assignedLane = engineLane
		return engineLane
	end

	local curPos = J.GetPosition(bot)
	if s.assignedLane ~= nil and s.lastAssignedRole == curPos then return s.assignedLane end
	s.lastAssignedRole = curPos
	local isRad = (GetTeam() == TEAM_RADIANT)
	s.assignedLane = (curPos == 2 and LANE_MID)
		or ((curPos == 1 or curPos == 5) and (isRad and LANE_BOT or LANE_TOP))
		or (isRad and LANE_TOP or LANE_BOT)
	return s.assignedLane
end

local function IsCoreRole(bot) return J.GetPosition(bot) <= 3 end
local function IsSupportRole(bot) return J.GetPosition(bot) >= 4 end

local function IsValidLaningBot(bot)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsInvulnerable() or not bot:IsHero() or bot:IsIllusion() then
		return false
	end
	local name = bot:GetUnitName()
	return name ~= nil and string.find(name, 'hero') ~= nil
end

local function GetBotHealthPair(bot)
	local curHp = (bot.OriginalGetHealth and bot:OriginalGetHealth()) or bot:GetHealth() or 1
	local maxHp = (bot.OriginalGetMaxHealth and bot:OriginalGetMaxHealth()) or bot:GetMaxHealth() or 1
	return math.max(1, curHp), math.max(1, maxHp)
end

local function HasMainItem(bot, itemName)
	local slot = bot:FindItemSlot(itemName)
	return slot ~= nil and slot >= 0 and bot:GetItemSlotType(slot) == ITEM_SLOT_TYPE_MAIN
end

local function RefreshBotCombatStats(bot, s)
	local atkRange = SafeNumber(bot:GetAttackRange(), 150)
	local baseDmg = SafeNumber(bot:GetAttackDamage(), 50)
	local isRanged = (atkRange > 310) or ((bot:GetUnitName() or '') == 'npc_dota_hero_templar_assassin')

	-- Quelling Blade / Battle Fury bonus applies ONLY to non-hero enemy creeps (NOT allied denies!)
	local qbBonus = 0
	if HasMainItem(bot, 'item_bfury') then
		qbBonus = isRanged and 4 or 15
	elseif HasMainItem(bot, 'item_quelling_blade') then
		qbBonus = isRanged and 4 or 8
	end

	s.attackRange, s.baseDamage, s.creepDamage, s.isRanged = atkRange, baseDmg, baseDmg + qbBonus, isRanged
end

local function IsEnemyHeroUntargetableForHarass(enemy)
	if not J.IsValidHero(enemy) or J.IsSuspiciousIllusion(enemy) or not J.CanBeAttacked(enemy)
	or enemy:IsInvulnerable() or enemy:IsAttackImmune() then
		return true
	end
	for i = 1, #UNKILLABLE_HARASS_MODIFIERS do
		if enemy:HasModifier(UNKILLABLE_HARASS_MODIFIERS[i]) then return true end
	end
	return false
end

local function HasActiveRegenOrNapalm(bot)
	for i = 1, #REGEN_MODIFIERS do
		if bot:HasModifier(REGEN_MODIFIERS[i]) then return true end
	end
	if bot:HasModifier('modifier_item_tranquil_boots_heal') and J.GetHP(bot) < 0.65 then return true end
	if bot:HasModifier('modifier_batrider_sticky_napalm') then
		local mIdx = bot:GetModifierByName('modifier_batrider_sticky_napalm')
		if mIdx ~= nil and mIdx >= 0 and (bot:GetModifierStackCount(mIdx) or 0) >= 3 then return true end
	end
	return false
end

-- Port of Valve's Bot_OffensivePower_Exact @ 0x182bb7d50 (tankiness / damage-soak rating in [0, 1])
local function ComputeBotSurvivability(bot)
	local armorRed = Clamp(1.0 - (SafeNumber(bot:GetActualIncomingDamage(100, DAMAGE_TYPE_PHYSICAL), 80) / 100.0), 0.0, 0.95)
	return RemapValClamped(
		RemapValClamped(armorRed, 0.3, 1.0, 0.0, 3.0)
			+ RemapValClamped(SafeNumber(bot:GetLevel(), 1), 0.0, 30.0, 0.0, 1.5)
			+ RemapValClamped(SafeNumber(bot:GetHealth(), 600), 1500.0, 4000.0, 0.0, 3.0),
		0.0, 3.5, 0.0, 1.0
	)
end

-- Port of Valve's Laning_CountAllies_c01d0 @ 0x182bc01d0 (max creeps hero can soak before stepping back)
local function GetAllowedCreepAggroCount(bot, survivability)
	local score = SafeNumber(bot:GetHealth(), 500) * survivability
	for i = 1, #CREEP_SOAK_THRESHOLDS do
		if score < CREEP_SOAK_THRESHOLDS[i] then return i - 1 end
	end
	return 10
end

-- Safe combat power estimate for both bot and human heroes (never nil-derefs on human players!)
local function ComputeHeroPower(unit)
	if not J.IsValidHero(unit) or J.IsSuspiciousIllusion(unit) then return 0.0 end
	local hpScale = 0.45 + 0.55 * Clamp(J.GetHP(unit), 0.15, 1.0)
	local rawP = unit.GetRawOffensivePower and SafeNumber(unit:GetRawOffensivePower(), 0.0) or 0.0
	if rawP > 0.05 then return rawP * hpScale end
	local lv = SafeNumber(unit.GetLevel and unit:GetLevel(), 1)
	local dmg = SafeNumber(unit.GetAttackDamage and unit:GetAttackDamage(), 55)
	local aspd = SafeNumber(unit.GetAttackSpeed and unit:GetAttackSpeed(), 1.0)
	return (0.35 + lv * 0.06 + (dmg * aspd) * 0.003) * hpScale
end

local function SumHeroPowerNear(list, centerLoc, maxRadius, excludeUnit)
	local total = 0.0
	for i = 1, #(list or {}) do
		local u = list[i]
		if u ~= excludeUnit and J.IsValidHero(u) and not J.IsSuspiciousIllusion(u) and (centerLoc == nil or GetUnitToLocationDistance(u, centerLoc) <= maxRadius) then total = total + ComputeHeroPower(u) end
	end
	return total
end
local function IsHumanAllyWithin(bot, radius)
	local allies = GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}
	for i = 1, #allies do
		local a = allies[i]
		if J.IsValidHero(a) and a ~= bot and not a:IsBot() and not a:IsIllusion() and GetUnitToUnitDistance(bot, a) <= radius then return true end
	end
	return false
end
local function CanBotLastHitEnemyCreeps(bot)
	local pos = J.GetPosition(bot)
	if pos >= 4 then return not J.IsThereNonSelfCoreNearby(1200) and not IsHumanAllyWithin(bot, 1200) end
	return (pos <= 2) or not (IsHumanAllyWithin(bot, 700) and J.IsThereNonSelfCoreNearby(700))
end
local function GetLocalLaneScale(lane, amt)
	local fallback, a1 = (lane == LANE_MID) and 14000.0 or 18500.0, Clamp(amt, 0.02, 0.98)
	local p1, p2 = GetLocationAlongLane(lane, a1), GetLocationAlongLane(lane, (a1 >= 0.07) and (a1 - 0.05) or (a1 + 0.05))
	if p1 == nil or p2 == nil then return fallback end
	local d = J.GetDistance(p1, p2)
	return (d < 100) and fallback or Clamp(d / 0.05, 10000.0, 22000.0)
end
local function GetPointBehindLaneAmount(lane, frontAmt, backDist, unitsPerAmount)
	local scale = unitsPerAmount or ((lane == LANE_MID) and 14000.0 or 18500.0)
	local pt = GetLocationAlongLane(lane, Clamp(frontAmt - (backDist / scale), 0.02, 0.98))
	return (pt ~= nil and IsLocationPassable(pt)) and pt or GetLaneFrontLocation(GetTeam(), lane, -backDist)
end
local function EvalLocationDanger(bot, loc, enemyTowers, enemyHeroes, survivability, isRanged, hasRegen, threat)
	if loc == nil then return 0 end
	local botHp = J.GetHP(bot)
	local towerWeight = RemapValClamped(survivability, 0.2, 1.0, 10.0, 0.0)
		+ RemapValClamped(SafeNumber(bot:GetHealth(), 600), 0.0, 2000.0, 30.0, 5.0)
	local danger = 0.0

	for i = 1, #(enemyTowers or {}) do
		local tw = enemyTowers[i]
		if J.IsValidBuilding(tw) then
			local dTw = GetUnitToLocationDistance(tw, loc)
			if dTw < 835 then
				local tanked = Strategy.HasSafeTowerCreepCushion(bot, tw) or Strategy.CanTankTowerDamage(bot, tw)
				if not tanked then danger = danger + towerWeight
				elseif dTw < 650 and botHp < 0.55 then danger = danger + towerWeight * 0.6 end
			end
		end
	end

	local enemyFountain = J.GetEnemyFountain()
	if enemyFountain ~= nil and J.GetDistance(loc, enemyFountain) < 1450 then
		danger = danger + towerWeight * 100.0
	end

	local highRisk = hasRegen or threat.outnumbered or botHp < 0.44
	local pokeCaution = (botHp < 0.72) or bot:WasRecentlyDamagedByAnyHero(3.5)
	local botLv = SafeNumber(bot:GetLevel(), 1)
	for i = 1, #(enemyHeroes or {}) do
		local e = enemyHeroes[i]
		if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.GetHP(e) > 0.22 then
			local eRange, dE, eLv = SafeNumber(e:GetAttackRange(), 150), GetUnitToLocationDistance(e, loc), e:GetLevel() or 1
			if highRisk or (botHp < 0.54 and eLv >= 6) then
				local threatRad = (botHp < 0.42 or hasRegen or (threat.outnumbered and not bot:HasModifier('modifier_tower_aura_bonus'))) and math.max((botHp < 0.34 or (eLv >= 6 and botHp < 0.45)) and 1150.0 or 920.0, eRange + 320.0) or math.min(680.0, math.max(420.0, eRange + 100.0))
				if dE < threatRad then danger = danger + RemapValClamped(dE, 180.0, threatRad, 22.0, 10.5) end
			elseif pokeCaution and eRange >= 450 and dE < math.min(540.0, eRange) then
				danger = danger + RemapValClamped(dE, 220.0, math.min(540.0, eRange), 12.0, 2.5)
			elseif isRanged and dE < 240.0 then danger = danger + 12.0
			elseif dE < 210.0 and eLv >= botLv + 2 then danger = danger + 11.0 end
		end
	end

	return danger
end

local function SumCreepHpNear(list, loc, radius, targetBot)
	local totalHp, targeting = 0.0, 0
	for i = 1, #(list or {}) do
		local c = list[i]
		if J.IsValid(c) then
			if GetUnitToLocationDistance(c, loc) <= radius then totalHp = totalHp + SafeNumber(c:GetHealth(), 0) end
			if targetBot ~= nil and c:GetAttackTarget() == targetBot then targeting = targeting + 1 end
		end
	end
	return totalHp, targeting
end

local function ComputeLaneAnchor(bot, lane, s, nAllyCreeps, nEnemyCreeps, nAllyHeroes, nEnemyHeroes, nEnemyTowers, threat)
	local myTeam, enemyTeam = GetTeam(), GetOpposingTeam()
	local is1v1 = (GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO)

	-- 1. Equilibrium front: min(allyLaneFront + 0.01, enemyLaneFront), overridden by visible enemy creeps
	local allyFrontAmt = SafeNumber(GetLaneFrontAmount(myTeam, lane, true), 0.35)
	local enemyFrontLoc = GetLaneFrontLocation(enemyTeam, lane, 0)
	local enemyInfo = (enemyFrontLoc ~= nil) and GetAmountAlongLane(lane, enemyFrontLoc) or nil
	local enemyFrontAmt = (enemyInfo ~= nil and type(enemyInfo.amount) == 'number') and enemyInfo.amount or allyFrontAmt
	local frontAmt = Clamp(math.min(allyFrontAmt + 0.01, enemyFrontAmt), 0.04, 0.96)

	-- Anchor tightly behind the closest visible enemy lane creep so laneAnchor never snaps 1300-3300u back when our wave dies
	local minVisEnemyAmt = nil
	for i = 1, #(nEnemyCreeps or {}) do
		local c = nEnemyCreeps[i]
		if J.IsValid(c) then
			local cInfo = GetAmountAlongLane(lane, c:GetLocation())
			if cInfo ~= nil and type(cInfo.amount) == 'number' and (cInfo.distance or 9999) < 900 then
				if minVisEnemyAmt == nil or cInfo.amount < minVisEnemyAmt then
					minVisEnemyAmt = cInfo.amount
				end
			end
		end
	end
	if minVisEnemyAmt ~= nil then
		frontAmt = Clamp(minVisEnemyAmt, 0.04, 0.96)
	end

	local unitsPerAmount = GetLocalLaneScale(lane, frontAmt)
	local frontLoc = GetLocationAlongLane(lane, frontAmt) or GetLaneFrontLocation(myTeam, lane, 0)

	-- 2. (a) Enemy vs Ally hero power ratio remap
	local furthestEnemyRange = 0.0
	for i = 1, #(nEnemyHeroes or {}) do
		local e = nEnemyHeroes[i]
		if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) then
			furthestEnemyRange = math.max(furthestEnemyRange, math.min(680.0, SafeNumber(e:GetAttackRange(), 150)))
		end
	end
	local outrangedByEnemy = s.isRanged and (furthestEnemyRange > s.attackRange + 50.0)
	local baseRange = s.isRanged and (outrangedByEnemy
		and Clamp(math.max(s.attackRange * 0.90, furthestEnemyRange * 0.80), 380.0, 600.0)
		or Clamp(math.max(s.attackRange * 0.80, furthestEnemyRange * 0.68), 320.0, 520.0))
		or ((furthestEnemyRange >= 450.0) and 295.0 or 175.0)
	local enemyPower = SumHeroPowerNear(nEnemyHeroes, frontLoc, 1500, nil)
	local allyPower = ComputeHeroPower(bot) + SumHeroPowerNear(nAllyHeroes, bot:GetLocation(), 1000, bot)
	local standback = is1v1 and baseRange or RemapValClamped(enemyPower / math.max(allyPower, 1.0), 1.0, 5.0, baseRange, 720.0)

	-- 3. (b) Nearby ally vs enemy creep HP sum diff (700u -> Remap(200, -800, -50, 100))
	local allyCreepHp = SumCreepHpNear(nAllyCreeps, frontLoc, 700, nil)
	local enemyCreepHp, creepsTargetingBot = SumCreepHpNear(nEnemyCreeps, frontLoc, 700, bot)
	standback = standback + RemapValClamped(allyCreepHp - enemyCreepHp, 200.0, -800.0, -50.0, 100.0)

	-- 4. (c) Outnumbered / creep-soak penalty (+420 when 1v2 outnumbered off-tower, +200 on creep aggro)
	local surv = ComputeBotSurvivability(bot)
	if threat.outnumbered and not bot:HasModifier('modifier_tower_aura_bonus') then standback = standback + 420.0
	elseif creepsTargetingBot > GetAllowedCreepAggroCount(bot, surv) or threat.outnumbered then standback = standback + 200.0 end

	-- 5. (d) Active regen buff OR ready Salve needing space to drink OR >=3 Sticky Napalm stacks (+600)
	local botHp = J.GetHP(bot)
	local needFlaskSpace = (botHp < 0.52 and HasMainItem(bot, 'item_flask') and #(nEnemyHeroes or {}) >= 1)
	local hasRegen = HasActiveRegenOrNapalm(bot) or needFlaskSpace
	local regenBonus = hasRegen and 600.0 or 0.0
	if (threat.madnessStacks or 0) >= 50 then regenBonus = math.max(regenBonus, 420.0) end

	-- 6. (e) Hero aggressiveness / HP scale: min((2.0 - heroAggro) * (regenBonus + standback), 1280)
	local heroAggro = RemapValClamped(botHp, 0.20, 0.80, 0.62, 1.08)
	if threat.posture == 'cautious' then heroAggro = math.min(heroAggro, 0.78)
	elseif threat.posture == 'confident' and botHp >= 0.70 and not threat.outnumbered then heroAggro = math.max(heroAggro, 1.04) end
	standback = Clamp((2.0 - heroAggro) * (regenBonus + standback), 120.0, 1280.0)
	if botHp < 0.44 and #(nEnemyHeroes or {}) >= 1 then
		local inTwAura = bot:HasModifier('modifier_tower_aura_bonus')
		if not inTwAura then standback = math.max(standback, RemapValClamped(botHp, 0.44, 0.25, 860.0, 1220.0))
		elseif threat.outnumbered or (threat.dangerousEnemy ~= nil and GetUnitToUnitDistance(bot, threat.dangerousEnemy) <= 680) then
			standback = math.max(standback, RemapValClamped(botHp, 0.44, 0.25, 720.0, 980.0))
		end
	end

	local midBurstCaution = (threat.posture == 'cautious' and (threat.lethalRatio or 0) >= 0.68 and botHp < 0.76)
	if not hasRegen and (threat.madnessStacks or 0) < 50
	and not threat.outnumbered and botHp >= 0.50 and not midBurstCaution
	and (threat.posture ~= 'cautious' or (lane == LANE_MID and #(nEnemyHeroes or {}) <= 1)) then
		local confidentCap = s.isRanged and (outrangedByEnemy
			and Clamp(math.max(s.attackRange * 0.92, furthestEnemyRange * 0.82), 400.0, 610.0)
			or Clamp(math.max(s.attackRange * 0.85, furthestEnemyRange * 0.72), 340.0, 540.0))
			or ((furthestEnemyRange >= 450.0) and 320.0 or 190.0)
		standback = math.min(standback, confidentCap)
	end

	-- 7. (f) Valve's up-to-10-step -100u danger stepback loop + ranged support lateral flank offset off creep spine
	local anchorLoc = GetPointBehindLaneAmount(lane, frontAmt, standback, unitsPerAmount)
	for _ = 1, 10 do
		if standback >= 1350.0 or EvalLocationDanger(bot, anchorLoc, nEnemyTowers, nEnemyHeroes, surv, s.isRanged, hasRegen, threat) < 10.0 then break end
		standback = standback + 100.0
		anchorLoc = GetPointBehindLaneAmount(lane, frontAmt, standback, unitsPerAmount)
	end
	if IsSupportRole(bot) and s.isRanged and lane ~= LANE_MID and not is1v1 and not threat.outnumbered and botHp >= 0.62 and not hasRegen then
		local off = (lane == LANE_BOT) and Vector(180, -180, 0) or Vector(-180, 180, 0)
		local flankLoc = anchorLoc + off
		if IsLocationPassable(flankLoc) and EvalLocationDanger(bot, flankLoc, nEnemyTowers, nEnemyHeroes, surv, s.isRanged, hasRegen, threat) < 10.0 then
			anchorLoc = flankLoc
		end
	end
	return anchorLoc, frontAmt, unitsPerAmount, surv
end

-- Creep HP Timeline Prediction (Faithful Port of Team_PredictCreepHP)
local function SortEventsByTime(a, b) return a.t < b.t end

local function AppendAttackerEvents(bot, creep, creepTeam, list, events, nEv, gameTime, allowSameTeam, maxHits)
	local hitCount = (maxHits or 3) - 1
	for i = 1, #(list or {}) do
		local u = list[i]
		if u ~= nil and not u:IsNull() and u ~= bot and u ~= creep and u:IsAlive()
		and (allowSameTeam or u:GetTeam() ~= creepTeam) and u:GetAttackTarget() == creep then
			local uRange = SafeNumber(u:GetAttackRange(), 100)
			local dist = GetUnitToUnitDistance(u, creep)
			if dist <= uRange + 80 then
				local secPerAtk = math.max(0.30, SafeNumber(u:GetSecondsPerAttack(), 1.0))
				local atkPt = Clamp(SafeNumber(u:GetAttackPoint(), 0.35), 0.10, 0.85)
				local atkPtSec = u:IsCreep() and (atkPt * secPerAtk) or (atkPt / math.max(0.25, SafeNumber(u:GetAttackSpeed(), 1.0)))
				local projTime = 0.0
				if uRange > 260 then
					local spd = SafeNumber(u:GetAttackProjectileSpeed(), u:IsTower() and 750 or 900)
					if spd > 0 then projTime = math.max(0.0, dist - 24.0) / spd end
				end
				local nextSwing
				if u.GetAnimActivity and u:GetAnimActivity() == 1503 and u.GetAnimCycle then
					local cyc = SafeNumber(u:GetAnimCycle(), 0.0)
					nextSwing = ((cyc < atkPt) and (atkPt - cyc) or (1.0 - cyc + atkPt)) * secPerAtk
				else
					local remIdle = math.max(0.0, secPerAtk - (gameTime - SafeNumber(u.GetLastAttackTime and u:GetLastAttackTime(), -99)))
					nextSwing = math.min(secPerAtk, remIdle + atkPtSec * 0.55)
				end
				local rawD = SafeNumber(u:GetAttackDamage(), 20)
				local actD = SafeNumber(creep:GetActualIncomingDamage(rawD, DAMAGE_TYPE_PHYSICAL), rawD * 0.85)
				if actD > 0 then
					local t0 = math.max(0.02, nextSwing + projTime)
					for k = 0, hitCount do
						local tk = t0 + k * secPerAtk
						if tk <= 3.5 then nEv = nEv + 1; events[nEv] = { t = tk, dmg = actD } end
					end
				end
			end
		end
	end
	return nEv
end

local function PredictCreepTimeline(bot, creep, myActualDmg, allAttackers, towers, allyHeroes, enemyHeroes)
	local curHp = SafeNumber(creep:GetHealth(), 0)
	if curHp <= 0 then return 0.0, 0.0, 0, nil end

	local events, nEv = {}, 0
	local creepTeam, gameTime = creep:GetTeam(), GameTime()

	-- 1. In-flight tracking attack projectiles
	local incProj = creep:GetIncomingTrackingProjectiles()
	if incProj ~= nil then
		for i = 1, #incProj do
			local p = incProj[i]
			if p ~= nil and p.is_attack and p.caster ~= nil and not p.caster:IsNull() and p.caster:IsAlive() and p.location ~= nil then
				local spd = SafeNumber(p.caster:GetAttackProjectileSpeed(), 900)
				if p.caster:IsTower() then spd = (spd > 0) and (spd * 0.95) or 750 end
				if spd > 0 then
					local tArr = GetUnitToLocationDistance(creep, p.location) / spd
					if tArr <= 3.5 then
						local rawD = SafeNumber(p.caster:GetAttackDamage(), 20)
						local actD = SafeNumber(creep:GetActualIncomingDamage(rawD, DAMAGE_TYPE_PHYSICAL), rawD * 0.85)
						if actD > 0 then nEv = nEv + 1; events[nEv] = { t = tArr, dmg = actD } end
					end
				end
			end
		end
	end

	-- 2. Active attacking creeps, towers (3 hits each), and enemy/allied heroes (2 hits, incl. deny swings!)
	local allowHeroDeny = J.GetHP(creep) < 0.50
	nEv = AppendAttackerEvents(bot, creep, creepTeam, allAttackers, events, nEv, gameTime, false, 3)
	nEv = AppendAttackerEvents(bot, creep, creepTeam, towers, events, nEv, gameTime, false, 3)
	nEv = AppendAttackerEvents(bot, creep, creepTeam, enemyHeroes, events, nEv, gameTime, allowHeroDeny, 2)
	nEv = AppendAttackerEvents(bot, creep, creepTeam, allyHeroes, events, nEv, gameTime, allowHeroDeny, 2)
	if nEv > 1 then table.sort(events, SortEventsByTime) end

	local regen, hp, prevT = SafeNumber(creep:GetHealthRegen(), 0.5), curHp, 0.0
	local timeToKillable, timeToDeath = (hp <= myActualDmg) and 0.0 or nil, 999.9
	for i = 1, nEv do
		local ev = events[i]
		hp = hp + regen * math.max(0.0, ev.t - prevT) - ev.dmg
		prevT = ev.t
		if timeToKillable == nil and hp <= myActualDmg then timeToKillable = ev.t end
		if hp <= 0.0 then timeToDeath = ev.t; break end
	end
	return timeToKillable, timeToDeath, nEv, events
end

local function PredictHpAtTime(creep, tHorizon, events)
	local hp = SafeNumber(creep:GetHealth(), 0) + SafeNumber(creep:GetHealthRegen(), 0.5) * tHorizon
	for i = 1, #(events or {}) do
		if events[i].t > tHorizon then break end
		hp = hp - events[i].dmg
	end
	return hp
end

-- Last-Hit & Deny Execution (Valve Laning_TryLastHitOrDeny)
local function ComputeBotStrikeTiming(bot, creep, s)
	local dist = GetUnitToUnitDistance(bot, creep)
	local walkTime = math.max(0.0, dist - s.attackRange) / math.max(150.0, SafeNumber(bot:GetCurrentMovementSpeed(), 300.0))
	local atkSpeed = math.max(0.25, SafeNumber(bot:GetAttackSpeed(), 1.0))
	local baseAtkPt = Clamp(SafeNumber(bot:GetAttackPoint(), 0.35), 0.08, 0.90)
	local atkPointSec = baseAtkPt / atkSpeed

	local trueWindup
	if bot:CanBeSeen() and bot:GetAttackTarget() == creep
	and bot.GetAnimActivity and bot:GetAnimActivity() == 1503
	and bot.GetAnimCycle and SafeNumber(bot:GetAnimCycle(), 1.0) < baseAtkPt then
		trueWindup = math.max(0.03, (baseAtkPt - bot:GetAnimCycle()) / atkSpeed)
	else
		local secPerAtk = math.max(0.25, SafeNumber(bot:GetSecondsPerAttack(), 1.2))
		local sinceLast = GameTime() - SafeNumber(bot.GetLastAttackTime and bot:GetLastAttackTime(), -99)
		trueWindup = math.max(0.0, math.max(0.0, secPerAtk - atkPointSec) - sinceLast) + atkPointSec
	end

	local projTime = 0.0
	if s.isRanged then
		local spd = SafeNumber(bot:GetAttackProjectileSpeed(), 900)
		if spd > 0 then projTime = math.max(0.0, math.min(dist, s.attackRange) - 32.0) / spd end
	end
	local turnTime = bot:IsFacingLocation(creep:GetLocation(), 35) and 0.0 or 0.11
	local trueStrikeTime = walkTime + turnTime + trueWindup + projTime
	return dist, walkTime, trueWindup, projTime, trueStrikeTime, (trueStrikeTime + 0.066)
end

-- Port of Laning_IsCreepIgnored @ 0x182b96880: true if creep will be killable by our next swing
local function IsCreepKillableSoon(bot, creep, s, allAttackers, towers, allyHeroes, enemyHeroes)
	local myAct = SafeNumber(creep:GetActualIncomingDamage(s.creepDamage, DAMAGE_TYPE_PHYSICAL), s.creepDamage * 0.85)
	if myAct <= 1 then myAct = s.creepDamage * 0.85 end
	local _, walkTime, windupTime, projTime = ComputeBotStrikeTiming(bot, creep, s)
	local tHorizon = (s.isRanged and walkTime or (walkTime * 1.1)) + windupTime + projTime
	local _, _, _, events = PredictCreepTimeline(bot, creep, myAct, allAttackers, towers, allyHeroes, enemyHeroes)
	return PredictHpAtTime(creep, tHorizon, events) < myAct * 0.85
end

local function IsCreepPositionUnsafe(bot, creep, isImmediate, s, nEnemyTowers, threat, nAllyTowers)
	local tw = (nEnemyTowers ~= nil) and nEnemyTowers[1] or nil
	if J.IsValidBuilding(tw) and GetUnitToUnitDistance(creep, tw) < 800 then
		local standPos = (GetUnitToUnitDistance(bot, creep) > s.attackRange)
			and J.VectorTowards(creep:GetLocation(), bot:GetLocation(), s.attackRange) or bot:GetLocation()
		if GetUnitToLocationDistance(tw, standPos) < 820
		and not Strategy.HasSafeTowerCreepCushion(bot, tw) and not Strategy.CanTankTowerDamage(bot, tw) then return true end
	end
	if J.GetHP(bot) < 0.44 and threat.dangerousEnemy ~= nil then
		local ownTw = (nAllyTowers ~= nil) and nAllyTowers[1] or nil
		local safeTowerCS = J.IsValidBuilding(ownTw) and GetUnitToUnitDistance(creep, ownTw) <= 850 and GetUnitToUnitDistance(creep, threat.dangerousEnemy) > 540
		if not safeTowerCS and GetUnitToUnitDistance(creep, threat.dangerousEnemy) <= math.max(600, SafeNumber(threat.dangerousEnemy:GetAttackRange(), 150) + 200) then return true end
	end
	if threat.posture == 'cautious' and threat.dangerousEnemy ~= nil and J.GetHP(bot) < 0.48 and (threat.lethalRatio or 0) >= 0.90 then
		return (not isImmediate) and GetUnitToUnitDistance(creep, threat.dangerousEnemy) <= 360
	end
	return false
end

local function PickBetter(cur, cand) return (cur == nil or cand.score < cur.score) and cand or cur end

local function IssueAttackUnit(bot, target, bOnce)
	if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == target then return end
	bot:SetTarget(target)
	bot:Action_AttackUnit(target, bOnce == true)
end

local function TryLastHitOrDeny(bot, s, laneAnchor, frontAmt, nAllyCreeps, nEnemyCreeps, nAllyHeroes, nEnemyHeroes, nEnemyTowers, nAllyTowers, threat, canLastHit)
	local bSupport = IsSupportRole(bot)
	local maxEnemyAnchorDist = s.isRanged and 980.0 or 800.0
	local maxDenyAnchorDist = s.isRanged and 900.0 or 740.0
	local searchRadius = (s.attackRange > 520) and 1400.0 or math.max(950.0, s.attackRange + 450.0)
	local outrangedInLane = false
	for i = 1, #(nEnemyHeroes or {}) do
		local eh = nEnemyHeroes[i]
		if J.IsValidHero(eh) and not J.IsSuspiciousIllusion(eh) and SafeNumber(eh:GetAttackRange(), 150) > s.attackRange + 50 then outrangedInLane = true break end
	end
	local safeClose = (not outrangedInLane) and threat.posture == 'confident' and not threat.outnumbered and J.GetHP(bot) >= 0.65 and #(nEnemyHeroes or {}) <= 1
	local prepStandDist = s.isRanged and math.min(s.attackRange * (safeClose and 0.65 or (outrangedInLane and 0.92 or 0.86)), safeClose and 340.0 or (outrangedInLane and 500.0 or 440.0)) or 135.0
	local best = {}

	local function EvaluateList(creepList, isEnemy)
		if creepList == nil or #creepList == 0 then return end
		local rawDmg = isEnemy and s.creepDamage or s.baseDamage
		local attackers = isEnemy and nAllyCreeps or nEnemyCreeps
		local towers = isEnemy and nAllyTowers or nEnemyTowers
		local anchorLim = isEnemy and maxEnemyAnchorDist or maxDenyAnchorDist

		for i = 1, #creepList do
			local creep = creepList[i]
			if J.IsValid(creep) and J.CanBeAttacked(creep) then
				local cName = creep:GetUnitName() or ''
				local validType = isEnemy or (
					J.GetHP(creep) < 0.495 and string.find(cName, 'npc_dota_creep_') ~= nil
					and not (creep.IsSpeciallyUndeniable and creep:IsSpeciallyUndeniable())
				)
				local dist = validType and GetUnitToUnitDistance(bot, creep) or 99999
				local attackPos = validType and ((dist > s.attackRange)
					and J.VectorTowards(creep:GetLocation(), laneAnchor or bot:GetLocation(), s.attackRange)
					or bot:GetLocation()) or nil
				local dAnchor = (attackPos ~= nil and laneAnchor ~= nil) and J.GetDistance(attackPos, laneAnchor) or 0
				local rotatedCatch = isEnemy and canLastHit and dist <= 950.0 and laneAnchor ~= nil
					and GetUnitToLocationDistance(bot, laneAnchor) > 1200.0
				if validType and dist <= searchRadius and (dAnchor <= anchorLim or rotatedCatch) then
					local myAct = SafeNumber(creep:GetActualIncomingDamage(rawDmg, DAMAGE_TYPE_PHYSICAL), rawDmg * 0.85)
					if myAct <= 1 then myAct = s.baseDamage * 0.85 end

					local _, walkTime, windupTime, _, trueStrikeTime, valveStrikeTime = ComputeBotStrikeTiming(bot, creep, s)
					local timeToKillable, timeToDeath, nEv, events = PredictCreepTimeline(bot, creep, myAct, attackers, towers, nAllyHeroes, nEnemyHeroes)
					local cHp = SafeNumber(creep:GetHealth(), 9999)
					local predHpAtImpact = PredictHpAtTime(creep, trueStrikeTime + 0.04, events)
					local valBonus = (string.find(cName, 'ranged') or string.find(cName, 'flagbearer') or string.find(cName, 'siege')) and 105.0 or 0.0
					local directKill = ((cHp <= myAct * 1.10) and (dist <= s.attackRange + 340))
						or (predHpAtImpact <= myAct * 1.06 and predHpAtImpact > 0.5 and dist <= s.attackRange + 300)
						or J.WillKillTarget(creep, rawDmg, DAMAGE_TYPE_PHYSICAL, J.GetAttackProDelayTime(bot, creep) + 0.05)

					local handledInWindow = false
					local tk = timeToKillable or (directKill and 0.0 or nil)
					if directKill or (tk ~= nil and (valveStrikeTime < timeToDeath + 0.08)
						and (math.max(0.0, tk - walkTime) - (windupTime + 0.066)) < 0.55) then
						handledInWindow = true
						local isImmediate = directKill or (tk <= 0.0) or (tk <= trueStrikeTime + 0.13)
						if not IsCreepPositionUnsafe(bot, creep, isImmediate, s, nEnemyTowers, threat, nAllyTowers) then
							local key = isEnemy and (isImmediate and 'immE' or 'soonE') or (isImmediate and 'immD' or 'soonD')
							best[key] = PickBetter(best[key], {
								creep = creep, isEnemy = isEnemy, dist = dist, walkTime = walkTime,
								windupTime = windupTime, trueStrikeTime = trueStrikeTime,
								timeToKillable = tk, isImmediate = isImmediate, cHp = cHp, myAct = myAct,
								predHp = predHpAtImpact,
								score = tk * 200.0 + cHp * 0.35 + dist * 0.12 - valBonus,
							})
						end
					end

					if not handledInWindow and nEv >= 1 and timeToDeath > valveStrikeTime
					and dist > prepStandDist + 40 and cHp <= myAct * (s.isRanged and 2.8 or 3.0)
					and not IsCreepPositionUnsafe(bot, creep, false, s, nEnemyTowers, threat, nAllyTowers) then
						best.prep = PickBetter(best.prep, {
							creep = creep, isEnemy = isEnemy, dist = dist, score = cHp + dist * 0.18 - valBonus * 0.7,
						})
					elseif not isEnemy and not handledInWindow and safeClose and (frontAmt or 0.5) > 0.54
					and cHp > myAct * 1.35 and dist <= s.attackRange + 140
					and not IsCreepPositionUnsafe(bot, creep, false, s, nEnemyTowers, threat, nAllyTowers) then
						best.chipD = PickBetter(best.chipD, { creep = creep, score = cHp + dist * 0.15 })
					end
				end
			end
		end
	end

	if canLastHit then EvaluateList(nEnemyCreeps, true) end
	EvaluateList(nAllyCreeps, false)

	local soonEImminent = best.soonE ~= nil and best.soonE.timeToKillable <= (best.soonE.trueStrikeTime + 0.42)
	local chosen = (bSupport and not canLastHit) and (best.immD or best.soonD)
		or (best.immE or (soonEImminent and best.soonE or nil) or best.immD or best.soonE or best.soonD)

	if chosen ~= nil then
		local creep, creepLoc = chosen.creep, chosen.creep:GetLocation()
		if chosen.isImmediate then
			s.lastHoldCreep = nil
			if chosen.dist > s.attackRange + 360 then bot:Action_MoveToUnit(creep)
			else IssueAttackUnit(bot, creep, true) end
			return true
		end
		if chosen.walkTime > 0.02 or (s.isRanged and safeClose and chosen.dist > prepStandDist + 55) then
			local standDist = s.isRanged and math.min(s.attackRange * (safeClose and 0.65 or 0.82), safeClose and 340.0 or 440.0) or math.min(s.attackRange * 0.90, 140.0)
			bot:Action_MoveToLocation(J.VectorTowards(creepLoc, J.GetTeamFountain(), standDist)); return true
		end
		if not bot:IsFacingLocation(creepLoc, 50) and chosen.windupTime > 0.05 then
			bot:Action_MoveToLocation(J.VectorTowards(bot:GetLocation(), creepLoc, 28)); return true
		end
		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK then
			local curT, rawD = bot:GetAttackTarget(), chosen.isEnemy and s.creepDamage or s.baseDamage
			if curT ~= creep or ((chosen.predHp or chosen.cHp) > chosen.myAct * 1.25 and chosen.timeToKillable > chosen.trueStrikeTime + 0.18
				and not J.WillKillTarget(creep, rawD, DAMAGE_TYPE_PHYSICAL, chosen.trueStrikeTime + 0.10)) then
				bot:Action_ClearActions(false)
			end
		end
		s.lastHoldCreep = creep
		return true
	end

	if best.prep ~= nil and (not best.prep.isEnemy or canLastHit) and best.prep.dist > prepStandDist + 40 then
		bot:Action_MoveToLocation(J.VectorTowards(best.prep.creep:GetLocation(), J.GetTeamFountain(), prepStandDist))
		return true
	end
	if not bSupport and best.chipD ~= nil and #(nEnemyHeroes or {}) <= 1 then
		IssueAttackUnit(bot, best.chipD.creep, true)
		return true
	end
	return false
end

-- Preserved 7.42 Features & Laning_v4 Sub-Behaviors
-- Eat Tango proactively (>=140 missing HP or <78% HP) even under DoT ticks, picking safest tree
local function ConsiderLaningTango(bot)
	if bot:HasModifier('modifier_tango_heal') then return BOT_ACTION_DESIRE_NONE, nil, -1 end
	local slot = J.FindItemSlotNotInNonbackpack(bot, 'item_tango')
	if slot < 0 then slot = J.FindItemSlotNotInNonbackpack(bot, 'item_tango_single') end
	local curHp, maxHp = GetBotHealthPair(bot)
	if slot < 0 or not ((maxHp - curHp) >= 140 or J.GetHP(bot) < 0.78) or J.GetHP(bot) <= 0.10 then
		return BOT_ACTION_DESIRE_NONE, nil, -1
	end
	local trees, nearEnemyList = bot:GetNearbyTrees(950) or {}, J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE) or {}
	local nearTowerList, fountain, bestTree, bestSc = bot:GetNearbyTowers(1400, true) or {}, J.GetTeamFountain(), nil, -1e9
	for i = 1, #trees do
		local tl = GetTreeLocation(trees[i])
		if tl ~= nil and IsLocationVisible(tl)
		and (#nearTowerList == 0 or GetUnitToLocationDistance(nearTowerList[1], tl) > 920) then
			local dBot, minEnD = GetUnitToLocationDistance(bot, tl), 9999
			for j = 1, #nearEnemyList do minEnD = math.min(minEnD, GetUnitToLocationDistance(nearEnemyList[j], tl)) end
			if minEnD >= 360 and (#nearEnemyList == 0 or dBot * 1.4 < minEnD) then
				local sc = minEnD * 0.6 - dBot - (fountain and J.GetDistance(tl, fountain) * 0.08 or 0)
				if sc > bestSc then bestSc, bestTree = sc, trees[i] end
			end
		end
	end
	if bestTree ~= nil then return BOT_ACTION_DESIRE_HIGH, bestTree, slot end
	return BOT_ACTION_DESIRE_NONE, nil, -1
end

-- Valve Laning_v4 L383-432: count non-killable enemy creeps currently aggroed onto bot
local function CountNonKillableCreepAggro(bot, s, nEnemyCreeps, nAllyCreeps, nAllyTowers, nAllyHeroes, nEnemyHeroes, canLastHit)
	local count = 0
	for i = 1, #(nEnemyCreeps or {}) do
		local c = nEnemyCreeps[i]
		if J.IsValid(c) and c:GetAttackTarget() == bot
		and GetUnitToUnitDistance(bot, c) <= math.max(120.0, SafeNumber(c:GetAttackRange(), 100) + 40.0)
		and ((not canLastHit) or not IsCreepKillableSoon(bot, c, s, nAllyCreeps, nAllyTowers, nAllyHeroes, nEnemyHeroes)) then
			count = count + 1
		end
	end
	return count
end

-- Preserved 7.42 pre-rotation rune wave shove
local function TryPreRotationWaveShove(bot, nEnemyCreeps)
	if DotaTime() >= (bot._shoveLaneForRuneUntil or 0) or nEnemyCreeps == nil or #nEnemyCreeps == 0 then return false end
	local shoveCreep, bestScore = nil, 1e9
	for i = 1, #nEnemyCreeps do
		local c = nEnemyCreeps[i]
		if J.IsValid(c) and J.CanBeAttacked(c) then
			local hp = SafeNumber(c:GetHealth(), 9999)
			local sc = string.find(c:GetUnitName() or '', 'ranged') and (hp * 0.6) or hp
			if sc < bestScore then bestScore, shoveCreep = sc, c end
		end
	end
	if J.IsValid(shoveCreep) then IssueAttackUnit(bot, shoveCreep, true); return true end
	return false
end

local function TrySafeLaneHarass(bot, s, laneAnchor, nEnemyHeroes, nEnemyCreeps, nEnemyTowers, threat, canLastHit)
	if nEnemyHeroes == nil or #nEnemyHeroes == 0 then return false end
	local botHp, isZoningSupport = J.GetHP(bot), (IsSupportRole(bot) and not canLastHit)
	local tw1, disabledTarget, bestTarget, bestHp = (nEnemyTowers ~= nil) and nEnemyTowers[1] or nil, nil, nil, 2.0
	-- Priority 0: Land follow-up right-clicks on rooted/stunned/hexed enemies (CM Frostbite + 2-3 AAs!),
	-- but NEVER drag a short-range core (e.g. 330u Luna) forward into a critical/outnumbered 2v2 creep wave!
	local shortCore = (not isZoningSupport) and (s.attackRange < 480)
	local p0MinHp = shortCore and 0.60 or 0.45
	local p0MaxWalk = shortCore and 80 or 250
	if botHp > p0MinHp and threat.posture ~= 'critical' then
		for i = 1, #nEnemyHeroes do
			local e = nEnemyHeroes[i]
			if not IsEnemyHeroUntargetableForHarass(e) and (e:IsRooted() or e:IsStunned() or e:IsHexed())
			and (not threat.outnumbered or J.GetHP(e) < 0.30)
			and GetUnitToUnitDistance(bot, e) <= s.attackRange + p0MaxWalk then
				local atkSpot = (GetUnitToUnitDistance(bot, e) > s.attackRange) and J.VectorTowards(e:GetLocation(), bot:GetLocation(), s.attackRange) or bot:GetLocation()
				local underTw = J.IsValidBuilding(tw1) and not Strategy.CanTankTowerDamage(bot, tw1) and GetUnitToLocationDistance(tw1, atkSpot) < 810
				if not underTw then disabledTarget = e; break end
			end
		end
	end
	if disabledTarget ~= nil then
		if GetUnitToUnitDistance(bot, disabledTarget) > s.attackRange then bot:Action_MoveToLocation(disabledTarget:GetLocation())
		else IssueAttackUnit(bot, disabledTarget, true) end
		return true
	end
	if isZoningSupport then
		if botHp <= 0.55 or threat.posture == 'critical' or (threat.outnumbered and botHp < 0.72) then return false end
	elseif threat.posture == 'critical' or botHp <= 0.54 or ((threat.outnumbered or threat.posture ~= 'confident') and botHp <= 0.66) then
		return false
	end
	local closeEnemyCreeps, rangedEnemies = 0, 0
	for i = 1, #(nEnemyCreeps or {}) do
		if J.IsValid(nEnemyCreeps[i]) and GetUnitToUnitDistance(bot, nEnemyCreeps[i]) < 400 then closeEnemyCreeps = closeEnemyCreeps + 1 end
	end
	for i = 1, #nEnemyHeroes do if SafeNumber(nEnemyHeroes[i]:GetAttackRange(), 150) >= 520 then rangedEnemies = rangedEnemies + 1 end end
	local creepLimit = s.isRanged and 4 or 2
	local maxStepOut = isZoningSupport and 280.0 or (s.isRanged and 250.0 or 220.0)
	local maxAnchorDist = isZoningSupport and 680.0 or 540.0
	for i = 1, #nEnemyHeroes do
		local e = nEnemyHeroes[i]
		if not IsEnemyHeroUntargetableForHarass(e) then
			local dBot = GetUnitToUnitDistance(bot, e)
			local atkSpot = (dBot > s.attackRange) and J.VectorTowards(e:GetLocation(), bot:GetLocation(), s.attackRange) or bot:GetLocation()
			local spotToAnchor = (laneAnchor ~= nil) and math.min(GetUnitToLocationDistance(e, laneAnchor), J.GetDistance(atkSpot, laneAnchor)) or 0
			if spotToAnchor < maxAnchorDist and J.GetDistance(atkSpot, bot:GetLocation()) < maxStepOut then
				local eHp = J.GetHP(e)
				local eRng = SafeNumber(e:GetAttackRange(), 150)
				local badEarlyOutrange = s.isRanged and SafeNumber(bot:GetLevel(), 1) <= 3 and (
					(eRng > s.attackRange + 15 and (s.baseDamage <= 55 or botHp < eHp))
					or (rangedEnemies >= 2 and (bot:GetMaxHealth() or 700) < 700 and dBot > s.attackRange - 20 and eHp > 0.45)
				)
				local canTankTw = J.IsValidBuilding(tw1) and Strategy.CanTankTowerDamage(bot, tw1)
				local drawHeroTowerAggro = J.IsValidBuilding(tw1) and not canTankTw and eHp >= 0.20
					and GetUnitToLocationDistance(tw1, atkSpot) < 810 and GetUnitToUnitDistance(e, tw1) < 520
				local underTower = J.IsValidBuilding(tw1) and not canTankTw and (
					drawHeroTowerAggro or (GetUnitToLocationDistance(tw1, atkSpot) < 820 and not Strategy.HasSafeTowerCreepCushion(bot, tw1))
				)
				local creepSafe = s.isRanged
					and ((dBot > 450) or (closeEnemyCreeps < creepLimit) or (eHp < 0.35))
					or ((closeEnemyCreeps < creepLimit) or (isZoningSupport and closeEnemyCreeps <= 2) or (eHp < 0.30))
				if not badEarlyOutrange and not underTower and creepSafe and eHp < bestHp then bestHp, bestTarget = eHp, e end
			end
		end
	end
	if bestTarget ~= nil then
		if GetUnitToUnitDistance(bot, bestTarget) > s.attackRange then bot:Action_MoveToLocation(bestTarget:GetLocation())
		else IssueAttackUnit(bot, bestTarget, true) end
		return true
	end
	return false
end

local function TrySafeTowerChip(bot, s, laneAnchor, nAllyCreeps, nEnemyHeroes, nEnemyTowers)
	local tw = (nEnemyTowers ~= nil) and nEnemyTowers[1] or nil
	if not J.IsValidBuilding(tw) or not J.CanBeAttacked(tw) or J.GetHP(bot) <= 0.45 then return false end
	local canTank = Strategy.CanTankTowerDamage(bot, tw)
	if tw:GetAttackTarget() == bot and not canTank then return false end
	local twRange, creepsUnderTower = SafeNumber(tw:GetAttackRange(), 700) + 60.0, 0
	for i = 1, #(nAllyCreeps or {}) do
		if J.IsValid(nAllyCreeps[i]) and GetUnitToUnitDistance(nAllyCreeps[i], tw) < twRange then creepsUnderTower = creepsUnderTower + 1 end
	end
	if (creepsUnderTower < 2 or not Strategy.HasSafeTowerCreepCushion(bot, tw)) and not canTank then return false end
	local dBot = GetUnitToUnitDistance(bot, tw)
	local atkSpot = (dBot > s.attackRange) and J.VectorTowards(tw:GetLocation(), bot:GetLocation(), s.attackRange) or bot:GetLocation()
	if laneAnchor ~= nil and J.GetDistance(atkSpot, laneAnchor) >= 650 and dBot > s.attackRange + 320 then return false end
	local enemyCount = #(nEnemyHeroes or {})
	if enemyCount == 0 or #(J.GetAlliesNearLoc(bot:GetLocation(), 1200) or {}) >= enemyCount then
		IssueAttackUnit(bot, tw, false); return true
	end
	return false
end

local function TryEmptyLaneNeutralClear(bot, lane, nEnemyHeroes, nEnemyCreeps, nAllyCreeps)
	if IsSupportRole(bot) or SafeNumber(bot:GetLevel(), 1) < 5 or J.GetHP(bot) < 0.65
	or #(nEnemyHeroes or {}) > 0 or #(nEnemyCreeps or {}) > 0 or #(nAllyCreeps or {}) > 0 then return false end
	local laneFrontLoc = GetLaneFrontLocation(GetTeam(), lane, 0)
	if laneFrontLoc == nil or GetUnitToLocationDistance(bot, laneFrontLoc) > 1600 then return false end
	local campCreep = (bot:GetNearbyNeutralCreeps(800) or {})[1]
	if not J.IsValid(campCreep) then return false end
	local cName = campCreep:GetUnitName() or ''
	if SafeNumber(bot:GetLevel(), 1) < 7 and (string.find(cName, 'ancient') ~= nil or SafeNumber(campCreep:GetMaxHealth(), 0) > 1100) then return false end
	local allies = GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}
	for i = 1, #allies do
		local a = allies[i]
		if J.IsValidHero(a) and a ~= bot and not a:IsIllusion() and GetUnitToUnitDistance(a, campCreep) <= 700 and ((not a:IsBot()) or J.IsCore(a)) then return false end
	end
	IssueAttackUnit(bot, campCreep, true); return true
end

function M.OnStart(bot, state) GetState(bot, state).lastHoldCreep = nil end
function M.OnEnd(bot, state) GetState(bot, state).lastHoldCreep = nil end
local function HasSafeImmediateLastHit(bot, s, laningThreat)
	local hp = J.GetHP(bot)
	local hurtNearEnemy = hp < 0.46 and bot:WasRecentlyDamagedByAnyHero(2.0) and #(bot:GetNearbyHeroes(700, true, BOT_MODE_NONE) or {}) >= 1
	if bot:IsDisarmed() or hp < 0.36 or hurtNearEnemy or laningThreat.posture == 'critical'
	or (laningThreat.heroAttackers or 0) >= 2 then return false end
	local tw = (bot:GetNearbyTowers(1000, true) or {})[1]
	local twList = tw and { tw } or nil
	if CanBotLastHitEnemyCreeps(bot) then
		local creeps = bot:GetNearbyLaneCreeps(math.min(1150, s.attackRange + 340), true) or {}
		for i = 1, #creeps do
			local c = creeps[i]
			if J.IsValid(c) and J.CanBeAttacked(c) and GetUnitToUnitDistance(bot, c) <= s.attackRange + 320 then
				local myAct = SafeNumber(c:GetActualIncomingDamage(s.creepDamage, DAMAGE_TYPE_PHYSICAL), s.creepDamage * 0.85)
				if (SafeNumber(c:GetHealth(), 9999) <= myAct * 1.15
					or J.WillKillTarget(c, s.creepDamage, DAMAGE_TYPE_PHYSICAL, J.GetAttackProDelayTime(bot, c) + 0.32))
				and not IsCreepPositionUnsafe(bot, c, true, s, twList, laningThreat) then return true end
			end
		end
	end
	if IsCoreRole(bot) and J.GetHP(bot) >= 0.50 then
		local allies = bot:GetNearbyLaneCreeps(math.min(1050, s.attackRange + 260), false) or {}
		for i = 1, #allies do
			local c = allies[i]
			if J.IsValid(c) and J.CanBeAttacked(c) and J.GetHP(c) < 0.495
			and string.find(c:GetUnitName() or '', 'npc_dota_creep_') ~= nil
			and GetUnitToUnitDistance(bot, c) <= s.attackRange + 240 then
				local myAct = SafeNumber(c:GetActualIncomingDamage(s.baseDamage, DAMAGE_TYPE_PHYSICAL), s.baseDamage * 0.85)
				if SafeNumber(c:GetHealth(), 9999) <= myAct * 1.12
				and not IsCreepPositionUnsafe(bot, c, true, s, twList, laningThreat) then return true end
			end
		end
	end
	return false
end

function M.GetDesire(bot, state)
	if not IsValidLaningBot(bot) then return BOT_MODE_DESIRE_NONE end
	local s = GetState(bot, state); RefreshBotCombatStats(bot, s)
	local lane, botLV = M.GetBotTargetLane(bot, s), SafeNumber(bot:GetLevel(), 1)
	local currentTime = (GetGameMode() == 23) and (DotaTime() * 1.65) or DotaTime()
	if currentTime < 0 then s.tangoDesire = BOT_ACTION_DESIRE_NONE; return BOT_MODE_DESIRE_NONE end
	if J.GetEnemiesAroundAncient(bot, 3200) > 0 then return BOT_MODE_DESIRE_NONE end
	local laningThreat = Strategy.EvaluateLaningThreat(bot); s.lastThreat = laningThreat
	if laningThreat.posture == 'critical' then return BOT_MODE_DESIRE_NONE end
	if Strategy.GetTormentorLockLevel() == 'hard' or Strategy.IsRoshanCommitted()
	or Strategy.ShouldJoinPushCampaign(bot) or J.Utils.IsTeamPushingSecondTierOrHighGround(bot)
	or (IsSupportRole(bot) and StackPull.ShouldYieldToStackPull ~= nil and StackPull.ShouldYieldToStackPull(bot)) then return BOT_MODE_DESIRE_NONE end
	s.tangoDesire, s.tangoTarget, s.tangoSlot = ConsiderLaningTango(bot)
	if s.tangoDesire > 0 and J.IsInLaningPhase() then return BOT_MODE_DESIRE_HIGH end
	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then return 1.0 end
	local nInRangeEnemy = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE) or {}
	local bHasImmCS = J.IsInLaningPhase() and HasSafeImmediateLastHit(bot, s, laningThreat)
	if #nInRangeEnemy >= 1 then
		local alliesAtk, hasAllyAtk = bot:GetNearbyHeroes(900, false, BOT_MODE_ATTACK) or {}, false
		for i = 1, #alliesAtk do if alliesAtk[i] ~= bot then hasAllyAtk = true break end end
		for i = 1, #nInRangeEnemy do
			local e = nInRangeEnemy[i]
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) then
				local eDist, eHp, eDis = GetUnitToUnitDistance(bot, e), J.GetHP(e), (e:IsStunned() or e:IsRooted() or e:IsHexed())
				if hasAllyAtk and eDist < 950 and ((not IsCoreRole(bot)) or (not bHasImmCS and J.GetHP(bot) >= 0.55 and (eHp < 0.62 or eDis or eDist < 580))) then return 0.15 end
				if eDist < 900 and ((not IsCoreRole(bot) and (eHp < 0.45 or eDis)) or (not bHasImmCS and J.GetHP(bot) >= 0.52 and (eHp < 0.30 or (eDis and eHp < 0.55)))) then return 0.14 end
			end
		end
	end
	if bHasImmCS then return 0.84 end
	local hpScale = ((#nInRangeEnemy == 0) or bot:HasModifier('modifier_tower_aura_bonus')) and 1.0 or RemapValClamped(J.GetHP(bot), 0.15, 0.42, 0.55, 1.0)
	if currentTime <= 10 then return 0.268 * hpScale end
	if currentTime <= 10 * 60 then
		if IsCoreRole(bot) then return (laningThreat.posture == 'confident' and J.GetHP(bot) >= 0.48 and not laningThreat.outnumbered) and 0.76 or (0.66 * hpScale) end
		return (Strategy.IsOnlyAllyHoldingLane(bot, lane) and 0.64 or 0.58) * hpScale
	end
	if currentTime <= 12 * 60 and botLV <= 11 then return 0.36 * hpScale end
	if botLV <= 14 and J.GetCoresAverageNetworth() < 7000 then return 0.20 * hpScale end
	if J.Utils and J.Utils.GameStates then J.Utils.GameStates.passiveLaningTime = true end
	return 0.01
end

function M.Think(bot, state)
	if not IsValidLaningBot(bot) or J.CanNotUseAction(bot) or bot:IsUsingAbility() or bot:IsChanneling() then return end
	local s = GetState(bot, state); RefreshBotCombatStats(bot, s)
	local lane, now = M.GetBotTargetLane(bot, s), DotaTime()
	if now < 0 or GetGameState() ~= GAME_STATE_GAME_IN_PROGRESS then
		if now >= s.nextLaneMoveTime then
			local preLoc = GetLaneFrontLocation(GetTeam(), lane, -300)
			if preLoc ~= nil then bot:Action_MoveToLocation(preLoc + RandomVector(90)); s.nextLaneMoveTime = now + RandomFloat(0.6, 1.1) end
		end
		return
	end
	if s.tangoDesire and s.tangoDesire > 0 and s.tangoTarget ~= nil and s.tangoSlot >= 0 then
		local hItem = bot:GetItemInSlot(s.tangoSlot)
		if hItem ~= nil and not hItem:IsNull() then
			bot:Action_UseAbilityOnTree(hItem, s.tangoTarget)
			s.tangoDesire, s.tangoTarget = BOT_ACTION_DESIRE_NONE, nil
			return
		end
	end

	local nAllyCreeps, nEnemyCreeps = bot:GetNearbyLaneCreeps(1400, false) or {}, bot:GetNearbyLaneCreeps(1400, true) or {}
	local nAllyHeroes, nEnemyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE) or {}, bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE) or {}
	local nEnemyTowers, nAllyTowers = bot:GetNearbyTowers(1200, true) or {}, bot:GetNearbyTowers(1200, false) or {}
	local threat = Strategy.EvaluateLaningThreat(bot); s.lastThreat = threat
	-- 2. Valve L339 + 7.42 safety: enemy tower targeting us OR critical threat -> step back -550u
	local tw1 = nEnemyTowers[1]
	if (J.IsValidBuilding(tw1) and tw1:GetAttackTarget() == bot and not Strategy.CanTankTowerDamage(bot, tw1)) or threat.posture == 'critical' then
		local curInfo = GetAmountAlongLane(lane, bot:GetLocation())
		local safeLoc = (curInfo ~= nil and type(curInfo.amount) == 'number') and GetPointBehindLaneAmount(lane, curInfo.amount, 550.0, GetLocalLaneScale(lane, curInfo.amount)) or GetLaneFrontLocation(GetTeam(), lane, -800)
		if J.IsValidBuilding(tw1) and GetUnitToLocationDistance(tw1, safeLoc) < 840 then safeLoc = J.VectorAway(bot:GetLocation(), tw1:GetLocation(), 880) end
		bot:Action_MoveToLocation(safeLoc); return
	end
	-- 3. Enemy tower perimeter guard (proactively pull out before the last tanking creep dies)
	if J.IsValidBuilding(tw1) and GetUnitToUnitDistance(bot, tw1) < 810 and not Strategy.HasSafeTowerCreepCushion(bot, tw1) and not Strategy.CanTankTowerDamage(bot, tw1) then
		bot:Action_MoveToLocation(J.VectorAway(bot:GetLocation(), tw1:GetLocation(), 880)); return
	end
	local laneAnchor, frontAmt, unitsPerAmount = ComputeLaneAnchor(bot, lane, s, nAllyCreeps, nEnemyCreeps, nAllyHeroes, nEnemyHeroes, nEnemyTowers, threat)
	-- Post-laning LANE(0.01) half-court guard: never march idle supports/cores SOLO across river into enemy territory!
	if not J.IsInLaningPhase() and laneAnchor ~= nil and Strategy.CanSoloCrossHalfCourt ~= nil and not Strategy.CanSoloCrossHalfCourt(bot, laneAnchor) then
		local ancLocL, bestCoreL, bestCoreD = GetAncient(GetTeam()):GetLocation(), nil, 99999
		if not IsCoreRole(bot) then
			for i = 1, 5 do
				local m = GetTeamMember(i)
				if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion() and J.IsCore(m)
				and Strategy.CanSoloCrossHalfCourt(bot, m:GetLocation()) then
					local dm = GetUnitToUnitDistance(bot, m); if dm < bestCoreD then bestCoreD, bestCoreL = dm, m:GetLocation() end
				end
			end
		end
		laneAnchor = bestCoreL ~= nil and J.VectorTowards(bestCoreL, ancLocL, 550) or J.VectorTowards(GetLaneFrontLocation(GetTeam(), lane, -1200), ancLocL, 1400)
		if not Strategy.CanSoloCrossHalfCourt(bot, laneAnchor) then laneAnchor = ancLocL + (laneAnchor - ancLocL) * 0.45 end
	end
	s.lastAnchorLoc = laneAnchor
	if not bot:IsDisarmed() then
		local canLastHit = CanBotLastHitEnemyCreeps(bot)
		-- 4. Preserve an active lethal last-hit or deny swing mid-windup (NEVER cancel lethal swing!)
		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK or (bot.GetAnimActivity and bot:GetAnimActivity() == 1503) then
			local curT = bot:GetAttackTarget()
			if J.IsValid(curT) and curT:IsCreep() and GetUnitToUnitDistance(bot, curT) <= s.attackRange + 120 then
				local isEnemyCreep = curT:GetTeam() ~= bot:GetTeam()
				if (isEnemyCreep and canLastHit) or (not isEnemyCreep and J.GetHP(curT) < 0.50) then
					local rawD = isEnemyCreep and s.creepDamage or s.baseDamage
					local estAct = SafeNumber(curT:GetActualIncomingDamage(rawD, DAMAGE_TYPE_PHYSICAL), rawD * 0.85)
					if SafeNumber(curT:GetHealth(), 9999) <= estAct * 1.55
					or J.WillKillTarget(curT, rawD, DAMAGE_TYPE_PHYSICAL, J.GetAttackProDelayTime(bot, curT) + 0.12) then return end
				end
			end
		end
		if TryPreRotationWaveShove(bot, nEnemyCreeps) then return end
		if TryLastHitOrDeny(bot, s, laneAnchor, frontAmt, nAllyCreeps, nEnemyCreeps, nAllyHeroes, nEnemyHeroes, nEnemyTowers, nAllyTowers, threat, canLastHit) then return end
		local hasDisabledPunish = false
		for i = 1, #(nEnemyHeroes or {}) do
			local e = nEnemyHeroes[i]
			if not IsEnemyHeroUntargetableForHarass(e) and (e:IsRooted() or e:IsStunned() or e:IsHexed()) and GetUnitToUnitDistance(bot, e) <= s.attackRange + 260 then hasDisabledPunish = true; break end
		end
		if hasDisabledPunish and TrySafeLaneHarass(bot, s, laneAnchor, nEnemyHeroes, nEnemyCreeps, nEnemyTowers, threat, canLastHit) then return end
		if CountNonKillableCreepAggro(bot, s, nEnemyCreeps, nAllyCreeps, nAllyTowers, nAllyHeroes, nEnemyHeroes, canLastHit) >= 2 then
			local curInfo = GetAmountAlongLane(lane, bot:GetLocation())
			local baseAmt = (curInfo ~= nil and type(curInfo.amount) == 'number') and curInfo.amount or frontAmt
			bot:Action_MoveToLocation(GetPointBehindLaneAmount(lane, baseAmt, 500.0, unitsPerAmount))
			return
		end
		local distToAnchor = (laneAnchor ~= nil) and GetUnitToLocationDistance(bot, laneAnchor) or 0
		if distToAnchor <= 550 then
			if TrySafeLaneHarass(bot, s, laneAnchor, nEnemyHeroes, nEnemyCreeps, nEnemyTowers, threat, canLastHit) then return end
			if TrySafeTowerChip(bot, s, laneAnchor, nAllyCreeps, nEnemyHeroes, nEnemyTowers) then return end
		end
		if TryEmptyLaneNeutralClear(bot, lane, nEnemyHeroes, nEnemyCreeps, nAllyCreeps) then return end
	end
	if laneAnchor ~= nil and now >= s.nextLaneMoveTime then
		local distToAnchor = GetUnitToLocationDistance(bot, laneAnchor)
		if distToAnchor > 900 then bot:Action_MoveToLocation(laneAnchor); s.nextLaneMoveTime = now + RandomFloat(0.45, 0.70)
		elseif distToAnchor > 165 then bot:Action_MoveToLocation(laneAnchor + RandomVector(55)); s.nextLaneMoveTime = now + RandomFloat(0.25, 0.42)
		else bot:Action_MoveToLocation(laneAnchor + RandomVector(75)); s.nextLaneMoveTime = now + RandomFloat(1.05, 1.65) end
	end
end

return M
