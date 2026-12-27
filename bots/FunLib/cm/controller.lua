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
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local GameMode = ____dota.GameMode
local GameState = ____dota.GameState
local HeroPickState = ____dota.HeroPickState
local Lane = ____dota.Lane
local Team = ____dota.Team
local ____aba_draft_meta = require(GetScriptDirectory().."/FunLib/aba_draft_meta")
local IsHeroCMEnabled = ____aba_draft_meta.IsHeroCMEnabled
local RoleModule = require(GetScriptDirectory().."/FunLib/aba_role")
local ____state = require(GetScriptDirectory().."/FunLib/cm/state")
local cmState = ____state.cmState
local InitDraftPersonalityOnce = ____state.InitDraftPersonalityOnce
local PairsHeroNameNRole = ____state.PairsHeroNameNRole
local ____scoring = require(GetScriptDirectory().."/FunLib/cm/scoring")
local SolveBestPositions = ____scoring.SolveBestPositions
local ____normal_draft = require(GetScriptDirectory().."/FunLib/cm/normal_draft")
local ChooseNormalCMBan = ____normal_draft.ChooseNormalCMBan
local ChooseNormalCMPick = ____normal_draft.ChooseNormalCMPick
local ____reverse_draft = require(GetScriptDirectory().."/FunLib/cm/reverse_draft")
local ChooseReverseCMBan = ____reverse_draft.ChooseReverseCMBan
local ChooseReverseCMPick = ____reverse_draft.ChooseReverseCMPick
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
local lastLaneSignature = {TEAM_RADIANT = "", TEAM_DIRE = ""}
local function GetNow()
    if RealTime ~= nil then
        return RealTime()
    end
    return GameTime()
end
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
local function IsAvailableForCM(hero)
    if hero == nil or hero == "" then
        return false
    end
    if cmState.sessionRejectedHeroes[hero] then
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
    for ____, h in ipairs(cmState.allBotHeroes) do
        if IsAvailableForCM(h) then
            out[#out + 1] = h
        end
    end
    return out
end
local function GetCMPickedHeroesForTeam(team)
    local out = {}
    for ____, h in ipairs(cmState.allBotHeroes) do
        if IsCMPickedHero(team, h) then
            out[#out + 1] = h
        end
    end
    return out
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
        PairsHeroNameNRole[sTeamName][choice.hero] = PosToRoleString(choice.pos)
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
    local sol = SolveBestPositions(remainingHeroes)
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
    cmState.allBotHeroes = SupportedHeroes
    InitDraftPersonalityOnce(SupportedHeroes)
    cmState.externalBanSet = {}
    if extraBans ~= nil then
        for ____, raw in ipairs(extraBans) do
            if raw ~= nil and raw ~= "" then
                cmState.externalBanSet[string.lower(raw)] = true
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
            cmState.sessionRejectedHeroes[lastAttemptHero] = true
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
        for ____, h in ipairs(cmState.allBotHeroes) do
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
        local sol = SolveBestPositions(selectedHeroes)
        do
            local k = 0
            while k < #selectedHeroes do
                local h = selectedHeroes[k + 1]
                local idx = slotIndices[k + 1]
                local pid = slotPids[k + 1]
                local pos = sol.assignment[h] or idx
                roleAssign[sTeamName][idx] = pos
                HeroLanes[sTeamName][idx] = PosToLane(myTeam, pos)
                PairsHeroNameNRole[sTeamName][h] = PosToRoleString(pos)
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
