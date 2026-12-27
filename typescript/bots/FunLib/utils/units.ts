import { Ability, BotActionType, Item, Team, Unit, UnitType, Vector } from "bots/ts_libs/dota";
import { ImportantItems, ImportantSpells, LoneDruid } from "./constants";
import { GetLocationToLocationDistance } from "./collections";

/**
 * Check if the target is a valid unit. can be hero, creep, or building.
 * @param target - The unit to check.
 * @returns True if the target is a valid unit, false otherwise.
 */
export function IsValidUnit(target: Unit | null): boolean {
    if (target === null) {
        return false;
    }
    return !target.IsNull() && target.CanBeSeen() && target.IsAlive() && !target.IsInvulnerable();
}

/**
 * Check if the target is a valid hero.
 * @param target - The unit to check.
 * @returns True if the target is a valid hero, false otherwise.
 */
export function IsValidHero(target: Unit | null): boolean {
    if (target === null) {
        return false;
    }
    return IsValidUnit(target) && target.IsHero();
}

/**
 * Check if the target is a valid creep.
 * @param target - The unit to check.
 * @returns True if the target is a valid creep, false otherwise.
 */
export function IsValidCreep(target: Unit | null): boolean {
    if (target === null) {
        return false;
    }
    return IsValidUnit(target) && target.GetHealth() < 5000 && !target.IsHero() && (GetBot().GetLevel() > 9 || !target.IsAncientCreep());
}

/**
 * Check if the target is a valid building.
 * @param target - The unit to check.
 * @returns True if the target is a valid building, false otherwise.
 */
export function IsValidBuilding(target: Unit | null): boolean {
    if (target === null) {
        return false;
    }
    return IsValidUnit(target) && target.IsBuilding();
}

/**
 * Check if the bot has the item in its inventory.
 * @param bot - The bot to check.
 * @param itemName - The name of the item to check.
 * @returns True if the bot has the item, false otherwise.
 */
export function HasItem(bot: Unit, itemName: string): boolean {
    const slot = bot.FindItemSlot(itemName);
    return slot >= 0 && slot <= 8;
}

/**
 * Find an ally with the given name.
 * @param name - The name of the ally to find.
 * @returns The ally if found, null otherwise.
 */
export function FindAllyWithName(name: string): Unit | null {
    for (const ally of GetUnitList(UnitType.AlliedHeroes)) {
        if (IsValidHero(ally) && string.find(ally.GetUnitName(), name)) {
            return ally;
        }
    }
    return null;
}

export function NumActionTypeInQueue(bot: Unit, searchedActionType: BotActionType) {
    let count: number = 0;
    for (const index of $range(1, bot.NumQueuedActions())) {
        const actionType = bot.GetQueuedActionType(index);
        if (actionType === searchedActionType) {
            count++;
        }
    }
    return count;
}

const humanCountCache: { [key in Team]: [number, number] } = {};

export function NumHumanBotPlayersInTeam(team: Team): LuaMultiReturn<[number, number]> {
    if (!(team in humanCountCache)) {
        let humans = 0;
        let bots = 0;

        for (let playerdId of GetTeamPlayers(team)) {
            if (IsPlayerBot(playerdId)) {
                bots += 1;
            } else {
                humans += 1;
            }
        }
        humanCountCache[team] = [humans, bots];
    }
    return $multi(humanCountCache[team][0], humanCountCache[team][1]);
}

export function GetNearbyAllyAverageHpPercent(bot: Unit, radius: number): number {
    let sum = 0,
        cnt = 0;
    for (const playerId of GetTeamPlayers(bot.GetTeam())) {
        const ally = GetTeamMember(playerId);
        if (ally && ally.IsAlive() && GetUnitToUnitDistance(ally, bot) <= radius) {
            sum += ally.GetHealth() / ally.GetMaxHealth();
            cnt++;
        }
    }
    return cnt != null ? sum / cnt : 0;
}

export function IsWithoutSpellShield(npcEnemy: Unit): boolean {
    return (
        !npcEnemy.HasModifier("modifier_item_sphere_target") &&
        !npcEnemy.HasModifier("modifier_antimage_spell_shield") &&
        !npcEnemy.HasModifier("modifier_item_lotus_orb_active")
    );
}

export function CountBackpackEmptySpace(bot: Unit) {
    let count = 3;
    for (const slot of [6, 7, 8]) {
        if (bot.GetItemInSlot(slot) !== null) {
            count--;
        }
    }
    return count;
}

export function AbilityBehaviorHasFlag(behavior: number, flag: number): boolean {
    // @ts-ignore
    return bit.band(behavior, flag) == flag;
}

export function RecentlyTookDamage(bot: Unit, delta: number): boolean {
    return bot.WasRecentlyDamagedByAnyHero(delta) || bot.WasRecentlyDamagedByTower(delta) || bot.WasRecentlyDamagedByCreep(delta);
}

export function IsUnitWithName(unit: Unit, name: string): boolean {
    const result = string.find(unit.GetUnitName(), name);
    return result !== null;
}

export function IsBear(unit: Unit) {
    return IsUnitWithName(unit, "lone_druid_bear");
}

export function TimeNeedToHealHP(bot: Unit): number {
    const r = bot.GetHealthRegen();
    return r > 0 ? (bot.GetMaxHealth() - bot.GetHealth()) / r : Infinity;
}

export function TimeNeedToHealMP(bot: Unit): number {
    const r = bot.GetManaRegen();
    return r > 0 ? (bot.GetMaxMana() - bot.GetMana()) / r : Infinity;
}

export function HasAnyEffect(unit: Unit, ...effects: string[]) {
    return effects.some(effect => unit.HasModifier(effect));
}

export function IsModeTurbo(): boolean {
    if (GetGameMode && GetGameMode() === 23) {
        return true;
    }
    for (const u of GetUnitList(UnitType.Allies)) {
        if (u && u.GetUnitName() === "npc_dota_courier" && u.GetCurrentMovementSpeed() === 1100) {
            return true;
        }
    }
    return false;
}

export function GetLoneDruid(bot: Unit): any {
    let res = LoneDruid[bot.GetPlayerID()];
    if (res == null) {
        LoneDruid[bot.GetPlayerID()] = {};
        res = LoneDruid[bot.GetPlayerID()];
    }
    return res;
}

// @ts-ignore
let IsHumanPlayerInTeamCache: { [key: number]: boolean } = {
    [Team.Radiant]: null,
    [Team.Dire]: null,
};

export function IsHumanPlayerInAnyTeam(): boolean {
    return IsHumanPlayerInTeam(Team.Radiant) || IsHumanPlayerInTeam(Team.Dire);
}

export function IsHumanPlayerInTeam(team: Team): boolean {
    if (IsHumanPlayerInTeamCache[team] !== null) {
        return IsHumanPlayerInTeamCache[team];
    }

    for (let playerdId of GetTeamPlayers(team)) {
        if (!IsPlayerBot(playerdId)) {
            IsHumanPlayerInTeamCache[team] = true;
            return true;
        }
    }
    IsHumanPlayerInTeamCache[team] = false;
    return false;
}

/**
 * Get the enemy hero by player id.
 * @param id - The player id to check.
 * @returns The enemy hero if found, null otherwise.
 */
export function GetEnemyHeroByPlayerId(id: number): Unit | null {
    for (const hero of GetUnitList(UnitType.EnemyHeroes)) {
        if (IsValidHero(hero) && hero.GetPlayerID() == id) {
            return hero;
        }
    }
    return null;
}

/**
 * Check if the unit is truely invisible.
 * @param unit - The unit to check.
 * @returns True if the unit is truely invisible, false otherwise.
 */
export function IsTruelyInvisible(unit: Unit): boolean {
    return unit.IsInvisible() && !unit.HasModifier("modifier_item_dustofappearance") && !RecentlyTookDamage(unit, 1.5); // use 1.5s because invisibility may have delayed effect.
}

/**
 * Check if the unit has a modifier containing a specific name.
 * @param unit - The unit to check.
 * @param name - The name to check.
 * @returns True if the unit has a modifier containing the name, false otherwise.
 */
export function HasModifierContainsName(unit: Unit, name: string): boolean {
    if (!IsValidUnit(unit)) {
        return false;
    }
    const modifierCount = unit.NumModifiers();
    for (let i = 0; i < modifierCount; i++) {
        const modifierName = unit.GetModifierName(i);
        if (modifierName.indexOf(name) > -1) {
            return true;
        }
    }
    return false;
}

/**
 * Get the number of alive heroes.
 * @param bEnemy - Whether to count enemy heroes.
 * @returns The number of alive heroes.
 */
export function GetNumOfAliveHeroes(bEnemy: boolean): number {
    let count = 0;
    let nTeam = GetTeam();
    if (bEnemy) {
        nTeam = GetOpposingTeam();
    }
    for (let playerdId of GetTeamPlayers(nTeam)) {
        if (IsHeroAlive(playerdId)) {
            count += 1;
        }
    }

    // print(`count alive hero for enemy: ${bEnemy} is ${count}`);
    return count;
}

/**
 * Count the missing enemy heroes.
 * @returns The number of missing enemy heroes.
 */
export function CountMissingEnemyHeroes(): number {
    // const cacheKey = "CountMissingEnemyHeroes" + GetTeam();
    // const cachedRes = GetCachedVars(cacheKey, 0.5);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }

    let count = 0;
    for (let playerdId of GetTeamPlayers(GetOpposingTeam())) {
        if (IsHeroAlive(playerdId)) {
            const lastSeenInfo = GetHeroLastSeenInfo(playerdId);
            if (lastSeenInfo !== null && lastSeenInfo[0] !== null) {
                const firstInfo = lastSeenInfo[0];
                if (firstInfo.time_since_seen >= 2.5) {
                    count += 1;
                    continue;
                }
                // const enemyHero = GetEnemyHeroByPlayerId(playerdId);
                // if (
                //     enemyHero &&
                //     enemyHero.HasModifier("modifier_teleporting")
                // ) {
                //     count += 1;
                // }
            }
        }
    }
    // print(`count missing alive hero for enemy: ${count}`);
    // SetCachedVars(cacheKey, count);
    return count;
}

/**
 * Find an ally with at least a certain distance away from a bot.
 * @param bot - The bot to check.
 * @param nDistance - The minimum distance to check.
 * @returns The ally if found, null otherwise.
 */
export function FindAllyWithAtLeastDistanceAway(bot: Unit, nDistance: number) {
    if (bot.GetTeam() !== GetTeam()) {
        print("[ERROR] Wrong usage of the method");
        return null;
    }

    for (const playerId of GetTeamPlayers(GetTeam())) {
        const teamMember = GetTeamMember(playerId);
        if (teamMember !== null && teamMember.IsAlive() && GetUnitToUnitDistance(teamMember, bot) >= nDistance) {
            return teamMember;
        }
    }
    return null;
}

/**
 * Get the last seen enemy ids near a location.
 * @param vLoc - The location to check.
 * @param nDistance - The distance to check.
 * @returns An array of enemy ids.
 */
export function GetLastSeenEnemyIdsNearLocation(vLoc: Vector, nDistance: number): number[] {
    let enemies = [];
    for (let playerdId of GetTeamPlayers(GetOpposingTeam())) {
        if (IsHeroAlive(playerdId)) {
            const lastSeenInfo = GetHeroLastSeenInfo(playerdId);
            if (lastSeenInfo !== null && lastSeenInfo[0] !== null) {
                const firstInfo = lastSeenInfo[0];
                if (GetLocationToLocationDistance(firstInfo.location, vLoc) <= nDistance && firstInfo.time_since_seen <= 3) {
                    enemies.push(playerdId);
                }
            }
        }
    }

    enemies = enemies.concat(GetEnemyIdsInTpToLocation(vLoc, nDistance));

    return enemies;
}

/**
 * Get the enemy ids in teleport to a location.
 * @param vLoc - The location to check.
 * @param nDistance - The distance to check.
 * @returns An array of enemy ids.
 */
export function GetEnemyIdsInTpToLocation(vLoc: Vector, nDistance: number): number[] {
    const enemies = [];
    for (let tp of GetIncomingTeleports()) {
        if (tp !== null && GetLocationToLocationDistance(vLoc, tp.location) <= nDistance && !IsTeamPlayer(tp.playerid)) {
            enemies.push(tp.playerid);
        }
    }
    return enemies;
}

/**
 * Get the ally ids in teleport to a location.
 * @param vLoc - The location to check.
 * @param nDistance - The distance to check.
 * @returns An array of ally ids.
 */
export function GetAllyIdsInTpToLocation(vLoc: Vector, nDistance: number): number[] {
    const allies = [];
    for (let tp of GetIncomingTeleports()) {
        if (tp !== null && GetLocationToLocationDistance(vLoc, tp.location) <= nDistance && IsTeamPlayer(tp.playerid)) {
            allies.push(tp.playerid);
        }
    }
    return allies;
}

/**
 * Check if the ability is valid.
 * @param ability - The ability to check.
 * @returns True if the ability is valid, false otherwise.
 */
export function IsValidAbility(ability: Ability): boolean {
    if (ability === null || ability.IsNull() || ability.GetName() === "" || ability.IsHidden() || !ability.IsTrained() || !ability.IsActivated()) {
        return false;
    }
    return true;
}

/**
 * Check if the bot has a critical spell with a cooldown greater than nDuration.
 * @param bot - The bot to check.
 * @param nDuration - The duration to check against.
 * @returns True if the bot has a critical spell with a cooldown greater than nDuration, false otherwise.
 */
export function HasCriticalSpellWithCooldown(bot: Unit, nDuration: number): boolean {
    // const cacheKey = "HasCriticalSpellWithCooldown" + bot.GetPlayerID() + nDuration;
    // const cachedRes = GetCachedVars(cacheKey, 2);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }
    const heroName = bot.GetUnitName();
    if (heroName in ImportantSpells) {
        const ability = bot.GetAbilityByName(ImportantSpells[heroName][0]);
        if (IsValidAbility(ability) && ability.GetCooldownTimeRemaining() > nDuration) {
            // SetCachedVars(cacheKey, true);
            return true;
        }
    }
    // SetCachedVars(cacheKey, false);
    return false;
}

/**
 * Get an item from the bot's active inventory.
 * @param bot - The bot to check.
 * @param itemName - The name of the item to get.
 * @returns The item if found, null otherwise.
 */
export function GetItem(bot: Unit, itemName: string): Item | null {
    return GetItemFromCountedInventory(bot, itemName, 6);
}

/**
 * Get an item from the bot's full inventory.
 * @param bot - The bot to check.
 * @param itemName - The name of the item to get.
 * @returns The item if found, null otherwise.
 */
export function GetItemFromFullInventory(bot: Unit, itemName: string): Item | null {
    return GetItemFromCountedInventory(bot, itemName, 16);
}

/**
 * Get an item from the bot's inventory with a specific total slots count.
 * @param bot - The bot to check.
 * @param itemName - The name of the item to get.
 * @param count - The number of slots in inventory to check.
 * @returns The item if found, null otherwise.
 */
export function GetItemFromCountedInventory(bot: Unit, itemName: string, count: number): Item | null {
    // const cacheKey = "GetItemFromCountedInventory" + bot.GetPlayerID() + itemName + count;
    // const cachedRes = GetCachedVars(cacheKey, 2);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }
    for (let i = 0; i < count; i++) {
        const item = bot.GetItemInSlot(i);

        if (item && item.GetName() === itemName) {
            // SetCachedVars(cacheKey, item);
            return item;
        }
    }
    // SetCachedVars(cacheKey, null);
    return null;
}

/**
 * Check if the team has a member with a critical spell in cooldown when the bot walks & arrives to the location.
 * @param targetLoc - The location to check.
 * @returns True if the team has a member with a critical spell in cooldown, false otherwise.
 */
export function HasTeamMemberWithCriticalSpellInCooldown(targetLoc: Vector): boolean {
    // const cacheKey = "HasTeamMemberWithCriticalSpellInCooldown" + GetTeam();
    // const cachedRes = GetCachedVars(cacheKey, 2);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }
    for (const playerId of GetTeamPlayers(GetTeam())) {
        const teamMember = GetTeamMember(playerId);
        if (teamMember !== null && teamMember.IsAlive()) {
            const nDuration = GetUnitToLocationDistance(teamMember, targetLoc) / teamMember.GetCurrentMovementSpeed();
            if (HasCriticalSpellWithCooldown(teamMember, nDuration)) {
                // SetCachedVars(cacheKey, true);
                // print("HasTeamMemberWithCriticalSpellInCooldown: " + tostring(teamMember.GetUnitName()) + " " + tostring(nDuration));
                return true;
            }
        }
    }
    // SetCachedVars(cacheKey, false);
    return false;
}

/**
 * Check if the team has a member with a critical item in cooldown when the bot walks & arrives to the location.
 * @param targetLoc - The location to check.
 * @returns True if the team has a member with a critical item in cooldown, false otherwise.
 */
export function HasTeamMemberWithCriticalItemInCooldown(targetLoc: Vector): boolean {
    // const cacheKey = "HasTeamMemberWithCriticalItemInCooldown" + GetTeam();
    // const cachedRes = GetCachedVars(cacheKey, 2);
    // if (cachedRes !== null) {
    //     return cachedRes;
    // }
    for (const playerId of GetTeamPlayers(GetTeam())) {
        const teamMember = GetTeamMember(playerId);
        if (teamMember !== null && teamMember.IsAlive()) {
            const nDuration = GetUnitToLocationDistance(teamMember, targetLoc) / teamMember.GetCurrentMovementSpeed();
            for (const itemName of ImportantItems) {
                const item = GetItem(teamMember, itemName);
                if (item && item.GetCooldownTimeRemaining() > nDuration) {
                    // SetCachedVars(cacheKey, true);
                    return true;
                }
            }
        }
    }
    // SetCachedVars(cacheKey, false);
    return false;
}
