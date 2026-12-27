local Utils = require(GetScriptDirectory()..'/FunLib/utils')
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Item = require(GetScriptDirectory()..'/FunLib/aba_item')

local M = {}

-- ==============================
-- Items & pick/drops (unchanged logic; minor cleanup)
-- ==============================
function M.ItemOpsDesire(bot, state)
    if DotaTime() >= state.ConsiderDroppedTime + 2.0 then
        for _, droppedItem in pairs(GetDroppedItemList()) do
            if droppedItem ~= nil then
                local itemName = droppedItem.item:GetName()
                if not J.Utils.SetContains(itemName) and not J.Utils.HasValue(Item['tEarlyConsumableItem'], itemName) then
                    if itemName == 'item_aegis' and J.GetPosition(bot) <= 3 and not J.HasItem(bot, 'item_aegis') then
                        if J.Item.GetEmptyNonBackpackInventoryAmount(bot) == 0 then
                            local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)
                            local emptySlot = J.Item.GetEmptyBackpackSlot(bot)
                            if lessValItem ~= -1 and emptySlot ~= -1 then
                                bot:ActionImmediate_SwapItems(emptySlot, lessValItem)
                            end
                        end
                        state.PickedItem = droppedItem
                    end
                    if itemName == 'item_cheese' and J.GetPosition(bot) <= 3 and not J.HasItem(bot, 'item_aegis') then
                        state.PickedItem = droppedItem
                    end
                    if itemName == 'item_refresher_shard' then
                        local mostCDHero = J.GetMostUltimateCDUnit()
                        if mostCDHero ~= nil and mostCDHero:IsBot() and bot == mostCDHero then
                            state.PickedItem = droppedItem
                        end
                    end
                    local nDropOwner = droppedItem.owner
                    if nDropOwner ~= nil and nDropOwner == bot and not string.find(itemName, 'token') then
                        state.PickedItem = droppedItem
                    end
                    if state.PickedItem ~= nil and GetItemCost(itemName) > state.minPickItemCost then
                        return RemapValClamped(J.Utils.GetLocationToLocationDistance(droppedItem.location, bot:GetLocation()),
                            5000, 0, BOT_ACTION_DESIRE_NONE, BOT_ACTION_DESIRE_VERYHIGH)
                    end
                end
            end
        end
        state.ConsiderDroppedTime = DotaTime()
    end

    M.TrySellOrDropItem(bot, state)
    M.SwapSmokeSupport(bot)
    M.TrySwapInvItemForCheese(bot, state)
    M.TrySwapInvItemForRefresherShard(bot, state)
    M.TrySwapInvItemForClarity(bot, state)
    M.TrySwapInvItemForFlask(bot, state)
    M.TrySwapInvItemForSmoke(bot, state)
    M.TrySwapInvItemForMoonshard(bot, state)
end

function M.ItemOpsThink(bot, state)
    if state.PickedItem ~= nil then
        if state.PickedItem.item == nil or state.PickedItem.item:IsNull() then
            state.PickedItem = nil
            return
        end
        local itemName = state.PickedItem.item:GetName()
        -- Dota 2 Action_PickUpItem requires an empty main inventory slot (0..5) when non-stackable;
        -- swapping a cheap item into an empty backpack slot needs 1 tick before calling Action_PickUpItem!
        local hasMainSpace = false
        for slot = 0, 5 do
            if bot:GetItemInSlot(slot) == nil then hasMainSpace = true; break end
        end
        if not hasMainSpace then
            local isHighPrio = (itemName == 'item_aegis' or itemName == 'item_rapier' or itemName == 'item_gem'
                or itemName == 'item_roshans_banner' or itemName == 'item_cheese' or itemName == 'item_refresher_shard')
            if isHighPrio then
                local emptyBack = J.Item.GetEmptyBackpackSlot(bot)
                local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)
                if emptyBack ~= -1 and lessValItem ~= -1 then
                    bot:ActionImmediate_SwapItems(emptyBack, lessValItem)
                end
            end
            return
        end
        if hasMainSpace then
            if state.tryPickCount >= 3 and not Utils.SetContains(state.ignorePickupList, itemName) then
                state.tryPickCount = 0
                Utils.AddToSet(state.ignorePickupList, itemName)
            end
            if not Utils.SetContains(state.ignorePickupList, itemName)
            and not string.find(itemName, 'famango')
            and not Utils.HasValue(Item['tEarlyConsumableItem'], itemName) then
                if itemName == 'item_aegis' or itemName == 'item_cheese' then
                    if J.GetPosition(bot) <= 3 and not J.HasItem(bot, 'item_aegis') then
                        M.GoPickUpItem(bot, state, state.PickedItem)
                    end
                else
                    M.GoPickUpItem(bot, state, state.PickedItem)
                end
            end
        end
    end
end

function M.GoPickUpItem(bot, state, goPickItem)
    if goPickItem == nil or goPickItem.item == nil or goPickItem.item:IsNull() then
        state.PickedItem = nil
        return
    end
    local distance = GetUnitToLocationDistance(bot, goPickItem.location)
    if distance > 200 and distance < 2000 then
        bot:Action_MoveToLocation(goPickItem.location)
    elseif distance <= 100 then
        -- Verify dropped physical item still exists in world (avoids invalid order 9 when already picked up!)
        local stillOnGround = false
        for _, d in pairs(GetDroppedItemList() or {}) do
            if d ~= nil and d.item == goPickItem.item then
                stillOnGround = true
                break
            end
        end
        if not stillOnGround then
            state.PickedItem = nil
            return
        end
        state.tryPickCount = state.tryPickCount + 1
        bot:Action_PickUpItem(goPickItem.item)
        return
    end
end

-- Swap smoke after killing Roshan
function M.SwapSmokeSupport(bot)
	if J.IsDoingRoshan(bot)
	then
		local botTarget = bot:GetAttackTarget()

		if J.IsRoshan(botTarget)
		and J.IsAttacking(bot)
		then
			local smokeSlot = bot:FindItemSlot('item_smoke_of_deceit')

			if bot:GetItemSlotType(smokeSlot) == ITEM_SLOT_TYPE_BACKPACK
			then
				local leastCostItem = M.FindLeastExpensiveItemSlot(bot)
	
				if leastCostItem ~= -1
				then
					if bot:ActionImmediate_SwapItems(smokeSlot, leastCostItem) then
						bot._smokeProtectedUntil = DotaTime() + 15
					end
				end
			end
		end
	end
end

-- Swap Items for healing
function M.TrySwapInvItemForClarity(bot, state)
	if bot:DistanceFromFountain() == 0 then
		return
	end
	if 	DotaTime() >= state.SwappedClarityTime + 6.3
	and bot:GetActiveMode() ~= BOT_MODE_WARD
	then
		local cSlot = bot:FindItemSlot('item_clarity')
		if cSlot and bot:GetItemSlotType(cSlot) == ITEM_SLOT_TYPE_BACKPACK
		then
			local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)

			if lessValItem ~= -1
			then
				if bot:ActionImmediate_SwapItems(cSlot, lessValItem) then
					bot._consumableProtectedUntil = bot._consumableProtectedUntil or {}
					bot._consumableProtectedUntil['item_clarity'] = DotaTime() + 12
				end
			end
		end

		state.SwappedClarityTime = DotaTime()
	end
end

function M.TrySwapInvItemForFlask(bot, state)
	if bot:DistanceFromFountain() == 0 then
		return
	end
	if 	DotaTime() >= state.SwappedFlaskTime + 6.2
	and bot:GetActiveMode() ~= BOT_MODE_WARD
	then
		local cSlot = bot:FindItemSlot('item_flask')
		if cSlot and bot:GetItemSlotType(cSlot) == ITEM_SLOT_TYPE_BACKPACK
		then
			local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)

			if lessValItem ~= -1
			then
				if bot:ActionImmediate_SwapItems(cSlot, lessValItem) then
					bot._consumableProtectedUntil = bot._consumableProtectedUntil or {}
					bot._consumableProtectedUntil['item_flask'] = DotaTime() + 12
				end
			end
		end

		state.SwappedFlaskTime = DotaTime()
	end
end

function M.TrySwapInvItemForSmoke(bot, state)
	if 	DotaTime() >= state.SwappedSmokeTime + 15
	then
		local cSlot = bot:FindItemSlot('item_smoke_of_deceit')
		if cSlot and bot:GetItemSlotType(cSlot) == ITEM_SLOT_TYPE_BACKPACK
		then
			local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)

			if lessValItem ~= -1
			then
				if bot:ActionImmediate_SwapItems(cSlot, lessValItem) then
					bot._smokeProtectedUntil = DotaTime() + 15
				end
			end
		end

		state.SwappedSmokeTime = DotaTime()
	end
end

-- Swap Items for moonshard
function M.TrySwapInvItemForMoonshard(bot, state)
	if DotaTime() >= state.SwappedMoonshardTime + 10.0
	and bot:GetActiveMode() ~= BOT_MODE_WARD
	then
		local cSlot = bot:FindItemSlot('item_moon_shard')
		if cSlot and bot:GetItemSlotType(cSlot) == ITEM_SLOT_TYPE_BACKPACK
		then
			local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)

			if lessValItem ~= -1
			then
				bot:ActionImmediate_SwapItems(cSlot, lessValItem)
			end
		end
		state.SwappedMoonshardTime = DotaTime()
	end
end

-- Swap Items for Cheese
function M.TrySwapInvItemForCheese(bot, state)
	if 	DotaTime() >= state.SwappedCheeseTime + 2.3
	and bot:GetActiveMode() ~= BOT_MODE_WARD
	then
		local cSlot = bot:FindItemSlot('item_cheese')

		if bot:GetItemSlotType(cSlot) == ITEM_SLOT_TYPE_BACKPACK
		then
			local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)

			if lessValItem ~= -1
			then
				bot:ActionImmediate_SwapItems(cSlot, lessValItem)
			end
		end

		state.SwappedCheeseTime = DotaTime()
	end
end

-- Swap Items for Refresher Shard
function M.TrySwapInvItemForRefresherShard(bot, state)
	if 	DotaTime() >= state.SwappedRefresherShardTime + 2.2
	and bot:GetActiveMode() ~= BOT_MODE_WARD
	then
		local rSlot = bot:FindItemSlot('item_refresher_shard')

		if bot:GetItemSlotType(rSlot) == ITEM_SLOT_TYPE_BACKPACK
		then
			local lessValItem = J.Item.GetMainInvLessValItemSlot(bot)

			if lessValItem ~= -1
			then
				bot:ActionImmediate_SwapItems(rSlot, lessValItem)
			end
		end

		state.SwappedRefresherShardTime = DotaTime()
	end
end

function M.TrySellOrDropItem(bot, state)
	if DotaTime() > 0 and DotaTime() - state.lastCheckBotToDropTime > 3
	then
		state.lastCheckBotToDropTime = DotaTime()

		-- 再尝试丢/卖掉
		if bot:GetLevel() >= 6 and bot:GetNetWorth() >= 14000 and Utils.CountBackpackEmptySpace(bot) <= 1 then
			for i = 1, #Item['tEarlyConsumableItem']
			do
				local itemName = Item['tEarlyConsumableItem'][i]
				local itemSlot = bot:FindItemSlot( itemName )
				if itemSlot >= 6 and itemSlot <= 8
				then
					local hItem = bot:GetItemInSlot( itemSlot )
					if bot:IsAlive() and hItem ~= nil and not hItem:IsNull() and bot:DistanceFromFountain() == 0
					and (GetItemCost(itemName) or 0) > 0
					and itemName ~= 'item_tango_single' and itemName ~= 'item_tpscroll'
					and not string.find(itemName, 'famango') and not string.find(itemName, 'foragers')
					and not string.find(itemName, 'token') and itemName ~= 'item_grisgris' then
						bot:ActionImmediate_SellItem( hItem )
					end
				end
			end
		end
	end
end

function M.FindLeastExpensiveItemSlot(bot)
	local minCost = 100000
	local idx = -1

	for i = 0, 5
	do
		if bot:GetItemInSlot(i) ~= nil
		and bot:GetItemInSlot(i):GetName() ~= 'item_aegis'
		and bot:GetItemInSlot(i):GetName() ~= 'item_rapier'
		then
			local item = bot:GetItemInSlot(i):GetName()

			if GetItemCost(item) < minCost
			and not (item == 'item_ward_observer' or item == 'item_ward_sentry')
			then
				minCost = GetItemCost(item)
				idx = i
			end
		end
	end

	return idx
end

return M
