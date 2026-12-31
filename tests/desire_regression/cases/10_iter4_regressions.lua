-- ============================================================================
-- Suite 10: Iteration Round 4 Structural Regressions (100% Neutral)
-- Locks root-cause fixes discovered via MIR1 R3 37m 10s-resolution forensics:
--   * R4-DEFEND-HG-SPREAD: 5 defenders staging on T3 high ground fan out across flanks instead of clumping inside 250u
--   * R4-DEFEND-OUTER-SPREAD: Clumped ranged defenders at T2 spread laterally when facing incoming enemy heroes
--   * R4-HUNT-DEEP-T2-BEHIND-GUARD: Behind team refuses deep enemy-T2 dive into healthy target with fog backup; even 4v1 isolated dive stays allowed
--   * R4-TOWER-TARGET-LOWHP-PEEL: 38% HP hero targeted by alive enemy T2 without tanking margin peels immediately (>=0.96)
-- ============================================================================

Test({
	id = "R4-DEFEND-HG-SPREAD",
	name = "R4 Forensics: 5 defenders holding T3 high ground spread into lateral flanks (>=450u core wing spread, >=300u support separation)",
	source = "R4 / defend/think.ts",
}, function()
	local locs = {}
	for idx = 1, 5 do
		local w = BuildWorld({
			myTeam = TEAM_RADIANT, time = 2130, activeBotIdx = idx,
			allies = {
				{ pid = 0, pos = 1, nw = 11600, hpPct = 1.0, atkRange = 450, loc = Vector(-4570, -4300, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
				{ pid = 1, pos = 2, nw = 12300, hpPct = 1.0, atkRange = 520, loc = Vector(-4620, -4310, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
				{ pid = 2, pos = 3, nw = 13200, hpPct = 1.0, atkRange = 150, loc = Vector(-4450, -4150, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
				{ pid = 3, pos = 4, nw = 7600,  hpPct = 1.0, atkRange = 600, loc = Vector(-4540, -4050, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
				{ pid = 4, pos = 5, nw = 5700,  hpPct = 1.0, atkRange = 600, loc = Vector(-4700, -4360, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			},
			enemies = {
				{ pid = 5, pos = 1, nw = 13900, loc = Vector(-3200, -2800, 128) },
				{ pid = 6, pos = 2, nw = 15200, loc = Vector(-3300, -2900, 128) },
				{ pid = 7, pos = 3, nw = 13700, loc = Vector(-3400, -3050, 128) },
				{ pid = 8, pos = 4, nw = 12900, loc = Vector(-3350, -2950, 128) },
				{ pid = 9, pos = 5, nw = 9400,  loc = Vector(-3250, -2850, 128) },
			},
			deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
		})
		local defendThink = require("bots/FunLib/defend/think")
		local bot = w.allies[idx]
		bot._actions = {}
		defendThink.DefendThink(bot, LANE_MID)
		local lastAct = bot._actions[#bot._actions]
		AssertTrue(lastAct ~= nil and lastAct.loc ~= nil,
			string.format("Defender pos %d must issue a positioned formation move on T3 HG", idx))
		locs[idx] = lastAct.loc
	end
	local coreSpread = GetUnitToLocationDistance({ GetLocation = function() return locs[1] end }, locs[2])
	local supSpread = GetUnitToLocationDistance({ GetLocation = function() return locs[4] end }, locs[5])
	local frontToSup = GetUnitToLocationDistance({ GetLocation = function() return locs[3] end }, locs[4])
	AssertGt(coreSpread, 450, string.format("Pos 1 and Pos 2 HG flanks must spread >450u apart (got %.0fu)", coreSpread))
	AssertGt(supSpread, 550, string.format("Pos 4 and Pos 5 HG flanks must spread >550u apart (got %.0fu)", supSpread))
	AssertGt(frontToSup, 300, string.format("Backline support must separate >300u from frontline melee on HG (got %.0fu)", frontToSup))
end)

Test({
	id = "R4-DEFEND-OUTER-SPREAD",
	name = "R4 Forensics: Ranged defenders clumped inside 250u during outer T2 defense spread laterally before stacking AoE stun",
	source = "R4 / defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1580, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 7700, hpPct = 1.0, atkRange = 450, loc = Vector(-6200, -100, 128), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 1, pos = 2, nw = 8500, hpPct = 1.0, atkRange = 520, loc = Vector(-6220, -140, 128), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 2, pos = 3, nw = 9800, hpPct = 1.0, atkRange = 150, loc = Vector(-6180, -80, 128),  activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 3, pos = 4, nw = 6000, hpPct = 1.0, atkRange = 600, loc = Vector(-6210, -160, 128), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 4, pos = 5, nw = 4200, hpPct = 1.0, atkRange = 600, loc = Vector(-6240, -180, 128), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8100, loc = Vector(-6150, 720, 128) },
			{ pid = 6, pos = 2, nw = 9500, loc = Vector(-6200, 760, 128) },
			{ pid = 7, pos = 3, nw = 7700, loc = Vector(-6100, 680, 128) },
			{ pid = 8, pos = 4, nw = 7100, loc = Vector(-6250, 790, 128) },
			{ pid = 9, pos = 5, nw = 6300, loc = Vector(-6180, 820, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true } },
	})
	local defendThink = require("bots/FunLib/defend/think")
	local bot = w.allies[1]
	bot._actions = {}
	defendThink.DefendThink(bot, LANE_TOP)
	local lastAct = bot._actions[#bot._actions]
	AssertTrue(lastAct ~= nil and lastAct.kind == "move" and lastAct.loc ~= nil,
		"Clumped ranged core on outer T2 defense must step laterally into spread formation instead of stacking inside 250u")
	local stepDist = GetUnitToLocationDistance(bot, lastAct.loc)
	AssertGt(stepDist, 250, string.format("Lateral spread move must shift >250u off the stacked pile (got %.0fu)", stepDist))
end)

Test({
	id = "R4-HUNT-DEEP-T2-BEHIND-GUARD",
	name = "R4 Forensics: Behind squad refuses diving healthy target at surviving enemy T2 with fog backup; even 4v1 isolated dive stays allowed",
	source = "R4 / invade_routes.lua & gank_squad.lua",
}, function()
	local wBehind = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2050,
		allies = {
			{ pid = 0, pos = 1, nw = 11500, hpPct = 1.0, loc = Vector(3500, -5500, 128) },
			{ pid = 1, pos = 2, nw = 12200, hpPct = 1.0, loc = Vector(2100, 1700, 128) },
			{ pid = 2, pos = 3, nw = 13000, hpPct = 0.85, loc = Vector(2600, 2000, 128) },
			{ pid = 3, pos = 4, nw = 7600,  hpPct = 1.0, loc = Vector(2200, 1750, 128) },
			{ pid = 4, pos = 5, nw = 5700,  hpPct = 1.0, loc = Vector(2300, 1800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14000, hpPct = 1.0, loc = Vector(600, -4500, 128) },
			{ pid = 6, pos = 2, nw = 14500, hpPct = 1.0, loc = Vector(3300, 2700, 128), visible = false, lastSeenAgo = 15.0 },
			{ pid = 7, pos = 3, nw = 13200, hpPct = 0.85, loc = Vector(2750, 2250, 128) },
			{ pid = 8, pos = 4, nw = 12500, hpPct = 1.0, loc = Vector(5800, -4700, 128) },
			{ pid = 9, pos = 5, nw = 8800,  hpPct = 1.0, loc = Vector(3700, 2200, 128), visible = false, lastSeenAgo = 12.0 },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	local squadBehind = { wBehind.allies[2], wBehind.allies[3], wBehind.allies[4], wBehind.allies[5] }
	local allowBehindDive = wBehind.Strategy.CanSquadDiveEnemyTower(squadBehind, wBehind.enemies[3], Vector(2750, 2250, 128))
	AssertFalse(allowBehindDive, "Behind 4-man squad must NOT dive an 85% HP target beside surviving enemy Mid T2 with fog backups")

	-- Contrast: even-economy 4-man squad vs isolated 40% HP target at T2 while all 4 other enemies are confirmed >=4500u away
	local wIsol = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2050,
		allies = {
			{ pid = 0, pos = 1, nw = 14500, hpPct = 0.90, loc = Vector(2300, 1900, 128) },
			{ pid = 1, pos = 2, nw = 14000, hpPct = 0.90, loc = Vector(2250, 1850, 128) },
			{ pid = 2, pos = 3, nw = 13000, hpPct = 0.85, loc = Vector(2400, 1950, 128) },
			{ pid = 3, pos = 4, nw = 8500,  hpPct = 0.90, loc = Vector(2200, 1800, 128) },
			{ pid = 4, pos = 5, nw = 7500,  hpPct = 0.90, loc = Vector(-5000, -4500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14000, hpPct = 1.0, loc = Vector(-5500, 4800, 128), lastSeenAgo = 1.0 },
			{ pid = 6, pos = 2, nw = 13500, hpPct = 1.0, loc = Vector(-5300, 4600, 128), lastSeenAgo = 1.0 },
			{ pid = 7, pos = 3, nw = 12000, hpPct = 0.40, loc = Vector(2750, 2250, 128), lastSeenAgo = 0.5 },
			{ pid = 8, pos = 4, nw = 9000,  hpPct = 1.0, loc = Vector(-5200, 4700, 128), lastSeenAgo = 1.0 },
			{ pid = 9, pos = 5, nw = 8000,  hpPct = 1.0, loc = Vector(-5100, 4500, 128), lastSeenAgo = 1.0 },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	local squadIsol = { wIsol.allies[1], wIsol.allies[2], wIsol.allies[3], wIsol.allies[4] }
	local allowIsolDive = wIsol.Strategy.CanSquadDiveEnemyTower(squadIsol, wIsol.enemies[3], Vector(2750, 2250, 128))
	AssertTrue(allowIsolDive, "Even-NW 4v1 squad catching an isolated 40% HP target with all 4 enemy teammates far away must still allow diving T2")
end)

Test({
	id = "R4-TOWER-TARGET-LOWHP-PEEL",
	name = "R4 Forensics: 38% HP hero actively targeted by surviving enemy T2 without tanking margin peels with RETREAT >=0.96",
	source = "R4 / retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1070, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 4400, hpPct = 0.38, maxHp = 1050, armor = 5, loc = Vector(6250, 290, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 5600, hpPct = 0.67, loc = Vector(5840, 0, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 2, pos = 3, nw = 6500, hpPct = 0.49, loc = Vector(6190, 260, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 3, pos = 4, nw = 4400, hpPct = 1.00, loc = Vector(-6400, -6200, 128) },
			{ pid = 4, pos = 5, nw = 3200, hpPct = 1.00, loc = Vector(-1500, -2700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 4500, loc = Vector(5900, 3000, 128) },
			{ pid = 6, pos = 2, nw = 5700, loc = Vector(4300, 2100, 128) },
			{ pid = 7, pos = 3, nw = 4900, loc = Vector(4100, 1600, 128) },
			{ pid = 8, pos = 4, nw = 4200, loc = Vector(4200, 2150, 128) },
			{ pid = 9, pos = 5, nw = 3600, loc = Vector(5920, 3250, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
	})
	local direBotT2 = GetTower(TEAM_DIRE, TOWER_BOT_2)
	direBotT2._attackTarget = w.allies[1]
	local rDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertGe(rDes, 0.96, string.format("38%% HP hero actively targeted by alive enemy T2 must peel immediately (got %.2f)", rDes))
end)
