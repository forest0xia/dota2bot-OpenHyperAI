local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )

local GAMEMODE_ARDM_ID = GAMEMODE_ARDM or 20

local M = {}

local UPGRADED_BOOTS_LIST = {
	'item_phase_boots', 'item_power_treads', 'item_tranquil_boots', 'item_arcane_boots',
	'item_guardian_greaves', 'item_travel_boots', 'item_travel_boots_2',
	'item_boots_of_bearing', 'item_berserkers_sabatons',
}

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

M.UPGRADED_BOOTS_LIST = UPGRADED_BOOTS_LIST
M.tARDMNeverRebuy = tARDMNeverRebuy

local EARLY_UPGRADED_BOOTS_SET = {
	item_phase_boots = true, item_power_treads = true, item_power_treads_agi = true,
	item_power_treads_str = true, item_power_treads_int = true,
	item_tranquil_boots = true, item_arcane_boots = true,
}

local ALL_BOOTS_TIER = {
	item_boots = 1,
	item_phase_boots = 2, item_power_treads = 2, item_tranquil_boots = 2, item_arcane_boots = 2,
	item_guardian_greaves = 3, item_boots_of_bearing = 3, item_berserkers_sabatons = 3,
	item_travel_boots = 4, item_travel_boots_2 = 5,
}

local function FindBotCourierSafe(unit)
	if unit == nil or unit:IsNull() then return nil end
	if unit.theCourier ~= nil and not unit.theCourier:IsNull() then
		return unit.theCourier
	end
	if GetCourier ~= nil and unit.GetPlayerID ~= nil then
		local pid = unit:GetPlayerID()
		for ci = 0, 4 do
			local c = GetCourier(ci)
			if c ~= nil and not c:IsNull() and c:GetPlayerID() == pid then
				unit.theCourier = c
				return c
			end
		end
	end
	return nil
end

M.EARLY_UPGRADED_BOOTS_SET = EARLY_UPGRADED_BOOTS_SET
M.ALL_BOOTS_TIER = ALL_BOOTS_TIER
M.FindBotCourierSafe = FindBotCourierSafe

-- utilities for counting/need detection (scans hero 0..14 AND courier 0..8, even while courier is dead!)
function M.CountOwnedEverywhere(unit, itemName)
	if unit == nil or unit:IsNull() or itemName == nil then return 0 end
	local count = 0
	for slot = 0, 14 do
		local it = unit:GetItemInSlot(slot)
		if it ~= nil and not it:IsNull() and it:GetName() == itemName then count = count + 1 end
	end
	local cour = FindBotCourierSafe(unit)
	if cour ~= nil then
		for slot = 0, 8 do
			local it = cour:GetItemInSlot(slot)
			if it ~= nil and not it:IsNull() and it:GetName() == itemName then count = count + 1 end
		end
	end
	return count
end

function M.IsItemOwnedEverywhere(unit, itemName)
	if unit == nil or unit:IsNull() or itemName == nil then return false end
	if Item.IsItemInTargetHero and Item.IsItemInTargetHero(itemName, unit) then return true end
	return M.CountOwnedEverywhere(unit, itemName) > 0
end

function M.IsCourierDeadOrBusy(unit)
	local cour = FindBotCourierSafe(unit)
	if cour == nil then return false end
	if (not cour:IsAlive()) or (GetCourierState ~= nil and GetCourierState(cour) == COURIER_STATE_DEAD) then
		return true
	end
	for slot = 0, 8 do
		if cour:GetItemInSlot(slot) ~= nil then return true end
	end
	return false
end

function M.BuildRequiredCounts(list)
	local m = {}
	for _, n in ipairs(list) do
		m[n] = (m[n] or 0) + 1
	end
	return m
end

-- Distinguish legacy sequential macro bundles (*_outfit, PvN_*, item_double_*, item_six_branches)
-- from real combinable Dota 2 items: virtual bundles MUST preserve their exact starting-item order
-- (tango/flask/quelling BEFORE boots!), whereas real combinable items buy sub-composites first and
-- recipe scrolls (item_recipe_*) VERY LAST so dead recipes never clog inventory slots!
local OUTFIT_CONSUMABLES = {
	item_tango = true, item_flask = true, item_faerie_fire = true,
	item_clarity = true, item_blood_grenade = true, item_infused_raindrop = true,
	item_enchanted_mango = true,
}

local ALL_CONSUMABLES = {
	item_tango = true, item_tango_single = true, item_flask = true,
	item_clarity = true, item_enchanted_mango = true, item_faerie_fire = true,
	item_blood_grenade = true, item_dust = true, item_smoke_of_deceit = true,
	item_ward_observer = true, item_ward_sentry = true, item_ward_dispenser = true,
	item_tpscroll = true, item_infused_raindrop = true,
}

local SLOTLESS_ITEMS = {
	item_tpscroll = true, item_aghanims_shard = true, item_ultimate_scepter_2 = true,
}

-- Unpack monolithic legacy *_outfit bundles into clean sequential REAL Dota 2 items so each
-- target has a deterministic peak slot footprint, collapses cleanly before starting the next
-- item, and never leaves 3 half-built recipes clogging 9/9 slots simultaneously!
local EXPANDED_OUTFIT_MAP = {
	item_mid_outfit = { 'item_tango', 'item_faerie_fire', 'item_wraith_band', 'item_flask', 'item_magic_wand', 'item_power_treads_agi' },
	item_medusa_outfit = { 'item_null_talisman', 'item_null_talisman', 'item_power_treads_int', 'item_magic_wand' },
	item_templar_assassin_outfit = { 'item_tango', 'item_faerie_fire', 'item_wraith_band', 'item_flask', 'item_magic_wand', 'item_power_treads_agi', 'item_blight_stone' },
	item_ranged_carry_outfit = { 'item_tango', 'item_flask', 'item_wraith_band', 'item_magic_wand', 'item_power_treads_agi', 'item_infused_raindrop' },
	item_melee_carry_outfit = { 'item_tango', 'item_flask', 'item_quelling_blade', 'item_wraith_band', 'item_magic_wand', 'item_power_treads_agi' },
	item_phantom_assassin_outfit = { 'item_tango', 'item_flask', 'item_quelling_blade', 'item_wraith_band', 'item_magic_wand', 'item_power_treads_agi', 'item_blight_stone' },
	item_juggernaut_outfit = { 'item_tango', 'item_flask', 'item_quelling_blade', 'item_wraith_band', 'item_magic_wand', 'item_phase_boots' },
	item_huskar_outfit = { 'item_tango', 'item_flask', 'item_bracer', 'item_magic_wand', 'item_phase_boots' },
	item_sven_outfit = { 'item_tango', 'item_flask', 'item_quelling_blade', 'item_bracer', 'item_magic_wand', 'item_phase_boots' },
	item_bristleback_outfit = { 'item_tango', 'item_flask', 'item_quelling_blade', 'item_bracer', 'item_magic_wand', 'item_power_treads_str' },
	item_tank_outfit = { 'item_tango', 'item_flask', 'item_quelling_blade', 'item_bracer', 'item_magic_wand', 'item_power_treads_str' },
	item_dragon_knight_outfit = { 'item_tango', 'item_flask', 'item_quelling_blade', 'item_magic_wand', 'item_power_treads_str', 'item_soul_ring' },
	item_priest_outfit = { 'item_tango', 'item_magic_wand', 'item_arcane_boots', 'item_flask', 'item_urn_of_shadows' },
	item_mage_outfit = { 'item_tango', 'item_null_talisman', 'item_tranquil_boots', 'item_magic_wand', 'item_flask' },
	item_crystal_maiden_outfit = { 'item_tango', 'item_null_talisman', 'item_arcane_boots', 'item_magic_wand', 'item_flask' },
}

local BROKEN_TO_REAL_ITEM = {
	item_broken_hurricane_pike = 'item_hurricane_pike',
	item_broken_silver_edge = 'item_silver_edge',
	item_broken_bfury = 'item_bfury',
	item_broken_satanic = 'item_satanic',
	item_broken_soul_ring = 'item_soul_ring',
}

M.OUTFIT_CONSUMABLES = OUTFIT_CONSUMABLES
M.ALL_CONSUMABLES = ALL_CONSUMABLES

function M.IsConsumableItem(itemName)
	return itemName ~= nil and ALL_CONSUMABLES[itemName] == true
end

function M.IsOutfitConsumable(itemName)
	return itemName ~= nil and OUTFIT_CONSUMABLES[itemName] == true
end

local function IsVirtualBundle(itemName)
	if itemName == nil then return false end
	return string.find(itemName, "_outfit") ~= nil
		or string.find(itemName, "^PvN_") ~= nil
		or string.find(itemName, "^item_double_") ~= nil
		or itemName == "item_four_branches"
		or itemName == "item_six_branches"
end

-- Unpack virtual bundles (*_outfit, PvN_*, item_broken_*) into sequential real items.
function M.NormalizePurchaseList(rawList)
	if rawList == nil then return {} end
	local out = {}
	local function pushItem(name, depth)
		if name == nil or (depth or 0) > 4 then return end
		if BROKEN_TO_REAL_ITEM[name] then
			out[#out + 1] = BROKEN_TO_REAL_ITEM[name]
			return
		end
		if EXPANDED_OUTFIT_MAP[name] then
			for _, subName in ipairs(EXPANDED_OUTFIT_MAP[name]) do
				pushItem(subName, (depth or 0) + 1)
			end
			return
		end
		if string.find(name, "^PvN_") ~= nil and type(Item[name]) == "table" then
			for _, subName in ipairs(Item[name]) do
				pushItem(subName, (depth or 0) + 1)
			end
			return
		end
		out[#out + 1] = name
	end
	for i = 1, #rawList do
		pushItem(rawList[i], 0)
	end
	return out
end

local function GetRecipeSubList(itemName)
	local sub = Item[itemName]
	if type(sub) == "table" and #sub > 0 then return sub end
	if GetItemComponents ~= nil then
		local comps = GetItemComponents(itemName)
		if comps ~= nil and type(comps[1]) == "table" and #comps[1] >= 2 then
			return comps[1]
		end
	end
	return nil
end

local function GetOrderedSubList(itemName)
	local sub = GetRecipeSubList(itemName)
	if sub == nil then return nil end
	if IsVirtualBundle(itemName) then return sub end
	local composites, basics, recipes = {}, {}, {}
	for i = 1, #sub do
		local c = sub[i]
		if string.find(c, "^item_recipe_") ~= nil then
			recipes[#recipes + 1] = c
		elseif GetRecipeSubList(c) ~= nil then
			composites[#composites + 1] = c
		else
			basics[#basics + 1] = c
		end
	end
	local ordered = {}
	for i = 1, #composites do ordered[#ordered + 1] = composites[i] end
	for i = 1, #basics do ordered[#ordered + 1] = basics[i] end
	for i = 1, #recipes do ordered[#ordered + 1] = recipes[i] end
	return ordered
end

-- Count true occupied slots across hero inventory+backpack (0..8), stash (9..14), and courier (0..8).
function M.GetTotalOccupiedSlots(unit)
	if unit == nil or unit:IsNull() then return 9 end
	local occupied = 0
	for s = 0, 14 do
		if unit:GetItemInSlot(s) ~= nil then
			occupied = occupied + 1
		end
	end
	local cour = unit.theCourier
	if cour ~= nil and not cour:IsNull() and cour:IsAlive() then
		for s = 0, 8 do
			local it = cour:GetItemInSlot(s)
			if it ~= nil and not it:IsNull() then
				local nm = it:GetName()
				if nm ~= 'item_tpscroll' then
					occupied = occupied + 1
				end
			end
		end
	end
	return occupied
end

function M.GetTotalFreeSlots(unit)
	return math.max(0, 9 - M.GetTotalOccupiedSlots(unit))
end

-- Exact deterministic simulation of the MAXIMUM extra slots required to complete `targetItem`
-- starting from `unit`'s current owned components across slots 0..14 (+ courier 0..8).
-- Components are purchased in exact ordered sequence (composites -> basics -> recipes); each
-- sub-recipe collapses into 1 slot when its final component is bought!
function M.ComputeTargetPeakExtraSlots(unit, targetItem)
	if unit == nil or unit:IsNull() or targetItem == nil or SLOTLESS_ITEMS[targetItem] then
		return 0
	end
	if Item.IsItemInTargetHero and Item.IsItemInTargetHero(targetItem, unit) then
		return 0
	end
	local ownedPool = {}
	for s = 0, 14 do
		local it = unit:GetItemInSlot(s)
		if it ~= nil and not it:IsNull() then
			local nm = it:GetName()
			if nm ~= nil then ownedPool[nm] = (ownedPool[nm] or 0) + 1 end
		end
	end
	local cour = unit.theCourier
	if cour ~= nil and not cour:IsNull() and cour:IsAlive() then
		for s = 0, 8 do
			local it = cour:GetItemInSlot(s)
			if it ~= nil and not it:IsNull() then
				local nm = it:GetName()
				if nm ~= nil then ownedPool[nm] = (ownedPool[nm] or 0) + 1 end
			end
		end
	end

	local function simulate(name, curExtra, maxExtra, depth)
		if name == nil or (depth or 0) > 8 then return curExtra, maxExtra, 0 end
		if (ownedPool[name] or 0) > 0 then
			ownedPool[name] = ownedPool[name] - 1
			return curExtra, maxExtra, 1
		end
		local ordered = GetOrderedSubList(name)
		if ordered == nil then
			curExtra = curExtra + 1
			if curExtra > maxExtra then maxExtra = curExtra end
			return curExtra, maxExtra, 0
		end
		if IsVirtualBundle(name) then
			local preOwned = 0
			for i = 1, #ordered do
				local p
				curExtra, maxExtra, p = simulate(ordered[i], curExtra, maxExtra, (depth or 0) + 1)
				preOwned = preOwned + p
			end
			return curExtra, maxExtra, preOwned
		end
		local curBefore = curExtra
		local preOwnedTotal = 0
		local k = #ordered
		for i = 1, k - 1 do
			local p
			curExtra, maxExtra, p = simulate(ordered[i], curExtra, maxExtra, (depth or 0) + 1)
			preOwnedTotal = preOwnedTotal + p
		end
		local lastChild = ordered[k]
		if (ownedPool[lastChild] or 0) > 0 then
			ownedPool[lastChild] = ownedPool[lastChild] - 1
			preOwnedTotal = preOwnedTotal + 1
		elseif GetOrderedSubList(lastChild) ~= nil then
			local p
			curExtra, maxExtra, p = simulate(lastChild, curExtra, maxExtra, (depth or 0) + 1)
			preOwnedTotal = preOwnedTotal + p
		end
		-- Upon acquiring the final child, all k children collapse into 1 single combined item!
		local curAfter = curBefore + 1 - preOwnedTotal
		if curAfter > maxExtra then maxExtra = curAfter end
		return curAfter, maxExtra, preOwnedTotal
	end

	local _, peak = simulate(targetItem, 0, 0, 0)
	return math.max(0, peak)
end

-- Build a protection set containing targetItem + every basic component AND intermediate
-- sub-composite inside targetItem's recipe tree so sell_manager NEVER sells any piece mid-recipe!
function M.BuildProtectedSetForTarget(targetItem)
	local prot = {}
	local function walk(name, depth)
		if name == nil or (depth or 0) > 8 or prot[name] then return end
		prot[name] = true
		local sub = GetRecipeSubList(name)
		if sub ~= nil then
			for i = 1, #sub do
				walk(sub[i], (depth or 0) + 1)
			end
		end
	end
	walk(targetItem, 0)
	return prot
end

-- Check whether bot is currently mid-synthesis of a multi-component target item.
function M.IsMidRecipe(bot)
	if bot == nil or bot.currBuyingItemInPurchaseList == nil then return false end
	local tgt = bot.currBuyingItemInPurchaseList
	if SLOTLESS_ITEMS[tgt] or ALL_CONSUMABLES[tgt] then return false end
	local sub = GetRecipeSubList(tgt)
	if sub == nil or #sub < 2 then return false end
	return bot.currBuyingBasicItemList ~= nil and #bot.currBuyingBasicItemList > 0
end

function M.ExpandFullBasicRecipe(itemName, outList, depth)
	if itemName == nil or (depth or 0) > 8 then return end
	local sub = GetRecipeSubList(itemName)
	if sub ~= nil then
		if IsVirtualBundle(itemName) then
			for i = 1, #sub do
				M.ExpandFullBasicRecipe(sub[i], outList, (depth or 0) + 1)
			end
			return
		end
		local composites, basics, recipes = {}, {}, {}
		for i = 1, #sub do
			local c = sub[i]
			if string.find(c, "^item_recipe_") ~= nil then
				recipes[#recipes + 1] = c
			elseif GetRecipeSubList(c) ~= nil then
				composites[#composites + 1] = c
			else
				basics[#basics + 1] = c
			end
		end
		for i = 1, #composites do M.ExpandFullBasicRecipe(composites[i], outList, (depth or 0) + 1) end
		for i = 1, #basics do outList[#outList + 1] = basics[i] end
		for i = 1, #recipes do outList[#outList + 1] = recipes[i] end
	else
		outList[#outList + 1] = itemName
	end
end

function M.BuildMissingComponentsForTarget(unit, targetItem)
	if targetItem == nil or M.IsItemOwnedEverywhere(unit, targetItem) then
		return {}, {}
	end
	-- Ironclad duplicate-boots guard: never build a second early boot if upgraded boots are already owned anywhere!
	if EARLY_UPGRADED_BOOTS_SET[targetItem] and M.HasUpgradedBoots(unit) then
		return {}, {}
	end
	if targetItem == 'item_boots' and M.HasAnyBootsEverywhere(unit) then
		return {}, {}
	end
	local fullFlat = {}
	M.ExpandFullBasicRecipe(targetItem, fullFlat, 0)
	local reqCounts = M.BuildRequiredCounts(fullFlat)

	-- Track how many of each basic component the hero already owns across slots 0..14 AND courier 0..8 (even if dead!)
	local ownedCounts = {}
	local function addOwnedItem(it)
		if it == nil or it:IsNull() then return end
		local eqName = it:GetName()
		if reqCounts[eqName] then
			ownedCounts[eqName] = (ownedCounts[eqName] or 0) + 1
		else
			local subFlat = {}
			M.ExpandFullBasicRecipe(eqName, subFlat, 0)
			if #subFlat > 1 then
				local allInTarget = true
				local subCounts = M.BuildRequiredCounts(subFlat)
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
	for slot = 0, 14 do addOwnedItem(unit:GetItemInSlot(slot)) end
	local cour = FindBotCourierSafe(unit)
	if cour ~= nil then
		for slot = 0, 8 do addOwnedItem(cour:GetItemInSlot(slot)) end
	end

	local skipOutfitConsumables = IsVirtualBundle(targetItem) and DotaTime() > 90
	local missing = {}
	local remainingOwned = {}
	for k, v in pairs(ownedCounts) do remainingOwned[k] = v end
	for i = 1, #fullFlat do
		local comp = fullFlat[i]
		if (remainingOwned[comp] or 0) > 0 then
			remainingOwned[comp] = remainingOwned[comp] - 1
		elseif not (skipOutfitConsumables and OUTFIT_CONSUMABLES[comp]) then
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

function M.HasUpgradedBoots(hBot)
	if hBot == nil or hBot:IsNull() then return false end
	for i = 1, #UPGRADED_BOOTS_LIST do
		if M.CountOwnedEverywhere(hBot, UPGRADED_BOOTS_LIST[i]) > 0 then
			return true
		end
	end
	return false
end

function M.HasAnyBootsEverywhere(hBot)
	if hBot == nil or hBot:IsNull() then return false end
	if M.CountOwnedEverywhere(hBot, 'item_boots') > 0 then return true end
	return M.HasUpgradedBoots(hBot)
end

function M.StillNeeds(bot, state, itemName)
	-- Ironclad duplicate-boots prevention: never buy a second pair of item_boots anywhere!
	if itemName == 'item_boots' then
		local currentTarget = bot.currBuyingItemInPurchaseList
		if M.CountOwnedEverywhere(bot, 'item_boots') >= 1 then
			return false
		end
		-- If upgraded boots are already owned anywhere (hero/stash/courier), ONLY item_travel_boots legitimately needs a fresh item_boots!
		if M.HasUpgradedBoots(bot) and currentTarget ~= 'item_travel_boots' then
			return false
		end
	end
	-- In ARDM after laning phase, skip early game items that shouldn't be re-bought
	if GetGameMode() == (GAMEMODE_ARDM or GAMEMODE_ARDM_ID) and DotaTime() > 2 * 60 and tARDMNeverRebuy[itemName] then
		return false
	end
	if not bot.currBuyingRequiredCounts then return true end
	local required = bot.currBuyingRequiredCounts[itemName]
	if not required then return true end
	local have = M.CountOwnedEverywhere(bot, itemName)
	return have < required
end

function M.PopIfNoLongerNeeded(bot, state)
	while #bot.currBuyingBasicItemList > 0 do
		local name = bot.currBuyingBasicItemList[#bot.currBuyingBasicItemList]
		if M.StillNeeds(bot, state, name) then
			return name
		else
			-- drop this component from the queue; already satisfied (owned/picked earlier)
			bot.currBuyingBasicItemList[#bot.currBuyingBasicItemList] = nil
		end
	end
	return nil
end

function M.AntiSpamPurchase(bot, state, name)
	local t = DotaTime()
	if bot._lastPurchaseAttempt.name == name and t - bot._lastPurchaseAttempt.t < 0.4 then
		return true -- skip this frame
	end
	bot._lastPurchaseAttempt.name, bot._lastPurchaseAttempt.t = name, t
	return false
end

function M.HasSufficientTp(bot, state)
	local tCharges = Item.GetItemCharges( bot, 'item_tpscroll' )
	return tCharges >= 2
		or (tCharges >= 1 and Item.HasItem( bot, 'item_travel_boots' ))
		or (tCharges >= 1 and Item.HasItem( bot, 'item_travel_boots_2' ))
end

function M.ClearCurrBuyingBasicItemList(bot, state)
	-- NOTE: despite its name, this function was used as "pop last component";
	-- keep behavior to avoid regressions.
	bot.countInvCheck = 0
	bot.currBuyingBasicItem = nil
	bot.currBuyingBasicItemList[#bot.currBuyingBasicItemList] = nil
end

-- safe pop entire state when finishing/abandoning a composite item
function M.ResetCurrentTarget(bot, state)
	bot.countInvCheck = 0
	bot.rebuildCount = 0
	bot._boughtCurrentTargetOnce = nil
	bot.currBuyingItemInPurchaseList = nil
	bot.currBuyingBasicItem = nil
	bot.currBuyingBasicItemList = {}
	bot.currBuyingBasicItemRefList = {}
	bot.currBuyingRequiredCounts = nil
	bot.currBuyingProtectedSet = nil
end

return M
