--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ObjectValues(obj)
    local result = {}
    local len = 0
    for key in pairs(obj) do
        len = len + 1
        result[len] = obj[key]
    end
    return result
end

local function __TS__CountVarargs(...)
    return select("#", ...)
end

local function __TS__ArraySplice(self, ...)
    local args = {...}
    local len = #self
    local actualArgumentCount = __TS__CountVarargs(...)
    local start = args[1]
    local deleteCount = args[2]
    if start < 0 then
        start = len + start
        if start < 0 then
            start = 0
        end
    elseif start > len then
        start = len
    end
    local itemCount = actualArgumentCount - 2
    if itemCount < 0 then
        itemCount = 0
    end
    local actualDeleteCount
    if actualArgumentCount == 0 then
        actualDeleteCount = 0
    elseif actualArgumentCount == 1 then
        actualDeleteCount = len - start
    else
        actualDeleteCount = deleteCount or 0
        if actualDeleteCount < 0 then
            actualDeleteCount = 0
        end
        if actualDeleteCount > len - start then
            actualDeleteCount = len - start
        end
    end
    local out = {}
    for k = 1, actualDeleteCount do
        local from = start + k
        if self[from] ~= nil then
            out[k] = self[from]
        end
    end
    if itemCount < actualDeleteCount then
        for k = start + 1, len - actualDeleteCount do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
        for k = len - actualDeleteCount + itemCount + 1, len do
            self[k] = nil
        end
    elseif itemCount > actualDeleteCount then
        for k = len - actualDeleteCount, start + 1, -1 do
            local from = k + actualDeleteCount
            local to = k + itemCount
            if self[from] then
                self[to] = self[from]
            else
                self[to] = nil
            end
        end
    end
    local j = start + 1
    for i = 3, actualArgumentCount do
        self[j] = args[i]
        j = j + 1
    end
    for k = #self, len - actualDeleteCount + itemCount + 1, -1 do
        self[k] = nil
    end
    return out
end
-- End of Lua Library inline imports
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local Tower = ____dota.Tower
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local GetLocationToLocationDistance = ____utils.GetLocationToLocationDistance
local IsModeTurbo = ____utils.IsModeTurbo
local ____map_data = require(GetScriptDirectory().."/FunLib/site/map_data")
local CStackLoc = ____map_data.CStackLoc
____exports.GetCampMoveToStack = function(id)
    return CStackLoc[id + 1]
end
____exports.GetCampStackTime = function(camp)
    if camp.cattr.speed == "fast" then
        return 56
    elseif camp.cattr.speed == "slow" then
        return 55
    end
    return 56
end
____exports.IsEnemyCamp = function(camp)
    if not camp then
        return false
    end
    local ____camp_cattr_0
    if camp.cattr then
        ____camp_cattr_0 = camp.cattr.team
    else
        ____camp_cattr_0 = camp.team
    end
    local campTeam = ____camp_cattr_0
    return campTeam ~= GetTeam()
end
____exports.IsCampDangerous = function(bot, camp)
    if not bot or not camp then
        return false
    end
    local attr = camp.cattr or camp
    local loc = attr.location
    if not loc then
        return false
    end
    local enemyTeam = GetOpposingTeam()
    local towerIds = {
        Tower.Top1,
        Tower.Top2,
        Tower.Top3,
        Tower.Mid1,
        Tower.Mid2,
        Tower.Mid3,
        Tower.Bot1,
        Tower.Bot2,
        Tower.Bot3
    }
    for ____, tid in ipairs(towerIds) do
        local t = GetTower(enemyTeam, tid)
        if t and not t:IsNull() and t:IsAlive() and GetUnitToLocationDistance(t, loc) <= 1050 then
            return true
        end
    end
    local allyCount = 0
    do
        local i = 1
        while i <= 5 do
            local ally = GetTeamMember(i)
            if ally and not ally:IsNull() and ally:IsAlive() and GetUnitToLocationDistance(ally, loc) <= 1300 then
                allyCount = allyCount + 1
            end
            i = i + 1
        end
    end
    local enemyCount = 0
    for ____, pid in ipairs(GetTeamPlayers(enemyTeam)) do
        if IsHeroAlive(pid) then
            local info = GetHeroLastSeenInfo(pid)
            if info and info[1] and info[1].location and info[1].time_since_seen < 6 then
                if GetLocationToLocationDistance(loc, info[1].location) <= 1300 then
                    enemyCount = enemyCount + 1
                end
            end
        end
    end
    if enemyCount > 0 and enemyCount >= allyCount then
        return true
    end
    if ____exports.IsEnemyCamp(camp) and DotaTime() < (IsModeTurbo() and 6 * 60 or 10 * 60) and allyCount <= 1 then
        return true
    end
    return false
end
____exports.IsAncientCamp = function(camp)
    if not camp then
        return false
    end
    local ____camp_cattr_1
    if camp.cattr then
        ____camp_cattr_1 = camp.cattr.type
    else
        ____camp_cattr_1 = camp.type
    end
    local t = ____camp_cattr_1
    return t == "ancient"
end
____exports.IsSmallCamp = function(camp)
    if not camp then
        return false
    end
    local ____camp_cattr_2
    if camp.cattr then
        ____camp_cattr_2 = camp.cattr.type
    else
        ____camp_cattr_2 = camp.type
    end
    local t = ____camp_cattr_2
    return t == "small"
end
____exports.IsMediumCamp = function(camp)
    if not camp then
        return false
    end
    local ____camp_cattr_3
    if camp.cattr then
        ____camp_cattr_3 = camp.cattr.type
    else
        ____camp_cattr_3 = camp.type
    end
    local t = ____camp_cattr_3
    return t == "medium"
end
____exports.IsLargeCamp = function(camp)
    if not camp then
        return false
    end
    local ____camp_cattr_4
    if camp.cattr then
        ____camp_cattr_4 = camp.cattr.type
    else
        ____camp_cattr_4 = camp.type
    end
    local t = ____camp_cattr_4
    return t == "large"
end
____exports.RefreshCamp = function(_bot)
    local camps = GetNeutralSpawners()
    local allCampList = {}
    for ____, aCamp in ipairs(__TS__ObjectValues(camps)) do
        local camp = aCamp
        allCampList[#allCampList + 1] = {idx = camp.idx, cattr = camp}
    end
    return allCampList, #allCampList
end
____exports.GetPosition = function(bot)
    if bot.assignedRole then
        return bot.assignedRole
    end
    local okRole, roleMod = pcall(
        require,
        GetScriptDirectory() .. "/FunLib/aba_role"
    )
    if okRole and roleMod ~= nil and type(roleMod.GetPosition) == "function" then
        local p = roleMod.GetPosition(bot)
        if p ~= nil and p ~= nil then
            return p
        end
    end
    return 1
end
____exports.IsSpecialFarmer = function(bot)
    return ____exports.GetPosition(bot) == 1
end
____exports.IsShouldFarmHero = function(bot)
    return ____exports.GetPosition(bot) <= 3
end
____exports.HasArmorReduction = function(nUnit)
    return nUnit:HasModifier("modifier_templar_assassin_meld_armor") or nUnit:HasModifier("modifier_item_medallion_of_courage_armor_reduction") or nUnit:HasModifier("modifier_item_solar_crest_armor_reduction") or nUnit:HasModifier("modifier_slardar_amplify_damage")
end
____exports.GetClosestNeutralSpwan = function(bot, availableCampList)
    local minDist = 15000
    local closestCamp = nil
    local fallbackDist = 15000
    local fallbackCamp = nil
    local botLevel = bot:GetLevel()
    local botDmg = bot:GetAttackDamage()
    for ____, camp in ipairs(availableCampList) do
        do
            local __continue42
            repeat
                if not camp or not camp.cattr or not camp.cattr.location then
                    __continue42 = true
                    break
                end
                if botLevel < 10 and ____exports.IsAncientCamp(camp) then
                    __continue42 = true
                    break
                end
                if (botLevel <= 6 or botDmg <= 70) and (____exports.IsLargeCamp(camp) or ____exports.IsAncientCamp(camp)) then
                    __continue42 = true
                    break
                end
                local isEnemy = ____exports.IsEnemyCamp(camp)
                if isEnemy and (botLevel < 8 or ____exports.IsCampDangerous(bot, camp)) then
                    __continue42 = true
                    break
                end
                local dist = GetUnitToLocationDistance(bot, camp.cattr.location)
                if isEnemy then
                    dist = dist * 1.5
                end
                if dist < fallbackDist then
                    fallbackDist = dist
                    fallbackCamp = camp
                end
                if ____exports.IsTheClosestOne(bot, camp.cattr.location) and dist < minDist then
                    minDist = dist
                    closestCamp = camp
                end
                __continue42 = true
            until true
            if not __continue42 then
                break
            end
        end
    end
    return closestCamp or fallbackCamp
end
____exports.IsTheClosestOne = function(bot, loc)
    local minDist = GetUnitToLocationDistance(bot, loc)
    local closestMember = bot
    local myPos = ____exports.GetPosition(bot)
    do
        local i = 1
        while i <= 5 do
            do
                local __continue52
                repeat
                    local member = GetTeamMember(i)
                    if member and member:IsAlive() and member:GetActiveMode() == BotMode.Farm then
                        if myPos <= 2 and member:IsBot() and ____exports.GetPosition(member) > 2 then
                            __continue52 = true
                            break
                        end
                        local memberDist = GetUnitToLocationDistance(member, loc)
                        if memberDist < minDist then
                            minDist = memberDist
                            closestMember = member
                        end
                    end
                    __continue52 = true
                until true
                if not __continue52 then
                    break
                end
            end
            i = i + 1
        end
    end
    return closestMember == bot
end
____exports.UpdateAvailableCamp = function(bot, preferredCamp, availableCampList)
    if preferredCamp ~= nil then
        do
            local i = 0
            while i < #availableCampList do
                if availableCampList[i + 1].cattr.location == preferredCamp.cattr.location or GetUnitToLocationDistance(bot, availableCampList[i + 1].cattr.location) < 500 then
                    __TS__ArraySplice(availableCampList, i, 1)
                    return availableCampList, nil
                end
                i = i + 1
            end
        end
    end
    return availableCampList, nil
end
local lastCreep = nil
____exports.UpdateCommonCamp = function(creep, availableCampList)
    if lastCreep ~= creep then
        lastCreep = creep
        do
            local i = 0
            while i < #availableCampList do
                if GetUnitToLocationDistance(creep, availableCampList[i + 1].cattr.location) < 500 then
                    __TS__ArraySplice(availableCampList, i, 1)
                    return availableCampList
                end
                i = i + 1
            end
        end
    end
    return availableCampList
end
____exports.GetAroundAllyCount = function(bot, nRadius)
    local nCount = 0
    do
        local i = 1
        while i <= 5 do
            local member = GetTeamMember(i)
            if member and member:IsAlive() and GetUnitToUnitDistance(bot, member) <= nRadius then
                nCount = nCount + 1
            end
            i = i + 1
        end
    end
    return nCount
end
____exports.IsInLaningPhase = function()
    return DotaTime() < (IsModeTurbo() and 6 * 60 or 10 * 60)
end
return ____exports
