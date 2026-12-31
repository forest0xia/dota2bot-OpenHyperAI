--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__StringIncludes(self, searchString, position)
    if not position then
        position = 1
    else
        position = position + 1
    end
    local index = string.find(self, searchString, position, true)
    return index ~= nil
end
-- End of Lua Library inline imports
local ____exports = {}
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Strategy = require(GetScriptDirectory().."/FunLib/aba_strategy")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local BotModeDesire = ____dota.BotModeDesire
local Lane = ____dota.Lane
local Tower = ____dota.Tower
local ____global_cache = require(GetScriptDirectory().."/FunLib/global_cache")
local autoCleanupCache = ____global_cache.autoCleanupCache
local getCachedAlliesNearLoc = ____global_cache.getCachedAlliesNearLoc
local getCachedEnemiesNearLoc = ____global_cache.getCachedEnemiesNearLoc
local getGlobalGameState = ____global_cache.getGlobalGameState
local getGlobalLocationState = ____global_cache.getGlobalLocationState
local ____cache = require(GetScriptDirectory().."/FunLib/push/cache")
local BOT_MODE_DESIRE_EXTRA_LOW = ____cache.BOT_MODE_DESIRE_EXTRA_LOW
local getEnemyAncient = ____cache.getEnemyAncient
local pingTimeDelta = ____cache.pingTimeDelta
local setEnemyAncient = ____cache.setEnemyAncient
local setPushReason = ____cache.setPushReason
local StartToPushTime = ____cache.StartToPushTime
local ____helpers = require(GetScriptDirectory().."/FunLib/push/helpers")
local GetLaneBuildingTier = ____helpers.GetLaneBuildingTier
local HasBackdoorProtect = ____helpers.HasBackdoorProtect
local ShouldWaitForImportantItemsSpells = ____helpers.ShouldWaitForImportantItemsSpells
local ____objectives = require(GetScriptDirectory().."/FunLib/push/objectives")
local BASE_ANC_RADIUS = ____objectives.BASE_ANC_RADIUS
local GetCurrentLaneObjectiveBuilding = ____objectives.GetCurrentLaneObjectiveBuilding
local WhichLaneToPush = ____objectives.WhichLaneToPush
function ____exports.GetPushDesireHelper(bot, lane)
    if bot.laneToPush == nil then
        bot.laneToPush = lane
    end
    autoCleanupCache()
    Strategy.UpdateTracker()
    local gameState = getGlobalGameState()
    local locationState = getGlobalLocationState()
    local timeline = Strategy.GetPushTimelineState()
    local laneTier = GetLaneBuildingTier(lane)
    local allThreeRazed = Strategy.AreAllLanesRazed()
    if Strategy.GetTormentorLockLevel() ~= "none" or Strategy.IsRoshanCommitted() then
        setPushReason(bot, lane, "ret_yield_objective")
        return BotModeDesire.None
    end
    if Strategy.ShouldDisbandLowHPPush(bot) then
        setPushReason(bot, lane, "ret_disband_enemy_respawn")
        return BotModeDesire.None
    end
    if Strategy.IsLaneRazed(lane) then
        if not allThreeRazed or lane ~= Lane.Mid then
            setPushReason(bot, lane, "ret_lane_razed")
            return BotModeDesire.None
        end
    end
    local teamPower = Strategy.EvaluateTeamCombatPower()
    local nMaxDesire = 0.85
    local nSearchRange = 2000
    local botActiveMode = bot:GetActiveMode()
    local nModeDesire = bot:GetActiveModeDesire()
    local bMyLane = bot:GetAssignedLane() == lane
    local isMidOrEarlyGame = gameState.isEarlyGame or gameState.isMidGame
    setEnemyAncient(gameState.enemyAncient)
    local hEnemyAncient = getEnemyAncient()
    local alliesHere = getCachedAlliesNearLoc(
        bot:GetLocation(),
        1600
    )
    local enemiesHere = getCachedEnemiesNearLoc(
        bot:GetLocation(),
        1600
    )
    local team = gameState.team
    local ourAncient = gameState.ourAncient
    local enemiesAtAncient = jmz.Utils.CountEnemyHeroesNear(
        ourAncient:GetLocation(),
        BASE_ANC_RADIUS
    )
    local enemiesOnOurHG = jmz.Utils.CountEnemyHeroesOnHighGround(team)
    local organicPush = Strategy.EvaluateOrganicLanePush ~= nil and Strategy.EvaluateOrganicLanePush(bot, lane) or nil
    if organicPush and organicPush.mustPeel then
        setPushReason(bot, lane, organicPush.reason or "ret_mass_enemy_tp")
        return BotModeDesire.None
    end
    if enemiesAtAncient >= 1 or enemiesOnOurHG >= 1 and (not organicPush or organicPush.mode ~= "counter_push") then
        setPushReason(bot, lane, "ret_enemies_at_ancient")
        return BotModeDesire.ExtraLow
    end
    if Strategy.IsAssignedDefender(bot) then
        setPushReason(bot, lane, "ret_assigned_defender")
        return BotModeDesire.ExtraLow
    end
    local activeUncontestedCounterPush = organicPush ~= nil and organicPush.allow and organicPush.mode == "counter_push" and #enemiesHere == 0
    local distToOurAncient = ourAncient ~= nil and GetUnitToLocationDistance(
        bot,
        ourAncient:GetLocation()
    ) or 0
    if gameState.aliveAllyCount <= gameState.aliveEnemyCount - 2 and not (activeUncontestedCounterPush and distToOurAncient > 4800) then
        setPushReason(bot, lane, "ret_down_2plus_heroes")
        return BotModeDesire.None
    end
    local laneFront = GetLaneFrontLocation(gameState.team, lane, 0)
    local distBotToLaneFront = GetUnitToLocationDistance(bot, laneFront)
    local alliesAtLaneFront = #jmz.GetAlliesNearLoc(laneFront, 2200)
    local laneFrontSafe = Strategy.IsLaneLocationSafeToFarm(lane, laneFront)
    if not activeUncontestedCounterPush and not laneFrontSafe and distBotToLaneFront < 2000 and #alliesHere <= 1 and alliesAtLaneFront <= 1 and gameState.aliveEnemyCount >= 3 then
        setPushReason(bot, lane, "ret_overextended_solo")
        return BotModeDesire.None
    end
    local teamObj = Strategy.GetTeamObjective()
    local preferredLane = teamObj.active and teamObj.type == "push" and teamObj.lane ~= nil and teamObj.lane or WhichLaneToPush(bot, lane)
    local campaign = Strategy.EvaluatePushCampaign(bot, preferredLane)
    local shouldJoinCamp = campaign.active and Strategy.ShouldJoinPushCampaign(bot)
    local isCampaignLane = shouldJoinCamp and campaign.lane == lane
    local campTargetObj = GetCurrentLaneObjectiveBuilding(lane, laneTier)
    local campTargetLoc = campTargetObj and campTargetObj:GetLocation() or laneFront
    if laneTier <= 2 and Strategy.IsBotFinishingDistantCamp and Strategy.IsBotFinishingDistantCamp(bot, campTargetLoc, laneTier) then
        setPushReason(bot, lane, "ret_finish_camp_1500")
        return BotModeDesire.None
    end
    if organicPush and organicPush.allow then
        if organicPush.mode ~= "counter_push" then
            local hpOrg = jmz.GetHP(bot)
            local hasItemFn = jmz.HasItem
            local regenOrg = bot:GetHealthRegen()
            local hasOrgSustain = regenOrg >= 12 or hasItemFn ~= nil and (hasItemFn(bot, "item_lifesteal") or hasItemFn(bot, "item_mask_of_madness") or hasItemFn(bot, "item_satanic") or hasItemFn(bot, "item_vladmir") or hasItemFn(bot, "item_heart") or hasItemFn(bot, "item_tranquil_boots"))
            if hpOrg < 0.4 and not hasOrgSustain then
                local lfOrg = GetLaneFrontLocation(team, lane, 0)
                local nearUncontested = lfOrg ~= nil and GetUnitToLocationDistance(bot, lfOrg) <= 1300 and #enemiesHere == 0
                if not nearUncontested then
                    setPushReason(bot, lane, "skip_low_hp_refill")
                    return BotModeDesire.None
                end
            end
        end
        local closeEnemiesOrg = getCachedEnemiesNearLoc(
            bot:GetLocation(),
            1350
        )
        local allyInAttackHere = false
        if #closeEnemiesOrg > 0 then
            for ____, al in ipairs(alliesHere) do
                if al ~= bot and al:GetActiveMode() == BotMode.Attack then
                    allyInAttackHere = true
                    break
                end
            end
        end
        local combatStartedHere = #closeEnemiesOrg > 0 and (bot:WasRecentlyDamagedByAnyHero(2.5) or allyInAttackHere) and #alliesHere >= #closeEnemiesOrg
        setPushReason(bot, lane, combatStartedHere and "ok_organic_combat_handoff" or (organicPush.reason or "ok_organic_push"))
        return combatStartedHere and math.min(organicPush.desire, 0.55) or organicPush.desire
    end
    local soloDeepCampaignRisk = isCampaignLane and #alliesHere <= 1 and alliesAtLaneFront <= 1 and gameState.aliveEnemyCount >= 3 and Strategy.GetLocationControlInfo ~= nil and Strategy.GetLocationControlInfo(laneFront).isEnemySide and distBotToLaneFront < 2200
    if (not isCampaignLane or soloDeepCampaignRisk) and #alliesHere <= 1 and alliesAtLaneFront <= 1 and Strategy.CanSoloCrossHalfCourt and not Strategy.CanSoloCrossHalfCourt(bot, laneFront) then
        setPushReason(bot, lane, "ret_solo_half_court")
        return BotModeDesire.None
    end
    if teamObj.active and teamObj.type == "push" and not teamObj.isDefaultFocus and teamObj.lane ~= nil and teamObj.lane ~= lane then
        if not Strategy.CanBotDeviateFromTeamObjective(bot) then
            setPushReason(bot, lane, "ret_team_obj_other_lane")
            return BotModeDesire.None
        end
    end
    if campaign.active and not shouldJoinCamp then
        setPushReason(bot, lane, "ret_4p1_carry_farm")
        return BotModeDesire.None
    end
    local isHighGroundPush = laneTier >= 3
    if isHighGroundPush then
        if not isCampaignLane and not campaign.hgAllowed then
            setPushReason(bot, lane, "ret_hg_nw_gate")
            return BotModeDesire.None
        end
        if isCampaignLane then
            nMaxDesire = math.max(nMaxDesire, 0.92)
        end
    elseif not isCampaignLane and teamPower.ratio < 0.82 and 5 - gameState.aliveEnemyCount < 2 then
        setPushReason(bot, lane, "ret_team_too_weak")
        return BotModeDesire.None
    elseif isCampaignLane then
        nMaxDesire = math.max(nMaxDesire, 0.88)
    end
    local botHpNow = jmz.GetHP(bot)
    if botHpNow < 0.35 or botHpNow < 0.45 and not (Strategy.IsSiegeTankOrHeartHolder(
        bot,
        bot:GetLocation()
    )) then
        nMaxDesire = math.min(nMaxDesire, 0.25)
    end
    local timelineUrgent = laneTier == 1 and timeline.pushT1Now or laneTier == 2 and timeline.pushT2Now
    if not isCampaignLane and gameState.aliveEnemyCount >= 2 then
        if laneTier >= 2 then
            setPushReason(bot, lane, "ret_no_campaign_t2plus")
            return BotModeDesire.None
        else
            nMaxDesire = math.min(nMaxDesire, 0.42)
        end
    elseif gameState.aliveEnemyCount >= 5 then
        if isHighGroundPush and isCampaignLane then
            nMaxDesire = math.min(nMaxDesire, 0.92)
        elseif isCampaignLane then
            nMaxDesire = math.min(nMaxDesire, 0.84)
        end
    end
    local ____temp_0
    if isCampaignLane and laneTier == 2 then
        ____temp_0 = GetCurrentLaneObjectiveBuilding(lane, laneTier)
    else
        ____temp_0 = nil
    end
    local stagingObj = ____temp_0
    local outerUnstaged = stagingObj ~= nil and not Strategy.GetOuterPushStagingReady(
        lane,
        laneTier,
        stagingObj:GetLocation()
    )
    local closeEnemies = getCachedEnemiesNearLoc(
        bot:GetLocation(),
        1550
    )
    local nearbyAllyFighting = false
    if #closeEnemies > 0 then
        for ____, al in ipairs(alliesHere) do
            if al ~= bot and (al:GetActiveMode() == BotMode.Attack or al:WasRecentlyDamagedByAnyHero(2.5)) then
                nearbyAllyFighting = true
                break
            end
        end
    end
    if #closeEnemies > 0 and (#alliesHere >= #closeEnemies or nearbyAllyFighting) and (not outerUnstaged or #alliesHere >= 4 or #closeEnemies <= 1 or nearbyAllyFighting) then
        nMaxDesire = math.min(nMaxDesire, 0.55)
    end
    if botActiveMode == BotMode.PushTowerTop then
        bot.laneToPush = Lane.Top
    elseif botActiveMode == BotMode.PushTowerMid then
        bot.laneToPush = Lane.Mid
    elseif botActiveMode == BotMode.PushTowerBot then
        bot.laneToPush = Lane.Bot
    end
    local currentTime = DotaTime()
    jmz.Utils.GameStates = jmz.Utils.GameStates or ({})
    jmz.Utils.GameStates.defendPings = jmz.Utils.GameStates.defendPings or ({pingedTime = -100})
    if GameTime() - jmz.Utils.GameStates.defendPings.pingedTime <= 5 then
        return BotModeDesire.None
    end
    if not bMyLane and jmz.IsCore(bot) and gameState.isLaningPhase or jmz.IsDoingRoshan(bot) and #jmz.GetAlliesNearLoc(locationState.roshanLocation, 2800) >= 3 or isMidOrEarlyGame and jmz.IsDoingTormentor(bot) and (#jmz.GetAlliesNearLoc(locationState.tormentorLocation, 1600) >= 3 or #jmz.GetAlliesNearLoc(locationState.tormentorWaitingLocation, 2500) >= 3) then
        return BOT_MODE_DESIRE_EXTRA_LOW
    end
    if not timelineUrgent and currentTime < timeline.t1Deadline then
        do
            local i = 1
            while i <= #GetTeamPlayers(team) do
                local member = GetTeamMember(i)
                if member ~= nil and member:GetLevel() < 6 then
                    return BotModeDesire.None
                end
                i = i + 1
            end
        end
    end
    local nH = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
    local effectiveStartPushTime = timeline.isTurbo and 5 * 60 or StartToPushTime
    if nH > 0 and currentTime <= effectiveStartPushTime then
        return BOT_MODE_DESIRE_EXTRA_LOW
    end
    if jmz.IsDefending(bot) and nModeDesire >= 0.8 then
        nMaxDesire = math.min(nMaxDesire, 0.75)
    end
    local human, humanPing = jmz.GetHumanPing()
    if human ~= nil and humanPing ~= nil and not humanPing.normal_ping and DotaTime() > 0 then
        local isPinged, pingedLane = jmz.IsPingCloseToValidTower(
            GetOpposingTeam(),
            humanPing,
            700,
            5
        )
        if isPinged and lane == pingedLane and GameTime() < humanPing.time + pingTimeDelta then
            return 0.9
        end
    end
    if hEnemyAncient and hEnemyAncient ~= nil then
        if jmz.IsDoingTormentor(bot) and GetUnitToUnitDistance(bot, hEnemyAncient) > 4000 then
            return BOT_MODE_DESIRE_EXTRA_LOW
        end
    end
    local aAliveCount = gameState.aliveAllyCount
    local eAliveCount = gameState.aliveEnemyCount
    local aAliveCoreCount = gameState.aliveAllyCoreCount
    local eAliveCoreCount = gameState.aliveEnemyCoreCount
    local hAncient = gameState.ourAncient
    local nPushDesire = 0.5
    local teamAncientLoc = hAncient:GetLocation()
    local nEffAlliesNearAncient = #jmz.GetAlliesNearLoc(teamAncientLoc, 4500) + #jmz.Utils.GetAllyIdsInTpToLocation(teamAncientLoc, 4500)
    local nEnemiesAroundAncient = jmz.GetEnemiesAroundLoc(teamAncientLoc, 4500)
    if nEnemiesAroundAncient > 0 and nEffAlliesNearAncient < 1 then
        nMaxDesire = math.min(nMaxDesire, 0.65)
    end
    local networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth
    local enemyAverageLevel = jmz.GetAverageLevel(true)
    local levelAdvantage = gameState.averageLevel - enemyAverageLevel
    local hasSignificantAdvantage = networthAdvantage > 15000 or levelAdvantage > 2
    local enemyDeadCount = 5 - gameState.aliveEnemyCount
    local pickoffMinTime = timeline.isTurbo and 6 * 60 or 12 * 60
    local hasPickoffAdvantage = enemyDeadCount >= 1 and aAliveCount > eAliveCount and currentTime >= pickoffMinTime
    local powerplayBonus = 0
    if isCampaignLane or eAliveCount <= 1 then
        if enemyDeadCount >= 2 and currentTime >= (timeline.isTurbo and 5.5 * 60 or 11 * 60) then
            powerplayBonus = RemapValClamped(
                enemyDeadCount,
                2,
                4,
                0.4,
                1
            )
            nMaxDesire = 0.95
        elseif hasPickoffAdvantage then
            powerplayBonus = 0.28
            nMaxDesire = math.max(nMaxDesire, 0.85)
        end
    end
    if #alliesHere < #enemiesHere and #alliesHere <= eAliveCount - 1 and aAliveCount < eAliveCount then
        if hasSignificantAdvantage and #alliesHere >= #enemiesHere - 1 then
            nMaxDesire = math.min(nMaxDesire, 0.6)
        else
            return BotModeDesire.VeryLow
        end
    end
    local vEnemyLaneFrontLocation = GetLaneFrontLocation(gameState.enemyTeam, lane, 0)
    local waitForSpells = ShouldWaitForImportantItemsSpells(vEnemyLaneFrontLocation)
    if waitForSpells and eAliveCount >= aAliveCount and eAliveCoreCount >= aAliveCoreCount then
        nMaxDesire = math.min(nMaxDesire, 0.5)
    end
    local botTarget = bot:GetAttackTarget()
    if jmz.IsValidBuilding(botTarget) and not __TS__StringIncludes(
        botTarget:GetUnitName(),
        "tower1"
    ) and not __TS__StringIncludes(
        botTarget:GetUnitName(),
        "tower2"
    ) then
        if HasBackdoorProtect(botTarget) then
            return BOT_MODE_DESIRE_EXTRA_LOW
        end
    end
    local t4Alive = GetTower(gameState.enemyTeam, Tower.Base1) ~= nil or GetTower(gameState.enemyTeam, Tower.Base2) ~= nil
    if hEnemyAncient and not t4Alive and (allThreeRazed or eAliveCount <= 1) and GetUnitToUnitDistance(bot, hEnemyAncient) < nSearchRange * 0.5 and jmz.CanBeAttacked(hEnemyAncient) and not bot:WasRecentlyDamagedByAnyHero(1) and jmz.GetHP(bot) > 0.5 and not HasBackdoorProtect(hEnemyAncient) then
        bot:SetTarget(hEnemyAncient)
        bot:Action_AttackUnit(hEnemyAncient, true)
        return RemapValClamped(
            jmz.GetHP(bot),
            0,
            0.5,
            BotModeDesire.None,
            0.98
        )
    end
    local pushLane = campaign.active and campaign.lane ~= nil and campaign.lane or preferredLane
    local isCurrentLanePushLane = pushLane == lane
    local outerCombatViable = teamPower.ratio >= 0.85 or enemyDeadCount >= 2 or hasPickoffAdvantage
    local shouldConsiderPush = isCurrentLanePushLane and (isCampaignLane or outerCombatViable and (timelineUrgent or enemyDeadCount >= 2 or hasPickoffAdvantage or not jmz.IsCore(bot) or jmz.IsLateGame() or isMidOrEarlyGame))
    if shouldConsiderPush then
        local allowNumbers = isCampaignLane or outerCombatViable and (timelineUrgent or eAliveCount == 0 or enemyDeadCount >= 2 or hasPickoffAdvantage or aAliveCoreCount >= eAliveCoreCount or aAliveCoreCount >= 1 and aAliveCount >= eAliveCount + 2 or networthAdvantage > 5000 and aAliveCount >= eAliveCount - 1 or levelAdvantage > 2 and aAliveCount >= eAliveCount - 1)
        if allowNumbers then
            if isCampaignLane then
                nPushDesire = nPushDesire + (isHighGroundPush and 0.5 or 0.4)
            elseif timelineUrgent then
                nPushDesire = nPushDesire + 0.35
            end
            if gameState.hasAegis then
                nPushDesire = nPushDesire + 0.3
            end
            if aAliveCount >= eAliveCount - 1 then
                local networthBonus = RemapValClamped(
                    networthAdvantage,
                    3000,
                    20000,
                    0,
                    1.2
                )
                nPushDesire = nPushDesire + networthBonus
            end
            if levelAdvantage > 0 then
                local levelBonus = RemapValClamped(
                    levelAdvantage,
                    0,
                    8,
                    0,
                    0.6
                )
                nPushDesire = nPushDesire + levelBonus
            end
            if aAliveCount > eAliveCount then
                local groupBonus = RemapValClamped(
                    aAliveCount - eAliveCount,
                    1,
                    3,
                    0.15,
                    0.45
                )
                nPushDesire = nPushDesire + groupBonus
            end
            local maxPushScale = powerplayBonus > 0 and 1.5 or 1.1
            local finalCap = not isCampaignLane and eAliveCount >= 2 and math.min(nMaxDesire, laneTier >= 2 and 0.18 or 0.42) or nMaxDesire
            local resDesire = RemapValClamped(
                (nPushDesire + powerplayBonus) * jmz.GetHP(bot),
                0,
                maxPushScale,
                0,
                finalCap
            )
            if isCampaignLane and finalCap >= 0.84 and jmz.GetHP(bot) >= 0.45 then
                local campFloor = RemapValClamped(
                    jmz.GetHP(bot),
                    0.45,
                    0.65,
                    0.82,
                    finalCap
                )
                resDesire = math.max(resDesire, campFloor)
            end
            setPushReason(
                bot,
                lane,
                isCampaignLane and campaign.reason or (timelineUrgent and "ok_timeline_t" .. tostring(laneTier) or (enemyDeadCount >= 2 and "ok_powerplay" or "ok_group_push"))
            )
            return resDesire
        end
    end
    setPushReason(bot, lane, isCurrentLanePushLane and "ret_allowNumbers_false" or "ret_other_push_lane")
    return BotModeDesire.ExtraLow
end
function ____exports.GetPushDesire(bot, lane)
    if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not __TS__StringIncludes(
        bot:GetUnitName(),
        "hero"
    ) or bot:IsIllusion() then
        return BotModeDesire.None
    end
    if bot:GetLevel() < 3 then
        return BotModeDesire.None
    end
    local res = ____exports.GetPushDesireHelper(bot, lane)
    bot.pushDesire = res
    return res
end
return ____exports
