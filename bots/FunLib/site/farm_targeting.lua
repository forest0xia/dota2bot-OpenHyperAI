--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local BotModeDesire = ____dota.BotModeDesire
local DamageType = ____dota.DamageType
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local HasItem = ____utils.HasItem
local IsModeTurbo = ____utils.IsModeTurbo
local IsValidCreep = ____utils.IsValidCreep
local ____neutral_camps = require(GetScriptDirectory().."/FunLib/site/neutral_camps")
local GetPosition = ____neutral_camps.GetPosition
local HasArmorReduction = ____neutral_camps.HasArmorReduction
local IsShouldFarmHero = ____neutral_camps.IsShouldFarmHero
local IsSpecialFarmer = ____neutral_camps.IsSpecialFarmer
local ____farm_timing = require(GetScriptDirectory().."/FunLib/site/farm_timing")
local ConsiderIsTimeToFarm = ____farm_timing.ConsiderIsTimeToFarm
____exports.GetNearestCreep = function(creepList)
    if IsValidCreep(creepList[1]) then
        return creepList[1]
    end
    return nil
end
____exports.GetMaxHPCreep = function(creepList)
    local maxHP = 0
    local targetCreep = nil
    for ____, creep in ipairs(creepList) do
        if not creep:IsNull() and HasArmorReduction(creep) then
            return creep
        end
        if IsValidCreep(creep) and creep:GetHealth() > maxHP then
            maxHP = creep:GetHealth()
            targetCreep = creep
        end
    end
    return targetCreep
end
____exports.GetMinHPCreep = function(creepList)
    local minHP = 4000
    local targetCreep = nil
    for ____, creep in ipairs(creepList) do
        if not creep:IsNull() and HasArmorReduction(creep) then
            return creep
        end
        if IsValidCreep(creep) and creep:GetHealth() < minHP then
            minHP = creep:GetHealth()
            targetCreep = creep
        end
    end
    return targetCreep
end
____exports.FindFarmNeutralTarget = function(creepList)
    local bot = GetBot()
    local botName = bot:GetUnitName()
    local targetCreep = nil
    if ____exports.ConsiderFarmNeutralType[botName] ~= nil then
        local farmType = ____exports.ConsiderFarmNeutralType[botName]()
        if farmType == "nearest" then
            targetCreep = ____exports.GetNearestCreep(creepList)
        elseif farmType == "maxHP" then
            targetCreep = ____exports.GetMaxHPCreep(creepList)
        else
            targetCreep = ____exports.GetMinHPCreep(creepList)
        end
    end
    if HasItem(bot, "item_bfury") or HasItem(bot, "item_maelstrom") or HasItem(bot, "item_mjollnir") or HasItem(bot, "item_radiance") then
        targetCreep = ____exports.GetMaxHPCreep(creepList)
    end
    return targetCreep or ____exports.GetMinHPCreep(creepList)
end
____exports.ConsiderFarmNeutralType = {
    npc_dota_hero_templar_assassin = function() return "nearest" end,
    npc_dota_hero_sven = function() return "nearest" end,
    npc_dota_hero_drow_ranger = function() return "nearest" end,
    npc_dota_hero_phantom_lancer = function() return "nearest" end,
    npc_dota_hero_naga_siren = function() return "maxHP" end,
    npc_dota_hero_viper = function() return "maxHP" end,
    npc_dota_hero_huskar = function() return "maxHP" end,
    npc_dota_hero_phantom_assassin = function()
        local bot = GetBot()
        return HasItem(bot, "item_bfury") and "nearest" or "minHP"
    end,
    npc_dota_hero_medusa = function()
        local bot = GetBot()
        local farmAbility = bot:GetAbilityByName("medusa_split_shot")
        return farmAbility:IsTrained() and "maxHP" or "minHP"
    end,
    npc_dota_hero_luna = function()
        local bot = GetBot()
        local farmAbility = bot:GetAbilityByName("luna_moon_glaive")
        return farmAbility:IsTrained() and "maxHP" or "minHP"
    end,
    npc_dota_hero_tidehunter = function()
        local bot = GetBot()
        local farmAbility = bot:GetAbilityByName("tidehunter_anchor_smash")
        local ultimateAbility = bot:GetAbilityByName("tidehunter_ravage")
        if farmAbility:IsTrained() and ultimateAbility:IsTrained() and bot:GetMana() > ultimateAbility:GetManaCost() + 200 then
            return "maxHP"
        end
        return "minHP"
    end,
    npc_dota_hero_nevermore = function()
        local bot = GetBot()
        return bot:GetMana() > 200 and bot:GetLevel() >= 13 and "maxHP" or "minHP"
    end,
    npc_dota_hero_dragon_knight = function()
        return GetBot():GetAttackRange() > 330 and "maxHP" or "minHP"
    end
}
____exports.GetFarmLaneTarget = function(creepList)
    local bot = GetBot()
    local botName = bot:GetUnitName()
    local targetCreep = nil
    local atkRange = bot:GetAttackRange()
    local rawDmg = bot:GetAttackDamage()
    local isRanged = atkRange > 310 or botName == "npc_dota_hero_templar_assassin"
    if HasItem(bot, "item_bfury") then
        rawDmg = rawDmg + (isRanged and 4 or 15)
    elseif HasItem(bot, "item_quelling_blade") then
        rawDmg = rawDmg + (isRanged and 4 or 8)
    end
    local bestLastHit = nil
    local bestScore = 999999
    local maxLHRange = atkRange + 360
    for ____, creep in ipairs(creepList) do
        if IsValidCreep(creep) and not creep:HasModifier("modifier_fountain_glyph") then
            local dist = GetUnitToUnitDistance(bot, creep)
            if dist <= maxLHRange then
                local actDmg = creep:GetActualIncomingDamage(rawDmg, DamageType.Physical)
                local hp = creep:GetHealth()
                if actDmg > 0 and hp <= actDmg * 1.15 then
                    local cName = creep:GetUnitName()
                    local valBonus = ((string.find(cName, "ranged")) ~= nil or (string.find(cName, "siege")) ~= nil or (string.find(cName, "flagbearer")) ~= nil) and 300 or 0
                    local score = hp + dist * 0.25 - valBonus
                    if score < bestScore then
                        bestScore = score
                        bestLastHit = creep
                    end
                end
            end
        end
    end
    if bestLastHit ~= nil then
        return bestLastHit
    end
    local nearbyAllies = bot:GetNearbyLaneCreeps(1000, false)
    if botName ~= "npc_dota_hero_medusa" and #nearbyAllies > 0 then
        targetCreep = ____exports.GetNearestCreep(creepList)
    end
    if botName == "npc_dota_hero_medusa" then
        targetCreep = ____exports.GetMinHPCreep(creepList)
    end
    return targetCreep or ____exports.GetMaxHPCreep(creepList)
end
____exports.IsSuitableFarmMode = function(mode)
    return mode ~= BotMode.Rune and mode ~= BotMode.Attack and mode ~= BotMode.SecretShop and mode ~= BotMode.SideShop and mode ~= BotMode.DefendAlly and mode ~= BotMode.EvasiveManeuvers
end
____exports.IsModeSuitableToFarm = function(bot)
    local mode = bot:GetActiveMode()
    local modeDesire = bot:GetActiveModeDesire()
    local botLevel = bot:GetLevel()
    local pos = GetPosition(bot)
    local pastLaning = DotaTime() >= (IsModeTurbo() and 5.5 * 60 or 9 * 60)
    local allowFromLaning = pastLaning or pos == 2 and botLevel >= 5 or pos <= 2 and botLevel >= 7
    local isLowDesireDefOrRoam = modeDesire < 0.7
    local isResidualUtilityMode = modeDesire < 0.5
    local isModeSuitable = ____exports.IsSuitableFarmMode(mode) or isResidualUtilityMode and (mode == BotMode.Rune or mode == BotMode.SecretShop or mode == BotMode.SideShop)
    if not pastLaning and not (pos == 2 and botLevel >= 5) and botLevel <= 7 and (mode == BotMode.PushTowerTop or mode == BotMode.PushTowerMid or mode == BotMode.PushTowerBot or mode == BotMode.Laning) then
        local enemyAncient = GetAncient(GetOpposingTeam())
        if GetUnitToUnitDistance(bot, enemyAncient) > 6300 then
            return false
        end
    end
    local minCoreLevel = pastLaning and 6 or (pos == 2 and 5 or 8)
    if IsSpecialFarmer(bot) and botLevel >= minCoreLevel and botLevel <= 30 and isModeSuitable and mode ~= BotMode.Roshan and (isLowDesireDefOrRoam or mode ~= BotMode.TeamRoam) and (allowFromLaning or mode ~= BotMode.Laning) and (isResidualUtilityMode or mode ~= BotMode.Ward) then
        return true
    end
    if isModeSuitable and (isResidualUtilityMode or mode ~= BotMode.Ward) and (allowFromLaning or mode ~= BotMode.Laning) and (isLowDesireDefOrRoam or mode ~= BotMode.DefendTowerTop and mode ~= BotMode.DefendTowerMid and mode ~= BotMode.DefendTowerBot) and (isResidualUtilityMode or mode ~= BotMode.Assemble) and (isLowDesireDefOrRoam or mode ~= BotMode.TeamRoam) and mode ~= BotMode.Roshan and botLevel >= (pos <= 3 and minCoreLevel or 7) then
        return true
    end
    return false
end
____exports.IsTimeToFarm = function(bot)
    if DotaTime() < 5 * 60 or DotaTime() > 90 * 60 then
        return false
    end
    if GetPosition(bot) >= 4 and (bot:GetLevel() < 12 or DotaTime() < (IsModeTurbo() and 12 * 60 or 22 * 60)) then
        return false
    end
    local botName = bot:GetUnitName()
    if bot:GetActiveMode() == BotMode.PushTowerTop or bot:GetActiveMode() == BotMode.PushTowerMid or bot:GetActiveMode() == BotMode.PushTowerBot then
        local enemyAncient = GetAncient(GetOpposingTeam())
        local allyList = bot:GetNearbyHeroes(1400, false, BotMode.None)
        local enemyAncientDistance = GetUnitToUnitDistance(bot, enemyAncient)
        if enemyAncientDistance < 2800 and enemyAncientDistance > 1400 and bot:GetActiveModeDesire() < BotModeDesire.High and #allyList <= 1 then
            return true
        end
        if IsShouldFarmHero(bot) then
            if bot:GetActiveModeDesire() < BotModeDesire.Moderate and enemyAncientDistance > 1600 and enemyAncientDistance < 5600 and #allyList <= 1 then
                return true
            end
        end
    end
    local considerResult = false
    local considerFarmForBot = ConsiderIsTimeToFarm[botName]
    if considerFarmForBot ~= nil then
        considerResult = considerFarmForBot()
    end
    if not considerResult and GetPosition(bot) <= 3 then
        local botNetWorth = bot:GetNetWorth()
        local botLvl = bot:GetLevel()
        if botLvl < 10 and botNetWorth < 5000 then
            considerResult = true
        elseif botLvl < 15 and botNetWorth < 10000 then
            considerResult = true
        elseif botLvl < 20 and botNetWorth < 16000 then
            considerResult = true
        elseif botLvl < 25 and botNetWorth < 21000 then
            considerResult = true
        end
    end
    return considerResult
end
return ____exports
