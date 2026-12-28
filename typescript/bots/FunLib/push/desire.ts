import * as jmz from "bots/FunLib/jmz_func";
import * as Strategy from "bots/FunLib/aba_strategy";
import { BotMode, BotModeDesire, Lane, Tower, Unit } from "bots/ts_libs/dota";
import { autoCleanupCache, getCachedAlliesNearLoc, getCachedEnemiesNearLoc, getGlobalGameState, getGlobalLocationState } from "../global_cache";
import { BOT_MODE_DESIRE_EXTRA_LOW, getEnemyAncient, pingTimeDelta, setEnemyAncient, setPushReason, StartToPushTime } from "./cache";
import { GetLaneBuildingTier, HasBackdoorProtect, ShouldWaitForImportantItemsSpells } from "./helpers";
import { BASE_ANC_RADIUS, WhichLaneToPush } from "./objectives";

/* -----------------------------------------------------------------------------
 * Desire front-door
 * ---------------------------------------------------------------------------*/
export function GetPushDesire(bot: Unit, lane: Lane): BotModeDesire {
    // 0) quick invalid checks
    if (bot.IsInvulnerable() || !bot.IsHero() || !bot.IsAlive() || !bot.GetUnitName().includes("hero") || bot.IsIllusion()) {
        return BotModeDesire.None;
    }

    if (bot.GetLevel() < 3) {
        return BotModeDesire.None;
    }

    // 1) very small cache by bot+lane for stability
    // const cacheKey = `PushDesire:${bot.GetPlayerID()}:${lane ?? -1}`;
    // const cachedVar = jmz.Utils.GetCachedVars(cacheKey, 0.6);
    // if (cachedVar != null) {
    //     (bot as any).pushDesire = cachedVar;
    //     return cachedVar;
    // }

    // 2) compute and publish
    const res = GetPushDesireHelper(bot, lane);
    // jmz.Utils.SetCachedVars(cacheKey, res);
    (bot as any).pushDesire = res;
    return res;
}

/* -----------------------------------------------------------------------------
 * Desire core
 * ---------------------------------------------------------------------------*/
export function GetPushDesireHelper(bot: Unit, lane: Lane): BotModeDesire {
    // Keep the intent: avoid pushing too early or when other team jobs override.
    if ((bot as any).laneToPush == null) (bot as any).laneToPush = lane;

    // Update global caches & macro strategy tracker
    autoCleanupCache();
    Strategy.UpdateTracker();
    const gameState = getGlobalGameState();
    const locationState = getGlobalLocationState();
    const timeline = Strategy.GetPushTimelineState();
    const laneTier = GetLaneBuildingTier(lane);
    const allThreeRazed = Strategy.AreAllLanesRazed();

    // Yield immediately when Tormentor or Roshan team commitment is active
    if (Strategy.GetTormentorLockLevel() !== "none" || Strategy.IsRoshanCommitted()) {
        setPushReason(bot, lane, "ret_yield_objective");
        return BotModeDesire.None;
    }

    // Disband low-HP push cleanly when enemy high-value cores are about to respawn
    if (Strategy.ShouldDisbandLowHPPush(bot)) {
        setPushReason(bot, lane, "ret_disband_enemy_respawn");
        return BotModeDesire.None;
    }

    // Strict razed-lane rule: if a lane has neither T3 nor Barracks left, its push desire is
    // strictly 0 — EXCEPT when all 3 lanes are razed, in which case ONLY Mid is pushed to end.
    if (Strategy.IsLaneRazed(lane)) {
        if (!allThreeRazed || lane !== Lane.Mid) {
            setPushReason(bot, lane, "ret_lane_razed");
            return BotModeDesire.None;
        }
    }

    const teamPower = Strategy.EvaluateTeamCombatPower();

    let nMaxDesire = 0.85;
    const nSearchRange = 2000;
    const botActiveMode = bot.GetActiveMode();
    const nModeDesire = bot.GetActiveModeDesire();
    const bMyLane = bot.GetAssignedLane() === lane;
    const isMidOrEarlyGame = gameState.isEarlyGame || gameState.isMidGame;

    setEnemyAncient(gameState.enemyAncient);
    const hEnemyAncient = getEnemyAncient();

    // Current, LOCAL threat picture around the bot (not reused across Think)
    const alliesHere = getCachedAlliesNearLoc(bot.GetLocation(), 1600);
    const enemiesHere = getCachedEnemiesNearLoc(bot.GetLocation(), 1600);

    // --- Strong base-defense gate for push ---
    const team = gameState.team;
    const ourAncient = gameState.ourAncient;
    const enemiesAtAncient = jmz.Utils.CountEnemyHeroesNear(ourAncient!.GetLocation(), BASE_ANC_RADIUS);
    const enemiesOnOurHG = jmz.Utils.CountEnemyHeroesOnHighGround(team);
    // If Ancient or High Ground under direct pressure → yield to base defense
    if (enemiesAtAncient >= 1 || enemiesOnOurHG >= 1) {
        setPushReason(bot, lane, "ret_enemies_at_ancient");
        return BotModeDesire.ExtraLow;
    }

    // If this bot is specifically assigned to defend a tower, yield to defense
    if (Strategy.IsAssignedDefender(bot)) {
        setPushReason(bot, lane, "ret_assigned_defender");
        return BotModeDesire.ExtraLow;
    }

    // --- Push safety gates (anti-deadlock!) ---
    // Never push with 2+ hero count disadvantage
    if (gameState.aliveAllyCount <= gameState.aliveEnemyCount - 2) {
        setPushReason(bot, lane, "ret_down_2plus_heroes");
        return BotModeDesire.None;
    }

    const laneFront = GetLaneFrontLocation(gameState.team, lane, 0);
    const distBotToLaneFront = GetUnitToLocationDistance(bot, laneFront);
    const alliesAtLaneFront = jmz.GetAlliesNearLoc(laneFront, 2200).length;
    const laneFrontSafe = Strategy.IsLaneLocationSafeToFarm(lane, laneFront);

    // Dynamic safe-line solo overextension check (anchored to our nearest standing tower,
    // NOT static half-map!): never overextend solo past our safe lane boundary with enemies missing.
    if (!laneFrontSafe && distBotToLaneFront < 2000 && alliesHere.length <= 1 && alliesAtLaneFront <= 1 && gameState.aliveEnemyCount >= 3) {
        setPushReason(bot, lane, "ret_overextended_solo");
        return BotModeDesire.None;
    }

    // Evaluate committed team push campaign & mid-game unified Team Objective (max 1 deviator across entire team!)
    const teamObj = Strategy.GetTeamObjective();
    const preferredLane =
        teamObj.active && teamObj.type === "push" && teamObj.lane != null ? teamObj.lane : WhichLaneToPush(bot, lane);
    const campaign = Strategy.EvaluatePushCampaign(bot, preferredLane);
    const shouldJoinCamp = campaign.active && Strategy.ShouldJoinPushCampaign(bot);
    const isCampaignLane = shouldJoinCamp && campaign.lane === lane;

    // Mid-game unified Team Objective discipline: never split-push another lane during a REAL (non-default)
    // team push objective unless this bot holds the single allowed deviator slot!
    if (
        teamObj.active &&
        teamObj.type === "push" &&
        !(teamObj as any).isDefaultFocus &&
        teamObj.lane != null &&
        teamObj.lane !== lane
    ) {
        if (!Strategy.CanBotDeviateFromTeamObjective(bot)) {
            setPushReason(bot, lane, "ret_team_obj_other_lane");
            return BotModeDesire.None;
        }
    }

    // 4+1 behind-team counter-push: if campaign is active for teammates but this Pos 1 carry
    // was intentionally left to farm safely, yield push on all lanes.
    if (campaign.active && !shouldJoinCamp) {
        setPushReason(bot, lane, "ret_4p1_carry_farm");
        return BotModeDesire.None;
    }

    // High-ground economic gate (T3 / Barracks / T4 / Ancient)
    const isHighGroundPush = laneTier >= 3;
    if (isHighGroundPush) {
        if (!isCampaignLane && !campaign.hgAllowed) {
            setPushReason(bot, lane, "ret_hg_nw_gate");
            return BotModeDesire.VeryLow;
        }
        if (isCampaignLane) {
            nMaxDesire = math.max(nMaxDesire, 0.92);
        }
    } else if (!isCampaignLane && teamPower.ratio < 0.82 && 5 - gameState.aliveEnemyCount < 2) {
        // Do NOT force a vastly outgunned team to march out and feed at enemy T1/T2
        setPushReason(bot, lane, "ret_team_too_weak");
        return BotModeDesire.VeryLow;
    } else if (isCampaignLane) {
        nMaxDesire = math.max(nMaxDesire, 0.88);
    }

    // Reduce desire when low HP
    const botHpNow = jmz.GetHP(bot);
    if (botHpNow < 0.35 || (botHpNow < 0.45 && !Strategy.IsSiegeTankOrHeartHolder(bot, bot.GetLocation())[0])) {
        nMaxDesire = math.min(nMaxDesire, 0.25);
    }

    // When all 5 enemies are alive: keep committed campaign push strong (0.78-0.92),
    // while capping casual non-campaign pushes at 0.48 (below core farm_desire 0.60-0.74!)
    const timelineUrgent =
        (laneTier === 1 && timeline.pushT1Now) ||
        (laneTier === 2 && timeline.pushT2Now);
    if (gameState.aliveEnemyCount >= 5) {
        if (isHighGroundPush && isCampaignLane) {
            nMaxDesire = math.min(nMaxDesire, 0.92);
        } else if (isCampaignLane) {
            nMaxDesire = math.min(nMaxDesire, 0.84);
        } else {
            nMaxDesire = math.min(nMaxDesire, 0.48);
        }
    }

    // Tightened 600u threat handoff: ignore enemies hovering 650-1600u away so advantaged teams keep hitting towers;
    // once an enemy enters 600u (spell/initiation range), Focus-Fire / ATTACK engages immediately!
    const closeEnemies600 = getCachedEnemiesNearLoc(bot.GetLocation(), 600);
    if (closeEnemies600.length > 0 && alliesHere.length >= closeEnemies600.length) {
        nMaxDesire = math.min(nMaxDesire, 0.62);
    }

    // Sync lane selection with hard bot modes
    if (botActiveMode === BotMode.PushTowerTop) {
        (bot as any).laneToPush = Lane.Top;
    } else if (botActiveMode === BotMode.PushTowerMid) {
        (bot as any).laneToPush = Lane.Mid;
    } else if (botActiveMode === BotMode.PushTowerBot) {
        (bot as any).laneToPush = Lane.Bot;
    }

    // Do not push too early (Turbo is faster-time environment)
    // Use raw DotaTime() (NOT gameState.currentTime which is 2x in Turbo!) so Turbo thresholds are never double-halved
    const currentTime = DotaTime();

    // Ignore push if someone just pinged "defend" recently
    (jmz.Utils as any)["GameStates"] = (jmz.Utils as any)["GameStates"] || {};
    (jmz.Utils as any)["GameStates"]["defendPings"] = (jmz.Utils as any)["GameStates"]["defendPings"] || { pingedTime: GameTime() };
    if (GameTime() - (jmz.Utils as any)["GameStates"]["defendPings"].pingedTime <= 5.0) {
        return BotModeDesire.None;
    }

    // Early laning rules & neutral objectives that override pushing
    // Guard Tormentor proximity with IsDoingTormentor(bot) — in 7.42 the Tormentor waiting spot
    // is within 1650-2060u of Dire Top T1 (night) / Radiant Bot T1 (day), so an unguarded 2500u
    // radius creates an invisible anti-push forcefield whenever >=3 allies push those outer T1s!
    if (
        (!bMyLane && jmz.IsCore(bot) && gameState.isLaningPhase) ||
        (jmz.IsDoingRoshan(bot) && jmz.GetAlliesNearLoc(locationState.roshanLocation, 2800).length >= 3) ||
        (isMidOrEarlyGame &&
            jmz.IsDoingTormentor(bot) &&
            (jmz.GetAlliesNearLoc(locationState.tormentorLocation, 1600).length >= 3 || jmz.GetAlliesNearLoc(locationState.tormentorWaitingLocation, 2500).length >= 3))
    ) {
        return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
    }

    // If a team member is still very low level, hold early pushes (do not block past T1 deadline)
    if (!timelineUrgent && currentTime < timeline.t1Deadline) {
        for (let i = 1; i <= GetTeamPlayers(team).length; i++) {
            const member = GetTeamMember(i);
            if (member !== null && member.GetLevel() < 6) {
                return BotModeDesire.None;
            }
        }
    }

    // Human opponents → delay high-commit pushes before early laning wraps up (faster in Turbo)
    const [nH] = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam());
    const effectiveStartPushTime = timeline.isTurbo ? 5 * 60 : StartToPushTime;
    if (nH > 0 && currentTime <= effectiveStartPushTime) {
        return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
    }

    // If we are actively defending, cap the max desire slightly lower
    if (jmz.IsDefending(bot) && nModeDesire >= 0.8) {
        nMaxDesire = 0.75;
    }

    // Respect allied "attack here" human ping on a tower if it matches lane
    const [human, humanPing] = jmz.GetHumanPing();
    if (human !== null && humanPing !== null && !humanPing.normal_ping && DotaTime() > 0) {
        const [isPinged, pingedLane] = jmz.IsPingCloseToValidTower(GetOpposingTeam(), humanPing, 700, 5.0);
        if (isPinged && lane === pingedLane && GameTime() < humanPing.time + pingTimeDelta) {
            return 0.9 as BotModeDesire;
        }
    }

    // If we're off doing Tormentor far from enemy ancient, lower desire
    if (hEnemyAncient && hEnemyAncient !== null) {
        if (jmz.IsDoingTormentor(bot) && GetUnitToUnitDistance(bot, hEnemyAncient) > 4000) {
            return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
        }
    }

    // Team state snapshot (used for several gates below) - using cached values
    const aAliveCount = gameState.aliveAllyCount;
    const eAliveCount = gameState.aliveEnemyCount;
    const aAliveCoreCount = gameState.aliveAllyCoreCount;
    const eAliveCoreCount = gameState.aliveEnemyCoreCount;

    const hAncient = gameState.ourAncient;
    // Base push desire calculation - missing function implementation
    let nPushDesire = 0.5; // Default base desire
    //   const allyKills = jmz.GetNumOfTeamTotalKills(false) + 1;
    //   const enemyKills = jmz.GetNumOfTeamTotalKills(true) + 1;
    //   const teamKillsRatio = allyKills / enemyKills; // (not used later but retained)

    // If enemies are at our ancient and we have few allies nearby → cap desire
    const teamAncientLoc = hAncient!.GetLocation();
    const nEffAlliesNearAncient = jmz.GetAlliesNearLoc(teamAncientLoc, 4500).length + jmz.Utils.GetAllyIdsInTpToLocation(teamAncientLoc, 4500).length;
    const nEnemiesAroundAncient = jmz.GetEnemiesAroundLoc(teamAncientLoc, 4500);
    if (nEnemiesAroundAncient > 0 && nEffAlliesNearAncient < 1) {
        nMaxDesire = 0.65;
    }

    // Enhanced local threat assessment - consider team advantages
    const networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth;
    const enemyAverageLevel = jmz.GetAverageLevel(true);
    const levelAdvantage = gameState.averageLevel - enemyAverageLevel;
    const hasSignificantAdvantage = networthAdvantage > 15000 || levelAdvantage > 2;

    // Powerplay boost: immediately convert 1-2+ enemy kills into coordinated tower push AFTER laning phase
    const enemyDeadCount = 5 - gameState.aliveEnemyCount;
    const pickoffMinTime = timeline.isTurbo ? 6 * 60 : 12 * 60;
    const hasPickoffAdvantage = enemyDeadCount >= 1 && aAliveCount > eAliveCount && currentTime >= pickoffMinTime;
    let powerplayBonus = 0;
    if (enemyDeadCount >= 2 && currentTime >= (timeline.isTurbo ? 5.5 * 60 : 11 * 60)) {
        powerplayBonus = RemapValClamped(enemyDeadCount, 2, 4, 0.4, 1.0);
        nMaxDesire = 0.95;
    } else if (hasPickoffAdvantage) {
        powerplayBonus = 0.28;
        nMaxDesire = math.max(nMaxDesire, 0.85);
    }

    // If outnumbered in *local* area, desire is very low (avoid feed)
    // But be more lenient when team has significant advantages
    if (alliesHere.length < enemiesHere.length && alliesHere.length <= eAliveCount - 1 && aAliveCount < eAliveCount) {
        if (hasSignificantAdvantage && alliesHere.length >= enemiesHere.length - 1) {
            // Allow pushing when team has big advantage even if slightly outnumbered locally
            nMaxDesire = Math.min(nMaxDesire, 0.6); // Reduce but don't eliminate
        } else {
            return BotModeDesire.VeryLow;
        }
    }

    // If critical items/spells are cooling down near the push location → be cautious
    const vEnemyLaneFrontLocation = GetLaneFrontLocation(gameState.enemyTeam, lane, 0);
    const waitForSpells = ShouldWaitForImportantItemsSpells(vEnemyLaneFrontLocation);
    if (waitForSpells && eAliveCount >= aAliveCount && eAliveCoreCount >= aAliveCoreCount) {
        nMaxDesire = Math.min(nMaxDesire, 0.5);
    }

    // If already targeting a building that is backdoored, kill desire immediately
    const botTarget = bot.GetAttackTarget();
    if (jmz.IsValidBuilding(botTarget) && !botTarget!.GetUnitName().includes("tower1") && !botTarget!.GetUnitName().includes("tower2")) {
        if (HasBackdoorProtect(botTarget!)) {
            return BOT_MODE_DESIRE_EXTRA_LOW as BotModeDesire;
        }
    }

    // If close to enemy Ancient and it is ACTUALLY exposed (both T4s dead) during end-push/wipe, focus it!
    const t4Alive =
        GetTower(gameState.enemyTeam, Tower.Base1) !== null || GetTower(gameState.enemyTeam, Tower.Base2) !== null;
    if (
        hEnemyAncient &&
        !t4Alive &&
        (allThreeRazed || eAliveCount <= 1) &&
        GetUnitToUnitDistance(bot, hEnemyAncient) < nSearchRange * 0.5 &&
        jmz.CanBeAttacked(hEnemyAncient) &&
        !bot.WasRecentlyDamagedByAnyHero(1) &&
        jmz.GetHP(bot) > 0.5 &&
        !HasBackdoorProtect(hEnemyAncient)
    ) {
        bot.SetTarget(hEnemyAncient);
        bot.Action_AttackUnit(hEnemyAncient, true);
        return RemapValClamped(jmz.GetHP(bot), 0, 0.5, BotModeDesire.None, 0.98) as BotModeDesire;
    }

    // Decide which lane to push: active committed campaign locks everyone onto the announced lane
    const pushLane = campaign.active && campaign.lane !== null ? campaign.lane : preferredLane;
    const isCurrentLanePushLane = pushLane === lane;
    const outerCombatViable = teamPower.ratio >= 0.85 || enemyDeadCount >= 2 || hasPickoffAdvantage;

    // Group push logic: unite on pushLane when a campaign is active, or when combat-viable outer push applies
    const shouldConsiderPush =
        isCurrentLanePushLane &&
        (isCampaignLane ||
            (outerCombatViable &&
                (timelineUrgent ||
                    enemyDeadCount >= 2 ||
                    hasPickoffAdvantage ||
                    !jmz.IsCore(bot) ||
                    jmz.IsLateGame() ||
                    isMidOrEarlyGame)));

    if (shouldConsiderPush) {
        const allowNumbers =
            isCampaignLane ||
            (outerCombatViable &&
                (timelineUrgent ||
                    eAliveCount === 0 ||
                    enemyDeadCount >= 2 ||
                    hasPickoffAdvantage ||
                    aAliveCoreCount >= eAliveCoreCount ||
                    (aAliveCoreCount >= 1 && aAliveCount >= eAliveCount + 2) ||
                    (networthAdvantage > 5000 && aAliveCount >= eAliveCount - 1) ||
                    (levelAdvantage > 2 && aAliveCount >= eAliveCount - 1)));

        if (allowNumbers) {
            if (isCampaignLane) {
                nPushDesire = nPushDesire + (isHighGroundPush ? 0.5 : 0.4);
            } else if (timelineUrgent) {
                nPushDesire = nPushDesire + 0.35;
            }
            if (gameState.hasAegis) {
                nPushDesire = nPushDesire + 0.3;
            }
            if (aAliveCount >= eAliveCount - 1) {
                const networthBonus = RemapValClamped(networthAdvantage, 3000, 20000, 0.0, 1.2);
                nPushDesire = nPushDesire + networthBonus;
            }
            if (levelAdvantage > 0) {
                const levelBonus = RemapValClamped(levelAdvantage, 0, 8, 0.0, 0.6);
                nPushDesire = nPushDesire + levelBonus;
            }
            if (aAliveCount > eAliveCount) {
                const groupBonus = RemapValClamped(aAliveCount - eAliveCount, 1, 3, 0.15, 0.45);
                nPushDesire = nPushDesire + groupBonus;
            }

            const maxPushScale = powerplayBonus > 0 ? 1.5 : 1.1;
            const resDesire = RemapValClamped((nPushDesire + powerplayBonus) * jmz.GetHP(bot), 0, maxPushScale, 0, nMaxDesire) as BotModeDesire;
            setPushReason(
                bot,
                lane,
                isCampaignLane
                    ? campaign.reason
                    : timelineUrgent
                      ? `ok_timeline_t${laneTier}`
                      : enemyDeadCount >= 2
                        ? "ok_powerplay"
                        : "ok_group_push"
            );
            return resDesire;
        }
    }

    setPushReason(bot, lane, isCurrentLanePushLane ? "ret_allowNumbers_false" : "ret_other_push_lane");
    return BotModeDesire.ExtraLow;
}
