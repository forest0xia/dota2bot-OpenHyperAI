local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local M = {}

function M.Register(ConsiderSpellUsage, state)
    -- Forest Troll High Priest Heal (7.42 active unit-target)
    ConsiderSpellUsage['forest_troll_high_priest_heal'] = function (hMinionUnit, ability)
        local nAllyHeroes = state.nAllyHeroes
        local nCastRange = ability:GetCastRange()
        local bestTarget = nil
        local lowestHP = 0.85

        for _, allyHero in pairs(nAllyHeroes) do
            if J.IsValidHero(allyHero)
            and not allyHero:IsIllusion()
            and J.IsInRange(hMinionUnit, allyHero, nCastRange + 150)
            then
                local hp = J.GetHP(allyHero)
                if hp < lowestHP then
                    lowestHP = hp
                    bestTarget = allyHero
                end
            end
        end

        if bestTarget ~= nil then
            return BOT_ACTION_DESIRE_HIGH, bestTarget, 'unit'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Vex
    ConsiderSpellUsage['fel_beast_haunt'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()

        if J.IsGoingOnSomeone(bot)
        and J.IsInRange(bot, hMinionUnit, 1600)
        then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.CanCastOnTargetAdvanced(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            and not botTarget:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        if J.IsRetreating(bot)
        and J.IsInRange(bot, hMinionUnit, 1600)
        then
            for _, enemyHero in pairs(nEnemyHeroes)
            do
                if  J.IsValidHero(enemyHero)
                and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and J.IsChasingTarget(enemyHero, bot)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                and not enemyHero:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
                end
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Take Off
    ConsiderSpellUsage['harpy_scout_take_off'] = function (hMinionUnit, ability)
        if J.IsStuck(hMinionUnit)
        then
            if ability:GetToggleState() == false
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
            else
                return BOT_ACTION_DESIRE_NONE, nil, 'none'
            end
        end

        if ability:GetToggleState() == true
        then
            return BOT_ACTION_DESIRE_HIGH, nil, 'none'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Chain Lightning
    ConsiderSpellUsage['harpy_storm_chain_lightning'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()
        local nDamage = ability:GetSpecialValueInt('initial_damage')
        local nJumpDist = ability:GetSpecialValueInt('jump_range')

        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if  J.IsValidHero(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end

        if J.IsGoingOnSomeone(bot)
        and J.IsInRange(bot, hMinionUnit, 1600)
        then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.CanCastOnTargetAdvanced(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        if J.IsRetreating(bot)
        and J.IsInRange(bot, hMinionUnit, 1600)
        then
            for _, enemyHero in pairs(nEnemyHeroes)
            do
                if  J.IsValidHero(enemyHero)
                and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and J.IsChasingTarget(enemyHero, bot)
                and not J.IsDisabled(enemyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
                end
            end
        end

        if J.IsFarming(bot)
        and J.IsInRange(bot, hMinionUnit, 1600)
        then
            local nCreeps = bot:GetNearbyCreeps(1600, true)
            if  nCreeps ~= nil
            and ((#nCreeps >= 3)
                or (#nCreeps >= 2 and nCreeps[1]:IsAncientCreep()))
            and J.IsAttacking(bot)
            then
                for _, creep in pairs(nCreeps)
                do
                    if  J.IsValid(creep)
                    and J.CanBeAttacked(creep)
                    then
                        local nCreepCountAround = J.GetNearbyAroundLocationUnitCount(true, false, nJumpDist, creep:GetLocation())
                        if nCreepCountAround >= 2
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep, 'unit'
                        end
                    end
                end
            end
        end

        if J.IsDoingRoshan(bot)
        then
            -- Remove Spell Block
            if  J.IsRoshan(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and J.IsAttacking(bot)
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        if J.IsDoingTormentor(bot)
        then
            if  J.IsTormentor(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and J.IsAttacking(bot)
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Mana Burn
    ConsiderSpellUsage['satyr_soulstealer_mana_burn'] = function (hMinionUnit, ability)
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange + 300)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.GetMP(enemyHero) > 0.5
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Purge
    ConsiderSpellUsage['satyr_trickster_purge'] = function (hMinionUnit, ability)
        local nAllyHeroes = state.nAllyHeroes
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()

        for _, ally in pairs(nAllyHeroes) do
            if J.IsValidHero(ally)
            and J.IsInRange(hMinionUnit, ally, nCastRange + 300)
            and not ally:IsIllusion()
            and J.IsDisabled(ally)
            then
                return BOT_ACTION_DESIRE_HIGH, ally, 'unit'
            end
        end

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange + 300)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            then
                if enemyHero:HasModifier('modifier_flask_healing')
                or enemyHero:HasModifier('modifier_clarity_potion')
                or enemyHero:HasModifier('modifier_item_pavise_shield')
                or enemyHero:HasModifier('modifier_item_solar_crest_armor_addition')
                or enemyHero:HasModifier('modifier_disperser_movespeed_buff')
                -- more
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
                end
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Shockwave
    ConsiderSpellUsage['satyr_hellcaller_shockwave'] = function (hMinionUnit, ability)
        local bot = state.bot
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()
        local nCastPoint = ability:GetCastPoint()
        local nSpeed = ability:GetSpecialValueInt('speed')
        local nDamage = ability:GetSpecialValueInt('#AbilityDamage')

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local eta = (GetUnitToUnitDistance(hMinionUnit, enemyHero) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(hMinionUnit, eta), 'point'
            end
        end

        if J.IsGoingOnSomeone(bot) and J.IsInRange(bot, hMinionUnit, 1300) then
            local nLocationAoE = hMinionUnit:FindAoELocation(true, true, hMinionUnit:GetLocation(), nCastRange, 200, nCastPoint, 0)
            local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, 200)
            if #nInRangeEnemy >= 1 then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end
end

return M
