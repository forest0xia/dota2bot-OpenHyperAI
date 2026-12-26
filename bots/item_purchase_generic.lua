local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

if GAMEMODE_ARDM == nil then GAMEMODE_ARDM = 20 end
local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
local Role = require( GetScriptDirectory()..'/FunLib/aba_role' )
local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Utils = require( GetScriptDirectory()..'/FunLib/utils')
local CounterItems = require( GetScriptDirectory()..'/FunLib/aba_counter_items')

local X = {}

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

local function HasEmptyMainSlot(hBot)
	for slot = 0, 5 do
		if hBot:GetItemInSlot(slot) == nil then
			return true
		end
	end
	return false
end

local function CanSafelySellItem(hBot, hItem)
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

local function SafeSellItem(hBot, hItem)
	if CanSafelySellItem(hBot, hItem) then
		hBot:ActionImmediate_SellItem(hItem)
		return true
	end
	return false
end

if bot:IsInvulnerable()
	or not bot:IsHero()
	or bot:IsIllusion()
then
	return
end

local BotBuild = require( GetScriptDirectory() .. "/BotLib/" .. string.gsub( botName, "npc_dota_", "" ) )

if BotBuild == nil then return end

bot.purchaseListInReverseOrder = {}
bot.currBuyingItemInPurchaseList = nil
bot.currBuyingBasicItem = nil
bot.currBuyingBasicItemList = {}
bot.currBuyingBasicItemRefList = {}

-- track required counts of components to avoid overbuying and to allow re-buying only when missing
bot.currBuyingRequiredCounts = nil         -- map[item_name] = required_count for the current target item
bot._lastPurchaseAttempt = { name = nil, t = -999 }

bot.rebuildCount = 0
bot.SecretShop = false

local sPurchaseList = BotBuild['sBuyList']
local sItemSellList = BotBuild['sSellList']


if sPurchaseList == nil then
	print("[ERROR] Can't load purchase list for: " .. botName)
	if debug and debug.traceback then print("Stack Trace:", debug.traceback()) end
	return
end

for i = 1, #sPurchaseList
 do
	bot.purchaseListInReverseOrder[i] = sPurchaseList[#sPurchaseList - i + 1]
end

bot.sell_time = -90
local check_time = -90

bot.countInvCheck = 0

bot.lastItemToBuy = nil
bot.bPurchaseFromSecret = false
bot.hasBuyShard = true
local itemCost = 0
local courier = nil
local t3AlreadyDamaged = false
local t3Check = -90

bot.lastInvCheck = -90
bot.fullInvCheck = -90
bot.switchTime = 0
bot.hasBuyClarity = false
local lastBootsCheck = -90
local buyBootsStatus = false
local buyRD = false

local buyWardTime = -999

local buyBookTime = 0

local initSmoke = false

local currentTime, botLevel, botGold, botWorth, botMode, botHP, botCourierValue, botStashValue, botDistanceFromFountain

-- utilities for counting/need detection
local function _countOwnedEverywhere(unit, itemName)
	local count = 0
	for slot = 0, 14 do
		local it = unit:GetItemInSlot(slot)
		if it ~= nil and it:GetName() == itemName then count = count + 1 end
	end
	-- we cannot reliably inspect courier bags here; use conservative logic elsewhere.
	return count
end

local function _buildRequiredCounts(list)
	local m = {}
	for _, n in ipairs(list) do
		m[n] = (m[n] or 0) + 1
	end
	return m
end

-- Recursively expand the FULL base-component recipe for a target item WITHOUT deducting already-owned items.
-- Fixes the dual-component deadlock (e.g. item_magic_wand requiring 2x item_branches when 1x is already owned,
-- where Item.GetBasicItems returned only 1x branch and _stillNeeds saw have(1) < required(1) == false!).
local function _expandFullBasicRecipe(itemName, outList, depth)
	if itemName == nil or (depth or 0) > 8 then return end
	local sub = Item[itemName]
	if type(sub) == "table" and #sub > 0 then
		for i = 1, #sub do
			_expandFullBasicRecipe(sub[i], outList, (depth or 0) + 1)
		end
	else
		outList[#outList + 1] = itemName
	end
end

local function _buildMissingComponentsForTarget(unit, targetItem)
	if targetItem == nil or Item.IsItemInHero(targetItem) then
		return {}, {}
	end
	local fullFlat = {}
	_expandFullBasicRecipe(targetItem, fullFlat, 0)
	local reqCounts = _buildRequiredCounts(fullFlat)

	-- Track how many of each basic component the hero already owns across slots 0..14 (including already-built sub-composites!)
	local ownedCounts = {}
	for slot = 0, 14 do
		local it = unit:GetItemInSlot(slot)
		if it ~= nil then
			local eqName = it:GetName()
			if reqCounts[eqName] then
				ownedCounts[eqName] = (ownedCounts[eqName] or 0) + 1
			else
				-- Check if an owned composite item is itself a direct/nested sub-recipe of targetItem (e.g. urn inside spirit_vessel)
				local subFlat = {}
				_expandFullBasicRecipe(eqName, subFlat, 0)
				if #subFlat > 1 then
					local allInTarget = true
					local subCounts = _buildRequiredCounts(subFlat)
					for k, cnt in pairs(subCounts) do
						if (reqCounts[k] or 0) < (ownedCounts[k] or 0) + cnt then
							allInTarget = false
							break
						end
					end
					if allInTarget then
						for k, cnt in pairs(subCounts) do
							ownedCounts[k] = (ownedCounts[k] or 0) + cnt
						end
					end
				end
			end
		end
	end

	local missing = {}
	local remainingOwned = {}
	for k, v in pairs(ownedCounts) do remainingOwned[k] = v end
	for i = 1, #fullFlat do
		local comp = fullFlat[i]
		if (remainingOwned[comp] or 0) > 0 then
			remainingOwned[comp] = remainingOwned[comp] - 1
		else
			missing[#missing + 1] = comp
		end
	end

	-- Reverse order so tail-popping buys components in natural recipe order (or spreads cleanly)
	local buyStack = {}
	for i = #missing, 1, -1 do
		buyStack[#buyStack + 1] = missing[i]
	end
	return buyStack, reqCounts
end

local UPGRADED_BOOTS_LIST = {
	'item_phase_boots', 'item_power_treads', 'item_tranquil_boots', 'item_arcane_boots',
	'item_guardian_greaves', 'item_travel_boots', 'item_travel_boots_2',
	'item_boots_of_bearing', 'item_berserkers_sabatons',
}

local function _hasUpgradedBoots(hBot)
	for i = 1, #UPGRADED_BOOTS_LIST do
		if hBot:FindItemSlot(UPGRADED_BOOTS_LIST[i]) >= 0 then
			return true
		end
	end
	return false
end

-- Items that should never be re-bought in ARDM after hero swap
-- (early game consumables / cheap items that waste gold mid-late game)
local tARDMNeverRebuy = {
	item_tango = true, item_double_tango = true, item_clarity = true,
	item_faerie_fire = true, item_enchanted_mango = true, item_flask = true,
	item_blood_grenade = true, item_branches = true, item_double_branches = true,
	item_quelling_blade = true, item_magic_stick = true,
	item_magic_wand = true, item_recipe_magic_wand = true,
	item_infused_raindrop = true, item_orb_of_venom = true,
	item_blight_stone = true, item_orb_of_frost = true,
	item_gauntlets = true, item_slippers = true, item_mantle = true,
	item_circlet = true, item_ring_of_protection = true,
	item_bracer = true, item_wraith_band = true, item_null_talisman = true,
	item_soul_ring = true,
}

local function _stillNeeds(itemName)
	-- Don't buy a second pair of basic boots if we already have upgraded boots.
	-- BUT allow buying item_boots when it's a COMPONENT of the current build target
	-- (e.g., building power_treads needs item_boots as a component — don't skip it).
	if itemName == 'item_boots' then
		local currentTarget = bot.currBuyingItemInPurchaseList
		-- Only skip if we have upgraded boots AND the current target is NOT a boots upgrade
		-- (i.e., we're not building treads/arcane/tranquil/phase from basic boots)
		local tBootsUpgrades = {
			item_power_treads = true, item_phase_boots = true,
			item_arcane_boots = true, item_tranquil_boots = true,
			item_travel_boots = true, item_travel_boots_2 = true,
			item_guardian_greaves = true, item_boots_of_bearing = true,
			item_berserkers_sabatons = true,
		}
		if Item.HasBootsInMainSolt(bot) and not tBootsUpgrades[currentTarget] then
			return false
		end
	end
	-- In ARDM after laning phase, skip early game items that shouldn't be re-bought
	if GetGameMode() == GAMEMODE_ARDM and DotaTime() > 2 * 60 and tARDMNeverRebuy[itemName] then
		return false
	end
	if not bot.currBuyingRequiredCounts then return true end
	local required = bot.currBuyingRequiredCounts[itemName]
	if not required then return true end
	local have = _countOwnedEverywhere(bot, itemName)
	return have < required
end

local function _popIfNoLongerNeeded()
	while #bot.currBuyingBasicItemList > 0 do
		local name = bot.currBuyingBasicItemList[#bot.currBuyingBasicItemList]
		if _stillNeeds(name) then
			return name
		else
			-- drop this component from the queue; already satisfied (owned/picked earlier)
			bot.currBuyingBasicItemList[#bot.currBuyingBasicItemList] = nil
		end
	end
	return nil
end

local function _antiSpamPurchase(name)
	local t = DotaTime()
	if bot._lastPurchaseAttempt.name == name and t - bot._lastPurchaseAttempt.t < 0.4 then
		return true -- skip this frame
	end
	bot._lastPurchaseAttempt.name, bot._lastPurchaseAttempt.t = name, t
	return false
end

local function HasSufficientTp()
	local tCharges = Item.GetItemCharges( bot, 'item_tpscroll' )
	return tCharges >= 2
		or (tCharges >= 1 and Item.HasItem( bot, 'item_travel_boots' ))
		or (tCharges >= 1 and Item.HasItem( bot, 'item_travel_boots_2' ))
end

local function ClearCurrBuyingBasicItemList()
	-- NOTE: despite its name, this function was used as "pop last component";
	-- keep behavior to avoid regressions.
	bot.countInvCheck = 0
	bot.currBuyingBasicItem = nil
	bot.currBuyingBasicItemList[#bot.currBuyingBasicItemList] = nil
end

-- safe pop entire state when finishing/abandoning a composite item
local function _resetCurrentTarget()
	bot.countInvCheck = 0
	bot.currBuyingItemInPurchaseList = nil
	bot.currBuyingBasicItem = nil
	bot.currBuyingBasicItemList = {}
	bot.currBuyingBasicItemRefList = {}
	bot.currBuyingRequiredCounts = nil
end

local function GeneralPurchase()

	if bot.lastItemToBuy ~= bot.currBuyingBasicItem
	then
		bot.lastItemToBuy = bot.currBuyingBasicItem
		bot:SetNextItemPurchaseValue( GetItemCost( bot.currBuyingBasicItem ) )
		bot.bPurchaseFromSecret = IsItemPurchasedFromSecretShop( bot.currBuyingBasicItem )
		itemCost = GetItemCost( bot.currBuyingBasicItem )
	end

	if bot.currBuyingBasicItem == "item_infused_raindrop"
		or bot.currBuyingBasicItem == "item_tome_of_knowledge"
		or bot.currBuyingBasicItem == "item_flask"
	then
		if GetItemStockCount( bot.currBuyingBasicItem ) <= 0
		then
			ClearCurrBuyingBasicItemList()
			return
		end
	end

	-- if current last component is already satisfied (picked up or bought earlier), skip it
	local neededHead = _popIfNoLongerNeeded()
	if not neededHead then return end -- nothing left; higher-level loop will progress/retarget
	bot.currBuyingBasicItem = neededHead
	if _antiSpamPurchase(bot.currBuyingBasicItem) then return end

	local cost = itemCost

	if bot.lastItemToBuy == 'item_boots'
		and bot.currBuyingItemInPurchaseList == 'item_travel_boots'
		and Item.HasBootsInMainSolt( bot )
	then
		cost = GetItemCost( 'item_travel_boots' )
	end

	if bot:GetLevel() >= 18
		and t3AlreadyDamaged == false
		and DotaTime() > t3Check + 1.0
	then

		for i = 2, 8, 3
		do
			local tower = GetTower( GetTeam(), i )
			if tower == nil or tower:GetHealth() / tower:GetMaxHealth() < 0.3
			then
				t3AlreadyDamaged = true
				break
			end
		end


		for i = 1, 7, 3
		do
			local tower = GetTower( GetTeam(), i )
			if tower ~= nil
				and tower:IsAlive()
			then
				t3AlreadyDamaged = false
				break
			end
		end


		for i = 9, 10, 1
		do
			local tower = GetTower( GetTeam(), i )
			if tower == nil
				or tower:GetHealth() / tower:GetMaxHealth() < 0.9
			then
				t3AlreadyDamaged = true
				break
			end
		end


		if DotaTime() >= 54 * 60 then t3AlreadyDamaged = true end

		t3Check = DotaTime()

	elseif t3AlreadyDamaged == true
			and bot:GetBuybackCooldown() <= 10
	then
		cost = itemCost + bot:GetBuybackCost() + bot:GetNetWorth() / 40 - 300
	end

	--如果只剩下一个小配件则不留
	if #bot.currBuyingBasicItemList == 1
		or Role.IsPvNMode()
	then
		cost = itemCost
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
		ClearCurrBuyingBasicItemList()
		return
	end

	--达到金钱需要时购物
	if bot:GetGold() >= cost
		and bot:GetItemInSlot( 14 ) == nil
	then

		if courier == nil
		then
			courier = bot.theCourier
		end

		--当信使购买神秘商店物品后
		if bot.SecretShop
			and courier ~= nil
			and courier:DistanceFromSecretShop() == 0
		then
			local res = courier:ActionImmediate_PurchaseItem(bot.currBuyingBasicItem)
			if res == PURCHASE_ITEM_SUCCESS then
				ClearCurrBuyingBasicItemList()
				bot.SecretShop = false
				return
			elseif GetItemStockCount(bot.currBuyingBasicItem) < 1 then
				-- out of stock → don’t block the queue
				ClearCurrBuyingBasicItemList()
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
					ClearCurrBuyingBasicItemList()
					bot.SecretShop = false
					return
				else
					if GetItemStockCount(bot.currBuyingBasicItem ) < 1 then
						-- out of stock, skip that item.
						ClearCurrBuyingBasicItemList()
						bot.SecretShop = false
					else
						print( botName.." 未能购买物品 "..bot.currBuyingBasicItem.." : "..tostring( bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem ) ) )
					end
				end
			end
		end
	else
		bot.SecretShop = false
	end
end

--加速模式购物逻辑
local function TurboModeGeneralPurchase()

	-- ensure the current head is still needed (dedupe)
	local neededHead = _popIfNoLongerNeeded()
	if not neededHead then return end
	bot.currBuyingBasicItem = neededHead
	if _antiSpamPurchase(bot.currBuyingBasicItem) then return end

	if bot.lastItemToBuy ~= bot.currBuyingBasicItem
	then
		bot.lastItemToBuy = bot.currBuyingBasicItem
		bot:SetNextItemPurchaseValue( GetItemCost( bot.currBuyingBasicItem ) )
		itemCost = GetItemCost( bot.currBuyingBasicItem )
		bot.lastItemToBuy = bot.currBuyingBasicItem
	end

	if bot.currBuyingBasicItem == "item_infused_raindrop"
		or bot.currBuyingBasicItem == "item_tome_of_knowledge"
	then
		if GetItemStockCount( bot.currBuyingBasicItem ) <= 0
		then
			ClearCurrBuyingBasicItemList()
			return
		end
	end

	local cost = itemCost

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
		ClearCurrBuyingBasicItemList()
		return
	end

	if bot:GetGold() >= cost
		and bot:GetItemInSlot( 14 ) == nil
	then
		if bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem ) == PURCHASE_ITEM_SUCCESS
		then
			ClearCurrBuyingBasicItemList()
			return
		else
			if GetItemStockCount(bot.currBuyingBasicItem ) < 1 then
				-- out of stock, skip that item.
				ClearCurrBuyingBasicItemList()
			else
				print( botName.." 未能购买物品 "..bot.currBuyingBasicItem.." : "..tostring( bot:ActionImmediate_PurchaseItem( bot.currBuyingBasicItem ) ) )
			end
		end
	end
end

function ItemPurchaseThink()
	currentTime = DotaTime()

	-- ARDM: detect stale hero instance and rebuild purchase list on hero swap
	local isStale, freshBot, freshName = J.IsStaleARDMHero(bot, botName)
	if isStale then return end
	if freshName ~= botName then
		if not freshBot:IsAlive() then return end
		print("[ARDM] Item purchase: hero changed from "..botName.." to "..freshName)
		bot = freshBot
		botName = freshName

		-- Load new hero's item build
		local heroFile = string.gsub(botName, "npc_dota_", "")
		local ok, newBuild = pcall(dofile, GetScriptDirectory().."/BotLib/"..heroFile)
		if ok and newBuild ~= nil and newBuild['sBuyList'] ~= nil then
			BotBuild = newBuild
			sPurchaseList = CounterItems.AdaptPurchaseList(bot, newBuild['sBuyList'], BotBuild)
			sItemSellList = newBuild['sSellList']
		else
			sPurchaseList = {}
			sItemSellList = {}
		end

		-- Rebuild purchase list, skipping owned items, duplicate boots, early items
		local bHasUpgradedBoots = _hasUpgradedBoots(bot)
		local bHasAnyBoots = bHasUpgradedBoots or Item.HasBuyBoots(bot)
		local tSkipIfUpgradedBoots = {
			item_boots = true, item_phase_boots = true, item_power_treads = true,
			item_tranquil_boots = true, item_arcane_boots = true,
			-- greaves/bearing/travel are intentional upgrades, don't skip
		}

		bot.purchaseListInReverseOrder = {}
		local idx = 0
		for i = #sPurchaseList, 1, -1 do
			local itemName = sPurchaseList[i]
			local bSkip = false
			if Item.IsItemInHero(itemName) then
				bSkip = true
			elseif GetGameMode() == GAMEMODE_ARDM and DotaTime() > 2 * 60 and tARDMNeverRebuy[itemName] then
				bSkip = true
			elseif bHasUpgradedBoots and tSkipIfUpgradedBoots[itemName] then
				bSkip = true
			elseif bHasAnyBoots and itemName == 'item_boots' then
				bSkip = true
			end
			if not bSkip then
				idx = idx + 1
				bot.purchaseListInReverseOrder[idx] = itemName
			end
		end

		-- Build set of all items/components needed by new build
		local tNewBuildNeeds = {}
		for _, itemName in ipairs(sPurchaseList) do
			tNewBuildNeeds[itemName] = true
			if Item[itemName] ~= nil then
				for _, comp in pairs(Item[itemName]) do
					tNewBuildNeeds[comp] = true
				end
			end
		end

		local tNeverSell = {
			item_aegis = true, item_rapier = true, item_gem = true,
			item_cheese = true, item_refresher_shard = true,
			item_moon_shard = true, item_tpscroll = true,
			item_famango = true, item_great_famango = true, item_greater_famango = true,
		}

		-- Collect sellable items sorted by cost (cheapest first)
		local tSellable = {}
		for slot = 0, 14 do
			local item = bot:GetItemInSlot(slot)
			if item ~= nil then
				local name = item:GetName()
				if not tNeverSell[name]
				and not tNewBuildNeeds[name]
				and not string.find(name, 'token')
				then
					table.insert(tSellable, { slot = slot, name = name, cost = GetItemCost(name) })
				end
			end
		end
		table.sort(tSellable, function(a, b) return a.cost < b.cost end)

		-- Phase 1: sell recipes and cheap items (< 1000g) not in new build
		local MIN_FREE_SLOTS = 3
		for _, entry in ipairs(tSellable) do
			local item = bot:GetItemInSlot(entry.slot)
			if item ~= nil then
				if string.find(entry.name, 'recipe') or entry.cost < 1000 then
					if SafeSellItem(bot, item) then
						print("[ARDM] Sold: "..entry.name.." (cost: "..entry.cost..")")
					end
				end
			end
		end

		-- Phase 2: sell more if inventory still too full
		local nUsedSlots = 0
		for slot = 0, 8 do
			if bot:GetItemInSlot(slot) ~= nil then nUsedSlots = nUsedSlots + 1 end
		end
		local nFreeSlots = 9 - nUsedSlots
		if nFreeSlots < MIN_FREE_SLOTS then
			for _, entry in ipairs(tSellable) do
				if nFreeSlots >= MIN_FREE_SLOTS then break end
				local item = bot:GetItemInSlot(entry.slot)
				if item ~= nil then
					if SafeSellItem(bot, item) then
						print("[ARDM] Sold (full inv): "..entry.name.." (cost: "..entry.cost..")")
						nFreeSlots = nFreeSlots + 1
					end
				end
			end
		end

		-- Reset purchase state machine
		bot.currBuyingItemInPurchaseList = nil
		bot.currBuyingBasicItem = nil
		bot.currBuyingBasicItemList = {}
		bot.currBuyingBasicItemRefList = {}
		bot.currBuyingRequiredCounts = nil
		bot.rebuildCount = 0
		bot.countInvCheck = 0
	end

	-- Detect position swap from !pos command: rebuild purchase list for new role
	if bot.needPurchaseRebuild then
		bot.needPurchaseRebuild = nil
		local nNewPos = J.GetPosition(bot)
		print("[PosSwap] Item purchase rebuild for "..botName.." -> pos"..nNewPos)

		-- Reload BotBuild to get new role's item list
		local heroFile = string.gsub(botName, "npc_dota_", "")
		local ok, newBuild = pcall(dofile, GetScriptDirectory().."/BotLib/"..heroFile)
		if ok and newBuild ~= nil and newBuild['sBuyList'] ~= nil then
			BotBuild = newBuild
			sPurchaseList = CounterItems.AdaptPurchaseList(bot, newBuild['sBuyList'], BotBuild)
			sItemSellList = newBuild['sSellList']
		end

		-- Rebuild purchase list, skipping:
		-- 1. Items the bot already owns (final item in inventory)
		-- 2. Items whose ALL components the bot already has (final item effectively built)
		-- 3. Duplicate boots if bot already has boots
		if sPurchaseList then
			local bHasUpgradedBoots = _hasUpgradedBoots(bot)
			local bHasAnyBoots = bHasUpgradedBoots or Item.HasBuyBoots(bot)
			local tSkipIfUpgradedBoots = {
				item_boots = true, item_phase_boots = true, item_power_treads = true,
				item_tranquil_boots = true, item_arcane_boots = true,
				-- greaves/bearing/travel are intentional upgrades, don't skip
			}

			bot.purchaseListInReverseOrder = {}
			local idx = 0
			for i = #sPurchaseList, 1, -1 do
				local itemName = sPurchaseList[i]
				local bSkip = false

				-- Already own it
				if Item.IsItemInHero(itemName) then
					bSkip = true
				-- Duplicate boots (only skip tranquil/phase/treads/arcane if upgraded boots already owned!)
				elseif bHasUpgradedBoots and tSkipIfUpgradedBoots[itemName] then
					bSkip = true
				elseif bHasAnyBoots and itemName == 'item_boots' then
					bSkip = true
				-- Early game items past laning (same as ARDM)
				elseif DotaTime() > 10 * 60 and tARDMNeverRebuy[itemName] then
					bSkip = true
				end

				if not bSkip then
					idx = idx + 1
					bot.purchaseListInReverseOrder[idx] = itemName
				end
			end
		end

		-- Reset purchase state machine
		bot.currBuyingItemInPurchaseList = nil
		bot.currBuyingBasicItem = nil
		bot.currBuyingBasicItemList = {}
		bot.currBuyingBasicItemRefList = {}
		bot.currBuyingRequiredCounts = nil
		bot.rebuildCount = 0
		bot.countInvCheck = 0
		print("[PosSwap] Purchase list rebuilt with "..#bot.purchaseListInReverseOrder.." items")
	end

	if bot.lastItemPurchaseFrameProcessTime == nil then bot.lastItemPurchaseFrameProcessTime = currentTime end
	if currentTime > 30 and (currentTime - bot.lastItemPurchaseFrameProcessTime < 1) then return end
	bot.lastItemPurchaseFrameProcessTime = currentTime

	if ( GetGameState() ~= GAME_STATE_PRE_GAME and GetGameState() ~= GAME_STATE_GAME_IN_PROGRESS )
	then return	end

	if bot:IsIllusion()
	or bot:HasModifier( 'modifier_arc_warden_tempest_double' )
	or (currentTime > 0 and J.IsMeepoClone(bot))
	or bot:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')
	then
		bot.purchaseListInReverseOrder = {}
		return
	end

	botLevel = bot:GetLevel()
	botGold = bot:GetGold()
	botWorth = bot:GetNetWorth()
	botMode = bot:GetActiveMode()
	botHP	= J.GetHP(bot)
	botCourierValue = bot:GetCourierValue()
	botStashValue = bot:GetStashValue()
	botDistanceFromFountain = bot:DistanceFromFountain()

	-- Dynamic Enemy-Lineup Counter-Item Adaptation:
	-- Runs once as soon as all 5 enemy heroes are drafted (or at game start), plus a
	-- post-Radiance live game-state re-evaluation for Alchemist (ahead vs behind adaptation).
	local function _applyAdaptedPurchaseList(adaptedList, bPreserveCurrent)
		if adaptedList == nil or #adaptedList == 0 then return end
		sPurchaseList = adaptedList
		local bHasUpgradedBoots = _hasUpgradedBoots(bot)
		local bHasAnyBoots = bHasUpgradedBoots or Item.HasBuyBoots(bot)
		local tSkipIfUpgradedBoots = {
			item_boots = true, item_phase_boots = true, item_power_treads = true,
			item_tranquil_boots = true, item_arcane_boots = true,
		}
		-- Recursively mark all components of already-owned upgraded items (e.g. Sabatons -> Armlet/Phase,
		-- S&Y/Manta -> Yasha, Abyssal -> Basher) so mid-game re-adaptation NEVER re-buys consumed sub-items!
		local tSatisfiedByUpgrade = {}
		local function _markComponentsSatisfied(compName, depth)
			if compName == nil or depth > 4 or tSatisfiedByUpgrade[compName] then return end
			local sub = Item[compName]
			if type(sub) == "table" then
				for _, child in pairs(sub) do
					if type(child) == "string" then
						tSatisfiedByUpgrade[child] = true
						_markComponentsSatisfied(child, depth + 1)
					end
				end
			end
		end
		for i = 1, #sPurchaseList do
			local it = sPurchaseList[i]
			if Item.IsItemInHero(it) then
				_markComponentsSatisfied(it, 1)
			end
		end
		-- Also check currently equipped items in inventory/backpack directly (e.g. upgraded items not in new list)
		for slot = 0, 8 do
			local eq = bot:GetItemInSlot(slot)
			if eq ~= nil then
				_markComponentsSatisfied(eq:GetName(), 1)
			end
		end

		local curBuying = bPreserveCurrent and bot.currBuyingItemInPurchaseList or nil
		local newRev = {}
		local idx = 0
		for i = #sPurchaseList, 1, -1 do
			local itemName = sPurchaseList[i]
			local bSkip = false
			if Item.IsItemInHero(itemName) or tSatisfiedByUpgrade[itemName] then
				bSkip = true
			elseif bHasUpgradedBoots and tSkipIfUpgradedBoots[itemName] then
				bSkip = true
			elseif bHasAnyBoots and itemName == 'item_boots' then
				bSkip = true
			elseif currentTime > 8 * 60 and tARDMNeverRebuy[itemName] then
				bSkip = true
			elseif curBuying ~= nil and itemName == curBuying then
				bSkip = true
			end
			if not bSkip then
				idx = idx + 1
				newRev[idx] = itemName
			end
		end
		if curBuying ~= nil then
			idx = idx + 1
			newRev[idx] = curBuying
		end
		bot.purchaseListInReverseOrder = newRev
	end

	if not bot._counterItemsApplied and currentTime >= -45 then
		local enemyProfile = CounterItems.AnalyzeEnemyLineup()
		if enemyProfile.count >= 5 or currentTime >= 0 then
			bot._counterItemsApplied = true
			local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or sPurchaseList, BotBuild)
			_applyAdaptedPurchaseList(adapted, true)
		end
	elseif botName == 'npc_dota_hero_alchemist'
		and not bot._alchPostRadianceAdapted
		and Item.HasItem(bot, 'item_radiance')
	then
		bot._alchPostRadianceAdapted = true
		local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or sPurchaseList, BotBuild)
		_applyAdaptedPurchaseList(adapted, true)
	elseif botName == 'npc_dota_hero_life_stealer'
		and not bot._lsPostPhaseAdapted
		and Item.HasItem(bot, 'item_phase_boots')
	then
		-- Re-evaluate Lifestealer post-Phase Boots direction (snowball Radiance vs fighting Basher+Yasha/Armlet!)
		bot._lsPostPhaseAdapted = true
		local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or sPurchaseList, BotBuild)
		_applyAdaptedPurchaseList(adapted, true)
	elseif not bot._midGameLiveCounterAdapted and currentTime >= 18 * 60 then
		-- Mid-game live enemy-item counter check (e.g. enemy stacked Glimmer Capes -> inject Nullifier; Orchid -> Manta!)
		bot._midGameLiveCounterAdapted = true
		local liveProfile = CounterItems.AnalyzeEnemyLineup()
		if liveProfile.liveGlimmerCount >= 2 or botName == 'npc_dota_hero_life_stealer' then
			local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or sPurchaseList, BotBuild)
			_applyAdaptedPurchaseList(adapted, true)
		end
	end

	-- try to recover own dropped items (only while alive, excluding early consumables & intentionally dropped lotuses, and require free main slot 0..5!)
	if bot:IsAlive() then
		local dropped = GetDroppedItemList()
		for _, d in pairs(dropped) do
			if d ~= nil and d.owner == bot and d.item ~= nil and not d.item:IsNull() then
				local dName = d.item:GetName()
				if HasEmptyMainSlot(bot)
				and not string.find(dName, 'token')
				and not string.find(dName, 'famango')
				and not Utils.HasValue(Item['tEarlyConsumableItem'], dName) then
					local dist = GetUnitToLocationDistance(bot, d.location)
					if dist > 200 and dist < 1000 then
						bot:Action_MoveToLocation(d.location)
					elseif dist <= 100 then
						bot:Action_PickUpItem(d.item)
						return
					end
				end
			end
		end
	end

	if bot:IsAlive() and bot == Utils.GetLoneDruid(bot).hero and not HasEmptyMainSlot(bot) then
		local bear = Utils.GetLoneDruid(bot).bear
		if bear ~= nil and not bear:IsNull() then
			local hEnemyList = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)
			if #hEnemyList == 0
			and bear:IsAlive()
			and not bear:IsChanneling()
			and not bear:IsUsingAbility()
			and Utils.CountBackpackEmptySpace(bear) > 0
			and not bear:HasModifier('modifier_item_ultimate_scepter_consumed')
			and GetUnitToUnitDistance(bot, bear) < 400 then
				local bearNetworth = Item.GetItemTotalWorthInSlots(bear)
				for i = 6, 8
				do
					local item = bot:GetItemInSlot( i )
					if item ~= nil and not item:IsNull()
					then
						local itemName = item:GetName()
						if Utils.HasValue(Item['tEarlyConsumableItem'], itemName)
						or itemName == 'item_ultimate_scepter'
						or Utils.HasValue(Item['item_ultimate_scepter'], itemName)
						or (string.find(itemName, 'boot') and bearNetworth > 600)
						or (itemName == 'item_tpscroll' and Item.HasItem(bear, 'item_tpscroll'))
						then
							-- do nothing, keep it.
						elseif Utils.CountBackpackEmptySpace(bear) >= 1 then
							bot:Action_DropItem(item, bear:GetLocation())
							break
						end
					end
				end
			end
		end
	end
	if Utils.IsBear(bot) and bot:IsAlive() then
		local ldHero = Utils.GetLoneDruid(bot).hero
		if ldHero ~= nil then
			local dropItemList = GetDroppedItemList()
			for _, tDropItem in pairs( dropItemList )
			do
				if tDropItem ~= nil and tDropItem.item ~= nil and not tDropItem.item:IsNull()
				and tDropItem.owner == ldHero then
					local dName = tDropItem.item:GetName()
					if (HasEmptyMainSlot(bot) or (not MAIN_ONLY_PICKUP_ITEMS[dName] and Utils.CountBackpackEmptySpace(bot) > 0))
					and not string.find(dName, 'token')
					and not string.find(dName, 'famango')
					and not Utils.HasValue(Item['tEarlyConsumableItem'], dName)
					and not (string.find(dName, 'boot') and Item.HasItemWithName(bot, 'boot')) then
						local distance = GetUnitToLocationDistance(bot, tDropItem.location)
						if distance > 150 and distance < 1000
						then
							bot:Action_MoveToLocation(tDropItem.location)
							return
						elseif distance <= 150 then
							bot:Action_PickUpItem(tDropItem.item)
							return
						end
					end
				end
			end
		end
	end

	--更新队伍里是否有辅助的定位
	if Role['supportExist'] == nil then Role.UpdateSupportStatus( bot ) end

	--更新敌方是否有隐身英雄或道具的状态
	if Role['invisEnemyExist'] == false then Role.UpdateInvisEnemyStatus( bot ) end

	--更新是否出鞋的状态
	if buyBootsStatus == false
		and currentTime > lastBootsCheck + 2.0
	then
		buyBootsStatus = Item.HasBuyBoots( bot )
		lastBootsCheck = currentTime
	end

	--买小净化
	if J.GetMP(bot) < 0.3
	and botDistanceFromFountain > 2000
	and botCourierValue == 0
	and GetItemStockCount('item_clarity') > 1
	and Item.GetItemCharges(bot, 'item_clarity') <= 0
	and botGold >= GetItemCost( "item_clarity" )
	then
		bot.hasBuyClarity = true
		bot:ActionImmediate_PurchaseItem( "item_clarity" )
	end

	--辅助定位英雄购买辅助物品
	if J.GetPosition(bot) >= 4
	then
		if currentTime > 30 and not bot.hasBuyClarity
			and botGold >= GetItemCost( "item_clarity" )
			and not Role.IsPvNMode()
			and Utils.CountBackpackEmptySpace(bot) >= 2
		then
			bot.hasBuyClarity = true
			bot:ActionImmediate_PurchaseItem( "item_clarity" )
		elseif botLevel >= 5
			and Role['invisEnemyExist'] == true
			and buyBootsStatus == true
			and botGold >= GetItemCost( "item_dust" )
			and Item.GetEmptyInventoryAmount( bot ) >= 2
			and Item.GetItemCharges( bot, "item_dust" ) <= 0
			and botCourierValue == 0
			and not J.HasItem(bot, 'item_ward_sentry')
		then
			bot:ActionImmediate_PurchaseItem( "item_dust" )
		end
	end

	-- Init Healing Items in Lane; works for now
	if J.IsInLaningPhase()
	then
		if botLevel < 6
		and bot:IsAlive()
		and botCourierValue == 0
		and bot:FindItemSlot('item_flask') < 0
		and bot:FindItemSlot('item_tango') < 0
		and botDistanceFromFountain > 2000
		and botStashValue == 0
		and not bot:HasModifier('modifier_elixer_healing')
		and not bot:HasModifier('modifier_filler_heal')
		and not bot:HasModifier('modifier_flask_healing')
		and not bot:HasModifier('modifier_fountain_aura_buff')
		and not bot:HasModifier('modifier_juggernaut_healing_ward_heal')
		and not bot:HasModifier('modifier_warlock_shadow_word')
		and not IsThereHealingInStash(bot)
		and Item.GetEmptyInventoryAmount(bot) >= 1
		and J.GetHP(bot) < 0.5
		then
			local partner = J.GetLanePartner(bot)

			if bot:GetHealthRegen() <= 10
			then
				if J.IsCore(bot)
				then
					if partner ~= nil
					then
						if partner:FindItemSlot('item_flask') < 0
						and partner:FindItemSlot('item_tango') < 0
						and Item.GetItemCharges(bot, 'item_flask') <= 0
						and botGold >= GetItemCost('item_flask')
						and GetItemStockCount('item_flask') > 1
						then
							bot:ActionImmediate_PurchaseItem('item_flask')
						end
					else
						if Item.GetItemCharges(bot, 'item_flask') <= 0
						and botGold >= GetItemCost('item_flask')
						and GetItemStockCount('item_flask') > 1
						and (not J.HasItem(bot, 'item_bottle')
							or (J.HasItem(bot, 'item_bottle') and Item.GetItemCharges(bot, 'item_bottle') <= 0))
						then
							bot:ActionImmediate_PurchaseItem('item_flask')
						end
					end
				else
					if Item.GetItemCharges(bot, 'item_flask') <= 0
					and botGold >= GetItemCost('item_flask')
					and GetItemStockCount('item_flask') > 1
					then
						bot:ActionImmediate_PurchaseItem('item_flask')
					end
				end
			else
				if J.IsCore(bot)
				then
					if partner ~= nil
					then
						if partner:FindItemSlot('item_flask') < 0
						and partner:FindItemSlot('item_tango') < 0
						and partner ~= nil
						and Item.GetItemCharges(bot, 'item_tango') <= 0
						and botGold >= GetItemCost('item_tango')
						and GetItemStockCount('item_flask') > 1
						then
							bot:ActionImmediate_PurchaseItem('item_tango')
						end
					else
						if Item.GetItemCharges(bot, 'item_flask') <= 0
						and GetItemStockCount('item_flask') > 1
						and botGold >= GetItemCost('item_flask')
						and (not J.HasItem(bot, 'item_bottle')
							or (J.HasItem(bot, 'item_bottle') and Item.GetItemCharges(bot, 'item_bottle') <= 0))
						then
							bot:ActionImmediate_PurchaseItem('item_flask')
						end
					end
				else
					if Item.GetItemCharges(bot, 'item_tango') <= 0
					and botGold >= GetItemCost('item_tango')
					then
						bot:ActionImmediate_PurchaseItem('item_tango')
					end
				end
			end
		end
	end

	-- Observer and Sentry Wards
	if J.GetPosition(bot) == 4 and DotaTime() > 300 and botWorth < 25000
	then
		local wardType = 'item_ward_sentry'

		if GetItemStockCount(wardType) > 1
		and botGold >= GetItemCost(wardType)
		and Item.GetEmptyInventoryAmount(bot) >= 2
		and Item.GetItemCharges(bot, wardType) < 1
		and botCourierValue == 0
		then
			bot:ActionImmediate_PurchaseItem(wardType)
		end
	end

	if J.GetPosition(bot) == 5 and botWorth < 25000
	then
		local wardType = 'item_ward_observer'

		if GetItemStockCount(wardType) > 1
		and botGold >= GetItemCost(wardType)
		and Item.GetEmptyInventoryAmount(bot) >= 2
		and Item.GetItemCharges(bot, wardType) < 2
		and botCourierValue == 0
		then
			bot:ActionImmediate_PurchaseItem(wardType)
		end
	end

	-- Smoke of Deceit (reliable post-laning purchases by Pos 5, or Pos 4 backup, for 3/4/5 smoke ganks!)
	local myPosSmoke = J.GetPosition(bot)
	local hasFreeSmokeSlot = (Item.GetEmptyInventoryAmount(bot) >= 1) or (Utils.CountBackpackEmptySpace(bot) >= 1)
	if (myPosSmoke == 5 or myPosSmoke == 4)
	and hasFreeSmokeSlot
	and GetItemStockCount('item_smoke_of_deceit') >= 1
	and botGold >= GetItemCost('item_smoke_of_deceit')
	and Item.GetItemCharges(bot, 'item_smoke_of_deceit') == 0
	and botCourierValue == 0
	then
		local teamHasSmoke = false
		local pos5CanBuy = false
		for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
		do
			if J.IsValidHero(allyHero) then
				for s = 0, 8 do
					local it = allyHero:GetItemInSlot(s)
					if it ~= nil and not it:IsNull() and it:GetName() == 'item_smoke_of_deceit' then
						teamHasSmoke = true
						break
					end
				end
				if myPosSmoke == 4 and J.IsNotSelf(bot, allyHero) and allyHero:IsAlive() and J.GetPosition(allyHero) == 5 then
					if Item.GetEmptyInventoryAmount(allyHero) >= 1 or Utils.CountBackpackEmptySpace(allyHero) >= 1 then
						pos5CanBuy = true
					end
				end
			end
		end

		if not teamHasSmoke then
			if DotaTime() < 0 and not initSmoke and myPosSmoke == 5 and GetItemStockCount('item_smoke_of_deceit') > 1 then
				initSmoke = true
				bot:ActionImmediate_PurchaseItem('item_smoke_of_deceit')
			elseif not J.IsInLaningPhase() then
				if myPosSmoke == 5 or not pos5CanBuy or GetItemStockCount('item_smoke_of_deceit') >= 2 then
					bot:ActionImmediate_PurchaseItem('item_smoke_of_deceit')
				end
			end
		end
	end

	-- Blood Grenade
	if J.IsInLaningPhase()
	and (J.GetPosition(bot) == 4 or J.GetPosition(bot) == 5)
	and GetItemStockCount('item_blood_grenade') > 0
	and botLevel < 5
	and botGold >= GetItemCost('item_blood_grenade')
	and Item.GetEmptyInventoryAmount(bot) >= 3
	and Item.GetItemCharges(bot, 'item_blood_grenade') == 0
	and botStashValue > 0
	then
		bot:ActionImmediate_PurchaseItem('item_blood_grenade')
	end

	--为自己购买魔晶
	if not bot.hasBuyShard
		and GetItemStockCount( "item_aghanims_shard" ) > 0
		and botGold >= 1400
	then
		bot.hasBuyShard = true
		bot:ActionImmediate_PurchaseItem( "item_aghanims_shard" )
	end

	--防止非辅助购买魂泪
	if buyRD == false
		and currentTime < 0
	then
		buyRD = true
	end

	--死前如果会损失金钱则购买额外TP
	local tpCost = GetItemCost( "item_tpscroll" )
	if botGold >= tpCost
		and bot:IsAlive()
		and botGold < ( tpCost + botWorth / 40 )
		and botHP < 0.08
		and botHP >= 1
		and bot:WasRecentlyDamagedByAnyHero( 3.1 )
		and not HasSufficientTp()
		and Item.GetItemCharges( bot, 'item_tpscroll' ) <= 2
	then
		bot:ActionImmediate_PurchaseItem( "item_tpscroll" )
	end
	
	--正常买备用tp
	if currentTime > 4 * 60
		and botCourierValue <= 100
		and botGold >= tpCost
		and not HasSufficientTp()
		and botName ~= "npc_dota_hero_meepo" -- don't let meepo buy tp
		and botName ~= "npc_dota_hero_lone_druid_bear"
	then
		local tCharges = Item.GetItemCharges( bot, 'item_tpscroll' )
		if bot:HasModifier("modifier_teleporting") then tCharges = tCharges - 1 end
		if tCharges <= 0 or ( botLevel >= 18 and tCharges <= 1 )
		then
			if botGold >= tpCost * 2 and currentTime > 25 * 60 then
				bot:ActionImmediate_PurchaseItem( "item_tpscroll" )
			end
			bot:ActionImmediate_PurchaseItem( "item_tpscroll" )
		end
	end

	-- --辅助死前如果会损失金钱则购买粉
	if botGold >= GetItemCost( "item_dust" )
		and bot:IsAlive()
		and botLevel > 6
		and J.GetPosition(bot) >= 4
		and botGold < ( GetItemCost( "item_dust" )  + botWorth / 40 )
		and botHP < 0.06
		and bot:WasRecentlyDamagedByAnyHero( 3.1 )
		and Item.GetItemCharges( bot, 'item_dust' ) <= 1
		and Utils.CountBackpackEmptySpace(bot) >= 2
	then
		bot:ActionImmediate_PurchaseItem( "item_dust" )
	end

	--交换魂泪的位置避免过早被破坏
	if bot:IsAlive()
		and currentTime > 180
		and currentTime < 1800
		and bot.switchTime < currentTime - 5.6
	then
		local raindrop = bot:FindItemSlot( "item_infused_raindrop" )
		local raindropCharge = Item.GetItemCharges( bot, "item_infused_raindrop" )
		local nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
		if ( raindrop >= 0 and raindrop <= 5 )
			and ( nEnemyHeroes[1] ~= nil
				or botMode == BOT_MODE_ROSHAN
				or bot:WasRecentlyDamagedByAnyHero( 3.1 ) )
			and ( raindropCharge == 1 or raindropCharge >= 7 )
		then
			bot.switchTime = currentTime
			bot:ActionImmediate_SwapItems( raindrop, 6 )
		end
	end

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
							bot:ActionImmediate_SwapItems(wardSlot, targetMain)
							bot._lastWardSwapTime = currentTime
							bot._wardSwapReadyAt = (botDistanceFromFountain > 0 and bot:DistanceFromSecretShop() > 0) and (currentTime + 6.25) or 0
							break
						end
					end
				else
					-- Only stash wards to backpack when all 6 main slots are full (otherwise keep ready in main!)
					if wardSlot >= 0 and wardSlot <= 5 and not HasEmptyMainSlot(bot) then
						for bpSlot = 6, 8 do
							local bpItem = bot:GetItemInSlot(bpSlot)
							if bpItem == nil then
								bot:ActionImmediate_SwapItems(wardSlot, bpSlot)
								bot._lastWardSwapTime = currentTime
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
			SafeSellItem( bot, bot:GetItemInSlot( slotToSell ) )
		end

		bot.fullInvCheck = currentTime
	end

	--出售过渡装备
	local countEmptyBackpack = Utils.CountBackpackEmptySpace(bot)
	if currentTime > bot.sell_time + 0.5
		and countEmptyBackpack <= 1
		and ( botDistanceFromFountain <= 100 or bot:DistanceFromSecretShop() <= 100 )
	then
		bot.sell_time = currentTime

		-- default list
		SetPairedItems(Item.sSellList)
		-- specific list
		SetPairedItems(sItemSellList)

		if botWorth > 23000 then
			if Item.HasItem( bot, "item_hand_of_midas" ) then
				SafeSellItem( bot, bot:GetItemInSlot(bot:FindItemSlot('item_hand_of_midas')) )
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
					SafeSellItem( bot, bot:GetItemInSlot( bootsSlot ) )
				end
			end
		end
	end

	if Item.HasItem(bot, 'item_mask_of_madness')
	and Item.HasItem(bot, 'item_satanic')
	then
		SafeSellItem( bot, bot:GetItemInSlot(bot:FindItemSlot('item_mask_of_madness')) )
	end

	-- Cores drop normal/great lotuses after 30min to free up slots for real items.
	-- Greater lotus (item_greater_famango) is kept by everyone — too valuable to drop.
	if bot:IsAlive() and currentTime > 30 * 60 and J.IsCore(bot) then
		local tDropLotus = { 'item_famango', 'item_great_famango' }
		for _, lotusName in ipairs(tDropLotus) do
			local slot = bot:FindItemSlot(lotusName)
			if slot >= 0 then
				bot:Action_DropItem(bot:GetItemInSlot(slot), bot:GetLocation())
				print("[Item] Core "..botName.." dropped "..lotusName.." (past 30min)")
			end
		end
	end

	-- Alchemist 6-slot Backpack <-> Main-slot swap helper for Aghanim's Scepter gifting
	if bot:IsAlive() and botName == 'npc_dota_hero_alchemist' then
		local scepSlot = bot:FindItemSlot('item_ultimate_scepter')
		if scepSlot >= 6 and scepSlot <= 8
			and currentTime > (bot._lastAlchScepSwapTime or -99) + 4.0
			and #J.GetEnemiesNearLoc(bot:GetLocation(), 1100) == 0
		then
			local targetMain = 5
			for ms = 0, 5 do
				if bot:GetItemInSlot(ms) == nil then
					targetMain = ms
					break
				end
			end
			bot:ActionImmediate_SwapItems(scepSlot, targetMain)
			bot._alchSwappedBpSlot = scepSlot
			bot._lastAlchScepSwapTime = currentTime
		elseif scepSlot < 0 and bot._alchSwappedBpSlot ~= nil then
			local bpItem = bot:GetItemInSlot(bot._alchSwappedBpSlot)
			if bpItem ~= nil then
				for ms = 0, 5 do
					if bot:GetItemInSlot(ms) == nil then
						bot:ActionImmediate_SwapItems(bot._alchSwappedBpSlot, ms)
						break
					end
				end
			end
			bot._alchSwappedBpSlot = nil
		end
	end

	-- Alchemist Late-Game Aghanim's Scepter Gifting:
	-- Once Alchemist finishes his core fighting build (NW >= 18000), continuously farm & gift
	-- Aghanim's Scepters to all eligible allies and himself (4200g/5800g refund if ally already has Aghs!).
	if botName == 'npc_dota_hero_alchemist'
		and #bot.purchaseListInReverseOrder == 0
		and bot.currBuyingItemInPurchaseList == nil
		and botWorth >= 18000
		and bot:FindItemSlot('item_ultimate_scepter') < 0
		and (Item.GetEmptyInventoryAmount(bot) >= 1 or botGold >= 4200)
	then
		local giftTarget = CounterItems.PickAlchemistScepterRecipient(bot, nil)
		if giftTarget ~= nil then
			bot._alchBuyingGiftScepter = true
			bot.purchaseListInReverseOrder[1] = "item_ultimate_scepter"
		else
			bot._alchBuyingGiftScepter = nil
		end
	end

	if #bot.purchaseListInReverseOrder == 0 then
		_resetCurrentTarget()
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
			_resetCurrentTarget()
			bot:SetNextItemPurchaseValue(0)
			return
		end

		bot.currBuyingItemInPurchaseList = bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder]
		local missingStack, fullReqCounts = _buildMissingComponentsForTarget(bot, bot.currBuyingItemInPurchaseList)
		bot.currBuyingBasicItemList = missingStack
		bot.currBuyingBasicItemRefList = Utils.Deepcopy(bot.currBuyingBasicItemList)
		-- Use FULL recipe component counts (not post-deduction delta counts!) so duplicate components like
		-- 2x item_branches in item_magic_wand are NEVER dropped when 1x is already owned!
		bot.currBuyingRequiredCounts = fullReqCounts
		_popIfNoLongerNeeded()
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
			or bot.countInvCheck > (GetGameMode() == GAMEMODE_ARDM and 30 or 60) -- ARDM: 30s timeout, normal: 60s
		then
			-- skip it and continue next
			bot.countInvCheck = 0
			_resetCurrentTarget()
			bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder] = nil
		elseif currentTime > bot.lastInvCheck + 1.0 then
			bot.lastInvCheck = currentTime
			if bot.rebuildCount < 3 and botCourierValue == 0 and botStashValue == 0 and botName ~= "npc_dota_hero_lone_druid" then
				bot.rebuildCount = bot.rebuildCount + 1
				-- Rebuild missing components cleanly using exact full-recipe counts vs owned counts
				local missingStack, fullReqCounts = _buildMissingComponentsForTarget(bot, bot.currBuyingItemInPurchaseList)
				bot.currBuyingBasicItemList = missingStack
				bot.currBuyingRequiredCounts = fullReqCounts
				_popIfNoLongerNeeded()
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
			bot.currBuyingBasicItem = _popIfNoLongerNeeded()
		else
			if GetGameMode() == 23
			then
				TurboModeGeneralPurchase()
			else
				GeneralPurchase()
			end
		end
	end

end

function SetPairedItems(itemList)
	for i = 2 , #itemList, 2
	do
		local nNewSlot = bot:FindItemSlot( itemList[i - 1] )
		local nOldSlot = bot:FindItemSlot( itemList[i] )
		if nNewSlot >= 0 and nOldSlot >= 0
		then
			SafeSellItem( bot, bot:GetItemInSlot( nOldSlot ) )
		end
	end
end

function IsThereHealingInStash(unit)
	local amount = 0

	for i = 9, 14
	do
		local item = unit:GetItemInSlot(i)
		if item ~= nil
		then
			if string.find(item:GetName(), 'item_flask')
			or string.find(item:GetName(), 'item_tango')
			or string.find(item:GetName(), 'item_bottle')
			then
				amount = amount + 1
			end
		end
	end

	return amount > 0
end

X.ItemPurchaseThink = ItemPurchaseThink

return X
