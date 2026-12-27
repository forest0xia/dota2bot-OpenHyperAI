local M = {}

function M.Attach(Settings, ctx)
	function Settings:CalculateDifficultyScale(difficulty)
		-- no argument implies default, do nothing
		if difficulty == nil then return nil end
		-- Adjust bot skill values by the difficulty value
		local difficultyScale = 1 + ((difficulty - 5) / ctx.diffMaxDenominator)
		-- increase diff scale for diffculty > 5.
		if difficulty >= 5 and difficulty < ctx.diffMaxDenominator then
			difficultyScale = 1 + ((difficulty - 3.2) / ctx.diffMaxDenominator)
		elseif difficulty >= ctx.diffMaxDenominator then
			difficultyScale = 1 + (difficulty / ctx.diffMaxDenominator)
		end
		difficultyScale = Utilities:Round(difficultyScale, 2)
		return difficultyScale
	end

	-- Sets difficulty value
	function Settings:Initialize(difficulty)
		Settings.difficultyScale = Settings:CalculateDifficultyScale(difficulty)
		-- Print
		local msg = 'Difficulty Scale: '..Settings.difficultyScale
		Debug:Print(msg)
		-- Utilities:Print(msg, MSG_GOOD) -- scale value vs difficulty they voted can confuse players.
		-- Set Flag
		Flags.isSettingsFinalized = true
	end

	-- Asserts a difficulty level
	function Settings:DoSetDifficultyCommand(tokens)
		-- tokens[2] will contain the difficulty
		local difficultyName = tokens[2]
		local difficulty = {}
		-- check if it's valid
		local isValid = false
		for key, value in pairs(Difficulties) do
			if value.name == difficultyName then
				isValid = true
				difficulty = value
			end
		end
		if isValid then
			local msg ='Assigning difficulty: '..tostring(difficultyName)
			Utilities:Print(msg, difficulty.color)
			Utilities:DeepCopy(difficulty, Settings)
		else
			local msg = tostring(difficulty)..' is not a valid difficulty.'
			Utilities:Print(msg, MSG_CONSOLE_GOOD)
		end
	end

	-- Toggles Dynamic difficulty
	function Settings:DoDDToggleCommand()
		DynamicDifficulty:Toggle()
		local msg ='Dynamic Difficulty Enable Toggled: '..
								tostring(Settings.dynamicDifficulty.enabled)
		Utilities:Print(msg, MSG_CONSOLE_GOOD)
	end

	-- Enables Dynamic difficulty
	function Settings:DoDDEnableCommand(tokens)
		Settings.dynamicDifficulty.enabled = true
		local msg ='Dynamic Difficulty Enabled.'
		-- check for additional settings commands
		if tokens[2] ~= nil then
			local number = tonumber(tokens[2])
			if number ~= nil then
				-- Assign threshold
				Settings.dynamicDifficulty.gpm.advantageThreshold = number
				Settings.dynamicDifficulty.xpm.advantageThreshold = number
				msg = msg..' advantageThreshold set to '..tokens[2]..'. '
			end
		end
		-- check for additional settings commands
		if tokens[3] ~= nil then
			local number = tonumber(tokens[3])
			if number ~= nil then
				-- Assign incrementEvery
				Settings.dynamicDifficulty.gpm.incrementEvery = number
				Settings.dynamicDifficulty.xpm.incrementEvery = number
				msg = msg..' incrementEvery set to '..tokens[3]..'. '
			end
		end
		Utilities:Print(msg, MSG_CONSOLE_GOOD)
	end

	-- Resets Dynamic difficulty (GPM/XPM to default)
	function Settings:DoDDResetCommand()
		DynamicDifficulty:Reset()
		Settings.dynamicDifficulty.enabled = false
		local msg ='Dynamic Difficulty Reset and Disabled. Default Bonus Offsets Restored:'..
								' GPM: '..Settings.gpm.offset..
								' XPM: '..Settings.xpm.offset
		Utilities:Print(msg, MSG_CONSOLE_GOOD)
	end

	-- Suspends Dynamic difficulty
	function Settings:DoDDSuspendCommand()
		DynamicDifficulty:Suspend()
		local msg ='Dynamic Difficulty Suspended. Current Bonus Offsets:'..
								' GPM: '..Settings.gpm.offset..
								' XPM: '..Settings.xpm.offset
		Utilities:Print(msg, MSG_CONSOLE_GOOD)
	end

	-- Executes the 'get' command
	function Settings:DoGetCommand(tokens)
		-- tokens[2] will be the target object string
		local target = Settings:GetObject(tokens[2])
		if target ~= nil then
			Utilities:TableToChat(target, MSG_CONSOLE_GOOD)
		end
	end

	-- Executes the 'set' command
	function Settings:DoSetCommand(tokens)
		-- tokens[2] will be the target object string
		if tokens[2] == nil then
			Utilities:Print('Set requires a target object argument.', MSG_CONSOLE_BAD)
			return
		end
		local stringTarget = tokens[2]
		if stringTarget == 'diff' then
			stringTarget = 'difficulty'
		end
		local target = Settings:GetObject(stringTarget)
		if target == nil then
			Utilities:Print('Set requires a target object argument.', MSG_CONSOLE_BAD)
			return
		end
		-- tokens[3] is target value
		if tokens[3] == nil then
			Utilities:Print('Set requires a value argument.', MSG_CONSOLE_BAD)
			return
		end
		local value = Utilities:TableFromString(tokens[3])
		if value == nil then
			Utilities:Print('Invalid value for set command.', MSG_CONSOLE_BAD)
			return
		end
		if Settings:IsValidSet(target, value) then
			-- tables
			if type(value) == 'table' then
				Utilities:DeepCopy(value, target)
				Utilities:Print('Set `'..stringTarget..'` successfully: '..
												Utilities:Inspect(value), MSG_CONSOLE_GOOD)
			-- Otherwise a literal
			else
				if Settings:SetValue(stringTarget, value) then
					Utilities:Print('Set `'..stringTarget..'` successfully: '..
												tostring(value), MSG_CONSOLE_GOOD)
				else
					Utilities:Print('Unable to set '..stringTarget..'.', MSG_CONSOLE_BAD)
				end
			end
		else
			Utilities:Print('Invalid value for set command.', MSG_CONSOLE_BAD)
			return
		end
	end

	-- Executes the 'nudge' command
	function Settings:DoNudgeCommand(tokens)
		-- All sorts of testing!
		-- tokens[2] will be the target object string
		if tokens[2] == nil then
			Utilities:Print('Nudge requires a target object argument.', MSG_CONSOLE_BAD)
			return
		end
		local stringTarget = tokens[2]
		local target = Settings:GetObject(stringTarget)
		if target == nil then
			Utilities:Print('Nudge requires a target object argument.', MSG_CONSOLE_BAD)
			return
		end
		if type(target) ~= 'table' and type(target) ~= 'number'then
			Utilities:Print('Nudge targets must be tables or numbers.', MSG_CONSOLE_BAD)
			return
		end
		-- tokens[3] is target value
		if tokens[3] == nil then
			Utilities:Print('Nudge requires a value argument.', MSG_CONSOLE_BAD)
			return
		end
		local value = Utilities:TableFromString(tokens[3])
		if value == nil then
			Utilities:Print('Invalid value for nudge command.', MSG_CONSOLE_BAD)
			return
		end
		if type(value) ~= 'number' then
			Utilities:Print('Nudge values must be numbers', MSG_CONSOLE_BAD)
			return
		end
		-- Ok, we think we can apply this
		-- Nudge simply adds the value to each value of a table (or directly to a number)
		if type(target) == 'table' then
			-- create offset table values
			local valTable = {}
			for _, val in ipairs(target) do
				table.insert(valTable, val + value)
			end
			Utilities:DeepCopy(valTable, target)
			Utilities:Print(stringTarget..' nudged successfully: '..
										Utilities:Inspect(target), MSG_CONSOLE_GOOD)
		else
			local val = target + value
			Settings:SetValue(stringTarget, val)
			Utilities:Print(stringTarget..' nudged successfully: '..
										val, MSG_CONSOLE_GOOD)
		end
	end

	-- returns true if target and value share the same properties, e.g.
	-- both are a literal, or a table of literals with the same number
	-- of entries
	function Settings:IsValidSet(target, value)
		if type(target) == 'number' and type(value) == 'number' then
			return true
		end
		if type(target) == 'string' and type(value) == 'string' then
			return true
		end
		if type(target) == 'boolean' and type(value) == 'boolean' then
			return true
		end
		-- tables are a little harder
		if type(target) == 'table' and type(value) == 'table' then
			-- number mismatch is a fail
			if #target ~= #value then
				return false
			end
			local isGood = true
			-- iterate over values inside then
			for key, val in pairs(target) do
				if value[key] == nil then
					return false
				end
				-- if value is another table, recurse
				if type(value) == 'table' then
					isGood = isGood and Settings:IsValidSet(target[key], value[key])
				else
					isGood = isGood and type(value[key]) == type(target[key])
				end
			end
			return isGood
		end
		return false
	end

	-- Parses chat text and converts to a Settings object
	-- Since Settings is deeply nested, if I were to chat
	-- 'gpm' and look up Settings[gpm], that would work, but
	-- if I wanted gpm.Clamp, Settings[gpm.Clamp] fails.
	function Settings:GetObject(objectText)
		local tokens = Utilities:Tokenize(objectText, '.')
		-- Just in case
		if tokens == nil then return end
		-- drill to target object
		local currentObject = Settings
		for _, token in ipairs(tokens) do
			currentObject = currentObject[token]
			-- drop out if it doesn't exist
			if currentObject == nil then
				return
			end
		end
		return currentObject
	end

	-- Sets the value of a non-table Settings entry
	function Settings:SetValue(objectText, value)
		local tokens = Utilities:Tokenize(objectText, '.')
		-- Just in case
		if tokens == nil then return false end
		-- this is ugly
		if #tokens == 1 then
			Settings[tokens[1]] = value
			if tokens[1] == 'difficulty' then
				Settings.difficulty = value
				Settings.difficultyScale = Settings:CalculateDifficultyScale(value)
				NeutralItems:InitializeFindTimings()
				print('New difficulty: ' .. tostring(Settings.difficulty) .. '. New difficultyScale: ' .. tostring(Settings.difficultyScale))
			end
		elseif #tokens == 2 then
			Settings[tokens[1]][tokens[2]] = value
		elseif #tokens == 3 then
			Settings[tokens[1]][tokens[2]][tokens[3]] = value
		elseif #tokens == 4 then
			Settings[tokens[1]][tokens[2]][tokens[3]][tokens[4]] = value
		elseif #tokens == 5 then
			Settings[tokens[1]][tokens[2]][tokens[3]][tokens[4]][tokens[5]] = value
		elseif #tokens == 6 then
			Settings[tokens[1]][tokens[2]][tokens[3]][tokens[4]][tokens[5]][tokens[6]] = value
		else
			return false
		end
		return true
	end
end

return M
