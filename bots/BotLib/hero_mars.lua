-- Credit goes to Furious Puppy for Bot Experiment

local X = {}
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
							{2,1,1,2,1,6,1,2,2,3,6,3,3,3,6},--core (pos1/2/3)
							{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--support (pos4/5: max Spear of Mars early!)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",

	"item_magic_wand",
	"item_double_bracer",
	"item_boots",
	"item_phase_boots",
	"item_soul_ring",
	"item_blink",
	"item_cyclone",
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_refresher",--
	"item_sheepstick",--
	"item_wind_waker",--
	"item_travel_boots",
	"item_overwhelming_blink",--
	"item_travel_boots_2",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",

	"item_double_bracer",
	"item_bottle",
	"item_boots",
	"item_magic_wand",
	"item_phase_boots",
	"item_desolator",--
	"item_blink",
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_assault",--
	"item_satanic",--
	"item_travel_boots",
	"item_moon_shard",
	"item_overwhelming_blink",--
	"item_travel_boots_2",--
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_stick",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_blink",--
	"item_cyclone",
	"item_force_staff",--
	"item_aghanims_shard",
	"item_ancient_janggo",
	"item_boots_of_bearing",--
	"item_lotus_orb",--
	"item_wind_waker",--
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
	"item_glimmer_cape",--
	"item_blink",--
	"item_force_staff",--
	"item_aghanims_shard",
	"item_mekansm",
	"item_guardian_greaves",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_blink", "item_quelling_blade",
	"item_cyclone", "item_bracer",
	"item_desolator", "item_bottle",
	"item_assault", "item_bracer",
	"item_black_king_bar", "item_bracer",
	"item_black_king_bar", "item_magic_wand",
	"item_refresher", "item_soul_ring",
	"item_travel_boots", "item_phase_boots",
	"item_force_staff", "item_blood_grenade",
	"item_lotus_orb", "item_blood_grenade",
	"item_lotus_orb", "item_magic_wand",
	"item_sheepstick", "item_blood_grenade",
	"item_sheepstick", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

local SpearOfMars 	= bot:GetAbilityByName('mars_spear')
local GodsRebuke 	= bot:GetAbilityByName('mars_gods_rebuke')
local Bulwark 		= bot:GetAbilityByName('mars_bulwark')
local ArenaOfBlood 	= bot:GetAbilityByName('mars_arena_of_blood')

local SpearOfMarsDesire, SpearOfMarsLocation
local GodsRebukeDesire, GodsRebukeLocation
local BulwarkDesire
local ArenaOfBloodDesire, ArenaOfBloodLocation

local SpearToAllyDesire, SpearToAllyLocation, BlinkLocation
local ArenaOfBloodCastTime = 0

local nAllyHeroes, nEnemyHeroes
local botTarget

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	SpearOfMars = bot:GetAbilityByName('mars_spear')
	GodsRebuke = bot:GetAbilityByName('mars_gods_rebuke')
	Bulwark = bot:GetAbilityByName('mars_bulwark')
	ArenaOfBlood = bot:GetAbilityByName('mars_arena_of_blood')

	botTarget = J.GetProperTarget(bot)
	nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	SpearToAllyDesire, SpearToAllyLocation, BlinkLocation = X.ConsiderSpearToAlly()
	if SpearToAllyDesire > 0
	then
		bot:Action_ClearActions(false)
		bot:ActionQueue_UseAbilityOnLocation(bot.Blink, BlinkLocation)
		bot:ActionQueue_Delay(0.1)
		bot:ActionQueue_UseAbilityOnLocation(SpearOfMars, SpearToAllyLocation)
		return
	end

	ArenaOfBloodDesire, ArenaOfBloodLocation = X.ConsiderArenaOfBlood()
	if ArenaOfBloodDesire > 0
	then
		bot:Action_UseAbilityOnLocation(ArenaOfBlood, ArenaOfBloodLocation)
		ArenaOfBloodCastTime = DotaTime()
		return
	end

	GodsRebukeDesire, GodsRebukeLocation = X.ConsiderGodsRebuke()
	if GodsRebukeDesire > 0
	then
		bot:Action_UseAbilityOnLocation(GodsRebuke, GodsRebukeLocation)
		return
	end

	SpearOfMarsDesire, SpearOfMarsLocation = X.ConsiderSpearOfMars()
	if SpearOfMarsDesire > 0
	then
		bot:Action_UseAbilityOnLocation(SpearOfMars, SpearOfMarsLocation)
		return
	end

	BulwarkDesire = X.ConsiderBulwark()
	if BulwarkDesire > 0
	then
		bot:Action_UseAbility(Bulwark)
		return
	end
end

function X.ConsiderSpearOfMars()
	if not J.CanCastAbility(SpearOfMars)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, SpearOfMars:GetSpecialValueInt('spear_range'))
	local nCastPoint = SpearOfMars:GetCastPoint()
	local nRadius = SpearOfMars:GetSpecialValueInt('spear_width')
	local nSpeed = SpearOfMars:GetSpecialValueInt('spear_speed')
	local nDamage = SpearOfMars:GetSpecialValueInt('damage')
	local nManaAfter = J.GetManaAfter(SpearOfMars:GetManaCost())
	local nAbilityLevel = SpearOfMars:GetLevel()

	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if  J.IsValidHero(enemyHero)
		and J.IsInRange(bot, enemyHero, nCastRange)
		and J.CanCastOnNonMagicImmune(enemyHero)
		then
			if enemyHero:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end

			if  J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
			and not enemyHero:HasModifier('modifier_troll_warlord_battle_trance')
			then
				local eta = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
				return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(enemyHero, eta)
			end
		end
	end

	if J.IsGoingOnSomeone(bot) then
		if  J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and not J.IsDisabled(botTarget)
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			local target_loc = X.GetSpearToLocation(nCastRange, nRadius, nCastPoint, nSpeed, botTarget)
			if J.IsInLaningPhase() then
				local nInRangeAlly = J.GetSpecialModeAllies(bot, 1200, BOT_MODE_ATTACK)
				if X.GetTotalEstimatedDamageToTarget(nInRangeAlly, botTarget, 5.0) > botTarget:GetHealth() * 1.2
				then
					if target_loc then
						return BOT_ACTION_DESIRE_HIGH, target_loc
					end
				end
			else
				if target_loc then
					return BOT_ACTION_DESIRE_HIGH, target_loc
				end
			end
		end
	end

	if J.IsRetreating(bot)
	and not J.IsRealInvisible(bot)
	and bot:WasRecentlyDamagedByAnyHero(3.0)
	then
		for _, enemyHero in pairs(nEnemyHeroes)
        do
			if  J.IsValidHero(enemyHero)
			and J.CanCastOnNonMagicImmune(enemyHero)
			and J.IsChasingTarget(enemyHero, bot)
			and J.IsInRange(bot, enemyHero, nCastRange - 150)
			and not J.IsDisabled(enemyHero)
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
        end
	end

	local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

	if ((J.IsPushing(bot) and not J.IsLateGame()) or J.IsDefending(bot))
	and #nAllyHeroes <= 2
	and nAbilityLevel >= 3
	and nManaAfter > 0.5
	and J.CanBeAttacked(nEnemyLaneCreeps[1])
	and not J.IsRunning(nEnemyLaneCreeps[1])
	then
		local nLocationAoE = bot:FindAoELocation(true, false, nEnemyLaneCreeps[1]:GetLocation(), 0, nRadius, nCastPoint, 0)
		if #nEnemyLaneCreeps >= 4 and nLocationAoE.count >= 4 then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	if J.IsLaning(bot) and bot:GetLevel() < 6
	and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
	then
		for _, creep in pairs(nEnemyLaneCreeps) do
			if  J.IsValid(creep)
			and J.CanBeAttacked(creep)
			and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
			and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
			and not J.IsRunning(creep)
			then
				if J.IsValidHero(nEnemyHeroes[1])
                and GetUnitToUnitDistance(nEnemyHeroes[1], creep) < 500
				and J.GetMP(bot) > 0.75
				then
					return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
				end
			end
		end
	end

	if J.IsFarming(bot) and nManaAfter > 0.35 and not J.IsLateGame() then
		local nEnemyCreeps = bot:GetNearbyCreeps(nCastRange, true)
		if J.IsValid(nEnemyCreeps[1])
		and J.CanBeAttacked(nEnemyCreeps[1])
		and not J.IsRunning(nEnemyCreeps[1])
		then
			local nLocationAoE = bot:FindAoELocation(true, false, nEnemyCreeps[1]:GetLocation(), 0, nRadius, nCastPoint, 0)
			if ((#nEnemyCreeps >= 4 and nLocationAoE.count >= 4) or (#nEnemyCreeps >= 2 and nLocationAoE.count >= 2 and nEnemyCreeps[1]:IsAncientCreep()))
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

    for _, allyHero in pairs(nAllyHeroes) do
        if  J.IsValidHero(allyHero)
		and J.IsRetreating(allyHero)
		and bot ~= allyHero
        and allyHero:WasRecentlyDamagedByAnyHero(3)
        and not allyHero:IsIllusion()
		and J.GetMP(bot) > 0.5
        then
			local nAllyInRangeEnemy = J.GetEnemiesNearLoc(allyHero:GetLocation(), 1600)
            if J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
				local vToAlly = (allyHero:GetLocation() - bot:GetLocation()):Normalized()
				local vToEnemy = (nAllyInRangeEnemy[1]:GetLocation() - bot:GetLocation()):Normalized()

				if J.DotProduct(vToAlly, vToEnemy) < 0 then
					local eta = (GetUnitToUnitDistance(bot, nAllyInRangeEnemy[1]) / nSpeed) + nCastPoint
					return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetExtrapolatedLocation(eta)
				end
            end
        end
    end

	if J.IsDoingRoshan(bot)
    then
        if  J.IsRoshan(botTarget)
		and J.CanBeAttacked(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if  J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderGodsRebuke()
    if not J.CanCastAbility(GodsRebuke)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nRadius = GodsRebuke:GetSpecialValueInt('radius')
	local nDamage = bot:GetAttackDamage() * GodsRebuke:GetSpecialValueInt('crit_mult') / 100
	local nAbilityLevel = GodsRebuke:GetLevel()

	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if  J.IsValidHero(enemyHero)
		and J.CanBeAttacked(enemyHero)
		and J.IsInRange(bot, enemyHero, nRadius)
		and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PHYSICAL)
		and not J.IsSuspiciousIllusion(enemyHero)
		and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
		and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
		and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
		and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
		and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if  J.IsValidTarget(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, nRadius - 75)
        and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_aphotic_shield')
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			local nLocationAoE = bot:FindAoELocation(true, true, botTarget:GetLocation(), 0, nRadius, 0, 0)
			if nLocationAoE.count >= 1 then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	if J.IsRetreating(bot)
	and not J.IsRealInvisible(bot)
	then
        for _, enemyHero in pairs(nEnemyHeroes) do
			if  J.IsValidHero(enemyHero)
			and J.CanBeAttacked(enemyHero)
			and J.IsInRange(bot, enemyHero, nRadius)
			and J.IsChasingTarget(enemyHero, bot)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not J.IsDisabled(enemyHero)
			and not J.CanCastAbility(SpearOfMars)
			and bot:WasRecentlyDamagedByHero(enemyHero, 3.0)
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
        end
	end

	local nEnemyCreeps = bot:GetNearbyCreeps(nRadius + 150, true)

	if (J.IsPushing(bot) or J.IsDefending(bot))
	and nAbilityLevel >= 3
	and J.GetMP(bot) > 0.5
	and J.IsAttacking(bot)
	then
		if nEnemyCreeps ~= nil and #nEnemyCreeps >= 4
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyCreeps)
		end
	end

	if  J.IsFarming(bot)
	and nAbilityLevel >= 3
	and J.GetMP(bot) > 0.5
	and J.IsAttacking(bot)
	then
		if J.CanBeAttacked(nEnemyCreeps[1])
		and (#nEnemyCreeps >= 3 or (#nEnemyCreeps >= 2 and nEnemyCreeps[1]:IsAncientCreep()))
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyCreeps)
		end
	end

	if  J.IsLaning(bot)
	and J.GetMP(bot) > 0.33
	and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
		local aveCreepHealth = 0
		local creepList = {}

		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
		then
			for _, creep in pairs(nEnemyLaneCreeps)
			do
				if  J.IsValid(creep)
				and J.CanBeAttacked(creep)
				then
					aveCreepHealth = aveCreepHealth + creep:GetHealth()
					table.insert(creepList, creep)

					local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)
					if  nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
					and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_PHYSICAL)
					then
						if  J.IsValidHero(nInRangeEnemy[1])
						and GetUnitToUnitDistance(creep, nInRangeEnemy[1]) <= nRadius * 0.5
						then
							return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetLocation()
						end
						return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
					end
				end
			end

			if  #creepList >= 1
			and (aveCreepHealth / #creepList) <= nDamage
			then
				return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
			end
		end
	end

    if J.IsDoingRoshan(bot)
    then
        if  J.IsRoshan(botTarget)
		and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if  J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderBulwark()
    if not J.CanCastAbility(Bulwark)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	if J.IsRetreating(bot)
	and not J.IsRealInvisible(bot)
	then
		local nInRangeAlly = bot:GetNearbyHeroes(800, false, BOT_MODE_NONE)

		if #nInRangeAlly >= 1
		then
			local numFacing = 0
			local nInRangeEnemy = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

			for _, enemyHero in pairs(nInRangeEnemy)
			do
				if  J.IsValidHero(enemyHero)
				and J.CanCastOnMagicImmune(enemyHero)
				and bot:IsFacingLocation(enemyHero:GetLocation(), 15)
				and not J.IsSuspiciousIllusion(enemyHero)
				and not J.IsDisabled(enemyHero)
				then
					numFacing = numFacing + 1
				end
			end

			if  numFacing >= 1
			and nInRangeEnemy ~= nil
			and #nInRangeEnemy > #nInRangeAlly
			then
				if Bulwark:GetToggleState() == false then
					return BOT_ACTION_DESIRE_HIGH
				end

				return BOT_ACTION_DESIRE_NONE
			end
		end
	end

	if Bulwark:GetToggleState() == true then
		return BOT_ACTION_DESIRE_HIGH
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderArenaOfBlood()
    if not J.CanCastAbility(ArenaOfBlood)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, ArenaOfBlood:GetCastRange())
	local nCastPoint = ArenaOfBlood:GetCastPoint()
	local nRadius = ArenaOfBlood:GetSpecialValueInt('radius')
	local nDuration = ArenaOfBlood:GetSpecialValueFloat('duration')

	if J.IsInTeamFight(bot, 1300)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
		local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

		if  nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		and not J.IsLocationInChrono(nLocationAoE.targetloc)
		and not J.IsLocationInBlackHole(nLocationAoE.targetloc)
		and not J.IsLocationInArena(nLocationAoE.targetloc, nRadius)
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if  J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange + nRadius)
		and J.IsCore(botTarget)
		and (J.IsAttacking(bot) or J.IsChasingTarget(bot, botTarget))
		and not J.IsSuspiciousIllusion(botTarget)
		and not J.IsLocationInChrono(botTarget:GetLocation())
		and not J.IsLocationInBlackHole(botTarget:GetLocation())
		and not J.IsLocationInArena(botTarget:GetLocation(), nRadius)
		then
			local nInRangeAlly = bot:GetNearbyHeroes(1200, false, BOT_MODE_NONE)
			local nInRangeEnemy = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)

			if  nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and #nInRangeAlly >= #nInRangeEnemy
			and not (#nInRangeAlly >= #nInRangeEnemy + 2)
			and bot:GetEstimatedDamageToTarget(true, botTarget, nDuration, DAMAGE_TYPE_ALL) >= botTarget:GetHealth()
			then
				return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, botTarget:GetLocation(), nCastRange)
			end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = bot:GetNearbyHeroes(1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)

        for _, enemyHero in pairs(nInRangeEnemy)
        do
			if  nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and J.IsValidHero(enemyHero)
			and J.IsChasingTarget(enemyHero, bot)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not J.IsDisabled(enemyHero)
			and not enemyHero:HasModifier('modifier_legion_commander_duel')
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			then
				local nTargetInRangeAlly = enemyHero:GetNearbyHeroes(1200, false, BOT_MODE_NONE)

				if  nTargetInRangeAlly ~= nil
				and #nTargetInRangeAlly > #nInRangeAlly + 2
				and #nInRangeAlly <= 1
				then
					local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
					local nTargetLocInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

					if  nTargetLocInRangeEnemy ~= nil and #nTargetLocInRangeEnemy >= 1
					and not J.IsLocationInChrono(nLocationAoE.targetloc)
					and not J.IsLocationInBlackHole(nLocationAoE.targetloc)
					and not J.IsLocationInArena(nLocationAoE.targetloc, nRadius)
					then
						return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
					end
				end
			end
        end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderSpearToAlly()
    if X.CanSpearToAlly()
    then
		local nCastRange = (SpearOfMars ~= nil and not SpearOfMars:IsNull() and SpearOfMars:GetSpecialValueInt('spear_range') or 0)
		local nCastPoint = (SpearOfMars ~= nil and not SpearOfMars:IsNull() and SpearOfMars:GetCastPoint() or 0)
		local nSpeed = (SpearOfMars ~= nil and not SpearOfMars:IsNull() and SpearOfMars:GetSpecialValueInt('spear_speed') or 0)

		if J.IsGoingOnSomeone(bot) then
			if  J.IsValidTarget(botTarget)
			and J.CanCastOnNonMagicImmune(botTarget)
			and J.IsInRange(bot, botTarget, 1199)
			and not J.IsInRange(bot, botTarget, 500)
			and not J.IsDisabled(botTarget)
			and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
			then
				local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), nCastRange)
				local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), nCastRange)
				local hAllyTarget = X.GetFurthestAllyFromBot(nInRangeAlly)

				if #nInRangeAlly >= #nInRangeEnemy
				and #nInRangeAlly >= 2
				and hAllyTarget ~= nil
				then
					local nSafeSpeed = (nSpeed ~= nil and nSpeed > 0) and nSpeed or 1400
					local eta = (GetUnitToUnitDistance(bot, botTarget) / nSafeSpeed) + nCastPoint
					return BOT_ACTION_DESIRE_HIGH, hAllyTarget:GetLocation(), J.GetCorrectLoc(botTarget, eta)
				end
			end
		end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.CanSpearToAlly()
    if J.CanCastAbility(SpearOfMars)
    and J.CanBlinkDagger(bot)
    then
        local nManaCost = SpearOfMars:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            return true
        end
    end

    return false
end

function X.GetFurthestAllyFromBot(hAllyList)
	local target = nil
	local targetDist = 0
	for _, ally in pairs(hAllyList) do
		if J.IsValidHero(ally) and bot ~= ally then
			local allyDist = GetUnitToUnitDistance(bot, ally)
			if allyDist > targetDist then
				target = ally
				targetDist = allyDist
			end
		end
	end

	return target
end

function X.GetSpearToLocation(nCastRange, nRadius, nCastPoint, nSpeed, hTarget)
	local botLocation = bot:GetLocation()
	local hTargetLocation = J.GetCorrectLoc(hTarget, (GetUnitToUnitDistance(bot, hTarget) / nSpeed) + nCastPoint)
	-- local hTargetLocation = hTarget:GetLocation()
	local hTrees = bot:GetNearbyTrees(nCastRange * 0.6)

	if DotaTime() < ArenaOfBloodCastTime + 7 then
		return hTargetLocation
	end

	-- impale to tree
	for _, tree in pairs(hTrees) do
		if tree then
			local vTreeLocation = GetTreeLocation(tree)
			local tResult = PointToLineDistance(botLocation, vTreeLocation, hTargetLocation)
			if tResult ~= nil and tResult.within and tResult.distance <= nRadius
			and (J.GetDistance(hTargetLocation, vTreeLocation) < GetUnitToLocationDistance(bot, vTreeLocation))
			then
				return vTreeLocation
			end
		end
	end

	-- impale to building
	for _, building in pairs(GetUnitList(UNIT_LIST_ALL)) do
		if J.IsValidBuilding(building)
		and J.IsInRange(bot, building, nCastRange * 0.6)
		then
			local vBuildingLocation = building:GetLocation()
			local tResult = PointToLineDistance(botLocation, vBuildingLocation, hTargetLocation)
			if tResult ~= nil and tResult.within and tResult.distance <= nRadius
			and (J.GetDistance(hTargetLocation, vBuildingLocation) < GetUnitToLocationDistance(bot, vBuildingLocation))
			then
				return vBuildingLocation
			end
		end
	end

	-- spear to ally
	return X.GetAllySpearLocation(nCastRange, nRadius, nCastPoint, nSpeed, hTarget)
end

function X.GetAllySpearLocation(nCastRange, nRadius, nCastPoint, nSpeed, hTarget)
	local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)
	local hTargetLocation = J.GetCorrectLoc(hTarget, (GetUnitToUnitDistance(bot, hTarget) / nSpeed) + nCastPoint)

	for _, ally in pairs(nInRangeAlly) do
		if J.IsValidHero(ally)
		and bot ~= ally
		and not J.IsRetreating(ally)
		and bot:DistanceFromFountain() > ally:DistanceFromFountain()
		then
			local nAllyInRangeAlly = ally:GetNearbyHeroes(1200, false, BOT_MODE_NONE)
			local nAllyInRangeEnemy = ally:GetNearbyHeroes(1200, true, BOT_MODE_NONE)
			local tResult = PointToLineDistance(bot:GetLocation(), ally:GetLocation(), hTargetLocation)

			if #nAllyInRangeAlly >= #nAllyInRangeEnemy
			and (tResult ~= nil and tResult.within and tResult.distance <= nRadius)
			and (GetUnitToUnitDistance(hTarget, ally) < GetUnitToUnitDistance(bot, ally))
			then
				return ally:GetLocation()
			end
		end
	end

	return nil
end

function X.GetTotalEstimatedDamageToTarget(hUnitList, hTarget, fDuration)
	local dmg = 0
	for _, unit in pairs(hUnitList) do
		local bCurrentlyAvailable = true
		if unit:GetTeam() ~= GetBot():GetTeam() then
			bCurrentlyAvailable = false
		end

		dmg = dmg + unit:GetEstimatedDamageToTarget(bCurrentlyAvailable, hTarget, fDuration, DAMAGE_TYPE_ALL)
	end

	return dmg
end

return X