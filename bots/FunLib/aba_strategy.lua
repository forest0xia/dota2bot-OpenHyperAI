-- ============================================================================
-- aba_strategy.lua
-- Shared team-level macro & combat decision engine for Open Hyper AI:
--   1. Live ally/enemy net worth & remaining respawn tracker (Bot VM legal)
--   2. Unified combat power model (NW + Level + HP + Numbers chain-CC + Tower)
--   3. Push timeline (14m T1 / 20m T2; Turbo 10m / 14m) & Razed-lane tracking
--   4. High-ground economic gate (a > b + 5000) + Sticky Push Campaign
--      state machine with hysteresis, lane-specific chat/ping announcements,
--      and T3 -> Melee/Ranged Barracks seamless continuation
--   5. Tower defense economics, proportional force allocation, human chat
--      callouts, and Glyph conservation (T1 n=2000, T2 n=5000, T3+ n=+inf)
--   6. Coordinated 2-3 hero gank & enemy-jungle invasion squad planner
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local S = {}

-- Official Dota 2 level-based base respawn durations (seconds), halved in Turbo
local RESPAWN_BY_LEVEL = {
	[1] = 12,  [2] = 14,  [3] = 16,  [4] = 18,  [5] = 20,
	[6] = 26,  [7] = 28,  [8] = 30,  [9] = 32,  [10] = 34,
	[11] = 36, [12] = 44, [13] = 46, [14] = 48, [15] = 50,
	[16] = 52, [17] = 54, [18] = 65, [19] = 70, [20] = 75,
	[21] = 80, [22] = 85, [23] = 90, [24] = 95, [25] = 100,
}

-- High-value jungle invasion waypoints (central/main jungle, far from towers)
local RADIANT_JUNGLE_SPOTS = {
	Vector(-1100, -3400, 128), -- Radiant main jungle center
	Vector(-4200,  -400, 128), -- Radiant triangle / ancients
	Vector( 1600, -4500, 128), -- Radiant safe-lane jungle
}
local DIRE_JUNGLE_SPOTS = {
	Vector( 1000,  3400, 128), -- Dire main jungle center
	Vector( 4100,   400, 128), -- Dire triangle / ancients
	Vector(-1600,  4500, 128), -- Dire safe-lane jungle
}

local LANE_TOWER_SLOTS = {
	[LANE_TOP] = { TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3 },
	[LANE_MID] = { TOWER_MID_1, TOWER_MID_2, TOWER_MID_3 },
	[LANE_BOT] = { TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3 },
}

local LANE_RAX_SLOTS = {
	[LANE_TOP] = { BARRACKS_TOP_MELEE, BARRACKS_TOP_RANGED },
	[LANE_MID] = { BARRACKS_MID_MELEE, BARRACKS_MID_RANGED },
	[LANE_BOT] = { BARRACKS_BOT_MELEE, BARRACKS_BOT_RANGED },
}

-- Exact 7.42 VPK single-Tormentor corners (Day = Bot-Right, Night = Top-Left)
-- Team-specific approach staging points keep Radiant & Dire staging on their own side before spawn
local TORMENTOR_DAY_LOC          = Vector( 7744, -6208,  64)
local TORMENTOR_DAY_WAIT_RADIANT = Vector( 6200, -6200, 128)
local TORMENTOR_DAY_WAIT_DIRE    = Vector( 7150, -5200, 128)
local TORMENTOR_NIGHT_LOC        = Vector(-7680,  6336, 128)
local TORMENTOR_NIGHT_WAIT_RADIANT = Vector(-7150,  5250, 128)
local TORMENTOR_NIGHT_WAIT_DIRE    = Vector(-6150,  6250, 128)

-- Shared per-team VM state
local State = {
	lastTrackerUpdate = -100,
	allies = {},        -- [pid] = { pid, unit, nw, alive, reviveTime, hasBoT, canTP, isHuman, pos, loc, hp, mp, level }
	enemies = {},       -- [pid] = { pid, unit, nw, lastSeenNW, alive, reviveTime, lastNWTime, lastLoc, lastSeenAgo, level, hp }
	deathTime = {},     -- [pid] = DotaTime() when alive -> false
	deathCount = {},    -- [pid] = observed deaths tracked across transitions
	wasAlive = {},      -- [pid] = bool
	fullRespawn = {},   -- [pid] = seconds

	totalAllyNW = 0,
	totalEnemyNW = 0,
	stalemateSince = nil, -- DotaTime() when |totalAllyNW - totalEnemyNW| <= 4000 began

	lastHGUpdate = -100,
	hgCache = nil,

	-- Sticky committed push campaign (prevents threshold flapping during grouping!)
	pushCampaign = nil, -- { active, lane, targetTier, startedAt, hgWaitStartAt, isCounterPush }
	pushCooldownUntil = -100,
	lowHPDisbandUntil = -100,
	lastCampaignEval = -100,

	-- Committed Roshan campaign (strict exit lock)
	roshanCampaign = nil, -- { active, startedAt, reason, roshKilledAt, needsHuman, humanWaitDeadline, lastHumanCallAt }
	roshanPitOverride = nil, -- { loc, untilTime } self-healing fallback if predicted pit checked empty
	roshanLastScan = -100,
	roshanLiveUnit = nil,
	lastRoshanPingTime = -1,

	-- Tormentor state machine (1st Tormentor hard lock; subsequent soft lock when no econ lead)
	tormentorDriverLastTick = -999, -- heartbeat updated by mode_outpost_generic -> aba_tormentor (prevents lock if driver inactive!)
	tormentorKilledCount = 0,
	tormentorLastKillTime = 0,
	tormentorPostKillUntil = 0,
	tormentorPostKillLoc = nil,       -- Alleviation 900u healing zone location after killing Tormentor
	tormentorSeenAliveThisCycle = false,
	tormentorTriedAltPit = false,
	tormentorPitOverride = nil, -- nil | "day" | "night"
	tormentorLastLiveLoc = nil,
	tormentorUnit = nil,
	tormentorLastScan = -100,
	tormentorLockActive = false,      -- tracks whether lock was active last tick (enables hysteresis + cooldown on drop!)
	tormentorDropCooldownUntil = -100,-- cooldown after dropping an active soft lock so NW/push jitter never ping-pongs team!
	tormentorLastClockCorner = nil,   -- tracks 5-min day/night corner flips so living Tormentor relocations reset override
	tormentorEstShield = nil,         -- live estimated remaining shield (npc_dota_miniboss StatusHealth=1, GetHP stays 1.0!)
	tormentorLastShieldTick = nil,
	tormentorDpsEma = nil,            -- smoothed team DPS to prevent temporary buff flicker (Tree Grab / Decay / Warpath)
	tormentorStage = "gather",        -- two-phase sticky state: "gather" (at nearest tower) -> "attack"
	tormentorGatherStartedAt = nil,
	tormentorFullBotsAt = nil,
	tormentorNeedsHuman = false,      -- true when bots alone cannot kill Tormentor without the human player
	tormentorHumanTriggered = false,  -- true when human explicitly pinged Tormentor and squad accepted
	tormentorHumanWaitDeadline = nil, -- DotaTime() deadline for human arrival when bots alone cannot kill Tormentor
	tormentorLastHumanCallAt = nil,   -- DotaTime() of last 10s countdown chat callout to human
	lastTormentorPingTime = -1,       -- GameTime() of last handled human ping on Tormentor
	tormentorWeakAnnouncedCycle = -1, -- tormentorKilledCount cycle where pre-spawn "too weak" callout was already sent
	tormentorEmptyPitSightSince = nil,-- continuous direct vision timestamp when active corner pit is empty
	tormentorEnemySeenAtPitAt = -999, -- last time >=2 enemies were spotted inside active Tormentor pit
	tormentorLifecycleLastTick = -100,-- throttle for passive lifecycle monitor inside UpdateTracker
	tormentorHealFlags = {},          -- [pid] = true while refilling HP/MP at fountain
	tormentorPendingRespawnTP = {},   -- [pid] = true if ally died during active Tormentor window

	-- Mid-collapse dynamic lane swap state (bot-only)
	midSwapLastEval = -100,
	midSwapCooldownUntil = -100,
	midSwapCount = 0,

	lastDefendEval = {}, -- [lane] = { t, building, eval }
	chatCooldown = {},   -- [key] = lastGameTime
	undefendable = {},   -- [lane] = { untilTime, tower }
	assignedDefenders = {}, -- [pid] = { lane, untilTime }
	hg3ManDefense = nil, -- { active, lane, assignedIds, untilTime }
	hgFocusTarget = {},  -- [lane] = { unit, pid, lockUntil }

	gankPlan = nil,
	lastGankPlanEval = -100,
	lastJungleInvadeAt = -999,

	-- Per-bot 1-second HP sample history for >=20m (<2%/s HP loss, >50% HP) tower-tanking check
	hpSamples = {}, -- [pid] = { { t, hp }, ... }

	-- Mid-game unified Team Objective & max-1-deviator budget (with human intent inference!)
	humanTrack = {}, -- [pid] = { prevLoc, prevTime, mode, lane, movingToObj }
	designatedDeviatorPid = nil,
	designatedDeviatorUntil = -100,
	stickyFocusLane = nil,
	stickyFocusUntil = -100,
	postHGRoshanPendingUntil = -100,
	tormentorWindowOpenedAt = nil,
	lastTeamObjEval = -100,
	teamObjectiveCache = nil,
}

local function IsTurbo()
	return GetGameMode() == 23
end

local function ClampNum(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

local function EstimateRespawnDuration(level, fullOverride)
	if fullOverride ~= nil and fullOverride > 0 then
		return fullOverride
	end
	local lv = math.max(1, math.min(25, math.floor(level or 1)))
	local base = RESPAWN_BY_LEVEL[lv] or 100
	if IsTurbo() then
		return math.max(6, base * 0.5)
	end
	return base
end

local function GetInventoryCost(unit)
	if unit == nil or unit:IsNull() then return 0 end
	if unit:GetTeam() ~= GetTeam() and not unit:CanBeSeen() then return 0 end
	local total = 0
	for slot = 0, 8 do
		local item = unit:GetItemInSlot(slot)
		if item ~= nil then
			local name = item:GetName()
			if name ~= nil then
				total = total + (GetItemCost(name) or 0)
			end
		end
	end
	if unit:HasModifier('modifier_item_ultimate_scepter_consumed') then
		total = total + 5800
	elseif unit:HasModifier('modifier_item_ultimate_scepter_consumed_alchemist') then
		total = total + 4200
	end
	if unit:HasModifier('modifier_item_aghanims_shard') then total = total + 1400 end
	if unit:HasModifier('modifier_item_moon_shard_consumed') then total = total + 4000 end
	return total
end

local function UnitHasBootsOfTravel(unit)
	if unit == nil or unit:IsNull() then return false end
	for slot = 0, 5 do
		local item = unit:GetItemInSlot(slot)
		if item ~= nil then
			local n = item:GetName()
			if n == 'item_travel_boots' or n == 'item_travel_boots_2' then
				return true
			end
		end
	end
	return false
end

local function UnitCanTeleportSoon(unit)
	if unit == nil or unit:IsNull() or not unit:IsAlive() then return false end
	local tp = unit:GetItemInSlot(15)
	if tp ~= nil and (tp:GetCooldownTimeRemaining() or 999) <= 3.0 and (tp:GetCurrentCharges() == nil or tp:GetCurrentCharges() > 0) then
		return true
	end
	for slot = 0, 5 do
		local item = unit:GetItemInSlot(slot)
		if item ~= nil then
			local n = item:GetName()
			if (n == 'item_travel_boots' or n == 'item_travel_boots_2')
			and (item:GetCooldownTimeRemaining() or 999) <= 3.0 then
				return true
			end
		end
	end
	local uName = unit:GetUnitName()
	if uName == 'npc_dota_hero_furion' then
		local ab = unit:GetAbilityByName('furion_teleportation')
		if ab ~= nil and ab:IsTrained() and (ab:GetCooldownTimeRemaining() or 999) <= 3.0 then
			return true
		end
	elseif uName == 'npc_dota_hero_tinker' then
		local ab = unit:GetAbilityByName('tinker_keen_teleport')
		if ab ~= nil and ab:IsTrained() and (ab:GetCooldownTimeRemaining() or 999) <= 3.0 then
			return true
		end
	end
	return false
end

local function GetLaneDisplayName(lane)
	if lane == LANE_TOP then return Localization.Get('lane_top') or 'top' end
	if lane == LANE_MID then return Localization.Get('lane_mid') or 'mid' end
	if lane == LANE_BOT then return Localization.Get('lane_bot') or 'bot' end
	return Localization.Get('lane_mid') or 'mid'
end

local TOWER_SLOT_META = {
	[TOWER_TOP_1] = { lane = LANE_TOP, tier = 1 },
	[TOWER_TOP_2] = { lane = LANE_TOP, tier = 2 },
	[TOWER_TOP_3] = { lane = LANE_TOP, tier = 3 },
	[TOWER_MID_1] = { lane = LANE_MID, tier = 1 },
	[TOWER_MID_2] = { lane = LANE_MID, tier = 2 },
	[TOWER_MID_3] = { lane = LANE_MID, tier = 3 },
	[TOWER_BOT_1] = { lane = LANE_BOT, tier = 1 },
	[TOWER_BOT_2] = { lane = LANE_BOT, tier = 2 },
	[TOWER_BOT_3] = { lane = LANE_BOT, tier = 3 },
}

-- Format an exact standing tower name (e.g. "上路2塔" / "mid lane Tier 1 tower") without censored chars.
local function GetTowerDisplayName(slot)
	local meta = slot and TOWER_SLOT_META[slot] or nil
	if meta ~= nil then
		local fmt = Localization.Get('say_tower_lane_tier') or "%s%d塔"
		return string.format(fmt, GetLaneDisplayName(meta.lane), meta.tier)
	end
	if slot == TOWER_BASE_1 or slot == TOWER_BASE_2 then
		return Localization.Get('tower_base') or "基地门牙塔"
	end
	return Localization.Get('tower_ancient') or "己方基地"
end

local function SendTeamChatOnce(bot, cooldownKey, msg, cooldownSec)
	if bot == nil or not msg or #msg == 0 then return false end
	local gt = GameTime()
	local last = State.chatCooldown[cooldownKey] or -999
	if gt - last < (cooldownSec or 30) then return false end
	State.chatCooldown[cooldownKey] = gt
	pcall(bot.ActionImmediate_Chat, bot, msg, false)
	return true
end

-- Detects a brand-new normal human ping near any location in `locations` within `radius`.
-- IMPORTANT: Dota 2's `GetMostRecentPing().time` is in `GameTime()`, NOT `DotaTime()`!
-- Strictly deduplicates via `ping.time > lastHandledPingTime` so each ping fires exactly once.
local function DetectNewHumanPingNear(locations, radius, lastHandledPingTime)
	local gt = GameTime()
	local bestMember, bestPing = nil, nil
	local bestTime = lastHandledPingTime or -1
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and not m:IsBot() then
			local ping = m:GetMostRecentPing()
			if ping ~= nil and ping.normal_ping and ping.location ~= nil and ping.time ~= nil and ping.time > 0 then
				if ping.time > bestTime and (gt - ping.time) >= -0.5 and (gt - ping.time) <= 6.0 then
					for j = 1, #locations do
						local loc = locations[j]
						if loc ~= nil and J.GetDistance(ping.location, loc) <= radius then
							bestTime = ping.time
							bestMember = m
							bestPing = ping
							break
						end
					end
				end
			end
		end
	end
	return bestMember, bestPing
end

local function TrackRespawn(pid, alive, level, unitFullRespawn)
	local now = DotaTime()
	local prevAlive = State.wasAlive[pid]
	if alive then
		State.wasAlive[pid] = true
		State.deathTime[pid] = nil
		State.fullRespawn[pid] = nil
		return 0
	end
	if prevAlive == true then
		State.deathCount[pid] = (State.deathCount[pid] or 0) + 1
	end
	if prevAlive == nil or prevAlive == true or State.deathTime[pid] == nil then
		State.deathTime[pid] = now
		State.fullRespawn[pid] = EstimateRespawnDuration(level, unitFullRespawn)
	elseif unitFullRespawn ~= nil and unitFullRespawn > 0 and (State.fullRespawn[pid] == nil or unitFullRespawn > State.fullRespawn[pid]) then
		State.fullRespawn[pid] = unitFullRespawn
	end
	State.wasAlive[pid] = false
	local elapsed = math.max(0, now - (State.deathTime[pid] or now))
	local full = State.fullRespawn[pid] or EstimateRespawnDuration(level, unitFullRespawn)
	return math.max(0, full - elapsed)
end

local function RecordBotHpSample(pid, curHp, now)
	if pid == nil or curHp == nil then return end
	local hist = State.hpSamples[pid]
	if hist == nil then
		hist = {}
		State.hpSamples[pid] = hist
	end
	local n = #hist
	if n == 0 or (now - hist[n].t) >= 0.25 then
		hist[n + 1] = { t = now, hp = curHp }
		-- Trim samples older than 2.6s (keep O(1) small array)
		while #hist > 12 or (#hist > 2 and (now - hist[1].t) > 2.6) do
			table.remove(hist, 1)
		end
	end
end

-- ============================================================================
-- 1. Live Economy & Respawn Tracker (cached every 0.5s)
-- ============================================================================
function S.UpdateTracker()
	local now = DotaTime()
	if now - State.lastTrackerUpdate < 0.5 then
		return State
	end
	State.lastTrackerUpdate = now

	local myTeam = GetTeam()
	local enemyTeam = GetOpposingTeam()
	local turbo = IsTurbo()

	local memberByPid = {}
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() then
			local mPid = m:GetPlayerID()
			if mPid ~= nil then
				memberByPid[mPid] = m
			end
		end
	end

	local allyPlayers = GetTeamPlayers(myTeam) or {}
	for i = 1, #allyPlayers do
		local pid = allyPlayers[i]
		local member = (pid ~= nil and memberByPid[pid]) or GetTeamMember(i)
		if member ~= nil and not member:IsNull() then
			pid = member:GetPlayerID()
			local alive = member:IsAlive()
			local level = member:GetLevel() or 1
			local nw = (member.GetNetWorth and member:GetNetWorth()) or 0
			if nw < 0 then nw = 0 end
			local invCost = GetInventoryCost(member)
			if invCost > nw then nw = invCost end
			local fullRespawn = (not alive and member.GetRespawnTime) and member:GetRespawnTime() or nil
			local reviveTime = TrackRespawn(pid, alive, level, fullRespawn)
			local curHp = J.GetHP(member)
			if alive then
				RecordBotHpSample(pid, curHp, now)
			else
				State.hpSamples[pid] = nil
			end

			State.allies[pid] = {
				pid = pid,
				unit = member,
				nw = nw,
				level = level,
				alive = alive,
				reviveTime = reviveTime,
				hasBoT = UnitHasBootsOfTravel(member),
				canTP = UnitCanTeleportSoon(member),
				isHuman = not member:IsBot(),
				pos = J.GetPosition(member),
				loc = member:GetLocation(),
				hp = curHp,
				mp = J.GetMP(member),
			}
		elseif pid ~= nil then
			local alive = IsHeroAlive(pid)
			local level = GetHeroLevel(pid) or 1
			local reviveTime = TrackRespawn(pid, alive, level, nil)
			local prev = State.allies[pid]
			State.allies[pid] = {
				pid = pid,
				unit = nil,
				nw = prev and prev.nw or (1000 + level * 650),
				level = level,
				alive = alive,
				reviveTime = reviveTime,
				hasBoT = prev and prev.hasBoT or false,
				canTP = false,
				isHuman = not IsPlayerBot(pid),
				pos = prev and prev.pos or 3,
				loc = nil,
				hp = alive and 1.0 or 0,
				mp = alive and 1.0 or 0,
			}
		end
	end

	local visibleEnemies = {}
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and not enemy:HasModifier('modifier_arc_warden_tempest_double')
		and not string.find(enemy:GetUnitName(), 'lone_druid_bear')
		and not J.IsMeepoClone(enemy)
		then
			local pid = enemy:GetPlayerID()
			if pid ~= nil then
				visibleEnemies[pid] = enemy
			end
		end
	end

	local enemyPlayers = GetTeamPlayers(enemyTeam) or {}
	for _, pid in ipairs(enemyPlayers) do
		local alive = IsHeroAlive(pid)
		local level = GetHeroLevel(pid) or 1
		local reviveTime = TrackRespawn(pid, alive, level, nil)
		local prev = State.enemies[pid]
		local kills = (GetHeroKills and GetHeroKills(pid)) or 0
		local assists = (GetHeroAssists and GetHeroAssists(pid)) or 0
		local fallbackBase = 450 + level * 320 + kills * 200 + assists * 80
		local lastSeenNW = (prev and prev.lastSeenNW and prev.lastSeenNW > 0) and prev.lastSeenNW or fallbackBase
		local lastNWTime = prev and prev.lastNWTime or now
		local nw = lastSeenNW

		local vis = visibleEnemies[pid]
		local hp = alive and (prev and prev.hp or 1.0) or 0
		if vis ~= nil then
			-- NEVER call vis:GetNetWorth() on enemies (server.dll @ 0x1824dd730 prints a warning and returns -1).
			-- Use J.GetEstimatedNetWorth(vis) which reads visible slots 0..8, consumed Scepter/Shard/Moon Shard,
			-- and public scoreboard KDA/level with zero C++ warnings.
			local measured = J.GetEstimatedNetWorth(vis)
			if measured > 0 then
				lastSeenNW = measured
				nw = measured
				lastNWTime = now
			end
			hp = J.GetHP(vis)
		else
			-- Non-compounding fog growth estimate from lastSeenNW without overwriting real observed NW with inflated floors
			local dtFog = math.max(0, now - lastNWTime)
			local fogBonus = 0
			if alive and dtFog > 5 then
				local gps = turbo and 8 or 4
				fogBonus = math.min(dtFog, 60) * gps
			end
			nw = lastSeenNW + fogBonus
			if alive and dtFog > 8 then
				hp = math.min(1.0, hp + 0.05)
			end
		end

		local lastLoc = nil
		local lastSeenAgo = 999
		if vis ~= nil then
			lastLoc = vis:GetLocation()
			lastSeenAgo = 0
		else
			local info = GetHeroLastSeenInfo(pid)
			if info ~= nil and info[1] ~= nil then
				local locCandidate = info[1].location
				if locCandidate ~= nil and (locCandidate.x ~= 0 or locCandidate.y ~= 0) then
					lastLoc = locCandidate
					lastSeenAgo = info[1].time_since_seen or 999
				end
			end
		end

		State.enemies[pid] = {
			pid = pid,
			unit = vis,
			nw = nw,
			lastSeenNW = lastSeenNW,
			alive = alive,
			reviveTime = reviveTime,
			lastNWTime = lastNWTime,
			lastLoc = lastLoc,
			lastSeenAgo = lastSeenAgo,
			level = level,
			hp = hp,
		}
	end

	-- Update team total NW & stalemate clock (neither side leading/trailing by >4000 gold)
	local sumAlly = 0
	for _, ally in pairs(State.allies) do
		sumAlly = sumAlly + (ally.nw or 0)
	end
	local sumEnemy = 0
	for _, enemy in pairs(State.enemies) do
		sumEnemy = sumEnemy + (enemy.nw or 0)
	end
	State.totalAllyNW = sumAlly
	State.totalEnemyNW = sumEnemy
	-- Only track mid-game stalemate clock after laning phase ends (12m normal / 6m Turbo),
	-- so normal laning parity never falsely triggers a 14:00 "stalemate" Roshan with Lv 7 heroes.
	local stalemateStart = turbo and (6 * 60) or (12 * 60)
	if now >= stalemateStart and math.abs(sumAlly - sumEnemy) <= 4000 then
		if State.stalemateSince == nil then
			State.stalemateSince = now
		end
	else
		State.stalemateSince = nil
	end

	-- Track allies who died during an active Tormentor window so they immediately TP after respawning
	local torFirstSpawn = turbo and (7.5 * 60) or (15 * 60)
	local torInterval = turbo and (5 * 60) or (10 * 60)
	local torNextSpawn = (State.tormentorKilledCount == 0) and torFirstSpawn or (State.tormentorLastKillTime + torInterval)
	local torWindowOpen = (now >= torNextSpawn - 60.0) and (State.tormentorKilledCount == 0 or (sumAlly - sumEnemy) < 4000)
	if torWindowOpen then
		local fountain = J.GetTeamFountain()
		for pid, ally in pairs(State.allies) do
			if not ally.alive then
				State.tormentorPendingRespawnTP[pid] = true
			elseif State.tormentorPendingRespawnTP[pid] and ally.loc ~= nil and fountain ~= nil then
				if J.GetDistance(ally.loc, fountain) > 2200 then
					State.tormentorPendingRespawnTP[pid] = nil
				end
			end
		end
	else
		State.tormentorPendingRespawnTP = {}
		State.tormentorHealFlags = {}
	end

	-- Passively monitor Tormentor death / empty-pit vision even when our team is NOT locked onto Tormentor
	-- (fixes seeing the enemy kill Tormentor under vision/wards while still believing it is alive!).
	if S.MonitorTormentorLifecycle ~= nil then
		S.MonitorTormentorLifecycle(now, false)
	end

	-- Periodically check whether a collapsed bot Mid laner has fallen behind sidelanes and should swap lanes
	if S.EvaluateMidLaneSwap ~= nil and (now - (State.midSwapLastEval or -100)) >= 3.0 then
		State.midSwapLastEval = now
		S.EvaluateMidLaneSwap(nil, true)
	end

	return State
end

function S.GetTeamEconomySummary()
	S.UpdateTracker()
	local now = DotaTime()
	return {
		totalAllyNW = math.floor(State.totalAllyNW),
		totalEnemyNW = math.floor(State.totalEnemyNW),
		totalLead = math.floor(State.totalAllyNW - State.totalEnemyNW),
		stalemateDuration = State.stalemateSince and math.max(0, now - State.stalemateSince) or 0,
	}
end

-- ============================================================================
-- 2. Unified Combat Power Model (NW + Level + HP + Disable/Silence + Numbers + Tower)
-- ============================================================================
-- Stun/Hex/Hard-Disable >= 1s -> 0 effective power (linear recovery below 1s);
-- Silence -> 0 spell damage (0.20x for INT/casters/supports, 0.62x for physical carries);
-- Disarm -> 0.35x for right-click physical carries.
function S.GetUnitDisablePowerMultiplier(unit)
	if unit == nil or unit:IsNull() or not unit:IsAlive() then return 1.0 end
	local remDisable = 0
	local remSilence = 0
	local remDisarm = 0
	local nMods = (unit.NumModifiers and unit:NumModifiers()) or 0
	for i = 0, nMods - 1 do
		local mName = unit:GetModifierName(i) or ""
		local rem = unit:GetModifierRemainingDuration(i) or 0
		if rem > 0 then
			if string.find(mName, "stun") or string.find(mName, "hex") or string.find(mName, "sheep")
			or string.find(mName, "voodoo") or string.find(mName, "shackle") or string.find(mName, "bash")
			or string.find(mName, "black_hole") or string.find(mName, "chronosphere") or string.find(mName, "fiends_grip")
			or string.find(mName, "ravage") or string.find(mName, "dismember") or string.find(mName, "nightmare")
			or string.find(mName, "sleep") or string.find(mName, "cyclone") or string.find(mName, "eul")
			or string.find(mName, "reverse_polarity") or string.find(mName, "primal_roar") or string.find(mName, "winters_curse") then
				if rem > remDisable then remDisable = rem end
			elseif string.find(mName, "silence") or string.find(mName, "orchid") or string.find(mName, "bloodthorn")
			or string.find(mName, "doom") or string.find(mName, "static_storm") or string.find(mName, "smoke_screen")
			or string.find(mName, "gust") or string.find(mName, "last_word") then
				if rem > remSilence then remSilence = rem end
			elseif string.find(mName, "disarm") or string.find(mName, "halberd") or string.find(mName, "deafening_blast") then
				if rem > remDisarm then remDisarm = rem end
			end
		end
	end
	if remDisable <= 0 and (unit:IsStunned() or unit:IsHexed() or unit:IsNightmared()) then
		remDisable = 1.2
	end
	if remSilence <= 0 and unit:IsSilenced() then
		remSilence = 1.2
	end
	if remDisarm <= 0 and unit:IsDisarmed() then
		remDisarm = 1.2
	end

	if remDisable >= 1.0 then return 0.0 end
	local mul = (remDisable > 0) and (1.0 - remDisable) or 1.0

	local dmg = (unit.GetAttackDamage and unit:GetAttackDamage()) or 70
	local lvl = (unit.GetLevel and unit:GetLevel()) or 1
	local isCaster = (unit.GetPrimaryAttribute and unit:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT) or (dmg < 85 + lvl * 4.5)
	if remSilence > 0 then
		local silF = math.min(1.0, remSilence)
		local silFloor = isCaster and 0.20 or 0.62
		mul = mul * (1.0 - silF * (1.0 - silFloor))
	end
	if remDisarm > 0 and not isCaster then
		local disF = math.min(1.0, remDisarm)
		mul = mul * (1.0 - disF * 0.65)
	end
	return mul
end

function S.ComputeHeroPower(nw, level, hpPct)
	local nwScore = math.max(0, nw or 0) + 1500
	local lvFactor = 0.70 + 0.04 * math.max(1, math.min(30, level or 1))
	local hpFactor = ClampNum(0.25 + 0.75 * (hpPct or 1.0), 0.25, 1.0)
	return nwScore * lvFactor * hpFactor
end

local function ApplyNumbersMultiplier(basePower, myCount, oppCount)
	if myCount > oppCount and oppCount >= 1 then
		-- Outnumbering enables chain-CC / focus-fire (+22% per extra hero, up to +66%)
		local diff = math.min(myCount - oppCount, 3)
		return basePower * (1.0 + 0.22 * diff)
	end
	return basePower
end

function S.EvaluateAreaFight(loc, radius, extraAllyBot)
	S.UpdateTracker()
	if loc == nil then
		return { allyPower = 0, enemyPower = 0, ratio = 1.0, allyCount = 0, enemyCount = 0, winnable = true, suicide = false }
	end
	local r = radius or 1500
	local allyBase = 0
	local enemyBase = 0
	local allyCount = 0
	local enemyCount = 0
	local extraPid = (extraAllyBot ~= nil and not extraAllyBot:IsNull()) and extraAllyBot:GetPlayerID() or nil
	local countedExtra = false

	for pid, ally in pairs(State.allies) do
		if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= r then
			local ccMul = S.GetUnitDisablePowerMultiplier(ally.unit)
			allyBase = allyBase + S.ComputeHeroPower(ally.nw, ally.level, ally.hp) * ccMul
			allyCount = allyCount + 1
			if pid == extraPid then countedExtra = true end
		end
	end
	if extraPid ~= nil and not countedExtra then
		local extra = State.allies[extraPid]
		if extra ~= nil and extra.alive then
			local ccMul = S.GetUnitDisablePowerMultiplier(extra.unit)
			allyBase = allyBase + S.ComputeHeroPower(extra.nw, extra.level, extra.hp) * ccMul
			allyCount = allyCount + 1
		end
	end

	for _, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 5.0 then
			if J.GetDistance(enemy.lastLoc, loc) <= r then
				local ccMul = S.GetUnitDisablePowerMultiplier(enemy.unit)
				enemyBase = enemyBase + S.ComputeHeroPower(enemy.nw, enemy.level, enemy.hp) * ccMul
				enemyCount = enemyCount + 1
			end
		end
	end

	local allyPower = ApplyNumbersMultiplier(allyBase, allyCount, enemyCount)
	local enemyPower = ApplyNumbersMultiplier(enemyBase, enemyCount, allyCount)

	-- Add nearby tower defensive combat value
	local myTeam = GetTeam()
	local enemyTeam = GetOpposingTeam()
	for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
		local slots = LANE_TOWER_SLOTS[lane]
		for tier = 1, 3 do
			local twA = GetTower(myTeam, slots[tier])
			if twA ~= nil and J.GetDistance(twA:GetLocation(), loc) <= 900 then
				allyPower = allyPower + (tier == 1 and 2500 or (tier == 2 and 5500 or 9000))
			end
			local twE = GetTower(enemyTeam, slots[tier])
			if twE ~= nil and J.GetDistance(twE:GetLocation(), loc) <= 900 then
				enemyPower = enemyPower + (tier == 1 and 2500 or (tier == 2 and 5500 or 9000))
			end
		end
	end

	local ratio = (enemyPower <= 1) and 9.99 or (allyPower / enemyPower)
	return {
		allyPower = math.floor(allyPower),
		enemyPower = math.floor(enemyPower),
		ratio = ratio,
		allyCount = allyCount,
		enemyCount = enemyCount,
		winnable = (enemyCount == 0) or (ratio >= 0.85),
		suicide = (enemyCount > 0) and (ratio < 0.68),
	}
end

function S.EvaluateLocalFight(bot, radius)
	if bot == nil or bot:IsNull() then
		return { allyPower = 0, enemyPower = 0, ratio = 1.0, allyCount = 0, enemyCount = 0, winnable = true, suicide = false }
	end
	return S.EvaluateAreaFight(bot:GetLocation(), radius or 1400, bot)
end

function S.EvaluateTeamCombatPower()
	S.UpdateTracker()
	local allyBase = 0
	local enemyBase = 0
	local aliveAllies = 0
	local aliveEnemies = 0

	for _, ally in pairs(State.allies) do
		if ally.alive then
			allyBase = allyBase + S.ComputeHeroPower(ally.nw, ally.level, math.max(0.5, ally.hp))
			aliveAllies = aliveAllies + 1
		elseif ally.hasBoT and ally.reviveTime < 10.0 then
			local w = (10.0 - ally.reviveTime) / 10.0
			allyBase = allyBase + S.ComputeHeroPower(ally.nw, ally.level, 1.0) * w
		end
	end
	for _, enemy in pairs(State.enemies) do
		if enemy.alive then
			enemyBase = enemyBase + S.ComputeHeroPower(enemy.nw, enemy.level, math.max(0.6, enemy.hp))
			aliveEnemies = aliveEnemies + 1
		elseif enemy.reviveTime < 15.0 then
			local w = (15.0 - enemy.reviveTime) / 15.0
			enemyBase = enemyBase + S.ComputeHeroPower(enemy.nw, enemy.level, 1.0) * w
		end
	end

	local allyPower = ApplyNumbersMultiplier(allyBase, aliveAllies, aliveEnemies)
	local enemyPower = ApplyNumbersMultiplier(enemyBase, aliveEnemies, aliveAllies)
	local ratio = (enemyPower <= 1) and 9.99 or (allyPower / enemyPower)

	return {
		allyPower = math.floor(allyPower),
		enemyPower = math.floor(enemyPower),
		ratio = ratio,
		aliveAllies = aliveAllies,
		aliveEnemies = aliveEnemies,
	}
end

-- ============================================================================
-- 3. Lane Tier, Razed-Lane Check & Push Timeline (14m T1 / 20m T2; Turbo 10m/14m)
-- ============================================================================
function S.GetLaneTier(lane)
	local enemyTeam = GetOpposingTeam()
	local tSlots = LANE_TOWER_SLOTS[lane] or LANE_TOWER_SLOTS[LANE_MID]
	local rSlots = LANE_RAX_SLOTS[lane] or LANE_RAX_SLOTS[LANE_MID]
	if GetTower(enemyTeam, tSlots[1]) ~= nil then return 1 end
	if GetTower(enemyTeam, tSlots[2]) ~= nil then return 2 end
	if GetTower(enemyTeam, tSlots[3]) ~= nil
	or GetBarracks(enemyTeam, rSlots[1]) ~= nil
	or GetBarracks(enemyTeam, rSlots[2]) ~= nil then
		return 3
	end
	return 4
end

function S.IsLaneRazed(lane)
	return S.GetLaneTier(lane) >= 4
end

function S.AreAllLanesRazed()
	return S.IsLaneRazed(LANE_TOP) and S.IsLaneRazed(LANE_MID) and S.IsLaneRazed(LANE_BOT)
end

-- Dynamic safe lane farming boundary anchored to our furthest standing allied tower on `lane`.
-- Example: if Radiant Bot T1 fell, safe lane farming stops ~1450u past Bot T2 (~40% of lane),
-- NOT at half-map — regardless of whether ahead or behind. Allied jungle remains safe in fog.
function S.IsLaneLocationSafeToFarm(lane, loc)
	if loc == nil then return false end
	S.UpdateTracker()
	local myTeam = GetTeam()
	local ourAncient = GetAncient(myTeam)
	if ourAncient == nil then return true end
	local ourAncLoc = ourAncient:GetLocation()

	-- Map-awareness override: if >=4 enemies are dead OR visibly showing far away (>=4500u), lane is safe
	local safeEnemies = 0
	for _, enemy in pairs(State.enemies) do
		if not enemy.alive then
			safeEnemies = safeEnemies + 1
		elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 6.5 then
			if J.GetDistance(enemy.lastLoc, loc) >= 4500 then
				safeEnemies = safeEnemies + 1
			end
		end
	end
	if safeEnemies >= 4 then
		return true
	end

	local tSlots = LANE_TOWER_SLOTS[lane] or LANE_TOWER_SLOTS[LANE_MID]
	local anchorLoc = ourAncLoc
	local safeBeyond = 2600
	local t1 = GetTower(myTeam, tSlots[1])
	local t2 = GetTower(myTeam, tSlots[2])
	local t3 = GetTower(myTeam, tSlots[3])

	if t1 ~= nil and t1:IsAlive() then
		anchorLoc = t1:GetLocation()
		safeBeyond = 1350 -- up to river / half-map while T1 stands
	elseif t2 ~= nil and t2:IsAlive() then
		anchorLoc = t2:GetLocation()
		safeBeyond = 1450 -- T1 fell -> safe lane line shrinks back to ~40% of lane
	elseif t3 ~= nil and t3:IsAlive() then
		anchorLoc = t3:GetLocation()
		safeBeyond = 1250 -- T1 & T2 fell -> safe only just outside HG ramp
	end

	local anchorDist = J.GetDistance(anchorLoc, ourAncLoc)
	local locDist = J.GetDistance(loc, ourAncLoc)
	local distToAnchor = J.GetDistance(loc, anchorLoc)
	return (locDist <= anchorDist + safeBeyond) and (distToAnchor <= safeBeyond + 1100)
end

-- Exact Dota 2 tower-tanking rule: returns true if it is safe for `bot` to attack `tower`
-- without drawing tower aggro:
--   1. The tower's CURRENT live attack target is another alive allied unit (any creep/summon >50 HP,
--      or another allied hero >25% HP — e.g. a tanky core/human player already tanking the tower!).
--   2. OR at least 1 alive allied melee/flagbearer/melee-summon creep (>50 HP) is under the tower
--      (<= 740u) either right at the tower melee ring (<= 420u) or closer/alongside `bot` (<= botDist + 90u).
--   3. OR allied lane creeps (>50 HP) are inside tower range closer than `bot` (>=1 for ranged bots, >=2 for melee).
function S.HasAlliedMeleeCreepTankingTower(bot, tower)
	if bot == nil or bot:IsNull() or tower == nil or tower:IsNull() or not tower:IsAlive() then
		return false
	end
	local ourTeam = bot:GetTeam()

	-- 1) Live tower aggro lock: Dota 2 towers will NOT switch aggro while their current target lives
	--    (unless `bot` right-clicks an enemy hero).
	local twTarget = tower:GetAttackTarget()
	if twTarget ~= nil and not twTarget:IsNull() and twTarget:IsAlive() and twTarget ~= bot and twTarget:GetTeam() == ourTeam then
		if twTarget:IsHero() then
			if J.GetHP(twTarget) > 0.25 then
				return true
			end
		elseif twTarget:GetHealth() > 50 then
			return true
		end
	end

	-- 2) Creep/summon tanking envelope under tower (<= 740u)
	local botDistToTower = GetUnitToUnitDistance(bot, tower)
	local botAttackRange = (bot:GetAttackRange() or 150) + (bot:GetBoundingRadius() or 24)
	local isRangedBot = botAttackRange > 320
	local closerLaneCreeps = 0

	local creeps = GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}
	for _, c in pairs(creeps) do
		if c ~= nil and not c:IsNull() and c:IsAlive() and c:GetHealth() > 50 then
			local cDist = GetUnitToUnitDistance(c, tower)
			if cDist <= 740 then
				local name = c:GetUnitName() or ""
				local isMeleeCreep = string.find(name, "melee") ~= nil
					or (not string.find(name, "ranged") and not string.find(name, "siege") and (c:GetAttackRange() or 100) <= 220)
				if isMeleeCreep then
					-- Tower collision radius is 144u -> melee creep hitting tower sits at ~260-380u.
					-- Allow <= 420u (actively at tower ring) OR closer/alongside bot (<= botDist + 90u)!
					if cDist <= 420 or cDist <= botDistToTower + 90 then
						return true
					end
				end
				if cDist < botDistToTower + 40 then
					closerLaneCreeps = closerLaneCreeps + 1
				end
			end
		end
	end

	if (isRangedBot and closerLaneCreeps >= 1) or closerLaneCreeps >= 2 then
		return true
	end

	-- 3) Cross-lane HG siege hero tank: when backdoor protection is OFF on an enemy base/HG tower
	--    and another allied hero tank (highest-HP / Heart / Human) is stepping up inside tower range,
	--    allow teammates behind them to help focus the tower instead of stalling outside range!
	local enemyAnc = GetAncient(GetOpposingTeam())
	local isBaseTower = enemyAnc ~= nil and GetUnitToUnitDistance(tower, enemyAnc) <= 3400
	if isBaseTower
	and not tower:HasModifier('modifier_backdoor_protection_active')
	and not tower:HasModifier('modifier_backdoor_protection_in_base')
	and not tower:HasModifier('modifier_fountain_glyph')
	and not S.ShouldDisbandLowHPPush(bot) then
		for i = 1, 5 do
			local ally = GetTeamMember(i)
			if ally ~= nil and not ally:IsNull() and ally ~= bot and ally:IsAlive() and not ally:IsIllusion() then
				local aDist = GetUnitToUnitDistance(ally, tower)
				if aDist <= 780 and (aDist <= botDistToTower + 60 or aDist <= 550) then
					if J.GetHP(ally) >= 0.40 and (J.HasItem(ally, 'item_heart') or (not ally:IsBot()) or ally:GetHealth() >= (bot:GetHealth() or 0)) then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Count alive allied lane creeps near `loc` (used to enforce ">=3 creeps = valid creep wave"
-- and ">=1 creep = backdoor protection disabled").
function S.CountAlliedWaveCreepsNear(loc, radius)
	if loc == nil then return 0 end
	local r = radius or 1400
	local count = 0
	for _, c in pairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS) or {}) do
		if c ~= nil and not c:IsNull() and c:IsAlive() then
			local name = c:GetUnitName() or ""
			if (string.find(name, "creep") or string.find(name, "siege"))
			and not string.find(name, "neutral")
			and GetUnitToLocationDistance(c, loc) <= r then
				count = count + 1
			end
		end
	end
	return count
end

-- Shared Siege Tank / Heart of Tarrasque rule (mirrors Roshan highest-HP tanking):
--   * Never overrides team-wide low-HP enemy-respawn disband (`S.ShouldDisbandLowHPPush`).
--   * Holding Heart of Tarrasque (`item_heart`) at >=35% HP -> can stay & tank without retreating.
--   * During an active grouped push/siege (>=2 allies nearby), the ally with the highest raw
--     current HP (>=35% HP, >=550 raw HP) tanks steadily without peeling off!
function S.IsSiegeTankOrHeartHolder(bot, refLoc, tower)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return false, "invalid" end
	if S.ShouldDisbandLowHPPush(bot) then return false, "team_disband" end

	local curHp = J.GetHP(bot)
	if curHp < 0.35 then return false, "low_hp" end

	if J.HasItem(bot, 'item_heart') then
		return true, "heart"
	end

	local rawHp = bot:GetHealth() or 0
	if rawHp < 550 then return false, "low_raw_hp" end

	local anchor = refLoc or (tower ~= nil and not tower:IsNull() and tower:GetLocation()) or bot:GetLocation()
	if anchor == nil then return false, "no_anchor" end

	local inPushContext = J.IsPushing(bot)
		or (State.pushCampaign ~= nil and State.pushCampaign.active == true)
		or (tower ~= nil and not tower:IsNull())
	if not inPushContext then
		return false, "not_pushing"
	end

	local nearbyPushingAllies = 0
	local maxRawHp = rawHp
	for i = 1, 5 do
		local ally = GetTeamMember(i)
		if ally ~= nil and not ally:IsNull() and ally:IsAlive() and not ally:IsIllusion() then
			if GetUnitToLocationDistance(ally, anchor) <= 1600 then
				nearbyPushingAllies = nearbyPushingAllies + 1
				local aHp = ally:GetHealth() or 0
				if aHp > maxRawHp then
					maxRawHp = aHp
				end
			end
		end
	end

	if nearbyPushingAllies >= 2 and (rawHp + 40) >= maxRawHp then
		return true, "highest_hp"
	end
	return false, "not_highest"
end

-- Late-mid / late-game & cross-lane HG tower-tanking rule:
--   1. Always respect Backdoor Protection, Glyph, Invulnerable, and team-wide enemy-respawn disband.
--   2. Allow both normal wave-creep sieges AND cross-lane HG rotations (where creeps on another razed
--      lane keep enemy base backdoor protection OFF even with 0 creeps on the current lane!).
--   3. Heart of Tarrasque holder (>=35% HP) OR highest-current-HP grouped siege ally (>=35% HP,
--      >=550 HP) OR >=20m (Turbo 10m) low-loss armor/regen (<2%/s, >50% HP) tanks steadily without flinching!
function S.CanTankTowerDamage(bot, tower)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
	if tower == nil or tower:IsNull() or not tower:IsAlive() then return false end
	if S.ShouldDisbandLowHPPush(bot) then return false end

	-- If backdoor protection / glyph / invulnerability is active -> never tank!
	if tower:HasModifier('modifier_backdoor_protection_active')
	or tower:HasModifier('modifier_fountain_glyph')
	or tower:HasModifier('modifier_invulnerable') then
		return false
	end

	local now = DotaTime()
	local turbo = IsTurbo()
	local curHp = J.GetHP(bot)
	local towerLoc = tower:GetLocation()
	local hasWaveCreeps = S.CountAlliedWaveCreepsNear(towerLoc, 1100) >= 1

	local enemyAnc = GetAncient(GetOpposingTeam())
	local enemyAncLoc = enemyAnc and enemyAnc:GetLocation() or nil
	local isBaseOrHGTower = (enemyAncLoc ~= nil) and (J.GetDistance(towerLoc, enemyAncLoc) <= 3400)
	local isCrossLaneHGSiege = isBaseOrHGTower
		and not tower:HasModifier('modifier_backdoor_protection_in_base')
		and ((#J.GetAlliesNearLoc(towerLoc, 1600) >= 2) or (enemyAncLoc ~= nil and #J.GetAlliesNearLoc(enemyAncLoc, 3400) >= 2))

	if not hasWaveCreeps and not isCrossLaneHGSiege then
		return false
	end

	-- Rule 1: Heart of Tarrasque holder does not retreat from tower damage (>=35% HP)
	if J.HasItem(bot, 'item_heart') and curHp >= 0.35 then
		return true
	end

	-- Rule 2: Highest-current-HP ally in a grouped siege / cross-lane HG rotation tanks steadily
	local siegeTankMinTime = turbo and (9 * 60) or (15 * 60)
	if (now >= siegeTankMinTime or isCrossLaneHGSiege) and S.IsSiegeTankOrHeartHolder(bot, towerLoc, tower) then
		return true
	end

	-- Rule 3: Late-mid / late-game low-loss tanking (<2% max HP/s, >50% HP)
	local minTime = turbo and (10 * 60) or (20 * 60)
	if now < minTime or curHp <= 0.50 then
		return false
	end

	-- Keep HP history up to date to this tick
	local pid = bot:GetPlayerID()
	RecordBotHpSample(pid, curHp, now)
	local hist = pid ~= nil and State.hpSamples[pid] or nil

	local prevSample = nil
	if hist ~= nil then
		local bestErr = 999
		for i = 1, #hist do
			local dt = now - hist[i].t
			if dt >= 0.65 and dt <= 1.85 then
				local err = math.abs(dt - 1.0)
				if err < bestErr then
					bestErr = err
					prevSample = hist[i]
				end
			end
		end
	end

	local lossPerSec = nil
	if prevSample ~= nil then
		local dt = math.max(0.5, now - prevSample.t)
		lossPerSec = (prevSample.hp - curHp) / dt
	else
		-- First <0.65s under tower before 1s sample exists: estimate net tower DPS vs regen
		local maxHp = math.max(1, bot:GetMaxHealth() or 1000)
		local rawDps = (tower:GetAttackDamage() or 150) * (tower:GetAttackSpeed() or 1.0)
		local actualDps = bot:GetActualIncomingDamage(rawDps, DAMAGE_TYPE_PHYSICAL)
		lossPerSec = (actualDps - (bot:GetHealthRegen() or 0)) / maxHp
	end

	return lossPerSec < 0.02
end

function S.GetPushTimelineState()
	local now = DotaTime()
	local turbo = IsTurbo()
	local t1Deadline = turbo and (7.5 * 60) or (14 * 60)
	local t2Deadline = turbo and (11.5 * 60) or (20 * 60)
	local enemyTeam = GetOpposingTeam()

	local t1Standing = {
		[LANE_TOP] = GetTower(enemyTeam, TOWER_TOP_1) ~= nil,
		[LANE_MID] = GetTower(enemyTeam, TOWER_MID_1) ~= nil,
		[LANE_BOT] = GetTower(enemyTeam, TOWER_BOT_1) ~= nil,
	}
	local t2Standing = {
		[LANE_TOP] = GetTower(enemyTeam, TOWER_TOP_2) ~= nil,
		[LANE_MID] = GetTower(enemyTeam, TOWER_MID_2) ~= nil,
		[LANE_BOT] = GetTower(enemyTeam, TOWER_BOT_2) ~= nil,
	}

	local anyT1 = t1Standing[LANE_TOP] or t1Standing[LANE_MID] or t1Standing[LANE_BOT]
	local anyT2 = t2Standing[LANE_TOP] or t2Standing[LANE_MID] or t2Standing[LANE_BOT]

	return {
		isTurbo = turbo,
		t1Deadline = t1Deadline,
		t2Deadline = t2Deadline,
		t1Standing = t1Standing,
		t2Standing = t2Standing,
		anyT1 = anyT1,
		anyT2 = anyT2,
		pushT1Now = (now >= t1Deadline) and anyT1,
		pushT2Now = (now >= t2Deadline) and anyT2,
	}
end

-- ============================================================================
-- 4. High-Ground Economic Gate & Sticky Team Push Campaign (with Hysteresis!)
-- ============================================================================
function S.EvaluateHighGroundPush()
	local now = DotaTime()
	if State.hgCache ~= nil and (now - State.lastHGUpdate) < 0.5 then
		return State.hgCache
	end
	State.lastHGUpdate = now
	S.UpdateTracker()

	local a = 0
	local b = 0
	local aliveAllies = 0
	local aliveEnemies = 0

	for _, ally in pairs(State.allies) do
		if ally.alive then
			a = a + ally.nw
			aliveAllies = aliveAllies + 1
		elseif ally.hasBoT and ally.reviveTime < 10.0 then
			-- Dead ally with Boots of Travel reviving in <10s can TP directly onto creeps
			a = a + ally.nw * ((10.0 - ally.reviveTime) / 10.0)
		end
	end

	for _, enemy in pairs(State.enemies) do
		if enemy.alive then
			b = b + enemy.nw
			aliveEnemies = aliveEnemies + 1
		elseif enemy.reviveTime < 15.0 then
			-- Dead enemy reviving in <15s spawns inside base to defend HG
			b = b + enemy.nw * ((15.0 - enemy.reviveTime) / 15.0)
		end
	end

	local lead = a - b
	-- Numbers-advantage bonus: outnumbering by 2+ heroes enables chain-CC kills even at smaller NW lead
	local numbersMargin = (aliveAllies >= aliveEnemies + 2) and 3000 or 0
	local allowed = (lead + numbersMargin > 5000) or (b == 0 and aliveAllies >= 2)

	State.hgCache = {
		allowed = allowed,
		allyPower = math.floor(a),
		enemyPower = math.floor(b),
		lead = math.floor(lead),
		aliveAllies = aliveAllies,
		aliveEnemies = aliveEnemies,
	}
	return State.hgCache
end

local function GetLaneObjectiveBuilding(lane, tier)
	local enemyTeam = GetOpposingTeam()
	if tier <= 3 then
		local tSlots = LANE_TOWER_SLOTS[lane] or LANE_TOWER_SLOTS[LANE_MID]
		local tw = GetTower(enemyTeam, tSlots[tier])
		if tw ~= nil then return tw end
		if tier == 3 then
			local rSlots = LANE_RAX_SLOTS[lane] or LANE_RAX_SLOTS[LANE_MID]
			local rm = GetBarracks(enemyTeam, rSlots[1])
			if rm ~= nil then return rm end
			local rr = GetBarracks(enemyTeam, rSlots[2])
			if rr ~= nil then return rr end
		end
	end
	return GetAncient(enemyTeam)
end

local function GetLaneObjectiveLocation(lane, tier)
	local b = GetLaneObjectiveBuilding(lane, tier)
	if b ~= nil then return b:GetLocation() end
	return GetLaneFrontLocation(GetTeam(), lane, 0)
end

-- Check if our pushing squad is battered/low-HP after a fight AND enemy high-value cores
-- are about to respawn (or already back at full HP). Even with a net worth lead, fighting
-- full-HP respawned cores on low HP is a bad trade — disband & reset cleanly!
local function EvaluateEnemyRespawnDisband(lane, tier, now)
	local allRazed = S.AreAllLanesRazed()
	local enemyTeam = GetOpposingTeam()
	local enemyAncient = GetAncient(enemyTeam)
	if allRazed and enemyAncient ~= nil and enemyAncient:CanBeSeen() and enemyAncient:GetMaxHealth() > 0 then
		if enemyAncient:GetHealth() / enemyAncient:GetMaxHealth() < 0.25 then
			return false
		end
	end

	-- 1. Identify enemy high-value targets (top 2 NW + any 3rd enemy >= 72% of top NW)
	local sortedEnemies = {}
	local aliveEnemies = 0
	for _, enemy in pairs(State.enemies) do
		sortedEnemies[#sortedEnemies + 1] = enemy
		if enemy.alive then
			aliveEnemies = aliveEnemies + 1
		end
	end
	table.sort(sortedEnemies, function(a, b)
		local nwa = a.nw or 0
		local nwb = b.nw or 0
		if nwa ~= nwb then return nwa > nwb end
		return (a.level or 1) > (b.level or 1)
	end)
	if #sortedEnemies == 0 then return false end

	local turbo = IsTurbo()
	local warnWindow = (tier >= 3) and (turbo and 9.0 or 12.0)
		or ((tier == 2) and (turbo and 8.0 or 10.0) or (turbo and 6.0 or 8.0))

	local topNW = sortedEnemies[1].nw or 0
	local aliveHV = 0
	local imminentHV = 0
	local minHVRevive = math.huge
	for i = 1, #sortedEnemies do
		local e = sortedEnemies[i]
		local isHV = (i <= 2) or (i == 3 and topNW > 0 and (e.nw or 0) >= topNW * 0.72)
		if isHV then
			if e.alive then
				aliveHV = aliveHV + 1
			else
				local rev = e.reviveTime or 999
				if rev < minHVRevive then minHVRevive = rev end
				if rev <= warnWindow then
					imminentHV = imminentHV + 1
				end
			end
		end
	end

	local imminentTotal = 0
	for _, e in pairs(sortedEnemies) do
		if (not e.alive) and (e.reviveTime or 999) <= warnWindow then
			imminentTotal = imminentTotal + 1
		end
	end

	-- While enemy high-value targets are dead with plenty of time left, pushing is pressure-free -> KEEP PUSHING!
	local enemyThreatImminent = (imminentHV >= 1 and (aliveEnemies + imminentTotal) >= 2)
	local enemyThreatAlive = (aliveHV >= 1 and aliveEnemies >= 2)
	if not enemyThreatImminent and not enemyThreatAlive then
		return false
	end

	-- 2. Measure our pushing squad's health near the objective (fallback to all alive allies)
	local objLoc = GetLaneObjectiveLocation(lane, tier)
	local nearCount, nearHP, nearLow, nearHealthy = 0, 0, 0, 0
	local allCount, allHP, allLow, allHealthy = 0, 0, 0, 0
	for _, ally in pairs(State.allies) do
		if ally.alive then
			local hp = ally.hp or 1.0
			allCount = allCount + 1
			allHP = allHP + hp
			if hp < 0.48 then allLow = allLow + 1 end
			if hp >= 0.65 then allHealthy = allHealthy + 1 end
			if objLoc ~= nil and ally.loc ~= nil and J.GetDistance(ally.loc, objLoc) <= 2800 then
				nearCount = nearCount + 1
				nearHP = nearHP + hp
				if hp < 0.48 then nearLow = nearLow + 1 end
				if hp >= 0.65 then nearHealthy = nearHealthy + 1 end
			end
		end
	end

	local squadCount = (nearCount >= 2) and nearCount or allCount
	local squadAvgHP = (nearCount >= 2) and (nearHP / nearCount) or (allCount > 0 and (allHP / allCount) or 1.0)
	local squadLow = (nearCount >= 2) and nearLow or allLow
	local squadHealthy = (nearCount >= 2) and nearHealthy or allHealthy
	if squadCount == 0 then return false end

	local batteredSquad = (squadHealthy <= 1)
		and ((squadAvgHP < 0.52) or (squadAvgHP < 0.58 and squadLow >= math.max(2, math.ceil(squadCount * 0.6))))
	if not batteredSquad then
		return false
	end

	-- Allow 3-4s to finish a nearly-dead building (<16% HP) if no HV enemy is alive yet and respawn > 4s away
	local objBuilding = GetLaneObjectiveBuilding(lane, tier)
	if objBuilding ~= nil and objBuilding:CanBeSeen() and objBuilding:GetMaxHealth() > 0 then
		if (objBuilding:GetHealth() / objBuilding:GetMaxHealth()) < 0.16 and aliveHV == 0 and minHVRevive > 4.0 then
			return false
		end
	end

	if enemyThreatImminent then
		return true
	end
	-- Enemy high-value core already up with teammates while our pushing squad is critically battered (<45% avg HP)
	if enemyThreatAlive and squadAvgHP < 0.45 then
		return true
	end
	return false
end

function S.ShouldDisbandLowHPPush(bot)
	return DotaTime() < (State.lowHPDisbandUntil or -100)
end

local function AnnouncePushCampaign(bot, lane, tier, allRazed, isCounterPush)
	if bot == nil then return end
	local laneName = GetLaneDisplayName(lane)
	local pingLoc = GetLaneObjectiveLocation(lane, tier)
	local msg = nil
	local key = nil

	if allRazed or tier >= 4 then
		msg = Localization.Get('say_push_end')
		key = 'push_campaign_end'
	elseif tier == 3 then
		local fmt = Localization.Get('say_push_highground')
		if fmt then msg = string.format(fmt, laneName) end
		key = 'push_campaign_hg_' .. tostring(lane)
	elseif isCounterPush then
		local fmt = Localization.Get('say_counter_push')
		if fmt then msg = string.format(fmt, laneName, tier) end
		key = 'push_campaign_counter_' .. tostring(lane) .. '_' .. tostring(tier)
	else
		local fmt = Localization.Get('say_push_outer')
		if fmt then msg = string.format(fmt, laneName, tier) end
		key = 'push_campaign_outer_' .. tostring(lane) .. '_' .. tostring(tier)
	end

	if msg and SendTeamChatOnce(bot, key, msg, 30) then
		if pingLoc ~= nil then
			pcall(bot.ActionImmediate_Ping, bot, pingLoc.x, pingLoc.y, true)
		end
	end
end

function S.GetActivePushCampaign()
	return State.pushCampaign
end

-- Infer what an allied human player is currently doing (mode + lane + whether deviating from `obj`)
-- using live position, 1.5~3s movement vector toward objective, and nearby objectives/towers.
local function InferHumanIntent(obj, now)
	local myTeam = GetTeam()
	local fountain = J.GetTeamFountain()
	local roshLoc = J.GetCurrentRoshanLocation()
	local humanMode = "none"
	local humanLane = nil
	local humanDeviating = false

	for pid, ally in pairs(State.allies) do
		if ally.isHuman then
			if not ally.alive or ally.loc == nil then
				humanMode = "dead"
				State.humanTrack[pid] = nil
				break
			end
			local hLoc = ally.loc
			local tr = State.humanTrack[pid]
			if tr == nil then
				tr = { prevLoc = hLoc, prevTime = now }
				State.humanTrack[pid] = tr
			end
			local prevLoc = tr.prevLoc
			if (now - tr.prevTime) >= 2.0 then
				tr.prevLoc = hLoc
				tr.prevTime = now
			end

			if fountain ~= nil and J.GetDistance(hLoc, fountain) <= 1500 then
				humanMode = "fountain"
				humanDeviating = false
				break
			end

			-- Classify human's likely current activity
			if roshLoc ~= nil and J.GetDistance(hLoc, roshLoc) <= 2400 then
				humanMode = "roshan"
			elseif J.GetDistance(hLoc, TORMENTOR_DAY_LOC) <= 2400 or J.GetDistance(hLoc, TORMENTOR_NIGHT_LOC) <= 2400 then
				humanMode = "tormentor"
			else
				-- Check if human is defending a threatened allied tower
				local defendLane = nil
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					local slots = LANE_TOWER_SLOTS[ln]
					for _, sl in ipairs(slots) do
						local tw = GetTower(myTeam, sl)
						if tw ~= nil and tw:IsAlive() and J.GetDistance(hLoc, tw:GetLocation()) <= 2200
						and J.Utils.CountEnemyHeroesNear(tw:GetLocation(), 1800) >= 1 then
							defendLane = ln
							break
						end
					end
					if defendLane ~= nil then break end
				end

				if defendLane ~= nil then
					humanMode = "defend"
					humanLane = defendLane
				else
					-- Check if human is actively pushing / pressuring a specific lane front or enemy tower
					local bestLane = nil
					local bestDist = 2200
					for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
						local lf = GetLaneFrontLocation(myTeam, ln, 0)
						local lt = S.GetLaneTier(ln)
						local objL = GetLaneObjectiveLocation(ln, lt)
						local dLf = lf and J.GetDistance(hLoc, lf) or 99999
						local dObj = objL and J.GetDistance(hLoc, objL) or 99999
						local dMin = math.min(dLf, dObj)
						if dMin < bestDist then
							bestDist = dMin
							bestLane = ln
						end
					end
					if bestLane ~= nil then
						humanMode = "push"
						humanLane = bestLane
					else
						humanMode = "farm"
					end
				end
			end

			-- Evaluate whether human is aligned with or deviating from the current team objective
			if obj ~= nil and obj.active and obj.loc ~= nil then
				local distNow = J.GetDistance(hLoc, obj.loc)
				local movingToObj = (prevLoc ~= nil) and ((J.GetDistance(prevLoc, obj.loc) - distNow) >= 220)
				local aligned = (distNow <= 2800)
					or movingToObj
					or (obj.type == "push" and humanMode == "push" and humanLane == obj.lane)
					or (obj.type == "roshan" and humanMode == "roshan")
					or (obj.type == "tormentor" and humanMode == "tormentor")
					or (obj.type == "defend" and humanMode == "defend")
				humanDeviating = not aligned
			end
			break
		end
	end

	return humanMode, humanLane, humanDeviating
end

-- Mid-game unified Team Objective (active from 12:00 / Turbo 8:00 onward):
-- Gives all 5 team members ONE coherent objective so bots never split-push multiple lanes!
-- Mid-game unified Team Objective (active from 12:00 / Turbo 8:00 onward):
-- Splits clearly into TWO postures so team goals stay sticky & cohesive:
--   * "offensive" (ahead): press advantage (push tower / HG / Roshan / Tormentor) as 5 — ZERO bots split off to jungle!
--   * "defensive" (behind): defend towers, 3-2 gank squad (Pos 3/4/5 hunt lane/enemy jungle while carries farm),
--     or 4-1 / 5-0 counter-push onto an unguarded opposite lane.
function S.GetTeamObjective()
	S.UpdateTracker()
	local now = DotaTime()
	if State.teamObjectiveCache ~= nil and (now - State.lastTeamObjEval) < 0.45 then
		return State.teamObjectiveCache
	end
	State.lastTeamObjEval = now

	local midGameStart = IsTurbo() and (8 * 60) or (12 * 60)
	if now < midGameStart then
		State.teamObjectiveCache = {
			active = false,
			posture = "neutral",
			type = "none",
			lane = nil,
			targetTier = 0,
			loc = nil,
			allowDeviator = true,
			humanMode = "laning",
			humanLane = nil,
			humanDeviating = false,
		}
		return State.teamObjectiveCache
	end

	local myTeam = GetTeam()
	local ourAnc = GetAncient(myTeam)
	local totalLead = State.totalAllyNW - State.totalEnemyNW
	local teamPower = S.EvaluateTeamCombatPower()
	local hgEval = S.EvaluateHighGroundPush()
	local deadEnemies = 5 - hgEval.aliveEnemies
	local isOffensive = (totalLead >= 2500) or (teamPower.ratio >= 1.04) or hgEval.allowed or (deadEnemies >= 2 and hgEval.aliveAllies >= 4)
	local posture = isOffensive and "offensive" or "defensive"
	local obj = nil

	-- 1. Base Defense (0 deviators unless manageable-deficit 3-man HG defense is active!)
	if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
	or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2200) >= 1) then
		local ancientDirectThreat = (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 1650) >= 1)
		obj = {
			active = true,
			posture = "defensive",
			type = "defend",
			lane = LANE_MID,
			targetTier = ancientDirectThreat and 4 or 3,
			loc = ourAnc and ourAnc:GetLocation() or J.GetTeamFountain(),
			allowDeviator = (not ancientDirectThreat) and S.IsHighGround3ManActive(),
		}
	-- 2. Tormentor commitment (0 deviators)
	elseif S.GetTormentorLockLevel() ~= "none" then
		local tLoc = State.tormentorLastLiveLoc or J.GetTormentorLocation(myTeam)
		obj = {
			active = true,
			posture = posture,
			type = "tormentor",
			lane = nil,
			targetTier = 0,
			loc = tLoc,
			allowDeviator = false,
		}
	-- 3. Roshan commitment (0 deviators)
	elseif S.IsRoshanCommitted() then
		obj = {
			active = true,
			posture = posture,
			type = "roshan",
			lane = nil,
			targetTier = 0,
			loc = J.GetCurrentRoshanLocation(),
			allowDeviator = false,
		}
	-- 4. Committed Push Campaign:
	--    * Offensive posture OR High Ground (T3+): ALL bots unite (allowDeviator = false — no Pos 1 wandering off to farm!)
	--    * Defensive counter-push (behind 4-1 / 5-0): at most 1 total deviator (Pos 1 if far away and human isn't deviating!)
	elseif State.pushCampaign ~= nil and State.pushCampaign.active then
		local camp = State.pushCampaign
		State.stickyFocusLane = camp.lane
		State.stickyFocusUntil = math.max(State.stickyFocusUntil or -100, now + 20.0)
		obj = {
			active = true,
			posture = camp.isCounterPush and "defensive" or posture,
			type = "push",
			lane = camp.lane,
			targetTier = camp.targetTier,
			loc = GetLaneObjectiveLocation(camp.lane, camp.targetTier),
			allowDeviator = (camp.isCounterPush == true) and (camp.targetTier <= 2),
		}
	-- 5. Active Gank / Space-Push Squad (defensive 3-2 tempo plan or opportunistic hunt)
	elseif State.gankPlan ~= nil and State.gankPlan.targetLoc ~= nil then
		obj = {
			active = true,
			posture = posture,
			type = "gank",
			lane = State.gankPlan.lane,
			targetTier = 0,
			loc = State.gankPlan.targetLoc,
			allowDeviator = true,
		}
	-- 6. Default Mid-Game Unified Focus Lane (STICKY 35s lock so team goal never jitters between lanes!)
	else
		local hModePre, hLanePre = InferHumanIntent(nil, now)
		local focusLane = nil
		local focusTier = 0
		if S.AreAllLanesRazed() then
			focusLane = LANE_MID
			focusTier = 4
		elseif hModePre == "push" and hLanePre ~= nil and not S.IsLaneRazed(hLanePre) then
			focusLane = hLanePre
			focusTier = S.GetLaneTier(hLanePre)
		elseif State.stickyFocusLane ~= nil and now < (State.stickyFocusUntil or -100) and not S.IsLaneRazed(State.stickyFocusLane) then
			focusLane = State.stickyFocusLane
			focusTier = S.GetLaneTier(focusLane)
		else
			local bestScore = -999999
			for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
				if not S.IsLaneRazed(ln) then
					local t = S.GetLaneTier(ln)
					local lf = GetLaneFrontLocation(myTeam, ln, 0)
					local alliesNear = lf and #J.GetAlliesNearLoc(lf, 2400) or 0
					local frontAmt = GetLaneFrontAmount(myTeam, ln, false) or 0
					local score = (5 - t) * 100 + alliesNear * 35 + frontAmt * 40
					if score > bestScore then
						bestScore = score
						focusLane = ln
						focusTier = t
					end
				end
			end
			if focusLane ~= nil then
				State.stickyFocusLane = focusLane
				State.stickyFocusUntil = now + 35.0
			end
		end
		if focusLane ~= nil then
			obj = {
				active = true,
				posture = posture,
				type = "push",
				lane = focusLane,
				targetTier = focusTier,
				loc = GetLaneObjectiveLocation(focusLane, focusTier),
				allowDeviator = (posture == "defensive") and (focusTier <= 2),
			}
		else
			obj = { active = false, posture = posture, type = "none", lane = nil, targetTier = 0, loc = nil, allowDeviator = true }
		end
	end

	local hMode, hLane, hDev = InferHumanIntent(obj, now)
	obj.humanMode = hMode
	obj.humanLane = hLane
	obj.humanDeviating = hDev
	State.teamObjectiveCache = obj
	return obj
end

-- Enforces the mid-game "at most 1 player across the entire 5-man team may deviate from Team Objective" rule:
--   * Offensive posture (ahead), Base Defense, Tormentor, Roshan, HG Push: 0 bots may deviate!
--   * Defensive posture (behind): if an alive human player is already deviating (farming/splitting),
--     human uses the 1 slot -> 0 bots may deviate; otherwise at most 1 sticky Pos 1 carry may farm safely.
function S.CanBotDeviateFromTeamObjective(bot)
	if bot == nil or bot:IsNull() then return false end
	local obj = S.GetTeamObjective()
	if obj == nil or not obj.active then
		return true
	end
	if not obj.allowDeviator then
		return false
	end

	local pid = bot:GetPlayerID()
	-- Manageable-deficit 3-man HG defense: unassigned split-farming carries stay out on safe map!
	if obj.type == "defend" and S.IsHighGround3ManActive() then
		return not S.IsAssignedDefender(bot)
	end

	-- Behind-game split-farm doctrine: when behind and NOT in an active committed team push campaign,
	-- allow BOTH Pos 1 & Pos 2 cores (not assigned to defend/gank) to split-farm separate safe quadrants!
	local behindState = S.GetBehindState()
	local inActivePushCamp = (State.pushCampaign ~= nil and State.pushCampaign.active)
	if behindState.isBehind and not inActivePushCamp and obj.type ~= "defend" then
		local ally = State.allies[pid]
		local myPos = (ally ~= nil and ally.pos) or J.GetPosition(bot)
		if myPos <= 2 and not S.IsAssignedDefender(bot) and not S.IsInGankSquad(bot) then
			return true
		end
	end

	if obj.humanDeviating then
		-- Human player already takes the team's single allowed deviator slot -> ALL 4 bots must stay united!
		State.designatedDeviatorPid = nil
		return false
	end

	local now = DotaTime()
	-- Keep sticky single designated deviator for 12s while alive & still eligible
	if State.designatedDeviatorPid ~= nil and now < State.designatedDeviatorUntil then
		local cur = State.allies[State.designatedDeviatorPid]
		if cur ~= nil and cur.alive and not cur.isHuman then
			return pid == State.designatedDeviatorPid
		end
	end

	-- Pick at most ONE bot (Pos 1 carry needing farm far from objective) to hold the single deviator slot
	local chosenPid = nil
	local behind = S.IsBehindMidGame()
	for aPid, ally in pairs(State.allies) do
		if ally.alive and not ally.isHuman and ally.pos == 1 then
			local farFromObj = (obj.loc == nil or ally.loc == nil) or (J.GetDistance(ally.loc, obj.loc) > 3000)
			if (ally.nw < 18000 or behind) and farFromObj then
				chosenPid = aPid
				break
			end
		end
	end

	State.designatedDeviatorPid = chosenPid
	State.designatedDeviatorUntil = now + 12.0
	return chosenPid ~= nil and pid == chosenPid
end

-- Returns true if `bot` should unite with the active team push campaign.
-- Enforces the mid-game max-1-deviator budget (including inferred human deviation!).
function S.ShouldJoinPushCampaign(bot)
	local camp = State.pushCampaign
	if camp == nil or not camp.active or bot == nil or bot:IsNull() then
		return false
	end
	return not S.CanBotDeviateFromTeamObjective(bot)
end

local function GetAlliedFrontTowerOnLane(team, lane)
	local slots = LANE_TOWER_SLOTS[lane]
	if slots == nil then return nil end
	for i = 1, #slots do
		local tw = GetTower(team, slots[i])
		if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
			return tw
		end
	end
	return nil
end

-- Returns true when >=2 enemies are actively pushing / contesting OUR side of `lane`
-- (near our front allied tower on `lane`, or pushing along `lane` on our half of the map).
-- Prevents behind-team `counter_push` from walking down the EXACT same lane the enemy is pushing
-- (which caused mutual creep-cutting in front of each other's T2 towers at 23:00!).
local function IsEnemyPushingOurLane(lane)
	local myTeam = GetTeam()
	local enemyTeam = GetOpposingTeam()
	local ourAnc = GetAncient(myTeam)
	local enemyAnc = GetAncient(enemyTeam)
	local ourAncLoc = ourAnc and ourAnc:GetLocation() or J.GetTeamFountain()
	local enemyAncLoc = enemyAnc and enemyAnc:GetLocation() or nil
	local ownTower = GetAlliedFrontTowerOnLane(myTeam, lane)
	local ownTowerLoc = ownTower and ownTower:GetLocation() or ourAncLoc
	local enemyLaneFront = GetLaneFrontLocation(enemyTeam, lane, 0)
	local enemyFrontOnOurHalf = (enemyLaneFront ~= nil and enemyAncLoc ~= nil)
		and (J.GetDistance(enemyLaneFront, ourAncLoc) < J.GetDistance(enemyLaneFront, enemyAncLoc) + 900)

	local enemiesOnOurLane = 0
	for _, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and (enemy.lastSeenAgo or 999) <= 10.0 then
			local eLoc = enemy.lastLoc
			local nearOwnTower = (ownTowerLoc ~= nil and J.GetDistance(eLoc, ownTowerLoc) <= 2300)
			local nearEnemyFrontOnOurSide = enemyFrontOnOurHalf and (J.GetDistance(eLoc, enemyLaneFront) <= 1900)
			local onThisLaneOurHalf = false
			if enemyAncLoc ~= nil and GetAmountAlongLane ~= nil then
				local okAmt, lInfo = pcall(GetAmountAlongLane, lane, eLoc)
				if okAmt and lInfo ~= nil and (lInfo.distance or 9999) <= 1350
				and J.GetDistance(eLoc, ourAncLoc) < J.GetDistance(eLoc, enemyAncLoc) + 600 then
					onThisLaneOurHalf = true
				end
			end
			if nearOwnTower or nearEnemyFrontOnOurSide or onThisLaneOurHalf then
				enemiesOnOurLane = enemiesOnOurLane + 1
			end
		end
	end
	return enemiesOnOurLane >= 2, enemiesOnOurLane
end

S.IsEnemyPushingOurLane = IsEnemyPushingOurLane

local function CountAliveAlliesNearLoc(loc, radius)
	if loc == nil then return 0 end
	local count = 0
	for _, ally in pairs(State.allies) do
		if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= radius then
			count = count + 1
		end
	end
	return count
end

local ROSH_KILLER_HEROES = {
	npc_dota_hero_ursa = true,
	npc_dota_hero_templar_assassin = true,
	npc_dota_hero_troll_warlord = true,
	npc_dota_hero_huskar = true,
	npc_dota_hero_lycan = true,
	npc_dota_hero_nevermore = true,
	npc_dota_hero_slardar = true,
	npc_dota_hero_alchemist = true,
	npc_dota_hero_meepo = true,
	npc_dota_hero_lone_druid = true,
}

local function CountAliveOuterTowers(team)
	local n = 0
	for _, sl in ipairs({ TOWER_TOP_1, TOWER_TOP_2, TOWER_MID_1, TOWER_MID_2, TOWER_BOT_1, TOWER_BOT_2 }) do
		if GetTower(team, sl) ~= nil then
			n = n + 1
		end
	end
	return n
end

local function IsEnemyPressingAnyT2OrHGLane()
	local myTeam = GetTeam()
	for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
		local slots = LANE_TOWER_SLOTS[lane]
		local t1 = GetTower(myTeam, slots[1])
		-- Check any lane where T1 has already fallen (enemies pressing T2 or T3!)
		if t1 == nil or t1:IsNull() or not t1:IsAlive() then
			local pushed, cnt = IsEnemyPushingOurLane(lane)
			if pushed and cnt >= 2 then
				return true, lane, cnt
			end
		end
	end
	return false, nil, 0
end

local function IsEnemyThreateningOurHighGround()
	local myTeam = GetTeam()
	if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1 then
		return true
	end
	for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
		local t3 = GetTower(myTeam, LANE_TOWER_SLOTS[lane][3])
		if t3 ~= nil and not t3:IsNull() and t3:IsAlive() then
			if J.Utils.CountEnemyHeroesNear(t3:GetLocation(), 1850) >= 2 then
				return true
			end
		end
	end
	return false
end

local function CanTeamTakeRoshanNow(now, isWindow)
	local turbo = IsTurbo()
	local aliveUnits = {}
	local totalLevel = 0
	for _, ally in pairs(State.allies) do
		if ally.alive and ally.unit ~= nil and not ally.unit:IsNull() then
			aliveUnits[#aliveUnits + 1] = ally.unit
			totalLevel = totalLevel + (ally.level or (ally.unit.GetLevel and ally.unit:GetLevel()) or 1)
		end
	end
	if #aliveUnits < 4 then return false end
	local avgLevel = totalLevel / #aliveUnits

	-- Always verify real 7.42 Roshan armor/HP/sustain feasibility (prevents Lv10-11 paper squads dying to Roshan!)
	local eval = S.EvaluateRoshanSquadCanKill and S.EvaluateRoshanSquadCanKill(aliveUnits, now, turbo, true) or nil
	if eval ~= nil and not eval.canKill then
		return false
	end

	if isWindow then
		return avgLevel >= (turbo and 9.0 or 10.0) and (eval == nil or eval.killSec <= 35.0)
	end

	-- Pure stalemate Roshan (5v5 enemies alive): require mid-game timing, faster clean kill (<=30s),
	-- no active enemy T2/T3 lane push against us, and not trailing heavily!
	if IsEnemyPressingAnyT2OrHGLane() or IsEnemyThreateningOurHighGround() then
		return false
	end
	local stalemateMinTime = turbo and (9.5 * 60) or (18 * 60)
	if now < stalemateMinTime then
		return false
	end
	if avgLevel < (turbo and 10.5 or 11.5) then
		return false
	end
	if eval ~= nil and eval.killSec > 30.0 then
		return false
	end
	local myTeam = GetTeam()
	local enemyTeam = GetOpposingTeam()
	local nwLead = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
	if nwLead < -2000 then
		return false
	end
	if CountAliveOuterTowers(myTeam) + 2 <= CountAliveOuterTowers(enemyTeam) then
		return false
	end
	return true
end

-- Helper used by PushCampaign to hand off cleanly to Roshan right after a tower/barracks falls
-- (or when no push is active and Roshan stalemate/window is ready).
local function IsTeamRoshanReadyNow(now)
	if not J.IsRoshanAlive() then return false end
	if S.GetTormentorLockLevel() == "hard" then return false end
	if now < (State.roshanAbortCooldownUntil or -100) then return false end
	if (now % 300) >= 250 then return false end
	local turbo = IsTurbo()
	local minRoshTime = turbo and (8 * 60) or (14 * 60)
	if now < minRoshTime then return false end

	local aliveAllies = 0
	local longDeadEnemies = 0
	local longDeadThreshold = turbo and 15.0 or 30.0
	for _, ally in pairs(State.allies) do
		if ally.alive then aliveAllies = aliveAllies + 1 end
	end
	if aliveAllies < 5 then return false end

	for _, enemy in pairs(State.enemies) do
		if not enemy.alive and enemy.reviveTime > longDeadThreshold then
			longDeadEnemies = longDeadEnemies + 1
		end
	end
	local stalemateNeeded = turbo and (2.5 * 60) or (5 * 60)
	local isStalemate = State.stalemateSince ~= nil and (now - State.stalemateSince) >= stalemateNeeded
	local isWindow = longDeadEnemies >= 2
	if not (isStalemate or isWindow) then return false end
	if not CanTeamTakeRoshanNow(now, isWindow) then return false end

	local myTeam = GetTeam()
	local ourAncient = GetAncient(myTeam)
	local baseSafe = J.Utils.CountEnemyHeroesOnHighGround(myTeam) == 0
		and (ourAncient == nil or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2400) == 0)
	return baseSafe
end

function S.EvaluatePushCampaign(bot, preferredLane)
	S.UpdateTracker()
	local now = DotaTime()
	local myTeam = GetTeam()
	local ourAncient = GetAncient(myTeam)
	local hgEval = S.EvaluateHighGroundPush()
	local teamPower = S.EvaluateTeamCombatPower()
	local timeline = S.GetPushTimelineState()
	local allRazed = S.AreAllLanesRazed()

	-- Yield immediately if Tormentor, Roshan commitment, or Post-HG Roshan handoff is active
	if S.GetTormentorLockLevel() ~= "none"
	or S.IsRoshanCommitted()
	or (now <= (State.postHGRoshanPendingUntil or -100) and J.IsRoshanAlive() and not allRazed) then
		State.pushCampaign = nil
		return {
			active = false,
			lane = nil,
			targetTier = 0,
			reason = "yield_objective",
			hgAllowed = hgEval.allowed,
			lead = hgEval.lead,
			teamPowerRatio = teamPower.ratio,
		}
	end

	-- Always abort push campaign if our own High Ground / Ancient is under attack
	if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
	or (ourAncient ~= nil and J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2000) >= 1) then
		State.pushCampaign = nil
		return {
			active = false,
			lane = nil,
			targetTier = 0,
			reason = "abort_defend_base",
			hgAllowed = hgEval.allowed,
			lead = hgEval.lead,
			teamPowerRatio = teamPower.ratio,
		}
	end

	-- 1. Check existing committed campaign (with LOWER hysteresis exit threshold!)
	local camp = State.pushCampaign
	if camp ~= nil then
		local curTier = S.GetLaneTier(camp.lane)
		local objectiveDone = false
		if camp.targetTier == 1 and curTier > 1 then
			objectiveDone = true
		elseif camp.targetTier == 2 and curTier > 2 then
			objectiveDone = true
		elseif camp.targetTier == 3 and S.IsLaneRazed(camp.lane) then
			-- Tier 3 campaign stays committed through T3 AND BOTH Melee & Ranged Barracks!
			objectiveDone = true
		end

		if objectiveDone then
			local finishedTier = camp.targetTier
			State.pushCampaign = nil
			State.stickyFocusLane = nil
			State.stickyFocusUntil = -100
			camp = nil

			-- Post-High-Ground Roshan Transition:
			-- Right after breaking a High Ground (T3 + both Barracks), ALWAYS reset to take Roshan
			-- BEFORE pushing the 2nd High Ground (provided Roshan is alive, >=4 allies alive, not all 3 lanes razed)!
			if finishedTier == 3 and not allRazed and J.IsRoshanAlive() and S.GetTormentorLockLevel() ~= "hard" and hgEval.aliveAllies >= 4 then
				State.postHGRoshanPendingUntil = now + 12.0
				State.pushCooldownUntil = math.max(State.pushCooldownUntil, now + 8.0)
				return {
					active = false,
					lane = nil,
					targetTier = 0,
					reason = "post_hg_roshan_handoff",
					hgAllowed = hgEval.allowed,
					lead = hgEval.lead,
					teamPowerRatio = teamPower.ratio,
				}
			end

			if not allRazed and IsTeamRoshanReadyNow(now) then
				State.pushCooldownUntil = math.max(State.pushCooldownUntil, now + 4.0)
				return {
					active = false,
					lane = nil,
					targetTier = 0,
					reason = "objective_done_roshan_handoff",
					hgAllowed = hgEval.allowed,
					lead = hgEval.lead,
					teamPowerRatio = teamPower.ratio,
				}
			end
		else
			-- Check failure / abort (much more forgiving than entry so team doesn't flap!)
			local wiped = (hgEval.aliveAllies <= 2 and hgEval.aliveEnemies >= hgEval.aliveAllies + 1)
				or (hgEval.aliveAllies <= hgEval.aliveEnemies - 2)
			local enemyDead = 5 - hgEval.aliveEnemies
			local objLoc = GetLaneObjectiveLocation(camp.lane, camp.targetTier)
			local activelySieging = (enemyDead >= 2) or (CountAliveAlliesNearLoc(objLoc, 2600) >= 1)
			local timedOut = (not activelySieging) and ((now - camp.startedAt) > (camp.isCounterPush and 75.0 or 95.0))
			local ecoCollapsed = false

			if camp.isCounterPush then
				-- Behind-team empty-lane counter-push:
				-- 1) Abort cleanly without feeding if >=2 enemies rotate to defend & outgun us!
				-- 2) Abort if enemies are pushing OUR own towers on this exact same lane (prevents mutual creep-cutting!)
				if objLoc ~= nil then
					local localFight = S.EvaluateAreaFight(objLoc, 2200)
					if localFight.enemyCount >= 2 and localFight.ratio < 0.78 then
						ecoCollapsed = true
					end
				end
				if not ecoCollapsed and IsEnemyPushingOurLane(camp.lane) then
					local alliedCreepsAtObj = (objLoc ~= nil) and S.CountAlliedWaveCreepsNear(objLoc, 1800) or 0
					if alliedCreepsAtObj < 3 then
						ecoCollapsed = true
					end
				end
			elseif camp.targetTier >= 3 then
				-- HG Hysteresis: Entry requires +5000 lead; STAY allowed down to +1500 (or -1500 with numbers lead!)
				local hasNumbersEdge = (hgEval.aliveAllies >= hgEval.aliveEnemies + 1) and (hgEval.lead > -1500)
				local powerStillAhead = (teamPower.ratio >= 1.05)
				if hgEval.lead < 1500 and not hasNumbersEdge and not powerStillAhead and hgEval.enemyPower > 0 then
					ecoCollapsed = true
				end
			else
				-- Outer tower hysteresis: Entry requires >= 0.88 combat ratio; STAY allowed down to 0.70!
				if teamPower.ratio < 0.70 and hgEval.aliveAllies <= hgEval.aliveEnemies then
					ecoCollapsed = true
				end
			end

			local lowHPRespawnDisband = EvaluateEnemyRespawnDisband(camp.lane, camp.targetTier, now)
			if lowHPRespawnDisband then
				State.pushCampaign = nil
				State.stickyFocusLane = nil
				State.stickyFocusUntil = -100
				State.pushCooldownUntil = now + 22.0
				State.lowHPDisbandUntil = now + 12.0
				SendTeamChatOnce(bot, "push_disband_respawn", Localization.Get('say_push_disband_respawn'), 30)
				return {
					active = false,
					lane = nil,
					targetTier = 0,
					reason = "disband_low_hp_respawn",
					hgAllowed = hgEval.allowed,
					lead = hgEval.lead,
					teamPowerRatio = teamPower.ratio,
				}
			end

			if wiped or timedOut or ecoCollapsed then
				local wasCounter = camp.isCounterPush
				State.pushCampaign = nil
				camp = nil
				if wiped or ecoCollapsed then
					State.pushCooldownUntil = now + (wasCounter and 15.0 or 18.0)
				end
			end
		end
	end

	-- 2. Try starting a new campaign if none active and off failure cooldown
	-- Never start team push campaigns during early laning phase (fixes 8:00 mid push callout!)
	local minCampaignTime = timeline.isTurbo and (8 * 60) or (12 * 60)
	local earlyWipeTime = timeline.isTurbo and (7 * 60) or (11 * 60)
	if camp == nil and now >= State.pushCooldownUntil and now >= (State.lowHPDisbandUntil or -100) and now >= earlyWipeTime then
		local lane = allRazed and LANE_MID or preferredLane
		if lane ~= nil and (allRazed or not S.IsLaneRazed(lane)) then
			local tier = allRazed and 4 or S.GetLaneTier(lane)
			if EvaluateEnemyRespawnDisband(lane, tier, now) then
				return {
					active = false,
					lane = nil,
					targetTier = 0,
					reason = "disband_low_hp_respawn",
					hgAllowed = hgEval.allowed,
					lead = hgEval.lead,
					teamPowerRatio = teamPower.ratio,
				}
			end
			-- If team Roshan is ready right now (stalemate or river wipe) and we are NOT already pressing this enemy tower,
			-- yield to Roshan rather than starting a brand-new push campaign ahead of Slot 18!
			local candidateObjLoc = GetLaneObjectiveLocation(lane, tier)
			if not allRazed and IsTeamRoshanReadyNow(now) and CountAliveAlliesNearLoc(candidateObjLoc, 2600) < 2 then
				return {
					active = false,
					lane = nil,
					targetTier = 0,
					reason = "yield_roshan_ready",
					hgAllowed = hgEval.allowed,
					lead = hgEval.lead,
					teamPowerRatio = teamPower.ratio,
				}
			end
			local enemyDead = 5 - hgEval.aliveEnemies
			local timelineUrgent = (tier == 1 and timeline.pushT1Now) or (tier == 2 and timeline.pushT2Now)
			local pickoffWindow = (now >= minCampaignTime and enemyDead >= 1 and hgEval.aliveAllies > hgEval.aliveEnemies)
				or (now >= earlyWipeTime and enemyDead >= 2 and hgEval.aliveAllies > hgEval.aliveEnemies)

			if tier >= 3 then
				-- Entry for HG / Final Ancient push: strict +5000 gate (with numbers margin) & >=3 alive (or wipe)
				local enoughHeroes = (hgEval.aliveAllies >= 3) or (hgEval.enemyPower == 0 and hgEval.aliveAllies >= 2)
				if hgEval.allowed and enoughHeroes then
					camp = {
						active = true,
						lane = lane,
						targetTier = tier,
						startedAt = now,
						hgWaitStartAt = nil,
						isCounterPush = false,
					}
					State.pushCampaign = camp
					AnnouncePushCampaign(bot, lane, tier, allRazed, false)
				end
			else
				-- Entry for T1 / T2 push: combat-viable team push
				local combatViable = (teamPower.ratio >= 0.88)
					or (hgEval.aliveAllies >= hgEval.aliveEnemies + 2)
					or (enemyDead >= 2)
				if combatViable and (timelineUrgent or pickoffWindow) and hgEval.aliveAllies >= 2 then
					camp = {
						active = true,
						lane = lane,
						targetTier = tier,
						startedAt = now,
						hgWaitStartAt = nil,
						isCounterPush = false,
					}
					State.pushCampaign = camp
					AnnouncePushCampaign(bot, lane, tier, false, false)
				end
			end
		end

		-- Behind-team 5-man or 4+1 empty-lane counter-push: even when behind in NW,
		-- taking an unguarded OPPOSITE outer tower (T1/T2) opens up farming space!
		-- STRICT RULE: NEVER pick a lane where enemies are actively pushing our own side of that SAME lane
		-- (otherwise both teams walk past each other and mutually creep-cut with 0 allied waves!).
		local counterStart = timeline.isTurbo and (9 * 60) or (13 * 60)
		if camp == nil and now >= counterStart and hgEval.aliveAllies >= 3 and not allRazed then
			local bestLane = nil
			local bestTier = 0
			local bestScore = -1
			for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
				local t = S.GetLaneTier(ln)
				local enemyPushingHere, enemiesOnOurSide = IsEnemyPushingOurLane(ln)
				if t <= 2 and not enemyPushingHere then
					local objLoc = GetLaneObjectiveLocation(ln, t)
					if objLoc ~= nil then
						local awayOrDead = 0
						local nearTower = 0
						local minEnemyDist = 99999
						for _, enemy in pairs(State.enemies) do
							if not enemy.alive then
								awayOrDead = awayOrDead + 1
							elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
								local d = J.GetDistance(enemy.lastLoc, objLoc)
								if d < minEnemyDist then minEnemyDist = d end
								if d >= 3600 then
									awayOrDead = awayOrDead + 1
								elseif d <= 2400 then
									nearTower = nearTower + 1
								end
							end
						end
						local ourFrontAmt = GetLaneFrontAmount(myTeam, ln, false) or 0.5
						-- Prefer uncontested opposite lanes where our creep wave actually has lane progress
						if awayOrDead >= 2 and nearTower <= 1 and (ourFrontAmt >= 0.25 or enemiesOnOurSide == 0) then
							local score = math.min(minEnemyDist, 10000) + ourFrontAmt * 3000 - enemiesOnOurSide * 1800
							if score > bestScore then
								bestScore = score
								bestLane = ln
								bestTier = t
							end
						end
					end
				end
			end
			if bestLane ~= nil then
				camp = {
					active = true,
					lane = bestLane,
					targetTier = bestTier,
					startedAt = now,
					hgWaitStartAt = nil,
					isCounterPush = true,
				}
				State.pushCampaign = camp
				AnnouncePushCampaign(bot, bestLane, bestTier, false, true)
			end
		end
	end

	if camp ~= nil then
		local reason = camp.isCounterPush and ("ok_counter_push_t" .. tostring(camp.targetTier))
			or (camp.targetTier >= 4 and "ok_end_mid"
			or (camp.targetTier == 3 and ("ok_hg_lead(" .. tostring(hgEval.lead) .. ")")
			or ("ok_campaign_t" .. tostring(camp.targetTier))))
		return {
			active = true,
			lane = camp.lane,
			targetTier = camp.targetTier,
			reason = reason,
			hgAllowed = true,
			lead = hgEval.lead,
			teamPowerRatio = teamPower.ratio,
			startedAt = camp.startedAt,
			isCounterPush = camp.isCounterPush == true,
		}
	end

	return {
		active = false,
		lane = nil,
		targetTier = 0,
		reason = hgEval.allowed and "idle_no_lane" or "ret_hg_nw_gate",
		hgAllowed = hgEval.allowed,
		lead = hgEval.lead,
		teamPowerRatio = teamPower.ratio,
		startedAt = 0,
		isCounterPush = false,
	}
end

-- Track when team started waiting to gather at HG ramp so a lone split-pushing human never deadlocks 4 bots forever
function S.GetHighGroundStagingStatus(lane, laneFrontLoc)
	S.UpdateTracker()
	local now = DotaTime()
	local aliveAllies = 0
	local stagedAllies = 0
	local aliveEnemies = 0
	local humanFarAway = false
	local enemyAncient = GetAncient(GetOpposingTeam())
	local enemyAncLoc = enemyAncient and enemyAncient:GetLocation() or nil

	for _, ally in pairs(State.allies) do
		if ally.alive and ally.loc ~= nil then
			aliveAllies = aliveAllies + 1
			local nearFront = J.GetDistance(ally.loc, laneFrontLoc) <= 2200
			local nearEnemyBase = (enemyAncLoc ~= nil) and (J.GetDistance(ally.loc, enemyAncLoc) <= 4400)
			if nearFront or nearEnemyBase then
				stagedAllies = stagedAllies + 1
			elseif ally.isHuman then
				humanFarAway = true
			end
		end
	end
	for _, enemy in pairs(State.enemies) do
		if enemy.alive then
			aliveEnemies = aliveEnemies + 1
		end
	end

	-- Count valid allied wave creeps near laneFrontLoc (<=2 creeps is NOT considered a wave!)
	local waveCreeps = S.CountAlliedWaveCreepsNear(laneFrontLoc, 1600)
	local alliesAlreadyInsideBase = (enemyAncLoc ~= nil) and (#J.GetAlliesNearLoc(enemyAncLoc, 3400) >= 2)

	-- Enemy essentially wiped -> push immediately without stalling (as long as wave exists or allies already inside base)
	if aliveEnemies <= 1 then
		if State.pushCampaign ~= nil then State.pushCampaign.hgWaitStartAt = nil end
		local wipeReady = (waveCreeps >= 3) or alliesAlreadyInsideBase or (waveCreeps >= 1 and aliveEnemies == 0)
		return { ready = wipeReady, aliveAllies = aliveAllies, stagedAllies = stagedAllies, aliveEnemies = aliveEnemies, waveCreeps = waveCreeps }
	end

	local required = aliveAllies
	if humanFarAway and State.pushCampaign ~= nil then
		if State.pushCampaign.hgWaitStartAt == nil then
			State.pushCampaign.hgWaitStartAt = now
		end
		-- Wait up to 18s for human to join the announced HG lane; if human prefers split-pushing, proceed with 4 bots
		if (now - State.pushCampaign.hgWaitStartAt) >= 18.0 and aliveAllies >= 4 then
			required = aliveAllies - 1
		end
	elseif State.pushCampaign ~= nil then
		State.pushCampaign.hgWaitStartAt = nil
	end

	-- Require full squad AND a real creep wave (>=3 creeps; <=2 creeps is NOT a wave!) before climbing HG
	local hasRealWave = (waveCreeps >= 3) or alliesAlreadyInsideBase
	local ready = (stagedAllies >= math.max(2, required)) and hasRealWave
	return {
		ready = ready,
		aliveAllies = aliveAllies,
		stagedAllies = stagedAllies,
		aliveEnemies = aliveEnemies,
		waveCreeps = waveCreeps,
	}
end

function S.AnnounceHighGroundPush(bot, lane)
	local l = lane or LANE_MID
	AnnouncePushCampaign(bot, l, S.AreAllLanesRazed() and 4 or 3, S.AreAllLanesRazed())
end

-- ============================================================================
-- 5. Tower Defense Economics, Proportional Allocation & Human Callout
-- ============================================================================
local function GetEnemyAttackersNear(loc, radius)
	local attackers = {}
	local attackerNW = 0
	local seen = {}

	for pid, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 6.0 then
			if J.GetDistance(enemy.lastLoc, loc) <= radius then
				seen[pid] = true
				attackers[#attackers + 1] = enemy
				attackerNW = attackerNW + enemy.nw
			end
		end
	end

	local enemyTeamIds = {}
	for _, pid in ipairs(GetTeamPlayers(GetOpposingTeam()) or {}) do
		enemyTeamIds[pid] = true
	end
	for _, tp in ipairs(GetIncomingTeleports() or {}) do
		if tp ~= nil and enemyTeamIds[tp.playerid] and not seen[tp.playerid] then
			if J.GetDistance(tp.location, loc) <= radius + 400 then
				local enemy = State.enemies[tp.playerid]
				if enemy ~= nil then
					seen[tp.playerid] = true
					attackers[#attackers + 1] = enemy
					attackerNW = attackerNW + enemy.nw
				end
			end
		end
	end

	return attackers, attackerNW
end

function S.EvaluateTowerDefense(bot, lane, building, tier)
	S.UpdateTracker()
	if bot == nil or building == nil or building:IsNull() then
		return { decision = "none", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
	end

	-- First Tormentor hard lock: forbid tower defense until 1st Tormentor is killed
	if S.GetTormentorLockLevel() == "hard" then
		return { decision = "yield_tormentor", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
	end

	-- Don't peel off committed Roshan or lead/HG team push to defend outer T1/T2 towers
	if tier <= 2 then
		if S.IsRoshanCommitted() then
			return { decision = "yield_roshan", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
		end
		local camp = State.pushCampaign
		if camp ~= nil and camp.active and (camp.targetTier >= 3 or (not camp.isCounterPush and S.EvaluateHighGroundPush().lead >= 4000)) then
			return { decision = "skip_push_priority", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
		end
	end

	local now = DotaTime()
	local turbo = IsTurbo()
	local cached = State.lastDefendEval[lane]
	local eval = nil
	if cached ~= nil and (now - cached.t) < 0.45 and cached.building == building then
		eval = cached.eval
	else
		local loc = building:GetLocation()
		-- Use tight 1500u threat radius for outer T1/T2 towers so normal laning creep waves (1800u+)
		-- are never misclassified as an enemy tower siege; keep 2000u for T3+/HG/Ancient.
		local threatRadius = (tier <= 2) and 1500 or 2000
		local attackers, attackerNW = GetEnemyAttackersNear(loc, threatRadius)
		local attackerCount = #attackers

		-- During laning phase, let standard laning + retreat handle normal 1v1 / 2v2 lanes on T1
		local inLaningWindow = now < (turbo and (5.5 * 60) or (11 * 60))
		if attackerCount == 0 or (inLaningWindow and tier == 1 and attackerCount <= 2) then
			if State.hg3ManDefense ~= nil and State.hg3ManDefense.lane == lane then
				State.hg3ManDefense = nil
			end
			eval = {
				decision = "no_heroes",
				attackerCount = 0,
				attackerNW = 0,
				assignedIds = {},
				undefendable = false,
				needHuman = false,
			}
		else
			local incomingAllyTp = {}
			local myTeamIds = {}
			for _, pid in ipairs(GetTeamPlayers(GetTeam()) or {}) do
				myTeamIds[pid] = true
			end
			for _, tp in ipairs(GetIncomingTeleports() or {}) do
				if tp ~= nil and myTeamIds[tp.playerid] and J.GetDistance(tp.location, loc) <= 2800 then
					incomingAllyTp[tp.playerid] = true
				end
			end

			local botResponders = {}
			local humanResponders = {}
			local botRespondNW = 0
			local humanRespondNW = 0
			local humanAlreadyThere = false

			for pid, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil then
					local dist = J.GetDistance(ally.loc, loc)
					local isClose = dist <= 3000
					local isTPing = incomingAllyTp[pid] == true
					local canReach = isClose or isTPing or ally.canTP or (tier >= 3)
					if canReach then
						local entry = {
							pid = pid,
							ally = ally,
							dist = dist,
							isClose = isClose,
							isTPing = isTPing,
						}
						if ally.isHuman then
							humanResponders[#humanResponders + 1] = entry
							humanRespondNW = humanRespondNW + ally.nw
							if dist <= 2800 or isTPing then
								humanAlreadyThere = true
							end
						else
							botResponders[#botResponders + 1] = entry
							botRespondNW = botRespondNW + ally.nw
						end
					end
				end
			end

			local totalRespondNW = botRespondNW + humanRespondNW
			-- Tower home-turf advantage n: T1=2000, T2=5000, T3+=+inf (always defend)
			local towerAdvantage = (tier == 1 and 2000) or (tier == 2 and 5000) or math.huge

			-- Also account for level/power disparity on T1/T2 so vastly underleveled bots don't feed a fed carry
			local attackerPower = 0
			for _, a in ipairs(attackers) do
				attackerPower = attackerPower + S.ComputeHeroPower(a.nw, a.level, math.max(0.5, a.hp))
			end
			local responderBasePower = 0
			local responderCount = #botResponders + #humanResponders
			for _, r in ipairs(botResponders) do
				responderBasePower = responderBasePower + S.ComputeHeroPower(r.ally.nw, r.ally.level, math.max(0.4, r.ally.hp))
			end
			for _, r in ipairs(humanResponders) do
				responderBasePower = responderBasePower + S.ComputeHeroPower(r.ally.nw, r.ally.level, math.max(0.4, r.ally.hp))
			end
			local responderPower = ApplyNumbersMultiplier(responderBasePower, responderCount, attackerCount) + (tier == 1 and 2500 or (tier == 2 and 5500 or 0))
			-- Only declare "give_up" (abandon tower + save Glyph) for real post-laning grouped pushes!
			local isGroupedPush = (not inLaningWindow) and ((attackerCount >= 3) or (tier == 2 and attackerCount >= 2))
			local nwUndefendable = isGroupedPush and (tier <= 2) and (totalRespondNW + towerAdvantage < attackerNW)
			local powerUndefendable = isGroupedPush and (tier <= 2) and (responderPower < attackerPower * 0.72)

			if nwUndefendable or powerUndefendable then
				State.undefendable[lane] = { untilTime = now + 14.0, tower = building }
				J.Utils.GameStates = J.Utils.GameStates or {}
				J.Utils.GameStates.undefendableTowers = State.undefendable

				local laneName = GetLaneDisplayName(lane)
				local fmt = Localization.Get('say_defend_give_up')
				local gtNow = GameTime()
				local lastGlobal = State.chatCooldown['defend_give_up_global'] or -999
				if fmt and (gtNow - lastGlobal) >= 35.0 then
					if SendTeamChatOnce(bot, 'defend_give_up_' .. tostring(lane), string.format(fmt, laneName), 65) then
						State.chatCooldown['defend_give_up_global'] = gtNow
					end
				end

				eval = {
					decision = "give_up",
					attackerCount = attackerCount,
					attackerNW = attackerNW,
					totalRespondNW = totalRespondNW,
					botRespondNW = botRespondNW,
					assignedIds = {},
					undefendable = true,
					needHuman = false,
				}
			else
				State.undefendable[lane] = nil
				J.Utils.GameStates = J.Utils.GameStates or {}
				J.Utils.GameStates.undefendableTowers = State.undefendable

				local needHuman = (#humanResponders > 0) and (not humanAlreadyThere) and (
					(tier <= 2 and (botRespondNW + towerAdvantage < attackerNW))
					or (tier >= 3 and (botRespondNW < attackerNW))
				)

				if needHuman then
					local laneName = GetLaneDisplayName(lane)
					local fmt = Localization.Get('say_defend_need_human')
					if fmt then
						if SendTeamChatOnce(bot, 'defend_need_human_' .. tostring(lane), string.format(fmt, laneName), 25) then
							pcall(bot.ActionImmediate_Ping, bot, loc.x, loc.y, false)
						end
					end
				end

				local assignedIds = {}

				if tier >= 3 then
					local myTeamDef = GetTeam()
					local ourAncDef = GetAncient(myTeamDef)
					local enemiesAtAncDef = (ourAncDef ~= nil) and J.Utils.CountEnemyHeroesNear(ourAncDef:GetLocation(), 1650) or 0
					local behindState = S.GetBehindState()

					-- Count how many of our 3 lanes still have standing barracks (avoid leaving last lane to mega creeps)
					local unrazedAlliedLanes = 0
					for _, lnCheck in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
						local rSlots = LANE_RAX_SLOTS[lnCheck]
						local b1 = GetBarracks(myTeamDef, rSlots[1])
						local b2 = GetBarracks(myTeamDef, rSlots[2])
						if (b1 ~= nil and b1:IsAlive()) or (b2 ~= nil and b2:IsAlive()) then
							unrazedAlliedLanes = unrazedAlliedLanes + 1
						end
					end

					-- Check if we have at least one distant farming Pos 1/2 carry who can safely keep farming
					local hasDistantFarmingCarry = false
					for _, r in ipairs(botResponders) do
						if r.ally.pos <= 2 and r.dist > 2800 then
							hasDistantFarmingCarry = true
							break
						end
					end

					-- Manageable-deficit 3-man High-Ground defense:
					-- When behind with a manageable deficit on T3/Barracks (Ancient/T4 safe, >=4 alive allies, >=2 lanes intact),
					-- assign 3 defenders (Pos 3/4/5 + closest HG wave-clearers) to hold HG & focus-fire burst 1-2 enemies,
					-- while letting 1-2 distant Pos 1/2 carries keep safely split-farming!
					local use3ManHG = (tier == 3)
						and (enemiesAtAncDef == 0)
						and behindState.manageableDeficit
						and ((#botResponders + #humanResponders) >= 4)
						and (unrazedAlliedLanes >= 2)
						and hasDistantFarmingCarry

					if use3ManHG then
						local slotsNeeded = math.max(1, 3 - (humanAlreadyThere and #humanResponders or 0))
						table.sort(botResponders, function(x, y)
							local px = x.dist + ((x.ally.pos <= 2 and x.dist > 2800) and 6500 or (x.ally.pos <= 2 and 600 or 0))
							local py = y.dist + ((y.ally.pos <= 2 and y.dist > 2800) and 6500 or (y.ally.pos <= 2 and 600 or 0))
							return px < py
						end)
						for idx = 1, math.min(slotsNeeded, #botResponders) do
							local r = botResponders[idx]
							assignedIds[r.pid] = true
							State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
						end
						State.hg3ManDefense = {
							active = true,
							lane = lane,
							assignedIds = assignedIds,
							untilTime = now + 2.0,
						}
						eval = {
							decision = "defend_hg_3man",
							attackerCount = attackerCount,
							attackerNW = attackerNW,
							totalRespondNW = totalRespondNW,
							botRespondNW = botRespondNW,
							assignedIds = assignedIds,
							undefendable = false,
							needHuman = false,
						}
					else
						State.hg3ManDefense = nil
						for _, r in ipairs(botResponders) do
							assignedIds[r.pid] = true
							State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
						end
						eval = {
							decision = "must_defend",
							attackerCount = attackerCount,
							attackerNW = attackerNW,
							totalRespondNW = totalRespondNW,
							botRespondNW = botRespondNW,
							assignedIds = assignedIds,
							undefendable = false,
							needHuman = needHuman,
						}
					end
				elseif attackerCount <= 2 then
					local behindMid = S.IsBehindMidGame()
					local carryPullPenalty = behindMid and 3600 or 2200
					table.sort(botResponders, function(x, y)
						local sx = x.dist + ((x.ally.pos <= 2 and not x.isClose) and carryPullPenalty or 0)
						local sy = y.dist + ((y.ally.pos <= 2 and not y.isClose) and carryPullPenalty or 0)
						return sx < sy
					end)

					local assignedNW = humanAlreadyThere and humanRespondNW or 0
					local assignedCount = humanAlreadyThere and #humanResponders or 0
					for _, r in ipairs(botResponders) do
						if assignedNW + towerAdvantage < attackerNW or assignedCount < attackerCount then
							assignedIds[r.pid] = true
							assignedNW = assignedNW + r.ally.nw
							assignedCount = assignedCount + 1
							State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
						end
					end

					local waitHuman = needHuman and (not humanAlreadyThere) and (botRespondNW + towerAdvantage < attackerNW)
					eval = {
						decision = waitHuman and "wait_human" or "defend_proportional",
						attackerCount = attackerCount,
						attackerNW = attackerNW,
						totalRespondNW = totalRespondNW,
						botRespondNW = botRespondNW,
						assignedIds = assignedIds,
						undefendable = false,
						needHuman = needHuman,
					}
				else
					local waitHuman = needHuman and (not humanAlreadyThere) and (botRespondNW + towerAdvantage < attackerNW)
					if not waitHuman then
						for _, r in ipairs(botResponders) do
							assignedIds[r.pid] = true
							State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
						end
					end
					eval = {
						decision = waitHuman and "wait_human" or "defend_group",
						attackerCount = attackerCount,
						attackerNW = attackerNW,
						totalRespondNW = totalRespondNW,
						botRespondNW = botRespondNW,
						assignedIds = assignedIds,
						undefendable = false,
						needHuman = needHuman,
					}
				end
			end
		end

		State.lastDefendEval[lane] = { t = now, building = building, eval = eval }
	end

	local pid = bot:GetPlayerID()
	local isAssigned = eval.assignedIds ~= nil and eval.assignedIds[pid] == true
	local desire = 0
	if eval.decision == "must_defend" then
		desire = 0.96
	elseif eval.decision == "defend_hg_3man" then
		desire = isAssigned and 0.96 or 0
	elseif eval.decision == "defend_group" and isAssigned then
		desire = 0.86
	elseif eval.decision == "defend_proportional" and isAssigned then
		desire = 0.78
	elseif eval.decision == "wait_human" then
		desire = 0
	end

	-- Don't trap a near-dead bot (<28% HP, e.g. exiting Roshan at 4% HP!) in 0.96 defend oscillation
	-- when the Ancient itself isn't under direct attack: let them heal 6s at fountain first!
	local ourAncCheck = GetAncient(GetTeam())
	local ancientThreatened = ourAncCheck ~= nil and J.Utils.CountEnemyHeroesNear(ourAncCheck:GetLocation(), 1600) >= 1
	if tier <= 3 and not ancientThreatened and desire > 0 and J.GetHP(bot) < 0.28 then
		desire = desire * 0.45
	end

	return {
		decision = eval.decision,
		assigned = isAssigned,
		desire = desire,
		attackerCount = eval.attackerCount or 0,
		attackerNW = eval.attackerNW or 0,
		undefendable = eval.undefendable == true,
		needHuman = eval.needHuman == true,
	}
end

function S.IsTowerUndefendable(tower)
	if tower == nil or tower:IsNull() then return false end
	local now = DotaTime()
	for _, entry in pairs(State.undefendable) do
		if entry ~= nil and entry.untilTime ~= nil and now <= entry.untilTime then
			if entry.tower == tower then
				return true
			end
		end
	end
	return false
end

function S.IsAssignedDefender(bot)
	if bot == nil then return false end
	local pid = bot:GetPlayerID()
	local entry = State.assignedDefenders[pid]
	return entry ~= nil and DotaTime() <= (entry.untilTime or -1)
end

function S.IsHighGround3ManActive()
	return State.hg3ManDefense ~= nil
		and State.hg3ManDefense.active == true
		and DotaTime() <= (State.hg3ManDefense.untilTime or -1)
end

-- Team-shared sticky High-Ground focus-fire target selector:
-- Ensures all HG defenders (especially the 3-man HG squad) coordinate stuns, nukes, and attacks onto
-- the EXACT SAME killable/exposed enemy stepping onto High Ground or hitting T3/Barracks!
function S.GetHighGroundFocusTarget(bot, lane, hubLoc)
	if bot == nil or hubLoc == nil then return nil end
	S.UpdateTracker()
	local now = DotaTime()
	local myTeam = GetTeam()
	local ourAnc = GetAncient(myTeam)
	local ourAncLoc = ourAnc and ourAnc:GetLocation() or nil

	local function IsUnkillableImmune(u)
		return u:HasModifier('modifier_abaddon_borrowed_time')
			or u:HasModifier('modifier_necrolyte_reapers_scythe')
			or u:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
			or u:HasModifier('modifier_ursa_enrage')
			or u:HasModifier('modifier_item_aeon_disk_buff')
			or u:HasModifier('modifier_oracle_false_promise_timer')
			or u:HasModifier('modifier_dazzle_shallow_grave')
	end

	local prev = State.hgFocusTarget[lane]
	local stickyPid = nil
	if prev ~= nil and now <= (prev.lockUntil or -1) and prev.unit ~= nil and J.IsValidHero(prev.unit) and prev.unit:IsAlive() then
		if J.CanBeAttacked(prev.unit) and not prev.unit:IsInvulnerable() and not IsUnkillableImmune(prev.unit) then
			if GetUnitToLocationDistance(prev.unit, hubLoc) <= 1450 then
				stickyPid = prev.pid
			end
		end
	end

	local enemies = J.GetEnemiesNearLoc(hubLoc, 1650) or {}
	local bestTarget = nil
	local bestScore = -999999
	for _, e in ipairs(enemies) do
		if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and e:IsAlive() and J.CanBeAttacked(e) and not e:IsInvulnerable() then
			local dHub = GetUnitToLocationDistance(e, hubLoc)
			local hpPct = J.GetHP(e)
			local curHP = math.max(1, e:GetHealth() or 1000)
			local score = 0

			-- Heavily prioritize enemies actually stepping onto High Ground / inside tower range (<= 950u)
			local onHG = (ourAncLoc ~= nil and GetUnitToLocationDistance(e, ourAncLoc) <= 4400)
			if dHub <= 950 or onHG then
				score = score + 450
			elseif dHub > 1250 then
				score = score - 360
			end

			-- Strongly prefer killable / burst-able targets over full-HP raid-boss tanks
			score = score + (1 - hpPct) * 650 + (2400 / math.max(700, curHP)) * 320

			-- Punish enemies actively hitting our T3/Barracks/Ancient
			local atkT = e:GetAttackTarget()
			if atkT ~= nil and not atkT:IsNull() and atkT:IsBuilding() and atkT:GetTeam() == myTeam then
				score = score + 260
			end

			-- Bonus for killable high-NW cores
			local eRec = State.enemies[e:GetPlayerID()]
			if eRec ~= nil and eRec.nw >= 8000 and (curHP <= 2600 or hpPct < 0.72) then
				score = score + 180
			end

			if IsUnkillableImmune(e) then
				score = score - 1800
			end

			if stickyPid ~= nil and e:GetPlayerID() == stickyPid then
				score = score + 260
			end

			if score > bestScore then
				bestScore = score
				bestTarget = e
			end
		end
	end

	if bestTarget ~= nil then
		State.hgFocusTarget[lane] = {
			unit = bestTarget,
			pid = bestTarget:GetPlayerID(),
			lockUntil = now + 2.2,
		}
	else
		State.hgFocusTarget[lane] = nil
	end
	return bestTarget
end

-- Unified behind-game assessment (does NOT prematurely turn off when J.IsLateGame() triggers!)
function S.GetBehindState()
	S.UpdateTracker()
	local now = DotaTime()
	local turbo = IsTurbo()
	local startT = turbo and (5.5 * 60) or (10 * 60)
	if now < startT then
		return { isBehind = false, manageableDeficit = false, nwDeficit = 0, powerRatio = 1.0 }
	end
	if State.pushCampaign ~= nil and State.pushCampaign.active and not State.pushCampaign.isCounterPush then
		return { isBehind = false, manageableDeficit = false, nwDeficit = 0, powerRatio = 1.0 }
	end
	local teamPower = S.EvaluateTeamCombatPower()
	local nwDeficit = math.max(0, (State.totalEnemyNW or 0) - (State.totalAllyNW or 0))
	local minDeficit = turbo and 3500 or 3000
	local isBehind = (teamPower.ratio < 0.92) or (nwDeficit >= minDeficit)
	local maxManageable = turbo and 15000 or 14000
	local manageableDeficit = isBehind and (teamPower.ratio >= 0.64) and (nwDeficit <= maxManageable)
	return {
		isBehind = isBehind,
		manageableDeficit = manageableDeficit,
		nwDeficit = nwDeficit,
		powerRatio = teamPower.ratio,
	}
end

function S.IsTeamBehind()
	return S.GetBehindState().isBehind
end

-- True when behind post-laning (not under direct Ancient siege):
-- Pos 1/2 carries split-farm safe lanes/jungle avoiding enemy cores,
-- while Pos 3/4/5 ward defensively, hold 3-man HG when manageable, or 3-man smoke gank split enemies!
function S.IsBehindMidGame()
	local behind = S.GetBehindState()
	if not behind.isBehind then
		return false
	end
	local myTeam = GetTeam()
	local ourAncient = GetAncient(myTeam)
	if ourAncient ~= nil and J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 1650) >= 1 then
		return false
	end
	if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1 and not S.IsHighGround3ManActive() then
		return false
	end
	return true
end

-- Identify recently seen enemy cores & multi-hero clusters so behind carries dodge them and make rotations whiff!
function S.GetEnemyCoreAndClusterZones(maxAge)
	S.UpdateTracker()
	local ageLimit = maxAge or 18.0
	local aliveEnemies = {}
	local sumNW = 0
	for pid, enemy in pairs(State.enemies) do
		if enemy.alive then
			aliveEnemies[#aliveEnemies + 1] = enemy
			sumNW = sumNW + (enemy.nw or 0)
		end
	end
	table.sort(aliveEnemies, function(a, b) return (a.nw or 0) > (b.nw or 0) end)
	local topCorePids = {}
	for i = 1, math.min(2, #aliveEnemies) do
		topCorePids[aliveEnemies[i].pid] = true
	end
	local avgNW = (#aliveEnemies > 0) and (sumNW / #aliveEnemies) or 0

	local zones = {}
	for _, enemy in ipairs(aliveEnemies) do
		if enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= ageLimit then
			local othersNear = 0
			for _, other in ipairs(aliveEnemies) do
				if other.pid ~= enemy.pid and other.lastLoc ~= nil and (other.lastLoc.x ~= 0 or other.lastLoc.y ~= 0) and other.lastSeenAgo <= ageLimit then
					if J.GetDistance(enemy.lastLoc, other.lastLoc) <= 2200 then
						othersNear = othersNear + 1
					end
				end
			end
			local isCore = (topCorePids[enemy.pid] == true) or (avgNW > 0 and enemy.nw >= avgNW * 1.15)
			local isCluster = (othersNear >= 1)
			zones[#zones + 1] = {
				pid = enemy.pid,
				loc = enemy.lastLoc,
				isCore = isCore,
				isCluster = isCluster,
				clusterSize = othersNear + 1,
				nw = enemy.nw,
				age = enemy.lastSeenAgo,
				radius = isCluster and 4000 or (isCore and 3600 or 2600),
			}
		end
	end
	return zones
end

function S.IsLocationThreatenedByEnemyCoreOrGroup(bot, loc, customRadius)
	if loc == nil then return false end
	local zones = S.GetEnemyCoreAndClusterZones(14.0)
	local safeEnemies = 0
	for _, enemy in pairs(State.enemies) do
		if not enemy.alive then
			safeEnemies = safeEnemies + 1
		elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
			if J.GetDistance(enemy.lastLoc, loc) >= 4500 then
				safeEnemies = safeEnemies + 1
			end
		end
	end
	if safeEnemies >= 4 then
		return false
	end
	for _, z in ipairs(zones) do
		if z.isCore or z.isCluster then
			local r = customRadius or (z.isCluster and 3200 or 2800)
			if J.GetDistance(loc, z.loc) <= r then
				return true
			end
		end
	end
	return false
end

-- Scores a candidate farm spot (lane front or neutral camp) for behind-game split-farming:
-- Higher = safer, further from enemy cores/groups, and better separated from our other farming cores!
function S.GetSafeFarmScore(bot, loc, isLane)
	if bot == nil or loc == nil then return -999999, false end
	S.UpdateTracker()
	local myTeam = GetTeam()
	local ourAnc = GetAncient(myTeam)
	local enAnc = GetAncient(GetOpposingTeam())
	local botPid = bot:GetPlayerID()
	local myPos = J.GetPosition(bot)
	local score = 0
	local isSafe = true

	-- 1. Avoid recently seen enemy cores & enemy clusters; reward opposite-quadrant farm so enemy whiffs!
	local zones = S.GetEnemyCoreAndClusterZones(18.0)
	for _, z in ipairs(zones) do
		local d = J.GetDistance(loc, z.loc)
		if (z.isCore or z.isCluster) and d < 2600 then
			score = score - 5200 - (2600 - d)
			if z.age <= 12.0 then
				isSafe = false
			end
		elseif d < z.radius then
			local mult = z.isCluster and 1.35 or (z.isCore and 1.15 or 0.65)
			score = score - (z.radius - d) * mult
		else
			-- Opposite side of map from enemy carry/group = huge safety & makes enemy rotations whiff
			local weight = (z.isCore or z.isCluster) and 0.48 or 0.20
			score = score + math.min(2400, (d - z.radius) * weight)
		end
	end

	-- 2. Split-farm spread: keep Pos 1 and Pos 2 in DIFFERENT safe quadrants!
	for pid, ally in pairs(State.allies) do
		if pid ~= botPid and ally.alive and ally.pos <= 3 then
			local allyFarmLoc = (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit.farmLocation) or ally.loc
			if allyFarmLoc ~= nil then
				local dAlly = J.GetDistance(loc, allyFarmLoc)
				if dAlly < 2400 then
					score = score - 2600 - (2400 - dAlly) * 0.5
					if ally.pos == 1 and myPos >= 2 then
						score = score - 1400
					end
				end
			end
		end
	end

	-- 3. Fog safety: penalize enemy-half farming when enemies are missing in fog; reward allied-half safety
	if ourAnc ~= nil and enAnc ~= nil then
		local dOur = J.GetDistance(loc, ourAnc:GetLocation())
		local dEn = J.GetDistance(loc, enAnc:GetLocation())
		local inEnemyHalf = dEn < dOur
		local missingAlive = 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastSeenAgo > 8.0 then
				missingAlive = missingAlive + 1
			end
		end
		if inEnemyHalf and missingAlive >= 2 then
			score = score - 2600
		elseif not inEnemyHalf and dOur >= 1800 and dOur <= 7400 then
			score = score + 850
		end
	end

	-- 4. Distance tie-breaker (prefer closer among equally safe opposite-quadrant options)
	local distBot = GetUnitToLocationDistance(bot, loc)
	score = score - distBot * (isLane and 0.28 or 0.35)
	return score, isSafe
end

-- Behind-game neutral camp selector: maximizes distance from enemy cores/clusters and splits Pos 1 vs Pos 2
function S.PickBestSafeNeutralCamp(bot, availableCampList)
	if bot == nil or availableCampList == nil or #availableCampList == 0 then return nil end
	local botLvl = bot:GetLevel()
	local bestCamp = nil
	local bestScore = -999999
	for _, camp in ipairs(availableCampList) do
		if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
			local loc = camp.cattr.location
			local isAncient = (camp.type == "ancient") or (J.Site ~= nil and J.Site.IsAncientCamp ~= nil and J.Site.IsAncientCamp(camp))
			if botLvl >= 10 or not isAncient then
				-- Never steal a camp another ally is already actively farming right next to
				local occupied = false
				for _, ally in pairs(J.GetAlliesNearLoc(loc, 850) or {}) do
					if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() and J.IsFarming(ally) then
						occupied = true
						break
					end
				end
				if not occupied then
					local sc, isSafe = S.GetSafeFarmScore(bot, loc, false)
					if isSafe and sc > bestScore then
						bestScore = sc
						bestCamp = camp
					end
				end
			end
		end
	end
	return bestCamp
end

-- Defensive observer ward scoring bonus when behind:
-- Prioritize own jungle entrances / triangle / river chokes watching enemy carry & group approach paths!
function S.GetDefensiveWardBonus(bot, spotLoc)
	if bot == nil or spotLoc == nil then return 0 end
	S.UpdateTracker()
	local myTeam = GetTeam()
	local ourAnc = GetAncient(myTeam)
	local enAnc = GetAncient(GetOpposingTeam())
	if ourAnc == nil or enAnc == nil then return 0 end

	local dOur = J.GetDistance(spotLoc, ourAnc:GetLocation())
	local dEn = J.GetDistance(spotLoc, enAnc:GetLocation())
	local inEnemyHalf = dEn < dOur
	local bonus = 0

	if not inEnemyHalf and dOur >= 2000 and dOur <= 7400 then
		bonus = bonus + 2200
	elseif inEnemyHalf and dEn < 4200 and not J.IsRealInvisible(bot) then
		-- Avoid suicidal deep enemy-half warding while behind
		bonus = bonus - 2600
	elseif inEnemyHalf then
		bonus = bonus + 400
	end

	-- Extra priority if spot guards the approach toward our split-farming Pos 1/2 carries or spots enemy cores!
	local zones = S.GetEnemyCoreAndClusterZones(20.0)
	for _, ally in pairs(State.allies) do
		if ally.alive and ally.pos <= 2 then
			local carryLoc = (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit.farmLocation) or ally.loc
			if carryLoc ~= nil then
				local dCarry = J.GetDistance(spotLoc, carryLoc)
				if dCarry >= 1100 and dCarry <= 3600 then
					bonus = bonus + 900
					-- Even higher if spot sits between a recently-seen enemy core/cluster and our carry!
					for _, z in ipairs(zones) do
						if z.isCore or z.isCluster then
							local dEnemyCarry = J.GetDistance(z.loc, carryLoc)
							local dSpotEnemy = J.GetDistance(spotLoc, z.loc)
							if dSpotEnemy < dEnemyCarry and dCarry < dEnemyCarry then
								bonus = bonus + 850
								break
							end
						end
					end
					break
				end
			end
		end
	end

	return bonus
end

-- True while at least one Pos 1 or Pos 2 carry still needs farm (not yet 6-slotted)
function S.HasActiveCarryFarmers()
	S.UpdateTracker()
	for _, ally in pairs(State.allies) do
		if ally.pos <= 2 and ally.nw < 24000 then
			if ally.alive or ally.reviveTime <= 18.0 then
				return true
			end
		end
	end
	return false
end

-- ============================================================================
-- 6. Coordinated 2-3 Hero Gank & Enemy Jungle Invasion Squad
-- ============================================================================
local function CountOtherEnemiesNear(targetPid, loc, radius)
	local c = 0
	for pid, enemy in pairs(State.enemies) do
		if pid ~= targetPid and enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 12.0 then
			if J.GetDistance(enemy.lastLoc, loc) <= radius then
				c = c + 1
			end
		end
	end
	return c
end

local function FindSmokeInAnySlot(unit)
	if unit == nil or unit:IsNull() then return nil, -1 end
	for i = 0, 8 do
		local it = unit:GetItemInSlot(i)
		if it ~= nil and not it:IsNull() and it:GetName() == 'item_smoke_of_deceit' then
			return it, i
		end
	end
	return nil, -1
end

local function ComputeSafeSmokeRallyLoc(squadList, targetLoc)
	local myTeam = GetTeam()
	local fountain = J.GetTeamFountain()
	local sx, sy, cnt = 0, 0, 0
	for _, pid in ipairs(squadList or {}) do
		local ally = State.allies[pid]
		if ally ~= nil and ally.alive and ally.loc ~= nil then
			sx = sx + ally.loc.x
			sy = sy + ally.loc.y
			cnt = cnt + 1
		end
	end
	local rally = (cnt > 0) and Vector(sx / cnt, sy / cnt, 128) or fountain
	-- Ensure smoke rally point is safely outside enemy hero & tower break range (>= 1450u)
	local unsafe = (targetLoc ~= nil and J.GetDistance(rally, targetLoc) < 1500)
	if not unsafe then
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 12.0 then
				if J.GetDistance(rally, enemy.lastLoc) < 1450 then
					unsafe = true
					break
				end
			end
		end
	end
	if not unsafe then
		local enTeam = GetOpposingTeam()
		for _, slot in ipairs({ TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1, TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
			local tw = GetTower(enTeam, slot)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(rally, tw:GetLocation()) < 1450 then
				unsafe = true
				break
			end
		end
	end
	if unsafe and fountain ~= nil then
		rally = J.VectorTowards(rally, fountain, 750)
	end
	return rally
end

local function BuildGankSquad(planKind, targetLoc, targetPower, behindMid, strictPos345)
	local candidates = {}
	local pos345Count = 0
	for pid, ally in pairs(State.allies) do
		if ally.alive and not ally.isHuman and ally.loc ~= nil
		and ally.hp >= 0.55 and ally.mp >= 0.25
		and not S.IsAssignedDefender(ally.unit) then
			if ally.pos >= 3 then
				pos345Count = pos345Count + 1
			end
		end
	end

	for pid, ally in pairs(State.allies) do
		if ally.alive and not ally.isHuman and ally.loc ~= nil
		and ally.hp >= 0.55 and ally.mp >= 0.25
		and not S.IsAssignedDefender(ally.unit) then
			local dist = J.GetDistance(ally.loc, targetLoc)
			local maxDist = (planKind == "space_push") and 7200 or (behindMid and 7800 or 6200)
			local allowThisRole = true
			if planKind == "space_push" then
				allowThisRole = (ally.pos >= 3)
			elseif behindMid or strictPos345 then
				-- Behind-game 3-man Pos 3/4/5 smoke-gank squad: NEVER pull Pos 1 out of split-farm;
				-- keep Pos 2 farming too whenever Pos 3/4/5 can form the 3-man squad (or Pos 2 isn't right next to a free kill).
				if ally.pos == 1 then
					allowThisRole = false
				elseif ally.pos == 2 and (strictPos345 or pos345Count >= 3 or planKind ~= "hunt_hero" or dist > 1800) then
					allowThisRole = false
				end
			end
			if allowThisRole and dist <= maxDist then
				local roleBonus = ((behindMid or strictPos345) and ally.pos >= 3) and 2.10
					or ((ally.pos == 2 or ally.pos == 3 or ally.pos == 4) and 1.25 or 1.0)
				local pwr = S.ComputeHeroPower(ally.nw, ally.level, ally.hp)
				local score = (pwr * roleBonus) / (1 + dist / 2800)
				candidates[#candidates + 1] = { pid = pid, ally = ally, power = pwr, dist = dist, score = score }
			end
		end
	end

	if #candidates < 2 then
		return nil, nil, 0
	end

	table.sort(candidates, function(a, b) return a.score > b.score end)

	local squad = {}
	local squadList = {}
	local squadBasePower = 0
	for i = 1, math.min(3, #candidates) do
		local c = candidates[i]
		squad[c.pid] = true
		squadList[#squadList + 1] = c.pid
		squadBasePower = squadBasePower + c.power
		local effPower = ApplyNumbersMultiplier(squadBasePower, #squadList, 1)
		-- When behind or space-pushing, prefer gathering all 3 (Pos 3/4/5) for full 1.44x chain-CC power
		if not behindMid and not strictPos345 and planKind ~= "space_push" and #squadList >= 2 and effPower >= targetPower * 1.25 then
			break
		end
	end

	local finalSquadPower = ApplyNumbersMultiplier(squadBasePower, #squadList, 1)
	-- 3-man chain-CC smoke squad can reliably pick off a lone higher-NW split-pusher (0.72 gate vs 1.05 for 2-man)
	local requiredPowerRatio = (#squadList >= 3) and ((behindMid or strictPos345) and 0.72 or 0.80) or 1.05
	if #squadList < 2 or (planKind ~= "space_push" and finalSquadPower < targetPower * requiredPowerRatio) then
		return nil, nil, 0
	end
	return squad, squadList, finalSquadPower
end

local function RefreshGankPlan(bot)
	local now = DotaTime()
	if now - State.lastGankPlanEval < 1.5 then
		return State.gankPlan
	end
	State.lastGankPlanEval = now
	S.UpdateTracker()

	local turbo = IsTurbo()
	local minGankTime = turbo and (5.5 * 60) or (8 * 60)
	if now < minGankTime then
		State.gankPlan = nil
		return nil
	end

	-- Don't peel off from Tormentor, Roshan, active committed team push campaign, or base defense
	if S.GetTormentorLockLevel() ~= "none"
	or S.IsRoshanCommitted()
	or (State.pushCampaign ~= nil and State.pushCampaign.active) then
		State.gankPlan = nil
		return nil
	end

	local myTeam = GetTeam()
	local ourAncient = GetAncient(myTeam)
	local enemyAncient = GetAncient(GetOpposingTeam())
	if ourAncient == nil or enemyAncient == nil then
		State.gankPlan = nil
		return nil
	end
	if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
	or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2600) >= 1 then
		State.gankPlan = nil
		return nil
	end

	-- Keep existing gank plan sticky (prevents entering and immediately exiting!)
	local plan = State.gankPlan
	if plan ~= nil then
		local aliveSquadCount = 0
		for _, pid in ipairs(plan.squadList) do
			local ally = State.allies[pid]
			if ally ~= nil and ally.alive and ally.hp >= 0.35 then
				aliveSquadCount = aliveSquadCount + 1
			end
		end
		if now > plan.expiresAt or aliveSquadCount < 2 then
			plan = nil
		elseif plan.kind == "hunt_hero" then
			local target = State.enemies[plan.targetPid]
			if target == nil or not target.alive or target.lastLoc == nil or target.lastSeenAgo > 16.0 then
				plan = nil
			elseif CountOtherEnemiesNear(plan.targetPid, target.lastLoc, 1800) >= 2 then
				-- Target grouped up with 2+ allies -> abort gank (group counters gank!)
				plan = nil
			else
				plan.targetLoc = target.lastLoc
			end
		elseif plan.kind == "space_push" then
			if plan.lane == nil or S.IsLaneRazed(plan.lane) or S.GetLaneTier(plan.lane) >= 3 then
				plan = nil
			else
				local lf = GetLaneFrontLocation(myTeam, plan.lane, 0)
				local enemiesNearLane = 0
				for _, enemy in pairs(State.enemies) do
					if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
						if J.GetDistance(enemy.lastLoc, lf) <= 2500 then
							enemiesNearLane = enemiesNearLane + 1
						end
					end
				end
				if enemiesNearLane >= 2 then
					plan = nil
				else
					plan.targetLoc = lf
				end
			end
		elseif plan.kind == "invade_jungle" then
			local reachedCount = 0
			for _, pid in ipairs(plan.squadList) do
				local ally = State.allies[pid]
				if ally ~= nil and ally.alive and ally.loc ~= nil then
					if J.GetDistance(ally.loc, plan.targetLoc) <= 500 then
						reachedCount = reachedCount + 1
					end
				end
			end
			if reachedCount >= 1 and (now - plan.createdAt) >= 8.0 then
				plan = nil
			end
		end
		if plan ~= nil then
			State.gankPlan = plan
			return plan
		end
	end

	local behindMid = S.IsTeamBehind()
	local teamPower = S.EvaluateTeamCombatPower()
	local chosen = nil

	-- Priority A: Visible / recently seen isolated hero or 4-1 split-pusher!
	-- When enemies split 4-1, prioritize assembling a Pos 3/4/5 3-man smoke gank squad to punish the lone hero!
	local bestTarget = nil
	local bestScore = -1
	local bestIs41Split = false
	for pid, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 10.0 then
			local distToEnemyBase = J.GetDistance(enemy.lastLoc, enemyAncient:GetLocation())
			if distToEnemyBase > 3200 then
				local nearbyEnemyAllies = CountOtherEnemiesNear(pid, enemy.lastLoc, 2200)
				if nearbyEnemyAllies <= 1 then
					local farVisibleEnemies = 0
					for oPid, other in pairs(State.enemies) do
						if oPid ~= pid and other.alive and other.lastLoc ~= nil and (other.lastLoc.x ~= 0 or other.lastLoc.y ~= 0) and other.lastSeenAgo <= 12.0 then
							if J.GetDistance(other.lastLoc, enemy.lastLoc) >= 3400 then
								farVisibleEnemies = farVisibleEnemies + 1
							end
						end
					end
					local is41Split = (nearbyEnemyAllies == 0) and (farVisibleEnemies >= 2)
					local splitMul = is41Split and 1.70 or (nearbyEnemyAllies == 0 and 1.35 or 0.85)
					local score = math.max(2500, enemy.nw) * splitMul
					if score > bestScore then
						bestScore = score
						bestTarget = enemy
						bestIs41Split = is41Split
					end
				end
			end
		end
	end
	if bestTarget ~= nil then
		local tPower = S.ComputeHeroPower(bestTarget.nw, bestTarget.level, math.max(0.5, bestTarget.hp))
		local strict345 = behindMid or bestIs41Split
		local sq, sqList, sqPow = BuildGankSquad("hunt_hero", bestTarget.lastLoc, tPower, behindMid, strict345)
		if sq ~= nil then
			chosen = {
				kind = "hunt_hero",
				lane = nil,
				targetPid = bestTarget.pid,
				targetLoc = bestTarget.lastLoc,
				targetPower = tPower,
				squad = sq,
				squadList = sqList,
				squadPower = sqPow,
				is41Split = bestIs41Split,
			}
		end
	end

	-- Priority B (Fall-through!): Pos 3/4/5 group-pressure an opposite empty outer lane (T1/T2)
	-- when 2+ enemies are dead or showing far away, forcing rotations to make space for Pos 1/2!
	if chosen == nil and (behindMid or teamPower.ratio < 0.98) then
		local visibleLocs = {}
		local deadEnemies = 0
		for _, enemy in pairs(State.enemies) do
			if not enemy.alive then
				deadEnemies = deadEnemies + 1
			elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
				visibleLocs[#visibleLocs + 1] = enemy.lastLoc
			end
		end
		if (#visibleLocs + deadEnemies) >= 2 then
			local bestLane = nil
			local bestLaneLoc = nil
			local bestMinEnemyDist = -1
			for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
				local tier = S.GetLaneTier(ln)
				if tier <= 2 then
					local lf = GetLaneFrontLocation(myTeam, ln, 0)
					local minD = 99999
					local awayCount = deadEnemies
					for _, eloc in ipairs(visibleLocs) do
						local d = J.GetDistance(lf, eloc)
						if d < minD then minD = d end
						if d >= 3400 then awayCount = awayCount + 1 end
					end
					if awayCount >= 2 and minD >= 3200 and minD > bestMinEnemyDist then
						bestMinEnemyDist = minD
						bestLane = ln
						bestLaneLoc = lf
					end
				end
			end
			if bestLane ~= nil and bestLaneLoc ~= nil then
				local sq, sqList, sqPow = BuildGankSquad("space_push", bestLaneLoc, 1, behindMid)
				if sq ~= nil then
					chosen = {
						kind = "space_push",
						lane = bestLane,
						targetPid = nil,
						targetLoc = bestLaneLoc,
						targetPower = 1,
						squad = sq,
						squadList = sqList,
						squadPower = sqPow,
					}
				end
			end
		end
	end

	-- Priority C (Fall-through!): Enemy jungle invasion sweep (3-2 gank squad for behind team OR offensive sweep!)
	-- Behind teams explicitly use Pos 3/4/5 to hunt enemy farmers in enemy jungle while Pos 1/2 farm own jungle safely.
	if chosen == nil and (behindMid or teamPower.ratio >= 0.85) then
		local invadeStart = turbo and (8 * 60) or (11 * 60)
		local invadeCD = behindMid and 35.0 or 55.0
		local missingAlive = 0
		local maxMissingPower = 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastSeenAgo >= 6.0 then
				missingAlive = missingAlive + 1
				local p = S.ComputeHeroPower(enemy.nw, enemy.level, 1.0)
				if p > maxMissingPower then maxMissingPower = p end
			end
		end
		if now >= invadeStart and missingAlive >= 1 and (now - State.lastJungleInvadeAt) >= invadeCD then
			local spots = (myTeam == TEAM_RADIANT) and DIRE_JUNGLE_SPOTS or RADIANT_JUNGLE_SPOTS
			local spot = spots[RandomInt(1, #spots)]
			local tPower = math.max(maxMissingPower, 7000)
			local sq, sqList, sqPow = BuildGankSquad("invade_jungle", spot, tPower, behindMid)
			if sq ~= nil and (not behindMid or #sqList >= 3) then
				State.lastJungleInvadeAt = now
				chosen = {
					kind = "invade_jungle",
					lane = nil,
					targetPid = nil,
					targetLoc = spot,
					targetPower = tPower,
					squad = sq,
					squadList = sqList,
					squadPower = sqPow,
				}
			end
		end
	end

	if chosen == nil then
		State.gankPlan = nil
		return nil
	end

	-- Detect Smoke of Deceit carrier inside the squad so 3-man Pos 3/4/5 squad rallies & pops smoke safely!
	local smokeCarrierPid = nil
	local alreadySmoked = false
	if chosen.kind ~= "space_push" then
		for _, mPid in ipairs(chosen.squadList or {}) do
			local mate = State.allies[mPid]
			if mate ~= nil and mate.unit ~= nil and not mate.unit:IsNull() then
				if mate.unit:HasModifier('modifier_smoke_of_deceit') then
					alreadySmoked = true
				end
				if smokeCarrierPid == nil then
					local smokeIt = FindSmokeInAnySlot(mate.unit)
					if smokeIt ~= nil then
						smokeCarrierPid = mPid
					end
				end
			end
		end
	end
	local wantSmoke = (smokeCarrierPid ~= nil) and (not alreadySmoked) and (behindMid or chosen.is41Split or #(chosen.squadList or {}) >= 3)
	local smokeRallyLoc = wantSmoke and ComputeSafeSmokeRallyLoc(chosen.squadList, chosen.targetLoc) or nil

	State.gankPlan = {
		kind = chosen.kind,
		lane = chosen.lane,
		targetPid = chosen.targetPid,
		targetLoc = chosen.targetLoc,
		targetPower = chosen.targetPower,
		squad = chosen.squad,
		squadList = chosen.squadList,
		squadPower = chosen.squadPower,
		is41Split = chosen.is41Split == true,
		wantSmoke = wantSmoke,
		smokeCarrierPid = smokeCarrierPid,
		smokeRallyLoc = smokeRallyLoc,
		smokePopped = alreadySmoked,
		smokeWaitUntil = wantSmoke and (now + 10.5) or -1,
		createdAt = now,
		expiresAt = now + (wantSmoke and 34.0 or (chosen.kind == "space_push" and 30.0 or (chosen.kind == "hunt_hero" and 24.0 or 20.0))),
	}

	if chosen.kind == "space_push" and chosen.lane ~= nil then
		local fmt = Localization.Get('say_space_push')
		if fmt then
			SendTeamChatOnce(bot, 'space_push_call', string.format(fmt, GetLaneDisplayName(chosen.lane)), 55)
		end
	elseif wantSmoke then
		local smokeMsg = Localization.Get('say_smoke_gank_squad') or Localization.Get('say_gank_squad')
		if smokeMsg then
			SendTeamChatOnce(bot, 'gank_squad_call', smokeMsg, 50)
		end
	else
		local gankMsg = Localization.Get('say_gank_squad')
		if gankMsg then
			SendTeamChatOnce(bot, 'gank_squad_call', gankMsg, 50)
		end
	end

	return State.gankPlan
end

function S.GetBotGankOrder(bot)
	if bot == nil or not bot:IsAlive() then
		return { active = false, desire = 0 }
	end
	local plan = RefreshGankPlan(bot)
	if plan == nil then
		return { active = false, desire = 0 }
	end
	local pid = bot:GetPlayerID()
	if not plan.squad[pid] then
		return { active = false, desire = 0 }
	end
	if J.GetHP(bot) < 0.42 then
		return { active = false, desire = 0 }
	end

	local now = DotaTime()
	local isSmoked = bot:HasModifier('modifier_smoke_of_deceit')
	if isSmoked then
		plan.smokePopped = true
	else
		for _, matePid in ipairs(plan.squadList) do
			local mate = State.allies[matePid]
			if mate ~= nil and mate.unit ~= nil and not mate.unit:IsNull() and mate.unit:HasModifier('modifier_smoke_of_deceit') then
				plan.smokePopped = true
				break
			end
		end
	end

	local distToTarget = GetUnitToLocationDistance(bot, plan.targetLoc)
	local squadmatesNear = 0
	for _, matePid in ipairs(plan.squadList) do
		if matePid ~= pid then
			local mate = State.allies[matePid]
			if mate ~= nil and mate.alive and mate.loc ~= nil then
				if J.GetDistance(bot:GetLocation(), mate.loc) <= 1600 then
					squadmatesNear = squadmatesNear + 1
				end
			end
		end
	end

	local smokeActive = (plan.wantSmoke == true) and (not plan.smokePopped) and (now <= (plan.smokeWaitUntil or -1))
	local rallyCenter = plan.smokeRallyLoc
	if plan.smokeCarrierPid ~= nil then
		local carrier = State.allies[plan.smokeCarrierPid]
		if carrier ~= nil and carrier.alive and carrier.loc ~= nil then
			-- Re-anchor rally around smoke carrier if carrier is already outside enemy vision
			if J.GetDistance(carrier.loc, plan.targetLoc) >= 1450 then
				rallyCenter = carrier.loc
			end
		else
			smokeActive = false
		end
	end

	local squadNearCarrier = 0
	if rallyCenter ~= nil then
		for _, matePid in ipairs(plan.squadList) do
			local mate = State.allies[matePid]
			if mate ~= nil and mate.alive and mate.loc ~= nil and J.GetDistance(mate.loc, rallyCenter) <= 1050 then
				squadNearCarrier = squadNearCarrier + 1
			end
		end
	end

	local shouldWaitForSquad = (distToTarget < 1300) and (squadmatesNear == 0)
	local desire = (plan.kind == "hunt_hero") and (smokeActive and 0.82 or 0.78) or (plan.kind == "space_push" and 0.74 or 0.68)

	return {
		active = true,
		kind = plan.kind,
		lane = plan.lane,
		targetPid = plan.targetPid,
		targetLoc = plan.targetLoc,
		shouldWaitForSquad = shouldWaitForSquad,
		squadCount = #plan.squadList,
		wantSmoke = smokeActive,
		smokeCarrierPid = plan.smokeCarrierPid,
		smokeRallyLoc = rallyCenter,
		squadNearCarrier = squadNearCarrier,
		isSmoked = isSmoked,
		is41Split = plan.is41Split == true,
		isBehind = S.IsTeamBehind(),
		desire = desire,
	}
end

function S.IsInGankSquad(bot)
	if bot == nil or State.gankPlan == nil then return false end
	if DotaTime() > State.gankPlan.expiresAt then return false end
	return State.gankPlan.squad[bot:GetPlayerID()] == true
end

-- ============================================================================
-- 7. Tormentor State Machine (60s pre-stage, <50% heal, >=3 gather, hard/soft locks)
-- ============================================================================
local function GetTormentorCornerForTime(t)
	local cycle = (math.max(0, t)) % 600
	return (cycle < 300) and "day" or "night"
end

local function ScanLiveTormentor()
	local now = DotaTime()
	if now - State.tormentorLastScan < 0.5 and State.tormentorUnit ~= nil then
		if J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive() then
			return State.tormentorUnit
		end
		State.tormentorUnit = nil
	end
	State.tormentorLastScan = now

	local live = nil
	for _, u in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS) or {}) do
		if u ~= nil and not u:IsNull() and u:IsAlive() and string.find(u:GetUnitName(), 'miniboss') then
			live = u
			break
		end
	end
	if live == nil then
		for _, u in pairs(GetUnitList(UNIT_LIST_ALL) or {}) do
			if u ~= nil and not u:IsNull() and u:IsAlive() and string.find(u:GetUnitName(), 'miniboss') then
				live = u
				break
			end
		end
	end
	if live ~= nil then
		State.tormentorUnit = live
		State.tormentorLastLiveLoc = live:GetLocation()
		State.tormentorSeenAliveThisCycle = true
	end
	return live
end

local function GetTeamWaitingLoc(corner)
	local myTeam = GetTeam()
	if corner == "day" then
		return (myTeam == TEAM_RADIANT) and TORMENTOR_DAY_WAIT_RADIANT or TORMENTOR_DAY_WAIT_DIRE
	end
	return (myTeam == TEAM_RADIANT) and TORMENTOR_NIGHT_WAIT_RADIANT or TORMENTOR_NIGHT_WAIT_DIRE
end

local ALL_TOWER_SLOTS = {
	TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3,
	TOWER_MID_1, TOWER_MID_2, TOWER_MID_3,
	TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3,
	TOWER_BASE_1, TOWER_BASE_2,
}

-- Find the closest standing allied tower to `targetLoc` as the team staging rally point.
-- Returns (stagingLoc, towerSlot) so callers can name the exact tower (e.g. 上路2塔) in team chat.
local function GetNearestAlliedTowerStagingLoc(targetLoc)
	local myTeam = GetTeam()
	local bestTower = nil
	local bestSlot = nil
	local bestDist = 999999
	for _, slot in ipairs(ALL_TOWER_SLOTS) do
		local tw = GetTower(myTeam, slot)
		if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
			local d = J.GetDistance(tw:GetLocation(), targetLoc)
			if d < bestDist then
				bestDist = d
				bestTower = tw
				bestSlot = slot
			end
		end
	end
	if bestTower ~= nil then
		return J.VectorTowards(bestTower:GetLocation(), targetLoc, 220), bestSlot
	end
	local anc = GetAncient(myTeam)
	if anc ~= nil then
		return anc:GetLocation(), nil
	end
	return targetLoc, nil
end

-- Shared fountain-refill check for BOTH Tormentor & Roshan:
-- If HP < 50% OR MP < 50% (ignoring manaless heroes/Huskar) during gather phase or while not already
-- inside the objective pit, return to fountain and refill to >= 88% HP & >= 85% MP before moving/TPing!
local function CheckBotNeedsFountainRefill(bot, flagTable, objLoc, isGatherPhase)
	if bot == nil or bot:IsNull() then return false end
	local pid = bot:GetPlayerID()
	local hp = J.GetHP(bot)
	local hasMana = (bot:GetMaxMana() or 0) > 10 and bot:GetUnitName() ~= 'npc_dota_hero_huskar'
	local mp = hasMana and J.GetMP(bot) or 1.0
	local distToObj = GetUnitToLocationDistance(bot, objLoc)

	if (isGatherPhase or distToObj > 1500) and (hp < 0.50 or mp < 0.50) then
		flagTable[pid] = true
	elseif flagTable[pid] and hp >= 0.88 and (not hasMana or mp >= 0.85) then
		flagTable[pid] = false
	end
	return flagTable[pid] == true
end

local function ResolveTormentorLocations(nextSpawn, now)
	local clockCorner = GetTormentorCornerForTime(math.max(now, nextSpawn) + 1.0)
	if State.tormentorLastClockCorner ~= nil and State.tormentorLastClockCorner ~= clockCorner then
		-- Living Tormentor teleports between Top-Left (Night) and Bot-Right (Day) every 5-min boundary!
		State.tormentorPitOverride = nil
		State.tormentorTriedAltPit = false
		State.tormentorUnit = nil
		State.tormentorLastLiveLoc = nil
		State.tormentorEmptyPitSightSince = nil
	end
	State.tormentorLastClockCorner = clockCorner

	local live = ScanLiveTormentor()
	if live ~= nil then
		local loc = live:GetLocation()
		local corner = (loc.x >= 0) and "day" or "night"
		local stLoc, stSlot = GetNearestAlliedTowerStagingLoc(loc)
		return loc, stLoc, GetTeamWaitingLoc(corner), live, stSlot
	end

	local corner = State.tormentorPitOverride or clockCorner
	local pitLoc = (corner == "day") and TORMENTOR_DAY_LOC or TORMENTOR_NIGHT_LOC
	local stLoc, stSlot = GetNearestAlliedTowerStagingLoc(pitLoc)
	return pitLoc, stLoc, GetTeamWaitingLoc(corner), nil, stSlot
end

-- Exact 7.42 VPK Tormentor combat model (scripts/npc/npc_units.txt + npc_abilities.txt):
--   * npc_dota_miniboss:  StatusHealth = 1 (GetHP stays 1.0 until shield breaks!), ArmorPhysical = 20, MagicalResistance = 55%
--   * Unyielding Shield:  4000 + 50/min(since 15m) HP; regen 20 + 5/min HP/s
--   * Reflect:            15% + 1.5%/min (+5%/kill, cap +30%) of ALL PRE-MITIGATION incoming damage split as magical across heroes in 1200u
--   * The Shining Aura:   20 + 2/min(since 15m) raw magical DPS to EACH hero within 1000u (active while taking damage)
local TORMENTOR_PROC_HEROES = {
	npc_dota_hero_ursa = 1.30,
	npc_dota_hero_troll_warlord = 1.22,
	npc_dota_hero_templar_assassin = 1.22,
	npc_dota_hero_phantom_assassin = 1.18,
	npc_dota_hero_huskar = 1.22,
	npc_dota_hero_meepo = 1.25,
	npc_dota_hero_slardar = 1.15,
	npc_dota_hero_nevermore = 1.15,
	npc_dota_hero_alchemist = 1.15,
	npc_dota_hero_clinkz = 1.18,
	npc_dota_hero_drow_ranger = 1.15,
	npc_dota_hero_luna = 1.15,
	npc_dota_hero_sniper = 1.12,
	npc_dota_hero_terrorblade = 1.22,
	npc_dota_hero_leshrac = 1.15,
	npc_dota_hero_lone_druid = 1.20,
}

local function UnitHasAnyItem(unit, names)
	if unit == nil or unit:IsNull() or not unit.GetItemInSlot then return false end
	for slot = 0, 5 do
		local item = unit:GetItemInSlot(slot)
		if item ~= nil and item.GetName then
			local n = item:GetName()
			if names[n] then return true end
		end
	end
	return false
end

local PROC_DPS_ITEMS = {
	item_greater_crit = true,
	item_monkey_king_bar = true,
	item_bloodthorn = true,
	item_mjollnir = true,
	item_maelstrom = true,
	item_lesser_crit = true,
	item_desolator = true,
	item_butterfly = true,
	item_moon_shard = true,
}

local LIFESTEAL_ITEMS = {
	item_satanic = 0.25,
	item_mask_of_madness = 0.18,
	item_vladmir = 0.12,
	item_lifesteal = 0.14,
	item_paladin_sword = 0.14,
}

local function ComputeSquadArmorAndMagicReduction(units)
	local armorRed = 0.0
	local magicResRed = 0.0
	local teamHealPerSec = 0.0
	local hasDeso, hasAC, hasSolar, hasBlight = false, false, false, false
	local hasVlad, hasPipe, hasMek = false, false, false

	for i = 1, #units do
		local u = units[i]
		if u ~= nil and not u:IsNull() then
			local uName = (u.GetUnitName and u:GetUnitName()) or ""
			if uName == "npc_dota_hero_elder_titan" then
				local ab = u.GetAbilityByName and u:GetAbilityByName("elder_titan_natural_order") or nil
				local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 1
				if lv > 0 then
					-- Natural Order removes 40/60/80/100% of Tormentor's 20 base armor & 55% base MR (weighted by uptime)
					local pct = math.min(1.0, 0.20 + 0.20 * lv) * 0.65
					armorRed = armorRed + 20.0 * pct
					magicResRed = magicResRed + 0.55 * pct
				end
			elseif uName == "npc_dota_hero_slardar" then
				local ab = u.GetAbilityByName and u:GetAbilityByName("slardar_amplify_damage") or nil
				local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 0
				if lv > 0 then armorRed = armorRed + (6.0 + lv * 4.0) end
			elseif uName == "npc_dota_hero_templar_assassin" or uName == "npc_dota_hero_nevermore"
			or uName == "npc_dota_hero_dazzle" or uName == "npc_dota_hero_vengefulspirit" then
				armorRed = armorRed + 4.5
			end

			if uName == "npc_dota_hero_juggernaut" or uName == "npc_dota_hero_witch_doctor"
			or uName == "npc_dota_hero_dazzle" or uName == "npc_dota_hero_abaddon"
			or uName == "npc_dota_hero_omniknight" or uName == "npc_dota_hero_necrolyte" then
				teamHealPerSec = teamHealPerSec + 7.0
			end

			if u.GetItemInSlot then
				for slot = 0, 5 do
					local item = u:GetItemInSlot(slot)
					if item ~= nil and item.GetName then
						local n = item:GetName()
						if n == "item_desolator" then hasDeso = true
						elseif n == "item_assault" then hasAC = true
						elseif n == "item_solar_crest" or n == "item_medallion_of_courage" then hasSolar = true
						elseif n == "item_blight_stone" then hasBlight = true
						elseif n == "item_vladmir" then hasVlad = true
						elseif n == "item_pipe" then hasPipe = true
						elseif n == "item_mekansm" or n == "item_guardian_greaves" then hasMek = true
						end
					end
				end
			end
		end
	end

	if hasDeso then armorRed = armorRed + 6.0 end
	if hasAC then armorRed = armorRed + 5.0 end
	if hasSolar then armorRed = armorRed + 4.0 end
	if hasBlight and not hasDeso then armorRed = armorRed + 2.0 end
	if hasPipe then teamHealPerSec = teamHealPerSec + 14.0 end
	if hasMek then teamHealPerSec = teamHealPerSec + 12.0 end
	if hasVlad then teamHealPerSec = teamHealPerSec + 4.0 end

	local effArmor = math.max(-6.0, 20.0 - math.min(24.0, armorRed))
	local physMult = 1.0 - (0.06 * effArmor) / (1.0 + 0.06 * math.abs(effArmor))
	local effMagicRes = math.max(0.10, 0.55 - math.min(0.45, magicResRed))
	local magicMult = 1.0 - effMagicRes
	return physMult, magicMult, math.min(35.0, teamHealPerSec), hasVlad
end

local function GetHeroTormentorAutoDPS(unit)
	if unit == nil or unit:IsNull() then return 0 end
	local dmg = (unit.GetAttackDamage and unit:GetAttackDamage()) or 70
	local spa = (unit.GetSecondsPerAttack and unit:GetSecondsPerAttack()) or 1.4
	if spa == nil or spa <= 0.12 then spa = 1.4 end
	return dmg / spa
end

local function GetHeroTormentorRawAndEffDPS(unit, physMult, magicMult)
	if unit == nil or unit:IsNull() then return 0, 0, 0 end
	local rawAuto = GetHeroTormentorAutoDPS(unit)
	local uName = (unit.GetUnitName and unit:GetUnitName()) or ""
	local procMult = TORMENTOR_PROC_HEROES[uName] or 1.0
	if UnitHasAnyItem(unit, PROC_DPS_ITEMS) then
		procMult = procMult * 1.12
	end
	rawAuto = rawAuto * math.min(1.42, procMult)

	-- Conservative sustained spell contribution (most heroes right-click Tormentor and cast only 1-2 low-CD spells)
	local lvl = (unit.GetLevel and unit:GetLevel()) or 8
	local rawSpell = 6.0 + lvl * 1.1
	local rawTotal = rawAuto + rawSpell
	local effTotal = rawAuto * physMult + rawSpell * magicMult

	-- Personal lifesteal credit against Tormentor
	local lifestealPct = 0.0
	if unit.GetItemInSlot then
		for slot = 0, 5 do
			local item = unit:GetItemInSlot(slot)
			if item ~= nil and item.GetName then
				local ls = LIFESTEAL_ITEMS[item:GetName()]
				if ls and ls > lifestealPct then lifestealPct = ls end
			end
		end
	end
	return rawTotal, effTotal, rawAuto * physMult * lifestealPct
end

local function GetHeroTormentorEffectiveDPS(unit)
	if unit == nil or unit:IsNull() then return 0 end
	-- Baseline 20 Armor (0.4545x) & 55% Magic Res (0.45x) for quick single-unit estimates
	local _, effDps = GetHeroTormentorRawAndEffDPS(unit, 0.4545, 0.45)
	return effDps
end

local function GetTormentorStatsAtTime(now, turbo)
	local m = math.max(15.0, (turbo and (now * 2.0) or now) / 60.0)
	local mSinceSpawn = math.max(0.0, m - 15.0)
	local kills = State.tormentorKilledCount or 0
	return {
		shieldMax = 4000.0 + 50.0 * mSinceSpawn,
		shieldRegen = 20.0 + 5.0 * m,
		reflectPct = 0.15 + 0.015 * m + math.min(0.30, 0.05 * kills),
		auraDps = 20.0 + 2.0 * mSinceSpawn,
	}
end

-- Exact 7.42 iterative peel-off Tormentor combat simulator (0.5s timestep):
--   1. Reflects PRE-MITIGATION (raw) damage split across currently active attackers (NOT post-armor shield damage!).
--   2. Adds The Shining aura (20 + 2/min raw magic DPS) to EVERY active attacker.
--   3. Models peel-off snowballing: when a squishy hero drops to `peelPct` HP and steps out, remaining heroes
--      both lose that hero's DPS (lengthening kill time & shield regen!) AND take a larger share of Reflect!
--   4. Requires comfortable safety margin before committing (`relaxed == false`: zero peel-offs, >=26% min end HP, <=17.5s).
local function SimulateTormentorFight(units, remShield, useFullHp, now, turbo, relaxed, dpsScale)
	local stats = GetTormentorStatsAtTime(now, turbo)
	local count = (units ~= nil) and #units or 0
	if count < (relaxed and 2 or 3) then
		return {
			canKill = false,
			reason = "too_few_heroes",
			killSec = 999,
			netDps = 0,
			effDps = 0,
			rawDps = 0,
			peeledCount = 0,
			survivors = count,
			minEndHpPct = 0,
			stats = stats,
		}
	end

	local physMult, magicMult, teamHealPerSec, hasVlad = ComputeSquadArmorAndMagicReduction(units)
	local scale = (dpsScale ~= nil and dpsScale > 0) and dpsScale or 1.0
	local peelPct = relaxed and 0.19 or 0.26
	local maxSimSec = relaxed and 23.0 or 17.5
	local minNetDps = relaxed and 45.0 or 85.0

	local fighters = {}
	local initEffDps = 0.0
	local initRawDps = 0.0
	for i = 1, count do
		local u = units[i]
		local rawDps, effDps, selfLs = GetHeroTormentorRawAndEffDPS(u, physMult, magicMult)
		rawDps = rawDps * scale
		effDps = effDps * scale
		if hasVlad and selfLs < (rawDps * physMult * 0.10) then
			selfLs = rawDps * physMult * 0.10
		end
		local maxHp = (u.GetMaxHealth and u:GetMaxHealth()) or 1100
		if maxHp < 200 then maxHp = 1100 end
		local curHp = useFullHp and (maxHp * 0.92) or ((u.GetHealth and u:GetHealth()) or maxHp)
		local mr = (u.GetMagicResist and u:GetMagicResist()) or 0.25
		mr = ClampNum(mr, 0.15, 0.80)
		local regen = (u.GetHealthRegen and u:GetHealthRegen()) or 4.0
		if regen < 0 then regen = 0 end
		initEffDps = initEffDps + effDps
		initRawDps = initRawDps + rawDps
		fighters[i] = {
			maxHp = maxHp,
			hp = curHp,
			peelHp = maxHp * peelPct,
			magicMult = 1.0 - mr,
			sustain = regen + selfLs + (teamHealPerSec / count),
			rawDps = rawDps,
			effDps = effDps,
			peeled = (curHp <= maxHp * peelPct),
		}
	end

	local simShield = remShield or stats.shieldMax
	local dt = 0.5
	local elapsed = 0.0
	local failReason = nil
	local peeledCount = 0
	for i = 1, count do
		if fighters[i].peeled then peeledCount = peeledCount + 1 end
	end

	while elapsed < maxSimSec and simShield > 0 do
		local activeCount = 0
		local activeRaw = 0.0
		local activeEff = 0.0
		for i = 1, count do
			local f = fighters[i]
			if not f.peeled then
				activeCount = activeCount + 1
				activeRaw = activeRaw + f.rawDps
				activeEff = activeEff + f.effDps
			end
		end

		if activeCount < (relaxed and 2 or 3) then
			failReason = "hp_peel_cascade"
			break
		end

		local netDps = activeEff - stats.shieldRegen
		if netDps < minNetDps then
			failReason = "dps_too_low"
			break
		end

		simShield = simShield - netDps * dt
		elapsed = elapsed + dt
		if simShield <= 0 then
			break
		end

		-- Reflect splits PRE-MITIGATION incoming damage across active heroes in 1200u; Shining hits each hero
		local rawMagicEach = ((stats.reflectPct * activeRaw) / activeCount + stats.auraDps) * dt
		for i = 1, count do
			local f = fighters[i]
			if not f.peeled then
				local netDmg = math.max(0.0, rawMagicEach * f.magicMult - f.sustain * dt)
				f.hp = f.hp - netDmg
				if f.hp <= f.peelHp then
					f.peeled = true
					peeledCount = peeledCount + 1
				end
			end
		end
	end

	local survivors = 0
	local minEndHpPct = 1.0
	for i = 1, count do
		local f = fighters[i]
		local pct = math.max(0.0, f.hp / f.maxHp)
		if pct < minEndHpPct then minEndHpPct = pct end
		if not f.peeled then survivors = survivors + 1 end
	end

	if simShield > 0 and failReason == nil then
		failReason = "kill_too_slow"
	end

	local canKill = false
	if simShield <= 0 then
		if relaxed then
			canKill = (survivors >= 2) and (peeledCount <= math.max(1, math.floor((count - 1) / 2)))
		else
			local countOk = (count >= 4) or (count >= 3 and elapsed <= 12.0 and minEndHpPct >= 0.34)
			canKill = countOk and (peeledCount == 0) and (minEndHpPct >= 0.26)
			if not canKill then
				failReason = (peeledCount > 0 or minEndHpPct < 0.26) and "hp_margin_low" or "need_more_allies"
			end
		end
	end

	return {
		canKill = canKill,
		reason = canKill and "ok" or (failReason or "cannot_kill"),
		killSec = elapsed,
		netDps = initEffDps - stats.shieldRegen,
		effDps = initEffDps,
		rawDps = initRawDps,
		peeledCount = peeledCount,
		survivors = survivors,
		minEndHpPct = minEndHpPct,
		stats = stats,
	}
end

S.GetTormentorStatsAtTime = GetTormentorStatsAtTime
S.SimulateTormentorFight = SimulateTormentorFight

-- Backward-compatible wrapper around SimulateTormentorFight
local function EvaluateTormentorSquadCanKill(units, remShield, useMaxHp, now, turbo, relaxed, overrideEffDps)
	local scale = 1.0
	if overrideEffDps ~= nil and overrideEffDps > 0 and units ~= nil and #units > 0 then
		local physMult, magicMult = ComputeSquadArmorAndMagicReduction(units)
		local rawEff = 0
		for i = 1, #units do
			local _, e = GetHeroTormentorRawAndEffDPS(units[i], physMult, magicMult)
			rawEff = rawEff + e
		end
		if rawEff > 10 then
			scale = ClampNum(overrideEffDps / rawEff, 0.70, 1.30)
		end
	end
	local sim = SimulateTormentorFight(units, remShield, useMaxHp, now, turbo, relaxed, scale)
	return sim.canKill, sim.stats, sim.netDps, sim
end

-- Entry gate: can our full team (alive or reviving <= 25s, after fountain refill) comfortably kill Tormentor?
-- Also checks if bots alone can kill it without the human player (`State.tormentorNeedsHuman`).
-- Uses an EMA on team effective DPS + entry/exit hysteresis (`relaxed`) so temporary buffs never flap!
local function EvaluateTeamTormentorReadiness(now, turbo, relaxed)
	local allUnits = {}
	local botUnits = {}
	local humanAliveOrSoon = false
	for _, ally in pairs(State.allies) do
		if ally.unit ~= nil and not ally.unit:IsNull() and (ally.alive or ally.reviveTime <= 25.0) then
			allUnits[#allUnits + 1] = ally.unit
			if ally.isHuman then
				humanAliveOrSoon = true
			else
				botUnits[#botUnits + 1] = ally.unit
			end
		end
	end
	if #allUnits < 3 then
		State.tormentorNeedsHuman = false
		return false
	end

	local physMult, magicMult = ComputeSquadArmorAndMagicReduction(allUnits)
	local rawEffDps = 0
	for i = 1, #allUnits do
		local _, e = GetHeroTormentorRawAndEffDPS(allUnits[i], physMult, magicMult)
		rawEffDps = rawEffDps + e
	end

	-- Smooth team DPS across ~8s so temporary buffs (Tree Grab / Decay / Warpath) cannot flap the gate
	local ema = State.tormentorDpsEma
	if ema == nil or math.abs(rawEffDps - ema) > 180 then
		ema = rawEffDps
	else
		ema = ema * 0.90 + rawEffDps * 0.10
	end
	State.tormentorDpsEma = ema

	local scale = (rawEffDps > 10) and ClampNum(ema / rawEffDps, 0.75, 1.25) or 1.0
	local fullSim = SimulateTormentorFight(allUnits, nil, true, now, turbo, relaxed == true, scale)
	if not fullSim.canKill then
		State.tormentorNeedsHuman = false
		return false
	end

	-- ALWAYS evaluate bots-only killability with strict (relaxed=false) margins:
	-- bots should NEVER assume they don't need the human just because relaxed mid-fight hysteresis passed!
	local botsSim = SimulateTormentorFight(botUnits, nil, true, now, turbo, false, scale)
	State.tormentorNeedsHuman = (not botsSim.canKill) and (#allUnits > #botUnits)
	if State.tormentorNeedsHuman and not humanAliveOrSoon then
		return false
	end
	return true
end

-- Live pit-squad gate: evaluate ALL healthy ready allies within 1800u of pitLoc
-- (includes heroes standing outside The Shining's 1000u Radiance aura at ~1160u!).
-- Tracks estimated remaining shield in State.tormentorEstShield because npc_dota_miniboss has StatusHealth = 1!
local function EvaluatePitSquadCanKillTormentor(pitLoc, liveUnit, now, turbo, alreadyAttacking)
	local stats = GetTormentorStatsAtTime(now, turbo)
	local units = {}
	local activeUnits = {}
	local lowHpNearPit = 0
	for pid, ally in pairs(State.allies) do
		if ally.alive and ally.loc ~= nil and ally.unit ~= nil and not ally.unit:IsNull() then
			local dPit = J.GetDistance(ally.loc, pitLoc)
			if dPit <= 1800 then
				if not State.tormentorHealFlags[pid] and ally.hp >= 0.24 then
					units[#units + 1] = ally.unit
					if alreadyAttacking and dPit <= 950 then
						activeUnits[#activeUnits + 1] = ally.unit
					end
				elseif dPit <= 1450 and ally.hp < 0.24 then
					lowHpNearPit = lowHpNearPit + 1
				end
			end
		end
	end

	-- Track estimated remaining shield over time using exact armor/MR-mitigated active DPS!
	if State.tormentorEstShield == nil or liveUnit == nil or not (J.IsValid(liveUnit) and liveUnit:IsAlive()) then
		State.tormentorEstShield = stats.shieldMax
		State.tormentorLastShieldTick = now
	else
		local dt = math.max(0, math.min(1.0, now - (State.tormentorLastShieldTick or now)))
		State.tormentorLastShieldTick = now
		if dt > 0 then
			if #activeUnits >= 2 then
				local physMult, magicMult = ComputeSquadArmorAndMagicReduction(activeUnits)
				local activeEffDps = 0
				for i = 1, #activeUnits do
					local _, e = GetHeroTormentorRawAndEffDPS(activeUnits[i], physMult, magicMult)
					activeEffDps = activeEffDps + e
				end
				local net = math.max(0, activeEffDps - stats.shieldRegen)
				State.tormentorEstShield = math.max(350.0, State.tormentorEstShield - net * dt)
			else
				State.tormentorEstShield = math.min(stats.shieldMax, State.tormentorEstShield + stats.shieldRegen * dt)
			end
		end
	end

	local remShield = State.tormentorEstShield or stats.shieldMax
	if liveUnit ~= nil and J.IsValid(liveUnit) and liveUnit:IsAlive() and liveUnit:CanBeSeen() then
		local mh = liveUnit:GetMaxHealth() or 1
		if mh > 100 then
			remShield = liveUnit:GetHealth() or remShield
		end
	end

	local sim = SimulateTormentorFight(units, remShield, false, now, turbo, alreadyAttacking == true, 1.0)
	return sim.canKill, #units, sim.netDps, remShield, stats.shieldMax, sim, lowHpNearPit
end

function S.RecordTormentorKilled(killTime, killedHereLoc)
	local t = killTime or DotaTime()
	if State.tormentorLastKillTime > 0 and (t - State.tormentorLastKillTime) < 30.0 then
		return
	end
	State.tormentorKilledCount = State.tormentorKilledCount + 1
	State.tormentorLastKillTime = t
	-- Miniboss Alleviation leaves a 900u healing aura for 15s where Tormentor died -> hold up to 12s to soak free heal!
	State.tormentorPostKillLoc = killedHereLoc
	State.tormentorPostKillUntil = (killedHereLoc ~= nil) and (t + 12.0) or 0
	State.tormentorSeenAliveThisCycle = false
	State.tormentorTriedAltPit = false
	State.tormentorPitOverride = nil
	State.tormentorLastLiveLoc = nil
	State.tormentorUnit = nil
	State.tormentorLockActive = false
	State.tormentorEstShield = nil
	State.tormentorLastShieldTick = nil
	State.tormentorStage = "gather"
	State.tormentorGatherStartedAt = nil
	State.tormentorFullBotsAt = nil
	State.tormentorAttackEnteredAt = nil
	State.tormentorRegroupStallAt = nil
	State.tormentorHumanTriggered = false
	State.tormentorHumanWaitDeadline = nil
	State.tormentorLastHumanCallAt = nil
	State.tormentorFailCount = 0
	State.tormentorWindowOpenedAt = nil
	State.tormentorEmptyPitSightSince = nil
	State.tormentorEnemySeenAtPitAt = -999
	State.tormentorHealFlags = {}
	State.tormentorPendingRespawnTP = {}
end

local function IsLikelyOurTormentorKill(loc)
	if loc == nil then return false end
	local alliesNear = 0
	for _, ally in pairs(State.allies) do
		if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= 1300 then
			alliesNear = alliesNear + 1
		end
	end
	if alliesNear == 0 then return false end
	for _, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and enemy.lastSeenAgo <= 5.0
		and J.GetDistance(enemy.lastLoc, loc) <= 1250 then
			return false
		end
	end
	return true
end

local function HasAlleviationAuraNear(loc)
	if loc == nil then return false end
	for _, ally in pairs(State.allies) do
		if ally.alive and ally.unit ~= nil and not ally.unit:IsNull()
		and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= 1200 then
			if ally.unit:HasModifier('modifier_miniboss_alleviation')
			or ally.unit:HasModifier('modifier_miniboss_alleviation_aura') then
				return true
			end
		end
	end
	for _, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.unit ~= nil and not enemy.unit:IsNull()
		and enemy.lastLoc ~= nil and J.GetDistance(enemy.lastLoc, loc) <= 1200 then
			if enemy.unit:HasModifier('modifier_miniboss_alleviation')
			or enemy.unit:HasModifier('modifier_miniboss_alleviation_aura') then
				return true
			end
		end
	end
	return false
end

-- Passive + active Tormentor lifecycle monitor (runs inside UpdateTracker EVERY tick regardless of lockLevel!).
-- Fixes:
--   1. Seeing the enemy kill Tormentor under wards/Watcher/hero vision (>500u) or while lockLevel == "none"
--      now IMMEDIATELY records the kill instead of thinking Tormentor is still alive!
--   2. Seeing an empty active-corner pit under direct vision (`IsLocationVisible(pitLoc)`) outside the +-20s
--      5-min day/night transition window marks Tormentor dead immediately without sending all 5 bots to the
--      wrong inactive opposite corner.
--   3. Observing a live Tormentor earlier than estimated self-corrects `tormentorLastKillTime`.
function S.MonitorTormentorLifecycle(now, bForce)
	now = now or DotaTime()
	if not bForce and (now - (State.tormentorLifecycleLastTick or -100)) < 0.4 then
		return State.tormentorUnit, false
	end
	State.tormentorLifecycleLastTick = now

	local turbo = IsTurbo()
	local firstSpawn = turbo and (7.5 * 60) or (15 * 60)
	local respawnInterval = turbo and (5 * 60) or (10 * 60)
	if now < firstSpawn - 5.0 then
		return nil, false
	end

	local nextSpawn = (State.tormentorKilledCount == 0) and firstSpawn or (State.tormentorLastKillTime + respawnInterval)
	local clockCorner = GetTormentorCornerForTime(math.max(now, nextSpawn) + 1.0)
	if State.tormentorLastClockCorner ~= nil and State.tormentorLastClockCorner ~= clockCorner then
		State.tormentorPitOverride = nil
		State.tormentorTriedAltPit = false
		State.tormentorUnit = nil
		State.tormentorLastLiveLoc = nil
		State.tormentorEmptyPitSightSince = nil
	end
	State.tormentorLastClockCorner = clockCorner

	local corner = State.tormentorPitOverride or clockCorner
	local pitLoc = (corner == "day") and TORMENTOR_DAY_LOC or TORMENTOR_NIGHT_LOC
	local cycleRem = math.max(0, now) % 300
	local nearBoundary = (cycleRem <= 20.0 or cycleRem >= 280.0)

	-- 1. Direct death observation of previously seen Tormentor handle
	if State.tormentorUnit ~= nil then
		if State.tormentorUnit:IsNull() or not State.tormentorUnit:IsAlive() then
			local lastLoc = State.tormentorLastLiveLoc or pitLoc
			State.tormentorUnit = nil
			if not nearBoundary and (lastLoc == nil or IsLocationVisible(lastLoc)) then
				local killedHere = IsLikelyOurTormentorKill(lastLoc) and lastLoc or nil
				S.RecordTormentorKilled(now, killedHere)
				return nil, true
			end
		end
	end

	-- 2. Scan live neutral creeps / units for a living Tormentor
	local live = ScanLiveTormentor()
	if live ~= nil then
		State.tormentorEmptyPitSightSince = nil
		-- Self-correct if enemy killed previous Tormentor earlier than we discovered and the next one already spawned!
		if State.tormentorKilledCount > 0 and now < nextSpawn - 60.0 then
			State.tormentorLastKillTime = math.max(0, now - respawnInterval)
		end
		return live, false
	end

	-- 3. Past spawn time: detect enemy/ally kill via Alleviation aura or direct vision of an empty pit
	if now >= nextSpawn then
		local enemiesNearPit = 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and enemy.lastSeenAgo <= 5.0
			and J.GetDistance(enemy.lastLoc, pitLoc) <= 1200 then
				enemiesNearPit = enemiesNearPit + 1
			end
		end
		if enemiesNearPit >= 2 then
			State.tormentorEnemySeenAtPitAt = now
		end

		if HasAlleviationAuraNear(pitLoc) then
			local killedHere = IsLikelyOurTormentorKill(pitLoc) and pitLoc or nil
			S.RecordTormentorKilled(now, killedHere)
			return nil, true
		end

		if now >= nextSpawn + 4.0 and IsLocationVisible(pitLoc) then
			if State.tormentorEmptyPitSightSince == nil then
				State.tormentorEmptyPitSightSince = now
			end
			local requiredSight = State.tormentorSeenAliveThisCycle and 0.4 or 1.5
			if (now - State.tormentorEmptyPitSightSince) >= requiredSight then
				local enemyRecentlyAtPit = (now - (State.tormentorEnemySeenAtPitAt or -999)) <= 35.0
				if State.tormentorSeenAliveThisCycle then
					local killedLoc = State.tormentorLastLiveLoc or pitLoc
					local killedHere = IsLikelyOurTormentorKill(killedLoc) and killedLoc or nil
					S.RecordTormentorKilled(now, killedHere)
					return nil, true
				elseif nearBoundary and not enemyRecentlyAtPit and not State.tormentorTriedAltPit then
					-- Only probe the opposite corner right across a 5-min day/night boundary when not killed by enemies!
					State.tormentorTriedAltPit = true
					State.tormentorPitOverride = (corner == "day") and "night" or "day"
					State.tormentorEmptyPitSightSince = nil
					State.tormentorStage = "gather"
					State.tormentorGatherStartedAt = now
					State.tormentorFullBotsAt = nil
					return nil, false
				else
					-- Outside the +-20s day/night transition (or enemy just fought here, or alt pit already empty):
					-- Tormentor is definitely dead!
					local killedHere = IsLikelyOurTormentorKill(pitLoc) and pitLoc or nil
					S.RecordTormentorKilled(now, killedHere)
					return nil, true
				end
			end
		else
			State.tormentorEmptyPitSightSince = nil
		end
	end

	return nil, false
end

-- Returns:
--   "hard" : First Tormentor window (once team DPS/HP meets unified 7.42 kill threshold, until 1st Tormentor dies) -> blocks ALL other modes!
--   "soft" : Subsequent Tormentors when team has NO economic advantage (<4000 lead) AND meets DPS/HP threshold -> allows tower defense!
--   "none" : No Tormentor lock active (or team cannot beat Tormentor -> NEVER enter gather logic!).
function S.GetTormentorLockLevel()
	local now = DotaTime()
	-- Failsafe #1: NEVER lock other modes if the Tormentor driver mode is not actively ticking!
	if (now - (State.tormentorDriverLastTick or -999)) > 5.0 then
		State.tormentorLockActive = false
		return "none"
	end

	-- Never hijack an already-committed Roshan fight!
	if S.IsRoshanCommitted() then
		State.tormentorLockActive = false
		State.tormentorHumanTriggered = false
		return "none"
	end

	local turbo = IsTurbo()
	local firstSpawn = turbo and (7.5 * 60) or (15 * 60)
	local respawnInterval = turbo and (5 * 60) or (10 * 60)
	local nextSpawn = (State.tormentorKilledCount == 0) and firstSpawn or (State.tormentorLastKillTime + respawnInterval)

	if now < nextSpawn - 60.0 or now < (State.tormentorUnkillableUntil or -100) or now < (State.tormentorDropCooldownUntil or -100) then
		State.tormentorLockActive = false
		State.tormentorHumanTriggered = false
		return "none"
	end

	local wasLocked = (State.tormentorLockActive == true)
	local humanTriggered = (State.tormentorHumanTriggered == true)
	-- Do not START a new bot-initiated Tormentor gather within 55s of the 5-minute day/night Tormentor teleport
	if not wasLocked and not humanTriggered and now >= firstSpawn and (now % 300) >= 245 then
		State.tormentorLockActive = false
		return "none"
	end

	-- First-Tormentor "hard" lock is ONLY valid during the early/mid first-spawn window (<=25m normal, <=12.5m turbo)
	-- and before 2 failed kill attempts (prevents underpowered lineups from hard-locking 10+ min on Tormentor!).
	local firstHardCutoff = turbo and (12.5 * 60) or (25 * 60)
	local eligibleForHard = (State.tormentorKilledCount == 0 and now <= firstHardCutoff and (State.tormentorFailCount or 0) < 2)

	-- Never pull 5 heroes off an active High-Ground (T3+) push campaign for a non-hard bot-initiated Tormentor!
	local pCamp = State.pushCampaign
	if not eligibleForHard and not humanTriggered and pCamp ~= nil and pCamp.active and (pCamp.targetTier or 0) >= 3 then
		if wasLocked then
			State.tormentorDropCooldownUntil = now + (turbo and 35.0 or 60.0)
		end
		State.tormentorLockActive = false
		return "none"
	end

	-- Unified team killability gate with entry/exit hysteresis + mandatory cooldown on drop!
	local teamReady = EvaluateTeamTormentorReadiness(math.max(now, nextSpawn), turbo, wasLocked or humanTriggered)
	if not teamReady then
		local stats = GetTormentorStatsAtTime(math.max(now, nextSpawn), turbo)
		local torDamaged = (State.tormentorUnit ~= nil and J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive()
			and State.tormentorEstShield ~= nil and State.tormentorEstShield < stats.shieldMax * 0.80)
		if not torDamaged then
			if wasLocked then
				-- Dropped out of an active Tormentor attempt -> enforce longer cooldown & track fail count so we NEVER loop!
				State.tormentorFailCount = (State.tormentorFailCount or 0) + 1
				local cd = (State.tormentorFailCount >= 2) and (turbo and 150.0 or 270.0) or (turbo and 100.0 or 180.0)
				State.tormentorUnkillableUntil = now + cd
			end
			State.tormentorLockActive = false
			State.tormentorHumanTriggered = false
			State.tormentorHumanWaitDeadline = nil
			State.tormentorLastHumanCallAt = nil
			State.tormentorWindowOpenedAt = nil
			State.tormentorStage = "gather"
			State.tormentorGatherStartedAt = nil
			State.tormentorFullBotsAt = nil
			State.tormentorAttackEnteredAt = nil
			State.tormentorRegroupStallAt = nil
			State.tormentorEstShield = nil
			return "none"
		end
	elseif State.tormentorWindowOpenedAt == nil then
		State.tormentorWindowOpenedAt = now
	end

	-- Failsafe #2: If >180s past window open (after spawn) with no live Tormentor actively engaged, release lock cleanly
	local timeoutAnchor = math.max(nextSpawn, State.tormentorWindowOpenedAt or nextSpawn)
	if now > timeoutAnchor + 180.0 and not (State.tormentorUnit ~= nil and J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive()) then
		S.RecordTormentorKilled(now)
		return "none"
	end

	if eligibleForHard then
		State.tormentorLockActive = true
		return "hard"
	end
	if humanTriggered then
		State.tormentorLockActive = true
		return "soft"
	end
	-- Subsequent (or late-game >25m) Tormentors: ONLY gather when team does NOT have a strong economic lead.
	-- Apply strong entry/exit hysteresis + drop cooldown so fog NW updates never ping-pong 5 heroes across the map!
	local totalLead = State.totalAllyNW - State.totalEnemyNW
	if wasLocked then
		if State.tormentorStage == "attack" or totalLead < 5500 then
			State.tormentorLockActive = true
			return "soft"
		end
		State.tormentorDropCooldownUntil = now + (turbo and 35.0 or 60.0)
		State.tormentorLockActive = false
		return "none"
	end

	local myTeam = GetTeam()
	local ourAnc = GetAncient(myTeam)
	local baseThreat = J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
		or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1)
	local activeDefenders = 0
	for _, dInfo in pairs(State.assignedDefenders or {}) do
		if dInfo ~= nil and now < (dInfo.untilTime or -100) then
			activeDefenders = activeDefenders + 1
		end
	end
	if not baseThreat and activeDefenders < 2 and totalLead < 3500 then
		State.tormentorLockActive = true
		return "soft"
	end
	State.tormentorLockActive = false
	return "none"
end

function S.EvaluateTormentorDecision(bot)
	S.UpdateTracker()
	local now = DotaTime()
	-- Refresh driver heartbeat BEFORE checking lock level so active mode_outpost_generic always passes!
	State.tormentorDriverLastTick = now
	local turbo = IsTurbo()
	local firstSpawn = turbo and (7.5 * 60) or (15 * 60)
	local respawnInterval = turbo and (5 * 60) or (10 * 60)
	local nextSpawn = (State.tormentorKilledCount == 0) and firstSpawn or (State.tormentorLastKillTime + respawnInterval)
	local humanWaitSec = turbo and 35.0 or 45.0

	-- Handle explicit human pings on Tormentor (evaluate killability & reply explicitly; re-ping resets wait timer!)
	local prePitLoc, preStagingLoc, _, _, preStagingSlot = ResolveTormentorLocations(nextSpawn, now)
	local pingHuman, torPing = DetectNewHumanPingNear({ prePitLoc, TORMENTOR_DAY_LOC, TORMENTOR_NIGHT_LOC }, 1150, State.lastTormentorPingTime)
	if pingHuman ~= nil and torPing ~= nil then
		State.lastTormentorPingTime = torPing.time
		local replyBot = (bot ~= nil and not bot:IsNull()) and bot or nil
		local towerName = GetTowerDisplayName(preStagingSlot)
		if now < nextSpawn - 60.0 then
			local secLeft = math.max(1, math.ceil(nextSpawn - now))
			local fmt = Localization.Get('say_tormentor_ping_not_up')
			if fmt and replyBot ~= nil then
				local okFmt, msg = pcall(string.format, fmt, secLeft)
				SendTeamChatOnce(replyBot, 'tormentor_ping_reply', okFmt and msg or fmt, 1.0)
			end
		elseif State.tormentorLockActive == true then
			-- Already gathering/active -> reset human arrival wait timer cleanly!
			State.tormentorHumanWaitDeadline = math.max(now, nextSpawn) + humanWaitSec
			State.tormentorGatherStartedAt = now
			State.tormentorLastHumanCallAt = now
			local remSec = math.max(1, math.ceil(State.tormentorHumanWaitDeadline - now))
			local fmt = Localization.Get('say_tormentor_ping_reset')
			if fmt and replyBot ~= nil then
				local okFmt, msg = pcall(string.format, fmt, remSec, towerName)
				if SendTeamChatOnce(replyBot, 'tormentor_ping_reply', okFmt and msg or fmt, 1.0) then
					pcall(replyBot.ActionImmediate_Ping, replyBot, preStagingLoc.x, preStagingLoc.y, true)
				end
			end
		else
			-- Evaluate full alive/reviving-soon squad vs bots-only using the 7.42 combat simulator
			local allUnits, botUnits = {}, {}
			for _, ally in pairs(State.allies) do
				if ally.unit ~= nil and not ally.unit:IsNull() and (ally.alive or ally.reviveTime <= 25.0) then
					allUnits[#allUnits + 1] = ally.unit
					if not ally.isHuman then
						botUnits[#botUnits + 1] = ally.unit
					end
				end
			end
			local myTeam = GetTeam()
			local ourAnc = GetAncient(myTeam)
			local baseThreat = J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
				or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1)
			local fullSim = SimulateTormentorFight(allUnits, nil, true, math.max(now, nextSpawn), turbo, false, 1.0)
			if baseThreat or #allUnits < 3 or not fullSim.canKill then
				local msg = Localization.Get('say_tormentor_ping_reject')
				if msg and replyBot ~= nil then
					SendTeamChatOnce(replyBot, 'tormentor_ping_reply', msg, 1.0)
				end
			else
				local botsSim = SimulateTormentorFight(botUnits, nil, true, math.max(now, nextSpawn), turbo, false, 1.0)
				local cycleTagPre = tostring(State.tormentorKilledCount)
				State.tormentorUnkillableUntil = -100
				State.tormentorDropCooldownUntil = -100
				State.tormentorDpsEma = nil
				State.roshanCampaign = nil
				State.pushCampaign = nil
				State.gankPlan = nil
				State.tormentorHumanTriggered = true
				State.tormentorNeedsHuman = (not botsSim.canKill)
				State.tormentorStage = "gather"
				State.tormentorGatherStartedAt = now
				State.tormentorFullBotsAt = nil
				State.tormentorAttackEnteredAt = nil
				State.tormentorHumanWaitDeadline = State.tormentorNeedsHuman and (math.max(now, nextSpawn) + humanWaitSec) or nil
				State.tormentorLastHumanCallAt = now
				-- Suppress redundant say_tormentor_prestage/go on the same tick we send the ping acceptance reply
				State.chatCooldown['tormentor_pre_' .. cycleTagPre] = GameTime()
				State.chatCooldown['tormentor_go_' .. cycleTagPre] = GameTime()
				local fmt = Localization.Get('say_tormentor_ping_accept')
				if fmt and replyBot ~= nil then
					local okFmt, msg = pcall(string.format, fmt, math.max(5, math.ceil(fullSim.killSec)), towerName)
					if SendTeamChatOnce(replyBot, 'tormentor_ping_reply', okFmt and msg or fmt, 1.0) then
						pcall(replyBot.ActionImmediate_Ping, replyBot, preStagingLoc.x, preStagingLoc.y, true)
					end
				end
			end
		end
	end

	local lockLevel = S.GetTormentorLockLevel()
	if lockLevel == "none" then
		State.tormentorStage = "gather"
		State.tormentorGatherStartedAt = nil
		State.tormentorFullBotsAt = nil
		State.tormentorAttackEnteredAt = nil
		State.tormentorRegroupStallAt = nil
		State.tormentorHumanTriggered = false
		State.tormentorHumanWaitDeadline = nil
		State.tormentorLastHumanCallAt = nil

		-- Pre-spawn callout: within 60s before Tormentor spawns, if the team evaluates that our full squad
		-- cannot beat Tormentor safely, explicitly announce it ONCE in team chat so human players know why we aren't gathering!
		if bot ~= nil and not bot:IsNull() and bot:IsAlive()
		and now >= nextSpawn - 60.0 and now < nextSpawn
		and not S.IsRoshanCommitted()
		and State.tormentorWeakAnnouncedCycle ~= State.tormentorKilledCount then
			local eligibleCycle = (State.tormentorKilledCount == 0) or ((State.totalAllyNW - State.totalEnemyNW) < 3500)
			if eligibleCycle and not EvaluateTeamTormentorReadiness(nextSpawn, turbo, false) then
				local secLeft = math.max(1, math.ceil(nextSpawn - now))
				local fmt = Localization.Get('say_tormentor_prespawn_weak')
				if fmt then
					local okFmt, msg = pcall(string.format, fmt, secLeft)
					if SendTeamChatOnce(bot, 'tormentor_weak_pre_' .. tostring(State.tormentorKilledCount), okFmt and msg or fmt, 180) then
						State.tormentorWeakAnnouncedCycle = State.tormentorKilledCount
					end
				end
			end
		end

		-- Post-kill Alleviation healing zone (7.42: 900u radius, 15s duration):
		-- Stay inside the free healing aura for a few seconds after killing Tormentor instead of walking home injured!
		local healLoc = State.tormentorPostKillLoc
		if healLoc ~= nil and now < (State.tormentorPostKillUntil or 0)
		and bot ~= nil and not bot:IsNull() and bot:IsAlive()
		and GetUnitToLocationDistance(bot, healLoc) <= 1350 then
			local myTeam = GetTeam()
			local ourAnc = GetAncient(myTeam)
			local baseThreat = J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
				or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1)
			local enemiesNear = J.GetEnemiesNearLoc(healLoc, 1200)
			local botHp = J.GetHP(bot)
			local justKilledGrace = (now - (State.tormentorLastKillTime or -999)) <= 3.5
			if (not baseThreat) and (enemiesNear == nil or #enemiesNear == 0)
			and (botHp < 0.90 or (justKilledGrace and botHp < 0.96)) then
				return {
					active = true,
					lockLevel = "none",
					phase = "post_kill_heal",
					tormentorLoc = healLoc,
					stagingLoc = healLoc,
					waitingLoc = healLoc,
					desire = 0.92,
					canAttack = false,
					needHeal = false,
					criticalLow = false,
					respawnedTP = false,
					holdOutside = false,
					exitAura = false,
					alliesReady = 0,
				}
			end
		end

		return {
			active = false,
			lockLevel = "none",
			phase = "inactive",
			desire = 0,
			canAttack = false,
			needHeal = false,
			criticalLow = false,
			respawnedTP = false,
			holdOutside = false,
			alliesReady = 0,
		}
	end

	local pitLoc, stagingLoc, waitLoc, liveUnit, stagingTowerSlot = ResolveTormentorLocations(nextSpawn, now)

	-- Verify live status once past spawn time via direct bot check + unified lifecycle monitor (wards/heroes/enemies)
	if now >= nextSpawn + 4.0 and liveUnit == nil then
		if bot ~= nil and not bot:IsNull() and bot:IsAlive() and GetUnitToLocationDistance(bot, pitLoc) <= 950 then
			local creeps = bot:GetNearbyNeutralCreeps(1100)
			for _, c in pairs(creeps or {}) do
				if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'miniboss') then
					liveUnit = c
					State.tormentorUnit = c
					State.tormentorLastLiveLoc = c:GetLocation()
					State.tormentorSeenAliveThisCycle = true
					State.tormentorEmptyPitSightSince = nil
					break
				end
			end
		end
		if liveUnit == nil then
			local monLive, justKilled = S.MonitorTormentorLifecycle(now, true)
			if monLive ~= nil then
				liveUnit = monLive
			elseif justKilled then
				local healLoc = State.tormentorPostKillLoc
				local botHp = (bot ~= nil and not bot:IsNull()) and J.GetHP(bot) or 1.0
				local enemiesNear = healLoc and J.GetEnemiesNearLoc(healLoc, 1200) or nil
				if healLoc ~= nil and botHp < 0.96 and (enemiesNear == nil or #enemiesNear == 0) then
					return { active = true, lockLevel = "none", phase = "post_kill_heal", tormentorLoc = healLoc, stagingLoc = healLoc, waitingLoc = healLoc, desire = 0.92, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, alliesReady = 0 }
				end
				return { active = false, lockLevel = "none", phase = "already_taken", desire = 0, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, alliesReady = 0 }
			else
				pitLoc, stagingLoc, waitLoc, liveUnit, stagingTowerSlot = ResolveTormentorLocations(nextSpawn, now)
			end
		end
	end

	-- Clear competing macro campaigns while Tormentor is active
	State.pushCampaign = nil
	State.gankPlan = nil
	if lockLevel == "hard" then
		State.roshanCampaign = nil
	end

	-- Announce + ping exact staging tower 60s before spawn, and pit when attacking!
	if bot ~= nil and not bot:IsNull() and bot:IsAlive() then
		local cycleTag = tostring(State.tormentorKilledCount)
		if now < nextSpawn then
			local fmt = Localization.Get('say_tormentor_prestage')
			if fmt then
				local towerName = GetTowerDisplayName(stagingTowerSlot)
				local okFmt, msg = pcall(string.format, fmt, towerName)
				msg = okFmt and msg or fmt
				if SendTeamChatOnce(bot, 'tormentor_pre_' .. cycleTag, msg, 70) then
					pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
				end
			end
		else
			local msg = Localization.Get('say_tormentor_go')
			if msg and SendTeamChatOnce(bot, 'tormentor_go_' .. cycleTag, msg, 45) then
				pcall(bot.ActionImmediate_Ping, bot, pitLoc.x, pitLoc.y, true)
			end
		end
	end

	-- Subsequent Tormentors allow Tower Defense ("soft" lock)
	if lockLevel == "soft" and bot ~= nil and not bot:IsNull() then
		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		if S.IsAssignedDefender(bot)
		or J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
		or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1) then
			return {
				active = false,
				lockLevel = "soft",
				phase = "yield_defend",
				tormentorLoc = pitLoc,
				stagingLoc = stagingLoc,
				waitingLoc = waitLoc,
				desire = 0,
				canAttack = false,
				needHeal = false,
				criticalLow = false,
				respawnedTP = false,
				holdOutside = false,
				alliesReady = 0,
			}
		end
	end

	-- Per-bot HP < 50% OR MP < 50% fountain refill rule
	local needHeal = CheckBotNeedsFountainRefill(bot, State.tormentorHealFlags, pitLoc, State.tormentorStage ~= "attack")
	local criticalLow = false
	local respawnedTP = false
	if bot ~= nil and not bot:IsNull() then
		local pid = bot:GetPlayerID()
		local hp = J.GetHP(bot)
		local distToPit = GetUnitToLocationDistance(bot, pitLoc)
		criticalLow = (distToPit <= 1500 and hp < 0.18)
		respawnedTP = (State.tormentorPendingRespawnTP[pid] == true)
	end

	-- Count alive allies gathered at the nearest allied tower (`stagingLoc`) or already at pit,
	-- collect their actual unit handles to dynamically simulate whether the CURRENTLY gathered squad
	-- can safely kill remaining Tormentor shield without low-HP peel-off cascading!
	local aliveAllies = 0
	local aliveBots = 0
	local gatheredAllies = 0
	local gatheredBots = 0
	local humanGathered = false
	local alliesAtPit = 0
	local approachingBotNearby = false
	local gatheredUnits = {}
	for pid, ally in pairs(State.allies) do
		if ally.alive and ally.loc ~= nil then
			aliveAllies = aliveAllies + 1
			if not ally.isHuman then aliveBots = aliveBots + 1 end
			local dPit = J.GetDistance(ally.loc, pitLoc)
			local dWait = J.GetDistance(ally.loc, waitLoc)
			local dStage = J.GetDistance(ally.loc, stagingLoc)
			local atPit = dPit <= 1350 or dWait <= 1050
			local atTower = dStage <= 1400
			if atPit then alliesAtPit = alliesAtPit + 1 end
			if (atTower or atPit) and not State.tormentorHealFlags[pid] and (ally.hp or 1.0) >= 0.45 then
				gatheredAllies = gatheredAllies + 1
				if ally.isHuman then
					humanGathered = true
				else
					gatheredBots = gatheredBots + 1
				end
				if ally.unit ~= nil and not ally.unit:IsNull() then
					gatheredUnits[#gatheredUnits + 1] = ally.unit
				end
			elseif (not ally.isHuman) and (not State.tormentorHealFlags[pid]) and (dStage <= 3000 or dPit <= 3000) then
				approachingBotNearby = true
			end
		end
	end

	-- Count visible enemies controlling the pit
	local enemiesAtPit = 0
	for _, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 6.0 then
			if J.GetDistance(enemy.lastLoc, pitLoc) <= 1250 then
				enemiesAtPit = enemiesAtPit + 1
			end
		end
	end

	local curStats = GetTormentorStatsAtTime(math.max(now, nextSpawn), turbo)
	local estRemShield = State.tormentorEstShield or curStats.shieldMax
	local alreadyDamaged = (liveUnit ~= nil and State.tormentorEstShield ~= nil and State.tormentorEstShield < curStats.shieldMax * 0.90)
	local cycleTag = tostring(State.tormentorKilledCount)

	-- Dynamically evaluate whether the CURRENTLY gathered squad can safely beat the remaining shield!
	local gatherSim = SimulateTormentorFight(gatheredUnits, estRemShield, false, math.max(now, nextSpawn), turbo, false, 1.0)
	local abortReason = nil

	-- Two-phase sticky state machine: "gather" (at nearest allied tower) -> "attack" (march to pit)
	if State.tormentorStage ~= "attack" then
		if State.tormentorGatherStartedAt == nil then
			State.tormentorGatherStartedAt = now
		end
		local gatherElapsed = now - State.tormentorGatherStartedAt
		local towerName = GetTowerDisplayName(stagingTowerSlot)

		-- When bots alone cannot beat Tormentor without the human player, run a 10-second countdown callout
		-- and disband cleanly if the deadline expires without the human arriving (re-pinging Tormentor resets deadline!).
		local botsInsufficientWithoutHuman = State.tormentorNeedsHuman
			or (aliveAllies > aliveBots and aliveBots >= 2 and gatheredBots >= aliveBots)
		local waitingForHuman = botsInsufficientWithoutHuman
			and not humanGathered
			and not gatherSim.canKill
			and (State.tormentorHumanTriggered or (now >= nextSpawn - 15.0 and (gatheredBots >= math.max(2, aliveBots - 1) or now >= nextSpawn)))

		if waitingForHuman then
			if State.tormentorHumanWaitDeadline == nil then
				State.tormentorHumanWaitDeadline = math.max(now, nextSpawn) + humanWaitSec
			end
			if now >= State.tormentorHumanWaitDeadline then
				abortReason = "abort_gather_weak"
			elseif bot ~= nil and not bot:IsNull() and bot:IsAlive() then
				if State.tormentorLastHumanCallAt == nil or (now - State.tormentorLastHumanCallAt) >= 10.0 then
					local remSec = math.max(1, math.ceil(State.tormentorHumanWaitDeadline - now))
					local fmt = Localization.Get('say_tormentor_call_human_countdown')
					if fmt then
						local okFmt, msg = pcall(string.format, fmt, remSec, towerName)
						if SendTeamChatOnce(bot, 'tormentor_human_countdown_' .. cycleTag, okFmt and msg or fmt, 9.5) then
							pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
						end
					end
					State.tormentorLastHumanCallAt = now
				end
			end
		elseif humanGathered or gatherSim.canKill then
			State.tormentorHumanWaitDeadline = nil
			State.tormentorLastHumanCallAt = nil
		elseif bot ~= nil and not bot:IsNull() and bot:IsAlive() and now >= nextSpawn - 45.0 and gatherElapsed >= 6.0 then
			if not gatherSim.canKill and gatheredAllies >= 2 and gatheredAllies < aliveAllies then
				local fmt = Localization.Get('say_tormentor_gather_wait')
				if fmt then
					local okFmt, msg = pcall(string.format, fmt, gatheredAllies, aliveAllies)
					SendTeamChatOnce(bot, 'tormentor_gather_wait_' .. cycleTag, okFmt and msg or fmt, 22)
				end
			end
		end

		-- Only leave staging tower once within 15s of spawn AND the CURRENTLY gathered squad passes SimulateTormentorFight!
		if abortReason == nil and now >= nextSpawn - 15.0 then
			if aliveBots >= 3 and gatheredBots >= aliveBots then
				if State.tormentorFullBotsAt == nil then
					State.tormentorFullBotsAt = now
				end
			else
				State.tormentorFullBotsAt = nil
			end

			local fullTeamReady = (gatheredAllies >= aliveAllies and aliveAllies >= 3)
			local botsReadyAfterGrace = (State.tormentorFullBotsAt ~= nil and (now - State.tormentorFullBotsAt) >= 8.0)
			local noBotStraggler = (not approachingBotNearby) or (now >= nextSpawn + 8.0)

			if gatherSim.canKill and (fullTeamReady or botsReadyAfterGrace or (now >= nextSpawn and noBotStraggler)) then
				State.tormentorStage = "attack"
				State.tormentorAttackEnteredAt = now
				State.tormentorHumanWaitDeadline = nil
				if bot ~= nil and not bot:IsNull() and bot:IsAlive() then
					local fmt = Localization.Get('say_tormentor_ready_go')
					if fmt then
						local okFmt, msg = pcall(string.format, fmt, #gatheredUnits, math.max(5, math.ceil(gatherSim.killSec)))
						if SendTeamChatOnce(bot, 'tormentor_ready_go_' .. cycleTag, okFmt and msg or fmt, 35) then
							pcall(bot.ActionImmediate_Ping, bot, pitLoc.x, pitLoc.y, true)
						end
					end
				end
			elseif State.tormentorHumanWaitDeadline == nil and now >= nextSpawn + 28.0 and gatherElapsed >= 42.0 and not gatherSim.canKill then
				-- Gathered squad STILL cannot safely beat Tormentor (non-human-wait case) -> abort BEFORE marching!
				abortReason = "abort_gather_weak"
			end
		end
	else
		if State.tormentorAttackEnteredAt == nil then
			State.tormentorAttackEnteredAt = now
		end
		-- If squad got wiped/scattered at a contested pit, fall back to "gather" at nearest tower instead of feeding 1-by-1!
		if alliesAtPit <= 1 and enemiesAtPit >= 2 and not alreadyDamaged and aliveAllies >= 2 then
			State.tormentorStage = "gather"
			State.tormentorGatherStartedAt = now
			State.tormentorFullBotsAt = nil
			State.tormentorAttackEnteredAt = nil
		end
	end

	local inAttackPhase = (State.tormentorStage == "attack")
	local isEngagingPit = inAttackPhase and (now >= nextSpawn) and (liveUnit ~= nil) and (alliesAtPit >= 2)
	local pitCanKill, pitHealthyCount, _, remShieldVal, shieldMaxVal, _, lowHpNearPit = EvaluatePitSquadCanKillTormentor(pitLoc, liveUnit, now, turbo, isEngagingPit)
	local canAttack = inAttackPhase and (now >= nextSpawn) and pitCanKill

	-- Fast battered-squad / stall abort:
	-- 1) If allies are at pit past spawn and LIVE squad fails SimulateTormentorFight (e.g. 2+ heroes dropped low HP),
	--    abort in 5.5s (NOT 20s stranded outside the aura while Tormentor full-regens!)
	-- 2) If attack phase past spawn exceeds 55s with Tormentor still >35% shield (or unspotted), abort cleanly!
	if abortReason == nil and inAttackPhase and (now >= nextSpawn) and (not canAttack) and (alliesAtPit >= 2 or lowHpNearPit >= 1) then
		local stallLimit = (alreadyDamaged or lowHpNearPit >= 2) and 5.5 or 14.0
		if State.tormentorRegroupStallAt == nil then
			State.tormentorRegroupStallAt = now
		elseif (now - State.tormentorRegroupStallAt) >= stallLimit then
			abortReason = (lowHpNearPit >= 1 or alreadyDamaged) and "abort_low_hp" or "abort_too_weak"
		end
	else
		State.tormentorRegroupStallAt = nil
	end
	if abortReason == nil and inAttackPhase and (now >= nextSpawn) and State.tormentorAttackEnteredAt ~= nil then
		local engagedElapsed = now - math.max(nextSpawn, State.tormentorAttackEnteredAt)
		if engagedElapsed >= 55.0 and (liveUnit == nil or (remShieldVal or 9999) > (shieldMaxVal or 4000) * 0.35) then
			abortReason = "abort_timeout"
		end
	end
	if abortReason ~= nil then
		if bot ~= nil and not bot:IsNull() and bot:IsAlive() then
			local chatKey = (abortReason == "abort_low_hp") and 'say_tormentor_abort_hp' or 'say_tormentor_abort_weak'
			local msg = Localization.Get(chatKey)
			if msg then
				SendTeamChatOnce(bot, 'tormentor_abort_' .. cycleTag, msg, 35)
			end
		end
		State.tormentorFailCount = (State.tormentorFailCount or 0) + 1
		local cd = (State.tormentorFailCount >= 2) and (turbo and 150.0 or 270.0) or (turbo and 100.0 or 180.0)
		State.tormentorUnkillableUntil = now + cd
		State.tormentorLockActive = false
		State.tormentorHumanTriggered = false
		State.tormentorHumanWaitDeadline = nil
		State.tormentorLastHumanCallAt = nil
		State.tormentorWindowOpenedAt = nil
		State.tormentorStage = "gather"
		State.tormentorGatherStartedAt = nil
		State.tormentorFullBotsAt = nil
		State.tormentorAttackEnteredAt = nil
		State.tormentorRegroupStallAt = nil
		State.tormentorEstShield = nil
		return { active = false, lockLevel = "none", phase = abortReason, desire = 0, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, pastSpawn = (now >= nextSpawn + 3.0), alliesReady = pitHealthyCount }
	end
	-- If we are in attack phase past spawn and bots are at the pit, but LIVE DPS/HP cannot burst Tormentor
	-- without wiping to Reflect + Radiance -> STOP attacking & exit the 1200u Radiance aura to wait for full squad!
	local exitAura = inAttackPhase and (now >= nextSpawn) and (not canAttack) and (alliesAtPit >= 1)
	local phase = inAttackPhase and (canAttack and "attack" or (exitAura and "regroup_aura" or "march")) or "gather"
	-- Hard lock: 0.97 beats all modes; Soft lock: 0.76 yields cleanly to Defend (0.78/0.86/0.96) while blocking Push/Farm/Ward/Rune/Roam
	local desire = (lockLevel == "hard") and 0.97 or 0.76

	return {
		active = true,
		lockLevel = lockLevel,
		phase = phase,
		tormentorLoc = pitLoc,
		stagingLoc = stagingLoc,
		waitingLoc = waitLoc,
		tormentorUnit = liveUnit,
		alliesReady = alliesAtPit,
		canAttack = canAttack,
		needHeal = needHeal,
		criticalLow = criticalLow,
		respawnedTP = respawnedTP,
		holdOutside = false,
		exitAura = exitAura,
		pastSpawn = (now >= nextSpawn + 3.0),
		desire = desire,
	}
end

-- ============================================================================
-- 8. Roshan State Machine (5 alive + 14m + Stalemate/Window + Solo Ursa + Strict Lock)
-- ============================================================================
local function HasRoshanDropsNear(loc, radius)
	for _, drop in pairs(GetDroppedItemList() or {}) do
		if drop ~= nil and drop.item ~= nil and drop.location ~= nil then
			local n = drop.item:GetName()
			if (n == 'item_aegis' or n == 'item_cheese' or n == 'item_refresher_shard' or n == 'item_roshans_banner')
			and J.GetDistance(drop.location, loc) <= radius then
				return true
			end
		end
	end
	return false
end

function S.CanUrsaSoloRoshan(bot)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
	if bot:GetUnitName() ~= 'npc_dota_hero_ursa' then return false end
	if not J.IsRoshanAlive() then return false end

	local hasLifesteal = false
	for slot = 0, 5 do
		local item = bot:GetItemInSlot(slot)
		if item ~= nil then
			local n = item:GetName()
			if n == 'item_lifesteal' or n == 'item_vladmir' or n == 'item_satanic' or n == 'item_mask_of_madness' then
				hasLifesteal = true
				break
			end
		end
	end
	if not hasLifesteal then return false end

	local ab2 = bot:GetAbilityByName('ursa_overpower')
	local ab3 = bot:GetAbilityByName('ursa_fury_swipes')
	local abR = bot:GetAbilityByName('ursa_enrage')
	-- With Double-Overpower pre-charge (6s wait -> 12 consecutive hits) + Enrage (-80% dmg / -50% stun),
	-- Ursa can cleanly solo Roshan starting at Overpower Lv3 + Fury Swipes Lv4 + Enrage Lv1 + Morbid Mask!
	if ab2 == nil or ab2:GetLevel() < 3 then return false end
	if ab3 == nil or ab3:GetLevel() < 4 then return false end
	if abR == nil or abR:GetLevel() < 1 then return false end
	return true
end

function S.IsRoshanCommitted()
	return State.roshanCampaign ~= nil and State.roshanCampaign.active == true
end

local function ResolveRoshanLocation(bot, now, roshAlive)
	-- 1. If a live Roshan is visible anywhere (even walking between pits at dusk/dawn), track it directly!
	if State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive() then
		State.roshanPitOverride = nil
		return State.roshanLiveUnit:GetLocation()
	end
	State.roshanLiveUnit = nil
	if now - (State.roshanLastScan or -100) >= 0.6 then
		State.roshanLastScan = now
		for _, u in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS) or {}) do
			if u ~= nil and not u:IsNull() and u:IsAlive() and string.find(u:GetUnitName(), 'roshan') then
				State.roshanLiveUnit = u
				State.roshanPitOverride = nil
				return u:GetLocation()
			end
		end
	end

	-- 2. Use opposite-pit override if predicted pit was recently verified empty while Roshan is alive
	local loc = J.GetCurrentRoshanLocation()
	if State.roshanPitOverride ~= nil and now < State.roshanPitOverride.untilTime then
		loc = State.roshanPitOverride.loc
	else
		State.roshanPitOverride = nil
	end

	-- 3. Self-healing empty-pit check: if Roshan is alive and bot is inside the pit with vision but no Roshan,
	--    flip immediately to the other river pit (handles Night Stalker / Phoenix day-night shifts!)
	if roshAlive and bot ~= nil and not bot:IsNull() and bot:IsAlive() and GetUnitToLocationDistance(bot, loc) <= 340 then
		local found = false
		for _, c in pairs(bot:GetNearbyNeutralCreeps(850) or {}) do
			if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'roshan') then
				State.roshanLiveUnit = c
				found = true
				break
			end
		end
		if not found and IsLocationVisible(loc) then
			local altLoc = (J.GetDistance(loc, J.Utils.RadiantRoshanLoc) < 500)
				and J.Utils.DireRoshanLoc
				or J.Utils.RadiantRoshanLoc
			State.roshanPitOverride = { loc = altLoc, untilTime = now + 25.0 }
			loc = altLoc
		end
	end

	return loc
end

-- Patch 7.42 Roshan squad feasibility evaluator:
-- Models Roshan's HP (6000 + 130/min), 30 base armor minus squad armor-reduction items/heroes,
-- Rosh-killer DPS bonuses, squad sustain/lifesteal, and reasonable kill duration (<=38s).
function S.EvaluateRoshanSquadCanKill(units, now, turbo, assumeFullHp)
	if units == nil or #units == 0 then
		return { canKill = false, killSec = 999, effDps = 0, roshHp = 6000, reason = "no_units" }
	end
	if #units == 1 and S.CanUrsaSoloRoshan(units[1]) then
		return { canKill = true, killSec = 18.0, effDps = 450, roshHp = 7500, reason = "ursa_solo" }
	end

	local m = math.max(0, (now or 900) / 60.0) * (turbo and 1.4 or 1.0)
	local roshHp = 6000.0 + 130.0 * m
	local armorMinus = 0
	local hasDeso, hasAC, hasSolar = false, false, false
	local hasSustain = false
	for i = 1, #units do
		local u = units[i]
		if u ~= nil and not u:IsNull() then
			local uName = u:GetUnitName() or ""
			if not hasDeso and J.HasItem(u, 'item_desolator') then hasDeso = true; armorMinus = armorMinus + 6 end
			if not hasAC and J.HasItem(u, 'item_assault') then hasAC = true; armorMinus = armorMinus + 5 end
			if not hasSolar and (J.HasItem(u, 'item_solar_crest') or J.HasItem(u, 'item_blight_stone')) then hasSolar = true; armorMinus = armorMinus + 2 end
			if uName == 'npc_dota_hero_slardar' then armorMinus = armorMinus + 14
			elseif uName == 'npc_dota_hero_elder_titan' then armorMinus = armorMinus + 12
			elseif uName == 'npc_dota_hero_templar_assassin' or uName == 'npc_dota_hero_dazzle' then armorMinus = armorMinus + 6
			elseif uName == 'npc_dota_hero_nevermore' or uName == 'npc_dota_hero_vengefulspirit' or uName == 'npc_dota_hero_alchemist' then armorMinus = armorMinus + 5
			elseif uName == 'npc_dota_hero_snapfire' then armorMinus = armorMinus + 4 end

			if J.HasItem(u, 'item_lifesteal') or J.HasItem(u, 'item_vladmir') or J.HasItem(u, 'item_satanic')
			or J.HasItem(u, 'item_mask_of_madness') or J.HasItem(u, 'item_crimson_guard') or J.HasItem(u, 'item_mekansm') or J.HasItem(u, 'item_guardian_greaves')
			or uName == 'npc_dota_hero_ursa' or uName == 'npc_dota_hero_huskar' or uName == 'npc_dota_hero_life_stealer'
			or uName == 'npc_dota_hero_alchemist' or uName == 'npc_dota_hero_skeleton_king' or uName == 'npc_dota_hero_juggernaut'
			or uName == 'npc_dota_hero_abaddon' or uName == 'npc_dota_hero_omniknight' or uName == 'npc_dota_hero_dazzle'
			or uName == 'npc_dota_hero_witch_doctor' or uName == 'npc_dota_hero_warlock' or uName == 'npc_dota_hero_chen'
			or uName == 'npc_dota_hero_wisp' or uName == 'npc_dota_hero_troll_warlord' then
				hasSustain = true
			end
		end
	end

	local roshArmor = math.max(0.0, 30.0 - armorMinus)
	local physMult = 1.0 / (1.0 + 0.06 * roshArmor)
	local totalEffDps = 0
	local totalSquadHp = 0
	local maxHeroHp = 0
	local sumHpPct = 0
	local validCount = 0

	for i = 1, #units do
		local u = units[i]
		if u ~= nil and not u:IsNull() then
			validCount = validCount + 1
			local uName = u:GetUnitName() or ""
			local maxHp = math.max(400, (u.GetMaxHealth and u:GetMaxHealth()) or 1200)
			local curHp = assumeFullHp and maxHp or math.max(0, (u.GetHealth and u:GetHealth()) or maxHp)
			local hpPct = curHp / maxHp
			sumHpPct = sumHpPct + hpPct
			totalSquadHp = totalSquadHp + curHp
			if curHp > maxHeroHp then maxHeroHp = curHp end

			local dmg = (u.GetAttackDamage and u:GetAttackDamage()) or 65
			local spa = (u.GetSecondsPerAttack and u:GetSecondsPerAttack()) or 1.35
			if spa <= 0.12 then spa = 1.35 end
			local rawPhysDps = dmg / spa
			local lv = (u.GetLevel and u:GetLevel()) or 10

			-- Hero-specific Rosh-killing amplifiers
			local mult = 1.0
			local bonusEffDps = 0
			if uName == 'npc_dota_hero_ursa' then mult = 2.35
			elseif uName == 'npc_dota_hero_lone_druid' then mult = 1.65
			elseif uName == 'npc_dota_hero_meepo' then mult = 1.55
			elseif uName == 'npc_dota_hero_troll_warlord' then mult = 1.45
			elseif uName == 'npc_dota_hero_lycan' then mult = 1.35
			elseif uName == 'npc_dota_hero_templar_assassin' or uName == 'npc_dota_hero_slardar' or uName == 'npc_dota_hero_alchemist' then mult = 1.25
			elseif uName == 'npc_dota_hero_huskar' then bonusEffDps = 95 + lv * 6
			elseif uName == 'npc_dota_hero_phantom_assassin' or uName == 'npc_dota_hero_clinkz' or uName == 'npc_dota_hero_drow_ranger' then mult = 1.22
			elseif uName == 'npc_dota_hero_life_stealer' then bonusEffDps = 55 end

			-- Modest sustained spell DPS (against Roshan's 55% magic resistance)
			local spellEffDps = (22 + lv * 3.0) * 0.45
			totalEffDps = totalEffDps + (rawPhysDps * mult * physMult) + spellEffDps + bonusEffDps
		end
	end

	if validCount == 0 then
		return { canKill = false, killSec = 999, effDps = 0, roshHp = roshHp, reason = "no_units" }
	end

	local killSec = (totalEffDps > 1.0) and (roshHp / totalEffDps) or 999.0
	local roshOutDps = ((75.0 + 6.0 * m) / 1.8) * 0.62 + 16.0
	local totalIncoming = roshOutDps * killSec
	local sustainMult = hasSustain and 1.85 or 1.15
	local avgHpPct = sumHpPct / validCount

	local countOk = (validCount >= 2) or (validCount == 1 and hasSustain and killSec <= 25.0 and totalSquadHp >= 1800)
	local timeOk = killSec <= 38.0
	local tankOk = (totalSquadHp * sustainMult >= totalIncoming * 1.10) and (maxHeroHp >= 900) and (assumeFullHp or avgHpPct >= 0.45)
	local canKill = countOk and timeOk and tankOk
	local reason = canKill and "ok" or (not countOk and "too_few_heroes" or (not timeOk and "dps_too_low" or "hp_too_low"))

	return {
		canKill = canKill,
		killSec = killSec,
		effDps = totalEffDps,
		roshHp = roshHp,
		roshArmor = roshArmor,
		totalSquadHp = totalSquadHp,
		reason = reason,
	}
end

function S.EvaluateRoshanDecision(bot)
	S.UpdateTracker()
	local now = DotaTime()
	local turbo = IsTurbo()
	local roshAlive = J.IsRoshanAlive()
	local roshLoc = ResolveRoshanLocation(bot, now, roshAlive)
	local stagingLoc, stagingTowerSlot = GetNearestAlliedTowerStagingLoc(roshLoc)
	local towerName = GetTowerDisplayName(stagingTowerSlot)
	local humanWaitSec = turbo and 35.0 or 45.0

	local aliveAllies = 0
	local aliveBots = 0
	local aliveEnemies = 0
	local longDeadEnemies = 0
	local longDeadThreshold = turbo and 15.0 or 30.0
	local allAliveUnits, allAliveBotUnits = {}, {}
	for _, ally in pairs(State.allies) do
		if ally.alive then
			aliveAllies = aliveAllies + 1
			if ally.unit ~= nil and not ally.unit:IsNull() then
				allAliveUnits[#allAliveUnits + 1] = ally.unit
				if not ally.isHuman then
					allAliveBotUnits[#allAliveBotUnits + 1] = ally.unit
				end
			end
			if not ally.isHuman then aliveBots = aliveBots + 1 end
		end
	end
	for _, enemy in pairs(State.enemies) do
		if enemy.alive then
			aliveEnemies = aliveEnemies + 1
		elseif enemy.reviveTime > longDeadThreshold then
			longDeadEnemies = longDeadEnemies + 1
		end
	end
	local deadAllies = 5 - aliveAllies
	local deadEnemies = 5 - aliveEnemies

	local myTeam = GetTeam()
	local ourAncient = GetAncient(myTeam)
	local ancientUnderSiege = ourAncient ~= nil and J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 1600) >= 2 and J.GetHP(ourAncient) < 0.75
	local baseSafe = J.Utils.CountEnemyHeroesOnHighGround(myTeam) == 0
		and (ourAncient == nil or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2400) == 0)

	-- Detect brand-new human ping on Roshan pit (uses GameTime() + strict deduplication!)
	local humanPingApproved = false
	local humanPingFullEval = nil
	local humanPingBotsEval = nil
	local pingHuman, roshPing = DetectNewHumanPingNear({ roshLoc, J.Utils.RadiantRoshanLoc, J.Utils.DireRoshanLoc }, 1150, State.lastRoshanPingTime)
	if pingHuman ~= nil and roshPing ~= nil then
		State.lastRoshanPingTime = roshPing.time
		local replyBot = (bot ~= nil and not bot:IsNull()) and bot or nil
		local activeCamp = State.roshanCampaign
		if not roshAlive then
			local msg = Localization.Get('say_roshan_ping_not_up')
			if msg and replyBot ~= nil then
				SendTeamChatOnce(replyBot, 'roshan_ping_reply', msg, 1.0)
			end
		elseif activeCamp ~= nil and activeCamp.active then
			-- Already gathering/active -> reset human arrival wait timer cleanly!
			activeCamp.humanWaitDeadline = now + humanWaitSec
			activeCamp.gatherStartedAt = now
			activeCamp.lastHumanCallAt = now
			local remSec = math.max(1, math.ceil(activeCamp.humanWaitDeadline - now))
			local fmt = Localization.Get('say_roshan_ping_reset')
			if fmt and replyBot ~= nil then
				local okFmt, msg = pcall(string.format, fmt, remSec, towerName)
				if SendTeamChatOnce(replyBot, 'roshan_ping_reply', okFmt and msg or fmt, 1.0) then
					pcall(replyBot.ActionImmediate_Ping, replyBot, stagingLoc.x, stagingLoc.y, true)
				end
			end
		else
			humanPingFullEval = S.EvaluateRoshanSquadCanKill(allAliveUnits, now, turbo, true)
			humanPingBotsEval = S.EvaluateRoshanSquadCanKill(allAliveBotUnits, now, turbo, true)
			if not baseSafe or not humanPingFullEval.canKill then
				local msg = Localization.Get('say_roshan_ping_reject')
				if msg and replyBot ~= nil then
					SendTeamChatOnce(replyBot, 'roshan_ping_reply', msg, 1.0)
				end
			else
				humanPingApproved = true
				State.roshanAbortCooldownUntil = -100
				State.tormentorHumanTriggered = false
				State.tormentorLockActive = false
			end
		end
	end

	-- First Tormentor hard lock prevents STARTING a new bot-initiated Roshan, but NEVER hijacks
	-- an already-committed Roshan fight or an accepted human Roshan ping!
	if not S.IsRoshanCommitted() and not humanPingApproved and S.GetTormentorLockLevel() == "hard" then
		return { active = false, isSolo = false, phase = "yield_tormentor", reason = "tormentor_hard", roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
	end

	-- 1. Check active committed team Roshan campaign (STRICT exit rules + two-phase gather -> attack!)
	local camp = State.roshanCampaign
	if camp ~= nil and camp.active then
		local shouldExit = false
		local exitReason = nil

		if not roshAlive then
			if camp.roshKilledAt == nil then
				camp.roshKilledAt = now
			end
			-- Brief grace (up to 5.5s) only while Aegis/Cheese/Shard is still on the ground
			if not HasRoshanDropsNear(roshLoc, 1200) or (now - camp.roshKilledAt) > 5.5 then
				shouldExit = true
				exitReason = "roshan_dead"
			end
		elseif deadAllies > deadEnemies + 1 then
			-- Ally deaths exceed enemy deaths by >1
			shouldExit = true
			exitReason = "ally_death_deficit"
		elseif aliveAllies < 3 then
			-- Fewer than 3 allies alive (bloodbath, neither side can kill Roshan)
			shouldExit = true
			exitReason = "too_few_allies"
		elseif ancientUnderSiege then
			shouldExit = true
			exitReason = "ancient_siege"
		elseif camp.reason ~= "rosh_human_ping" and IsEnemyThreateningOurHighGround() then
			local roshHpCheck = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive())
				and J.GetHP(State.roshanLiveUnit) or 1.0
			-- Never trade our High Ground / T3 + Barracks for a Roshan that isn't almost dead (>35% HP)!
			if camp.stage ~= "attack" or roshHpCheck > 0.35 then
				shouldExit = true
				exitReason = "enemy_pressing_hg"
			end
		elseif camp.stage == "attack" then
			-- Track when the squad actually engages Roshan inside the pit (not walking time from enemy HG!)
			local roshHpPct = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive())
				and J.GetHP(State.roshanLiveUnit) or 1.0
			local alliesAtPit = 0
			for _, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, roshLoc) <= 750 then
					alliesAtPit = alliesAtPit + 1
				end
			end
			if camp.pitEngagedAt == nil and (roshHpPct < 0.99 or alliesAtPit >= 2) then
				camp.pitEngagedAt = now
			end
			local pitCombatDur = camp.pitEngagedAt ~= nil and (now - camp.pitEngagedAt) or 0
			local totalCampaignDur = now - (camp.startedAt or now)
			if totalCampaignDur >= 105.0 and roshHpPct > 0.45 then
				shouldExit = true
				exitReason = "squad_battered"
			elseif pitCombatDur >= 6.0 and roshHpPct > 0.12 then
				-- Abort BEFORE anyone dies to Roshan: inspect pit fighters' highest remaining HP & core average!
				-- (Never lock behind roshHpPct > 0.55 — Dire lost 2 heroes when Roshan was ~45% HP!)
				local pitCores, pitCoreHp = 0, 0
				local pitFighters, maxFighterHpPct, maxFighterHp = 0, 0, 0
				for _, ally in pairs(State.allies) do
					if ally.alive and ally.loc ~= nil and ally.unit ~= nil and not ally.unit:IsNull() then
						local dPit = J.GetDistance(ally.loc, roshLoc)
						if dPit <= 1150 then
							local isCore = (ally.pos ~= nil and ally.pos <= 3)
							local isFighter = isCore or dPit <= 560
							if isFighter then
								local hpPct = ally.hp or 1.0
								local rawHp = ally.unit:GetHealth() or 0
								pitFighters = pitFighters + 1
								if hpPct > maxFighterHpPct then maxFighterHpPct = hpPct end
								if rawHp > maxFighterHp then maxFighterHp = rawHp end
								if isCore then
									pitCores = pitCores + 1
									pitCoreHp = pitCoreHp + hpPct
								end
							end
						end
					end
				end
				local avgCoreHp = (pitCores >= 1) and (pitCoreHp / pitCores) or maxFighterHpPct
				if (pitFighters >= 1 and (maxFighterHpPct < 0.26 or maxFighterHp < 340))
				or (pitCores >= 1 and avgCoreHp < 0.30 and roshHpPct > 0.18)
				or (pitCombatDur >= 20.0 and roshHpPct > 0.50 and avgCoreHp < 0.42)
				or (pitCombatDur >= 60.0 and roshHpPct > 0.25)
				then
					shouldExit = true
					exitReason = "squad_battered"
				end
			end
		end

		if shouldExit then
			if exitReason ~= "roshan_dead" then
				local abortCd = (exitReason == "squad_battered")
					and (turbo and 95.0 or 180.0)
					or (turbo and 75.0 or 120.0)
				State.roshanAbortCooldownUntil = now + abortCd
			end
			State.roshanCampaign = nil
			return { active = false, isSolo = false, phase = "exited", reason = exitReason, roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
		end

		camp.healFlags = camp.healFlags or {}
		local needHeal = CheckBotNeedsFountainRefill(bot, camp.healFlags, roshLoc, camp.stage ~= "attack")

		-- Two-phase sticky transition: "gather" (at nearest allied tower) -> "attack" (march to Roshan pit!)
		if camp.stage ~= "attack" and roshAlive then
			local gatheredAllies = 0
			local gatheredBots = 0
			local humanGathered = false
			local gatheredUnits = {}
			for pid, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil and not camp.healFlags[pid] then
					local atTower = J.GetDistance(ally.loc, stagingLoc) <= 1400
					local atPit = J.GetDistance(ally.loc, roshLoc) <= 1600
					if atTower or atPit then
						gatheredAllies = gatheredAllies + 1
						if ally.isHuman then
							humanGathered = true
						else
							gatheredBots = gatheredBots + 1
						end
						if ally.unit ~= nil and not ally.unit:IsNull() then
							gatheredUnits[#gatheredUnits + 1] = ally.unit
						end
					end
				end
			end
			if aliveBots >= 3 and gatheredBots >= aliveBots then
				if camp.fullBotsAt == nil then camp.fullBotsAt = now end
			else
				camp.fullBotsAt = nil
			end

			local gatherEval = S.EvaluateRoshanSquadCanKill(gatheredUnits, now, turbo, false)
			local roshDamaged = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and J.GetHP(State.roshanLiveUnit) < 0.95)

			-- If bots alone cannot beat Roshan without the human, run a 10s countdown callout & disband on expiry!
			if camp.needsHuman and not humanGathered and not gatherEval.canKill and not roshDamaged then
				if camp.humanWaitDeadline == nil then
					camp.humanWaitDeadline = now + humanWaitSec
				end
				if now >= camp.humanWaitDeadline then
					if bot ~= nil and not bot:IsNull() then
						local msg = Localization.Get('say_roshan_abort_wait')
						if msg then SendTeamChatOnce(bot, 'roshan_abort_wait', msg, 10) end
					end
					State.roshanAbortCooldownUntil = now + (turbo and 55.0 or 90.0)
					State.roshanCampaign = nil
					return { active = false, isSolo = false, phase = "exited", reason = "human_wait_timeout", roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
				elseif bot ~= nil and not bot:IsNull() and bot:IsAlive() then
					if camp.lastHumanCallAt == nil or (now - camp.lastHumanCallAt) >= 10.0 then
						local remSec = math.max(1, math.ceil(camp.humanWaitDeadline - now))
						local fmt = Localization.Get('say_roshan_call_human_countdown')
						if fmt then
							local okFmt, msg = pcall(string.format, fmt, remSec, towerName)
							if SendTeamChatOnce(bot, 'roshan_human_countdown', okFmt and msg or fmt, 9.5) then
								pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
							end
						end
						camp.lastHumanCallAt = now
					end
				end
			else
				if humanGathered or gatherEval.canKill then
					camp.humanWaitDeadline = nil
					camp.lastHumanCallAt = nil
				end
				local fullTeamReady = (aliveAllies >= 3 and gatheredAllies >= aliveAllies)
				local botsReadyAfterGrace = (camp.fullBotsAt ~= nil and (now - camp.fullBotsAt) >= 15.0 and gatheredBots >= math.min(4, aliveBots))
				local gatherTimeout = ((now - (camp.gatherStartedAt or camp.startedAt)) >= 40.0)
				if (gatherEval.canKill and (fullTeamReady or botsReadyAfterGrace or (gatherTimeout and gatheredAllies >= 3)))
				or (roshDamaged and gatheredAllies >= 3) then
					camp.stage = "attack"
					camp.attackStartedAt = now
				elseif gatherTimeout and not gatherEval.canKill then
					if bot ~= nil and not bot:IsNull() then
						local msg = Localization.Get('say_roshan_abort_wait')
						if msg then SendTeamChatOnce(bot, 'roshan_abort_wait', msg, 10) end
					end
					State.roshanAbortCooldownUntil = now + (turbo and 60.0 or 100.0)
					State.roshanCampaign = nil
					return { active = false, isSolo = false, phase = "exited", reason = "gather_weak_timeout", roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
				end
			end
		end

		local phase = (not roshAlive) and "pickup" or (camp.stage == "attack" and "attack" or "gather")
		return {
			active = true,
			isSolo = false,
			phase = phase,
			reason = camp.reason,
			roshanLoc = roshLoc,
			stagingLoc = stagingLoc,
			needHeal = needHeal,
			desire = 0.96,
		}
	end

	-- 2. Try starting a new team Roshan campaign:
	--    Precondition: 5 allies alive + >=14m (Turbo 10m) + Roshan alive + base safe
	--    Push-first rule: if an active team push campaign is already underway (e.g. just wiped
	--    the enemy mid-push!), finish taking that tower (and both Barracks for T3!) BEFORE Roshan!
	local minRoshTime = turbo and (10 * 60) or (14 * 60)
	local stalemateNeeded = turbo and (3.5 * 60) or (5 * 60)
	local stalemateDur = State.stalemateSince and (now - State.stalemateSince) or 0
	local isStalemate = stalemateDur >= stalemateNeeded
	local isWindow = longDeadEnemies >= 2

	local activePushInProgress = false
	local pCamp = State.pushCampaign
	if pCamp ~= nil and pCamp.active then
		local pObjLoc = GetLaneObjectiveLocation(pCamp.lane, pCamp.targetTier)
		local alliesPressingObj = CountAliveAlliesNearLoc(pObjLoc, 3200)
		-- Stay committed to finish our target tower (and BOTH Barracks for T3!) during any active push/wipe;
		-- only let a pure stalemate Roshan (not window, <2 enemies dead, nobody pressing outer tower) break an outer deadlock.
		if deadEnemies >= 2 or pCamp.targetTier >= 3 or alliesPressingObj >= 1 or not isStalemate then
			activePushInProgress = true
		end
	end

	local isPostHG = (now <= (State.postHGRoshanPendingUntil or -100))

	if roshAlive and baseSafe then
		local roshOnCooldown = (now < (State.roshanAbortCooldownUntil or -100))
		local nearPitRelocation = ((now % 300) >= 250)
		local teamTriggerReason = nil
		if humanPingApproved then
			teamTriggerReason = "rosh_human_ping"
		elseif isPostHG and aliveAllies >= 4 and not roshOnCooldown then
			-- Immediately take Roshan right after breaking High Ground (T3 + both Barracks) before 2nd HG!
			teamTriggerReason = "rosh_post_hg"
			State.postHGRoshanPendingUntil = -100
		elseif not activePushInProgress and not roshOnCooldown and not nearPitRelocation and aliveAllies >= 5 and now >= minRoshTime and (isStalemate or isWindow) then
			if CanTeamTakeRoshanNow(now, isWindow) then
				teamTriggerReason = isWindow and "rosh_window" or "rosh_stalemate"
			end
		end

		if teamTriggerReason ~= nil then
			State.pushCampaign = nil
			State.gankPlan = nil
			local initHealFlags = {}
			local healthyAllies = {}
			local humanHealthyInGroup = false
			for pid, ally in pairs(State.allies) do
				if ally.alive and ally.unit ~= nil and not ally.unit:IsNull() and ally.loc ~= nil then
					local needsRefill = CheckBotNeedsFountainRefill(ally.unit, initHealFlags, roshLoc, true)
					if not needsRefill then
						healthyAllies[#healthyAllies + 1] = ally
					end
				end
			end

			local botsEval = humanPingBotsEval or S.EvaluateRoshanSquadCanKill(allAliveBotUnits, now, turbo, true)
			local fullEval = humanPingFullEval or S.EvaluateRoshanSquadCanKill(allAliveUnits, now, turbo, true)
			local needsHuman = (not botsEval.canKill) and (aliveAllies > aliveBots)

			-- Skip backward tower-gather when our healthy squad is ALREADY grouped together (especially right after
			-- breaking High Ground `rosh_post_hg`!) — UNLESS bots need the human and the human isn't in the group!
			local skipGather = false
			if #healthyAllies >= 3 then
				local cx, cy = 0, 0
				for i = 1, #healthyAllies do
					cx = cx + healthyAllies[i].loc.x
					cy = cy + healthyAllies[i].loc.y
				end
				cx = cx / #healthyAllies
				cy = cy / #healthyAllies
				local centroid = Vector(cx, cy, 0)
				local groupedHealthy = 0
				local groupedHealthyCores = 0
				local sumDistRosh, sumDistStage = 0, 0
				for i = 1, #healthyAllies do
					if J.GetDistance(healthyAllies[i].loc, centroid) <= 2800 then
						groupedHealthy = groupedHealthy + 1
						if healthyAllies[i].isHuman then humanHealthyInGroup = true end
						if healthyAllies[i].pos ~= nil and healthyAllies[i].pos <= 3 then
							groupedHealthyCores = groupedHealthyCores + 1
						end
						sumDistRosh = sumDistRosh + J.GetDistance(healthyAllies[i].loc, roshLoc)
						sumDistStage = sumDistStage + J.GetDistance(healthyAllies[i].loc, stagingLoc)
					end
				end
				local stageToRosh = J.GetDistance(stagingLoc, roshLoc)
				if teamTriggerReason == "rosh_post_hg" and (groupedHealthy >= 4 or (groupedHealthy >= 3 and groupedHealthyCores >= 2)) then
					skipGather = true
				elseif groupedHealthy >= 4 and (sumDistRosh / groupedHealthy) <= ((sumDistStage / groupedHealthy) + stageToRosh + 800) then
					skipGather = true
				end
			end
			if needsHuman and not humanHealthyInGroup then
				skipGather = false
			end

			local initStage = skipGather and "attack" or "gather"
			State.roshanCampaign = {
				active = true,
				startedAt = now,
				reason = teamTriggerReason,
				roshKilledAt = nil,
				stage = initStage,
				attackStartedAt = skipGather and now or nil,
				pitEngagedAt = nil,
				gatherStartedAt = now,
				fullBotsAt = nil,
				healFlags = initHealFlags,
				needsHuman = needsHuman,
				humanTriggered = (teamTriggerReason == "rosh_human_ping"),
				humanWaitDeadline = (needsHuman and not skipGather) and (now + humanWaitSec) or nil,
				lastHumanCallAt = now,
			}
			if bot ~= nil and not bot:IsNull() then
				if teamTriggerReason == "rosh_human_ping" then
					local fmt = Localization.Get('say_roshan_ping_accept')
					if fmt then
						local okFmt, msg = pcall(string.format, fmt, math.max(8, math.ceil(fullEval.killSec)), towerName)
						if SendTeamChatOnce(bot, 'roshan_ping_reply', okFmt and msg or fmt, 1.0) then
							local pLoc = skipGather and roshLoc or stagingLoc
							pcall(bot.ActionImmediate_Ping, bot, pLoc.x, pLoc.y, true)
						end
					end
				elseif skipGather then
					local msg = Localization.Get('say_roshan_go_direct')
					if msg and SendTeamChatOnce(bot, 'roshan_go_call', msg, 30) then
						pcall(bot.ActionImmediate_Ping, bot, roshLoc.x, roshLoc.y, true)
					end
				else
					local fmt = Localization.Get('say_roshan_go')
					if fmt then
						local okFmt, msg = pcall(string.format, fmt, towerName)
						msg = okFmt and msg or fmt
						if SendTeamChatOnce(bot, 'roshan_go_call', msg, 30) then
							pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
						end
					end
				end
			end
			local needHeal = CheckBotNeedsFountainRefill(bot, State.roshanCampaign.healFlags, roshLoc, not skipGather)
			return {
				active = true,
				isSolo = false,
				phase = initStage,
				reason = teamTriggerReason,
				roshanLoc = roshLoc,
				stagingLoc = stagingLoc,
				needHeal = needHeal,
				desire = 0.96,
			}
		end
	end

	-- 3. Special Solo Ursa Sneak: Morbid/Lifesteal + Overpower Lv4 + Fury Swipes Lv4 -> sneak solo whenever Rosh is alive!
	if bot ~= nil and not bot:IsNull() and baseSafe then
		if S.CanUrsaSoloRoshan(bot) then
			local enemiesAtPit = J.GetEnemiesNearLoc(roshLoc, 1200)
			if not (#enemiesAtPit >= 2 and J.GetHP(bot) < 0.35) then
				State.ursaRoshHealFlags = State.ursaRoshHealFlags or {}
				local needHeal = CheckBotNeedsFountainRefill(bot, State.ursaRoshHealFlags, roshLoc, false)
				return {
					active = true,
					isSolo = true,
					phase = "solo_ursa",
					reason = "ursa_solo_rosh",
					roshanLoc = roshLoc,
					stagingLoc = stagingLoc,
					needHeal = needHeal,
					desire = 0.92,
				}
			end
		elseif bot:GetUnitName() == 'npc_dota_hero_ursa' and not roshAlive and GetUnitToLocationDistance(bot, roshLoc) <= 1000 and HasRoshanDropsNear(roshLoc, 1000) then
			return {
				active = true,
				isSolo = true,
				phase = "pickup",
				reason = "ursa_pickup_aegis",
				roshanLoc = roshLoc,
				stagingLoc = stagingLoc,
				needHeal = false,
				desire = 0.95,
			}
		end
	end

	return {
		active = false,
		isSolo = false,
		phase = "inactive",
		reason = activePushInProgress and "defer_active_push" or "none",
		roshanLoc = roshLoc,
		stagingLoc = stagingLoc,
		needHeal = false,
		desire = 0,
	}
end

-- ============================================================================
-- 10. Neutral Camp Clear-Time Estimator & Opportunistic Farming (Patch 7.42)
-- ============================================================================
local PASSIVE_AOE_FARM_ABILITIES = {
	"sven_great_cleave",
	"luna_moon_glaive",
	"medusa_split_shot",
	"templar_assassin_psi_blades",
	"kunkka_tidebringer",
	"tiny_tree_grab",
	"axe_counter_helix",
	"meepo_divided_we_stand",
	"phantom_lancer_juxtapose",
	"naga_siren_mirror_image",
	"terrorblade_conjure_image",
	"magnataur_empower",
}

local ACTIVE_AOE_FARM_ABILITIES = {
	"alchemist_acid_spray",
	"bristleback_quill_spray",
	"leshrac_pulse_nova",
	"sandking_sand_storm",
	"gyrocopter_flak_cannon",
	"batrider_firefly",
	"lina_dragon_slave",
	"death_prophet_crypt_swarm",
	"razor_plasma_field",
	"shredder_whirling_death",
	"nevermore_shadowraze1",
	"queenofpain_scream_of_pain",
	"dark_seer_ion_shell",
	"primal_beast_trample",
	"meepo_poof",
	"slardar_slithereen_crush",
	"dragon_knight_breathe_fire",
	"jakiro_dual_breath",
	"bex_cosmic_horrors",
	"bex_shriek",
}

local function HeroHasTrainedAny(bot, abilityNames)
	if bot == nil or bot:IsNull() then return false end
	for i = 1, #abilityNames do
		local ab = bot:GetAbilityByName(abilityNames[i])
		if ab ~= nil and ab:IsTrained() then
			return true
		end
	end
	return false
end

-- Estimate realistic multi-target neutral camp clearing DPS for `bot`.
-- Accounts for right-click DPS, cleave/lightning/Radiance items, and AoE farming skills.
function S.EstimateHeroCampDPS(bot, creepCount)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return 0 end
	local n = math.max(1, creepCount or 1)
	local atkDmg = (bot.GetAttackDamage and bot:GetAttackDamage()) or 50
	if atkDmg < 20 then atkDmg = 20 end
	local aps = nil
	if bot.GetAttacksPerSecond then
		aps = bot:GetAttacksPerSecond()
	end
	if aps == nil or aps <= 0 then
		local spa = (bot.GetSecondsPerAttack and bot:GetSecondsPerAttack()) or 1.4
		aps = 1.0 / math.max(0.25, spa)
	end

	local baseAuto = math.max(20, atkDmg * aps)
	local totalDps = baseAuto
	local isMelee = (bot:GetAttackRange() or 150) <= 300

	-- Farming item bonuses
	if J.HasItem(bot, "item_bfury") then
		totalDps = totalDps + (isMelee and (15 * aps) or 0) + baseAuto * 0.55 * math.min(n - 1, 3)
	elseif J.HasItem(bot, "item_quelling_blade") then
		totalDps = totalDps + (isMelee and 8 or 4) * aps
	end
	if J.HasItem(bot, "item_mjollnir") then
		totalDps = totalDps + 0.30 * 180 * math.min(n, 4) * aps
	elseif J.HasItem(bot, "item_maelstrom") or J.HasItem(bot, "item_gleipnir") then
		totalDps = totalDps + 0.30 * 140 * math.min(n, 4) * aps
	end
	if J.HasItem(bot, "item_radiance") then
		totalDps = totalDps + 55 * n
	end

	-- Built-in cleave / bounce / illusion / AoE farm abilities
	if n >= 2 and HeroHasTrainedAny(bot, PASSIVE_AOE_FARM_ABILITIES) then
		totalDps = totalDps + baseAuto * 0.42 * math.min(n - 1, 3)
	end
	if J.GetMP(bot) >= 0.35 and HeroHasTrainedAny(bot, ACTIVE_AOE_FARM_ABILITIES) then
		local lvl = bot:GetLevel() or 1
		totalDps = totalDps + (28 + lvl * 6) * math.min(n, 3) * 0.65
	end

	return totalDps
end

-- Estimate seconds required for `bot` to walk to and clear a cluster of neutral creeps.
-- Returns { clearSec, creepCount, totalEHP, target, hasAncient, injured }.
function S.EstimateCampClearTime(bot, creeps)
	local empty = { clearSec = 999, creepCount = 0, totalEHP = 0, target = nil, hasAncient = false, injured = false }
	if bot == nil or bot:IsNull() or not bot:IsAlive() or creeps == nil then
		return empty
	end

	local valid = {}
	local totalEHP = 0
	local hasAncient = false
	local injured = false
	local minDist = 99999
	local maxHpCreep = nil
	local maxHp = -1
	local minHpCreep = nil
	local minHp = 999999

	for _, c in pairs(creeps) do
		if J.IsValid(c) and c:IsAlive() and c:CanBeSeen() and J.CanBeAttacked(c)
		and c:GetTeam() == TEAM_NEUTRAL
		and not J.IsRoshan(c) and not J.IsTormentor(c) then
			valid[#valid + 1] = c
			local hp = c:GetHealth() or 0
			local maxH = c:GetMaxHealth() or hp
			if maxH > 0 and hp < maxH * 0.85 then
				injured = true
			end
			local armor = (c.GetArmor and c:GetArmor()) or 0
			local armMult = 1.0 + (0.06 * armor) / (1.0 + 0.06 * math.abs(armor))
			totalEHP = totalEHP + hp * math.max(0.7, armMult)
			if c.IsAncientCreep and c:IsAncientCreep() then
				hasAncient = true
			end
			local d = GetUnitToUnitDistance(bot, c)
			if d < minDist then minDist = d end
			if hp > maxHp then
				maxHp = hp
				maxHpCreep = c
			end
			if hp < minHp then
				minHp = hp
				minHpCreep = c
			end
		end
	end

	local n = #valid
	if n == 0 then return empty end

	local botLvl = bot:GetLevel() or 1
	local botPos = J.GetPosition(bot)
	local hasAoeItem = J.HasItem(bot, "item_bfury") or J.HasItem(bot, "item_maelstrom")
		or J.HasItem(bot, "item_mjollnir") or J.HasItem(bot, "item_radiance") or J.HasItem(bot, "item_gleipnir")
	local target = hasAoeItem and maxHpCreep or minHpCreep

	-- Never lure low-level heroes or supports into Ancients opportunistically
	if hasAncient and (botLvl < 11 or (botPos >= 4 and botLvl < 16)) then
		return { clearSec = 999, creepCount = n, totalEHP = totalEHP, target = target, hasAncient = true, injured = injured }
	end

	local dps = S.EstimateHeroCampDPS(bot, n)
	local atkRange = math.max(150, bot:GetAttackRange() or 150)
	local ms = math.max(260, bot:GetCurrentMovementSpeed() or 320)
	local walkSec = math.max(0, minDist - atkRange) / ms
	local clearSec = walkSec + totalEHP / math.max(20, dps)

	return {
		clearSec = clearSec,
		creepCount = n,
		totalEHP = totalEHP,
		target = target,
		hasAncient = hasAncient,
		injured = injured,
	}
end

-- Find a visible neutral camp creep within `maxRange` that `bot` can clear in <= `maxClearSec` seconds
-- without delaying pushes/rotations or stealing from nearby humans/cores.
function S.FindFastOpportunisticNeutralTarget(bot, maxRange, maxClearSec)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion() then return nil end
	if J.GetHP(bot) < 0.55 then return nil end
	if bot:WasRecentlyDamagedByAnyHero(2.5) or bot:WasRecentlyDamagedByTower(2.0) then return nil end
	if #J.GetEnemiesNearLoc(bot:GetLocation(), 1400) > 0 then return nil end

	local scanRange = math.min(1600, maxRange or 700)
	local neutrals = bot:GetNearbyNeutralCreeps(scanRange)
	if neutrals == nil or #neutrals == 0 then return nil end

	local myPos = J.GetPosition(bot)
	local carriesNeedFarm = S.HasActiveCarryFarmers()
	local alliedHeroes = GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}

	local anchor = nil
	local bestDist = 99999
	for _, c in pairs(neutrals) do
		if J.IsValid(c) and c:IsAlive() and c:CanBeSeen() and J.CanBeAttacked(c)
		and c:GetTeam() == TEAM_NEUTRAL
		and not J.IsRoshan(c) and not J.IsTormentor(c) then
			local blockedByAlly = false
			for _, ally in pairs(alliedHeroes) do
				if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() then
					local dAlly = GetUnitToUnitDistance(ally, c)
					if not ally:IsBot() and dAlly <= 750 then
						blockedByAlly = true
						break
					end
					if myPos >= 4 and carriesNeedFarm and J.IsCore(ally) and dAlly <= 900 then
						blockedByAlly = true
						break
					end
				end
			end
			if not blockedByAlly then
				local d = GetUnitToUnitDistance(bot, c)
				if d < bestDist then
					bestDist = d
					anchor = c
				end
			end
		end
	end

	if anchor == nil then return nil end

	-- Group creeps belonging to the same camp (within 650u of anchor)
	local cluster = {}
	local anchorLoc = anchor:GetLocation()
	for _, c in pairs(neutrals) do
		if J.IsValid(c) and c:IsAlive() and J.CanBeAttacked(c)
		and c:GetTeam() == TEAM_NEUTRAL
		and not J.IsRoshan(c) and not J.IsTormentor(c)
		and GetUnitToLocationDistance(c, anchorLoc) <= 650 then
			cluster[#cluster + 1] = c
		end
	end

	local est = S.EstimateCampClearTime(bot, cluster)
	if est.target == nil or est.creepCount == 0 then return nil end
	if est.hasAncient and J.GetHP(bot) < 0.68 then return nil end

	-- Small hysteresis (+1.8s) if we already damaged this camp so we finish it cleanly
	local limit = (maxClearSec or 5.0) + (est.injured and 1.8 or 0)
	if est.clearSec <= limit then
		return est.target
	end
	return nil
end

-- During push wave-wait intervals, if `bot` is a fast clearer and an un-cleared camp sits in fog
-- right beside `anchorLoc` (<= 850u), return its location so the bot peeks & clears it fast.
function S.FindQuickPushGapCampToPeek(bot, anchorLoc, maxDistFromAnchor)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion() or anchorLoc == nil then return nil end
	if J.GetHP(bot) < 0.62 then return nil end
	if bot:WasRecentlyDamagedByAnyHero(2.5) or bot:WasRecentlyDamagedByTower(2.0) then return nil end
	if #J.GetEnemiesNearLoc(bot:GetLocation(), 1400) > 0 then return nil end

	local myPos = J.GetPosition(bot)
	if myPos >= 4 and S.HasActiveCarryFarmers() then return nil end
	-- Require solid clear speed before peeking a fogged camp during a push pause
	if S.EstimateHeroCampDPS(bot, 3) < 130 then return nil end

	local avail = J.Role and J.Role['availableCampTable'] or nil
	if avail == nil or #avail == 0 then return nil end

	local maxD = maxDistFromAnchor or 850
	local botLvl = bot:GetLevel() or 1
	local bestLoc = nil
	local bestDist = maxD + 1

	for _, camp in pairs(avail) do
		if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
			local cLoc = camp.cattr.location
			local isAncient = (camp.cattr.type == "ancient")
			if (not isAncient or (botLvl >= 12 and J.GetHP(bot) >= 0.72))
			and not IsLocationVisible(cLoc) then
				local dAnchor = J.GetDistance(cLoc, anchorLoc)
				if dAnchor <= maxD and dAnchor < bestDist then
					local dBot = GetUnitToLocationDistance(bot, cLoc)
					if dBot <= maxD + 300 and #J.GetAlliesNearLoc(cLoc, 700) == 0 then
						bestDist = dAnchor
						bestLoc = cLoc
					end
				end
			end
		end
	end

	return bestLoc
end

-- ============================================================================
-- 11. Laning Phase Lane-Hold, Mid Power-Rune Ownership & Wave-Push Checks
-- ============================================================================

-- Returns true during laning phase if `bot` is the ONLY alive ally holding `lane`
-- (so leaving for ganks/runes/distant wards would leave the lane completely empty!).
function S.IsOnlyAllyHoldingLane(bot, lane)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
	if DotaTime() < 0 or not J.IsInLaningPhase() then return false end

	local targetLane = lane or bot:GetAssignedLane()
	if targetLane ~= LANE_TOP and targetLane ~= LANE_MID and targetLane ~= LANE_BOT then
		return false
	end

	local laneFront = GetLaneFrontLocation(GetTeam(), targetLane, 0)
	local otherHolders = 0
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive()
		and not m:IsIllusion() and not J.IsMeepoClone(m)
		and not m:HasModifier('modifier_arc_warden_tempest_double') then
			local mHealthy = m:DistanceFromFountain() > 1500 and J.GetHP(m) >= 0.28
				and not (J.IsRetreating(m) and m:GetActiveModeDesire() > 0.75)
			if mHealthy then
				local distToFront = GetUnitToLocationDistance(m, laneFront)
				if (m:GetAssignedLane() == targetLane and distToFront <= 2300) or distToFront <= 1400 then
					otherHolders = otherHolders + 1
				end
			end
		end
	end

	return otherHolders == 0
end

-- Returns true when our Mid laner is struggling, dead, low HP, or outnumbered at river
-- so sidelane supports are allowed to rotate and help contest Power/Water Runes.
function S.DoesMidNeedRuneHelp()
	S.UpdateTracker()
	local midAlly = nil
	for _, ally in pairs(State.allies) do
		if ally.pos == 2 or (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit:GetAssignedLane() == LANE_MID) then
			midAlly = ally
			break
		end
	end

	if midAlly == nil or not midAlly.alive then
		return true
	end
	if (midAlly.hp or 1.0) < 0.42 then
		return true
	end
	if midAlly.unit ~= nil and not midAlly.unit:IsNull() and midAlly.unit:DistanceFromFountain() < 1600 then
		return true
	end

	local midFront = GetLaneFrontLocation(GetTeam(), LANE_MID, 0)
	-- Enemy rotated a support to contest Mid/river rune
	if #J.GetEnemiesNearLoc(midFront, 1800) >= 2 then
		return true
	end

	-- Find enemy midlaner (closest enemy to Mid lane front) and check if our Mid is losing badly
	local enemyMid = nil
	local bestDist = 2600
	for _, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastSeenAgo or 999) <= 25.0 then
			local d = J.GetDistance(enemy.lastLoc, midFront)
			if d < bestDist then
				bestDist = d
				enemyMid = enemy
			end
		end
	end
	if enemyMid ~= nil then
		if (enemyMid.level or 1) >= (midAlly.level or 1) + 2 then
			return true
		end
		if (enemyMid.nw or 0) >= (midAlly.nw or 0) + 1000 then
			return true
		end
	end

	return false
end

-- Returns true if our lane creep wave on `lane` has pushed up to the enemy T1 tower
-- (within `maxDistFromEnemyT1`, default 1500u, or if enemy T1 has already fallen).
function S.IsLanePushedToEnemyTower(lane, maxDistFromEnemyT1)
	if lane ~= LANE_TOP and lane ~= LANE_MID and lane ~= LANE_BOT then
		return false
	end
	local enemyTeam = GetOpposingTeam()
	local t1Slot = (lane == LANE_TOP and TOWER_TOP_1) or (lane == LANE_MID and TOWER_MID_1) or TOWER_BOT_1
	local enemyT1 = GetTower(enemyTeam, t1Slot)
	if enemyT1 == nil or enemyT1:IsNull() or not enemyT1:IsAlive() then
		return true
	end

	local enemyT1Loc = enemyT1:GetLocation()
	local thresh = maxDistFromEnemyT1 or 1500
	local ourFront = GetLaneFrontLocation(GetTeam(), lane, 0)
	if J.GetDistance(ourFront, enemyT1Loc) <= thresh then
		return true
	end
	if S.CountAlliedWaveCreepsNear(enemyT1Loc, thresh) >= 2 then
		return true
	end
	return false
end

-- ============================================================================
-- 11. State-Aware Bilateral Laning Threat Evaluator
-- ============================================================================
-- Evaluates BOTH sides' live state (local numbers 1v2 vs 2v2, 3s incoming enemy burst +
-- 2s creep aggro vs bot HP+regen, enemy HP & level lead, allied tower aura, and counter-kill
-- advantage) to classify laning posture:
--   "critical"  : Lethal burst / outnumbered focus / heavy creep chunk -> yield to RETREAT / step back!
--   "cautious"  : Disadvantaged (outnumbered, -2 levels, lower HP, high burst ratio) -> safer offset, skip suicide CS!
--   "confident" : Even or favorable -> stay forward near creep equilibrium and contest CS/denies cleanly!
function S.EvaluateLaningThreat(bot)
	local safeDefault = {
		posture = "confident",
		lethalRatio = 0,
		outnumbered = false,
		enemyLvlLead = 0,
		enemyCount = 0,
		allyCount = 1,
		heroAttackers = 0,
		creepDmg2s = 0,
		dangerousEnemy = nil,
		inAllyTowerAura = false,
	}
	if bot == nil or bot:IsNull() or not bot:IsAlive() then
		return safeDefault
	end

	local botHealth = math.max(1, bot:GetHealth() or 1)
	local botMaxHp = math.max(1, bot:GetMaxHealth() or 1)
	local botHp = botHealth / botMaxHp
	local botRegen = (bot.GetHealthRegen and bot:GetHealthRegen()) or 0
	local botLevel = (bot.GetLevel and bot:GetLevel()) or 1
	local inAllyTowerAura = bot:HasModifier('modifier_tower_aura') or bot:HasModifier('modifier_tower_aura_bonus')

	local nearbyAllies = bot:GetNearbyHeroes(1100, false, BOT_MODE_NONE) or {}
	local nearbyEnemies = bot:GetNearbyHeroes(1150, true, BOT_MODE_NONE) or {}

	local allyHealthyCount = 0
	local sawSelf = false
	for _, a in pairs(nearbyAllies) do
		if J.IsValidHero(a) and not J.IsSuspiciousIllusion(a) then
			if a == bot then sawSelf = true end
			if J.GetHP(a) >= 0.32 or a == bot then
				allyHealthyCount = allyHealthyCount + 1
			end
		end
	end
	if not sawSelf then
		allyHealthyCount = allyHealthyCount + 1
	end

	local enemyCount = 0
	local enemyHealthyCount = 0
	local maxEnemyLevel = 0
	local sumEnemyHp = 0
	local heroAttackers = 0
	local enemyBurst3s = 0
	local closestEnemy = nil
	local closestEnemyDist = math.huge
	local dangerousEnemy = nil
	local dangerousDist = math.huge

	for _, e in pairs(nearbyEnemies) do
		if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) then
			enemyCount = enemyCount + 1
			local eHp = J.GetHP(e)
			local eLv = (e.GetLevel and e:GetLevel()) or 1
			local eDist = GetUnitToUnitDistance(bot, e)
			local eRange = (e.GetAttackRange and e:GetAttackRange()) or 150
			local targetingMe = (e.GetAttackTarget and e:GetAttackTarget() == bot)
			if targetingMe then heroAttackers = heroAttackers + 1 end
			if eHp >= 0.28 then enemyHealthyCount = enemyHealthyCount + 1 end
			if eLv > maxEnemyLevel then maxEnemyLevel = eLv end
			sumEnemyHp = sumEnemyHp + eHp
			if eDist < closestEnemyDist then
				closestEnemyDist = eDist
				closestEnemy = e
			end
			if eHp >= 0.38 and eDist < dangerousDist then
				dangerousDist = eDist
				dangerousEnemy = e
			end

			if targetingMe or eDist <= eRange + 360 or eDist <= 700 then
				local est3s = 0
				if e.GetEstimatedDamageToTarget then
					est3s = e:GetEstimatedDamageToTarget(true, bot, 3.0, DAMAGE_TYPE_ALL) or 0
				end
				if est3s <= 1 then
					local eDmg = (e.GetAttackDamage and e:GetAttackDamage()) or 55
					est3s = eDmg * 2.5 + 75 + eLv * 22
				end
				local weight = 0.45
				if targetingMe or eDist <= eRange + 180 then
					weight = 1.0
				elseif eDist <= 750 then
					weight = 0.78
				end
				enemyBurst3s = enemyBurst3s + est3s * weight
			end
		end
	end

	local creepDmg2s = 0
	local enemyCreeps = bot:GetNearbyLaneCreeps(800, true) or {}
	for _, c in pairs(enemyCreeps) do
		if J.IsValid(c) and c.GetAttackTarget and c:GetAttackTarget() == bot then
			local raw = ((c.GetAttackDamage and c:GetAttackDamage()) or 20) * ((c.GetAttackSpeed and c:GetAttackSpeed()) or 1.0) * 2.0
			local act = (bot.GetActualIncomingDamage and bot:GetActualIncomingDamage(raw, DAMAGE_TYPE_PHYSICAL)) or raw
			creepDmg2s = creepDmg2s + act
		end
	end

	local recentlyDamagedHero = bot:WasRecentlyDamagedByAnyHero(2.0)
	local recentlyDamagedCreep = bot:WasRecentlyDamagedByCreep(1.2)
	local outnumbered = (enemyHealthyCount > allyHealthyCount)
	local enemyLvlLead = (enemyCount > 0) and (maxEnemyLevel - botLevel) or 0
	local avgEnemyHp = (enemyCount > 0) and (sumEnemyHp / enemyCount) or 0
	local enemyMuchHealthier = (enemyCount > 0) and ((avgEnemyHp - botHp) >= 0.25)

	local allySupportFactor = 1.0
	if allyHealthyCount > enemyHealthyCount then
		allySupportFactor = 0.75
	elseif allyHealthyCount == enemyHealthyCount and allyHealthyCount >= 2 then
		allySupportFactor = 0.85
	elseif outnumbered then
		allySupportFactor = 1.15 + 0.15 * math.max(0, enemyHealthyCount - allyHealthyCount - 1)
	end
	local towerFactor = inAllyTowerAura and 0.72 or 1.0
	local effectiveHp = math.max(120, botHealth + botRegen * 2.5)
	local lethalRatio = ((enemyBurst3s + creepDmg2s) * allySupportFactor * towerFactor) / effectiveHp

	-- Check if we have a decisive 1v1 kill advantage against a critically low enemy
	local enemyLowKillable = false
	if not outnumbered and enemyCount == 1 and closestEnemy ~= nil and J.GetHP(closestEnemy) <= 0.30 and botHp >= 0.30 then
		local ourDmg3s = (bot.GetEstimatedDamageToTarget and bot:GetEstimatedDamageToTarget(false, closestEnemy, 3.0, DAMAGE_TYPE_ALL)) or 0
		if ourDmg3s >= (closestEnemy:GetHealth() or 9999) * 0.85 then
			enemyLowKillable = true
		end
	end

	-- Respect Bex & Bogg innate Madness stacks (modifier_bex_madness_tracker, berserk triggers at 100!):
	-- Once stacks reach >= 50 during laning, back off / hold safe distance so stacks decay instead of feeding!
	local madnessStacks = 0
	if bot:HasModifier('modifier_bex_madness_tracker') then
		local mIdx = bot:GetModifierByName('modifier_bex_madness_tracker')
		if mIdx ~= nil and mIdx >= 0 then
			madnessStacks = bot:GetModifierStackCount(mIdx) or 0
		end
	end
	local bexClose = false
	if madnessStacks >= 50 then
		for _, e in pairs(nearbyEnemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and e:GetUnitName() == 'npc_dota_hero_bex' then
				if GetUnitToUnitDistance(bot, e) <= 950 then
					bexClose = true
					if dangerousEnemy == nil then dangerousEnemy = e end
					break
				end
			end
		end
	end

	local posture = "confident"
	local madnessCritical = (madnessStacks >= 75)
		or (madnessStacks >= 55 and (enemyCount >= 1 or recentlyDamagedHero or botHp < 0.78))
		or (madnessStacks >= 50 and bexClose)
	if madnessStacks >= 50 then
		lethalRatio = math.max(lethalRatio, 0.56 + (madnessStacks - 50) * 0.012)
	end

	local isCritical =
		madnessCritical
		or (enemyCount >= 1 and lethalRatio >= 0.85)
		or (recentlyDamagedHero and enemyCount >= 1 and (
			lethalRatio >= 0.60
			or botHp < 0.36
			or (outnumbered and botHp < 0.58)
			or (enemyLvlLead >= 2 and botHp < 0.52)
			or (heroAttackers >= 2 and botHp < 0.65)
		))
		or (recentlyDamagedCreep and not inAllyTowerAura and (
			(creepDmg2s / effectiveHp) >= 0.28
			or (botHp < 0.42 and creepDmg2s > 0)
		))

	if isCritical then
		posture = (enemyLowKillable and not madnessCritical) and "cautious" or "critical"
	elseif madnessStacks >= 50 or (enemyCount >= 1 and (
		lethalRatio >= 0.46
		or outnumbered
		or enemyLvlLead >= 2
		or botHp < 0.55
		or enemyMuchHealthier
	)) then
		posture = "cautious"
	end

	return {
		posture = posture,
		lethalRatio = lethalRatio,
		outnumbered = outnumbered,
		enemyLvlLead = enemyLvlLead,
		enemyCount = enemyCount,
		allyCount = allyHealthyCount,
		heroAttackers = heroAttackers,
		creepDmg2s = creepDmg2s,
		dangerousEnemy = dangerousEnemy,
		inAllyTowerAura = inAllyTowerAura,
		madnessStacks = madnessStacks,
	}
end

-- ============================================================================
-- 12. Mid-Collapse Dynamic Lane Swap (Bot-Only)
-- ============================================================================
-- When a bot Mid laner snowballs into collapse from repeated deaths and has even fallen
-- behind our own sidelanes (level + net worth), swap lanes with a healthier bot sidelaner
-- so the collapsed Mid can recover farm while a stronger hero holds Mid!
-- NEVER forces a human player to swap lanes.
local function GetReadableHeroName(unit)
	if unit == nil or unit:IsNull() then return "Hero" end
	if J.Chat and J.Chat.GetNormName then
		local ok, name = pcall(J.Chat.GetNormName, unit)
		if ok and name ~= nil and #name > 0 then
			return name
		end
	end
	local raw = unit:GetUnitName() or "Hero"
	return (string.gsub(raw, "^npc_dota_hero_", ""))
end

local function GetObservedDeaths(pid)
	local tracked = State.deathCount[pid] or 0
	local apiDeaths = (GetHeroDeaths and pid ~= nil and GetHeroDeaths(pid)) or 0
	return math.max(tracked, apiDeaths)
end

function S.EvaluateMidLaneSwap(chatBot, skipTrackerUpdate)
	if not skipTrackerUpdate then
		S.UpdateTracker()
	end
	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then
		return false
	end
	local now = DotaTime()
	local turbo = IsTurbo()
	local minSwapTime = turbo and (2.5 * 60) or (4.5 * 60)
	local maxSwapTime = turbo and (6.0 * 60) or (11.5 * 60)
	if now < minSwapTime or now > maxSwapTime then
		return false
	end
	if (State.midSwapCount or 0) >= 2 or now < (State.midSwapCooldownUntil or -100) then
		return false
	end

	-- Find current Mid laner (respects existing lane overrides!)
	local midAlly = nil
	local pos2Fallback = nil
	for _, ally in pairs(State.allies) do
		if ally.unit ~= nil and not ally.unit:IsNull() then
			if ally.unit:GetAssignedLane() == LANE_MID then
				midAlly = ally
				break
			end
			if pos2Fallback == nil and ally.pos == 2 then
				pos2Fallback = ally
			end
		end
	end
	midAlly = midAlly or pos2Fallback
	-- Never force a human Mid laner to swap!
	if midAlly == nil or midAlly.isHuman or midAlly.unit == nil or midAlly.unit:IsNull() then
		return false
	end

	local midDeaths = GetObservedDeaths(midAlly.pid)
	local midFront = GetLaneFrontLocation(GetTeam(), LANE_MID, 0)
	local enemyMid = nil
	local bestEnemyDist = 2600
	for _, enemy in pairs(State.enemies) do
		if enemy.lastLoc ~= nil and (enemy.lastSeenAgo or 999) <= 30.0 then
			local d = J.GetDistance(enemy.lastLoc, midFront)
			if d < bestEnemyDist then
				bestEnemyDist = d
				enemyMid = enemy
			end
		end
	end

	local behindEnemyMid = (enemyMid ~= nil)
		and (((enemyMid.level or 1) >= (midAlly.level or 1) + 2)
			or ((enemyMid.nw or 0) >= (midAlly.nw or 0) + 1100))
	local midCollapsed = (midDeaths >= 2)
		or (midDeaths >= 1 and behindEnemyMid)
		or (enemyMid ~= nil and (enemyMid.level or 1) >= (midAlly.level or 1) + 3)

	if not midCollapsed then
		return false
	end

	-- Find the strongest healthy BOT sidelaner who is ahead of our collapsed Mid!
	local myTeam = GetTeam()
	local bestCand = nil
	local bestCandLane = nil
	local bestScore = -1e9
	for _, cand in pairs(State.allies) do
		if cand.pid ~= midAlly.pid
		and not cand.isHuman
		and cand.unit ~= nil and not cand.unit:IsNull() then
			local candLane = cand.unit:GetAssignedLane()
			if candLane == LANE_TOP or candLane == LANE_BOT then
				local candDeaths = GetObservedDeaths(cand.pid)
				local lvlLead = (cand.level or 1) - (midAlly.level or 1)
				local nwLead = (cand.nw or 0) - (midAlly.nw or 0)
				local aheadOfMid = (lvlLead >= 1 and nwLead >= 350) or (nwLead >= 700 and lvlLead >= 0)
				local roleOk = (cand.pos == nil or cand.pos <= 4 or lvlLead >= 2)
				if candDeaths <= 1 and aheadOfMid and roleOk then
					local t1Slot = (candLane == LANE_TOP) and TOWER_TOP_1 or TOWER_BOT_1
					local t1Alive = (GetTower(myTeam, t1Slot) ~= nil)
					local roleBonus = (cand.pos == 3 and 520) or (cand.pos == 1 and 440) or (cand.pos == 4 and 180) or 0
					local score = lvlLead * 380 + nwLead * 0.45 + roleBonus + (t1Alive and 220 or 0) - candDeaths * 250
					if score > bestScore then
						bestScore = score
						bestCand = cand
						bestCandLane = candLane
					end
				end
			end
		end
	end

	if bestCand == nil or bestCandLane == nil then
		return false
	end

	-- Apply synchronized lane overrides (read by aba_global_overrides:GetAssignedLane & override_generic/mode_laning_generic!)
	if J.Role._laneOverrides == nil then
		J.Role._laneOverrides = {}
	end
	J.Role._laneOverrides[midAlly.pid] = bestCandLane
	J.Role._laneOverrides[bestCand.pid] = LANE_MID
	State.midSwapCount = (State.midSwapCount or 0) + 1
	State.midSwapCooldownUntil = now + (turbo and 60.0 or 90.0)

	local announcer = chatBot or midAlly.unit or bestCand.unit
	local fmt = Localization.Get('say_mid_lane_swap')
	if fmt and announcer ~= nil and not announcer:IsNull() then
		local okFmt, msg = pcall(string.format, fmt,
			GetReadableHeroName(midAlly.unit),
			GetLaneDisplayName(bestCandLane),
			GetReadableHeroName(bestCand.unit))
		SendTeamChatOnce(announcer, 'mid_lane_swap_' .. tostring(State.midSwapCount), okFmt and msg or fmt, 10.0)
	end
	return true, midAlly.pid, bestCand.pid, bestCandLane
end

return S
