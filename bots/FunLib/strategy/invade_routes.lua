-- ============================================================================
-- strategy/invade_routes.lua
-- Safe Patch 7.42 Geometric Enemy-Jungle Invasion Paths (C-08) &
-- Catchability/Backup-Based Post-Laning Tower-Dive Evaluator (C-01).
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
	-- Canonical safe geometric invasion routes for BOTH factions (User Doctrine C-08):
	--   * Large Jungle (Dire Top-Left / Radiant Bot-Right):
	--       Radiant -> Dire: Top lane rightward -> SE Highground Plateau -> Golden Cliff -> North ambush
	--       Dire -> Radiant: Bot lane entry -> leftward highground ambush -> down toward Radiant Bot T2
	--   * Small / Triangle Jungle (Dire Bot-Right / Radiant Top-Left):
	--       Radiant -> Dire: Behind Dire Bot T2 heading left directly below Dire Ancients
	--       Dire -> Radiant: From Radiant Top T2 heading southeast into Radiant Triangle
	--   * Outer Rim (flat terrain): Dual pincer flanks (`左右合围`) around a single outer camp.
	local SAFE_ROUTES = {
		[TEAM_RADIANT] = {
			large = {
				zone = "large",
				waypoints = {
					Vector(-4200, 5650, 128), -- Top lane entry rightward
					Vector(-2350, 5200, 128), -- Upper ridge transition
					Vector(-1050, 3950, 256), -- Southeast onto highground plateau
					Vector( 1020, 3568, 256), -- Dire Golden Highground Cliff
					Vector( 1064, 4550, 128), -- Northward ambush / Dire Top T2 flank
				},
				camps = {
					Vector(-1650, 4250, 128),
					Vector( 1020, 3568, 256),
					Vector( 1064, 4550, 128),
					Vector( 1850, 3950, 128),
				},
			},
			small = {
				zone = "small",
				waypoints = {
					Vector(5750, 1250, 128), -- Behind Dire Bot T2
					Vector(4450,  950, 256), -- Highground entry heading left
					Vector(3450,  650, 256), -- Directly below Dire Ancients
					Vector(3350, -350, 128), -- Dire Triangle sweep
				},
				camps = {
					Vector(3450,   650, 256),
					Vector(3392, -1408, 128),
					Vector(4250,  -550, 128),
				},
			},
			outer = {
				zone = "outer",
				waypoints = {
					Vector(-5100, 4950, 128),
					Vector(-4400, 5600, 128),
				},
				pincerLeft  = Vector(-5200, 4800, 128),
				pincerRight = Vector(-2800, 6100, 128),
				camps = { Vector(-4824, 3914, 128), Vector(-4400, 5600, 128) },
			},
		},
		[TEAM_DIRE] = {
			large = {
				zone = "large",
				waypoints = {
					Vector( 3950, -5650, 128), -- Bot lane cut-in
					Vector( 1450, -4550, 256), -- Sweep leftward onto highground
					Vector(-1289, -4351, 256), -- Radiant Golden Cliff (highground ambush over far-left camp)
					Vector(-1800, -4550, 128), -- Far-left camp clear
					Vector( -450, -5650, 128), -- Advance downward toward Radiant Bot T2
				},
				camps = {
					Vector( 1200, -4600, 128),
					Vector(-1289, -4351, 256),
					Vector(-1800, -4200, 128),
					Vector( -500, -5100, 128),
				},
			},
			small = {
				zone = "small",
				waypoints = {
					Vector(-5650, -1350, 128), -- From Radiant Top T2
					Vector(-4450, -1650, 256), -- Heading southeast into Radiant Triangle
					Vector(-3950,  -750, 256), -- Radiant Triangle highground
					Vector(-3250, -1450, 128), -- Inner Triangle sweep
				},
				camps = {
					Vector(-4200,  -400, 128),
					Vector(-3250, -1450, 128),
					Vector(-4600, -1750, 128),
				},
			},
			outer = {
				zone = "outer",
				waypoints = {
					Vector(5200, -4900, 128),
					Vector(4300, -5500, 128),
				},
				pincerLeft  = Vector(2800, -6100, 128),
				pincerRight = Vector(5400, -4800, 128),
				camps = { Vector(4300, -5500, 128), Vector(3300, -5400, 128) },
			},
		},
	}

	function S.GetSafeInvadeRoute(myTeam, zoneKind)
		local tm = (myTeam == TEAM_DIRE) and TEAM_DIRE or TEAM_RADIANT
		local z = zoneKind or "large"
		return SAFE_ROUTES[tm][z] or SAFE_ROUTES[tm].large
	end

	-- Pick the safest geometric invasion route closest to our squad centroid (preferring open corridors where T1/T2 fell).
	function S.PickSafeInvadeRouteForSquad(myTeam, squadCenter)
		local tm = (myTeam == TEAM_DIRE) and TEAM_DIRE or TEAM_RADIANT
		local enTeam = (tm == TEAM_RADIANT) and TEAM_DIRE or TEAM_RADIANT
		local bestRoute, bestScore = SAFE_ROUTES[tm].large, -999999
		for _, kind in ipairs({ "large", "small", "outer" }) do
			local r = SAFE_ROUTES[tm][kind]
			local entry = r.waypoints[1]
			local d = (squadCenter ~= nil and entry ~= nil) and J.GetDistance(squadCenter, entry) or 4500
			local sc = -d * 0.40 + (kind == "large" and 900 or (kind == "small" and 550 or 200))
			-- Bonus when corresponding enemy outer T1/T2 is down (safer corridor)
			if kind == "large" then
				local t1Slot = (tm == TEAM_RADIANT) and TOWER_TOP_1 or TOWER_BOT_1
				if GetTower(enTeam, t1Slot) == nil then sc = sc + 850 end
			elseif kind == "small" then
				local t1Slot = (tm == TEAM_RADIANT) and TOWER_BOT_1 or TOWER_TOP_1
				if GetTower(enTeam, t1Slot) == nil then sc = sc + 750 end
			end
			if sc > bestScore then
				bestScore = sc
				bestRoute = r
			end
		end
		return bestRoute
	end

	-- Catchability & Backup-Based Tower Dive Gate (C-01 Resolution):
	--   * Laning phase (<8m / Turbo 5m): NEVER dive under alive enemy tower to chase heroes!
	--   * Enemy HG Barracks Line (I-3): NEVER dive past enemy Barracks Line unless razed/wiped!
	--   * Post-laning outer T1/T2: evaluate catchability (squad nearby, target HP/killable) + enemy backup/TPs!
	function S.CanSquadDiveEnemyTower(squadUnits, targetEnemy, towerLoc)
		if targetEnemy == nil then return false end
		local now = DotaTime()
		local turbo = common.IsTurbo()
		if now < (turbo and (5 * 60) or (8 * 60)) or J.IsInLaningPhase() then
			return false
		end
		local tLoc = (targetEnemy.GetLocation and targetEnemy:GetLocation()) or targetEnemy.lastLoc or towerLoc
		if tLoc == nil then return false end
		if S.IsPastEnemyBarracksLine and S.IsPastEnemyBarracksLine(tLoc, nil, true) then
			return false
		end

		local tPid = (targetEnemy.GetPlayerID and targetEnemy:GetPlayerID()) or targetEnemy.pid
		local tHp = (targetEnemy.GetHealth and targetEnemy.GetMaxHealth)
			and (targetEnemy:GetHealth() / math.max(1, targetEnemy:GetMaxHealth()))
			or (targetEnemy.hp or 1.0)

		-- Count reachable diving allies (within 1500u of target & >=45% HP)
		local diveAllies, sumHp, anyTank = 0, 0, false
		for _, u in ipairs(squadUnits or {}) do
			if u ~= nil and not u:IsNull() and u:IsAlive() then
				local uLoc = u:GetLocation()
				local uHp = J.GetHP(u)
				if uLoc ~= nil and uHp >= 0.45 and J.GetDistance(uLoc, tLoc) <= 1550 then
					diveAllies = diveAllies + 1
					sumHp = sumHp + uHp
					if (u:GetArmor() or 0) >= 12 or (u:GetHealth() or 0) >= 1700 then anyTank = true end
				end
			end
		end
		if diveAllies == 0 then return false end
		local avgHp = sumHp / diveAllies

		-- Count enemy backups within 2200u, incoming enemy TPs within 2300u, AND unspotted fog enemies
		-- (not visibly confirmed >=3400u away) who can collapse/TP onto a surviving enemy T2/T3 tower!
		local backupCount, fogSupportCount = 0, 0
		for pid, en in pairs(State.enemies) do
			if pid ~= tPid and en.alive then
				local seenFresh = (en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0) and (en.lastSeenAgo or 999) <= 8.0)
				if seenFresh then
					local dEn = J.GetDistance(en.lastLoc, tLoc)
					if dEn <= 2200 then
						backupCount = backupCount + 1
					elseif dEn < 3400 then
						fogSupportCount = fogSupportCount + 1
					end
				else
					fogSupportCount = fogSupportCount + 1
				end
			end
		end
		local enTeam = GetOpposingTeam()
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp ~= nil and tp.playerid ~= nil and tp.playerid ~= tPid
			and GetTeamForPlayer(tp.playerid) == enTeam
			and tp.location ~= nil and J.GetDistance(tp.location, tLoc) <= 2300 then
				backupCount = backupCount + 1
			end
		end

		local isDeepTower = false
		for _, sl in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
			local tw = GetTower(enTeam, sl)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(tLoc, tw:GetLocation()) <= 1280 then
				isDeepTower = true; break
			end
		end
		-- Never dive an alive enemy T2/T3 tower while behind or against a healthy target with unspotted TP/fog backup!
		if isDeepTower then
			if S.IsTeamBehind() and (tHp > 0.35 or (backupCount + fogSupportCount) >= 2) then
				return false
			end
			if tHp > 0.45 and (backupCount >= 1 or fogSupportCount >= 2) then
				return false
			end
		end

		if backupCount >= 2 and diveAllies <= backupCount + 2 then
			return false
		end
		-- 4-5 healthy allies vs 1 isolated target (0 backup): dive even up to 75% HP!
		if diveAllies >= 4 and backupCount == 0 and avgHp >= 0.55 and tHp <= 0.75 then
			return true
		end
		-- 3+ healthy allies vs 1 isolated target (0 backup): dive up to 55% HP
		if diveAllies >= 3 and backupCount == 0 and avgHp >= 0.58 and tHp <= 0.55 then
			return true
		end
		-- 2 allies vs 1 low-HP catchable target (0 backup)
		if diveAllies >= 2 and backupCount == 0 and tHp <= 0.35 and (avgHp >= 0.65 or anyTank) then
			return true
		end
		-- Heavy local outnumber even with 1 backup (e.g. 5v2 low HP)
		if diveAllies >= backupCount + 3 and avgHp >= 0.65 and tHp <= 0.45 then
			return true
		end
		return false
	end
end

return M
