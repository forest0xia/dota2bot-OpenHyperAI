import { HeroPositions } from "bots/FunLib/aba_hero_pos_weights";
import { DraftMeta } from "bots/FunLib/aba_draft_meta";
import { HeroRolesMap } from "bots/FunLib/aba_hero_roles_map";
import { cmState, MatchupsTable, PositionSolution, ScoredCandidate } from "./state";

// Loaded from bots/FretBots/matchups_data.lua (rewritten by post-process-lua.js)
const MatchupsData: MatchupsTable = require("bots/FretBots/matchups_data");

export function Clamp(x: number, lo: number, hi: number): number {
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

export function DampenSigned(x: number): number {
    if (x === 0) return 0;
    const mag = Math.pow(Math.abs(x), 0.85);
    return x > 0 ? mag : -mag;
}

export function GetPosWeights(hero: string): number[] {
    const w = HeroPositions[hero];
    if (w != null) return w;
    return [20, 20, 20, 20, 20];
}

export function GetPosWeight(hero: string, pos: number): number {
    const w = GetPosWeights(hero);
    const v = w[pos - 1];
    return v != null ? v : 0;
}

export function GetEnemyAdvantage(cand: string, enemy: string): number {
    // matchups[cand][enemy] = enemy advantage (%) over cand (positive => enemy counters cand)
    const row = MatchupsData != null ? MatchupsData[cand] : undefined;
    if (row == null) return 0;
    const v = row[enemy];
    return v != null ? v : 0;
}

export function GetMetaBanScore(hero: string): number {
    const meta = DraftMeta[hero];
    if (meta == null) return 0;
    const wrPart = Math.max(0, meta.winrate - 49.0) * 0.95;
    const proPart = Math.log(1 + meta.proContest) * 0.65;
    const pickPart = meta.pickrate * 0.08;
    return wrPart + proPart + pickPart;
}

export function GetMetaPickScore(hero: string): number {
    const meta = DraftMeta[hero];
    if (meta == null) return 0;
    // Keep static patch-meta nudge gentle so matchups, synergies, and match archetype drive variety
    const wrPart = Clamp((meta.winrate - 50.0) * 0.16, -0.9, 1.1);
    const proPart = Math.min(0.65, Math.log(1 + meta.proContest) * 0.1);
    return wrPart + proPart;
}

// Compute individual role fit score for placing `hero` at 1-based `pos` (1..5).
// Includes small HeroRolesMap tie-breakers so even 5 supports or 5 carries (Reverse CM)
// split deterministically and sensibly across positions 1..5.
export function ComputeSinglePosFit(hero: string, pos: number): number {
    const w = GetPosWeight(hero, pos);
    let base: number;
    if (w >= 15) {
        base = 1.0 + Math.log(w + 1) + 0.03 * w;
    } else if (w >= 5) {
        base = 0.2 * w - 2.0;
    } else if (w > 0) {
        base = -3.5 + 0.3 * w;
    } else {
        base = -10.0;
    }

    const roles = HeroRolesMap[hero];
    if (roles != null) {
        if (pos === 1) {
            base = base + roles.carry * 0.12 + roles.pusher * 0.04 - roles.support * 0.08;
        } else if (pos === 2) {
            base = base + roles.nuker * 0.1 + roles.carry * 0.08 + roles.escape * 0.05 - roles.support * 0.06;
        } else if (pos === 3) {
            base = base + roles.durable * 0.12 + roles.initiator * 0.1 - roles.support * 0.05;
        } else if (pos === 4) {
            base = base + roles.disabler * 0.08 + roles.initiator * 0.08 + roles.support * 0.06;
        } else if (pos === 5) {
            base = base + roles.support * 0.12 + roles.healer * 0.08 - roles.carry * 0.08;
        }
    }

    return base;
}

// Exact globally optimal 1-to-1 assignment of `heroes` (1..5 heroes) to distinct positions in {1..5}.
// At most 5! = 120 leaf states -> executes in <0.1ms in Lua.
export function SolveBestPositions(heroes: string[]): PositionSolution {
    const n = Math.min(5, heroes.length);
    let bestScore = -1e9;
    let bestMap: number[] = [];

    const used: { [pos: number]: boolean } = {};
    const current: number[] = [];

    function backtrack(idx: number, accScore: number) {
        if (idx >= n) {
            if (accScore > bestScore) {
                bestScore = accScore;
                bestMap = [];
                for (let k = 0; k < n; k++) {
                    bestMap[k] = current[k];
                }
            }
            return;
        }
        const h = heroes[idx];
        for (let pos = 1; pos <= 5; pos++) {
            if (!used[pos]) {
                used[pos] = true;
                current[idx] = pos;
                backtrack(idx + 1, accScore + ComputeSinglePosFit(h, pos));
                used[pos] = false;
            }
        }
    }

    if (n === 0) {
        return {
            assignment: {},
            usedPositions: {},
            openPositions: [1, 2, 3, 4, 5],
            totalScore: 0,
        };
    }

    backtrack(0, 0);

    const assignment: { [hero: string]: number } = {};
    const usedPositions: { [pos: number]: boolean } = {};
    for (let k = 0; k < n; k++) {
        const p = bestMap[k];
        assignment[heroes[k]] = p;
        usedPositions[p] = true;
    }

    const openPositions: number[] = [];
    for (let pos = 1; pos <= 5; pos++) {
        if (!usedPositions[pos]) {
            openPositions.push(pos);
        }
    }

    return {
        assignment,
        usedPositions,
        openPositions,
        totalScore: bestScore,
    };
}

export function CountOpenFlexiblePositions(hero: string, openPositions: number[]): number {
    let cnt = 0;
    for (const pos of openPositions) {
        if (GetPosWeight(hero, pos) >= 15) {
            cnt = cnt + 1;
        }
    }
    return cnt;
}

export function EvaluateArchetypeBonus(hero: string, openPositions: number[]): number {
    const r = HeroRolesMap[hero];
    if (cmState.draftArchetype === "BALANCED_FLEX") {
        return CountOpenFlexiblePositions(hero, openPositions) >= 2 ? 1.3 : 0;
    }
    if (r == null) return 0;
    if (cmState.draftArchetype === "TEAMFIGHT") {
        return r.initiator * 0.6 + r.disabler * 0.45 + r.nuker * 0.25;
    }
    if (cmState.draftArchetype === "TEMPO_PUSH") {
        return r.pusher * 0.85 + r.durable * 0.4 + r.healer * 0.55;
    }
    if (cmState.draftArchetype === "PICKOFF_GANK") {
        return r.nuker * 0.55 + r.escape * 0.55 + r.disabler * 0.4;
    }
    // FOUR_PROTECT_ONE
    return r.carry * 0.55 + r.healer * 0.75 + r.support * 0.35;
}

export function EvaluateCompBalance(allyDrafted: string[], cand: string): number {
    const r = HeroRolesMap[cand];
    if (r == null) return 0;

    let disablers = 0;
    let initiators = 0;
    let durables = 0;
    let pushers = 0;
    let meleeCount = 0;
    let rangedCount = 0;

    for (const a of allyDrafted) {
        const ar = HeroRolesMap[a];
        if (ar != null) {
            if (ar.disabler >= 2) disablers = disablers + 1;
            if (ar.initiator >= 2) initiators = initiators + 1;
            if (ar.durable >= 2) durables = durables + 1;
            if (ar.pusher >= 1) pushers = pushers + 1;
            if (ar.ranged === 0) {
                meleeCount = meleeCount + 1;
            } else {
                rangedCount = rangedCount + 1;
            }
        }
    }

    let bonus = 0;
    const teamSize = allyDrafted.length;

    // Real teams need reliable stuns/disables
    if (teamSize >= 2 && disablers < 2) {
        if (r.disabler >= 2) {
            bonus = bonus + (disablers === 0 && teamSize >= 3 ? 1.8 : 1.0);
        } else if (r.disabler === 1) {
            bonus = bonus + 0.35;
        } else if (disablers === 0 && teamSize >= 3) {
            bonus = bonus - 0.8;
        }
    }

    // Frontline / initiation check
    if (teamSize >= 2 && initiators === 0 && durables === 0) {
        if (r.initiator >= 2 || r.durable >= 2) {
            bonus = bonus + 1.3;
        }
    } else if (teamSize >= 3 && initiators === 0) {
        if (r.initiator >= 2) {
            bonus = bonus + 0.8;
        }
    }

    // Tower push check late in draft
    if (teamSize >= 3 && pushers === 0 && r.pusher >= 1) {
        bonus = bonus + 0.7;
    }

    // Avoid 4-5 melee or 5 paper-ranged drafts
    if (meleeCount >= 3 && r.ranged === 0) {
        bonus = bonus - 1.5;
    }
    if (rangedCount >= 4 && r.ranged === 1 && durables === 0 && r.durable < 2) {
        bonus = bonus - 1.1;
    }

    return bonus;
}

// True Boltzmann softmax sampling over Top-K candidates:
// Never collapses to deterministic 100% argmax when #1 leads by 1.5 pts, while strongly preferring top counters/synergies.
export function SoftmaxPickTop(scored: ScoredCandidate[], topK: number, temperature: number): ScoredCandidate {
    const limit = Math.min(topK, scored.length);
    if (limit <= 1) {
        return scored[0];
    }

    const bestScore = scored[0].score;
    const temp = Math.max(0.25, temperature);
    const expWeights: number[] = [];
    let totalW = 0;

    for (let i = 0; i < limit; i++) {
        const diff = scored[i].score - bestScore;
        const w = Math.exp(Clamp(diff / temp, -12, 0));
        expWeights.push(w);
        totalW = totalW + w;
    }

    const roll = RandomFloat(0, totalW);
    let acc = 0;
    for (let i = 0; i < limit; i++) {
        acc = acc + expWeights[i];
        if (roll <= acc) {
            return scored[i];
        }
    }
    return scored[0];
}
