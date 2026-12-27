local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
local Role = require( GetScriptDirectory()..'/FunLib/aba_role' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )

local GAMEMODE_ARDM_ID = GAMEMODE_ARDM or 20

local M = {}

function M.GeneralPurchase(bot, state, solver, sellManager)
	if bot.lastItemToBuy ~= bot.currBuyingBasicItem
	then
		bot.lastItemToBuy = bot.currBuyingBasicItem
		bot:SetNextItemPurchaseValue( GetItemCost( bot.currBuyingBasicItem ) )
		bot.bPurchaseFromSecret = IsItemPurchasedFromSecretShop( bot.currBuyingBasicItem )
		state.itemCost = GetItemCost( bot.currBuyingBasicItem )
	end

	if bot.currBuyingBasicItem == "item_infused_raindrop"
		or bot.currBuyingBasicItem == "item_tome_of_knowledge"
		or bot.currBuyingBasicItem == "item_flask"
	then
		if GetItemStockCount( bot.currBuyingBasicItem ) <= 0
		then
			solver.ClearCurrBuyingBasicItemList(bot, state)
			return
		end
	end

	-- if current last component is already satisfied (picked up or bought earlier), skip it
	local neededHead = solver.PopIfNoLongerNeeded(bot, state)
	if not neededHead then return end -- nothing left; higher-level loop will progress/retarget
	bot.currBuyingBasicItem = neededHead
	if solver.AntiSpamPurchase(bot, state, bot.currBuyingBasicItem) then return end

	local cost = state.itemCost

	if bot.lastItemToBuy == 'item_boots'
		and bot.currBuyingItemInPurchaseList == 'item_travel_boots'
		and Item.HasBootsInMainSolt( bot )
	then
		cost = GetItemCost( 'item_travel_boots' )
	end

	if bot:GetLevel() >= 18
		and state.t3AlreadyDamaged == false
		and DotaTime() > state.t3Check + 1.0
	then

		for i = 2, 8, 3
		do
			local tower = GetTower( GetTeam(), i )
			if tower == nil or tower:GetHealth() / tower:GetMaxHealth() < 0.3
			then
				state.t3AlreadyDamaged = true
				break
			end
		end


		for i = 1, 7, 3
		do
			local tower = GetTower( GetTeam(), i )
			if tower ~= nil
				and tower:IsAlive()
			then
				state.t3AlreadyDamaged = false
				break
			end
		end


		for i = 9, 10, 1
		do
			local tower = GetTower( GetTeam(), i )
			if tower == nil
				or tower:GetHealth() / tower:GetMaxHealth() < 0.9
			then
				state.t3AlreadyDamaged = true
				break
			end
		end


		if DotaTime() >= 54 * 60 then state.t3AlreadyDamaged = true end

		state.t3Check = DotaTime()

	elseif state.t3AlreadyDamaged == true
			and bot:GetBuybackCooldown() <= 10
	then
		cost = state.itemCost + bot:GetBuybackCost() + bot:GetNetWorth() / 40 - 300
	end

	--如果只剩下一个小配件则不留
	if #bot.currBuyingBasicItemList == 1
		or Role.IsPvNMode()
	then
		cost = state.itemCost
	end

	--从第12分钟起存钱买魔晶
	if not bot.hasBuyShard
		and DotaTime() > 12 * 60
	then
		local shardCDTime = 15 * 60 - DotaTime()
		if shardCDTime < 0
		then
			cost = cost + 1400
		else
			cost = cost + 1400 * ( 1 - shardCDTime / 300 )
		end
	end

	--开始购买魔晶
	if bot.currBuyingBasicItem == "item_aghanims_shard"
	then
		bot.hasBuyShard = false
		solver.ClearCurrBuyingBasicItemList(bot, state)
		return
	end

	--达到金钱需要时购物
	if bot:GetGold() >= cost
		and bot:GetItemInSlot( 14 ) == nil
	then

		if state.courier == nil
		then
			state.courier = bot.theCourier
		end

		--当信使购买神秘商店物品后
		if bot.SecretShop
			and state.courier ~= nil
			and state.courier:DistanceFromSecretShop() == 0
		then
			local res = state.courier:ActionImmediate_PurchaseItem(bot.currBuyingBasicItem)
			if res == PURCHASE_ITEM_SUCCESS then
				solver.ClearCurrBuyingBasicItemList(bot, state)
				bot.SecretShop = false
				return
			elseif GetItemStockCount(bot.currBuyingBasicItem) < 1 then
				-- out of stock → don’t block the queue
				solver.ClearCurrBuyingBasicItemList(bot, state)
				bot.SecretShop = false
				return
			end
		end


		--决定是否在神秘购物
		if bot.bPurchaseFromSecret
			and bot:DistanceFromSecretShop() > 0
		then
			bot.SecretShop = true
		else
			if Utils.CountBackpackEmptySpace(bot) > 0 -- has empty slot
			or bot:DistanceFromSecretShop() > 700
			then
				if bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem ) == PURCHASE_ITEM_SUCCESS
				then
					solver.ClearCurrBuyingBasicItemList(bot, state)
					bot.SecretShop = false
					return
				else
					if GetItemStockCount(bot.currBuyingBasicItem ) < 1 then
						-- out of stock, skip that item.
						solver.ClearCurrBuyingBasicItemList(bot, state)
						bot.SecretShop = false
					else
						print( state.botName.." 未能购买物品 "..bot.currBuyingBasicItem.." : "..tostring( bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem ) ) )
					end
				end
			end
		end
	else
		bot.SecretShop = false
	end
end

--加速模式购物逻辑
function M.TurboModeGeneralPurchase(bot, state, solver, sellManager)
	-- ensure the current head is still needed (dedupe)
	local neededHead = solver.PopIfNoLongerNeeded(bot, state)
	if not neededHead then return end
	bot.currBuyingBasicItem = neededHead
	if solver.AntiSpamPurchase(bot, state, bot.currBuyingBasicItem) then return end

	if bot.lastItemToBuy ~= bot.currBuyingBasicItem
	then
		bot.lastItemToBuy = bot.currBuyingBasicItem
		bot:SetNextItemPurchaseValue( GetItemCost( bot.currBuyingBasicItem ) )
		state.itemCost = GetItemCost( bot.currBuyingBasicItem )
		bot.lastItemToBuy = bot.currBuyingBasicItem
	end

	if bot.currBuyingBasicItem == "item_infused_raindrop"
		or bot.currBuyingBasicItem == "item_tome_of_knowledge"
	then
		if GetItemStockCount( bot.currBuyingBasicItem ) <= 0
		then
			solver.ClearCurrBuyingBasicItemList(bot, state)
			return
		end
	end

	local cost = state.itemCost

	if bot.lastItemToBuy == 'item_boots'
		and bot.currBuyingItemInPurchaseList == 'item_travel_boots'
		and Item.HasBootsInMainSolt( bot )
	then
		cost = GetItemCost( 'item_travel_boots' )
	end


	if not bot.hasBuyShard
		and DotaTime() > 8 * 60
	then
		local shardCDTime = 10 * 60 - DotaTime()
		if shardCDTime < 0
		then
			cost = cost + 1400
		else
			cost = cost + 1400 * ( 1 - shardCDTime / 180 )
		end
	end

	if bot.currBuyingBasicItem == "item_aghanims_shard"
	then
		bot.hasBuyShard = false
		solver.ClearCurrBuyingBasicItemList(bot, state)
		return
	end

	if bot:GetGold() >= cost
		and bot:GetItemInSlot( 14 ) == nil
	then
		if bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem ) == PURCHASE_ITEM_SUCCESS
		then
			solver.ClearCurrBuyingBasicItemList(bot, state)
			return
		else
			if GetItemStockCount(bot.currBuyingBasicItem ) < 1 then
				-- out of stock, skip that item.
				solver.ClearCurrBuyingBasicItemList(bot, state)
			else
				print( state.botName.." 未能购买物品 "..bot.currBuyingBasicItem.." : "..tostring( bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem ) ) )
			end
		end
	end
end

function M.ProcessPurchaseQueue(bot, state, solver, sellManager)
	local currentTime = state.currentTime
	local botGold = state.botGold
	local botCourierValue = state.botCourierValue
	local botStashValue = state.botStashValue

	if #bot.purchaseListInReverseOrder == 0 then
		solver.ResetCurrentTarget(bot, state)
		bot:SetNextItemPurchaseValue( 0 )
		return
	end

	-- Only skip raw boots of speed when we already have ANY boots.
	-- All upgraded boots (treads, phase, arcane, tranquil, greaves, travel,
	-- bearing) are intentional build items and must NEVER be skipped.
	local tRawBootsOnly = {
		item_boots = true,
	}

	if bot.currBuyingItemInPurchaseList == nil
	and #bot.currBuyingBasicItemList == 0
	then
		-- Skip duplicate basic boots (not upgrades like greaves/travel/bearing)
		while #bot.purchaseListInReverseOrder > 0 do
			local nextItem = bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder]
			if tRawBootsOnly[nextItem] and (Item.HasBuyBoots(bot)
				or Item.HasItem(bot, 'item_guardian_greaves')
				or Item.HasItem(bot, 'item_travel_boots')
				or Item.HasItem(bot, 'item_travel_boots_2')
				or Item.HasItem(bot, 'item_boots_of_bearing')
				or Item.HasItem(bot, 'item_berserkers_sabatons'))
			then
				print("[Purchase] Skipping "..nextItem.." — already have boots")
				bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder] = nil
			else
				break
			end
		end
		if #bot.purchaseListInReverseOrder == 0 then
			solver.ResetCurrentTarget(bot, state)
			bot:SetNextItemPurchaseValue(0)
			return
		end

		bot.currBuyingItemInPurchaseList = bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder]
		local missingStack, fullReqCounts = solver.BuildMissingComponentsForTarget(bot, bot.currBuyingItemInPurchaseList)
		bot.currBuyingBasicItemList = missingStack
		bot.currBuyingBasicItemRefList = Utils.Deepcopy(bot.currBuyingBasicItemList)
		-- Use FULL recipe component counts (not post-deduction delta counts!) so duplicate components like
		-- 2x item_branches in item_magic_wand are NEVER dropped when 1x is already owned!
		bot.currBuyingRequiredCounts = fullReqCounts
		solver.PopIfNoLongerNeeded(bot, state)
	end

	if #bot.currBuyingBasicItemList == 0
	then
		if Item.IsItemInHero( bot.currBuyingItemInPurchaseList )
			or bot.currBuyingItemInPurchaseList == "item_aghanims_shard"
			or (
				bot == Utils.GetLoneDruid(bot).hero
				and Utils.GetLoneDruid(bot).bear ~= nil
				and Item.GetItemTotalWorthInSlots(Utils.GetLoneDruid(bot).bear) < 28000
				and Item.IsItemInTargetHero(bot.currBuyingItemInPurchaseList, Utils.GetLoneDruid(bot).bear)
			)
			or bot.countInvCheck > (GetGameMode() == (GAMEMODE_ARDM or GAMEMODE_ARDM_ID) and 30 or 60) -- ARDM: 30s timeout, normal: 60s
		then
			-- skip it and continue next
			bot.countInvCheck = 0
			solver.ResetCurrentTarget(bot, state)
			bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder] = nil
		elseif currentTime > bot.lastInvCheck + 1.0 then
			bot.lastInvCheck = currentTime
			if bot.rebuildCount < 3 and botCourierValue == 0 and botStashValue == 0 and state.botName ~= "npc_dota_hero_lone_druid" then
				bot.rebuildCount = bot.rebuildCount + 1
				-- Rebuild missing components cleanly using exact full-recipe counts vs owned counts
				local missingStack, fullReqCounts = solver.BuildMissingComponentsForTarget(bot, bot.currBuyingItemInPurchaseList)
				bot.currBuyingBasicItemList = missingStack
				bot.currBuyingRequiredCounts = fullReqCounts
				solver.PopIfNoLongerNeeded(bot, state)
			else
				-- Unlock stuck target if we clearly have enough gold and no courier/stash items in flight
				local targetCost = GetItemCost(bot.currBuyingItemInPurchaseList) or 0
				if botCourierValue == 0 and botStashValue == 0 and botGold >= math.max(targetCost * 1.5, 650) then
					bot.countInvCheck = bot.countInvCheck + 1
				end
			end
		end
	elseif #bot.currBuyingBasicItemList > 0
	then
		if bot.currBuyingBasicItem == nil
		then
			bot.currBuyingBasicItem = solver.PopIfNoLongerNeeded(bot, state)
		else
			if GetGameMode() == 23
			then
				M.TurboModeGeneralPurchase(bot, state, solver, sellManager)
			else
				M.GeneralPurchase(bot, state, solver, sellManager)
			end
		end
	end
end

return M
