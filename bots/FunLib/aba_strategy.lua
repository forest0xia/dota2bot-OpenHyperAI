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

local S = {}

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
	pushCampaign = nil, -- { active, lane, targetTier, startedAt, hgWaitStartAt, hgWaitDeadline, hgLastCallAt, isCounterPush }
	pushCooldownUntil = -100,
	lowHPDisbandUntil = -100,
	hgRallyCooldownUntil = -100,
	hgRallyFailCount = 0,
	lastHGPingTime = -1,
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
	postHGRetreatUntil = -100,
	tormentorWindowOpenedAt = nil,
	lastTeamObjEval = -100,
	teamObjectiveCache = nil,

	-- Map Control-Zone quadrant cache (outer towers -> safe/captured jungle quadrants)
	lastControlZoneEval = -100,
	controlZoneCache = nil,
}

local common = require(GetScriptDirectory() .. '/FunLib/strategy/common').Init(State)

local MODULES = {
	'/FunLib/strategy/tracker_combat',
	'/FunLib/strategy/lane_siege',
	'/FunLib/strategy/push_campaign',
	'/FunLib/strategy/team_objective',
	'/FunLib/strategy/tower_defense',
	'/FunLib/strategy/behind_safe_farm',
	'/FunLib/strategy/control_zone',
	'/FunLib/strategy/invade_routes',
	'/FunLib/strategy/organic_macro',
	'/FunLib/strategy/gank_squad',
	'/FunLib/strategy/tormentor_sim',
	'/FunLib/strategy/tormentor_decision',
	'/FunLib/strategy/roshan',
	'/FunLib/strategy/neutral_farming',
	'/FunLib/strategy/laning_swap',
	'/FunLib/strategy/hazard_avoidance',
}

for i = 1, #MODULES do
	require(GetScriptDirectory() .. MODULES[i]).Init(S, State, common)
end

return S
