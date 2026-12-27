--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
local ____aba_hero_pos_weights = require(GetScriptDirectory().."/FunLib/aba_hero_pos_weights")
local HeroPositions = ____aba_hero_pos_weights.HeroPositions
local ____aba_draft_meta = require(GetScriptDirectory().."/FunLib/aba_draft_meta")
local DraftMeta = ____aba_draft_meta.DraftMeta
local ____aba_hero_roles_map = require(GetScriptDirectory().."/FunLib/aba_hero_roles_map")
local HeroRolesMap = ____aba_hero_roles_map.HeroRolesMap
local ____state = require(GetScriptDirectory().."/FunLib/cm/state")
local cmState = ____state.cmState
local MatchupsData = require(GetScriptDirectory().."/FretBots/matchups_data")
function ____exports.Clamp(x, lo, hi)
    if x < lo then
        return lo
    end
    if x > hi then
        return hi
    end
    return x
end
function ____exports.DampenSigned(x)
    if x == 0 then
        return 0
    end
    local mag = math.abs(x) ^ 0.85
    return x > 0 and mag or -mag
end
function ____exports.GetPosWeights(hero)
    local w = HeroPositions[hero]
    if w ~= nil then
        return w
    end
    return {
        20,
        20,
        20,
        20,
        20
    }
end
function ____exports.GetPosWeight(hero, pos)
    local w = ____exports.GetPosWeights(hero)
    local v = w[pos]
    return v ~= nil and v or 0
end
function ____exports.GetEnemyAdvantage(cand, enemy)
    local ____temp_0
    if MatchupsData ~= nil then
        ____temp_0 = MatchupsData[cand]
    else
        ____temp_0 = nil
    end
    local row = ____temp_0
    if row == nil then
        return 0
    end
    local v = row[enemy]
    return v ~= nil and v or 0
end
function ____exports.GetMetaBanScore(hero)
    local meta = DraftMeta[hero]
    if meta == nil then
        return 0
    end
    local wrPart = math.max(0, meta.winrate - 49) * 0.95
    local proPart = math.log(1 + meta.proContest) * 0.65
    local pickPart = meta.pickrate * 0.08
    return wrPart + proPart + pickPart
end
function ____exports.GetMetaPickScore(hero)
    local meta = DraftMeta[hero]
    if meta == nil then
        return 0
    end
    local wrPart = ____exports.Clamp((meta.winrate - 50) * 0.16, -0.9, 1.1)
    local proPart = math.min(
        0.65,
        math.log(1 + meta.proContest) * 0.1
    )
    return wrPart + proPart
end
function ____exports.ComputeSinglePosFit(hero, pos)
    local w = ____exports.GetPosWeight(hero, pos)
    local base
    if w >= 15 then
        base = 1 + math.log(w + 1) + 0.03 * w
    elseif w >= 5 then
        base = 0.2 * w - 2
    elseif w > 0 then
        base = -3.5 + 0.3 * w
    else
        base = -10
    end
    local roles = HeroRolesMap[hero]
    if roles ~= nil then
        if pos == 1 then
            base = base + roles.carry * 0.12 + roles.pusher * 0.04 - roles.support * 0.08
        elseif pos == 2 then
            base = base + roles.nuker * 0.1 + roles.carry * 0.08 + roles.escape * 0.05 - roles.support * 0.06
        elseif pos == 3 then
            base = base + roles.durable * 0.12 + roles.initiator * 0.1 - roles.support * 0.05
        elseif pos == 4 then
            base = base + roles.disabler * 0.08 + roles.initiator * 0.08 + roles.support * 0.06
        elseif pos == 5 then
            base = base + roles.support * 0.12 + roles.healer * 0.08 - roles.carry * 0.08
        end
    end
    return base
end
function ____exports.SolveBestPositions(heroes)
    local n = math.min(5, #heroes)
    local bestScore = -1000000000
    local bestMap = {}
    local used = {}
    local current = {}
    local function backtrack(idx, accScore)
        if idx >= n then
            if accScore > bestScore then
                bestScore = accScore
                bestMap = {}
                do
                    local k = 0
                    while k < n do
                        bestMap[k + 1] = current[k + 1]
                        k = k + 1
                    end
                end
            end
            return
        end
        local h = heroes[idx + 1]
        do
            local pos = 1
            while pos <= 5 do
                if not used[pos] then
                    used[pos] = true
                    current[idx + 1] = pos
                    backtrack(
                        idx + 1,
                        accScore + ____exports.ComputeSinglePosFit(h, pos)
                    )
                    used[pos] = false
                end
                pos = pos + 1
            end
        end
    end
    if n == 0 then
        return {assignment = {}, usedPositions = {}, openPositions = {
            1,
            2,
            3,
            4,
            5
        }, totalScore = 0}
    end
    backtrack(0, 0)
    local assignment = {}
    local usedPositions = {}
    do
        local k = 0
        while k < n do
            local p = bestMap[k + 1]
            assignment[heroes[k + 1]] = p
            usedPositions[p] = true
            k = k + 1
        end
    end
    local openPositions = {}
    do
        local pos = 1
        while pos <= 5 do
            if not usedPositions[pos] then
                openPositions[#openPositions + 1] = pos
            end
            pos = pos + 1
        end
    end
    return {assignment = assignment, usedPositions = usedPositions, openPositions = openPositions, totalScore = bestScore}
end
function ____exports.CountOpenFlexiblePositions(hero, openPositions)
    local cnt = 0
    for ____, pos in ipairs(openPositions) do
        if ____exports.GetPosWeight(hero, pos) >= 15 then
            cnt = cnt + 1
        end
    end
    return cnt
end
function ____exports.EvaluateArchetypeBonus(hero, openPositions)
    local r = HeroRolesMap[hero]
    if cmState.draftArchetype == "BALANCED_FLEX" then
        return ____exports.CountOpenFlexiblePositions(hero, openPositions) >= 2 and 1.3 or 0
    end
    if r == nil then
        return 0
    end
    if cmState.draftArchetype == "TEAMFIGHT" then
        return r.initiator * 0.6 + r.disabler * 0.45 + r.nuker * 0.25
    end
    if cmState.draftArchetype == "TEMPO_PUSH" then
        return r.pusher * 0.85 + r.durable * 0.4 + r.healer * 0.55
    end
    if cmState.draftArchetype == "PICKOFF_GANK" then
        return r.nuker * 0.55 + r.escape * 0.55 + r.disabler * 0.4
    end
    return r.carry * 0.55 + r.healer * 0.75 + r.support * 0.35
end
function ____exports.EvaluateCompBalance(allyDrafted, cand)
    local r = HeroRolesMap[cand]
    if r == nil then
        return 0
    end
    local disablers = 0
    local initiators = 0
    local durables = 0
    local pushers = 0
    local meleeCount = 0
    local rangedCount = 0
    for ____, a in ipairs(allyDrafted) do
        local ar = HeroRolesMap[a]
        if ar ~= nil then
            if ar.disabler >= 2 then
                disablers = disablers + 1
            end
            if ar.initiator >= 2 then
                initiators = initiators + 1
            end
            if ar.durable >= 2 then
                durables = durables + 1
            end
            if ar.pusher >= 1 then
                pushers = pushers + 1
            end
            if ar.ranged == 0 then
                meleeCount = meleeCount + 1
            else
                rangedCount = rangedCount + 1
            end
        end
    end
    local bonus = 0
    local teamSize = #allyDrafted
    if teamSize >= 2 and disablers < 2 then
        if r.disabler >= 2 then
            bonus = bonus + (disablers == 0 and teamSize >= 3 and 1.8 or 1)
        elseif r.disabler == 1 then
            bonus = bonus + 0.35
        elseif disablers == 0 and teamSize >= 3 then
            bonus = bonus - 0.8
        end
    end
    if teamSize >= 2 and initiators == 0 and durables == 0 then
        if r.initiator >= 2 or r.durable >= 2 then
            bonus = bonus + 1.3
        end
    elseif teamSize >= 3 and initiators == 0 then
        if r.initiator >= 2 then
            bonus = bonus + 0.8
        end
    end
    if teamSize >= 3 and pushers == 0 and r.pusher >= 1 then
        bonus = bonus + 0.7
    end
    if meleeCount >= 3 and r.ranged == 0 then
        bonus = bonus - 1.5
    end
    if rangedCount >= 4 and r.ranged == 1 and durables == 0 and r.durable < 2 then
        bonus = bonus - 1.1
    end
    return bonus
end
function ____exports.SoftmaxPickTop(scored, topK, temperature)
    local limit = math.min(topK, #scored)
    if limit <= 1 then
        return scored[1]
    end
    local bestScore = scored[1].score
    local temp = math.max(0.25, temperature)
    local expWeights = {}
    local totalW = 0
    do
        local i = 0
        while i < limit do
            local diff = scored[i + 1].score - bestScore
            local w = math.exp(____exports.Clamp(diff / temp, -12, 0))
            expWeights[#expWeights + 1] = w
            totalW = totalW + w
            i = i + 1
        end
    end
    local roll = RandomFloat(0, totalW)
    local acc = 0
    do
        local i = 0
        while i < limit do
            acc = acc + expWeights[i + 1]
            if roll <= acc then
                return scored[i + 1]
            end
            i = i + 1
        end
    end
    return scored[1]
end
return ____exports
