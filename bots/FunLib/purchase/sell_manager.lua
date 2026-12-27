local GAMEMODE_TURBO = GAMEMODE_TURBO or 23

local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )

local M = {}

-- Guard against Dota 2 invalid order (70) "Item cannot be sold" & (68) "Can't pick up item, no room in inventory"
local UNSELLABLE_ITEMS = {
	item_aegis = true,
	item_rapier = true,
	item_gem = true,
	item_cheese = true,
	item_refresher_shard = true,
	item_roshans_banner = true,
	item_moon_shard = true,
	item_tpscroll = true,
	item_tango_single = true,
	item_famango = true,
	item_great_famango = true,
	item_greater_famango = true,
	item_grisgris = true,
	item_foragers_kit = true,
	item_foragers_health = true,
	item_foragers_mana = true,
	item_foragers_stats = true,
	item_tier1_token = true,
	item_tier2_token = true,
	item_tier3_token = true,
	item_tier4_token = true,
	item_tier5_token = true,
	item_revenants_brooch = true,
	item_medallion_of_courage = true,
	item_ultimate_scepter_roshan = true,
	item_aghanims_shard_roshan = true,
	item_recipe_fallen_sky = true,
	item_recipe_trident = true,
	item_ward_observer = true,
	item_ward_sentry = true,
	item_ward_dispenser = true,
	item_dormant_curio = true,
}

local MAIN_ONLY_PICKUP_ITEMS = {
	item_aegis = true,
	item_rapier = true,
	item_gem = true,
	item_roshans_banner = true,
	item_cheese = true,
	item_refresher_shard = true,
}

M.UNSELLABLE_ITEMS = UNSELLABLE_ITEMS
M.MAIN_ONLY_PICKUP_ITEMS = MAIN_ONLY_PICKUP_ITEMS

function M.HasEmptyMainSlot(hBot)
	for slot = 0, 5 do
		if hBot:GetItemInSlot(slot) == nil then
			return true
		end
	end
	return false
end

function M.CanSafelySellItem(hBot, hItem)
	if hBot == nil or hItem == nil or hItem:IsNull() or not hBot:IsAlive() then return false end
	-- Exact shop trigger: DistanceFromFountain()/DistanceFromSecretShop() == 0 inside shop zone (>0 rejects with order 70)
	if GetGameMode() ~= 23 and hBot:DistanceFromFountain() > 0 and hBot:DistanceFromSecretShop() > 0 then
		return false
	end
	local name = hItem:GetName()
	if name == nil or UNSELLABLE_ITEMS[name] then return false end
	if string.find(name, 'token') or string.find(name, 'famango') or string.find(name, 'foragers') or string.find(name, 'enhancement_') then
		return false
	end
	local cost = GetItemCost(name) or 0
	if cost <= 0 then return false end
	return true
end

function M.SafeSellItem(hBot, hItem)
	if M.CanSafelySellItem(hBot, hItem) then
		hBot:ActionImmediate_SellItem(hItem)
		return true
	end
	return false
end

function M.SetPairedItems(bot, itemList)
	if itemList == nil then return end
	for i = 2 , #itemList, 2
	do
		local nNewSlot = bot:FindItemSlot( itemList[i - 1] )
		local nOldSlot = bot:FindItemSlot( itemList[i] )
		if nNewSlot >= 0 and nOldSlot >= 0
		then
			M.SafeSellItem( bot, bot:GetItemInSlot( nOldSlot ) )
		end
	end
end

function M.ManageInventoryAndSelling(bot, state)
	local currentTime = state.currentTime
	local botLevel = state.botLevel
	local botWorth = state.botWorth
	local botMode = state.botMode
	local botDistanceFromFountain = state.botDistanceFromFountain

	-- Ward slot management for supports (pos 4/5):
	-- Move wards to backpack when not actively warding to free up a main slot.
	-- Move them back to main inventory when entering ward mode (mode_ward_generic scans slots 0..8!).
	if bot:IsAlive() and J.GetPosition(bot) >= 4 and currentTime > (bot._lastWardSwapTime or 0) + 3 then
		local bIsWarding = botMode == BOT_MODE_WARD
		local tWardNames = { 'item_ward_observer', 'item_ward_sentry', 'item_ward_dispenser' }

		for _, wardName in ipairs(tWardNames) do
			local wardSlot = bot:FindItemSlot(wardName)
			if wardSlot >= 0 then
				if bIsWarding then
					-- Move ward from backpack (6-8) to main inventory (free slot first, else cheapest non-boots item)
					if wardSlot >= 6 and wardSlot <= 8 then
						local targetMain = nil
						for mainSlot = 0, 5 do
							if bot:GetItemInSlot(mainSlot) == nil then
								targetMain = mainSlot
								break
							end
						end
						if targetMain == nil then
							local minCost = 999999
							for mainSlot = 0, 5 do
								local it = bot:GetItemInSlot(mainSlot)
								if it ~= nil then
									local n = it:GetName()
									if n ~= 'item_aegis' and n ~= 'item_rapier' and n ~= 'item_gem'
									and not string.find(n, 'boots') and n ~= 'item_power_treads' and n ~= 'item_guardian_greaves' then
										local c = GetItemCost(n) or 99999
										if c < minCost then
											minCost = c
											targetMain = mainSlot
										end
									end
								end
							end
						end
						if targetMain ~= nil then
							if bot:ActionImmediate_SwapItems(wardSlot, targetMain) then
								bot._lastWardSwapTime = currentTime
								bot._wardSwapReadyAt = (botDistanceFromFountain > 0 and bot:DistanceFromSecretShop() > 0) and (currentTime + 6.25) or 0
							end
							break
						end
					end
				else
					-- Only stash wards to backpack when all 6 main slots are full (otherwise keep ready in main!)
					if wardSlot >= 0 and wardSlot <= 5 and not M.HasEmptyMainSlot(bot) then
						for bpSlot = 6, 8 do
							local bpItem = bot:GetItemInSlot(bpSlot)
							if bpItem == nil then
								if bot:ActionImmediate_SwapItems(wardSlot, bpSlot) then
									bot._lastWardSwapTime = currentTime
								end
								break
							end
						end
					end
				end
			end
		end
	end

	if ( GetGameMode() ~= 23 and botLevel > 6 and currentTime > bot.fullInvCheck + 1.0
		and (botDistanceFromFountain <= 200 or bot:DistanceFromSecretShop() <= 200 ))
		or ( GetGameMode() == 23 and botLevel > 9 and currentTime > bot.fullInvCheck + 1.0 )
	then
		local emptySlot = Item.GetEmptyInventoryAmount( bot )
		local slotToSell = nil

		local preEmpty = 2
		if botLevel <= 17 then preEmpty = 1 end
		if emptySlot <= preEmpty - 1
		then
			for i = 1, #Item['tEarlyItem']
			do
				local itemName = Item['tEarlyItem'][i]
				local itemSlot = bot:FindItemSlot( itemName )
				if itemSlot >= 0 and itemSlot <= 8
				then
					slotToSell = itemSlot
					break
				end
			end
		end


		if botWorth > 10000
			and bot:GetItemInSlot( 6 ) ~= nil
			and bot:GetItemInSlot( 7 ) ~= nil
		then
			local wand = bot:FindItemSlot( "item_magic_wand" )
			local assitItem = bot:FindItemSlot( "item_infused_raindrop" )
			if assitItem < 0 then assitItem = bot:FindItemSlot( "item_bracer" ) end
			if assitItem < 0 then assitItem = bot:FindItemSlot( "item_null_talisman" ) end
			if assitItem < 0 then assitItem = bot:FindItemSlot( "item_wraith_band" ) end
			if assitItem >= 0
				and wand >= 6
				and wand <= 8
			then
				slotToSell = assitItem
			end
		end

		if slotToSell ~= nil
		then
			M.SafeSellItem( bot, bot:GetItemInSlot( slotToSell ) )
		end

		bot.fullInvCheck = currentTime
	end

	--出售过渡装备
	local countEmptyBackpack = Utils.CountBackpackEmptySpace(bot)
	if currentTime > bot.sell_time + 0.5
		and countEmptyBackpack <= 2
		and ( GetGameMode() == GAMEMODE_TURBO or botDistanceFromFountain <= 100 or bot:DistanceFromSecretShop() <= 100 )
	then
		bot.sell_time = currentTime

		-- default list
		M.SetPairedItems(bot, Item.sSellList)
		-- specific list
		M.SetPairedItems(bot, state.sItemSellList)

		if botWorth > 23000 then
			if Item.HasItem( bot, "item_hand_of_midas" ) then
				M.SafeSellItem( bot, bot:GetItemInSlot(bot:FindItemSlot('item_hand_of_midas')) )
			end
		end

		if (currentTime > 18 * 60 or botWorth > 20000)
			and ( Item.HasItem( bot, "item_travel_boots" ) or Item.HasItem( bot, "item_travel_boots_2" ) )
		then
			for i = 1, #Item['tEarlyBoots']
			do
				local bootsSlot = bot:FindItemSlot( Item['tEarlyBoots'][i] )
				if bootsSlot >= 0
				then
					M.SafeSellItem( bot, bot:GetItemInSlot( bootsSlot ) )
				end
			end
		end
	end

	if Item.HasItem(bot, 'item_mask_of_madness')
	and Item.HasItem(bot, 'item_satanic')
	then
		M.SafeSellItem( bot, bot:GetItemInSlot(bot:FindItemSlot('item_mask_of_madness')) )
	end

	-- Cores drop normal/great lotuses after 30min to free up slots for real items.
	-- Greater lotus (item_greater_famango) is kept by everyone — too valuable to drop.
	if bot:IsAlive() and currentTime > 30 * 60 and J.IsCore(bot) then
		local tDropLotus = { 'item_famango', 'item_great_famango' }
		for _, lotusName in ipairs(tDropLotus) do
			local slot = bot:FindItemSlot(lotusName)
			if slot >= 0 then
				bot:Action_DropItem(bot:GetItemInSlot(slot), bot:GetLocation())
				print("[Item] Core "..state.botName.." dropped "..lotusName.." (past 30min)")
			end
		end
	end
end

return M
