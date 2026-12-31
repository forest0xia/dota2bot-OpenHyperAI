import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
// eslint-disable-next-line @typescript-eslint/no-var-requires
import Customize = require("bots/Customize/general");
import { BotMode, Lane, Tower, Unit, UnitType, Vector } from "bots/ts_libs/dota";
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

/**
 * Role-aware geometric anti-clump formation for tower/high-ground defense.
 * Fans defenders across lateral flanks perpendicular to the lane axis so a single AoE stun
 * or line disable never chains 4-5 stacked heroes at once.
 */
function ComputeDefendFormationLoc(bot: Unit, anchor: Vector, ftn: Vector, scale: number): Vector {
    if (!anchor || !ftn) return anchor;
    const dx = ftn.x - anchor.x;
    const dy = ftn.y - anchor.y;
    const len = math.sqrt(dx * dx + dy * dy);
    if (len < 1) return anchor;
    const bx = dx / len;
    const by = dy / len;
    const px = -by;
    const py = bx;

    const pos = jmz.GetPosition(bot);
    const atkRange = bot.GetAttackRange();
    const pid = bot.GetPlayerID() || 0;

    let side = 0;
    let depth = 140;
    if (pos === 3 || atkRange <= 350) {
        depth = 130;
        side = pos === 3 ? 0 : pid % 2 === 0 ? -170 : 170;
    } else if (pos === 1) {
        side = -420;
        depth = 270;
    } else if (pos === 2) {
        side = 420;
        depth = 310;
    } else if (pos === 4) {
        side = -520;
        depth = 440;
    } else {
        side = 520;
        depth = 520;
    }

    const s = side * scale;
    const d = depth * scale;
    const fullCand = Vector(anchor.x + bx * d + px * s, anchor.y + by * d + py * s, anchor.z);
    if (IsLocationPassable(fullCand)) return fullCand;
    const halfCand = Vector(anchor.x + bx * d + px * (s * 0.5), anchor.y + by * d + py * (s * 0.5), anchor.z);
    if (IsLocationPassable(halfCand)) return halfCand;
    const tightCand = Vector(anchor.x + bx * d + px * (s * 0.25), anchor.y + by * d + py * (s * 0.25), anchor.z);
    if (IsLocationPassable(tightCand)) return tightCand;
    const backCand = Vector(anchor.x + bx * d, anchor.y + by * d, anchor.z);
    return IsLocationPassable(backCand) ? backCand : anchor;
}

function ShouldSpreadBeforeAttacking(bot: Unit, focusTarget: Unit, formSlot: Vector, attackRange: number): boolean {
    if (attackRange <= 350) return false;
    const distToSlot = GetUnitToLocationDistance(bot, formSlot);
    if (distToSlot <= 240) return false;
    const distToEnemy = GetUnitToUnitDistance(bot, focusTarget);
    if (distToEnemy <= math.max(420, attackRange * 0.72)) return false;
    const nearAllies = jmz.GetAlliesNearLoc(bot.GetLocation(), 300) || [];
    let otherAllies = 0;
    for (const al of nearAllies) {
        if (al !== bot && jmz.IsValidHero(al) && !al.IsIllusion()) {
            otherAllies++;
        }
    }
    return otherAllies >= 2;
}

/**
 * Prevent outside-base defenders returning to a threatened T3 High Ground from walking straight
 * through >=2 sieging enemies standing at the ramp outside (e.g. Bot -> Mid T3 walking directly
 * into a 5-man Mid siege!). Reroutes safely through the enemy-free sidelane HG gate / Fountain side.
 */
function GetSafeHighGroundApproachLoc(bot: Unit, dest: Vector, teamFtn: Vector, ancient: Unit | null): Vector {
    if (!dest || !teamFtn || !ancient) return dest;
    const botLoc = bot.GetLocation();
    const ancLoc = ancient.GetLocation();
    // Only skip rerouting when bot is ACTUALLY on our own base High Ground plateau!
    // Low ground right outside T3 ramps is only ~2200-2600u from Ancient — never walk low-ground
    // defenders straight through 5 enemies sieging an adjacent T3 ramp!
    const distToAnc = GetUnitToLocationDistance(bot, ancLoc);
    const ancH = GetHeightLevel ? GetHeightLevel(ancLoc) : null;
    const onBasePlateau = ancH !== null
        ? (GetHeightLevel(botLoc) >= ancH && distToAnc <= 3200)
        : (distToAnc <= 2200);
    if (onBasePlateau) return dest;

    const dx = dest.x - botLoc.x;
    const dy = dest.y - botLoc.y;
    const segLenSq = dx * dx + dy * dy;
    if (segLenSq < 1200 * 1200) return dest;

    const enTeam = GetOpposingTeam();
    const enIds = GetTeamPlayers(enTeam) || [];
    let blockers = 0;
    let bxSum = 0;
    let bySum = 0;
    for (const pid of enIds) {
        if (IsHeroAlive(pid)) {
            const info = GetHeroLastSeenInfo(pid);
            if (info && info[0] && info[0].location && info[0].time_since_seen <= 10.0) {
                const el = info[0].location;
                const t = ((el.x - botLoc.x) * dx + (el.y - botLoc.y) * dy) / segLenSq;
                if (t > 0.06 && t < 0.94) {
                    const px = botLoc.x + t * dx;
                    const py = botLoc.y + t * dy;
                    const perpDist = math.sqrt((el.x - px) * (el.x - px) + (el.y - py) * (el.y - py));
                    if (perpDist <= 1650) {
                        blockers++;
                        bxSum += el.x;
                        bySum += el.y;
                    }
                }
            }
        }
    }
    if (blockers < 2) return dest;

    const blockCenter = Vector(bxSum / blockers, bySum / blockers, 128);
    // Candidate safe base entries: sidelane T3 gates (shifted slightly toward Fountain) + Fountain rear
    const cands: Vector[] = [teamFtn];
    for (const sl of [Tower.Top3, Tower.Bot3]) {
        const tw = GetTower(nTeam, sl);
        if (tw && !tw.IsNull()) {
            cands.push(jmz.AdjustLocationWithOffsetTowardsFountain(tw.GetLocation(), 350));
        }
    }
    let bestGate = teamFtn;
    let bestScore = -999999;
    for (const g of cands) {
        const distFromBlockers = jmz.GetDistance(g, blockCenter);
        const distFromBot = jmz.GetDistance(botLoc, g);
        const sc = distFromBlockers * 1.6 - distFromBot * 0.45;
        if (distFromBlockers >= 2000 && sc > bestScore) {
            bestScore = sc;
            bestGate = g;
        }
    }
    return bestGate;
}

function TryHighGroundCreepAggroPull(
    bot: Unit,
    edgeInside: Vector,
    ancient: Unit | null,
    attackRange: number,
    now: number
): boolean {
    if (attackRange > 350 || !ancient) return false;
    const pullBackUntil = (bot as any)._hgPullBackUntil || -99;
    if (now <= pullBackUntil) {
        const pullBackLoc = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 420);
        bot.Action_MoveToLocation(pullBackLoc);
        return true;
    }
    const lastPullAt = (bot as any)._hgPullAt || -99;
    if (now < lastPullAt + 4.0) return false;
    const aggroCreeps = bot.GetNearbyLaneCreeps(500, true);
    if (!aggroCreeps || aggroCreeps.length === 0) return false;
    const ancLoc = ancient.GetLocation();
    const ancH = GetHeightLevel ? GetHeightLevel(ancLoc) : null;
    if (ancH !== null && GetHeightLevel(bot.GetLocation()) < ancH) return false;
    // Check if an enemy lane creep inside the 500u aggro radius is sitting near the ramp/outer edge
    let hasRampCreep = false;
    const dBotAnc = GetUnitToLocationDistance(bot, ancLoc);
    for (const c of aggroCreeps) {
        if (jmz.IsValid(c) && jmz.CanBeAttacked(c)) {
            if (GetUnitToLocationDistance(c, ancLoc) >= dBotAnc - 140) {
                hasRampCreep = true;
                break;
            }
        }
    }
    if (!hasRampCreep) return false;
    const allEnemies = GetUnitList(UnitType.EnemyHeroes) || [];
    let visibleEnemy: Unit | null = null;
    for (const e of allEnemies) {
        if (jmz.IsValidHero(e) && e.CanBeSeen() && !jmz.IsSuspiciousIllusion(e)) {
            visibleEnemy = e;
            break;
        }
    }
    if (!visibleEnemy) return false;
    (bot as any)._hgPullAt = now;
    (bot as any)._hgPullBackUntil = now + 0.95;
    (bot as any)._hgPullBackLoc = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 420);
    (bot as any)._hgCreepAggroPullTick = GameTime();
    bot.Action_AttackUnit(visibleEnemy, true);
    if (typeof bot.ActionQueue_MoveToLocation === "function") {
        bot.ActionQueue_MoveToLocation((bot as any)._hgPullBackLoc);
    }
    return true;
}

export function DefendThink(bot: Unit, lane: Lane) {
    const now = DotaTime();

    if (jmz.CanNotUseAction(bot)) return;
    // Complete any in-flight HG creep-aggro pullback BEFORE ThinkLess throttle so melee defenders NEVER walk down-ramp!
    const activePullBackUntil = (bot as any)._hgPullBackUntil || -99;
    const activePullBackLoc = (bot as any)._hgPullBackLoc;
    if (now <= activePullBackUntil && activePullBackLoc) {
        bot.Action_MoveToLocation(activePullBackLoc);
        return;
    }
    const lineSidestep = (Strategy as any).GetLineHazardSidestepLocation && (Strategy as any).GetLineHazardSidestepLocation(bot);
    if (lineSidestep) {
        bot.Action_MoveToLocation(lineSidestep);
        return;
    }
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

        const ancFocus = (Strategy.GetHighGroundFocusTarget && Strategy.GetHighGroundFocusTarget(bot, lane, ancientLoc)) || enemiesNear[0];
        const t4aBase = GetTower(nTeam, Tower.Base1);
        const t4bBase = GetTower(nTeam, Tower.Base2);
        const ancientExposedBase = !(IsValidBuildingTarget(t4aBase) || IsValidBuildingTarget(t4bBase)) || jmz.GetHP(ancient) < 0.85;
        const enemiesNear2600 = jmz.GetEnemiesNearLoc(ancientLoc, 2600) || enemiesNear;
        if (!ancientExposedBase && enemiesNear2600.length >= 3) {
            const alliesNearAnc = jmz.GetAlliesNearLoc(ancientLoc, 2400) || [];
            let healthyNearAnc = 0;
            let baseAllyHit = false;
            for (const al of alliesNearAnc) {
                if (jmz.IsValidHero(al) && jmz.GetHP(al) >= 0.42) healthyNearAnc++;
                if (jmz.IsValidHero(al) && al.WasRecentlyDamagedByAnyHero(3.0)) baseAllyHit = true;
            }
            const tpReinforceBase =
                baseAllyHit && (Strategy as any).CountTPReadyAlliesOutside
                    ? ((Strategy as any).CountTPReadyAlliesOutside(ancientLoc, 2400) as number)
                    : 0;
            const effHealthyNearAnc = healthyNearAnc + tpReinforceBase;
            const ancFight = Strategy.EvaluateAreaFight(ancientLoc, 2600, bot);
            const enemyAegisBase = (Strategy as any).DoesEnemyTeamHaveAegis && (Strategy as any).DoesEnemyTeamHaveAegis();
            const baseStaggerHold =
                (effHealthyNearAnc <= 2 && enemiesNear2600.length >= effHealthyNearAnc + 2) ||
                (effHealthyNearAnc <= 3 && enemiesNear2600.length >= 5 && (ancFight.suicide || enemyAegisBase));
            if (baseStaggerHold) {
                jmz.ClearCombatTarget(bot);
                if (jmz.IsValidHero(ancFocus) && GetUnitToUnitDistance(bot, ancFocus) < math.max(880, bot.GetAttackRange() + 200)) {
                    const kiteAnc = jmz.AdjustLocationWithOffsetTowardsFountain(bot.GetLocation(), 650);
                    bot.Action_MoveToLocation(add(kiteAnc, jmz.RandomForwardVector(80)));
                    return;
                }
                const holdDeepAnc = jmz.AdjustLocationWithOffsetTowardsFountain(ancientLoc, 920);
                if (GetUnitToLocationDistance(bot, holdDeepAnc) > 200) {
                    bot.Action_MoveToLocation(holdDeepAnc);
                }
                return;
            }
        }
        if (jmz.IsValidHero(ancFocus) && jmz.IsInRange(bot, ancFocus, nSearchRange)) {
            jmz.SetCombatTarget(bot, ancFocus);
            bot.Action_AttackUnit(ancFocus, true);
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

    const [bld, _, rawBuildingTier] = GetFurthestBuildingOnLane(lane);
    const laneDefendReason = (((bot as any)._defendReasons && (bot as any)._defendReasons[lane]) || (bot as any)._defendReason) as string | undefined;
    const isPrestageHG = laneDefendReason === "prestage_hg" && rawBuildingTier === 2;
    const buildingTier = isPrestageHG ? 3 : rawBuildingTier;
    let hub = ds.defendLoc;
    if (isPrestageHG) {
        const t3Slot = lane === Lane.Top ? Tower.Top3 : lane === Lane.Bot ? Tower.Bot3 : Tower.Mid3;
        const t3Tw = GetTower(nTeam, t3Slot);
        hub = IsValidBuildingTarget(t3Tw) ? t3Tw.GetLocation() : GetHighGroundEdgeWaitPoint(nTeam, lane);
    } else if (IsValidBuildingTarget(bld)) {
        hub = bld.GetLocation();
    }
    if (!hub) hub = GetLaneFrontLocation(nTeam, lane, 0);

    // If we are defending tier ≥3 lane (T3 / Barracks): fight smartly at T3/Barracks high-ground choke,
    // and NEVER feed 1-by-1 ("葫芦娃救爷爷") into an overwhelming enemy force while teammates are dead!
    const teamFtn = jmz.GetTeamFountain();
    if (buildingTier >= 3) {
        const edgeInside = GetHighGroundEdgeWaitPoint(nTeam, lane);
        const formEdge = ComputeDefendFormationLoc(bot, edgeInside, teamFtn, 1.0);
        const enemiesNearHG = jmz.GetEnemiesNearLoc(hub, 1800);
        const recentEnHG = jmz.GetLastSeenEnemiesNearLoc(hub, 2500);
        const ancient = GetAncient(nTeam);
        const baseEn2600 = ancient !== null ? jmz.GetEnemiesNearLoc(ancient.GetLocation(), 2600).length : 0;
        const effEnHG = math.max(enemiesNearHG.length, recentEnHG.length, baseEn2600);
        const enemiesAtAncientNow = ancient !== null ? jmz.Utils.CountEnemyHeroesNear(ancient.GetLocation(), BASE_THREAT_RADIUS) : 0;
        const t4aHG = GetTower(nTeam, Tower.Base1);
        const t4bHG = GetTower(nTeam, Tower.Base2);
        const ancientExposedHG = ancient !== null && (!(IsValidBuildingTarget(t4aHG) || IsValidBuildingTarget(t4bHG)) || jmz.GetHP(ancient) < 0.85);
        const ancientEmergency = enemiesAtAncientNow > 0 && ancientExposedHG;
        const ancLocStag = ancient !== null ? ancient.GetLocation() : null;
        const ancHStag = ancLocStag !== null && GetHeightLevel ? GetHeightLevel(ancLocStag) : null;

        const focusTarget = Strategy.GetHighGroundFocusTarget(bot, lane, hub) || enemiesNearHG[0];
        if (jmz.IsValidHero(focusTarget)) {
            const hgFight = Strategy.EvaluateAreaFight(hub, 1800, bot);
            const baseFightHG = ancLocStag !== null ? Strategy.EvaluateAreaFight(ancLocStag, 2600, bot) : hgFight;
            const hgSuicide = hgFight.suicide || baseFightHG.suicide;
            const alliesAtHG = jmz.GetAlliesNearLoc(hub, 1650) || [];
            let healthyAtHG = 0;
            let hgDefenderAttacked = false;
            for (const al of alliesAtHG) {
                if (jmz.IsValidHero(al) && jmz.GetHP(al) >= 0.42) healthyAtHG++;
                if (jmz.IsValidHero(al) && al.WasRecentlyDamagedByAnyHero(3.0)) hgDefenderAttacked = true;
            }
            if (hgDefenderAttacked && (Strategy as any).CallHumanToActiveFight) {
                (Strategy as any).CallHumanToActiveFight(bot, lane, hub, buildingTier);
            }
            const tpReinforceHG =
                hgDefenderAttacked && (Strategy as any).CountTPReadyAlliesOutside
                    ? ((Strategy as any).CountTPReadyAlliesOutside(hub, 1650) as number)
                    : 0;
            const effHealthyAtHG = healthyAtHG + tpReinforceHG;
            const targetDistToHub = GetUnitToLocationDistance(focusTarget, hub);
            const aliveAlliesNow = jmz.GetNumOfAliveHeroes(false);
            const minHoldAllies =
                buildingTier === 3 && effEnHG >= 3
                    ? math.min(4, effEnHG)
                    : math.min(math.max(2, effEnHG - 1), 3);
            const teamGatheredOnHG =
                effHealthyAtHG >= minHoldAllies ||
                effHealthyAtHG >= effEnHG ||
                effHealthyAtHG >= 4;
            // Anti-stagger on T3 HG: hold safely behind edgeInside when outnumbered/staggered BEFORE combat erupts,
            // AND when down 2+ heroes (e.g. 3v5 vs enemy Aegis or 2v5 after deaths!) — never charge into a losing 3v5
            // just because the other 2 teammates are dead (`aliveAlliesNow == 3`)!
            const enemyAegisHG = (Strategy as any).DoesEnemyTeamHaveAegis && (Strategy as any).DoesEnemyTeamHaveAegis();
            const downBodiesOutnumberedHG =
                effEnHG >= 4 &&
                effHealthyAtHG <= 3 &&
                (effHealthyAtHG <= effEnHG - 2 || enemyAegisHG || hgSuicide);
            const staggerHGWait =
                buildingTier === 3 &&
                !ancientEmergency &&
                effEnHG >= 3 &&
                effHealthyAtHG < minHoldAllies &&
                (aliveAlliesNow > effHealthyAtHG || effHealthyAtHG <= 2 || downBodiesOutnumberedHG);
            const soloOutnumberedHG =
                !teamGatheredOnHG &&
                effHealthyAtHG <= 2 &&
                effEnHG >= effHealthyAtHG + 2 &&
                hgSuicide &&
                !ancientEmergency &&
                buildingTier < 4;
            const focusOnHGPlateau = ancHStag === null || GetHeightLevel(focusTarget.GetLocation()) >= ancHStag;
            // Healthy defenders on HG MUST NOT freeze-kite away when an enemy ON our High Ground plateau is already
            // wounded (<34% HP) and ready to be wiped by >=2 healthy defenders (fixes 100% HP cores letting 250 HP enemies escape!).
            const canFinishWoundedOnHG =
                focusOnHGPlateau &&
                targetDistToHub <= 1150 &&
                jmz.GetHP(focusTarget) <= 0.34 &&
                jmz.GetHP(bot) >= 0.62 &&
                effHealthyAtHG >= 2;
            const severelyOutmatched = (staggerHGWait || soloOutnumberedHG) && !canFinishWoundedOnHG;

            if (severelyOutmatched) {
                const closestEnemyDist = GetUnitToUnitDistance(bot, focusTarget);
                // Only step up to edgeInside to follow up a ramp clash when we have >=3 defenders AND are not
                // hopelessly outnumbered (never pull 3 surviving heroes into a suicidal 3v4/3v5 wipe without Pos 1!).
                const incomingTpHG = jmz.Utils.GetAllyIdsInTpToLocation(hub, 1150).length;
                let allyEngagedAtRamp = false;
                if ((effHealthyAtHG >= 3 || effHealthyAtHG + incomingTpHG >= 3) && (effHealthyAtHG + incomingTpHG >= effEnHG || !hgSuicide)) {
                    for (const al of alliesAtHG) {
                        if (al !== bot && jmz.IsValidHero(al) && GetUnitToLocationDistance(al, hub) <= 1100 && (al.WasRecentlyDamagedByAnyHero(3.0) || al.GetActiveMode() === BotMode.Attack)) {
                            allyEngagedAtRamp = true;
                            break;
                        }
                    }
                    if (!allyEngagedAtRamp && incomingTpHG >= 1) {
                        allyEngagedAtRamp = true;
                    }
                }
                let safeHoldBase = allyEngagedAtRamp ? edgeInside : jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 480);
                // If sieging enemies have ALREADY breached past T3 onto safeHoldBase or inside 2100u of Ancient,
                // pull back to Fountain steps (900u behind Ancient) so 1v5/2v5 survivors stay alive until 5-man respawn!
                if (!allyEngagedAtRamp && ancLocStag !== null && (GetUnitToLocationDistance(focusTarget, safeHoldBase) < 920 || GetUnitToLocationDistance(focusTarget, ancLocStag) <= 2100)) {
                    safeHoldBase = jmz.AdjustLocationWithOffsetTowardsFountain(ancLocStag, 900);
                }
                const safeHoldLoc = ComputeDefendFormationLoc(bot, safeHoldBase, teamFtn, 0.85);
                // Clear stale combat target while staggered so offensive spells/Blink never yank a lone defender into 5 enemies!
                if (allyEngagedAtRamp && closestEnemyDist <= math.max(520, attackRange + 60) && targetDistToHub <= 520) {
                    jmz.SetCombatTarget(bot, focusTarget);
                } else {
                    jmz.ClearCombatTarget(bot);
                    (bot as any)._hgHoldUntil = now + 0.65;
                }
                // Proactive kite BEFORE taking lethal stun/burst when enemies breach into range during 1v4/2v5/suicidal hold!
                const proactiveStaggerKite = (effHealthyAtHG <= 2 || hgSuicide) && closestEnemyDist < math.max(880, attackRange + 180);
                if (proactiveStaggerKite || (closestEnemyDist < math.max(580, attackRange - 40) && (bot.WasRecentlyDamagedByAnyHero(2.5) || jmz.GetHP(bot) < 0.65))) {
                    const kiteLoc = jmz.AdjustLocationWithOffsetTowardsFountain(bot.GetLocation(), 600);
                    bot.Action_MoveToLocation(add(kiteLoc, jmz.RandomForwardVector(80)));
                    return;
                }
                const safeCreeps = bot.GetNearbyLaneCreeps(math.min(attackRange + 80, 750), true);
                if (safeCreeps && safeCreeps.length > 0 && closestEnemyDist >= math.max(580, attackRange)) {
                    for (const c of safeCreeps) {
                        const cOnHG = !ancHStag || GetHeightLevel(c.GetLocation()) >= ancHStag;
                        if (jmz.IsValid(c) && jmz.CanBeAttacked(c) && cOnHG && GetUnitToUnitDistance(bot, c) <= attackRange && GetUnitToUnitDistance(c, focusTarget) >= 360) {
                            bot.Action_AttackUnit(c, true);
                            return;
                        }
                    }
                }
                if (GetUnitToLocationDistance(bot, safeHoldLoc) > 180) {
                    bot.Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, safeHoldLoc, teamFtn, ancient));
                }
                return;
            }

            // Keep T3 defenders ON High Ground using real terrain elevation (never walk down ramp to chase low-ground siegers!)
            const teamBehindHG = Strategy.IsTeamBehind();
            const holdHGStrict = effEnHG >= 2 || hgFight.ratio < 1.15 || enemyAegisHG || teamBehindHG;
            const ancLocHG = ancient !== null ? ancient.GetLocation() : null;
            const ancHeight = ancLocHG !== null && GetHeightLevel ? GetHeightLevel(ancLocHG) : null;
            const focusLocHG = focusTarget.GetLocation();
            const botLocHG = bot.GetLocation();
            const focusOffHG = ancHeight !== null && GetHeightLevel(focusLocHG) < ancHeight;
            const botOffHG = ancHeight !== null && GetHeightLevel(botLocHG) < ancHeight;
            const maxChaseFromHub = buildingTier === 3 ? (focusOffHG ? (holdHGStrict ? 380 : 620) : (holdHGStrict ? 720 : 1150)) : 1150;
            const distToFocusHG = GetUnitToUnitDistance(bot, focusTarget);
            const desiredStandRange = math.max(120, attackRange - 30);
            const attackPosHG =
                distToFocusHG > desiredStandRange ? jmz.VectorTowards(focusLocHG, botLocHG, desiredStandRange) : botLocHG;
            const attackPosOffHG = ancHeight !== null && GetHeightLevel(attackPosHG) < ancHeight;
            const targetOffHG =
                buildingTier === 3 &&
                focusOffHG &&
                holdHGStrict &&
                (botOffHG || attackPosOffHG || distToFocusHG > desiredStandRange);
            if ((targetDistToHub > maxChaseFromHub || targetOffHG) && !ancientEmergency) {
                jmz.ClearCombatTarget(bot);
                (bot as any)._hgHoldUntil = now + 0.65;
                if (TryHighGroundCreepAggroPull(bot, edgeInside, ancient, attackRange, now)) {
                    return;
                }
                if (GetUnitToLocationDistance(bot, formEdge) > 190) {
                    bot.Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, formEdge, teamFtn, ancient));
                } else {
                    const hgCreeps = bot.GetNearbyLaneCreeps(math.min(attackRange + 120, 950), true);
                    if (hgCreeps && hgCreeps.length > 0) {
                        for (const c of hgCreeps) {
                            if (jmz.IsValid(c) && jmz.CanBeAttacked(c) && (!ancHeight || GetHeightLevel(c.GetLocation()) >= ancHeight || GetUnitToUnitDistance(bot, c) <= attackRange)) {
                                bot.Action_AttackUnit(c, true);
                                return;
                            }
                        }
                    }
                }
                return;
            }
            jmz.SetCombatTarget(bot, focusTarget);
            if (ShouldSpreadBeforeAttacking(bot, focusTarget, formEdge, attackRange)) {
                bot.Action_MoveToLocation(formEdge);
            } else if (jmz.IsInRange(bot, focusTarget, math.max(nSearchRange, 1200))) {
                bot.Action_AttackUnit(focusTarget, true);
            } else if (buildingTier === 3) {
                bot.Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, formEdge, teamFtn, ancient));
            } else {
                bot.Action_AttackMove(GetSafeHighGroundApproachLoc(bot, focusTarget.GetLocation(), teamFtn, ancient));
            }
            return;
        }
        if (isPrestageHG) {
            jmz.ClearCombatTarget(bot);
            (bot as any)._hgHoldUntil = now + 0.65;
        }
        // Fog-siege anti-stagger guard: when >=3 enemies were JUST seen outside our T3 (<2500u) and momentarily
        // stepped into fog, do NOT let 1-2 respawning survivors walk out onto the T3 ramp edge! Hold 480u deeper
        // behind T3/Rax until teammates revive/gather, clearing only HG creeps already inside attackRange.
        if (buildingTier === 3 && enemiesAtAncientNow === 0 && recentEnHG.length >= 3) {
            const alliesFogHG = jmz.GetAlliesNearLoc(hub, 1650) || [];
            let healthyFogHG = 0;
            for (const al of alliesFogHG) {
                if (jmz.IsValidHero(al) && jmz.GetHP(al) >= 0.42) healthyFogHG++;
            }
            const aliveFog = jmz.GetNumOfAliveHeroes(false);
            if (healthyFogHG <= 2 || (healthyFogHG < math.min(3, recentEnHG.length) && aliveFog > healthyFogHG)) {
                const fogHoldBase = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 480);
                const fogHoldLoc = ComputeDefendFormationLoc(bot, fogHoldBase, teamFtn, 0.85);
                const hgCreepsFog = bot.GetNearbyLaneCreeps(math.min(attackRange + 60, 720), true);
                if (hgCreepsFog && hgCreepsFog.length > 0 && GetUnitToLocationDistance(bot, fogHoldLoc) <= 420) {
                    for (const c of hgCreepsFog) {
                        const cOnHG = !ancHStag || GetHeightLevel(c.GetLocation()) >= ancHStag;
                        if (jmz.IsValid(c) && jmz.CanBeAttacked(c) && cOnHG && GetUnitToUnitDistance(bot, c) <= attackRange) {
                            bot.Action_AttackUnit(c, true);
                            return;
                        }
                    }
                }
                if (GetUnitToLocationDistance(bot, fogHoldLoc) > 180) {
                    bot.Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, fogHoldLoc, teamFtn, ancient));
                }
                return;
            }
        }
        // Clear enemy creeps attacking T3/Barracks WITHOUT walking down-ramp onto low ground!
        if (enemiesAtAncientNow === 0 && TryHighGroundCreepAggroPull(bot, edgeInside, ancient, attackRange, now)) {
            return;
        }
        const ancLocCreep = ancient !== null ? ancient.GetLocation() : null;
        const ancHCreep = ancLocCreep !== null && GetHeightLevel ? GetHeightLevel(ancLocCreep) : null;
        const creepsAtHG = bot.GetNearbyLaneCreeps(1200, true);
        if (creepsAtHG && creepsAtHG.length > 0 && GetUnitToLocationDistance(bot, hub) <= 1400) {
            for (const c of creepsAtHG) {
                if (jmz.IsValid(c) && jmz.CanBeAttacked(c)) {
                    const cOnHG = !ancHCreep || GetHeightLevel(c.GetLocation()) >= ancHCreep;
                    const cInAtkRange = GetUnitToUnitDistance(bot, c) <= attackRange;
                    if (cOnHG || cInAtkRange) {
                        bot.Action_AttackUnit(c, true);
                        return;
                    }
                }
            }
        }
        const enemyAtHG = jmz.Utils.CountEnemyHeroesOnHighGround(nTeam);
        const nearEdgeEnemies = jmz.GetLastSeenEnemiesNearLoc(edgeInside, 1600);
        if (!isPrestageHG && enemyAtHG >= 1 && nearEdgeEnemies.length > 0) {
            let moveTarget: Vector | null = null;
            for (const enemyId of nearEdgeEnemies) {
                const info = GetHeroLastSeenInfo(enemyId);
                if (info && info[0] && info[0].location) {
                    if (!ancHCreep || GetHeightLevel(info[0].location) >= ancHCreep) {
                        moveTarget = info[0].location;
                        break;
                    }
                }
            }
            // Pure MoveToLocation (NEVER AttackMove!) so defenders never stop on low ground or get auto-aggro pulled down the T3 ramp!
            bot.Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, moveTarget || formEdge, teamFtn, ancient));
        } else {
            // Stand in spread high-ground formation behind our threatened T3/Barracks — pure MoveToLocation prevents 800u AttackMove ramp pulls!
            bot.Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, formEdge, teamFtn, ancient));
        }
        return;
    }

    // Outer T1/T2 anti-stagger ("anti-葫芦娃"): wait 620u behind tower ONLY while teammates are still arriving
    // AND no enemy has already closed within immediate fight range (never freeze silently in a live 5v5!).
    const enemiesAtHub = jmz.GetEnemiesNearLoc(hub, SEARCH_RANGE_DEFAULT);
    const recentEnHub = jmz.GetLastSeenEnemiesNearLoc(hub, 2300);
    const effEnCount = math.max(enemiesAtHub.length, recentEnHub.length);
    const alliesAtHub = jmz.GetAlliesNearLoc(hub, 1500) || [];
    const aliveAlliesOuter = jmz.GetNumOfAliveHeroes(false);
    const outerNeedAllies = math.min(effEnCount - 1, math.min(4, aliveAlliesOuter));
    const nearestOuterEn = enemiesAtHub[0];
    const outerEnClose = jmz.IsValidHero(nearestOuterEn) && GetUnitToUnitDistance(bot, nearestOuterEn) <= math.max(700, attackRange + 80);
    // C-05 Wave-Clear First ('防守的要点是清兵而不是杀人'):
    // When locally outnumbered on an outer tower, safely clear approaching enemy lane creeps in range first!
    if (effEnCount >= 3 && alliesAtHub.length < effEnCount) {
        const waveCreeps = bot.GetNearbyLaneCreeps(math.min(attackRange + 140, 950), true);
        if (waveCreeps && waveCreeps.length > 0 && (!jmz.IsValidHero(nearestOuterEn) || GetUnitToUnitDistance(bot, nearestOuterEn) > attackRange + 80)) {
            let bestWaveCreep: Unit | null = null;
            let bestWaveScore = -1;
            for (const c of waveCreeps) {
                if (jmz.IsValid(c) && jmz.CanBeAttacked(c)) {
                    const distToEn = jmz.IsValidHero(nearestOuterEn) ? GetUnitToUnitDistance(c, nearestOuterEn) : 9999;
                    if (distToEn >= 220) {
                        const sc = c.GetAttackDamage() + (c.GetUnitName().includes("ranged") || c.GetUnitName().includes("siege") ? 80 : 0);
                        if (sc > bestWaveScore) {
                            bestWaveScore = sc;
                            bestWaveCreep = c;
                        }
                    }
                }
            }
            if (bestWaveCreep) {
                bot.Action_AttackUnit(bestWaveCreep, true);
                return;
            }
        }
    }
    const formHub = ComputeDefendFormationLoc(bot, hub, teamFtn, 0.92);
    if (effEnCount >= 2 && (Strategy as any).CallHumanToActiveFight) {
        let outerAllyAttacked = bot.WasRecentlyDamagedByAnyHero(3.0);
        if (!outerAllyAttacked) {
            for (const al of alliesAtHub) {
                if (jmz.IsValidHero(al) && al.WasRecentlyDamagedByAnyHero(3.0)) {
                    outerAllyAttacked = true;
                    break;
                }
            }
        }
        if (outerAllyAttacked) {
            (Strategy as any).CallHumanToActiveFight(bot, lane, hub, buildingTier);
        }
    }
    const isBehind345Hold = laneDefendReason === "defend_behind_345";
    const incomingTpOuter = jmz.Utils.GetAllyIdsInTpToLocation(hub, 1500).length;
    const effOuterAllies = alliesAtHub.length + incomingTpOuter;
    if (effEnCount >= 3 && (isBehind345Hold || (effOuterAllies < outerNeedAllies && aliveAlliesOuter > alliesAtHub.length))) {
        const outerFight = Strategy.EvaluateAreaFight(hub, 1700, bot);
        const outnumberedBehind = outerFight.suicide || (effOuterAllies < effEnCount && outerFight.ratio < 0.88);
        if (outerEnClose && isBehind345Hold && outnumberedBehind) {
            // Enemy 4-5 man dove our outer tower while our carry is split-pushing: kite safely back toward Fountain/T3
            // instead of charging forward 3v5 into a wipe!
            jmz.ClearCombatTarget(bot);
            const kiteOuter = jmz.AdjustLocationWithOffsetTowardsFountain(bot.GetLocation(), 620);
            bot.Action_MoveToLocation(ComputeDefendFormationLoc(bot, kiteOuter, teamFtn, 0.85));
            return;
        }
        if (!outerEnClose) {
            const waitBase = jmz.AdjustLocationWithOffsetTowardsFountain(hub, 520);
            const waitBehindTower = ComputeDefendFormationLoc(bot, waitBase, teamFtn, 0.92);
            if (GetUnitToLocationDistance(bot, waitBehindTower) > 180) {
                bot.Action_MoveToLocation(waitBehindTower);
            }
            return;
        }
    }

    // Prefer prioritized high-value focus target (squishy carries/casters over frontline tanks!) and ALWAYS SetTarget so hero spells fire!
    const defFocus = (Strategy.GetHighGroundFocusTarget && Strategy.GetHighGroundFocusTarget(bot, lane, hub)) || enemiesAtHub[0];
    if (jmz.IsValidHero(defFocus) && jmz.IsInRange(bot, defFocus, math.max(nSearchRange, 1200))) {
        jmz.SetCombatTarget(bot, defFocus);
        if (ShouldSpreadBeforeAttacking(bot, defFocus, formHub, attackRange)) {
            bot.Action_MoveToLocation(formHub);
            return;
        }
        bot.Action_AttackUnit(defFocus, true);
        return;
    }

    const nEnemyHeroes = bot.GetNearbyHeroes(SEARCH_RANGE_DEFAULT, true, BotMode.None);
    if (jmz.IsValidHero(nEnemyHeroes[0]) && jmz.IsInRange(bot, nEnemyHeroes[0], nSearchRange)) {
        jmz.SetCombatTarget(bot, nEnemyHeroes[0]);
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

    // Move into anti-clump defensive formation; avoid AttackMove when outnumbered on outer towers
    const outerSafeMoveOnly = effEnCount >= 3 && (isBehind345Hold || alliesAtHub.length < effEnCount);
    if (bld && ShouldDefend(bot, bld, 1600)) {
        if (outerSafeMoveOnly) {
            bot.Action_MoveToLocation(formHub);
        } else {
            bot.Action_AttackMove(formHub);
        }
        return;
    }

    const dist = ds.distanceToLane[lane] || GetUnitToLocationDistance(bot, hub);
    if (!outerSafeMoveOnly && (ds.weAreStronger || ds.nInRangeAlly.length >= ds.nInRangeEnemy.length) && dist < SEARCH_RANGE_DEFAULT) {
        bot.Action_AttackMove(formHub);
    } else if (dist > SEARCH_RANGE_DEFAULT * 1.7) {
        bot.Action_MoveToLocation(formHub);
    } else {
        bot.Action_MoveToLocation(formHub);
    }
}

export function OnEnd() {
    // no-op
}
