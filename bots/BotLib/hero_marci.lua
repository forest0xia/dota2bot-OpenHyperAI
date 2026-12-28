local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
    {--pos1,2
        ['t25'] = {10, 0},
        ['t20'] = {10, 0},
        ['t15'] = {10, 0},
        ['t10'] = {0, 10},
    },
    {--pos3
        ['t25'] = {10, 0},
        ['t20'] = {10, 0},
        ['t15'] = {10, 0},
        ['t10'] = {0, 10},
    },
    {--pos4,5
        ['t25'] = {0, 10},
        ['t20'] = {0, 10},
        ['t15'] = {0, 10},
        ['t10'] = {10, 0},
    },
}

local tAllAbilityBuildList = {
    {1,3,2,2,2,6,2,3,3,3,1,6,1,1,6},--pos1,2
    {1,3,3,2,3,6,3,2,2,2,6,1,1,1,6},--pos3
    {1,2,1,3,1,6,1,2,2,2,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_1" or sRole == "pos_2"
then
    nAbilityBuildList   = tAllAbilityBuildList[1]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[1])
elseif sRole == "pos_4" or sRole == "pos_5"
then
    nAbilityBuildList   = tAllAbilityBuildList[3]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[3])
else
    nAbilityBuildList   = tAllAbilityBuildList[2]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[2])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_faerie_fire",
    "item_double_branches",
    "item_quelling_blade",
    "item_magic_wand",

    "item_phase_boots",
    "item_soul_ring",
    "item_basher",
    "item_black_king_bar",--
    "item_greater_crit",--
    "item_abyssal_blade",--
    "item_satanic",--
    "item_monkey_king_bar",--
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_faerie_fire",
    "item_double_branches",
    "item_bottle",
    "item_magic_wand",

    "item_phase_boots",
    "item_blink",--
    "item_black_king_bar",--
    "item_basher",
    "item_aghanims_shard",
    "item_greater_crit",--
    "item_abyssal_blade",--
    "item_satanic",--
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_circlet",
    "item_gauntlets",
    "item_bracer",
    "item_magic_wand",

    "item_phase_boots",
    "item_blink",--
    "item_black_king_bar",--
    "item_basher",
    "item_aghanims_shard",
    "item_assault",--
    "item_abyssal_blade",--
    "item_crimson_guard",--
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_wand",

    "item_phase_boots",--
    "item_pavise",
    "item_solar_crest",--
    "item_blink",--
    "item_black_king_bar",--
    "item_aghanims_shard",
    "item_glimmer_cape",--
    "item_basher",
    "item_abyssal_blade",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_wand",

    "item_arcane_boots",
    "item_pavise",
    "item_solar_crest",--
    "item_glimmer_cape",--
    "item_mekansm",
    "item_guardian_greaves",--
    "item_blink",--
    "item_black_king_bar",--
    "item_aghanims_shard",
    "item_pipe",--
    "item_ultimate_scepter_2",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_black_king_bar", "item_quelling_blade",
    "item_black_king_bar", "item_bottle",
    "item_black_king_bar", "item_soul_ring",
    "item_black_king_bar", "item_bracer",
    "item_black_king_bar", "item_magic_wand",
    "item_glimmer_cape", "item_magic_wand",
    "item_travel_boots", "item_phase_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then
    X['sBuyList'], X['sSellList'] = { 'PvN_melee_carry' }, {}
end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)

    if Minion.IsValidUnit( hMinionUnit )
    then
        if J.IsValidHero(hMinionUnit) and hMinionUnit:IsIllusion()
        then
            Minion.IllusionThink( hMinionUnit )
        end
    end

end

local Dispose          = bot:GetAbilityByName( "marci_grapple" )
local Rebound          = bot:GetAbilityByName( "marci_companion_run" )
local Unleash          = bot:GetAbilityByName( "marci_unleash" )
local Bodyguard        = bot:GetAbilityByName('marci_bodyguard')
local SpecialDelivery  = bot:GetAbilityByName('marci_special_delivery')

local DisposeDesire, DisposeTarget
local ReboundDesire, ReboundTarget
local UnleashDesire
local BodyguardDesire, BodyguardTarget
local SpecialDeliveryDesire
local botTarget

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    Dispose = bot:GetAbilityByName( "marci_grapple" )
    Rebound = bot:GetAbilityByName( "marci_companion_run" )
    Unleash = bot:GetAbilityByName( "marci_unleash" )
    Bodyguard = bot:GetAbilityByName('marci_bodyguard')
    SpecialDelivery = bot:GetAbilityByName('marci_special_delivery')

    botTarget = J.GetProperTarget(bot)
    UnleashDesire = X.ConsiderUnleash()
    if UnleashDesire > 0 then
        bot:Action_UseAbility(Unleash)
        return
    end

    DisposeDesire, DisposeTarget = X.ConsiderDispose()
    if DisposeDesire > 0 then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnEntity(Dispose, DisposeTarget)
        return
    end

    ReboundDesire, ReboundTarget = X.ConsiderRebound()
    if ReboundDesire > 0 then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnEntity(Rebound, ReboundTarget)
        return
    end

    BodyguardDesire, BodyguardTarget = X.ConsiderBodyguard()
    if BodyguardDesire > 0 then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnEntity(Bodyguard, BodyguardTarget)
        return
    end

    SpecialDeliveryDesire = X.ConsiderSpecialDelivery()
    if SpecialDeliveryDesire > 0 then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbility(SpecialDelivery)
        return
    end
end

function X.ConsiderSpecialDelivery()
    return 0
end

local function GetCreepsNearUnit(tSourceCreeps, hUnit, nRadius)
    local tResult = {}
    if tSourceCreeps == nil or not J.IsValid(hUnit) then
        return tResult
    end
    for _, creep in pairs(tSourceCreeps) do
        if J.IsValid(creep) and J.IsInRange(hUnit, creep, nRadius) then
            tResult[#tResult + 1] = creep
        end
    end
    return tResult
end

function X.ConsiderBodyguard()
    if not J.CanCastAbility(Bodyguard)
    or bot:HasModifier('modifier_marci_bodyguarded')
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, Bodyguard:GetCastRange())
    local nManaAfter = J.GetManaAfter(Bodyguard:GetManaCost())
    local nAllyHeroes = bot:GetNearbyHeroes(nCastRange, false, BOT_MODE_NONE)

    -- Support defensive priority: protect a low-HP allied core under attack
    if not J.IsCore(bot) then
        local saveTarget = nil
        local lowestCoreHP = 0.55
        for _, ally in pairs(nAllyHeroes) do
            if J.IsValidHero(ally)
            and bot ~= ally
            and J.IsCore(ally)
            and J.IsInRange(bot, ally, nCastRange)
            and not ally:IsIllusion()
            and not J.IsMeepoClone(ally)
            and not ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not ally:HasModifier('modifier_marci_bodyguarded')
            and not ally:HasModifier('modifier_necrolyte_reapers_scythe')
            and (ally:WasRecentlyDamagedByAnyHero(2.0) or J.IsRetreating(ally))
            then
                local allyHP = J.GetHP(ally)
                if allyHP < lowestCoreHP then
                    lowestCoreHP = allyHP
                    saveTarget = ally
                end
            end
        end

        if saveTarget ~= nil then
            return BOT_ACTION_DESIRE_HIGH, saveTarget
        end
    end

    -- Trust Desire layer: in J.IsFarming(bot), any role (pos 1-5) can use Bodyguard
    if J.IsFarming(bot) and nManaAfter > 0.25 then
        local tCreeps = bot:GetNearbyCreeps(800, true)
        if #tCreeps >= 1
        and J.IsValid(tCreeps[1])
        and J.CanBeAttacked(tCreeps[1])
        and J.IsAttacking(bot)
        and (#tCreeps >= 2 or tCreeps[1]:IsAncientCreep() or J.GetHP(bot) < 0.7)
        then
            local farmAlly = nil
            local farmAllyDPS = 0
            for _, ally in pairs(nAllyHeroes) do
                if J.IsValidHero(ally)
                and bot ~= ally
                and J.IsInRange(bot, ally, nCastRange)
                and not ally:IsIllusion()
                and not J.IsMeepoClone(ally)
                and not ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not ally:HasModifier('modifier_marci_bodyguarded')
                and not ally:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    local allyDPS = ally:GetAttackDamage() * ally:GetAttackSpeed()
                    if allyDPS > farmAllyDPS then
                        farmAllyDPS = allyDPS
                        farmAlly = ally
                    end
                end
            end

            if farmAlly ~= nil then
                return BOT_ACTION_DESIRE_HIGH, farmAlly
            end

            return BOT_ACTION_DESIRE_HIGH, bot
        end
    end

    local tEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1200, true)

    if J.IsGoingOnSomeone(bot)
    or J.IsPushing(bot)
    or J.IsDefending(bot)
    or (J.IsLaning(bot) and #tEnemyLaneCreeps >= 3)
    or (J.IsDoingRoshan(bot) and J.IsValid(botTarget) and J.IsRoshan(botTarget) and J.IsInRange(bot, botTarget, 800) and J.IsAttacking(bot) and J.CanBeAttacked(botTarget))
    or (J.IsDoingTormentor(bot) and J.IsValid(botTarget) and J.IsTormentor(botTarget) and J.IsInRange(bot, botTarget, 800) and J.IsAttacking(bot) and J.CanBeAttacked(botTarget))
    then
        local target = nil
        local targetAttackDamage = 0
        for _, ally in pairs(nAllyHeroes) do
            if J.IsValidHero(ally)
            and bot ~= ally
            and J.IsInRange(bot, ally, nCastRange)
            and not ally:IsIllusion()
            and not J.IsMeepoClone(ally)
            and not ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not ally:HasModifier('modifier_marci_bodyguarded')
            and not ally:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local allyAttackDamage = ally:GetAttackDamage() * ally:GetAttackSpeed()
                if allyAttackDamage > targetAttackDamage then
                    targetAttackDamage = allyAttackDamage
                    target = ally
                end
            end
        end

        if target ~= nil then
            return BOT_ACTION_DESIRE_HIGH, target
        end

        if (J.IsGoingOnSomeone(bot) or J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot))
        and nManaAfter > 0.2
        then
            return BOT_ACTION_DESIRE_HIGH, bot
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderDispose()
    if not J.CanCastAbility(Dispose)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nCastRange = J.GetProperCastRange(false, bot, Dispose:GetCastRange())
    local nDamage = Dispose:GetSpecialValueInt('impact_damage')

    local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if  J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        then
            if enemyHero:HasModifier('modifier_teleporting') then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end

            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            if GetUnitToLocationDistance(bot, J.GetEnemyFountain()) > GetUnitToLocationDistance(botTarget, J.GetEnemyFountain()) then
                return BOT_ACTION_DESIRE_HIGH, botTarget
            end
        end
	end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    and bot:WasRecentlyDamagedByAnyHero(3.0)
	then
        for _, enemyHero in pairs(nEnemyHeroes) do
            if  J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and bot:IsFacingLocation(J.GetTeamFountain(), 30)
            and bot:IsFacingLocation(enemyHero:GetLocation(), 30)
            and enemyHero:GetAttackTarget() == bot
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
	end

    -- Ally save peel: throw enemies attacking or chasing a low-HP ally
    local nAllyHeroes = bot:GetNearbyHeroes(1200, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes) do
        if J.IsValidHero(allyHero)
        and bot ~= allyHero
        and not allyHero:IsIllusion()
        and J.GetHP(allyHero) < 0.45
        and (J.IsRetreating(allyHero) or allyHero:WasRecentlyDamagedByAnyHero(2.0))
        then
            for _, enemyHero in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemyHero)
                and J.IsInRange(bot, enemyHero, nCastRange)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and not J.IsDisabled(enemyHero)
                and (enemyHero:GetAttackTarget() == allyHero or J.IsChasingTarget(enemyHero, allyHero))
                and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

    local nManaAfter = J.GetManaAfter(Dispose:GetManaCost())
    if J.IsLaning(bot)
    and nManaAfter > 0.35
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
    then
        local tEnemyLaneCreeps = bot:GetNearbyLaneCreeps(math.min(1600, nCastRange + 300), true)
        for _, creep in pairs(tEnemyLaneCreeps) do
            if J.IsValid(creep)
            and J.IsInRange(bot, creep, nCastRange)
            and J.CanBeAttacked(creep)
            and J.CanCastOnNonMagicImmune(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
            and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
            and not J.IsOtherAllysTarget(creep)
            then
                return BOT_ACTION_DESIRE_HIGH, creep
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

-- vector targeted; not reliable
function X.ConsiderRebound()
    if not J.CanCastAbility(Rebound)
    or bot:IsRooted()
    or (bot:HasModifier('modifier_marci_unleash') and not J.IsRetreating(bot))
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nDamage = (Rebound ~= nil and not Rebound:IsNull() and Rebound:GetSpecialValueInt('impact_damage') or 0)
    local nRadius = (Rebound ~= nil and not Rebound:IsNull() and Rebound:GetSpecialValueInt('landing_radius') or 0)
    local nJumpDistance = (Rebound ~= nil and not Rebound:IsNull() and Rebound:GetSpecialValueInt('max_jump_distance') or 0)
    local nManaAfter = J.GetManaAfter((Rebound ~= nil and not Rebound:IsNull() and Rebound:GetManaCost() or 0))

    local nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
    local tBotLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)
    local tBotCreeps = bot:GetNearbyCreeps(1600, true)

    for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIES)) do
        if J.IsValid(ally)
        and bot ~= ally
        and J.IsInRange(bot, ally, nJumpDistance)
        and (ally:IsHero() or ally:IsCreep())
        and not ally:HasModifier('modifier_enigma_black_hole_pull')
        and not ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
        then
            if J.IsGoingOnSomeone(bot) and not J.IsInTeamFight(bot, 1600) then -- don't go jumping around teamfights
                if J.IsValidHero(botTarget)
                and J.CanBeAttacked(botTarget)
                and J.IsInRange(ally, botTarget, nRadius)
                and J.CanCastOnNonMagicImmune(botTarget)
                and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
                and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    return BOT_ACTION_DESIRE_HIGH, ally
                end
            end

            if J.IsRetreating(bot)
            and not J.IsRealInvisible(bot)
            and bot:WasRecentlyDamagedByAnyHero(3.0)
            and GetUnitToUnitDistance(bot, ally) >= nJumpDistance - 300
            and ally:DistanceFromFountain() < bot:DistanceFromFountain()
            then
                local vAllyToFountain = (J.GetTeamFountain() - ally:GetLocation()):Normalized()
                local vBotToFountain = (J.GetTeamFountain() - bot:GetLocation()):Normalized()
                if J.DotProduct(vAllyToFountain, vBotToFountain) >= 0.5 then -- at least 45*
                    if #nEnemyHeroes > #nAllyHeroes + 1 and J.GetHP(bot) < 0.6 then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end

                    for _, enemy in pairs(nEnemyHeroes) do
                        if J.IsValidHero(enemy)
                        and J.IsChasingTarget(enemy, bot)
                        and not J.IsSuspiciousIllusion(enemy)
                        then
                            return BOT_ACTION_DESIRE_HIGH, ally
                        end
                    end
                end
            end

            if ally:IsHero() then
                local tEnemyLaneCreeps = GetCreepsNearUnit(tBotLaneCreeps, ally, nRadius)

                if J.IsPushing(bot) and nManaAfter > 0.3 then
                    if #tEnemyLaneCreeps >= 4
                    and J.CanBeAttacked(tEnemyLaneCreeps[1])
                    and not J.IsRunning(tEnemyLaneCreeps[1])
                    then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end
                end

                if J.IsDefending(bot) and nManaAfter > 0.3 then
                    if #tEnemyLaneCreeps >= 3
                    and J.CanBeAttacked(tEnemyLaneCreeps[1])
                    and not J.IsRunning(tEnemyLaneCreeps[1])
                    then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end
                end

                local tCreeps = GetCreepsNearUnit(tBotCreeps, ally, nRadius)

                if J.IsFarming(bot) and nManaAfter > 0.25 then
                    if (#tCreeps >= 3 or (#tCreeps >= 2 and tCreeps[1]:IsAncientCreep()))
                    and J.CanBeAttacked(tCreeps[1])
                    and not J.IsRunning(tCreeps[1])
                    then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end
                end

                if J.IsLaning(bot) and nManaAfter > 0.25 then
                    local nCanKillCreeps = 0
                    if J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200) then
                        for _, creep in pairs(tCreeps) do
                            if J.IsValid(creep)
                            and J.CanBeAttacked(creep)
                            and not J.IsRunning(creep)
                            and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL) then
                                nCanKillCreeps = nCanKillCreeps + 1
                            end
                        end

                        if nCanKillCreeps >= 3 then
                            return BOT_ACTION_DESIRE_HIGH, ally
                        end
                    end
                end
            end

            if J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot) then
                if J.IsValid(botTarget)
                and (J.IsRoshan(botTarget) or J.IsTormentor(botTarget))
                and J.CanBeAttacked(botTarget)
                and J.IsInRange(ally, botTarget, nRadius)
                and J.IsAttacking(bot)
                then
                    return BOT_ACTION_DESIRE_HIGH, ally
                end
            end

            local tAllyEnemy = J.GetEnemiesNearLoc(ally:GetLocation(), nRadius)
            for _, enemy in pairs(tAllyEnemy) do
                if J.IsValidHero(enemy)
                and J.CanCastOnNonMagicImmune(enemy)
                then
                    if enemy:HasModifier('modifier_teleporting') then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end

                    if J.CanKillTarget(enemy, nDamage, DAMAGE_TYPE_MAGICAL)
                    and not enemy:HasModifier('modifier_abaddon_borrowed_time')
                    and not enemy:HasModifier('modifier_dazzle_shallow_grave')
                    and not enemy:HasModifier('modifier_enigma_black_hole_pull')
                    and not enemy:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
                    and not enemy:HasModifier('modifier_oracle_false_promise_timer')
                    then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderUnleash()
    if not J.CanCastAbility(Unleash) then
        return BOT_ACTION_DESIRE_NONE
    end

    local nPulseDamage = Unleash:GetSpecialValueInt('pulse_damage')
    local nPunchCount = Unleash:GetSpecialValueInt('charges_per_flurry')

    local nAllyHeroes = J.GetAlliesNearLoc(bot:GetLocation(), 800)
    local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

    if J.IsInTeamFight(bot, 1200) then
        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 600)
        local nCoreCount = 0
        for _, enemy in pairs(nInRangeEnemy) do
            if J.IsValidHero(enemy) and J.IsCore(enemy) then
                nCoreCount = nCoreCount + 1
            end
        end

        if nCoreCount > 0 then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsGoingOnSomeone(bot) then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, bot:GetAttackRange() * 1.5)
        and J.CanBeAttacked(botTarget)
        and botTarget:GetHealth() > (nPulseDamage + bot:GetAttackDamage() * (nPunchCount + 2))
        and not J.IsChasingTarget(bot, botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_item_blade_mail_reflect')
        and not botTarget:HasModifier('modifier_item_aeon_disk_buff')
        and not (#nAllyHeroes >= #nEnemyHeroes + 3)
        then
            if J.IsInLaningPhase() and #nAllyHeroes <= 2 and #nEnemyHeroes <= 1 then
                return BOT_ACTION_DESIRE_HIGH
            end
            if J.IsCore(botTarget) then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

return X