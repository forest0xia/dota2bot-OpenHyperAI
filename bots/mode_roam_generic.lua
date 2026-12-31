local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy')
local StackPull = require( GetScriptDirectory()..'/FunLib/aba_stack_pull')
local Customize = require( GetScriptDirectory()..'/Customize/general' )

local HeroRoamThink = require( GetScriptDirectory()..'/FunLib/roam/hero_roam_think')
local HeroRoamDesire = require( GetScriptDirectory()..'/FunLib/roam/hero_roam_desire')
local GeneralRoam = require( GetScriptDirectory()..'/FunLib/roam/general_roam')
local GankSquad = require( GetScriptDirectory()..'/FunLib/roam/gank_squad')

local bot = GetBot()
local botName = bot:GetUnitName()

if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local MoveOutsideFountainDistance = 1500
local BearAttackLimitDistance = 1100
local TetherBreakDistance = 1000
local gankDecisionHoldTime = 30 -- 30s commitment to a gank decision (was 90s — too long, bots wasted laning time)
local enableGateUsage = false -- requires twin_gate_portal_warp pre-granted by Server VScript (FretBots/Buff)
local gankTimeAfterArrival = 15 -- 15s stay at gank location (was 33s — too long doing nothing)
local gankGapTime = 3 * 60 -- 3 min between ganks (was 6 min — too restrictive)
local nChainFrostBounceDistance = 600 + 150
local laneAndT1s = {
	{LANE_TOP, TOWER_TOP_1},
	{LANE_MID, TOWER_MID_1},
	{LANE_BOT, TOWER_BOT_1}
}

local state = {
	botName = botName,
	cAbility = nil,
	TinkerShouldWaitInBaseToHeal = false,
	ShouldWaitInBaseToHeal = false,
	TPScroll = nil,
	ShouldMoveCloseTowerForEdict = false,
	EdictTowerTarget = nil,
	ShouldMoveOutsideFountain = false,
	ShouldMoveOutsideFountainCheckTime = 0,
	laneToGank = nil,
	lastGankDecisionTime = 0,
	targetGate = nil,
	gateWarp = nil,
	arriveGankLocTime = 0,
	lastStaticLinkDebuffStack = 0,
	AnyUnitAffectedByChainFrost = false,
	HasPossibleWallOfReplicaAround = false,
	ShouldBotsSpreadOut = false,
	cachedTombstoneZombieSlowState = 0,
	nInRangeEnemy = nil,
	nInRangeAlly = nil,
	allyTowers = nil,
	enemyTowers = nil,
	trySeduce = nil,
	shouldTempRetreat = nil,
	botTarget = nil,
	shouldGoBackToFountain = nil,
	nInCloseRangeEnemy = nil,
	nInCloseRangeAlly = nil,
	tangoDesire = nil,
	tangoTarget = nil,
	tangoSlot = nil,
	activeGankOrder = nil,
	activeStackPull = false,
	trample_step = 12,
	trample = {},
	fSeduceHoldUntil = -90,
	fSpreadHoldUntil = -90,
	-- Static config constants exposed via state for submodules
	MoveOutsideFountainDistance = MoveOutsideFountainDistance,
	BearAttackLimitDistance = BearAttackLimitDistance,
	TetherBreakDistance = TetherBreakDistance,
	gankDecisionHoldTime = gankDecisionHoldTime,
	enableGateUsage = enableGateUsage,
	gankTimeAfterArrival = gankTimeAfterArrival,
	gankGapTime = gankGapTime,
	nChainFrostBounceDistance = nChainFrostBounceDistance,
	laneAndT1s = laneAndT1s,
}

function GetDesire()
	-- local cacheKey = 'GetRoamDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.5 * (1 + Customize.ThinkLess))
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	local res = GetDesireHelper()
	-- J.Utils.SetCachedVars(cacheKey, res)
	return res
end

function GetDesireHelper()
	botName = bot:GetUnitName()
	state.botName = botName
	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return BOT_MODE_DESIRE_NONE end

	state.trySeduce = false
	state.shouldTempRetreat = false
	state.activeGankOrder = nil
	state.activeStackPull = false
	state.TPScroll = J.GetItem2(bot, 'item_tpscroll')
	state.botTarget = J.GetProperTarget(bot)
	state.nInRangeEnemy = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)
	state.nInRangeAlly = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	state.nInCloseRangeEnemy = bot:GetNearbyHeroes(1000, true, BOT_MODE_NONE)
	state.nInCloseRangeAlly = bot:GetNearbyHeroes(1000, false, BOT_MODE_NONE)
	state.allyTowers = bot:GetNearbyTowers(1600, false)
	state.enemyTowers = bot:GetNearbyTowers(1600, true)

	-- if GeneralRoam.ConsiderWaitInBaseToHeal(bot, state)
	-- and GetUnitToLocationDistance(bot, J.GetTeamFountain()) > 5500
	-- then
	-- 	return BOT_ACTION_DESIRE_ABSOLUTE
	-- end

	-- Yield completely during 1st Tormentor hard lock (no roaming, tango micro, or ganks!)
	local torLock = Strategy.GetTormentorLockLevel()
	if torLock == "hard" then
		return BOT_MODE_DESIRE_NONE
	end

	state.tangoDesire, state.tangoTarget = GeneralRoam.ConsiderUseTango(bot, state)
	if state.tangoDesire > 0 then
		return BOT_MODE_DESIRE_ABSOLUTE
	end

	state.TinkerShouldWaitInBaseToHeal = HeroRoamDesire.TinkerWaitInBaseAndHeal(bot, state)
	if state.TinkerShouldWaitInBaseToHeal
	then
		return BOT_ACTION_DESIRE_ABSOLUTE
	end

	if bot:HasModifier('modifier_fountain_aura_buff') and DotaTime() > 0 and DotaTime() - state.ShouldMoveOutsideFountainCheckTime < 2 then
		return Clamp(bot:GetActiveModeDesire() + 0.2, 0, 1.1)
	else
		state.ShouldMoveOutsideFountain = false
	end

	if GeneralRoam.ConsiderHeroMoveOutsideFountain(bot, state) then
		state.ShouldMoveOutsideFountain = true
		state.ShouldMoveOutsideFountainCheckTime = DotaTime()
		return Clamp(bot:GetActiveModeDesire() + 0.2, 0, 1.1)
	end

	-- Yield non-fountain roaming during soft Tormentor or committed Roshan
	if torLock ~= "none" or Strategy.IsRoshanCommitted() then
		return BOT_MODE_DESIRE_NONE
	end

	-- unit special abilities
	local specialRoaming = HeroRoamDesire.ConsiderHeroSpecificRoaming[botName]
	if specialRoaming then
		-- return specialRoaming
		local specialDesire = specialRoaming(bot, state)
		if specialDesire and specialDesire > 0 then
			if specialDesire <= 1 then
				return Clamp(specialDesire, 0, 0.99)
			else
				return specialDesire
			end
		end
	end

	-- general items or conditions.
	local generalRoaming = GeneralRoam.ConsiderGeneralRoamingInConditions(bot, state)
	if generalRoaming and generalRoaming > 0 then
		if generalRoaming <= 1 then
			return Clamp(generalRoaming, 0, 0.99)
		else
			return generalRoaming
		end
	end

	-- Support passing-by allied jungle stacking (:50+) & safelane Small Camp pulling
	local spDesire, spReason = StackPull.GetDesire(bot)
	if spDesire > 0 then
		state.activeStackPull = true
		bot._roamReason = spReason
		return spDesire
	end

	-- Only yield roam/gank orders to REAL active defense (>=0.72 or assigned defender) or real retreat (>=0.70 / <45% HP).
	-- NEVER deadlock on idle DTOP(0.11) / RET(0.10) fallback desires while farm_desire yields to IsInGankSquad!
	local bRealDefend = Strategy.IsAssignedDefender(bot) or (J.IsDefending(bot) and bot:GetActiveModeDesire() >= 0.72)
	local bRealRetreat = J.IsRetreating(bot) and (bot:GetActiveModeDesire() >= 0.70 or J.GetHP(bot) < 0.45)

	-- Laning-phase sidelane CC support rotation to help losing Mid / punish overextended enemy Mid
	if J.IsInLaningPhase()
	and not bRealDefend
	and not bRealRetreat then
		local midHelpOrder = Strategy.GetLaningMidHelpOrder and Strategy.GetLaningMidHelpOrder(bot) or nil
		if midHelpOrder ~= nil and midHelpOrder.active then
			state.activeGankOrder = midHelpOrder
			bot._roamReason = "laning_mid_help"
			return midHelpOrder.desire
		end
	end

	-- Coordinated gank & opposite-lane space-push / enemy-jungle invasion squad
	if not J.IsInLaningPhase()
	and not bRealDefend
	and not bRealRetreat
	and not Strategy.ShouldJoinPushCampaign(bot) then
		local gankOrder = Strategy.GetBotGankOrder(bot)
		if gankOrder ~= nil and gankOrder.active then
			state.activeGankOrder = gankOrder
			bot._roamReason = gankOrder.kind or "gank_squad"
			-- Once visible enemies enter live combat range (<=1200u, not waiting/smoked), yield ROAM below
			-- BOT_MODE_ATTACK (0.95) & RETREAT (0.80+) so active-mode *1.10 hysteresis NEVER traps a 4v3 brawl in ROAM!
			if not gankOrder.shouldWaitForSquad and not gankOrder.isSmoked
			and #(state.nInRangeEnemy or {}) >= 1 then
				return math.min(gankOrder.desire, 0.72)
			end
			return gankOrder.desire
		end
	end

	-- if J.IsValidHero(state.botTarget)
	-- and (J.GetModifierTime(state.botTarget, 'modifier_dazzle_shallow_grave') > 0.5
	-- 	or J.GetModifierTime(state.botTarget, 'modifier_oracle_false_promise_timer') > 0.5
	-- 	or state.botTarget:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
	-- 	or state.botTarget:HasModifier('modifier_item_helm_of_the_undying_active'))
	-- and J.GetHP(state.botTarget) < 0.2 and botName ~= "npc_dota_hero_axe"
	-- then
	-- 	local nAttackTarget = J.GetAttackableWeakestUnit( bot, bot:GetAttackRange() + 400, true, true )
	-- 	bot:SetTarget( nAttackTarget )
	-- end

	return BOT_MODE_DESIRE_NONE
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	local sideLoc = Strategy.GetLineHazardSidestepLocation and Strategy.GetLineHazardSidestepLocation(bot) or nil
	if sideLoc ~= nil then
		bot:Action_MoveToLocation(sideLoc)
		return
	end

	state.nInRangeEnemy = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)

	-- Stack & lane-pull actions require frame-accurate :15/:45 and :52..:55 execution; NEVER throttle via ThinkLess!
	if (state.activeStackPull or StackPull.HasActiveTask(bot)) and StackPull.Think(bot) then
		return
	end

	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roam") then return end

	HeroRoamThink.ThinkIndividualRoaming(bot, state) -- unit special abilities
	GeneralRoam.ThinkGeneralRoaming(bot, state) -- general items or conditions.
	GankSquad.ThinkActualGankingInLanes(bot, state)
	GankSquad.ThinkStrategyGankSquad(bot, state)
end

function OnStart()
end

function OnEnd()
	state.laneToGank = nil
	state.targetGate = nil
	state.activeGankOrder = nil
	state.activeStackPull = false
	StackPull.OnEnd(bot)
	if state.shouldGoBackToFountain and GankSquad.IsInHealthyState(bot, state) then
		state.shouldGoBackToFountain = false
	end
end
