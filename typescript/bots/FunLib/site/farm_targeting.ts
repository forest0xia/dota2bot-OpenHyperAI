import { BotMode, BotModeDesire, DamageType, Unit } from "bots/ts_libs/dota";
import { HasItem, IsModeTurbo, IsValidCreep } from "bots/FunLib/utils";
import { GetPosition, HasArmorReduction, IsShouldFarmHero, IsSpecialFarmer } from "./neutral_camps";
import { ConsiderIsTimeToFarm } from "./farm_timing";

export const GetNearestCreep = function (creepList: Unit[]): Unit | null {
    if (IsValidCreep(creepList[0])) {
        return creepList[0];
    }
    return null;
};

export const GetMaxHPCreep = function (creepList: Unit[]): Unit | null {
    let maxHP = 0;
    let targetCreep: Unit | null = null;

    for (const creep of creepList) {
        if (!creep.IsNull() && HasArmorReduction(creep)) {
            return creep;
        }

        if (IsValidCreep(creep) && creep.GetHealth() > maxHP) {
            maxHP = creep.GetHealth();
            targetCreep = creep;
        }
    }

    return targetCreep;
};

export const GetMinHPCreep = function (creepList: Unit[]): Unit | null {
    let minHP = 4000;
    let targetCreep: Unit | null = null;

    for (const creep of creepList) {
        if (!creep.IsNull() && HasArmorReduction(creep)) {
            return creep;
        }

        if (IsValidCreep(creep) && creep.GetHealth() < minHP) {
            minHP = creep.GetHealth();
            targetCreep = creep;
        }
    }

    return targetCreep;
};

export const FindFarmNeutralTarget = function (creepList: Unit[]): Unit | null {
    const bot = GetBot();
    const botName = bot.GetUnitName();
    let targetCreep: Unit | null = null;

    if (ConsiderFarmNeutralType[botName] !== undefined) {
        const farmType = ConsiderFarmNeutralType[botName]();
        if (farmType === "nearest") {
            targetCreep = GetNearestCreep(creepList);
        } else if (farmType === "maxHP") {
            targetCreep = GetMaxHPCreep(creepList);
        } else {
            targetCreep = GetMinHPCreep(creepList);
        }
    }

    if (HasItem(bot, "item_bfury") || HasItem(bot, "item_maelstrom") || HasItem(bot, "item_mjollnir") || HasItem(bot, "item_radiance")) {
        targetCreep = GetMaxHPCreep(creepList);
    }

    return targetCreep || GetMinHPCreep(creepList);
};

export const ConsiderFarmNeutralType = {
    npc_dota_hero_templar_assassin: () => "nearest",
    npc_dota_hero_sven: () => "nearest",
    npc_dota_hero_drow_ranger: () => "nearest",
    npc_dota_hero_phantom_lancer: () => "nearest",
    npc_dota_hero_naga_siren: () => "maxHP",
    npc_dota_hero_viper: () => "maxHP",
    npc_dota_hero_huskar: () => "maxHP",
    npc_dota_hero_phantom_assassin: () => {
        const bot = GetBot();
        return HasItem(bot, "item_bfury") ? "nearest" : "minHP";
    },
    npc_dota_hero_medusa: () => {
        const bot = GetBot();
        const farmAbility = bot.GetAbilityByName("medusa_split_shot");
        return farmAbility.IsTrained() ? "maxHP" : "minHP";
    },
    npc_dota_hero_luna: () => {
        const bot = GetBot();
        const farmAbility = bot.GetAbilityByName("luna_moon_glaive");
        return farmAbility.IsTrained() ? "maxHP" : "minHP";
    },
    npc_dota_hero_tidehunter: () => {
        const bot = GetBot();
        const farmAbility = bot.GetAbilityByName("tidehunter_anchor_smash");
        const ultimateAbility = bot.GetAbilityByName("tidehunter_ravage");

        if (farmAbility.IsTrained() && ultimateAbility.IsTrained() && bot.GetMana() > ultimateAbility.GetManaCost() + 200) {
            return "maxHP";
        }

        return "minHP";
    },
    npc_dota_hero_nevermore: () => {
        const bot = GetBot();
        return bot.GetMana() > 200 && bot.GetLevel() >= 13 ? "maxHP" : "minHP";
    },
    npc_dota_hero_dragon_knight: () => {
        return GetBot().GetAttackRange() > 330 ? "maxHP" : "minHP";
    },
} as { [key: string]: () => string };

export const GetFarmLaneTarget = function (creepList: Unit[]): Unit | null {
    const bot = GetBot();
    const botName = bot.GetUnitName();
    let targetCreep: Unit | null = null;

    // Prioritize immediately last-hittable creeps (ranged/siege/flagbearer first) so allied creeps
    // don't steal 30-40% of lane CS while our bot is actively farming a wave!
    const atkRange = bot.GetAttackRange();
    let rawDmg = bot.GetAttackDamage();
    const isRanged = atkRange > 310 || botName === "npc_dota_hero_templar_assassin";
    if (HasItem(bot, "item_bfury")) {
        rawDmg += isRanged ? 4 : 15;
    } else if (HasItem(bot, "item_quelling_blade")) {
        rawDmg += isRanged ? 4 : 8;
    }

    let bestLastHit: Unit | null = null;
    let bestScore = 999999;
    const maxLHRange = atkRange + 360;
    for (const creep of creepList) {
        if (IsValidCreep(creep) && !creep.HasModifier("modifier_fountain_glyph")) {
            const dist = GetUnitToUnitDistance(bot, creep);
            if (dist <= maxLHRange) {
                const actDmg = creep.GetActualIncomingDamage(rawDmg, DamageType.Physical);
                const hp = creep.GetHealth();
                if (actDmg > 0 && hp <= actDmg * 1.15) {
                    const cName = creep.GetUnitName();
                    const valBonus =
                        string.find(cName, "ranged")[0] !== null ||
                        string.find(cName, "siege")[0] !== null ||
                        string.find(cName, "flagbearer")[0] !== null
                            ? 300
                            : 0;
                    const score = hp + dist * 0.25 - valBonus;
                    if (score < bestScore) {
                        bestScore = score;
                        bestLastHit = creep;
                    }
                }
            }
        }
    }
    if (bestLastHit !== null) {
        return bestLastHit;
    }

    const nearbyAllies = bot.GetNearbyLaneCreeps(1000, false);

    if (botName !== "npc_dota_hero_medusa" && nearbyAllies.length > 0) {
        targetCreep = GetNearestCreep(creepList);
    }

    if (botName === "npc_dota_hero_medusa") {
        targetCreep = GetMinHPCreep(creepList);
    }

    return targetCreep || GetMaxHPCreep(creepList);
};

export const IsSuitableFarmMode = function (mode: number): boolean {
    return (
        mode !== BotMode.Rune &&
        mode !== BotMode.Attack &&
        mode !== BotMode.SecretShop &&
        mode !== BotMode.SideShop &&
        mode !== BotMode.DefendAlly &&
        mode !== BotMode.EvasiveManeuvers
    );
};

export const IsModeSuitableToFarm = function (bot: Unit): boolean {
    const mode = bot.GetActiveMode();
    const modeDesire = bot.GetActiveModeDesire();
    const botLevel = bot.GetLevel();
    const pos = GetPosition(bot);
    const pastLaning = DotaTime() >= (IsModeTurbo() ? 5.5 * 60 : 9 * 60);
    const allowFromLaning = pastLaning || (pos === 2 && botLevel >= 5) || (pos <= 2 && botLevel >= 7);
    const isLowDesireDefOrRoam = modeDesire < 0.70;
    const isResidualUtilityMode = modeDesire < 0.50;
    const isModeSuitable =
        IsSuitableFarmMode(mode) ||
        (isResidualUtilityMode && (mode === BotMode.Rune || mode === BotMode.SecretShop || mode === BotMode.SideShop));

    if (!pastLaning && !(pos === 2 && botLevel >= 5) && botLevel <= 7 && (mode === BotMode.PushTowerTop || mode === BotMode.PushTowerMid || mode === BotMode.PushTowerBot || mode === BotMode.Laning)) {
        const enemyAncient = GetAncient(GetOpposingTeam());
        if (GetUnitToUnitDistance(bot, enemyAncient) > 6300) {
            return false;
        }
    }

    const minCoreLevel = pastLaning ? 6 : (pos === 2 ? 5 : 8);
    if (
        IsSpecialFarmer(bot) &&
        botLevel >= minCoreLevel &&
        botLevel <= 30 &&
        isModeSuitable &&
        mode != BotMode.Roshan &&
        (isLowDesireDefOrRoam || mode != BotMode.TeamRoam) &&
        (allowFromLaning || mode != BotMode.Laning) &&
        (isResidualUtilityMode || mode != BotMode.Ward)
    ) {
        return true;
    }

    if (
        isModeSuitable &&
        (isResidualUtilityMode || mode !== BotMode.Ward) && // BOT_MODE_WARD
        (allowFromLaning || mode !== BotMode.Laning) && // Allow smooth Laning -> Farm handoff at 9-10m!
        (isLowDesireDefOrRoam || (mode !== BotMode.DefendTowerTop && mode !== BotMode.DefendTowerMid && mode !== BotMode.DefendTowerBot)) &&
        (isResidualUtilityMode || mode !== BotMode.Assemble) && // BOT_MODE_ASSEMBLE
        (isLowDesireDefOrRoam || mode !== BotMode.TeamRoam) && // BOT_MODE_TEAM_ROAM
        mode !== BotMode.Roshan && // BOT_MODE_ROSHAN
        botLevel >= (pos <= 3 ? minCoreLevel : 7)
    ) {
        return true;
    }

    return false;
};

export const IsTimeToFarm = function (bot: Unit): boolean {
    if (DotaTime() < 5 * 60 || DotaTime() > 90 * 60) {
        return false;
    }
    if (GetPosition(bot) >= 4 && (bot.GetLevel() < 12 || DotaTime() < (IsModeTurbo() ? 12 * 60 : 22 * 60))) {
        return false;
    }

    const botName = bot.GetUnitName();

    // 防止单独无用的推进
    if (bot.GetActiveMode() === BotMode.PushTowerTop || bot.GetActiveMode() === BotMode.PushTowerMid || bot.GetActiveMode() === BotMode.PushTowerBot) {
        const enemyAncient = GetAncient(GetOpposingTeam());
        const allyList = bot.GetNearbyHeroes(1400, false, BotMode.None);
        const enemyAncientDistance = GetUnitToUnitDistance(bot, enemyAncient);
        if (enemyAncientDistance < 2800 && enemyAncientDistance > 1400 && bot.GetActiveModeDesire() < BotModeDesire.High && allyList.length <= 1) {
            return true;
        }

        if (IsShouldFarmHero(bot)) {
            if (bot.GetActiveModeDesire() < BotModeDesire.Moderate && enemyAncientDistance > 1600 && enemyAncientDistance < 5600 && allyList.length <= 1) {
                return true;
            }
        }
    }

    let considerResult = false;

    const considerFarmForBot = ConsiderIsTimeToFarm[botName];
    if (considerFarmForBot !== undefined) {
        considerResult = considerFarmForBot();
    }

    // default base line farm logic.
    if (!considerResult && GetPosition(bot) <= 3) {
        const botNetWorth = bot.GetNetWorth();
        const botLvl = bot.GetLevel();
        if (botLvl < 10 && botNetWorth < 5000) considerResult = true;
        else if (botLvl < 15 && botNetWorth < 10000) considerResult = true;
        else if (botLvl < 20 && botNetWorth < 16000) considerResult = true;
        else if (botLvl < 25 && botNetWorth < 21000) considerResult = true;
    }

    return considerResult;
};
