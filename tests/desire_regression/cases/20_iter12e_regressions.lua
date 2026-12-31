-- ============================================================================
-- Suite 20: Round 12E Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Outer T2 tower defend desire NEVER exceeds 0.90 (cannot override RETREAT 0.95 / ATTACK 0.95)
--   2) Ranged Combat Anti-Clump Spread fans stacked ranged allies laterally in multi-hero teamfights
--   3) Enemy grouped push cancels/blocks behind invade_jungle (no 5-man opposite-river march!)
--   4) Behind (-2k) team with >=4 enemies alive does NOT 4-man clump-push outer T1 via local_outnumber
--   5) HG melee creep-aggro pullback executes BEFORE ThinkLess throttle and queues move-back on HG
-- ============================================================================

Test({
	id = "R12E-OUTER-T2-DESIRE-CAP-090",
	name = "R12E Forensics: Outer T2 defense desire is strictly capped <=0.90 so RETREAT(0.95) and ATTACK(0.95) are never locked out",
	source = "R12E / defend/desire.ts & tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 14, loc = Vector(-600, -6100, 128) },
			{ pid = 1, pos = 2, nw = 7500, level = 13, loc = Vector(-2200, -6050, 128) },
			{ pid = 2, pos = 3, nw = 6800, level = 12, loc = Vector(-250, -6150, 128) },
			{ pid = 3, pos = 4, nw = 4800, level = 11, loc = Vector(-500, -5950, 128) },
			{ pid = 4, pos = 5, nw = 4400, level = 11, loc = Vector(-700, -6200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500, level = 14, loc = Vector(900, -6100, 128) },
			{ pid = 6, pos = 2, nw = 9200, level = 14, loc = Vector(850, -6050, 128) },
			{ pid = 7, pos = 3, nw = 8000, level = 13, loc = Vector(800, -6150, 128) },
			{ pid = 8, pos = 4, nw = 5500, level = 12, loc = Vector(950, -6200, 128) },
			{ pid = 9, pos = 5, nw = 6200, level = 12, loc = Vector(920, -6000, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(200, -6100, 128) } },
		defendLaneDesire = { [LANE_BOT] = 0.99 },
	})
	local botT2 = GetTower(TEAM_RADIANT, TOWER_BOT_2)
	local evP2 = w.Strategy.EvaluateTowerDefense(w.allies[2], LANE_BOT, botT2, 2)
	AssertFalse(evP2.assigned, "Pos 2 2100u away from outer Bot T2 must NOT be pulled into defend_behind_345")

	local DefendDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	local dP1 = DefendDesire.GetDefendDesire(w.allies[1], LANE_BOT)
	AssertLe(dP1, 0.90,
		string.format("Outer T2 defend desire must NEVER exceed 0.90 (got %.2f)", dP1))
	local dP3 = DefendDesire.GetDefendDesire(w.allies[3], LANE_BOT)
	AssertLe(dP3, 0.90,
		string.format("Assigned Pos 3 outer T2 defend desire must stay <=0.90 so RETREAT(0.95) works (got %.2f)", dP3))
end)

Test({
	id = "R12E-RANGED-COMBAT-ANTICLUMP",
	name = "R12E Forensics: Stacked ranged allies (<260u ball) in multi-hero teamfight take a lateral flank sidestep (staying on HG when near base)",
	source = "R12E / hazard_avoidance.lua & native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, atkRange = 450, loc = Vector(-4450, -6130, 384) },
			{ pid = 1, pos = 2, nw = 10500, atkRange = 520, loc = Vector(-4500, -6180, 384) },
			{ pid = 2, pos = 3, nw = 8500,  atkRange = 150, loc = Vector(-4380, -6120, 384) },
			{ pid = 3, pos = 4, nw = 6000,  atkRange = 600, loc = Vector(-4410, -6090, 384) },
			{ pid = 4, pos = 5, nw = 5500,  atkRange = 600, loc = Vector(-4480, -6100, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, loc = Vector(-3950, -6050, 384) },
			{ pid = 6, pos = 2, nw = 11500, loc = Vector(-3900, -6000, 384) },
			{ pid = 7, pos = 3, nw = 9000,  loc = Vector(-4000, -6100, 384) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(-3850, -5950, 384) },
			{ pid = 9, pos = 5, nw = 7500,  loc = Vector(-3800, -6050, 384) },
		},
	})
	WORLD.heightFn = function(loc)
		if loc.x <= -4200 and loc.y <= -4200 then return 3 end
		return 2
	end
	local spread = w.Strategy.GetCombatAntiClumpLocation(w.allies[1], w.enemies[3])
	AssertTrue(spread ~= nil, "Ranged hero stacked with 3+ allies within 260u in 5v5 must compute lateral spread point")
	AssertGe(w.J.GetDistance(spread, w.allies[1]:GetLocation()), 200,
		"Lateral combat spread must step >=200u out of the AoE clump")
	AssertGe(GetHeightLevel(spread), 3,
		"Lateral combat spread on own High Ground must NOT step down onto low ground")
	-- Second tick within 1.2s must return nil (no jitter-dancing!)
	local spreadThrottle = w.Strategy.GetCombatAntiClumpLocation(w.allies[1], w.enemies[3])
	AssertTrue(spreadThrottle == nil, "Combat spread must throttle 1.2s so ranged core resumes DPS immediately")
end)

Test({
	id = "R12E-NO-INVADE-DURING-ENEMY-GROUP-PUSH",
	name = "R12E Doctrine: Active invade_jungle immediately disbands when 3+ enemies group-march down our lane toward T3 High Ground",
	source = "R12E / gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2100, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, level = 17, loc = Vector(-3500, 1800, 128) },
			{ pid = 1, pos = 2, nw = 11500, level = 17, loc = Vector(-3600, 1900, 128) },
			{ pid = 2, pos = 3, nw = 9000,  level = 15, loc = Vector(-3700, 2000, 128) },
			{ pid = 3, pos = 4, nw = 6500,  level = 14, loc = Vector(-3650, 1950, 128) },
			{ pid = 4, pos = 5, nw = 6000,  level = 14, loc = Vector(-3550, 1850, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14000, level = 18, loc = Vector(900, -6250, 128) },
			{ pid = 6, pos = 2, nw = 14500, level = 18, loc = Vector(850, -6180, 128) },
			{ pid = 7, pos = 3, nw = 11500, level = 17, loc = Vector(600, -6320, 128) },
			{ pid = 8, pos = 4, nw = 9000,  level = 16, loc = Vector(750, -6280, 128) },
			{ pid = 9, pos = 5, nw = 10500, level = 17, loc = Vector(950, -6200, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	w.State.gankPlan = {
		kind = "invade_jungle", targetLoc = Vector(-3200, 4800, 128),
		squad = { [0]=true, [1]=true, [2]=true, [3]=true, [4]=true },
		squadList = { 0, 1, 2, 3, 4 }, squadPower = 50000, expiresAt = WORLD.time + 30,
	}
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertFalse(order ~= nil and order.active and order.kind == "invade_jungle",
		"invade_jungle must disband immediately when 5 enemies are group-marching down Bot toward our High Ground")
end)

Test({
	id = "R12E-NO-BEHIND-2K-T1-CLUMP",
	name = "R12E Forensics: Slightly behind (-2.0k, 5 enemies alive) team does NOT 4-man clump onto outer T1 via local_outnumber",
	source = "R12E / organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 960, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 4800, level = 9, loc = Vector(-5500, 5600, 128) },
			{ pid = 1, pos = 2, nw = 5100, level = 9, loc = Vector(-5450, 5550, 128) },
			{ pid = 2, pos = 3, nw = 3800, level = 8, loc = Vector(-5520, 5500, 128) },
			{ pid = 3, pos = 4, nw = 3200, level = 8, loc = Vector(-5480, 5480, 128) },
			{ pid = 4, pos = 5, nw = 2800, level = 7, loc = Vector(-3100, -2100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 9,  loc = Vector(-1500, 4500, 128) },
			{ pid = 6, pos = 2, nw = 6600, level = 11, loc = Vector(2400, 1900, 128) },
			{ pid = 7, pos = 3, nw = 4300, level = 8,  loc = Vector(-2800, 6200, 128) },
			{ pid = 8, pos = 4, nw = 2900, level = 8,  loc = Vector(-1600, 4500, 128) },
			{ pid = 9, pos = 5, nw = 2400, level = 8,  loc = Vector(1300, 1250, 128) },
		},
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_TOP] = Vector(-5450, 5600, 128) } },
	})
	local orgP1 = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_TOP)
	AssertFalse(orgP1.allow and orgP1.mode == "local_outnumber",
		"Behind (-2.0k, 5 enemies alive) Pos 1 must NOT clump 4-man onto enemy Top T1 via local_outnumber")
end)
