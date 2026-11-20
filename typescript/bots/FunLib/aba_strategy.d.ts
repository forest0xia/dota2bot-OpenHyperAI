import { Lane, Unit, Vector } from "bots/ts_libs/dota";

export interface FightEval {
    allyPower: number;
    enemyPower: number;
    ratio: number;
    allyCount: number;
    enemyCount: number;
    winnable: boolean;
    suicide: boolean;
}

export interface TeamCombatPowerEval {
    allyPower: number;
    enemyPower: number;
    ratio: number;
    aliveAllies: number;
    aliveEnemies: number;
}

export interface PushTimelineState {
    isTurbo: boolean;
    t1Deadline: number;
    t2Deadline: number;
    t1Standing: Record<Lane, boolean>;
    t2Standing: Record<Lane, boolean>;
    anyT1: boolean;
    anyT2: boolean;
    pushT1Now: boolean;
    pushT2Now: boolean;
}

export interface HighGroundPushEval {
    allowed: boolean;
    allyPower: number;
    enemyPower: number;
    lead: number;
    aliveAllies: number;
    aliveEnemies: number;
}

export interface PushCampaignEval {
    active: boolean;
    lane: Lane | null;
    targetTier: number;
    reason: string;
    hgAllowed: boolean;
    lead: number;
    teamPowerRatio: number;
    startedAt?: number;
}

export interface HighGroundStagingStatus {
    ready: boolean;
    aliveAllies: number;
    stagedAllies: number;
    aliveEnemies: number;
}

export interface TowerDefenseEval {
    decision: string;
    assigned: boolean;
    desire: number;
    attackerCount: number;
    attackerNW: number;
    undefendable: boolean;
    needHuman: boolean;
}

export interface GankOrder {
    active: boolean;
    kind?: string;
    targetPid?: number | null;
    targetLoc?: Vector | null;
    shouldWaitForSquad?: boolean;
    squadCount?: number;
    desire: number;
}

export function UpdateTracker(): any;
export function ComputeHeroPower(nw: number, level: number, hpPct: number): number;
export function EvaluateAreaFight(loc: Vector, radius?: number, extraAllyBot?: Unit | null): FightEval;
export function EvaluateLocalFight(bot: Unit, radius?: number): FightEval;
export function EvaluateTeamCombatPower(): TeamCombatPowerEval;
export function GetLaneTier(lane: Lane): number;
export function IsLaneRazed(lane: Lane): boolean;
export function AreAllLanesRazed(): boolean;
export function GetPushTimelineState(): PushTimelineState;
export function EvaluateHighGroundPush(): HighGroundPushEval;
export function GetActivePushCampaign(): PushCampaignEval | null;
export function EvaluatePushCampaign(bot: Unit, preferredLane: Lane | null): PushCampaignEval;
export function GetHighGroundStagingStatus(lane: Lane, laneFrontLoc: Vector): HighGroundStagingStatus;
export function EvaluateTowerDefense(bot: Unit, lane: Lane, building: Unit | null, tier: number): TowerDefenseEval;
export function IsTowerUndefendable(tower: Unit | null): boolean;
export function IsAssignedDefender(bot: Unit): boolean;
export function IsBehindMidGame(): boolean;
export function HasActiveCarryFarmers(): boolean;
export function GetBotGankOrder(bot: Unit): GankOrder;
export function IsInGankSquad(bot: Unit): boolean;
export function AnnounceHighGroundPush(bot: Unit, lane?: Lane): void;
