import { HeroName } from "bots/ts_libs/dota/heroes";

export type MatchupsTable = { [hero: string]: { [enemy: string]: number } | undefined };

export type ScoredCandidate = {
    hero: HeroName;
    score: number;
    pos: number;
    posWeight: number;
    reason: string;
};

export interface PositionSolution {
    assignment: { [hero: string]: number };
    usedPositions: { [pos: number]: boolean };
    openPositions: number[];
    totalScore: number;
}

// Per-match Captain Personality (prevents deterministic overfitting across matches while keeping sharp counter-BP)
export type DraftArchetype = "TEAMFIGHT" | "TEMPO_PUSH" | "PICKOFF_GANK" | "FOUR_PROTECT_ONE" | "BALANCED_FLEX";

export const ALL_ARCHETYPES: DraftArchetype[] = ["TEAMFIGHT", "TEMPO_PUSH", "PICKOFF_GANK", "FOUR_PROTECT_ONE", "BALANCED_FLEX"];

export const PairsHeroNameNRole: { [team: string]: { [heroName: string]: string } } = {
    TEAM_RADIANT: {},
    TEAM_DIRE: {},
};

// Shared cross-module mutable state inside a single `export const` table so tstl value-copy imports always read live fields
export const cmState: {
    allBotHeroes: HeroName[];
    externalBanSet: { [hero: string]: boolean };
    sessionRejectedHeroes: { [hero: string]: boolean };
    personalityInitialized: boolean;
    draftArchetype: DraftArchetype;
    captainComfort: { [hero: string]: number };
    banFearJitter: { [hero: string]: number };
    reverseJitter: { [hero: string]: number };
} = {
    allBotHeroes: [],
    externalBanSet: {},
    sessionRejectedHeroes: {},
    personalityInitialized: false,
    draftArchetype: "BALANCED_FLEX",
    captainComfort: {},
    banFearJitter: {},
    reverseJitter: {},
};

export function InitDraftPersonalityOnce(heroes: HeroName[]) {
    if (cmState.personalityInitialized || heroes.length === 0) {
        return;
    }
    cmState.personalityInitialized = true;
    cmState.draftArchetype = ALL_ARCHETYPES[RandomInt(1, ALL_ARCHETYPES.length) - 1];
    cmState.captainComfort = {};
    cmState.banFearJitter = {};
    cmState.reverseJitter = {};
    for (const h of heroes) {
        // Real human captains have match-day hero comfort pools & respect-ban preferences
        let comfort = RandomFloat(-2.0, 2.4);
        // ~15% signature comfort heroes per captain per match
        if (RandomInt(1, 100) <= 15) {
            comfort = comfort + RandomFloat(1.0, 2.2);
        }
        cmState.captainComfort[h] = comfort;
        cmState.banFearJitter[h] = RandomFloat(-1.4, 2.0);
        cmState.reverseJitter[h] = RandomFloat(-2.6, 2.6);
    }
    print(`[CM] Draft personality initialized: archetype=${cmState.draftArchetype}`);
}
