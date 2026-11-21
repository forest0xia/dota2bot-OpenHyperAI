-- ============================================================================
-- mode_side_shop_generic.lua (Reused mode slot for Tormentor)
-- Driven by FunLib/aba_strategy.lua Tormentor State Machine:
--   * 60s before spawn: announce + ping & gather all 5 allies to offlane Tormentor
--   * <50% HP: heal at fountain (to >=78%) before moving/TPing to Tormentor
--   * Dead allies TP to Tormentor upon respawning (via ability_item_usage_generic)
--   * Wait until >=3 allies gathered before right-click attacking Tormentor
--   * 1st Tormentor (spawn-60s until 1st kill): HARD LOCK (blocks ALL other modes)
--   * Subsequent Tormentors: ONLY when no econ lead (<4000 NW); SOFT LOCK
--     (allows Tower Defense, blocks Push / Farm / Ward / Rune / Roam)
-- ============================================================================

local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local Customize = require(GetScriptDirectory() .. '/Customize/general')

if bot.tormentor_state == nil then bot.tormentor_state = false end
if bot.tormentor_kill_time == nil then bot.tormentor_kill_time = 0 end

local activeDecision = nil
local fNextWaitJitter = 0

local function FindNearbyTormentor(pitLoc)
	local near = bot:GetNearbyNeutralCreeps(1100)
	for _, c in pairs(near or {}) do
		if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'miniboss') then
			return c
		end
	end
	return nil
end

local function IsClosestAliveBotTo(targetLoc)
	local myDist = GetUnitToLocationDistance(bot, targetLoc)
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and m:IsBot() then
			if GetUnitToLocationDistance(m, targetLoc) + 60 < myDist then
				return false
			end
		end
	end
	return true
end

function GetDesire()
	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then
		activeDecision = nil
		bot.tormentor_state = false
		return BOT_MODE_DESIRE_NONE
	end
	if J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		activeDecision = nil
		bot.tormentor_state = false
		return BOT_MODE_DESIRE_NONE
	end

	local dec = Strategy.EvaluateTormentorDecision(bot)
	activeDecision = dec
	bot.tormentor_state = dec.active == true
	bot._tormentorReason = (dec.phase or "none") .. "_" .. (dec.lockLevel or "none")

	if dec.active then
		return dec.desire
	end

	return BOT_MODE_DESIRE_NONE
end

function OnStart()
end

function OnEnd()
	activeDecision = nil
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "side_shop") then return end

	local dec = activeDecision
	if dec == nil or not dec.active or dec.tormentorLoc == nil then return end

	local pitLoc = dec.tormentorLoc
	local waitLoc = dec.waitingLoc or pitLoc

	-- 1. If <50% HP before reaching pit, heal up at fountain first (>=78% HP) before walking/TPing!
	if dec.needHeal then
		local fountain = J.GetTeamFountain()
		if fountain ~= nil then
			if GetUnitToLocationDistance(bot, fountain) > 450 then
				bot:Action_MoveToLocation(fountain)
			end
		end
		return
	end

	-- 2. Critical low HP (<18%) while fighting Tormentor: step back out of reflect aura so we don't suicide
	if dec.criticalLow then
		local safePt = J.VectorTowards(bot:GetLocation(), J.GetTeamFountain(), 750)
		bot:Action_MoveToLocation(safePt)
		return
	end

	-- 3. Contesting enemy heroes directly at the Tormentor pit -> fight if winnable!
	local nearEnemies = bot:GetNearbyHeroes(1000, true, BOT_MODE_NONE)
	if nearEnemies ~= nil and #nearEnemies > 0 then
		local fight = Strategy.EvaluateLocalFight(bot, 1300)
		if fight.ratio >= 0.80 then
			local targetEnemy = nil
			local bestDist = 99999
			for _, e in ipairs(nearEnemies) do
				if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e) then
					local d = GetUnitToUnitDistance(bot, e)
					if d < bestDist then
						bestDist = d
						targetEnemy = e
					end
				end
			end
			if targetEnemy ~= nil then
				bot:SetTarget(targetEnemy)
				bot:Action_AttackUnit(targetEnemy, true)
				return
			end
		end
	end

	-- 4. Pre-stage (before spawn) OR waiting for >=3 allies to gather at Tormentor
	if not dec.canAttack then
		-- If Tormentor should already be spawned and nobody has pit vision yet, closest bot peeks pit once
		if dec.phase == "gather" and dec.tormentorUnit == nil and IsClosestAliveBotTo(pitLoc) then
			if GetUnitToLocationDistance(bot, pitLoc) > 360 then
				bot:Action_MoveToLocation(pitLoc)
				return
			end
		end

		local distWait = GetUnitToLocationDistance(bot, waitLoc)
		if distWait > 350 then
			bot:Action_MoveToLocation(waitLoc)
		elseif DotaTime() >= fNextWaitJitter then
			bot:Action_MoveToLocation(waitLoc + RandomVector(180))
			fNextWaitJitter = DotaTime() + RandomFloat(0.6, 1.4)
		end
		return
	end

	-- 5. >=3 allies gathered and Tormentor is up -> right-click attack Tormentor!
	local tormentor = dec.tormentorUnit
	if not (J.IsValid(tormentor) and tormentor:IsAlive()) then
		tormentor = FindNearbyTormentor(pitLoc)
	end

	if tormentor ~= nil then
		local distToUnit = GetUnitToUnitDistance(bot, tormentor)
		if distToUnit > bot:GetAttackRange() + 60 then
			bot:Action_MoveToLocation(tormentor:GetLocation())
		else
			bot:SetTarget(tormentor)
			bot:Action_AttackUnit(tormentor, true)
		end
		return
	end

	-- Move into pit to obtain direct vision (triggers live target scan or kill/alt-pit confirmation)
	if GetUnitToLocationDistance(bot, pitLoc) > 260 then
		bot:Action_MoveToLocation(pitLoc)
	else
		bot:Action_MoveToLocation(pitLoc + RandomVector(90))
	end
end
