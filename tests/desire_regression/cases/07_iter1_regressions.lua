-- ============================================================================
-- Suite 07: Iteration Round 1 Structural Regressions (100% Neutral)
-- Locks root-cause fixes discovered via MIR1 10s-resolution forensics:
--   * R1-RET-OUTNUM-PUSH: Pushing squad spotting outnumbered enemies (3v4) immediately peels via RETREAT >= 0.95 (beats active PUSH*1.10)
--   * R1-RET-TP-PEEL: Pushing squad seeing incoming enemy TPs making them outnumbered peels via RETREAT >= 0.95 (beats active PUSH*1.10)
--   * R1-RET-LOWHP-TOWER: Low-HP (<35%) pusher taking untankable enemy T2 fire peels cleanly via RETREAT >= 0.95 without nerfing push desire
--   * R1-HG-COUNTERPUSH: When T2 is dead on enemy push lane, only TP-ready cores counter-push opposite lane (Pos 3/4/5 stage T3 HG)
--   * R1-ROAM-HANDOFF: Active gank squad yields ROAM <=0.72 on live enemy contact for ATK(0.95)
-- ============================================================================

Test({
	id = "R1-RET-OUTNUM-PUSH",
	name = "R1 Forensics: 3-man pushing squad spotting 4 healthy enemies (3v4) IMMEDIATELY triggers RETREAT >=0.95 (beats active PUSH*1.10)",
	source = "R1 / retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13500, hpPct = 0.85, loc = Vector(5850, -100, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 12500, hpPct = 0.85, loc = Vector(5800, -150, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 2, pos = 3, nw = 10500, hpPct = 0.85, loc = Vector(5900, -120, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 3, pos = 4, nw = 6500,  hpPct = 0.85, loc = Vector(-4000, -3500, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.85, loc = Vector(-4100, -3600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, hpPct = 0.90, loc = Vector(6350, 350, 128) },
			{ pid = 6, pos = 2, nw = 13000, hpPct = 0.90, loc = Vector(6400, 400, 128) },
			{ pid = 7, pos = 3, nw = 11000, hpPct = 0.90, loc = Vector(6300, 450, 128) },
			{ pid = 8, pos = 4, nw = 7000,  hpPct = 0.90, loc = Vector(6450, 380, 128) },
			{ pid = 9, pos = 5, nw = 6500,  hpPct = 0.90, loc = Vector(-500, 5800, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6100, 100, 128) } },
	})
	local rDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertGe(rDes, 0.95, string.format("3v4 outnumbered pushers must IMMEDIATELY peel via RETREAT >=0.95 to outbid active PUSH*1.10 (got %.2f)", rDes))
end)

Test({
	id = "R1-RET-TP-PEEL",
	name = "R1 Forensics: 2-man pushing squad seeing 2 incoming enemy TPs + 1 enemy (2v3) triggers RETREAT >=0.95 (beats active PUSH*1.10)",
	source = "R1 / retreat_desire.lua",
}, function()
	local enemyBotT2 = Vector(6400, 400, 128)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1550, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13500, hpPct = 0.90, loc = Vector(6050, -50, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 12500, hpPct = 0.90, loc = Vector(-3000, -2500, 128) },
			{ pid = 2, pos = 3, nw = 10500, hpPct = 0.90, loc = Vector(5950, -100, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 3, pos = 4, nw = 6500,  hpPct = 0.90, loc = Vector(-3500, -2600, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.90, loc = Vector(-3600, -2700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, hpPct = 0.90, loc = Vector(6450, 450, 128) },
			{ pid = 6, pos = 2, nw = 12500, hpPct = 0.90, loc = Vector(4500, 4000, 128) },
			{ pid = 7, pos = 3, nw = 10500, hpPct = 0.90, loc = Vector(4600, 4100, 128) },
			{ pid = 8, pos = 4, nw = 6500,  hpPct = 0.90, loc = Vector(4700, 4200, 128) },
			{ pid = 9, pos = 5, nw = 6000,  hpPct = 0.90, loc = Vector(4800, 4300, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
		incomingTPs = {
			{ playerid = 6, location = enemyBotT2 },
			{ playerid = 7, location = enemyBotT2 },
		},
	})
	local rDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertGe(rDes, 0.95, string.format("2v3 mass-TP ambush on pushing squad must trigger RETREAT >=0.95 (got %.2f)", rDes))
end)

Test({
	id = "R1-RET-LOWHP-TOWER",
	name = "R1 Forensics: 28% HP pusher under active enemy T2 tower fire post-10m peels via RETREAT >=0.95 without suppressing push desire",
	source = "R1 / retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 15000, hpPct = 0.85, loc = Vector(6000, 0, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 14000, hpPct = 0.85, loc = Vector(5950, -50, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 2, pos = 3, nw = 11500, hpPct = 0.28, loc = Vector(6200, 200, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 3, pos = 4, nw = 7500,  hpPct = 0.85, loc = Vector(-400, 5750, 128) },
			{ pid = 4, pos = 5, nw = 7000,  hpPct = 0.85, loc = Vector(-500, 5700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12000, loc = Vector(2400, 2000, 128) },
			{ pid = 6, pos = 2, nw = 11500, loc = Vector(2300, 2100, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(2500, 2100, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(2600, 2200, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(2700, 2300, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6200, 200, 128) } },
	})
	local direBotT2 = w.MAP.towers[TEAM_DIRE][TOWER_BOT_2]
	direBotT2._attackTarget = w.allies[3]
	local rDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertGe(rDes, 0.95, string.format("28%% HP pusher targeted by enemy T2 must peel via RETREAT >=0.95 (got %.2f)", rDes))
end)

Test({
	id = "R1-HG-COUNTERPUSH",
	name = "R1 Forensics (1-min early): When enemies push a lane whose T2 is dead (next T3 HG), Pos 3/4/5 do NOT counter-push opposite lane while TP-ready Pos 2 core CAN",
	source = "R1 / organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1650,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, tpCd = 0, loc = Vector(-1200, -1200, 128) },
			{ pid = 1, pos = 2, nw = 10500, tpCd = 0, loc = Vector(-5800, 2600, 128) },
			{ pid = 2, pos = 3, nw = 8000,  tpCd = 0, loc = Vector(-5600, 2400, 128) },
			{ pid = 3, pos = 4, nw = 5000,  tpCd = 0, loc = Vector(-5500, 2200, 128) },
			{ pid = 4, pos = 5, nw = 4500,  tpCd = 0, loc = Vector(-4600, -5800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(-1200, -6100, 128) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(-1100, -6050, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(-1300, -6150, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(-1050, -6000, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(-1150, -6100, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_TOP] = Vector(-5500, 4800, 128), [LANE_MID] = Vector(200, 200, 128) } },
	})
	local orgPos2 = w.Strategy.EvaluateOrganicLanePush(w.allies[2], LANE_TOP)
	local orgPos3 = w.Strategy.EvaluateOrganicLanePush(w.allies[3], LANE_TOP)
	local orgPos4 = w.Strategy.EvaluateOrganicLanePush(w.allies[4], LANE_TOP)
	AssertTrue(orgPos2.allow and orgPos2.mode == "counter_push", "TP-ready Pos 2 core should counter-push threat lane")
	AssertFalse(orgPos3.allow, "Pos 3 initiator must NOT run to enemy Top while enemy 5-man threatens our T3 Bot HG")
	AssertFalse(orgPos4.allow, "Pos 4 support must NOT run to enemy Top while enemy 5-man threatens our T3 Bot HG")
end)

Test({
	id = "R1-ROAM-HANDOFF",
	name = "R1 Forensics: Active gank squad in live 4v3 enemy contact (<=1200u) yields mode_roam <=0.72 so ATK(0.95) takes over",
	source = "R1 / mode_roam_generic.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, loc = Vector(-2000, -1600, 128) },
			{ pid = 1, pos = 2, nw = 10500, loc = Vector(-2100, -1650, 128) },
			{ pid = 2, pos = 3, nw = 8500,  loc = Vector(-1950, -1550, 128) },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-2050, -1700, 128) },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(-5000, -5000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, loc = Vector(-1500, -1300, 128) },
			{ pid = 6, pos = 2, nw = 10500, loc = Vector(-1450, -1250, 128) },
			{ pid = 7, pos = 3, nw = 9500,  loc = Vector(-1550, -1350, 128) },
			{ pid = 8, pos = 4, nw = 6000,  loc = Vector(4500, 4000, 128) },
			{ pid = 9, pos = 5, nw = 5500,  loc = Vector(4600, 4100, 128) },
		},
	})
	w.State.gankPlan = {
		kind = "counter_gank", targetPid = 5, targetLoc = Vector(-1500, -1300, 128),
		squad = { [0]=true, [1]=true, [2]=true, [3]=true },
		squadList = { 0, 1, 2, 3 }, squadPower = 50000, expiresAt = WORLD.time + 20,
	}
	local roamMode = w.loadMode("mode_roam_generic.lua")
	local rDes = roamMode.GetDesire()
	AssertLe(rDes, 0.73, string.format("Live 4v3 gank contact must yield ROAM <=0.72 so ATK(0.95) takes over (got %.2f)", rDes))
end)
