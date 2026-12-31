local Item = require( GetScriptDirectory()..'/FunLib/aba_item' )
local Role = require( GetScriptDirectory()..'/FunLib/aba_role' )
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )
local CounterItems = require( GetScriptDirectory()..'/FunLib/aba_counter_items' )

local M = {}

-- Reserve exact peak extra slots for the next/active major item so recipe components +
-- consumables NEVER exceed the hero's 9-slot limit by construction!
-- Stacking onto an ALREADY-OWNED consumable slot costs 0 new slots and stays allowed.
local function GetConsumableSlotBudget(bot, solver)
	local freeTotal = solver.GetTotalFreeSlots(bot)
	local nextTarget = bot.currBuyingItemInPurchaseList
	if nextTarget == nil and bot.purchaseListInReverseOrder ~= nil and #bot.purchaseListInReverseOrder > 0 then
		nextTarget = bot.purchaseListInReverseOrder[#bot.purchaseListInReverseOrder]
	end
	local peakNeeded = solver.ComputeTargetPeakExtraSlots(bot, nextTarget)
	return freeTotal - peakNeeded
end

local function HasStackSlotFor(bot, itemName)
	if bot:FindItemSlot(itemName) >= 0 then return true end
	if (itemName == 'item_ward_observer' or itemName == 'item_ward_sentry') and bot:FindItemSlot('item_ward_dispenser') >= 0 then
		return true
	end
	return false
end

local function CanAffordConsumableSlot(bot, solver, itemName, minExtraBudget)
	if HasStackSlotFor(bot, itemName) then return true end
	return GetConsumableSlotBudget(bot, solver) >= (minExtraBudget or 1)
end

local function HasHealingOnCourier(bot)
	local cour = bot.theCourier
	if cour == nil or cour:IsNull() then return false end
	for s = 0, 8 do
		local it = cour:GetItemInSlot(s)
		if it ~= nil and not it:IsNull() then
			local n = it:GetName()
			if n == 'item_flask' or n == 'item_tango' or n == 'item_bottle' then
				return true
			end
		end
	end
	return false
end

function M.IsThereHealingInStash(unit)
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

function M.HandleDroppedItemRecovery(bot, state, deps)
	local sellManager = deps.sellManager

	-- try to recover own dropped items (only while alive, excluding early consumables & intentionally dropped lotuses, and require free main slot 0..5!)
	if bot:IsAlive() then
		local dropped = GetDroppedItemList()
		for _, d in pairs(dropped) do
			if d ~= nil and d.owner == bot and d.item ~= nil and not d.item:IsNull() then
				local dName = d.item:GetName()
				if sellManager.HasEmptyMainSlot(bot)
				and not string.find(dName, 'token')
				and not string.find(dName, 'famango')
				and not Utils.HasValue(Item['tEarlyConsumableItem'], dName) then
					local dist = GetUnitToLocationDistance(bot, d.location)
					if dist > 200 and dist < 1000 then
						bot:Action_MoveToLocation(d.location)
					elseif dist <= 100 then
						bot:Action_PickUpItem(d.item)
						return true
					end
				end
			end
		end
	end

	if bot:IsAlive() and bot == Utils.GetLoneDruid(bot).hero and not sellManager.HasEmptyMainSlot(bot) then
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
					if (sellManager.HasEmptyMainSlot(bot) or (not sellManager.MAIN_ONLY_PICKUP_ITEMS[dName] and Utils.CountBackpackEmptySpace(bot) > 0))
					and not string.find(dName, 'token')
					and not string.find(dName, 'famango')
					and not Utils.HasValue(Item['tEarlyConsumableItem'], dName)
					and not (string.find(dName, 'boot') and Item.HasItemWithName(bot, 'boot')) then
						local distance = GetUnitToLocationDistance(bot, tDropItem.location)
						if distance > 150 and distance < 1000
						then
							bot:Action_MoveToLocation(tDropItem.location)
							return true
						elseif distance <= 150 then
							bot:Action_PickUpItem(tDropItem.item)
							return true
						end
					end
				end
			end
		end
	end

	return false
end

function M.HandleConsumablesAndPolling(bot, state, deps)
	local solver = deps.solver
	local currentTime = state.currentTime
	local botLevel = state.botLevel
	local botGold = state.botGold
	local botWorth = state.botWorth
	local botMode = state.botMode
	local botHP = state.botHP
	local botCourierValue = state.botCourierValue
	local botStashValue = state.botStashValue
	local botDistanceFromFountain = state.botDistanceFromFountain

	--更新队伍里是否有辅助的定位
	if Role['supportExist'] == nil then Role.UpdateSupportStatus( bot ) end

	--更新敌方是否有隐身英雄或道具的状态
	if Role['invisEnemyExist'] == false then Role.UpdateInvisEnemyStatus( bot ) end

	--更新是否出鞋的状态
	if state.buyBootsStatus == false
		and currentTime > state.lastBootsCheck + 2.0
	then
		state.buyBootsStatus = Item.HasBuyBoots( bot )
		state.lastBootsCheck = currentTime
	end

	--买小净化 (strictly reserve peak slots, cap count & cooldown; allow post-laning farming cores with empty bottle up to 22m!)
	local clarityCap = (J.GetPosition(bot) >= 4) and 3 or 4
	local clarityEndTime = (J.GetPosition(bot) <= 3) and (22 * 60) or (12 * 60)
	local bottleEmptyOrNone = (not J.HasItem(bot, 'item_bottle')) or (Item.GetItemCharges(bot, 'item_bottle') <= 0 and currentTime >= 10 * 60)
	if currentTime < clarityEndTime
	and botWorth < 11000
	and bot:GetManaRegen() < 5.5
	and J.GetMP(bot) < 0.28
	and botDistanceFromFountain > 2500
	and botCourierValue == 0
	and botStashValue == 0
	and bottleEmptyOrNone
	and not J.HasItem(bot, 'item_arcane_boots')
	and (bot._clarityBuys or 0) < clarityCap
	and currentTime >= (bot._lastClarityBuyTime or -999) + 90
	and GetItemStockCount('item_clarity') > 1
	and Item.GetItemCharges(bot, 'item_clarity') <= 0
	and CanAffordConsumableSlot(bot, solver, 'item_clarity', 1)
	and botGold >= GetItemCost( "item_clarity" )
	then
		bot.hasBuyClarity = true
		bot._clarityBuys = (bot._clarityBuys or 0) + 1
		bot._lastClarityBuyTime = currentTime
		bot:ActionImmediate_PurchaseItem( "item_clarity" )
	end

	--辅助定位英雄购买辅助物品
	if J.GetPosition(bot) >= 4
	then
		if currentTime > 30 and currentTime < 8 * 60 and not bot.hasBuyClarity
			and botCourierValue == 0
			and botStashValue == 0
			and Item.GetItemCharges(bot, 'item_clarity') <= 0
			and botGold >= GetItemCost( "item_clarity" )
			and not Role.IsPvNMode()
			and CanAffordConsumableSlot(bot, solver, 'item_clarity', 1)
		then
			bot.hasBuyClarity = true
			bot._clarityBuys = (bot._clarityBuys or 0) + 1
			bot._lastClarityBuyTime = currentTime
			bot:ActionImmediate_PurchaseItem( "item_clarity" )
		elseif botLevel >= 5
			and Role['invisEnemyExist'] == true
			and state.buyBootsStatus == true
			and botGold >= GetItemCost( "item_dust" )
			and CanAffordConsumableSlot(bot, solver, 'item_dust', 1)
			and Item.GetItemCharges( bot, "item_dust" ) <= 0
			and botCourierValue == 0
			and botStashValue == 0
			and not J.HasItem(bot, 'item_ward_sentry')
		then
			bot:ActionImmediate_PurchaseItem( "item_dust" )
		end
	end

	-- Disciplined laning courier sustain (Pos 2 Mid <=4, Pos 1 <=3, Pos 3 <=2, supports <=1;
	-- empty 0-charge Bottle & last-tango tick still proactively ship a Salve at <66% HP for Mid
	-- because walking courier takes ~16-18s — prevents Mid from crashing to 18% HP & emptying Mid to Fountain!):
	local myPosSus = J.GetPosition(bot) or 3
	local sustainCap = (myPosSus == 2) and 4 or ((myPosSus == 1) and 3 or ((myPosSus == 3) and 2 or 1))
	local sustainCD = (myPosSus == 2) and 55 or ((myPosSus == 1) and 75 or 100)
	if currentTime > 30 and currentTime < 10 * 60
	and J.IsInLaningPhase()
	and botLevel <= 8
	and (bot._laneSustainBuys or 0) < sustainCap
	and currentTime >= (bot._lastSustainBuyTime or -999) + sustainCD
	then
		local hasChargedBottle = J.HasItem(bot, 'item_bottle') and (Item.GetItemCharges(bot, 'item_bottle') or 0) > 0
		local hasSustainItem = hasChargedBottle
			or J.HasItem(bot, 'item_tranquil_boots')
			or J.HasItem(bot, 'item_ring_of_health')
			or J.HasItem(bot, 'item_lifesteal')
			or J.HasItem(bot, 'item_mask_of_madness')
		local salveHpThresh = (myPosSus == 2) and 0.66 or ((myPosSus == 1) and 0.58 or ((myPosSus == 3) and 0.50 or 0.36))
		local outOfTangoUrgent = (myPosSus <= 3) and (J.GetHP(bot) < salveHpThresh)
		if not hasSustainItem
		and bot:IsAlive()
		and botDistanceFromFountain > 2200
		and bot:FindItemSlot('item_flask') < 0
		and bot:FindItemSlot('item_tango') < 0
		and bot:FindItemSlot('item_tango_single') < 0
		and not bot:HasModifier('modifier_elixer_healing')
		and not bot:HasModifier('modifier_filler_heal')
		and not bot:HasModifier('modifier_flask_healing')
		and (outOfTangoUrgent or not bot:HasModifier('modifier_tango_heal'))
		and not bot:HasModifier('modifier_fountain_aura_buff')
		and not bot:HasModifier('modifier_juggernaut_healing_ward_heal')
		and not bot:HasModifier('modifier_warlock_shadow_word')
		and not M.IsThereHealingInStash(bot)
		and not HasHealingOnCourier(bot)
		then
			local maxRegenForSalve = outOfTangoUrgent and 14 or 6
			if J.GetHP(bot) < salveHpThresh
			and CanAffordConsumableSlot(bot, solver, 'item_flask', 1)
			and bot:GetHealthRegen() <= maxRegenForSalve
			and botGold >= GetItemCost('item_flask')
			and GetItemStockCount('item_flask') >= 1
			then
				bot._laneSustainBuys = (bot._laneSustainBuys or 0) + 1
				bot._lastSustainBuyTime = currentTime
				bot:ActionImmediate_PurchaseItem('item_flask')
			elseif myPosSus <= 3
			and currentTime < 5 * 60
			and botLevel <= 4
			and J.GetHP(bot) < 0.52
			and CanAffordConsumableSlot(bot, solver, 'item_tango', 1)
			and botGold >= GetItemCost('item_tango')
			then
				bot._laneSustainBuys = (bot._laneSustainBuys or 0) + 1
				bot._lastSustainBuyTime = currentTime
				bot:ActionImmediate_PurchaseItem('item_tango')
			end
		end
	end

	-- Observer and Sentry Wards
	if J.GetPosition(bot) == 4 and DotaTime() > 300 and botWorth < 25000
	then
		local wardType = 'item_ward_sentry'
		local hasSentrySlot = CanAffordConsumableSlot(bot, solver, wardType, 1)
		local sentryCD = Role['invisEnemyExist'] and 35 or 120

		if GetItemStockCount(wardType) > 1
		and botGold >= GetItemCost(wardType)
		and hasSentrySlot
		and Item.GetItemCharges(bot, wardType) < 1
		and botCourierValue == 0
		and botStashValue == 0
		and currentTime >= (bot._lastSentryBuyTime or -999) + sentryCD
		then
			bot._lastSentryBuyTime = currentTime
			bot:ActionImmediate_PurchaseItem(wardType)
		end
	end

	local myPosWard = J.GetPosition(bot)
	if (myPosWard == 5 or myPosWard == 4) and botWorth < 25000
	then
		local wardType = 'item_ward_observer'
		-- Strictly preserve peak slots for active/next major item; stacking onto existing ward/dispenser costs 0 slots!
		local hasWardSlot = CanAffordConsumableSlot(bot, solver, wardType, 1)
		local minStock = (myPosWard == 5) and 1 or 2

		if GetItemStockCount(wardType) >= minStock
		and botGold >= GetItemCost(wardType)
		and hasWardSlot
		and Item.GetItemCharges(bot, wardType) < 2
		and botCourierValue == 0
		then
			bot:ActionImmediate_PurchaseItem(wardType)
		end
	end

	-- Smoke of Deceit (reliable post-laning purchases by Pos 5, or Pos 4 backup, for 3/4/5 smoke ganks!)
	local myPosSmoke = J.GetPosition(bot)
	local hasFreeSmokeSlot = CanAffordConsumableSlot(bot, solver, 'item_smoke_of_deceit', 1)
	if (myPosSmoke == 5 or myPosSmoke == 4)
	and hasFreeSmokeSlot
	and GetItemStockCount('item_smoke_of_deceit') >= 1
	and botGold >= GetItemCost('item_smoke_of_deceit')
	and Item.GetItemCharges(bot, 'item_smoke_of_deceit') == 0
	and botCourierValue == 0
	and botStashValue == 0
	then
		local teamHasSmoke = false
		local pos5CanBuy = false
		for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
		do
			if J.IsValidHero(allyHero) then
				for s = 0, 14 do
					local it = allyHero:GetItemInSlot(s)
					if it ~= nil and not it:IsNull() and it:GetName() == 'item_smoke_of_deceit' then
						teamHasSmoke = true
						break
					end
				end
				if not teamHasSmoke and allyHero.theCourier ~= nil and not allyHero.theCourier:IsNull() then
					for s = 0, 8 do
						local it = allyHero.theCourier:GetItemInSlot(s)
						if it ~= nil and not it:IsNull() and it:GetName() == 'item_smoke_of_deceit' then
							teamHasSmoke = true
							break
						end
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
			if DotaTime() < 0 and not state.initSmoke and myPosSmoke == 5 and GetItemStockCount('item_smoke_of_deceit') > 1 then
				state.initSmoke = true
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
	and CanAffordConsumableSlot(bot, solver, 'item_blood_grenade', 2)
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
	if state.buyRD == false
		and currentTime < 0
	then
		state.buyRD = true
	end

	--死前如果会损失金钱则购买额外TP
	local tpCost = GetItemCost( "item_tpscroll" )
	if botGold >= tpCost
		and bot:IsAlive()
		and botGold < ( tpCost + botWorth / 40 )
		and botHP < 0.08
		and botHP >= 1
		and bot:WasRecentlyDamagedByAnyHero( 3.1 )
		and not solver.HasSufficientTp(bot, state)
		and Item.GetItemCharges( bot, 'item_tpscroll' ) <= 2
	then
		bot:ActionImmediate_PurchaseItem( "item_tpscroll" )
	end

	--正常买备用tp
	if currentTime > 4 * 60
		and botCourierValue <= 100
		and botGold >= tpCost
		and not solver.HasSufficientTp(bot, state)
		and state.botName ~= "npc_dota_hero_meepo" -- don't let meepo buy tp
		and state.botName ~= "npc_dota_hero_lone_druid_bear"
	then
		local tCharges = Item.GetItemCharges( bot, 'item_tpscroll' )
		if bot:HasModifier("modifier_teleporting") then tCharges = tCharges - 1 end
		if tCharges <= 0 or ( botLevel >= 18 and currentTime > 25 * 60 and tCharges <= 1 )
		then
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
		and CanAffordConsumableSlot(bot, solver, 'item_dust', 1)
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
			if bot:ActionImmediate_SwapItems( raindrop, 6 ) then
				bot.switchTime = currentTime
			end
		end
	end
end

function M.HandleAlchemistScepterGifting(bot, state)
	local currentTime = state.currentTime
	local botName = state.botName
	local botWorth = state.botWorth
	local botGold = state.botGold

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
			if bot:ActionImmediate_SwapItems(scepSlot, targetMain) then
				bot._alchSwappedBpSlot = scepSlot
				bot._lastAlchScepSwapTime = currentTime
			end
		elseif scepSlot < 0 and bot._alchSwappedBpSlot ~= nil then
			local bpItem = bot:GetItemInSlot(bot._alchSwappedBpSlot)
			if bpItem == nil then
				bot._alchSwappedBpSlot = nil
			else
				for ms = 0, 5 do
					if bot:GetItemInSlot(ms) == nil then
						if bot:ActionImmediate_SwapItems(bot._alchSwappedBpSlot, ms) then
							bot._alchSwappedBpSlot = nil
						end
						break
					end
				end
			end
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
end

return M
