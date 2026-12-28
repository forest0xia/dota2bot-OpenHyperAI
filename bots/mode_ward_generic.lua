if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or  GetBot():IsIllusion() then
	return
end

local X = {}

local bot = GetBot()
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local W = require(GetScriptDirectory() ..'/FunLib/aba_ward_utility')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local Customize = require(GetScriptDirectory()..'/Customize/general')
Customize.ThinkLess = Customize.Enable and Customize.ThinkLess or 1

local nObserverWardCastRange = 500
local nSentryWardCastRange = 500

local ObserverWard = nil
local SentryWard = nil

local hTargetSpot = nil
local fLastWardPlantTime = -math.huge

function GetDesire()
	if J.GetPosition(bot) <= 3 then return BOT_MODE_DESIRE_NONE end
	-- local cacheKey = 'GetWardDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.6 * (1 + Customize.ThinkLess))
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	local res = GetDesireHelper()
	-- J.Utils.SetCachedVars(cacheKey, res)
	return RemapValClamped(J.GetHP(bot) * res, 0, 1, BOT_MODE_DESIRE_NONE, res)
end
local function IsItemInMainSlots(hItem)
	if hItem == nil or hItem:IsNull() then return false end
	for i = 0, 5 do
		if bot:GetItemInSlot(i) == hItem then return true end
	end
	return false
end

local function FindWardInSlots(names)
	-- Prefer main slots (0..5) first, then backpack (6..8) so supports still ward after stashing wards!
	for i = 0, 8 do
		local hItem = bot:GetItemInSlot(i)
		if hItem ~= nil then
			local sItemName = hItem:GetName()
			for _, targetName in ipairs(names) do
				if sItemName == targetName then
					return hItem, i
				end
			end
		end
	end
	return nil, -1
end

local function IsWardPlanable(hItem)
	return hItem ~= nil and not hItem:IsNull() and not hItem:IsHidden() and hItem:IsFullyCastable()
end

local function TryMoveWardToMain(hItem)
	if hItem == nil or hItem:IsNull() then return false end
	local wardSlot = -1
	for i = 0, 8 do
		if bot:GetItemInSlot(i) == hItem then
			wardSlot = i
			break
		end
	end
	if wardSlot >= 0 and wardSlot <= 5 then
		return true
	end
	if wardSlot < 6 or wardSlot > 8 then
		return false
	end
	local targetMain = nil
	for ms = 0, 5 do
		if bot:GetItemInSlot(ms) == nil then
			targetMain = ms
			break
		end
	end
	if targetMain == nil then
		local minCost = 999999
		for ms = 0, 5 do
			local it = bot:GetItemInSlot(ms)
			if it ~= nil then
				local n = it:GetName()
				if n ~= 'item_aegis' and n ~= 'item_rapier' and n ~= 'item_gem'
				and not string.find(n, 'boots') and n ~= 'item_power_treads' and n ~= 'item_guardian_greaves' then
					local c = GetItemCost(n) or 99999
					if c < minCost then
						minCost = c
						targetMain = ms
					end
				end
			end
		end
	end
	if targetMain ~= nil then
		if bot:ActionImmediate_SwapItems(wardSlot, targetMain) then
			if bot:DistanceFromFountain() > 0 and bot:DistanceFromSecretShop() > 0 then
				bot._wardSwapReadyAt = DotaTime() + 6.25
			end
		end
	end
	return false
end

function GetDesireHelper()
    ObserverWard = nil
    SentryWard = nil
    if not X.IsSuitableToWard() then
        return BOT_MODE_DESIRE_NONE
    end

	-- Yield immediately to Tormentor, Roshan, or base defense; during an active push campaign,
	-- allow Pos 4/5 carrying an Observer Ward to quickly drop a nearby (<=1400u) offensive ward!
	if Strategy.GetTormentorLockLevel() ~= "none"
	or Strategy.IsRoshanCommitted() then
		return BOT_MODE_DESIRE_NONE
	end
	local enemiesAtAncient = J.Utils.CountEnemyHeroesNear(GetAncient(GetTeam()):GetLocation(), 3200)
	local enemiesOnHG = J.Utils.CountEnemyHeroesOnHighGround(GetTeam())
    if enemiesAtAncient >= 1 or enemiesOnHG >= 1 or Strategy.IsAssignedDefender(bot) then
        return BOT_MODE_DESIRE_NONE
    end

	local inTeamPush = Strategy.ShouldJoinPushCampaign(bot) or J.Utils.IsTeamPushingSecondTierOrHighGround(bot)
	local isBehind = Strategy.IsTeamBehind()
	local isLaning = DotaTime() >= 0 and J.IsInLaningPhase()
	local nMaxWardDist = inTeamPush and 1400 or (isBehind and 5200 or ((DotaTime() >= (J.IsModeTurbo() and 8 * 60 or 12 * 60)) and 4800 or 3200))
	if isLaning then
		-- Keep Pos 4/5 present in lane during laning phase (stop 3200-5200u cross-map ward trips!)
		local assignedLane = bot:GetAssignedLane()
		if Strategy.IsOnlyAllyHoldingLane(bot, assignedLane) then
			nMaxWardDist = math.min(nMaxWardDist, 1250)
		elseif Strategy.IsLanePushedToEnemyTower(assignedLane, 2200) then
			nMaxWardDist = math.min(nMaxWardDist, 2050)
		else
			nMaxWardDist = math.min(nMaxWardDist, 1650)
		end
	end
	if inTeamPush and #bot:GetNearbyHeroes(1000, true, BOT_MODE_NONE) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

    ObserverWard = FindWardInSlots({ 'item_ward_observer', 'item_ward_dispenser' })

    -- Observer: posture-aware scoring (offensive -> enemy jungle/push vision; behind -> defensive jungle/choke vision guarding carries)
    if IsWardPlanable(ObserverWard) then
        local hAvailabeObserverWardSpots = W.GetAvailabeObserverWardSpots(bot)
        local teamObj = Strategy.GetTeamObjective()
        local myAnc = GetAncient(GetTeam())
        local enAnc = GetAncient(GetOpposingTeam())
        local bestSpot = nil
        local bestScore = 999999
        for _, spot in pairs(hAvailabeObserverWardSpots or {}) do
            if spot ~= nil and spot.location ~= nil then
                local dBot = GetUnitToLocationDistance(bot, spot.location)
                if dBot <= nMaxWardDist then
                    local score = dBot
                    if isBehind then
                        -- Behind-game defensive vision: prioritize own jungle entries, river chokes, & paths between enemy cores and our farming carries!
                        score = score - Strategy.GetDefensiveWardBonus(bot, spot.location)
                    else
                        -- Control-Zone vision: aggressively advance Observer Wards into enemy quadrants whose outer towers fell!
                        score = score - Strategy.GetControlZoneWardBonus(bot, spot.location)
                        if myAnc ~= nil and enAnc ~= nil then
                            local dOur = J.GetDistance(spot.location, myAnc:GetLocation())
                            local dEn = J.GetDistance(spot.location, enAnc:GetLocation())
                            local inEnemyHalf = dEn < dOur
                            if teamObj ~= nil and teamObj.posture == "offensive" then
                                if inEnemyHalf then score = score - 900 end
                                if teamObj.loc ~= nil and J.GetDistance(spot.location, teamObj.loc) <= 3200 then
                                    score = score - 900
                                end
                            elseif teamObj ~= nil and teamObj.posture == "defensive" then
                                if not inEnemyHalf and dOur >= 2600 and dOur <= 6800 then
                                    score = score - 700
                                elseif inEnemyHalf and dEn >= 3800 then
                                    score = score - 500
                                end
                            end
                        end
                    end
                    if score < bestScore then
                        bestScore = score
                        bestSpot = spot
                    end
                end
            end
        end
        hTargetSpot = bestSpot or W.GetClosestObserverWardSpot(bot, hAvailabeObserverWardSpots)
		if hTargetSpot and (not X.IsEnemyCloserToWardLocation(hTargetSpot.location) or J.IsRealInvisible(bot)) then
			if DotaTime() < 0 and DotaTime() > (J.IsModeTurbo() and -45 or -60) then
				return BOT_MODE_DESIRE_ABSOLUTE
			end

			if DotaTime() > fLastWardPlantTime + 1.0 then
				local dSpot = GetUnitToLocationDistance(bot, hTargetSpot.location)
				if dSpot <= nMaxWardDist then
					if inTeamPush then return 0.90 end
					return (isLaning and dSpot > 1050) and 0.72 or BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	if inTeamPush then
		return BOT_MODE_DESIRE_NONE
	end

	SentryWard = FindWardInSlots({ 'item_ward_sentry', 'item_ward_dispenser' })

    -- Sentry
    if IsWardPlanable(SentryWard) then
        local hPossibleSentryWardSpots = W.GetPossibleSentryWardSpots(bot)
        hTargetSpot = W.GetClosestSentryWardSpot(bot, hPossibleSentryWardSpots)
		if hTargetSpot and (not X.IsEnemyCloserToWardLocation(hTargetSpot.location) or J.IsRealInvisible(bot)) then
			if DotaTime() > fLastWardPlantTime + 1.0 then
				local dSpot = GetUnitToLocationDistance(bot, hTargetSpot.location)
				if dSpot <= nMaxWardDist then
					return (isLaning and dSpot > 1050) and 0.72 or BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	return BOT_MODE_DESIRE_NONE
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "ward") then return end
	if hTargetSpot then
		local wardSwapReady = DotaTime() >= (bot._wardSwapReadyAt or 0)
		if ObserverWard and IsWardPlanable(ObserverWard) then
			local inMain = TryMoveWardToMain(ObserverWard)
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nObserverWardCastRange then
				if not inMain or not wardSwapReady or not J.CanCastAbility(ObserverWard) then return end
				if ObserverWard:GetName() == 'item_ward_observer' then
					bot:Action_UseAbilityOnLocation(ObserverWard, hTargetSpot.location)
				else
					if ObserverWard:GetToggleState() == false then
						bot:Action_UseAbilityOnEntity(ObserverWard, bot)
						return
					else
						bot:Action_UseAbilityOnLocation(ObserverWard, hTargetSpot.location)
					end
				end

				hTargetSpot.plant_time_obs = DotaTime()
				fLastWardPlantTime = DotaTime()
				return
			else
				bot:Action_MoveToLocation(hTargetSpot.location)
				return
			end
		end

		if SentryWard and IsWardPlanable(SentryWard) then
			local inMain = TryMoveWardToMain(SentryWard)
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nSentryWardCastRange then
				if not inMain or not wardSwapReady or not J.CanCastAbility(SentryWard) then return end
				local fLength = 0
				if W.IsOtherWardClose(hTargetSpot.location, 'npc_dota_observer_wards', 300, true, false) then
					fLength = 30
				end

				if SentryWard:GetName() == 'item_ward_sentry' then
					bot:Action_UseAbilityOnLocation(SentryWard, hTargetSpot.location + RandomVector(fLength))
				else
					if SentryWard:GetToggleState() == true then
						bot:Action_UseAbilityOnEntity(SentryWard, bot)
						return
					else
						bot:Action_UseAbilityOnLocation(SentryWard, hTargetSpot.location + RandomVector(fLength))
					end
				end

				hTargetSpot.plant_time_sentry = DotaTime()
				fLastWardPlantTime = DotaTime()
				return
			else
				bot:Action_MoveToLocation(hTargetSpot.location)
				return
			end
		end
	end
end

function X.IsSuitableToWard()
	local nEnemyHeroes = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)

	local botActiveMode = bot:GetActiveMode()
    local botActiveModeDesire = bot:GetActiveModeDesire()

	if (J.IsRetreating(bot) and botActiveModeDesire > 0.75)
	or (botActiveMode == BOT_MODE_RUNE and DotaTime() > 0)
	or (botActiveMode == BOT_MODE_DEFEND_ALLY)
	or (nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 and X.IsIBecameTheTarget(nEnemyHeroes))
    or J.IsDefending(bot)
	or J.IsGoingOnSomeone(bot)
	or bot:WasRecentlyDamagedByAnyHero(5.0)
	then
		return false
	end

	return true
end

function X.IsIBecameTheTarget(unitList)
	for _, unit in pairs(unitList) do
		if J.IsValid(unit)
        and not J.IsSuspiciousIllusion(unit)
		and unit:GetAttackTarget() == bot
		then
			return true
		end
	end

	return false
end

function X.IsEnemyCloserToWardLocation(vLocation)
	for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) then
			local info = GetHeroLastSeenInfo(id)
			if info ~= nil then
				local dInfo = info[1]
				if  dInfo ~= nil
				and dInfo.time_since_seen < 3.0
				and J.GetDistance(dInfo.location, vLocation) < GetUnitToLocationDistance(bot, vLocation)
				then
					local nAllyHeroes = J.GetAlliesNearLoc(vLocation, 1200)
					local nEnemyHeroes = J.GetEnemiesNearLoc(vLocation, 1200)
					if #nEnemyHeroes > #nAllyHeroes then
						return true
					end
				end
			end
		end
	end

	return false
end