--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local HasItem = ____utils.HasItem
local ____neutral_camps = require(GetScriptDirectory().."/FunLib/site/neutral_camps")
local GetAroundAllyCount = ____neutral_camps.GetAroundAllyCount
local GetPosition = ____neutral_camps.GetPosition
____exports.farmTimingPart1 = {}
____exports.farmTimingPart1.npc_dota_hero_antimage = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    local currentTime = DotaTime()
    if currentTime > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 23000) then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 18000 then
        return true
    end
    if not HasItem(bot, "item_satanic") and botNetWorth < 28000 then
        if GetAroundAllyCount(bot, 1200) <= 2 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_arc_warden = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 15 * 60 and (bot:GetLevel() < 25 or botNetWorth < 22000) then
        return true
    end
    if HasItem(bot, "item_gloves") and not HasItem(bot, "item_hand_of_midas") and bot:GetGold() > 800 then
        return true
    end
    if HasItem(bot, "item_yasha") and not HasItem(bot, "item_manta") and bot:GetGold() > 1000 then
        return true
    end
    if HasItem(bot, "item_hand_of_midas") and GetAroundAllyCount(bot, 1200) <= 3 and botNetWorth <= 26000 then
        return true
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_axe = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 7 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_echo_sabre") and botNetWorth < 12000 then
        return true
    end
    if not HasItem(bot, "item_heart") and botNetWorth < 21000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_bloodseeker = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 22000) then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 16000 then
        return true
    end
    if not HasItem(bot, "item_abyssal_blade") and botNetWorth < 26000 then
        if GetAroundAllyCount(bot, 1200) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_bristleback = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    local botKills = GetHeroKills(bot:GetPlayerID())
    local botDeaths = GetHeroDeaths(bot:GetPlayerID())
    local allyCount = GetAroundAllyCount(bot, 1200)
    if botKills >= botDeaths + 4 and botDeaths <= 3 then
        return false
    end
    if bot:GetLevel() >= 10 and allyCount <= 2 and botNetWorth < 15000 then
        return true
    end
    if bot:GetLevel() >= 20 and allyCount <= 1 and botNetWorth < 21000 then
        return true
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_chaos_knight = function()
    return ____exports.farmTimingPart1.npc_dota_hero_bristleback()
end
____exports.farmTimingPart1.npc_dota_hero_clinkz = function()
    return ____exports.farmTimingPart1.npc_dota_hero_templar_assassin()
end
____exports.farmTimingPart1.npc_dota_hero_dragon_knight = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if not HasItem(bot, "item_assault") and botNetWorth < 22000 then
        local allyCount = GetAroundAllyCount(bot, 1200)
        if bot:GetAttackRange() > 300 and allyCount <= 2 then
            return true
        end
        if bot:GetMana() > 450 and bot:GetCurrentVisionRange() < 1000 and allyCount < 2 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_drow_ranger = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() >= 6 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if HasItem(bot, "item_mask_of_madness") and botNetWorth < 9999 then
        return true
    end
    if HasItem(bot, "item_blade_of_alacrity") and not HasItem(bot, "item_ultimate_scepter") then
        return true
    end
    if HasItem(bot, "item_shadow_amulet") and not HasItem(bot, "item_invis_sword") and bot:GetGold() > 400 then
        return true
    end
    if HasItem(bot, "item_yasha") and not HasItem(bot, "item_manta") and bot:GetGold() > 1000 then
        return true
    end
    if HasItem(bot, "item_ultimate_scepter") and botNetWorth < 23000 then
        if GetAroundAllyCount(bot, 1100) <= 2 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_huskar = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_hurricane_pike") and botNetWorth < 18000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 26000 then
        if GetAroundAllyCount(bot, 1100) < 2 then
            return true
        end
    end
    if bot:GetLevel() > 20 and botNetWorth < 23333 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_juggernaut = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 20000 then
        if GetAroundAllyCount(bot, 1100) <= 2 then
            return true
        end
    end
    if not HasItem(bot, "item_satanic") and botNetWorth < 24000 then
        if GetAroundAllyCount(bot, 1000) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_kunkka = function()
    return ____exports.farmTimingPart1.npc_dota_hero_bristleback()
end
____exports.farmTimingPart1.npc_dota_hero_luna = function()
    return ____exports.farmTimingPart1.npc_dota_hero_huskar()
end
____exports.farmTimingPart1.npc_dota_hero_mirana = function()
    return ____exports.farmTimingPart1.npc_dota_hero_templar_assassin()
end
____exports.farmTimingPart1.npc_dota_hero_medusa = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 16000 then
        return true
    end
    if not HasItem(bot, "item_satanic") and botNetWorth < 28000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_nevermore = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 22000) then
        return true
    end
    if not HasItem(bot, "item_skadi") and botNetWorth < 16000 then
        return true
    end
    if not HasItem(bot, "item_sphere") and botNetWorth < 28000 then
        if GetAroundAllyCount(bot, 1100) <= 2 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_omniknight = function()
    return ____exports.farmTimingPart1.npc_dota_hero_bristleback()
end
____exports.farmTimingPart1.npc_dota_hero_ogre_magi = function()
    return ____exports.farmTimingPart1.npc_dota_hero_bristleback()
end
____exports.farmTimingPart1.npc_dota_hero_phantom_assassin = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_desolator") and botNetWorth < 16000 then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 24000 then
        if GetAroundAllyCount(bot, 1000) <= 2 then
            return true
        end
    end
    if not HasItem(bot, "item_satanic") and botNetWorth < 26000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_phantom_lancer = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 23000) then
        return true
    end
    if not HasItem(bot, "item_skadi") and botNetWorth < 18000 then
        return true
    end
    if not HasItem(bot, "item_sphere") and botNetWorth < 22000 then
        if GetAroundAllyCount(bot, 1300) <= 3 then
            return true
        end
    end
    if not HasItem(bot, "item_heart") and botNetWorth < 26000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_naga_siren = function()
    local bot = GetBot()
    if GetPosition(bot) >= 4 or bot:GetLevel() < 5 then
        return false
    end
    return ____exports.farmTimingPart1.npc_dota_hero_phantom_lancer()
end
____exports.farmTimingPart1.npc_dota_hero_razor = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 7 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 15000 then
        return true
    end
    if not HasItem(bot, "item_satanic") and botNetWorth < 25000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_sand_king = function()
    return ____exports.farmTimingPart1.npc_dota_hero_bristleback()
end
____exports.farmTimingPart1.npc_dota_hero_slardar = function()
    return ____exports.farmTimingPart1.npc_dota_hero_bristleback()
end
____exports.farmTimingPart1.npc_dota_hero_legion_commander = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 7 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_echo_sabre") and botNetWorth < 12000 then
        return true
    end
    if not HasItem(bot, "item_heart") and botNetWorth < 21000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_slark = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_invis_sword") and botNetWorth < 18000 then
        return true
    end
    if not HasItem(bot, "item_silver_edge") and botNetWorth < 21000 then
        if GetAroundAllyCount(bot, 1100) <= 2 then
            return true
        end
    end
    if not HasItem(bot, "item_abyssal_blade") and botNetWorth < 25000 then
        if GetAroundAllyCount(bot, 1300) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_skeleton_king = function()
    return ____exports.farmTimingPart1.npc_dota_hero_bristleback()
end
____exports.farmTimingPart1.npc_dota_hero_sven = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") then
        return true
    end
    if not HasItem(bot, "item_satanic") and botNetWorth < 22000 then
        if GetAroundAllyCount(bot, 1000) <= 2 then
            return true
        end
    end
    if not HasItem(bot, "item_greater_crit") and botNetWorth < 26000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_sniper = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if bot:GetLevel() >= 10 and not HasItem(bot, "item_monkey_king_bar") and botNetWorth < 22000 then
        local botKills = GetHeroKills(bot:GetPlayerID())
        local botDeaths = GetHeroDeaths(bot:GetPlayerID())
        if botKills - 3 <= botDeaths and botDeaths > 2 and GetAroundAllyCount(bot, 1200) <= 2 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_templar_assassin = function()
    local bot = GetBot()
    local botNetWorth = bot:GetNetWorth()
    if DotaTime() > 9 * 60 and (bot:GetLevel() < 25 or botNetWorth < 20000) then
        return true
    end
    if not HasItem(bot, "item_black_king_bar") and botNetWorth < 16000 then
        return true
    end
    if not HasItem(bot, "item_hurricane_pike") and botNetWorth < 20000 then
        if GetAroundAllyCount(bot, 1300) <= 3 then
            return true
        end
    end
    if not HasItem(bot, "item_satanic") and botNetWorth < 26000 then
        if GetAroundAllyCount(bot, 1100) <= 1 then
            return true
        end
    end
    return false
end
____exports.farmTimingPart1.npc_dota_hero_tidehunter = function()
    return ____exports.farmTimingPart1.npc_dota_hero_sven()
end
return ____exports
