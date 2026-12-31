-- ============================================================================
-- Suite 25: Round 12J Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Pre-game opening bounty march beats laning desire at -22s (synced with
--      -26s walk start so Pos 2/3/4 arrive at river rune before 0:00 horn)
--   2) Laning retreat behind own T1 tower refuses wasteful Fountain teleport
--      at 38-55% HP when enemies are outside 700u
--   3) Standing enemy T2 fog margin requires +2 confirmed hero margin (C-05
--      tower defensive value) or >=3.5k lead instead of walking 5v4 into fog
--   4) Behind-team Roshan rejects 1-kill trigger (<-1.5k), ignores outside-pit
--      ranged caster supports in squad_battered abort, and peels >=1050u past
--      Roshan leash
-- ============================================================================

Test({
	id = "R12J-PREGAME-RUNE-MARCH-DESIRE",
	name = "R12J Forensics: Pre-game opening rune desire hits >=0.90 at -22s so river squad leaves lane staging in time for 0:00 horn",
	source = "R12J / rune_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = -22, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 600, level = 1, hpPct = 1.0, loc = Vector(-500, -4800, 128) },
			{ pid = 1, pos = 2, nw = 600, level = 1, hpPct = 1.0, loc = Vector(-2500, -1200, 128) },
			{ pid = 2, pos = 3, nw = 600, level = 1, hpPct = 1.0, loc = Vector(-2400, -1100, 128) },
			{ pid = 3, pos = 4, nw = 600, level = 1, hpPct = 1.0, loc = Vector(-2300, -1050, 128) },
			{ pid = 4, pos = 5, nw = 600, level = 1, hpPct = 1.0, loc = Vector(-400, -4850, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 600, level = 1, loc = Vector(6500, 6000, 128) },
			{ pid = 6, pos = 2, nw = 600, level = 1, loc = Vector(6500, 6000, 128) },
			{ pid = 7, pos = 3, nw = 600, level = 1, loc = Vector(6500, 6000, 128) },
			{ pid = 8, pos = 4, nw = 600, level = 1, loc = Vector(6500, 6000, 128) },
			{ pid = 9, pos = 5, nw = 600, level = 1, loc = Vector(6500, 6000, 128) },
		},
	})
	local runeMode = w.loadMode("mode_rune_generic.lua")
	local des = runeMode.GetDesire()
	AssertGe(des, 0.90,
		string.format("Pre-game rune desire at -22s must be >=0.90 to beat laning(0.84) and reach river before 0:00 (got %.2f)", des))
end)

Test({
	id = "R12J-LANING-NO-FOUNTAIN-TP-BEHIND-TOWER",
	name = "R12J Forensics: Laning core retreating behind own T1 at 42% HP refuses wasteful Fountain teleport",
	source = "R12J / tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 450, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 1800, level = 4, hpPct = 0.42, tpCd = 0, recentHeroDmg = 2.0, activeMode = BOT_MODE_RETREAT, activeModeDesire = 0.85, loc = Vector(4550, -6150, 128) },
			{ pid = 1, pos = 2, nw = 2400, level = 6, hpPct = 0.90, loc = Vector(-900, -800, 128) },
			{ pid = 2, pos = 3, nw = 2100, level = 5, hpPct = 0.85, loc = Vector(-6100, 4200, 128) },
			{ pid = 3, pos = 4, nw = 1400, level = 4, hpPct = 0.85, loc = Vector(-6000, 4100, 128) },
			{ pid = 4, pos = 5, nw = 1300, level = 4, hpPct = 0.48, loc = Vector(4600, -6100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 1900, level = 4, loc = Vector(-5900, 5200, 128) },
			{ pid = 6, pos = 2, nw = 2500, level = 6, loc = Vector(200, 150, 128) },
			{ pid = 7, pos = 3, nw = 2200, level = 5, loc = Vector(5550, -5800, 128) },
			{ pid = 8, pos = 4, nw = 1500, level = 4, loc = Vector(5600, -5700, 128) },
			{ pid = 9, pos = 5, nw = 1400, level = 4, loc = Vector(-5800, 5300, 128) },
		},
	})
	local des = w.evalDefendTp(w.allies[1])
	AssertEq(des, BOT_ACTION_DESIRE_NONE,
		string.format("42%% HP laning core safely behind own T1 (enemies >900u away) must NOT waste teleport to Fountain (got %.2f)", des))
end)

Test({
	id = "R12J-ORGANIC-T2-FOG-TOWER-MARGIN",
	name = "R12J Forensics: Standing enemy T2 refuses blind local-outnumber push into 4 unconfirmed enemies in fog, but allows push once >=2 enemies show far/dead",
	source = "R12J / organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1020, activeBotIdx = 1,
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_MID] = Vector(900, 880, 128) } },
		allies = {
			{ pid = 0, pos = 1, nw = 3900, level = 8,  loc = Vector(840, 900, 128) },
			{ pid = 1, pos = 2, nw = 6600, level = 10, loc = Vector(850, 780, 128) },
			{ pid = 2, pos = 3, nw = 4850, level = 9,  loc = Vector(830, 850, 128) },
			{ pid = 3, pos = 4, nw = 3500, level = 9,  loc = Vector(790, 840, 128) },
			{ pid = 4, pos = 5, nw = 2750, level = 7,  loc = Vector(810, 800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 3850, level = 7, loc = Vector(2800, 2200, 128),  lastSeenAgo = 12.0, visible = false },
			{ pid = 6, pos = 2, nw = 4800, level = 9, loc = Vector(-3900, 5500, 128), lastSeenAgo = 1.0,  visible = true },
			{ pid = 7, pos = 3, nw = 4900, level = 9, loc = Vector(2100, 2400, 128),  lastSeenAgo = 10.0, visible = false },
			{ pid = 8, pos = 4, nw = 3200, level = 7, loc = Vector(2800, 1950, 128),  lastSeenAgo = 11.0, visible = false },
			{ pid = 9, pos = 5, nw = 2650, level = 8, loc = Vector(2450, 2450, 128),  lastSeenAgo = 10.0, visible = false },
		},
	})
	-- 5 allies with +2.2k lead vs 4 unconfirmed enemies behind standing Mid T2 -> must NOT blindly push T2!
	local orgTrap = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_MID)
	AssertFalse(orgTrap.allow,
		string.format("5-man (+2.2k) after Mid T1 fall must NOT blindly walk into standing Mid T2 with 4 unconfirmed enemies in fog (got mode=%s)", tostring(orgTrap.mode)))

	-- Once a 2nd enemy is confirmed dead/far (>=3800u away), unconfirmed=3 -> 5 allies >= 3+2 -> allowed!
	w.enemies[1]._alive = false
	WORLD.time = WORLD.time + 1.0
	local orgSafe = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_MID)
	AssertTrue(orgSafe.allow and orgSafe.mode == "local_outnumber",
		"5-man facing <=3 unconfirmed enemies at standing T2 must be allowed to press T2 organically")
end)

Test({
	id = "R12J-ROSHAN-BEHIND-1KILL-GATE-AND-CASTER-BATTERED",
	name = "R12J Forensics: Behind team (-4.2k) rejects 1-kill Roshan, non-entering caster outside pit never blocks squad_battered abort, and 26% HP hero peels >=1050u past leash",
	source = "R12J / roshan.lua & mode_roshan_generic.lua",
}, function()
	-- 1) Behind team (-4.2k total NW, 1 enemy dead) at 27.4m must NOT trigger Roshan
	local wBehind = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1644, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 6400,  level = 11, hpPct = 0.65, atkDmg = 135, spa = 0.68, armor = 12, loc = Vector(450, -4100, 128) },
			{ pid = 1, pos = 2, nw = 10600, level = 15, hpPct = 1.00, atkDmg = 165, spa = 0.72, armor = 11, loc = Vector(-1050, -3700, 128) },
			{ pid = 2, pos = 3, nw = 7600,  level = 12, hpPct = 0.70, atkDmg = 115, spa = 1.00, armor = 16, atkRange = 150, loc = Vector(-3800, 90, 128) },
			{ pid = 3, pos = 4, nw = 4800,  level = 12, hpPct = 1.00, atkDmg = 68,  spa = 1.40, atkRange = 600, loc = Vector(-5400, 850, 128) },
			{ pid = 4, pos = 5, nw = 4600,  level = 10, hpPct = 1.00, atkDmg = 62,  spa = 1.45, atkRange = 600, loc = Vector(50, -6050, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8400, level = 12, loc = Vector(-700, 4600, 128) },
			{ pid = 6, pos = 2, nw = 9600, level = 16, alive = false, respawnRemaining = 52 },
			{ pid = 7, pos = 3, nw = 9800, level = 14, loc = Vector(3100, 1650, 128) },
			{ pid = 8, pos = 4, nw = 7100, level = 11, loc = Vector(2100, 5050, 128) },
			{ pid = 9, pos = 5, nw = 5400, level = 13, loc = Vector(1700, 6150, 128) },
		},
	})
	wBehind.spawnRoshan(1.0)
	local decBehind = wBehind.Strategy.EvaluateRoshanDecision(wBehind.allies[1])
	AssertFalse(decBehind.active,
		string.format("Team behind -6.3k total NW with only 1 enemy dead must NOT start Roshan (got reason=%s)", tostring(decBehind.reason)))

	-- 2) Battered pit fighters (<26% HP) with ONLY a full-HP ranged caster support outside pit must abort squad_battered!
	local wBat = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1680, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 7000,  level = 11, hpPct = 0.24, atkDmg = 135, spa = 0.68, atkRange = 330 },
			{ pid = 1, pos = 2, nw = 10600, level = 15, hpPct = 0.13, atkDmg = 165, spa = 0.72, atkRange = 500 },
			{ pid = 2, pos = 3, nw = 7600,  level = 12, hpPct = 0.10, atkDmg = 115, spa = 1.00, atkRange = 150 },
			{ pid = 3, pos = 4, nw = 4800,  level = 12, hpPct = 1.00, atkDmg = 65,  spa = 1.45, atkRange = 600 },
			{ pid = 4, pos = 5, nw = 4600,  level = 10, hpPct = 1.00, atkDmg = 60,  spa = 1.50, atkRange = 600, loc = Vector(-6000, -6000, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8400, level = 12, loc = Vector(-4500, 4500, 128) },
			{ pid = 6, pos = 2, nw = 9600, level = 16, alive = false, respawnRemaining = 30 },
			{ pid = 7, pos = 3, nw = 9800, level = 14, loc = Vector(-4800, 4200, 128) },
			{ pid = 8, pos = 4, nw = 7100, level = 11, loc = Vector(-4900, 5400, 128) },
			{ pid = 9, pos = 5, nw = 5400, level = 13, loc = Vector(-5000, 4300, 128) },
		},
	})
	local rosh = wBat.spawnRoshan(0.65)
	local pit = rosh:GetLocation()
	wBat.allies[1]._loc = Vector(pit.x - 120, pit.y + 80, 64)
	wBat.allies[2]._loc = Vector(pit.x - 140, pit.y + 90, 64)
	wBat.allies[3]._loc = Vector(pit.x - 80,  pit.y + 60, 64)
	wBat.allies[4]._loc = Vector(pit.x - 620, pit.y + 560, 64) -- ranged caster outside pit mouth at 100% HP
	wBat.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 25, startPitSide = (pit.x < 0) and "top" or "bot",
		reason = "rosh_temp_adv", stage = "attack", attackStartedAt = WORLD.time - 20,
		gatherStartedAt = WORLD.time - 25, healFlags = {}, needsHuman = false,
	}
	wBat.State.lastTrackerUpdate = -100
	local decBat = wBat.Strategy.EvaluateRoshanDecision(wBat.allies[3])
	AssertFalse(decBat.active,
		"All pit fighters <26% HP with only an outside-pit ranged caster support at 100% HP must abort squad_battered before anyone dies")

	-- 3) 26% HP hero inside pit peels >=1050u out (completely beyond Roshan's ~850u leash!)
	wBat.allies[1]._hp = math.floor(wBat.allies[1]._maxHp * 0.85) -- healthy pit ally keeps campaign active
	wBat.allies[3]._hp = math.floor(wBat.allies[3]._maxHp * 0.26)
	wBat.State.roshanAbortCooldownUntil = -100
	wBat.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 25, startPitSide = (pit.x < 0) and "top" or "bot",
		reason = "rosh_temp_adv", stage = "attack", attackStartedAt = WORLD.time - 20,
		gatherStartedAt = WORLD.time - 25, healFlags = {}, needsHuman = false,
	}
	wBat.State.lastTrackerUpdate = -100
	local roshMode = wBat.loadMode("mode_roshan_generic.lua")
	wBat.allies[3]._actions = {}
	local rDes = roshMode.GetDesire()
	AssertGt(rDes, 0.5, "Roshan mode stays active while healthy core ally is fighting inside pit")
	roshMode.Think()
	local act = wBat.allies[3]._actions[#wBat.allies[3]._actions]
	AssertTrue(act ~= nil and act.kind == "move" and act.loc ~= nil,
		"26% HP hero inside pit must issue survival peel-out move action")
	AssertGe(wBat.J.GetDistance(act.loc, pit), 1050,
		string.format("Peel-out destination must clear Roshan's ~850u leash (>=1050u, got %.0fu)", wBat.J.GetDistance(act.loc, pit)))
end)
