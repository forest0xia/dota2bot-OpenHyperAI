local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local M = {}

function M.Register(ConsiderSpellUsage, state)
    -- Tornado
    ConsiderSpellUsage['enraged_wildkin_tornado'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nCastRange = ability:GetCastRange()

        if J.IsGoingOnSomeone(bot) then
            if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not J.IsChasingTarget(bot, botTarget)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'point'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Hurricane
    ConsiderSpellUsage['enraged_wildkin_hurricane'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nCastRange = ability:GetCastRange()

        if J.IsGoingOnSomeone(bot) then
            if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not J.IsChasingTarget(bot, botTarget)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Thunder Clap
    ConsiderSpellUsage['polar_furbolg_ursa_warrior_thunder_clap'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nAllyHeroes = state.nAllyHeroes
        local nEnemyHeroes = state.nEnemyHeroes
        local nRadius = ability:GetSpecialValueInt('radius')

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nRadius)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanKillTarget(enemyHero, nRadius, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end

        if J.IsGoingOnSomeone(bot) then
            if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nRadius)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end

        if J.IsRetreating(bot) and not J.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
            for _, enemy in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemy)
                and J.CanCastOnNonMagicImmune(enemy)
                and J.IsChasingTarget(enemy, bot)
                and J.IsInRange(hMinionUnit, enemy, nRadius)
                and not J.IsDisabled(enemy)
                then
                    return BOT_ACTION_DESIRE_HIGH, nil, 'none'
                end
            end
        end

        for _, allyHero in pairs(nAllyHeroes) do
            if J.IsValidHero(allyHero)
            and J.IsRetreating(allyHero)
            and not allyHero:IsIllusion()
            then
                local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
                if  J.IsValidHero(nAllyInRangeEnemy[1])
                and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
                and J.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nRadius)
                and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
                and not J.IsDisabled(nAllyInRangeEnemy[1])
                then
                    return BOT_ACTION_DESIRE_HIGH, nil, 'none'
                end
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    ConsiderSpellUsage['ogre_bruiser_ogre_smash'] = function (hMinionUnit, ability)
        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    ConsiderSpellUsage['ogre_magi_frost_armor'] = function (hMinionUnit, ability)
        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Ensnare
    ConsiderSpellUsage['dark_troll_warlord_ensnare'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nAllyHeroes = state.nAllyHeroes
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end

        if J.IsGoingOnSomeone(bot) then
            if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.CanCastOnTargetAdvanced(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not J.IsDisabled(botTarget)
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        if J.IsRetreating(bot) and not J.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
            for _, enemy in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemy)
                and J.CanCastOnNonMagicImmune(enemy)
                and J.CanCastOnTargetAdvanced(enemy)
                and J.IsChasingTarget(enemy, bot)
                and J.IsInRange(hMinionUnit, enemy, nCastRange)
                and not J.IsDisabled(enemy)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemy, 'unit'
                end
            end
        end

        for _, allyHero in pairs(nAllyHeroes) do
            if J.IsValidHero(allyHero)
            and J.IsRetreating(allyHero)
            and not allyHero:IsIllusion()
            then
                local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
                if  J.IsValidHero(nAllyInRangeEnemy[1])
                and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
                and J.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
                and J.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nCastRange)
                and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
                and not J.IsDisabled(nAllyInRangeEnemy[1])
                then
                    return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1], 'unit'
                end
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Raise Dead
    ConsiderSpellUsage['dark_troll_warlord_raise_dead'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget

        if J.IsGoingOnSomeone(bot) then
            if J.IsValidTarget(botTarget)
            and J.CanBeAttacked(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, 700)
            and not J.IsSuspiciousIllusion(botTarget)
            and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end

        if J.IsPushing(bot) then
            if J.IsValidBuilding(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, 700)
            and J.CanBeAttacked(botTarget) then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end

        if J.IsDoingTormentor(bot) then
            if J.IsTormentor(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, 800)
            and J.IsAttacking(bot)
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Hurl Boulder
    ConsiderSpellUsage['mud_golem_hurl_boulder'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nAllyHeroes = state.nAllyHeroes
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.CanCastOnTargetAdvanced(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and J.IsChasingTarget(bot, botTarget)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        if J.IsRetreating(bot) and not J.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
            for _, enemy in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemy)
                and J.CanCastOnNonMagicImmune(enemy)
                and J.CanCastOnTargetAdvanced(enemy)
                and J.IsChasingTarget(enemy, bot)
                and J.IsInRange(hMinionUnit, enemy, nCastRange)
                and not J.IsDisabled(enemy)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemy, 'unit'
                end
            end
        end

        for _, allyHero in pairs(nAllyHeroes) do
            if J.IsValidHero(allyHero)
            and J.IsRetreating(allyHero)
            and not allyHero:IsIllusion()
            then
                local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
                if  J.IsValidHero(nAllyInRangeEnemy[1])
                and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
                and J.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
                and J.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nCastRange)
                and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
                and not J.IsDisabled(nAllyInRangeEnemy[1])
                then
                    return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1], 'unit'
                end
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Mud Golem: Hurl Big Boulder (7.42: POINT | AOE, range 800)
    ConsiderSpellUsage['mud_golem_hurl_big_boulder'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()
        local nRadius = ability:GetSpecialValueInt('impact_radius')
        if nRadius <= 0 then nRadius = 175 end

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and not J.IsSuspiciousIllusion(enemyHero)
            and (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'point'
            end
        end

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not J.IsSuspiciousIllusion(botTarget)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nLocationAoE = hMinionUnit:FindAoELocation(true, true, botTarget:GetLocation(), 0, nRadius, 0, 0)
                if nLocationAoE.count >= 1 then
                    return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point'
                end
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'point'
            end
        end

        if J.IsRetreating(bot) and not J.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
            for _, enemy in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemy)
                and J.IsChasingTarget(enemy, bot)
                and J.IsInRange(hMinionUnit, enemy, nCastRange)
                and not J.IsDisabled(enemy)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation(), 'point'
                end
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- War Stomp
    ConsiderSpellUsage['centaur_khan_war_stomp'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nAllyHeroes = state.nAllyHeroes
        local nEnemyHeroes = state.nEnemyHeroes
        local nRadius = ability:GetSpecialValueInt('radius')

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nRadius)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            end
        end

        if J.IsRetreating(bot) and not J.IsRealInvisible(bot) and bot:WasRecentlyDamagedByAnyHero(3.0) then
            for _, enemy in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemy)
                and J.CanCastOnNonMagicImmune(enemy)
                and J.IsChasingTarget(enemy, bot)
                and J.IsInRange(hMinionUnit, enemy, nRadius)
                and not J.IsDisabled(enemy)
                then
                    return BOT_ACTION_DESIRE_HIGH, nil, 'none'
                end
            end
        end

        for _, allyHero in pairs(nAllyHeroes) do
            if J.IsValidHero(allyHero)
            and J.IsRetreating(allyHero)
            and not J.IsRealInvisible(allyHero)
            and not allyHero:IsIllusion()
            then
                local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
                if  J.IsValidHero(nAllyInRangeEnemy[1])
                and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
                and J.IsInRange(hMinionUnit, nAllyInRangeEnemy[1], nRadius)
                and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
                and not J.IsDisabled(nAllyInRangeEnemy[1])
                then
                    return BOT_ACTION_DESIRE_HIGH, nil, 'none'
                end
            end
        end

        local nInRangeEnemy = J.GetEnemiesNearLoc(hMinionUnit:GetLocation(), nRadius)
        if #nInRangeEnemy >= 2 then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Intimidate
    ConsiderSpellUsage['giant_wolf_intimidate'] = function (hMinionUnit, ability)
        local bot = state.bot
        local nEnemyHeroes = state.nEnemyHeroes
        local nRadius = ability:GetSpecialValueInt('radius')

        if J.IsGoingOnSomeone(bot) then
            for _, enemyHero in pairs(nEnemyHeroes) do
                if  J.IsValidHero(enemyHero)
                and J.IsInRange(hMinionUnit, enemyHero, nRadius)
                and J.CanBeAttacked(enemyHero)
                and not J.IsChasingTarget(bot, enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    return BOT_ACTION_DESIRE_HIGH, nil, 'none'
                end
            end
        end

        local nInRangeEnemy = J.GetEnemiesNearLoc(hMinionUnit:GetLocation(), nRadius)
        if #nInRangeEnemy >= 2 then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end
end

return M
