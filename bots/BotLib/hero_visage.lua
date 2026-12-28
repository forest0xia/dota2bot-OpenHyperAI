local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local isSupportRole = (sRole == 'pos_4' or sRole == 'pos_5')

local tTalentTreeList = {
						{--pos1,2,3 (Core: preserve 7.42 polarity, avoid Familiar talents)
							['t25'] = {0, 10}, -- [7] -2s Gravekeeper's Cloak Recovery Time
							['t20'] = {0, 10}, -- [5] +30 Soul Assumption Damage Per Charge
							['t15'] = {10, 0}, -- [4] Soul Assumption Hits 3 Targets
							['t10'] = {0, 10}, -- [1] -1s Soul Assumption Cooldown
						},
						{--pos4,5 (Support: preserve 7.42 polarity, avoid Familiar talents)
							['t25'] = {0, 10}, -- [7] -2s Gravekeeper's Cloak Recovery Time
							['t20'] = {0, 10}, -- [5] +30 Soul Assumption Damage Per Charge
							['t15'] = {10, 0}, -- [4] Soul Assumption Hits 3 Targets
							['t10'] = {0, 10}, -- [1] -1s Soul Assumption Cooldown
						},
}

local tAllAbilityBuildList = {
						{1,2,1,3,1,2,1,2,2,3,3,3,6,6,6},--pos1,2,3 (Core: max Grave Chill -> Soul Assumption -> Cloak; defer uncastable Familiars)
						{2,1,2,3,2,3,2,3,3,1,1,1,6,6,6},--pos4,5 (Support: max Soul Assumption -> Cloak -> Grave Chill; defer uncastable Familiars)
}

local nAbilityBuildList = isSupportRole and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( isSupportRole and tTalentTreeList[2] or tTalentTreeList[1] )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_circlet",
    "item_gauntlets",
    "item_bracer",
    "item_magic_wand",

    "item_power_treads",
    "item_witch_blade",
    "item_dragon_lance",
    "item_orchid",
    "item_hurricane_pike",
    "item_devastator",
    "item_bloodthorn",
    "item_black_king_bar",
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_sheepstick",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_circlet",
    "item_gauntlets",

    "item_bottle",
    "item_magic_wand",
    "item_bracer",
    "item_power_treads",
    "item_witch_blade",
    "item_rod_of_atos",
    "item_orchid",
    "item_gungir",
    "item_devastator",
    "item_bloodthorn",
    "item_black_king_bar",
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_sheepstick",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_circlet",
    "item_gauntlets",
    "item_bracer",
    "item_magic_wand",

    "item_power_treads",
    "item_rod_of_atos",
    "item_orchid",
    "item_gungir",
    "item_bloodthorn",
    "item_shivas_guard",
    "item_black_king_bar",
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_sheepstick",
}

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_enchanted_mango",
    "item_magic_wand",

    "item_arcane_boots",
    "item_mekansm",
    "item_glimmer_cape",
    "item_guardian_greaves",
    "item_rod_of_atos",
    "item_gungir",
    "item_shivas_guard",
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_sheepstick",
    "item_moon_shard",
    "item_octarine_core",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_enchanted_mango",
    "item_magic_wand",

    "item_tranquil_boots",
    "item_ancient_janggo",
    "item_glimmer_cape",
    "item_boots_of_bearing",
    "item_pipe",
    "item_rod_of_atos",
    "item_gungir",
    "item_shivas_guard",
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_sheepstick",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_dragon_lance",
    "item_bracer",

    "item_rod_of_atos",
    "item_bracer",

    "item_orchid",
    "item_bottle",

    "item_orchid",
    "item_magic_wand",

    "item_gungir",
    "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

local GraveChill        = bot:GetAbilityByName('visage_grave_chill')
local SoulAssumption    = bot:GetAbilityByName('visage_soul_assumption')
local GravekeepersCloak = bot:GetAbilityByName('visage_gravekeepers_cloak')
local SilentAsTheGrave  = bot:GetAbilityByName('visage_silent_as_the_grave')

local GraveChillDesire, GraveChillTarget
local SoulAssumptionDesire, SoulAssumptionTarget
local GravekeepersCloakDesire
local SilentAsTheGraveDesire

local botTarget

local function IsValidSoulAssumptionHero(enemyHero)
    return J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
end

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	GraveChill = bot:GetAbilityByName('visage_grave_chill')
	SoulAssumption = bot:GetAbilityByName('visage_soul_assumption')
	GravekeepersCloak = bot:GetAbilityByName('visage_gravekeepers_cloak')
	SilentAsTheGrave = bot:GetAbilityByName('visage_silent_as_the_grave')

    botTarget = J.GetProperTarget(bot)

    GraveChillDesire, GraveChillTarget = X.ConsiderGraveChill()
    if GraveChillDesire > 0
    then
        bot:Action_UseAbilityOnEntity(GraveChill, GraveChillTarget)
        return
    end

    SoulAssumptionDesire, SoulAssumptionTarget = X.ConsiderSoulAssumption()
    if SoulAssumptionDesire > 0
    then
        bot:Action_UseAbilityOnEntity(SoulAssumption, SoulAssumptionTarget)
        return
    end

    GravekeepersCloakDesire = X.ConsiderGravekeepersCloak()
    if GravekeepersCloakDesire > 0
    then
        bot:Action_UseAbility(GravekeepersCloak)
        return
    end

    SilentAsTheGraveDesire = X.ConsiderSilentAsTheGrave()
    if SilentAsTheGraveDesire > 0
    then
        bot:Action_UseAbility(SilentAsTheGrave)
        return
    end

    -- Disabled: visage_summon_familiars dynamically sets ALT_CASTABLE in Patch 7.42,
    -- causing Action_UseAbility to emit CAST_TOGGLE_ALT and spawn 0 Familiars
    -- (see docs/DOTA2_BOT_API_INTERNALS.md §4).
end

function X.ConsiderGraveChill()
    if not J.CanCastAbility(GraveChill)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, GraveChill:GetCastRange())

    if J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot)
    then
        local target = nil
        local atkSpd = -1
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidTarget(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                local currAtkSpd = enemyHero:GetAttackSpeed()
                if currAtkSpd > atkSpd
                then
                    atkSpd = currAtkSpd
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
    end

    if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
        local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
        local nNearEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                if #nNearEnemies > #nInRangeAlly
                or bot:WasRecentlyDamagedByAnyHero(1.5)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

    -- Ally-peel: slow enemy heroes chasing or attacking a low-HP nearby ally (prioritize allied cores)
    local nPeelAllies = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
    local nPeelEnemies = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    if nPeelAllies ~= nil and nPeelEnemies ~= nil
    then
        local peelTarget = nil
        local peelScore = -1
        for _, ally in pairs(nPeelAllies)
        do
            if J.IsValidHero(ally)
            and ally ~= bot
            and not ally:IsIllusion()
            and (J.GetHP(ally) < 0.50 or (J.IsRetreating(ally) and J.GetHP(ally) < 0.65))
            then
                local coreBonus = J.IsCore(ally) and 100 or 0
                for _, enemyHero in pairs(nPeelEnemies)
                do
                    if J.IsValidTarget(enemyHero)
                    and J.IsValidHero(enemyHero)
                    and J.CanCastOnNonMagicImmune(enemyHero)
                    and J.CanCastOnTargetAdvanced(enemyHero)
                    and not J.IsSuspiciousIllusion(enemyHero)
                    and not J.IsDisabled(enemyHero)
                    and (J.IsChasingTarget(enemyHero, ally)
                        or enemyHero:GetAttackTarget() == ally
                        or (J.IsInRange(enemyHero, ally, 550) and ally:WasRecentlyDamagedByHero(enemyHero, 2.0)))
                    then
                        local score = coreBonus + enemyHero:GetAttackSpeed()
                        if score > peelScore
                        then
                            peelScore = score
                            peelTarget = enemyHero
                        end
                    end
                end
            end
        end

        if peelTarget ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, peelTarget
        end
    end

    if J.IsLaning(bot) and J.GetMP(bot) > 0.45
    then
        local target = nil
        local atkSpd = -1
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidTarget(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                local currAtkSpd = enemyHero:GetAttackSpeed()
                if currAtkSpd > atkSpd
                then
                    atkSpd = currAtkSpd
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
    end

    if (J.IsFarming(bot) or J.IsPushing(bot) or J.IsDefending(bot))
    and J.GetMP(bot) > 0.40
    and J.IsAttacking(bot)
    then
        local nCreeps = bot:GetNearbyCreeps(nCastRange, true)
        if nCreeps ~= nil
        then
            local target = nil
            local maxHP = 0
            for _, creep in pairs(nCreeps)
            do
                if J.IsValid(creep)
                and J.CanCastOnNonMagicImmune(creep)
                then
                    local currHP = creep:GetHealth()
                    if currHP > maxHP
                    then
                        maxHP = currHP
                        target = creep
                    end
                end
            end

            if target ~= nil
            then
                return BOT_ACTION_DESIRE_HIGH, target
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderSoulAssumption()
    if not J.CanCastAbility(SoulAssumption)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local Stacks = 0
    for i = 0, bot:NumModifiers() - 1
    do
        if bot:GetModifierName(i) == 'modifier_visage_soul_assumption'
        then
            Stacks = bot:GetModifierStackCount(i)
            break
        end
    end

    local nCastRange = J.GetProperCastRange(false, bot, SoulAssumption:GetCastRange())
    local nStackLimit = SoulAssumption:GetSpecialValueInt('stack_limit')
    if nStackLimit == nil or nStackLimit <= 0
    then
        nStackLimit = 3
    end
    local nBaseDamage = SoulAssumption:GetSpecialValueInt('soul_base_damage') or 0
    local nChargeDamage = SoulAssumption:GetSpecialValueInt('soul_charge_damage') or 0
    local nTotalDamage = nBaseDamage + (Stacks * nChargeDamage)
    local nCombatStacks = math.max(3, nStackLimit - 1)
    local nLaneStacks = math.max(2, nStackLimit - 1)

    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if IsValidSoulAssumptionHero(enemyHero)
        and J.CanKillTarget(enemyHero, nTotalDamage, DAMAGE_TYPE_MAGICAL)
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    if J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot)
    then
        local target = nil
        local hp = 20000
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if IsValidSoulAssumptionHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and (Stacks >= nCombatStacks
                or (Stacks >= 2 and (nStackLimit <= 3 or J.GetHP(enemyHero) < 0.35)))
            then
                local currHP = enemyHero:GetHealth()
                if currHP < hp
                then
                    hp = currHP
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
    end

    -- Ally-peel counter-burst: nuke enemy heroes diving a low-HP nearby ally
    local nPeelAllies = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
    if nPeelAllies ~= nil and nEnemyHeroes ~= nil
    then
        local peelTarget = nil
        local peelHP = 20000
        for _, ally in pairs(nPeelAllies)
        do
            if J.IsValidHero(ally)
            and ally ~= bot
            and not ally:IsIllusion()
            and (J.GetHP(ally) < 0.50 or (J.IsRetreating(ally) and J.GetHP(ally) < 0.65))
            then
                for _, enemyHero in pairs(nEnemyHeroes)
                do
                    if J.IsValidTarget(enemyHero)
                    and IsValidSoulAssumptionHero(enemyHero)
                    and J.IsInRange(bot, enemyHero, nCastRange)
                    and (Stacks >= nCombatStacks
                        or (Stacks >= 2 and (nStackLimit <= 3 or J.GetHP(enemyHero) < 0.35)))
                    and (J.IsChasingTarget(enemyHero, ally)
                        or enemyHero:GetAttackTarget() == ally
                        or (J.IsInRange(enemyHero, ally, 550) and ally:WasRecentlyDamagedByHero(enemyHero, 2.0)))
                    then
                        local currHP = enemyHero:GetHealth()
                        if currHP < peelHP
                        then
                            peelHP = currHP
                            peelTarget = enemyHero
                        end
                    end
                end
            end
        end

        if peelTarget ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, peelTarget
        end
    end

    if J.IsLaning(bot)
    and Stacks >= nLaneStacks
    and J.GetMP(bot) > 0.45
    then
        local target = nil
        local hp = 20000
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if IsValidSoulAssumptionHero(enemyHero)
            then
                local currHP = enemyHero:GetHealth()
                if currHP < hp
                then
                    hp = currHP
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
    end

    if J.IsRetreating(bot)
    and Stacks >= nCombatStacks
    and J.GetMP(bot) > 0.30
    then
        local target = nil
        local hp = 20000
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if IsValidSoulAssumptionHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            then
                local currHP = enemyHero:GetHealth()
                if currHP < hp
                then
                    hp = currHP
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        and (Stacks >= nCombatStacks
            or (Stacks >= 2 and (nStackLimit <= 3 or J.GetHP(botTarget) < 0.35)))
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        and (Stacks >= nCombatStacks
            or (Stacks >= 2 and (nStackLimit <= 3 or J.GetHP(botTarget) < 0.35)))
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderGravekeepersCloak()
    if not J.HasAghanimsShard(bot)
    or not J.CanCastAbility(GravekeepersCloak)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nBotHP = J.GetHP(bot)
    local bRecentlyDamaged = bot:WasRecentlyDamagedByAnyHero(2.0)
    local nNearEnemies = J.GetNearbyHeroes(bot, 800, true, BOT_MODE_NONE)
    local bEnemyThreat = bRecentlyDamaged or (nNearEnemies ~= nil and #nNearEnemies >= 1)

    if not bEnemyThreat
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsCore(bot)
    then
        local nAllies = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
        local nEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
        local bOutnumbered = nAllies ~= nil and nEnemies ~= nil and #nEnemies > #nAllies

        if nBotHP < 0.30
        or (nBotHP < 0.45 and (J.IsRetreating(bot) or bOutnumbered))
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    else
        if nBotHP < 0.45
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSummonFamiliars()
    -- Disabled: visage_summon_familiars dynamically sets ALT_CASTABLE in Patch 7.42,
    -- so Action_UseAbility emits CAST_TOGGLE_ALT and spawns 0 Familiars in Bot VM
    -- (see docs/DOTA2_BOT_API_INTERNALS.md §4).
    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSilentAsTheGrave()
    if not J.CanCastAbility(SilentAsTheGrave)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local roshanLoc = J.GetCurrentRoshanLocation()
    local tormentorLoc = J.GetTormentorLocation(GetTeam())

    if J.IsInTeamFight(bot, 1200)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)
        if #nInRangeEnemy >= 1
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 1200)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
        if bot:WasRecentlyDamagedByAnyHero(2.5) and #nInRangeEnemy >= 1
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
        local nNearEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                if #nNearEnemies > #nInRangeAlly
                or bot:WasRecentlyDamagedByAnyHero(2.5)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if GetUnitToLocationDistance(bot, roshanLoc) > 3200
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if GetUnitToLocationDistance(bot, tormentorLoc) > 3200
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

return X