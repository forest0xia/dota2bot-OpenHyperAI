import { Ping, Unit } from "bots/ts_libs/dota";
import { CachedVarsCleanTime, FrameProcessTime, GameStates } from "./constants";
import { GetLocationToLocationDistance, NewTable } from "./collections";

export function SetFrameProcessTime(bot: Unit): void {
    if (bot.frameProcessTime === null) {
        bot.frameProcessTime = FrameProcessTime + +(math.fmod(bot.GetPlayerID() / 1000, FrameProcessTime / 10) * 3).toFixed(2);
    }
}

export function GetHumanPing(): LuaMultiReturn<[Unit, Ping] | [null, null]> {
    for (const playerId of GetTeamPlayers(GetTeam())) {
        const teamMember = GetTeamMember(playerId);
        if (teamMember !== null && !teamMember.IsBot()) {
            return $multi(teamMember, teamMember.GetMostRecentPing());
        }
    }
    return $multi(null, null);
}

export function IsPingedByAnyPlayer(bot: Unit, pingTimeGap: number, minDistance: number | null, maxDistance: number | null): Ping | null {
    if (!bot.IsAlive()) {
        return null;
    }

    const pings = [];

    minDistance = minDistance || 1500;
    maxDistance = maxDistance || 10000;
    for (const playerId of GetTeamPlayers(GetTeam())) {
        const teamMember = GetTeamMember(playerId);
        if (teamMember === null || teamMember.IsIllusion() || teamMember === bot) {
            continue;
        }

        const ping = teamMember.GetMostRecentPing();
        if (ping && ping.time && GameTime() - ping.time < pingTimeGap) pings.push(ping);
    }

    for (const ping of pings) {
        const distanceToBot = GetLocationToLocationDistance(ping.location, bot.GetLocation());
        const withinRange = minDistance <= distanceToBot && distanceToBot <= maxDistance;
        const withinTimeRange = GameTime() - ping.time < pingTimeGap;
        if (
            withinRange &&
            withinTimeRange
            // && ping.player_id != -1
        ) {
            print(`Bot ${bot.GetUnitName()} noticed the ping`);
            return ping;
        }
    }
    return null;
}

export function SetCachedVars(key: string, value: any) {
    // Not helpful for now. Disable it.
    // return;

    if (!GameStates.cachedVars) {
        GameStates.cachedVars = {};
    }
    GameStates.cachedVars[key] = value;
    GameStates.cachedVars[`${key}-Time`] = DotaTime();
}

export function GetCachedVars(key: string, withinTime: number) {
    // Not helpful for now. Disable it.
    // return null;

    if (!GameStates.cachedVars || GameStates.cachedVars[key] === undefined) {
        return null;
    }
    const cachedTime = GameStates.cachedVars[`${key}-Time`];
    if (cachedTime !== undefined && DotaTime() - cachedTime <= withinTime) {
        return GameStates.cachedVars[key];
    }
    return null;
}

export function CleanupCachedVars() {
    // Not helpful for now. Disable it.
    return;

    if (!GameStates.cachedVars) {
        return;
    }
    for (const key in GameStates.cachedVars) {
        if (key.endsWith("-Time")) {
            const originalKey = key.slice(0, -5);
            if (DotaTime() - GameStates.cachedVars[key] > CachedVarsCleanTime) {
                delete GameStates.cachedVars[originalKey];
                delete GameStates.cachedVars[key];
            }
        }
    }
}

interface RegistryMember {
    lastCallTime: number;
    interval: number;
    startup: boolean | null;
}

const everySecondsCallRegistry: { [key: string]: RegistryMember } = {};
//**Doesn't seem to be used*/
// @ts-ignore
function EveryManySeconds(second: number, oldFunction: Function) {
    const functionName = tostring(oldFunction);
    everySecondsCallRegistry[functionName] = {
        lastCallTime: DotaTime() + RandomInt(0, second * 1000) / 1000,
        interval: second,
        startup: true,
    };

    return function (...args: any[]) {
        const callTable = everySecondsCallRegistry[functionName];
        if (callTable.startup) {
            callTable.startup = null;
            return oldFunction(...args);
        } else if (callTable.lastCallTime <= DotaTime() - callTable.interval) {
            callTable.lastCallTime = DotaTime();
            return oldFunction(...args);
        }
        return NewTable();
    };
}
