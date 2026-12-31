-- ============================================================================
-- Suite 03: Tower Defense (1.15 - 0.15*n Model), HG Threat-Lane & Wave-Clear
-- Neutral Lineup-Agnostic Authoritative Regression Suite
-- Covers: Pitfalls #2, #5, #23 | Defect B | C-02, C-04, C-05
-- ============================================================================

-- 1. Pitfall #2: Radiant T3 Towers Are <3000u From Fountain
Test({
	id = "DEF-01",
	name = "Pitfall #2: Radiant T3 defense keeps defendLoc on High Ground (never marches to river via fountain<3000 proxy)",
	source = "Pitfall #2 defend/desire.ts",
}, function()
	local midT3 = Vector(-4645, -4141, 256)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13000, loc = Vector(-4700, -4200, 256) },
			{ pid = 1, pos = 2, nw = 12500, loc = Vector(-4750, -4250, 256) },
			{ pid = 2, pos = 3, nw = 10500, loc = Vector(-4680, -4180, 256) },
			{ pid = 3, pos = 4, nw = 7000,  loc = Vector(-4800, -4300, 256) },
			{ pid = 4, pos = 5, nw = 6500,  loc = Vector(-4820, -4320, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14000, loc = Vector(-4100, -3700, 128) },
			{ pid = 6, pos = 2, nw = 13500, loc = Vector(-4050, -3650, 128) },
			{ pid = 7, pos = 3, nw = 11500, loc = Vector(-4200, -3750, 128) },
			{ pid = 8, pos = 4, nw = 7500,  loc = Vector(-4000, -3600, 128) },
			{ pid = 9, pos = 5, nw = 7000,  loc = Vector(-3950, -3550, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
		laneFrontLoc = { [TEAM_DIRE] = { [LANE_MID] = Vector(-2000, -1800, 128) } },
	})
	local DefDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	local DefCache = require(GetScriptDirectory() .. '/FunLib/defend/cache')
	DefDesire.GetDefendDesire(w.allies[1], LANE_MID)
	local ds = DefCache.getDefendState(w.allies[1])
	AssertLt((ds.defendLoc - midT3):Length2D(), 800, "Radiant T3 defendLoc must stay on HG")
end)

-- 2. C-04: Gathered 5v5 HG Brawl + Anti-Stagger 2v5 Hold
Test({
	id = "C04-A",
	name = "C-04: 5 healthy defenders on T3 HG vs 5 siegers MUST set CombatTarget, attack, and yield defend desire <=0.91 for ATK(0.95)",
	source = "defend/desire.ts & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2000, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 11500, hpPct = 0.95, loc = Vector(-4700, -4200, 256) },
			{ pid = 1, pos = 2, nw = 11000, hpPct = 0.95, loc = Vector(-4760, -4240, 256) },
			{ pid = 2, pos = 3, nw = 9500,  hpPct = 0.95, loc = Vector(-4620, -4120, 256) },
			{ pid = 3, pos = 4, nw = 6000,  hpPct = 0.95, loc = Vector(-4800, -4260, 256) },
			{ pid = 4, pos = 5, nw = 5500,  hpPct = 0.95, loc = Vector(-4840, -4300, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 16000, loc = Vector(-4250, -3850, 256) },
			{ pid = 6, pos = 2, nw = 15500, loc = Vector(-4200, -3800, 256) },
			{ pid = 7, pos = 3, nw = 13500, loc = Vector(-4350, -3900, 256) },
			{ pid = 8, pos = 4, nw = 9000,  loc = Vector(-4150, -3780, 256) },
			{ pid = 9, pos = 5, nw = 8500,  loc = Vector(-4100, -3750, 256) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local DefDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	local DefThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	local des = DefDesire.GetDefendDesire(w.allies[1], LANE_MID)
	AssertLe(des, 0.91, string.format("Gathered 5v5 T3 brawl must cap defend desire <=0.91 (got %.2f)", des))
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_MID)
	AssertTrue(w.J.GetProperTarget(w.allies[1]) ~= nil, "Gathered 5v5 T3 defense MUST set target readable via J.GetProperTarget")
end)

Test({
	id = "C04-B",
	name = "C-04: 2 lone defenders on T3 HG vs 5 siegers while 3 allies still arriving MUST hold/kite (not stagger-feed 2v5)",
	source = "Defect B defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2000, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, hpPct = 0.85, loc = Vector(-4700, -4200, 256) },
			{ pid = 1, pos = 2, nw = 11500, loc = Vector(-2000, -5500, 128) },
			{ pid = 2, pos = 3, nw = 10000, loc = Vector(-1800, -5600, 128) },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(-2100, -5700, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.85, loc = Vector(-4800, -4260, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14000, loc = Vector(-4100, -3700, 256) },
			{ pid = 6, pos = 2, nw = 13500, loc = Vector(-4050, -3650, 256) },
			{ pid = 7, pos = 3, nw = 11500, loc = Vector(-4200, -3750, 256) },
			{ pid = 8, pos = 4, nw = 7500,  loc = Vector(-4000, -3600, 256) },
			{ pid = 9, pos = 5, nw = 7000,  loc = Vector(-3950, -3550, 256) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local DefDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	local DefThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	local des = DefDesire.GetDefendDesire(w.allies[1], LANE_MID)
	AssertGe(des, 0.94, string.format("2v5 staggered HG defenders must hold defend control (>=0.94, got %.2f)", des))
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_MID)
	local chargedEnemy = false
	for _, a in ipairs(w.allies[1]._actions) do
		if a.kind == "attack" and a.target and a.target:IsHero() then chargedEnemy = true end
	end
	AssertFalse(chargedEnemy, "2v5 staggered defenders must NOT charge into 5 siegers")
end)

-- 3. Resolved C-05: Tower Hero-Equivalent Formula (1.15 - n * 0.15) & No Phantom Fog Inflation!
Test({
	id = "C05-FORMULA",
	name = "C-05 Resolved: Tower hero-equivalent formula is 1.15 - n*0.15 (n=1->1.00, n=2->0.85, n=5->0.40) and 2 visible enemies do NOT trigger phantom-fog give_up",
	source = "C-05 Resolution / tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, loc = Vector(4200, -5900, 128) },
			{ pid = 1, pos = 2, nw = 8000, loc = Vector(-1500, -1400, 128) },
			{ pid = 2, pos = 3, nw = 7000, loc = Vector(-6000, 1500, 128) },
			{ pid = 3, pos = 4, nw = 5000, loc = Vector(-5900, 1400, 128) },
			{ pid = 4, pos = 5, nw = 5000, loc = Vector(4400, -5950, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9800, loc = Vector(5000, -5800, 128) },
			{ pid = 6, pos = 2, nw = 9200, loc = Vector(5100, -5700, 128) },
			{ pid = 7, pos = 3, nw = 8000, canBeSeen = false, lastSeenAgo = 15, loc = Vector(3000, -3000, 128) },
			{ pid = 8, pos = 4, nw = 5500, canBeSeen = false, lastSeenAgo = 15, loc = Vector(3100, -3100, 128) },
			{ pid = 9, pos = 5, nw = 5000, loc = Vector(-4500, 5800, 128) },
		},
	})
	AssertTrue(math.abs(w.Strategy.GetTowerHeroEquivalent(1) - 1.00) < 0.01, "n=1 tower eq must be 1.00")
	AssertTrue(math.abs(w.Strategy.GetTowerHeroEquivalent(2) - 0.85) < 0.01, "n=2 tower eq must be 0.85")
	AssertTrue(math.abs(w.Strategy.GetTowerHeroEquivalent(5) - 0.40) < 0.01, "n=5 tower eq must be 0.40")

	local tw = GetTower(TEAM_RADIANT, TOWER_BOT_1)
	local ev = w.Strategy.EvaluateTowerDefense(w.allies[1], LANE_BOT, tw, 1)
	AssertEq(ev.decision, "defend_proportional",
		"2 visible enemies at Bot T1 with 2 allies present + 3 TPs ready must defend proportionally (no phantom fog give_up!)")
end)

-- 4. Resolved C-02 HG Threat-Lane Core Exemption: Behind enemy 5-man T3 push keeps >=1 TP-ready core pushing threat lane!
Test({
	id = "C02-HG-THREAT",
	name = "C-02 Resolved: Behind team vs 5-man Mid T3 siege keeps distant TP-ready Pos 1 pushing Bot threat lane (not 5-man passive HG)",
	source = "C-02 Resolution / tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1900,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, tpCd = 0, loc = Vector(3200, -5800, 128) },
			{ pid = 1, pos = 2, nw = 11000, loc = Vector(-4700, -4200, 256) },
			{ pid = 2, pos = 3, nw = 9000,  loc = Vector(-4680, -4180, 256) },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-4750, -4250, 256) },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(-4800, -4280, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14500, loc = Vector(-4200, -3800, 256) },
			{ pid = 6, pos = 2, nw = 13500, loc = Vector(-4150, -3750, 256) },
			{ pid = 7, pos = 3, nw = 11500, loc = Vector(-4250, -3850, 256) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(-4100, -3700, 256) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(-4050, -3650, 256) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local tw = GetTower(TEAM_RADIANT, TOWER_MID_3)
	local evPos1 = w.Strategy.EvaluateTowerDefense(w.allies[1], LANE_MID, tw, 3)
	local evPos2 = w.Strategy.EvaluateTowerDefense(w.allies[2], LANE_MID, tw, 3)
	AssertTrue(evPos2.assigned, "Home defenders must hold HG & wave-clear")
	AssertFalse(evPos1.assigned, "Distant TP-ready Pos 1 must remain free to push a threat lane (not 5-man passive HG!)")
end)

-- 5. C-05 Wave-Clear Priority under outnumbered outer tower defense
Test({
	id = "C05-WAVECLEAR",
	name = "C-05 Resolved: Outnumbered defender under outer tower attacks lane creeps instead of suiciding on enemy heroes",
	source = "C-05 Resolution / defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, loc = Vector(3000, -5800, 128) },
			{ pid = 1, pos = 2, nw = 10500, atkRange = 520, loc = Vector(-3700, -2900, 128) },
			{ pid = 2, pos = 3, nw = 8500,  loc = Vector(-5500, 1000, 128) },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-5600, 900, 128) },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(-3780, -2950, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(-3000, -2400, 128) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(-2950, -2350, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(-3050, -2450, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(-2900, -2300, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(4000, 4000, 128) },
		},
		laneCreeps = {
			{ team = TEAM_DIRE, loc = Vector(-3350, -2650, 128) },
			{ team = TEAM_DIRE, loc = Vector(-3300, -2620, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true } },
	})
	local DefThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	w.allies[2]._actions = {}
	DefThink.DefendThink(w.allies[2], LANE_MID)
	local hitCreep = false
	for _, a in ipairs(w.allies[2]._actions) do
		if a.kind == "attack" and a.target and a.target:IsCreep() then hitCreep = true end
	end
	AssertTrue(hitCreep, "Outnumbered ranged defender under Mid T2 must prioritize wave-clearing creeps")
end)

Test({
	id = "DEF-03",
	name = "R14 Phantom VeryLow Defend Fix: 0 enemies & 0 enemy creeps at tower returns 0.0",
	source = "R14 defend/desire.ts",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 4 })
	local DefDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	AssertEq(DefDesire.GetDefendDesire(w.allies[4], LANE_TOP), 0.0, "Empty lane must return 0.0 defend desire")
end)

Test({
	id = "DEF-04",
	name = "Low-HP (<28%) HG Panic Yield: Bot at 15% HP yields T3 panic desire (<=0.55) to heal at fountain",
	source = "defend/desire.ts & tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1900, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 13000, loc = Vector(-4700, -4200, 256) },
			{ pid = 1, pos = 2, nw = 12500, hpPct = 0.15, loc = Vector(-5800, -5500, 256) },
			{ pid = 2, pos = 3, nw = 10500, loc = Vector(-4680, -4180, 256) },
			{ pid = 3, pos = 4, nw = 7000,  loc = Vector(-4750, -4250, 256) },
			{ pid = 4, pos = 5, nw = 6500,  loc = Vector(-4800, -4300, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(-4200, -3800, 256) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(-4150, -3750, 256) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(-4250, -3850, 256) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(-4100, -3700, 256) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(-4050, -3650, 256) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local DefDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	AssertLe(DefDesire.GetDefendDesire(w.allies[2], LANE_MID), 0.56, "15% HP Pos 2 must yield T3 panic desire <=0.55")
end)
