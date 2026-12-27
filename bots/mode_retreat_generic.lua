local X = {}

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local RetreatThreat = require(GetScriptDirectory()..'/FunLib/retreat/retreat_threat')
local RetreatDesire = require(GetScriptDirectory()..'/FunLib/retreat/retreat_desire')
local RetreatThink = require(GetScriptDirectory()..'/FunLib/retreat/retreat_think')

local bot = GetBot()

local state = {
	-- Per-tick snapshot fields
	botHP = nil,
	botMP = nil,
	botName = nil,
	botHealth = nil,
	botHealthRegen = nil,
	botManaRegen = nil,
	botLocation = nil,
	botTarget = nil,
	botLevel = nil,
	botActiveMode = nil,
	nAllyHeroes = nil,
	nEnemyHeroes = nil,
	hTeamAncient = nil,
	hEnemyAncient = nil,

	-- Cross-tick timers and caches
	fRetreatFromRoshanTime = 0,
	fCurrentRunTime = 0,
	fShouldRunTime = 0,
	fRetreatHoldUntil = -90,
	fRetreatHoldDesire = 0,
	enemyPids = nil,

	-- Reusable world context built once per GetDesireHelper()
	C = {
		allyHeroes = {},
		enemyHeroes = {},
		enemyNearbyExtra = 0, -- warlock golem / tombstone / phoenix sun / tower danger within 1200
		allyNearbyExtra  = 0, -- allied phoenix sun within 1200
		haveEnemyTowerThreat = false,
		enemyTowers1200 = nil,
		allyTowers1200  = nil,
		enemyLaneCreeps1200 = nil,
		aegisNearby1200 = false, -- reused by roshan logic branches
	},
}

local deps = {
	J = J,
	Strategy = Strategy,
	RetreatThreat = RetreatThreat,
}

--------------------------------------------------------------------
-- Valve mode callbacks
--------------------------------------------------------------------
function GetDesire()
	return RetreatDesire.GetDesire(bot, state, deps)
end

function GetDesireHelper()
	return RetreatDesire.GetDesireHelper(bot, state, deps)
end

function Think()
	return RetreatThink.Think(bot, state, deps)
end

--------------------------------------------------------------------
-- Exported X helpers (delegating wrappers)
--------------------------------------------------------------------
function X.LowChanceToRun()
	return RetreatThreat.LowChanceToRun(bot, state)
end

function X.GetUnitDesire(nRadius)
	return RetreatThreat.GetUnitDesire(bot, state, nRadius)
end

function X.RetreatWhenTowerTargetedDesire()
	return RetreatThreat.RetreatWhenTowerTargetedDesire(bot, state)
end

function X.ShouldRun()
	return RetreatThreat.ShouldRun(bot, state)
end

function X.ConsiderCompleteItem()
	return RetreatDesire.ConsiderCompleteItem(bot, state)
end

return X
