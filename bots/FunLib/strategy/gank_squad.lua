-- strategy/gank_squad.lua: Coordinated 2-3 hero gank and enemy jungle invasion squad planner.
local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')
local M = {}

function M.Init(S, State, common)
	local function CountOtherEnemiesNear(targetPid, loc, radius)
		local c = 0
		for pid, enemy in pairs(State.enemies) do
			if pid ~= targetPid and enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0)
			and enemy.lastSeenAgo <= 12.0 and J.GetDistance(enemy.lastLoc, loc) <= radius then c = c + 1 end
		end
		return c
	end

	local function FindSmokeInAnySlot(unit)
		if unit == nil or unit:IsNull() then return nil, -1 end
		for i = 0, 8 do
			local it = unit:GetItemInSlot(i)
			if it ~= nil and not it:IsNull() and it:GetName() == 'item_smoke_of_deceit' then return it, i end
		end
		return nil, -1
	end

	local function ComputeSafeSmokeRallyLoc(squadList, targetLoc)
		local myTeam, fountain = GetTeam(), J.GetTeamFountain()
		local sx, sy, cnt = 0, 0, 0
		for _, pid in ipairs(squadList or {}) do
			local ally = State.allies[pid]
			if ally ~= nil and ally.alive and ally.loc ~= nil then
				sx, sy, cnt = sx + ally.loc.x, sy + ally.loc.y, cnt + 1
			end
		end
		local rally = (cnt > 0) and Vector(sx / cnt, sy / cnt, 128) or fountain
		local unsafe = (targetLoc ~= nil and J.GetDistance(rally, targetLoc) < 1500)
		if not unsafe then
			for _, enemy in pairs(State.enemies) do
				if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0)
				and enemy.lastSeenAgo <= 12.0 and J.GetDistance(rally, enemy.lastLoc) < 1450 then
					unsafe = true; break
				end
			end
		end
		if not unsafe then
			local enTeam = GetOpposingTeam()
			for _, slot in ipairs({ TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1, TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
				local tw = GetTower(enTeam, slot)
				if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(rally, tw:GetLocation()) < 1450 then
					unsafe = true; break
				end
			end
		end
		if unsafe and fountain ~= nil then rally = J.VectorTowards(rally, fountain, 750) end
		local ourAncR, enAncR = GetAncient(myTeam), GetAncient(GetOpposingTeam())
		if rally ~= nil and ourAncR ~= nil and enAncR ~= nil and fountain ~= nil then
			local dOur, dEn = J.GetDistance(rally, ourAncR:GetLocation()), J.GetDistance(rally, enAncR:GetLocation())
			if dEn < dOur + 400 then rally = J.VectorTowards(rally, fountain, math.min(2800, (dOur - dEn) * 0.55 + 650)) end
		end
		return rally
	end

	local ENEMY_FORT_TOWERS = { TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1, TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }
	local function IsNearEnemyFortification(loc, enemyAncient)
		if loc == nil then return true end
		if enemyAncient ~= nil and J.GetDistance(loc, enemyAncient:GetLocation()) < 3900 then return true end
		local enTeam = GetOpposingTeam()
		for i = 1, #ENEMY_FORT_TOWERS do
			local tw = GetTower(enTeam, ENEMY_FORT_TOWERS[i])
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(loc, tw:GetLocation()) <= ((i <= 3) and 900 or 1080) then
				return true
			end
		end
		return false
	end

	-- Predict escape-cutoff OR nearest enemy river-lowland/jungle farm camp when target steps into fog after clearing a wave!
	local function ComputeInterceptLoc(target, enemyAncient)
		if target == nil or target.lastLoc == nil then return nil end
		local baseLoc, enemyTeam = target.lastLoc, GetOpposingTeam()
		-- If enemy just cleared a sidelane wave and stepped into fog (>=1.5s), predict pivot into nearest river lowland camp!
		local lowCamp = (enemyTeam == TEAM_DIRE) and Vector(-852, 4940, 265) or Vector(186, -5197, 264)
		if (target.lastSeenAgo or 0) >= 1.5 and J.GetDistance(baseLoc, lowCamp) <= 2300 and not IsNearEnemyFortification(lowCamp, enemyAncient) then
			return lowCamp
		end
		local escapeAnchor = (enemyAncient ~= nil and not enemyAncient:IsNull()) and enemyAncient:GetLocation() or J.GetEnemyFountain()
		local bestAnchorDist = (escapeAnchor ~= nil) and J.GetDistance(baseLoc, escapeAnchor) or 99999
		for _, slot in ipairs(ENEMY_FORT_TOWERS) do
			local tw = GetTower(enemyTeam, slot)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
				local twLoc = tw:GetLocation()
				local dTw = J.GetDistance(baseLoc, twLoc)
				if dTw > 450 and dTw < bestAnchorDist then bestAnchorDist, escapeAnchor = dTw, twLoc end
			end
		end
		local predLoc = baseLoc
		if target.unit ~= nil and not target.unit:IsNull() and target.unit:IsAlive() and target.unit:CanBeSeen() then
			local curLoc = target.unit:GetLocation()
			local ext = (target.unit.GetExtrapolatedLocation ~= nil) and target.unit:GetExtrapolatedLocation(0.75) or curLoc
			predLoc = (ext ~= nil and IsLocationPassable(ext)) and ext or curLoc
			if escapeAnchor ~= nil and J.GetDistance(predLoc, escapeAnchor) > 1300 then
				local cut = J.VectorTowards(predLoc, escapeAnchor, 220)
				if IsLocationPassable(cut) then predLoc = cut end
			end
		elseif escapeAnchor ~= nil then
			local leadDist = math.min(900, 240 + (target.lastSeenAgo or 0) * 180)
			if J.GetDistance(baseLoc, escapeAnchor) > leadDist + 1100 then
				local cut = J.VectorTowards(baseLoc, escapeAnchor, leadDist)
				if IsLocationPassable(cut) then predLoc = cut end
			end
		end
		return IsNearEnemyFortification(predLoc, enemyAncient) and baseLoc or predLoc
	end

	local HARD_CC_ITEMS = {
		{ 'item_sheepstick', 3.5 }, { 'item_abyssal_blade', 2.0 }, { 'item_orchid', 2.4 },
		{ 'item_bloodthorn', 2.4 }, { 'item_gungir', 2.0 }, { 'item_rod_of_atos', 2.0 }, { 'item_cyclone', 1.8 },
	}
	local SLOW_CC_ITEMS = {
		{ 'item_diffusal_blade', 3.0 }, { 'item_disperser', 3.0 }, { 'item_shivas_guard', 3.0 }, { 'item_skadi', 2.5, true },
	}

	local function SafeUnitCC(u, fnName, items)
		if u == nil or u:IsNull() or not u:IsAlive() then return 0.0 end
		local dur = 0.0
		if u:IsBot() and u[fnName] ~= nil then
			local ok, r = pcall(u[fnName], u, true)
			if ok and type(r) == 'number' and r > dur then dur = r end
		end
		if not u:IsMuted() then
			for i = 1, #items do
				local slot = u:FindItemSlot(items[i][1])
				if slot >= 0 and slot <= 5 then
					local it = u:GetItemInSlot(slot)
					if it ~= nil and not it:IsNull() and (items[i][3] or it:IsFullyCastable()) and items[i][2] > dur then
						dur = items[i][2]
					end
				end
			end
		end
		return dur
	end

	local function EstimateUnitBurst(ally, burstSec, targetEnemy)
		local u = ally.unit
		if u == nil or u:IsNull() or not u:IsAlive() then return 0.0 end
		local visTarget = (targetEnemy ~= nil and targetEnemy.unit ~= nil and not targetEnemy.unit:IsNull()
			and targetEnemy.unit:IsAlive() and targetEnemy.unit:CanBeSeen()) and targetEnemy.unit or nil
		local rawPhys = 0.0
		if not u:IsDisarmed() then
			local aps = 1.0 / math.max(0.25, (u.GetSecondsPerAttack and u:GetSecondsPerAttack()) or 1.4)
			rawPhys = math.max(0, (u.GetAttackDamage and u:GetAttackDamage()) or 60) * aps * burstSec
		end
		if visTarget ~= nil and u:IsBot() and u.GetEstimatedDamageToTarget ~= nil then
			local ok, est = pcall(u.GetEstimatedDamageToTarget, u, true, visTarget, burstSec, DAMAGE_TYPE_ALL)
			if ok and type(est) == 'number' and est > 1.0 then
				local physEst = visTarget:GetActualIncomingDamage(rawPhys, DAMAGE_TYPE_PHYSICAL) * 0.65
				if targetEnemy ~= nil and targetEnemy.hasBKB then
					est = physEst + math.max(0, est - physEst) * 0.35
				end
				return math.max(est, physEst)
			end
		end
		local rawSpell = 0.0
		if not u:IsSilenced() then
			local mana = (u.GetMana and u:GetMana()) or 0
			if mana >= 80 then
				local lv = ally.level or 6
				local spellScale = ((ally.pos or 3) >= 4) and 22 or 30
				rawSpell = (95 + lv * spellScale) * math.min(1.0, mana / 260.0) * math.min(1.0, burstSec / 3.5)
				local ult = J.GetUltimateAbility and J.GetUltimateAbility(u) or nil
				if ult ~= nil and not ult:IsNull() and ult:IsTrained() and ult:IsFullyCastable() and mana >= (ult:GetManaCost() or 0) then
					rawSpell = rawSpell + 170 + lv * 16
				end
				if targetEnemy ~= nil and targetEnemy.hasBKB then rawSpell = rawSpell * 0.35 end
			end
		end
		return (rawPhys + rawSpell) * 0.68
	end

	local BKB_PIERCE_CC_HEROES = {
		npc_dota_hero_axe = true, npc_dota_hero_bane = true, npc_dota_hero_beastmaster = true,
		npc_dota_hero_batrider = true, npc_dota_hero_enigma = true, npc_dota_hero_legion_commander = true,
		npc_dota_hero_magnataur = true, npc_dota_hero_pudge = true, npc_dota_hero_vengefulspirit = true,
	}

	-- Evaluate whether `squadEntries` can reliably kill/beat `enemy` (per-hero BKB CC/spell scaling + numbers/burst).
	local function CanSquadBeatEnemy(squadEntries, enemy, extraEnemies)
		if #squadEntries < 2 or enemy == nil then return false, 0 end
		local stuns, totalSlow, basePow, hasBkbPierce = {}, 0.0, 0.0, false
		for i = 1, #squadEntries do
			local c = squadEntries[i]
			basePow = basePow + c.power
			local u = c.ally.unit
			local pierces = (u ~= nil and not u:IsNull() and BKB_PIERCE_CC_HEROES[u:GetUnitName()] == true)
			if pierces then hasBkbPierce = true end
			local ccScale = (enemy.hasBKB and not pierces) and 0.25 or 1.0
			local st = SafeUnitCC(u, 'GetStunDuration', HARD_CC_ITEMS) * ccScale
			if st > 0.1 then stuns[#stuns + 1] = st end
			totalSlow = totalSlow + SafeUnitCC(u, 'GetSlowDuration', SLOW_CC_ITEMS) * ccScale
		end
		table.sort(stuns, function(a, b) return a > b end)
		local totalStun = 0.0
		for i = 1, #stuns do totalStun = totalStun + stuns[i] * ((i == 1) and 1.0 or 0.78) end

		local maxBurstWin = enemy.hasBKB and (hasBkbPierce and 3.0 or 2.2) or 5.6
		local burstSec = common.ClampNum(1.7 + totalStun * 0.75 + math.min(2.0, totalSlow * 0.25), 1.9, maxBurstWin)
		local totalBurst = 0.0
		for i = 1, #squadEntries do totalBurst = totalBurst + EstimateUnitBurst(squadEntries[i].ally, burstSec, enemy) end

		local enemyEHP
		if enemy.unit ~= nil and not enemy.unit:IsNull() and enemy.unit:IsAlive() and enemy.unit:CanBeSeen() then
			local armE = math.max(0, (enemy.unit.GetArmor and enemy.unit:GetArmor()) or 0)
			enemyEHP = math.max(300, (enemy.unit:GetHealth() or 800) * (1.0 + math.min(1.0, armE * 0.035)))
		else
			enemyEHP = (650 + (enemy.level or 6) * 125 + (enemy.nw or 2000) * 0.14) * math.max(0.50, enemy.hp or 1.0)
		end
		if enemy.hasBKB then enemyEHP = enemyEHP * 1.25 end
		if enemy.hasAegis then enemyEHP = enemyEHP * 1.75 end
		local extra = extraEnemies or 0
		if extra >= 1 then enemyEHP = enemyEHP * (1.0 + extra * 0.50) end

		local enemyEffNW = (enemy.nw or 0) * (enemy.hasAegis and 2.0 or 1.0)
		local enemyPow = S.ComputeHeroPower(enemyEffNW, enemy.level, math.max(0.45, enemy.hp or 1.0)) * (1.0 + extra * 0.65)
		local ccCap = enemy.hasBKB and (hasBkbPierce and 0.18 or 0.10) or ((extra >= 1) and 0.28 or 0.45)
		local ccMult = 1.0 + math.min(ccCap, totalStun * ((extra >= 1) and 0.08 or 0.11) + totalSlow * 0.03)
		-- Bug #4 fix: BKB blocks non-piercing support CC/nukes, so moderate numbers multiplier even with 1 piercer!
		local effPow
		if enemy.hasBKB then
			local diff = math.max(0, math.min(#squadEntries - (1 + extra), 3))
			effPow = basePow * (1.0 + (hasBkbPierce and 0.10 or 0.06) * diff) * ccMult
		else
			effPow = common.ApplyNumbersMultiplier(basePow, #squadEntries, 1 + extra) * ccMult
		end

		local canBurstKill = (extra == 0) and (totalBurst >= enemyEHP * 1.18) and (totalStun >= 1.5 or totalBurst >= enemyEHP * 1.45)
		local canOutfight = (effPow >= enemyPow * 1.28)
		return (canBurstKill or canOutfight), effPow
	end

	-- Verify squad against either a specific target (`hunt_hero`/`counter_gank`) OR EVERY alive enemy hero
	-- (`invade_jungle` -> guaranteed to beat ANY enemy hero + realistic fog backup so 3 starving heroes
	-- MUST escalate to Pos 2 / Pos 1 instead of feeding 3v5 into an enemy deathball!).
	local function CanSquadBeatTargetSet(squadEntries, planKind, targetEnemy, extraEnemies)
		if #squadEntries < 2 then return false, 0 end
		if planKind == "space_push" then
			local bp = 0
			for i = 1, #squadEntries do bp = bp + squadEntries[i].power end
			return true, common.ApplyNumbersMultiplier(bp, #squadEntries, 1)
		end
		if planKind == "invade_jungle" then
			local nwDeficit = (State.totalEnemyNW or 0) - (State.totalAllyNW or 0)
			local aliveEn, missingEn, maxCluster = 0, 0, 0
			local recentVis = {}
			for _, enemy in pairs(State.enemies) do
				if enemy.alive then
					aliveEn = aliveEn + 1
					if (enemy.lastSeenAgo or 0) >= 3.5 then missingEn = missingEn + 1
					elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) then recentVis[#recentVis + 1] = enemy.lastLoc end
				end
			end
			for i = 1, #recentVis do
				local cl = 1
				for j = 1, #recentVis do if j ~= i and J.GetDistance(recentVis[i], recentVis[j]) <= 2200 then cl = cl + 1 end end
				if cl > maxCluster then maxCluster = cl end
			end
			-- Squad beats any solo enemy; require +1 backup if all enemy T1s still stand (instant TP collapse), enemy 3-man clusters, or deficit >=5.5k
			local czI = S.GetControlZoneState()
			local allEnOuterUp = (czI ~= nil and (czI.enOuterDown or 0) == 0)
			local invExtra = (nwDeficit >= 9000 and maxCluster >= 3 and aliveEn >= 3) and 2
				or (((nwDeficit >= 5500 or maxCluster >= 3 or allEnOuterUp) and aliveEn >= 3) and 1 or 0)
			local minEffPow = 999999
			local checked = 0
			for _, enemy in pairs(State.enemies) do
				if enemy.alive then
					checked = checked + 1
					local ok, effPow = CanSquadBeatEnemy(squadEntries, enemy, invExtra)
					if not ok and #squadEntries < 5 then return false, 0 end
					if effPow < minEffPow then minEffPow = effPow end
				end
			end
			if checked == 0 then return false, 0 end
			return true, math.max(1000, minEffPow)
		end
		return CanSquadBeatEnemy(squadEntries, targetEnemy, extraEnemies or 0)
	end

	-- Dynamic Bottom-Up Squad Escalation (Pos 5 -> Pos 4 -> Pos 3 -> Pos 2 -> Pos 1):
	--   * Ahead: if {5, 4} already has enough CC/burst to beat target / EVERY alive enemy -> Pos 3 stays free to farm!
	--   * Normal: {5, 4, 3} beats every alive enemy -> Pos 1 & Pos 2 keep 3 lanes + our jungle.
	--   * Behind: if {5, 4, 3} cannot beat the strongest enemy -> MUST escalate to Pos 2 ({5, 4, 3, 2});
	--             if {5, 4, 3, 2} still cannot beat the strongest enemy -> escalate to Pos 1 ({5, 4, 3, 2, 1})!
	local function IsAllyBusyAway(ally, targetLoc)
		if ally == nil or ally.unit == nil or ally.unit:IsNull() or ally.loc == nil or targetLoc == nil or J.GetDistance(ally.loc, targetLoc) <= 1800 then return false end
		local m = ally.unit:GetActiveMode()
		return m == BOT_MODE_ATTACK or m == BOT_MODE_RETREAT or m == BOT_MODE_PUSH_TOWER_TOP or m == BOT_MODE_PUSH_TOWER_MID or m == BOT_MODE_PUSH_TOWER_BOT
			or m == BOT_MODE_DEFEND_TOWER_TOP or m == BOT_MODE_DEFEND_TOWER_MID or m == BOT_MODE_DEFEND_TOWER_BOT or ally.unit:WasRecentlyDamagedByAnyHero(2.5)
	end

	local function BuildGankSquad(planKind, targetLoc, targetEnemy, extraEnemies, behindMid)
		local byRole, p345Cnt, pos3Alive, hasPos3 = {}, 0, false, false
		local nowB, turboB = DotaTime(), common.IsTurbo()
		for pid, ally in pairs(State.allies) do
			if ally.alive and ally.pos == 3 then pos3Alive = true end
			if ally.alive and not ally.isHuman and ally.loc ~= nil
			and ally.hp >= 0.55 and (ally.mp >= 0.16 or (ally.unit ~= nil and not ally.unit:IsNull() and (ally.unit:GetMana() or 0) >= 140))
			and not S.IsAssignedDefender(ally.unit)
			and not ((planKind == "invade_jungle" or planKind == "space_push") and IsAllyBusyAway(ally, targetLoc))
			and ally.pos >= 1 then
				if planKind ~= "space_push" or ally.pos >= 3 then
					local dist = J.GetDistance(ally.loc, targetLoc)
					local pos1OnCd = (nowB < (State.lastPos1GankEndedAt or -100) + 75.0)
					local pos2OnCd = (planKind == "invade_jungle") and (nowB < (State.lastPos2GankEndedAt or -100) + 55.0)
					local severeDeficitP1 = ((State.totalEnemyNW or 0) - (State.totalAllyNW or 0)) >= 5500
					local pos1CoreReady = ((ally.nw or 0) >= 9800) or (nowB >= (turboB and 15 * 60 or 28 * 60) and (ally.nw or 0) >= 8200) or (severeDeficitP1 and nowB >= (turboB and 11 * 60 or 22 * 60) and (ally.nw or 0) >= 6200)
					local allowPos1 = (ally.pos > 2) or (ally.pos == 2 and not pos2OnCd)
						or (ally.pos == 1 and ((planKind == "counter_gank" and dist <= 3200)
							or (not pos1OnCd and planKind == "hunt_hero" and dist <= 2600 and ((ally.nw or 0) >= 8800 or pos1CoreReady))
							or (not pos1OnCd and behindMid and planKind == "invade_jungle" and pos1CoreReady and dist <= (severeDeficitP1 and 9500 or 5400))))
					local maxDist = (planKind == "hunt_hero" or planKind == "counter_gank") and (ally.canTP and 5400 or 4600)
						or ((ally.pos == 3 and planKind == "invade_jungle") and 10500 or ((ally.pos == 2 and planKind == "invade_jungle" and not behindMid) and 3800 or ((ally.pos <= 2) and (behindMid and 7800 or 6000) or 8400)))
					if allowPos1 and dist <= maxDist then
						if ally.pos >= 3 then p345Cnt = p345Cnt + 1 end
						if ally.pos == 3 then hasPos3 = true end
						byRole[#byRole + 1] = {
							pid = pid, ally = ally, pos = ally.pos,
							power = S.ComputeHeroPower(ally.nw, ally.level, ally.hp), dist = dist,
						}
					end
				end
			end
		end
		-- Never invade enemy jungle without an alive Pos 3 frontline initiator (prevents squishy SF+Lion+CM invades while Axe is dead!)
		if #byRole < 2 or (planKind == "invade_jungle" and (p345Cnt < 2 or not hasPos3)) then return nil, nil, 0 end

		-- Strictly bottom-up: Pos 5 -> Pos 4 -> Pos 3 -> Pos 2 -> Pos 1 (tie-break by closer distance)
		table.sort(byRole, function(a, b)
			if a.pos ~= b.pos then return a.pos > b.pos end
			return a.dist < b.dist
		end)

		local squad, squadList, picked = {}, {}, {}
		local eff = S.GetEffectiveTeamNW()
		local needThree = (planKind == "invade_jungle" and eff.aliveEnemies >= 3)
			or (planKind == "counter_gank" and (behindMid or (extraEnemies or 0) >= 1))
			or (planKind == "hunt_hero" and (behindMid or eff.liveLead < 3000 or (extraEnemies or 0) >= 1))
		local nwDefB = (State.totalEnemyNW or 0) - (State.totalAllyNW or 0)
		local onEnSideH = (targetLoc ~= nil and S.GetLocationControlInfo ~= nil) and (S.GetLocationControlInfo(targetLoc).isEnemySide == true) or false
		local needFour = behindMid and eff.aliveEnemies >= 3 and ((planKind == "invade_jungle" and nwDefB >= 4000) or (planKind == "hunt_hero" and nwDefB >= 4000 and onEnSideH and (targetEnemy == nil or (targetEnemy.hp or 1.0) >= 0.40)))
		local minSquadSize = needFour and 4 or (needThree and 3 or 2)
		for i = 1, #byRole do
			local c = byRole[i]
			squad[c.pid] = true
			squadList[#squadList + 1] = c.pid
			picked[#picked + 1] = c
			if #picked >= minSquadSize then
				local ok, effPow = CanSquadBeatTargetSet(picked, planKind, targetEnemy, extraEnemies)
				if ok then
					return squad, squadList, effPow
				end
			end
		end
		return nil, nil, 0
	end

	-- Pick an uncleared enemy-side neutral camp (outside enemy base & standing enemy towers)
	-- so our Pos 3/4/5 invasion squad farms enemy jungle resources when no enemy hero is spotted!
	local function PickEnemyJungleCamp(myTeam, enemyAncient, preferLoc, visitedLocs, botLv)
		local enemyAncLoc = enemyAncient and enemyAncient:GetLocation() or nil
		local ourAnc = GetAncient(myTeam)
		local ourAncLoc = ourAnc and ourAnc:GetLocation() or nil
		local enemyTeam = GetOpposingTeam()
		local cz = S.GetControlZoneState()
		local spawners = GetNeutralSpawners() or {}
		local bestLoc, bestScore = nil, -999999

		local enemyT2Alive = 0
		for _, sl2 in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 }) do
			local tw2 = GetTower(enemyTeam, sl2)
			if tw2 ~= nil and not tw2:IsNull() and tw2:IsAlive() then enemyT2Alive = enemyT2Alive + 1 end
		end
		local minEnemyAncDist = (enemyT2Alive >= 2) and 4400 or 4050
		local alliedObsWards = {}
		for _, w in pairs(GetUnitList(UNIT_LIST_ALLIED_WARDS) or {}) do
			if w ~= nil and not w:IsNull() and w:IsAlive() and w:GetUnitName() == 'npc_dota_observer_wards' then
				alliedObsWards[#alliedObsWards + 1] = w:GetLocation()
			end
		end

		for _, sp in pairs(spawners) do
			if sp ~= nil and sp.location ~= nil and sp.team ~= myTeam then
				local loc = sp.location
				local isAncient = (sp.type == "ancient")
				local dOurAnc = (ourAncLoc ~= nil) and J.GetDistance(loc, ourAncLoc) or 7000
				local isFarCorner = (math.abs(loc.x) > 5800 and math.abs(loc.y) > 5800)
				if (not isAncient or (botLv or 10) >= 10)
				and not isFarCorner
				and (enemyAncLoc == nil or J.GetDistance(loc, enemyAncLoc) >= minEnemyAncDist)
				and not S.IsLocationThreatenedByEnemyCoreOrGroup(nil, loc, 1850) then
					-- Use realistic tower safety margins (1050u T1 / 1250u T2 / 1600u T3) so enemy main-jungle camps are NOT blacklisted!
					local underTower = false
					for idxT, slot in ipairs(ENEMY_FORT_TOWERS) do
						local tw = GetTower(enemyTeam, slot)
						local margin = (idxT <= 3) and 1050 or ((idxT <= 6) and 1250 or 1600)
						if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(loc, tw:GetLocation()) <= margin then
							underTower = true; break
						end
					end
					if not underTower then
						local recentlyCleared = false
						for _, vLoc in ipairs(visitedLocs or {}) do
							if J.GetDistance(loc, vLoc) <= 500 then recentlyCleared = true; break end
						end
						if not recentlyCleared then
							local sc = -dOurAnc * 0.22
							if preferLoc ~= nil then sc = sc - J.GetDistance(loc, preferLoc) * 0.55 end
							local qInfo = S.GetLocationControlInfo and S.GetLocationControlInfo(loc) or nil
							if qInfo ~= nil then sc = sc + (qInfo.control or 0) * 550 end
							for _, wLoc in ipairs(alliedObsWards) do
								if J.GetDistance(loc, wLoc) <= 1700 then sc = sc + 650; break end
							end
							if isAncient then sc = sc + 300 end
							if sp.type == "large" then sc = sc + 250 end
							if not IsLocationVisible(loc) then sc = sc + 150 end
							if sc > bestScore then bestScore, bestLoc = sc, loc end
						end
					end
				end
			end
		end
		return bestLoc
	end

	-- Advance an active `invade_jungle` plan to the next uncleared enemy neutral camp instead of disbanding!
	function S.AdvanceInvadeJungleCamp(bot)
		local plan = State.gankPlan
		if plan == nil or plan.kind ~= "invade_jungle" then return nil end
		local now = DotaTime()
		plan.visitedCamps = plan.visitedCamps or {}
		if plan.targetLoc ~= nil then
			plan.visitedCamps[#plan.visitedCamps + 1] = plan.targetLoc
		end
		-- Refresh visited list after crossing minute :00 neutral respawn
		local curMin = math.floor(now / 60)
		if plan.visitedMin ~= curMin then
			plan.visitedMin = curMin
			plan.visitedCamps = plan.targetLoc and { plan.targetLoc } or {}
		end
		local myTeam = GetTeam()
		local enemyAncient = GetAncient(GetOpposingTeam())
		local refLoc = (bot ~= nil and not bot:IsNull()) and bot:GetLocation() or plan.targetLoc
		local botLv = (bot ~= nil and not bot:IsNull()) and bot:GetLevel() or 10
		local nextLoc = PickEnemyJungleCamp(myTeam, enemyAncient, refLoc, plan.visitedCamps, botLv)
		if nextLoc == nil or (plan.targetLoc ~= nil and J.GetDistance(nextLoc, plan.targetLoc) <= 500) then
			-- All safe enemy camps cleared this minute -> end invasion cleanly instead of idling on empty dirt!
			State.gankPlan = nil
			return nil
		end
		plan.targetLoc = nextLoc
		plan.expiresAt = math.min((plan.createdAt or now) + 45.0, math.max(plan.expiresAt or now, now + 22.0))
		return nextLoc
	end

	-- Detect enemy hero(es) invading OUR half of the map / our jungle to hunt our Pos 1 or Pos 2!
	local function FindEnemyInvadingOurCores(ourAncient, enemyAncient)
		if ourAncient == nil or enemyAncient == nil then return nil, 0 end
		local ourAncLoc = ourAncient:GetLocation()
		local enAncLoc = enemyAncient:GetLocation()
		local bestInvader, bestScore, bestCount = nil, -1, 0

		for pid, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 10.0 then
				local eLoc = enemy.lastLoc
				local onOurHalf = J.GetDistance(eLoc, ourAncLoc) < J.GetDistance(eLoc, enAncLoc) + 650
				if onOurHalf then
					local nearOurCore = false
					local coreDist = 99999
					for _, ally in pairs(State.allies) do
						if ally.alive and ally.pos <= 2 and ally.loc ~= nil then
							local d = J.GetDistance(ally.loc, eLoc)
							if d <= 2500 then
								nearOurCore = true
								if d < coreDist then coreDist = d end
							end
						end
					end
					local czInfo = S.GetLocationControlInfo(eLoc)
					local inOurJungle = (not czInfo.isEnemySide) and J.GetDistance(eLoc, ourAncLoc) <= 7200
					if nearOurCore or inOurJungle then
						local nearUndef = false
						for _, uEntry in pairs(State.undefendable or {}) do
							if uEntry ~= nil and uEntry.tower ~= nil and not uEntry.tower:IsNull() and DotaTime() <= (uEntry.untilTime or -1)
							and J.GetDistance(eLoc, uEntry.tower:GetLocation()) <= 2600 then nearUndef = true; break end
						end
						local nearbyEn = 1 + CountOtherEnemiesNear(pid, eLoc, 2500)
						if not nearUndef and nearbyEn <= 3 then
							local sc = math.max(3000, enemy.nw) * (nearOurCore and 2.2 or 1.4) - coreDist * 0.4
							if sc > bestScore then bestScore, bestInvader, bestCount = sc, enemy, nearbyEn end
						end
					end
				end
			end
		end
		return bestInvader, bestCount
	end

	local function RefreshGankPlan(bot)
		local now = DotaTime()
		if now - State.lastGankPlanEval < 1.5 then return State.gankPlan end
		State.lastGankPlanEval = now
		S.UpdateTracker()

		local turbo = common.IsTurbo()
		if now < (turbo and (5.5 * 60) or (8 * 60)) then State.gankPlan = nil; return nil end
		if S.GetTormentorLockLevel() ~= "none" or S.IsRoshanCommitted() or (State.pushCampaign ~= nil and State.pushCampaign.active) then
			State.gankPlan = nil; return nil
		end
		local myTeam = GetTeam()
		local ourAncient, enemyAncient = GetAncient(myTeam), GetAncient(GetOpposingTeam())
		if ourAncient == nil or enemyAncient == nil
		or J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
		or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2600) >= 1 then
			State.gankPlan = nil; return nil
		end
		for _, slot in ipairs({ TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1, TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 }) do
			local tw = GetTower(myTeam, slot)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() and not S.IsTowerUndefendable(tw)
			and #J.GetLastSeenEnemiesNearLoc(tw:GetLocation(), 1600) >= 3 then
				State.gankPlan = nil; return nil
			end
		end

		local aliveAlliesNow, aliveEnemiesNow = 0, 0
		for _, ally in pairs(State.allies) do if ally.alive then aliveAlliesNow = aliveAlliesNow + 1 end end
		for _, enemy in pairs(State.enemies) do if enemy.alive then aliveEnemiesNow = aliveEnemiesNow + 1 end end
		local enemyHasAegisNow = S.DoesEnemyTeamHaveAegis and S.DoesEnemyTeamHaveAegis() or false
		local grpPushThreat = S.GetEnemyGroupedPushThreat and S.GetEnemyGroupedPushThreat() or nil
		local enemyGroupPushingNow = (grpPushThreat ~= nil and grpPushThreat.active and (grpPushThreat.tier >= 3 or not grpPushThreat.canBeatStraight))
		local plan = State.gankPlan
		if plan ~= nil then
			local aliveSquadCount, availSquadCount = 0, 0
			local sx, sy = 0, 0
			for _, pid in ipairs(plan.squadList) do
				local ally = State.allies[pid]
				if ally ~= nil and ally.alive and ally.hp >= 0.35 then
					aliveSquadCount = aliveSquadCount + 1
					if not IsAllyBusyAway(ally, plan.targetLoc) then availSquadCount = availSquadCount + 1 end
					if ally.loc ~= nil then sx = sx + ally.loc.x; sy = sy + ally.loc.y end
				end
			end
			local minAlive = (plan.kind == "invade_jungle" or plan.kind == "hunt_hero")
				and math.max(2, #plan.squadList - 1) or 2
			local squadAbandoned = (plan.kind == "invade_jungle" or plan.kind == "space_push") and (availSquadCount < minAlive or enemyGroupPushingNow)
			if not squadAbandoned and plan.kind == "invade_jungle" then
				local busyElsewhere = 0
				for _, al in pairs(State.allies) do if al.alive and IsAllyBusyAway(al, plan.targetLoc) then busyElsewhere = busyElsewhere + 1 end end
				if busyElsewhere >= 3 then squadAbandoned = true end
			end
			local huntFreeKill = false
			if plan.kind == "hunt_hero" and aliveSquadCount > 0 then
				local ht = State.enemies[plan.targetPid]
				if ht ~= nil and ht.alive and ht.lastLoc ~= nil and (ht.hp or 1.0) < 0.40
				and J.GetDistance(ht.lastLoc, Vector(sx / aliveSquadCount, sy / aliveSquadCount, 128)) <= 1150 then
					huntFreeKill = true
				end
			end
			local downAbort = ((plan.kind == "invade_jungle" or plan.kind == "space_push" or plan.kind == "counter_gank" or (plan.kind == "hunt_hero" and not huntFreeKill))
				and (aliveAlliesNow < 4 or aliveAlliesNow < aliveEnemiesNow or enemyHasAegisNow))
			if now > plan.expiresAt or aliveSquadCount < minAlive or squadAbandoned or downAbort then
				plan = nil
			elseif plan.kind == "counter_gank" or plan.kind == "hunt_hero" then
				local target = State.enemies[plan.targetPid]
				if target == nil or not target.alive or target.lastLoc == nil or target.lastSeenAgo > 14.0 then
					plan = nil
				else
					-- C-01 Resolution: Judge catchability + tower tanking + enemy backup instead of blanket tower-dive ban!
					local squadUnits = {}
					for _, spid in ipairs(plan.squadList or {}) do
						local sa = State.allies[spid]
						if sa ~= nil and sa.alive and sa.unit ~= nil and not sa.unit:IsNull() then squadUnits[#squadUnits + 1] = sa.unit end
					end
					local nearFort = IsNearEnemyFortification(target.lastLoc, enemyAncient)
					local canDiveFort = nearFort and S.CanSquadDiveEnemyTower ~= nil and S.CanSquadDiveEnemyTower(squadUnits, target, target.lastLoc)
					-- Also abort deep enemy-T2 chases when behind and target retreated within 1400u of a surviving enemy T2/T3!
					local deepBehindAbort = false
					if not nearFort and S.IsTeamBehind() and (target.hp or 1.0) >= 0.45 then
						local enTeamH = GetOpposingTeam()
						for _, sl in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
							local tw = GetTower(enTeamH, sl)
							if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(target.lastLoc, tw:GetLocation()) <= 1400 then
								deepBehindAbort = true; break
							end
						end
					end
					if (nearFort and not canDiveFort)
						or deepBehindAbort
						or CountOtherEnemiesNear(plan.targetPid, target.lastLoc, 2200) >= 2
						or (S.EvaluateAreaFight(target.lastLoc, 2200).enemyCount >= 3 and #plan.squadList < 4)
						or (plan.kind == "counter_gank" and not canDiveFort and J.GetDistance(target.lastLoc, enemyAncient:GetLocation()) + 800 < J.GetDistance(target.lastLoc, ourAncient:GetLocation()))
					then
						plan = nil
					else
						plan.targetLoc = ComputeInterceptLoc(target, enemyAncient) or target.lastLoc
					end
				end
			elseif plan.kind == "space_push" then
				if plan.lane == nil or S.IsLaneRazed(plan.lane) or S.GetLaneTier(plan.lane) >= 3 then
					plan = nil
				else
					local lf = GetLaneFrontLocation(myTeam, plan.lane, 0)
					local enemiesNearLane, farOrDeadSp = 0, 0
					for _, enemy in pairs(State.enemies) do
						if not enemy.alive then farOrDeadSp = farOrDeadSp + 1
						elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
							local dLf = J.GetDistance(enemy.lastLoc, lf)
							if dLf <= 2500 then enemiesNearLane = enemiesNearLane + 1 elseif dLf >= 3400 then farOrDeadSp = farOrDeadSp + 1 end
						end
					end
					local unsafeSp = (S.IsLaneLocationSafeToFarm ~= nil and not S.IsLaneLocationSafeToFarm(plan.lane, lf))
						or (S.GetLocationControlInfo ~= nil and S.GetLocationControlInfo(lf).isEnemySide == true)
					if enemiesNearLane >= 2 or (unsafeSp and farOrDeadSp < 4) then plan = nil else plan.targetLoc = lf end
				end
			elseif plan.kind == "invade_jungle" then
				local invader = FindEnemyInvadingOurCores(ourAncient, enemyAncient)
				if invader ~= nil then
					plan = nil
				elseif aliveSquadCount > 0 then
					local areaFight = S.EvaluateAreaFight(Vector(sx / aliveSquadCount, sy / aliveSquadCount, 128), 2200)
					if areaFight.enemyCount >= 2 and areaFight.ratio < 0.78 then plan = nil end
				end
			end
			if plan ~= nil then State.gankPlan = plan; return plan end
			-- Record end-time cooldowns so a 55s invade_jungle NEVER re-triggers back-to-back with 0s farm break!
			if State.gankPlan ~= nil then
				if State.gankPlan.kind == "invade_jungle" then State.lastJungleInvadeAt = now end
				for _, spid in ipairs(State.gankPlan.squadList or {}) do
					local spA = State.allies[spid]
					if spA ~= nil and spA.pos == 1 then State.lastPos1GankEndedAt = now
					elseif spA ~= nil and spA.pos == 2 and State.gankPlan.kind == "invade_jungle" then State.lastPos2GankEndedAt = now end
				end
			end
		end

		local behindMid, teamPower = S.IsTeamBehind(), S.EvaluateTeamCombatPower()
		local aliveEnemies = aliveEnemiesNow
		local midHuntDefault = (now >= (turbo and 6 * 60 or 10 * 60)) and (now <= (turbo and 20 * 60 or 32 * 60)) and (aliveEnemies >= 5)
		local chosen = nil

		-- Priority A0: Own-Jungle Counter-Gank (`反抓`) — Bug #2 fix: explicit if/else (avoid Lua `and false or` ternary trap!)
		local invader, invaderCount = FindEnemyInvadingOurCores(ourAncient, enemyAncient)
		local canCounterGank = false
		if invader ~= nil then
			if behindMid then
				canCounterGank = (aliveAlliesNow >= 4 and aliveAlliesNow >= aliveEnemiesNow and not enemyHasAegisNow)
			else
				canCounterGank = (aliveAlliesNow >= 3 and aliveAlliesNow >= aliveEnemiesNow - 1)
			end
		end
		if canCounterGank then
			local fogCntA0 = 0
			for oPid, other in pairs(State.enemies) do
				if oPid ~= invader.pid and other.alive and (other.lastSeenAgo or 0) >= 3.5 then fogCntA0 = fogCntA0 + 1 end
			end
			local invExtraA0 = math.max(0, invaderCount - 1) + ((fogCntA0 >= 2) and 1 or 0)
			local invPower = S.ComputeHeroPower(invader.nw, invader.level, math.max(0.5, invader.hp)) * math.max(1, invaderCount * 0.75)
			local sq, sqList, sqPow = BuildGankSquad("counter_gank", invader.lastLoc, invader, invExtraA0, behindMid)
			if sq ~= nil then
				chosen = { kind = "counter_gank", lane = nil, targetPid = invader.pid, targetLoc = ComputeInterceptLoc(invader, enemyAncient) or invader.lastLoc, targetPower = invPower, squad = sq, squadList = sqList, squadPower = sqPow, is41Split = false }
			end
		end

		-- Priority A1: Visible / recently seen isolated hero (NEVER hunt across map while down heroes or under base siege!)
		local nwLeadA1 = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		local enemySiegingA1 = false
		for _, sl in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
			local tw = GetTower(myTeam, sl)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() and #J.GetLastSeenEnemiesNearLoc(tw:GetLocation(), 1900) >= 3 then
				enemySiegingA1 = true; break
			end
		end
		local blockOffenseHunt = enemySiegingA1 or (aliveAlliesNow < 4) or (aliveAlliesNow < aliveEnemiesNow) or (enemyHasAegisNow and nwLeadA1 < 3500)
		if chosen == nil and not blockOffenseHunt then
			local bestTarget = nil
			local bestScore = -1
			local bestIs41Split = false
			local bestNearbyEnemyAllies = 0
			for pid, enemy in pairs(State.enemies) do
				if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 14.0 then
					if not IsNearEnemyFortification(enemy.lastLoc, enemyAncient) then
						local nearbyEnemyAllies = CountOtherEnemiesNear(pid, enemy.lastLoc, 2200)
						if nearbyEnemyAllies <= 1 then
							local farVisibleEnemies = 0
							for oPid, other in pairs(State.enemies) do
								if oPid ~= pid and other.alive and other.lastLoc ~= nil and (other.lastLoc.x ~= 0 or other.lastLoc.y ~= 0) and other.lastSeenAgo <= 14.0 then
									if J.GetDistance(other.lastLoc, enemy.lastLoc) >= 3200 then
										farVisibleEnemies = farVisibleEnemies + 1
									end
								end
							end
							local is41Split = (nearbyEnemyAllies == 0) and (farVisibleEnemies >= 2)
							local splitMul = is41Split and 1.85 or (nearbyEnemyAllies == 0 and 1.60 or 0.90)
							local ehpPenalty = 1.0
							if enemy.unit ~= nil and not enemy.unit:IsNull() and enemy.unit:IsAlive() and enemy.unit:CanBeSeen() then
								local eHpNow = enemy.unit:GetHealth() or 0
								if eHpNow >= 2200 and (enemy.hp or 1.0) >= 0.75 then ehpPenalty = 0.65 end
							end
							if enemy.hasBKB and (enemy.hp or 1.0) >= 0.70 then ehpPenalty = ehpPenalty * 0.78 end
							local score = math.max(2500, enemy.nw) * splitMul * ehpPenalty
							if score > bestScore then
								bestScore = score
								bestTarget = enemy
								bestIs41Split = is41Split
								bestNearbyEnemyAllies = nearbyEnemyAllies
							end
						end
					end
				end
			end
			if bestTarget ~= nil then
				local tPower = S.ComputeHeroPower(bestTarget.nw, bestTarget.level, math.max(0.5, bestTarget.hp))
				-- Account for unspotted fog teammates unless target is visibly 4+1 split across the map!
				local fogMissingH = 0
				for oPid, other in pairs(State.enemies) do
					if oPid ~= bestTarget.pid and other.alive and (other.lastSeenAgo or 0) >= 3.5 then fogMissingH = fogMissingH + 1 end
				end
				-- Count nearby alive human core backing up the play (fixes 29:00 4+1 reluctance vs 2 exposed enemies!)
				local humanBackupNear = false
				for _, al in pairs(State.allies) do
					if al.alive and al.isHuman and al.loc ~= nil and J.GetDistance(al.loc, bestTarget.lastLoc) <= 2800 then humanBackupNear = true; break end
				end
				local huntFogExtra = (not bestIs41Split and not humanBackupNear and fogMissingH >= 2) and 1 or 0
				local sq, sqList, sqPow = BuildGankSquad("hunt_hero", bestTarget.lastLoc, bestTarget, bestNearbyEnemyAllies + huntFogExtra, behindMid)
				if sq ~= nil then
					chosen = {
						kind = "hunt_hero", lane = nil, targetPid = bestTarget.pid,
						targetLoc = ComputeInterceptLoc(bestTarget, enemyAncient) or bestTarget.lastLoc,
						targetPower = tPower, squad = sq, squadList = sqList, squadPower = sqPow, is41Split = bestIs41Split,
					}
				end
			end
		end

		-- Priority B (Enemy-Jungle Farm-Invasion — Dynamic 5->4->3->2->1):
		local aliveAlliesInv, enemySiegingBase = 0, false
		for _, ally in pairs(State.allies) do if ally.alive then aliveAlliesInv = aliveAlliesInv + 1 end end
		for _, sl in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
			local tw = GetTower(myTeam, sl)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() and #J.GetLastSeenEnemiesNearLoc(tw:GetLocation(), 1900) >= 3 then enemySiegingBase = true; break end
		end
		local enemyHasAegis = S.DoesEnemyTeamHaveAegis and S.DoesEnemyTeamHaveAegis() or false
		local nwLeadB = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		local blockInvade = enemySiegingBase or (aliveAlliesInv < 4) or (aliveAlliesInv < aliveEnemies) or (enemyHasAegis and nwLeadB < 3500)
		if chosen == nil and not blockInvade and (midHuntDefault or behindMid or teamPower.ratio >= 0.75) then
			local invadeStart = turbo and (6 * 60) or (10 * 60)
			local invadeCD = State.lastInvadeHadCarry and 75.0 or (behindMid and 42.0 or 55.0)
			local maxMissingNW, bestMissingLoc, maxMissingPower = -1, nil, 0
			for _, enemy in pairs(State.enemies) do
				if enemy.alive and enemy.lastSeenAgo >= 3.0 then
					local p = S.ComputeHeroPower(enemy.nw, enemy.level, 1.0)
					if p > maxMissingPower then maxMissingPower = p end
					if (enemy.nw or 0) > maxMissingNW then
						maxMissingNW = enemy.nw or 0
						if enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 45.0 then
							bestMissingLoc = enemy.lastLoc
						end
					end
				end
			end
			-- Anchor enemy-jungle sweep to OUR alive squad's centroid (only bias toward bestMissingLoc if nearby <=5500u)
			-- so our team stops ping-ponging 11,000u Top <-> Bot every 45 seconds!
			local sx, sy, sCnt = 0, 0, 0
			for _, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil and (behindMid or ally.pos >= 3) then
					sx, sy, sCnt = sx + ally.loc.x, sy + ally.loc.y, sCnt + 1
				end
			end
			local squadCenter = (sCnt > 0) and Vector(sx / sCnt, sy / sCnt, 0) or nil
			local anchorLoc = squadCenter
			if bestMissingLoc ~= nil and (squadCenter == nil or J.GetDistance(bestMissingLoc, squadCenter) <= 5500) then
				anchorLoc = bestMissingLoc
			end
			if now >= invadeStart and (now - State.lastJungleInvadeAt) >= invadeCD and not enemyGroupPushingNow then
				local botLv = (bot ~= nil and not bot:IsNull()) and bot:GetLevel() or 10
				local safeRoute = S.PickSafeInvadeRouteForSquad and S.PickSafeInvadeRouteForSquad(myTeam, squadCenter) or nil
				local spot = PickEnemyJungleCamp(myTeam, enemyAncient, anchorLoc, nil, botLv)
				if spot == nil and safeRoute ~= nil and safeRoute.camps ~= nil then
					spot = safeRoute.camps[1]
				end
				if spot ~= nil then
					local tPower = math.max(maxMissingPower, 6000)
					local sq, sqList, sqPow = BuildGankSquad("invade_jungle", spot, nil, 0, behindMid)
					local hasCoreSq = false
					for _, spid in ipairs(sqList or {}) do
						if State.allies[spid] ~= nil and (State.allies[spid].pos or 5) <= 3 then hasCoreSq = true; break end
					end
					if sq ~= nil and #sqList >= (aliveAlliesInv < 5 and 3 or 2) and (aliveAlliesInv >= 5 or hasCoreSq) then
						State.lastJungleInvadeAt = now
						local hasCarry = false
						for _, spid in ipairs(sqList) do
							if State.allies[spid] ~= nil and (State.allies[spid].pos or 5) <= 2 then hasCarry = true; break end
						end
						State.lastInvadeHadCarry = hasCarry
						chosen = {
							kind = "invade_jungle", lane = nil, targetPid = nil, targetLoc = spot, targetPower = tPower,
							squad = sq, squadList = sqList, squadPower = sqPow,
							routeWaypoints = safeRoute and safeRoute.waypoints or nil,
						}
					end
				end
			end
		end

		if chosen == nil and not blockInvade and not enemyGroupPushingNow and now >= (State.lastSpacePushEndedAt or -100) + 45.0 and (behindMid or midHuntDefault or teamPower.ratio < 0.98) then
			local visibleLocs, deadEnemies = {}, 0
			for _, enemy in pairs(State.enemies) do
				if not enemy.alive then deadEnemies = deadEnemies + 1
				elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then visibleLocs[#visibleLocs + 1] = enemy.lastLoc end
			end
			local p3LocSp = nil
			for _, al in pairs(State.allies) do if al.alive and al.pos == 3 and al.loc ~= nil then p3LocSp = al.loc; break end end
			if (#visibleLocs + deadEnemies) >= 2 then
				local bestLane, bestLaneLoc, bestSpScore = nil, nil, -999999
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					if S.GetLaneTier(ln) <= 2 then
						local lf, minD, awayCount = GetLaneFrontLocation(myTeam, ln, 0), 99999, deadEnemies
						for _, eloc in ipairs(visibleLocs) do
							local d = J.GetDistance(lf, eloc)
							if d < minD then minD = d end
							if d >= 3400 then awayCount = awayCount + 1 end
						end
						local unsafeSpC = (S.IsLaneLocationSafeToFarm ~= nil and not S.IsLaneLocationSafeToFarm(ln, lf))
							or (S.GetLocationControlInfo ~= nil and S.GetLocationControlInfo(lf).isEnemySide == true)
						local p3DistSp = (p3LocSp ~= nil and lf ~= nil) and J.GetDistance(p3LocSp, lf) or 4000
						if awayCount >= (unsafeSpC and 4 or 2) and minD >= 3200 and p3DistSp <= 6200 then
							local spScore = math.min(minD, 8500) - p3DistSp * 0.85
							if spScore > bestSpScore then bestSpScore, bestLane, bestLaneLoc = spScore, ln, lf end
						end
					end
				end
				if bestLane ~= nil and bestLaneLoc ~= nil then
					local sq, sqList, sqPow = BuildGankSquad("space_push", bestLaneLoc, nil, 0, behindMid)
					if sq ~= nil then chosen = { kind = "space_push", lane = bestLane, targetPid = nil, targetLoc = bestLaneLoc, targetPower = 1, squad = sq, squadList = sqList, squadPower = sqPow } end
				end
			end
		end

		if chosen == nil then State.gankPlan = nil; return nil end

		-- Detect Smoke of Deceit carrier inside the squad so 3-man Pos 3/4/5 squad rallies & pops smoke safely!
		local smokeCarrierPid, alreadySmoked = nil, false
		if chosen.kind ~= "space_push" then
			for _, mPid in ipairs(chosen.squadList or {}) do
				local mate = State.allies[mPid]
				if mate ~= nil and mate.unit ~= nil and not mate.unit:IsNull() then
					if mate.unit:HasModifier('modifier_smoke_of_deceit') then alreadySmoked = true end
					if smokeCarrierPid == nil and FindSmokeInAnySlot(mate.unit) ~= nil then smokeCarrierPid = mPid end
				end
			end
		end
		local minSmokeTimeS = turbo and (8 * 60) or (14 * 60)
		local wantSmoke = (now >= minSmokeTimeS) and (smokeCarrierPid ~= nil) and (not alreadySmoked) and (#(chosen.squadList or {}) >= 3)
		local smokeRallyLoc = wantSmoke and ComputeSafeSmokeRallyLoc(chosen.squadList, chosen.targetLoc) or nil
		local safeRiverRally = (chosen.kind == "invade_jungle" or chosen.kind == "hunt_hero") and ComputeSafeSmokeRallyLoc(chosen.squadList, chosen.targetLoc) or nil
		-- Highground-to-lowland flank waypoint (Golden Cliff) for unsmoked main-jungle invasions!
		local flankWaypoint = nil
		if chosen.kind == "invade_jungle" and chosen.targetLoc ~= nil then
			local cliff = (GetOpposingTeam() == TEAM_DIRE) and Vector(1020, 3568, 256) or Vector(-1289, -4351, 256)
			if J.GetDistance(chosen.targetLoc, cliff) <= 2500 and not IsNearEnemyFortification(cliff, enemyAncient) then
				flankWaypoint = cliff
			end
		end

		State.gankPlan = {
			kind = chosen.kind, lane = chosen.lane, targetPid = chosen.targetPid, targetLoc = chosen.targetLoc,
			targetPower = chosen.targetPower, squad = chosen.squad, squadList = chosen.squadList,
			squadPower = chosen.squadPower, is41Split = chosen.is41Split == true,
			wantSmoke = wantSmoke, smokeCarrierPid = smokeCarrierPid, smokeRallyLoc = smokeRallyLoc,
			invadeRallyLoc = safeRiverRally, flankWaypoint = flankWaypoint, routeWaypoints = chosen.routeWaypoints,
			smokePopped = alreadySmoked,
			smokeWaitUntil = wantSmoke and (now + 15.0) or -1, visitedCamps = {}, visitedMin = math.floor(now / 60),
			createdAt = now, expiresAt = now + (chosen.kind == "invade_jungle" and 55.0 or (wantSmoke and 34.0 or (chosen.kind == "space_push" and 45.0 or 26.0))),
		}
		if chosen.kind == "space_push" then State.lastSpacePushEndedAt = now + 45.0 end

		if chosen.kind == "space_push" and chosen.lane ~= nil then
			local fmt = Localization.Get('say_space_push')
			if fmt then common.SendTeamChatOnce(bot, 'space_push_call', string.format(fmt, common.GetLaneDisplayName(chosen.lane)), 55) end
		elseif wantSmoke then
			local smokeMsg = Localization.Get('say_smoke_gank_squad') or Localization.Get('say_gank_squad')
			if smokeMsg then common.SendTeamChatOnce(bot, 'gank_squad_call', smokeMsg, 50) end
		else
			local gankMsg = Localization.Get('say_gank_squad')
			if gankMsg then common.SendTeamChatOnce(bot, 'gank_squad_call', gankMsg, 50) end
		end

		return State.gankPlan
	end

	function S.GetBotGankOrder(bot)
		if bot == nil or not bot:IsAlive() then return { active = false, desire = 0 } end
		local plan = RefreshGankPlan(bot)
		if plan == nil then return { active = false, desire = 0 } end
		local pid = bot:GetPlayerID()
		if not plan.squad[pid] or J.GetHP(bot) < 0.42 then return { active = false, desire = 0 } end

		local now, isSmoked = DotaTime(), bot:HasModifier('modifier_smoke_of_deceit')
		if isSmoked then plan.smokePopped = true
		else
			for _, matePid in ipairs(plan.squadList) do
				local mate = State.allies[matePid]
				if mate ~= nil and mate.unit ~= nil and not mate.unit:IsNull() and mate.unit:HasModifier('modifier_smoke_of_deceit') then plan.smokePopped = true; break end
			end
		end

		local distToTarget, squadmatesNear = GetUnitToLocationDistance(bot, plan.targetLoc), 0
		for _, matePid in ipairs(plan.squadList) do
			if matePid ~= pid then
				local mate = State.allies[matePid]
				if mate ~= nil and mate.alive and mate.loc ~= nil and J.GetDistance(bot:GetLocation(), mate.loc) <= 1600 then squadmatesNear = squadmatesNear + 1 end
			end
		end

		local smokeActive, rallyCenter = (plan.wantSmoke == true) and (not plan.smokePopped) and (now <= (plan.smokeWaitUntil or -1)), plan.smokeRallyLoc
		if plan.smokeCarrierPid ~= nil then
			local carrier = State.allies[plan.smokeCarrierPid]
			if carrier ~= nil and carrier.alive and carrier.loc ~= nil then
				if J.GetDistance(carrier.loc, plan.targetLoc) >= 1450 then rallyCenter = carrier.loc end
			else smokeActive = false end
		end

		local squadNearCarrier = 0
		if rallyCenter ~= nil then
			for _, matePid in ipairs(plan.squadList) do
				local mate = State.allies[matePid]
				if mate ~= nil and mate.alive and mate.loc ~= nil and J.GetDistance(mate.loc, rallyCenter) <= 900 then squadNearCarrier = squadNearCarrier + 1 end
			end
		end

		-- Full-squad synchronization: 3-man waits for all 3, 4-man waits for all 4, 5-man waits for >=4!
		local aliveInSquad = 0
		for _, matePid in ipairs(plan.squadList) do
			local mate = State.allies[matePid]
			if mate ~= nil and mate.alive and (mate.hp or 1.0) >= 0.42 then aliveInSquad = aliveInSquad + 1 end
		end
		local neededNear = (plan.kind == "invade_jungle" and S.IsTeamBehind() and aliveInSquad >= 4)
			and (aliveInSquad - 1) or math.min(3, math.max(1, aliveInSquad - 1))
		local freeSoloKill = false
		if plan.kind == "hunt_hero" and plan.targetPid ~= nil and distToTarget <= 750 then
			local tgt = State.enemies[plan.targetPid]
			if tgt ~= nil and tgt.alive and tgt.unit ~= nil and not tgt.unit:IsNull() and tgt.unit:CanBeSeen()
			and J.GetHP(tgt.unit) < 0.30 and CountOtherEnemiesNear(plan.targetPid, tgt.lastLoc, 1600) == 0 then
				freeSoloKill = true
			end
		end
		local rallyTimedOut = (now - (plan.createdAt or now)) > 18.0
		local shouldWaitForSquad = (not freeSoloKill) and (not rallyTimedOut) and (squadmatesNear < neededNear)
			and ((plan.kind == "invade_jungle") or (plan.kind == "hunt_hero")
				or (plan.kind == "counter_gank" and #plan.squadList >= 3 and (distToTarget > 900 or squadmatesNear == 0))
				or (plan.kind == "space_push" and distToTarget < 1300))
		local dynRallyLoc = plan.invadeRallyLoc or plan.smokeRallyLoc
		if shouldWaitForSquad and (plan.kind == "hunt_hero" or plan.kind == "counter_gank") and plan.targetLoc ~= nil then
			local ourAncD, enAncD, ftn = GetAncient(GetTeam()), GetAncient(GetOpposingTeam()), J.GetTeamFountain()
			local targetOnEnemySide = ourAncD ~= nil and enAncD ~= nil
				and J.GetDistance(plan.targetLoc, enAncD:GetLocation()) < J.GetDistance(plan.targetLoc, ourAncD:GetLocation())
			if not targetOnEnemySide and ftn ~= nil then
				local cand = J.VectorTowards(plan.targetLoc, ftn, 950)
				if IsNearEnemyFortification(cand, enAncD) then cand = J.VectorTowards(cand, ftn, 650) end
				dynRallyLoc = cand
			end
		end
		local desire = (plan.kind == "counter_gank") and 0.90
			or ((plan.kind == "hunt_hero") and 0.86 or (plan.kind == "invade_jungle" and 0.82 or 0.80))

		return {
			active = true, kind = plan.kind, lane = plan.lane, targetPid = plan.targetPid,
			targetLoc = plan.targetLoc, rallyLoc = dynRallyLoc, flankWaypoint = plan.flankWaypoint,
			routeWaypoints = plan.routeWaypoints,
			shouldWaitForSquad = shouldWaitForSquad, squadCount = #plan.squadList, wantSmoke = smokeActive,
			smokeCarrierPid = plan.smokeCarrierPid, smokeRallyLoc = rallyCenter, squadNearCarrier = squadNearCarrier,
			isSmoked = isSmoked, is41Split = plan.is41Split == true, isBehind = S.IsTeamBehind(), desire = desire,
		}
	end

	function S.IsInGankSquad(bot)
		if bot == nil or State.gankPlan == nil then return false end
		if DotaTime() > State.gankPlan.expiresAt then return false end
		return State.gankPlan.squad[bot:GetPlayerID()] == true
	end
end

return M
