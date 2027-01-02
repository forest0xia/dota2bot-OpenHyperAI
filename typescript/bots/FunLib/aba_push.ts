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

// Team push: the one decision (TeamPush below) every mode follows.
const TEAM_PUSH_TTL = 0.5;
const PUSH_FLAG_TIME = 1.0; // how long the flags other modes read stay true after the last push check
// Starting is harder than going on, a doubt has to last, and an ended push is not started again at once.
const PUSH_MIN_TIME = 6; // no "outmatched" end before this
const PUSH_DOUBT_TIME = 2; // too few or too weak for this long ends it
const PUSH_REST_TIME = 40; // no new group push for this long; the lanes get farmed meanwhile
const PUSH_FALL_BACK_TIME = 6; // outmatched with enemies close: everyone there backs off together for this long
const FINISH_REST_TIME = 10; // the same for trying to end the game again
const PUSH_REST_TIME_AHEAD = 15; // the same when far ahead
const PUSH_AHEAD_NETWORTH = 1.2; // far ahead: this many times their net worth. Finishing then needs one hero less, too
const PUSH_STUCK_TIME = 120; // no progress (GetPushProgress) for this long: farm and rethink...
const FINISH_STUCK_ENEMIES = 3; // ...while finishing only with this many enemies alive
const PUSH_GATHER_TIME = 45; // the group is not complete by then: give up

// Finishing: the enemies who are alive, or back before we get there, are too few to stop us.
const FINISH_DESIRE = 0.92;
const FINISH_JOIN_HP = 0.4; // with enemies alive, a hurt bot looks after itself first
const FINISH_STAY_HP = 0.25;
const FINISH_MARGIN = 2; // start with this many more heroes than they have; go on while we have more
const FINISH_MARGIN_MEGA = 0; // the same with mega creeps, or when their Ancient can be hit
const FINISH_CLIMB_MARGIN = 15; // nobody back within this many seconds: climbing their high ground alone is fine
const FINISH_TRAVEL_SPEED = 350;
const FINISH_MAX_WALK = 6000; // farther bots use a TP scroll
const RESPAWN_SECONDS_PER_LEVEL = 3; // a low guess on purpose; bots can't read enemy respawn timers
const ANCIENT_ATTACK_RANGE = 1600; // this close to a hittable Ancient, nothing else is worth hitting

const PING_PUSH_TIME = 30; // a human ping on an enemy building sends the bots that can reach it for this long
const PING_PUSH_RANGE = 6000;
const PING_PUSH_DESIRE = 0.9;

const GROUP_DESIRE = 0.7; // above farm (0.6 at most), laning and runes; a real retreat or defence is higher
const GROUP_FIGHT_DESIRE = 0.4; // enemy heroes are close: attack and retreat modes decide, the bot stays a member
const GROUP_FIGHT_RADIUS = 900; // a fight starts this close...
const GROUP_FIGHT_END_RADIUS = 1300; // ...and is over beyond this
const GROUP_MIN_SIZE = 3;
const GROUP_JOIN_HP = 0.5;
const GROUP_STAY_HP = 0.3;
const GROUP_THERE_RADIUS = 2000; // this close to the lane front counts as being there
const GROUP_LEASH = 4000; // farther away than this, a member doesn't count in a push that is under way
const GROUP_STAY_STRENGTH = 0.8; // go on until the strength ratio is below this; starting needs 1
const GROUP_ELSEWHERE_TIME = 10; // an enemy seen this recently...
const GROUP_ELSEWHERE_RADIUS = 5000; // ...and this far from the lane front cannot join in time

// The team picks who goes, from after laning on (with human opponents from PUSH_CAP_END_TIME on). The carry joins last and one
// bot is left over, so the other lanes are still farmed.
const GATHER_START_TIME = 10 * 60;
const GATHER_START_TIME_TURBO = 8 * 60;
const GATHER_SIZE = 4; // 5 for the enemy base in the late game, or by Customize.Force_Group_Push_Level
const GATHER_MIN_LEVEL = 6;
// With as many enemies alive as we have, a group only goes past the first tower with this share of their net worth
const GATHER_MIN_NETWORTH = 0.9;
const GATHER_MIN_NETWORTH_BASE = 1.1; // ...and between the tier 4 towers with this
const GATHER_CARRY_PENALTY = 5000; // distance units
const GATHER_WAIT_OFFSET = 1300; // meeting point, this far behind our lane front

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
// One object for the whole team (all bots of a team run in one VM): only StartTeamPush creates it, only
// UpdateTeamPush changes or ends it. Other modes read it through J.IsCommittedToPush / J.IsFinishingGame
// and never decide on their own whether the team pushes. Phases go gather -> go -> finish; finish falls
// back to go when the enemies return.
//
// Which long-running state wins, highest first:
//  1. Dodging and retreat: always. A member stays one while it backs off, until its HP is below the STAY limit.
//     When a push ends outmatched next to enemies, the bots there retreat together (J.IsFallingBack).
//  2. Base defence: IsBaseInDanger (heroes or a real wave at our Ancient) ends the push. While finishing
//     only a base race we would lose does.
//     A base panic (0.94+) also takes single members out. T1/T2 defence never does.
//  3. A human's call: a ping elsewhere ends the push, a ping on an enemy building starts one there
//     if enough bots can follow it. Fights and retreats still win over it.
//  4. This push. Inside it: the glyph hold is part of PushThink, and a member walks to help an ally
//     (team roam) only within 1600.
//  5. Everything else waits until it ends: farm and camps (also camps a human claimed), runes, outposts and
//     their retry timer, wards, shops, Roshan, Tormentor, TP scrolls that leave, idle relocation.
type PushPhase = "gather" | "go" | "finish";
type PushEnd = "outmatched" | "base" | "human" | "stuck" | "late" | "ping over";
type TeamPush = {
    lane: Lane;
    phase: PushPhase;
    phaseStart: number;
    start: number;
    ids: number[]; // player ids of the member bots
    pinged: boolean; // a human asks for it right now
    tier: number; // enemy building tier of the lane
    progress: number; // the most GetPushProgress has reached...
    progressTime: number; // ...and since when
    doubtSince: number | null; // since when it is too weak
};
let teamPush: TeamPush | null = null;
let teamPushTime = -1;
let groupRestUntil = -1;
let finishRestUntil = -1;
let isStuckRest = false; // the last finish ended without progress against several enemies

declare const _G: any;
/** For the match lab, which defines LabPrint; nothing is printed in a player's game. */
function LogPush(event: string, push: TeamPush): void {
    const labPrint = _G.LabPrint;
    if (labPrint) labPrint(`[P]${string.format("%.1f", DotaTime())},${GetTeam()},${event},${push.phase},${push.lane},${push.ids.join("|")}`);
}

// When each dead enemy was first seen dead
const enemyDeadSince: Record<number, number> = {};

/** Enemies alive now and, for seconds > 0, those back within that time by a low guess of the respawn time. */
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
            if (seconds > 0 && enemyDeadSince[id] + respawn - now <= seconds) count++;
        }
    }
    return count;
}

function HasMegaCreeps(): boolean {
    return [Lane.Top, Lane.Mid, Lane.Bot].every(lane => !jmz.Utils.IsAnyBarracksOnLaneAlive(true, lane));
}

function IsFarAhead(): boolean {
    const gameState = getGlobalGameState();
    return gameState.teamNetworth >= PUSH_AHEAD_NETWORTH * gameState.enemyNetworth;
}

/** Our Ancient is being hit and would fall before theirs. */
function IsLosingBaseRace(): boolean {
    if (!jmz.Utils.IsOurAncientUnderAttack()) return false;
    const gameState = getGlobalGameState();
    const ours = gameState.ourAncient!;
    const theirs = gameState.enemyAncient;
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

// A human ping on an enemy building. Each ping counts once.
let pingPush: { lane: Lane; until: number } | null = null;
let lastPushPingTime = -1;
function UpdatePingPush(): void {
    const gameState = getGlobalGameState();
    const [human, ping] = jmz.GetHumanPing();
    const isDanger = (ping as any)?.normal_ping === false;
    if (human !== null && ping !== null && ping !== undefined && ping.time !== 0 && ping.time !== lastPushPingTime && !isDanger) {
        const [isPinged, pingedLane] = jmz.IsPingCloseToValidTower(gameState.enemyTeam, ping, 700, pingTimeDelta);
        if (isPinged) {
            let lane = pingedLane as Lane;
            // Ancient and tier 4 towers belong to no lane: take the one that is furthest open
            if (gameState.enemyAncient !== null && GetUnitToLocationDistance(gameState.enemyAncient, ping.location) < 1500) {
                for (const other of [Lane.Top, Lane.Mid, Lane.Bot]) {
                    if (GetLaneBuildingTier(other) > GetLaneBuildingTier(lane)) lane = other;
                }
            }
            lastPushPingTime = ping.time;
            pingPush = { lane, until: DotaTime() + PING_PUSH_TIME };
            return;
        }
    }
    if (pingPush !== null && (DotaTime() > pingPush.until || IsHumanCallingElsewhere(GetLaneFrontLocation(gameState.team, pingPush.lane, 0)))) pingPush = null;
}

/** The lane to end the game on, or null. Only lanes whose tier 1 and 2 towers are gone; the current push lane first. */
function GetFinishLane(push: TeamPush | null): Lane | null {
    const wasFinishing = push !== null && push.phase === "finish";
    const gameState = getGlobalGameState();
    const enemyAncient = gameState.enemyAncient;
    if (enemyAncient === null || IsLosingBaseRace()) return null;
    const baseMargin = HasMegaCreeps() || !enemyAncient.IsInvulnerable() ? FINISH_MARGIN_MEGA : FINISH_MARGIN - (IsFarAhead() ? 1 : 0);
    const margin = baseMargin - (wasFinishing ? 1 : 0);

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
            if (member === null || !member.IsAlive() || jmz.GetHP(member) < FINISH_STAY_HP) continue;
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
        if (push !== null && lane === push.lane) return lane;
        const score = walk / heroes + 1.5 * GetUnitToLocationDistance(enemyAncient, front);
        if (score < bestScore) {
            best = lane;
            bestScore = score;
        }
    }
    return best;
}

/** Our Ancient can't be left alone: two enemy heroes next to it, or it is being hit. */
function IsBaseInDanger(): boolean {
    const ours = getGlobalGameState().ourAncient;
    return ours !== null && (jmz.Utils.CountEnemyHeroesNear(ours.GetLocation(), BASE_ANC_RADIUS) >= 2 || jmz.Utils.IsOurAncientUnderAttack());
}

/** Level times health; enemies out of sight count as full health. */
function GetGroupStrength(level: number, hp: number): number {
    return level * (0.4 + 0.6 * hp);
}

/** From here on pushes are only made by the team decision: after laning, or with human opponents once the group cap is over. */
function IsTeamPushTime(): boolean {
    const [nHumans] = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam());
    if (nHumans > 0) return DotaTime() > (IsModeTurbo() ? PUSH_CAP_END_TIME_TURBO : PUSH_CAP_END_TIME);
    return DotaTime() >= (IsModeTurbo() ? GATHER_START_TIME_TURBO : GATHER_START_TIME);
}

/** Customize.Force_Group_Push_Level: 2 = late game, 3 = after laning, every bot may join a push. */
function IsFullGroupForced(): boolean {
    const level = jmz.GetGroupPushLevel();
    return (level >= 2 && getGlobalGameState().isLateGame) || (level >= 3 && !jmz.IsInLaningPhase());
}

function GetMaxGroupSize(push: TeamPush): number {
    if (push.pinged) return 5;
    if (!IsTeamPushTime()) return IsHumanPushCapActive(push.lane) ? PUSH_CAP_MAX_OTHER_BOTS : 5;
    return IsFullGroupForced() || (getGlobalGameState().isLateGame && push.tier >= 3) ? 5 : GATHER_SIZE;
}

/** The next enemy tower on this lane, or their Ancient. */
function GetLaneBuilding(lane: Lane): Unit | null {
    const towers = {
        [Lane.Top]: [Tower.Top1, Tower.Top2, Tower.Top3],
        [Lane.Mid]: [Tower.Mid1, Tower.Mid2, Tower.Mid3],
        [Lane.Bot]: [Tower.Bot1, Tower.Bot2, Tower.Bot3],
    } as Record<Lane, Tower[]>;
    for (const id of towers[lane]) {
        const tower = GetTower(GetOpposingTeam(), id);
        if (tower !== null) return tower;
    }
    return getGlobalGameState().enemyAncient;
}

/** Distance to our lane front or to the building the push is after, whichever is closer (the front jumps back when a wave dies). */
function GetPushDistance(loc: Vector, lane: Lane, front: Vector): number {
    let dist = GetLocationToLocationDistance(loc, front);
    const building = GetLaneBuilding(lane);
    if (building !== null) dist = Math.min(dist, GetUnitToLocationDistance(building, loc));
    return dist;
}

function CanBeMember(member: Unit, dist: number, push: TeamPush): boolean {
    const isMember = push.ids.includes(member.GetPlayerID());
    const hp = jmz.GetHP(member);
    if (push.phase === "finish") return getGlobalGameState().aliveEnemyCount === 0 || hp >= (isMember ? FINISH_STAY_HP : FINISH_JOIN_HP);
    if (hp < (isMember ? GROUP_STAY_HP : GROUP_JOIN_HP)) return false;
    if (push.pinged) return dist <= PING_PUSH_RANGE;
    if (push.phase === "go" && !isMember && dist > GROUP_LEASH) return false; // don't walk in one by one
    if (!IsTeamPushTime()) return dist <= GROUP_LEASH && (isMember || member.GetActiveMode() === LANE_PUSH_MODE[push.lane]);
    return (
        member.GetLevel() >= GATHER_MIN_LEVEL &&
        !jmz.IsDoingRoshan(member) &&
        !jmz.IsDoingTormentor(member) &&
        (isMember || !jmz.IsRetreating(member)) &&
        !(jmz.IsDefending(member) && member.GetActiveModeDesire() > GROUP_DESIRE)
    );
}

/** The bot is in the push. Meepo clones and Tempest Doubles share their hero's player id, so they also need to be fit and near. */
function IsPushMember(bot: Unit, push: TeamPush | null): boolean {
    if (push === null || !push.ids.includes(bot.GetPlayerID())) return false;
    if (!jmz.IsMeepoClone(bot) && !bot.HasModifier("modifier_arc_warden_tempest_double")) return true;
    const front = GetLaneFrontLocation(GetTeam(), push.lane, 0);
    return jmz.GetHP(bot) >= GROUP_STAY_HP && GetPushDistance(bot.GetLocation(), push.lane, front) <= GROUP_LEASH;
}

/** Fill push.ids, members first. Says if they are strong enough, and if enough of them are at the lane front. */
function ChooseMembers(push: TeamPush, front: Vector): { strong: boolean; there: boolean } {
    const gameState = getGlobalGameState();
    const isNew = push.ids.length === 0;
    const bots: { member: Unit; dist: number; rank: number }[] = [];
    let size = 0;
    let nThere = 0;
    let strength = 0;
    const count = (member: Unit, dist: number) => {
        if (push.phase === "go" && !push.pinged && dist > GROUP_LEASH) return;
        size++;
        if (dist <= GROUP_THERE_RADIUS) nThere++;
        strength += GetGroupStrength(member.GetLevel(), jmz.GetHP(member));
    };
    for (let slot = 1, n = GetTeamPlayers(gameState.team).length; slot <= n; slot++) {
        const member = GetTeamMember(slot);
        if (member === null || !member.IsAlive()) continue;
        const dist = GetPushDistance(member.GetLocation(), push.lane, front);
        if (!member.IsBot()) {
            if (dist <= GROUP_THERE_RADIUS) count(member, dist); // humans who are there count, far ones don't
        } else if (CanBeMember(member, dist, push)) {
            const isMember = push.ids.includes(member.GetPlayerID());
            bots.push({ member, dist, rank: isMember ? -1 : dist + (jmz.GetPosition(member) === 1 ? GATHER_CARRY_PENALTY : 0) });
        }
    }
    bots.sort((a, b) => a.rank - b.rank);
    const maxSize = push.phase === "finish" ? 5 : GetMaxGroupSize(push);
    push.ids = [];
    for (const { member, dist } of bots) {
        if (size >= maxSize || push.ids.length >= maxSize) break;
        push.ids.push(member.GetPlayerID());
        count(member, dist);
    }

    // Enemies at the lane front, and how many could still show up there
    const visibleHp: Record<number, number> = {};
    for (const enemy of updateUnitStateCache().enemyHeroes) {
        // The cached list is up to 0.5 s old
        if (jmz.IsValidHero(enemy) && !jmz.IsSuspiciousIllusion(enemy)) visibleHp[enemy.GetPlayerID()] = jmz.GetHP(enemy);
    }
    let nEnemies = 0;
    let nMayCome = 0;
    let enemyStrength = 0;
    for (const id of GetTeamPlayers(gameState.enemyTeam)) {
        if (!IsHeroAlive(id)) continue;
        const info = GetHeroLastSeenInfo(id);
        const seen = info !== null && info !== undefined ? info[0] : null;
        const recent = seen !== null && seen !== undefined && seen.time_since_seen < GROUP_ELSEWHERE_TIME;
        const dist = recent ? GetPushDistance(seen!.location, push.lane, front) : 0;
        if (recent && dist <= 2000) {
            nEnemies++;
            enemyStrength += GetGroupStrength(GetHeroLevel(id), visibleHp[id] ?? 1);
        }
        if (!recent || dist < GROUP_ELSEWHERE_RADIUS) nMayCome++;
    }
    // The human takes the decision; only don't walk into clearly more enemies
    if (push.pinged) return { strong: size > 0 && size >= nEnemies - 1, there: true };
    const minSize = Math.min(GROUP_MIN_SIZE, GetTeamPlayers(gameState.team).length); // 1v1 mid has one hero
    const needed = Math.max(Math.min(minSize, Math.max(2, nMayCome)), isNew ? nEnemies : nEnemies - 1);
    return { strong: size >= needed && strength >= enemyStrength * (isNew ? 1 : GROUP_STAY_STRENGTH), there: nThere >= needed };
}

function SetPushPhase(push: TeamPush, phase: PushPhase): void {
    push.phase = phase;
    push.phaseStart = DotaTime();
    push.doubtSince = null;
    LogPush("phase", push);
}

/** Grows as the lane's buildings, the tier 4 towers and the Ancient's health (in tenths) fall. */
function GetPushProgress(lane: Lane): number {
    const enemyTeam = GetOpposingTeam();
    let progress = GetLaneBuildingTier(lane) + (IsLaneT3Down(lane) ? 1 : 0);
    for (const tower of [Tower.Base1, Tower.Base2]) {
        if (GetTower(enemyTeam, tower) === null) progress++;
    }
    const ancient = getGlobalGameState().enemyAncient;
    return ancient === null ? progress : progress + Math.floor(10 * (1 - ancient.GetHealth() / ancient.GetMaxHealth()));
}

function CreatePush(lane: Lane, phase: PushPhase, pinged: boolean): TeamPush {
    const now = DotaTime();
    return {
        lane,
        phase,
        phaseStart: now,
        start: now,
        ids: [],
        pinged,
        tier: GetLaneBuildingTier(lane),
        progress: GetPushProgress(lane),
        progressTime: now,
        doubtSince: null,
    };
}

/** The push a human's ping asks for. A ping that can't be followed is dropped, so it doesn't stop other pushes. */
function StartPingPush(): TeamPush | null {
    if (pingPush === null) return null;
    const push = CreatePush(pingPush.lane, "go", true);
    if (!IsBaseInDanger() && ChooseMembers(push, GetLaneFrontLocation(GetTeam(), push.lane, 0)).strong) return push;
    pingPush = null;
    return null;
}

/** May a finish start? The rest after a stuck one ends early when most of the enemies die. */
function CanStartFinish(): boolean {
    return DotaTime() >= finishRestUntil || (isStuckRest && getGlobalGameState().aliveEnemyCount < FINISH_STUCK_ENEMIES);
}

function StartTeamPush(bot: Unit): TeamPush | null {
    const now = DotaTime();
    const gameState = getGlobalGameState();
    const getFront = (lane: Lane) => GetLaneFrontLocation(gameState.team, lane, 0);

    // A human's ping, at any time
    const pinged = StartPingPush();
    if (pinged !== null) return pinged;

    const finishLane = CanStartFinish() ? GetFinishLane(null) : null;
    if (finishLane !== null) {
        const push = CreatePush(finishLane, "finish", false);
        ChooseMembers(push, getFront(finishLane));
        return push;
    }

    if (now < groupRestUntil || IsBaseInDanger() || gameState.aliveAllyCount < gameState.aliveEnemyCount) return null;
    const isTeamTime = IsTeamPushTime();
    const [nHumans] = jmz.Utils.NumHumanBotPlayersInTeam(gameState.enemyTeam);
    if (nHumans > 0 && gameState.currentTime <= StartToPushTime) return null;
    // Join a lane some bots already push; otherwise the team's push lane
    let lane: Lane = Lane.Mid;
    for (const other of [Lane.Top, Lane.Bot]) {
        if (GetPushingBotIds(other).length > GetPushingBotIds(lane).length) lane = other;
    }
    if (GetPushingBotIds(lane).length < 2) {
        if (!isTeamTime) return null;
        lane = GetTeamPushLane(bot, lane);
    }
    const front = getFront(lane);
    if (IsHumanCallingElsewhere(front)) return null;
    const push = CreatePush(lane, "gather", false);
    if (isTeamTime && push.tier >= 2 && gameState.aliveAllyCount <= gameState.aliveEnemyCount) {
        const minShare = push.tier >= 4 ? GATHER_MIN_NETWORTH_BASE : GATHER_MIN_NETWORTH;
        if (gameState.teamNetworth < minShare * gameState.enemyNetworth) return null;
    }
    const { strong, there } = ChooseMembers(push, front);
    if (!strong || !(there || isTeamTime)) return null;
    if (there) {
        // Go with those who are there; far ones would walk in one by one
        push.phase = "go";
        push.ids = [];
        if (!ChooseMembers(push, front).strong) return null;
    }
    return push;
}

/** Move the running push on. Returns why it is over, or null. */
function UpdateTeamPush(push: TeamPush): PushEnd | null {
    const now = DotaTime();
    const front = GetLaneFrontLocation(getGlobalGameState().team, push.lane, 0);
    if ((pingPush !== null && pingPush.lane !== push.lane && StartPingPush() !== null) || IsHumanCallingElsewhere(front)) return "human";
    if (push.phase === "finish" ? IsLosingBaseRace() : IsBaseInDanger()) return "base";

    const wasPinged = push.pinged;
    push.pinged = pingPush !== null;
    const tier = GetLaneBuildingTier(push.lane);
    const progress = GetPushProgress(push.lane);
    push.tier = tier;
    if (progress > push.progress || push.pinged) {
        push.progress = Math.max(push.progress, progress);
        push.progressTime = now;
    }
    const isStuck = now - push.progressTime > PUSH_STUCK_TIME;

    const finishLane = push.phase === "finish" || CanStartFinish() ? GetFinishLane(push) : null;
    if (push.phase === "finish") {
        if (isStuck && getGlobalGameState().aliveEnemyCount >= FINISH_STUCK_ENEMIES) return "stuck";
        if (finishLane === push.lane) push.doubtSince = null;
        else if (push.doubtSince === null) push.doubtSince = now;
        else if (now - push.doubtSince >= PUSH_DOUBT_TIME) {
            finishRestUntil = now + FINISH_REST_TIME;
            isStuckRest = false;
            SetPushPhase(push, "go");
        }
        ChooseMembers(push, front);
        return null;
    }
    // A pinged lane stays the human's choice until the ping is over
    if (finishLane !== null && (finishLane === push.lane || !push.pinged)) {
        if (finishLane !== push.lane) {
            push.lane = finishLane;
            push.progress = GetPushProgress(finishLane);
            push.progressTime = now;
        }
        SetPushPhase(push, "finish");
        ChooseMembers(push, front);
        return null;
    }

    const [nHumans] = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam());
    if (wasPinged && !push.pinged && nHumans > 0 && getGlobalGameState().currentTime <= StartToPushTime) return "ping over";

    const { strong, there } = ChooseMembers(push, front);
    if (strong) push.doubtSince = null;
    else if (push.doubtSince === null) push.doubtSince = now;
    else if (now - push.doubtSince >= PUSH_DOUBT_TIME && now - push.start >= PUSH_MIN_TIME) return "outmatched";

    if (push.phase === "gather") {
        if (there && strong) SetPushPhase(push, "go");
        else if (now - push.phaseStart > PUSH_GATHER_TIME) return "late";
    } else if (isStuck) return "stuck";
    return null;
}

/** The push is lost: the members with enemies next to them get away together (mode_retreat reads the flag). */
function FallBack(push: TeamPush): void {
    for (let slot = 1, n = GetTeamPlayers(GetTeam()).length; slot <= n; slot++) {
        const member = GetTeamMember(slot);
        if (member !== null && member.IsAlive() && IsPushMember(member, push) && getCachedEnemiesNearLoc(member.GetLocation(), GROUP_THERE_RADIUS).length > 0) {
            (member as any).pushFallBackUntil = DotaTime() + PUSH_FALL_BACK_TIME;
        }
    }
}

/** The team's current push, or null. */
function GetTeamPush(bot: Unit): TeamPush | null {
    const now = DotaTime();
    if (now >= teamPushTime && now - teamPushTime < TEAM_PUSH_TTL) return teamPush;
    teamPushTime = now;
    UpdatePingPush();
    if (teamPush === null) {
        teamPush = StartTeamPush(bot);
        if (teamPush !== null) LogPush("start", teamPush);
        return teamPush;
    }
    const reason = UpdateTeamPush(teamPush);
    if (reason !== null) {
        LogPush(`end ${reason}`, teamPush);
        groupRestUntil = now + (IsFarAhead() ? PUSH_REST_TIME_AHEAD : PUSH_REST_TIME);
        if (reason === "outmatched") FallBack(teamPush);
        if (reason === "outmatched" || reason === "base") pingPush = null; // the human can ping again
        isStuckRest = reason === "stuck";
        if (isStuckRest) finishRestUntil = now + PUSH_REST_TIME;
        else if (teamPush.phase === "finish") finishRestUntil = now + FINISH_REST_TIME;
        teamPush = null;
    }
    return teamPush;
}

/** The team is ending the game on this lane: ignore towers' and creeps' small threats, hit buildings. */
function IsFinishing(lane: Lane): boolean {
    return teamPush !== null && teamPush.phase === "finish" && teamPush.lane === lane;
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

    // --- The team's push: members stay in it at a steady desire until UpdateTeamPush ends it ---
    const push = GetTeamPush(bot);
    const isMember = IsPushMember(bot, push);
    const isFinishing = push !== null && push.phase === "finish";
    (bot as any).pushHoldUntil = isMember ? DotaTime() + PUSH_FLAG_TIME : null;
    (bot as any).finishUntil = isMember && isFinishing ? DotaTime() + PUSH_FLAG_TIME : null;
    if (push !== null && isMember) {
        if (lane !== push.lane) return BotModeDesire.VeryLow;
        const closeEnemies = getCachedEnemiesNearLoc(bot.GetLocation(), (bot as any).isPushFighting ? GROUP_FIGHT_END_RADIUS : GROUP_FIGHT_RADIUS).length;
        // While finishing, a clearly outnumbered enemy doesn't stop us
        const isFighting = isFinishing ? alliesHere.length < 2 * closeEnemies : closeEnemies > 0;
        (bot as any).isPushFighting = isFighting;
        return (isFighting ? GROUP_FIGHT_DESIRE : isFinishing ? FINISH_DESIRE : push.pinged ? PING_PUSH_DESIRE : GROUP_DESIRE) as BotModeDesire;
    }
    // Everyone else farms and keeps the lanes; no pushes of their own next to the team's decision.
    // With nothing better to do they go to their own lane (PushThink keeps them behind the wave).
    if (isFinishing || IsTeamPushTime()) return bMyLane ? BotModeDesire.VeryLow : (BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire);

    // --- Strong base-defense gate for push ---
    const team = gameState.team;
    const ourAncient = gameState.ourAncient;
    // If Ancient under direct pressure → strongly deprioritize pushes
    if (IsBaseInDanger()) return BotModeDesire.ExtraLow;

    // Customize.Force_Group_Push_Level: a bot joins a lane two other bots are already pushing, even
    // from far away (the alone and deep-push gates below).
    const bJoinGroup = IsFullGroupForced() && GetPushingBotIds(lane).filter(id => id !== bot.GetPlayerID()).length >= 2;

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
        if (nAlliesForDeep < 3 || gameState.aliveAllyCount < gameState.aliveEnemyCount) {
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
    if (isProtected && !(teamPush !== null && teamPush.phase === "finish" && getCachedAlliesNearLoc(bot.GetLocation(), 1600).length >= 3))
        return Number.POSITIVE_INFINITY;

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

    // Wait behind our wave, out of tower range: members until the group is there, and bots that are not
    // in the team's push. While finishing, only don't climb their high ground alone: that needs an ally,
    // a wave, or no enemy back for a while.
    const isMember = teamPush !== null && teamPush.lane === lane && IsPushMember(bot, teamPush);
    let isWaiting = IsTeamPushTime();
    if (teamPush !== null && isMember) {
        isWaiting =
            teamPush.phase === "gather" ||
            (teamPush.phase === "finish" &&
                alliesHere.length < 2 &&
                nAllyCreeps.length < 2 &&
                botState.distanceToAncient < 4500 &&
                CountEnemiesWithin(FINISH_CLIMB_MARGIN) > 0);
    }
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
