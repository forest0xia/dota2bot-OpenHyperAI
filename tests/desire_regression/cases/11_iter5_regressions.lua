-- ============================================================================
-- Suite 11: Iteration Round 5 Structural Regressions (100% Neutral)
-- Locks root-cause fixes & user architecture corrections:
--   * R5-PRELAND-TP-CANCEL: Any channeling TP runs a pre-landing safety check and cancels when landing into 1v5 trap (never cancels Fountain escape or safe grouped arrival)
--   * R5-LINE-AOE-WINDUP-SIDESTEP: Directional line AoE windup triggers immediate perpendicular sidestep to nearer safe flank (not fountain retreat) and resumes once clear
--   * R5-HG-FOCUS-SKIP-TANK-BM: High-ground team focus skips a reflecting raid-boss tank hitting T3 to focus a free-firing ranged core
--   * R5-ALLY-PEEL-4V2-ENGAGE: Full-HP farming ally 650u from a teammate under 4v2 attack engages (ATK >=0.88, beating FARM*1.10)
-- ============================================================================

Test({
	id = "R5-PRELAND-TP-CANCEL",
	name = "R5 Architecture: Pre-landing TP secondary check cancels 1v5 suicide landing before arrival, while keeping Fountain escape & 4v3 grouped TP intact",
	source = "R5 / tp_scroll.lua",
}, function()
	-- Case A: Isolated 1v5 arrival at Mid T2 with 0.9s remaining -> MUST cancel via Action_ClearActions(true)
	local wTrap = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2320, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 14500, hpPct = 1.0, loc = Vector(-6800, -6400, 128) },
			{ pid = 1, pos = 2, nw = 13000, hpPct = 1.0, loc = Vector(-1700, -4100, 128) },
			{ pid = 2, pos = 3, nw = 12400, hpPct = 1.0, loc = Vector(-5500, -5100, 128) },
			{ pid = 3, pos = 4, nw = 7400,  hpPct = 1.0, loc = Vector(-5800, -3500, 128) },
			{ pid = 4, pos = 5, nw = 7800,  hpPct = 1.0, loc = Vector(-600, -6100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12800, loc = Vector(-3400, -2800, 128) },
			{ pid = 6, pos = 2, nw = 14300, loc = Vector(-3550, -2900, 128) },
			{ pid = 7, pos = 3, nw = 15300, loc = Vector(-3600, -3000, 128) },
			{ pid = 8, pos = 4, nw = 8700,  loc = Vector(-3500, -2850, 128) },
			{ pid = 9, pos = 5, nw = 8400,  loc = Vector(-3450, -2750, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true } },
	})
	local midT2Loc = GetTower(TEAM_RADIANT, TOWER_MID_2):GetLocation()
	local cancelledTrap = wTrap.evalPreLandingTpCancel(wTrap.allies[1], midT2Loc, 0.9)
	AssertTrue(cancelledTrap, "Pre-landing TP check must cancel an isolated 1v5 landing onto Mid T2")
	local lastAct = wTrap.allies[1]._actions[#wTrap.allies[1]._actions]
	AssertTrue(lastAct ~= nil and lastAct.kind == "clear" and lastAct.stop == true,
		"Cancelling a dangerous TP must issue Action_ClearActions(true)")

	-- Case B: Safe grouped 4v3 arrival -> MUST NOT cancel
	local wSafe = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2320, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 14500, hpPct = 1.0, loc = Vector(-6800, -6400, 128) },
			{ pid = 1, pos = 2, nw = 13000, hpPct = 1.0, loc = Vector(-3800, -3000, 128) },
			{ pid = 2, pos = 3, nw = 12400, hpPct = 1.0, loc = Vector(-3700, -2950, 128) },
			{ pid = 3, pos = 4, nw = 7400,  hpPct = 1.0, loc = Vector(-3850, -3100, 128) },
			{ pid = 4, pos = 5, nw = 7800,  hpPct = 1.0, loc = Vector(-600, -6100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12800, loc = Vector(-3400, -2800, 128) },
			{ pid = 6, pos = 2, nw = 14300, loc = Vector(-3550, -2900, 128) },
			{ pid = 7, pos = 3, nw = 15300, loc = Vector(-3600, -3000, 128) },
			{ pid = 8, pos = 4, nw = 8700,  loc = Vector(5000, 5000, 128) },
			{ pid = 9, pos = 5, nw = 8400,  loc = Vector(5100, 5100, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true } },
	})
	local cancelledSafe = wSafe.evalPreLandingTpCancel(wSafe.allies[1], GetTower(TEAM_RADIANT, TOWER_MID_2):GetLocation(), 0.9)
	AssertFalse(cancelledSafe, "Pre-landing TP check must NOT cancel a safe 4v3 grouped arrival")

	-- Case C: Escape TP back to Fountain -> NEVER cancels
	local cancelledFtn = wTrap.evalPreLandingTpCancel(wTrap.allies[2], Vector(-7000, -6500, 128), 0.8)
	AssertFalse(cancelledFtn, "Pre-landing TP check must NEVER cancel a safe Fountain escape TP")
end)

Test({
	id = "R5-LINE-AOE-WINDUP-SIDESTEP",
	name = "R5 Architecture: Directional line AoE cast windup triggers immediate perpendicular sidestep to nearer safe side (not fountain retreat)",
	source = "R5 / hazard_avoidance.lua & native_attack.lua",
}, function()
	-- Case A: Open river (Mid T1 dead): enemy caster at (0, 0) winds up a line AoE facing +X (0 deg).
	-- Ally at (600, +110) is offset +110u to the +Y flank -> MUST sidestep perpendicularly to nearer +Y side (>400) without changing X!
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, hpPct = 0.95, loc = Vector(600, 110, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 1, pos = 2, nw = 11000, hpPct = 0.95, loc = Vector(600, -650, 128) },
			{ pid = 2, pos = 3, nw = 10000, hpPct = 0.95, loc = Vector(450, 700, 128) },
			{ pid = 3, pos = 4, nw = 6500,  hpPct = 0.95, loc = Vector(300, 800, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.95, loc = Vector(200, -800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10500, loc = Vector(-200, 500, 128) },
			{ pid = 6, pos = 2, nw = 10500, loc = Vector(-300, -500, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(-400, 200, 128) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(0, 0, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(-500, -200, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	w.startEnemyLineUltWindup(w.enemies[4], 0)
	local bot = w.allies[1]
	bot._actions = {}
	w.loadMode("mode_attack_generic.lua").Think()
	local act = bot._actions[#bot._actions]
	AssertTrue(act ~= nil and act.kind == "move" and act.loc ~= nil,
		"Bot inside a winding-up directional line AoE must immediately sidestep during cast windup")
	AssertLt(math.abs(act.loc.x - 600), 40,
		string.format("Sidestep must move perpendicularly to flame axis (X stays near 600, got %.0f)", act.loc.x))
	AssertGt(act.loc.y, 400,
		string.format("Bot offset +110u to +Y flank in open area must exit to nearer +Y side >400 (got %.0f)", act.loc.y))

	-- Ally at (600, -650) already outside line width -> returns nil (no unnecessary movement!)
	local clearSide = w.Strategy.GetLineHazardSidestepLocation(w.allies[2])
	AssertTrue(clearSide == nil, "Hero already outside the directional line AoE width must not be displaced")

	-- Case B: When alive enemy Mid T1 sits right on the +Y flank, sidestep automatically picks the safe -Y flank!
	local wTower = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, hpPct = 0.95, loc = Vector(600, 110, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 1, pos = 2, nw = 11000, hpPct = 0.95, loc = Vector(600, -650, 128) },
			{ pid = 2, pos = 3, nw = 10000, hpPct = 0.95, loc = Vector(450, 700, 128) },
			{ pid = 3, pos = 4, nw = 6500,  hpPct = 0.95, loc = Vector(300, 800, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.95, loc = Vector(200, -800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10500, loc = Vector(-200, 500, 128) },
			{ pid = 6, pos = 2, nw = 10500, loc = Vector(-300, -500, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(-400, 200, 128) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(0, 0, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(-500, -200, 128) },
		},
	})
	wTower.startEnemyLineUltWindup(wTower.enemies[4], 0)
	local safeSide = wTower.Strategy.GetLineHazardSidestepLocation(wTower.allies[1])
	AssertTrue(safeSide ~= nil and safeSide.y < -350,
		string.format("When alive enemy tower sits on +Y flank, sidestep must choose safe -Y flank <-350 (got %s)", safeSide and tostring(safeSide.y) or "nil"))
end)

Test({
	id = "R5-HG-FOCUS-SKIP-TANK-BM",
	name = "R5 Forensics: High-ground team focus prioritizes free-firing ranged core over a high-EHP reflecting frontline tank hitting T3",
	source = "R5 / tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2420, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 14700, hpPct = 1.0, loc = Vector(-5100, -4500, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 1, pos = 2, nw = 13100, hpPct = 1.0, loc = Vector(-5000, -4700, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 2, pos = 3, nw = 12600, hpPct = 1.0, loc = Vector(-4800, -4300, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 3, pos = 4, nw = 7400,  hpPct = 1.0, loc = Vector(-5200, -4100, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 4, pos = 5, nw = 8200,  hpPct = 1.0, loc = Vector(-5300, -4800, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14200, hpPct = 1.0, maxHp = 2100, armor = 12, atkRange = 625, atkDmg = 190, loc = Vector(-4350, -3950, 128) },
			{ pid = 6, pos = 2, nw = 15600, hpPct = 1.0, maxHp = 2000, armor = 10, atkRange = 670, atkDmg = 180, loc = Vector(-4450, -4050, 128) },
			{ pid = 7, pos = 3, nw = 16400, hpPct = 1.0, maxHp = 3400, armor = 26, atkRange = 150, atkDmg = 140, loc = Vector(-4650, -4250, 128) },
			{ pid = 8, pos = 4, nw = 9600,  hpPct = 0.85, maxHp = 2000, armor = 10, atkRange = 550, atkDmg = 90,  loc = Vector(-4500, -4100, 128) },
			{ pid = 9, pos = 5, nw = 9700,  hpPct = 1.0, maxHp = 1800, armor = 9,  atkRange = 550, atkDmg = 90,  loc = Vector(-4400, -3900, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local radMidT3 = GetTower(TEAM_RADIANT, TOWER_MID_3)
	w.enemies[3]._attackTarget = radMidT3
	w.setUnitReflect(w.enemies[3], true)
	w.setUnitMagicImmune(w.enemies[3], true)
	local focus = w.Strategy.GetHighGroundFocusTarget(w.allies[1], LANE_MID, radMidT3:GetLocation())
	AssertTrue(focus ~= nil, "High-ground focus selector must return a valid enemy hero")
	AssertTrue(focus:GetPlayerID() ~= 7,
		string.format("Team focus must NOT lock onto a reflecting magic-immune raid tank (picked pid=%d)", focus:GetPlayerID()))
	AssertTrue(focus:GetPlayerID() == 5 or focus:GetPlayerID() == 6,
		string.format("Team focus must prioritize the free-firing ranged cores pid=5/6 (picked pid=%d)", focus:GetPlayerID()))
end)

Test({
	id = "R5-ALLY-PEEL-4V2-ENGAGE",
	name = "R5 Forensics: Full-HP farming ally 650u from an attacked Pos 1 in 4v2 engages with ATK >=0.88 instead of abandoning in FARM",
	source = "R5 / native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2255, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 14600, hpPct = 0.56, maxHp = 2200, loc = Vector(2550, 30, 128),  activeMode = BOT_MODE_ATTACK },
			{ pid = 1, pos = 2, nw = 12800, hpPct = 1.00, maxHp = 2100, loc = Vector(-760, -6260, 128), activeMode = BOT_MODE_FARM },
			{ pid = 2, pos = 3, nw = 12000, hpPct = 1.00, maxHp = 2600, atkRange = 150, atkDmg = 135, loc = Vector(1960, 80, 128), activeMode = BOT_MODE_FARM },
			{ pid = 3, pos = 4, nw = 7300,  hpPct = 1.00, maxHp = 1500, loc = Vector(1800, 350, 128), activeMode = BOT_MODE_FARM },
			{ pid = 4, pos = 5, nw = 7800,  hpPct = 1.00, maxHp = 1500, loc = Vector(1830, 80, 128),  activeMode = BOT_MODE_FARM },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11800, hpPct = 0.90, maxHp = 2000, atkRange = 625, loc = Vector(2750, -120, 128) },
			{ pid = 6, pos = 2, nw = 13000, hpPct = 1.00, maxHp = 2000, loc = Vector(6100, 5100, 128) },
			{ pid = 7, pos = 3, nw = 14000, hpPct = 0.95, maxHp = 3200, armor = 22, loc = Vector(2680, -80, 128) },
			{ pid = 8, pos = 4, nw = 8000,  hpPct = 1.00, maxHp = 1800, loc = Vector(1350, 3860, 128) },
			{ pid = 9, pos = 5, nw = 8100,  hpPct = 1.00, maxHp = 1700, loc = Vector(1730, 3880, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	w.enemies[1]._attackTarget = w.allies[1]
	w.allies[1]._recentHeroDmg = 0.8
	local atkDes = w.loadMode("mode_attack_generic.lua").GetDesire()
	AssertGe(atkDes, 0.88, string.format("Full-HP ally 650u from attacked Pos 1 in 4v2 must engage with ATK >=0.88 to beat FARM*1.10 (got %.2f)", atkDes))
end)
