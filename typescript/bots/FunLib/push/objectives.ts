import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
import { Barracks, Lane, Tower, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import { getGlobalGameState } from "../global_cache";
import { getBotUnitKey, updateGameStateCache, updateLocationStateCache, updateUnitStateCache } from "./cache";
import { GetLaneBuildingTier, HasBackdoorProtect, IsEnemyTP } from "./helpers";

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

export const BASE_ANC_RADIUS = 2200;

/**
 * Add per-bot, per-lane objective memory
 * Example: ObjectiveState[playerID][lane] = { target=hUnit, lockUntil=GameTime() }
 */
type LaneState = { target?: Unit | null; lockUntil?: number };
const ObjectiveState: Record<string, Partial<Record<Lane, LaneState>>> = {};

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
export function UnitIsT3(u: Unit): boolean {
    return u === GetTower(GetOpposingTeam(), Tower.Top3) || u === GetTower(GetOpposingTeam(), Tower.Mid3) || u === GetTower(GetOpposingTeam(), Tower.Bot3);
}
export function UnitIsT4(u: Unit): boolean {
    return (
        u === GetTower(GetOpposingTeam(), Tower.Base1) || u === GetTower(GetOpposingTeam(), Tower.Base2) || GetUnitToUnitDistance(u, GetAncient(GetOpposingTeam())) < 500
    );
}

/** Return the primary standing objective building for the given `lane` & `laneTier`. */
export function GetCurrentLaneObjectiveBuilding(lane: Lane, laneTier: number): Unit | null {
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
export function SelectOrStickHGTarget(bot: Unit, lane: Lane, targetLoc?: Vector | null): Unit | null {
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

    const topTier = GetLaneBuildingTier(Lane.Top);
    const midTier = GetLaneBuildingTier(Lane.Mid);
    const botTier = GetLaneBuildingTier(Lane.Bot);
    // Stronger defender penalty on outer lanes so 4 bots don't abandon an empty T2 to chase a 3-enemy split-push lane!
    topLaneScore *= (topTier <= 2 && countTop >= 2 ? 0.22 : 0.05) * countTop + 1;
    midLaneScore *= (midTier <= 2 && countMid >= 2 ? 0.22 : 0.05) * countMid + 1;
    botLaneScore *= (botTier <= 2 && countBot >= 2 ? 0.22 : 0.05) * countBot + 1;

    // Prefer lanes with lower-tier outer buildings first, strongly enforcing
    // Invariant I-16 (>=2 enemy T2s destroyed before normal HG) & outer tower timeline.
    const timeline = Strategy.GetPushTimelineState();
    const hgEval = Strategy.EvaluateHighGroundPush();
    let aliveEnemyT2 = 0;
    for (const tSlot of [Tower.Top2, Tower.Mid2, Tower.Bot2]) {
        const tw = GetTower(gameState.enemyTeam, tSlot);
        if (tw !== null && tw.IsAlive()) aliveEnemyT2++;
    }

    if (timeline.pushT1Now) {
        if (topTier === 1) topLaneScore *= 0.25;
        if (midTier === 1) midLaneScore *= 0.25;
        if (botTier === 1) botLaneScore *= 0.25;
    } else if (timeline.pushT2Now || (aliveEnemyT2 >= 2 && !hgEval.allowed)) {
        if (topTier <= 2) topLaneScore *= 0.3;
        if (midTier <= 2) midLaneScore *= 0.3;
        if (botTier <= 2) botLaneScore *= 0.3;
    }

    // If high-ground gate (NW or I-16 >=2 T2s) is not yet met, heavily penalize T3+ lanes so team clears outer T1/T2 first
    if (!hgEval.allowed || (aliveEnemyT2 >= 2 && gameState.aliveEnemyCount > 1)) {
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
