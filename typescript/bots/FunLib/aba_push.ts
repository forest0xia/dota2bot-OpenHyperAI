import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
// eslint-disable-next-line @typescript-eslint/no-var-requires
import Customize = require("bots/Customize/general");
import { Barracks, BotActionType, BotMode, BotModeDesire, DamageType, Lane, Team, Tower, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import { IsValidUnit } from "./utils";
import { getGlobalGameState, getGlobalLocationState, getCachedAlliesNearLoc, getCachedEnemiesNearLoc, autoCleanupCache, getCachedData } from "./global_cache";

Customize.ThinkLess = Customize.Enable ? Customize.ThinkLess : 1;

/**
 * Tunables / thresholds
 * (kept from Lua; comments preserved)
 */
const pingTimeDelta = 5;
const StartToPushTime = 10 * 60; // after X mins, start considering to push.
const BOT_MODE_DESIRE_EXTRA_LOW = 0.02;

/** Module-scoped state (cache-ish). Keep small and intentional. */
let hEnemyAncient: Unit | null = null;

/** Performance cache - avoid redundant calculations between GetPushDesire (300ms) and Think (every frame) */
type CachedGameState = {
    lastUpdate: number;
    currentTime: number;
    gameMode: number;
    team: Team;
    enemyTeam: Team;
    ourAncient: Unit | null;
    enemyAncient: Unit | null;
    aliveAllyCount: number;
    aliveEnemyCount: number;
    aliveAllyCoreCount: number;
    aliveEnemyCoreCount: number;
    teamNetworth: number;
    enemyNetworth: number;
    averageLevel: number;
    hasAegis: boolean;
    isEarlyGame: boolean;
    isMidGame: boolean;
    isLateGame: boolean;
    isLaningPhase: boolean;
};

type CachedLocationState = {
    lastUpdate: number;
    laneFronts: Record<Lane, Vector>;
    teamFountain: Vector;
    enemyFountain: Vector;
    roshanLocation: Vector;
    tormentorLocation: Vector;
    tormentorWaitingLocation: Vector;
};

type CachedUnitState = {
    lastUpdate: number;
    enemyBuildings: Unit[];
    alliedHeroes: Unit[];
    enemyHeroes: Unit[];
    alliedCreeps: Unit[];
    enemyCreeps: Unit[];
};

type CachedBotState = {
    lastUpdate: number;
    botId: number;
    attackRange: number;
    location: Vector;
    hp: number;
    mp: number;
    nearbyTowers: Unit[];
    nearbyLaneCreeps: Unit[];
    nearbyCreeps: Unit[];
    attackTarget: Unit | null;
    distanceToAncient: number;
    distanceToTargetLoc: number;
};

const PUSH_CACHE_TTL = 0.5; // 500ms cache TTL - increased for better performance
const BOT_CACHE_TTL = 0.2; // 200ms cache TTL for bot-specific data - increased for better performance
// Frame rate limiter removed — caused stale action replay and shared state bugs
let gameStateCache: CachedGameState | null = null;
let locationStateCache: CachedLocationState | null = null;
let unitStateCache: CachedUnitState | null = null;
let botStateCache: Record<string, CachedBotState> = {};

/** Per-unit cache key so Arc Warden Tempest Double and Meepo clones never collide with main hero */
function getBotUnitKey(bot: Unit): string {
    const pid = bot.GetPlayerID();
    if (bot.HasModifier("modifier_arc_warden_tempest_double")) {
        return `${pid}_td`;
    }
    if (jmz.IsMeepoClone(bot)) {
        return `${pid}_${tostring(bot)}`;
    }
    return `${pid}`;
}

/** Update game state cache if needed */
function updateGameStateCache(): CachedGameState {
    const now = DotaTime();
    if (gameStateCache && now - gameStateCache.lastUpdate < PUSH_CACHE_TTL) {
        return gameStateCache;
    }

    const team = GetTeam();
    const enemyTeam = GetOpposingTeam();
    const currentTime = DotaTime();
    const gameMode = GetGameMode();

    // Adjust time for turbo mode
    const adjustedTime = gameMode === 23 ? currentTime * 2 : currentTime;

    gameStateCache = {
        lastUpdate: now,
        currentTime: adjustedTime,
        gameMode,
        team,
        enemyTeam,
        ourAncient: GetAncient(team),
        enemyAncient: GetAncient(enemyTeam),
        aliveAllyCount: jmz.GetNumOfAliveHeroes(false),
        aliveEnemyCount: jmz.GetNumOfAliveHeroes(true),
        aliveAllyCoreCount: jmz.GetAliveCoreCount(false),
        aliveEnemyCoreCount: jmz.GetAliveCoreCount(true),
        teamNetworth: jmz.GetInventoryNetworth()[0],
        enemyNetworth: jmz.GetInventoryNetworth()[1],
        averageLevel: jmz.GetAverageLevel(false),
        hasAegis: jmz.DoesTeamHaveAegis(),
        isEarlyGame: jmz.IsEarlyGame(),
        isMidGame: jmz.IsMidGame(),
        isLateGame: jmz.IsLateGame(),
        isLaningPhase: jmz.IsInLaningPhase(),
    };

    return gameStateCache;
}

/** Update location state cache if needed */
function updateLocationStateCache(): CachedLocationState {
    const now = DotaTime();
    if (locationStateCache && now - locationStateCache.lastUpdate < PUSH_CACHE_TTL) {
        return locationStateCache;
    }

    const team = GetTeam();
    locationStateCache = {
        lastUpdate: now,
        laneFronts: {
            [Lane.Top]: GetLaneFrontLocation(team, Lane.Top, 0),
            [Lane.Mid]: GetLaneFrontLocation(team, Lane.Mid, 0),
            [Lane.Bot]: GetLaneFrontLocation(team, Lane.Bot, 0),
        },
        teamFountain: jmz.GetTeamFountain(),
        enemyFountain: jmz.GetTeamFountain(), // Note: GetEnemyFountain doesn't exist, using GetTeamFountain as fallback
        roshanLocation: jmz.GetCurrentRoshanLocation(),
        tormentorLocation: jmz.GetTormentorLocation(team),
        tormentorWaitingLocation: jmz.GetTormentorWaitingLocation(team),
    };

    return locationStateCache;
}

/** Update unit state cache if needed */
function updateUnitStateCache(): CachedUnitState {
    const now = DotaTime();
    if (unitStateCache && now - unitStateCache.lastUpdate < PUSH_CACHE_TTL) {
        return unitStateCache;
    }

    unitStateCache = {
        lastUpdate: now,
        enemyBuildings: GetUnitList(UnitType.EnemyBuildings),
        alliedHeroes: GetUnitList(UnitType.AlliedHeroes),
        enemyHeroes: GetUnitList(UnitType.Enemies).filter(u => jmz.IsValidHero(u)),
        alliedCreeps: GetUnitList(UnitType.AlliedCreeps),
        enemyCreeps: GetUnitList(UnitType.Enemies).filter(u => u.IsCreep() || u.IsAncientCreep()),
    };

    return unitStateCache;
}

/** Update bot state cache if needed */
function updateBotStateCache(bot: Unit, targetLoc?: Vector): CachedBotState {
    const now = DotaTime();
    const botId = bot.GetPlayerID();
    const unitKey = getBotUnitKey(bot);
    const cached = botStateCache[unitKey];

    if (cached && now - cached.lastUpdate < BOT_CACHE_TTL) {
        if (targetLoc) {
            cached.distanceToTargetLoc = GetUnitToLocationDistance(bot, targetLoc);
        }
        return cached;
    }

    const location = bot.GetLocation();
    const attackRange = bot.GetAttackRange();
    const gameState = updateGameStateCache();

    botStateCache[unitKey] = {
        lastUpdate: now,
        botId,
        attackRange,
        location,
        hp: jmz.GetHP(bot),
        mp: jmz.GetMP(bot),
        nearbyTowers: bot.GetNearbyTowers(1200, true),
        nearbyLaneCreeps: bot.GetNearbyLaneCreeps(1200, false),
        nearbyCreeps: bot.GetNearbyLaneCreeps(1600, true),
        attackTarget: bot.GetAttackTarget(),
        distanceToAncient: gameState.enemyAncient ? GetUnitToUnitDistance(bot, gameState.enemyAncient) : Number.POSITIVE_INFINITY,
        distanceToTargetLoc: targetLoc ? GetUnitToLocationDistance(bot, targetLoc) : 0,
    };

    return botStateCache[unitKey];
}

/**
 * === Objective selection stability (anti-thrash) ===
 * (kept from Lua; comments preserved)
 */
const OBJECTIVE_STICKY_TIME = 1.2; // seconds to keep current target before reconsidering
const SWITCH_SCORE_MARGIN = 0.25; // how much better (lower) the new score must be to switch
const OBJECTIVE_LEASH_RANGE = 2600; // max distance from bot to consider high-ground objectives

// Lower score is better. Priority: Barracks (melee>ranged) < T3 < T2 < T1 < T4
const SCORE_BARRACKS_MELEE = 0.0;
const SCORE_BARRACKS_RANGED = 0.25;
const SCORE_T3 = 0.5;
const SCORE_T2 = 0.6;
const SCORE_T1 = 0.65;
const SCORE_T4 = 1.2;

function setPushReason(bot: Unit, lane: Lane, reason: string): void {
    const b = bot as any;
    b._pushReason = reason;
    if (!b._pushReasons) b._pushReasons = {};
    b._pushReasons[lane] = reason;
}

const BASE_ANC_RADIUS = 2200;

/**
 * Add per-bot, per-lane objective memory
 * Example: ObjectiveState[playerID][lane] = { target=hUnit, lockUntil=GameTime() }
 */
type LaneState = { target?: Unit | null; lockUntil?: number };
const ObjectiveState: Record<string, Partial<Record<Lane, LaneState>>> = {};

/* -----------------------------------------------------------------------------
 * Desire front-door
 * ---------------------------------------------------------------------------*/
export function GetPushDesire(bot: Unit, lane: Lane): BotModeDesire {
    // 0) quick invalid checks
    if (bot.IsInvulnerable() || !bot.IsHero() || !bot.IsAlive() || !bot.GetUnitName().includes("hero") || bot.IsIllusion()) {
        return BotModeDesire.None;
    }

    if (bot.GetLevel() < 3) {
        return BotModeDesire.None;
    }

    // 1) very small cache by bot+lane for stability
    // const cacheKey = `PushDesire:${bot.GetPlayerID()}:${lane ?? -1}`;
    // const cachedVar = jmz.Utils.GetCachedVars(cacheKey, 0.6);
    // if (cachedVar != null) {
    //     (bot as any).pushDesire = cachedVar;
    //     return cachedVar;
    // }

    // 2) compute and publish
    const res = GetPushDesireHelper(bot, lane);
    // jmz.Utils.SetCachedVars(cacheKey, res);
    (bot as any).pushDesire = res;
    return res;
}

/* -----------------------------------------------------------------------------
 * Desire core
 * ---------------------------------------------------------------------------*/
export function GetPushDesireHelper(bot: Unit, lane: Lane): BotModeDesire {
    // Keep the intent: avoid pushing too early or when other team jobs override.
    if ((bot as any).laneToPush == null) (bot as any).laneToPush = lane;

    // Update global caches & macro strategy tracker
    autoCleanupCache();
    Strategy.UpdateTracker();
    const gameState = getGlobalGameState();
    const locationState = getGlobalLocationState();
    const timeline = Strategy.GetPushTimelineState();
    const laneTier = GetLaneBuildingTier(lane);
    const allThreeRazed = Strategy.AreAllLanesRazed();

    // Yield immediately when Tormentor or Roshan team commitment is active
    if (Strategy.GetTormentorLockLevel() !== "none" || Strategy.IsRoshanCommitted()) {
        setPushReason(bot, lane, "ret_yield_objective");
        return BotModeDesire.None;
    }

    // Disband low-HP push cleanly when enemy high-value cores are about to respawn
    if (Strategy.ShouldDisbandLowHPPush(bot)) {
        setPushReason(bot, lane, "ret_disband_enemy_respawn");
        return BotModeDesire.None;
    }

    // Strict razed-lane rule: if a lane has neither T3 nor Barracks left, its push desire is
    // strictly 0 — EXCEPT when all 3 lanes are razed, in which case ONLY Mid is pushed to end.
    if (Strategy.IsLaneRazed(lane)) {
        if (!allThreeRazed || lane !== Lane.Mid) {
            setPushReason(bot, lane, "ret_lane_razed");
            return BotModeDesire.None;
        }
    }

    const teamPower = Strategy.EvaluateTeamCombatPower();

    let nMaxDesire = 0.85;
    const nSearchRange = 2000;
    const botActiveMode = bot.GetActiveMode();
    const nModeDesire = bot.GetActiveModeDesire();
    const bMyLane = bot.GetAssignedLane() === lane;
    const isMidOrEarlyGame = gameState.isEarlyGame || gameState.isMidGame;

    hEnemyAncient = gameState.enemyAncient;

    // Current, LOCAL threat picture around the bot (not reused across Think)
    const alliesHere = getCachedAlliesNearLoc(bot.GetLocation(), 1600);
    const enemiesHere = getCachedEnemiesNearLoc(bot.GetLocation(), 1600);

    // --- Strong base-defense gate for push ---
    const team = gameState.team;
    const ourAncient = gameState.ourAncient;
    const enemiesAtAncient = jmz.Utils.CountEnemyHeroesNear(ourAncient!.GetLocation(), BASE_ANC_RADIUS);
    const enemiesOnOurHG = jmz.Utils.CountEnemyHeroesOnHighGround(team);
    // If Ancient or High Ground under direct pressure → yield to base defense
    if (enemiesAtAncient >= 1 || enemiesOnOurHG >= 1) {
        setPushReason(bot, lane, "ret_enemies_at_ancient");
        return BotModeDesire.ExtraLow;
    }

    // If this bot is specifically assigned to defend a tower, yield to defense
    if (Strategy.IsAssignedDefender(bot)) {
        setPushReason(bot, lane, "ret_assigned_defender");
        return BotModeDesire.ExtraLow;
    }

    // --- Push safety gates (anti-deadlock!) ---
    // Never push with 2+ hero count disadvantage
    if (gameState.aliveAllyCount <= gameState.aliveEnemyCount - 2) {
        setPushReason(bot, lane, "ret_down_2plus_heroes");
        return BotModeDesire.None;
    }

    const laneFront = GetLaneFrontLocation(gameState.team, lane, 0);
    const distBotToLaneFront = GetUnitToLocationDistance(bot, laneFront);
    const alliesAtLaneFront = jmz.GetAlliesNearLoc(laneFront, 2200).length;
    const laneFrontSafe = Strategy.IsLaneLocationSafeToFarm(lane, laneFront);

    // Dynamic safe-line solo overextension check (anchored to our nearest standing tower,
    // NOT static half-map!): never overextend solo past our safe lane boundary with enemies missing.
    if (!laneFrontSafe && distBotToLaneFront < 2000 && alliesHere.length <= 1 && alliesAtLaneFront <= 1 && gameState.aliveEnemyCount >= 3) {
        setPushReason(bot, lane, "ret_overextended_solo");
        return BotModeDesire.None;
    }

    // Evaluate committed team push campaign & mid-game unified Team Objective (max 1 deviator across entire team!)
    const teamObj = Strategy.GetTeamObjective();
    const preferredLane =
        teamObj.active && teamObj.type === "push" && teamObj.lane != null ? teamObj.lane : WhichLaneToPush(bot, lane);
    const campaign = Strategy.EvaluatePushCampaign(bot, preferredLane);
    const shouldJoinCamp = campaign.active && Strategy.ShouldJoinPushCampaign(bot);
    const isCampaignLane = shouldJoinCamp && campaign.lane === lane;

    // Mid-game unified Team Objective discipline: never split-push another lane unless this bot holds the single allowed deviator slot!
    if (teamObj.active && teamObj.type === "push" && teamObj.lane != null && teamObj.lane !== lane) {
        if (!Strategy.CanBotDeviateFromTeamObjective(bot)) {
            setPushReason(bot, lane, "ret_team_obj_other_lane");
            return BotModeDesire.None;
        }
    }

    // 4+1 behind-team counter-push: if campaign is active for teammates but this Pos 1 carry
    // was intentionally left to farm safely, yield push on all lanes.
    if (campaign.active && !shouldJoinCamp) {
        setPushReason(bot, lane, "ret_4p1_carry_farm");
        return BotModeDesire.None;
    }

    // High-ground economic gate (T3 / Barracks / T4 / Ancient)
    const isHighGroundPush = laneTier >= 3;
    if (isHighGroundPush) {
        if (!isCampaignLane && !campaign.hgAllowed) {
            setPushReason(bot, lane, "ret_hg_nw_gate");
            return BotModeDesire.VeryLow;
        }
        if (isCampaignLane) {
            nMaxDesire = math.max(nMaxDesire, 0.92);
        }
    } else if (!isCampaignLane && teamPower.ratio < 0.82 && 5 - gameState.aliveEnemyCount < 2) {
        // Do NOT force a vastly outgunned team to march out and feed at enemy T1/T2
        setPushReason(bot, lane, "ret_team_too_weak");
        return BotModeDesire.VeryLow;
    } else if (isCampaignLane) {
        nMaxDesire = math.max(nMaxDesire, 0.88);
    }

    // Reduce desire when low HP
    const botHpNow = jmz.GetHP(bot);
    if (botHpNow < 0.35 || (botHpNow < 0.45 && !Strategy.IsSiegeTankOrHeartHolder(bot, bot.GetLocation())[0])) {
        nMaxDesire = math.min(nMaxDesire, 0.25);
    }

    // When all 5 enemies are alive: keep committed campaign push viable above FARM
    const timelineUrgent =
        (laneTier === 1 && timeline.pushT1Now) ||
        (laneTier === 2 && timeline.pushT2Now);
    if (gameState.aliveEnemyCount >= 5 && gameState.aliveAllyCount <= gameState.aliveEnemyCount) {
        if (isHighGroundPush && isCampaignLane) {
            nMaxDesire = math.min(nMaxDesire, 0.88);
        } else if (isCampaignLane || (timelineUrgent && teamPower.ratio >= 0.88)) {
            nMaxDesire = math.min(nMaxDesire, 0.74);
        } else {
            nMaxDesire = math.min(nMaxDesire, 0.56);
        }
    }

    // Tightened 600u threat handoff: ignore enemies hovering 650-1600u away so advantaged teams keep hitting towers;
    // once an enemy enters 600u (spell/initiation range), Focus-Fire / ATTACK engages immediately!
    const closeEnemies600 = getCachedEnemiesNearLoc(bot.GetLocation(), 600);
    if (closeEnemies600.length > 0 && alliesHere.length >= closeEnemies600.length) {
        nMaxDesire = math.min(nMaxDesire, 0.62);
    }

    // Sync lane selection with hard bot modes
    if (botActiveMode === BotMode.PushTowerTop) {
        (bot as any).laneToPush = Lane.Top;
    } else if (botActiveMode === BotMode.PushTowerMid) {
        (bot as any).laneToPush = Lane.Mid;
    } else if (botActiveMode === BotMode.PushTowerBot) {
        (bot as any).laneToPush = Lane.Bot;
    }

    // Do not push too early (Turbo is faster-time environment)
    // Use raw DotaTime() (NOT gameState.currentTime which is 2x in Turbo!) so Turbo thresholds are never double-halved
    const currentTime = DotaTime();

    // Ignore push if someone just pinged "defend" recently
    (jmz.Utils as any)["GameStates"] = (jmz.Utils as any)["GameStates"] || {};
    (jmz.Utils as any)["GameStates"]["defendPings"] = (jmz.Utils as any)["GameStates"]["defendPings"] || { pingedTime: GameTime() };
    if (GameTime() - (jmz.Utils as any)["GameStates"]["defendPings"].pingedTime <= 5.0) {
        return BotModeDesire.None;
    }

    // Early laning rules & neutral objectives that override pushing
    // Guard Tormentor proximity with IsDoingTormentor(bot) — in 7.42 the Tormentor waiting spot
    // is within 1650-2060u of Dire Top T1 (night) / Radiant Bot T1 (day), so an unguarded 2500u
    // radius creates an invisible anti-push forcefield whenever >=3 allies push those outer T1s!
    if (
        (!bMyLane && jmz.IsCore(bot) && gameState.isLaningPhase) ||
        (jmz.IsDoingRoshan(bot) && jmz.GetAlliesNearLoc(locationState.roshanLocation, 2800).length >= 3) ||
        (isMidOrEarlyGame &&
            jmz.IsDoingTormentor(bot) &&
            (jmz.GetAlliesNearLoc(locationState.tormentorLocation, 1600).length >= 3 || jmz.GetAlliesNearLoc(locationState.tormentorWaitingLocation, 2500).length >= 3))
    ) {
        return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
    }

    // If a team member is still very low level, hold early pushes (do not block past T1 deadline)
    if (!timelineUrgent && currentTime < timeline.t1Deadline) {
        for (let i = 1; i <= GetTeamPlayers(team).length; i++) {
            const member = GetTeamMember(i);
            if (member !== null && member.GetLevel() < 6) {
                return BotModeDesire.None;
            }
        }
    }

    // Human opponents → delay high-commit pushes before early laning wraps up (faster in Turbo)
    const [nH] = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam());
    const effectiveStartPushTime = timeline.isTurbo ? 5 * 60 : StartToPushTime;
    if (nH > 0 && currentTime <= effectiveStartPushTime) {
        return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
    }

    // If we are actively defending, cap the max desire slightly lower
    if (jmz.IsDefending(bot) && nModeDesire >= 0.8) {
        nMaxDesire = 0.75;
    }

    // Respect allied "attack here" human ping on a tower if it matches lane
    const [human, humanPing] = jmz.GetHumanPing();
    if (human !== null && humanPing !== null && !humanPing.normal_ping && DotaTime() > 0) {
        const [isPinged, pingedLane] = jmz.IsPingCloseToValidTower(GetOpposingTeam(), humanPing, 700, 5.0);
        if (isPinged && lane === pingedLane && GameTime() < humanPing.time + pingTimeDelta) {
            return 0.9 as BotModeDesire;
        }
    }

    // If we're off doing Tormentor far from enemy ancient, lower desire
    if (hEnemyAncient && hEnemyAncient !== null) {
        if (jmz.IsDoingTormentor(bot) && GetUnitToUnitDistance(bot, hEnemyAncient) > 4000) {
            return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
        }
    }

    // Team state snapshot (used for several gates below) - using cached values
    const aAliveCount = gameState.aliveAllyCount;
    const eAliveCount = gameState.aliveEnemyCount;
    const aAliveCoreCount = gameState.aliveAllyCoreCount;
    const eAliveCoreCount = gameState.aliveEnemyCoreCount;

    const hAncient = gameState.ourAncient;
    // Base push desire calculation - missing function implementation
    let nPushDesire = 0.5; // Default base desire
    //   const allyKills = jmz.GetNumOfTeamTotalKills(false) + 1;
    //   const enemyKills = jmz.GetNumOfTeamTotalKills(true) + 1;
    //   const teamKillsRatio = allyKills / enemyKills; // (not used later but retained)

    // If enemies are at our ancient and we have few allies nearby → cap desire
    const teamAncientLoc = hAncient!.GetLocation();
    const nEffAlliesNearAncient = jmz.GetAlliesNearLoc(teamAncientLoc, 4500).length + jmz.Utils.GetAllyIdsInTpToLocation(teamAncientLoc, 4500).length;
    const nEnemiesAroundAncient = jmz.GetEnemiesAroundLoc(teamAncientLoc, 4500);
    if (nEnemiesAroundAncient > 0 && nEffAlliesNearAncient < 1) {
        nMaxDesire = 0.65;
    }

    // Enhanced local threat assessment - consider team advantages
    const networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth;
    const enemyAverageLevel = jmz.GetAverageLevel(true);
    const levelAdvantage = gameState.averageLevel - enemyAverageLevel;
    const hasSignificantAdvantage = networthAdvantage > 15000 || levelAdvantage > 2;

    // Powerplay boost: immediately convert 1-2+ enemy kills into coordinated tower push AFTER laning phase
    const enemyDeadCount = 5 - gameState.aliveEnemyCount;
    const pickoffMinTime = timeline.isTurbo ? 6 * 60 : 12 * 60;
    const hasPickoffAdvantage = enemyDeadCount >= 1 && aAliveCount > eAliveCount && currentTime >= pickoffMinTime;
    let powerplayBonus = 0;
    if (enemyDeadCount >= 2 && currentTime >= (timeline.isTurbo ? 5.5 * 60 : 11 * 60)) {
        powerplayBonus = RemapValClamped(enemyDeadCount, 2, 4, 0.4, 1.0);
        nMaxDesire = 0.95;
    } else if (hasPickoffAdvantage) {
        powerplayBonus = 0.28;
        nMaxDesire = math.max(nMaxDesire, 0.85);
    }

    // If outnumbered in *local* area, desire is very low (avoid feed)
    // But be more lenient when team has significant advantages
    if (alliesHere.length < enemiesHere.length && alliesHere.length <= eAliveCount - 1 && aAliveCount < eAliveCount) {
        if (hasSignificantAdvantage && alliesHere.length >= enemiesHere.length - 1) {
            // Allow pushing when team has big advantage even if slightly outnumbered locally
            nMaxDesire = Math.min(nMaxDesire, 0.6); // Reduce but don't eliminate
        } else {
            return BotModeDesire.VeryLow;
        }
    }

    // If critical items/spells are cooling down near the push location → be cautious
    const vEnemyLaneFrontLocation = GetLaneFrontLocation(gameState.enemyTeam, lane, 0);
    const waitForSpells = ShouldWaitForImportantItemsSpells(vEnemyLaneFrontLocation);
    if (waitForSpells && eAliveCount >= aAliveCount && eAliveCoreCount >= aAliveCoreCount) {
        nMaxDesire = Math.min(nMaxDesire, 0.5);
    }

    // If already targeting a building that is backdoored, kill desire immediately
    const botTarget = bot.GetAttackTarget();
    if (jmz.IsValidBuilding(botTarget) && !botTarget!.GetUnitName().includes("tower1") && !botTarget!.GetUnitName().includes("tower2")) {
        if (HasBackdoorProtect(botTarget!)) {
            return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
        }
    }

    // If close to enemy Ancient and it is ACTUALLY exposed (both T4s dead) during end-push/wipe, focus it!
    const t4Alive =
        GetTower(gameState.enemyTeam, Tower.Base1) !== null || GetTower(gameState.enemyTeam, Tower.Base2) !== null;
    if (
        hEnemyAncient &&
        !t4Alive &&
        (allThreeRazed || eAliveCount <= 1) &&
        GetUnitToUnitDistance(bot, hEnemyAncient) < nSearchRange * 0.5 &&
        jmz.CanBeAttacked(hEnemyAncient) &&
        !bot.WasRecentlyDamagedByAnyHero(1) &&
        jmz.GetHP(bot) > 0.5 &&
        !HasBackdoorProtect(hEnemyAncient)
    ) {
        bot.SetTarget(hEnemyAncient);
        bot.Action_AttackUnit(hEnemyAncient, true);
        return RemapValClamped(jmz.GetHP(bot), 0, 0.5, BotModeDesire.None, 0.98) as BotModeDesire;
    }

    // Decide which lane to push: active committed campaign locks everyone onto the announced lane
    const pushLane = campaign.active && campaign.lane !== null ? campaign.lane : preferredLane;
    const isCurrentLanePushLane = pushLane === lane;
    const outerCombatViable = teamPower.ratio >= 0.85 || enemyDeadCount >= 2 || hasPickoffAdvantage;

    // Group push logic: unite on pushLane when a campaign is active, or when combat-viable outer push applies
    const shouldConsiderPush =
        isCurrentLanePushLane &&
        (isCampaignLane ||
            (outerCombatViable &&
                (timelineUrgent ||
                    enemyDeadCount >= 2 ||
                    hasPickoffAdvantage ||
                    !jmz.IsCore(bot) ||
                    jmz.IsLateGame() ||
                    isMidOrEarlyGame)));

    if (shouldConsiderPush) {
        const allowNumbers =
            isCampaignLane ||
            (outerCombatViable &&
                (timelineUrgent ||
                    eAliveCount === 0 ||
                    enemyDeadCount >= 2 ||
                    hasPickoffAdvantage ||
                    aAliveCoreCount >= eAliveCoreCount ||
                    (aAliveCoreCount >= 1 && aAliveCount >= eAliveCount + 2) ||
                    (networthAdvantage > 5000 && aAliveCount >= eAliveCount - 1) ||
                    (levelAdvantage > 2 && aAliveCount >= eAliveCount - 1)));

        if (allowNumbers) {
            if (isCampaignLane) {
                nPushDesire = nPushDesire + (isHighGroundPush ? 0.5 : 0.4);
            } else if (timelineUrgent) {
                nPushDesire = nPushDesire + 0.35;
            }
            if (gameState.hasAegis) {
                nPushDesire = nPushDesire + 0.3;
            }
            if (aAliveCount >= eAliveCount - 1) {
                const networthBonus = RemapValClamped(networthAdvantage, 3000, 20000, 0.0, 1.2);
                nPushDesire = nPushDesire + networthBonus;
            }
            if (levelAdvantage > 0) {
                const levelBonus = RemapValClamped(levelAdvantage, 0, 8, 0.0, 0.6);
                nPushDesire = nPushDesire + levelBonus;
            }
            if (aAliveCount > eAliveCount) {
                const groupBonus = RemapValClamped(aAliveCount - eAliveCount, 1, 3, 0.15, 0.45);
                nPushDesire = nPushDesire + groupBonus;
            }

            const maxPushScale = powerplayBonus > 0 ? 1.5 : 1.1;
            const resDesire = RemapValClamped((nPushDesire + powerplayBonus) * jmz.GetHP(bot), 0, maxPushScale, 0, nMaxDesire) as BotModeDesire;
            setPushReason(
                bot,
                lane,
                isCampaignLane
                    ? campaign.reason
                    : timelineUrgent
                      ? `ok_timeline_t${laneTier}`
                      : enemyDeadCount >= 2
                        ? "ok_powerplay"
                        : "ok_group_push"
            );
            return resDesire;
        }
    }

    setPushReason(bot, lane, isCurrentLanePushLane ? "ret_allowNumbers_false" : "ret_other_push_lane");
    return BotModeDesire.ExtraLow;
}

/* -----------------------------------------------------------------------------
 * Lane selection helpers
 * ---------------------------------------------------------------------------*/

/** Ally presence should make a lane cheaper (more attractive) */
function presence_adjust(score: number, loc: Vector): number {
    const allies = jmz.GetAlliesNearLoc(loc, 1600).length;
    // pull toward lanes with allies; 0.25 is mild and safe
    return score / (1 + 0.25 * allies);
}

function UnitIsValidObjective(u: Unit | null): u is Unit {
    return !!u && jmz.IsValidBuilding(u) && jmz.CanBeAttacked(u);
}

function UnitIsBarracks(u: Unit): boolean {
    const n = u != null ? u.GetUnitName() : "";
    return n.includes("rax");
}
function UnitIsMeleeBarracks(u: Unit): boolean {
    return UnitIsBarracks(u) && !!u && u.GetUnitName().includes("melee");
}
function UnitIsRangedBarracks(u: Unit): boolean {
    return UnitIsBarracks(u) && !!u && u.GetUnitName().includes("ranged");
}
function UnitIsT1(u: Unit): boolean {
    return u === GetTower(GetOpposingTeam(), Tower.Top1) || u === GetTower(GetOpposingTeam(), Tower.Mid1) || u === GetTower(GetOpposingTeam(), Tower.Bot1);
}
function UnitIsT2(u: Unit): boolean {
    return u === GetTower(GetOpposingTeam(), Tower.Top2) || u === GetTower(GetOpposingTeam(), Tower.Mid2) || u === GetTower(GetOpposingTeam(), Tower.Bot2);
}
function UnitIsT3(u: Unit): boolean {
    return u === GetTower(GetOpposingTeam(), Tower.Top3) || u === GetTower(GetOpposingTeam(), Tower.Mid3) || u === GetTower(GetOpposingTeam(), Tower.Bot3);
}
function UnitIsT4(u: Unit): boolean {
    return (
        u === GetTower(GetOpposingTeam(), Tower.Base1) || u === GetTower(GetOpposingTeam(), Tower.Base2) || GetUnitToUnitDistance(u, GetAncient(GetOpposingTeam())) < 500
    );
}

/** Return the primary standing objective building for the given `lane` & `laneTier`. */
function GetCurrentLaneObjectiveBuilding(lane: Lane, laneTier: number): Unit | null {
    const enemyTeam = GetOpposingTeam();
    if (lane === Lane.Top) {
        if (laneTier === 1) return GetTower(enemyTeam, Tower.Top1);
        if (laneTier === 2) return GetTower(enemyTeam, Tower.Top2);
        if (laneTier === 3) {
            return (
                GetTower(enemyTeam, Tower.Top3) ||
                GetBarracks(enemyTeam, Barracks.TopMelee) ||
                GetBarracks(enemyTeam, Barracks.TopRanged)
            );
        }
    } else if (lane === Lane.Mid) {
        if (laneTier === 1) return GetTower(enemyTeam, Tower.Mid1);
        if (laneTier === 2) return GetTower(enemyTeam, Tower.Mid2);
        if (laneTier === 3) {
            return (
                GetTower(enemyTeam, Tower.Mid3) ||
                GetBarracks(enemyTeam, Barracks.MidMelee) ||
                GetBarracks(enemyTeam, Barracks.MidRanged)
            );
        }
    } else if (lane === Lane.Bot) {
        if (laneTier === 1) return GetTower(enemyTeam, Tower.Bot1);
        if (laneTier === 2) return GetTower(enemyTeam, Tower.Bot2);
        if (laneTier === 3) {
            return (
                GetTower(enemyTeam, Tower.Bot3) ||
                GetBarracks(enemyTeam, Barracks.BotMelee) ||
                GetBarracks(enemyTeam, Barracks.BotRanged)
            );
        }
    }
    return GetTower(enemyTeam, Tower.Base1) || GetTower(enemyTeam, Tower.Base2) || GetAncient(enemyTeam);
}

/**
 * Strictly verify that building `u` belongs to the active `lane` & `laneTier`!
 * Prevents bots standing near Mid Rax from locking onto enemy T4s when switching to Bot T2
 * (fixes the Match 3 30m Warlock/Lion/Storm base-lingering bug!).
 */
function BuildingBelongsToLaneObjective(u: Unit | null, lane: Lane, laneTier: number, allowBaseCore: boolean): boolean {
    if (!UnitIsValidObjective(u)) return false;
    const enemyTeam = GetOpposingTeam();

    if (laneTier === 1) {
        const t1 =
            lane === Lane.Top
                ? GetTower(enemyTeam, Tower.Top1)
                : lane === Lane.Mid
                  ? GetTower(enemyTeam, Tower.Mid1)
                  : GetTower(enemyTeam, Tower.Bot1);
        return u === t1;
    }
    if (laneTier === 2) {
        const t2 =
            lane === Lane.Top
                ? GetTower(enemyTeam, Tower.Top2)
                : lane === Lane.Mid
                  ? GetTower(enemyTeam, Tower.Mid2)
                  : GetTower(enemyTeam, Tower.Bot2);
        return u === t2;
    }
    if (laneTier === 3) {
        const t3 =
            lane === Lane.Top
                ? GetTower(enemyTeam, Tower.Top3)
                : lane === Lane.Mid
                  ? GetTower(enemyTeam, Tower.Mid3)
                  : GetTower(enemyTeam, Tower.Bot3);
        const rm =
            lane === Lane.Top
                ? GetBarracks(enemyTeam, Barracks.TopMelee)
                : lane === Lane.Mid
                  ? GetBarracks(enemyTeam, Barracks.MidMelee)
                  : GetBarracks(enemyTeam, Barracks.BotMelee);
        const rr =
            lane === Lane.Top
                ? GetBarracks(enemyTeam, Barracks.TopRanged)
                : lane === Lane.Mid
                  ? GetBarracks(enemyTeam, Barracks.MidRanged)
                  : GetBarracks(enemyTeam, Barracks.BotRanged);
        if (u === t3 || u === rm || u === rr) return true;
        if (!allowBaseCore) return false;
    }

    // Tier 4 (all 3 lanes razed) or full enemy wipe with T4 exposed: allow T4s & Ancient
    if (allowBaseCore) {
        return (
            u === GetTower(enemyTeam, Tower.Base1) ||
            u === GetTower(enemyTeam, Tower.Base2) ||
            u === GetAncient(enemyTeam)
        );
    }
    return false;
}

/**
 * Compute a score for an objective; lower is better.
 * Base priority + mild distance terms; prefer closer to the bot and to approach targetLoc.
 */
function ObjectiveScore(bot: Unit, u: Unit | null, targetLoc?: Vector | null): number {
    if (!UnitIsValidObjective(u)) return Number.POSITIVE_INFINITY;
    if (HasBackdoorProtect(u)) return Number.POSITIVE_INFINITY;

    let base = 2.0;
    if (UnitIsMeleeBarracks(u)) base = SCORE_BARRACKS_MELEE;
    else if (UnitIsRangedBarracks(u)) base = SCORE_BARRACKS_RANGED;
    else if (UnitIsT3(u)) base = SCORE_T3;
    else if (UnitIsT2(u)) base = SCORE_T2;
    else if (UnitIsT1(u)) base = SCORE_T1;
    else if (UnitIsT4(u)) base = SCORE_T4;

    const dBot = GetUnitToUnitDistance(bot, u);
    if (dBot > OBJECTIVE_LEASH_RANGE) return Number.POSITIVE_INFINITY;

    // Distance nudges (kept light so priority dominates)
    const d1 = dBot / 2000.0; // 0 .. ~1.3
    const d2 = targetLoc ? GetUnitToLocationDistance(u, targetLoc) / 2500.0 : 0;

    return base + 0.35 * d1 + 0.2 * d2;
}

/** Decide whether to keep current target or switch to a better one (strictly scoped to `lane` & `laneTier`!) */
function SelectOrStickHGTarget(bot: Unit, lane: Lane, targetLoc?: Vector | null): Unit | null {
    const unitKey = getBotUnitKey(bot);
    ObjectiveState[unitKey] = ObjectiveState[unitKey] || {};
    ObjectiveState[unitKey][lane] = ObjectiveState[unitKey][lane] || {};

    const state = ObjectiveState[unitKey][lane] as LaneState;
    const now = GameTime();
    const laneTier = GetLaneBuildingTier(lane);
    const gameState = getGlobalGameState();
    const allRazed = Strategy.AreAllLanesRazed();
    const allowBaseCore =
        allRazed ||
        (gameState.aliveEnemyCount === 0 &&
            (Strategy.IsLaneRazed(Lane.Top) || Strategy.IsLaneRazed(Lane.Mid) || Strategy.IsLaneRazed(Lane.Bot)));

    let current = state.target || null;
    if (current && !BuildingBelongsToLaneObjective(current, lane, laneTier, allowBaseCore)) {
        current = null;
        state.target = null;
        state.lockUntil = undefined;
    }

    // Respect stickiness ONLY if current is STILL alive, attackable, belongs to this lane/tier, and not backdoored
    if (current && UnitIsValidObjective(current) && !HasBackdoorProtect(current) && now < (state.lockUntil ?? 0)) {
        return current;
    }

    const currentScore = current ? ObjectiveScore(bot, current, targetLoc) : Number.POSITIVE_INFINITY;

    // Scan candidates strictly filtered to the active lane & tier
    const unitState = updateUnitStateCache();
    let best: Unit | null = null;
    let bestScore = Number.POSITIVE_INFINITY;
    for (const b of unitState.enemyBuildings) {
        if (!BuildingBelongsToLaneObjective(b, lane, laneTier, allowBaseCore)) continue;
        const sc = ObjectiveScore(bot, b, targetLoc);
        if (sc < bestScore) {
            best = b;
            bestScore = sc;
        }
    }

    // Only switch if clearly better
    if (current && UnitIsValidObjective(current)) {
        if (best && bestScore + SWITCH_SCORE_MARGIN < currentScore) {
            state.target = best;
            state.lockUntil = now + OBJECTIVE_STICKY_TIME;
            return best;
        } else {
            state.lockUntil = now + 0.6;
            return current;
        }
    }

    // Adopt best if nothing valid
    if (best) {
        state.target = best;
        state.lockUntil = now + OBJECTIVE_STICKY_TIME;
        return best;
    }

    state.target = null;
    state.lockUntil = undefined;
    return null;
}

export function WhichLaneToPush(_bot: Unit, _lane: Lane): Lane {
    // If all 3 lanes are razed (mega creeps), always unite down Mid to end the game!
    if (Strategy.AreAllLanesRazed()) {
        return Lane.Mid;
    }
    // If a committed push campaign is already active on a non-razed lane, keep the whole team unified on it
    const activeCamp = Strategy.GetActivePushCampaign();
    if (activeCamp && activeCamp.active && activeCamp.lane !== null && !Strategy.IsLaneRazed(activeCamp.lane)) {
        return activeCamp.lane;
    }

    // Update location cache
    const locationState = updateLocationStateCache();
    const gameState = updateGameStateCache();

    // Score smaller = better
    let topLaneScore = 0;
    let midLaneScore = 0;
    let botLaneScore = 0;

    const vTop = locationState.laneFronts[Lane.Top];
    const vMid = locationState.laneFronts[Lane.Mid];
    const vBot = locationState.laneFronts[Lane.Bot];

    // Prefer lanes closer to humans/cores; de-prioritize supports' solo pushes
    const teamMembers = GetUnitList(UnitType.AlliedHeroes);
    for (const member of teamMembers) {
        if (jmz.IsValidHero(member)) {
            let topDist = GetUnitToLocationDistance(member, vTop);
            let midDist = GetUnitToLocationDistance(member, vMid);
            let botDist = GetUnitToLocationDistance(member, vBot);

            if (jmz.IsCore(member) && member && !member.IsBot()) {
                topDist *= 0.2;
                midDist *= 0.2;
                botDist *= 0.2;
            } else if (!jmz.IsCore(member)) {
                topDist *= 1.5;
                midDist *= 1.5;
                botDist *= 1.5;
            }

            topLaneScore += topDist;
            midLaneScore += midDist;
            botLaneScore += botDist;
        }
    }

    // Enemy last seen / incoming TPs near their lane fronts → inflate that lane score
    let countTop = 0,
        countMid = 0,
        countBot = 0;

    for (const id of GetTeamPlayers(gameState.enemyTeam)) {
        if (IsHeroAlive(id)) {
            const info = GetHeroLastSeenInfo(id);
            if (info && info !== null) {
                const dInfo = info[0];
                if (dInfo && dInfo !== null) {
                    if (jmz.GetDistance(vTop, dInfo.location) <= 1600) countTop++;
                    else if (jmz.GetDistance(vMid, dInfo.location) <= 1600) countMid++;
                    else if (jmz.GetDistance(vBot, dInfo.location) <= 1600) countBot++;
                }
            }
        }
    }

    const hTeleports = GetIncomingTeleports();
    for (const tp of hTeleports) {
        if (tp && IsEnemyTP(tp.playerid)) {
            if (jmz.GetDistance(vTop, tp.location) <= 1600) countTop++;
            else if (jmz.GetDistance(vMid, tp.location) <= 1600) countMid++;
            else if (jmz.GetDistance(vBot, tp.location) <= 1600) countBot++;
        }
    }

    topLaneScore *= 0.05 * countTop + 1;
    midLaneScore *= 0.05 * countMid + 1;
    botLaneScore *= 0.05 * countBot + 1;

    // Prefer lanes with lower-tier outer buildings first, strongly enforcing
    // the 14m T1 and 20m T2 (Turbo 10m / 14m) elimination timeline.
    const topTier = GetLaneBuildingTier(Lane.Top);
    const midTier = GetLaneBuildingTier(Lane.Mid);
    const botTier = GetLaneBuildingTier(Lane.Bot);
    const timeline = Strategy.GetPushTimelineState();
    const hgEval = Strategy.EvaluateHighGroundPush();

    if (timeline.pushT1Now) {
        if (topTier === 1) topLaneScore *= 0.25;
        if (midTier === 1) midLaneScore *= 0.25;
        if (botTier === 1) botLaneScore *= 0.25;
    } else if (timeline.pushT2Now) {
        if (topTier === 2) topLaneScore *= 0.3;
        if (midTier === 2) midLaneScore *= 0.3;
        if (botTier === 2) botLaneScore *= 0.3;
    }

    // If high-ground NW gate is not yet met, heavily penalize T3+ lanes so team clears outer T1/T2 first
    if (!hgEval.allowed) {
        if (topTier >= 3) topLaneScore *= 4.0;
        if (midTier >= 3) midLaneScore *= 4.0;
        if (botTier >= 3) botLaneScore *= 4.0;
    }

    if (midTier < topTier && midTier < botTier) {
        midLaneScore *= 0.5;
        if (!jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Mid)) midLaneScore *= 0.5;
    } else if (topTier < midTier && topTier < botTier) {
        topLaneScore *= 0.5;
        if (!jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Top)) topLaneScore *= 0.5;
    } else if (botTier < topTier && botTier < midTier) {
        botLaneScore *= 0.5;
        if (!jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Bot)) botLaneScore *= 0.5;
    }

    // Pull toward lanes where allies already are
    topLaneScore = presence_adjust(topLaneScore, vTop);
    midLaneScore = presence_adjust(midLaneScore, vMid);
    botLaneScore = presence_adjust(botLaneScore, vBot);

    // Prefer mid while mid structures stand; strictly EXCLUDE any razed lane (tier >= 4)
    if (midTier < 4) {
        midLaneScore /= 1.2;
    }
    if (topTier >= 4) topLaneScore = Number.POSITIVE_INFINITY;
    if (midTier >= 4) midLaneScore = Number.POSITIVE_INFINITY;
    if (botTier >= 4) botLaneScore = Number.POSITIVE_INFINITY;

    if (topLaneScore < midLaneScore && topLaneScore < botLaneScore) return Lane.Top;
    if (midLaneScore < topLaneScore && midLaneScore < botLaneScore) return Lane.Mid;
    if (botLaneScore < topLaneScore && botLaneScore < midLaneScore) return Lane.Bot;

    // Tie-break on lowest non-razed tier (intact objectives first)
    if (topTier < 4 && topTier <= midTier && topTier <= botTier) return Lane.Top;
    if (midTier < 4 && midTier <= topTier && midTier <= botTier) return Lane.Mid;
    if (botTier < 4) return Lane.Bot;
    return Lane.Mid;
}

/* -----------------------------------------------------------------------------
 * Think loop
 * ---------------------------------------------------------------------------*/
const nextMovementTimeByBot: Record<string, number> = {};

function getSafeHeightLevel(loc: Vector): number | null {
    if (typeof GetHeightLevel === "function") {
        const h = GetHeightLevel(loc);
        if (typeof h === "number") return h;
    }
    return null;
}

/**
 * Step `dist` units back toward our Ancient STRICTLY along the lane road spline
 * (`GetAmountAlongLane` + `GetLocationAlongLane`), climbing out of low-ground river/stream
 * dips (e.g. Dire Top T2 river hollow around (-1750, 5600)) onto adjacent level/high road!
 */
function stepBackAlongLane(
    lane: Lane,
    anchorLoc: Vector,
    dist: number,
    ourAncLoc: Vector,
    minDistFromUnit?: Unit | null,
    allowForwardClimb?: boolean,
    avoidLowGround?: boolean
): Vector {
    const info = GetAmountAlongLane(lane, anchorLoc);
    if (info && info.amount != null) {
        const laneTotalLen = lane === Lane.Mid ? 14000 : 18500;
        let amt = Math.max(0.08, info.amount - dist / laneTotalLen);
        const stepAmt = dist <= 450 ? 0.008 : 0.018;
        let baseCand: Vector | null = null;
        let baseAmt = amt;
        let bestPassable: Vector | null = null;
        for (let i = 0; i < 8; i++) {
            const cand = GetLocationAlongLane(lane, amt);
            if (IsLocationPassable(cand)) {
                bestPassable = cand;
                const dAnchor = jmz.GetDistance(cand, anchorLoc);
                const dUnitOk =
                    !minDistFromUnit ||
                    GetUnitToLocationDistance(minDistFromUnit, cand) >= dist - 80;
                if (dAnchor >= dist - 80 && dUnitOk) {
                    baseCand = cand;
                    baseAmt = amt;
                    break;
                }
            }
            amt = Math.max(0.08, amt - stepAmt);
            if (amt <= 0.08) break;
        }
        const chosen = baseCand !== null ? baseCand : bestPassable;
        if (chosen !== null) {
            if (avoidLowGround) {
                const baseH = getSafeHeightLevel(chosen);
                if (baseH !== null) {
                    const safeUnitDist = minDistFromUnit ? Math.max(920, dist - 140) : 0;
                    const isSafeHigher = (alt: Vector): boolean => {
                        if (!IsLocationPassable(alt)) return false;
                        const altH = getSafeHeightLevel(alt);
                        if (altH === null || altH <= baseH) return false;
                        if (minDistFromUnit && GetUnitToLocationDistance(minDistFromUnit, alt) < safeUnitDist) {
                            return false;
                        }
                        return true;
                    };

                    const orderedOffsets: number[] = [];
                    if (allowForwardClimb) {
                        orderedOffsets.push(0.018, 0.032, 0.046);
                    }
                    orderedOffsets.push(-0.02, -0.035, -0.052, -0.07);

                    for (const delta of orderedOffsets) {
                        const probeAmt = Clamp(baseAmt + delta, 0.08, 0.94);
                        const alt = GetLocationAlongLane(lane, probeAmt);
                        if (isSafeHigher(alt)) {
                            return alt;
                        }
                    }

                    // If still in a low-ground river/stream hollow (height <= 2, e.g. Dire Top T2 dip (-1750, 5600)),
                    // probe nearby upper-road shoulders while staying strictly within 320u of the lane centerline!
                    if (baseH <= 2) {
                        const lateralProbes: Vector[] = [];
                        if (lane === Lane.Top) {
                            if (allowForwardClimb) {
                                lateralProbes.push(Vector(chosen.x + 560, chosen.y + 320, chosen.z));
                            }
                            lateralProbes.push(
                                Vector(chosen.x - 540, chosen.y + 280, chosen.z),
                                Vector(chosen.x, chosen.y + 320, chosen.z)
                            );
                        } else if (lane === Lane.Bot) {
                            if (allowForwardClimb) {
                                lateralProbes.push(Vector(chosen.x + 320, chosen.y + 540, chosen.z));
                            }
                            lateralProbes.push(Vector(chosen.x - 300, chosen.y - 520, chosen.z));
                        }
                        for (const alt of lateralProbes) {
                            const altLane = GetAmountAlongLane(lane, alt);
                            if (altLane && altLane.distance <= 320 && isSafeHigher(alt)) {
                                return alt;
                            }
                        }
                    }
                }
            }
            return chosen;
        }
    }
    const fallback = jmz.VectorTowards(anchorLoc, ourAncLoc, dist);
    return IsLocationPassable(fallback) ? fallback : anchorLoc;
}

export function PushThink(bot: Unit, lane: Lane): void {
    const now = DotaTime();
    const unitKey = getBotUnitKey(bot);

    // 1) baseline action gates
    if (jmz.CanNotUseAction(bot)) return;
    if (jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "push")) return;

    // Update global caches
    autoCleanupCache();
    const gameState = getGlobalGameState();
    const locationState = getGlobalLocationState();

    // 2) Use cached bot state instead of fresh calculations
    const botState = updateBotStateCache(bot);
    const botLocation = botState.location;

    // Use global cached threat picture + tightened 600u close-engagement scan
    const PUSH_FOCUS_RANGE = 600;
    const MIN_VALID_WAVE_CREEPS = 3;
    const alliesHere = getCachedAlliesNearLoc(botLocation, 1600);
    const enemiesHere = getCachedEnemiesNearLoc(botLocation, 1600);
    const enemiesWithin600 = getCachedEnemiesNearLoc(botLocation, PUSH_FOCUS_RANGE);
    const networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth;
    const enemyAverageLevel = jmz.GetAverageLevel(true);
    const levelAdvantage = gameState.averageLevel - enemyAverageLevel;
    const hasTeamAdvantage = networthAdvantage > 4000 || levelAdvantage > 1;
    const localFight = Strategy.EvaluateAreaFight(botLocation, 1400);

    // 3) Dynamic standing offset behind the frontmost ranged creep (melee beside ranged creep; ranged slightly behind!)
    const botAttackRange = botState.attackRange;
    const offsetBehindRanged =
        botAttackRange <= 300 ? 30 : Math.min(380, Math.max(80, botAttackRange - 260));
    let fDeltaFromFront = -(offsetBehindRanged + 240);

    // 4) Use cached tower & creep context
    const nEnemyTowers = botState.nearbyTowers;
    const nAllyCreeps = botState.nearbyLaneCreeps;

    // 5) Compute our active push frontier & safe holding point along the lane
    //    CRITICAL: When the front allied wave at enemy T2/T3 dies, GetLaneFrontLocation(ourTeam, lane, 0)
    //    instantly snaps 5,000-8,000u backwards to the newly spawned wave in our own base!
    //    Anchor the push frontier to `closerToOurBase(currentObj, enemyLaneFront)` so bots step cleanly
    //    just outside tower attack range (~950-1100u) instead of walking thousands of units back to base!
    const ourLaneFront = GetLaneFrontLocation(gameState.team, lane, 0);
    const enemyLaneFront = GetLaneFrontLocation(gameState.enemyTeam, lane, 0);
    let targetLoc = GetLaneFrontLocation(gameState.team, lane, fDeltaFromFront);
    let laneFrontPos = ourLaneFront;
    const laneTier = GetLaneBuildingTier(lane);
    const allRazed = Strategy.AreAllLanesRazed();
    hEnemyAncient = gameState.enemyAncient;
    const ourAncient = gameState.ourAncient;
    const ourAncLoc = ourAncient ? ourAncient.GetLocation() : locationState.teamFountain;
    const currentObj = GetCurrentLaneObjectiveBuilding(lane, laneTier);

    const objLoc = currentObj
        ? currentObj.GetLocation()
        : hEnemyAncient
          ? hEnemyAncient.GetLocation()
          : enemyLaneFront;
    const enemyFrontDistToOurAnc = jmz.GetDistance(enemyLaneFront, ourAncLoc);
    const objDistToOurAnc = jmz.GetDistance(objLoc, ourAncLoc);
    const activeFrontier = enemyFrontDistToOurAnc < objDistToOurAnc - 150 ? enemyLaneFront : objLoc;

    // Safe hold point cleanly outside tower range STRICTLY along the lane spline,
    // anchored directly to the tower itself when pushing a live tower (never 1750u back behind a stray enemy wave!),
    // and elevation-adjusted so bots never squat in low-ground river/stream dips (e.g. Dire Top T2).
    const currentObjIsTower = currentObj !== null && currentObj.GetUnitName().includes("tower");
    const localOutnumbered = enemiesHere.length > alliesHere.length && !hasTeamAdvantage;
    const safeHoldDist = (laneTier >= 3 ? 1100 : 950) + (localOutnumbered ? 300 : 0);
    const holdAnchor = currentObjIsTower ? objLoc : activeFrontier;
    const safeHoldLoc = stepBackAlongLane(
        lane,
        holdAnchor,
        safeHoldDist,
        ourAncLoc,
        currentObjIsTower ? currentObj : null,
        laneTier <= 2 && !localOutnumbered,
        true
    );

    // Helper to clear any stale enemy-hero focus target when switching back to pushing
    const clearPushFocusHero = () => {
        const curT = bot.GetTarget();
        if (curT !== null && !curT.IsNull() && curT.IsHero() && curT.GetTeam() !== bot.GetTeam()) {
            bot.SetTarget(null as unknown as Unit);
        }
    };

    // 5.0) Immediate exit from enemy base when switching from a razed HG lane to an outer T1/T2 lane!
    // Only trigger when genuinely inside enemy high ground (<2350u from enemy Ancient; outer T2 corridors
    // between Top/Mid/Bot pass ~3000-3800u from Ancient and MUST NOT bounce across a 3800u circle!).
    if (laneTier <= 2 && hEnemyAncient !== null && botState.distanceToAncient < 2350) {
        clearPushFocusHero();
        const holdDistToEnemyAnc = jmz.GetDistance(safeHoldLoc, hEnemyAncient.GetLocation());
        if (holdDistToEnemyAnc > botState.distanceToAncient + 350) {
            bot.Action_MoveToLocation(safeHoldLoc);
        } else {
            const exitPt = jmz.VectorTowards(botLocation, ourAncLoc, 900);
            bot.Action_MoveToLocation(exitPt);
        }
        return;
    }

    // 5.1) Strict T4 No-Go Zone while laneTier <= 3 (unless all 3 lanes razed or enemy wiped with T4 exposed):
    // Prevents diving past T3/Barracks into enemy T4 double-tower range, WITHOUT blocking melee heroes
    // from hitting standing Mid/Top/Bot Barracks (Mid Rax is ~1318u, Top/Bot Rax ~1697-1790u from Ancient!).
    const allowBaseDive = allRazed || (gameState.aliveEnemyCount === 0 && Strategy.IsLaneRazed(lane));
    if (!allowBaseDive && laneTier <= 3 && hEnemyAncient !== null) {
        const enemyT4A = GetTower(gameState.enemyTeam, Tower.Base1);
        const enemyT4B = GetTower(gameState.enemyTeam, Tower.Base2);
        const t4TargetingBot =
            (enemyT4A !== null && enemyT4A.GetAttackTarget() === bot) ||
            (enemyT4B !== null && enemyT4B.GetAttackTarget() === bot);
        const inT4Radius =
            (enemyT4A !== null && GetUnitToUnitDistance(bot, enemyT4A) <= 840) ||
            (enemyT4B !== null && GetUnitToUnitDistance(bot, enemyT4B) <= 840);
        const curObjDistToAnc =
            currentObj !== null ? GetUnitToUnitDistance(currentObj, hEnemyAncient) : Number.POSITIVE_INFINITY;
        const pastCurrentObj = currentObj === null || botState.distanceToAncient < curObjDistToAnc - 160;
        const tooCloseT4 =
            t4TargetingBot ||
            (inT4Radius && pastCurrentObj) ||
            botState.distanceToAncient < 1000;
        if (tooCloseT4) {
            clearPushFocusHero();
            const candBack = currentObj
                ? jmz.VectorTowards(currentObj.GetLocation(), ourAncLoc, 380)
                : jmz.VectorTowards(botLocation, ourAncLoc, 700);
            const candSafeFromT4 =
                (enemyT4A === null || jmz.GetDistance(candBack, enemyT4A.GetLocation()) > 900) &&
                (enemyT4B === null || jmz.GetDistance(candBack, enemyT4B.GetLocation()) > 900);
            const safeBack = candSafeFromT4 ? candBack : jmz.VectorTowards(botLocation, ourAncLoc, 700);
            bot.Action_MoveToLocation(safeBack);
            return;
        }
    }

    // 5.2) Anti-creep-pull clamp: if the enemy pulled our creep wave behind the standing T1/T2/T3/Rax
    // (e.g. pulling creeps behind T3 toward T4), NEVER chase the pulled wave past `currentObj`!
    if (laneTier <= 3 && currentObj !== null && hEnemyAncient !== null) {
        const enemyAncLoc = hEnemyAncient.GetLocation();
        const objDistToEnemyAnc = GetUnitToUnitDistance(currentObj, hEnemyAncient);
        const frontDistToEnemyAnc = jmz.GetDistance(laneFrontPos, enemyAncLoc);
        if (frontDistToEnemyAnc < objDistToEnemyAnc - 120) {
            const clampedFront = jmz.VectorTowards(currentObj.GetLocation(), ourAncLoc, 300);
            laneFrontPos = clampedFront;
            targetLoc = jmz.VectorTowards(currentObj.GetLocation(), ourAncLoc, Math.max(360, offsetBehindRanged + 260));
        }
    }

    // 5.3) Scan our live creep wave NEAR `activeFrontier` (within 2000u) to locate the frontmost ranged creep
    //      and enforce "only >= 3 alive creeps counts as a valid pushing wave" (<=2 creeps is NOT a wave!).
    //      Scanning around `activeFrontier` (not the snapped-back `ourLaneFront` in our base!) prevents
    //      falsely locking onto a newly spawned base wave and marching 6,000u backwards!
    let frontCreepDistToEnemyAnc = Number.POSITIVE_INFINITY;
    let frontAllyCreepCount = 0;
    let frontRangedCreep: Unit | null = null;
    let frontRangedDist = Number.POSITIVE_INFINITY;
    let frontMeleeCreep: Unit | null = null;
    let frontMeleeDist = Number.POSITIVE_INFINITY;
    if (hEnemyAncient !== null) {
        const unitState = updateUnitStateCache();
        const objDistToEnemyAnc = currentObj !== null ? GetUnitToUnitDistance(currentObj, hEnemyAncient) : 0;
        for (const c of unitState.alliedCreeps) {
            if (!jmz.IsValid(c) || !c.IsAlive()) continue;
            if (GetUnitToLocationDistance(c, activeFrontier) <= 2000) {
                const d = GetUnitToUnitDistance(c, hEnemyAncient);
                // Ignore creeps pulled far behind our standing objective (toward T4!)
                if (laneTier <= 3 && currentObj !== null && d < objDistToEnemyAnc - 220) {
                    continue;
                }
                if (d < frontCreepDistToEnemyAnc) frontCreepDistToEnemyAnc = d;
                frontAllyCreepCount++;
                const cName = c.GetUnitName() || "";
                const isRangedOrSiege = cName.includes("ranged") || cName.includes("siege") || c.GetAttackRange() > 260;
                if (isRangedOrSiege) {
                    if (d < frontRangedDist) {
                        frontRangedDist = d;
                        frontRangedCreep = c;
                    }
                } else if (d < frontMeleeDist) {
                    frontMeleeDist = d;
                    frontMeleeCreep = c;
                }
            }
        }
    }
    const hasValidCreepWave = frontAllyCreepCount >= MIN_VALID_WAVE_CREEPS;

    // Anchor push formation directly behind the frontmost ranged creep ALONG THE LANE ROAD
    // when we have a wave at the frontier; when the front wave died, hold cleanly on-road at `safeHoldLoc`.
    // ANTI-CREEP-CUTTING GUARD: If we have ZERO allied creeps near the enemy objective AND our actual
    // allied lane front is far behind (>2800u away — e.g. enemies are cutting our wave or we ran past
    // our creeps!), escort our allied wave (`ourLaneFront`) first instead of sitting in front of a
    // backdoor-protected enemy tower cutting enemy creeps with 0 allied creeps!
    const ourFrontDistToObj = jmz.GetDistance(ourLaneFront, objLoc);
    const enemiesNearOurWave = getCachedEnemiesNearLoc(ourLaneFront, 1800).length;
    const distBotToObj = GetUnitToLocationDistance(bot, objLoc);
    const crossLaneHGBackdoorOff =
        laneTier === 3 &&
        currentObj !== null &&
        !HasBackdoorProtect(currentObj) &&
        distBotToObj <= 2400 &&
        alliesHere.length >= 2;
    const mustEscortAlliedWave =
        !crossLaneHGBackdoorOff &&
        laneTier <= 3 &&
        frontAllyCreepCount === 0 &&
        ourFrontDistToObj > 2800 &&
        (enemiesNearOurWave >= 1 || distBotToObj > 2500);

    let formationLoc = safeHoldLoc;
    if (hasValidCreepWave && frontRangedCreep !== null) {
        formationLoc = stepBackAlongLane(lane, frontRangedCreep.GetLocation(), offsetBehindRanged, ourAncLoc);
    } else if (hasValidCreepWave && frontMeleeCreep !== null) {
        formationLoc = stepBackAlongLane(lane, frontMeleeCreep.GetLocation(), offsetBehindRanged + 240, ourAncLoc);
    } else if (mustEscortAlliedWave) {
        formationLoc = stepBackAlongLane(lane, ourLaneFront, Math.max(220, offsetBehindRanged), ourAncLoc);
    }
    targetLoc = formationLoc;

    // Always compute exact distance to the final `targetLoc` (fixes stale 0-distance cache bug!)
    const distToTargetLoc = GetUnitToLocationDistance(bot, targetLoc);
    botState.distanceToTargetLoc = distToTargetLoc;

    const curActionType = bot.GetCurrentActionType();
    const curAttackTarget = bot.GetAttackTarget();
    const isGroupedPush = alliesHere.length >= 2;

    // 5.4) 600u Close-Proximity Focus-Fire Mode:
    //      Enemies hovering >600u away NEVER make an advantaged team flinch off the tower;
    //      the moment an enemy hero steps within 600u (spell/initiation range), turn & focus-fire them!
    if (enemiesWithin600.length > 0 && (localFight.ratio >= 0.72 || hasTeamAdvantage || alliesHere.length >= enemiesWithin600.length)) {
        const enemyT4A = GetTower(gameState.enemyTeam, Tower.Base1);
        const enemyT4B = GetTower(gameState.enemyTeam, Tower.Base2);
        let focusEnemy: Unit | null = null;
        let bestScore = -1;
        for (const e of enemiesWithin600) {
            if (!jmz.IsValidHero(e) || jmz.IsSuspiciousIllusion(e) || !jmz.CanBeAttacked(e)) continue;
            if (
                e.HasModifier("modifier_abaddon_borrowed_time") ||
                e.HasModifier("modifier_item_aeon_disk_buff") ||
                e.HasModifier("modifier_skeleton_king_reincarnation_scepter_active")
            ) {
                continue;
            }
            // Don't chase an enemy deep into enemy T4s while laneTier <= 3
            if (
                !allowBaseDive &&
                laneTier <= 3 &&
                ((enemyT4A !== null && GetUnitToUnitDistance(e, enemyT4A) <= 860) ||
                    (enemyT4B !== null && GetUnitToUnitDistance(e, enemyT4B) <= 860))
            ) {
                continue;
            }
            const sc = (1.35 - jmz.GetHP(e)) * (jmz.IsCore(e) ? 1.3 : 1.0) + (600 - GetUnitToUnitDistance(bot, e)) / 1200;
            if (sc > bestScore) {
                bestScore = sc;
                focusEnemy = e;
            }
        }
        if (focusEnemy !== null) {
            bot.SetTarget(focusEnemy);
            bot.Action_AttackUnit(focusEnemy, false);
            return;
        }
    }
    clearPushFocusHero();

    // 5a) High-ground full-squad staging: wait outside HG ramp (`safeHoldLoc`) until squad & valid wave (>=3 creeps) are ready!
    if (laneTier >= 3) {
        const staging = Strategy.GetHighGroundStagingStatus(lane, activeFrontier);
        if (!staging.ready) {
            // While waiting for squad & wave with no enemies nearby, fast-clear an adjacent camp if clearSec <= 6.5s
            if (!hasValidCreepWave && enemiesHere.length === 0 && GetUnitToLocationDistance(bot, safeHoldLoc) <= 1050) {
                const fastNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 950, 6.5);
                if (fastNeutral !== null) {
                    bot.Action_AttackUnit(fastNeutral, true);
                    return;
                }
                const peekLoc = Strategy.FindQuickPushGapCampToPeek(bot, safeHoldLoc, 850);
                if (peekLoc !== null) {
                    bot.Action_MoveToLocation(peekLoc);
                    return;
                }
            }
            const stageLoc = hasValidCreepWave ? formationLoc : mustEscortAlliedWave ? formationLoc : safeHoldLoc;
            if (GetUnitToLocationDistance(bot, stageLoc) > 360) {
                bot.Action_MoveToLocation(stageLoc);
            } else if (curActionType !== BotActionType.Attack) {
                const nextMoveAt = nextMovementTimeByBot[unitKey] ?? 0;
                if (now >= nextMoveAt) {
                    bot.Action_AttackMove(jmz.GetRandomLocationWithinDist(stageLoc, 0, 220));
                    nextMovementTimeByBot[unitKey] = now + RandomFloat(1.4, 2.4);
                }
            }
            return;
        }
    }

    // 5b) Strict "creeps in front, heroes behind" + >=20m (Turbo 14m) high-armor/Heart tower-tanking rule:
    const hgTarget = SelectOrStickHGTarget(bot, lane, targetLoc);
    const anyTowerTargetingBot = nEnemyTowers.some(tw => jmz.IsValidBuilding(tw) && tw.GetAttackTarget() === bot);
    const targetIsTower = hgTarget !== null && hgTarget.GetUnitName().includes("tower");
    const canTankCurrentTower = targetIsTower && hgTarget !== null && Strategy.CanTankTowerDamage(bot, hgTarget);
    const hasMeleeTankForTarget =
        hgTarget !== null &&
        !HasBackdoorProtect(hgTarget) &&
        (targetIsTower
            ? Strategy.HasAlliedMeleeCreepTankingTower(bot, hgTarget)
            : nAllyCreeps.length >= 1 || nEnemyTowers.length === 0);
    const safeBuildingHit = (hasMeleeTankForTarget && !anyTowerTargetingBot) || canTankCurrentTower;
    const finishingLowBuilding =
        hgTarget !== null &&
        safeBuildingHit &&
        hgTarget.CanBeSeen() &&
        hgTarget.GetMaxHealth() > 0 &&
        hgTarget.GetHealth() / hgTarget.GetMaxHealth() < 0.16;
    // Undefended non-tower building (e.g. exposed Barracks after T3 fell, backdoor off, no enemy tower nearby):
    // Barracks cannot shoot back — NEVER stop and stall for a 3-creep wave!
    const canHitUndefendedBuilding =
        hgTarget !== null && !targetIsTower && !HasBackdoorProtect(hgTarget) && nEnemyTowers.length === 0;
    // Continue/engage hitting a tower whenever an allied creep or ally hero is ALREADY safely tanking it!
    // For outer T1/T2 towers, allow walking in from `safeHoldLoc` (~950-1400u) the instant the tower is safely tanked
    // even if fewer than 3 creeps survived (fixes bots pacing outside undefended T1/T2 towers without attacking!).
    const engageTankingRange = laneTier <= 2 ? 1500 : botAttackRange + 550;
    const canContinueBuildingAttack =
        hasValidCreepWave ||
        canTankCurrentTower ||
        finishingLowBuilding ||
        canHitUndefendedBuilding ||
        (safeBuildingHit && hgTarget !== null && jmz.IsInRange(bot, hgTarget, engageTankingRange));

    if (hEnemyAncient !== null && (laneTier >= 3 || nEnemyTowers.length > 0)) {
        const nearEnemyTowerOrHG = nEnemyTowers.length > 0 || botState.distanceToAncient < 4600;
        const insideTowerDangerZone =
            (currentObjIsTower && currentObj !== null && GetUnitToUnitDistance(bot, currentObj) < safeHoldDist - 120) ||
            nEnemyTowers.some(tw => jmz.IsValidBuilding(tw) && GetUnitToUnitDistance(bot, tw) < 860);

        // <=2 creeps is NOT a valid wave to walk into a live tower: if inside tower danger zone without a
        // tanking melee creep / hard-tank / undefended barracks, step cleanly back onto the lane at `safeHoldLoc`.
        if (!canContinueBuildingAttack && nearEnemyTowerOrHG && insideTowerDangerZone) {
            bot.Action_MoveToLocation(safeHoldLoc);
            return;
        }
        if (!safeBuildingHit && !canHitUndefendedBuilding && nearEnemyTowerOrHG && insideTowerDangerZone && botState.distanceToAncient < frontCreepDistToEnemyAnc + 60) {
            bot.Action_MoveToLocation(hasValidCreepWave ? formationLoc : safeHoldLoc);
            return;
        }
    }

    // 6) Check ALL nearby enemy towers for aggro or diving behind our objective → step just outside tower range
    //    UNLESS >=20m (Turbo 14m) tank rule holds (HP > 50%, <2%/s HP loss, allied creeps present, NOT diving T4)!
    for (const tw of nEnemyTowers) {
        if (!jmz.IsValidBuilding(tw)) continue;
        const isDivingOtherTower =
            !allowBaseDive &&
            currentObj !== null &&
            tw !== currentObj &&
            GetUnitToUnitDistance(bot, tw) <= 860 &&
            (UnitIsT4(tw) || UnitIsT3(tw));
        if (!isDivingOtherTower && Strategy.CanTankTowerDamage(bot, tw)) {
            continue;
        }
        const isTowerAggro =
            tw.GetAttackTarget() === bot ||
            (!safeBuildingHit && bot.WasRecentlyDamagedByTower(nAllyCreeps.length <= 1 ? 2.5 : 1.5));
        if (isDivingOtherTower || isTowerAggro) {
            const nDamage = tw.GetAttackDamage() * tw.GetAttackSpeed() * 5.0 - bot.GetHealthRegen() * 5.0;
            if (isDivingOtherTower || tw.GetAttackTarget() === bot || bot.GetActualIncomingDamage(nDamage, DamageType.Physical) / bot.GetHealth() > 0.15) {
                const useHold =
                    GetUnitToLocationDistance(tw, safeHoldLoc) >= 880 &&
                    GetUnitToLocationDistance(bot, safeHoldLoc) <= 1400;
                const retreatLoc = useHold ? safeHoldLoc : jmz.VectorTowards(botLocation, ourAncLoc, 500);
                bot.Action_MoveToLocation(retreatLoc);
                return;
            }
        }
    }

    // 7) Ancient-endgame logic: ONLY when T4s are down & we're ending or enemy wiped
    const t4StillUp =
        GetTower(gameState.enemyTeam, Tower.Base1) !== null || GetTower(gameState.enemyTeam, Tower.Base2) !== null;
    const alliesNearAncient = hEnemyAncient && jmz.GetAlliesNearLoc(hEnemyAncient.GetLocation(), 1600);
    if (
        hEnemyAncient &&
        !t4StillUp &&
        allowBaseDive &&
        botState.distanceToAncient < 1000 &&
        jmz.CanBeAttacked(hEnemyAncient) &&
        !HasBackdoorProtect(hEnemyAncient) &&
        (GetAllyHeroesAttackingUnit(hEnemyAncient).length >= 3 ||
            GetAllyCreepsAttackingUnit(hEnemyAncient).length >= 4 ||
            hEnemyAncient.GetHealthRegen() < 20 ||
            (alliesNearAncient?.length ?? 0) >= 4)
    ) {
        bot.Action_AttackUnit(hEnemyAncient, false);
        return;
    }

    // 8) Building focus first whenever safe to hit (creep/ally tanking, undefended barracks, OR >=20m Heart/high-armor tanking)!
    //    Do NOT flinch when enemies are hovering >600u away while we have advantage / good local fight!
    const buildingFocusRange = Math.max(botAttackRange + 420, laneTier <= 2 ? 980 : 760);
    if (
        hgTarget &&
        (safeBuildingHit || canHitUndefendedBuilding) &&
        canContinueBuildingAttack &&
        jmz.IsInRange(bot, hgTarget, buildingFocusRange) &&
        (hasTeamAdvantage || canTankCurrentTower || canHitUndefendedBuilding || localFight.ratio >= 0.88 || alliesHere.length >= enemiesHere.length)
    ) {
        if (curActionType === BotActionType.Attack && curAttackTarget === hgTarget) {
            return;
        }
        bot.Action_AttackUnit(hgTarget, false);
        return;
    }

    // 9) Find attackable creeps to shred quickly for push speed (NEVER S-cancel mid-swing or chase creeps behind tower/T4!)
    let nRange = Math.min(700 + botAttackRange, 1600);
    if (hEnemyAncient && botState.distanceToAncient < 2600) {
        nRange = 1600;
    }

    let nCreeps = botState.nearbyCreeps;
    const creepCacheKey = `specialCreeps_${unitKey}_${Math.floor(now * 5)}`;
    nCreeps = getCachedData(creepCacheKey, 0.2, () => GetSpecialUnitsNearby(bot, nCreeps, nRange));

    const vTeamFountain = locationState.teamFountain;
    const bTowerNearby = jmz.IsValidBuilding(nEnemyTowers[0]);
    const towerDistanceToFountain = bTowerNearby ? GetUnitToLocationDistance(nEnemyTowers[0], vTeamFountain) : 0;
    const objDistToAncForCreep = currentObj !== null && hEnemyAncient !== null ? GetUnitToUnitDistance(currentObj, hEnemyAncient) : 0;
    const t4A = GetTower(gameState.enemyTeam, Tower.Base1);
    const t4B = GetTower(gameState.enemyTeam, Tower.Base2);

    const isSafePushCreep = (creep: Unit | null): creep is Unit => {
        if (!creep || !jmz.IsValid(creep) || !jmz.CanBeAttacked(creep)) return false;
        if (creep.GetTeam() === gameState.team) return false;
        if (jmz.IsTormentor(creep) || jmz.IsRoshan(creep)) return false;
        if (bTowerNearby && GetUnitToLocationDistance(creep, vTeamFountain) >= towerDistanceToFountain) return false;
        if (!hasValidCreepWave && !canTankCurrentTower && bTowerNearby && GetUnitToUnitDistance(creep, nEnemyTowers[0]) < 820) {
            return false;
        }
        if (!allowBaseDive && laneTier <= 3 && hEnemyAncient !== null) {
            if (currentObj !== null && GetUnitToUnitDistance(creep, hEnemyAncient) < objDistToAncForCreep - 150) return false;
            if ((t4A !== null && GetUnitToUnitDistance(creep, t4A) <= 920) || (t4B !== null && GetUnitToUnitDistance(creep, t4B) <= 920)) {
                return false;
            }
        }
        return true;
    };

    // Sticky attack preservation: if already attacking a valid safe enemy creep in range, NEVER S-cancel mid-swing!
    if (
        curAttackTarget !== null &&
        !curAttackTarget.IsHero() &&
        !curAttackTarget.IsBuilding() &&
        isSafePushCreep(curAttackTarget) &&
        jmz.IsInRange(bot, curAttackTarget, botAttackRange + 160)
    ) {
        if (curActionType === BotActionType.Attack) {
            return;
        }
        bot.Action_AttackUnit(curAttackTarget, false);
        return;
    }

    // Pick best push-speed creep (prioritize in-range ranged/siege/flagbearer or lowest HP to melt waves fast!)
    let bestCreep: Unit | null = null;
    let bestCreepScore = Number.POSITIVE_INFINITY;
    for (const creep of nCreeps) {
        if (!isSafePushCreep(creep)) continue;
        const dCreep = GetUnitToUnitDistance(bot, creep);
        const cName = creep.GetUnitName() || "";
        const inRangePenalty = dCreep <= botAttackRange + 80 ? 0 : (dCreep - botAttackRange) * 2.2;
        const prioBonus = cName.includes("ranged") || cName.includes("siege") || cName.includes("flagbearer") ? -140 : 0;
        const sc = inRangePenalty + creep.GetHealth() * 0.25 + prioBonus;
        if (sc < bestCreepScore) {
            bestCreepScore = sc;
            bestCreep = creep;
        }
    }
    if (bestCreep !== null) {
        bot.Action_AttackUnit(bestCreep, false);
        return;
    }

    // 10) Building objective attack/approach (strictly scoped to current lane & tier; require valid wave, tank, OR undefended barracks!)
    if (hgTarget) {
        if ((!targetIsTower || safeBuildingHit) && canContinueBuildingAttack) {
            if (curActionType === BotActionType.Attack && curAttackTarget === hgTarget) {
                return;
            }
            bot.Action_AttackUnit(hgTarget, false);
            return;
        }
        // If our allied wave is far behind (e.g. cut by enemies), escort our wave instead of idling outside enemy tower!
        if (mustEscortAlliedWave) {
            if (GetUnitToLocationDistance(bot, targetLoc) > 260) {
                bot.Action_MoveToLocation(targetLoc);
            }
            return;
        }
        // Push wave-wait gap: while waiting for next creep wave outside tower range with no enemies around,
        // grab a nearby neutral camp ONLY if estimated clear time <= 6.5s (never delays the push wave!)
        if (!hasValidCreepWave && enemiesHere.length === 0 && GetUnitToLocationDistance(bot, safeHoldLoc) <= 1050) {
            const fastNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 950, 6.5);
            if (fastNeutral !== null) {
                if (curActionType === BotActionType.Attack && curAttackTarget === fastNeutral) return;
                bot.Action_AttackUnit(fastNeutral, false);
                return;
            }
            const peekLoc = Strategy.FindQuickPushGapCampToPeek(bot, safeHoldLoc, 850);
            if (peekLoc !== null) {
                bot.Action_MoveToLocation(peekLoc);
                return;
            }
        }
        // Waiting for allied melee creep (>50 HP) & full wave: hold right on-road at `safeHoldLoc` outside tower attack range
        if (GetUnitToLocationDistance(bot, safeHoldLoc) > 220) {
            bot.Action_MoveToLocation(safeHoldLoc);
        }
        return;
    }

    // 11) Movement fallback: en-route quick neutral camp clear (skip during close grouped push so push speed stays maxed!)
    if (distToTargetLoc > 1800 && !(isGroupedPush && distToTargetLoc <= 2800) && enemiesHere.length === 0 && !allRazed && jmz.GetHP(bot) >= 0.6) {
        const routeNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 540, 4.5);
        if (routeNeutral !== null) {
            if (curActionType === BotActionType.Attack && curAttackTarget === routeNeutral) return;
            bot.Action_AttackUnit(routeNeutral, false);
            return;
        }
    }
    // Hold dynamic formation behind frontmost ranged creep (or `safeHoldLoc` outside tower / escorting wave)
    // NEVER cancel an in-flight attack animation with random AttackMove spam!
    if (curActionType === BotActionType.Attack && curAttackTarget !== null && jmz.IsValid(curAttackTarget)) {
        return;
    }
    if (distToTargetLoc > 320) {
        bot.Action_MoveToLocation(targetLoc);
        return;
    } else {
        const nextMoveAt = nextMovementTimeByBot[unitKey] ?? 0;
        if (now >= nextMoveAt && (curActionType === BotActionType.None || curActionType === BotActionType.Idle)) {
            const attackMoveLoc = jmz.GetRandomLocationWithinDist(targetLoc, 0, 200);
            bot.Action_AttackMove(attackMoveLoc);
            nextMovementTimeByBot[unitKey] = now + RandomFloat(1.5, 2.5);
            return;
        }
    }
}

/* -----------------------------------------------------------------------------
 * High-ground cross-lane clearing
 * ---------------------------------------------------------------------------*/
export function TryClearingOtherLaneHighGround(_bot: Unit, vLocation: Vector): Unit | null {
    //   print("TryClearingOtherLaneHighGround for: ", bot.GetUnitName(), vLocation);

    const gameState = updateGameStateCache();
    const unitState = updateUnitStateCache();
    const unitList = unitState.enemyBuildings;

    function IsValid(building: Unit | null): building is Unit {
        return jmz.IsValidBuilding(building) && jmz.CanBeAttacked(building!) && !HasBackdoorProtect(building!);
    }

    // Prefer closest barracks first
    let hBarrackTarget: Unit | null = null;
    let best = Number.POSITIVE_INFINITY;
    for (const barrack of unitList) {
        if (
            IsValid(barrack) &&
            (barrack === GetBarracks(gameState.enemyTeam, Barracks.TopMelee) ||
                barrack === GetBarracks(gameState.enemyTeam, Barracks.TopRanged) ||
                barrack === GetBarracks(gameState.enemyTeam, Barracks.MidMelee) ||
                barrack === GetBarracks(gameState.enemyTeam, Barracks.MidRanged) ||
                barrack === GetBarracks(gameState.enemyTeam, Barracks.BotMelee) ||
                barrack === GetBarracks(gameState.enemyTeam, Barracks.BotRanged))
        ) {
            const d = GetUnitToLocationDistance(barrack, vLocation);
            if (d < best) {
                hBarrackTarget = barrack;
                best = d;
            }
        }
    }
    if (hBarrackTarget) return hBarrackTarget;

    // Then closest T3 tower
    let hTowerTarget: Unit | null = null;
    best = Number.POSITIVE_INFINITY;
    for (const tower of unitList) {
        if (
            IsValid(tower) &&
            (tower === GetTower(gameState.enemyTeam, Tower.Top3) ||
                tower === GetTower(gameState.enemyTeam, Tower.Mid3) ||
                tower === GetTower(gameState.enemyTeam, Tower.Bot3))
        ) {
            const d = GetUnitToLocationDistance(tower, vLocation);
            if (d < best) {
                hTowerTarget = tower;
                best = d;
            }
        }
    }
    if (hTowerTarget) return hTowerTarget;

    return null;
}

/* -----------------------------------------------------------------------------
 * Utility helpers (validation, backdoor checks, etc.)
 * ---------------------------------------------------------------------------*/

export function CanBeAttacked(building: Unit | null): boolean {
    return !!building && building.CanBeSeen() && !building.IsInvulnerable();
}

export function IsEnemyTP(nID: number): boolean {
    const gameState = updateGameStateCache();
    for (const id of GetTeamPlayers(gameState.enemyTeam)) {
        if (id === nID) return true;
    }
    return false;
}

/** Estimate if staying in a tower's zone is too dangerous over fDuration seconds */
export function IsInDangerWithinTower(hUnit: Unit, fThreshold: number, fDuration: number): boolean {
    const unitState = updateUnitStateCache();
    let totalDamage = 0;
    for (const enemy of unitState.enemyHeroes) {
        if (jmz.IsValid(enemy) && jmz.IsInRange(hUnit, enemy, 1600) && (enemy.GetAttackTarget() === hUnit || jmz.IsChasingTarget(enemy, hUnit))) {
            totalDamage += hUnit.GetActualIncomingDamage(enemy.GetAttackDamage() * enemy.GetAttackSpeed() * fDuration, DamageType.Physical);
        }
    }
    return (totalDamage / hUnit.GetHealth()) * 1.2 > fThreshold;
}

/** Include micro-summons & dominated units into "nearby creeps" for push thinning */
export function GetSpecialUnitsNearby(bot: Unit, hUnitList: Unit[], nRadius: number): Unit[] {
    const unitState = updateUnitStateCache();
    const hCreepList: Unit[] = [...hUnitList];

    for (const unit of unitState.enemyHeroes) {
        if (IsValidUnit(unit) && jmz.IsInRange(bot, unit, nRadius)) {
            const s = unit.GetUnitName();
            if (
                s.includes("invoker_forge_spirit") ||
                s.includes("lycan_wolf") ||
                s.includes("eidolon") ||
                s.includes("beastmaster_boar") ||
                s.includes("beastmaster_greater_boar") ||
                s.includes("furion_treant") ||
                s.includes("broodmother_spiderling") ||
                s.includes("skeleton_warrior") ||
                s.includes("warlock_golem") ||
                unit.HasModifier("modifier_dominated") ||
                unit.HasModifier("modifier_chen_holy_persuasion")
            ) {
                hCreepList.push(unit);
            }
        }
    }

    return hCreepList;
}

export function IsHealthyInsideFountain(hUnit: Unit): boolean {
    return hUnit.HasModifier("modifier_fountain_aura_buff") && jmz.GetHP(hUnit) > 0.9 && jmz.GetMP(hUnit) > 0.85;
}

export function GetAllyHeroesAttackingUnit(hUnit: Unit): Unit[] {
    const unitState = updateUnitStateCache();
    const out: Unit[] = [];
    for (const ally of unitState.alliedHeroes) {
        if (jmz.IsValidHero(ally) && !jmz.IsSuspiciousIllusion(ally) && !jmz.IsMeepoClone(ally) && ally.GetAttackTarget() === hUnit) {
            out.push(ally);
        }
    }
    return out;
}

export function GetAllyCreepsAttackingUnit(hUnit: Unit): Unit[] {
    const unitState = updateUnitStateCache();
    const out: Unit[] = [];
    for (const creep of unitState.alliedCreeps) {
        if (jmz.IsValid(creep) && creep.GetAttackTarget() === hUnit) {
            out.push(creep);
        }
    }
    return out;
}

/** Returns 1..4 for the highest structure on that lane that is still alive on the enemy team */
export function GetLaneBuildingTier(nLane: Lane): number {
    const gameState = updateGameStateCache();
    const enemyTeam = gameState.enemyTeam;

    if (nLane === Lane.Top) {
        if (GetTower(enemyTeam, Tower.Top1) !== null) return 1;
        else if (GetTower(enemyTeam, Tower.Top2) !== null) return 2;
        else if (GetTower(enemyTeam, Tower.Top3) !== null || GetBarracks(enemyTeam, Barracks.TopMelee) !== null || GetBarracks(enemyTeam, Barracks.TopRanged) !== null)
            return 3;
        else return 4;
    } else if (nLane === Lane.Mid) {
        if (GetTower(enemyTeam, Tower.Mid1) !== null) return 1;
        else if (GetTower(enemyTeam, Tower.Mid2) !== null) return 2;
        else if (GetTower(enemyTeam, Tower.Mid3) !== null || GetBarracks(enemyTeam, Barracks.MidMelee) !== null || GetBarracks(enemyTeam, Barracks.MidRanged) !== null)
            return 3;
        else return 4;
    } else if (nLane === Lane.Bot) {
        if (GetTower(enemyTeam, Tower.Bot1) !== null) return 1;
        else if (GetTower(enemyTeam, Tower.Bot2) !== null) return 2;
        else if (GetTower(enemyTeam, Tower.Bot3) !== null || GetBarracks(enemyTeam, Barracks.BotMelee) !== null || GetBarracks(enemyTeam, Barracks.BotRanged) !== null)
            return 3;
        else return 4;
    }
    return 1;
}

export function ShouldWaitForImportantItemsSpells(vLocation: Vector): boolean {
    const gameState = updateGameStateCache();
    if (gameState.isMidGame || gameState.isLateGame) {
        if (jmz.Utils.HasTeamMemberWithCriticalItemInCooldown(vLocation)) return true;
        if (jmz.Utils.HasTeamMemberWithCriticalSpellInCooldown(vLocation)) return true;
    }
    return false;
}

export function HasBackdoorProtect(target: Unit): boolean {
    return (
        target.HasModifier("modifier_fountain_glyph") ||
        target.HasModifier("modifier_backdoor_protection") ||
        target.HasModifier("modifier_backdoor_protection_in_base") ||
        target.HasModifier("modifier_backdoor_protection_active")
    );
}

/* -----------------------------------------------------------------------------
 * New targeted helpers to reduce thrash/jitter
 * ---------------------------------------------------------------------------*/

/**
 * Returns true if the *nearest* intended target around the enemy lane-front
 * is currently backdoored/glyphed.
 */
export function IsAnyTargetBackdooredAt(_bot: Unit, lane: Lane): boolean {
    const locationState = updateLocationStateCache();
    const unitState = updateUnitStateCache();

    const lf = locationState.laneFronts[lane];
    let nearest: Unit | null = null;
    let best = Number.POSITIVE_INFINITY;
    for (const b of unitState.enemyBuildings) {
        if (jmz.IsValidBuilding(b)) {
            const d = GetUnitToLocationDistance(b, lf);
            if (d < best) {
                nearest = b;
                best = d;
            }
        }
    }
    return !!(nearest && HasBackdoorProtect(nearest));
}

/**
 * Picks best high-ground objective with strict priority:
 *   1) Barracks: melee > ranged (closest of each class)
 *   2) Tier-3 towers (closest)
 *   3) Fillers/others (closest)
 * Radius is the max distance from the bot; tie-breaker favors closer to targetLoc.
 */
export function FindBestHGTarget(bot: Unit, radius: number, targetLoc?: Vector | null): Unit | null {
    const gameState = updateGameStateCache();
    const unitState = updateUnitStateCache();

    const isBarracks = (u: Unit) => u.GetUnitName().includes("rax");
    const isMeleeBarracks = (u: Unit) => u.GetUnitName().includes("melee");
    const isRangedBarracks = (u: Unit) => u.GetUnitName().includes("ranged");
    const isT3Tower = (u: Unit) =>
        u === GetTower(gameState.enemyTeam, Tower.Top3) || u === GetTower(gameState.enemyTeam, Tower.Mid3) || u === GetTower(gameState.enemyTeam, Tower.Bot3);
    const isT4Tower = (u: Unit) => u === GetTower(gameState.enemyTeam, Tower.Base1) || u === GetTower(gameState.enemyTeam, Tower.Base2);

    let bestMelee: Unit | null = null,
        bestMeleeD = Number.POSITIVE_INFINITY;
    let bestRanged: Unit | null = null,
        bestRangedD = Number.POSITIVE_INFINITY;
    let bestT3: Unit | null = null,
        bestT3D = Number.POSITIVE_INFINITY;
    let bestT4: Unit | null = null,
        bestT4D = Number.POSITIVE_INFINITY;
    let bestOther: Unit | null = null,
        bestOtherD = Number.POSITIVE_INFINITY;

    for (const b of unitState.enemyBuildings) {
        if (jmz.IsValidBuilding(b) && jmz.CanBeAttacked(b) && !HasBackdoorProtect(b)) {
            const dBot = GetUnitToUnitDistance(bot, b);
            if (dBot <= radius) {
                // prefer closer to our approach point when bot-distance is similar
                const dLoc = targetLoc ? GetUnitToLocationDistance(b, targetLoc) : 0;

                if (isBarracks(b)) {
                    if (isMeleeBarracks(b)) {
                        if (dBot < bestMeleeD || (dBot === bestMeleeD && dLoc < (bestMelee ? GetUnitToLocationDistance(bestMelee, targetLoc!) : dLoc))) {
                            bestMelee = b;
                            bestMeleeD = dBot;
                        }
                    } else if (isRangedBarracks(b)) {
                        if (dBot < bestRangedD || (dBot === bestRangedD && dLoc < (bestRanged ? GetUnitToLocationDistance(bestRanged, targetLoc!) : dLoc))) {
                            bestRanged = b;
                            bestRangedD = dBot;
                        }
                    }
                } else if (isT3Tower(b)) {
                    if (dBot < bestT3D || (dBot === bestT3D && dLoc < (bestT3 ? GetUnitToLocationDistance(bestT3, targetLoc!) : dLoc))) {
                        bestT3 = b;
                        bestT3D = dBot;
                    }
                } else if (isT4Tower(b)) {
                    if (dBot < bestT4D || (dBot === bestT4D && dLoc < (bestT4 ? GetUnitToLocationDistance(bestT4, targetLoc!) : dLoc))) {
                        bestT4 = b;
                        bestT4D = dBot;
                    }
                } else {
                    if (dBot < bestOtherD || (dBot === bestOtherD && dLoc < (bestOther ? GetUnitToLocationDistance(bestOther, targetLoc!) : dLoc))) {
                        bestOther = b;
                        bestOtherD = dBot;
                    }
                }
            }
        }
    }

    return bestMelee || bestRanged || bestT3 || bestT4 || bestOther;
}
