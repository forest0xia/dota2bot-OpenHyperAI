local X = {}
local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then return end
if not bot.frameProcessTime then bot.frameProcessTime = 0.1 end

local team = GetTeam()
local bDebugMode = ( 10 == 10 )

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )
local BotBuild = dofile( GetScriptDirectory().."/BotLib/"..string.gsub( botName, "npc_dota_", "" ) )
local Customize = require(GetScriptDirectory()..'/Customize/general')
Customize.ThinkLess = Customize.Enable and Customize.ThinkLess or 1
if GAMEMODE_TURBO == nil then GAMEMODE_TURBO = 23 end
if GAMEMODE_ARDM == nil then GAMEMODE_ARDM = 20 end

if BotBuild == nil then return end

bot.SShopUser = false

local state = {
	-- Core bot & build state
	bot = bot,
	botName = botName,
	team = team,
	bDebugMode = bDebugMode,
	BotBuild = BotBuild,
	bDeafaultAbilityHero = BotBuild['bDeafaultAbility'],
	bDeafaultItemHero = BotBuild['bDeafaultItem'],
	sAbilityLevelUpList = BotBuild['sSkillList'],
	RadiantFountain = Vector(-6619, -6336, 384),
	DireFountain = Vector(6710, 6160, 384),
	bNeedARDMReload = false,
	nLastKnownPosition = nil,  -- tracks bot's position for !pos swap detection

	-- Respawn & chat state
	fDeathTime = 0,
	nJiDiCount = RandomInt( 14, 20 ),
	nTalkDelay = RandomInt( 19, 56 )/10,
	nDeathReplyTime = -999,
	nLastGold = 9999,
	nLastKillCount = 999,
	nLastDeathCount = 0,
	nContinueKillCount = 0,
	nReplyHumanCount = 0,
	nMaxReplyCount = RandomInt( 5, 9 ),
	bInstallChatCallbackDone = false,
	nReplyHumanTime = nil,
	sHumanString = nil,
	bAllChat = false,

	-- Courier state
	nCourierLastActionTime = -90,
	nCourierState = -1,
	nCourierReturnTime = -90,
	nCourierDeliverTime = -90,

	-- Item tick & stash state
	fLastStashItemTimeList = {},
	aetherRange = 0,
	lastAmuletTime = 0,
	thereBeMonkey = false,
	lastSwitchPtTime = -90,
	hNearbyEnemyHeroList = {},
	hNearbyEnemyTowerList = {},
	botTarget = nil,
	nMode = -1,
	lastDeleteTime = -90,

	-- Item-specific timers & caches
	nLastActiveArmletTime = -90,
	lastQuellingBladeUseTime = 0,
	nLastCheckSentryTime = 0,
	lastKACount = -1,
	roshDeathTime = 0,
	EnemyPIDs = nil,
	royalJellyTime = nil,
	currState = 'health',
}

X.ConsiderItemDesire = {}

local BuildLevelUp = require( GetScriptDirectory()..'/FunLib/item_usage/build_levelup' )
local ChatBuybackGlyph = require( GetScriptDirectory()..'/FunLib/item_usage/chat_buyback_glyph' )
local CourierUsage = require( GetScriptDirectory()..'/FunLib/item_usage/courier_usage' )
local ItemCore = require( GetScriptDirectory()..'/FunLib/item_usage/item_core' )
local TpScroll = require( GetScriptDirectory()..'/FunLib/item_usage/tp_scroll' )
local ConsumablesLotus = require( GetScriptDirectory()..'/FunLib/item_usage/consumables_lotus' )
local DefensiveItems = require( GetScriptDirectory()..'/FunLib/item_usage/defensive_items' )
local OffensiveItems = require( GetScriptDirectory()..'/FunLib/item_usage/offensive_items' )
local MobilityUtilityItems = require( GetScriptDirectory()..'/FunLib/item_usage/mobility_utility_items' )
local NeutralItems = require( GetScriptDirectory()..'/FunLib/item_usage/neutral_items' )

local buildHooks = BuildLevelUp.Register( X, state )
local chatHooks = ChatBuybackGlyph.Register( X, state )
local courierHooks = CourierUsage.Register( X, state )
local itemCoreHooks = ItemCore.Register( X, state )

TpScroll.Register( X, state )
ConsumablesLotus.Register( X, state )
DefensiveItems.Register( X, state )
OffensiveItems.Register( X, state )
MobilityUtilityItems.Register( X, state )
NeutralItems.Register( X, state )

local RefreshBotHandle = buildHooks.RefreshBotHandle
local AbilityLevelUpComplement = buildHooks.AbilityLevelUpComplement
local BuybackUsageComplement = chatHooks.BuybackUsageComplement
local UseGlyph = chatHooks.UseGlyph
local CourierUsageComplement = courierHooks.CourierUsageComplement
local ItemUsageComplement = itemCoreHooks.ItemUsageComplement

function ItemUsageThink()
	if RefreshBotHandle() then return end
	local curBot = state.bot
	local curBotName = state.botName
	if curBot:IsInvulnerable() or not curBot:IsHero() or not curBot:IsAlive() or not string.find(curBotName, "hero") or curBot:IsIllusion() then return end
	if curBot.lastItemFrameProcessTime == nil then curBot.lastItemFrameProcessTime = DotaTime() end
	local isTeleportChanneling = curBot:HasModifier("modifier_teleporting") or curBot:IsChanneling()
	if not isTeleportChanneling and DotaTime() > 30 and (DotaTime() - curBot.lastItemFrameProcessTime < (curBot.frameProcessTime * (1 + Customize.ThinkLess))) then return end
	curBot.lastItemFrameProcessTime = DotaTime()
	if not J.IsNoItemIllution(curBot) then ItemUsageComplement() end
end

function AbilityUsageThink()
	if RefreshBotHandle() then return end
	local curBot = state.bot
	local curBotName = state.botName
	-- Note: C++ CDOTA_Team::Think skips CDOTA_Bot::Think() whenever MODIFIER_STATE_COMMAND_RESTRICTED
	-- is active (see docs/DOTA2_BOT_API_INTERNALS.md §6), so AbilityUsageThink() never runs while
	-- Lifestealer is infested; hero_life_stealer.lua restricts Infest to Scepter enemy-hero auto-exit.
	if curBot:IsInvulnerable() or not curBot:IsHero() or not curBot:IsAlive() or not string.find(curBotName, "hero") or curBot:IsIllusion() then return end
	if curBot.lastAbilityFrameProcessTime == nil then curBot.lastAbilityFrameProcessTime = DotaTime() end
	if DotaTime() > 30 and (DotaTime() - curBot.lastAbilityFrameProcessTime < (curBot.frameProcessTime * (1 + Customize.ThinkLess))) and curBot.isBear == nil then return end
	curBot.lastAbilityFrameProcessTime = DotaTime()
	if Strategy ~= nil and Strategy.UpdateHazards ~= nil then Strategy.UpdateHazards() end
	if Strategy ~= nil and Strategy.GetLineHazardSidestepLocation ~= nil
	and not curBot:IsChanneling() and not curBot:HasModifier("modifier_teleporting")
	and not J.CanNotUseActionExceptQueue(curBot) then
		local hazSide = Strategy.GetLineHazardSidestepLocation(curBot)
		if hazSide ~= nil then
			curBot:Action_MoveToLocation(hazSide)
			return
		end
	end
	if state.BotBuild ~= nil and not J.IsNoAbilityIllution(curBot) then state.BotBuild.SkillsComplement() end
end

function BuybackUsageThink()
	if RefreshBotHandle() then return end
	local curBot = state.bot
	if curBot.lastBuybackFrameProcessTime == nil then curBot.lastBuybackFrameProcessTime = DotaTime() end
	if DotaTime() > 30 and (DotaTime() - curBot.lastBuybackFrameProcessTime < 2) then return end
	curBot.lastBuybackFrameProcessTime = DotaTime()
	if not curBot:IsIllusion() then BuybackUsageComplement() end
	if not curBot:IsIllusion() then UseGlyph() end
end

function CourierUsageThink()
	if RefreshBotHandle() then return end
	local curBot = state.bot
	if curBot.lastCourierFrameProcessTime == nil then curBot.lastCourierFrameProcessTime = DotaTime() end
	if DotaTime() > 30 and (DotaTime() - curBot.lastCourierFrameProcessTime < 0.5) then return end
	curBot.lastCourierFrameProcessTime = DotaTime()
	if not curBot:IsIllusion() then CourierUsageComplement() end
end

function AbilityLevelUpThink()
	if RefreshBotHandle() then return end
	local curBot = state.bot
	if curBot.lastLevelUpFrameProcessTime == nil then curBot.lastLevelUpFrameProcessTime = DotaTime() end
	if DotaTime() > 30 and (DotaTime() - curBot.lastLevelUpFrameProcessTime < 1) then return end
	curBot.lastLevelUpFrameProcessTime = DotaTime()
	if not curBot:IsIllusion() then AbilityLevelUpComplement() end
end

function X.SetAbilityItemList(heroAbility, items, abilityLvlup)
	state.bDeafaultAbilityHero = heroAbility
	state.bDeafaultItemHero = items
	state.sAbilityLevelUpList = abilityLvlup
end

X.AbilityLevelUpThink = AbilityLevelUpThink
X.BuybackUsageThink = BuybackUsageThink
X.AbilityUsageThink = AbilityUsageThink
X.ItemUsageThink = ItemUsageThink

return X
