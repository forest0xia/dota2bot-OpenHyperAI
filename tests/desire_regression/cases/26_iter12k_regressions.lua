-- ============================================================================
-- Suite 26: Round 12K Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Trailing team (<-1.5k) with only 1 enemy support dead refuses blind
--      Tier-2 push into 4 full-HP enemies + standing T2 tower
--   2) Post-laning critically low-HP (<30%) core without camp sustain standing
--      near base yields neutral camp FARM (<=0.10) and refills via RETREAT
--      (>=0.70) instead of stalling 3 minutes at 23% HP in own jungle
--   3) Retreating hero standing inside an active directional line hazard
--      sidesteps perpendicularly out of the line instead of running down the
--      entire hazard axis toward Fountain
-- ============================================================================

Test({
	id = "R12K-BEHIND-SINGLE-SUPPORT-NO-T2-PUSH",
	name = "R12K Forensics: Trailing team (-2.4k) with only 1 support dead refuses Tier-2 push into 4 alive enemies, while 2+ dead with live lead is allowed",
	source = "R12K / tracker_combat.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 33 * 60, activeBotIdx = 2,
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
		allies = {
			{ pid = 0, pos = 1, nw = 10150, level = 15, hpPct = 1.0, loc = Vector(3500, -2350, 128) },
			{ pid = 1, pos = 2, nw = 11000, level = 17, hpPct = 1.0, loc = Vector(2150, -2870, 128) },
			{ pid = 2, pos = 3, nw = 9500,  level = 17, hpPct = 0.95, loc = Vector(2570, -3300, 128) },
			{ pid = 3, pos = 4, nw = 6600,  level = 14, hpPct = 1.0, loc = Vector(500,  -1570, 128) },
			{ pid = 4, pos = 5, nw = 7600,  level = 17, hpPct = 1.0, loc = Vector(4600, -3800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500,  level = 16, loc = Vector(5500, -1600, 128) },
			{ pid = 6, pos = 2, nw = 9750,  level = 17, loc = Vector(-4700, 4250, 128) },
			{ pid = 7, pos = 3, nw = 11570, level = 17, loc = Vector(-4770, 4170, 128) },
			{ pid = 8, pos = 4, nw = 9960,  level = 17, loc = Vector(4450,  3760, 128) },
			{ pid = 9, pos = 5, nw = 6620,  level = 16, alive = false, respawnRemaining = 45 },
		},
	})
	-- Total Ally NW = 44,850 vs Enemy NW = 47,400 (-2,550 -> also test -1,900!)
	w.enemies[3]._nw = 10900
	w.State.lastTrackerUpdate = -100
	w.Strategy.UpdateTracker()
	local sqBehind = w.Strategy.BuildPushSquad(LANE_BOT, 2, w.MAP.towers[TEAM_DIRE][TOWER_BOT_2], false)
	AssertTrue(sqBehind == nil,
		"Team trailing -1.9k with only 1 support dead must NOT launch a Tier-2 push into 4 alive enemies + standing T2")

	-- Also reject -0.8k team with 1 support dead when live lead over (enemyLiveNW + towerNW) < +2500
	w.enemies[3]._nw = 9800
	w.State.lastTrackerUpdate = -100
	w.Strategy.UpdateTracker()
	local sqThin = w.Strategy.BuildPushSquad(LANE_BOT, 2, w.MAP.towers[TEAM_DIRE][TOWER_BOT_2], false)
	AssertTrue(sqThin == nil,
		"Slightly trailing team (-0.8k) with only 1 support dead and thin live margin must NOT launch a Tier-2 push")

	-- Killing a 2nd enemy core gives clear live NW advantage -> Tier-2 punish push IS allowed!
	w.enemies[1]._alive = false
	w.enemies[1]._respawnRemaining = 55
	w.State.lastTrackerUpdate = -100
	w.Strategy.UpdateTracker()
	local sqTwoDead = w.Strategy.BuildPushSquad(LANE_BOT, 2, w.MAP.towers[TEAM_DIRE][TOWER_BOT_2], false)
	AssertTrue(sqTwoDead ~= nil,
		"Team with 2 dead enemies including a core and decisive live advantage must still form a Tier-2 punish squad")
end)

Test({
	id = "R12K-LOW-HP-NO-SUSTAIN-JUNGLE-REFILL",
	name = "R12K Forensics: Post-laning 24% HP non-sustain core near base yields neutral camp FARM and refills via RETREAT",
	source = "R12K / farm_desire.lua & retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 12 * 60 + 20, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 3200, level = 7, maxHp = 1000, hpPct = 0.24, loc = Vector(-4200, -5800, 128) },
			{ pid = 1, pos = 2, nw = 4400, level = 9, loc = Vector(-1500, -1400, 128) },
			{ pid = 2, pos = 3, nw = 3600, level = 8, loc = Vector(-5900, 3200, 128) },
			{ pid = 3, pos = 4, nw = 2400, level = 6, loc = Vector(-5600, 2900, 128) },
			{ pid = 4, pos = 5, nw = 2200, level = 6, loc = Vector(1800, -5800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 4200, level = 8, loc = Vector(2000, 4800, 128) },
			{ pid = 6, pos = 2, nw = 5000, level = 9, loc = Vector(1500, 1400, 128) },
			{ pid = 7, pos = 3, nw = 3800, level = 8, loc = Vector(5500, -3200, 128) },
			{ pid = 8, pos = 4, nw = 2600, level = 6, loc = Vector(5200, -3500, 128) },
			{ pid = 9, pos = 5, nw = 2400, level = 6, loc = Vector(1800, 5000, 128) },
		},
		laneFrontLoc = {
			[TEAM_RADIANT] = {
				[LANE_TOP] = Vector(-6100, 4800, 128),
				[LANE_MID] = Vector(200, 200, 128),
				[LANE_BOT] = Vector(5800, -4500, 128),
			},
		},
	})
	local farmDes = w.loadMode("mode_farm_generic.lua").GetDesire()
	local retDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertGt(retDes, farmDes,
		string.format("24%% HP non-sustain core 2600u from Fountain must retreat to refill (RET=%.2f > FARM=%.2f)", retDes, farmDes))
	AssertGe(retDes, 0.70,
		string.format("Near-base 24%% HP non-sustain core must score >=0.70 refill retreat (got %.2f)", retDes))
end)

Test({
	id = "R12K-RETREAT-PERPENDICULAR-HAZARD-SIDESTEP",
	name = "R12K Forensics: Retreating hero inside a directional line hazard along Mid lane sidesteps perpendicularly instead of walking straight down the hazard",
	source = "R12K / retreat_think.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 25 * 60 + 40, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 13, loc = Vector(-1800, -4400, 128) },
			{ pid = 1, pos = 2, nw = 8300, level = 13, hpPct = 0.52, activeMode = BOT_MODE_RETREAT, activeModeDesire = 0.95, loc = Vector(-2400, -2400, 128) },
			{ pid = 2, pos = 3, nw = 8200, level = 14, loc = Vector(-2100, -1800, 128) },
			{ pid = 3, pos = 4, nw = 5100, level = 12, loc = Vector(-2500, -2200, 128) },
			{ pid = 4, pos = 5, nw = 5200, level = 12, loc = Vector(-400, -6100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8200, level = 12, loc = Vector(1200, 4200, 128) },
			{ pid = 6, pos = 2, nw = 9200, level = 14, loc = Vector(900, 4000, 128) },
			{ pid = 7, pos = 3, nw = 8100, level = 12, loc = Vector(-4500, 600, 128) },
			{ pid = 8, pos = 4, nw = 6000, level = 11, loc = Vector(-1850, -1850, 128) },
			{ pid = 9, pos = 5, nw = 4800, level = 10, loc = Vector(-1950, -1950, 128) },
		},
	})
	-- Inject an active line hazard running straight SW along the Mid-lane diagonal (-1850,-1850 -> Fountain)
	local RetreatThink = require(GetScriptDirectory() .. '/FunLib/retreat/retreat_think')
	local sidePt = Vector(-2050, -2750, 128)
	local origSideFn = w.Strategy.GetLineHazardSidestepLocation
	w.Strategy.GetLineHazardSidestepLocation = function(u)
		if u == w.allies[2] then return sidePt end
		return nil
	end
	w.allies[2]._actions = {}
	RetreatThink.Think(w.allies[2], {})
	w.Strategy.GetLineHazardSidestepLocation = origSideFn

	local act = w.allies[2]._actions[#w.allies[2]._actions]
	AssertTrue(act ~= nil and act.kind == "move" and act.loc ~= nil,
		"Retreating hero inside active line hazard must issue an immediate move order")
	AssertLe(w.J.GetDistance(act.loc, sidePt), 10,
		"Retreat Think must move to the perpendicular hazard sidestep point instead of running straight down the hazard axis")
end)
