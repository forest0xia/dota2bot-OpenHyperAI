-- ============================================================================
-- Suite 14: Iteration Round 8 Structural Regressions (100% Neutral)
-- Locks root-cause threat-lane & interior High-Ground defense TP fixes:
--   * R8-EARLY-T2-THREAT-AND-ENEMY-HG:
--       (A) 4 enemies marching down our half of Mid (3200u from Mid T2) trigger grouped-push counter-push immediately
--       (B) Distant Pos 1 core (even with TP on CD & enemy Bot T1+T2 already down) stays exempted from HG recall
--           and pushes Bot ALL THE WAY onto enemy Bot T3 High Ground (PUSH >= 0.84, not blocked by tier cap or solo gate)
--   * R8-HG-DEFEND-TP-INTERIOR:
--       (A) Assigned defender >5000u away with TP ready TPs directly INSIDE High Ground behind threatened Mid T3
--           (and behind Ancient/T4 interior when enemies already swarm T3 rear)
--       (B) Freshly respawned hero at Fountain during enemy Mid T2/T3 grouped siege does NOT burn TP to a side lane
-- ============================================================================

Test({
	id = "R8-EARLY-T2-THREAT-AND-ENEMY-HG",
	name = "R8 Architecture: Early Mid-march detection + distant no-TP core keeps threat lane pushing all the way to enemy Bot T3 High Ground",
	source = "R8 / organic_macro.lua & push/desire.ts",
}, function()
	-- Part A: 4 enemies marching down our half of Mid at (-1100, -1000) (~3000u from Mid T2) immediately activate grouped push threat!
	local wEarly = BuildWorld({
		myTeam = TEAM_RADIANT, time = 920, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 3800, tpCd = 0, loc = Vector(5600, -5200, 128) },
			{ pid = 1, pos = 2, nw = 4100, tpCd = 0, loc = Vector(-5200, 4200, 128) },
			{ pid = 2, pos = 3, nw = 3600, tpCd = 0, loc = Vector(-5000, 3900, 128) },
			{ pid = 3, pos = 4, nw = 2400, tpCd = 0, loc = Vector(-3400, -2900, 128) },
			{ pid = 4, pos = 5, nw = 2300, tpCd = 0, loc = Vector(5400, -5000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 4800, loc = Vector(-1050, -950, 128) },
			{ pid = 6, pos = 2, nw = 5400, loc = Vector(-1120, -1020, 128) },
			{ pid = 7, pos = 3, nw = 4600, loc = Vector(-1180, -1080, 128) },
			{ pid = 8, pos = 4, nw = 3200, loc = Vector(-1080, -980, 128) },
			{ pid = 9, pos = 5, nw = 3000, loc = Vector(4200, 3800, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6200, -2200, 128), [LANE_TOP] = Vector(-5500, 4800, 128) } },
	})
	local earlyThreat = wEarly.Strategy.GetEnemyGroupedPushThreat()
	AssertTrue(earlyThreat.active and earlyThreat.lane == LANE_MID,
		string.format("4 enemies marching down our half of Mid toward T2 must trigger grouped push threat early (active=%s lane=%s)",
			tostring(earlyThreat.active), tostring(earlyThreat.lane)))

	-- Part B: Behind with 5 enemies sieging our Mid T3; enemy Bot T1+T2 already dead (laneTier == 3).
	-- Our Pos 1 is already 10,000u away at enemy Bot T3 with TP on CD -> MUST stay exempted from Mid T3 defense
	-- AND push enemy Bot T3 High Ground (PUSH >= 0.84) instead of walking back 30s into 5 enemies!
	local wHgThreat = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1080, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 5200, tpCd = 45, loc = Vector(6200, 1800, 128) },
			{ pid = 1, pos = 2, nw = 5500, tpCd = 0,  loc = Vector(-5100, -4550, 128) },
			{ pid = 2, pos = 3, nw = 4800, tpCd = 0,  loc = Vector(-4950, -4450, 128) },
			{ pid = 3, pos = 4, nw = 3400, tpCd = 0,  loc = Vector(-5200, -4600, 128) },
			{ pid = 4, pos = 5, nw = 3200, tpCd = 0,  loc = Vector(-5150, -4700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6600, loc = Vector(-3900, -3550, 128) },
			{ pid = 6, pos = 2, nw = 7200, loc = Vector(-3950, -3600, 128) },
			{ pid = 7, pos = 3, nw = 6100, loc = Vector(-4050, -3700, 128) },
			{ pid = 8, pos = 4, nw = 4500, loc = Vector(-3850, -3500, 128) },
			{ pid = 9, pos = 5, nw = 4200, loc = Vector(-4000, -3650, 128) },
		},
		deadTowers = {
			[TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true },
			[TEAM_DIRE] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true },
		},
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6300, 2600, 128), [LANE_TOP] = Vector(-5800, 2400, 128) } },
	})
	local midT3 = GetTower(TEAM_RADIANT, TOWER_MID_3)
	local defEval = wHgThreat.Strategy.EvaluateTowerDefense(wHgThreat.allies[1], LANE_MID, midT3, 3)
	AssertFalse(defEval.assigned,
		"Distant no-TP Pos 1 core already at enemy Bot must stay exempted from Mid T3 defense to preserve our threat lane")
	local pushBotDes = wHgThreat.loadMode("mode_push_tower_bot_generic.lua").GetDesire()
	AssertGe(pushBotDes, 0.84,
		string.format("Exempted Bot threat-lane core must push ALL THE WAY onto enemy Bot T3 High Ground (got PUSH=%.2f)", pushBotDes))
end)

Test({
	id = "R8-HG-DEFEND-TP-INTERIOR",
	name = "R8 Architecture: Distant assigned HG defender TPs directly inside High Ground, and respawned hero never burns TP out during enemy Mid T2/T3 siege",
	source = "R8 / tp_scroll.lua",
}, function()
	-- Part A: Assigned Pos 2 defender at Top lane (>5000u from Mid T3) with TP ready -> TPs directly INSIDE High Ground behind Mid T3!
	local wDef = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1040, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 4800, tpCd = 45, loc = Vector(6200, -1800, 128) },
			{ pid = 1, pos = 2, nw = 5400, tpCd = 0,  loc = Vector(-5800, 2200, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID, activeDesire = 0.96 },
			{ pid = 2, pos = 3, nw = 4600, tpCd = 0,  loc = Vector(-4950, -4450, 128) },
			{ pid = 3, pos = 4, nw = 3400, tpCd = 0,  loc = Vector(-5200, -4600, 128) },
			{ pid = 4, pos = 5, nw = 3200, tpCd = 0,  loc = Vector(-5150, -4700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6400, loc = Vector(-3950, -3550, 128) },
			{ pid = 6, pos = 2, nw = 7000, loc = Vector(-4000, -3600, 128) },
			{ pid = 7, pos = 3, nw = 5900, loc = Vector(-4100, -3700, 128) },
			{ pid = 8, pos = 4, nw = 4400, loc = Vector(-3900, -3500, 128) },
			{ pid = 9, pos = 5, nw = 4100, loc = Vector(-4050, -3650, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local midT3 = GetTower(TEAM_RADIANT, TOWER_MID_3)
	wDef.Strategy.EvaluateTowerDefense(wDef.allies[2], LANE_MID, midT3, 3)
	local tpDes, tpLoc = wDef.evalDefendTp(wDef.allies[2])
	AssertGe(tpDes, 0.85, string.format("Distant assigned HG defender with TP ready must TP home immediately (got desire=%.2f)", tpDes or 0))
	AssertTrue(tpLoc ~= nil, "HG defend TP must return a target location inside High Ground")
	local midT3Loc = midT3:GetLocation()
	local ftnLoc = Vector(-7172, -6652, 128)
	local dTpFtn = math.sqrt((tpLoc.x - ftnLoc.x)^2 + (tpLoc.y - ftnLoc.y)^2)
	local dT3Ftn = math.sqrt((midT3Loc.x - ftnLoc.x)^2 + (midT3Loc.y - ftnLoc.y)^2)
	AssertLt(dTpFtn, dT3Ftn - 300,
		string.format("HG defend TP must land INSIDE High Ground behind Mid T3 (dTpFtn=%.0f vs dT3Ftn=%.0f)", dTpFtn, dT3Ftn))

	-- Part B: Freshly respawned hero inside Fountain in post-laning BOT_MODE_LANING during enemy Mid T3 5-man siege
	-- MUST NOT burn TP out to a side lane!
	local wFtn = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1090, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 4800, tpCd = 0, loc = Vector(-6600, -6100, 128), activeMode = BOT_MODE_LANING, activeDesire = 0.50 },
			{ pid = 1, pos = 2, nw = 5400, tpCd = 0, loc = Vector(-5100, -4550, 128) },
			{ pid = 2, pos = 3, nw = 4600, tpCd = 0, loc = Vector(-4950, -4450, 128) },
			{ pid = 3, pos = 4, nw = 3400, tpCd = 0, loc = Vector(-5200, -4600, 128) },
			{ pid = 4, pos = 5, nw = 3200, tpCd = 0, loc = Vector(-5150, -4700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6400, loc = Vector(-3950, -3550, 128) },
			{ pid = 6, pos = 2, nw = 7000, loc = Vector(-4000, -3600, 128) },
			{ pid = 7, pos = 3, nw = 5900, loc = Vector(-4100, -3700, 128) },
			{ pid = 8, pos = 4, nw = 4400, loc = Vector(-3900, -3500, 128) },
			{ pid = 9, pos = 5, nw = 4100, loc = Vector(-4050, -3650, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local laneTpDes = wFtn.evalDefendTp(wFtn.allies[1])
	AssertLe(laneTpDes or 0, 0.01,
		string.format("Respawned hero at Fountain must NOT burn TP out to a side lane during enemy Mid T3 siege (got desire=%.2f)", laneTpDes or 0))
end)
