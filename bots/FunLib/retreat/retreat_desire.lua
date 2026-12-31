local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local StackPull = require(GetScriptDirectory()..'/FunLib/aba_stack_pull')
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
    state.bGlyphStepBack = false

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

    -- Clean post-rax exit: right after destroying T3 + both Barracks, step down out of enemy HG together as 5!
    if Strat.ShouldExitEnemyBaseAfterRax ~= nil and Strat.ShouldExitEnemyBaseAfterRax(bot) then
        return BOT_MODE_DESIRE_ABSOLUTE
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
    -- During laning phase, NEVER suck Mid (e.g. SF) from behind Mid T2 (~3500u) all the way into Fountain!
    -- Only recall for low MP in laning if already near base (<=1800u) or critically low HP (<24%) with no regen items.
    local hasLaneRegen = J.HasItem(bot, 'item_tango') or J.HasItem(bot, 'item_flask') or J.HasItem(bot, 'item_bottle')
    local mpRecallDist = J.IsInLaningPhase() and ((rawBotHP < 0.24 and not hasLaneRegen) and 2800 or 1800) or 4000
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

    -- Post-laning sticky fountain refill for non-sustain heroes:
    -- Fixes 30-42% HP neutral-camp ping-pong loops where a non-sustain core walks away at 29%,
    -- ticks to 31%, turns back into neutrals, and loses 3-4 minutes with 0 LH!
    -- Only triggers when truly low without sustain/safe-nearby-wave, and holds cleanly to >=78% HP
    -- (or until sustain arrives / urgent teamfight/defense overrides).
    local hasReliableSustain = (botHealthRegen >= 14)
        or hasLaneRegen
        or bot:HasModifier('modifier_flask_healing')
        or bot:HasModifier('modifier_tango_heal')
        or bot:HasModifier('modifier_bottle_regeneration')
        or J.HasItem(bot, 'item_lifesteal')
        or J.HasItem(bot, 'item_mask_of_madness')
        or J.HasItem(bot, 'item_vladmir')
        or J.HasItem(bot, 'item_satanic')
        or J.HasItem(bot, 'item_heart')
        or J.HasItem(bot, 'item_tranquil_boots')
        or J.HasItem(bot, 'item_vanguard')
        or J.HasItem(bot, 'item_crimson_guard')
        or J.HasItem(bot, 'item_bloodstone')
    if not bot:IsAlive() or J.IsInLaningPhase() or botName == 'npc_dota_hero_huskar'
        or rawBotHP >= 0.78 or hasReliableSustain
        or bot:HasModifier('modifier_fountain_aura_buff')
    then
        state.bFountainRefillActive = false
    elseif #nEnemyHeroes == 0 and not bTeamFight and not Strat.IsAssignedDefender(bot) then
        local distFtn = bot:DistanceFromFountain()
        local hasSafeCloseWave = false
        if rawBotHP >= 0.28 then
            local nearLaneCreeps = bot:GetNearbyLaneCreeps(1550, true) or {}
            local nearAllyCreeps = bot:GetNearbyLaneCreeps(1550, false) or {}
            if #nearLaneCreeps >= 1 and #nearAllyCreeps >= 2 and #nEnemyTowers == 0 then
                hasSafeCloseWave = true
            end
        end
        if not state.bFountainRefillActive then
            if (rawBotHP < 0.36 and distFtn <= 6400 and not hasSafeCloseWave)
                or (rawBotHP < 0.26 and distFtn <= 9000)
            then
                state.bFountainRefillActive = true
            end
        end
        if state.bFountainRefillActive then
            local ancThreat = hTeamAncient ~= nil and J.Utils.CountEnemyHeroesNear(hTeamAncient:GetLocation(), 2400) >= 1
            if not ancThreat and not (Strat.ShouldJoinPushCampaign and Strat.ShouldJoinPushCampaign(bot) and rawBotHP >= 0.36) then
                return 0.83
            end
            state.bFountainRefillActive = false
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

    local bIntentionalStackPull = (#nEnemyHeroes == 0 and rawBotHP >= 0.30
        and StackPull.HasActiveTask ~= nil and StackPull.HasActiveTask(bot))
    if (J.IsInLaningPhase() or state.botHP < 0.35) and not bIntentionalStackPull then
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
        local creepThreshold = (not J.IsInLaningPhase() and #nEnemyHeroes == 0) and 0.42 or ((rawBotHP < 0.45) and 0.22 or 0.48)
        if creepRatio > creepThreshold and (rawBotHP < 0.70 or not J.IsInLaningPhase()) then
            local creepDesire = RemapValClamped(state.botHP, 0.9, 0.45, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
            if state.botHP > 0.65 and not bot:WasRecentlyDamagedByAnyHero(2.0) and creepRatio < 0.65 then
                creepDesire = math.min(creepDesire, 0.62)
            end
            return creepDesire
        end
    end

    -- should directly run (release stale 3-4s RET(1.10) lock immediately once healthy in a grouped teamfight!)
    if bot:IsAlive() then
        local bGroupedSafeNow = rawBotHP >= 0.52 and (#nAllyHeroes >= 3 or (#nAllyHeroes >= #nEnemyHeroes and #nAllyHeroes >= 2))
            and J.GetDistanceFromEnemyFountain(bot) > 1400
            and not bot:HasModifier('modifier_medusa_stone_gaze_facing')
            and not (#nEnemyTowers >= 1 and nEnemyTowers[1]:GetAttackTarget() == bot)
        if bGroupedSafeNow and state.fCurrentRunTime ~= 0 then
            state.fCurrentRunTime = 0
            state.fShouldRunTime = 0
        end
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
            local fightFear = 0
            if not bWeAreStronger and nEnemyNearbyCount >= nAllyNearbyCount and not (bEvenLane and rawBotHP >= 0.48) then
                fightFear = 0.25
            end
            if localFight.suicide and not defendingAncient and not (bEvenLane and rawBotHP >= 0.46) then
                -- Do NOT stack powerFear on top of +0.25 or panic-flee healthy heroes in grouped 3+ ally even/advantaged fights!
                local groupedHealthy = (not bInLaning) and nAllyNearbyCount >= 3 and rawBotHP >= 0.50 and nEnemyNearbyCount <= nAllyNearbyCount
                if not groupedHealthy then
                    local powerFear = RemapValClamped(localFight.ratio, 0.25, 0.68, 0.55, 0.25)
                    if nAllyNearbyCount >= 3 and rawBotHP >= 0.40 then
                        powerFear = powerFear * 0.55
                    end
                    fightFear = math.max(fightFear, powerFear)
                end
            end
            nDesire = nDesire + fightFear
        end
        -- Behind-game SOLO farming core proactive dodge: peel out EARLY ONLY when truly solo (allyCount <= 1);
        -- NEVER auto-flee a 2v2 / 3v3 / 5v5 teamfight at 80% HP!
        if not defendingAncient
            and not Strat.IsAssignedDefender(bot)
            and not bot:HasModifier('modifier_tower_aura_bonus')
            and Strat.IsTeamBehind()
            and J.GetPosition(bot) <= 2
            and localFight.allyCount <= 1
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

    if bot:DistanceFromFountain() > 4000 and rawBotHP >= 0.35 then
        if (nEnemyNearbyCount == 0 and unseenCount == 0) and #nEnemyTowers == 0 then nDesire = nDesire - 0.25 end
    end
    -- Zero ghost residual retreat (0.01..0.32) for healthy heroes with zero threats nearby so modes never stall!
    if rawBotHP >= 0.88 and (state.botMP or 1.0) >= 0.45
        and nEnemyNearbyCount == 0 and unseenCount == 0 and #nEnemyTowers == 0
        and not bot:HasModifier('modifier_fountain_aura_buff')
        and not bot:WasRecentlyDamagedByAnyHero(2.5)
        and nDesire < 0.35
    then
        nDesire = 0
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
            and bot:DistanceFromFountain() > 2400
            and (nEnemyNearbyCount <= nAllyNearbyCount)
        then
            nDesire = nDesire - 0.75
        elseif (rawBotHP >= 0.68 or not bot:WasRecentlyDamagedByAnyHero(2.0))
            and rawBotHP > 0.42
            and bot:DistanceFromFountain() > 2400
            and (nEnemyNearbyCount <= nAllyNearbyCount)
        then
            -- Even-lane non-critical posture: stay in BOT_MODE_LANING so single pokes / DoT ticks (e.g. Liquid Fire)
            -- don't banish healthy laners into BOT_MODE_RETREAT; lethal danger is still caught by critical/bce90!
            nDesire = nDesire - 0.60
        end

        -- Exposed low-HP laner (<45% HP) away from own tower facing >=1 visible enemy -> keep moderate retreat
        -- (do NOT outbid LANE*1.10; low-HP laners widen standoff to ~1200u XP range & ferry Salve instead of leaving Mid empty!)
        if rawBotHP <= 0.45 and #nEnemyHeroes >= 1 and (nEnemyNearbyCount >= nAllyNearbyCount or rawBotHP <= 0.32)
            and not bot:HasModifier('modifier_tower_aura_bonus')
        then
            local lowLaneRet = RemapValClamped(rawBotHP, 0.45, 0.22, 0.72, 0.90)
            if nDesire < lowLaneRet then
                nDesire = lowLaneRet
            end
        end

        -- Critically low HP laner (<=24% HP, or <=34% HP with ZERO real heal/salve/tango/bottle-charges) ->
        -- recall only when truly out of sustain; otherwise stay at safe 1200u XP range and ferry regen!
        local hasBottleCharges = J.Item.GetItemCharges(bot, 'item_bottle') > 0
        local hasCourierRegen = (bot.GetCourierValue and (bot:GetCourierValue() or 0) > 0) or false
        local hasActiveOrReadyHeal = bot:HasModifier('modifier_tango_heal')
            or bot:HasModifier('modifier_flask_healing')
            or bot:HasModifier('modifier_bottle_regeneration')
            or J.HasItem(bot, 'item_flask')
            or J.HasItem(bot, 'item_tango')
            or hasBottleCharges
            or hasCourierRegen
        local safeTowerSoak = bot:HasModifier('modifier_tower_aura_bonus')
            and #nEnemyHeroes == 0 and not bot:WasRecentlyDamagedByAnyHero(2.5) and rawBotHP >= 0.28
        if botName ~= 'npc_dota_hero_huskar'
            and bot:DistanceFromFountain() > 1400
            and (rawBotHP <= 0.24 or (rawBotHP <= 0.34 and not hasActiveOrReadyHeal and not safeTowerSoak))
        then
            local critLowLaneRet = RemapValClamped(rawBotHP, 0.34, 0.12, 0.78, 0.94)
            if nDesire < critLowLaneRet then
                nDesire = critLowLaneRet
            end
        end

        -- Already safely behind our allied T1 with zero visible enemies & active/available REAL lane sustain ->
        -- stay in lane behind tower to Salve/Tango and soak XP instead of locking RETREAT all the way to Fountain!
        -- Never trap a 25% HP Mid laner with an EMPTY bottle (0 charges) under tower against a Lv6 nuker!
        if bot:HasModifier('modifier_tower_aura_bonus')
            and #nEnemyHeroes == 0
            and not bot:WasRecentlyDamagedByAnyHero(2.5)
            and rawBotHP >= 0.34
            and hasActiveOrReadyHeal
        then
            nDesire = math.min(nDesire, 0.50)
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

    -- Stand-and-fight grouped teamfight, base/Ancient defense, and T2/HG siege commitment:
    -- Prevents 45%-65% HP heroes from turning their backs mid-5v5, while NEVER suppressing retreat when outnumbered!
    local defendingOwnBase = hTeamAncient ~= nil and GetUnitToUnitDistance(bot, hTeamAncient) < 4200
        and (J.Utils.CountEnemyHeroesOnHighGround(GetTeam()) > 0 or J.Utils.CountEnemyHeroesNear(hTeamAncient:GetLocation(), 3900) > 0)
    local bGroupedRealFight = (not bInLaning)
        and (#nAllyHeroes >= 3 or (bTeamFight and #nAllyHeroes >= 2))
        and (nEnemyNearbyCount <= nAllyNearbyCount)
        and (rawBotHP >= 0.34 or (rawBotHP >= 0.26 and (bot:IsMagicImmune() or bot:HasModifier('modifier_axe_berserkers_call_armor') or bot:HasModifier('modifier_aegis_reincarnation'))))
    if defendingOwnBase and J.GetNumOfAliveHeroes(false) >= 2 and rawBotHP >= 0.22 then
        nDesire = math.min(nDesire, 0.30)
    elseif bGroupedRealFight then
        nDesire = math.min(nDesire, 0.42)
    elseif J.Utils.IsTeamPushingSecondTierOrHighGround(bot)
        and rawBotHP >= 0.42 and #nAllyHeroes >= 3
        and nEnemyNearbyCount <= nAllyNearbyCount
    then
        nDesire = math.min(nDesire, 0.35)
    end

    -- C-07 ('落单看到人就直接走') & C-03 ('看到人多/大量TP支援第一时间马上转撤退'):
    -- Post-laning immediate peel guards that strictly outbid active PUSH(0.84*1.10=0.924 / 0.88*1.10=0.968)
    -- and ROAM(0.90) the instant superior enemy numbers, mass TPs, or lethal enemy tower fire appear!
    if not bInLaning and bot:IsAlive() and bot:DistanceFromFountain() > 1600 and not defendingOwnBase then
        local incomingEnemyTPs = Strat.CountIncomingEnemyTPsNear and Strat.CountIncomingEnemyTPsNear(botLocation, 2400) or 0
        -- Count live non-illusion allies and healthy (>=22% HP) visible enemies within 1800u daytime vision radius
        local localAllies1800, spottedEnemies1800 = 0, 0
        for _, u in pairs(GetUnitList(UNIT_LIST_ALL) or {}) do
            if J.IsValidHero(u) and not u:HasModifier('modifier_teleporting')
            and ((J.IsSuspiciousIllusion(u) and u:HasModifier('modifier_arc_warden_tempest_double')) or not J.IsSuspiciousIllusion(u))
            and not J.IsMeepoClone(u)
            and GetUnitToUnitDistance(bot, u) <= 1800 then
                if u:GetTeam() == GetTeam() then
                    localAllies1800 = localAllies1800 + 1
                elseif J.GetHP(u) >= 0.22 then
                    spottedEnemies1800 = spottedEnemies1800 + 1
                end
            end
        end
        local effLocalAllies = math.max(1, math.max(#nAllyHeroes, localAllies1800))
        local effSpottedEnemies = spottedEnemies1800 + incomingEnemyTPs
        local underOwnTowerAura = bot:HasModifier('modifier_tower_aura_bonus')

        -- 1) Immediate outnumbered-sighting & mass-TP peel:
        --    Outside own tower aura: ANY strict local outnumber (1v2, 2v3, 3v4, 2v4 TP ambush) -> peel IMMEDIATELY!
        --    Exception: do NOT abandon >=2 committed fighting allies (BOT_MODE_ATTACK <=1000u) at >=55% HP when only
        --    down by 1 (e.g. 3v4 where 4th enemy is 1750u away, no mass TPs, not pushing), which caused 0-dmg abandons!
        --    Under own T1/T2 tower aura (C-05 wave-clear defense): peel when >=+2 down or mass TP.
        if effSpottedEnemies > effLocalAllies and (spottedEnemies1800 >= 1 or incomingEnemyTPs >= 2) then
            local lfPeel = Strat.EvaluateLocalFight(bot, 1800)
            local committedAtkAllies = 0
            if rawBotHP >= 0.55 and incomingEnemyTPs < 2 and not J.IsPushing(bot) and effSpottedEnemies == effLocalAllies + 1
                and lfPeel ~= nil and not lfPeel.suicide and (lfPeel.ratio or 0) >= 0.75
            then
                for _, al in ipairs(bot:GetNearbyHeroes(1000, false, BOT_MODE_ATTACK) or {}) do
                    if al ~= bot and J.IsValidHero(al) then committedAtkAllies = committedAtkAllies + 1 end
                end
            end
            local shouldPeelNow = false
            if incomingEnemyTPs >= 2 then
                shouldPeelNow = true
            elseif committedAtkAllies >= 2 then
                shouldPeelNow = false
            elseif underOwnTowerAura then
                shouldPeelNow = (effSpottedEnemies >= effLocalAllies + 2)
            elseif effLocalAllies <= 3 then
                shouldPeelNow = true
            else
                shouldPeelNow = (lfPeel == nil or lfPeel.suicide or (lfPeel.ratio or 0) < 1.15)
            end
            if shouldPeelNow then
                local peelDes = (J.IsPushing(bot) or incomingEnemyTPs >= 2 or effSpottedEnemies >= effLocalAllies + 2 or (lfPeel ~= nil and lfPeel.suicide)) and 0.97 or 0.96
                nDesire = math.max(nDesire, peelDes)
            end
        end

        -- 2) Solo hero (0 other allies within 1600u) spotting any healthy enemy hero within 1250u outside own tower aura -> leave immediately!
        if #nAllyHeroes <= 1 and #nEnemyHeroes >= 1 and not underOwnTowerAura then
            local spottedHealthyClose = false
            for _, en in ipairs(nEnemyHeroes) do
                if J.IsValidHero(en) and not J.IsSuspiciousIllusion(en)
                and GetUnitToUnitDistance(bot, en) <= 1250
                and J.GetHP(en) >= 0.35 then
                    spottedHealthyClose = true
                    break
                end
            end
            if spottedHealthyClose then
                local czHere = Strat.GetLocationControlInfo and Strat.GetLocationControlInfo(botLocation) or nil
                local farFromOwnAnc = hTeamAncient == nil or GetUnitToUnitDistance(bot, hTeamAncient) > 3800
                if (czHere and czHere.isEnemySide) or farFromOwnAnc or #nEnemyHeroes >= 2 then
                    nDesire = math.max(nDesire, J.IsPushing(bot) and 0.95 or 0.85)
                end
            end
        end

        -- 3) Low-HP (<35% HP) taking untankable enemy tower fire OR enemy tower popping Glyph while inside range (<=820u):
        --    Peel cleanly via RETREAT (never eat invulnerable Glyph multishot or stay to defend a disposable banner!),
        --    EXCEPT when actively winning/even in a hero clash (#nEnemyHeroes>=1 and #nAllyHeroes>=#nEnemyHeroes and HP>=50%)
        --    so healthy squads finish kills instead of turning their backs for 4000 free enemy damage!
        if not state.bHardStay then
            local hasKillableCloseEnemy = false
            for _, en in ipairs(nEnemyHeroes) do
                if J.IsValidHero(en) and not J.IsSuspiciousIllusion(en)
                and GetUnitToUnitDistance(bot, en) <= 650 and J.GetHP(en) < 0.22 then
                    hasKillableCloseEnemy = true
                    break
                end
            end
            local inAdvantagedHeroFight = (#nEnemyHeroes >= 1 and effLocalAllies >= effSpottedEnemies and rawBotHP >= 0.50)
            for _, tw in pairs(nEnemyTowers or {}) do
                if J.IsValidBuilding(tw) then
                    local twDist = GetUnitToUnitDistance(bot, tw)
                    if twDist <= 820 and tw:HasModifier('modifier_fountain_glyph')
                    and not hasKillableCloseEnemy and not inAdvantagedHeroFight then
                        if nDesire < 0.96 then
                            nDesire = 0.96
                            state.bGlyphStepBack = true
                        end
                        break
                    end
                    if twDist <= 850
                    and ((rawBotHP <= 0.40 and tw:GetAttackTarget() == bot) or (twDist <= 780 and rawBotHP < 0.30))
                    and not Strat.CanTankTowerDamage(bot, tw) then
                        nDesire = math.max(nDesire, 0.97)
                        break
                    end
                end
            end
        end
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
            local rawBotHP = state.rawBotHP or J.GetHP(bot)
            local atkAlliesCnt = 0
            if rawBotHP >= 0.42 then
                local atkAllies = bot:GetNearbyHeroes(1200, false, BOT_MODE_ATTACK) or {}
                for i = 1, #atkAllies do
                    if atkAllies[i] ~= bot then atkAlliesCnt = atkAlliesCnt + 1 end
                end
            end
            if atkAlliesCnt >= 2 and res < 0.94 then
                state.fRetreatHoldUntil = -90
                state.fRetreatHoldDesire = 0
            elseif state.bGlyphStepBack then
                -- Glyph step-back only clears 820u tower range (0.25s hold), never splitting a 5-man team for 1.8s!
                state.fRetreatHoldUntil = now + 0.25
                state.fRetreatHoldDesire = 0.86
            elseif res >= 0.94 then
                state.fRetreatHoldUntil = now + 1.80
                state.fRetreatHoldDesire = math.min(res, 0.96)
            elseif res >= 0.65 then
                state.fRetreatHoldUntil = now + 0.45
                state.fRetreatHoldDesire = math.min(res, 0.76)
            elseif bot:GetActiveMode() == BOT_MODE_RETREAT and now < state.fRetreatHoldUntil then
                res = math.max(res, state.fRetreatHoldDesire * 0.96)
            end
        end
    else
        state.fRetreatHoldUntil = -90
        state.fRetreatHoldDesire = 0
    end
    -- During 1st Tormentor hard lock, don't let low-mana / stash-item retreat hijack healthy bots,
    -- but NEVER suppress genuine danger retreat when enemy heroes are right next to us attacking!
    if Strat.GetTormentorLockLevel() == "hard"
    and J.GetHP(bot) >= 0.45
    and not bot:HasModifier('modifier_fountain_aura_buff')
    and not bot:WasRecentlyDamagedByAnyHero(3.0)
    and #(bot:GetNearbyHeroes(1300, true, BOT_MODE_NONE) or {}) == 0
    and res > 0.85 then
        res = 0.85
    end
    -- J.Utils.SetCachedVars(cacheKey, res)
    return res
end

return M
