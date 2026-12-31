import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
// eslint-disable-next-line @typescript-eslint/no-var-requires
import Customize = require("bots/Customize/general");
import { BotActionType, DamageType, Lane, Tower, Unit } from "bots/ts_libs/dota";
import { autoCleanupCache, getCachedAlliesNearLoc, getCachedData, getCachedEnemiesNearLoc, getGlobalGameState, getGlobalLocationState } from "../global_cache";
import { getBotUnitKey, getEnemyAncient, setEnemyAncient, updateBotStateCache, updateUnitStateCache } from "./cache";
import { GetAllyCreepsAttackingUnit, GetAllyHeroesAttackingUnit, GetLaneBuildingTier, GetSpecialUnitsNearby, HasBackdoorProtect } from "./helpers";
import { nextMovementTimeByBot, stepBackAlongLane } from "./movement";
import { GetCurrentLaneObjectiveBuilding, SelectOrStickHGTarget, UnitIsT3, UnitIsT4 } from "./objectives";

Customize.ThinkLess = Customize.Enable ? Customize.ThinkLess : 1;

/* -----------------------------------------------------------------------------
 * Think loop
 * ---------------------------------------------------------------------------*/
export function PushThink(bot: Unit, lane: Lane): void {
    const now = DotaTime();
    const unitKey = getBotUnitKey(bot);

    // 1) baseline action gates
    if (jmz.CanNotUseAction(bot)) return;
    const lineSidestep = (Strategy as any).GetLineHazardSidestepLocation && (Strategy as any).GetLineHazardSidestepLocation(bot);
    if (lineSidestep) {
        bot.Action_MoveToLocation(lineSidestep);
        return;
    }
    const stepTpUntil = (bot as any)._stepOutForTpUntil;
    const stepTpLoc = (bot as any)._stepOutForTpLoc;
    if (stepTpUntil && now <= stepTpUntil && stepTpLoc && bot.GetNearbyTowers(888, true).length > 0) {
        bot.Action_MoveToLocation(stepTpLoc);
        return;
    }
    if (jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "push")) return;

    // Update global caches
    autoCleanupCache();
    const gameState = getGlobalGameState();
    const locationState = getGlobalLocationState();

    // 2) Use cached bot state instead of fresh calculations
    const botState = updateBotStateCache(bot);
    const botLocation = botState.location;

    // Use global cached threat picture + 1050u combat engagement scan (covers 600-670u ranged defenders!)
    const PUSH_FOCUS_RANGE = 1050;
    const MIN_VALID_WAVE_CREEPS = 3;
    const alliesHere = getCachedAlliesNearLoc(botLocation, 1600);
    const enemiesHere = getCachedEnemiesNearLoc(botLocation, 1600);
    const enemiesWithin600 = getCachedEnemiesNearLoc(botLocation, PUSH_FOCUS_RANGE);
    const networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth;
    const enemyAverageLevel = jmz.GetAverageLevel(true);
    const levelAdvantage = gameState.averageLevel - enemyAverageLevel;
    const hasTeamAdvantage = networthAdvantage > 4000 || levelAdvantage > 1;
    const localFight = Strategy.EvaluateAreaFight(botLocation, 1400);

    // 3) Dynamic standing offset behind the frontmost ranged creep (melee beside ranged creep; ranged slightly behind!)
    const botAttackRange = botState.attackRange;
    const offsetBehindRanged =
        botAttackRange <= 300 ? 30 : Math.min(380, Math.max(80, botAttackRange - 260));
    let fDeltaFromFront = -(offsetBehindRanged + 240);

    // 4) Use cached tower & creep context
    const nEnemyTowers = botState.nearbyTowers;
    const nAllyCreeps = botState.nearbyLaneCreeps;

    // 5) Compute our active push frontier & safe holding point along the lane
    //    CRITICAL: When the front allied wave at enemy T2/T3 dies, GetLaneFrontLocation(ourTeam, lane, 0)
    //    instantly snaps 5,000-8,000u backwards to the newly spawned wave in our own base!
    //    Anchor the push frontier to `closerToOurBase(currentObj, enemyLaneFront)` so bots step cleanly
    //    just outside tower attack range (~950-1100u) instead of walking thousands of units back to base!
    const ourLaneFront = GetLaneFrontLocation(gameState.team, lane, 0);
    const enemyLaneFront = GetLaneFrontLocation(gameState.enemyTeam, lane, 0);
    let targetLoc = GetLaneFrontLocation(gameState.team, lane, fDeltaFromFront);
    let laneFrontPos = ourLaneFront;
    const laneTier = GetLaneBuildingTier(lane);
    const allRazed = Strategy.AreAllLanesRazed();
    setEnemyAncient(gameState.enemyAncient);
    const hEnemyAncient = getEnemyAncient();
    const ourAncient = gameState.ourAncient;
    const ourAncLoc = ourAncient ? ourAncient.GetLocation() : locationState.teamFountain;
    const currentObj = GetCurrentLaneObjectiveBuilding(lane, laneTier);

    const objLoc = currentObj
        ? currentObj.GetLocation()
        : hEnemyAncient
          ? hEnemyAncient.GetLocation()
          : enemyLaneFront;
    const enemyFrontDistToOurAnc = jmz.GetDistance(enemyLaneFront, ourAncLoc);
    const objDistToOurAnc = jmz.GetDistance(objLoc, ourAncLoc);
    const activeFrontier = enemyFrontDistToOurAnc < objDistToOurAnc - 150 ? enemyLaneFront : objLoc;

    // Safe hold point cleanly outside tower range STRICTLY along the lane spline,
    // anchored directly to the tower itself when pushing a live tower (never 1750u back behind a stray enemy wave!),
    // and elevation-adjusted so bots never squat in low-ground river/stream dips (e.g. Dire Top T2).
    const currentObjIsTower = currentObj !== null && currentObj.GetUnitName().includes("tower");
    const localOutnumbered = enemiesHere.length > alliesHere.length && !hasTeamAdvantage;
    const safeHoldDist = (laneTier >= 3 ? 1100 : 950) + (localOutnumbered ? 300 : 0);
    const holdAnchor = currentObjIsTower ? objLoc : activeFrontier;
    const safeHoldLoc = stepBackAlongLane(
        lane,
        holdAnchor,
        safeHoldDist,
        ourAncLoc,
        currentObjIsTower ? currentObj : null,
        laneTier <= 2 && !localOutnumbered,
        true
    );

    // Helper to clear any stale enemy-hero focus target when switching back to pushing
    const clearPushFocusHero = () => {
        const curT = jmz.GetProperTarget(bot);
        if (curT !== null && !curT.IsNull() && curT.IsHero() && curT.GetTeam() !== bot.GetTeam()) {
            jmz.ClearCombatTarget(bot);
        }
    };

    // 5.0) Immediate exit from enemy base when switching from a razed HG lane to an outer T1/T2 lane!
    // Only trigger when genuinely inside enemy high ground (<2350u from enemy Ancient; outer T2 corridors
    // between Top/Mid/Bot pass ~3000-3800u from Ancient and MUST NOT bounce across a 3800u circle!).
    if (laneTier <= 2 && hEnemyAncient !== null && botState.distanceToAncient < 2350) {
        clearPushFocusHero();
        const holdDistToEnemyAnc = jmz.GetDistance(safeHoldLoc, hEnemyAncient.GetLocation());
        if (holdDistToEnemyAnc > botState.distanceToAncient + 350) {
            bot.Action_MoveToLocation(safeHoldLoc);
        } else {
            const exitPt = jmz.VectorTowards(botLocation, ourAncLoc, 900);
            bot.Action_MoveToLocation(exitPt);
        }
        return;
    }

    // 5.1) Strict High-Ground Barracks-Line Boundary via SSOT Strategy.IsPastEnemyBarracksLine (Invariant I-3):
    // NEVER cross past the Barracks Line into enemy base/T4s unless all 3 lanes razed or enemies wiped!
    const allowBaseDive = allRazed || (gameState.aliveEnemyCount === 0 && Strategy.IsLaneRazed(lane));
    if (!allowBaseDive && laneTier <= 3 && hEnemyAncient !== null) {
        const enemyT4A = GetTower(gameState.enemyTeam, Tower.Base1);
        const enemyT4B = GetTower(gameState.enemyTeam, Tower.Base2);
        const t4TargetingBot =
            (enemyT4A !== null && enemyT4A.GetAttackTarget() === bot) ||
            (enemyT4B !== null && enemyT4B.GetAttackTarget() === bot);
        const pastRaxLine = Strategy.IsPastEnemyBarracksLine(botLocation, lane, true);
        if (t4TargetingBot || pastRaxLine) {
            clearPushFocusHero();
            const candBack = currentObj
                ? jmz.VectorTowards(currentObj.GetLocation(), ourAncLoc, 380)
                : jmz.VectorTowards(botLocation, ourAncLoc, 700);
            const candSafe = !Strategy.IsPastEnemyBarracksLine(candBack, lane, true);
            const safeBack = candSafe ? candBack : jmz.VectorTowards(botLocation, ourAncLoc, 700);
            bot.Action_MoveToLocation(safeBack);
            return;
        }
    }

    // 5.2) Anti-creep-pull clamp: if the enemy pulled our creep wave behind the standing T1/T2/T3/Rax
    // (e.g. pulling creeps behind T3 toward T4), NEVER chase the pulled wave past `currentObj`!
    if (laneTier <= 3 && currentObj !== null && hEnemyAncient !== null) {
        const enemyAncLoc = hEnemyAncient.GetLocation();
        const objDistToEnemyAnc = GetUnitToUnitDistance(currentObj, hEnemyAncient);
        const frontDistToEnemyAnc = jmz.GetDistance(laneFrontPos, enemyAncLoc);
        if (frontDistToEnemyAnc < objDistToEnemyAnc - 120) {
            const clampedFront = jmz.VectorTowards(currentObj.GetLocation(), ourAncLoc, 300);
            laneFrontPos = clampedFront;
            targetLoc = jmz.VectorTowards(currentObj.GetLocation(), ourAncLoc, Math.max(360, offsetBehindRanged + 260));
        }
    }

    // 5.3) Scan our live creep wave NEAR `activeFrontier` (within 2000u) to locate the frontmost ranged creep
    //      and enforce "only >= 3 alive creeps counts as a valid pushing wave" (<=2 creeps is NOT a wave!).
    //      Scanning around `activeFrontier` (not the snapped-back `ourLaneFront` in our base!) prevents
    //      falsely locking onto a newly spawned base wave and marching 6,000u backwards!
    let frontCreepDistToEnemyAnc = Number.POSITIVE_INFINITY;
    let frontAllyCreepCount = 0;
    let frontRangedCreep: Unit | null = null;
    let frontRangedDist = Number.POSITIVE_INFINITY;
    let frontMeleeCreep: Unit | null = null;
    let frontMeleeDist = Number.POSITIVE_INFINITY;
    if (hEnemyAncient !== null) {
        const unitState = updateUnitStateCache();
        const objDistToEnemyAnc = currentObj !== null ? GetUnitToUnitDistance(currentObj, hEnemyAncient) : 0;
        for (const c of unitState.alliedCreeps) {
            if (!jmz.IsValid(c) || !c.IsAlive()) continue;
            if (GetUnitToLocationDistance(c, activeFrontier) <= 2000) {
                const d = GetUnitToUnitDistance(c, hEnemyAncient);
                // Ignore creeps pulled far behind our standing objective (toward T4!)
                if (laneTier <= 3 && currentObj !== null && d < objDistToEnemyAnc - 220) {
                    continue;
                }
                if (d < frontCreepDistToEnemyAnc) frontCreepDistToEnemyAnc = d;
                frontAllyCreepCount++;
                const cName = c.GetUnitName() || "";
                const isRangedOrSiege = cName.includes("ranged") || cName.includes("siege") || c.GetAttackRange() > 260;
                if (isRangedOrSiege) {
                    if (d < frontRangedDist) {
                        frontRangedDist = d;
                        frontRangedCreep = c;
                    }
                } else if (d < frontMeleeDist) {
                    frontMeleeDist = d;
                    frontMeleeCreep = c;
                }
            }
        }
    }
    const hasValidCreepWave = frontAllyCreepCount >= MIN_VALID_WAVE_CREEPS;

    // Anchor push formation directly behind the frontmost ranged creep ALONG THE LANE ROAD
    // when we have a wave at the frontier; when the front wave died, hold cleanly on-road at `safeHoldLoc`.
    // ANTI-CREEP-CUTTING GUARD: If we have ZERO allied creeps near the enemy objective AND our actual
    // allied lane front is far behind (>2800u away — e.g. enemies are cutting our wave or we ran past
    // our creeps!), escort our allied wave (`ourLaneFront`) first instead of sitting in front of a
    // backdoor-protected enemy tower cutting enemy creeps with 0 allied creeps!
    const ourFrontDistToObj = jmz.GetDistance(ourLaneFront, objLoc);
    const enemiesNearOurWave = getCachedEnemiesNearLoc(ourLaneFront, 1800).length;
    const distBotToObj = GetUnitToLocationDistance(bot, objLoc);
    const crossLaneHGBackdoorOff =
        laneTier === 3 &&
        currentObj !== null &&
        !HasBackdoorProtect(currentObj) &&
        distBotToObj <= 2400 &&
        alliesHere.length >= 2;
    const objHasBackdoor = currentObj !== null && HasBackdoorProtect(currentObj);
    const ourFrontOutsideBase = jmz.GetDistance(ourLaneFront, ourAncLoc) >= 2400;
    const mustEscortAlliedWave =
        !crossLaneHGBackdoorOff &&
        laneTier <= 3 &&
        frontAllyCreepCount === 0 &&
        ourFrontDistToObj > 2600 &&
        (objHasBackdoor ||
            enemiesNearOurWave >= 1 ||
            distBotToObj > 2500 ||
            (ourFrontDistToObj > 3200 && ourFrontOutsideBase));

    let formationLoc = safeHoldLoc;
    if (hasValidCreepWave && frontRangedCreep !== null) {
        formationLoc = stepBackAlongLane(lane, frontRangedCreep.GetLocation(), offsetBehindRanged, ourAncLoc);
    } else if (hasValidCreepWave && frontMeleeCreep !== null) {
        formationLoc = stepBackAlongLane(lane, frontMeleeCreep.GetLocation(), offsetBehindRanged + 240, ourAncLoc);
    } else if (mustEscortAlliedWave) {
        formationLoc = stepBackAlongLane(lane, ourLaneFront, Math.max(220, offsetBehindRanged), ourAncLoc);
    }
    targetLoc = formationLoc;

    // Always compute exact distance to the final `targetLoc` (fixes stale 0-distance cache bug!)
    const distToTargetLoc = GetUnitToLocationDistance(bot, targetLoc);
    botState.distanceToTargetLoc = distToTargetLoc;

    const curActionType = bot.GetCurrentActionType();
    const curAttackTarget = bot.GetAttackTarget();

    // 5a) Full-squad staging MUST run BEFORE close-proximity focus-fire (5.4) so 1-2 early-arriving
    // pushers NEVER charge under enemy T2/T3 when teammates are still 5,000-8,000u away!
    if (laneTier >= 3) {
        const staging = Strategy.GetHighGroundStagingStatus(lane, activeFrontier);
        if (!staging.ready) {
            clearPushFocusHero();
            const stageLoc = hasValidCreepWave ? formationLoc : mustEscortAlliedWave ? formationLoc : safeHoldLoc;
            // While waiting for missing cores/teammates with no enemies nearby, farm adjacent safe wave/camps instead of idling!
            if (enemiesHere.length === 0 && Strategy.TryFarmDuringStagingWait(bot, stageLoc, 1300, 10.5, true)) {
                return;
            }
            if (GetUnitToLocationDistance(bot, stageLoc) > 360) {
                bot.Action_MoveToLocation(stageLoc);
            } else if (curActionType !== BotActionType.Attack) {
                const nextMoveAt = nextMovementTimeByBot[unitKey] ?? 0;
                if (now >= nextMoveAt) {
                    bot.Action_MoveToLocation(jmz.GetRandomLocationWithinDist(stageLoc, 0, 200));
                    nextMovementTimeByBot[unitKey] = now + RandomFloat(1.4, 2.4);
                }
            }
            return;
        }
    } else if (laneTier <= 2 && !Strategy.GetOuterPushStagingReady(lane, laneTier, objLoc)) {
        // 5a-2) Outer T1/T2 squad staging: hold well outside enemy jungle/tower ambush range (2250u for T2,
        // 2750u if >=2 enemies step out against <4 staged allies!) until all assigned cores (Pos 1/2/3) arrive!
        clearPushFocusHero();
        const outerHoldDist = laneTier === 2 ? (enemiesHere.length >= 2 && alliesHere.length < 4 ? 2750 : 2250) : 1650;
        const t2HoldLoc = stepBackAlongLane(lane, objLoc, outerHoldDist, ourAncLoc);
        const stageLoc = mustEscortAlliedWave ? formationLoc : t2HoldLoc;
        if (enemiesHere.length === 0 && Strategy.TryFarmDuringStagingWait(bot, stageLoc, 1300, 10.5, true)) {
            return;
        }
        if (GetUnitToLocationDistance(bot, stageLoc) > 360) {
            bot.Action_MoveToLocation(stageLoc);
        } else {
            const nextMoveAt = nextMovementTimeByBot[unitKey] ?? 0;
            if (now >= nextMoveAt) {
                bot.Action_MoveToLocation(jmz.GetRandomLocationWithinDist(stageLoc, 0, 200));
                nextMovementTimeByBot[unitKey] = now + RandomFloat(1.4, 2.4);
            }
        }
        return;
    }

    // 5.4) High-Ground Discipline & Close-Proximity Focus-Fire:
    //   * On enemy HG (laneTier >= 3, !allowBaseDive):
    //     - >=3 defending enemies commit forward -> step back several hundred units DOWN off HG to fight outside tower/HG vision!
    //     - 1-2 enemies step up -> burst/chip them ONLY while outside the Barracks Line; NEVER cross Barracks Line!
    //     - 0 enemies commit -> stay focused on hitting T3 / Barracks!
    if (!allowBaseDive && laneTier >= 3 && hEnemyAncient !== null && botState.distanceToAncient < 3900) {
        const committingEnemies = getCachedEnemiesNearLoc(objLoc, 1150);
        const curObjD = currentObj !== null ? GetUnitToUnitDistance(currentObj, hEnemyAncient) : 2500;
        const onEnemyHG = botState.distanceToAncient < curObjD + 360;
        if (
            committingEnemies.length >= 3 &&
            onEnemyHG &&
            currentObjIsTower &&
            (localFight.ratio < 0.88 ||
                alliesHere.length < committingEnemies.length ||
                (alliesHere.length === committingEnemies.length && !hasTeamAdvantage && localFight.ratio < 1.0))
        ) {
            clearPushFocusHero();
            const pullDownLoc = stepBackAlongLane(lane, holdAnchor, 1300, ourAncLoc, currentObj, false, true);
            bot.Action_MoveToLocation(pullDownLoc);
            return;
        }
    }
    if (enemiesWithin600.length > 0 && (localFight.ratio >= 0.72 || hasTeamAdvantage || alliesHere.length >= enemiesWithin600.length)) {
        let focusEnemy: Unit | null = null;
        let bestScore = -1;
        for (const e of enemiesWithin600) {
            if (!jmz.IsValidHero(e) || jmz.IsSuspiciousIllusion(e) || !jmz.CanBeAttacked(e)) continue;
            if (
                e.HasModifier("modifier_abaddon_borrowed_time") ||
                e.HasModifier("modifier_item_aeon_disk_buff") ||
                e.HasModifier("modifier_skeleton_king_reincarnation_scepter_active")
            ) {
                continue;
            }
            // SSOT HG discipline (Invariant I-3): NEVER chase behind Barracks Line or enemy T4s!
            if (!allowBaseDive && Strategy.IsPastEnemyBarracksLine(e.GetLocation(), undefined, false)) {
                continue;
            }
            const sc = (1.35 - jmz.GetHP(e)) * (jmz.IsCore(e) ? 1.3 : 1.0) + (600 - GetUnitToUnitDistance(bot, e)) / 1200;
            if (sc > bestScore) {
                bestScore = sc;
                focusEnemy = e;
            }
        }
        if (focusEnemy !== null) {
            jmz.SetCombatTarget(bot, focusEnemy);
            bot.Action_AttackUnit(focusEnemy, false);
            return;
        }
    }
    clearPushFocusHero();

    // 5b) Strict "creeps in front, heroes behind" + >=20m (Turbo 14m) high-armor/Heart tower-tanking rule:
    const hgTarget = SelectOrStickHGTarget(bot, lane, targetLoc);
    const anyTowerTargetingBot = nEnemyTowers.some(tw => jmz.IsValidBuilding(tw) && tw.GetAttackTarget() === bot);
    const targetIsTower = hgTarget !== null && hgTarget.GetUnitName().includes("tower");
    const canTankCurrentTower = targetIsTower && hgTarget !== null && Strategy.CanTankTowerDamage(bot, hgTarget);
    const hasMeleeTankForTarget =
        hgTarget !== null &&
        !HasBackdoorProtect(hgTarget) &&
        (targetIsTower
            ? Strategy.HasAlliedMeleeCreepTankingTower(bot, hgTarget)
            : nAllyCreeps.length >= 1 || nEnemyTowers.length === 0);
    const safeBuildingHit = (hasMeleeTankForTarget && !anyTowerTargetingBot) || canTankCurrentTower;
    const finishingLowBuilding =
        hgTarget !== null &&
        safeBuildingHit &&
        hgTarget.CanBeSeen() &&
        hgTarget.GetMaxHealth() > 0 &&
        hgTarget.GetHealth() / hgTarget.GetMaxHealth() < 0.16;
    // Undefended non-tower building (e.g. exposed Barracks after T3 fell, backdoor off, no enemy tower nearby):
    // Barracks cannot shoot back — NEVER stop and stall for a 3-creep wave!
    const canHitUndefendedBuilding =
        hgTarget !== null && !targetIsTower && !HasBackdoorProtect(hgTarget) && nEnemyTowers.length === 0;
    // Continue/engage hitting a tower whenever an allied creep or ally hero is ALREADY safely tanking it!
    // For outer T1/T2 towers, allow walking in from `safeHoldLoc` (~950-1400u) the instant the tower is safely tanked
    // even if fewer than 3 creeps survived (fixes bots pacing outside undefended T1/T2 towers without attacking!).
    const engageTankingRange = laneTier <= 2 ? 1500 : botAttackRange + 550;
    const canContinueBuildingAttack =
        hasValidCreepWave ||
        canTankCurrentTower ||
        finishingLowBuilding ||
        canHitUndefendedBuilding ||
        (safeBuildingHit && hgTarget !== null && jmz.IsInRange(bot, hgTarget, engageTankingRange));

    if (hEnemyAncient !== null && (laneTier >= 3 || nEnemyTowers.length > 0)) {
        const nearEnemyTowerOrHG = nEnemyTowers.length > 0 || botState.distanceToAncient < 4600;
        const insideTowerDangerZone =
            (currentObjIsTower && currentObj !== null && GetUnitToUnitDistance(bot, currentObj) < safeHoldDist - 120) ||
            nEnemyTowers.some(tw => jmz.IsValidBuilding(tw) && GetUnitToUnitDistance(bot, tw) < 860);

        // <=2 creeps is NOT a valid wave to walk into a live tower: if inside tower danger zone without a
        // tanking melee creep / hard-tank / undefended barracks, step cleanly back onto the lane (or straight to escort our stalled wave!).
        if (!canContinueBuildingAttack && nearEnemyTowerOrHG && insideTowerDangerZone) {
            bot.Action_MoveToLocation(mustEscortAlliedWave ? formationLoc : safeHoldLoc);
            return;
        }
        if (!safeBuildingHit && !canHitUndefendedBuilding && nearEnemyTowerOrHG && insideTowerDangerZone && botState.distanceToAncient < frontCreepDistToEnemyAnc + 60) {
            bot.Action_MoveToLocation(hasValidCreepWave || mustEscortAlliedWave ? formationLoc : safeHoldLoc);
            return;
        }
    }

    // 6) Check ALL nearby enemy towers for aggro or diving behind our objective → step just outside tower range
    //    UNLESS >=20m (Turbo 14m) tank rule holds (HP > 50%, <2%/s HP loss, allied creeps present, NOT diving T4)!
    for (const tw of nEnemyTowers) {
        if (!jmz.IsValidBuilding(tw)) continue;
        const isDivingOtherTower =
            !allowBaseDive &&
            currentObj !== null &&
            tw !== currentObj &&
            GetUnitToUnitDistance(bot, tw) <= 860 &&
            (UnitIsT4(tw) || UnitIsT3(tw));
        if (!isDivingOtherTower && Strategy.CanTankTowerDamage(bot, tw)) {
            continue;
        }
        const isTowerAggro =
            tw.GetAttackTarget() === bot ||
            (!safeBuildingHit && bot.WasRecentlyDamagedByTower(nAllyCreeps.length <= 1 ? 2.5 : 1.5));
        if (isDivingOtherTower || isTowerAggro) {
            const nDamage = tw.GetAttackDamage() * tw.GetAttackSpeed() * 5.0 - bot.GetHealthRegen() * 5.0;
            if (isDivingOtherTower || tw.GetAttackTarget() === bot || bot.GetActualIncomingDamage(nDamage, DamageType.Physical) / bot.GetHealth() > 0.15) {
                const useHold =
                    GetUnitToLocationDistance(tw, safeHoldLoc) >= 880 &&
                    GetUnitToLocationDistance(bot, safeHoldLoc) <= 1400;
                const retreatLoc = useHold ? safeHoldLoc : jmz.VectorTowards(botLocation, ourAncLoc, 500);
                bot.Action_MoveToLocation(retreatLoc);
                return;
            }
        }
    }

    // 7) Ancient-endgame logic: ONLY when T4s are down & we're ending or enemy wiped
    const t4StillUp =
        GetTower(gameState.enemyTeam, Tower.Base1) !== null || GetTower(gameState.enemyTeam, Tower.Base2) !== null;
    const alliesNearAncient = hEnemyAncient && jmz.GetAlliesNearLoc(hEnemyAncient.GetLocation(), 1600);
    if (
        hEnemyAncient &&
        !t4StillUp &&
        allowBaseDive &&
        botState.distanceToAncient < 1000 &&
        jmz.CanBeAttacked(hEnemyAncient) &&
        !HasBackdoorProtect(hEnemyAncient) &&
        (GetAllyHeroesAttackingUnit(hEnemyAncient).length >= 3 ||
            GetAllyCreepsAttackingUnit(hEnemyAncient).length >= 4 ||
            hEnemyAncient.GetHealthRegen() < 20 ||
            (alliesNearAncient?.length ?? 0) >= 4)
    ) {
        bot.Action_AttackUnit(hEnemyAncient, false);
        return;
    }

    // 8) Building focus first whenever safe to hit (creep/ally tanking, undefended barracks, OR >=20m Heart/high-armor tanking)!
    //    Do NOT flinch when enemies are hovering >600u away while we have advantage / good local fight!
    const buildingFocusRange = Math.max(botAttackRange + 420, laneTier <= 2 ? 980 : 760);
    if (
        hgTarget &&
        (safeBuildingHit || canHitUndefendedBuilding) &&
        canContinueBuildingAttack &&
        jmz.IsInRange(bot, hgTarget, buildingFocusRange) &&
        (hasTeamAdvantage || canTankCurrentTower || canHitUndefendedBuilding || localFight.ratio >= 0.88 || alliesHere.length >= enemiesHere.length)
    ) {
        if (curActionType === BotActionType.Attack && curAttackTarget === hgTarget) {
            return;
        }
        bot.Action_AttackUnit(hgTarget, false);
        return;
    }

    // 9) Find attackable creeps to shred quickly for push speed (NEVER S-cancel mid-swing or chase creeps behind tower/T4!)
    let nRange = Math.min(700 + botAttackRange, 1600);
    if (hEnemyAncient && botState.distanceToAncient < 2600) {
        nRange = 1600;
    }

    let nCreeps = botState.nearbyCreeps;
    const creepCacheKey = `specialCreeps_${unitKey}_${Math.floor(now * 5)}`;
    nCreeps = getCachedData(creepCacheKey, 0.2, () => GetSpecialUnitsNearby(bot, nCreeps, nRange));

    const vTeamFountain = locationState.teamFountain;
    const bTowerNearby = jmz.IsValidBuilding(nEnemyTowers[0]);
    const towerDistanceToFountain = bTowerNearby ? GetUnitToLocationDistance(nEnemyTowers[0], vTeamFountain) : 0;
    const objDistToAncForCreep = currentObj !== null && hEnemyAncient !== null ? GetUnitToUnitDistance(currentObj, hEnemyAncient) : 0;
    const t4A = GetTower(gameState.enemyTeam, Tower.Base1);
    const t4B = GetTower(gameState.enemyTeam, Tower.Base2);

    const isSafePushCreep = (creep: Unit | null): creep is Unit => {
        if (!creep || !jmz.IsValid(creep) || !jmz.CanBeAttacked(creep)) return false;
        if (creep.GetTeam() === gameState.team) return false;
        if (jmz.IsTormentor(creep) || jmz.IsRoshan(creep)) return false;
        if (bTowerNearby && GetUnitToLocationDistance(creep, vTeamFountain) >= towerDistanceToFountain) return false;
        if (mustEscortAlliedWave && objHasBackdoor && bTowerNearby && GetUnitToUnitDistance(creep, nEnemyTowers[0]) < 1300) {
            return false;
        }
        if (!hasValidCreepWave && !canTankCurrentTower && bTowerNearby && GetUnitToUnitDistance(creep, nEnemyTowers[0]) < 820) {
            return false;
        }
        if (!allowBaseDive && laneTier <= 3 && hEnemyAncient !== null) {
            if (currentObj !== null && GetUnitToUnitDistance(creep, hEnemyAncient) < objDistToAncForCreep - 150) return false;
            if ((t4A !== null && GetUnitToUnitDistance(creep, t4A) <= 920) || (t4B !== null && GetUnitToUnitDistance(creep, t4B) <= 920)) {
                return false;
            }
        }
        return true;
    };

    // Sticky attack preservation: if already attacking a valid safe enemy creep in range, NEVER S-cancel mid-swing!
    if (
        curAttackTarget !== null &&
        !curAttackTarget.IsHero() &&
        !curAttackTarget.IsBuilding() &&
        isSafePushCreep(curAttackTarget) &&
        jmz.IsInRange(bot, curAttackTarget, botAttackRange + 160)
    ) {
        if (curActionType === BotActionType.Attack) {
            return;
        }
        bot.Action_AttackUnit(curAttackTarget, false);
        return;
    }

    // Pick best push-speed creep (prioritize in-range ranged/siege/flagbearer or lowest HP to melt waves fast!)
    let bestCreep: Unit | null = null;
    let bestCreepScore = Number.POSITIVE_INFINITY;
    for (const creep of nCreeps) {
        if (!isSafePushCreep(creep)) continue;
        const dCreep = GetUnitToUnitDistance(bot, creep);
        const cName = creep.GetUnitName() || "";
        const inRangePenalty = dCreep <= botAttackRange + 80 ? 0 : (dCreep - botAttackRange) * 2.2;
        const prioBonus = cName.includes("ranged") || cName.includes("siege") || cName.includes("flagbearer") ? -140 : 0;
        const sc = inRangePenalty + creep.GetHealth() * 0.25 + prioBonus;
        if (sc < bestCreepScore) {
            bestCreepScore = sc;
            bestCreep = creep;
        }
    }
    if (bestCreep !== null) {
        bot.Action_AttackUnit(bestCreep, false);
        return;
    }

    // 10) Building objective attack/approach (strictly scoped to current lane & tier; require valid wave, tank, OR undefended barracks!)
    if (hgTarget) {
        if ((!targetIsTower || safeBuildingHit) && canContinueBuildingAttack) {
            if (curActionType === BotActionType.Attack && curAttackTarget === hgTarget) {
                return;
            }
            bot.Action_AttackUnit(hgTarget, false);
            return;
        }
        // If our allied wave is far behind (e.g. stalled/cut by enemies), escort our wave instead of idling outside a backdoor-protected tower!
        if (mustEscortAlliedWave) {
            if (GetUnitToLocationDistance(bot, targetLoc) > 260) {
                bot.Action_MoveToLocation(targetLoc);
            } else if (GetUnitToLocationDistance(bot, ourLaneFront) > 180) {
                bot.Action_AttackMove(ourLaneFront);
            }
            return;
        }
        // Push wave-wait gap: while waiting for next creep wave outside tower range with no enemies around,
        // grab a nearby neutral camp ONLY if estimated clear time <= 6.5s (never delays the push wave!)
        if (!hasValidCreepWave && enemiesHere.length === 0 && GetUnitToLocationDistance(bot, safeHoldLoc) <= 1050) {
            const fastNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 950, 6.5);
            if (fastNeutral !== null) {
                if (curActionType === BotActionType.Attack && curAttackTarget === fastNeutral) return;
                bot.Action_AttackUnit(fastNeutral, false);
                return;
            }
            const peekLoc = Strategy.FindQuickPushGapCampToPeek(bot, safeHoldLoc, 850);
            if (peekLoc !== null) {
                bot.Action_MoveToLocation(peekLoc);
                return;
            }
        }
        // Waiting for allied melee creep (>50 HP) & full wave: hold right on-road at `safeHoldLoc` outside tower attack range
        if (GetUnitToLocationDistance(bot, safeHoldLoc) > 220) {
            bot.Action_MoveToLocation(safeHoldLoc);
        }
        return;
    }

    // 10.5) C-02 Opportunistic Side-Camp Clear ('推线的时候也顺便清旁边1000码以内的野区'):
    // While pushing a lane with no enemy heroes contesting right here and no enemy lane creeps in range,
    // clear adjacent neutral camps within <= 1000u so pushing never starves farm!
    if (enemiesHere.length === 0 && !allRazed && jmz.GetHP(bot) >= 0.55) {
        const sideNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 1000, 6.5);
        if (sideNeutral !== null) {
            if (curActionType === BotActionType.Attack && curAttackTarget === sideNeutral) return;
            bot.Action_AttackUnit(sideNeutral, true);
            return;
        }
    }

    // 11) Movement fallback: en-route quick neutral camp clear (<=1000u when clear)
    if (distToTargetLoc > 1800 && enemiesHere.length === 0 && !allRazed && jmz.GetHP(bot) >= 0.6) {
        const routeNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 1000, 5.5);
        if (routeNeutral !== null) {
            if (curActionType === BotActionType.Attack && curAttackTarget === routeNeutral) return;
            bot.Action_AttackUnit(routeNeutral, false);
            return;
        }
    }
    // Hold dynamic formation behind frontmost ranged creep (or `safeHoldLoc` outside tower / escorting wave)
    // NEVER cancel an in-flight attack animation with random AttackMove spam!
    if (curActionType === BotActionType.Attack && curAttackTarget !== null && jmz.IsValid(curAttackTarget)) {
        return;
    }
    if (distToTargetLoc > 320) {
        bot.Action_MoveToLocation(targetLoc);
        return;
    } else {
        const nextMoveAt = nextMovementTimeByBot[unitKey] ?? 0;
        if (now >= nextMoveAt && (curActionType === BotActionType.None || curActionType === BotActionType.Idle)) {
            const attackMoveLoc = jmz.GetRandomLocationWithinDist(targetLoc, 0, 200);
            bot.Action_AttackMove(attackMoveLoc);
            nextMovementTimeByBot[unitKey] = now + RandomFloat(1.5, 2.5);
            return;
        }
    }
}
