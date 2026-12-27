local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.TinkerWaitInBaseAndHeal(bot, state)
	if state.botName == 'npc_dota_hero_tinker'
	and bot.healInBase
	and GetUnitToLocationDistance(bot, J.GetTeamFountain()) < 500
	then
		return true
	end

	return false
end

function M.GetMortimerKissesTarget(bot, state)
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if J.IsValidHero(enemyHero)
		and J.IsInRange(bot, enemyHero, 3000 + (275 / 2))
		and J.CanCastOnNonMagicImmune(enemyHero)
		and not J.IsInRange(bot, enemyHero, 600)
		then
			if J.IsLocationInChrono(enemyHero:GetLocation())
			or J.IsLocationInBlackHole(enemyHero:GetLocation())
			then
				return enemyHero
			end
		end

		if J.IsValidHero(enemyHero)
		and J.IsInRange(bot, enemyHero, 3000 + (275 / 2))
		and J.CanCastOnNonMagicImmune(enemyHero)
		and not J.IsInRange(bot, enemyHero, 600)
		and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
		and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
		and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
		and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return enemyHero
		end
	end

	local nCreeps = bot:GetNearbyCreeps(1600, true)
	if J.IsValid(nCreeps[1])
	then
		return nCreeps[1]
	end

	return nil
end

------------------------------
-- Hero Channel/Kill/CC abilities
------------------------------
-- ConsiderHeroSpecificRoaming['npc_dota_hero_rubick'] = function (bot, state)
-- 	if bot:IsChanneling() or bot:IsUsingAbility() or bot:IsCastingAbility()
-- 	then
-- 		return BOT_MODE_DESIRE_ABSOLUTE
-- 	end
-- 	return BOT_MODE_DESIRE_NONE
-- end

function M.CheckHighPriorityChannelAbility(bot, state, abilityName)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName(abilityName) end;
	if state.cAbility:IsTrained() and (state.cAbility:IsInAbilityPhase() or bot:IsChanneling()) then
		return BOT_MODE_DESIRE_ABSOLUTE;
	end
	return BOT_MODE_DESIRE_NONE
end

local ConsiderHeroSpecificRoaming = {}
M.ConsiderHeroSpecificRoaming = ConsiderHeroSpecificRoaming

ConsiderHeroSpecificRoaming['npc_dota_hero_pugna'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "pugna_life_drain")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_drow_ranger'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "drow_ranger_multishot")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_shadow_shaman'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "shadow_shaman_shackles")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_clinkz'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "clinkz_burning_barrage")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_tiny'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "tiny_tree_channel")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_hoodwink'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("hoodwink_sharpshooter") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_hoodwink_sharpshooter_windup') then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
end

ConsiderHeroSpecificRoaming['npc_dota_hero_void_spirit'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("void_spirit_dissimilate") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier("modifier_void_spirit_dissimilate_phase")
		then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_elder_titan'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "elder_titan_echo_stomp")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_primal_beast'] = function (bot, state)
	state.cAbility = bot:GetAbilityByName("primal_beast_onslaught")
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_primal_beast_onslaught_windup') or bot:HasModifier('modifier_prevent_taunts') or bot:HasModifier('modifier_primal_beast_onslaught_movement_adjustable') then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end

	state.cAbility = bot:GetAbilityByName("primal_beast_trample")
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or (bot:HasModifier('modifier_primal_beast_trample') and J.GetHP(bot) > 0.3) then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end

	state.cAbility = bot:GetAbilityByName("primal_beast_pulverize")
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_primal_beast_pulverize_self') then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_batrider'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("batrider_flaming_lasso") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier("modifier_batrider_flaming_lasso_self")
		then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_enigma'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "enigma_black_hole")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_keeper_of_the_light'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("keeper_of_the_light_illuminate") end
	if state.cAbility:IsInAbilityPhase() or bot:IsChanneling() or bot:HasModifier('modifier_keeper_of_the_light_illuminate') then
		return BOT_MODE_DESIRE_ABSOLUTE
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_meepo'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "meepo_poof")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_monkey_king'] = function (bot, state)
	-- Protect Primal Spring channel
	state.cAbility = bot:GetAbilityByName("monkey_king_primal_spring")
	if state.cAbility ~= nil and state.cAbility:IsTrained() then
		if state.cAbility:IsInAbilityPhase() or bot:IsChanneling() then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end

	-- After landing from Tree Dance, hold position briefly to avoid
	-- erratic movement (tree_dance_status tracks the jump timing)
	if not bot:IsChanneling() and bot.tree_dance_status then
		local eta = bot.tree_dance_status.eta or 0
		local elapsed = DotaTime() - (bot.tree_dance_status.cast_time or 0)
		if elapsed > (3.0 + eta) and elapsed < (4.0 + eta) then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end

	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_nyx_assassin'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("nyx_assassin_vendetta") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_nyx_assassin_vendetta')
		then
			if bot.canVendettaKill
			then
				return BOT_MODE_DESIRE_ABSOLUTE
			end
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_pangolier'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("pangolier_gyroshell") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_pangolier_gyroshell')
		then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_phoenix'] = function (bot, state)
	state.cAbility = bot:GetAbilityByName("phoenix_supernova")
	if state.cAbility:IsTrained()
	then
		if bot:HasModifier('modifier_phoenix_supernova_hiding') then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end

	state.cAbility = bot:GetAbilityByName("phoenix_sun_ray")
	if state.cAbility:IsTrained()
	then
		if bot:HasModifier('modifier_phoenix_sun_ray')
		then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
end

ConsiderHeroSpecificRoaming['npc_dota_hero_puck'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("puck_phase_shift") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_puck_phase_shift') then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_ringmaster'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("ringmaster_tame_the_beasts") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier("modifier_ringmaster_tame_the_beasts") then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_snapfire'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("snapfire_mortimer_kisses") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_snapfire_mortimer_kisses') then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_spirit_breaker'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("spirit_breaker_charge_of_darkness") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:HasModifier('modifier_spirit_breaker_charge_of_darkness') then
			return BOT_MODE_DESIRE_ABSOLUTE * 1.2
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_windrunner'] = function (bot, state)
	return M.CheckHighPriorityChannelAbility(bot, state, "windrunner_powershot")
end

ConsiderHeroSpecificRoaming['npc_dota_hero_invoker'] = function (bot, state)
	if J.IsValid(state.botTarget)
	and GetUnitToUnitDistance(bot, state.botTarget) < bot:GetAttackRange() - 100
	and (state.botTarget:HasModifier("modifier_invoker_tornado") or state.botTarget:HasModifier("modifier_item_wind_waker")
		or state.botTarget:HasModifier("modifier_eul_cyclone") or state.botTarget:HasModifier("modifier_item_cyclone") or state.botTarget:IsInvulnerable())
	and (J.GetHP(state.botTarget) > 0.3 or J.GetHP(state.botTarget) > J.GetHP(bot)) then
		return BOT_MODE_DESIRE_ABSOLUTE * 0.96
	end
end

ConsiderHeroSpecificRoaming['npc_dota_hero_tinker'] = function (bot, state)
	if state.cAbility == nil then state.cAbility = bot:GetAbilityByName("tinker_rearm") end
	if state.cAbility:IsTrained()
	then
		if state.cAbility:IsInAbilityPhase() or bot:IsChanneling() or bot:HasModifier('modifier_tinker_rearm') then
			return BOT_MODE_DESIRE_ABSOLUTE
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_leshrac'] = function (bot, state)
	if bot:HasModifier("modifier_leshrac_diabolic_edict")
	then
		local DiabolicEdict = bot:GetAbilityByName('leshrac_diabolic_edict')
		if DiabolicEdict:IsTrained()
		then
			local nRadius = DiabolicEdict:GetSpecialValueInt('radius')
			if J.IsPushing(bot)
			then
				local nEnemyTowers = bot:GetNearbyTowers(1600, true)
				local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
				if nEnemyTowers ~= nil and #nEnemyTowers >= 1
				and J.IsValidBuilding(nEnemyTowers[1])
				and J.CanBeAttacked(nEnemyTowers[1])
				and not J.IsInRange(bot, nEnemyTowers[1], nRadius - 75)
				and nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps <= 2
				then
					state.EdictTowerTarget = nEnemyTowers[1]
					return BOT_MODE_DESIRE_VERYHIGH
				end
			end
		end
	end

	if bot:HasModifier("modifier_leshrac_pulse_nova")
	then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValidTarget(botTarget) and J.GetHP(bot) > J.GetHP(botTarget) then
			if GetUnitToUnitDistance(bot, botTarget) > 400
			then
				return BOT_MODE_DESIRE_VERYHIGH
			end
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_lone_druid_bear'] = function (bot, state)
	if J.IsTryingtoUseAbility(bot) then return BOT_MODE_DESIRE_NONE end

	local hero = J.Utils.GetLoneDruid(bot).hero
	local heroTarget = hero:GetAttackTarget()
	local hasUltimateScepter = J.Item.HasItem(bot, 'item_ultimate_scepter') or bot:HasModifier('modifier_item_ultimate_scepter_consumed')
	local distanceFromHero = GetUnitToUnitDistance(J.Utils.GetLoneDruid(bot).hero, bot)

	if J.IsValidHero(hero)
	and J.GetHP(bot) >= J.GetHP(hero) - 0.2 -- hp is higher or within 20% lower than hero.
	and J.GetHP(bot) > 0.25
	and not hasUltimateScepter
	then
		if distanceFromHero > state.BearAttackLimitDistance then
			return BOT_MODE_DESIRE_ABSOLUTE * 1.2
		end
		local avoidDangerous = (#bot:GetNearbyLaneCreeps(400, true) < 3 and #bot:GetNearbyTowers(800, true) == 0) or bot:GetLevel() >= 3
		if J.Utils.IsValidUnit(heroTarget)
		and distanceFromHero <= state.BearAttackLimitDistance
		and GetUnitToUnitDistance(hero, heroTarget) < state.BearAttackLimitDistance + 250
		and avoidDangerous
		then
			return BOT_MODE_DESIRE_ABSOLUTE * 1.2
		end

		local target = J.GetAttackableWeakestUnitFromList(hero, hero:GetNearbyHeroes(state.BearAttackLimitDistance + 250, true, BOT_MODE_NONE))
		if target ~= nil
		and avoidDangerous
		then
			return BOT_MODE_DESIRE_ABSOLUTE * 1.2
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_marci'] = function (bot, state)
	if bot:HasModifier("modifier_marci_unleash")
	then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValidTarget(botTarget) and J.GetHP(bot) > J.GetHP(botTarget) then
			if J.IsInTeamFight(bot, 1500) then
				return BOT_MODE_DESIRE_VERYHIGH
			end
			if J.IsGoingOnSomeone(bot) and #state.nInRangeEnemy >= 1 then
				return BOT_MODE_DESIRE_ABSOLUTE
			end
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_wisp'] = function (bot, state)
	if bot:HasModifier("modifier_wisp_tether") and DotaTime() > 60
	then
		if J.IsValid(bot.stateTetheredHero)
		and J.GetHP(bot) > 0.5
		and GetUnitToUnitDistance(bot, bot.stateTetheredHero) > state.TetherBreakDistance - 200 then
			return BOT_MODE_DESIRE_ABSOLUTE * 0.85
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_pudge'] = function (bot, state)
	local Rot = bot:GetAbilityByName('pudge_rot')
	if Rot ~= nil and Rot:GetToggleState() and J.WeAreStronger(bot, 1200)
	then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValidTarget(botTarget) and J.GetHP(bot) > J.GetHP(botTarget) then
			return BOT_MODE_DESIRE_ABSOLUTE * 0.85
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_muerta'] = function (bot, state)
	if bot:HasModifier("modifier_muerta_pierce_the_veil_buff")
	then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValidTarget(botTarget) and J.GetHP(bot) > 0.2 then
			if J.IsInTeamFight(bot, 1500) then
				return BOT_MODE_DESIRE_VERYHIGH
			end
			if J.IsGoingOnSomeone(bot) and #state.nInRangeEnemy >= 1 then
				return BOT_MODE_DESIRE_ABSOLUTE
			end
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_razor'] = function (bot, state)
	if bot:HasModifier("modifier_razor_static_link_buff")
	then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValidHero(botTarget) and J.GetHP(bot) > 0.3 and J.GetHP(bot) >= J.GetHP(botTarget) then
			if state.enemyTowers == nil or #state.enemyTowers == 0 or GetUnitToUnitDistance(bot, state.enemyTowers[1]) > 850 then
				return BOT_MODE_DESIRE_VERYHIGH
			end
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_faceless_void'] = function (bot, state)
	if bot:HasModifier("modifier_faceless_void_chronosphere")
	then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValidTarget(botTarget) and J.GetHP(bot) > 0.25
		and J.IsLocationInChrono(botTarget:GetLocation()) then
			return BOT_MODE_DESIRE_VERYHIGH
		end
	end
	return BOT_MODE_DESIRE_NONE
end

ConsiderHeroSpecificRoaming['npc_dota_hero_nevermore'] = function (bot, state)
	bot.invisUltCombo = false
	if J.Utils.IsTruelyInvisible(bot)
	and bot:GetAbilityByName("nevermore_requiem"):IsFullyCastable()
	then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValidHero(botTarget) and J.GetHP(bot) > 0.5 and J.GetHP(botTarget) > 0.5 and botTarget:GetHealth() > 800 then
			if state.enemyTowers == nil or #state.enemyTowers == 0 or GetUnitToUnitDistance(bot, state.enemyTowers[1]) > 850 then
				bot.invisUltCombo = true
				return BOT_MODE_DESIRE_VERYHIGH
			end
		end
	end
	return BOT_MODE_DESIRE_NONE
end

return M
