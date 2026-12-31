-- Courier delivery, secret shop, and survival logic.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )
local GAMEMODE_TURBO = GAMEMODE_TURBO or 23

local M = {}

function M.Register( X, state )
	local function CourierUsageComplement()

		if DotaTime() < -56
			or state.bot:HasModifier( "modifier_arc_warden_tempest_double" )
			or state.nCourierReturnTime + 5.0 > DotaTime()
		then
			return
		end

		if state.bot.theCourier == nil
		then
			state.bot.theCourier = X.GetBotCourier( state.bot )
			return
		end

		--------* * * * * * * ----------------* * * * * * * ----------------* * * * * * * --------
		local bDebugCourier = ( 10 == 10 )
		local npcCourier = state.bot.theCourier
		state.nCourierState = GetCourierState( npcCourier )
		local courierHP = npcCourier:GetHealth() / npcCourier:GetMaxHealth()
		local currentTime = DotaTime()
		local bAliveBot = state.bot:IsAlive()
		local botLV = state.bot:GetLevel()
		local useCourierCD = 2.3
		local protectCourierCD = 5.0
		--------* * * * * * * ----------------* * * * * * * ----------------* * * * * * * --------

		if npcCourier == nil or npcCourier:IsNull() or not npcCourier:IsAlive() or state.nCourierState == COURIER_STATE_DEAD then return end

		if X.IsCourierTargetedByUnit( npcCourier )
		then
			if currentTime > state.nCourierReturnTime + protectCourierCD
			then
				state.nCourierReturnTime = currentTime

				J.SetReportMotive( bDebugCourier, "信使可能会被攻击" )

				state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_RETURN_STASH_ITEMS )

				local abilityBurst = npcCourier:GetAbilityByName( 'courier_burst' )
				if abilityBurst and abilityBurst:IsFullyCastable()
				then
					state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_BURST )
				end

				return
			end
		end

		if state.bot.SShopUser
			and ( not bAliveBot or state.bot:GetActiveMode() == BOT_MODE_SECRET_SHOP or not state.bot.SecretShop )
		then
			state.bot.SShopUser = false
			J.SetReportMotive( bDebugCourier, "让信使返回基地避免被卡住" )
			state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_RETURN_STASH_ITEMS )
			return
		end


		if ( state.nCourierState == COURIER_STATE_RETURNING_TO_BASE
			or state.nCourierState == COURIER_STATE_AT_BASE
			or state.nCourierState == COURIER_STATE_IDLE )
			and currentTime > state.nCourierReturnTime + protectCourierCD
		then

			if state.nCourierState == COURIER_STATE_AT_BASE and courierHP < 0.8 
			then return	end

			-- NEVER yank an idle courier back to base while it is parked at Secret Shop waiting for ItemPurchaseThink to buy!
			if state.nCourierState == COURIER_STATE_IDLE and npcCourier:DistanceFromFountain() > 800
				and not (state.bot.SecretShop and npcCourier:DistanceFromSecretShop() == 0)
			then
				J.SetReportMotive( bDebugCourier, "让空闲的信使返回" )
				state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_RETURN_STASH_ITEMS )
				return
			end

			local hasDeliverableTP = X.HasDeliverableTPInStash( state.bot )
			if bAliveBot
				and ( not X.IsInvFull( state.bot )
						or hasDeliverableTP
						or currentTime <= 5 * 60
						or ( state.bot.currBuyingBasicItemList ~= nil and #state.bot.currBuyingBasicItemList == 0 and state.bot.currBuyingItemInPurchaseList ~= 'item_travel_boots' ) )
				and ( state.nCourierState == COURIER_STATE_AT_BASE
						or ( state.nCourierState == COURIER_STATE_IDLE and npcCourier:DistanceFromFountain() < 800 ) )
				and currentTime > state.nCourierLastActionTime + useCourierCD
				and J.Item.GetEmptyInventoryAmount( npcCourier ) > 0
			then
				local nMSlot = X.GetNumStashItem( state.bot )
				if nMSlot > 0
				-- and Utils.CountBackpackEmptySpace(bot) >= 1
				then
					if hasDeliverableTP
						or ( state.bot.currBuyingBasicItemList ~= nil and #state.bot.currBuyingBasicItemList == 0 )
						or ( state.bot.currBuyingBasicItem ~= nil
								and ( IsItemPurchasedFromSecretShop( state.bot.currBuyingBasicItem )
										or X.GetNumStashItem( state.bot ) == 6
										or state.bot:GetGold() + 80 < GetItemCost( state.bot.currBuyingBasicItem ) ) )
					then
						J.SetReportMotive( bDebugCourier, "信使取出物品并开始运输" )
						state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_TAKE_STASH_ITEMS )
						state.nCourierLastActionTime = currentTime

						if currentTime > state.nCourierDeliverTime + protectCourierCD
						then
							state.nCourierDeliverTime = currentTime
							local abilityBurst = npcCourier:GetAbilityByName( 'courier_burst' )
							if abilityBurst and abilityBurst:IsFullyCastable()
							then
								J.SetReportMotive( bDebugCourier, "信使加速配送" )
								state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_BURST )
							end
						end
					end
				end
			end

			if bAliveBot and state.bot.SecretShop
				and npcCourier:DistanceFromSecretShop() > 0
				and npcCourier:DistanceFromFountain() < 7000
				and J.Item.GetEmptyInventoryAmount( npcCourier ) >= 1
				and not X.IsEnemyHeroAroundSecretShop() -- 商店附近没有敌人
				and currentTime > state.nCourierLastActionTime + useCourierCD
			then
				J.SetReportMotive( bDebugCourier, "信使前往神秘商店购物" )
				state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_SECRET_SHOP )
				state.bot.SShopUser = true
				state.nCourierLastActionTime = currentTime
				return
			end

			local courierHasTP = X.HasTPOnCourier( npcCourier )
			local distCourierToBot = GetUnitToUnitDistance( state.bot, npcCourier )
			local distCourierToFtn = npcCourier:DistanceFromFountain()
			-- Never force a loaded returning courier to fly 8000+u back to Fountain when our living hero is closer!
			local closerToOwnerThanBase = (state.bot:GetCourierValue() > 0) and (distCourierToBot < distCourierToFtn + 1500)
			if bAliveBot
				and ( state.bot:GetCourierValue() > 0 or courierHasTP )
				and ( courierHasTP or state.bot:GetStashValue() < 100 or state.bot:GetCourierValue() >= 350 or closerToOwnerThanBase )
				and ( not X.IsInvFull( state.bot ) or courierHasTP or ( X.GetNumStashItem( state.bot ) == 0 and state.bot.currBuyingBasicItemList ~= nil and #state.bot.currBuyingBasicItemList == 0 ) )
				and ( distCourierToFtn < 4000 + botLV * 200 or distCourierToBot < 1800 or courierHasTP or closerToOwnerThanBase )
				and currentTime > state.nCourierLastActionTime + useCourierCD
			then
				J.SetReportMotive( bDebugCourier, "信使运输背包中的东西" )
				state.bot:ActionImmediate_Courier( npcCourier, COURIER_ACTION_TRANSFER_ITEMS )
				state.nCourierLastActionTime = currentTime
				return
			end


		end

	end

	function X.GetBotCourier( bot )

		local nPlayerID = bot:GetPlayerID()

		for nCourierID = 0, 4
		do
			local courier = GetCourier( nCourierID )
			if courier:GetPlayerID() == nPlayerID
			then
				return courier
			end
		end

	end


	function X.GetNumStashItem( unit )

		local amount = 0
		for i = 9, 14
		do
			if unit:GetItemInSlot( i ) ~= nil
			then
				amount = amount + 1
			end
		end

		return amount

	end

	function X.IsThereRecipeInStash( unit )
		local amount = 0

		for i = 9, 14
		do
			local item = unit:GetItemInSlot(i)
			if item ~= nil
			then
				if string.find(item:GetName(), "item_recipe_")
				then
					amount = amount + 1
				end
			end
		end

		return amount > 0
	end


	function X.IsCourierTargetedByUnit( courier )
		if GetGameMode() == GAMEMODE_TURBO then return false end
		
		local botLV = state.bot:GetLevel()

		if J.GetHP( courier ) < 0.9
		then
			return true
		end

		if courier:DistanceFromFountain() < 900 then return false end

		for i = 0, 10
		do
			local tower = GetTower( GetOpposingTeam(), i )
			if tower ~= nil and tower:CanBeSeen()
			then
				local towerTarget = tower:GetAttackTarget()

				if towerTarget == courier
				then
					return true
				end

				if towerTarget == nil
					and GetUnitToUnitDistance( courier, tower ) < 999
				then
					return true
				end
			end
		end

		local ownerCloseHandover = state.bot:IsAlive() and GetUnitToUnitDistance( state.bot, courier ) <= 550
		for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
		do
			if IsHeroAlive( id )
			then
				local info = GetHeroLastSeenInfo( id )
				if info ~= nil
				then
					local dInfo = info[1]
					-- Do NOT yank a courier back to Fountain right as it hands off items to its living owner in lane
					-- just because an enemy hero was seen 600-800u away on the creep wave!
					local safeLastSeenRad = ownerCloseHandover and 360 or 620
					if dInfo ~= nil
						and GetUnitToLocationDistance( courier, dInfo.location ) <= safeLastSeenRad
						and dInfo.time_since_seen < 1.8
						and #(J.GetAlliesNearLoc( dInfo.location, 700 ) or {}) == 0
					then
						return true
					end
				end
			end
		end

		local nEnemysHeroesCanSeen = GetUnitList( UNIT_LIST_ENEMY_HEROES )
		for _, enemy in pairs( nEnemysHeroesCanSeen )
		do
			local dEC = GetUnitToUnitDistance( enemy, courier )
			if dEC <= 700 + botLV * 15
			then
				local nNearCourierAllyList = J.GetAlliesNearLoc( enemy:GetLocation(), 600 )
				if #nNearCourierAllyList == 0
					or enemy:GetAttackTarget() == courier
				then
					return true
				end
			end

			if enemy:GetUnitName() == 'npc_dota_hero_sniper'
				and dEC <= 1100 + botLV * 30
			then
				return true
			end

			if enemy:GetAttackTarget() == courier
				or (not ownerCloseHandover and dEC <= enemy:GetAttackRange() + 88)
				or (ownerCloseHandover and dEC <= math.min(enemy:GetAttackRange() - 40, 420))
			then
				return true
			end
		end

		local nEnemysHeroes = J.GetNearbyHeroes(state.bot, 1600, true, BOT_MODE_NONE )
		for _, enemy in pairs( nEnemysHeroes )
		do
			if enemy ~= nil and J.IsValidHero( enemy ) then
				local dEC = GetUnitToUnitDistance( enemy, courier )
				if dEC <= 700 + botLV * 15
				then
					local nNearCourierAllyList = J.GetAlliesNearLoc( enemy:GetLocation(), 800 )
					if #nNearCourierAllyList == 0
						or enemy:GetAttackTarget() == courier
					then
						return true
					end
				end

				if enemy:GetAttackTarget() == courier
					or (not ownerCloseHandover and dEC <= enemy:GetAttackRange() + 100)
					or (ownerCloseHandover and dEC <= math.min(enemy:GetAttackRange() - 40, 420))
				then
					return true
				end
			end
		end

		local nAllEnemyCreeps = GetUnitList( UNIT_LIST_ENEMY_CREEPS )
		local nNearCourierAllyList = J.GetAlliesNearLoc( courier:GetLocation(), 1500 )
		local nNearCourierAllyCount = #nNearCourierAllyList
		for _, creep in pairs( nAllEnemyCreeps )
		do
			if GetUnitToUnitDistance( courier, creep ) <= 800
				and ( creep:GetAttackTarget() == courier or botLV > 10 )
				and ( nNearCourierAllyCount == 0 or creep:GetAttackTarget() == courier )
			then
				return true
			end
		end

		return false

	end

	function X.IsInvFull( bot )

		for i = 0, 8
		do
			if bot:GetItemInSlot( i ) == nil
			then
				return false
			end
		end

		return true

	end


	-- TP scrolls land in dedicated Slot 15 and MUST be delivered from Stash/Courier even when slots 0..8 are full!
	function X.HasDeliverableTPInStash( unit )
		if unit == nil or unit:IsNull() then return false end
		for i = 9, 14 do
			local it = unit:GetItemInSlot( i )
			if it ~= nil and not it:IsNull() and it:GetName() == 'item_tpscroll' then
				return true
			end
		end
		return false
	end

	function X.HasTPOnCourier( courier )
		if courier == nil or courier:IsNull() then return false end
		for i = 0, 8 do
			local it = courier:GetItemInSlot( i )
			if it ~= nil and not it:IsNull() and it:GetName() == 'item_tpscroll' then
				return true
			end
		end
		return false
	end

	function X.IsEnemyHeroAroundSecretShop()

		local vRadiantShop = GetShopLocation( state.team, SHOP_SECRET )
		local vDireShop = GetShopLocation( state.team, SHOP_SECRET2 )
		local vTeamSecretShop = state.team == TEAM_DIRE and vDireShop or vRadiantShop

		-- Check around the actual Secret Shop (NOT midpoint to Ancient which sits on Top T2 / Mid ramp!)
		if vTeamSecretShop ~= nil and J.IsEnemyHeroAroundLocation( vTeamSecretShop, 1350 )
		then
			return true
		end

		return false

	end

	return {
		CourierUsageComplement = CourierUsageComplement,
	}
end

return M
