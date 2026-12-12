if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or  GetBot():IsIllusion() then
	return
end

local X = {}

local bot = GetBot()
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local W = require(GetScriptDirectory() ..'/FunLib/aba_ward_utility')
local Camps = require(GetScriptDirectory() ..'/FunLib/aba_camps')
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
function GetDesireHelper()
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
	local nMaxWardDist = inTeamPush and 1400 or ((DotaTime() >= (J.IsModeTurbo() and 8 * 60 or 12 * 60)) and 4800 or 3200)
	if DotaTime() >= 0 and J.IsInLaningPhase() and Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane()) then
		nMaxWardDist = math.min(nMaxWardDist, 1400)
	end
	if inTeamPush and #bot:GetNearbyHeroes(1000, true, BOT_MODE_NONE) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

    for i = 0, 5 do
        local hItem = bot:GetItemInSlot(i)
        if hItem then
            local sItemName = hItem:GetName()
            if sItemName == 'item_ward_observer' or sItemName == 'item_ward_dispenser' then
                ObserverWard = hItem
				break
            end
        end
    end

    -- Observer: posture-aware scoring (offensive -> enemy jungle/push vision; defensive -> own jungle + enemy jungle gank entries)
    if J.CanCastAbility(ObserverWard) then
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
                    if myAnc ~= nil and enAnc ~= nil then
                        local dOur = J.GetDistance(spot.location, myAnc:GetLocation())
                        local dEn = J.GetDistance(spot.location, enAnc:GetLocation())
                        local inEnemyHalf = dEn < dOur
                        if teamObj ~= nil and teamObj.posture == "offensive" then
                            if inEnemyHalf then score = score - 1600 end
                            if teamObj.loc ~= nil and J.GetDistance(spot.location, teamObj.loc) <= 3200 then
                                score = score - 900
                            end
                        elseif teamObj ~= nil and teamObj.posture == "defensive" then
                            -- Defensive posture: value own-jungle protection AND enemy-jungle gank entrances!
                            if not inEnemyHalf and dOur >= 2600 and dOur <= 6800 then
                                score = score - 1300
                            elseif inEnemyHalf and dEn >= 3800 then
                                score = score - 1000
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
				if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nMaxWardDist then
					return inTeamPush and 0.90 or BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	if inTeamPush then
		return BOT_MODE_DESIRE_NONE
	end

	for i = 0, 5 do
        local hItem = bot:GetItemInSlot(i)
        if hItem then
            local sItemName = hItem:GetName()
            if sItemName == 'item_ward_sentry' or sItemName == 'item_ward_dispenser' then
                SentryWard = hItem
				break
            end
        end
    end

    -- Sentry
    if J.CanCastAbility(SentryWard) then
        local hPossibleSentryWardSpots = W.GetPossibleSentryWardSpots(bot)
        hTargetSpot = W.GetClosestSentryWardSpot(bot, hPossibleSentryWardSpots)
		if hTargetSpot and (not X.IsEnemyCloserToWardLocation(hTargetSpot.location) or J.IsRealInvisible(bot)) then
			if DotaTime() > fLastWardPlantTime + 1.0 then
				if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nMaxWardDist then
					return BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
    end

	return BOT_MODE_DESIRE_NONE
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "ward") then return end

	-- Don't linger inside a neutral camp spawn box out of combat (it blocks the minute respawn).
	if #bot:GetNearbyHeroes(900, true, BOT_MODE_NONE) == 0 then
		local vLeaveCamp = Camps.GetNearestLocationOutsideCamps(bot:GetLocation(), 40)
		if vLeaveCamp ~= nil then
			bot:Action_MoveToLocation(vLeaveCamp)
			return
		end
	end

	if hTargetSpot then
		if ObserverWard and J.CanCastAbility(ObserverWard) then
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nObserverWardCastRange then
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

		if SentryWard and J.CanCastAbility(SentryWard) then
			if GetUnitToLocationDistance(bot, hTargetSpot.location) <= nSentryWardCastRange then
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

	-- Deward what we just revealed: enemy wards in our true sight are now valid targets, and
	-- 7.42 pip-health wards take several hero hits, so keep attacking until the ward dies.
	local hEnemyWard = W.GetEnemyWardInTrueSight(bot, bot:GetAttackRange() + 200)
	if hEnemyWard ~= nil and #bot:GetNearbyHeroes(900, true, BOT_MODE_NONE) == 0 then
		bot:SetTarget(hEnemyWard)
		bot:Action_AttackUnit(hEnemyWard, true)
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