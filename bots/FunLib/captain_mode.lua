--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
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
-- End of Lua Library inline imports
local ____exports = {}
local GetPosWeights, GetPosWeight, CountOpenFlexiblePositions
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local GameMode = ____dota.GameMode
local GameState = ____dota.GameState
local HeroPickState = ____dota.HeroPickState
local Lane = ____dota.Lane
local Team = ____dota.Team
local ____aba_hero_pos_weights = require(GetScriptDirectory().."/FunLib/aba_hero_pos_weights")
local HeroPositions = ____aba_hero_pos_weights.HeroPositions
local ____aba_draft_meta = require(GetScriptDirectory().."/FunLib/aba_draft_meta")
local DraftMeta = ____aba_draft_meta.DraftMeta
local IsHeroCMEnabled = ____aba_draft_meta.IsHeroCMEnabled
local ____aba_hero_roles_map = require(GetScriptDirectory().."/FunLib/aba_hero_roles_map")
local HeroRolesMap = ____aba_hero_roles_map.HeroRolesMap
local ____aba_matchups = require(GetScriptDirectory().."/FunLib/aba_matchups")
local GetSynergyScore = ____aba_matchups.GetSynergyScore
local IsCounter = ____aba_matchups.IsCounter
local IsSynergy = ____aba_matchups.IsSynergy
local RoleModule = require(GetScriptDirectory().."/FunLib/aba_role")
function GetPosWeights(hero)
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
function GetPosWeight(hero, pos)
    local w = GetPosWeights(hero)
    local v = w[pos]
    return v ~= nil and v or 0
end
function CountOpenFlexiblePositions(hero, openPositions)
    local cnt = 0
    for ____, pos in ipairs(openPositions) do
        if GetPosWeight(hero, pos) >= 15 then
            cnt = cnt + 1
        end
    end
    return cnt
end
local MatchupsData = require(GetScriptDirectory().."/FretBots/matchups_data")
____exports.PairsHeroNameNRole = {TEAM_RADIANT = {}, TEAM_DIRE = {}}
local HeroLanes = {TEAM_RADIANT = {
    [1] = Lane.Bot,
    [2] = Lane.Mid,
    [3] = Lane.Top,
    [4] = Lane.Top,
    [5] = Lane.Bot
}, TEAM_DIRE = {
    [1] = Lane.Top,
    [2] = Lane.Mid,
    [3] = Lane.Bot,
    [4] = Lane.Bot,
    [5] = Lane.Top
}}
local allBotHeroes = {}
local externalBanSet = {}
local sessionRejectedHeroes = {}
local allHeroesClaimed = false
local humanPick = {}
local trackedState = -1
local stateEnteredAt = 0
local phaseActDelay = 1.2
local actedInState = false
local lastAttemptHero = ""
local lastAttemptTime = -999
local HUMAN_CAPTAIN_GRACE_SEC = 6.5
local BOT_CAPTAIN_DELAY_SEC = 0.5
local captainPickEnteredAt = -1
local claimPhaseEnteredAt = -1
local ALL_ARCHETYPES = {
    "TEAMFIGHT",
    "TEMPO_PUSH",
    "PICKOFF_GANK",
    "FOUR_PROTECT_ONE",
    "BALANCED_FLEX"
}
local personalityInitialized = false
local draftArchetype = "BALANCED_FLEX"
local captainComfort = {}
local banFearJitter = {}
local reverseJitter = {}
local reverseTheme = nil
local function GetNow()
    if RealTime ~= nil then
        return RealTime()
    end
    return GameTime()
end
local function InitDraftPersonalityOnce(heroes)
    if personalityInitialized or #heroes == 0 then
        return
    end
    personalityInitialized = true
    draftArchetype = ALL_ARCHETYPES[RandomInt(1, #ALL_ARCHETYPES)]
    captainComfort = {}
    banFearJitter = {}
    reverseJitter = {}
    for ____, h in ipairs(heroes) do
        local comfort = RandomFloat(-2, 2.4)
        if RandomInt(1, 100) <= 15 then
            comfort = comfort + RandomFloat(1, 2.2)
        end
        captainComfort[h] = comfort
        banFearJitter[h] = RandomFloat(-1.4, 2)
        reverseJitter[h] = RandomFloat(-2.6, 2.6)
    end
    print("[CM] Draft personality initialized: archetype=" .. draftArchetype)
end
local function EvaluateArchetypeBonus(hero, openPositions)
    local r = HeroRolesMap[hero]
    if draftArchetype == "BALANCED_FLEX" then
        return CountOpenFlexiblePositions(hero, openPositions) >= 2 and 1.3 or 0
    end
    if r == nil then
        return 0
    end
    if draftArchetype == "TEAMFIGHT" then
        return r.initiator * 0.6 + r.disabler * 0.45 + r.nuker * 0.25
    end
    if draftArchetype == "TEMPO_PUSH" then
        return r.pusher * 0.85 + r.durable * 0.4 + r.healer * 0.55
    end
    if draftArchetype == "PICKOFF_GANK" then
        return r.nuker * 0.55 + r.escape * 0.55 + r.disabler * 0.4
    end
    return r.carry * 0.55 + r.healer * 0.75 + r.support * 0.35
end
local lastLaneSignature = {TEAM_RADIANT = "", TEAM_DIRE = ""}
local function GetTeamName(team)
    return team == Team.Radiant and "TEAM_RADIANT" or "TEAM_DIRE"
end
local function PosToRoleString(pos)
    if pos == 1 then
        return "carry"
    end
    if pos == 2 then
        return "midlaner"
    end
    if pos == 3 then
        return "offlaner"
    end
    return "support"
end
local function PosToLane(team, pos)
    if pos == 2 then
        return Lane.Mid
    end
    if pos == 1 or pos == 5 then
        return team == Team.Radiant and Lane.Bot or Lane.Top
    end
    return team == Team.Radiant and Lane.Top or Lane.Bot
end
local function Clamp(x, lo, hi)
    if x < lo then
        return lo
    end
    if x > hi then
        return hi
    end
    return x
end
local function DampenSigned(x)
    if x == 0 then
        return 0
    end
    local mag = math.abs(x) ^ 0.85
    return x > 0 and mag or -mag
end
local function GetEnemyAdvantage(cand, enemy)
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
local function GetMetaBanScore(hero)
    local meta = DraftMeta[hero]
    if meta == nil then
        return 0
    end
    local wrPart = math.max(0, meta.winrate - 49) * 0.95
    local proPart = math.log(1 + meta.proContest) * 0.65
    local pickPart = meta.pickrate * 0.08
    return wrPart + proPart + pickPart
end
local function GetMetaPickScore(hero)
    local meta = DraftMeta[hero]
    if meta == nil then
        return 0
    end
    local wrPart = Clamp((meta.winrate - 50) * 0.16, -0.9, 1.1)
    local proPart = math.min(
        0.65,
        math.log(1 + meta.proContest) * 0.1
    )
    return wrPart + proPart
end
local function IsAvailableForCM(hero)
    if hero == nil or hero == "" then
        return false
    end
    if sessionRejectedHeroes[hero] then
        return false
    end
    if not IsHeroCMEnabled(hero) then
        return false
    end
    if IsCMBannedHero(hero) then
        return false
    end
    if IsCMPickedHero(
        GetTeam(),
        hero
    ) then
        return false
    end
    if IsCMPickedHero(
        GetOpposingTeam(),
        hero
    ) then
        return false
    end
    return true
end
local function GetAvailableCMHeroes()
    local out = {}
    for ____, h in ipairs(allBotHeroes) do
        if IsAvailableForCM(h) then
            out[#out + 1] = h
        end
    end
    return out
end
local function GetCMPickedHeroesForTeam(team)
    local out = {}
    for ____, h in ipairs(allBotHeroes) do
        if IsCMPickedHero(team, h) then
            out[#out + 1] = h
        end
    end
    return out
end
local function ComputeSinglePosFit(hero, pos)
    local w = GetPosWeight(hero, pos)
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
                        accScore + ComputeSinglePosFit(h, pos)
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
local function EvaluateCompBalance(allyDrafted, cand)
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
local function SoftmaxPickTop(scored, topK, temperature)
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
            local w = math.exp(Clamp(diff / temp, -12, 0))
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
local function ChooseNormalCMBan(available, allyDrafted, enemyDrafted)
    for ____, h in ipairs(available) do
        if externalBanSet[h] then
            return {
                hero = h,
                score = 999,
                pos = 0,
                posWeight = 0,
                reason = "user_ban"
            }
        end
    end
    local totalDrafted = #allyDrafted + #enemyDrafted
    if totalDrafted == 0 then
        local metaScored = {}
        for ____, h in ipairs(available) do
            local ms = GetMetaBanScore(h) + (banFearJitter[h] or 0)
            metaScored[#metaScored + 1] = {
                hero = h,
                score = ms,
                pos = 0,
                posWeight = 0,
                reason = "phase1_meta"
            }
        end
        __TS__ArraySort(
            metaScored,
            function(____, a, b) return b.score - a.score end
        )
        return SoftmaxPickTop(metaScored, 32, 2)
    end
    local allySol = ____exports.SolveBestPositions(allyDrafted)
    local enemySol = ____exports.SolveBestPositions(enemyDrafted)
    local scored = {}
    for ____, b in ipairs(available) do
        local threatToAlly = 0
        for ____, a in ipairs(allyDrafted) do
            local adv = GetEnemyAdvantage(a, b)
            local aPos = allySol.assignment[a] or 3
            local roleMult = aPos <= 3 and 1.35 or 0.9
            if adv > 0 then
                threatToAlly = threatToAlly + DampenSigned(adv) * roleMult
            end
            if IsCounter(b, a) then
                threatToAlly = threatToAlly + 0.75 * roleMult
            end
        end
        local enemySyn = 0
        for ____, e in ipairs(enemyDrafted) do
            local syn = GetSynergyScore(b, e)
            if syn > 0 then
                enemySyn = enemySyn + DampenSigned(syn)
            end
            if IsSynergy(b, e) then
                enemySyn = enemySyn + 0.65
            end
        end
        local maxEnemyOpenFit = 0
        local bestEnemyPos = 0
        for ____, p in ipairs(enemySol.openPositions) do
            local pw = GetPosWeight(b, p)
            if pw > maxEnemyOpenFit then
                maxEnemyOpenFit = pw
                bestEnemyPos = p
            end
        end
        local feasibilityMult = 0.22
        if maxEnemyOpenFit >= 30 then
            feasibilityMult = 1.35
        elseif maxEnemyOpenFit >= 12 then
            feasibilityMult = 1
        end
        local maxAllyOpenFit = 0
        for ____, p in ipairs(allySol.openPositions) do
            local pw = GetPosWeight(b, p)
            if pw > maxAllyOpenFit then
                maxAllyOpenFit = pw
            end
        end
        local selfDenyPenalty = maxAllyOpenFit >= 40 and threatToAlly < 2 and -0.55 or 0
        local metaTie = GetMetaBanScore(b) * 0.18 + (banFearJitter[b] or 0) * 0.65
        local total = (threatToAlly * 1.15 + enemySyn * 0.95) * feasibilityMult + metaTie + selfDenyPenalty
        scored[#scored + 1] = {
            hero = b,
            score = total,
            pos = bestEnemyPos,
            posWeight = maxEnemyOpenFit,
            reason = ((((((("threat=" .. tostring(math.floor(threatToAlly * 10) / 10)) .. " esyn=") .. tostring(math.floor(enemySyn * 10) / 10)) .. " ePos=") .. tostring(bestEnemyPos)) .. "(") .. tostring(maxEnemyOpenFit)) .. "%)"
        }
    end
    __TS__ArraySort(
        scored,
        function(____, a, b) return b.score - a.score end
    )
    return SoftmaxPickTop(scored, 8, 2.1)
end
local function ChooseNormalCMPick(available, allyDrafted, enemyDrafted)
    local pool = {}
    for ____, h in ipairs(available) do
        if not externalBanSet[h] then
            pool[#pool + 1] = h
        end
    end
    if #pool == 0 then
        pool = available
    end
    if #allyDrafted == 0 and #enemyDrafted == 0 then
        local idx = RandomInt(1, #pool) - 1
        local h = pool[idx + 1]
        local sol = ____exports.SolveBestPositions({h})
        local p = sol.assignment[h] or 1
        return {
            hero = h,
            score = 0,
            pos = p,
            posWeight = GetPosWeight(h, p),
            reason = "first_pick_random"
        }
    end
    local baseAllySol = ____exports.SolveBestPositions(allyDrafted)
    local pickNumForUs = #allyDrafted + 1
    local counterWeight = pickNumForUs >= 4 and 1.55 or (pickNumForUs == 3 and 1.35 or 1.15)
    local function scorePoolWithMinFit(minPosWeight)
        local list = {}
        for ____, c in ipairs(pool) do
            do
                local __continue139
                repeat
                    local maxDirectOpen = 0
                    for ____, p in ipairs(baseAllySol.openPositions) do
                        local pw = GetPosWeight(c, p)
                        if pw > maxDirectOpen then
                            maxDirectOpen = pw
                        end
                    end
                    local canFlexSwap = false
                    if maxDirectOpen < minPosWeight and #allyDrafted > 0 and #allyDrafted < 5 then
                        do
                            local p = 1
                            while p <= 5 do
                                do
                                    local __continue144
                                    repeat
                                        if not baseAllySol.usedPositions[p] then
                                            __continue144 = true
                                            break
                                        end
                                        if GetPosWeight(c, p) >= minPosWeight then
                                            canFlexSwap = true
                                            break
                                        end
                                        __continue144 = true
                                    until true
                                    if not __continue144 then
                                        break
                                    end
                                end
                                p = p + 1
                            end
                        end
                    end
                    if maxDirectOpen < minPosWeight and not canFlexSwap then
                        __continue139 = true
                        break
                    end
                    local nextHeroes = {}
                    for ____, a in ipairs(allyDrafted) do
                        nextHeroes[#nextHeroes + 1] = a
                    end
                    nextHeroes[#nextHeroes + 1] = c
                    local nextSol = ____exports.SolveBestPositions(nextHeroes)
                    local assignedPos = nextSol.assignment[c] or baseAllySol.openPositions[1] or 3
                    local assignedPosW = GetPosWeight(c, assignedPos)
                    if assignedPosW < minPosWeight then
                        __continue139 = true
                        break
                    end
                    local forcedBadShift = false
                    for ____, a in ipairs(allyDrafted) do
                        local oldP = baseAllySol.assignment[a]
                        local newP = nextSol.assignment[a]
                        if oldP ~= newP and GetPosWeight(a, newP) < 10 then
                            forcedBadShift = true
                            break
                        end
                    end
                    if forcedBadShift then
                        __continue139 = true
                        break
                    end
                    local counterScore = 0
                    for ____, e in ipairs(enemyDrafted) do
                        local adv = -GetEnemyAdvantage(c, e)
                        counterScore = counterScore + DampenSigned(adv)
                        if IsCounter(c, e) then
                            counterScore = counterScore + 0.55
                        end
                        if IsCounter(e, c) then
                            counterScore = counterScore - 0.55
                        end
                    end
                    local synScore = 0
                    for ____, a in ipairs(allyDrafted) do
                        local syn = GetSynergyScore(c, a)
                        synScore = synScore + DampenSigned(syn)
                        if IsSynergy(c, a) then
                            synScore = synScore + 0.45
                        end
                    end
                    local teamPosDelta = nextSol.totalScore - baseAllySol.totalScore
                    local posFitScore = teamPosDelta * 0.35 + math.log(assignedPosW + 1) * 0.5 + assignedPosW * 0.012
                    local phaseBonus = 0
                    if pickNumForUs <= 2 then
                        if assignedPos == 4 or assignedPos == 5 then
                            phaseBonus = 1.45
                        elseif assignedPos == 3 then
                            phaseBonus = 0.85
                        else
                            phaseBonus = 0
                        end
                        if CountOpenFlexiblePositions(c, baseAllySol.openPositions) >= 2 then
                            phaseBonus = phaseBonus + 0.85
                        end
                    elseif pickNumForUs == 3 then
                        phaseBonus = assignedPos >= 3 and 0.55 or 0.35
                    end
                    local compScore = EvaluateCompBalance(allyDrafted, c)
                    local metaScore = GetMetaPickScore(c)
                    local archScore = EvaluateArchetypeBonus(c, baseAllySol.openPositions)
                    local comfortScore = captainComfort[c] or 0
                    local total = counterScore * counterWeight + synScore * 0.85 + posFitScore + phaseBonus + compScore + metaScore + archScore + comfortScore
                    list[#list + 1] = {
                        hero = c,
                        score = total,
                        pos = assignedPos,
                        posWeight = assignedPosW,
                        reason = (((((((("pos=" .. tostring(assignedPos)) .. "(") .. tostring(assignedPosW)) .. "%) ctr=") .. tostring(math.floor(counterScore * 10) / 10)) .. " syn=") .. tostring(math.floor(synScore * 10) / 10)) .. " arch=") .. draftArchetype
                    }
                    __continue139 = true
                until true
                if not __continue139 then
                    break
                end
            end
        end
        return list
    end
    local scored = scorePoolWithMinFit(20)
    if #scored == 0 then
        scored = scorePoolWithMinFit(12)
    end
    if #scored == 0 then
        scored = scorePoolWithMinFit(5)
    end
    if #scored == 0 then
        scored = scorePoolWithMinFit(0)
    end
    __TS__ArraySort(
        scored,
        function(____, a, b) return b.score - a.score end
    )
    local pickTopK = pickNumForUs >= 4 and 7 or 10
    local pickTemp = pickNumForUs >= 4 and 1.9 or 2.5
    return SoftmaxPickTop(scored, pickTopK, pickTemp)
end
local function EnsureReverseTheme(available, enemyPlayDraft)
    if reverseTheme == nil then
        reverseTheme = RandomInt(1, 2) == 1 and "ALL_POS5" or "ALL_POS1"
    end
    if #enemyPlayDraft >= 2 then
        local pos5Count = 0
        local pos1Count = 0
        for ____, h in ipairs(enemyPlayDraft) do
            if GetPosWeight(h, 5) >= 40 and GetPosWeight(h, 1) + GetPosWeight(h, 2) <= 10 then
                pos5Count = pos5Count + 1
            end
            if GetPosWeight(h, 1) >= 50 and GetPosWeight(h, 4) + GetPosWeight(h, 5) <= 10 then
                pos1Count = pos1Count + 1
            end
        end
        if pos5Count >= 2 and pos1Count == 0 then
            reverseTheme = "ALL_POS5"
        elseif pos1Count >= 2 and pos5Count == 0 then
            reverseTheme = "ALL_POS1"
        end
    end
    local pure5Left = 0
    local pure1Left = 0
    for ____, h in ipairs(available) do
        if GetPosWeight(h, 5) >= 35 and GetPosWeight(h, 1) + GetPosWeight(h, 2) <= 10 then
            pure5Left = pure5Left + 1
        end
        if GetPosWeight(h, 1) >= 45 and GetPosWeight(h, 4) + GetPosWeight(h, 5) <= 10 then
            pure1Left = pure1Left + 1
        end
    end
    local needed = 5 - #enemyPlayDraft
    if reverseTheme == "ALL_POS5" and pure5Left < needed and pure1Left >= needed then
        reverseTheme = "ALL_POS1"
    elseif reverseTheme == "ALL_POS1" and pure1Left < needed and pure5Left >= needed then
        reverseTheme = "ALL_POS5"
    end
    return reverseTheme
end
local function ScoreReverseGriefPotential(hero, theme)
    local w1 = GetPosWeight(hero, 1)
    local w2 = GetPosWeight(hero, 2)
    local w3 = GetPosWeight(hero, 3)
    local w4 = GetPosWeight(hero, 4)
    local w5 = GetPosWeight(hero, 5)
    local roles = HeroRolesMap[hero]
    local score = 0
    if theme == "ALL_POS5" then
        local coreSum = w1 + w2 + w3
        score = w5 / 100 * 6.5 - coreSum / 100 * 5
        if w5 >= 45 and coreSum <= 10 then
            score = score + 1.8
        end
        if roles ~= nil then
            if roles.carry == 0 and roles.pusher == 0 then
                score = score + 1.2
            end
            if roles.pusher >= 2 then
                score = score - 1.6
            end
            if roles.carry >= 2 then
                score = score - 2
            end
            if roles.durable >= 2 then
                score = score - 0.8
            end
        end
    else
        local suppSum = w4 + w5
        score = w1 / 100 * 6.5 - suppSum / 100 * 5
        if w1 >= 55 and suppSum <= 10 then
            score = score + 1.8
        end
        if roles ~= nil then
            if roles.disabler == 0 then
                score = score + 2.2
            elseif roles.disabler >= 2 then
                score = score - 1.6
            end
            if roles.ranged == 0 then
                score = score + 0.7
            end
            if roles.support >= 1 then
                score = score - 1.2
            end
            if roles.healer >= 1 then
                score = score - 0.8
            end
        end
    end
    local meta = DraftMeta[hero]
    if meta ~= nil then
        score = score + Clamp((50 - meta.winrate) * 0.45, -1.5, 2.5)
    end
    return score
end
local function IsThemePureForReverse(hero, theme)
    local w1 = GetPosWeight(hero, 1)
    local w2 = GetPosWeight(hero, 2)
    local w3 = GetPosWeight(hero, 3)
    local w4 = GetPosWeight(hero, 4)
    local w5 = GetPosWeight(hero, 5)
    if theme == "ALL_POS5" then
        return (w5 >= 30 or w4 + w5 >= 60) and w1 + w2 <= 12 and w3 <= 20
    end
    return w1 >= 45 and w4 + w5 <= 12
end
local function ChooseReverseCMPick(available, myPlayDraft, enemyPlayDraft)
    local theme = EnsureReverseTheme(available, enemyPlayDraft)
    local candidatePool = {}
    for ____, c in ipairs(available) do
        if IsThemePureForReverse(c, theme) then
            candidatePool[#candidatePool + 1] = c
        end
    end
    if #candidatePool < 3 then
        candidatePool = available
    end
    local scored = {}
    for ____, c in ipairs(candidatePool) do
        local themeScore = ScoreReverseGriefPotential(c, theme)
        local counteredScore = 0
        for ____, m in ipairs(myPlayDraft) do
            local ourAdv = GetEnemyAdvantage(c, m)
            counteredScore = counteredScore + DampenSigned(ourAdv)
            if IsCounter(m, c) then
                counteredScore = counteredScore + 0.85
            end
            if IsCounter(c, m) then
                counteredScore = counteredScore - 0.85
            end
        end
        local antiSynScore = 0
        for ____, e in ipairs(enemyPlayDraft) do
            local syn = GetSynergyScore(c, e)
            antiSynScore = antiSynScore + DampenSigned(-syn)
            if IsSynergy(c, e) then
                antiSynScore = antiSynScore - 0.5
            end
        end
        local jitter = reverseJitter[c] or 0
        local total = themeScore + counteredScore * 1.75 + antiSynScore * 0.9 + jitter
        local pos = theme == "ALL_POS5" and 5 or 1
        scored[#scored + 1] = {
            hero = c,
            score = total,
            pos = pos,
            posWeight = GetPosWeight(c, pos),
            reason = (((((("theme=" .. theme) .. " grief=") .. tostring(math.floor(themeScore * 10) / 10)) .. " counteredByUs=") .. tostring(math.floor(counteredScore * 10) / 10)) .. " antiSyn=") .. tostring(math.floor(antiSynScore * 10) / 10)
        }
    end
    __TS__ArraySort(
        scored,
        function(____, a, b) return b.score - a.score end
    )
    return SoftmaxPickTop(scored, 10, 2.4)
end
local function ChooseReverseCMBan(available, myPlayDraft, enemyPlayDraft)
    for ____, h in ipairs(available) do
        if externalBanSet[h] then
            return {
                hero = h,
                score = 999,
                pos = 0,
                posWeight = 0,
                reason = "user_ban"
            }
        end
    end
    local ourPos5Count = 0
    local ourPos1Count = 0
    for ____, m in ipairs(myPlayDraft) do
        if GetPosWeight(m, 5) >= 40 and GetPosWeight(m, 1) + GetPosWeight(m, 2) <= 10 then
            ourPos5Count = ourPos5Count + 1
        end
        if GetPosWeight(m, 1) >= 50 and GetPosWeight(m, 4) + GetPosWeight(m, 5) <= 10 then
            ourPos1Count = ourPos1Count + 1
        end
    end
    local scored = {}
    for ____, b in ipairs(available) do
        local grief5 = ScoreReverseGriefPotential(b, "ALL_POS5")
        local grief1 = ScoreReverseGriefPotential(b, "ALL_POS1")
        local trapScore
        if ourPos5Count >= 2 and ourPos5Count > ourPos1Count then
            trapScore = grief5 * 1.25
        elseif ourPos1Count >= 2 and ourPos1Count > ourPos5Count then
            trapScore = grief1 * 1.25
        else
            trapScore = math.max(grief5, grief1)
        end
        local vulnerabilityScore = 0
        for ____, e in ipairs(enemyPlayDraft) do
            local enemyAdv = GetEnemyAdvantage(b, e)
            if enemyAdv > 0 then
                vulnerabilityScore = vulnerabilityScore + DampenSigned(enemyAdv)
            end
            if IsCounter(e, b) then
                vulnerabilityScore = vulnerabilityScore + 0.7
            end
        end
        local myTheme = reverseTheme
        local preserveWeaponPenalty = 0
        if myTheme ~= nil and #enemyPlayDraft < 5 then
            local sameAsEnemyTheme = myTheme == "ALL_POS5" and ourPos5Count >= 2 or myTheme == "ALL_POS1" and ourPos1Count >= 2
            if not sameAsEnemyTheme and ScoreReverseGriefPotential(b, myTheme) > 5.5 then
                preserveWeaponPenalty = -1.2
            end
        end
        local total = trapScore + vulnerabilityScore * 1.2 + preserveWeaponPenalty + (banFearJitter[b] or 0) * 0.8
        scored[#scored + 1] = {
            hero = b,
            score = total,
            pos = 0,
            posWeight = 0,
            reason = (("trap=" .. tostring(math.floor(trapScore * 10) / 10)) .. " vuln=") .. tostring(math.floor(vulnerabilityScore * 10) / 10)
        }
    end
    __TS__ArraySort(
        scored,
        function(____, a, b) return b.score - a.score end
    )
    return SoftmaxPickTop(scored, 10, 2.2)
end
function ____exports.IsHumanPlayerExist()
    local Players = GetTeamPlayers(GetTeam())
    for ____, id in ipairs(Players) do
        if not IsPlayerBot(id) then
            return true
        end
    end
    return false
end
function ____exports.GetFirstBot()
    local Players = GetTeamPlayers(GetTeam())
    for ____, id in ipairs(Players) do
        if IsPlayerBot(id) then
            return id
        end
    end
    return nil
end
function ____exports.PickCaptain()
    if GetCMCaptain() ~= -1 then
        return
    end
    local now = GetNow()
    if captainPickEnteredAt < 0 then
        captainPickEnteredAt = now
    end
    local elapsed = now - captainPickEnteredAt
    local hasHuman = ____exports.IsHumanPlayerExist()
    local waitSec = hasHuman and HUMAN_CAPTAIN_GRACE_SEC or BOT_CAPTAIN_DELAY_SEC
    if elapsed >= waitSec then
        local CaptBot = ____exports.GetFirstBot()
        if CaptBot ~= nil then
            print(((((("[CM] Setting bot captain PID: " .. tostring(CaptBot)) .. " (human=") .. tostring(hasHuman)) .. ", waited=") .. tostring(math.floor(elapsed * 10) / 10)) .. "s)")
            SetCMCaptain(CaptBot)
        end
    end
end
local function ExecuteBan()
    local captain = GetCMCaptain()
    if captain == -1 or not IsPlayerBot(captain) or not IsPlayerInHeroSelectionControl(captain) then
        return
    end
    local available = GetAvailableCMHeroes()
    if #available == 0 then
        return
    end
    local myTeam = GetTeam()
    local enemyTeam = GetOpposingTeam()
    local myDrafted = GetCMPickedHeroesForTeam(myTeam)
    local enemyDrafted = GetCMPickedHeroesForTeam(enemyTeam)
    local isReverse = GetGameMode() == GameMode.ReverseCm
    local choice = isReverse and ChooseReverseCMBan(available, myDrafted, enemyDrafted) or ChooseNormalCMBan(available, myDrafted, enemyDrafted)
    local tag = isReverse and "[REVERSE_CM]" or "[CM]"
    print(((((((tag .. " BAN ") .. choice.hero) .. " (") .. choice.reason) .. ", score=") .. tostring(math.floor(choice.score * 100) / 100)) .. ")")
    CMBanHero(choice.hero)
    actedInState = true
    lastAttemptHero = choice.hero
    lastAttemptTime = GetNow()
end
local function ExecutePick()
    local captain = GetCMCaptain()
    if captain == -1 or not IsPlayerBot(captain) or not IsPlayerInHeroSelectionControl(captain) then
        return
    end
    local available = GetAvailableCMHeroes()
    if #available == 0 then
        return
    end
    local myTeam = GetTeam()
    local enemyTeam = GetOpposingTeam()
    local myDrafted = GetCMPickedHeroesForTeam(myTeam)
    local enemyDrafted = GetCMPickedHeroesForTeam(enemyTeam)
    local isReverse = GetGameMode() == GameMode.ReverseCm
    local choice = isReverse and ChooseReverseCMPick(available, myDrafted, enemyDrafted) or ChooseNormalCMPick(available, myDrafted, enemyDrafted)
    local tag = isReverse and "[REVERSE_CM]" or "[CM]"
    print(((((((tag .. " PICK ") .. choice.hero) .. " (") .. choice.reason) .. ", score=") .. tostring(math.floor(choice.score * 100) / 100)) .. ")")
    if not isReverse then
        local sTeamName = GetTeamName(myTeam)
        ____exports.PairsHeroNameNRole[sTeamName][choice.hero] = PosToRoleString(choice.pos)
    end
    CMPickHero(choice.hero)
    actedInState = true
    lastAttemptHero = choice.hero
    lastAttemptTime = GetNow()
end
local function WasHumansDonePicking()
    local Players = GetTeamPlayers(GetTeam())
    for ____, id in ipairs(Players) do
        if not IsPlayerBot(id) then
            local selected = GetSelectedHeroName(id)
            if selected == nil or selected == "" then
                return false
            end
        end
    end
    return true
end
local function SelectsHero()
    if allHeroesClaimed then
        return
    end
    local now = GetNow()
    if claimPhaseEnteredAt < 0 then
        claimPhaseEnteredAt = now
    end
    local claimElapsed = now - claimPhaseEnteredAt
    local rem = GetCMPhaseTimeRemaining()
    local timerNearlyExpired = rem > 0 and rem < 1.5 or claimElapsed >= 25
    if not WasHumansDonePicking() and not timerNearlyExpired then
        return
    end
    local myTeam = GetTeam()
    local Players = GetTeamPlayers(myTeam)
    local pickedPool = GetCMPickedHeroesForTeam(myTeam)
    local claimedSet = {}
    local unclaimedBots = {}
    for ____, id in ipairs(Players) do
        local heroName = GetSelectedHeroName(id)
        if heroName ~= nil and heroName ~= "" then
            claimedSet[heroName] = true
        elseif IsPlayerBot(id) then
            unclaimedBots[#unclaimedBots + 1] = id
        end
    end
    local remainingHeroes = {}
    for ____, h in ipairs(pickedPool) do
        if not claimedSet[h] then
            remainingHeroes[#remainingHeroes + 1] = h
        end
    end
    local sol = ____exports.SolveBestPositions(remainingHeroes)
    __TS__ArraySort(
        remainingHeroes,
        function(____, a, b) return (sol.assignment[a] or 3) - (sol.assignment[b] or 3) end
    )
    local count = math.min(#unclaimedBots, #remainingHeroes)
    do
        local i = 0
        while i < count do
            SelectHero(unclaimedBots[i + 1], remainingHeroes[i + 1])
            i = i + 1
        end
    end
    if count > 0 or #unclaimedBots == 0 then
        allHeroesClaimed = true
    end
end
function ____exports.CaptainModeLogic(SupportedHeroes, extraBans)
    allBotHeroes = SupportedHeroes
    InitDraftPersonalityOnce(SupportedHeroes)
    externalBanSet = {}
    if extraBans ~= nil then
        for ____, raw in ipairs(extraBans) do
            if raw ~= nil and raw ~= "" then
                externalBanSet[string.lower(raw)] = true
            end
        end
    end
    if GetGameState() ~= GameState.HeroSelection then
        return
    end
    local state = GetHeroPickState()
    if state == HeroPickState.CmCaptainPick then
        ____exports.PickCaptain()
        return
    end
    if state == HeroPickState.CmPick then
        SelectsHero()
        return
    end
    local isBanState = state >= HeroPickState.CmBan1 and state <= HeroPickState.CmBan14
    local isSelectState = state >= HeroPickState.CmSelect1 and state <= HeroPickState.CmSelect10
    if not isBanState and not isSelectState then
        return
    end
    local captain = GetCMCaptain()
    if captain == -1 or not IsPlayerBot(captain) or not IsPlayerInHeroSelectionControl(captain) then
        if trackedState == state then
            trackedState = -1
            actedInState = false
        end
        return
    end
    local now = GetNow()
    if state ~= trackedState then
        trackedState = state
        stateEnteredAt = now
        phaseActDelay = RandomFloat(1, 2.2)
        actedInState = false
        lastAttemptHero = ""
        lastAttemptTime = -999
    end
    local elapsed = now - stateEnteredAt
    local timeRemaining = GetCMPhaseTimeRemaining()
    if not actedInState then
        if elapsed >= phaseActDelay or timeRemaining > 0 and timeRemaining <= 4 then
            if isBanState then
                ExecuteBan()
            else
                ExecutePick()
            end
        end
    elseif now - lastAttemptTime >= 2.5 then
        if lastAttemptHero ~= "" then
            print(((("[CM] Engine rejected " .. lastAttemptHero) .. " in state ") .. tostring(state)) .. "; blacklisting for this draft and retrying.")
            sessionRejectedHeroes[lastAttemptHero] = true
        end
        actedInState = false
        if isBanState then
            ExecuteBan()
        else
            ExecutePick()
        end
    end
end
function ____exports.AddToList()
    if not IsPlayerBot(GetCMCaptain()) then
        for ____, h in ipairs(allBotHeroes) do
            if IsCMPickedHero(
                GetTeam(),
                h
            ) then
                local exists = false
                for ____, existing in ipairs(humanPick) do
                    if existing == h then
                        exists = true
                        break
                    end
                end
                if not exists then
                    humanPick[#humanPick + 1] = h
                end
            end
        end
    end
end
function ____exports.CMLaneAssignment(roleAssign, userSwitchedRole)
    local myTeam = GetTeam()
    local sTeamName = GetTeamName(myTeam)
    local teamPlayers = GetTeamPlayers(myTeam)
    if userSwitchedRole == true then
        do
            local i = 0
            while i < #teamPlayers do
                local r = roleAssign[sTeamName][i + 1]
                if r ~= nil then
                    HeroLanes[sTeamName][i + 1] = PosToLane(myTeam, r)
                end
                i = i + 1
            end
        end
        return HeroLanes[sTeamName]
    end
    local selectedHeroes = {}
    local slotIndices = {}
    local slotPids = {}
    local sig = ""
    do
        local i = 0
        while i < #teamPlayers do
            local pid = teamPlayers[i + 1]
            local heroName = GetSelectedHeroName(pid)
            if heroName == nil or heroName == "" then
                local unit = GetTeamMember(i + 1)
                if unit ~= nil and unit:IsHero() then
                    heroName = unit:GetUnitName()
                end
            end
            if heroName ~= nil and heroName ~= "" then
                selectedHeroes[#selectedHeroes + 1] = heroName
                slotIndices[#slotIndices + 1] = i + 1
                slotPids[#slotPids + 1] = pid
                sig = sig .. ((tostring(i + 1) .. ":") .. heroName) .. "|"
            end
            i = i + 1
        end
    end
    if #selectedHeroes == 0 then
        return HeroLanes[sTeamName]
    end
    if sig ~= lastLaneSignature[sTeamName] then
        lastLaneSignature[sTeamName] = sig
        local sol = ____exports.SolveBestPositions(selectedHeroes)
        do
            local k = 0
            while k < #selectedHeroes do
                local h = selectedHeroes[k + 1]
                local idx = slotIndices[k + 1]
                local pid = slotPids[k + 1]
                local pos = sol.assignment[h] or idx
                roleAssign[sTeamName][idx] = pos
                HeroLanes[sTeamName][idx] = PosToLane(myTeam, pos)
                ____exports.PairsHeroNameNRole[sTeamName][h] = PosToRoleString(pos)
                if RoleModule.HeroPositions ~= nil then
                    RoleModule.HeroPositions[pid] = pos
                end
                k = k + 1
            end
        end
    end
    return HeroLanes[sTeamName]
end
return ____exports
