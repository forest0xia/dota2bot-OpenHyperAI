if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or GetBot():IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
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
	farmTargetKind = "none",
	targetLane = nil,
	farmCommitUntil = -100,
	farmCommitFloor = 0,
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
	local res = GetDesireHelper()
	local now = DotaTime()
	-- Smooth 3.0s farm commit floor for Pos 1/2 so cores finish routes instead of mode-jittering;
	-- immediately cleared whenever a real push campaign, defense, Roshan/Tormentor, gank squad, or threat interrupts!
	local isDefAssigned = Strategy.IsAssignedDefender(bot)
	local tfLoc = J.GetTeamFightLocation(bot)
	local nearLiveFight = (tfLoc ~= nil and GetUnitToLocationDistance(bot, tfLoc) <= 2600)
	local activeCamp = Strategy.GetActivePushCampaign and Strategy.GetActivePushCampaign() or nil
	local campLoc = (activeCamp ~= nil and activeCamp.active and activeCamp.lane ~= nil)
		and GetLaneFrontLocation(GetTeam(), activeCamp.lane, 0) or nil
	local finishDistantCamp = (activeCamp ~= nil and activeCamp.active and (activeCamp.targetTier or 2) <= 2)
		and Strategy.IsBotFinishingDistantCamp ~= nil
		and Strategy.IsBotFinishingDistantCamp(bot, campLoc, activeCamp.targetTier)
	local hardInterrupt = (not bot:IsAlive())
		or J.IsInLaningPhase()
		or Strategy.GetTormentorLockLevel() ~= "none"
		or Strategy.IsRoshanCommitted()
		or (Strategy.ShouldJoinPushCampaign(bot) and not finishDistantCamp)
		or isDefAssigned
		or Strategy.IsInGankSquad(bot)
		or nearLiveFight
		or (bot:GetActiveMode() == BOT_MODE_RETREAT and bot:GetActiveModeDesire() >= 0.65)
		or bot:WasRecentlyDamagedByAnyHero(2.0)
	if hardInterrupt then
		state.farmCommitUntil = -100
		state.farmCommitFloor = 0
	elseif J.GetPosition(bot) <= 2 then
		if res >= 0.55 then
			state.farmCommitUntil = now + 2.5
			state.farmCommitFloor = res * 0.75
		elseif now <= (state.farmCommitUntil or -100) and res > 0.05 then
			res = math.max(res, state.farmCommitFloor or 0)
		end
	end
	return res
end

function GetDesireHelper()
	return FarmDesire.GetDesireHelper(bot, state, deps)
end

function OnStart()

end

function OnEnd()
	state.preferedCamp = nil
	state.farmTargetKind = "none"
	state.targetLane = nil
	state.farmCommitUntil = -100
	state.farmCommitFloor = 0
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
