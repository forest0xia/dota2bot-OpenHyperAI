--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local UnitType = ____dota.UnitType
local Tower = ____dota.Tower
local Rune = ____dota.Rune
local Shop = ____dota.Shop
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local GetLocationToLocationDistance = ____utils.GetLocationToLocationDistance
local GetOffsetLocationTowardsTargetLocation = ____utils.GetOffsetLocationTowardsTargetLocation
____exports.visionRad = 2000
____exports.trueSightRad = 1000
____exports.RADIANT_RUNE_WARD = Vector(2606, -1547, 0)
____exports.RADIANT_T3TOPFALL = Vector(-6600, -3072, 0)
____exports.RADIANT_T3MIDFALL = Vector(-4314, -3887, 0)
____exports.RADIANT_T3BOTFALL = Vector(-3586, -6131, 0)
____exports.RADIANT_T2TOPFALL = Vector(-4345, -1018, 663)
____exports.RADIANT_T2MIDFALL = Vector(1283, -5109, 655)
____exports.RADIANT_T2BOTFALL = Vector(-514, -3321, 655)
____exports.RADIANT_T1TOPFALL = Vector(-4089, 1544, 535)
____exports.RADIANT_T1MIDFALL = Vector(2818, -3047, 655)
____exports.RADIANT_T1BOTFALL = Vector(5253, -4844, 0)
____exports.RADIANT_MANDATE1 = Vector(-1243, -200, 0)
____exports.RADIANT_MANDATE2 = ____exports.RADIANT_RUNE_WARD
____exports.DIRE_RUNE_WARD = Vector(2606, -1547, 0)
____exports.DIRE_T3TOPFALL = Vector(3087, 5690, 0)
____exports.DIRE_T3MIDFALL = Vector(4024, 3445, 0)
____exports.DIRE_T3BOTFALL = Vector(6354, 2606, 0)
____exports.DIRE_T2TOPFALL = Vector(514, 4107, 655)
____exports.DIRE_T2MIDFALL = Vector(2047, -769, 655)
____exports.DIRE_T2BOTFALL = Vector(4620, 788, 655)
____exports.DIRE_T1TOPFALL = Vector(-3180, 3260, 256)
____exports.DIRE_T1MIDFALL = Vector(-760, 2053, 655)
____exports.DIRE_T1BOTFALL = Vector(5122, -1930, 527)
____exports.DIRE_MANDATE1 = ____exports.DIRE_RUNE_WARD
____exports.DIRE_MANDATE2 = Vector(-463, 447, 0)
____exports.RADIANT_AGGRESSIVETOP = ____exports.DIRE_T2TOPFALL
____exports.RADIANT_AGGRESSIVEMID1 = ____exports.DIRE_T1MIDFALL
____exports.RADIANT_AGGRESSIVEMID2 = ____exports.DIRE_T2MIDFALL
____exports.RADIANT_AGGRESSIVEBOT = ____exports.DIRE_T2BOTFALL
____exports.DIRE_AGGRESSIVETOP = ____exports.RADIANT_T1TOPFALL
____exports.DIRE_AGGRESSIVEMID1 = ____exports.RADIANT_T2TOPFALL
____exports.DIRE_AGGRESSIVEMID2 = ____exports.RADIANT_T2MIDFALL
____exports.DIRE_AGGRESSIVEBOT = ____exports.RADIANT_T2BOTFALL
____exports.WardSpotTowerFallRadiant = {
    ____exports.RADIANT_T1TOPFALL,
    ____exports.RADIANT_T1MIDFALL,
    ____exports.RADIANT_T1BOTFALL,
    ____exports.RADIANT_T2TOPFALL,
    ____exports.RADIANT_T2MIDFALL,
    ____exports.RADIANT_T2BOTFALL,
    ____exports.RADIANT_T3TOPFALL,
    ____exports.RADIANT_T3MIDFALL,
    ____exports.RADIANT_T3BOTFALL
}
____exports.WardSpotTowerFallDire = {
    ____exports.DIRE_T1TOPFALL,
    ____exports.DIRE_T1MIDFALL,
    ____exports.DIRE_T1BOTFALL,
    ____exports.DIRE_T2TOPFALL,
    ____exports.DIRE_T2MIDFALL,
    ____exports.DIRE_T2BOTFALL,
    ____exports.DIRE_T3TOPFALL,
    ____exports.DIRE_T3MIDFALL,
    ____exports.DIRE_T3BOTFALL
}
____exports.CStackLoc = {
    Vector(1854, -4469, 0),
    Vector(-720, -8040, 0),
    Vector(3471, -5841, 0),
    Vector(5153, -3620, 0),
    Vector(-1846, -2996, 0),
    Vector(-4961, 559, 0),
    Vector(-7950, -2180, 0),
    Vector(-3146, 702, 0),
    Vector(-2415, -8050, 0),
    Vector(660, 2300, 0),
    Vector(7580, -120, 0),
    Vector(482, 4723, 0),
    Vector(3173, -861, 0),
    Vector(-4228, 7790, 0),
    Vector(-4353, 4842, 0),
    Vector(2016, 7550, 0),
    Vector(-922, 4299, 0),
    Vector(4136, -1753, 0)
}
____exports.nWatchTower_1 = nil
____exports.nWatchTower_2 = nil
local allUnitList = GetUnitList(UnitType.All)
for ____, v in ipairs(allUnitList) do
    if v:GetUnitName() == "#DOTA_OutpostName_North" or v:GetUnitName() == "#DOTA_OutpostName_South" then
        if ____exports.nWatchTower_1 == nil then
            ____exports.nWatchTower_1 = v
        else
            ____exports.nWatchTower_2 = v
        end
    end
end
____exports.nWatchTowerList = {____exports.nWatchTower_1, ____exports.nWatchTower_2}
____exports.nTowerList = {
    Tower.Top1,
    Tower.Mid1,
    Tower.Bot1,
    Tower.Top2,
    Tower.Mid2,
    Tower.Bot2,
    Tower.Top3,
    Tower.Mid3,
    Tower.Bot3,
    Tower.Base1,
    Tower.Base2
}
____exports.nRuneList = {Rune.Power1, Rune.Power2, Rune.Bounty1, Rune.Bounty2}
____exports.nShopList = {
    Shop.Home,
    Shop.Side,
    Shop.Side2,
    Shop.Secret,
    Shop.Secret2
}
____exports.top_power_rune = Vector(-1640, 1112, 41)
____exports.bot_power_rune = Vector(1180, -1216, 57)
____exports.roshan = Vector(2860, -2765, 64)
____exports.dire_ancient = Vector(5528, 5000, 248)
____exports.radiant_ancient = Vector(-5920, -5352, 240)
____exports.radiant_base = Vector(-7200, -6666, 0)
____exports.dire_base = Vector(6868, 6306, 377)
____exports.GetDistance = function(s, t)
    return GetLocationToLocationDistance(s, t)
end
____exports.GetXUnitsTowardsLocation = function(hUnit, vLocation, nDistance)
    return GetOffsetLocationTowardsTargetLocation(
        hUnit:GetLocation(),
        vLocation,
        nDistance
    )
end
return ____exports
