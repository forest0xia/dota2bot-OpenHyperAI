-- ============================================================================
-- aba_tormentor.lua
-- Tormentor capture module invoked from mode_outpost_generic.lua
-- (Dota 2 7.42 no longer invokes mode_side_shop_generic.lua / Slot 6, whereas
--  Slot 26 BOT_MODE_OUTPOST IS invoked every tick across all bots!)
--
-- Tormentor is an OPPORTUNISTIC, LOCAL objective now (patched 7.42 behavior fix):
--   * No 15:00 mandatory team gathering, no pre-spawn window, no hard lock.
--   * A bot joins only if it is already in the area (<= 2600u), a couple of allies
--     happen to be nearby too, the local numbers are not against us, and the live
--     squad can actually break the shield safely.
--   * Everyone else keeps laning/farming/pushing and may walk in later.
--   * Post-kill Alleviation aura (900u, 15s) is still used for free healing.
--   * hp < 18% at the pit steps out of Reflect/Radiance instead of suiciding.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local Customize = require(GetScriptDirectory() .. '/Customize/general')

local T = {}

-- Per-bot state keyed by PlayerID (safe across shared team Lua VM!)
local BotStates = {}

local function GetBotState(bot)
	local pid = bot:GetPlayerID()
	local bs = BotStates[pid]
	if bs == nil then
		bs = {
			activeDecision = nil,
			nextWaitJitter = 0,
		}
		BotStates[pid] = bs
	end
	return bs
end

local function FindNearbyTormentor(bot)
	local near = bot:GetNearbyNeutralCreeps(1100)
	for _, c in pairs(near or {}) do
		if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'miniboss') then
			return c
		end
	end
	return nil
end

function T.GetDesire(bot)
	if bot == nil or bot:IsNull() or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or bot:IsIllusion() then
		if bot ~= nil and not bot:IsNull() then
			bot.tormentor_state = false
		end
		return BOT_MODE_DESIRE_NONE, "invalid"
	end
	local bs = GetBotState(bot)
	if J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		bs.activeDecision = nil
		bot.tormentor_state = false
		return BOT_MODE_DESIRE_NONE, "clone"
	end

	local dec = Strategy.EvaluateTormentorDecision(bot)
	bs.activeDecision = dec
	bot.tormentor_state = dec.active == true
	local reason = (dec.phase or "none") .. "_" .. (dec.lockLevel or "none")
	bot._tormentorReason = reason

	if dec.active then
		return dec.desire, reason
	end

	return BOT_MODE_DESIRE_NONE, reason
end

function T.HasActiveTarget(bot)
	if bot == nil or bot:IsNull() then return false end
	local bs = GetBotState(bot)
	return bs.activeDecision ~= nil and bs.activeDecision.active == true
end

local function ClearEnemyHeroTarget(bot)
	if bot == nil or bot:IsNull() then return end
	bot._objFightAnchor = nil
	local curT = bot:GetTarget()
	if curT ~= nil and not curT:IsNull() and curT:IsHero() and curT:GetTeam() ~= bot:GetTeam() then
		bot:SetTarget(nil)
	end
end

function T.OnStart(bot)
end

function T.OnEnd(bot)
	if bot == nil or bot:IsNull() then return end
	local bs = GetBotState(bot)
	bs.activeDecision = nil
	bot.tormentor_state = false
	ClearEnemyHeroTarget(bot)
end

local FIGHT_LEASH_RADIUS = 1600 -- High-priority teamfight zone around objective; never chase past 1600u!

function T.Think(bot)
	if bot == nil or bot:IsNull() then return false end
	local bs = GetBotState(bot)
	local dec = bs.activeDecision
	if dec == nil or not dec.active or dec.tormentorLoc == nil then return false end

	if J.CanNotUseActionExceptQueue(bot) then return true end

	local pitLoc = dec.tormentorLoc
	local waitLoc = dec.waitingLoc or pitLoc

	-- 0. Post-kill Alleviation healing aura (900u radius, 15s): stay inside for the free heal.
	if dec.phase == "post_kill_heal" then
		ClearEnemyHeroTarget(bot)
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "tormentor") then return true end
		local distHeal = GetUnitToLocationDistance(bot, pitLoc)
		if distHeal > 580 then
			bot:Action_MoveToLocation(pitLoc)
		elseif DotaTime() >= bs.nextWaitJitter then
			bot:Action_MoveToLocation(pitLoc + RandomVector(220))
			bs.nextWaitJitter = DotaTime() + RandomFloat(0.9, 1.8)
		end
		return true
	end

	-- 1. Critical HP at the pit: step out of Reflect / The Shining aura instead of suiciding.
	if dec.criticalLow then
		ClearEnemyHeroTarget(bot)
		local safePt = J.VectorTowards(bot:GetLocation(), J.GetTeamFountain(), 750)
		bot:Action_MoveToLocation(safePt)
		return true
	end

	local distToPit = GetUnitToLocationDistance(bot, pitLoc)

	-- 2. Enemy heroes contesting the pit (strict 1600u leash from the pit): fight them first.
	if distToPit <= FIGHT_LEASH_RADIUS then
		local nearEnemies = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
		local bestEnemy = nil
		local bestScore = -1
		for _, e in ipairs(nearEnemies or {}) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e) then
				if GetUnitToLocationDistance(e, pitLoc) <= FIGHT_LEASH_RADIUS then
					local sc = (1.3 - J.GetHP(e)) * (J.IsCore(e) and 1.3 or 1.0)
					if sc > bestScore then
						bestScore = sc
						bestEnemy = e
					end
				end
			end
		end
		if bestEnemy ~= nil then
			-- The target + leash anchor makes J.IsGoingOnSomeone(bot) true so full fight spells fire.
			bot._objFightAnchor = pitLoc
			bot:SetTarget(bestEnemy)
			bot:Action_AttackUnit(bestEnemy, false)
			return true
		end
	end
	ClearEnemyHeroTarget(bot)

	-- 3. Hit the living Tormentor.
	local tormentor = dec.tormentorUnit
	if not (J.IsValid(tormentor) and tormentor:IsAlive()) then
		tormentor = FindNearbyTormentor(bot)
	end
	if tormentor ~= nil then
		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == tormentor then
			bot:SetTarget(tormentor)
			return true
		end
		if GetUnitToUnitDistance(bot, tormentor) > bot:GetAttackRange() + 60 then
			bot:Action_MoveToLocation(tormentor:GetLocation())
		else
			bot:SetTarget(tormentor)
			bot:Action_AttackUnit(tormentor, false)
		end
		return true
	end

	-- 4. Not in sight yet: walk to the pit.
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "tormentor") then return true end
	if distToPit > 260 then
		bot:Action_MoveToLocation(pitLoc)
	else
		bot:Action_MoveToLocation(waitLoc + RandomVector(90))
	end
	return true
end

return T
