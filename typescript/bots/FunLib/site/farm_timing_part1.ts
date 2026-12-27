import { HasItem } from "bots/FunLib/utils";
import { GetAroundAllyCount, GetPosition } from "./neutral_camps";

export const farmTimingPart1: { [key: string]: () => boolean } = {};

// Antimage
farmTimingPart1["npc_dota_hero_antimage"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();
    const currentTime = DotaTime();

    if (currentTime > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 23000)) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 18000) {
        return true;
    }

    if (!HasItem(bot, "item_satanic") && botNetWorth < 28000) {
        if (GetAroundAllyCount(bot, 1200) <= 2) {
            return true;
        }
    }

    return false;
};

// Arc Warden
farmTimingPart1["npc_dota_hero_arc_warden"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 15 * 60 && (bot.GetLevel() < 25 || botNetWorth < 22000)) {
        return true;
    }

    if (HasItem(bot, "item_gloves") && !HasItem(bot, "item_hand_of_midas") && bot.GetGold() > 800) {
        return true;
    }

    if (HasItem(bot, "item_yasha") && !HasItem(bot, "item_manta") && bot.GetGold() > 1000) {
        return true;
    }

    if (HasItem(bot, "item_hand_of_midas") && GetAroundAllyCount(bot, 1200) <= 3 && botNetWorth <= 26000) {
        return true;
    }

    return false;
};

// Axe
farmTimingPart1["npc_dota_hero_axe"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 7 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_echo_sabre") && botNetWorth < 12000) {
        return true;
    }

    if (!HasItem(bot, "item_heart") && botNetWorth < 21000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Bloodseeker
farmTimingPart1["npc_dota_hero_bloodseeker"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 22000)) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 16000) {
        return true;
    }

    if (!HasItem(bot, "item_abyssal_blade") && botNetWorth < 26000) {
        if (GetAroundAllyCount(bot, 1200) <= 1) {
            return true;
        }
    }

    return false;
};

// Bristleback
farmTimingPart1["npc_dota_hero_bristleback"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    const botKills = GetHeroKills(bot.GetPlayerID());
    const botDeaths = GetHeroDeaths(bot.GetPlayerID());
    const allyCount = GetAroundAllyCount(bot, 1200);

    if (botKills >= botDeaths + 4 && botDeaths <= 3) {
        return false;
    }

    if (bot.GetLevel() >= 10 && allyCount <= 2 && botNetWorth < 15000) {
        return true;
    }

    if (bot.GetLevel() >= 20 && allyCount <= 1 && botNetWorth < 21000) {
        return true;
    }

    return false;
};

// Chaos Knight
farmTimingPart1["npc_dota_hero_chaos_knight"] = function () {
    return farmTimingPart1["npc_dota_hero_bristleback"]();
};

// Clinkz
farmTimingPart1["npc_dota_hero_clinkz"] = function () {
    return farmTimingPart1["npc_dota_hero_templar_assassin"]();
};

// Dragon Knight
farmTimingPart1["npc_dota_hero_dragon_knight"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_assault") && botNetWorth < 22000) {
        const allyCount = GetAroundAllyCount(bot, 1200);
        if (bot.GetAttackRange() > 300 && allyCount <= 2) {
            return true;
        }

        if (bot.GetMana() > 450 && bot.GetCurrentVisionRange() < 1000 && allyCount < 2) {
            return true;
        }
    }

    return false;
};

// Drow Ranger
farmTimingPart1["npc_dota_hero_drow_ranger"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() >= 6 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (HasItem(bot, "item_mask_of_madness") && botNetWorth < 9999) {
        return true;
    }

    if (HasItem(bot, "item_blade_of_alacrity") && !HasItem(bot, "item_ultimate_scepter")) {
        return true;
    }

    if (HasItem(bot, "item_shadow_amulet") && !HasItem(bot, "item_invis_sword") && bot.GetGold() > 400) {
        return true;
    }

    if (HasItem(bot, "item_yasha") && !HasItem(bot, "item_manta") && bot.GetGold() > 1000) {
        return true;
    }

    if (HasItem(bot, "item_ultimate_scepter") && botNetWorth < 23000) {
        if (GetAroundAllyCount(bot, 1100) <= 2) {
            return true;
        }
    }

    return false;
};

// Huskar
farmTimingPart1["npc_dota_hero_huskar"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_hurricane_pike") && botNetWorth < 18000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 26000) {
        if (GetAroundAllyCount(bot, 1100) < 2) {
            return true;
        }
    }

    if (bot.GetLevel() > 20 && botNetWorth < 23333) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Juggernaut
farmTimingPart1["npc_dota_hero_juggernaut"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 20000) {
        if (GetAroundAllyCount(bot, 1100) <= 2) {
            return true;
        }
    }

    if (!HasItem(bot, "item_satanic") && botNetWorth < 24000) {
        if (GetAroundAllyCount(bot, 1000) <= 1) {
            return true;
        }
    }

    return false;
};

// Kunkka
farmTimingPart1["npc_dota_hero_kunkka"] = function () {
    return farmTimingPart1["npc_dota_hero_bristleback"]();
};

// Luna
farmTimingPart1["npc_dota_hero_luna"] = function () {
    return farmTimingPart1["npc_dota_hero_huskar"]();
};

// Mirana
farmTimingPart1["npc_dota_hero_mirana"] = function () {
    return farmTimingPart1["npc_dota_hero_templar_assassin"]();
};

// Medusa
farmTimingPart1["npc_dota_hero_medusa"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 16000) {
        return true;
    }

    if (!HasItem(bot, "item_satanic") && botNetWorth < 28000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Shadow Fiend
farmTimingPart1["npc_dota_hero_nevermore"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 22000)) {
        return true;
    }

    if (!HasItem(bot, "item_skadi") && botNetWorth < 16000) {
        return true;
    }

    if (!HasItem(bot, "item_sphere") && botNetWorth < 28000) {
        if (GetAroundAllyCount(bot, 1100) <= 2) {
            return true;
        }
    }

    return false;
};

// Omniknight
farmTimingPart1["npc_dota_hero_omniknight"] = function () {
    return farmTimingPart1["npc_dota_hero_bristleback"]();
};

// Ogre Magi
farmTimingPart1["npc_dota_hero_ogre_magi"] = function () {
    return farmTimingPart1["npc_dota_hero_bristleback"]();
};

// Phantom Assassin
farmTimingPart1["npc_dota_hero_phantom_assassin"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_desolator") && botNetWorth < 16000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 24000) {
        if (GetAroundAllyCount(bot, 1000) <= 2) {
            return true;
        }
    }

    if (!HasItem(bot, "item_satanic") && botNetWorth < 26000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Phantom Lancer
farmTimingPart1["npc_dota_hero_phantom_lancer"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 23000)) {
        return true;
    }

    if (!HasItem(bot, "item_skadi") && botNetWorth < 18000) {
        return true;
    }

    if (!HasItem(bot, "item_sphere") && botNetWorth < 22000) {
        if (GetAroundAllyCount(bot, 1300) <= 3) {
            return true;
        }
    }

    if (!HasItem(bot, "item_heart") && botNetWorth < 26000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Naga Siren
farmTimingPart1["npc_dota_hero_naga_siren"] = function () {
    const bot = GetBot();
    if (GetPosition(bot) >= 4 || bot.GetLevel() < 5) {
        return false;
    }
    return farmTimingPart1["npc_dota_hero_phantom_lancer"]();
};

// Razor
farmTimingPart1["npc_dota_hero_razor"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 7 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 15000) {
        return true;
    }

    if (!HasItem(bot, "item_satanic") && botNetWorth < 25000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Sand King
farmTimingPart1["npc_dota_hero_sand_king"] = function () {
    return farmTimingPart1["npc_dota_hero_bristleback"]();
};

// Slardar
farmTimingPart1["npc_dota_hero_slardar"] = function () {
    return farmTimingPart1["npc_dota_hero_bristleback"]();
};

// Legion Commander
farmTimingPart1["npc_dota_hero_legion_commander"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 7 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_echo_sabre") && botNetWorth < 12000) {
        return true;
    }

    if (!HasItem(bot, "item_heart") && botNetWorth < 21000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Slark
farmTimingPart1["npc_dota_hero_slark"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_invis_sword") && botNetWorth < 18000) {
        return true;
    }

    if (!HasItem(bot, "item_silver_edge") && botNetWorth < 21000) {
        if (GetAroundAllyCount(bot, 1100) <= 2) {
            return true;
        }
    }

    if (!HasItem(bot, "item_abyssal_blade") && botNetWorth < 25000) {
        if (GetAroundAllyCount(bot, 1300) <= 1) {
            return true;
        }
    }

    return false;
};

// Wraith King
farmTimingPart1["npc_dota_hero_skeleton_king"] = function () {
    return farmTimingPart1["npc_dota_hero_bristleback"]();
};

// Sven
farmTimingPart1["npc_dota_hero_sven"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar")) {
        return true;
    }

    if (!HasItem(bot, "item_satanic") && botNetWorth < 22000) {
        if (GetAroundAllyCount(bot, 1000) <= 2) {
            return true;
        }
    }

    if (!HasItem(bot, "item_greater_crit") && botNetWorth < 26000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Sniper
farmTimingPart1["npc_dota_hero_sniper"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() >= 10 && !HasItem(bot, "item_monkey_king_bar") && botNetWorth < 22000) {
        const botKills = GetHeroKills(bot.GetPlayerID());
        const botDeaths = GetHeroDeaths(bot.GetPlayerID());
        if (botKills - 3 <= botDeaths && botDeaths > 2 && GetAroundAllyCount(bot, 1200) <= 2) {
            return true;
        }
    }

    return false;
};

// Templar Assassin
farmTimingPart1["npc_dota_hero_templar_assassin"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 9 * 60 && (bot.GetLevel() < 25 || botNetWorth < 20000)) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 16000) {
        return true;
    }

    if (!HasItem(bot, "item_hurricane_pike") && botNetWorth < 20000) {
        if (GetAroundAllyCount(bot, 1300) <= 3) {
            return true;
        }
    }

    if (!HasItem(bot, "item_satanic") && botNetWorth < 26000) {
        if (GetAroundAllyCount(bot, 1100) <= 1) {
            return true;
        }
    }

    return false;
};

// Tidehunter
farmTimingPart1["npc_dota_hero_tidehunter"] = function () {
    return farmTimingPart1["npc_dota_hero_sven"]();
};
