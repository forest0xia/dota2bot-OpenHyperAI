local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Version = require(GetScriptDirectory() .. '/FunLib/version')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

local announcementGap = 6

function M.PickOneAnnouncer(bot, state)
	if not state.hasPickedOneAnnouncer then
		for i, id in pairs(GetTeamPlayers(GetTeam())) do
			local hero = GetTeamMember(i)
			if hero ~= nil and hero.isAnnouncer then return end
		end
		bot.isAnnouncer = true
		state.hasPickedOneAnnouncer = true
		return
	end
end

function M.AnnounceMessages(bot, state)
	if DotaTime() > 60 then return end

	local welcome_msgs = Localization.Get('welcome_msgs')
	if ((J.IsModeTurbo() and DotaTime() > -50 + state.team * 2) or (not J.IsModeTurbo() and DotaTime() > -75 + state.team * 2))
	and state.numberAnnouncePrinted < #welcome_msgs + 1
	and bot.isAnnouncer
	and DotaTime() < 0
	then
		if GameTime() - state.lastAnnouncePrintedTime >= announcementGap then
			local msg = welcome_msgs[state.numberAnnouncePrinted]
			local isFirstLine = state.numberAnnouncePrinted == 1
			if msg then
				bot:ActionImmediate_Chat(isFirstLine and msg .. Version.number or msg, state.nB == 0 or isFirstLine)
			end
			state.numberAnnouncePrinted = state.numberAnnouncePrinted + 1
			state.lastAnnouncePrintedTime = GameTime()
		end
	end

	if GetGameMode() ~= GAMEMODE_1V1MID and GetGameState() == GAME_STATE_PRE_GAME and bot.isBear == nil
	and (bot.announcedRole == nil or bot.announcedRole ~= J.GetPosition(bot)) then
		bot.announcedRole = J.GetPosition(bot)
		-- if GetTeam() == TEAM_DIRE then
		-- 	-- broken for 7.38 for now.
		-- 	return
		-- end
		bot:ActionImmediate_Chat(Localization.Get('say_play_pos') .. J.GetPosition(bot), false)
	end
	if GetGameMode() ~= GAMEMODE_1V1MID
	and not state.isChangePosMessageDone
	and bot.isAnnouncer
	then
		local nH, nB = J.NumHumanBotPlayersInTeam()
		if DotaTime() >= 0 and nH > 0 and nB > 0
		then
			bot:ActionImmediate_Chat(Localization.Get('pos_select_closed'), true)
			state.isChangePosMessageDone = true
		end
	end
end

return M
