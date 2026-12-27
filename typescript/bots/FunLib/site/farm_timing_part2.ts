import { HasItem } from "bots/FunLib/utils";
import { GetAroundAllyCount } from "./neutral_camps";

export const farmTimingPart2: { [key: string]: () => boolean } = {};

// Viper
farmTimingPart2["npc_dota_hero_viper"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() >= 10 && !HasItem(bot, "item_mjollnir") && botNetWorth < 20000) {
        const botKills = GetHeroKills(bot.GetPlayerID());
        const botDeaths = GetHeroDeaths(bot.GetPlayerID());
        const allyCount = GetAroundAllyCount(bot, 1300);
        if (botKills - 4 <= botDeaths && botDeaths > 2 && allyCount < 3) {
            return true;
        }

        if (bot.GetMana() > 650 && bot.GetCurrentVisionRange() < 1000 && allyCount <= 1) {
            return true;
        }
    }

    return false;
};

// Earthshaker
farmTimingPart2["npc_dota_hero_earthshaker"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blink") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_ultimate_scepter") && botNetWorth < 16000) {
        return true;
    }

    return false;
};

// Tiny
farmTimingPart2["npc_dota_hero_tiny"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (DotaTime() > 10 * 60 && (bot.GetLevel() < 25 || botNetWorth < 22000)) {
        return true;
    }

    if (!HasItem(bot, "item_echo_sabre") && botNetWorth < 12000) {
        return true;
    }

    if (!HasItem(bot, "item_silver_edge") && botNetWorth < 18000) {
        return true;
    }

    return false;
};

// Beastmaster
farmTimingPart2["npc_dota_hero_beastmaster"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_ristuls_devotion") && !HasItem(bot, "item_helm_of_the_dominator") && botNetWorth < 14000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 18000) {
        return true;
    }

    return false;
};

// Clockwerk
farmTimingPart2["npc_dota_hero_rattletrap"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blade_mail") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_aghanims_shard") && botNetWorth < 12000) {
        return true;
    }

    return false;
};

// Alchemist
farmTimingPart2["npc_dota_hero_alchemist"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() < 25 || botNetWorth < 35000) {
        return true;
    }

    return false;
};

// Brewmaster
farmTimingPart2["npc_dota_hero_brewmaster"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blink") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_ultimate_scepter") && botNetWorth < 16000) {
        return true;
    }

    return false;
};

// Treant Protector
farmTimingPart2["npc_dota_hero_treant"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_meteor_hammer") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_blink") && botNetWorth < 12000) {
        return true;
    }

    return false;
};

// Io
farmTimingPart2["npc_dota_hero_wisp"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_mekansm") && botNetWorth < 6000) {
        return true;
    }

    if (!HasItem(bot, "item_guardian_greaves") && botNetWorth < 10000) {
        return true;
    }

    return false;
};

// Centaur Warrunner
farmTimingPart2["npc_dota_hero_centaur"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blink") && botNetWorth < 8000) {
        return true;
    }

    // item_hood_of_defiance removed from game in 7.41
    if (!HasItem(bot, "item_pipe") && botNetWorth < 14000) {
        return true;
    }

    return false;
};

// Timbersaw
farmTimingPart2["npc_dota_hero_shredder"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_bloodstone") && botNetWorth < 14000) {
        return true;
    }

    if (!HasItem(bot, "item_lotus_orb") && botNetWorth < 18000) {
        return true;
    }

    return false;
};

// Tusk
farmTimingPart2["npc_dota_hero_tusk"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blink") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_desolator") && botNetWorth < 14000) {
        return true;
    }

    return false;
};

// Elder Titan
farmTimingPart2["npc_dota_hero_elder_titan"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_spirit_vessel") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_blink") && botNetWorth < 12000) {
        return true;
    }

    return false;
};

// Earth Spirit
farmTimingPart2["npc_dota_hero_earth_spirit"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_spirit_vessel") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_blink") && botNetWorth < 12000) {
        return true;
    }

    return false;
};

// Phoenix
farmTimingPart2["npc_dota_hero_phoenix"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_mekansm") && botNetWorth < 6000) {
        return true;
    }

    if (!HasItem(bot, "item_shivas_guard") && botNetWorth < 14000) {
        return true;
    }

    return false;
};

// Mars
farmTimingPart2["npc_dota_hero_mars"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blink") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 14000) {
        return true;
    }

    return false;
};

// Underlord
farmTimingPart2["npc_dota_hero_abyssal_underlord"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_pipe") && botNetWorth < 10000) {
        return true;
    }

    if (!HasItem(bot, "item_guardian_greaves") && botNetWorth < 14000) {
        return true;
    }

    return false;
};

// Snapfire
farmTimingPart2["npc_dota_hero_snapfire"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_aether_lens") && botNetWorth < 6000) {
        return true;
    }

    if (!HasItem(bot, "item_solar_crest") && botNetWorth < 10000) {
        return true;
    }

    return false;
};

// Dawnbreaker
farmTimingPart2["npc_dota_hero_dawnbreaker"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_echo_sabre") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_desolator") && botNetWorth < 14000) {
        return true;
    }

    return false;
};

// Primal Beast
farmTimingPart2["npc_dota_hero_primal_beast"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_vanguard") && botNetWorth < 6000) {
        return true;
    }

    if (!HasItem(bot, "item_blink") && botNetWorth < 10000) {
        return true;
    }

    return false;
};

// Marci
farmTimingPart2["npc_dota_hero_marci"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_armlet") && botNetWorth < 6000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 14000) {
        return true;
    }

    return false;
};
