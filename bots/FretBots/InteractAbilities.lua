-- ============================================================================
-- InteractAbilities.lua
-- Server-side VScript bridge that pre-grants hidden interact abilities to bot
-- heroes (ability_lamp_use, ability_capture, twin_gate_portal_warp).
--
-- Why this is needed (verified in Dota 2 7.42 server.dll):
--   npc_dota_hero_base no longer spawns heroes with interact abilities.
--   For human players, DOTA_UNIT_ORDER_INTERACT_WITH_TARGET (OrderType 43)
--   lazily calls CDOTA_BaseNPC::AddAbility() + SetLevel(1).
--   Bot VM has no OrderType 43 action, and Valve's C++ CDOTA_BotMode_Watcher /
--   CDOTA_BotMode_Outpost only call FindAbilityByName() without AddAbility().
--   Pre-granting these HIDDEN | NOT_LEARNABLE abilities at Level 1 restores
--   Watcher, Outpost, and Twin Gate channeling for bots without affecting
--   aba_skill.lua's learnable ability list.
-- ============================================================================

local InteractAbilities = {}

local INTERACT_ABILITIES = {
    'ability_lamp_use',
    'ability_capture',
    'twin_gate_portal_warp',
}

local isInitialized = false
InteractAbilities.grantedCount = 0

local function IsBotHero(unit)
    if unit == nil or unit:IsNull() then return false end
    if not (unit.IsHero and unit:IsHero()) then return false end
    if unit.IsRealHero and not unit:IsRealHero() then return false end
    if unit.IsIllusion and unit:IsIllusion() then return false end
    if unit.IsClone and unit:IsClone() then return false end
    if unit.IsTempestDouble and unit:IsTempestDouble() then return false end

    local ownerId = unit.GetMainControllingPlayer and unit:GetMainControllingPlayer()
        or (unit.GetPlayerOwnerID and unit:GetPlayerOwnerID())
    if ownerId == nil or ownerId < 0 then return false end

    if PlayerResource ~= nil then
        if PlayerResource.IsFakeClient and PlayerResource:IsFakeClient(ownerId) then
            return true
        end
        if PlayerResource.GetSteamID and PlayerResource:GetSteamID(ownerId) == PlayerResource:GetSteamID(100) then
            return true
        end
    end
    return false
end

function InteractAbilities:GrantToHero(hero)
    if not IsBotHero(hero) then return 0 end
    if hero.AddAbility == nil then return 0 end

    local granted = 0
    for _, abilityName in ipairs(INTERACT_ABILITIES) do
        local existing = hero.FindAbilityByName and hero:FindAbilityByName(abilityName) or nil
        if existing == nil then
            local ok, ab = pcall(hero.AddAbility, hero, abilityName)
            if ok and ab ~= nil and not ab:IsNull() then
                if ab.SetLevel then
                    pcall(ab.SetLevel, ab, 1)
                end
                granted = granted + 1
                InteractAbilities.grantedCount = InteractAbilities.grantedCount + 1
            end
        elseif existing.GetLevel and existing:GetLevel() < 1 and existing.SetLevel then
            pcall(existing.SetLevel, existing, 1)
        end
    end
    return granted
end

function InteractAbilities:GrantAllBots()
    local total = 0
    local seen = {}
    if HeroList ~= nil and HeroList.GetAllHeroes ~= nil then
        local ok, heroes = pcall(HeroList.GetAllHeroes, HeroList)
        if ok and heroes ~= nil then
            for _, hero in ipairs(heroes) do
                if hero ~= nil and not seen[hero] then
                    seen[hero] = true
                    total = total + self:GrantToHero(hero)
                end
            end
        end
    end
    if PlayerResource ~= nil and PlayerResource.GetSelectedHeroEntity ~= nil then
        local maxPlayerId = (DOTA_MAX_TEAM_PLAYERS and (DOTA_MAX_TEAM_PLAYERS * 2) - 1) or 23
        for pid = 0, maxPlayerId do
            local ok, hero = pcall(PlayerResource.GetSelectedHeroEntity, PlayerResource, pid)
            if ok and hero ~= nil and not seen[hero] then
                seen[hero] = true
                total = total + self:GrantToHero(hero)
            end
        end
    end
    return total
end

function InteractAbilities:OnHeroFinishSpawn(event)
    if event == nil or event.heroindex == nil or EntIndexToHScript == nil then return end
    local hero = EntIndexToHScript(event.heroindex)
    self:GrantToHero(hero)
end

function InteractAbilities:Initialize()
    self:GrantAllBots()
    if isInitialized then return true end
    if ListenToGameEvent ~= nil then
        local cb = Dynamic_Wrap and Dynamic_Wrap(InteractAbilities, 'OnHeroFinishSpawn')
            or function(ctx, ev) InteractAbilities:OnHeroFinishSpawn(ev) end
        pcall(ListenToGameEvent, 'dota_on_hero_finish_spawn', cb, InteractAbilities)
    end
    isInitialized = true
    rawset(_G, 'OHA_InteractAbilities', InteractAbilities)
    print('[InteractAbilities] Granted interact abilities to bot heroes (total granted: ' .. tostring(InteractAbilities.grantedCount) .. ').')
    return true
end

return InteractAbilities
