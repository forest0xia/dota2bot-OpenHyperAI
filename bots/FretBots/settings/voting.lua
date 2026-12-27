local M = {}

function M.Attach(Settings, ctx)
	-- Starts timer for cheat repurcussions.  Once started for a player, runs once
	-- per second indefinitely.
	function Settings:StartRepurcussionTimer()
		local timerName = 'RepercussionTimer'
		Timers:CreateTimer(timerName, {endTime = 1, callback = Settings['RepurcussionTimer']})
	end

	-- Checks each player to see if they need a repurcussion
	function Settings:RepurcussionTimer()
		if Settings.allowPlayersToCheat then return end

		for _, player in ipairs(AllHumanPlayers) do
			if player.stats.repurcussionCount < player.stats.repurcussionTarget then
				if player:IsAlive() then
					player.stats.repurcussionCount = player.stats.repurcussionCount + 1
					player:ForceKill(true)
					local msg = PlayerResource:GetPlayerName(player.stats.id)..' is experiencing repurcussions: '
					msg = msg..player.stats.repurcussionCount..' of '..player.stats.repurcussionTarget
					Utilities:CheatWarning()
					Utilities:Print(msg, Utilities:GetPlayerColor(player.stats.id))
					if player.stats.repurcussionCount == player.stats.repurcussionTarget then
						msg = PlayerResource:GetPlayerName(player.stats.id)..' has been rehabilitated!'
						Utilities:Print(msg, Utilities:GetPlayerColor(player.stats.id))
					end
				end
			end
		end
		return 1
	end

	-- Check whether it's time to vote for ally bots bonus scale.
	-- Should only work if there are bots in one and only one team with humans - wont't make sense to nurf ally bots again for both sides after picking the difficulty.
	function IsTimeToVoteForAllyBonusScale()
		local bots, humans = {[2]={},[3]={}}, {[2]={},[3]={}}
		local playerCount = PlayerResource:GetPlayerCount()
		-- since all humans should be in 1 team when this feature takes effect, safe to use any human's team.
		local allyTeam = 2
		for playerID = 0, playerCount - 1 do
			local player = PlayerResource:GetPlayer(playerID)
			if player then
				local team = PlayerResource:GetTeam(playerID)
				if PlayerResource:GetSteamID(playerID) == PlayerResource:GetSteamID(100) then
					table.insert(bots[team], player)
				elseif team >= 2 and team <= 3 then
					table.insert(humans[team], player)
					allyTeam = team
				else
					print('Cannot start voting for ally bonus. Invalid player team: '..team)
				end
			end
		end

		local isRadiantMixedTeam = #bots[2] > 0 and #humans[2] > 0
		local isDireMixedTeam = #bots[3] > 0 and #humans[3] > 0
		local isOnlyOneTeamMixed = Utilities:xor(isRadiantMixedTeam, isDireMixedTeam)

		Settings.allyScaleTeam = allyTeam

		return isOnlyOneTeamMixed
	end

	function Settings:LocaleSelectTimer()
		ctx.selectLocaleTimeElapsed = ctx.selectLocaleTimeElapsed + 1
		if not ctx.isSelectLocaleOpen then
			local msg = 'Current language/locale is: "'..ctx.Customize.Localization .. '". The host can select a language by typing one of: "en" for English, "zh" for 中文, "ru" for русский, and "ja" for 日本語'
			Utilities:Print(msg, MSG_GOOD)
			ctx.isSelectLocaleOpen = true
		end

		if ctx.selectLocale or ctx.selectLocaleTimeElapsed >= 6 then
			ctx.selectLocale = ctx.selectLocale or 'default'
			Utilities:Print('Language/locale selected: ' .. ctx.selectLocale, MSG_GOOD)
			Timers:RemoveTimer(ctx.localeTimerName)
			ctx.isSelectLocaleOpen = false
			Timers:CreateTimer(ctx.settingsTimerName, {endTime = 1, callback = Settings['DifficultySelectTimer']})
		end
		return 1
	end

	-- Periodically checks to see if settings have been chosen
	function Settings:DifficultySelectTimer()
		-- increment elapsed time
		ctx.votingTimeElapsed = ctx.votingTimeElapsed + 1
		-- If voting is closed, apply settings, remove timer
		if ctx.isVotingClosed then
			Timers:RemoveTimer(ctx.settingsTimerName)
			Settings:ApplyVoteSettings()
			return nil
		end
		-- If voting not yet open, display directions
		if not ctx.isVotingOpened and not ctx.isVotingClosed then
			local msg = ctx.Localization.Get('fret_diff_open')..tostring(ctx.DefaultDifficulty)
			Utilities:Print(msg, MSG_GOOD)
			msg = string.format(ctx.Localization.Get('fret_diff_vote_hint'), ctx.difficultyMax)
			Utilities:Print(msg, MSG_GOOD)
			ctx.isVotingOpened = true
		end

		local announcementList = ctx.Localization.Get('fretbots_wel_msgs')
		if ctx.numberAnnouncePrinted < #announcementList + 1 then
			if ctx.currentAnnouncePrintTime - ctx.lastAnnouncePrintedTime >= ctx.announcementGap then
				local msg = announcementList[ctx.numberAnnouncePrinted]
				if msg ~= nil then
					Utilities:Print(msg[2], msg[1])
				end
				ctx.numberAnnouncePrinted = ctx.numberAnnouncePrinted + 1
				ctx.lastAnnouncePrintedTime = ctx.currentAnnouncePrintTime
			end
			ctx.currentAnnouncePrintTime = ctx.currentAnnouncePrintTime + 1
		end

		-- set voting closed
		if ctx.numVotes >= ctx.maxVotes or Settings:ShouldCloseVoting() then
			ctx.isVotingClosed = true
		end
		-- run again in 1 second
		return 1
	end

	-- Determine winner of voting and applies settings (or applies default difficulty)
	function Settings:ApplyVoteSettings()
		if ctx.isVoteForAllyScale then
			local allyScale
			-- edge case: no one voted
			if #ctx.VotedDifficulties == 0 then
				allyScale = ctx.DefaultAllyScale
			-- otherwise, average the votes
			else
				local total = 0
				for _, value in ipairs(ctx.VotedDifficulties) do
					total = total + value
				end
				allyScale = total / #ctx.VotedDifficulties
				allyScale = Utilities:Round(allyScale, 3)
			end

			local msg = ctx.Localization.Get("fret_ally_scale_ended")..allyScale
			Debug:Print(msg)
			Utilities:Print(msg, MSG_GOOD)
			Settings.allyScale = allyScale

			ctx.Chat:SendHttpRequest('start', Utilities:GetPInfo(), StartCallback)
			return
		end

		local difficulty
		-- edge case: no one voted
		if #ctx.VotedDifficulties == 0 then
			difficulty = ctx.DefaultDifficulty
		-- otherwise, average the votes
		else
			local total = 0
			for _, value in ipairs(ctx.VotedDifficulties) do
				total = total + value
			end
			difficulty = total / #ctx.VotedDifficulties
			difficulty = Utilities:Round(difficulty, 1)
		end

		local msg = ctx.Localization.Get("fret_diff_selected")..difficulty
		Debug:Print(msg)
		Utilities:Print(msg, MSG_GOOD)
		Settings:Initialize(difficulty)
		Settings.difficulty = difficulty

		-- Vote again for ally bot difficulty scale.
		if ctx.Customize.Fretbots.Allow_To_Vote and IsTimeToVoteForAllyBonusScale() then
			ctx.isVoteForAllyScale = true
			ctx.isVotingClosed = false
			Settings.voteEndState = DOTA_GAMERULES_STATE_GAME_IN_PROGRESS
			Settings.voteEndTime = 30
			ctx.votingTimeElapsed = -1
			ctx.VotedDifficulties = {}
			ctx.numVotes = 0
			ctx.playerVoted = {}

			msg = ctx.Localization.Get('fret_ally_scale_open')..tostring(ctx.DefaultAllyScale)
			Utilities:Print(msg, MSG_WARNING)
			msg = string.format(ctx.Localization.Get('fret_ally_vote_hint'), ctx.allyScaleMax)
			Utilities:Print(msg, MSG_WARNING)

			Timers:CreateTimer(ctx.settingsTimerName, {endTime = 1, callback = Settings['DifficultySelectTimer']})
		else
			Settings.allyScale = ctx.DefaultAllyScale
			ctx.Chat:SendHttpRequest('start', Utilities:GetPInfo(), StartCallback)
		end
	end

	function StartCallback(resJsonObj)
		if resJsonObj.allowed_diff and resJsonObj.allowed_diff > 0 then
			local diffNum = tonumber(resJsonObj.allowed_diff)
			if diffNum < Settings.difficulty then
				print('Host is not allowed to host this difficulty level. Max allowed: '.. diffNum)
				Utilities:Print(string.format(ctx.Localization.Get('fret_default_diff_limit'), diffNum, diffNum, resJsonObj.needed_wins, Settings.difficulty, diffNum), MSG_WARNING)
				Settings.difficulty = diffNum
				Settings.difficultyScale = Settings:CalculateDifficultyScale(diffNum)
			end
		end

		ctx.Chat.StartCallback(resJsonObj)
	end

	-- Returns true if voting should close due to game state
	function Settings:ShouldCloseVoting()
		-- voting ends immediately if we reach voteEndState
		local state = GameRules:State_Get()
		if state > Settings.voteEndState then
			return true
		end
		if Settings.voteEndTime - ctx.votingTimeElapsed == 10 then
			if #ctx.VotedDifficulties <= 0 and (Settings.difficulty == ctx.DefaultDifficulty or not Settings.difficulty) and not ctx.isVoteForAllyScale then
				local msg = string.format(ctx.Localization.Get('fret_default_diff_hint'), ctx.DefaultDifficulty)
				Utilities:Print(msg, MSG_GOOD)
			end
		end

		-- Warn about impending closure if necessary
		Utilities:Warn(Settings.voteEndTime - ctx.votingTimeElapsed,
										Settings.voteWarnTimes,
										ctx.Localization.Get('fret_voting_ends'))
		-- Voting ends a set number of seconds after it begins
		if ctx.votingTimeElapsed >= Settings.voteEndTime then
			return true
		end
		return false
	end

	function Settings:DoLocaleVoteParse(playerID, text)
		if playerID == ctx.hostID and ctx.Localization.Supported(text) then
			Settings:ApplyLocale(text)
		end
	end

	function Settings:ApplyLocale(locale)
		ctx.selectLocale = locale
		ctx.Customize.Localization = locale
		Utilities:Print('Set localization to: ' .. locale, MSG_CONSOLE_GOOD)
		Utilities:UpdateCasterLocale()
	end

	-- Parses chat message for valid settings votes and handles them.
	function Settings:DoChatVoteParse(playerID, text)
		local min, max = 0, ctx.difficultyMax
		if ctx.isVoteForAllyScale then
			max = ctx.allyScaleMax
		end

		-- return if the player is not on a team
		if not Utilities:IsTeamPlayer(playerID) then return end
		-- if no vote from the player, check if he's voting for a difficulty
		if ctx.playerVoted[tostring(playerID)] == nil then
			-- If voted for difficulty, reflect that
			local difficulty = tonumber(text)
			if difficulty ~= nil then
				-- players can only vote once
				ctx.playerVoted[tostring(playerID)] = true
				-- coerce (if necessary)
				if difficulty > max then
					difficulty = max
				elseif difficulty < min then
					difficulty = min
				end
				difficulty = Utilities:Round(difficulty, 1)
				-- save voted value
				table.insert(ctx.VotedDifficulties, difficulty)
				-- increment number of votes
				ctx.numVotes = ctx.numVotes + 1
				-- let players know the vote counted
				if ctx.isVoteForAllyScale then
					local msg = string.format(ctx.Localization.Get('fret_vote_for_ally'), PlayerResource:GetPlayerName(playerID), tostring(difficulty))
					Utilities:Print(msg, Utilities:GetPlayerColor(playerID))
				else
					local msg = string.format(ctx.Localization.Get('fret_vote_for'), PlayerResource:GetPlayerName(playerID), tostring(difficulty))
					Utilities:Print(msg, Utilities:GetPlayerColor(playerID))
				end
			end
		end
	end

	-- this callback gets run once when game state enters DOTA_GAMERULES_STATE_HERO_SELECTION
	-- this prevents us from attempting to get the number of players before they have all loaded
	function Settings:InitializationTimer()
		-- Register settings vote timer and chat event monitor
		Debug:Print('Begining Settings Initialization.')
		Settings:RegisterChatEvent()
		Timers:CreateTimer(ctx.localeTimerName, {endTime = 1, callback = Settings['LocaleSelectTimer']})
	end

	function Settings:PostGameTimer()
		Timers:RemoveTimer(ctx.postGameTimerName)
		local mData = Utilities:GetMatchData(AllUnits)
		mData.cheated_list = ctx.cheatedList
		mData.fretbots = {
			difficulty = Settings.difficulty,
			ally_scale = Settings.allyScale,
			enabled_cheat = Settings.allowPlayersToCheat
		}
		Debug:Print(mData, 'Post Game Data')
		ctx.Chat:SendHttpRequest('end', mData, PostGameCallback)
		return 2
	end

	function PostGameCallback(resJsonObj)
		if resJsonObj.allowed_diff then
			if resJsonObj.allowed_diff > Settings.difficulty then
				Utilities:Print(string.format(ctx.Localization.Get('fret_new_diff'), resJsonObj.allowed_diff), MSG_WARNING)
			else
				-- Utilities:Print(string.format(ctx.Localization.Get('fret_no_new_diff'), resJsonObj.allowed_diff), MSG_WARNING)
			end
		end
	end

	function Settings:PostGameHandler()
		Debug:Print('Begining post game handling.')
		Timers:CreateTimer(ctx.postGameTimerName, {endTime = 2, callback = Settings['PostGameTimer']})
	end
end

return M
