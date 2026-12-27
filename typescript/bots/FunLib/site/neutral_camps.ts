import { BotMode, Tower, Unit, Vector } from "bots/ts_libs/dota";
import { GetLocationToLocationDistance, IsModeTurbo } from "bots/FunLib/utils";
import { CStackLoc } from "./map_data";

export const GetCampMoveToStack = function (id: number): Vector {
    return CStackLoc[id];
};

export const GetCampStackTime = function (camp: any): number {
    if (camp.cattr.speed === "fast") {
        return 56;
    } else if (camp.cattr.speed === "slow") {
        return 55;
    }
    return 56;
};

export const IsEnemyCamp = function (camp: any): boolean {
    if (!camp) return false;
    const campTeam = camp.cattr ? camp.cattr.team : camp.team;
    return campTeam !== GetTeam();
};

export const IsCampDangerous = function (bot: Unit, camp: any): boolean {
    if (!bot || !camp) return false;
    const attr = camp.cattr || camp;
    const loc: Vector | undefined = attr.location;
    if (!loc) return false;

    const myTeam = GetTeam();
    const enemyTeam = GetOpposingTeam();

    // Never repick into a camp right next to a standing enemy tower
    const towerIds = [
        Tower.Top1,
        Tower.Top2,
        Tower.Top3,
        Tower.Mid1,
        Tower.Mid2,
        Tower.Mid3,
        Tower.Bot1,
        Tower.Bot2,
        Tower.Bot3,
    ];
    for (const tid of towerIds) {
        const t = GetTower(enemyTeam, tid);
        if (t && !t.IsNull() && t.IsAlive() && GetUnitToLocationDistance(t, loc) <= 1050) {
            return true;
        }
    }

    // Count nearby allies vs visible/recently-seen enemies around this camp
    let allyCount = 0;
    for (const pid of GetTeamPlayers(myTeam)) {
        const ally = GetTeamMember(pid);
        if (ally && !ally.IsNull() && ally.IsAlive() && GetUnitToLocationDistance(ally, loc) <= 1300) {
            allyCount += 1;
        }
    }

    let enemyCount = 0;
    for (const pid of GetTeamPlayers(enemyTeam)) {
        if (IsHeroAlive(pid)) {
            const info = GetHeroLastSeenInfo(pid);
            if (info && info[0] && info[0].location && info[0].time_since_seen < 6.0) {
                if (GetLocationToLocationDistance(loc, info[0].location) <= 1300) {
                    enemyCount += 1;
                }
            }
        }
    }
    if (enemyCount > 0 && enemyCount >= allyCount) {
        return true;
    }

    // Early game: avoid switching into deep enemy-side jungle camps
    if (IsEnemyCamp(camp) && DotaTime() < (IsModeTurbo() ? 7 * 60 : 14 * 60) && allyCount <= 1) {
        return true;
    }

    return false;
};

export const IsAncientCamp = function (camp: any): boolean {
    return camp.type === "ancient";
};

export const IsSmallCamp = function (camp: any): boolean {
    return camp.type === "small";
};

export const IsMediumCamp = function (camp: any): boolean {
    return camp.type === "medium";
};

export const IsLargeCamp = function (camp: any): boolean {
    return camp.type === "large";
};

export const RefreshCamp = function (bot: Unit): LuaMultiReturn<[any[], number]> {
    const camps = GetNeutralSpawners();
    const allCampList: any[] = [];
    const botLevel = bot.GetLevel();

    for (const aCamp of Object.values(camps)) {
        const camp = aCamp as any;
        if ((botLevel <= 7 || bot.GetAttackDamage() <= 80) && !IsEnemyCamp(camp) && !IsLargeCamp(camp) && !IsAncientCamp(camp)) {
            allCampList.push({ idx: camp.idx, cattr: camp });
        } else if (botLevel <= 11 && !IsEnemyCamp(camp) && !IsAncientCamp(camp)) {
            allCampList.push({ idx: camp.idx, cattr: camp });
        } else if (botLevel <= 14 && !IsEnemyCamp(camp)) {
            allCampList.push({ idx: camp.idx, cattr: camp });
        } else {
            allCampList.push({ idx: camp.idx, cattr: camp });
        }
    }

    return $multi(allCampList, allCampList.length);
};

export const GetPosition = function (bot: Unit): number {
    if (bot.assignedRole) {
        return bot.assignedRole;
    }
    const [okRole, roleMod] = pcall(require, GetScriptDirectory() + "/FunLib/aba_role");
    if (okRole && roleMod !== null && typeof (roleMod as any).GetPosition === "function") {
        const p = (roleMod as any).GetPosition(bot);
        if (p !== null && p !== undefined) {
            return p;
        }
    }
    return 1;
};

export const IsSpecialFarmer = function (bot: Unit): boolean {
    return GetPosition(bot) === 1;
};

export const IsShouldFarmHero = function (bot: Unit): boolean {
    return GetPosition(bot) <= 3;
};

export const HasArmorReduction = function (nUnit: Unit): boolean {
    return (
        nUnit.HasModifier("modifier_templar_assassin_meld_armor") ||
        nUnit.HasModifier("modifier_item_medallion_of_courage_armor_reduction") ||
        nUnit.HasModifier("modifier_item_solar_crest_armor_reduction") ||
        nUnit.HasModifier("modifier_slardar_amplify_damage")
    );
};

export const GetClosestNeutralSpwan = function (bot: Unit, availableCampList: any[]): any | null {
    let minDist = 15000;
    let closestCamp: any | null = null;

    for (const camp of availableCampList) {
        let dist = GetUnitToLocationDistance(bot, camp.cattr.location);
        if (IsEnemyCamp(camp)) dist *= 1.5;

        if (IsTheClosestOne(bot, camp.cattr.location) && dist < minDist && (bot.GetLevel() >= 10 || !IsAncientCamp(camp))) {
            minDist = dist;
            closestCamp = camp;
        }
    }

    return closestCamp;
};

export const IsTheClosestOne = function (bot: Unit, loc: Vector): boolean {
    let minDist = GetUnitToLocationDistance(bot, loc);
    let closestMember = bot;

    for (const id of GetTeamPlayers(GetTeam())) {
        const member = GetTeamMember(id);
        if (member && member.IsAlive() && member.GetActiveMode() === BotMode.Farm) {
            const memberDist = GetUnitToLocationDistance(member, loc);
            if (memberDist < minDist) {
                minDist = memberDist;
                closestMember = member;
            }
        }
    }

    return closestMember === bot;
};

// --根据地点来刷新阵营
export const UpdateAvailableCamp = function (bot: Unit, preferredCamp: any, availableCampList: any[]): LuaMultiReturn<[any[], any | null]> {
    if (preferredCamp !== null) {
        for (let i = 0; i < availableCampList.length; i++) {
            if (availableCampList[i].cattr.location === preferredCamp.cattr.location || GetUnitToLocationDistance(bot, availableCampList[i].cattr.location) < 500) {
                availableCampList.splice(i, 1);
                return $multi(availableCampList, null);
            }
        }
    }
    return $multi(availableCampList, null);
};

// --根据生物来刷新阵营
let lastCreep: Unit | null = null;
export const UpdateCommonCamp = function (creep: Unit, availableCampList: any[]): any[] {
    if (lastCreep !== creep) {
        lastCreep = creep;
        for (let i = 0; i < availableCampList.length; i++) {
            if (GetUnitToLocationDistance(creep, availableCampList[i].cattr.location) < 500) {
                availableCampList.splice(i, 1);
                return availableCampList;
            }
        }
    }
    return availableCampList;
};

export const GetAroundAllyCount = function (bot: Unit, nRadius: number): number {
    let nCount = 0;
    for (let i = 1; i <= 5; i++) {
        const member = GetTeamMember(i);
        if (member && member.IsAlive() && GetUnitToUnitDistance(bot, member) <= nRadius) {
            nCount += 1;
        }
    }
    return nCount;
};

export const IsInLaningPhase = function (): boolean {
    return DotaTime() < (IsModeTurbo() ? 6 * 60 : 12 * 60);
};
