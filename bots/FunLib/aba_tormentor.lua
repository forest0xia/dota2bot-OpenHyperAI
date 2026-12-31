-- ============================================================================
-- aba_tormentor.lua
-- Tormentor capture & team-gather module invoked from mode_outpost_generic.lua
-- (Dota 2 7.42 no longer invokes mode_side_shop_generic.lua / Slot 6, whereas
--  Slot 26 BOT_MODE_OUTPOST IS invoked every tick across all bots!)
--
-- Driven by FunLib/aba_strategy.lua Tormentor State Machine:
--   * 60s before spawn: announce + ping & gather all 5 allies to offlane Tormentor
--   * <50% HP: heal at fountain (to >=78%) before moving/TPing to Tormentor
--   * Dead allies TP to Tormentor upon respawning (via ability_item_usage_generic)
--   * Wait until >=3 allies gathered before right-click attacking Tormentor
--   * 1st Tormentor (spawn-60s until 1st kill): HARD LOCK (blocks ALL other modes)
--   * Subsequent Tormentors: ONLY when no econ lead (<4000 NW); SOFT LOCK
--     (allows Tower Defense, blocks Push / Farm / Ward / Rune / Roam)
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

local function IsClosestAliveBotTo(bot, targetLoc)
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
	local stagingLoc = dec.stagingLoc or dec.waitingLoc or pitLoc
	local waitLoc = dec.waitingLoc or pitLoc

	-- 0. Post-kill Alleviation healing aura (900u radius, 15s duration): stay inside to heal back up before leaving!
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

	-- 1. HP < 50% OR MP < 50% before pit: refill fully at fountain (>=88% HP & >=85% MP) before heading to tower!
	if dec.needHeal then
		ClearEnemyHeroTarget(bot)
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "tormentor") then return true end
		local fountain = J.GetTeamFountain()
		if fountain ~= nil and GetUnitToLocationDistance(bot, fountain) > 450 then
			bot:Action_MoveToLocation(fountain)
		end
		return true
	end

	-- 2. Critical low HP (<18%) while fighting Tormentor: step back out of reflect aura so we don't suicide
	if dec.criticalLow then
		ClearEnemyHeroTarget(bot)
		local safePt = J.VectorTowards(bot:GetLocation(), J.GetTeamFountain(), 750)
		bot:Action_MoveToLocation(safePt)
		return true
	end

	-- 2b. Phase 0 ("pre_shove"): push out current nearby lane wave BEFORE leaving/TPing to Tormentor!
	if dec.phase == "pre_shove" then
		ClearEnemyHeroTarget(bot)
		local enemyTw = (bot:GetNearbyTowers(1000, true) or {})[1]
		if J.IsValidBuilding(enemyTw) and enemyTw:GetAttackTarget() == bot and not Strategy.CanTankTowerDamage(bot, enemyTw) then
			bot:Action_MoveToLocation(J.VectorAway(bot:GetLocation(), enemyTw:GetLocation(), 950))
			return true
		end
		local creeps = bot:GetNearbyLaneCreeps(1350, true) or {}
		local bestC, bestHp = nil, 99999
		for _, c in ipairs(creeps) do
			if J.IsValid(c) and J.CanBeAttacked(c)
			and (not J.IsValidBuilding(enemyTw) or GetUnitToUnitDistance(c, enemyTw) >= 820
				or Strategy.HasSafeTowerCreepCushion(bot, enemyTw) or Strategy.CanTankTowerDamage(bot, enemyTw)) then
				local hp = c:GetHealth() or 9999
				if hp < bestHp then bestHp, bestC = hp, c end
			end
		end
		if bestC ~= nil then
			bot:SetTarget(bestC)
			bot:Action_AttackUnit(bestC, false)
			return true
		end
		if dec.shoveLoc ~= nil and GetUnitToLocationDistance(bot, dec.shoveLoc) > 350 then
			bot:Action_AttackMove(dec.shoveLoc)
			return true
		end
	end

	-- 3. Phase 1 ("gather"): rally full squad safely at our NEAREST ALLIED TOWER first!
	if dec.phase == "gather" then
		-- Defend ourselves / fight enemy heroes trying to jump our staging tower (within 1600u of stagingLoc)
		local nearEnemies = bot:GetNearbyHeroes(1400, true, BOT_MODE_NONE)
		local bestEnemy = nil
		local bestScore = -1
		for _, e in ipairs(nearEnemies or {}) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e) then
				if GetUnitToLocationDistance(e, stagingLoc) <= FIGHT_LEASH_RADIUS then
					local sc = (1.3 - J.GetHP(e)) * (J.IsCore(e) and 1.3 or 1.0)
					if sc > bestScore then
						bestScore = sc
						bestEnemy = e
					end
				end
			end
		end
		if bestEnemy ~= nil and GetUnitToLocationDistance(bot, stagingLoc) <= FIGHT_LEASH_RADIUS then
			bot._objFightAnchor = stagingLoc
			bot:SetTarget(bestEnemy)
			bot:Action_AttackUnit(bestEnemy, false)
			return true
		end
		ClearEnemyHeroTarget(bot)

		local distStage = GetUnitToLocationDistance(bot, stagingLoc)
		-- While gathered & waiting for missing teammates at staging tower, farm safe nearby wave / neutral camps!
		if #(nearEnemies or {}) == 0 and Strategy.TryFarmDuringStagingWait ~= nil
		and Strategy.TryFarmDuringStagingWait(bot, stagingLoc, 1450, 11.0, true) then
			return true
		end
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "tormentor") then return true end
		if distStage > 360 then
			bot:Action_MoveToLocation(stagingLoc)
		elseif DotaTime() >= bs.nextWaitJitter then
			bot:Action_MoveToLocation(stagingLoc + RandomVector(200))
			bs.nextWaitJitter = DotaTime() + RandomFloat(0.8, 1.6)
		end
		return true
	end

	-- 4. Phase 2 ("march" / "attack"):
	--    HIGH-PRIORITY TEAMFIGHT vs any enemy hero inside 1600u of Tormentor pit (drive them off first!),
	--    with STRICT 1600u leash from pitLoc so enemies can NEVER kite/lure us away (调虎离山)!
	local distToPit = GetUnitToLocationDistance(bot, pitLoc)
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
			-- Setting enemy hero target + leash anchor makes J.IsGoingOnSomeone(bot) == true so full teamfight spells fire!
			bot._objFightAnchor = pitLoc
			bot:SetTarget(bestEnemy)
			bot:Action_AttackUnit(bestEnemy, false)
			return true
		end
	end
	ClearEnemyHeroTarget(bot)

	-- 5. Marching in / waiting outside Radiance aura (1200u) if live pit squad cannot safely burst Tormentor!
	if dec.exitAura or not dec.canAttack then
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "tormentor") then return true end
		-- Closest healthy ally MUST peek within 650u of pitLoc once spawn passes even when exitAura is true,
		-- otherwise all 5 bots hold at 1160u outside 950u scan/vision range and never detect an already-killed empty pad!
		if dec.pastSpawn and dec.tormentorUnit == nil and IsClosestAliveBotTo(bot, pitLoc) and J.GetHP(bot) >= 0.45 then
			if distToPit > 620 then
				bot:Action_MoveToLocation(J.VectorTowards(pitLoc, bot:GetLocation(), 520))
			end
			-- Hold peek vision (~520-620u) for 1.5s until MonitorTormentorLifecycle spots Tormentor or confirms empty pad!
			return true
		end

		-- If live DPS/HP check says current pit squad CANNOT kill Tormentor without dying to Reflect+Radiance,
		-- IMMEDIATELY exit The Shining's 1000u Radiance aura (step to 1160u — outside 1000u aura, inside 1800u regroup count!)
		if dec.exitAura then
			local safeOutsideAura = J.VectorTowards(pitLoc, stagingLoc, 1160)
			if GetUnitToLocationDistance(bot, pitLoc) <= 1080 then
				bot:Action_MoveToLocation(safeOutsideAura)
			elseif GetUnitToLocationDistance(bot, safeOutsideAura) > 260 then
				bot:Action_MoveToLocation(safeOutsideAura)
			elseif DotaTime() >= bs.nextWaitJitter then
				bot:Action_MoveToLocation(safeOutsideAura + RandomVector(150))
				bs.nextWaitJitter = DotaTime() + RandomFloat(0.7, 1.4)
			end
			return true
		end

		-- Closest ally peeks pit once spawn passes so live unit / empty pit is detected immediately
		if dec.tormentorUnit == nil and IsClosestAliveBotTo(bot, pitLoc) then
			if distToPit > 360 then
				bot:Action_MoveToLocation(pitLoc)
				return true
			end
		end

		local distWait = GetUnitToLocationDistance(bot, waitLoc)
		if distWait > 350 then
			bot:Action_MoveToLocation(waitLoc)
		elseif DotaTime() >= bs.nextWaitJitter then
			bot:Action_MoveToLocation(waitLoc + RandomVector(180))
			bs.nextWaitJitter = DotaTime() + RandomFloat(0.6, 1.4)
		end
		return true
	end

	-- 6. >=3 allies at pit & area clear (or enemy fled >1600u) -> CONTINUOUS full-DPS attack on Tormentor!
	local tormentor = dec.tormentorUnit
	if not (J.IsValid(tormentor) and tormentor:IsAlive()) then
		tormentor = FindNearbyTormentor(bot)
	end

	if tormentor ~= nil then
		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == tormentor then
			bot:SetTarget(tormentor)
			return true
		end
		local distToUnit = GetUnitToUnitDistance(bot, tormentor)
		if distToUnit > bot:GetAttackRange() + 60 then
			bot:Action_MoveToLocation(tormentor:GetLocation())
		else
			bot:SetTarget(tormentor)
			bot:Action_AttackUnit(tormentor, false)
		end
		return true
	end

	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "tormentor") then return true end
	if distToPit > 260 then
		bot:Action_MoveToLocation(pitLoc)
	else
		bot:Action_MoveToLocation(pitLoc + RandomVector(90))
	end
	return true
end

return T
