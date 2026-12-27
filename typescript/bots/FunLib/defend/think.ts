import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
// eslint-disable-next-line @typescript-eslint/no-var-requires
import Customize = require("bots/Customize/general");
import { BotMode, Lane, Unit, Vector } from "bots/ts_libs/dota";
import { add } from "bots/ts_libs/utils/native-operators";
import {
    BASE_LEASH_OUTBOUND,
    BASE_THREAT_RADIUS,
    getDefendState,
    GetHighGroundEdgeWaitPoint,
    IsBaseThreatActive,
    IsValidBuildingTarget,
    nTeam,
    SEARCH_RANGE_DEFAULT,
} from "./cache";
import { GetFurthestBuildingOnLane, ShouldDefend } from "./threat_buildings";

Customize.ThinkLess = Customize.Enable ? Customize.ThinkLess : 1;

export function DefendThink(bot: Unit, lane: Lane) {
    const now = DotaTime();

    if (jmz.CanNotUseAction(bot)) return;
    if (jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "defend")) return;

    // a small don't-walk-through-fire guard - use cached enemies when possible
    const botLocation = bot.GetLocation();
    const pathCacheKey = `pathEnemies_${bot.GetPlayerID()}_${Math.floor(now * 2)}`; // 500ms cache
    let pathEnemies: number[];
    if (!(bot as any)[pathCacheKey]) {
        pathEnemies = jmz.GetLastSeenEnemiesNearLoc(botLocation, 1600);
        (bot as any)[pathCacheKey] = pathEnemies;
        // Clean old cache entries
        Object.keys(bot).forEach(key => {
            if (key.startsWith("pathEnemies_") && key !== pathCacheKey) {
                delete (bot as any)[key];
            }
        });
    } else {
        pathEnemies = (bot as any)[pathCacheKey];
    }

    const ds = getDefendState(bot);
    if (bot.WasRecentlyDamagedByAnyHero(5) && pathEnemies.length > ds.nInRangeEnemy.length) {
        // step back toward fountain a bit, then re-eval next tick
        const safe = jmz.AdjustLocationWithOffsetTowardsFountain(bot.GetLocation(), 700);
        bot.Action_MoveToLocation(add(safe, jmz.RandomForwardVector(120)));
        return;
    }

    // Base-defense leash: anchor near Ancient, don't drift out
    if (IsBaseThreatActive()) {
        const ancient = GetAncient(nTeam);
        const anchor = jmz.AdjustLocationWithOffsetTowardsFountain(ancient.GetLocation(), 200);

        const toAnc = GetUnitToUnitDistance(bot, ancient);
        if (toAnc > BASE_LEASH_OUTBOUND) {
            const moveLoc = add(anchor, jmz.RandomForwardVector(250));
            bot.Action_MoveToLocation(moveLoc);
            return;
        }

        const nSearchRange = 2200;
        const ancientLoc = ancient.GetLocation();
        // Use a simpler cache approach for Lua compatibility
        const enemiesCacheKey = `ancientEnemies_${Math.floor(now * 5)}`;
        let enemiesNear: Unit[];
        if (!(jmz.Utils as any)[enemiesCacheKey]) {
            enemiesNear = jmz.GetEnemiesNearLoc(ancientLoc, nSearchRange);
            (jmz.Utils as any)[enemiesCacheKey] = enemiesNear;
            // Clean old cache entries
            const utils = jmz.Utils as any;
            Object.keys(utils).forEach(key => {
                if (typeof key === "string" && key.startsWith("ancientEnemies_") && key !== enemiesCacheKey) {
                    delete utils[key];
                }
            });
        } else {
            enemiesNear = (jmz.Utils as any)[enemiesCacheKey];
        }

        if (jmz.IsValidHero(enemiesNear[0]) && jmz.IsInRange(bot, enemiesNear[0], nSearchRange)) {
            bot.Action_AttackUnit(enemiesNear[0], true);
            return;
        }

        const attackMoveLoc = add(anchor, jmz.RandomForwardVector(300));
        bot.Action_AttackMove(attackMoveLoc);
        return;
    }

    // Normal defend movement/targeting
    const attackRange = bot.GetAttackRange();
    const nSearchRange = (attackRange < 900 && 900) || math.min(attackRange, SEARCH_RANGE_DEFAULT);
    if (!ds.defendLoc) ds.defendLoc = GetLaneFrontLocation(nTeam, lane, 0);

    const [bld, _, buildingTier] = GetFurthestBuildingOnLane(lane);
    let hub = ds.defendLoc;
    if (IsValidBuildingTarget(bld)) hub = bld.GetLocation();
    if (!hub) hub = GetLaneFrontLocation(nTeam, lane, 0);

    // If we are defending tier ≥3 lane (T3 / Barracks): fight smartly at T3/Barracks high-ground choke,
    // and NEVER feed 1-by-1 ("葫芦娃救爷爷") into an overwhelming enemy force while teammates are dead!
    if (buildingTier >= 3) {
        const edgeInside = GetHighGroundEdgeWaitPoint(nTeam, lane);
        const enemiesNearHG = jmz.GetEnemiesNearLoc(hub, 1800);
        const ancient = GetAncient(nTeam);
        const enemiesAtAncientNow = ancient !== null ? jmz.Utils.CountEnemyHeroesNear(ancient.GetLocation(), BASE_THREAT_RADIUS) : 0;

        const focusTarget = Strategy.GetHighGroundFocusTarget(bot, lane, hub) || enemiesNearHG[0];
        if (jmz.IsValidHero(focusTarget)) {
            const hgFight = Strategy.EvaluateAreaFight(hub, 1800, bot);
            const alliesAtHG = jmz.GetAlliesNearLoc(hub, 1800) || [];
            const targetDistToHub = GetUnitToLocationDistance(focusTarget, hub);
            const canHoldAndBurst = alliesAtHG.length >= 2 && targetDistToHub <= 980 && hgFight.ratio >= 0.42;
            const severelyOutmatched = hgFight.suicide && !canHoldAndBurst && enemiesAtAncientNow === 0 && buildingTier < 4;

            if (severelyOutmatched) {
                const closestEnemyDist = GetUnitToUnitDistance(bot, focusTarget);
                const safeHoldLoc = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 480);
                if (closestEnemyDist < math.max(580, attackRange - 40) && (bot.WasRecentlyDamagedByAnyHero(2.5) || jmz.GetHP(bot) < 0.65)) {
                    const kiteLoc = jmz.AdjustLocationWithOffsetTowardsFountain(bot.GetLocation(), 550);
                    bot.Action_MoveToLocation(add(kiteLoc, jmz.RandomForwardVector(80)));
                    return;
                }
                const safeCreeps = bot.GetNearbyLaneCreeps(math.min(attackRange + 120, 900), true);
                if (safeCreeps && safeCreeps.length > 0 && closestEnemyDist >= math.max(550, attackRange - 60)) {
                    for (const c of safeCreeps) {
                        if (jmz.IsValid(c) && jmz.CanBeAttacked(c) && GetUnitToUnitDistance(c, focusTarget) >= 320) {
                            bot.Action_AttackUnit(c, true);
                            return;
                        }
                    }
                }
                if (GetUnitToLocationDistance(bot, safeHoldLoc) > 220) {
                    bot.Action_MoveToLocation(add(safeHoldLoc, jmz.RandomForwardVector(110)));
                }
                return;
            }

            bot.SetTarget(focusTarget);
            if (targetDistToHub > 1280 && enemiesAtAncientNow === 0 && GetUnitToLocationDistance(bot, edgeInside) > 260) {
                bot.Action_MoveToLocation(add(edgeInside, jmz.RandomForwardVector(110)));
            } else if (jmz.IsInRange(bot, focusTarget, math.max(nSearchRange, 1200))) {
                bot.Action_AttackUnit(focusTarget, true);
            } else {
                bot.Action_AttackMove(focusTarget.GetLocation());
            }
            return;
        }
        // Clear enemy creeps attacking T3/Barracks so they don't melt structures for free
        const creepsAtHG = bot.GetNearbyLaneCreeps(1200, true);
        if (creepsAtHG && creepsAtHG.length > 0 && GetUnitToLocationDistance(bot, hub) <= 1400) {
            for (const c of creepsAtHG) {
                if (jmz.IsValid(c) && jmz.CanBeAttacked(c)) {
                    bot.Action_AttackUnit(c, true);
                    return;
                }
            }
        }
        const enemyAtHG = jmz.Utils.CountEnemyHeroesOnHighGround(nTeam);
        const nearEdgeEnemies = jmz.GetLastSeenEnemiesNearLoc(edgeInside, 1600);
        if (enemyAtHG >= 1 && nearEdgeEnemies.length > 0) {
            let moveTarget: Vector | null = null;
            for (const enemyId of nearEdgeEnemies) {
                const info = GetHeroLastSeenInfo(enemyId);
                if (info && info[0] && info[0].location) {
                    moveTarget = info[0].location;
                    break;
                }
            }
            bot.Action_AttackMove(moveTarget || add(edgeInside, jmz.RandomForwardVector(140)));
        } else {
            // Stand directly behind our threatened T3/Barracks (250u toward Ancient) — never turtle back at T4!
            const attackMoveLoc = add(edgeInside, jmz.RandomForwardVector(140));
            bot.Action_AttackMove(attackMoveLoc);
        }
        return;
    }

    // Prefer nearest valid enemy hero within range (cheap local queries first)
    const enemiesAtHub = jmz.GetEnemiesNearLoc(hub, SEARCH_RANGE_DEFAULT);
    if (jmz.IsValidHero(enemiesAtHub[0]) && jmz.IsInRange(bot, enemiesAtHub[0], nSearchRange)) {
        bot.Action_AttackUnit(enemiesAtHub[0], true);
        return;
    }

    const nEnemyHeroes = bot.GetNearbyHeroes(SEARCH_RANGE_DEFAULT, true, BotMode.None);
    if (jmz.IsValidHero(nEnemyHeroes[0]) && jmz.IsInRange(bot, nEnemyHeroes[0], nSearchRange)) {
        bot.Action_AttackUnit(nEnemyHeroes[0], true);
        return;
    }

    // Otherwise, clear strongest creep (avoid full scans)
    const creeps = bot.GetNearbyCreeps(900, true);
    if (creeps && creeps.length > 0 && (!enemiesAtHub || enemiesAtHub.length === 0)) {
        let best: Unit | null = null;
        let bestDmg = -1;
        for (const c of creeps) {
            if (jmz.IsValid(c) && jmz.CanBeAttacked(c)) {
                const dmg = c.GetAttackDamage();
                if (dmg > bestDmg) {
                    best = c;
                    bestDmg = dmg;
                }
            }
        }
        if (best) {
            bot.Action_AttackUnit(best, true);
            return;
        }
    }

    // Move with small jitter; prefer assertive move if ShouldDefend says we're the responder
    if (bld && ShouldDefend(bot, bld, 1600)) {
        const attackMoveLoc = add(hub, jmz.RandomForwardVector(300));
        bot.Action_AttackMove(attackMoveLoc);
        return;
    }

    const dist = ds.distanceToLane[lane] || GetUnitToLocationDistance(bot, hub);
    if ((ds.weAreStronger || ds.nInRangeAlly.length >= ds.nInRangeEnemy.length) && dist < SEARCH_RANGE_DEFAULT) {
        const attackMoveLoc = add(hub, jmz.RandomForwardVector(300));
        bot.Action_AttackMove(attackMoveLoc);
    } else if (dist > SEARCH_RANGE_DEFAULT * 1.7) {
        const moveLoc = add(hub, jmz.RandomForwardVector(300));
        bot.Action_MoveToLocation(moveLoc);
    } else {
        const moveLoc = add(hub, jmz.RandomForwardVector(1000));
        bot.Action_MoveToLocation(moveLoc);
    }
}

export function OnEnd() {
    // no-op
}
