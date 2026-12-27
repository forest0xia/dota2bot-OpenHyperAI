import { Unit, UnitType, Vector, Team } from "bots/ts_libs/dota";
import {
    visionRad,
    trueSightRad,
    RADIANT_T1TOPFALL,
    RADIANT_T1MIDFALL,
    RADIANT_T1BOTFALL,
    RADIANT_MANDATE1,
    RADIANT_MANDATE2,
    DIRE_T1TOPFALL,
    DIRE_T1MIDFALL,
    DIRE_T1BOTFALL,
    DIRE_MANDATE1,
    DIRE_MANDATE2,
    RADIANT_AGGRESSIVETOP,
    RADIANT_AGGRESSIVEMID1,
    RADIANT_AGGRESSIVEMID2,
    RADIANT_AGGRESSIVEBOT,
    DIRE_AGGRESSIVETOP,
    DIRE_AGGRESSIVEMID1,
    DIRE_AGGRESSIVEMID2,
    DIRE_AGGRESSIVEBOT,
    WardSpotTowerFallRadiant,
    WardSpotTowerFallDire,
    nWatchTower_1,
    nWatchTower_2,
    nWatchTowerList,
    nTowerList,
} from "./map_data";

export const GetNearestWatchTower = function (bot: Unit): Unit | null {
    if (GetUnitToUnitDistance(bot, nWatchTower_1!) < GetUnitToUnitDistance(bot, nWatchTower_2!)) {
        return nWatchTower_1;
    }
    return nWatchTower_2;
};

export const GetAllWatchTower = function (): Array<Unit | null> {
    return nWatchTowerList;
};

export const GetMandatorySpot = function (): Vector[] {
    const MandatorySpotRadiant = [RADIANT_MANDATE1, RADIANT_MANDATE2];
    const MandatorySpotDire = [DIRE_MANDATE1, DIRE_MANDATE2];

    // 2分钟前只插中路线眼
    if (DotaTime() < 2 * 60) {
        return GetTeam() == Team.Radiant ? [RADIANT_MANDATE1] : [DIRE_MANDATE2];
    }

    // 12分钟后加入一塔眼
    if (DotaTime() > 12 * 60) {
        return GetTeam() == Team.Radiant
            ? [RADIANT_MANDATE1, RADIANT_MANDATE2, RADIANT_T1TOPFALL, RADIANT_T1MIDFALL, RADIANT_T1BOTFALL]
            : [DIRE_MANDATE1, DIRE_MANDATE2, DIRE_T1TOPFALL, DIRE_T1MIDFALL, DIRE_T1BOTFALL];
    }

    return GetTeam() == Team.Radiant ? MandatorySpotRadiant : MandatorySpotDire;
};

export const GetWardSpotWhenTowerFall = function (): Vector[] {
    const wardSpot: Vector[] = [];
    for (let i = 0; i < nTowerList.length; i++) {
        const tower = GetTower(GetTeam(), nTowerList[i]);
        if (!tower) {
            wardSpot.push(GetTeam() == Team.Radiant ? WardSpotTowerFallRadiant[i] : WardSpotTowerFallDire[i]);
        }
    }
    return wardSpot;
};

export const GetAggressiveSpot = function (): Vector[] {
    const AggressiveDire = [DIRE_AGGRESSIVETOP, DIRE_AGGRESSIVEMID1, DIRE_AGGRESSIVEMID2, DIRE_AGGRESSIVEBOT];
    const AggressiveRadiant = [RADIANT_AGGRESSIVETOP, RADIANT_AGGRESSIVEMID1, RADIANT_AGGRESSIVEMID2, RADIANT_AGGRESSIVEBOT];

    return GetTeam() === Team.Radiant ? AggressiveRadiant : AggressiveDire;
};

export const GetItemWard = function (bot: Unit): any | null {
    for (let i = 0; i < 9; i++) {
        const item = bot.GetItemInSlot(i);
        if (item && (item.GetName() === "item_ward_observer" || item.GetName() === "item_ward_sentry" || item.GetName() === "item_ward_dispenser")) {
            return item;
        }
    }
    return null;
};

export const GetAvailableSpot = function (bot: Unit): Vector[] {
    const temp: Vector[] = [];

    // 先算必插眼位
    if (DotaTime() < 38 * 60) {
        GetMandatorySpot().forEach((s: any) => {
            if (!IsCloseToAvailableWard(s)) {
                temp.push(s);
            }
        });
    }

    // 再算丢塔后的防御眼位
    GetWardSpotWhenTowerFall().forEach((s: any) => {
        if (!IsCloseToAvailableWard(s)) {
            temp.push(s);
        }
    });

    // 10分钟后计算进攻眼位
    if (DotaTime() > 10 * 60) {
        GetAggressiveSpot().forEach((s: any) => {
            if (GetUnitToLocationDistance(bot, s) <= 1200 && !IsCloseToAvailableWard(s)) {
                temp.push(s);
            }
        });
    }

    return temp;
};

export const IsCloseToAvailableWard = function (wardLoc: Vector): boolean {
    const WardList = GetUnitList(UnitType.AlliedWards);
    for (const ward of WardList) {
        if (IsObserver(ward) && GetUnitToLocationDistance(ward, wardLoc) <= visionRad) {
            return true;
        }
    }
    return false;
};

export const IsLocationHaveTrueSight = function (vLocation: Vector): boolean {
    const WardList = GetUnitList(UnitType.AlliedWards);
    for (const ward of WardList) {
        if (IsSentry(ward) && GetUnitToLocationDistance(ward, vLocation) <= trueSightRad) {
            return true;
        }
    }

    const nearbyTowers = GetBot().GetNearbyTowers(1600, false);
    for (const tower of nearbyTowers) {
        if (GetUnitToLocationDistance(tower, vLocation) < trueSightRad) {
            return true;
        }
    }
    return false;
};

export const GetClosestSpot = function (bot: Unit, spotList: Vector[]): LuaMultiReturn<[Vector | null, number]> {
    let closestSpot: Vector | null = null;
    let closestDist = 100000;

    for (const spot of spotList) {
        const dist = GetUnitToLocationDistance(bot, spot);
        if (dist < closestDist) {
            closestDist = dist;
            closestSpot = spot;
        }
    }

    return $multi(closestSpot, closestDist);
};

export const IsObserver = function (ward: Unit): boolean {
    return ward.GetUnitName() === "npc_dota_observer_wards";
};

export const IsSentry = function (ward: Unit): boolean {
    return ward.GetUnitName() === "npc_dota_sentry_wards";
};
