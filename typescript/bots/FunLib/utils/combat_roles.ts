import { BotActionType, BotMode, BotScriptEnums, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import { Request } from "bots/ts_libs/utils/http_utils/http_req";
import { add, dot, length3D, multiply, sub } from "bots/ts_libs/utils/native-operators";
import { HeroName } from "bots/ts_libs/dota/heroes";
import { AOEHeroThreat, EstimatedEnemyRoles, SpecialAOEHeroesDetails } from "./constants";
import { GetCachedVars, SetCachedVars } from "./cache_timers";
import { PrintTable } from "./debug_print";
import { GetDistanceFromAncient, GetEnemyFountainTpPoint, GetTeamFountainTpPoint, GetTeamSideDirection } from "./geometry";
import { GetLastSeenEnemyIdsNearLocation, GetNumOfAliveHeroes, HasItem, IsValidHero, IsValidUnit } from "./units";

// TODO: To guess the role of an enemy bot. Role should be determine around 1-2mins in the game based on lanes. In mid-late game, re-determine by networth.
export function DetermineEnemyBotRole(bot: Unit): number {
    const botName = bot.GetUnitName();
    const estimatedRole = EstimatedEnemyRoles[botName];
    if (estimatedRole == null) {
        print(`Enemy bot ${botName} role not cached yet.`);
        return 3;
    }

    return estimatedRole.role;
}

// TODO: Just trying. Does not work.
export function QueryCounters(heroId: number) {
    print("heroId=" + heroId);
    Request.RawGetRequest(`https://api.opendota.com/api/heroes/${heroId}/matchups`, function (res) {
        PrintTable(res);
    });
}

export function InitiStats() {
    Request.GetUUID(function (uuid) {
        print("uuid=" + uuid);
    });
}

/**
 * Check if the given enemy hero meets the "threat conditions" for special AOE.
 *
 * @param enemy - The enemy hero unit.
 * @param threatInfo - The conditions for that hero (level, items, modifiers).
 * @returns true if the enemy meets the condition, otherwise false.
 */
function DoesHeroMeetThreatConditions(enemy: Unit, threatInfo: AOEHeroThreat): boolean {
    // Check level requirement
    if (enemy.GetLevel() < threatInfo.minLevel) {
        return false;
    }

    // Check items
    for (const itemName of threatInfo.requiredItems) {
        // If the hero does not have at least one instance of 'itemName', fail
        if (!HasItem(enemy, itemName)) {
            return false;
        }
    }

    // Check required modifiers
    for (const modName of threatInfo.requiredModifiers) {
        // If the hero does not have 'modName' active, fail
        if (!enemy.HasModifier(modName)) {
            return false;
        }
    }

    return true;
}

/**
 * Determine if there's at least one dangerous "Special AOE hero" nearby
 * that meets the threat conditions for big combos.
 *
 * @param bot - The bot unit to check around.
 * @param nRadius - The search radius (e.g. 500 or 2000).
 * @returns true if we found at least one special AOE threat in range.
 */
const blinkBuffer = 1200;
export function IsAnySpecialAOEThreatNearby(bot: Unit, nRadius: number): boolean {
    // 1) Grab the list of nearby enemy heroes
    // const nearbyEnemies = bot.GetNearbyHeroes(radius, true, BotMode.None);
    // if (!nearbyEnemies || nearbyEnemies.length === 0) {
    //     return false;
    // }

    // 2) Iterate each enemy hero
    for (const enemy of GetUnitList(UnitType.EnemyHeroes)) {
        if (!IsValidHero(enemy)) continue;
        const enemyName = enemy.GetUnitName() as HeroName;
        if (!(enemyName in SpecialAOEHeroesDetails)) continue;

        if (GetUnitToUnitDistance(bot, enemy) > nRadius + blinkBuffer) continue;
        if (bot.GetNearbyHeroes(nRadius, false, BotMode.None).length <= 1 && bot.GetNearbyLaneCreeps(nRadius, false).length <= 2) continue;

        if (DoesHeroMeetThreatConditions(enemy, SpecialAOEHeroesDetails[enemyName])) return true;
    }
    return false;
}

/**
 * Check if the bots should spread out.
 * @param bot - The bot to check.
 * @param minDistance - The minimum distance to check.
 * @returns True if the bots should spread out, false otherwise.
 */
export function ShouldBotsSpreadOut(bot: Unit, minDistance: number): boolean {
    // const cacheKey = "ShouldBotsSpreadOut" + bot.GetPlayerID();
    // const cachedRes = GetCachedVars(cacheKey, 0.1);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }

    let bResult = false;
    const threatNearby = IsAnySpecialAOEThreatNearby(bot, minDistance);
    if (threatNearby) {
        bResult = true;
    }
    // SetCachedVars(cacheKey, bResult);
    return bResult;
}

/**
 * Get the nearby ally units.
 * @param bot - The bot to check.
 * @param allyDistanceThreshold - The distance threshold to check for allies.
 * @returns An array of ally units.
 */
export function GetNearbyAllyUnits(bot: Unit, allyDistanceThreshold: number): Unit[] {
    // const cacheKey = "GetNearbyAllyUnits" + bot.GetPlayerID();
    // const cachedRes = GetCachedVars(cacheKey, 0.1);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }
    const hNearbyAllies = bot.GetNearbyHeroes(allyDistanceThreshold, false, BotMode.None);
    const hNearbyLaneCreeps = bot.GetNearbyLaneCreeps(allyDistanceThreshold, false);
    const hNearbyUnits = hNearbyAllies.concat(hNearbyLaneCreeps);
    // SetCachedVars(cacheKey, hNearbyUnits);
    return hNearbyUnits;
}

/**
 * Smart spread out the bots.
 * Emphasizes moving away from allies/enemies quickly while still
 * giving a mild pull toward fountain side if needed.
 *
 * @param bot - The bot to move.
 * @param allyDistanceThreshold - Distance threshold to check for allies.
 * @param minDistance - The minimum distance to keep from allies.
 * @param avoidEnemyUnits - The enemy units to avoid.
 * @param onlyAvoidEnemyUnits - If true, only avoid enemy units (ignore allies).
 */
export function SmartSpreadOut(bot: Unit, allyDistanceThreshold: number, minDistance: number, avoidEnemyUnits: Unit[] = [], onlyAvoidEnemyUnits: boolean = false) {
    let hNearbyUnits: Unit[] = [];
    if (onlyAvoidEnemyUnits) {
        hNearbyUnits = avoidEnemyUnits;
    } else {
        hNearbyUnits = GetNearbyAllyUnits(bot, allyDistanceThreshold).concat(avoidEnemyUnits);
    }

    // 2) Get the direction that moves the bot away from any nearby allies/enemies:
    const dirAwayFromAlly = SpreadBotApartDir(bot, minDistance, hNearbyUnits);
    if (!dirAwayFromAlly) {
        // If there is no particular direction needed, move back to fountain
        bot.Action_MoveToLocation(add(GetTeamFountainTpPoint(), RandomVector(50)));
        return;
    }

    // Current location
    const botLoc = bot.GetLocation();

    // 3) A mild pull in the direction of our "team side"
    //    (this helps ensure we don't drift too far forward if no enemies are nearby).
    //    If you want to completely remove fountain logic, set fountainWeight to 0.
    const awayFromAllyWeight = 0.7; // Primary emphasis: spread away from allies/enemies
    const fountainWeight = 0.3; // Mild emphasis toward bot's own side
    let teamFountainDir = GetTeamSideDirection(GetTeam());

    // If absolutely no enemies to avoid, we could reduce the fountain direction:
    if (avoidEnemyUnits.length === 0) {
        teamFountainDir = multiply(teamFountainDir, 0.5);
    }

    // 4) Combine directions with weights, then normalize
    const combinedDir = add(multiply(dirAwayFromAlly, awayFromAllyWeight), multiply(teamFountainDir, fountainWeight)).Normalized();

    // 5) Multiply by desired spread distance:
    let finalDir = multiply(combinedDir, minDistance);

    // 6) Ensure we do NOT move toward the enemy fountain
    const enemyFountainDir = sub(GetEnemyFountainTpPoint(), botLoc).Normalized();

    // If finalDir is pointing in the same general direction as the enemy fountain, fix it
    if (dot(finalDir.Normalized(), enemyFountainDir) > 0) {
        // Override: push away from enemy fountain instead
        // or at least pull back with the 'team side' direction
        finalDir = multiply(teamFountainDir, minDistance);
    }

    let targetLoc = add(botLoc, finalDir);

    // 7) Another fail-safe check: if the bot is already quite close to the enemy base,
    //    do not proceed further in that direction.
    if (GetDistanceFromAncient(bot, true) < 2600) {
        // If the chosen target is still forward, override
        if (dot(sub(targetLoc, botLoc), enemyFountainDir) > 0) {
            finalDir = multiply(teamFountainDir, minDistance);
            targetLoc = add(botLoc, finalDir);
        }
    }

    // 8) Move the bot to the new target location with a small random offset
    bot.Action_MoveToLocation(add(targetLoc, RandomVector(50)));
}

/**
 * Spread the bot apart from the allies.
 * @param bot - The bot to check.
 * @param minDistance - The distance to check.
 * @param hNearbyUnits - The units to check.
 * @returns The direction to spread the bot apart.
 */
export function SpreadBotApartDir(bot: Unit, minDistance: number, hNearbyUnits: Unit[]): Vector | null {
    const botLoc = bot.GetLocation();

    for (const unit of hNearbyUnits) {
        if (IsValidUnit(unit) && unit !== bot && GetUnitToUnitDistance(bot, unit) <= minDistance) {
            // dir = botLoc - ally:GetLocation() in Lua
            const dir = sub(botLoc, unit.GetLocation());
            // dir:Normalized() * distance in Lua
            return multiply(dir.Normalized(), minDistance);
        }
    }

    return null;
}

/**
 * Spread the bot apart from the allies.
 * @param bot - The bot to check.
 * @param minDistance - The distance to check.
 * @param hNearbyUnits - The units to check.
 * @returns The direction to spread the bot apart.
 */
export function SpreadBotApartDir_2(bot: Unit, minDistance: number, hNearbyUnits: Unit[]): Vector | null {
    // const cacheKey = "SpreadBotApartDir" + bot.GetPlayerID();
    // const cachedRes = GetCachedVars(cacheKey, 0.1);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }

    const botLoc = bot.GetLocation();

    // We'll accumulate a combined direction vector here.
    // Start it at the zero vector.
    let combinedDir = Vector(0, 0, 0);

    // 1) Check each unit and, if within minDistance, add the direction away from that unit.
    for (const unit of hNearbyUnits) {
        if (IsValidUnit(unit) && unit !== bot) {
            const dist = GetUnitToUnitDistance(bot, unit);
            if (dist <= minDistance) {
                // Direction from 'unit' to 'bot'
                // In Lua: dir = botLoc - unit:GetLocation()
                const dir = sub(botLoc, unit.GetLocation());
                // Accumulate it in combinedDir
                combinedDir = add(combinedDir, dir);
            }
        }
    }

    // 2) Check the length of our summed direction.
    const dirLength = length3D(combinedDir);
    if (dirLength < 1e-5) {
        // Either no units in range or they balanced each other out
        // SetCachedVars(cacheKey, null);
        return null;
    }

    // 3) Normalize and multiply to get a final direction of length minDistance.
    //    i.e., direction * minDistance
    const finalDir = multiply(combinedDir.Normalized(), minDistance);
    // SetCachedVars(cacheKey, finalDir);
    return finalDir;
}

/**
 * Check if the bot is pushing a tower in danger.
 * @param bot - The bot to check.
 * @returns True if the bot is pushing a tower in danger, false otherwise.
 */
export function IsBotPushingTowerInDanger(bot: Unit): boolean {
    const enemyTowerNearby = bot.GetNearbyTowers(1100, true).length >= 1; // want to come a bit closer to the tower and be cautious while seducing enemy to defend.
    if (!enemyTowerNearby) {
        return false;
    }

    const nearbyAllies = bot.GetNearbyHeroes(1600, false, BotMode.None);
    const countAliveEnemies = GetNumOfAliveHeroes(true);

    const nearbyEnemy = GetLastSeenEnemyIdsNearLocation(bot.GetLocation(), 2000);

    if (enemyTowerNearby && nearbyAllies.length < countAliveEnemies && nearbyEnemy.length >= nearbyAllies.length) {
        return true;
    }
    return false;
}

// Check for genuinely uninterruptible spell-cast / channeling animation activities.
// NOTE: ACTIVITY_RUN and ACTIVITY_ATTACK* must NOT be listed here — otherwise a bot walking toward
// a stale destination (e.g. fountain from a 0.4s RETREAT blip or an old lane/farm waypoint) or
// auto-attacking a creep gets locked out of Think() for 10-30+ seconds until it reaches the old goal!
const meaningfulActivities = [
    BotScriptEnums.ACTIVITY_CAST_ABILITY_1, // Bot is casting ability 1
    BotScriptEnums.ACTIVITY_CAST_ABILITY_2, // Bot is casting ability 2
    BotScriptEnums.ACTIVITY_CAST_ABILITY_3, // Bot is casting ability 3
    BotScriptEnums.ACTIVITY_CAST_ABILITY_4, // Bot is casting ability 4
    BotScriptEnums.ACTIVITY_CAST_ABILITY_5, // Bot is casting ability 5
    BotScriptEnums.ACTIVITY_CAST_ABILITY_6, // Bot is casting ability 6
    BotScriptEnums.ACTIVITY_CHANNEL_ABILITY_1, // Bot is channeling ability 1
    BotScriptEnums.ACTIVITY_CHANNEL_ABILITY_2, // Bot is channeling ability 2
    BotScriptEnums.ACTIVITY_CHANNEL_ABILITY_3, // Bot is channeling ability 3
    BotScriptEnums.ACTIVITY_CHANNEL_ABILITY_4, // Bot is channeling ability 4
    BotScriptEnums.ACTIVITY_CHANNEL_ABILITY_5, // Bot is channeling ability 5
    BotScriptEnums.ACTIVITY_CHANNEL_ABILITY_6, // Bot is channeling ability 6
];

/**
 * Checks if the bot is currently thinking meaningful actions that would make
 * re-computing the Think() method unnecessary.
 * @param {Unit} bot - The bot unit to check
 * @param {number} thinkLess - The think less value, 0: fully think, 1 to 10: think less and less frequently.
 * @param {string} type - The type of action to check, "all": check all actions, "farm": check farm actions, etc.
 * @returns {boolean} True if the bot is doing something meaningful, false otherwise
 */
export function IsBotThinkingMeaningfulAction(bot: Unit, thinkLess: number = 1, type: string = "all"): boolean {
    if (thinkLess < 0) {
        thinkLess = 0;
    } else if (thinkLess > 10) {
        thinkLess = 10;
    }
    // Use unique unit handle so Arc Warden Tempest Double and Meepo clones never share cache with main hero
    const cacheKey = "IsBotThinkingMeaningfulAction_" + tostring(bot) + "_" + type;
    const cachedRes = GetCachedVars(cacheKey, 0.11 * thinkLess);
    if (cachedRes !== null) return cachedRes;

    // Check bot's current animation activity for uninterruptible cast/channel actions
    try {
        if (meaningfulActivities.includes(bot.GetAnimActivity())) {
            SetCachedVars(cacheKey, true);
            return true;
        }
    } catch (error) {
        // If GetAnimActivity() fails, continue with other checks
        // This provides graceful fallback for cases where the method might not be available
    }

    // Check if bot has any active orders in the action queue (0-indexed in Dota 2 Bot API)
    const numQueuedActions = bot.NumQueuedActions();
    if (numQueuedActions > 0) {
        for (const index of $range(0, numQueuedActions - 1)) {
            const actionType = bot.GetQueuedActionType(index);
            if (actionType !== BotActionType.None) {
                SetCachedVars(cacheKey, true);
                return true;
            }
        }
    }

    // Check if bot was recently attacking
    // const lastAttackTime = bot.GetLastAttackTime();
    // if (lastAttackTime > 0 && GameTime() - lastAttackTime < 0.3) {
    //     SetCachedVars(cacheKey, true);
    //     return true;
    // }

    // Check if bot has a current target
    // const currentTarget = bot.GetTarget();
    // if (currentTarget && IsValidUnit(currentTarget)) {
    //     SetCachedVars(cacheKey, true);
    //     return true;
    // }

    // if (bot.WasRecentlyDamagedByAnyHero(0.3)) {
    //     SetCachedVars(cacheKey, true);
    //     return true;
    // }

    // If none of the above conditions are met, the bot is not doing anything meaningful.
    // Do not cache `false` so queued ActionQueue_* combos added on the next tick are detected immediately.
    return false;
}
