--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local HasItem = ____utils.HasItem
local ____neutral_camps = require(GetScriptDirectory().."/FunLib/site/neutral_camps")
local GetAroundAllyCount = ____neutral_camps.GetAroundAllyCount
____exports.farmTimingPart2 = {}
____exports.farmTimingPart2.npc_dota_hero_viper = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() >= 10 and not HasItem(bot, "item_mjollnir") and botNetWorth < 20000 then
        local botKills = GetHeroKills(bot:GetPlayerID())
        local botDeaths = GetHeroDeaths(bot:GetPlayerID())
        local allyCount = GetAroundAllyCount(bot, 1300)
        if botKills - 4 <= botDeaths and botDeaths > 2 and allyCount < 3 then
            return true
        end
        if bot:GetMana() > 650 and bot:GetCurrentVisionRange() < 1000 and allyCount <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_earthshaker = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blink") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_ultimate_scepter") and botNetWorth < 16000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_tiny = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 10 * 60 and (bot:GetLevel() < 25 or botNetWorth < 22000) then
        return true
    end
    if not HasItem(bot, "item_echo_sabre") and botNetWorth < 12000 then
        return true
    end
    if not HasItem(bot, "item_silver_edge") and botNetWorth < 18000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_beastmaster = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_ristuls_devotion") and not HasItem(bot, "item_helm_of_the_dominator") and botNetWorth < 14000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 18000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_rattletrap = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blade_mail") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_aghanims_shard") and botNetWorth < 12000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_alchemist = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() < 25 or botNetWorth < 35000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_brewmaster = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blink") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_ultimate_scepter") and botNetWorth < 16000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_treant = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_meteor_hammer") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_blink") and botNetWorth < 12000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_wisp = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_mekansm") and botNetWorth < 6000 then
        return true
    end
    if not HasItem(bot, "item_guardian_greaves") and botNetWorth < 10000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_centaur = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blink") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_pipe") and botNetWorth < 14000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_shredder = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_bloodstone") and botNetWorth < 14000 then
        return true
    end
    if not HasItem(bot, "item_lotus_orb") and botNetWorth < 18000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_tusk = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blink") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_desolator") and botNetWorth < 14000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_elder_titan = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_spirit_vessel") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_blink") and botNetWorth < 12000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_earth_spirit = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_spirit_vessel") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_blink") and botNetWorth < 12000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_phoenix = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_mekansm") and botNetWorth < 6000 then
        return true
    end
    if not HasItem(bot, "item_shivas_guard") and botNetWorth < 14000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_mars = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_blink") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 14000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_abyssal_underlord = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_pipe") and botNetWorth < 10000 then
        return true
    end
    if not HasItem(bot, "item_guardian_greaves") and botNetWorth < 14000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_snapfire = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_aether_lens") and botNetWorth < 6000 then
        return true
    end
    if not HasItem(bot, "item_solar_crest") and botNetWorth < 10000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_dawnbreaker = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_echo_sabre") and botNetWorth < 8000 then
        return true
    end
    if not HasItem(bot, "item_desolator") and botNetWorth < 14000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_primal_beast = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_vanguard") and botNetWorth < 6000 then
        return true
    end
    if not HasItem(bot, "item_blink") and botNetWorth < 10000 then
        return true
    end
    return false
end
____exports.farmTimingPart2.npc_dota_hero_marci = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_armlet") and botNetWorth < 6000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 14000 then
        return true
    end
    return false
end
return ____exports
