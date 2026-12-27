import { HasItem } from "bots/FunLib/utils";
import { GetPosition } from "./neutral_camps";

export const farmTimingPart3: { [key: string]: () => boolean } = {};

// Bounty Hunter
farmTimingPart3["npc_dota_hero_bounty_hunter"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_spirit_vessel") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_guardian_greaves") && botNetWorth < 12000) {
        return true;
    }

    return false;
};

// Broodmother
farmTimingPart3["npc_dota_hero_broodmother"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() < 25 || botNetWorth < 25000) {
        return true;
    }

    return false;
};

// Ember Spirit
farmTimingPart3["npc_dota_hero_ember_spirit"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_maelstrom") && botNetWorth < 12000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 18000) {
        return true;
    }

    if (botNetWorth < 25000) {
        return true;
    }

    return false;
};

// Faceless Void
farmTimingPart3["npc_dota_hero_faceless_void"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_mask_of_madness") && botNetWorth < 6000) {
        return true;
    }

    if (!HasItem(bot, "item_maelstrom") && botNetWorth < 10000) {
        return true;
    }

    if (botNetWorth < 22000) {
        return true;
    }

    return false;
};

// Gyrocopter
farmTimingPart3["npc_dota_hero_gyrocopter"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() < 25 || botNetWorth < 22000) {
        return true;
    }

    return false;
};

// Hoodwink
farmTimingPart3["npc_dota_hero_hoodwink"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_maelstrom") && botNetWorth < 12000) {
        return true;
    }

    if (!HasItem(bot, "item_gungir") && botNetWorth < 18000) {
        return true;
    }

    return false;
};

// Lone Druid
farmTimingPart3["npc_dota_hero_lone_druid"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (botNetWorth < 20000) {
        return true;
    }

    return false;
};

// Meepo
farmTimingPart3["npc_dota_hero_meepo"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() < 25 || botNetWorth < 24000) {
        return true;
    }

    return false;
};

// Monkey King
farmTimingPart3["npc_dota_hero_monkey_king"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_echo_sabre") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 16000) {
        return true;
    }

    if (botNetWorth < 24000) {
        return true;
    }

    return false;
};

// Morphling
farmTimingPart3["npc_dota_hero_morphling"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (bot.GetLevel() < 25 || botNetWorth < 26000) {
        return true;
    }

    return false;
};

// Nyx Assassin
farmTimingPart3["npc_dota_hero_nyx_assassin"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blink") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_ultimate_scepter") && botNetWorth < 14000) {
        return true;
    }

    return false;
};

// Pangolier
farmTimingPart3["npc_dota_hero_pangolier"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_maelstrom") && botNetWorth < 12000) {
        return true;
    }

    if (!HasItem(bot, "item_blink") && botNetWorth < 16000) {
        return true;
    }

    return false;
};

// Riki
farmTimingPart3["npc_dota_hero_riki"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_diffusal_blade") && botNetWorth < 10000) {
        return true;
    }

    if (!HasItem(bot, "item_abyssal_blade") && botNetWorth < 18000) {
        return true;
    }

    return false;
};

// Spectre
farmTimingPart3["npc_dota_hero_spectre"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_radiance") && botNetWorth < 15000) {
        return true;
    }

    if (!HasItem(bot, "item_manta") && botNetWorth < 20000) {
        return true;
    }

    if (botNetWorth < 28000) {
        return true;
    }

    return false;
};

// Terrorblade
farmTimingPart3["npc_dota_hero_terrorblade"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_manta") && botNetWorth < 16000) {
        return true;
    }

    if (!HasItem(bot, "item_skadi") && botNetWorth < 22000) {
        return true;
    }

    if (botNetWorth < 30000) {
        return true;
    }

    return false;
};

// Troll Warlord
farmTimingPart3["npc_dota_hero_troll_warlord"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_maelstrom") && botNetWorth < 10000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 16000) {
        return true;
    }

    if (botNetWorth < 24000) {
        return true;
    }

    return false;
};

// Kez
farmTimingPart3["npc_dota_hero_kez"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_maelstrom") && botNetWorth < 10000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 16000) {
        return true;
    }

    if (botNetWorth < 24000) {
        return true;
    }

    return false;
};

// Ursa
farmTimingPart3["npc_dota_hero_ursa"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_blink") && botNetWorth < 8000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 14000) {
        return true;
    }

    if (botNetWorth < 22000) {
        return true;
    }

    return false;
};

// Vengeful Spirit
farmTimingPart3["npc_dota_hero_vengefulspirit"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (GetPosition(bot) >= 4 && botNetWorth < 8000) {
        return true;
    }

    return false;
};

// Venomancer
farmTimingPart3["npc_dota_hero_venomancer"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (GetPosition(bot) >= 4 && botNetWorth < 8000) {
        return true;
    }

    return false;
};

// Weaver
farmTimingPart3["npc_dota_hero_weaver"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_maelstrom") && botNetWorth < 12000) {
        return true;
    }

    if (!HasItem(bot, "item_black_king_bar") && botNetWorth < 18000) {
        return true;
    }

    return false;
};

// Ringmaster (Custom Hero)
farmTimingPart3["npc_dota_hero_ringmaster"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();

    if (!HasItem(bot, "item_ethereal_blade") && botNetWorth < 15000) {
        return true;
    }

    if (!HasItem(bot, "item_dagon_5") && botNetWorth < 22000) {
        return true;
    }

    return false;
};

// Bex & Bogg
farmTimingPart3["npc_dota_hero_bex"] = function () {
    const bot = GetBot();
    const botNetWorth = bot.GetNetWorth();
    const pos = GetPosition(bot);

    if (pos >= 4) {
        return botNetWorth < 8000;
    }

    if (!HasItem(bot, "item_blink") && botNetWorth < 7500) {
        return true;
    }

    if (!HasItem(bot, "item_shivas_guard") && botNetWorth < 16000) {
        return true;
    }

    return false;
};
