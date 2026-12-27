--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ArrayForEach(self, callbackFn, thisArg)
    for i = 1, #self do
        callbackFn(thisArg, self[i], i - 1, self)
    end
end
-- End of Lua Library inline imports
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local UnitType = ____dota.UnitType
local Team = ____dota.Team
local ____map_data = require(GetScriptDirectory().."/FunLib/site/map_data")
local visionRad = ____map_data.visionRad
local trueSightRad = ____map_data.trueSightRad
local RADIANT_T1TOPFALL = ____map_data.RADIANT_T1TOPFALL
local RADIANT_T1MIDFALL = ____map_data.RADIANT_T1MIDFALL
local RADIANT_T1BOTFALL = ____map_data.RADIANT_T1BOTFALL
local RADIANT_MANDATE1 = ____map_data.RADIANT_MANDATE1
local RADIANT_MANDATE2 = ____map_data.RADIANT_MANDATE2
local DIRE_T1TOPFALL = ____map_data.DIRE_T1TOPFALL
local DIRE_T1MIDFALL = ____map_data.DIRE_T1MIDFALL
local DIRE_T1BOTFALL = ____map_data.DIRE_T1BOTFALL
local DIRE_MANDATE1 = ____map_data.DIRE_MANDATE1
local DIRE_MANDATE2 = ____map_data.DIRE_MANDATE2
local RADIANT_AGGRESSIVETOP = ____map_data.RADIANT_AGGRESSIVETOP
local RADIANT_AGGRESSIVEMID1 = ____map_data.RADIANT_AGGRESSIVEMID1
local RADIANT_AGGRESSIVEMID2 = ____map_data.RADIANT_AGGRESSIVEMID2
local RADIANT_AGGRESSIVEBOT = ____map_data.RADIANT_AGGRESSIVEBOT
local DIRE_AGGRESSIVETOP = ____map_data.DIRE_AGGRESSIVETOP
local DIRE_AGGRESSIVEMID1 = ____map_data.DIRE_AGGRESSIVEMID1
local DIRE_AGGRESSIVEMID2 = ____map_data.DIRE_AGGRESSIVEMID2
local DIRE_AGGRESSIVEBOT = ____map_data.DIRE_AGGRESSIVEBOT
local WardSpotTowerFallRadiant = ____map_data.WardSpotTowerFallRadiant
local WardSpotTowerFallDire = ____map_data.WardSpotTowerFallDire
local nWatchTower_1 = ____map_data.nWatchTower_1
local nWatchTower_2 = ____map_data.nWatchTower_2
local nWatchTowerList = ____map_data.nWatchTowerList
local nTowerList = ____map_data.nTowerList
____exports.GetNearestWatchTower = function(bot)
    if GetUnitToUnitDistance(bot, nWatchTower_1) < GetUnitToUnitDistance(bot, nWatchTower_2) then
        return nWatchTower_1
    end
    return nWatchTower_2
end
____exports.GetAllWatchTower = function()
    return nWatchTowerList
end
____exports.GetMandatorySpot = function()
    local MandatorySpotRadiant = {RADIANT_MANDATE1, RADIANT_MANDATE2}
    local MandatorySpotDire = {DIRE_MANDATE1, DIRE_MANDATE2}
    if DotaTime() < 2 * 60 then
        return GetTeam() == Team.Radiant and ({RADIANT_MANDATE1}) or ({DIRE_MANDATE2})
    end
    if DotaTime() > 12 * 60 then
        return GetTeam() == Team.Radiant and ({
            RADIANT_MANDATE1,
            RADIANT_MANDATE2,
            RADIANT_T1TOPFALL,
            RADIANT_T1MIDFALL,
            RADIANT_T1BOTFALL
        }) or ({
            DIRE_MANDATE1,
            DIRE_MANDATE2,
            DIRE_T1TOPFALL,
            DIRE_T1MIDFALL,
            DIRE_T1BOTFALL
        })
    end
    return GetTeam() == Team.Radiant and MandatorySpotRadiant or MandatorySpotDire
end
____exports.GetWardSpotWhenTowerFall = function()
    local wardSpot = {}
    do
        local i = 0
        while i < #nTowerList do
            local tower = GetTower(
                GetTeam(),
                nTowerList[i + 1]
            )
            if not tower then
                wardSpot[#wardSpot + 1] = GetTeam() == Team.Radiant and WardSpotTowerFallRadiant[i + 1] or WardSpotTowerFallDire[i + 1]
            end
            i = i + 1
        end
    end
    return wardSpot
end
____exports.GetAggressiveSpot = function()
    local AggressiveDire = {DIRE_AGGRESSIVETOP, DIRE_AGGRESSIVEMID1, DIRE_AGGRESSIVEMID2, DIRE_AGGRESSIVEBOT}
    local AggressiveRadiant = {RADIANT_AGGRESSIVETOP, RADIANT_AGGRESSIVEMID1, RADIANT_AGGRESSIVEMID2, RADIANT_AGGRESSIVEBOT}
    return GetTeam() == Team.Radiant and AggressiveRadiant or AggressiveDire
end
____exports.GetItemWard = function(bot)
    do
        local i = 0
        while i < 9 do
            local item = bot:GetItemInSlot(i)
            if item and (item:GetName() == "item_ward_observer" or item:GetName() == "item_ward_sentry" or item:GetName() == "item_ward_dispenser") then
                return item
            end
            i = i + 1
        end
    end
    return nil
end
____exports.GetAvailableSpot = function(bot)
    local temp = {}
    if DotaTime() < 38 * 60 then
        __TS__ArrayForEach(
            ____exports.GetMandatorySpot(),
            function(____, s)
                if not ____exports.IsCloseToAvailableWard(s) then
                    temp[#temp + 1] = s
                end
            end
        )
    end
    __TS__ArrayForEach(
        ____exports.GetWardSpotWhenTowerFall(),
        function(____, s)
            if not ____exports.IsCloseToAvailableWard(s) then
                temp[#temp + 1] = s
            end
        end
    )
    if DotaTime() > 10 * 60 then
        __TS__ArrayForEach(
            ____exports.GetAggressiveSpot(),
            function(____, s)
                if GetUnitToLocationDistance(bot, s) <= 1200 and not ____exports.IsCloseToAvailableWard(s) then
                    temp[#temp + 1] = s
                end
            end
        )
    end
    return temp
end
____exports.IsCloseToAvailableWard = function(wardLoc)
    local WardList = GetUnitList(UnitType.AlliedWards)
    for ____, ward in ipairs(WardList) do
        if ____exports.IsObserver(ward) and GetUnitToLocationDistance(ward, wardLoc) <= visionRad then
            return true
        end
    end
    return false
end
____exports.IsLocationHaveTrueSight = function(vLocation)
    local WardList = GetUnitList(UnitType.AlliedWards)
    for ____, ward in ipairs(WardList) do
        if ____exports.IsSentry(ward) and GetUnitToLocationDistance(ward, vLocation) <= trueSightRad then
            return true
        end
    end
    local nearbyTowers = GetBot():GetNearbyTowers(1600, false)
    for ____, tower in ipairs(nearbyTowers) do
        if GetUnitToLocationDistance(tower, vLocation) < trueSightRad then
            return true
        end
    end
    return false
end
____exports.GetClosestSpot = function(bot, spotList)
    local closestSpot = nil
    local closestDist = 100000
    for ____, spot in ipairs(spotList) do
        local dist = GetUnitToLocationDistance(bot, spot)
        if dist < closestDist then
            closestDist = dist
            closestSpot = spot
        end
    end
    return closestSpot, closestDist
end
____exports.IsObserver = function(ward)
    return ward:GetUnitName() == "npc_dota_observer_wards"
end
____exports.IsSentry = function(ward)
    return ward:GetUnitName() == "npc_dota_sentry_wards"
end
return ____exports
