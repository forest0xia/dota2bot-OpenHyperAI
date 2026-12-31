-- ============================================================================
-- strategy/tracker_combat.lua
-- Live economy/respawn tracker and unified combat power model.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local CounterItems = require(GetScriptDirectory() .. '/FunLib/aba_counter_items')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 1. Live Economy & Respawn Tracker (cached every 0.5s)
	-- ============================================================================
	function S.UpdateTracker()
		local now = DotaTime()
		if S.UpdateHazards ~= nil then S.UpdateHazards() end
		if now - State.lastTrackerUpdate < 0.5 then
			return State
		end
		State.lastTrackerUpdate = now

		local myTeam = GetTeam()
		local enemyTeam = GetOpposingTeam()
		local turbo = common.IsTurbo()

		local memberByPid = {}
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() then
				local mPid = m:GetPlayerID()
				if mPid ~= nil then
					memberByPid[mPid] = m
				end
			end
		end

		local allyPlayers = GetTeamPlayers(myTeam) or {}
		for i = 1, #allyPlayers do
			local pid = allyPlayers[i]
			local member = (pid ~= nil and memberByPid[pid]) or GetTeamMember(i)
			if member ~= nil and not member:IsNull() then
				pid = member:GetPlayerID()
				local alive = member:IsAlive()
				local level = member:GetLevel() or 1
				local nw = (member.GetNetWorth and member:GetNetWorth()) or 0
				if nw < 0 then nw = 0 end
				local invCost = common.GetInventoryCost(member)
				if invCost > nw then nw = invCost end
				local fullRespawn = (not alive and member.GetRespawnTime) and member:GetRespawnTime() or nil
				local reviveTime = common.TrackRespawn(pid, alive, level, fullRespawn)
				local curHp = J.GetHP(member)
				if alive then
					common.RecordBotHpSample(pid, curHp, now)
				else
					State.hpSamples[pid] = nil
				end

				local hasAegis = (member:FindItemSlot('item_aegis') >= 0)
				State.allies[pid] = {
					pid = pid,
					unit = member,
					nw = nw,
					level = level,
					alive = alive,
					reviveTime = reviveTime,
					hasAegis = hasAegis,
					hasBoT = common.UnitHasBootsOfTravel(member),
					canTP = common.UnitCanTeleportSoon(member),
					isHuman = not member:IsBot(),
					pos = J.GetPosition(member),
					loc = member:GetLocation(),
					hp = curHp,
					mp = J.GetMP(member),
				}
			elseif pid ~= nil then
				local alive = IsHeroAlive(pid)
				local level = GetHeroLevel(pid) or 1
				local reviveTime = common.TrackRespawn(pid, alive, level, nil)
				local prev = State.allies[pid]
				State.allies[pid] = {
					pid = pid,
					unit = nil,
					nw = prev and prev.nw or (1000 + level * 650),
					level = level,
					alive = alive,
					reviveTime = reviveTime,
					hasAegis = alive and (prev and prev.hasAegis or false) or false,
					hasBoT = prev and prev.hasBoT or false,
					canTP = false,
					isHuman = not IsPlayerBot(pid),
					pos = prev and prev.pos or 3,
					loc = nil,
					hp = alive and 1.0 or 0,
					mp = alive and 1.0 or 0,
				}
			end
		end

		local visibleEnemies = {}
		for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
			if J.IsValidHero(enemy)
			and not J.IsSuspiciousIllusion(enemy)
			and not enemy:HasModifier('modifier_arc_warden_tempest_double')
			and not string.find(enemy:GetUnitName(), 'lone_druid_bear')
			and not J.IsMeepoClone(enemy)
			then
				local pid = enemy:GetPlayerID()
				if pid ~= nil then
					visibleEnemies[pid] = enemy
				end
			end
		end

		local enemyPlayers = GetTeamPlayers(enemyTeam) or {}
		for _, pid in ipairs(enemyPlayers) do
			local alive = IsHeroAlive(pid)
			local level = GetHeroLevel(pid) or 1
			local reviveTime = common.TrackRespawn(pid, alive, level, nil)
			local prev = State.enemies[pid]
			local kills = (GetHeroKills and GetHeroKills(pid)) or 0
			local assists = (GetHeroAssists and GetHeroAssists(pid)) or 0
			local fallbackBase = 450 + level * 320 + kills * 200 + assists * 80
			local lastSeenNW = (prev and prev.lastSeenNW and prev.lastSeenNW > 0) and prev.lastSeenNW or fallbackBase
			local lastNWTime = prev and prev.lastNWTime or now
			local nw = lastSeenNW

			local vis = visibleEnemies[pid]
			local hp = alive and (prev and prev.hp or 1.0) or 0
			if vis ~= nil then
				-- NEVER call vis:GetNetWorth() on enemies (server.dll @ 0x1824dd730 prints a warning and returns -1).
				-- Use J.GetEstimatedNetWorth(vis) which reads visible slots 0..8, consumed Scepter/Shard/Moon Shard,
				-- and public scoreboard KDA/level with zero C++ warnings.
				local measured = J.GetEstimatedNetWorth(vis)
				if measured > 0 then
					lastSeenNW = measured
					nw = measured
					lastNWTime = now
				end
				hp = J.GetHP(vis)
			else
				-- Non-compounding fog growth estimate from lastSeenNW without overwriting real observed NW with inflated floors
				local dtFog = math.max(0, now - lastNWTime)
				local fogBonus = 0
				if alive and dtFog > 5 then
					local gps = turbo and 11 or ((level >= 8) and 6.5 or 4.0)
					fogBonus = math.min(dtFog, 85) * gps
				end
				nw = lastSeenNW + fogBonus
				if alive and dtFog > 8 then
					hp = math.min(1.0, hp + 0.05)
				end
			end

			local lastLoc = nil
			local lastSeenAgo = 999
			if vis ~= nil then
				lastLoc = vis:GetLocation()
				lastSeenAgo = 0
			else
				local info = GetHeroLastSeenInfo(pid)
				if info ~= nil and info[1] ~= nil then
					local locCandidate = info[1].location
					if locCandidate ~= nil and (locCandidate.x ~= 0 or locCandidate.y ~= 0) then
						lastLoc = locCandidate
						lastSeenAgo = info[1].time_since_seen or 999
					end
				end
			end

			local hasAegis = false
			local hasBKB = (prev and prev.hasBKB) or false
			local aegisUntil = (prev and prev.aegisUntil) or -100
			if not alive then
				aegisUntil = -100
			elseif vis ~= nil then
				if vis:FindItemSlot('item_aegis') >= 0 then
					hasAegis = true
					if aegisUntil < now then aegisUntil = now + 295.0 end
				else
					aegisUntil = -100
				end
				if vis:FindItemSlot('item_black_king_bar') >= 0 then
					hasBKB = true
				end
			elseif now < aegisUntil then
				hasAegis = true
			end

			State.enemies[pid] = {
				pid = pid,
				unit = vis,
				nw = nw,
				lastSeenNW = lastSeenNW,
				alive = alive,
				reviveTime = reviveTime,
				hasAegis = hasAegis,
				hasBKB = hasBKB,
				aegisUntil = aegisUntil,
				lastNWTime = lastNWTime,
				lastLoc = lastLoc,
				lastSeenAgo = lastSeenAgo,
				level = level,
				hp = hp,
			}
		end

		-- Update team total NW & stalemate clock (neither side leading/trailing by >4000 gold)
		local sumAlly = 0
		for _, ally in pairs(State.allies) do
			sumAlly = sumAlly + (ally.nw or 0)
		end
		local sumEnemy = 0
		for _, enemy in pairs(State.enemies) do
			sumEnemy = sumEnemy + (enemy.nw or 0)
		end
		State.totalAllyNW = sumAlly
		State.totalEnemyNW = sumEnemy
		-- Only track mid-game stalemate clock after laning phase ends (12m normal / 6m Turbo),
		-- so normal laning parity never falsely triggers a 14:00 "stalemate" Roshan with Lv 7 heroes.
		local stalemateStart = turbo and (6 * 60) or (12 * 60)
		if now >= stalemateStart and math.abs(sumAlly - sumEnemy) <= 4000 then
			if State.stalemateSince == nil then
				State.stalemateSince = now
			end
		else
			State.stalemateSince = nil
		end

		-- Track allies who died during an active Tormentor window so they immediately TP after respawning
		local torFirstSpawn = turbo and (7.5 * 60) or (15 * 60)
		local torInterval = turbo and (5 * 60) or (10 * 60)
		local torNextSpawn = (State.tormentorKilledCount == 0) and torFirstSpawn or (State.tormentorLastKillTime + torInterval)
		local torWindowOpen = (now >= torNextSpawn - 60.0) and (State.tormentorKilledCount == 0 or (sumAlly - sumEnemy) < 14000)
		if torWindowOpen then
			local fountain = J.GetTeamFountain()
			for pid, ally in pairs(State.allies) do
				if not ally.alive then
					State.tormentorPendingRespawnTP[pid] = true
				elseif State.tormentorPendingRespawnTP[pid] and ally.loc ~= nil and fountain ~= nil then
					if J.GetDistance(ally.loc, fountain) > 2200 then
						State.tormentorPendingRespawnTP[pid] = nil
					end
				end
			end
		else
			State.tormentorPendingRespawnTP = {}
			State.tormentorHealFlags = {}
		end

		-- Passively monitor Tormentor death / empty-pit vision even when our team is NOT locked onto Tormentor
		-- (fixes seeing the enemy kill Tormentor under vision/wards while still believing it is alive!).
		if S.MonitorTormentorLifecycle ~= nil then
			S.MonitorTormentorLifecycle(now, false)
		end

		-- Detect enemy Roshan kill EVEN IN FOG: if Roshan transitions alive -> dead while no ally owns Aegis,
		-- assume enemy team holds Aegis for up to 5 minutes so we don't blindly invade into an enemy Aegis!
		local roshAliveNow = J.IsRoshanAlive()
		local allyHasAegisNow = false
		for _, ally in pairs(State.allies) do
			if ally.alive and ally.hasAegis then allyHasAegisNow = true; break end
		end
		if State.prevRoshAlive == true and not roshAliveNow and not allyHasAegisNow and not S.IsRoshanCommitted() then
			State.enemyTeamAegisUntil = now + 295.0
		elseif roshAliveNow or allyHasAegisNow then
			State.enemyTeamAegisUntil = -100
		end
		State.prevRoshAlive = roshAliveNow

		-- Periodically check whether a collapsed bot Mid laner has fallen behind sidelanes and should swap lanes
		if S.EvaluateMidLaneSwap ~= nil and (now - (State.midSwapLastEval or -100)) >= 3.0 then
			State.midSwapLastEval = now
			S.EvaluateMidLaneSwap(nil, true)
		end

		return State
	end

	function S.DoesEnemyTeamHaveAegis()
		S.UpdateTracker()
		local now = DotaTime()
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.hasAegis then return true end
		end
		return now < (State.enemyTeamAegisUntil or -100)
	end

	function S.GetTeamEconomySummary()
		S.UpdateTracker()
		local now = DotaTime()
		return {
			totalAllyNW = math.floor(State.totalAllyNW),
			totalEnemyNW = math.floor(State.totalEnemyNW),
			totalLead = math.floor(State.totalAllyNW - State.totalEnemyNW),
			stalemateDuration = State.stalemateSince and math.max(0, now - State.stalemateSince) or 0,
		}
	end

	local function IsCasterOrSpellReliant(ally)
		if ally == nil then return false end
		local u = ally.unit
		local uName = (u ~= nil and not u:IsNull()) and u:GetUnitName() or ""
		if uName == "npc_dota_hero_huskar" then return false end
		if (ally.pos or 5) >= 4 or uName == "npc_dota_hero_nevermore" then return true end
		if u ~= nil and not u:IsNull() and u.GetPrimaryAttribute and u:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT then
			return true
		end
		return false
	end

	-- Unified Live Effective NW (counts ONLY alive or soon-reviving heroes; Aegis carrier = 2.0x NW!):
	-- Critically battered (<35% HP) or OOM caster allies are sharply discounted so post-fight/post-Roshan
	-- half-dead heroes are not counted as full combat strength; dead enemies ramp over 12s (long march
	-- revivals are explicitly added by BuildPushSquad's travel+wave+siege budget!).
	function S.GetEffectiveTeamNW()
		S.UpdateTracker()
		local allyLiveNW, enemyLiveNW = 0, 0
		local aliveAllies, aliveEnemies = 0, 0
		local aegisAllyPid, aegisAllyNW = nil, 0
		for pid, ally in pairs(State.allies) do
			local mult = ally.hasAegis and 2.0 or 1.0
			if ally.alive then
				local hp = ally.hp or 1.0
				local mp = ally.mp or 1.0
				local hpWeight = 1.0
				if hp < 0.35 then
					hpWeight = math.max(0.10, hp * 0.60)
				elseif hp < 0.55 then
					hpWeight = 0.35 + (hp - 0.35) * 2.5
				elseif hp < 0.70 then
					hpWeight = 0.85 + (hp - 0.55)
				end
				if ally.hasAegis then hpWeight = math.max(0.75, hpWeight) end
				local mpWeight = 1.0
				if mp < 0.18 then
					mpWeight = IsCasterOrSpellReliant(ally) and (0.40 + mp * 2.0) or (0.75 + mp)
				end
				allyLiveNW = allyLiveNW + (ally.nw or 0) * mult * hpWeight * mpWeight
				aliveAllies = aliveAllies + 1
				if ally.hasAegis then
					aegisAllyPid = pid
					aegisAllyNW = ally.nw or 0
				end
			elseif ally.hasBoT and (ally.reviveTime or 999) < 10.0 then
				allyLiveNW = allyLiveNW + (ally.nw or 0) * ((10.0 - ally.reviveTime) / 10.0)
			elseif (ally.reviveTime or 999) < 8.0 then
				allyLiveNW = allyLiveNW + (ally.nw or 0) * ((8.0 - ally.reviveTime) / 8.0) * 0.65
			end
		end
		for _, enemy in pairs(State.enemies) do
			local mult = enemy.hasAegis and 2.0 or 1.0
			if enemy.alive then
				enemyLiveNW = enemyLiveNW + (enemy.nw or 0) * mult
				aliveEnemies = aliveEnemies + 1
			elseif (enemy.reviveTime or 999) < 12.0 then
				enemyLiveNW = enemyLiveNW + (enemy.nw or 0) * ((12.0 - enemy.reviveTime) / 12.0)
			end
		end
		return {
			allyLiveNW = math.floor(allyLiveNW),
			enemyLiveNW = math.floor(enemyLiveNW),
			liveLead = math.floor(allyLiveNW - enemyLiveNW),
			aliveAllies = aliveAllies,
			aliveEnemies = aliveEnemies,
			deadEnemies = 5 - aliveEnemies,
			aegisAllyPid = aegisAllyPid,
			aegisAllyNW = aegisAllyNW,
			teamHasAegis = (aegisAllyPid ~= nil),
		}
	end

	local HEAVY_PIT_AOE_HEROES = {
		npc_dota_hero_enigma = true, npc_dota_hero_magnataur = true, npc_dota_hero_tidehunter = true,
		npc_dota_hero_earthshaker = true, npc_dota_hero_lich = true, npc_dota_hero_witch_doctor = true,
		npc_dota_hero_jakiro = true, npc_dota_hero_sand_king = true, npc_dota_hero_warlock = true,
		npc_dota_hero_dark_seer = true, npc_dota_hero_phoenix = true, npc_dota_hero_disruptor = true,
		npc_dota_hero_crystal_maiden = true, npc_dota_hero_lina = true, npc_dota_hero_invoker = true,
		npc_dota_hero_winter_wyvern = true, npc_dota_hero_faceless_void = true, npc_dota_hero_ancient_apparition = true,
	}

	-- Compute fastest travel time (sec) for a respawning enemy from enemy fountain to `loc`
	-- based strictly on surviving enemy towers (TP 3s to nearest alive tower + walk vs fountain walk).
	function S.GetEnemyRespawnTravelToLoc(loc)
		if loc == nil then return 15.0 end
		local enemyTeam = GetOpposingTeam()
		local enFountain = J.GetEnemyFountain()
		local walkSec = (enFountain ~= nil) and (J.GetDistance(enFountain, loc) / 370.0) or 26.0
		local minTowerDist = 99999
		for _, slot in ipairs({
			TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3,
			TOWER_MID_1, TOWER_MID_2, TOWER_MID_3,
			TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3,
			TOWER_BASE_1, TOWER_BASE_2,
		}) do
			local tw = GetTower(enemyTeam, slot)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
				local d = J.GetDistance(tw:GetLocation(), loc)
				if d < minTowerDist then minTowerDist = d end
			end
		end
		local tpSec = (minTowerDist < 90000) and (3.0 + minTowerDist / 370.0) or walkSec
		return math.min(walkSec, tpSec)
	end

	-- Evaluate total enemy NW that can ACTUALLY contest Roshan within `finishSec`:
	--   * Alive enemies always count (with Aegis 2x),
	--   * Dead enemies count ONLY if `reviveTime + GetEnemyRespawnTravelToLoc(roshLoc) <= finishSec + 3.0`!
	function S.EvaluateEnemyRoshanContest(roshLoc, finishSec)
		S.UpdateTracker()
		local respawnTravelSec = S.GetEnemyRespawnTravelToLoc(roshLoc)
		local contestNW, contestCount, blockedDead = 0, 0, 0
		local hasHeavyPitAoE = false
		local deadline = (finishSec or 35.0) + 3.0
		for pid, enemy in pairs(State.enemies) do
			local canContest = false
			local mult = enemy.hasAegis and 2.0 or 1.0
			if enemy.alive then
				canContest = true
			else
				local arrivalSec = (enemy.reviveTime or 999) + respawnTravelSec
				if arrivalSec <= deadline then
					canContest = true
				else
					blockedDead = blockedDead + 1
				end
			end
			if canContest then
				contestNW = contestNW + (enemy.nw or 0) * mult
				contestCount = contestCount + 1
				local hName = (GetSelectedHeroName and GetSelectedHeroName(pid)) or (enemy.unit and not enemy.unit:IsNull() and enemy.unit:GetUnitName()) or ""
				if HEAVY_PIT_AOE_HEROES[hName] then hasHeavyPitAoE = true end
			end
		end
		return {
			enemyContestNW = math.floor(contestNW),
			contestCount = contestCount,
			blockedDead = blockedDead,
			respawnTravelSec = respawnTravelSec,
			hasHeavyPitAoE = hasHeavyPitAoE,
		}
	end

	-- Next enemy target tower treated as a virtual defending hero ONLY during push evaluation.
	function S.GetTargetTowerVirtualNW(lane, tier)
		local enemyTeam = GetOpposingTeam()
		if tier >= 4 then
			local t4a = GetTower(enemyTeam, TOWER_BASE_1)
			local t4b = GetTower(enemyTeam, TOWER_BASE_2)
			local aliveT4 = ((t4a ~= nil and not t4a:IsNull() and t4a:IsAlive()) and 1 or 0)
				+ ((t4b ~= nil and not t4b:IsNull() and t4b:IsAlive()) and 1 or 0)
			if aliveT4 >= 2 then return 7500 end
			if aliveT4 == 1 then return 4200 end
			local anc = GetAncient(enemyTeam)
			if anc ~= nil and not anc:IsNull() and anc:CanBeSeen() and J.GetHP(anc) < 0.30 then return 0 end
			return 1500
		end
		local slots = common.LANE_TOWER_SLOTS[lane] or common.LANE_TOWER_SLOTS[LANE_MID]
		local tw = GetTower(enemyTeam, slots[tier])
		if tw == nil or tw:IsNull() or not tw:IsAlive() then
			-- T3 already down -> exposed Barracks still have HG choke/fountain defender advantage
			return (tier == 3) and 2500 or 0
		end
		local baseNW = (tier == 1 and 1400) or (tier == 2 and 2600) or 6000
		if tw:CanBeSeen() then
			local hp = J.GetHP(tw)
			if hp < 0.35 then baseNW = math.floor(baseNW * 0.5) end
		end
		return baseNW
	end

	-- Dynamic Push Squad Allocation (mirrors BuildGankSquad's bottom-up role escalation!):
	function S.BuildPushSquad(lane, tier, objLoc, isStayCheck)
		local eff = S.GetEffectiveTeamNW()
		-- Never launch a NEW push while down heroes or with battered cores vs live enemies!
		if not isStayCheck and not eff.teamHasAegis and eff.aliveEnemies >= 1 then
			if (tier >= 2 and eff.aliveEnemies >= 2 and eff.aliveAllies < eff.aliveEnemies)
			or (tier == 1 and eff.aliveEnemies >= 3 and eff.aliveAllies < eff.aliveEnemies) then
				return nil, nil, eff, 0
			end
			local cSum, cCnt = 0, 0
			for _, ally in pairs(State.allies) do
				if ally.alive and (ally.pos or 5) <= 3 then cSum = cSum + (ally.hp or 1.0); cCnt = cCnt + 1 end
			end
			local minCoreHpP = (tier >= 3) and 0.68 or ((tier == 2) and 0.62 or 0.56)
			if cCnt > 0 and (tier >= 2 or eff.aliveEnemies >= 3) and (cSum / cCnt) < minCoreHpP then return nil, nil, eff, 0 end
		end
		local towerNW = S.GetTargetTowerVirtualNW(lane, tier)
		-- Realistic arrival + siege budget: compute TRUE travel time (TP to nearest allied tower if available,
		-- else honest walk time up to 42s — NEVER pretend a base-bound -16k team can teleport to Dire Mid T2!).
		local extraReviveEnemyNW = 0
		local avgWalkSec = 10.0
		local totalTeamLeadP = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		if objLoc ~= nil then
			local nearestTpLoc = J.GetNearbyLocationToTp and J.GetNearbyLocationToTp(objLoc) or nil
			local tpToObjDist = (nearestTpLoc ~= nil) and J.GetDistance(nearestTpLoc, objLoc) or 99999
			local sumSec, cntD = 0, 0
			for _, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil then
					local dWalk = J.GetDistance(ally.loc, objLoc)
					local tSec = dWalk / 275.0
					if ally.canTP and nearestTpLoc ~= nil and (tpToObjDist + 1600 < dWalk) then
						tSec = math.min(tSec, 3.5 + tpToObjDist / 275.0)
					end
					sumSec = sumSec + math.min(45.0, tSec)
					cntD = cntD + 1
				end
			end
			avgWalkSec = (cntD > 0) and (sumSec / cntD) or 10.0
		end
		-- Behind cross-map punish discipline (C-06 Resolution):
		-- Never walk blindly into 5 alive enemies when behind; if >=2 enemies (e.g. both enemy cores!) are dead
		-- and our live squad NW actually beats the remaining defenseNW, allow punishing the outer tower!
		if not isStayCheck and not eff.teamHasAegis and totalTeamLeadP < -1500 then
			local closeFreeSiege = (eff.deadEnemies >= 3 and avgWalkSec <= 11.0 and eff.aliveAllies >= 3)
			local twoDeadAllowed = (eff.deadEnemies >= 2 and avgWalkSec <= 16.0 and (eff.allyLiveNW >= eff.enemyLiveNW + towerNW))
			local groupedPunish = (eff.aliveAllies >= 4 and (eff.deadEnemies >= 3 or twoDeadAllowed))
			if not closeFreeSiege and not groupedPunish then
				return nil, nil, eff, towerNW
			end
		end
		-- All-5-alive T2 discipline (Invariant I-1 / User Doctrine):
		-- Never drag Pos 1/2 off farm into grinding 5v5 T2 sieges at +2k..+5k lead while all 5 enemies are alive
		-- without Aegis! Farm + 3/4/5 gank first; launch T2 push on >=1-2 pickoffs, Aegis, or >=6.5k real lead!
		if not isStayCheck and tier <= 2 and not eff.teamHasAegis then
			if tier == 2 and eff.deadEnemies == 0 and totalTeamLeadP < 6500 then return nil, nil, eff, towerNW end
			if tier == 1 and eff.deadEnemies == 0 and totalTeamLeadP < 4000 and avgWalkSec > 16.0 then return nil, nil, eff, towerNW end
			if tier == 2 and eff.deadEnemies == 1 and totalTeamLeadP < 4500 and avgWalkSec > 16.0 then return nil, nil, eff, towerNW end
			if tier == 2 and eff.deadEnemies == 1 and totalTeamLeadP < 0 and eff.allyLiveNW < (eff.enemyLiveNW + towerNW + 2500) then return nil, nil, eff, towerNW end
		end
		if objLoc ~= nil and eff.deadEnemies >= 1 then
			local waveAmt = (lane ~= nil) and (GetLaneFrontAmount(GetTeam(), lane, false) or 0.5) or 0.5
			local waveNeed = (tier >= 3 and 0.80) or ((tier == 2) and 0.65 or 0.52)
			local waveDelay = math.max(0.0, waveNeed - waveAmt) * ((tier <= 2) and 24.0 or 40.0)
			local siegeSec = (tier == 1 and 5.0) or (tier == 2 and 9.0 or 16.0)
			if isStayCheck and totalTeamLeadP >= -2500 then siegeSec = siegeSec * 0.5; waveDelay = waveDelay * 0.5 end
			local arrivalThresh = math.max(10.0, avgWalkSec + waveDelay + siegeSec)
			if not isStayCheck and tier >= 3 and not eff.teamHasAegis and totalTeamLeadP < -2500
			and (eff.aliveEnemies > 2 or (avgWalkSec + waveDelay) > 24.0) then
				return nil, nil, eff, towerNW
			end
			for _, enemy in pairs(State.enemies) do
				local rev = enemy.reviveTime or 999
				if not enemy.alive and rev + 3.0 <= arrivalThresh then
					local alreadyFrac = (rev < 12.0) and ((12.0 - rev) / 12.0) or 0.0
					local lateWeight = (tier <= 2 and rev > 12.0 and totalTeamLeadP >= 0 and avgWalkSec <= 14.0) and 0.65 or 1.0
					extraReviveEnemyNW = extraReviveEnemyNW + (enemy.nw or 0) * math.max(0.0, 1.0 - alreadyFrac) * lateWeight
				end
			end
		end
		local defenseNW = eff.enemyLiveNW + extraReviveEnemyNW + towerNW
		local margin
		if isStayCheck then
			margin = (tier == 2 and eff.aliveEnemies >= 4 and not eff.teamHasAegis) and 0
				or ((tier == 1 and eff.aliveEnemies >= 4 and not eff.teamHasAegis) and -300 or -1500)
		else
			margin = eff.teamHasAegis and 0 or (tier == 2 and (eff.deadEnemies == 0 and 2200 or (eff.aliveEnemies >= 4 and 900 or 300)) or (tier == 1 and (eff.aliveEnemies >= 4 and 400 or 0) or (tier >= 3 and 400 or 300)))
		end
		if eff.aliveEnemies <= 1 and (
			(eff.aliveAllies >= 4)
			or (eff.aliveAllies >= 3 and (tier == 1 or avgWalkSec <= 15.0 or totalTeamLeadP >= -2500))
			or (eff.aliveAllies >= 2 and extraReviveEnemyNW == 0 and avgWalkSec <= 12.0)
		) then
			margin = -999999
		end
		if eff.allyLiveNW < defenseNW + margin then
			return nil, nil, eff, towerNW
		end

		-- Full-squad commitment rule (Invariant I-5 / Push-Squad Consolidation):
		-- All alive heroes join any T3/HG push, Aegis push, late-mid/late push (>=26m / Turbo 13m),
		-- or contested T2 siege (>=2 alive enemies). NEVER leave a farmed Pos 1/2 carry in jungle while
		-- Axe+Lion+CM try to siege T2/T3 3v5! Only exempt unfinished early Pos 1 on early T1 / empty-map pushes.
		local lateFullPush = DotaTime() >= (common.IsTurbo() and (9 * 60) or (18 * 60))
		local fullFiveNeeded = (eff.teamHasAegis and eff.aliveEnemies >= 2)
			or (tier >= 3 and eff.aliveEnemies >= 2)
			or (tier == 2 and eff.aliveEnemies >= 2)
			or (totalTeamLeadP < -1500 and eff.aliveEnemies >= 2)
			or (lateFullPush and eff.aliveEnemies >= 2)
		local minPushers = (eff.aliveEnemies <= 1) and 2
			or (fullFiveNeeded and eff.aliveAllies
				or ((tier == 1 and eff.aliveEnemies >= 4) and 4 or 3))
		minPushers = math.min(minPushers, eff.aliveAllies)

		local squad, squadList, squadNW = {}, {}, 0
		local candidates = {}
		local resetCount = 0
		for pid, ally in pairs(State.allies) do
			if ally.alive then
				local allyHp = ally.hp or 1.0
				local allyMp = ally.mp or 1.0
				local isCaster = IsCasterOrSpellReliant(ally)
				-- Exclude battered/OOM heroes (e.g. post-Roshan 15%-HP/5%-MP SF) from push squad so they heal first!
				local needsReset = (eff.aliveEnemies >= 1) and (not ally.hasAegis) and (
					(isStayCheck and allyHp < 0.28)
					or ((not isStayCheck) and (allyHp < 0.38
						or (isCaster and allyHp < 0.56 and allyMp < 0.16)
						or (isCaster and allyHp < 0.72 and allyMp < 0.10)))
				)
				if needsReset then
					resetCount = resetCount + 1
				else
					local hpW = (allyHp < 0.55 and not ally.hasAegis) and math.max(0.45, allyHp + 0.20) or 1.0
					local mpW = (allyMp < 0.18) and (isCaster and (0.45 + allyMp * 2.0) or (0.80 + allyMp)) or 1.0
					local effNW = (ally.nw or 0) * (ally.hasAegis and 2.0 or 1.0) * hpW * mpW
					local dist = (objLoc ~= nil and ally.loc ~= nil) and J.GetDistance(ally.loc, objLoc) or 4000
					local mustJoin = ally.hasAegis or (ally.isHuman and dist <= 2800)
					-- User Doctrine (Mid-game Pos 1 core-item farm protection): before 25m without Aegis and with >=2 enemies
					-- alive, never drag an unfinished Pos 1 carry across the map into an outer T1/T2 push; let Pos 2/3/4/5
					-- convert picks or gank while Pos 1 finishes mandatory core items (e.g. MoM+Manta) on her half!
					local pos1CoreReady = (ally.pos ~= 1) or (ally.nw or 0) >= 9200
						or DotaTime() >= (common.IsTurbo() and (12.5 * 60) or (25 * 60))
						or (ally.unit ~= nil and not ally.unit:IsNull() and CounterItems.HasFinishedCoreItems(ally.unit))
					local skipFarEarlyPos1 = (not mustJoin) and (tier <= 2) and (ally.pos == 1) and eff.aliveEnemies >= 2
						and ((not pos1CoreReady and dist > (tier == 1 and 2600 or 3200))
							or (tier == 1 and dist > 3400 and allyHp < 0.55))
					if mustJoin then
						squad[pid] = true
						squadList[#squadList + 1] = pid
						squadNW = squadNW + effNW
					elseif not skipFarEarlyPos1 then
						candidates[#candidates + 1] = {
							pid = pid, pos = ally.pos or 3, effNW = effNW, dist = dist,
							alreadyNear = (dist <= 2200),
						}
					end
				end
			end
		end

		-- Bottom-up escalation: Pos 5 -> 4 -> 3 -> 2 -> 1 (preferring allies already nearby on same role)
		table.sort(candidates, function(a, b)
			if a.pos ~= b.pos then return a.pos > b.pos end
			return a.dist < b.dist
		end)

		local squadTarget = defenseNW + (isStayCheck and -800 or (eff.teamHasAegis and 400 or (tier == 2 and 1400 or 500)))
		local needCarryOnT2 = (tier == 2 and eff.aliveEnemies >= 3 and not eff.teamHasAegis and (eff.allyLiveNW - defenseNW) < 4500)
		for i = 1, #candidates do
			local c = candidates[i]
			if #squadList < minPushers or squadNW < squadTarget or (tier >= 3 and eff.aliveEnemies >= 3) or needCarryOnT2 then
				squad[c.pid] = true
				squadList[#squadList + 1] = c.pid
				squadNW = squadNW + c.effNW
			elseif c.alreadyNear and c.pos >= 3 then
				squad[c.pid] = true
				squadList[#squadList + 1] = c.pid
				squadNW = squadNW + c.effNW
			end
		end

		-- Post-Roshan / post-fight Aegis reset gate: Aegis lasts 5 minutes! If <4 allies alive, >=2 allies need
		-- fountain reset, or core/Aegis HP is battered, wait 15-20s to regroup/heal instead of trickling 1-by-1!
		if not isStayCheck and eff.teamHasAegis and tier >= 2 and eff.aliveEnemies >= 2 then
			local aegisAlly = (eff.aegisAllyPid ~= nil) and State.allies[eff.aegisAllyPid] or nil
			local lowCoresA = 0
			for _, al in pairs(State.allies) do
				if al.alive and (al.pos or 5) <= 3 and (al.hp or 1.0) < 0.52 then lowCoresA = lowCoresA + 1 end
			end
			if eff.aliveAllies < 4 or resetCount >= 2 or lowCoresA >= 2 or (aegisAlly ~= nil and (aegisAlly.hp or 1.0) < 0.52) or squadNW < defenseNW + 600 then
				return nil, nil, eff, towerNW
			end
		elseif not isStayCheck and margin > -99999 and squadNW < defenseNW + margin then
			return nil, nil, eff, towerNW
		end

		if #squadList < math.min(2, eff.aliveAllies) then
			return nil, nil, eff, towerNW
		end
		return squad, squadList, eff, towerNW
	end

	-- ============================================================================
	-- 2. Unified Combat Power Model (NW + Level + HP + Disable/Silence + Numbers + Tower)
	-- ============================================================================
	-- Stun/Hex/Hard-Disable >= 1s -> 0 effective power (linear recovery below 1s);
	-- Silence -> 0 spell damage (0.20x for INT/casters/supports, 0.62x for physical carries);
	-- Disarm -> 0.35x for right-click physical carries.
	function S.GetUnitDisablePowerMultiplier(unit)
		if unit == nil or unit:IsNull() or not unit:IsAlive() then return 1.0 end
		local remDisable = 0
		local remSilence = 0
		local remDisarm = 0
		local nMods = (unit.NumModifiers and unit:NumModifiers()) or 0
		for i = 0, nMods - 1 do
			local mName = unit:GetModifierName(i) or ""
			local rem = unit:GetModifierRemainingDuration(i) or 0
			if rem > 0 then
				if string.find(mName, "stun") or string.find(mName, "hex") or string.find(mName, "sheep")
				or string.find(mName, "voodoo") or string.find(mName, "shackle") or string.find(mName, "bash")
				or string.find(mName, "black_hole") or string.find(mName, "chronosphere") or string.find(mName, "fiends_grip")
				or string.find(mName, "ravage") or string.find(mName, "dismember") or string.find(mName, "nightmare")
				or string.find(mName, "sleep") or string.find(mName, "cyclone") or string.find(mName, "eul")
				or string.find(mName, "reverse_polarity") or string.find(mName, "primal_roar") or string.find(mName, "winters_curse") then
					if rem > remDisable then remDisable = rem end
				elseif string.find(mName, "silence") or string.find(mName, "orchid") or string.find(mName, "bloodthorn")
				or string.find(mName, "doom") or string.find(mName, "static_storm") or string.find(mName, "smoke_screen")
				or string.find(mName, "gust") or string.find(mName, "last_word") then
					if rem > remSilence then remSilence = rem end
				elseif string.find(mName, "disarm") or string.find(mName, "halberd") or string.find(mName, "deafening_blast") then
					if rem > remDisarm then remDisarm = rem end
				end
			end
		end
		if remDisable <= 0 and (unit:IsStunned() or unit:IsHexed() or unit:IsNightmared()) then
			remDisable = 1.2
		end
		if remSilence <= 0 and unit:IsSilenced() then
			remSilence = 1.2
		end
		if remDisarm <= 0 and unit:IsDisarmed() then
			remDisarm = 1.2
		end

		if remDisable >= 1.0 then return 0.0 end
		local mul = (remDisable > 0) and (1.0 - remDisable) or 1.0

		local dmg = (unit.GetAttackDamage and unit:GetAttackDamage()) or 70
		local lvl = (unit.GetLevel and unit:GetLevel()) or 1
		local isCaster = (unit.GetPrimaryAttribute and unit:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT) or (dmg < 85 + lvl * 4.5)
		if remSilence > 0 then
			local silF = math.min(1.0, remSilence)
			local silFloor = isCaster and 0.20 or 0.62
			mul = mul * (1.0 - silF * (1.0 - silFloor))
		end
		if remDisarm > 0 and not isCaster then
			local disF = math.min(1.0, remDisarm)
			mul = mul * (1.0 - disF * 0.65)
		end
		return mul
	end

	function S.ComputeHeroPower(nw, level, hpPct)
		local nwScore = math.max(0, nw or 0) + 1500
		local lvFactor = 0.70 + 0.04 * math.max(1, math.min(30, level or 1))
		local hpFactor = common.ClampNum(0.25 + 0.75 * (hpPct or 1.0), 0.25, 1.0)
		return nwScore * lvFactor * hpFactor
	end

	local function ApplyNumbersMultiplier(basePower, myCount, oppCount)
		if myCount > oppCount and oppCount >= 1 then
			-- Outnumbering enables chain-CC / focus-fire (+22% per extra hero, up to +66%)
			local diff = math.min(myCount - oppCount, 3)
			return basePower * (1.0 + 0.22 * diff)
		end
		return basePower
	end

	-- Detect whether an allied hero died near `loc` within `maxAge` seconds (e.g., frontline/support
	-- just absorbed enemy first-wave spells and died -> core cleanup TP window while enemy spells are on CD!).
	function S.HadRecentAllyDeathNear(loc, radius, maxAge)
		if loc == nil then return false end
		S.UpdateTracker()
		local now = DotaTime()
		local r = radius or 2400
		local age = maxAge or 7.0
		for pid, ally in pairs(State.allies) do
			if not ally.alive then
				local dt = State.deathTime[pid]
				if dt ~= nil and (now - dt) >= 0 and (now - dt) <= age then
					if ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= r then
						return true
					end
				end
			end
		end
		return false
	end

	function S.EvaluateAreaFight(loc, radius, extraAllyBot)
		S.UpdateTracker()
		if loc == nil then
			return { allyPower = 0, enemyPower = 0, ratio = 1.0, allyCount = 0, enemyCount = 0, winnable = true, suicide = false }
		end
		local r = radius or 1500
		local allyBase = 0
		local enemyBase = 0
		local allyCount = 0
		local enemyCount = 0
		local extraPid = (extraAllyBot ~= nil and not extraAllyBot:IsNull()) and extraAllyBot:GetPlayerID() or nil
		local countedPids = {}

		for pid, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= r then
				-- Never count a fleeing BOT_MODE_RETREAT teammate (high desire >=0.72 or critical <30% HP)
				-- as a committed fighter in area combat math (prevents 2v4 suicide engages beside a fleeing support!).
				local isFleeingAlly = false
				if pid ~= extraPid and ally.unit ~= nil and not ally.unit:IsNull() and ally.unit:IsBot() then
					local aMode = ally.unit.GetActiveMode and ally.unit:GetActiveMode() or nil
					local aDes = ally.unit.GetActiveModeDesire and ally.unit:GetActiveModeDesire() or 0
					if aMode == BOT_MODE_RETREAT and (aDes >= 0.72 or (ally.hp or 1.0) < 0.30) then
						isFleeingAlly = true
					end
				end
				if not isFleeingAlly then
					local ccMul = S.GetUnitDisablePowerMultiplier(ally.unit)
					local effNW = (ally.nw or 0) * (ally.hasAegis and 2.0 or 1.0)
					allyBase = allyBase + S.ComputeHeroPower(effNW, ally.level, ally.hp) * ccMul
					allyCount = allyCount + 1
					countedPids[pid] = true
				end
			end
		end
		-- Count allied heroes actively teleporting into this fight (so cores see reinforcing teammates!)
		local myTeamAf = GetTeam()
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp ~= nil and tp.playerid ~= nil and not countedPids[tp.playerid]
			and GetTeamForPlayer(tp.playerid) == myTeamAf and tp.location ~= nil
			and J.GetDistance(tp.location, loc) <= r then
				local tpAlly = State.allies[tp.playerid]
				if tpAlly ~= nil and tpAlly.alive then
					local ccMul = S.GetUnitDisablePowerMultiplier(tpAlly.unit)
					local effNW = (tpAlly.nw or 0) * (tpAlly.hasAegis and 2.0 or 1.0)
					allyBase = allyBase + S.ComputeHeroPower(effNW, tpAlly.level, tpAlly.hp) * ccMul
					allyCount = allyCount + 1
					countedPids[tp.playerid] = true
				end
			end
		end
		if extraPid ~= nil and not countedPids[extraPid] then
			local extra = State.allies[extraPid]
			if extra ~= nil and extra.alive then
				local ccMul = S.GetUnitDisablePowerMultiplier(extra.unit)
				local effNW = (extra.nw or 0) * (extra.hasAegis and 2.0 or 1.0)
				allyBase = allyBase + S.ComputeHeroPower(effNW, extra.level, extra.hp) * ccMul
				allyCount = allyCount + 1
				countedPids[extraPid] = true
			end
		end

		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 5.0 then
				if J.GetDistance(enemy.lastLoc, loc) <= r then
					local ccMul = S.GetUnitDisablePowerMultiplier(enemy.unit)
					local effNW = (enemy.nw or 0) * (enemy.hasAegis and 2.0 or 1.0)
					enemyBase = enemyBase + S.ComputeHeroPower(effNW, enemy.level, enemy.hp) * ccMul
					enemyCount = enemyCount + 1
				end
			end
		end

		local allyPower = ApplyNumbersMultiplier(allyBase, allyCount, enemyCount)
		local enemyPower = ApplyNumbersMultiplier(enemyBase, enemyCount, allyCount)

		-- Add nearby tower defensive combat value
		local myTeam = GetTeam()
		local enemyTeam = GetOpposingTeam()
		for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local slots = common.LANE_TOWER_SLOTS[lane]
			for tier = 1, 3 do
				local twA = GetTower(myTeam, slots[tier])
				if twA ~= nil and J.GetDistance(twA:GetLocation(), loc) <= 900
				and not (tier <= 2 and S.IsTowerUndefendable ~= nil and S.IsTowerUndefendable(twA)) then
					allyPower = allyPower + (tier == 1 and 1600 or (tier == 2 and 3200 or 4500))
				end
				local twE = GetTower(enemyTeam, slots[tier])
				if twE ~= nil and J.GetDistance(twE:GetLocation(), loc) <= 900 then
					enemyPower = enemyPower + (tier == 1 and 1600 or (tier == 2 and 3200 or 4500))
				end
			end
		end

		local ratio = (enemyPower <= 1) and 9.99 or (allyPower / enemyPower)
		return {
			allyPower = math.floor(allyPower),
			enemyPower = math.floor(enemyPower),
			ratio = ratio,
			allyCount = allyCount,
			enemyCount = enemyCount,
			winnable = (enemyCount == 0) or (ratio >= 0.85),
			suicide = (enemyCount > 0) and (ratio < 0.68),
		}
	end

	function S.EvaluateLocalFight(bot, radius)
		if bot == nil or bot:IsNull() then
			return { allyPower = 0, enemyPower = 0, ratio = 1.0, allyCount = 0, enemyCount = 0, winnable = true, suicide = false }
		end
		return S.EvaluateAreaFight(bot:GetLocation(), radius or 1400, bot)
	end

	function S.EvaluateTeamCombatPower()
		S.UpdateTracker()
		local allyBase = 0
		local enemyBase = 0
		local aliveAllies = 0
		local aliveEnemies = 0

		for _, ally in pairs(State.allies) do
			if ally.alive then
				local effNW = (ally.nw or 0) * (ally.hasAegis and 2.0 or 1.0)
				allyBase = allyBase + S.ComputeHeroPower(effNW, ally.level, math.max(0.5, ally.hp))
				aliveAllies = aliveAllies + 1
			elseif ally.hasBoT and ally.reviveTime < 10.0 then
				local w = (10.0 - ally.reviveTime) / 10.0
				allyBase = allyBase + S.ComputeHeroPower(ally.nw, ally.level, 1.0) * w
			end
		end
		for _, enemy in pairs(State.enemies) do
			if enemy.alive then
				local effNW = (enemy.nw or 0) * (enemy.hasAegis and 2.0 or 1.0)
				enemyBase = enemyBase + S.ComputeHeroPower(effNW, enemy.level, math.max(0.6, enemy.hp))
				aliveEnemies = aliveEnemies + 1
			elseif enemy.reviveTime < 15.0 then
				local w = (15.0 - enemy.reviveTime) / 15.0
				enemyBase = enemyBase + S.ComputeHeroPower(enemy.nw, enemy.level, 1.0) * w
			end
		end

		local allyPower = ApplyNumbersMultiplier(allyBase, aliveAllies, aliveEnemies)
		local enemyPower = ApplyNumbersMultiplier(enemyBase, aliveEnemies, aliveAllies)
		local ratio = (enemyPower <= 1) and 9.99 or (allyPower / enemyPower)

		return {
			allyPower = math.floor(allyPower),
			enemyPower = math.floor(enemyPower),
			ratio = ratio,
			aliveAllies = aliveAllies,
			aliveEnemies = aliveEnemies,
		}
	end

	function S.IsTeamDownHeroes()
		S.UpdateTracker()
		local aAlive, eAlive = 0, 0
		for _, ally in pairs(State.allies) do if ally.alive then aAlive = aAlive + 1 end end
		for _, enemy in pairs(State.enemies) do if enemy.alive then eAlive = eAlive + 1 end end
		return aAlive < eAlive or (aAlive <= 3 and eAlive >= 4)
	end

	common.ApplyNumbersMultiplier = ApplyNumbersMultiplier
end

return M
