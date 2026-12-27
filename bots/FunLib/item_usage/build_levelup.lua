-- Build loading, ARDM handle refresh, and ability level-up logic.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local GAMEMODE_ARDM = GAMEMODE_ARDM or 20

local M = {}

function M.Register( X, state )
	-- Reload BotBuild for the current hero+role (shared by ARDM swap and !pos swap)
	local function ReloadBotBuild(reason)
		local heroFile = string.gsub(state.botName, "npc_dota_", "")
		print("[Reload] "..reason.." for "..state.botName..", loading BotLib/"..heroFile)
		local ok, newBuild = pcall(dofile, GetScriptDirectory().."/BotLib/"..heroFile)
		if ok and newBuild ~= nil then
			state.BotBuild = newBuild
			state.bDeafaultAbilityHero = state.BotBuild['bDeafaultAbility']
			state.bDeafaultItemHero = state.BotBuild['bDeafaultItem']
			if newBuild['sSkillList'] ~= nil and #newBuild['sSkillList'] > 0 then
				local fullList = newBuild['sSkillList']

				-- Strip entries from the front that the bot has already learned.
				-- The bot may have leveled abilities in a different order (old role),
				-- so entries at the front of the new list may reference abilities that
				-- are already at max level or can't be upgraded further.
				local botLevel = state.bot:GetLevel()
				local nPointsSpent = botLevel - state.bot:GetAbilityPoints()
				-- Remove the first N entries where N = ability points already spent
				-- This aligns the list with the bot's current level progression
				local trimmed = {}
				for i = nPointsSpent + 1, #fullList do
					table.insert(trimmed, fullList[i])
				end

				if #trimmed > 0 then
					state.sAbilityLevelUpList = trimmed
				else
					-- All entries consumed, fall back to generic
					state.sAbilityLevelUpList = J.Utils.CombineTablesUnique(
						J.Skill.GetTalentList(state.bot), J.Skill.GetAbilityList(state.bot))
				end
				print("[Reload] Skill list: "..#state.sAbilityLevelUpList.." entries remaining (spent "..nPointsSpent.." points)")
			end
		else
			print("[Reload] dofile FAILED for "..heroFile..": "..tostring(newBuild))
		end
	end

	-- ARDM: Refresh the bot handle and detect stale hero instances.
	-- Returns true if this script instance should do NOTHING (stale hero from a past life).
	local function RefreshBotHandle()
		local isStale, freshBot, freshName = J.IsStaleARDMHero(state.bot, state.botName)
		if isStale then
			print("[ARDM] Stale ability script: this="..state.botName..", current="..freshName)
			return true
		end

		-- Update handle/name if changed (hero swapped in place)
		if freshName ~= state.botName then
			print("[ARDM] Hero swap detected: "..state.botName.." -> "..freshName)
			state.bot = freshBot
			state.botName = freshName
			state.bNeedARDMReload = true
		elseif freshBot ~= state.bot then
			state.bot = freshBot
		end

		-- Reload BotLib when hero changed and is alive (abilities initialized)
		if state.bNeedARDMReload and state.bot:IsAlive() then
			state.bNeedARDMReload = false
			local heroFile = string.gsub(state.botName, "npc_dota_", "")
			print("[ARDM] Loading BotLib/"..heroFile..".lua for "..state.botName)
			local ok, newBuild = pcall(dofile, GetScriptDirectory().."/BotLib/"..heroFile)
			if not ok then
				print("[ARDM] dofile FAILED for "..heroFile..": "..tostring(newBuild))
			end
			if ok and newBuild ~= nil and newBuild['sSkillList'] ~= nil and #newBuild['sSkillList'] > 0 then
				state.BotBuild = newBuild
				state.bDeafaultAbilityHero = state.BotBuild['bDeafaultAbility']
				state.bDeafaultItemHero = state.BotBuild['bDeafaultItem']
				state.sAbilityLevelUpList = state.BotBuild['sSkillList']
				print("[ARDM] Loaded BotLib for "..state.botName.." with "..#state.sAbilityLevelUpList.." skill entries, first: "..tostring(state.sAbilityLevelUpList[1]))
			else
				local abilityList = J.Skill.GetAbilityList(state.bot)
				local talentList = J.Skill.GetTalentList(state.bot)
				print("[ARDM] BotLib load failed or empty for "..state.botName..", abilities: "..#abilityList..", talents: "..#talentList)
				if #abilityList > 0 then
					state.BotBuild = nil
					state.bDeafaultAbilityHero = false
					state.bDeafaultItemHero = false
					state.sAbilityLevelUpList = J.Utils.CombineTablesUnique(talentList, abilityList)
					print("[ARDM] Using generic build for "..state.botName.." with "..#state.sAbilityLevelUpList.." entries")
				else
					print("[ARDM] Abilities not ready for "..state.botName..", retrying next frame")
					state.bNeedARDMReload = true
				end
			end
		elseif state.bNeedARDMReload and not state.bot:IsAlive() then
			print("[ARDM] Waiting for "..state.botName.." to respawn")
		end

		return false
	end

	local function AbilityLevelUpComplement()
		if GetGameState() ~= GAME_STATE_PRE_GAME
			and GetGameState() ~= GAME_STATE_GAME_IN_PROGRESS
		then
			return
		end

		if J.CanNotUseAbility(state.bot) then
			return
		end

		-- Detect position change from !pos command: reload BotBuild for new role
		local nCurrentPos = J.GetPosition(state.bot)
		if state.nLastKnownPosition == nil then
			state.nLastKnownPosition = nCurrentPos
		elseif nCurrentPos ~= state.nLastKnownPosition then
			print("[PosSwap] "..state.botName.." position changed: pos"..state.nLastKnownPosition.." -> pos"..nCurrentPos)
			state.nLastKnownPosition = nCurrentPos
			ReloadBotBuild("Position swap to pos"..nCurrentPos)
			-- Signal item purchase to also rebuild
			state.bot.needPurchaseRebuild = true
		end

		if state.bot:GetLevel() >= 30
			and state.botName == "npc_dota_hero_bloodseeker"
		then
			return
		end

		if DotaTime() < 15
		then
			state.bot.theRole = J.Role.GetCurrentSuitableRole( state.bot, state.botName )
		end

		local botLoc = state.bot:GetLocation()
		if state.bot:IsAlive()
			and DotaTime() > 90
			and state.bot:GetCurrentActionType() == BOT_ACTION_TYPE_MOVE_TO
			and not IsLocationPassable( botLoc )
		then
			if state.bot.stuckLoc == nil
			then
				state.bot.stuckLoc = botLoc
				state.bot.stuckTime = DotaTime()
			elseif state.bot.stuckLoc ~= botLoc
			then
				state.bot.stuckLoc = botLoc
				state.bot.stuckTime = DotaTime()
			end
		else
			state.bot.stuckTime = nil
			state.bot.stuckLoc = nil
		end

		if state.bot.needRefreshAbilitiesFor737 ~= nil and state.BotBuild ~= nil then
			state.sAbilityLevelUpList = state.BotBuild['sSkillList']
			if not state.bot.needRefreshAbilitiesFor737 then state.bot.needRefreshAbilitiesFor737 = nil end
		end

		local botLevel = state.bot:GetLevel()

		if GetGameMode() == GAMEMODE_ARDM and state.bot:GetAbilityPoints() > 0 then
			print("[ARDM] "..state.botName.." Lv"..botLevel.." has "..state.bot:GetAbilityPoints().." ability points, skill list has "..#state.sAbilityLevelUpList.." entries"
				..(#state.sAbilityLevelUpList > 0 and (", next: "..tostring(state.sAbilityLevelUpList[1])) or ""))
		end

		if #state.sAbilityLevelUpList >= 1
		and state.bot:GetAbilityPoints() > 0
		then
			if J.IsTryingtoUseAbility(state.bot) then return end
			local abilityName = state.sAbilityLevelUpList[1]

			-- Skip nil entries in skill list (can happen with broken talent mappings)
			if abilityName == nil then
				print("[WARN] Nil entry in sAbilityLevelUpList for "..state.botName..", removing")
				table.remove(state.sAbilityLevelUpList, 1)
				return
			end

			local abilityToLevelup = state.bot:GetAbilityByName( abilityName )

			-- ARDM: if the ability doesn't exist on this hero, the skill list may have been
			-- built when the hero was still sleeping/uninitialized. Try to rebuild it.
			if abilityToLevelup == nil and GetGameMode() == GAMEMODE_ARDM then
				local abilityList = J.Skill.GetAbilityList(state.bot)
				local talentList = J.Skill.GetTalentList(state.bot)
				if #abilityList >= 3 then
					print("[ARDM] Ability '"..abilityName.."' not found on "..state.botName..", rebuilding skill list (abilities: "..#abilityList..", talents: "..#talentList..")")
					state.sAbilityLevelUpList = J.Utils.CombineTablesUnique(talentList, abilityList)
					return -- retry with fresh list next frame
				else
					print("[ARDM] Abilities not ready for "..state.botName.." ("..#abilityList.."), waiting")
					return
				end
			end

			if abilityName == 'npc_dota_hero_kez'
			and (abilityToLevelup == nil or abilityToLevelup:IsHidden()) then
				return
			end

			-- Kez abilities
			if state.botName == 'npc_dota_hero_kez' then
				if state.bot.kez_mode == 'sai' then
					for i = 0, 6 do
						local hAbility = state.bot:GetAbilityInSlot(i)
						if hAbility ~= nil then
							local sAbilityName = hAbility:GetName()
							if state.sAbilityLevelUpList[1] == 'kez_echo_slash' and sAbilityName == 'kez_falcon_rush'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_falcon_rush'
							elseif state.sAbilityLevelUpList[1] == 'kez_grappling_claw' and sAbilityName == 'kez_talon_toss'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_talon_toss'
							elseif state.sAbilityLevelUpList[1] == 'kez_kazurai_katana' and sAbilityName == 'kez_shodo_sai'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_shodo_sai'
							elseif state.sAbilityLevelUpList[1] == 'kez_raptor_dance' and sAbilityName == 'kez_ravens_veil'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_ravens_veil'
							end
						end
					end
				else
					for i = 0, 6 do
						local hAbility = state.bot:GetAbilityInSlot(i)
						if hAbility ~= nil then
							local sAbilityName = hAbility:GetName()
							if state.sAbilityLevelUpList[1] == 'kez_falcon_rush' and sAbilityName == 'kez_echo_slash'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_echo_slash'
							elseif state.sAbilityLevelUpList[1] == 'kez_talon_toss' and sAbilityName == 'kez_grappling_claw'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_grappling_claw'
							elseif state.sAbilityLevelUpList[1] == 'kez_shodo_sai' and sAbilityName == 'kez_kazurai_katana'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_kazurai_katana'
							elseif state.sAbilityLevelUpList[1] == 'kez_ravens_veil' and sAbilityName == 'kez_raptor_dance'
							then
								abilityToLevelup = hAbility
								state.sAbilityLevelUpList[1] = 'kez_raptor_dance'
							end
						end
					end
				end
			end

			-- fix phoenix_fire_spirits can't upgrade bug.
			if abilityName == 'phoenix_fire_spirits' then
				local hLaunchSpirit = state.bot:GetAbilityByName('phoenix_launch_fire_spirit')
				if hLaunchSpirit ~= nil and not hLaunchSpirit:IsHidden() then
					return
				end
			end

			-- fix 'alchemist_unstable_concoction can't upgrade bug.
			if abilityName == 'alchemist_unstable_concoction' then
				local hConcThrow = state.bot:GetAbilityByName('alchemist_unstable_concoction_throw')
				if hConcThrow ~= nil and not hConcThrow:IsHidden() then
					return
				end
			end

			-- ARDM: ability doesn't exist on this hero — skip it
			if abilityToLevelup == nil then
				print("[ARDM] Ability "..abilityName.." not found on "..state.botName..", skipping")
				table.remove( state.sAbilityLevelUpList, 1 )
				return
			end

			if not abilityToLevelup:IsHidden()
			    and botLevel >= abilityToLevelup:GetHeroLevelRequiredToUpgrade()
				and abilityToLevelup:CanAbilityBeUpgraded()
				and abilityToLevelup:GetLevel() < abilityToLevelup:GetMaxLevel()
			then
				state.bot:ActionImmediate_LevelAbility(abilityToLevelup:GetName())
				table.remove( state.sAbilityLevelUpList, 1 )
			elseif abilityName == 'generic_hidden' then
				local nextAbility = state.sAbilityLevelUpList[2]
				print("[WARN] Level up ability "..abilityName.." for "..state.botName.." does not make sense. try to upgrade the next ability: "..tostring(nextAbility))
				table.remove( state.sAbilityLevelUpList, 1 )
				if nextAbility then
					state.bot:ActionImmediate_LevelAbility(nextAbility)
				end
			elseif not abilityToLevelup:IsHidden() and botLevel >= abilityToLevelup:GetHeroLevelRequiredToUpgrade() then
				-- still try it
				print("[WARN] Level up ability "..abilityName.." for "..state.botName.." may fail because it was called on ability that's not available or can't get upgraded anymore.")
				state.bot:ActionImmediate_LevelAbility(abilityName)
				table.remove( state.sAbilityLevelUpList, 1 )
			else
				print("[WARN] Skipped to level up ability "..abilityName.." for "..state.botName.." for this time because it may fail.")
				if botLevel > 25 then
					print("[WARN] Ignore ability "..abilityName.." for "..state.botName.." because it may always fail.")
					table.remove( state.sAbilityLevelUpList, 1 )
				end
			end
		end

		if botLevel > 25 and botLevel < 30 and state.bot:GetAbilityPoints() >= 1 and #state.sAbilityLevelUpList <= 3 then
			state.sAbilityLevelUpList = J.Utils.CombineTablesUnique(J.Skill.GetTalentList( state.bot ), J.Skill.GetAbilityList( state.bot ))
		end

		-- ARDM fallback: if skill list is empty but we still have points, rebuild from current abilities
		if GetGameMode() == GAMEMODE_ARDM and #state.sAbilityLevelUpList == 0 and state.bot:GetAbilityPoints() > 0 then
			print("[ARDM] Skill list exhausted for "..state.botName.." at Lv"..botLevel.." with "..state.bot:GetAbilityPoints().." points, rebuilding")
			state.sAbilityLevelUpList = J.Utils.CombineTablesUnique(J.Skill.GetTalentList(state.bot), J.Skill.GetAbilityList(state.bot))
		end
	end

	return {
		ReloadBotBuild = ReloadBotBuild,
		RefreshBotHandle = RefreshBotHandle,
		AbilityLevelUpComplement = AbilityLevelUpComplement,
	}
end

return M
