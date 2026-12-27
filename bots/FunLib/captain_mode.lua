--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____state = require(GetScriptDirectory().."/FunLib/cm/state")
local PairsHeroNameNRole = ____state.PairsHeroNameNRole
local ____scoring = require(GetScriptDirectory().."/FunLib/cm/scoring")
local SolveBestPositions = ____scoring.SolveBestPositions
local ____controller = require(GetScriptDirectory().."/FunLib/cm/controller")
local IsHumanPlayerExist = ____controller.IsHumanPlayerExist
local GetFirstBot = ____controller.GetFirstBot
local PickCaptain = ____controller.PickCaptain
local CaptainModeLogic = ____controller.CaptainModeLogic
local AddToList = ____controller.AddToList
local CMLaneAssignment = ____controller.CMLaneAssignment
____exports.PairsHeroNameNRole = PairsHeroNameNRole
____exports.SolveBestPositions = SolveBestPositions
____exports.IsHumanPlayerExist = IsHumanPlayerExist
____exports.GetFirstBot = GetFirstBot
____exports.PickCaptain = PickCaptain
____exports.CaptainModeLogic = CaptainModeLogic
____exports.AddToList = AddToList
____exports.CMLaneAssignment = CMLaneAssignment
return ____exports
