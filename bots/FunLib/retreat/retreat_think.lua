-- ============================================================================
-- FunLib/retreat/retreat_think.lua
-- Faithful 100%-Lua port of Valve Patch 7.42 CDOTA_BotMode_Retreat::Think
-- (Retreat_v4 @ 0x182bee1d0) & GetTargetLocation (Retreat_v14 @ 0x182bdbe50),
-- plus danger-avoiding candidate-angle escape pathing and LOS/tree juking.
-- Runs cleanly across ALL 128 heroes with zero C++ fallback.
-- ============================================================================

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local RetreatThreat = require(GetScriptDirectory()..'/FunLib/retreat/retreat_threat')

local M = {}

local TOWER_SLOTS = {
	TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3,
	TOWER_MID_1, TOWER_MID_2, TOWER_MID_3,
	TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3,
	TOWER_BASE_1, TOWER_BASE_2,
}

local HEAL_ITEMS = {
	item_mekansm          = { needCharge = false },
	item_guardian_greaves = { needCharge = false },
	item_flask            = { needCharge = false },
	item_urn_of_shadows   = { needCharge = true },
	item_spirit_vessel    = { needCharge = true },
	item_holy_locket      = { needCharge = true },
}

local ACTIVE_HEAL_AURA_MODIFIERS = {
	'modifier_voodoo_restoration_aura',
	'modifier_voodoo_restoration_heal',
	'modifier_enchantress_natures_attendants',
	'modifier_juggernaut_healing_ward_heal',
}

local RECEIVING_HEAL_MODIFIERS = {
	'modifier_flask_healing',
	'modifier_item_urn_heal',
	'modifier_item_spirit_vessel_heal',
	'modifier_juggernaut_healing_ward_heal',
	'modifier_voodoo_restoration_heal',
	'modifier_enchantress_natures_attendants',
	'modifier_warlock_shadow_word',
}

local HEAL_HERO_ABILITIES = {
	npc_dota_hero_necrolyte    = { ability = 'necrolyte_death_pulse',           minMana = 110 },
	npc_dota_hero_witch_doctor = { ability = 'witch_doctor_voodoo_restoration', minMana = 70  },
	npc_dota_hero_wisp         = { ability = 'wisp_tether',                     minMana = 50  },
	npc_dota_hero_dazzle       = { ability = 'dazzle_shadow_wave',              minMana = 90  },
	npc_dota_hero_oracle       = { ability = 'oracle_purifying_flames',         minMana = 90  },
	npc_dota_hero_omniknight   = { ability = 'omniknight_purification',         minMana = 110 },
	npc_dota_hero_warlock      = { ability = 'warlock_shadow_word',             minMana = 120 },
	npc_dota_hero_abaddon      = { ability = 'abaddon_death_coil',              minMana = 60  },
	npc_dota_hero_chen         = { ability = 'chen_hand_of_god',                minMana = 200 },
}

-- Precomputed unit-circle rotations for candidate escape rays (zero trig in hot loop)
local function BuildAngleTable(degrees)
	local out = {}
	for i = 1, #degrees do
		local deg = degrees[i]
		local rad = deg * math.pi / 180.0
		out[i] = { deg = deg, cos = math.cos(rad), sin = math.sin(rad) }
	end
	return out
end

local PRIMARY_ANGLES = BuildAngleTable({ 0, 28, -28, 56, -56, 85, -85 })
local FLANKED_ANGLES = BuildAngleTable({ 115, -115 })
local FALLBACK_ANGLES = BuildAngleTable({ 115, -115, 150, -150, 180 })

local ENEMY_TOWER_DANGER_RADIUS = 860.0

-- ============================================================================
-- Pure 2D Geometry Helpers
-- ============================================================================
local function Dist2D(a, b)
	if a == nil or b == nil then return 99999 end
	local dx = a.x - b.x
	local dy = a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

local function Clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- Returns distance from point P to segment AB and projection parameter t in [0, 1]
local function PointToSegment2D(px, py, ax, ay, bx, by)
	local abx = bx - ax
	local aby = by - ay
	local lenSq = abx * abx + aby * aby
	if lenSq <= 1e-6 then
		local dx = px - ax
		local dy = py - ay
		return math.sqrt(dx * dx + dy * dy), 0.0
	end
	local t = ((px - ax) * abx + (py - ay) * aby) / lenSq
	if t < 0.0 then
		t = 0.0
	elseif t > 1.0 then
		t = 1.0
	end
	local cx = ax + t * abx
	local cy = ay + t * aby
	local dx = px - cx
	local dy = py - cy
	return math.sqrt(dx * dx + dy * dy), t
end

local function EnsureState(state)
	if state == nil then return {} end
	if state.tHealIgnoreUntil == nil then
		state.tHealIgnoreUntil = {}
	end
	return state
end

-- ============================================================================
-- Mode Lifecycle (mirrors Retreat_v2 OnStart / Retreat_v3 OnEnd)
-- ============================================================================
function M.OnStart(bot, state)
	if state == nil then return end
	state.vEscapeDirX = nil
	state.vEscapeDirY = nil
	state.fEscapeDirTime = -90
	state.vLastEscapeTarget = nil
	state.fLastMoveOrderTime = -90
	state.hHealRegroupId = nil
	state.fHealRegroupStart = -90
	state.fHealRegroupStartHP = 0
end

function M.OnEnd(bot, state)
	if state == nil then return end
	state.vEscapeDirX = nil
	state.vEscapeDirY = nil
	state.fEscapeDirTime = -90
	state.vLastEscapeTarget = nil
	state.fLastMoveOrderTime = -90
	state.hHealRegroupId = nil
	state.fHealRegroupStart = -90
	state.fHealRegroupStartHP = 0
end

-- ============================================================================
-- 1. Fountain Logic (mirrors CDOTA_BotMode_Retreat::Think @ 0x182bee1d0)
-- ============================================================================
local function HandleFountain(bot, state, fountain, distFountain, Threat)
	local now = DotaTime()
	local gems = {}
	for slot = 0, 8 do
		local it = bot:GetItemInSlot(slot)
		if it ~= nil and not it:IsNull() and it:GetName() == 'item_gem' then
			gems[#gems + 1] = it
		end
	end

	-- Mirror Retreat_v4: drop duplicate Gems (>=2) or drop unneeded single Gem
	-- when offensive power >= 0.5 and no enemy hero has invisibility threat.
	if #gems > 0 and (now - (state.fLastGemDropTime or -90)) >= 1.5 then
		local shouldDrop = false
		if #gems >= 2 then
			shouldDrop = true
		elseif #gems == 1 then
			local offPower = (bot.GetOffensivePower and bot:GetOffensivePower()) or 0
			if offPower >= 0.5 and not Threat.HasEnemyInvisThreat() then
				shouldDrop = true
			end
		end
		if shouldDrop then
			state.fLastGemDropTime = now
			bot:Action_DropItem(gems[#gems], fountain)
			return
		end
	end

	-- Move cleanly into fountain center (>220u or outside regen aura) to heal to full (>=90% HP & >=80% MP)
	if distFountain > 220 or not bot:HasModifier('modifier_fountain_aura_buff') then
		if (now - (state.fLastMoveOrderTime or -90)) >= 0.25 or bot:GetCurrentActionType() ~= BOT_ACTION_TYPE_MOVE_TO then
			state.fLastMoveOrderTime = now
			state.vLastEscapeTarget = fountain
			bot:Action_MoveToLocation(fountain)
		end
	end
end

-- ============================================================================
-- 2. Low-Urgency Safe Healing Aura / Ally Search
--    Mirrors Retreat_v14 (0x182bdbe50) + Retreat_FindSafeSpot (0x182bdf750)
-- ============================================================================
local function IsReceivingActiveHeal(bot)
	for i = 1, #RECEIVING_HEAL_MODIFIERS do
		if bot:HasModifier(RECEIVING_HEAL_MODIFIERS[i]) then
			return true
		end
	end
	return false
end

local function AllyHasActiveHealAura(ally)
	for i = 1, #ACTIVE_HEAL_AURA_MODIFIERS do
		if ally:HasModifier(ACTIVE_HEAL_AURA_MODIFIERS[i]) then
			return true
		end
	end
	return false
end

local function AllyHasReadyHealTool(ally)
	-- Check active inventory slots 0..5 for ready Mek / Greaves / Flask / Urn / Vessel / Locket
	for slot = 0, 5 do
		local it = ally:GetItemInSlot(slot)
		if it ~= nil and not it:IsNull() then
			local spec = HEAL_ITEMS[it:GetName()]
			if spec ~= nil and (it:GetCooldownTimeRemaining() or 99) <= 2.0 then
				if (not spec.needCharge) or ((it:GetCurrentCharges() or 0) > 0) then
					return true
				end
			end
		end
	end

	-- Check known healer hero abilities (ready or <=3s CD with enough mana)
	local hSpec = HEAL_HERO_ABILITIES[ally:GetUnitName() or '']
	if hSpec ~= nil and (ally:GetMana() or 0) >= hSpec.minMana then
		local ab = ally.GetAbilityByName and ally:GetAbilityByName(hSpec.ability) or nil
		if ab ~= nil and not ab:IsNull() and ab:IsTrained() and (ab:GetCooldownTimeRemaining() or 99) <= 3.0 then
			return true
		end
	end

	return false
end

-- Backwards-compatible exported helper
function M.FindNearbyHealingAlly(bot, botLoc)
	if bot == nil or bot:IsNull() or botLoc == nil then return nil end
	local bestAlly = nil
	local bestDist = 2600
	for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if J.IsValidHero(ally) and ally ~= bot and not ally:IsIllusion() then
			local aLoc = ally:GetLocation()
			if aLoc ~= nil then
				local d = Dist2D(botLoc, aLoc)
				if d < bestDist and d > 220 then
					if (AllyHasActiveHealAura(ally) or AllyHasReadyHealTool(ally))
					and #J.GetEnemiesNearLoc(aLoc, 1400) == 0 then
						bestDist = d
						bestAlly = ally
					end
				end
			end
		end
	end
	return bestAlly
end

-- Full Retreat_FindSafeSpot implementation: checks active healing wards/auras first,
-- then safe nearby allies with ready heal items/abilities, with anti-stall tracking.
function M.FindNearbyHealingSpot(bot, botLoc, distFountain, state)
	local now = DotaTime()
	local maxDist = math.min(2600, distFountain - 400)
	local bestLoc = nil
	local bestDist = maxDist
	local bestIsAura = false
	local bestId = nil

	if maxDist <= 300 then
		return nil, false, nil
	end

	-- Priority A: Active Juggernaut Healing Ward in safe area (highest priority)
	for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIED_OTHER) or {}) do
		if J.IsValid(unit) and unit:GetUnitName() == 'npc_dota_juggernaut_healing_ward' then
			local uLoc = unit:GetLocation()
			if uLoc ~= nil then
				local d = Dist2D(botLoc, uLoc)
				if d < bestDist then
					local midLoc = Vector((botLoc.x + uLoc.x) * 0.5, (botLoc.y + uLoc.y) * 0.5, botLoc.z)
					if #J.GetEnemiesNearLoc(uLoc, 1400) == 0 and #J.GetEnemiesNearLoc(midLoc, 900) == 0 then
						bestDist = d
						bestLoc = uLoc
						bestIsAura = true
						bestId = 'healing_ward'
					end
				end
			end
		end
	end

	if bestLoc ~= nil then
		return bestLoc, bestIsAura, bestId
	end

	-- Priority B: Allied heroes emitting active healing auras OR holding ready healing items/spells
	for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if J.IsValidHero(ally) and ally ~= bot and not ally:IsIllusion() then
			local aLoc = ally:GetLocation()
			local allyId = ally:GetPlayerID()
			local ignoredUntil = (allyId ~= nil and state.tHealIgnoreUntil[allyId]) or -90
			if aLoc ~= nil and now >= ignoredUntil then
				local d = Dist2D(botLoc, aLoc)
				if d < maxDist then
					local isAura = AllyHasActiveHealAura(ally)
					local hasTool = isAura or AllyHasReadyHealTool(ally)
					if hasTool and ((isAura and not bestIsAura) or (isAura == bestIsAura and d < bestDist)) then
						local midLoc = Vector((botLoc.x + aLoc.x) * 0.5, (botLoc.y + aLoc.y) * 0.5, botLoc.z)
						if #J.GetEnemiesNearLoc(aLoc, 1400) == 0 and #J.GetEnemiesNearLoc(midLoc, 900) == 0 then
							bestDist = d
							bestLoc = aLoc
							bestIsAura = isAura
							bestId = allyId
						end
					end
				end
			end
		end
	end

	-- Anti-stall / anti-oscillation guard for manual-heal allies (e.g., human teammate who doesn't cast heal)
	if bestLoc ~= nil and not bestIsAura and bestId ~= nil then
		if bestDist <= 340 then
			if state.hHealRegroupId ~= bestId then
				state.hHealRegroupId = bestId
				state.fHealRegroupStart = now
				state.fHealRegroupStartHP = bot:GetHealth() or 0
			else
				local curHP = bot:GetHealth() or 0
				if curHP > (state.fHealRegroupStartHP or 0) + 40 or IsReceivingActiveHeal(bot) then
					-- Actively receiving healing -> refresh timer
					state.fHealRegroupStart = now
					state.fHealRegroupStartHP = curHP
				elseif (now - (state.fHealRegroupStart or now)) > 2.5 then
					-- Ally did not heal us within 2.5s -> ignore for 12s and continue to tower/fountain
					state.tHealIgnoreUntil[bestId] = now + 12.0
					state.hHealRegroupId = nil
					return nil, false, nil
				end
			end
		elseif state.hHealRegroupId == bestId then
			state.hHealRegroupId = nil
		end
	else
		state.hHealRegroupId = nil
	end

	return bestLoc, bestIsAura, bestId
end

-- ============================================================================
-- 3. Threat & Building Scanners (safe against nil/human units and fog)
-- ============================================================================
local function CollectVisibleEnemyHeroes(botLoc, radius)
	local threats = {}
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
		if J.IsValidHero(enemy) then
			local eLoc = enemy:GetLocation()
			if eLoc ~= nil then
				local d = Dist2D(botLoc, eLoc)
				if d <= radius then
					local isIllu = J.IsSuspiciousIllusion(enemy) and not enemy:HasModifier('modifier_arc_warden_tempest_double')
					threats[#threats + 1] = {
						unit = enemy,
						loc = eLoc,
						dist = d,
						weight = isIllu and 0.35 or 1.0,
					}
				end
			end
		end
	end
	return threats
end

local function CollectEnemyTowers(botLoc, radius)
	local enemyTeam = GetOpposingTeam()
	local towers = {}
	for i = 1, #TOWER_SLOTS do
		local tw = GetTower(enemyTeam, TOWER_SLOTS[i])
		if J.IsValidBuilding(tw) then
			local twLoc = tw:GetLocation()
			if twLoc ~= nil then
				local d = Dist2D(botLoc, twLoc)
				if d <= radius then
					towers[#towers + 1] = {
						unit = tw,
						loc = twLoc,
						dist = d,
					}
				end
			end
		end
	end
	return towers
end

local function CollectHealthyAllies(bot, botLoc, fountain, distFountain, radius)
	local allies = {}
	for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if J.IsValidHero(ally) and ally ~= bot and not ally:IsIllusion() and J.GetHP(ally) >= 0.35 then
			local aLoc = ally:GetLocation()
			if aLoc ~= nil then
				local d = Dist2D(botLoc, aLoc)
				if d <= radius and d > 150 then
					local aDistFountain = Dist2D(aLoc, fountain)
					-- Only bias escape toward allies that are either closer to fountain or not heavily outnumbered
					if aDistFountain <= distFountain + 400 or #J.GetEnemiesNearLoc(aLoc, 900) <= 1 then
						allies[#allies + 1] = {
							loc = aLoc,
							dist = d,
						}
					end
				end
			end
		end
	end
	return allies
end

-- Mirrors Retreat_SafeBuilding (0x182bb4aa0) adapted to 7.42 allied towers:
-- Finds the safest living allied tower within 2000u that isn't being dived past.
function M.FindSafeAlliedTower(bot, botLoc, fountain, distFountain)
	local myTeam = GetTeam()
	local bestTower = nil
	local bestSafeSpot = nil
	local bestScore = 999999
	local bestEnemiesNear = 0

	-- Scan all visible enemy heroes (even >1400u from bot) so enemies already camping behind our tower are caught!
	local allEnemyLocs = {}
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
		if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
			local eLoc = enemy:GetLocation()
			if eLoc ~= nil then
				allEnemyLocs[#allEnemyLocs + 1] = eLoc
			end
		end
	end

	for i = 1, #TOWER_SLOTS do
		local tw = GetTower(myTeam, TOWER_SLOTS[i])
		if J.IsValidBuilding(tw) then
			local twLoc = tw:GetLocation()
			if twLoc ~= nil then
				local dBotTw = Dist2D(botLoc, twLoc)
				local twDistFountain = Dist2D(twLoc, fountain)
				-- Within 2000u and generally toward our side (never run deeper into enemy territory)
				if dBotTw <= 2000 and twDistFountain <= distFountain + 350 then
					local enemiesNearTower = 0
					local enemyDivingPast = false
					for eIdx = 1, #allEnemyLocs do
						local eLoc = allEnemyLocs[eIdx]
						local dETw = Dist2D(eLoc, twLoc)
						if dETw <= 1050 then
							enemiesNearTower = enemiesNearTower + 1
						end
						if dETw <= 1200 and Dist2D(eLoc, fountain) < twDistFountain + 250 then
							enemyDivingPast = true
							break
						end
					end

					local towerDying = (J.GetHP(tw) < 0.12 and enemiesNearTower >= 1)
					if not enemyDivingPast and not towerDying and enemiesNearTower < 2 then
						-- Stand behind the allied tower (260u toward fountain)
						local safeSpot = J.VectorTowards(twLoc, fountain, 260)
						if not IsLocationPassable(safeSpot) then
							safeSpot = twLoc
						end
						-- Score prefers closer safe tower + fountain-ward progress + zero enemies near tower
						local score = dBotTw + enemiesNearTower * 600 + (twDistFountain - distFountain) * 0.25
						if score < bestScore then
							bestScore = score
							bestTower = tw
							bestSafeSpot = safeSpot
							bestEnemiesNear = enemiesNearTower
						end
					end
				end
			end
		end
	end

	return bestTower, bestSafeSpot, bestEnemiesNear
end

-- ============================================================================
-- 4. GetTargetLocation (faithful Lua port of Retreat_v14 @ 0x182bdbe50)
-- ============================================================================
function M.GetTargetLocation(bot, state, deps, botLoc, fountain, distFountain, visibleEnemies)
	local Strat = (deps and deps.Strategy) or Strategy
	local curDesire = bot:GetActiveModeDesire() or 0
	local botHP = J.GetHP(bot)
	local botMP = J.GetMP(bot)
	local botName = bot:GetUnitName() or ''

	-- Step 1 (Retreat_v14): Low-urgency safe healing aura / ally regroup
	-- Condition: desire <= 0.5, no visible enemy heroes nearby, HP < 50%
	if curDesire <= 0.5 and #visibleEnemies == 0 and botHP < 0.50 and distFountain > 1400 then
		local healLoc, isAura = M.FindNearbyHealingSpot(bot, botLoc, distFountain, state)
		if healLoc ~= nil then
			return healLoc, (isAura and 'heal_aura' or 'heal_ally'), nil
		end
	end

	-- Step 2 (Retreat_v14 + Retreat_SafeBuilding): Safe allied tower refuge in lane/midgame
	local safeTower, safeTowerSpot, enemiesNearTower = nil, nil, 0
	if distFountain > 1800 then
		safeTower, safeTowerSpot, enemiesNearTower = M.FindSafeAlliedTower(bot, botLoc, fountain, distFountain)
	end

	if safeTower ~= nil and safeTowerSpot ~= nil and distFountain > 1800 then
		local distToSafeSpot = Dist2D(botLoc, safeTowerSpot)
		local maxHP = math.max(1, bot:GetMaxHealth() or 1)
		local hpAfter5s = botHP + ((bot:GetHealthRegen() or 0) * 5.0 / maxHP)
		local bInLaning = J.IsInLaningPhase()
		local hasLaneSustain = bInLaning and (
			bot:HasModifier('modifier_tango_heal')
			or bot:HasModifier('modifier_flask_healing')
			or bot:HasModifier('modifier_bottle_regeneration')
			or J.HasItem(bot, 'item_flask')
			or J.HasItem(bot, 'item_tango')
			or J.HasItem(bot, 'item_bottle')
			or (bot:GetCourierValue() or 0) >= 80
			or (botHP >= 0.17 and (bot:GetGold() or 0) >= 110 and GetItemStockCount('item_flask') >= 1)
		)
		local needsFountainRefill = (botHP < 0.18)
			or (botHP < 0.25 and not hasLaneSustain)
			or (not bInLaning and botHP < 0.36)
			or (bInLaning and botHP < 0.34 and not hasLaneSustain and hpAfter5s < 0.38)
			or (not bInLaning and botName ~= 'npc_dota_hero_huskar' and botMP < 0.30 and distFountain <= 4200)
			or (Strat ~= nil and Strat.ShouldDisbandLowHPPush ~= nil and Strat.ShouldDisbandLowHPPush(bot) and botHP < 0.65)
		local activeLocalPressure = (#visibleEnemies > 0)
			or bot:WasRecentlyDamagedByAnyHero(2.5)
			or bot:WasRecentlyDamagedByCreep(2.0)
			or bInLaning

		-- Pull behind a safe allied tower when pressured and NOT critically low / needing fountain heal.
		-- During laning with sustain (Salve/Tango/Bottle/courier), HOLD safely behind T1 instead of marching 10,000u to fountain!
		if not needsFountainRefill and activeLocalPressure and enemiesNearTower == 0 and (distToSafeSpot > 260 or bInLaning) then
			return safeTowerSpot, 'ally_tower', safeTowerSpot
		end
	end

	-- Step 3 (Retreat_v14 default): Retreat all the way to allied fountain
	-- Still pass safeTowerSpot so candidate pathing can hug our allied tower en route!
	return fountain, 'fountain', safeTowerSpot
end

-- ============================================================================
-- 5. Smart Escape Pathing & Anti-Suicide Candidate-Ray Scorer
-- ============================================================================
local function EvaluateCandidateAngles(
	angles, botLoc, dirX, dirY, stepDist, goalLoc, distGoal, fountain, distFountain,
	safeTowerSpot, visibleEnemies, enemyTowers, healthyAllies,
	closestEnemyLoc, closestEnemyHeight, treeLocs,
	prevDirX, prevDirY, hasPrevDir
)
	local bestPt = nil
	local bestScore = -1e12
	local bestDirX, bestDirY = dirX, dirY
	local hasHeightApi = (GetHeightLevel ~= nil)

	for i = 1, #angles do
		local a = angles[i]
		local rx = dirX * a.cos - dirY * a.sin
		local ry = dirX * a.sin + dirY * a.cos

		local probeDist = stepDist
		local pt = Vector(botLoc.x + rx * probeDist, botLoc.y + ry * probeDist, botLoc.z)
		if not IsLocationPassable(pt) then
			probeDist = math.min(380, stepDist * 0.6)
			pt = Vector(botLoc.x + rx * probeDist, botLoc.y + ry * probeDist, botLoc.z)
			if not IsLocationPassable(pt) then
				pt = nil
			end
		end

		if pt ~= nil then
			local mid = Vector((botLoc.x + pt.x) * 0.5, (botLoc.y + pt.y) * 0.5, botLoc.z)
			local midPassable = IsLocationPassable(mid)
			local score = 0.0

			-- Penalize rays blocked at midpoint by a cliff or solid tree wall
			if not midPassable then
				score = score - 450.0
			end

			-- 1) Progress toward retreat goal (+ fountain tie-break if goal is allied tower)
			local progress = distGoal - Dist2D(pt, goalLoc)
			score = score + progress * 1.0
			if goalLoc ~= fountain then
				score = score + (distFountain - Dist2D(pt, fountain)) * 0.20
			end

			-- 2) Distance away from visible enemy heroes + anti-cluster segment crossing penalty
			for eIdx = 1, #visibleEnemies do
				local e = visibleEnemies[eIdx]
				local eLoc = e.loc
				local dNow = e.dist
				local dPt = Dist2D(pt, eLoc)
				local proxW = RemapValClamped(dNow, 250.0, 1400.0, 1.35, 0.30) * e.weight
				score = score + (dPt - dNow) * proxW

				local segDist, t = PointToSegment2D(eLoc.x, eLoc.y, botLoc.x, botLoc.y, pt.x, pt.y)
				-- Only penalize crossing in front of / through an enemy (t > 0.05), never an enemy strictly behind us
				if t > 0.05 and segDist < 480.0 then
					score = score - (480.0 - segDist) * 2.5 * e.weight
					if segDist < 220.0 then
						score = score - 500.0 * e.weight
					end
				end
			end

			-- 3) Hard penalty for entering or cutting through any enemy tower attack range (<860u)
			for twIdx = 1, #enemyTowers do
				local tw = enemyTowers[twIdx]
				local twLoc = tw.loc
				local dNow = tw.dist
				local dPt = Dist2D(pt, twLoc)
				local segDist, t = PointToSegment2D(twLoc.x, twLoc.y, botLoc.x, botLoc.y, pt.x, pt.y)

				if dPt < ENEMY_TOWER_DANGER_RADIUS then
					if dNow < ENEMY_TOWER_DANGER_RADIUS then
						-- Already inside tower range: strongly prefer escaping outward
						score = score - (ENEMY_TOWER_DANGER_RADIUS - dPt) * 3.0
						if dPt < dNow then
							score = score - 1400.0
						end
					else
						-- Outside tower range: hard forbid stepping into enemy tower range
						score = score - 2200.0 - (ENEMY_TOWER_DANGER_RADIUS - dPt) * 3.0
					end
				elseif t > 0.05 and segDist < ENEMY_TOWER_DANGER_RADIUS then
					score = score - 1800.0 - (ENEMY_TOWER_DANGER_RADIUS - segDist) * 2.5
				end
			end

			-- 4) Bonus for stepping toward nearby safe allied tower or healthy allied hero cluster
			if safeTowerSpot ~= nil then
				local twStep = Dist2D(botLoc, safeTowerSpot) - Dist2D(pt, safeTowerSpot)
				score = score + Clamp(twStep * 0.45, -150.0, 320.0)
			end
			if #healthyAllies > 0 then
				local allyBonus = 0.0
				local maxAllies = math.min(#healthyAllies, 3)
				for aIdx = 1, maxAllies do
					local a = healthyAllies[aIdx]
					local stepTowardAlly = a.dist - Dist2D(pt, a.loc)
					if stepTowardAlly > 0 then
						allyBonus = allyBonus + stepTowardAlly * 0.22
					end
				end
				score = score + Clamp(allyBonus, 0.0, 220.0)
			end

			-- 5) Line-of-sight / Fog-break juke bonus (high-ground ramp or tree-line cover vs closest pursuer)
			if closestEnemyLoc ~= nil then
				if hasHeightApi and midPassable and closestEnemyHeight ~= nil then
					local ptHeight = GetHeightLevel(pt)
					if ptHeight ~= nil and ptHeight > closestEnemyHeight then
						score = score + 150.0
					end
				end
				if treeLocs ~= nil and #treeLocs > 0 then
					for tIdx = 1, #treeLocs do
						local tl = treeLocs[tIdx]
						local eTreeDist, eT = PointToSegment2D(tl.x, tl.y, closestEnemyLoc.x, closestEnemyLoc.y, pt.x, pt.y)
						if eT > 0.15 and eT < 0.90 and eTreeDist <= 125.0 then
							-- Ensure the tree is NOT directly blocking our own movement ray
							local bTreeDist, bT = PointToSegment2D(tl.x, tl.y, botLoc.x, botLoc.y, pt.x, pt.y)
							if bT <= 0.05 or bT >= 0.95 or bTreeDist > 90.0 then
								score = score + 180.0
								break
							end
						end
					end
				end
			end

			-- 6) Smooth heading-continuity bias to eliminate frame-to-frame left/right jitter on symmetric ties
			if hasPrevDir then
				local dotPrev = rx * prevDirX + ry * prevDirY
				score = score + dotPrev * 140.0
			end

			if score > bestScore then
				bestScore = score
				bestPt = pt
				bestDirX = rx
				bestDirY = ry
			end
		end
	end

	return bestPt, bestScore, bestDirX, bestDirY
end

function M.ComputeSafeEscapeLocation(bot, botLoc, goalLoc, fountain, safeTowerSpot, visibleEnemies, enemyTowers, state)
	local distGoal = Dist2D(botLoc, goalLoc)
	if distGoal <= 120 then
		return goalLoc
	end

	-- Fast path: zero immediate visible enemy heroes and zero nearby enemy towers -> let Dota navmesh route cleanly
	if #visibleEnemies == 0 and #enemyTowers == 0 then
		state.vEscapeDirX = nil
		state.vEscapeDirY = nil
		return goalLoc
	end

	local dirX = (goalLoc.x - botLoc.x) / distGoal
	local dirY = (goalLoc.y - botLoc.y) / distGoal
	local distFountain = Dist2D(botLoc, fountain)
	local stepDist = Clamp(distGoal, 320.0, 650.0)

	-- Identify closest visible pursuer and check whether an enemy hero directly blocks our forward retreat cone
	local closestEnemyLoc = nil
	local closestEnemyDist = 99999
	local forwardBlocked = false
	for i = 1, #visibleEnemies do
		local e = visibleEnemies[i]
		if e.dist < closestEnemyDist then
			closestEnemyDist = e.dist
			closestEnemyLoc = e.loc
		end
		if e.dist <= 650.0 and e.dist > 1.0 then
			local ex = (e.loc.x - botLoc.x) / e.dist
			local ey = (e.loc.y - botLoc.y) / e.dist
			if (ex * dirX + ey * dirY) > 0.35 then
				forwardBlocked = true
			end
		end
	end

	local closestEnemyHeight = nil
	local treeLocs = nil
	if closestEnemyLoc ~= nil and closestEnemyDist <= 1100.0 then
		if GetHeightLevel ~= nil then
			closestEnemyHeight = GetHeightLevel(closestEnemyLoc)
		end
		local trees = bot:GetNearbyTrees(650) or {}
		if #trees > 0 then
			treeLocs = {}
			local limit = math.min(#trees, 24)
			for i = 1, limit do
				local tl = GetTreeLocation(trees[i])
				if tl ~= nil then
					treeLocs[#treeLocs + 1] = tl
				end
			end
		end
	end

	local healthyAllies = CollectHealthyAllies(bot, botLoc, fountain, distFountain, 1600.0)

	local now = DotaTime()
	local hasPrevDir = (state.vEscapeDirX ~= nil and state.vEscapeDirY ~= nil and (now - (state.fEscapeDirTime or -90)) <= 1.2)
	local prevDirX = state.vEscapeDirX or dirX
	local prevDirY = state.vEscapeDirY or dirY

	local bestPt, bestScore, bestDirX, bestDirY = EvaluateCandidateAngles(
		PRIMARY_ANGLES, botLoc, dirX, dirY, stepDist, goalLoc, distGoal, fountain, distFountain,
		safeTowerSpot, visibleEnemies, enemyTowers, healthyAllies,
		closestEnemyLoc, closestEnemyHeight, treeLocs,
		prevDirX, prevDirY, hasPrevDir
	)

	-- If an enemy blocks forward retreat, also sample wider flanking angles (+/-115 deg)
	if forwardBlocked then
		local flankPt, flankScore, flankDirX, flankDirY = EvaluateCandidateAngles(
			FLANKED_ANGLES, botLoc, dirX, dirY, stepDist, goalLoc, distGoal, fountain, distFountain,
			safeTowerSpot, visibleEnemies, enemyTowers, healthyAllies,
			closestEnemyLoc, closestEnemyHeight, treeLocs,
			prevDirX, prevDirY, hasPrevDir
		)
		if flankPt ~= nil and flankScore > bestScore then
			bestPt, bestScore, bestDirX, bestDirY = flankPt, flankScore, flankDirX, flankDirY
		end
	end

	-- Cornered fallback: if every forward candidate failed passability, test back-out rays before falling back to navmesh
	if bestPt == nil then
		bestPt, bestScore, bestDirX, bestDirY = EvaluateCandidateAngles(
			FALLBACK_ANGLES, botLoc, dirX, dirY, stepDist, goalLoc, distGoal, fountain, distFountain,
			safeTowerSpot, visibleEnemies, enemyTowers, healthyAllies,
			closestEnemyLoc, closestEnemyHeight, treeLocs,
			prevDirX, prevDirY, hasPrevDir
		)
	end

	if bestPt == nil then
		return goalLoc
	end

	state.vEscapeDirX = bestDirX
	state.vEscapeDirY = bestDirY
	state.fEscapeDirTime = now
	return bestPt
end

-- ============================================================================
-- 6. Main Retreat::Think Entry Point (100% Lua, ALL 128 heroes)
-- ============================================================================
function M.Think(bot, state, deps)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsChanneling() or J.CanNotUseActionExceptQueue(bot) then
		return
	end

	state = EnsureState(state)
	local Threat = (deps and deps.RetreatThreat) or RetreatThreat
	local fountain = J.GetTeamFountain()
	if fountain == nil then return end

	local botLoc = bot:GetLocation()
	if botLoc == nil then return end

	local distFountain = Dist2D(botLoc, fountain)

	-- 1. Inside Fountain (mirrors CDOTA_BotMode_Retreat::Think @ 0x182bee1d0)
	if bot:HasModifier('modifier_fountain_aura_buff') or distFountain <= 600 then
		state.vEscapeDirX = nil
		state.vEscapeDirY = nil
		HandleFountain(bot, state, fountain, distFountain, Threat)
		return
	end

	-- 1.5. Perpendicular sidestep out of directional line/circle AoE killzones (Macropyre / Death Ward)
	--      instead of walking straight down the entire 1450u flame axis toward Fountain!
	local hazardSide = Strategy.GetLineHazardSidestepLocation and Strategy.GetLineHazardSidestepLocation(bot) or nil
	if hazardSide ~= nil then
		bot:Action_MoveToLocation(hazardSide)
		return
	end

	-- 2. Gather immediate threats (visible enemy heroes <=1400u, living enemy towers <=1650u)
	local visibleEnemies = CollectVisibleEnemyHeroes(botLoc, 1400.0)
	local enemyTowers = CollectEnemyTowers(botLoc, 1650.0)

	-- 3. Select retreat destination (mirrors Retreat_v14 GetTargetLocation)
	local goalLoc, reason, safeTowerSpot = M.GetTargetLocation(bot, state, deps, botLoc, fountain, distFountain, visibleEnemies)
	if goalLoc == nil then
		goalLoc = fountain
	end

	-- If standing right next to a safe healing ally/aura OR safe laning tower with zero nearby threats, wait calmly to heal
	if (reason == 'heal_aura' or reason == 'heal_ally' or (reason == 'ally_tower' and J.IsInLaningPhase()))
	and #visibleEnemies == 0 and #enemyTowers == 0 then
		if Dist2D(botLoc, goalLoc) <= 260 then
			return
		end
	end

	-- 4. Compute smart danger-avoiding escape target
	local moveTarget = M.ComputeSafeEscapeLocation(
		bot, botLoc, goalLoc, fountain, safeTowerSpot, visibleEnemies, enemyTowers, state
	)
	if moveTarget == nil then
		moveTarget = goalLoc
	end

	-- 5. Smooth movement throttle (avoid spamming redundant move orders while reacting immediately to target shifts)
	local now = DotaTime()
	local needOrder = (state.vLastEscapeTarget == nil)
		or (bot:GetCurrentActionType() ~= BOT_ACTION_TYPE_MOVE_TO)
		or ((now - (state.fLastMoveOrderTime or -90)) >= 0.16)
		or (Dist2D(moveTarget, state.vLastEscapeTarget) > 180.0)
		or (Dist2D(botLoc, state.vLastEscapeTarget) < 240.0)

	if needOrder then
		state.vLastEscapeTarget = moveTarget
		state.fLastMoveOrderTime = now
		bot:Action_MoveToLocation(moveTarget)
	end
end

return M
