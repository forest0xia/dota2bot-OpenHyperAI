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
local ____aba_draft_meta = require(GetScriptDirectory().."/FunLib/aba_draft_meta")
local DraftMeta = ____aba_draft_meta.DraftMeta
local ____aba_hero_roles_map = require(GetScriptDirectory().."/FunLib/aba_hero_roles_map")
local HeroRolesMap = ____aba_hero_roles_map.HeroRolesMap
local ____aba_matchups = require(GetScriptDirectory().."/FunLib/aba_matchups")
local GetSynergyScore = ____aba_matchups.GetSynergyScore
local IsCounter = ____aba_matchups.IsCounter
local IsSynergy = ____aba_matchups.IsSynergy
local ____state = require(GetScriptDirectory().."/FunLib/cm/state")
local cmState = ____state.cmState
local ____scoring = require(GetScriptDirectory().."/FunLib/cm/scoring")
local Clamp = ____scoring.Clamp
local DampenSigned = ____scoring.DampenSigned
local GetEnemyAdvantage = ____scoring.GetEnemyAdvantage
local GetPosWeight = ____scoring.GetPosWeight
local SoftmaxPickTop = ____scoring.SoftmaxPickTop
local reverseTheme = nil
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
function ____exports.ChooseReverseCMPick(available, myPlayDraft, enemyPlayDraft)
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
        local jitter = cmState.reverseJitter[c] or 0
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
function ____exports.ChooseReverseCMBan(available, myPlayDraft, enemyPlayDraft)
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
        local total = trapScore + vulnerabilityScore * 1.2 + preserveWeaponPenalty + (cmState.banFearJitter[b] or 0) * 0.8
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
return ____exports
