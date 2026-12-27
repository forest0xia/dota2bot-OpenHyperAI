// let TS accept these Lua globals
declare function GetScriptDirectory(): string;

import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
import { BotActionDesire, BotMode, BotModeDesire, Lane, Unit, Vector } from "bots/ts_libs/dota";
import { add } from "bots/ts_libs/utils/native-operators";
import {
    BASE_THREAT_HOLD,
    BASE_THREAT_RADIUS,
    getDefendState,
    GetHighGroundEdgeWaitPoint,
    IsBaseThreatActive,
    IsValidBuildingTarget,
    MAX_DESIRE_CAP,
    nTeam,
    PING_DELTA,
    setBaseThreatUntil,
    updateDefendGameStateCache,
    updateDefendLocationStateCache,
    updateDefendUnitStateCache,
} from "./cache";
import { GetFurthestBuildingOnLane, GetThreatenedLane, ShouldDefend, WeightedEnemiesAroundLocation } from "./threat_buildings";

// Avoid static resolution; mirror Lua's pcall(require(...))
let [okLoc, Localization] = pcall(require, GetScriptDirectory() + "/FunLib/localization");
if (!okLoc) Localization = { Get: (_: string) => "Defend here!" };

// Ping teammates to defend (rate-limited; role-aware)
function ConsiderPingedDefend(bot: Unit, lane: Lane, desire: number, building: Unit | null, tier: number, nEffAllies: number, nEnemies: number) {
    const gameState = updateDefendGameStateCache();
    if (gameState.isLaningPhase || gameState.aliveAllyCount === 0) return;
    if (!IsValidBuildingTarget(building)) return;
    if (tier < 2 || desire <= 0.5) return;
    if (!ShouldDefend(bot, building, 1600)) return;

    (jmz.Utils as any)["GameStates"] = (jmz.Utils as any)["GameStates"] || {};
    (jmz.Utils as any)["GameStates"]["defendPings"] = (jmz.Utils as any)["GameStates"]["defendPings"] || { pingedTime: GameTime() };
    const defendPings = (jmz.Utils as any)["GameStates"]["defendPings"];

    if (nEffAllies >= 1 && nEffAllies >= nEnemies) return;
    if (GameTime() - defendPings.pingedTime <= 6.0) return;

    const saferLoc = add(jmz.AdjustLocationWithOffsetTowardsFountain(building.GetLocation(), 850), RandomVector(50));

    const retreaters = jmz.GetRetreatingAlliesNearLoc(saferLoc, 1600);
    if (retreaters.length === 0) {
        bot.ActionImmediate_Chat(Localization.Get("say_come_def"), false);
        bot.ActionImmediate_Ping(saferLoc.x, saferLoc.y, false);
        defendPings.pingedTime = GameTime();
        defendPings.lane = lane;
    }
}

// --- Panic hint: lane-gated floor without early returns ---
type PanicHint = { active: boolean; floor: number; forceLoc?: Vector };

export function GetDefendDesire(bot: Unit, lane: Lane): BotModeDesire {
    // 0) quick invalid checks
    if (bot.IsInvulnerable() || !bot.IsHero() || !bot.IsAlive() || !bot.GetUnitName().includes("hero") || bot.IsIllusion()) {
        return BotModeDesire.None;
    }

    // (pre) compute dynamic TTL and include threatened lane in key when base/HG pressure is present
    // const baseThreatNow = IsBaseThreatActive();
    // const enemiesOnHGNow = jmz.Utils.CountEnemyHeroesOnHighGround(nTeam);
    // const threatenedLaneNow = baseThreatNow || enemiesOnHGNow >= 1 ? GetThreatenedLane() : lane;

    // const cacheTTL = baseThreatNow || enemiesOnHGNow >= 1 ? 0.2 : 0.6;
    // const cacheKey = `DefendDesire:${bot.GetPlayerID()}:${lane ?? -1}:${threatenedLaneNow}`;

    // const cachedVar = jmz.Utils.GetCachedVars(cacheKey, cacheTTL);
    // if (cachedVar != null) {
    //     (bot as any).defendDesire = cachedVar;
    //     return cachedVar;
    // }

    // 2) compute and publish
    const res = GetDefendDesireHelper(bot, lane);
    // jmz.Utils.SetCachedVars(cacheKey, res);
    (bot as any).defendDesire = res;
    return res;
}

export function GetDefendDesireHelper(bot: Unit, lane: Lane): BotModeDesire {
    if ((bot as any).laneToDefend == null) (bot as any).laneToDefend = lane;
    if ((bot as any).DefendLaneDesire == null) (bot as any).DefendLaneDesire = [0, 0, 0];

    // Update caches
    const gameState = updateDefendGameStateCache();
    const locationState = updateDefendLocationStateCache();
    const unitState = updateDefendUnitStateCache();

    // currentTime = gameState.currentTime; // Using cached value directly
    const team = gameState.team;
    const ancient = gameState.ourAncient;

    // Per-bot state — avoids cross-bot data races from module-level vars
    const ds = getDefendState(bot);
    ds.defendLoc = locationState.laneFronts[lane];
    const distanceToDefendLoc = GetUnitToLocationDistance(bot, ds.defendLoc);

    // -- 如果不在当前线上，且等级低，不防守
    const botLevel = bot.GetLevel();
    if (
        bot.GetAssignedLane() !== lane &&
        distanceToDefendLoc > 3000 &&
        ((jmz.GetPosition(bot) === 1 && botLevel < 6) ||
            (jmz.GetPosition(bot) === 2 && botLevel < 6) ||
            (jmz.GetPosition(bot) === 3 && botLevel < 5) ||
            (jmz.GetPosition(bot) === 4 && botLevel < 4) ||
            (jmz.GetPosition(bot) === 5 && botLevel < 4))
    ) {
        return BotModeDesire.None;
    }

    // -- 如果等级低，不防守
    if (botLevel < 3) {
        return BotModeDesire.None;
    }

    // First Tormentor hard lock: forbid tower defense until 1st Tormentor is killed
    // (Subsequent Tormentors use "soft" lock which ALLOWS tower defense!)
    if (Strategy.GetTormentorLockLevel() === "hard") {
        (bot as any)._defendReason = "yield_tormentor_hard";
        return BotModeDesire.None;
    }

    // Pre-fetch building + tier and run economic / proportional tower defense evaluation
    const [furthestBuilding, urgentMul, buildingTier] = GetFurthestBuildingOnLane(lane);
    if (!IsValidBuildingTarget(furthestBuilding)) {
        return BotModeDesire.None;
    }
    const defenseEval = Strategy.EvaluateTowerDefense(bot, lane, furthestBuilding, buildingTier);

    // If T1/T2 is economically undefendable, waiting on human, or yielded for push/Roshan/Tormentor:
    if (
        defenseEval.decision === "give_up" ||
        defenseEval.decision === "wait_human" ||
        defenseEval.decision === "yield_tormentor" ||
        defenseEval.decision === "yield_roshan" ||
        defenseEval.decision === "skip_push_priority"
    ) {
        (bot as any)._defendReason = defenseEval.decision;
        return BotModeDesire.None;
    }
    // If proportional T1/T2 defense OR manageable-deficit 3-man HG defense and this bot was NOT assigned: stay farming!
    if ((defenseEval.decision === "defend_proportional" || defenseEval.decision === "defend_hg_3man") && !defenseEval.assigned) {
        (bot as any)._defendReason = "skip_unassigned_farm";
        return BotModeDesire.None;
    }

    const recentlyHit = bot.WasRecentlyDamagedByAnyHero(5) || bot.WasRecentlyDamagedByTower(5);

    // --- Base-first policy ---
    const threatenedLane = GetThreatenedLane();

    // Panic hint (no early return): HG pressure or ancient poke
    let panic: PanicHint = { active: false, floor: 0 };

    // Count enemies around Ancient/T4 (strictly inside base core) & on our high ground
    const enemiesAtAncient = ancient !== null ? jmz.Utils.CountEnemyHeroesNear(ancient.GetLocation(), BASE_THREAT_RADIUS) : 0;
    const enemiesOnHG = jmz.Utils.CountEnemyHeroesOnHighGround(gameState.team);
    const allowHGPanic = enemiesAtAncient >= 1 || buildingTier >= 4 || defenseEval.decision !== "defend_hg_3man" || defenseEval.assigned;

    // Any enemy hero on our high ground or hitting Ancient/T3/Barracks → MUST DEFEND (respecting 3-man HG split!)
    if (allowHGPanic && (enemiesOnHG >= 1 || enemiesAtAncient >= 1 || (buildingTier >= 3 && defenseEval.attackerCount >= 1))) {
        if (lane !== threatenedLane && !(buildingTier >= 3 && defenseEval.attackerCount >= 1)) {
            return BotModeDesire.VeryLow;
        }
        // Only activate Ancient-tethering baseThreatUntil when enemies are ACTUALLY near T4/Ancient
        // (prevents T3/Barracks defenders from running back and turtling behind T4!)
        if (enemiesAtAncient >= 1 || buildingTier >= 4) {
            setBaseThreatUntil(DotaTime() + BASE_THREAT_HOLD);
        }
        const targetAnchor =
            enemiesAtAncient >= 1 && ancient !== null
                ? jmz.AdjustLocationWithOffsetTowardsFountain(ancient.GetLocation(), 250)
                : GetHighGroundEdgeWaitPoint(nTeam, lane);
        panic = { active: true, floor: 0.96, forceLoc: targetAnchor };
        (bot as any).laneToDefend = lane;
        if (enemiesAtAncient >= 1 || buildingTier >= 4) {
            const enemyTeamIds = GetTeamPlayers(gameState.enemyTeam);
            const incoming = GetIncomingTeleports().filter(tp => {
                if (!tp) return false;
                const isEnemy = enemyTeamIds.some(id => id === tp.playerid);
                const tpLaneLoc =
                    threatenedLane === Lane.Top
                        ? GetLaneFrontLocation(nTeam, Lane.Top, 0)
                        : threatenedLane === Lane.Bot
                          ? GetLaneFrontLocation(nTeam, Lane.Bot, 0)
                          : GetLaneFrontLocation(nTeam, Lane.Mid, 0);
                return !isEnemy && jmz.GetDistance(tp.location, tpLaneLoc) <= 3000;
            });
            if (incoming.length >= 1) {
                setBaseThreatUntil(DotaTime() + BASE_THREAT_HOLD + 4);
            }
        }
    }

    // Don't abandon a team push to defend an outer T1/T2 from creeps alone (never blocks HG/Ancient panic!)
    if (!panic.active && defenseEval.attackerCount === 0) {
        let teamIsPushing = false;
        for (let i = 1; i <= GetTeamPlayers(nTeam).length; i++) {
            const member = GetTeamMember(i);
            if (member && member !== bot && member.IsAlive()) {
                const mode = member.GetActiveMode();
                if (mode === BotMode.PushTowerTop || mode === BotMode.PushTowerMid || mode === BotMode.PushTowerBot) {
                    const alliesNear = jmz.GetAlliesNearLoc(member.GetLocation(), 1600);
                    if (alliesNear.length >= 3) {
                        teamIsPushing = true;
                        break;
                    }
                }
            }
        }
        if (teamIsPushing) {
            return BotModeDesire.VeryLow;
        }
    }

    // Base threat detection (sticky): heroes start, creeps can only extend
    const isBaseThreatActive = IsBaseThreatActive();
    if (ancient) {
        const heroesNearAncient = jmz.Utils.CountEnemyHeroesNear(ancient.GetLocation(), BASE_THREAT_RADIUS);
        if (heroesNearAncient >= 1) {
            setBaseThreatUntil(DotaTime() + BASE_THREAT_HOLD);
        } else if (isBaseThreatActive) {
            const creepWeight = WeightedEnemiesAroundLocation(ancient.GetLocation(), BASE_THREAT_RADIUS);
            if (creepWeight >= 2) {
                setBaseThreatUntil(DotaTime() + 1.5); // small top-up only
            }
        }
    }

    // If panic wants to force a safer anchor, do it before distance-dependent math
    if (panic.active && panic.forceLoc) {
        ds.defendLoc = panic.forceLoc;
    } else if (isBaseThreatActive && ancient) {
        ds.defendLoc = jmz.AdjustLocationWithOffsetTowardsFountain(ancient.GetLocation(), 300);
    }

    if (isBaseThreatActive) {
        // defend near Ancient but only on the threatened lane
        if (lane !== threatenedLane) {
            return BotModeDesire.VeryLow;
        }
    } else {
        // Opportunistically use enemy lanefront ONLY if not in base threat
        if (jmz.Utils.GetLocationToLocationDistance(gameState.teamFountainTpPoint, ds.defendLoc) < 3000) {
            const enemyLaneFront = locationState.enemyLaneFronts[lane];
            const eNear = jmz.GetLastSeenEnemiesNearLoc(enemyLaneFront, 1600);
            const aNear = jmz.GetAlliesNearLoc(enemyLaneFront, 1600);
            if (GetUnitToLocationDistance(bot, enemyLaneFront) > bot.GetAttackRange() && eNear.length <= aNear.length + 1) {
                ds.defendLoc = enemyLaneFront;
                // Removed: Action_AttackMove was a side-effect in desire function
            }
        }
    }

    ds.distanceToLane[lane] = GetUnitToLocationDistance(bot, ds.defendLoc);
    ds.nInRangeAlly = jmz.GetNearbyHeroes(bot, 1600, false, BotMode.None);
    ds.nInRangeEnemy = jmz.GetLastSeenEnemiesNearLoc(bot.GetLocation(), 1600);

    ds.weAreStronger = jmz.WeAreStronger(bot, 2500);
    // aliveAllyHeroes = gameState.aliveAllyCount; // Using cached value directly

    // Bail-outs to avoid conflicts (NEVER bail out just because an enemy is within 1600u of a defender!)
    const pos = jmz.GetPosition(bot);
    const bMyLane = bot.GetAssignedLane() === lane;
    if (
        !panic.active &&
        !defenseEval.assigned &&
        ((!bMyLane && pos === 1 && gameState.isLaningPhase) || // keep carry safe early
            (jmz.IsDoingRoshan(bot) && jmz.GetAlliesNearLoc(jmz.GetCurrentRoshanLocation(), 2800).length >= 3) ||
            (jmz.IsDoingTormentor(bot) &&
                (jmz.GetAlliesNearLoc(jmz.GetTormentorLocation(team), 1600).length >= 2 || jmz.GetAlliesNearLoc(jmz.GetTormentorWaitingLocation(team), 2500).length >= 2) &&
                enemiesAtAncient === 0))
    ) {
        return BotModeDesire.VeryLow;
    }

    // Human priority ping (use a hint floor instead of early-return)
    let pingFloor = 0;
    const [human, humanPing] = jmz.GetHumanPing();
    if (human && humanPing && !humanPing.normal_ping && DotaTime() > 0) {
        const [isPinged, pingedLane] = jmz.IsPingCloseToValidTower(gameState.team, humanPing, 800, 5.0);
        if (isPinged && lane === pingedLane && GameTime() < humanPing.time + PING_DELTA) {
            (bot as any).laneToDefend = lane;
            pingFloor = 0.95;
        }
    }

    // Use ShouldDefend to gate/dampen
    const shouldDef = ShouldDefend(bot, furthestBuilding, 1600);
    const isBaseBuilding = buildingTier >= 3;
    const creepsNearBuilding = unitState.enemyCreeps.some(
        u => jmz.IsValid(u) && GetUnitToUnitDistance(furthestBuilding, u) <= (isBaseBuilding ? 1200 : 900)
    );

    if (!shouldDef) {
        const dist = ds.distanceToLane[lane];
        const tp = jmz.GetItem2(bot, "item_tpscroll");
        const nearEnemiesAtBuilding = jmz.GetLastSeenEnemiesNearLoc(furthestBuilding.GetLocation(), 1200);
        if (
            (!jmz.CanCastAbility(tp) && dist && dist > 4000 && nearEnemiesAtBuilding.length === 0 && !creepsNearBuilding) ||
            (nearEnemiesAtBuilding.length === 0 && !creepsNearBuilding && jmz.GetAlliesNearLoc(furthestBuilding.GetLocation(), 1600).length >= 1)
        ) {
            return BotModeDesire.VeryLow;
        }
    }

    let nDefendDesire = GetDefendLaneDesire(lane);

    // Avoid dogpile if enemies absent & allies/core already covering
    const hub = IsValidBuildingTarget(furthestBuilding) ? furthestBuilding.GetLocation() : GetLaneFrontLocation(nTeam, lane, 0);

    // Use hub (not defendLoc) for these two gates:
    const lEnemies = jmz.GetLastSeenEnemiesNearLoc(hub, 2500);
    const nDefendAllies = jmz.GetAlliesNearLoc(hub, 2500);
    const nEffAllies = nDefendAllies.length + jmz.Utils.GetAllyIdsInTpToLocation(hub, 2500).length;

    if (lEnemies.length === 0 && !creepsNearBuilding && (jmz.GetAlliesNearLoc(hub, 1600).length >= 2 || jmz.IsCore(bot))) {
        return BotModeDesire.VeryLow;
    }
    if (lEnemies.length === 1 && !creepsNearBuilding && (nEffAllies > lEnemies.length || (jmz.GetAlliesNearLoc(hub, 1600).length >= 2 && jmz.GetAverageLevel(false) >= jmz.GetAverageLevel(true)))) {
        return BotModeDesire.VeryLow;
    }

    // Cap & floor via ShouldDefend & tier
    const capBoost = shouldDef ? 0.1 : 0.0;
    let maxDesire = (buildingTier >= 3 && nEffAllies >= lEnemies.length ? 1.0 : MAX_DESIRE_CAP) + capBoost;
    maxDesire = math.min(maxDesire, 1.0);
    const baseFloor = shouldDef ? BotActionDesire.Low : BotActionDesire.VeryLow;

    nDefendDesire = RemapValClamped(jmz.GetHP(bot), 0.75, 0.2, RemapValClamped(nDefendDesire * urgentMul, 0, 1, baseFloor, maxDesire), BotActionDesire.Low);

    // Be cautious if outnumbered near destination and not stronger
    {
        const dist = ds.distanceToLane[lane];
        if (dist && dist < 1600 && ds.nInRangeEnemy.length > ds.nInRangeAlly.length && !ds.weAreStronger) {
            nDefendDesire = RemapValClamped(nDefendDesire, 0, 1, BotActionDesire.VeryLow, BotActionDesire.High);
        }
    }

    // Don’t abandon defend for a low-HP chase
    const botTarget = jmz.GetProperTarget(bot);
    if (jmz.IsValidHero(botTarget) && jmz.GetHP(botTarget) < 0.6 && jmz.GetHP(bot) > jmz.GetHP(botTarget) && GetUnitToUnitDistance(bot, botTarget) < 1500) {
        nDefendDesire = nDefendDesire * 0.4;
    }

    // TP/distance sanity
    {
        const tp = jmz.GetItem2(bot, "item_tpscroll");
        const dist = ds.distanceToLane[lane];
        if (!jmz.CanCastAbility(tp) && dist && dist > 4000) {
            const nearEnemies = jmz.GetLastSeenEnemiesNearLoc(furthestBuilding.GetLocation(), 1200);
            if (nearEnemies.length === 0 || bot.WasRecentlyDamagedByAnyHero(2)) {
                nDefendDesire = nDefendDesire * 0.5;
            }
            nDefendDesire = RemapValClamped(dist / 4000, 0, 2, nDefendDesire, BotActionDesire.VeryLow);
        }
    }

    // Don’t throw bodies at doomed low-HP T1/T2
    if (IsValidBuildingTarget(furthestBuilding) && furthestBuilding !== ancient) {
        const hp = jmz.GetHP(furthestBuilding);
        if ((buildingTier === 1 && hp <= 0.15) || (buildingTier === 2 && hp <= 0.1)) {
            return BotModeDesire.None;
        }
    }

    // Apply strategic floors (assigned defender / panic / ping) after all dampeners
    if (defenseEval.assigned && defenseEval.desire > 0) {
        nDefendDesire = math.max(nDefendDesire, defenseEval.desire);
        (bot as any)._defendReason = defenseEval.decision;
    }
    if (panic.active) {
        // Never trap critically low-HP bots (<28% HP, whether damaged by heroes or Roshan/Tormentor) in 0.96 T3/HG panic
        // when Ancient itself isn't threatened: let them heal 6s at fountain instead of oscillating at 4% HP!
        const criticalLowHG = jmz.GetHP(bot) < 0.28 && enemiesAtAncient === 0;
        const effectivePanicFloor = criticalLowHG ? 0.55 : panic.floor;
        nDefendDesire = math.max(nDefendDesire, effectivePanicFloor);
        (bot as any)._defendReason = criticalLowHG ? "panic_hg_low_hp_yield" : "panic_hg_ancient";
    }
    if (pingFloor > 0) nDefendDesire = math.max(nDefendDesire, pingFloor);

    // Ask for help if needed
    ConsiderPingedDefend(bot, lane, nDefendDesire, furthestBuilding, buildingTier, nEffAllies, lEnemies.length);

    // Only dampen for recent hero hits on outer towers when NOT in high-ground/ancient panic
    if (recentlyHit && !panic.active) {
        if (ds.nInRangeEnemy.length > ds.nInRangeAlly.length && !ds.weAreStronger) {
            nDefendDesire = math.min(nDefendDesire * 0.65, 0.55);
        }
    }

    if (nDefendDesire > 0.7) {
        (jmz.Utils as any).GameStates = (jmz.Utils as any).GameStates || {};
        (jmz.Utils as any).GameStates["recentDefendTime"] = DotaTime();
        (bot as any).laneToDefend = lane;
    }

    return nDefendDesire as BotModeDesire;
}
