-- ============================================================================
-- Suite 15: Iteration Round 9 Structural Regressions (100% Neutral, Zero Desire Hacks)
-- Locks all 4 Round 9 root-cause macro & TP fixes:
--   * R9-DUAL-CORE-OPPOSITE-SPLIT:
--       (A) When enemies group Mid, Pos 1 and Pos 2 deterministically split BOTH opposite lanes
--           (Right-of-Mid vs Left-of-Mid) even if Pos 2 is near Mid/Bot, AND mid-camp finish (>1500u) stays intact!
--       (B) GetCoreHalfSidePreference keeps Left/Right half ownership while partner is respawning soon (<=30s)
--   * R9-THREAT-SHADOW-ENEMY-JUNGLE:
--       (A) When 4 enemies push Mid and 1 defender rotates to enemy Bot T2, Pos 1 threat-lane core yields tower push,
--           strips adjacent enemy jungle camps (>=1550u from defender) instead of fleeing 6000u to base
--       (B) If defender pushes the wave across half-court, shadow state provides a safe behind-defender wave-cut spot
--       (C) When defender leaves, counter_push resumes immediately on the next tick!
--   * R9-PUSH-NO-EARLY-RESPAWN-DISBAND:
--       5-man pushing squad outnumbering 2 local defenders keeps pushing; disbands right before dead enemy core respawns!
--   * R9-CORE-TP-STEP-OUT-AND-CLEANUP:
--       (A) J.GetTeamFightLocation locates real DEFEND tower clash (never Vector(0,0)!)
--       (B) Core inside 888u of enemy Mid T2 does NOT channel TP under tower (desire == 0), steps outside 888u toward Fountain
--       (C) Once stepped outside 888u of enemy Mid T2, immediately TPs to our Top T2 tower clash to clean up!
-- ============================================================================

Test({
	id = "R9-DUAL-CORE-OPPOSITE-SPLIT",
	name = "R9 Architecture: Pos 1 & Pos 2 deterministically split Left/Right opposite lanes (never both Bot) while preserving >1500u camp finish and short-respawn half ownership",
	source = "R9 / organic_macro.lua, control_zone.lua & push/desire.ts",
}, function()
	-- Part A: 4 enemies push Mid; Pos 2 happens to be slightly closer to Bot than Top, yet Pos 1 gets BOT and Pos 2 gets TOP!
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2100, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13500, tpCd = 0, loc = Vector(2200, -4500, 128) },
			{ pid = 1, pos = 2, nw = 14800, tpCd = 0, loc = Vector(-200, -2400, 128) },
			{ pid = 2, pos = 3, nw = 10200, tpCd = 0, loc = Vector(-3400, -2900, 128) },
			{ pid = 3, pos = 4, nw = 6600,  tpCd = 0, loc = Vector(-3500, -3050, 128) },
			{ pid = 4, pos = 5, nw = 7000,  tpCd = 0, loc = Vector(-3600, -3100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 15000, loc = Vector(-1300, -1020, 128) },
			{ pid = 6, pos = 2, nw = 15800, loc = Vector(-1410, -1120, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(-1900, -1600, 128) },
			{ pid = 8, pos = 4, nw = 7300,  loc = Vector(-1720, -1420, 128) },
			{ pid = 9, pos = 5, nw = 9500,  loc = Vector(5800, 5600, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true } },
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(4200, -5200, 128), [LANE_TOP] = Vector(-5800, 2600, 128) } },
		neutralCreeps = {
			{ loc = Vector(2250, -4550, 128), hpPct = 0.8 },
		},
	})
	local threat = w.Strategy.GetEnemyGroupedPushThreat()
	AssertTrue(threat.active and threat.lane == LANE_MID, "4 enemies pushing Mid must activate Mid grouped push threat")
	AssertEq(w.Strategy.GetAssignedCounterPushLane(w.allies[1], threat), LANE_BOT,
		"Radiant Pos 1 must own Right-of-Mid counter-push lane (LANE_BOT)")
	AssertEq(w.Strategy.GetAssignedCounterPushLane(w.allies[2], threat), LANE_TOP,
		"Radiant Pos 2 must own Left-of-Mid counter-push lane (LANE_TOP) and NEVER collide with Pos 1 on Bot")

	local orgP2Top = w.Strategy.EvaluateOrganicLanePush(w.allies[2], LANE_TOP)
	local orgP2Bot = w.Strategy.EvaluateOrganicLanePush(w.allies[2], LANE_BOT)
	AssertTrue(orgP2Top.allow and orgP2Top.mode == "counter_push", "Pos 2 must counter-push LANE_TOP")
	AssertFalse(orgP2Bot.allow, "Pos 2 must NOT counter-push Pos 1's LANE_BOT")

	-- Finishing an adjacent neutral camp >1500u from enemy T2 remains intact!
	local pushBotWithCamp = w.loadMode("mode_push_tower_bot_generic.lua").GetDesire()
	AssertLe(pushBotWithCamp, 0.05,
		string.format("Core actively next to a neutral camp >1500u from outer push must still finish the camp cleanly (got PUSH=%.2f)", pushBotWithCamp))

	-- Part B: When Pos 1 is briefly dead (15s respawn remaining), Pos 2 still respects Pos 1's Right-of-Mid half!
	local wShortDead = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2070, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 13500, alive = false, respawnRemaining = 15, loc = Vector(-7000, -6500, 128) },
			{ pid = 1, pos = 2, nw = 14800, loc = Vector(-1500, -1500, 128) },
			{ pid = 2, pos = 3, nw = 10200, loc = Vector(-3400, -2900, 128) },
			{ pid = 3, pos = 4, nw = 6600,  loc = Vector(-3500, -3050, 128) },
			{ pid = 4, pos = 5, nw = 7000,  loc = Vector(-3600, -3100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 15000, loc = Vector(3000, 2800, 128) },
			{ pid = 6, pos = 2, nw = 15800, loc = Vector(3200, 2900, 128) },
			{ pid = 7, pos = 3, nw = 10000, loc = Vector(3400, 3100, 128) },
			{ pid = 8, pos = 4, nw = 7300,  loc = Vector(3100, 2700, 128) },
			{ pid = 9, pos = 5, nw = 9500,  loc = Vector(3300, 3000, 128) },
		},
	})
	wShortDead.State.wasAlive[0] = false
	wShortDead.State.deathTime[0] = WORLD.time - 25
	wShortDead.State.fullRespawn[0] = 40
	wShortDead.State.lastTrackerUpdate = -999
	wShortDead.Strategy.UpdateTracker()
	AssertLt(wShortDead.Strategy.GetCoreHalfSidePreference(wShortDead.allies[2], Vector(1200, -4500, 128)), -1000,
		"Pos 2 must keep yielding Pos 1's Bot half while Pos 1 respawns in <=30s")
	AssertGt(wShortDead.Strategy.GetCoreHalfSidePreference(wShortDead.allies[2], Vector(-4200, -400, 128)), 1000,
		"Pos 2 must keep owning Left-of-Mid Top half while Pos 1 respawns in <=30s")
end)

Test({
	id = "R9-THREAT-SHADOW-ENEMY-JUNGLE",
	name = "R9 Architecture: Drawing 1 enemy defender on threat lane peels into adjacent enemy jungle / behind-defender wave cut, and resumes push immediately once defender leaves",
	source = "R9 / organic_macro.lua, control_zone.lua & behind_safe_farm.lua",
}, function()
	-- Part A: 4 enemies push Mid; 1 defender rotated to Dire Bot T2 (6200, -1400).
	-- Pos 1 core at Dire Bot jungle (3800, -2000) yields solo tower push and safely strips adjacent Dire Triangle camps (>=1550u from defender)!
	local wShadow = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 12000, hpPct = 0.90, tpCd = 0, loc = Vector(3800, -2000, 128) },
			{ pid = 1, pos = 2, nw = 11500, hpPct = 0.90, tpCd = 0, loc = Vector(-5500, 4200, 128) },
			{ pid = 2, pos = 3, nw = 9000,  hpPct = 0.85, tpCd = 0, loc = Vector(-3400, -2900, 128) },
			{ pid = 3, pos = 4, nw = 6000,  hpPct = 0.85, tpCd = 0, loc = Vector(-3500, -3000, 128) },
			{ pid = 4, pos = 5, nw = 5800,  hpPct = 0.85, tpCd = 0, loc = Vector(-3600, -3100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14000, loc = Vector(-1200, -1000, 128) },
			{ pid = 6, pos = 2, nw = 13500, loc = Vector(-1300, -1100, 128) },
			{ pid = 7, pos = 3, nw = 10500, loc = Vector(-1400, -1200, 128) },
			{ pid = 8, pos = 4, nw = 7200,  loc = Vector(-1250, -1050, 128) },
			{ pid = 9, pos = 5, nw = 7000,  loc = Vector(6200, -1400, 128) }, -- 1 defender at Dire Bot T2!
		},
		deadTowers = {
			[TEAM_RADIANT] = { [TOWER_MID_1] = true },
			[TEAM_DIRE] = { [TOWER_BOT_1] = true },
		},
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_BOT] = Vector(6100, -1900, 128), [LANE_TOP] = Vector(-5400, 4800, 128) } },
	})
	local orgWithDef = wShadow.Strategy.EvaluateOrganicLanePush(wShadow.allies[1], LANE_BOT)
	AssertFalse(orgWithDef.allow, "Solo threat-lane core must peel off enemy Bot T2 once a defender rotates to answer")

	local shadow = wShadow.Strategy.GetThreatLaneShadowState(wShadow.allies[1])
	AssertTrue(shadow ~= nil and shadow.active and shadow.enemyQuad == "enemy_triangle",
		"Threat-lane shadow state must activate on Dire Bot jungle when 4 enemies push Mid and 1 defends Bot")

	local adjEnemyCamp = Vector(3900, -1000, 128) -- Dire triangle camp (>2300u from defender, >3000u from Dire Ancient)
	AssertTrue(wShadow.Strategy.CanSoloCrossHalfCourt(wShadow.allies[1], adjEnemyCamp),
		"Shadowing threat-lane core must be allowed to strip adjacent enemy jungle camps >=1550u from the solo defender")
	local campScore, campSafe = wShadow.Strategy.GetSafeFarmScore(wShadow.allies[1], adjEnemyCamp, false)
	AssertTrue(campSafe, "Adjacent enemy jungle camp >=1550u from solo defender must be marked safe during shadow loop")
	local homeCamp = Vector(-1600, -4800, 128)
	local homeScore = wShadow.Strategy.GetSafeFarmScore(wShadow.allies[1], homeCamp, false)
	AssertGt(campScore, homeScore,
		string.format("Shadowing core must prefer stripping adjacent enemy camp (%.0f) over walking 6000u back to own base (%.0f)", campScore, homeScore))

	-- Part B: Defender pushes the Bot wave past half-court onto Radiant half -> shadow state enables behind-defender wave cut!
	WORLD.laneFrontLoc[TEAM_RADIANT][LANE_BOT] = Vector(1800, -6100, 128)
	wShadow.enemies[5]._loc = Vector(2100, -5900, 128)
	wShadow.State.lastTrackerUpdate = -999
	local shadowCut = wShadow.Strategy.GetThreatLaneShadowState(wShadow.allies[1])
	AssertTrue(shadowCut ~= nil and shadowCut.active and shadowCut.canCutWave and shadowCut.waveCutLoc ~= nil,
		"When enemy defender pushes the wave past half-court, shadow state must identify a safe behind-defender wave-cut location")

	-- Part C: Defender leaves Bot back toward Mid -> counter_push resumes immediately!
	WORLD.laneFrontLoc[TEAM_RADIANT][LANE_BOT] = Vector(6100, -1900, 128)
	wShadow.enemies[5]._loc = Vector(-1100, -900, 128)
	wShadow.State.lastTrackerUpdate = -999
	local orgResumed = wShadow.Strategy.EvaluateOrganicLanePush(wShadow.allies[1], LANE_BOT)
	AssertTrue(orgResumed.allow and orgResumed.mode == "counter_push",
		"Once enemy defender leaves Bot lane, threat-lane core must resume counter_push immediately")
end)

Test({
	id = "R9-PUSH-NO-EARLY-RESPAWN-DISBAND",
	name = "R9 Architecture: 5-man pushing squad outnumbering 2 local defenders does NOT prematurely disband while dead enemies are far from respawn; disbands right before respawn",
	source = "R9 / push_campaign.lua",
}, function()
	-- Case A: 5v2 at enemy Top T2 (1 enemy dead for 25s, 2 alive enemies >6000u away in fountain/Mid) -> MUST NOT disband!
	local wKeep = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1315, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, hpPct = 0.42, loc = Vector(-1300, 6050, 128) },
			{ pid = 1, pos = 2, nw = 8000, hpPct = 0.36, loc = Vector(-1200, 6080, 128) },
			{ pid = 2, pos = 3, nw = 7200, hpPct = 0.44, loc = Vector(-1100, 6100, 128) },
			{ pid = 3, pos = 4, nw = 4800, hpPct = 0.55, loc = Vector(-1150, 6020, 128) },
			{ pid = 4, pos = 5, nw = 4500, hpPct = 0.40, loc = Vector(-1400, 6090, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6600, hpPct = 0.80, loc = Vector(-460, 4560, 128) },
			{ pid = 6, pos = 2, nw = 8800, hpPct = 1.00, loc = Vector(2000, 1950, 128) },
			{ pid = 7, pos = 3, nw = 5500, hpPct = 1.00, loc = Vector(5800, 5760, 128) },
			{ pid = 8, pos = 4, nw = 4200, alive = false, respawnRemaining = 25, loc = Vector(6800, 6400, 128) },
			{ pid = 9, pos = 5, nw = 5200, hpPct = 1.00, loc = Vector(-680, 4580, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true } },
	})
	wKeep.State.pushCampaign = { active = true, lane = LANE_TOP, targetTier = 2, startedAt = WORLD.time - 15, expiresAt = WORLD.time + 30, squad = { [0]=true,[1]=true,[2]=true,[3]=true,[4]=true } }
	wKeep.Strategy.EvaluatePushCampaign(wKeep.allies[1], LANE_TOP)
	AssertFalse(wKeep.Strategy.ShouldDisbandLowHPPush(wKeep.allies[1]),
		"5v2 pushing squad must NOT disband early while enemy reinforcements are across the map and dead enemy still has 25s timer")

	-- Case B: High-value dead enemy core enters imminent respawn window (4s remaining) -> disbands cleanly before respawn!
	local wImminent = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1335, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, hpPct = 0.42, loc = Vector(-1300, 6050, 128) },
			{ pid = 1, pos = 2, nw = 8000, hpPct = 0.36, loc = Vector(-1200, 6080, 128) },
			{ pid = 2, pos = 3, nw = 7200, hpPct = 0.44, loc = Vector(-1100, 6100, 128) },
			{ pid = 3, pos = 4, nw = 4800, hpPct = 0.55, loc = Vector(-1150, 6020, 128) },
			{ pid = 4, pos = 5, nw = 4500, hpPct = 0.40, loc = Vector(-1400, 6090, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9000, alive = false, respawnRemaining = 4.0, loc = Vector(6800, 6400, 128) },
			{ pid = 6, pos = 2, nw = 8800, hpPct = 1.00, loc = Vector(2000, 1950, 128) },
			{ pid = 7, pos = 3, nw = 5500, hpPct = 1.00, loc = Vector(5800, 5760, 128) },
			{ pid = 8, pos = 4, nw = 4200, alive = false, respawnRemaining = 18, loc = Vector(6800, 6400, 128) },
			{ pid = 9, pos = 5, nw = 5200, hpPct = 1.00, loc = Vector(-680, 4580, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true } },
	})
	wImminent.State.wasAlive[5] = false
	wImminent.State.deathTime[5] = WORLD.time - 36
	wImminent.State.fullRespawn[5] = 40
	wImminent.State.lastTrackerUpdate = -999
	wImminent.State.pushCampaign = { active = true, lane = LANE_TOP, targetTier = 2, startedAt = WORLD.time - 15, expiresAt = WORLD.time + 30, squad = { [0]=true,[1]=true,[2]=true,[3]=true,[4]=true } }
	wImminent.Strategy.EvaluatePushCampaign(wImminent.allies[1], LANE_TOP)
	AssertTrue(wImminent.Strategy.ShouldDisbandLowHPPush(wImminent.allies[1]),
		"Battered pushing squad MUST disband cleanly once dead high-value enemy core enters 4s pre-respawn window")
end)

Test({
	id = "R9-CORE-TP-STEP-OUT-AND-CLEANUP",
	name = "R9 Architecture: J.GetTeamFightLocation finds DEFEND tower clash; core inside 888u of enemy tower steps outside FIRST, then immediately TPs to clean up",
	source = "R9 / modes_items.lua & tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1528, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 9400, hpPct = 0.65, level = 12, tpCd = 0, loc = Vector(-6300, -1050, 128), activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 1, pos = 2, nw = 9500, hpPct = 0.90, level = 14, tpCd = 0, loc = Vector(2240, 1770, 128),   activeMode = BOT_MODE_PUSH_TOWER_MID },
			{ pid = 2, pos = 3, nw = 7400, hpPct = 0.70, level = 12, tpCd = 0, loc = Vector(-6180, -850, 128),  activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 3, pos = 4, nw = 4800, hpPct = 0.85, level = 10, tpCd = 0, loc = Vector(-6220, -780, 128),  activeMode = BOT_MODE_DEFEND_TOWER_TOP },
			{ pid = 4, pos = 5, nw = 4700, hpPct = 1.00, level = 11, tpCd = 0, loc = Vector(2230, 1680, 128),   activeMode = BOT_MODE_PUSH_TOWER_MID },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8700,  hpPct = 0.85, level = 13, loc = Vector(-6250, -350, 128) },
			{ pid = 6, pos = 2, nw = 11700, hpPct = 0.90, level = 16, loc = Vector(-6180, -280, 128) },
			{ pid = 7, pos = 3, nw = 6100,  hpPct = 0.65, level = 10, loc = Vector(-6120, -400, 128) },
			{ pid = 8, pos = 4, nw = 5100,  hpPct = 0.75, level = 10, loc = Vector(-6280, -420, 128) },
			{ pid = 9, pos = 5, nw = 6500,  hpPct = 0.90, level = 13, loc = Vector(-6200, -300, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true } },
	})
	-- Frontline/supports actively soaking spells at our Top T2 (in DEFEND mode, NOT BOT_MODE_ATTACK!)
	w.allies[3]._recentHeroDmg = 0.5
	w.allies[4]._recentHeroDmg = 0.5
	local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
	local tfLoc = J.GetTeamFightLocation(w.allies[2])
	AssertTrue(tfLoc ~= nil, "J.GetTeamFightLocation must detect live tower fight when allies are soaking spells in DEFEND mode")
	AssertLt(tfLoc.x, -5000,
		string.format("J.GetTeamFightLocation must return Top T2 clash location (x < -5000), NEVER (0,0) (got %.0f, %.0f)", tfLoc.x, tfLoc.y))

	-- Part A: Core is inside 888u of Dire Mid T2 (2493, 2113) -> MUST NOT channel TP under tower, MUST step outside 888u FIRST!
	local tpDesUnderTw = w.evalDefendTp(w.allies[2])
	AssertLe(tpDesUnderTw or 0, 0.01,
		string.format("Core inside 888u of enemy tower must NOT channel TP under tower (got desire=%.2f)", tpDesUnderTw or 0))
	AssertTrue(w.allies[2]._stepOutForTpLoc ~= nil,
		"Core wanting to TP while inside 888u of enemy tower must set _stepOutForTpLoc to step outside tower range first")
	local direMidT2Loc = GetTower(TEAM_DIRE, TOWER_MID_2):GetLocation()
	local stepDist = J.GetDistance(w.allies[2]._stepOutForTpLoc, direMidT2Loc)
	AssertGt(stepDist, 950,
		string.format("Step-out destination must be cleanly outside 888u enemy tower range (got dist=%.0f)", stepDist))
	AssertGe(#w.allies[2]._actions, 1, "Core must issue Action_MoveToLocation to walk out of enemy tower range")

	-- Part B: Once stepped outside 888u (at _stepOutForTpLoc), immediately channels TP to Top T2 clash!
	w.allies[2]._loc = w.allies[2]._stepOutForTpLoc
	local tpDes, tpLoc = w.evalDefendTp(w.allies[2])
	AssertGe(tpDes or 0, 0.70,
		string.format("Once outside 888u of enemy tower, healthy Pos 2 core must immediately TP to Top T2 clash (got desire=%.2f)", tpDes or 0))
	AssertTrue(tpLoc ~= nil and tpLoc.x < -5000,
		string.format("Cleanup TP must target our Top T2 tower (x < -5000, got %s)", tpLoc and string.format("%.0f,%.0f", tpLoc.x, tpLoc.y) or "nil"))
end)
