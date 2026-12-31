-- ============================================================================
-- Suite 09: Iteration Round 3 Structural Regressions (100% Neutral)
-- Locks root-cause fixes discovered via MIR1 R2b 52m 10s-resolution forensics:
--   * R3-HG-EARLY-MARCH: 5 enemies crossing river down T2-less Top lane (5600u from T3) trigger T3 HG threat 45s early
--   * R3-NO-MIDCLASH-ABANDON: Healthy hero next to 2 actively fighting allies in close 3v4 does NOT abandon with RETREAT >=0.95
--   * R3-GLYPH-FIGHT-STAY: Healthy 5-man squad actively fighting 2 enemies under Glyphed enemy tower does NOT panic-retreat >=0.95
-- ============================================================================

Test({
	id = "R3-HG-EARLY-MARCH",
	name = "R3 Forensics (1-min early): 5 enemies marching on our half of T2-less Top lane (5600u from T3) trigger GetEnemyGroupedPushThreat(tier=3)",
	source = "R3 / organic_macro.lua & tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2720,
		allies = {
			{ pid = 0, pos = 1, nw = 18500, tpCd = 0, loc = Vector(-6950, -6150, 128) },
			{ pid = 1, pos = 2, nw = 17500, tpCd = 0, loc = Vector(-6250, -550, 128) },
			{ pid = 2, pos = 3, nw = 17000, tpCd = 0, loc = Vector(-6600, -6300, 128) },
			{ pid = 3, pos = 4, nw = 10000, tpCd = 0, loc = Vector(-4800, -2900, 128) },
			{ pid = 4, pos = 5, nw = 9300,  tpCd = 0, loc = Vector(3000, -4700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 20000, loc = Vector(-6390, 2200, 128) },
			{ pid = 6, pos = 2, nw = 19000, loc = Vector(-6340, 2100, 128) },
			{ pid = 7, pos = 3, nw = 17500, loc = Vector(-6420, 1800, 128) },
			{ pid = 8, pos = 4, nw = 14700, loc = Vector(-6400, 1950, 128) },
			{ pid = 9, pos = 5, nw = 10000, loc = Vector(-6360, 2050, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true } },
	})
	local threat = w.Strategy.GetEnemyGroupedPushThreat()
	AssertTrue(threat.active and threat.lane == LANE_TOP and threat.tier == 3,
		string.format("5 enemies marching on our T2-less Top lane must activate tier=3 HG threat early (active=%s, lane=%s, tier=%s)",
			tostring(threat.active), tostring(threat.lane), tostring(threat.tier)))
end)

Test({
	id = "R3-NO-MIDCLASH-ABANDON",
	name = "R3 Forensics: 100% HP hero next to 2 committed attacking allies in close 3v4 does NOT abandon via RETREAT >=0.95",
	source = "R3 / retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1280, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 6500, hpPct = 0.90, loc = Vector(5400, -5780, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 1, pos = 2, nw = 6700, hpPct = 1.00, loc = Vector(5200, -5950, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 2, pos = 3, nw = 6900, hpPct = 0.95, loc = Vector(5300, -5850, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 3, pos = 4, nw = 4000, hpPct = 0.90, loc = Vector(-6000, -5500, 128) },
			{ pid = 4, pos = 5, nw = 4000, hpPct = 0.90, loc = Vector(3000, -6100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6100, hpPct = 0.90, loc = Vector(5900, -4900, 128) },
			{ pid = 6, pos = 2, nw = 6500, hpPct = 0.90, loc = Vector(-500, 2000, 128) },
			{ pid = 7, pos = 3, nw = 6700, hpPct = 0.78, loc = Vector(5850, -4850, 128) },
			{ pid = 8, pos = 4, nw = 5400, hpPct = 0.85, loc = Vector(5950, -4950, 128) },
			{ pid = 9, pos = 5, nw = 4500, hpPct = 0.90, loc = Vector(4500, -4550, 128) },
		},
	})
	local rDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertLt(rDes, 0.90, string.format("100%% HP hero beside 2 committed ATK allies in close 3v4 must NOT abandon via RETREAT >=0.95 (got %.2f)", rDes))
end)

Test({
	id = "R3-GLYPH-FIGHT-STAY",
	name = "R3 Forensics: Healthy 5-man squad fighting 2 defenders under Glyphed enemy T2 does NOT panic-retreat >=0.95",
	source = "R3 / retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2580, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 18500, hpPct = 0.85, loc = Vector(6050, 100, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 1, pos = 2, nw = 17500, hpPct = 0.85, loc = Vector(5950, 50, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 2, pos = 3, nw = 17000, hpPct = 0.85, loc = Vector(6100, 150, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 3, pos = 4, nw = 10000, hpPct = 0.85, loc = Vector(5900, -50, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 4, pos = 5, nw = 9500,  hpPct = 0.85, loc = Vector(5850, -100, 128), activeMode = BOT_MODE_ATTACK },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 17000, hpPct = 0.85, loc = Vector(6350, 350, 128) },
			{ pid = 6, pos = 2, nw = 16500, loc = Vector(-4500, 4200, 128) },
			{ pid = 7, pos = 3, nw = 16000, loc = Vector(-4600, 4300, 128) },
			{ pid = 8, pos = 4, nw = 13000, hpPct = 0.85, loc = Vector(6400, 400, 128) },
			{ pid = 9, pos = 5, nw = 9500,  loc = Vector(-4700, 4400, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
	})
	w.glyphTower(TEAM_DIRE, TOWER_BOT_2)
	local rDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertLt(rDes, 0.90, string.format("Healthy 5v2 hero fight under Glyphed enemy T2 must NOT panic-retreat >=0.95 (got %.2f)", rDes))
end)
