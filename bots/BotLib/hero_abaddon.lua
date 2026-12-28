local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						{--pos1,2,3
							['t25'] = {10, 0},
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {0, 10},
						},
						{--pos4,5
							['t25'] = {10, 0},
							['t20'] = {0, 10},
							['t15'] = {10, 0},
							['t10'] = {10, 0},
						},
}

local tAllAbilityBuildList = {
						{2,3,2,3,2,6,2,3,3,1,6,1,1,1,6},--pos1,2,3
						{2,3,2,1,2,6,2,1,1,1,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = tAllAbilityBuildList[2]
if sRole == 'pos_1' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_2' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_3' then nAbilityBuildList = tAllAbilityBuildList[1] end

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2])
if sRole == 'pos_1' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_2' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_3' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end

local sRoleItemsBuyList = {}

local sUtility = {"item_lotus_orb", "item_crimson_guard", "item_heavens_halberd"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_orb_of_frost",
    "item_circlet",

    "item_wraith_band",
    "item_magic_wand",
    "item_orb_of_corrosion",
    "item_phase_boots",
    "item_echo_sabre",
    "item_manta",--
    "item_harpoon",--
    "item_black_king_bar",--
    "item_ultimate_scepter",
    "item_skadi",--
    "item_ultimate_scepter_2",
    "item_bloodthorn",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_orb_of_frost",
    "item_circlet",

    "item_bottle",
    "item_magic_wand",
    "item_wraith_band",
    "item_orb_of_corrosion",
    "item_phase_boots",
    "item_echo_sabre",
    "item_manta",--
    "item_ultimate_scepter",
    "item_blink",
    "item_harpoon",--
    "item_black_king_bar",--
    "item_ultimate_scepter_2",
    "item_assault",--
    "item_travel_boots",
    "item_overwhelming_blink",--
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_circlet",

    "item_wraith_band",
    "item_magic_wand",
    "item_phase_boots",
    "item_ultimate_scepter",
    "item_blink",
    "item_vladmir",
    "item_ristuls_devotion",--
    "item_octarine_core",--
    "item_assault",--
    "item_ultimate_scepter_2",
    nUtility,--
    "item_travel_boots",
    "item_overwhelming_blink",--
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_double_branches",
    "item_circlet",

    "item_null_talisman",
    "item_magic_wand",
    "item_arcane_boots",
    "item_vladmir",
    "item_ultimate_scepter",
    "item_blink",--
    "item_glimmer_cape",--
    "item_ristuls_devotion",--
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_sheepstick",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_aghanims_shard",
}

sRoleItemsBuyList['pos_5'] = {
    'item_mage_outfit',
    "item_vladmir",
    "item_glimmer_cape",--
    "item_boots_of_bearing",--
    "item_ultimate_scepter",
    "item_pipe",--
    "item_force_staff",--
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_sheepstick",--
    "item_aghanims_shard",
}


X['sBuyList'] = sRoleItemsBuyList[sRole]


X['sSellList'] = {
    "item_ultimate_scepter",
    "item_quelling_blade",

    "item_blink",
    "item_wraith_band",

    "item_blink",
    "item_bottle",

    "item_vladmir",
    "item_null_talisman",

    "item_ristuls_devotion",
    "item_magic_wand",

    "item_manta",
    "item_wraith_band",

    "item_black_king_bar",
    "item_magic_wand",

    "item_harpoon",
    "item_orb_of_corrosion",

    "item_assault",
    "item_vladmir",

    "item_sheepstick",
    "item_vladmir",

    "item_pipe",
    "item_magic_wand",

    "item_travel_boots",
    "item_phase_boots",

    "item_travel_boots_2",
    "item_phase_boots",

    "item_travel_boots",
    "item_arcane_boots",

    "item_travel_boots_2",
    "item_arcane_boots",
}


if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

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

local MistCoil          = bot:GetAbilityByName( 'abaddon_death_coil' )
local AphoticShield     = bot:GetAbilityByName( 'abaddon_aphotic_shield' )
-- local CurseOfAvernus    = bot:GetAbilityByName( 'abaddon_frostmourne' )
-- local BorrowedTimelocal = bot:GetAbilityByName( 'abaddon_borrowed_time' )

local MistCoilDesire, MistCoilTarget
local AphoticShieldDesire, AphoticShieldTarget

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	MistCoil = bot:GetAbilityByName( 'abaddon_death_coil' )
	AphoticShield = bot:GetAbilityByName( 'abaddon_aphotic_shield' )

    AphoticShieldDesire, AphoticShieldTarget = X.ConsiderAphoticShield()
    if AphoticShieldDesire > 0
    then
        bot:Action_UseAbilityOnEntity(AphoticShield, AphoticShieldTarget)
        return
    end

    MistCoilDesire, MistCoilTarget = X.ConsiderMistCoil()
    if MistCoilDesire > 0 and MistCoilTarget
    then
        bot:Action_UseAbilityOnEntity(MistCoil, MistCoilTarget)
        return
    end
end

function X.ConsiderMistCoil()
    if not J.CanCastAbility(MistCoil)
    then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = MistCoil:GetCastRange()
	local nDamage = MistCoil:GetSpecialValueInt('damage_heal')
	local nSelfDamagePct = MistCoil:GetSpecialValueInt('self_damage_pct')
	local nSelfDamage = math.floor(nDamage * nSelfDamagePct / 100)
    local nDamageType = DAMAGE_TYPE_MAGICAL
    local bHasScepter = bot:HasScepter()
    local nRadius = bHasScepter and MistCoil:GetSpecialValueInt('effect_radius') or 0
    if bHasScepter and (nRadius == nil or nRadius <= 0)
    then
        nRadius = 400
    end
    local bHasBorrowedTime = bot:HasModifier('modifier_abaddon_borrowed_time')
    local bSafeToCast = bHasBorrowedTime or (bot:GetHealth() > nSelfDamage + 120)
    local bCanSaveAlly = bHasBorrowedTime or (bot:GetHealth() > nSelfDamage + 40)
    local botTarget = J.GetProperTarget(bot)
    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)

    if nAllyHeroes ~= nil
    then
        for _, allyHero in pairs(nAllyHeroes)
        do
            if J.IsValidHero(allyHero)
            and J.IsNotSelf(bot, allyHero)
            and J.IsInRange(bot, allyHero, nCastRange)
            and not allyHero:IsInvulnerable()
            and not allyHero:IsIllusion()
            and allyHero:CanBeSeen()
            then
                if bCanSaveAlly
                and (allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    or allyHero:HasModifier('modifier_enigma_black_hole_pull'))
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero
                end

                if not allyHero:HasModifier('modifier_legion_commander_press_the_attack')
                then
                    if bCanSaveAlly
                    and ((J.IsRetreating(allyHero) and J.GetHP(allyHero) < 0.6)
                        or J.GetHP(allyHero) < 0.35)
                    then
                        return BOT_ACTION_DESIRE_HIGH, allyHero
                    end

                    if bSafeToCast
                    and J.IsGoingOnSomeone(allyHero)
                    then
                        local allyTarget = allyHero:GetAttackTarget()

                        if J.IsValidHero(allyTarget)
                        and allyHero:IsFacingLocation(allyTarget:GetLocation(), 30)
                        and J.IsInRange(allyHero, allyTarget, 600)
                        and J.GetHP(allyHero) < 0.8
                        then
                            return BOT_ACTION_DESIRE_HIGH, allyHero
                        end
                    end
                end
            end
        end
    end

    if bSafeToCast and nEnemyHeroes ~= nil
    then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local nKillDamage = enemyHero:GetActualIncomingDamage(nDamage, nDamageType)
                if bHasScepter and not enemyHero:IsAttackImmune()
                then
                    nKillDamage = nKillDamage + enemyHero:GetActualIncomingDamage(bot:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL)
                end

                if nKillDamage >= enemyHero:GetHealth()
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

    if bHasScepter and bSafeToCast
    then
        if nEnemyHeroes ~= nil
        then
            local bestEnemyTarget = nil
            local bestEnemyCount = 0
            for _, enemyHero in pairs(nEnemyHeroes)
            do
                if J.IsValidHero(enemyHero)
                and J.IsInRange(bot, enemyHero, nCastRange)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                then
                    local nNearEnemies = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
                    local nValidCount = 0
                    for _, nearEnemy in pairs(nNearEnemies)
                    do
                        if J.IsValidHero(nearEnemy)
                        and J.CanCastOnNonMagicImmune(nearEnemy)
                        then
                            nValidCount = nValidCount + 1
                        end
                    end

                    if nValidCount > bestEnemyCount
                    then
                        bestEnemyCount = nValidCount
                        bestEnemyTarget = enemyHero
                    end
                end
            end

            if bestEnemyTarget ~= nil and bestEnemyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, bestEnemyTarget
            end
        end

        if nAllyHeroes ~= nil
        then
            local bestAllyTarget = nil
            local bestAllyCount = 0
            for _, allyHero in pairs(nAllyHeroes)
            do
                if J.IsValidHero(allyHero)
                and J.IsNotSelf(bot, allyHero)
                and J.IsInRange(bot, allyHero, nCastRange)
                and not allyHero:IsInvulnerable()
                and not allyHero:IsIllusion()
                and allyHero:CanBeSeen()
                then
                    local nNearAllies = J.GetAlliesNearLoc(allyHero:GetLocation(), nRadius)
                    local nInjuredCount = 0
                    for _, nearAlly in pairs(nNearAllies)
                    do
                        if J.IsValidHero(nearAlly)
                        and not nearAlly:IsInvulnerable()
                        and not nearAlly:IsIllusion()
                        and J.GetHP(nearAlly) < 0.85
                        then
                            nInjuredCount = nInjuredCount + 1
                        end
                    end

                    if nInjuredCount > bestAllyCount
                    then
                        bestAllyCount = nInjuredCount
                        bestAllyTarget = allyHero
                    end
                end
            end

            if bestAllyTarget ~= nil and bestAllyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, bestAllyTarget
            end
        end
    end

    if bSafeToCast and J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if bSafeToCast
    and not J.IsRetreating(bot)
    and nEnemyHeroes ~= nil
    and J.IsValidHero(nEnemyHeroes[1])
    and J.IsInRange(bot, nEnemyHeroes[1], nCastRange)
    and J.GetHP(bot) > 0.6
    and J.GetMP(bot) > 0.25
	then
        if J.CanCastOnNonMagicImmune(nEnemyHeroes[1])
        and J.CanCastOnTargetAdvanced(nEnemyHeroes[1])
        and not J.IsSuspiciousIllusion(nEnemyHeroes[1])
        and not J.IsDisabled(nEnemyHeroes[1])
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]
        end
	end

    local bCore = J.IsCore(bot)
    local bFarmingMode = J.IsFarming(bot)

    if bSafeToCast and J.IsLaning(bot)
    then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane
        and ((bCore and J.GetMP(bot) > 0.30) or (not bCore and J.GetMP(bot) > 0.50))
        and (bot:HasModifier('modifier_abaddon_aphotic_shield') or J.GetHP(bot) > 0.60)
        then
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            for _, creep in pairs(nEnemyLaneCreeps or {})
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
                and J.CanKillTarget(creep, nDamage, nDamageType)
                then
                    return BOT_ACTION_DESIRE_HIGH, creep
                end
            end
        end
    end

    if bSafeToCast and (bFarmingMode or J.IsPushing(bot))
    and J.GetMP(bot) > ((bCore or bFarmingMode) and 0.30 or 0.45)
    and (bot:HasModifier('modifier_abaddon_aphotic_shield') or J.GetHP(bot) > 0.68)
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        for _, creep in pairs(nEnemyLaneCreeps or {})
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
            and J.CanKillTarget(creep, nDamage, nDamageType)
            then
                return BOT_ACTION_DESIRE_MODERATE, creep
            end
        end

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        local strongestCreep = nil
        local maxHP = 0
        for _, creep in pairs(nNeutralCreeps or {})
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not J.IsRoshan(creep)
            and creep:GetHealth() > maxHP
            then
                maxHP = creep:GetHealth()
                strongestCreep = creep
            end
        end
        if strongestCreep ~= nil and maxHP >= 200
        then
            return BOT_ACTION_DESIRE_MODERATE, strongestCreep
        end
    end

    if bSafeToCast and J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if bSafeToCast and J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderAphoticShield()
    if not J.CanCastAbility(AphoticShield)
    then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange  = AphoticShield:GetCastRange()
    local botTarget = J.GetProperTarget(bot)

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
	do
        if J.IsValidHero(allyHero)
        and not allyHero:IsInvulnerable()
        and not allyHero:IsIllusion()
        and (allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            or allyHero:HasModifier('modifier_enigma_black_hole_pull')
            or allyHero:HasModifier('modifier_legion_commander_duel'))
        then
            return BOT_ACTION_DESIRE_HIGH, allyHero
        end

        if J.IsValidHero(allyHero)
        and J.IsDisabled(allyHero)
        and not allyHero:IsMagicImmune()
		and not allyHero:IsInvulnerable()
        and not allyHero:IsIllusion()
        then
            return BOT_ACTION_DESIRE_HIGH, allyHero
        end

		if J.IsValidHero(allyHero)
        and not allyHero:HasModifier('modifier_abaddon_aphotic_shield')
        and not allyHero:HasModifier('modifier_item_solar_crest_armor_addition')
		and not allyHero:IsMagicImmune()
		and not allyHero:IsInvulnerable()
        and not allyHero:IsIllusion()
        and J.IsNotSelf(bot, allyHero)
		then
            local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 800, true, BOT_MODE_NONE)

            if J.IsRetreating(allyHero)
            and allyHero:WasRecentlyDamagedByAnyHero(1.6)
            and not allyHero:IsIllusion()
            then
                if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
                and J.IsValidHero(nAllyInRangeEnemy[1])
                and J.IsInRange(allyHero, nAllyInRangeEnemy[1], 400)
                and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
                and J.IsRunning(allyHero)
                and nAllyInRangeEnemy[1]:IsFacingLocation(allyHero:GetLocation(), 30)
                and not J.IsDisabled(nAllyInRangeEnemy[1])
                and not J.IsTaunted(nAllyInRangeEnemy[1])
                and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_legion_commander_duel')
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero
                end
            end

			if J.IsGoingOnSomeone(allyHero)
			then
				local allyTarget = allyHero:GetAttackTarget()

				if J.IsValidHero(allyTarget)
				and J.IsInRange(allyHero, allyTarget, allyHero:GetAttackRange())
                and not J.IsSuspiciousIllusion(allyTarget)
                and not allyTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not allyTarget:HasModifier('modifier_enigma_black_hole_pull')
                and not allyTarget:HasModifier('modifier_necrolyte_reapers_scythe')
				then
                    local nAllInRangeAlly = J.GetNearbyHeroes(allyHero, 800, false, BOT_MODE_NONE)
                    local nTargetInRangeAlly = J.GetNearbyHeroes(allyTarget, 800, false, BOT_MODE_NONE)

                    if nAllInRangeAlly ~= nil and  nTargetInRangeAlly ~= nil
                    and #nAllInRangeAlly >= #nTargetInRangeAlly
                    then
                        return BOT_ACTION_DESIRE_HIGH, allyHero
                    end
				end
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
    then
		local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1000, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                if J.IsValidHero(nInRangeAlly[1])
                and J.IsInRange(bot, nInRangeAlly[1], nCastRange)
                and J.IsCore(nInRangeAlly[1])
                and not nInRangeAlly[1]:HasModifier('modifier_abaddon_aphotic_shield')
                and not nInRangeAlly[1]:IsMagicImmune()
                and not nInRangeAlly[1]:IsInvulnerable()
                and not nInRangeAlly[1]:IsIllusion()
                then
                    return BOT_ACTION_DESIRE_HIGH, nInRangeAlly[1]
                end

                if not bot:HasModifier('modifier_abaddon_aphotic_shield')
                and not bot:HasModifier("modifier_abaddon_borrowed_time")
                then
                    return BOT_ACTION_DESIRE_MODERATE, bot
                end
            end
	    end

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeAlly == 0 and #nInRangeEnemy >= 1
        and J.IsValidHero(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], 500)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        and not bot:HasModifier('modifier_abaddon_aphotic_shield')
        and not bot:HasModifier("modifier_abaddon_borrowed_time")
        then
            return BOT_ACTION_DESIRE_MODERATE, bot
        end
    end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        and not nInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
        and not nInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not nInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (J.GetHP(bot) < 0.55 and bot:WasRecentlyDamagedByAnyHero(2)))
            then
                return BOT_ACTION_DESIRE_HIGH, bot
            end
        end
    end

    local bCore = J.IsCore(bot)
    local bFarmingMode = J.IsFarming(bot)

    if J.IsLaning(bot)
    and not bot:HasModifier('modifier_abaddon_aphotic_shield')
    and not bot:HasModifier('modifier_abaddon_borrowed_time')
    then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane and bCore and J.GetMP(bot) > 0.35
        then
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(500, true)
            if (nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3 and J.IsAttacking(bot))
            or bot:WasRecentlyDamagedByAnyHero(1.5)
            then
                return BOT_ACTION_DESIRE_MODERATE, bot
            end
        end
    end

    if (bFarmingMode or J.IsPushing(bot) or J.IsDefending(bot))
    and not bot:HasModifier('modifier_abaddon_aphotic_shield')
    and not bot:HasModifier('modifier_abaddon_borrowed_time')
    and J.GetMP(bot) > ((bCore or bFarmingMode) and 0.28 or 0.45)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(600)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, bot
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2 and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_MODERATE, bot
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            local weakestAlly = J.GetAttackableWeakestUnit(bot, nCastRange, true, false)

            if weakestAlly ~= nil
            and not weakestAlly:HasModifier('modifier_abaddon_aphotic_shield')
            then
                return BOT_ACTION_DESIRE_HIGH, weakestAlly
            end
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            local weakestAlly = J.GetAttackableWeakestUnit(bot, nCastRange, true, false)

            if weakestAlly ~= nil
            and not weakestAlly:HasModifier('modifier_abaddon_aphotic_shield')
            then
                return BOT_ACTION_DESIRE_HIGH, weakestAlly
            end
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end

return X