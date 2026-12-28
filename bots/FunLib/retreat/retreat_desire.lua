local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local RetreatThreat = require(GetScriptDirectory()..'/FunLib/retreat/retreat_threat')

local M = {}

function M.ConsiderCompleteItem(bot, state)
    local nEnemyHeroes = state.nEnemyHeroes
    local nTeamFightLocation = J.GetTeamFightLocation(bot)
    if nTeamFightLocation == nil and #nEnemyHeroes == 0 and bot:DistanceFromFountain() < 4400 and not bot:HasModifier('modifier_fountain_aura_buff') then
        if J.Item.GetEmptyInventoryAmount(bot) == 0 then
            -- check if stash has recipe
            local bRecipeInStash = false
            local sItemRecipe = ''
            for i = 9, 14 do
                local hStashItem = bot:GetItemInSlot(i)
                if hStashItem then
                    if string.find(hStashItem:GetName(), 'item_recipe') then
                        sItemRecipe = hStashItem:GetName()
                        bRecipeInStash = true
                        break
                    end
                end
            end

            if bRecipeInStash then
                local sItemName = string.gsub(sItemRecipe, '_recipe', '')
                local tItemComponents = GetItemComponents(sItemName)[1]
                local count = 0
                for i = 0, 14 do
                    local hItem = bot:GetItemInSlot(i)
                    if hItem and not hItem:IsCombineLocked() then
                        local sItemName_ = hItem:GetName()
                        if i <= 8 and string.find(sItemName_, 'recipe') then
                            return 0
                        end
                        for j = 1, #tItemComponents do
                            if sItemName_ == tItemComponents[j] then
                                count = count + 1
                            end
                        end
                    end
                end

                if count > 0 and count == #tItemComponents then
                    return BOT_MODE_DESIRE_ABSOLUTE * 1.5
                end
            end
        end
    end
    return 0
end

function M.GetDesireHelper(bot, state, deps)
    local Threat = (deps and deps.RetreatThreat) or RetreatThreat
    local Strat  = (deps and deps.Strategy) or Strategy

    local botActiveMode = bot:GetActiveMode()
    state.botActiveMode = botActiveMode
    state.bHardStay = false

    if not bot:IsAlive()
    or bot:HasModifier('modifier_dazzle_nothl_projection_soul_clone')
    or bot:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
    or bot:HasModifier('modifier_item_helm_of_the_undying_active')
    or (botActiveMode == BOT_MODE_EVASIVE_MANEUVERS)
    or (bot:GetUnitName() == 'npc_dota_hero_lone_druid' and bot:HasModifier('modifier_fountain_aura_buff') and DotaTime() < 0)
    or bot:HasModifier('modifier_item_satanic_unholy')
    or J.GetModifierTime(bot, "modifier_abaddon_borrowed_time") > 2
    or J.GetModifierTime(bot, "modifier_muerta_pierce_the_veil_buff") > 2
    or J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') > 3
    or J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 3
    or (bot:GetUnitName() == 'npc_dota_hero_dark_willow'
        and bot:HasModifier('modifier_dark_willow_shadow_realm_buff')
        and J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff') > 0.75
        and (bot:HasModifier('modifier_dark_willow_bedlam') or (bot:HasScepter() and J.GetHP(bot) > 0.35)))
    or (bot:GetUnitName() == 'npc_dota_hero_bex'
        and bot:HasModifier('modifier_bex_howling_mass')
        and J.GetModifierTime(bot, 'modifier_bex_howling_mass') > 2.0
        and J.GetHP(bot) > 0.35)
    then
        state.bHardStay = true
        return BOT_MODE_DESIRE_NONE
    end

    -- cache bot state
    state.botHP          = J.GetHP(bot)
    local rawBotHP       = state.botHP
    state.rawBotHP       = rawBotHP
    state.botMP          = J.GetMP(bot)
    state.botName        = bot:GetUnitName()
    state.botHealth      = bot:GetHealth()
    state.botHealthRegen = bot:GetHealthRegen()
    state.botManaRegen   = bot:GetManaRegen()
    state.botLocation    = bot:GetLocation()
    state.botTarget      = J.GetProperTarget(bot)
    state.botLevel       = bot:GetLevel()
    state.hTeamAncient   = GetAncient(GetTeam())
    state.hEnemyAncient  = GetAncient(GetOpposingTeam())

    local botName        = state.botName
    local botHealth      = state.botHealth
    local botHealthRegen = state.botHealthRegen
    local botManaRegen   = state.botManaRegen
    local botLocation    = state.botLocation
    local hTeamAncient   = state.hTeamAncient

    -- build world once
    local C = Threat.BuildContext(bot, state)
    state.nAllyHeroes  = C.allyHeroes
    state.nEnemyHeroes = C.enemyHeroes
    local nAllyHeroes  = C.allyHeroes
    local nEnemyHeroes = C.enemyHeroes

    local nAllyTowers      = C.allyTowers1200
    local nEnemyTowers     = C.enemyTowers1200
    local nEnemyLaneCreeps = C.enemyLaneCreeps1200

    local bWeAreStronger = J.WeAreStronger(bot, 1600)
    local bTeamFight     = J.IsInTeamFight(bot, 1200)

    if bTeamFight and botName == "npc_dota_hero_skeleton_king"
        and bot:GetLevel() >= 6
    then
        local abilityR = bot:GetAbilityByName("skeleton_king_reincarnation")
        if abilityR ~= nil and abilityR:GetCooldownTimeRemaining() <= 1.0 and bot:GetMana() >= 160 then
            state.bHardStay = true
            return BOT_MODE_DESIRE_NONE
        end
    end

    -- Don't abort Ursa solo Roshan mid-stack when lifesteal is sustaining him and no enemy heroes are present
    if botName == 'npc_dota_hero_ursa'
        and botActiveMode == BOT_MODE_ROSHAN
        and state.botHP >= 0.22
        and #nEnemyHeroes == 0
    then
        state.bHardStay = true
        return BOT_MODE_DESIRE_NONE
    end

    if DotaTime() < 0 and state.botHP < 1 then
        for _, enemy in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemy) and not enemy:IsBot() then
                return RemapValClamped(state.botHP, 1, 0.1, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
            end
        end
    end

    if state.botHP < 0.3 and #nEnemyHeroes >= 2 and bot:WasRecentlyDamagedByAnyHero(1) then
        return RemapValClamped(state.botHP, 0.5, 0, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end
    -- Even vs a SINGLE fed enemy hero (e.g. raid-boss Undying on High Ground), a critically low bot (<26% HP)
    -- taking hero damage must be able to beat 0.96 defend/roam locks and disengage to fountain (unless Ancient is dying!)
    if state.botHP < 0.26 and #nEnemyHeroes >= 1 and bot:WasRecentlyDamagedByAnyHero(1.8) then
        local ancientDying = hTeamAncient ~= nil and J.GetHP(hTeamAncient) < 0.45 and J.Utils.CountEnemyHeroesNear(hTeamAncient:GetLocation(), 1550) >= 1
        local enemyAboutToDie = J.IsValidHero(nEnemyHeroes[1]) and J.GetHP(nEnemyHeroes[1]) < 0.14 and GetUnitToUnitDistance(bot, nEnemyHeroes[1]) <= bot:GetAttackRange() + 180
        if not ancientDying and not enemyAboutToDie then
            return RemapValClamped(state.botHP, 0.26, 0.08, 0.94, BOT_MODE_DESIRE_ABSOLUTE)
        end
    end
    if Threat.LowChanceToRun(bot, state) then
        return BOT_MODE_DESIRE_MODERATE
    end

    -- Not part of actual retreat
    if (botName == 'npc_dota_hero_lone_druid' and DotaTime() > 25 and DotaTime() < state.fRetreatFromRoshanTime + 6.5) then
        return 3.33
    end

    local vRoshanLocation = J.GetCurrentRoshanLocation()

    if botName == 'npc_dota_hero_lone_druid'
        and botActiveMode == BOT_MODE_ITEM
        and GetUnitToLocationDistance(bot, vRoshanLocation)
        and IsLocationVisible(vRoshanLocation)
    then
        if C.aegisNearby1200 then
            state.fRetreatFromRoshanTime = DotaTime()
            return 3.33
        end
    end

    -- when roshan dies, every desire sometimes drops to 0 somehow and it lingers in Roshan mode (which is also 0)
    if botActiveMode == BOT_MODE_ROSHAN
        and not J.IsRoshanAlive()
        and GetUnitToLocationDistance(bot, vRoshanLocation)
        and IsLocationVisible(vRoshanLocation)
    then
        if not C.aegisNearby1200 then
            return BOT_MODE_DESIRE_MODERATE
        end
    end

    if bot:HasModifier('modifier_fountain_fury_swipes_damage_increase')
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_skeleton_king_reincarnation_scepter_active'))
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_item_helm_of_the_undying_active'))
    then
        return RemapValClamped(state.botHP, 0.9, 0.5, BOT_MODE_DESIRE_VERYLOW, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if (bot:HasModifier('modifier_doom_bringer_doom_aura_enemy') and (#nEnemyHeroes > 0 or #nEnemyHeroes > #nAllyHeroes + 1))
        or (bot:HasModifier('modifier_razor_static_link_debuff') and J.IsUnitNearby(bot ,nEnemyHeroes, 700, 'npc_dota_hero_razor', true) and #nEnemyHeroes >= #nAllyHeroes)
        or (bot:HasModifier('modifier_ursa_fury_swipes_damage_increase') and not bTeamFight and J.IsUnitNearby(bot, nEnemyHeroes, 700, 'npc_dota_hero_ursa', true))
        or (bot:HasModifier('modifier_ice_blast') and not bTeamFight and #nEnemyHeroes > #nAllyHeroes)
    then
        return RemapValClamped(state.botHP, 0.9, 0.6, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if botName == 'npc_dota_hero_huskar' and not bot:HasModifier('modifier_item_spirit_vessel_damage') then
        local hAbility = bot:GetAbilityByName('huskar_berserkers_blood')
        if hAbility and hAbility:IsTrained() and hAbility:GetLevel() >= 3 then
            if state.botHP > 0.2 and botHealthRegen > 30 then state.botHP = 1 end
            if state.botHP < 0.3 and (#nEnemyHeroes == 0 and J.HasItem(bot, 'item_armlet')) then state.botHP = 1 end
        end
    end

    -- Clean post-push disband retreat: when enemy high-value cores are about to respawn
    -- and our battered pushing squad disbanded, disengage cleanly to heal/reset!
    if Strat.ShouldDisbandLowHPPush(bot)
        and state.botHP < 0.65
        and bot:DistanceFromFountain() > 3500
    then
        return BOT_MODE_DESIRE_VERYHIGH
    end

    -- Near-fountain low-MP top-off scaled smoothly by distance (mirrors Valve Retreat_v9_Exact 1500..4000u curve)
    -- During laning phase, only recall for low MP if ALREADY near base (<=2400u) or critically low HP (<28%),
    -- so mid laners stepping behind mid T1 (~3900u) at 40% HP don't walk 8,500u back to fountain and drop 2 waves!
    local mpRecallDist = J.IsInLaningPhase() and (rawBotHP < 0.28 and 3600 or 2400) or 4000
    if botName ~= 'npc_dota_hero_huskar'
        and state.botMP < 0.4
        and bot:DistanceFromFountain() <= mpRecallDist
        and not bTeamFight
        and (#nEnemyHeroes == 0 or state.botHP < 0.55)
    then
        local distFactor = RemapValClamped(bot:DistanceFromFountain(), 1500, mpRecallDist, 1.0, 0.35)
        local mpHpDesire = RemapValClamped(math.min(state.botHP, state.botMP), 0.15, 0.40, BOT_MODE_DESIRE_VERYHIGH, BOT_MODE_DESIRE_HIGH)
        local lowMpDesire = mpHpDesire * distFactor
        if lowMpDesire >= BOT_MODE_DESIRE_MODERATE then
            return lowMpDesire
        end
    end

    if bot:HasModifier('modifier_fountain_aura_buff') then
        if state.botHP <= 0.9 or (state.botMP <= 0.8 and botName ~= 'npc_dota_hero_huskar') then
            return RemapValClamped(state.botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
        end

        if (#nEnemyHeroes > #nAllyHeroes) and not bWeAreStronger and not J.CanBeAttacked(hTeamAncient)
        then
            return RemapValClamped(state.botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_HIGH)
        end
    end

    if J.IsInLaningPhase() or state.botHP < 0.35 then
        local creepDamage = 0
        local nEnemyCreeps = bot:GetNearbyCreeps(1200, true)
        for _, creep in pairs(nEnemyCreeps) do
            if J.IsValid(creep)
                and not J.IsRoshan(creep)
                and not J.IsTormentor(creep)
                and creep:GetAttackTarget() == bot
            then
                creepDamage = creepDamage + bot:GetActualIncomingDamage(creep:GetAttackDamage() * creep:GetAttackSpeed() * 3.0, DAMAGE_TYPE_PHYSICAL)
            end
        end

        -- Avoid fleeing at 50-95% HP just because 2-3 lane creeps briefly aggroed while stepping up to last hit/harass
        -- (native_laning.lua already performs Valve's exact CountNonKillableCreepAggro >= 2 stepback cleanly in-lane!)
        local creepRatio = creepDamage / (botHealth + botHealthRegen * 3.0)
        local creepThreshold = (rawBotHP < 0.45) and 0.22 or 0.48
        if creepRatio > creepThreshold and (rawBotHP < 0.70 or not J.IsInLaningPhase()) then
            local creepDesire = RemapValClamped(state.botHP, 0.9, 0.45, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
            if state.botHP > 0.65 and not bot:WasRecentlyDamagedByAnyHero(2.0) and creepRatio < 0.65 then
                creepDesire = math.min(creepDesire, 0.62)
            end
            return creepDesire
        end
    end

    -- should directly run
    if bot:IsAlive() then
        if state.fCurrentRunTime ~= 0 and DotaTime() < state.fCurrentRunTime + state.fShouldRunTime then
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        else
            state.fCurrentRunTime = 0
        end

        state.fShouldRunTime = Threat.ShouldRun(bot, state)
        if state.fShouldRunTime ~= 0 then
            if state.fCurrentRunTime == 0 then
                state.fCurrentRunTime = DotaTime()
            end
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        end
    end

    -- try complete items
    local nCompletItemDesire = M.ConsiderCompleteItem(bot, state)
    if nCompletItemDesire > 0 then
        return nCompletItemDesire
    end

    -- ==== nearby counts (reusing context + last-seen augmentation) ====
    local nEnemyNearbyCount = #nEnemyHeroes
    local nAllyNearbyCount  = #nAllyHeroes

    local unseenCount = 0
    -- Spatial hysteresis band: enter retreat at 1600u (laning) / 2000u (pushing) / 2300u (normal),
    -- exit retreat only after pulling back past 2800u so bots never ping-pong across the circle edge!
    local bInLaning = J.IsInLaningPhase()
    local unseenScanRadius = bInLaning and 1600
        or ((botActiveMode == BOT_MODE_RETREAT) and 2800 or (J.IsPushing(bot) and 2000 or 2300))
    for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(id) then
            local info = GetHeroLastSeenInfo(id)
            if info ~= nil then
                local dInfo = info[1]
                if dInfo ~= nil and GetUnitToLocationDistance(bot, dInfo.location) <= unseenScanRadius and dInfo.time_since_seen <= 4.0 then
                    unseenCount = unseenCount + 1
                end
            end
        end
    end
    if unseenCount > #nEnemyHeroes then
        nEnemyNearbyCount = unseenCount
        -- Keep ally comparison radius symmetric with unseen-enemy scan so pushing squads never panic-flee
        -- from fogged enemies 2000u away behind towers when their teammates are grouped right behind them!
        local symAllies = #J.GetAlliesNearLoc(botLocation, unseenScanRadius)
        if symAllies > nAllyNearbyCount then
            nAllyNearbyCount = symAllies
        end
    end

    -- apply single-pass extras (golem/tombstone/sun/tower danger; ally sun)
    nEnemyNearbyCount = nEnemyNearbyCount + C.enemyNearbyExtra
    nAllyNearbyCount  = nAllyNearbyCount  + C.allyNearbyExtra

    if J.IsInLaningPhase()
        and J.IsValidBuilding(nAllyTowers[1])
        and bot:HasModifier('modifier_tower_aura_bonus')
        and #nEnemyLaneCreeps <= 1
    then
        nAllyNearbyCount = nAllyNearbyCount + 1
    end

    -- regen over 5s lookahead (guarded against 0 max mana on Huskar)
    local maxHP = bot:GetMaxHealth()
    if maxHP ~= nil and maxHP > 0 then
        state.botHP = state.botHP + (botHealthRegen * 5.0 / maxHP)
    end
    local maxMP = bot:GetMaxMana()
    if maxMP ~= nil and maxMP > 0 then
        state.botMP = state.botMP + (botManaRegen * 5.0 / maxMP)
    end

    local nHealth = 0
    if botName == 'npc_dota_hero_medusa' then
        local unitHealth    = botHealth - bot:GetMana()
        local unitMaxHealth = math.max(1, bot:GetMaxHealth() - bot:GetMaxMana())
        nHealth = math.max(0, unitHealth / unitMaxHealth) * 0.2 + state.botMP * 0.8
    elseif botName == 'npc_dota_hero_huskar' then
        nHealth = state.botHP
    else
        nHealth = state.botHP * 0.8 + state.botMP * 0.2
    end

    local nDesire = 1 - ((nHealth + 1 - (1 - nHealth) ^ 4) / 2)

    if nEnemyNearbyCount > 0 then
        local localFight = Strat.EvaluateLocalFight(bot, 1500)
        local defendingAncient = hTeamAncient ~= nil
            and GetUnitToUnitDistance(bot, hTeamAncient) <= 1350
            and J.Utils.CountEnemyHeroesNear(hTeamAncient:GetLocation(), 1550) >= 1
        if bInLaning and rawBotHP >= 0.42 then
            -- Valve Retreat_v9_Exact (0x182be3750) laning parity: enemy power/numbers advantage is capped at
            -- max() <= 0.46 (NEVER summed to 1.00 at 75-95% HP when a support steps 1600u away to ward/pull!).
            -- Real lethal threats are still handled at full 0.78-1.10 by laningThreat.critical, bce90, and ShouldRun.
            if nEnemyNearbyCount > nAllyNearbyCount or localFight.suicide or not bWeAreStronger then
                nDesire = math.max(nDesire, (nEnemyNearbyCount > nAllyNearbyCount) and 0.46 or 0.40)
            end
        else
            if nEnemyNearbyCount - nAllyNearbyCount > 0 then
                nDesire = nDesire + (nEnemyNearbyCount - nAllyNearbyCount) * (0.75 / 4)
                if bInLaning then
                    nDesire = nDesire + (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot)) * (0.75 / 4)
                end
            end

            local bEvenLane = bInLaning and nEnemyNearbyCount <= nAllyNearbyCount
            if not bWeAreStronger and nEnemyNearbyCount >= nAllyNearbyCount and not (bEvenLane and rawBotHP >= 0.48) then
                nDesire = nDesire + 0.25
            end
            if localFight.suicide and not defendingAncient and not (bEvenLane and rawBotHP >= 0.46) then
                local powerFear = RemapValClamped(localFight.ratio, 0.25, 0.68, 0.65, 0.35)
                nDesire = nDesire + powerFear
            end
        end
        -- Behind-game farming core proactive dodge: peel out EARLY only when split/isolated (<=2 allies)
        -- or severely outgunned (<0.72) / outnumbered, and never while safely inside allied tower aura!
        if not defendingAncient
            and not Strat.IsAssignedDefender(bot)
            and not bot:HasModifier('modifier_tower_aura_bonus')
            and Strat.IsTeamBehind()
            and J.GetPosition(bot) <= 2
            and (localFight.allyCount <= 2 or localFight.ratio < 0.72)
            and (localFight.ratio < 0.72 or localFight.enemyCount > localFight.allyCount)
            and Strat.IsLocationThreatenedByEnemyCoreOrGroup(bot, botLocation, 1550)
        then
            nDesire = math.max(nDesire, 0.84)
        end
        if nAllyNearbyCount >= nEnemyNearbyCount or bWeAreStronger then
            if bot:HasModifier('modifier_oracle_false_promise_timer') and J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 2.0 and J.IsUnitNearby(bot, nAllyHeroes, 1200, 'npc_dota_hero_oracle', true) then
                nDesire = nDesire - 0.25
            end
            if bot:HasModifier('modifier_dazzle_shallow_grave') and J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') >= 2.0 and J.IsUnitNearby(bot, nAllyHeroes, 1200, 'npc_dota_hero_dazzle', true) then
                nDesire = nDesire - 0.2
            end
            if bot:HasModifier('modifier_item_satanic_unholy') then
                nDesire = nDesire - 0.3
            end

            local hAbility = bot:GetAbilityByName('slark_shadow_dance')
            if J.CanCastAbility(hAbility)
                or (hAbility ~= nil and hAbility:IsTrained() and hAbility:GetCooldownTimeRemaining() <= 3 and bot:GetMana() >= 150)
                or (bot:HasModifier('modifier_slark_shadow_dance') and J.GetModifierTime(bot, 'modifier_slark_shadow_dance') > 1.5)
            then
                nDesire = nDesire - 0.3
            end
        end
    end

    if bot:DistanceFromFountain() > 4000 then
        if (nEnemyNearbyCount == 0 and unseenCount == 0) and #nEnemyTowers == 0 then nDesire = nDesire - 0.25 end
    end

    if J.IsInLaningPhase() then
        local laningThreat = Strat.EvaluateLaningThreat(bot)
        if laningThreat.posture == "critical" then
            -- Proactively beat laning's 0.85 CS lock when facing lethal burst / outnumbered focus!
            local critDesire = RemapValClamped(laningThreat.lethalRatio, 0.55, 1.15, 0.86, 0.96)
            if nDesire < critDesire then
                nDesire = critDesire
            end
        elseif laningThreat.posture == "confident"
            and (rawBotHP >= 0.68 or not bot:WasRecentlyDamagedByAnyHero(2.0))
            and rawBotHP > 0.28
            and bot:DistanceFromFountain() > 3800
            and (nEnemyNearbyCount <= nAllyNearbyCount)
        then
            nDesire = nDesire - 0.75
        elseif (rawBotHP >= 0.68 or not bot:WasRecentlyDamagedByAnyHero(2.0))
            and rawBotHP > 0.34
            and bot:DistanceFromFountain() > 3600
            and (nEnemyNearbyCount <= nAllyNearbyCount)
        then
            -- Even-lane non-critical posture: stay in BOT_MODE_LANING so single pokes / DoT ticks (e.g. Liquid Fire)
            -- don't banish healthy laners into BOT_MODE_RETREAT; lethal danger is still caught by critical/bce90!
            nDesire = nDesire - 0.60
        end
    end

    -- nDesire = nDesire + Threat.GetUnitDesire(bot, state, 1200) -- (left commented as original)
    nDesire = nDesire + Threat.RetreatWhenTowerTargetedDesire(bot, state)

    -- Valve Retreat_Flag_bce90 (0x182bbce90) 3s lethal-burst safety floor:
    -- Only triggers when <=45% raw HP AND actively damaged by an enemy hero in the last 1.5s,
    -- saving focused low-HP bots from lethal 3s burst without ever causing false-positive flees in 2v2/5v5!
    -- Respects Huskar's Berserker's Blood sustain override (state.botHP >= 0.95).
    if rawBotHP <= 0.45 and state.botHP < 0.95 and #nEnemyHeroes >= 1 and bot:WasRecentlyDamagedByAnyHero(1.5) then
        local ancientDying = hTeamAncient ~= nil
            and J.GetHP(hTeamAncient) < 0.45
            and J.Utils.CountEnemyHeroesNear(hTeamAncient:GetLocation(), 1550) >= 1
        local enemyAboutToDie = false
        local lethalDmg3s = 0
        local botAtkRange = (bot:GetAttackRange() or 150) + 180

        for _, enemy in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
                local eDist = GetUnitToUnitDistance(bot, enemy)
                if eDist <= botAtkRange and J.GetHP(enemy) < 0.14 then
                    enemyAboutToDie = true
                end
                if eDist <= 1050 then
                    local targetingMe = (enemy:GetAttackTarget() == bot)
                    local eRange = (enemy:GetAttackRange() or 150) + 150
                    if targetingMe or eDist <= eRange then
                        local est3s = enemy:GetEstimatedDamageToTarget(true, bot, 3.0, DAMAGE_TYPE_ALL) or 0
                        lethalDmg3s = lethalDmg3s + est3s * (targetingMe and 1.0 or 0.4)
                    end
                end
            end
        end

        if not ancientDying and not enemyAboutToDie and lethalDmg3s > 0 then
            for _, tw in pairs(nEnemyTowers or {}) do
                if J.IsValidBuilding(tw) and tw:GetAttackTarget() == bot then
                    lethalDmg3s = lethalDmg3s + bot:GetActualIncomingDamage(tw:GetAttackDamage() * tw:GetAttackSpeed() * 3.0, DAMAGE_TYPE_PHYSICAL)
                end
            end
            for _, cr in pairs(nEnemyLaneCreeps or {}) do
                if J.IsValid(cr) and cr:GetAttackTarget() == bot then
                    lethalDmg3s = lethalDmg3s + bot:GetActualIncomingDamage(cr:GetAttackDamage() * cr:GetAttackSpeed() * 3.0, DAMAGE_TYPE_PHYSICAL)
                end
            end
            if lethalDmg3s > (botHealth + botHealthRegen * 3.0) * 1.10 then
                local bceDesire = RemapValClamped(rawBotHP, 0.45, 0.20, 0.78, 0.92)
                if nDesire < bceDesire then
                    nDesire = bceDesire
                end
            end
        end
    end

    -- Siege / HG push highest-HP tank & Heart of Tarrasque rule:
    -- If this bot is the highest-current-HP ally on an active push OR holds Heart of Tarrasque
    -- (and team is NOT disbanding for low HP + enemy respawn, nor losing a suicide fight to enemy heroes),
    -- do NOT peel off and retreat from chip/tower damage!
    if J.IsPushing(bot)
        and not Strat.ShouldDisbandLowHPPush(bot)
        and state.botHP >= 0.35
        and (#nEnemyHeroes == 0 or not Strat.EvaluateLocalFight(bot, 1500).suicide)
        and Strat.IsSiegeTankOrHeartHolder(bot, botLocation)
    then
        nDesire = math.min(nDesire, 0.25)
    end

    return Min(nDesire, 1.0)
end

function M.GetDesire(bot, state, deps)
    local Strat = (deps and deps.Strategy) or Strategy

    -- local cacheKey = 'GetRetreatDesire'..tostring(bot:GetPlayerID())
    -- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35 * (1 + Customize.ThinkLess))
    -- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
    local res = M.GetDesireHelper(bot, state, deps)
    -- Retreat hysteresis (laning + mid/late): prevent 0.25-0.6s RETREAT <-> LANING/PUSH/DEFEND ping-pong
    -- when stepping 80u back crosses the unseen-enemy or aggro boundary and causes a sudden desire cliff.
    -- Immediately release hysteresis when a hard-stay combat buff (Satanic/BorrowedTime/Grave/Reincarnation) activates!
    local now = DotaTime()
    if state.bHardStay then
        state.fRetreatHoldUntil = -90
        state.fRetreatHoldDesire = 0
    elseif bot:IsAlive() and bot:DistanceFromFountain() > 1400 and not bot:HasModifier('modifier_fountain_aura_buff') then
        if J.IsInLaningPhase() then
            local rawBotHP = state.rawBotHP or J.GetHP(bot)
            local hasAtkAlly = false
            if rawBotHP >= 0.35 then
                local atkAllies = bot:GetNearbyHeroes(900, false, BOT_MODE_ATTACK) or {}
                for i = 1, #atkAllies do
                    if atkAllies[i] ~= bot then hasAtkAlly = true break end
                end
            end
            if hasAtkAlly then
                state.fRetreatHoldUntil = -90
                state.fRetreatHoldDesire = 0
            elseif res >= 0.68 then
                state.fRetreatHoldUntil = now + 0.35
                state.fRetreatHoldDesire = math.min(res, 0.70)
            elseif bot:GetActiveMode() == BOT_MODE_RETREAT and now < state.fRetreatHoldUntil then
                res = math.max(res, state.fRetreatHoldDesire * 0.95)
            end
        else
            if res >= 0.50 then
                state.fRetreatHoldUntil = now + 0.95
                state.fRetreatHoldDesire = math.min(res, 0.78)
            elseif bot:GetActiveMode() == BOT_MODE_RETREAT and now < state.fRetreatHoldUntil then
                res = math.max(res, state.fRetreatHoldDesire * 0.92)
            end
        end
    else
        state.fRetreatHoldUntil = -90
        state.fRetreatHoldDesire = 0
    end
    -- During 1st Tormentor hard lock, don't let low-mana / stash-item retreat hijack healthy bots
    -- (<50% HP heal-at-fountain is already handled cleanly inside mode_side_shop_generic!)
    if Strat.GetTormentorLockLevel() == "hard"
    and J.GetHP(bot) >= 0.45
    and not bot:HasModifier('modifier_fountain_aura_buff')
    and res > 0.85 then
        res = 0.85
    end
    -- J.Utils.SetCachedVars(cacheKey, res)
    return res
end

return M
