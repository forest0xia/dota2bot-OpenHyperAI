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
    // NOTE: GetTeamMember expects 1..5 team slot index, NOT playerID (Dire playerIDs are 5..9!).
    let allyCount = 0;
    for (let i = 1; i <= 5; i++) {
        const ally = GetTeamMember(i);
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

    // Laning phase only: avoid switching into deep enemy-side jungle camps (mid-game invasion governed by ControlZone)
    if (IsEnemyCamp(camp) && DotaTime() < (IsModeTurbo() ? 6 * 60 : 10 * 60) && allyCount <= 1) {
        return true;
    }

    return false;
};

export const IsAncientCamp = function (camp: any): boolean {
    if (!camp) return false;
    const t = camp.cattr ? camp.cattr.type : camp.type;
    return t === "ancient";
};

export const IsSmallCamp = function (camp: any): boolean {
    if (!camp) return false;
    const t = camp.cattr ? camp.cattr.type : camp.type;
    return t === "small";
};

export const IsMediumCamp = function (camp: any): boolean {
    if (!camp) return false;
    const t = camp.cattr ? camp.cattr.type : camp.type;
    return t === "medium";
};

export const IsLargeCamp = function (camp: any): boolean {
    if (!camp) return false;
    const t = camp.cattr ? camp.cattr.type : camp.type;
    return t === "large";
};

export const RefreshCamp = function (_bot: Unit): LuaMultiReturn<[any[], number]> {
    // Populate ALL neutral camps in the shared team-wide table so a low-level support
    // ticking first at :01 never strips enemy/ancient/large camps from higher-level cores!
    // Per-bot eligibility (level, damage, Control Zone, danger) is enforced in each picker.
    const camps = GetNeutralSpawners();
    const allCampList: any[] = [];

    for (const aCamp of Object.values(camps)) {
        const camp = aCamp as any;
        allCampList.push({ idx: camp.idx, cattr: camp });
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
    let fallbackDist = 15000;
    let fallbackCamp: any | null = null;
    const botLevel = bot.GetLevel();
    const botDmg = bot.GetAttackDamage();

    for (const camp of availableCampList) {
        if (!camp || !camp.cattr || !camp.cattr.location) continue;
        if (botLevel < 10 && IsAncientCamp(camp)) continue;
        if ((botLevel <= 6 || botDmg <= 70) && (IsLargeCamp(camp) || IsAncientCamp(camp))) continue;
        const isEnemy = IsEnemyCamp(camp);
        if (isEnemy && (botLevel < 8 || IsCampDangerous(bot, camp))) continue;

        let dist = GetUnitToLocationDistance(bot, camp.cattr.location);
        if (isEnemy) dist *= 1.5;

        if (dist < fallbackDist) {
            fallbackDist = dist;
            fallbackCamp = camp;
        }
        if (IsTheClosestOne(bot, camp.cattr.location) && dist < minDist) {
            minDist = dist;
            closestCamp = camp;
        }
    }

    return closestCamp || fallbackCamp;
};

export const IsTheClosestOne = function (bot: Unit, loc: Vector): boolean {
    let minDist = GetUnitToLocationDistance(bot, loc);
    let closestMember = bot;
    const myPos = GetPosition(bot);

    for (let i = 1; i <= 5; i++) {
        const member = GetTeamMember(i);
        if (member && member.IsAlive() && member.GetActiveMode() === BotMode.Farm) {
            // Pos 1/2 carries only yield a camp to another Pos 1/2 core (or human), never to a Pos 3/4/5!
            if (myPos <= 2 && member.IsBot() && GetPosition(member) > 2) continue;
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
    return DotaTime() < (IsModeTurbo() ? 6 * 60 : 10 * 60);
};
