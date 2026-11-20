-- ============================================================================
-- mode_lotus_pool_generic.lua (Engine Mode Slot 30: BOT_MODE_LOTUS_POOL)
-- Patch 7.42 Lotus Pool mechanics (verified from pak01_dir.vpk & maps/dota.vpk):
--   * ability_lotus_pool is DOTA_ABILITY_BEHAVIOR_PASSIVE (radius = 350u)
--   * Standing uncontested inside the pool automatically picks up Healing
--     Lotuses (first pickup 1.5s, subsequent stacked pickups 0.3-0.45s)
--   * Spawns every 3:00 (Turbo: 1:30), starting at 3:00 (Turbo: 1:30)
--   * Exact 7.42 VPK pool origins:
--       Top pool (Dire side):    Vector(-7548.3,  4209.1,  98.0)
--       Bot pool (Radiant side): Vector( 7504.0, -4404.7, 101.0)
-- ============================================================================

local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local Customize = require(GetScriptDirectory() .. '/Customize/general')

local STAND_RADIUS = 190       -- well inside 350u passive capture aura
local PRESTAGE_LEAD = 12.0     -- arrive ~12s before spawn
local EMPTY_STAY_TIMEOUT = 3.2 -- if uncontested inside pool for 3.2s with no gain, mark collected
local EXTRA_STACK_GRACE = 0.75 -- wait briefly after 1st pickup in case multiple lotuses stacked

-- Exact 7.42 VPK fallback coordinates (dynamically refreshed from live npc_dota_lotus_pool units)
local FALLBACK_POOLS = {
	top = Vector(-7548.3,  4209.1,  98.0),
	bot = Vector( 7504.0, -4404.7, 101.0),
}

-- Per-bot local state
local activePoolKey = nil
local activePoolLoc = nil
local activePoolUnit = nil
local activeCycle = 0
local enteredPoolAt = 0
local initialLotusScore = 0
local extraCollectUntil = 0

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

local function IsBestOrBackupClaimant(poolLoc, maxRange)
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

local function IsSuitableForLotus()
	if not bot:IsAlive() or bot:IsIllusion() or bot:IsInvulnerable() then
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

	local team = GetTeam()
	local anc = GetAncient(team)
	if J.Utils.CountEnemyHeroesOnHighGround(team) >= 1
	or (anc ~= nil and J.Utils.CountEnemyHeroesNear(anc:GetLocation(), 2600) >= 1) then
		return false
	end
	if Strategy.IsAssignedDefender(bot) then
		return false
	end

	-- Don't peel off from a committed team push campaign
	local camp = Strategy.GetActivePushCampaign()
	if camp ~= nil and camp.active then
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

local function EvaluatePoolCandidate()
	local now = DotaTime()
	local turbo = J.IsModeTurbo()
	local interval = turbo and 90 or 180
	-- First lotus spawns at 3:00 (Turbo 1:30); start pre-staging 12s before
	if now < interval - PRESTAGE_LEAD then
		return nil, 0, "too_early"
	end

	-- After 30m (Turbo 20m), only supports passing close by grab lotuses
	local lateCutoff = turbo and (20 * 60) or (30 * 60)
	local isLate = now >= lateCutoff
	local myPos = J.GetPosition(bot)
	if isLate and myPos <= 3 then
		return nil, 0, "late_core_skip"
	end

	local st = RefreshPools()
	local curCycle = math.floor(now / interval)
	local nextCycle = curCycle + 1
	local nextSpawnAt = nextCycle * interval
	local inPrestage = (nextSpawnAt - now) <= PRESTAGE_LEAD

	local maxRange = isLate and 1300 or (myPos >= 4 and 2800 or 2100)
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
				local okClaim, isBackup = IsBestOrBackupClaimant(pool.loc, maxRange)
				if okClaim then
					-- Safety check: don't feed into an unwinnable fight over a lotus
					local fight = Strategy.EvaluateAreaFight(pool.loc, 1300, bot)
					if fight.enemyCount == 0 or fight.ratio >= 0.80 then
						local dist = GetUnitToLocationDistance(bot, pool.loc)
						local desire = RemapValClamped(dist, maxRange, 0, 0.62, 0.84)
						if hasKnownLotus or cycleReady then
							desire = math.min(0.86, desire + 0.05)
						end
						if isBackup then
							desire = math.min(0.82, desire)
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

function GetDesire()
	if not IsSuitableForLotus() then
		activePoolKey = nil
		return BOT_MODE_DESIRE_NONE
	end

	-- If already inside the pool finishing a multi-lotus pickup, hold briefly
	if activePoolKey ~= nil and extraCollectUntil > 0 and DotaTime() < extraCollectUntil then
		return 0.86
	end

	local pool, desire, _, cycle = EvaluatePoolCandidate()
	if pool ~= nil and desire > 0 then
		if activePoolKey ~= pool.key then
			activePoolKey = pool.key
			activePoolLoc = pool.loc
			activePoolUnit = pool.unit
			activeCycle = cycle
			enteredPoolAt = 0
			initialLotusScore = CountLotusScore(bot)
			extraCollectUntil = 0
		else
			activePoolLoc = pool.loc
			activePoolUnit = pool.unit
			activeCycle = cycle
		end
		return desire
	end

	activePoolKey = nil
	activePoolLoc = nil
	activePoolUnit = nil
	return BOT_MODE_DESIRE_NONE
end

function OnStart()
	enteredPoolAt = 0
	initialLotusScore = CountLotusScore(bot)
	extraCollectUntil = 0
end

function OnEnd()
	activePoolKey = nil
	activePoolLoc = nil
	activePoolUnit = nil
	enteredPoolAt = 0
	extraCollectUntil = 0
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	if activePoolKey == nil or activePoolLoc == nil then return end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "lotus_pool") then return end

	local now = DotaTime()
	local turbo = J.IsModeTurbo()
	local interval = turbo and 90 or 180
	local st = GetSharedLotusState()
	local pool = st.pools[activePoolKey]
	if pool == nil then return end

	-- Abort immediately if fight around pool turns unwinnable
	local fight = Strategy.EvaluateAreaFight(activePoolLoc, 1300, bot)
	if fight.enemyCount > 0 and fight.ratio < 0.78 then
		activePoolKey = nil
		return
	end

	local dist = GetUnitToLocationDistance(bot, activePoolLoc)

	-- If enemy is contesting inside the 350u ring and we are stronger, zone/attack them!
	local enemiesInPool = J.GetEnemiesNearLoc(activePoolLoc, 500)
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
				bot:Action_MoveToLocation(activePoolLoc)
			else
				bot:SetTarget(targetEnemy)
				bot:Action_AttackUnit(targetEnemy, true)
			end
			return
		end
	end

	-- Walk into the passive capture ring (radius 350u; stand within 190u)
	if dist > STAND_RADIUS then
		enteredPoolAt = 0
		bot:Action_MoveToLocation(activePoolLoc)
		return
	end

	-- Inside the capture ring: track lotus pickup & empty-pool timeout
	if enteredPoolAt == 0 then
		enteredPoolAt = now
		initialLotusScore = CountLotusScore(bot)
	end

	local curScore = CountLotusScore(bot)
	local stacks = GetPoolObservableStacks(pool.unit)
	local spawnTime = activeCycle * interval

	-- Detected a new lotus arriving in inventory!
	if curScore > initialLotusScore then
		initialLotusScore = curScore
		-- If observable stacks == 0, we're done immediately; else wait 0.75s for any extra stacked lotus
		if stacks ~= nil and stacks <= 0 then
			pool.lastCollectedCycle = math.max(pool.lastCollectedCycle, math.floor(now / interval))
			extraCollectUntil = 0
			activePoolKey = nil
			return
		end
		extraCollectUntil = now + EXTRA_STACK_GRACE
	elseif extraCollectUntil > 0 and now >= extraCollectUntil then
		pool.lastCollectedCycle = math.max(pool.lastCollectedCycle, math.floor(now / interval))
		extraCollectUntil = 0
		activePoolKey = nil
		return
	end

	-- If past spawn time and pool is visibly empty (or uncontested for 3.2s with no gain), mark collected
	if now >= spawnTime + 1.0 then
		if (stacks ~= nil and stacks <= 0 and now - enteredPoolAt >= 0.6)
		or (#enemiesInPool == 0 and now - enteredPoolAt >= EMPTY_STAY_TIMEOUT) then
			pool.lastCollectedCycle = math.max(pool.lastCollectedCycle, math.floor(now / interval))
			extraCollectUntil = 0
			activePoolKey = nil
			return
		end
	end

	-- Hold position cleanly inside the ring to complete passive capture
	if dist > 90 then
		bot:Action_MoveToLocation(activePoolLoc)
	end
end
