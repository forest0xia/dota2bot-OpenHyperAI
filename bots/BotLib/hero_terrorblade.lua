local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {0, 10},
						['t20'] = {10, 0},
						['t15'] = {0, 10},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{1,3,3,2,2,2,2,6,3,3,6,1,1,1,6},--pos1
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--support (pos4/5: Reflection max + lvl 6 Sunder save)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
    "item_double_branches",
	"item_quelling_blade",
	"item_slippers",
	"item_circlet",
	
    "item_wraith_band",
    "item_magic_wand",
    "item_power_treads",
    "item_dragon_lance",
    "item_manta",--
    "item_aghanims_shard",
    "item_skadi",--
    "item_black_king_bar",--
    "item_greater_crit",--
    "item_butterfly",--
    "item_force_staff",
    "item_hurricane_pike",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_stick",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_ancient_janggo",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_aghanims_shard",
	"item_boots_of_bearing",--
	"item_solar_crest",--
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
	"item_solar_crest",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_manta", "item_quelling_blade",
	"item_skadi", "item_wraith_band",
	"item_black_king_bar", "item_magic_wand",
	"item_butterfly", "item_power_treads",

	"item_solar_crest", "item_blood_grenade",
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

	if Minion.IsValidUnit( hMinionUnit )
	then
		if J.IsValidHero(hMinionUnit) and hMinionUnit:IsIllusion()
		then
			Minion.IllusionThink( hMinionUnit )
		end
	end

end

local Reflection    = bot:GetAbilityByName( "terrorblade_reflection" )
local ConjureImage  = bot:GetAbilityByName( "terrorblade_conjure_image" )
local Metamorphosis = bot:GetAbilityByName( "terrorblade_metamorphosis" )
local DemonZeal     = bot:GetAbilityByName( "terrorblade_demon_zeal" )
local TerrorWave    = bot:GetAbilityByName( "terrorblade_terror_wave" )
local Sunder        = bot:GetAbilityByName( "terrorblade_sunder" )

local ReflectionDesire, ReflectionLocation
local ConjureImageDesire
local MetamorphosisDesire
local DemonZealDesire
local TerrorWaveDesire
local SunderDesire, SunderTarget

function X.SkillsComplement()

    if J.CanNotUseAbility(bot) then return end

    Reflection = bot:GetAbilityByName( "terrorblade_reflection" )
    ConjureImage = bot:GetAbilityByName( "terrorblade_conjure_image" )
    Metamorphosis = bot:GetAbilityByName( "terrorblade_metamorphosis" )
    DemonZeal = bot:GetAbilityByName( "terrorblade_demon_zeal" )
    TerrorWave = bot:GetAbilityByName( "terrorblade_terror_wave" )
    Sunder = bot:GetAbilityByName( "terrorblade_sunder" )

	SunderDesire, SunderTarget = X.ConsiderSunder()
    if (SunderDesire > 0)
	then
		bot:Action_UseAbilityOnEntity(Sunder, SunderTarget)
		return
	end

	ReflectionDesire, ReflectionLocation = X.ConsiderReflection()
	if (ReflectionDesire > 0)
	then
		bot:Action_UseAbilityOnLocation(Reflection, ReflectionLocation)
		return
	end

	ConjureImageDesire = X.ConsiderConjureImage()
	if (ConjureImageDesire > 0)
	then
		bot:Action_UseAbility(ConjureImage)
		return
	end

	TerrorWaveDesire = X.ConsiderTerrorWave()
    if (TerrorWaveDesire > 0)
	then
		bot:Action_UseAbility(TerrorWave)
		return
	end

	MetamorphosisDesire = X.ConsiderMetamorphosis()
	if (MetamorphosisDesire > 0)
	then
        bot:Action_UseAbility(Metamorphosis)
		return
	end

    DemonZealDesire = X.ConsiderDemonZeal()
	if (DemonZealDesire > 0)
	then
		bot:Action_UseAbility(DemonZeal)
		return
	end
end

function X.ConsiderReflection()
	if not J.CanCastAbility(Reflection)
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius = Reflection:GetSpecialValueInt('range')
	local nCastRange = Reflection:GetCastRange()
	local nCastPoint = Reflection:GetCastPoint()
	local botTarget = J.GetProperTarget(bot)

	if J.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

		if nLocationAoE.count >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 200, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and not J.IsSuspiciousIllusion(botTarget)
		and nInRangeAlly ~= nil and nInRangeEnemy
		and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 200, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and ((#nInRangeEnemy > #nInRangeAlly)
			or (J.GetHP(bot) < 0.6 and bot:WasRecentlyDamagedByAnyHero(2)))
		and J.IsValidHero(nInRangeEnemy[1])
		and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not J.IsDisabled(nInRangeEnemy[1])
		then
			return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetLocation()
		end
	end

	local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
	for _, allyHero in pairs(nAllyHeroes)
	do
		local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

		if (J.IsRetreating(allyHero)
			and J.GetHP(allyHero) < 0.6
			and allyHero:WasRecentlyDamagedByAnyHero(2.5))
		and J.IsValidHero(nAllyInRangeEnemy[1])
		and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
		and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
		and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
		and not J.IsDisabled(nAllyInRangeEnemy[1])
		then
			return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderConjureImage()
	if not J.CanCastAbility(ConjureImage)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nMana = bot:GetMana() / bot:GetMaxMana()
	local botTarget = J.GetProperTarget(bot)

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,600, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, bot:GetAttackRange() + 50)
		and not J.IsInEtherealForm(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,600, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and ((#nInRangeEnemy > #nInRangeAlly)
			or (J.GetHP(bot) < 0.5 and bot:WasRecentlyDamagedByAnyHero(2)))
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	local bSupYieldLane = (J.IsLaning(bot) or J.IsInLaningPhase())
		and not J.IsCore(bot)
		and J.IsThereNonSelfCoreNearby(1200)

	if (J.IsDefending(bot) or J.IsPushing(bot))
	and not bSupYieldLane
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(700, true)
		local nEnemyTowers = bot:GetNearbyTowers(700, true)

		if ((nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3)
			or (nEnemyTowers ~= nil and #nEnemyTowers >= 1))
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsFarming(bot)
	and nMana > 0.4
	then
		if J.IsValid(botTarget)
		and J.CanBeAttacked(botTarget)
		and botTarget:IsCreep()
		then
			return BOT_ACTION_DESIRE_HIGH
		end
    end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, bot:GetAttackRange())
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, bot:GetAttackRange())
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderMetamorphosis()
	if not J.CanCastAbility(Metamorphosis)
	or bot:HasModifier('modifier_terrorblade_metamorphosis')
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = bot:GetAttackRange() + Metamorphosis:GetSpecialValueInt('bonus_range')
	local botTarget = J.GetProperTarget(bot)

	if J.IsInTeamFight(bot, 1200)
	then
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nRadius + 150, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		-- and J.IsCore(botTarget)
		and not J.IsSuspiciousIllusion(botTarget)
		and not J.IsInEtherealForm(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
		and nInRangeAlly ~= nil and nInRangeEnemy
		and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		and DotaTime() < 30 * 60
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSunder()
	if not J.CanCastAbility(Sunder)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = Sunder:GetCastRange()

	local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
	local nSunderTarget = J.GetMostHPPercent(nEnemyHeroes, false)

	if J.GetHP(bot) < 0.35
	and J.IsValidHero(nSunderTarget)
	and J.CanCastOnTargetAdvanced(nSunderTarget)
	and J.GetHP(nSunderTarget) > J.GetHP(bot) + 0.2
	and not J.IsSuspiciousIllusion(nSunderTarget)
	and not nSunderTarget:HasModifier('modifier_necrolyte_reapers_scythe')
	then
		return BOT_ACTION_DESIRE_HIGH, nSunderTarget
	end

	-- Proactive ally-save Sunder: sacrifice own high HP to save a dying allied hero (prioritizing cores)
	if J.GetHP(bot) > 0.55
	then
		local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
		local hSaveAlly = nil
		local nLowestHP = 0.28
		for _, allyHero in pairs(nAllyHeroes)
		do
			if J.IsValidHero(allyHero)
			and allyHero ~= bot
			and not allyHero:IsIllusion()
			and not J.IsSuspiciousIllusion(allyHero)
			and not allyHero:IsMagicImmune()
			and not allyHero:IsInvulnerable()
			and J.GetHP(allyHero) < nLowestHP
			and J.GetHP(bot) > J.GetHP(allyHero) + 0.30
			and allyHero:WasRecentlyDamagedByAnyHero(2.0)
			and not allyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not allyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not allyHero:HasModifier('modifier_abaddon_borrowed_time')
			then
				if hSaveAlly == nil or J.IsCore(allyHero) or J.GetHP(allyHero) < J.GetHP(hSaveAlly)
				then
					hSaveAlly = allyHero
					nLowestHP = J.GetHP(allyHero)
				end
			end
		end

		if hSaveAlly ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, hSaveAlly
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderDemonZeal()
    if (DemonZeal == nil or DemonZeal:IsNull() or not DemonZeal:IsTrained())
	or not J.CanCastAbility(DemonZeal)
	then
		return BOT_ACTION_DESIRE_NONE
	end

    local nHealthCost = bot:GetHealth() * (DemonZeal:GetSpecialValueFloat('health_cost_pct') / 100)
    local nRadius = bot:GetAttackRange() + 300
	local botTarget = J.GetProperTarget(bot)

	if (((bot:GetHealth() - nHealthCost) / bot:GetMaxHealth()) > 0.5)
	and not bot:HasModifier('modifier_terrorblade_metamorphosis')
	and not bot:HasModifier('modifier_terrorblade_metamorphosis_transform')
	then
		if J.IsInTeamFight(bot, 1200)
		then
			local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

			if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end

		if J.IsGoingOnSomeone(bot)
		then
			local nInRangeAlly = J.GetNearbyHeroes(bot,nRadius + 150, false, BOT_MODE_NONE)
			local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

			if J.IsValidTarget(botTarget)
			and J.IsInRange(bot, botTarget, nRadius)
			-- and J.IsCore(botTarget)
			and not J.IsSuspiciousIllusion(botTarget)
			and not J.IsInEtherealForm(botTarget)
			and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
			and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
			and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
			and nInRangeAlly ~= nil and nInRangeEnemy
			and #nInRangeAlly >= #nInRangeEnemy
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderTerrorWave()
	if not bot:HasScepter()
    or not J.CanCastAbility(TerrorWave)
	or bot:HasModifier('modifier_terrorblade_metamorphosis')
	or bot:HasModifier('modifier_terrorblade_metamorphosis_transform')
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = bot:GetAttackRange() + (Metamorphosis ~= nil and not Metamorphosis:IsNull() and Metamorphosis:GetSpecialValueInt('bonus_range') or 0)
	local botTarget = J.GetProperTarget(bot)

	if J.IsInTeamFight(bot, 1200)
	then
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nRadius + 150, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		-- and J.IsCore(botTarget)
		and not J.IsSuspiciousIllusion(botTarget)
		and not J.IsInEtherealForm(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
		and nInRangeAlly ~= nil and nInRangeEnemy
		and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		and DotaTime() < 30 * 60
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

return X