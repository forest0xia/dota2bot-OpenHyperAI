local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local NativeLaning = require(GetScriptDirectory() .. '/FunLib/laning/native_laning')
local Version = require(GetScriptDirectory() .. '/FunLib/version')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local bot = GetBot()
local botName = bot and bot:GetUnitName() or ''
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, 'hero') or bot:IsIllusion() then
	return
end

local laningState = NativeLaning.CreateState()

local nH, enemyBots = J.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
local teamHumans, teamBots = J.Utils.NumHumanBotPlayersInTeam(GetTeam())

-- Announcer state
local hasPickedOneAnnouncer = false
local lastAnnouncePrintedTime = 0
local numberAnnouncePrinted = 1
local announcementGapSeconds = 6
local isChangePosMessageDone = false

function PickOneAnnouncer()
	if not hasPickedOneAnnouncer then
		for i, _ in pairs(GetTeamPlayers(GetTeam())) do
			local member = GetTeamMember(i)
			if member ~= nil and member.isAnnouncer then return end
		end
		bot.isAnnouncer = true
		hasPickedOneAnnouncer = true
	end
end

function AnnounceMessages()
	-- Only pre-game chatter
	if DotaTime() > 60 then return end

	local welcomeMessages = Localization.Get('welcome_msgs')
	local inTurbo = J.IsModeTurbo()

	-- Staggered lines during negative DotaTime pre-game
	if ((inTurbo and DotaTime() > -50 + GetTeam() * 2) or (not inTurbo and DotaTime() > -75 + GetTeam() * 2))
		and numberAnnouncePrinted < #welcomeMessages + 1
		and bot.isAnnouncer
		and DotaTime() < 0
	then
		if GameTime() - lastAnnouncePrintedTime >= announcementGapSeconds then
			local message = welcomeMessages[numberAnnouncePrinted]
			local isFirstLine = (numberAnnouncePrinted == 1)
			if message then
				-- Match original behavior: first line (or if no enemy bots) can be global
				bot:ActionImmediate_Chat(isFirstLine and (message .. Version.number) or message, enemyBots == 0 or isFirstLine)
			end
			numberAnnouncePrinted = numberAnnouncePrinted + 1
			lastAnnouncePrintedTime = GameTime()
		end
	end

	-- Announce role during pre-game
	if GetGameMode() ~= GAMEMODE_1V1MID
		and GetGameState() == GAME_STATE_PRE_GAME
		and (bot.announcedRole == nil or bot.announcedRole ~= J.GetPosition(bot))
	then
		bot.announcedRole = J.GetPosition(bot)
		bot:ActionImmediate_Chat(Localization.Get('say_play_pos') .. J.GetPosition(bot), false)
	end

	-- Close position selection after horn if humans and bots mixed
	if GetGameMode() ~= GAMEMODE_1V1MID and not isChangePosMessageDone then
		if DotaTime() >= 0 and teamHumans > 0 and teamBots > 0 then
			bot:ActionImmediate_Chat(Localization.Get('pos_select_closed'), true)
			isChangePosMessageDone = true
		end
	end
end

function GetBotTargetLane()
	return NativeLaning.GetBotTargetLane(bot, laningState)
end

function OnStart()
	NativeLaning.OnStart(bot, laningState)
end

function OnEnd()
	NativeLaning.OnEnd(bot, laningState)
end

-- All 128 heroes run directly through the unified 100%-Lua NativeLaning engine (zero C++ fallback).
function GetDesire()
	PickOneAnnouncer()
	AnnounceMessages()
	return NativeLaning.GetDesire(bot, laningState)
end

function Think()
	NativeLaning.Think(bot, laningState)
end
