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

local function EnsureMainSlotForRoshDrop(itemName)
	-- Require an empty main inventory slot (0..5) for all Roshan drops (Aegis / Banner / Cheese / Refresher Shard)
	-- so bots never trigger invalid order 68 when main slots 0..5 are full and backpack 6..8 has space.
	for slot = 0, 5 do
		if bot:GetItemInSlot(slot) == nil then
			return true
		end
	end
	local freeBack = nil
	for slot = 6, 8 do
		if bot:GetItemInSlot(slot) == nil then
			freeBack = slot
			break
		end
	end
	if freeBack ~= nil then
		local cheapestSlot, cheapestCost = nil, 999999
		for slot = 0, 5 do
			local it = bot:GetItemInSlot(slot)
			if it ~= nil then
				local n = it:GetName()
				local isBoots = (string.find(n, 'boots') ~= nil or n == 'item_power_treads'
					or n == 'item_guardian_greaves' or n == 'item_berserkers_sabatons')
				if n ~= 'item_aegis' and n ~= 'item_rapier' and n ~= 'item_gem' and n ~= 'item_roshans_banner' and not isBoots then
					local cost = GetItemCost(n) or 99999
					if cost < cheapestCost then
						cheapestCost = cost
						cheapestSlot = slot
					end
				end
			end
		end
		if cheapestSlot ~= nil then
			bot:ActionImmediate_SwapItems(cheapestSlot, freeBack)
			return false
		end
	end
	return false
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

-- Highest-Current-HP Tanking Rule for Roshan:
-- Always let the pit-participating teammate with the HIGHEST CURRENT HP tank Roshan!
-- Returns true ONLY when:
--   1. An allied summon / illusion / dominated creep is at Roshan (summons always tank first), OR
--   2. Another alive real allied hero participating in the Roshan pit (not an outside-pit ranged
--      caster watcher) currently has strictly higher raw HP than `bot`!
-- If `bot` IS the highest-current-HP hero in the pit, returns false -> `bot` NEVER steps back!
local function IsOutsidePitCasterWatcher(u, rLoc)
	if u == nil or u:IsNull() then return true end
	local uDist = GetUnitToLocationDistance(u, rLoc)
	if uDist <= 420 then return false end
	local uRange = (u.GetAttackRange and u:GetAttackRange()) or 150
	if uRange <= 350 then return false end
	local uPos = J.GetPosition(u)
	if uPos ~= nil and uPos <= 3 then return false end
	if J.IsCore(u) then return false end
	local dmg = (u.GetAttackDamage and u:GetAttackDamage()) or 60
	local spa = (u.GetSecondsPerAttack and u:GetSecondsPerAttack()) or 1.5
	if spa <= 0.12 then spa = 1.5 end
	return (dmg / spa) < 95.0 and not J.HasItem(u, 'item_desolator') and not J.HasItem(u, 'item_assault')
end

local function HasHigherHpRoshanTanker(rosh)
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

	-- 2. Compare raw current HP against other pit-participating allied heroes (always highest current HP tanks!)
	local myHp = bot:GetHealth() or 0
	local myHpPct = J.GetHP(bot)
	local hpMargin = (myHpPct < 0.26) and 25 or 60
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion() then
			local d = GetUnitToLocationDistance(m, rLoc)
			if d <= 720 and not IsOutsidePitCasterWatcher(m, rLoc) then
				local mHp = m:GetHealth() or 0
				if mHp > myHp + hpMargin then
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
			if drop ~= nil and drop.item ~= nil and not drop.item:IsNull() and drop.location ~= nil then
				local iName = drop.item:GetName()
				if (iName == 'item_aegis' or iName == 'item_cheese' or iName == 'item_refresher_shard' or iName == 'item_roshans_banner')
				and J.GetDistance(drop.location, roshLoc) <= 1200 then
					if ShouldBotPickUpRoshDrop(iName, drop.location) then
						fRoshStepBackUntil = 0
						fRoshAggroSince = 0
						ClearEnemyHeroTarget()
						if GetUnitToLocationDistance(bot, drop.location) > 200 then
							bot:Action_MoveToLocation(drop.location)
						elseif EnsureMainSlotForRoshDrop(iName) then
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

	-- 4. Exact 7.42 Roshan pit interior geometry (from maps/dota.vpk trigger_roshan_obstruction / roshan_location):
	--    Dota 2 blocks ALL attacks against Roshan from outside the pit trigger volume!
	--    * Top-Left Day Pit:  spawn=(-3143, 2398), interior=(-3175, 2560), river watch=(-2460, 1820)
	--    * Bot-Right Night Pit: spawn=(2860, -2765), interior=(2920, -2940), river watch=(2240, -2200)
	local isTopPit = roshLoc.x < 0
	local pitInterior = isTopPit and Vector(-3175, 2560, 102) or Vector(2920, -2940, 64)
	local pitWatchLoc = isTopPit and Vector(-2460, 1820, 102) or Vector(2240, -2200, 64)

	local function IsInsideRoshanPit(loc, refRoshLoc)
		if loc == nil then return false end
		if isTopPit then
			return loc.x <= -2800 and loc.x >= -3540 and loc.y >= 2020 and loc.y <= 2740
				and J.GetDistance(loc, refRoshLoc) <= 400
		else
			return loc.x >= 2480 and loc.x <= 3260 and loc.y <= -2440 and loc.y >= -3180
				and J.GetDistance(loc, refRoshLoc) <= 400
		end
	end

	-- Role-aware pit participation:
	--   * Cores (Pos 1-3), solo Roshan (Ursa), or high physical-DPS supports (>=95 raw phys DPS or armor-shred) MUST walk INSIDE the pit to attack!
	--   * Low-DPS caster supports (Pos 4-5 with <95 phys DPS, e.g. Oracle/Jakiro/CM/Lich) stand OUTSIDE at river watch perch to provide anti-ambush
	--     vision & cast ally buffs/heals safely whenever >=1 ally core/tanker is already inside the pit (never whiffing outside-pit auto-attacks!).
	local function GetHeroPhysicalRoshDPS(u)
		if u == nil or u:IsNull() then return 0 end
		local dmg = (u.GetAttackDamage and u:GetAttackDamage()) or 60
		local spa = (u.GetSecondsPerAttack and u:GetSecondsPerAttack()) or 1.5
		if spa == nil or spa <= 0.12 then spa = 1.5 end
		return dmg / spa
	end

	local function CountHealthyAlliesInsidePit(refRoshLoc)
		local total, healthy = 0, 0
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() and m:IsAlive() and not m:IsIllusion() and IsInsideRoshanPit(m:GetLocation(), refRoshLoc) then
				total = total + 1
				if J.GetHP(m) >= 0.45 then
					healthy = healthy + 1
				end
			end
		end
		return total, healthy
	end

	-- Move toward active Roshan pit when far away (also snaps back immediately if pushed past 1600u leash!)
	if distToPit > 950 then
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
		bot:Action_MoveToLocation(roshLoc)
		return
	end

	-- 5. Attack Roshan from INSIDE pit + Ursa low-level Double-Overpower pre-charge + inside-pit aggro-sharing micro
	local rosh = FindLiveRoshan(roshLoc)
	if rosh ~= nil then
		local now = DotaTime()
		local rLoc = rosh:GetLocation()
		local myPos = J.GetPosition(bot)
		local myPhysDps = GetHeroPhysicalRoshDPS(bot)
		local isMeleeHero = (bot:GetAttackRange() <= 350)
		local alliesInPit, healthyInPit = CountHealthyAlliesInsidePit(rLoc)
		-- Only RANGED low-DPS caster supports hold river watch outside; melee supports (Omniknight/Clock/ET/Undying)
		-- MUST enter the pit to share Roshan tanking so squishy ranged cores (SF/Sniper/Bex) don't get bashed to 10% HP!
		local isRangedCasterSupport = (not dec.isSolo) and (not isMeleeHero) and (myPos >= 4) and (not J.IsCore(bot)) and (myPhysDps < 95.0)
			and (not J.HasItem(bot, 'item_desolator')) and (not J.HasItem(bot, 'item_assault'))
		local roshLowFinish = J.GetHP(rosh) < 0.15
		-- Ranged low-DPS caster supports NEVER solo-enter to face-tank Roshan before cores arrive or during Reincarnation
		local shouldEnterPit = (not isRangedCasterSupport) or roshLowFinish

		-- Low-DPS ranged caster support when a healthy core/tanker is already inside pit: hold river watch perch!
		if not shouldEnterPit then
			bot._ursaPrechargingRosh = false
			-- Keep target cleared from outside-pit auto-attack so engine never locks us into futile outside-pit attacks
			if bot:GetAttackTarget() == rosh then
				bot:SetTarget(nil)
			end
			if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
			if GetUnitToLocationDistance(bot, pitWatchLoc) > 220 then
				bot:Action_MoveToLocation(pitWatchLoc)
			elseif now >= fNextStageJitter then
				bot:Action_MoveToLocation(pitWatchLoc + RandomVector(150))
				fNextStageJitter = now + RandomFloat(1.0, 1.8)
			end
			return
		end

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
				local stagePt = J.VectorTowards(rLoc, pitInterior, 160)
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

		-- Highest-Current-HP Tanking Rule:
		--   * If `bot` IS the highest current HP ally in the pit (`not higherTanker`): DO NOT step back — tank steadily!
		--   * If another pit ally (or summon) has HIGHER current HP (`higherTanker == true`):
		--       - If critically low (<25% HP while Roshan >8% HP), hold safely outside pit Slam range (`pitWatchLoc`)!
		--       - If currently being hit by Roshan, step back briefly to hand off Roshan aggro cleanly!
		if not dec.isSolo and IsRealHeroUnit(bot) and J.GetHP(rosh) > 0.04 then
			local higherTanker = HasHigherHpRoshanTanker(rosh)
			local myHpPct = J.GetHP(bot)
			if not higherTanker then
				-- We have the highest current HP in the pit -> cancel any step-back and tank Roshan steadily!
				fRoshStepBackUntil = 0
			else
				if myHpPct < 0.25 and J.GetHP(rosh) > 0.08 then
					bot:SetTarget(rosh)
					local safeOutLoc = J.VectorTowards(rLoc, pitWatchLoc, 480)
					if GetUnitToLocationDistance(bot, safeOutLoc) > 120 then
						bot:Action_MoveToLocation(safeOutLoc)
					end
					return
				end
				if now >= fRoshStepBackUntil and IsBeingAttackedByRoshan(rosh, now) then
					fRoshStepBackUntil = now + RandomFloat(1.4, 2.1)
					fRoshAggroSince = 0
				end
				if now < fRoshStepBackUntil then
					-- Keep bot:SetTarget(rosh) so illusions/dominated units keep attacking Roshan while real hero steps back!
					bot:SetTarget(rosh)
					local stepBackLoc = J.VectorTowards(rLoc, pitWatchLoc, 315)
					bot:Action_MoveToLocation(stepBackLoc)
					return
				end
			end
		end

		-- CRITICAL PIT-INTERIOR GATE: Even long-range melee (Mars 250u, Tiny Tree Grab 350u) and ranged cores (400-800u)
		-- MUST walk INSIDE the pit trigger volume BEFORE issuing Action_AttackUnit(rosh), otherwise every attack fails!
		-- Also breaks the outside-pit attack deadlock if currently stuck in BOT_ACTION_TYPE_ATTACK from outside!
		local inPitNow = IsInsideRoshanPit(bot:GetLocation(), rLoc)
		if not inPitNow then
			local insideEntryPt = J.VectorTowards(rLoc, pitInterior, 110)
			bot:Action_MoveToLocation(insideEntryPt)
			return
		end

		if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == rosh then
			bot:SetTarget(rosh)
			return
		end
		local alliesNearPit = J.GetAlliesNearLoc(roshLoc, 1000)
		local alliesApproaching = J.GetAlliesNearLoc(roshLoc, 3400)
		local roshDamaged = J.GetHP(rosh) < 0.98
		-- Don't let a lone early arriver face-tank full-HP Roshan 1v1 while teammates are right behind them
		if not dec.isSolo and #alliesNearPit < 2 and not roshDamaged and (myPos >= 4 or #alliesApproaching >= 2) then
			if GetUnitToLocationDistance(bot, pitWatchLoc) > 220 then
				bot:Action_MoveToLocation(pitWatchLoc)
			end
			return
		end

		bot:SetTarget(rosh)
		bot:Action_AttackUnit(rosh, false)
		return
	end
	bot._ursaPrechargingRosh = false

	-- Roshan not visible yet (fog inside pit) -> step deep inside pit to gain vision
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
	if distToPit > 200 then
		bot:Action_MoveToLocation(pitInterior)
	else
		bot:Action_AttackMove(roshLoc)
	end
end
