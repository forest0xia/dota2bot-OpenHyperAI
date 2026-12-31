-- ============================================================================
-- Suite 12: Iteration Round 6 Structural Regressions (100% Neutral)
-- Locks root-cause fixes discovered via MIR1 R5b 36.1m 10s-resolution forensics:
--   * R6-HG-HEIGHT-RAMP-GUARD: Hero standing on Top T3 High Ground elevation NEVER walks down the ramp into low-ground 1v4 siege
--   * R6-T3-MARCH-NO-MID-ABANDON: When 5 enemies march down T2-less Top lane toward our T3, Pos 3/4/5 do NOT abandon T3 via Mid local_outnumber push and Top T3 defense stages early
-- ============================================================================

Test({
	id = "R6-HG-HEIGHT-RAMP-GUARD",
	name = "R6 Forensics: Defender on Top T3 high-ground elevation never walks down-ramp into 4 low-ground siegers despite <2550u from Ancient",
	source = "R6 / native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1970, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 11900, hpPct = 1.0, atkRange = 450, loc = Vector(-6520, -3520, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 1, pos = 2, nw = 12200, hpPct = 0.0, alive = false, loc = Vector(-6800, -6500, 128) },
			{ pid = 2, pos = 3, nw = 10000, hpPct = 1.0, loc = Vector(-6650, -3950, 128), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 3, pos = 4, nw = 6400,  hpPct = 0.0, alive = false, loc = Vector(-6800, -6500, 128) },
			{ pid = 4, pos = 5, nw = 6000,  hpPct = 0.0, alive = false, loc = Vector(-6800, -6500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13800, hpPct = 0.90, loc = Vector(-6420, -2780, 128) },
			{ pid = 6, pos = 2, nw = 11800, hpPct = 1.00, loc = Vector(-6480, -2720, 128) },
			{ pid = 7, pos = 3, nw = 10200, hpPct = 0.70, loc = Vector(-6500, -2850, 128) },
			{ pid = 8, pos = 4, nw = 10600, hpPct = 0.80, loc = Vector(-6400, -2800, 128) },
			{ pid = 9, pos = 5, nw = 9500,  hpPct = 1.00, loc = Vector(2000, 1500, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true } },
	})
	-- Radiant Top T3 plateau is y <= -3350 (elevation 384); ramp bottom & jungle outside is y > -3350 (elevation 128)
	WORLD.heightFn = function(loc)
		if loc ~= nil and loc.x <= -3600 and loc.y <= -3350 then return 384 end
		return 128
	end
	local bot = w.allies[1]
	bot._actions = {}
	local atk = w.loadMode("mode_attack_generic.lua")
	atk.GetDesire()
	atk.Think()
	local act = bot._actions[#bot._actions]
	AssertTrue(act ~= nil and act.loc ~= nil, "High-ground defender must issue a positioned action")
	AssertGe(GetHeightLevel(act.loc), 384,
		string.format("Top T3 defender must stay on High Ground elevation (384), NEVER walk down-ramp to y=%.0f (elev=%d)", act.loc.y, GetHeightLevel(act.loc)))
end)

Test({
	id = "R6-T3-MARCH-NO-MID-ABANDON",
	name = "R6 Forensics: When 5 enemies march down T2-less Top lane (3000u from T3), Pos 3/4/5 do NOT push Mid via local_outnumber and Top T3 defense activates early",
	source = "R6 / organic_macro.lua & tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1920, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 11800, tpCd = 0, loc = Vector(-2100, -1900, 128) },
			{ pid = 1, pos = 2, nw = 12000, tpCd = 0, loc = Vector(-400, -300, 128) },
			{ pid = 2, pos = 3, nw = 10000, tpCd = 0, loc = Vector(-650, -480, 128) },
			{ pid = 3, pos = 4, nw = 6400,  tpCd = 0, loc = Vector(-2400, -2050, 128) },
			{ pid = 4, pos = 5, nw = 6000,  tpCd = 0, loc = Vector(-560, -415, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13200, loc = Vector(-6250, -400, 128) },
			{ pid = 6, pos = 2, nw = 11000, loc = Vector(-6250, -520, 128) },
			{ pid = 7, pos = 3, nw = 9800,  loc = Vector(-6450, -1080, 128) },
			{ pid = 8, pos = 4, nw = 10300, loc = Vector(-6360, -830, 128) },
			{ pid = 9, pos = 5, nw = 9200,  loc = Vector(-6320, -650, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true } },
	})
	-- Pos 3 near Mid must NOT trigger local_outnumber Mid push while 5 enemies march on our T2-less Top T3!
	local p3Mid = w.Strategy.EvaluateOrganicLanePush(w.allies[3], LANE_MID)
	AssertFalse(p3Mid.allow, string.format("Pos 3 must NOT push Mid while 5 enemies march on T2-less Top T3 (got mode=%s)", tostring(p3Mid.mode)))

	-- Top T3 defense must already see the 5 marching enemies early (attackerCount >= 3) instead of returning no_heroes!
	local topT3 = GetTower(TEAM_RADIANT, TOWER_TOP_3)
	local defEval = w.Strategy.EvaluateTowerDefense(w.allies[3], LANE_TOP, topT3, 3)
	AssertGe(defEval.attackerCount, 3,
		string.format("Top T3 EvaluateTowerDefense must detect 5 enemies marching 3000u up our half of Top lane (got attackerCount=%d)", defEval.attackerCount))
end)
