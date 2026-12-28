local X = {}
local bDebugMode = ( 1 == 10 )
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
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {10, 0},
						},
						{--pos4,5
							['t25'] = {0, 10},
							['t20'] = {10, 0},
							['t15'] = {10, 0},
							['t10'] = {10, 0},
						},
}

local tAllAbilityBuildList = {
						{2,3,1,2,2,6,2,3,3,3,6,1,1,1,6},--pos1,2,3
						{2,1,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = isSupportRole and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( isSupportRole and tTalentTreeList[2] or tTalentTreeList[1] )

local nItemRandom = RandomInt(1, 2) == 1 and "item_butterfly" or "item_skadi"

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_wraith_band",
	"item_falcon_blade",
	"item_power_treads",
	"item_magic_wand",
	"item_maelstrom",
	"item_dragon_lance",
	"item_mjollnir",--
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_greater_crit",--
	"item_force_staff",
	"item_hurricane_pike",--
	"item_satanic",--
	nItemRandom,--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_bottle",
	"item_wraith_band",
	"item_power_treads",
	"item_magic_wand",
	"item_dragon_lance",
	"item_desolator",--
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_force_staff",
	"item_hurricane_pike",--
	"item_greater_crit",--
	"item_satanic",--
	nItemRandom,--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_wraith_band",
	"item_falcon_blade",
	"item_power_treads",
	"item_magic_wand",
	"item_dragon_lance",
	"item_maelstrom",
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_force_staff",
	"item_hurricane_pike",--
	"item_mjollnir",--
	"item_sphere",--
	"item_satanic",--
	"item_assault",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
	"item_double_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_power_treads",--
	"item_urn_of_shadows",
	"item_spirit_vessel",--
	"item_solar_crest",--
	"item_aghanims_shard",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_ultimate_scepter",--
}

sRoleItemsBuyList['pos_5'] = {
	"item_double_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_mekansm",
	"item_glimmer_cape",--
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_force_staff",--
	"item_solar_crest",--
	"item_pipe",--
	"item_ultimate_scepter",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_desolator",
	"item_bottle",

	"item_mjollnir",
	"item_magic_wand",

	"item_black_king_bar",
	"item_wraith_band",

	"item_greater_crit",
	"item_falcon_blade",

	"item_greater_crit",
	"item_magic_wand",

	"item_sphere",
	"item_falcon_blade",

	"item_satanic",
	"item_power_treads",

	"item_glimmer_cape",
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

local TheSwarm          = bot:GetAbilityByName('weaver_the_swarm')
local Shukuchi          = bot:GetAbilityByName('weaver_shukuchi')
-- local GeminateAttack    = bot:GetAbilityByName('weaver_geminate_attack')
local TimeLapse         = bot:GetAbilityByName('weaver_time_lapse')
local TimeLapseAlly     = bot:GetAbilityByName('weaver_time_lapse_ally')

local TheSwarmDesire, TheSwarmLocation
local ShukuchiDesire
local TimeLapseDesire, TimeLapseTarget

local botTarget

local function IsNearEnemyTower(hUnit, nRadius)
    local nEnemyBuildings = GetUnitList(UNIT_LIST_ENEMY_BUILDINGS)
    if nEnemyBuildings ~= nil
    then
        for _, tower in pairs(nEnemyBuildings)
        do
            if J.IsValid(tower)
            and tower:IsTower()
            and GetUnitToUnitDistance(hUnit, tower) < nRadius
            then
                return true
            end
        end
    end
    return false
end

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    TheSwarm = bot:GetAbilityByName('weaver_the_swarm')
    Shukuchi = bot:GetAbilityByName('weaver_shukuchi')
    TimeLapse = bot:GetAbilityByName('weaver_time_lapse')

    TimeLapseAlly = bot:GetAbilityByName('weaver_time_lapse_ally')
    botTarget = J.GetProperTarget(bot)

    TimeLapseDesire, TimeLapseTarget = X.ConsiderTimeLapse()
    if TimeLapseDesire > 0
    then
        if TimeLapseTarget == 'self' and J.CanCastAbility(TimeLapse)
        then
            bot:Action_UseAbility(TimeLapse)
        elseif TimeLapseTarget ~= nil and J.CanCastAbility(TimeLapseAlly)
        then
            bot:Action_UseAbilityOnEntity(TimeLapseAlly, TimeLapseTarget)
        end

        return
    end

    ShukuchiDesire = X.ConsiderShukuchi()
    if ShukuchiDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:Action_UseAbility(Shukuchi)
        return
    end

    TheSwarmDesire, TheSwarmLocation = X.ConsiderTheSwarm()
    if TheSwarmDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:Action_UseAbilityOnLocation(TheSwarm, TheSwarmLocation)
        return
    end
end

function X.ConsiderTheSwarm()
    if not J.CanCastAbility(TheSwarm)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = TheSwarm:GetCastRange()
    local nRadius = TheSwarm:GetSpecialValueInt('spawn_radius')

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, math.min(nCastRange, 1200))
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), nRadius)
                if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
                end

                return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(GetUnitToUnitDistance(bot, botTarget) / 750 + 0.3)
            end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    nInRangeEnemy = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
                    if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                    then
                        return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
                    end

                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end
        end
	end

	if J.IsInTeamFight(bot, 1200) or not J.IsCore(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, math.min(nCastRange, 1200), true, BOT_MODE_NONE)
        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        then
            for _, allyHero in pairs(nInRangeAlly)
            do
                if J.IsValidHero(allyHero)
                and allyHero ~= bot
                and not J.IsSuspiciousIllusion(allyHero)
                and (J.IsRetreating(allyHero) or J.GetHP(allyHero) < 0.5)
                and allyHero:WasRecentlyDamagedByAnyHero(2.0)
                then
                    for _, enemyHero in pairs(nInRangeEnemy)
                    do
                        if J.IsValidHero(enemyHero)
                        and J.CanCastOnNonMagicImmune(enemyHero)
                        and not J.IsSuspiciousIllusion(enemyHero)
                        and not J.IsDisabled(enemyHero)
                        and (J.IsChasingTarget(enemyHero, allyHero) or GetUnitToUnitDistance(enemyHero, allyHero) <= 500)
                        and J.IsInRange(bot, enemyHero, math.min(nCastRange, 1200))
                        then
                            local nEnemiesNearTarget = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
                            if nEnemiesNearTarget ~= nil and #nEnemiesNearTarget >= 1
                            then
                                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemiesNearTarget)
                            end

                            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                        end
                    end
                end
            end
        end
	end

	if J.IsPushing(bot) or J.IsDefending(bot)
	then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 5
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end

        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 1600, nRadius, 0, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
        end
	end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.35
    and not J.IsRealInvisible(bot)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(math.min(nCastRange, 1000))
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1
        and J.IsAttacking(bot)
        then
            local hMostHpCreep = J.GetMostHpUnit(nNeutralCreeps)
            if J.IsValid(hMostHpCreep)
            and ((#nNeutralCreeps >= 2 and hMostHpCreep:GetHealth() >= 550)
                or (hMostHpCreep:IsAncientCreep() and hMostHpCreep:GetHealth() >= 800))
            then
                return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(nNeutralCreeps)
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderShukuchi()
    if not J.CanCastAbility(Shukuchi)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nAttackRange = bot:GetAttackRange()
    local nDamage = Shukuchi:GetSpecialValueInt('damage')
    local nDuration = Shukuchi:GetSpecialValueFloat('duration')
    local nSpeed = Shukuchi:GetSpecialValueInt('min_movespeed_override')
    if nSpeed == nil or nSpeed <= 0 then nSpeed = 550 end
    local roshanLoc = J.GetCurrentRoshanLocation()
    local tormentorLoc = J.GetTormentorLocation(GetTeam())

    local nEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and enemyHero:DistanceFromFountain() > 600
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local eta = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed)
            if eta + 1 < nDuration
            then
                if J.IsInLaningPhase()
                then
                    if not IsNearEnemyTower(enemyHero, 700)
                    then
                        return BOT_ACTION_DESIRE_HIGH
                    end
                else
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnMagicImmune(botTarget)
        and not J.IsInRange(bot, botTarget, nAttackRange + 300)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(1.5))
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end

        if bot:WasRecentlyDamagedByTower(2)
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        if (J.IsTormentor(botTarget) or J.IsRoshan(botTarget))
        and J.IsInRange(bot, botTarget, 500)
        then
            if J.GetHP(bot) < 0.4
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    if J.IsPushing(bot)
    and J.GetMP(bot) > 0.3
    then
        local tableNearbyEnemyTowers = bot:GetNearbyTowers(800, true)
        local bInTowerRange = tableNearbyEnemyTowers ~= nil
            and #tableNearbyEnemyTowers >= 1
            and tableNearbyEnemyTowers[1] ~= nil
            and J.IsInRange(tableNearbyEnemyTowers[1], bot, nAttackRange + 150)

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true)
        if not bInTowerRange
        and not J.IsAttacking(bot)
        and nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        then
            return BOT_ACTION_DESIRE_MODERATE
        end
    end

    if J.IsFarming(bot)
    and J.GetHP(bot) > 0.25
    and J.GetMP(bot) > 0.3
    and not J.IsRealInvisible(bot)
    then
        local nCreeps = bot:GetNearbyCreeps(600, true)
        if nCreeps ~= nil and #nCreeps >= 2
        then
            return BOT_ACTION_DESIRE_MODERATE
        end
    end

    if J.IsLaning(bot)
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
    and J.GetMP(bot) > 0.35
    and not bot:HasModifier('modifier_weaver_shukuchi')
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true)
        if nEnemyLaneCreeps ~= nil
        then
            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if J.IsValid(creep)
                and J.CanCastOnNonMagicImmune(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                and J.WillMagicKillTarget(bot, creep, nDamage, 0.3)
                and not IsNearEnemyTower(creep, 700)
                then
                    local bContestedOrOutOfReach = not J.IsInRange(bot, creep, nAttackRange + 100)
                    if not bContestedOrOutOfReach and nEnemyHeroes ~= nil
                    then
                        for _, enemyHero in pairs(nEnemyHeroes)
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
                        return BOT_ACTION_DESIRE_HIGH
                    end
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    and J.GetMP(bot) > 0.4
    then
        local eta = (GetUnitToLocationDistance(bot, roshanLoc) / nSpeed)
        if eta > nDuration
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    and J.GetMP(bot) > 0.4
    then
        local eta = (GetUnitToLocationDistance(bot, tormentorLoc) / nSpeed)
        if eta > nDuration
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderTimeLapse()
    local bCanCastSelf = J.CanCastAbility(TimeLapse)
    local bCanCastAlly = bot:HasScepter() and J.CanCastAbility(TimeLapseAlly)
    if not bCanCastSelf and not bCanCastAlly
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

	if bCanCastSelf and J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly))
                then
                    if J.GetHP(bot) < 0.42
                    and (Shukuchi == nil or Shukuchi:IsNull() or not Shukuchi:IsTrained() or Shukuchi:GetCooldownTimeRemaining() >= 2.5)
                    and J.IsChasingTarget(enemyHero, bot)
                    then
                        return BOT_ACTION_DESIRE_HIGH, 'self'
                    end
                end

                if J.GetHP(bot) < 0.33
                and bot:WasRecentlyDamagedByHero(enemyHero, 1)
                then
                    return BOT_ACTION_DESIRE_HIGH, 'self'
                end
            end
        end
	end

	if bCanCastSelf
	and (J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot))
	and J.GetHP(bot) < 0.33
	and bot:WasRecentlyDamagedByAnyHero(1.5)
	then
		return BOT_ACTION_DESIRE_HIGH, 'self'
	end

	if bCanCastAlly
	then
        local nCastRange = TimeLapseAlly:GetCastRange()
		local nInRangeAlly = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
        local bInTeamFight = J.IsInTeamFight(bot, 1200)
        local fTeamFightSelfHP = J.IsCore(bot) and 0.65 or 0.45
        local fRetreatSelfHP = J.IsCore(bot) and 0.70 or 0.50

		for _, allyHero in pairs(nInRangeAlly)
        do
			if J.IsValidHero(allyHero)
            and allyHero ~= bot
            and J.IsCore(allyHero)
            and not J.IsSuspiciousIllusion(allyHero)
            and not allyHero:HasModifier('modifier_legion_commander_duel')
            and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not allyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not allyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not allyHero:HasModifier('modifier_oracle_false_promise_timer')
			then
                if bInTeamFight
                and J.GetHP(bot) > fTeamFightSelfHP
                and allyHero:WasRecentlyDamagedByAnyHero(1.5)
                and (J.GetHP(allyHero) < 0.35
                    or (J.GetHP(allyHero) < 0.45 and J.IsDisabled(allyHero)))
                then
                    local nInRangeEnemy = J.GetNearbyHeroes(allyHero, 1000, true, BOT_MODE_NONE)
                    if nInRangeEnemy ~= nil
                    and (#nInRangeEnemy >= 2
                        or J.GetTotalEstimatedDamageToTarget(nInRangeEnemy, allyHero) >= allyHero:GetHealth() * 0.6)
                    then
                        return BOT_ACTION_DESIRE_HIGH, allyHero
                    end
                end

                if J.IsRetreating(allyHero)
                and J.GetHP(allyHero) < 0.35
                and J.GetHP(bot) > fRetreatSelfHP
                and allyHero:WasRecentlyDamagedByAnyHero(2)
                then
                    local nInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)
                    for _, enemyHero in pairs(nInRangeEnemy)
                    do
                        if J.IsValidHero(enemyHero)
                        and J.IsChasingTarget(enemyHero, allyHero)
                        and not J.IsSuspiciousIllusion(enemyHero)
                        and not J.IsDisabled(enemyHero)
                        then
                            return BOT_ACTION_DESIRE_HIGH, allyHero
                        end
                    end
                end
			end
		end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X