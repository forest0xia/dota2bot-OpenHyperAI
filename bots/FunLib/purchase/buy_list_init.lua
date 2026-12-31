local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local CounterItems = require( GetScriptDirectory()..'/FunLib/aba_counter_items' )
local RecipeSolver = require( GetScriptDirectory()..'/FunLib/purchase/recipe_solver' )

local GAMEMODE_ARDM_ID = GAMEMODE_ARDM or 20

local M = {}

function M.InitBotBuild(bot, state)
	local BotBuild = require( GetScriptDirectory() .. "/BotLib/" .. string.gsub( state.botName, "npc_dota_", "" ) )

	if BotBuild == nil then return false end

	state.BotBuild = BotBuild

	bot.purchaseListInReverseOrder = {}
	bot.currBuyingItemInPurchaseList = nil
	bot.currBuyingBasicItem = nil
	bot.currBuyingBasicItemList = {}
	bot.currBuyingBasicItemRefList = {}

	-- track required counts of components to avoid overbuying and to allow re-buying only when missing
	bot.currBuyingRequiredCounts = nil         -- map[item_name] = required_count for the current target item
	bot.currBuyingProtectedSet = nil
	bot._purchasedConsumableOnce = {}
	bot._lastPurchaseAttempt = { name = nil, t = -999 }

	bot.rebuildCount = 0
	bot.SecretShop = false

	state.sPurchaseList = RecipeSolver.NormalizePurchaseList(BotBuild['sBuyList'])
	state.sItemSellList = BotBuild['sSellList']

	if state.sPurchaseList == nil or #state.sPurchaseList == 0 then
		print("[ERROR] Can't load purchase list for: " .. state.botName)
		return false
	end

	for i = 1, #state.sPurchaseList
	do
		bot.purchaseListInReverseOrder[i] = state.sPurchaseList[#state.sPurchaseList - i + 1]
	end

	return true
end

function M.HandleARDMSwap(bot, state, deps)
	local solver = deps.solver
	local sellManager = deps.sellManager

	-- ARDM: detect stale hero instance and rebuild purchase list on hero swap
	local isStale, freshBot, freshName = J.IsStaleARDMHero(bot, state.botName)
	if isStale then return true, bot end
	if freshName ~= state.botName then
		if not freshBot:IsAlive() then return true, bot end
		print("[ARDM] Item purchase: hero changed from "..state.botName.." to "..freshName)
		bot = freshBot
		state.botName = freshName

		-- Load new hero's item build
		local heroFile = string.gsub(state.botName, "npc_dota_", "")
		local ok, newBuild = pcall(dofile, GetScriptDirectory().."/BotLib/"..heroFile)
		if ok and newBuild ~= nil and newBuild['sBuyList'] ~= nil then
			state.BotBuild = newBuild
			state.sPurchaseList = solver.NormalizePurchaseList(CounterItems.AdaptPurchaseList(bot, newBuild['sBuyList'], state.BotBuild))
			state.sItemSellList = newBuild['sSellList']
		else
			state.sPurchaseList = {}
			state.sItemSellList = {}
		end

		-- Rebuild purchase list, skipping owned items, duplicate boots, early items
		local bHasUpgradedBoots = solver.HasUpgradedBoots(bot)
		local bHasAnyBoots = bHasUpgradedBoots or Item.HasBuyBoots(bot)
		local tSkipIfUpgradedBoots = {
			item_boots = true, item_phase_boots = true, item_power_treads = true,
			item_tranquil_boots = true, item_arcane_boots = true,
			-- greaves/bearing/travel are intentional upgrades, don't skip
		}

		bot.purchaseListInReverseOrder = {}
		local idx = 0
		for i = #state.sPurchaseList, 1, -1 do
			local itemName = state.sPurchaseList[i]
			local bSkip = false
			if Item.IsItemInHero(itemName) then
				bSkip = true
			elseif GetGameMode() == (GAMEMODE_ARDM or GAMEMODE_ARDM_ID) and DotaTime() > 2 * 60 and solver.tARDMNeverRebuy[itemName] then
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
		for _, itemName in ipairs(state.sPurchaseList) do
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
					if sellManager.SafeSellItem(bot, item) then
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
					if sellManager.SafeSellItem(bot, item) then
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

	return false, bot
end

function M.HandlePosSwapRebuild(bot, state, deps)
	local solver = deps.solver

	-- Detect position swap from !pos command: rebuild purchase list for new role
	if bot.needPurchaseRebuild then
		bot.needPurchaseRebuild = nil
		local nNewPos = J.GetPosition(bot)
		print("[PosSwap] Item purchase rebuild for "..state.botName.." -> pos"..nNewPos)

		-- Reload BotBuild to get new role's item list
		local heroFile = string.gsub(state.botName, "npc_dota_", "")
		local ok, newBuild = pcall(dofile, GetScriptDirectory().."/BotLib/"..heroFile)
		if ok and newBuild ~= nil and newBuild['sBuyList'] ~= nil then
			state.BotBuild = newBuild
			state.sPurchaseList = solver.NormalizePurchaseList(CounterItems.AdaptPurchaseList(bot, newBuild['sBuyList'], state.BotBuild))
			state.sItemSellList = newBuild['sSellList']
		end

		-- Rebuild purchase list, skipping:
		-- 1. Items the bot already owns (final item in inventory)
		-- 2. Items whose ALL components the bot already has (final item effectively built)
		-- 3. Duplicate boots if bot already has boots
		if state.sPurchaseList then
			local bHasUpgradedBoots = solver.HasUpgradedBoots(bot)
			local bHasAnyBoots = bHasUpgradedBoots or Item.HasBuyBoots(bot)
			local tSkipIfUpgradedBoots = {
				item_boots = true, item_phase_boots = true, item_power_treads = true,
				item_tranquil_boots = true, item_arcane_boots = true,
				-- greaves/bearing/travel are intentional upgrades, don't skip
			}

			bot.purchaseListInReverseOrder = {}
			local idx = 0
			for i = #state.sPurchaseList, 1, -1 do
				local itemName = state.sPurchaseList[i]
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
				elseif DotaTime() > 10 * 60 and solver.tARDMNeverRebuy[itemName] then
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
end

local function _applyAdaptedPurchaseList(bot, state, solver, adaptedList, bPreserveCurrent)
	if adaptedList == nil or #adaptedList == 0 then return end
	state.sPurchaseList = solver.NormalizePurchaseList(adaptedList)
	local bHasUpgradedBoots = solver.HasUpgradedBoots(bot)
	local bHasAnyBoots = solver.HasAnyBootsEverywhere(bot)
	local tSkipIfUpgradedBoots = {
		item_boots = true, item_phase_boots = true, item_power_treads = true,
		item_power_treads_agi = true, item_power_treads_str = true, item_power_treads_int = true,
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
	for i = 1, #state.sPurchaseList do
		local it = state.sPurchaseList[i]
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
	if tSatisfiedByUpgrade["item_branches"] or Item.IsItemInHero("item_magic_wand") then
		tSatisfiedByUpgrade["item_double_branches"] = true
		tSatisfiedByUpgrade["item_four_branches"] = true
		tSatisfiedByUpgrade["item_six_branches"] = true
	end

	local curBuying = bPreserveCurrent and bot.currBuyingItemInPurchaseList or nil
	local newRev = {}
	local idx = 0
	for i = #state.sPurchaseList, 1, -1 do
		local itemName = state.sPurchaseList[i]
		local bSkip = false
		if solver.IsItemOwnedEverywhere(bot, itemName) or tSatisfiedByUpgrade[itemName] then
			bSkip = true
		elseif bHasUpgradedBoots and tSkipIfUpgradedBoots[itemName] then
			bSkip = true
		elseif bHasAnyBoots and itemName == 'item_boots' then
			bSkip = true
		elseif state.currentTime > 2 * 60 and (itemName == 'item_branches' or itemName == 'item_double_branches') then
			bSkip = true
		elseif state.currentTime > 8 * 60 and solver.tARDMNeverRebuy[itemName] then
			bSkip = true
		elseif solver.IsOutfitConsumable(itemName) and (state.currentTime > 90 or (bot._purchasedConsumableOnce and bot._purchasedConsumableOnce[itemName])) then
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

function M.ApplyCounterItemAdaptation(bot, state, deps)
	local solver = deps.solver
	local currentTime = state.currentTime
	local botName = state.botName
	local BotBuild = state.BotBuild

	-- Dynamic Enemy-Lineup Counter-Item Adaptation:
	-- Runs once as soon as all 5 enemy heroes are drafted (or at game start), plus a
	-- post-Radiance live game-state re-evaluation for Alchemist (ahead vs behind adaptation).
	if not bot._counterItemsApplied and currentTime >= -45 then
		local enemyProfile = CounterItems.AnalyzeEnemyLineup()
		if enemyProfile.count >= 5 or currentTime >= 0 then
			bot._counterItemsApplied = true
			local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or state.sPurchaseList, BotBuild)
			_applyAdaptedPurchaseList(bot, state, solver, adapted, true)
		end
	elseif botName == 'npc_dota_hero_alchemist'
		and not bot._alchPostRadianceAdapted
		and Item.HasItem(bot, 'item_radiance')
	then
		bot._alchPostRadianceAdapted = true
		local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or state.sPurchaseList, BotBuild)
		_applyAdaptedPurchaseList(bot, state, solver, adapted, true)
	elseif botName == 'npc_dota_hero_life_stealer'
		and not bot._lsPostPhaseAdapted
		and Item.HasItem(bot, 'item_phase_boots')
	then
		-- Re-evaluate Lifestealer post-Phase Boots direction (snowball Radiance vs fighting Basher+Yasha/Armlet!)
		bot._lsPostPhaseAdapted = true
		local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or state.sPurchaseList, BotBuild)
		_applyAdaptedPurchaseList(bot, state, solver, adapted, true)
	elseif not bot._midGameLiveCounterAdapted and currentTime >= 18 * 60 then
		-- Mid-game live enemy-item counter check (e.g. enemy stacked Glimmer Capes -> inject Nullifier; Orchid -> Manta!)
		bot._midGameLiveCounterAdapted = true
		local liveProfile = CounterItems.AnalyzeEnemyLineup()
		if liveProfile.liveGlimmerCount >= 2 or botName == 'npc_dota_hero_life_stealer' then
			local adapted = CounterItems.AdaptPurchaseList(bot, BotBuild['sBuyList'] or state.sPurchaseList, BotBuild)
			_applyAdaptedPurchaseList(bot, state, solver, adapted, true)
		end
	end
end

return M
