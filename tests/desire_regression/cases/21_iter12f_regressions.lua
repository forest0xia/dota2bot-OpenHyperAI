-- ============================================================================
-- Suite 21: Round 12F Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Residual low-desire RETREAT (0.01..0.32) NEVER deadlocks BOT_MODE_FARM;
--      healthy threat-free heroes return 0.0 retreat desire instead of ghost 0.01!
--   2) FarmThink camp transitions respect behind-game half-court safety (never
--      crossing into enemy jungle via raw closest-camp fallback!)
--   3) Behind-game safe farm chains nearby safe camps inside own quadrant instead
--      of hiking 3500u back and forth for marginal extra enemy distance
--   4) Laning Pos 1 carry holds CS priority over chasing a 38% HP enemy (while
--      supports still yield laning to punish!)
--   5) Active BOT_MODE_FARM is never hijacked by team-roam creep-sniping
--   6) High-EHP frontline tank target penalty cleanly switches focus onto squishy
--      adjacent enemy; HG pullback passes colon self to ActionQueue_MoveToLocation
-- ============================================================================

Test({
	id = "R12F-FARM-NO-RESIDUAL-RETREAT-DEADLOCK",
	name = "R12F Forensics: Residual low-desire RETREAT (0.02/0.32) at 100% HP must NOT deadlock FARM, and threat-free healthy hero returns 0.0 retreat desire",
	source = "R12F / farm_desire.lua & retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2200, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 14000, level = 18, hpPct = 1.0, mpPct = 0.85, activeMode = BOT_MODE_RETREAT, activeModeDesire = 0.02, loc = Vector(800, -6100, 128) },
			{ pid = 1, pos = 2, nw = 13500, level = 18, hpPct = 1.0, mpPct = 0.90, loc = Vector(-5200, -600, 128) },
			{ pid = 2, pos = 3, nw = 11000, level = 16, hpPct = 1.0, mpPct = 0.90, loc = Vector(-5400, -200, 128) },
			{ pid = 3, pos = 4, nw = 7500,  level = 15, hpPct = 1.0, mpPct = 0.90, loc = Vector(-5500, -300, 128) },
			{ pid = 4, pos = 5, nw = 7000,  level = 15, hpPct = 1.0, mpPct = 0.90, loc = Vector(-5300, -400, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 17500, level = 20, loc = Vector(5200, 4800, 128) },
			{ pid = 6, pos = 2, nw = 17000, level = 20, loc = Vector(5100, 4700, 128) },
			{ pid = 7, pos = 3, nw = 14000, level = 18, loc = Vector(4900, 4600, 128) },
			{ pid = 8, pos = 4, nw = 9500,  level = 16, loc = Vector(5000, 4900, 128) },
			{ pid = 9, pos = 5, nw = 9000,  level = 16, loc = Vector(5300, 4850, 128) },
		},
		laneFrontLoc = {
			[TEAM_RADIANT] = {
				[LANE_TOP] = Vector(-4800, 2600, 128),
				[LANE_MID] = Vector(-1500, -1500, 128),
				[LANE_BOT] = Vector(1400, -6100, 128),
			},
		},
	})
	-- 1) Residual RETREAT(0.02) and RETREAT(0.32) must NEVER block FARM!
	local farmMode = w.loadMode("mode_farm_generic.lua")
	local dFarm02 = farmMode.GetDesire()
	AssertGe(dFarm02, 0.65,
		string.format("100%% HP carry stuck in residual RETREAT(0.02) must still emit >=0.65 FARM desire (got %.2f)", dFarm02))

	w.allies[1]._activeModeDesire = 0.32
	local dFarm32 = farmMode.GetDesire()
	AssertGe(dFarm32, 0.65,
		string.format("100%% HP carry in low RETREAT(0.32) must still emit >=0.65 FARM desire (got %.2f)", dFarm32))

	-- 2) Genuine urgent RETREAT(0.85) still yields FARM cleanly!
	w.allies[1]._activeModeDesire = 0.85
	local dFarm85 = farmMode.GetDesire()
	AssertLe(dFarm85, 0.05,
		string.format("Urgent RETREAT(0.85) must still pause FARM cleanly (got %.2f)", dFarm85))

	-- 3) Healthy threat-free hero returns 0.0 retreat desire (zero ghost RET(0.01)!)
	w.allies[1]._activeMode = BOT_MODE_FARM
	w.allies[1]._activeModeDesire = 0.76
	local retreatMode = w.loadMode("mode_retreat_generic.lua")
	local dRet = retreatMode.GetDesire()
	AssertLe(dRet, 0.001,
		string.format("100%% HP hero with 0 nearby threats must return 0.0 retreat desire (got %.3f)", dRet))
end)

Test({
	id = "R12F-FARM-THINK-RESPECTS-BEHIND-HALFCOURT",
	name = "R12F Forensics: Behind-game Pos 1 camp transition in FarmThink stays strictly on our half (never crosses river via raw closest camp)",
	source = "R12F / farm_think.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, level = 15, loc = Vector(1800, -3400, 128) },
			{ pid = 1, pos = 2, nw = 9500,  level = 15, loc = Vector(-4600, 800, 128) },
			{ pid = 2, pos = 3, nw = 8000,  level = 13, loc = Vector(-3000, -2500, 128) },
			{ pid = 3, pos = 4, nw = 5500,  level = 12, loc = Vector(-3100, -2400, 128) },
			{ pid = 4, pos = 5, nw = 5000,  level = 12, loc = Vector(-3200, -2600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14500, level = 17, loc = Vector(4800, 4200, 128) },
			{ pid = 6, pos = 2, nw = 14000, level = 17, loc = Vector(4600, 4000, 128) },
			{ pid = 7, pos = 3, nw = 11000, level = 15, loc = Vector(3500, 2600, 128) },
			{ pid = 8, pos = 4, nw = 7500,  level = 13, loc = Vector(3700, 2800, 128) },
			{ pid = 9, pos = 5, nw = 7000,  level = 13, loc = Vector(3600, 2700, 128) },
		},
	})
	-- Put one enemy-side camp closer (1100u) and one own-half camp at 2000u; FarmThink must pick our own half!
	local enemyCamp = { idx = 1, cattr = { team = TEAM_DIRE, type = "medium", location = Vector(2600, -1800, 128) } }
	local safeCamp  = { idx = 2, cattr = { team = TEAM_RADIANT, type = "medium", location = Vector(400, -4800, 128) } }
	w.J.Role['availableCampTable'] = { enemyCamp, safeCamp }
	local FarmThink = require(GetScriptDirectory() .. '/FunLib/farm/farm_think')
	local fState = {
		botName = w.allies[1]:GetUnitName(),
		sec = 20, preferedCamp = nil, availableCamp = w.J.Role['availableCampTable'],
		hLaneCreepList = {}, farmTargetKind = "camp", targetLane = nil,
		farmState = 0, runMode = false, runTime = 0, shouldRunTime = 0,
	}
	FarmThink.Think(w.allies[1], fState, {})
	AssertTrue(fState.preferedCamp ~= nil, "Behind Pos 1 must select a safe own-half camp")
	local info = w.Strategy.GetLocationControlInfo(fState.preferedCamp.cattr.location)
	AssertFalse(info.isEnemySide,
		"Behind Pos 1 in FarmThink must NEVER cross river to pick an enemy-side neutral camp")
end)

Test({
	id = "R12F-BEHIND-FARM-CHAINS-ADJACENT-CAMPS",
	name = "R12F Forensics: Behind Pos 1 chains adjacent safe camp (450u) over far camp (3600u) in same quadrant",
	source = "R12F / behind_safe_farm.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2200, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13000, level = 18, loc = Vector(-600, -4800, 128) },
			{ pid = 1, pos = 2, nw = 12500, level = 18, loc = Vector(-4600, 400, 128) },
			{ pid = 2, pos = 3, nw = 10000, level = 16, loc = Vector(-4000, 1200, 128) },
			{ pid = 3, pos = 4, nw = 7000,  level = 14, loc = Vector(-4100, 1100, 128) },
			{ pid = 4, pos = 5, nw = 6500,  level = 14, loc = Vector(-4200, 1000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 18000, level = 20, loc = Vector(3500, 2800, 128) },
			{ pid = 6, pos = 2, nw = 17500, level = 20, loc = Vector(3400, 2600, 128) },
			{ pid = 7, pos = 3, nw = 14000, level = 18, loc = Vector(3200, 2500, 128) },
			{ pid = 8, pos = 4, nw = 9500,  level = 16, loc = Vector(3300, 2700, 128) },
			{ pid = 9, pos = 5, nw = 9000,  level = 16, loc = Vector(3100, 2400, 128) },
		},
	})
	local nearSafe = { idx = 10, cattr = { team = TEAM_RADIANT, type = "medium", location = Vector(-180, -4900, 128) } }
	local farSafe  = { idx = 11, cattr = { team = TEAM_RADIANT, type = "medium", location = Vector(-3400, -7200, 128) } }
	local picked = w.Strategy.PickBestSafeNeutralCamp(w.allies[1], { farSafe, nearSafe })
	AssertTrue(picked == nearSafe,
		"Behind carry must chain the adjacent safe camp (450u) instead of hiking 3600u away for negligible extra enemy distance")
end)

Test({
	id = "R12F-LANING-CORE-NO-EARLY-CHASE-DROP",
	name = "R12F Forensics: Laning Pos 1 with immediate last-hit does NOT drop laning desire to 0.14 for a 38% HP offlaner",
	source = "R12F / native_laning.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 95, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 650, level = 2, hpPct = 0.85, atkRange = 330, atkDmg = 55, lane = LANE_BOT, loc = Vector(6000, -4200, 128) },
			{ pid = 1, pos = 2, nw = 650, level = 2, hpPct = 0.90, lane = LANE_MID, loc = Vector(-600, -600, 128) },
			{ pid = 2, pos = 3, nw = 650, level = 2, hpPct = 0.90, lane = LANE_TOP, loc = Vector(-6000, 3500, 128) },
			{ pid = 3, pos = 4, nw = 600, level = 2, hpPct = 0.90, lane = LANE_TOP, loc = Vector(-6100, 3300, 128) },
			{ pid = 4, pos = 5, nw = 600, level = 2, hpPct = 0.88, atkRange = 600, lane = LANE_BOT, loc = Vector(5850, -4350, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 650, level = 2, hpPct = 0.90, loc = Vector(-5800, 4200, 128) },
			{ pid = 6, pos = 2, nw = 650, level = 2, hpPct = 0.90, loc = Vector(600, 600, 128) },
			{ pid = 7, pos = 3, nw = 650, level = 2, hpPct = 0.38, loc = Vector(6150, -3750, 128) },
			{ pid = 8, pos = 4, nw = 600, level = 2, hpPct = 0.72, loc = Vector(6200, -3600, 128) },
			{ pid = 9, pos = 5, nw = 600, level = 2, hpPct = 0.90, loc = Vector(-5900, 4300, 128) },
		},
		laneCreeps = {
			{ team = TEAM_DIRE, loc = Vector(6080, -4020, 128), hp = 40, maxHp = 550 },
		},
	})
	local NativeLaning = require(GetScriptDirectory() .. '/FunLib/laning/native_laning')
	local dCore = NativeLaning.GetDesire(w.allies[1])
	AssertGe(dCore, 0.80,
		string.format("Pos 1 carry with an immediate 40-HP last-hit must hold >=0.80 laning desire vs a 38%% HP enemy (got %.2f)", dCore))

	local dSup = NativeLaning.GetDesire(w.allies[5])
	AssertLe(dSup, 0.20,
		string.format("Pos 5 support (yielding CS) must still drop laning desire to punish a 38%% HP enemy (got %.2f)", dSup))
end)

Test({
	id = "R12F-TEAM-ROAM-NO-FARM-CREEP-HIJACK",
	name = "R12F Forensics: Active BOT_MODE_FARM is never hijacked by team-roam creep-sniping",
	source = "R12F / team_roam/helpers.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2100, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 15000, level = 18, loc = Vector(1200, -5200, 128) },
			{ pid = 1, pos = 2, nw = 14500, level = 18, activeMode = BOT_MODE_FARM, activeModeDesire = 0.81, loc = Vector(-2800, -3400, 128) },
			{ pid = 2, pos = 3, nw = 11000, level = 16, loc = Vector(-4200, 1200, 128) },
			{ pid = 3, pos = 4, nw = 7500,  level = 14, loc = Vector(-4100, 1100, 128) },
			{ pid = 4, pos = 5, nw = 7000,  level = 14, loc = Vector(-4000, 1000, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 17000, level = 19, loc = Vector(4800, 4600, 128) },
		},
	})
	local Helpers = require(GetScriptDirectory() .. '/FunLib/team_roam/helpers')
	AssertFalse(Helpers.IsModeSuitToHitCreep(w.allies[2]),
		"Core actively in BOT_MODE_FARM must NOT be hijacked by team_roam creep-sniping")
end)

Test({
	id = "R12F-TANK-SWITCH-AND-HG-PULL-COLON",
	name = "R12F Forensics: High-EHP frontline tank gets heavy focus penalty when a squishy enemy stands nearby; HG pullback calls ActionQueue_MoveToLocation with self",
	source = "R12F / hazard_avoidance.lua & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1950, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13000, level = 17, loc = Vector(-1000, -1000, 128) },
			{ pid = 1, pos = 2, nw = 12500, level = 17, loc = Vector(-1100, -1050, 128) },
			{ pid = 2, pos = 3, nw = 11000, level = 16, atkRange = 150, loc = Vector(-4650, -6100, 384) },
			{ pid = 3, pos = 4, nw = 7000,  level = 14, loc = Vector(-1200, -950, 128) },
			{ pid = 4, pos = 5, nw = 6500,  level = 14, loc = Vector(-1250, -1100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 3, nw = 15000, level = 18, hpPct = 0.90, maxHp = 3200, loc = Vector(-700, -850, 128) },
			{ pid = 6, pos = 5, nw = 9000,  level = 15, hpPct = 0.90, maxHp = 1300, loc = Vector(-500, -700, 128) },
			{ pid = 7, pos = 1, nw = 18000, level = 20, hpPct = 1.00, loc = Vector(-3400, -6100, 128) },
			{ pid = 8, pos = 2, nw = 17500, level = 20, hpPct = 1.00, loc = Vector(-3500, -6050, 128) },
			{ pid = 9, pos = 4, nw = 10000, level = 16, hpPct = 1.00, loc = Vector(-3450, -6150, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
		laneCreeps = {
			{ team = TEAM_DIRE, loc = Vector(-4350, -6100, 384), hp = 450, maxHp = 550 },
		},
	})
	w.enemies[1].GetArmor = function() return 25 end
	w.enemies[2].GetArmor = function() return 5 end

	local penTank, rallyTank = w.Strategy.GetTargetDurabilityPenalty(w.allies[1], w.enemies[1], w.enemies, false)
	AssertGe(penTank, 0.80,
		string.format("High-EHP frontline tank with a squishy ally right beside them must incur >=0.80 target penalty (got %.2f)", penTank))
	AssertLe(rallyTank, 0.35,
		string.format("High-EHP frontline tank must dampen rally dogpile bonus <=0.35 (got %.2f)", rallyTank))

	local penSquishy, rallySquishy = w.Strategy.GetTargetDurabilityPenalty(w.allies[1], w.enemies[2], w.enemies, false)
	AssertLe(penSquishy, 0.01,
		string.format("Squishy enemy must incur 0.0 durability penalty (got %.2f)", penSquishy))
	AssertGe(rallySquishy, 0.99, "Squishy enemy must retain full 1.0 rally focus scale")

	-- Verify DefendThink HG creep-aggro pullback passes colon `self` (strict 2-arg check!) to ActionQueue_MoveToLocation
	WORLD.heightFn = function(loc)
		if loc.x <= -4200 and loc.y <= -4200 then return 3 end
		return 2
	end
	local queueSelfOk = false
	local defender = w.allies[3]
	defender.ActionQueue_MoveToLocation = function(selfArg, locArg)
		if selfArg ~= defender or locArg == nil then
			error("ActionQueue_MoveToLocation called without colon self!")
		end
		queueSelfOk = true
	end
	w.allies[1]._loc = Vector(-4680, -6120, 384)
	w.allies[2]._loc = Vector(-4700, -6060, 384)
	w.allies[4]._loc = Vector(-4720, -6140, 384)
	w.enemies[1]._loc = Vector(-3550, -6100, 128)
	w.enemies[2]._loc = Vector(-3600, -6080, 128)
	w.State.lastTrackerUpdate = -999
	local DefendThinkMod = require(GetScriptDirectory() .. '/FunLib/defend/think')
	DefendThinkMod.DefendThink(defender, LANE_BOT)
	AssertTrue(queueSelfOk,
		"DefendThink HG creep-aggro pullback must invoke bot:ActionQueue_MoveToLocation(loc) with colon self (2 args)")
end)
