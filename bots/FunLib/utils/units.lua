--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__StringIncludes(self, searchString, position)
    if not position then
        position = 1
    else
        position = position + 1
    end
    local index = string.find(self, searchString, position, true)
    return index ~= nil
end

local function __TS__ArraySome(self, callbackfn, thisArg)
    for i = 1, #self do
        if callbackfn(thisArg, self[i], i - 1, self) then
            return true
        end
    end
    return false
end

local function __TS__ArrayIsArray(value)
    return type(value) == "table" and (value[1] ~= nil or next(value) == nil)
end

local function __TS__ArrayConcat(self, ...)
    local items = {...}
    local result = {}
    local len = 0
    for i = 1, #self do
        len = len + 1
        result[len] = self[i]
    end
    for i = 1, #items do
        local item = items[i]
        if __TS__ArrayIsArray(item) then
            for j = 1, #item do
                len = len + 1
                result[len] = item[j]
            end
        else
            len = len + 1
            result[len] = item
        end
    end
    return result
end
-- End of Lua Library inline imports
local ____exports = {}
local IsHumanPlayerInTeamCache
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Team = ____dota.Team
local UnitType = ____dota.UnitType
local ____constants = require(GetScriptDirectory().."/FunLib/utils/constants")
local ImportantItems = ____constants.ImportantItems
local ImportantSpells = ____constants.ImportantSpells
local LoneDruid = ____constants.LoneDruid
local ____collections = require(GetScriptDirectory().."/FunLib/utils/collections")
local GetLocationToLocationDistance = ____collections.GetLocationToLocationDistance
function ____exports.IsHumanPlayerInTeam(team)
    if IsHumanPlayerInTeamCache[team] ~= nil then
        return IsHumanPlayerInTeamCache[team]
    end
    for ____, playerdId in ipairs(GetTeamPlayers(team)) do
        if not IsPlayerBot(playerdId) then
            IsHumanPlayerInTeamCache[team] = true
            return true
        end
    end
    IsHumanPlayerInTeamCache[team] = false
    return false
end
--- Get the enemy ids in teleport to a location.
-- 
-- @param vLoc - The location to check.
-- @param nDistance - The distance to check.
-- @returns An array of enemy ids.
function ____exports.GetEnemyIdsInTpToLocation(vLoc, nDistance)
    local enemies = {}
    for ____, tp in ipairs(GetIncomingTeleports()) do
        if tp ~= nil and GetLocationToLocationDistance(vLoc, tp.location) <= nDistance and not IsTeamPlayer(tp.playerid) then
            enemies[#enemies + 1] = tp.playerid
        end
    end
    return enemies
end
--- Get an item from the bot's inventory with a specific total slots count.
-- 
-- @param bot - The bot to check.
-- @param itemName - The name of the item to get.
-- @param count - The number of slots in inventory to check.
-- @returns The item if found, null otherwise.
function ____exports.GetItemFromCountedInventory(bot, itemName, count)
    do
        local i = 0
        while i < count do
            local item = bot:GetItemInSlot(i)
            if item and item:GetName() == itemName then
                return item
            end
            i = i + 1
        end
    end
    return nil
end
--- Check if the target is a valid unit. can be hero, creep, or building.
-- 
-- @param target - The unit to check.
-- @returns True if the target is a valid unit, false otherwise.
function ____exports.IsValidUnit(target)
    if target == nil then
        return false
    end
    return not target:IsNull() and target:CanBeSeen() and target:IsAlive() and not target:IsInvulnerable()
end
--- Check if the target is a valid hero.
-- 
-- @param target - The unit to check.
-- @returns True if the target is a valid hero, false otherwise.
function ____exports.IsValidHero(target)
    if target == nil then
        return false
    end
    return ____exports.IsValidUnit(target) and target:IsHero()
end
--- Check if the target is a valid creep.
-- 
-- @param target - The unit to check.
-- @returns True if the target is a valid creep, false otherwise.
function ____exports.IsValidCreep(target)
    if target == nil then
        return false
    end
    return ____exports.IsValidUnit(target) and target:GetHealth() < 5000 and not target:IsHero() and (GetBot():GetLevel() > 9 or not target:IsAncientCreep())
end
--- Check if the target is a valid building.
-- 
-- @param target - The unit to check.
-- @returns True if the target is a valid building, false otherwise.
function ____exports.IsValidBuilding(target)
    if target == nil then
        return false
    end
    return ____exports.IsValidUnit(target) and target:IsBuilding()
end
--- Check if the bot has the item in its inventory.
-- 
-- @param bot - The bot to check.
-- @param itemName - The name of the item to check.
-- @returns True if the bot has the item, false otherwise.
function ____exports.HasItem(bot, itemName)
    local slot = bot:FindItemSlot(itemName)
    return slot >= 0 and slot <= 8
end
--- Find an ally with the given name.
-- 
-- @param name - The name of the ally to find.
-- @returns The ally if found, null otherwise.
function ____exports.FindAllyWithName(name)
    for ____, ally in ipairs(GetUnitList(UnitType.AlliedHeroes)) do
        if ____exports.IsValidHero(ally) and __TS__StringIncludes(
            ally:GetUnitName(),
            name
        ) then
            return ally
        end
    end
    return nil
end
function ____exports.NumActionTypeInQueue(bot, searchedActionType)
    local count = 0
    for index = 1, bot:NumQueuedActions() do
        local actionType = bot:GetQueuedActionType(index)
        if actionType == searchedActionType then
            count = count + 1
        end
    end
    return count
end
local humanCountCache = {}
function ____exports.NumHumanBotPlayersInTeam(team)
    if not (humanCountCache[team] ~= nil) then
        local humans = 0
        local bots = 0
        for ____, playerdId in ipairs(GetTeamPlayers(team)) do
            if IsPlayerBot(playerdId) then
                bots = bots + 1
            else
                humans = humans + 1
            end
        end
        humanCountCache[team] = {humans, bots}
    end
    return humanCountCache[team][1], humanCountCache[team][2]
end
function ____exports.GetNearbyAllyAverageHpPercent(bot, radius)
    local sum = 0
    local cnt = 0
    do
        local i = 1
        while i <= 5 do
            local ally = GetTeamMember(i)
            if ally and ally:IsAlive() and GetUnitToUnitDistance(ally, bot) <= radius then
                sum = sum + ally:GetHealth() / ally:GetMaxHealth()
                cnt = cnt + 1
            end
            i = i + 1
        end
    end
    return cnt > 0 and sum / cnt or 0
end
function ____exports.IsWithoutSpellShield(npcEnemy)
    return not npcEnemy:HasModifier("modifier_item_sphere_target") and not npcEnemy:HasModifier("modifier_antimage_spell_shield") and not npcEnemy:HasModifier("modifier_item_lotus_orb_active")
end
function ____exports.CountBackpackEmptySpace(bot)
    local count = 3
    for ____, slot in ipairs({6, 7, 8}) do
        if bot:GetItemInSlot(slot) ~= nil then
            count = count - 1
        end
    end
    return count
end
function ____exports.AbilityBehaviorHasFlag(behavior, flag)
    return bit.band(behavior, flag) == flag
end
function ____exports.RecentlyTookDamage(bot, delta)
    return bot:WasRecentlyDamagedByAnyHero(delta) or bot:WasRecentlyDamagedByTower(delta) or bot:WasRecentlyDamagedByCreep(delta)
end
function ____exports.IsUnitWithName(unit, name)
    return __TS__StringIncludes(
        unit:GetUnitName(),
        name
    )
end
function ____exports.IsBear(unit)
    return ____exports.IsUnitWithName(unit, "lone_druid_bear")
end
function ____exports.TimeNeedToHealHP(bot)
    local r = bot:GetHealthRegen()
    return r > 0 and (bot:GetMaxHealth() - bot:GetHealth()) / r or math.huge
end
function ____exports.TimeNeedToHealMP(bot)
    local r = bot:GetManaRegen()
    return r > 0 and (bot:GetMaxMana() - bot:GetMana()) / r or math.huge
end
function ____exports.HasAnyEffect(unit, ...)
    local effects = {...}
    return __TS__ArraySome(
        effects,
        function(____, effect) return unit:HasModifier(effect) end
    )
end
function ____exports.IsModeTurbo()
    if GetGameMode and GetGameMode() == 23 then
        return true
    end
    for ____, u in ipairs(GetUnitList(UnitType.Allies)) do
        if u and u:GetUnitName() == "npc_dota_courier" and u:GetCurrentMovementSpeed() == 1100 then
            return true
        end
    end
    return false
end
function ____exports.GetLoneDruid(bot)
    local res = LoneDruid[bot:GetPlayerID()]
    if res == nil then
        LoneDruid[bot:GetPlayerID()] = {}
        res = LoneDruid[bot:GetPlayerID()]
    end
    return res
end
IsHumanPlayerInTeamCache = {[Team.Radiant] = nil, [Team.Dire] = nil}
function ____exports.IsHumanPlayerInAnyTeam()
    return ____exports.IsHumanPlayerInTeam(Team.Radiant) or ____exports.IsHumanPlayerInTeam(Team.Dire)
end
--- Get the enemy hero by player id.
-- 
-- @param id - The player id to check.
-- @returns The enemy hero if found, null otherwise.
function ____exports.GetEnemyHeroByPlayerId(id)
    for ____, hero in ipairs(GetUnitList(UnitType.EnemyHeroes)) do
        if ____exports.IsValidHero(hero) and hero:GetPlayerID() == id then
            return hero
        end
    end
    return nil
end
--- Check if the unit is truely invisible.
-- 
-- @param unit - The unit to check.
-- @returns True if the unit is truely invisible, false otherwise.
function ____exports.IsTruelyInvisible(unit)
    return unit:IsInvisible() and not unit:HasModifier("modifier_item_dustofappearance") and not ____exports.RecentlyTookDamage(unit, 1.5)
end
--- Check if the unit has a modifier containing a specific name.
-- 
-- @param unit - The unit to check.
-- @param name - The name to check.
-- @returns True if the unit has a modifier containing the name, false otherwise.
function ____exports.HasModifierContainsName(unit, name)
    if not ____exports.IsValidUnit(unit) then
        return false
    end
    local modifierCount = unit:NumModifiers()
    do
        local i = 0
        while i < modifierCount do
            local modifierName = unit:GetModifierName(i)
            if (string.find(modifierName, name, nil, true) or 0) - 1 > -1 then
                return true
            end
            i = i + 1
        end
    end
    return false
end
--- Get the number of alive heroes.
-- 
-- @param bEnemy - Whether to count enemy heroes.
-- @returns The number of alive heroes.
function ____exports.GetNumOfAliveHeroes(bEnemy)
    local count = 0
    local nTeam = GetTeam()
    if bEnemy then
        nTeam = GetOpposingTeam()
    end
    for ____, playerdId in ipairs(GetTeamPlayers(nTeam)) do
        if IsHeroAlive(playerdId) then
            count = count + 1
        end
    end
    return count
end
--- Count the missing enemy heroes.
-- 
-- @returns The number of missing enemy heroes.
function ____exports.CountMissingEnemyHeroes()
    local count = 0
    for ____, playerdId in ipairs(GetTeamPlayers(GetOpposingTeam())) do
        do
            local __continue68
            repeat
                if IsHeroAlive(playerdId) then
                    local lastSeenInfo = GetHeroLastSeenInfo(playerdId)
                    if lastSeenInfo ~= nil and lastSeenInfo[1] ~= nil then
                        local firstInfo = lastSeenInfo[1]
                        if firstInfo.time_since_seen >= 2.5 then
                            count = count + 1
                            __continue68 = true
                            break
                        end
                    end
                end
                __continue68 = true
            until true
            if not __continue68 then
                break
            end
        end
    end
    return count
end
--- Find an ally with at least a certain distance away from a bot.
-- 
-- @param bot - The bot to check.
-- @param nDistance - The minimum distance to check.
-- @returns The ally if found, null otherwise.
function ____exports.FindAllyWithAtLeastDistanceAway(bot, nDistance)
    if bot:GetTeam() ~= GetTeam() then
        print("[ERROR] Wrong usage of the method")
        return nil
    end
    do
        local i = 1
        while i <= 5 do
            local teamMember = GetTeamMember(i)
            if teamMember ~= nil and teamMember:IsAlive() and GetUnitToUnitDistance(teamMember, bot) >= nDistance then
                return teamMember
            end
            i = i + 1
        end
    end
    return nil
end
--- Get the last seen enemy ids near a location.
-- 
-- @param vLoc - The location to check.
-- @param nDistance - The distance to check.
-- @returns An array of enemy ids.
function ____exports.GetLastSeenEnemyIdsNearLocation(vLoc, nDistance)
    local enemies = {}
    for ____, playerdId in ipairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(playerdId) then
            local lastSeenInfo = GetHeroLastSeenInfo(playerdId)
            if lastSeenInfo ~= nil and lastSeenInfo[1] ~= nil then
                local firstInfo = lastSeenInfo[1]
                if GetLocationToLocationDistance(firstInfo.location, vLoc) <= nDistance and firstInfo.time_since_seen <= 3 then
                    enemies[#enemies + 1] = playerdId
                end
            end
        end
    end
    enemies = __TS__ArrayConcat(
        enemies,
        ____exports.GetEnemyIdsInTpToLocation(vLoc, nDistance)
    )
    return enemies
end
--- Get the ally ids in teleport to a location.
-- 
-- @param vLoc - The location to check.
-- @param nDistance - The distance to check.
-- @returns An array of ally ids.
function ____exports.GetAllyIdsInTpToLocation(vLoc, nDistance)
    local allies = {}
    for ____, tp in ipairs(GetIncomingTeleports()) do
        if tp ~= nil and GetLocationToLocationDistance(vLoc, tp.location) <= nDistance and IsTeamPlayer(tp.playerid) then
            allies[#allies + 1] = tp.playerid
        end
    end
    return allies
end
--- Check if the ability is valid.
-- 
-- @param ability - The ability to check.
-- @returns True if the ability is valid, false otherwise.
function ____exports.IsValidAbility(ability)
    if ability == nil or ability:IsNull() or ability:GetName() == "" or ability:IsHidden() or not ability:IsTrained() or not ability:IsActivated() then
        return false
    end
    return true
end
--- Check if the bot has a critical spell with a cooldown greater than nDuration.
-- 
-- @param bot - The bot to check.
-- @param nDuration - The duration to check against.
-- @returns True if the bot has a critical spell with a cooldown greater than nDuration, false otherwise.
function ____exports.HasCriticalSpellWithCooldown(bot, nDuration)
    local heroName = bot:GetUnitName()
    if ImportantSpells[heroName] ~= nil then
        local ability = bot:GetAbilityByName(ImportantSpells[heroName][1])
        if ____exports.IsValidAbility(ability) and ability:GetCooldownTimeRemaining() > nDuration then
            return true
        end
    end
    return false
end
--- Get an item from the bot's active inventory.
-- 
-- @param bot - The bot to check.
-- @param itemName - The name of the item to get.
-- @returns The item if found, null otherwise.
function ____exports.GetItem(bot, itemName)
    return ____exports.GetItemFromCountedInventory(bot, itemName, 6)
end
--- Get an item from the bot's full inventory.
-- 
-- @param bot - The bot to check.
-- @param itemName - The name of the item to get.
-- @returns The item if found, null otherwise.
function ____exports.GetItemFromFullInventory(bot, itemName)
    return ____exports.GetItemFromCountedInventory(bot, itemName, 16)
end
--- Check if the team has a member with a critical spell in cooldown when the bot walks & arrives to the location.
-- 
-- @param targetLoc - The location to check.
-- @returns True if the team has a member with a critical spell in cooldown, false otherwise.
function ____exports.HasTeamMemberWithCriticalSpellInCooldown(targetLoc)
    do
        local i = 1
        while i <= 5 do
            local teamMember = GetTeamMember(i)
            if teamMember ~= nil and teamMember:IsAlive() then
                local nDuration = GetUnitToLocationDistance(teamMember, targetLoc) / teamMember:GetCurrentMovementSpeed()
                if ____exports.HasCriticalSpellWithCooldown(teamMember, nDuration) then
                    return true
                end
            end
            i = i + 1
        end
    end
    return false
end
--- Check if the team has a member with a critical item in cooldown when the bot walks & arrives to the location.
-- 
-- @param targetLoc - The location to check.
-- @returns True if the team has a member with a critical item in cooldown, false otherwise.
function ____exports.HasTeamMemberWithCriticalItemInCooldown(targetLoc)
    do
        local i = 1
        while i <= 5 do
            local teamMember = GetTeamMember(i)
            if teamMember ~= nil and teamMember:IsAlive() then
                local nDuration = GetUnitToLocationDistance(teamMember, targetLoc) / teamMember:GetCurrentMovementSpeed()
                for ____, itemName in ipairs(ImportantItems) do
                    local item = ____exports.GetItem(teamMember, itemName)
                    if item and item:GetCooldownTimeRemaining() > nDuration then
                        return true
                    end
                end
            end
            i = i + 1
        end
    end
    return false
end
return ____exports
