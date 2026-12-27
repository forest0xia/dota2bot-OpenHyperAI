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

-- utilities for counting/need detection
function M.CountOwnedEverywhere(unit, itemName)
	local count = 0
	for slot = 0, 14 do
		local it = unit:GetItemInSlot(slot)
		if it ~= nil and it:GetName() == itemName then count = count + 1 end
	end
	-- we cannot reliably inspect courier bags here; use conservative logic elsewhere.
	return count
end

function M.BuildRequiredCounts(list)
	local m = {}
	for _, n in ipairs(list) do
		m[n] = (m[n] or 0) + 1
	end
	return m
end

-- Recursively expand the FULL base-component recipe for a target item WITHOUT deducting already-owned items.
-- Fixes the dual-component deadlock (e.g. item_magic_wand requiring 2x item_branches when 1x is already owned,
-- where Item.GetBasicItems returned only 1x branch and _stillNeeds saw have(1) < required(1) == false!).
function M.ExpandFullBasicRecipe(itemName, outList, depth)
	if itemName == nil or (depth or 0) > 8 then return end
	local sub = Item[itemName]
	if type(sub) == "table" and #sub > 0 then
		for i = 1, #sub do
			M.ExpandFullBasicRecipe(sub[i], outList, (depth or 0) + 1)
		end
	else
		outList[#outList + 1] = itemName
	end
end

function M.BuildMissingComponentsForTarget(unit, targetItem)
	if targetItem == nil or Item.IsItemInHero(targetItem) then
		return {}, {}
	end
	local fullFlat = {}
	M.ExpandFullBasicRecipe(targetItem, fullFlat, 0)
	local reqCounts = M.BuildRequiredCounts(fullFlat)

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

function M.HasUpgradedBoots(hBot)
	for i = 1, #UPGRADED_BOOTS_LIST do
		if hBot:FindItemSlot(UPGRADED_BOOTS_LIST[i]) >= 0 then
			return true
		end
	end
	return false
end

function M.StillNeeds(bot, state, itemName)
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
	bot.currBuyingItemInPurchaseList = nil
	bot.currBuyingBasicItem = nil
	bot.currBuyingBasicItemList = {}
	bot.currBuyingBasicItemRefList = {}
	bot.currBuyingRequiredCounts = nil
end

return M
