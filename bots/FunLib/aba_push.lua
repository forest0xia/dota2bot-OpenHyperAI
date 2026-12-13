--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ArrayFilter(self, callbackfn, thisArg)
    local result = {}
    local len = 0
    for i = 1, #self do
        if callbackfn(thisArg, self[i], i - 1, self) then
            len = len + 1
            result[len] = self[i]
        end
    end
    return result
end

local function __TS__StringIncludes(self, searchString, position)
    if not position then
        position = 1
    else
        position = position + 1
    end
    local index = string.find(self, searchString, position, true)
    return index ~= nil
end

local function __TS__ArrayPush(self, ...)
    local items = {...}
    local len = #self
    for i = 1, #items do
        len = len + 1
        self[len] = items[i]
    end
    return len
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
local updateGameStateCache, updateLocationStateCache, updateUnitStateCache, setPushReason, presence_adjust, pingTimeDelta, StartToPushTime, BOT_MODE_DESIRE_EXTRA_LOW, hEnemyAncient, PUSH_CACHE_TTL, gameStateCache, locationStateCache, unitStateCache, BASE_ANC_RADIUS
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Strategy = require(GetScriptDirectory().."/FunLib/aba_strategy")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Barracks = ____dota.Barracks
local BotActionType = ____dota.BotActionType
local BotMode = ____dota.BotMode
local BotModeDesire = ____dota.BotModeDesire
local DamageType = ____dota.DamageType
local Lane = ____dota.Lane
local Tower = ____dota.Tower
local UnitType = ____dota.UnitType
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local IsValidUnit = ____utils.IsValidUnit
local ____global_cache = require(GetScriptDirectory().."/FunLib/global_cache")
local getGlobalGameState = ____global_cache.getGlobalGameState
local getGlobalLocationState = ____global_cache.getGlobalLocationState
local getCachedAlliesNearLoc = ____global_cache.getCachedAlliesNearLoc
local getCachedEnemiesNearLoc = ____global_cache.getCachedEnemiesNearLoc
local autoCleanupCache = ____global_cache.autoCleanupCache
local getCachedData = ____global_cache.getCachedData
function updateGameStateCache()
    local now = DotaTime()
    if gameStateCache and now - gameStateCache.lastUpdate < PUSH_CACHE_TTL then
        return gameStateCache
    end
    local team = GetTeam()
    local enemyTeam = GetOpposingTeam()
    local currentTime = DotaTime()
    local gameMode = GetGameMode()
    local adjustedTime = gameMode == 23 and currentTime * 2 or currentTime
    gameStateCache = {
        lastUpdate = now,
        currentTime = adjustedTime,
        gameMode = gameMode,
        team = team,
        enemyTeam = enemyTeam,
        ourAncient = GetAncient(team),
        enemyAncient = GetAncient(enemyTeam),
        aliveAllyCount = jmz.GetNumOfAliveHeroes(false),
        aliveEnemyCount = jmz.GetNumOfAliveHeroes(true),
        aliveAllyCoreCount = jmz.GetAliveCoreCount(false),
        aliveEnemyCoreCount = jmz.GetAliveCoreCount(true),
        teamNetworth = (jmz.GetInventoryNetworth()),
        enemyNetworth = select(
            2,
            jmz.GetInventoryNetworth()
        ),
        averageLevel = jmz.GetAverageLevel(false),
        hasAegis = jmz.DoesTeamHaveAegis(),
        isEarlyGame = jmz.IsEarlyGame(),
        isMidGame = jmz.IsMidGame(),
        isLateGame = jmz.IsLateGame(),
        isLaningPhase = jmz.IsInLaningPhase()
    }
    return gameStateCache
end
function updateLocationStateCache()
    local now = DotaTime()
    if locationStateCache and now - locationStateCache.lastUpdate < PUSH_CACHE_TTL then
        return locationStateCache
    end
    local team = GetTeam()
    locationStateCache = {
        lastUpdate = now,
        laneFronts = {
            [Lane.Top] = GetLaneFrontLocation(team, Lane.Top, 0),
            [Lane.Mid] = GetLaneFrontLocation(team, Lane.Mid, 0),
            [Lane.Bot] = GetLaneFrontLocation(team, Lane.Bot, 0)
        },
        teamFountain = jmz.GetTeamFountain(),
        enemyFountain = jmz.GetTeamFountain(),
        roshanLocation = jmz.GetCurrentRoshanLocation(),
        tormentorLocation = jmz.GetTormentorLocation(team),
        tormentorWaitingLocation = jmz.GetTormentorWaitingLocation(team)
    }
    return locationStateCache
end
function updateUnitStateCache()
    local now = DotaTime()
    if unitStateCache and now - unitStateCache.lastUpdate < PUSH_CACHE_TTL then
        return unitStateCache
    end
    unitStateCache = {
        lastUpdate = now,
        enemyBuildings = GetUnitList(UnitType.EnemyBuildings),
        alliedHeroes = GetUnitList(UnitType.AlliedHeroes),
        enemyHeroes = __TS__ArrayFilter(
            GetUnitList(UnitType.Enemies),
            function(____, u) return jmz.IsValidHero(u) end
        ),
        alliedCreeps = GetUnitList(UnitType.AlliedCreeps),
        enemyCreeps = __TS__ArrayFilter(
            GetUnitList(UnitType.Enemies),
            function(____, u) return u:IsCreep() or u:IsAncientCreep() end
        )
    }
    return unitStateCache
end
function setPushReason(bot, lane, reason)
    local b = bot
    b._pushReason = reason
    if not b._pushReasons then
        b._pushReasons = {}
    end
    b._pushReasons[lane] = reason
end
function ____exports.GetPushDesireHelper(bot, lane)
    if bot.laneToPush == nil then
        bot.laneToPush = lane
    end
    autoCleanupCache()
    Strategy.UpdateTracker()
    local gameState = getGlobalGameState()
    local locationState = getGlobalLocationState()
    local timeline = Strategy.GetPushTimelineState()
    local laneTier = ____exports.GetLaneBuildingTier(lane)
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
    hEnemyAncient = gameState.enemyAncient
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
    if enemiesAtAncient >= 1 or enemiesOnOurHG >= 1 then
        setPushReason(bot, lane, "ret_enemies_at_ancient")
        return BotModeDesire.ExtraLow
    end
    if Strategy.IsAssignedDefender(bot) then
        setPushReason(bot, lane, "ret_assigned_defender")
        return BotModeDesire.ExtraLow
    end
    if gameState.aliveAllyCount <= gameState.aliveEnemyCount - 2 then
        setPushReason(bot, lane, "ret_down_2plus_heroes")
        return BotModeDesire.None
    end
    local laneFront = GetLaneFrontLocation(gameState.team, lane, 0)
    local distBotToLaneFront = GetUnitToLocationDistance(bot, laneFront)
    local alliesAtLaneFront = #jmz.GetAlliesNearLoc(laneFront, 2200)
    local laneFrontSafe = Strategy.IsLaneLocationSafeToFarm(lane, laneFront)
    if not laneFrontSafe and distBotToLaneFront < 2000 and #alliesHere <= 1 and alliesAtLaneFront <= 1 and gameState.aliveEnemyCount >= 3 then
        setPushReason(bot, lane, "ret_overextended_solo")
        return BotModeDesire.None
    end
    local teamObj = Strategy.GetTeamObjective()
    local preferredLane = teamObj.active and teamObj.type == "push" and teamObj.lane ~= nil and teamObj.lane or ____exports.WhichLaneToPush(bot, lane)
    local campaign = Strategy.EvaluatePushCampaign(bot, preferredLane)
    local shouldJoinCamp = campaign.active and Strategy.ShouldJoinPushCampaign(bot)
    local isCampaignLane = shouldJoinCamp and campaign.lane == lane
    if teamObj.active and teamObj.type == "push" and teamObj.lane ~= nil and teamObj.lane ~= lane then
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
            return BotModeDesire.VeryLow
        end
        if isCampaignLane then
            nMaxDesire = math.max(nMaxDesire, 0.92)
        end
    elseif not isCampaignLane and teamPower.ratio < 0.82 and 5 - gameState.aliveEnemyCount < 2 then
        setPushReason(bot, lane, "ret_team_too_weak")
        return BotModeDesire.VeryLow
    elseif isCampaignLane then
        nMaxDesire = math.max(nMaxDesire, 0.88)
    end
    local botHpNow = jmz.GetHP(bot)
    if botHpNow < 0.35 or (botHpNow < 0.45 and not Strategy.IsSiegeTankOrHeartHolder(bot, bot:GetLocation())) then
        nMaxDesire = math.min(nMaxDesire, 0.25)
    end
    local timelineUrgent = laneTier == 1 and timeline.pushT1Now or laneTier == 2 and timeline.pushT2Now
    if gameState.aliveEnemyCount >= 5 and gameState.aliveAllyCount <= gameState.aliveEnemyCount then
        if isHighGroundPush and isCampaignLane then
            nMaxDesire = math.min(nMaxDesire, 0.88)
        elseif isCampaignLane or timelineUrgent and teamPower.ratio >= 0.88 then
            nMaxDesire = math.min(nMaxDesire, 0.74)
        else
            nMaxDesire = math.min(nMaxDesire, 0.56)
        end
    end
    local closeEnemies600 = getCachedEnemiesNearLoc(
        bot:GetLocation(),
        600
    )
    if #closeEnemies600 > 0 and #alliesHere >= #closeEnemies600 then
        nMaxDesire = math.min(nMaxDesire, 0.62)
    end
    if botActiveMode == BotMode.PushTowerTop then
        bot.laneToPush = Lane.Top
    elseif botActiveMode == BotMode.PushTowerMid then
        bot.laneToPush = Lane.Mid
    elseif botActiveMode == BotMode.PushTowerBot then
        bot.laneToPush = Lane.Bot
    end
    -- Use raw DotaTime() (NOT gameState.currentTime which is 2x in Turbo!) so Turbo thresholds are never double-halved
    local currentTime = DotaTime()
    jmz.Utils.GameStates = jmz.Utils.GameStates or ({})
    jmz.Utils.GameStates.defendPings = jmz.Utils.GameStates.defendPings or ({pingedTime = GameTime()})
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
        nMaxDesire = 0.75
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
        nMaxDesire = 0.65
    end
    local networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth
    local enemyAverageLevel = jmz.GetAverageLevel(true)
    local levelAdvantage = gameState.averageLevel - enemyAverageLevel
    local hasSignificantAdvantage = networthAdvantage > 15000 or levelAdvantage > 2
    local enemyDeadCount = 5 - gameState.aliveEnemyCount
    local pickoffMinTime = timeline.isTurbo and 6 * 60 or 12 * 60
    local hasPickoffAdvantage = enemyDeadCount >= 1 and aAliveCount > eAliveCount and currentTime >= pickoffMinTime
    local powerplayBonus = 0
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
    if #alliesHere < #enemiesHere and #alliesHere <= eAliveCount - 1 and aAliveCount < eAliveCount then
        if hasSignificantAdvantage and #alliesHere >= #enemiesHere - 1 then
            nMaxDesire = math.min(nMaxDesire, 0.6)
        else
            return BotModeDesire.VeryLow
        end
    end
    local vEnemyLaneFrontLocation = GetLaneFrontLocation(gameState.enemyTeam, lane, 0)
    local waitForSpells = ____exports.ShouldWaitForImportantItemsSpells(vEnemyLaneFrontLocation)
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
        if ____exports.HasBackdoorProtect(botTarget) then
            return BOT_MODE_DESIRE_EXTRA_LOW
        end
    end
    local t4Alive = GetTower(gameState.enemyTeam, Tower.Base1) ~= nil or GetTower(gameState.enemyTeam, Tower.Base2) ~= nil
    if hEnemyAncient and not t4Alive and (allThreeRazed or eAliveCount <= 1) and GetUnitToUnitDistance(bot, hEnemyAncient) < nSearchRange * 0.5 and jmz.CanBeAttacked(hEnemyAncient) and not bot:WasRecentlyDamagedByAnyHero(1) and jmz.GetHP(bot) > 0.5 and not ____exports.HasBackdoorProtect(hEnemyAncient) then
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
            local resDesire = RemapValClamped(
                (nPushDesire + powerplayBonus) * jmz.GetHP(bot),
                0,
                maxPushScale,
                0,
                nMaxDesire
            )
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
function presence_adjust(score, loc)
    local allies = #jmz.GetAlliesNearLoc(loc, 1600)
    return score / (1 + 0.25 * allies)
end
function ____exports.WhichLaneToPush(_bot, _lane)
    if Strategy.AreAllLanesRazed() then
        return Lane.Mid
    end
    local activeCamp = Strategy.GetActivePushCampaign()
    if activeCamp and activeCamp.active and activeCamp.lane ~= nil and not Strategy.IsLaneRazed(activeCamp.lane) then
        return activeCamp.lane
    end
    local locationState = updateLocationStateCache()
    local gameState = updateGameStateCache()
    local topLaneScore = 0
    local midLaneScore = 0
    local botLaneScore = 0
    local vTop = locationState.laneFronts[Lane.Top]
    local vMid = locationState.laneFronts[Lane.Mid]
    local vBot = locationState.laneFronts[Lane.Bot]
    local teamMembers = GetUnitList(UnitType.AlliedHeroes)
    for ____, member in ipairs(teamMembers) do
        if jmz.IsValidHero(member) then
            local topDist = GetUnitToLocationDistance(member, vTop)
            local midDist = GetUnitToLocationDistance(member, vMid)
            local botDist = GetUnitToLocationDistance(member, vBot)
            if jmz.IsCore(member) and member and not member:IsBot() then
                topDist = topDist * 0.2
                midDist = midDist * 0.2
                botDist = botDist * 0.2
            elseif not jmz.IsCore(member) then
                topDist = topDist * 1.5
                midDist = midDist * 1.5
                botDist = botDist * 1.5
            end
            topLaneScore = topLaneScore + topDist
            midLaneScore = midLaneScore + midDist
            botLaneScore = botLaneScore + botDist
        end
    end
    local countTop = 0
    local countMid = 0
    local countBot = 0
    for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
        if IsHeroAlive(id) then
            local info = GetHeroLastSeenInfo(id)
            if info and info ~= nil then
                local dInfo = info[1]
                if dInfo and dInfo ~= nil then
                    if jmz.GetDistance(vTop, dInfo.location) <= 1600 then
                        countTop = countTop + 1
                    elseif jmz.GetDistance(vMid, dInfo.location) <= 1600 then
                        countMid = countMid + 1
                    elseif jmz.GetDistance(vBot, dInfo.location) <= 1600 then
                        countBot = countBot + 1
                    end
                end
            end
        end
    end
    local hTeleports = GetIncomingTeleports()
    for ____, tp in ipairs(hTeleports) do
        if tp and ____exports.IsEnemyTP(tp.playerid) then
            if jmz.GetDistance(vTop, tp.location) <= 1600 then
                countTop = countTop + 1
            elseif jmz.GetDistance(vMid, tp.location) <= 1600 then
                countMid = countMid + 1
            elseif jmz.GetDistance(vBot, tp.location) <= 1600 then
                countBot = countBot + 1
            end
        end
    end
    topLaneScore = topLaneScore * (0.05 * countTop + 1)
    midLaneScore = midLaneScore * (0.05 * countMid + 1)
    botLaneScore = botLaneScore * (0.05 * countBot + 1)
    local topTier = ____exports.GetLaneBuildingTier(Lane.Top)
    local midTier = ____exports.GetLaneBuildingTier(Lane.Mid)
    local botTier = ____exports.GetLaneBuildingTier(Lane.Bot)
    local timeline = Strategy.GetPushTimelineState()
    local hgEval = Strategy.EvaluateHighGroundPush()
    if timeline.pushT1Now then
        if topTier == 1 then
            topLaneScore = topLaneScore * 0.25
        end
        if midTier == 1 then
            midLaneScore = midLaneScore * 0.25
        end
        if botTier == 1 then
            botLaneScore = botLaneScore * 0.25
        end
    elseif timeline.pushT2Now then
        if topTier == 2 then
            topLaneScore = topLaneScore * 0.3
        end
        if midTier == 2 then
            midLaneScore = midLaneScore * 0.3
        end
        if botTier == 2 then
            botLaneScore = botLaneScore * 0.3
        end
    end
    if not hgEval.allowed then
        if topTier >= 3 then
            topLaneScore = topLaneScore * 4
        end
        if midTier >= 3 then
            midLaneScore = midLaneScore * 4
        end
        if botTier >= 3 then
            botLaneScore = botLaneScore * 4
        end
    end
    if midTier < topTier and midTier < botTier then
        midLaneScore = midLaneScore * 0.5
        if not jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Mid) then
            midLaneScore = midLaneScore * 0.5
        end
    elseif topTier < midTier and topTier < botTier then
        topLaneScore = topLaneScore * 0.5
        if not jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Top) then
            topLaneScore = topLaneScore * 0.5
        end
    elseif botTier < topTier and botTier < midTier then
        botLaneScore = botLaneScore * 0.5
        if not jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Bot) then
            botLaneScore = botLaneScore * 0.5
        end
    end
    topLaneScore = presence_adjust(topLaneScore, vTop)
    midLaneScore = presence_adjust(midLaneScore, vMid)
    botLaneScore = presence_adjust(botLaneScore, vBot)
    if midTier < 4 then
        midLaneScore = midLaneScore / 1.2
    end
    if topTier >= 4 then
        topLaneScore = math.huge
    end
    if midTier >= 4 then
        midLaneScore = math.huge
    end
    if botTier >= 4 then
        botLaneScore = math.huge
    end
    if topLaneScore < midLaneScore and topLaneScore < botLaneScore then
        return Lane.Top
    end
    if midLaneScore < topLaneScore and midLaneScore < botLaneScore then
        return Lane.Mid
    end
    if botLaneScore < topLaneScore and botLaneScore < midLaneScore then
        return Lane.Bot
    end
    if topTier < 4 and topTier <= midTier and topTier <= botTier then
        return Lane.Top
    end
    if midTier < 4 and midTier <= topTier and midTier <= botTier then
        return Lane.Mid
    end
    if botTier < 4 then
        return Lane.Bot
    end
    return Lane.Mid
end
function ____exports.IsEnemyTP(nID)
    local gameState = updateGameStateCache()
    for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
        if id == nID then
            return true
        end
    end
    return false
end
--- Include micro-summons & dominated units into "nearby creeps" for push thinning
function ____exports.GetSpecialUnitsNearby(bot, hUnitList, nRadius)
    local unitState = updateUnitStateCache()
    local hCreepList = {unpack(hUnitList)}
    for ____, unit in ipairs(unitState.enemyHeroes) do
        if IsValidUnit(unit) and jmz.IsInRange(bot, unit, nRadius) then
            local s = unit:GetUnitName()
            if __TS__StringIncludes(s, "invoker_forge_spirit") or __TS__StringIncludes(s, "lycan_wolf") or __TS__StringIncludes(s, "eidolon") or __TS__StringIncludes(s, "beastmaster_boar") or __TS__StringIncludes(s, "beastmaster_greater_boar") or __TS__StringIncludes(s, "furion_treant") or __TS__StringIncludes(s, "broodmother_spiderling") or __TS__StringIncludes(s, "skeleton_warrior") or __TS__StringIncludes(s, "warlock_golem") or unit:HasModifier("modifier_dominated") or unit:HasModifier("modifier_chen_holy_persuasion") then
                hCreepList[#hCreepList + 1] = unit
            end
        end
    end
    return hCreepList
end
function ____exports.GetAllyHeroesAttackingUnit(hUnit)
    local unitState = updateUnitStateCache()
    local out = {}
    for ____, ally in ipairs(unitState.alliedHeroes) do
        if jmz.IsValidHero(ally) and not jmz.IsSuspiciousIllusion(ally) and not jmz.IsMeepoClone(ally) and ally:GetAttackTarget() == hUnit then
            out[#out + 1] = ally
        end
    end
    return out
end
function ____exports.GetAllyCreepsAttackingUnit(hUnit)
    local unitState = updateUnitStateCache()
    local out = {}
    for ____, creep in ipairs(unitState.alliedCreeps) do
        if jmz.IsValid(creep) and creep:GetAttackTarget() == hUnit then
            out[#out + 1] = creep
        end
    end
    return out
end
--- Returns 1..4 for the highest structure on that lane that is still alive on the enemy team
function ____exports.GetLaneBuildingTier(nLane)
    local gameState = updateGameStateCache()
    local enemyTeam = gameState.enemyTeam
    if nLane == Lane.Top then
        if GetTower(enemyTeam, Tower.Top1) ~= nil then
            return 1
        elseif GetTower(enemyTeam, Tower.Top2) ~= nil then
            return 2
        elseif GetTower(enemyTeam, Tower.Top3) ~= nil or GetBarracks(enemyTeam, Barracks.TopMelee) ~= nil or GetBarracks(enemyTeam, Barracks.TopRanged) ~= nil then
            return 3
        else
            return 4
        end
    elseif nLane == Lane.Mid then
        if GetTower(enemyTeam, Tower.Mid1) ~= nil then
            return 1
        elseif GetTower(enemyTeam, Tower.Mid2) ~= nil then
            return 2
        elseif GetTower(enemyTeam, Tower.Mid3) ~= nil or GetBarracks(enemyTeam, Barracks.MidMelee) ~= nil or GetBarracks(enemyTeam, Barracks.MidRanged) ~= nil then
            return 3
        else
            return 4
        end
    elseif nLane == Lane.Bot then
        if GetTower(enemyTeam, Tower.Bot1) ~= nil then
            return 1
        elseif GetTower(enemyTeam, Tower.Bot2) ~= nil then
            return 2
        elseif GetTower(enemyTeam, Tower.Bot3) ~= nil or GetBarracks(enemyTeam, Barracks.BotMelee) ~= nil or GetBarracks(enemyTeam, Barracks.BotRanged) ~= nil then
            return 3
        else
            return 4
        end
    end
    return 1
end
function ____exports.ShouldWaitForImportantItemsSpells(vLocation)
    local gameState = updateGameStateCache()
    if gameState.isMidGame or gameState.isLateGame then
        if jmz.Utils.HasTeamMemberWithCriticalItemInCooldown(vLocation) then
            return true
        end
        if jmz.Utils.HasTeamMemberWithCriticalSpellInCooldown(vLocation) then
            return true
        end
    end
    return false
end
function ____exports.HasBackdoorProtect(target)
    return target:HasModifier("modifier_fountain_glyph") or target:HasModifier("modifier_backdoor_protection") or target:HasModifier("modifier_backdoor_protection_in_base") or target:HasModifier("modifier_backdoor_protection_active")
end
local Customize = require(GetScriptDirectory().."/Customize/general")
local ____Customize_1 = Customize
local ____Customize_Enable_0
if Customize.Enable then
    ____Customize_Enable_0 = Customize.ThinkLess
else
    ____Customize_Enable_0 = 1
end
____Customize_1.ThinkLess = ____Customize_Enable_0
pingTimeDelta = 5
StartToPushTime = 10 * 60
BOT_MODE_DESIRE_EXTRA_LOW = 0.02
hEnemyAncient = nil
PUSH_CACHE_TTL = 0.5
local BOT_CACHE_TTL = 0.2
gameStateCache = nil
locationStateCache = nil
unitStateCache = nil
local botStateCache = {}
--- Per-unit cache key so Arc Warden Tempest Double and Meepo clones never collide with main hero
local function getBotUnitKey(bot)
    local pid = bot:GetPlayerID()
    if bot:HasModifier("modifier_arc_warden_tempest_double") then
        return tostring(pid) .. "_td"
    end
    if jmz.IsMeepoClone(bot) then
        return (tostring(pid) .. "_") .. tostring(bot)
    end
    return tostring(pid)
end
--- Update bot state cache if needed
local function updateBotStateCache(bot, targetLoc)
    local now = DotaTime()
    local botId = bot:GetPlayerID()
    local unitKey = getBotUnitKey(bot)
    local cached = botStateCache[unitKey]
    if cached and now - cached.lastUpdate < BOT_CACHE_TTL then
        if targetLoc then
            cached.distanceToTargetLoc = GetUnitToLocationDistance(bot, targetLoc)
        end
        return cached
    end
    local location = bot:GetLocation()
    local attackRange = bot:GetAttackRange()
    local gameState = updateGameStateCache()
    botStateCache[unitKey] = {
        lastUpdate = now,
        botId = botId,
        attackRange = attackRange,
        location = location,
        hp = jmz.GetHP(bot),
        mp = jmz.GetMP(bot),
        nearbyTowers = bot:GetNearbyTowers(1200, true),
        nearbyLaneCreeps = bot:GetNearbyLaneCreeps(1200, false),
        nearbyCreeps = bot:GetNearbyLaneCreeps(1600, true),
        attackTarget = bot:GetAttackTarget(),
        distanceToAncient = gameState.enemyAncient and GetUnitToUnitDistance(bot, gameState.enemyAncient) or math.huge,
        distanceToTargetLoc = targetLoc and GetUnitToLocationDistance(bot, targetLoc) or 0
    }
    return botStateCache[unitKey]
end
--- === Objective selection stability (anti-thrash) ===
-- (kept from Lua; comments preserved)
local OBJECTIVE_STICKY_TIME = 1.2
local SWITCH_SCORE_MARGIN = 0.25
local OBJECTIVE_LEASH_RANGE = 2600
local SCORE_BARRACKS_MELEE = 0
local SCORE_BARRACKS_RANGED = 0.25
local SCORE_T3 = 0.5
local SCORE_T2 = 0.6
local SCORE_T1 = 0.65
local SCORE_T4 = 1.2
BASE_ANC_RADIUS = 2200
local ObjectiveState = {}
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
local function UnitIsValidObjective(u)
    return not not u and jmz.IsValidBuilding(u) and jmz.CanBeAttacked(u)
end
local function UnitIsBarracks(u)
    local n = u ~= nil and u:GetUnitName() or ""
    return __TS__StringIncludes(n, "rax")
end
local function UnitIsMeleeBarracks(u)
    return UnitIsBarracks(u) and not not u and __TS__StringIncludes(
        u:GetUnitName(),
        "melee"
    )
end
local function UnitIsRangedBarracks(u)
    return UnitIsBarracks(u) and not not u and __TS__StringIncludes(
        u:GetUnitName(),
        "ranged"
    )
end
local function UnitIsT1(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Top1
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Mid1
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Bot1
    )
end
local function UnitIsT2(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Top2
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Mid2
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Bot2
    )
end
local function UnitIsT3(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Top3
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Mid3
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Bot3
    )
end
local function UnitIsT4(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Base1
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Base2
    ) or GetUnitToUnitDistance(
        u,
        GetAncient(GetOpposingTeam())
    ) < 500
end
--- Return the primary standing objective building for the given `lane` & `laneTier`.
local function GetCurrentLaneObjectiveBuilding(lane, laneTier)
    local enemyTeam = GetOpposingTeam()
    if lane == Lane.Top then
        if laneTier == 1 then
            return GetTower(enemyTeam, Tower.Top1)
        end
        if laneTier == 2 then
            return GetTower(enemyTeam, Tower.Top2)
        end
        if laneTier == 3 then
            return GetTower(enemyTeam, Tower.Top3) or GetBarracks(enemyTeam, Barracks.TopMelee) or GetBarracks(enemyTeam, Barracks.TopRanged)
        end
    elseif lane == Lane.Mid then
        if laneTier == 1 then
            return GetTower(enemyTeam, Tower.Mid1)
        end
        if laneTier == 2 then
            return GetTower(enemyTeam, Tower.Mid2)
        end
        if laneTier == 3 then
            return GetTower(enemyTeam, Tower.Mid3) or GetBarracks(enemyTeam, Barracks.MidMelee) or GetBarracks(enemyTeam, Barracks.MidRanged)
        end
    elseif lane == Lane.Bot then
        if laneTier == 1 then
            return GetTower(enemyTeam, Tower.Bot1)
        end
        if laneTier == 2 then
            return GetTower(enemyTeam, Tower.Bot2)
        end
        if laneTier == 3 then
            return GetTower(enemyTeam, Tower.Bot3) or GetBarracks(enemyTeam, Barracks.BotMelee) or GetBarracks(enemyTeam, Barracks.BotRanged)
        end
    end
    return GetTower(enemyTeam, Tower.Base1) or GetTower(enemyTeam, Tower.Base2) or GetAncient(enemyTeam)
end
--- Strictly verify that building `u` belongs to the active `lane` & `laneTier`!
-- Prevents bots standing near Mid Rax from locking onto enemy T4s when switching to Bot T2
-- (fixes the Match 3 30m Warlock/Lion/Storm base-lingering bug!).
local function BuildingBelongsToLaneObjective(u, lane, laneTier, allowBaseCore)
    if not UnitIsValidObjective(u) then
        return false
    end
    local enemyTeam = GetOpposingTeam()
    if laneTier == 1 then
        local ____temp_3
        if lane == Lane.Top then
            ____temp_3 = GetTower(enemyTeam, Tower.Top1)
        else
            local ____temp_2
            if lane == Lane.Mid then
                ____temp_2 = GetTower(enemyTeam, Tower.Mid1)
            else
                ____temp_2 = GetTower(enemyTeam, Tower.Bot1)
            end
            ____temp_3 = ____temp_2
        end
        local t1 = ____temp_3
        return u == t1
    end
    if laneTier == 2 then
        local ____temp_5
        if lane == Lane.Top then
            ____temp_5 = GetTower(enemyTeam, Tower.Top2)
        else
            local ____temp_4
            if lane == Lane.Mid then
                ____temp_4 = GetTower(enemyTeam, Tower.Mid2)
            else
                ____temp_4 = GetTower(enemyTeam, Tower.Bot2)
            end
            ____temp_5 = ____temp_4
        end
        local t2 = ____temp_5
        return u == t2
    end
    if laneTier == 3 then
        local ____temp_7
        if lane == Lane.Top then
            ____temp_7 = GetTower(enemyTeam, Tower.Top3)
        else
            local ____temp_6
            if lane == Lane.Mid then
                ____temp_6 = GetTower(enemyTeam, Tower.Mid3)
            else
                ____temp_6 = GetTower(enemyTeam, Tower.Bot3)
            end
            ____temp_7 = ____temp_6
        end
        local t3 = ____temp_7
        local ____temp_9
        if lane == Lane.Top then
            ____temp_9 = GetBarracks(enemyTeam, Barracks.TopMelee)
        else
            local ____temp_8
            if lane == Lane.Mid then
                ____temp_8 = GetBarracks(enemyTeam, Barracks.MidMelee)
            else
                ____temp_8 = GetBarracks(enemyTeam, Barracks.BotMelee)
            end
            ____temp_9 = ____temp_8
        end
        local rm = ____temp_9
        local ____temp_11
        if lane == Lane.Top then
            ____temp_11 = GetBarracks(enemyTeam, Barracks.TopRanged)
        else
            local ____temp_10
            if lane == Lane.Mid then
                ____temp_10 = GetBarracks(enemyTeam, Barracks.MidRanged)
            else
                ____temp_10 = GetBarracks(enemyTeam, Barracks.BotRanged)
            end
            ____temp_11 = ____temp_10
        end
        local rr = ____temp_11
        if u == t3 or u == rm or u == rr then
            return true
        end
        if not allowBaseCore then
            return false
        end
    end
    if allowBaseCore then
        return u == GetTower(enemyTeam, Tower.Base1) or u == GetTower(enemyTeam, Tower.Base2) or u == GetAncient(enemyTeam)
    end
    return false
end
--- Compute a score for an objective; lower is better.
-- Base priority + mild distance terms; prefer closer to the bot and to approach targetLoc.
local function ObjectiveScore(bot, u, targetLoc)
    if not UnitIsValidObjective(u) then
        return math.huge
    end
    if ____exports.HasBackdoorProtect(u) then
        return math.huge
    end
    local base = 2
    if UnitIsMeleeBarracks(u) then
        base = SCORE_BARRACKS_MELEE
    elseif UnitIsRangedBarracks(u) then
        base = SCORE_BARRACKS_RANGED
    elseif UnitIsT3(u) then
        base = SCORE_T3
    elseif UnitIsT2(u) then
        base = SCORE_T2
    elseif UnitIsT1(u) then
        base = SCORE_T1
    elseif UnitIsT4(u) then
        base = SCORE_T4
    end
    local dBot = GetUnitToUnitDistance(bot, u)
    if dBot > OBJECTIVE_LEASH_RANGE then
        return math.huge
    end
    local d1 = dBot / 2000
    local d2 = targetLoc and GetUnitToLocationDistance(u, targetLoc) / 2500 or 0
    return base + 0.35 * d1 + 0.2 * d2
end
--- Decide whether to keep current target or switch to a better one (strictly scoped to `lane` & `laneTier`!)
local function SelectOrStickHGTarget(bot, lane, targetLoc)
    local unitKey = getBotUnitKey(bot)
    ObjectiveState[unitKey] = ObjectiveState[unitKey] or ({})
    ObjectiveState[unitKey][lane] = ObjectiveState[unitKey][lane] or ({})
    local state = ObjectiveState[unitKey][lane]
    local now = GameTime()
    local laneTier = ____exports.GetLaneBuildingTier(lane)
    local gameState = getGlobalGameState()
    local allRazed = Strategy.AreAllLanesRazed()
    local allowBaseCore = allRazed or gameState.aliveEnemyCount == 0 and (Strategy.IsLaneRazed(Lane.Top) or Strategy.IsLaneRazed(Lane.Mid) or Strategy.IsLaneRazed(Lane.Bot))
    local current = state.target or nil
    if current and not BuildingBelongsToLaneObjective(current, lane, laneTier, allowBaseCore) then
        current = nil
        state.target = nil
        state.lockUntil = nil
    end
    if current and UnitIsValidObjective(current) and not ____exports.HasBackdoorProtect(current) and now < (state.lockUntil or 0) then
        return current
    end
    local currentScore = current and ObjectiveScore(bot, current, targetLoc) or math.huge
    local unitState = updateUnitStateCache()
    local best = nil
    local bestScore = math.huge
    for ____, b in ipairs(unitState.enemyBuildings) do
        do
            local __continue120
            repeat
                if not BuildingBelongsToLaneObjective(b, lane, laneTier, allowBaseCore) then
                    __continue120 = true
                    break
                end
                local sc = ObjectiveScore(bot, b, targetLoc)
                if sc < bestScore then
                    best = b
                    bestScore = sc
                end
                __continue120 = true
            until true
            if not __continue120 then
                break
            end
        end
    end
    if current and UnitIsValidObjective(current) then
        if best and bestScore + SWITCH_SCORE_MARGIN < currentScore then
            state.target = best
            state.lockUntil = now + OBJECTIVE_STICKY_TIME
            return best
        else
            state.lockUntil = now + 0.6
            return current
        end
    end
    if best then
        state.target = best
        state.lockUntil = now + OBJECTIVE_STICKY_TIME
        return best
    end
    state.target = nil
    state.lockUntil = nil
    return nil
end
local nextMovementTimeByBot = {}
local function getSafeHeightLevel(loc)
    if type(GetHeightLevel) == "function" then
        local h = GetHeightLevel(loc)
        if type(h) == "number" then
            return h
        end
    end
    return nil
end
--- Step `dist` units back toward our Ancient STRICTLY along the lane road spline
-- (`GetAmountAlongLane` + `GetLocationAlongLane`), climbing out of low-ground river/stream
-- dips (e.g. Dire Top T2 river hollow around (-1750, 5600)) onto adjacent level/high road!
local function stepBackAlongLane(lane, anchorLoc, dist, ourAncLoc, minDistFromUnit, allowForwardClimb, avoidLowGround)
    local info = GetAmountAlongLane(lane, anchorLoc)
    if info and info.amount ~= nil then
        local laneTotalLen = lane == Lane.Mid and 14000 or 18500
        local amt = math.max(0.08, info.amount - dist / laneTotalLen)
        local stepAmt = dist <= 450 and 0.008 or 0.018
        local baseCand = nil
        local baseAmt = amt
        local bestPassable = nil
        do
            local i = 0
            while i < 8 do
                local cand = GetLocationAlongLane(lane, amt)
                if IsLocationPassable(cand) then
                    bestPassable = cand
                    local dAnchor = jmz.GetDistance(cand, anchorLoc)
                    local dUnitOk = not minDistFromUnit or GetUnitToLocationDistance(minDistFromUnit, cand) >= dist - 80
                    if dAnchor >= dist - 80 and dUnitOk then
                        baseCand = cand
                        baseAmt = amt
                        break
                    end
                end
                amt = math.max(0.08, amt - stepAmt)
                if amt <= 0.08 then
                    break
                end
                i = i + 1
            end
        end
        local chosen = baseCand ~= nil and baseCand or bestPassable
        if chosen ~= nil then
            if avoidLowGround then
                local baseH = getSafeHeightLevel(chosen)
                if baseH ~= nil then
                    local safeUnitDist = minDistFromUnit and math.max(920, dist - 140) or 0
                    local function isSafeHigher(alt)
                        if not IsLocationPassable(alt) then
                            return false
                        end
                        local altH = getSafeHeightLevel(alt)
                        if altH == nil or altH <= baseH then
                            return false
                        end
                        if minDistFromUnit and GetUnitToLocationDistance(minDistFromUnit, alt) < safeUnitDist then
                            return false
                        end
                        return true
                    end
                    local orderedOffsets = {}
                    if allowForwardClimb then
                        __TS__ArrayPush(orderedOffsets, 0.018, 0.032, 0.046)
                    end
                    __TS__ArrayPush(
                        orderedOffsets,
                        -0.02,
                        -0.035,
                        -0.052,
                        -0.07
                    )
                    for ____, delta in ipairs(orderedOffsets) do
                        local probeAmt = Clamp(baseAmt + delta, 0.08, 0.94)
                        local alt = GetLocationAlongLane(lane, probeAmt)
                        if isSafeHigher(alt) then
                            return alt
                        end
                    end
                    if baseH <= 2 then
                        local lateralProbes = {}
                        if lane == Lane.Top then
                            if allowForwardClimb then
                                lateralProbes[#lateralProbes + 1] = Vector(chosen.x + 560, chosen.y + 320, chosen.z)
                            end
                            __TS__ArrayPush(
                                lateralProbes,
                                Vector(chosen.x - 540, chosen.y + 280, chosen.z),
                                Vector(chosen.x, chosen.y + 320, chosen.z)
                            )
                        elseif lane == Lane.Bot then
                            if allowForwardClimb then
                                lateralProbes[#lateralProbes + 1] = Vector(chosen.x + 320, chosen.y + 540, chosen.z)
                            end
                            lateralProbes[#lateralProbes + 1] = Vector(chosen.x - 300, chosen.y - 520, chosen.z)
                        end
                        for ____, alt in ipairs(lateralProbes) do
                            local altLane = GetAmountAlongLane(lane, alt)
                            if altLane and altLane.distance <= 320 and isSafeHigher(alt) then
                                return alt
                            end
                        end
                    end
                end
            end
            return chosen
        end
    end
    local fallback = jmz.VectorTowards(anchorLoc, ourAncLoc, dist)
    return IsLocationPassable(fallback) and fallback or anchorLoc
end
function ____exports.PushThink(bot, lane)
    local now = DotaTime()
    local unitKey = getBotUnitKey(bot)
    if jmz.CanNotUseAction(bot) then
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
    local PUSH_FOCUS_RANGE = 600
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
    local laneTier = ____exports.GetLaneBuildingTier(lane)
    local allRazed = Strategy.AreAllLanesRazed()
    hEnemyAncient = gameState.enemyAncient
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
        local curT = bot:GetTarget()
        if curT ~= nil and not curT:IsNull() and curT:IsHero() and curT:GetTeam() ~= bot:GetTeam() then
            bot:SetTarget(nil)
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
        local inT4Radius = enemyT4A ~= nil and GetUnitToUnitDistance(bot, enemyT4A) <= 840 or enemyT4B ~= nil and GetUnitToUnitDistance(bot, enemyT4B) <= 840
        local curObjDistToAnc = currentObj ~= nil and GetUnitToUnitDistance(currentObj, hEnemyAncient) or math.huge
        local pastCurrentObj = currentObj == nil or botState.distanceToAncient < curObjDistToAnc - 160
        local tooCloseT4 = t4TargetingBot or inT4Radius and pastCurrentObj or botState.distanceToAncient < 1000
        if tooCloseT4 then
            clearPushFocusHero()
            local candBack = currentObj and jmz.VectorTowards(
                currentObj:GetLocation(),
                ourAncLoc,
                380
            ) or jmz.VectorTowards(botLocation, ourAncLoc, 700)
            local candSafeFromT4 = (enemyT4A == nil or jmz.GetDistance(
                candBack,
                enemyT4A:GetLocation()
            ) > 900) and (enemyT4B == nil or jmz.GetDistance(
                candBack,
                enemyT4B:GetLocation()
            ) > 900)
            local safeBack = candSafeFromT4 and candBack or jmz.VectorTowards(botLocation, ourAncLoc, 700)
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
                local __continue219
                repeat
                    if not jmz.IsValid(c) or not c:IsAlive() then
                        __continue219 = true
                        break
                    end
                    if GetUnitToLocationDistance(c, activeFrontier) <= 2000 then
                        local d = GetUnitToUnitDistance(c, hEnemyAncient)
                        if laneTier <= 3 and currentObj ~= nil and d < objDistToEnemyAnc - 220 then
                            __continue219 = true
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
                    __continue219 = true
                until true
                if not __continue219 then
                    break
                end
            end
        end
    end
    local hasValidCreepWave = frontAllyCreepCount >= MIN_VALID_WAVE_CREEPS
    local ourFrontDistToObj = jmz.GetDistance(ourLaneFront, objLoc)
    local enemiesNearOurWave = #getCachedEnemiesNearLoc(ourLaneFront, 1800)
    local distBotToObj = GetUnitToLocationDistance(bot, objLoc)
    local crossLaneHGBackdoorOff = laneTier == 3 and currentObj ~= nil and not ____exports.HasBackdoorProtect(currentObj) and distBotToObj <= 2400 and #alliesHere >= 2
    local mustEscortAlliedWave = not crossLaneHGBackdoorOff and laneTier <= 3 and frontAllyCreepCount == 0 and ourFrontDistToObj > 2800 and (enemiesNearOurWave >= 1 or distBotToObj > 2500)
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
    local isGroupedPush = #alliesHere >= 2
    if #enemiesWithin600 > 0 and (localFight.ratio >= 0.72 or hasTeamAdvantage or #alliesHere >= #enemiesWithin600) then
        local enemyT4A = GetTower(gameState.enemyTeam, Tower.Base1)
        local enemyT4B = GetTower(gameState.enemyTeam, Tower.Base2)
        local focusEnemy = nil
        local bestScore = -1
        for ____, e in ipairs(enemiesWithin600) do
            do
                local __continue232
                repeat
                    if not jmz.IsValidHero(e) or jmz.IsSuspiciousIllusion(e) or not jmz.CanBeAttacked(e) then
                        __continue232 = true
                        break
                    end
                    if e:HasModifier("modifier_abaddon_borrowed_time") or e:HasModifier("modifier_item_aeon_disk_buff") or e:HasModifier("modifier_skeleton_king_reincarnation_scepter_active") then
                        __continue232 = true
                        break
                    end
                    if not allowBaseDive and laneTier <= 3 and (enemyT4A ~= nil and GetUnitToUnitDistance(e, enemyT4A) <= 860 or enemyT4B ~= nil and GetUnitToUnitDistance(e, enemyT4B) <= 860) then
                        __continue232 = true
                        break
                    end
                    local sc = (1.35 - jmz.GetHP(e)) * (jmz.IsCore(e) and 1.3 or 1) + (600 - GetUnitToUnitDistance(bot, e)) / 1200
                    if sc > bestScore then
                        bestScore = sc
                        focusEnemy = e
                    end
                    __continue232 = true
                until true
                if not __continue232 then
                    break
                end
            end
        end
        if focusEnemy ~= nil then
            bot:SetTarget(focusEnemy)
            bot:Action_AttackUnit(focusEnemy, false)
            return
        end
    end
    clearPushFocusHero()
    if laneTier >= 3 then
        local staging = Strategy.GetHighGroundStagingStatus(lane, activeFrontier)
        if not staging.ready then
            if not hasValidCreepWave and #enemiesHere == 0 and GetUnitToLocationDistance(bot, safeHoldLoc) <= 1050 then
                local fastNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 950, 6.5)
                if fastNeutral ~= nil then
                    bot:Action_AttackUnit(fastNeutral, true)
                    return
                end
                local peekLoc = Strategy.FindQuickPushGapCampToPeek(bot, safeHoldLoc, 850)
                if peekLoc ~= nil then
                    bot:Action_MoveToLocation(peekLoc)
                    return
                end
            end
            local stageLoc = hasValidCreepWave and formationLoc or (mustEscortAlliedWave and formationLoc or safeHoldLoc)
            if GetUnitToLocationDistance(bot, stageLoc) > 360 then
                bot:Action_MoveToLocation(stageLoc)
            elseif curActionType ~= BotActionType.Attack then
                local nextMoveAt = nextMovementTimeByBot[unitKey] or 0
                if now >= nextMoveAt then
                    bot:Action_AttackMove(jmz.GetRandomLocationWithinDist(stageLoc, 0, 220))
                    nextMovementTimeByBot[unitKey] = now + RandomFloat(1.4, 2.4)
                end
            end
            return
        end
    end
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
    local ____temp_13 = hgTarget ~= nil and not ____exports.HasBackdoorProtect(hgTarget)
    if ____temp_13 then
        local ____targetIsTower_12
        if targetIsTower then
            ____targetIsTower_12 = Strategy.HasAlliedMeleeCreepTankingTower(bot, hgTarget)
        else
            ____targetIsTower_12 = #nAllyCreeps >= 1 or #nEnemyTowers == 0
        end
        ____temp_13 = ____targetIsTower_12
    end
    local hasMeleeTankForTarget = ____temp_13
    local safeBuildingHit = hasMeleeTankForTarget and not anyTowerTargetingBot or canTankCurrentTower
    local finishingLowBuilding = hgTarget ~= nil and safeBuildingHit and hgTarget:CanBeSeen() and hgTarget:GetMaxHealth() > 0 and hgTarget:GetHealth() / hgTarget:GetMaxHealth() < 0.16
    local canHitUndefendedBuilding = hgTarget ~= nil and not targetIsTower and not ____exports.HasBackdoorProtect(hgTarget) and #nEnemyTowers == 0
    local engageTankingRange = laneTier <= 2 and 1500 or botAttackRange + 550
    local canContinueBuildingAttack = hasValidCreepWave or canTankCurrentTower or finishingLowBuilding or canHitUndefendedBuilding or safeBuildingHit and hgTarget ~= nil and jmz.IsInRange(bot, hgTarget, engageTankingRange)
    if hEnemyAncient ~= nil and (laneTier >= 3 or #nEnemyTowers > 0) then
        local nearEnemyTowerOrHG = #nEnemyTowers > 0 or botState.distanceToAncient < 4600
        local insideTowerDangerZone = currentObjIsTower and currentObj ~= nil and GetUnitToUnitDistance(bot, currentObj) < safeHoldDist - 120 or __TS__ArraySome(
            nEnemyTowers,
            function(____, tw) return jmz.IsValidBuilding(tw) and GetUnitToUnitDistance(bot, tw) < 860 end
        )
        if not canContinueBuildingAttack and nearEnemyTowerOrHG and insideTowerDangerZone then
            bot:Action_MoveToLocation(safeHoldLoc)
            return
        end
        if not safeBuildingHit and not canHitUndefendedBuilding and nearEnemyTowerOrHG and insideTowerDangerZone and botState.distanceToAncient < frontCreepDistToEnemyAnc + 60 then
            bot:Action_MoveToLocation(hasValidCreepWave and formationLoc or safeHoldLoc)
            return
        end
    end
    for ____, tw in ipairs(nEnemyTowers) do
        do
            local __continue252
            repeat
                if not jmz.IsValidBuilding(tw) then
                    __continue252 = true
                    break
                end
                local isDivingOtherTower = not allowBaseDive and currentObj ~= nil and tw ~= currentObj and GetUnitToUnitDistance(bot, tw) <= 860 and (UnitIsT4(tw) or UnitIsT3(tw))
                if not isDivingOtherTower and Strategy.CanTankTowerDamage(bot, tw) then
                    __continue252 = true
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
                __continue252 = true
            until true
            if not __continue252 then
                break
            end
        end
    end
    local t4StillUp = GetTower(gameState.enemyTeam, Tower.Base1) ~= nil or GetTower(gameState.enemyTeam, Tower.Base2) ~= nil
    local alliesNearAncient = hEnemyAncient and jmz.GetAlliesNearLoc(
        hEnemyAncient:GetLocation(),
        1600
    )
    if hEnemyAncient and not t4StillUp and allowBaseDive and botState.distanceToAncient < 1000 and jmz.CanBeAttacked(hEnemyAncient) and not ____exports.HasBackdoorProtect(hEnemyAncient) and (#____exports.GetAllyHeroesAttackingUnit(hEnemyAncient) >= 3 or #____exports.GetAllyCreepsAttackingUnit(hEnemyAncient) >= 4 or hEnemyAncient:GetHealthRegen() < 20 or (alliesNearAncient and #alliesNearAncient or 0) >= 4) then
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
        function() return ____exports.GetSpecialUnitsNearby(bot, nCreeps, nRange) end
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
            local __continue274
            repeat
                if not isSafePushCreep(creep) then
                    __continue274 = true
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
                __continue274 = true
            until true
            if not __continue274 then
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
    if distToTargetLoc > 1800 and not (isGroupedPush and distToTargetLoc <= 2800) and #enemiesHere == 0 and not allRazed and jmz.GetHP(bot) >= 0.6 then
        local routeNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 540, 4.5)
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
function ____exports.TryClearingOtherLaneHighGround(_bot, vLocation)
    local gameState = updateGameStateCache()
    local unitState = updateUnitStateCache()
    local unitList = unitState.enemyBuildings
    local function IsValid(building)
        return jmz.IsValidBuilding(building) and jmz.CanBeAttacked(building) and not ____exports.HasBackdoorProtect(building)
    end
    local hBarrackTarget = nil
    local best = math.huge
    for ____, barrack in ipairs(unitList) do
        if IsValid(barrack) and (barrack == GetBarracks(gameState.enemyTeam, Barracks.TopMelee) or barrack == GetBarracks(gameState.enemyTeam, Barracks.TopRanged) or barrack == GetBarracks(gameState.enemyTeam, Barracks.MidMelee) or barrack == GetBarracks(gameState.enemyTeam, Barracks.MidRanged) or barrack == GetBarracks(gameState.enemyTeam, Barracks.BotMelee) or barrack == GetBarracks(gameState.enemyTeam, Barracks.BotRanged)) then
            local d = GetUnitToLocationDistance(barrack, vLocation)
            if d < best then
                hBarrackTarget = barrack
                best = d
            end
        end
    end
    if hBarrackTarget then
        return hBarrackTarget
    end
    local hTowerTarget = nil
    best = math.huge
    for ____, tower in ipairs(unitList) do
        if IsValid(tower) and (tower == GetTower(gameState.enemyTeam, Tower.Top3) or tower == GetTower(gameState.enemyTeam, Tower.Mid3) or tower == GetTower(gameState.enemyTeam, Tower.Bot3)) then
            local d = GetUnitToLocationDistance(tower, vLocation)
            if d < best then
                hTowerTarget = tower
                best = d
            end
        end
    end
    if hTowerTarget then
        return hTowerTarget
    end
    return nil
end
function ____exports.CanBeAttacked(building)
    return not not building and building:CanBeSeen() and not building:IsInvulnerable()
end
--- Estimate if staying in a tower's zone is too dangerous over fDuration seconds
function ____exports.IsInDangerWithinTower(hUnit, fThreshold, fDuration)
    local unitState = updateUnitStateCache()
    local totalDamage = 0
    for ____, enemy in ipairs(unitState.enemyHeroes) do
        if jmz.IsValid(enemy) and jmz.IsInRange(hUnit, enemy, 1600) and (enemy:GetAttackTarget() == hUnit or jmz.IsChasingTarget(enemy, hUnit)) then
            totalDamage = totalDamage + hUnit:GetActualIncomingDamage(
                enemy:GetAttackDamage() * enemy:GetAttackSpeed() * fDuration,
                DamageType.Physical
            )
        end
    end
    return totalDamage / hUnit:GetHealth() * 1.2 > fThreshold
end
function ____exports.IsHealthyInsideFountain(hUnit)
    return hUnit:HasModifier("modifier_fountain_aura_buff") and jmz.GetHP(hUnit) > 0.9 and jmz.GetMP(hUnit) > 0.85
end
--- Returns true if the *nearest* intended target around the enemy lane-front
-- is currently backdoored/glyphed.
function ____exports.IsAnyTargetBackdooredAt(_bot, lane)
    local locationState = updateLocationStateCache()
    local unitState = updateUnitStateCache()
    local lf = locationState.laneFronts[lane]
    local nearest = nil
    local best = math.huge
    for ____, b in ipairs(unitState.enemyBuildings) do
        if jmz.IsValidBuilding(b) then
            local d = GetUnitToLocationDistance(b, lf)
            if d < best then
                nearest = b
                best = d
            end
        end
    end
    return not not (nearest and ____exports.HasBackdoorProtect(nearest))
end
--- Picks best high-ground objective with strict priority:
--   1) Barracks: melee > ranged (closest of each class)
--   2) Tier-3 towers (closest)
--   3) Fillers/others (closest)
-- Radius is the max distance from the bot; tie-breaker favors closer to targetLoc.
function ____exports.FindBestHGTarget(bot, radius, targetLoc)
    local gameState = updateGameStateCache()
    local unitState = updateUnitStateCache()
    local function isBarracks(u)
        return __TS__StringIncludes(
            u:GetUnitName(),
            "rax"
        )
    end
    local function isMeleeBarracks(u)
        return __TS__StringIncludes(
            u:GetUnitName(),
            "melee"
        )
    end
    local function isRangedBarracks(u)
        return __TS__StringIncludes(
            u:GetUnitName(),
            "ranged"
        )
    end
    local function isT3Tower(u)
        return u == GetTower(gameState.enemyTeam, Tower.Top3) or u == GetTower(gameState.enemyTeam, Tower.Mid3) or u == GetTower(gameState.enemyTeam, Tower.Bot3)
    end
    local function isT4Tower(u)
        return u == GetTower(gameState.enemyTeam, Tower.Base1) or u == GetTower(gameState.enemyTeam, Tower.Base2)
    end
    local bestMelee = nil
    local bestMeleeD = math.huge
    local bestRanged = nil
    local bestRangedD = math.huge
    local bestT3 = nil
    local bestT3D = math.huge
    local bestT4 = nil
    local bestT4D = math.huge
    local bestOther = nil
    local bestOtherD = math.huge
    for ____, b in ipairs(unitState.enemyBuildings) do
        if jmz.IsValidBuilding(b) and jmz.CanBeAttacked(b) and not ____exports.HasBackdoorProtect(b) then
            local dBot = GetUnitToUnitDistance(bot, b)
            if dBot <= radius then
                local dLoc = targetLoc and GetUnitToLocationDistance(b, targetLoc) or 0
                if isBarracks(b) then
                    if isMeleeBarracks(b) then
                        if dBot < bestMeleeD or dBot == bestMeleeD and dLoc < (bestMelee and GetUnitToLocationDistance(bestMelee, targetLoc) or dLoc) then
                            bestMelee = b
                            bestMeleeD = dBot
                        end
                    elseif isRangedBarracks(b) then
                        if dBot < bestRangedD or dBot == bestRangedD and dLoc < (bestRanged and GetUnitToLocationDistance(bestRanged, targetLoc) or dLoc) then
                            bestRanged = b
                            bestRangedD = dBot
                        end
                    end
                elseif isT3Tower(b) then
                    if dBot < bestT3D or dBot == bestT3D and dLoc < (bestT3 and GetUnitToLocationDistance(bestT3, targetLoc) or dLoc) then
                        bestT3 = b
                        bestT3D = dBot
                    end
                elseif isT4Tower(b) then
                    if dBot < bestT4D or dBot == bestT4D and dLoc < (bestT4 and GetUnitToLocationDistance(bestT4, targetLoc) or dLoc) then
                        bestT4 = b
                        bestT4D = dBot
                    end
                else
                    if dBot < bestOtherD or dBot == bestOtherD and dLoc < (bestOther and GetUnitToLocationDistance(bestOther, targetLoc) or dLoc) then
                        bestOther = b
                        bestOtherD = dBot
                    end
                end
            end
        end
    end
    return bestMelee or bestRanged or bestT3 or bestT4 or bestOther
end
return ____exports
