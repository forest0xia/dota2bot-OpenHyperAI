import { GameMode, GameState, HeroPickState, Lane, Team } from "bots/ts_libs/dota";
import { HeroName } from "bots/ts_libs/dota/heroes";
import { IsHeroCMEnabled } from "bots/FunLib/aba_draft_meta";
import * as RoleModule from "bots/FunLib/aba_role";
import { cmState, InitDraftPersonalityOnce, PairsHeroNameNRole } from "./state";
import { SolveBestPositions } from "./scoring";
import { ChooseNormalCMBan, ChooseNormalCMPick } from "./normal_draft";
import { ChooseReverseCMBan, ChooseReverseCMPick } from "./reverse_draft";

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

// Cache last solved hero-set signature so CMLaneAssignment doesn't recompute redundantly every frame
let lastLaneSignature: { [team: string]: string } = {
    TEAM_RADIANT: "",
    TEAM_DIRE: "",
};

function GetNow(): number {
    if (RealTime != null) {
        return RealTime();
    }
    return GameTime();
}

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

function IsAvailableForCM(hero: string): boolean {
    if (hero == null || hero === "") return false;
    if (cmState.sessionRejectedHeroes[hero]) return false;
    if (!IsHeroCMEnabled(hero)) return false;
    if (IsCMBannedHero(hero)) return false;
    if (IsCMPickedHero(GetTeam(), hero)) return false;
    if (IsCMPickedHero(GetOpposingTeam(), hero)) return false;
    return true;
}

function GetAvailableCMHeroes(): HeroName[] {
    const out: HeroName[] = [];
    for (const h of cmState.allBotHeroes) {
        if (IsAvailableForCM(h)) {
            out.push(h);
        }
    }
    return out;
}

function GetCMPickedHeroesForTeam(team: Team): HeroName[] {
    const out: HeroName[] = [];
    for (const h of cmState.allBotHeroes) {
        if (IsCMPickedHero(team, h)) {
            out.push(h);
        }
    }
    return out;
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
    const choice = isReverse ? ChooseReverseCMBan(available, myDrafted, enemyDrafted) : ChooseNormalCMBan(available, myDrafted, enemyDrafted);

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
    const choice = isReverse ? ChooseReverseCMPick(available, myDrafted, enemyDrafted) : ChooseNormalCMPick(available, myDrafted, enemyDrafted);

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
    cmState.allBotHeroes = SupportedHeroes;
    InitDraftPersonalityOnce(SupportedHeroes);

    // Sync optional external bans (!ban chat commands or Customize.Ban)
    cmState.externalBanSet = {};
    if (extraBans != null) {
        for (const raw of extraBans) {
            if (raw != null && raw !== "") {
                cmState.externalBanSet[string.lower(raw)] = true;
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
            cmState.sessionRejectedHeroes[lastAttemptHero] = true;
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
        for (const h of cmState.allBotHeroes) {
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
