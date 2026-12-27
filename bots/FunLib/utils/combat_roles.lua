--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ArrayIsArray(value)
    return type(value) == "table" and (value[1] ~= nil or next(value) == nil)
end

local function __TS__ArrayConcat(self, ...)
    local items = {...}
    local result = {}
    local len = 0
    for i = 1, #self do
        len = len + 1
        result[len] = self[i]
    end
    for i = 1, #items do
        local item = items[i]
        if __TS__ArrayIsArray(item) then
            for j = 1, #item do
                len = len + 1
                result[len] = item[j]
            end
        else
            len = len + 1
            result[len] = item
        end
    end
    return result
end

local function __TS__ArrayIncludes(self, searchElement, fromIndex)
    if fromIndex == nil then
        fromIndex = 0
    end
    local len = #self
    local k = fromIndex
    if fromIndex < 0 then
        k = len + fromIndex
    end
    if k < 0 then
        k = 0
    end
    for i = k + 1, len do
        if self[i] == searchElement then
            return true
        end
    end
    return false
end
-- End of Lua Library inline imports
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotActionType = ____dota.BotActionType
local BotMode = ____dota.BotMode
local BotScriptEnums = ____dota.BotScriptEnums
local UnitType = ____dota.UnitType
local ____http_req = require(GetScriptDirectory().."/ts_libs/utils/http_utils/http_req")
local Request = ____http_req.Request
local ____native_2Doperators = require(GetScriptDirectory().."/ts_libs/utils/native-operators")
local add = ____native_2Doperators.add
local dot = ____native_2Doperators.dot
local length3D = ____native_2Doperators.length3D
local multiply = ____native_2Doperators.multiply
local sub = ____native_2Doperators.sub
local ____constants = require(GetScriptDirectory().."/FunLib/utils/constants")
local EstimatedEnemyRoles = ____constants.EstimatedEnemyRoles
local SpecialAOEHeroesDetails = ____constants.SpecialAOEHeroesDetails
local ____cache_timers = require(GetScriptDirectory().."/FunLib/utils/cache_timers")
local GetCachedVars = ____cache_timers.GetCachedVars
local SetCachedVars = ____cache_timers.SetCachedVars
local ____debug_print = require(GetScriptDirectory().."/FunLib/utils/debug_print")
local PrintTable = ____debug_print.PrintTable
local ____geometry = require(GetScriptDirectory().."/FunLib/utils/geometry")
local GetDistanceFromAncient = ____geometry.GetDistanceFromAncient
local GetEnemyFountainTpPoint = ____geometry.GetEnemyFountainTpPoint
local GetTeamFountainTpPoint = ____geometry.GetTeamFountainTpPoint
local GetTeamSideDirection = ____geometry.GetTeamSideDirection
local ____units = require(GetScriptDirectory().."/FunLib/utils/units")
local GetLastSeenEnemyIdsNearLocation = ____units.GetLastSeenEnemyIdsNearLocation
local GetNumOfAliveHeroes = ____units.GetNumOfAliveHeroes
local HasItem = ____units.HasItem
local IsValidHero = ____units.IsValidHero
local IsValidUnit = ____units.IsValidUnit
--- Spread the bot apart from the allies.
-- 
-- @param bot - The bot to check.
-- @param minDistance - The distance to check.
-- @param hNearbyUnits - The units to check.
-- @returns The direction to spread the bot apart.
function ____exports.SpreadBotApartDir(bot, minDistance, hNearbyUnits)
    local botLoc = bot:GetLocation()
    for ____, unit in ipairs(hNearbyUnits) do
        if IsValidUnit(unit) and unit ~= bot and GetUnitToUnitDistance(bot, unit) <= minDistance then
            local dir = sub(
                botLoc,
                unit:GetLocation()
            )
            return multiply(
                dir:Normalized(),
                minDistance
            )
        end
    end
    return nil
end
function ____exports.DetermineEnemyBotRole(bot)
    local botName = bot:GetUnitName()
    local estimatedRole = EstimatedEnemyRoles[botName]
    if estimatedRole == nil then
        print(("Enemy bot " .. botName) .. " role not cached yet.")
        return 3
    end
    return estimatedRole.role
end
function ____exports.QueryCounters(heroId)
    print("heroId=" .. tostring(heroId))
    Request:RawGetRequest(
        ("https://api.opendota.com/api/heroes/" .. tostring(heroId)) .. "/matchups",
        function(res)
            PrintTable(res)
        end
    )
end
function ____exports.InitiStats()
    Request:GetUUID(function(uuid)
        print("uuid=" .. uuid)
    end)
end
--- Check if the given enemy hero meets the "threat conditions" for special AOE.
-- 
-- @param enemy - The enemy hero unit.
-- @param threatInfo - The conditions for that hero (level, items, modifiers).
-- @returns true if the enemy meets the condition, otherwise false.
local function DoesHeroMeetThreatConditions(enemy, threatInfo)
    if enemy:GetLevel() < threatInfo.minLevel then
        return false
    end
    for ____, itemName in ipairs(threatInfo.requiredItems) do
        if not HasItem(enemy, itemName) then
            return false
        end
    end
    for ____, modName in ipairs(threatInfo.requiredModifiers) do
        if not enemy:HasModifier(modName) then
            return false
        end
    end
    return true
end
--- Determine if there's at least one dangerous "Special AOE hero" nearby
-- that meets the threat conditions for big combos.
-- 
-- @param bot - The bot unit to check around.
-- @param nRadius - The search radius (e.g. 500 or 2000).
-- @returns true if we found at least one special AOE threat in range.
local blinkBuffer = 1200
function ____exports.IsAnySpecialAOEThreatNearby(bot, nRadius)
    for ____, enemy in ipairs(GetUnitList(UnitType.EnemyHeroes)) do
        do
            local __continue17
            repeat
                if not IsValidHero(enemy) then
                    __continue17 = true
                    break
                end
                local enemyName = enemy:GetUnitName()
                if not (SpecialAOEHeroesDetails[enemyName] ~= nil) then
                    __continue17 = true
                    break
                end
                if GetUnitToUnitDistance(bot, enemy) > nRadius + blinkBuffer then
                    __continue17 = true
                    break
                end
                if #bot:GetNearbyHeroes(nRadius, false, BotMode.None) <= 1 and #bot:GetNearbyLaneCreeps(nRadius, false) <= 2 then
                    __continue17 = true
                    break
                end
                if DoesHeroMeetThreatConditions(enemy, SpecialAOEHeroesDetails[enemyName]) then
                    return true
                end
                __continue17 = true
            until true
            if not __continue17 then
                break
            end
        end
    end
    return false
end
--- Check if the bots should spread out.
-- 
-- @param bot - The bot to check.
-- @param minDistance - The minimum distance to check.
-- @returns True if the bots should spread out, false otherwise.
function ____exports.ShouldBotsSpreadOut(bot, minDistance)
    local bResult = false
    local threatNearby = ____exports.IsAnySpecialAOEThreatNearby(bot, minDistance)
    if threatNearby then
        bResult = true
    end
    return bResult
end
--- Get the nearby ally units.
-- 
-- @param bot - The bot to check.
-- @param allyDistanceThreshold - The distance threshold to check for allies.
-- @returns An array of ally units.
function ____exports.GetNearbyAllyUnits(bot, allyDistanceThreshold)
    local hNearbyAllies = bot:GetNearbyHeroes(allyDistanceThreshold, false, BotMode.None)
    local hNearbyLaneCreeps = bot:GetNearbyLaneCreeps(allyDistanceThreshold, false)
    local hNearbyUnits = __TS__ArrayConcat(hNearbyAllies, hNearbyLaneCreeps)
    return hNearbyUnits
end
--- Smart spread out the bots.
-- Emphasizes moving away from allies/enemies quickly while still
-- giving a mild pull toward fountain side if needed.
-- 
-- @param bot - The bot to move.
-- @param allyDistanceThreshold - Distance threshold to check for allies.
-- @param minDistance - The minimum distance to keep from allies.
-- @param avoidEnemyUnits - The enemy units to avoid.
-- @param onlyAvoidEnemyUnits - If true, only avoid enemy units (ignore allies).
function ____exports.SmartSpreadOut(bot, allyDistanceThreshold, minDistance, avoidEnemyUnits, onlyAvoidEnemyUnits)
    if avoidEnemyUnits == nil then
        avoidEnemyUnits = {}
    end
    if onlyAvoidEnemyUnits == nil then
        onlyAvoidEnemyUnits = false
    end
    local hNearbyUnits = {}
    if onlyAvoidEnemyUnits then
        hNearbyUnits = avoidEnemyUnits
    else
        hNearbyUnits = __TS__ArrayConcat(
            ____exports.GetNearbyAllyUnits(bot, allyDistanceThreshold),
            avoidEnemyUnits
        )
    end
    local dirAwayFromAlly = ____exports.SpreadBotApartDir(bot, minDistance, hNearbyUnits)
    if not dirAwayFromAlly then
        bot:Action_MoveToLocation(add(
            GetTeamFountainTpPoint(),
            RandomVector(50)
        ))
        return
    end
    local botLoc = bot:GetLocation()
    local awayFromAllyWeight = 0.7
    local fountainWeight = 0.3
    local teamFountainDir = GetTeamSideDirection(GetTeam())
    if #avoidEnemyUnits == 0 then
        teamFountainDir = multiply(teamFountainDir, 0.5)
    end
    local combinedDir = add(
        multiply(dirAwayFromAlly, awayFromAllyWeight),
        multiply(teamFountainDir, fountainWeight)
    ):Normalized()
    local finalDir = multiply(combinedDir, minDistance)
    local enemyFountainDir = sub(
        GetEnemyFountainTpPoint(),
        botLoc
    ):Normalized()
    if dot(
        finalDir:Normalized(),
        enemyFountainDir
    ) > 0 then
        finalDir = multiply(teamFountainDir, minDistance)
    end
    local targetLoc = add(botLoc, finalDir)
    if GetDistanceFromAncient(bot, true) < 2600 then
        if dot(
            sub(targetLoc, botLoc),
            enemyFountainDir
        ) > 0 then
            finalDir = multiply(teamFountainDir, minDistance)
            targetLoc = add(botLoc, finalDir)
        end
    end
    bot:Action_MoveToLocation(add(
        targetLoc,
        RandomVector(50)
    ))
end
--- Spread the bot apart from the allies.
-- 
-- @param bot - The bot to check.
-- @param minDistance - The distance to check.
-- @param hNearbyUnits - The units to check.
-- @returns The direction to spread the bot apart.
function ____exports.SpreadBotApartDir_2(bot, minDistance, hNearbyUnits)
    local botLoc = bot:GetLocation()
    local combinedDir = Vector(0, 0, 0)
    for ____, unit in ipairs(hNearbyUnits) do
        if IsValidUnit(unit) and unit ~= bot then
            local dist = GetUnitToUnitDistance(bot, unit)
            if dist <= minDistance then
                local dir = sub(
                    botLoc,
                    unit:GetLocation()
                )
                combinedDir = add(combinedDir, dir)
            end
        end
    end
    local dirLength = length3D(combinedDir)
    if dirLength < 0.00001 then
        return nil
    end
    local finalDir = multiply(
        combinedDir:Normalized(),
        minDistance
    )
    return finalDir
end
--- Check if the bot is pushing a tower in danger.
-- 
-- @param bot - The bot to check.
-- @returns True if the bot is pushing a tower in danger, false otherwise.
function ____exports.IsBotPushingTowerInDanger(bot)
    local enemyTowerNearby = #bot:GetNearbyTowers(1100, true) >= 1
    if not enemyTowerNearby then
        return false
    end
    local nearbyAllies = bot:GetNearbyHeroes(1600, false, BotMode.None)
    local countAliveEnemies = GetNumOfAliveHeroes(true)
    local nearbyEnemy = GetLastSeenEnemyIdsNearLocation(
        bot:GetLocation(),
        2000
    )
    if enemyTowerNearby and #nearbyAllies < countAliveEnemies and #nearbyEnemy >= #nearbyAllies then
        return true
    end
    return false
end
local meaningfulActivities = {
    ACTIVITY_CAST_ABILITY_1,
    ACTIVITY_CAST_ABILITY_2,
    ACTIVITY_CAST_ABILITY_3,
    ACTIVITY_CAST_ABILITY_4,
    ACTIVITY_CAST_ABILITY_5,
    ACTIVITY_CAST_ABILITY_6,
    ACTIVITY_CHANNEL_ABILITY_1,
    ACTIVITY_CHANNEL_ABILITY_2,
    ACTIVITY_CHANNEL_ABILITY_3,
    ACTIVITY_CHANNEL_ABILITY_4,
    ACTIVITY_CHANNEL_ABILITY_5,
    ACTIVITY_CHANNEL_ABILITY_6
}
--- Checks if the bot is currently thinking meaningful actions that would make
-- re-computing the Think() method unnecessary.
-- 
-- @param bot - The bot unit to check
-- @param thinkLess - The think less value, 0: fully think, 1 to 10: think less and less frequently.
-- @param type - The type of action to check, "all": check all actions, "farm": check farm actions, etc.
-- @returns True if the bot is doing something meaningful, false otherwise
function ____exports.IsBotThinkingMeaningfulAction(bot, thinkLess, ____type)
    if thinkLess == nil then
        thinkLess = 1
    end
    if ____type == nil then
        ____type = "all"
    end
    if thinkLess < 0 then
        thinkLess = 0
    elseif thinkLess > 10 then
        thinkLess = 10
    end
    local cacheKey = (("IsBotThinkingMeaningfulAction_" .. tostring(bot)) .. "_") .. ____type
    local cachedRes = GetCachedVars(cacheKey, 0.11 * thinkLess)
    if cachedRes ~= nil then
        return cachedRes
    end
    do
        local ____try, ____hasReturned, ____returnValue = pcall(function()
            if __TS__ArrayIncludes(
                meaningfulActivities,
                bot:GetAnimActivity()
            ) then
                SetCachedVars(cacheKey, true)
                return true, true
            end
        end)
        if ____try and ____hasReturned then
            return ____returnValue
        end
    end
    local numQueuedActions = bot:NumQueuedActions()
    if numQueuedActions > 0 then
        for index = 0, numQueuedActions - 1 do
            local actionType = bot:GetQueuedActionType(index)
            if actionType ~= BotActionType.None then
                SetCachedVars(cacheKey, true)
                return true
            end
        end
    end
    return false
end
return ____exports
