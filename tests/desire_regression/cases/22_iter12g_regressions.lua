-- ============================================================================
-- Suite 22: Round 12G Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Active BOT_MODE_FARM yields cleanly to self-stacking at :51..:55 (breaks *1.10 lock)
--   2) Laning support pulls trigger at 0.44+ safe equilibrium & native_laning yields cleanly;
--      offlane side large camp pull is not blocked by enemies merely standing in lane (~1100u)
--   3) Mid-game supports proactively wake at :41.5+ to stack nearby Triangle Ancient camps
--   4) Pre-game opening rune march begins by -20s so all 5 arrive BEFORE the 0:00 horn
--   5) First-objective hard-lock yields when a lone en-route hero is ambushed mid-map
--   6) Core ALREADY standing on own High Ground during a 5-man T3 siege is NEVER pulled
--      off High Ground into an opposite-lane counter-push
-- ============================================================================

Test({
	id = "R12G-FARM-YIELDS-TO-SELF-STACK",
	name = "R12G Forensics: Farming core near live Ancient camp at :51.5 triggers self-stack and BOT_MODE_FARM yields cleanly",
	source = "R12G / aba_stack_pull.lua & farm_desire.lua",
}, function()
	local ancientLoc = Vector(-5024.0, -96.0, 256.0)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 18 * 60 + 52.0, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10500, level = 14, hpPct = 0.92, mpPct = 0.70, atkRange = 330, activeMode = BOT_MODE_FARM, activeModeDesire = 0.84, loc = Vector(-4860, -120, 256) },
			{ pid = 1, pos = 2, nw = 9800,  level = 14, hpPct = 0.95, loc = Vector(800, -4800, 128) },
			{ pid = 2, pos = 3, nw = 8200,  level = 13, hpPct = 0.95, loc = Vector(-2000, -2500, 128) },
			{ pid = 3, pos = 4, nw = 5500,  level = 11, hpPct = 0.95, loc = Vector(-2100, -2400, 128) },
			{ pid = 4, pos = 5, nw = 5000,  level = 11, hpPct = 0.95, loc = Vector(-2200, -2600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, level = 14, loc = Vector(4500, 4200, 128) },
			{ pid = 6, pos = 2, nw = 10500, level = 14, loc = Vector(4300, 4000, 128) },
			{ pid = 7, pos = 3, nw = 9000,  level = 13, loc = Vector(4100, 3900, 128) },
			{ pid = 8, pos = 4, nw = 6000,  level = 11, loc = Vector(4200, 4100, 128) },
			{ pid = 9, pos = 5, nw = 5500,  level = 11, loc = Vector(4400, 4050, 128) },
		},
		neutralCreeps = {
			{ loc = ancientLoc, hp = 1400, maxHp = 1800 },
			{ loc = Vector(-4980, -60, 256), hp = 950, maxHp = 1100 },
		},
	})
	local StackPull = require(GetScriptDirectory() .. '/FunLib/aba_stack_pull')
	local dStack, reason = StackPull.GetDesire(w.allies[1])
	AssertGe(dStack, 0.85,
		string.format("Core at Ancient camp at :52.0 must activate self-stack (got %.2f, reason=%s)", dStack, tostring(reason)))

	local farmMode = w.loadMode("mode_farm_generic.lua")
	local dFarm = farmMode.GetDesire()
	AssertLe(dFarm, 0.05,
		string.format("Active BOT_MODE_FARM must yield (<=0.05) during active self-stack window (got %.2f)", dFarm))
end)

Test({
	id = "R12G-LANING-PULL-TRIGGER-AND-HANDOFF",
	name = "R12G Forensics: Safelane Pos 5 pulls at 0.46 equilibrium with native_laning yielding; offlane Pos 4 pulls large camp with enemies 1100u away in lane",
	source = "R12G / aba_stack_pull.lua & native_laning.lua",
}, function()
	local smallCampLoc = Vector(3978.5, -5026.5, 136.0)
	local largeCampLoc = Vector(-4823.9, 3914.8, 179.7)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2 * 60 + 44.0, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, nw = 1100, level = 3, hpPct = 0.85, lane = LANE_BOT, loc = Vector(5800, -4500, 128) },
			{ pid = 1, pos = 2, nw = 1100, level = 3, hpPct = 0.90, lane = LANE_MID, loc = Vector(-500, -500, 128) },
			{ pid = 2, pos = 3, nw = 1000, level = 3, hpPct = 0.88, lane = LANE_TOP, loc = Vector(-6000, 4100, 128) },
			{ pid = 3, pos = 4, nw = 850,  level = 2, hpPct = 0.88, lane = LANE_TOP, loc = Vector(-5300, 3950, 128) },
			{ pid = 4, pos = 5, nw = 800,  level = 2, hpPct = 0.90, lane = LANE_BOT, loc = Vector(4550, -5200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 1100, level = 3, loc = Vector(-5950, 4350, 128) },
			{ pid = 6, pos = 2, nw = 1100, level = 3, loc = Vector(500, 500, 128) },
			{ pid = 7, pos = 3, nw = 1000, level = 3, loc = Vector(6050, -4000, 128) },
			{ pid = 8, pos = 4, nw = 850,  level = 2, loc = Vector(6100, -3900, 128) },
			{ pid = 9, pos = 5, nw = 800,  level = 2, loc = Vector(-6050, 4450, 128) },
		},
		neutralCreeps = {
			{ loc = smallCampLoc, hp = 400, maxHp = 400 },
			{ loc = largeCampLoc, hp = 950, maxHp = 950 },
		},
		laneFrontAmount = {
			[TEAM_RADIANT] = { [LANE_BOT] = 0.46, [LANE_TOP] = 0.50, [LANE_MID] = 0.50 },
		},
	})
	local StackPull = require(GetScriptDirectory() .. '/FunLib/aba_stack_pull')
	local NativeLaning = require(GetScriptDirectory() .. '/FunLib/laning/native_laning')

	local dPull5 = StackPull.GetDesire(w.allies[5])
	AssertGe(dPull5, 0.78,
		string.format("Safelane Pos 5 must trigger small-camp pull at frontAmt=0.46 (got %.2f)", dPull5))
	local dLane5 = NativeLaning.GetDesire(w.allies[5])
	AssertLe(dLane5, 0.05,
		string.format("native_laning must yield (<=0.05) when Pos 5 is executing a lane pull (got %.2f)", dLane5))

	local dPull4 = StackPull.GetDesire(w.allies[4])
	AssertGe(dPull4, 0.78,
		string.format("Offlane Pos 4 must trigger side large-camp pull when enemies are ~1100u away in lane (got %.2f)", dPull4))
end)

Test({
	id = "R12G-SUPPORT-MIDGAME-ANCIENT-STACK",
	name = "R12G Forensics: Mid-game support within 1500u of allied Triangle Ancient wakes at :43 to stack it",
	source = "R12G / aba_stack_pull.lua",
}, function()
	local ancientLoc = Vector(-5024.0, -96.0, 256.0)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 11 * 60 + 43.0, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, nw = 5500, level = 10, hpPct = 0.95, loc = Vector(-2000, -4800, 128) },
			{ pid = 1, pos = 2, nw = 5200, level = 10, hpPct = 0.95, loc = Vector(-1400, -1400, 128) },
			{ pid = 2, pos = 3, nw = 4400, level = 9,  hpPct = 0.95, loc = Vector(-5500, 2400, 128) },
			{ pid = 3, pos = 4, nw = 3200, level = 8,  hpPct = 0.95, loc = Vector(-5400, 2200, 128) },
			{ pid = 4, pos = 5, nw = 3000, level = 8,  hpPct = 0.95, loc = Vector(-3750, -650, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 10, loc = Vector(4500, 4000, 128) },
			{ pid = 6, pos = 2, nw = 5200, level = 10, loc = Vector(1800, 1800, 128) },
			{ pid = 7, pos = 3, nw = 4400, level = 9,  loc = Vector(5000, -1800, 128) },
			{ pid = 8, pos = 4, nw = 3200, level = 8,  loc = Vector(4800, -1600, 128) },
			{ pid = 9, pos = 5, nw = 3000, level = 8,  loc = Vector(4600, 3900, 128) },
		},
		neutralCreeps = {
			{ loc = ancientLoc, hp = 1500, maxHp = 1500 },
		},
	})
	local StackPull = require(GetScriptDirectory() .. '/FunLib/aba_stack_pull')
	local dStack, reason = StackPull.GetDesire(w.allies[5])
	AssertGe(dStack, 0.80,
		string.format("Mid-game Pos 5 within 1500u of allied Triangle Ancient at :43 must wake to stack (got %.2f, reason=%s)", dStack, tostring(reason)))
end)

Test({
	id = "R12G-OPENING-BOUNTY-EARLY-MARCH",
	name = "R12G Forensics: Pre-game bot moves directly to opening rune spot by -20s instead of stalling at T2 until -10s",
	source = "R12G / rune_think.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = -20.0, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, nw = 600, level = 1, lane = LANE_BOT, loc = Vector(-500, -5000, 128) },
			{ pid = 1, pos = 2, nw = 600, level = 1, lane = LANE_MID, loc = Vector(-2000, -1200, 128) },
			{ pid = 2, pos = 3, nw = 600, level = 1, lane = LANE_TOP, loc = Vector(-4200, 400, 128) },
			{ pid = 3, pos = 4, nw = 600, level = 1, lane = LANE_TOP, loc = Vector(-4300, 300, 128) },
			{ pid = 4, pos = 5, nw = 600, level = 1, lane = LANE_BOT, loc = Vector(-400, -4900, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 600, level = 1, loc = Vector(4000, 4000, 128) },
		},
	})
	local movedTo = nil
	w.allies[5].Action_MoveToLocation = function(_, loc) movedTo = loc end
	local RuneThink = require(GetScriptDirectory() .. '/FunLib/rune/rune_think')
	local rState = {
		activeSubMode = "rune", botPos = 5, botAssignedLane = LANE_BOT,
		botHP = 1.0, botMP = 1.0, fNextMovementTime = -100,
	}
	RuneThink.Think(w.allies[5], rState, {})
	local targetRuneLoc = GetRuneSpawnLocation(RUNE_BOUNTY_2)
	AssertTrue(movedTo ~= nil and w.J.GetDistance(movedTo, targetRuneLoc) <= 120,
		"At -20s pre-game, safelane Pos 5 must march directly onto opening jungle rune spot before 0:00 horn")
end)

Test({
	id = "R12G-TORMENTOR-ENROUTE-AMBUSH-YIELD",
	name = "R12G Forensics: Hard-locked side objective yields when a lone en-route hero is ambushed mid-map (>1800u from pit)",
	source = "R12G / tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 20 * 60 + 40, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 9500, level = 13, hpPct = 1.0, loc = Vector(5200, -6300, 128) },
			{ pid = 1, pos = 2, nw = 9200, level = 13, hpPct = 1.0, loc = Vector(5100, -6250, 128) },
			{ pid = 2, pos = 3, nw = 7200, level = 12, hpPct = 0.68, recentHeroDmg = 0.8, loc = Vector(225, -4711, 128) },
			{ pid = 3, pos = 4, nw = 5000, level = 10, hpPct = 1.0, loc = Vector(4900, -6100, 128) },
			{ pid = 4, pos = 5, nw = 4800, level = 10, hpPct = 1.0, loc = Vector(5000, -6200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8500, level = 12, loc = Vector(580, -4620, 128) },
			{ pid = 6, pos = 2, nw = 9600, level = 13, loc = Vector(-60, -4820, 128) },
			{ pid = 7, pos = 3, nw = 7800, level = 12, loc = Vector(-3800, 4900, 128) },
			{ pid = 8, pos = 4, nw = 5200, level = 10, loc = Vector(-3600, 4700, 128) },
			{ pid = 9, pos = 5, nw = 4800, level = 10, loc = Vector(5400, -2800, 128) },
		},
	})
	w.Strategy.EvaluateTormentorDecision(w.allies[1]) -- tick driver so lock evaluates cleanly
	local decAmbush = w.Strategy.EvaluateTormentorDecision(w.allies[3])
	AssertFalse(decAmbush.active == true,
		string.format("Lone hero ambushed 1v2 mid-map en route must yield hard-lock (got active=%s, desire=%.2f, phase=%s)",
			tostring(decAmbush.active), decAmbush.desire or 0, tostring(decAmbush.phase)))
end)

Test({
	id = "R12G-NO-OFF-HG-COUNTER-PUSH-PULL",
	name = "R12G Forensics: Core ALREADY standing on own High Ground during a 5-man T3 siege is NEVER pulled into opposite-lane counter-push",
	source = "R12G / organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 23 * 60 + 30, activeBotIdx = 1,
		deadTowers = {
			[TEAM_RADIANT] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true },
		},
		allies = {
			{ pid = 0, pos = 1, nw = 7200, level = 12, hpPct = 1.0, hasTp = true, tpCd = 0, loc = Vector(-4650, -5650, 256) },
			{ pid = 1, pos = 2, nw = 7800, level = 13, hpPct = 1.0, hasTp = true, tpCd = 0, loc = Vector(-4500, 2200, 128) },
			{ pid = 2, pos = 3, nw = 5500, level = 10, hpPct = 1.0, loc = Vector(-4400, -6100, 256) },
			{ pid = 3, pos = 4, nw = 4600, level = 11, hpPct = 1.0, loc = Vector(-3900, -5950, 256) },
			{ pid = 4, pos = 5, nw = 3800, level = 9,  hpPct = 1.0, loc = Vector(-4200, -5850, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8500, level = 12, loc = Vector(-2100, -5900, 128) },
			{ pid = 6, pos = 2, nw = 9500, level = 14, loc = Vector(-2200, -5850, 128) },
			{ pid = 7, pos = 3, nw = 9200, level = 13, loc = Vector(-2500, -5950, 128) },
			{ pid = 8, pos = 4, nw = 6600, level = 12, loc = Vector(-2400, -5880, 128) },
			{ pid = 9, pos = 5, nw = 5600, level = 10, loc = Vector(-2050, -5820, 128) },
		},
		laneFrontLoc = {
			[TEAM_RADIANT] = {
				[LANE_TOP] = Vector(-4200, 2600, 128),
				[LANE_MID] = Vector(-1200, -1200, 128),
				[LANE_BOT] = Vector(-2700, -6050, 128),
			},
		},
	})
	local resHgCore = w.Strategy.EvaluateOrganicLanePush(w.allies[1], LANE_MID)
	AssertFalse(resHgCore.allow == true,
		string.format("Core ALREADY standing on own HG during 5-man T3 siege must NOT be pulled into opposite-lane counter-push (got allow=%s, mode=%s)",
			tostring(resHgCore.allow), tostring(resHgCore.mode)))

	local resOutCore = w.Strategy.EvaluateOrganicLanePush(w.allies[2], LANE_TOP)
	AssertTrue(resOutCore.allow == true and resOutCore.mode == "counter_push",
		string.format("Outside TP-ready core (>6000u from HG) must still hold opposite threat-lane counter-push (got allow=%s, mode=%s)",
			tostring(resOutCore.allow), tostring(resOutCore.mode)))
end)
