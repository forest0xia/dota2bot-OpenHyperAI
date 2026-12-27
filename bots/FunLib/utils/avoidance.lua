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
local avoidanceZones
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local ____native_2Doperators = require(GetScriptDirectory().."/ts_libs/utils/native-operators")
local add = ____native_2Doperators.add
local dot = ____native_2Doperators.dot
local length2D = ____native_2Doperators.length2D
local multiply = ____native_2Doperators.multiply
local sub = ____native_2Doperators.sub
local ____heroes = require(GetScriptDirectory().."/ts_libs/dota/heroes")
local HeroName = ____heroes.HeroName
local ____geometry = require(GetScriptDirectory().."/FunLib/utils/geometry")
local RotateVector = ____geometry.RotateVector
function ____exports.findSafePosition(currentPosition, targetPosition)
    local direction = sub(targetPosition, currentPosition):Normalized()
    local safeDistance = ____exports.getSafeDistance(currentPosition, targetPosition)
    return add(
        currentPosition,
        multiply(direction, safeDistance)
    )
end
function ____exports.getSafeDistance(currentPosition, targetPosition)
    local maxDistance = length2D(sub(targetPosition, currentPosition))
    for ____, zone in ipairs(avoidanceZones) do
        local projectedPoint = ____exports.projectPointOntoLine(currentPosition, targetPosition, zone.center)
        local distanceToZone = length2D(sub(projectedPoint, zone.center))
        if distanceToZone <= zone.radius then
            local distanceToAvoid = length2D(sub(projectedPoint, currentPosition)) - zone.radius
            return math.max(0, distanceToAvoid)
        end
    end
    return maxDistance
end
function ____exports.projectPointOntoLine(startPoint, endPoint, point)
    local lineDir = sub(endPoint, startPoint):Normalized()
    local toPoint = sub(point, startPoint)
    local projectionLength = dot(toPoint, lineDir)
    return add(
        startPoint,
        multiply(lineDir, projectionLength)
    )
end
avoidanceZones = {}
--- TODO: AvoidanceZone work in progress.
-- 
-- Example: Adds a zone that expires after 10 seconds: addCustomAvoidanceZone(Vector(1000, 2000), 500, 10);
-- Example: Adds a zone lasts indefinitely: addCustomAvoidanceZone(Vector(1000, 2000), 500);
-- 
-- @param center
-- @param radius
-- @param duration
function ____exports.addCustomAvoidanceZone(center, radius, duration)
    local currentTime = DotaTime()
    local expirationTime = duration ~= nil and currentTime + duration or math.huge
    avoidanceZones[#avoidanceZones + 1] = {center = center, radius = radius, expirationTime = expirationTime}
end
function ____exports.cleanExpiredAvoidanceZones()
    local currentTime = DotaTime()
    avoidanceZones = __TS__ArrayFilter(
        avoidanceZones,
        function(____, zone) return zone.expirationTime > currentTime end
    )
end
function ____exports.getCustomAvoidanceZones()
    return avoidanceZones
end
local specialOffensiveHeroes = {HeroName.ArcWarden, HeroName.Phoenix, HeroName.Terrorblade}
function ____exports.IsSpecialOffensiveHero(name)
    return __TS__ArrayIncludes(specialOffensiveHeroes, name)
end
function ____exports.isPositionInAvoidanceZone(position)
    for ____, zone in ipairs(avoidanceZones) do
        local distance = length2D(sub(position, zone.center))
        if distance <= zone.radius then
            return true
        end
    end
    return false
end
function ____exports.moveToPositionAvoidingZones(bot, targetPosition)
    if ____exports.isPositionInAvoidanceZone(targetPosition) then
        local safePosition = ____exports.findSafePosition(
            bot:GetLocation(),
            targetPosition
        )
        bot:Action_MoveToLocation(safePosition)
    else
        bot:Action_MoveToLocation(targetPosition)
    end
end
function ____exports.drawAvoidanceZones()
    for ____, zone in ipairs(avoidanceZones) do
        DebugDrawCircle(
            zone.center,
            zone.radius,
            0,
            255,
            0
        )
    end
end
function ____exports.findPathAvoidingZones(startPosition, endPosition)
    return {}
end
function ____exports.HasPossibleWallOfReplicaAround(bot)
    if bot:HasModifier("modifier_dark_seer_wall_slow") then
        return true
    end
    return false
end
--- Retrieves positions where the Wall of illusion can be.
-- 
-- These positions serve as the centers for the potential danger zones.
-- 
-- @returns An array of Vector positions marking danger zone centers.
function ____exports.GetWallIllusionPositions(bot)
    local positions = {}
    if ____exports.HasPossibleWallOfReplicaAround(bot) then
        local enemies = bot:GetNearbyHeroes(1600, true, BotMode.None)
        for ____, enemy in ipairs(enemies) do
            if enemy:HasModifier("modifier_darkseer_wallofreplica_illusion") then
                positions[#positions + 1] = enemy:GetLocation()
            end
        end
    end
    return positions
end
--- Determines whether a given target location is inside any danger zone.
-- 
-- Danger zones are defined as circular areas centered on the location,
-- using the ability's effective radius (e.g., 1000 units) as the zone radius.
-- 
-- @param targetPos - The position to test.
-- @returns An object indicating whether
-- the target is in danger and, if so, providing the center of the danger zone.
function ____exports.IsLocationInDangerZone(bot, targetPos)
    local radius = 1000 + 500
    local dangerZones = ____exports.GetWallIllusionPositions(bot)
    for ____, zoneCenter in ipairs(dangerZones) do
        local diff = sub(targetPos, zoneCenter)
        if length2D(diff) < radius then
            return {inDanger = true, dangerCenter = zoneCenter}
        end
    end
    return {inDanger = false}
end
--- Calculates a safe destination based on a target position.
-- 
-- If the target position falls within a danger zone, this function computes a new
-- position that lies just outside the danger zone (by moving away from its center),
-- adding a safety margin. If no target is provided, the bot's current location is used.
-- Finally, the code checks that the computed location is passable via IsLocationPassable.
-- If the candidate is blocked, the function rotates the offset vector in increments until
-- a passable location is found (up to a maximum number of attempts). If no passable location is
-- found, the bot remains at its current location.
-- 
-- @param bot - The bot unit.
-- @param targetPos - (Optional) The original target position.
-- @returns A safe position to move to. If no valid safe destination is found,
-- returns the bot's current location.
function ____exports.GetSafeDestination(bot, targetPos)
    local referencePos = targetPos or add(
        bot:GetLocation(),
        RandomVector(260)
    )
    local result = ____exports.IsLocationInDangerZone(bot, referencePos)
    if result.inDanger and result.dangerCenter then
        local abilityRadius = 1000 + 500
        local margin = 250
        local offsetVec = sub(referencePos, result.dangerCenter)
        if length2D(offsetVec) == 0 then
            offsetVec = RandomVector(100)
        end
        offsetVec = offsetVec:Normalized()
        local safePos = add(
            result.dangerCenter,
            multiply(offsetVec, abilityRadius + margin)
        )
        local maxAttempts = 5
        local attempt = 0
        while not IsLocationPassable(safePos) and attempt < maxAttempts do
            offsetVec = RotateVector(offsetVec, 36 * (math.pi / 180))
            safePos = add(
                result.dangerCenter,
                multiply(offsetVec, abilityRadius + margin)
            )
            attempt = attempt + 1
        end
        if not IsLocationPassable(safePos) then
            return bot:GetLocation()
        end
        return safePos
    end
    return referencePos
end
--- Checks if the bot's intended destination is within a danger zone and commands the bot to move
-- to a safe destination if necessary.
-- 
-- @param targetPos - The original target destination.
function ____exports.MoveBotSafely(bot, targetPos)
    local botPos = bot:GetLocation()
    local safeDestination = ____exports.GetSafeDestination(bot, targetPos)
    if length2D(sub(botPos, safeDestination)) <= 100 then
        bot:Action_MoveToLocation(safeDestination)
        return
    end
    bot:Action_MoveToLocation(safeDestination)
end
return ____exports
