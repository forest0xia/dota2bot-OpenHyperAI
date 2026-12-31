-- ============================================================================
-- Suite 05: Combat (native_attack), Retreat, Laning, Evasion & Team Roam
-- Neutral Lineup-Agnostic Authoritative Regression Suite
-- Covers: I-1, I-9, I-11 | Pitfall #22 | C-03, C-10, C-12
-- ============================================================================

-- 1. C-03 Resolved: Nearby healthy core (1100u) joins converging 4v4 fight (never lets 3v4 happen next to them!)
Test({
	id = "C03-JOIN",
	name = "C-03 / R24: Healthy Pos 1 standing 1100u from 3 allies fighting 4 enemies (4v4 converging) yields FARM & rallies ATK",
	source = "R24 farm_desire.lua & native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 11500, hpPct = 1.0,  loc = Vector(-2000, -1400, 128) },
			{ pid = 1, pos = 2, nw = 10500, hpPct = 0.85, loc = Vector(-1050, -1050, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 2, pos = 3, nw = 9000,  hpPct = 0.85, loc = Vector(-950, -950, 128),   activeMode = BOT_MODE_ATTACK },
			{ pid = 3, pos = 4, nw = 5500,  hpPct = 0.85, loc = Vector(-1100, -1100, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 4, pos = 5, nw = 5000,  hpPct = 0.85, loc = Vector(-4500, -4500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 15500, loc = Vector(-850, -850, 128) },
			{ pid = 6, pos = 2, nw = 14500, loc = Vector(-800, -900, 128) },
			{ pid = 7, pos = 3, nw = 12000, loc = Vector(-900, -800, 128) },
			{ pid = 8, pos = 4, nw = 7500,  loc = Vector(-780, -820, 128) },
			{ pid = 9, pos = 5, nw = 6500,  loc = Vector(4000, 4000, 128) },
		},
	})
	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	local atkDes = NativeAttack.GetDesire(w.allies[1], NativeAttack.CreateState())
	local farmDes = w.loadMode("mode_farm_generic.lua").GetDesire()
	AssertTrue(atkDes > farmDes and atkDes >= 0.70,
		string.format("100%% HP Pos 1 1100u from 4v4 fight must rally ATK (atk=%.2f vs farm=%.2f)", atkDes, farmDes))
end)

-- 2. C-10: Laning Core CS vs 1v2 Dive & Critical Low-HP Retreat
Test({
	id = "C10-A",
	name = "C-10: Lv3 Pos 1 alone vs 2 full-HP enemies caps ATK <=0.58 (below LANE 0.84)",
	source = "R19 native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 210, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, nw = 1400, level = 3, hpPct = 0.85, loc = Vector(4700, -5900, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, nw = 1500, level = 4, loc = Vector(-500, -500, 128) },
			{ pid = 2, pos = 3, lane = LANE_TOP, nw = 1300, level = 3, loc = Vector(-6000, 2200, 128) },
			{ pid = 3, pos = 4, lane = LANE_TOP, nw = 900,  level = 2, loc = Vector(-6050, 2100, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, nw = 900,  level = 2, loc = Vector(1800, -5500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 1400, level = 3, loc = Vector(-5900, 2400, 128) },
			{ pid = 6, pos = 2, nw = 1500, level = 4, loc = Vector(-400, -400, 128) },
			{ pid = 7, pos = 3, nw = 1300, level = 3, hpPct = 0.80, loc = Vector(5000, -5700, 128) },
			{ pid = 8, pos = 4, nw = 900,  level = 2, hpPct = 0.85, loc = Vector(5100, -5650, 128) },
			{ pid = 9, pos = 5, nw = 900,  level = 2, loc = Vector(-5800, 2500, 128) },
		},
	})
	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	AssertLe(NativeAttack.GetDesire(w.allies[1], NativeAttack.CreateState()), 0.59, "Lv3 solo Pos 1 vs 2 must cap ATK <=0.58")
end)

Test({
	id = "C10-B",
	name = "C-10: Mid laner at 24% HP with no healing sustain MUST retreat (>=0.78)",
	source = "R22/R23 retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 360, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, nw = 2400, level = 5, loc = Vector(4700, -5900, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, nw = 2500, level = 6, hpPct = 0.24, mpPct = 0.25, loc = Vector(-1400, -1300, 128) },
			{ pid = 2, pos = 3, lane = LANE_TOP, nw = 2200, level = 5, loc = Vector(-6000, 2200, 128) },
			{ pid = 3, pos = 4, lane = LANE_TOP, nw = 1500, level = 4, loc = Vector(-6050, 2100, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, nw = 1400, level = 4, loc = Vector(4600, -5950, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 2400, level = 5, loc = Vector(-5900, 2400, 128) },
			{ pid = 6, pos = 2, nw = 2700, level = 6, canBeSeen = false, lastSeenAgo = 4, loc = Vector(-800, -700, 128) },
			{ pid = 7, pos = 3, nw = 2200, level = 5, loc = Vector(5000, -5700, 128) },
			{ pid = 8, pos = 4, nw = 1500, level = 4, loc = Vector(5100, -5650, 128) },
			{ pid = 9, pos = 5, nw = 1400, level = 4, loc = Vector(-5800, 2500, 128) },
		},
	})
	AssertGe(w.loadMode("mode_retreat_generic.lua").GetDesire(), 0.78, "24% HP Mid laner with no sustain must recall >=0.78")
end)

Test({
	id = "C10-C",
	name = "C-10: Support at 10% HP under own T1 MUST recall (>=0.80)",
	source = "R23 retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 300, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, nw = 2000, level = 4, loc = Vector(4800, -5950, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, nw = 2200, level = 5, loc = Vector(-1000, -900, 128) },
			{ pid = 2, pos = 3, lane = LANE_TOP, nw = 1800, level = 4, loc = Vector(-6000, 2200, 128) },
			{ pid = 3, pos = 4, lane = LANE_TOP, nw = 1200, level = 3, loc = Vector(-6050, 2100, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, nw = 1200, level = 3, hpPct = 0.10, loc = Vector(4900, -6100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 2000, level = 4, loc = Vector(-5900, 2400, 128) },
			{ pid = 6, pos = 2, nw = 2200, level = 5, loc = Vector(-700, -600, 128) },
			{ pid = 7, pos = 3, nw = 1900, level = 4, canBeSeen = false, lastSeenAgo = 3, loc = Vector(5300, -5500, 128) },
			{ pid = 8, pos = 4, nw = 1300, level = 3, canBeSeen = false, lastSeenAgo = 3, loc = Vector(5400, -5450, 128) },
			{ pid = 9, pos = 5, nw = 1200, level = 3, loc = Vector(-5800, 2500, 128) },
		},
	})
	AssertGe(w.loadMode("mode_retreat_generic.lua").GetDesire(), 0.80, "10% HP Pos 5 under Bot T1 must recall >=0.80")
end)

-- 3. R22 Post-Laning Support Half-Court Clamp, C-12 EVAD Cap, & ROAM Suicide Guard
Test({
	id = "LANE-01",
	name = "R22 Post-Laning Support Half-Court Clamp: Idle Pos 5 in LANE(0.01) shadows own-half core instead of crossing river solo",
	source = "R22 native_laning.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, nw = 11000, loc = Vector(-1200, -4400, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, nw = 10500, loc = Vector(-3400, -2600, 128) },
			{ pid = 2, pos = 3, lane = LANE_TOP, nw = 9000,  loc = Vector(-5500, -800, 128) },
			{ pid = 3, pos = 4, lane = LANE_TOP, nw = 5500,  loc = Vector(-5600, -900, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, nw = 5000,  loc = Vector(1000, -5500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12000, canBeSeen = false, lastSeenAgo = 15, loc = Vector(3000, 2000, 128) },
			{ pid = 6, pos = 2, nw = 11500, canBeSeen = false, lastSeenAgo = 15, loc = Vector(3100, 2100, 128) },
			{ pid = 7, pos = 3, nw = 10000, canBeSeen = false, lastSeenAgo = 15, loc = Vector(3200, 1800, 128) },
			{ pid = 8, pos = 4, nw = 6500,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(3300, 1700, 128) },
			{ pid = 9, pos = 5, nw = 6000,  canBeSeen = false, lastSeenAgo = 15, loc = Vector(3400, 1600, 128) },
		},
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6200, 200, 128) } },
	})
	local NativeLaning = require(GetScriptDirectory() .. '/FunLib/laning/native_laning')
	w.allies[5]._actions = {}
	NativeLaning.Think(w.allies[5], NativeLaning.CreateState())
	local movedLoc = nil
	for _, a in ipairs(w.allies[5]._actions) do
		if a.kind == "move" or a.kind == "attack_move" then movedLoc = a.loc; break end
	end
	AssertTrue(movedLoc ~= nil, "Idle post-laning Pos 5 should issue a safe own-half move")
	AssertFalse(w.Strategy.GetLocationControlInfo(movedLoc).isEnemySide, "Idle Pos 5 must not walk solo across river")
end)

Test({
	id = "C12-EVAD",
	name = "C-12: Winning 5v4 clash caps EVAD below ATK(0.95)",
	source = "mode_evasive_maneuvers_generic.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 15000, hpPct = 0.90, loc = Vector(-500, -500, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 1, pos = 2, nw = 14000, hpPct = 0.90, loc = Vector(-450, -450, 128) },
			{ pid = 2, pos = 3, nw = 11500, hpPct = 0.90, loc = Vector(-400, -400, 128) },
			{ pid = 3, pos = 4, nw = 7500,  hpPct = 0.90, loc = Vector(-550, -550, 128) },
			{ pid = 4, pos = 5, nw = 7000,  hpPct = 0.90, loc = Vector(-600, -600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11000, loc = Vector(-200, -200, 128) },
			{ pid = 6, pos = 2, nw = 11000, loc = Vector(-180, -220, 128) },
			{ pid = 7, pos = 3, nw = 9500,  loc = Vector(-220, -180, 128) },
			{ pid = 8, pos = 4, nw = 6000,  loc = Vector(-240, -240, 128) },
			{ pid = 9, pos = 5, nw = 5500,  alive = false, respawnRemaining = 35 },
		},
		linearProjectiles = {
			{ location = Vector(-300, -300, 128), velocity = Vector(-900, -900, 0), radius = 275, playerid = 6 },
		},
	})
	AssertLt(w.loadMode("mode_evasive_maneuvers_generic.lua").GetDesire(), 0.95, "EVAD must stay below ATK(0.95)")
end)

Test({
	id = "ROAM-01",
	name = "R19 team_roam Suicide Guard: Solo Pos 5 facing 4 enemies does NOT charge via ohaInvasionUntil",
	source = "R15/R19 team_roam/desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1500, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, loc = Vector(-5000, -4500, 128) },
			{ pid = 1, pos = 2, nw = 10500, loc = Vector(-5100, -4600, 128) },
			{ pid = 2, pos = 3, nw = 9000,  loc = Vector(-5200, -4700, 128) },
			{ pid = 3, pos = 4, nw = 5500,  loc = Vector(-5300, -4800, 128) },
			{ pid = 4, pos = 5, nw = 5000,  loc = Vector(0, 0, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, loc = Vector(500, 400, 128) },
			{ pid = 6, pos = 2, nw = 12500, loc = Vector(550, 450, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(600, 350, 128) },
			{ pid = 8, pos = 4, nw = 6500,  loc = Vector(450, 500, 128) },
			{ pid = 9, pos = 5, nw = 6000,  loc = Vector(4500, 4500, 128) },
		},
	})
	w.allies[5].ohaInvasionUntil = GameTime() + 10
	w.allies[5].ohaInvasionLoc = Vector(500, 400, 128)
	AssertLe(w.loadMode("mode_team_roam_generic.lua").GetDesire(), 0.25, "Solo Pos 5 facing 4 enemies must not charge")
end)
