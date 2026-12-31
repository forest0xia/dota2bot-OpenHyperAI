local GAMEMODE_TURBO = GAMEMODE_TURBO or 23

local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )

local M = {}

local BOOTS_TIER = {
	item_boots = 1,
	item_tranquil_boots = 2,
	item_phase_boots = 2,
	item_power_treads = 2,
	item_arcane_boots = 2,
	item_guardian_greaves = 3,
	item_boots_of_bearing = 3,
	item_berserkers_sabatons = 3,
	item_travel_boots = 4,
	item_travel_boots_2 = 5,
}

local NEVER_EVICT_MAIN = {
	item_aegis = true,
	item_rapier = true,
	item_gem = true,
	item_cheese = true,
	item_refresher_shard = true,
	item_moon_shard = true,
}

local TOP_TIER_PROMOTION_ITEMS = {
	item_aegis = true,
	item_rapier = true,
	item_gem = true,
	item_cheese = true,
	item_refresher_shard = true,
}

local HIGH_PRIORITY_ITEMS = {
	item_black_king_bar = true,
}

local WARD_ITEMS = {
	item_ward_observer = true,
	item_ward_sentry = true,
	item_ward_dispenser = true,
}

local HYSTERESIS_THRESHOLD = 400

local function FindSoleBestBootSlot(bot)
	local bestSlot = nil
	local bestTier = 0
	for slot = 0, 8 do
		local hItem = bot:GetItemInSlot(slot)
		if hItem ~= nil and not hItem:IsNull() then
			local name = hItem:GetName()
			local tier = name ~= nil and BOOTS_TIER[name] or nil
			if tier ~= nil then
				if tier > bestTier then
					bestTier = tier
					bestSlot = slot
				end
			end
		end
	end
	return bestSlot
end

local function IsIntentionallyStashedWard(bot, name, botMode)
	return WARD_ITEMS[name] == true and J.GetPosition(bot) >= 4 and botMode ~= BOT_MODE_WARD
end

local function IsIntentionallyStashedRaindrop(bot, hItem, name, botMode, currentTime, nearbyEnemies)
	if name ~= 'item_infused_raindrop' then
		return false
	end
	if currentTime <= 180 or currentTime >= 1800 then
		return false
	end
	local charges = hItem:GetCurrentCharges() or 0
	if charges ~= 1 and charges < 7 then
		return false
	end
	if (nearbyEnemies ~= nil and #nearbyEnemies > 0)
		or botMode == BOT_MODE_ROSHAN
		or bot:WasRecentlyDamagedByAnyHero(3.1)
	then
		return true
	end
	return false
end

local function NeedsConsumableNow(bot, name, currentTime)
	if bot:DistanceFromFountain() < 1800 then return false end
	if name == 'item_tango' or name == 'item_tango_single' then
		local lostHP = bot:GetMaxHealth() - bot:GetHealth()
		local thresh = (currentTime > 12 * 60) and 25 or 115
		return (lostHP >= thresh or currentTime > 18 * 60)
			and not bot:HasModifier('modifier_tango_heal')
			and not bot:HasModifier('modifier_flask_healing')
	end
	if name == 'item_flask' then
		return (bot:GetMaxHealth() - bot:GetHealth()) >= 260
			and not bot:HasModifier('modifier_flask_healing')
	end
	if name == 'item_clarity' then
		local mpThresh = (currentTime > 12 * 60) and 0.78 or 0.62
		return J.GetMP(bot) < mpThresh
			and not bot:HasModifier('modifier_clarity_potion')
	end
	return false
end

local function IsProtectedMainItem(bot, slot, name, botMode, currentTime, soleBestBootSlot)
	if slot == soleBestBootSlot then
		return true
	end
	if NEVER_EVICT_MAIN[name] then
		return true
	end
	if name == 'item_ultimate_scepter'
		and bot:GetUnitName() == 'npc_dota_hero_alchemist'
		and bot._alchBuyingGiftScepter
	then
		return true
	end
	if WARD_ITEMS[name] and botMode == BOT_MODE_WARD then
		return true
	end
	if name == 'item_smoke_of_deceit' then
		if (bot._smokeProtectedUntil ~= nil and currentTime < bot._smokeProtectedUntil)
			or (bot._smokeSwapReadyAt ~= nil and currentTime < bot._smokeSwapReadyAt + 10)
			or botMode == BOT_MODE_ROSHAN
		then
			return true
		end
	end
	if (name == 'item_clarity' or name == 'item_flask' or name == 'item_tango' or name == 'item_tango_single') then
		if bot._consumableProtectedUntil ~= nil then
			local protectedUntil = bot._consumableProtectedUntil[name]
			if protectedUntil ~= nil and currentTime < protectedUntil then
				return true
			end
		end
		if NeedsConsumableNow(bot, name, currentTime) then
			return true
		end
	end
	return false
end

local function ScoreItem(bot, slot, hItem, name, isBp, botMode, currentTime, nearbyEnemies, soleBestBootSlot)
	if name == nil then
		return 0
	end
	if string.find(name, '^item_recipe_') then
		return 0
	end
	if isBp and name == 'item_horn_of_battle_greater' then
		return 0
	end
	if IsIntentionallyStashedWard(bot, name, botMode) then
		return 0
	end
	if IsIntentionallyStashedRaindrop(bot, hItem, name, botMode, currentTime, nearbyEnemies) then
		return 0
	end
	if NeedsConsumableNow(bot, name, currentTime) then
		return 6500
	end
	if currentTime < 9 * 60 and (name == 'item_tango' or name == 'item_tango_single' or name == 'item_flask' or name == 'item_clarity') then
		return 1400
	end
	if (name == 'item_famango' or name == 'item_great_famango')
		and J.IsCore(bot)
		and currentTime > 25 * 60
	then
		return 50
	end

	local score = GetItemCost(name) or 0
	if TOP_TIER_PROMOTION_ITEMS[name] then
		score = 10000 + score
	elseif name == 'item_moon_shard' then
		if (bot:GetNetWorth() or 0) >= 18000 then
			score = 10000 + score
		end
	elseif HIGH_PRIORITY_ITEMS[name] then
		score = score + 1500
	end
	if slot == soleBestBootSlot then
		score = score + 3000
	end
	return score
end

function M.RebalanceInventory(bot, state)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion()
		or bot:IsChanneling() or bot:HasModifier('modifier_teleporting')
	then
		return false
	end

	if bot:GetUnitName() == 'npc_dota_hero_alchemist' and bot._alchSwappedBpSlot ~= nil then
		return false
	end

	-- Fast exit if backpack slots 6..8 are all empty
	local hasBpItem = false
	for bpSlot = 6, 8 do
		local it = bot:GetItemInSlot(bpSlot)
		if it ~= nil and not it:IsNull() then
			hasBpItem = true
			break
		end
	end
	if not hasBpItem then
		return false
	end

	local currentTime = (state ~= nil and state.currentTime) or DotaTime()
	local botMode = (state ~= nil and state.botMode) or bot:GetActiveMode()
	local soleBestBootSlot = FindSoleBestBootSlot(bot)
	local nearbyEnemies1600 = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE) or {}

	-- Pass 1: Empty-Main Promotion (prefer highest empty main slot for boots so boots stay away from slot 0)
	local emptyMainSlot = nil
	local lastEmptyMainSlot = nil
	for mainSlot = 0, 5 do
		if bot:GetItemInSlot(mainSlot) == nil then
			if emptyMainSlot == nil then emptyMainSlot = mainSlot end
			lastEmptyMainSlot = mainSlot
		end
	end

	if emptyMainSlot ~= nil then
		-- Preserve a main-inventory slot freshly vacated for high-priority ground pickup (Aegis/Cheese/Rapier/etc.)
		-- so inventory rebalancer never ping-pongs backpack items back into the empty slot!
		if bot._pickupEmptyMainSlotUntil ~= nil and currentTime < bot._pickupEmptyMainSlotUntil then
			return false
		end
		local bestBpSlot = nil
		local bestBpScore = -1
		local fallbackHornSlot = nil

		for bpSlot = 6, 8 do
			local bpItem = bot:GetItemInSlot(bpSlot)
			if bpItem ~= nil and not bpItem:IsNull() then
				local bpName = bpItem:GetName()
				if bpName ~= nil
					and not IsIntentionallyStashedRaindrop(bot, bpItem, bpName, botMode, currentTime, nearbyEnemies1600)
					and not IsIntentionallyStashedWard(bot, bpName, botMode)
				then
					if bpName == 'item_horn_of_battle_greater' then
						if fallbackHornSlot == nil then
							fallbackHornSlot = bpSlot
						end
					else
						local score = ScoreItem(bot, bpSlot, bpItem, bpName, true, botMode, currentTime, nearbyEnemies1600, soleBestBootSlot)
						if score > bestBpScore then
							bestBpScore = score
							bestBpSlot = bpSlot
						end
					end
				end
			end
		end

		if bestBpSlot == nil then
			bestBpSlot = fallbackHornSlot
		end

		if bestBpSlot ~= nil then
			local targetSlot = (bestBpSlot == soleBestBootSlot and lastEmptyMainSlot ~= nil) and lastEmptyMainSlot or emptyMainSlot
			local swapped = bot:ActionImmediate_SwapItems(bestBpSlot, targetSlot)
			if swapped then
				bot._lastRebalanceSwapTime = currentTime
				return true
			end
		end
		return false
	end

	-- Pass 2: Priority Rebalance with Hysteresis
	local inShop = (bot:DistanceFromFountain() == 0 or bot:DistanceFromSecretShop() == 0)
	if not inShop then
		local nearbyEnemies1000 = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE) or {}
		if #nearbyEnemies1000 > 0 or bot:WasRecentlyDamagedByAnyHero(3.0) then
			return false
		end
	end

	local bestBpSlot = nil
	local bestBpScore = 0
	for bpSlot = 6, 8 do
		local bpItem = bot:GetItemInSlot(bpSlot)
		if bpItem ~= nil and not bpItem:IsNull() then
			local bpName = bpItem:GetName()
			local score = ScoreItem(bot, bpSlot, bpItem, bpName, true, botMode, currentTime, nearbyEnemies1600, soleBestBootSlot)
			if score > bestBpScore then
				bestBpScore = score
				bestBpSlot = bpSlot
			end
		end
	end

	if bestBpSlot == nil or bestBpScore <= 0 then
		return false
	end

	local worstMainSlot = nil
	local worstMainScore = 9999999
	for mainSlot = 0, 5 do
		local mainItem = bot:GetItemInSlot(mainSlot)
		if mainItem ~= nil and not mainItem:IsNull() then
			local mainName = mainItem:GetName()
			if mainName ~= nil and not IsProtectedMainItem(bot, mainSlot, mainName, botMode, currentTime, soleBestBootSlot) then
				local score = ScoreItem(bot, mainSlot, mainItem, mainName, false, botMode, currentTime, nearbyEnemies1600, soleBestBootSlot)
				if score < worstMainScore then
					worstMainScore = score
					worstMainSlot = mainSlot
				end
			end
		end
	end

	if worstMainSlot ~= nil and bestBpScore >= worstMainScore + HYSTERESIS_THRESHOLD then
		local bpItem = bot:GetItemInSlot(bestBpSlot)
		local bpName = bpItem ~= nil and not bpItem:IsNull() and bpItem:GetName() or nil
		local swapped = bot:ActionImmediate_SwapItems(bestBpSlot, worstMainSlot)
		if swapped then
			bot._lastRebalanceSwapTime = currentTime
			if bpName ~= nil and NeedsConsumableNow(bot, bpName, currentTime) then
				bot._consumableProtectedUntil = bot._consumableProtectedUntil or {}
				bot._consumableProtectedUntil[bpName] = currentTime + 11.0
			end
			return true
		end
	end

	return false
end

M.BOOTS_TIER = BOOTS_TIER
M.NEVER_EVICT_MAIN = NEVER_EVICT_MAIN
M.GAMEMODE_TURBO = GAMEMODE_TURBO

return M
