local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
local Role = require( GetScriptDirectory()..'/FunLib/aba_role' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )

local GAMEMODE_ARDM_ID = GAMEMODE_ARDM or 20
local STOCK_LIMITED_ITEMS = {
	item_infused_raindrop = true, item_tome_of_knowledge = true, item_flask = true,
	item_ward_observer = true, item_ward_sentry = true, item_smoke_of_deceit = true,
	item_blood_grenade = true, item_gem = true, item_aghanims_shard = true,
}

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

	-- Laning emergency Salve reserve: when injured (<54% HP, or <46% HP on final Tango with 0 Tangos left)
	-- during laning with NO Salve/charged-Bottle, keep 100g reserved for Healing Salve so cores never spend
	-- their last 100g on Magic Stick/Slippers right before running dry at 24% HP!
	local nowT = DotaTime()
	local rawHpShop = bot:GetHealth() / math.max(1, bot:GetMaxHealth())
	local noTangoLeft = (bot:FindItemSlot('item_tango') < 0 and bot:FindItemSlot('item_tango_single') < 0)
	local needsUrgentSalveReserve = (rawHpShop < 0.54 and not bot:HasModifier('modifier_tango_heal'))
		or (rawHpShop < 0.46 and noTangoLeft)
	local hasChargedBottleShop = bot:FindItemSlot('item_bottle') >= 0 and (Item.GetItemCharges(bot, 'item_bottle') or 0) > 0
	if nowT > 25 and nowT < 9 * 60 and bot:GetLevel() <= 7
		and needsUrgentSalveReserve
		and bot:DistanceFromFountain() > 2000
		and bot:FindItemSlot('item_flask') < 0
		and not hasChargedBottleShop
		and not bot:HasModifier('modifier_flask_healing')
		and bot.currBuyingBasicItem ~= 'item_flask'
		and GetItemStockCount('item_flask') >= 1
	then
		cost = cost + GetItemCost('item_flask')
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
				bot._currentTargetBoughtAnyComp = true
				bot._pendingBetweenTargetAdjust = nil
				if solver.IsOutfitConsumable(bot.currBuyingItemInPurchaseList) then
					bot._boughtCurrentTargetOnce = true
					bot._purchasedConsumableOnce = bot._purchasedConsumableOnce or {}
					bot._purchasedConsumableOnce[bot.currBuyingItemInPurchaseList] = true
				end
				solver.ClearCurrBuyingBasicItemList(bot, state)
				bot.SecretShop = false
				return
			elseif STOCK_LIMITED_ITEMS[bot.currBuyingBasicItem] and GetItemStockCount(bot.currBuyingBasicItem) < 1 then
				-- truly out-of-stock limited item -> don't block the queue
				solver.ClearCurrBuyingBasicItemList(bot, state)
				bot.SecretShop = false
				return
			elseif res ~= -99 then
				print( state.botName.." 信使未能购买神秘商店物品 "..bot.currBuyingBasicItem.." : "..tostring( res ) )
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
			or solver.ComputeTargetPeakExtraSlots(bot, bot.currBuyingItemInPurchaseList) == 0
			then
				local buyRes = bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem )
				if buyRes == PURCHASE_ITEM_SUCCESS
				then
					bot._currentTargetBoughtAnyComp = true
					bot._pendingBetweenTargetAdjust = nil
					if solver.IsOutfitConsumable(bot.currBuyingItemInPurchaseList) then
						bot._boughtCurrentTargetOnce = true
						bot._purchasedConsumableOnce = bot._purchasedConsumableOnce or {}
						bot._purchasedConsumableOnce[bot.currBuyingItemInPurchaseList] = true
					end
					solver.ClearCurrBuyingBasicItemList(bot, state)
					bot.SecretShop = false
					return
				else
					if STOCK_LIMITED_ITEMS[bot.currBuyingBasicItem] and GetItemStockCount(bot.currBuyingBasicItem) < 1 then
						-- out of stock limited item, skip that item.
						solver.ClearCurrBuyingBasicItemList(bot, state)
						bot.SecretShop = false
					elseif buyRes ~= -99 then
						print( state.botName.." 未能购买物品 "..bot.currBuyingBasicItem.." : "..tostring( buyRes ) )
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
		local buyRes = bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem )
		if buyRes == PURCHASE_ITEM_SUCCESS
		then
			if solver.IsOutfitConsumable(bot.currBuyingItemInPurchaseList) then
				bot._boughtCurrentTargetOnce = true
				bot._purchasedConsumableOnce = bot._purchasedConsumableOnce or {}
				bot._purchasedConsumableOnce[bot.currBuyingItemInPurchaseList] = true
			end
			solver.ClearCurrBuyingBasicItemList(bot, state)
			return
		else
			if STOCK_LIMITED_ITEMS[bot.currBuyingBasicItem] and GetItemStockCount(bot.currBuyingBasicItem) < 1 then
				-- out of stock limited item, skip that item.
				solver.ClearCurrBuyingBasicItemList(bot, state)
			elseif buyRes ~= -99 then
				print( state.botName.." 未能购买物品 "..bot.currBuyingBasicItem.." : "..tostring( buyRes ) )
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
	local tObsoleteLateTargets = {
		item_magic_wand = true, item_magic_stick = true, item_branches = true, item_double_branches = true,
		item_quelling_blade = true, item_bracer = true, item_wraith_band = true, item_null_talisman = true,
		item_soul_ring = true, item_orb_of_corrosion = true, item_orb_of_venom = true, item_blight_stone = true,
		item_infused_raindrop = true, item_bottle = true,
	}
	local function IsObsoleteLateTarget(name)
		if name == nil or not tObsoleteLateTargets[name] then return false end
		if (name == 'item_branches' or name == 'item_double_branches') and currentTime > 5 * 60 then return true end
		return currentTime > 18 * 60 and ((state.botWorth or 0) >= 6500 or solver.GetTotalOccupiedSlots(bot) >= 6)
	end

	-- Unlock any active target that is already obsolete late-game (e.g. post-reload/pos-swap magic_wand at 40m with 9/9 slots!)
	if bot.currBuyingItemInPurchaseList ~= nil
		and IsObsoleteLateTarget(bot.currBuyingItemInPurchaseList)
		and not solver.IsItemOwnedEverywhere(bot, bot.currBuyingItemInPurchaseList)
	then
		solver.ResetCurrentTarget(bot, state)
		bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder] = nil
	end

	if bot.currBuyingItemInPurchaseList == nil
	and #bot.currBuyingBasicItemList == 0
	then
		-- Skip duplicate raw/early boots (including stash/courier!), stale starting consumables past 90s, and obsolete early items late-game
		local bHasUpgradedBoots = solver.HasUpgradedBoots(bot)
		local bHasAnyBoots = bHasUpgradedBoots or solver.HasAnyBootsEverywhere(bot)
		while #bot.purchaseListInReverseOrder > 0 do
			local nextItem = bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder]
			if (tRawBootsOnly[nextItem] and bHasAnyBoots)
			or (solver.EARLY_UPGRADED_BOOTS_SET[nextItem] and bHasUpgradedBoots)
			then
				print("[Purchase] Skipping "..nextItem.." — already have boots")
				bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder] = nil
			elseif solver.IsOutfitConsumable(nextItem) and (currentTime > 90 or (bot._purchasedConsumableOnce and bot._purchasedConsumableOnce[nextItem])) then
				bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder] = nil
			elseif IsObsoleteLateTarget(nextItem) then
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

		local nextTarget = bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder]
		-- Between-major-items inventory adjustment: mark pending so even if the previous item
		-- completed via courier out in lane, adjustment fires cleanly the first time bot visits
		-- shop BEFORE any component of nextTarget is bought!
		bot._pendingBetweenTargetAdjust = true
		bot._currentTargetBoughtAnyComp = false
		if sellManager.AdjustInventoryBetweenTargets(bot, state, solver, nextTarget) then
			bot._pendingBetweenTargetAdjust = nil
		end

		bot.currBuyingItemInPurchaseList = nextTarget
		bot._boughtCurrentTargetOnce = nil
		local missingStack, fullReqCounts = solver.BuildMissingComponentsForTarget(bot, bot.currBuyingItemInPurchaseList)
		bot.currBuyingBasicItemList = missingStack
		bot.currBuyingBasicItemRefList = Utils.Deepcopy(bot.currBuyingBasicItemList)
		-- Use FULL recipe component counts + full sub-composite protection set so owned sub-recipes
		-- (e.g. headdress/bracer/mekansm) are NEVER sold mid-recipe!
		bot.currBuyingRequiredCounts = fullReqCounts
		bot.currBuyingProtectedSet = solver.BuildProtectedSetForTarget(bot.currBuyingItemInPurchaseList)
		solver.PopIfNoLongerNeeded(bot, state)
	end

	-- Deferred between-major-items adjustment (fires ONLY while zero components of current target
	-- have been bought yet — strictly between major items, NEVER mid-recipe!)
	if bot._pendingBetweenTargetAdjust
		and not bot._currentTargetBoughtAnyComp
		and bot.currBuyingItemInPurchaseList ~= nil
	then
		if sellManager.AdjustInventoryBetweenTargets(bot, state, solver, bot.currBuyingItemInPurchaseList) then
			bot._pendingBetweenTargetAdjust = nil
		end
	end

	if #bot.currBuyingBasicItemList == 0
	then
		if bot._boughtCurrentTargetOnce
			or solver.IsItemOwnedEverywhere(bot, bot.currBuyingItemInPurchaseList)
			or bot.currBuyingItemInPurchaseList == "item_double_branches"
			or solver.IsOutfitConsumable(bot.currBuyingItemInPurchaseList)
			or (solver.EARLY_UPGRADED_BOOTS_SET[bot.currBuyingItemInPurchaseList] and solver.HasUpgradedBoots(bot))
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
			local canPeriodicRebuild = (bot.rebuildCount < 3) or (currentTime > (bot.lastPeriodicRebuildAt or -999) + 6.0)
			-- NEVER rebuild missing components while courier is dead or holding items (dead courier GetCourierValue()==0 caused duplicate boots!)
			if canPeriodicRebuild and botCourierValue == 0 and botStashValue == 0 and not solver.IsCourierDeadOrBusy(bot) and state.botName ~= "npc_dota_hero_lone_druid" then
				bot.rebuildCount = (bot.rebuildCount or 0) + 1
				bot.lastPeriodicRebuildAt = currentTime
				-- Rebuild missing components cleanly using exact full-recipe counts vs owned counts
				local missingStack, fullReqCounts = solver.BuildMissingComponentsForTarget(bot, bot.currBuyingItemInPurchaseList)
				bot.currBuyingBasicItemList = missingStack
				bot.currBuyingRequiredCounts = fullReqCounts
				bot.currBuyingProtectedSet = solver.BuildProtectedSetForTarget(bot.currBuyingItemInPurchaseList)
				solver.PopIfNoLongerNeeded(bot, state)
			end
			if #bot.currBuyingBasicItemList == 0 then
				-- Unlock stuck target ONLY if we have empty space to buy and target is NOT essential boots!
				local targetName = bot.currBuyingItemInPurchaseList or ""
				local isProtectedTarget = string.find(targetName, "boots") ~= nil
					or string.find(targetName, "treads") ~= nil
				local targetCost = GetItemCost(targetName) or 0
				if not isProtectedTarget
				and Item.GetEmptyInventoryAmount(bot) >= 1
				and botCourierValue == 0 and botStashValue == 0 and botGold >= math.max(targetCost * 1.5, 650) then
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
