--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__ArrayFilter(self, callbackfn, thisArg)
    local result = {}
    local len = 0
    for i = 1, #self do
        if callbackfn(thisArg, self[i], i - 1, self) then
            len = len + 1
            result[len] = self[i]
        end
    end
    return result
end

local function __TS__StringIncludes(self, searchString, position)
    if not position then
        position = 1
    else
        position = position + 1
    end
    local index = string.find(self, searchString, position, true)
    return index ~= nil
end

local function __TS__ArrayEvery(self, callbackfn, thisArg)
    for i = 1, #self do
        if not callbackfn(thisArg, self[i], i - 1, self) then
            return false
        end
    end
    return true
end

local function __TS__ArrayIncludes(self, searchElement, fromIndex)
    if fromIndex == nil then
        fromIndex = 0
    end
    local len = #self
    local k = fromIndex
    if fromIndex < 0 then
        k = len + fromIndex
    end
    if k < 0 then
        k = 0
    end
    for i = k + 1, len do
        if self[i] == searchElement then
            return true
        end
    end
    return false
end

local function __TS__ArraySort(self, compareFn)
    if compareFn ~= nil then
        table.sort(
            self,
            function(a, b) return compareFn(nil, a, b) < 0 end
        )
    else
        table.sort(self)
    end
    return self
end

local function __TS__ArraySome(self, callbackfn, thisArg)
    for i = 1, #self do
        if callbackfn(thisArg, self[i], i - 1, self) then
            return true
        end
    end
    return false
end
-- End of Lua Library inline imports
local ____exports = {}
local updateGameStateCache, updateLocationStateCache, updateUnitStateCache, GetPushingBotIds, IsLanePushGroupFull, IsLaneT3Down, IsEnemyAncientExposed, IsHumanPushCapActive, GetTeamPushLane, LogPush, CountEnemiesWithin, HasMegaCreeps, IsFarAhead, IsLosingBaseRace, IsHumanCallingElsewhere, UpdatePingPush, GetFinishLane, IsBaseInDanger, GetGroupStrength, IsTeamPushTime, IsFullGroupForced, GetMaxGroupSize, GetLaneBuilding, GetPushDistance, CanBeMember, IsPushMember, ChooseMembers, SetPushPhase, GetPushProgress, CreatePush, StartPingPush, CanStartFinish, StartTeamPush, UpdateTeamPush, FallBack, GetTeamPush, IsEnemyWaveDeepAndUnguarded, presence_adjust, GetGlyphedEnemyBuildings, pingTimeDelta, StartToPushTime, BOT_MODE_DESIRE_EXTRA_LOW, PUSH_CAP_MIN_HUMANS, PUSH_CAP_MAX_HUMANS, PUSH_CAP_END_TIME, PUSH_CAP_END_TIME_TURBO, PUSH_CAP_MAX_OTHER_BOTS, PUSH_CAP_DESIRE, PUSHING_BOTS_CACHE_TTL, PUSH_LANE_CACHE_TTL, LANE_WAVE_DEEP_RATIO, LANE_WAVE_CLEAR_RADIUS, GLYPH_CACHE_TTL, TEAM_PUSH_TTL, PUSH_FLAG_TIME, PUSH_MIN_TIME, PUSH_DOUBT_TIME, PUSH_REST_TIME, PUSH_FALL_BACK_TIME, FINISH_REST_TIME, PUSH_REST_TIME_AHEAD, PUSH_AHEAD_NETWORTH, PUSH_STUCK_TIME, FINISH_STUCK_ENEMIES, PUSH_GATHER_TIME, FINISH_DESIRE, FINISH_JOIN_HP, FINISH_STAY_HP, FINISH_MARGIN, FINISH_MARGIN_MEGA, FINISH_TRAVEL_SPEED, FINISH_MAX_WALK, RESPAWN_SECONDS_PER_LEVEL, PING_PUSH_TIME, PING_PUSH_RANGE, PING_PUSH_DESIRE, GROUP_DESIRE, GROUP_FIGHT_DESIRE, GROUP_FIGHT_RADIUS, GROUP_FIGHT_END_RADIUS, GROUP_MIN_SIZE, GROUP_JOIN_HP, GROUP_STAY_HP, GROUP_THERE_RADIUS, GROUP_LEASH, GROUP_STAY_STRENGTH, GROUP_ELSEWHERE_TIME, GROUP_ELSEWHERE_RADIUS, GATHER_START_TIME, GATHER_START_TIME_TURBO, GATHER_SIZE, GATHER_MIN_LEVEL, GATHER_MIN_NETWORTH, GATHER_MIN_NETWORTH_BASE, GATHER_CARRY_PENALTY, hEnemyAncient, PUSH_CACHE_TTL, gameStateCache, locationStateCache, unitStateCache, BASE_ANC_RADIUS, LANE_PUSH_MODE, pushingBotsCache, pushLaneCache, teamPush, teamPushTime, groupRestUntil, finishRestUntil, isStuckRest, enemyDeadSince, pingPush, lastPushPingTime, glyphCache
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Barracks = ____dota.Barracks
local BotMode = ____dota.BotMode
local BotModeDesire = ____dota.BotModeDesire
local DamageType = ____dota.DamageType
local Lane = ____dota.Lane
local Team = ____dota.Team
local Tower = ____dota.Tower
local UnitType = ____dota.UnitType
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local IsValidUnit = ____utils.IsValidUnit
local GetLocationToLocationDistance = ____utils.GetLocationToLocationDistance
local GetOffsetLocationTowardsTargetLocation = ____utils.GetOffsetLocationTowardsTargetLocation
local RadiantFountainTpPoint = ____utils.RadiantFountainTpPoint
local DireFountainTpPoint = ____utils.DireFountainTpPoint
local IsModeTurbo = ____utils.IsModeTurbo
local ____global_cache = require(GetScriptDirectory().."/FunLib/global_cache")
local getGlobalGameState = ____global_cache.getGlobalGameState
local getGlobalLocationState = ____global_cache.getGlobalLocationState
local getCachedAlliesNearLoc = ____global_cache.getCachedAlliesNearLoc
local getCachedEnemiesNearLoc = ____global_cache.getCachedEnemiesNearLoc
local autoCleanupCache = ____global_cache.autoCleanupCache
local getCachedData = ____global_cache.getCachedData
local ____native_2Doperators = require(GetScriptDirectory().."/ts_libs/utils/native-operators")
local add = ____native_2Doperators.add
function updateGameStateCache()
    local now = DotaTime()
    if gameStateCache and now - gameStateCache.lastUpdate < PUSH_CACHE_TTL then
        return gameStateCache
    end
    local team = GetTeam()
    local enemyTeam = GetOpposingTeam()
    local currentTime = DotaTime()
    local gameMode = GetGameMode()
    local adjustedTime = gameMode == 23 and currentTime * 2 or currentTime
    gameStateCache = {
        lastUpdate = now,
        currentTime = adjustedTime,
        gameMode = gameMode,
        team = team,
        enemyTeam = enemyTeam,
        ourAncient = GetAncient(team),
        enemyAncient = GetAncient(enemyTeam),
        aliveAllyCount = jmz.GetNumOfAliveHeroes(false),
        aliveEnemyCount = jmz.GetNumOfAliveHeroes(true),
        aliveAllyCoreCount = jmz.GetAliveCoreCount(false),
        aliveEnemyCoreCount = jmz.GetAliveCoreCount(true),
        teamNetworth = (jmz.GetInventoryNetworth()),
        enemyNetworth = select(
            2,
            jmz.GetInventoryNetworth()
        ),
        averageLevel = jmz.GetAverageLevel(false),
        hasAegis = jmz.DoesTeamHaveAegis(),
        isEarlyGame = jmz.IsEarlyGame(),
        isMidGame = jmz.IsMidGame(),
        isLateGame = jmz.IsLateGame()
    }
    return gameStateCache
end
function updateLocationStateCache()
    local now = DotaTime()
    if locationStateCache and now - locationStateCache.lastUpdate < PUSH_CACHE_TTL then
        return locationStateCache
    end
    local team = GetTeam()
    locationStateCache = {
        lastUpdate = now,
        laneFronts = {
            [Lane.Top] = GetLaneFrontLocation(team, Lane.Top, 0),
            [Lane.Mid] = GetLaneFrontLocation(team, Lane.Mid, 0),
            [Lane.Bot] = GetLaneFrontLocation(team, Lane.Bot, 0)
        },
        teamFountain = jmz.GetTeamFountain(),
        enemyFountain = jmz.GetTeamFountain(),
        roshanLocation = jmz.GetCurrentRoshanLocation(),
        tormentorLocation = jmz.GetTormentorLocation(team),
        tormentorWaitingLocation = jmz.GetTormentorWaitingLocation(team)
    }
    return locationStateCache
end
function updateUnitStateCache()
    local now = DotaTime()
    if unitStateCache and now - unitStateCache.lastUpdate < PUSH_CACHE_TTL then
        return unitStateCache
    end
    unitStateCache = {
        lastUpdate = now,
        enemyBuildings = GetUnitList(UnitType.EnemyBuildings),
        alliedHeroes = GetUnitList(UnitType.AlliedHeroes),
        enemyHeroes = __TS__ArrayFilter(
            GetUnitList(UnitType.Enemies),
            function(____, u) return jmz.IsValidHero(u) end
        ),
        alliedCreeps = GetUnitList(UnitType.AlliedCreeps),
        enemyCreeps = __TS__ArrayFilter(
            GetUnitList(UnitType.Enemies),
            function(____, u) return u:IsCreep() or u:IsAncientCreep() end
        )
    }
    return unitStateCache
end
function GetPushingBotIds(lane)
    local now = DotaTime()
    if pushingBotsCache == nil or now < pushingBotsCache.t or now - pushingBotsCache.t >= PUSHING_BOTS_CACHE_TTL then
        local ids = {[Lane.Top] = {}, [Lane.Mid] = {}, [Lane.Bot] = {}}
        do
            local slot = 1
            local n = #GetTeamPlayers(GetTeam())
            while slot <= n do
                local member = GetTeamMember(slot)
                if member ~= nil and member:IsBot() and member:IsAlive() then
                    local mode = member:GetActiveMode()
                    if mode == BotMode.PushTowerTop then
                        local ____ids_Lane_Top_2 = ids[Lane.Top]
                        ____ids_Lane_Top_2[#____ids_Lane_Top_2 + 1] = member:GetPlayerID()
                    elseif mode == BotMode.PushTowerMid then
                        local ____ids_Lane_Mid_3 = ids[Lane.Mid]
                        ____ids_Lane_Mid_3[#____ids_Lane_Mid_3 + 1] = member:GetPlayerID()
                    elseif mode == BotMode.PushTowerBot then
                        local ____ids_Lane_Bot_4 = ids[Lane.Bot]
                        ____ids_Lane_Bot_4[#____ids_Lane_Bot_4 + 1] = member:GetPlayerID()
                    end
                end
                slot = slot + 1
            end
        end
        pushingBotsCache = {t = now, ids = ids}
    end
    return pushingBotsCache.ids[lane]
end
function IsLanePushGroupFull(bot, lane)
    local myId = bot:GetPlayerID()
    local alreadyPushing = bot:GetActiveMode() == LANE_PUSH_MODE[lane]
    local ahead = 0
    for ____, id in ipairs(GetPushingBotIds(lane)) do
        if id ~= myId and (not alreadyPushing or id < myId) then
            ahead = ahead + 1
        end
    end
    return ahead >= PUSH_CAP_MAX_OTHER_BOTS
end
function IsLaneT3Down(lane)
    local enemyTeam = GetOpposingTeam()
    local t3 = lane == Lane.Top and Tower.Top3 or (lane == Lane.Mid and Tower.Mid3 or Tower.Bot3)
    return GetTower(enemyTeam, t3) == nil
end
function IsEnemyAncientExposed()
    local enemyTeam = GetOpposingTeam()
    return GetTower(enemyTeam, Tower.Base1) == nil and GetTower(enemyTeam, Tower.Base2) == nil
end
function IsHumanPushCapActive(lane)
    local nHumans = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
    if nHumans < PUSH_CAP_MIN_HUMANS or nHumans > PUSH_CAP_MAX_HUMANS then
        return false
    end
    local gameState = getGlobalGameState()
    return DotaTime() <= (IsModeTurbo() and PUSH_CAP_END_TIME_TURBO or PUSH_CAP_END_TIME) and gameState.aliveAllyCount < gameState.aliveEnemyCount + 1 and not IsLaneT3Down(lane) and not IsEnemyAncientExposed()
end
function GetTeamPushLane(bot, lane)
    local now = DotaTime()
    if pushLaneCache ~= nil and #GetPushingBotIds(pushLaneCache.lane) > 0 and #GetGlyphedEnemyBuildings() > 0 then
        return pushLaneCache.lane
    end
    if pushLaneCache == nil or now < pushLaneCache.t or now - pushLaneCache.t >= PUSH_LANE_CACHE_TTL then
        pushLaneCache = {
            t = now,
            lane = ____exports.WhichLaneToPush(bot, lane)
        }
    end
    return pushLaneCache.lane
end
function LogPush(event, push)
    local labPrint = _G.LabPrint
    if labPrint then
        labPrint((((((((((("[P]" .. string.format(
            "%.1f",
            DotaTime()
        )) .. ",") .. tostring(GetTeam())) .. ",") .. event) .. ",") .. push.phase) .. ",") .. tostring(push.lane)) .. ",") .. table.concat(push.ids, "|"))
    end
end
function CountEnemiesWithin(seconds)
    local now = DotaTime()
    local count = 0
    for ____, id in ipairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(id) then
            enemyDeadSince[id] = -1
            count = count + 1
        else
            if (enemyDeadSince[id] or -1) < 0 then
                enemyDeadSince[id] = now
            end
            local respawn = GetHeroLevel(id) * RESPAWN_SECONDS_PER_LEVEL * (IsModeTurbo() and 0.5 or 1)
            if seconds > 0 and enemyDeadSince[id] + respawn - now <= seconds then
                count = count + 1
            end
        end
    end
    return count
end
function HasMegaCreeps()
    return __TS__ArrayEvery(
        {Lane.Top, Lane.Mid, Lane.Bot},
        function(____, lane) return not jmz.Utils.IsAnyBarracksOnLaneAlive(true, lane) end
    )
end
function IsFarAhead()
    local gameState = getGlobalGameState()
    return gameState.teamNetworth >= PUSH_AHEAD_NETWORTH * gameState.enemyNetworth
end
function IsLosingBaseRace()
    if not jmz.Utils.IsOurAncientUnderAttack() then
        return false
    end
    local gameState = getGlobalGameState()
    local ours = gameState.ourAncient
    local theirs = gameState.enemyAncient
    local theirHp = theirs ~= nil and not theirs:IsInvulnerable() and theirs:GetHealth() / theirs:GetMaxHealth() or 1
    return ours:GetHealth() / ours:GetMaxHealth() < theirHp
end
function IsHumanCallingElsewhere(front)
    local human, ping = jmz.GetHumanPing()
    return human ~= nil and ping ~= nil and ping ~= nil and ping.location and ping.time ~= 0 and GameTime() - ping.time < pingTimeDelta and GetLocationToLocationDistance(ping.location, front) > 3000
end
function UpdatePingPush()
    local gameState = getGlobalGameState()
    local human, ping = jmz.GetHumanPing()
    local ____opt_result_7
    if ping ~= nil then
        ____opt_result_7 = ping.normal_ping
    end
    local isDanger = ____opt_result_7 == false
    if human ~= nil and ping ~= nil and ping ~= nil and ping.time ~= 0 and ping.time ~= lastPushPingTime and not isDanger then
        local isPinged, pingedLane = jmz.IsPingCloseToValidTower(gameState.enemyTeam, ping, 700, pingTimeDelta)
        if isPinged then
            local lane = pingedLane
            if gameState.enemyAncient ~= nil and GetUnitToLocationDistance(gameState.enemyAncient, ping.location) < 1500 then
                for ____, other in ipairs({Lane.Top, Lane.Mid, Lane.Bot}) do
                    if ____exports.GetLaneBuildingTier(other) > ____exports.GetLaneBuildingTier(lane) then
                        lane = other
                    end
                end
            end
            lastPushPingTime = ping.time
            pingPush = {
                lane = lane,
                ["until"] = DotaTime() + PING_PUSH_TIME
            }
            return
        end
    end
    if pingPush ~= nil and (DotaTime() > pingPush["until"] or IsHumanCallingElsewhere(GetLaneFrontLocation(gameState.team, pingPush.lane, 0))) then
        pingPush = nil
    end
end
function GetFinishLane(push)
    local wasFinishing = push ~= nil and push.phase == "finish"
    local gameState = getGlobalGameState()
    local enemyAncient = gameState.enemyAncient
    if enemyAncient == nil or IsLosingBaseRace() then
        return nil
    end
    local baseMargin = (HasMegaCreeps() or not enemyAncient:IsInvulnerable()) and FINISH_MARGIN_MEGA or FINISH_MARGIN - (IsFarAhead() and 1 or 0)
    local margin = baseMargin - (wasFinishing and 1 or 0)
    local best = nil
    local bestScore = math.huge
    for ____, lane in ipairs({Lane.Top, Lane.Mid, Lane.Bot}) do
        do
            local __continue58
            repeat
                if ____exports.GetLaneBuildingTier(lane) < 3 then
                    __continue58 = true
                    break
                end
                local front = GetLaneFrontLocation(gameState.team, lane, 0)
                if IsHumanCallingElsewhere(front) then
                    __continue58 = true
                    break
                end
                local heroes = 0
                local walk = 0
                do
                    local slot = 1
                    local n = #GetTeamPlayers(gameState.team)
                    while slot <= n do
                        do
                            local __continue61
                            repeat
                                local member = GetTeamMember(slot)
                                if member == nil or not member:IsAlive() or jmz.GetHP(member) < FINISH_STAY_HP then
                                    __continue61 = true
                                    break
                                end
                                local dist = GetUnitToLocationDistance(member, front)
                                if not member:IsBot() and dist > 4000 then
                                    __continue61 = true
                                    break
                                end
                                heroes = heroes + 1
                                walk = walk + math.min(dist, FINISH_MAX_WALK)
                                __continue61 = true
                            until true
                            if not __continue61 then
                                break
                            end
                        end
                        slot = slot + 1
                    end
                end
                if heroes == 0 then
                    __continue58 = true
                    break
                end
                local arrive = walk / heroes / FINISH_TRAVEL_SPEED + 10
                local enemies = CountEnemiesWithin(wasFinishing and 0 or arrive)
                if enemies > 0 and heroes < enemies + margin then
                    __continue58 = true
                    break
                end
                if push ~= nil and lane == push.lane then
                    return lane
                end
                local score = walk / heroes + 1.5 * GetUnitToLocationDistance(enemyAncient, front)
                if score < bestScore then
                    best = lane
                    bestScore = score
                end
                __continue58 = true
            until true
            if not __continue58 then
                break
            end
        end
    end
    return best
end
function IsBaseInDanger()
    local ours = getGlobalGameState().ourAncient
    return ours ~= nil and (jmz.Utils.CountEnemyHeroesNear(
        ours:GetLocation(),
        BASE_ANC_RADIUS
    ) >= 2 or jmz.Utils.IsOurAncientUnderAttack())
end
function GetGroupStrength(level, hp)
    return level * (0.4 + 0.6 * hp)
end
function IsTeamPushTime()
    local nHumans = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
    if nHumans > 0 then
        return DotaTime() > (IsModeTurbo() and PUSH_CAP_END_TIME_TURBO or PUSH_CAP_END_TIME)
    end
    return DotaTime() >= (IsModeTurbo() and GATHER_START_TIME_TURBO or GATHER_START_TIME)
end
function IsFullGroupForced()
    local level = jmz.GetGroupPushLevel()
    return level >= 2 and getGlobalGameState().isLateGame or level >= 3 and not jmz.IsInLaningPhase()
end
function GetMaxGroupSize(push)
    if push.pinged then
        return 5
    end
    if not IsTeamPushTime() then
        return IsHumanPushCapActive(push.lane) and PUSH_CAP_MAX_OTHER_BOTS or 5
    end
    return (IsFullGroupForced() or getGlobalGameState().isLateGame and push.tier >= 3) and 5 or GATHER_SIZE
end
function GetLaneBuilding(lane)
    local towers = {[Lane.Top] = {Tower.Top1, Tower.Top2, Tower.Top3}, [Lane.Mid] = {Tower.Mid1, Tower.Mid2, Tower.Mid3}, [Lane.Bot] = {Tower.Bot1, Tower.Bot2, Tower.Bot3}}
    for ____, id in ipairs(towers[lane]) do
        local tower = GetTower(
            GetOpposingTeam(),
            id
        )
        if tower ~= nil then
            return tower
        end
    end
    return getGlobalGameState().enemyAncient
end
function GetPushDistance(loc, lane, front)
    local dist = GetLocationToLocationDistance(loc, front)
    local building = GetLaneBuilding(lane)
    if building ~= nil then
        dist = math.min(
            dist,
            GetUnitToLocationDistance(building, loc)
        )
    end
    return dist
end
function CanBeMember(member, dist, push)
    local isMember = __TS__ArrayIncludes(
        push.ids,
        member:GetPlayerID()
    )
    local hp = jmz.GetHP(member)
    if push.phase == "finish" then
        return getGlobalGameState().aliveEnemyCount == 0 or hp >= (isMember and FINISH_STAY_HP or FINISH_JOIN_HP)
    end
    if hp < (isMember and GROUP_STAY_HP or GROUP_JOIN_HP) then
        return false
    end
    if push.pinged then
        return dist <= PING_PUSH_RANGE
    end
    if push.phase == "go" and not isMember and dist > GROUP_LEASH then
        return false
    end
    if not IsTeamPushTime() then
        return dist <= GROUP_LEASH and (isMember or member:GetActiveMode() == LANE_PUSH_MODE[push.lane])
    end
    return member:GetLevel() >= GATHER_MIN_LEVEL and not jmz.IsDoingRoshan(member) and not jmz.IsDoingTormentor(member) and (isMember or not jmz.IsRetreating(member)) and not (jmz.IsDefending(member) and member:GetActiveModeDesire() > GROUP_DESIRE)
end
function IsPushMember(bot, push)
    if push == nil or not __TS__ArrayIncludes(
        push.ids,
        bot:GetPlayerID()
    ) then
        return false
    end
    if not jmz.IsMeepoClone(bot) and not bot:HasModifier("modifier_arc_warden_tempest_double") then
        return true
    end
    local front = GetLaneFrontLocation(
        GetTeam(),
        push.lane,
        0
    )
    return jmz.GetHP(bot) >= GROUP_STAY_HP and GetPushDistance(
        bot:GetLocation(),
        push.lane,
        front
    ) <= GROUP_LEASH
end
function ChooseMembers(push, front)
    local gameState = getGlobalGameState()
    local isNew = #push.ids == 0
    local bots = {}
    local size = 0
    local nThere = 0
    local strength = 0
    local function count(member, dist)
        if push.phase == "go" and not push.pinged and dist > GROUP_LEASH then
            return
        end
        size = size + 1
        if dist <= GROUP_THERE_RADIUS then
            nThere = nThere + 1
        end
        strength = strength + GetGroupStrength(
            member:GetLevel(),
            jmz.GetHP(member)
        )
    end
    do
        local slot = 1
        local n = #GetTeamPlayers(gameState.team)
        while slot <= n do
            do
                local __continue96
                repeat
                    local member = GetTeamMember(slot)
                    if member == nil or not member:IsAlive() then
                        __continue96 = true
                        break
                    end
                    local dist = GetPushDistance(
                        member:GetLocation(),
                        push.lane,
                        front
                    )
                    if not member:IsBot() then
                        if dist <= GROUP_THERE_RADIUS then
                            count(member, dist)
                        end
                    elseif CanBeMember(member, dist, push) then
                        local isMember = __TS__ArrayIncludes(
                            push.ids,
                            member:GetPlayerID()
                        )
                        bots[#bots + 1] = {
                            member = member,
                            dist = dist,
                            rank = isMember and -1 or dist + (jmz.GetPosition(member) == 1 and GATHER_CARRY_PENALTY or 0)
                        }
                    end
                    __continue96 = true
                until true
                if not __continue96 then
                    break
                end
            end
            slot = slot + 1
        end
    end
    __TS__ArraySort(
        bots,
        function(____, a, b) return a.rank - b.rank end
    )
    local maxSize = push.phase == "finish" and 5 or GetMaxGroupSize(push)
    push.ids = {}
    for ____, ____value in ipairs(bots) do
        local member = ____value.member
        local dist = ____value.dist
        if size >= maxSize or #push.ids >= maxSize then
            break
        end
        local ____push_ids_8 = push.ids
        ____push_ids_8[#____push_ids_8 + 1] = member:GetPlayerID()
        count(member, dist)
    end
    local visibleHp = {}
    for ____, enemy in ipairs(updateUnitStateCache().enemyHeroes) do
        if jmz.IsValidHero(enemy) and not jmz.IsSuspiciousIllusion(enemy) then
            visibleHp[enemy:GetPlayerID()] = jmz.GetHP(enemy)
        end
    end
    local nEnemies = 0
    local nMayCome = 0
    local enemyStrength = 0
    for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
        do
            local __continue108
            repeat
                if not IsHeroAlive(id) then
                    __continue108 = true
                    break
                end
                local info = GetHeroLastSeenInfo(id)
                local seen = info ~= nil and info ~= nil and info[1] or nil
                local recent = seen ~= nil and seen ~= nil and seen.time_since_seen < GROUP_ELSEWHERE_TIME
                local dist = recent and GetPushDistance(seen.location, push.lane, front) or 0
                if recent and dist <= 2000 then
                    nEnemies = nEnemies + 1
                    enemyStrength = enemyStrength + GetGroupStrength(
                        GetHeroLevel(id),
                        visibleHp[id] or 1
                    )
                end
                if not recent or dist < GROUP_ELSEWHERE_RADIUS then
                    nMayCome = nMayCome + 1
                end
                __continue108 = true
            until true
            if not __continue108 then
                break
            end
        end
    end
    if push.pinged then
        return {strong = size > 0 and size >= nEnemies - 1, there = true}
    end
    local minSize = math.min(
        GROUP_MIN_SIZE,
        #GetTeamPlayers(gameState.team)
    )
    local needed = math.max(
        math.min(
            minSize,
            math.max(2, nMayCome)
        ),
        isNew and nEnemies or nEnemies - 1
    )
    return {strong = size >= needed and strength >= enemyStrength * (isNew and 1 or GROUP_STAY_STRENGTH), there = nThere >= needed}
end
function SetPushPhase(push, phase)
    push.phase = phase
    push.phaseStart = DotaTime()
    push.doubtSince = nil
    LogPush("phase", push)
end
function GetPushProgress(lane)
    local enemyTeam = GetOpposingTeam()
    local progress = ____exports.GetLaneBuildingTier(lane) + (IsLaneT3Down(lane) and 1 or 0)
    for ____, tower in ipairs({Tower.Base1, Tower.Base2}) do
        if GetTower(enemyTeam, tower) == nil then
            progress = progress + 1
        end
    end
    local ancient = getGlobalGameState().enemyAncient
    return ancient == nil and progress or progress + math.floor(10 * (1 - ancient:GetHealth() / ancient:GetMaxHealth()))
end
function CreatePush(lane, phase, pinged)
    local now = DotaTime()
    return {
        lane = lane,
        phase = phase,
        phaseStart = now,
        start = now,
        ids = {},
        pinged = pinged,
        tier = ____exports.GetLaneBuildingTier(lane),
        progress = GetPushProgress(lane),
        progressTime = now,
        doubtSince = nil
    }
end
function StartPingPush()
    if pingPush == nil then
        return nil
    end
    local push = CreatePush(pingPush.lane, "go", true)
    if not IsBaseInDanger() and ChooseMembers(
        push,
        GetLaneFrontLocation(
            GetTeam(),
            push.lane,
            0
        )
    ).strong then
        return push
    end
    pingPush = nil
    return nil
end
function CanStartFinish()
    return DotaTime() >= finishRestUntil or isStuckRest and getGlobalGameState().aliveEnemyCount < FINISH_STUCK_ENEMIES
end
function StartTeamPush(bot)
    local now = DotaTime()
    local gameState = getGlobalGameState()
    local function getFront(lane)
        return GetLaneFrontLocation(gameState.team, lane, 0)
    end
    local pinged = StartPingPush()
    if pinged ~= nil then
        return pinged
    end
    local ____CanStartFinish_result_9
    if CanStartFinish() then
        ____CanStartFinish_result_9 = GetFinishLane(nil)
    else
        ____CanStartFinish_result_9 = nil
    end
    local finishLane = ____CanStartFinish_result_9
    if finishLane ~= nil then
        local push = CreatePush(finishLane, "finish", false)
        ChooseMembers(
            push,
            getFront(finishLane)
        )
        return push
    end
    if now < groupRestUntil or IsBaseInDanger() or gameState.aliveAllyCount < gameState.aliveEnemyCount then
        return nil
    end
    local isTeamTime = IsTeamPushTime()
    local nHumans = jmz.Utils.NumHumanBotPlayersInTeam(gameState.enemyTeam)
    if nHumans > 0 and gameState.currentTime <= StartToPushTime then
        return nil
    end
    local lane = Lane.Mid
    for ____, other in ipairs({Lane.Top, Lane.Bot}) do
        if #GetPushingBotIds(other) > #GetPushingBotIds(lane) then
            lane = other
        end
    end
    if #GetPushingBotIds(lane) < 2 then
        if not isTeamTime then
            return nil
        end
        lane = GetTeamPushLane(bot, lane)
    end
    local front = getFront(lane)
    if IsHumanCallingElsewhere(front) then
        return nil
    end
    local push = CreatePush(lane, "gather", false)
    if isTeamTime and push.tier >= 2 and gameState.aliveAllyCount <= gameState.aliveEnemyCount then
        local minShare = push.tier >= 4 and GATHER_MIN_NETWORTH_BASE or GATHER_MIN_NETWORTH
        if gameState.teamNetworth < minShare * gameState.enemyNetworth then
            return nil
        end
    end
    local ____ChooseMembers_result_10 = ChooseMembers(push, front)
    local strong = ____ChooseMembers_result_10.strong
    local there = ____ChooseMembers_result_10.there
    if not strong or not (there or isTeamTime) then
        return nil
    end
    if there then
        push.phase = "go"
        push.ids = {}
        if not ChooseMembers(push, front).strong then
            return nil
        end
    end
    return push
end
function UpdateTeamPush(push)
    local now = DotaTime()
    local front = GetLaneFrontLocation(
        getGlobalGameState().team,
        push.lane,
        0
    )
    if pingPush ~= nil and pingPush.lane ~= push.lane and StartPingPush() ~= nil or IsHumanCallingElsewhere(front) then
        return "human"
    end
    local ____temp_11
    if push.phase == "finish" then
        ____temp_11 = IsLosingBaseRace()
    else
        ____temp_11 = IsBaseInDanger()
    end
    if ____temp_11 then
        return "base"
    end
    local wasPinged = push.pinged
    push.pinged = pingPush ~= nil
    local tier = ____exports.GetLaneBuildingTier(push.lane)
    local progress = GetPushProgress(push.lane)
    push.tier = tier
    if progress > push.progress or push.pinged then
        push.progress = math.max(push.progress, progress)
        push.progressTime = now
    end
    local isStuck = now - push.progressTime > PUSH_STUCK_TIME
    local ____temp_12
    if push.phase == "finish" or CanStartFinish() then
        ____temp_12 = GetFinishLane(push)
    else
        ____temp_12 = nil
    end
    local finishLane = ____temp_12
    if push.phase == "finish" then
        if isStuck and getGlobalGameState().aliveEnemyCount >= FINISH_STUCK_ENEMIES then
            return "stuck"
        end
        if finishLane == push.lane then
            push.doubtSince = nil
        elseif push.doubtSince == nil then
            push.doubtSince = now
        elseif now - push.doubtSince >= PUSH_DOUBT_TIME then
            finishRestUntil = now + FINISH_REST_TIME
            isStuckRest = false
            SetPushPhase(push, "go")
        end
        ChooseMembers(push, front)
        return nil
    end
    if finishLane ~= nil and (finishLane == push.lane or not push.pinged) then
        if finishLane ~= push.lane then
            push.lane = finishLane
            push.progress = GetPushProgress(finishLane)
            push.progressTime = now
        end
        SetPushPhase(push, "finish")
        ChooseMembers(push, front)
        return nil
    end
    local nHumans = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
    if wasPinged and not push.pinged and nHumans > 0 and getGlobalGameState().currentTime <= StartToPushTime then
        return "ping over"
    end
    local ____ChooseMembers_result_13 = ChooseMembers(push, front)
    local strong = ____ChooseMembers_result_13.strong
    local there = ____ChooseMembers_result_13.there
    if strong then
        push.doubtSince = nil
    elseif push.doubtSince == nil then
        push.doubtSince = now
    elseif now - push.doubtSince >= PUSH_DOUBT_TIME and now - push.start >= PUSH_MIN_TIME then
        return "outmatched"
    end
    if push.phase == "gather" then
        if there and strong then
            SetPushPhase(push, "go")
        elseif now - push.phaseStart > PUSH_GATHER_TIME then
            return "late"
        end
    elseif isStuck then
        return "stuck"
    end
    return nil
end
function FallBack(push)
    do
        local slot = 1
        local n = #GetTeamPlayers(GetTeam())
        while slot <= n do
            local member = GetTeamMember(slot)
            if member ~= nil and member:IsAlive() and IsPushMember(member, push) and #getCachedEnemiesNearLoc(
                member:GetLocation(),
                GROUP_THERE_RADIUS
            ) > 0 then
                member.pushFallBackUntil = DotaTime() + PUSH_FALL_BACK_TIME
            end
            slot = slot + 1
        end
    end
end
function GetTeamPush(bot)
    local now = DotaTime()
    if now >= teamPushTime and now - teamPushTime < TEAM_PUSH_TTL then
        return teamPush
    end
    teamPushTime = now
    UpdatePingPush()
    if teamPush == nil then
        teamPush = StartTeamPush(bot)
        if teamPush ~= nil then
            LogPush("start", teamPush)
        end
        return teamPush
    end
    local reason = UpdateTeamPush(teamPush)
    if reason ~= nil then
        LogPush("end " .. reason, teamPush)
        groupRestUntil = now + (IsFarAhead() and PUSH_REST_TIME_AHEAD or PUSH_REST_TIME)
        if reason == "outmatched" then
            FallBack(teamPush)
        end
        if reason == "outmatched" or reason == "base" then
            pingPush = nil
        end
        isStuckRest = reason == "stuck"
        if isStuckRest then
            finishRestUntil = now + PUSH_REST_TIME
        elseif teamPush.phase == "finish" then
            finishRestUntil = now + FINISH_REST_TIME
        end
        teamPush = nil
    end
    return teamPush
end
function IsEnemyWaveDeepAndUnguarded(vEnemyFront, ourAncient, enemyAncient)
    if enemyAncient == nil then
        return false
    end
    local dOurs = GetUnitToLocationDistance(ourAncient, vEnemyFront)
    local dTheirs = GetUnitToLocationDistance(enemyAncient, vEnemyFront)
    if dOurs > LANE_WAVE_DEEP_RATIO * (dOurs + dTheirs) then
        return false
    end
    return #getCachedEnemiesNearLoc(vEnemyFront, LANE_WAVE_CLEAR_RADIUS) == 0
end
function ____exports.GetPushDesireHelper(bot, lane)
    if bot.laneToPush == nil then
        bot.laneToPush = lane
    end
    autoCleanupCache()
    local gameState = getGlobalGameState()
    local locationState = getGlobalLocationState()
    local nMaxDesire = 0.82
    local nSearchRange = 2000
    local botActiveMode = bot:GetActiveMode()
    local nModeDesire = bot:GetActiveModeDesire()
    local bMyLane = bot:GetAssignedLane() == lane
    local isMidOrEarlyGame = gameState.isEarlyGame or gameState.isMidGame
    hEnemyAncient = gameState.enemyAncient
    local alliesHere = getCachedAlliesNearLoc(
        bot:GetLocation(),
        1600
    )
    local enemiesHere = getCachedEnemiesNearLoc(
        bot:GetLocation(),
        1600
    )
    local push = GetTeamPush(bot)
    local isMember = IsPushMember(bot, push)
    local isFinishing = push ~= nil and push.phase == "finish"
    bot.pushHoldUntil = isMember and DotaTime() + PUSH_FLAG_TIME or nil
    bot.finishUntil = isMember and isFinishing and DotaTime() + PUSH_FLAG_TIME or nil
    if push ~= nil and isMember then
        if lane ~= push.lane then
            return BotModeDesire.VeryLow
        end
        local closeEnemies = #getCachedEnemiesNearLoc(
            bot:GetLocation(),
            bot.isPushFighting and GROUP_FIGHT_END_RADIUS or GROUP_FIGHT_RADIUS
        )
        local ____isFinishing_14
        if isFinishing then
            ____isFinishing_14 = #alliesHere < 2 * closeEnemies
        else
            ____isFinishing_14 = closeEnemies > 0
        end
        local isFighting = ____isFinishing_14
        bot.isPushFighting = isFighting
        return isFighting and GROUP_FIGHT_DESIRE or (isFinishing and FINISH_DESIRE or (push.pinged and PING_PUSH_DESIRE or GROUP_DESIRE))
    end
    if isFinishing or IsTeamPushTime() then
        return bMyLane and BotModeDesire.VeryLow or BOT_MODE_DESIRE_EXTRA_LOW
    end
    local team = gameState.team
    local ourAncient = gameState.ourAncient
    if IsBaseInDanger() then
        return BotModeDesire.ExtraLow
    end
    local bJoinGroup = IsFullGroupForced() and #__TS__ArrayFilter(
        GetPushingBotIds(lane),
        function(____, id) return id ~= bot:GetPlayerID() end
    ) >= 2
    if #alliesHere <= 1 and gameState.aliveEnemyCount >= 3 and not bJoinGroup then
        return BotModeDesire.None
    end
    if gameState.aliveAllyCount <= gameState.aliveEnemyCount - 2 then
        return BotModeDesire.None
    end
    local enemyFountain = gameState.team == Team.Radiant and DireFountainTpPoint or RadiantFountainTpPoint
    local laneFront = GetLaneFrontLocation(gameState.team, lane, 0)
    if GetLocationToLocationDistance(laneFront, enemyFountain) < 5000 then
        local nAlliesForDeep = bJoinGroup and #__TS__ArrayFilter(
            getCachedAlliesNearLoc(laneFront, 1600),
            function(____, u) return u ~= bot end
        ) + 1 or #alliesHere
        if nAlliesForDeep < 3 or gameState.aliveAllyCount < gameState.aliveEnemyCount then
            nMaxDesire = math.min(nMaxDesire, 0.08)
        end
    end
    if jmz.GetHP(bot) < 0.5 then
        nMaxDesire = math.min(nMaxDesire, 0.25)
    end
    if gameState.aliveEnemyCount >= 5 and gameState.aliveAllyCount <= gameState.aliveEnemyCount then
        nMaxDesire = math.min(nMaxDesire, 0.41)
    end
    local closeEnemies = getCachedEnemiesNearLoc(
        bot:GetLocation(),
        900
    )
    if #closeEnemies > 0 and #alliesHere >= #closeEnemies then
        nMaxDesire = math.min(nMaxDesire, 0.3)
    end
    if botActiveMode == BotMode.PushTowerTop then
        bot.laneToPush = Lane.Top
    elseif botActiveMode == BotMode.PushTowerMid then
        bot.laneToPush = Lane.Mid
    elseif botActiveMode == BotMode.PushTowerBot then
        bot.laneToPush = Lane.Bot
    end
    local currentTime = gameState.currentTime
    jmz.Utils.GameStates = jmz.Utils.GameStates or ({})
    jmz.Utils.GameStates.defendPings = jmz.Utils.GameStates.defendPings or ({pingedTime = GameTime()})
    if GameTime() - jmz.Utils.GameStates.defendPings.pingedTime <= 5 then
        return BotModeDesire.None
    end
    if not bMyLane and jmz.IsCore(bot) and jmz.IsInLaningPhase() or jmz.IsDoingRoshan(bot) and #jmz.GetAlliesNearLoc(locationState.roshanLocation, 2800) >= 3 or isMidOrEarlyGame and (#jmz.GetAlliesNearLoc(locationState.tormentorLocation, 1600) >= 3 or #jmz.GetAlliesNearLoc(locationState.tormentorWaitingLocation, 2500) >= 3) then
        return BOT_MODE_DESIRE_EXTRA_LOW
    end
    do
        local i = 1
        while i <= #GetTeamPlayers(team) do
            local member = GetTeamMember(i)
            if member ~= nil and member:GetLevel() < 6 then
                return BotModeDesire.None
            end
            i = i + 1
        end
    end
    local nH = jmz.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
    if nH > 0 and currentTime <= StartToPushTime then
        return BOT_MODE_DESIRE_EXTRA_LOW
    end
    if jmz.IsDefending(bot) and nModeDesire >= 0.8 then
        nMaxDesire = 0.75
    end
    if hEnemyAncient and hEnemyAncient ~= nil then
        if jmz.IsDoingTormentor(bot) and GetUnitToUnitDistance(bot, hEnemyAncient) > 4000 then
            return BOT_MODE_DESIRE_EXTRA_LOW
        end
    end
    local aAliveCount = gameState.aliveAllyCount
    local eAliveCount = gameState.aliveEnemyCount
    local aAliveCoreCount = gameState.aliveAllyCoreCount
    local eAliveCoreCount = gameState.aliveEnemyCoreCount
    local hAncient = gameState.ourAncient
    local nPushDesire = 0.5
    local teamAncientLoc = hAncient:GetLocation()
    local nEffAlliesNearAncient = #jmz.GetAlliesNearLoc(teamAncientLoc, 4500) + #jmz.Utils.GetAllyIdsInTpToLocation(teamAncientLoc, 4500)
    local nEnemiesAroundAncient = jmz.GetEnemiesAroundLoc(teamAncientLoc, 4500)
    if nEnemiesAroundAncient > 0 and nEffAlliesNearAncient < 1 then
        nMaxDesire = 0.65
    end
    local networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth
    local enemyAverageLevel = jmz.GetAverageLevel(true)
    local levelAdvantage = gameState.averageLevel - enemyAverageLevel
    local hasSignificantAdvantage = networthAdvantage > 15000 or levelAdvantage > 2
    if #alliesHere < #enemiesHere and #alliesHere <= eAliveCount - 1 and aAliveCount < eAliveCount then
        if hasSignificantAdvantage and #alliesHere >= #enemiesHere - 1 then
            nMaxDesire = math.min(nMaxDesire, 0.6)
        else
            return BotModeDesire.VeryLow
        end
    end
    local vEnemyLaneFrontLocation = GetLaneFrontLocation(gameState.enemyTeam, lane, 0)
    local waitForSpells = ____exports.ShouldWaitForImportantItemsSpells(vEnemyLaneFrontLocation)
    if waitForSpells and eAliveCount >= aAliveCount and eAliveCoreCount >= aAliveCoreCount then
        nMaxDesire = math.min(nMaxDesire, 0.5)
    end
    if hEnemyAncient and GetUnitToUnitDistance(bot, hEnemyAncient) < nSearchRange * 0.5 and jmz.CanBeAttacked(hEnemyAncient) and not bot:WasRecentlyDamagedByAnyHero(1) and jmz.GetHP(bot) > 0.5 and not ____exports.HasBackdoorProtect(hEnemyAncient) then
        return RemapValClamped(
            jmz.GetHP(bot),
            0,
            0.5,
            BotModeDesire.None,
            0.98
        )
    end
    if IsHumanPushCapActive(lane) and IsLanePushGroupFull(bot, lane) then
        nMaxDesire = math.min(nMaxDesire, PUSH_CAP_DESIRE)
    end
    local pushLane = GetTeamPushLane(bot, lane)
    local isCurrentLanePushLane = pushLane == lane
    local bCore = jmz.IsCore(bot)
    if not bCore and isCurrentLanePushLane or bCore and (jmz.IsLateGame() and isCurrentLanePushLane or isMidOrEarlyGame and (isCurrentLanePushLane or bMyLane and IsEnemyWaveDeepAndUnguarded(vEnemyLaneFrontLocation, ourAncient, gameState.enemyAncient))) then
        local allowNumbers = eAliveCount == 0 or aAliveCoreCount >= eAliveCoreCount or aAliveCoreCount >= 1 and aAliveCount >= eAliveCount + 2 or networthAdvantage > 8000 and aAliveCount >= eAliveCount - 1 or levelAdvantage > 2 and aAliveCount >= eAliveCount - 1
        if allowNumbers then
            if gameState.hasAegis then
                nPushDesire = nPushDesire + 0.3
            end
            if aAliveCount >= eAliveCount - 1 then
                local networthBonus = RemapValClamped(
                    networthAdvantage,
                    3000,
                    20000,
                    0,
                    1.5
                )
                nPushDesire = nPushDesire + networthBonus
            end
            if levelAdvantage > 0 then
                local levelBonus = RemapValClamped(
                    levelAdvantage,
                    0,
                    8,
                    0,
                    0.8
                )
                nPushDesire = nPushDesire + levelBonus
            end
            if aAliveCount > eAliveCount then
                local groupBonus = RemapValClamped(
                    aAliveCount - eAliveCount,
                    1,
                    3,
                    0.1,
                    0.4
                )
                nPushDesire = nPushDesire + groupBonus
            end
            return RemapValClamped(
                nPushDesire * jmz.GetHP(bot),
                0,
                1,
                0,
                nMaxDesire
            )
        end
    end
    return lane == Lane.Mid and BotModeDesire.VeryLow or BOT_MODE_DESIRE_EXTRA_LOW
end
function presence_adjust(score, loc)
    local allies = #jmz.GetAlliesNearLoc(loc, 1600)
    return score / (1 + 0.25 * allies)
end
function ____exports.WhichLaneToPush(_bot, _lane)
    local locationState = updateLocationStateCache()
    local gameState = updateGameStateCache()
    local topLaneScore = 0
    local midLaneScore = 0
    local botLaneScore = 0
    local vTop = locationState.laneFronts[Lane.Top]
    local vMid = locationState.laneFronts[Lane.Mid]
    local vBot = locationState.laneFronts[Lane.Bot]
    local teamMembers = GetUnitList(UnitType.AlliedHeroes)
    for ____, member in ipairs(teamMembers) do
        if jmz.IsValidHero(member) then
            local topDist = GetUnitToLocationDistance(member, vTop)
            local midDist = GetUnitToLocationDistance(member, vMid)
            local botDist = GetUnitToLocationDistance(member, vBot)
            if jmz.IsCore(member) and member and not member:IsBot() then
                topDist = topDist * 0.2
                midDist = midDist * 0.2
                botDist = botDist * 0.2
            elseif not jmz.IsCore(member) then
                topDist = topDist * 1.5
                midDist = midDist * 1.5
                botDist = botDist * 1.5
            end
            topLaneScore = topLaneScore + topDist
            midLaneScore = midLaneScore + midDist
            botLaneScore = botLaneScore + botDist
        end
    end
    local countTop = 0
    local countMid = 0
    local countBot = 0
    for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
        if IsHeroAlive(id) then
            local info = GetHeroLastSeenInfo(id)
            if info and info ~= nil then
                local dInfo = info[1]
                if dInfo and dInfo ~= nil then
                    if jmz.GetDistance(vTop, dInfo.location) <= 1600 then
                        countTop = countTop + 1
                    elseif jmz.GetDistance(vMid, dInfo.location) <= 1600 then
                        countMid = countMid + 1
                    elseif jmz.GetDistance(vBot, dInfo.location) <= 1600 then
                        countBot = countBot + 1
                    end
                end
            end
        end
    end
    local hTeleports = GetIncomingTeleports()
    for ____, tp in ipairs(hTeleports) do
        if tp and ____exports.IsEnemyTP(tp.playerid) then
            if jmz.GetDistance(vTop, tp.location) <= 1600 then
                countTop = countTop + 1
            elseif jmz.GetDistance(vMid, tp.location) <= 1600 then
                countMid = countMid + 1
            elseif jmz.GetDistance(vBot, tp.location) <= 1600 then
                countBot = countBot + 1
            end
        end
    end
    topLaneScore = topLaneScore * (0.05 * countTop + 1)
    midLaneScore = midLaneScore * (0.05 * countMid + 1)
    botLaneScore = botLaneScore * (0.05 * countBot + 1)
    local topTier = ____exports.GetLaneBuildingTier(Lane.Top)
    local midTier = ____exports.GetLaneBuildingTier(Lane.Mid)
    local botTier = ____exports.GetLaneBuildingTier(Lane.Bot)
    if midTier < topTier and midTier < botTier then
        midLaneScore = midLaneScore * 0.5
        if not jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Mid) then
            midLaneScore = midLaneScore * 0.5
        end
    elseif topTier < midTier and topTier < botTier then
        topLaneScore = topLaneScore * 0.5
        if not jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Top) then
            topLaneScore = topLaneScore * 0.5
        end
    elseif botTier < topTier and botTier < midTier then
        botLaneScore = botLaneScore * 0.5
        if not jmz.Utils.IsAnyBarracksOnLaneAlive(false, Lane.Bot) then
            botLaneScore = botLaneScore * 0.5
        end
    end
    topLaneScore = presence_adjust(topLaneScore, vTop)
    midLaneScore = presence_adjust(midLaneScore, vMid)
    botLaneScore = presence_adjust(botLaneScore, vBot)
    if topLaneScore < midLaneScore and topLaneScore < botLaneScore then
        return Lane.Top
    end
    if midLaneScore < topLaneScore and midLaneScore < botLaneScore then
        return Lane.Mid
    end
    if botLaneScore < topLaneScore and botLaneScore < midLaneScore then
        return Lane.Bot
    end
    return Lane.Mid
end
function GetGlyphedEnemyBuildings()
    local now = DotaTime()
    if glyphCache == nil or now < glyphCache.t or now - glyphCache.t >= GLYPH_CACHE_TTL then
        local buildings = __TS__ArrayFilter(
            GetUnitList(UnitType.EnemyBuildings),
            function(____, b) return jmz.IsValidBuilding(b) and b:HasModifier("modifier_fountain_glyph") end
        )
        glyphCache = {t = now, buildings = buildings}
    end
    return glyphCache.buildings
end
function ____exports.IsEnemyTP(nID)
    local gameState = updateGameStateCache()
    for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
        if id == nID then
            return true
        end
    end
    return false
end
--- Include micro-summons & dominated units into "nearby creeps" for push thinning
function ____exports.GetSpecialUnitsNearby(bot, hUnitList, nRadius)
    local unitState = updateUnitStateCache()
    local hCreepList = {unpack(hUnitList)}
    for ____, unit in ipairs(unitState.enemyHeroes) do
        if IsValidUnit(unit) and jmz.IsInRange(bot, unit, nRadius) then
            local s = unit:GetUnitName()
            if __TS__StringIncludes(s, "invoker_forge_spirit") or __TS__StringIncludes(s, "lycan_wolf") or __TS__StringIncludes(s, "eidolon") or __TS__StringIncludes(s, "beastmaster_boar") or __TS__StringIncludes(s, "beastmaster_greater_boar") or __TS__StringIncludes(s, "furion_treant") or __TS__StringIncludes(s, "broodmother_spiderling") or __TS__StringIncludes(s, "skeleton_warrior") or __TS__StringIncludes(s, "warlock_golem") or unit:HasModifier("modifier_dominated") or unit:HasModifier("modifier_chen_holy_persuasion") then
                hCreepList[#hCreepList + 1] = unit
            end
        end
    end
    return hCreepList
end
--- Returns 1..4 for the highest structure on that lane that is still alive on the enemy team
function ____exports.GetLaneBuildingTier(nLane)
    local gameState = updateGameStateCache()
    local enemyTeam = gameState.enemyTeam
    if nLane == Lane.Top then
        if GetTower(enemyTeam, Tower.Top1) ~= nil then
            return 1
        elseif GetTower(enemyTeam, Tower.Top2) ~= nil then
            return 2
        elseif GetTower(enemyTeam, Tower.Top3) ~= nil or GetBarracks(enemyTeam, Barracks.TopMelee) ~= nil or GetBarracks(enemyTeam, Barracks.TopRanged) ~= nil then
            return 3
        else
            return 4
        end
    elseif nLane == Lane.Mid then
        if GetTower(enemyTeam, Tower.Mid1) ~= nil then
            return 1
        elseif GetTower(enemyTeam, Tower.Mid2) ~= nil then
            return 2
        elseif GetTower(enemyTeam, Tower.Mid3) ~= nil or GetBarracks(enemyTeam, Barracks.MidMelee) ~= nil or GetBarracks(enemyTeam, Barracks.MidRanged) ~= nil then
            return 3
        else
            return 4
        end
    elseif nLane == Lane.Bot then
        if GetTower(enemyTeam, Tower.Bot1) ~= nil then
            return 1
        elseif GetTower(enemyTeam, Tower.Bot2) ~= nil then
            return 2
        elseif GetTower(enemyTeam, Tower.Bot3) ~= nil or GetBarracks(enemyTeam, Barracks.BotMelee) ~= nil or GetBarracks(enemyTeam, Barracks.BotRanged) ~= nil then
            return 3
        else
            return 4
        end
    end
    return 1
end
function ____exports.ShouldWaitForImportantItemsSpells(vLocation)
    local gameState = updateGameStateCache()
    if gameState.isMidGame or gameState.isLateGame then
        if jmz.Utils.HasTeamMemberWithCriticalItemInCooldown(vLocation) then
            return true
        end
        if jmz.Utils.HasTeamMemberWithCriticalSpellInCooldown(vLocation) then
            return true
        end
    end
    return false
end
--- Backdoor protection that is working right now. The modifiers without "_active" belong to the
-- building itself and stay on it all game, also with our wave next to it, so they say nothing.
-- Glyph is short and handled by HoldForGlyph; jmz.CanBeAttacked is false under glyph.
function ____exports.HasBackdoorProtect(target)
    return target:HasModifier("modifier_backdoor_protection_active")
end
--- Returns true if the *nearest* intended target around the enemy lane-front
-- is currently backdoored.
function ____exports.IsAnyTargetBackdooredAt(_bot, lane)
    local locationState = updateLocationStateCache()
    local unitState = updateUnitStateCache()
    local lf = locationState.laneFronts[lane]
    local nearest = nil
    local best = math.huge
    for ____, b in ipairs(unitState.enemyBuildings) do
        if jmz.IsValidBuilding(b) then
            local d = GetUnitToLocationDistance(b, lf)
            if d < best then
                nearest = b
                best = d
            end
        end
    end
    return not not (nearest and ____exports.HasBackdoorProtect(nearest))
end
local Customize = require(GetScriptDirectory().."/Customize/general")
local ____Customize_1 = Customize
local ____Customize_Enable_0
if Customize.Enable then
    ____Customize_Enable_0 = Customize.ThinkLess
else
    ____Customize_Enable_0 = 1
end
____Customize_1.ThinkLess = ____Customize_Enable_0
pingTimeDelta = 5
StartToPushTime = 16 * 60
BOT_MODE_DESIRE_EXTRA_LOW = 0.02
PUSH_CAP_MIN_HUMANS = 1
PUSH_CAP_MAX_HUMANS = 2
PUSH_CAP_END_TIME = 35 * 60
PUSH_CAP_END_TIME_TURBO = 22 * 60
PUSH_CAP_MAX_OTHER_BOTS = 3
PUSH_CAP_DESIRE = 0.25
PUSHING_BOTS_CACHE_TTL = 0.5
PUSH_LANE_CACHE_TTL = 1
LANE_WAVE_DEEP_RATIO = 0.4
LANE_WAVE_CLEAR_RADIUS = 1600
GLYPH_CACHE_TTL = 0.25
local GLYPH_NEAR_RADIUS = 1600
local GLYPH_TOWER_DANGER = 880
local GLYPH_HOLD_DISTANCE = 950
local GLYPH_LANE_STEP = 0.005
local GLYPH_LANE_MAX_STEPS = 40
local GLYPH_HOLD_MIN_HP = 0.3
local GLYPH_HOLD_FLAG_TIME = 1
TEAM_PUSH_TTL = 0.5
PUSH_FLAG_TIME = 1
PUSH_MIN_TIME = 6
PUSH_DOUBT_TIME = 2
PUSH_REST_TIME = 40
PUSH_FALL_BACK_TIME = 6
FINISH_REST_TIME = 10
PUSH_REST_TIME_AHEAD = 15
PUSH_AHEAD_NETWORTH = 1.2
PUSH_STUCK_TIME = 120
FINISH_STUCK_ENEMIES = 3
PUSH_GATHER_TIME = 45
FINISH_DESIRE = 0.92
FINISH_JOIN_HP = 0.4
FINISH_STAY_HP = 0.25
FINISH_MARGIN = 2
FINISH_MARGIN_MEGA = 0
local FINISH_CLIMB_MARGIN = 15
FINISH_TRAVEL_SPEED = 350
FINISH_MAX_WALK = 6000
RESPAWN_SECONDS_PER_LEVEL = 3
local ANCIENT_ATTACK_RANGE = 1600
PING_PUSH_TIME = 30
PING_PUSH_RANGE = 6000
PING_PUSH_DESIRE = 0.9
GROUP_DESIRE = 0.7
GROUP_FIGHT_DESIRE = 0.4
GROUP_FIGHT_RADIUS = 900
GROUP_FIGHT_END_RADIUS = 1300
GROUP_MIN_SIZE = 3
GROUP_JOIN_HP = 0.5
GROUP_STAY_HP = 0.3
GROUP_THERE_RADIUS = 2000
GROUP_LEASH = 4000
GROUP_STAY_STRENGTH = 0.8
GROUP_ELSEWHERE_TIME = 10
GROUP_ELSEWHERE_RADIUS = 5000
GATHER_START_TIME = 10 * 60
GATHER_START_TIME_TURBO = 8 * 60
GATHER_SIZE = 4
GATHER_MIN_LEVEL = 6
GATHER_MIN_NETWORTH = 0.9
GATHER_MIN_NETWORTH_BASE = 1.1
GATHER_CARRY_PENALTY = 5000
local GATHER_WAIT_OFFSET = 1300
hEnemyAncient = nil
PUSH_CACHE_TTL = 0.5
local BOT_CACHE_TTL = 0.2
gameStateCache = nil
locationStateCache = nil
unitStateCache = nil
local botStateCache = {}
--- Update bot state cache if needed
local function updateBotStateCache(bot, targetLoc)
    local now = DotaTime()
    local botId = bot:GetPlayerID()
    local cached = botStateCache[botId]
    if cached and now - cached.lastUpdate < BOT_CACHE_TTL then
        return cached
    end
    local location = bot:GetLocation()
    local attackRange = bot:GetAttackRange()
    local gameState = updateGameStateCache()
    botStateCache[botId] = {
        lastUpdate = now,
        botId = botId,
        attackRange = attackRange,
        location = location,
        hp = jmz.GetHP(bot),
        mp = jmz.GetMP(bot),
        nearbyTowers = bot:GetNearbyTowers(1200, true),
        nearbyLaneCreeps = bot:GetNearbyLaneCreeps(1200, false),
        nearbyCreeps = bot:GetNearbyCreeps(1600, true),
        attackTarget = bot:GetAttackTarget(),
        distanceToAncient = gameState.enemyAncient and GetUnitToUnitDistance(bot, gameState.enemyAncient) or math.huge,
        distanceToTargetLoc = targetLoc and GetUnitToLocationDistance(bot, targetLoc) or 0
    }
    return botStateCache[botId]
end
--- === Objective selection stability (anti-thrash) ===
-- (kept from Lua; comments preserved)
local OBJECTIVE_STICKY_TIME = 1.2
local SWITCH_SCORE_MARGIN = 0.25
local OBJECTIVE_LEASH_RANGE = 2600
local SCORE_ANCIENT = -5
local SCORE_PROTECTED = 3
local SCORE_BARRACKS_MELEE = 0
local SCORE_BARRACKS_RANGED = 0.1
local SCORE_T3 = 0.5
local SCORE_T4 = 1.8
BASE_ANC_RADIUS = 2200
local ObjectiveState = {}
function ____exports.GetPushDesire(bot, lane)
    if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not __TS__StringIncludes(
        bot:GetUnitName(),
        "hero"
    ) or bot:IsIllusion() then
        return BotModeDesire.None
    end
    if bot:GetLevel() < 3 then
        return BotModeDesire.None
    end
    local res = ____exports.GetPushDesireHelper(bot, lane)
    bot.pushDesire = res
    return res
end
LANE_PUSH_MODE = {[Lane.Top] = BotMode.PushTowerTop, [Lane.Mid] = BotMode.PushTowerMid, [Lane.Bot] = BotMode.PushTowerBot}
pushingBotsCache = nil
pushLaneCache = nil
teamPush = nil
teamPushTime = -1
groupRestUntil = -1
finishRestUntil = -1
isStuckRest = false
enemyDeadSince = {}
pingPush = nil
lastPushPingTime = -1
--- The team is ending the game on this lane: ignore towers' and creeps' small threats, hit buildings.
local function IsFinishing(lane)
    return teamPush ~= nil and teamPush.phase == "finish" and teamPush.lane == lane
end
local function UnitIsValidObjective(u)
    return not not u and jmz.IsValidBuilding(u) and jmz.CanBeAttacked(u)
end
local function UnitIsBarracks(u)
    local n = u ~= nil and u:GetUnitName() or ""
    return __TS__StringIncludes(n, "rax")
end
local function UnitIsMeleeBarracks(u)
    return UnitIsBarracks(u) and not not u and __TS__StringIncludes(
        u:GetUnitName(),
        "melee"
    )
end
local function UnitIsRangedBarracks(u)
    return UnitIsBarracks(u) and not not u and __TS__StringIncludes(
        u:GetUnitName(),
        "ranged"
    )
end
local function UnitIsT3(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Top3
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Mid3
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Bot3
    )
end
local function UnitIsT4(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Base1
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Base2
    ) or GetUnitToUnitDistance(
        u,
        GetAncient(GetOpposingTeam())
    ) < 500
end
--- Compute a score for an objective; lower is better.
-- Base priority + mild distance terms; prefer closer to the bot and to approach targetLoc.
local function ObjectiveScore(bot, u, targetLoc)
    if not UnitIsValidObjective(u) then
        return math.huge
    end
    local isProtected = ____exports.HasBackdoorProtect(u)
    if isProtected and not (teamPush ~= nil and teamPush.phase == "finish" and #getCachedAlliesNearLoc(
        bot:GetLocation(),
        1600
    ) >= 3) then
        return math.huge
    end
    local base = u == GetAncient(GetOpposingTeam()) and SCORE_ANCIENT or UnitIsMeleeBarracks(u) and SCORE_BARRACKS_MELEE or UnitIsRangedBarracks(u) and SCORE_BARRACKS_RANGED or UnitIsT3(u) and SCORE_T3 or UnitIsT4(u) and SCORE_T4 or 2
    local dBot = GetUnitToUnitDistance(bot, u)
    if dBot > OBJECTIVE_LEASH_RANGE then
        return math.huge
    end
    local d1 = dBot / 2000
    local d2 = targetLoc and GetUnitToLocationDistance(u, targetLoc) / 2500 or 0
    return base + 0.35 * d1 + 0.2 * d2 + (isProtected and SCORE_PROTECTED or 0)
end
--- Decide whether to keep current target or switch to a better one
local function SelectOrStickHGTarget(bot, lane, targetLoc)
    local pid = bot:GetPlayerID()
    ObjectiveState[pid] = ObjectiveState[pid] or ({})
    ObjectiveState[pid][lane] = ObjectiveState[pid][lane] or ({})
    local state = ObjectiveState[pid][lane]
    local now = GameTime()
    local current = state.target and jmz.IsValidBuilding(state.target) and state.target or nil
    if current and now < (state.lockUntil or 0) then
        return current
    end
    local currentScore = current and ObjectiveScore(bot, current, targetLoc) or math.huge
    local unitState = updateUnitStateCache()
    local best = nil
    local bestScore = math.huge
    for ____, b in ipairs(unitState.enemyBuildings) do
        local sc = ObjectiveScore(bot, b, targetLoc)
        if sc < bestScore then
            best = b
            bestScore = sc
        end
    end
    if current and UnitIsValidObjective(current) then
        if best and bestScore + SWITCH_SCORE_MARGIN < currentScore then
            state.target = best
            state.lockUntil = now + OBJECTIVE_STICKY_TIME
            return best
        else
            state.lockUntil = now + 0.6
            return current
        end
    end
    if best then
        state.target = best
        state.lockUntil = now + OBJECTIVE_STICKY_TIME
        return best
    end
    state.target = nil
    state.lockUntil = nil
    return nil
end
glyphCache = nil
--- True while the bot should wait out a nearby glyph: not hurt and not outnumbered. Also keeps
-- bot.glyphHoldUntil (read by J.IsHoldingForGlyph) current, and clears it once this turns false.
local function UpdateGlyphHold(bot)
    local glyphed = GetGlyphedEnemyBuildings()
    if #glyphed > 0 then
        local botState = updateBotStateCache(bot)
        if botState.hp >= GLYPH_HOLD_MIN_HP and __TS__ArraySome(
            glyphed,
            function(____, b) return jmz.IsValidBuilding(b) and GetUnitToUnitDistance(bot, b) <= GLYPH_NEAR_RADIUS end
        ) and #getCachedAlliesNearLoc(botState.location, 1600) >= #getCachedEnemiesNearLoc(botState.location, 1600) then
            bot.glyphHoldUntil = DotaTime() + GLYPH_HOLD_FLAG_TIME
            return true
        end
    end
    bot.glyphHoldUntil = nil
    return false
end
--- In tower range and the tower is shooting (or just shot) the bot
local function IsUnderTowerFire(bot)
    local tower = updateBotStateCache(bot).nearbyTowers[1]
    return jmz.IsValidBuilding(tower) and GetUnitToUnitDistance(bot, tower) < GLYPH_TOWER_DANGER and (tower:GetAttackTarget() == bot or bot:WasRecentlyDamagedByTower(2))
end
--- First point down the lane, from the tower toward our side, that is GLYPH_HOLD_DISTANCE from every tower
local function GetGlyphHoldLocation(lane, towers, ourAncient, enemyAncient)
    local towerLoc = towers[1]:GetLocation()
    if ourAncient ~= nil and enemyAncient ~= nil then
        local ourEnd = GetAmountAlongLane(
            lane,
            ourAncient:GetLocation()
        ).amount
        local enemyEnd = GetAmountAlongLane(
            lane,
            enemyAncient:GetLocation()
        ).amount
        local step = ourEnd < enemyEnd and -GLYPH_LANE_STEP or GLYPH_LANE_STEP
        local amount = GetAmountAlongLane(lane, towerLoc).amount
        do
            local i = 0
            while i < GLYPH_LANE_MAX_STEPS do
                amount = amount + step
                if amount < 0 or amount > 1 then
                    break
                end
                local loc = GetLocationAlongLane(lane, amount)
                if not __TS__ArraySome(
                    towers,
                    function(____, t) return GetUnitToLocationDistance(t, loc) < GLYPH_HOLD_DISTANCE end
                ) then
                    return loc
                end
                i = i + 1
            end
        end
    end
    local frontDistance = GetUnitToLocationDistance(
        towers[1],
        GetLaneFrontLocation(
            GetTeam(),
            lane,
            0
        )
    )
    local laneLoc = GetLaneFrontLocation(
        GetTeam(),
        lane,
        frontDistance < GLYPH_HOLD_DISTANCE and -(frontDistance + GLYPH_HOLD_DISTANCE) or 0
    )
    return GetOffsetLocationTowardsTargetLocation(towerLoc, laneLoc, GLYPH_HOLD_DISTANCE)
end
--- Act while UpdateGlyphHold is true: fight heroes if favorable, clear creeps that can be hit from
-- outside tower range, otherwise wait just outside tower range.
local function HoldForGlyph(bot, lane, underTowerFire)
    local now = DotaTime()
    local botState = updateBotStateCache(bot)
    local attackRange = botState.attackRange
    local towers = __TS__ArrayFilter(
        botState.nearbyTowers,
        function(____, t) return jmz.IsValidBuilding(t) end
    )
    local enemiesHere = getCachedEnemiesNearLoc(botState.location, 1600)
    local function staysOutside(u)
        local stopLoc = jmz.IsInRange(bot, u, attackRange) and bot:GetLocation() or GetOffsetLocationTowardsTargetLocation(
            u:GetLocation(),
            bot:GetLocation(),
            attackRange
        )
        return not __TS__ArraySome(
            towers,
            function(____, t) return GetUnitToLocationDistance(t, stopLoc) < GLYPH_TOWER_DANGER end
        )
    end
    if #enemiesHere > 0 and botState.hp > 0.5 and jmz.WeAreStronger(bot, 1600) then
        local target = nil
        for ____, enemy in ipairs(enemiesHere) do
            if jmz.IsValidHero(enemy) and (jmz.IsInRange(bot, enemy, attackRange + 50) or jmz.IsInRange(bot, enemy, attackRange + 400) and staysOutside(enemy)) and (not underTowerFire or jmz.CanKillTarget(
                enemy,
                bot:GetAttackDamage() * 2,
                DamageType.Physical
            )) and jmz.CanBeAttacked(enemy) and (target == nil or enemy:GetHealth() < target:GetHealth()) then
                target = enemy
            end
        end
        if target ~= nil then
            bot:Action_AttackUnit(target, true)
            return
        end
    end
    local enemyTeam = GetOpposingTeam()
    for ____, creep in ipairs(botState.nearbyCreeps) do
        if jmz.IsValid(creep) and creep:GetTeam() == enemyTeam and jmz.IsInRange(bot, creep, attackRange + 500) and staysOutside(creep) and jmz.CanBeAttacked(creep) then
            bot:Action_AttackUnit(creep, true)
            return
        end
    end
    local ____bot_glyphHoldMoveTime_15 = bot.glyphHoldMoveTime
    if ____bot_glyphHoldMoveTime_15 == nil then
        ____bot_glyphHoldMoveTime_15 = 0
    end
    if now >= ____bot_glyphHoldMoveTime_15 then
        local gameState = getGlobalGameState()
        local holdLoc = #towers > 0 and GetGlyphHoldLocation(lane, towers, gameState.ourAncient, gameState.enemyAncient) or botState.location
        bot:Action_MoveToLocation(add(
            holdLoc,
            RandomVector(60)
        ))
        bot.glyphHoldMoveTime = now + 0.5
    end
end
local fNextMovementTime = 0
function ____exports.PushThink(bot, lane)
    local now = DotaTime()
    local ____bot_glyphHoldUntil_16 = bot.glyphHoldUntil
    if ____bot_glyphHoldUntil_16 == nil then
        ____bot_glyphHoldUntil_16 = 0
    end
    local wasHolding = ____bot_glyphHoldUntil_16 > now
    local holdForGlyph = UpdateGlyphHold(bot)
    if jmz.CanNotUseAction(bot) then
        return
    end
    if holdForGlyph then
        local underTowerFire = IsUnderTowerFire(bot)
        if wasHolding and not underTowerFire and jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "push") then
            return
        end
        HoldForGlyph(bot, lane, underTowerFire)
        return
    end
    if jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "push") then
        return
    end
    autoCleanupCache()
    local gameState = getGlobalGameState()
    local locationState = getGlobalLocationState()
    local botState = updateBotStateCache(bot)
    local botLocation = botState.location
    local alliesHere = getCachedAlliesNearLoc(botLocation, 1600)
    local enemiesHere = getCachedEnemiesNearLoc(botLocation, 1600)
    local botAttackRange = botState.attackRange
    local botHp = botState.hp
    local fDeltaFromFront = math.min(botHp, 0.7) * 800 - 500 + RemapValClamped(
        botAttackRange,
        300,
        700,
        0,
        -300
    )
    fDeltaFromFront = math.max(
        math.min(fDeltaFromFront, 250),
        -200
    )
    local nEnemyTowers = botState.nearbyTowers
    local nAllyCreeps = botState.nearbyLaneCreeps
    if #alliesHere < #enemiesHere or ____exports.IsAnyTargetBackdooredAt(bot, lane) then
        local longestRange = 0
        for ____, enemyHero in ipairs(enemiesHere) do
            if jmz.IsValidHero(enemyHero) and not jmz.IsSuspiciousIllusion(enemyHero) then
                local r = enemyHero:GetAttackRange()
                if r > longestRange then
                    longestRange = r
                end
            end
        end
        local gameState = getGlobalGameState()
        local networthAdvantage = gameState.teamNetworth - gameState.enemyNetworth
        local enemyAverageLevel = jmz.GetAverageLevel(true)
        local levelAdvantage = gameState.averageLevel - enemyAverageLevel
        local hasTeamAdvantage = networthAdvantage > 5000 or levelAdvantage > 1
        if #enemiesHere >= #alliesHere + 1 or botHp < 0.3 then
            if hasTeamAdvantage and botHp > 0.4 then
                fDeltaFromFront = math.max(-200, -80 - 0.25 * longestRange)
            else
                fDeltaFromFront = math.max(-300, -120 - 0.35 * longestRange)
            end
        else
            if hasTeamAdvantage and botHp > 0.5 then
                fDeltaFromFront = math.max(-50, -20 - 0.1 * longestRange)
            else
                fDeltaFromFront = math.max(-100, -50 - 0.2 * longestRange)
            end
        end
    end
    local isMember = teamPush ~= nil and teamPush.lane == lane and IsPushMember(bot, teamPush)
    local isWaiting = IsTeamPushTime()
    if teamPush ~= nil and isMember then
        isWaiting = teamPush.phase == "gather" or teamPush.phase == "finish" and #alliesHere < 2 and #nAllyCreeps < 2 and botState.distanceToAncient < 4500 and CountEnemiesWithin(FINISH_CLIMB_MARGIN) > 0
    end
    if isWaiting then
        local waitLoc = add(
            GetLaneFrontLocation(gameState.team, lane, -GATHER_WAIT_OFFSET),
            RandomVector(150)
        )
        if GetUnitToLocationDistance(bot, waitLoc) > 600 then
            bot:Action_MoveToLocation(waitLoc)
        else
            bot:Action_AttackMove(waitLoc)
        end
        return
    end
    local targetLoc = GetLaneFrontLocation(gameState.team, lane, fDeltaFromFront)
    if not botState.distanceToTargetLoc or math.abs(botState.distanceToTargetLoc - GetUnitToLocationDistance(bot, targetLoc)) > 50 then
        updateBotStateCache(bot, targetLoc)
    end
    local isFinishing = IsFinishing(lane)
    local isGroupHealthy = jmz.IsCommittedToPush(bot) and #alliesHere >= 3 and botHp > 0.6
    if not (isFinishing and botHp > 0.4) and not isGroupHealthy and jmz.IsValidBuilding(nEnemyTowers[1]) and (nEnemyTowers[1]:GetAttackTarget() == bot or nEnemyTowers[1]:GetAttackTarget() ~= bot and bot:WasRecentlyDamagedByTower(#nAllyCreeps <= 2 and 4 or 2)) then
        local nDamage = nEnemyTowers[1]:GetAttackDamage() * nEnemyTowers[1]:GetAttackSpeed() * 5 - bot:GetHealthRegen() * 5
        if bot:GetActualIncomingDamage(nDamage, DamageType.Physical) / bot:GetHealth() > 0.15 or #nAllyCreeps > 2 then
            local retreat = math.min(fDeltaFromFront - 200, -300)
            local retreatLoc = GetLaneFrontLocation(gameState.team, lane, retreat)
            bot:Action_MoveToLocation(retreatLoc)
            return
        end
    end
    hEnemyAncient = gameState.enemyAncient
    if hEnemyAncient and botState.distanceToAncient < ANCIENT_ATTACK_RANGE and jmz.CanBeAttacked(hEnemyAncient) and not ____exports.HasBackdoorProtect(hEnemyAncient) and (isFinishing or #alliesHere >= #enemiesHere) then
        bot:SetTarget(hEnemyAncient)
        bot:Action_AttackUnit(hEnemyAncient, true)
        return
    end
    if isFinishing then
        local building = SelectOrStickHGTarget(bot, lane, targetLoc)
        if building and jmz.IsInRange(bot, building, botAttackRange + 400) then
            bot:Action_AttackUnit(building, true)
            return
        end
    end
    local nRange = math.min(700 + botAttackRange, 1600)
    if hEnemyAncient and botState.distanceToAncient < 2600 then
        nRange = 1600
    end
    local nCreeps = botState.nearbyCreeps
    local creepCacheKey = (("specialCreeps_" .. tostring(bot:GetPlayerID())) .. "_") .. tostring(math.floor(now * 5))
    nCreeps = getCachedData(
        creepCacheKey,
        0.2,
        function() return ____exports.GetSpecialUnitsNearby(bot, nCreeps, nRange) end
    )
    local vTeamFountain = locationState.teamFountain
    local bTowerNearby = jmz.IsValidBuilding(nEnemyTowers[1])
    local towerDistanceToFountain = bTowerNearby and GetUnitToLocationDistance(nEnemyTowers[1], vTeamFountain) or 0
    for ____, creep in ipairs(nCreeps) do
        do
            local __continue319
            repeat
                if not jmz.IsValid(creep) or not jmz.CanBeAttacked(creep) then
                    __continue319 = true
                    break
                end
                if jmz.IsTormentor(creep) or jmz.IsRoshan(creep) then
                    __continue319 = true
                    break
                end
                if bTowerNearby and GetUnitToLocationDistance(creep, vTeamFountain) >= towerDistanceToFountain then
                    __continue319 = true
                    break
                end
                bot:Action_AttackUnit(creep, true)
                return
            until true
            if not __continue319 then
                break
            end
        end
    end
    local hgTarget = SelectOrStickHGTarget(bot, lane, targetLoc)
    if hgTarget then
        if jmz.IsInRange(bot, hgTarget, botAttackRange + 150) then
            bot:Action_AttackUnit(hgTarget, true)
        else
            bot:Action_MoveToLocation(hgTarget:GetLocation())
        end
        return
    end
    if botState.distanceToTargetLoc > 500 then
        bot:Action_MoveToLocation(targetLoc)
        return
    else
        if DotaTime() >= fNextMovementTime then
            local attackMoveLoc = jmz.GetRandomLocationWithinDist(targetLoc, 0, 400)
            bot:Action_AttackMove(attackMoveLoc)
            fNextMovementTime = DotaTime() + RandomFloat(0.05, 0.3)
            return
        end
    end
end
function ____exports.TryClearingOtherLaneHighGround(_bot, vLocation)
    local gameState = updateGameStateCache()
    local unitState = updateUnitStateCache()
    local unitList = unitState.enemyBuildings
    local function IsValid(building)
        return jmz.IsValidBuilding(building) and jmz.CanBeAttacked(building) and not ____exports.HasBackdoorProtect(building)
    end
    local hBarrackTarget = nil
    local best = math.huge
    for ____, barrack in ipairs(unitList) do
        if IsValid(barrack) and (barrack == GetBarracks(gameState.enemyTeam, Barracks.TopMelee) or barrack == GetBarracks(gameState.enemyTeam, Barracks.TopRanged) or barrack == GetBarracks(gameState.enemyTeam, Barracks.MidMelee) or barrack == GetBarracks(gameState.enemyTeam, Barracks.MidRanged) or barrack == GetBarracks(gameState.enemyTeam, Barracks.BotMelee) or barrack == GetBarracks(gameState.enemyTeam, Barracks.BotRanged)) then
            local d = GetUnitToLocationDistance(barrack, vLocation)
            if d < best then
                hBarrackTarget = barrack
                best = d
            end
        end
    end
    if hBarrackTarget then
        return hBarrackTarget
    end
    local hTowerTarget = nil
    best = math.huge
    for ____, tower in ipairs(unitList) do
        if IsValid(tower) and (tower == GetTower(gameState.enemyTeam, Tower.Top3) or tower == GetTower(gameState.enemyTeam, Tower.Mid3) or tower == GetTower(gameState.enemyTeam, Tower.Bot3)) then
            local d = GetUnitToLocationDistance(tower, vLocation)
            if d < best then
                hTowerTarget = tower
                best = d
            end
        end
    end
    if hTowerTarget then
        return hTowerTarget
    end
    return nil
end
function ____exports.CanBeAttacked(building)
    return not not building and building:CanBeSeen() and not building:IsInvulnerable()
end
--- Estimate if staying in a tower's zone is too dangerous over fDuration seconds
function ____exports.IsInDangerWithinTower(hUnit, fThreshold, fDuration)
    local unitState = updateUnitStateCache()
    local totalDamage = 0
    for ____, enemy in ipairs(unitState.enemyHeroes) do
        if jmz.IsValid(enemy) and jmz.IsInRange(hUnit, enemy, 1600) and (enemy:GetAttackTarget() == hUnit or jmz.IsChasingTarget(enemy, hUnit)) then
            totalDamage = totalDamage + hUnit:GetActualIncomingDamage(
                enemy:GetAttackDamage() * enemy:GetAttackSpeed() * fDuration,
                DamageType.Physical
            )
        end
    end
    return totalDamage / hUnit:GetHealth() * 1.2 > fThreshold
end
function ____exports.IsHealthyInsideFountain(hUnit)
    return hUnit:HasModifier("modifier_fountain_aura_buff") and jmz.GetHP(hUnit) > 0.9 and jmz.GetMP(hUnit) > 0.85
end
function ____exports.GetAllyHeroesAttackingUnit(hUnit)
    local unitState = updateUnitStateCache()
    local out = {}
    for ____, ally in ipairs(unitState.alliedHeroes) do
        if jmz.IsValidHero(ally) and not jmz.IsSuspiciousIllusion(ally) and not jmz.IsMeepoClone(ally) and ally:GetAttackTarget() == hUnit then
            out[#out + 1] = ally
        end
    end
    return out
end
function ____exports.GetAllyCreepsAttackingUnit(hUnit)
    local unitState = updateUnitStateCache()
    local out = {}
    for ____, creep in ipairs(unitState.alliedCreeps) do
        if jmz.IsValid(creep) and creep:GetAttackTarget() == hUnit then
            out[#out + 1] = creep
        end
    end
    return out
end
--- Picks best high-ground objective with strict priority:
--   1) Barracks: melee > ranged (closest of each class)
--   2) Tier-3 towers (closest)
--   3) Fillers/others (closest)
-- Radius is the max distance from the bot; tie-breaker favors closer to targetLoc.
function ____exports.FindBestHGTarget(bot, radius, targetLoc)
    local gameState = updateGameStateCache()
    local unitState = updateUnitStateCache()
    local function isBarracks(u)
        return __TS__StringIncludes(
            u:GetUnitName(),
            "rax"
        )
    end
    local function isMeleeBarracks(u)
        return __TS__StringIncludes(
            u:GetUnitName(),
            "melee"
        )
    end
    local function isRangedBarracks(u)
        return __TS__StringIncludes(
            u:GetUnitName(),
            "ranged"
        )
    end
    local function isT3Tower(u)
        return u == GetTower(gameState.enemyTeam, Tower.Top3) or u == GetTower(gameState.enemyTeam, Tower.Mid3) or u == GetTower(gameState.enemyTeam, Tower.Bot3)
    end
    local function isT4Tower(u)
        return u == GetTower(gameState.enemyTeam, Tower.Base1) or u == GetTower(gameState.enemyTeam, Tower.Base2)
    end
    local bestMelee = nil
    local bestMeleeD = math.huge
    local bestRanged = nil
    local bestRangedD = math.huge
    local bestT3 = nil
    local bestT3D = math.huge
    local bestT4 = nil
    local bestT4D = math.huge
    local bestOther = nil
    local bestOtherD = math.huge
    for ____, b in ipairs(unitState.enemyBuildings) do
        if jmz.IsValidBuilding(b) and jmz.CanBeAttacked(b) and not ____exports.HasBackdoorProtect(b) then
            local dBot = GetUnitToUnitDistance(bot, b)
            if dBot <= radius then
                local dLoc = targetLoc and GetUnitToLocationDistance(b, targetLoc) or 0
                if isBarracks(b) then
                    if isMeleeBarracks(b) then
                        if dBot < bestMeleeD or dBot == bestMeleeD and dLoc < (bestMelee and GetUnitToLocationDistance(bestMelee, targetLoc) or dLoc) then
                            bestMelee = b
                            bestMeleeD = dBot
                        end
                    elseif isRangedBarracks(b) then
                        if dBot < bestRangedD or dBot == bestRangedD and dLoc < (bestRanged and GetUnitToLocationDistance(bestRanged, targetLoc) or dLoc) then
                            bestRanged = b
                            bestRangedD = dBot
                        end
                    end
                elseif isT3Tower(b) then
                    if dBot < bestT3D or dBot == bestT3D and dLoc < (bestT3 and GetUnitToLocationDistance(bestT3, targetLoc) or dLoc) then
                        bestT3 = b
                        bestT3D = dBot
                    end
                elseif isT4Tower(b) then
                    if dBot < bestT4D or dBot == bestT4D and dLoc < (bestT4 and GetUnitToLocationDistance(bestT4, targetLoc) or dLoc) then
                        bestT4 = b
                        bestT4D = dBot
                    end
                else
                    if dBot < bestOtherD or dBot == bestOtherD and dLoc < (bestOther and GetUnitToLocationDistance(bestOther, targetLoc) or dLoc) then
                        bestOther = b
                        bestOtherD = dBot
                    end
                end
            end
        end
    end
    return bestMelee or bestRanged or bestT3 or bestOther
end
return ____exports
