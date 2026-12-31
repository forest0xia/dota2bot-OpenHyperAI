-- ============================================================================
-- Suite 01: Map Half-Court, Control Zone, Neutral/Lane Farming & Solo Peel
-- Neutral Lineup-Agnostic Authoritative Regression Suite
-- Covers: I-5, I-6, I-11, I-14, I-15 | Pitfalls #11, #23 | Defect C | Bug #3
-- ============================================================================

-- 1. River Diagonal Geometry (Pitfall #11 + 0.58*x+y)
Test({
	id = "FARM-01",
	name = "River diagonal 0.58*x+y classifies enemy outer corners (-5722,4900) & (6026,-1328) as enemySide for Radiant",
	source = "Pitfall #11 / control_zone.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 1200 })
	local topEnemy = w.Strategy.GetLocationControlInfo(Vector(-5722, 4900, 128))
	AssertTrue(topEnemy.isEnemySide, "(-5722,4900) must be enemySide for Radiant")
	AssertEq(topEnemy.quadrant, "enemy_safe", "quadrant for Radiant at enemy Top")

	local botEnemy = w.Strategy.GetLocationControlInfo(Vector(6026, -1328, 128))
	AssertTrue(botEnemy.isEnemySide, "(6026,-1328) enemy Bot T1 must be enemySide for Radiant")
	AssertEq(botEnemy.quadrant, "enemy_triangle", "quadrant for Radiant at enemy Bot")

	local ownTop = w.Strategy.GetLocationControlInfo(Vector(-6000, 1800, 128))
	AssertFalse(ownTop.isEnemySide, "Own Top T1 (-6000,1800) must be own half")
end)

Test({
	id = "FARM-02",
	name = "River diagonal symmetry for Dire team (own half vs enemy half)",
	source = "Pitfall #11 / control_zone.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_DIRE, time = 1200 })
	local ownTop = w.Strategy.GetLocationControlInfo(Vector(-5722, 4900, 128))
	AssertFalse(ownTop.isEnemySide, "(-5722,4900) must be OWN half for Dire")
	AssertEq(ownTop.quadrant, "our_safe", "Dire own safe quadrant")

	local enemyBot = w.Strategy.GetLocationControlInfo(Vector(4900, -6100, 128))
	AssertTrue(enemyBot.isEnemySide, "Enemy Bot T1 (4900,-6100) must be enemySide for Dire")
end)

-- 2. Mid-Game Pos 1 / Pos 2 Half-Map Left/Right Partition (I-15)
Test({
	id = "FARM-03",
	name = "I-15: Pos 1 owns our_safe (+1600) and Pos 2 owns our_triangle (+1600) so cores stay ready to counter-push opposite lanes",
	source = "I-15 control_zone.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 1200 })
	local pos1 = w.allies[1]
	local pos2 = w.allies[2]
	local safeSpot = Vector(1200, -4600, 128)
	local triSpot  = Vector(-4200, -400, 128)

	AssertGt(w.Strategy.GetCoreHalfSidePreference(pos1, safeSpot), 1000, "Pos 1 prefers our_safe")
	AssertLt(w.Strategy.GetCoreHalfSidePreference(pos1, triSpot), -1000, "Pos 1 yields our_triangle to Pos 2")
	AssertGt(w.Strategy.GetCoreHalfSidePreference(pos2, triSpot), 1000, "Pos 2 prefers our_triangle")
	AssertLt(w.Strategy.GetCoreHalfSidePreference(pos2, safeSpot), -1000, "Pos 2 yields our_safe to Pos 1")
end)

Test({
	id = "FARM-04",
	name = "I-15: Pos 1 shifts immediately to our_triangle when enemy invades our_safe",
	source = "I-15 control_zone.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200,
		enemies = {
			{ pid = 5, pos = 1, nw = 12000, loc = Vector(1500, -4200, 128) },
			{ pid = 6, pos = 2, nw = 11500, loc = Vector(2000, 1500, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(4000, -500, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(4200, -300, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(-800, 4600, 128) },
		},
	})
	AssertLt(w.Strategy.GetCoreHalfSidePreference(w.allies[1], Vector(1200, -4600, 128)), -1500, "Pos 1 avoids invaded own quadrant")
	AssertGt(w.Strategy.GetCoreHalfSidePreference(w.allies[1], Vector(-4200, -400, 128)), 1000, "Pos 1 shifts to safe opposite quadrant")
end)

-- 3. Half-Court Solo Discipline (Resolved C-07)
Test({
	id = "FARM-05",
	name = "I-14: Standard core cannot cross river solo into fog when enemies are missing",
	source = "I-14 control_zone.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, loc = Vector(0, 0, 128) },
			{ pid = 1, pos = 2, nw = 11500, loc = Vector(-4000, -3500, 128) },
			{ pid = 2, pos = 3, nw = 10000, loc = Vector(-4500, -4000, 128) },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(-4500, -4100, 128) },
			{ pid = 4, pos = 5, nw = 6000,  loc = Vector(-4600, -4200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12000, canBeSeen = false, lastSeenAgo = 25, loc = Vector(2000, 2000, 128) },
			{ pid = 6, pos = 2, nw = 11500, canBeSeen = false, lastSeenAgo = 25, loc = Vector(2500, 2000, 128) },
			{ pid = 7, pos = 3, nw = 10000, canBeSeen = false, lastSeenAgo = 25, loc = Vector(3000, 1500, 128) },
			{ pid = 8, pos = 4, nw = 6500,  canBeSeen = false, lastSeenAgo = 25, loc = Vector(3200, 1200, 128) },
			{ pid = 9, pos = 5, nw = 6000,  canBeSeen = false, lastSeenAgo = 25, loc = Vector(3500, 1000, 128) },
		},
	})
	AssertFalse(w.Strategy.CanSoloCrossHalfCourt(w.allies[1], Vector(2500, 2000, 128)), "Standard core must not solo cross into fog")
end)

Test({
	id = "C07-SPLIT",
	name = "C-07 Resolved (I-14 + Behind Counter-Push): Behind core CAN cross half-court solo when ALL 5 enemies show >=4400u away on opposite side",
	source = "C-07 Resolution / control_zone.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, loc = Vector(5800, -1600, 128) },
			{ pid = 1, pos = 2, nw = 10000, loc = Vector(-4000, 4200, 128) },
			{ pid = 2, pos = 3, nw = 8500,  loc = Vector(-4100, 4200, 128) },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-4200, 4200, 128) },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(-4300, 4200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(-4000, 4600, 128), lastSeenAgo = 0.2 },
			{ pid = 6, pos = 2, nw = 12500, loc = Vector(-4100, 4700, 128), lastSeenAgo = 0.2 },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(-3900, 4500, 128), lastSeenAgo = 0.2 },
			{ pid = 8, pos = 4, nw = 7500,  loc = Vector(-4200, 4600, 128), lastSeenAgo = 0.2 },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(-4300, 4600, 128), lastSeenAgo = 0.2 },
		},
	})
	AssertTrue(w.Strategy.CanSoloCrossHalfCourt(w.allies[1], Vector(6200, -1400, 128)),
		"Opposite-side clear with all 5 enemies spotted 11,000u away must permit safe split-push even when behind")
end)

Test({
	id = "C07-PEEL",
	name = "C-07 Resolved: Solo hero farming/pushing who spots a healthy enemy within 1250u immediately triggers Retreat (>=0.78)",
	source = "C-07 Resolution / retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 12500, hpPct = 0.90, loc = Vector(3000, -1400, 128) },
			{ pid = 1, pos = 2, nw = 11500, loc = Vector(-3500, -2800, 128) },
			{ pid = 2, pos = 3, nw = 10000, loc = Vector(-4500, -1000, 128) },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(-4600, -1200, 128) },
			{ pid = 4, pos = 5, nw = 6000,  loc = Vector(-4700, -1100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12000, hpPct = 0.95, loc = Vector(3900, -1200, 128) },
			{ pid = 6, pos = 2, nw = 11500, canBeSeen = false, lastSeenAgo = 20, loc = Vector(2000, 1500, 128) },
			{ pid = 7, pos = 3, nw = 10000, canBeSeen = false, lastSeenAgo = 20, loc = Vector(3500, 500, 128) },
			{ pid = 8, pos = 4, nw = 6500,  canBeSeen = false, lastSeenAgo = 20, loc = Vector(3600, 600, 128) },
			{ pid = 9, pos = 5, nw = 6000,  canBeSeen = false, lastSeenAgo = 20, loc = Vector(3700, 700, 128) },
		},
		neutralCreeps = {
			{ loc = Vector(3050, -1420, 128) },
		},
	})
	local retreatMode = w.loadMode("mode_retreat_generic.lua")
	local farmMode = w.loadMode("mode_farm_generic.lua")
	local rDes = retreatMode.GetDesire()
	local fDes = farmMode.GetDesire()
	AssertGe(rDes, 0.78, string.format("Solo Pos 1 spotting healthy enemy 920u away must retreat >=0.78 (got %.2f, farm=%.2f)", rDes, fDes))
	AssertGt(rDes, fDes, "Retreat must strictly outbid FARM when solo hero spots enemy")
end)

-- 4. Defect C: Behind-Team Safe Farm Corner Magnet
Test({
	id = "FARM-07",
	name = "Defect C: Behind Pos 1 chooses own-half safe camp over enemy corner even when enemies are mid",
	source = "Defect C behind_safe_farm.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 9000, loc = Vector(-2000, -4000, 128) },
			{ pid = 1, pos = 2, nw = 9000, loc = Vector(-3500, -2800, 128) },
			{ pid = 2, pos = 3, nw = 7500, loc = Vector(-4000, -2500, 128) },
			{ pid = 3, pos = 4, nw = 5000, loc = Vector(-4200, -2600, 128) },
			{ pid = 4, pos = 5, nw = 4500, loc = Vector(-4300, -2700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, loc = Vector(-1500, -1400, 128) },
			{ pid = 6, pos = 2, nw = 12000, loc = Vector(-1400, -1300, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(-1600, -1500, 128) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(-1300, -1200, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(-1700, -1400, 128) },
		},
	})
	local bestCamp = w.Strategy.PickBestSafeNeutralCamp(w.allies[1], w.J.Role['availableCampTable'])
	AssertTrue(bestCamp ~= nil, "Behind Pos 1 must find a safe own-half camp")
	AssertFalse(w.Strategy.GetLocationControlInfo(bestCamp.cattr.location).isEnemySide,
		"Behind Pos 1 must NEVER pick an enemy-half corner camp")
end)

-- 5. Pitfall #23 & C-12: Active FARM *1.10 Hysteresis vs Assigned Defender & FarmSafety.ShouldRun
Test({
	id = "C12-A",
	name = "Pitfall #23: Active FARM immediately yields below assigned tower defense desire",
	source = "Pitfall #23 farm_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, loc = Vector(1000, -4500, 128) },
			{ pid = 1, pos = 2, nw = 11500, loc = Vector(-3400, -2600, 128) },
			{ pid = 2, pos = 3, nw = 10000, loc = Vector(-3200, -2400, 128), activeMode = BOT_MODE_FARM, activeModeDesire = 0.80 },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(-3300, -2500, 128) },
			{ pid = 4, pos = 5, nw = 6000,  loc = Vector(-3600, -2700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12000, loc = Vector(-3100, -2400, 128) },
			{ pid = 6, pos = 2, nw = 11500, loc = Vector(-3000, -2300, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(-2900, -2200, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(4200, -300, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(-800, 4600, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true } },
	})
	local tw = GetTower(TEAM_RADIANT, TOWER_MID_2)
	local defEval = w.Strategy.EvaluateTowerDefense(w.allies[3], LANE_MID, tw, 2)
	AssertTrue(defEval.assigned, "Pos 3 near Mid T2 under 3-man siege must be assigned defender")
	local farmMode = w.loadMode("mode_farm_generic.lua")
	local fDes = farmMode.GetDesire()
	AssertLt(fDes * 1.10, defEval.desire,
		string.format("Active FARM*1.10 (%.2f) must not outbid assigned defend (%.2f)", fDes * 1.10, defEval.desire))
end)

Test({
	id = "C12-B",
	name = "R21 farm_safety.lua: FARM(1.10) ShouldRun returns 0 in healthy 5v5 clash",
	source = "R21 farm_safety.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, hpPct = 0.85, loc = Vector(-3400, -2700, 128) },
			{ pid = 1, pos = 2, nw = 11500, hpPct = 0.85, loc = Vector(-3500, -2700, 128) },
			{ pid = 2, pos = 3, nw = 10000, hpPct = 0.90, loc = Vector(-3300, -2600, 128) },
			{ pid = 3, pos = 4, nw = 6500,  hpPct = 0.85, loc = Vector(-3550, -2750, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.85, loc = Vector(-3600, -2800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, loc = Vector(-2800, -2200, 128) },
			{ pid = 6, pos = 2, nw = 11000, loc = Vector(-2700, -2100, 128) },
			{ pid = 7, pos = 3, nw = 9500,  loc = Vector(-2900, -2300, 128) },
			{ pid = 8, pos = 4, nw = 6000,  loc = Vector(-2850, -2150, 128) },
			{ pid = 9, pos = 5, nw = 5500,  loc = Vector(-2750, -2250, 128) },
		},
	})
	local FarmSafety = require(GetScriptDirectory() .. '/FunLib/farm/farm_safety')
	AssertEq(FarmSafety.ShouldRun(w.allies[1], { enemyPids = nil }), 0, "Healthy 5v5 clash must NOT trigger FarmSafety.ShouldRun")
end)

-- 6. Resolved C-02: Hero >1500u from push frontier actively hitting a camp finishes camp first!
Test({
	id = "C02-CAMP",
	name = "C-02 Resolved: Pos 1 hitting a neutral camp >1500u from TOP outer push finishes camp first",
	source = "I-5 / mode_farm_generic.lua & farm_desire.lua",
}, function()
	local campLoc = Vector(1200, -4600, 128)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 15000, loc = campLoc, activeMode = BOT_MODE_FARM, activeModeDesire = 0.78 },
			{ pid = 1, pos = 2, nw = 13500, loc = Vector(-4600, 5200, 128) },
			{ pid = 2, pos = 3, nw = 11500, loc = Vector(-4700, 5300, 128) },
			{ pid = 3, pos = 4, nw = 7500,  loc = Vector(-4800, 5100, 128) },
			{ pid = 4, pos = 5, nw = 7000,  loc = Vector(-4900, 5200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11500, loc = Vector(3000, 4500, 128) },
			{ pid = 6, pos = 2, nw = 11000, loc = Vector(2500, 2200, 128) },
			{ pid = 7, pos = 3, nw = 9500,  loc = Vector(4000, 2000, 128) },
			{ pid = 8, pos = 4, nw = 6000,  loc = Vector(3800, 3500, 128) },
			{ pid = 9, pos = 5, nw = 5500,  loc = Vector(4200, 4000, 128) },
		},
		neutralCreeps = {
			{ loc = Vector(1240, -4580, 128), hpPct = 0.50 },
			{ loc = Vector(1280, -4620, 128), hpPct = 0.50 },
		},
	})
	w.Strategy.EvaluatePushCampaign(w.allies[2], LANE_TOP)
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	local farmMode = w.loadMode("mode_farm_generic.lua")
	local fDes = farmMode.GetDesire()
	local pDes = PushDesire.GetPushDesire(w.allies[1], LANE_TOP)
	AssertGt(fDes, pDes,
		string.format("Hero hitting camp >1500u from outer push should finish camp first (FARM=%.2f > PUSH=%.2f)", fDes, pDes))
end)

-- 7. Bug #3 Regression Lock: Low-HP exposed river wave into fog!
Test({
	id = "FARM-08",
	name = "Bug #3 Fix: <45% HP core does NOT farm exposed river wave when enemies are missing in fog",
	source = "Bug #3 / farm_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, hpPct = 0.42, loc = Vector(-500, -500, 128) },
			{ pid = 1, pos = 2, nw = 9500,  loc = Vector(-4000, -3500, 128) },
			{ pid = 2, pos = 3, nw = 8500,  loc = Vector(-4500, -1000, 128) },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-4600, -1200, 128) },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(-4700, -1100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, canBeSeen = false, lastSeenAgo = 15, loc = Vector(1000, 1000, 128) },
			{ pid = 6, pos = 2, nw = 10500, canBeSeen = false, lastSeenAgo = 15, loc = Vector(1200, 1100, 128) },
			{ pid = 7, pos = 3, nw = 9500,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(1500, 800, 128) },
			{ pid = 8, pos = 4, nw = 6000,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(1600, 700, 128) },
			{ pid = 9, pos = 5, nw = 5500,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(1700, 600, 128) },
		},
		laneCreeps = {
			{ team = TEAM_DIRE, loc = Vector(-400, -400, 128) },
			{ team = TEAM_DIRE, loc = Vector(-380, -420, 128) },
		},
		camps = {},
	})
	local farmMode = w.loadMode("mode_farm_generic.lua")
	local fDes = farmMode.GetDesire()
	AssertLe(fDes, 0.25, "Low-HP (42%) Pos 1 must not stay farming exposed river wave into fog")
end)
