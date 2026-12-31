-- ============================================================================
-- Suite 16: Iteration Round 10 Structural Regressions (100% Neutral, Zero Desire Hacks)
-- Locks root-cause fixes from MIR1 R9 10s forensics + architectural corrections:
--   * R10-HELP-ALLY-LOW-HP-GUARD:
--       Low-HP (<42%) post-push heroes walking home do NOT trigger ConsiderHelpWhenCoreIsTargeted
--       or ConsiderHelpAlly; healthy (>=80%) support nearby DOES help (verifies GetClosestCore fix!).
--   * R10-HG-UNIFIED-ACTION-LOCK-AND-CREEP-PULL:
--       (A) Unified engine action boundary blocks ANY out-of-range spell, move, or low-ground creep chase
--           from walking a High-Ground defender down the ramp into sieging enemies, while allowing in-range
--           spells cast FROM High Ground!
--       (B) Melee High-Ground defender pulls ramp-edge creeps onto High Ground via creep aggro without stepping down-ramp!
--   * R10-INSTANT-FIGHT-ONSET-TP-AND-LOCKDOWN:
--       (A) The VERY INSTANT a fight begins outside our T3 (even before damage kills an ally!), J.GetTeamFightLocation
--           triggers immediately AND our distant threat-lane core TPs in right away (landing cleanly inside HG!)
--       (B) Even right after a frontline/support dies soaking enemy first-wave spells, full-HP core still TPs to clean up!
--       (C) Sole respawned survivor inside HG while 4 teammates are dead and 5 enemies patrol outside base does NOT walk out 1v5!
-- ============================================================================

Test({
	id = "R10-HELP-ALLY-LOW-HP-GUARD",
	name = "R10 Forensics: Low-HP (<42%) heroes walking home do NOT trigger ConsiderHelpWhenCoreIsTargeted / ConsiderHelpAlly; healthy support DOES help",
	source = "R10 / team_roam/help_ally.lua & geometry.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1585, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 8800, hpPct = 0.35, loc = Vector(-1650, -3670, 128) },
			{ pid = 1, pos = 2, nw = 9000, hpPct = 0.96, loc = Vector(-7900, -870, 128) },
			{ pid = 2, pos = 3, nw = 8800, hpPct = 0.28, loc = Vector(-2150, -3500, 128) },
			{ pid = 3, pos = 4, nw = 5900, hpPct = 0.95, loc = Vector(-1800, -3600, 128) },
			{ pid = 4, pos = 5, nw = 4500, hpPct = 0.85, loc = Vector(-1500, -3750, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500, loc = Vector(5500, -3500, 128) },
			{ pid = 6, pos = 2, nw = 9800, loc = Vector(1200, 3200, 128) },
			{ pid = 7, pos = 3, nw = 8500, loc = Vector(800, 2800, 128) },
			{ pid = 8, pos = 4, nw = 6800, loc = Vector(-1200, -3450, 128) },
			{ pid = 9, pos = 5, nw = 6000, loc = Vector(500, -4600, 128) },
		},
	})
	w.enemies[4]._attackTarget = w.allies[1]
	w.allies[1]._recentHeroDmg = 0.5
	local HelpAlly = require(GetScriptDirectory() .. '/FunLib/team_roam/help_ally')
	local _, shouldHelpCoreLow = HelpAlly.ConsiderHelpWhenCoreIsTargeted(w.allies[3])
	local _, shouldHelpAllyLow = HelpAlly.ConsiderHelpAlly(w.allies[3])
	AssertFalse(shouldHelpCoreLow, "28% HP battered hero must NOT trigger ConsiderHelpWhenCoreIsTargeted to turn back into enemy")
	AssertFalse(shouldHelpAllyLow, "28% HP battered hero must NOT trigger ConsiderHelpAlly to turn back into enemy")

	w.setActiveBot(w.allies[4])
	local _, shouldHelpCoreHealthy = HelpAlly.ConsiderHelpWhenCoreIsTargeted(w.allies[4])
	AssertTrue(shouldHelpCoreHealthy, "95% HP healthy support nearby in favorable fight SHOULD trigger ConsiderHelpWhenCoreIsTargeted")
end)

Test({
	id = "R10-HG-UNIFIED-ACTION-LOCK-AND-CREEP-PULL",
	name = "R10 Architecture: Unified HG action boundary blocks out-of-range spells/moves/creeps off HG ramp while allowing in-range HG casts and melee creep-aggro pull",
	source = "R10 / aba_global_overrides.lua & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1805, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 9800,  hpPct = 1.0, loc = Vector(-5150, -4500, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID, activeDesire = 0.96 },
			{ pid = 1, pos = 2, nw = 10500, alive = false, loc = Vector(-6800, -6200, 384) },
			{ pid = 2, pos = 3, nw = 9200,  hpPct = 1.0, atkRange = 150, loc = Vector(-4950, -4450, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID, activeDesire = 0.96 },
			{ pid = 3, pos = 4, nw = 6400,  hpPct = 1.0, loc = Vector(-5100, -4600, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID, activeDesire = 0.96 },
			{ pid = 4, pos = 5, nw = 4900,  hpPct = 1.0, loc = Vector(-5070, -4480, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID, activeDesire = 0.96 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, loc = Vector(-3400, -3050, 128) },
			{ pid = 6, pos = 2, nw = 12700, loc = Vector(-3500, -3100, 128) },
			{ pid = 7, pos = 3, nw = 9700,  loc = Vector(-3950, -3500, 128) }, -- ~1380u away on low ground!
			{ pid = 8, pos = 4, nw = 9900,  loc = Vector(-3600, -3150, 128) },
			{ pid = 9, pos = 5, nw = 8900,  loc = Vector(-3550, -3200, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
		laneCreeps = {
			{ team = TEAM_DIRE, loc = Vector(-4200, -3700, 128), hpPct = 0.9 }, -- low-ground creep ~1060u away
		},
	})
	-- Real terrain height function: Radiant Mid T3 is at 1725u from Ancient -> base HG plateau <=1950u is 384, down-ramp is 128!
	require(GetScriptDirectory() .. '/FunLib/aba_global_overrides')
	WORLD.heightFn = function(l)
		if l == nil then return 128 end
		local anc = w.MAP.ancient[TEAM_RADIANT]
		local d = math.sqrt((l.x - anc.x)^2 + (l.y - anc.y)^2)
		return (d <= 1950) and 384 or 128
	end
	local bot = w.allies[3]
	local lowEnemy = w.enemies[3]

	-- Part A: Engine action boundary blocks out-of-range spell (600u range vs 1380u low-ground enemy) AND low-ground move!
	local shortSpell = {
		IsNull = function() return false end,
		IsHidden = function() return false end,
		GetName = function() return "test_short_cast" end,
		GetCastRange = function() return 600 end,
	}
	bot._actions = {}
	bot:ActionQueue_UseAbilityOnEntity(shortSpell, lowEnemy)
	bot:Action_MoveToLocation(Vector(-4200, -3700, 128))
	AssertEq(#bot._actions, 0,
		"Unified HG action boundary MUST block out-of-range spells and low-ground moves that would walk a defender down the ramp")

	-- Long-range spell castable FROM High Ground (1500u range >= 1380u dist) IS allowed without moving off HG!
	local longSpell = {
		IsNull = function() return false end,
		IsHidden = function() return false end,
		GetName = function() return "test_long_cast" end,
		GetCastRange = function() return 1500 end,
	}
	bot:Action_UseAbilityOnEntity(longSpell, lowEnemy)
	AssertEq(#bot._actions, 1,
		"Spells castable FROM High Ground without stepping down the ramp MUST remain allowed")

	-- Part B: DefendThink does NOT walk down-ramp to chase the 1060u low-ground creep;
	-- when creeps reach 500u ramp edge, melee defender triggers creep-aggro pull (single-frame hero click -> step back HG)!
	bot._actions = {}
	local defMode = w.loadMode("mode_defend_tower_mid_generic.lua")
	defMode.GetDesire()
	defMode.Think()
	local chasedLowCreep = false
	for _, act in ipairs(bot._actions or {}) do
		if act.kind == "attack" then chasedLowCreep = true end
	end
	AssertFalse(chasedLowCreep, "Melee defender on Mid T3 HG must NOT walk down-ramp to attack low-ground creeps")

	-- Move enemy creep right to the 420u ramp edge -> melee defender issues creep-aggro pull!
	WORLD.laneCreeps[1]._loc = Vector(-4650, -4180, 128)
	bot._actions = {}
	defMode.Think()
	AssertTrue(bot._hgPullAt ~= nil and bot._hgPullBackUntil ~= nil,
		"Melee defender on HG with ramp-edge creeps within 500u should trigger creep-aggro pull to drag creeps onto HG")
end)

Test({
	id = "R10-INSTANT-FIGHT-ONSET-TP-AND-LOCKDOWN",
	name = "R10 Forensics: Fight onset right outside T3 triggers IMMEDIATE threat-lane core TP (including post-sacrifice cleanup), while 1v5 base lockdown blocks solo walk-out",
	source = "R10 / modes_items.lua, tp_scroll.lua & behind_safe_farm.lua",
}, function()
	-- Part A: Fight JUST started (T+0s) 1890u outside our Mid T3 (frontline actively engaged by 5 enemies, nobody dead yet!)
	-- Distant Pos 1 core (10,000u away on Dire Bot) MUST detect fight onset & start TPing IMMEDIATELY (landing inside HG!)
	local wOnset = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1716, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 9900,  hpPct = 1.0, level = 15, tpCd = 0, loc = Vector(5170, -3775, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 10500, alive = false, respawnRemaining = 18, loc = Vector(-6920, -6152, 384) },
			{ pid = 2, pos = 3, nw = 9100,  hpPct = 0.92, level = 14, loc = Vector(-2817, -3634, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 3, pos = 4, nw = 6300,  hpPct = 0.98, level = 13, loc = Vector(-5200, -4500, 384), activeMode = BOT_MODE_DEFEND_TOWER_MID },
			{ pid = 4, pos = 5, nw = 4800,  hpPct = 1.00, level = 12, loc = Vector(-3400, -4200, 128), activeMode = BOT_MODE_DEFEND_TOWER_MID },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9600,  level = 15, loc = Vector(-2808, -2800, 128) },
			{ pid = 6, pos = 2, nw = 11350, level = 15, loc = Vector(-2848, -2900, 128) },
			{ pid = 7, pos = 3, nw = 9040,  level = 14, loc = Vector(-3094, -3292, 128) },
			{ pid = 8, pos = 4, nw = 9050,  level = 16, loc = Vector(-3069, -3086, 128) },
			{ pid = 9, pos = 5, nw = 8200,  level = 14, loc = Vector(-3009, -3037, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	-- Enemy frontline JUST started attacking our Pos 3 (T+0.0s, BEFORE any lethal damage or death!)
	wOnset.enemies[3]._attackTarget = wOnset.allies[3]
	local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
	local tfLoc = J.GetTeamFightLocation(wOnset.allies[1])
	AssertTrue(tfLoc ~= nil, "J.GetTeamFightLocation must detect fight onset on TICK 1 when enemy engages frontline")

	local tpDes, tpLoc = wOnset.evalDefendTp(wOnset.allies[1])
	AssertGe(tpDes or 0, 0.70,
		string.format("Distant threat-lane Pos 1 core must start TPing IMMEDIATELY at fight onset (got desire=%.2f)", tpDes or 0))
	AssertTrue(tpLoc ~= nil and tpLoc.x < -4000,
		string.format("Immediate onset TP must land at our Mid T3 / base interior (got %s)", tpLoc and string.format("%.0f,%.0f", tpLoc.x, tpLoc.y) or "nil"))

	-- Part B: Right after frontline dies soaking first-wave enemy spells (4s ago), healthy core STILL TPs in to clean up!
	wOnset.allies[3]._alive = false
	wOnset.State.wasAlive[2] = false
	wOnset.State.deathTime[2] = WORLD.time - 3.0
	wOnset.State.lastTrackerUpdate = -999
	wOnset.enemies[3]._loc = Vector(-4200, -3800, 128)
	wOnset.enemies[1]._loc = Vector(-4050, -3650, 128)
	wOnset.enemies[2]._loc = Vector(-4100, -3700, 128)
	wOnset.enemies[4]._loc = Vector(-4250, -3850, 128)
	wOnset.enemies[5]._loc = Vector(-4150, -3750, 128)
	wOnset.allies[4]._recentHeroDmg = 0.5
	wOnset.allies[5]._loc = Vector(-4950, -4550, 384)
	wOnset.allies[5]._recentHeroDmg = 0.5
	local tpDesPost, tpLocPost = wOnset.evalDefendTp(wOnset.allies[1])
	AssertGe(tpDesPost or 0, 0.70,
		string.format("Healthy Pos 1 core must still TP in to clean up right after frontline soaked enemy spells (got desire=%.2f)", tpDesPost or 0))
	AssertTrue(tpLocPost ~= nil and tpLocPost.x < -4000, "Post-sacrifice cleanup TP must target Mid T3 / HG")

	-- Part C: Sole respawned survivor inside HG while 4 teammates are dead and 5 enemies patrol outside base -> blocked from walking out 1v5!
	local wSolo = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1750, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 9900,  alive = false, respawnRemaining = 35, loc = Vector(-6920, -6152, 384) },
			{ pid = 1, pos = 2, nw = 10500, hpPct = 1.0,   loc = Vector(-6171, -4291, 384) },
			{ pid = 2, pos = 3, nw = 9100,  alive = false, respawnRemaining = 25, loc = Vector(-6920, -6152, 384) },
			{ pid = 3, pos = 4, nw = 6300,  alive = false, respawnRemaining = 35, loc = Vector(-6920, -6152, 384) },
			{ pid = 4, pos = 5, nw = 4800,  alive = false, respawnRemaining = 35, loc = Vector(-6920, -6152, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10500, loc = Vector(-4200, -3828, 128) },
			{ pid = 6, pos = 2, nw = 12300, loc = Vector(-4144, -3599, 128) },
			{ pid = 7, pos = 3, nw = 9470,  loc = Vector(-4158, -3739, 128) },
			{ pid = 8, pos = 4, nw = 9460,  loc = Vector(-4297, -4126, 128) },
			{ pid = 9, pos = 5, nw = 8680,  loc = Vector(-4261, -3995, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local outerTopT2 = Vector(-6458, -1437, 128)
	AssertTrue(wSolo.Strategy.IsBaseLockdownBlocked(wSolo.allies[2], outerTopT2),
		"Sole respawned survivor inside HG must be locked down from walking out 1v5 to outer Top T2 while 5 enemies patrol outside base")
	AssertFalse(wSolo.Strategy.IsLaneLocationSafeToFarm(LANE_TOP, outerTopT2),
		"Outer Top T2 lane wave must NOT be marked safe to farm during 1v5 base lockdown")
end)
