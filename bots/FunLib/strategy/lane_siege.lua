-- ============================================================================
-- strategy/lane_siege.lua
-- Lane tier, razed state, tower tanking, and push timeline.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 3. Lane Tier, Razed-Lane Check & Push Timeline (14m T1 / 20m T2; Turbo 10m/14m)
	-- ============================================================================
	function S.GetLaneTier(lane)
		local enemyTeam = GetOpposingTeam()
		local tSlots = common.LANE_TOWER_SLOTS[lane] or common.LANE_TOWER_SLOTS[LANE_MID]
		local rSlots = common.LANE_RAX_SLOTS[lane] or common.LANE_RAX_SLOTS[LANE_MID]
		if GetTower(enemyTeam, tSlots[1]) ~= nil then return 1 end
		if GetTower(enemyTeam, tSlots[2]) ~= nil then return 2 end
		if GetTower(enemyTeam, tSlots[3]) ~= nil
		or GetBarracks(enemyTeam, rSlots[1]) ~= nil
		or GetBarracks(enemyTeam, rSlots[2]) ~= nil then
			return 3
		end
		return 4
	end

	function S.IsLaneRazed(lane)
		return S.GetLaneTier(lane) >= 4
	end

	function S.AreAllLanesRazed()
		return S.IsLaneRazed(LANE_TOP) and S.IsLaneRazed(LANE_MID) and S.IsLaneRazed(LANE_BOT)
	end

	-- Canonical SSOT High-Ground / Barracks-Line Boundary (Invariant I-3):
	-- Returns true if `pos` crosses past the enemy Barracks Line into the enemy base interior / T4s.
	--   * `allowLane` (optional): passed ONLY by push/think while actively sieging that lane's T3/Barracks.
	--   * `allowOnWipe` (optional): permit diving past Barracks Line when all 5 enemies are dead.
	--   * For all hero-chase / combat / roam / blink calls (`allowLane == nil`), blocks both the inner base
	--     floor (<1750u, covering dead Mid T3/Rax) AND the interior plaza behind any standing T3 tower (<=2300u).
	function S.IsPastEnemyBarracksLine(pos, allowLane, allowOnWipe)
		if pos == nil or S.AreAllLanesRazed() then return false end
		if allowOnWipe and J.GetNumOfAliveHeroes(true) == 0 then return false end
		local enemyTeam = GetOpposingTeam()
		local enAnc = GetAncient(enemyTeam)
		if enAnc == nil then return false end
		local ancLoc = enAnc:GetLocation()
		local dAnc = J.GetDistance(pos, ancLoc)
		if dAnc < 1320 then return true end
		local t4a = GetTower(enemyTeam, TOWER_BASE_1)
		local t4b = GetTower(enemyTeam, TOWER_BASE_2)
		if (t4a ~= nil and t4a:IsAlive() and GetUnitToLocationDistance(t4a, pos) <= 860)
		or (t4b ~= nil and t4b:IsAlive() and GetUnitToLocationDistance(t4b, pos) <= 860) then
			return true
		end
		if allowLane ~= nil and not S.IsLaneRazed(allowLane) then
			local rSlots = common.LANE_RAX_SLOTS[allowLane] or common.LANE_RAX_SLOTS[LANE_MID]
			local b1 = GetBarracks(enemyTeam, rSlots[1])
			local b2 = GetBarracks(enemyTeam, rSlots[2])
			local minRaxD = math.huge
			if b1 ~= nil and b1:IsAlive() then minRaxD = math.min(minRaxD, GetUnitToUnitDistance(b1, enAnc)) end
			if b2 ~= nil and b2:IsAlive() then minRaxD = math.min(minRaxD, GetUnitToUnitDistance(b2, enAnc)) end
			local floorD = (minRaxD < math.huge) and math.max(1220, minRaxD - 110) or ((allowLane == LANE_MID) and 1380 or 1680)
			return dAnc < floorD
		end
		if dAnc < 1750 then return true end
		if dAnc < 2900 then
			for _, t3Slot in ipairs({ TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
				local tw = GetTower(enemyTeam, t3Slot)
				if tw ~= nil and tw:IsAlive() then
					local twLoc = tw:GetLocation()
					if J.GetDistance(pos, twLoc) <= 2300 and dAnc < J.GetDistance(twLoc, ancLoc) - 120 then
						return true
					end
				end
			end
		end
		return false
	end

	-- Dynamic safe lane farming boundary anchored to our furthest standing allied tower on `lane`.
	-- Example: if Radiant Bot T1 fell, safe lane farming stops ~1450u past Bot T2 (~40% of lane),
	-- NOT at half-map — regardless of whether ahead or behind. Allied jungle remains safe in fog.
	function S.IsLaneLocationSafeToFarm(lane, loc)
		if loc == nil then return false end
		S.UpdateTracker()
		if S.IsBaseLockdownBlocked and S.IsBaseLockdownBlocked(GetBot(), loc) then
			return false
		end
		local myTeam = GetTeam()
		local ourAncient = GetAncient(myTeam)
		if ourAncient == nil then return true end
		local ourAncLoc = ourAncient:GetLocation()
		-- SSOT River-Diagonal map side (control_zone.lua `x + y >= 0`): Euclidean Ancient distance
		-- misclassifies Top-Left Dire Jungle (-5323, 6218) & Bot-Right Radiant Jungle as "our half"!
		local ctrlFarm = S.GetLocationControlInfo and S.GetLocationControlInfo(loc) or nil
		local isEnemyHalf = (ctrlFarm ~= nil) and (ctrlFarm.isEnemySide == true) or false

		-- Map-awareness override: if >=4 enemies are dead OR visibly showing far away (>=4500u), lane is safe.
		-- CRITICAL (Defect C): when BEHIND on enemy half, alive enemies elsewhere still have TP scrolls —
		-- require >=3 DEAD enemies (not merely visible elsewhere!) before overriding enemy-half lane safety!
		local safeEnemies, deadEnemies = 0, 0
		for _, enemy in pairs(State.enemies) do
			if not enemy.alive then
				safeEnemies = safeEnemies + 1
				deadEnemies = deadEnemies + 1
			elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 6.5 then
				if J.GetDistance(enemy.lastLoc, loc) >= 4500 then
					safeEnemies = safeEnemies + 1
				end
			end
		end
		local teamLeadSafe = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		if safeEnemies >= 4 and (not isEnemyHalf or deadEnemies >= 3 or teamLeadSafe >= 2500) then
			return true
		end

		local tSlots = common.LANE_TOWER_SLOTS[lane] or common.LANE_TOWER_SLOTS[LANE_MID]
		local anchorLoc = ourAncLoc
		local safeBeyond = 2600
		local t1 = GetTower(myTeam, tSlots[1])
		local t2 = GetTower(myTeam, tSlots[2])
		local t3 = GetTower(myTeam, tSlots[3])

		if t1 ~= nil and t1:IsAlive() then
			anchorLoc = t1:GetLocation()
			safeBeyond = 1350 -- up to river / half-map while T1 stands
		elseif t2 ~= nil and t2:IsAlive() then
			anchorLoc = t2:GetLocation()
			safeBeyond = 1450 -- T1 fell -> safe lane line shrinks back to ~40% of lane
		elseif t3 ~= nil and t3:IsAlive() then
			anchorLoc = t3:GetLocation()
			safeBeyond = 1250 -- T1 & T2 fell -> safe only just outside HG ramp
		end

		local anchorDist = J.GetDistance(anchorLoc, ourAncLoc)
		local locDist = J.GetDistance(loc, ourAncLoc)
		local distToAnchor = J.GetDistance(loc, anchorLoc)
		return (locDist <= anchorDist + safeBeyond) and (distToAnchor <= safeBeyond + 1100)
	end

	-- Exact Dota 2 tower-tanking rule: returns true if it is safe for `bot` to attack `tower`
	-- without drawing tower aggro:
	--   1. The tower's CURRENT live attack target is another alive allied unit (any creep/summon >50 HP,
	--      or another allied hero >25% HP — e.g. a tanky core/human player already tanking the tower!).
	--   2. OR at least 1 alive allied melee/flagbearer/melee-summon creep (>50 HP) is under the tower
	--      (<= 740u) either right at the tower melee ring (<= 420u) or closer/alongside `bot` (<= botDist + 90u).
	--   3. OR allied lane creeps (>50 HP) are inside tower range closer than `bot` (>=1 for ranged bots, >=2 for melee).
	function S.HasAlliedMeleeCreepTankingTower(bot, tower)
		if bot == nil or bot:IsNull() or tower == nil or tower:IsNull() or not tower:IsAlive() then
			return false
		end
		local ourTeam = bot:GetTeam()

		-- 1) Live tower aggro lock: Dota 2 towers will NOT switch aggro while their current target lives
		--    (unless `bot` right-clicks an enemy hero).
		local twTarget = tower:GetAttackTarget()
		if twTarget ~= nil and not twTarget:IsNull() and twTarget:IsAlive() and twTarget ~= bot and twTarget:GetTeam() == ourTeam then
			if twTarget:IsHero() then
				if J.GetHP(twTarget) > 0.25 then
					return true
				end
			elseif twTarget:GetHealth() > 50 then
				return true
			end
		end

		-- 2) Creep/summon tanking envelope under tower (<= 740u)
		local botDistToTower = GetUnitToUnitDistance(bot, tower)
		local botAttackRange = (bot:GetAttackRange() or 150) + (bot:GetBoundingRadius() or 24)
		local isRangedBot = botAttackRange > 320
		local closerLaneCreeps = 0

		local creeps = GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}
		for _, c in pairs(creeps) do
			if c ~= nil and not c:IsNull() and c:IsAlive() and c:GetHealth() > 50 then
				local cDist = GetUnitToUnitDistance(c, tower)
				if cDist <= 740 then
					local name = c:GetUnitName() or ""
					local isMeleeCreep = string.find(name, "melee") ~= nil
						or (not string.find(name, "ranged") and not string.find(name, "siege") and (c:GetAttackRange() or 100) <= 220)
					if isMeleeCreep then
						-- Tower collision radius is 144u -> melee creep hitting tower sits at ~260-380u.
						-- Allow <= 420u (actively at tower ring) OR closer/alongside bot (<= botDist + 90u)!
						if cDist <= 420 or cDist <= botDistToTower + 90 then
							return true
						end
					end
					if cDist < botDistToTower + 40 then
						closerLaneCreeps = closerLaneCreeps + 1
					end
				end
			end
		end

		if (isRangedBot and closerLaneCreeps >= 1) or closerLaneCreeps >= 2 then
			return true
		end

		-- 3) Cross-lane HG siege hero tank: when backdoor protection is OFF on an enemy base/HG tower
		--    and another allied hero tank (highest-HP / Heart / Human) is stepping up inside tower range,
		--    allow teammates behind them to help focus the tower instead of stalling outside range!
		local enemyAnc = GetAncient(GetOpposingTeam())
		local isBaseTower = enemyAnc ~= nil and GetUnitToUnitDistance(tower, enemyAnc) <= 3400
		if isBaseTower
		and not tower:HasModifier('modifier_backdoor_protection_active')
		and not tower:HasModifier('modifier_backdoor_protection_in_base')
		and not tower:HasModifier('modifier_fountain_glyph')
		and not S.ShouldDisbandLowHPPush(bot) then
			for i = 1, 5 do
				local ally = GetTeamMember(i)
				if ally ~= nil and not ally:IsNull() and ally ~= bot and ally:IsAlive() and not ally:IsIllusion() then
					local aDist = GetUnitToUnitDistance(ally, tower)
					if aDist <= 780 and (aDist <= botDistToTower + 60 or aDist <= 550) then
						if J.GetHP(ally) >= 0.40 and (J.HasItem(ally, 'item_heart') or (not ally:IsBot()) or ally:GetHealth() >= (bot:GetHealth() or 0)) then
							return true
						end
					end
				end
			end
		end
		return false
	end

	-- Early-game tower-creep cushion: during laning / early game (before bots can tank towers),
	-- staying under enemy T1 when only 1 dying creep remains causes 2-3 free tower hits on retreat.
	-- Require a healthy creep buffer (>=2 healthy creeps & >=480 total creep HP, or >=1 healthy
	-- creep & >=660 total HP) inside 760u of the tower so bots pull back proactively as the wave thins!
	function S.HasSafeTowerCreepCushion(bot, tower)
		if bot == nil or bot:IsNull() or tower == nil or tower:IsNull() or not tower:IsAlive() then
			return false
		end
		if S.CanTankTowerDamage(bot, tower) then
			return true
		end
		local twTarget = tower:GetAttackTarget()
		if twTarget == bot then
			return false
		end
		local ourTeam = bot:GetTeam()
		if twTarget ~= nil and not twTarget:IsNull() and twTarget:IsAlive() and twTarget:GetTeam() == ourTeam and twTarget:IsHero() then
			if J.GetHP(twTarget) > 0.30 then
				return true
			end
		end
		if not S.HasAlliedMeleeCreepTankingTower(bot, tower) then
			return false
		end

		local earlyCutoff = common.IsTurbo() and (9 * 60) or (15 * 60)
		if DotaTime() >= earlyCutoff then
			return true
		end

		local healthyCount = 0
		local totalHp = 0
		local creeps = GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}
		for _, c in pairs(creeps) do
			if c ~= nil and not c:IsNull() and c:IsAlive() and GetUnitToUnitDistance(c, tower) <= 760 then
				local hp = c:GetHealth() or 0
				totalHp = totalHp + hp
				-- A creep actively targeted by T1 loses ~180-200 HP in 2s while bot walks out
				if c == twTarget then
					if hp > 260 then healthyCount = healthyCount + 1 end
				elseif hp > 155 then
					healthyCount = healthyCount + 1
				end
			end
		end
		return (healthyCount >= 2 and totalHp >= 480) or (healthyCount >= 1 and totalHp >= 660)
	end

	-- Count alive allied lane creeps near `loc` (used to enforce ">=3 creeps = valid creep wave"
	-- and ">=1 creep = backdoor protection disabled").
	function S.CountAlliedWaveCreepsNear(loc, radius)
		if loc == nil then return 0 end
		local r = radius or 1400
		local count = 0
		for _, c in pairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}) do
			if c ~= nil and not c:IsNull() and c:IsAlive() then
				local name = c:GetUnitName() or ""
				if (string.find(name, "creep") or string.find(name, "siege"))
				and not string.find(name, "neutral")
				and GetUnitToLocationDistance(c, loc) <= r then
					count = count + 1
				end
			end
		end
		return count
	end

	-- Shared Siege Tank / Heart of Tarrasque rule (mirrors Roshan highest-HP tanking):
	--   * Never overrides team-wide low-HP enemy-respawn disband (`S.ShouldDisbandLowHPPush`).
	--   * Holding Heart of Tarrasque (`item_heart`) at >=35% HP -> can stay & tank without retreating.
	--   * During an active grouped push/siege (>=2 allies nearby), the ally with the highest raw
	--     current HP (>=35% HP, >=550 raw HP) tanks steadily without peeling off!
	function S.IsSiegeTankOrHeartHolder(bot, refLoc, tower)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false, "invalid" end
		if S.ShouldDisbandLowHPPush(bot) then return false, "team_disband" end

		local curHp = J.GetHP(bot)
		if curHp < 0.35 then return false, "low_hp" end

		if J.HasItem(bot, 'item_heart') then
			return true, "heart"
		end

		local rawHp = bot:GetHealth() or 0
		if rawHp < 550 then return false, "low_raw_hp" end

		local anchor = refLoc or (tower ~= nil and not tower:IsNull() and tower:GetLocation()) or bot:GetLocation()
		if anchor == nil then return false, "no_anchor" end

		local inPushContext = J.IsPushing(bot)
			or (State.pushCampaign ~= nil and State.pushCampaign.active == true)
			or (tower ~= nil and not tower:IsNull())
		if not inPushContext then
			return false, "not_pushing"
		end

		local nearbyPushingAllies = 0
		local maxRawHp = rawHp
		for i = 1, 5 do
			local ally = GetTeamMember(i)
			if ally ~= nil and not ally:IsNull() and ally:IsAlive() and not ally:IsIllusion() then
				if GetUnitToLocationDistance(ally, anchor) <= 1600 then
					nearbyPushingAllies = nearbyPushingAllies + 1
					local aHp = ally:GetHealth() or 0
					if aHp > maxRawHp then
						maxRawHp = aHp
					end
				end
			end
		end

		if nearbyPushingAllies >= 2 and (rawHp + 40) >= maxRawHp then
			return true, "highest_hp"
		end
		return false, "not_highest"
	end

	-- Late-mid / late-game & cross-lane HG tower-tanking rule:
	--   1. Always respect Backdoor Protection, Glyph, Invulnerable, and team-wide enemy-respawn disband.
	--   2. Allow both normal wave-creep sieges AND cross-lane HG rotations (where creeps on another razed
	--      lane keep enemy base backdoor protection OFF even with 0 creeps on the current lane!).
	--   3. Heart of Tarrasque holder (>=35% HP) OR highest-current-HP grouped siege ally (>=35% HP,
	--      >=550 HP) OR >=20m (Turbo 10m) low-loss armor/regen (<2%/s, >50% HP) tanks steadily without flinching!
	function S.CanTankTowerDamage(bot, tower)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
		if tower == nil or tower:IsNull() or not tower:IsAlive() then return false end
		if S.ShouldDisbandLowHPPush(bot) then return false end

		-- If backdoor protection / glyph / invulnerability is active -> never tank!
		if tower:HasModifier('modifier_backdoor_protection_active')
		or tower:HasModifier('modifier_fountain_glyph')
		or tower:HasModifier('modifier_invulnerable') then
			return false
		end

		local now = DotaTime()
		local turbo = common.IsTurbo()
		local curHp = J.GetHP(bot)
		local towerLoc = tower:GetLocation()
		local hasWaveCreeps = S.CountAlliedWaveCreepsNear(towerLoc, 1100) >= 1

		local enemyAnc = GetAncient(GetOpposingTeam())
		local enemyAncLoc = enemyAnc and enemyAnc:GetLocation() or nil
		local isBaseOrHGTower = (enemyAncLoc ~= nil) and (J.GetDistance(towerLoc, enemyAncLoc) <= 3400)
		local isCrossLaneHGSiege = isBaseOrHGTower
			and not tower:HasModifier('modifier_backdoor_protection_in_base')
			and ((#J.GetAlliesNearLoc(towerLoc, 1600) >= 2) or (enemyAncLoc ~= nil and #J.GetAlliesNearLoc(enemyAncLoc, 3400) >= 2))

		if not hasWaveCreeps and not isCrossLaneHGSiege then
			return false
		end

		-- Rule 1: Heart of Tarrasque holder does not retreat from tower damage (>=35% HP)
		if J.HasItem(bot, 'item_heart') and curHp >= 0.35 then
			return true
		end

		-- Rule 2: Highest-current-HP ally in a grouped siege / cross-lane HG rotation tanks steadily
		local siegeTankMinTime = turbo and (9 * 60) or (15 * 60)
		if (now >= siegeTankMinTime or isCrossLaneHGSiege) and S.IsSiegeTankOrHeartHolder(bot, towerLoc, tower) then
			return true
		end

		-- Rule 2b: Late-game (>=25m) hero tanking ahead of our planted allied Roshan's Banner (when NO Glyph/Backdoor!)
		--          so tower hits tanky heroes/illusions instead of killing the banner before enemy Glyph!
		local bannerTankMinTime = turbo and (13 * 60) or (25 * 60)
		if now >= bannerTankMinTime and curHp >= 0.45 then
			for _, u in pairs(GetUnitList(UNIT_LIST_ALLIED_OTHER) or {}) do
				if u ~= nil and not u:IsNull() and u:IsAlive()
				and string.find(u:GetUnitName() or "", "roshans_banner")
				and GetUnitToLocationDistance(u, towerLoc) <= 850 then
					return true
				end
			end
		end

		-- Rule 3: Late-mid / late-game low-loss tanking (<2% max HP/s, >50% HP)
		local minTime = turbo and (10 * 60) or (20 * 60)
		if now < minTime or curHp <= 0.50 then
			return false
		end

		-- Keep HP history up to date to this tick
		local pid = bot:GetPlayerID()
		common.RecordBotHpSample(pid, curHp, now)
		local hist = pid ~= nil and State.hpSamples[pid] or nil

		local prevSample = nil
		if hist ~= nil then
			local bestErr = 999
			for i = 1, #hist do
				local dt = now - hist[i].t
				if dt >= 0.65 and dt <= 1.85 then
					local err = math.abs(dt - 1.0)
					if err < bestErr then
						bestErr = err
						prevSample = hist[i]
					end
				end
			end
		end

		local lossPerSec = nil
		if prevSample ~= nil then
			local dt = math.max(0.5, now - prevSample.t)
			lossPerSec = (prevSample.hp - curHp) / dt
		else
			-- First <0.65s under tower before 1s sample exists: estimate net tower DPS vs regen
			local maxHp = math.max(1, bot:GetMaxHealth() or 1000)
			local rawDps = (tower:GetAttackDamage() or 150) * (tower:GetAttackSpeed() or 1.0)
			local actualDps = bot:GetActualIncomingDamage(rawDps, DAMAGE_TYPE_PHYSICAL)
			lossPerSec = (actualDps - (bot:GetHealthRegen() or 0)) / maxHp
		end

		return lossPerSec < 0.02
	end

	function S.GetPushTimelineState()
		local now = DotaTime()
		local turbo = common.IsTurbo()
		local t1Deadline = turbo and (7.5 * 60) or (14 * 60)
		local t2Deadline = turbo and (11.5 * 60) or (20 * 60)
		local enemyTeam = GetOpposingTeam()

		local t1Standing = {
			[LANE_TOP] = GetTower(enemyTeam, TOWER_TOP_1) ~= nil,
			[LANE_MID] = GetTower(enemyTeam, TOWER_MID_1) ~= nil,
			[LANE_BOT] = GetTower(enemyTeam, TOWER_BOT_1) ~= nil,
		}
		local t2Standing = {
			[LANE_TOP] = GetTower(enemyTeam, TOWER_TOP_2) ~= nil,
			[LANE_MID] = GetTower(enemyTeam, TOWER_MID_2) ~= nil,
			[LANE_BOT] = GetTower(enemyTeam, TOWER_BOT_2) ~= nil,
		}

		local anyT1 = t1Standing[LANE_TOP] or t1Standing[LANE_MID] or t1Standing[LANE_BOT]
		local anyT2 = t2Standing[LANE_TOP] or t2Standing[LANE_MID] or t2Standing[LANE_BOT]

		return {
			isTurbo = turbo,
			t1Deadline = t1Deadline,
			t2Deadline = t2Deadline,
			t1Standing = t1Standing,
			t2Standing = t2Standing,
			anyT1 = anyT1,
			anyT2 = anyT2,
			pushT1Now = (now >= t1Deadline) and anyT1,
			pushT2Now = (now >= t2Deadline) and anyT2,
		}
	end
end

return M
