--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
local ____exports = {}
____exports.ALL_ARCHETYPES = {
    "TEAMFIGHT",
    "TEMPO_PUSH",
    "PICKOFF_GANK",
    "FOUR_PROTECT_ONE",
    "BALANCED_FLEX"
}
____exports.PairsHeroNameNRole = {TEAM_RADIANT = {}, TEAM_DIRE = {}}
____exports.cmState = {
    allBotHeroes = {},
    externalBanSet = {},
    sessionRejectedHeroes = {},
    personalityInitialized = false,
    draftArchetype = "BALANCED_FLEX",
    captainComfort = {},
    banFearJitter = {},
    reverseJitter = {}
}
function ____exports.InitDraftPersonalityOnce(heroes)
    if ____exports.cmState.personalityInitialized or #heroes == 0 then
        return
    end
    ____exports.cmState.personalityInitialized = true
    ____exports.cmState.draftArchetype = ____exports.ALL_ARCHETYPES[RandomInt(1, #____exports.ALL_ARCHETYPES)]
    ____exports.cmState.captainComfort = {}
    ____exports.cmState.banFearJitter = {}
    ____exports.cmState.reverseJitter = {}
    for ____, h in ipairs(heroes) do
        local comfort = RandomFloat(-2, 2.4)
        if RandomInt(1, 100) <= 15 then
            comfort = comfort + RandomFloat(1, 2.2)
        end
        ____exports.cmState.captainComfort[h] = comfort
        ____exports.cmState.banFearJitter[h] = RandomFloat(-1.4, 2)
        ____exports.cmState.reverseJitter[h] = RandomFloat(-2.6, 2.6)
    end
    print("[CM] Draft personality initialized: archetype=" .. ____exports.cmState.draftArchetype)
end
return ____exports
