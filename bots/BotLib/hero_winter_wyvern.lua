local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {--pos4,5
                        ['t25'] = {10, 0},
                        ['t20'] = {10, 0},
                        ['t15'] = {10, 0},
                        ['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{1,2,2,3,2,6,2,1,1,1,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sUtility = {"item_lotus_orb", "item_shivas_guard"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_circlet",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_guardian_greaves",--
	"item_glimmer_cape",--
    "item_force_staff",
    "item_aether_lens",--
    nUtility,--
    "item_aghanims_shard",
    "item_refresher",--
    -- "item_arcane_blink",--
    "item_hurricane_pike",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_circlet",

    "item_magic_wand",
    "item_boots",
    "item_tranquil_boots",
    "item_boots_of_bearing",--
	"item_glimmer_cape",--
    "item_force_staff",
    "item_aether_lens",--
    nUtility,--
    "item_aghanims_shard",
    "item_refresher",--
    -- "item_arcane_blink",--
    "item_hurricane_pike",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = {
    "item_double_tango",
    "item_double_branches",
    "item_circlet",

    "item_magic_wand",
    "item_power_treads",
    "item_witch_blade",
    "item_ultimate_scepter",
    "item_force_staff",
    "item_hurricane_pike",--
    "item_orchid",
    nUtility,--
    "item_black_king_bar",--
    "item_bloodthorn",--
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_skadi",--
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_mid_outfit",
	-- "item_falcon_blade",
    "item_witch_blade",
    "item_ultimate_scepter",
    "item_force_staff",
    "item_hurricane_pike",--
    "item_orchid",
    "item_yasha_and_kaya",--
    -- "item_black_king_bar",--
	"item_bloodthorn",--
    "item_sphere",--
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_skadi",--
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_glimmer_cape", "item_circlet",
	"item_aether_lens", "item_magic_wand",
	"item_hurricane_pike", "item_circlet",
	"item_orchid", "item_wraith_band",
	"item_orchid", "item_magic_wand",
	"item_skadi", "item_witch_blade",
	"item_travel_boots", "item_power_treads",
	"item_travel_boots_2", "item_power_treads",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local ArcticBurn    = bot:GetAbilityByName('winter_wyvern_arctic_burn')
local SplinterBlast = bot:GetAbilityByName('winter_wyvern_splinter_blast')
local ColdEmbrace   = bot:GetAbilityByName('winter_wyvern_cold_embrace')
local WintersCurse  = bot:GetAbilityByName('winter_wyvern_winters_curse')

local ArcticBurnDesire
local SplinterBlastDesire, SplinterBlastTarget
local ColdEmbraceDesire, ColdEmbraceTarget
local WintersCurseDesire, WintersCurseTarget

local botTarget

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	ArcticBurn = bot:GetAbilityByName('winter_wyvern_arctic_burn')
	SplinterBlast = bot:GetAbilityByName('winter_wyvern_splinter_blast')
	ColdEmbrace = bot:GetAbilityByName('winter_wyvern_cold_embrace')
	WintersCurse = bot:GetAbilityByName('winter_wyvern_winters_curse')

    botTarget = J.GetProperTarget(bot)

    WintersCurseDesire, WintersCurseTarget = X.ConsiderWintersCurse()
    if WintersCurseDesire > 0
    then
        bot:Action_UseAbilityOnEntity(WintersCurse, WintersCurseTarget)
        return
    end

    ColdEmbraceDesire, ColdEmbraceTarget = X.ConsiderColdEmbrace()
    if ColdEmbraceDesire > 0
    then
        bot:Action_UseAbilityOnEntity(ColdEmbrace, ColdEmbraceTarget)
        return
    end

    SplinterBlastDesire, SplinterBlastTarget = X.ConsiderSplinterBlast()
    if SplinterBlastDesire > 0
    then
        bot:Action_UseAbilityOnEntity(SplinterBlast, SplinterBlastTarget)
        return
    end

    ArcticBurnDesire = X.ConsiderArcticBurn()
    if ArcticBurnDesire > 0
    then
        bot:Action_UseAbility(ArcticBurn)
        return
    end
end

function X.ConsiderArcticBurn()
    if not J.CanCastAbility(ArcticBurn)
    then
        return BOT_ACTION_DESIRE_NONE
    end

	local nBonusRange = ArcticBurn:GetSpecialValueInt('attack_range_bonus')
	local nAttackRange = bot:GetAttackRange()
    local nNewAttackRange = nAttackRange + nBonusRange

	if not bot:HasScepter()
    then
		if J.IsStuck(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(bot, botTarget, nNewAttackRange)
            and not J.IsSuspiciousIllusion(botTarget)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
			then
                local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
                local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
                and #nInRangeAlly >= #nInRangeEnemy
                then
                    if J.IsInLaningPhase()
                    then
                        if J.IsChasingTarget(bot, botTarget)
                        then
                            return BOT_ACTION_DESIRE_HIGH
                        end
                    else
                        return BOT_ACTION_DESIRE_HIGH
                    end
                end
			end
		end

        if J.IsRetreating(bot)
        then
            local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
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
                        return BOT_ACTION_DESIRE_HIGH
                    end
                end
            end
        end
        if J.IsFarming(bot)
        and J.GetManaAfter(ArcticBurn:GetManaCost()) > 0.35
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nNewAttackRange)
            if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
            and J.IsAttacking(bot)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	else
		if J.IsStuck(bot)
        and ArcticBurn:GetToggleState() == false
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(bot, botTarget, nNewAttackRange)
            and not J.IsSuspiciousIllusion(botTarget)
            and not J.IsDisabled(botTarget)
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
			then
                if ArcticBurn:GetToggleState() == false
                then
                    return BOT_ACTION_DESIRE_HIGH
                else
                    return BOT_ACTION_DESIRE_NONE
                end
			end
		end

        if J.IsInTeamFight(bot, nNewAttackRange)
        then
            local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), nNewAttackRange)
            if realEnemyCount ~= nil and #realEnemyCount >= 1
            then
                if ArcticBurn:GetToggleState() == false
                then
                    return BOT_ACTION_DESIRE_HIGH
                else
                    return BOT_ACTION_DESIRE_NONE
                end
            end
        end

        if J.IsFarming(bot) or J.IsPushing(bot)
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nNewAttackRange)
            local nLaneCreeps = bot:GetNearbyLaneCreeps(nNewAttackRange, true)
            local hasFarmTargets = (nNeutralCreeps ~= nil and #nNeutralCreeps >= 2)
                or (nLaneCreeps ~= nil and #nLaneCreeps >= 3)
            if hasFarmTargets and J.GetMP(bot) > 0.35 and J.IsAttacking(bot)
            then
                if ArcticBurn:GetToggleState() == false
                then
                    return BOT_ACTION_DESIRE_HIGH
                else
                    return BOT_ACTION_DESIRE_NONE
                end
            end
        end

        if J.IsRetreating(bot)
        then
            local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

            if nInRangeEnemy ~= nil and #nInRangeEnemy == 0
            then
                if ArcticBurn:GetToggleState() == true
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end

            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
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
                        if ArcticBurn:GetToggleState() == false
                        then
                            return BOT_ACTION_DESIRE_HIGH
                        else
                            return BOT_ACTION_DESIRE_NONE
                        end
                    end
                end
            end
        end

        if ArcticBurn:GetToggleState() == true
        then
            local nInRangeEnemy = J.GetNearbyHeroes(bot, 1500, true, BOT_MODE_NONE)
            if #nInRangeEnemy <= 0 then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSplinterBlast()
    if not J.CanCastAbility(SplinterBlast)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, SplinterBlast:GetCastRange())
	local nDamage = SplinterBlast:GetSpecialValueInt('damage')
	local nRadius = SplinterBlast:GetSpecialValueInt('split_radius')
    local nManaCost = SplinterBlast:GetManaCost()

    local nEnemyHeroes = J.GetNearbyHeroes(bot, math.min(1600, nCastRange + nRadius), true, BOT_MODE_NONE)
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
            local nTargetInRangeCreeps = enemyHero:GetNearbyCreeps(nRadius, false)
            if nTargetInRangeCreeps ~= nil
            then
                for _, creep in pairs(nTargetInRangeCreeps)
                do
                    if J.IsValid(creep)
                    and J.CanCastOnNonMagicImmune(creep)
                    and J.IsInRange(bot, creep, nCastRange)
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep
                    end
                end
            end

            local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, nRadius, false, BOT_MODE_NONE)
            for _, enemyHero2 in pairs(nTargetInRangeAlly)
            do
                if J.IsValidHero(enemyHero2)
                and J.CanCastOnNonMagicImmune(enemyHero2)
                and J.IsInRange(bot, enemyHero2, nCastRange)
                and J.IsNotSelf(enemyHero, enemyHero2)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero2
                end
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                local nTargetInRangeCreeps = botTarget:GetNearbyCreeps(nRadius, false)
                if nTargetInRangeCreeps ~= nil
                then
                    for _, creep in pairs(nTargetInRangeCreeps)
                    do
                        if J.IsValid(creep)
                        and J.CanCastOnNonMagicImmune(creep)
                        and J.IsInRange(bot, creep, nCastRange)
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep
                        end
                    end
                end

                local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, nRadius, false, BOT_MODE_NONE)
                for _, enemyHero in pairs(nTargetInRangeAlly)
                do
                    if J.IsValidHero(enemyHero)
                    and J.CanCastOnNonMagicImmune(enemyHero)
                    and J.IsInRange(bot, enemyHero, nCastRange)
                    and J.IsNotSelf(botTarget, enemyHero)
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero
                    end
                end
            end
		end
	end

    if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_winter_wyvern_arctic_burn_slow')
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    local nTargetInRangeCreeps = enemyHero:GetNearbyCreeps(nRadius, false)
                    if nTargetInRangeCreeps ~= nil
                    then
                        for _, creep in pairs(nTargetInRangeCreeps)
                        do
                            if J.IsValid(creep)
                            and J.CanCastOnNonMagicImmune(creep)
                            and J.IsInRange(bot, creep, nCastRange)
                            then
                                return BOT_ACTION_DESIRE_HIGH, creep
                            end
                        end
                    end

                    nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, nRadius, false, BOT_MODE_NONE)
                    for _, enemyHero2 in pairs(nTargetInRangeAlly)
                    do
                        if J.IsValidHero(enemyHero2)
                        and J.CanCastOnNonMagicImmune(enemyHero2)
                        and J.IsInRange(bot, enemyHero2, nCastRange)
                        and J.IsNotSelf(enemyHero, enemyHero2)
                        then
                            return BOT_ACTION_DESIRE_HIGH, enemyHero2
                        end
                    end
                end
            end
        end
    end

	local bCore = J.IsCore(bot)
	local bFarmingMode = J.IsFarming(bot)

	if bFarmingMode or J.IsPushing(bot) or J.IsDefending(bot)
	then
        local creepList = {}
        local creepTarget = nil
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(math.min(nCastRange, 1600), true)
        for _, creep in pairs(nEnemyLaneCreeps)
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            then
                if creep:GetHealth() <= nDamage
                then
                    table.insert(creepList, creep)
                end

                if creep:GetHealth() > nDamage
                then
                    creepTarget = creep
                end
            end
        end

        local nManaThreshold = (bCore or bFarmingMode) and 0.25 or 0.4
        local bCanClearWave = bCore or bFarmingMode or not J.IsThereNonSelfCoreNearby(1200)

        if creepTarget ~= nil
        and #creepList >= ((bCore or bFarmingMode) and 2 or 3)
        and J.GetManaAfter(nManaCost) > nManaThreshold
        and bCanClearWave
        then
            return BOT_ACTION_DESIRE_HIGH, creepTarget
        end

        if creepTarget == nil
        and #creepList >= ((bCore or bFarmingMode) and 3 or 4)
        and J.GetManaAfter(nManaCost) > nManaThreshold
        and bCanClearWave
        then
            return BOT_ACTION_DESIRE_HIGH, creepList[1]
        end

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= ((bCore or bFarmingMode) and 3 or 4)
        and J.GetManaAfter(nManaCost) > nManaThreshold
        and bCanClearWave
        then
            return BOT_ACTION_DESIRE_HIGH, creepTarget or nEnemyLaneCreeps[1]
        end

        -- Neutral camp farming (target highest-HP creep so secondary splinters damage the rest)
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(math.min(nCastRange, 1600))
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
        and J.GetManaAfter(nManaCost) > nManaThreshold
        then
            local bestCreep = nil
            local bestScore = 0
            for _, creep in pairs(nNeutralCreeps)
            do
                if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep) then
                    local secondaryHits = 0
                    for _, other in pairs(nNeutralCreeps)
                    do
                        if other ~= creep and J.IsValid(other) and GetUnitToUnitDistance(creep, other) <= nRadius then
                            secondaryHits = secondaryHits + 1
                        end
                    end
                    if secondaryHits >= 1 then
                        local score = secondaryHits * 1000 + creep:GetHealth()
                        if score > bestScore then
                            bestScore = score
                            bestCreep = creep
                        end
                    end
                end
            end
            if bestCreep ~= nil then
                return BOT_ACTION_DESIRE_HIGH, bestCreep
            end
        end

        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 1600, nRadius, 0, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
        and J.Utils.IsValidUnit(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]
        end
	end

    if J.IsLaning(bot)
    then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane then
            local creepList = {}
            local creepTarget = nil
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(math.min(nCastRange, 1600), true)
            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                then
                    if creep:GetHealth() <= nDamage
                    then
                        table.insert(creepList, creep)
                    end

                    if creep:GetHealth() > nDamage
                    then
                        creepTarget = creep
                    end
                end
            end

            -- Secure ranged/siege creep by blasting an adjacent creep within split_radius
            if (bCore and J.GetManaAfter(nManaCost) > 0.30) or (not bCore and J.GetManaAfter(nManaCost) > 0.45) then
                for _, creep in pairs(creepList)
                do
                    if J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) then
                        for _, anchor in pairs(nEnemyLaneCreeps)
                        do
                            if anchor ~= creep and J.IsValid(anchor) and J.CanBeAttacked(anchor)
                            and GetUnitToUnitDistance(anchor, creep) <= nRadius
                            then
                                return BOT_ACTION_DESIRE_HIGH, anchor
                            end
                        end
                    end
                end
            end

            if creepTarget ~= nil
            and #creepList >= (bCore and 2 or 3)
            and J.GetManaAfter(nManaCost) > (bCore and 0.32 or 0.5)
            then
                return BOT_ACTION_DESIRE_HIGH, creepTarget
            end

            if creepTarget == nil
            and #creepList >= (bCore and 3 or 4)
            and J.GetManaAfter(nManaCost) > (bCore and 0.32 or 0.5)
            then
                return BOT_ACTION_DESIRE_HIGH, creepList[1]
            end
        end

        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nCastRange)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.GetManaAfter(nManaCost) > 0.35
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_winter_wyvern_arctic_burn_slow')
            then
                local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
                for _, allyHero in pairs(nInRangeAlly)
                do
                    if J.IsValidHero(allyHero)
                    and (J.IsChasingTarget(enemyHero, allyHero) or enemyHero:GetAttackTarget() == allyHero)
                    and not J.IsSuspiciousIllusion(allyHero)
                    then
                        local nTargetInRangeCreeps = enemyHero:GetNearbyCreeps(nRadius, false)
                        if nTargetInRangeCreeps ~= nil
                        then
                            for _, creep in pairs(nTargetInRangeCreeps)
                            do
                                if J.IsValid(creep)
                                and J.CanCastOnNonMagicImmune(creep)
                                and J.IsInRange(bot, creep, nCastRange)
                                then
                                    return BOT_ACTION_DESIRE_HIGH, creep
                                end
                            end
                        end

                        local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, nRadius, false, BOT_MODE_NONE)
                        for _, enemyHero2 in pairs(nTargetInRangeAlly)
                        do
                            if J.IsValidHero(enemyHero2)
                            and J.CanCastOnNonMagicImmune(enemyHero2)
                            and J.IsInRange(bot, enemyHero2, nCastRange)
                            and J.IsNotSelf(enemyHero, enemyHero2)
                            then
                                return BOT_ACTION_DESIRE_HIGH, enemyHero2
                            end
                        end
                    end
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderColdEmbrace()
    if not J.CanCastAbility(ColdEmbrace)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, ColdEmbrace:GetCastRange())

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and J.IsCore(allyHero)
        and not J.IsSuspiciousIllusion(allyHero)
        and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1600, true, BOT_MODE_NONE)
            for _, enemyHero in pairs(nAllyInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and enemyHero:GetAttackTarget() == allyHero
                and not J.IsSuspiciousIllusion(enemyHero)
                then
                    if (allyHero:HasModifier('modifier_legion_commander_duel') and J.GetHP(allyHero) < 0.25)
                    or allyHero:HasModifier('modifier_enigma_black_hole_pull')
                    or allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    then
                        return BOT_ACTION_DESIRE_HIGH, allyHero
                    end
                end
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, bot:GetCurrentVisionRange())
        and not J.IsSuspiciousIllusion(botTarget)
        then
            local nInRangeAlly2 = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly2 ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly2 >= #nInRangeEnemy
            then
                local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
                -- Core
                for _, allyHero in pairs(nInRangeAlly)
                do
                    if J.IsValidHero(allyHero)
                    and J.GetHP(allyHero) < 0.3
                    and J.IsCore(allyHero)
                    and not J.IsSuspiciousIllusion(allyHero)
                    and not J.IsInEtherealForm(allyHero)
                    and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                    and not allyHero:HasModifier('modifier_necrolyte_sadist_active')
                    then
                        return BOT_ACTION_DESIRE_HIGH, allyHero
                    end
                end

                -- Support
                for _, allyHero in pairs(nInRangeAlly)
                do
                    if J.IsValidHero(allyHero)
                    and J.GetHP(allyHero) < 0.25
                    and not J.IsCore(allyHero)
                    and not J.IsSuspiciousIllusion(allyHero)
                    and not J.IsInEtherealForm(allyHero)
                    and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                    then
                        return BOT_ACTION_DESIRE_HIGH, allyHero
                    end
                end
            end
        end
    end

    if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and J.GetHP(bot) < 0.25
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not bot:HasModifier('modifier_fountain_aura_buff')
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(1))
                then
                    return BOT_ACTION_DESIRE_HIGH, bot
                end
            end
        end
    end

    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and J.GetHP(allyHero) < 0.25
        and not J.IsSuspiciousIllusion(allyHero)
        and not J.IsInEtherealForm(allyHero)
        and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not allyHero:HasModifier('modifier_fountain_aura_buff')
        then
            return BOT_ACTION_DESIRE_HIGH, allyHero
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        then
            if J.GetHP(bot) < 0.2
            then
                return BOT_ACTION_DESIRE_HIGH, bot
            end

            local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
            for _, allyHero in pairs(nInRangeAlly)
            do
                if J.IsValidHero(allyHero)
                and J.GetHP(allyHero) < 0.3
                and not allyHero:IsIllusion()
                and not allyHero:HasModifier('modifier_abaddon_borrowed_time')
                and not allyHero:HasModifier('modifier_dazzle_shallow_grave')
                and not allyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
                and not allyHero:HasModifier('modifier_obsidian_destroyer_astral_imprisonment_prison')
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero
                end
            end
        end
    end

    if J.GetHP(bot) < 0.2
    and not bot:HasModifier('modifier_fountain_aura_buff')
    then
        return BOT_ACTION_DESIRE_HIGH, bot
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderWintersCurse()
    if not J.CanCastAbility(WintersCurse)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

	local nCastRange = J.GetProperCastRange(false, bot, WintersCurse:GetCastRange())
    local nRadius = WintersCurse:GetSpecialValueInt('radius')
    local nDuration = WintersCurse:GetSpecialValueFloat('duration')

    if J.IsInTeamFight(bot, nCastRange + 200)
	then
		local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), nCastRange + 200)

        if realEnemyCount ~= nil and #realEnemyCount >= 3
        then
            local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1000)
            if nInRangeAlly ~= nil and #nInRangeAlly <= #realEnemyCount then
                local nWeakestEnemyHero = J.GetAttackableWeakestUnit( bot, nCastRange, true, true )
                if nWeakestEnemyHero ~= nil then
                    local nInRangeAlly = J.GetNearbyHeroes(nWeakestEnemyHero, 400, true, BOT_MODE_NONE)
                    if nInRangeAlly == nil or #nInRangeAlly <= 0 then
                        if J.IsValidHero(nWeakestEnemyHero)
                        and J.CanCastOnTargetAdvanced(nWeakestEnemyHero)
                        and J.GetHP(nWeakestEnemyHero) >= 0.5
                        and not J.IsSuspiciousIllusion(nWeakestEnemyHero)
                        and not J.IsDisabled(nWeakestEnemyHero)
                        and not nWeakestEnemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                        and not J.IsUnderLongDurationStun(nWeakestEnemyHero) then
                            return BOT_ACTION_DESIRE_HIGH, nWeakestEnemyHero
                        end
                    end
                end
            end
        end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local target = nil
		local dmg = 0

		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), bot:GetCurrentVisionRange())
		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 3
        then
			for _, enemyHero in pairs(nInRangeEnemy)
			do
				if J.IsValidHero(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and J.IsInRange(bot, enemyHero, nCastRange)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and J.GetHP(enemyHero) >= 0.5
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                and not J.IsUnderLongDurationStun(enemyHero) then
					local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 400)
                    local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)
                    local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, nDuration, DAMAGE_TYPE_ALL)

                    if (nInRangeAlly == nil or #nInRangeAlly <= 0)
                    and nTargetInRangeAlly ~= nil
                    and currDmg > dmg
                    then
                        nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
                        if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly >= 2
                        then
                            dmg = currDmg
                            target = enemyHero
                        end
                    end
				end
			end

			if target ~= nil
			then
				return BOT_ACTION_DESIRE_HIGH, target
			end
		end
	end

    if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and J.GetHP(bot) < 0.5
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.GetHP(enemyHero) > 0.5
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not J.IsUnderLongDurationStun(enemyHero)
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2.5))
                and #nInRangeAlly >= 2
                then
                    nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
                    if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly >= 1
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero
                    end
                end
            end
        end
    end

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
        and J.CanCastOnMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and enemyHero:IsChanneling()
        and not J.IsSuspiciousIllusion(enemyHero)
        and J.GetHP(enemyHero) >= 0.4
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not J.IsUnderLongDurationStun(enemyHero)
		then
            local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 400)
            local nInRangeRetreatingAlly = J.GetRetreatingAlliesNearLoc(enemyHero:GetLocation(), 400)
            local nInRangeEnemy = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
            if (nInRangeAlly == nil or #nInRangeAlly <= 0 or #nInRangeRetreatingAlly > 0)
            and nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
		end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X