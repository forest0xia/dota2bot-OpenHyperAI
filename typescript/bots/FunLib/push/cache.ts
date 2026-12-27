import * as jmz from "bots/FunLib/jmz_func";
import { Lane, Team, Unit, UnitType, Vector } from "bots/ts_libs/dota";

/**
 * Tunables / thresholds
 * (kept from Lua; comments preserved)
 */
export const pingTimeDelta = 5;
export const StartToPushTime = 10 * 60; // after X mins, start considering to push.
export const BOT_MODE_DESIRE_EXTRA_LOW = 0.02;

/** Module-scoped state (cache-ish). Keep small and intentional. */
let hEnemyAncient: Unit | null = null;

export function getEnemyAncient(): Unit | null {
    return hEnemyAncient;
}

export function setEnemyAncient(ancient: Unit | null): void {
    hEnemyAncient = ancient;
}

/** Performance cache - avoid redundant calculations between GetPushDesire (300ms) and Think (every frame) */
export type CachedGameState = {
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

export type CachedLocationState = {
    lastUpdate: number;
    laneFronts: Record<Lane, Vector>;
    teamFountain: Vector;
    enemyFountain: Vector;
    roshanLocation: Vector;
    tormentorLocation: Vector;
    tormentorWaitingLocation: Vector;
};

export type CachedUnitState = {
    lastUpdate: number;
    enemyBuildings: Unit[];
    alliedHeroes: Unit[];
    enemyHeroes: Unit[];
    alliedCreeps: Unit[];
    enemyCreeps: Unit[];
};

export type CachedBotState = {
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
const botStateCache: Record<string, CachedBotState> = {};

/** Per-unit cache key so Arc Warden Tempest Double and Meepo clones never collide with main hero */
export function getBotUnitKey(bot: Unit): string {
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
export function updateGameStateCache(): CachedGameState {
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
export function updateLocationStateCache(): CachedLocationState {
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
export function updateUnitStateCache(): CachedUnitState {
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
export function updateBotStateCache(bot: Unit, targetLoc?: Vector): CachedBotState {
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

export function setPushReason(bot: Unit, lane: Lane, reason: string): void {
    const b = bot as any;
    b._pushReason = reason;
    if (!b._pushReasons) b._pushReasons = {};
    b._pushReasons[lane] = reason;
}
