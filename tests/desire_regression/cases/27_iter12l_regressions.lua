-- Round 12L Live Forensics Regressions (100% Neutral — zero concrete hero/skill/item/buff names)
-- Root causes verified from MIR1_RadA_vs_DirB_20261230_201324.log:
--   1. R12L-HG-FOG-SIEGE-AND-2V5-ANTI-STAGGER: T3 defenders when 3-5 sieging enemies step into fog
--      (outside 1800u live vision, inside 2500u last-seen) or during a 2v5 ramp clash MUST stay behind
--      T3/Rax instead of walking out 1v4/2v5 onto the ramp edge!
--   2. R12L-TORMENTOR-FORWARD-STAGING-WHEN-GROUPED: When >=3 healthy allies are already grouped near
--      the active objective pit past spawn while the nearest standing tower is >3800u behind them,
--      stage forward at the pit wait point instead of marching 4800u backwards; do not abort mid-transit at 24s!
--   3. R12L-STEALTH-CHANNEL-PERSIST-AND-SHORT-STUN-DODGE: Channeled circular zone persists when caster
--      turns unseen mid-channel, clears immediately when visible caster stops channeling, and forces
--      far short-interrupt heroes out of the zone instead of freezing inside it!

Test({
	id = "R12L-HG-FOG-SIEGE-AND-2V5-ANTI-STAGGER",
	name = "R12L Forensics: Outnumbered T3 survivors hold deep behind T3 during fog-siege and 2v5 ramp clash instead of feeding 1v4/2v5",
	source = "R12L / typescript/bots/FunLib/defend/think.ts",
}, function()
	-- Case A: 4 enemies sieging Radiant Bot T3 (-3950, -6112) momentarily step to ~1950u away in fog;
	-- 3 allies are dead, 1 survivor is alive inside base -> MUST hold deep behind T3 (NOT walk out to edgeInside!).
	local wFog = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1682, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 7500, level = 12, hpPct = 0.95, atkRange = 330, loc = Vector(-5600, -6120, 384), activeMode = BOT_MODE_DEFEND_TOWER_BOT },
			{ pid = 1, pos = 2, nw = 8800, level = 13, hpPct = 1.00, atkRange = 520, loc = Vector(-6850, -6150, 384) },
			{ pid = 2, pos = 3, alive = false, nw = 9000, level = 13, loc = Vector(-6800, -6300, 384) },
			{ pid = 3, pos = 4, alive = false, nw = 5100, level = 12, loc = Vector(-6800, -6300, 384) },
			{ pid = 4, pos = 5, alive = false, nw = 5100, level = 12, loc = Vector(-6800, -6300, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7000, level = 12, visible = false, lastSeenAgo = 1.5, loc = Vector(-1950, -6100, 128) },
			{ pid = 6, pos = 2, nw = 12800, level = 16, visible = false, lastSeenAgo = 1.5, loc = Vector(-2020, -6050, 128) },
			{ pid = 7, pos = 3, nw = 8600, level = 13, visible = false, lastSeenAgo = 1.5, loc = Vector(-2100, -5950, 128) },
			{ pid = 8, pos = 4, nw = 7700, level = 14, visible = false, lastSeenAgo = 1.5, loc = Vector(-2050, -6180, 128) },
			{ pid = 9, pos = 5, nw = 7300, level = 12, visible = false, lastSeenAgo = 2.0, loc = Vector(6600, 6200, 384) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	WORLD.heightFn = function(l)
		if l == nil then return 128 end
		return (l.x <= -3950 and l.y <= -3800) and 384 or 128
	end
	local DefThink = require(GetScriptDirectory() .. '/FunLib/defend/think')
	local botT3 = GetTower(TEAM_RADIANT, TOWER_BOT_3)
	wFog.allies[1]._actions = {}
	DefThink.DefendThink(wFog.allies[1], LANE_BOT)
	local actFog = wFog.allies[1]._actions[#wFog.allies[1]._actions]
	AssertTrue(actFog ~= nil and actFog.loc ~= nil, "Fog-siege solo survivor must issue a hold move order")
	local dHoldT3 = wFog.J.GetDistance(actFog.loc, botT3:GetLocation())
	AssertGe(dHoldT3, 520,
		string.format("Fog-siege 1v4 survivor must hold deep behind Bot T3 (>=520u, not 250u edgeInside; got %.0f)", dHoldT3))

	-- Case B: 2 alive supports on Bot T3 HG vs 5 visible siegers while 3 cores are dead;
	-- support #2 is damaged near the ramp -> support #1 must NOT step up to edgeInside into 2v5!
	local w2v5 = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1720, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, alive = false, nw = 7500, level = 12, loc = Vector(-6800, -6300, 384) },
			{ pid = 1, pos = 2, alive = false, nw = 8800, level = 13, loc = Vector(-6800, -6300, 384) },
			{ pid = 2, pos = 3, alive = false, nw = 9000, level = 13, loc = Vector(-6800, -6300, 384) },
			{ pid = 3, pos = 4, nw = 5100, level = 12, hpPct = 0.95, atkRange = 600, loc = Vector(-5550, -6100, 384), activeMode = BOT_MODE_DEFEND_TOWER_BOT },
			{ pid = 4, pos = 5, nw = 5100, level = 12, hpPct = 0.80, atkRange = 600, loc = Vector(-4200, -6120, 384), activeMode = BOT_MODE_DEFEND_TOWER_BOT, recentHeroDmg = 0.4 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6600, level = 11, loc = Vector(-3250, -6050, 128) },
			{ pid = 6, pos = 2, nw = 11900, level = 15, loc = Vector(-3200, -6120, 128) },
			{ pid = 7, pos = 3, nw = 8300, level = 13, loc = Vector(-3350, -6090, 128) },
			{ pid = 8, pos = 4, nw = 7500, level = 13, loc = Vector(-3400, -5800, 128) },
			{ pid = 9, pos = 5, nw = 7200, level = 12, loc = Vector(-3300, -5900, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	WORLD.heightFn = function(l)
		if l == nil then return 128 end
		return (l.x <= -3950 and l.y <= -3800) and 384 or 128
	end
	local botT3B = GetTower(TEAM_RADIANT, TOWER_BOT_3)
	w2v5.allies[4]._actions = {}
	w2v5.allies[4]:SetTarget(nil)
	DefThink.DefendThink(w2v5.allies[4], LANE_BOT)
	local act2v5 = w2v5.allies[4]._actions[#w2v5.allies[4]._actions]
	AssertTrue(act2v5 ~= nil and act2v5.loc ~= nil, "2v5 staggered defender must issue deep hold move order")
	local d2v5 = w2v5.J.GetDistance(act2v5.loc, botT3B:GetLocation())
	AssertGe(d2v5, 520,
		string.format("2v5 defender must NOT cancel pullback to ramp edge while 3 cores are dead (got %.0fu from T3)", d2v5))
	AssertTrue(w2v5.allies[4]:GetTarget() == nil,
		string.format("2v5 defender holding deep behind T3 must NOT lock combat target on low-ground siegers (got target=%s, act=%s)",
			tostring(w2v5.allies[4]:GetTarget()), tostring(act2v5.kind)))
end)

Test({
	id = "R12L-TORMENTOR-FORWARD-STAGING-WHEN-GROUPED",
	name = "R12L Forensics: Grouped 5-man squad already near active objective pit stages forward at wait point instead of marching 4800u back to T2",
	source = "R12L / strategy/tormentor_sim.lua & tormentor_decision.lua",
}, function()
	-- 18:31 (1111s = night cycle -> Top-Left corner (-7680, 6336)); Radiant Top T1 is dead (Top T2 is ~7400u away),
	-- while all 5 healthy allies are already grouped at Top (-6236, 3972) only ~2700u from the pit!
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1111, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 13, maxHp = 1900, armor = 14, atkDmg = 165, spa = 0.58, hpPct = 0.95, loc = Vector(-6236, 3972, 128) },
			{ pid = 1, pos = 2, nw = 9200, level = 14, maxHp = 1850, armor = 12, atkDmg = 170, spa = 0.65, hpPct = 0.95, loc = Vector(-6224, 3631, 128) },
			{ pid = 2, pos = 3, nw = 7800, level = 13, maxHp = 2200, armor = 14, atkDmg = 125, spa = 0.88, hpPct = 0.90, loc = Vector(-6247, 4089, 128) },
			{ pid = 3, pos = 4, nw = 5200, level = 11, maxHp = 1450, armor = 8,  atkDmg = 85,  spa = 1.10, hpPct = 0.95, loc = Vector(-6243, 3744, 128) },
			{ pid = 4, pos = 5, nw = 5000, level = 11, maxHp = 1400, armor = 8,  atkDmg = 80,  spa = 1.15, hpPct = 0.95, loc = Vector(-6280, 3892, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 10, loc = Vector(-1239, 4472, 128) },
			{ pid = 6, pos = 2, nw = 8200, level = 12, loc = Vector(-1274, 4562, 128) },
			{ pid = 7, pos = 3, nw = 5600, level = 10, loc = Vector(3410, 890, 128) },
			{ pid = 8, pos = 4, nw = 4800, level = 10, loc = Vector(6293, 5905, 128) },
			{ pid = 9, pos = 5, nw = 4800, level = 10, loc = Vector(6264, 6050, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true } },
	})
	local origVis = _G.IsLocationVisible
	_G.IsLocationVisible = function(loc)
		if loc ~= nil and loc.x < -6500 and loc.y > 5000 then return false end
		return origVis(loc)
	end
	local dec = w.Strategy.EvaluateTormentorDecision(w.allies[1])
	_G.IsLocationVisible = origVis
	AssertTrue(dec.active == true and dec.lockLevel == "hard",
		string.format("Ready 5-man squad at 18:31 must activate 1st objective lock (got active=%s lock=%s)", tostring(dec.active), tostring(dec.lockLevel)))
	local dStagePit = w.J.GetDistance(dec.stagingLoc, dec.tormentorLoc)
	AssertLe(dStagePit, 2200,
		string.format("Squad already 2700u from pit must stage forward near wait point (<=2200u from pit), NOT 7400u back at Top T2 (got %.0f)", dStagePit))

	-- Also verify transit grace: when bots are still marching (gatheredBots < aliveBots) at 26s elapsed,
	-- gather phase must NOT prematurely abort with abort_gather_weak!
	local wTransit = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1020, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 13, maxHp = 1900, armor = 14, atkDmg = 165, spa = 0.58, hpPct = 0.95, loc = Vector(-6200, -800, 128) },
			{ pid = 1, pos = 2, nw = 9200, level = 14, maxHp = 1850, armor = 12, atkDmg = 170, spa = 0.65, hpPct = 0.95, loc = Vector(-1500, -2500, 128) },
			{ pid = 2, pos = 3, nw = 7800, level = 13, maxHp = 2200, armor = 14, atkDmg = 125, spa = 0.88, hpPct = 0.90, loc = Vector(-1200, -3000, 128) },
			{ pid = 3, pos = 4, nw = 5200, level = 11, maxHp = 1450, armor = 8,  atkDmg = 85,  spa = 1.10, hpPct = 0.95, loc = Vector(-1800, -2800, 128) },
			{ pid = 4, pos = 5, nw = 5000, level = 11, maxHp = 1400, armor = 8,  atkDmg = 80,  spa = 1.15, hpPct = 0.95, loc = Vector(-2000, -2600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 10, loc = Vector(4000, 4000, 128) },
			{ pid = 6, pos = 2, nw = 8200, level = 12, loc = Vector(4200, 4100, 128) },
			{ pid = 7, pos = 3, nw = 5600, level = 10, loc = Vector(4100, 3900, 128) },
			{ pid = 8, pos = 4, nw = 4800, level = 10, loc = Vector(4300, 4200, 128) },
			{ pid = 9, pos = 5, nw = 4800, level = 10, loc = Vector(4400, 4000, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true } },
	})
	_G.IsLocationVisible = function(loc)
		if loc ~= nil and loc.x < -6500 and loc.y > 5000 then return false end
		return origVis(loc)
	end
	wTransit.Strategy.EvaluateTormentorDecision(wTransit.allies[1])
	WORLD.time = 1047 -- 27s elapsed while 4 bots are still marching cross-map
	wTransit.State.lastTrackerUpdate = -100
	local dec27 = wTransit.Strategy.EvaluateTormentorDecision(wTransit.allies[1])
	_G.IsLocationVisible = origVis
	AssertTrue(dec27.active == true and dec27.phase ~= "abort_gather_weak",
		string.format("Bots still marching cross-map at 27s must NOT prematurely abort gather (got phase=%s)", tostring(dec27.phase)))
end)

Test({
	id = "R12L-STEALTH-CHANNEL-PERSIST-AND-SHORT-STUN-DODGE",
	name = "R12L Forensics: Channeled circular zone persists when caster turns unseen, clears when visible caster stops, and pushes far short-stun hero out",
	source = "R12L / strategy/hazard_avoidance.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1200, activeBotIdx = 1,
		allies = {
			-- Short 0.6s ministun hero standing 700u from caster (inside 840u zone, too far for short stun!)
			{ pid = 0, pos = 1, nw = 6000, hpPct = 0.90, stunDur = 0.60, atkRange = 330, loc = Vector(700, 0, 128) },
			-- Non-stunner standing 350u from caster
			{ pid = 1, pos = 2, nw = 6500, hpPct = 0.90, stunDur = 0.0, atkRange = 520, loc = Vector(350, 0, 128) },
			-- Ready full-stunner standing 480u from caster (in clean interrupt range)
			{ pid = 2, pos = 4, nw = 4500, hpPct = 0.90, stunDur = 2.4, atkRange = 600, loc = Vector(480, 0, 128) },
			{ pid = 3, pos = 3, nw = 6000, hpPct = 0.90, stunDur = 2.0, atkRange = 150, loc = Vector(-2000, -2000, 128) },
			{ pid = 4, pos = 5, nw = 4000, hpPct = 0.90, stunDur = 0.0, atkRange = 600, loc = Vector(-2200, -2200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6500, loc = Vector(-600, 600, 128) },
			{ pid = 6, pos = 2, nw = 7000, loc = Vector(-600, -600, 128) },
			{ pid = 7, pos = 3, nw = 6500, loc = Vector(-700, 0, 128) },
			{ pid = 8, pos = 4, nw = 5000, loc = Vector(-500, 200, 128) },
			{ pid = 9, pos = 5, nw = 5000, loc = Vector(0, 0, 128) },
		},
	})
	-- Start channeled circular ultimate WITHOUT spawning a separate ward entity (tests caster-tracked zone!)
	w.startEnemyChanneledCircleUlt(w.enemies[5], nil, false)
	w.Strategy.UpdateHazards()

	-- Far short-stun hero (700u away, only 0.60s stun) MUST step out instead of standing inside the killzone!
	local shortStunExit = w.Strategy.GetLineHazardSidestepLocation(w.allies[1])
	AssertTrue(shortStunExit ~= nil, "Far short-stun core (700u, 0.6s stun) inside circular killzone must step out")
	-- Close full stunner (480u, 2.4s stun) yields to interrupt visible caster
	local closeStunExit = w.Strategy.GetLineHazardSidestepLocation(w.allies[3])
	AssertTrue(closeStunExit == nil, "Close full stunner (480u, 2.4s) must yield to interrupt visible channeler")

	-- Caster turns unseen mid-channel (stealth cloak) and 3.5s elapses -> zone MUST persist AND stunner must now step out!
	w.enemies[5]._canBeSeen = false
	WORLD.time = WORLD.time + 3.5
	local unseenNonStun = w.Strategy.GetLineHazardSidestepLocation(w.allies[2])
	local unseenStunner = w.Strategy.GetLineHazardSidestepLocation(w.allies[3])
	AssertTrue(unseenNonStun ~= nil and unseenStunner ~= nil,
		"Circular killzone must persist 3.5s+ after caster turns unseen, and stunner must also step out when caster is unseen")

	-- Visible caster stops channeling (stunned/finished) -> zone clears immediately!
	w.enemies[5]._canBeSeen = true
	w.enemies[5]._channeling = false
	w.enemies[5]._castingAbility = false
	WORLD.time = WORLD.time + 0.1
	local clearedExit = w.Strategy.GetLineHazardSidestepLocation(w.allies[2])
	AssertTrue(clearedExit == nil,
		"Circular killzone must clear immediately once visible caster stops channeling")
end)
