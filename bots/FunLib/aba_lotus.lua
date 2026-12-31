-- ============================================================================
-- aba_lotus.lua
-- Patch 7.42 Lotus Pool capture helper invoked from mode_rune_generic.lua
-- (Dota 2's bot engine does NOT script-load mode_lotus_pool_generic.lua for
--  slot 30, just as it does not load mode_wisdom_shrine_generic.lua for slot 29;
--  running both inside mode_rune_generic.lua guarantees reliable execution.)
--
-- Verified 7.42 VPK mechanics (pak01_dir.vpk & maps/dota.vpk):
--   * ability_lotus_pool is DOTA_ABILITY_BEHAVIOR_PASSIVE (radius = 350u)
--   * Standing uncontested inside the pool automatically picks up Healing
--     Lotuses (first pickup 1.5s, subsequent stacked pickups 0.3-0.45s)
--   * Spawns every 3:00 (Turbo: 1:30), starting at 3:00 (Turbo: 1:30)
--   * Exact 7.42 VPK pool origins:
--       Top pool (Dire side):    Vector(-7548.3,  4209.1,  98.0)
--       Bot pool (Radiant side): Vector( 7504.0, -4404.7, 101.0)
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local StackPull = require(GetScriptDirectory() .. '/FunLib/aba_stack_pull')
local Customize = require(GetScriptDirectory() .. '/Customize/general')

local L = {}

local STAND_RADIUS = 190       -- well inside 350u passive capture aura
local PRESTAGE_LEAD = 12.0     -- arrive ~12s before spawn
local EMPTY_STAY_TIMEOUT = 3.2 -- if uncontested inside pool for 3.2s with no gain, mark collected
local EXTRA_STACK_GRACE = 0.75 -- wait briefly after 1st pickup in case multiple lotuses stacked

-- Exact 7.42 VPK fallback coordinates (dynamically refreshed from live npc_dota_lotus_pool units)
local FALLBACK_POOLS = {
	top = Vector(-7548.3,  4209.1,  98.0),
	bot = Vector( 7504.0, -4404.7, 101.0),
}

-- Per-bot state keyed by PlayerID (safe across shared team Lua VM!)
local BotStates = {}

local function GetBotState(bot)
	local pid = bot:GetPlayerID()
	local bs = BotStates[pid]
	if bs == nil then
		bs = {
			activePoolKey = nil,
			activePoolLoc = nil,
			activePoolUnit = nil,
			activeCycle = 0,
			enteredPoolAt = 0,
			initialLotusScore = 0,
			extraCollectUntil = 0,
		}
		BotStates[pid] = bs
	end
	return bs
end

local function GetSharedLotusState()
	J.Utils.GameStates = J.Utils.GameStates or {}
	local st = J.Utils.GameStates.lotusPools
	if st == nil then
		st = {
			lastScan = -100,
			pools = {
				top = { key = "top", loc = FALLBACK_POOLS.top, unit = nil, lastCollectedCycle = 0, lastCheckedAt = -100 },
				bot = { key = "bot", loc = FALLBACK_POOLS.bot, unit = nil, lastCollectedCycle = 0, lastCheckedAt = -100 },
			},
		}
		J.Utils.GameStates.lotusPools = st
	end
	return st
end

local function RefreshPools()
	local st = GetSharedLotusState()
	local now = DotaTime()
	if now - st.lastScan < 2.0 then
		return st
	end
	st.lastScan = now

	for _, unit in pairs(GetUnitList(UNIT_LIST_ALL) or {}) do
		if unit ~= nil and not unit:IsNull() and unit:GetUnitName() == 'npc_dota_lotus_pool' then
			local loc = unit:GetLocation()
			if loc ~= nil then
				if loc.x < 0 then
					st.pools.top.loc = loc
					st.pools.top.unit = unit
				else
					st.pools.bot.loc = loc
					st.pools.bot.unit = unit
				end
			end
		end
	end
	return st
end

local function GetPoolObservableStacks(unit)
	if unit == nil or unit:IsNull() then return nil end
	local ok, stacks = pcall(function()
		if unit:HasModifier('modifier_passive_lotus_pool_building') then
			local idx = unit:GetModifierByName('modifier_passive_lotus_pool_building')
			if idx ~= nil and idx >= 0 then
				return unit:GetModifierStackCount(idx)
			end
		end
		return nil
	end)
	if ok and type(stacks) == "number" then
		return stacks
	end
	return nil
end

local function CountLotusScore(u)
	local score = 0
	for slot = 0, 8 do
		local item = u:GetItemInSlot(slot)
		if item ~= nil then
			local name = item:GetName()
			local charges = item:GetCurrentCharges() or 1
			if charges <= 0 then charges = 1 end
			if name == 'item_famango' then
				score = score + charges
			elseif name == 'item_great_famango' then
				score = score + charges * 3
			elseif name == 'item_greater_famango' then
				score = score + charges * 6
			end
		end
	end
	return score
end

local function CanHoldLotus(u)
	for slot = 0, 8 do
		local item = u:GetItemInSlot(slot)
		if item == nil then
			return true
		end
		local name = item:GetName()
		if name == 'item_famango' or name == 'item_great_famango' or name == 'item_greater_famango' then
			return true
		end
	end
	return false
end

local function IsHumanTakingPoolUncontested(poolLoc)
	local enemiesNear = J.GetEnemiesNearLoc(poolLoc, 1100)
	if #enemiesNear > 0 then
		return false -- enemy contesting -> help human!
	end
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m:IsAlive() and not m:IsBot() then
			if GetUnitToLocationDistance(m, poolLoc) <= 550 then
				return true
			end
		end
	end
	return false
end

local function IsBestOrBackupClaimant(bot, poolLoc, maxRange)
	local myDist = GetUnitToLocationDistance(bot, poolLoc)
	if myDist > maxRange then return false, false end

	local myPos = J.GetPosition(bot)
	local myScore = myDist + (myPos >= 4 and 0 or (myPos == 3 and 750 or (myPos == 1 and 950 or 1600)))

	local bestMember = bot
	local bestScore = myScore
	local enemiesNear = J.GetEnemiesNearLoc(poolLoc, 1200)

	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m:IsAlive() and m:IsBot() and m ~= bot then
			if CanHoldLotus(m) and J.GetHP(m) >= 0.45 and not Strategy.IsAssignedDefender(m) then
				local d = GetUnitToLocationDistance(m, poolLoc)
				if d <= maxRange then
					local p = J.GetPosition(m)
					local sc = d + (p >= 4 and 0 or (p == 3 and 750 or (p == 1 and 950 or 1600)))
					if sc < bestScore then
						bestScore = sc
						bestMember = m
					end
				end
			end
		end
	end

	if bestMember == bot then
		return true, false
	end

	-- If enemy is visibly contesting the pool, allow a nearby lane partner within 1400u to back up!
	if #enemiesNear >= 1 and myDist <= 1400 and myPos ~= 2 then
		return true, true
	end

	return false, false
end

local function IsSuitableForLotus(bot)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion() or bot:IsInvulnerable() then
		return false
	end
	if J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		return false
	end
	if not CanHoldLotus(bot) then
		return false
	end
	if J.GetHP(bot) < 0.45 then
		return false
	end

	-- Yield to critical macro commitments (Tormentor / Roshan / Push Campaign / Base Defense)
	if Strategy.GetTormentorLockLevel() ~= "none" or Strategy.IsRoshanCommitted() then
		return false
	end
	if Strategy.ShouldJoinPushCampaign(bot) then
		return false
	end

	local team = GetTeam()
	local anc = GetAncient(team)
	if J.Utils.CountEnemyHeroesOnHighGround(team) >= 1
	or (anc ~= nil and J.Utils.CountEnemyHeroesNear(anc:GetLocation(), 2600) >= 1) then
		return false
	end
	if Strategy.IsAssignedDefender(bot) then
		return false
	end

	local mode = bot:GetActiveMode()
	local modeDesire = bot:GetActiveModeDesire()
	if (J.IsRetreating(bot) and modeDesire > BOT_MODE_DESIRE_MODERATE)
	or J.IsDefending(bot)
	or J.IsDoingRoshan(bot)
	or J.IsDoingTormentor(bot)
	or mode == BOT_MODE_DEFEND_ALLY
	then
		return false
	end

	return true
end

local function EvaluatePoolCandidate(bot)
	local now = DotaTime()
	local turbo = J.IsModeTurbo()
	local interval = turbo and 90 or 180
	-- First lotus spawns at 3:00 (Turbo 1:30); start pre-staging 12s before
	if now < interval - PRESTAGE_LEAD then
		return nil, 0, "too_early", 0
	end

	-- After 18m (Turbo 9m), only supports passing close by (<=1100u) grab lotuses; never hike 3200u while behind/down!
	local lateCutoff = turbo and (9 * 60) or (18 * 60)
	local isLate = now >= lateCutoff
	local myPos = J.GetPosition(bot)
	if isLate and myPos <= 3 then
		return nil, 0, "late_core_skip", 0
	end

	local st = RefreshPools()
	local curCycle = math.floor(now / interval)
	local nextCycle = curCycle + 1
	local nextSpawnAt = nextCycle * interval
	local inPrestage = (nextSpawnAt - now) <= PRESTAGE_LEAD
	local justSpawned = (curCycle >= 1) and ((now - curCycle * interval) <= 18.0)

	-- Yield non-urgent leftover lotus checks to an active/imminent pull or stack so supports never
	-- abandon a timed pull mid-flight to hike 2,500u to check an old pool!
	if not inPrestage and not justSpawned and StackPull.ShouldYieldToStackPull ~= nil and StackPull.ShouldYieldToStackPull(bot) then
		return nil, 0, "yield_stack_pull", 0
	end

	local maxRange = isLate and 1100 or (myPos >= 4 and 3000 or (myPos <= 2 and not J.IsInLaningPhase() and 1000 or 2200))
	if not J.IsInLaningPhase() and (Strategy.IsTeamDownHeroes() or Strategy.IsTeamBehind()) then
		maxRange = math.min(maxRange, 1300)
	end
	if now >= 0 and J.IsInLaningPhase() and Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane()) then
		maxRange = math.min(maxRange, 1100)
	end
	local bestPool = nil
	local bestDesire = 0
	local bestCycle = curCycle
	local bestReason = "none"

	for _, key in ipairs({ "top", "bot" }) do
		local pool = st.pools[key]
		local stacks = GetPoolObservableStacks(pool.unit)
		local hasKnownLotus = (stacks ~= nil and stacks > 0)
		local cycleReady = (curCycle >= 1 and pool.lastCollectedCycle < curCycle and (stacks == nil or stacks > 0))
		local targetCycle = cycleReady and curCycle or (inPrestage and nextCycle or 0)

		if hasKnownLotus or cycleReady or inPrestage then
			if not IsHumanTakingPoolUncontested(pool.loc) then
				local okClaim, isBackup = IsBestOrBackupClaimant(bot, pool.loc, maxRange)
				if okClaim then
					-- Safety check: don't feed into an unwinnable fight over a lotus
					local fight = Strategy.EvaluateAreaFight(pool.loc, 1300, bot)
					if fight.enemyCount == 0 or fight.ratio >= 0.80 then
						local dist = GetUnitToLocationDistance(bot, pool.loc)
						local desire = RemapValClamped(dist, maxRange, 0, 0.68, 0.86)
						if hasKnownLotus or cycleReady then
							desire = math.min(0.88, desire + 0.05)
						end
						if isBackup then
							desire = math.min(0.84, desire)
						end
						if desire > bestDesire then
							bestDesire = desire
							bestPool = pool
							bestCycle = (targetCycle > 0) and targetCycle or math.max(1, curCycle)
							bestReason = hasKnownLotus and ("lotus_stacks_" .. tostring(stacks))
								or (cycleReady and "lotus_ready" or "lotus_prestage")
						end
					end
				end
			end
		end
	end

	return bestPool, bestDesire, bestReason, bestCycle
end

function L.GetDesire(bot)
	local bs = GetBotState(bot)
	if not IsSuitableForLotus(bot) then
		bs.activePoolKey = nil
		return BOT_MODE_DESIRE_NONE, "unsuitable"
	end

	-- If already inside the pool finishing a multi-lotus pickup, hold briefly
	if bs.activePoolKey ~= nil and bs.extraCollectUntil > 0 and DotaTime() < bs.extraCollectUntil then
		return 0.88, "lotus_stack_grace"
	end

	local pool, desire, reason, cycle = EvaluatePoolCandidate(bot)
	if pool ~= nil and desire > 0 then
		if bs.activePoolKey ~= pool.key then
			bs.activePoolKey = pool.key
			bs.activePoolLoc = pool.loc
			bs.activePoolUnit = pool.unit
			bs.activeCycle = cycle
			bs.enteredPoolAt = 0
			bs.initialLotusScore = CountLotusScore(bot)
			bs.extraCollectUntil = 0
		else
			bs.activePoolLoc = pool.loc
			bs.activePoolUnit = pool.unit
			bs.activeCycle = cycle
		end
		return desire, reason
	end

	bs.activePoolKey = nil
	bs.activePoolLoc = nil
	bs.activePoolUnit = nil
	return BOT_MODE_DESIRE_NONE, reason
end

function L.HasActiveTarget(bot)
	local bs = GetBotState(bot)
	return bs.activePoolKey ~= nil and bs.activePoolLoc ~= nil
end

function L.OnStart(bot)
	local bs = GetBotState(bot)
	bs.enteredPoolAt = 0
	bs.initialLotusScore = CountLotusScore(bot)
	bs.extraCollectUntil = 0
end

function L.OnEnd(bot)
	local bs = GetBotState(bot)
	bs.activePoolKey = nil
	bs.activePoolLoc = nil
	bs.activePoolUnit = nil
	bs.enteredPoolAt = 0
	bs.extraCollectUntil = 0
end

function L.Think(bot)
	local bs = GetBotState(bot)
	if bs.activePoolKey == nil or bs.activePoolLoc == nil then return false end
	if J.CanNotUseActionExceptQueue(bot) then return true end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "lotus_pool") then return true end

	local now = DotaTime()
	local turbo = J.IsModeTurbo()
	local interval = turbo and 90 or 180
	local st = GetSharedLotusState()
	local pool = st.pools[bs.activePoolKey]
	if pool == nil then return false end

	-- Abort immediately if fight around pool turns unwinnable
	local fight = Strategy.EvaluateAreaFight(bs.activePoolLoc, 1300, bot)
	if fight.enemyCount > 0 and fight.ratio < 0.78 then
		bs.activePoolKey = nil
		return false
	end

	local dist = GetUnitToLocationDistance(bot, bs.activePoolLoc)

	-- If enemy is contesting inside the 350u ring and we are stronger, zone/attack them!
	local enemiesInPool = J.GetEnemiesNearLoc(bs.activePoolLoc, 500)
	if #enemiesInPool > 0 and fight.ratio >= 0.85 then
		local targetEnemy = nil
		for _, e in ipairs(enemiesInPool) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e) then
				targetEnemy = e
				break
			end
		end
		if targetEnemy ~= nil then
			if dist > STAND_RADIUS + 80 then
				bot:Action_MoveToLocation(bs.activePoolLoc)
			else
				bot:SetTarget(targetEnemy)
				bot:Action_AttackUnit(targetEnemy, true)
			end
			return true
		end
	end

	-- Walk into the passive capture ring (radius 350u; stand within 190u)
	if dist > STAND_RADIUS then
		bs.enteredPoolAt = 0
		bot:Action_MoveToLocation(bs.activePoolLoc)
		return true
	end

	-- Inside the capture ring: track lotus pickup & empty-pool timeout
	if bs.enteredPoolAt == 0 then
		bs.enteredPoolAt = now
		bs.initialLotusScore = CountLotusScore(bot)
	end

	local curScore = CountLotusScore(bot)
	local stacks = GetPoolObservableStacks(pool.unit)
	local spawnTime = bs.activeCycle * interval

	-- Detected a new lotus arriving in inventory!
	if curScore > bs.initialLotusScore then
		bs.initialLotusScore = curScore
		if stacks ~= nil and stacks <= 0 then
			pool.lastCollectedCycle = math.max(pool.lastCollectedCycle, math.floor(now / interval))
			bs.extraCollectUntil = 0
			bs.activePoolKey = nil
			return true
		end
		bs.extraCollectUntil = now + EXTRA_STACK_GRACE
	elseif bs.extraCollectUntil > 0 and now >= bs.extraCollectUntil then
		pool.lastCollectedCycle = math.max(pool.lastCollectedCycle, math.floor(now / interval))
		bs.extraCollectUntil = 0
		bs.activePoolKey = nil
		return true
	end

	-- If past spawn time and pool is visibly empty (or uncontested for 3.2s with no gain), mark collected
	if now >= spawnTime + 1.0 then
		if (stacks ~= nil and stacks <= 0 and now - bs.enteredPoolAt >= 0.6)
		or (#enemiesInPool == 0 and now - bs.enteredPoolAt >= EMPTY_STAY_TIMEOUT) then
			pool.lastCollectedCycle = math.max(pool.lastCollectedCycle, math.floor(now / interval))
			bs.extraCollectUntil = 0
			bs.activePoolKey = nil
			return true
		end
	end

	-- Hold position cleanly inside the ring to complete passive capture
	if dist > 90 then
		bot:Action_MoveToLocation(bs.activePoolLoc)
	end
	return true
end

return L
