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
    isCounterPush?: boolean;
}

export interface HighGroundStagingStatus {
    ready: boolean;
    aliveAllies: number;
    stagedAllies: number;
    aliveEnemies: number;
    waveCreeps?: number;
}

export interface TeamObjectiveInfo {
    active: boolean;
    posture?: "offensive" | "defensive" | "neutral";
    type: "none" | "defend" | "tormentor" | "roshan" | "push" | "gank";
    lane?: Lane | null;
    targetTier?: number;
    loc?: Vector | null;
    allowDeviator: boolean;
    humanMode: string;
    humanLane?: Lane | null;
    humanDeviating: boolean;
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
    lane?: Lane | null;
    targetPid?: number | null;
    targetLoc?: Vector | null;
    shouldWaitForSquad?: boolean;
    squadCount?: number;
    wantSmoke?: boolean;
    smokeCarrierPid?: number | null;
    smokeRallyLoc?: Vector | null;
    squadNearCarrier?: number;
    isSmoked?: boolean;
    is41Split?: boolean;
    isBehind?: boolean;
    desire: number;
}

export interface BehindState {
    isBehind: boolean;
    manageableDeficit: boolean;
    nwDeficit: number;
    powerRatio: number;
}

export interface TeamEconomySummary {
    totalAllyNW: number;
    totalEnemyNW: number;
    totalLead: number;
    stalemateDuration: number;
}

export interface TormentorDecision {
    active: boolean;
    lockLevel: "none" | "soft" | "hard";
    phase: string;
    tormentorLoc?: Vector;
    stagingLoc?: Vector;
    waitingLoc?: Vector;
    tormentorUnit?: Unit | null;
    alliesReady: number;
    canAttack: boolean;
    needHeal: boolean;
    criticalLow: boolean;
    respawnedTP: boolean;
    holdOutside?: boolean;
    exitAura?: boolean;
    desire: number;
}

export interface RoshanDecision {
    active: boolean;
    isSolo: boolean;
    phase: string;
    reason: string;
    roshanLoc: Vector;
    stagingLoc?: Vector;
    needHeal?: boolean;
    desire: number;
}

export function UpdateTracker(): any;
export function GetTeamEconomySummary(): TeamEconomySummary;
export function ComputeHeroPower(nw: number, level: number, hpPct: number): number;
export function GetUnitDisablePowerMultiplier(unit: Unit | null): number;
export function EvaluateAreaFight(loc: Vector, radius?: number, extraAllyBot?: Unit | null): FightEval;
export function EvaluateLocalFight(bot: Unit, radius?: number): FightEval;
export function EvaluateTeamCombatPower(): TeamCombatPowerEval;
export function GetLaneTier(lane: Lane): number;
export function IsLaneRazed(lane: Lane): boolean;
export function AreAllLanesRazed(): boolean;
export function IsPastEnemyBarracksLine(pos: Vector | null, allowLane?: Lane, allowOnWipe?: boolean): boolean;
export function HasHighSoloEscape(bot: Unit): boolean;
export function CanSoloCrossHalfCourt(bot: Unit, loc: Vector | null): boolean;
export function GetCoreHalfSidePreference(bot: Unit, loc: Vector | null): number;
export function IsLaneLocationSafeToFarm(lane: Lane, loc: Vector): boolean;
export function HasAlliedMeleeCreepTankingTower(bot: Unit, tower: Unit | null): boolean;
export function CountAlliedWaveCreepsNear(loc: Vector | null, radius?: number): number;
export function CanTankTowerDamage(bot: Unit, tower: Unit | null): boolean;
export function IsSiegeTankOrHeartHolder(bot: Unit, refLoc?: Vector | null, tower?: Unit | null): LuaMultiReturn<[boolean, string]>;
export function GetTeamObjective(): TeamObjectiveInfo;
export function CanBotDeviateFromTeamObjective(bot: Unit): boolean;
export function GetPushTimelineState(): PushTimelineState;
export function EvaluateHighGroundPush(): HighGroundPushEval;
export function GetActivePushCampaign(): PushCampaignEval | null;
export function ShouldJoinPushCampaign(bot: Unit): boolean;
export function ShouldDisbandLowHPPush(bot?: Unit | null): boolean;
export function EvaluatePushCampaign(bot: Unit, preferredLane: Lane | null): PushCampaignEval;
export function GetHighGroundStagingStatus(lane: Lane, laneFrontLoc: Vector): HighGroundStagingStatus;
export function GetOuterPushStagingReady(lane: Lane, tier: number, objLoc: Vector): boolean;
export function EvaluateTowerDefense(bot: Unit, lane: Lane, building: Unit | null, tier: number): TowerDefenseEval;
export function IsTowerUndefendable(tower: Unit | null): boolean;
export function IsAssignedDefender(bot: Unit): boolean;
export function IsHighGround3ManActive(): boolean;
export function GetHighGroundFocusTarget(bot: Unit, lane: Lane, hubLoc: Vector): Unit | null;
export function GetBehindState(): BehindState;
export function IsTeamBehind(): boolean;
export function IsBehindMidGame(): boolean;
export function GetEnemyCoreAndClusterZones(maxAge?: number): any[];
export function IsLocationThreatenedByEnemyCoreOrGroup(bot: Unit, loc: Vector | null, customRadius?: number): boolean;
export function GetSafeFarmScore(bot: Unit, loc: Vector | null, isLane?: boolean): LuaMultiReturn<[number, boolean]>;
export function PickBestSafeNeutralCamp(bot: Unit, availableCampList: any[]): any | null;
export function GetDefensiveWardBonus(bot: Unit, spotLoc: Vector | null): number;
export function HasActiveCarryFarmers(): boolean;
export function GetBotGankOrder(bot: Unit): GankOrder;
export function IsInGankSquad(bot: Unit): boolean;
export function AnnounceHighGroundPush(bot: Unit, lane?: Lane): void;
export function RecordTormentorKilled(killTime?: number, killedHereLoc?: Vector | null): void;
export function GetTormentorLockLevel(): "none" | "soft" | "hard";
export function EvaluateTormentorDecision(bot: Unit): TormentorDecision;
export function CanUrsaSoloRoshan(bot: Unit): boolean;
export function IsRoshanCommitted(): boolean;
export interface CampClearEstimate {
    clearSec: number;
    creepCount: number;
    totalEHP: number;
    target: Unit | null;
    hasAncient: boolean;
    injured: boolean;
}

export function EstimateHeroCampDPS(bot: Unit, creepCount?: number): number;
export function EstimateCampClearTime(bot: Unit, creeps: Unit[]): CampClearEstimate;
export function FindFastOpportunisticNeutralTarget(bot: Unit, maxRange?: number, maxClearSec?: number): Unit | null;
export function FindQuickPushGapCampToPeek(bot: Unit, anchorLoc: Vector, maxDistFromAnchor?: number): Vector | null;
export function TryFarmDuringStagingWait(bot: Unit, anchorLoc: Vector, maxCampDist?: number, maxClearSec?: number, allowSafeWave?: boolean): boolean;
export function IsOnlyAllyHoldingLane(bot: Unit, lane?: Lane): boolean;
export function DoesMidNeedRuneHelp(): boolean;
export function IsLanePushedToEnemyTower(lane: Lane, maxDistFromEnemyT1?: number): boolean;
export function EvaluateRoshanDecision(bot: Unit): RoshanDecision;
export interface OrganicLanePushEval {
    allow: boolean;
    mustPeel: boolean;
    desire: number;
    mode: string;
    reason: string;
}
export function GetTowerHeroEquivalent(nEnemies: number): number;
export function CountIncomingEnemyTPsNear(loc: Vector | null, radius?: number): number;
export function GetHGThreatLaneCorePid(defendLane: Lane): number | null;
export function IsBotFinishingDistantCamp(bot: Unit, pushObjLoc: Vector | null, pushTier?: number): boolean;
export interface LocationControlInfo {
    quadrant: string;
    control: string;
    isOurSide: boolean;
    isEnemySide: boolean;
    isContested: boolean;
    isOurControlled: boolean;
    isEnemyControlled: boolean;
    zoneRisk: number;
}
export function GetLocationControlInfo(loc: Vector | null): LocationControlInfo;
export function EvaluateOrganicLanePush(bot: Unit, lane: Lane): OrganicLanePushEval;
