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
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Lane = ____dota.Lane
local UnitType = ____dota.UnitType
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local currentCache = {}
local previousCache = {}
local GLOBAL_CACHE_TTL = 0.5
local SPATIAL_CACHE_CELL_SIZE = 256
local globalGameStateCache = nil
local globalUnitStateCache = nil
local globalLocationStateCache = nil
--- Get or update global game state cache
function ____exports.getGlobalGameState()
    local now = DotaTime()
    if globalGameStateCache and now - globalGameStateCache.lastUpdate < GLOBAL_CACHE_TTL then
        return globalGameStateCache
    end
    local team = GetTeam()
    local enemyTeam = GetOpposingTeam()
    local currentTime = DotaTime()
    local gameMode = GetGameMode()
    local adjustedTime = gameMode == 23 and currentTime * 2 or currentTime
    local teamNetworth, enemyNetworth = jmz.GetInventoryNetworth()
    globalGameStateCache = {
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
        teamNetworth = teamNetworth,
        enemyNetworth = enemyNetworth,
        averageLevel = jmz.GetAverageLevel(false),
        hasAegis = jmz.DoesTeamHaveAegis(),
        isEarlyGame = jmz.IsEarlyGame(),
        isMidGame = jmz.IsMidGame(),
        isLateGame = jmz.IsLateGame(),
        isLaningPhase = jmz.IsInLaningPhase()
    }
    return globalGameStateCache
end
--- Get or update global unit state cache
function ____exports.getGlobalUnitState()
    local now = DotaTime()
    if globalUnitStateCache and now - globalUnitStateCache.lastUpdate < GLOBAL_CACHE_TTL then
        return globalUnitStateCache
    end
    globalUnitStateCache = {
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
    return globalUnitStateCache
end
--- Get or update global location state cache
function ____exports.getGlobalLocationState()
    local now = DotaTime()
    if globalLocationStateCache and now - globalLocationStateCache.lastUpdate < GLOBAL_CACHE_TTL then
        return globalLocationStateCache
    end
    local team = GetTeam()
    globalLocationStateCache = {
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
    return globalLocationStateCache
end
local function getValidCacheEntry(key, ttl, now)
    local current = currentCache[key]
    if current ~= nil then
        if now - current.lastUpdate < ttl then
            return current
        end
        return nil
    end
    local previous = previousCache[key]
    if previous ~= nil and now - previous.lastUpdate < ttl then
        currentCache[key] = previous
        return previous
    end
    return nil
end
--- Generic cache function for arbitrary data
function ____exports.getCachedData(key, ttl, fetchFn)
    local now = DotaTime()
    local cached = getValidCacheEntry(key, ttl, now)
    if cached then
        return cached.data
    end
    local data = fetchFn()
    currentCache[key] = {lastUpdate = now, data = data}
    return data
end
--- Rotate cache epochs in O(1) time to prevent memory leaks without per-key deletion sweeps
function ____exports.cleanupGlobalCache()
    previousCache = currentCache
    currentCache = {}
end
--- Clear all caches (useful for testing or when game state changes significantly)
function ____exports.clearAllCaches()
    currentCache = {}
    previousCache = {}
    globalGameStateCache = nil
    globalUnitStateCache = nil
    globalLocationStateCache = nil
end
--- Get cached allies near location
function ____exports.getCachedAlliesNearLoc(location, radius)
    local now = DotaTime()
    local cellX = math.floor(location.x / SPATIAL_CACHE_CELL_SIZE)
    local cellY = math.floor(location.y / SPATIAL_CACHE_CELL_SIZE)
    local key = (((("allies_" .. tostring(cellX)) .. "_") .. tostring(cellY)) .. "_") .. tostring(radius)
    local cached = getValidCacheEntry(key, GLOBAL_CACHE_TTL, now)
    if cached then
        return cached.data
    end
    local data = jmz.GetAlliesNearLoc(location, radius)
    currentCache[key] = {lastUpdate = now, data = data}
    return data
end
--- Get cached enemies near location
function ____exports.getCachedEnemiesNearLoc(location, radius)
    local now = DotaTime()
    local cellX = math.floor(location.x / SPATIAL_CACHE_CELL_SIZE)
    local cellY = math.floor(location.y / SPATIAL_CACHE_CELL_SIZE)
    local key = (((("enemies_" .. tostring(cellX)) .. "_") .. tostring(cellY)) .. "_") .. tostring(radius)
    local cached = getValidCacheEntry(key, GLOBAL_CACHE_TTL, now)
    if cached then
        return cached.data
    end
    local data = jmz.GetEnemiesNearLoc(location, radius)
    currentCache[key] = {lastUpdate = now, data = data}
    return data
end
local lastCleanupTime = 0
function ____exports.autoCleanupCache()
    local now = DotaTime()
    if now - lastCleanupTime > 30 then
        ____exports.cleanupGlobalCache()
        lastCleanupTime = now
    end
end
return ____exports
