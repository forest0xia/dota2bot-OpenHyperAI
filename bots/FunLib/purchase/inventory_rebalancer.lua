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
	item_roshans_banner = true,
	item_cheese = true,
	item_refresher_shard = true,
	item_moon_shard = true,
}

local TOP_TIER_PROMOTION_ITEMS = {
	item_aegis = true,
	item_rapier = true,
	item_gem = true,
	item_roshans_banner = true,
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
	if (name == 'item_clarity' or name == 'item_flask')
		and bot._consumableProtectedUntil ~= nil
	then
		local protectedUntil = bot._consumableProtectedUntil[name]
		if protectedUntil ~= nil and currentTime < protectedUntil then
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

	-- Pass 1: Empty-Main Promotion
	local emptyMainSlot = nil
	for mainSlot = 0, 5 do
		if bot:GetItemInSlot(mainSlot) == nil then
			emptyMainSlot = mainSlot
			break
		end
	end

	if emptyMainSlot ~= nil then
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
			local swapped = bot:ActionImmediate_SwapItems(bestBpSlot, emptyMainSlot)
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
		local swapped = bot:ActionImmediate_SwapItems(bestBpSlot, worstMainSlot)
		if swapped then
			bot._lastRebalanceSwapTime = currentTime
			return true
		end
	end

	return false
end

M.BOOTS_TIER = BOOTS_TIER
M.NEVER_EVICT_MAIN = NEVER_EVICT_MAIN
M.GAMEMODE_TURBO = GAMEMODE_TURBO

return M
