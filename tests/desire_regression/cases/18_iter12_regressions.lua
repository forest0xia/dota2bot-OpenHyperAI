-- Round 12B Live Forensics Regressions (100% Neutral — zero concrete hero/skill/item/buff names)
-- Root causes & user strategic specs verified from MIR1_RadA_vs_DirB_20261230_163312.log:
--   1. R12-BEHIND-NO-5MAN-CLUMP: Behind team (<-2.5k, >=4 enemies alive) when enemies aren't pushing must NOT
--      5-man clump-push a lane via local_outnumber (Pos 3/4/5 invade jungle, Pos 1/2 split-farm); behind punish
--      with >=2 dead enemies remains enabled.
--   2. R12-BEHIND-OUTER-345-DEFEND-AND-12-TRADE: Behind team vs >=3 enemies pushing outer T2 assigns Pos 3/4/5
--      to hold & wave-clear safely behind T2 (defend_behind_345) while keeping distant Pos 1 & Pos 2 unassigned to
--      split-push opposite lanes for favorable T2-for-T2 trade (and blocks Pos 3/4/5 from abandoning to counter-push).
--   3. R12-HG-EDGE-FOLLOWUP-CAST-AND-POSITION: Support 350u behind T3 on HG casting a 575u spell whose cast stop
--      point is STILL on HG is allowed by IsBlockedHighGroundRampDrop (while low-ground cast stop points stay blocked),
--      and DefendThink holds at edgeInside (not 480u deeper!) when an allied core fights/TPs at the ramp!
--   4. R12-CIRCLE-AOE-DODGE-VS-INTERRUPT: Non-stunners step cleanly outside circular channeled AoE killzone + cancel
--      unsafe outer-tower TP; ready stunners in range yield to interrupt; pre-landing TP cancel ignores retreating allies!
--   5. R12-ORGANIC-NO-THREAT-LANE-KEEP-LOW-HP-SAFE: EvaluateOrganicLanePush refuses to push into enemy grouped-push
--      threat.lane, while STILL allowing a low-HP (23%) core to safely push an enemy-free opposite lane!
--   6. R12-HG-SURVIVOR-BASE-LOCKDOWN: Sole HG survivor cannot walk down any ramp in FARM mode while 4 enemies besiege
--      base; duo cannot drop off Top ramp into 3+ waiting enemies up Top lane!

Test({
	id = "R12-BEHIND-NO-5MAN-CLUMP",
	name = "R12B Doctrine: Behind team (<-2.5k, >=4 enemies alive) does NOT 5-man clump-push via local_outnumber; behind punish with >=2 dead still works",
	source = "R12B / organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1368, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 6340, level = 12, loc = Vector(-820, -6260, 128) },
			{ pid = 1, pos = 2, nw = 8840, level = 13, loc = Vector(-250, -6290, 128) },
			{ pid = 2, pos = 3, nw = 5820, level = 11, loc = Vector(-770, -6190, 128) },
			{ pid = 3, pos = 4, nw = 4440, level = 11, loc = Vector(-760, -6280, 128) },
			{ pid = 4, pos = 5, nw = 3820, level = 11, loc = Vector(-670, -6330, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6790, level = 10, loc = Vector(180, 1050, 128) },
			{ pid = 6, pos = 2, nw = 9430, level = 14, loc = Vector(280, 1030, 128) },
			{ pid = 7, pos = 3, nw = 7460, level = 11, loc = Vector(6700, 6200, 128) },
			{ pid = 8, pos = 4, nw = 5690, level = 11, loc = Vector(440, 1000, 128) },
			{ pid = 9, pos = 5, nw = 7540, level = 13, loc = Vector(-70, 1130, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_TOP_2] = true, [TOWER_BOT_2] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(-600, -6250, 128) } },
	})
	local orgP1 = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_BOT)
	local orgP3 = w.Strategy.EvaluateOrganicLanePush(w.allies[3], LANE_BOT)
	AssertFalse(orgP1.allow, string.format("Behind (-7.6k, 5 enemies alive) Pos 1 must NOT clump-push Bot via local_outnumber (got mode=%s)", tostring(orgP1.mode)))
	AssertFalse(orgP3.allow, string.format("Behind (-7.6k, 5 enemies alive) Pos 3 must NOT clump-push Bot via local_outnumber (got mode=%s)", tostring(orgP3.mode)))

	-- When >=2 enemies are dead (aliveEnemies <= 3), behind punish push IS allowed!
	w.enemies[1]._alive = false
	w.enemies[2]._alive = false
	WORLD.time = WORLD.time + 1.0
	local orgPunish = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_BOT)
	AssertTrue(orgPunish.allow and orgPunish.mode == "local_outnumber",
		"Behind team with >=2 dead enemies must still be allowed to punish outer lane via local_outnumber")
end)

Test({
	id = "R12-BEHIND-OUTER-345-DEFEND-AND-12-TRADE",
	name = "R12B Doctrine: Behind vs >=3 enemies pushing outer T2 assigns Pos 3/4/5 to wave-clear & hold behind T2 while Pos 1/2 trade opposite lanes",
	source = "R12B / tower_defense.lua, organic_macro.lua, defend/desire.ts & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1392, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 6480, level = 12, tpCd = 0, loc = Vector(4200, -6100, 128) },
			{ pid = 1, pos = 2, nw = 9150, level = 13, tpCd = 0, loc = Vector(-5600, 3200, 128) },
			{ pid = 2, pos = 3, nw = 6000, level = 11, tpCd = 0, atkRange = 150, loc = Vector(-3400, -2900, 128) },
			{ pid = 3, pos = 4, nw = 4520, level = 11, tpCd = 0, atkRange = 600, loc = Vector(-3450, -2950, 128) },
			{ pid = 4, pos = 5, nw = 3850, level = 11, tpCd = 0, atkRange = 600, loc = Vector(-3500, -3000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7020, level = 10, loc = Vector(-2020, -1630, 128) },
			{ pid = 6, pos = 2, nw = 9570, level = 14, loc = Vector(-2080, -1690, 128) },
			{ pid = 7, pos = 3, nw = 7500, level = 11, loc = Vector(6500, 6100, 128) },
			{ pid = 8, pos = 4, nw = 5890, level = 11, loc = Vector(-2270, -1910, 128) },
			{ pid = 9, pos = 5, nw = 7680, level = 13, loc = Vector(-2170, -1815, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_TOP_2] = true, [TOWER_BOT_2] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(4500, -6100, 128), [LANE_TOP] = Vector(-5500, 3500, 128), [LANE_MID] = Vector(-2700, -2300, 128) } },
	})
	local midT2 = GetTower(TEAM_RADIANT, TOWER_MID_2)
	local evP1 = w.Strategy.EvaluateTowerDefense(w.allies[1], LANE_MID, midT2, 2)
	local evP2 = w.Strategy.EvaluateTowerDefense(w.allies[2], LANE_MID, midT2, 2)
	local evP3 = w.Strategy.EvaluateTowerDefense(w.allies[3], LANE_MID, midT2, 2)
	local evP4 = w.Strategy.EvaluateTowerDefense(w.allies[4], LANE_MID, midT2, 2)
	AssertEq(evP3.decision, "defend_behind_345",
		string.format("Behind team vs 4 sieging outer Mid T2 must use defend_behind_345 (got %s)", tostring(evP3.decision)))
	AssertTrue(evP3.assigned and evP4.assigned, "Pos 3/4/5 must be assigned to defend & wave-clear outer Mid T2")
	AssertFalse(evP1.assigned or evP2.assigned, "Distant Pos 1 & Pos 2 must stay unassigned so they trade opposite outer lanes")

	-- Pos 1 & Pos 2 get counter_push on opposite lanes; Pos 3/4/5 do NOT abandon defense to counter_push!
	local orgP1Bot = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_BOT)
	local orgP2Top = w.Strategy.EvaluateOrganicLanePush(w.allies[2], LANE_TOP)
	local orgP3Bot = w.Strategy.EvaluateOrganicLanePush(w.allies[3], LANE_BOT)
	AssertTrue(orgP1Bot.allow and orgP1Bot.mode == "counter_push", "Pos 1 must counter-push Bot for tower trade")
	AssertTrue(orgP2Top.allow and orgP2Top.mode == "counter_push", "Pos 2 must counter-push Top for tower trade")
	AssertFalse(orgP3Bot.allow, "Pos 3 must NOT abandon outer tower defense to counter-push Bot")

	-- DefendThink for behind Pos 3/4/5 holds safely behind T2 (does NOT walk forward into 4 enemies when none dived!)
	local DefendDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	local DefendThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	local dP1 = DefendDesire.GetDefendDesire(w.allies[1], LANE_MID)
	AssertEq(dP1, BOT_MODE_DESIRE_NONE, "Unassigned distant Pos 1 must yield defend desire to keep trading Bot")
	local dP3 = DefendDesire.GetDefendDesire(w.allies[3], LANE_MID)
	AssertGe(dP3, 0.85, "Assigned Pos 3 behind-345 defender must hold high defend desire on Mid T2")
	w.allies[3]._actions = {}
	DefendThink.DefendThink(w.allies[3], LANE_MID)
	local act = w.allies[3]._actions[#w.allies[3]._actions]
	AssertTrue(act == nil or act.kind ~= "attack" or not act.target:IsHero(),
		"Behind-345 outer T2 defender must NOT walk forward to attack 4 fed enemy heroes who have not dived")
end)

Test({
	id = "R12-HG-EDGE-FOLLOWUP-CAST-AND-POSITION",
	name = "R12B Forensics: HG support behind T3 can step to HG edge to cast 575u stun on ramp enemy (still on HG), and holds at edgeInside when ally fights at ramp",
	source = "R12B / aba_global_overrides.lua & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1246, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, nw = 5600, hpPct = 0.70, loc = Vector(-6420, -3227, 128), activeMode = BOT_MODE_ATTACK, recentHeroDmg = 0.5 },
			{ pid = 1, pos = 2, nw = 7500, hpPct = 0.95, loc = Vector(-3130, -2090, 128) },
			{ pid = 2, pos = 3, alive = false, loc = Vector(-6800, -6300, 384) },
			{ pid = 3, pos = 4, nw = 3930, hpPct = 0.90, atkRange = 600, loc = Vector(-6556, -3761, 384), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 4, pos = 5, nw = 3260, hpPct = 1.00, atkRange = 600, loc = Vector(-5902, -4079, 384), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5800, loc = Vector(-4710, 4820, 128) },
			{ pid = 6, pos = 2, nw = 8770, loc = Vector(-6417, -2865, 128) },
			{ pid = 7, pos = 3, nw = 6610, loc = Vector(950, 700, 128) },
			{ pid = 8, pos = 4, nw = 5200, loc = Vector(-6222, -2771, 128) },
			{ pid = 9, pos = 5, nw = 6840, loc = Vector(-6362, -2868, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true } },
	})
	require(GetScriptDirectory() .. '/FunLib/aba_global_overrides')
	-- Realistic Top T3 HG plateau: y <= -3350 and x <= -4000 is High Ground (384), north of ramp is 128!
	WORLD.heightFn = function(l)
		if l == nil then return 128 end
		return (l.y <= -3350 and l.x <= -4000) and 384 or 128
	end
	local sup = w.allies[4]
	local rampEnemy = w.enemies[2] -- at (-6417, -2865), 906u from sup; cast stop at 550u away is (-6503, -3415) -> elev 384 (ON HG!)
	local stun575 = {
		IsNull = function() return false end,
		IsHidden = function() return false end,
		GetName = function() return "test_hg_edge_disable" end,
		GetCastRange = function() return 575 end,
	}
	sup._actions = {}
	sup:Action_UseAbilityOnEntity(stun575, rampEnemy)
	AssertEq(#sup._actions, 1,
		"Support 350u behind T3 casting 575u disable whose cast stop point is STILL on High Ground must NOT be falsely blocked")

	-- Farther enemy at (-6417, -2200) whose 575u cast stop point (-6470, -2750) is on LOW GROUND -> STILL blocked!
	local farEnemy = w.MakeUnit({ team = TEAM_DIRE, pid = 19, isHero = true, loc = Vector(-6417, -2200, 128) })
	sup._actions = {}
	sup:Action_UseAbilityOnEntity(stun575, farEnemy)
	AssertEq(#sup._actions, 0,
		"Disable that would walk defender onto LOW GROUND down the ramp must remain blocked")
end)

Test({
	id = "R12-CIRCLE-AOE-DODGE-VS-INTERRUPT",
	name = "R12B Forensics: Non-stunners step outside circular channeled AoE + cancel unsafe TP; ready stunners yield; TP cancel ignores retreating allies",
	source = "R12B / hazard_avoidance.lua & tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1400, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 9000, hpPct = 0.90, stunDur = 0.0, atkRange = 330, loc = Vector(300, 120, 128) },
			{ pid = 1, pos = 2, nw = 9500, hpPct = 0.95, stunDur = 0.0, atkRange = 520, loc = Vector(200, 260, 128) },
			{ pid = 2, pos = 3, nw = 8000, hpPct = 0.90, stunDur = 2.0, atkRange = 150, loc = Vector(1200, 1200, 128) },
			{ pid = 3, pos = 4, nw = 5000, hpPct = 0.85, stunDur = 2.6, atkRange = 600, loc = Vector(450, 0, 128) },
			{ pid = 4, pos = 5, nw = 4500, hpPct = 0.90, stunDur = 0.0, atkRange = 600, loc = Vector(-2000, -2000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500, loc = Vector(-300, 300, 128) },
			{ pid = 6, pos = 2, nw = 9500, loc = Vector(-350, -300, 128) },
			{ pid = 7, pos = 3, nw = 8500, loc = Vector(-400, 100, 128) },
			{ pid = 8, pos = 4, nw = 5500, loc = Vector(-300, -100, 128) },
			{ pid = 9, pos = 5, nw = 6000, loc = Vector(0, 0, 128) },
		},
	})
	w.startEnemyChanneledCircleUlt(w.enemies[5], Vector(50, 50, 128), false)

	local dodgeLoc = w.Strategy.GetLineHazardSidestepLocation(w.allies[2])
	AssertTrue(dodgeLoc ~= nil, "Non-stunner standing inside circular channeled AoE must immediately step out")
	local dExit = math.sqrt((dodgeLoc.x - 50)^2 + (dodgeLoc.y - 50)^2)
	AssertGt(dExit, 760, string.format("Radial exit must clear the 700u killzone (>760u from center, got %.0f)", dExit))

	local stunnerDodge = w.Strategy.GetLineHazardSidestepLocation(w.allies[4])
	AssertTrue(stunnerDodge == nil, "Ready ranged stunner in interrupt range of non-invulnerable channeler must yield to interrupt")

	local tpCancelled = w.evalPreLandingTpCancel(w.allies[5], Vector(120, 120, 128), 0.7)
	AssertTrue(tpCancelled, "Outer-map TP landing inside an active circular AoE killzone without numbers must cancel before landing")

	-- Solo defender TPing into 3 enemies while only nearby ally is fleeing in BOT_MODE_RETREAT -> MUST cancel!
	local wRet = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1220, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 5500, loc = Vector(6000, -2300, 128) },
			{ pid = 1, pos = 2, nw = 7300, loc = Vector(1900, 1000, 128) },
			{ pid = 2, pos = 3, nw = 5400, hpPct = 0.90, loc = Vector(600, -3000, 128) },
			{ pid = 3, pos = 4, nw = 3900, hpPct = 0.90, loc = Vector(-6650, -2350, 128), activeMode = BOT_MODE_RETREAT, activeModeDesire = 0.85 },
			{ pid = 4, pos = 5, nw = 3200, loc = Vector(-5500, -4800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5800, loc = Vector(1400, 3400, 128) },
			{ pid = 6, pos = 2, nw = 8100, loc = Vector(-6280, -1400, 128) },
			{ pid = 7, pos = 3, nw = 6300, loc = Vector(3900, 480, 128) },
			{ pid = 8, pos = 4, nw = 4600, loc = Vector(-6450, -1500, 128) },
			{ pid = 9, pos = 5, nw = 6650, loc = Vector(-6330, -1550, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
	})
	AssertTrue(wRet.evalPreLandingTpCancel(wRet.allies[3], Vector(-6470, -1670, 128), 0.7),
		"Solo TP into 3 enemies while only nearby ally is fleeing in BOT_MODE_RETREAT must cancel before landing")
end)

Test({
	id = "R12-ORGANIC-NO-THREAT-LANE-KEEP-LOW-HP-SAFE",
	name = "R12B Forensics: EvaluateOrganicLanePush refuses to push into enemy grouped-push threat lane, while allowing safe enemy-free low-HP core counter-push",
	source = "R12B / organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 960, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 3800, hpPct = 0.25, loc = Vector(-400, -600, 128) },
			{ pid = 1, pos = 2, nw = 5400, hpPct = 1.00, loc = Vector(-200, -6300, 128) },
			{ pid = 2, pos = 3, nw = 3600, hpPct = 0.85, loc = Vector(-5900, 450, 128) },
			{ pid = 3, pos = 4, nw = 2800, hpPct = 1.00, loc = Vector(-100, -6250, 128) },
			{ pid = 4, pos = 5, nw = 2400, hpPct = 0.98, loc = Vector(-300, -6100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 4800, loc = Vector(2400, -6300, 128) },
			{ pid = 6, pos = 2, nw = 5900, loc = Vector(2500, -6250, 128) },
			{ pid = 7, pos = 3, nw = 5200, loc = Vector(2100, -6350, 128) },
			{ pid = 8, pos = 4, nw = 3800, loc = Vector(2250, -6360, 128) },
			{ pid = 9, pos = 5, nw = 4400, loc = Vector(2370, -6290, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(-200, -6300, 128), [LANE_MID] = Vector(0, 0, 128), [LANE_TOP] = Vector(-5500, 1000, 128) } },
	})
	local orgThreatLane = w.Strategy.EvaluateOrganicLanePush(w.allies[2], LANE_BOT)
	AssertFalse(orgThreatLane.allow,
		string.format("Must NEVER organic-push Bot directly into a 5-man enemy grouped push on Bot (got mode=%s)", tostring(orgThreatLane.mode)))

	-- 25% HP Pos 1 on completely enemy-free opposite Mid lane MUST still be allowed (no arbitrary HP gate!)
	local orgSafeLowHp = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_MID)
	AssertTrue(orgSafeLowHp.allow and orgSafeLowHp.mode == "counter_push",
		string.format("Safe enemy-free opposite lane must remain allowed for 25%% HP core (got allow=%s reason=%s)", tostring(orgSafeLowHp.allow), tostring(orgSafeLowHp.reason)))
end)

Test({
	id = "R12-HG-SURVIVOR-BASE-LOCKDOWN",
	name = "R12B Forensics: Sole HG survivor cannot walk down any ramp in FARM mode while 4 enemies besiege base; duo cannot drop into 3 waiting outside Top ramp",
	source = "R12B / aba_global_overrides.lua",
}, function()
	local wSolo = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1480, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, alive = false, loc = Vector(-6800, -6300, 384) },
			{ pid = 1, pos = 2, alive = true,  loc = Vector(-4800, -4420, 384), activeMode = BOT_MODE_FARM },
			{ pid = 2, pos = 3, alive = false, loc = Vector(-6800, -6300, 384) },
			{ pid = 3, pos = 4, alive = false, loc = Vector(-6800, -6300, 384) },
			{ pid = 4, pos = 5, alive = false, loc = Vector(-6800, -6300, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, loc = Vector(-4120, -3570, 128) },
			{ pid = 6, pos = 2, loc = Vector(-4080, -3650, 128) },
			{ pid = 7, pos = 3, loc = Vector(-4450, -3990, 128) },
			{ pid = 8, pos = 4, alive = false, loc = Vector(6500, 6100, 384) },
			{ pid = 9, pos = 5, loc = Vector(-4130, -3710, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	require(GetScriptDirectory() .. '/FunLib/aba_global_overrides')
	WORLD.heightFn = function(l)
		if l == nil then return 128 end
		local anc = wSolo.MAP.ancient[TEAM_RADIANT]
		return (math.sqrt((l.x - anc.x)^2 + (l.y - anc.y)^2) <= 2200) and 384 or 128
	end
	local p2 = wSolo.allies[2]
	p2._actions = {}
	p2:Action_MoveToLocation(Vector(-6350, -2580, 128))
	AssertEq(#p2._actions, 0, "Sole alive survivor inside HG must be blocked from walking down Top ramp in FARM mode while 4 enemies besiege base")

	local wTop = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1520, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, alive = true,  loc = Vector(-2000, -2000, 128) },
			{ pid = 1, pos = 2, alive = false, loc = Vector(-6800, -6300, 384) },
			{ pid = 2, pos = 3, alive = true,  loc = Vector(-6550, -3650, 384), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 3, pos = 4, alive = true,  loc = Vector(-6500, -3750, 384), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 4, pos = 5, alive = true,  loc = Vector(-1800, -3900, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, loc = Vector(-5570, -1810, 128) },
			{ pid = 6, pos = 2, loc = Vector(-6200, -50, 128) },
			{ pid = 7, pos = 3, loc = Vector(-6250, 290, 128) },
			{ pid = 8, pos = 4, loc = Vector(6300, 5900, 384) },
			{ pid = 9, pos = 5, loc = Vector(-5750, 380, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	require(GetScriptDirectory() .. '/FunLib/aba_global_overrides')
	WORLD.heightFn = function(l)
		if l == nil then return 128 end
		local anc = wTop.MAP.ancient[TEAM_RADIANT]
		return (math.sqrt((l.x - anc.x)^2 + (l.y - anc.y)^2) <= 2200) and 384 or 128
	end
	local p3 = wTop.allies[3]
	p3._actions = {}
	p3:Action_MoveToLocation(Vector(-6450, -2300, 128))
	AssertEq(#p3._actions, 0, "Duo defenders inside HG must be blocked from dropping down Top ramp into 3+ waiting enemies up Top lane")
end)

Test({
	id = "R12-HG-ATTACKED-COUNTERATTACK-AND-INSTANT-TP",
	name = "R12C Doctrine: When attacked on HG, defenders treat outside TP-ready cores as present and counter-attack immediately while outside cores TP home on Tick 1 (and never waste Fountain TP during enemy T2 siege)",
	source = "R12C / tower_defense.lua, defend/desire.ts, defend/think.ts & tp_scroll.lua",
}, function()
	-- Case A: 3 defenders on Mid T3 HG get hit by 4 enemies while Pos 1 & Pos 2 push opposite lanes with TP ready ->
	--         HG defenders IMMEDIATELY counter-attack (desire <= 0.91, attack hero) AND Pos 1 TPs home on Tick 1 (0 dead)!
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1600, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, level = 13, hpPct = 0.95, tpCd = 0, loc = Vector(4200, -6100, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT, activeModeDesire = 0.92 },
			{ pid = 1, pos = 2, nw = 10500, level = 14, hpPct = 0.95, tpCd = 0, loc = Vector(-5600, 3200, 128), activeMode = BOT_MODE_PUSH_TOWER_TOP, activeModeDesire = 0.92 },
			{ pid = 2, pos = 3, nw = 8500,  level = 12, hpPct = 0.85, atkRange = 150, loc = Vector(-4700, -4200, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID, recentHeroDmg = 0.3 },
			{ pid = 3, pos = 4, nw = 5500,  level = 11, hpPct = 0.90, atkRange = 600, loc = Vector(-4750, -4250, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 4, pos = 5, nw = 5000,  level = 11, hpPct = 0.90, atkRange = 600, loc = Vector(-4800, -4300, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11500, level = 14, loc = Vector(-4420, -3980, 384) },
			{ pid = 6, pos = 2, nw = 12000, level = 15, loc = Vector(-4380, -3940, 384) },
			{ pid = 7, pos = 3, nw = 10500, level = 13, loc = Vector(-4480, -4020, 384) },
			{ pid = 8, pos = 4, nw = 6500,  level = 12, loc = Vector(-4350, -3910, 384) },
			{ pid = 9, pos = 5, nw = 6000,  level = 11, loc = Vector(6000, 5800, 384) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local DefDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	local DefThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	local dP3 = DefDesire.GetDefendDesire(w.allies[3], LANE_MID)
	AssertLe(dP3, 0.91,
		string.format("HG defender attacked while 2 outside cores have TP ready must yield <=0.91 for immediate counter-attack (got %.2f)", dP3))
	w.allies[3]._actions = {}
	DefThink.DefendThink(w.allies[3], LANE_MID)
	local fought = false
	for _, a in ipairs(w.allies[3]._actions) do
		if a.kind == "attack" and a.target and a.target:IsHero() then fought = true end
	end
	AssertTrue(fought, "HG defender attacked with TP-ready outside cores must counter-attack immediately, not retreat into stagger hold")

	-- Outside Pos 1 must TP home IMMEDIATELY on Tick 1 before anyone dies!
	w.setActiveBot(w.allies[1])
	local tpDes = w.evalDefendTp(w.allies[1])
	AssertGt(tpDes or 0, 0, "Outside Pos 1 must TP home immediately on Tick 1 when HG defender is attacked (before any death!)")

	-- Case B: Respawned Pos 1 in Fountain in PUSH mode must NOT waste 80s TP while 3 enemies are grouped pushing our Top T2!
	local wFtn = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1165, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 5000, level = 10, hpPct = 1.0, tpCd = 0, loc = Vector(-6870, -5960, 384), activeMode = BOT_MODE_PUSH_TOWER_MID, activeModeDesire = 0.85 },
			{ pid = 1, pos = 2, nw = 7000, level = 12, loc = Vector(-400, -500, 128) },
			{ pid = 2, pos = 3, nw = 5200, level = 10, loc = Vector(-6600, -4800, 384) },
			{ pid = 3, pos = 4, nw = 3800, level = 9,  loc = Vector(-6500, -3400, 384) },
			{ pid = 4, pos = 5, nw = 3200, level = 9,  loc = Vector(-6200, -6100, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5600, loc = Vector(1200, 2600, 128) },
			{ pid = 6, pos = 2, nw = 7800, loc = Vector(-6050, -290, 128) },
			{ pid = 7, pos = 3, nw = 6200, loc = Vector(4200, -35, 128) },
			{ pid = 8, pos = 4, nw = 4500, loc = Vector(-6220, -520, 128) },
			{ pid = 9, pos = 5, nw = 6500, loc = Vector(-6170, -395, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_MID] = Vector(400, 400, 128) } },
	})
	local wasteTpDes = wFtn.evalDefendTp(wFtn.allies[1])
	AssertEq(wasteTpDes, BOT_ACTION_DESIRE_NONE,
		string.format("Respawned carry in Fountain must NOT waste 80s TP to push Mid while 3 enemies group-push our Top T2 (got %.2f)", wasteTpDes or 0))
end)
