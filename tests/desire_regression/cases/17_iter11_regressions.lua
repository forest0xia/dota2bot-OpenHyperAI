-- ============================================================================
-- Suite 17: Round 11 Forensics Regressions (Orphaned Gank Disband, Organic Push
-- Live-Combat Handoff, Early Pos 1 Core-Farm Protection, Blind Fog T2 Gate,
-- Multi-Fighter Roshan Tank-Swap & Realistic Mid-Game Objective Simulation)
-- 100% Neutral Lineup-Agnostic Regression Suite (ZERO hero/skill/item/buff names)
-- ============================================================================

Test({
	id = "R11-GANK-NO-ORPHAN-SUPPORT",
	name = "R11 Forensics: Active jungle invasion disbands immediately when squadmates switch to pushing/fighting >2000u away instead of stranding Pos 4 in ROAM",
	source = "R11 / gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1620, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, nw = 8900,  level = 13, loc = Vector(5800, -320, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 10400, level = 15, loc = Vector(5620, -350, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 2, pos = 3, nw = 8500,  level = 14, loc = Vector(5740, -420, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 3, pos = 4, nw = 5600,  level = 11, loc = Vector(1400, -2780, 128), activeMode = BOT_MODE_ROAM },
			{ pid = 4, pos = 5, nw = 5800,  level = 13, loc = Vector(5670, -180, 128), activeMode = BOT_MODE_ATTACK },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9700,  level = 15, loc = Vector(6040, 200, 128) },
			{ pid = 6, pos = 2, nw = 10000, level = 15, loc = Vector(800, 5950, 128) },
			{ pid = 7, pos = 3, nw = 9900,  level = 15, loc = Vector(5700, -200, 128) },
			{ pid = 8, pos = 4, nw = 5800,  level = 11, loc = Vector(5400, 3500, 128) },
			{ pid = 9, pos = 5, nw = 4600,  level = 10, loc = Vector(5000, 1600, 128) },
		},
	})
	w.State.gankPlan = {
		kind = "invade_jungle",
		targetLoc = Vector(3392, -1408, 128),
		squad = { [2] = true, [3] = true, [4] = true },
		squadList = { 2, 3, 4 },
		createdAt = WORLD.time - 12,
		expiresAt = WORLD.time + 40,
	}
	w.State.lastGankPlanEval = -100
	local order = w.Strategy.GetBotGankOrder(w.allies[4])
	AssertFalse(order.active, "Pos 4 must NOT remain stranded in stale invade_jungle while squadmates brawl 2500u away!")
end)

Test({
	id = "R11-ORGANIC-COMBAT-HANDOFF",
	name = "R11 Forensics: Organic lane pusher yields <=0.55 the instant live 4v2 combat starts nearby so Pos 1 snaps into ATTACK instead of idling in PUSH",
	source = "R11 / push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1640, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 14500, level = 15, loc = Vector(5900, -320, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT, recentHeroDmg = 0.8 },
			{ pid = 1, pos = 2, nw = 14000, level = 15, loc = Vector(5620, -350, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 2, pos = 3, nw = 11500, level = 14, loc = Vector(5740, -420, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 3, pos = 4, nw = 7500,  level = 12, loc = Vector(5500, -480, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 4, pos = 5, nw = 7000,  level = 12, loc = Vector(-2000, -2000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12500, level = 15, loc = Vector(6040, 220, 128) },
			{ pid = 6, pos = 2, nw = 12000, level = 15, loc = Vector(2400, 2000, 128) },
			{ pid = 7, pos = 3, nw = 11000, level = 15, loc = Vector(5800, -50, 128) },
			{ pid = 8, pos = 4, nw = 7000,  level = 12, loc = Vector(2500, 2100, 128) },
			{ pid = 9, pos = 5, nw = 6500,  level = 12, loc = Vector(2600, 2200, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6200, 100, 128) } },
	})
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	local desBot = PushDesire.GetPushDesire(w.allies[1], LANE_BOT)
	AssertLe(desBot, 0.56, string.format("Organic pusher in live 4v2 brawl must hand off <=0.55 to ATTACK (got %.2f)", desBot))
end)

Test({
	id = "R11-POS1-CORE-FARM-AND-FOG-T2",
	name = "R11 Forensics: Unfinished Pos 1 far from outer tower is NOT dragged off farm by BuildPushSquad, and even squad does NOT blind-push fog-covered T2 via local_outnumber",
	source = "R11 / tracker_combat.lua & organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1050, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 5200, level = 9,  loc = Vector(4500, -5500, 128) },
			{ pid = 1, pos = 2, nw = 7200, level = 11, loc = Vector(1200, 1100, 128) },
			{ pid = 2, pos = 3, nw = 6800, level = 10, loc = Vector(1300, 1200, 128) },
			{ pid = 3, pos = 4, nw = 4400, level = 9,  loc = Vector(1100, 1050, 128) },
			{ pid = 4, pos = 5, nw = 4200, level = 9,  loc = Vector(1150, 1000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5600, level = 9,  alive = false, respawnRemaining = 36 },
			{ pid = 6, pos = 2, nw = 6800, level = 11, alive = false, respawnRemaining = 34 },
			{ pid = 7, pos = 3, nw = 6200, level = 10, loc = Vector(2500, 2100, 128) },
			{ pid = 8, pos = 4, nw = 4100, level = 8,  loc = Vector(2550, 2150, 128) },
			{ pid = 9, pos = 5, nw = 3900, level = 8,  loc = Vector(2600, 2200, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	local sq = w.Strategy.BuildPushSquad(LANE_MID, 2, w.MAP.towers[TEAM_DIRE][TOWER_MID_2], false)
	AssertTrue(sq ~= nil, "4 nearby allies beating 3 surviving enemies at Mid T2 should form a push squad")
	AssertFalse(sq[0] == true, "Unfinished Pos 1 (5.2k NW) 6800u away in Bot must NOT be dragged off farm into 17m Mid T2 push")

	-- Even-NW squad at Bot T2 with 4 enemies unconfirmed in fog must NOT trigger blind local_outnumber T2 push!
	local wFog = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1380, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 7400, level = 11, loc = Vector(5900, -500, 128) },
			{ pid = 1, pos = 2, nw = 8800, level = 13, loc = Vector(5800, -600, 128) },
			{ pid = 2, pos = 3, nw = 7600, level = 12, loc = Vector(5850, -550, 128) },
			{ pid = 3, pos = 4, nw = 4800, level = 10, loc = Vector(2000, -4500, 128) },
			{ pid = 4, pos = 5, nw = 4900, level = 10, loc = Vector(5750, -650, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7000, level = 11, loc = Vector(5900, 300, 128),  lastSeenAgo = 15.0, visible = false },
			{ pid = 6, pos = 2, nw = 8900, level = 13, loc = Vector(3000, -500, 128), lastSeenAgo = 18.0, visible = false },
			{ pid = 7, pos = 3, nw = 7500, level = 12, loc = Vector(5800, 100, 128),  lastSeenAgo = 14.0, visible = false },
			{ pid = 8, pos = 4, nw = 5000, level = 10, loc = Vector(5950, 200, 128),  lastSeenAgo = 12.0, visible = false },
			{ pid = 9, pos = 5, nw = 4600, level = 9,  loc = Vector(500, 5800, 128),  lastSeenAgo = 2.0,  visible = true },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6100, -100, 128) } },
	})
	local orgBot = wFog.Strategy.EvaluateOrganicLanePush(wFog.allies[3], LANE_BOT)
	AssertFalse(orgBot.allow, "Even-NW 4-man at standing enemy T2 with 4 enemies in fog must NOT blindly push via local_outnumber")
end)

Test({
	id = "R11-ROSHAN-TANKSWAP",
	name = "R11 Forensics: Realistic 24m 5-man squad passes Roshan killability via multi-fighter tank-swap while weak 15m squad still safely fails",
	source = "R11 / roshan.lua",
}, function()
	local w24 = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1440,
		allies = {
			{ pid = 0, pos = 1, nw = 9500, level = 13, maxHp = 1550, atkDmg = 165, spa = 0.58, armor = 16 },
			{ pid = 1, pos = 2, nw = 9600, level = 14, maxHp = 1750, atkDmg = 170, spa = 0.78, armor = 12 },
			{ pid = 2, pos = 3, nw = 8200, level = 13, maxHp = 2200, atkDmg = 125, spa = 1.02, armor = 19, atkRange = 150 },
			{ pid = 3, pos = 4, nw = 5300, level = 11, maxHp = 1300, atkDmg = 75,  spa = 1.25, armor = 7 },
			{ pid = 4, pos = 5, nw = 5400, level = 12, maxHp = 1350, atkDmg = 74,  spa = 1.30, armor = 8 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9000, level = 13 },
			{ pid = 6, pos = 2, nw = 9200, level = 14 },
			{ pid = 7, pos = 3, nw = 8000, level = 13 },
			{ pid = 8, pos = 4, nw = 5200, level = 11 },
			{ pid = 9, pos = 5, nw = 5000, level = 11 },
		},
	})
	w24.Strategy.UpdateTracker()
	local eval24 = w24.Strategy.EvaluateRoshanSquadCanKill(w24.allies, 1440, false, false)
	AssertTrue(eval24.canKill and eval24.killSec <= 54.0,
		string.format("Realistic 24m 5-man squad must pass Roshan feasibility (got canKill=%s reason=%s sec=%.1f)", tostring(eval24.canKill), tostring(eval24.reason), eval24.killSec or -1))

	local w15 = BuildWorld({
		myTeam = TEAM_RADIANT, time = 900,
		allies = {
			{ pid = 0, pos = 1, nw = 4100, level = 8,  maxHp = 1100, atkDmg = 95,  spa = 0.90, armor = 9 },
			{ pid = 1, pos = 2, nw = 5200, level = 10, maxHp = 1250, atkDmg = 120, spa = 0.92, armor = 8 },
			{ pid = 2, pos = 3, nw = 5000, level = 9,  maxHp = 1500, atkDmg = 92,  spa = 1.15, armor = 12 },
			{ pid = 3, pos = 4, nw = 2900, level = 7,  maxHp = 950,  atkDmg = 60,  spa = 1.35, armor = 4 },
			{ pid = 4, pos = 5, nw = 2900, level = 7,  maxHp = 900,  atkDmg = 58,  spa = 1.40, armor = 5 },
		},
	})
	local eval15 = w15.Strategy.EvaluateRoshanSquadCanKill(w15.allies, 900, false, false)
	AssertFalse(eval15.canKill, "Weak 15m Lv7-10 squad must still safely fail Roshan feasibility")
end)

Test({
	id = "R11-TORMENTOR-MIDGAME",
	name = "R11 Forensics: Farmed 24m 5-man squad passes Tormentor simulation with 0 peel-offs while weak 15m squad safely fails",
	source = "R11 / tormentor_sim.lua",
}, function()
	local w24 = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1440,
		allies = {
			{ pid = 0, pos = 1, nw = 12500, level = 15, maxHp = 1750, atkDmg = 225, spa = 0.50 },
			{ pid = 1, pos = 2, nw = 11500, level = 15, maxHp = 1850, atkDmg = 195, spa = 0.65 },
			{ pid = 2, pos = 3, nw = 9500,  level = 14, maxHp = 2350, atkDmg = 140, spa = 0.95 },
			{ pid = 3, pos = 4, nw = 6000,  level = 12, maxHp = 1400, atkDmg = 80,  spa = 1.25 },
			{ pid = 4, pos = 5, nw = 5800,  level = 12, maxHp = 1450, atkDmg = 78,  spa = 1.30 },
		},
	})
	local sim24 = w24.Strategy.SimulateTormentorFight(w24.allies, nil, true, 1440, false, false, 1.0)
	AssertTrue(sim24.canKill and sim24.peeledCount == 0,
		string.format("Farmed 24m 5-man squad must cleanly beat Tormentor (got canKill=%s reason=%s sec=%.1f peeled=%d)", tostring(sim24.canKill), tostring(sim24.reason), sim24.killSec or -1, sim24.peeledCount or -1))

	local w15 = BuildWorld({
		myTeam = TEAM_RADIANT, time = 900,
		allies = {
			{ pid = 0, pos = 1, nw = 4100, level = 8,  maxHp = 1100, atkDmg = 95,  spa = 0.90 },
			{ pid = 1, pos = 2, nw = 5200, level = 10, maxHp = 1250, atkDmg = 120, spa = 0.92 },
			{ pid = 2, pos = 3, nw = 5000, level = 9,  maxHp = 1500, atkDmg = 92,  spa = 1.15 },
			{ pid = 3, pos = 4, nw = 2900, level = 7,  maxHp = 950,  atkDmg = 60,  spa = 1.35 },
			{ pid = 4, pos = 5, nw = 2900, level = 7,  maxHp = 900,  atkDmg = 58,  spa = 1.40 },
		},
	})
	local sim15 = w15.Strategy.SimulateTormentorFight(w15.allies, nil, true, 900, false, false, 1.0)
	AssertFalse(sim15.canKill, "Weak 15m Lv7-10 squad must safely fail Tormentor feasibility")
end)
