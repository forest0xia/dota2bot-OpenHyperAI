/**
 * Global Performance Cache System
 * Provides shared caching across all bot modules to reduce redundant API calls
 */

import { Lane, Team, Unit, UnitType, Vector } from "bots/ts_libs/dota";

interface GlobalCacheEntry {
    lastUpdate: number;
    data: any;
}

interface GlobalGameState {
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
}

interface GlobalUnitState {
    lastUpdate: number;
    enemyBuildings: Unit[];
    alliedHeroes: Unit[];
    enemyHeroes: Unit[];
    alliedCreeps: Unit[];
    enemyCreeps: Unit[];
}

interface GlobalLocationState {
    lastUpdate: number;
    laneFronts: Record<Lane, Vector>;
    teamFountain: Vector;
    enemyFountain: Vector;
    roshanLocation: Vector;
    tormentorLocation: Vector;
    tormentorWaitingLocation: Vector;
}

// Global cache storage (double-buffered for O(1) epoch rotation)
let currentCache: Record<string, GlobalCacheEntry> = {};
let previousCache: Record<string, GlobalCacheEntry> = {};
const GLOBAL_CACHE_TTL = 0.5; // 500ms TTL for global cache
const VALID_ALLIED_HEROES_KEY = "valid_allied_heroes";
const VALID_ENEMY_HEROES_KEY = "valid_enemy_heroes";

// Specific cache objects
let globalGameStateCache: GlobalGameState | null = null;
let globalUnitStateCache: GlobalUnitState | null = null;
let globalLocationStateCache: GlobalLocationState | null = null;

// Import jmz here to avoid circular dependencies
import * as jmz from "bots/FunLib/jmz_func";

/**
 * Get or update global game state cache
 */
export function getGlobalGameState(): GlobalGameState {
    const now = DotaTime();
    if (globalGameStateCache && now - globalGameStateCache.lastUpdate < GLOBAL_CACHE_TTL) {
        return globalGameStateCache;
    }

    const team = GetTeam();
    const enemyTeam = GetOpposingTeam();
    const currentTime = DotaTime();
    const gameMode = GetGameMode();

    // Adjust time for turbo mode
    const adjustedTime = gameMode === 23 ? currentTime * 2 : currentTime;

    const [teamNetworth, enemyNetworth] = jmz.GetInventoryNetworth();
    globalGameStateCache = {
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
        teamNetworth: teamNetworth,
        enemyNetworth: enemyNetworth,
        averageLevel: jmz.GetAverageLevel(false),
        hasAegis: jmz.DoesTeamHaveAegis(),
        isEarlyGame: jmz.IsEarlyGame(),
        isMidGame: jmz.IsMidGame(),
        isLateGame: jmz.IsLateGame(),
        isLaningPhase: jmz.IsInLaningPhase(),
    };

    return globalGameStateCache;
}

/**
 * Get or update global unit state cache
 */
export function getGlobalUnitState(): GlobalUnitState {
    const now = DotaTime();
    if (globalUnitStateCache && now - globalUnitStateCache.lastUpdate < GLOBAL_CACHE_TTL) {
        return globalUnitStateCache;
    }

    globalUnitStateCache = {
        lastUpdate: now,
        enemyBuildings: GetUnitList(UnitType.EnemyBuildings),
        alliedHeroes: GetUnitList(UnitType.AlliedHeroes),
        enemyHeroes: GetUnitList(UnitType.Enemies).filter(u => jmz.IsValidHero(u)),
        alliedCreeps: GetUnitList(UnitType.AlliedCreeps),
        enemyCreeps: GetUnitList(UnitType.Enemies).filter(u => u.IsCreep() || u.IsAncientCreep()),
    };

    return globalUnitStateCache;
}

/**
 * Get or update global location state cache
 */
export function getGlobalLocationState(): GlobalLocationState {
    const now = DotaTime();
    if (globalLocationStateCache && now - globalLocationStateCache.lastUpdate < GLOBAL_CACHE_TTL) {
        return globalLocationStateCache;
    }

    const team = GetTeam();

    globalLocationStateCache = {
        lastUpdate: now,
        laneFronts: {
            [Lane.Top]: GetLaneFrontLocation(team, Lane.Top, 0),
            [Lane.Mid]: GetLaneFrontLocation(team, Lane.Mid, 0),
            [Lane.Bot]: GetLaneFrontLocation(team, Lane.Bot, 0),
        },
        teamFountain: jmz.GetTeamFountain(),
        enemyFountain: jmz.GetTeamFountain(), // Note: GetEnemyFountain doesn't exist
        roshanLocation: jmz.GetCurrentRoshanLocation(),
        tormentorLocation: jmz.GetTormentorLocation(team),
        tormentorWaitingLocation: jmz.GetTormentorWaitingLocation(team),
    };

    return globalLocationStateCache;
}

function getValidCacheEntry(key: string, ttl: number, now: number): GlobalCacheEntry | undefined {
    const current = currentCache[key];
    if (current !== undefined) {
        if (now - current.lastUpdate < ttl) {
            return current;
        }
        return undefined;
    }

    const previous = previousCache[key];
    if (previous !== undefined && now - previous.lastUpdate < ttl) {
        currentCache[key] = previous;
        return previous;
    }

    return undefined;
}

/**
 * Generic cache function for arbitrary data
 */
export function getCachedData<T>(key: string, ttl: number, fetchFn: () => T): T {
    const now = DotaTime();
    const cached = getValidCacheEntry(key, ttl, now);

    if (cached) {
        return cached.data as T;
    }

    const data = fetchFn();
    currentCache[key] = {
        lastUpdate: now,
        data: data,
    };

    return data;
}

/**
 * Rotate cache epochs in O(1) time to prevent memory leaks without per-key deletion sweeps
 */
export function cleanupGlobalCache(): void {
    previousCache = currentCache;
    currentCache = {};
}

/**
 * Clear all caches (useful for testing or when game state changes significantly)
 */
export function clearAllCaches(): void {
    currentCache = {};
    previousCache = {};
    globalGameStateCache = null;
    globalUnitStateCache = null;
    globalLocationStateCache = null;
}

function getCachedValidAlliedHeroes(now: number): Unit[] {
    const cached = getValidCacheEntry(VALID_ALLIED_HEROES_KEY, GLOBAL_CACHE_TTL, now);
    if (cached) {
        return cached.data as Unit[];
    }

    const allies: Unit[] = [];
    const teamPlayers = GetTeamPlayers(GetTeam());
    for (let i = 1; i <= teamPlayers.length; i++) {
        const member = GetTeamMember(i);
        if (member != null && member.IsAlive()) {
            allies.push(member);
        }
    }

    currentCache[VALID_ALLIED_HEROES_KEY] = {
        lastUpdate: now,
        data: allies,
    };
    return allies;
}

function getCachedValidEnemyHeroes(now: number): Unit[] {
    const cached = getValidCacheEntry(VALID_ENEMY_HEROES_KEY, GLOBAL_CACHE_TTL, now);
    if (cached) {
        return cached.data as Unit[];
    }

    const enemies: Unit[] = [];
    for (const enemyHero of GetUnitList(UnitType.EnemyHeroes)) {
        if (
            jmz.IsValidHero(enemyHero) &&
            !jmz.IsSuspiciousIllusion(enemyHero) &&
            !jmz.IsMeepoClone(enemyHero) &&
            !enemyHero.HasModifier("modifier_arc_warden_tempest_double")
        ) {
            enemies.push(enemyHero);
        }
    }

    currentCache[VALID_ENEMY_HEROES_KEY] = {
        lastUpdate: now,
        data: enemies,
    };
    return enemies;
}

/**
 * Get cached allies near location (zero spatial error via cached valid hero list + exact distance filter)
 */
export function getCachedAlliesNearLoc(location: Vector, radius: number): Unit[] {
    if (location == null || radius == null) {
        return [];
    }

    const now = DotaTime();
    const validAllies = getCachedValidAlliedHeroes(now);
    const result: Unit[] = [];
    for (const ally of validAllies) {
        if (ally.IsAlive() && GetUnitToLocationDistance(ally, location) <= radius) {
            result.push(ally);
        }
    }
    return result;
}

/**
 * Get cached enemies near location (zero spatial error via cached valid hero list + exact distance filter)
 */
export function getCachedEnemiesNearLoc(location: Vector, radius: number): Unit[] {
    if (location == null || radius == null) {
        return [];
    }

    const now = DotaTime();
    const validEnemies = getCachedValidEnemyHeroes(now);
    const result: Unit[] = [];
    for (const enemy of validEnemies) {
        if (jmz.IsValidHero(enemy) && GetUnitToLocationDistance(enemy, location) <= radius) {
            result.push(enemy);
        }
    }
    return result;
}

// Auto-cleanup every 30 seconds
let lastCleanupTime = 0;
export function autoCleanupCache(): void {
    const now = DotaTime();
    if (now - lastCleanupTime > 30) {
        cleanupGlobalCache();
        lastCleanupTime = now;
    }
}
