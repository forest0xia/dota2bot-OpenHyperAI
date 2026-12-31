-- ============================================================================
-- Suite 06: Roshan/Tormentor Casualty & Ambush-Wait Matrix, Wards, GPM-ETA Routing
-- Neutral Lineup-Agnostic Authoritative Regression Suite
-- Covers: I-4, I-12, I-18 | Pitfalls #17, #20, #23 | C-09, C-11
-- ============================================================================

-- 1. I-4: Roshan fountain-respawn non-abort + 5-min pit relocation guard
Test({
	id = "ROSH-01",
	name = "I-4: Committed ahead Roshan fight MUST NOT abort merely because enemies are in their fountain >9000u away",
	source = "I-4 roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1530, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 15500, level = 17, atkDmg = 185, spa = 0.50 },
			{ pid = 1, pos = 2, nw = 14500, level = 17, atkDmg = 165, spa = 0.55 },
			{ pid = 2, pos = 3, nw = 12000, level = 16, atkDmg = 135, spa = 0.70, maxHp = 2400, armor = 16 },
			{ pid = 3, pos = 4, nw = 7500,  level = 14 },
			{ pid = 4, pos = 5, nw = 7000,  level = 14 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(6500, 6000, 128) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(6400, 5900, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(6300, 5800, 128) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(6500, 5900, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(6400, 6000, 128) },
		},
	})
	local pit = w.J.GetCurrentRoshanLocation()
	for i, al in ipairs(w.allies) do al._loc = pit + Vector(i * 40, 0, 0) end
	w.spawnRoshan(0.65)
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 15, reason = "pickoff_rosh", stage = "attack",
		startPitSide = (pit.x < 0) and "top" or "bot",
	}
	w.advanceTime(1.0)
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertTrue(dec.active, "Ahead 5v5 Roshan with enemies in fountain must continue (got reason=" .. tostring(dec.reason) .. ")")
end)

Test({
	id = "ROSH-02",
	name = "Pitfall #23: Must NOT start new Roshan within 95s of 5-minute day/night pit relocation",
	source = "Pitfall #23 roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1450, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 16000, level = 17, atkDmg = 190, spa = 0.50, loc = Vector(-4000, -3500, 128) },
			{ pid = 1, pos = 2, nw = 15000, level = 17, atkDmg = 170, spa = 0.55, loc = Vector(-3900, -3400, 128) },
			{ pid = 2, pos = 3, nw = 12000, level = 16, atkDmg = 135, spa = 0.70, maxHp = 2400, armor = 16, loc = Vector(-3800, -3300, 128) },
			{ pid = 3, pos = 4, nw = 7500,  level = 14, loc = Vector(-4100, -3500, 128) },
			{ pid = 4, pos = 5, nw = 7000,  level = 14, loc = Vector(-4050, -3450, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, alive = false, respawnRemaining = 50 },
			{ pid = 6, pos = 2, nw = 11000, alive = false, respawnRemaining = 50 },
			{ pid = 7, pos = 3, nw = 9500,  loc = Vector(5000, 4800, 128) },
			{ pid = 8, pos = 4, nw = 6000,  loc = Vector(5100, 4900, 128) },
			{ pid = 9, pos = 5, nw = 5500,  loc = Vector(5200, 4850, 128) },
		},
	})
	AssertFalse(w.Strategy.EvaluateRoshanDecision(w.allies[1]).active, "Must not start Roshan 50s before pit flip")
end)

-- 2. C-11 Resolved: En-Route 5v2 Pickoff, Casualty Matrix & Behind Pit-Ambush Wait!
Test({
	id = "C11-ENROUTE-5V2",
	name = "C-11 Resolved: En-route (>1800u from pit) spotting 2 enemies yields ROSH <=0.86 so ATK wipes them first",
	source = "C-11 Resolution / mode_roshan_generic.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1560, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 16000, level = 17, loc = Vector(-500, -500, 128), recentHeroDmg = 0.5 },
			{ pid = 1, pos = 2, nw = 15000, level = 17, loc = Vector(-400, -400, 128) },
			{ pid = 2, pos = 3, nw = 12000, level = 16, loc = Vector(-450, -450, 128) },
			{ pid = 3, pos = 4, nw = 7500,  level = 14, loc = Vector(-550, -550, 128) },
			{ pid = 4, pos = 5, nw = 7000,  level = 14, loc = Vector(-600, -600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, loc = Vector(-200, -200, 128) },
			{ pid = 6, pos = 2, nw = 12500, loc = Vector(-150, -150, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(4500, 4200, 128) },
			{ pid = 8, pos = 4, nw = 6500,  alive = false, respawnRemaining = 40 },
			{ pid = 9, pos = 5, nw = 6000,  alive = false, respawnRemaining = 40 },
		},
	})
	local pit = w.J.GetCurrentRoshanLocation()
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 5, reason = "pickoff_rosh", stage = "gather",
		startPitSide = (pit.x < 0) and "top" or "bot",
	}
	local des = w.loadMode("mode_roshan_generic.lua").GetDesire()
	AssertLe(des, 0.87, string.format("En-route 5v2 encounter must cap ROSH <=0.86 to wipe them first (got %.2f)", des))
end)

Test({
	id = "C11-ALLY-DOWN-ABORT",
	name = "C-11 Casualty Matrix: Losing an ally mid-Roshan while 5 enemies are alive aborts Roshan (when Roshan >5s from death)",
	source = "C-11 Resolution / roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1530, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 15000, level = 17, atkDmg = 180, spa = 0.55 },
			{ pid = 1, pos = 2, nw = 14000, level = 17, atkDmg = 160, spa = 0.60 },
			{ pid = 2, pos = 3, nw = 11000, level = 16, alive = false, respawnRemaining = 45 },
			{ pid = 3, pos = 4, nw = 7000,  level = 14 },
			{ pid = 4, pos = 5, nw = 6500,  level = 14 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(2000, 1800, 128) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(2100, 1900, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(2200, 1700, 128) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(2300, 1600, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(2400, 1500, 128) },
		},
	})
	local pit = w.J.GetCurrentRoshanLocation()
	for i, al in ipairs(w.allies) do if al._alive then al._loc = pit + Vector(i * 40, 0, 0) end end
	w.spawnRoshan(0.85)
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 10, reason = "lead_rosh", stage = "attack",
		startPitSide = (pit.x < 0) and "top" or "bot",
	}
	w.advanceTime(1.0)
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertFalse(dec.active, "Ally casualty (4v5) with Roshan at 85% HP must abort Roshan!")
end)

Test({
	id = "C11-AMBUSH-WAIT",
	name = "C-11 Pit Ambush Wait: Behind 5v5 at pit enters ambush_wait -> engages once enemy HP drops mid-Roshan",
	source = "C-11 Resolution / roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1560, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 12500, level = 16, hpPct = 0.95 },
			{ pid = 1, pos = 2, nw = 12000, level = 16, hpPct = 0.95 },
			{ pid = 2, pos = 3, nw = 9500,  level = 15, hpPct = 0.95 },
			{ pid = 3, pos = 4, nw = 6000,  level = 13, hpPct = 0.95 },
			{ pid = 4, pos = 5, nw = 5500,  level = 13, hpPct = 0.95 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14500, level = 17, hpPct = 0.95 },
			{ pid = 6, pos = 2, nw = 14000, level = 17, hpPct = 0.95 },
			{ pid = 7, pos = 3, nw = 11500, level = 16, hpPct = 0.95 },
			{ pid = 8, pos = 4, nw = 7000,  level = 14, hpPct = 0.95 },
			{ pid = 9, pos = 5, nw = 6500,  level = 14, hpPct = 0.95 },
		},
	})
	local pit = w.J.GetCurrentRoshanLocation()
	for i, al in ipairs(w.allies) do al._loc = pit + Vector(-1200 - i * 40, -600, 128) end
	for i, en in ipairs(w.enemies) do en._loc = pit + Vector(i * 35, 20, 128) end
	local rosh = w.spawnRoshan(0.90)
	w.advanceTime(1.0)

	local dec1 = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertTrue(dec1.active and dec1.phase == "ambush_wait",
		"Behind 5v5 seeing full-HP enemy 5-man hitting Roshan must enter ambush_wait (got active=" .. tostring(dec1.active) .. ", phase=" .. tostring(dec1.phase) .. ")")

	rosh._hp = math.floor(rosh._maxHp * 0.48)
	for _, en in ipairs(w.enemies) do en._hp = math.floor(en._maxHp * 0.55) end
	w.advanceTime(1.0)
	local dec2 = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertTrue(dec2.active and dec2.phase == "ambush_engage",
		"Once enemy 5-man is chipped to 55% HP mid-Roshan, behind squad must trigger ambush_engage (got phase=" .. tostring(dec2.phase) .. ")")
end)

-- 3. Tormentor I-12 & Pitfall #17 + Ward Deward I-18
Test({
	id = "TOR-01",
	name = "I-12: 1st Tormentor hard lock MUST NOT start when team is down heroes",
	source = "I-12 tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 920,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 12, loc = Vector(1000, -4500, 128) },
			{ pid = 1, pos = 2, nw = 8000, level = 12, loc = Vector(-1500, -1400, 128) },
			{ pid = 2, pos = 3, nw = 6500, level = 11, alive = false, respawnRemaining = 30 },
			{ pid = 3, pos = 4, nw = 4500, level = 9,  loc = Vector(-4000, 500, 128) },
			{ pid = 4, pos = 5, nw = 4000, level = 9,  loc = Vector(800, -4600, 128) },
		},
	})
	w.State.tormentorDriverLastTick = WORLD.time
	AssertEq(w.Strategy.GetTormentorLockLevel(), "none", "1st Tormentor must not hard-lock while down a hero")
end)

Test({
	id = "C11-TOR-AEGIS",
	name = "R20 Soft Tormentor Block: Subsequent Tormentor does NOT divert an Aegis team",
	source = "tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1560,
		allies = {
			{ pid = 0, pos = 1, nw = 16000, level = 17, hasAegis = true, loc = Vector(0, 0, 128) },
			{ pid = 1, pos = 2, nw = 15000, level = 17, loc = Vector(-200, -100, 128) },
			{ pid = 2, pos = 3, nw = 12000, level = 16, loc = Vector(-100, -200, 128) },
			{ pid = 3, pos = 4, nw = 7500,  level = 14, loc = Vector(-300, -200, 128) },
			{ pid = 4, pos = 5, nw = 7000,  level = 14, loc = Vector(-250, -250, 128) },
		},
	})
	w.State.tormentorDriverLastTick = WORLD.time
	w.State.tormentorKilledCount = 1
	w.State.tormentorLastKillTime = 950
	AssertEq(w.Strategy.GetTormentorLockLevel(), "none", "Soft Tormentor must not divert an Aegis team")
end)

Test({
	id = "TOR-02",
	name = "Pitfall #17: 15:00 Lv11-12 realistic squad Tormentor kill time > 18s (zero lifesteal + 0.78x uptime)",
	source = "Pitfall #17 tormentor_sim.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 900,
		allies = {
			{ pid = 0, pos = 1, nw = 6500, level = 12, maxHp = 1250, atkDmg = 115, spa = 0.75 },
			{ pid = 1, pos = 2, nw = 6500, level = 12, maxHp = 1150, atkDmg = 110, spa = 0.75 },
			{ pid = 2, pos = 3, nw = 5500, level = 11, maxHp = 1650, atkDmg = 95,  spa = 0.90 },
			{ pid = 3, pos = 4, nw = 3500, level = 9,  maxHp = 950,  atkDmg = 65,  spa = 1.10 },
			{ pid = 4, pos = 5, nw = 3200, level = 9,  maxHp = 900,  atkDmg = 60,  spa = 1.15 },
		},
	})
	local stats = w.Strategy.GetTormentorStatsAtTime(900, false)
	local sim = w.Strategy.SimulateTormentorFight(w.allies, stats.shield, true, 900, false, false, 1.0)
	AssertGt(sim.killSec, 18.0, string.format("15:00 Tormentor sim killSec must be >18s (got %.1fs)", sim.killSec or -1))
end)

Test({
	id = "WARD-01",
	name = "Pitfall #20 / I-18: Pos 1 walking next to a revealed enemy ward gets high WARD desire to deward it",
	source = "Pitfall #20 mode_ward_generic.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 900, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, loc = Vector(-4000, 1200, 128) },
			{ pid = 1, pos = 2, nw = 8000, loc = Vector(-1500, -1400, 128) },
			{ pid = 2, pos = 3, nw = 7000, loc = Vector(-4100, 1100, 128) },
			{ pid = 3, pos = 4, nw = 4500, loc = Vector(-4200, 1000, 128) },
			{ pid = 4, pos = 5, nw = 4000, loc = Vector(800, -4600, 128) },
		},
	})
	w.spawnEnemyWard(Vector(-3750, 1200, 128))
	AssertGe(w.loadMode("mode_ward_generic.lua").GetDesire(), 0.70, "Pos 1 next to revealed enemy ward must deward it")
end)

-- 4. C-09 Resolved: Dynamic GPM-ETA Assignment (Lineup- & Item-Name-Agnostic!)
Test({
	id = "C09-GPM-FAST-CORE",
	name = "C-09 Resolved: High-GPM Pos 3 finishes a 3725g team counter slot faster than low-GPM broke Pos 5 -> Pos 3 wins ETA",
	source = "C-09 Resolution / aba_counter_items.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 12500 },
			{ pid = 1, pos = 2, nw = 12000 },
			{ pid = 2, pos = 3, nw = 11000, gold = 800 },
			{ pid = 3, pos = 4, nw = 5000,  gold = 200 },
			{ pid = 4, pos = 5, nw = 4000,  gold = 100 },
		},
	})
	local CI = require(GetScriptDirectory() .. '/FunLib/aba_counter_items')
	CI.ResetTeamClaims()
	local bestPid = CI.PickFastestCounterBuilder(3725, { w.allies[3], w.allies[5] })
	AssertEq(bestPid, w.allies[3]:GetPlayerID(), "Fast-GPM Pos 3 must beat broke Pos 5 on team counter ETA")
end)

Test({
	id = "C09-GPM-FAST-SUPP",
	name = "C-09 Resolved: Rich Pos 5 with saved gold & higher live GPM finishes 3725g team counter slot faster than starved Pos 3 -> Pos 5 wins ETA",
	source = "C-09 Resolution / aba_counter_items.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 720, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, nw = 5500 },
			{ pid = 1, pos = 2, nw = 5500 },
			{ pid = 2, pos = 3, nw = 3000, gold = 100 },
			{ pid = 3, pos = 4, nw = 3000, gold = 200 },
			{ pid = 4, pos = 5, nw = 3600, gold = 1400 },
		},
	})
	local CI = require(GetScriptDirectory() .. '/FunLib/aba_counter_items')
	CI.ResetTeamClaims()
	local bestPid = CI.PickFastestCounterBuilder(3725, { w.allies[3], w.allies[5] })
	AssertEq(bestPid, w.allies[5]:GetPlayerID(), "Rich Pos 5 with faster ETA must beat starved Pos 3 on team counter ETA")
end)
