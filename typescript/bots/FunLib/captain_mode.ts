import { GameMode, GameState, HeroPickState, Lane, Team } from "bots/ts_libs/dota";
import { HeroName } from "bots/ts_libs/dota/heroes";
import { HeroPositions } from "bots/FunLib/aba_hero_pos_weights";
import { DraftMeta, IsHeroCMEnabled } from "bots/FunLib/aba_draft_meta";
import { HeroRolesMap } from "bots/FunLib/aba_hero_roles_map";
import { GetSynergyScore, IsCounter, IsSynergy } from "bots/FunLib/aba_matchups";
import * as RoleModule from "bots/FunLib/aba_role";

type MatchupsTable = { [hero: string]: { [enemy: string]: number } | undefined };
type ScoredCandidate = {
    hero: HeroName;
    score: number;
    pos: number;
    posWeight: number;
    reason: string;
};

interface PositionSolution {
    assignment: { [hero: string]: number };
    usedPositions: { [pos: number]: boolean };
    openPositions: number[];
    totalScore: number;
}

// Loaded from bots/FretBots/matchups_data.lua (rewritten by post-process-lua.js)
const MatchupsData: MatchupsTable = require("bots/FretBots/matchups_data");

export const PairsHeroNameNRole: { [team: string]: { [heroName: string]: string } } = {
    TEAM_RADIANT: {},
    TEAM_DIRE: {},
};

const HeroLanes: { [team: string]: { [i: number]: number } } = {
    TEAM_RADIANT: {
        1: Lane.Bot,
        2: Lane.Mid,
        3: Lane.Top,
        4: Lane.Top,
        5: Lane.Bot,
    },
    TEAM_DIRE: {
        1: Lane.Top,
        2: Lane.Mid,
        3: Lane.Bot,
        4: Lane.Bot,
        5: Lane.Top,
    },
};

let allBotHeroes: HeroName[] = [];
let externalBanSet: { [hero: string]: boolean } = {};
let sessionRejectedHeroes: { [hero: string]: boolean } = {};
let allHeroesClaimed = false;
let humanPick: HeroName[] = [];

// Per-state anti-duplicate & retry tracking
let trackedState = -1;
let stateEnteredAt = 0;
let phaseActDelay = 1.2;
let actedInState = false;
let lastAttemptHero = "";
let lastAttemptTime = -999;

// Human captain / hero-claim grace-window wall-clock tracking (immune to GetCMPhaseTimeRemaining() == 0 during CM_CAPTAINPICK)
const HUMAN_CAPTAIN_GRACE_SEC = 6.5;
const BOT_CAPTAIN_DELAY_SEC = 0.5;
let captainPickEnteredAt = -1;
let claimPhaseEnteredAt = -1;

// Per-match Captain Personality (prevents deterministic overfitting across matches while keeping sharp counter-BP)
type DraftArchetype = "TEAMFIGHT" | "TEMPO_PUSH" | "PICKOFF_GANK" | "FOUR_PROTECT_ONE" | "BALANCED_FLEX";
const ALL_ARCHETYPES: DraftArchetype[] = ["TEAMFIGHT", "TEMPO_PUSH", "PICKOFF_GANK", "FOUR_PROTECT_ONE", "BALANCED_FLEX"];
let personalityInitialized = false;
let draftArchetype: DraftArchetype = "BALANCED_FLEX";
let captainComfort: { [hero: string]: number } = {};
let banFearJitter: { [hero: string]: number } = {};
let reverseJitter: { [hero: string]: number } = {};

// Reverse CM grief theme chosen once per draft ("ALL_POS5" or "ALL_POS1")
let reverseTheme: "ALL_POS5" | "ALL_POS1" | null = null;

function GetNow(): number {
    if (RealTime != null) {
        return RealTime();
    }
    return GameTime();
}

function InitDraftPersonalityOnce(heroes: HeroName[]) {
    if (personalityInitialized || heroes.length === 0) {
        return;
    }
    personalityInitialized = true;
    draftArchetype = ALL_ARCHETYPES[RandomInt(1, ALL_ARCHETYPES.length) - 1];
    captainComfort = {};
    banFearJitter = {};
    reverseJitter = {};
    for (const h of heroes) {
        // Real human captains have match-day hero comfort pools & respect-ban preferences
        let comfort = RandomFloat(-2.0, 2.4);
        // ~15% signature comfort heroes per captain per match
        if (RandomInt(1, 100) <= 15) {
            comfort = comfort + RandomFloat(1.0, 2.2);
        }
        captainComfort[h] = comfort;
        banFearJitter[h] = RandomFloat(-1.4, 2.0);
        reverseJitter[h] = RandomFloat(-2.6, 2.6);
    }
    print(`[CM] Draft personality initialized: archetype=${draftArchetype}`);
}

function EvaluateArchetypeBonus(hero: string, openPositions: number[]): number {
    const r = HeroRolesMap[hero];
    if (draftArchetype === "BALANCED_FLEX") {
        return CountOpenFlexiblePositions(hero, openPositions) >= 2 ? 1.3 : 0;
    }
    if (r == null) return 0;
    if (draftArchetype === "TEAMFIGHT") {
        return r.initiator * 0.6 + r.disabler * 0.45 + r.nuker * 0.25;
    }
    if (draftArchetype === "TEMPO_PUSH") {
        return r.pusher * 0.85 + r.durable * 0.4 + r.healer * 0.55;
    }
    if (draftArchetype === "PICKOFF_GANK") {
        return r.nuker * 0.55 + r.escape * 0.55 + r.disabler * 0.4;
    }
    // FOUR_PROTECT_ONE
    return r.carry * 0.55 + r.healer * 0.75 + r.support * 0.35;
}

// Cache last solved hero-set signature so CMLaneAssignment doesn't recompute redundantly every frame
let lastLaneSignature: { [team: string]: string } = {
    TEAM_RADIANT: "",
    TEAM_DIRE: "",
};

function GetTeamName(team: Team): "TEAM_RADIANT" | "TEAM_DIRE" {
    return team === Team.Radiant ? "TEAM_RADIANT" : "TEAM_DIRE";
}

function PosToRoleString(pos: number): string {
    if (pos === 1) return "carry";
    if (pos === 2) return "midlaner";
    if (pos === 3) return "offlaner";
    return "support";
}

function PosToLane(team: Team, pos: number): Lane {
    if (pos === 2) return Lane.Mid;
    if (pos === 1 || pos === 5) {
        return team === Team.Radiant ? Lane.Bot : Lane.Top;
    }
    return team === Team.Radiant ? Lane.Top : Lane.Bot;
}

function Clamp(x: number, lo: number, hi: number): number {
    if (x < lo) return lo;
    if (x > hi) return hi;
    return x;
}

function DampenSigned(x: number): number {
    if (x === 0) return 0;
    const mag = Math.pow(Math.abs(x), 0.85);
    return x > 0 ? mag : -mag;
}

function GetPosWeights(hero: string): number[] {
    const w = HeroPositions[hero];
    if (w != null) return w;
    return [20, 20, 20, 20, 20];
}

function GetPosWeight(hero: string, pos: number): number {
    const w = GetPosWeights(hero);
    const v = w[pos - 1];
    return v != null ? v : 0;
}

function GetEnemyAdvantage(cand: string, enemy: string): number {
    // matchups[cand][enemy] = enemy advantage (%) over cand (positive => enemy counters cand)
    const row = MatchupsData != null ? MatchupsData[cand] : undefined;
    if (row == null) return 0;
    const v = row[enemy];
    return v != null ? v : 0;
}

function GetMetaBanScore(hero: string): number {
    const meta = DraftMeta[hero];
    if (meta == null) return 0;
    const wrPart = Math.max(0, meta.winrate - 49.0) * 0.95;
    const proPart = Math.log(1 + meta.proContest) * 0.65;
    const pickPart = meta.pickrate * 0.08;
    return wrPart + proPart + pickPart;
}

function GetMetaPickScore(hero: string): number {
    const meta = DraftMeta[hero];
    if (meta == null) return 0;
    // Keep static patch-meta nudge gentle so matchups, synergies, and match archetype drive variety
    const wrPart = Clamp((meta.winrate - 50.0) * 0.16, -0.9, 1.1);
    const proPart = Math.min(0.65, Math.log(1 + meta.proContest) * 0.1);
    return wrPart + proPart;
}

function IsAvailableForCM(hero: string): boolean {
    if (hero == null || hero === "") return false;
    if (sessionRejectedHeroes[hero]) return false;
    if (!IsHeroCMEnabled(hero)) return false;
    if (IsCMBannedHero(hero)) return false;
    if (IsCMPickedHero(GetTeam(), hero)) return false;
    if (IsCMPickedHero(GetOpposingTeam(), hero)) return false;
    return true;
}

function GetAvailableCMHeroes(): HeroName[] {
    const out: HeroName[] = [];
    for (const h of allBotHeroes) {
        if (IsAvailableForCM(h)) {
            out.push(h);
        }
    }
    return out;
}

function GetCMPickedHeroesForTeam(team: Team): HeroName[] {
    const out: HeroName[] = [];
    for (const h of allBotHeroes) {
        if (IsCMPickedHero(team, h)) {
            out.push(h);
        }
    }
    return out;
}

// Compute individual role fit score for placing `hero` at 1-based `pos` (1..5).
// Includes small HeroRolesMap tie-breakers so even 5 supports or 5 carries (Reverse CM)
// split deterministically and sensibly across positions 1..5.
function ComputeSinglePosFit(hero: string, pos: number): number {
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

function CountOpenFlexiblePositions(hero: string, openPositions: number[]): number {
    let cnt = 0;
    for (const pos of openPositions) {
        if (GetPosWeight(hero, pos) >= 15) {
            cnt = cnt + 1;
        }
    }
    return cnt;
}

function EvaluateCompBalance(allyDrafted: string[], cand: string): number {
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
function SoftmaxPickTop(scored: ScoredCandidate[], topK: number, temperature: number): ScoredCandidate {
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

// =========================================================================
// NORMAL CAPTAIN'S MODE (Pure Real-Human BP)
// =========================================================================

function ChooseNormalCMBan(available: HeroName[], allyDrafted: HeroName[], enemyDrafted: HeroName[]): ScoredCandidate {
    // Respect explicit user chat !ban / Customize.Ban first if available in CM
    for (const h of available) {
        if (externalBanSet[h]) {
            return { hero: h, score: 999, pos: 0, posWeight: 0, reason: "user_ban" };
        }
    }

    const totalDrafted = allyDrafted.length + enemyDrafted.length;

    // Phase 1 Bans (before any hero is picked): ban high-meta 7.42a threats + captain respect-ban variety
    if (totalDrafted === 0) {
        const metaScored: ScoredCandidate[] = [];
        for (const h of available) {
            const ms = GetMetaBanScore(h) + (banFearJitter[h] || 0);
            metaScored.push({ hero: h, score: ms, pos: 0, posWeight: 0, reason: "phase1_meta" });
        }
        metaScored.sort((a, b) => b.score - a.score);
        return SoftmaxPickTop(metaScored, 32, 2.0);
    }

    // Phase 2 & 3 Bans: reactive real-human bans targeting enemy open roles, countering our draft, and breaking enemy synergies
    const allySol = SolveBestPositions(allyDrafted);
    const enemySol = SolveBestPositions(enemyDrafted);

    const scored: ScoredCandidate[] = [];
    for (const b of available) {
        // 1. Protective ban: how hard does `b` counter our already-picked heroes?
        let threatToAlly = 0;
        for (const a of allyDrafted) {
            const adv = GetEnemyAdvantage(a, b); // positive => b counters a
            const aPos = allySol.assignment[a] || 3;
            const roleMult = aPos <= 3 ? 1.35 : 0.9; // Protect cores harder than supports
            if (adv > 0) {
                threatToAlly = threatToAlly + DampenSigned(adv) * roleMult;
            }
            if (IsCounter(b, a)) {
                threatToAlly = threatToAlly + 0.75 * roleMult;
            }
        }

        // 2. Synergy-break ban: how strongly does `b` synergize with enemy's already-picked heroes?
        let enemySyn = 0;
        for (const e of enemyDrafted) {
            const syn = GetSynergyScore(b, e);
            if (syn > 0) {
                enemySyn = enemySyn + DampenSigned(syn);
            }
            if (IsSynergy(b, e)) {
                enemySyn = enemySyn + 0.65;
            }
        }

        // 3. Enemy open-position feasibility multiplier (don't waste Phase 3 bans on roles enemy already filled!)
        let maxEnemyOpenFit = 0;
        let bestEnemyPos = 0;
        for (const p of enemySol.openPositions) {
            const pw = GetPosWeight(b, p);
            if (pw > maxEnemyOpenFit) {
                maxEnemyOpenFit = pw;
                bestEnemyPos = p;
            }
        }
        let feasibilityMult = 0.22;
        if (maxEnemyOpenFit >= 30) {
            feasibilityMult = 1.35;
        } else if (maxEnemyOpenFit >= 12) {
            feasibilityMult = 1.0;
        }

        // 4. Mild self-protection: avoid banning a great pick for our own scarce open role if threat is modest
        let maxAllyOpenFit = 0;
        for (const p of allySol.openPositions) {
            const pw = GetPosWeight(b, p);
            if (pw > maxAllyOpenFit) {
                maxAllyOpenFit = pw;
            }
        }
        const selfDenyPenalty = maxAllyOpenFit >= 40 && threatToAlly < 2.0 ? -0.55 : 0;

        // 5. Meta tie-breaker + captain respect-ban jitter
        const metaTie = GetMetaBanScore(b) * 0.18 + (banFearJitter[b] || 0) * 0.65;

        const total = (threatToAlly * 1.15 + enemySyn * 0.95) * feasibilityMult + metaTie + selfDenyPenalty;
        scored.push({
            hero: b,
            score: total,
            pos: bestEnemyPos,
            posWeight: maxEnemyOpenFit,
            reason: `threat=${math.floor(threatToAlly * 10) / 10} esyn=${math.floor(enemySyn * 10) / 10} ePos=${bestEnemyPos}(${maxEnemyOpenFit}%)`,
        });
    }

    scored.sort((a, b) => b.score - a.score);
    return SoftmaxPickTop(scored, 8, 2.1);
}

function ChooseNormalCMPick(available: HeroName[], allyDrafted: HeroName[], enemyDrafted: HeroName[]): ScoredCandidate {
    // Filter out user-banned heroes unless nothing else remains
    let pool: HeroName[] = [];
    for (const h of available) {
        if (!externalBanSet[h]) {
            pool.push(h);
        }
    }
    if (pool.length === 0) {
        pool = available;
    }

    // First-pick opener (first hero of the entire draft): PURE RANDOM per user spec!
    if (allyDrafted.length === 0 && enemyDrafted.length === 0) {
        const idx = RandomInt(1, pool.length) - 1;
        const h = pool[idx];
        const sol = SolveBestPositions([h]);
        const p = sol.assignment[h] || 1;
        return {
            hero: h,
            score: 0,
            pos: p,
            posWeight: GetPosWeight(h, p),
            reason: "first_pick_random",
        };
    }

    // From Pick #2 onwards: full reactive real-human drafting!
    const baseAllySol = SolveBestPositions(allyDrafted);
    const pickNumForUs = allyDrafted.length + 1; // 1..5
    const counterWeight = pickNumForUs >= 4 ? 1.55 : pickNumForUs === 3 ? 1.35 : 1.15;

    function scorePoolWithMinFit(minPosWeight: number): ScoredCandidate[] {
        const list: ScoredCandidate[] = [];
        for (const c of pool) {
            // Fast pre-check: can `c` play ANY open position or flex with an ally?
            let maxDirectOpen = 0;
            for (const p of baseAllySol.openPositions) {
                const pw = GetPosWeight(c, p);
                if (pw > maxDirectOpen) maxDirectOpen = pw;
            }
            // Also allow flex swaps if `c` has a strong role (>=20) in a position currently occupied by a flex ally
            let canFlexSwap = false;
            if (maxDirectOpen < minPosWeight && allyDrafted.length > 0 && allyDrafted.length < 5) {
                for (let p = 1; p <= 5; p++) {
                    if (!baseAllySol.usedPositions[p]) continue;
                    if (GetPosWeight(c, p) >= minPosWeight) {
                        canFlexSwap = true;
                        break;
                    }
                }
            }
            if (maxDirectOpen < minPosWeight && !canFlexSwap) {
                continue;
            }

            const nextHeroes: string[] = [];
            for (const a of allyDrafted) nextHeroes.push(a);
            nextHeroes.push(c);
            const nextSol = SolveBestPositions(nextHeroes);
            const assignedPos = nextSol.assignment[c] || baseAllySol.openPositions[0] || 3;
            const assignedPosW = GetPosWeight(c, assignedPos);
            if (assignedPosW < minPosWeight) {
                continue;
            }

            // Ensure adding `c` didn't force an existing ally into an unplayable 0%-weight slot
            let forcedBadShift = false;
            for (const a of allyDrafted) {
                const oldP = baseAllySol.assignment[a];
                const newP = nextSol.assignment[a];
                if (oldP !== newP && GetPosWeight(a, newP) < 10) {
                    forcedBadShift = true;
                    break;
                }
            }
            if (forcedBadShift) {
                continue;
            }

            // 1. Counter score vs all enemy drafted heroes
            let counterScore = 0;
            for (const e of enemyDrafted) {
                const adv = -GetEnemyAdvantage(c, e); // positive => c counters e
                counterScore = counterScore + DampenSigned(adv);
                if (IsCounter(c, e)) counterScore = counterScore + 0.55;
                if (IsCounter(e, c)) counterScore = counterScore - 0.55;
            }

            // 2. Synergy score with all ally drafted heroes
            let synScore = 0;
            for (const a of allyDrafted) {
                const syn = GetSynergyScore(c, a);
                synScore = synScore + DampenSigned(syn);
                if (IsSynergy(c, a)) synScore = synScore + 0.45;
            }

            // 3. Position fit (using net team role-fit delta so flex shifts must earn their keep) & human phase strategy
            const teamPosDelta = nextSol.totalScore - baseAllySol.totalScore;
            const posFitScore = teamPosDelta * 0.35 + Math.log(assignedPosW + 1) * 0.5 + assignedPosW * 0.012;
            let phaseBonus = 0;
            if (pickNumForUs <= 2) {
                // Humans prefer opening with supports / offlane / flex heroes before exposing carry/mid
                if (assignedPos === 4 || assignedPos === 5) {
                    phaseBonus = 1.45;
                } else if (assignedPos === 3) {
                    phaseBonus = 0.85;
                } else {
                    phaseBonus = 0.0;
                }
                if (CountOpenFlexiblePositions(c, baseAllySol.openPositions) >= 2) {
                    phaseBonus = phaseBonus + 0.85;
                }
            } else if (pickNumForUs === 3) {
                phaseBonus = assignedPos >= 3 ? 0.55 : 0.35;
            }

            // 4. Team functional composition balance (disables, frontline, push, melee/ranged)
            const compScore = EvaluateCompBalance(allyDrafted, c);

            // 5. 7.42a Meta strength + Match Archetype & Captain Comfort Pool (prevents identical lineups across matches)
            const metaScore = GetMetaPickScore(c);
            const archScore = EvaluateArchetypeBonus(c, baseAllySol.openPositions);
            const comfortScore = captainComfort[c] || 0;

            const total =
                counterScore * counterWeight +
                synScore * 0.85 +
                posFitScore +
                phaseBonus +
                compScore +
                metaScore +
                archScore +
                comfortScore;

            list.push({
                hero: c,
                score: total,
                pos: assignedPos,
                posWeight: assignedPosW,
                reason: `pos=${assignedPos}(${assignedPosW}%) ctr=${math.floor(counterScore * 10) / 10} syn=${math.floor(synScore * 10) / 10} arch=${draftArchetype}`,
            });
        }
        return list;
    }

    let scored = scorePoolWithMinFit(20);
    if (scored.length === 0) {
        scored = scorePoolWithMinFit(12);
    }
    if (scored.length === 0) {
        scored = scorePoolWithMinFit(5);
    }
    if (scored.length === 0) {
        scored = scorePoolWithMinFit(0);
    }

    scored.sort((a, b) => b.score - a.score);
    const pickTopK = pickNumForUs >= 4 ? 7 : 10;
    const pickTemp = pickNumForUs >= 4 ? 1.9 : 2.5;
    return SoftmaxPickTop(scored, pickTopK, pickTemp);
}

// =========================================================================
// REVERSE CAPTAIN'S MODE (Chaos / Grief Draft FOR Enemy + Counter-Sabotage)
// Verified via server.dll:
//   CMPickHero(hero) assigns `hero` to GetOpposingTeam() in GAMEMODE_REVERSE_CM!
//   Therefore:
//     myPlayDraft    = GetCMPickedHeroesForTeam(GetTeam())         (heroes WE will play)
//     enemyPlayDraft = GetCMPickedHeroesForTeam(GetOpposingTeam()) (heroes ENEMY will play)
// =========================================================================

function EnsureReverseTheme(available: HeroName[], enemyPlayDraft: HeroName[]): "ALL_POS5" | "ALL_POS1" {
    if (reverseTheme == null) {
        reverseTheme = RandomInt(1, 2) === 1 ? "ALL_POS5" : "ALL_POS1";
    }

    // If enemy already has 2+ heroes strongly matching one theme (e.g. from human captain before bot took over), align with it
    if (enemyPlayDraft.length >= 2) {
        let pos5Count = 0;
        let pos1Count = 0;
        for (const h of enemyPlayDraft) {
            if (GetPosWeight(h, 5) >= 40 && GetPosWeight(h, 1) + GetPosWeight(h, 2) <= 10) {
                pos5Count = pos5Count + 1;
            }
            if (GetPosWeight(h, 1) >= 50 && GetPosWeight(h, 4) + GetPosWeight(h, 5) <= 10) {
                pos1Count = pos1Count + 1;
            }
        }
        if (pos5Count >= 2 && pos1Count === 0) reverseTheme = "ALL_POS5";
        else if (pos1Count >= 2 && pos5Count === 0) reverseTheme = "ALL_POS1";
    }

    // Fallback check: ensure enough heroes remain in chosen theme
    let pure5Left = 0;
    let pure1Left = 0;
    for (const h of available) {
        if (GetPosWeight(h, 5) >= 35 && GetPosWeight(h, 1) + GetPosWeight(h, 2) <= 10) pure5Left = pure5Left + 1;
        if (GetPosWeight(h, 1) >= 45 && GetPosWeight(h, 4) + GetPosWeight(h, 5) <= 10) pure1Left = pure1Left + 1;
    }
    const needed = 5 - enemyPlayDraft.length;
    if (reverseTheme === "ALL_POS5" && pure5Left < needed && pure1Left >= needed) {
        reverseTheme = "ALL_POS1";
    } else if (reverseTheme === "ALL_POS1" && pure1Left < needed && pure5Left >= needed) {
        reverseTheme = "ALL_POS5";
    }

    return reverseTheme;
}

function ScoreReverseGriefPotential(hero: string, theme: "ALL_POS5" | "ALL_POS1"): number {
    const w1 = GetPosWeight(hero, 1);
    const w2 = GetPosWeight(hero, 2);
    const w3 = GetPosWeight(hero, 3);
    const w4 = GetPosWeight(hero, 4);
    const w5 = GetPosWeight(hero, 5);
    const roles = HeroRolesMap[hero];

    let score = 0;
    if (theme === "ALL_POS5") {
        // Pure hard support with zero core/carry/push capability
        const coreSum = w1 + w2 + w3;
        score = (w5 / 100) * 6.5 - (coreSum / 100) * 5.0;
        if (w5 >= 45 && coreSum <= 10) {
            score = score + 1.8;
        }
        if (roles != null) {
            if (roles.carry === 0 && roles.pusher === 0) score = score + 1.2;
            if (roles.pusher >= 2) score = score - 1.6; // Avoid giving enemy tower pushers
            if (roles.carry >= 2) score = score - 2.0;
            if (roles.durable >= 2) score = score - 0.8; // Prefer squishy paper supports
        }
    } else {
        // ALL_POS1: Ultra-greedy hard carries with zero stuns, zero supports, fighting for farm
        const suppSum = w4 + w5;
        score = (w1 / 100) * 6.5 - (suppSum / 100) * 5.0;
        if (w1 >= 55 && suppSum <= 10) {
            score = score + 1.8;
        }
        if (roles != null) {
            if (roles.disabler === 0) score = score + 2.2; // Zero-stun greedy carries!
            else if (roles.disabler >= 2) score = score - 1.6;
            if (roles.ranged === 0) score = score + 0.7; // Stack melee farm-hungry carries
            if (roles.support >= 1) score = score - 1.2;
            if (roles.healer >= 1) score = score - 0.8;
        }
    }

    // Prefer lower 7.42a winrate heroes to weaken enemy further
    const meta = DraftMeta[hero];
    if (meta != null) {
        score = score + Clamp((50.0 - meta.winrate) * 0.45, -1.5, 2.5);
    }

    return score;
}

function IsThemePureForReverse(hero: string, theme: "ALL_POS5" | "ALL_POS1"): boolean {
    const w1 = GetPosWeight(hero, 1);
    const w2 = GetPosWeight(hero, 2);
    const w3 = GetPosWeight(hero, 3);
    const w4 = GetPosWeight(hero, 4);
    const w5 = GetPosWeight(hero, 5);
    if (theme === "ALL_POS5") {
        // Genuine support (primarily pos 5, or pure pos 4/5 with minimal core play)
        return (w5 >= 30 || w4 + w5 >= 60) && w1 + w2 <= 12 && w3 <= 20;
    }
    // ALL_POS1: genuine greedy safelane carry with minimal support play
    return w1 >= 45 && w4 + w5 <= 12;
}

function ChooseReverseCMPick(available: HeroName[], myPlayDraft: HeroName[], enemyPlayDraft: HeroName[]): ScoredCandidate {
    const theme = EnsureReverseTheme(available, enemyPlayDraft);

    // Filter to theme-pure heroes first so we NEVER accidentally hand an ALL_POS5 enemy a carry
    // or hand an ALL_POS1 enemy a hard support just because of a high matchup number!
    let candidatePool: HeroName[] = [];
    for (const c of available) {
        if (IsThemePureForReverse(c, theme)) {
            candidatePool.push(c);
        }
    }
    if (candidatePool.length < 3) {
        candidatePool = available;
    }

    const scored: ScoredCandidate[] = [];

    for (const c of candidatePool) {
        // 1. Grief theme fit (ALL_POS5 or ALL_POS1)
        const themeScore = ScoreReverseGriefPotential(c, theme);

        // 2. Maximize how hard OUR heroes (`myPlayDraft`) counter `c`!
        // matchups[c][m] > 0 means OUR hero `m` has positive advantage over ENEMY hero `c`!
        let counteredScore = 0;
        for (const m of myPlayDraft) {
            const ourAdv = GetEnemyAdvantage(c, m);
            counteredScore = counteredScore + DampenSigned(ourAdv);
            if (IsCounter(m, c)) counteredScore = counteredScore + 0.85;
            if (IsCounter(c, m)) counteredScore = counteredScore - 0.85;
        }

        // 3. Maximize anti-synergy INSIDE enemy's own drafted lineup (`enemyPlayDraft`)
        let antiSynScore = 0;
        for (const e of enemyPlayDraft) {
            const syn = GetSynergyScore(c, e);
            antiSynScore = antiSynScore + DampenSigned(-syn);
            if (IsSynergy(c, e)) antiSynScore = antiSynScore - 0.5;
        }

        const jitter = reverseJitter[c] || 0;
        const total = themeScore + counteredScore * 1.75 + antiSynScore * 0.9 + jitter;
        const pos = theme === "ALL_POS5" ? 5 : 1;
        scored.push({
            hero: c,
            score: total,
            pos,
            posWeight: GetPosWeight(c, pos),
            reason: `theme=${theme} grief=${math.floor(themeScore * 10) / 10} counteredByUs=${math.floor(counteredScore * 10) / 10} antiSyn=${math.floor(antiSynScore * 10) / 10}`,
        });
    }

    scored.sort((a, b) => b.score - a.score);
    return SoftmaxPickTop(scored, 10, 2.4);
}

function ChooseReverseCMBan(available: HeroName[], myPlayDraft: HeroName[], enemyPlayDraft: HeroName[]): ScoredCandidate {
    for (const h of available) {
        if (externalBanSet[h]) {
            return { hero: h, score: 999, pos: 0, posWeight: 0, reason: "user_ban" };
        }
    }

    // Detect if the enemy captain is trying to grief US with ALL_POS5 or ALL_POS1
    let ourPos5Count = 0;
    let ourPos1Count = 0;
    for (const m of myPlayDraft) {
        if (GetPosWeight(m, 5) >= 40 && GetPosWeight(m, 1) + GetPosWeight(m, 2) <= 10) ourPos5Count = ourPos5Count + 1;
        if (GetPosWeight(m, 1) >= 50 && GetPosWeight(m, 4) + GetPosWeight(m, 5) <= 10) ourPos1Count = ourPos1Count + 1;
    }

    const scored: ScoredCandidate[] = [];
    for (const b of available) {
        // 1. How terrible would it be if enemy forced `b` onto US?
        const grief5 = ScoreReverseGriefPotential(b, "ALL_POS5");
        const grief1 = ScoreReverseGriefPotential(b, "ALL_POS1");
        let trapScore: number;
        if (ourPos5Count >= 2 && ourPos5Count > ourPos1Count) {
            trapScore = grief5 * 1.25;
        } else if (ourPos1Count >= 2 && ourPos1Count > ourPos5Count) {
            trapScore = grief1 * 1.25;
        } else {
            trapScore = Math.max(grief5, grief1);
        }

        // 2. Would `b` get crushed by what we ALREADY gave the enemy (`enemyPlayDraft`)?
        // If enemy already has `e`, and `e` counters `b` (`matchups[b][e] > 0`), enemy will love handing `b` to us -> BAN IT!
        let vulnerabilityScore = 0;
        for (const e of enemyPlayDraft) {
            const enemyAdv = GetEnemyAdvantage(b, e);
            if (enemyAdv > 0) {
                vulnerabilityScore = vulnerabilityScore + DampenSigned(enemyAdv);
            }
            if (IsCounter(e, b)) {
                vulnerabilityScore = vulnerabilityScore + 0.7;
            }
        }

        // 3. Don't ban our own best grief weapon for enemy's theme if we don't need to
        const myTheme = reverseTheme;
        let preserveWeaponPenalty = 0;
        if (myTheme != null && enemyPlayDraft.length < 5) {
            const sameAsEnemyTheme =
                (myTheme === "ALL_POS5" && ourPos5Count >= 2) ||
                (myTheme === "ALL_POS1" && ourPos1Count >= 2);
            if (!sameAsEnemyTheme && ScoreReverseGriefPotential(b, myTheme) > 5.5) {
                preserveWeaponPenalty = -1.2;
            }
        }

        const total = trapScore + vulnerabilityScore * 1.2 + preserveWeaponPenalty + (banFearJitter[b] || 0) * 0.8;
        scored.push({
            hero: b,
            score: total,
            pos: 0,
            posWeight: 0,
            reason: `trap=${math.floor(trapScore * 10) / 10} vuln=${math.floor(vulnerabilityScore * 10) / 10}`,
        });
    }

    scored.sort((a, b) => b.score - a.score);
    return SoftmaxPickTop(scored, 10, 2.2);
}

// =========================================================================
// CAPTAIN'S MODE STATE MACHINE & ENTRY POINTS
// =========================================================================

export function IsHumanPlayerExist(): boolean {
    const Players = GetTeamPlayers(GetTeam());
    for (const id of Players) {
        if (!IsPlayerBot(id)) {
            return true;
        }
    }
    return false;
}

export function GetFirstBot(): number | null {
    const Players = GetTeamPlayers(GetTeam());
    for (const id of Players) {
        if (IsPlayerBot(id)) {
            return id;
        }
    }
    return null;
}

export function PickCaptain() {
    if (GetCMCaptain() !== -1) {
        return;
    }

    const now = GetNow();
    if (captainPickEnteredAt < 0) {
        captainPickEnteredAt = now;
    }
    const elapsed = now - captainPickEnteredAt;

    // IMPORTANT: During HEROPICK_STATE_CM_CAPTAINPICK, GetCMPhaseTimeRemaining() can return 0.0
    // before the Ban/Pick phase timer starts! Always use real wall-clock elapsed time to give
    // human players a full 6.5s window to click "Become Captain" before a bot steps in.
    const hasHuman = IsHumanPlayerExist();
    const waitSec = hasHuman ? HUMAN_CAPTAIN_GRACE_SEC : BOT_CAPTAIN_DELAY_SEC;
    if (elapsed >= waitSec) {
        const CaptBot = GetFirstBot();
        if (CaptBot != null) {
            print(`[CM] Setting bot captain PID: ${tostring(CaptBot)} (human=${tostring(hasHuman)}, waited=${math.floor(elapsed * 10) / 10}s)`);
            SetCMCaptain(CaptBot);
        }
    }
}

function ExecuteBan() {
    const captain = GetCMCaptain();
    if (captain === -1 || !IsPlayerBot(captain) || !IsPlayerInHeroSelectionControl(captain)) {
        return;
    }

    const available = GetAvailableCMHeroes();
    if (available.length === 0) {
        return;
    }

    const myTeam = GetTeam();
    const enemyTeam = GetOpposingTeam();
    const myDrafted = GetCMPickedHeroesForTeam(myTeam);
    const enemyDrafted = GetCMPickedHeroesForTeam(enemyTeam);

    const isReverse = GetGameMode() === GameMode.ReverseCm;
    const choice = isReverse
        ? ChooseReverseCMBan(available, myDrafted, enemyDrafted)
        : ChooseNormalCMBan(available, myDrafted, enemyDrafted);

    const tag = isReverse ? "[REVERSE_CM]" : "[CM]";
    print(`${tag} BAN ${choice.hero} (${choice.reason}, score=${math.floor(choice.score * 100) / 100})`);
    CMBanHero(choice.hero);
    actedInState = true;
    lastAttemptHero = choice.hero;
    lastAttemptTime = GetNow();
}

function ExecutePick() {
    const captain = GetCMCaptain();
    if (captain === -1 || !IsPlayerBot(captain) || !IsPlayerInHeroSelectionControl(captain)) {
        return;
    }

    const available = GetAvailableCMHeroes();
    if (available.length === 0) {
        return;
    }

    const myTeam = GetTeam();
    const enemyTeam = GetOpposingTeam();
    const myDrafted = GetCMPickedHeroesForTeam(myTeam);
    const enemyDrafted = GetCMPickedHeroesForTeam(enemyTeam);

    const isReverse = GetGameMode() === GameMode.ReverseCm;
    const choice = isReverse
        ? ChooseReverseCMPick(available, myDrafted, enemyDrafted)
        : ChooseNormalCMPick(available, myDrafted, enemyDrafted);

    const tag = isReverse ? "[REVERSE_CM]" : "[CM]";
    print(`${tag} PICK ${choice.hero} (${choice.reason}, score=${math.floor(choice.score * 100) / 100})`);

    // Track role hint for normal CM (also recomputed globally via SolveBestPositions in CMLaneAssignment)
    if (!isReverse) {
        const sTeamName = GetTeamName(myTeam);
        PairsHeroNameNRole[sTeamName][choice.hero] = PosToRoleString(choice.pos);
    }

    CMPickHero(choice.hero);
    actedInState = true;
    lastAttemptHero = choice.hero;
    lastAttemptTime = GetNow();
}

function WasHumansDonePicking(): boolean {
    const Players = GetTeamPlayers(GetTeam());
    for (const id of Players) {
        if (!IsPlayerBot(id)) {
            const selected = GetSelectedHeroName(id);
            if (selected == null || selected === "") {
                return false;
            }
        }
    }
    return true;
}

function SelectsHero() {
    if (allHeroesClaimed) {
        return;
    }

    const now = GetNow();
    if (claimPhaseEnteredAt < 0) {
        claimPhaseEnteredAt = now;
    }
    const claimElapsed = now - claimPhaseEnteredAt;
    const rem = GetCMPhaseTimeRemaining();

    // Give human players time to pick their hero from the drafted pool; guard against rem == 0 glitches early in phase
    const timerNearlyExpired = (rem > 0 && rem < 1.5) || claimElapsed >= 25.0;
    if (!WasHumansDonePicking() && !timerNearlyExpired) {
        return;
    }

    const myTeam = GetTeam();
    const Players = GetTeamPlayers(myTeam);
    const pickedPool = GetCMPickedHeroesForTeam(myTeam);

    // Filter out heroes already claimed by human players
    const claimedSet: { [hero: string]: boolean } = {};
    const unclaimedBots: number[] = [];

    for (const id of Players) {
        const heroName = GetSelectedHeroName(id);
        if (heroName != null && heroName !== "") {
            claimedSet[heroName] = true;
        } else if (IsPlayerBot(id)) {
            unclaimedBots.push(id);
        }
    }

    const remainingHeroes: HeroName[] = [];
    for (const h of pickedPool) {
        if (!claimedSet[h]) {
            remainingHeroes.push(h);
        }
    }

    // Sort remaining heroes by optimal position (1..5) so bots get clean, orderly slots
    const sol = SolveBestPositions(remainingHeroes);
    remainingHeroes.sort((a, b) => (sol.assignment[a] || 3) - (sol.assignment[b] || 3));

    const count = Math.min(unclaimedBots.length, remainingHeroes.length);
    for (let i = 0; i < count; i++) {
        SelectHero(unclaimedBots[i], remainingHeroes[i]);
    }

    if (count > 0 || unclaimedBots.length === 0) {
        allHeroesClaimed = true;
    }
}

export function CaptainModeLogic(SupportedHeroes: HeroName[], extraBans?: string[]) {
    allBotHeroes = SupportedHeroes;
    InitDraftPersonalityOnce(SupportedHeroes);

    // Sync optional external bans (!ban chat commands or Customize.Ban)
    externalBanSet = {};
    if (extraBans != null) {
        for (const raw of extraBans) {
            if (raw != null && raw !== "") {
                externalBanSet[string.lower(raw)] = true;
            }
        }
    }

    if (GetGameState() !== GameState.HeroSelection) {
        return;
    }

    const state = GetHeroPickState();
    if (state === HeroPickState.CmCaptainPick) {
        PickCaptain();
        return;
    }

    if (state === HeroPickState.CmPick) {
        SelectsHero();
        return;
    }

    const isBanState = state >= HeroPickState.CmBan1 && state <= HeroPickState.CmBan14;
    const isSelectState = state >= HeroPickState.CmSelect1 && state <= HeroPickState.CmSelect10;
    if (!isBanState && !isSelectState) {
        return;
    }

    const captain = GetCMCaptain();
    if (captain === -1 || !IsPlayerBot(captain) || !IsPlayerInHeroSelectionControl(captain)) {
        // Not our turn — reset trackedState so when control returns in a new phase we roll a fresh delay
        if (trackedState === state) {
            trackedState = -1;
            actedInState = false;
        }
        return;
    }

    // Track state transition & human-like thinking delay
    const now = GetNow();
    if (state !== trackedState) {
        trackedState = state;
        stateEnteredAt = now;
        phaseActDelay = RandomFloat(1.0, 2.2);
        actedInState = false;
        lastAttemptHero = "";
        lastAttemptTime = -999;
    }

    const elapsed = now - stateEnteredAt;
    const timeRemaining = GetCMPhaseTimeRemaining();

    if (!actedInState) {
        if (elapsed >= phaseActDelay || (timeRemaining > 0 && timeRemaining <= 4.0)) {
            if (isBanState) {
                ExecuteBan();
            } else {
                ExecutePick();
            }
        }
    } else if (now - lastAttemptTime >= 2.5) {
        // Engine rejected our previous hero in this exact state (e.g., Valve disabled hero in CM hotfix)
        if (lastAttemptHero !== "") {
            print(`[CM] Engine rejected ${lastAttemptHero} in state ${state}; blacklisting for this draft and retrying.`);
            sessionRejectedHeroes[lastAttemptHero] = true;
        }
        actedInState = false;
        if (isBanState) {
            ExecuteBan();
        } else {
            ExecutePick();
        }
    }
}

// Keep compatibility export called by hero_selection.lua
export function AddToList() {
    if (!IsPlayerBot(GetCMCaptain())) {
        for (const h of allBotHeroes) {
            if (IsCMPickedHero(GetTeam(), h)) {
                let exists = false;
                for (const existing of humanPick) {
                    if (existing === h) {
                        exists = true;
                        break;
                    }
                }
                if (!exists) {
                    humanPick.push(h);
                }
            }
        }
    }
}

// =========================================================================
// CAPTAIN'S MODE LANE & ROLE ASSIGNMENT (Works for Bot Captain, Human Captain, & Reverse CM!)
// =========================================================================

export function CMLaneAssignment(roleAssign: { [team: string]: { [i: number]: number } }, userSwitchedRole?: boolean) {
    const myTeam = GetTeam();
    const sTeamName = GetTeamName(myTeam);
    const teamPlayers = GetTeamPlayers(myTeam);

    // If user manually ran `!pos X`, keep lanes aligned with updated RoleAssignment without overwriting their swap
    if (userSwitchedRole === true) {
        for (let i = 0; i < teamPlayers.length; i++) {
            const r = roleAssign[sTeamName][i + 1];
            if (r != null) {
                HeroLanes[sTeamName][i + 1] = PosToLane(myTeam, r);
            }
        }
        return HeroLanes[sTeamName];
    }

    // Collect selected hero names directly from PlayerIDs (works in HeroSelection, StrategyTime, PreGame, and InProgress!)
    const selectedHeroes: string[] = [];
    const slotIndices: number[] = [];
    const slotPids: number[] = [];
    let sig = "";

    for (let i = 0; i < teamPlayers.length; i++) {
        const pid = teamPlayers[i];
        let heroName = GetSelectedHeroName(pid);
        if (heroName == null || heroName === "") {
            const unit = GetTeamMember(i + 1);
            if (unit != null && unit.IsHero()) {
                heroName = unit.GetUnitName();
            }
        }
        if (heroName != null && heroName !== "") {
            selectedHeroes.push(heroName);
            slotIndices.push(i + 1);
            slotPids.push(pid);
            sig = sig + `${i + 1}:${heroName}|`;
        }
    }

    if (selectedHeroes.length === 0) {
        return HeroLanes[sTeamName];
    }

    if (sig !== lastLaneSignature[sTeamName]) {
        lastLaneSignature[sTeamName] = sig;
        const sol = SolveBestPositions(selectedHeroes);

        for (let k = 0; k < selectedHeroes.length; k++) {
            const h = selectedHeroes[k];
            const idx = slotIndices[k];
            const pid = slotPids[k];
            const pos = sol.assignment[h] || idx;

            roleAssign[sTeamName][idx] = pos;
            HeroLanes[sTeamName][idx] = PosToLane(myTeam, pos);
            PairsHeroNameNRole[sTeamName][h] = PosToRoleString(pos);

            if (RoleModule.HeroPositions != null) {
                RoleModule.HeroPositions[pid] = pos;
            }
        }
    }

    return HeroLanes[sTeamName];
}
