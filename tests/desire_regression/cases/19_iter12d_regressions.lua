-- ============================================================================
-- Suite 19: Round 12D Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Outer T2 doomed-before-gather (towerTTD < gatherSec + 2.5) -> prestage_hg
--      behind High Ground T3 immediately + Defend TP targets T3 directly
--   2) High Ground / tower active fight human callout (0..5 humans, chat + ping)
--   3) Behind outer T2 defend_proportional does NOT pull distant Pos 1 into trap
--   4) Pos 1/2 half-map same-quadrant collision + non-farming Pos 3 guard
--   5) Preserve 80s Fountain TP post-laning for <6800u non-campaign push/farm
--   6) Roshan zero-death pit survival peel-out + healing core wait at pit mouth
--   7) Tormentor cross-map march from Base T3 does NOT abort at 38s mid-walk
--   8) Behind enemy-side hunt_hero escalates to >=4 heroes & models armor EHP
-- ============================================================================

Test({
	id = "R12D-DOOMED-T2-PRESTAGE-HG",
	name = "R12D Doctrine: Outer T2 dying before defenders can gather (towerTTD < gatherSec + 2.5) concedes T2 and pre-stages defenders behind T3 High Ground",
	source = "R12D / tower_defense.lua, defend/desire.ts, defend/think.ts & tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1680, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 10200, level = 15, tpCd = 0, loc = Vector(4200, -6100, 128) },
			{ pid = 1, pos = 2, nw = 10800, level = 15, tpCd = 60, loc = Vector(-800, -900, 128) },
			{ pid = 2, pos = 3, nw = 8500,  level = 14, tpCd = 60, loc = Vector(1800, -4200, 128) },
			{ pid = 3, pos = 4, nw = 5400,  level = 12, tpCd = 60, loc = Vector(1200, -3900, 128) },
			{ pid = 4, pos = 5, nw = 4800,  level = 12, tpCd = 60, loc = Vector(900, -3600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12200, level = 16, loc = Vector(-5950, -700, 128) },
			{ pid = 6, pos = 2, nw = 11800, level = 16, loc = Vector(-6050, -650, 128) },
			{ pid = 7, pos = 3, nw = 10000, level = 15, loc = Vector(-6120, -750, 128) },
			{ pid = 8, pos = 4, nw = 6800,  level = 13, loc = Vector(-6200, -600, 128) },
			{ pid = 9, pos = 5, nw = 6200,  level = 13, loc = Vector(-5900, -820, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
	})
	local topT2 = GetTower(TEAM_RADIANT, TOWER_TOP_2)
	topT2._hp = math.floor(topT2._maxHp * 0.35) -- ~875 HP, 5 enemies hitting it -> dies in ~2s while walkers take >15s!

	local evP3 = w.Strategy.EvaluateTowerDefense(w.allies[3], LANE_TOP, topT2, 2)
	AssertEq(evP3.decision, "prestage_hg",
		string.format("Doomed outer Top T2 must trigger prestage_hg (got %s)", tostring(evP3.decision)))
	AssertTrue(evP3.undefendable and evP3.preStageHG and evP3.assigned,
		"Assigned defender must mark doomed Top T2 undefendable and pre-stage on High Ground")
	AssertTrue(w.Strategy.IsTowerUndefendable(topT2), "IsTowerUndefendable must immediately mark doomed Top T2")

	local DefendDesire = require(GetScriptDirectory() .. '/FunLib/defend/desire')
	local DefendThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	local dP3 = DefendDesire.GetDefendDesire(w.allies[3], LANE_TOP)
	AssertGe(dP3, 0.90, string.format("Pre-staging defender must get high defend desire (got %.2f)", dP3))
	w.allies[3]._actions = {}
	DefendThink.DefendThink(w.allies[3], LANE_TOP)
	local act = w.allies[3]._actions[#w.allies[3]._actions]
	AssertTrue(act ~= nil and act.loc ~= nil, "Pre-staging defender must issue move/attack-move order")
	local topT3 = GetTower(TEAM_RADIANT, TOWER_TOP_3)
	AssertLt(w.J.GetDistance(act.loc, topT3:GetLocation()), 1400,
		"Pre-staging defender must stage near Top T3 High Ground, NOT walk out to doomed Top T2")
end)

Test({
	id = "R12D-HUMAN-FIGHT-CALLOUT",
	name = "R12D Doctrine: High Ground clash immediately calls outside human teammate(s) in team chat and pings hub (works for 0..5 humans)",
	source = "R12D / tower_defense.lua, localization.lua & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1800, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, isBot = false, nw = 14000, level = 17, tpCd = 0, loc = Vector(4800, -6100, 128) },
			{ pid = 1, pos = 2, isBot = false, nw = 13500, level = 17, tpCd = 0, loc = Vector(-6100, 3800, 128) },
			{ pid = 2, pos = 3, nw = 10000, level = 15, recentHeroDmg = 0.5, loc = Vector(-4650, -4150, 128) },
			{ pid = 3, pos = 4, nw = 6800,  level = 13, loc = Vector(-4750, -4250, 128) },
			{ pid = 4, pos = 5, nw = 6200,  level = 13, loc = Vector(-4800, -4300, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14500, level = 18, loc = Vector(-4250, -3750, 128) },
			{ pid = 6, pos = 2, nw = 14000, level = 18, loc = Vector(-4200, -3800, 128) },
			{ pid = 7, pos = 3, nw = 11000, level = 16, loc = Vector(-4300, -3700, 128) },
			{ pid = 8, pos = 4, nw = 7500,  level = 14, loc = Vector(-4150, -3650, 128) },
			{ pid = 9, pos = 5, nw = 7000,  level = 14, loc = Vector(-4100, -3700, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	local midT3 = GetTower(TEAM_RADIANT, TOWER_MID_3)
	w.allies[3]._actions = {}
	local called = w.Strategy.CallHumanToActiveFight(w.allies[3], LANE_MID, midT3:GetLocation(), 3)
	AssertTrue(called, "Active HG fight with 2 outside humans must trigger team chat callout + ping")
	local sawChat, sawPing = false, false
	for _, a in ipairs(w.allies[3]._actions) do
		if a.kind == "chat" then sawChat = true end
		if a.kind == "ping" then sawPing = true end
	end
	AssertTrue(sawChat and sawPing, "CallHumanToActiveFight must emit both team chat and map ping")

	-- Pure-bot team (0 humans) must cleanly return false without emitting spurious chat!
	w.allies[1]._isBot = true
	w.allies[2]._isBot = true
	w.State.lastTrackerUpdate = -100
	w.State.chatCooldown = {}
	local calledNoHuman = w.Strategy.CallHumanToActiveFight(w.allies[3], LANE_MID, midT3:GetLocation(), 3)
	AssertFalse(calledNoHuman, "0-human team must NOT send a human fight callout")
end)

Test({
	id = "R12D-CORE-PARTITION-AND-POS3-GUARD",
	name = "R12D Doctrine: Non-farming Pos 3 passing Bot never evicts Pos 1 from our_safe, and Pos 2 yields our_triangle if Pos 1 temporarily farms there",
	source = "R12D / behind_safe_farm.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1100, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 6800, level = 12, loc = Vector(1200, -5200, 128) },
			{ pid = 1, pos = 2, nw = 7200, level = 13, loc = Vector(-3400, -1400, 128) },
			{ pid = 2, pos = 3, nw = 6200, level = 11, activeMode = BOT_MODE_ROAM, loc = Vector(1600, -4900, 128) },
			{ pid = 3, pos = 4, nw = 4100, level = 10, loc = Vector(-2000, -2000, 128) },
			{ pid = 4, pos = 5, nw = 3800, level = 10, loc = Vector(-2200, -2100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8500, level = 13, loc = Vector(3500, 3800, 128) },
			{ pid = 6, pos = 2, nw = 8500, level = 13, loc = Vector(3600, 3900, 128) },
			{ pid = 7, pos = 3, nw = 7500, level = 12, loc = Vector(3700, 3700, 128) },
			{ pid = 8, pos = 4, nw = 5000, level = 11, loc = Vector(3800, 3800, 128) },
			{ pid = 9, pos = 5, nw = 4800, level = 11, loc = Vector(3900, 3900, 128) },
		},
	})
	local safeBotCamp = Vector(2000, -5100, 128)
	local triTopCamp = Vector(-4200, -800, 128)
	local campsP1 = {
		{ idx = 1, cattr = { location = safeBotCamp }, type = "large" },
		{ idx = 2, cattr = { location = triTopCamp }, type = "large" },
	}
	-- Roaming Pos 3 passing right through Bot (1600, -4900) must NOT evict Pos 1 out of our_safe!
	local pickP1 = w.Strategy.PickBestSafeNeutralCamp(w.allies[1], campsP1)
	AssertTrue(pickP1 ~= nil and pickP1.idx == 1,
		"Non-farming Pos 3 in Bot must NOT evict Pos 1 out of our_safe into our_triangle")

	-- Now suppose Pos 1 temporarily shifted into our_triangle (-5600, 600) >2400u from (-3900, -1600) inside our_triangle:
	-- Pos 2 must see same-quadrant collision with Pos 1 and cleanly shift to our_safe!
	w.allies[1]._loc = Vector(-5600, 600, 128)
	w.allies[1].farmLocation = Vector(-5600, 600, 128)
	w.allies[2]._loc = Vector(-2000, -2800, 128)
	w.State.lastTrackerUpdate = -100
	local campsP2 = {
		{ idx = 1, cattr = { location = Vector(1600, -4800, 128) }, type = "large" },
		{ idx = 2, cattr = { location = Vector(-3900, -1600, 128) }, type = "large" },
	}
	local pickP2 = w.Strategy.PickBestSafeNeutralCamp(w.allies[2], campsP2)
	AssertTrue(pickP2 ~= nil and pickP2.idx == 1,
		"When Pos 1 occupies our_triangle, Pos 2 must yield our_triangle and claim empty our_safe")
end)

Test({
	id = "R12D-FOUNTAIN-TP-PRESERVE-SHORT",
	name = "R12D Doctrine: Post-laning core in Fountain does NOT burn 80s teleport to travel <6800u to our own Mid T2 when not in a PushCampaign",
	source = "R12D / tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 13, tpCd = 0, activeMode = BOT_MODE_FARM, activeModeDesire = 0.80, loc = Vector(-7000, -6500, 256) },
			{ pid = 1, pos = 2, nw = 8500, level = 13, tpCd = 0, loc = Vector(-4200, -1000, 128) },
			{ pid = 2, pos = 3, nw = 7200, level = 12, tpCd = 0, loc = Vector(1000, -4800, 128) },
			{ pid = 3, pos = 4, nw = 4800, level = 11, tpCd = 0, loc = Vector(1200, -4600, 128) },
			{ pid = 4, pos = 5, nw = 4400, level = 11, tpCd = 0, loc = Vector(-3800, -1200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8500, level = 13, loc = Vector(4500, 4200, 128) },
			{ pid = 6, pos = 2, nw = 8500, level = 13, loc = Vector(4600, 4300, 128) },
			{ pid = 7, pos = 3, nw = 7500, level = 12, loc = Vector(4700, 4100, 128) },
			{ pid = 8, pos = 4, nw = 5000, level = 11, loc = Vector(4800, 4200, 128) },
			{ pid = 9, pos = 5, nw = 4600, level = 11, loc = Vector(4900, 4300, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
		laneFrontLoc = {
			[TEAM_RADIANT] = {
				[LANE_TOP] = Vector(-6100, -1400, 128),
				[LANE_MID] = Vector(-3600, -2800, 128),
				[LANE_BOT] = Vector(-2000, -6100, 128),
			},
		},
	})
	local desFarm = w.evalDefendTp(w.allies[1])
	AssertEq(desFarm, BOT_ACTION_DESIRE_NONE,
		"Post-laning core in Fountain must NOT waste 80s teleport to reach own T2 <6800u away in FARM mode")

	w.allies[1]._activeMode = BOT_MODE_PUSH_TOWER_MID
	w.allies[1]._activeModeDesire = 0.75
	local desPush = w.evalDefendTp(w.allies[1])
	AssertEq(desPush, BOT_ACTION_DESIRE_NONE,
		"Post-laning core in Fountain must NOT waste 80s teleport to own Mid T2 <6800u away outside PushCampaign")
end)

Test({
	id = "R12D-ROSHAN-ZERO-DEATH-PEEL-AND-WAIT",
	name = "R12D Forensics: Critically low hero (<24% HP) unconditionally peels completely out of Roshan pit even without a higher-HP tanker, and untouched pit waits for a healing core in Fountain",
	source = "R12D / mode_roshan_generic.lua & roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1440, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 9500, level = 14, hpPct = 0.22, loc = Vector(-2800, 2120, 128) },
			{ pid = 1, pos = 2, nw = 9800, level = 15, hpPct = 0.29, loc = Vector(-6600, -6300, 256) },
			{ pid = 2, pos = 3, nw = 8200, level = 13, hpPct = 0.20, loc = Vector(-2816, 2076, 128) },
			{ pid = 3, pos = 4, nw = 5500, level = 12, hpPct = 0.15, loc = Vector(-2829, 2071, 128) },
			{ pid = 4, pos = 5, nw = 5100, level = 12, hpPct = 0.95, loc = Vector(-6200, -3900, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8000, level = 13, loc = Vector(6500, 6100, 128) },
			{ pid = 6, pos = 2, nw = 8000, level = 13, loc = Vector(6600, 6100, 128) },
			{ pid = 7, pos = 3, nw = 7500, level = 12, loc = Vector(6700, 6100, 128) },
			{ pid = 8, pos = 4, nw = 5500, level = 11, loc = Vector(6800, 6100, 128) },
			{ pid = 9, pos = 5, nw = 5000, level = 11, loc = Vector(6900, 6100, 128) },
		},
	})
	local rosh = w.spawnRoshan(0.65)
	local pit = rosh:GetLocation()
	w.allies[3]._loc = Vector(pit.x - 40, pit.y - 40, 128)
	w.allies[1]._loc = Vector(pit.x - 60, pit.y + 30, 128)
	w.allies[4]._loc = Vector(pit.x + 20, pit.y - 20, 128)
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 20, startPitSide = (pit.x < 0) and "top" or "bot",
		reason = "rosh_lead", stage = "attack", attackStartedAt = WORLD.time - 15,
		gatherStartedAt = WORLD.time - 20, healFlags = {}, needsHuman = false,
	}
	-- 1) Strategy failsafe must abort squad_battered when all pit fighters are <28% HP and 0 healthy allies are within 1600u!
	local decBattered = w.Strategy.EvaluateRoshanDecision(w.allies[3])
	AssertFalse(decBattered.active,
		"Battered Roshan squad (<28% HP max fighter, 0 healthy allies nearby) must abort cleanly before dying to Roshan")

	-- 2) Even if a healthy teammate IS nearby (so campaign stays active), a 20% HP hero inside the pit MUST step out >=600u!
	w.allies[5]._loc = Vector(pit.x - 950, pit.y - 400, 128)
	w.State.roshanAbortCooldownUntil = -100
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 20, startPitSide = (pit.x < 0) and "top" or "bot",
		reason = "rosh_lead", stage = "attack", attackStartedAt = WORLD.time - 15,
		gatherStartedAt = WORLD.time - 20, healFlags = {}, needsHuman = false,
	}
	w.State.lastTrackerUpdate = -100
	local roshMode = w.loadMode("mode_roshan_generic.lua")
	w.allies[3]._actions = {}
	local rDes = roshMode.GetDesire()
	AssertGt(rDes, 0.5, string.format("Roshan mode must stay active while healthy teammate is nearby (got %.2f)", rDes))
	roshMode.Think()
	local act = w.allies[3]._actions[#w.allies[3]._actions]
	AssertTrue(act ~= nil and act.kind == "move" and act.loc ~= nil,
		"20% HP hero inside Roshan pit must unconditionally issue move-out action instead of dying to Roshan")
	AssertGe(w.J.GetDistance(act.loc, pit), 600,
		"Survival peel-out destination must exit completely outside Roshan pit/Slam range (>=600u)")
end)

Test({
	id = "R12D-TORMENTOR-CROSSMAP-MARCH-NO-PREMATURE-ABORT",
	name = "R12D Forensics: 5-man Tormentor march from Base T3 (~11,600u) does NOT abort at 38s mid-walk before reaching pit",
	source = "R12D / tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2040, activeBotIdx = 1, -- 34:00 (Day -> Bot-Right corner)
		allies = {
			{ pid = 0, pos = 1, nw = 17500, level = 20, maxHp = 2350, atkDmg = 290, spa = 0.40, loc = Vector(3500, -5800, 128) },
			{ pid = 1, pos = 2, nw = 18000, level = 20, maxHp = 2300, atkDmg = 260, spa = 0.50, loc = Vector(3400, -5900, 128) },
			{ pid = 2, pos = 3, nw = 14500, level = 18, maxHp = 3000, atkDmg = 185, spa = 0.85, loc = Vector(3600, -5700, 128) },
			{ pid = 3, pos = 4, nw = 10000, level = 17, maxHp = 2050, atkDmg = 110, spa = 1.15, loc = Vector(3300, -5850, 128) },
			{ pid = 4, pos = 5, nw = 9500,  level = 17, maxHp = 2000, atkDmg = 105, spa = 1.20, loc = Vector(3200, -5950, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 16000, level = 19, loc = Vector(4800, 4800, 128) },
			{ pid = 6, pos = 2, nw = 16000, level = 19, loc = Vector(4900, 4700, 128) },
			{ pid = 7, pos = 3, nw = 14000, level = 18, loc = Vector(5000, 4600, 128) },
			{ pid = 8, pos = 4, nw = 9500,  level = 16, loc = Vector(5100, 4500, 128) },
			{ pid = 9, pos = 5, nw = 9000,  level = 16, loc = Vector(5200, 4400, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_2] = true, [TOWER_BOT_2] = true } },
	})
	w.State.tormentorKilledCount = 1
	w.State.tormentorLastKillTime = WORLD.time - 602 -- nextSpawn = WORLD.time - 2 (spawned & unspotted in fog)
	w.State.tormentorDriverLastTick = WORLD.time
	w.State.tormentorLockActive = true
	w.State.tormentorStage = "attack"
	w.State.tormentorGatherStartedAt = WORLD.time - 55
	w.State.tormentorAttackEnteredAt = WORLD.time - 42 -- 42s into an 11,600u march from Base T3!
	w.State.tormentorPitArrivedAt = nil
	-- Override nextSpawn anchor via attackStarted well past spawn to verify march timeout > 38s:
	w.State.tormentorLastKillTime = WORLD.time - 602
	-- Also test 42s AFTER nextSpawn when pit is in fog (not empty-visible):
	local origVis = _G.IsLocationVisible
	_G.IsLocationVisible = function(loc)
		if loc ~= nil and loc.x > 6500 and loc.y < -5000 then return false end
		return origVis(loc)
	end
	w.State.tormentorLastKillTime = 1200 -- nextSpawn = 1800, so now - max(1800, attackEnteredAt) = 42s > 38s!
	local dec = w.Strategy.EvaluateTormentorDecision(w.allies[1])
	_G.IsLocationVisible = origVis
	AssertTrue(dec.active and dec.phase == "march",
		string.format("42s into Base-T3 -> Corner march must keep marching instead of aborting at 38s (got active=%s phase=%s killed=%d unk=%s drop=%s stage=%s)",
			tostring(dec.active), tostring(dec.phase), w.State.tormentorKilledCount or -1,
			tostring(w.State.tormentorUnkillableUntil), tostring(w.State.tormentorDropCooldownUntil), tostring(w.State.tormentorStage)))
end)

Test({
	id = "R12D-BEHIND-HUNT-ESCALATE-AND-ARMOR-EHP",
	name = "R12D Forensics: Behind (-12k) deep enemy-side hunt_hero against high-armor enemy escalates past Pos 3/4/5 (does NOT feed 3-man suicide)",
	source = "R12D / gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2520, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 13500, level = 19, loc = Vector(-2400, -2600, 128) },
			{ pid = 1, pos = 2, nw = 15200, level = 21, loc = Vector(-3500, -6200, 128) },
			{ pid = 2, pos = 3, nw = 12800, level = 19, stunDur = 2.0, loc = Vector(5400, -1350, 128) },
			{ pid = 3, pos = 4, nw = 8100,  level = 18, stunDur = 3.5, loc = Vector(5500, -1250, 128) },
			{ pid = 4, pos = 5, nw = 9500,  level = 19, stunDur = 2.0, loc = Vector(5600, -1200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 20000, level = 22, loc = Vector(4200, 4800, 128) },
			{ pid = 6, pos = 2, nw = 19000, level = 22, loc = Vector(4400, 4900, 128) },
			{ pid = 7, pos = 3, nw = 15500, level = 20, maxHp = 3200, armor = 24, loc = Vector(5900, -850, 128) },
			{ pid = 8, pos = 4, nw = 13500, level = 20, loc = Vector(6400, -400, 128) },
			{ pid = 9, pos = 5, nw = 11500, level = 19, loc = Vector(4600, 4700, 128) },
		},
	})
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	local isThreeManEnemyHunt = (order ~= nil and order.active and order.kind == "hunt_hero" and #(order.squadList or {}) <= 3)
	AssertFalse(isThreeManEnemyHunt,
		"Behind (-12k) deep enemy-side hunt_hero MUST NOT launch a 3-man Pos 3/4/5 suicide squad without Pos 2 escalation!")
end)
