import * as jmz from "bots/FunLib/jmz_func";
// eslint-disable-next-line @typescript-eslint/no-var-requires
import Customize = require("bots/Customize/general");
import { Barracks, BotMode, BotModeDesire, DamageType, Lane, Team, Tower, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import { IsValidUnit, GetLocationToLocationDistance, GetOffsetLocationTowardsTargetLocation, RadiantFountainTpPoint, DireFountainTpPoint, IsModeTurbo } from "./utils";
import { getGlobalGameState, getGlobalLocationState, getCachedAlliesNearLoc, getCachedEnemiesNearLoc, autoCleanupCache, getCachedData } from "./global_cache";
import { add } from "bots/ts_libs/utils/native-operators";

// Engine globals missing from ts_libs
declare function GetAmountAlongLane(lane: Lane, location: Vector): { amount: number; distance: number };
declare function GetLocationAlongLane(lane: Lane, amount: number): Vector;

Customize.ThinkLess = Customize.Enable ? Customize.ThinkLess : 1;

/**
 * Tunables / thresholds
 * (kept from Lua; comments preserved)
 */
const pingTimeDelta = 5;
const StartToPushTime = 16 * 60; // after X mins, start considering to push.
const BOT_MODE_DESIRE_EXTRA_LOW = 0.02;

// Push-group cap vs human opponents (#114): humans punish 4-5 bots stacked on one lane.
// Applies only when the enemy team has PUSH_CAP_MIN_HUMANS..PUSH_CAP_MAX_HUMANS humans, from
// StartToPushTime (game-state time, doubled in Turbo, so 8 real min there) until
// PUSH_CAP_END_TIME (real DotaTime; Turbo uses PUSH_CAP_END_TIME_TURBO).
// If PUSH_CAP_MAX_OTHER_BOTS other allied bots already push a lane, this bot's desire for that
// lane is capped at PUSH_CAP_DESIRE. No cap when we have 1+ more heroes alive, the lane's enemy
// T3 is down, or both enemy T4s are down.
const PUSH_CAP_MIN_HUMANS = 1;
const PUSH_CAP_MAX_HUMANS = 2;
const PUSH_CAP_END_TIME = 35 * 60;
const PUSH_CAP_END_TIME_TURBO = 22 * 60;
const PUSH_CAP_MAX_OTHER_BOTS = 3;
const PUSH_CAP_DESIRE = 0.25;
const PUSHING_BOTS_CACHE_TTL = 0.5;

// Lane choice (#114/#164): WhichLaneToPush is team-wide, so it is computed once per
// PUSH_LANE_CACHE_TTL. In the early/mid game a core only gets the full push desire on that
// lane, or on its own lane when the enemy wave there is inside the first LANE_WAVE_DEEP_RATIO
// of the Ancient-to-Ancient distance on our side and no enemy hero is seen within
// LANE_WAVE_CLEAR_RADIUS of it.
const PUSH_LANE_CACHE_TTL = 1.0;
const LANE_WAVE_DEEP_RATIO = 0.4;
const LANE_WAVE_CLEAR_RADIUS = 1600;

// Glyph of Fortification lasts only a few seconds, so a pushing group waits it out next to the
// building instead of treating it like backdoor protection. Tower range is 700 plus hull sizes.
const GLYPH_CACHE_TTL = 0.25;
const GLYPH_NEAR_RADIUS = 1600; // a glyphed building this close makes the bot hold
const GLYPH_TOWER_DANGER = 880; // closer than this to a tower: step out
const GLYPH_HOLD_DISTANCE = 950; // where to wait, measured from the tower
const GLYPH_LANE_STEP = 0.005; // search step along the lane (0..1), roughly 100 units
const GLYPH_LANE_MAX_STEPS = 40;
const GLYPH_HOLD_MIN_HP = 0.3; // below this (or outnumbered) the normal retreat logic applies
const GLYPH_HOLD_FLAG_TIME = 1.0; // how long J.IsHoldingForGlyph stays true after the last hold

// Team push: one decision for the whole team, shared by every bot (all bots of a team run in one VM).
const TEAM_PUSH_TTL = 0.5;
const PUSH_FLAG_TIME = 1.0; // how long the flags other modes read stay true after the last push check
// Finishing: the enemies who are alive, or back before we get there, are too few to stop us.
// Above farm, shops, roam, Roshan, runes and a normal defence; below dodging and fleeing.
const FINISH_DESIRE = 0.92;
const FINISH_MIN_HP = 0.25; // with enemies alive, a bot this low looks after itself first
const FINISH_MARGIN = 2; // start with this many more heroes than they have; go on while we have more
const FINISH_MARGIN_MEGA = 0; // the same with all their barracks down: mega creeps do the rest
const FINISH_CLIMB_MARGIN = 15; // nobody back within this many seconds: climbing their high ground alone is fine
const FINISH_TRAVEL_SPEED = 350;
const FINISH_MAX_WALK = 6000; // farther bots use a TP scroll
const RESPAWN_SECONDS_PER_LEVEL = 3; // a low guess on purpose; bots can't read enemy respawn timers
const PING_PUSH_TIME = 30; // a human ping on an enemy building sends the bots that can reach it for this long
const PING_PUSH_RANGE = 6000;
const PING_PUSH_DESIRE = 0.9;
const ANCIENT_ATTACK_RANGE = 1600; // this close to a hittable Ancient, nothing else is worth hitting

// Holding: bots that push together keep doing so at a steady desire until there is a clear reason to stop.
const GROUP_DESIRE = 0.7; // above farm (0.6 at most), laning and runes; a real retreat or defence is higher
const GROUP_FIGHT_DESIRE = 0.4; // enemy heroes are this close: let attack and retreat modes decide
const GROUP_FIGHT_RADIUS = 900;
const GROUP_MIN_SIZE = 3;
const GROUP_JOIN_HP = 0.5;
const GROUP_STAY_HP = 0.3;
const GROUP_THERE_RADIUS = 1600; // this close to the lane front counts as being there
const GROUP_LEASH = 4000; // farther from the lane front: no longer part of the push
const GROUP_STAY_STRENGTH = 0.8; // go on until the strength ratio is below this; starting needs 1
const GROUP_LANE_TIME = 120; // rethink after this long without taking a building...
const GROUP_REST_TIME = 25; // ...and let everyone farm this long
const GROUP_ELSEWHERE_TIME = 10; // an enemy seen this recently...
const GROUP_ELSEWHERE_RADIUS = 5000; // ...and this far from the lane front cannot join in time

// Gathering (no human opponents): after laning the team picks who goes, they meet behind our wave and
// go in together. The carry joins last and one bot is left over, so the other lanes are still farmed.
const GATHER_START_TIME = 10 * 60;
const GATHER_START_TIME_TURBO = 8 * 60;
const GATHER_SIZE = 4; // 5 for the enemy base in the late game
const GATHER_MIN_LEVEL = 6;
const GATHER_TIME = 45; // give up when the group is not complete by then
const GATHER_MEMBER_BONUS = 2500; // rank bonus (distance units) for the current members
const GATHER_CARRY_PENALTY = 5000;
const GATHER_WAIT_OFFSET = 900; // meeting point, this far behind our lane front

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
let botStateCache: Record<number, CachedBotState> = {};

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
    const cached = botStateCache[botId];

    if (cached && now - cached.lastUpdate < BOT_CACHE_TTL) {
        return cached;
    }

    const location = bot.GetLocation();
    const attackRange = bot.GetAttackRange();
    const gameState = updateGameStateCache();

    botStateCache[botId] = {
        lastUpdate: now,
        botId,
        attackRange,
        location,
        hp: jmz.GetHP(bot),
        mp: jmz.GetMP(bot),
        nearbyTowers: bot.GetNearbyTowers(1200, true),
        nearbyLaneCreeps: bot.GetNearbyLaneCreeps(1200, false),
        nearbyCreeps: bot.GetNearbyCreeps(1600, true),
        attackTarget: bot.GetAttackTarget(),
        distanceToAncient: gameState.enemyAncient ? GetUnitToUnitDistance(bot, gameState.enemyAncient) : Number.POSITIVE_INFINITY,
        distanceToTargetLoc: targetLoc ? GetUnitToLocationDistance(bot, targetLoc) : 0,
    };

    return botStateCache[botId];
}

/**
 * === Objective selection stability (anti-thrash) ===
 * (kept from Lua; comments preserved)
 */
const OBJECTIVE_STICKY_TIME = 1.2; // seconds to keep current target before reconsidering
const SWITCH_SCORE_MARGIN = 0.25; // how much better (lower) the new score must be to switch
const OBJECTIVE_LEASH_RANGE = 2600; // max distance from bot to consider high-ground objectives

// Barracks ≈ 200 from T3, T4 ≈ 800 from barracks; favor inner-ring first
// Lower score is better. Priority: Barracks (melee>ranged) < T3 < T4 < Fillers
const SCORE_ANCIENT = -5; // it ends the game; CanBeAttacked is false while a tier 4 tower stands
const SCORE_PROTECTED = 3; // backdoor protected: only when nothing else is left to hit
const SCORE_BARRACKS_MELEE = 0;
const SCORE_BARRACKS_RANGED = 0.1;
const SCORE_T3 = 0.5;
const SCORE_T4 = 1.8;
// const SCORE_FILLER = 1.9;

const BASE_ANC_RADIUS = 2200;

/**
 * Add per-bot, per-lane objective memory
 * Example: ObjectiveState[playerID][lane] = { target=hUnit, lockUntil=GameTime() }
 */
type LaneState = { target?: Unit | null; lockUntil?: number };
const ObjectiveState: Record<number, Partial<Record<Lane, LaneState>>> = {};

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
 * Push-group cap helpers (#114)
 * ---------------------------------------------------------------------------*/
const LANE_PUSH_MODE: Record<Lane, BotMode> = {
    [Lane.Top]: BotMode.PushTowerTop,
    [Lane.Mid]: BotMode.PushTowerMid,
    [Lane.Bot]: BotMode.PushTowerBot,
};
// Player ids of allied bots whose active mode is each lane's push mode; shared by the team VM.
let pushingBotsCache: { t: number; ids: Record<Lane, number[]> } | null = null;
function GetPushingBotIds(lane: Lane): number[] {
    const now = DotaTime();
    if (pushingBotsCache === null || now < pushingBotsCache.t || now - pushingBotsCache.t >= PUSHING_BOTS_CACHE_TTL) {
        const ids: Record<Lane, number[]> = { [Lane.Top]: [], [Lane.Mid]: [], [Lane.Bot]: [] };
        for (let slot = 1, n = GetTeamPlayers(GetTeam()).length; slot <= n; slot++) {
            const member = GetTeamMember(slot);
            if (member !== null && member.IsBot() && member.IsAlive()) {
                const mode = member.GetActiveMode();
                if (mode === BotMode.PushTowerTop) ids[Lane.Top].push(member.GetPlayerID());
                else if (mode === BotMode.PushTowerMid) ids[Lane.Mid].push(member.GetPlayerID());
                else if (mode === BotMode.PushTowerBot) ids[Lane.Bot].push(member.GetPlayerID());
            }
        }
        pushingBotsCache = { t: now, ids };
    }
    return pushingBotsCache.ids[lane];
}

/**
 * True when PUSH_CAP_MAX_OTHER_BOTS other bots already hold this lane. A bot already pushing the
 * lane only counts the ones with a lower player id, so a group of 4+ sheds its extra members
 * instead of all of them dropping the lane at once.
 */
function IsLanePushGroupFull(bot: Unit, lane: Lane): boolean {
    const myId = bot.GetPlayerID();
    const alreadyPushing = bot.GetActiveMode() === LANE_PUSH_MODE[lane];
    let ahead = 0;
    for (const id of GetPushingBotIds(lane)) {
        if (id !== myId && (!alreadyPushing || id < myId)) ahead++;
    }
    return ahead >= PUSH_CAP_MAX_OTHER_BOTS;
}

function IsLaneT3Down(lane: Lane): boolean {
    const enemyTeam = GetOpposingTeam();
    const t3 = lane === Lane.Top ? Tower.Top3 : lane === Lane.Mid ? Tower.Mid3 : Tower.Bot3;
    return GetTower(enemyTeam, t3) === null;
}

function IsEnemyAncientExposed(): boolean {
    const enemyTeam = GetOpposingTeam();
    return GetTower(enemyTeam, Tower.Base1) === null && GetTower(enemyTeam, Tower.Base2) === null;
}

/** The push-group cap against human opponents applies on this lane now. */
function IsHumanPushCapActive(lane: Lane): boolean {
    const [nHumans] = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam());
    if (nHumans < PUSH_CAP_MIN_HUMANS || nHumans > PUSH_CAP_MAX_HUMANS) return false;
    const gameState = getGlobalGameState();
    return (
        DotaTime() <= (IsModeTurbo() ? PUSH_CAP_END_TIME_TURBO : PUSH_CAP_END_TIME) &&
        gameState.aliveAllyCount < gameState.aliveEnemyCount + 1 &&
        !IsLaneT3Down(lane) &&
        !IsEnemyAncientExposed()
    );
}

// Team-wide lane choice; WhichLaneToPush ignores its arguments.
let pushLaneCache: { t: number; lane: Lane } | null = null;
function GetTeamPushLane(bot: Unit, lane: Lane): Lane {
    const now = DotaTime();
    // Our wave dies during glyph and the lane front jumps back, which could flip the choice
    // and send the group to another lane. Keep the lane until the glyph ends.
    if (pushLaneCache !== null && GetPushingBotIds(pushLaneCache.lane).length > 0 && GetGlyphedEnemyBuildings().length > 0) {
        return pushLaneCache.lane;
    }
    if (pushLaneCache === null || now < pushLaneCache.t || now - pushLaneCache.t >= PUSH_LANE_CACHE_TTL) {
        pushLaneCache = { t: now, lane: WhichLaneToPush(bot, lane) };
    }
    return pushLaneCache.lane;
}

/* -----------------------------------------------------------------------------
 * Team push
 * ---------------------------------------------------------------------------*/
type TeamPush = {
    t: number;
    lane: Lane;
    finish: boolean;
    ids: number[]; // player ids of the bots in the group; empty when there is none
    tier: number; // enemy building tier of the lane when the group took it
    since: number;
    restUntil: number;
    pinged: boolean; // a human asked for this push
    gather: boolean; // the team picks the members; otherwise only bots already pushing count
    go: boolean; // enough of them are at the lane front
    goTime: number; // last time go was true, or when the group was formed
};
let teamPush: TeamPush | null = null;

// When each dead enemy was first seen dead
const enemyDeadSince: Record<number, number> = {};

/** Enemies alive now or, by a low guess of the respawn time, back within the given seconds. */
function CountEnemiesWithin(seconds: number): number {
    const now = DotaTime();
    let count = 0;
    for (const id of GetTeamPlayers(GetOpposingTeam())) {
        if (IsHeroAlive(id)) {
            enemyDeadSince[id] = -1;
            count++;
        } else {
            if ((enemyDeadSince[id] ?? -1) < 0) enemyDeadSince[id] = now;
            const respawn = GetHeroLevel(id) * RESPAWN_SECONDS_PER_LEVEL * (IsModeTurbo() ? 0.5 : 1);
            if (enemyDeadSince[id] + respawn - now <= seconds) count++;
        }
    }
    return count;
}

function HasMegaCreeps(): boolean {
    return [Lane.Top, Lane.Mid, Lane.Bot].every(lane => !jmz.Utils.IsAnyBarracksOnLaneAlive(true, lane));
}

/** Our Ancient is being hit and would fall before theirs. A few creeps don't count: a bot leaving the base clears them. */
function IsLosingBaseRace(): boolean {
    const gameState = getGlobalGameState();
    const ours = gameState.ourAncient;
    const theirs = gameState.enemyAncient;
    if (ours === null || ours.IsInvulnerable()) return false;
    const loc = ours.GetLocation();
    if (jmz.Utils.CountEnemyHeroesNear(loc, BASE_ANC_RADIUS) === 0) {
        const creeps = updateUnitStateCache().enemyCreeps.filter(c => jmz.IsValid(c) && GetUnitToLocationDistance(c, loc) <= 900);
        if (creeps.length < 4) return false;
    }
    const theirHp = theirs !== null && !theirs.IsInvulnerable() ? theirs.GetHealth() / theirs.GetMaxHealth() : 1;
    return ours.GetHealth() / ours.GetMaxHealth() < theirHp;
}

/** A human ally just pinged a place away from this lane front. */
function IsHumanCallingElsewhere(front: Vector): boolean {
    const [human, ping] = jmz.GetHumanPing();
    return (
        human !== null &&
        ping !== null &&
        ping !== undefined &&
        ping.location &&
        ping.time !== 0 &&
        GameTime() - ping.time < pingTimeDelta &&
        GetLocationToLocationDistance(ping.location, front) > 3000
    );
}

// A human ping on an enemy building
let pingPush: { lane: Lane; until: number } | null = null;
function UpdatePingPush(): void {
    const gameState = getGlobalGameState();
    const [human, ping] = jmz.GetHumanPing();
    if (human !== null && ping !== null && ping !== undefined && ping.time !== 0) {
        const [isPinged, pingedLane] = jmz.IsPingCloseToValidTower(gameState.enemyTeam, ping, 700, pingTimeDelta);
        if (isPinged) {
            let lane = pingedLane as Lane;
            // Ancient and tier 4 towers belong to no lane: take the one that is furthest open
            if (gameState.enemyAncient !== null && GetUnitToLocationDistance(gameState.enemyAncient, ping.location) < 1500) {
                for (const other of [Lane.Top, Lane.Mid, Lane.Bot]) {
                    if (GetLaneBuildingTier(other) > GetLaneBuildingTier(lane)) lane = other;
                }
            }
            pingPush = { lane, until: DotaTime() + PING_PUSH_TIME };
            return;
        }
    }
    if (pingPush !== null && (DotaTime() > pingPush.until || IsHumanCallingElsewhere(GetLaneFrontLocation(gameState.team, pingPush.lane, 0)))) pingPush = null;
}

/** The lane to end the game on, or null. Only lanes whose tier 1 and 2 towers are gone. */
function GetFinishLane(wasFinishing: boolean, oldLane: Lane): Lane | null {
    const gameState = getGlobalGameState();
    const enemyAncient = gameState.enemyAncient;
    if (enemyAncient === null || IsLosingBaseRace()) return null;
    const margin = (HasMegaCreeps() ? FINISH_MARGIN_MEGA : FINISH_MARGIN) - (wasFinishing ? 1 : 0);

    let best: Lane | null = null;
    let bestScore = Number.POSITIVE_INFINITY;
    for (const lane of [Lane.Top, Lane.Mid, Lane.Bot]) {
        if (GetLaneBuildingTier(lane) < 3) continue;
        const front = GetLaneFrontLocation(gameState.team, lane, 0);
        if (IsHumanCallingElsewhere(front)) continue;
        let heroes = 0;
        let walk = 0;
        for (let slot = 1, n = GetTeamPlayers(gameState.team).length; slot <= n; slot++) {
            const member = GetTeamMember(slot);
            if (member === null || !member.IsAlive() || jmz.GetHP(member) < FINISH_MIN_HP) continue;
            const dist = GetUnitToLocationDistance(member, front);
            if (!member.IsBot() && dist > 4000) continue; // humans decide for themselves
            heroes++;
            walk += Math.min(dist, FINISH_MAX_WALK);
        }
        if (heroes === 0) continue;
        const arrive = walk / heroes / FINISH_TRAVEL_SPEED + 10;
        const enemies = CountEnemiesWithin(wasFinishing ? 0 : arrive);
        if (enemies > 0 && heroes < enemies + margin) continue;
        // Close to their Ancient and close to us
        let score = walk / heroes + 1.5 * GetUnitToLocationDistance(enemyAncient, front);
        if (wasFinishing && lane === oldLane) score *= 0.7;
        if (score < bestScore) {
            best = lane;
            bestScore = score;
        }
    }
    return best;
}

/** Enemies our Ancient can't be left alone with: two heroes next to it, or one that can already hit it. */
function IsBaseInDanger(): boolean {
    const ours = getGlobalGameState().ourAncient;
    if (ours === null) return false;
    const enemies = jmz.Utils.CountEnemyHeroesNear(ours.GetLocation(), BASE_ANC_RADIUS);
    return enemies >= 2 || (enemies === 1 && !ours.IsInvulnerable());
}

/** Level times health; enemies count as full health. */
function GetGroupStrength(level: number, hp: number): number {
    return level * (0.4 + 0.6 * hp);
}

/** Bots the team may call to a push. Members stay unless they have something urgent to do. */
function CanJoinGroup(member: Unit, wasMember: boolean): boolean {
    return (
        member.GetLevel() >= GATHER_MIN_LEVEL &&
        !jmz.IsDoingRoshan(member) &&
        !jmz.IsDoingTormentor(member) &&
        (wasMember || !jmz.IsRetreating(member)) &&
        !(jmz.IsDefending(member) && member.GetActiveModeDesire() > GROUP_DESIRE)
    );
}

/** Who pushes together on push.lane. Fills push.ids, or leaves it empty when they are too few for the enemies there. */
function FillGroup(push: TeamPush, old: TeamPush, maxSize: number): void {
    const gameState = getGlobalGameState();
    const front = GetLaneFrontLocation(gameState.team, push.lane, 0);
    const isNew = old.ids.length === 0;
    const bots: { member: Unit; dist: number; rank: number }[] = [];
    let size = 0; // humans at the lane front count, far ones don't
    let nThere = 0;
    let strength = 0;
    const count = (member: Unit, dist: number) => {
        size++;
        if (dist <= GROUP_THERE_RADIUS) nThere++;
        strength += GetGroupStrength(member.GetLevel(), jmz.GetHP(member));
    };
    for (let slot = 1, n = GetTeamPlayers(gameState.team).length; slot <= n; slot++) {
        const member = GetTeamMember(slot);
        if (member === null || !member.IsAlive()) continue;
        const dist = GetUnitToLocationDistance(member, front);
        if (!member.IsBot()) {
            if (dist <= GROUP_THERE_RADIUS) count(member, dist);
            continue;
        }
        const wasMember = old.ids.includes(member.GetPlayerID());
        if (jmz.GetHP(member) < (wasMember ? GROUP_STAY_HP : GROUP_JOIN_HP)) continue;
        if (push.pinged) {
            if (dist > PING_PUSH_RANGE) continue;
        } else if (push.gather) {
            if (!CanJoinGroup(member, wasMember)) continue;
        } else if (dist > GROUP_LEASH || (!wasMember && member.GetActiveMode() !== LANE_PUSH_MODE[push.lane])) continue;
        const rank = dist - (wasMember ? GATHER_MEMBER_BONUS : 0) + (jmz.GetPosition(member) === 1 ? GATHER_CARRY_PENALTY : 0);
        bots.push({ member, dist, rank });
    }
    bots.sort((a, b) => a.rank - b.rank);
    const ids: number[] = [];
    for (const { member, dist } of bots) {
        if (size >= maxSize) break;
        ids.push(member.GetPlayerID());
        count(member, dist);
    }

    // Enemies at the lane front, and how many could still show up there
    let nEnemies = 0;
    let nMayCome = 0;
    let enemyStrength = 0;
    for (const id of GetTeamPlayers(gameState.enemyTeam)) {
        if (!IsHeroAlive(id)) continue;
        const info = GetHeroLastSeenInfo(id);
        const seen = info !== null && info !== undefined ? info[0] : null;
        const recent = seen !== null && seen !== undefined && seen.time_since_seen < GROUP_ELSEWHERE_TIME;
        const dist = recent ? GetLocationToLocationDistance(seen!.location, front) : 0;
        if (recent && dist <= 2000) {
            nEnemies++;
            enemyStrength += GetGroupStrength(GetHeroLevel(id), 1);
        }
        if (!recent || dist < GROUP_ELSEWHERE_RADIUS) nMayCome++;
    }

    const wasGoing = !isNew && old.go;
    if (push.pinged) {
        // The human takes the decision; only don't walk into clearly more enemies
        push.go = true;
        if (size >= nEnemies - 1) push.ids = ids;
        return;
    }
    const needed = Math.max(Math.min(GROUP_MIN_SIZE, Math.max(2, nMayCome)), wasGoing ? nEnemies - 1 : nEnemies);
    if (size < needed || strength < enemyStrength * (wasGoing ? GROUP_STAY_STRENGTH : 1)) return;
    push.go = nThere >= needed;
    if (push.go) push.goTime = push.t;
    if (push.go || push.gather) push.ids = ids;
}

/** The team's current push. */
function GetTeamPush(bot: Unit): TeamPush {
    const now = DotaTime();
    if (teamPush !== null && now >= teamPush.t && now - teamPush.t < TEAM_PUSH_TTL) return teamPush;
    const old = teamPush;
    const finishLane = GetFinishLane(old !== null && old.finish, old !== null ? old.lane : Lane.Mid);
    const push: TeamPush = {
        t: now,
        lane: finishLane ?? Lane.Mid,
        finish: finishLane !== null,
        ids: [],
        tier: 0,
        since: now,
        restUntil: old !== null ? old.restUntil : -1,
        pinged: false,
        gather: false,
        go: false,
        goTime: now,
    };
    teamPush = push;
    UpdatePingPush();
    if (push.finish || old === null) return push;

    if (pingPush !== null && !IsBaseInDanger()) {
        push.lane = pingPush.lane;
        push.pinged = true;
        FillGroup(push, old, 5);
        if (push.ids.length > 0) return push;
        push.pinged = false;
    }

    const gameState = getGlobalGameState();
    const [nHumans] = jmz.Utils.NumHumanBotPlayersInTeam(gameState.enemyTeam);
    if (now < push.restUntil || IsBaseInDanger() || (nHumans > 0 && gameState.currentTime <= StartToPushTime)) return push;

    push.gather = nHumans === 0 && now >= (IsModeTurbo() ? GATHER_START_TIME_TURBO : GATHER_START_TIME);
    if (old.ids.length > 0) {
        push.lane = old.lane;
        push.tier = GetLaneBuildingTier(old.lane);
        push.goTime = old.goTime;
        if (push.tier === old.tier) push.since = old.since;
        if (now - push.since > GROUP_LANE_TIME || now - push.goTime > GATHER_TIME) {
            push.restUntil = now + GROUP_REST_TIME;
            return push;
        }
    } else {
        // Join a lane some bots already push; otherwise the team's push lane
        for (const lane of [Lane.Top, Lane.Bot]) {
            if (GetPushingBotIds(lane).length > GetPushingBotIds(push.lane).length) push.lane = lane;
        }
        if (GetPushingBotIds(push.lane).length < 2) {
            if (!push.gather) return push;
            push.lane = GetTeamPushLane(bot, push.lane);
        }
        push.tier = GetLaneBuildingTier(push.lane);
    }
    if (IsHumanCallingElsewhere(GetLaneFrontLocation(gameState.team, push.lane, 0))) return push;
    const bBase = gameState.isLateGame && push.tier >= 3;
    FillGroup(push, old, push.gather ? (bBase ? 5 : GATHER_SIZE) : IsHumanPushCapActive(push.lane) ? PUSH_CAP_MAX_OTHER_BOTS : 5);
    return push;
}

/** The team is ending the game on this lane: ignore towers' and creeps' small threats, hit buildings. */
function IsFinishing(lane: Lane): boolean {
    return teamPush !== null && teamPush.finish && teamPush.lane === lane;
}

/** Enemy wave on this lane is deep toward our Ancient and no enemy hero is seen near it. */
function IsEnemyWaveDeepAndUnguarded(vEnemyFront: Vector, ourAncient: Unit, enemyAncient: Unit | null): boolean {
    if (enemyAncient === null) return false;
    const dOurs = GetUnitToLocationDistance(ourAncient, vEnemyFront);
    const dTheirs = GetUnitToLocationDistance(enemyAncient, vEnemyFront);
    if (dOurs > LANE_WAVE_DEEP_RATIO * (dOurs + dTheirs)) return false;
    return getCachedEnemiesNearLoc(vEnemyFront, LANE_WAVE_CLEAR_RADIUS).length === 0;
}

/* -----------------------------------------------------------------------------
 * Desire core
 * ---------------------------------------------------------------------------*/
export function GetPushDesireHelper(bot: Unit, lane: Lane): BotModeDesire {
    // Keep the intent: avoid pushing too early or when other team jobs override.
    if ((bot as any).laneToPush == null) (bot as any).laneToPush = lane;

    // Update global caches
    autoCleanupCache();
    const gameState = getGlobalGameState();
    const locationState = getGlobalLocationState();
    // const unitState = updateUnitStateCache(); // Not used in this function

    let nMaxDesire = 0.82;
    const nSearchRange = 2000;
    const botActiveMode = bot.GetActiveMode();
    const nModeDesire = bot.GetActiveModeDesire();
    const bMyLane = bot.GetAssignedLane() === lane;
    const isMidOrEarlyGame = gameState.isEarlyGame || gameState.isMidGame;

    hEnemyAncient = gameState.enemyAncient;

    // Current, LOCAL threat picture around the bot (not reused across Think)
    const alliesHere = getCachedAlliesNearLoc(bot.GetLocation(), 1600);
    const enemiesHere = getCachedEnemiesNearLoc(bot.GetLocation(), 1600);

    // --- End the game while we can ---
    const push = GetTeamPush(bot);
    const bInGroup = push.ids.includes(bot.GetPlayerID());
    (bot as any).finishUntil = push.finish ? DotaTime() + PUSH_FLAG_TIME : null;
    (bot as any).pushHoldUntil = push.finish || bInGroup ? DotaTime() + PUSH_FLAG_TIME : null;
    if (push.finish && (jmz.GetHP(bot) >= FINISH_MIN_HP || gameState.aliveEnemyCount === 0)) {
        if (lane !== push.lane) return BotModeDesire.VeryLow;
        // Enemies close and not clearly outnumbered: fight them first
        const closeEnemies = getCachedEnemiesNearLoc(bot.GetLocation(), GROUP_FIGHT_RADIUS).length;
        return (alliesHere.length < 2 * closeEnemies ? GROUP_FIGHT_DESIRE : FINISH_DESIRE) as BotModeDesire;
    }

    // --- In a group push: stay in it. GetTeamPush decides when it ends ---
    if (bInGroup) {
        if (lane !== push.lane) return BotModeDesire.VeryLow;
        const bFighting = getCachedEnemiesNearLoc(bot.GetLocation(), GROUP_FIGHT_RADIUS).length > 0;
        return (push.pinged ? PING_PUSH_DESIRE : bFighting ? GROUP_FIGHT_DESIRE : GROUP_DESIRE) as BotModeDesire;
    }

    // The team has its group: the others farm and keep the other lanes
    if (push.gather && push.ids.length > 0) return BotModeDesire.VeryLow;

    // --- Strong base-defense gate for push ---
    const team = gameState.team;
    const ourAncient = gameState.ourAncient;
    // If Ancient under direct pressure → strongly deprioritize pushes
    if (IsBaseInDanger()) return BotModeDesire.ExtraLow;

    // Customize.Force_Group_Push_Level: 2 = late game, 3 = after laning, a bot joins a lane two
    // other bots are already pushing, even from far away (the alone and deep-push gates below).
    const nGroupLevel = jmz.GetGroupPushLevel();
    const bJoinGroup =
        ((nGroupLevel >= 2 && gameState.isLateGame) || (nGroupLevel >= 3 && !jmz.IsInLaningPhase())) &&
        GetPushingBotIds(lane).filter(id => id !== bot.GetPlayerID()).length >= 2;

    // --- Push safety gates ---
    // Never push alone when 3+ enemies alive
    if (alliesHere.length <= 1 && gameState.aliveEnemyCount >= 3 && !bJoinGroup) {
        return BotModeDesire.None;
    }
    // Never push with 2+ hero count disadvantage
    if (gameState.aliveAllyCount <= gameState.aliveEnemyCount - 2) {
        return BotModeDesire.None;
    }
    // Don't push deep (past T2 toward enemy base) when alone or outnumbered
    const enemyFountain = gameState.team === Team.Radiant ? DireFountainTpPoint : RadiantFountainTpPoint;
    const laneFront = GetLaneFrontLocation(gameState.team, lane, 0);
    if (GetLocationToLocationDistance(laneFront, enemyFountain) < 5000) {
        // A joining bot counts the group at the lane front, not the allies around itself.
        const nAlliesForDeep = bJoinGroup ? getCachedAlliesNearLoc(laneFront, 1600).filter(u => u !== bot).length + 1 : alliesHere.length;
        // One more than the living enemies, 3 at most
        if (nAlliesForDeep < Math.min(3, gameState.aliveEnemyCount + 1) || gameState.aliveAllyCount < gameState.aliveEnemyCount) {
            nMaxDesire = math.min(nMaxDesire, 0.08);
        }
    }
    // Reduce desire when low HP
    if (jmz.GetHP(bot) < 0.5) {
        nMaxDesire = math.min(nMaxDesire, 0.25);
    }
    // Caution when all enemies alive and no advantage
    if (gameState.aliveEnemyCount >= 5 && gameState.aliveAllyCount <= gameState.aliveEnemyCount) {
        nMaxDesire = math.min(nMaxDesire, 0.41);
    }
    // Cap push desire when enemy heroes are very close — bot should fight, not push
    const closeEnemies = getCachedEnemiesNearLoc(bot.GetLocation(), 900);
    if (closeEnemies.length > 0 && alliesHere.length >= closeEnemies.length) {
        nMaxDesire = math.min(nMaxDesire, 0.3);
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
    const currentTime = gameState.currentTime;

    // Ignore push if someone just pinged "defend" recently
    (jmz.Utils as any)["GameStates"] = (jmz.Utils as any)["GameStates"] || {};
    (jmz.Utils as any)["GameStates"]["defendPings"] = (jmz.Utils as any)["GameStates"]["defendPings"] || { pingedTime: GameTime() };
    if (GameTime() - (jmz.Utils as any)["GameStates"]["defendPings"].pingedTime <= 5.0) {
        return BotModeDesire.None;
    }

    // Early laning rules & neutral objectives that override pushing
    if (
        (!bMyLane && jmz.IsCore(bot) && jmz.IsInLaningPhase()) ||
        (jmz.IsDoingRoshan(bot) && jmz.GetAlliesNearLoc(locationState.roshanLocation, 2800).length >= 3) ||
        (isMidOrEarlyGame &&
            (jmz.GetAlliesNearLoc(locationState.tormentorLocation, 1600).length >= 3 || jmz.GetAlliesNearLoc(locationState.tormentorWaitingLocation, 2500).length >= 3))
    ) {
        return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
    }

    // If a team member is still very low level, hold pushes entirely
    for (let i = 1; i <= GetTeamPlayers(team).length; i++) {
        const member = GetTeamMember(i);
        if (member !== null && member.GetLevel() < 6) {
            return BotModeDesire.None;
        }
    }

    // Human opponents → delay high-commit pushes before a certain time
    const [nH] = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam());
    if (nH > 0 && currentTime <= StartToPushTime) {
        return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
    }

    // If we are actively defending, cap the max desire slightly lower
    if (jmz.IsDefending(bot) && nModeDesire >= 0.8) {
        nMaxDesire = 0.75;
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

    // If close to enemy Ancient and it is hittable, prioritize it proportionally to HP
    if (
        hEnemyAncient &&
        GetUnitToUnitDistance(bot, hEnemyAncient) < nSearchRange * 0.5 &&
        jmz.CanBeAttacked(hEnemyAncient) &&
        !bot.WasRecentlyDamagedByAnyHero(1) &&
        jmz.GetHP(bot) > 0.5 &&
        !HasBackdoorProtect(hEnemyAncient)
    ) {
        // PushThink attacks it
        return RemapValClamped(jmz.GetHP(bot), 0, 0.5, BotModeDesire.None, 0.98) as BotModeDesire;
    }

    // Human opponents → cap 4th+ bot on one lane in the mid game (#114). Cheap checks first.
    // After the nMaxDesire assignments above so they cannot lift the cap; the early hold above
    // already returned before StartToPushTime.
    if (IsHumanPushCapActive(lane) && IsLanePushGroupFull(bot, lane)) {
        nMaxDesire = math.min(nMaxDesire, PUSH_CAP_DESIRE);
    }

    // Decide which lane to push; consider mid early, ally proximity, etc.
    const pushLane = GetTeamPushLane(bot, lane);
    const isCurrentLanePushLane = pushLane === lane;
    const bCore = jmz.IsCore(bot);

    // Enhanced group push logic - more aggressive when team has advantages.
    // Early/mid game cores follow the team's lane too; their own lane only when its enemy wave
    // is deep on our side with no enemy heroes around it.
    if (
        (!bCore && isCurrentLanePushLane) ||
        (bCore &&
            ((jmz.IsLateGame() && isCurrentLanePushLane) ||
                (isMidOrEarlyGame && (isCurrentLanePushLane || (bMyLane && IsEnemyWaveDeepAndUnguarded(vEnemyLaneFrontLocation, ourAncient!, gameState.enemyAncient))))))
    ) {
        // More flexible conditions for allowing pushes when team has advantages

        // Allow pushes more easily when we have significant advantages
        const allowNumbers =
            eAliveCount === 0 ||
            aAliveCoreCount >= eAliveCoreCount ||
            (aAliveCoreCount >= 1 && aAliveCount >= eAliveCount + 2) ||
            // New: Allow pushes with networth advantage even if slightly outnumbered
            (networthAdvantage > 8000 && aAliveCount >= eAliveCount - 1) ||
            // New: Allow pushes with level advantage
            (levelAdvantage > 2 && aAliveCount >= eAliveCount - 1);

        if (allowNumbers) {
            // Aegis bonus
            if (gameState.hasAegis) {
                nPushDesire = nPushDesire + 0.3;
            }

            // Enhanced networth advantage calculation - more aggressive scaling
            if (aAliveCount >= eAliveCount - 1) {
                // Allow even when slightly outnumbered
                const networthBonus = RemapValClamped(networthAdvantage, 3000, 20000, 0.0, 1.5);
                nPushDesire = nPushDesire + networthBonus;
            }

            // New: Level advantage bonus
            if (levelAdvantage > 0) {
                const levelBonus = RemapValClamped(levelAdvantage, 0, 8, 0.0, 0.8);
                nPushDesire = nPushDesire + levelBonus;
            }

            // New: Group size advantage bonus
            if (aAliveCount > eAliveCount) {
                const groupBonus = RemapValClamped(aAliveCount - eAliveCount, 1, 3, 0.1, 0.4);
                nPushDesire = nPushDesire + groupBonus;
            }

            return RemapValClamped(nPushDesire * jmz.GetHP(bot), 0, 1, 0, nMaxDesire) as BotModeDesire;
        }
    }

    // Default: prefer mid as the soft fallback
    return lane === Lane.Mid ? BotModeDesire.VeryLow : (BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire);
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
function UnitIsT3(u: Unit): boolean {
    return u === GetTower(GetOpposingTeam(), Tower.Top3) || u === GetTower(GetOpposingTeam(), Tower.Mid3) || u === GetTower(GetOpposingTeam(), Tower.Bot3);
}
function UnitIsT4(u: Unit): boolean {
    return (
        u === GetTower(GetOpposingTeam(), Tower.Base1) || u === GetTower(GetOpposingTeam(), Tower.Base2) || GetUnitToUnitDistance(u, GetAncient(GetOpposingTeam())) < 500
    );
}
// function UnitIsFiller(u: Unit): boolean {
//     // Fillers/other inner-base buildings, exclude barracks/towers
//     return jmz.IsValidBuilding(u) && !UnitIsBarracks(u) && !UnitIsT3(u) && !UnitIsT4(u);
// }

/**
 * Compute a score for an objective; lower is better.
 * Base priority + mild distance terms; prefer closer to the bot and to approach targetLoc.
 */
function ObjectiveScore(bot: Unit, u: Unit | null, targetLoc?: Vector | null): number {
    if (!UnitIsValidObjective(u)) return Number.POSITIVE_INFINITY;
    // Backdoor protection heals faster than one or two heroes can hit: wait for the wave instead
    const isProtected = HasBackdoorProtect(u);
    if (isProtected && !(teamPush !== null && teamPush.finish && getCachedAlliesNearLoc(bot.GetLocation(), 1600).length >= 3)) return Number.POSITIVE_INFINITY;

    const base =
        (u === GetAncient(GetOpposingTeam()) && SCORE_ANCIENT) ||
        (UnitIsMeleeBarracks(u) && SCORE_BARRACKS_MELEE) ||
        (UnitIsRangedBarracks(u) && SCORE_BARRACKS_RANGED) ||
        (UnitIsT3(u) && SCORE_T3) ||
        // (UnitIsFiller(u) && SCORE_FILLER) ||
        (UnitIsT4(u) && SCORE_T4) ||
        2.0; // anything unknown → worst

    const dBot = GetUnitToUnitDistance(bot, u);
    if (dBot > OBJECTIVE_LEASH_RANGE) return Number.POSITIVE_INFINITY;

    // Distance nudges (kept light so priority dominates)
    const d1 = dBot / 2000.0; // 0 .. ~1.3
    const d2 = targetLoc ? GetUnitToLocationDistance(u, targetLoc) / 2500.0 : 0;

    return base + 0.35 * d1 + 0.2 * d2 + (isProtected ? SCORE_PROTECTED : 0);
}

/** Decide whether to keep current target or switch to a better one */
function SelectOrStickHGTarget(bot: Unit, lane: Lane, targetLoc?: Vector | null): Unit | null {
    const pid = bot.GetPlayerID();
    ObjectiveState[pid] = ObjectiveState[pid] || {};
    ObjectiveState[pid][lane] = ObjectiveState[pid][lane] || {};

    const state = ObjectiveState[pid][lane] as LaneState;
    const now = GameTime();
    // A locked building can fall before the lock ends
    const current = state.target && jmz.IsValidBuilding(state.target) ? state.target : null;

    // Respect stickiness if current is valid
    if (current && now < (state.lockUntil ?? 0)) {
        return current;
    }
    // if (current && UnitIsValidObjective(current) && now < (state.lockUntil ?? 0)) {
    //     return current;
    // }

    const currentScore = current ? ObjectiveScore(bot, current, targetLoc) : Number.POSITIVE_INFINITY;

    // Scan candidates
    const unitState = updateUnitStateCache();
    let best: Unit | null = null;
    let bestScore = Number.POSITIVE_INFINITY;
    for (const b of unitState.enemyBuildings) {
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
    //   print("WhichLaneToPush for: ", bot.GetUnitName(), lane);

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

    // Prefer lanes with lower-tier outer buildings first. Start mid slightly.
    const topTier = GetLaneBuildingTier(Lane.Top);
    const midTier = GetLaneBuildingTier(Lane.Mid);
    const botTier = GetLaneBuildingTier(Lane.Bot);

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

    if (topLaneScore < midLaneScore && topLaneScore < botLaneScore) return Lane.Top;
    if (midLaneScore < topLaneScore && midLaneScore < botLaneScore) return Lane.Mid;
    if (botLaneScore < topLaneScore && botLaneScore < midLaneScore) return Lane.Bot;

    return Lane.Mid;
}

/* -----------------------------------------------------------------------------
 * Enemy glyph
 * ---------------------------------------------------------------------------*/

// Enemy buildings under glyph right now; shared by the team VM, empty almost all game.
let glyphCache: { t: number; buildings: Unit[] } | null = null;
function GetGlyphedEnemyBuildings(): Unit[] {
    const now = DotaTime();
    if (glyphCache === null || now < glyphCache.t || now - glyphCache.t >= GLYPH_CACHE_TTL) {
        const buildings = GetUnitList(UnitType.EnemyBuildings).filter(b => jmz.IsValidBuilding(b) && b.HasModifier("modifier_fountain_glyph"));
        glyphCache = { t: now, buildings };
    }
    return glyphCache.buildings;
}

/**
 * True while the bot should wait out a nearby glyph: not hurt and not outnumbered. Also keeps
 * bot.glyphHoldUntil (read by J.IsHoldingForGlyph) current, and clears it once this turns false.
 */
function UpdateGlyphHold(bot: Unit): boolean {
    const glyphed = GetGlyphedEnemyBuildings();
    if (glyphed.length > 0) {
        const botState = updateBotStateCache(bot);
        if (
            botState.hp >= GLYPH_HOLD_MIN_HP &&
            glyphed.some(b => jmz.IsValidBuilding(b) && GetUnitToUnitDistance(bot, b) <= GLYPH_NEAR_RADIUS) &&
            getCachedAlliesNearLoc(botState.location, 1600).length >= getCachedEnemiesNearLoc(botState.location, 1600).length
        ) {
            (bot as any).glyphHoldUntil = DotaTime() + GLYPH_HOLD_FLAG_TIME;
            return true;
        }
    }
    (bot as any).glyphHoldUntil = null;
    return false;
}

/** In tower range and the tower is shooting (or just shot) the bot */
function IsUnderTowerFire(bot: Unit): boolean {
    const tower = updateBotStateCache(bot).nearbyTowers[0];
    return (
        jmz.IsValidBuilding(tower) && GetUnitToUnitDistance(bot, tower) < GLYPH_TOWER_DANGER && (tower.GetAttackTarget() === bot || bot.WasRecentlyDamagedByTower(2.0))
    );
}

/** First point down the lane, from the tower toward our side, that is GLYPH_HOLD_DISTANCE from every tower */
function GetGlyphHoldLocation(lane: Lane, towers: Unit[], ourAncient: Unit | null, enemyAncient: Unit | null): Vector {
    const towerLoc = towers[0].GetLocation();
    if (ourAncient !== null && enemyAncient !== null) {
        // Compare the two Ancients instead of assuming which end of the lane is 0.
        const ourEnd = GetAmountAlongLane(lane, ourAncient.GetLocation()).amount;
        const enemyEnd = GetAmountAlongLane(lane, enemyAncient.GetLocation()).amount;
        const step = ourEnd < enemyEnd ? -GLYPH_LANE_STEP : GLYPH_LANE_STEP;
        let amount = GetAmountAlongLane(lane, towerLoc).amount;
        for (let i = 0; i < GLYPH_LANE_MAX_STEPS; i++) {
            amount += step;
            if (amount < 0 || amount > 1) break;
            const loc = GetLocationAlongLane(lane, amount);
            if (!towers.some(t => GetUnitToLocationDistance(t, loc) < GLYPH_HOLD_DISTANCE)) return loc;
        }
    }
    // No usable lane point (e.g. a base tower far off the lane): straight toward our lane front.
    const frontDistance = GetUnitToLocationDistance(towers[0], GetLaneFrontLocation(GetTeam(), lane, 0));
    const laneLoc = GetLaneFrontLocation(GetTeam(), lane, frontDistance < GLYPH_HOLD_DISTANCE ? -(frontDistance + GLYPH_HOLD_DISTANCE) : 0);
    return GetOffsetLocationTowardsTargetLocation(towerLoc, laneLoc, GLYPH_HOLD_DISTANCE);
}

/**
 * Act while UpdateGlyphHold is true: fight heroes if favorable, clear creeps that can be hit from
 * outside tower range, otherwise wait just outside tower range.
 */
function HoldForGlyph(bot: Unit, lane: Lane, underTowerFire: boolean): void {
    const now = DotaTime();
    const botState = updateBotStateCache(bot);
    const attackRange = botState.attackRange;
    const towers = botState.nearbyTowers.filter(t => jmz.IsValidBuilding(t));
    const enemiesHere = getCachedEnemiesNearLoc(botState.location, 1600);

    // Would the bot still be outside tower range where it stops to attack u?
    const staysOutside = (u: Unit) => {
        const stopLoc = jmz.IsInRange(bot, u, attackRange) ? bot.GetLocation() : GetOffsetLocationTowardsTargetLocation(u.GetLocation(), bot.GetLocation(), attackRange);
        return !towers.some(t => GetUnitToLocationDistance(t, stopLoc) < GLYPH_TOWER_DANGER);
    };

    // Enemy heroes, lowest HP first. Under tower fire only to finish one off.
    if (enemiesHere.length > 0 && botState.hp > 0.5 && jmz.WeAreStronger(bot, 1600)) {
        let target: Unit | null = null;
        for (const enemy of enemiesHere) {
            if (
                jmz.IsValidHero(enemy) &&
                (jmz.IsInRange(bot, enemy, attackRange + 50) || (jmz.IsInRange(bot, enemy, attackRange + 400) && staysOutside(enemy))) &&
                (!underTowerFire || jmz.CanKillTarget(enemy, bot.GetAttackDamage() * 2, DamageType.Physical)) &&
                jmz.CanBeAttacked(enemy) &&
                (target === null || enemy.GetHealth() < target.GetHealth())
            ) {
                target = enemy;
            }
        }
        if (target !== null) {
            bot.Action_AttackUnit(target, true);
            return;
        }
    }

    // Enemy creeps (glyphed ones fail CanBeAttacked)
    const enemyTeam = GetOpposingTeam();
    for (const creep of botState.nearbyCreeps) {
        if (jmz.IsValid(creep) && creep.GetTeam() === enemyTeam && jmz.IsInRange(bot, creep, attackRange + 500) && staysOutside(creep) && jmz.CanBeAttacked(creep)) {
            bot.Action_AttackUnit(creep, true);
            return;
        }
    }

    // Wait. Small moves also replace a leftover attack order on the glyphed building.
    if (now >= ((bot as any).glyphHoldMoveTime ?? 0)) {
        const gameState = getGlobalGameState();
        const holdLoc = towers.length > 0 ? GetGlyphHoldLocation(lane, towers, gameState.ourAncient, gameState.enemyAncient) : botState.location;
        bot.Action_MoveToLocation(add(holdLoc, RandomVector(60)));
        (bot as any).glyphHoldMoveTime = now + 0.5;
    }
}

/* -----------------------------------------------------------------------------
 * Think loop
 * ---------------------------------------------------------------------------*/
let fNextMovementTime = 0;

export function PushThink(bot: Unit, lane: Lane): void {
    const now = DotaTime();

    // Before the gates below: they return early while the bot runs or attacks, and the hold flag
    // must not expire on the way to the hold point.
    const wasHolding = ((bot as any).glyphHoldUntil ?? 0) > now;
    const holdForGlyph = UpdateGlyphHold(bot);

    // 1) baseline action gates
    if (jmz.CanNotUseAction(bot)) return;
    // Enemy glyph: hold next to the building until it ends. Act at once when it starts (the last
    // order may still be running at the tower) and when the tower shoots us.
    if (holdForGlyph) {
        const underTowerFire = IsUnderTowerFire(bot);
        if (wasHolding && !underTowerFire && jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "push")) return;
        HoldForGlyph(bot, lane, underTowerFire);
        return;
    }
    if (jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "push")) return;

    // Update global caches
    autoCleanupCache();
    const gameState = getGlobalGameState();
    const locationState = getGlobalLocationState();

    // 2) Use cached bot state instead of fresh calculations
    const botState = updateBotStateCache(bot);
    const botLocation = botState.location;

    // Use global cached threat picture
    const alliesHere = getCachedAlliesNearLoc(botLocation, 1600);
    const enemiesHere = getCachedEnemiesNearLoc(botLocation, 1600);

    // 3) Build a lane-front offset depending on our HP and attack range
    const botAttackRange = botState.attackRange;
    const botHp = botState.hp;
    let fDeltaFromFront =
        Math.min(botHp, 0.7) * 800 -
        500 + // healthier → stand a bit closer
        RemapValClamped(botAttackRange, 300, 700, 0, -300); // longer range → stand further back
    fDeltaFromFront = Math.max(Math.min(fDeltaFromFront, 250), -200); // Reduced minimum retreat from -600 to -200

    // 4) Use cached tower & creep context
    const nEnemyTowers = botState.nearbyTowers;
    const nAllyCreeps = botState.nearbyLaneCreeps;

    // 4) Enhanced retreat logic - less conservative when team has advantages
    if (alliesHere.length < enemiesHere.length || IsAnyTargetBackdooredAt(bot, lane)) {
        let longestRange = 0;
        for (const enemyHero of enemiesHere) {
            if (jmz.IsValidHero(enemyHero) && !jmz.IsSuspiciousIllusion(enemyHero)) {
                const r = enemyHero.GetAttackRange();
                if (r > longestRange) longestRange = r;
            }
        }

        // Consider team advantages when deciding retreat distance
        const gameState = getGlobalGameState();
        const networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth;
        const enemyAverageLevel = jmz.GetAverageLevel(true);
        const levelAdvantage = gameState.averageLevel - enemyAverageLevel;
        const hasTeamAdvantage = networthAdvantage > 5000 || levelAdvantage > 1;

        // More aggressive positioning when team has advantages
        if (enemiesHere.length >= alliesHere.length + 1 || botHp < 0.3) {
            if (hasTeamAdvantage && botHp > 0.4) {
                // Less retreat when team has advantage and bot is healthy
                fDeltaFromFront = Math.max(-200, -80 - 0.25 * longestRange);
            } else {
                fDeltaFromFront = Math.max(-300, -120 - 0.35 * longestRange);
            }
        } else {
            if (hasTeamAdvantage && botHp > 0.5) {
                // Stay closer when team has advantage
                fDeltaFromFront = Math.max(-50, -20 - 0.1 * longestRange);
            } else {
                fDeltaFromFront = Math.max(-100, -50 - 0.2 * longestRange);
            }
        }
    }

    // Wait for the rest of the group behind our wave, out of tower range. While finishing, only don't
    // climb their high ground alone: that needs an ally, a wave, or no enemy back for a while.
    const isWaiting =
        teamPush !== null &&
        teamPush.lane === lane &&
        (teamPush.finish
            ? alliesHere.length < 2 && nAllyCreeps.length < 2 && botState.distanceToAncient < 4500 && CountEnemiesWithin(FINISH_CLIMB_MARGIN) > 0
            : !teamPush.go && teamPush.ids.includes(bot.GetPlayerID()));
    if (isWaiting) {
        const waitLoc = add(GetLaneFrontLocation(gameState.team, lane, -GATHER_WAIT_OFFSET), RandomVector(150));
        if (GetUnitToLocationDistance(bot, waitLoc) > 600) bot.Action_MoveToLocation(waitLoc);
        else bot.Action_AttackMove(waitLoc);
        return;
    }

    // 5) Compute our approach waypoint for this lane
    const targetLoc = GetLaneFrontLocation(gameState.team, lane, fDeltaFromFront);

    // Update bot cache with target location for distance calculations (only if needed)
    if (!botState.distanceToTargetLoc || Math.abs(botState.distanceToTargetLoc - GetUnitToLocationDistance(bot, targetLoc)) > 50) {
        updateBotStateCache(bot, targetLoc);
    }

    const isFinishing = IsFinishing(lane);

    // 6) If the nearest enemy tower is shooting (or just shot) us → kite back
    // (not in a healthy group, and even less while finishing: trading some HP for the building is the point)
    const isGroupHealthy = jmz.IsCommittedToPush(bot) && alliesHere.length >= 3 && botHp > 0.6;
    if (
        !(isFinishing && botHp > 0.4) &&
        !isGroupHealthy &&
        jmz.IsValidBuilding(nEnemyTowers[0]) &&
        (nEnemyTowers[0].GetAttackTarget() === bot || (nEnemyTowers[0].GetAttackTarget() !== bot && bot.WasRecentlyDamagedByTower(nAllyCreeps.length <= 2 ? 4.0 : 2.0)))
    ) {
        const nDamage = nEnemyTowers[0].GetAttackDamage() * nEnemyTowers[0].GetAttackSpeed() * 5.0 - bot.GetHealthRegen() * 5.0;
        if (bot.GetActualIncomingDamage(nDamage, DamageType.Physical) / bot.GetHealth() > 0.15 || nAllyCreeps.length > 2) {
            const retreat = Math.min(fDeltaFromFront - 200, -300);
            const retreatLoc = GetLaneFrontLocation(gameState.team, lane, retreat);
            bot.Action_MoveToLocation(retreatLoc);
            return;
        }
    }

    // 7) Ancient-endgame logic: if we're in range and it's hittable, do it
    hEnemyAncient = gameState.enemyAncient;
    if (
        hEnemyAncient &&
        botState.distanceToAncient < ANCIENT_ATTACK_RANGE &&
        jmz.CanBeAttacked(hEnemyAncient) &&
        !HasBackdoorProtect(hEnemyAncient) &&
        (isFinishing || alliesHere.length >= enemiesHere.length)
    ) {
        bot.SetTarget(hEnemyAncient);
        bot.Action_AttackUnit(hEnemyAncient, true);
        return;
    }

    // While finishing, hit the building in reach before the creeps
    if (isFinishing) {
        const building = SelectOrStickHGTarget(bot, lane, targetLoc);
        if (building && jmz.IsInRange(bot, building, botAttackRange + 400)) {
            bot.Action_AttackUnit(building, true);
            return;
        }
    }

    // 8) Find attackable creeps to thin out while we approach (prefer those not under tower)
    let nRange = Math.min(700 + botAttackRange, 1600);
    if (hEnemyAncient && botState.distanceToAncient < 2600) {
        // bump the search radius when we're near high ground / base
        nRange = 1600;
    }

    // Use cached creeps with global cache
    let nCreeps = botState.nearbyCreeps;
    const creepCacheKey = `specialCreeps_${bot.GetPlayerID()}_${Math.floor(now * 5)}`;
    nCreeps = getCachedData(creepCacheKey, 0.2, () => GetSpecialUnitsNearby(bot, nCreeps, nRange));

    const vTeamFountain = locationState.teamFountain;
    const bTowerNearby = jmz.IsValidBuilding(nEnemyTowers[0]); // only consider creeps "in front" of tower
    const towerDistanceToFountain = bTowerNearby ? GetUnitToLocationDistance(nEnemyTowers[0], vTeamFountain) : 0;

    for (const creep of nCreeps) {
        if (!jmz.IsValid(creep) || !jmz.CanBeAttacked(creep)) continue;
        if (jmz.IsTormentor(creep) || jmz.IsRoshan(creep)) continue;

        if (bTowerNearby && GetUnitToLocationDistance(creep, vTeamFountain) >= towerDistanceToFountain) continue;

        bot.Action_AttackUnit(creep, true);
        return;
    }

    // 9) High-ground building priorities: barracks → towers → fillers
    // Unified high-ground objective selection with stickiness (prevents thrash)
    const hgTarget = SelectOrStickHGTarget(bot, lane, targetLoc);
    if (hgTarget) {
        if (jmz.IsInRange(bot, hgTarget, botAttackRange + 150)) {
            bot.Action_AttackUnit(hgTarget, true);
        } else {
            bot.Action_MoveToLocation(hgTarget.GetLocation());
        }
        return;
    }

    // 10) Movement fallback: path to approach point, then do small attack-move jitter to hold space
    if (botState.distanceToTargetLoc > 500) {
        bot.Action_MoveToLocation(targetLoc);
        return;
    } else {
        if (DotaTime() >= fNextMovementTime) {
            const attackMoveLoc = jmz.GetRandomLocationWithinDist(targetLoc, 0, 400);
            bot.Action_AttackMove(attackMoveLoc);
            fNextMovementTime = DotaTime() + RandomFloat(0.05, 0.3);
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

/**
 * Backdoor protection that is working right now. The modifiers without "_active" belong to the
 * building itself and stay on it all game, also with our wave next to it, so they say nothing.
 * Glyph is short and handled by HoldForGlyph; jmz.CanBeAttacked is false under glyph.
 */
export function HasBackdoorProtect(target: Unit): boolean {
    return target.HasModifier("modifier_backdoor_protection_active");
}

/* -----------------------------------------------------------------------------
 * New targeted helpers to reduce thrash/jitter
 * ---------------------------------------------------------------------------*/

/**
 * Returns true if the *nearest* intended target around the enemy lane-front
 * is currently backdoored.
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

    return bestMelee || bestRanged || bestT3 || bestOther;
}
