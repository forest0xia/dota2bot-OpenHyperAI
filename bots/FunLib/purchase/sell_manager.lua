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

local EARLY_BOOT_SET = {
	item_boots = true, item_phase_boots = true, item_power_treads = true,
	item_tranquil_boots = true, item_arcane_boots = true,
}
local UPGRADED_BOOT_SET = {
	item_travel_boots = true, item_travel_boots_2 = true,
	item_guardian_greaves = true, item_boots_of_bearing = true, item_berserkers_sabatons = true,
}

local BOOT_TIER_RANK = {
	item_boots = 1,
	item_phase_boots = 2, item_power_treads = 2, item_tranquil_boots = 2, item_arcane_boots = 2,
	item_guardian_greaves = 3, item_boots_of_bearing = 3, item_berserkers_sabatons = 3,
	item_travel_boots = 4, item_travel_boots_2 = 5,
}

local function HasRealUpgradedBoots(hBot)
	for slot = 0, 8 do
		local it = hBot:GetItemInSlot(slot)
		if it ~= nil and not it:IsNull() and UPGRADED_BOOT_SET[it:GetName()] then
			return true
		end
	end
	return false
end

local function HasEqualOrBetterOtherBoot(hBot, hItem)
	local myTier = BOOT_TIER_RANK[hItem:GetName()] or 0
	if myTier <= 0 then return false end
	for slot = 0, 8 do
		local it = hBot:GetItemInSlot(slot)
		if it ~= nil and not it:IsNull() and it ~= hItem then
			if (BOOT_TIER_RANK[it:GetName()] or 0) >= myTier then
				return true
			end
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
	-- Ironclad sole-boots protection: NEVER sell the sole pair of boots, but ALWAYS allow selling duplicate/excess boots!
	if EARLY_BOOT_SET[name] and not HasRealUpgradedBoots(hBot) and not HasEqualOrBetterOtherBoot(hBot, hItem) then
		return false
	end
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

local KEEP_WHILE_SLOTS_FREE = {
	item_magic_wand = true, item_bottle = true, item_quelling_blade = true,
	item_bracer = true, item_wraith_band = true, item_null_talisman = true,
	item_orb_of_corrosion = true, item_falcon_blade = true, item_blood_grenade = true,
}

local CONSUMABLE_ITEMS = {
	item_tango = true, item_tango_single = true, item_flask = true,
	item_clarity = true, item_enchanted_mango = true, item_faerie_fire = true,
	item_blood_grenade = true, item_dust = true, item_smoke_of_deceit = true,
	item_ward_observer = true, item_ward_sentry = true, item_ward_dispenser = true,
	item_tpscroll = true, item_infused_raindrop = true,
}

local BETWEEN_TARGET_TRANSITIONAL = {
	'item_branches', 'item_gauntlets', 'item_slippers', 'item_mantle', 'item_circlet',
	'item_orb_of_venom', 'item_blight_stone', 'item_quelling_blade',
	'item_bracer', 'item_null_talisman', 'item_wraith_band', 'item_soul_ring',
	'item_magic_stick', 'item_magic_wand', 'item_bottle',
}

local BETWEEN_TARGET_LEFTOVER_CONSUMABLES = {
	'item_faerie_fire', 'item_clarity', 'item_tango', 'item_flask',
	'item_blood_grenade', 'item_infused_raindrop',
}

local function IsProtectedByCurrentTarget(bot, itemName)
	if itemName == nil then return false end
	if bot.currBuyingProtectedSet ~= nil and bot.currBuyingProtectedSet[itemName] then return true end
	if bot.currBuyingRequiredCounts ~= nil and bot.currBuyingRequiredCounts[itemName] ~= nil then return true end
	return false
end

-- Called ONLY after completing a major item and BEFORE starting the next major item!
-- Ensures `GetTotalFreeSlots(bot) >= ComputeTargetPeakExtraSlots(bot, nextTarget)` upfront
-- so we NEVER sell ANY consumable mid-recipe!
function M.AdjustInventoryBetweenTargets(bot, state, solver, nextTarget)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or nextTarget == nil then return false end
	local inShopNow = (GetGameMode() == GAMEMODE_TURBO)
		or (bot:DistanceFromFountain() == 0)
		or (bot:DistanceFromSecretShop() == 0)
	if not inShopNow then return false end

	-- First apply hero's paired sell transitions (e.g. sell quelling_blade after blink, bracer after bkb)
	M.SetPairedItems(bot, Item.sSellList)
	M.SetPairedItems(bot, state.sItemSellList)

	local peakNeeded = solver.ComputeTargetPeakExtraSlots(bot, nextTarget)
	local freeSlots = solver.GetTotalFreeSlots(bot)
	if freeSlots >= peakNeeded then return true end

	local nextProt = solver.BuildProtectedSetForTarget(nextTarget)
	local currentTime = state.currentTime or DotaTime()
	local botWorth = state.botWorth or 0

	-- Pass 1: sell obsolete non-consumable transitional gear not needed by nextTarget
	for _, itemName in ipairs(BETWEEN_TARGET_TRANSITIONAL) do
		if freeSlots >= peakNeeded then break end
		if not nextProt[itemName] then
			local skipTooEarly = (itemName == 'item_quelling_blade' and currentTime < 12 * 60)
				or (itemName == 'item_bottle' and (currentTime < 20 * 60 or botWorth < 12000))
				or (itemName == 'item_magic_wand' and botWorth < 5500 and freeSlots >= 2)
			if not skipTooEarly then
				for _ = 1, 4 do
					if freeSlots >= peakNeeded then break end
					local slot = bot:FindItemSlot(itemName)
					if slot >= 0 and slot <= 14 and M.SafeSellItem(bot, bot:GetItemInSlot(slot)) then
						freeSlots = freeSlots + 1
					else
						break
					end
				end
			end
		end
	end

	-- Pass 2: ONLY between major items (NEVER mid-recipe!), if STILL short of peakNeeded,
	-- trim leftover laning consumables (never wards, smoke, or dust!) to fit the next major item cleanly.
	if freeSlots < peakNeeded then
		for _, cName in ipairs(BETWEEN_TARGET_LEFTOVER_CONSUMABLES) do
			if freeSlots >= peakNeeded then break end
			if not nextProt[cName] then
				local keepActiveSalve = (cName == 'item_flask' and currentTime < 12 * 60 and J.GetHP(bot) < 0.72)
				if not keepActiveSalve then
					local slot = bot:FindItemSlot(cName)
					if slot >= 0 and slot <= 14 then
						if M.SafeSellItem(bot, bot:GetItemInSlot(slot)) then
							freeSlots = freeSlots + 1
						end
					end
				end
			end
		end
	end

	return true
end

function M.SetPairedItems(bot, itemList)
	if itemList == nil then return end
	local emptySlots = Item.GetEmptyInventoryAmount(bot)
	for i = 2 , #itemList, 2
	do
		local oldName = itemList[i]
		local nNewSlot = bot:FindItemSlot( itemList[i - 1] )
		local nOldSlot = bot:FindItemSlot( oldName )
		if nNewSlot >= 0 and nOldSlot >= 0
		and not CONSUMABLE_ITEMS[oldName]
		and not IsProtectedByCurrentTarget(bot, oldName)
		and (not KEEP_WHILE_SLOTS_FREE[oldName] or emptySlots <= 1)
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

	local inShopNow = (botDistanceFromFountain == 0 or bot:DistanceFromSecretShop() == 0)
	local emptySlotNow = Item.GetEmptyInventoryAmount( bot )
	local fullEmergency = (emptySlotNow == 0 and inShopNow and currentTime > bot.fullInvCheck + 0.25)
	if fullEmergency
		or ( GetGameMode() ~= 23 and botLevel > 6 and currentTime > bot.fullInvCheck + 1.0
		and (botDistanceFromFountain <= 200 or bot:DistanceFromSecretShop() <= 200 ))
		or ( GetGameMode() == 23 and botLevel > 9 and currentTime > bot.fullInvCheck + 1.0 )
	then
		local emptySlot = emptySlotNow
		local slotToSell = nil

		local preEmpty = 2
		if botLevel <= 17 then preEmpty = 1 end
		if emptySlot <= preEmpty - 1
		then
			-- HARD INVARIANT: NEVER sell ANY consumable mid-recipe (or during routine slot cleanup)!
			-- Only obsolete non-consumable transitional gear not required by the current target may be sold here.
			for i = 1, #Item['tEarlyItem']
			do
				local itemName = Item['tEarlyItem'][i]
				if not CONSUMABLE_ITEMS[itemName] and not IsProtectedByCurrentTarget(bot, itemName) then
					local itemSlot = bot:FindItemSlot( itemName )
					if itemSlot >= 0 and itemSlot <= 8 then
						slotToSell = itemSlot
						break
					end
				end
			end
			-- Emergency 9/9 non-consumable transitional breaker (NEVER consumables like dust/tango/wards!)
			-- Also allow Pos 4/5 supports (who rarely exceed 6500 NW) to clear junk branches/spare stick for free wards!
			if slotToSell == nil and fullEmergency and (botWorth >= 6500 or bot:GetGold() >= 1200 or J.GetPosition(bot) >= 4) then
				local emergencyList = {
					'item_branches', 'item_magic_stick', 'item_quelling_blade', 'item_orb_of_venom', 'item_blight_stone',
					'item_circlet', 'item_slippers', 'item_gauntlets', 'item_mantle',
					'item_bracer', 'item_null_talisman', 'item_wraith_band', 'item_magic_wand',
				}
				for _, eName in ipairs(emergencyList) do
					if not IsProtectedByCurrentTarget(bot, eName)
					and (eName ~= 'item_magic_stick' or bot:FindItemSlot('item_magic_wand') >= 0) then
						local eSlot = bot:FindItemSlot(eName)
						if eSlot >= 0 and eSlot <= 8 then
							slotToSell = eSlot
							break
						end
					end
				end
			end
		end


		if botWorth > 10000
			and bot:GetItemInSlot( 6 ) ~= nil
			and bot:GetItemInSlot( 7 ) ~= nil
		then
			local wand = bot:FindItemSlot( "item_magic_wand" )
			local assitItem = bot:FindItemSlot( "item_bracer" )
			if assitItem < 0 then assitItem = bot:FindItemSlot( "item_null_talisman" ) end
			if assitItem < 0 then assitItem = bot:FindItemSlot( "item_wraith_band" ) end
			if assitItem >= 0
				and not IsProtectedByCurrentTarget(bot, bot:GetItemInSlot(assitItem):GetName())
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

		-- Clean orphaned magic wand recipe past 14m if magic_stick is absent and we aren't actively building wand
		if currentTime > 14 * 60 and bot.currBuyingItemInPurchaseList ~= 'item_magic_wand' then
			local rwSlot = bot:FindItemSlot('item_recipe_magic_wand')
			if rwSlot >= 0 and rwSlot <= 8 and bot:FindItemSlot('item_magic_stick') < 0 then
				M.SafeSellItem( bot, bot:GetItemInSlot( rwSlot ) )
			end
		end

		-- Clean orphaned extra magic_stick (when magic_wand already built) and lingering 50g branches / junk components
		-- whenever standing in shop so cores always have Aegis/component room and supports always have free-ward room!
		local hasWandAlready = bot:FindItemSlot('item_magic_wand') >= 0
		if hasWandAlready and not IsProtectedByCurrentTarget(bot, 'item_magic_stick') then
			local dupStick = bot:FindItemSlot('item_magic_stick')
			if dupStick >= 0 and dupStick <= 8 then M.SafeSellItem(bot, bot:GetItemInSlot(dupStick)) end
		end
		local totalEmptyShop = Item.GetEmptyInventoryAmount(bot) + Utils.CountBackpackEmptySpace(bot)
		if (currentTime > 12 * 60 and (hasWandAlready or totalEmptyShop <= 3)) or totalEmptyShop <= 2 then
			local junkToClean = (currentTime > 18 * 60 and totalEmptyShop <= 2)
				and { 'item_branches', 'item_magic_stick', 'item_circlet', 'item_slippers', 'item_gauntlets', 'item_mantle' }
				or { 'item_branches' }
			for _, jName in ipairs(junkToClean) do
				if not IsProtectedByCurrentTarget(bot, jName) then
					for _ = 1, 2 do
						local jSlot = bot:FindItemSlot(jName)
						if jSlot >= 0 and jSlot <= 8 then
							M.SafeSellItem(bot, bot:GetItemInSlot(jSlot))
						else
							break
						end
					end
				end
			end
		end

		if (currentTime > 18 * 60 or botWorth > 20000)
			and HasRealUpgradedBoots( bot )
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

		-- Sell any accidental duplicate boots (keep single highest-tier boot; exempt raw item_boots if actively building travel_boots)
		local bestBootSlot, bestBootTier = -1, 0
		for s = 0, 8 do
			local it = bot:GetItemInSlot(s)
			if it ~= nil and not it:IsNull() then
				local rk = BOOT_TIER_RANK[it:GetName()] or 0
				if rk > bestBootTier then bestBootTier, bestBootSlot = rk, s end
			end
		end
		if bestBootSlot >= 0 then
			for s = 0, 8 do
				if s ~= bestBootSlot then
					local it = bot:GetItemInSlot(s)
					if it ~= nil and not it:IsNull() then
						local nm = it:GetName()
						local rk = BOOT_TIER_RANK[nm] or 0
						if rk > 0 and rk <= bestBootTier
						and not (nm == 'item_boots' and bot.currBuyingItemInPurchaseList == 'item_travel_boots') then
							M.SafeSellItem(bot, it)
						end
					end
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
