import { HeroName } from "bots/ts_libs/dota/heroes";
import { DraftMeta } from "bots/FunLib/aba_draft_meta";
import { HeroRolesMap } from "bots/FunLib/aba_hero_roles_map";
import { GetSynergyScore, IsCounter, IsSynergy } from "bots/FunLib/aba_matchups";
import { cmState, ScoredCandidate } from "./state";
import { Clamp, DampenSigned, GetEnemyAdvantage, GetPosWeight, SoftmaxPickTop } from "./scoring";

// =========================================================================
// REVERSE CAPTAIN'S MODE (Chaos / Grief Draft FOR Enemy + Counter-Sabotage)
// Verified via server.dll:
//   CMPickHero(hero) assigns `hero` to GetOpposingTeam() in GAMEMODE_REVERSE_CM!
//   Therefore:
//     myPlayDraft    = GetCMPickedHeroesForTeam(GetTeam())         (heroes WE will play)
//     enemyPlayDraft = GetCMPickedHeroesForTeam(GetOpposingTeam()) (heroes ENEMY will play)
// =========================================================================

// Reverse CM grief theme chosen once per draft ("ALL_POS5" or "ALL_POS1")
let reverseTheme: "ALL_POS5" | "ALL_POS1" | null = null;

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
            if (roles.disabler === 0)
                score = score + 2.2; // Zero-stun greedy carries!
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

export function ChooseReverseCMPick(available: HeroName[], myPlayDraft: HeroName[], enemyPlayDraft: HeroName[]): ScoredCandidate {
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

        const jitter = cmState.reverseJitter[c] || 0;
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

export function ChooseReverseCMBan(available: HeroName[], myPlayDraft: HeroName[], enemyPlayDraft: HeroName[]): ScoredCandidate {
    for (const h of available) {
        if (cmState.externalBanSet[h]) {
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
            const sameAsEnemyTheme = (myTheme === "ALL_POS5" && ourPos5Count >= 2) || (myTheme === "ALL_POS1" && ourPos1Count >= 2);
            if (!sameAsEnemyTheme && ScoreReverseGriefPotential(b, myTheme) > 5.5) {
                preserveWeaponPenalty = -1.2;
            }
        }

        const total = trapScore + vulnerabilityScore * 1.2 + preserveWeaponPenalty + (cmState.banFearJitter[b] || 0) * 0.8;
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
