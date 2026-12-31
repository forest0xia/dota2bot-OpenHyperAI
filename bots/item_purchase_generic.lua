local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

if GAMEMODE_ARDM == nil then GAMEMODE_ARDM = 20 end
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local SellManager = require( GetScriptDirectory()..'/FunLib/purchase/sell_manager' )
local RecipeSolver = require( GetScriptDirectory()..'/FunLib/purchase/recipe_solver' )
local BuyListInit = require( GetScriptDirectory()..'/FunLib/purchase/buy_list_init' )
local ConsumablesAndSpecial = require( GetScriptDirectory()..'/FunLib/purchase/consumables_and_special' )
local ShopExecution = require( GetScriptDirectory()..'/FunLib/purchase/shop_execution' )
local InventoryRebalancer = require( GetScriptDirectory()..'/FunLib/purchase/inventory_rebalancer' )

local X = {}

if bot:IsInvulnerable()
	or not bot:IsHero()
	or bot:IsIllusion()
then
	return
end

local state = {
	botName = botName,
	BotBuild = nil,
	sPurchaseList = nil,
	sItemSellList = nil,
	check_time = -90,
	itemCost = 0,
	courier = nil,
	t3AlreadyDamaged = false,
	t3Check = -90,
	lastBootsCheck = -90,
	buyBootsStatus = false,
	buyRD = false,
	buyWardTime = -999,
	buyBookTime = 0,
	initSmoke = false,
	currentTime = nil,
	botLevel = nil,
	botGold = nil,
	botWorth = nil,
	botMode = nil,
	botHP = nil,
	botCourierValue = nil,
	botStashValue = nil,
	botDistanceFromFountain = nil,
}

if not BuyListInit.InitBotBuild(bot, state) then return end

bot.sell_time = -90
bot.countInvCheck = 0
bot.lastItemToBuy = nil
bot.bPurchaseFromSecret = false
bot.hasBuyShard = true
bot.lastInvCheck = -90
bot.fullInvCheck = -90
bot.switchTime = 0
bot.hasBuyClarity = false

local deps = {
	solver = RecipeSolver,
	sellManager = SellManager,
}

function ItemPurchaseThink()
	state.currentTime = DotaTime()

	local shouldReturn, updatedBot = BuyListInit.HandleARDMSwap(bot, state, deps)
	if shouldReturn then return end
	bot = updatedBot

	BuyListInit.HandlePosSwapRebuild(bot, state, deps)

	if bot.lastItemPurchaseFrameProcessTime == nil then bot.lastItemPurchaseFrameProcessTime = state.currentTime end
	-- Wake up immediately on Tick 1 when our courier just arrived at Secret Shop so it never sits idle!
	local courierAtSecretReady = (bot.SecretShop == true and bot.theCourier ~= nil and not bot.theCourier:IsNull() and bot.theCourier:DistanceFromSecretShop() == 0)
	if not courierAtSecretReady and state.currentTime > 30 and (state.currentTime - bot.lastItemPurchaseFrameProcessTime < 1) then return end
	bot.lastItemPurchaseFrameProcessTime = state.currentTime

	if ( GetGameState() ~= GAME_STATE_PRE_GAME and GetGameState() ~= GAME_STATE_GAME_IN_PROGRESS )
	then return end

	if bot:IsIllusion()
	or bot:HasModifier( 'modifier_arc_warden_tempest_double' )
	or (state.currentTime > 0 and J.IsMeepoClone(bot))
	or bot:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')
	then
		bot.purchaseListInReverseOrder = {}
		return
	end

	state.botLevel = bot:GetLevel()
	state.botGold = bot:GetGold()
	state.botWorth = bot:GetNetWorth()
	state.botMode = bot:GetActiveMode()
	state.botHP = J.GetHP(bot)
	state.botCourierValue = bot:GetCourierValue()
	state.botStashValue = bot:GetStashValue()
	state.botDistanceFromFountain = bot:DistanceFromFountain()

	BuyListInit.ApplyCounterItemAdaptation(bot, state, deps)

	if ConsumablesAndSpecial.HandleDroppedItemRecovery(bot, state, deps) then return end

	ConsumablesAndSpecial.HandleConsumablesAndPolling(bot, state, deps)

	SellManager.ManageInventoryAndSelling(bot, state)

	ConsumablesAndSpecial.HandleAlchemistScepterGifting(bot, state)

	InventoryRebalancer.RebalanceInventory(bot, state)

	ShopExecution.ProcessPurchaseQueue(bot, state, RecipeSolver, SellManager)
end

function SetPairedItems(itemList)
	SellManager.SetPairedItems(bot, itemList)
end

function IsThereHealingInStash(unit)
	return ConsumablesAndSpecial.IsThereHealingInStash(unit)
end

X.ItemPurchaseThink = ItemPurchaseThink

return X
