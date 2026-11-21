-- ============================================================================
-- mode_roshan_generic.lua
-- Driven by FunLib/aba_strategy.lua Roshan State Machine:
--   * Team entry: 5 allies alive + >=14m (Turbo 10m) + Roshan alive
--                 AND (stalemate >=5m within +/-4000 NW OR >=2 enemies dead >30s)
--   * Special solo Ursa: Lifesteal mask + Overpower Lv4 + Fury Swipes Lv4
--   * Strict team exit lock: ONLY exit on ally deaths > enemy deaths + 1,
--     Roshan killed (after Aegis pickup grace), or alive allies < 3.
-- ============================================================================

local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local Customize = require(GetScriptDirectory() .. '/Customize/general')

local activeDecision = nil
local RoshanUnit = nil

local function HasAnyFreeSlot(u)
	for slot = 0, 8 do
		if u:GetItemInSlot(slot) == nil then
			return true
		end
	end
	return false
end

local function FindLiveRoshan(roshLoc)
	if J.IsValid(RoshanUnit) and RoshanUnit:IsAlive() and string.find(RoshanUnit:GetUnitName(), 'roshan') then
		return RoshanUnit
	end
	RoshanUnit = nil

	local near = bot:GetNearbyNeutralCreeps(1500)
	for _, c in pairs(near or {}) do
		if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'roshan') then
			RoshanUnit = c
			return c
		end
	end
	for _, c in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS) or {}) do
		if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'roshan') then
			RoshanUnit = c
			return c
		end
	end
	return nil
end

local function ShouldBotPickUpRoshDrop(itemName, dropLoc)
	if not HasAnyFreeSlot(bot) then return false end
	if itemName ~= 'item_aegis' then
		return GetUnitToLocationDistance(bot, dropLoc) <= 1000
	end

	-- Prefer Pos 1 > Pos 2 > Pos 3 > others for Aegis among nearby alive allies with a free slot
	local myPos = J.GetPosition(bot)
	local myPrio = (myPos == 1 and 1) or (myPos == 2 and 2) or (myPos == 3 and 3) or (myPos + 3)
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() then
			if GetUnitToLocationDistance(m, dropLoc) <= 1100 and HasAnyFreeSlot(m) then
				local p = J.GetPosition(m)
				local prio = (p == 1 and 1) or (p == 2 and 2) or (p == 3 and 3) or (p + 3)
				-- Human core nearby always gets first dibs on Aegis
				if not m:IsBot() and p <= 3 then
					return false
				end
				if prio < myPrio then
					return false
				end
			end
		end
	end
	return true
end

function GetDesire()
	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then
		activeDecision = nil
		return BOT_MODE_DESIRE_NONE
	end
	if J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		activeDecision = nil
		return BOT_MODE_DESIRE_NONE
	end

	local dec = Strategy.EvaluateRoshanDecision(bot)
	activeDecision = dec
	bot._roshanReason = (dec.reason or "none") .. "_" .. (dec.phase or "none")

	if dec.active then
		if not dec.isSolo then
			J.ModeAnnounce(bot, 'say_roshan', 35)
		end
		return dec.desire
	end

	return BOT_MODE_DESIRE_NONE
end

local function ClearEnemyHeroTarget()
	if bot == nil or bot:IsNull() then return end
	bot._objFightAnchor = nil
	local curT = bot:GetTarget()
	if curT ~= nil and not curT:IsNull() and curT:IsHero() and curT:GetTeam() ~= bot:GetTeam() then
		bot:SetTarget(nil)
	end
end

local FIGHT_LEASH_RADIUS = 1600 -- High-priority teamfight zone around Roshan; never chase past 1600u!
local fNextStageJitter = 0
local fRoshStepBackUntil = 0
local fRoshAggroSince = 0

-- True ONLY for real hero units (explicitly excludes illusions, dominated units, creeps, clones)
local function IsRealHeroUnit(u)
	if u == nil or u:IsNull() or not u:IsAlive() then return false end
	if not u:IsHero() or u:IsIllusion() or u:IsCreep() or u:IsDominated() then return false end
	if u:HasModifier('modifier_dominated') or u:HasModifier('modifier_chen_holy_persuasion') then return false end
	if J.IsMeepoClone(u) or u:HasModifier('modifier_arc_warden_tempest_double') then return false end
	return true
end

-- Check if another allied unit (illusion/dominated/summon, OR another actively engaging ally hero)
-- is at Roshan so stepping back rotates aggro cleanly without resetting Roshan!
local function HasOtherRoshanTanker(rosh)
	local rLoc = rosh:GetLocation()
	-- 1. Allied illusions / dominated creeps / summons never step back -> real heroes always let them tank!
	for _, u in pairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}) do
		if u ~= nil and not u:IsNull() and u ~= bot and u:IsAlive() and GetUnitToLocationDistance(u, rLoc) <= 650 then
			return true
		end
	end
	for _, u in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if u ~= nil and not u:IsNull() and u ~= bot and u:IsAlive() then
			if (u:IsIllusion() or u:IsDominated() or J.IsMeepoClone(u) or u:HasModifier('modifier_arc_warden_tempest_double'))
			and GetUnitToLocationDistance(u, rLoc) <= 650 then
				return true
			end
		end
	end

	-- 2. Another alive real allied hero currently attacking/tanking Roshan (not currently stepping back!)
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion() then
			local d = GetUnitToLocationDistance(m, rLoc)
			if d <= 750 and J.GetHP(m) >= 0.22 then
				if m:GetAttackTarget() == rosh or d <= 360 then
					return true
				end
			end
		end
	end
	return false
end

-- Detect when Roshan is attacking this real hero (protects against AoE Roshan Slam triggering all 5 heroes!)
local function IsBeingAttackedByRoshan(rosh, now)
	local rTarget = rosh:GetAttackTarget()
	if rTarget == bot then
		if fRoshAggroSince == 0 then
			fRoshAggroSince = now
		end
		-- Step back right after absorbing 1 hit (or after 0.70s targeted for evasion/shield heroes)
		if bot:WasRecentlyDamagedByCreep(0.55) or (now - fRoshAggroSince) >= 0.70 then
			return true
		end
		return false
	end
	fRoshAggroSince = 0

	-- Fallback when GetAttackTarget() is nil: only the single closest real hero in front of Roshan
	if rTarget == nil and bot:WasRecentlyDamagedByCreep(0.45) then
		local myDist = GetUnitToUnitDistance(bot, rosh)
		if myDist <= 280 and rosh:IsFacingLocation(bot:GetLocation(), 30) then
			for i = 1, 5 do
				local m = GetTeamMember(i)
				if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion() then
					if GetUnitToUnitDistance(m, rosh) + 25 < myDist then
						return false
					end
				end
			end
			return true
		end
	end
	return false
end

function OnStart()
end

function OnEnd()
	activeDecision = nil
	fRoshStepBackUntil = 0
	fRoshAggroSince = 0
	bot._ursaPrechargingRosh = false
	ClearEnemyHeroTarget()
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end

	local dec = activeDecision
	if dec == nil or not dec.active then return end

	local roshLoc = dec.roshanLoc or J.GetCurrentRoshanLocation()
	local stagingLoc = dec.stagingLoc or roshLoc
	local distToPit = GetUnitToLocationDistance(bot, roshLoc)

	-- 0. HP < 50% OR MP < 50% before pit: refill fully at fountain (>=88% HP & >=85% MP) first!
	if dec.needHeal then
		fRoshStepBackUntil = 0
		fRoshAggroSince = 0
		ClearEnemyHeroTarget()
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
		local fountain = J.GetTeamFountain()
		if fountain ~= nil and GetUnitToLocationDistance(bot, fountain) > 450 then
			bot:Action_MoveToLocation(fountain)
		end
		return
	end

	-- 1. Priority pickup: Aegis / Cheese / Refresher Shard / Roshan's Banner
	if distToPit <= 1300 then
		for _, drop in pairs(GetDroppedItemList() or {}) do
			if drop ~= nil and drop.item ~= nil and drop.location ~= nil then
				local iName = drop.item:GetName()
				if (iName == 'item_aegis' or iName == 'item_cheese' or iName == 'item_refresher_shard' or iName == 'item_roshans_banner')
				and J.GetDistance(drop.location, roshLoc) <= 1200 then
					if ShouldBotPickUpRoshDrop(iName, drop.location) then
						fRoshStepBackUntil = 0
						fRoshAggroSince = 0
						ClearEnemyHeroTarget()
						if GetUnitToLocationDistance(bot, drop.location) > 200 then
							bot:Action_MoveToLocation(drop.location)
						else
							bot:Action_PickUpItem(drop.item)
						end
						return
					end
				end
			end
		end
	end

	-- 2. Phase 1 ("gather"): rally full squad safely at our NEAREST ALLIED TOWER before marching to Roshan!
	if dec.phase == "gather" and not dec.isSolo then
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
			return
		end
		ClearEnemyHeroTarget()

		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
		local distStage = GetUnitToLocationDistance(bot, stagingLoc)
		if distStage > 360 then
			bot:Action_MoveToLocation(stagingLoc)
		elseif DotaTime() >= fNextStageJitter then
			bot:Action_MoveToLocation(stagingLoc + RandomVector(200))
			fNextStageJitter = DotaTime() + RandomFloat(0.8, 1.6)
		end
		return
	end

	-- 3. Phase 2 ("attack" / "solo_ursa"):
	--    HIGH-PRIORITY TEAMFIGHT vs any enemy hero inside 1600u of Roshan pit (drive them off first!),
	--    with STRICT 1600u leash from roshLoc so enemies can NEVER lure us away (调虎离山)!
	if distToPit <= FIGHT_LEASH_RADIUS then
		local nearEnemies = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
		local bestEnemy = nil
		local bestScore = -1
		for _, e in ipairs(nearEnemies or {}) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e) then
				local inZone = GetUnitToLocationDistance(e, roshLoc) <= FIGHT_LEASH_RADIUS
				if inZone and (not dec.isSolo or e:GetAttackTarget() == bot or GetUnitToUnitDistance(bot, e) <= 650) then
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
			fRoshStepBackUntil = 0
			fRoshAggroSince = 0
			bot._objFightAnchor = roshLoc
			bot:SetTarget(bestEnemy)
			bot:Action_AttackUnit(bestEnemy, false)
			return
		end
	end
	ClearEnemyHeroTarget()

	-- 4. Move to the active Roshan pit (also snaps back immediately if pushed past 1600u leash!)
	if distToPit > 900 then
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
		bot:Action_MoveToLocation(roshLoc)
		return
	end

	-- 5. Attack Roshan continuously + Ursa low-level Double-Overpower pre-charge + real-hero aggro-sharing micro
	local rosh = FindLiveRoshan(roshLoc)
	if rosh ~= nil then
		local now = DotaTime()

		-- Ursa low-level Roshan micro:
		-- 1) Pre-cast Overpower (20s buff) before hitting Roshan,
		-- 2) Wait ~6s until Overpower CD <= 2.8s without hitting Roshan,
		-- 3) Pop Enrage (-80% dmg, -50% stun) and open fire -> immediately chain 2nd Overpower for 12 uninterrupted Fury Swipes hits!
		if botName == 'npc_dota_hero_ursa'
		and bot:GetLevel() < 16
		and J.GetHP(rosh) >= 0.98
		and not bot:WasRecentlyDamagedByCreep(1.8)
		then
			local overpower = bot:GetAbilityByName('ursa_overpower')
			local enrage = bot:GetAbilityByName('ursa_enrage')
			if overpower ~= nil and overpower:GetLevel() >= 3 then
				local hasOP = bot:HasModifier('modifier_ursa_overpower')
				local stagePt = J.VectorTowards(rosh:GetLocation(), Vector(0, 0, 0), 260)
				if not hasOP and overpower:IsFullyCastable() then
					bot._ursaPrechargingRosh = true
					bot:Action_UseAbility(overpower)
					return
				elseif hasOP and (overpower:GetCooldownTimeRemaining() or 0) > 2.8 then
					bot._ursaPrechargingRosh = true
					if GetUnitToLocationDistance(bot, stagePt) > 120 then
						bot:Action_MoveToLocation(stagePt)
					end
					return
				elseif hasOP then
					-- Overpower CD <= 2.8s: pop Enrage right on engagement so first 12 hits can't be bash-interrupted!
					bot._ursaPrechargingRosh = false
					if enrage ~= nil and enrage:IsFullyCastable() and GetUnitToUnitDistance(bot, rosh) <= 360 then
						bot:SetTarget(rosh)
						bot:Action_UseAbility(enrage)
						return
					end
				end
			end
		else
			bot._ursaPrechargingRosh = false
		end

		if not dec.isSolo and IsRealHeroUnit(bot) and J.GetHP(rosh) > 0.04 then
			if now >= fRoshStepBackUntil and IsBeingAttackedByRoshan(rosh, now) and HasOtherRoshanTanker(rosh) then
				fRoshStepBackUntil = now + RandomFloat(1.2, 1.9)
				fRoshAggroSince = 0
			end

			if now < fRoshStepBackUntil then
				-- Keep bot:SetTarget(rosh) so illusions/dominated units keep attacking Roshan while real hero steps back!
				bot:SetTarget(rosh)
				-- Both Top-Left & Bot-Right Roshan pits open directly toward river center (0, 0)
				local stepBackLoc = J.VectorTowards(rosh:GetLocation(), Vector(0, 0, 0), 500)
				bot:Action_MoveToLocation(stepBackLoc)
				return
			end
		end

		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == rosh then
			bot:SetTarget(rosh)
			return
		end
		local alliesNearPit = J.GetAlliesNearLoc(roshLoc, 1000)
		local myPos = J.GetPosition(bot)
		local roshDamaged = J.GetHP(rosh) < 0.98
		if not dec.isSolo and #alliesNearPit < 2 and myPos >= 4 and not roshDamaged then
			local waitPt = J.VectorTowards(roshLoc, Vector(0, 0, 0), 560)
			if GetUnitToLocationDistance(bot, waitPt) > 220 then
				bot:Action_MoveToLocation(waitPt)
			end
			return
		end

		bot:SetTarget(rosh)
		bot:Action_AttackUnit(rosh, false)
		return
	end
	bot._ursaPrechargingRosh = false

	-- Roshan not visible yet (fog inside pit) -> step inside pit to gain vision
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
	if distToPit > 220 then
		bot:Action_MoveToLocation(roshLoc)
	else
		bot:Action_AttackMove(roshLoc)
	end
end
