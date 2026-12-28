local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--pos1
						{1,3,1,3,1,6,1,2,3,3,6,2,2,2,6},--support (pos4/5: Spectral Dagger slow + Dispersion frontline)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_wraith_band",
    "item_magic_wand",
    "item_power_treads",
    "item_blade_mail",
    "item_radiance",--
    "item_manta",--
    "item_skadi",--
    "item_orchid",
    "item_aghanims_shard",
    "item_bloodthorn",--
    "item_basher",
    "item_abyssal_blade",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_urn_of_shadows",
    "item_ancient_janggo",
    "item_spirit_vessel",--
    "item_glimmer_cape",--
    "item_aghanims_shard",
    "item_boots_of_bearing",--
    "item_pipe",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_arcane_boots",
    "item_mekansm",
    "item_glimmer_cape",--
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_aghanims_shard",
    "item_pipe",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_radiance", "item_quelling_blade",
    "item_manta", "item_wraith_band",
    "item_skadi", "item_magic_wand",
    "item_orchid", "item_blade_mail",
    "item_travel_boots_2", "item_power_treads",

    "item_pipe", "item_blood_grenade",
    "item_lotus_orb", "item_blood_grenade",
    "item_lotus_orb", "item_magic_wand",
    "item_sheepstick", "item_blood_grenade",
    "item_sheepstick", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local SpectralDagger    = bot:GetAbilityByName('spectre_spectral_dagger')
-- local Desolate          = bot:GetAbilityByName('spectre_desolate')
local Dispersion        = bot:GetAbilityByName('spectre_dispersion')
local ShadowStep        = bot:GetAbilityByName('spectre_shadow_step')
local Haunt             = bot:GetAbilityByName('spectre_haunt')
local Reality           = bot:GetAbilityByName('spectre_reality')

local SpectralDaggerDesire, SpectralDaggerTarget, DaggerType
local DispersionDesire
local ShadowStepDesire, ShadowStepTarget
local HauntDesire
local RealityDesire, RealityLocation

local ShadowStepCastTime = -1
local ShadowStepDuration = 0
local ShadowStepEnemyTarget = nil

local HauntCastTime = -1
local HauntDuration = 0

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    SpectralDagger = bot:GetAbilityByName('spectre_spectral_dagger')
    Dispersion = bot:GetAbilityByName('spectre_dispersion')
    ShadowStep = bot:GetAbilityByName('spectre_shadow_step')
    Haunt = bot:GetAbilityByName('spectre_haunt')
    Reality = bot:GetAbilityByName('spectre_reality')

    RealityDesire, RealityLocation = X.ConsiderReality()
    if RealityDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Reality, RealityLocation)
        return
    end

    ShadowStepDesire, ShadowStepTarget = X.ConsiderShadowStep()
    if ShadowStepDesire > 0
    then
        bot:Action_UseAbilityOnEntity(ShadowStep, ShadowStepTarget)
        ShadowStepCastTime = DotaTime()
        return
    end

    HauntDesire = X.ConsiderHaunt()
    if HauntDesire > 0
    then
        bot:Action_UseAbility(Haunt)
        HauntCastTime = DotaTime()
        return
    end

    SpectralDaggerDesire, SpectralDaggerTarget, DaggerType = X.ConsiderSpectralDagger()
    if SpectralDaggerDesire > 0
    then
        if DaggerType == 'unit'
        then
            bot:Action_UseAbilityOnEntity(SpectralDagger, SpectralDaggerTarget)
        else
            bot:Action_UseAbilityOnLocation(SpectralDagger, SpectralDaggerTarget)
        end

        return
    end

    DispersionDesire = X.ConsiderDispersion()
    if DispersionDesire > 0
    then
        bot:Action_UseAbility(Dispersion)
        return
    end
end

function X.ConsiderSpectralDagger()
    if not J.CanCastAbility(SpectralDagger)
    then
        return BOT_ACTION_DESIRE_NONE, nil, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, SpectralDagger:GetCastRange())
    local nCastPoint = SpectralDagger:GetCastPoint()
    local nRadius = SpectralDagger:GetSpecialValueInt('path_radius')
    local nDamage = SpectralDagger:GetSpecialValueInt('damage')
    local nSpeed = SpectralDagger:GetSpecialValueInt('speed')
    if nSpeed == nil or nSpeed <= 0 then nSpeed = 800 end
    local botTarget = J.GetProperTarget(bot)

    if J.IsStuck(bot)
    then
        return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nCastRange), 'loc'
    end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
            local loc = enemyHero:GetExtrapolatedLocation(nDelay)

            if J.IsInRange(bot, enemyHero, nCastRange / 2 - 150)
            then
                loc = enemyHero:GetLocation()
            end

            return BOT_ACTION_DESIRE_HIGH, loc, 'loc'
        end
    end

    if J.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
		end
	end

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
            end
		end
	end

    if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and J.IsValidHero(nInRangeEnemy[1])
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 1200, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (bot:WasRecentlyDamagedByAnyHero(1.5)))
            then
		        return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1], 'unit'
            end
        end

        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.IsChasingTarget(enemyHero, bot)
            and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                local loc = enemyHero:GetExtrapolatedLocation(nDelay)

                if J.IsInRange(bot, enemyHero, nCastRange / 2 - 150)
                then
                    loc = enemyHero:GetLocation()
                end

                return BOT_ACTION_DESIRE_HIGH, loc, 'loc'
            end
        end
	end

    -- Proactive support Dagger slow to peel for retreating allies
    local nNearbyAllies = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nNearbyAllies)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and J.IsRetreating(allyHero)
        and J.GetHP(allyHero) < 0.55
        and allyHero:WasRecentlyDamagedByAnyHero(2.0)
        then
            for _, enemyHero in pairs(nEnemyHeroes)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsChasingTarget(enemyHero, allyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
                end
            end
        end
    end

    local bSupYieldLane = (J.IsLaning(bot) or J.IsInLaningPhase())
        and not J.IsCore(bot)
        and J.IsThereNonSelfCoreNearby(1200)

    if (J.IsPushing(bot) or J.IsDefending(bot))
    then
        if not bSupYieldLane
        then
            local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)

            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
            and nLocationAoE.count >= 4
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
            end
        end

        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if nLocationAoE.count >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
        end
    end

    if J.IsFarming(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)

        if J.IsAttacking(bot)
        and J.GetMP(bot) > 0.45
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius)
            if nNeutralCreeps ~= nil
            and ((#nNeutralCreeps >= 3 and nLocationAoE.count >= 3)
                or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep() and nLocationAoE.count >= 2))
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            and nLocationAoE.count >= 3
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'loc'
            end
        end
    end

    if J.IsLaning(bot)
    and not bSupYieldLane
	then
        local canKill = 0
        local creepList = {}
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1000, true, BOT_MODE_NONE)

		for _, creep in pairs(nEnemyLaneCreeps)
		do
			if J.IsValid(creep)
			and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
			and creep:GetHealth() <= nDamage
			and J.GetMP(bot) > 0.35
			and not creep:HasModifier('modifier_fountain_glyph')
			then
				return BOT_ACTION_DESIRE_HIGH, creep:GetLocation(), 'loc'
			end

            if J.IsValid(creep)
            and creep:GetHealth() <= nDamage
            and not creep:HasModifier('modifier_fountain_glyph')
            then
                canKill = canKill + 1
                table.insert(creepList, creep)
            end
		end

        if canKill >= 2
        and J.GetMP(bot) > 0.25
        and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList), 'loc'
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'loc'
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'loc'
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, nil
end

function X.ConsiderDispersion()
    if not J.CanCastAbility(Dispersion) then
        return BOT_ACTION_DESIRE_NONE
    end

    local botTarget = J.GetProperTarget(bot)

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 800, true, BOT_MODE_NONE)
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsRetreating(bot)
    and bot:WasRecentlyDamagedByAnyHero(1.5)
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderReality()
    if (Reality == nil or Reality:IsNull() or Reality:IsHidden())
    or not Reality:IsTrained()
    or not J.CanCastAbility(Reality)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    HauntDuration = (Haunt ~= nil and not Haunt:IsNull() and Haunt:GetSpecialValueFloat('duration') or 0)
    ShadowStepDuration = (ShadowStep ~= nil and not ShadowStep:IsNull() and ShadowStep:GetSpecialValueFloat('duration') or 0)

    if DotaTime() < ShadowStepCastTime + ShadowStepDuration
    then
        if ShadowStepEnemyTarget ~= nil
        and J.IsValidTarget(ShadowStepEnemyTarget)
        then
            return BOT_ACTION_DESIRE_HIGH, ShadowStepEnemyTarget:GetLocation()
        end

        for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
        do
            local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
            if (nInRangeEnemy ~= nil and #nInRangeEnemy == 0)
            or (bot:WasRecentlyDamagedByAnyHero(2.5))
            then
                local targetIlu = nil
                local maxDist = 100000

                if J.IsValidHero(allyHero)
                and allyHero:GetUnitName() == 'npc_dota_hero_spectre'
                and (allyHero:IsIllusion()
                    or J.IsSuspiciousIllusion(allyHero))
                and J.IsNotSelf(bot, allyHero)
                then
                    local dist = GetUnitToLocationDistance(allyHero, J.GetEscapeLoc())

                    if dist < maxDist
                    then
                        maxDist = dist
                        targetIlu = allyHero
                    end
                end

                if targetIlu ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, targetIlu:GetLocation()
                end
            end
        end
    end

    if DotaTime() < HauntCastTime + HauntDuration
    then
        for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
        do
            if J.IsValidHero(allyHero)
            and not J.IsSuspiciousIllusion(allyHero)
            and not J.IsMeepoClone(allyHero)
            then
                local allyTarget = allyHero:GetAttackTarget()

                if J.IsGoingOnSomeone(allyHero)
                and not J.IsInRange(bot, allyHero, 1300)
                and not J.IsRetreating(bot)
                and not J.IsGoingOnSomeone(bot)
                and J.IsValidTarget(allyTarget)
                and not J.IsSuspiciousIllusion(allyTarget)
                and not J.IsLocationInChrono(allyTarget:GetLocation())
                and not J.IsLocationInBlackHole(allyTarget:GetLocation())
                and not (GetUnitToLocationDistance(allyTarget, GetAncient(GetOpposingTeam()):GetLocation()) < 200)
                then
                    local nInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)
                    local nTargetInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, false, BOT_MODE_NONE)

                    if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                    and #nInRangeAlly + 1 >= #nTargetInRangeAlly
                    and not (#nInRangeAlly + 1 >= 2 and #nTargetInRangeAlly <= 1)
                    then
                        return BOT_ACTION_DESIRE_HIGH, allyTarget:GetLocation()
                    end
                end
            end

            local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
            if (nInRangeEnemy ~= nil and #nInRangeEnemy == 0)
            or (bot:WasRecentlyDamagedByAnyHero(2.5))
            then
                local targetIlu = nil
                local maxDist = 100000

                if J.IsValidHero(allyHero)
                and allyHero:GetUnitName() == 'npc_dota_hero_spectre'
                and (allyHero:IsIllusion()
                    or J.IsSuspiciousIllusion(allyHero))
                and J.IsNotSelf(bot, allyHero)
                then
                    local dist = GetUnitToLocationDistance(allyHero, J.GetEscapeLoc())

                    if dist < maxDist
                    then
                        maxDist = dist
                        targetIlu = allyHero
                    end
                end

                if targetIlu ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, targetIlu:GetLocation()
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderShadowStep()
    if not J.CanCastAbility(ShadowStep)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    ShadowStepDuration = ShadowStep:GetSpecialValueFloat('duration')
    local nCastRange = J.GetProperCastRange(false, bot, ShadowStep:GetCastRange())

    if J.IsGoingOnSomeone(bot)
    then
        local weakestTarget = J.GetVulnerableWeakestUnit(bot, true, true, nCastRange)

        if J.IsValidTarget(weakestTarget)
        and GetUnitToUnitDistance(bot, weakestTarget) > 600
        and not J.IsSuspiciousIllusion(weakestTarget)
        and not J.IsLocationInChrono(weakestTarget:GetLocation())
        and not J.IsLocationInBlackHole(weakestTarget:GetLocation())
        then
            local nInRangeAlly = J.GetNearbyHeroes(weakestTarget, 1200, true, BOT_MODE_NONE)
            local nTargetInRangeAlly = J.GetNearbyHeroes(weakestTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            and not (#nInRangeAlly >= 2 and #nTargetInRangeAlly <= 1)
            then
                ShadowStepEnemyTarget = weakestTarget
                return BOT_ACTION_DESIRE_HIGH, weakestTarget
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderHaunt()
    if (Haunt == nil or Haunt:IsNull() or not Haunt:IsTrained())
    or not J.CanCastAbility(Haunt)
    or Haunt:IsHidden()
    or J.IsInLaningPhase()
    then
        return BOT_ACTION_DESIRE_NONE
    end

    HauntDuration = Haunt:GetSpecialValueFloat('duration')

    for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
    do
        if J.IsValidHero(allyHero)
        and not J.IsSuspiciousIllusion(allyHero)
        and not J.IsMeepoClone(allyHero)
        then
            local allyTarget = allyHero:GetAttackTarget()

            if J.IsGoingOnSomeone(allyHero)
            and not J.IsInRange(bot, allyHero, 1300)
            and not J.IsRetreating(bot)
            and not J.IsGoingOnSomeone(bot)
            and J.IsValidTarget(allyTarget)
            and not J.IsSuspiciousIllusion(allyTarget)
            and not J.IsLocationInChrono(allyTarget:GetLocation())
            and not J.IsLocationInBlackHole(allyTarget:GetLocation())
            then
                local nInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(allyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and #nInRangeAlly + 1 >= #nTargetInRangeAlly
                and not (#nInRangeAlly + 1 >= 2 and #nTargetInRangeAlly <= 1)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end

            -- Support Haunt scouting/disruption during allied teamfights (breaks blinks & gives global vision)
            if not J.IsCore(bot)
            and allyHero ~= bot
            and J.IsInTeamFight(allyHero, 1200)
            and not J.IsRetreating(bot)
            then
                local nFightEnemies = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)
                if nFightEnemies ~= nil and #nFightEnemies >= 2
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

return X