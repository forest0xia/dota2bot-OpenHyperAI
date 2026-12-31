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
local hDewardTarget = nil
local fLastWardPlantTime = -math.huge

local function FindSafeRevealedEnemyWard()
	if not bot:IsAlive() or bot:IsDisarmed() or J.GetHP(bot) < 0.35 then return nil end
	if Strategy.GetTormentorLockLevel() == "hard" or Strategy.IsRoshanCommitted() then return nil end
	local myPos = J.GetPosition(bot)
	local scanDist = (myPos >= 4) and 1150 or 820
	local nearEnemies = bot:GetNearbyHeroes(1050, true, BOT_MODE_NONE) or {}
	local nearAllies = bot:GetNearbyHeroes(1250, false, BOT_MODE_NONE) or {}
	if #nearEnemies > #nearAllies and J.GetHP(bot) < 0.70 then return nil end
	local nearTowers = bot:GetNearbyTowers(1050, true) or {}
	local bestWard, bestScore = nil, -99999
	for _, w in pairs(GetUnitList(UNIT_LIST_ENEMY_WARDS) or {}) do
		if w ~= nil and not w:IsNull() and w:IsAlive() and w:CanBeSeen() and J.CanBeAttacked(w) and not w:IsInvulnerable() then
			local d = GetUnitToUnitDistance(bot, w)
			if d <= scanDist then
				local underTower = false
				for _, tw in ipairs(nearTowers) do
					if J.IsValidBuilding(tw) and GetUnitToUnitDistance(w, tw) <= 820
					and not Strategy.HasSafeTowerCreepCushion(bot, tw) and not Strategy.CanTankTowerDamage(bot, tw) then
						underTower = true; break
					end
				end
				if not underTower and not Strategy.IsPastEnemyBarracksLine(w:GetLocation()) then
					local isObs = (w:GetUnitName() == 'npc_dota_observer_wards')
					local sc = (isObs and 2000 or 1000) - d
					if sc > bestScore then bestScore, bestWard = sc, w end
				end
			end
		end
	end
	return bestWard
end

function GetDesire()
	hDewardTarget = FindSafeRevealedEnemyWard()
	if hDewardTarget ~= nil then
		-- Any role (Pos 1-5) immediately destroys a safe revealed enemy ward (especially right after planting Sentry!)
		return (hDewardTarget:GetUnitName() == 'npc_dota_observer_wards') and 0.94 or 0.88
	end
	if J.GetPosition(bot) <= 3 then return BOT_MODE_DESIRE_NONE end
	local res = GetDesireHelper()
	if res <= 0 then return BOT_MODE_DESIRE_NONE end
	return RemapValClamped(J.GetHP(bot), 0.22, 0.72, BOT_MODE_DESIRE_NONE, res)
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

local function IsObsWardPlanable(hItem, slot)
	if hItem == nil or hItem:IsNull() then return false end
	local ch = (hItem.GetCurrentCharges and hItem:GetCurrentCharges()) or 0
	if ch <= 0 then return false end
	if slot ~= nil and slot >= 6 and slot <= 8 then
		return (hItem:GetCooldownTimeRemaining() or 0) <= 0.1
	end
	return not hItem:IsHidden() and hItem:IsFullyCastable()
end

local function IsSentryWardPlanable(hItem, slot)
	if hItem == nil or hItem:IsNull() then return false end
	local nm = hItem:GetName()
	local ch = (nm == 'item_ward_dispenser')
		and ((hItem.GetSecondaryCharges and hItem:GetSecondaryCharges()) or 0)
		or ((hItem.GetCurrentCharges and hItem:GetCurrentCharges()) or 0)
	if ch <= 0 then return false end
	if slot ~= nil and slot >= 6 and slot <= 8 then
		return (hItem:GetCooldownTimeRemaining() or 0) <= 0.1
	end
	return not hItem:IsHidden() and hItem:IsFullyCastable()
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
	local inGankSquad = Strategy.IsInGankSquad(bot)
	local isBehind = Strategy.IsTeamBehind()
	local isDownHeroes = Strategy.IsTeamDownHeroes and Strategy.IsTeamDownHeroes() or false
	local useDefensiveWards = isBehind or isDownHeroes
	local isLaning = DotaTime() >= 0 and J.IsInLaningPhase()
	local alliedObsCount = 0
	for _, w in pairs(GetUnitList(UNIT_LIST_ALLIED_WARDS) or {}) do
		if J.IsValid(w) and w:GetUnitName() == 'npc_dota_observer_wards' then alliedObsCount = alliedObsCount + 1 end
	end
	local nMaxWardDist = inTeamPush and 1400 or (inGankSquad and 1450 or (isDownHeroes and 3400 or (isBehind and 5200 or ((DotaTime() >= (J.IsModeTurbo() and 6 * 60 or 10 * 60)) and 4800 or 3200))))
	if isLaning then
		-- Keep Pos 4/5 present in lane during laning phase, while allowing dark-map ward refresh (<=2450u) when core holds lane!
		local assignedLane = bot:GetAssignedLane()
		if Strategy.IsOnlyAllyHoldingLane(bot, assignedLane) then
			nMaxWardDist = math.min(nMaxWardDist, 1250)
		elseif alliedObsCount == 0 then
			nMaxWardDist = math.min(nMaxWardDist, 2450)
		elseif Strategy.IsLanePushedToEnemyTower(assignedLane, 2200) then
			nMaxWardDist = math.min(nMaxWardDist, 2050)
		else
			nMaxWardDist = math.min(nMaxWardDist, 1650)
		end
	end
	if (inTeamPush or inGankSquad) and #bot:GetNearbyHeroes(1000, true, BOT_MODE_NONE) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

    local obsSlot = -1
    ObserverWard, obsSlot = FindWardInSlots({ 'item_ward_observer', 'item_ward_dispenser' })

    -- Observer: posture-aware scoring (offensive -> enemy jungle/push vision; behind -> defensive jungle/choke vision guarding carries)
    if IsObsWardPlanable(ObserverWard, obsSlot) then
        local hAvailabeObserverWardSpots = W.GetAvailabeObserverWardSpots(bot)
        local teamObj = Strategy.GetTeamObjective()
        local myAnc = GetAncient(GetTeam())
        local enAnc = GetAncient(GetOpposingTeam())
        local bestSpot = nil
        local bestScore = 999999
        for _, spot in pairs(hAvailabeObserverWardSpots or {}) do
            if spot ~= nil and spot.location ~= nil then
                local dBot = GetUnitToLocationDistance(bot, spot.location)
                if dBot <= nMaxWardDist and (not X.IsEnemyCloserToWardLocation(spot.location) or J.IsRealInvisible(bot)) then
                    local skipSpot = false
                    if useDefensiveWards and not inTeamPush and not inGankSquad and myAnc ~= nil and enAnc ~= nil and not J.IsRealInvisible(bot) then
                        local dOurSpot = J.GetDistance(spot.location, myAnc:GetLocation())
                        local dEnSpot = J.GetDistance(spot.location, enAnc:GetLocation())
                        local alliesAtSpot = #J.GetAlliesNearLoc(spot.location, 2400)
                        if isDownHeroes and dEnSpot < dOurSpot and dEnSpot < 4600 then
                            skipSpot = true
                        elseif J.GetNumOfAliveHeroes(true) >= 3 and alliesAtSpot == 0 and (dEnSpot < dOurSpot or dOurSpot > 6800) then
                            skipSpot = true
                        end
                    end
                    if not skipSpot then
                    local score = dBot
                    -- Purposeful Warding Doctrine: every Observer Ward must either (1) guard our farming cores
                    -- or (2) expose enemy jungle/river entries so our squad converts vision into guaranteed kills!
                    if spot.isGoldenCliff then
                        local isEnemyCliff = (spot.side ~= nil and spot.side ~= GetTeam())
                        if (not useDefensiveWards and isEnemyCliff) or (useDefensiveWards and not isEnemyCliff) then
                            score = score - 1850
                        else
                            score = score - 750
                        end
                    elseif spot.isRiverEntry then
                        score = score - 1150
                    end
                    if useDefensiveWards then
                        -- Behind / down-hero defensive vision: prioritize own jungle entries, river chokes, & paths guarding farming carries!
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
        end
        hTargetSpot = bestSpot or ((not useDefensiveWards or inTeamPush or inGankSquad) and W.GetClosestObserverWardSpot(bot, hAvailabeObserverWardSpots) or nil)
		if hTargetSpot and (not X.IsEnemyCloserToWardLocation(hTargetSpot.location) or J.IsRealInvisible(bot)) then
			if DotaTime() < 0 and DotaTime() > (J.IsModeTurbo() and -45 or -60) then
				return BOT_MODE_DESIRE_ABSOLUTE
			end

			if DotaTime() > fLastWardPlantTime + 3.5 then
				local dSpot = GetUnitToLocationDistance(bot, hTargetSpot.location)
				if dSpot <= nMaxWardDist then
					if inTeamPush or inGankSquad then return 0.93 end
					if isDownHeroes then
						return (dSpot <= 2200) and 0.85 or 0.66
					end
					if isLaning then
						return (alliedObsCount == 0) and 0.86 or ((dSpot > 1050) and 0.72 or BOT_MODE_DESIRE_VERYHIGH)
					end
					return BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	if inTeamPush then
		return BOT_MODE_DESIRE_NONE
	end

	local senSlot = -1
	SentryWard, senSlot = FindWardInSlots({ 'item_ward_sentry', 'item_ward_dispenser' })

    -- Sentry (proactively deward Golden Cliffs & River-Jungle entries during invasions or defense!)
    if IsSentryWardPlanable(SentryWard, senSlot) then
        local hPossibleSentryWardSpots = W.GetPossibleSentryWardSpots(bot)
        local bestSentry, bestSScore = nil, 999999
        for _, spot in pairs(hPossibleSentryWardSpots or {}) do
            if spot ~= nil and spot.location ~= nil then
                local dSpot = GetUnitToLocationDistance(bot, spot.location)
                if dSpot <= nMaxWardDist and (not X.IsEnemyCloserToWardLocation(spot.location) or J.IsRealInvisible(bot)) then
                    local sc = dSpot
                    if spot.isGoldenCliff then sc = sc - (inGankSquad and 1600 or 900)
                    elseif spot.isRiverEntry then sc = sc - (inGankSquad and 1000 or 500) end
                    if sc < bestSScore then bestSScore, bestSentry = sc, spot end
                end
            end
        end
        hTargetSpot = bestSentry or W.GetClosestSentryWardSpot(bot, hPossibleSentryWardSpots)
		if hTargetSpot and (not X.IsEnemyCloserToWardLocation(hTargetSpot.location) or J.IsRealInvisible(bot)) then
			if DotaTime() > fLastWardPlantTime + 3.5 then
				local dSpot = GetUnitToLocationDistance(bot, hTargetSpot.location)
				if dSpot <= nMaxWardDist then
					if inGankSquad then return 0.92 end
					return (isLaning and dSpot > 1050) and 0.72 or BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	return BOT_MODE_DESIRE_NONE
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	if hDewardTarget ~= nil and not hDewardTarget:IsNull() and hDewardTarget:IsAlive() and hDewardTarget:CanBeSeen() then
		bot:Action_AttackUnit(hDewardTarget, true)
		return
	end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "ward") then return end
	if hTargetSpot then
		local wardSwapReady = DotaTime() >= (bot._wardSwapReadyAt or 0)
		local obsItem, obsSl = FindWardInSlots({ 'item_ward_observer', 'item_ward_dispenser' })
		if obsItem and IsObsWardPlanable(obsItem, obsSl) then
			ObserverWard = obsItem
			local inMain = TryMoveWardToMain(ObserverWard)
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nObserverWardCastRange then
				if not inMain or not wardSwapReady or not J.CanCastAbility(ObserverWard) then return end
				if W.IsOtherWardClose(hTargetSpot.location, 'npc_dota_observer_wards', 1200, true, false)
				or W.IsSpotRecentlyPlanted(hTargetSpot.location, true, 1200, 12.0) then
					hTargetSpot = nil
					return
				end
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
				W.MarkSpotRecentlyPlanted(hTargetSpot.location, true, DotaTime())
				fLastWardPlantTime = DotaTime()
				return
			else
				bot:Action_MoveToLocation(hTargetSpot.location)
				return
			end
		end

		local senItem, senSl = FindWardInSlots({ 'item_ward_sentry', 'item_ward_dispenser' })
		if senItem and IsSentryWardPlanable(senItem, senSl) then
			SentryWard = senItem
			local inMain = TryMoveWardToMain(SentryWard)
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nSentryWardCastRange then
				if not inMain or not wardSwapReady or not J.CanCastAbility(SentryWard) then return end
				if W.IsOtherWardClose(hTargetSpot.location, 'npc_dota_sentry_wards', 900, true, false)
				or W.IsSpotRecentlyPlanted(hTargetSpot.location, false, 900, 12.0) then
					hTargetSpot = nil
					return
				end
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
				W.MarkSpotRecentlyPlanted(hTargetSpot.location, false, DotaTime())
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

	local inGankSquadSafe = Strategy.IsInGankSquad(bot) and (nEnemyHeroes == nil or #nEnemyHeroes == 0)
	if (J.IsRetreating(bot) and botActiveModeDesire > 0.75)
	or (botActiveMode == BOT_MODE_RUNE and DotaTime() > 0)
	or (botActiveMode == BOT_MODE_DEFEND_ALLY)
	or (nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 and X.IsIBecameTheTarget(nEnemyHeroes))
    or (J.IsDefending(bot) and botActiveModeDesire >= 0.72)
	or (J.IsGoingOnSomeone(bot) and not inGankSquadSafe)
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