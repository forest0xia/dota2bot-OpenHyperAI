--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ArrayPush(self, ...)
    local items = {...}
    local len = #self
    for i = 1, #items do
        len = len + 1
        self[len] = items[i]
    end
    return len
end
-- End of Lua Library inline imports
local ____exports = {}
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Lane = ____dota.Lane
____exports.nextMovementTimeByBot = {}
function ____exports.getSafeHeightLevel(loc)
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
function ____exports.stepBackAlongLane(lane, anchorLoc, dist, ourAncLoc, minDistFromUnit, allowForwardClimb, avoidLowGround)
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
                local baseH = ____exports.getSafeHeightLevel(chosen)
                if baseH ~= nil then
                    local safeUnitDist = minDistFromUnit and math.max(920, dist - 140) or 0
                    local function isSafeHigher(alt)
                        if not IsLocationPassable(alt) then
                            return false
                        end
                        local altH = ____exports.getSafeHeightLevel(alt)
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
return ____exports
