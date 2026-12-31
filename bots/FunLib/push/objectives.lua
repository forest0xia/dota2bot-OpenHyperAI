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
local Strategy = require(GetScriptDirectory().."/FunLib/aba_strategy")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local Barracks = ____dota.Barracks
local Lane = ____dota.Lane
local Tower = ____dota.Tower
local UnitType = ____dota.UnitType
local ____global_cache = require(GetScriptDirectory().."/FunLib/global_cache")
local getGlobalGameState = ____global_cache.getGlobalGameState
local ____cache = require(GetScriptDirectory().."/FunLib/push/cache")
local getBotUnitKey = ____cache.getBotUnitKey
local updateGameStateCache = ____cache.updateGameStateCache
local updateLocationStateCache = ____cache.updateLocationStateCache
local updateUnitStateCache = ____cache.updateUnitStateCache
local ____helpers = require(GetScriptDirectory().."/FunLib/push/helpers")
local GetLaneBuildingTier = ____helpers.GetLaneBuildingTier
local HasBackdoorProtect = ____helpers.HasBackdoorProtect
local IsEnemyTP = ____helpers.IsEnemyTP
--- === Objective selection stability (anti-thrash) ===
-- (kept from Lua; comments preserved)
local OBJECTIVE_STICKY_TIME = 1.2
local SWITCH_SCORE_MARGIN = 0.25
local OBJECTIVE_LEASH_RANGE = 2600
local SCORE_BARRACKS_MELEE = 0
local SCORE_BARRACKS_RANGED = 0.25
local SCORE_T3 = 0.5
local SCORE_T2 = 0.6
local SCORE_T1 = 0.65
local SCORE_T4 = 1.2
____exports.BASE_ANC_RADIUS = 2200
local ObjectiveState = {}
--- Ally presence should make a lane cheaper (more attractive)
local function presence_adjust(score, loc)
    local allies = #jmz.GetAlliesNearLoc(loc, 1600)
    return score / (1 + 0.25 * allies)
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
local function UnitIsT1(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Top1
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Mid1
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Bot1
    )
end
local function UnitIsT2(u)
    return u == GetTower(
        GetOpposingTeam(),
        Tower.Top2
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Mid2
    ) or u == GetTower(
        GetOpposingTeam(),
        Tower.Bot2
    )
end
function ____exports.UnitIsT3(u)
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
function ____exports.UnitIsT4(u)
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
--- Return the primary standing objective building for the given `lane` & `laneTier`.
function ____exports.GetCurrentLaneObjectiveBuilding(lane, laneTier)
    local enemyTeam = GetOpposingTeam()
    if lane == Lane.Top then
        if laneTier == 1 then
            return GetTower(enemyTeam, Tower.Top1)
        end
        if laneTier == 2 then
            return GetTower(enemyTeam, Tower.Top2)
        end
        if laneTier == 3 then
            return GetTower(enemyTeam, Tower.Top3) or GetBarracks(enemyTeam, Barracks.TopMelee) or GetBarracks(enemyTeam, Barracks.TopRanged)
        end
    elseif lane == Lane.Mid then
        if laneTier == 1 then
            return GetTower(enemyTeam, Tower.Mid1)
        end
        if laneTier == 2 then
            return GetTower(enemyTeam, Tower.Mid2)
        end
        if laneTier == 3 then
            return GetTower(enemyTeam, Tower.Mid3) or GetBarracks(enemyTeam, Barracks.MidMelee) or GetBarracks(enemyTeam, Barracks.MidRanged)
        end
    elseif lane == Lane.Bot then
        if laneTier == 1 then
            return GetTower(enemyTeam, Tower.Bot1)
        end
        if laneTier == 2 then
            return GetTower(enemyTeam, Tower.Bot2)
        end
        if laneTier == 3 then
            return GetTower(enemyTeam, Tower.Bot3) or GetBarracks(enemyTeam, Barracks.BotMelee) or GetBarracks(enemyTeam, Barracks.BotRanged)
        end
    end
    return GetTower(enemyTeam, Tower.Base1) or GetTower(enemyTeam, Tower.Base2) or GetAncient(enemyTeam)
end
--- Strictly verify that building `u` belongs to the active `lane` & `laneTier`!
-- Prevents bots standing near Mid Rax from locking onto enemy T4s when switching to Bot T2
-- (fixes the Match 3 30m Warlock/Lion/Storm base-lingering bug!).
local function BuildingBelongsToLaneObjective(u, lane, laneTier, allowBaseCore)
    if not UnitIsValidObjective(u) then
        return false
    end
    local enemyTeam = GetOpposingTeam()
    if laneTier == 1 then
        local ____temp_1
        if lane == Lane.Top then
            ____temp_1 = GetTower(enemyTeam, Tower.Top1)
        else
            local ____temp_0
            if lane == Lane.Mid then
                ____temp_0 = GetTower(enemyTeam, Tower.Mid1)
            else
                ____temp_0 = GetTower(enemyTeam, Tower.Bot1)
            end
            ____temp_1 = ____temp_0
        end
        local t1 = ____temp_1
        return u == t1
    end
    if laneTier == 2 then
        local ____temp_3
        if lane == Lane.Top then
            ____temp_3 = GetTower(enemyTeam, Tower.Top2)
        else
            local ____temp_2
            if lane == Lane.Mid then
                ____temp_2 = GetTower(enemyTeam, Tower.Mid2)
            else
                ____temp_2 = GetTower(enemyTeam, Tower.Bot2)
            end
            ____temp_3 = ____temp_2
        end
        local t2 = ____temp_3
        return u == t2
    end
    if laneTier == 3 then
        local ____temp_5
        if lane == Lane.Top then
            ____temp_5 = GetTower(enemyTeam, Tower.Top3)
        else
            local ____temp_4
            if lane == Lane.Mid then
                ____temp_4 = GetTower(enemyTeam, Tower.Mid3)
            else
                ____temp_4 = GetTower(enemyTeam, Tower.Bot3)
            end
            ____temp_5 = ____temp_4
        end
        local t3 = ____temp_5
        local ____temp_7
        if lane == Lane.Top then
            ____temp_7 = GetBarracks(enemyTeam, Barracks.TopMelee)
        else
            local ____temp_6
            if lane == Lane.Mid then
                ____temp_6 = GetBarracks(enemyTeam, Barracks.MidMelee)
            else
                ____temp_6 = GetBarracks(enemyTeam, Barracks.BotMelee)
            end
            ____temp_7 = ____temp_6
        end
        local rm = ____temp_7
        local ____temp_9
        if lane == Lane.Top then
            ____temp_9 = GetBarracks(enemyTeam, Barracks.TopRanged)
        else
            local ____temp_8
            if lane == Lane.Mid then
                ____temp_8 = GetBarracks(enemyTeam, Barracks.MidRanged)
            else
                ____temp_8 = GetBarracks(enemyTeam, Barracks.BotRanged)
            end
            ____temp_9 = ____temp_8
        end
        local rr = ____temp_9
        if u == t3 or u == rm or u == rr then
            return true
        end
        if not allowBaseCore then
            return false
        end
    end
    if allowBaseCore then
        return u == GetTower(enemyTeam, Tower.Base1) or u == GetTower(enemyTeam, Tower.Base2) or u == GetAncient(enemyTeam)
    end
    return false
end
--- Compute a score for an objective; lower is better.
-- Base priority + mild distance terms; prefer closer to the bot and to approach targetLoc.
local function ObjectiveScore(bot, u, targetLoc)
    if not UnitIsValidObjective(u) then
        return math.huge
    end
    if HasBackdoorProtect(u) then
        return math.huge
    end
    local base = 2
    if UnitIsMeleeBarracks(u) then
        base = SCORE_BARRACKS_MELEE
    elseif UnitIsRangedBarracks(u) then
        base = SCORE_BARRACKS_RANGED
    elseif ____exports.UnitIsT3(u) then
        base = SCORE_T3
    elseif UnitIsT2(u) then
        base = SCORE_T2
    elseif UnitIsT1(u) then
        base = SCORE_T1
    elseif ____exports.UnitIsT4(u) then
        base = SCORE_T4
    end
    local dBot = GetUnitToUnitDistance(bot, u)
    if dBot > OBJECTIVE_LEASH_RANGE then
        return math.huge
    end
    local d1 = dBot / 2000
    local d2 = targetLoc and GetUnitToLocationDistance(u, targetLoc) / 2500 or 0
    return base + 0.35 * d1 + 0.2 * d2
end
--- Decide whether to keep current target or switch to a better one (strictly scoped to `lane` & `laneTier`!)
function ____exports.SelectOrStickHGTarget(bot, lane, targetLoc)
    local unitKey = getBotUnitKey(bot)
    ObjectiveState[unitKey] = ObjectiveState[unitKey] or ({})
    ObjectiveState[unitKey][lane] = ObjectiveState[unitKey][lane] or ({})
    local state = ObjectiveState[unitKey][lane]
    local now = GameTime()
    local laneTier = GetLaneBuildingTier(lane)
    local gameState = getGlobalGameState()
    local allRazed = Strategy.AreAllLanesRazed()
    local allowBaseCore = allRazed or gameState.aliveEnemyCount == 0 and (Strategy.IsLaneRazed(Lane.Top) or Strategy.IsLaneRazed(Lane.Mid) or Strategy.IsLaneRazed(Lane.Bot))
    local current = state.target or nil
    if current and not BuildingBelongsToLaneObjective(current, lane, laneTier, allowBaseCore) then
        current = nil
        state.target = nil
        state.lockUntil = nil
    end
    if current and UnitIsValidObjective(current) and not HasBackdoorProtect(current) and now < (state.lockUntil or 0) then
        return current
    end
    local currentScore = current and ObjectiveScore(bot, current, targetLoc) or math.huge
    local unitState = updateUnitStateCache()
    local best = nil
    local bestScore = math.huge
    for ____, b in ipairs(unitState.enemyBuildings) do
        do
            local __continue45
            repeat
                if not BuildingBelongsToLaneObjective(b, lane, laneTier, allowBaseCore) then
                    __continue45 = true
                    break
                end
                local sc = ObjectiveScore(bot, b, targetLoc)
                if sc < bestScore then
                    best = b
                    bestScore = sc
                end
                __continue45 = true
            until true
            if not __continue45 then
                break
            end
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
function ____exports.WhichLaneToPush(_bot, _lane)
    if Strategy.AreAllLanesRazed() then
        return Lane.Mid
    end
    local activeCamp = Strategy.GetActivePushCampaign()
    if activeCamp and activeCamp.active and activeCamp.lane ~= nil and not Strategy.IsLaneRazed(activeCamp.lane) then
        return activeCamp.lane
    end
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
        if tp and IsEnemyTP(tp.playerid) then
            if jmz.GetDistance(vTop, tp.location) <= 1600 then
                countTop = countTop + 1
            elseif jmz.GetDistance(vMid, tp.location) <= 1600 then
                countMid = countMid + 1
            elseif jmz.GetDistance(vBot, tp.location) <= 1600 then
                countBot = countBot + 1
            end
        end
    end
    local topTier = GetLaneBuildingTier(Lane.Top)
    local midTier = GetLaneBuildingTier(Lane.Mid)
    local botTier = GetLaneBuildingTier(Lane.Bot)
    topLaneScore = topLaneScore * ((topTier <= 2 and countTop >= 2 and 0.22 or 0.05) * countTop + 1)
    midLaneScore = midLaneScore * ((midTier <= 2 and countMid >= 2 and 0.22 or 0.05) * countMid + 1)
    botLaneScore = botLaneScore * ((botTier <= 2 and countBot >= 2 and 0.22 or 0.05) * countBot + 1)
    local timeline = Strategy.GetPushTimelineState()
    local hgEval = Strategy.EvaluateHighGroundPush()
    local aliveEnemyT2 = 0
    for ____, tSlot in ipairs({Tower.Top2, Tower.Mid2, Tower.Bot2}) do
        local tw = GetTower(gameState.enemyTeam, tSlot)
        if tw ~= nil and tw:IsAlive() then
            aliveEnemyT2 = aliveEnemyT2 + 1
        end
    end
    if timeline.pushT1Now then
        if topTier == 1 then
            topLaneScore = topLaneScore * 0.25
        end
        if midTier == 1 then
            midLaneScore = midLaneScore * 0.25
        end
        if botTier == 1 then
            botLaneScore = botLaneScore * 0.25
        end
    elseif timeline.pushT2Now or aliveEnemyT2 >= 2 and not hgEval.allowed then
        if topTier <= 2 then
            topLaneScore = topLaneScore * 0.3
        end
        if midTier <= 2 then
            midLaneScore = midLaneScore * 0.3
        end
        if botTier <= 2 then
            botLaneScore = botLaneScore * 0.3
        end
    end
    if not hgEval.allowed or aliveEnemyT2 >= 2 and gameState.aliveEnemyCount > 1 then
        if topTier >= 3 then
            topLaneScore = topLaneScore * 4
        end
        if midTier >= 3 then
            midLaneScore = midLaneScore * 4
        end
        if botTier >= 3 then
            botLaneScore = botLaneScore * 4
        end
    end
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
    if midTier < 4 then
        midLaneScore = midLaneScore / 1.2
    end
    if topTier >= 4 then
        topLaneScore = math.huge
    end
    if midTier >= 4 then
        midLaneScore = math.huge
    end
    if botTier >= 4 then
        botLaneScore = math.huge
    end
    if topLaneScore < midLaneScore and topLaneScore < botLaneScore then
        return Lane.Top
    end
    if midLaneScore < topLaneScore and midLaneScore < botLaneScore then
        return Lane.Mid
    end
    if botLaneScore < topLaneScore and botLaneScore < midLaneScore then
        return Lane.Bot
    end
    if topTier < 4 and topTier <= midTier and topTier <= botTier then
        return Lane.Top
    end
    if midTier < 4 and midTier <= topTier and midTier <= botTier then
        return Lane.Mid
    end
    if botTier < 4 then
        return Lane.Bot
    end
    return Lane.Mid
end
return ____exports
