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
local dropFirstSeenAt = {}

local function HasFreeMainSlot(u)
	for slot = 0, 5 do
		if u:GetItemInSlot(slot) == nil then return true end
	end
	return false
end

local function HasAnyFreeSlot(u)
	for slot = 0, 8 do
		if u:GetItemInSlot(slot) == nil then return true end
	end
	return false
end

local function IsProtectedKeyItem(n)
	return n == 'item_aegis' or n == 'item_rapier' or n == 'item_gem'
end

local function IsBootsItem(n)
	return string.find(n, 'boots') ~= nil or n == 'item_power_treads'
		or n == 'item_guardian_greaves' or n == 'item_berserkers_sabatons'
end

local function BotCanMakeMainSlot(u, isAegis)
	if u == nil or u:IsNull() then return false end
	if HasAnyFreeSlot(u) then return true end
	if not isAegis then return false end
	-- Even when 9/9 full, a bot can drop a cheap item (<=1100g) to NEVER leave Aegis on the ground!
	for slot = 0, 8 do
		local it = u:GetItemInSlot(slot)
		if it ~= nil then
			local n = it:GetName()
			if not IsProtectedKeyItem(n) and (GetItemCost(n) or 99999) <= 1100 then return true end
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
	if HasFreeMainSlot(bot) then
		bot._pickupEmptyMainSlotUntil = DotaTime() + 3.0
		return true
	end
	local freeBack = nil
	for slot = 6, 8 do
		if bot:GetItemInSlot(slot) == nil then freeBack = slot; break end
	end
	local cheapestSlot, cheapestCost = nil, 999999
	for pass = 1, 2 do
		for slot = 0, 5 do
			local it = bot:GetItemInSlot(slot)
			if it ~= nil then
				local n = it:GetName()
				if not IsProtectedKeyItem(n) and (pass == 2 or not IsBootsItem(n)) then
					local cost = GetItemCost(n) or 99999
					if cost < cheapestCost then cheapestCost, cheapestSlot = cost, slot end
				end
			end
		end
		if cheapestSlot ~= nil then break end
	end
	if freeBack ~= nil and cheapestSlot ~= nil then
		bot._pickupEmptyMainSlotUntil = DotaTime() + 3.5
		bot:ActionImmediate_SwapItems(cheapestSlot, freeBack)
		return false
	end
	-- All 9/9 slots full for Aegis/Refresher: drop cheapest <=1100g MAIN item directly to open a main slot in 1 step
	-- (fallback to backpack drop if all main items >1100g), and never interrupt an in-flight DROP_ITEM action!
	if itemName == 'item_aegis' or itemName == 'item_refresher_shard' then
		if bot.GetCurrentActionType and bot:GetCurrentActionType() == BOT_ACTION_TYPE_DROP_ITEM then
			return false
		end
		local dropSlot = (cheapestSlot ~= nil and cheapestCost <= 1100) and cheapestSlot or nil
		if dropSlot == nil then
			local dropCost = 999999
			for slot = 6, 8 do
				local it = bot:GetItemInSlot(slot)
				if it ~= nil and not IsProtectedKeyItem(it:GetName()) then
					local c = GetItemCost(it:GetName()) or 99999
					if c <= 1100 and c < dropCost then dropCost, dropSlot = c, slot end
				end
			end
		end
		if dropSlot ~= nil then
			local it = bot:GetItemInSlot(dropSlot)
			if it ~= nil then
				bot._pickupEmptyMainSlotUntil = DotaTime() + 4.0
				bot:Action_DropItem(it, bot:GetLocation())
				return false
			end
		end
	end
	return false
end

local function ShouldBotPickUpRoshDrop(itemName, dropLoc)
	-- Disposable anti-Glyph banner: only pick up with a FREE main slot, preferring Pos 5 > 4 > 3 > 2 > 1
	if itemName == 'item_roshans_banner' then
		if not HasFreeMainSlot(bot) or GetUnitToLocationDistance(bot, dropLoc) > 1000 then return false end
		local now = DotaTime()
		local dKey = string.format("%s_%d_%d", itemName, math.floor(dropLoc.x / 120), math.floor(dropLoc.y / 120))
		if dropFirstSeenAt[dKey] == nil then dropFirstSeenAt[dKey] = now end
		local dropAge = now - dropFirstSeenAt[dKey]
		local myPos = J.GetPosition(bot)
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive()
			and GetUnitToLocationDistance(m, dropLoc) <= 1000 and J.GetPosition(m) > myPos
			and dropAge < 4.5 and HasFreeMainSlot(m) then
				return false
			end
		end
		return true
	end

	local isAegis = (itemName == 'item_aegis')
	if not BotCanMakeMainSlot(bot, isAegis) then return false end
	if not isAegis then
		return GetUnitToLocationDistance(bot, dropLoc) <= 1000
	end

	local now = DotaTime()
	local dKey = string.format("%s_%d_%d", itemName, math.floor(dropLoc.x / 120), math.floor(dropLoc.y / 120))
	if dropFirstSeenAt[dKey] == nil then dropFirstSeenAt[dKey] = now end
	local dropAge = now - dropFirstSeenAt[dKey]

	-- Prefer Pos 1 > Pos 2 > Pos 3 > Pos 4 > Pos 5 among nearby eligible allies, WITH strict main-slot
	-- check for humans (Aegis cannot enter backpack!) and 3.5s/6.0s handoff so Aegis is NEVER left on ground!
	local myPos = J.GetPosition(bot)
	local myPrio = (myPos == 1 and 1) or (myPos == 2 and 2) or (myPos == 3 and 3) or (myPos + 3)
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() then
			local dM = GetUnitToLocationDistance(m, dropLoc)
			local p = J.GetPosition(m)
			local prio = (p == 1 and 1) or (p == 2 and 2) or (p == 3 and 3) or (p + 3)
			if not m:IsBot() then
				-- Yield to nearby human core ONLY while they are close (<=900u), have a FREE MAIN SLOT (0..5)
				-- (or first 2.2s grace to drag an item to backpack), and drop hasn't sat untouched >=3.5s!
				if p <= 3 and dM <= 900 and dropAge < 3.5 and (HasFreeMainSlot(m) or dropAge < 2.2) then
					return false
				end
			elseif dM <= 1100 and prio < myPrio and dropAge < (myPos >= 4 and 10.0 or 6.0) and BotCanMakeMainSlot(m, true) then
				return false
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
	local curT = J.GetProperTarget(bot)
	if curT ~= nil and not curT:IsNull() and curT:IsHero() and curT:GetTeam() ~= bot:GetTeam() then
		J.ClearCombatTarget(bot)
	end
end

local FIGHT_LEASH_RADIUS = 1350 -- Tight teamfight zone around Roshan; never chase past 1350u into enemy jungle!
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

	-- 2. Strictly asymmetric melee-first tanking rule (mathematically impossible for melee & ranged to mutually step back!):
	--    * Ranged (>350u) yields to ANY melee (<=230u) at >=42% HP, or to another ranged with strictly higher HP.
	--    * Melee (<=230u) yields ONLY to another melee with strictly higher HP, or to a healthy (>=65% HP) ranged ally
	--      ONLY once the melee tank drops <42% HP!
	local myHp = bot:GetHealth() or 0
	local myHpPct = J.GetHP(bot)
	local myRange = (bot.GetAttackRange and bot:GetAttackRange()) or 150
	local iAmMelee = (myRange <= 230)
	local iAmRanged = (myRange > 350)
	local hpMargin = (myHpPct < 0.26) and 25 or 60
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion() then
			local d = GetUnitToLocationDistance(m, rLoc)
			if d <= 720 and not IsOutsidePitCasterWatcher(m, rLoc) then
				local mRange = (m.GetAttackRange and m:GetAttackRange()) or 150
				local mIsMelee = (mRange <= 230)
				local mHp = m:GetHealth() or 0
				local mHpPct = J.GetHP(m)
				if iAmRanged and mIsMelee then
					if mHpPct >= 0.42 then return true end
				elseif iAmMelee and not mIsMelee then
					if myHpPct < 0.42 and mHpPct >= 0.65 and mHp > myHp + hpMargin then return true end
				else
					if mHp > myHp + hpMargin then return true end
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
						local dDrop = GetUnitToLocationDistance(bot, drop.location)
						if dDrop <= 480 then
							if not EnsureMainSlotForRoshDrop(iName) then return end
						end
						if dDrop > 200 then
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

	-- 1.2. C-11 Behind 5v5 Pit-Ambush Wait & Engage ('两个大队遇上: 自己劣势则让对面先打，排眼等待，打到一半再开战')
	if dec.phase == "ambush_wait" then
		ClearEnemyHeroTarget()
		-- Deward any revealed enemy ward around the pit while waiting outside!
		for _, w in pairs(GetUnitList(UNIT_LIST_ENEMY_WARDS) or {}) do
			if J.IsValid(w) and w:CanBeSeen() and not w:IsInvulnerable()
			and GetUnitToUnitDistance(bot, w) <= 1050 and #J.GetEnemiesNearLoc(w:GetLocation(), 650) == 0 then
				bot:Action_AttackUnit(w, true)
				return
			end
		end
		if GetUnitToLocationDistance(bot, stagingLoc) > 260 then
			bot:Action_MoveToLocation(stagingLoc)
		end
		return
	elseif dec.phase == "ambush_engage" then
		local pitEnemies = J.GetEnemiesNearLoc(roshLoc, 1600) or {}
		if #pitEnemies > 0 and J.IsValidHero(pitEnemies[1]) then
			J.SetCombatTarget(bot, pitEnemies[1])
			bot:Action_AttackUnit(pitEnemies[1], false)
			return
		end
		bot:Action_AttackMove(roshLoc)
		return
	end

	-- 1.5. Pre-shove >= 2 advantage lanes before gathering for Roshan (mirrors Tormentor pre_shove!)
	if dec.phase == "pre_shove" and dec.shoveLoc ~= nil and not dec.isSolo then
		ClearEnemyHeroTarget()
		local nearWave = bot:GetNearbyLaneCreeps(1300, true) or {}
		if #nearWave > 0 and J.IsValid(nearWave[1]) and J.CanBeAttacked(nearWave[1]) then
			bot:Action_AttackUnit(nearWave[1], true)
			return
		end
		if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "roshan") then return end
		if GetUnitToLocationDistance(bot, dec.shoveLoc) > 350 then
			bot:Action_AttackMove(dec.shoveLoc)
		else
			bot:Action_AttackMove(dec.shoveLoc + RandomVector(220))
		end
		return
	end

	-- 1.8. Pit-Exterior Anti-Ambush Highground Observer Ward:
	--      Plant strictly ON TOP of the enemy approach highground plateau (verified via GetHeightLevel
	--      so it NEVER lands 200u SW on low-ground stairs!) using the closest main-slot-ready support!
	if not dec.isSolo and (dec.phase == "gather" or dec.phase == "attack") and distToPit <= 3200 then
		local isTopPitW = roshLoc.x < 0
		local myTeamW = GetTeam()
		-- Calibrated 7.42 ramp-top highground plateaus outside Top-Left & Bot-Right river pits
		local wardSpot = isTopPitW
			and ((myTeamW == TEAM_RADIANT) and Vector(-1550, 3020, 0) or Vector(-3350, 1020, 0))
			or ((myTeamW == TEAM_RADIANT) and Vector(3320, -1180, 0) or Vector(1480, -3150, 0))
		if GetHeightLevel ~= nil then
			local bestH, bestWSpot = GetHeightLevel(wardSpot) or 0, wardSpot
			local pitH = GetHeightLevel(roshLoc) or 1
			if bestH <= pitH then
				for _, off in ipairs({ Vector(180, 180, 0), Vector(-180, -180, 0), Vector(240, 0, 0), Vector(0, 240, 0), Vector(-240, 0, 0), Vector(0, -240, 0) }) do
					local cand = wardSpot + off
					local ch = GetHeightLevel(cand) or 0
					if ch > bestH and IsLocationPassable(cand) then bestH, bestWSpot = ch, cand end
				end
				wardSpot = bestWSpot
			end
		end
		local hasRoshWard = false
		for _, w in pairs(GetUnitList(UNIT_LIST_ALLIED_WARDS) or {}) do
			if w ~= nil and not w:IsNull() and w:IsAlive()
			and w:GetUnitName() == 'npc_dota_observer_wards'
			and GetUnitToLocationDistance(w, wardSpot) <= 1350 then
				hasRoshWard = true
				break
			end
		end
		if not hasRoshWard and #J.GetEnemiesNearLoc(wardSpot, 1100) <= 1 then
			local wardItem, wardSlot = nil, -1
			for s = 0, 8 do
				local it = bot:GetItemInSlot(s)
				if it ~= nil and not it:IsNull() then
					local nm = it:GetName()
					if (nm == 'item_ward_observer' or nm == 'item_ward_dispenser') and (it:GetCurrentCharges() or 0) > 0 then
						wardItem, wardSlot = it, s
						break
					end
				end
			end
			if wardItem ~= nil then
				-- Pick the carrier who is ALREADY ready in main slots & closest to the highground ward spot
				-- (never make a Pos 4 already at the ramp turn around and wait for a distant Pos 5!)
				local myReady = (wardSlot <= 5 and wardItem:IsFullyCastable())
				local myWDist = GetUnitToLocationDistance(bot, wardSpot)
				local myWPos = J.GetPosition(bot) or 5
				local iAmWarder = true
				for i = 1, 5 do
					local m = GetTeamMember(i)
					if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and m:IsBot() and GetUnitToLocationDistance(m, wardSpot) <= 3200 then
						local mSlot = m:FindItemSlot('item_ward_observer')
						if mSlot < 0 then mSlot = m:FindItemSlot('item_ward_dispenser') end
						if mSlot >= 0 then
							local mIt = m:GetItemInSlot(mSlot)
							local mCharges = (mIt ~= nil and not mIt:IsNull()) and (mIt:GetCurrentCharges() or 0) or 0
							if mCharges > 0 then
								local mReady = (mSlot <= 5 and mIt:IsFullyCastable())
								local mDist = GetUnitToLocationDistance(m, wardSpot)
								local mPos = J.GetPosition(m) or 5
								if (mReady and not myReady)
								or (mReady == myReady and (mDist + 300 < myWDist or (math.abs(mDist - myWDist) <= 300 and mPos > myWPos))) then
									iAmWarder = false
									break
								end
							end
						end
					end
				end
				if iAmWarder then
					if wardSlot >= 6 and wardSlot <= 8 then
						for ms = 0, 5 do
							local cur = bot:GetItemInSlot(ms)
							if cur == nil then
								bot:ActionImmediate_SwapItems(wardSlot, ms)
								return
							end
						end
						bot:ActionImmediate_SwapItems(wardSlot, 5)
						return
					elseif wardItem:IsFullyCastable() then
						if GetUnitToLocationDistance(bot, wardSpot) <= 520 then
							if wardItem:GetName() == 'item_ward_dispenser' and not wardItem:GetToggleState() then
								bot:Action_UseAbility(wardItem)
							else
								bot:Action_UseAbilityOnLocation(wardItem, wardSpot)
							end
							return
						else
							bot:Action_MoveToLocation(wardSpot)
							return
						end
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
			J.SetCombatTarget(bot, bestEnemy)
			bot:Action_AttackUnit(bestEnemy, false)
			return
		end
		ClearEnemyHeroTarget()
		-- While gathered & waiting for missing teammates at staging tower, farm nearby safe wave/neutrals instead of pacing idly!
		if #(nearEnemies or {}) == 0 and Strategy.TryFarmDuringStagingWait ~= nil
		and Strategy.TryFarmDuringStagingWait(bot, stagingLoc, 1450, 11.0, true) then
			return
		end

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
	--    Fight contesting enemy squads (>=2 within 1950u) or any intruder stepping <=1150u of the pit,
	--    strictly leashed to FIGHT_LEASH_RADIUS (1350u). NEVER abandon an actively engaged Roshan (<85% HP)
	--    just to chase a lone distant scout/tank peeking 1200..2200u away into enemy jungle!
	if distToPit <= FIGHT_LEASH_RADIUS then
		local liveRoshCheck = FindLiveRoshan(roshLoc)
		local roshEngaged = (liveRoshCheck ~= nil and J.GetHP(liveRoshCheck) < 0.85)
		local nearEnemies = J.GetEnemiesNearLoc(roshLoc, 1950) or {}
		local contestCount, closeCount = 0, 0
		local bestEnemy, bestScore = nil, -1
		for _, e in ipairs(nearEnemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e) then
				local dPitE = GetUnitToLocationDistance(e, roshLoc)
				if dPitE <= 1950 then
					contestCount = contestCount + 1
					if dPitE <= 1150 then closeCount = closeCount + 1 end
					if not dec.isSolo or e:GetAttackTarget() == bot or GetUnitToUnitDistance(bot, e) <= 650 then
						local sc = (1.3 - J.GetHP(e)) * (J.IsCore(e) and 1.3 or 1.0) - (dPitE / 4000.0)
						if sc > bestScore then
							bestScore = sc
							bestEnemy = e
						end
					end
				end
			end
		end
		local ignoreLoneDistantScout = (not dec.isSolo) and contestCount == 1 and closeCount == 0
			and (roshEngaged or (bestEnemy ~= nil and GetUnitToLocationDistance(bestEnemy, roshLoc) > FIGHT_LEASH_RADIUS))
		if bestEnemy ~= nil and not ignoreLoneDistantScout then
			-- Setting unified Lua combat target + leash anchor makes J.IsGoingOnSomeone(bot) == true so full teamfight spells fire!
			fRoshStepBackUntil = 0
			fRoshAggroSince = 0
			bot._objFightAnchor = roshLoc
			J.SetCombatTarget(bot, bestEnemy)
			if GetUnitToLocationDistance(bestEnemy, roshLoc) > FIGHT_LEASH_RADIUS then
				-- Hold the river approach at 850u from pit without chasing deep into enemy jungle!
				local interceptLoc = J.VectorTowards(roshLoc, bestEnemy:GetLocation(), 850)
				bot:Action_AttackMove(interceptLoc)
			else
				bot:Action_AttackUnit(bestEnemy, false)
			end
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
		local isMeleeHero = (bot:GetAttackRange() <= 230)
		local alliesInPit, healthyInPit = CountHealthyAlliesInsidePit(rLoc)
		-- Only RANGED low-DPS caster supports hold river watch outside; true melee supports (<=230u) enter to share tanking.
		local isRangedCasterSupport = (not dec.isSolo) and (not isMeleeHero) and (myPos >= 4) and (not J.IsCore(bot)) and (myPhysDps < 95.0)
			and (not J.HasItem(bot, 'item_desolator')) and (not J.HasItem(bot, 'item_assault'))
		local roshLowFinish = J.GetHP(rosh) < 0.15
		-- Before aggroing an untouched (>=96% HP) Roshan, ranged cores (e.g. Luna/SF) briefly wait at pit mouth
		-- if a healthy true-melee tank ally (e.g. Axe) is arriving within 650..3200u so the melee tank takes aggro first!
		local waitForApproachingMeleeTank = (not dec.isSolo) and (not isMeleeHero) and (J.GetHP(rosh) >= 0.96) and (alliesInPit == 0)
		if waitForApproachingMeleeTank then
			waitForApproachingMeleeTank = false
			for i = 1, 5 do
				local m = GetTeamMember(i)
				if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion()
				and (m:GetAttackRange() or 150) <= 230 and J.GetHP(m) >= 0.55 then
					local md = GetUnitToLocationDistance(m, rLoc)
					if md > 500 and md <= 3200 then waitForApproachingMeleeTank = true; break end
				end
			end
		end
		-- Ranged low-DPS caster supports NEVER solo-enter to face-tank Roshan before cores arrive or during Reincarnation
		local shouldEnterPit = ((not isRangedCasterSupport) and (not waitForApproachingMeleeTank)) or roshLowFinish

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

		-- Zero-Roshan-Death Survival Peel-Out + Highest-Current-HP Tanking Rule:
		--   * UNCONDITIONALLY peel completely out of pit/Slam range (760u) when <24% HP or <340 HP while Roshan >5% HP,
		--     even if no higher-HP tanker is inside the pit (fixes 24.28m Axe/Lion dying to Roshan with 0 enemies around!).
		--   * If another pit ally (or summon) has HIGHER current HP (`higherTanker == true`) and we're taking aggro,
		--     step back briefly to hand off Roshan aggro cleanly!
		if not dec.isSolo and IsRealHeroUnit(bot) and J.GetHP(rosh) > 0.04 then
			local higherTanker = HasHigherHpRoshanTanker(rosh)
			local myHpPct = J.GetHP(bot)
			local myCurHp = bot:GetHealth() or 999
			if (myHpPct < 0.28 or myCurHp < 400) and J.GetHP(rosh) > 0.05 then
				if higherTanker then
					bot:SetTarget(rosh)
				else
					bot:SetTarget(nil)
				end
				-- Exit >=1180u past pit mouth (completely beyond Roshan's ~850u leash so Roshan never chases & kills a peeling hero!)
				local safeOutLoc = J.VectorTowards(rLoc, pitWatchLoc, 1180)
				if GetUnitToLocationDistance(bot, safeOutLoc) > 140 then
					bot:Action_MoveToLocation(safeOutLoc)
				end
				return
			end
			if not higherTanker then
				-- We have the highest current HP in the pit -> cancel any step-back and tank Roshan steadily!
				fRoshStepBackUntil = 0
			else
				if now >= fRoshStepBackUntil and IsBeingAttackedByRoshan(rosh, now) then
					fRoshStepBackUntil = now + RandomFloat(1.4, 2.1)
					fRoshAggroSince = 0
				end
				if now < fRoshStepBackUntil then
					-- Keep bot:SetTarget(rosh) so illusions/dominated units keep attacking Roshan while real hero steps back!
					bot:SetTarget(rosh)
					local stepBackLoc = J.VectorTowards(rLoc, pitWatchLoc, 340)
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
		local alliesNearPit = J.GetAlliesNearLoc(roshLoc, 1100) or {}
		local roshDamaged = J.GetHP(rosh) < 0.98
		-- Synchronize pit entry on untouched Roshan: wait briefly at pit mouth if Pos 1 carry is approaching <=5500u
		-- OR ANY core (Pos 1-3) is approaching/refilling, unless >=3 heroes at pit can cleanly kill alone without Pos 1!
		if not dec.isSolo and not roshDamaged then
			local approachingCore, approachingPos1 = false, false
			for i = 1, 5 do
				local m = GetTeamMember(i)
				if m ~= nil and not m:IsNull() and m:IsAlive() and not m:IsIllusion() and J.GetPosition(m) <= 3 then
					local dm = GetUnitToLocationDistance(m, roshLoc)
					local mHp = J.GetHP(m)
					local healingAtFtn = (mHp < 0.45 and m.DistanceFromFountain ~= nil and m:DistanceFromFountain() <= 2400)
					if J.GetPosition(m) == 1 and dm > 950 and dm <= 5500 and mHp >= 0.45 then
						approachingPos1 = true
					end
					if (dm > 1100 and dm <= 9500 and mHp >= 0.45) or healingAtFtn then
						approachingCore = true
					end
				end
			end
			local pitEval = (#alliesNearPit >= 2 and Strategy.EvaluateRoshanSquadCanKill ~= nil)
				and Strategy.EvaluateRoshanSquadCanKill(alliesNearPit, now, J.IsModeTurbo(), false) or nil
			local canSoloGroup = (pitEval ~= nil and pitEval.canKill and (pitEval.killSec or 99) <= 42.0)
			local pitReady = (not approachingPos1) and ((#alliesNearPit >= 3 and (not approachingCore or canSoloGroup))
				or (#alliesNearPit >= 2 and not approachingCore and canSoloGroup))
			if not pitReady and (approachingPos1 or approachingCore or #alliesNearPit < 2) then
				if GetUnitToLocationDistance(bot, pitWatchLoc) > 220 then
					bot:Action_MoveToLocation(pitWatchLoc)
				end
				return
			end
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
