import { Unit, UnitType, Vector, Tower, Rune, Shop } from "bots/ts_libs/dota";
import { GetLocationToLocationDistance, GetOffsetLocationTowardsTargetLocation } from "bots/FunLib/utils";

export const visionRad = 2000; //--假眼查重范围
export const trueSightRad = 1000; //--真眼查重范围

export const RADIANT_RUNE_WARD = Vector(2606, -1547, 0);

export const RADIANT_T3TOPFALL = Vector(-6600.0, -3072.0, 0.0); //--高地防御眼
export const RADIANT_T3MIDFALL = Vector(-4314.0, -3887.0, 0.0);
export const RADIANT_T3BOTFALL = Vector(-3586.0, -6131.0, 0.0);

export const RADIANT_T2TOPFALL = Vector(-4345, -1018, 663); //--二塔野区高台
export const RADIANT_T2MIDFALL = Vector(1283, -5109, 655); //--天辉下路野区高台
export const RADIANT_T2BOTFALL = Vector(-514, -3321, 655); //--下路野区内高台

export const RADIANT_T1TOPFALL = Vector(-4089, 1544, 535); //--天辉上路野区高台
export const RADIANT_T1MIDFALL = Vector(2818, -3047, 655); //--下方河道野区高台
export const RADIANT_T1BOTFALL = Vector(5253, -4844, 0); //--下路野区十字路口

export const RADIANT_MANDATE1 = Vector(-1243, -200, 0); //---天辉中路河道眼
export const RADIANT_MANDATE2 = RADIANT_RUNE_WARD; //---天辉看符眼

//---DIRE WARDING SPOT
export const DIRE_RUNE_WARD = Vector(2606, -1547, 0);

export const DIRE_T3TOPFALL = Vector(3087.0, 5690.0, 0.0);
export const DIRE_T3MIDFALL = Vector(4024.0, 3445.0, 0.0);
export const DIRE_T3BOTFALL = Vector(6354.0, 2606.0, 0.0);

export const DIRE_T2TOPFALL = Vector(514, 4107, 655); //--夜魇上路野区高台
export const DIRE_T2MIDFALL = Vector(2047, -769, 655); //--夜魇中路河道野区入口
export const DIRE_T2BOTFALL = Vector(4620, 788, 655); //--夜魇下路高台

export const DIRE_T1TOPFALL = Vector(-3180, 3260, 256); //--夜魇上路野区河道路口(avoid 7.42 camp box near -2596,3850)
export const DIRE_T1MIDFALL = Vector(-760, 2053, 655); //--夜魇中路一塔野区入口高台
export const DIRE_T1BOTFALL = Vector(5122, -1930, 527); //--夜魇下路一塔高台

export const DIRE_MANDATE1 = DIRE_RUNE_WARD; //--夜魇看符眼
export const DIRE_MANDATE2 = Vector(-463, 447, 0); //--夜魇中路河道眼

export const RADIANT_AGGRESSIVETOP = DIRE_T2TOPFALL; //--夜魇上路野区高台
export const RADIANT_AGGRESSIVEMID1 = DIRE_T1MIDFALL; //--夜魇中路一塔野区入口高台
export const RADIANT_AGGRESSIVEMID2 = DIRE_T2MIDFALL; //--夜魇中路河道野区入口
export const RADIANT_AGGRESSIVEBOT = DIRE_T2BOTFALL; //--夜魇下路高台

export const DIRE_AGGRESSIVETOP = RADIANT_T1TOPFALL; //--天辉上路野区高台
export const DIRE_AGGRESSIVEMID1 = RADIANT_T2TOPFALL; //--天辉二塔野区高台
export const DIRE_AGGRESSIVEMID2 = RADIANT_T2MIDFALL; //--天辉下路野区高台
export const DIRE_AGGRESSIVEBOT = RADIANT_T2BOTFALL; //--天辉下路野区内高台

export const WardSpotTowerFallRadiant = [
    RADIANT_T1TOPFALL,
    RADIANT_T1MIDFALL,
    RADIANT_T1BOTFALL,
    RADIANT_T2TOPFALL,
    RADIANT_T2MIDFALL,
    RADIANT_T2BOTFALL,
    RADIANT_T3TOPFALL,
    RADIANT_T3MIDFALL,
    RADIANT_T3BOTFALL,
];

export const WardSpotTowerFallDire = [
    DIRE_T1TOPFALL,
    DIRE_T1MIDFALL,
    DIRE_T1BOTFALL,
    DIRE_T2TOPFALL,
    DIRE_T2MIDFALL,
    DIRE_T2BOTFALL,
    DIRE_T3TOPFALL,
    DIRE_T3MIDFALL,
    DIRE_T3BOTFALL,
];

export const CStackLoc = [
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
    Vector(4136, -1753, 0),
];

export let nWatchTower_1: Unit | null = null;
export let nWatchTower_2: Unit | null = null;

const allUnitList = GetUnitList(UnitType.All);

for (const v of allUnitList) {
    if (v.GetUnitName() === "#DOTA_OutpostName_North" || v.GetUnitName() === "#DOTA_OutpostName_South") {
        if (nWatchTower_1 === null) {
            nWatchTower_1 = v;
        } else {
            nWatchTower_2 = v;
        }
    }
}

export const nWatchTowerList = [nWatchTower_1, nWatchTower_2];

export const nTowerList = [Tower.Top1, Tower.Mid1, Tower.Bot1, Tower.Top2, Tower.Mid2, Tower.Bot2, Tower.Top3, Tower.Mid3, Tower.Bot3, Tower.Base1, Tower.Base2];

export const nRuneList = [
    Rune.Power1, //--上
    Rune.Power2, //--下
    Rune.Bounty1, //--天辉上  --天辉神秘符
    Rune.Bounty2, //--夜魇下  --天辉优势路符
    // RUNE_BOUNTY_3, 	--天辉下 --夜魇神秘符
    // RUNE_BOUNTY_4, 	--夜魇上 --夜魇优势路符
];

export const nShopList = [
    Shop.Home, //--家里商店
    Shop.Side, //--天辉下路商店
    Shop.Side2, //--夜魇上路商店
    Shop.Secret, //--天辉上路神秘
    Shop.Secret2, //--夜魇下路神秘
];

export const top_power_rune = Vector(-1640, 1112, 41);
export const bot_power_rune = Vector(1180, -1216, 57);

export const roshan = Vector(2860, -2765, 64); // 7.42: Roshan default (day) pit is Dire side

export const dire_ancient = Vector(5528, 5000, 248);
export const radiant_ancient = Vector(-5920, -5352, 240);

export const radiant_base = Vector(-7200, -6666, 0);
export const dire_base = Vector(6868, 6306, 377);

export const GetDistance = function (s: Vector, t: Vector): number {
    return GetLocationToLocationDistance(s, t);
};

export const GetXUnitsTowardsLocation = function (hUnit: Unit, vLocation: Vector, nDistance: number): Vector {
    return GetOffsetLocationTowardsTargetLocation(hUnit.GetLocation(), vLocation, nDistance);
};
