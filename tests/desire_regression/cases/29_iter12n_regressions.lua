-- Round 12N Live Forensics Regressions (100% Neutral — zero concrete hero/skill/item/buff names)
-- Root causes verified from MIR1_RadA_vs_DirB_20261230_205740.log:
--   1. R12N-LINE-HAZARD-PERSISTS-PAST-WINDUP: Directional line ultimate hazard MUST NOT be deleted at +0.7s
--      just because enemy ability cooldown reads 0 (engine hides enemy cooldowns!), and MUST persist after
--      caster finishes casting/dies while still revoking if caster is stunned BEFORE cast point (~0.40s)!
--   2. R12N-HG-DYNAMIC-BREACH-KITE: When sieging enemies breach right past T3 toward our base while only
--      1-2 defenders are alive, a full-HP survivor MUST proactively kite deeper toward Fountain BEFORE
--      getting burst/stunned instead of standing frozen at a static hold point!
--   3. R12N-NO-UNCUSHIONED-T2-MULTI-HERO-DIVE: Even with local numeric advantage (4v3), attacking a healthy
--      enemy hero under an uncushioned Tier-2 tower alongside another enemy hero is blocked (while 5v1
--      isolated dives remain allowed!).

Test({
	id = "R12N-LINE-HAZARD-PERSISTS-PAST-WINDUP",
	name = "R12N Forensics: Directional line ultimate persists past cast windup even when enemy cooldown reads 0, but revokes if stunned mid-windup",
	source = "R12N / strategy/hazard_avoidance.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1350, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8000, hpPct = 0.90, loc = Vector(800, -6120, 128) },
			{ pid = 1, pos = 2, nw = 8500, hpPct = 0.90, loc = Vector(600, -6120, 128) },
			{ pid = 2, pos = 3, nw = 8000, hpPct = 0.90, loc = Vector(-2000, -2000, 128) },
			{ pid = 3, pos = 4, nw = 5000, hpPct = 0.90, loc = Vector(-2200, -2200, 128) },
			{ pid = 4, pos = 5, nw = 4800, hpPct = 0.90, loc = Vector(-2400, -2400, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8500, loc = Vector(2000, -6000, 128) },
			{ pid = 6, pos = 2, nw = 9000, loc = Vector(2100, -6000, 128) },
			{ pid = 7, pos = 3, nw = 8000, loc = Vector(2200, -6000, 128) },
			-- Enemy caster facing West (180 deg) from (1300, -6120) directly down Bot lane!
			{ pid = 8, pos = 4, nw = 6000, loc = Vector(1300, -6120, 128), facing = 180 },
			{ pid = 9, pos = 5, nw = 5500, loc = Vector(1400, -5900, 128) },
		},
	})
	w.startEnemyLineUltWindup(w.enemies[4], 180)
	w.Strategy.UpdateHazards()
	local sideWindup = w.Strategy.GetLineHazardSidestepLocation(w.allies[1])
	AssertTrue(sideWindup ~= nil, "Hero in front of winding-up line ultimate must sidestep immediately")

	-- Simulate real engine behavior at +1.2s: cast completed (not casting/using), AND enemy cooldown reads 0!
	w.enemies[4]._castingAbility = false
	w.enemies[4]._usingAbility = false
	WORLD.time = WORLD.time + 1.2
	local sideActive = w.Strategy.GetLineHazardSidestepLocation(w.allies[1])
	AssertTrue(sideActive ~= nil,
		"Active line ultimate MUST persist for full duration after cast completes even when enemy cooldown reads 0")

	-- Now test aborted windup: caster gets stunned at +0.2s BEFORE the 0.45s cast point completes -> revoked!
	w.Strategy.ResetHazardsForTest()
	w.startEnemyLineUltWindup(w.enemies[4], 180)
	w.Strategy.UpdateHazards()
	w.enemies[4]._stunned = true
	w.enemies[4]._castingAbility = false
	w.enemies[4]._usingAbility = false
	WORLD.time = WORLD.time + 0.2
	local sideAborted = w.Strategy.GetLineHazardSidestepLocation(w.allies[1])
	AssertTrue(sideAborted == nil,
		"Line ultimate whose caster was stunned mid-windup (<0.45s) must be revoked cleanly")
end)

Test({
	id = "R12N-HG-DYNAMIC-BREACH-KITE",
	name = "R12N Forensics: Full-HP lone survivor on breached High Ground proactively kites toward Fountain instead of standing frozen",
	source = "R12N / typescript/bots/FunLib/defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1850, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, alive = false, nw = 8500, level = 14, loc = Vector(-6800, -6300, 384) },
			-- Lone 100% HP survivor standing inside breached Bot HG while 4 enemies walk right up to 420u away!
			{ pid = 1, pos = 2, nw = 10500, level = 17, hpPct = 1.00, atkRange = 520, loc = Vector(-4990, -5680, 384), activeMode = BOT_MODE_DEFEND_TOWER_BOT },
			{ pid = 2, pos = 3, alive = false, nw = 9500, level = 15, loc = Vector(-6800, -6300, 384) },
			{ pid = 3, pos = 4, alive = false, nw = 6000, level = 14, loc = Vector(-6800, -6300, 384) },
			{ pid = 4, pos = 5, alive = false, nw = 6000, level = 15, loc = Vector(-6800, -6300, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, level = 18, loc = Vector(-4620, -5640, 384) },
			{ pid = 6, pos = 2, nw = 14500, level = 19, loc = Vector(-4700, -5720, 384) },
			{ pid = 7, pos = 3, nw = 10500, level = 15, loc = Vector(6500, 6100, 384) },
			{ pid = 8, pos = 4, nw = 9200, level = 17, loc = Vector(-4750, -5550, 384) },
			{ pid = 9, pos = 5, nw = 8000, level = 15, loc = Vector(-4650, -5450, 384) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	local DefThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	local ftn = w.J.GetTeamFountain()
	local beforeFtnDist = w.J.GetDistance(w.allies[2]:GetLocation(), ftn)
	w.allies[2]._actions = {}
	DefThink.DefendThink(w.allies[2], LANE_BOT)
	local act = w.allies[2]._actions[#w.allies[2]._actions]
	AssertTrue(act ~= nil and act.kind == "move" and act.loc ~= nil,
		"Lone full-HP survivor on breached HG must issue proactive kite move toward Fountain")
	local afterFtnDist = w.J.GetDistance(act.loc, ftn)
	AssertLt(afterFtnDist, beforeFtnDist - 300,
		string.format("Proactive kite must step deeper toward Fountain (before=%.0f after=%.0f)", beforeFtnDist, afterFtnDist))
end)

Test({
	id = "R12N-NO-UNCUSHIONED-T2-MULTI-HERO-DIVE",
	name = "R12N Forensics: 4v3 squad refuses diving healthy enemy under uncushioned enemy Tier-2 tower alongside teammates, while isolated 4v1 dive remains allowed",
	source = "R12N / attack/native_attack.lua",
}, function()
	local midT2 = nil
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 880, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 5500, level = 9, hpPct = 0.80, loc = Vector(1700, 1400, 128) },
			{ pid = 1, pos = 2, nw = 6200, level = 10, hpPct = 0.80, loc = Vector(1650, 1350, 128) },
			{ pid = 2, pos = 3, nw = 6000, level = 9, hpPct = 0.85, atkRange = 150, loc = Vector(1800, 1500, 128) },
			{ pid = 3, pos = 4, nw = 4200, level = 8, hpPct = 0.90, loc = Vector(1600, 1300, 128) },
			{ pid = 4, pos = 5, nw = 3800, level = 8, hpPct = 0.90, loc = Vector(-2000, -2000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, alive = false, nw = 4800, level = 8, loc = Vector(6500, 6200, 384) },
			{ pid = 6, pos = 2, nw = 6800, level = 11, hpPct = 0.95, loc = Vector(2250, 1950, 128) },
			{ pid = 7, pos = 3, alive = false, nw = 4800, level = 8, loc = Vector(6500, 6200, 384) },
			{ pid = 8, pos = 4, nw = 4500, level = 9, hpPct = 0.65, loc = Vector(2350, 2050, 128) },
			{ pid = 9, pos = 5, nw = 4000, level = 7, hpPct = 0.80, loc = Vector(2300, 1900, 128) },
		},
	})
	midT2 = GetTower(TEAM_DIRE, TOWER_MID_2)
	local t2Loc = midT2:GetLocation()
	w.enemies[2]._loc = Vector(t2Loc.x - 150, t2Loc.y - 150, 128)
	w.enemies[4]._loc = Vector(t2Loc.x + 120, t2Loc.y + 80, 128)
	w.enemies[5]._loc = Vector(t2Loc.x + 150, t2Loc.y - 100, 128)
	w.allies[3]._loc = Vector(t2Loc.x - 750, t2Loc.y - 750, 128)
	w.allies[1]._loc = Vector(t2Loc.x - 800, t2Loc.y - 720, 128)
	w.allies[2]._loc = Vector(t2Loc.x - 820, t2Loc.y - 780, 128)
	w.allies[4]._loc = Vector(t2Loc.x - 860, t2Loc.y - 740, 128)
	w.State.lastTrackerUpdate = -100

	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	local st = NativeAttack.CreateState()
	local desMulti = NativeAttack.GetDesire(w.allies[3], st)
	AssertEq(desMulti, 0,
		string.format("Must NOT dive 3 healthy enemies under uncushioned enemy Mid T2 (got desire=%.2f)", desMulti))

	-- Now isolate 1 enemy under T2 (4v1): diving a lone enemy under T2 remains allowed!
	w.enemies[4]._alive = false
	w.enemies[5]._alive = false
	w.enemies[2]._hp = math.floor(w.enemies[2]._maxHp * 0.45)
	w.State.lastTrackerUpdate = -100
	local stSolo = NativeAttack.CreateState()
	local desSolo = NativeAttack.GetDesire(w.allies[3], stSolo)
	AssertGt(desSolo, 0.50,
		string.format("4v1 diving an isolated wounded enemy under T2 must remain allowed (got desire=%.2f)", desSolo))
end)
