if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or GetBot():IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local FarmMobility = require(GetScriptDirectory() .. '/FunLib/farm/farm_mobility')
local FarmSafety = require(GetScriptDirectory() .. '/FunLib/farm/farm_safety')
local FarmAnnouncer = require(GetScriptDirectory() .. '/FunLib/farm/farm_announcer')
local FarmDesire = require(GetScriptDirectory() .. '/FunLib/farm/farm_desire')
local FarmThink = require(GetScriptDirectory() .. '/FunLib/farm/farm_think')

local bot = GetBot()
local X = {}

local RB = Vector(-7174.000000, -6671.00000, 0.000000)
local DB = Vector(7023.000000, 6450.000000, 0.000000)
local FARM_STATE_NONE = 0
local FARM_STATE_FARM = 1
local countCD = 5.0

local nH, nB = J.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())

local state = {
	-- Cross-function state
	botName = bot:GetUnitName(),
	sec = 0,
	preferedCamp = nil,
	availableCamp = {},
	hLaneCreepList = {},
	farmState = FARM_STATE_NONE,
	runMode = false,
	runTime = 0,
	shouldRunTime = 0,

	-- Desire state
	bInitDone = false,
	beNormalFarmer = false,
	beHighFarmer = false,
	beVeryHighFarmer = false,
	teamPlayers = nil,
	assembleTime = 0,
	teamTime = 0,
	countTime = 0,
	allyKills = 0,
	enemyKills = 0,
	nLostCount = RandomInt(35, 45),
	nWinCount = RandomInt(24, 34),
	CleanupCachedVarsTime = -100,
	team = GetTeam(),

	-- Announcer state
	hasPickedOneAnnouncer = false,
	isChangePosMessageDone = false,
	nH = nH,
	nB = nB,
	lastAnnouncePrintedTime = 0,
	numberAnnouncePrinted = 1,

	-- Safety state
	enemyPids = nil,
}

local deps = {
	FarmMobility = FarmMobility,
	FarmSafety = FarmSafety,
	RB = RB,
	DB = DB,
	FARM_STATE_NONE = FARM_STATE_NONE,
	FARM_STATE_FARM = FARM_STATE_FARM,
	countCD = countCD,
}

if bot.farmLocation == nil then bot.farmLocation = bot:GetLocation() end

function GetDesire()
	-- local cacheKey = 'GetFarmDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.4)
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	local res = GetDesireHelper()
	-- J.Utils.SetCachedVars(cacheKey, res)
	return res
end

function GetDesireHelper()
	return FarmDesire.GetDesireHelper(bot, state, deps)
end

function OnStart()

end

function OnEnd()
	state.preferedCamp = nil
	state.farmState = FARM_STATE_NONE
	state.hLaneCreepList = {}
	state.runMode = false
	state.runTime = 0
	bot:SetTarget(nil)
end

function Think()
	return FarmThink.Think(bot, state, deps)
end

function X.IsNearLaneFront(targetBot)
	return FarmSafety.IsNearLaneFront(targetBot)
end

function X.IsUnitAroundLocation(vLoc, nRadius)
	return FarmSafety.IsUnitAroundLocation(vLoc, nRadius)
end

function X.CouldBlade(targetBot, nLocation)
	return FarmMobility.CouldBlade(targetBot, nLocation)
end

function X.CouldBlink(targetBot, nLocation)
	local targetBotName = (targetBot == bot) and state.botName or targetBot:GetUnitName()
	return FarmMobility.CouldBlink(targetBot, targetBotName, nLocation)
end

function X.IsLocCanBeSeen(vLoc)
	return FarmSafety.IsLocCanBeSeen(bot, vLoc)
end

function PickOneAnnouncer()
	return FarmAnnouncer.PickOneAnnouncer(bot, state)
end

function AnnounceMessages()
	return FarmAnnouncer.AnnounceMessages(bot, state)
end

function X.ShouldRun(targetBot)
	return FarmSafety.ShouldRun(targetBot, state)
end

function X.IsThereT3Detroyed()
	return FarmSafety.IsThereT3Detroyed()
end
