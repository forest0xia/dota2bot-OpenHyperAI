local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local GankSquad = require(GetScriptDirectory() .. '/FunLib/roam/gank_squad')

local M = {}

function M.GetTargetEnemy(bot, state, unitName)
	for _, enemyHero in pairs(state.nInRangeEnemy)
	do
		if J.IsValidHero(enemyHero) and enemyHero:GetUnitName() == unitName then
			return enemyHero
		end
	end
	return nil
end

function M.MoveAwayFromTarget(bot, state, target, keepDistance)
	if J.IsValidHero(target) and GetUnitToUnitDistance(bot, target) < keepDistance then
		if GetUnitToLocationDistance(target, J.GetTeamFountain()) > GetUnitToLocationDistance(bot, J.GetTeamFountain()) then
			bot:Action_MoveToLocation(J.GetTeamFountain())
		else
			bot:Action_MoveToLocation(J.Utils.GetOffsetLocationTowardsTargetLocation(target:GetLocation(), bot:GetLocation(), keepDistance * 2))
		end
	end
end

function M.GeneralReactToStackedDebuff(bot, state, enemyHeroName)
	local enemy = M.GetTargetEnemy(bot, state, enemyHeroName)
	if enemy ~= nil then -- nil check is enough here
		if J.GetHP(bot) > 0.6 and not J.Utils.NumActionTypeInQueue(BOT_ACTION_TYPE_ATTACK) <= 2 then
			bot:ActionImmediate_Ping(enemy:GetLocation().x, enemy:GetLocation().y, true)
			bot:ActionQueue_AttackUnit(enemy, false)
		else
			local fountainLoc = J.GetTeamFountain()
			bot:Action_MoveToLocation(fountainLoc)
		end
	end
end

function M.ThinkGeneralRoaming(bot, state)
	-- Get out of fountain if in item mode
	if state.ShouldMoveOutsideFountain
	then
		bot:Action_AttackMove(J.Utils.GetOffsetLocationTowardsTargetLocation(J.GetTeamFountain(), J.GetEnemyFountain(), state.MoveOutsideFountainDistance))
		return
	end

	if state.shouldGoBackToFountain then
		if bot:HasModifier('modifier_fountain_aura_buff')
		   or (J.GetHP(bot) > 0.8 and J.GetMP(bot) > 0.7) then
			state.shouldGoBackToFountain = false
		end
	end

	if state.AnyUnitAffectedByChainFrost then
		J.Utils.SmartSpreadOut(bot, state.nChainFrostBounceDistance, state.nChainFrostBounceDistance, state.nInRangeEnemy, false)
		return
	end

	if state.HasPossibleWallOfReplicaAround then
		J.Utils.MoveBotSafely(bot)
		return
	end

	if state.ShouldBotsSpreadOut then
		J.Utils.SmartSpreadOut(bot, 450, 450, state.nInRangeEnemy, false)
		return
	end

	if bot:GetActiveMode() == BOT_MODE_ITEM
	and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_VERYHIGH
	and (state.botName == 'npc_dota_hero_lone_druid_bear' or bot:HasModifier('modifier_arc_warden_tempest_double') or J.IsMeepoClone(bot))
	then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_item_mask_of_madness_berserk") then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValid(botTarget) then
			if GetUnitToUnitDistance(bot, botTarget) > bot:GetAttackRange() + 200
			then
				bot:Action_MoveToLocation(botTarget:GetLocation())
				return
			else
				bot:Action_AttackUnit(botTarget, false)
				return
			end
		end
	end

	if J.GetModifierTime(bot, "modifier_flask_healing") >= 1 then
		if #bot:GetNearbyHeroes(1000, true, BOT_MODE_NONE) >= 1 and J.GetHP(bot) < 0.8 then
			bot:Action_MoveToLocation(J.GetTeamFountain())
			return
		end
	end

	if bot:HasModifier("modifier_skeleton_king_reincarnation_scepter_active") or bot:HasModifier("modifier_item_helm_of_the_undying_active") then
		local botTarget = J.GetProperTarget(bot)
		if J.IsValid(botTarget) then
			if GetUnitToUnitDistance(bot, botTarget) > bot:GetAttackRange() + 200
			then
				bot:Action_MoveToLocation(botTarget:GetLocation())
				return
			else
				bot:Action_AttackUnit(botTarget, false)
				return
			end
		end
	end

	if bot:HasModifier("modifier_nevermore_shadowraze_debuff") then
		M.MoveAwayFromTarget(bot, state, M.GetTargetEnemy(bot, state, "npc_dota_hero_nevermore"), 1350)
		return
	end

	if bot:HasModifier("modifier_razor_static_link_debuff") then
		M.MoveAwayFromTarget(bot, state, M.GetTargetEnemy(bot, state, "npc_dota_hero_razor"), 1200)
		return
	end

	if bot:HasModifier("modifier_primal_beast_trample") then
		M.MoveAwayFromTarget(bot, state, M.GetTargetEnemy(bot, state, "npc_dota_hero_primal_beast"), 1200)
		return
	end

	if state.botName == 'npc_dota_hero_lone_druid' then
		if J.GetHP(bot) < 0.65 or J.GetMP(bot) < 0.35 then
			bot:Action_MoveToLocation(J.GetTeamFountain()); return
		end
	end

	if bot:HasModifier("modifier_ursa_fury_swipes_damage_increase") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_monkey_king_quadruple_tap_counter") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_slark_essence_shift_debuff_counter") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_silencer_glaives_of_wisdom_debuff_counter") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_dazzle_poison_touch") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_maledict") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_viper_poison_attack_slow") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if J.GetModifierCount(bot, "modifier_huskar_burning_spear_debuff") >= 3 then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if J.GetModifierCount(bot, "modifier_batrider_sticky_napalm") >= 3 then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if bot:HasModifier("modifier_undying_tombstone_zombie_deathstrike_slow") then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if J.GetModifierCount(bot, "modifier_bristleback_quill_spray") >= 3 then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if state.trySeduce then
		state.allyTowers = bot:GetNearbyTowers(1600, false)
		if state.allyTowers[1] then
			local distanceFromFountain = GetUnitToLocationDistance(bot, J.GetTeamFountain())
			local towerFromFountain = GetUnitToLocationDistance(state.allyTowers[1], J.GetTeamFountain())
			local distanceToTower = GetUnitToUnitDistance(bot, state.allyTowers[1])
			if distanceFromFountain > towerFromFountain and distanceToTower > 300 then
				bot:Action_MoveToLocation(state.allyTowers[1]:GetLocation() + RandomVector(150))
			else
				bot:Action_MoveToLocation(J.GetTeamFountain())
			end
			return
		end
	end

	if state.shouldTempRetreat then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end

	if state.shouldGoBackToFountain then
		bot:Action_MoveToLocation(J.GetTeamFountain())
		return
	end
end

function M.ConsiderUseTango(bot, state)
	if bot:HasModifier('modifier_tango_heal') then return BOT_ACTION_DESIRE_NONE, nil end

	state.tangoDesire = 0
	state.tangoSlot = J.FindItemSlotNotInNonbackpack(bot, "item_tango")
	if state.tangoSlot < 0 then
		state.tangoSlot = J.FindItemSlotNotInNonbackpack(bot, "item_tango_single")
	end
	local tangoItem = state.tangoSlot >= 0 and bot:GetItemInSlot(state.tangoSlot) or nil
	if state.tangoSlot >= 0
	and tangoItem ~= nil
	and not J.IsItemInBackpackCooldown(bot, tangoItem)
	and bot:OriginalGetMaxHealth() - bot:OriginalGetHealth() > 250
	and J.GetHP(bot) < 0.6
	and not J.IsAttacking(bot)
	and not bot:WasRecentlyDamagedByAnyHero(2) then
		local trees = bot:GetNearbyTrees( 800 )
		local targetTree = trees[1]
		local nearEnemyList = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
		local nearestEnemy = nearEnemyList[1]
		local nearTowerList = bot:GetNearbyTowers( 1400, true )
		local nearestTower = nearTowerList[1]
		if targetTree ~= nil
		then
			local targetTreeLoc = GetTreeLocation( targetTree )
			if IsLocationVisible( targetTreeLoc )
				and IsLocationPassable( targetTreeLoc )
				-- and ( #nearEnemyList == 0 or not J.IsInRange( bot, nearestEnemy, 800 ) )
				and ( #nearEnemyList == 0 or GetUnitToLocationDistance( bot, targetTreeLoc ) * 1.6 < GetUnitToUnitDistance( bot, nearestEnemy ) )
				and ( #nearTowerList == 0 or GetUnitToLocationDistance( nearestTower, targetTreeLoc ) > 920 )
			then
				return BOT_ACTION_DESIRE_HIGH, targetTree
			end
		end
	end
	return BOT_ACTION_DESIRE_NONE
end

-- Just for TP. Too much back and forth when "forcing" them try to walk to fountain; <- not reliable and misses farm.
function M.ConsiderWaitInBaseToHeal(bot, state)
	local ProphetTP = nil
	if state.botName == 'npc_dota_hero_furion'
	then
		ProphetTP = bot:GetAbilityByName('furion_teleportation')
	end

	if not J.IsInLaningPhase()
	and not (J.IsFarming(bot) and J.IsAttacking(bot))
	and state.nInRangeEnemy ~= nil and #state.nInRangeEnemy == 0
	and GetUnitToUnitDistance(bot, GetAncient(GetOpposingTeam())) > 2400
	and (  (state.TPScroll ~= nil and state.TPScroll:IsFullyCastable())
		or (ProphetTP ~= nil and ProphetTP:IsTrained() and ProphetTP:IsFullyCastable()))
	then
		if (J.GetHP(bot) < 0.25
			and bot:GetHealthRegen() < 15
			and state.botName ~= 'npc_dota_hero_huskar'
			and state.botName ~= 'npc_dota_hero_slark'
			and state.botName ~= 'npc_dota_hero_necrolyte'
			and not bot:HasModifier('modifier_tango_heal')
			and not bot:HasModifier('modifier_flask_healing')
			and not bot:HasModifier('modifier_alchemist_chemical_rage')
			and not bot:HasModifier('modifier_arc_warden_tempest_double')
			and not bot:HasModifier('modifier_juggernaut_healing_ward_heal')
			and not bot:HasModifier('modifier_oracle_purifying_flames')
			and not bot:HasModifier('modifier_warlock_fatal_bonds')
			and not bot:HasModifier('modifier_item_satanic_unholy')
			and not bot:HasModifier('modifier_item_spirit_vessel_heal')
			and not bot:HasModifier('modifier_item_urn_heal'))
		or (((J.IsCore(bot) and J.GetMP(bot) < 0.25 and (J.GetHP(bot) < 0.75 and bot:GetHealthRegen() < 10))
				or ((not J.IsCore(bot) and J.GetMP(bot) < 0.25 and bot:GetHealthRegen() < 10)))
			and state.botName ~= 'npc_dota_hero_necrolyte'
			and not (J.IsPushing(bot) and #J.GetAlliesNearLoc(bot:GetLocation(), 900) >= 3))
		then
			state.ShouldWaitInBaseToHeal = true
			return true
		end
	end

	return false
end

function M.ConsiderHeroMoveOutsideFountain(bot, state)
	if DotaTime() < 0 then return false end
	if bot:DistanceFromFountain() > state.MoveOutsideFountainDistance then return false end

	if ((bot:HasModifier('modifier_fountain_aura_buff') -- in fountain with high hp
		and J.GetHP(bot) > 0.95)
	and (state.botName == 'npc_dota_hero_huskar' -- is huskar (ignore mana)
		or (bot:GetActiveMode() == BOT_MODE_ITEM -- is stuck in item mode
			and J.GetMP(bot) > 0.95)))
	then
		return true
	end
	if bot:GetActiveMode() == BOT_MODE_ITEM then
		for _, droppedItem in pairs(GetDroppedItemList()) do
			if droppedItem ~= nil
			and GetUnitToLocationDistance(bot, droppedItem.location) < 1200
			then
				local iName = droppedItem.item:GetName()
				if not (iName == 'item_aegis'
				or iName == 'item_rapier'
				or iName == 'item_cheese'
				or iName == 'item_gem')
				then
					return true
				end
			end
		end
	end

	return false
end

function M.CanBeAffectedByChainFrost(bot, state)
	if bot:HasModifier("modifier_black_king_bar_immune") or bot:IsMagicImmune() then
		return false
	end
	local searchRange = state.nChainFrostBounceDistance
	if J.HasEnemyIceSpireNearby(bot, searchRange) then return true end
	if bot:HasModifier('modifier_lich_chainfrost_slow') then
		local allyCreeps = bot:GetNearbyCreeps(searchRange, false)
		if #allyCreeps > 0 then return true end
		local allyHeores = bot:GetNearbyHeroes(searchRange, false, BOT_MODE_NONE)
		if #allyHeores > 1 then return true end
	end
	return J.AnyAllyAffectedByChainFrost(bot, searchRange)
end

function M.ConsiderGeneralRoamingInConditions(bot, state)
	if J.GetHP(bot) < 0.35 then
		return BOT_ACTION_DESIRE_NONE
	end

	-- if not state.botTarget then
	-- 	state.botTarget = J.GetAttackableWeakestUnit( bot, 1500, true, true )
	-- 	bot:SetTarget( state.botTarget )
	-- end

	if bot:HasModifier("modifier_item_mask_of_madness_berserk")
	and not J.IsPushing(bot)
	and not J.IsDefending(bot)
	and not J.IsRetreating(bot) then
		if J.IsValidHero(state.botTarget) and J.GetHP(bot) > 0.3 then
			return BOT_ACTION_DESIRE_ABSOLUTE
		end
	end

	if J.GetModifierTime(bot, "modifier_flask_healing") >= 1.5 then
		if #state.nInCloseRangeEnemy >= 1 and J.GetHP(bot) < 0.8 then
			return BOT_ACTION_DESIRE_ABSOLUTE
		end
	end

	if bot:HasModifier("modifier_skeleton_king_reincarnation_scepter_active") or bot:HasModifier("modifier_item_helm_of_the_undying_active") then
		if not J.IsValidHero(state.botTarget) then
			state.botTarget = J.GetAttackableWeakestUnit( bot, 1600, true, true )
		end
		if J.IsValidHero(state.botTarget) then
			bot:SetTarget( state.botTarget )
			return BOT_ACTION_DESIRE_ABSOLUTE * 2
		end
	end

	if bot:HasModifier("modifier_razor_static_link_debuff") then
		local staticLinkDebuffStack = J.GetModifierCount( bot, "modifier_razor_static_link_debuff" )
		if staticLinkDebuffStack > state.lastStaticLinkDebuffStack then
			local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_razor")
			if enemy ~= nil and J.GetHP(bot) - 0.2 < J.GetHP(enemy) and GetUnitToUnitDistance(bot, enemy) <= 850 then
				return BOT_ACTION_DESIRE_ABSOLUTE * 1.1
			end
		end
	end

	if bot:HasModifier("modifier_bloodseeker_rupture") then
		if J.IsRunning(bot) and not J.IsAttacking(bot) then
			return 0.6
		end
		if not state.nInCloseRangeEnemy or #state.nInCloseRangeEnemy == 0 then
			return 0.7
		end
	end

	if state.botName == 'npc_dota_hero_lone_druid'
	and not bot:HasModifier("modifier_lone_druid_true_form") then
		if state.nInRangeEnemy and J.IsValidHero(state.nInRangeEnemy[1])
		and J.IsInRange(bot, state.nInRangeEnemy[1], math.max(bot:GetAttackRange(), state.nInRangeEnemy[1]:GetAttackRange()) - 250) then
			return 0.6
		end
	end

	local quillSparyStack = J.GetModifierCount(bot, "modifier_bristleback_quill_spray")
	if quillSparyStack >= 3 then -- 14s
		local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_bristleback")
		if enemy ~= nil
		and (#state.nInRangeEnemy >= #state.nInRangeAlly or enemy:GetLevel() >= bot:GetLevel())
		and J.GetHP(bot) < J.GetHP(enemy) + 0.2
		and GetUnitToUnitDistance(bot, enemy) <= 900
		and GetUnitToLocationDistance(bot, J.GetTeamFountain()) > 1000 then
			return RemapValClamped(quillSparyStack / J.GetHP(bot), 10, 50, BOT_ACTION_DESIRE_LOW, BOT_ACTION_DESIRE_ABSOLUTE)
		end
	end

	if bot:HasModifier("modifier_primal_beast_trample") then
		local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_primal_beast")
		local distanceToEnemy = GetUnitToUnitDistance(bot, enemy)
		if enemy ~= nil and J.GetHP(bot) - 0.2 < J.GetHP(enemy) and distanceToEnemy <= 500 and distanceToEnemy > 250 then
			return BOT_ACTION_DESIRE_ABSOLUTE
		end
	end

	state.AnyUnitAffectedByChainFrost = M.CanBeAffectedByChainFrost(bot, state)
	if state.AnyUnitAffectedByChainFrost then
		local hasLowHpEnemy = false
		for _, enemy in pairs(state.nInCloseRangeEnemy) do
			if J.Utils.IsValidHero(enemy)
			and not J.IsSuspiciousIllusion(enemy)
			and J.GetHP(enemy) < 0.2 then
				hasLowHpEnemy = true
			end
		end
		if not hasLowHpEnemy then
			local crowd = #state.nInCloseRangeAlly
			local hp = J.GetHP(bot)
			return Clamp(0.35 + 0.35 * (crowd >= 2 and 1 or 0) + 0.3 * (hp < 0.6 and 1 or 0), 0.35, 0.85)
			-- return RemapValClamped(hp, 0, 0.6, BOT_ACTION_DESIRE_NONE, 0.98)
		end
		state.AnyUnitAffectedByChainFrost = false
	end

	-- state.HasPossibleWallOfReplicaAround = J.Utils.HasPossibleWallOfReplicaAround(bot)
	-- if state.HasPossibleWallOfReplicaAround then
	-- 	local hasLowHpEnemy = false
	-- 	for _, enemy in pairs(state.nInCloseRangeEnemy) do
	-- 		if J.Utils.IsValidHero(enemy)
	-- 		and not J.IsSuspiciousIllusion(enemy)
	-- 		and J.GetHP(enemy) < 0.2 then
	-- 			hasLowHpEnemy = true
	-- 		end
	-- 	end
	-- 	if not hasLowHpEnemy then
	-- 		return BOT_ACTION_DESIRE_ABSOLUTE
	-- 	end
	-- end

	if bot:GetActiveMode() == BOT_MODE_ITEM
	and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_VERYHIGH
	and (state.botName == 'npc_dota_hero_lone_druid_bear' or bot:HasModifier('modifier_arc_warden_tempest_double') or J.IsMeepoClone(bot))
	then
		for _, droppedItem in pairs(GetDroppedItemList()) do
			if droppedItem ~= nil
			and droppedItem.item:GetName() == 'item_aegis'
			and GetUnitToLocationDistance(bot, droppedItem.location) < 300
			then
				return BOT_ACTION_DESIRE_ABSOLUTE
			end
		end
	end

	-- 留一个bot抵御超级兵 看家
	-- if J.GetHP(GetAncient(bot:GetTeam())) < 0.99 then

	-- end

	-- Avoid hijacking active tower pushes / attack intervals with 0.91 spread-out oscillation
	local now = DotaTime()
	local isBotTryingHardToAttack = J.IsAttacking(bot)
		or (bot:GetActiveMode() == BOT_MODE_ATTACK and bot:GetActiveModeDesire() > 0.7)
		or (J.IsPushing(bot) and #(state.nInRangeEnemy or {}) == 0)
	local rawSpread = (not isBotTryingHardToAttack) and (#(state.nInRangeEnemy or {}) >= 1) and J.Utils.ShouldBotsSpreadOut(bot, 450)
	if rawSpread then
		state.fSpreadHoldUntil = now + 0.75
		state.ShouldBotsSpreadOut = true
		return 0.91
	elseif bot:GetActiveMode() == BOT_MODE_ROAM and now < state.fSpreadHoldUntil and #(state.nInRangeEnemy or {}) >= 1 then
		state.ShouldBotsSpreadOut = true
		return 0.91
	else
		state.ShouldBotsSpreadOut = false
	end

	if J.IsInLaningPhase() then

		-- 状态不好 回泉水补给
		if not bot:WasRecentlyDamagedByAnyHero(1.5)
		and not J.HasHealingItem(bot)
		and state.botName ~= 'npc_dota_hero_huskar'
		and (
			(state.shouldGoBackToFountain and not GankSquad.IsInHealthyState(bot, state))
			or (J.GetHP(bot) < 0.22 or (J.GetHP(bot) < 0.3 and J.GetMP(bot) < 0.22))
		) then
			state.shouldGoBackToFountain = true
			return BOT_ACTION_DESIRE_ABSOLUTE * 1.5
		end

		local razeStacks = J.GetModifierCount(bot, "modifier_nevermore_shadowraze_debuff")
		if razeStacks >= 2 then -- 7s
			local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_nevermore")
			local botHp = J.GetHP(bot)
			if enemy ~= nil and botHp < J.GetHP(enemy)
			and (botHp < 0.55 or (razeStacks >= 3 and botHp < 0.75))
			and GetUnitToUnitDistance(bot, enemy) <= 850 then
				return BOT_ACTION_DESIRE_VERYHIGH * 1.2
			end
		end

		if J.GetModifierCount(bot, "modifier_monkey_king_quadruple_tap_counter") >= 2 then -- 7 - 10s
			local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_monkey_king")
			if enemy ~= nil and J.GetHP(bot) < J.GetHP(enemy) and GetUnitToUnitDistance(bot, enemy) <= enemy:GetAttackRange() * 3 then
				return BOT_ACTION_DESIRE_VERYHIGH * 1.2
			end
		end

		if J.GetModifierCount(bot, "modifier_viper_poison_attack_slow") >= 2 then -- 4s
			local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_viper")
			if enemy ~= nil and J.GetHP(bot) < J.GetHP(enemy) and GetUnitToUnitDistance(bot, enemy) <= enemy:GetAttackRange() * 2 then
				return BOT_ACTION_DESIRE_VERYHIGH * 1.2
			end
		end

		if J.GetModifierCount(bot, "modifier_huskar_burning_spear_debuff") >= 3 then -- 9s
			local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_huskar")
			if enemy ~= nil and J.GetHP(bot) < J.GetHP(enemy) + 0.2 and GetUnitToUnitDistance(bot, enemy) <= enemy:GetAttackRange() * 2 then
				return BOT_ACTION_DESIRE_VERYHIGH * 1.2
			end
		end

		if J.GetModifierCount(bot, "modifier_batrider_sticky_napalm") >= 3 then -- 6s
			local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_batrider")
			if enemy ~= nil and J.GetHP(bot) < J.GetHP(enemy) + 0.2 and GetUnitToUnitDistance(bot, enemy) <= enemy:GetAttackRange() * 3 then
				return BOT_ACTION_DESIRE_VERYHIGH * 1.2
			end
		end

		if bot:HasModifier("modifier_undying_tombstone_zombie_deathstrike_slow") then
			state.cachedTombstoneZombieSlowState = DotaTime()
			if J.IsValidTarget(state.botTarget) and not J.Utils.IsUnitWithName(state.botTarget, "tombstone") then
				local enemy = J.FindEnemyUnit("tombstone")
				if not enemy then
					enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_undying")
				end
				if J.GetHP(bot) < 0.8
				and ((J.IsValid(enemy) and GetUnitToUnitDistance(enemy, bot) < 1200) or (DotaTime() - state.cachedTombstoneZombieSlowState < 3))
				and J.IsValidHero(state.nInRangeEnemy[1]) and J.GetHP(state.nInRangeEnemy[1]) > 0.35 then
					return BOT_ACTION_DESIRE_VERYHIGH * 1.2
				end
			end
		end

		-- long duration debuff
		if not J.WeAreStronger(bot, 1200) then
			if J.GetModifierCount(bot, "modifier_slark_essence_shift_debuff_counter") >= 2 then -- 20 - 80s
				local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_slark")
				if enemy ~= nil and J.GetHP(bot) < J.GetHP(enemy) + 0.1 and GetUnitToUnitDistance(bot, enemy) <= 750 then
					return BOT_ACTION_DESIRE_ABSOLUTE * 1.1
				end
			end

			if J.GetModifierCount(bot, "modifier_silencer_glaives_of_wisdom_debuff_counter") >= 2 then -- 20 - 35s
				local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_silencer")
				if enemy ~= nil and J.GetHP(bot) < 0.5 and J.GetHP(bot) < J.GetHP(enemy) + 0.1 and GetUnitToUnitDistance(bot, enemy) <= enemy:GetAttackRange() * 2.5 then
					return BOT_ACTION_DESIRE_HIGH
				end
			end

			if J.GetModifierCount(bot, "modifier_ursa_fury_swipes_damage_increase") >= 2 then -- 8 - 20s
				local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_ursa")
				if enemy ~= nil and J.GetHP(bot) < J.GetHP(enemy) + 0.1 and GetUnitToUnitDistance(bot, enemy) <= 450 then
					return BOT_ACTION_DESIRE_VERYHIGH
				end
			end

			if bot:HasModifier("modifier_dazzle_poison_touch") then -- 5s - forever
				local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_dazzle")
				if enemy ~= nil and J.GetHP(bot) < 0.6 and J.GetHP(bot) < J.GetHP(enemy) + 0.1 and GetUnitToUnitDistance(bot, enemy) <= enemy:GetAttackRange() * 2 then
					return BOT_ACTION_DESIRE_VERYHIGH
				end
			end

			if bot:HasModifier("modifier_maledict") then -- 5s - forever
				local enemy = M.GetTargetEnemy(bot, state, "npc_dota_hero_witch_doctor")
				if enemy ~= nil and J.GetHP(bot) < 0.6 and J.GetHP(bot) < J.GetHP(enemy) + 0.1 and GetUnitToUnitDistance(bot, enemy) <= enemy:GetAttackRange() * 2 then
					return BOT_ACTION_DESIRE_VERYHIGH * 1.2
				end
			end
		end

		-- 尝试勾引 (include BOT_MODE_ROAM self-exemption + hysteresis so desire doesn't self-cancel every 0.25s!)
		if #state.nInRangeEnemy >= 1
		and #state.allyTowers >= 1
		and GetUnitToUnitDistance(state.allyTowers[1], bot) < 1600
		and (bot:GetActiveMode() == BOT_MODE_ROAM or bot:GetActiveModeDesire() < 0.85)
		and #state.nInRangeAlly <= #state.nInRangeEnemy then
			local foundSeduce = false
			for _, enemy in pairs(state.nInRangeEnemy) do
				if J.Utils.IsValidHero(enemy) then
					if enemy:IsFacingLocation(bot:GetLocation(), 45)
					and J.IsInRange(bot, enemy, enemy:GetAttackRange() * 1.5 + 550)
					and J.GetHP(enemy) > J.GetHP(bot) - 0.15
					and bot:WasRecentlyDamagedByAnyHero(5)
					and J.GetHP(bot) < 0.75 and J.GetHP(bot) > 0.3 -- don't block real retreat action
					then
						foundSeduce = true
						break
					end
				end
			end
			if foundSeduce then
				state.fSeduceHoldUntil = now + 0.90
				state.trySeduce = true
				return 0.86
			elseif bot:GetActiveMode() == BOT_MODE_ROAM and now < state.fSeduceHoldUntil and J.GetHP(bot) > 0.3 then
				state.trySeduce = true
				return 0.84
			end
		end
	end

	if not J.CanNotUseAction(bot) and bot:WasRecentlyDamagedByTower(0.2) then
		if #state.nInCloseRangeAlly >= 2 and J.GetHP(state.nInCloseRangeAlly[2]) > J.GetHP(bot) then
			bot:Action_AttackUnit(state.nInCloseRangeAlly[2], true)
		else
			local allyCreeps = bot:GetNearbyCreeps(1000, false)
			if #allyCreeps >= 1 and J.IsValid(allyCreeps[1]) and string.find(allyCreeps[1]:GetUnitName(), 'npc_dota_creep_') then
				bot:Action_AttackUnit(allyCreeps[1], true)
			end
		end
	end

	-- local actualGankingDesire = GankSquad.ActualGankDesire(bot, state)
	-- if actualGankingDesire > 0 then
	-- 	state.lastGankDecisionTime = DotaTime()
	-- 	return actualGankingDesire
	-- end
	return BOT_ACTION_DESIRE_NONE
end

return M
