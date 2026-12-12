-- ============================================================================
-- mode_item_generic.lua (Slot 21: BOT_MODE_ITEM)
-- Lua replication of CDOTA_BotMode_Item (server.dll @ 0x18247c790 / 0x18249ac00 / 0x182528e60):
--   * Priority 3: item_aegis, item_rapier, item_roshans_banner, item_refresher_shard
--   * Priority 2: item_cheese, item_aghanims_shard_roshan
--   * Priority 1: item_gem (only if team lacks a gem AND enemy has invis threat)
--   * 10s attempt timeout -> 180s blacklist cooldown prevents unreachable-item deadlocks!
-- ============================================================================

local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')

local targetDrop = nil
local targetPriority = 0
local attemptStartedAt = nil
local attemptKey = nil
local failedUntil = {} -- [dropKey] = DotaTime() + 180

local function DropKey(drop)
	if drop == nil or drop.item == nil or drop.location == nil then return nil end
	local name = drop.item:GetName() or "item"
	return string.format("%s_%d_%d", name, math.floor(drop.location.x / 100), math.floor(drop.location.y / 100))
end

local function HasAnyFreeSlot(u)
	for slot = 0, 8 do
		if u:GetItemInSlot(slot) == nil then
			return true
		end
	end
	return false
end

local function TeamAlreadyHasGem()
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m:IsAlive() then
			for slot = 0, 8 do
				local it = m:GetItemInSlot(slot)
				if it ~= nil and it:GetName() == 'item_gem' then
					return true
				end
			end
		end
	end
	return false
end

local function EnemyHasInvisThreat()
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
		if J.IsValidHero(enemy) then
			local n = enemy:GetUnitName() or ""
			if n == 'npc_dota_hero_riki' or n == 'npc_dota_hero_bounty_hunter' or n == 'npc_dota_hero_clinkz'
			or n == 'npc_dota_hero_nyx_assassin' or n == 'npc_dota_hero_weaver' or n == 'npc_dota_hero_mirana'
			or n == 'npc_dota_hero_sand_king' or n == 'npc_dota_hero_templar_assassin' or n == 'npc_dota_hero_treant'
			or n == 'npc_dota_hero_invoker' or n == 'npc_dota_hero_broodmother' then
				return true
			end
			for slot = 0, 5 do
				local it = enemy:GetItemInSlot(slot)
				if it ~= nil then
					local iname = it:GetName()
					if iname == 'item_invis_sword' or iname == 'item_silver_edge' or iname == 'item_glimmer_cape' then
						return true
					end
				end
			end
		end
	end
	return false
end

local function ShouldPreferOtherAllyForPriorityItem(itemName, dropLoc)
	if itemName ~= 'item_aegis' and itemName ~= 'item_rapier' then return false end
	local myPos = J.GetPosition(bot)
	local myPrio = (myPos == 1 and 1) or (myPos == 2 and 2) or (myPos == 3 and 3) or (myPos + 3)
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() then
			if GetUnitToLocationDistance(m, dropLoc) <= 1200 and HasAnyFreeSlot(m) then
				local p = J.GetPosition(m)
				local prio = (p == 1 and 1) or (p == 2 and 2) or (p == 3 and 3) or (p + 3)
				if not m:IsBot() and p <= 3 then return true end
				if prio < myPrio then return true end
			end
		end
	end
	return false
end

local function ClassifyDropPriority(itemName)
	if itemName == nil or string.find(itemName, 'item_foragers') then return 0 end
	if itemName == 'item_aegis' or itemName == 'item_rapier'
	or itemName == 'item_roshans_banner' or itemName == 'item_refresher_shard' then
		return 3
	end
	if itemName == 'item_cheese' or itemName == 'item_aghanims_shard_roshan' then
		return 2
	end
	if itemName == 'item_gem' then
		if not TeamAlreadyHasGem() and EnemyHasInvisThreat() then
			return 1
		end
		return 0
	end
	return 0
end

local function FreeSlotForPickup(prio)
	-- First check if main inventory (0..5) already has an empty slot
	for slot = 0, 5 do
		if bot:GetItemInSlot(slot) == nil then return true end
	end
	-- Try moving cheapest main-inventory item into an empty backpack slot (6..8)
	local freeBack = nil
	for slot = 6, 8 do
		if bot:GetItemInSlot(slot) == nil then
			freeBack = slot
			break
		end
	end
	local cheapestSlot = nil
	local cheapestCost = 999999
	for slot = 0, 5 do
		local it = bot:GetItemInSlot(slot)
		if it ~= nil then
			local n = it:GetName()
			local isBoots = (string.find(n, 'boots') ~= nil or n == 'item_power_treads'
				or n == 'item_guardian_greaves' or n == 'item_berserkers_sabatons')
			if n ~= 'item_aegis' and n ~= 'item_rapier' and n ~= 'item_gem' and not isBoots then
				local cost = GetItemCost(n) or 99999
				if cost < cheapestCost then
					cheapestCost = cost
					cheapestSlot = slot
				end
			end
		end
	end
	if freeBack ~= nil and cheapestSlot ~= nil then
		bot:ActionImmediate_SwapItems(cheapestSlot, freeBack)
		-- Wait 1 tick for the swap to vacate main slot 0..5 before issuing Action_PickUpItem
		return false
	end
	-- For Priority 3 (Aegis/Rapier/Banner/Refresher Shard), drop cheapest cheap item (< 500g) if totally full
	if prio >= 3 and cheapestSlot ~= nil and cheapestCost <= 500 then
		local it = bot:GetItemInSlot(cheapestSlot)
		if it ~= nil then
			bot:Action_DropItem(it, bot:GetLocation())
			-- Wait for drop action to complete before calling Action_PickUpItem (avoids order 68!)
			return false
		end
	end
	return false
end

function GetDesire()
	if not bot:IsAlive() or bot:IsInvulnerable() or bot:IsIllusion()
	or J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		targetDrop = nil
		targetPriority = 0
		return BOT_MODE_DESIRE_NONE
	end

	-- Yield to Tormentor hard lock (Roshan drops inside pit are also handled by mode_roshan_generic)
	if Strategy.GetTormentorLockLevel() == "hard" then
		targetDrop = nil
		targetPriority = 0
		return BOT_MODE_DESIRE_NONE
	end

	local now = DotaTime()
	local bestDrop = nil
	local bestPrio = 0
	local bestDesire = 0

	for _, drop in pairs(GetDroppedItemList() or {}) do
		if drop ~= nil and drop.item ~= nil and drop.location ~= nil then
			local key = DropKey(drop)
			if key ~= nil and (failedUntil[key] == nil or now >= failedUntil[key]) then
				local iName = drop.item:GetName()
				local prio = ClassifyDropPriority(iName)
				if prio > 0 and not ShouldPreferOtherAllyForPriorityItem(iName, drop.location) then
					local dist = GetUnitToLocationDistance(bot, drop.location)
					local maxRange = (prio >= 3) and 2800 or 1800
					if dist <= maxRange and (HasAnyFreeSlot(bot) or prio >= 3) then
						-- Mirrors C++ 0x18247c790: skip if enemies heavily guard the item (unless already within 220u!)
						local fight = Strategy.EvaluateAreaFight(drop.location, 1200, bot)
						if dist <= 220 or fight.enemyCount == 0 or not fight.suicide then
							local baseDesire = (prio == 3 and 0.95) or (prio == 2 and 0.86) or 0.72
							local desire = baseDesire * RemapValClamped(dist, 200, maxRange, 1.0, 0.82)
							if desire > bestDesire then
								bestDesire = desire
								bestDrop = drop
								bestPrio = prio
							end
						end
					end
				end
			end
		end
	end

	targetDrop = bestDrop
	targetPriority = bestPrio
	return bestDesire
end

function OnStart()
	attemptStartedAt = DotaTime()
	attemptKey = DropKey(targetDrop)
end

function OnEnd()
	targetDrop = nil
	targetPriority = 0
	attemptStartedAt = nil
	attemptKey = nil
end

function Think()
	if not bot:IsAlive() or J.CanNotUseActionExceptQueue(bot) then return end
	if targetDrop == nil or targetDrop.item == nil or targetDrop.location == nil then return end

	local now = DotaTime()
	local key = DropKey(targetDrop)
	if attemptKey ~= key then
		attemptKey = key
		attemptStartedAt = now
	end
	-- C++ 0x18249ac00 anti-deadlock: abort after 10s & blacklist this drop for 180s!
	if attemptStartedAt ~= nil and (now - attemptStartedAt) > 10.0 then
		if key ~= nil then
			failedUntil[key] = now + 180.0
		end
		targetDrop = nil
		return
	end

	local dist = GetUnitToLocationDistance(bot, targetDrop.location)
	if dist > 200 then
		bot:Action_MoveToLocation(targetDrop.location)
		return
	end

	if FreeSlotForPickup(targetPriority) then
		bot:Action_PickUpItem(targetDrop.item)
	end
end
