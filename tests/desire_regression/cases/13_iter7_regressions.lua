-- ============================================================================
-- Suite 13: Iteration Round 7 Structural Regressions (100% Neutral)
-- Locks root-cause fixes discovered via MIR1 R6 33.9m 10s-resolution forensics:
--   * R7-HG-SAFE-DETOUR-APPROACH: Outside-base Bot defender returning to Mid T3 detours around 5 enemies blocking the direct Mid ramp instead of walking 1v5 into them
--   * R7-HG-HOLD-AT-FORMEDGE: Melee defender already within 190u of formEdge NEVER walks down-ramp to Action_AttackUnit a low-ground enemy 900u away
-- ============================================================================

Test({
	id = "R7-HG-SAFE-DETOUR-APPROACH",
	name = "R7 Forensics: Bot-lane defender returning to Mid T3 detours via safe Bot HG gate when 5 enemies block the direct Mid path",
	source = "R7 / defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1030, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 3800, hpPct = 0.65, atkRange = 450, loc = Vector(1200, -4500, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 1, pos = 2, nw = 4800, hpPct = 1.00, atkRange = 520, loc = Vector(-4800, -4400, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 2, pos = 3, nw = 4600, hpPct = 1.00, atkRange = 150, loc = Vector(-4700, -4300, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 3, pos = 4, nw = 3100, hpPct = 1.00, atkRange = 600, loc = Vector(-6000, 1200, 128) },
			{ pid = 4, pos = 5, nw = 3600, hpPct = 1.00, atkRange = 600, loc = Vector(3500, -2500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 4200, loc = Vector(-3400, -3100, 128) },
			{ pid = 6, pos = 2, nw = 6600, loc = Vector(-3500, -3200, 128) },
			{ pid = 7, pos = 3, nw = 5000, loc = Vector(-3600, -3300, 128) },
			{ pid = 8, pos = 4, nw = 5100, loc = Vector(-3450, -3150, 128) },
			{ pid = 9, pos = 5, nw = 4400, loc = Vector(-3550, -3250, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local defendThink = require("bots/FunLib/defend/think")
	local bot = w.allies[1]
	bot._actions = {}
	defendThink.DefendThink(bot, LANE_MID)
	local act = bot._actions[#bot._actions]
	AssertTrue(act ~= nil and act.loc ~= nil, "Outside-base defender must issue a safe rerouted movement toward base")
	-- Detour via Bot T3 gate (-3950, -6115 -> y < -5500) or Fountain, NOT straight toward Mid T3 (-4641, -4141) through (-3500, -3200)!
	AssertLt(act.loc.y, -5400,
		string.format("Bot-lane defender must detour via safe Bot HG gate / Fountain (y < -5400) instead of walking through 5 enemies at Mid (got y=%.0f)", act.loc.y))
end)

Test({
	id = "R7-HG-HOLD-AT-FORMEDGE",
	name = "R7 Forensics: Melee defender already standing inside 190u of formEdge NEVER walks down-ramp to attack a low-ground enemy 900u away",
	source = "R7 / defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1110, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 4200, hpPct = 1.00, atkRange = 450, loc = Vector(-4800, -4700, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 1, pos = 2, nw = 4900, hpPct = 1.00, atkRange = 520, loc = Vector(-5000, -4200, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 2, pos = 3, nw = 4600, hpPct = 1.00, atkRange = 150, loc = Vector(-4900, -4450, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 3, pos = 4, nw = 3500, hpPct = 1.00, atkRange = 600, loc = Vector(-5200, -4300, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 4, pos = 5, nw = 3800, hpPct = 1.00, atkRange = 600, loc = Vector(-5100, -4800, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 4900, loc = Vector(-3750, -3400, 128) },
			{ pid = 6, pos = 2, nw = 7400, loc = Vector(-3850, -3500, 128) },
			{ pid = 7, pos = 3, nw = 5500, loc = Vector(-3900, -3550, 128) },
			{ pid = 8, pos = 4, nw = 5800, loc = Vector(-3800, -3450, 128) },
			{ pid = 9, pos = 5, nw = 5000, loc = Vector(-3700, -3350, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	WORLD.heightFn = function(loc)
		if loc ~= nil and (loc.x + loc.y) <= -8500 then return 384 end
		return 128
	end
	local defendThink = require("bots/FunLib/defend/think")
	local bot = w.allies[3]
	bot._actions = {}
	defendThink.DefendThink(bot, LANE_MID)
	local act = bot._actions[#bot._actions]
	AssertTrue(act == nil or act.kind ~= "attack",
		string.format("Melee defender standing on Mid HG must NOT issue Action_AttackUnit down-ramp against low-ground enemies (got kind=%s)", act and tostring(act.kind) or "nil"))
end)
