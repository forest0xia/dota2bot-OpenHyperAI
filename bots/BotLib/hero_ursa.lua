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
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{3,1,3,2,3,6,3,2,2,2,6,1,1,1,6},--pos1
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--support (pos4/5: Earthshock slow max first)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_quelling_blade",
	"item_magic_wand",
	"item_phase_boots",
	"item_bfury",--
	"item_blink",
	"item_basher",
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_abyssal_blade",--
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_satanic",--
	"item_swift_blink",--
	"item_moon_shard",
	"item_travel_boots",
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
	"item_glimmer_cape",--
	"item_spirit_vessel",--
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
	"item_solar_crest",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_black_king_bar",
	"item_magic_wand",

	"item_travel_boots",
	"item_phase_boots",

	"item_pipe",
	"item_blood_grenade",

	"item_solar_crest",
	"item_blood_grenade",

	"item_lotus_orb",
	"item_blood_grenade",

	"item_lotus_orb",
	"item_magic_wand",

	"item_sheepstick",
	"item_blood_grenade",

	"item_sheepstick",
	"item_magic_wand",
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

local Earthshock    = bot:GetAbilityByName( "ursa_earthshock" )
local Overpower     = bot:GetAbilityByName( "ursa_overpower" )
local Enrage        = bot:GetAbilityByName( "ursa_enrage" )

local EarthshockDesire
local OverpowerDesire
local EnrageDesire

function X.SkillsComplement()
	Earthshock = bot:GetAbilityByName( "ursa_earthshock" )
	Overpower = bot:GetAbilityByName( "ursa_overpower" )
	Enrage = bot:GetAbilityByName( "ursa_enrage" )

	if bot:IsAlive()
	and bot:HasScepter()
	and bot:IsStunned()
	and not bot:IsSilenced()
	and not bot:IsHexed()
	and not bot:IsInvulnerable()
	and J.CanCastAbility(Enrage)
	and (J.GetHP(bot) < 0.70 or bot:WasRecentlyDamagedByAnyHero(1.5))
	and (#(J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE) or {}) >= 1 or J.IsDoingRoshan(bot))
	then
		bot:Action_UseAbility(Enrage)
		return
	end

	if J.CanNotUseAbility(bot) then return end

	EnrageDesire = X.ConsiderEnrage()
    if EnrageDesire > 0
	then
		bot:Action_UseAbility(Enrage)
		return
	end

	OverpowerDesire = X.ConsiderOverpower()
	if OverpowerDesire > 0
	then
		bot:Action_UseAbility(Overpower)
		return
	end

	EarthshockDesire = X.ConsiderEarthshock()
	if EarthshockDesire > 0
	then
		bot:Action_UseAbility(Earthshock)
		return
	end
end

function X.ConsiderEarthshock()
	if not J.CanCastAbility(Earthshock)
	or bot._ursaPrechargingRosh
	or (J.IsDoingRoshan(bot) and bot:HasModifier('modifier_ursa_overpower'))
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = (Earthshock ~= nil and not Earthshock:IsNull() and Earthshock:GetSpecialValueInt('shock_radius') or 0)
	local nHopDistance = (Earthshock ~= nil and not Earthshock:IsNull() and Earthshock:GetSpecialValueInt('hop_distance') or 0)
	local nLeapRange = bot:IsRooted() and nRadius or (nRadius + math.max(0, nHopDistance - 50))
	local nLeapDuration = (Earthshock ~= nil and not Earthshock:IsNull() and Earthshock:GetSpecialValueFloat('hop_duration') or 0)
	if nLeapDuration == nil or nLeapDuration <= 0 then nLeapDuration = 0.25 end
	local nDamage = (Earthshock ~= nil and not Earthshock:IsNull() and Earthshock:GetAbilityDamage() or 0)
	local nMana = bot:GetMana() / bot:GetMaxMana()
	local botTarget = J.GetProperTarget(bot)

	local nEnemyHeroes = J.GetNearbyHeroes(bot, nLeapRange, true, BOT_MODE_NONE)
	local nEnemyTowers = bot:GetNearbyTowers(nRadius * 2, true)

	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and J.IsInRange(bot, enemyHero, nLeapRange)
		and not J.IsSuspiciousIllusion(enemyHero)
		and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
		and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
		then
			if bot:IsFacingLocation(enemyHero:GetExtrapolatedLocation(nLeapDuration), 15)
			then
				local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, nRadius + 100, true, BOT_MODE_NONE)

				if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly <= 1
				and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
				then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nRadius + 200, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nLeapRange)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not bot:HasModifier('modifier_ursa_earthshock_move')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		then
			if bot:IsFacingLocation(botTarget:GetExtrapolatedLocation(nLeapDuration), 15)
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nRadius * 2.5, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius * 2, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and ((#nInRangeEnemy > #nInRangeAlly)
			or (J.GetHP(bot) < 0.55 and bot:WasRecentlyDamagedByAnyHero(2.5)))
		and J.IsValidHero(nInRangeEnemy[1])
		and J.IsInRange(bot, nInRangeEnemy[1], nRadius)
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not J.IsDisabled(nInRangeEnemy[1])
		and not J.IsRealInvisible(bot)
		then
			if bot:IsFacingLocation(J.GetEscapeLoc(), 30)
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	-- Proactive support Earthshock slow peel for retreating ally
	local nNearbyAllies = J.GetNearbyHeroes(bot, nRadius + 300, false, BOT_MODE_NONE)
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
				and J.IsInRange(bot, enemyHero, nRadius)
				and J.IsChasingTarget(enemyHero, allyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				and not J.IsDisabled(enemyHero)
				then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
	end

	-- Farming AoE Earthshock on neutral camps (trust Desire layer for pos 1-5)
	if J.IsFarming(bot)
	and nMana > 0.45
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 3
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	local bSupYieldLane = (J.IsLaning(bot) or J.IsInLaningPhase())
		and not J.IsCore(bot)
		and J.IsThereNonSelfCoreNearby(1200)

	if J.IsLaning(bot)
	and nEnemyHeroes ~= nil and nEnemyTowers ~= nil
	and #nEnemyHeroes == 0 and #nEnemyTowers == 0
	then
		if not bSupYieldLane
		then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
			for _, creep in pairs(nEnemyLaneCreeps)
			do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
				and bot:IsFacingLocation(creep:GetLocation(), 15)
				then
					if J.WillKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL, nLeapDuration)
					then
						bot:SetTarget(creep)
						return BOT_ACTION_DESIRE_HIGH
					end
				end
			end
		end

		if nMana > 0.89
		and bot:DistanceFromFountain() > 100
		and bot:DistanceFromFountain() < 6000
		then
			local nLane = bot:GetAssignedLane()
			local nLaneFrontLocation = GetLaneFrontLocation(GetTeam(), nLane, 0)
			local nDistFromLane = GetUnitToLocationDistance(bot, nLaneFrontLocation)

			if nDistFromLane > 1600
			then
				local loc = J.Site.GetXUnitsTowardsLocation(bot, nLaneFrontLocation, nRadius)

				if IsLocationPassable(loc)
				and bot:IsFacingLocation(loc, 30)
				then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderOverpower()
	if not J.CanCastAbility(Overpower)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nAttackRange = bot:GetAttackRange()
	local nMana = bot:GetMana() / bot:GetMaxMana()
	local botTarget = J.GetProperTarget(bot)

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nAttackRange * 3, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nAttackRange * 2, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nAttackRange * 2)
		and bot:IsFacingLocation(botTarget:GetLocation(), 30)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_aphotic_shield')
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	local bSupYieldLane = (J.IsLaning(bot) or J.IsInLaningPhase())
		and not J.IsCore(bot)
		and J.IsThereNonSelfCoreNearby(1200)

	if J.IsPushing(bot)
	and not bSupYieldLane
	and nMana > 0.45
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nAttackRange, true)
		local nEnemyTowers = bot:GetNearbyTowers(600, true)

		if (nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3)
		or (nEnemyTowers ~= nil and #nEnemyTowers >= 1)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsFarming(bot)
	and nMana > 0.25
	then
		local nCreeps = bot:GetNearbyNeutralCreeps(400)

		if nCreeps ~= nil and #nCreeps >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsDoingRoshan(bot)
	and not bot:HasModifier('modifier_ursa_overpower')
	then
		if J.IsRoshan(botTarget)
		or GetUnitToLocationDistance(bot, J.GetCurrentRoshanLocation()) <= 650
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsDoingTormentor(bot) then
		if J.IsTormentor(botTarget)
        and J.IsInRange(botTarget, bot, 600)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderEnrage()
	if not J.CanCastAbility(Enrage)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nAttackRange = bot:GetAttackRange()
	local botTarget = J.GetProperTarget(bot)

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,600, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nAttackRange + 75)
		and not J.IsSuspiciousIllusion(botTarget)
		and not J.IsDisabled(botTarget)
		and not bot:IsMagicImmune()
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		then
			if bot:WasRecentlyDamagedByAnyHero(1)
			and J.GetHP(bot) < 0.75
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if J.IsRetreating(bot)
	then
		if J.GetHP(bot) < 0.3 and bot:WasRecentlyDamagedByAnyHero(1) then
			return BOT_ACTION_DESIRE_HIGH
		end

		local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,600, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and ((#nInRangeEnemy > #nInRangeAlly)
			or (J.GetHP(bot) < 0.5 and bot:WasRecentlyDamagedByAnyHero(1.5)))
		and J.IsValidHero(nInRangeEnemy[1])
		and J.IsInRange(bot, nInRangeEnemy[1], nAttackRange + 100)
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not J.IsDisabled(nInRangeEnemy[1])
		and not bot:IsMagicImmune()
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsFarming(bot)
	and J.GetHP(bot) < 0.25
	then
		if J.IsValid(botTarget)
		and botTarget:IsCreep()
		and J.IsInRange(bot, botTarget, nAttackRange)
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	if J.IsDoingRoshan(bot)
	and not bot._ursaPrechargingRosh
	then
		local roshTarget = J.IsRoshan(botTarget) and botTarget or nil
		if roshTarget == nil then
			for _, c in pairs(bot:GetNearbyNeutralCreeps(400) or {}) do
				if J.IsValid(c) and J.IsRoshan(c) then
					roshTarget = c
					break
				end
			end
		end
		if roshTarget ~= nil and J.IsInRange(bot, roshTarget, 360) then
			-- Low-level opening 12-hit protection (pop Enrage on engagement so bash doesn't interrupt Fury Swipes stack)
			-- or mid-fight survivability threshold (<50% HP so double-bash doesn't burst Ursa down)
			if (bot:GetLevel() < 16 and bot:HasModifier('modifier_ursa_overpower') and J.GetHP(roshTarget) >= 0.88)
			or J.GetHP(bot) < 0.50
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if J.IsDoingTormentor(bot) then
		if J.IsTormentor(botTarget)
		and J.GetHP(bot) < 0.3
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

return X