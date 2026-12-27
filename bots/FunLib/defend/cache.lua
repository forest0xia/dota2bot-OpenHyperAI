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
local Barracks = ____dota.Barracks
local Lane = ____dota.Lane
local Tower = ____dota.Tower
local UnitType = ____dota.UnitType
____exports.PING_DELTA = 5
____exports.SEARCH_RANGE_DEFAULT = 1600
____exports.MAX_DESIRE_CAP = 0.98
____exports.BASE_THREAT_RADIUS = 1550
____exports.BASE_LEASH_OUTBOUND = 1500
____exports.BASE_THREAT_HOLD = 6
____exports.CACHE_ENEMY_AROUND_LOC_HZ = 0.35
____exports.CACHE_LASTSEEN_WINDOW = 5
____exports.DEFEND_CACHE_TTL = 0.5
____exports.nTeam = GetTeam()
function ____exports.getDefendState(bot)
    if not bot._defend then
        bot._defend = {
            defendLoc = GetLaneFrontLocation(____exports.nTeam, Lane.Mid, 0),
            weAreStronger = false,
            nInRangeAlly = {},
            nInRangeEnemy = {},
            distanceToLane = {[Lane.Top] = 0, [Lane.Mid] = 0, [Lane.Bot] = 0}
        }
    end
    return bot._defend
end
local baseThreatUntil = -1
function ____exports.IsBaseThreatActive()
    return DotaTime() < (baseThreatUntil or -1)
end
function ____exports.setBaseThreatUntil(____until)
    baseThreatUntil = ____until
end
function ____exports.IsValidBuildingTarget(unit)
    return unit ~= nil and unit:IsAlive() and unit:IsBuilding()
end
function ____exports.GetHighGroundEdgeWaitPoint(team, lane)
    local ____temp_1
    if lane == Lane.Top then
        ____temp_1 = GetTower(team, Tower.Top3)
    else
        local ____temp_0
        if lane == Lane.Mid then
            ____temp_0 = GetTower(team, Tower.Mid3)
        else
            ____temp_0 = GetTower(team, Tower.Bot3)
        end
        ____temp_1 = ____temp_0
    end
    local t3 = ____temp_1
    local ____temp_3
    if lane == Lane.Top then
        ____temp_3 = GetBarracks(team, Barracks.TopMelee)
    else
        local ____temp_2
        if lane == Lane.Mid then
            ____temp_2 = GetBarracks(team, Barracks.MidMelee)
        else
            ____temp_2 = GetBarracks(team, Barracks.BotMelee)
        end
        ____temp_3 = ____temp_2
    end
    local raxM = ____temp_3
    local ____temp_5
    if lane == Lane.Top then
        ____temp_5 = GetBarracks(team, Barracks.TopRanged)
    else
        local ____temp_4
        if lane == Lane.Mid then
            ____temp_4 = GetBarracks(team, Barracks.MidRanged)
        else
            ____temp_4 = GetBarracks(team, Barracks.BotRanged)
        end
        ____temp_5 = ____temp_4
    end
    local raxR = ____temp_5
    local anc = GetAncient(team)
    local ____jmz_IsValidBuilding_result_8
    if jmz.IsValidBuilding(t3) then
        ____jmz_IsValidBuilding_result_8 = t3
    else
        local ____jmz_IsValidBuilding_result_7
        if jmz.IsValidBuilding(raxM) then
            ____jmz_IsValidBuilding_result_7 = raxM
        else
            local ____jmz_IsValidBuilding_result_6
            if jmz.IsValidBuilding(raxR) then
                ____jmz_IsValidBuilding_result_6 = raxR
            else
                ____jmz_IsValidBuilding_result_6 = nil
            end
            ____jmz_IsValidBuilding_result_7 = ____jmz_IsValidBuilding_result_6
        end
        ____jmz_IsValidBuilding_result_8 = ____jmz_IsValidBuilding_result_7
    end
    local anchorBuilding = ____jmz_IsValidBuilding_result_8
    if anchorBuilding and jmz.IsValidBuilding(anc) then
        local t = anchorBuilding:GetLocation()
        local a = anc:GetLocation()
        local dir = Vector(a.x - t.x, a.y - t.y, 0)
        local len = math.max(
            1,
            math.sqrt(dir.x * dir.x + dir.y * dir.y)
        )
        return Vector(t.x + dir.x / len * 250, t.y + dir.y / len * 250, 0)
    end
    return jmz.AdjustLocationWithOffsetTowardsFountain(
        GetLaneFrontLocation(team, lane, 0),
        600
    )
end
local defendGameStateCache = nil
local defendLocationStateCache = nil
local defendUnitStateCache = nil
--- Update defend game state cache if needed
function ____exports.updateDefendGameStateCache()
    local now = DotaTime()
    if defendGameStateCache and now - defendGameStateCache.lastUpdate < ____exports.DEFEND_CACHE_TTL then
        return defendGameStateCache
    end
    local team = GetTeam()
    local enemyTeam = GetOpposingTeam()
    local currentTime = DotaTime()
    local gameMode = GetGameMode()
    local adjustedTime = gameMode == 23 and currentTime * 1.65 or currentTime
    defendGameStateCache = {
        lastUpdate = now,
        currentTime = adjustedTime,
        gameMode = gameMode,
        team = team,
        enemyTeam = enemyTeam,
        ourAncient = GetAncient(team),
        enemyAncient = GetAncient(enemyTeam),
        aliveAllyCount = jmz.GetNumOfAliveHeroes(false),
        aliveEnemyCount = jmz.GetNumOfAliveHeroes(true),
        isLaningPhase = jmz.IsInLaningPhase(),
        isEarlyGame = jmz.IsEarlyGame(),
        isMidGame = jmz.IsMidGame(),
        isLateGame = jmz.IsLateGame(),
        teamFountain = jmz.GetTeamFountain(),
        teamFountainTpPoint = jmz.Utils.GetTeamFountainTpPoint()
    }
    return defendGameStateCache
end
--- Update defend location state cache if needed
function ____exports.updateDefendLocationStateCache()
    local now = DotaTime()
    if defendLocationStateCache and now - defendLocationStateCache.lastUpdate < ____exports.DEFEND_CACHE_TTL then
        return defendLocationStateCache
    end
    local team = GetTeam()
    local enemyTeam = GetOpposingTeam()
    defendLocationStateCache = {
        lastUpdate = now,
        laneFronts = {
            [Lane.Top] = GetLaneFrontLocation(team, Lane.Top, 0),
            [Lane.Mid] = GetLaneFrontLocation(team, Lane.Mid, 0),
            [Lane.Bot] = GetLaneFrontLocation(team, Lane.Bot, 0)
        },
        enemyLaneFronts = {
            [Lane.Top] = GetLaneFrontLocation(enemyTeam, Lane.Top, 0),
            [Lane.Mid] = GetLaneFrontLocation(enemyTeam, Lane.Mid, 0),
            [Lane.Bot] = GetLaneFrontLocation(enemyTeam, Lane.Bot, 0)
        },
        highGroundEdgeWaitPoints = {
            [Lane.Top] = ____exports.GetHighGroundEdgeWaitPoint(team, Lane.Top),
            [Lane.Mid] = ____exports.GetHighGroundEdgeWaitPoint(team, Lane.Mid),
            [Lane.Bot] = ____exports.GetHighGroundEdgeWaitPoint(team, Lane.Bot)
        }
    }
    return defendLocationStateCache
end
--- Update defend unit state cache if needed
function ____exports.updateDefendUnitStateCache()
    local now = DotaTime()
    if defendUnitStateCache and now - defendUnitStateCache.lastUpdate < ____exports.DEFEND_CACHE_TTL then
        return defendUnitStateCache
    end
    local teamMembers = {}
    do
        local i = 1
        while i <= #GetTeamPlayers(GetTeam()) do
            local member = GetTeamMember(i)
            if member ~= nil then
                teamMembers[#teamMembers + 1] = member
            end
            i = i + 1
        end
    end
    defendUnitStateCache = {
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
        ),
        teamMembers = teamMembers,
        enemies = GetUnitList(UnitType.Enemies)
    }
    return defendUnitStateCache
end
return ____exports
