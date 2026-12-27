local M = {}

-- Valid commands for altering settings from chat
local chatCommands =
{
	'nudge',
	'get',
	'set',
	'ddenable',
	'ddsuspend',
	'ddtoggle',
	'ddreset',
	'diff',
	'difficulty',
	'stats',
	'goodsound',
	'gs',
	'badsound',
	'bs',
	'asound',
	'csound',
	'esound',
	'playsound',
	'ps',				-- playsound alias
	'kb',				-- 'kill bot'
	'networth',
	'getroles',
	'me',				-- play a sound from your hero
	'vo',				-- 'voiceover': play a sound from another hero
	'voc',				-- does the same thing as 'vo c': plays caster voiceovers
	'enablecheat',      -- enable players to cheat without getting punishment.
	'disablegpt',       -- disable AIs to repsonse with GPT generated text.
	'info',             -- basic info of the current difficulty and stats.
	'speak', 'sp',      -- speak specific language
}

local function startsWithExclamation(str)
	return str:sub(1, 1) == "!"
end

function M.Attach(Settings, ctx)
	-- Register a chat listener for settings voting
	function Settings:RegisterChatEvent()
		if not Flags.isPlayerChatRegistered then
			-- set max number of vote
			ctx.maxVotes = Utilities:GetNumberOfHumans()
			ListenToGameEvent("player_chat", Dynamic_Wrap(Settings, 'OnPlayerChat'), Settings)
			print('Settings: PlayerChat event listener registered.')
			Flags.isPlayerChatRegistered = true
		end
	end

	-- Monitors chat for votes on settings
	function Settings:OnPlayerChat(event)
		-- Get event data
		local playerID, rawText, teamonly = Settings:GetChatEventData(event)
		Debug:Print("Orignal input text: " ..rawText)
		-- Check to see if they're cheating
		Settings:DoChatCheatParse(playerID, rawText)
		-- Remove dashes (potentially)
		local text = Utilities:CheckForDash(rawText)
		text = Utilities:CheckForExcl(text)
		-- Handle votes if we're still in the voting phase
		if ctx.isSelectLocaleOpen then
			Settings:DoLocaleVoteParse(playerID, text)
		elseif ctx.isVotingOpened and not ctx.isVotingClosed then
			Settings:DoChatVoteParse(playerID, text)
		end

		Settings:OpenAIResponse(text, playerID, teamonly)

		-- if Settings have been chosen then monitor for commands to change them
		if Flags.isSettingsFinalized then
			Debug:Print("Final input text: " ..text)
			-- Some commands are available for everyone
			Settings:DoUserChatCommandParse(text, playerID)
			if playerID == ctx.hostID then
				-- check for 'light' commands
				local isSuccess = Settings:DoSuperUserChatCommandParse(text)
				-- if not that, then try to pcall arbitrary text
				Utilities:PCallText(text)
			end
		end
	end

	function Settings:OpenAIResponse(text, playerID, teamonly)
		-- TODO: should only response to player that talk to ALL players or to bots in the team. This is to avoid spamming when the players are talking to other players not to bots.

		-- do not handle team only message to avoid spamming.
		if teamonly == 1 then return end
		if not ctx.Customize.Allow_AI_GPT_Response then return end
		if not ctx.Customize.Allow_Trash_Talk then return end

		if not startsWithExclamation(text) then
			for _, player in ipairs(AllUnits) do
				if player.stats.id == playerID and not player.stats.isBot then
					-- local kda = player:GetKills()..'/'..player:GetDeaths()..'/'..player:GetAssists()
					ctx.Chat:SendMessageToBackend(text, { name = player.stats.name, game_difficulty = tostring(Settings.difficulty) .. ' out of ' .. Settings.difficultyMax,
						team = player.stats.team == 2 and 'Radiant' or 'Dire', steamId = tostring(player.stats.steamId) }) -- level = player:GetLevel(), kda = kda })
				end
			end
		end
	end

	-- Parse for commands anyone can use
	function Settings:DoUserChatCommandParse(text, id)
		local tokens = Utilities:Tokenize(text)
		local command = Settings:GetCommand(tokens)
		-- No command, return false
		if command == nil then return false end
		-- Random good sound
		if command == 'goodsound' or command == 'gs' then
			Utilities:RandomSound(GOOD_LIST)
			return true
		end
		-- Random bad sound
		if command == 'badsound' or command == 'bs' then
			Utilities:RandomSound(BAD_LIST)
			return true
		end
		if command == 'enablecheat' then
			if id == ctx.hostID then
				Settings.allowPlayersToCheat = not Settings.allowPlayersToCheat
				Utilities:Print('Free to cheat: '..tostring(Settings.allowPlayersToCheat), MSG_GOOD)
			else
				Utilities:Print('Only the host of this game can enable cheat settings', MSG_WARNING)
			end
			return true
		end
		if command == 'disablegpt' then
			ctx.Customize.Allow_AI_GPT_Response = not ctx.Customize.Allow_AI_GPT_Response
			Utilities:Print('Allow AI GPT chat state: '..tostring(ctx.Customize.Allow_AI_GPT_Response), MSG_GOOD)
			return true
		end
		-- Random Asian soundboard
		if command == 'asound' then
			Utilities:RandomSound(ASIAN_LIST)
			return true
		end
		-- Random CIS soundboard
		if command == 'csound' then
			Utilities:RandomSound(CIS_LIST)
			return true
		end
		-- Random English soundboard
		if command == 'esound' then
			Utilities:RandomSound(ENGLISH_LIST)
			return true
		end
		-- Play Specific Sound
		if command == 'playsound' or command == 'ps' then
			Utilities:PlaySound(tokens[2])
			return true
		end
		-- Display team net worths
		if command == 'networth' then
			Debug:Print('Net Worth!')
			Settings:DoDisplayNetWorth()
			return true
		end
		-- get prints a setting to chat
		if command == 'get' then
			Settings:DoGetCommand(tokens)
			return true
		end
		-- print info
		if command == 'info' then
			Settings:DoDisplayNetWorth()
			local msg = ctx.Localization.Get('fret_select_diff')..tostring(Settings.difficulty)
			if Settings.allyScale ~= nil then
				msg = msg .. ctx.Localization.Get('fret_select_ally_scale') .. Settings.allyScale
			end
			Utilities:Print(msg, MSG_GOOD)
			return true
		end
		-- print stats
		if command == 'stats' then
			Settings:DoGetStats(tokens)
			return true
		end
		-- dump bot roles
		if command == 'getroles' then
			RoleDetermination:AnnounceRoles()
			return true
		end
		-- Play sounds from the player's hero
		-- one expected argument here, either a name of a sound or an attribute
		if command == 'me' then
			local player = DataTables:GetPlayerById(id)
			local hero = player.stats.internalName
			if (tokens[2] ~= nil) then
				-- Only one of these will work
				local success = HeroSounds:PlaySoundByName(hero, tokens[2])
				-- Try an attribute token if the hero didn't work
				if (success == false) then
					HeroSounds:PlaySoundByAttribute(hero, tokens[2])
				end
			else
				HeroSounds:PlayRandomSound(hero)
			end
			return true
		end
		-- Play sounds from other players' heroes, or casters
		-- two expected arguments here, hero, and either a name of a sound or an attribute
		-- if only hero is passed it plays a random one from that table
		if command == 'vo' then
			if (tokens[2] ~= nil) then
				local hero = HeroSounds:ParseHero(tokens[2])
				if (hero ~= nil) then
					if (tokens[3] ~= nil) then
						-- Only one of these will work
						local success = HeroSounds:PlaySoundByName(hero, tokens[3])
						-- Try an attribute token if the hero didn't work
						if (success == false) then
							HeroSounds:PlaySoundByAttribute(hero, tokens[3])
						end
					else
						HeroSounds:PlayRandomSound(hero)
					end
				end
			end
			return true
		end
		-- 'voc' is handled the same way as 'vo c' would be
		if command == 'voc' then
			local hero = HeroSounds:ParseHero('c')
			if (hero ~= nil) then
				if (tokens[2] ~= nil) then
					-- Only one of these will work
					local success = HeroSounds:PlaySoundByName(hero, tokens[2])
					-- Try an attribute token if the hero didn't work
					if (success == false) then
						HeroSounds:PlaySoundByAttribute(hero, tokens[2])
					end
				else
					HeroSounds:PlayRandomSound(hero)
				end
			end
			return true
		end
		return false
	end

	-- Parse commands for superusers
	function Settings:DoSuperUserChatCommandParse(text)
		local tokens = Utilities:Tokenize(text)
		local command = Settings:GetCommand(tokens)
		-- No command, return false
		if command == nil then return false end
		-- Otherwise process
		--set writes to something
		if command == 'set' then
			Settings:DoSetCommand(tokens)
		end
		--set writes to something
		if command == 'nudge' then
			Settings:DoNudgeCommand(tokens)
		end
		-- Toggle dynamic difficulty
		if command == 'ddtoggle' then
			Settings:DoDDToggleCommand()
		end
		-- suspend dynamic difficulty
		if command == 'ddsuspend' then
			Settings:DoDDSuspendCommand()
		end
		-- reset dynamic difficulty (this restores default GPM/XPM)
		if command == 'ddreset' then
			Settings:DoDDResetCommand()
		end
		-- enable dynamic difficulty
		if command == 'ddenable' then
			Settings:DoDDEnableCommand(tokens)
		end
		-- enable dynamic difficulty
		if command == 'difficulty' or command == 'diff' then
			Settings:DoSetDifficultyCommand(tokens)
		end
		-- Kill a bot
		if command == 'kb' then
			Settings:DoKillBotCommand(tokens)
		end
		if command == 'speak' or command == 'sp' then
			Settings:DoLocale(tokens)
		end
		return true
	end

	-- Display net worths
	function Settings:DoDisplayNetWorth()
		local msg = ''
		local botMsg = ''
		local botTeamNetWorth = 0
		local playerTeamNetWorth = 0
		local netWorth = 0
		local roundedNetWorth = 0
		for team = 2, 3 do
			for _, bot in ipairs(AllBots[team]) do
				netWorth = PlayerResource:GetNetWorth(bot.stats.id)
				botTeamNetWorth = netWorth + botTeamNetWorth
				roundedNetWorth = Utilities:Round(netWorth, -2)
				roundedNetWorth = roundedNetWorth / 1000
				botMsg = Utilities:ColorString(bot.stats.name ..': '..tostring(roundedNetWorth)..'k', Utilities:GetPlayerColor(bot.stats.id))
				msg = msg..'  '..botMsg
			end
		end
		Utilities:Print(msg)
		for _, player in ipairs(AllHumanPlayers) do
			netWorth = PlayerResource:GetNetWorth(player.stats.id)
			playerTeamNetWorth = netWorth + playerTeamNetWorth
		end
		roundedNetWorth = Utilities:Round(playerTeamNetWorth, -2)
		roundedNetWorth = roundedNetWorth / 1000
		msg = string.format(ctx.Localization.Get('fret_player_total_networth'), roundedNetWorth)
		Utilities:Print(msg, MSG_CONSOLE_GOOD)
		roundedNetWorth = Utilities:Round(botTeamNetWorth, -2)
		roundedNetWorth = roundedNetWorth / 1000
		msg = string.format(ctx.Localization.Get('fret_bot_total_networth'), roundedNetWorth)
		Utilities:Print(msg, MSG_CONSOLE_BAD)
	end

	-- Gets stats
	function Settings:DoGetStats(tokens)
		-- tokens[2] will contain the stat to display
		local stat = tokens[2]
		for team = 2, 3 do
			for _, bot in ipairs(AllBots[team]) do
				local value = bot.stats.awards[stat]
				if value ~= nil then
					local msg = ''
					msg = msg..bot.stats.name..': '..stat..': '..value
					Utilities:Print(msg, MSG_CONSOLE_GOOD)
				end
			end
		end
	end

	function Settings:DoLocale(tokens)
		DynamicDifficulty:Reset()
		if tokens[2] ~= nil then
			local locale = tostring(tokens[2])
			Settings:ApplyLocale(locale)
		end
	end

	-- Executes the 'kb' command
	function Settings:DoKillBotCommand(tokens)
		-- tokens[2] will be the target object string (if it exists)
		-- trivial case - no tokens[2]
		if tokens[2] == nil then
			Debug:KillBot()
		elseif tonumber(tokens[2]) ~= nil then
			Debug:KillBot(tonumber(tokens[2]))
		else
			Debug:KillBot(tokens[2])
		end
	end

	-- Checks to see if a player is entering cheat commands
	function Settings:DoChatCheatParse(playerId, text)
		local tokens = Utilities:Tokenize(text)
		if tokens[1] == nil then return end
		for _, cheat in pairs(ctx.cheats) do
			-- tokens 1 is the potential cheat code
			-- I am an idiot use .lower!
			if string.lower(tokens[1]) == string.lower(cheat) then
				table.insert(ctx.cheatedList, text)
				if Settings.allowPlayersToCheat then return end
				local msg = PlayerResource:GetPlayerName(playerId)..' is cheating: '..text
				Utilities:CheatWarning()
				Utilities:Print(msg, Utilities:GetPlayerColor(playerId))
				-- Start repurcussion timer if necessary
				if Settings.isEnableCheatRepurcussions then
					-- Don't do this before Stats exist
					if Flags.isStatsInitialized == false then
						return
					end
					if ctx.isRepurcussionTimerStarted == false then
						Settings:StartRepurcussionTimer()
						ctx.isRepurcussionTimerStarted = true
					end
					-- Add repurcussions to this player
					local player = DataTables:GetPlayerById(playerId)
					if player ~= nil then
						if Settings.repurcussionsPerInfraction >= 0 then
							player.stats.repurcussionTarget = player.stats.repurcussionTarget + Settings.repurcussionsPerInfraction
						else
							player.stats.repurcussionTarget = 65535
						end
					end
				end
			end
		end
	end

	-- Parses chat tokens and returns a valid command if there was one.  Nil otherwise.
	function Settings:GetCommand(tokens)
		for _, command in pairs(chatCommands) do
			if string.lower(tokens[1]) == string.lower(command) then
				return command
			end
		end
		return
	end

	-- Parse chat event information
	function Settings:GetChatEventData(event)
		local playerID = event.playerid
		local text = event.text
		local teamonly = event.teamonly
		return playerID, text, teamonly
	end
end

return M
