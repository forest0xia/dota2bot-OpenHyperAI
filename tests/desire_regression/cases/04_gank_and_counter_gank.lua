-- ============================================================================
-- Suite 04: Catchability-Based Tower Dive, Dynamic Escalation & Geometric Invades
-- Neutral Lineup-Agnostic Authoritative Regression Suite
-- Covers: I-5, I-6, I-18 | Bug #2, Bug #4 | C-01, C-03, C-08
-- ============================================================================

-- 1. C-01 Resolved: Post-laning 5v1 catchable under enemy tower with 0 backup MUST allow tower-dive!
Test({
	id = "C01-DIVE-OK",
	name = "C-01 Resolved: Post-laning 5 healthy allies next to 1 catchable low-HP enemy under enemy Top T1 (0 backup) MUST dive",
	source = "C-01 Resolution / gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1300, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, hpPct = 0.95, loc = Vector(-4950, 5550, 128) },
			{ pid = 1, pos = 2, nw = 11500, hpPct = 0.95, loc = Vector(-4900, 5600, 128) },
			{ pid = 2, pos = 3, nw = 10000, hpPct = 0.95, loc = Vector(-4850, 5650, 128), stunDur = 3.2 },
			{ pid = 3, pos = 4, nw = 6500,  hpPct = 0.95, loc = Vector(-4880, 5580, 128), stunDur = 4.5 },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.95, loc = Vector(-4920, 5520, 128), stunDur = 2.5 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, hpPct = 0.35, loc = Vector(-4650, 5800, 128) },
			{ pid = 6, pos = 2, nw = 11000, loc = Vector(5500, -1500, 128) },
			{ pid = 7, pos = 3, nw = 9500,  loc = Vector(5600, -1600, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(5400, -1400, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(5700, -1550, 128) },
		},
	})
	w.State.gankPlan = {
		kind = "counter_gank", targetPid = 5, targetLoc = Vector(-4650, 5800, 128),
		squad = { [0]=true, [1]=true, [2]=true, [3]=true, [4]=true },
		squadList = { 0, 1, 2, 3, 4 }, squadPower = 90000, expiresAt = WORLD.time + 20,
	}
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertTrue(order ~= nil and order.active and (order.kind == "counter_gank" or order.kind == "hunt_hero"),
		"5v1 catchable enemy under enemy Top T1 with 0 backup MUST allow tower-dive (got active=" .. tostring(order and order.active) .. ")")
end)

-- 2. C-01 Laning Phase Gate: Do NOT dive enemy towers to chase heroes during laning phase!
Test({
	id = "C01-LANING-GATE",
	name = "C-01 Laning Gate: Lv3 hero does NOT dive under alive enemy T1 to chase a 60% HP hero during laning",
	source = "C-01 Resolution / gank_squad.lua & invade_routes.lua",
}, function()
	local enemyBotT1 = Vector(6200, -1800, 128)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 240, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, nw = 1600, level = 3, hpPct = 0.85, loc = Vector(5850, -2150, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, nw = 1700, level = 4, loc = Vector(-500, -500, 128) },
			{ pid = 2, pos = 3, lane = LANE_TOP, nw = 1500, level = 3, loc = Vector(-6000, 2200, 128) },
			{ pid = 3, pos = 4, lane = LANE_TOP, nw = 1000, level = 2, loc = Vector(-6050, 2100, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, nw = 1000, level = 2, loc = Vector(5800, -2200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 1600, level = 3, loc = Vector(-5900, 2400, 128) },
			{ pid = 6, pos = 2, nw = 1700, level = 4, loc = Vector(-400, -400, 128) },
			{ pid = 7, pos = 3, nw = 1500, level = 3, hpPct = 0.60, loc = Vector(6250, -1750, 128) },
			{ pid = 8, pos = 4, nw = 1000, level = 2, hpPct = 0.80, loc = Vector(6300, -1700, 128) },
			{ pid = 9, pos = 5, nw = 1000, level = 2, loc = Vector(-5800, 2500, 128) },
		},
	})
	AssertFalse(w.Strategy.CanSquadDiveEnemyTower(w.allies, w.enemies[3], enemyBotT1),
		"Laning phase (<8m) must forbid diving alive enemy tower to chase heroes")
end)

-- 3. C-01 Backup Check: Small 2-man squad does NOT dive enemy tower when 2+ enemies can back up!
Test({
	id = "C01-BACKUP-ABORT",
	name = "C-01 Backup Check: 2 allies chasing 1 enemy under enemy T1 abort dive when 2 enemy backups are within 2200u",
	source = "C-01 Resolution / gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1300, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, loc = Vector(1000, -4500, 128) },
			{ pid = 1, pos = 2, nw = 11500, loc = Vector(-1500, -1400, 128) },
			{ pid = 2, pos = 3, nw = 10000, loc = Vector(-4900, 5600, 128) },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(-4950, 5550, 128) },
			{ pid = 4, pos = 5, nw = 6000,  loc = Vector(800, -4600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, hpPct = 0.45, loc = Vector(-4650, 5800, 128) },
			{ pid = 6, pos = 2, nw = 11500, loc = Vector(-3400, 5700, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(-3300, 5650, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(5400, -1400, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(5700, -1550, 128) },
		},
	})
	w.State.gankPlan = {
		kind = "hunt_hero", targetPid = 5, targetLoc = Vector(-4650, 5800, 128),
		squad = { [2]=true, [3]=true }, squadList = { 2, 3 }, squadPower = 25000, expiresAt = WORLD.time + 20,
	}
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertFalse(order ~= nil and order.active and order.kind == "hunt_hero",
		"2-man squad must abort tower dive when >=2 enemy backups are within 2200u")
end)

-- 4. Bug #4 Fix: Dynamic Bottom-Up Gank Squad Escalation vs Fed Enemy Core!
Test({
	id = "GANK-01",
	name = "I-5 Dynamic Escalation: Against a fed high-NW Lv21 enemy core, underpowered {5,4,3} escalates bottom-up to include Pos 2",
	source = "Bug #4 / I-5 gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 11500, level = 15, loc = Vector(-1500, -4200, 128) },
			{ pid = 1, pos = 2, nw = 13000, level = 16, loc = Vector(-2000, -1000, 128), stunDur = 1.5 },
			{ pid = 2, pos = 3, nw = 7000,  level = 13, loc = Vector(-2200, -800, 128), stunDur = 1.5 },
			{ pid = 3, pos = 4, nw = 4200,  level = 11, loc = Vector(-2300, -900, 128), stunDur = 1.5 },
			{ pid = 4, pos = 5, nw = 3800,  level = 11, loc = Vector(-2400, -850, 128), stunDur = 1.0 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 30000, level = 22, maxHp = 4200, loc = Vector(-2600, -400, 128) },
			{ pid = 6, pos = 2, nw = 11000, loc = Vector(4500, 4200, 128) },
			{ pid = 7, pos = 3, nw = 9000,  loc = Vector(4600, 4300, 128) },
			{ pid = 8, pos = 4, nw = 6000,  loc = Vector(4700, 4100, 128) },
			{ pid = 9, pos = 5, nw = 5500,  loc = Vector(4800, 4200, 128) },
		},
	})
	local order = w.Strategy.GetBotGankOrder(w.allies[2])
	AssertTrue(order ~= nil and order.active, "Pos 2 must be escalated into gank squad against fed 25k Lv21 enemy core")
	AssertTrue(order.kind == "counter_gank" or order.kind == "hunt_hero", "Expected counter_gank/hunt_hero, got " .. tostring(order.kind))
end)

-- 5. Bug #2 Fix: Lua ternary trap in gank_squad.lua!
Test({
	id = "GANK-02",
	name = "Bug #2 / I-6: Down-hero behind team (4 alive vs 5 enemies, Pos 1 dead) NEVER launches invade or behind 4v5 counter-gank",
	source = "Bug #2 / gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, alive = false, respawnRemaining = 35 },
			{ pid = 1, pos = 2, nw = 10500, loc = Vector(-2000, -1500, 128) },
			{ pid = 2, pos = 3, nw = 8500,  loc = Vector(-2100, -1400, 128) },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-2200, -1450, 128) },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(-2300, -1500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, canBeSeen = false, lastSeenAgo = 15, loc = Vector(2000, 2000, 128) },
			{ pid = 6, pos = 2, nw = 12500, canBeSeen = false, lastSeenAgo = 15, loc = Vector(2200, 2100, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(-2800, -1000, 128) },
			{ pid = 8, pos = 4, nw = 6500,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(2500, 1800, 128) },
			{ pid = 9, pos = 5, nw = 6000,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(2600, 1900, 128) },
		},
	})
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertFalse(order ~= nil and order.active, "Down-hero behind team (4v5, Pos 1 dead) must NOT launch 4v5 counter-gank (got " .. tostring(order and order.kind) .. ")")
end)

-- 6. Resolved C-08: Abolish R21 -10k Blind Ban + Canonical Geometric Highground Invade Routes!
Test({
	id = "C08-NO-R21-BAN",
	name = "C-08 Resolved (R21 Abolished): Full-alive 5v5 behind team (-11.5k) CAN invade enemy jungle along safe geometric route",
	source = "C-08 Resolution / gank_squad.lua & invade_routes.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, loc = Vector(-1500, -2500, 128) },
			{ pid = 1, pos = 2, nw = 9500,  loc = Vector(-1400, -2400, 128) },
			{ pid = 2, pos = 3, nw = 8000,  loc = Vector(-1300, -2300, 128), stunDur = 3.2 },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-1350, -2350, 128), stunDur = 4.5 },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(-1450, -2450, 128), stunDur = 2.5 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, canBeSeen = false, lastSeenAgo = 15, loc = Vector(2000, 2000, 128) },
			{ pid = 6, pos = 2, nw = 13000, canBeSeen = false, lastSeenAgo = 15, loc = Vector(2200, 2100, 128) },
			{ pid = 7, pos = 3, nw = 10500, canBeSeen = false, lastSeenAgo = 15, loc = Vector(2400, 1900, 128) },
			{ pid = 8, pos = 4, nw = 6500,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(2500, 1800, 128) },
			{ pid = 9, pos = 5, nw = 6000,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(2600, 1700, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true, [TOWER_BOT_1] = true } },
	})
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertTrue(order ~= nil and order.active and order.kind == "invade_jungle",
		"Full-alive behind team (-11.5k) must invade via safe geometric route (got active=" .. tostring(order and order.active) .. ", kind=" .. tostring(order and order.kind) .. ")")
	AssertTrue(order.routeWaypoints ~= nil and #order.routeWaypoints >= 2, "Invade order must carry safe highground routeWaypoints")
end)

Test({
	id = "C08-ROUTES",
	name = "C-08 Resolved: Safe geometric highground invade routes defined for BOTH Radiant & Dire across Large Jungle, Small/Triangle Jungle & Outer Rim",
	source = "C-08 Resolution / invade_routes.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 1500 })
	local radLarge = w.Strategy.GetSafeInvadeRoute(TEAM_RADIANT, "large")
	AssertGe(#radLarge.waypoints, 3, "Radiant large jungle route needs >=3 geometric waypoints")
	AssertTrue(radLarge.waypoints[1].x < 0 and radLarge.waypoints[1].y > 3000, "Radiant large starts from Top lane entry")
	AssertTrue(radLarge.waypoints[#radLarge.waypoints].y > radLarge.waypoints[#radLarge.waypoints - 1].y, "Radiant large finishes pushing upward/north from highground")

	local direLarge = w.Strategy.GetSafeInvadeRoute(TEAM_DIRE, "large")
	AssertGe(#direLarge.waypoints, 3, "Dire large jungle route needs >=3 geometric waypoints")
	AssertTrue(direLarge.waypoints[1].x > 1000 and direLarge.waypoints[1].y < -3000, "Dire large starts from Bot lane entry")
	AssertTrue(direLarge.waypoints[#direLarge.waypoints].y < direLarge.waypoints[#direLarge.waypoints - 1].y, "Dire large finishes advancing downward toward Radiant Bot T2")

	local radSmall = w.Strategy.GetSafeInvadeRoute(TEAM_RADIANT, "small")
	AssertTrue(radSmall.waypoints[1].x > 4000 and radSmall.waypoints[#radSmall.waypoints].x < radSmall.waypoints[1].x,
		"Radiant small/triangle enters behind Dire Bot T2 heading left below Ancients")
	local direSmall = w.Strategy.GetSafeInvadeRoute(TEAM_DIRE, "small")
	AssertTrue(direSmall.waypoints[1].x < -4000 and direSmall.waypoints[#direSmall.waypoints].x > direSmall.waypoints[1].x,
		"Dire small/triangle enters from Radiant Top T2 heading southeast")

	local radOuter = w.Strategy.GetSafeInvadeRoute(TEAM_RADIANT, "outer")
	AssertTrue(radOuter.pincerLeft ~= nil and radOuter.pincerRight ~= nil, "Outer rim route must provide dual pincer flanks")
end)

-- 7. R11 Enemy-Aegis Guard
Test({
	id = "GANK-03",
	name = "R11 Enemy Aegis Guard: Team does NOT launch offensive hunt_hero or invade_jungle into enemy Aegis when lead <3.5k",
	source = "R11 gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, loc = Vector(-2000, -1500, 128) },
			{ pid = 1, pos = 2, nw = 11500, loc = Vector(-1900, -1400, 128) },
			{ pid = 2, pos = 3, nw = 10000, loc = Vector(-1800, -1300, 128) },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(-1850, -1350, 128) },
			{ pid = 4, pos = 5, nw = 6000,  loc = Vector(-1950, -1450, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, hasAegis = true, loc = Vector(1000, 1000, 128) },
			{ pid = 6, pos = 2, nw = 12000, loc = Vector(4500, 4000, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(4600, 4100, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(4700, 4200, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(4800, 4300, 128) },
		},
	})
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertFalse(order ~= nil and order.active, "Must not launch hunt_hero/invade_jungle into enemy Aegis")
end)
