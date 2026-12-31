-- Core item usage tick orchestration, casting, and stash tracking.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )

local M = {}

function M.Register( X, state )
	local function ItemUsageComplement()

		X.SetStashItemTimeUpdate()

		if X.ConsiderCancelDangerousTP ~= nil and X.ConsiderCancelDangerousTP( state.bot ) then
			return BOT_ACTION_DESIRE_NONE
		end

		if not state.bot:IsAlive()
			or state.bot:IsMuted()
			or state.bot:IsHexed()
			or state.bot:IsStunned()
			or state.bot:IsChanneling()
			or state.bot:IsInvulnerable()
			or state.bot:IsUsingAbility()
			or state.bot:IsCastingAbility()
			or J.IsCommandRestricted( state.bot )
			or state.bot:NumQueuedActions() > 0
			or state.bot:HasModifier( 'modifier_teleporting' )
			or state.bot:HasModifier( 'modifier_doom_bringer_doom' )
			or state.bot:HasModifier( 'modifier_phantom_lancer_phantom_edge_boost' )
			or X.WillBreakInvisible( state.bot )
		then return	BOT_ACTION_DESIRE_NONE end

		state.hNearbyEnemyHeroList = J.GetNearbyHeroes(state.bot, 1000, true, BOT_MODE_NONE )
		state.hNearbyEnemyTowerList = state.bot:GetNearbyTowers( 888, true )
		state.botTarget = J.GetProperTarget( state.bot )
		state.nMode = state.bot:GetActiveMode()

		local aether = J.IsItemAvailable( "item_aether_lens" )
		if aether ~= nil then state.aetherRange = 200 else state.aetherRange = 0 end

		local nItemSlot = { 5, 4, 3, 2, 1, 0, 15, 16 }

		for _, nSlot in pairs( nItemSlot )
		do
			local hItem = state.bot:GetItemInSlot( nSlot )
			if J.CanCastAbility(hItem)
			then
				local sItemName = hItem:GetName()
				if	X.ConsiderItemDesire[sItemName] ~= nil
					and ( not X.IsItemInStash( sItemName ) or sItemName == 'item_horn_of_battle_greater' )
				then
					local nItemDesire, hItemTarget, sCastType, sMotive = X.ConsiderItemDesire[sItemName]( hItem )

					if nItemDesire > 0
					then
						if state.bDebugMode
							and sMotive ~= nil
						--	and J.Item.IsDebugItem( sItemName )
							and J.Item.IsSpecifiedItem( sItemName )
						then
							-- local sReportItemName = J.Chat.GetItemCnName( sItemName )
							J.SetReportMotive( state.bDebugMode, sItemName..'→'..sMotive )
						end

						X.SetUseItem( hItem, hItemTarget, sCastType )

						return nSlot + 1
					end
				end
			end
		end

		-- Backpack-usable drop items (7.42 Greater Horn of Battle)
		for _, nSlot in pairs( { 6, 7, 8 } )
		do
			local hItem = state.bot:GetItemInSlot( nSlot )
			if hItem ~= nil
				and hItem:GetName() == 'item_horn_of_battle_greater'
				and J.CanCastAbility( hItem )
				and X.ConsiderItemDesire['item_horn_of_battle_greater'] ~= nil
			then
				local nItemDesire, hItemTarget, sCastType, sMotive = X.ConsiderItemDesire['item_horn_of_battle_greater']( hItem )
				if nItemDesire > 0
				then
					X.SetUseItem( hItem, hItemTarget, sCastType )
					return nSlot + 1
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	function X.SetUseItem( hItem, hItemTarget, sCastType )

		if sCastType == 'none'
		then
			state.bot:Action_UseAbility( hItem )
			return
		elseif sCastType == 'unit' and type(hItemTarget) == 'table'
		then
			state.bot:Action_UseAbilityOnEntity( hItem, hItemTarget )
			return
		elseif sCastType == 'ground' or (hItemTarget and type(hItemTarget) ~= 'number' and type(hItemTarget) ~= 'table' and hItemTarget.x ~= nil) -- in case target is a location
		then
			state.bot:Action_UseAbilityOnLocation( hItem, hItemTarget )
			return
		elseif sCastType == 'tree'
		then
			state.bot:Action_UseAbilityOnTree( hItem, hItemTarget )
			return
		elseif sCastType == 'twice'
		then
			state.bot:Action_UseAbility( hItem )
			state.bot:ActionQueue_UseAbility( hItem )
			return
		end

	end

	function X.IsWithoutSpellShield( npcEnemy )

		return not npcEnemy:HasModifier( "modifier_item_sphere_target" )
				and not npcEnemy:HasModifier( "modifier_antimage_spell_shield" )
				and not npcEnemy:HasModifier( "modifier_item_lotus_orb_active" )

	end

	function X.SetStashItemTimeUpdate()

		local currentTime = DotaTime()
		local inShop = state.bot:DistanceFromFountain() == 0 or state.bot:DistanceFromSecretShop() == 0

		for i = 6, 8
		do
			local hItem = state.bot:GetItemInSlot( i )
			if hItem ~= nil
			then
				local iName = hItem:GetName()
				state.fLastStashItemTimeList[iName] = currentTime
				if not inShop then
					state.bot._bpItemReadyAt = state.bot._bpItemReadyAt or {}
					state.bot._bpNameReadyAt = state.bot._bpNameReadyAt or {}
					state.bot._bpItemReadyAt[hItem] = currentTime + 6.25
					if iName ~= nil then
						state.bot._bpNameReadyAt[iName] = currentTime + 6.25
					end
				end
			end
		end

		if currentTime > state.lastDeleteTime + 7.0
		then
			state.lastDeleteTime = currentTime
			for k, v in pairs( state.fLastStashItemTimeList )
			do
				if v ~= nil
					and v < currentTime - 7.0
				then
					state.fLastStashItemTimeList[k] = nil
				end
			end
		end

	end

	function X.IsItemInStash( sItemName )

		if state.bot:DistanceFromFountain() == 0 or state.bot:DistanceFromSecretShop() == 0 then
			return false
		end

		if state.fLastStashItemTimeList[sItemName] ~= nil
			and DotaTime() < state.fLastStashItemTimeList[sItemName] + 6.25
		then
			return true
		end

		if state.bot._bpNameReadyAt ~= nil and state.bot._bpNameReadyAt[sItemName] ~= nil
			and DotaTime() < state.bot._bpNameReadyAt[sItemName]
		then
			return true
		end

		return false

	end

	function X.WillBreakInvisible( bot )

		local botName = state.botName

		if bot:IsInvisible()
		then
			if not bot:HasModifier( "modifier_phantom_assassin_blur_active" )
				and botName ~= "npc_dota_hero_riki"
			then
				return true
			end
		end

		return false

	end

	return {
		ItemUsageComplement = ItemUsageComplement,
	}
end

return M
