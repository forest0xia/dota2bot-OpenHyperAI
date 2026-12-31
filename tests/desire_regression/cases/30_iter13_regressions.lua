-- Round 13 Live Forensics & Patch 7.42 Physics Regressions (100% Neutral)
-- Locks all Round 13 architectural invariants:
--   1. R13-BILATERAL-HOLDING-LANE: When our wave dies under enemy T1 so our laneFront snaps back
--      toward base while our healthy lane core still stands at enemyLaneFront, IsOnlyAllyHoldingLane
--      MUST return false so sidelane support pulls/stacks are never falsely aborted.
--   2. R13-STACKPULL-RETREAT-EXEMPT: Support actively executing StackPull with 0 enemies nearby
--      and >=30% HP MUST NOT panic-retreat when hit by neutral creeps.
--   3. R13-SYMMETRIC-HALF-COURT-SWAP: When Pos 1 farms our_triangle and Pos 2 farms our_safe,
--      GetCoreHalfSidePreference keeps BOTH in their current quadrants (no 10,000u musical-chairs swap).
--   4. R13-PATCH742-ROSHAN-TORMENTOR-PHYSICS: Exact Patch 7.42 ground-truth formulas for
--      Tormentor (DotaTime from 0:00 + evenly split aura) and Roshan (30 + 0.4*(floor(m)+1) armor + 20 HP/s regen).
--   5. R13-NO-SOLO-DEEP-CAMPAIGN: Even on an active PushCampaign lane, a lone hero arriving first
--      with 0 allies nearby and >=3 alive enemies MUST NOT walk solo across half-court into enemy territory.
--   6. R13-NO-SOLO-DIVE-BEHIND-STANDING-TOWER: A lone/duo hero MUST NOT dive past a standing enemy
--      tower deep into enemy half to chase a non-lethal (>=25% HP) enemy when >=3 enemies are alive.

Test({
	id = "R13-BILATERAL-HOLDING-LANE",
	name = "R13: Support is NOT considered sole lane holder when healthy lane core stands at enemy lane front after our wave crashes",
	source = "R13 / strategy/laning_swap.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 312, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, nw = 1800, level = 4, hpPct = 0.85, loc = Vector(6000, -4000, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, nw = 2000, level = 5, hpPct = 0.80, loc = Vector(-500, -500, 128) },
			-- Pos 3 core healthy and standing right at enemy Top lane front near Dire Top T1
			{ pid = 2, pos = 3, lane = LANE_TOP, nw = 1900, level = 4, hpPct = 0.65, loc = Vector(-5840, 5380, 128) },
			-- Pos 4 support staging outside Top side camp to pull
			{ pid = 3, pos = 4, lane = LANE_TOP, nw = 1200, level = 4, hpPct = 0.78, loc = Vector(-5270, 3870, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, nw = 1100, level = 4, hpPct = 0.80, loc = Vector(4300, -5400, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, lane = LANE_TOP, nw = 1600, level = 4, loc = Vector(-5200, 5950, 128) },
			{ pid = 6, pos = 2, lane = LANE_MID, nw = 2000, level = 5, loc = Vector(400, 400, 128) },
			{ pid = 7, pos = 3, lane = LANE_BOT, nw = 1800, level = 4, loc = Vector(6200, -3700, 128) },
			{ pid = 8, pos = 4, lane = LANE_BOT, nw = 1200, level = 4, loc = Vector(6300, -3500, 128) },
			{ pid = 9, pos = 5, lane = LANE_TOP, nw = 1100, level = 4, loc = Vector(-4900, 6000, 128) },
		},
		-- Simulate our Top wave just dying under enemy T1 so our laneFront snapped 5,500u back to base wave
		-- while enemy Top wave still stands near Dire Top T1 (-5275, 6036)!
		laneFrontAmount = {
			[TEAM_RADIANT] = { [LANE_TOP] = 0.14, [LANE_MID] = 0.45, [LANE_BOT] = 0.48 },
			[TEAM_DIRE]    = { [LANE_TOP] = 0.50, [LANE_MID] = 0.45, [LANE_BOT] = 0.48 },
		},
	})
	AssertFalse(w.Strategy.IsOnlyAllyHoldingLane(w.allies[4], LANE_TOP),
		"Must NOT falsely claim support is alone when healthy assigned lane core stands at enemy lane front")

	-- If the lane core actually dies, support MUST now be considered the sole lane holder!
	w.allies[3]._alive = false
	AssertTrue(w.Strategy.IsOnlyAllyHoldingLane(w.allies[4], LANE_TOP),
		"When lane core dies, support MUST become sole lane holder")
end)

Test({
	id = "R13-STACKPULL-RETREAT-EXEMPT",
	name = "R13: Support actively executing StackPull with 0 enemies nearby and >=35% HP does NOT panic-retreat from neutral creep hits",
	source = "R13 / retreat/retreat_desire.lua + aba_stack_pull.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 110, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, lane = LANE_BOT, nw = 900, level = 2, hpPct = 0.85, loc = Vector(5800, -4500, 128) },
			{ pid = 1, pos = 2, lane = LANE_MID, nw = 950, level = 3, hpPct = 0.85, loc = Vector(-400, -400, 128) },
			{ pid = 2, pos = 3, lane = LANE_TOP, nw = 900, level = 2, hpPct = 0.85, loc = Vector(-6100, 4200, 128) },
			{ pid = 3, pos = 4, lane = LANE_TOP, nw = 700, level = 2, hpPct = 0.85, loc = Vector(-6000, 4000, 128) },
			{ pid = 4, pos = 5, lane = LANE_BOT, nw = 650, level = 2, hpPct = 0.42, maxHp = 700, atkRange = 600, loc = Vector(4250, -5340, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, lane = LANE_TOP, nw = 900, level = 2, loc = Vector(-5500, 5600, 128) },
			{ pid = 6, pos = 2, lane = LANE_MID, nw = 950, level = 3, loc = Vector(400, 400, 128) },
			{ pid = 7, pos = 3, lane = LANE_BOT, nw = 900, level = 2, loc = Vector(6300, -3200, 128) },
			{ pid = 8, pos = 4, lane = LANE_BOT, nw = 700, level = 2, loc = Vector(6400, -3100, 128) },
			{ pid = 9, pos = 5, lane = LANE_TOP, nw = 650, level = 2, loc = Vector(-5300, 5700, 128) },
		},
		laneFrontAmount = {
			[TEAM_RADIANT] = { [LANE_TOP] = 0.42, [LANE_MID] = 0.45, [LANE_BOT] = 0.50 },
			[TEAM_DIRE]    = { [LANE_TOP] = 0.42, [LANE_MID] = 0.45, [LANE_BOT] = 0.35 },
		},
		neutralCreeps = {
			{ loc = Vector(3980, -5020, 136), hpPct = 1.0, maxHp = 320 },
			{ loc = Vector(4020, -5000, 136), hpPct = 1.0, maxHp = 380 },
		},
	})
	-- Activate StackPull task on Pos 5 at Bot Small Camp and simulate neutral creep damage
	local StackPull = require(GetScriptDirectory() .. '/FunLib/aba_stack_pull')
	local spDes = StackPull.GetDesire(w.allies[5])
	AssertGt(spDes, 0.70, string.format("Pos 5 must activate safelane small-camp pull when wave pushed (got %.2f)", spDes))
	w.allies[5]._recentlyDamagedByCreep = true

	local retDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertLt(retDes, 0.65,
		string.format("Active StackPull support at 42%% HP with 0 enemies must NOT panic-retreat (got %.2f)", retDes))
end)

Test({
	id = "R13-SYMMETRIC-HALF-COURT-SWAP",
	name = "R13: When Pos 1 is already in our_triangle and Pos 2 in our_safe, BOTH keep their current halves without crossing 10,000u",
	source = "R13 / strategy/control_zone.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 840, activeBotIdx = 1,
		allies = {
			-- Pos 1 already farming our_triangle (left of mid diagonal)
			{ pid = 0, pos = 1, nw = 5500, level = 10, hpPct = 0.90, loc = Vector(-4200, 800, 256) },
			-- Pos 2 already farming our_safe (right of mid diagonal)
			{ pid = 1, pos = 2, nw = 5600, level = 11, hpPct = 0.90, loc = Vector(1800, -4500, 256) },
			{ pid = 2, pos = 3, nw = 4800, level = 9, hpPct = 0.90, loc = Vector(-2000, 3500, 128) },
			{ pid = 3, pos = 4, nw = 3200, level = 8, hpPct = 0.90, loc = Vector(-1800, 3400, 128) },
			{ pid = 4, pos = 5, nw = 3000, level = 8, hpPct = 0.90, loc = Vector(-1600, 3300, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5200, level = 10, loc = Vector(4200, 1200, 256) },
			{ pid = 6, pos = 2, nw = 5300, level = 11, loc = Vector(2000, 2400, 256) },
			{ pid = 7, pos = 3, nw = 4500, level = 9, loc = Vector(3500, -500, 256) },
			{ pid = 8, pos = 4, nw = 3000, level = 8, loc = Vector(3600, -400, 256) },
			{ pid = 9, pos = 5, nw = 2800, level = 8, loc = Vector(4000, 1100, 256) },
		},
	})
	w.Strategy.UpdateTracker()
	local triCamp = Vector(-5000, -100, 256)
	local safeCamp = Vector(200, -5200, 256)

	local p1Tri = w.Strategy.GetCoreHalfSidePreference(w.allies[1], triCamp)
	local p1Safe = w.Strategy.GetCoreHalfSidePreference(w.allies[1], safeCamp)
	local p2Safe = w.Strategy.GetCoreHalfSidePreference(w.allies[2], safeCamp)
	local p2Tri = w.Strategy.GetCoreHalfSidePreference(w.allies[2], triCamp)

	AssertGt(p1Tri, 0, string.format("Pos 1 already in our_triangle should keep our_triangle (got %.0f)", p1Tri))
	AssertLt(p1Safe, 0, string.format("Pos 1 should NOT cross into Pos 2's occupied our_safe (got %.0f)", p1Safe))
	AssertGt(p2Safe, 0, string.format("Pos 2 already in our_safe should keep our_safe (got %.0f)", p2Safe))
	AssertLt(p2Tri, 0, string.format("Pos 2 should NOT cross into Pos 1's occupied our_triangle (got %.0f)", p2Tri))
end)

Test({
	id = "R13-PATCH742-ROSHAN-TORMENTOR-PHYSICS",
	name = "R13: Patch 7.42 Tormentor scales from DotaTime 0:00 with split aura, and Roshan scales armor + 20 HP/s regen",
	source = "R13 / strategy/tormentor_sim.lua + strategy/roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 900, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 7200, level = 12, hpPct = 1.0, maxHp = 1500, atkDmg = 140, spa = 0.9, loc = Vector(-7000, 6000, 128) },
			{ pid = 1, pos = 2, nw = 7400, level = 13, hpPct = 1.0, maxHp = 1450, atkDmg = 135, spa = 1.0, loc = Vector(-7050, 6020, 128) },
			{ pid = 2, pos = 3, nw = 6500, level = 12, hpPct = 1.0, maxHp = 1800, atkDmg = 115, spa = 1.2, loc = Vector(-7100, 6040, 128) },
			{ pid = 3, pos = 4, nw = 4500, level = 10, hpPct = 1.0, maxHp = 1200, atkDmg = 80, spa = 1.35, loc = Vector(-7120, 6060, 128) },
			{ pid = 4, pos = 5, nw = 4200, level = 10, hpPct = 1.0, maxHp = 1150, atkDmg = 75, spa = 1.35, loc = Vector(-7150, 6080, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6500, level = 11, loc = Vector(4000, 4000, 128) },
			{ pid = 6, pos = 2, nw = 6500, level = 11, loc = Vector(4100, 4000, 128) },
			{ pid = 7, pos = 3, nw = 6000, level = 11, loc = Vector(4200, 4000, 128) },
			{ pid = 8, pos = 4, nw = 4000, level = 9, loc = Vector(4300, 4000, 128) },
			{ pid = 9, pos = 5, nw = 4000, level = 9, loc = Vector(4400, 4000, 128) },
		},
	})
	-- 1. Tormentor exact Patch 7.42 stats at 15:00 (900s, 0 kills)
	local st15 = w.Strategy.GetTormentorStatsAtTime(900, false)
	AssertEq(st15.shieldMax, 4750, string.format("15m Tormentor shieldMax must be 4750 (got %.1f)", st15.shieldMax))
	AssertEq(st15.shieldRegen, 95, string.format("15m Tormentor shieldRegen must be 95 (got %.1f)", st15.shieldRegen))
	AssertTrue(math.abs(st15.reflectPct - 0.375) < 0.001,
		string.format("15m Tormentor reflectPct must be 0.375 (got %.4f)", st15.reflectPct))
	AssertEq(st15.auraDps, 50, string.format("15m Tormentor Shining auraDps must be 50 (got %.1f)", st15.auraDps))

	-- 2. Roshan exact Patch 7.42 armor scaling at 15:00: 30.0 + 0.4 * (15 + 1) = 36.4
	local r15 = w.Strategy.EvaluateRoshanSquadCanKill(w.allies, 900, false, true)
	AssertTrue(math.abs((r15.roshArmor or 0) - 36.4) < 0.05,
		string.format("15m Roshan armor must be 36.4 (got %.2f)", r15.roshArmor or -1))
	AssertEq(r15.roshHp, 7950, string.format("15m Roshan HP must be 7950 (got %.1f)", r15.roshHp))
end)

Test({
	id = "R13-NO-SOLO-DEEP-CAMPAIGN",
	name = "R13: Even on the active PushCampaign lane, a lone non-escape hero with >=3 alive enemies refuses walking solo across half-court",
	source = "R13 / typescript/bots/FunLib/push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 900, activeBotIdx = 1,
		allies = {
			-- Pos 1 arrived alone at Mid enemy side right next to laneFront; all 4 teammates are 5,000u away!
			{ pid = 0, pos = 1, nw = 6500, level = 10, hpPct = 0.85, loc = Vector(1200, 1100, 128) },
			{ pid = 1, pos = 2, nw = 6600, level = 11, hpPct = 0.85, loc = Vector(-4200, -4200, 128) },
			{ pid = 2, pos = 3, nw = 6000, level = 10, hpPct = 0.85, loc = Vector(-4400, -4000, 128) },
			{ pid = 3, pos = 4, nw = 4500, level = 9, hpPct = 0.85, loc = Vector(-4600, -3900, 128) },
			{ pid = 4, pos = 5, nw = 4200, level = 9, hpPct = 0.85, loc = Vector(-4700, -3800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 9, loc = Vector(3500, 3200, 128), visible = false },
			{ pid = 6, pos = 2, nw = 5600, level = 10, loc = Vector(3600, 3300, 128), visible = false },
			{ pid = 7, pos = 3, nw = 5200, level = 9, loc = Vector(3700, 3400, 128), visible = false },
			{ pid = 8, pos = 4, nw = 4000, level = 8, alive = false, loc = Vector(6500, 6200, 384) },
			{ pid = 9, pos = 5, nw = 3800, level = 8, loc = Vector(3800, 3500, 128), visible = false },
		},
		laneFrontAmount = {
			[TEAM_RADIANT] = { [LANE_TOP] = 0.45, [LANE_MID] = 0.65, [LANE_BOT] = 0.45 },
			[TEAM_DIRE]    = { [LANE_TOP] = 0.45, [LANE_MID] = 0.35, [LANE_BOT] = 0.45 },
		},
	})
	w.State.pushCampaign = {
		active = true, lane = LANE_MID, targetTier = 1, startedAt = 880,
		pushSquad = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true },
	}
	w.Strategy.UpdateTracker()
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	local des = PushDesire.GetPushDesire(w.allies[1], LANE_MID)
	AssertEq(des, 0,
		string.format("Lone hero with 0 allies near enemy-side laneFront & >=3 alive enemies must NOT solo-push (got %.2f reason=%s)", des, tostring(w.allies[1]._pushReason)))
end)

Test({
	id = "R13-NO-SOLO-DIVE-BEHIND-STANDING-TOWER",
	name = "R13: Lone hero refuses diving behind a standing enemy tower deep into enemy half to chase a non-lethal enemy when >=3 enemies are alive",
	source = "R13 / attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 900, activeBotIdx = 1,
		allies = {
			-- Lone Pos 1 standing near Dire Mid T1 (832, 848); teammates far away
			{ pid = 0, pos = 1, nw = 6800, level = 11, hpPct = 0.85, atkRange = 330, loc = Vector(750, 750, 128) },
			{ pid = 1, pos = 2, nw = 6500, level = 11, hpPct = 0.85, loc = Vector(-3500, -3500, 128) },
			{ pid = 2, pos = 3, nw = 6000, level = 10, hpPct = 0.85, loc = Vector(-3800, -3200, 128) },
			{ pid = 3, pos = 4, nw = 4500, level = 9, hpPct = 0.85, loc = Vector(-3900, -3100, 128) },
			{ pid = 4, pos = 5, nw = 4200, level = 9, hpPct = 0.85, loc = Vector(-4000, -3000, 128) },
		},
		enemies = {
			-- Enemy retreating deep behind standing Dire Mid T1 (832, 848) at (1850, 1800) with 45% HP
			{ pid = 5, pos = 1, nw = 5500, level = 9, hpPct = 0.45, loc = Vector(1850, 1800, 128) },
			{ pid = 6, pos = 2, nw = 5600, level = 10, loc = Vector(3500, 3500, 128), visible = false },
			{ pid = 7, pos = 3, nw = 5200, level = 9, loc = Vector(3600, 3400, 128), visible = false },
			{ pid = 8, pos = 4, nw = 4000, level = 8, loc = Vector(3700, 3300, 128), visible = false },
			{ pid = 9, pos = 5, nw = 3800, level = 8, loc = Vector(3800, 3200, 128), visible = false },
		},
	})
	w.Strategy.UpdateTracker()
	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	local st = NativeAttack.CreateState()
	local des = NativeAttack.GetDesire(w.allies[1], st)
	AssertEq(des, 0,
		string.format("Lone hero must NOT dive behind standing enemy Mid T1 for a 45%% HP enemy with 5 alive enemies (got %.2f)", des))
end)

Test({
	id = "R13-STICKY-REFILL-NO-PINGPONG",
	name = "R13: Non-sustain core at 33% HP skips neutral camp, enters sticky refill (>=0.80), and holds refill at 38% HP until >=78% HP",
	source = "R13 / retreat/retreat_desire.lua + farm/farm_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 14 * 60 + 20, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 3200, level = 8, maxHp = 1100, hpPct = 0.33, hpRegen = 4.0, loc = Vector(-3600, -3700, 128) },
			{ pid = 1, pos = 2, nw = 5000, level = 10, loc = Vector(-1500, -1400, 128) },
			{ pid = 2, pos = 3, nw = 4200, level = 9, loc = Vector(-5900, 3200, 128) },
			{ pid = 3, pos = 4, nw = 2800, level = 7, loc = Vector(-5600, 2900, 128) },
			{ pid = 4, pos = 5, nw = 2600, level = 7, loc = Vector(1800, -5800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 4400, level = 9, loc = Vector(2000, 4800, 128) },
			{ pid = 6, pos = 2, nw = 5000, level = 10, loc = Vector(1500, 1400, 128) },
			{ pid = 7, pos = 3, nw = 4000, level = 9, loc = Vector(5500, -3200, 128) },
			{ pid = 8, pos = 4, nw = 2800, level = 7, loc = Vector(5200, -3500, 128) },
			{ pid = 9, pos = 5, nw = 2600, level = 7, loc = Vector(1800, 5000, 128) },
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
	local retMod = w.loadMode("mode_retreat_generic.lua")
	local retDes = retMod.GetDesire()
	AssertGe(retDes, 0.80, string.format("33%% HP non-sustain core must enter sticky fountain refill (got RET=%.2f)", retDes))
	AssertLt(farmDes, 0.35, string.format("33%% HP non-sustain core must NOT dive neutral camps (got FARM=%.2f)", farmDes))
	AssertGt(retDes, farmDes, string.format("Sticky refill must beat FARM at 33%% HP (RET=%.2f vs FARM=%.2f)", retDes, farmDes))

	-- Tick HP up to 38% while walking back: sticky refill MUST hold instead of ping-ponging back into jungle!
	w.allies[1]._hp = math.floor(w.allies[1]._maxHp * 0.38)
	local retDesMid = retMod.GetDesire()
	AssertGe(retDesMid, 0.80, string.format("Sticky refill must hold at 38%% HP without ping-ponging (got %.2f)", retDesMid))

	-- Once healed to 82% HP, sticky refill MUST release cleanly!
	w.allies[1]._hp = math.floor(w.allies[1]._maxHp * 0.82)
	local retDesFull = retMod.GetDesire()
	AssertLt(retDesFull, 0.40, string.format("Sticky refill must release once >=78%% HP (got %.2f)", retDesFull))
end)

Test({
	id = "R13-TORMENTOR-NO-UNNECESSARY-REFILL",
	name = "R13: Tormentor gather does NOT send fast-regen 42% HP support or distant 100% HP / 12% MP support hiking 8000u to Fountain",
	source = "R13 / strategy/tormentor_sim.lua + tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 21 * 60, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, nw = 9500, level = 14, hpPct = 0.95, maxHp = 1550, atkDmg = 185, spa = 0.52, loc = Vector(-100, -6200, 128) },
			{ pid = 1, pos = 2, nw = 9800, level = 15, hpPct = 0.95, maxHp = 1600, atkDmg = 195, spa = 0.62, loc = Vector(-120, -6220, 128) },
			{ pid = 2, pos = 3, nw = 8800, level = 14, hpPct = 1.00, maxHp = 1850, atkDmg = 145, spa = 0.85, loc = Vector(-80, -6250, 128) },
			-- Pos 4 with fast natural HP regen (16/s) at 42% HP near Bot T2
			{ pid = 3, pos = 4, nw = 5200, level = 11, hpPct = 0.42, mpPct = 0.85, hpRegen = 16.0, maxHp = 1200, atkDmg = 85, spa = 1.10, loc = Vector(200, -4800, 128) },
			-- Pos 5 at 100% HP, 12% MP, 8500u from Fountain
			{ pid = 4, pos = 5, nw = 4800, level = 11, hpPct = 1.00, mpPct = 0.12, maxHp = 1150, atkDmg = 80, spa = 1.15, loc = Vector(400, -3500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8000, level = 13, loc = Vector(-4500, 4800, 128) },
			{ pid = 6, pos = 2, nw = 8000, level = 13, loc = Vector(1500, 5200, 128) },
			{ pid = 7, pos = 3, nw = 7500, level = 12, loc = Vector(3500, 3500, 128) },
			{ pid = 8, pos = 4, nw = 4500, level = 10, loc = Vector(2500, 3200, 128) },
			{ pid = 9, pos = 5, nw = 4200, level = 10, loc = Vector(2200, 3800, 128) },
		},
	})
	w.allies[4].GetHealthRegen = function() return 16.0 end
	w.State.tormentorDriverLastTick = 21 * 60
	local dec4 = w.Strategy.EvaluateTormentorDecision(w.allies[4])
	local dec5 = w.Strategy.EvaluateTormentorDecision(w.allies[5])
	AssertTrue(dec4.active and dec5.active, "Tormentor decision should be active for healthy 5-man squad at 21m")
	AssertFalse(dec4.needHeal, "Fast-regen (16/s) 42% HP support must NOT hike 8000u to Fountain during Tormentor gather")
	AssertFalse(dec5.needHeal, "100% HP support 8500u from Fountain with 12% MP must NOT hike to Fountain during Tormentor gather")
end)

Test({
	id = "R13-WARD-SPOTS-AVAILABLE-IN-FOG",
	name = "R13: Curated mid-game Observer & Sentry ward spots remain eligible in Fog of War (IsLocationPassable=false) and deduplicate recently planted spots",
	source = "R13 / aba_ward_utility.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 22 * 60 + 40, activeBotIdx = 5 })
	local origPassable = _G.IsLocationPassable
	_G.IsLocationPassable = function() return false end
	local W = require(GetScriptDirectory() .. '/FunLib/aba_ward_utility')
	local obsSpots = W.GetAvailabeObserverWardSpots(w.allies[5])
	local senSpots = W.GetPossibleSentryWardSpots(w.allies[5])
	AssertGe(#obsSpots, 6, string.format("Must expose >=6 Observer ward spots even when Fog/pillars return IsLocationPassable=false (got %d)", #obsSpots))
	AssertGe(#senSpots, 4, string.format("Must expose >=4 Sentry ward spots even when Fog/pillars return IsLocationPassable=false (got %d)", #senSpots))

	-- Team-shared recent plant marker immediately prevents double-warding the exact same spot
	local firstLoc = obsSpots[1].location
	W.MarkSpotRecentlyPlanted(firstLoc, true, 22 * 60 + 40)
	AssertTrue(W.IsSpotRecentlyPlanted(firstLoc, true, 1200, 14.0), "Recently planted ward spot must be deduplicated team-wide")
	_G.IsLocationPassable = origPassable
end)

Test({
	id = "R13-MIDGAME-3MAN-INVADE-SLIGHT-DEFICIT",
	name = "R13: At 20m with slight -1.5k deficit and fogged enemies, Pos 3/4/5 squad with solid CC launches invade_jungle instead of stalling passively",
	source = "R13 / strategy/gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 20 * 60, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 6800, level = 12, loc = Vector(1200, -4500, 128) },
			{ pid = 1, pos = 2, nw = 7400, level = 14, loc = Vector(-2500, -2500, 128) },
			{ pid = 2, pos = 3, nw = 7200, level = 13, hpPct = 0.95, mpPct = 0.70, stunDur = 3.2, loc = Vector(-2800, 3400, 128) },
			{ pid = 3, pos = 4, nw = 4800, level = 11, hpPct = 0.95, mpPct = 0.80, stunDur = 4.5, loc = Vector(-3000, 3200, 128) },
			{ pid = 4, pos = 5, nw = 4400, level = 10, hpPct = 0.95, mpPct = 0.20, stunDur = 2.5, loc = Vector(-2900, 3300, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8200, level = 13, canBeSeen = false, lastSeenAgo = 12, loc = Vector(2200, 3800, 128) },
			{ pid = 6, pos = 2, nw = 7600, level = 13, canBeSeen = false, lastSeenAgo = 12, loc = Vector(1800, 4200, 128) },
			{ pid = 7, pos = 3, nw = 7000, level = 12, canBeSeen = false, lastSeenAgo = 12, loc = Vector(4200, -500, 128) },
			{ pid = 8, pos = 4, nw = 4800, level = 10, canBeSeen = false, lastSeenAgo = 12, loc = Vector(4500, -300, 128) },
			{ pid = 9, pos = 5, nw = 4500, level = 10, canBeSeen = false, lastSeenAgo = 12, loc = Vector(2400, 4000, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true, [TOWER_BOT_1] = true } },
	})
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertTrue(order ~= nil and order.active and order.kind == "invade_jungle",
		"Full-alive team at -1.5k with fogged enemies must launch Pos 3/4/5 invade_jungle (got active=" .. tostring(order and order.active) .. ", kind=" .. tostring(order and order.kind) .. ")")
	AssertTrue(order.squadCount <= 4, string.format("Slight-deficit invade must not pull all 5 heroes off core farm (got squadCount=%d)", order.squadCount or 0))
end)

Test({
	id = "R13-NO-EARLY-INVADE-ALL-ENEMY-T1-UP",
	name = "R13: When all 6 enemy outer towers still stand (instant TP collapse), an even 3-man squad requires extra power/Pos 2 instead of diving into enemy triangle",
	source = "R13 / strategy/gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 13 * 60 + 10, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 3400, level = 8, hpPct = 0.50, loc = Vector(4300, -6500, 128) },
			{ pid = 1, pos = 2, nw = 4300, level = 9, hpPct = 0.42, loc = Vector(-900, -700, 128) },
			{ pid = 2, pos = 3, nw = 4000, level = 8, hpPct = 1.00, mpPct = 0.85, stunDur = 1.5, loc = Vector(2500, -1000, 128) },
			{ pid = 3, pos = 4, nw = 2900, level = 7, hpPct = 1.00, mpPct = 0.85, stunDur = 2.0, loc = Vector(2500, -1050, 128) },
			{ pid = 4, pos = 5, nw = 2300, level = 6, hpPct = 1.00, mpPct = 0.85, stunDur = 1.5, loc = Vector(2500, -1100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 3200, level = 8, canBeSeen = false, lastSeenAgo = 10, loc = Vector(6500, 6000, 128) },
			{ pid = 6, pos = 2, nw = 5500, level = 10, canBeSeen = false, lastSeenAgo = 10, loc = Vector(700, 3600, 128) },
			{ pid = 7, pos = 3, nw = 3500, level = 8, canBeSeen = false, lastSeenAgo = 10, loc = Vector(2400, 800, 128) },
			{ pid = 8, pos = 4, nw = 3200, level = 7, canBeSeen = false, lastSeenAgo = 10, loc = Vector(3700, 750, 128) },
			{ pid = 9, pos = 5, nw = 2200, level = 6, canBeSeen = false, lastSeenAgo = 10, loc = Vector(-3700, 7800, 128) },
		},
		deadTowers = {},
	})
	local order = w.Strategy.GetBotGankOrder(w.allies[3])
	AssertFalse(order ~= nil and order.active and order.kind == "invade_jungle",
		"Even 3-man squad must NOT launch enemy triangle invasion while all 6 enemy outer towers still stand")
end)

Test({
	id = "R13-NO-RALLY-CONCEDED-OUTER-SUICIDE",
	name = "R13: Attack rally respects conceded outer towers and does not pull 40-58% HP or solo heroes into a losing 4-5 man outer push",
	source = "R13 / strategy/tower_defense.lua + attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 14 * 60 + 40, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 3800, level = 8, hpPct = 0.40, loc = Vector(-3350, -3000, 128) },
			{ pid = 1, pos = 2, nw = 4700, level = 10, hpPct = 0.58, loc = Vector(-3950, -2450, 128) },
			{ pid = 2, pos = 3, nw = 4400, level = 9, hpPct = 0.78, loc = Vector(-3200, -2600, 128) },
			{ pid = 3, pos = 4, nw = 2900, level = 7, hpPct = 0.25, activeMode = BOT_MODE_RETREAT, recentlyDamagedByHero = true, loc = Vector(-2250, -2140, 128) },
			{ pid = 4, pos = 5, nw = 2500, level = 7, hpPct = 0.75, loc = Vector(5200, -3700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 3300, level = 8, hpPct = 0.90, loc = Vector(-2150, -2160, 128) },
			{ pid = 6, pos = 2, nw = 5800, level = 11, hpPct = 1.00, loc = Vector(-1500, -1700, 128) },
			{ pid = 7, pos = 3, nw = 4300, level = 9, hpPct = 0.78, loc = Vector(-2320, -1910, 128) },
			{ pid = 8, pos = 4, nw = 4000, level = 8, hpPct = 0.65, loc = Vector(-2270, -2085, 128) },
			{ pid = 9, pos = 5, nw = 2500, level = 7, hpPct = 0.50, loc = Vector(-1575, 7200, 128) },
		},
	})
	local midT2 = GetTower(TEAM_RADIANT, TOWER_MID_2)
	w.State.undefendable[LANE_MID] = { untilTime = 14 * 60 + 54, tower = midT2 }
	AssertTrue(w.Strategy.IsLocationNearUndefendableTower(Vector(-2250, -2140, 128), 2100),
		"Fight location next to conceded outer tower must be flagged undefendable")
	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	local desCarry = NativeAttack.GetDesire(w.allies[1], NativeAttack.CreateState())
	local desOff = NativeAttack.GetDesire(w.allies[3], NativeAttack.CreateState())
	AssertLe(desCarry, 0.05, string.format("40%% HP carry must NOT rally into conceded 4-man outer push (got %.2f)", desCarry))
	AssertLe(desOff, 0.05, string.format("Healthy offlaner must NOT rally into conceded 4-man outer push (got %.2f)", desOff))
end)

Test({
	id = "R13-NO-DROPOFF-OWN-HG-INTO-SIEGE",
	name = "R13: High-Ground defenders detect downhill drop-off via terrain elevation and refuse walking down T3 ramp into >=2 sieging enemies",
	source = "R13 / strategy/tower_defense.lua + attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 19 * 60 + 40, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 5500, level = 11, hpPct = 1.00, loc = Vector(-6100, -3800, 256) },
			{ pid = 1, pos = 2, nw = 6600, level = 13, hpPct = 1.00, loc = Vector(200, 300, 128) },
			{ pid = 2, pos = 3, nw = 5800, level = 11, hpPct = 0.97, atkRange = 150, loc = Vector(-6580, -3420, 256) },
			{ pid = 3, pos = 4, nw = 4100, level = 10, hpPct = 1.00, loc = Vector(-6440, -3200, 256) },
			{ pid = 4, pos = 5, nw = 3300, level = 9, hpPct = 1.00, loc = Vector(-6150, -3650, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5400, level = 11, hpPct = 1.00, loc = Vector(1100, 400, 128) },
			{ pid = 6, pos = 2, nw = 8200, level = 14, hpPct = 1.00, loc = Vector(-6460, -2300, 128) },
			{ pid = 7, pos = 3, nw = 6400, level = 12, hpPct = 0.65, loc = Vector(-6300, -2550, 128) },
			{ pid = 8, pos = 4, nw = 6500, level = 12, hpPct = 1.00, loc = Vector(-6100, -2100, 128) },
			{ pid = 9, pos = 5, nw = 3900, level = 10, hpPct = 1.00, loc = Vector(-6200, -2000, 128) },
		},
	})
	local origH = _G.GetHeightLevel
	_G.GetHeightLevel = function(v) return (v ~= nil and v.z ~= nil and v.z >= 250) and 2 or 1 end
	AssertTrue(w.Strategy.IsDroppingOffOwnHighGround(w.allies[3], Vector(-6300, -2550, 128)),
		"Defender on HG plateau (z=256) targeting low-ground sieger (z=128) outside T3 must trigger IsDroppingOffOwnHighGround")
	AssertFalse(w.Strategy.IsDroppingOffOwnHighGround(w.allies[3], Vector(-6500, -3500, 256)),
		"Defender staying on HG plateau (z=256) must NOT trigger IsDroppingOffOwnHighGround")
	local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')
	local st = NativeAttack.CreateState()
	st.targetUnit = w.enemies[3]
	local movedTo = nil
	w.allies[3].Action_MoveToLocation = function(_, loc) movedTo = loc end
	NativeAttack.Think(w.allies[3], st)
	AssertTrue(movedTo ~= nil and movedTo.y < -3420,
		string.format("Melee defender on Top T3 HG must step back toward Ancient rather than walking downhill into 4 siegers (movedTo=%s)", tostring(movedTo and movedTo.y)))
	_G.GetHeightLevel = origH
end)

Test({
	id = "R13-HG-COMBAT-RELEASES-THREAT-CORE-TP",
	name = "R13: Threat-lane core exemption holds while T3 siege is unengaged, then releases immediately for TP-ready core the instant HG defenders take hero damage",
	source = "R13 / strategy/organic_macro.lua + tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 19 * 60 + 45, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 5500, level = 11, hpPct = 1.00, loc = Vector(-6100, -3800, 256) },
			{ pid = 1, pos = 2, nw = 6700, level = 13, hpPct = 1.00, canTP = true, loc = Vector(200, 300, 128) },
			{ pid = 2, pos = 3, nw = 5800, level = 11, hpPct = 0.95, loc = Vector(-6550, -3400, 256) },
			{ pid = 3, pos = 4, nw = 4100, level = 10, hpPct = 0.95, loc = Vector(-6440, -3350, 256) },
			{ pid = 4, pos = 5, nw = 3300, level = 9, hpPct = 1.00, loc = Vector(-6150, -3650, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 11, loc = Vector(1200, 400, 128) },
			{ pid = 6, pos = 2, nw = 8300, level = 14, loc = Vector(-6460, -2400, 128) },
			{ pid = 7, pos = 3, nw = 6500, level = 12, loc = Vector(-6250, -2500, 128) },
			{ pid = 8, pos = 4, nw = 6500, level = 12, loc = Vector(-6100, -2100, 128) },
			{ pid = 9, pos = 5, nw = 3900, level = 10, loc = Vector(-6200, -2000, 128) },
		},
	})
	w.Strategy.UpdateTracker()
	local exBefore = w.Strategy.GetHGThreatLaneCorePid(LANE_TOP)
	AssertEq(exBefore, 1, "Before HG combat erupts, distant TP-ready Pos 2 core should stay exempted on threat lane")

	-- Simulate HG defender taking hero damage -> exemption must release immediately so Pos 2 TPs home!
	w.allies[3].WasRecentlyDamagedByAnyHero = function() return true end
	local exAfter = w.Strategy.GetHGThreatLaneCorePid(LANE_TOP)
	AssertEq(exAfter, nil, "Once HG defender is actively damaged by enemy hero, TP-ready core exemption MUST release immediately")
end)

Test({
	id = "R13-TORMENTOR-GATHER-ALLOWS-APPROACHING-5TH",
	name = "R13: Tormentor gather with 3-4 bots already at staging tower and the final teammate actively walking in does NOT abort prematurely at 70s",
	source = "R13 / strategy/tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 16 * 60 + 18, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 5500, level = 10, hpPct = 1.00, loc = Vector(-6400, 1900, 128) },
			{ pid = 1, pos = 2, nw = 5600, level = 11, hpPct = 0.85, loc = Vector(-6250, 2050, 128) },
			{ pid = 2, pos = 3, nw = 4800, level = 10, hpPct = 0.82, loc = Vector(-6300, 2100, 128) },
			{ pid = 3, pos = 4, nw = 3200, level = 9,  hpPct = 1.00, loc = Vector(-6200, 1980, 128) },
			-- 5th teammate is actively walking up (~2200u from staging tower, within approachingBotNearby!)
			{ pid = 4, pos = 5, nw = 3100, level = 8,  hpPct = 1.00, loc = Vector(-4400, 1200, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5200, level = 10, loc = Vector(3000, 3000, 128) },
			{ pid = 6, pos = 2, nw = 5500, level = 11, loc = Vector(3200, 3100, 128) },
			{ pid = 7, pos = 3, nw = 5000, level = 10, loc = Vector(3400, 3200, 128) },
			{ pid = 8, pos = 4, nw = 3600, level = 9,  loc = Vector(3500, 3300, 128) },
			{ pid = 9, pos = 5, nw = 3200, level = 8,  loc = Vector(3600, 3400, 128) },
		},
	})
	w.State.tormentorLockActive = true
	w.State.tormentorStage = "gather"
	w.State.tormentorWindowOpenedAt = 15 * 60 + 5
	w.State.tormentorGatherStartedAt = 15 * 60 + 5
	w.State.tormentorDriverLastTick = 16 * 60 + 18
	local lockLv = w.Strategy.GetTormentorLockLevel()
	AssertEq(lockLv, "hard", "Gather lock at 73s elapsed must NOT prematurely trip failsafe while squad is still assembling (<94s)")
end)

Test({
	id = "R13-ROSHAN-MIDGAME-WINDOW-NO-BLACKOUT",
	name = "R13: Even/slightly-behind (-2k) team at 33m with 2 dead enemies and 85s left before pit shift starts Roshan instead of blacking out 38% of every cycle",
	source = "R13 / strategy/roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 33 * 60 + 35, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 14500, level = 19, maxHp = 2100, armor = 18, atkDmg = 210, spa = 0.52, hpPct = 1.00, canTP = true, loc = Vector(-2000, -1500, 128) },
			{ pid = 1, pos = 2, nw = 13200, level = 18, maxHp = 2000, armor = 14, atkDmg = 185, spa = 0.62, hpPct = 1.00, canTP = true, loc = Vector(-2200, -1400, 128) },
			{ pid = 2, pos = 3, nw = 10000, level = 15, maxHp = 2300, armor = 16, atkDmg = 135, spa = 0.85, hpPct = 0.95, canTP = true, loc = Vector(-1800, -1600, 128) },
			{ pid = 3, pos = 4, nw = 7800,  level = 14, maxHp = 1500, armor = 10, atkDmg = 85,  spa = 1.10, hpPct = 0.95, canTP = true, loc = Vector(-2400, -1700, 128) },
			{ pid = 4, pos = 5, nw = 6000,  level = 13, maxHp = 1400, armor = 10, atkDmg = 75,  spa = 1.15, hpPct = 1.00, canTP = true, loc = Vector(-2100, -1800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11800, level = 17, alive = false, respawnRemaining = 34, loc = Vector(6500, 6200, 384) },
			{ pid = 6, pos = 2, nw = 14000, level = 18, alive = false, respawnRemaining = 36, loc = Vector(6500, 6200, 384) },
			{ pid = 7, pos = 3, nw = 11300, level = 18, loc = Vector(4000, 3800, 128) },
			{ pid = 8, pos = 4, nw = 6400,  level = 12, loc = Vector(4200, 3600, 128) },
			{ pid = 9, pos = 5, nw = 8500,  level = 14, loc = Vector(4300, 3500, 128) },
		},
	})
	w.Strategy.UpdateTracker()
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertTrue(dec ~= nil and dec.active,
		string.format("Full-alive team at 33:35 (85s before pit shift) with 2 dead enemies must start Roshan (got active=%s reason=%s)", tostring(dec and dec.active), tostring(dec and dec.reason)))
end)

Test({
	id = "R13-AEGIS-OUTER-T2-PRESTAGE-HG",
	name = "R13: Against a 5-man enemy Aegis march on an outer T2 (without >=6k lead), team concedes T2 and pre-stages behind High Ground T3",
	source = "R13 / strategy/tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 38 * 60 + 5, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 14500, level = 20, canTP = true, loc = Vector(-2400, -6300, 128) },
			{ pid = 1, pos = 2, nw = 13500, level = 18, canTP = true, loc = Vector(-6500, -4500, 256) },
			{ pid = 2, pos = 3, nw = 10800, level = 16, canTP = true, loc = Vector(-200, 200, 128) },
			{ pid = 3, pos = 4, nw = 8000,  level = 14, canTP = true, loc = Vector(-6000, -2500, 128) },
			{ pid = 4, pos = 5, nw = 6200,  level = 13, canTP = true, loc = Vector(2000, -4800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 12300, level = 18, loc = Vector(0, -6220, 128) },
			{ pid = 6, pos = 2, nw = 15900, level = 19, loc = Vector(-100, -6180, 128) },
			{ pid = 7, pos = 3, nw = 13400, level = 18, hasAegis = true, loc = Vector(-800, -6350, 128) },
			{ pid = 8, pos = 4, nw = 7100,  level = 13, loc = Vector(-550, -6280, 128) },
			{ pid = 9, pos = 5, nw = 8800,  level = 15, loc = Vector(-200, -6220, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true } },
	})
	w.Strategy.UpdateTracker()
	local botT2 = GetTower(TEAM_RADIANT, TOWER_BOT_2)
	local ev = w.Strategy.EvaluateTowerDefense(w.allies[3], LANE_BOT, botT2, 2)
	AssertEq(ev.decision, "prestage_hg",
		string.format("5-man enemy Aegis push on outer Bot T2 must concede T2 and prestage_hg behind Bot T3 (got %s)", tostring(ev.decision)))
	AssertTrue(ev.undefendable, "Outer Bot T2 vs 5-man enemy Aegis must be marked undefendable")
end)

Test({
	id = "R13-NO-LOW-HP-ORGANIC-FORWARD-PUSH",
	name = "R13: Non-sustain core at 32% HP yields forward organic push (0.0) for fountain refill, while uncontested counter_push keeps its push desire",
	source = "R13 / push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 15 * 60 + 20, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 5200, level = 10, hpPct = 0.32, loc = Vector(-3200, -3200, 128) },
			{ pid = 1, pos = 2, nw = 5800, level = 11, hpPct = 0.90, loc = Vector(-200, -200, 128) },
			{ pid = 2, pos = 3, nw = 5000, level = 10, hpPct = 0.90, loc = Vector(-100, -100, 128) },
			{ pid = 3, pos = 4, nw = 3800, level = 9,  hpPct = 0.90, loc = Vector(-150, -150, 128) },
			{ pid = 4, pos = 5, nw = 3500, level = 9,  hpPct = 0.90, loc = Vector(-250, -250, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5000, level = 10, loc = Vector(4500, 4500, 128) },
			{ pid = 6, pos = 2, nw = 5200, level = 10, loc = Vector(4600, 4500, 128) },
			{ pid = 7, pos = 3, nw = 4800, level = 9,  loc = Vector(4700, 4500, 128) },
			{ pid = 8, pos = 4, nw = 3600, level = 8,  loc = Vector(4800, 4500, 128) },
			{ pid = 9, pos = 5, nw = 3400, level = 8,  loc = Vector(4900, 4500, 128) },
		},
		laneFrontAmount = {
			[TEAM_RADIANT] = { [LANE_TOP] = 0.48, [LANE_MID] = 0.55, [LANE_BOT] = 0.48 },
			[TEAM_DIRE]    = { [LANE_TOP] = 0.52, [LANE_MID] = 0.45, [LANE_BOT] = 0.52 },
		},
	})
	local origEval = w.Strategy.EvaluateOrganicLanePush
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	w.Strategy.EvaluateOrganicLanePush = function()
		return { allow = true, mode = "local_outnumber", desire = 0.92, reason = "organic_mid" }
	end
	local desFwd = PushDesire.GetPushDesire(w.allies[1], LANE_MID)
	AssertEq(desFwd, 0, string.format("32%% HP non-sustain core 3000u from Mid must yield forward organic push (got %.2f)", desFwd))

	w.Strategy.EvaluateOrganicLanePush = function()
		return { allow = true, mode = "counter_push", desire = 0.92, reason = "counter_push" }
	end
	local desCounter = PushDesire.GetPushDesire(w.allies[1], LANE_BOT)
	AssertGe(desCounter, 0.85, string.format("32%% HP core on uncontested counter_push must keep push desire (got %.2f)", desCounter))
	w.Strategy.EvaluateOrganicLanePush = origEval
end)

Test({
	id = "R13-ROSHAN-EARLY-BATTERED-2CORES",
	name = "R13: Committed Roshan aborts cleanly via squad_battered once 2 pit cores drop <34% HP with >25% Roshan HP left instead of letting a 46% carry solo-bleed",
	source = "R13 / strategy/roshan.lua",
}, function()
	local pitLoc = Vector(2860, -2765, 64)
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 26 * 60 + 40, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 7400, level = 13, hpPct = 0.46, loc = Vector(2400, -2550, 64) },
			{ pid = 1, pos = 2, nw = 9000, level = 15, hpPct = 0.28, loc = Vector(2200, -2300, 64) },
			{ pid = 2, pos = 3, nw = 9700, level = 15, hpPct = 0.22, loc = Vector(2300, -2400, 64) },
			{ pid = 3, pos = 4, nw = 5000, level = 11, alive = false, respawnRemaining = 20, loc = Vector(-6900, -6500, 384) },
			{ pid = 4, pos = 5, nw = 5700, level = 12, hpPct = 1.00, atkDmg = 65, spa = 1.35, atkRange = 600, loc = Vector(2250, -2150, 64) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7600, level = 13, loc = Vector(-1500, -1200, 128) },
			{ pid = 6, pos = 2, nw = 10000, level = 16, alive = false, respawnRemaining = 20, loc = Vector(6500, 6000, 384) },
			{ pid = 7, pos = 3, nw = 6600, level = 13, loc = Vector(-1800, -1500, 128) },
			{ pid = 8, pos = 4, nw = 5200, level = 11, loc = Vector(-1700, -1500, 128) },
			{ pid = 9, pos = 5, nw = 4700, level = 11, loc = Vector(-1800, -1400, 128) },
		},
	})
	w.State.roshanCampaign = {
		active = true, startedAt = 26 * 60, startPitSide = "bot", reason = "rosh_temp_adv",
		stage = "attack", attackStartedAt = 26 * 60 + 5, gatherStartedAt = 26 * 60, healFlags = {},
	}
	w.State.roshanLiveUnit = {
		IsNull = function() return false end,
		IsAlive = function() return true end,
		CanBeSeen = function() return true end,
		IsBuilding = function() return false end,
		GetTeam = function() return TEAM_NEUTRAL end,
		GetLocation = function() return pitLoc end,
		GetHealth = function() return 4800 end,
		GetMaxHealth = function() return 9380 end,
	}
	w.Strategy.UpdateTracker()
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertFalse(dec.active, string.format("Roshan must abort cleanly once 2 pit cores drop <34%% HP with 51%% Roshan HP left (got active=%s reason=%s)", tostring(dec.active), tostring(dec.reason)))
	AssertEq(dec.reason, "squad_battered", "Abort reason must be squad_battered")
end)

Test({
	id = "R13-REBALANCER-PICKUP-SLOT-HOLD",
	name = "R13: Inventory rebalancer must NOT refill an empty main slot during active high-priority pickup reservation window",
	source = "R13 / purchase/inventory_rebalancer.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 1700, activeBotIdx = 1 })
	local Rebal = dofile("bots/FunLib/purchase/inventory_rebalancer.lua")
	local swaps = 0
	local bpFiller = { IsNull = function() return false end, GetName = function() return "generic_bp_filler" end }
	local bot1 = w.allies[1]
	bot1.GetItemInSlot = function(_, s)
		if s == 6 then return bpFiller end
		return nil
	end
	bot1.ActionImmediate_SwapItems = function() swaps = swaps + 1; return true end
	bot1._pickupEmptyMainSlotUntil = 1703.5
	local didHold = Rebal.RebalanceInventory(bot1, { currentTime = 1701.0, botMode = BOT_MODE_ROSHAN })
	AssertFalse(didHold, "RebalanceInventory must hold empty main slot open while pickup reservation is active")
	AssertEq(swaps, 0, "Zero ping-pong swaps allowed during active pickup reservation window")
	local didAfter = Rebal.RebalanceInventory(bot1, { currentTime = 1705.0, botMode = BOT_MODE_FARM })
	AssertTrue(didAfter and swaps == 1, "After pickup window expires, rebalancer resumes normal empty-main promotion")
end)

Test({
	id = "R13-ORGANIC-NO-GANK-HIJACK-OR-BLIND-T1",
	name = "R13: Organic local_outnumber must NOT hijack an active hunt squad or send support/offlane trios blind into fog-covered full-HP T1",
	source = "R13 / strategy/organic_macro.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 960, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 3500, level = 8,  loc = Vector(5400, -4900, 128) },
			{ pid = 1, pos = 2, nw = 5000, level = 10, loc = Vector(-3000, -200, 128) },
			{ pid = 2, pos = 3, nw = 5900, level = 10, loc = Vector(-400, -300, 128) },
			{ pid = 3, pos = 4, nw = 3900, level = 9,  loc = Vector(-650, -550, 128) },
			{ pid = 4, pos = 5, nw = 2500, level = 8,  loc = Vector(-700, -500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 3300, level = 7,  loc = Vector(-4700, 2500, 128), lastSeenAgo = 14.0, visible = false },
			{ pid = 6, pos = 2, nw = 7300, level = 12, loc = Vector(-3900, 4000, 128), lastSeenAgo = 15.0, visible = false },
			{ pid = 7, pos = 3, nw = 3600, level = 7,  loc = Vector(6400, 5800, 128),  lastSeenAgo = 16.0, visible = false },
			{ pid = 8, pos = 4, nw = 2850, level = 8,  loc = Vector(650, 550, 128),    lastSeenAgo = 1.0,  visible = true },
			{ pid = 9, pos = 5, nw = 3700, level = 7,  loc = Vector(-3800, 3300, 128), lastSeenAgo = 14.0, visible = false },
		},
		laneFrontLoc = { [TEAM_RADIANT] = { [LANE_MID] = Vector(-200, -150, 128) } },
	})
	local orgBlind = w.Strategy.EvaluateOrganicLanePush(w.allies[3], LANE_MID)
	AssertFalse(orgBlind.allow, string.format("Coreless Pos 3/4/5 trio must NOT push full-HP Mid T1 blind into 4-in-fog via local_outnumber (got mode=%s)", tostring(orgBlind.mode)))

	-- Even with Pos 1 present at Mid, an active hunt_hero squad member must NOT be hijacked by local_outnumber!
	w.allies[1].loc = Vector(-350, -250, 128)
	w.State.gankPlan = { kind = "hunt_hero", squad = { [2] = true, [3] = true, [4] = true }, expiresAt = 990 }
	local orgHijack = w.Strategy.EvaluateOrganicLanePush(w.allies[3], LANE_MID)
	AssertFalse(orgHijack.allow, "Active hunt_hero squad member must NOT be hijacked by local_outnumber push")
end)

Test({
	id = "R13-NO-OUTSIDE-3V4-SUICIDE-OR-SQUISHY-FEED",
	name = "R13: Behind 3v4 outside own HG with suicide local fight must reject Attack and strictly peel via Retreat (>0.95)",
	source = "R13 / attack/native_attack.lua & retreat/retreat_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 2170, activeBotIdx = 5,
		allies = {
			{ pid = 0, pos = 1, nw = 12400, level = 18, loc = Vector(-6200, -3300, 128) },
			{ pid = 1, pos = 2, nw = 10700, level = 16, hpPct = 0.74, activeMode = BOT_MODE_ATTACK, loc = Vector(-1500, -4200, 128) },
			{ pid = 2, pos = 3, nw = 13700, level = 20, alive = false, respawnRemaining = 18, loc = Vector(-6900, -6500, 384) },
			{ pid = 3, pos = 4, nw = 7100,  level = 14, hpPct = 0.54, activeMode = BOT_MODE_ATTACK, loc = Vector(-1050, -4050, 128) },
			{ pid = 4, pos = 5, nw = 8600,  level = 17, hpPct = 0.31, loc = Vector(-1250, -3950, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11700, level = 16, hpPct = 0.90, loc = Vector(-1350, -3600, 128) },
			{ pid = 6, pos = 2, nw = 18000, level = 21, hpPct = 0.92, loc = Vector(-1500, -3700, 128) },
			{ pid = 7, pos = 3, nw = 12200, level = 18, hpPct = 0.90, loc = Vector(6500, 6000, 128) },
			{ pid = 8, pos = 4, nw = 9600,  level = 17, hpPct = 0.95, loc = Vector(-1100, -3550, 128) },
			{ pid = 9, pos = 5, nw = 8500,  level = 14, hpPct = 1.00, loc = Vector(-1000, -3650, 128) },
		},
	})
	local Atk = dofile("bots/FunLib/attack/native_attack.lua")
	local atkDes = Atk.GetDesire(w.allies[5], Atk.CreateState())
	AssertLe(atkDes, 0.05, string.format("31%% HP support in behind 3v4 suicide jungle clash must NOT commit Attack (got %.2f)", atkDes))
	local retDes = w.loadMode("mode_retreat_generic.lua").GetDesire()
	AssertGe(retDes, 0.96, string.format("Outnumbered suicide jungle clash must trigger >=0.96 Retreat peel (got %.2f)", retDes))
end)

Test({
	id = "R13-NO-POST-T2-DOWNHERO-DEEP-FARM",
	name = "R13: Down-hero duo (4v5) lingering deep near enemy base after taking T2 must NOT stay farming enemy half via CanSoloCrossHalfCourt",
	source = "R13 / strategy/control_zone.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1870, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, level = 17, loc = Vector(2000, 4900, 128) },
			{ pid = 1, pos = 2, nw = 10000, level = 15, loc = Vector(1800, 4800, 128) },
			{ pid = 2, pos = 3, nw = 13000, level = 18, loc = Vector(-6600, -6300, 384) },
			{ pid = 3, pos = 4, nw = 6400,  level = 13, alive = false, respawnRemaining = 28, loc = Vector(-6900, -6500, 384) },
			{ pid = 4, pos = 5, nw = 7500,  level = 15, loc = Vector(-6600, -5100, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9200,  level = 14, alive = false, respawnRemaining = 36, loc = Vector(6900, 6500, 384) },
			{ pid = 6, pos = 2, nw = 14100, level = 19, loc = Vector(2800, 3200, 128), lastSeenAgo = 12.0, visible = false },
			{ pid = 7, pos = 3, nw = 10300, level = 16, loc = Vector(2900, 2700, 128), lastSeenAgo = 2.0,  visible = true },
			{ pid = 8, pos = 4, nw = 7500,  level = 15, loc = Vector(2400, 2200, 128), lastSeenAgo = 2.0,  visible = true },
			{ pid = 9, pos = 5, nw = 6800,  level = 11, loc = Vector(2600, 2400, 128), lastSeenAgo = 10.0, visible = false },
		},
	})
	AssertFalse(w.Strategy.CanSoloCrossHalfCourt(w.allies[1], Vector(2500, 4200, 128)),
		"Duo near enemy base (<4300u) with 4 enemies alive must NOT linger farming enemy half")
end)

Test({
	id = "R13-HG-PANIC-NEVER-ROUTED-TO-ZERO-ENEMY-T2",
	name = "R13: During a 5-man Bot HG siege near Ancient, a 0-enemy standing Top T2 must NOT win GetThreatenedLane or trigger 0.96 HG panic",
	source = "R13 / defend/threat_buildings.ts & defend/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1770, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 6700, level = 11, loc = Vector(-5500, -5900, 256) },
			{ pid = 1, pos = 2, nw = 8300, level = 13, loc = Vector(-5200, -5200, 256) },
			{ pid = 2, pos = 3, nw = 7500, level = 13, loc = Vector(-4500, -6050, 256) },
			{ pid = 3, pos = 4, nw = 4800, level = 12, loc = Vector(-4800, -5850, 256) },
			{ pid = 4, pos = 5, nw = 5100, level = 11, loc = Vector(-5400, -5800, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500,  level = 15, loc = Vector(-4140, -6060, 256) },
			{ pid = 6, pos = 2, nw = 12000, level = 17, loc = Vector(-4080, -6120, 256) },
			{ pid = 7, pos = 3, nw = 9000,  level = 15, loc = Vector(-4320, -6040, 256) },
			{ pid = 8, pos = 4, nw = 9900,  level = 13, loc = Vector(-4200, -6140, 256) },
			{ pid = 9, pos = 5, nw = 9200,  level = 15, loc = Vector(-4340, -5680, 256) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true, [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local dTop = DefDes.GetDefendDesire(w.allies[2], LANE_TOP)
	local dBot = DefDes.GetDefendDesire(w.allies[2], LANE_BOT)
	AssertLe(dTop, 0.25, string.format("0-enemy standing Top T2 must NOT fire 0.96 HG panic during Bot HG siege (got %.2f)", dTop))
	AssertGe(dBot, 0.90, string.format("Bot HG under 5-man siege must fire >=0.90 defend desire (got %.2f)", dBot))
end)

Test({
	id = "R13-ROSHAN-AMBUSH-ABORTS-DOWNHERO",
	name = "R13: C-11 Roshan pit ambush MUST abort when down heroes (4v5) or >8.5k behind instead of feeding 3v5 into pit",
	source = "R13 / strategy/roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1420, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 5300, level = 9,  hpPct = 0.65, loc = Vector(-2500, -2500, 128) },
			{ pid = 1, pos = 2, nw = 6700, level = 12, hpPct = 1.00, loc = Vector(-2800, -2300, 128) },
			{ pid = 2, pos = 3, nw = 6700, level = 11, hpPct = 1.00, loc = Vector(-3100, -1350, 128) },
			{ pid = 3, pos = 4, nw = 4600, level = 11, alive = false, respawnRemaining = 14, loc = Vector(-6900, -6500, 384) },
			{ pid = 4, pos = 5, nw = 4300, level = 10, hpPct = 0.55, loc = Vector(-4100, -1850, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7100, level = 12, hpPct = 0.95, loc = Vector(-2500, 2100, 64) },
			{ pid = 6, pos = 2, nw = 9700, level = 15, hpPct = 0.85, loc = Vector(-2450, 2200, 64) },
			{ pid = 7, pos = 3, nw = 6900, level = 12, hpPct = 0.52, loc = Vector(-2860, 2140, 64) },
			{ pid = 8, pos = 4, nw = 7100, level = 11, hpPct = 0.55, loc = Vector(-2810, 2160, 64) },
			{ pid = 9, pos = 5, nw = 6600, level = 11, hpPct = 0.78, loc = Vector(-2760, 2180, 64) },
		},
	})
	local rosh = w.spawnRoshan(0.52)
	local _ = rosh
	w.advanceTime(1.0)
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertFalse(dec.active, string.format("Down-hero (4v5) & -10k team must NOT ambush-engage Roshan pit (got active=%s phase=%s)", tostring(dec.active), tostring(dec.phase)))
end)

Test({
	id = "R13-NO-HALF-MAP-SWAP-BOUNCE",
	name = "R13: Pos 1 already farming our_triangle keeps our_triangle preference even when Pos 2 is in mid/fountain (zero 9000u cross-map bounce)",
	source = "R13 / strategy/control_zone.lua & behind_safe_farm.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 1080, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 4500, level = 10, loc = Vector(-4500, -500, 128) },
			{ pid = 1, pos = 2, nw = 7000, level = 12, loc = Vector(-6600, -6300, 384) },
			{ pid = 2, pos = 3, nw = 5000, level = 10, loc = Vector(-4200, 400, 128) },
			{ pid = 3, pos = 4, nw = 3500, level = 9,  loc = Vector(-4000, 500, 128) },
			{ pid = 4, pos = 5, nw = 3000, level = 8,  loc = Vector(-3900, 600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5600, level = 10, loc = Vector(3500, 3500, 128), lastSeenAgo = 8.0, visible = false },
			{ pid = 6, pos = 2, nw = 7800, level = 12, loc = Vector(3000, 3000, 128), lastSeenAgo = 8.0, visible = false },
			{ pid = 7, pos = 3, nw = 5000, level = 10, loc = Vector(4000, 2000, 128), lastSeenAgo = 8.0, visible = false },
			{ pid = 8, pos = 4, nw = 5100, level = 9,  loc = Vector(3200, 2500, 128), lastSeenAgo = 8.0, visible = false },
			{ pid = 9, pos = 5, nw = 4100, level = 9,  loc = Vector(3400, 2600, 128), lastSeenAgo = 8.0, visible = false },
		},
	})
	local triLoc = Vector(-4200, -600, 128)
	local safeLoc = Vector(1800, -4800, 128)
	local prefTri = w.Strategy.GetCoreHalfSidePreference(w.allies[1], triLoc)
	local prefSafe = w.Strategy.GetCoreHalfSidePreference(w.allies[1], safeLoc)
	AssertGt(prefTri, prefSafe, string.format("Pos 1 already in our_triangle (Pos 2 in fountain) must stay in our_triangle (tri=%.0f vs safe=%.0f)", prefTri, prefSafe))
	local scTri = w.Strategy.GetSafeFarmScore(w.allies[1], triLoc, false)
	local scSafe = w.Strategy.GetSafeFarmScore(w.allies[1], safeLoc, false)
	AssertGt(scTri, scSafe + 2500, string.format("Nearby triangle camp must strongly beat 7500u cross-map safe camp (tri=%.0f vs safe=%.0f)", scTri, scSafe))
end)

Test({
	id = "R13-PRESTAGE-HG-NO-T2-ATTACK-HANDOFF",
	name = "R13: During enemy Aegis march on outer T2, prestage_hg keeps >=0.92 defend desire and native_attack refuses charging out to conceded T2",
	source = "R13 / defend/desire.ts & attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 30 * 60 + 45, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, level = 16, loc = Vector(-6250, -900, 128) },
			{ pid = 1, pos = 2, nw = 12100, level = 18, loc = Vector(-6400, -1500, 128) },
			{ pid = 2, pos = 3, nw = 9800,  level = 14, loc = Vector(-6450, -1400, 128) },
			{ pid = 3, pos = 4, nw = 5300,  level = 13, loc = Vector(-6500, -3200, 256) },
			{ pid = 4, pos = 5, nw = 6500,  level = 15, loc = Vector(-6550, -3100, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7700,  level = 11, loc = Vector(-6350, -400, 128) },
			{ pid = 6, pos = 2, nw = 13800, level = 19, loc = Vector(-6300, -500, 128) },
			{ pid = 7, pos = 3, nw = 10100, level = 15, loc = Vector(-6250, -550, 128) },
			{ pid = 8, pos = 4, nw = 5300,  level = 12, hasAegis = true, loc = Vector(-6200, -600, 128) },
			{ pid = 9, pos = 5, nw = 4500,  level = 10, loc = Vector(-6150, -450, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true } },
	})
	w.Strategy.UpdateTracker()
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local dTop = DefDes.GetDefendDesire(w.allies[3], LANE_TOP)
	AssertGe(dTop, 0.92, string.format("prestage_hg vs enemy Aegis at outer Top T2 must NOT hand off to 0.90 attack (got %.2f)", dTop))
	local Atk = dofile("bots/FunLib/attack/native_attack.lua")
	local atkDes = Atk.GetDesire(w.allies[3], Atk.CreateState())
	AssertLe(atkDes, 0.05, string.format("native_attack must refuse diving conceded outer Top T2 vs enemy Aegis (got %.2f)", atkDes))
end)

Test({
	id = "R13-ROSHAN-NO-FOUNTAIN-RESPAWN-ABORT-OR-SCOUT-CHASE",
	name = "R13: Half-dead Roshan MUST NOT abort when an enemy respawns in Fountain 10000u away, nor chase a lone distant scout >1500u from pit",
	source = "R13 / strategy/roshan.lua, mode_roshan_generic.lua & attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 23 * 60 + 50, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 15, hpPct = 0.85, atkDmg = 135, spa = 0.55 },
			{ pid = 1, pos = 2, nw = 8200, level = 15, hpPct = 0.65, atkDmg = 130, spa = 0.60 },
			{ pid = 2, pos = 3, nw = 7600, level = 14, hpPct = 0.60, atkDmg = 105, spa = 0.85 },
			{ pid = 3, pos = 4, nw = 4800, level = 12, hpPct = 0.80, atkDmg = 70,  spa = 1.20 },
			{ pid = 4, pos = 5, nw = 4700, level = 12, hpPct = 0.95, atkDmg = 65,  spa = 1.25 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9200, level = 15, loc = Vector(5100, -3700, 128) },
			{ pid = 6, pos = 2, nw = 9600, level = 16, loc = Vector(4600, -4400, 384) },
			{ pid = 7, pos = 3, nw = 8000, level = 14, loc = Vector(-1050, 2750, 128) },
			{ pid = 8, pos = 4, nw = 4800, level = 12, loc = Vector(3600, 1100, 128) },
			{ pid = 9, pos = 5, nw = 4500, level = 12, loc = Vector(3450, 1200, 128) },
		},
	})
	local pit = w.J.GetCurrentRoshanLocation()
	for i, al in ipairs(w.allies) do al._loc = pit + Vector(i * 30, -30, 0) end
	w.enemies[3]._loc = pit + Vector(1850, 350, 0)
	local rosh = w.spawnRoshan(0.45)
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 35, reason = "rosh_temp_adv", stage = "attack",
		startPitSide = (pit.x < 0) and "top" or "bot",
	}
	w.advanceTime(1.0)
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertTrue(dec.active and dec.phase == "attack",
		string.format("5-man hitting 45%% Roshan must NOT abort on distant enemy Fountain respawn (got active=%s reason=%s)", tostring(dec.active), tostring(dec.reason)))
	local Atk = dofile("bots/FunLib/attack/native_attack.lua")
	local atkDes = Atk.GetDesire(w.allies[1], Atk.CreateState())
	AssertLe(atkDes, 0.05, string.format("native_attack must enforce 1500u committed Roshan pit leash against distant scout (got %.2f)", atkDes))
	local RoshMode = w.loadMode("mode_roshan_generic.lua")
	RoshMode.GetDesire()
	w.allies[1]._actions = {}
	RoshMode.Think()
	local chasedEnemy = false
	for _, a in ipairs(w.allies[1]._actions) do
		if a.kind == "attack" and a.target ~= nil and a.target ~= rosh and a.target:IsHero() then chasedEnemy = true end
	end
	AssertFalse(chasedEnemy, "mode_roshan_generic must ignore lone distant scout (1850u away) and finish engaged 45% Roshan")
end)

Test({
	id = "R13-HG-NO-DOWNHILL-RAMP-DROP-IN-ATTACK",
	name = "R13: Ranged hero on own High Ground MUST NOT fire native_attack when attacking requires stepping downhill into >=2 enemies",
	source = "R13 / attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 29 * 60 + 20, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 10000, level = 16, loc = Vector(4500, -3000, 128) },
			{ pid = 1, pos = 2, nw = 11000, level = 17, atkRange = 520, loc = Vector(-4700, -4200, 256) },
			{ pid = 2, pos = 3, nw = 9000,  level = 15, loc = Vector(-5350, -4950, 256) },
			{ pid = 3, pos = 4, nw = 5500,  level = 13, loc = Vector(-5000, -4600, 256) },
			{ pid = 4, pos = 5, nw = 5200,  level = 13, loc = Vector(-4900, -4450, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11500, level = 17, loc = Vector(-3950, -3350, 128) },
			{ pid = 6, pos = 2, nw = 12000, level = 18, loc = Vector(-3900, -3300, 128) },
			{ pid = 7, pos = 3, nw = 10500, level = 16, loc = Vector(-4000, -3400, 128) },
			{ pid = 8, pos = 4, nw = 6500,  level = 14, loc = Vector(-3850, -3250, 128) },
			{ pid = 9, pos = 5, nw = 6000,  level = 14, loc = Vector(-3800, -3200, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	w.Strategy.UpdateTracker()
	local Atk = dofile("bots/FunLib/attack/native_attack.lua")
	local des = Atk.GetDesire(w.allies[2], Atk.CreateState())
	AssertLe(des, 0.05, string.format("Ranged hero on own HG must refuse attack that drops downhill off ramp into 5 enemies (got %.2f)", des))
end)

Test({
	id = "R13-HG-BASE-BREACH-2V5-STAGGER-HOLD",
	name = "R13: When 5 enemies breach Mid Rax while both T4s stand, 2 surviving defenders MUST keep defend control, refuse native_attack, and hold behind Ancient",
	source = "R13 / defend/desire.ts, defend/think.ts & attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 30 * 60 + 10, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 11000, level = 17, hpPct = 1.0, loc = Vector(-5250, -5150, 256) },
			{ pid = 1, pos = 2, nw = 11500, level = 17, alive = false, respawnRemaining = 12, loc = Vector(-6900, -6500, 384) },
			{ pid = 2, pos = 3, nw = 9200,  level = 15, alive = false, respawnRemaining = 29, loc = Vector(-6900, -6500, 384) },
			{ pid = 3, pos = 4, nw = 5500,  level = 13, hpPct = 1.0, loc = Vector(-5300, -5300, 256) },
			{ pid = 4, pos = 5, nw = 5200,  level = 13, alive = false, respawnRemaining = 17, loc = Vector(-6900, -6500, 384) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13000, level = 18, loc = Vector(-5200, -3950, 256) },
			{ pid = 6, pos = 2, nw = 13800, level = 19, loc = Vector(-5080, -3920, 256) },
			{ pid = 7, pos = 3, nw = 11800, level = 17, loc = Vector(-4200, -4050, 256) },
			{ pid = 8, pos = 4, nw = 7800,  level = 15, loc = Vector(-4450, -4380, 256) },
			{ pid = 9, pos = 5, nw = 7200,  level = 15, loc = Vector(-4350, -4120, 256) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_MID_1] = true, [TOWER_MID_2] = true, [TOWER_MID_3] = true } },
	})
	w.Strategy.UpdateTracker()
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	local dMid = DefDes.GetDefendDesire(w.allies[1], LANE_MID)
	AssertGe(dMid, 0.94, string.format("2v5 survivors while T4s stand must hold >=0.94 defend control instead of yielding to 0.91 attack (got %.2f)", dMid))
	local Atk = dofile("bots/FunLib/attack/native_attack.lua")
	local atkDes = Atk.GetDesire(w.allies[1], Atk.CreateState())
	AssertLe(atkDes, 0.05, string.format("2v5 survivors inside base while T4s stand must refuse native_attack (got %.2f)", atkDes))
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_MID)
	local charged = false
	for _, a in ipairs(w.allies[1]._actions) do
		if a.kind == "attack" and a.target ~= nil and a.target:IsHero() then charged = true end
	end
	AssertFalse(charged, "2v5 base breach survivors must hold behind Ancient toward Fountain instead of attacking 2v5")
end)

Test({
	id = "R13-NO-CASUAL-PUSH-TP-OR-HEALTHY-STASH-TP",
	name = "R13: Casual non-campaign pushing MUST NOT burn standard teleport across map without an active team push campaign",
	source = "R13 / tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 21 * 60 + 50, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 7200, level = 13, hpPct = 1.0, tpCd = 0, loc = Vector(-7800, -1500, 128), activeMode = BOT_MODE_PUSH_TOWER_BOT, activeModeDesire = 0.65 },
			{ pid = 1, pos = 2, nw = 6800, level = 13, loc = Vector(-500, -4700, 128) },
			{ pid = 2, pos = 3, nw = 7500, level = 13, loc = Vector(-4500, -2400, 128) },
			{ pid = 3, pos = 4, nw = 3200, level = 10, loc = Vector(-4400, 400, 128) },
			{ pid = 4, pos = 5, nw = 4100, level = 11, loc = Vector(4300, -4800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 11, loc = Vector(6000, 3000, 128) },
			{ pid = 6, pos = 2, nw = 9500, level = 15, loc = Vector(1200, 7200, 128) },
			{ pid = 7, pos = 3, nw = 5200, level = 11, loc = Vector(3200, -1100, 128) },
			{ pid = 8, pos = 4, nw = 4100, level = 10, loc = Vector(5100, -4300, 128) },
			{ pid = 9, pos = 5, nw = 3800, level = 10, loc = Vector(6000, -6800, 128) },
		},
	})
	local tpDes = w.evalDefendTp(w.allies[1])
	AssertLe(tpDes or 0, 0.05, string.format("Casual non-campaign push without global mobility must NOT burn 80s TP across map (got %.2f)", tpDes or 0))
end)

Test({
	id = "R13-UNDEFENDABLE-T2-PRESTAGES-HG",
	name = "R13: When 2 allies are battered (<35% HP) leaving 3 vs 4 full-HP attackers on outer T2, EvaluateTowerDefense MUST trigger prestage_hg behind standing T3",
	source = "R13 / strategy/tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 28 * 60 + 40, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 14, hpPct = 0.91, loc = Vector(-2050, -6250, 128) },
			{ pid = 1, pos = 2, nw = 8400, level = 14, hpPct = 0.33, loc = Vector(275, 380, 128) },
			{ pid = 2, pos = 3, nw = 9900, level = 15, hpPct = 0.33, loc = Vector(-2320, -6250, 128) },
			{ pid = 3, pos = 4, nw = 3400, level = 11, hpPct = 0.99, loc = Vector(-2080, -6150, 128) },
			{ pid = 4, pos = 5, nw = 5700, level = 12, hpPct = 0.49, loc = Vector(-1870, -6210, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7200,  level = 12, hpPct = 1.00, loc = Vector(-1335, -6178, 128) },
			{ pid = 6, pos = 2, nw = 12900, level = 18, hpPct = 1.00, loc = Vector(1506, 2521, 128) },
			{ pid = 7, pos = 3, nw = 7400,  level = 12, hpPct = 0.90, loc = Vector(-1457, -6259, 128) },
			{ pid = 8, pos = 4, nw = 6000,  level = 11, hpPct = 0.78, loc = Vector(-1096, -6228, 128) },
			{ pid = 9, pos = 5, nw = 6000,  level = 12, hpPct = 1.00, loc = Vector(-1296, -6355, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true } },
	})
	local twBot2 = GetTower(TEAM_RADIANT, TOWER_BOT_2)
	local ev = w.Strategy.EvaluateTowerDefense(w.allies[1], LANE_BOT, twBot2, 2)
	AssertEq(ev.decision, "prestage_hg", string.format("Battered 3v4 undefendable outer Bot T2 must trigger prestage_hg behind standing T3 (got %s)", tostring(ev.decision)))
end)

Test({
	id = "R13-ROSHAN-ABORTS-WHEN-REMAINING-SQUAD-CANNOT-KILL",
	name = "R13: When Pos 1 dies mid-Roshan and remaining 4 heroes fail squad kill feasibility with >5s left, Roshan MUST abort cleanly instead of getting mauled",
	source = "R13 / strategy/roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 27 * 60 + 40, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 8600, level = 14, alive = false, respawnRemaining = 45, loc = Vector(4280, -4880, 128) },
			{ pid = 1, pos = 2, nw = 7900, level = 13, hpPct = 0.45, atkDmg = 95, spa = 0.90 },
			{ pid = 2, pos = 3, nw = 9100, level = 14, hpPct = 0.42, atkDmg = 85, spa = 1.10 },
			{ pid = 3, pos = 4, nw = 3100, level = 11, hpPct = 0.90, atkDmg = 55, spa = 1.40 },
			{ pid = 4, pos = 5, nw = 5600, level = 12, hpPct = 0.85, atkDmg = 55, spa = 1.40 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6600,  level = 11, loc = Vector(5000, 3000, 128) },
			{ pid = 6, pos = 2, nw = 12800, level = 18, loc = Vector(2000, 3500, 128) },
			{ pid = 7, pos = 3, nw = 7000,  level = 12, loc = Vector(4000, 2000, 128) },
			{ pid = 8, pos = 4, nw = 5700,  level = 11, alive = false, respawnRemaining = 30, loc = Vector(6500, 6200, 384) },
			{ pid = 9, pos = 5, nw = 5900,  level = 12, loc = Vector(4500, 1800, 128) },
		},
	})
	local pit = w.J.GetCurrentRoshanLocation()
	for i = 2, 5 do w.allies[i]._loc = pit + Vector(i * 35, 20, 0) end
	w.spawnRoshan(0.82)
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 25, reason = "rosh_lead", stage = "attack",
		startPitSide = (pit.x < 0) and "top" or "bot",
	}
	w.advanceTime(1.0)
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[2])
	AssertFalse(dec.active, string.format("4-man without dead Pos 1 failing Roshan feasibility must abort cleanly (got active=%s reason=%s)", tostring(dec.active), tostring(dec.reason)))
end)

Test({
	id = "R13-TORMENTOR-4MAN-FAST-GO-NO-68S-FREEZE",
	name = "R13: 4 healthy allies gathered at Tormentor staging tower past spawn MUST transition to attack in <=16s instead of freezing 68s for a distant straggler",
	source = "R13 / strategy/tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 21 * 60 + 20, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 9500, level = 15, maxHp = 1650, hpPct = 1.0, atkDmg = 195, spa = 0.42, loc = Vector(4950, -6300, 128) },
			{ pid = 1, pos = 2, nw = 9000, level = 15, maxHp = 1600, hpPct = 1.0, atkDmg = 175, spa = 0.48, loc = Vector(4980, -6260, 128) },
			{ pid = 2, pos = 3, nw = 8800, level = 14, maxHp = 1950, hpPct = 1.0, atkDmg = 130, spa = 0.72, loc = Vector(4960, -6400, 128) },
			{ pid = 3, pos = 4, nw = 3400, level = 10, maxHp = 820,  hpPct = 0.98, atkDmg = 62, spa = 1.25, loc = Vector(4880, -6200, 128) },
			{ pid = 4, pos = 5, nw = 4100, level = 11, maxHp = 1250, hpPct = 1.0, atkDmg = 65, spa = 1.25, loc = Vector(-6200, -1800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5500, level = 11, loc = Vector(5000, 5000, 128) },
			{ pid = 6, pos = 2, nw = 9000, level = 15, loc = Vector(4000, 4500, 128) },
			{ pid = 7, pos = 3, nw = 5500, level = 11, loc = Vector(3500, 4000, 128) },
			{ pid = 8, pos = 4, nw = 4200, level = 10, loc = Vector(4200, 3800, 128) },
			{ pid = 9, pos = 5, nw = 4000, level = 10, loc = Vector(4400, 3600, 128) },
		},
	})
	w.State.tormentorDriverLastTick = WORLD.time
	w.State.tormentorLockActive = true
	w.State.tormentorStage = "gather"
	w.State.tormentorGatherStartedAt = WORLD.time - 16.0
	w.State.tormentorWindowOpenedAt = WORLD.time - 16.0
	local dec = w.Strategy.EvaluateTormentorDecision(w.allies[1])
	AssertTrue(dec.active and w.State.tormentorStage == "attack",
		string.format("4 full-HP allies gathered past spawn for 16s must enter attack phase instead of freezing for 12000u straggler (got stage=%s phase=%s)", tostring(w.State.tormentorStage), tostring(dec.phase)))
end)

Test({
	id = "R13-ROSHAN-MELEE-TANK-PRIORITY-OVER-RANGED",
	name = "R13: Inside Roshan pit, a ranged core taking aggro MUST step back to let a healthy melee frontline ally tank instead of bleeding to 20% HP",
	source = "R13 / mode_roshan_generic.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 23 * 60 + 20, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 8500, level = 14, maxHp = 1350, hpPct = 0.95, atkRange = 330 },
			{ pid = 1, pos = 2, nw = 8200, level = 14, maxHp = 1650, hpPct = 1.00, atkRange = 520, recentCreepDmg = 0.2 },
			{ pid = 2, pos = 3, nw = 8600, level = 14, maxHp = 1800, hpPct = 0.80, atkRange = 150 },
			{ pid = 3, pos = 4, nw = 4500, level = 11, maxHp = 1150, hpPct = 1.00, atkRange = 600 },
			{ pid = 4, pos = 5, nw = 4800, level = 11, maxHp = 1200, hpPct = 1.00, atkRange = 600 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8000, level = 13, loc = Vector(4500, 4500, 128) },
			{ pid = 6, pos = 2, nw = 9000, level = 14, alive = false, respawnRemaining = 25, loc = Vector(6500, 6200, 384) },
			{ pid = 7, pos = 3, nw = 7500, level = 13, loc = Vector(4200, 4000, 128) },
			{ pid = 8, pos = 4, nw = 4500, level = 11, loc = Vector(3800, 3600, 128) },
			{ pid = 9, pos = 5, nw = 4200, level = 11, loc = Vector(3600, 3400, 128) },
		},
	})
	local pit = w.J.GetCurrentRoshanLocation()
	for i = 1, 3 do w.allies[i]._loc = pit + Vector(i * 25, -20, 0) end
	w.allies[4]._loc = pit + Vector(550, -400, 0)
	w.allies[5]._loc = pit + Vector(600, -450, 0)
	local rosh = w.spawnRoshan(0.85)
	rosh._attackTarget = w.allies[2]
	w.State.roshanCampaign = {
		active = true, startedAt = WORLD.time - 15, reason = "rosh_temp_adv", stage = "attack",
		startPitSide = (pit.x < 0) and "top" or "bot",
	}
	w.advanceTime(1.0)
	local RoshMode = w.loadMode("mode_roshan_generic.lua")
	RoshMode.GetDesire()
	RoshMode.Think()
	w.advanceTime(0.8)
	w.allies[2]._actions = {}
	RoshMode.GetDesire()
	RoshMode.Think()
	local steppedBack = false
	for _, a in ipairs(w.allies[2]._actions) do
		if a.kind == "move" and a.loc ~= nil then steppedBack = true end
	end
	AssertTrue(steppedBack, "Ranged core targeted by Roshan while healthy melee frontline ally is in pit must step back to hand off tanking")

	-- Asymmetric guarantee: healthy melee tank (80% HP, 1440 HP) MUST NOT step back for a ranged core (100% HP, 1650 HP)!
	w.setActiveBot(w.allies[3])
	rosh._attackTarget = w.allies[3]
	local RoshModeMelee = w.loadMode("mode_roshan_generic.lua")
	RoshModeMelee.GetDesire()
	RoshModeMelee.Think()
	w.advanceTime(0.8)
	w.allies[3]._actions = {}
	RoshModeMelee.GetDesire()
	RoshModeMelee.Think()
	local meleeSteppedBack = false
	for _, a in ipairs(w.allies[3]._actions) do
		if a.kind == "move" and a.loc ~= nil then meleeSteppedBack = true end
	end
	AssertFalse(meleeSteppedBack, "Healthy melee tank (80% HP) must hold tanking and NEVER mutually step back for higher-HP ranged core")
end)

Test({
	id = "R13-NO-TP-TO-CONCEDED-OUTER-TOWER-TEAMFIGHT",
	name = "R13: When an outer T2 tower is marked undefendable, a distant core MUST NOT fire cleanup TP onto that conceded T2 death-trap",
	source = "R13 / tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 36 * 60 + 40, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 11500, level = 17, hpPct = 1.00, loc = Vector(-3400, 0, 128), activeMode = BOT_MODE_FARM },
			{ pid = 1, pos = 2, nw = 12200, level = 18, hpPct = 0.85, tpCd = 0, loc = Vector(-3500, 5400, 128), activeMode = BOT_MODE_FARM },
			{ pid = 2, pos = 3, nw = 11200, level = 18, hpPct = 0.86, loc = Vector(-4850, -6300, 256) },
			{ pid = 3, pos = 4, nw = 6800,  level = 15, hpPct = 0.90, loc = Vector(-1110, -5830, 128), activeMode = BOT_MODE_ATTACK },
			{ pid = 4, pos = 5, nw = 6500,  level = 15, hpPct = 0.90, loc = Vector(-1050, -5810, 128), activeMode = BOT_MODE_ATTACK },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 13500, level = 19, loc = Vector(-830, -5830, 128) },
			{ pid = 6, pos = 2, nw = 19500, level = 23, loc = Vector(-900, -5910, 128) },
			{ pid = 7, pos = 3, nw = 13500, level = 19, loc = Vector(-1100, -6090, 128) },
			{ pid = 8, pos = 4, nw = 9200,  level = 16, loc = Vector(-720, -5960, 128) },
			{ pid = 9, pos = 5, nw = 8800,  level = 17, loc = Vector(-910, -5710, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true } },
	})
	local twBot2 = GetTower(TEAM_RADIANT, TOWER_BOT_2)
	w.State.undefendable[LANE_BOT] = { untilTime = WORLD.time + 14.0, tower = twBot2 }
	w.J.Utils.GameStates = w.J.Utils.GameStates or {}
	w.J.Utils.GameStates.undefendableTowers = w.State.undefendable
	WORLD.teamFightLoc = Vector(-1000, -5950, 128)
	local tpDes = w.evalDefendTp(w.allies[2])
	AssertLe(tpDes or 0, 0.05, string.format("Core across map must NOT fire cleanup TP onto conceded undefendable outer Bot T2 (got %.2f)", tpDes or 0))
end)

Test({
	id = "R13-SUPPORT-UNCONTESTED-VACANT-FARM",
	name = "R13: Post-12m Pos 4 support with no allied core within 1500u MUST farm nearby vacant neutral camp (>=0.60 desire) instead of idling at 0 LH",
	source = "R13 / farm/farm_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 18 * 60, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, nw = 7500, level = 12, loc = Vector(-4200, -600, 128) },
			{ pid = 1, pos = 2, nw = 8000, level = 13, loc = Vector(-1000, -1200, 128) },
			{ pid = 2, pos = 3, nw = 7200, level = 12, loc = Vector(-4800, 2200, 128) },
			{ pid = 3, pos = 4, nw = 3200, level = 9,  hpPct = 0.90, loc = Vector(1200, -4500, 128) },
			{ pid = 4, pos = 5, nw = 3500, level = 9,  loc = Vector(-4600, 2400, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7000, level = 12, loc = Vector(4200, 3800, 128) },
			{ pid = 6, pos = 2, nw = 8200, level = 13, loc = Vector(3500, 3500, 128) },
			{ pid = 7, pos = 3, nw = 6800, level = 12, loc = Vector(4500, 2800, 128) },
			{ pid = 8, pos = 4, nw = 4000, level = 10, loc = Vector(3800, 2600, 128) },
			{ pid = 9, pos = 5, nw = 3800, level = 10, loc = Vector(4000, 2400, 128) },
		},
	})
	w.Strategy.UpdateTracker()
	local Farm = w.loadMode("mode_farm_generic.lua")
	local des = Farm.GetDesire()
	AssertGe(des, 0.60, string.format("Uncontested post-12m Pos 4 near vacant camps (>1500u from cores) must farm (>=0.60, got %.2f)", des))
end)

Test({
	id = "R13-ROSHAN-REJECTS-UNDERGEARED-23M-SQUAD",
	name = "R13: Under-geared 23m squad (~460 raw core DPS, no sustain) MUST fail Roshan feasibility instead of wasting 90s and aborting battered at 50% HP",
	source = "R13 / strategy/roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 23 * 60 + 30, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 5800, level = 11, maxHp = 1280, atkDmg = 125, spa = 0.68, armor = 12, atkRange = 330 },
			{ pid = 1, pos = 2, nw = 7500, level = 13, maxHp = 1600, atkDmg = 135, spa = 0.80, armor = 10, atkRange = 520 },
			{ pid = 2, pos = 3, nw = 7000, level = 12, maxHp = 1750, atkDmg = 105, spa = 1.00, armor = 16, atkRange = 150 },
			{ pid = 3, pos = 4, nw = 4200, level = 11, maxHp = 1100, atkDmg = 65,  spa = 1.30, armor = 6,  atkRange = 600 },
			{ pid = 4, pos = 5, nw = 4400, level = 11, maxHp = 1150, atkDmg = 62,  spa = 1.32, armor = 6,  atkRange = 600 },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5600, level = 11 },
			{ pid = 6, pos = 2, nw = 7800, level = 13 },
			{ pid = 7, pos = 3, nw = 6600, level = 12 },
			{ pid = 8, pos = 4, nw = 4500, level = 11 },
			{ pid = 9, pos = 5, nw = 4200, level = 11 },
		},
	})
	w.Strategy.UpdateTracker()
	local ev = w.Strategy.EvaluateRoshanSquadCanKill(w.allies, 23 * 60 + 30, false, true)
	AssertFalse(ev.canKill, string.format("Under-geared 23m squad (~460 raw DPS) must fail calibrated Roshan feasibility (got canKill=%s sec=%.1f)", tostring(ev.canKill), ev.killSec or -1))
end)

Test({
	id = "R13-DEFEND-ALLY-NO-ENEMY-TOWER-SUICIDE",
	name = "R13: mode_defend_ally_generic MUST NOT dive under enemy T2 tower to save a 29% retreating bot against 4-5 enemies",
	source = "R13 / mode_defend_ally_generic.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 24 * 60, activeBotIdx = 4,
		allies = {
			{ pid = 0, pos = 1, nw = 5000, level = 11, loc = Vector(-1050, -2870, 128) },
			{ pid = 1, pos = 2, nw = 7700, level = 14, loc = Vector(2200, 1950, 128) },
			{ pid = 2, pos = 3, nw = 8000, level = 14, hpPct = 0.29, activeMode = BOT_MODE_RETREAT, activeModeDesire = 0.95, loc = Vector(2480, 2280, 128) },
			{ pid = 3, pos = 4, nw = 5300, level = 12, hpPct = 1.00, loc = Vector(2150, 1900, 128) },
			{ pid = 4, pos = 5, nw = 4700, level = 12, hpPct = 1.00, loc = Vector(2100, 1850, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 6700, level = 13, loc = Vector(2400, 2400, 128) },
			{ pid = 6, pos = 2, nw = 7900, level = 14, loc = Vector(2550, 2500, 128) },
			{ pid = 7, pos = 3, nw = 7000, level = 13, loc = Vector(2450, 2320, 128) },
			{ pid = 8, pos = 4, nw = 4300, level = 11, loc = Vector(2300, 2480, 128) },
			{ pid = 9, pos = 5, nw = 4200, level = 11, loc = Vector(2500, 2360, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
	})
	w.allies[3]._recentlyDamagedByHero = WORLD.time - 0.5
	w.enemies[3]._attackTarget = w.allies[3]
	w.Strategy.UpdateTracker()
	local DefAlly = w.loadMode("mode_defend_ally_generic.lua")
	local des = DefAlly.GetDesire()
	AssertLe(des, 0.05, string.format("Support must NOT fire DEFEND_ALLY under enemy Mid T2 to chain-feed beside 29%% retreating bot vs 5 enemies (got %.2f)", des))
end)

Test({
	id = "R13-DEFEND-REASON-PER-LANE-PRESTAGE-HG",
	name = "R13: Calling GetDefendDesire on LANE_BOT MUST NOT clobber LANE_MID prestage_hg so DefendThink stages behind Mid T3 instead of walking to a 73-HP Mid T2",
	source = "R13 / defend/desire.ts, defend/think.ts & strategy/tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 29 * 60 + 10, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 9800, level = 16, loc = Vector(-4650, -4200, 256) },
			{ pid = 1, pos = 2, nw = 9100, level = 14, loc = Vector(-4700, -4250, 256) },
			{ pid = 2, pos = 3, alive = false, nw = 6700, level = 12, loc = Vector(-6800, -6400, 384) },
			{ pid = 3, pos = 4, nw = 3500, level = 11, loc = Vector(-4600, -4300, 256) },
			{ pid = 4, pos = 5, nw = 5500, level = 12, loc = Vector(-4800, -4350, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9500,  level = 14, loc = Vector(-2900, -2550, 128) },
			{ pid = 6, pos = 2, nw = 12000, level = 17, loc = Vector(-2950, -2600, 128) },
			{ pid = 7, pos = 3, nw = 9000,  level = 14, loc = Vector(-3050, -2650, 128) },
			{ pid = 8, pos = 4, nw = 7500,  level = 13, loc = Vector(-3100, -2680, 128) },
			{ pid = 9, pos = 5, nw = 7000,  level = 13, hasAegis = true, loc = Vector(-2980, -2580, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	local midT2 = GetTower(TEAM_RADIANT, TOWER_MID_2)
	if midT2 ~= nil then midT2._hp = 73; midT2._maxHp = 2500 end
	w.Strategy.UpdateTracker()
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	local dMid = DefDes.GetDefendDesire(w.allies[1], LANE_MID)
	local _ = DefDes.GetDefendDesire(w.allies[1], LANE_BOT)
	AssertGe(dMid, 0.90, string.format("73-HP Mid T2 under 5-man siege must return prestage_hg >=0.90 (got %.2f)", dMid))
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_MID)
	local walkedToMidT2 = false
	for _, a in ipairs(w.allies[1]._actions) do
		if a.loc ~= nil and w.J.GetDistance(a.loc, midT2:GetLocation()) < 1000 then walkedToMidT2 = true end
		if a.kind == "attack" and a.target ~= nil and a.target:IsHero() then walkedToMidT2 = true end
	end
	AssertFalse(walkedToMidT2, "After LANE_BOT GetDefendDesire runs, LANE_MID DefendThink must still honor prestage_hg and hold behind Mid T3 (never walk out to 73-HP Mid T2!)")
end)

Test({
	id = "R13-T3-HG-NO-LOWGROUND-RAMP-DROP-DEFEND",
	name = "R13: While 5 enemies remain on low ground outside T3 ramp, GetDefendDesire MUST keep HG control (>=0.94) and DefendThink MUST NOT walk defenders downhill",
	source = "R13 / defend/desire.ts & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 31 * 60 + 40, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 9800, level = 16, atkRange = 330, loc = Vector(-6550, -3450, 256) },
			{ pid = 1, pos = 2, nw = 9500, level = 15, atkRange = 520, loc = Vector(-6600, -3650, 256) },
			{ pid = 2, pos = 3, nw = 6800, level = 12, atkRange = 150, loc = Vector(-6520, -3520, 256) },
			{ pid = 3, pos = 4, nw = 4000, level = 11, atkRange = 600, loc = Vector(-6480, -3620, 256) },
			{ pid = 4, pos = 5, nw = 6000, level = 13, atkRange = 600, loc = Vector(-6640, -3580, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11500, level = 15, loc = Vector(-6340, -2100, 128) },
			{ pid = 6, pos = 2, nw = 13500, level = 18, loc = Vector(-6505, -2150, 128) },
			{ pid = 7, pos = 3, nw = 10500, level = 15, loc = Vector(-6564, -2580, 128) },
			{ pid = 8, pos = 4, nw = 8200,  level = 13, loc = Vector(-6482, -2330, 128) },
			{ pid = 9, pos = 5, nw = 8500,  level = 14, loc = Vector(-6416, -2230, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true } },
	})
	WORLD.heightFn = function(v)
		if v == nil then return 2 end
		if (v.z or 0) >= 250 then return 3 end
		if v.x <= -3600 and v.y <= -3100 then return 3 end
		return 2
	end
	w.Strategy.UpdateTracker()
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	local dTop = DefDes.GetDefendDesire(w.allies[1], LANE_TOP)
	AssertGe(dTop, 0.94, string.format("While all 5 enemies are still on low ground (enemiesOnHG==0), T3 defend must keep >=0.94 control instead of handing off to attack (got %.2f)", dTop))
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_TOP)
	local droppedDownhill = false
	for _, a in ipairs(w.allies[1]._actions) do
		if a.kind == "attack" and a.target ~= nil and a.target:IsHero() then droppedDownhill = true end
		if a.loc ~= nil and a.loc.y > -3200 then droppedDownhill = true end
	end
	AssertFalse(droppedDownhill, "Short-range T3 defender must hold on High Ground behind T3 instead of walking downhill onto low ground (-2580)!")
end)

Test({
	id = "R13-PRESTAGE-HG-USES-PURE-MOVE-NOT-ATTACKMOVE",
	name = "R13: During prestage_hg retreat from Mid T2 to Mid T3 (enemy Aegis), DefendThink MUST issue pure move (never attack_move) and clear combat target",
	source = "R13 / defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 28 * 60 + 40, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10100, level = 15, loc = Vector(-3960, -3440, 128) },
			{ pid = 1, pos = 2, nw = 7600,  level = 13, loc = Vector(-6030, 1020, 128) },
			{ pid = 2, pos = 3, nw = 7400,  level = 12, loc = Vector(-4060, -3780, 128) },
			{ pid = 3, pos = 4, nw = 4300,  level = 12, loc = Vector(-4640, -2930, 128) },
			{ pid = 4, pos = 5, nw = 4400,  level = 11, loc = Vector(-3910, -3680, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7000, level = 12, hasAegis = true, loc = Vector(-2560, -2360, 128) },
			{ pid = 6, pos = 2, nw = 9800, level = 15, loc = Vector(-2640, -2360, 128) },
			{ pid = 7, pos = 3, nw = 6700, level = 12, loc = Vector(-3100, -2550, 128) },
			{ pid = 8, pos = 4, nw = 6700, level = 11, loc = Vector(970, -1550, 128) },
			{ pid = 9, pos = 5, nw = 6100, level = 12, loc = Vector(-2780, -2450, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	w.Strategy.UpdateTracker()
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	local dMid = DefDes.GetDefendDesire(w.allies[1], LANE_MID)
	AssertGe(dMid, 0.90, string.format("Aegis push on Mid T2 must trigger prestage_hg >=0.90 (got %.2f)", dMid))
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_MID)
	local usedAttackMove = false
	for _, a in ipairs(w.allies[1]._actions) do
		if a.kind == "attack_move" then usedAttackMove = true end
	end
	AssertFalse(usedAttackMove, "prestage_hg retreat to Mid T3 must use pure Action_MoveToLocation (NEVER Action_AttackMove that stops and dies at Mid T2!)")
end)

Test({
	id = "R13-HG-HOLD-BLOCKS-DOWNHILL-SPELL-CASTS",
	name = "R13: While DefendThink holds a T3 defender on High Ground against low-ground siegers, targeted spells MUST be blocked on distant low-ground enemies and allowed on HG climbers",
	source = "R13 / defend/think.ts & jmz/cast_checks.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 31 * 60 + 10, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10800, level = 16, atkRange = 330, loc = Vector(-4700, -4200, 256) },
			{ pid = 1, pos = 2, nw = 8700,  level = 14, atkRange = 520, loc = Vector(-4850, -4400, 256) },
			{ pid = 2, pos = 3, nw = 8300,  level = 13, atkRange = 150, loc = Vector(-4750, -4280, 256) },
			{ pid = 3, pos = 4, nw = 5500,  level = 14, atkRange = 600, loc = Vector(-4900, -4300, 256) },
			{ pid = 4, pos = 5, nw = 5000,  level = 12, atkRange = 600, loc = Vector(-4860, -4210, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10300, level = 15, loc = Vector(-3950, -3520, 128) },
			{ pid = 6, pos = 2, nw = 13700, level = 19, loc = Vector(-3900, -3450, 128) },
			{ pid = 7, pos = 3, nw = 8100,  level = 14, loc = Vector(-4550, -4050, 256) },
			{ pid = 8, pos = 4, nw = 9200,  level = 14, loc = Vector(-4010, -3350, 128) },
			{ pid = 9, pos = 5, nw = 6900,  level = 14, loc = Vector(-3880, -3400, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true, [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	WORLD.heightFn = function(v)
		if v == nil then return 2 end
		if (v.z or 0) >= 250 then return 3 end
		if v.x <= -4250 and v.y <= -3850 then return 3 end
		return 2
	end
	w.enemies[3]._loc = Vector(-3850, -3400, 128)
	w.Strategy.UpdateTracker()
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	DefDes.GetDefendDesire(w.allies[1], LANE_MID)
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_MID)
	AssertTrue(w.allies[1]._hgHoldUntil ~= nil and w.allies[1]._hgHoldUntil > WORLD.time,
		"DefendThink holding against low-ground siegers must stamp _hgHoldUntil")
	AssertTrue(w.J.GetProperTarget(w.allies[1]) == nil,
		"DefendThink holding against low-ground siegers must clear combat target")
	AssertFalse(w.J.CanCastOnNonMagicImmune(w.enemies[1]),
		"While holding T3 HG, targeted spells must be blocked on 990u low-ground enemy so engine does not walk hero downhill")
	w.enemies[3]._loc = Vector(-4550, -4050, 256)
	AssertTrue(w.J.CanCastOnNonMagicImmune(w.enemies[3]),
		"Enemy who actually climbs ONTO our High Ground (z=256) MUST remain fully castable")
end)

Test({
	id = "R13-BEHIND-345-OUTER-T2-KITES-AND-5MAN-PRESTAGES-HG",
	name = "R13: Behind vs 5-man outer T2 march triggers prestage_hg behind T3, and behind_345 vs 4 enemies kites back on close dive instead of feeding",
	source = "R13 / strategy/tower_defense.lua & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 31 * 60 + 40, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 10900, level = 16, loc = Vector(6290, -1840, 128) },
			{ pid = 1, pos = 2, nw = 8800,  level = 14, loc = Vector(-3230, -2940, 128) },
			{ pid = 2, pos = 3, nw = 8300,  level = 13, loc = Vector(-3280, -2920, 128) },
			{ pid = 3, pos = 4, nw = 5500,  level = 14, loc = Vector(-3260, -2870, 128) },
			{ pid = 4, pos = 5, nw = 5000,  level = 12, loc = Vector(-3170, -2870, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10300, level = 15, loc = Vector(-2400, -2200, 128) },
			{ pid = 6, pos = 2, nw = 13700, level = 19, loc = Vector(-2450, -2250, 128) },
			{ pid = 7, pos = 3, nw = 8100,  level = 14, loc = Vector(-2350, -2150, 128) },
			{ pid = 8, pos = 4, nw = 9200,  level = 14, loc = Vector(-2500, -2300, 128) },
			{ pid = 9, pos = 5, nw = 6900,  level = 14, loc = Vector(-2480, -2280, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_TOP_2] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	w.Strategy.UpdateTracker()
	local twMid2 = GetTower(TEAM_RADIANT, TOWER_MID_2)
	local ev5 = w.Strategy.EvaluateTowerDefense(w.allies[3], LANE_MID, twMid2, 2)
	AssertEq(ev5.decision, "prestage_hg", string.format("Full 5-man march on outer Mid T2 while behind (-9.7k) must trigger prestage_hg behind T3 (got %s)", tostring(ev5.decision)))
	-- Now remove 1 enemy (4v3 outnumbered close dive on Mid T2 under behind_345): defender must kite back, NOT charge into attack!
	w.enemies[5]._loc = Vector(5000, 5000, 128)
	w.allies[2]._loc = Vector(4500, 3500, 128)
	w.enemies[2]._loc = Vector(-2950, -2680, 128)
	w.advanceTime(1.0)
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	DefDes.GetDefendDesire(w.allies[3], LANE_MID)
	w.allies[3]._actions = {}
	DefThink.DefendThink(w.allies[3], LANE_MID)
	local attackedHero = false
	for _, a in ipairs(w.allies[3]._actions) do
		if a.kind == "attack" and a.target ~= nil and a.target:IsHero() then attackedHero = true end
	end
	AssertFalse(attackedHero, "Outnumbered behind_345 outer T2 defender must kite toward Fountain when enemy closes within 700u instead of charging 3v4!")
end)

Test({
	id = "R13-NO-1V4-OUTER-TOWER-GRAVEYARD-CLEANUP-TP",
	name = "R13: Pos 1 across map MUST NOT fire coreTowerCleanup TP 1v4 onto an outer T2 graveyard after all teammates there already died",
	source = "R13 / tp_scroll.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 36 * 60 + 5, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 12200, level = 18, hpPct = 1.00, tpCd = 0, loc = Vector(-6100, 1400, 128), activeMode = BOT_MODE_PUSH_TOWER_TOP },
			{ pid = 1, pos = 2, nw = 12300, level = 17, hpPct = 1.00, loc = Vector(1360, 3780, 128) },
			{ pid = 2, pos = 3, alive = false, nw = 10600, level = 17, loc = Vector(6200, 1180, 128) },
			{ pid = 3, pos = 4, alive = false, nw = 6800,  level = 17, loc = Vector(5600, 1750, 128) },
			{ pid = 4, pos = 5, alive = false, nw = 5400,  level = 14, loc = Vector(5430, -70, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, alive = false, nw = 12800, level = 18, loc = Vector(6170, 1520, 128) },
			{ pid = 6, pos = 2, nw = 16000, level = 20, hpPct = 0.98, loc = Vector(5800, 800, 128) },
			{ pid = 7, pos = 3, nw = 9900,  level = 17, hpPct = 1.00, hasAegis = true, loc = Vector(5900, 900, 128) },
			{ pid = 8, pos = 4, nw = 8500,  level = 15, hpPct = 1.00, loc = Vector(5750, 850, 128) },
			{ pid = 9, pos = 5, nw = 8500,  level = 16, hpPct = 1.00, loc = Vector(5850, 750, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true } },
	})
	w.State.recentAllyDeaths = { { loc = Vector(6200, 1180, 128), time = WORLD.time - 2.0 } }
	WORLD.teamFightLoc = Vector(5850, 850, 128)
	local tpDes = w.evalDefendTp(w.allies[1])
	AssertLe(tpDes or 0, 0.05, string.format("Pos 1 must NOT fire 1v4 cleanup TP onto an outer T2 graveyard with 0 living teammates there (got %.2f)", tpDes or 0))
end)

Test({
	id = "R13-DIRE-3V4-SUICIDE-HG-HOLDS-DEEP",
	name = "R13: Dire 3 surviving defenders (missing Pos 1) facing suicidal 3v4 on Bot T3 HG MUST hold/kite deep instead of wiping 0-3",
	source = "R13 / defend/desire.ts & defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 36 * 60 + 40, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, alive = false, nw = 11900, level = 18, loc = Vector(6100, 2890, 256) },
			{ pid = 1, pos = 2, nw = 12500, level = 18, hpPct = 1.00, atkRange = 520, loc = Vector(6350, 3450, 256) },
			{ pid = 2, pos = 3, nw = 10400, level = 17, hpPct = 1.00, atkRange = 150, loc = Vector(6380, 3520, 256) },
			{ pid = 3, pos = 4, nw = 6800,  level = 17, hpPct = 1.00, atkRange = 600, loc = Vector(6320, 3580, 256) },
			{ pid = 4, pos = 5, alive = false, nw = 5400, level = 14, loc = Vector(5430, -70, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, alive = false, nw = 13200, level = 18, loc = Vector(6170, 1520, 128) },
			{ pid = 6, pos = 2, nw = 17900, level = 22, hpPct = 0.95, loc = Vector(6300, 2950, 256) },
			{ pid = 7, pos = 3, nw = 11300, level = 19, hpPct = 0.95, loc = Vector(6280, 3100, 256) },
			{ pid = 8, pos = 4, nw = 9700,  level = 17, hpPct = 0.95, loc = Vector(6290, 3050, 256) },
			{ pid = 9, pos = 5, nw = 10200, level = 18, hpPct = 0.95, loc = Vector(6200, 3020, 256) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	w.Strategy.UpdateTracker()
	local DefDes = require(GetScriptDirectory() .. "/FunLib/defend/desire")
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	local dBot = DefDes.GetDefendDesire(w.allies[2], LANE_BOT)
	AssertGe(dBot, 0.94, string.format("Suicidal 3v4 Dire HG defenders missing Pos 1 must keep defend control >=0.94 (got %.2f)", dBot))
	w.allies[2]._actions = {}
	DefThink.DefendThink(w.allies[2], LANE_BOT)
	local charged = false
	for _, a in ipairs(w.allies[2]._actions) do
		if a.kind == "attack" and a.target ~= nil and a.target:IsHero() then charged = true end
	end
	AssertFalse(charged, "Suicidal 3v4 Dire Bot T3 defenders missing Pos 1 must kite/hold deep until Pos 1 respawns instead of wiping 0-3!")
end)

Test({
	id = "R13-MID-PROACTIVE-COURIER-SUSTAIN",
	name = "R13: Harassed Pos 2 midlaner at 54% HP with 0 regen items left MUST proactively ship courier healing sustain even while passive/last-charge regen is 9 HP/s",
	source = "R13 / purchase/consumables_and_special.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 75, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 900, level = 2, loc = Vector(-5500, 4800, 128) },
			{ pid = 1, pos = 2, nw = 900, level = 2, hpPct = 0.54, loc = Vector(800, 650, 128) },
			{ pid = 2, pos = 3, nw = 850, level = 2, loc = Vector(5800, -4800, 128) },
			{ pid = 3, pos = 4, nw = 700, level = 2, loc = Vector(5700, -4600, 128) },
			{ pid = 4, pos = 5, nw = 700, level = 2, loc = Vector(-5600, 4700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 900, level = 2, loc = Vector(5500, -5200, 128) },
			{ pid = 6, pos = 2, nw = 950, level = 2, loc = Vector(-300, -250, 128) },
			{ pid = 7, pos = 3, nw = 850, level = 2, loc = Vector(-5800, 4200, 128) },
			{ pid = 8, pos = 4, nw = 700, level = 2, loc = Vector(-5900, 4100, 128) },
			{ pid = 9, pos = 5, nw = 700, level = 2, loc = Vector(5600, -5100, 128) },
		},
	})
	local midBot = w.allies[2]
	midBot._gold = 350
	midBot._hpRegen = 9.0
	midBot._actions = {}
	local Cons = require(GetScriptDirectory() .. "/FunLib/purchase/consumables_and_special")
	local origStock, origCost = _G.GetItemStockCount, _G.GetItemCost
	_G.GetItemStockCount = function() return 4 end
	_G.GetItemCost = function() return 110 end
	local mockSolver = {
		GetTotalFreeSlots = function() return 6 end,
		ComputeTargetPeakExtraSlots = function() return 1 end,
		HasSufficientTp = function() return true end,
	}
	local okCons, errCons = pcall(Cons.HandleConsumablesAndPolling, midBot, {
		currentTime = WORLD.time, botLevel = 2, botGold = 350, botWorth = 900,
		botMode = BOT_MODE_LANING, botHP = 0.54, botCourierValue = 0, botStashValue = 0,
		botDistanceFromFountain = 7600, buyBootsStatus = false, lastBootsCheck = 0,
		buyRD = true, botName = midBot:GetUnitName(),
	}, { solver = mockSolver })
	_G.GetItemStockCount, _G.GetItemCost = origStock, origCost
	AssertTrue(okCons, "HandleConsumablesAndPolling must execute cleanly: " .. tostring(errCons))
	local bought = false
	for _, a in ipairs(midBot._actions) do
		if a.kind == "buy" then bought = true end
	end
	AssertTrue(bought, "Pos 2 midlaner at 54% HP with 0 regen items left must proactively buy courier healing sustain instead of crashing to 18% HP!")
end)

Test({
	id = "R13-SOFT-TORMENTOR-CANCELS-ON-2PLUS-DEFENDERS-BEFORE-PIT",
	name = "R13: Soft Tormentor in march/attack phase MUST cancel team-wide when >=2 allies pull off to defend a tower and Tormentor is not yet engaged by >=3",
	source = "R13 / strategy/tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 28 * 60 + 40, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 7600,  level = 13, loc = Vector(-1740, 4570, 128) },
			{ pid = 1, pos = 2, nw = 10100, level = 16, loc = Vector(-6710, 6290, 128) },
			{ pid = 2, pos = 3, nw = 8300,  level = 14, loc = Vector(-2650, 5520, 128) },
			{ pid = 3, pos = 4, nw = 4100,  level = 12, loc = Vector(-2400, 4800, 128) },
			{ pid = 4, pos = 5, nw = 5300,  level = 11, loc = Vector(-4000, 5370, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 11300, level = 16, loc = Vector(830, -4860, 128) },
			{ pid = 6, pos = 2, nw = 12600, level = 19, loc = Vector(1820, 2130, 128) },
			{ pid = 7, pos = 3, nw = 8700,  level = 13, loc = Vector(2290, 1570, 128) },
			{ pid = 8, pos = 4, nw = 7300,  level = 14, loc = Vector(2270, 1940, 128) },
			{ pid = 9, pos = 5, nw = 6200,  level = 13, loc = Vector(1940, 1730, 128) },
		},
	})
	w.State.tormentorKilledCount = 1
	w.State.tormentorLastKillTime = 16 * 60
	w.State.tormentorLockActive = true
	w.State.tormentorStage = "attack"
	w.State.assignedDefenders = {
		[0] = { lane = LANE_MID, untilTime = WORLD.time + 5.0 },
		[2] = { lane = LANE_MID, untilTime = WORLD.time + 5.0 },
		[3] = { lane = LANE_MID, untilTime = WORLD.time + 5.0 },
	}
	w.Strategy.UpdateTracker()
	local lock = w.Strategy.GetTormentorLockLevel()
	AssertEq(lock, "none", string.format("Unengaged soft Tormentor must cancel cleanly ('none') when >=2 teammates pull off to defend Mid T2 (got %s)", tostring(lock)))
end)

Test({
	id = "R13-TORMENTOR-RETRY-BEHIND-DEMOTES-FROM-HARD",
	name = "R13: Cross-map enemy-half 1st Tormentor past 20m with >=4 enemies alive (or behind failed retry) MUST demote from hard lock, while <=3 alive enemies still allows hard punish",
	source = "R13 / strategy/tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 22 * 60, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8200, level = 14, maxHp = 1850, armor = 14, atkDmg = 185, spa = 0.62, hpPct = 1.00, loc = Vector(-2100, 4600, 128) },
			{ pid = 1, pos = 2, nw = 8800, level = 15, maxHp = 1800, armor = 12, atkDmg = 180, spa = 0.65, hpPct = 1.00, loc = Vector(900, 1100, 128) },
			{ pid = 2, pos = 3, nw = 7600, level = 14, maxHp = 2200, armor = 16, atkDmg = 140, spa = 0.85, hpPct = 1.00, loc = Vector(3200, 2600, 128) },
			{ pid = 3, pos = 4, nw = 5200, level = 12, maxHp = 1450, armor = 10, atkDmg = 95,  spa = 1.05, hpPct = 1.00, loc = Vector(1800, 2400, 128) },
			{ pid = 4, pos = 5, nw = 4800, level = 11, maxHp = 1350, armor = 10, atkDmg = 90,  spa = 1.10, hpPct = 1.00, loc = Vector(-1500, 4100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7500, level = 14, loc = Vector(-2800, -1800, 128) },
			{ pid = 6, pos = 2, nw = 8200, level = 15, loc = Vector(-1200, -900, 128) },
			{ pid = 7, pos = 3, nw = 6800, level = 14, loc = Vector(-3400, 1200, 128) },
			{ pid = 8, pos = 4, nw = 5200, level = 12, loc = Vector(-2100, -1600, 128) },
			{ pid = 9, pos = 5, nw = 4800, level = 11, loc = Vector(-1700, -2400, 128) },
		},
	})
	w.State.tormentorKilledCount = 0
	w.State.tormentorFailCount = 0
	w.State.tormentorDriverLastTick = WORLD.time
	w.Strategy.UpdateTracker()
	-- At 22:00 (enemy-half bot-right corner for Dire) with all 5 enemies alive & only +2k lead -> MUST NOT hard-march 12,000u into trap!
	local lockTrap = w.Strategy.GetTormentorLockLevel()
	AssertEq(lockTrap, "none", string.format("22:00 enemy-half Tormentor with 5 alive enemies and +2k lead must demote & abort ('none'), got %s", tostring(lockTrap)))

	-- Once 2 enemies are dead (<=3 alive) -> enemy-half Tormentor punish IS allowed as 'hard'!
	local w2 = BuildWorld({
		myTeam = TEAM_DIRE, time = 22 * 60, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 8200, level = 14, maxHp = 1850, armor = 14, atkDmg = 185, spa = 0.62, hpPct = 1.00, loc = Vector(-2100, 4600, 128) },
			{ pid = 1, pos = 2, nw = 8800, level = 15, maxHp = 1800, armor = 12, atkDmg = 180, spa = 0.65, hpPct = 1.00, loc = Vector(900, 1100, 128) },
			{ pid = 2, pos = 3, nw = 7600, level = 14, maxHp = 2200, armor = 16, atkDmg = 140, spa = 0.85, hpPct = 1.00, loc = Vector(3200, 2600, 128) },
			{ pid = 3, pos = 4, nw = 5200, level = 12, maxHp = 1450, armor = 10, atkDmg = 95,  spa = 1.05, hpPct = 1.00, loc = Vector(1800, 2400, 128) },
			{ pid = 4, pos = 5, nw = 4800, level = 11, maxHp = 1350, armor = 10, atkDmg = 90,  spa = 1.10, hpPct = 1.00, loc = Vector(-1500, 4100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7500, level = 14, alive = false, respawnRemaining = 35, loc = Vector(-6800, -6400, 384) },
			{ pid = 6, pos = 2, nw = 8200, level = 15, alive = false, respawnRemaining = 35, loc = Vector(-6800, -6400, 384) },
			{ pid = 7, pos = 3, nw = 6800, level = 14, loc = Vector(-3400, 1200, 128) },
			{ pid = 8, pos = 4, nw = 5200, level = 12, loc = Vector(-2100, -1600, 128) },
			{ pid = 9, pos = 5, nw = 4800, level = 11, loc = Vector(-1700, -2400, 128) },
		},
	})
	w2.State.tormentorKilledCount = 0
	w2.State.tormentorFailCount = 0
	w2.State.tormentorDriverLastTick = WORLD.time
	w2.Strategy.UpdateTracker()
	local lockPunish = w2.Strategy.GetTormentorLockLevel()
	AssertEq(lockPunish, "hard", string.format("22:00 enemy-half Tormentor with 2 dead enemies (<=3 alive) must engage 'hard' (got %s)", tostring(lockPunish)))

	-- If behind and prior attempt failed (failCount=1), demote back to 'none' on enemy half even with 2 dead!
	w2.enemies[3]._nw = 18000; w2.enemies[4]._nw = 12000
	w2.State.tormentorLockActive = false
	w2.State.tormentorFailCount = 1
	w2.State.lastTrackerUpdate = -100
	w2.Strategy.UpdateTracker()
	local lockRetry = w2.Strategy.GetTormentorLockLevel()
	AssertEq(lockRetry, "none", string.format("Failed behind 1st Tormentor retry on enemy half must demote & abort ('none'), got %s", tostring(lockRetry)))
end)

Test({
	id = "R13-MID-FOG-RIVER-RUNE-SWEEP-AND-SAFE-LOWHP",
	name = "R13: Midlaner at 38% HP with zero nearby enemies and unchecked fog river rune at 4:25 MUST still sweep it instead of starving for 2 minutes",
	source = "R13 / rune/rune_desire.lua & rune_selection.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 4 * 60 + 25, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 1500, level = 4, loc = Vector(-5600, 4800, 128) },
			{ pid = 1, pos = 2, nw = 1550, level = 4, hpPct = 0.38, mpPct = 0.12, lane = LANE_MID, loc = Vector(420, 360, 128) },
			{ pid = 2, pos = 3, nw = 1400, level = 4, loc = Vector(6100, -4500, 128) },
			{ pid = 3, pos = 4, nw = 900,  level = 3, loc = Vector(5900, -4300, 128) },
			{ pid = 4, pos = 5, nw = 850,  level = 3, loc = Vector(-5500, 4700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 1400, level = 4, loc = Vector(5500, -5200, 128) },
			{ pid = 6, pos = 2, nw = 1800, level = 4, loc = Vector(-1500, 950, 128), visible = false, lastSeenAgo = 8.0 },
			{ pid = 7, pos = 3, nw = 1350, level = 4, loc = Vector(-5900, 4300, 128) },
			{ pid = 8, pos = 4, nw = 950,  level = 3, loc = Vector(-6100, 4200, 128) },
			{ pid = 9, pos = 5, nw = 900,  level = 3, loc = Vector(5200, -5400, 128) },
		},
	})
	WORLD.runeStatus = {
		[RUNE_POWERUP_1] = RUNE_STATUS_MISSING,
		[RUNE_POWERUP_2] = RUNE_STATUS_UNKNOWN,
		[RUNE_BOUNTY_1] = RUNE_STATUS_MISSING,
		[RUNE_BOUNTY_2] = RUNE_STATUS_MISSING,
	}
	local runeMode = w.loadMode("mode_rune_generic.lua")
	local des = runeMode.GetDesire()
	AssertGe(des, 0.72, string.format("38%% HP Midlaner with 0 visible enemies must sweep unchecked 4:25 river rune (got %.2f)", des))
end)

Test({
	id = "R13-LV6-BURST-LANING-THREAT-RESPECTS-KILL-RANGE",
	name = "R13: 65% HP midlaner facing a Lv7 full-mana nuker within cast threat range MUST enter cautious posture instead of capping lethalRatio at 0.42",
	source = "R13 / strategy/laning_swap.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 7 * 60 + 20, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 2200, level = 5, loc = Vector(-6200, 3200, 128) },
			{ pid = 1, pos = 2, nw = 2100, level = 6, maxHp = 900, hpPct = 0.65, lane = LANE_MID, loc = Vector(650, 580, 128) },
			{ pid = 2, pos = 3, nw = 2200, level = 5, loc = Vector(5600, -5600, 128) },
			{ pid = 3, pos = 4, nw = 1350, level = 4, loc = Vector(5700, -4900, 128) },
			{ pid = 4, pos = 5, nw = 1500, level = 4, loc = Vector(-6100, 3300, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 2150, level = 4, loc = Vector(5500, -6100, 128) },
			{ pid = 6, pos = 2, nw = 3400, level = 7, hpPct = 0.92, mpPct = 0.80, atkRange = 670, loc = Vector(120, 120, 128) },
			{ pid = 7, pos = 3, nw = 1750, level = 4, loc = Vector(-6300, 2900, 128) },
			{ pid = 8, pos = 4, nw = 1400, level = 4, loc = Vector(-6250, 2650, 128) },
			{ pid = 9, pos = 5, nw = 1700, level = 5, loc = Vector(5000, -6100, 128) },
		},
	})
	w.enemies[2].GetEstimatedDamageToTarget = function() return 760 end
	local th = w.Strategy.EvaluateLaningThreat(w.allies[2])
	AssertEq(th.posture, "cautious", string.format("65%% HP Lv6 midlaner facing 760-burst Lv7 nuker at 700u must enter cautious posture (got %s, ratio=%.2f)", tostring(th.posture), th.lethalRatio or 0))
	AssertGe(th.lethalRatio, 0.75, string.format("Lv7 full-mana nuker lethalRatio must reflect real burst (>=0.75, got %.2f)", th.lethalRatio or 0))
end)

Test({
	id = "R13-MID-RIVER-RUNE-BEATS-LANING-AT-2000U",
	name = "R13: Midlaner standing 2050u away in mid lane at 6:20 MUST score >=0.855 rune desire to beat LANING (0.76/0.84) instead of leaving river runes untaken",
	source = "R13 / rune/rune_desire.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 6 * 60 + 20, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 1900, level = 5, loc = Vector(-5800, 4600, 128) },
			{ pid = 1, pos = 2, nw = 2000, level = 5, hpPct = 0.62, mpPct = 0.30, lane = LANE_MID, loc = Vector(1150, 820, 128) },
			{ pid = 2, pos = 3, nw = 2400, level = 5, loc = Vector(5800, -4500, 128) },
			{ pid = 3, pos = 4, nw = 1400, level = 4, loc = Vector(5700, -4300, 128) },
			{ pid = 4, pos = 5, nw = 1300, level = 4, loc = Vector(-5700, 4700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 1800, level = 4, loc = Vector(5500, -5200, 128) },
			{ pid = 6, pos = 2, nw = 2400, level = 6, loc = Vector(-1400, -1100, 128), visible = false, lastSeenAgo = 6.0 },
			{ pid = 7, pos = 3, nw = 1900, level = 5, loc = Vector(-6100, 4100, 128) },
			{ pid = 8, pos = 4, nw = 1400, level = 4, loc = Vector(-6200, 4000, 128) },
			{ pid = 9, pos = 5, nw = 1500, level = 4, loc = Vector(5200, -5400, 128) },
		},
	})
	WORLD.runeStatus = {
		[RUNE_POWERUP_1] = RUNE_STATUS_MISSING,
		[RUNE_POWERUP_2] = RUNE_STATUS_UNKNOWN,
		[RUNE_BOUNTY_1] = RUNE_STATUS_MISSING,
		[RUNE_BOUNTY_2] = RUNE_STATUS_MISSING,
	}
	local des = w.loadMode("mode_rune_generic.lua").GetDesire()
	AssertGe(des, 0.855, string.format("Midlaner 2050u from unchecked 6:20 river rune must beat LANING 0.84 (got %.3f)", des))
end)

Test({
	id = "R13-LANING-LV6-NO-LOWHP-EVEN-TOWER-DIVE",
	name = "R13: Lv6 laning hero at 39% HP MUST NOT dive an enemy T1 tower without creep cushion in an even 2v2 against a 70% HP enemy",
	source = "R13 / attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 9 * 60 + 15, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 2000, level = 5, loc = Vector(-5600, 5200, 128) },
			{ pid = 1, pos = 2, nw = 2500, level = 7, loc = Vector(650, 470, 128) },
			{ pid = 2, pos = 3, nw = 3500, level = 6, hpPct = 0.39, lane = LANE_BOT, loc = Vector(5550, -5850, 128) },
			{ pid = 3, pos = 4, nw = 1900, level = 5, hpPct = 0.85, lane = LANE_BOT, loc = Vector(5900, -5300, 128) },
			{ pid = 4, pos = 5, nw = 1500, level = 5, loc = Vector(-5400, 4900, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 2000, level = 5, hpPct = 0.72, loc = Vector(5000, -6150, 128) },
			{ pid = 6, pos = 2, nw = 3400, level = 7, loc = Vector(-400, -100, 128) },
			{ pid = 7, pos = 3, nw = 2400, level = 5, loc = Vector(-5800, 5100, 128) },
			{ pid = 8, pos = 4, nw = 1700, level = 5, loc = Vector(-6200, 5000, 128) },
			{ pid = 9, pos = 5, nw = 1900, level = 5, hpPct = 0.50, loc = Vector(5150, -6200, 128) },
		},
	})
	local Atk = dofile("bots/FunLib/attack/native_attack.lua")
	local des = Atk.GetDesire(w.allies[3], Atk.CreateState())
	AssertLe(des, 0.05, string.format("39%% HP Lv6 laning hero without creep cushion must NOT dive enemy T1 in even 2v2 vs 72%% HP enemy (got %.2f)", des))
end)

Test({
	id = "R13-COURIER-NO-8000U-FOUNTAIN-LOOP-ON-DELIVERY",
	name = "R13: Loaded returning courier 4300u from living sidelane owner (8150u from Fountain) MUST resume delivery instead of flying back to base; close handover must NOT panic-abort on an enemy 650u away",
	source = "R13 / courier_usage.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 8 * 60 + 10, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 2000, level = 5, loc = Vector(-5380, 5550, 128) },
			{ pid = 1, pos = 2, nw = 2800, level = 7, loc = Vector(130, 130, 128) },
			{ pid = 2, pos = 3, nw = 2800, level = 6, loc = Vector(6000, -4800, 128) },
			{ pid = 3, pos = 4, nw = 1700, level = 5, loc = Vector(6100, -4400, 128) },
			{ pid = 4, pos = 5, nw = 1300, level = 4, loc = Vector(-5500, 5400, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 1900, level = 5, loc = Vector(5500, -5600, 128) },
			{ pid = 6, pos = 2, nw = 2800, level = 6, loc = Vector(-1000, -900, 128) },
			{ pid = 7, pos = 3, nw = 2200, level = 5, atkRange = 150, loc = Vector(-6030, 5200, 128) },
			{ pid = 8, pos = 4, nw = 1600, level = 5, atkRange = 400, loc = Vector(-6190, 4760, 128) },
			{ pid = 9, pos = 5, nw = 1700, level = 5, loc = Vector(5200, -5500, 128) },
		},
	})
	local bot1 = w.allies[1]
	bot1.GetCourierValue = function() return 610 end
	bot1.GetStashValue = function() return 0 end
	bot1.GetItemInSlot = function() return nil end
	local courierActs = {}
	bot1.ActionImmediate_Courier = function(_, _, act) courierActs[#courierActs + 1] = act end

	local courLoc = Vector(-1080, 5540, 128)
	local mockCour = {
		IsNull = function() return false end,
		IsAlive = function() return true end,
		IsHero = function() return false end,
		IsBuilding = function() return false end,
		GetTeam = function() return TEAM_DIRE end,
		GetPlayerID = function() return 0 end,
		GetHealth = function() return 150 end,
		GetMaxHealth = function() return 150 end,
		OriginalGetHealth = function() return 150 end,
		OriginalGetMaxHealth = function() return 150 end,
		GetUnitName = function() return "npc_dota_courier" end,
		GetLocation = function() return courLoc end,
		DistanceFromFountain = function() return 8150 end,
		DistanceFromSecretShop = function() return 4000 end,
		GetAbilityByName = function() return nil end,
		GetItemInSlot = function() return nil end,
	}
	bot1.theCourier = mockCour
	local origGetCourState = _G.GetCourierState
	_G.GetCourierState = function() return COURIER_STATE_RETURNING_TO_BASE end
	local CourMod = require(GetScriptDirectory() .. "/FunLib/" .. "item" .. "_usage/courier_usage")
	local X = {}
	local cState = { bot = bot1, team = TEAM_DIRE, nCourierReturnTime = -100, nCourierLastActionTime = -100, nCourierDeliverTime = -100 }
	local api = CourMod.Register(X, cState)

	-- Case 1: Returning courier loaded with 610g at 4300u from owner vs 8150u from Fountain must transfer instead of looping home!
	api.CourierUsageComplement()
	AssertEq(courierActs[1], COURIER_ACTION_TRANSFER_ITEMS, string.format("Loaded returning courier closer to living owner than Fountain must resume transfer (got %s)", tostring(courierActs[1])))

	-- Case 2: Courier handing off items 350u behind owner while enemies are 650u away on wave must NOT panic-abort!
	courLoc = Vector(-5150, 5600, 128)
	AssertFalse(X.IsCourierTargetedByUnit(mockCour), "Courier handing off items right behind living owner must NOT panic-return when un-targeted enemy is 650u away")
	_G.GetCourierState = origGetCourState
end)

Test({
	id = "R13-NO-BLIND-3MAN-T2-DIVE-INTO-FOG",
	name = "R13: Core trio MUST NOT dive under a full-HP un-cushioned enemy T2 for a 74% HP enemy while T1 still stands or 4+ enemies are alive in fog",
	source = "R13 / attack/native_attack.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 14 * 60 + 40, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 3200, level = 8, hpPct = 0.66, loc = Vector(-2850, -2300, 128) },
			{ pid = 1, pos = 2, nw = 5400, level = 9, hpPct = 0.92, loc = Vector(-2330, -2080, 128) },
			{ pid = 2, pos = 3, nw = 5600, level = 8, hpPct = 0.85, loc = Vector(-1810, -1820, 128) },
			{ pid = 3, pos = 4, nw = 2300, level = 8, hpPct = 0.65, loc = Vector(8100, -250, 128) },
			{ pid = 4, pos = 5, nw = 1800, level = 7, hpPct = 1.00, loc = Vector(-6000, 700, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 2650, level = 6, hpPct = 0.85, visible = false, lastSeenAgo = 8.0, loc = Vector(-7700, -1000, 128) },
			{ pid = 6, pos = 2, nw = 4570, level = 9, hpPct = 0.55, visible = false, lastSeenAgo = 4.0, loc = Vector(-2060, -2780, 128) },
			{ pid = 7, pos = 3, nw = 3680, level = 6, hpPct = 0.74, visible = true,  loc = Vector(-3250, -2650, 128) },
			{ pid = 8, pos = 4, nw = 2630, level = 7, hpPct = 0.78, visible = false, lastSeenAgo = 6.0, loc = Vector(-5100, 4000, 128) },
			{ pid = 9, pos = 5, nw = 2900, level = 6, hpPct = 0.75, visible = false, lastSeenAgo = 5.0, loc = Vector(-3550, -2890, 128) },
		},
	})
	local t2Loc = GetTower(TEAM_RADIANT, TOWER_MID_2):GetLocation()
	w.allies[1]._loc = Vector(t2Loc.x + 280, t2Loc.y + 320, 128)
	w.allies[2]._loc = Vector(t2Loc.x + 680, t2Loc.y + 620, 128)
	w.allies[3]._loc = Vector(t2Loc.x + 1020, t2Loc.y + 880, 128)
	w.enemies[3]._loc = Vector(t2Loc.x - 180, t2Loc.y - 80, 128)
	w.State.lastTrackerUpdate = -100
	local Atk = dofile("bots/FunLib/attack/native_attack.lua")
	local des = Atk.GetDesire(w.allies[1], Atk.CreateState())
	AssertLe(des, 0.05, string.format("Pos 1 core MUST NOT dive under un-cushioned full-HP enemy Mid T2 for 74%% HP enemy with T1 alive & 5 enemies alive in fog (got %.2f)", des))
end)

Test({
	id = "R13-NO-TURNAROUND-AT-BASE-RAMP-FOOT",
	name = "R13: Retreating hero at own sidelane T3 ramp foot (~3000u from Ancient) MUST flag IsDroppingOffOwnHighGround=true against outward low-ground siegers instead of turning 1v5",
	source = "R13 / strategy/tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 19 * 60 + 40, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 4200, level = 10, loc = Vector(4350, 5890, 256) },
			{ pid = 1, pos = 2, nw = 6600, level = 11, loc = Vector(430, -6280, 128) },
			{ pid = 2, pos = 3, nw = 6300, level = 9,  loc = Vector(2610, 5770, 128) },
			{ pid = 3, pos = 4, nw = 3080, level = 9,  loc = Vector(3290, 5610, 256) },
			{ pid = 4, pos = 5, nw = 2490, level = 8,  loc = Vector(3650, 5630, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 3770, level = 7,  loc = Vector(1930, 5685, 128) },
			{ pid = 6, pos = 2, nw = 6520, level = 10, loc = Vector(1840, 5680, 128) },
			{ pid = 7, pos = 3, nw = 6010, level = 9,  loc = Vector(2325, 5730, 128) },
			{ pid = 8, pos = 4, nw = 4510, level = 8,  loc = Vector(2175, 5765, 128) },
			{ pid = 9, pos = 5, nw = 5230, level = 9,  loc = Vector(2030, 5745, 128) },
		},
	})
	WORLD.heightFn = function(loc) return (loc.z and loc.z >= 256) and 256 or 128 end
	AssertTrue(w.Strategy.IsDroppingOffOwnHighGround(w.allies[3], Vector(2325, 5730, 128)),
		"Hero retreating at sidelane T3 ramp foot (3015u from Ancient) must block outward turnaround into low-ground enemy squad")
	WORLD.heightFn = nil
end)

Test({
	id = "R13-ENEMY-HALF-TORMENTOR-NO-12S-LINGER-AND-TP-EXTRACT",
	name = "R13: Killing an enemy-half Tormentor with >=3 alive enemies MUST skip 12s Alleviation lingering and trigger immediate Fountain TP extraction",
	source = "R13 / strategy/tormentor_decision.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 21 * 60 + 20, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 6600, level = 11, hpPct = 0.48, loc = Vector(7850, -5950, 128) },
			{ pid = 1, pos = 2, nw = 7000, level = 13, hpPct = 0.65, loc = Vector(7900, -5850, 128) },
			{ pid = 2, pos = 3, nw = 8400, level = 11, hpPct = 0.72, loc = Vector(7800, -6050, 128) },
			{ pid = 3, pos = 4, nw = 2200, level = 10, hpPct = 0.65, loc = Vector(8000, -5750, 128) },
			{ pid = 4, pos = 5, nw = 2900, level = 9,  hpPct = 0.50, loc = Vector(7950, -5800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 3500, level = 8,  loc = Vector(6100, -4750, 128), visible = false, lastSeenAgo = 8.0 },
			{ pid = 6, pos = 2, nw = 7800, level = 11, loc = Vector(6060, -4870, 128), visible = false, lastSeenAgo = 8.0 },
			{ pid = 7, pos = 3, nw = 5100, level = 8,  loc = Vector(6240, -4420, 128), visible = false, lastSeenAgo = 8.0 },
			{ pid = 8, pos = 4, nw = 3100, level = 8,  loc = Vector(6200, -4520, 128), visible = false, lastSeenAgo = 8.0 },
			{ pid = 9, pos = 5, nw = 4300, level = 8,  loc = Vector(6060, -4990, 128), visible = false, lastSeenAgo = 8.0 },
		},
	})
	w.Strategy.UpdateTracker()
	w.Strategy.RecordTormentorKilled(WORLD.time, Vector(7744, -6208, 128))
	WORLD.time = WORLD.time + 2.0
	local dec = w.Strategy.EvaluateTormentorDecision(w.allies[1])
	AssertFalse(dec.active, string.format("Must NOT linger 12s soaking heal in enemy-half corner after killing Tormentor (got phase=%s)", tostring(dec.phase)))
	AssertTrue(w.Strategy.ShouldTPExtractAfterEnemyTormentor(w.allies[1]),
		"Injured hero in enemy-half Tormentor corner with 5 enemies alive must trigger Fountain TP extraction")
end)

Test({
	id = "R13-STAGING-WAIT-FARMS-NEARBY-CREEPS-AND-NEUTRALS",
	name = "R13: Any hero staging-waiting at a safe rally anchor for missing cores MUST farm adjacent safe lane creeps or neutral camps instead of idling",
	source = "R13 / strategy/neutral_farming.lua",
}, function()
	local anchor = Vector(1200, -1800, 128)
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 24 * 60, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 10500, level = 15, loc = Vector(-5000, 4800, 128) },
			{ pid = 1, pos = 2, nw = 11200, level = 16, hpPct = 0.90, atkDmg = 175, spa = 0.62, loc = Vector(1300, -1700, 128) },
			{ pid = 2, pos = 3, nw = 9200,  level = 14, hpPct = 0.92, loc = Vector(1450, -1650, 128) },
			{ pid = 3, pos = 4, nw = 5100,  level = 12, hpPct = 0.95, loc = Vector(1500, -1750, 128) },
			{ pid = 4, pos = 5, nw = 4800,  level = 12, hpPct = 0.95, loc = Vector(1550, -1800, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9000, level = 14, loc = Vector(-5800, -5400, 128) },
			{ pid = 6, pos = 2, nw = 9800, level = 15, loc = Vector(-5700, -5500, 128) },
			{ pid = 7, pos = 3, nw = 8200, level = 14, loc = Vector(-5600, -5600, 128) },
			{ pid = 8, pos = 4, nw = 5000, level = 12, loc = Vector(-5900, -5300, 128) },
			{ pid = 9, pos = 5, nw = 4900, level = 12, loc = Vector(-5850, -5450, 128) },
		},
	})
	local nLoc = Vector(1650, -1400, 128)
	local neutral = {
		IsNull = function() return false end,
		IsAlive = function() return true end,
		CanBeSeen = function() return true end,
		IsBuilding = function() return false end,
		IsHero = function() return false end,
		IsCreep = function() return true end,
		IsAncientCreep = function() return false end,
		IsInvulnerable = function() return false end,
		IsAttackImmune = function() return false end,
		GetTeam = function() return TEAM_NEUTRAL end,
		GetUnitName = function() return "npc_dota_neutral_generic" end,
		GetLocation = function() return nLoc end,
		GetHealth = function() return 420 end,
		GetMaxHealth = function() return 420 end,
		GetArmor = function() return 1 end,
		HasModifier = function() return false end,
	}
	w.allies[2].GetNearbyNeutralCreeps = function() return { neutral } end
	w.allies[2]._actions = {}
	local farmed = w.Strategy.TryFarmDuringStagingWait(w.allies[2], anchor, 1300, 10.5, true)
	AssertTrue(farmed, "Staging-waiting core with zero nearby enemies must farm adjacent neutral camp instead of standing idle")

	-- When an enemy hero appears right beside the rally anchor, stop wait-farming immediately!
	w.enemies[2]._loc = Vector(1500, -1900, 128)
	local farmedUnsafe = w.Strategy.TryFarmDuringStagingWait(w.allies[2], anchor, 1300, 10.5, true)
	AssertFalse(farmedUnsafe, "Staging-waiting hero must NOT farm neutrals when enemy hero is inside 1400u threat range")
end)

Test({
	id = "R13-OUTER-PUSH-STAGING-NEVER-RELEASES-WITHOUT-AEGIS-CORE",
	name = "R13: 14s outer-push staging timeout MUST NOT release a 4-man push missing the Aegis-carrying Pos 1 core 6500u away",
	source = "R13 / strategy/push_campaign.lua",
}, function()
	local objLoc = Vector(-360, -6250, 128)
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 35 * 60 + 25, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 13600, level = 19, hasAegis = true, loc = Vector(3930, 84, 128) },
			{ pid = 1, pos = 2, nw = 13400, level = 19, loc = Vector(-260, -4830, 128) },
			{ pid = 2, pos = 3, nw = 9200,  level = 16, loc = Vector(-360, -4770, 128) },
			{ pid = 3, pos = 4, nw = 6500,  level = 15, loc = Vector(270, -4300, 128) },
			{ pid = 4, pos = 5, nw = 5900,  level = 15, loc = Vector(-220, -4720, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 8500,  level = 15, loc = Vector(-790, -5290, 128) },
			{ pid = 6, pos = 2, nw = 13100, level = 19, loc = Vector(-830, -5090, 128) },
			{ pid = 7, pos = 3, nw = 9900,  level = 17, loc = Vector(-40, -4670, 128) },
			{ pid = 8, pos = 4, nw = 6600,  level = 15, loc = Vector(-540, -4820, 128) },
			{ pid = 9, pos = 5, nw = 6900,  level = 15, loc = Vector(60, -4520, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_BOT_1] = true } },
	})
	w.State.pushCampaign = { active = true, lane = LANE_BOT, targetTier = 2, outerStageSince = WORLD.time - 16.0 }
	w.Strategy.UpdateTracker()
	AssertFalse(w.Strategy.GetOuterPushStagingReady(LANE_BOT, 2, objLoc),
		"14s staging timeout must NOT release 4v5 outer T2 push while Aegis-carrying Pos 1 is 6500u away!")

	-- Once the Aegis-carrying Pos 1 arrives on site, staging releases cleanly!
	w.allies[1]._loc = Vector(-150, -4900, 128)
	w.State.lastTrackerUpdate = -100
	w.Strategy.UpdateTracker()
	AssertTrue(w.Strategy.GetOuterPushStagingReady(LANE_BOT, 2, objLoc),
		"Once Aegis-carrying Pos 1 arrives at the outer T2 staging zone, staging must release cleanly")
end)

Test({
	id = "R13-HG-HEALTHY-CORES-FINISH-WOUNDED-ENEMIES-ON-PLATEAU",
	name = "R13: 2+ healthy cores on own T3 High Ground MUST finish wounded (<34% HP) enemies already on the plateau instead of freeze-kiting away",
	source = "R13 / defend/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 37 * 60 + 35, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 13800, level = 19, hpPct = 0.98, atkRange = 330, loc = Vector(6200, 3350, 256) },
			{ pid = 1, pos = 2, nw = 13000, level = 19, hpPct = 1.00, atkRange = 520, loc = Vector(6180, 3450, 256) },
			{ pid = 2, pos = 3, nw = 9400,  level = 17, alive = false, respawnRemaining = 35, loc = Vector(6230, 3270, 256) },
			{ pid = 3, pos = 4, nw = 6600,  level = 15, alive = false, respawnRemaining = 25, loc = Vector(6265, 2340, 128) },
			{ pid = 4, pos = 5, nw = 5900,  level = 15, alive = false, respawnRemaining = 34, loc = Vector(6288, 3380, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 9600,  level = 16, hpPct = 0.14, loc = Vector(6240, 3100, 256) },
			{ pid = 6, pos = 2, nw = 14200, level = 20, hpPct = 0.95, loc = Vector(-2097, -3393, 128) },
			{ pid = 7, pos = 3, nw = 11100, level = 18, hpPct = 0.16, loc = Vector(6250, 3050, 256) },
			{ pid = 8, pos = 4, nw = 8100,  level = 16, hpPct = 0.19, loc = Vector(6220, 3020, 256) },
			{ pid = 9, pos = 5, nw = 7300,  level = 16, hpPct = 0.36, loc = Vector(6210, 2980, 256) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_BOT_1] = true, [TOWER_BOT_2] = true } },
	})
	WORLD.heightFn = function(loc) return (loc.z and loc.z >= 256) and 256 or 128 end
	w.Strategy.UpdateTracker()
	local DefThink = require(GetScriptDirectory() .. "/FunLib/defend/think")
	w.allies[1]._actions = {}
	DefThink.DefendThink(w.allies[1], LANE_BOT)
	local attacked = false
	for _, a in ipairs(w.allies[1]._actions) do
		if a.kind == "attack" and a.target ~= nil and a.target:IsHero() then attacked = true end
	end
	WORLD.heightFn = nil
	AssertTrue(attacked, "Healthy Pos 1 + Pos 2 on Dire Bot T3 HG must attack & finish 14-19% HP wounded enemies on the plateau instead of kiting away!")
end)

Test({
	id = "R13-OUTER-PUSH-STAGING-RELEASES-4MAN-DOUBLE-CARRY-VS-3",
	name = "R13: 4-man squad with BOTH Pos 1 & Pos 2 on site dominating local defense (+17k vs 3 alive enemies) MUST release immediately even while Pos 3 split-pushes another lane",
	source = "R13 / strategy/push_campaign.lua",
}, function()
	local objLoc = Vector(-6500, -870, 128)
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 42 * 60 + 25, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 18500, level = 22, loc = Vector(-6100, -210, 128) },
			{ pid = 1, pos = 2, nw = 16300, level = 21, loc = Vector(-5600, -100, 128) },
			{ pid = 2, pos = 3, nw = 10500, level = 18, loc = Vector(3360, -780, 128) },
			{ pid = 3, pos = 4, nw = 7400,  level = 16, loc = Vector(-5750, 300, 128) },
			{ pid = 4, pos = 5, nw = 6500,  level = 16, loc = Vector(-5900, 40, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10100, level = 17, loc = Vector(-6600, -3060, 128) },
			{ pid = 6, pos = 2, nw = 15200, level = 21, alive = false, respawnRemaining = 45, loc = Vector(-6800, -6400, 384) },
			{ pid = 7, pos = 3, nw = 11500, level = 19, loc = Vector(-4200, -3690, 128) },
			{ pid = 8, pos = 4, nw = 7600,  level = 16, loc = Vector(-4180, -3880, 128) },
			{ pid = 9, pos = 5, nw = 8000,  level = 17, alive = false, respawnRemaining = 25, loc = Vector(-6800, -6400, 384) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
	})
	w.State.pushCampaign = { active = true, lane = LANE_TOP, targetTier = 2 }
	w.Strategy.UpdateTracker()
	AssertTrue(w.Strategy.GetOuterPushStagingReady(LANE_TOP, 2, objLoc),
		"4-man double-carry squad (48.7k vs 31k) must immediately release outer T2 push instead of timing out 22s waiting for split-pushing Pos 3!")
end)

Test({
	id = "R13-PUSH-ESCORTS-STALLED-WAVE-WHEN-AT-EMPTY-BACKDOOR-T2",
	name = "R13: Pusher standing next to empty enemy T2 with 0 allied creeps MUST walk back to escort stalled lane wave 5900u behind instead of idling at tower",
	source = "R13 / push/think.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 59 * 60 + 40, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 24000, level = 26, loc = Vector(-6420, -520, 128) },
			{ pid = 1, pos = 2, nw = 23500, level = 26, loc = Vector(-6230, -1120, 128) },
			{ pid = 2, pos = 3, nw = 13300, level = 21, loc = Vector(-5900, -400, 128) },
			{ pid = 3, pos = 4, nw = 15600, level = 21, loc = Vector(-5600, -300, 128) },
			{ pid = 4, pos = 5, nw = 11000, level = 19, loc = Vector(-5700, -250, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 19200, level = 26, loc = Vector(4045, -5150, 128) },
			{ pid = 6, pos = 2, nw = 21000, level = 26, alive = false, respawnRemaining = 40, loc = Vector(-6800, -6400, 384) },
			{ pid = 7, pos = 3, nw = 17500, level = 25, loc = Vector(3320, -6500, 128) },
			{ pid = 8, pos = 4, nw = 12800, level = 22, loc = Vector(-6190, -3420, 128) },
			{ pid = 9, pos = 5, nw = 11200, level = 21, loc = Vector(-6130, 5800, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
		laneFrontLoc = { [TEAM_DIRE] = { [LANE_TOP] = Vector(-6000, 5000, 128) } },
	})
	w.State.pushCampaign = { active = true, lane = LANE_TOP, targetTier = 2 }
	w.Strategy.UpdateTracker()
	local PushThink = require(GetScriptDirectory() .. "/FunLib/push/think")
	w.allies[1]._actions = {}
	PushThink.PushThink(w.allies[1], LANE_TOP)
	local movedToEscort = false
	for _, act in ipairs(w.allies[1]._actions) do
		if (act.kind == "move" or act.kind == "attack_move") and act.loc ~= nil and act.loc.y > 1000 then
			movedToEscort = true
		end
	end
	AssertTrue(movedToEscort,
		"Pusher within 500u of empty enemy T2 with 0 allied creeps and stalled wave at (-6000, 5000) MUST walk north to escort the wave!")
end)

Test({
	id = "R13-OUTER-STAGING-ALLOWS-WAVE-ESCORT-TIME",
	name = "R13: Outer push staging MUST NOT abort/blacklist the campaign at 26s while our lane wave is still >2200u away being escorted",
	source = "R13 / strategy/push_campaign.lua",
}, function()
	local objLoc = Vector(-6500, -870, 128)
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 56 * 60 + 30, activeBotIdx = 2,
		allies = {
			{ pid = 0, pos = 1, nw = 24000, level = 26, loc = Vector(-6000, 4800, 128) },
			{ pid = 1, pos = 2, nw = 23500, level = 26, loc = Vector(-6200, -100, 128) },
			{ pid = 2, pos = 3, nw = 13300, level = 21, loc = Vector(-6050, -50, 128) },
			{ pid = 3, pos = 4, nw = 15600, level = 21, loc = Vector(3000, 2000, 128) },
			{ pid = 4, pos = 5, nw = 11000, level = 19, loc = Vector(2000, 1500, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 19200, level = 26, loc = Vector(-6400, -3200, 128) },
			{ pid = 6, pos = 2, nw = 21000, level = 26, loc = Vector(-4600, -4000, 128) },
			{ pid = 7, pos = 3, nw = 17500, level = 25, loc = Vector(-6300, -3000, 128) },
			{ pid = 8, pos = 4, nw = 12800, level = 22, loc = Vector(-6190, -3420, 128) },
			{ pid = 9, pos = 5, nw = 11200, level = 21, loc = Vector(-5900, -3600, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
		laneFrontLoc = { [TEAM_DIRE] = { [LANE_TOP] = Vector(-6000, 5000, 128) } },
	})
	w.State.pushCampaign = { active = true, lane = LANE_TOP, targetTier = 2, outerStageSince = WORLD.time - 26.0 }
	w.Strategy.UpdateTracker()
	AssertFalse(w.Strategy.GetOuterPushStagingReady(LANE_TOP, 2, objLoc),
		"Staging must stay waiting while Pos 1 is still escorting the distant wave")
	AssertTrue(w.State.pushCampaign ~= nil and w.State.pushCampaign.active == true,
		"Outer push campaign MUST NOT be aborted/blacklisted at 26s while our wave is still 5900u away being escorted!")
end)

Test({
	id = "R13-ROSHAN-PICKUP-PHASE-BEATS-COMBAT-CHASE",
	name = "R13: Pit pickup phase right after Roshan dies MUST score >=0.98 so cores secure pit drops BEFORE chasing outside-pit scouts (0.95)",
	source = "R13 / strategy/roshan.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 52 * 60 + 50, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 21000, level = 25, loc = Vector(-2800, 2200, 128) },
			{ pid = 1, pos = 2, nw = 20500, level = 25, loc = Vector(-2750, 2250, 128) },
			{ pid = 2, pos = 3, nw = 12500, level = 20, loc = Vector(-2700, 2180, 128) },
			{ pid = 3, pos = 4, nw = 12000, level = 19, loc = Vector(-2650, 2150, 128) },
			{ pid = 4, pos = 5, nw = 9500,  level = 18, loc = Vector(-2600, 2100, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 18000, level = 24, loc = Vector(-1550, 3100, 128) },
			{ pid = 6, pos = 2, nw = 19000, level = 25, loc = Vector(-4600, -4000, 128) },
			{ pid = 7, pos = 3, nw = 15500, level = 23, loc = Vector(-4800, -3900, 128) },
			{ pid = 8, pos = 4, nw = 11500, level = 20, loc = Vector(-4900, -3800, 128) },
			{ pid = 9, pos = 5, nw = 10000, level = 19, loc = Vector(-5000, -3700, 128) },
		},
	})
	WORLD.roshanKillTime = WORLD.time - 1.5
	w.State.roshanCampaign = {
		active = true, stage = "attack", startedAt = WORLD.time - 35.0,
		attackStartedAt = WORLD.time - 20.0, reason = "rosh_lead",
		roshanLoc = Vector(-2800, 2200, 128), healFlags = {},
	}
	w.Strategy.UpdateTracker()
	local dec = w.Strategy.EvaluateRoshanDecision(w.allies[1])
	AssertTrue(dec.active == true and dec.phase == "pickup",
		"Post-kill Roshan decision must stay in active pickup phase during drop grace window")
	AssertGe(dec.desire or 0, 0.98,
		string.format("Post-kill Roshan pickup phase desire must be >=0.98 to beat 0.95 combat chase (got %.3f)", dec.desire or 0))
end)

Test({
	id = "R13-PUSH-MARCH-NOT-HIJACKED-BY-SLEEPING-JUNGLE-CAMPS",
	name = "R13: Hero marching in PUSH mode past an untouched neutral camp 650u away MUST NOT have push desire zeroed to 0.00 by IsBotFinishingDistantCamp",
	source = "R13 / strategy/organic_macro.lua & push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 47 * 60 + 40, activeBotIdx = 3,
		allies = {
			{ pid = 0, pos = 1, nw = 20000, level = 24, loc = Vector(-3000, 2000, 128), activeMode = BOT_MODE_PUSH_TOWER_TOP },
			{ pid = 1, pos = 2, nw = 19500, level = 24, loc = Vector(-2800, 1900, 128), activeMode = BOT_MODE_PUSH_TOWER_TOP },
			{ pid = 2, pos = 3, nw = 12500, level = 20, loc = Vector(1500, 2300, 128), activeMode = BOT_MODE_PUSH_TOWER_TOP },
			{ pid = 3, pos = 4, nw = 12000, level = 19, loc = Vector(1800, 2200, 128), activeMode = BOT_MODE_PUSH_TOWER_TOP },
			{ pid = 4, pos = 5, nw = 9500,  level = 18, loc = Vector(-2500, 2100, 128), activeMode = BOT_MODE_PUSH_TOWER_TOP },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 16500, level = 22, loc = Vector(-5000, -4500, 128) },
			{ pid = 6, pos = 2, nw = 17500, level = 23, loc = Vector(-4800, -4200, 128) },
			{ pid = 7, pos = 3, nw = 14000, level = 21, loc = Vector(-5200, -4400, 128) },
			{ pid = 8, pos = 4, nw = 10000, level = 19, loc = Vector(-5100, -4600, 128) },
			{ pid = 9, pos = 5, nw = 9000,  level = 18, loc = Vector(-5300, -4300, 128) },
		},
		deadTowers = { [TEAM_RADIANT] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_MID_2] = true } },
		neutralCreeps = {
			{ loc = Vector(2050, 2300, 128), hpPct = 1.00 },
		},
	})
	w.State.pushCampaign = { active = true, lane = LANE_TOP, targetTier = 2 }
	w.Strategy.UpdateTracker()
	AssertFalse(w.Strategy.IsBotFinishingDistantCamp(w.allies[3], Vector(-6500, -870, 128), 2),
		"Hero walking in PUSH mode past an untouched neutral camp 550u away must NOT trigger IsBotFinishingDistantCamp!")
	-- Also when in FARM mode passing an untouched full-HP camp 600u away (not attacking it), must transition cleanly to push!
	w.allies[3]._activeMode = BOT_MODE_FARM
	AssertFalse(w.Strategy.IsBotFinishingDistantCamp(w.allies[3], Vector(-6500, -870, 128), 2),
		"Hero in FARM mode merely walking past an untouched full-HP camp must NOT block transitioning into team push!")
end)

Test({
	id = "R13-HEALTHY-T2-NOT-FALSELY-DOOMED-BY-INFLATED-DPS",
	name = "R13: Healthy 64% HP outer T2 under 5 Lv10 siegers while ahead (+3k) with 5 nearby base/lane defenders MUST be defended instead of falsely triggering prestage_hg",
	source = "R13 / strategy/tower_defense.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_DIRE, time = 18 * 60 + 10, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 4300, level = 10, hpPct = 0.67, tpCd = 14, loc = Vector(6420, 4240, 128) },
			{ pid = 1, pos = 2, nw = 7300, level = 13, hpPct = 0.82, tpCd = 0,  loc = Vector(6415, 5560, 128) },
			{ pid = 2, pos = 3, nw = 5500, level = 11, hpPct = 0.55, tpCd = 50, loc = Vector(4600, 1900, 128) },
			{ pid = 3, pos = 4, nw = 3420, level = 10, hpPct = 1.00, tpCd = 18, loc = Vector(6218, 2290, 128) },
			{ pid = 4, pos = 5, nw = 2900, level = 10, hpPct = 0.98, tpCd = 70, loc = Vector(6404, 3600, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 5000, level = 10, loc = Vector(5900, -75, 128) },
			{ pid = 6, pos = 2, nw = 5800, level = 11, loc = Vector(5800, -100, 128) },
			{ pid = 7, pos = 3, nw = 4100, level = 9,  loc = Vector(6280, -60, 128) },
			{ pid = 8, pos = 4, nw = 2900, level = 8,  loc = Vector(5890, 80, 128) },
			{ pid = 9, pos = 5, nw = 2800, level = 8,  loc = Vector(5980, -40, 128) },
		},
		deadTowers = { [TEAM_DIRE] = { [TOWER_TOP_1] = true, [TOWER_MID_1] = true, [TOWER_BOT_1] = true } },
	})
	local botT2 = GetTower(TEAM_DIRE, TOWER_BOT_2)
	botT2._hp = math.floor(botT2._maxHp * 0.64) -- 1600 HP
	w.Strategy.UpdateTracker()
	local ev = w.Strategy.EvaluateTowerDefense(w.allies[1], LANE_BOT, botT2, 2)
	AssertTrue(ev.decision ~= "prestage_hg" and ev.decision ~= "give_up",
		string.format("64%% HP outer Bot T2 while +2.8k ahead with 5 nearby defenders MUST be defended, not conceded as doomed (got %s)", tostring(ev.decision)))
end)
