local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local M = {}

function M.Register(ConsiderSpellUsage, state)
    -- Slam
    ConsiderSpellUsage['big_thunder_lizard_slam'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nAllyHeroes = state.nAllyHeroes
        local nEnemyHeroes = state.nEnemyHeroes
        local nRadius = ability:GetSpecialValueInt('radius')

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nRadius)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeEnemy = J.GetEnemiesNearLoc(hMinionUnit:GetLocation(), nRadius)
                if #nInRangeEnemy >= 1 then
                    return BOT_ACTION_DESIRE_HIGH, nil, 'none'
                end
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

    -- Frenzy
    ConsiderSpellUsage['big_thunder_lizard_frenzy'] = function (hMinionUnit, ability)
        local nAllyHeroes = state.nAllyHeroes
        local nCastRange = ability:GetCastRange()

        local target = nil
        local targetDamage = 0

        for _, allyHero in pairs(nAllyHeroes) do
            if J.IsValidHero(allyHero)
            and not allyHero:IsIllusion()
            and J.IsInRange(hMinionUnit, allyHero, nCastRange)
            then
                if J.IsGoingOnSomeone(allyHero)
                or (J.IsDoingRoshan(allyHero) and J.IsRoshan(allyHero:GetAttackTarget()) and J.IsAttacking(allyHero) and J.GetHP(allyHero:GetAttackTarget()) > 0.4)
                or (J.IsDoingTormentor(allyHero) and J.IsTormentor(allyHero:GetAttackTarget()) and J.IsAttacking(allyHero) and J.GetHP(allyHero:GetAttackTarget()) > 0.4)
                then
                    local allyHeroDamage = allyHero:GetAttackDamage() * allyHero:GetAttackSpeed()
                    if allyHeroDamage > targetDamage then
                        target = allyHero
                        targetDamage = allyHeroDamage
                    end
                end
            end
        end

        if target ~= nil then
            return BOT_ACTION_DESIRE_HIGH, target, 'unit'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Incendiary Bomb
    ConsiderSpellUsage['ice_shaman_incendiary_bomb'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nCastRange = ability:GetCastRange()

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.CanCastOnTargetAdvanced(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and J.GetHP(botTarget) > 0.4
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        if J.IsPushing(bot) then
            if J.IsValidBuilding(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, 700)
            and J.GetHP(botTarget) > 0.35
            and J.CanBeAttacked(botTarget) then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Fireball
    ConsiderSpellUsage['black_dragon_fireball'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nCastRange = ability:GetCastRange()
        local nRadius = ability:GetSpecialValueInt('radius')

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nLocationAoE = hMinionUnit:FindAoELocation(true, true, botTarget:GetLocation(), 0, nRadius, 0, 0)
                if nLocationAoE.count >= 1 then
                    return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point'
                end
            end
        end

        local nLocationAoE = hMinionUnit:FindAoELocation(true, true, hMinionUnit:GetLocation(), nCastRange, nRadius, 0, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
        if #nInRangeEnemy >= 2 then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Seed Shot
    ConsiderSpellUsage['warpine_raider_seed_shot'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nAllyHeroes = state.nAllyHeroes
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()
        local nDamage = ability:GetSpecialValueInt('damage')
        local nBounceRange = ability:GetSpecialValueInt('bounce_range')

        for _, enemyHero in pairs(nEnemyHeroes) do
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

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.CanCastOnTargetAdvanced(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and J.IsChasingTarget(bot, botTarget)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nLocationAoE = hMinionUnit:FindAoELocation(true, true, botTarget:GetLocation(), 0, nBounceRange, 0, 0)
                if nLocationAoE.count >= 2 then
                    return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
                end

                nLocationAoE = hMinionUnit:FindAoELocation(true, false, botTarget:GetLocation(), 0, nBounceRange, 0, 0)
                if nLocationAoE.count >= 2 then
                    return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
                end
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

    -- Kobold Tunneler: Pilfer Weapons / kobold_disarm (7.42: POINT linear Break, range 500)
    ConsiderSpellUsage['kobold_disarm'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()
        if nCastRange <= 0 then nCastRange = 500 end

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not J.IsSuspiciousIllusion(botTarget)
            and not botTarget:HasModifier('modifier_break')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'point'
            end
        end

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'point'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Radigull: Eggstremism (7.42: POINT | UNIT_TARGET, range 400)
    ConsiderSpellUsage['radigull_eggstremism'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()
        if nCastRange <= 0 then nCastRange = 400 end

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nCastRange)
            and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'point'
            end
        end

        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'point'
            end
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Eimermole Foreman: Miner's Slam (7.42: POINT | CAN_SELF_CAST, radius 300)
    ConsiderSpellUsage['eimermole_miners_slam'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nRadius = ability:GetSpecialValueInt('radius')
        if nRadius <= 0 then nRadius = 300 end

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nRadius)
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'point'
            end
        end

        local nInRangeEnemy = J.GetEnemiesNearLoc(hMinionUnit:GetLocation(), nRadius)
        if #nInRangeEnemy >= 1 then
            return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetLocation(), 'point'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    -- Ancient Ogre Seal: Ogre Seal Flop (7.42: NO_TARGET, leap 400, radius 275)
    ConsiderSpellUsage['ogre_seal_flop'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nLeapDist = ability:GetSpecialValueInt('leap_distance')
        if nLeapDist <= 0 then nLeapDist = 400 end
        local nRadius = ability:GetSpecialValueInt('radius')
        if nRadius <= 0 then nRadius = 275 end

        if J.IsGoingOnSomeone(bot) then
            if  J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(hMinionUnit, botTarget, nLeapDist + nRadius)
            and hMinionUnit:IsFacingLocation(botTarget:GetLocation(), 35)
            then
                return BOT_ACTION_DESIRE_HIGH, nil, 'none'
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
