-- ============================================================================
-- aba_stack_pull.lua
-- Patch 7.42 Universal Jungle Stacking (ALL roles Pos 1-5: passing-by stacks,
-- stacking near allied cores, AND self-stacking the very camp currently being
-- farmed when :51-:55 arrives!) + Safelane Support Small-Camp Pulling.
--
-- Ground-truth 7.42 data mined directly from Dota 2 client VPKs:
--   * Timing & arrow directions: pak01_dir.vpk -> scripts/creep_pull_timings.txt
--   * Exact 28 camp coordinates: maps/dota.vpk -> default_ents.vents_c
--   * Arrow angle convention verified via particles/ui/camp_strack/camp_stack.vpcf_c
--     + particles/models/ui/camp_stack/camp_stack_arrow.vmdl_c (mesh tip at -Y,
--     positive yaw CCW around +Z):
--       dx = sin(rad(deg)), dy = -cos(rad(deg))
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')

local SP = {}

-- Complete Patch 7.42 28-camp table (official Dota Plus stack/pull timings & vectors)
-- ctype: 0=small, 1=medium, 2=large, 3=ancient
local CAMPS_742 = {
	-- Dire camps (14)
	{ name="neutralcamp_evil_1",  team=TEAM_DIRE,    ctype=2, loc=Vector(-4823.9,  3914.8, 179.7), stackStart=54, stackEnd=56, stackDeg=40,  sdx= 0.6428, sdy=-0.7660, radiant_pull={p1=17, p1e=22, p2=47, p2e=52, deg=275, dx=-0.9962, dy=-0.0872}, dire_pull={p1=27, p1e=29, p2=57, p2e=59, deg=220, dx=-0.6428, dy= 0.7660} },
	{ name="neutralcamp_evil_2",  team=TEAM_DIRE,    ctype=0, loc=Vector(-3910.8,  4829.3, 128.0), stackStart=55, stackEnd=57, stackDeg=225, sdx=-0.7071, sdy= 0.7071, dire_pull={p1=21, p1e=23, p2=51, p2e=53, deg=225, dx=-0.7071, dy= 0.7071} },
	{ name="neutralcamp_evil_4",  team=TEAM_DIRE,    ctype=1, loc=Vector( 1224.0,  4176.0, 264.0), stackStart=55, stackEnd=56, stackDeg=20,  sdx= 0.3420, sdy=-0.9397 },
	{ name="neutralcamp_evil_5",  team=TEAM_DIRE,    ctype=2, loc=Vector( 1064.0,  2580.0, 264.0), stackStart=55, stackEnd=56, stackDeg=160, sdx= 0.3420, sdy= 0.9397 },
	{ name="neutralcamp_evil_6",  team=TEAM_DIRE,    ctype=1, loc=Vector( -852.0,  4940.0, 265.3), stackStart=54, stackEnd=55, stackDeg=5,   sdx= 0.0872, sdy=-0.9962 },
	{ name="neutralcamp_evil_7",  team=TEAM_DIRE,    ctype=2, loc=Vector( 7928.0,  -120.0, 256.0), stackStart=55, stackEnd=56, stackDeg=40,  sdx= 0.6428, sdy=-0.7660 },
	{ name="neutralcamp_evil_8",  team=TEAM_DIRE,    ctype=3, loc=Vector( 4352.0,    48.0, 313.0), stackStart=53, stackEnd=55, stackDeg=270, sdx=-1.0000, sdy= 0.0000 },
	{ name="neutralcamp_evil_9",  team=TEAM_DIRE,    ctype=1, loc=Vector( 3392.0, -1408.0, 264.0), stackStart=53, stackEnd=55, stackDeg=180, sdx= 0.0000, sdy= 1.0000 },
	{ name="neutralcamp_evil_11", team=TEAM_DIRE,    ctype=0, loc=Vector(-4228.1,  8140.0,  60.4), stackStart=54, stackEnd=56, stackDeg=230, sdx=-0.7660, sdy= 0.6428 },
	{ name="neutralcamp_evil_12", team=TEAM_DIRE,    ctype=1, loc=Vector( 2016.0,  7896.0, 256.0), stackStart=55, stackEnd=57, stackDeg=265, sdx=-0.9962, sdy= 0.0872 },
	{ name="neutralcamp_evil_13", team=TEAM_DIRE,    ctype=0, loc=Vector( 8429.7,  1262.8, 384.0), stackStart=55, stackEnd=56, stackDeg=275, sdx=-0.9962, sdy=-0.0872 },
	{ name="neutralcamp_evil_14", team=TEAM_DIRE,    ctype=1, loc=Vector(  336.0,  7696.0, 251.0), stackStart=55, stackEnd=56, stackDeg=345, sdx=-0.2588, sdy=-0.9659 },
	{ name="neutralcamp_evil_15", team=TEAM_DIRE,    ctype=1, loc=Vector(-2595.5,  3850.1, 310.7), stackStart=55, stackEnd=56, stackDeg=175, sdx= 0.0872, sdy= 0.9962 },
	{ name="neutralcamp_evil_20", team=TEAM_DIRE,    ctype=1, loc=Vector(-6408.0,  7816.0, 256.0), stackStart=55, stackEnd=56, stackDeg=355, sdx=-0.0872, sdy=-0.9962 },

	-- Radiant camps (14)
	{ name="neutralcamp_good_1",  team=TEAM_RADIANT, ctype=0, loc=Vector( 3978.5, -5026.5, 136.0), stackStart=55, stackEnd=57, stackDeg=145, sdx= 0.5736, sdy= 0.8192, radiant_pull={p1=19, p1e=21, p2=49, p2e=51, deg=42, dx= 0.6691, dy=-0.7431} },
	{ name="neutralcamp_good_2",  team=TEAM_RADIANT, ctype=2, loc=Vector( 4649.3, -3698.8, 136.0), stackStart=52, stackEnd=54, stackDeg=320, sdx=-0.6428, sdy=-0.7660, radiant_pull={p1=27, p1e=29, p2=57, p2e=59, deg=65, dx= 0.9063, dy=-0.4226}, dire_pull={p1=17, p1e=22, p2=47, p2e=52, deg=90, dx= 1.0000, dy= 0.0000} },
	{ name="neutralcamp_good_4",  team=TEAM_RADIANT, ctype=1, loc=Vector(  186.0, -5197.2, 264.0), stackStart=54, stackEnd=55, stackDeg=170, sdx= 0.1736, sdy= 0.9848 },
	{ name="neutralcamp_good_5",  team=TEAM_RADIANT, ctype=2, loc=Vector(-1453.7, -3356.2, 221.1), stackStart=55, stackEnd=56, stackDeg=350, sdx=-0.1736, sdy=-0.9848 },
	{ name="neutralcamp_good_7",  team=TEAM_RADIANT, ctype=1, loc=Vector(-4012.7,   991.7, 279.0), stackStart=53, stackEnd=55, stackDeg=350, sdx=-0.1736, sdy=-0.9848 },
	{ name="neutralcamp_good_8",  team=TEAM_RADIANT, ctype=3, loc=Vector(-5024.0,   -96.0, 256.0), stackStart=52, stackEnd=54, stackDeg=120, sdx= 0.8660, sdy= 0.5000 },
	{ name="neutralcamp_good_9",  team=TEAM_RADIANT, ctype=1, loc=Vector(-1983.0, -4815.0, 264.0), stackStart=56, stackEnd=57, stackDeg=100, sdx= 0.9848, sdy= 0.1736 },
	{ name="neutralcamp_good_11", team=TEAM_RADIANT, ctype=1, loc=Vector( -720.0, -7696.0, 152.0), stackStart=55, stackEnd=57, stackDeg=30,  sdx= 0.5000, sdy=-0.8660 },
	{ name="neutralcamp_good_12", team=TEAM_RADIANT, ctype=1, loc=Vector(-2415.0, -8402.0, 150.0), stackStart=53, stackEnd=55, stackDeg=185, sdx=-0.0872, sdy= 0.9962 },
	{ name="neutralcamp_good_13", team=TEAM_RADIANT, ctype=2, loc=Vector(-8313.3,  -552.9, 320.0), stackStart=55, stackEnd=56, stackDeg=115, sdx= 0.9063, sdy= 0.4226 },
	{ name="neutralcamp_good_14", team=TEAM_RADIANT, ctype=0, loc=Vector( 4520.0, -8336.0,  24.0), stackStart=55, stackEnd=57, stackDeg=100, sdx= 0.9848, sdy= 0.1736 },
	{ name="neutralcamp_good_15", team=TEAM_RADIANT, ctype=1, loc=Vector( 1921.6, -3974.8, 384.0), stackStart=56, stackEnd=57, stackDeg=345, sdx=-0.2588, sdy=-0.9659 },
	{ name="neutralcamp_good_16", team=TEAM_RADIANT, ctype=0, loc=Vector(-8023.0, -1838.0, 264.0), stackStart=55, stackEnd=56, stackDeg=160, sdx= 0.3420, sdy= 0.9397 },
	{ name="neutralcamp_good_20", team=TEAM_RADIANT, ctype=1, loc=Vector( 6712.0, -7632.0, 280.0), stackStart=55, stackEnd=56, stackDeg=200, sdx=-0.3420, sdy= 0.9397 },
}

-- Official 7.42 side-lane pull role mapping:
--   * Safelane (Pos 5): Small Camp pull (Radiant Bot = good_1, Dire Top = evil_2)
--     -> Stack Small Camp to 2 waves when possible so 1 pull denies the entire wave!
--   * Offlane (Pos 4): Side Large Camp horizontal pull (Radiant Top = evil_1 West/Left,
--     Dire Bot = good_2 East/Right) -> 1 fresh Large Camp already wipes a full lane wave!
--   * NEVER stack Side Large Camps (good_2 / evil_1) during laning phase (hands enemy a free stack).
local LANE_PULL_CAMPS = {
	[TEAM_RADIANT] = {
		[LANE_BOT] = { "neutralcamp_good_1" }, -- Safelane Small Camp
		[LANE_TOP] = { "neutralcamp_evil_1" }, -- Offlane Side Large Camp (pull Left/West)
	},
	[TEAM_DIRE] = {
		[LANE_TOP] = { "neutralcamp_evil_2" }, -- Safelane Small Camp
		[LANE_BOT] = { "neutralcamp_good_2" }, -- Offlane Side Large Camp (pull Right/East)
	},
}

local SAFELANE_SMALL_CAMP_NAME = {
	[TEAM_RADIANT] = "neutralcamp_good_1",
	[TEAM_DIRE]    = "neutralcamp_evil_2",
}

local NO_LANING_STACK_CAMPS = {
	["neutralcamp_good_2"] = true,
	["neutralcamp_evil_1"] = true,
}

local CAMP_BY_NAME = {}
for i = 1, #CAMPS_742 do
	CAMP_BY_NAME[CAMPS_742[i].name] = CAMPS_742[i]
end

-- Per-bot state keyed by PlayerID (safe across shared VM)
local BotStates = {}
-- Track camps observed empty in a given minute so we don't wait at an empty camp
local SharedCampEmptyMin = {}
-- De-duplicate stackers so two teammates never collide stacking the exact same camp
local SharedCampStackClaim = {}

local function GetBotState(bot)
	local pid = bot:GetPlayerID()
	local bs = BotStates[pid]
	if bs == nil then
		bs = {
			pid = pid,
			task = nil,          -- "stack" | "pull" | nil
			phase = "idle",      -- "idle" | "approach" | "aggro" | "pull_out"
			camp = nil,
			targetMinute = -1,   -- for stacking: minute boundary to cross (e.g. 5 -> wait until 5:01.3)
			pullStartSec = 0,    -- for pulling: target window start second (:19/:49 or :21/:51)
			pullEndSec = 0,
			pullDx = 0,
			pullDy = 0,
			aggroIssuedAt = -100,
			pullOutAt = -100,
			lastStackMin = -1,
			lastPullDoneAt = -100,
			lastEvalTime = -100,
			lastDesire = 0,
			lastReason = nil,
		}
		BotStates[pid] = bs
	end
	return bs
end

local function ReleaseStackClaim(bs)
	if bs ~= nil and bs.camp ~= nil then
		local claim = SharedCampStackClaim[bs.camp.name]
		if claim ~= nil and claim.pid == bs.pid then
			SharedCampStackClaim[bs.camp.name] = nil
		end
	end
end

local function IsCampClaimedByOther(campName, pid, targetMin, now)
	local claim = SharedCampStackClaim[campName]
	if claim == nil then return false end
	if claim.pid == pid then return false end
	if claim.targetMin ~= targetMin or (now - claim.ts) > 16.0 then
		SharedCampStackClaim[campName] = nil
		return false
	end
	return true
end

local function ClaimCampForStack(campName, pid, targetMin, now)
	SharedCampStackClaim[campName] = { pid = pid, targetMin = targetMin, ts = now }
end

local function ResetState(bs)
	ReleaseStackClaim(bs)
	bs.task = nil
	bs.phase = "idle"
	bs.camp = nil
	bs.targetMinute = -1
	bs.aggroIssuedAt = -100
	bs.pullOutAt = -100
end

local function GetCampNeutrals(bot, campLoc, radius)
	local r = radius or 750
	local list = bot:GetNearbyNeutralCreeps(1600) or {}
	local out = {}
	for _, c in pairs(list) do
		if J.IsValid(c) and c:IsAlive() and J.CanBeAttacked(c)
		and c:GetTeam() == TEAM_NEUTRAL
		and not J.IsRoshan(c) and not J.IsTormentor(c)
		and GetUnitToLocationDistance(c, campLoc) <= r then
			out[#out + 1] = c
		end
	end
	return out
end

local function PickPassableRayPoint(origin, dx, dy, maxDist, minDist, extraAngles)
	local step = 90
	local angles = extraAngles or { 0.31, -0.31, 0.62, -0.62 }
	local d = maxDist
	while d >= minDist do
		local pt = Vector(origin.x + dx * d, origin.y + dy * d, origin.z)
		if IsLocationPassable(pt) then
			return pt
		end
		for i = 1, #angles do
			local ang = angles[i]
			local c, s = math.cos(ang), math.sin(ang)
			local rx = dx * c - dy * s
			local ry = dx * s + dy * c
			local alt = Vector(origin.x + rx * d, origin.y + ry * d, origin.z)
			if IsLocationPassable(alt) then
				return alt
			end
		end
		d = d - step
	end
	return Vector(origin.x + dx * minDist, origin.y + dy * minDist, origin.z)
end

local function PickStagingPoint(bot, camp, dx, dy)
	local atkRange = bot:GetAttackRange() or 150
	-- Stage OUTSIDE neutral daytime aggro range (~380-400u) so supports NEVER stand inside the
	-- camp taking free neutral hits while waiting for the exact pull/stack second!
	local desired = Clamp(atkRange - 30, 480, 560)
	return PickPassableRayPoint(camp.loc, dx, dy, desired, 430, { 0.31, -0.31, 0.62, -0.62, 0.95, -0.95, 1.25, -1.25 })
end

local function IsBaseSafeAndFree(bot)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion() or bot:IsInvulnerable() then
		return false
	end
	if J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		return false
	end
	local nearEnSafe = #J.GetEnemiesNearLoc(bot:GetLocation(), 900)
	local bsCur = BotStates[bot:GetPlayerID()]
	local inActivePullOut = (bsCur ~= nil and bsCur.phase == "pull_out")
	local hasSpSustain = (bot:GetHealthRegen() >= 12) or J.HasItem(bot, 'item_lifesteal') or J.HasItem(bot, 'item_mask_of_madness') or J.HasItem(bot, 'item_satanic') or J.HasItem(bot, 'item_tranquil_boots')
	local posSp = J.GetPosition(bot) or 5
	local minHp = (nearEnSafe == 0) and (inActivePullOut and 0.28 or ((posSp <= 2 and not hasSpSustain) and 0.42 or 0.34)) or 0.45
	if J.GetHP(bot) < minHp then
		return false
	end
	if bot:WasRecentlyDamagedByTower(2.0)
	or (bot:WasRecentlyDamagedByAnyHero(2.5) and (nearEnSafe > 0 or J.GetHP(bot) < 0.42)) then
		return false
	end

	-- Yield to all higher-priority macro & combat commitments
	if Strategy.GetTormentorLockLevel() ~= "none"
	or Strategy.IsRoshanCommitted()
	or Strategy.ShouldJoinPushCampaign(bot)
	or Strategy.IsAssignedDefender(bot)
	or Strategy.IsInGankSquad(bot) then
		return false
	end

	local mode = bot:GetActiveMode()
	local modeDesire = bot:GetActiveModeDesire()
	-- NOTE: Never check J.IsGoingOnSomeone(bot) here because it returns true for BOT_MODE_ROAM,
	-- which is the exact mode aba_stack_pull executes inside (would self-cancel on tick 2!).
	if (J.IsRetreating(bot) and modeDesire > 0.65)
	or (J.IsDefending(bot) and modeDesire >= 0.72)
	or J.IsDoingRoshan(bot)
	or J.IsDoingTormentor(bot)
	or mode == BOT_MODE_ATTACK
	or mode == BOT_MODE_GANK
	or mode == BOT_MODE_TEAM_ROAM
	or mode == BOT_MODE_DEFEND_ALLY then
		return false
	end

	local team = GetTeam()
	local anc = GetAncient(team)
	if J.Utils.CountEnemyHeroesOnHighGround(team) >= 1
	or (anc ~= nil and J.Utils.CountEnemyHeroesNear(anc:GetLocation(), 2800) >= 1) then
		return false
	end

	return true
end

local function IsAnyAllyActivelyFarmingCamp(bot, campLoc)
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion() then
			if GetUnitToLocationDistance(m, campLoc) <= 680 then
				if not m:IsBot() or J.IsCore(m) or J.IsFarming(m) then
					return true
				end
			end
		end
	end
	return false
end

-- ============================================================================
-- Upgrade 4: Sidelane Support Small & Large Camp Pulls (Top & Bot, Pos 4 & Pos 5)
-- Uses official 7.42 Dota Plus pull timings & vectors for both Small and Side Large camps!
-- ============================================================================
local function WrapMod60(delta)
	return ((delta % 60) + 60) % 60
end

local function IsPullWindowMissed(sec, pullEndSec)
	local afterEnd = WrapMod60(sec - pullEndSec)
	return afterEnd > 4.0 and afterEnd < 20.0
end

local function GetNextPullWindow(pullInfo, sec)
	-- Pick the upcoming (or currently active) half-minute window among [p1..p1e] and [p2..p2e],
	-- handling :57..:59 -> :00 minute wrap-around cleanly!
	local windows = {
		{ s = pullInfo.p1, e = pullInfo.p1e },
		{ s = pullInfo.p2, e = pullInfo.p2e },
	}
	local bestW = windows[1]
	local bestWait = 999
	for i = 1, 2 do
		local w = windows[i]
		local span = WrapMod60(w.e - w.s) + 3.8
		if WrapMod60(sec - (w.s - 0.8)) <= span then
			return w, 0
		end
		local wait = WrapMod60(w.s - sec)
		if wait < bestWait then
			bestWait = wait
			bestW = w
		end
	end
	return bestW, bestWait
end

local function EvaluateLanePull(bot, bs)
	if J.GetPosition(bot) < 4 then
		return 0
	end
	local now = DotaTime()
	local maxPullTime = J.IsModeTurbo() and (7.5 * 60) or (10.0 * 60)
	if now < 70 or now > maxPullTime or not J.IsInLaningPhase() then
		return 0
	end

	local team = GetTeam()
	local lane = bot:GetAssignedLane()
	local teamLanes = LANE_PULL_CAMPS[team]
	local campNames = teamLanes and teamLanes[lane] or nil
	if campNames == nil then
		return 0
	end

	local curMin = math.floor(now / 60)
	local sec = now % 60

	-- Continue active pull_out until creeps meet lane or timeout
	if bs.task == "pull" and bs.phase == "pull_out" then
		if now - bs.pullOutAt > 8.5 then
			bs.lastPullDoneAt = now
			ResetState(bs)
			return 0
		end
		local nearEn = J.GetEnemiesNearLoc(bot:GetLocation(), 950)
		local nearAl = J.GetAlliesNearLoc(bot:GetLocation(), 950)
		if #nearEn >= 2 or (bs.camp ~= nil and bs.camp.ctype == 2 and #nearEn >= 1 and #nearAl <= #nearEn) then
			ResetState(bs)
			return 0
		end
		return 0.85
	end

	-- If already in approach/aggro and we missed this pull window (wrap-safe!), abort cleanly
	if bs.task == "pull" and bs.phase ~= "pull_out" and IsPullWindowMissed(sec, bs.pullEndSec) then
		ResetState(bs)
		return 0
	end

	-- Cooldown between pull attempts (24s lets support contest back-to-back pushed waves!)
	if now - bs.lastPullDoneAt < 24.0 then
		return 0
	end
	local pullMinHp = (#J.GetEnemiesNearLoc(bot:GetLocation(), 950) == 0) and 0.36 or 0.50
	if J.GetHP(bot) < pullMinHp then
		return 0
	end

	-- Never abandon lane completely if our lane partner is dead/away (stay & catch lane CS instead!)
	if Strategy.IsOnlyAllyHoldingLane(bot, lane) then
		return 0
	end

	-- Trigger lane pull whenever true equilibrium (max of our front and mirrored enemy front, so a wave
	-- crashing & dying under enemy T1 at :15/:45 never falsely resets wavePushed to our base wave!)
	-- has pushed past safe equilibrium toward enemy T1!
	local isSafelane = (team == TEAM_RADIANT and lane == LANE_BOT) or (team == TEAM_DIRE and lane == LANE_TOP)
	local frontAmt = GetLaneFrontAmount(team, lane, false) or 0.5
	local enFrontLoc = GetLaneFrontLocation(GetOpposingTeam(), lane, 0)
	local enFrontInfo = (enFrontLoc ~= nil) and GetAmountAlongLane(lane, enFrontLoc) or nil
	local eqAmt = (enFrontInfo ~= nil and type(enFrontInfo.amount) == "number") and math.max(frontAmt, enFrontInfo.amount) or frontAmt
	local wavePushed = Strategy.IsLanePushedToEnemyTower(lane, 2800)
		or (isSafelane and eqAmt >= 0.40)
		or ((not isSafelane) and eqAmt >= 0.42)
	if not wavePushed then
		return 0
	end

	-- Do not abandon a critically low-HP (<48%) lane core actively under direct attack right on top of them!
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion()
		and J.GetPosition(m) <= 3 and m:GetAssignedLane() == lane
		and GetUnitToUnitDistance(bot, m) <= 2200 then
			local enOnCore = #J.GetEnemiesNearLoc(m:GetLocation(), 750)
			if J.GetHP(m) < 0.48 and enOnCore >= 1 then
				return 0
			end
		end
	end

	local ms = math.max(270, bot:GetCurrentMovementSpeed() or 300)
	local bestCamp, bestPullInfo, bestWin = nil, nil, nil
	local bestScore = 999

	for i = 1, #campNames do
		local camp = CAMP_BY_NAME[campNames[i]]
		local pullInfo = camp and ((team == TEAM_RADIANT) and camp.radiant_pull or camp.dire_pull) or nil
		if camp ~= nil and pullInfo ~= nil and SharedCampEmptyMin[camp.name] ~= curMin then
			local distToCamp = GetUnitToLocationDistance(bot, camp.loc)
			local maxDist = (camp.ctype == 0) and 2800 or 2600
			if distToCamp <= maxDist then
				local isSideLarge = (camp.ctype == 2)
				local scanRad = isSideLarge and 820 or 760
				local enemiesCamp = J.GetEnemiesNearLoc(camp.loc, scanRad)
				local alliesCamp = J.GetAlliesNearLoc(camp.loc, 1050)
				local campSafe = (not isSideLarge or J.GetHP(bot) >= (#enemiesCamp == 0 and 0.42 or 0.62))
					and (#enemiesCamp == 0 or (isSideLarge and #alliesCamp > #enemiesCamp) or ((not isSideLarge) and #alliesCamp >= #enemiesCamp))
					and not IsAnyAllyActivelyFarmingCamp(bot, camp.loc)
				if campSafe and distToCamp <= 900 and IsLocationVisible(camp.loc) then
					if #GetCampNeutrals(bot, camp.loc, 700) == 0 then
						SharedCampEmptyMin[camp.name] = curMin
						campSafe = false
					end
				end

				if campSafe then
					local win, waitSec = GetNextPullWindow(pullInfo, sec)
					local travelSec = math.max(0, distToCamp - 250) / ms
					local reachable = false
					if waitSec == 0 then
						local remSec = WrapMod60((win.e + 3.5) - sec)
						reachable = (remSec <= 9.0 and travelSec <= remSec)
					else
						local leadBudget = math.min(17.5, travelSec + 6.5)
						reachable = (waitSec <= leadBudget)
					end
					if reachable then
						-- Slightly prefer Small camp on safelane when both Small & Large are ready,
						-- while seamlessly using Large camp whenever Small is empty/blocked or Large window is sooner!
						local score = waitSec + ((camp.ctype == 0) and -2.0 or 0.0) + (distToCamp * 0.0005)
						if bs.task == "pull" and bs.camp == camp then
							score = score - 3.5 -- stick to committed pull camp without flapping
						end
						if score < bestScore then
							bestScore = score
							bestCamp = camp
							bestPullInfo = pullInfo
							bestWin = win
						end
					end
				end
			end
		end
	end

	if bestCamp == nil then
		return 0
	end

	if bs.task ~= "pull" or bs.camp ~= bestCamp then
		bs.task = "pull"
		bs.phase = "approach"
		bs.camp = bestCamp
		bs.pullStartSec = bestWin.s
		bs.pullEndSec = bestWin.e
		bs.pullDx = bestPullInfo.dx
		bs.pullDy = bestPullInfo.dy
		bs.aggroIssuedAt = -100
		bs.pullOutAt = -100
	else
		bs.pullStartSec = bestWin.s
		bs.pullEndSec = bestWin.e
		bs.pullDx = bestPullInfo.dx
		bs.pullDy = bestPullInfo.dy
	end

	return (bs.phase == "aggro") and 0.85 or 0.80
end

-- ============================================================================
-- Universal Jungle Stacking (ALL roles Pos 1-5):
--   * Supports (Pos 4/5): passing-by allied camps at :46+ (even when allied cores are nearby!)
--   * Cores (Pos 1/2/3): passing nearby camps at :49.5+ (zero long idle waits)
--   * Active-Camp Self-Stack (Pos 1-5, including the VERY camp currently being farmed,
--     even enemy-side Control-Zone camps when safe!): keeps hitting until exact stack second
--     (stackStart - leadTime), then pulls out across :00 and resumes clearing the double stack!
-- ============================================================================
local function ShouldSkipCampForStacking(bot, camp, dist, sec, curMin)
	if dist <= 950 and IsLocationVisible(camp.loc) then
		local neutrals = GetCampNeutrals(bot, camp.loc, 750)
		if #neutrals == 0 then
			SharedCampEmptyMin[camp.name] = curMin
			return true, neutrals
		end
		-- If the camp is literally 1-2 hits from dying before stackStart, let it die cleanly so
		-- a fresh camp spawns at :00 rather than dragging a 150-HP creep away!
		local totalHP = 0
		for _, nc in ipairs(neutrals) do
			totalHP = totalHP + (nc:GetHealth() or 0)
		end
		if totalHP <= 260 and sec < camp.stackStart then
			return true, neutrals
		end
		return false, neutrals
	end
	return false, nil
end

local function EvaluateJungleStack(bot, bs)
	local now = DotaTime()
	if now < 60 then return 0 end

	local curMin = math.floor(now / 60)
	local sec = now % 60
	local team = GetTeam()
	local myPos = J.GetPosition(bot)
	local bCore = (myPos <= 3)
	local pid = bot:GetPlayerID()
	local isDownHeroes = Strategy.IsTeamDownHeroes and Strategy.IsTeamDownHeroes() or false
	local isLosingMid = (myPos == 2) and J.IsInLaningPhase() and now >= (J.IsModeTurbo() and 2.5 * 60 or 4 * 60)
		and (Strategy.IsMidLosingLane and Strategy.IsMidLosingLane() or false)

	-- Continue active pull_out across the :00 minute tick until :01.3!
	if bs.task == "stack" and bs.phase == "pull_out" and bs.camp ~= nil then
		local finishAt = bs.targetMinute * 60 + 1.3
		if now >= finishAt or now - bs.pullOutAt > 10.5 then
			bs.lastStackMin = bs.targetMinute
			ResetState(bs)
			return 0
		end
		if #J.GetEnemiesNearLoc(bot:GetLocation(), 650) > 0 then
			ResetState(bs)
			return 0
		end
		ClaimCampForStack(bs.camp.name, pid, bs.targetMinute, now)
		return 0.88
	end

	-- Earliest wake-up: safelane small-camp double-stack / support triangle stack at :41.5,
	-- down-hero supports at :42, losing Mid at :47.5, cores at :48.0 (fast clearers self-stack at :51+)
	local safelaneTeam = (team == TEAM_RADIANT) and LANE_BOT or LANE_TOP
	local isSafelaneSupEarly = (not bCore) and J.IsInLaningPhase() and (bot:GetAssignedLane() == safelaneTeam)
	local isMidGameSupStack = (not bCore) and now >= (J.IsModeTurbo() and 3.5 * 60 or 6.0 * 60)
	local wakeSec = (isSafelaneSupEarly or isMidGameSupStack or (not bCore and isDownHeroes and now >= 5 * 60)) and 41.5
		or (isLosingMid and 47.5 or (bCore and 48.0 or 44.5))
	if sec < wakeSec then
		return 0
	end

	local nextMin = curMin + 1
	if bs.lastStackMin == nextMin then
		return 0
	end

	-- Safety: while actively pulling out at camp, abort if enemy contests within 650u;
	-- when peeling off lane to walk to a safe allied camp, only block if an enemy is right on top of us (<=420u)!
	-- (Target camp safety and recent hero damage are checked independently.)
	if #J.GetEnemiesNearLoc(bot:GetLocation(), 420) > 0 then
		return 0
	end

	-- During laning, never leave lane completely empty just to pass-by stack (still allows
	-- self-stacking a jungle camp if already farming inside the jungle!)
	local bOnlyLaner = J.IsInLaningPhase() and Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane())

	local ms = math.max(270, bot:GetCurrentMovementSpeed() or 300)
	local atkRange = math.min(500, math.max(150, bot:GetAttackRange() or 150))
	local isRanged = (bot:GetAttackRange() or 150) > 300
	local leadTime = isRanged and 0.55 or 0.30

	-- If already committed to stacking a specific camp, revalidate it first
	if bs.task == "stack" and bs.camp ~= nil and bs.targetMinute == nextMin then
		local camp = bs.camp
		if SharedCampEmptyMin[camp.name] == curMin
		or IsCampClaimedByOther(camp.name, pid, nextMin, now)
		or sec > camp.stackEnd + 1.2 then
			ResetState(bs)
			return 0
		end
		local dist = GetUnitToLocationDistance(bot, camp.loc)
		if dist <= 1350 then
			local skip = ShouldSkipCampForStacking(bot, camp, dist, sec, curMin)
			if skip then
				ResetState(bs)
				return 0
			end
			ClaimCampForStack(camp.name, pid, nextMin, now)
			return (bs.phase == "aggro") and 0.88 or 0.82
		end
		ResetState(bs)
	end

	-- Profile A: Active-Camp Self-Stack (ANY role Pos 1-5, including the VERY camp currently being farmed!)
	-- Works on both allied camps AND safe enemy-side Control-Zone camps (zero enemies within 1600u).
	-- Keeps attacking the camp right up until `stackStart - leadTime - 0.35`, then pulls out cleanly!
	-- NEVER stack side-lane Large Camps (good_2 / evil_1) during laning phase!
	local inLaning = J.IsInLaningPhase()
	for i = 1, #CAMPS_742 do
		local camp = CAMPS_742[i]
		if not (inLaning and NO_LANING_STACK_CAMPS[camp.name])
		and SharedCampEmptyMin[camp.name] ~= curMin
		and not IsCampClaimedByOther(camp.name, pid, nextMin, now) then
			local dist = GetUnitToLocationDistance(bot, camp.loc)
			if dist <= 680 then
				local safeRadius = (camp.team == team) and ((camp.ctype == 0 and inLaning) and 680 or 1050) or 1500
				if #J.GetEnemiesNearLoc(camp.loc, safeRadius) == 0 then
					local skip, neutrals = ShouldSkipCampForStacking(bot, camp, dist, sec, curMin)
					if not skip and neutrals ~= nil and #neutrals > 0 then
						-- Wake right before exact Dota Plus stackStart (leadTime + small buffer); Think() holds
						-- attacking until exact stackStart so already-aggroed creeps NEVER pull out early & leash back!
						local extraLead = (camp.ctype >= 2) and 0.25 or 0.15
						local selfTrigger = camp.stackStart - leadTime - extraLead
						if sec >= selfTrigger and sec <= camp.stackEnd + 0.4 then
							bs.task = "stack"
							bs.phase = "aggro"
							bs.camp = camp
							bs.targetMinute = nextMin
							bs.pullDx = camp.sdx
							bs.pullDy = camp.sdy
							bs.aggroIssuedAt = -100
							bs.pullOutAt = -100
							ClaimCampForStack(camp.name, pid, nextMin, now)
							return 0.88
						end
					end
				end
			end
		end
	end

	-- Profile B: Passing-By Allied Camp Stack (works even when an allied core is near the camp!)
	if bOnlyLaner and not (isLosingMid and #(bot:GetNearbyLaneCreeps(1100, true) or {}) == 0) then
		return 0
	end
	-- Cores only detour for passing-by stacks outside early laning (or past 6m, or losing Mid past 4m)
	if bCore and J.IsInLaningPhase() and now < 6 * 60 and not isLosingMid then
		return 0
	end

	local safelane = (team == TEAM_RADIANT) and LANE_BOT or LANE_TOP
	local safeSmallName = SAFELANE_SMALL_CAMP_NAME[team]
	local isSafelaneSup = (not bCore) and inLaning and (bot:GetAssignedLane() == safelane)
	local downSupStack = (not bCore) and isDownHeroes and now >= 5 * 60
	local midSupAncientStack = (not bCore) and now >= (J.IsModeTurbo() and 3.5 * 60 or 6.0 * 60) and now <= (J.IsModeTurbo() and 18 * 60 or 32 * 60)
	local maxScanDist = isLosingMid and 1400 or (bCore and 1100 or ((downSupStack or midSupAncientStack) and 1850 or 1250))
	local bestCamp = nil
	local bestScore = 99999
	for i = 1, #CAMPS_742 do
		local camp = CAMPS_742[i]
		local isOwnSafeSmall = isSafelaneSup and (camp.name == safeSmallName)
		local campMaxDist = isOwnSafeSmall and 2100 or maxScanDist
		if camp.team == team
		and not (inLaning and NO_LANING_STACK_CAMPS[camp.name])
		and SharedCampEmptyMin[camp.name] ~= curMin
		and not IsCampClaimedByOther(camp.name, pid, nextMin, now)
		and not IsAnyAllyActivelyFarmingCamp(bot, camp.loc) then
			local dist = GetUnitToLocationDistance(bot, camp.loc)
			if dist <= campMaxDist then
				local score = dist
				-- Prefer Ancient (ctype 3) & Large (ctype 2) camps for mid-game support/carry stacking!
				if midSupAncientStack and camp.ctype >= 2 then
					score = score - ((camp.ctype == 3) and 550 or 320)
				end
				-- During down-hero periods, supports slightly prefer allied camps near our Pos 1/2/3 cores while staying nearest-first
				if downSupStack then
					for mIdx = 1, 5 do
						local ally = GetTeamMember(mIdx)
						if ally ~= nil and not ally:IsNull() and ally:IsAlive() and not ally:IsIllusion()
						and J.GetPosition(ally) <= 3 and GetUnitToLocationDistance(ally, camp.loc) <= 2400 then
							score = score - 420
							break
						end
					end
				end
				if score < bestScore then
					local travelSec = math.max(0, dist - atkRange) / ms
					local waitBudgetOK = (not bCore) or isLosingMid or ((camp.stackStart - leadTime - sec) <= travelSec + 4.0)
					if waitBudgetOK and (sec + travelSec <= camp.stackEnd - 0.25) then
						local skip, neutrals = ShouldSkipCampForStacking(bot, camp, dist, sec, curMin)
						-- Safelane Small Camp: 2 waves (~5+ creeps) already wipes a full lane wave cleanly;
						-- don't over-stack a 2-stacked small camp during laning, save it for the next pull!
						if not skip and isOwnSafeSmall and neutrals ~= nil and #neutrals >= 5 then
							skip = true
						end
						if not skip then
							bestScore = score
							bestCamp = camp
						end
					end
				end
			end
		end
	end

	if bestCamp == nil then
		return 0
	end

	bs.task = "stack"
	bs.phase = "approach"
	bs.camp = bestCamp
	bs.targetMinute = nextMin
	bs.pullDx = bestCamp.sdx
	bs.pullDy = bestCamp.sdy
	bs.aggroIssuedAt = -100
	bs.pullOutAt = -100
	ClaimCampForStack(bestCamp.name, pid, nextMin, now)
	return downSupStack and 0.86 or 0.82
end

-- ============================================================================
-- Public API: GetDesire / Think / OnEnd / GetCampTable
-- ============================================================================
function SP.GetCampTable()
	return CAMPS_742
end

function SP.HasActiveTask(bot)
	if bot == nil or bot:IsNull() then return false end
	local bs = BotStates[bot:GetPlayerID()]
	return bs ~= nil and bs.task ~= nil and bs.camp ~= nil
end

function SP.GetDesire(bot)
	local now = DotaTime()
	if not IsBaseSafeAndFree(bot) then
		local bs = (bot ~= nil and not bot:IsNull()) and BotStates[bot:GetPlayerID()] or nil
		if bs ~= nil then
			ResetState(bs)
			bs.lastEvalTime, bs.lastDesire, bs.lastReason = now, BOT_MODE_DESIRE_NONE, nil
		end
		return BOT_MODE_DESIRE_NONE, nil
	end

	local bs = GetBotState(bot)
	if bs.lastEvalTime == now and bs.lastDesire ~= nil then
		return bs.lastDesire, bs.lastReason
	end

	-- Priority 1: Sidelane Support Small & Large Camp Pull (Pos 4/5 on Top & Bot)
	local pullDesire = EvaluateLanePull(bot, bs)
	if pullDesire > 0 then
		local reason = (bs.camp ~= nil and bs.camp.ctype == 0) and "safelane_small_pull" or "sidelane_large_pull"
		bs.lastEvalTime, bs.lastDesire, bs.lastReason = now, pullDesire, reason
		return pullDesire, reason
	end

	-- Priority 2: Universal Jungle Stack (Pos 1-5: active-camp self-stack & passing-by stack!)
	local stackDesire = EvaluateJungleStack(bot, bs)
	if stackDesire > 0 then
		local reason = (J.GetPosition(bot) <= 3) and "core_jungle_stack" or "support_jungle_stack"
		bs.lastEvalTime, bs.lastDesire, bs.lastReason = now, stackDesire, reason
		return stackDesire, reason
	end

	if bs.task ~= nil then
		ResetState(bs)
	end
	bs.lastEvalTime, bs.lastDesire, bs.lastReason = now, BOT_MODE_DESIRE_NONE, nil
	return BOT_MODE_DESIRE_NONE, nil
end

-- Same-tick zero-hysteresis handoff query for BOT_MODE_FARM & BOT_MODE_LANING so engine *1.10
-- active-mode hysteresis NEVER locks out frame-accurate :15/:45 lane pulls or :52-:55 camp stacks!
function SP.ShouldYieldToStackPull(bot)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
	local d = SP.GetDesire(bot)
	return (d or 0) > 0
end

function SP.OnEnd(bot)
	if bot == nil or bot:IsNull() then return end
	local bs = BotStates[bot:GetPlayerID()]
	if bs ~= nil then
		ResetState(bs)
	end
end

local function ResolvePullOutDest(bot, camp, bs)
	if bs.task == "pull" then
		local lane = bot:GetAssignedLane()
		local projOrigin = Vector(camp.loc.x + bs.pullDx * 1150, camp.loc.y + bs.pullDy * 1150, camp.loc.z)
		local laneInfo = (lane == LANE_TOP or lane == LANE_BOT) and GetAmountAlongLane(lane, projOrigin) or nil
		if laneInfo ~= nil and type(laneInfo.amount) == "number" then
			local targetAmt = laneInfo.amount
			for _, da in ipairs({ 0, 0.02, -0.02, 0.04, -0.04 }) do
				local pt = GetLocationAlongLane(lane, Clamp(targetAmt + da, 0.05, 0.95))
				if pt ~= nil and IsLocationPassable(pt) then
					return pt, targetAmt
				end
			end
			local fallbackPt = GetLocationAlongLane(lane, Clamp(targetAmt, 0.05, 0.95))
			if fallbackPt ~= nil then return fallbackPt, targetAmt end
		end
	end
	return PickPassableRayPoint(camp.loc, bs.pullDx, bs.pullDy, 1180, 680), nil
end

-- Legal allied-wave ETA estimator for synced sidelane pulls
local function GetApproachingAlliedWaveETA(lane, dest)
	if (lane ~= LANE_TOP and lane ~= LANE_BOT) or dest == nil or GetUnitList == nil then return nil end
	local destInfo = GetAmountAlongLane(lane, dest)
	if destInfo == nil or type(destInfo.amount) ~= "number" then return nil end
	local destAmt, bestAmt, bestCreep = destInfo.amount, -1, nil
	for _, c in pairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}) do
		if J.IsValid(c) and c:IsAlive() and not c:IsIllusion() and not c:IsAncientCreep()
		and string.find(c:GetUnitName() or "", "creep", 1, true) then
			local ci = GetAmountAlongLane(lane, c:GetLocation())
			if ci ~= nil and type(ci.distance) == "number" and ci.distance <= 550
			and type(ci.amount) == "number" and ci.amount < destAmt and (destAmt - ci.amount) <= 0.30
			and ci.amount > bestAmt then
				bestAmt, bestCreep = ci.amount, c
			end
		end
	end
	if bestCreep == nil then return nil end
	return GetUnitToLocationDistance(bestCreep, dest) / math.max(290, bestCreep:GetCurrentMovementSpeed() or 325)
end

function SP.Think(bot)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
	local bs = BotStates[bot:GetPlayerID()]
	if bs == nil or bs.task == nil or bs.camp == nil then
		return false
	end

	local camp = bs.camp
	local now = DotaTime()
	local curMin = math.floor(now / 60)
	local sec = now % 60
	local isRanged = (bot:GetAttackRange() or 150) > 300
	local leadTime = isRanged and 0.55 or 0.30

	-- Pull-out phase: for lane pulls, sprint directly to the pull-arrow lane intercept (past T1 tower);
	-- for stacks, sprint straight along the Dota Plus stack arrow vector.
	if bs.phase == "pull_out" then
		local dest, minCreepAmt = ResolvePullOutDest(bot, camp, bs)
		if bs.task == "pull" then
			local lane = bot:GetAssignedLane()
			local neutrals = GetCampNeutrals(bot, camp.loc, 1900)
			local allyCreeps = bot:GetNearbyLaneCreeps(1600, false) or {}
			for _, nc in ipairs(neutrals) do
				for _, lc in ipairs(allyCreeps) do
					if J.IsValid(lc) and lc:IsAlive() then
						local engaged = (lc:GetAttackTarget() == nc) or (nc:GetAttackTarget() == lc)
						if engaged then
							bs.lastPullDoneAt = now
							ResetState(bs)
							return true
						end
					end
				end
			end
			-- Only steer onto allied creeps that have ALREADY reached/passed the T1 pull line (never walk back behind T1!)
			local bestLaneCreep, bestDist = nil, 650
			for _, lc in ipairs(allyCreeps) do
				if J.IsValid(lc) and lc:IsAlive() then
					local ci = (minCreepAmt ~= nil) and GetAmountAlongLane(lane, lc:GetLocation()) or nil
					if minCreepAmt == nil or (ci ~= nil and type(ci.amount) == "number" and ci.amount >= minCreepAmt - 0.012) then
						local d = GetUnitToLocationDistance(lc, dest)
						if d < bestDist then bestDist, bestLaneCreep = d, lc end
					end
				end
			end
			if bestLaneCreep ~= nil then dest = bestLaneCreep:GetLocation() end
		end
		bot:Action_MoveToLocation(dest)
		return true
	end

	local neutrals = GetCampNeutrals(bot, camp.loc, 750)
	local distToCamp = GetUnitToLocationDistance(bot, camp.loc)
	if distToCamp <= 800 and IsLocationVisible(camp.loc) and #neutrals == 0 then
		SharedCampEmptyMin[camp.name] = curMin
		ResetState(bs)
		return true
	end

	local pullDest = (bs.task == "pull") and ResolvePullOutDest(bot, camp, bs) or nil
	local waveETA = (bs.task == "pull") and GetApproachingAlliedWaveETA(bot:GetAssignedLane(), pullDest) or nil
	local pullChaseSec = (pullDest ~= nil) and (Clamp(J.GetDistance(camp.loc, pullDest) / 315.0, 2.2, 5.0) + leadTime + 0.35) or 4.5
	local triggerSec = (bs.task == "stack") and (camp.stackStart - leadTime) or ((bs.pullStartSec + bs.pullEndSec) * 0.5 - leadTime)
	local stagingLoc = PickStagingPoint(bot, camp, bs.pullDx, bs.pullDy)

	-- Approach & hold at exit-side staging point until exact trigger second (or synced allied wave ETA!)
	local aggroReach = math.max(580, (bot:GetAttackRange() or 150) + 150)
	if bs.phase == "approach" then
		local readyTime
		if bs.task == "pull" then
			if waveETA ~= nil then
				readyTime = (waveETA <= pullChaseSec and waveETA >= 1.0)
			else
				local winSpan = WrapMod60(bs.pullEndSec - bs.pullStartSec) + leadTime + 3.0
				readyTime = WrapMod60(sec - triggerSec) <= winSpan
			end
		else
			readyTime = (sec >= triggerSec)
		end
		if readyTime and (distToCamp <= aggroReach or (#neutrals > 0 and GetUnitToUnitDistance(bot, neutrals[1]) <= aggroReach)) then
			bs.phase = "aggro"
		else
			-- If trigger time is imminent (<1.2s away) and we are approaching from the non-exit side,
			-- move directly toward camp creeps rather than detouring around trees to the far staging point!
			local moveGoal = stagingLoc
			local imminent = (bs.task == "pull")
				and (WrapMod60(triggerSec - sec) <= 1.2 or readyTime)
				or (sec >= triggerSec - 1.2)
			if imminent and distToCamp > aggroReach and GetUnitToLocationDistance(bot, stagingLoc) > distToCamp + 120 then
				moveGoal = (#neutrals > 0) and neutrals[1]:GetLocation() or camp.loc
			end
			-- Never stand idle inside neutral daytime aggro range taking free hits while waiting for triggerSec!
			local earlyAggro = bot:WasRecentlyDamagedByCreep(0.6)
			if not earlyAggro then
				for _, nc in ipairs(neutrals) do
					if nc:GetAttackTarget() == bot then earlyAggro = true; break end
				end
			end
			if earlyAggro then
				local safeBack = PickPassableRayPoint(camp.loc, bs.pullDx, bs.pullDy, 680, 520)
				bot:Action_MoveToLocation(safeBack)
			elseif GetUnitToLocationDistance(bot, moveGoal) > 65 then
				bot:Action_MoveToLocation(moveGoal)
			else
				bot:Action_ClearActions(false)
			end
			return true
		end
	end

	-- Aggro phase: draw neutral aggro once, then immediately sprint along pull direction!
	if bs.phase == "aggro" then
		local aggroed = bot:WasRecentlyDamagedByCreep(1.0)
		if not aggroed then
			for _, nc in ipairs(neutrals) do
				if nc:GetAttackTarget() == bot
				or (bs.aggroIssuedAt > 0 and (now - bs.aggroIssuedAt) >= 0.35 and GetUnitToLocationDistance(nc, camp.loc) > 190) then
					aggroed = true
					break
				end
			end
		end
		-- Never sprint away without ever issuing an attack (fixes pastTrigger empty-handed bailout!).
		-- For stacking, NEVER enter pull_out before exact Dota Plus stackStart - 0.15s (even when creeps
		-- are already aggroed from self-farming!), otherwise creeps hit max leash time and walk back inside before :00!
		local maxAttackWait = isRanged and 1.15 or 0.75
		local attackCompleted = (bs.aggroIssuedAt > 0 and (now - bs.aggroIssuedAt) >= maxAttackWait)
		local stackTimingReady = (bs.task ~= "stack") or (sec >= camp.stackStart - 0.15)
		if (aggroed or attackCompleted) and stackTimingReady then
			bs.phase = "pull_out"
			bs.pullOutAt = now
			bot:Action_MoveToLocation(ResolvePullOutDest(bot, camp, bs))
			return true
		end

		-- If we genuinely missed the entire window before firing a single attack, abort cleanly (wrap-safe!)
		local missed = (bs.task == "pull") and IsPullWindowMissed(sec, bs.pullEndSec)
			or (sec > camp.stackEnd + 0.8)
		if bs.aggroIssuedAt < 0 and missed then
			ResetState(bs)
			return true
		end

		if #neutrals > 0 then
			-- Pick closest alive neutral creep in the camp
			local target = neutrals[1]
			local bestD = GetUnitToUnitDistance(bot, target)
			for i = 2, #neutrals do
				local d = GetUnitToUnitDistance(bot, neutrals[i])
				if d < bestD then
					bestD = d
					target = neutrals[i]
				end
			end
			if not bot:IsDisarmed() and bestD <= math.max(220, (bot:GetAttackRange() or 150) + 90) then
				if bs.aggroIssuedAt < 0 then
					bs.aggroIssuedAt = now
				end
				bot:Action_AttackUnit(target, true)
			else
				bot:Action_MoveToLocation(target:GetLocation())
			end
		else
			bot:Action_MoveToLocation(camp.loc)
		end
		return true
	end

	return false
end

return SP
