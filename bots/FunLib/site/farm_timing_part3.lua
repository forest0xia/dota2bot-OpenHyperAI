--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local HasItem = ____utils.HasItem
local ____neutral_camps = require(GetScriptDirectory().."/FunLib/site/neutral_camps")
local GetPosition = ____neutral_camps.GetPosition
____exports.farmTimingPart3 = {}
____exports.farmTimingPart3.npc_dota_hero_bounty_hunter = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_spirit_vessel") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_guardian_greaves") and botNetWorth < 12000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_broodmother = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() < 25 or botNetWorth < 25000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_ember_spirit = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_maelstrom") and botNetWorth < 12000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 18000 then
        return true
    end
    if botNetWorth < 25000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_faceless_void = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_mask_of_madness") and botNetWorth < 6000 then
        return true
    end
    if not HasItem(bot, "item_maelstrom") and botNetWorth < 10000 then
        return true
    end
    if botNetWorth < 22000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_gyrocopter = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() < 25 or botNetWorth < 22000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_hoodwink = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_maelstrom") and botNetWorth < 12000 then
        return true
    end
    if not HasItem(bot, "item_gungir") and botNetWorth < 18000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_lone_druid = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if botNetWorth < 20000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_meepo = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() < 25 or botNetWorth < 24000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_monkey_king = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_echo_sabre") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 16000 then
        return true
    end
    if botNetWorth < 24000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_morphling = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() < 25 or botNetWorth < 26000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_nyx_assassin = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blink") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_ultimate_scepter") and botNetWorth < 14000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_pangolier = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_maelstrom") and botNetWorth < 12000 then
        return true
    end
    if not HasItem(bot, "item_blink") and botNetWorth < 16000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_riki = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_diffusal_blade") and botNetWorth < 10000 then
        return true
    end
    if not HasItem(bot, "item_abyssal_blade") and botNetWorth < 18000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_spectre = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_radiance") and botNetWorth < 15000 then
        return true
    end
    if not HasItem(bot, "item_manta") and botNetWorth < 20000 then
        return true
    end
    if botNetWorth < 28000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_terrorblade = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_manta") and botNetWorth < 16000 then
        return true
    end
    if not HasItem(bot, "item_skadi") and botNetWorth < 22000 then
        return true
    end
    if botNetWorth < 30000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_troll_warlord = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_maelstrom") and botNetWorth < 10000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 16000 then
        return true
    end
    if botNetWorth < 24000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_kez = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_maelstrom") and botNetWorth < 10000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 16000 then
        return true
    end
    if botNetWorth < 24000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_ursa = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blink") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 14000 then
        return true
    end
    if botNetWorth < 22000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_vengefulspirit = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if GetPosition(bot) >= 4 and botNetWorth < 8000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_venomancer = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if GetPosition(bot) >= 4 and botNetWorth < 8000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_weaver = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_maelstrom") and botNetWorth < 12000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 18000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_ringmaster = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_ethereal_blade") and botNetWorth < 15000 then
        return true
    end
    if not HasItem(bot, "item_dagon_5") and botNetWorth < 22000 then
        return true
    end
    return false
end
____exports.farmTimingPart3.npc_dota_hero_bex = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    local pos = GetPosition(bot)
    if pos >= 4 then
        return botNetWorth < 8000
    end
    if not HasItem(bot, "item_blink") and botNetWorth < 7500 then
        return true
    end
    if not HasItem(bot, "item_shivas_guard") and botNetWorth < 16000 then
        return true
    end
    return false
end
return ____exports
