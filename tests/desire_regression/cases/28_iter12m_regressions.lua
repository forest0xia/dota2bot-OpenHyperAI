-- Round 12M Live Forensics Regressions (100% Neutral — zero concrete hero/skill/item/buff names)
-- Root causes verified from MIR1_RadA_vs_DirB_20261230_203942.log (24-15 +1.4k lead at 28.4m!):
--   1. R12M-AREA-FIGHT-SKIP-FLEEING-AND-CONCEDED-T2: EvaluateAreaFight must NOT count fleeing high-desire
--      retreating teammates as committed fighters OR add +3200 tower combat bonus for a T2 already marked
--      undefendable (stops 2v4 suicide attack into a conceded outer-tower siege!).
--   2. R12M-HG-LOW-GROUND-APPROACH-REROUTE: Low-ground defender standing 2340u from Ancient (outside Bot T3
--      ramp, elevation < Ancient) returning to Mid T3 MUST reroute safely instead of walking straight through
--      5 enemies sieging Mid T3!
--   3. R12M-HG-THREAT-CORE-NO-BASE-WALKOUT: GetHGThreatLaneCorePid must NEVER exempt a core who is already
--      inside/adjacent to our own base (e.g. near Top T3, <=3800u from Ancient) while 5 enemies siege Bot T3,
--      while STILL exempting a distant core (>4600u from Ancient) actively pushing an opposite lane!

Test({
	id = "R12M-AREA-FIGHT-SKIP-FLEEING-AND-CONCEDED-T2",
	name = "R12M Forensics: EvaluateAreaFight excludes fleeing retreating ally and conceded undefendable T2 tower bonus",
	source = "R12M / strategy/tracker_combat.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1770, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8800, level = 13, hpPct = 0.95, loc = Vector(-240, -6020, 128) },
			{ pid = 1, pos = 2, nw = 10500, level = 16, hpPct = 0.90, loc = Vector(350, -6120, 128) },
			{ pid = 2, pos = 3, nw = 9800, level = 15, hpPct = 0.40, loc = Vector(-5200, -6200, 384) },
			{ pid = 3, pos = 4, nw = 6200, level = 14, hpPct = 0.95, loc = Vector(-3400, -2900, 128) },
			-- Support right nearby but actively fleeing in BOT_MODE_RETREAT (desire 0.97)!
			{ pid = 4, pos = 5, nw = 6000, level = 15, hpPct = 0.90, activeMode = BOT_MODE_RETREAT, activeModeDesire = 0.97, loc = Vector(-50, -5100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9000, level = 13, loc = Vector(1150, -6250, 128) },
			{ pid = 6, pos = 2, nw = 12500, level = 15, loc = Vector(1050, -6280, 128) },
			{ pid = 7, pos = 3, nw = 8000, level = 11, loc = Vector(530, -6230, 128) },
			{ pid = 8, pos = 4, nw = 7800, level = 15, loc = Vector(910, -6350, 128) },
			{ pid = 9, pos = 5, nw = 6200, level = 12, loc = Vector(6500, 6200, 384) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true } },
	})
	local botT2 = GetTower(TEAM_RADIANT, TOWER_BOT_2)
	local fightLoc = Vector(530, -6230, 128)
	local afNormal = w.Strategy.EvaluateAreaFight(fightLoc, 1500, w.allies[1])
	AssertEq(afNormal.allyCount, 2,
		string.format("Fleeing high-desire retreating support must NOT be counted as committed fighter (expected allyCount=2, got %d)", afNormal.allyCount))

	-- Now mark Bot T2 undefendable (already conceded by team macro) -> allyPower must drop by T2 bonus!
	w.State.undefendable[LANE_BOT] = { untilTime = WORLD.time + 14.0, tower = botT2 }
	local afConceded = w.Strategy.EvaluateAreaFight(fightLoc, 1500, w.allies[1])
	AssertLt(afConceded.allyPower, afNormal.allyPower - 2500,
		string.format("Conceded undefendable T2 must NOT inflate EvaluateAreaFight allyPower (normal=%d conceded=%d)", afNormal.allyPower, afConceded.allyPower))
end)

Test({
	id = "R12M-HG-LOW-GROUND-APPROACH-REROUTE",
	name = "R12M Forensics: Low-ground defender 2340u from Ancient reroutes safely around 5 enemies sieging Mid T3 instead of walking through them",
	source = "R12M / typescript/bots/FunLib/defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1908, activeBotIdx = 1,
		allies = {
			-- Standing on LOW GROUND (128) right outside Bot T3 ramp (2340u from Ancient!) while returning to Mid T3
			{ pid = 0, pos = 1, nw = 8800, level = 14, hpPct = 0.94, atkRange = 330, loc = Vector(-3547, -5774, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 1, pos = 2, nw = 10500, level = 16, hpPct = 1.00, loc = Vector(-4430, -6020, 384) },
			{ pid = 2, pos = 3, nw = 9800, level = 15, hpPct = 1.00, loc = Vector(-4590, -6120, 384) },
			{ pid = 3, pos = 4, nw = 6200, level = 14, hpPct = 1.00, loc = Vector(-6030, -5890, 384) },
			{ pid = 4, pos = 5, nw = 6000, level = 15, hpPct = 0.85, loc = Vector(-4540, -5990, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500, level = 15, loc = Vector(-3500, -3800, 128) },
			{ pid = 6, pos = 2, nw = 14000, level = 17, loc = Vector(-3620, -3820, 128) },
			{ pid = 7, pos = 3, nw = 9000, level = 14, loc = Vector(-3570, -3800, 128) },
			{ pid = 8, pos = 4, nw = 8800, level = 17, loc = Vector(-3740, -3790, 128) },
			{ pid = 9, pos = 5, nw = 7200, level = 14, loc = Vector(-3730, -3850, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true, [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	WORLD.heightFn = function(l)
		if l == nil then return 128 end
		return (l.x <= -4100 and l.y <= -3850) and 384 or 128
	end
	local DefThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_MID)
	local act = w.allies[1]._actions[#w.allies[1]._actions]
	AssertTrue(act ~= nil and act.loc ~= nil, "Low-ground defender must issue a safe reroute move order")
	local enemyCenter = Vector(-3630, -3810, 128)
	local dToEnemies = w.J.GetDistance(act.loc, enemyCenter)
	AssertGe(dToEnemies, 2000,
		string.format("Low-ground defender returning to Mid T3 must reroute via safe gate/fountain (>=2000u from Mid siegers, got %.0f)", dToEnemies))
end)

Test({
	id = "R12M-HG-THREAT-CORE-NO-BASE-WALKOUT",
	name = "R12M Forensics: Core already inside own base near Top T3 is NEVER exempted to walk out during Bot T3 siege; distant core pushing outside IS exempted",
	source = "R12M / strategy/organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2130, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 9000, level = 15, tpCd = 0, loc = Vector(-6430, -5440, 384) },
			-- Core standing inside/at our own Top T3 (-6543, -2532: 2900u from Ancient, 4415u from Bot T3!)
			{ pid = 1, pos = 2, nw = 12200, level = 17, tpCd = 45, loc = Vector(-6543, -2532, 384) },
			{ pid = 2, pos = 3, nw = 10500, level = 16, tpCd = 0, loc = Vector(-6160, -3330, 384) },
			{ pid = 3, pos = 4, nw = 7200, level = 15, tpCd = 0, loc = Vector(-6240, -2660, 384) },
			{ pid = 4, pos = 5, nw = 7500, level = 17, tpCd = 0, loc = Vector(-5980, -3280, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14500, level = 19, loc = Vector(-3580, -6055, 128) },
			{ pid = 6, pos = 2, nw = 18500, level = 21, loc = Vector(-3680, -6029, 128) },
			{ pid = 7, pos = 3, nw = 12000, level = 16, loc = Vector(-4000, -6084, 128) },
			{ pid = 8, pos = 4, nw = 11500, level = 20, loc = Vector(-3890, -6045, 128) },
			{ pid = 9, pos = 5, nw = 10500, level = 17, loc = Vector(-3720, -6111, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_2] = true, [TOWER_BOT_2] = true } },
	})
	local pidBase = w.Strategy.GetHGThreatLaneCorePid(LANE_BOT)
	AssertTrue(pidBase == nil,
		string.format("Core standing at our own Top T3 inside base must NOT be exempted from Bot T3 HG defense (got pid=%s)", tostring(pidBase)))

	-- Once that core is ACTUALLY far outside on the map pushing Top lane (-6200, +3800: >9000u from Ancient),
	-- GetHGThreatLaneCorePid DOES exempt them to preserve the real threat lane!
	w.allies[2]._loc = Vector(-6200, 3800, 128)
	w.State.lastTrackerUpdate = -100
	local pidFar = w.Strategy.GetHGThreatLaneCorePid(LANE_BOT)
	AssertEq(pidFar, 1,
		string.format("Distant core pushing Top enemy lane (>9000u from Ancient) must still be exempted as threat-lane core (got pid=%s)", tostring(pidFar)))
end)
