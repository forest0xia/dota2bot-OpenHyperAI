require( GetScriptDirectory()..'/FunLib/aba_global_overrides' )

local ItemLists = require( GetScriptDirectory()..'/FunLib/item/item_lists' )
local ItemRecipes = require( GetScriptDirectory()..'/FunLib/item/item_recipes' )
local ItemQueries = require( GetScriptDirectory()..'/FunLib/item/item_queries' )

local Item = {}

Item['sBasicItems'] = ItemLists.sBasicItems
Item['sSeniorItems'] = ItemLists.sSeniorItems
Item['sTopItems'] = ItemLists.sTopItems
Item['tEarlyItem'] = ItemLists.tEarlyItem
Item['tEarlyConsumableItem'] = ItemLists.tEarlyConsumableItem
Item['tEarlyBoots'] = ItemLists.tEarlyBoots
Item['sCanNotSwitchItems'] = ItemLists.sCanNotSwitchItems
Item['sSellList'] = ItemLists.sSellList

ItemRecipes.attach( Item )
ItemQueries.attach( Item, ItemLists, ItemRecipes )

--item_aghanims_shard
--item_ultimate_scepter_roshan

return Item
-- dota2jmz@163.com QQ:2462331592..
