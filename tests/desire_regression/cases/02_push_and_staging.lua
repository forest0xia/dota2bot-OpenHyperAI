-- ============================================================================
-- Suite 02: Organic 3-Lane Push, Behind Counter-Push, HG Gates & TP Peel
-- Neutral Lineup-Agnostic Authoritative Regression Suite
-- Covers: I-3, I-5, I-16 | Pitfalls #6, #18, #21 | Bug #1 | C-02, C-03, C-06
-- ============================================================================

-- 1. Bug #1 / Pitfall #6 Regression Lock: defendPings init in push/desire.ts!
Test({
	id = "PUSH-01",
	name = "Bug #1 / Pitfall #6: First GetPushDesire call must NOT self-blackout for 5s via defendPings.pingedTime = GameTime()",
	source = "Pitfall #6 / push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 16000, loc = Vector(-4600, 5200, 128) },
			{ pid = 1, pos = 2, nw = 15000, loc = Vector(-4500, 5100, 128) },
			{ pid = 2, pos = 3, nw = 12000, loc = Vector(-4700, 5300, 128) },
			{ pid = 3, pos = 4, nw = 8000,  loc = Vector(-4800, 5100, 128) },
			{ pid = 4, pos = 5, nw = 7500,  loc = Vector(-4850, 5150, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10000, alive = false, respawnRemaining = 45 },
			{ pid = 6, pos = 2, nw = 10000, alive = false, respawnRemaining = 45 },
			{ pid = 7, pos = 3, nw = 9000,  loc = Vector(5000, 4800, 128) },
			{ pid = 8, pos = 4, nw = 6000,  loc = Vector(5100, 4900, 128) },
			{ pid = 9, pos = 5, nw = 5500,  loc = Vector(5200, 4850, 128) },
		},
	})
	w.J.Utils.GameStates = {}
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	local des = PushDesire.GetPushDesire(w.allies[1], LANE_TOP)
	AssertGt(des, 0.50, "Fresh GetPushDesire with 2 dead enemies + 5 allies at Top T1 must NOT return 0.0")
end)

-- 2. Invariant I-3: Barracks-Line SSOT (alive & dead T3)
Test({
	id = "PUSH-02",
	name = "I-3: IsPastEnemyBarracksLine blocks crossing behind enemy T3/Rax when not wiped and lanes unrazed",
	source = "I-3 lane_siege.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 2100 })
	AssertFalse(w.Strategy.IsPastEnemyBarracksLine(Vector(3600, 3100, 128), LANE_MID, false),
		"Outside enemy Mid T3 must not be flagged past barracks line")
	AssertTrue(w.Strategy.IsPastEnemyBarracksLine(Vector(5200, 4700, 128), LANE_MID, false),
		"Inside enemy base plaza behind Rax must be blocked by Barracks-Line SSOT")
end)

Test({
	id = "PUSH-03",
	name = "I-3 + Pitfall #3: Dead T3 still guards base interior plaza via static inner Ancient radius floor",
	source = "I-3 / Pitfall #3 lane_siege.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2100,
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true, [TOWER_MID_3] = true } },
	})
	AssertTrue(w.Strategy.IsPastEnemyBarracksLine(Vector(5100, 4600, 128), LANE_MID, false),
		"Even after Mid T3 falls, crossing behind intact Barracks into base plaza must stay blocked")
end)

-- 3. Invariant I-16: >=2 T2s Before HG + Post-Roshan Reset + 4+1 Outer Staging
Test({
	id = "PUSH-04",
	name = "I-16: Normal HG push is blocked while >=2 enemy T2 towers remain alive (unless >=2 dead & on-site)",
	source = "I-16 push_campaign.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1900,
		allies = {
			{ pid = 0, pos = 1, nw = 17000, loc = Vector(0, 0, 128) },
			{ pid = 1, pos = 2, nw = 15500, loc = Vector(-200, -100, 128) },
			{ pid = 2, pos = 3, nw = 12500, loc = Vector(100, 100, 128) },
			{ pid = 3, pos = 4, nw = 8500,  loc = Vector(-100, 0, 128) },
			{ pid = 4, pos = 5, nw = 8000,  loc = Vector(0, -200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(4200, 3800, 128) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(4300, 3700, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(4100, 3700, 128) },
			{ pid = 8, pos = 4, nw = 7500,  loc = Vector(4400, 3800, 128) },
			{ pid = 9, pos = 5, nw = 7000,  loc = Vector(4300, 3900, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	AssertFalse(w.Strategy.EvaluateHighGroundPush().allowed, "HG push must be disallowed when 2 enemy T2s are alive")
end)

Test({
	id = "PUSH-05",
	name = "Pitfall #21: Post-Roshan squad does NOT push T2 when remaining healthy fighters cannot beat defense",
	source = "Pitfall #21 tracker_combat.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500,
		allies = {
			{ pid = 0, pos = 1, nw = 14000, hpPct = 0.80, mpPct = 0.15, hasAegis = true, loc = Vector(0, 0, 128) },
			{ pid = 1, pos = 2, nw = 13000, hpPct = 0.18, mpPct = 0.08, loc = Vector(-200, 0, 128) },
			{ pid = 2, pos = 3, nw = 10500, hpPct = 0.30, mpPct = 0.20, loc = Vector(100, -100, 128) },
			{ pid = 3, pos = 4, nw = 6500,  hpPct = 0.25, mpPct = 0.10, loc = Vector(-100, -100, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.20, mpPct = 0.10, loc = Vector(-200, -200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(2480, 2120, 128) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(2500, 2100, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(2400, 2000, 128) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(2550, 2200, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(2600, 2150, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	AssertTrue(w.Strategy.BuildPushSquad(LANE_MID, 2, w.MAP.towers[TEAM_DIRE][TOWER_MID_2], false) == nil,
		"Battered post-Roshan squad must reset instead of feeding Mid T2")
end)

Test({
	id = "PUSH-06",
	name = "Pitfall #18: 4 allies outside unguarded Top T2 do NOT deadlock waiting for Bot split-pusher",
	source = "Pitfall #18 push_campaign.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2100,
		allies = {
			{ pid = 0, pos = 1, nw = 18000, isBot = false, loc = Vector(5800, -1500, 128) },
			{ pid = 1, pos = 2, nw = 14000, loc = Vector(-800, 5900, 128) },
			{ pid = 2, pos = 3, nw = 11500, loc = Vector(-700, 5950, 128) },
			{ pid = 3, pos = 4, nw = 7500,  loc = Vector(-900, 5850, 128) },
			{ pid = 4, pos = 5, nw = 7000,  loc = Vector(-850, 5800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, loc = Vector(5600, -1600, 128) },
			{ pid = 6, pos = 2, nw = 12000, loc = Vector(5500, -1400, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(5700, -1300, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(400, 5950, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(4000, 4000, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true } },
	})
	AssertTrue(w.Strategy.GetOuterPushStagingReady(LANE_TOP, 2, Vector(100, 6000, 128)),
		"4 allies at Top T2 vs 1 local defender while 3 enemies are Bot MUST stage-ready immediately")
end)

-- 4. Resolved C-02: Organic 3-Lane Local-Outnumber Push + Side-Camp <=1000u + Behind Immediate Counter-Push!
Test({
	id = "C02-PUSH",
	name = "C-02 Resolved: Ahead 3v1 local outnumber on Bot T2 pushes Bot (>=0.72) even without single-lane campaign lock",
	source = "I-5 / organic_macro.lua & push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1600, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 14500, loc = Vector(5900, -100, 128) },
			{ pid = 1, pos = 2, nw = 13500, loc = Vector(-300, 5800, 128) },
			{ pid = 2, pos = 3, nw = 11000, loc = Vector(5800, -200, 128) },
			{ pid = 3, pos = 4, nw = 7500,  loc = Vector(-400, 5750, 128) },
			{ pid = 4, pos = 5, nw = 7000,  loc = Vector(5750, -300, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12500, loc = Vector(2400, 2000, 128) },
			{ pid = 6, pos = 2, nw = 12000, loc = Vector(2300, 2100, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(6300, 350, 128) },
			{ pid = 8, pos = 4, nw = 7000,  loc = Vector(2500, 2100, 128) },
			{ pid = 9, pos = 5, nw = 7000,  loc = Vector(2600, 2200, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6200, 150, 128), [LANE_TOP] = Vector(-100, 5950, 128) } },
	})
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	local desBot = PushDesire.GetPushDesire(w.allies[1], LANE_BOT)
	AssertGe(desBot, 0.72, string.format("3v1 local outnumber on Bot T2 (+4.5k ahead) must push Bot (got %.2f)", desBot))
end)

Test({
	id = "C02-SIDECAMP",
	name = "C-02 Resolved: PushThink opportunistically clears adjacent neutral camp at 850u (<=1000u)",
	source = "I-5 / push/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 15000, atkDmg = 180, spa = 0.55, loc = Vector(2500, -1400, 128) },
			{ pid = 1, pos = 2, nw = 14000, loc = Vector(2400, -1500, 128) },
			{ pid = 2, pos = 3, nw = 11500, loc = Vector(2600, -1450, 128) },
			{ pid = 3, pos = 4, nw = 7500,  loc = Vector(2300, -1500, 128) },
			{ pid = 4, pos = 5, nw = 7000,  loc = Vector(2350, -1550, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12000, loc = Vector(4500, 4000, 128) },
			{ pid = 6, pos = 2, nw = 11500, loc = Vector(4600, 4100, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(4700, 4200, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(4800, 4300, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(4900, 4400, 128) },
		},
		neutralCreeps = {
			{ loc = Vector(3350, -1400, 128), maxHp = 900, hpPct = 1.0 },
		},
		camps = {
			{ idx = 5, type = "large", cattr = { type = "large", speed = "fast", location = Vector(3350, -1400, 128) } },
		},
	})
	local PushThink = require(GetScriptDirectory() .. '/FunLib/push/think')
	w.allies[1]._actions = {}
	PushThink.PushThink(w.allies[1], LANE_BOT)
	local clearedNeutral = false
	for _, act in ipairs(w.allies[1]._actions) do
		if (act.kind == "attack" and act.target and act.target:GetTeam() == TEAM_NEUTRAL)
		or (act.kind == "move" and act.loc and math.abs(act.loc.x - 3350) < 250) then
			clearedNeutral = true
		end
	end
	AssertTrue(clearedNeutral, "PushThink must opportunistically clear side neutral camp at 850u (<=1000u spec)")
end)

Test({
	id = "C02-COUNTERPUSH",
	name = "Global Unifying Rule: Behind team seeing enemies push Bot IMMEDIATELY counter-pushes Top/Mid by nearest proximity",
	source = "I-5 / organic_macro.lua & push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, loc = Vector(-1200, -1200, 128) },
			{ pid = 1, pos = 2, nw = 10000, loc = Vector(-5800, 2600, 128) },
			{ pid = 2, pos = 3, nw = 8000,  loc = Vector(-400, -5900, 128) },
			{ pid = 3, pos = 4, nw = 5000,  loc = Vector(-500, -5950, 128) },
			{ pid = 4, pos = 5, nw = 4500,  loc = Vector(-600, -6000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, loc = Vector(400, -6050, 128) },
			{ pid = 6, pos = 2, nw = 13000, loc = Vector(500, -6000, 128) },
			{ pid = 7, pos = 3, nw = 11000, loc = Vector(300, -6100, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(550, -6100, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(600, -6050, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_TOP] = Vector(-5500, 4800, 128), [LANE_MID] = Vector(200, 200, 128) } },
	})
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	local desTop = PushDesire.GetPushDesire(w.allies[2], LANE_TOP)
	AssertGe(desTop, 0.72,
		string.format("Behind Pos 2 near Top while enemies push Bot must IMMEDIATELY counter-push Top (got %.2f)", desTop))
end)

Test({
	id = "C03-MASS-TP-PEEL",
	name = "C-03 Resolved: 2 pushers seeing 3 incoming enemy TPs at enemy T2 peel immediately (RETREAT >= 0.78)",
	source = "C-03 / retreat_desire.lua & push/desire.ts",
}, function()
	local enemyBotT2 = Vector(6400, 400, 128)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1600, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13500, loc = Vector(6100, 0, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 13000, loc = Vector(-3000, -2500, 128) },
			{ pid = 2, pos = 3, nw = 10500, loc = Vector(6000, -100, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(-3500, -2600, 128) },
			{ pid = 4, pos = 5, nw = 6000,  loc = Vector(-3600, -2700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12500, loc = Vector(6450, 500, 128) },
			{ pid = 6, pos = 2, nw = 12000, loc = Vector(4500, 4000, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(4600, 4100, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(4700, 4200, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(4800, 4300, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
		incomingTPs = {
			{ playerid = 6, location = enemyBotT2 },
			{ playerid = 7, location = enemyBotT2 },
			{ playerid = 8, location = enemyBotT2 },
		},
	})
	local retreatMode = w.loadMode("mode_retreat_generic.lua")
	local rDes = retreatMode.GetDesire()
	AssertGe(rDes, 0.78, string.format("2 pushers seeing 3 enemy TPs arriving (2v4) must immediately retreat >=0.78 (got %.2f)", rDes))
end)

-- 5. Resolved C-06: Live-power punish window when enemy double-core dead
Test({
	id = "C06-PUNISH",
	name = "C-06 Resolved: Behind -5k team with BOTH enemy cores dead (5v3 live NW lead) CAN punish T2",
	source = "I-5 / tracker_combat.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500,
		allies = {
			{ pid = 0, pos = 1, nw = 11500, loc = Vector(1800, 1500, 128) },
			{ pid = 1, pos = 2, nw = 11000, loc = Vector(1700, 1400, 128) },
			{ pid = 2, pos = 3, nw = 9500,  loc = Vector(1900, 1600, 128) },
			{ pid = 3, pos = 4, nw = 6500,  loc = Vector(1600, 1400, 128) },
			{ pid = 4, pos = 5, nw = 6500,  loc = Vector(1650, 1350, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, alive = false, respawnRemaining = 40 },
			{ pid = 6, pos = 2, nw = 13000, alive = false, respawnRemaining = 38 },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(2500, 2100, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(2550, 2150, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(2600, 2200, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	local sq = w.Strategy.BuildPushSquad(LANE_MID, 2, w.MAP.towers[TEAM_DIRE][TOWER_MID_2], false)
	AssertTrue(sq ~= nil, "5v3 punish window with both enemy cores dead (45k live vs 23.5k live) must allow T2 push")
end)
