local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local isSupportRole = (sRole == 'pos_4' or sRole == 'pos_5')

local tTalentTreeList = {
						{--pos1,2,3
							['t25'] = {10, 0},
							['t20'] = {10, 0},
							['t15'] = {0, 10},
							['t10'] = {10, 0},
						},
						{--pos4,5 (Support): [1, 4, 5, 8]
							['t25'] = {10, 0}, -- [8] -35s Dark Ascension Cooldown
							['t20'] = {0, 10}, -- [5] +75 Crippling Fear Radius
							['t15'] = {10, 0}, -- [4] +20% Hunter in the Night Status Resistance
							['t10'] = {0, 10}, -- [1] -1s Void Cooldown
						},
}

local tAllAbilityBuildList = {
						{1,2,1,3,1,6,1,3,3,3,6,2,2,2,6},--pos1,2,3
						{1,2,1,3,1,6,1,2,2,2,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = isSupportRole and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild(isSupportRole and tTalentTreeList[2] or tTalentTreeList[1])

local sUtility = {"item_pipe", "item_lotus_orb", "item_heavens_halberd", "item_crimson_guard"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_gauntlets",

    "item_magic_wand",
    "item_bracer",
    "item_phase_boots",
    "item_echo_sabre",
    "item_blink",
    "item_aghanims_shard",
    "item_black_king_bar",--
    "item_harpoon",--
    "item_basher",
    nUtility,--
    "item_abyssal_blade",--
    "item_overwhelming_blink",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_4'] = {
	'item_priest_outfit',
	"item_mekansm",
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_guardian_greaves",--
	"item_blink",--
	"item_spirit_vessel",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	'item_mage_outfit',
	"item_ancient_janggo",
	"item_glimmer_cape",--
	"item_pavise",
	"item_solar_crest",--
	"item_boots_of_bearing",--
	"item_aghanims_shard",
	"item_pipe",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_blink",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_magic_wand",

	"item_harpoon",
	"item_bracer",

	"item_lotus_orb",
	"item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Void              = bot:GetAbilityByName('night_stalker_void')
local CripplingFear     = bot:GetAbilityByName('night_stalker_crippling_fear')
local MidnightFeast     = bot:GetAbilityByName('night_stalker_midnight_feast')
local DarkAscension     = bot:GetAbilityByName('night_stalker_darkness')

local VoidDesire, VoidTarget
local CripplingFearDesire
local MidnightFeastDesire, MidnightFeastTarget
local DarkAscensionDesire

local function IsVoidPointTargeted()
    if Void == nil or Void:IsNull() or bit == nil or ABILITY_BEHAVIOR_POINT == nil
    then
        return false
    end

    local nBehavior = Void:GetBehavior()
    return type(nBehavior) == 'number' and bit.band(nBehavior, ABILITY_BEHAVIOR_POINT) ~= 0
end

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    Void = bot:GetAbilityByName('night_stalker_void')
    CripplingFear = bot:GetAbilityByName('night_stalker_crippling_fear')
    MidnightFeast = bot:GetAbilityByName('night_stalker_midnight_feast')
    DarkAscension = bot:GetAbilityByName('night_stalker_darkness')

    DarkAscensionDesire = X.ConsiderDarkAscension()
    if DarkAscensionDesire > 0
    then
        bot:Action_UseAbility(DarkAscension)
        return
    end

    CripplingFearDesire = X.ConsiderCripplingFear()
    if CripplingFearDesire > 0
    then
        bot:Action_UseAbility(CripplingFear)
        return
    end

    VoidDesire, VoidTarget = X.ConsiderVoid()
    if VoidDesire > 0 and VoidTarget ~= nil
    then
        if IsVoidPointTargeted()
        then
            bot:Action_UseAbilityOnLocation(Void, VoidTarget)
        else
            bot:Action_UseAbilityOnEntity(Void, VoidTarget)
        end

        return
    end

    MidnightFeastDesire, MidnightFeastTarget = X.ConsiderMidnightFeast()
    if MidnightFeastDesire > 0 and MidnightFeastTarget ~= nil
    then
        bot:Action_UseAbilityOnEntity(MidnightFeast, MidnightFeastTarget)
        return
    end
end

function X.ConsiderVoid()
    if not J.CanCastAbility(Void)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = Void:GetCastRange()
    local nCastPoint = Void:GetCastPoint()
    local nRadius = Void:GetSpecialValueInt('cast_radius')
    if nRadius == nil or nRadius <= 0
    then
        nRadius = 400
    end
    local nDamage = Void:GetSpecialValueInt('damage')
    local nDuration = Void:GetSpecialValueFloat('duration_day')
    local timeOfDay = J.CheckTimeOfDay()
    local botTarget = J.GetProperTarget(bot)
    local bIsPointVoid = IsVoidPointTargeted()

    if timeOfDay == 'night'
    then
        nDuration = Void:GetSpecialValueFloat('duration_night')
    end

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            if (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
            and timeOfDay == 'night'
            then
                if bIsPointVoid
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                else
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end

            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                if bIsPointVoid
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nCastPoint)
                else
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

	if J.IsInTeamFight(bot, 1200)
	then
        local strongestTarget = J.GetStrongestUnit(nCastRange, bot, true, false, nDuration)

        if bIsPointVoid
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
            local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

            if realEnemyCount ~= nil and #realEnemyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        else
            if strongestTarget == nil
            then
                strongestTarget = J.GetStrongestUnit(nCastRange, bot, true, true, nDuration)
            end

            if J.IsValidTarget(strongestTarget)
            and J.CanCastOnNonMagicImmune(strongestTarget)
            and not J.IsSuspiciousIllusion(strongestTarget)
            and not J.IsDisabled(strongestTarget)
            and not J.IsTaunted(strongestTarget)
            and not strongestTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, strongestTarget
            end
        end
	end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not J.IsTaunted(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                if bIsPointVoid
                then
                    if botTarget:HasModifier('modifier_enigma_black_hole_pull')
                    or botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    or botTarget:HasModifier('modifier_legion_commander_duel')
                    or botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
                    then
                        return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
                    else
                        return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nCastPoint)
                    end
                else
                    return BOT_ACTION_DESIRE_HIGH, botTarget
                end
            end
        end
	end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (J.GetHP(bot) < 0.52 and bot:WasRecentlyDamagedByAnyHero(2)))
            then
                if bIsPointVoid
                then
                    return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetExtrapolatedLocation(nCastPoint)
                else
                    return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]
                end
            end
        end
    end

    if J.IsLaning(bot)
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
    and J.GetMP(bot) > 0.33
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, math.min(nCastRange + 500, 1600), true, BOT_MODE_NONE)

        if nEnemyLaneCreeps ~= nil
        then
            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if J.IsValid(creep)
                and J.CanCastOnNonMagicImmune(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                and J.WillMagicKillTarget(bot, creep, nDamage, nCastPoint)
                then
                    local bContestedOrOutOfReach = not J.IsInRange(bot, creep, bot:GetAttackRange() + 100)
                    if not bContestedOrOutOfReach and nInRangeEnemy ~= nil
                    then
                        for _, enemyHero in pairs(nInRangeEnemy)
                        do
                            if J.IsValidHero(enemyHero)
                            and GetUnitToUnitDistance(enemyHero, creep) <= 500
                            then
                                bContestedOrOutOfReach = true
                                break
                            end
                        end
                    end

                    if bContestedOrOutOfReach
                    then
                        if bIsPointVoid
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                        else
                            return BOT_ACTION_DESIRE_HIGH, creep
                        end
                    end
                end
            end
        end
    end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.30
    then
        if J.IsAttacking(bot)
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
            if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1
            then
                if bIsPointVoid
                then
                    local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
                    if nLocationAoE ~= nil and nLocationAoE.count >= 2
                    then
                        return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
                    end
                end

                local hTargetCreep = J.GetMostHpUnit(nNeutralCreeps)
                if J.IsValid(hTargetCreep)
                and J.CanCastOnNonMagicImmune(hTargetCreep)
                and (not J.CanKillTarget(hTargetCreep, bot:GetAttackDamage() * 2, DAMAGE_TYPE_PHYSICAL)
                    or hTargetCreep:IsAncientCreep())
                then
                    if bIsPointVoid
                    then
                        return BOT_ACTION_DESIRE_HIGH, hTargetCreep:GetLocation()
                    else
                        return BOT_ACTION_DESIRE_HIGH, hTargetCreep
                    end
                end
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 1
            then
                if bIsPointVoid
                then
                    local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
                    if nLocationAoE ~= nil and nLocationAoE.count >= 2
                    then
                        return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
                    end
                end

                for _, creep in pairs(nEnemyLaneCreeps)
                do
                    if J.IsValid(creep)
                    and J.CanCastOnNonMagicImmune(creep)
                    and not creep:HasModifier('modifier_fountain_glyph')
                    and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep) or #nEnemyLaneCreeps >= 3)
                    and J.WillMagicKillTarget(bot, creep, nDamage, nCastPoint)
                    then
                        if bIsPointVoid
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                        else
                            return BOT_ACTION_DESIRE_HIGH, creep
                        end
                    end
                end

                if #nEnemyLaneCreeps >= 3
                then
                    local hTargetCreep = J.GetMostHpUnit(nEnemyLaneCreeps)
                    if J.IsValid(hTargetCreep)
                    and J.CanCastOnNonMagicImmune(hTargetCreep)
                    and not hTargetCreep:HasModifier('modifier_fountain_glyph')
                    then
                        if bIsPointVoid
                        then
                            return BOT_ACTION_DESIRE_HIGH, hTargetCreep:GetLocation()
                        else
                            return BOT_ACTION_DESIRE_HIGH, hTargetCreep
                        end
                    end
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            if bIsPointVoid
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
            else
                return BOT_ACTION_DESIRE_HIGH, botTarget
            end
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            if bIsPointVoid
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
            else
                return BOT_ACTION_DESIRE_HIGH, botTarget
            end
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

        if J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(2.1)
        and not allyHero:IsIllusion()
        and J.GetMP(bot) > 0.5
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.IsInRange(allyHero, nAllyInRangeEnemy[1], 400)
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and J.IsRunning(allyHero)
            and nAllyInRangeEnemy[1]:IsFacingLocation(allyHero:GetLocation(), 30)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
            then
                if bIsPointVoid
                then
                    return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetLocation()
                else
                    return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderCripplingFear()
    if not J.CanCastAbility(CripplingFear)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nRadius = CripplingFear:GetSpecialValueInt('radius')
    if nRadius == nil or nRadius <= 0
    then
        nRadius = 375
    end
    local botTarget = J.GetProperTarget(bot)

    if J.IsInTeamFight(bot, 1200)
	then
        local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius + 50)

        if realEnemyCount ~= nil and #realEnemyCount >= 2
        then
            return BOT_ACTION_DESIRE_HIGH
        end
	end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nRadius + 150)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not J.IsTaunted(botTarget)
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE)
        if nInRangeEnemy ~= nil
        then
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:IsSilenced()
                and (bot:WasRecentlyDamagedByHero(enemyHero, 2.5)
                    or enemyHero:IsFacingLocation(bot:GetLocation(), 45))
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot, nRadius + 400, false, BOT_MODE_NONE)
    if nAllyHeroes ~= nil
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE)
        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        then
            for _, allyHero in pairs(nAllyHeroes)
            do
                if allyHero ~= bot
                and J.IsValidHero(allyHero)
                and not allyHero:IsIllusion()
                and J.IsRetreating(allyHero)
                and allyHero:WasRecentlyDamagedByAnyHero(2.5)
                then
                    for _, enemyHero in pairs(nInRangeEnemy)
                    do
                        if J.IsValidHero(enemyHero)
                        and J.CanCastOnNonMagicImmune(enemyHero)
                        and not J.IsSuspiciousIllusion(enemyHero)
                        and not J.IsDisabled(enemyHero)
                        and not enemyHero:IsSilenced()
                        and J.IsInRange(allyHero, enemyHero, 500)
                        then
                            return BOT_ACTION_DESIRE_HIGH
                        end
                    end
                end
            end
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)

        if J.IsAttacking(bot)
        and nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.25
    then
        if J.IsAttacking(bot)
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius)
            if nNeutralCreeps ~= nil
            and ((#nNeutralCreeps >= 3)
                or (#nNeutralCreeps >= 2 and J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep()))
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderMidnightFeast()
    if not J.CanCastAbility(MidnightFeast)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nBehavior = MidnightFeast:GetBehavior()
    if bit ~= nil and ABILITY_BEHAVIOR_PASSIVE ~= nil
    and type(nBehavior) == 'number'
    and bit.band(nBehavior, ABILITY_BEHAVIOR_PASSIVE) ~= 0
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = MidnightFeast:GetCastRange()
    if nCastRange == nil or nCastRange <= 0
    then
        nCastRange = 125
    end
    local nSearchRange = math.max(nCastRange + 200, 450)

    if J.IsFarming(bot)
    and (J.GetHP(bot) < 0.65 or J.GetMP(bot) < 0.5)
    then
        local nCreeps = bot:GetNearbyCreeps(nSearchRange, true)
        if nCreeps ~= nil
        then
            for _, creep in pairs(nCreeps)
            do
                if J.IsValid(creep)
                and J.CanCastOnNonMagicImmune(creep)
                and not creep:IsConsideredHero()
                and not creep:IsAncientCreep()
                and not J.IsRoshan(creep)
                and not J.IsTormentor(creep)
                then
                    return BOT_ACTION_DESIRE_HIGH, creep
                end
            end
        end
    end

    if J.IsLaning(bot)
    and (J.GetHP(bot) < 0.70 or J.GetMP(bot) < 0.55)
    then
        if J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200)
        then
            local nLaneCreeps = bot:GetNearbyLaneCreeps(nSearchRange, true)
            if nLaneCreeps ~= nil
            then
                for _, creep in pairs(nLaneCreeps)
                do
                    if J.IsValid(creep)
                    and J.CanCastOnNonMagicImmune(creep)
                    and not creep:IsConsideredHero()
                    and not creep:IsAncientCreep()
                    and not J.IsRoshan(creep)
                    and not J.IsTormentor(creep)
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep
                    end
                end
            end
        end

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nSearchRange)
        if nNeutralCreeps ~= nil
        then
            for _, creep in pairs(nNeutralCreeps)
            do
                if J.IsValid(creep)
                and J.CanCastOnNonMagicImmune(creep)
                and not creep:IsConsideredHero()
                and not creep:IsAncientCreep()
                and not J.IsRoshan(creep)
                and not J.IsTormentor(creep)
                then
                    return BOT_ACTION_DESIRE_HIGH, creep
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderDarkAscension()
    if not J.CanCastAbility(DarkAscension)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local botTarget = J.GetProperTarget(bot)

    if J.IsInTeamFight(bot, 1200)
    then
        local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), 1000)

        if realEnemyCount ~= nil and #realEnemyCount >= 2
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 600)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

return X