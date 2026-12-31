local Role = require( GetScriptDirectory()..'/FunLib/aba_role' )

local ItemQueries = {}

function ItemQueries.attach( Item, ItemLists, ItemRecipes )

	local tSpecifiedItemIndex = ItemLists.tSpecifiedItemIndex
	local tDebugItemList = ItemLists.tDebugItemList
	local tTopItemList = ItemLists.tTopItemList
	local tCanNotSwitchItemList = ItemLists.tCanNotSwitchItemList
	local tConsumableItemList = ItemLists.tConsumableItemList
	local tNotSellItemList = ItemLists.tNotSellItemList
	local tSmallItemList = ItemLists.tSmallItemList
	local tNeutralItemLevelList = ItemLists.tNeutralItemLevelList
	local tDefineItemRealName = ItemRecipes.tDefineItemRealName

	function Item.IsConsumableItem( sItemName )

		return tConsumableItemList[sItemName] == true

	end


	function Item.IsSmallItem( sItemName )

		return tSmallItemList[sItemName] ~= nil

	end

	function Item.IsNeutralItem( sItemName )

		return tNeutralItemLevelList[sItemName] ~= nil

	end

	function Item.GetNeutralItemLevel( sItemName )

		if tNeutralItemLevelList[sItemName] == nil then return 0 end

		return tNeutralItemLevelList[sItemName]

	end

	function Item.GetMinTeamNeutralItemLevel()

		local nMinItemLevel = 999
		for i = 1, #GetTeamPlayers( GetTeam() )
		do
			local member = GetTeamMember( i )
			if	member ~= nil
			then
				local hNeutralItem = member:GetItemInSlot( 16 )
				if hNeutralItem ~= nil
				then
					local sNeutralItemName = hNeutralItem:GetName()
					if Item.GetNeutralItemLevel( sNeutralItemName ) < nMinItemLevel
					then
						nMinItemLevel = Item.GetNeutralItemLevel( sNeutralItemName )
					end
				else
					nMinItemLevel = 0
					break
				end
			end
		end

		return nMinItemLevel

	end

	function Item.GetInUseNeutralItemLevel( bot )

		local hNeutralItem = bot:GetItemInSlot( 16 )
		if hNeutralItem ~= nil
		then
			local sNeutralItemName = hNeutralItem:GetName()
			return Item.GetNeutralItemLevel( sNeutralItemName )
		end

		return 0

	end




	function Item.IsNotSellItem( sItemName )

		return tNotSellItemList[sItemName] == true

	end


	function Item.IsCanNotSwitchItem( sItemName )

		return tCanNotSwitchItemList[sItemName] == true

	end


	function Item.IsDebugItem( sItemName )

		return tDebugItemList[sItemName] == true

	end

	--重点关注的物品
	function Item.IsSpecifiedItem( sItemName )

		return tSpecifiedItemIndex[sItemName] == true

	end


	function Item.IsTopItem( sItemName )

		return tTopItemList[sItemName] == true

	end


	function Item.IsExistInTable( u, tUnits )

		for _, t in pairs( tUnits )
		do
			if u == t then return true end
		end

		return false

	end


	function Item.HasItem( bot, itemName )

		return bot:FindItemSlot( itemName ) >= 0

	end

	function Item.HasItemWithName( bot, iname )
		for i = 0, 8 do
			local item = bot:GetItemInSlot( i )
			if item ~= nil then
				if string.find(item:GetName(), iname) then return true end
			end
		end
		return false
	end


	function Item.IsItemInHero( sItemName )
		return Item.IsItemInTargetHero( sItemName, GetBot() )
	end

	function Item.IsItemInTargetHero( sItemName, bot )
		--7.33
		if sItemName == 'item_double_flask'
		then return Item.IsItemInHero( 'item_flask' ) end
		
		if sItemName == 'item_flask' and GetItemStockCount( 'item_flask' ) == 0
		then return true end
		

		if tDefineItemRealName[sItemName] ~= nil
		then return Item.IsItemInHero( tDefineItemRealName[sItemName] ) end

		if string.find( sItemName, 'item_double' ) ~= nil
		then return Item.GetItemCountInSolt( bot, string.gsub( sItemName, "_double", "" ), 0, 8 ) >= 2 end

		if string.find( sItemName, 'PvN_' ) ~= nil then return Item.IsItemInHero( 'item_moon_shard' ) end

		if sItemName == 'item_ultimate_scepter' and bot:HasScepter() then
			-- Allow Alchemist to keep buying gift Aghanim's Scepters for teammates even after he already has Aghs!
			if bot:GetUnitName() == 'npc_dota_hero_alchemist' and bot._alchBuyingGiftScepter == true then
				return bot:FindItemSlot('item_ultimate_scepter') >= 0
			end
			return true
		end
		
		if sItemName == 'item_moon_shard' and bot:HasModifier( "modifier_item_moon_shard_consumed" ) then return true end

		if sItemName == 'item_ultimate_scepter_2' then return ( bot:HasScepter() and bot:FindItemSlot('item_ultimate_scepter') < 0 ) end

		local nItemSolt = bot:FindItemSlot( sItemName )

		return nItemSolt >= 0 and ( nItemSolt <= 8 or Item.IsTopItem( sItemName ) )
	end

	--获取物品当前不重复基础构造
	function Item.GetBasicItems( sItemList )

		local bot = GetBot()
		local tBasicItem = {}

		for i, v in pairs( sItemList )
		do
			local bRepeatedItem = Item.IsItemInHero( v )
			if bRepeatedItem == false
				or v == bot.sLastRepeatItem
			then
				if Item[v] ~= nil	
				then		
					for _, w in pairs( Item.GetBasicItems( Item[v] ) )
					do
						tBasicItem[#tBasicItem + 1] = w
					end
				elseif Item[v] == nil
					then
						tBasicItem[#tBasicItem + 1] = v
				end
			else
				if Item.GetItemCount( GetBot(), v ) <= 1 --能修复"两个"系列重复的问题
				then
					bot.sLastRepeatItem = v	--能修复单重重复的问题
				end
			end
		end

		return tBasicItem

	end

	-- function Item.ItemBasicItemsNotInHeroSlots(finalItem, bot)
		
	-- end

	local tAllBootsSet = {
		item_boots = true,
		item_phase_boots = true,
		item_power_treads = true,
		item_tranquil_boots = true,
		item_arcane_boots = true,
		item_travel_boots = true,
		item_travel_boots_2 = true,
		item_guardian_greaves = true,
		item_boots_of_bearing = true,
		item_berserkers_sabatons = true,
	}

	function Item.GetMainInvLessValItemSlot( bot )

		local bootCount = 0
		for i = 0, 5
		do
			local item = bot:GetItemInSlot( i )
			if item == nil
			then
				return i
			end
			if not item:IsNull() and tAllBootsSet[item:GetName()] then
				bootCount = bootCount + 1
			end
		end

		local minPrice = 10000
		local minSlot = - 1
		local soleBootSlot = - 1
		for i = 0, 5
		do
			local item = bot:GetItemInSlot( i )
			if item ~= nil and not item:IsNull()
				and not Item.IsCanNotSwitchItem( item:GetName() )
			then
				local itemName = item:GetName()
				if bootCount == 1 and tAllBootsSet[itemName] then
					soleBootSlot = i
				else
					local cost = GetItemCost( itemName )
					if cost < minPrice then
						minPrice = cost
						minSlot = i
					end
				end
			end
		end

		if minSlot ~= -1 then
			return minSlot
		end
		return soleBootSlot

	end

	function Item.GetBodyInvLessValItemSlot( bot )
		local minPrice = 10000
		local minSlot = - 1
		for i = 0, 8
		do
			local item = bot:GetItemInSlot( i )
			
			if item == nil
			then
				return i, -1
			end
			
			if item ~= nil
				and not Item.IsCanNotSwitchItem( item:GetName() )
			then
				local cost = GetItemCost( item:GetName() )
				if cost < minPrice then
					minPrice = cost
					minSlot = i
				end
			end
		end

		return minSlot, minPrice

	end


	function Item.GetItemCharges( bot, itemName )

		local charges = 0
		for i = 0, 16
		do
			local item = bot:GetItemInSlot( i )
			if item ~= nil then
				local nm = item:GetName()
				if nm == itemName then
					charges = charges + (item:GetCurrentCharges() or 0)
				elseif nm == 'item_ward_dispenser' then
					if itemName == 'item_ward_observer' then
						charges = charges + (item:GetCurrentCharges() or 0)
					elseif itemName == 'item_ward_sentry' then
						charges = charges + ((item.GetSecondaryCharges and item:GetSecondaryCharges()) or 0)
					end
				end
			end
		end

		return charges

	end


	function Item.GetNeutralItemCount( bot )

		local amount = 0
		local nSlotList = { 6, 7, 8, 16 }
		for _, i in pairs( nSlotList )
		do
			local item = bot:GetItemInSlot( i )
			if item ~= nil
			then
				local itemName = item:GetName()
				if Item.IsNeutralItem( itemName )
					and not Item.IsConsumableItem( itemName )
				then
					amount = amount + 1
				end
			end
		end

		return amount

	end


	function Item.GetEmptyInventoryAmount( bot )

		local amount = 0
		for i = 0, 8
		do
			local item = bot:GetItemInSlot( i )
			if item == nil
			then
				amount = amount + 1
			end
		end

		return amount

	end

	function Item.GetEmptyNonBackpackInventoryAmount( bot )

		local amount = 0
		for i = 0, 5
		do
			local item = bot:GetItemInSlot( i )
			if item == nil
			then
				amount = amount + 1
			end
		end

		return amount

	end


	function Item.GetEmptyNeutralBackpackAmount( bot )

		local amount = ( bot:GetItemInSlot( 16 ) == nil and 1 or 0 )

		for i = 6, 8
		do
			local item = bot:GetItemInSlot( i )
			if item == nil
			then
				amount = amount + 1
			end
		end

		return amount

	end

	function Item.GetEmptyBackpackSlot( bot )
		for i = 6, 8
		do
			if bot:GetItemInSlot( i ) == nil
			then
				return i
			end
		end
		return -1
	end

	function Item.GetItemCount( unit, itemName )

		local count = 0
		for i = 0, 16
		do
			local item = unit:GetItemInSlot( i )
			if item ~= nil and item:GetName() == itemName
			then
				count = count + 1
			end
		end

		return count

	end


	function Item.GetItemCountInSolt( unit, itemName, nSlotMin, nSlotMax )

		local count = 0
		for i = nSlotMin, nSlotMax
		do
			local item = unit:GetItemInSlot( i )
			if item ~= nil and item:GetName() == itemName
			then
				count = count + 1
			end
		end

		return count

	end


	function Item.HasBasicItem( bot )

		local basicItemSlot = - 1

		for i = 1, #Item['sBasicItems']
		do
			basicItemSlot = bot:FindItemSlot( Item['sBasicItems'][i] )
			if basicItemSlot >= 0 and basicItemSlot <= 5
			then
				return true
			end
		end

		return false
	end


	function Item.HasBuyBoots( bot )

		local bootsSlot = - 1

		for i = 1, #Item['tEarlyBoots']
		do
			bootsSlot = bot:FindItemSlot( Item['tEarlyBoots'][i] )
			if bootsSlot >= 0
			then
				return true
			end
		end


		return false

	end


	function Item.HasBootsInMainSolt( bot )

		local bootsSlot = - 1

		for i = 1, #Item['tEarlyBoots']
		do
			bootsSlot = bot:FindItemSlot( Item['tEarlyBoots'][i] )
			if bootsSlot >= 0 and bootsSlot <= 8
			then
				return true
			end
		end

		return false

	end

	function Item.GetItemTotalWorthInSlots(unit)
		local totalValue = 0
		for i = 0, 16
		do
			local item = unit:GetItemInSlot( i )
			if item ~= nil
			then
				totalValue = totalValue + GetItemCost(item:GetName())
			end
		end
		return totalValue
	end

	function Item.GetTheItemSolt( bot, nSlotMin, nSlotMax, bMaxCost )

		if bMaxCost
		then
			local nMaxCost = - 9999
			local idx = - 1
			for i = nSlotMin, nSlotMax
			do
				if bot:GetItemInSlot( i ) ~= nil
				then
					local sItem = bot:GetItemInSlot( i ):GetName()
					if GetItemCost( sItem ) > nMaxCost
					then
						nMaxCost = GetItemCost( sItem )
						idx = i
					end
				end
			end

			return idx
		end

		local nMinCost = 99999
		local idx = - 1
		for i = nSlotMin, nSlotMax
		do
			if bot:GetItemInSlot( i ) ~= nil
			then
				local sItem = bot:GetItemInSlot( i ):GetName()
				if GetItemCost( sItem ) < nMinCost
				then
					nMinCost = GetItemCost( sItem )
					idx = i
				end
			end
		end

		return idx

	end

	function Item.GetOutfitType( bot )
		local sOutfitTypeList = {
			[1] = 'outfit_mid',
			[2] = 'outfit_tank',
			[3] = 'outfit_carry',
			[4] = 'outfit_mage',
			[5] = 'outfit_priest',
		}
		local nTeamPlayerIDs = GetTeamPlayers( GetTeam() )
		for i = 1, #GetTeamPlayers( GetTeam() )
		do
			local memberID = nTeamPlayerIDs[i]
			if bot:GetPlayerID() == memberID
			then
				return sOutfitTypeList[i]
			end
		end
		return 'outfit_carry'
	end

	-- returns pos_1, pos_2, pos_3, depends on the roles...
	function Item.GetRoleItemsBuyList( bot )
		-- local nTeamPlayerIDs = GetTeamPlayers( GetTeam() )
		-- for i = 1, #GetTeamPlayers( GetTeam() )
		-- do
		-- 	local memberID = nTeamPlayerIDs[i]
		-- 	if bot:GetPlayerID() == memberID
		-- 	then
		-- 		local team = GetTeam() == TEAM_RADIANT and 'TEAM_RADIANT' or 'TEAM_DIRE'
		-- 		return 'pos_'..tostring(Role.RoleAssignment[team][i])
		-- 	end
		-- end
		return 'pos_'..tostring(Role.GetPosition(bot))
	end

	function Item.HasTargetItemCompositByItems(bot, items)
		local purchased = {}
		for i = 0, 8
		do
			local item = bot:GetItemInSlot( i )
			if item ~= nil
			then
				local basicItems = Item.GetBasicItems( {item:GetName()} )
				local intersection, built = Item.GetIntersection(items, basicItems)
				if built then
					purchased = Item.MergeLists(purchased, intersection)
				end
			end
		end
		return purchased
	end

	function Item.GetReducedPurchaseList(bot, items)
		local purchasedList = Item.HasTargetItemCompositByItems(bot, items)
		return Item.RemoveIntersectedItems(items, purchasedList)
	end

	-- returns: interection of t1 and t2, and whether t2 is in t1
	function Item.GetIntersection(list1, list2)
	    -- Create a lookup table for quick membership testing in list1
	    local set1 = {}
	    for _, value in ipairs(list1) do
	        set1[value] = true
	    end

	    local intersection = {}
	    local containsAll = true

	    -- Check each element in list2: add to intersection if in list1,
	    -- and determine if list1 contains every element from list2.
	    for _, value in ipairs(list2) do
	        if set1[value] then
	            table.insert(intersection, value)
	        else
	            containsAll = false
	        end
	    end

	    return intersection, containsAll
	end

	function Item.MergeLists(list1, list2)
	    local merged = {}
	    -- Append elements from the first list
	    for _, value in ipairs(list1) do
	        table.insert(merged, value)
	    end
	    -- Append elements from the second list
	    for _, value in ipairs(list2) do
	        table.insert(merged, value)
	    end
	    return merged
	end

	-- remove l2 from l1
	function Item.RemoveIntersectedItems(list1, list2)
	    -- Build a lookup table for elements in list2
	    local set2 = {}
	    for _, value in ipairs(list2) do
	        set2[value] = true
	    end

	    local result = {}
	    -- Add elements from list1 only if they are not in list2
	    for _, value in ipairs(list1) do
	        if not set2[value] then
	            table.insert(result, value)
	        end
	    end

	    return result
	end


	function Item.GetItemWardSolt()

		local bot = GetBot()

		local sWardTypeList = {
			'item_ward_observer',
			'item_ward_sentry',
			'item_ward_dispenser',
		}


		for _, sType in pairs( sWardTypeList )
		do
			local nWardSolt = bot:FindItemSlot( sType )
			if nWardSolt ~= - 1
			then
				return nWardSolt
			end
		end

		return - 1

	end

end

return ItemQueries
