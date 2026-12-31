-- ============================================================================
-- Suite 23: Round 12H Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Opening 0:00..0:45 fogged river rune (RUNE_STATUS_UNKNOWN) stays committed
--      instead of dropping to 0.0 at horn and handing a free rune to enemies
--   2) Underleveled 18m Lv7-10 squad safely fails Tormentor simulation (no
--      peel-off loophole allowing a borderline 25s wipe down to 5% HP)
--   3) Outnumbered 2v4 trap rejects chasing a 10% HP bait target outside attack
--      reach inside an enemy 4-man cluster
--   4) Outnumbered 1v2 laning support off-tower stands back at safe XP margin
--      instead of hugging 600u in front of two ranged enemies
-- ============================================================================

Test({
	id = "R12H-OPENING-FOG-BOUNTY-COMMIT",
	name = "R12H Forensics: Fogged opening river rune (RUNE_STATUS_UNKNOWN) at t=5s keeps high RUNE desire instead of turning away",
	source = "R12H / rune_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 5.0, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 600, level = 1, lane = LANE_BOT, loc = Vector(3200, -4900, 128) },
			{ pid = 1, pos = 2, nw = 600, level = 1, lane = LANE_MID, loc = Vector(-2800, -1400, 128) },
			{ pid = 2, pos = 3, nw = 600, level = 1, lane = LANE_TOP, loc = Vector(-2100, -450, 128) },
			{ pid = 3, pos = 4, nw = 600, level = 1, lane = LANE_TOP, loc = Vector(-3400, -200, 128) },
			{ pid = 4, pos = 5, nw = 600, level = 1, lane = LANE_BOT, loc = Vector(3500, -5000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 600, level = 1, loc = Vector(4500, 4200, 128) },
		},
		runeStatus = {
			[RUNE_POWERUP_1] = RUNE_STATUS_UNKNOWN,
			[RUNE_POWERUP_2] = RUNE_STATUS_MISSING,
			[RUNE_BOUNTY_1]  = RUNE_STATUS_MISSING,
			[RUNE_BOUNTY_2]  = RUNE_STATUS_MISSING,
		},
	})
	local runeMode = w.loadMode("mode_rune_generic.lua")
	local dRune = runeMode.GetDesire()
	AssertGe(dRune, 0.72,
		string.format("Closest ally to fogged opening river rune at t=5s must keep >=0.72 RUNE desire (got %.2f)", dRune))
end)

Test({
	id = "R12H-TORMENTOR-WEAK-18M-REJECT",
	name = "R12H Forensics: Underleveled 18m Lv7-10 squad (squishy supports) fails Tormentor simulation cleanly instead of wiping to 5% HP",
	source = "R12H / tormentor_sim.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 18 * 60 + 20,
		allies = {
			{ pid = 0, pos = 1, nw = 4800, level = 9,  maxHp = 1150, atkDmg = 108, spa = 0.82 },
			{ pid = 1, pos = 2, nw = 5800, level = 10, maxHp = 1200, atkDmg = 118, spa = 0.88 },
			{ pid = 2, pos = 3, nw = 3200, level = 7,  maxHp = 1350, atkDmg = 78,  spa = 1.25 },
			{ pid = 3, pos = 4, nw = 3900, level = 9,  maxHp = 950,  atkDmg = 62,  spa = 1.32 },
			{ pid = 4, pos = 5, nw = 2800, level = 7,  maxHp = 880,  atkDmg = 55,  spa = 1.38 },
		},
	})
	local sim = w.Strategy.SimulateTormentorFight(w.allies, nil, true, 18 * 60 + 20, false, false, 1.0)
	AssertFalse(sim.canKill,
		string.format("Weak 18m Lv7-10 squad must NOT pass Tormentor simulation (got canKill=%s reason=%s sec=%.1f peeled=%d minHp=%.2f)",
			tostring(sim.canKill), tostring(sim.reason), sim.killSec or -1, sim.peeledCount or -1, sim.minEndHpPct or -1))
end)

Test({
	id = "R12H-NO-2V4-LOW-HP-BAIT-SUICIDE",
	name = "R12H Forensics: Outnumbered 2v4 squad refuses to chase a 10% HP bait target 480u inside an enemy 4-man cluster",
	source = "R12H / native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 25 * 60, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 13, hpPct = 0.90, loc = Vector(4200, -4200, 128) },
			{ pid = 1, pos = 2, nw = 8800, level = 14, hpPct = 1.00, loc = Vector(-1500, -4100, 128) },
			{ pid = 2, pos = 3, nw = 5800, level = 11, hpPct = 1.00, atkRange = 150, loc = Vector(-2650, 1480, 128) },
			{ pid = 3, pos = 4, nw = 6000, level = 12, hpPct = 0.90, atkRange = 600, loc = Vector(-2560, 1100, 128) },
			{ pid = 4, pos = 5, nw = 4400, level = 11, hpPct = 0.85, loc = Vector(1150, -3000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500, level = 14, hpPct = 0.45, loc = Vector(-2750, 2050, 128) },
			{ pid = 6, pos = 2, nw = 9800, level = 15, hpPct = 1.00, loc = Vector(-900, 4200, 128) },
			{ pid = 7, pos = 3, nw = 6800, level = 11, hpPct = 0.10, loc = Vector(-2500, 1950, 128) },
			{ pid = 8, pos = 4, nw = 6000, level = 10, hpPct = 0.96, loc = Vector(-2950, 2100, 128) },
			{ pid = 9, pos = 5, nw = 6700, level = 12, hpPct = 0.82, loc = Vector(-2850, 1780, 128) },
		},
	})
	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	local dAtk = NativeAttack.GetDesire(w.allies[3], NativeAttack.CreateState())
	AssertLe(dAtk, 0.05,
		string.format("Melee Pos 3 in 2v4 trap must NOT dive 480u into 4 enemies for a 10%% HP bait target (got %.2f)", dAtk))
end)

Test({
	id = "R12H-LANING-OUTNUMBERED-1V2-STAND-SAFE",
	name = "R12H Forensics: Outnumbered 1v2 offlane support off-tower stands back safely (>=800u from two ranged enemies)",
	source = "R12H / native_laning.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 8 * 60 + 25, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, nw = 2400, level = 5, hpPct = 0.85, lane = LANE_BOT, loc = Vector(5400, -5600, 128) },
			{ pid = 1, pos = 2, nw = 2800, level = 6, hpPct = 0.90, lane = LANE_MID, loc = Vector(-600, -500, 128) },
			{ pid = 2, pos = 3, nw = 1800, level = 5, hpPct = 0.25, lane = LANE_TOP, loc = Vector(-6600, -6200, 256) },
			{ pid = 3, pos = 4, nw = 1900, level = 5, hpPct = 0.62, atkRange = 600, lane = LANE_TOP, loc = Vector(-6150, 4450, 128) },
			{ pid = 4, pos = 5, nw = 1400, level = 5, hpPct = 0.90, lane = LANE_BOT, loc = Vector(5200, -5800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 2200, level = 5, hpPct = 0.95, atkRange = 625, loc = Vector(-6150, 4950, 128) },
			{ pid = 6, pos = 2, nw = 2800, level = 6, hpPct = 0.90, loc = Vector(400, 350, 128) },
			{ pid = 7, pos = 3, nw = 2200, level = 5, hpPct = 0.90, loc = Vector(5800, -5000, 128) },
			{ pid = 8, pos = 4, nw = 1600, level = 5, hpPct = 0.90, loc = Vector(5900, -4900, 128) },
			{ pid = 9, pos = 5, nw = 2000, level = 5, hpPct = 0.90, atkRange = 600, loc = Vector(-6050, 4880, 128) },
		},
		laneFrontAmount = {
			[TEAM_RADIANT] = { [LANE_TOP] = 0.62, [LANE_MID] = 0.50, [LANE_BOT] = 0.45 },
			[TEAM_DIRE]    = { [LANE_TOP] = 0.38, [LANE_MID] = 0.50, [LANE_BOT] = 0.55 },
		},
		laneFrontLoc = {
			[TEAM_RADIANT] = { [LANE_TOP] = Vector(-6150, 4750, 128) },
			[TEAM_DIRE]    = { [LANE_TOP] = Vector(-6150, 4800, 128) },
		},
	})
	local NativeLaning = require(GetScriptDirectory() .. '/FunLib/laning/native_laning')
	local st = NativeLaning.CreateState()
	NativeLaning.Think(w.allies[4], st)
	AssertTrue(st.lastAnchorLoc ~= nil, "Outnumbered laning support must compute a valid safe lane anchor")
	local dToEnemy = w.J.GetDistance(st.lastAnchorLoc, w.enemies[1]:GetLocation())
	AssertGe(dToEnemy, 820,
		string.format("Outnumbered 1v2 support off-tower must anchor >=820u away from two ranged enemies (got %.0fu)", dToEnemy))
end)
