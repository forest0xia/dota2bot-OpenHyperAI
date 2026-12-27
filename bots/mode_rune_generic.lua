local X = {}
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local Lotus = require(GetScriptDirectory()..'/FunLib/aba_lotus')
local Customize = require(GetScriptDirectory()..'/Customize/general')
Customize.ThinkLess = Customize.Enable and Customize.ThinkLess or 1

local RuneRules = require(GetScriptDirectory()..'/FunLib/rune/rune_rules')
local RuneWisdom = require(GetScriptDirectory()..'/FunLib/rune/rune_wisdom')
local RuneSelection = require(GetScriptDirectory()..'/FunLib/rune/rune_selection')
local RuneDesire = require(GetScriptDirectory()..'/FunLib/rune/rune_desire')
local RuneThink = require(GetScriptDirectory()..'/FunLib/rune/rune_think')

local bot = GetBot()

local state = {
	activeSubMode = "none", -- "wisdom" | "lotus" | "rune"
	minute = 0,
	second = 0,
	bBottle = false,
	botHP = nil,
	botMP = nil,
	botPos = nil,
	botActiveMode = nil,
	botActiveModeDesire = nil,
	botAssignedLane = nil,
	nAllyHeroes = nil,
	nEnemyHeroes = nil,
	nHumanClaimedRuneTime = {},
	fRuneHoldUntil = -100,
	fRuneHoldDesire = 0,
	nShrineOfWisdomTime = 0,
	nShrineOfWisdomTeam = TEAM_RADIANT,
	Bottle = nil,
	fNextMovementTime = -math.huge,
	vGoOutLoc = nil,
	nMinuteLast = 0,
}

local deps = {
	strategy = Strategy,
	lotus = Lotus,
	rules = RuneRules,
	selection = RuneSelection,
	wisdom = RuneWisdom,
}

--------------------------------------------------------------------
-- Valve mode callbacks
--------------------------------------------------------------------
function GetDesire()
	return RuneDesire.GetDesire(bot, state, deps)
end

function OnStart()
	return RuneThink.OnStart(bot, state, deps)
end

function OnEnd()
	return RuneThink.OnEnd(bot, state, deps)
end

function Think()
	return RuneThink.Think(bot, state, deps)
end

--------------------------------------------------------------------
-- Exported X helpers (delegating wrappers)
--------------------------------------------------------------------
X.GetTeamMidLaner = RuneRules.GetTeamMidLaner
X.DoesMidHaveBottle = RuneRules.DoesMidHaveBottle

function X.IsEnemyContestingRiverRuneAheadOfMid(nRune, midAlly, viewerUnit)
	return RuneRules.IsEnemyContestingRiverRuneAheadOfMid(bot, state, nRune, midAlly, viewerUnit)
end

function X.CanUnitTakeRiverRune(hUnit, nRune)
	return RuneRules.CanUnitTakeRiverRune(bot, state, hUnit, nRune)
end

function X.InitRune()
	return RuneSelection.InitRune(bot)
end

function X.IsSuitableToPickRune()
	return RuneSelection.IsSuitableToPickRune(bot, state)
end

function X.IsNearRune(hUnit, nRadius)
	return RuneSelection.IsNearRune(hUnit, nRadius)
end

function X.GetBestRune()
	return RuneSelection.GetBestRune(bot, state)
end

function X.IsTheClosestAlly(hUnit, vLocation, nRune)
	return RuneSelection.IsTheClosestAlly(bot, state, hUnit, vLocation, nRune)
end

function X.IsThereAllyWithBottle(vLocation, nRadius)
	return RuneSelection.IsThereAllyWithBottle(bot, vLocation, nRadius)
end

function X.IsTherePosition(nPos, nRuneLoc, nRadius)
	return RuneSelection.IsTherePosition(bot, nPos, nRuneLoc, nRadius)
end

function X.IsPingedByHumanPlayer(vLocation, nRadius)
	return RuneSelection.IsPingedByHumanPlayer(vLocation, nRadius)
end

function X.IsPowerRune(nRuneLoc)
	return RuneSelection.IsPowerRune(nRuneLoc)
end

function X.IsMissing(nRune)
	return RuneSelection.IsMissing(bot, state, nRune)
end

function X.IsEnemyPickRune(nRune)
	return RuneSelection.IsEnemyPickRune(bot, state, nRune)
end

function X.IsUnitAroundLocation(vLoc, nRadius)
	return RuneSelection.IsUnitAroundLocation(vLoc, nRadius)
end

function X.GetScaledDesire(nBase, nCurrDist, nMaxDist)
	return RuneSelection.GetScaledDesire(bot, nBase, nCurrDist, nMaxDist)
end

function X.GetGoOutLocation()
	return RuneSelection.GetGoOutLocation(state)
end

function X.CouldBlink(vLocation)
	return RuneSelection.CouldBlink(bot, vLocation)
end

function X.IsTeamMustSaveRune(nRune)
	return RuneSelection.IsTeamMustSaveRune(nRune)
end

function X.UpdateWisdom()
	return RuneWisdom.UpdateWisdom(bot, state)
end

function X.GetCurrentWisdomTime()
	return RuneWisdom.GetCurrentWisdomTime(state)
end

function X.GetWisdomAlly(vLocation)
	return RuneWisdom.GetWisdomAlly(vLocation)
end

function X.GetWisdomDesire(vLocation)
	return RuneWisdom.GetWisdomDesire(bot, state, vLocation, RuneRules)
end

function X.GetShrineOfWisdomTeam()
	return RuneWisdom.GetShrineOfWisdomTeam(bot)
end
