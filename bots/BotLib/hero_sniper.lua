----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------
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
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{2,3,2,3,1,6,1,1,1,2,2,3,6,3,6},--pos1,2
						{1,2,1,3,1,6,1,3,3,3,6,2,2,2,6},--support (pos4/5: Shrapnel max first for zoning & slow)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_ranged_carry_outfit",
	"item_dragon_lance",
	"item_maelstrom",
	"item_aghanims_shard",
	"item_hurricane_pike",--
	"item_black_king_bar",--
	"item_mjollnir",--
	"item_greater_crit",--
	"item_ultimate_scepter_2",
	"item_travel_boots",
	"item_satanic",--
	"item_travel_boots_2",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
	"item_mid_outfit",
	"item_dragon_lance",
	"item_maelstrom",
	"item_aghanims_shard",
	"item_hurricane_pike",--
	"item_black_king_bar",--
	"item_mjollnir",--
	"item_greater_crit",--
	"item_ultimate_scepter_2",
	"item_travel_boots",
	"item_hydras_breath",--
	"item_travel_boots_2",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_stick",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_ancient_janggo",
	"item_aether_lens",--
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_boots_of_bearing",--
	"item_force_staff",--
	"item_ultimate_scepter_2",
	"item_lotus_orb",--
	"item_sheepstick",--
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
	"item_aghanims_shard",
	"item_force_staff",--
	"item_guardian_greaves",--
	"item_aether_lens",--
	"item_ultimate_scepter_2",
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_black_king_bar",
	"item_magic_wand",

	"item_greater_crit",
	"item_wraith_band",

	"item_travel_boots",
	"item_power_treads",

	"item_force_staff",
	"item_blood_grenade",

	"item_aether_lens",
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

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

npc_dota_hero_sniper

"Ability1"		"sniper_shrapnel"
"Ability2"		"sniper_headshot"
"Ability3"		"sniper_take_aim"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"sniper_assassinate"
"Ability10"		"special_bonus_cooldown_reduction_25"
"Ability11"		"special_bonus_attack_damage_20"
"Ability12"		"special_bonus_attack_speed_40"
"Ability13"		"special_bonus_unique_sniper_5"
"Ability14"		"special_bonus_unique_sniper_3"
"Ability15"		"special_bonus_unique_sniper_4"
"Ability16"		"special_bonus_attack_range_125"
"Ability17"		"special_bonus_unique_sniper_2"

modifier_sniper_shrapnel_charge_counter
modifier_sniper_shrapnel_thinker
modifier_sniper_shrapnel_slow
modifier_sniper_headshot
modifier_sniper_headshot_slow
modifier_sniper_take_aim
modifier_sniper_take_aim_bonus
modifier_sniper_assassinate_caster
modifier_sniper_assassinate

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityAS = bot:GetAbilityByName( 'sniper_concussive_grenade' )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )


local castQDesire, castQLocation 
local castEDesire 
local castRDesire, castRTarget 
local castASDesire, castASTarget


local nKeepMana, nMP, nHP, nLV, hEnemyHeroList
local lastAbilityQTime = 0
local lastAbilityQLocation = Vector( 0, 0 )
local botTarget

function X.SkillsComplement()


	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityAS = bot:GetAbilityByName( 'sniper_concussive_grenade' )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )

	X.ConsiderTarget()

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	botTarget = J.GetProperTarget(bot)

	nKeepMana = 280
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	nLV = bot:GetLevel()
	hEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )

	castRDesire, castRTarget = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityR, castRTarget )
		return

	end

	castEDesire = X.ConsiderE()
	if ( castEDesire > 0 )
	then

		bot:Action_ClearActions( false )

		bot:ActionQueue_UseAbility( abilityE )
		return

	end

	castQDesire, castQLocation = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbilityOnLocation( abilityQ, castQLocation )
		lastAbilityQTime = DotaTime()
		lastAbilityQLocation = castQLocation
		return
	end
	
	castASDesire, castASTarget = X.ConsiderAS()
	if ( castASDesire > 0 )
	then
		
		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityAS, castASTarget )
		return

	end


end

function X.ConsiderTarget()
	if not J.IsRunning( bot )
		or bot:HasModifier( "modifier_item_hurricane_pike_range" )
	then return  end

	local nAttackRange = bot:GetAttackRange() + 60
	if nAttackRange > 1600 then nAttackRange = 1600 end
	local nInAttackRangeWeakestEnemyHero = J.GetAttackableWeakestUnit( bot, nAttackRange, true, true )

	local nTargetUint = nil

	if J.IsValidHero( botTarget )
		and GetUnitToUnitDistance( botTarget, bot ) >  nAttackRange
		and J.IsValidHero( nInAttackRangeWeakestEnemyHero )
	then
		nTargetUint = nInAttackRangeWeakestEnemyHero
		bot:SetTarget( nTargetUint )
		return
	end

end

function X.ConsiderQ()

	if not J.CanCastAbility(abilityQ)
		or DotaTime() - lastAbilityQTime < 1.5
	then return 0 end

	local nCastRange = 1600	--abilityQ:GetCastRange()
	local nSkillLV = abilityQ:GetLevel()
	local nRadius = abilityQ:GetAOERadius()
	local nCastPoint = abilityQ:GetCastPoint()
	local botLocation = bot:GetLocation()

	local nEnemysLaneCreepsInSkillRange = bot:GetNearbyLaneCreeps( 1600, true )
	local nEnemysHeroesInSkillRange = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )

	local nCanHurtCreepsLocationAoE = bot:FindAoELocation( true, false, botLocation, nCastRange, nRadius, 0.8, 0 )
	local nCanHurtCreepCount = 0
	if nCanHurtCreepsLocationAoE ~= nil
		and J.GetInLocLaneCreepCount( bot, 1600, nRadius, nCanHurtCreepsLocationAoE.targetloc ) > 2	--检查半径内是否真的有小兵
	then
		nCanHurtCreepCount = nCanHurtCreepsLocationAoE.count
	end
	local nCanHurtHeroLocationAoE = bot:FindAoELocation( true, true, botLocation, nCastRange, nRadius-30, 0.8, 0 )

	--对多个敌方英雄使用
	if #nEnemysHeroesInSkillRange >= 2
		and ( nCanHurtHeroLocationAoE ~= nil and nCanHurtHeroLocationAoE.count >= 2 )
		and bot:GetActiveMode() ~= BOT_MODE_LANING
		and ( bot:GetActiveMode() ~= BOT_MODE_RETREAT or ( bot:GetActiveMode() == BOT_MODE_RETREAT and bot:GetActiveModeDesire() < 0.6 ) )
		and not X.IsAbiltyQCastedHere( nCanHurtHeroLocationAoE.targetloc, nRadius )
	then
		return BOT_ACTION_DESIRE_HIGH, nCanHurtHeroLocationAoE.targetloc
	end

	--对当前目标英雄使用
	if J.IsValidHero( botTarget )
		and not botTarget:HasModifier( "modifier_sniper_shrapnel_slow" )
		and J.CanCastOnNonMagicImmune( botTarget )
		and J.IsInRange( botTarget, bot, nCastRange + 300 )
		and ( nSkillLV >= 3 or bot:GetMana() >= nKeepMana )
		and not X.IsAbiltyQCastedHere( botTarget:GetLocation(), nRadius )
	then

		if botTarget:IsFacingLocation( J.GetEnemyFountain(), 30 )
			and J.GetHP( botTarget ) < 0.4
			and J.IsRunning( botTarget )
		then
			--追击减速当前目标
			for i=0, 800, 200
			do
				local nCastLocation = J.GetLocationTowardDistanceLocation( botTarget, J.GetEnemyFountain(), nRadius + 800 - i )
				if GetUnitToLocationDistance( bot, nCastLocation ) <= nCastRange + 200
				then
					return BOT_ACTION_DESIRE_HIGH, nCastLocation
				end
			end
		end

		--对当前目标使用技能
		local npcTargetLocInFuture = J.GetCorrectLoc( botTarget, nCastPoint + 1.8 )
		if J.GetLocationToLocationDistance( botTarget:GetLocation(), npcTargetLocInFuture ) > 300
			and botTarget:GetMovementDirectionStability() > 0.4
		then
			return BOT_ACTION_DESIRE_HIGH, npcTargetLocInFuture
		end

		--近处预测将到近处来的目标
		local castDistance = GetUnitToUnitDistance( bot, botTarget )
		if botTarget:IsFacingLocation( botLocation, 30 ) and J.IsMoving( botTarget )
		then
			if castDistance > 400
			then
				castDistance = castDistance - 200
			end
			return BOT_ACTION_DESIRE_HIGH, J.GetUnitTowardDistanceLocation( bot, botTarget, castDistance )
		end

		--远处预测将到远处去的目标
		if bot:IsFacingLocation( botTarget:GetLocation(), 30 )
		then
			if castDistance <= nCastRange - 200
			then
				castDistance = castDistance + 400
			else
				castDistance = nCastRange + 300
			end
			return BOT_ACTION_DESIRE_HIGH, J.GetUnitTowardDistanceLocation( bot, botTarget, castDistance )
		end

		--目标位置无规律
		return BOT_ACTION_DESIRE_HIGH, J.GetLocationTowardDistanceLocation( botTarget, J.GetEnemyFountain(), nRadius/2 )

	end

	--撤退时减速
	if J.IsRetreating( bot )
		and not bot:IsInvisible()
	then
		local nCanHurtHeroLocationAoENearby = bot:FindAoELocation( true, true, botLocation, nCastRange - 400, nRadius, 1.5, 0 )
		if nCanHurtHeroLocationAoENearby ~= nil
			and nCanHurtHeroLocationAoENearby.count >= 2
			and not X.IsAbiltyQCastedHere( nCanHurtHeroLocationAoENearby.targetloc, nRadius )
		then
			return BOT_ACTION_DESIRE_HIGH, nCanHurtHeroLocationAoENearby.targetloc
		end

		if bot:GetActiveModeDesire() > 0.8
		then
			local nEnemyNearby = J.GetNearbyHeroes(bot, 800, true, BOT_MODE_NONE )
			for _, npcEnemy in pairs( nEnemyNearby )
			do
				if J.IsValid( npcEnemy )
					and bot:WasRecentlyDamagedByHero( npcEnemy, 2.0 )
					and J.CanCastOnNonMagicImmune( npcEnemy )
				then
					local nCastLocation = ( botLocation + npcEnemy:GetLocation() )/2
					if not X.IsAbiltyQCastedHere( nCastLocation, nRadius )
					then
						--对特定位置使用技能
						return BOT_ACTION_DESIRE_HIGH, nCastLocation
					end
				end
			end
		end
	end

	--辅助保护撤退队友减速封路 (Proactive support Shrapnel zoning on enemies chasing retreating ally)
	local nNearbyAllies = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	for _, npcAlly in pairs( nNearbyAllies )
	do
		if J.IsValidHero( npcAlly )
			and npcAlly ~= bot
			and J.IsRetreating( npcAlly )
			and J.GetHP( npcAlly ) < 0.6
			and npcAlly:WasRecentlyDamagedByAnyHero( 2.0 )
		then
			for _, npcEnemy in pairs( nEnemysHeroesInSkillRange )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.IsChasingTarget( npcEnemy, npcAlly )
					and not npcEnemy:HasModifier( "modifier_sniper_shrapnel_slow" )
					and not X.IsAbiltyQCastedHere( npcEnemy:GetLocation(), nRadius )
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetExtrapolatedLocation( 0.8 )
				end
			end
		end
	end

	local bSupYieldLane = ( J.IsLaning( bot ) or J.IsInLaningPhase() )
		and not J.IsCore( bot )
		and J.IsThereNonSelfCoreNearby( 1200 )

	if #hEnemyHeroList == 0
		and not bSupYieldLane
		and nSkillLV >= 3
		and bot:GetActiveMode() ~= BOT_MODE_ATTACK
		and bot:GetActiveMode() ~= BOT_MODE_LANING
		and bot:GetMana() >= nKeepMana
		and #nEnemysLaneCreepsInSkillRange >= 2
		and nCanHurtCreepCount >= 5
		and ( nLV < 25 or nCanHurtCreepCount >= 7 )
		and ( nLV < 20 or GetUnitToLocationDistance( bot, nCanHurtCreepsLocationAoE.targetloc ) >= 1100 )
		and not X.IsAbiltyQCastedHere( nCanHurtCreepsLocationAoE.targetloc, nRadius )
	then
		return BOT_ACTION_DESIRE_HIGH, nCanHurtCreepsLocationAoE.targetloc
	end

	if J.IsFarming( bot ) and bot:GetMana() >= nKeepMana
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( 800 )
		if #nNeutralCreeps >= 4
			and J.IsValid( botTarget )
			and not J.CanKillTarget( botTarget, bot:GetAttackDamage() * 3.88 , DAMAGE_TYPE_PHYSICAL )
		then
			local nAoE = bot:FindAoELocation( true, false, botLocation, nCastRange, nRadius, 0.8, 0 )
			if nAoE ~= nil and nAoE.count >= 5
			then
				return BOT_ACTION_DESIRE_HIGH, nAoE.targetloc
			end
		end
	end

	if J.IsDoingRoshan( bot )
	then
		local nAttackTarget = bot:GetAttackTarget()
		if J.IsValid( nAttackTarget )
			and J.IsRoshan( nAttackTarget )
			and J.IsInRange( nAttackTarget, bot, nCastRange )
			and J.GetManaAfter( abilityQ:GetManaCost() ) > 0.4
			and not nAttackTarget:HasModifier( "modifier_sniper_shrapnel_slow" )
			and not X.IsAbiltyQCastedHere( nAttackTarget:GetLocation(), nRadius )
		then
			return BOT_ACTION_DESIRE_HIGH, nAttackTarget:GetLocation()
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
        and J.IsInRange( botTarget, bot, nRadius )
        and J.IsAttacking(bot)
		and not botTarget:HasModifier( "modifier_sniper_shrapnel_slow" )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	--farming: shrapnel neutral creep camps with 3+ creeps (higher mana threshold; Bot VM GetCurrentCharges is items-only)
	if J.IsFarming( bot )
		and #hEnemyHeroList == 0
		and J.GetManaAfter( abilityQ:GetManaCost() ) > 0.55
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		if #nNeutralCreeps >= 3
		then
			local nFarmAoE = bot:FindAoELocation( true, false, botLocation, nCastRange, nRadius, 0.8, 0 )
			if nFarmAoE ~= nil
				and nFarmAoE.count >= 3
				and not X.IsAbiltyQCastedHere( nFarmAoE.targetloc, nRadius )
			then
				return BOT_ACTION_DESIRE_HIGH, nFarmAoE.targetloc
			end
		end
	end

	return 0
end

-- 7.42: Take Aim has passive attack range (160/240/320/400)
-- plus an active component that grants bonus range (75/150/225/300) with a 65% self-slow.
function X.ConsiderE()

	if not J.CanCastAbility(abilityE)
		or bot:IsDisarmed()
		or J.IsRetreating( bot )
	then return BOT_ACTION_DESIRE_NONE end

	local nCloseEnemies = J.GetNearbyHeroes( bot, 400, true, BOT_MODE_NONE )
	if #nCloseEnemies > 0 then return BOT_ACTION_DESIRE_NONE end

	local nAttackRange = bot:GetAttackRange()
	local nActiveBonusRange = abilityE:GetSpecialValueInt( 'active_attack_range_bonus' )

	local npcTarget = bot:GetAttackTarget()
	
	if J.IsValidHero( npcTarget )
		and not npcTarget:IsAttackImmune()
		and J.IsInRange( bot, npcTarget, nAttackRange )
	then
		--低地打高地
		if GetHeightLevel( bot:GetLocation() ) < GetHeightLevel( npcTarget:GetLocation() )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
		
		--增加爆头几率
		if J.IsInRange( bot, npcTarget, nAttackRange - 100 )
			and J.IsAttacking( bot )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone( bot )
		and nActiveBonusRange > 0
		and J.IsValidHero( botTarget )
		and not botTarget:IsAttackImmune()
		and J.CanBeAttacked( botTarget )
		and not J.IsInRange( bot, botTarget, nAttackRange )
		and J.IsInRange( bot, botTarget, nAttackRange + nActiveBonusRange )
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderR()

	if not J.CanCastAbility(abilityR) then return 0 end

	local nCastRange = abilityR:GetCastRange()
	local nAttackRange = bot:GetAttackRange()
	if nAttackRange > 1550 then nAttackRange = 1550 end
	local nMagicDamage = abilityR:GetSpecialValueInt( 'damage' )
	local nAttackDamage = bot:GetAttackDamage()

	local nEnemysHerosCanSeen = GetUnitList( UNIT_LIST_ENEMY_HEROES )
	local nEnemysHerosInAttackRange = J.GetNearbyHeroes(bot, math.min(nAttackRange + 50, 1600), true, BOT_MODE_NONE )

	local nTempTarget = nEnemysHerosInAttackRange[1]
	if J.IsValidHero( botTarget )
		and J.IsInRange( bot, botTarget, nAttackRange + 50 )
	then nTempTarget = botTarget end

	local nWeakestEnemyHeroInCastRange = X.GetWeakestUnitInRangeExRadius( nEnemysHerosCanSeen, nCastRange, nAttackRange -300, bot )
	local nChannelingEnemyHeroInCastRange = X.GetChannelingUnitInRange( nEnemysHerosCanSeen, nCastRange, bot )
	local castRTarget = nil

	if J.IsValid( nWeakestEnemyHeroInCastRange )
	then
		local nDelay = X.GetCastPoint( bot, nWeakestEnemyHeroInCastRange )
		local nCombinedDamage = X.GetAssassinateDamage( nWeakestEnemyHeroInCastRange, nMagicDamage, nAttackDamage, nDelay )
		local nPredictedHealth = nWeakestEnemyHeroInCastRange:GetHealth()
			+ nWeakestEnemyHeroInCastRange:GetHealthRegen() * nDelay
		if ( nCombinedDamage > 0 and nPredictedHealth <= nCombinedDamage )
			or ( X.ShouldUseR( nTempTarget, nWeakestEnemyHeroInCastRange, nMagicDamage, nAttackDamage ) and ( bot:GetMana() > nKeepMana * 1.28 or bot:HasScepter() ) )
		then
			castRTarget = nWeakestEnemyHeroInCastRange
			return BOT_ACTION_DESIRE_HIGH, castRTarget
		end
	end

	if J.IsValid( nChannelingEnemyHeroInCastRange )
		and not bot:IsInvisible()
		and not J.IsRetreating( bot )
	then
		castRTarget = nChannelingEnemyHeroInCastRange
		return BOT_ACTION_DESIRE_HIGH, castRTarget
	end

	-- Scepter / support Assassinate stun peel for a retreating low-HP ally
	if bot:HasScepter()
		and not bot:IsInvisible()
		and not J.IsRetreating( bot )
	then
		for _, npcAlly in pairs( J.GetNearbyHeroes( bot, 1400, false, BOT_MODE_NONE ) )
		do
			if J.IsValidHero( npcAlly )
				and npcAlly ~= bot
				and J.IsRetreating( npcAlly )
				and J.GetHP( npcAlly ) < 0.45
				and npcAlly:WasRecentlyDamagedByAnyHero( 2.0 )
			then
				for _, npcEnemy in pairs( nEnemysHerosCanSeen )
				do
					if J.IsValidHero( npcEnemy )
						and J.IsInRange( bot, npcEnemy, nCastRange )
						and J.CanCastOnNonMagicImmune( npcEnemy )
						and J.IsChasingTarget( npcEnemy, npcAlly )
						and not J.IsDisabled( npcEnemy )
					then
						return BOT_ACTION_DESIRE_HIGH, npcEnemy
					end
				end
			end
		end
	end

	return 0
end

function X.GetWeakestUnitInRangeExRadius( nUnits, nRange, nRadius, bot )
	if nUnits[1] == nil then return nil end

	local nAttackRange = bot:GetAttackRange()
	local nAttackDamage = bot:GetAttackDamage()
	local weakestUnit = nil
	local weakestHealth = 9999
	for _, unit in pairs( nUnits )
	do
		if J.IsInRange( unit, bot, nRange )
			and not J.IsInRange( unit, bot, nRadius )
			and J.CanCastOnNonMagicImmune( unit )
			and not J.IsOtherAllyCanKillTarget( bot, unit )
			and unit:GetHealth() < weakestHealth
			and not unit:HasModifier( "modifier_teleporting" )
			and not ( J.IsInRange( unit, bot, nAttackRange )
					  and J.CanKillTarget( unit, nAttackDamage, DAMAGE_TYPE_PHYSICAL ) )
		then
			weakestUnit = unit
			weakestHealth = unit:GetHealth()
		end
	end

	return weakestUnit
end

function X.GetChannelingUnitInRange( nUnits, nRange, bot )

	if nUnits[1] == nil then return nil end

	local channelingUnit = nil
	for _, unit in pairs( nUnits )
	do
		if J.IsInRange( unit, bot, nRange )
			and not unit:IsMagicImmune()
			and unit:IsChanneling()
			and not ( unit:HasModifier( "modifier_teleporting" )
					  and X.GetCastPoint( bot, unit ) > J.GetModifierTime( unit, "modifier_teleporting" ) )
		then
			channelingUnit = unit
			break
		end
	end

	return channelingUnit
end

function X.GetCastPoint( bot, unit )

		local nCastTime = (abilityR ~= nil and not abilityR:IsNull() and abilityR:GetCastPoint() or 0)

		local nDist = GetUnitToUnitDistance( bot, unit )
		local nDistTime = nDist/2500

		return nCastTime + nDistTime

end

function X.HasAssassinateImmunity( target, nDelay )

	if target:HasModifier( "modifier_abaddon_borrowed_time" )
		and J.GetModifierTime( target, "modifier_abaddon_borrowed_time" ) >= nDelay
	then
		return true
	end

	if target:HasModifier( "modifier_dazzle_shallow_grave" )
		and J.GetModifierTime( target, "modifier_dazzle_shallow_grave" ) >= nDelay
	then
		return true
	end

	if target:HasModifier( "modifier_oracle_false_promise_timer" )
		and J.GetModifierTime( target, "modifier_oracle_false_promise_timer" ) >= nDelay
	then
		return true
	end

	if target:HasModifier( "modifier_templar_assassin_refraction_absorb" )
		and J.GetModifierTime( target, "modifier_templar_assassin_refraction_absorb" ) >= nDelay
	then
		return true
	end

	return false
end

function X.GetAssassinateDamage( target, nMagicDamage, nAttackDamage, nDelay )

	if X.HasAssassinateImmunity( target, nDelay )
	then
		return 0
	end

	local nAmpMagicDamage = nMagicDamage * ( 1 + bot:GetSpellAmp() )
	local nPhysDmg = target:IsAttackImmune() and 0 or ( nAttackDamage or 0 )

	local nEstMagic = target:GetActualIncomingDamage( nAmpMagicDamage, DAMAGE_TYPE_MAGICAL )
	local nEstPhys = nPhysDmg > 0 and target:GetActualIncomingDamage( nPhysDmg, DAMAGE_TYPE_PHYSICAL ) or 0
	local nCombinedDamage = nEstMagic + nEstPhys

	if target:HasModifier( "modifier_medusa_mana_shield" )
	then
		local nMaxReduce = nCombinedDamage * 0.98
		if target:GetMana() * 2.8 >= nMaxReduce
		then
			nCombinedDamage = nCombinedDamage * 0.04
		else
			nCombinedDamage = nCombinedDamage * 0.02 + nMaxReduce - target:GetMana() * 2.8
		end
	end

	if target:GetUnitName() == "npc_dota_hero_bristleback"
		and not target:IsFacingLocation( bot:GetLocation(), 120 )
	then
		nCombinedDamage = nCombinedDamage * 0.7
	end

	if target:HasModifier( "modifier_kunkka_ghost_ship_damage_delay" )
	then
		local buffTime = J.GetModifierTime( target, "modifier_kunkka_ghost_ship_damage_delay" )
		if buffTime >= nDelay then nCombinedDamage = nCombinedDamage * 0.55 end
	end

	return nCombinedDamage
end

function X.IsAbiltyQCastedHere( nLoc, nRadius )

	if J.GetLocationToLocationDistance( lastAbilityQLocation, nLoc ) > nRadius * 1.14
	then
		return false
	end

	return true
end

--判定是否在不能击杀目标的情况下对目标使用大招
--1, 该目标为队友准备攻击的目标且自己没有攻击范围内的攻击目标
--2, 能与宙斯合力击杀目标

function X.ShouldUseR( nAttackTarget, nEnemy, nMagicDamage, nAttackDamage )
	if J.IsRetreating( bot )
		or ( J.IsValidHero( nAttackTarget ) and J.CanBeAttacked( nAttackTarget )
			and ( GetUnitToUnitDistance( bot, nAttackTarget ) <= bot:GetAttackRange() -300
					or J.CanKillTarget( nAttackTarget, bot:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL ) ) )
	then
		return false
	end

	if J.IsValid( nEnemy )
	then
		local nDelay = X.GetCastPoint( bot, nEnemy )
		if nEnemy:HasModifier( "modifier_abaddon_borrowed_time" )
			and J.GetModifierTime( nEnemy, "modifier_abaddon_borrowed_time" ) >= nDelay
		then
			return false
		end

		local numPlayer =  GetTeamPlayers( GetTeam() )
		for i = 1, #numPlayer
		do
			local member =  GetTeamMember( i )
			if J.IsValid( member )
				and member ~= bot
				and GetUnitToUnitDistance( member, nEnemy ) <= 600
				and ( member:IsFacingLocation( nEnemy:GetLocation(), 20 )
						or not ( J.IsValidHero( nAttackTarget ) and GetUnitToUnitDistance( bot, nAttackTarget ) <= bot:GetAttackRange() ) )
			then
				return true
			end

			if J.IsValid( member )
				and member:GetUnitName() == "npc_dota_hero_zuus"
				and not J.CanNotUseAbility( member )
				and not X.HasAssassinateImmunity( nEnemy, nDelay )
			then
				local zAbility = member:GetAbilityByName( "zuus_thundergods_wrath" )
				if zAbility ~= nil and J.CanCastAbility(zAbility)
				then
					local zAbilityDamage = zAbility:GetAbilityDamage() * ( 1 + member:GetSpellAmp() )
					local nSniperDamage = X.GetAssassinateDamage( nEnemy, nMagicDamage, nEnemy:IsAttackImmune() and 0 or ( nAttackDamage or 0 ), nDelay )
					local nZeusDamage = nEnemy:GetActualIncomingDamage( zAbilityDamage, DAMAGE_TYPE_MAGICAL )
					if nEnemy:HasModifier( "modifier_medusa_mana_shield" )
					then
						local nTotalRaw = nZeusDamage + nSniperDamage
						local nMaxReduce = nTotalRaw * 0.98
						if nEnemy:GetMana() * 2.8 >= nMaxReduce
						then
							nZeusDamage = nZeusDamage * 0.04
						end
					end
					if nEnemy:GetHealth() + 66 < nZeusDamage + nSniperDamage
					then
						return true
					end
				end
			end
		end
	end

	return false
end


function X.ConsiderAS()

	if abilityAS == nil then
		abilityAS = bot:GetAbilityByName( 'sniper_concussive_grenade' )
	end

	if not J.CanCastAbility( abilityAS )
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius = 375
	local nCastRange = abilityAS:GetCastRange()
	local nCastPoint = abilityAS:GetCastPoint()
	local nManaCost = abilityAS:GetManaCost()


	if J.IsRetreating( bot )
	then
		local enemyHeroList = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE )
		local targetHero = enemyHeroList[1]
		if J.IsValidHero( targetHero )
			and J.CanCastOnNonMagicImmune( targetHero )
			and not targetHero:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
		end		
	end
	

	if J.IsInTeamFight( bot, 1400 )
	then
		local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, nAoeLoc
		end		
	end
	

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	-- Ally peel with Concussive Grenade knockback/disarm
	local nNearbyAllies = J.GetNearbyHeroes( bot, nCastRange, false, BOT_MODE_NONE )
	for _, npcAlly in pairs( nNearbyAllies )
	do
		if J.IsValidHero( npcAlly )
			and npcAlly ~= bot
			and J.IsRetreating( npcAlly )
			and J.GetHP( npcAlly ) < 0.55
			and npcAlly:WasRecentlyDamagedByAnyHero( 2.0 )
		then
			local nChasers = J.GetEnemiesNearLoc( npcAlly:GetLocation(), nRadius )
			if nChasers ~= nil and J.IsValidHero( nChasers[1] )
				and J.IsInRange( bot, nChasers[1], nCastRange )
				and J.CanCastOnNonMagicImmune( nChasers[1] )
			then
				return BOT_ACTION_DESIRE_HIGH, nChasers[1]:GetLocation()
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end


return X
-- dota2jmz@163.com QQ:2462331592..
