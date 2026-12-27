import { HeroName } from "bots/ts_libs/dota/heroes";
import { GetSynergyScore, IsCounter, IsSynergy } from "bots/FunLib/aba_matchups";
import { cmState, ScoredCandidate } from "./state";
import {
    CountOpenFlexiblePositions,
    DampenSigned,
    EvaluateArchetypeBonus,
    EvaluateCompBalance,
    GetEnemyAdvantage,
    GetMetaBanScore,
    GetMetaPickScore,
    GetPosWeight,
    SoftmaxPickTop,
    SolveBestPositions,
} from "./scoring";

// =========================================================================
// NORMAL CAPTAIN'S MODE (Pure Real-Human BP)
// =========================================================================

export function ChooseNormalCMBan(available: HeroName[], allyDrafted: HeroName[], enemyDrafted: HeroName[]): ScoredCandidate {
    // Respect explicit user chat !ban / Customize.Ban first if available in CM
    for (const h of available) {
        if (cmState.externalBanSet[h]) {
            return { hero: h, score: 999, pos: 0, posWeight: 0, reason: "user_ban" };
        }
    }

    const totalDrafted = allyDrafted.length + enemyDrafted.length;

    // Phase 1 Bans (before any hero is picked): ban high-meta 7.42a threats + captain respect-ban variety
    if (totalDrafted === 0) {
        const metaScored: ScoredCandidate[] = [];
        for (const h of available) {
            const ms = GetMetaBanScore(h) + (cmState.banFearJitter[h] || 0);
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
        const metaTie = GetMetaBanScore(b) * 0.18 + (cmState.banFearJitter[b] || 0) * 0.65;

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

export function ChooseNormalCMPick(available: HeroName[], allyDrafted: HeroName[], enemyDrafted: HeroName[]): ScoredCandidate {
    // Filter out user-banned heroes unless nothing else remains
    let pool: HeroName[] = [];
    for (const h of available) {
        if (!cmState.externalBanSet[h]) {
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
            const comfortScore = cmState.captainComfort[c] || 0;

            const total = counterScore * counterWeight + synScore * 0.85 + posFitScore + phaseBonus + compScore + metaScore + archScore + comfortScore;

            list.push({
                hero: c,
                score: total,
                pos: assignedPos,
                posWeight: assignedPosW,
                reason: `pos=${assignedPos}(${assignedPosW}%) ctr=${math.floor(counterScore * 10) / 10} syn=${math.floor(synScore * 10) / 10} arch=${cmState.draftArchetype}`,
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
