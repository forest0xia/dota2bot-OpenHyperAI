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
local ____aba_matchups = require(GetScriptDirectory().."/FunLib/aba_matchups")
local GetSynergyScore = ____aba_matchups.GetSynergyScore
local IsCounter = ____aba_matchups.IsCounter
local IsSynergy = ____aba_matchups.IsSynergy
local ____state = require(GetScriptDirectory().."/FunLib/cm/state")
local cmState = ____state.cmState
local ____scoring = require(GetScriptDirectory().."/FunLib/cm/scoring")
local CountOpenFlexiblePositions = ____scoring.CountOpenFlexiblePositions
local DampenSigned = ____scoring.DampenSigned
local EvaluateArchetypeBonus = ____scoring.EvaluateArchetypeBonus
local EvaluateCompBalance = ____scoring.EvaluateCompBalance
local GetEnemyAdvantage = ____scoring.GetEnemyAdvantage
local GetMetaBanScore = ____scoring.GetMetaBanScore
local GetMetaPickScore = ____scoring.GetMetaPickScore
local GetPosWeight = ____scoring.GetPosWeight
local SoftmaxPickTop = ____scoring.SoftmaxPickTop
local SolveBestPositions = ____scoring.SolveBestPositions
function ____exports.ChooseNormalCMBan(available, allyDrafted, enemyDrafted)
    for ____, h in ipairs(available) do
        if cmState.externalBanSet[h] then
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
            local ms = GetMetaBanScore(h) + (cmState.banFearJitter[h] or 0)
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
    local allySol = SolveBestPositions(allyDrafted)
    local enemySol = SolveBestPositions(enemyDrafted)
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
        local metaTie = GetMetaBanScore(b) * 0.18 + (cmState.banFearJitter[b] or 0) * 0.65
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
function ____exports.ChooseNormalCMPick(available, allyDrafted, enemyDrafted)
    local pool = {}
    for ____, h in ipairs(available) do
        if not cmState.externalBanSet[h] then
            pool[#pool + 1] = h
        end
    end
    if #pool == 0 then
        pool = available
    end
    if #allyDrafted == 0 and #enemyDrafted == 0 then
        local idx = RandomInt(1, #pool) - 1
        local h = pool[idx + 1]
        local sol = SolveBestPositions({h})
        local p = sol.assignment[h] or 1
        return {
            hero = h,
            score = 0,
            pos = p,
            posWeight = GetPosWeight(h, p),
            reason = "first_pick_random"
        }
    end
    local baseAllySol = SolveBestPositions(allyDrafted)
    local pickNumForUs = #allyDrafted + 1
    local counterWeight = pickNumForUs >= 4 and 1.55 or (pickNumForUs == 3 and 1.35 or 1.15)
    local function scorePoolWithMinFit(minPosWeight)
        local list = {}
        for ____, c in ipairs(pool) do
            do
                local __continue36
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
                                    local __continue41
                                    repeat
                                        if not baseAllySol.usedPositions[p] then
                                            __continue41 = true
                                            break
                                        end
                                        if GetPosWeight(c, p) >= minPosWeight then
                                            canFlexSwap = true
                                            break
                                        end
                                        __continue41 = true
                                    until true
                                    if not __continue41 then
                                        break
                                    end
                                end
                                p = p + 1
                            end
                        end
                    end
                    if maxDirectOpen < minPosWeight and not canFlexSwap then
                        __continue36 = true
                        break
                    end
                    local nextHeroes = {}
                    for ____, a in ipairs(allyDrafted) do
                        nextHeroes[#nextHeroes + 1] = a
                    end
                    nextHeroes[#nextHeroes + 1] = c
                    local nextSol = SolveBestPositions(nextHeroes)
                    local assignedPos = nextSol.assignment[c] or baseAllySol.openPositions[1] or 3
                    local assignedPosW = GetPosWeight(c, assignedPos)
                    if assignedPosW < minPosWeight then
                        __continue36 = true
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
                        __continue36 = true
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
                    local comfortScore = cmState.captainComfort[c] or 0
                    local total = counterScore * counterWeight + synScore * 0.85 + posFitScore + phaseBonus + compScore + metaScore + archScore + comfortScore
                    list[#list + 1] = {
                        hero = c,
                        score = total,
                        pos = assignedPos,
                        posWeight = assignedPosW,
                        reason = (((((((("pos=" .. tostring(assignedPos)) .. "(") .. tostring(assignedPosW)) .. "%) ctr=") .. tostring(math.floor(counterScore * 10) / 10)) .. " syn=") .. tostring(math.floor(synScore * 10) / 10)) .. " arch=") .. cmState.draftArchetype
                    }
                    __continue36 = true
                until true
                if not __continue36 then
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
return ____exports
