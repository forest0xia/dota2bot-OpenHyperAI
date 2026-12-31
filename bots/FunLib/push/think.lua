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

local function __TS__ArraySome(self, callbackfn, thisArg)
    for i = 1, #self do
        if callbackfn(thisArg, self[i], i - 1, self) then
            return true
        end
    end
    return false
end
-- End of Lua Library inline imports
local ____exports = {}
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Strategy = require(GetScriptDirectory().."/FunLib/aba_strategy")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotActionType = ____dota.BotActionType
local DamageType = ____dota.DamageType
local Tower = ____dota.Tower
local ____global_cache = require(GetScriptDirectory().."/FunLib/global_cache")
local autoCleanupCache = ____global_cache.autoCleanupCache
local getCachedAlliesNearLoc = ____global_cache.getCachedAlliesNearLoc
local getCachedData = ____global_cache.getCachedData
local getCachedEnemiesNearLoc = ____global_cache.getCachedEnemiesNearLoc
local getGlobalGameState = ____global_cache.getGlobalGameState
local getGlobalLocationState = ____global_cache.getGlobalLocationState
local ____cache = require(GetScriptDirectory().."/FunLib/push/cache")
local getBotUnitKey = ____cache.getBotUnitKey
local getEnemyAncient = ____cache.getEnemyAncient
local setEnemyAncient = ____cache.setEnemyAncient
local updateBotStateCache = ____cache.updateBotStateCache
local updateUnitStateCache = ____cache.updateUnitStateCache
local ____helpers = require(GetScriptDirectory().."/FunLib/push/helpers")
local GetAllyCreepsAttackingUnit = ____helpers.GetAllyCreepsAttackingUnit
local GetAllyHeroesAttackingUnit = ____helpers.GetAllyHeroesAttackingUnit
local GetLaneBuildingTier = ____helpers.GetLaneBuildingTier
local GetSpecialUnitsNearby = ____helpers.GetSpecialUnitsNearby
local HasBackdoorProtect = ____helpers.HasBackdoorProtect
local ____movement = require(GetScriptDirectory().."/FunLib/push/movement")
local nextMovementTimeByBot = ____movement.nextMovementTimeByBot
local stepBackAlongLane = ____movement.stepBackAlongLane
local ____objectives = require(GetScriptDirectory().."/FunLib/push/objectives")
local GetCurrentLaneObjectiveBuilding = ____objectives.GetCurrentLaneObjectiveBuilding
local SelectOrStickHGTarget = ____objectives.SelectOrStickHGTarget
local UnitIsT3 = ____objectives.UnitIsT3
local UnitIsT4 = ____objectives.UnitIsT4
local Customize = require(GetScriptDirectory().."/Customize/general")
local ____Customize_1 = Customize
local ____Customize_Enable_0
if Customize.Enable then
    ____Customize_Enable_0 = Customize.ThinkLess
else
    ____Customize_Enable_0 = 1
end
____Customize_1.ThinkLess = ____Customize_Enable_0
function ____exports.PushThink(bot, lane)
    local now = DotaTime()
    local unitKey = getBotUnitKey(bot)
    if jmz.CanNotUseAction(bot) then
        return
    end
    local lineSidestep = Strategy.GetLineHazardSidestepLocation and Strategy.GetLineHazardSidestepLocation(bot)
    if lineSidestep then
        bot:Action_MoveToLocation(lineSidestep)
        return
    end
    local stepTpUntil = bot._stepOutForTpUntil
    local stepTpLoc = bot._stepOutForTpLoc
    if stepTpUntil and now <= stepTpUntil and stepTpLoc and #bot:GetNearbyTowers(888, true) > 0 then
        bot:Action_MoveToLocation(stepTpLoc)
        return
    end
    if jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "push") then
        return
    end
    autoCleanupCache()
    local gameState = getGlobalGameState()
    local locationState = getGlobalLocationState()
    local botState = updateBotStateCache(bot)
    local botLocation = botState.location
    local PUSH_FOCUS_RANGE = 1050
    local MIN_VALID_WAVE_CREEPS = 3
    local alliesHere = getCachedAlliesNearLoc(botLocation, 1600)
    local enemiesHere = getCachedEnemiesNearLoc(botLocation, 1600)
    local enemiesWithin600 = getCachedEnemiesNearLoc(botLocation, PUSH_FOCUS_RANGE)
    local networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth
    local enemyAverageLevel = jmz.GetAverageLevel(true)
    local levelAdvantage = gameState.averageLevel - enemyAverageLevel
    local hasTeamAdvantage = networthAdvantage > 4000 or levelAdvantage > 1
    local localFight = Strategy.EvaluateAreaFight(botLocation, 1400)
    local botAttackRange = botState.attackRange
    local offsetBehindRanged = botAttackRange <= 300 and 30 or math.min(
        380,
        math.max(80, botAttackRange - 260)
    )
    local fDeltaFromFront = -(offsetBehindRanged + 240)
    local nEnemyTowers = botState.nearbyTowers
    local nAllyCreeps = botState.nearbyLaneCreeps
    local ourLaneFront = GetLaneFrontLocation(gameState.team, lane, 0)
    local enemyLaneFront = GetLaneFrontLocation(gameState.enemyTeam, lane, 0)
    local targetLoc = GetLaneFrontLocation(gameState.team, lane, fDeltaFromFront)
    local laneFrontPos = ourLaneFront
    local laneTier = GetLaneBuildingTier(lane)
    local allRazed = Strategy.AreAllLanesRazed()
    setEnemyAncient(gameState.enemyAncient)
    local hEnemyAncient = getEnemyAncient()
    local ourAncient = gameState.ourAncient
    local ourAncLoc = ourAncient and ourAncient:GetLocation() or locationState.teamFountain
    local currentObj = GetCurrentLaneObjectiveBuilding(lane, laneTier)
    local objLoc = currentObj and currentObj:GetLocation() or (hEnemyAncient and hEnemyAncient:GetLocation() or enemyLaneFront)
    local enemyFrontDistToOurAnc = jmz.GetDistance(enemyLaneFront, ourAncLoc)
    local objDistToOurAnc = jmz.GetDistance(objLoc, ourAncLoc)
    local activeFrontier = enemyFrontDistToOurAnc < objDistToOurAnc - 150 and enemyLaneFront or objLoc
    local currentObjIsTower = currentObj ~= nil and __TS__StringIncludes(
        currentObj:GetUnitName(),
        "tower"
    )
    local localOutnumbered = #enemiesHere > #alliesHere and not hasTeamAdvantage
    local safeHoldDist = (laneTier >= 3 and 1100 or 950) + (localOutnumbered and 300 or 0)
    local holdAnchor = currentObjIsTower and objLoc or activeFrontier
    local safeHoldLoc = stepBackAlongLane(
        lane,
        holdAnchor,
        safeHoldDist,
        ourAncLoc,
        currentObjIsTower and currentObj or nil,
        laneTier <= 2 and not localOutnumbered,
        true
    )
    local function clearPushFocusHero()
        local curT = jmz.GetProperTarget(bot)
        if curT ~= nil and not curT:IsNull() and curT:IsHero() and curT:GetTeam() ~= bot:GetTeam() then
            jmz.ClearCombatTarget(bot)
        end
    end
    if laneTier <= 2 and hEnemyAncient ~= nil and botState.distanceToAncient < 2350 then
        clearPushFocusHero()
        local holdDistToEnemyAnc = jmz.GetDistance(
            safeHoldLoc,
            hEnemyAncient:GetLocation()
        )
        if holdDistToEnemyAnc > botState.distanceToAncient + 350 then
            bot:Action_MoveToLocation(safeHoldLoc)
        else
            local exitPt = jmz.VectorTowards(botLocation, ourAncLoc, 900)
            bot:Action_MoveToLocation(exitPt)
        end
        return
    end
    local allowBaseDive = allRazed or gameState.aliveEnemyCount == 0 and Strategy.IsLaneRazed(lane)
    if not allowBaseDive and laneTier <= 3 and hEnemyAncient ~= nil then
        local enemyT4A = GetTower(gameState.enemyTeam, Tower.Base1)
        local enemyT4B = GetTower(gameState.enemyTeam, Tower.Base2)
        local t4TargetingBot = enemyT4A ~= nil and enemyT4A:GetAttackTarget() == bot or enemyT4B ~= nil and enemyT4B:GetAttackTarget() == bot
        local pastRaxLine = Strategy.IsPastEnemyBarracksLine(botLocation, lane, true)
        if t4TargetingBot or pastRaxLine then
            clearPushFocusHero()
            local candBack = currentObj and jmz.VectorTowards(
                currentObj:GetLocation(),
                ourAncLoc,
                380
            ) or jmz.VectorTowards(botLocation, ourAncLoc, 700)
            local candSafe = not Strategy.IsPastEnemyBarracksLine(candBack, lane, true)
            local safeBack = candSafe and candBack or jmz.VectorTowards(botLocation, ourAncLoc, 700)
            bot:Action_MoveToLocation(safeBack)
            return
        end
    end
    if laneTier <= 3 and currentObj ~= nil and hEnemyAncient ~= nil then
        local enemyAncLoc = hEnemyAncient:GetLocation()
        local objDistToEnemyAnc = GetUnitToUnitDistance(currentObj, hEnemyAncient)
        local frontDistToEnemyAnc = jmz.GetDistance(laneFrontPos, enemyAncLoc)
        if frontDistToEnemyAnc < objDistToEnemyAnc - 120 then
            local clampedFront = jmz.VectorTowards(
                currentObj:GetLocation(),
                ourAncLoc,
                300
            )
            laneFrontPos = clampedFront
            targetLoc = jmz.VectorTowards(
                currentObj:GetLocation(),
                ourAncLoc,
                math.max(360, offsetBehindRanged + 260)
            )
        end
    end
    local frontCreepDistToEnemyAnc = math.huge
    local frontAllyCreepCount = 0
    local frontRangedCreep = nil
    local frontRangedDist = math.huge
    local frontMeleeCreep = nil
    local frontMeleeDist = math.huge
    if hEnemyAncient ~= nil then
        local unitState = updateUnitStateCache()
        local objDistToEnemyAnc = currentObj ~= nil and GetUnitToUnitDistance(currentObj, hEnemyAncient) or 0
        for ____, c in ipairs(unitState.alliedCreeps) do
            do
                local __continue17
                repeat
                    if not jmz.IsValid(c) or not c:IsAlive() then
                        __continue17 = true
                        break
                    end
                    if GetUnitToLocationDistance(c, activeFrontier) <= 2000 then
                        local d = GetUnitToUnitDistance(c, hEnemyAncient)
                        if laneTier <= 3 and currentObj ~= nil and d < objDistToEnemyAnc - 220 then
                            __continue17 = true
                            break
                        end
                        if d < frontCreepDistToEnemyAnc then
                            frontCreepDistToEnemyAnc = d
                        end
                        frontAllyCreepCount = frontAllyCreepCount + 1
                        local cName = c:GetUnitName() or ""
                        local isRangedOrSiege = __TS__StringIncludes(cName, "ranged") or __TS__StringIncludes(cName, "siege") or c:GetAttackRange() > 260
                        if isRangedOrSiege then
                            if d < frontRangedDist then
                                frontRangedDist = d
                                frontRangedCreep = c
                            end
                        elseif d < frontMeleeDist then
                            frontMeleeDist = d
                            frontMeleeCreep = c
                        end
                    end
                    __continue17 = true
                until true
                if not __continue17 then
                    break
                end
            end
        end
    end
    local hasValidCreepWave = frontAllyCreepCount >= MIN_VALID_WAVE_CREEPS
    local ourFrontDistToObj = jmz.GetDistance(ourLaneFront, objLoc)
    local enemiesNearOurWave = #getCachedEnemiesNearLoc(ourLaneFront, 1800)
    local distBotToObj = GetUnitToLocationDistance(bot, objLoc)
    local crossLaneHGBackdoorOff = laneTier == 3 and currentObj ~= nil and not HasBackdoorProtect(currentObj) and distBotToObj <= 2400 and #alliesHere >= 2
    local objHasBackdoor = currentObj ~= nil and HasBackdoorProtect(currentObj)
    local ourFrontOutsideBase = jmz.GetDistance(ourLaneFront, ourAncLoc) >= 2400
    local mustEscortAlliedWave = not crossLaneHGBackdoorOff and laneTier <= 3 and frontAllyCreepCount == 0 and ourFrontDistToObj > 2600 and (objHasBackdoor or enemiesNearOurWave >= 1 or distBotToObj > 2500 or ourFrontDistToObj > 3200 and ourFrontOutsideBase)
    local formationLoc = safeHoldLoc
    if hasValidCreepWave and frontRangedCreep ~= nil then
        formationLoc = stepBackAlongLane(
            lane,
            frontRangedCreep:GetLocation(),
            offsetBehindRanged,
            ourAncLoc
        )
    elseif hasValidCreepWave and frontMeleeCreep ~= nil then
        formationLoc = stepBackAlongLane(
            lane,
            frontMeleeCreep:GetLocation(),
            offsetBehindRanged + 240,
            ourAncLoc
        )
    elseif mustEscortAlliedWave then
        formationLoc = stepBackAlongLane(
            lane,
            ourLaneFront,
            math.max(220, offsetBehindRanged),
            ourAncLoc
        )
    end
    targetLoc = formationLoc
    local distToTargetLoc = GetUnitToLocationDistance(bot, targetLoc)
    botState.distanceToTargetLoc = distToTargetLoc
    local curActionType = bot:GetCurrentActionType()
    local curAttackTarget = bot:GetAttackTarget()
    if laneTier >= 3 then
        local staging = Strategy.GetHighGroundStagingStatus(lane, activeFrontier)
        if not staging.ready then
            clearPushFocusHero()
            local stageLoc = hasValidCreepWave and formationLoc or (mustEscortAlliedWave and formationLoc or safeHoldLoc)
            if #enemiesHere == 0 and Strategy.TryFarmDuringStagingWait(
                bot,
                stageLoc,
                1300,
                10.5,
                true
            ) then
                return
            end
            if GetUnitToLocationDistance(bot, stageLoc) > 360 then
                bot:Action_MoveToLocation(stageLoc)
            elseif curActionType ~= BotActionType.Attack then
                local nextMoveAt = nextMovementTimeByBot[unitKey] or 0
                if now >= nextMoveAt then
                    bot:Action_MoveToLocation(jmz.GetRandomLocationWithinDist(stageLoc, 0, 200))
                    nextMovementTimeByBot[unitKey] = now + RandomFloat(1.4, 2.4)
                end
            end
            return
        end
    elseif laneTier <= 2 and not Strategy.GetOuterPushStagingReady(lane, laneTier, objLoc) then
        clearPushFocusHero()
        local outerHoldDist = laneTier == 2 and (#enemiesHere >= 2 and #alliesHere < 4 and 2750 or 2250) or 1650
        local t2HoldLoc = stepBackAlongLane(lane, objLoc, outerHoldDist, ourAncLoc)
        local stageLoc = mustEscortAlliedWave and formationLoc or t2HoldLoc
        if #enemiesHere == 0 and Strategy.TryFarmDuringStagingWait(
            bot,
            stageLoc,
            1300,
            10.5,
            true
        ) then
            return
        end
        if GetUnitToLocationDistance(bot, stageLoc) > 360 then
            bot:Action_MoveToLocation(stageLoc)
        else
            local nextMoveAt = nextMovementTimeByBot[unitKey] or 0
            if now >= nextMoveAt then
                bot:Action_MoveToLocation(jmz.GetRandomLocationWithinDist(stageLoc, 0, 200))
                nextMovementTimeByBot[unitKey] = now + RandomFloat(1.4, 2.4)
            end
        end
        return
    end
    if not allowBaseDive and laneTier >= 3 and hEnemyAncient ~= nil and botState.distanceToAncient < 3900 then
        local committingEnemies = getCachedEnemiesNearLoc(objLoc, 1150)
        local curObjD = currentObj ~= nil and GetUnitToUnitDistance(currentObj, hEnemyAncient) or 2500
        local onEnemyHG = botState.distanceToAncient < curObjD + 360
        if #committingEnemies >= 3 and onEnemyHG and currentObjIsTower and (localFight.ratio < 0.88 or #alliesHere < #committingEnemies or #alliesHere == #committingEnemies and not hasTeamAdvantage and localFight.ratio < 1) then
            clearPushFocusHero()
            local pullDownLoc = stepBackAlongLane(
                lane,
                holdAnchor,
                1300,
                ourAncLoc,
                currentObj,
                false,
                true
            )
            bot:Action_MoveToLocation(pullDownLoc)
            return
        end
    end
    if #enemiesWithin600 > 0 and (localFight.ratio >= 0.72 or hasTeamAdvantage or #alliesHere >= #enemiesWithin600) then
        local focusEnemy = nil
        local bestScore = -1
        for ____, e in ipairs(enemiesWithin600) do
            do
                local __continue43
                repeat
                    if not jmz.IsValidHero(e) or jmz.IsSuspiciousIllusion(e) or not jmz.CanBeAttacked(e) then
                        __continue43 = true
                        break
                    end
                    if e:HasModifier("modifier_abaddon_borrowed_time") or e:HasModifier("modifier_item_aeon_disk_buff") or e:HasModifier("modifier_skeleton_king_reincarnation_scepter_active") then
                        __continue43 = true
                        break
                    end
                    if not allowBaseDive and Strategy.IsPastEnemyBarracksLine(
                        e:GetLocation(),
                        nil,
                        false
                    ) then
                        __continue43 = true
                        break
                    end
                    local sc = (1.35 - jmz.GetHP(e)) * (jmz.IsCore(e) and 1.3 or 1) + (600 - GetUnitToUnitDistance(bot, e)) / 1200
                    if sc > bestScore then
                        bestScore = sc
                        focusEnemy = e
                    end
                    __continue43 = true
                until true
                if not __continue43 then
                    break
                end
            end
        end
        if focusEnemy ~= nil then
            jmz.SetCombatTarget(bot, focusEnemy)
            bot:Action_AttackUnit(focusEnemy, false)
            return
        end
    end
    clearPushFocusHero()
    local hgTarget = SelectOrStickHGTarget(bot, lane, targetLoc)
    local anyTowerTargetingBot = __TS__ArraySome(
        nEnemyTowers,
        function(____, tw) return jmz.IsValidBuilding(tw) and tw:GetAttackTarget() == bot end
    )
    local targetIsTower = hgTarget ~= nil and __TS__StringIncludes(
        hgTarget:GetUnitName(),
        "tower"
    )
    local canTankCurrentTower = targetIsTower and hgTarget ~= nil and Strategy.CanTankTowerDamage(bot, hgTarget)
    local ____temp_3 = hgTarget ~= nil and not HasBackdoorProtect(hgTarget)
    if ____temp_3 then
        local ____targetIsTower_2
        if targetIsTower then
            ____targetIsTower_2 = Strategy.HasAlliedMeleeCreepTankingTower(bot, hgTarget)
        else
            ____targetIsTower_2 = #nAllyCreeps >= 1 or #nEnemyTowers == 0
        end
        ____temp_3 = ____targetIsTower_2
    end
    local hasMeleeTankForTarget = ____temp_3
    local safeBuildingHit = hasMeleeTankForTarget and not anyTowerTargetingBot or canTankCurrentTower
    local finishingLowBuilding = hgTarget ~= nil and safeBuildingHit and hgTarget:CanBeSeen() and hgTarget:GetMaxHealth() > 0 and hgTarget:GetHealth() / hgTarget:GetMaxHealth() < 0.16
    local canHitUndefendedBuilding = hgTarget ~= nil and not targetIsTower and not HasBackdoorProtect(hgTarget) and #nEnemyTowers == 0
    local engageTankingRange = laneTier <= 2 and 1500 or botAttackRange + 550
    local canContinueBuildingAttack = hasValidCreepWave or canTankCurrentTower or finishingLowBuilding or canHitUndefendedBuilding or safeBuildingHit and hgTarget ~= nil and jmz.IsInRange(bot, hgTarget, engageTankingRange)
    if hEnemyAncient ~= nil and (laneTier >= 3 or #nEnemyTowers > 0) then
        local nearEnemyTowerOrHG = #nEnemyTowers > 0 or botState.distanceToAncient < 4600
        local insideTowerDangerZone = currentObjIsTower and currentObj ~= nil and GetUnitToUnitDistance(bot, currentObj) < safeHoldDist - 120 or __TS__ArraySome(
            nEnemyTowers,
            function(____, tw) return jmz.IsValidBuilding(tw) and GetUnitToUnitDistance(bot, tw) < 860 end
        )
        if not canContinueBuildingAttack and nearEnemyTowerOrHG and insideTowerDangerZone then
            bot:Action_MoveToLocation(mustEscortAlliedWave and formationLoc or safeHoldLoc)
            return
        end
        if not safeBuildingHit and not canHitUndefendedBuilding and nearEnemyTowerOrHG and insideTowerDangerZone and botState.distanceToAncient < frontCreepDistToEnemyAnc + 60 then
            bot:Action_MoveToLocation((hasValidCreepWave or mustEscortAlliedWave) and formationLoc or safeHoldLoc)
            return
        end
    end
    for ____, tw in ipairs(nEnemyTowers) do
        do
            local __continue55
            repeat
                if not jmz.IsValidBuilding(tw) then
                    __continue55 = true
                    break
                end
                local isDivingOtherTower = not allowBaseDive and currentObj ~= nil and tw ~= currentObj and GetUnitToUnitDistance(bot, tw) <= 860 and (UnitIsT4(tw) or UnitIsT3(tw))
                if not isDivingOtherTower and Strategy.CanTankTowerDamage(bot, tw) then
                    __continue55 = true
                    break
                end
                local isTowerAggro = tw:GetAttackTarget() == bot or not safeBuildingHit and bot:WasRecentlyDamagedByTower(#nAllyCreeps <= 1 and 2.5 or 1.5)
                if isDivingOtherTower or isTowerAggro then
                    local nDamage = tw:GetAttackDamage() * tw:GetAttackSpeed() * 5 - bot:GetHealthRegen() * 5
                    if isDivingOtherTower or tw:GetAttackTarget() == bot or bot:GetActualIncomingDamage(nDamage, DamageType.Physical) / bot:GetHealth() > 0.15 then
                        local useHold = GetUnitToLocationDistance(tw, safeHoldLoc) >= 880 and GetUnitToLocationDistance(bot, safeHoldLoc) <= 1400
                        local retreatLoc = useHold and safeHoldLoc or jmz.VectorTowards(botLocation, ourAncLoc, 500)
                        bot:Action_MoveToLocation(retreatLoc)
                        return
                    end
                end
                __continue55 = true
            until true
            if not __continue55 then
                break
            end
        end
    end
    local t4StillUp = GetTower(gameState.enemyTeam, Tower.Base1) ~= nil or GetTower(gameState.enemyTeam, Tower.Base2) ~= nil
    local alliesNearAncient = hEnemyAncient and jmz.GetAlliesNearLoc(
        hEnemyAncient:GetLocation(),
        1600
    )
    if hEnemyAncient and not t4StillUp and allowBaseDive and botState.distanceToAncient < 1000 and jmz.CanBeAttacked(hEnemyAncient) and not HasBackdoorProtect(hEnemyAncient) and (#GetAllyHeroesAttackingUnit(hEnemyAncient) >= 3 or #GetAllyCreepsAttackingUnit(hEnemyAncient) >= 4 or hEnemyAncient:GetHealthRegen() < 20 or (alliesNearAncient and #alliesNearAncient or 0) >= 4) then
        bot:Action_AttackUnit(hEnemyAncient, false)
        return
    end
    local buildingFocusRange = math.max(botAttackRange + 420, laneTier <= 2 and 980 or 760)
    if hgTarget and (safeBuildingHit or canHitUndefendedBuilding) and canContinueBuildingAttack and jmz.IsInRange(bot, hgTarget, buildingFocusRange) and (hasTeamAdvantage or canTankCurrentTower or canHitUndefendedBuilding or localFight.ratio >= 0.88 or #alliesHere >= #enemiesHere) then
        if curActionType == BotActionType.Attack and curAttackTarget == hgTarget then
            return
        end
        bot:Action_AttackUnit(hgTarget, false)
        return
    end
    local nRange = math.min(700 + botAttackRange, 1600)
    if hEnemyAncient and botState.distanceToAncient < 2600 then
        nRange = 1600
    end
    local nCreeps = botState.nearbyCreeps
    local creepCacheKey = (("specialCreeps_" .. unitKey) .. "_") .. tostring(math.floor(now * 5))
    nCreeps = getCachedData(
        creepCacheKey,
        0.2,
        function() return GetSpecialUnitsNearby(bot, nCreeps, nRange) end
    )
    local vTeamFountain = locationState.teamFountain
    local bTowerNearby = jmz.IsValidBuilding(nEnemyTowers[1])
    local towerDistanceToFountain = bTowerNearby and GetUnitToLocationDistance(nEnemyTowers[1], vTeamFountain) or 0
    local objDistToAncForCreep = currentObj ~= nil and hEnemyAncient ~= nil and GetUnitToUnitDistance(currentObj, hEnemyAncient) or 0
    local t4A = GetTower(gameState.enemyTeam, Tower.Base1)
    local t4B = GetTower(gameState.enemyTeam, Tower.Base2)
    local function isSafePushCreep(creep)
        if not creep or not jmz.IsValid(creep) or not jmz.CanBeAttacked(creep) then
            return false
        end
        if creep:GetTeam() == gameState.team then
            return false
        end
        if jmz.IsTormentor(creep) or jmz.IsRoshan(creep) then
            return false
        end
        if bTowerNearby and GetUnitToLocationDistance(creep, vTeamFountain) >= towerDistanceToFountain then
            return false
        end
        if mustEscortAlliedWave and objHasBackdoor and bTowerNearby and GetUnitToUnitDistance(creep, nEnemyTowers[1]) < 1300 then
            return false
        end
        if not hasValidCreepWave and not canTankCurrentTower and bTowerNearby and GetUnitToUnitDistance(creep, nEnemyTowers[1]) < 820 then
            return false
        end
        if not allowBaseDive and laneTier <= 3 and hEnemyAncient ~= nil then
            if currentObj ~= nil and GetUnitToUnitDistance(creep, hEnemyAncient) < objDistToAncForCreep - 150 then
                return false
            end
            if t4A ~= nil and GetUnitToUnitDistance(creep, t4A) <= 920 or t4B ~= nil and GetUnitToUnitDistance(creep, t4B) <= 920 then
                return false
            end
        end
        return true
    end
    if curAttackTarget ~= nil and not curAttackTarget:IsHero() and not curAttackTarget:IsBuilding() and isSafePushCreep(curAttackTarget) and jmz.IsInRange(bot, curAttackTarget, botAttackRange + 160) then
        if curActionType == BotActionType.Attack then
            return
        end
        bot:Action_AttackUnit(curAttackTarget, false)
        return
    end
    local bestCreep = nil
    local bestCreepScore = math.huge
    for ____, creep in ipairs(nCreeps) do
        do
            local __continue78
            repeat
                if not isSafePushCreep(creep) then
                    __continue78 = true
                    break
                end
                local dCreep = GetUnitToUnitDistance(bot, creep)
                local cName = creep:GetUnitName() or ""
                local inRangePenalty = dCreep <= botAttackRange + 80 and 0 or (dCreep - botAttackRange) * 2.2
                local prioBonus = (__TS__StringIncludes(cName, "ranged") or __TS__StringIncludes(cName, "siege") or __TS__StringIncludes(cName, "flagbearer")) and -140 or 0
                local sc = inRangePenalty + creep:GetHealth() * 0.25 + prioBonus
                if sc < bestCreepScore then
                    bestCreepScore = sc
                    bestCreep = creep
                end
                __continue78 = true
            until true
            if not __continue78 then
                break
            end
        end
    end
    if bestCreep ~= nil then
        bot:Action_AttackUnit(bestCreep, false)
        return
    end
    if hgTarget then
        if (not targetIsTower or safeBuildingHit) and canContinueBuildingAttack then
            if curActionType == BotActionType.Attack and curAttackTarget == hgTarget then
                return
            end
            bot:Action_AttackUnit(hgTarget, false)
            return
        end
        if mustEscortAlliedWave then
            if GetUnitToLocationDistance(bot, targetLoc) > 260 then
                bot:Action_MoveToLocation(targetLoc)
            elseif GetUnitToLocationDistance(bot, ourLaneFront) > 180 then
                bot:Action_AttackMove(ourLaneFront)
            end
            return
        end
        if not hasValidCreepWave and #enemiesHere == 0 and GetUnitToLocationDistance(bot, safeHoldLoc) <= 1050 then
            local fastNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 950, 6.5)
            if fastNeutral ~= nil then
                if curActionType == BotActionType.Attack and curAttackTarget == fastNeutral then
                    return
                end
                bot:Action_AttackUnit(fastNeutral, false)
                return
            end
            local peekLoc = Strategy.FindQuickPushGapCampToPeek(bot, safeHoldLoc, 850)
            if peekLoc ~= nil then
                bot:Action_MoveToLocation(peekLoc)
                return
            end
        end
        if GetUnitToLocationDistance(bot, safeHoldLoc) > 220 then
            bot:Action_MoveToLocation(safeHoldLoc)
        end
        return
    end
    if #enemiesHere == 0 and not allRazed and jmz.GetHP(bot) >= 0.55 then
        local sideNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 1000, 6.5)
        if sideNeutral ~= nil then
            if curActionType == BotActionType.Attack and curAttackTarget == sideNeutral then
                return
            end
            bot:Action_AttackUnit(sideNeutral, true)
            return
        end
    end
    if distToTargetLoc > 1800 and #enemiesHere == 0 and not allRazed and jmz.GetHP(bot) >= 0.6 then
        local routeNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 1000, 5.5)
        if routeNeutral ~= nil then
            if curActionType == BotActionType.Attack and curAttackTarget == routeNeutral then
                return
            end
            bot:Action_AttackUnit(routeNeutral, false)
            return
        end
    end
    if curActionType == BotActionType.Attack and curAttackTarget ~= nil and jmz.IsValid(curAttackTarget) then
        return
    end
    if distToTargetLoc > 320 then
        bot:Action_MoveToLocation(targetLoc)
        return
    else
        local nextMoveAt = nextMovementTimeByBot[unitKey] or 0
        if now >= nextMoveAt and (curActionType == BotActionType.None or curActionType == BotActionType.Idle) then
            local attackMoveLoc = jmz.GetRandomLocationWithinDist(targetLoc, 0, 200)
            bot:Action_AttackMove(attackMoveLoc)
            nextMovementTimeByBot[unitKey] = now + RandomFloat(1.5, 2.5)
            return
        end
    end
end
return ____exports
