// let TS accept these Lua globals
declare function GetScriptDirectory(): string;

import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
import { BotActionDesire, BotMode, BotModeDesire, Lane, Tower, Unit, Vector } from "bots/ts_libs/dota";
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
    (jmz.Utils as any)["GameStates"]["defendPings"] = (jmz.Utils as any)["GameStates"]["defendPings"] || { pingedTime: -100 };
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

function setDefendReason(bot: Unit, lane: Lane, reason: string): void {
    const map = ((bot as any)._defendReasons || {}) as Record<Lane, string>;
    map[lane] = reason;
    (bot as any)._defendReasons = map;
    (bot as any)._defendReason = reason;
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
        setDefendReason(bot, lane, "yield_tormentor_hard");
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
        setDefendReason(bot, lane, defenseEval.decision);
        return BotModeDesire.None;
    }
    // If proportional T1/T2 defense, behind-345 outer defense, prestage-HG, OR 3-man HG defense and this bot was NOT assigned: stay farming/trading!
    if ((defenseEval.decision === "defend_proportional" || defenseEval.decision === "defend_behind_345" || defenseEval.decision === "prestage_hg" || defenseEval.decision === "defend_hg_3man") && !defenseEval.assigned) {
        setDefendReason(bot, lane, "skip_unassigned_farm");
        return BotModeDesire.None;
    }
    const isPrestageHG = defenseEval.decision === "prestage_hg" && defenseEval.assigned;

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
    // Never fire 0.96 HG panic on an outer T1/T2 lane with 0 enemy heroes when the actual siege is on another HG lane!
    const laneCanTakeHGPanic = enemiesAtAncient >= 1 || buildingTier >= 3 || defenseEval.attackerCount >= 1;
    if (allowHGPanic && laneCanTakeHGPanic && (enemiesOnHG >= 1 || enemiesAtAncient >= 1 || (buildingTier >= 3 && defenseEval.attackerCount >= 1))) {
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
            return BotModeDesire.None;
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

    // If panic or prestage_hg wants to force a safer anchor, do it before distance-dependent math
    if (panic.active && panic.forceLoc) {
        ds.defendLoc = panic.forceLoc;
    } else if (isPrestageHG) {
        ds.defendLoc = GetHighGroundEdgeWaitPoint(nTeam, lane);
    } else if (isBaseThreatActive && ancient) {
        ds.defendLoc = jmz.AdjustLocationWithOffsetTowardsFountain(ancient.GetLocation(), 300);
    }

    if (isBaseThreatActive) {
        // defend near Ancient but only on the threatened lane
        if (lane !== threatenedLane) {
            return BotModeDesire.None;
        }
    } else if (!panic.active && buildingTier <= 2) {
        // Opportunistically use enemy lanefront ONLY on outer T1/T2 lanes on OUR OWN HALF (NEVER cross river into
        // enemy T2 under DTOP(0.10) when our outer towers are down, and NEVER overwrite High-Ground T3+ panic anchor!)
        if (jmz.Utils.GetLocationToLocationDistance(gameState.teamFountainTpPoint, ds.defendLoc) < 3000) {
            const enemyLaneFront = locationState.enemyLaneFronts[lane];
            const stratAny = Strategy as any;
            const czFront = stratAny.GetLocationControlInfo && stratAny.GetLocationControlInfo(enemyLaneFront);
            const eNear = jmz.GetLastSeenEnemiesNearLoc(enemyLaneFront, 1600);
            const aNear = jmz.GetAlliesNearLoc(enemyLaneFront, 1600);
            if ((!czFront || !czFront.isEnemySide) && GetUnitToLocationDistance(bot, enemyLaneFront) > bot.GetAttackRange() && eNear.length <= aNear.length + 1) {
                ds.defendLoc = enemyLaneFront;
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

    if (!shouldDef && !isPrestageHG) {
        const dist = ds.distanceToLane[lane];
        const tp = jmz.GetItem2(bot, "item_tpscroll");
        const nearEnemiesAtBuilding = jmz.GetLastSeenEnemiesNearLoc(furthestBuilding.GetLocation(), 1200);
        if (
            (!jmz.CanCastAbility(tp) && dist && dist > 4000 && nearEnemiesAtBuilding.length === 0 && !creepsNearBuilding) ||
            (nearEnemiesAtBuilding.length === 0 && !creepsNearBuilding && jmz.GetAlliesNearLoc(furthestBuilding.GetLocation(), 1600).length >= 1)
        ) {
            return BotModeDesire.None;
        }
    }

    let nDefendDesire = GetDefendLaneDesire(lane);

    // Avoid dogpile if enemies absent & allies/core already covering
    const hub = IsValidBuildingTarget(furthestBuilding) ? furthestBuilding.GetLocation() : GetLaneFrontLocation(nTeam, lane, 0);

    // Use hub (not defendLoc) for these two gates:
    const lEnemies = jmz.GetLastSeenEnemiesNearLoc(hub, 2500);
    const nDefendAllies = jmz.GetAlliesNearLoc(hub, 2500);
    const nEffAllies = nDefendAllies.length + jmz.Utils.GetAllyIdsInTpToLocation(hub, 2500).length;

    if (lEnemies.length === 0 && !creepsNearBuilding && !panic.active && !defenseEval.assigned) {
        return BotModeDesire.None;
    }
    if (lEnemies.length === 1 && !creepsNearBuilding && (nEffAllies > lEnemies.length || (jmz.GetAlliesNearLoc(hub, 1600).length >= 2 && jmz.GetAverageLevel(false) >= jmz.GetAverageLevel(true)))) {
        return BotModeDesire.None;
    }

    // Cap & floor via ShouldDefend & tier:
    // NEVER allow outer T1/T2 tower defense to hit 0.98-1.00 and override RETREAT(0.95) / ATTACK(0.95)!
    const capBoost = shouldDef && buildingTier >= 3 ? 0.1 : 0.0;
    let maxDesire = (buildingTier >= 3 ? (nEffAllies >= lEnemies.length ? 1.0 : MAX_DESIRE_CAP) : 0.9) + capBoost;
    maxDesire = math.min(maxDesire, buildingTier >= 3 ? 1.0 : 0.9);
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

    // Don’t throw bodies at doomed low-HP T1/T2 (unless pre-staging behind High Ground T3!)
    if (IsValidBuildingTarget(furthestBuilding) && furthestBuilding !== ancient && !isPrestageHG) {
        const hp = jmz.GetHP(furthestBuilding);
        if ((buildingTier === 1 && hp <= 0.15) || (buildingTier === 2 && hp <= 0.1)) {
            return BotModeDesire.None;
        }
    }

    // Apply strategic floors (assigned defender / panic / ping) after all dampeners
    if (defenseEval.assigned && defenseEval.desire > 0) {
        nDefendDesire = math.max(nDefendDesire, defenseEval.desire);
        setDefendReason(bot, lane, defenseEval.decision);
    }
    const t4aDes = GetTower(nTeam, Tower.Base1);
    const t4bDes = GetTower(nTeam, Tower.Base2);
    const ancientExposedDesire = ancient !== null && (!(IsValidBuildingTarget(t4aDes) || IsValidBuildingTarget(t4bDes)) || jmz.GetHP(ancient) < 0.85);
    if (panic.active) {
        // Never trap critically low-HP bots (<28% HP, whether damaged by heroes or Roshan/Tormentor) in 0.96 T3/HG panic
        // when Ancient itself isn't exposed (T4s still standing): let them heal 4s at Fountain instead of feeding!
        const criticalLowHG = jmz.GetHP(bot) < 0.28 && !ancientExposedDesire;
        const effectivePanicFloor = criticalLowHG ? 0.55 : panic.floor;
        nDefendDesire = math.max(nDefendDesire, effectivePanicFloor);
        if (!isPrestageHG) {
            setDefendReason(bot, lane, criticalLowHG ? "panic_hg_low_hp_yield" : "panic_hg_ancient");
        }
    }
    if (pingFloor > 0) nDefendDesire = math.max(nDefendDesire, pingFloor);
    // Strict outer-tower ceiling (<=0.90) when not in High-Ground panic or prestage_hg so RETREAT(0.95) & ATTACK(0.95) always work!
    if (buildingTier <= 2 && !panic.active && !isPrestageHG && pingFloor === 0 && nDefendDesire > 0.9) {
        nDefendDesire = 0.9;
    }

    // Ask for help if needed
    ConsiderPingedDefend(bot, lane, nDefendDesire, furthestBuilding, buildingTier, nEffAllies, lEnemies.length);

    // Only dampen for recent hero hits on outer towers when NOT in high-ground/ancient panic
    if (recentlyHit && !panic.active) {
        if (ds.nInRangeEnemy.length > ds.nInRangeAlly.length && !ds.weAreStronger) {
            nDefendDesire = math.min(nDefendDesire * 0.65, 0.55);
        }
    }

    // Hand live 5v5 combat over to BOT_MODE_ATTACK (0.95) once already positioned at the threatened tower:
    // - On T1 or Ancient fights, hand off when any enemy is within 1500u.
    // - On T2/T3 towers vs >=3 enemies, NEVER hand a staggered 2v5 over to ATK(0.95) before healthy defenders
    //   have gathered (`healthyAlliesAtT23 >= needDefenders`); once gathered (and on T3, once enemies step <=1020u),
    //   hand off to native_attack for full orb-walking, focus-fire & hero combos!
    const distToHubNow = GetUnitToLocationDistance(bot, hub);
    const isT2OrHG = buildingTier >= 2;
    const baseEnemies2600 = buildingTier >= 3 && ancient !== null ? jmz.GetEnemiesNearLoc(ancient.GetLocation(), 2600) : [];
    const effEnemyCountHub = math.max(lEnemies.length, baseEnemies2600.length);
    const enemiesOnTower = isT2OrHG ? jmz.GetEnemiesNearLoc(hub, buildingTier >= 3 ? 1020 : 1400) : [];
    const alliesAtTower = isT2OrHG
        ? (buildingTier >= 3 && ancient !== null ? jmz.GetAlliesNearLoc(ancient.GetLocation(), 2400) : jmz.GetAlliesNearLoc(hub, 1650))
        : [];
    let healthyAlliesAtTower = 0;
    let hgAllyAttacked = false;
    for (const al of alliesAtTower) {
        if (jmz.IsValidHero(al) && jmz.GetHP(al) >= 0.42) healthyAlliesAtTower++;
        if (buildingTier >= 3 && jmz.IsValidHero(al) && al.WasRecentlyDamagedByAnyHero(3.0)) hgAllyAttacked = true;
    }
    const tpReinforceAtTower =
        buildingTier >= 3 && hgAllyAttacked && (Strategy as any).CountTPReadyAlliesOutside
            ? ((Strategy as any).CountTPReadyAlliesOutside(ancient !== null ? ancient.GetLocation() : hub, 2400) as number)
            : 0;
    const effHealthyAtTower = healthyAlliesAtTower + tpReinforceAtTower;
    const baseFightDes = buildingTier >= 3 && ancient !== null ? Strategy.EvaluateAreaFight(ancient.GetLocation(), 2600, bot) : null;
    const needTowerDefenders = effEnemyCountHub >= 4 ? 4 : math.min(3, math.max(2, effEnemyCountHub));
    const severelyStaggeredHG =
        buildingTier >= 3 &&
        !ancientExposedDesire &&
        ((effHealthyAtTower <= 2 && effEnemyCountHub >= effHealthyAtTower + 2) ||
            (effHealthyAtTower <= 3 && effEnemyCountHub >= 4 && (baseFightDes !== null && baseFightDes.suicide)));
    const enemyAegisDes = (Strategy as any).DoesEnemyTeamHaveAegis && (Strategy as any).DoesEnemyTeamHaveAegis();
    const ancHeightDes = ancient !== null && GetHeightLevel ? GetHeightLevel(ancient.GetLocation()) : null;
    let enemiesPhysicallyOnHG = 0;
    if (buildingTier === 3) {
        for (const en of enemiesOnTower) {
            if (jmz.IsValidHero(en) && (ancHeightDes === null || GetHeightLevel(en.GetLocation()) >= ancHeightDes)) {
                enemiesPhysicallyOnHG++;
            }
        }
    }
    const holdRampUntilEnemyClimbsHG =
        buildingTier === 3 &&
        !ancientExposedDesire &&
        enemiesPhysicallyOnHG === 0 &&
        (effEnemyCountHub >= 2 || enemyAegisDes || Strategy.IsTeamBehind());
    const towerReadyToBrawl =
        !severelyStaggeredHG &&
        !holdRampUntilEnemyClimbsHG &&
        (enemiesOnTower.length >= 1 || baseEnemies2600.length >= 1) &&
        (effHealthyAtTower >= needTowerDefenders || effHealthyAtTower >= effEnemyCountHub);
    const keepDefendTowerControl =
        isT2OrHG &&
        !ancientExposedDesire &&
        !towerReadyToBrawl &&
        (effEnemyCountHub >= (buildingTier >= 3 ? 2 : 3) || effHealthyAtTower < effEnemyCountHub);
    if (!isPrestageHG && !keepDefendTowerControl && distToHubNow <= 1350 && jmz.GetEnemiesNearLoc(hub, 1500).length >= 1) {
        const fightCap = panic.active ? 0.91 : 0.90;
        if (nDefendDesire > fightCap) {
            nDefendDesire = fightCap;
        }
    }

    if (nDefendDesire > 0.7) {
        (jmz.Utils as any).GameStates = (jmz.Utils as any).GameStates || {};
        (jmz.Utils as any).GameStates["recentDefendTime"] = DotaTime();
        (bot as any).laneToDefend = lane;
    }

    return nDefendDesire as BotModeDesire;
}
