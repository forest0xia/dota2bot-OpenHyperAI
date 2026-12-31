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
-- End of Lua Library inline imports
local ____exports = {}
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Barracks = ____dota.Barracks
local Lane = ____dota.Lane
local Tower = ____dota.Tower
local ____utils = require(GetScriptDirectory().."/FunLib/utils")
local GetLocationToLocationDistance = ____utils.GetLocationToLocationDistance
local ____cache = require(GetScriptDirectory().."/FunLib/defend/cache")
local CACHE_ENEMY_AROUND_LOC_HZ = ____cache.CACHE_ENEMY_AROUND_LOC_HZ
local CACHE_LASTSEEN_WINDOW = ____cache.CACHE_LASTSEEN_WINDOW
local GetHighGroundEdgeWaitPoint = ____cache.GetHighGroundEdgeWaitPoint
local IsValidBuildingTarget = ____cache.IsValidBuildingTarget
local nTeam = ____cache.nTeam
local updateDefendGameStateCache = ____cache.updateDefendGameStateCache
local updateDefendUnitStateCache = ____cache.updateDefendUnitStateCache
function ____exports.GetFurthestBuildingOnLane(lane)
    local cacheKey = (("FurthestBuildingOnLane:" .. tostring(nTeam)) .. ":") .. tostring(lane or -1)
    local cachedVar = jmz.Utils.GetCachedVars(cacheKey, 1)
    if cachedVar ~= nil then
        return cachedVar
    end
    local res = ____exports.GetFurthestBuildingOnLaneHelper(lane)
    jmz.Utils.SetCachedVars(cacheKey, res)
    return res
end
function ____exports.GetFurthestBuildingOnLaneHelper(lane)
    local team = nTeam
    local b
    local function hpMul(u, lo, hi, mlo, mhi)
        if not u:CanBeSeen() then
            return mhi
        end
        local maxHp = u:GetMaxHealth()
        if maxHp <= 0 then
            return mhi
        end
        local nHealth = u:GetHealth() / maxHp
        return RemapValClamped(
            nHealth,
            lo,
            hi,
            mlo,
            mhi
        )
    end
    if lane == Lane.Top then
        b = GetTower(team, Tower.Top1)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    0.5,
                    1
                ),
                1
            }
        end
        b = GetTower(team, Tower.Top2)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    1,
                    2
                ),
                2
            }
        end
        b = GetTower(team, Tower.Top3)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    1.5,
                    2
                ),
                3
            }
        end
        b = GetBarracks(team, Barracks.TopMelee)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetBarracks(team, Barracks.TopRanged)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetTower(team, Tower.Base1)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetTower(team, Tower.Base2)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetAncient(team)
        if IsValidBuildingTarget(b) then
            return {b, 3, 4}
        end
    elseif lane == Lane.Mid then
        b = GetTower(team, Tower.Mid1)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    0.5,
                    1
                ),
                1
            }
        end
        b = GetTower(team, Tower.Mid2)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    1,
                    2
                ),
                2
            }
        end
        b = GetTower(team, Tower.Mid3)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    1.5,
                    2
                ),
                3
            }
        end
        b = GetBarracks(team, Barracks.MidMelee)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetBarracks(team, Barracks.MidRanged)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetTower(team, Tower.Base1)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetTower(team, Tower.Base2)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetAncient(team)
        if IsValidBuildingTarget(b) then
            return {b, 3, 4}
        end
    else
        b = GetTower(team, Tower.Bot1)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    0.5,
                    1
                ),
                1
            }
        end
        b = GetTower(team, Tower.Bot2)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    1,
                    2
                ),
                2
            }
        end
        b = GetTower(team, Tower.Bot3)
        if IsValidBuildingTarget(b) then
            return {
                b,
                hpMul(
                    b,
                    0.25,
                    1,
                    1.5,
                    2
                ),
                3
            }
        end
        b = GetBarracks(team, Barracks.BotMelee)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetBarracks(team, Barracks.BotRanged)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetTower(team, Tower.Base1)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetTower(team, Tower.Base2)
        if IsValidBuildingTarget(b) then
            return {b, 2.5, 3}
        end
        b = GetAncient(team)
        if IsValidBuildingTarget(b) then
            return {b, 3, 4}
        end
    end
    return {nil, 1, 0}
end
local _threatLaneSticky = {lane = Lane.Mid, ["until"] = -1}
local fTraveBootsDefendTime = 0
local _cacheEnemyAroundLoc = {}
local function _q(v)
    return v and (tostring(math.floor(v.x / 200) * 200) .. ":") .. tostring(math.floor(v.y / 200) * 200) or "0:0"
end
local function _keyLoc(v, r)
    return (_q(v) .. "|") .. tostring(math.floor(r or 0))
end
local function _recentHeroCountNear(loc, r, window)
    if window == nil then
        window = CACHE_LASTSEEN_WINDOW
    end
    local gameState = updateDefendGameStateCache()
    local cnt = 0
    for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
        do
            local __continue5
            repeat
                if not IsHeroAlive(id) then
                    __continue5 = true
                    break
                end
                local info = GetHeroLastSeenInfo(id)
                if info and info[1] and info[1].time_since_seen <= window and GetLocationToLocationDistance(info[1].location, loc) <= r then
                    cnt = cnt + 1
                end
                __continue5 = true
            until true
            if not __continue5 then
                break
            end
        end
    end
    return cnt
end
function ____exports.WeightedEnemiesAroundLocation(vLoc, nRadius)
    local now = DotaTime()
    local key = _keyLoc(vLoc, nRadius)
    local c = _cacheEnemyAroundLoc[key]
    if c and now - c.t <= CACHE_ENEMY_AROUND_LOC_HZ then
        return c.count
    end
    local unitState = updateDefendUnitStateCache()
    local count = 0
    for ____, unit in ipairs(unitState.enemies) do
        if jmz.IsValid(unit) and GetUnitToLocationDistance(unit, vLoc) <= nRadius then
            local name = unit:GetUnitName()
            if jmz.IsValidHero(unit) and not jmz.IsSuspiciousIllusion(unit) then
                count = count + (jmz.IsCore(unit) and 1 or 0.5)
            elseif __TS__StringIncludes(name, "upgraded_mega") then
                count = count + 0.6
            elseif __TS__StringIncludes(name, "upgraded") then
                count = count + 0.4
            elseif __TS__StringIncludes(name, "siege") and not __TS__StringIncludes(name, "upgraded") then
                count = count + 0.5
            elseif __TS__StringIncludes(name, "warlock_golem") or __TS__StringIncludes(name, "lone_druid_bear") then
                count = count + 1
            elseif unit:IsCreep() or unit:IsAncientCreep() or unit:IsDominated() or unit:HasModifier("modifier_chen_holy_persuasion") or unit:HasModifier("modifier_dominated") then
                count = count + 0.2
            end
        end
    end
    count = math.floor(count)
    _cacheEnemyAroundLoc[key] = {t = now, count = count}
    return count
end
function ____exports.GetThreatenedLane()
    local lanes = {Lane.Top, Lane.Mid, Lane.Bot}
    local bestLane = lanes[1]
    local bestScore = -1
    local anyLaneHasHGEnemies = false
    local ourAncient = GetAncient(nTeam)
    local enemiesAtBase = ourAncient ~= nil and jmz.GetLastSeenEnemiesNearLoc(
        ourAncient:GetLocation(),
        2600
    ) or ({})
    local laneHgCounts = {}
    for ____, ln in ipairs(lanes) do
        local bld, _urgent, tier = unpack(____exports.GetFurthestBuildingOnLane(ln))
        local anchor = IsValidBuildingTarget(bld) and tier < 3 and bld:GetLocation() or GetHighGroundEdgeWaitPoint(nTeam, ln)
        local enemyHeroCnt = _recentHeroCountNear(anchor, 1800)
        local score = enemyHeroCnt * 10
        local hgEdge = GetHighGroundEdgeWaitPoint(nTeam, ln)
        local enemiesAtHGBuilding = jmz.GetLastSeenEnemiesNearLoc(hgEdge, 2000)
        laneHgCounts[ln] = #enemiesAtHGBuilding
        if #enemiesAtHGBuilding >= 1 then
            anyLaneHasHGEnemies = true
            score = 999 + #enemiesAtHGBuilding * 10 + enemyHeroCnt + (tier >= 3 and 5 or 0)
        end
        if enemyHeroCnt == 0 and #enemiesAtHGBuilding == 0 then
            local creepEq = math.min(
                ____exports.WeightedEnemiesAroundLocation(anchor, 1200) * 0.4,
                0.9
            )
            score = score + creepEq
        end
        if ln == Lane.Mid and #enemiesAtHGBuilding == 0 then
            score = score * 1.2
        end
        if score > bestScore then
            bestScore = score
            bestLane = ln
        end
    end
    if not anyLaneHasHGEnemies and #enemiesAtBase >= 1 then
        local bx = 0
        local by = 0
        local bCnt = 0
        local gameState = updateDefendGameStateCache()
        for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
            do
                local __continue28
                repeat
                    if not IsHeroAlive(id) then
                        __continue28 = true
                        break
                    end
                    local info = GetHeroLastSeenInfo(id)
                    if info and info[1] and info[1].location and info[1].time_since_seen <= CACHE_LASTSEEN_WINDOW then
                        if ourAncient ~= nil and GetLocationToLocationDistance(
                            info[1].location,
                            ourAncient:GetLocation()
                        ) <= 2600 then
                            bx = bx + info[1].location.x
                            by = by + info[1].location.y
                            bCnt = bCnt + 1
                        end
                    end
                    __continue28 = true
                until true
                if not __continue28 then
                    break
                end
            end
        end
        if bCnt > 0 then
            local baseCent = Vector(bx / bCnt, by / bCnt, 256)
            local closestLn = bestLane
            local closestD = math.huge
            for ____, ln in ipairs(lanes) do
                local _b, _u, tLn = unpack(____exports.GetFurthestBuildingOnLane(ln))
                local d = GetLocationToLocationDistance(
                    baseCent,
                    GetHighGroundEdgeWaitPoint(nTeam, ln)
                ) - (tLn >= 3 and 600 or 0)
                if d < closestD then
                    closestD = d
                    closestLn = ln
                end
            end
            bestLane = closestLn
        end
    end
    local stickyStillValid = not anyLaneHasHGEnemies or (laneHgCounts[_threatLaneSticky.lane] or 0) >= 1
    if DotaTime() <= _threatLaneSticky["until"] and stickyStillValid then
        return _threatLaneSticky.lane
    end
    _threatLaneSticky = {
        lane = bestLane,
        ["until"] = DotaTime() + 1.8
    }
    return bestLane
end
local function GetClosestAllyPos(tPosList, vLocation)
    local bestPos = nil
    local bestDist = math.huge
    do
        local i = 1
        while i <= 5 do
            local m = GetTeamMember(i)
            if jmz.IsValidHero(m) then
                local p = jmz.GetPosition(m)
                do
                    local j = 1
                    while j <= #tPosList do
                        if p == tPosList[j + 1] then
                            local d = GetUnitToLocationDistance(m, vLocation)
                            if d < bestDist then
                                bestDist = d
                                bestPos = p
                            end
                        end
                        j = j + 1
                    end
                end
            end
            i = i + 1
        end
    end
    return bestPos or tPosList[1]
end
local function IsThereNoTeammateTravelBootsDefender(bot)
    local unitState = updateDefendUnitStateCache()
    for ____, m in ipairs(unitState.teamMembers) do
        if bot ~= m and jmz.IsValidHero(m) and m.travel_boots_defender == true then
            return false
        end
    end
    return true
end
function ____exports.ShouldDefend(bot, hBuilding, nRadius)
    if not IsValidBuildingTarget(hBuilding) then
        return false
    end
    local gameState = updateDefendGameStateCache()
    local enemyHeroNearby = 0
    for ____, id in ipairs(GetTeamPlayers(gameState.enemyTeam)) do
        if IsHeroAlive(id) then
            local info = GetHeroLastSeenInfo(id)
            if info ~= nil then
                local d = info[1]
                if d ~= nil and d.time_since_seen <= CACHE_LASTSEEN_WINDOW and GetUnitToLocationDistance(hBuilding, d.location) <= 1600 then
                    enemyHeroNearby = enemyHeroNearby + 1
                end
            end
        end
    end
    local unitState = updateDefendUnitStateCache()
    local creepWeights = 0
    for ____, unit in ipairs(unitState.enemyCreeps) do
        if jmz.IsValid(unit) and GetUnitToUnitDistance(hBuilding, unit) <= nRadius then
            local name = unit:GetUnitName()
            if __TS__StringIncludes(name, "siege") and not __TS__StringIncludes(name, "upgraded") then
                creepWeights = creepWeights + 0.5
            elseif __TS__StringIncludes(name, "upgraded_mega") then
                creepWeights = creepWeights + 0.6
            elseif __TS__StringIncludes(name, "upgraded") then
                creepWeights = creepWeights + 0.4
            elseif __TS__StringIncludes(name, "warlock_golem") or __TS__StringIncludes(name, "shadow_shaman_ward") then
                creepWeights = creepWeights + 1
            elseif __TS__StringIncludes(name, "lone_druid_bear") then
                enemyHeroNearby = enemyHeroNearby + 1
            elseif unit:IsCreep() or unit:IsAncientCreep() or unit:IsDominated() or unit:HasModifier("modifier_chen_holy_persuasion") or unit:HasModifier("modifier_dominated") then
                creepWeights = creepWeights + 0.2
            end
        end
    end
    local nNearby = enemyHeroNearby + math.floor(creepWeights)
    local pos = jmz.GetPosition(bot)
    local result = false
    if nNearby == 1 then
        if pos == 2 or pos == GetClosestAllyPos(
            {4, 5},
            hBuilding:GetLocation()
        ) then
            result = true
        end
    elseif nNearby == 2 then
        if pos == 2 or pos == 3 or pos == GetClosestAllyPos(
            {4, 5},
            hBuilding:GetLocation()
        ) or pos == 1 and GetUnitToUnitDistance(bot, hBuilding) <= 3200 then
            result = true
        end
    elseif nNearby == 3 then
        if pos == 2 or pos == 3 or pos == 4 or pos == 5 or pos == 1 and GetUnitToUnitDistance(bot, hBuilding) <= 3200 then
            result = true
        end
    elseif nNearby >= 4 then
        result = true
    end
    if not result then
        if DotaTime() - fTraveBootsDefendTime >= 20 then
            bot.travel_boots_defender = false
        end
        if bot:GetUnitName() == "npc_dota_hero_tinker" and bot:GetLevel() >= 6 and jmz.CanCastAbility(bot:GetAbilityByName("tinker_keen_teleport")) and IsThereNoTeammateTravelBootsDefender(bot) then
            bot.travel_boots_defender = true
            fTraveBootsDefendTime = DotaTime()
            result = true
        else
            local boots = jmz.GetItem2(bot, "item_travel_boots") or jmz.GetItem2(bot, "item_travel_boots_2")
            if jmz.CanCastAbility(boots) and IsThereNoTeammateTravelBootsDefender(bot) then
                bot.travel_boots_defender = true
                fTraveBootsDefendTime = DotaTime()
                result = true
            end
        end
        if not result and pos == GetClosestAllyPos(
            {2, 3},
            hBuilding:GetLocation()
        ) then
            result = true
        end
    end
    local underFire = bot:WasRecentlyDamagedByAnyHero(5)
    if underFire and result then
        local closestPos = GetClosestAllyPos(
            {2, 3, 4, 5},
            hBuilding:GetLocation()
        )
        if jmz.GetPosition(bot) ~= closestPos then
            return false
        end
    end
    return result
end
return ____exports
