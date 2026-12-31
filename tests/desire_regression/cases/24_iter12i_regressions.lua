-- ============================================================================
-- Suite 24: Round 12I Structural Regressions (100% Neutral, Lineup-Agnostic)
-- Covers:
--   1) Buyback refuses lone 1v5 conga-line buybacks when Ancient is untouched
--      and all 4 teammates are still dead >30s without buyback, while still
--      allowing buyback when enemies assault Ancient directly or teammates hold
--   2) Push-to-Attack handoff drops push desire (<=0.55) for trailing allies
--      1350u behind a fighting frontline ally so supports immediately cast spells
--   3) Jungle-invade cooldown resets on plan END (no 0-second back-to-back 55s
--      invade loop starving cores!) and rally wait times out after 18s
--   4) Opening river rune 1st pickup failure retries after 6s instead of
--      permanently blacklisting the spot until 1:56
-- ============================================================================

Test({
	id = "R12I-NO-1V5-SOLO-BUYBACK-CONGA",
	name = "R12I Forensics: Dead hero refuses 1v5 solo buyback when 5 enemies hit T3 and 4 teammates stay dead 40s, but buys back under direct Ancient assault",
	source = "R12I / chat_buyback_glyph.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 32 * 60, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10500, level = 16, alive = false, respawnTime = 58, hasBuyback = true,  loc = Vector(-6600, -6100, 256) },
			{ pid = 1, pos = 2, nw = 11000, level = 16, alive = false, respawnTime = 45, hasBuyback = false, loc = Vector(-6600, -6100, 256) },
			{ pid = 2, pos = 3, nw = 9500,  level = 14, alive = false, respawnTime = 42, hasBuyback = false, loc = Vector(-6600, -6100, 256) },
			{ pid = 3, pos = 4, nw = 7400,  level = 16, alive = false, respawnTime = 46, hasBuyback = false, loc = Vector(-6600, -6100, 256) },
			{ pid = 4, pos = 5, nw = 6000,  level = 13, alive = false, respawnTime = 38, hasBuyback = false, loc = Vector(-6600, -6100, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 10000, level = 15, loc = Vector(-4200, -3900, 256) },
			{ pid = 6, pos = 2, nw = 15000, level = 20, loc = Vector(-4100, -3850, 256) },
			{ pid = 7, pos = 3, nw = 10500, level = 16, loc = Vector(-4300, -4000, 256) },
			{ pid = 8, pos = 4, nw = 9200,  level = 17, loc = Vector(-4150, -3920, 256) },
			{ pid = 9, pos = 5, nw = 6500,  level = 15, loc = Vector(-4050, -3800, 256) },
		},
	})
	for i = 1, 5 do
		local u = w.allies[i]
		local rt = ({ 58, 45, 42, 46, 38 })[i]
		local bb = (i == 1)
		u.GetRespawnTime = function() return rt end
		u.HasBuyback = function() return bb end
	end
	local boughtBack = 0
	w.allies[1].ActionImmediate_Buyback = function() boughtBack = boughtBack + 1 end
	w.J.Role['lastbbtime'] = -999
	local ChatBB = require(GetScriptDirectory() .. '/FunLib/' .. 'item' .. '_usage/chat_buyback_glyph')
	local X, st = {}, {
		bot = w.allies[1], team = TEAM_RADIANT, fDeathTime = 32 * 60 - 2,
		nLastKillCount = 0, nLastDeathCount = 0, nLastGold = 2000,
		nContinueKillCount = 0, nDeathReplyTime = -999, nTalkDelay = 4, nJiDiCount = 99,
		nReplyHumanCount = 0, nMaxReplyCount = 3, bInstallChatCallbackDone = true,
	}
	w.allies[1].GetRespawnTime = function() return 62 end
	local api = ChatBB.Register(X, st)
	api.BuybackUsageComplement()
	AssertEq(boughtBack, 0,
		"Dead hero must NOT solo-buyback 1v5 while enemies are only at T3 (~2300u from Ancient) and all 4 allies stay dead >35s")

	-- Direct Ancient assault (<=1850u) MUST still trigger emergency buyback
	w.enemies[1]._loc = Vector(-5100, -4900, 256)
	api.BuybackUsageComplement()
	AssertEq(boughtBack, 1,
		"Dead hero MUST buy back when enemies directly assault Ancient (<=1850u)")
end)

Test({
	id = "R12I-PUSH-TRAILING-SUPPORT-COMBAT-HANDOFF",
	name = "R12I Forensics: Trailing support 1350u behind fighting frontline ally drops push desire <=0.55 to cast combat spells",
	source = "R12I / push/desire.ts",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 29 * 60 + 30, activeBotIdx = 4,
		deadTowers = { [TEAM_DIRE] = { [TOWER_MID_1] = true } },
		allies = {
			{ pid = 0, pos = 1, nw = 10500, level = 16, hpPct = 0.72, recentHeroDmg = 0.5, activeMode = BOT_MODE_ATTACK, loc = Vector(2780, 2500, 128) },
			{ pid = 1, pos = 2, nw = 11200, level = 16, hpPct = 1.00, loc = Vector(1850, 1650, 128) },
			{ pid = 2, pos = 3, nw = 9600,  level = 14, hpPct = 0.90, activeMode = BOT_MODE_ATTACK, loc = Vector(2900, 2400, 128) },
			{ pid = 3, pos = 4, nw = 7400,  level = 16, hpPct = 1.00, activeMode = BOT_MODE_PUSH_TOWER_MID, activeModeDesire = 0.88, loc = Vector(2010, 1830, 128) },
			{ pid = 4, pos = 5, nw = 5800,  level = 12, hpPct = 0.90, activeMode = BOT_MODE_ATTACK, loc = Vector(2630, 2080, 128) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 7000,  level = 11, alive = false, loc = Vector(5400, 4900, 256) },
			{ pid = 6, pos = 2, nw = 11500, level = 17, alive = false, loc = Vector(5400, 4900, 256) },
			{ pid = 7, pos = 3, nw = 8300,  level = 13, loc = Vector(3050, 2500, 128) },
			{ pid = 8, pos = 4, nw = 7100,  level = 13, loc = Vector(2980, 2450, 128) },
			{ pid = 9, pos = 5, nw = 4600,  level = 11, loc = Vector(2920, 2380, 128) },
		},
		laneFrontLoc = {
			[TEAM_RADIANT] = { [LANE_MID] = Vector(2600, 2300, 128) },
			[TEAM_DIRE]    = { [LANE_MID] = Vector(2650, 2350, 128) },
		},
	})
	w.Strategy.EvaluatePushCampaign(w.allies[4], LANE_MID)
	local PushDesire = require(GetScriptDirectory() .. '/FunLib/push/desire')
	local dPush = PushDesire.GetPushDesire(w.allies[4], LANE_MID)
	AssertLe(dPush, 0.56,
		string.format("Trailing support 1250-1350u from contesting enemies while frontline ally fights must drop push desire <=0.56 (got %.2f)", dPush))
end)

Test({
	id = "R12I-INVADE-END-COOLDOWN-AND-RALLY-TIMEOUT",
	name = "R12I Forensics: Expiring 55s jungle invade resets cooldown at END time (no 0s chain-loop) and rally wait times out after 18s",
	source = "R12I / gank_squad.lua",
}, function()
	local w = BuildWorld({
		myTeam = TEAM_RADIANT, time = 36 * 60, activeBotIdx = 1,
		allies = {
			{ pid = 0, pos = 1, nw = 10500, level = 16, hpPct = 1.0, loc = Vector(-3200, -1800, 128) },
			{ pid = 1, pos = 2, nw = 11500, level = 18, hpPct = 1.0, loc = Vector(-3100, -1700, 128) },
			{ pid = 2, pos = 3, nw = 9000,  level = 15, hpPct = 1.0, loc = Vector(-3000, -1600, 128) },
			{ pid = 3, pos = 4, nw = 6800,  level = 15, hpPct = 1.0, loc = Vector(-2950, -1650, 128) },
			{ pid = 4, pos = 5, nw = 5500,  level = 13, hpPct = 1.0, loc = Vector(-6200, -6100, 256) },
		},
		enemies = {
			{ pid = 5, pos = 1, nw = 14000, level = 18, lastSeenAgo = 20, loc = Vector(4200, 3800, 128) },
			{ pid = 6, pos = 2, nw = 18000, level = 22, lastSeenAgo = 20, loc = Vector(4000, 3600, 128) },
			{ pid = 7, pos = 3, nw = 13000, level = 18, lastSeenAgo = 20, loc = Vector(3900, 3500, 128) },
			{ pid = 8, pos = 4, nw = 10500, level = 18, lastSeenAgo = 20, loc = Vector(4100, 3700, 128) },
			{ pid = 9, pos = 5, nw = 8500,  level = 17, lastSeenAgo = 20, loc = Vector(4300, 3900, 128) },
		},
	})
	w.Strategy.UpdateTracker()
	-- 1) Active invade created 20s ago must time out rally wait (>18s) even while 5th ally is in Fountain
	w.State.gankPlan = {
		kind = "invade_jungle", targetLoc = Vector(3392, -1408, 256),
		squad = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true },
		squadList = { 4, 3, 2, 1, 0 }, squadPower = 40000,
		createdAt = WORLD.time - 20.0, expiresAt = WORLD.time + 35.0,
	}
	local ord = w.Strategy.GetBotGankOrder(w.allies[1])
	AssertTrue(ord.active == true and ord.shouldWaitForSquad == false,
		"Invade rally wait must time out after 18s instead of stalling 4 heroes forever for 1 ally in Fountain")

	-- 2) Once the 55s invade expires, lastJungleInvadeAt resets to now so it does NOT immediately relaunch at 0s!
	WORLD.time = WORLD.time + 2.0
	w.State.lastJungleInvadeAt = WORLD.time - 56.0
	w.State.lastInvadeHadCarry = true
	w.State.gankPlan.expiresAt = WORLD.time - 0.5
	w.Strategy.GetBotGankOrder(w.allies[1])
	AssertTrue(w.State.gankPlan == nil or w.State.gankPlan.kind ~= "invade_jungle",
		"Expiring 55s jungle invade must enforce its post-end cooldown instead of immediately relaunching back-to-back")
end)

Test({
	id = "R12I-OPENING-RIVER-RUNE-SHORT-RETRY",
	name = "R12I Forensics: Opening river rune 1st pickup failure retries after 6s instead of locking out until 1:56",
	source = "R12I / rune_rules.lua",
}, function()
	local w = BuildWorld({ myTeam = TEAM_RADIANT, time = 3.0, activeBotIdx = 3 })
	local RuneRules = require(GetScriptDirectory() .. '/FunLib/rune/rune_rules')
	RuneRules.MarkRuneUnpickable(RUNE_POWERUP_1)
	AssertTrue(RuneRules.IsRuneBlacklisted(RUNE_POWERUP_1), "Immediately after 1st failure, rune is briefly blacklisted")

	WORLD.time = 10.0
	AssertFalse(RuneRules.IsRuneBlacklisted(RUNE_POWERUP_1),
		"After 6s retry window (t=10s), opening river rune must unlock so team can still grab it")

	RuneRules.MarkRuneUnpickable(RUNE_POWERUP_1)
	WORLD.time = 40.0
	AssertTrue(RuneRules.IsRuneBlacklisted(RUNE_POWERUP_1),
		"After a 2nd opening failure, rune safely locks until 1:56 to prevent stalling")
end)
