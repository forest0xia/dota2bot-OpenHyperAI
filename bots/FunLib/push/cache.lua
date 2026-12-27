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
-- End of Lua Library inline imports
local ____exports = {}
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Lane = ____dota.Lane
local UnitType = ____dota.UnitType
--- Tunables / thresholds
-- (kept from Lua; comments preserved)
____exports.pingTimeDelta = 5
____exports.StartToPushTime = 10 * 60
____exports.BOT_MODE_DESIRE_EXTRA_LOW = 0.02
--- Module-scoped state (cache-ish). Keep small and intentional.
local hEnemyAncient = nil
function ____exports.getEnemyAncient()
    return hEnemyAncient
end
function ____exports.setEnemyAncient(ancient)
    hEnemyAncient = ancient
end
local PUSH_CACHE_TTL = 0.5
local BOT_CACHE_TTL = 0.2
local gameStateCache = nil
local locationStateCache = nil
local unitStateCache = nil
local botStateCache = {}
--- Per-unit cache key so Arc Warden Tempest Double and Meepo clones never collide with main hero
function ____exports.getBotUnitKey(bot)
    local pid = bot:GetPlayerID()
    if bot:HasModifier("modifier_arc_warden_tempest_double") then
        return tostring(pid) .. "_td"
    end
    if jmz.IsMeepoClone(bot) then
        return (tostring(pid) .. "_") .. tostring(bot)
    end
    return tostring(pid)
end
--- Update game state cache if needed
function ____exports.updateGameStateCache()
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
--- Update location state cache if needed
function ____exports.updateLocationStateCache()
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
--- Update unit state cache if needed
function ____exports.updateUnitStateCache()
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
--- Update bot state cache if needed
function ____exports.updateBotStateCache(bot, targetLoc)
    local now = DotaTime()
    local botId = bot:GetPlayerID()
    local unitKey = ____exports.getBotUnitKey(bot)
    local cached = botStateCache[unitKey]
    if cached and now - cached.lastUpdate < BOT_CACHE_TTL then
        if targetLoc then
            cached.distanceToTargetLoc = GetUnitToLocationDistance(bot, targetLoc)
        end
        return cached
    end
    local location = bot:GetLocation()
    local attackRange = bot:GetAttackRange()
    local gameState = ____exports.updateGameStateCache()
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
function ____exports.setPushReason(bot, lane, reason)
    local b = bot
    b._pushReason = reason
    if not b._pushReasons then
        b._pushReasons = {}
    end
    b._pushReasons[lane] = reason
end
return ____exports
