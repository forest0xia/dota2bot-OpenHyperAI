-- ============================================================================
-- Suite 08: Iteration Round 2 Structural Regressions (100% Neutral)
-- Locks root-cause fixes discovered via MIR1 R1b 10s-resolution forensics & Banner/Glyph spec:
--   * R2-LANE-SAFE-STANDOFF: 32% HP laner stays in LANE and widens safe anchor >=1000u behind wave (inside 1500u XP range) instead of walking into 380u kill zone or abandoning lane to Fountain
--   * R2-PUSH-COMBAT-HANDOFF: Pushing hero damaged by close enemy in 3v2 scores ATK >= 0.93 (> PUSH*1.10)
--   * R2-GLYPH-PEEL: Pushing hero inside enemy tower range peels via RETREAT >= 0.95 when tower pops Glyph
--   * R2-RUNE-YIELD-THREAT: Post-laning support yields RUNE completely when enemies group-push our lane
-- ============================================================================

Test({
	id = "R2-LANE-SAFE-STANDOFF",
	name = "R2 Forensics: Exposed 32% HP laner widens native_laning safe standoff to ~1050-1350u XP range instead of walking into 380u kill zone or recalling",
	source = "R2 / native_laning.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 360, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, level = 4, nw = 2000, loc = Vector(5800, -5200, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, level = 5, nw = 2400, loc = Vector(-500, -500, 128) },
			{ pid = 2, pos = 3, lane = LANE_TOP, level = 4, nw = 1900, hpPct = 0.32, atkRange = 150, loc = Vector(-6150, 4500, 128), activeMode = BOT_MODE_LANING },
			{ pid = 3, pos = 4, lane = LANE_TOP, level = 4, nw = 1200, hpPct = 0.75, loc = Vector(-6180, 4300, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, level = 3, nw = 1100, loc = Vector(5900, -5300, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, level = 4, nw = 1800, hpPct = 0.80, atkRange = 625, loc = Vector(-6100, 4900, 128) },
			{ pid = 6, pos = 2, level = 5, nw = 2300, loc = Vector(400, 400, 128) },
			{ pid = 7, pos = 3, level = 4, nw = 1900, loc = Vector(6200, -4500, 128) },
			{ pid = 8, pos = 4, level = 3, nw = 1200, loc = Vector(6250, -4400, 128) },
			{ pid = 9, pos = 5, level = 4, nw = 1400, hpPct = 0.85, atkRange = 600, loc = Vector(-6050, 4850, 128) },
		},
		laneFrontAmount = { [TEAM_RADIANT] = { [LANE_TOP] = 0.55 }, [TEAM_DIRE] = { [LANE_TOP] = 0.55 } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_TOP] = Vector(-6150, 4700, 128) }, [TEAM_DIRE] = { [LANE_TOP] = Vector(-6150, 4700, 128) } },
		enemyLaneCreeps = {
			{ loc = Vector(-6140, 4720, 128), hpPct = 0.15, maxHp = 550 },
		},
	})
	local NativeLaning = require(GetScriptDirectory() .. '/FunLib/laning/native_laning')
	local st = NativeLaning.CreateState()
	w.allies[3]._actions = {}
	NativeLaning.Think(w.allies[3], st)
	AssertTrue(st.lastAnchorLoc ~= nil, "32% HP laner must compute a valid safe lane anchor")
	local distFromEnemy = w.J.GetDistance(st.lastAnchorLoc, w.enemies[1]:GetLocation())
	AssertGe(distFromEnemy, 1000, string.format("32%% HP laner must stand safely >=1000u from ranged enemies (got %.0fu)", distFromEnemy))
	local attackedUnsafeCreep = false
	for _, act in ipairs(w.allies[3]._actions) do
		if act.kind == "attack" then attackedUnsafeCreep = true end
	end
	AssertFalse(attackedUnsafeCreep, "32% HP melee laner must NOT walk into 625-range enemy kill zone for a non-tower creep")
end)

Test({
	id = "R2-PUSH-COMBAT-HANDOFF",
	name = "R2 Forensics: Pushing hero damaged by close enemy defender in 3v2 triggers ATK >=0.93 (beats active PUSH*1.10)",
	source = "R2 / native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1230, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 9000, hpPct = 0.65, atkRange = 330, loc = Vector(2100, 1700, 128), activeMode = BOT_MODE_PUSH_TOWER_MID },
			{ pid = 1, pos = 2, nw = 9500, hpPct = 0.85, loc = Vector(2000, 1600, 128), activeMode = BOT_MODE_PUSH_TOWER_MID },
			{ pid = 2, pos = 3, nw = 7500, hpPct = 0.75, loc = Vector(2150, 1750, 128), activeMode = BOT_MODE_PUSH_TOWER_MID },
			{ pid = 3, pos = 4, nw = 4500, hpPct = 0.85, loc = Vector(-4000, -3500, 128) },
			{ pid = 4, pos = 5, nw = 4500, hpPct = 0.85, loc = Vector(-4100, -3600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8500, loc = Vector(-4500, 5000, 128) },
			{ pid = 6, pos = 2, nw = 9000, loc = Vector(-4400, 5100, 128) },
			{ pid = 7, pos = 3, nw = 7500, alive = false, respawnRemaining = 30 },
			{ pid = 8, pos = 4, nw = 4500, hpPct = 0.80, loc = Vector(2450, 2000, 128) },
			{ pid = 9, pos = 5, nw = 5000, hpPct = 0.65, loc = Vector(2400, 1950, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	w.allies[1]._recentHeroDmg = 0.5
	w.enemies[5]._attackTarget = w.allies[1]
	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	local atkDes = NativeAttack.GetDesire(w.allies[1], NativeAttack.CreateState())
	AssertGe(atkDes, 0.93, string.format("3v2 pushing hero taking close hero damage must hand off to ATK >=0.93 (got %.2f)", atkDes))
end)

Test({
	id = "R2-GLYPH-PEEL",
	name = "R2 Banner/Glyph Spec: Pushing hero inside enemy T2 range immediately peels via RETREAT >=0.95 when tower pops Glyph",
	source = "R2 / retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 15500, hpPct = 0.78, loc = Vector(6050, 100, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 14500, hpPct = 0.85, loc = Vector(5950, 50, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 2, pos = 3, nw = 12000, hpPct = 0.80, loc = Vector(6100, 150, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 3, pos = 4, nw = 7500,  hpPct = 0.85, loc = Vector(5900, -50, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 4, pos = 5, nw = 7000,  hpPct = 0.85, loc = Vector(5850, -100, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, loc = Vector(4500, 4200, 128) },
			{ pid = 6, pos = 2, nw = 12500, loc = Vector(4600, 4300, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(4700, 4400, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(4800, 4500, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(4900, 4600, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
	})
	w.glyphTower(TEAM_DIRE, TOWER_BOT_2)
	local rDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertGe(rDes, 0.95, string.format("Pushing hero under Glyphed enemy T2 must peel via RETREAT >=0.95 (got %.2f)", rDes))
end)

Test({
	id = "R2-RUNE-YIELD-THREAT",
	name = "R2 Forensics: Post-laning support yields RUNE completely (0.0) when enemy 4+ man grouped push threatens our lane",
	source = "R2 / rune_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1080, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, nw = 7500, loc = Vector(-4500, -4000, 128) },
			{ pid = 1, pos = 2, nw = 8000, loc = Vector(-4400, -3900, 128) },
			{ pid = 2, pos = 3, nw = 6500, loc = Vector(-4300, -3800, 128) },
			{ pid = 3, pos = 4, nw = 4000, loc = Vector(-4200, -3700, 128) },
			{ pid = 4, pos = 5, nw = 3800, loc = Vector(200, -1800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9000, loc = Vector(-3600, -3100, 128) },
			{ pid = 6, pos = 2, nw = 9500, loc = Vector(-3550, -3050, 128) },
			{ pid = 7, pos = 3, nw = 8000, loc = Vector(-3650, -3150, 128) },
			{ pid = 8, pos = 4, nw = 5000, loc = Vector(-3500, -3000, 128) },
			{ pid = 9, pos = 5, nw = 5000, loc = Vector(-3700, -3200, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true } },
		runes = { [RUNE_POWERUP_2] = { status = RUNE_STATUS_AVAILABLE, type = RUNE_ARCANE } },
	})
	local runeMode = w.loadMode("mode_rune_generic.lua")
	local des = runeMode.GetDesire()
	AssertEq(des, 0, string.format("Support must yield RUNE == 0 during active enemy grouped push threat (got %.2f)", des))
end)
