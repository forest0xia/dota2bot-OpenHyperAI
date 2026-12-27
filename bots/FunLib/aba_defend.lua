--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____threat_buildings = require(GetScriptDirectory().."/FunLib/defend/threat_buildings")
local GetFurthestBuildingOnLane = ____threat_buildings.GetFurthestBuildingOnLane
local GetFurthestBuildingOnLaneHelper = ____threat_buildings.GetFurthestBuildingOnLaneHelper
local ShouldDefend = ____threat_buildings.ShouldDefend
local ____desire = require(GetScriptDirectory().."/FunLib/defend/desire")
local GetDefendDesire = ____desire.GetDefendDesire
local GetDefendDesireHelper = ____desire.GetDefendDesireHelper
local ____think = require(GetScriptDirectory().."/FunLib/defend/think")
local DefendThink = ____think.DefendThink
local OnEnd = ____think.OnEnd
____exports.GetFurthestBuildingOnLane = GetFurthestBuildingOnLane
____exports.GetFurthestBuildingOnLaneHelper = GetFurthestBuildingOnLaneHelper
____exports.ShouldDefend = ShouldDefend
____exports.GetDefendDesire = GetDefendDesire
____exports.GetDefendDesireHelper = GetDefendDesireHelper
____exports.DefendThink = DefendThink
____exports.OnEnd = OnEnd
return ____exports
