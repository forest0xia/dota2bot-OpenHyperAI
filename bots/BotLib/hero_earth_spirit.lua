local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {0, 10},
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos2
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_gauntlets",
    "item_circlet",

    "item_bracer",
    "item_magic_wand",
    "item_power_treads",
    "item_blade_mail",
    "item_black_king_bar",
    "item_kaya_and_sange",
    "item_shivas_guard",
    "item_octarine_core",
    "item_heart",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_bottle",
    "item_magic_wand",
    "item_power_treads",
    "item_blade_mail",
    "item_black_king_bar",
    "item_kaya_and_sange",
    "item_shivas_guard",
    "item_octarine_core",
    "item_heart",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_gauntlets",
    "item_circlet",

    "item_bracer",
    "item_magic_wand",
    "item_power_treads",
    "item_blade_mail",
    "item_black_king_bar",
    "item_kaya_and_sange",
    "item_shivas_guard",
    "item_octarine_core",
    "item_heart",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",
}

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_urn_of_shadows",
    "item_spirit_vessel",
    "item_blade_mail",
    "item_black_king_bar",
    "item_shivas_guard",
    "item_octarine_core",
    "item_boots_of_bearing",
    "item_wind_waker",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_magic_wand",
    "item_arcane_boots",
    "item_urn_of_shadows",
    "item_spirit_vessel",
    "item_glimmer_cape",
    "item_force_staff",
    "item_black_king_bar",
    "item_shivas_guard",
    "item_wind_waker",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
    "item_guardian_greaves",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_blade_mail", "item_quelling_blade",
    "item_black_king_bar", "item_magic_wand",
    "item_black_king_bar", "item_bracer",
    "item_black_king_bar", "item_bottle",
    "item_shivas_guard", "item_spirit_vessel",
    "item_heart", "item_blade_mail",
    "item_travel_boots", "item_power_treads",
    "item_travel_boots_2", "item_power_treads",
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

local BoulderSmash = bot:GetAbilityByName( "earth_spirit_boulder_smash" )
local RollingBoulder = bot:GetAbilityByName( "earth_spirit_rolling_boulder" )
local GeomagneticGrip = bot:GetAbilityByName( "earth_spirit_geomagnetic_grip" )
local StoneRemnant = bot:GetAbilityByName( "earth_spirit_stone_caller" )
local Magnetize = bot:GetAbilityByName( "earth_spirit_magnetize" )
local EchantRemnant = bot:GetAbilityByName( "earth_spirit_petrify" )

local BoulderSmashDesire, BoulderSmashLocation, CanRemnantSmashCombo, CanKickNearbyStone
local RollingBoulderDesire, RollingBoulderLocation, CanRemnantRollCombo
local GeomagneticGripDesire, GeomagneticGripLocation, CanRemnantGrip, bCastOnEntity
local StoneRemnantDesire
local EchantRemnantDesire
local EnchantTarget
local MagnetizeDesire

local nStone = 0

function X.SkillsComplement()

    BoulderSmash = bot:GetAbilityByName( "earth_spirit_boulder_smash" )
    RollingBoulder = bot:GetAbilityByName( "earth_spirit_rolling_boulder" )
    GeomagneticGrip = bot:GetAbilityByName( "earth_spirit_geomagnetic_grip" )
    StoneRemnant = bot:GetAbilityByName( "earth_spirit_stone_caller" )
    Magnetize = bot:GetAbilityByName( "earth_spirit_magnetize" )
    EchantRemnant = bot:GetAbilityByName( "earth_spirit_petrify" )

    if bot:IsUsingAbility()
	or bot:IsChanneling()
	or bot:IsSilenced()
	or bot:NumQueuedActions() > 0
	then
		return
	end

    if J.CanCastAbility(StoneRemnant)
    then
        nStone = 1
    else
        nStone = 0
    end

	EchantRemnantDesire, EnchantTarget = X.ConsiderEchantRemnant()
    if EchantRemnantDesire > 0
    then
        bot:ActionQueue_UseAbilityOnEntity(EchantRemnant, EnchantTarget)
		bot:ActionQueue_UseAbilityOnLocation(BoulderSmash, bot:GetLocation() + RandomVector(800))
		return
    end

	RollingBoulderDesire, RollingBoulderLocation, CanRemnantRollCombo = X.ConsiderRollingBoulder()
    if RollingBoulderDesire > 0
	then
		if CanRemnantRollCombo
		then
			bot:Action_ClearActions(false)
			bot:ActionQueue_UseAbilityOnLocation(StoneRemnant, bot:GetLocation())
			bot:ActionQueue_UseAbilityOnLocation(RollingBoulder, RollingBoulderLocation)
			return
		else
			bot:Action_UseAbilityOnLocation(RollingBoulder, RollingBoulderLocation)
			return
		end
	end

	MagnetizeDesire = X.ConsiderMagnetize()
    if MagnetizeDesire > 0
    then
        bot:Action_UseAbility(Magnetize)
		return
    end

	BoulderSmashDesire, BoulderSmashLocation, CanRemnantSmashCombo, CanKickNearbyStone = X.ConsiderBoulderSmash()
    if BoulderSmashDesire > 0
	then
		if CanRemnantSmashCombo
		then
			bot:Action_ClearActions(false)
			bot:ActionQueue_UseAbilityOnLocation(StoneRemnant, bot:GetLocation())
			bot:ActionQueue_UseAbilityOnLocation(BoulderSmash, BoulderSmashLocation)
			return
		else
			if CanKickNearbyStone
			then
				bot:Action_UseAbilityOnLocation(BoulderSmash, BoulderSmashLocation)
				return
			end
		end
	end

	GeomagneticGripDesire, GeomagneticGripLocation, CanRemnantGrip, bCastOnEntity = X.ConsiderGeomagneticGrip()
    if GeomagneticGripDesire > 0
	then
		if CanRemnantGrip
		then
			bot:Action_ClearActions(false)
			bot:ActionQueue_UseAbilityOnLocation(StoneRemnant, GeomagneticGripLocation)
			bot:ActionQueue_UseAbilityOnLocation(GeomagneticGrip, GeomagneticGripLocation)
			return
		else
			if bCastOnEntity
			then
				bot:Action_UseAbilityOnEntity(GeomagneticGrip, GeomagneticGripLocation)
			else
				bot:Action_UseAbilityOnLocation(GeomagneticGrip, GeomagneticGripLocation)
			end

			return
		end
	end
end

function X.ConsiderBoulderSmash()
    if not J.CanCastAbility(BoulderSmash)
	then
		return BOT_ACTION_DESIRE_NONE, 0, false, false
	end

	local nRockDistance = BoulderSmash:GetSpecialValueInt('rock_distance')
	if nRockDistance <= 0 then nRockDistance = 2000 end
	local nCastRange = math.min(nRockDistance, 1600)
	local nAttackRange = bot:GetAttackRange()
	local nSpeed = BoulderSmash:GetSpecialValueInt('speed')
	local nDamage = BoulderSmash:GetSpecialValueInt('rock_damage')
	local stoneNearby = IsStoneNearby(bot:GetLocation(), nAttackRange)
	local nMana = bot:GetMana() / math.max(1, bot:GetMaxMana())

	local nInRangeEnemy = J.GetNearbyHeroes(bot,nAttackRange, true, BOT_MODE_NONE)
	local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
	for _, enemyHero in pairs(nInRangeEnemy)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and J.IsInRange(bot, enemyHero, nAttackRange)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			if nInRangeAlly ~= nil and #nInRangeAlly >= 1
			then
				return BOT_ACTION_DESIRE_HIGH, nInRangeAlly[#nInRangeAlly]:GetLocation(), false, true
			else
				return BOT_ACTION_DESIRE_HIGH, GetAncient(GetTeam()):GetLocation(), false, true
			end
		end
	end

	if stoneNearby
	then
		local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
		local target = J.GetCanBeKilledUnit(nEnemyHeroes, nDamage, DAMAGE_TYPE_MAGICAL, false)

		if target ~= nil
		and not J.IsSuspiciousIllusion(target)
		then
			local loc = J.GetCorrectLoc(target, GetUnitToUnitDistance(bot, target) / nSpeed)
			return BOT_ACTION_DESIRE_HIGH, loc, false, true
		end
	elseif nStone >= 1
	then
		local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
		local target = J.GetCanBeKilledUnit(nEnemyHeroes, nDamage, DAMAGE_TYPE_MAGICAL, false)

		if target ~= nil
		and not J.IsSuspiciousIllusion(target)
		then
			local loc = J.GetCorrectLoc(target, GetUnitToUnitDistance(bot, target) / nSpeed)
			return BOT_ACTION_DESIRE_HIGH, loc, true, false
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local botTarget = J.GetProperTarget(bot)

		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and not J.IsSuspiciousIllusion(botTarget)
		then
			local loc = J.GetCorrectLoc(botTarget, GetUnitToUnitDistance(bot, botTarget) / nSpeed)

			if stoneNearby
			then
				return BOT_ACTION_DESIRE_HIGH, loc, false, true
			elseif nStone >= 1
			then
				return BOT_ACTION_DESIRE_HIGH, loc, true, false
			end
		end
	end

	if J.IsRetreating(bot)
	and bot:WasRecentlyDamagedByAnyHero(2)
	then
		local nAllyHeroes = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
		local nEnemyHeroes = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

		local target = J.GetClosestUnit(nEnemyHeroes)
		if target ~= nil and stoneNearby
		then
			if nAllyHeroes ~= nil and nEnemyHeroes ~= nil
			and #nAllyHeroes <= 1 and #nEnemyHeroes <= 1
			then
				return BOT_ACTION_DESIRE_HIGH, target:GetLocation(), false, true
			end
		elseif target ~= nil and nStone >= 1
		then
			if nAllyHeroes ~= nil and nEnemyHeroes ~= nil
			and #nAllyHeroes <= 1 and #nEnemyHeroes <= 1
			and bot:IsFacingLocation(J.GetEscapeLoc(), 30)
			then
				return BOT_ACTION_DESIRE_HIGH, target:GetLocation(), true, false
			end
		end
	end

	local bCore = J.IsCore(bot)
	local bFarmingMode = J.IsFarming(bot)

	if J.IsLaning(bot)
	then
		local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
		if not bSupYieldLane
		and nStone >= 1
		and nMana > (bCore and 0.28 or 0.42)
		then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps((StoneRemnant ~= nil and not StoneRemnant:IsNull() and StoneRemnant:GetCastRange() or 0), true)

			for _, creep in pairs(nEnemyLaneCreeps)
			do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
				and creep:GetHealth() <= nDamage
				then
					local nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)

					if bCore
					or (nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 and GetUnitToUnitDistance(creep, nEnemyHeroes[1]) <= 600)
					then
						return BOT_ACTION_DESIRE_HIGH, creep:GetLocation(), true, false
					end
				end
			end
		end
	end

	if (bFarmingMode or J.IsPushing(bot) or J.IsDefending(bot))
	and nStone >= 1
	and nMana > ((bCore or bFarmingMode) and 0.32 or 0.45)
	then
		local nSearchRange = math.min((StoneRemnant ~= nil and not StoneRemnant:IsNull() and StoneRemnant:GetCastRange() or 800), 800)
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nSearchRange, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
		then
			return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(nEnemyLaneCreeps), true, false
		end

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nSearchRange)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
		then
			return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(nNeutralCreeps), true, false
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0, false, false
end

function X.ConsiderRollingBoulder()
    if not J.CanCastAbility(RollingBoulder) or bot:IsRooted()
	then
		return BOT_ACTION_DESIRE_NONE, 0, false
	end

	local nDistance = RollingBoulder:GetSpecialValueInt('distance')
	local nDelay = RollingBoulder:GetSpecialValueFloat('delay')
	local nSpeed = RollingBoulder:GetSpecialValueInt('rock_speed')
	local nDamageStr = RollingBoulder:GetSpecialValueInt('damage_str')
	if nDamageStr <= 0 then nDamageStr = 100 end
	local nDamage = RollingBoulder:GetSpecialValueInt('damage') + (nDamageStr / 100) * bot:GetAttributeValue(ATTRIBUTE_STRENGTH)
	local nMana = bot:GetMana() / math.max(1, bot:GetMaxMana())
	local nDistance2 = math.min(nDistance * 2, 1600)

	local nNearbyEnemySearchRange = nDistance
	if nStone >= 1
	then
		nNearbyEnemySearchRange = nNearbyEnemySearchRange * 2
	end

	local nEnemyHeroes = J.GetNearbyHeroes(bot,math.min(nNearbyEnemySearchRange, 1600), true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		and not bot:HasModifier('modifier_earth_spirit_rolling_boulder_caster')
		and (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
		then
			local loc = J.GetCorrectLoc(enemyHero, (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nDelay)

			if IsStoneInPath(loc, GetUnitToUnitDistance(bot, enemyHero))
			or nStone == 0
			then
				return BOT_ACTION_DESIRE_HIGH, loc, false
			elseif nStone >= 1
			then
				return BOT_ACTION_DESIRE_HIGH, loc, true
			end
		end
	end

	if J.IsStuck(bot)
	then
		local loc = J.GetEscapeLoc()
		return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, loc, nDistance), false
	end

	if nStone >= 1
	then
		local target = J.GetCanBeKilledUnit(nEnemyHeroes, nDamage, DAMAGE_TYPE_MAGICAL, false)

		if target ~= nil
		and not J.IsSuspiciousIllusion(target)
		then
			local loc = J.GetCorrectLoc(target, (GetUnitToUnitDistance(bot, target) / nSpeed) + nDelay)

			if IsStoneInPath(loc, GetUnitToUnitDistance(bot, target))
			then
				return BOT_ACTION_DESIRE_HIGH, loc, false
			else
				return BOT_ACTION_DESIRE_HIGH, loc, true
			end
		end
	elseif nStone == 0
	then
		local target = J.GetCanBeKilledUnit(nEnemyHeroes, nDamage, DAMAGE_TYPE_MAGICAL, false)

		if target ~= nil
		and not J.IsSuspiciousIllusion(target)
		then
			local loc = J.GetCorrectLoc(target, (GetUnitToUnitDistance(bot, target) / nSpeed) + nDelay)
			return BOT_ACTION_DESIRE_HIGH, loc, false
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local botTarget = J.GetProperTarget(bot)

		if nStone >= 1
		and J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nDistance2)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere')
		then
			local nAllyHeroes = J.GetNearbyHeroes(bot, nDistance2, false, BOT_MODE_NONE)

			if nEnemyHeroes ~= nil and nAllyHeroes ~= nil
			and ((#nAllyHeroes >= #nEnemyHeroes) or (#nEnemyHeroes > #nAllyHeroes and J.WeAreStronger(bot, nDistance)))
			then
				local loc = J.GetCorrectLoc(botTarget, GetUnitToUnitDistance(bot, botTarget) / nSpeed)

				if IsStoneInPath(loc, GetUnitToUnitDistance(bot, botTarget))
				then
					return BOT_ACTION_DESIRE_HIGH, loc, false
				else
					return BOT_ACTION_DESIRE_HIGH, loc, true
				end
			end
		elseif nStone == 0
		and J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nDistance)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere')
		then
			local loc = J.GetCorrectLoc(botTarget, nDelay)
			return BOT_ACTION_DESIRE_HIGH, loc, false
		end
	end

	local nInRangeAlly  = J.GetNearbyHeroes(bot, nDistance2, false, BOT_MODE_NONE)
	if J.IsRetreating(bot)
	or J.IsRetreating(bot) and (nInRangeAlly ~= nil and nEnemyHeroes ~= nil and #nEnemyHeroes > #nInRangeAlly)
	then
		local nAllyHeroes  = J.GetNearbyHeroes(bot, nDistance2, false, BOT_MODE_NONE)
		local location = J.GetEscapeLoc()
		local loc = J.Site.GetXUnitsTowardsLocation(bot, location, nDistance)

		if nAllyHeroes ~= nil and nEnemyHeroes ~= nil
		and ((#nEnemyHeroes > #nAllyHeroes) or (#nAllyHeroes >= #nEnemyHeroes and J.GetHP(bot) < 0.45))
		then
			if nStone >= 1
			then
				if #nEnemyHeroes > 0 and J.IsValidHero(nEnemyHeroes[1]) and J.IsInRange(bot, nEnemyHeroes[1], 600)
				then
					return BOT_ACTION_DESIRE_HIGH, loc, true
				else
					return BOT_ACTION_DESIRE_HIGH, loc, false
				end
			elseif nStone == 0
			then
				return BOT_ACTION_DESIRE_HIGH, loc, false
			end
		end
	end

	if J.IsFarming(bot)
	and nMana > 0.32
	and (nEnemyHeroes == nil or #nEnemyHeroes == 0)
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nDistance)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
		then
			return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(nNeutralCreeps), false
		end

		local nLaneCreeps = bot:GetNearbyLaneCreeps(nDistance, true)
		if nLaneCreeps ~= nil and #nLaneCreeps >= 3
		and not nLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
		then
			return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(nLaneCreeps), false
		end
	end

	if nMana > 0.88
	and bot:DistanceFromFountain() > 100
	and bot:DistanceFromFountain() < 6000
	and DotaTime() > 0
	and not J.IsDoingTormentor(bot)
	then
		local nLaneFrontLocationT = GetLaneFrontLocation(GetTeam(), LANE_TOP, 0)
		local nLaneFrontLocationM = GetLaneFrontLocation(GetTeam(), LANE_MID, 0)
		local nLaneFrontLocationB = GetLaneFrontLocation(GetTeam(), LANE_BOT, 0)
		local nDistFromLane = GetUnitToLocationDistance(bot, bot:GetLocation())
		local facingFrontLoc = Vector(0, 0, 0)

		if bot:IsFacingLocation(nLaneFrontLocationT, 45)
		then
			nDistFromLane = GetUnitToLocationDistance(bot, nLaneFrontLocationT)
			facingFrontLoc = nLaneFrontLocationT
		elseif bot:IsFacingLocation(nLaneFrontLocationM, 45)
		then
			nDistFromLane = GetUnitToLocationDistance(bot, nLaneFrontLocationM)
			facingFrontLoc = nLaneFrontLocationM
		elseif bot:IsFacingLocation(nLaneFrontLocationB, 45)
		then
			nDistFromLane = GetUnitToLocationDistance(bot, nLaneFrontLocationB)
			facingFrontLoc = nLaneFrontLocationB
		end

		if nDistFromLane > 1600
		then
			local location = J.Site.GetXUnitsTowardsLocation(bot, facingFrontLoc, nDistance)

			if IsLocationPassable(location)
			then
				return BOT_ACTION_DESIRE_HIGH, location, false
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0, false
end

function X.ConsiderGeomagneticGrip()
    if not J.CanCastAbility(GeomagneticGrip)
	then
		return BOT_ACTION_DESIRE_NONE, 0, false, false
	end

	local nCastRange = GeomagneticGrip:GetCastRange()
	local nAllyCastRange = GeomagneticGrip:GetSpecialValueInt('cast_range_heroes')
	if nAllyCastRange <= 0 then nAllyCastRange = 550 end
	local nCastPoint = GeomagneticGrip:GetCastPoint()
	local nMana = bot:GetMana() / math.max(1, bot:GetMaxMana())
	local nDamage = GeomagneticGrip:GetSpecialValueInt('rock_damage')

	local tableNearbyAllies = J.GetNearbyHeroes(bot, nAllyCastRange, false, BOT_MODE_NONE)
	local tableNearbyEnemies = J.GetNearbyHeroes(bot, 300, true, BOT_MODE_NONE)

	for _, ally in pairs(tableNearbyAllies)
	do
		if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion()
		then
			if J.GetHP(ally) < 0.4
			and J.IsInRange(bot, ally, nAllyCastRange)
			and not J.IsInRange(bot, ally, nAllyCastRange - 250)
			and #tableNearbyEnemies == 0
			then
				return BOT_ACTION_DESIRE_HIGH, ally, false, true
			end

			if J.IsRetreating(ally)
			and ally:WasRecentlyDamagedByAnyHero(2.0)
			and J.IsInRange(bot, ally, nAllyCastRange)
			and not J.IsInRange(bot, ally, nAllyCastRange - 250)
			and #tableNearbyEnemies == 0
			then
				return BOT_ACTION_DESIRE_HIGH, ally, false, true
			end
		end
	end

	local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
	local target = J.GetCanBeKilledUnit(nEnemyHeroes, nDamage, DAMAGE_TYPE_MAGICAL, false)
	if target ~= nil
	and J.CanCastOnNonMagicImmune(target)
	and J.IsInRange(bot, target, nCastRange)
	and not J.IsSuspiciousIllusion(target)
	then
		local loc = J.GetCorrectLoc(target, nCastPoint)
		local isThereStoneNearTarget = IsStoneNearTarget(target)

		if isThereStoneNearTarget
		then
			return BOT_ACTION_DESIRE_HIGH, loc, false, false
		elseif nStone >= 1
		then
			return BOT_ACTION_DESIRE_HIGH, loc, true, false
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local botTarget = J.GetProperTarget(bot)

		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.CanKillTarget(botTarget, nDamage, DAMAGE_TYPE_MAGICAL)
		and not J.IsSuspiciousIllusion(botTarget)
		then
			local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
			local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)

			if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and #nInRangeAlly >= #nInRangeEnemy
			then
				local loc = J.GetCorrectLoc(botTarget, nCastPoint)
				local isThereStoneNearTarget = IsStoneNearTarget(botTarget)

				if isThereStoneNearTarget
				then
					return BOT_ACTION_DESIRE_HIGH, loc, false, false
				elseif nStone >= 1
				then
					return BOT_ACTION_DESIRE_HIGH, loc, true, false
				end
			end
		end
	end

	local bCore = J.IsCore(bot)
	local bFarmingMode = J.IsFarming(bot)

	if J.IsLaning(bot)
	then
		local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
		if not bSupYieldLane
		and nStone >= 1
		and nMana > (bCore and 0.28 or 0.42)
		then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps((StoneRemnant ~= nil and not StoneRemnant:IsNull() and StoneRemnant:GetCastRange() or 0), true)

			for _, creep in pairs(nEnemyLaneCreeps)
			do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
				and creep:GetHealth() <= nDamage
				then
					local nEnemyHeroesL = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)

					if bCore
					or (nEnemyHeroesL ~= nil and #nEnemyHeroesL >= 1 and GetUnitToUnitDistance(creep, nEnemyHeroesL[1]) <= 600)
					then
						return BOT_ACTION_DESIRE_HIGH, creep:GetLocation(), true, false
					end
				end
			end
		end
	end

	if (bFarmingMode or J.IsPushing(bot) or J.IsDefending(bot))
	and nMana > ((bCore or bFarmingMode) and 0.32 or 0.45)
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
		then
			local loc = J.GetCenterOfUnits(nEnemyLaneCreeps)
			if IsStoneNearTarget(nEnemyLaneCreeps[1]) then
				return BOT_ACTION_DESIRE_MODERATE, loc, false, false
			elseif nStone >= 1 then
				return BOT_ACTION_DESIRE_MODERATE, loc, true, false
			end
		end

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
		then
			local loc = J.GetCenterOfUnits(nNeutralCreeps)
			if IsStoneNearTarget(nNeutralCreeps[1]) then
				return BOT_ACTION_DESIRE_MODERATE, loc, false, false
			elseif nStone >= 1 then
				return BOT_ACTION_DESIRE_MODERATE, loc, true, false
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0, false, false
end

function X.ConsiderEchantRemnant()
	if (EchantRemnant == nil or EchantRemnant:IsNull() or not EchantRemnant:IsTrained())
	or not J.CanCastAbility(EchantRemnant)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderMagnetize()
	if not J.CanCastAbility(Magnetize)
	then 
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius    = Magnetize:GetSpecialValueInt('cast_radius')
	local botTarget = J.GetProperTarget(bot)

	if J.IsInTeamFight(bot, 1200)
	then
		local nEnemyHeroes = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if nEnemyHeroes ~= nil and #nEnemyHeroes >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nAllyHeroes = J.GetNearbyHeroes(bot,nRadius + 200, false, BOT_MODE_NONE)
		local nEnemyHeroes = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		and not J.IsSuspiciousIllusion(botTarget)
		and nAllyHeroes ~= nil and nEnemyHeroes ~= nil
		and #nAllyHeroes <= 1 and #nEnemyHeroes <= 1
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	if J.IsRetreating(bot)
	then
		local nAllyHeroes = J.GetNearbyHeroes(bot,nRadius + 200, false, BOT_MODE_NONE)
		local nEnemyHeroes = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if nEnemyHeroes ~= nil and nAllyHeroes ~= nil
		and #nEnemyHeroes >= 2
		and bot:WasRecentlyDamagedByAnyHero(2)
		and J.IsValidHero(nEnemyHeroes[1])
		and J.IsInRange(bot, nEnemyHeroes[1], nRadius)
		and not J.IsSuspiciousIllusion(nEnemyHeroes[1])
		and #nEnemyHeroes > #nAllyHeroes
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

-- HELPER FUNCS --
function IsStoneNearby(location, radius)
	local units = GetUnitList(UNIT_LIST_ALLIED_OTHER)

	for _, u in pairs(units)
	do
		if u ~= nil and u:GetUnitName() == "npc_dota_earth_spirit_stone"
		and GetUnitToLocationDistance(u, location) < radius
		then
			return true
		end
	end

	return false
end

function IsStoneInPath(location, dist)
	if bot:IsFacingLocation(location, 5)
	then
		local units = GetUnitList(UNIT_LIST_ALLIED_OTHER)

		for _, u in pairs(units)
		do
			if u ~= nil
			and u:GetUnitName() == "npc_dota_earth_spirit_stone"
			and bot:IsFacingLocation(u:GetLocation(), 5)
			and GetUnitToUnitDistance(u, bot) < dist
			then
				return true
			end
		end
	end

	return false
end

function IsStoneNearTarget(target)
	if target == nil then return false end
	local units = GetUnitList(UNIT_LIST_ALLIED_OTHER)

	for _, u in pairs(units)
	do
		if u ~= nil
		and u:GetUnitName() == "npc_dota_earth_spirit_stone"
		and GetUnitToLocationDistance(u, target:GetLocation()) < 100
		then
			return true
		end
	end

	return false
end

return X