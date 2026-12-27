--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ObjectAssign(target, ...)
    local sources = {...}
    for i = 1, #sources do
        local source = sources[i]
        for key in pairs(source) do
            target[key] = source[key]
        end
    end
    return target
end
-- End of Lua Library inline imports
local ____exports = {}
local ____farm_timing_part1 = require(GetScriptDirectory().."/FunLib/site/farm_timing_part1")
local farmTimingPart1 = ____farm_timing_part1.farmTimingPart1
local ____farm_timing_part2 = require(GetScriptDirectory().."/FunLib/site/farm_timing_part2")
local farmTimingPart2 = ____farm_timing_part2.farmTimingPart2
local ____farm_timing_part3 = require(GetScriptDirectory().."/FunLib/site/farm_timing_part3")
local farmTimingPart3 = ____farm_timing_part3.farmTimingPart3
____exports.ConsiderIsTimeToFarm = __TS__ObjectAssign({}, farmTimingPart1, farmTimingPart2, farmTimingPart3)
return ____exports
