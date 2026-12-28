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
						['t25'] = {10, 0},
						['t20'] = {10, 0},
						['t15'] = {10, 0},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						{1,2,3,3,3,6,3,2,2,2,6,1,1,1,6},--core (pos1/2/3)
						{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--support (pos4/5: early Chaos Bolt + Reality Rift)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_bristleback_outfit",
	"item_armlet",
	"item_echo_sabre",
	"item_blink",
	"item_orchid",
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_harpoon",--
	"item_bloodthorn",--
	"item_overwhelming_blink",--
	"item_travel_boots",
	"item_skadi",--
	"item_moon_shard",
	"item_travel_boots_2",--
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_3'] = {
	"item_tank_outfit",
	"item_armlet",
	"item_echo_sabre",
	"item_blink",
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_harpoon",--
	"item_assault",--
	"item_overwhelming_blink",--
	"item_travel_boots",
	"item_heart",--
	"item_moon_shard",
	"item_travel_boots_2",--
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
	'item_priest_outfit',
	"item_blink",
	"item_solar_crest",--
	"item_aghanims_shard",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_guardian_greaves",--
	"item_lotus_orb",--
	"item_overwhelming_blink",--
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
	'item_priest_outfit',
	"item_blink",
	"item_solar_crest",--
	"item_aghanims_shard",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_pipe",--
	"item_guardian_greaves",--
	"item_overwhelming_blink",--
	"item_ultimate_scepter_2",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_power_treads",
	"item_quelling_blade",

	"item_blink",
	"item_bracer",

	"item_black_king_bar",
	"item_magic_wand",

	"item_glimmer_cape",
	"item_magic_wand",

	"item_force_staff",
	"item_urn_of_shadows",

	'item_travel_boots',
	'item_armlet',

	'item_travel_boots',
	'item_power_treads',
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_tank' }, {"item_power_treads", 'item_quelling_blade'} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )


X['bDeafaultAbility'] = true
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

npc_dota_hero_chaos_knight

"Ability1"		"chaos_knight_chaos_bolt"
"Ability2"		"chaos_knight_reality_rift"
"Ability3"		"chaos_knight_chaos_strike"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"chaos_knight_phantasm"
"Ability10"		"special_bonus_all_stats_5"
"Ability11"		"special_bonus_movement_speed_20"
"Ability12"		"special_bonus_strength_15"
"Ability13"		"special_bonus_cooldown_reduction_12"
"Ability14"		"special_bonus_gold_income_25"
"Ability15"		"special_bonus_unique_chaos_knight"
"Ability16"		"special_bonus_unique_chaos_knight_2"
"Ability17"		"special_bonus_unique_chaos_knight_3"

modifier_chaos_knight_reality_rift_debuff
modifier_chaos_knight_reality_rift_buff
modifier_chaos_knight_reality_rift
modifier_chaos_knight_chaos_strike
modifier_chaos_knight_chaos_strike_debuff
modifier_chaos_knight_phantasm
modifier_chaos_knight_phantasm_illusion

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityD = bot:GetAbilityByName( 'chaos_knight_armageddon' )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local talent6 = bot:GetAbilityByName( sTalentList[6] )
local abilityArmlet = nil

local castQDesire, castQTarget = 0
local castWDesire, castWTarget = 0
local castDDesire, castDLocation = 0, nil
local castRDesire = 0
local fArmageddonLockUntil = 0
local botTarget

local nKeepMana, nMP, nHP, nLV, hEnemyHeroList


function X.SkillsComplement()

	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityD = bot:GetAbilityByName( 'chaos_knight_armageddon' )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	talent6 = bot:GetAbilityByName( sTalentList[6] )

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	botTarget = J.GetProperTarget( bot )
	nKeepMana = 240
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	nLV = bot:GetLevel()
	hEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	abilityArmlet = J.IsItemAvailable( "item_armlet" )

	castRDesire = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		if abilityArmlet ~= nil
			and abilityArmlet:IsFullyCastable()
			and abilityArmlet:GetToggleState() == false
		then
			bot:ActionQueue_UseAbility( abilityArmlet )
		end

		bot:ActionQueue_UseAbility( abilityR )
		return
	end

	castDDesire, castDLocation = X.ConsiderD()
	if ( castDDesire > 0 )
	then
		J.SetQueuePtToINT( bot, false )
		bot:ActionQueue_UseAbilityOnLocation( abilityD, castDLocation )
		fArmageddonLockUntil = DotaTime() + 1.4
		return
	end

	if DotaTime() < fArmageddonLockUntil
		or bot:HasModifier( 'modifier_chaos_knight_armageddon_charge' )
	then
		return
	end

	castWDesire, castWTarget = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return
	end

	castQDesire, castQTarget = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
		return
	end



end

function X.ConsiderQ()

	if not J.CanCastAbility(abilityQ) then return BOT_ACTION_DESIRE_NONE end

	local nCastRange = abilityQ:GetCastRange()
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nSkillLV = abilityQ:GetLevel()
	local nMinDamage = abilityQ:GetSpecialValueInt( 'damage_min' )
	local nMaxDamage = abilityQ:GetSpecialValueInt( 'damage_max' )
	local nDamage = ( nMinDamage + nMaxDamage ) / 2
	if nDamage <= 0 then
		nDamage = 65 + nSkillLV * 57.5
	end
	if nMinDamage <= 0 then
		nMinDamage = 70 + nSkillLV * 20
	end

	local nEnemysHeroesInCastRange = J.GetNearbyHeroes(bot, nCastRange + 99, true, BOT_MODE_NONE )
	local nEnemysHeroesInView = J.GetNearbyHeroes(bot, 880, true, BOT_MODE_NONE )

	--击杀
	if #nEnemysHeroesInCastRange > 0 then
		for i=1, #nEnemysHeroesInCastRange do
			if J.IsValid( nEnemysHeroesInCastRange[i] )
				and J.CanCastOnNonMagicImmune( nEnemysHeroesInCastRange[i] )
				and J.CanCastOnTargetAdvanced( nEnemysHeroesInCastRange[i] )
				and nEnemysHeroesInCastRange[i]:GetHealth() < nEnemysHeroesInCastRange[i]:GetActualIncomingDamage( nDamage, DAMAGE_TYPE_MAGICAL )
				and not ( GetUnitToUnitDistance( nEnemysHeroesInCastRange[i], bot ) <= bot:GetAttackRange() + 60 )
				and not J.IsDisabled( nEnemysHeroesInCastRange[i] )
			then
				return BOT_ACTION_DESIRE_HIGH, nEnemysHeroesInCastRange[i]
			end
		end
	end

	--打断
	if #nEnemysHeroesInView > 0 then
		for i=1, #nEnemysHeroesInView do
			if J.IsValid( nEnemysHeroesInView[i] )
				and J.CanCastOnNonMagicImmune( nEnemysHeroesInView[i] )
				and J.CanCastOnTargetAdvanced( nEnemysHeroesInView[i] )
				and nEnemysHeroesInView[i]:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, nEnemysHeroesInView[i]
			end
		end
	end


	--团战
	if J.IsInTeamFight( bot, 1200 )
		and DotaTime() > 4 * 60
	then
		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0

		for _, npcEnemy in pairs( nEnemysHeroesInCastRange )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not npcEnemy:IsDisarmed()
			then
				local npcEnemyDamage = npcEnemy:GetEstimatedDamageToTarget( false, bot, 3.0, DAMAGE_TYPE_ALL )
				if ( npcEnemyDamage > nMostDangerousDamage )
				then
					nMostDangerousDamage = npcEnemyDamage
					npcMostDangerousEnemy = npcEnemy
				end
			end
		end

		if ( npcMostDangerousEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy
		end
	end


	--常规
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
			and not J.IsDisabled( botTarget )
			and not botTarget:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	--对线期间
	if J.IsLaning( bot )
	then
		local bSupYieldLane = J.IsLaning( bot ) and not J.IsCore( bot ) and J.IsThereNonSelfCoreNearby( 1200 )
		if not bSupYieldLane
			and nMP > 0.55
			and bot:GetMana() >= nManaCost + 70
		then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( math.min( nCastRange, 1600 ), true )
			local nAttackRange = bot:GetAttackRange()
			for _, creep in pairs( nLaneCreeps or {} )
			do
				if J.IsValid( creep )
					and J.CanBeAttacked( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
					and J.CanCastOnNonMagicImmune( creep )
					and ( J.IsKeyWordUnit( 'ranged', creep )
						  or J.IsKeyWordUnit( 'siege', creep )
						  or J.IsKeyWordUnit( 'flagbearer', creep ) )
				then
					local nDist = GetUnitToUnitDistance( bot, creep )
					if nDist > nAttackRange + 80
						and ( #nEnemysHeroesInView >= 1 or nDist > nAttackRange + 180 )
						and J.WillMagicKillTarget( bot, creep, nMinDamage, nCastPoint + nDist / 700 )
					then
						return BOT_ACTION_DESIRE_HIGH, creep
					end
				end
			end
		end
	end


	if J.IsRetreating( bot )
	then
		if J.IsValid( nEnemysHeroesInCastRange[1] )
			and J.CanCastOnNonMagicImmune( nEnemysHeroesInCastRange[1] )
			and J.CanCastOnTargetAdvanced( nEnemysHeroesInCastRange[1] )
			and not J.IsDisabled( nEnemysHeroesInCastRange[1] )
			and not nEnemysHeroesInCastRange[1]:IsDisarmed()
			and GetUnitToUnitDistance( bot, nEnemysHeroesInCastRange[1] ) <= nCastRange - 60
		then
			return BOT_ACTION_DESIRE_HIGH, nEnemysHeroesInCastRange[1]
		end
	end


	if bot:GetActiveMode() == BOT_MODE_ROSHAN
		and bot:GetMana() > 400
	then
		local target =  bot:GetAttackTarget()

		if target ~= nil and target:IsAlive()
			and J.GetHP( target ) > 0.2
			and not J.IsDisabled( target )
			and not target:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_LOW, target
		end
	end

	return BOT_ACTION_DESIRE_NONE
end


function X.ConsiderW()

	if not J.CanCastAbility(abilityW) or bot:IsRooted() then return BOT_ACTION_DESIRE_NONE end

	local nCastRange = abilityW:GetCastRange()
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nSkillLV = abilityW:GetLevel()
	local nDamage = 0
	local bIgnoreMagicImmune = talent6 ~= nil and not talent6:IsNull() and talent6:IsTrained()

	local nEnemysHeroesInCastRange = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange + 50 )
			and ( not J.IsInRange( bot, botTarget, 200 ) or not botTarget:HasModifier( 'modifier_chaos_knight_reality_rift_debuff' ) )
			and ( ( bIgnoreMagicImmune and J.CanCastOnMagicImmune( botTarget ) ) or J.CanCastOnNonMagicImmune( botTarget ) )
			and J.CanCastOnTargetAdvanced( botTarget )
			and not J.IsDisabled( botTarget )
			and ( not J.IsLaning( bot )
				  or J.GetHP( botTarget ) < 0.25
				  or ( botTarget:GetLocation() ~= nil and not J.IsLocHaveTower( 850, true, botTarget:GetLocation() ) ) )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end


	if J.IsRetreating( bot )
	then
		local enemies = J.GetNearbyHeroes(bot, 800, true, BOT_MODE_NONE )
		local creeps = bot:GetNearbyLaneCreeps( math.min( nCastRange, 1600 ), true )

		if J.IsValidHero( enemies[1] )
			and creeps ~= nil and creeps[1] ~= nil
			and enemies[1]:IsFacingLocation( bot:GetLocation(), 30 )
		then
			for _, creep in pairs( creeps )
			do
				if J.IsValid( creep )
					and ( ( bIgnoreMagicImmune and J.CanCastOnMagicImmune( creep ) ) or J.CanCastOnNonMagicImmune( creep ) )
				then
					local vCreepLoc = creep:GetLocation()
					if vCreepLoc ~= nil
						and bot:IsFacingLocation( vCreepLoc, 30 )
						and GetUnitToUnitDistance( bot, creep ) >= 650
					then
						return BOT_ACTION_DESIRE_LOW, creep
					end
				end
			end
		end
	end


	if J.IsFarming( bot )
		and nMP > 0.35
		and J.GetManaAfter( nManaCost ) > 0.25
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( math.min( nCastRange, 1600 ) )
		local hBestNeutral = nil
		local nBestNeutralHP = 0
		for _, creep in pairs( nNeutralCreeps or {} )
		do
			if J.IsValid( creep )
				and J.CanBeAttacked( creep )
				and ( ( bIgnoreMagicImmune and J.CanCastOnMagicImmune( creep ) ) or J.CanCastOnNonMagicImmune( creep ) )
				and not creep:HasModifier( 'modifier_chaos_knight_reality_rift_debuff' )
				and creep:GetHealth() > bot:GetAttackDamage() * 2.5
			then
				if creep:GetHealth() > nBestNeutralHP then
					nBestNeutralHP = creep:GetHealth()
					hBestNeutral = creep
				end
			end
		end
		if hBestNeutral ~= nil then
			return BOT_ACTION_DESIRE_HIGH, hBestNeutral
		end

		local nLaneCreeps = bot:GetNearbyLaneCreeps( math.min( nCastRange, 1600 ), true )
		local hBestLaneCreep = nil
		local nBestLaneHP = 0
		for _, creep in pairs( nLaneCreeps or {} )
		do
			if J.IsValid( creep )
				and J.CanBeAttacked( creep )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and ( ( bIgnoreMagicImmune and J.CanCastOnMagicImmune( creep ) ) or J.CanCastOnNonMagicImmune( creep ) )
				and not creep:HasModifier( 'modifier_chaos_knight_reality_rift_debuff' )
				and ( J.IsKeyWordUnit( 'siege', creep )
					  or J.IsKeyWordUnit( 'melee', creep )
					  or J.IsKeyWordUnit( 'flagbearer', creep ) )
				and creep:GetHealth() > bot:GetAttackDamage() * 2.5
			then
				local vCreepLoc = creep:GetLocation()
				if vCreepLoc ~= nil
					and not J.IsLocHaveTower( 850, true, vCreepLoc )
					and creep:GetHealth() > nBestLaneHP
				then
					nBestLaneHP = creep:GetHealth()
					hBestLaneCreep = creep
				end
			end
		end
		if hBestLaneCreep ~= nil then
			return BOT_ACTION_DESIRE_HIGH, hBestLaneCreep
		end
	end


	if hEnemyHeroList[1] == nil
		and bot:GetAttackDamage() >= 150
	then
		local nCreeps = bot:GetNearbyLaneCreeps( 1000, true )
		for i=1, #nCreeps
		do
			local creep = nCreeps[#nCreeps -i + 1]
			if J.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and J.IsKeyWordUnit( "ranged", creep )
				and GetUnitToUnitDistance( bot, creep ) >= 350
				and ( creep:GetLocation() == nil or not J.IsLocHaveTower( 850, true, creep:GetLocation() ) )
			then
				return BOT_ACTION_DESIRE_LOW, creep
			end
		end
	end

	if J.IsDoingRoshan(bot) then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.CanBeAttacked(botTarget)
		and J.GetHP(botTarget) > 0.5
		and J.IsAttacking(bot)
		and (J.IsEarlyGame() or J.IsMidGame())
		and J.GetManaAfter((abilityR ~= nil and not abilityR:IsNull() and abilityR:GetManaCost() or 0)) > 0.35
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsDoingTormentor(bot) then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.CanBeAttacked(botTarget)
		and J.GetHP(botTarget) > 0.5
		and J.IsAttacking(bot)
		and (J.IsEarlyGame() or J.IsMidGame())
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	return BOT_ACTION_DESIRE_NONE

end

function X.ConsiderR()

	if not J.CanCastAbility(abilityR) or bot:DistanceFromFountain() < 500 then return BOT_ACTION_DESIRE_NONE end

	local nNearbyAllyHeroes = J.GetAlliesNearLoc( bot:GetLocation(), 1200 )
	local nNearbyEnemyHeroes = J.GetEnemyList( bot, 1600 )
	local nNearbyEnemyTowers = bot:GetNearbyTowers( 700, true )
	local nNearbyEnemyBarracks = bot:GetNearbyBarracks( 400, true )
	local nNearbyAlliedCreeps = bot:GetNearbyLaneCreeps( 1000, false )
	local nCastRange = J.CanCastAbility(abilityW) and 1200 or 900

	-- if #nNearbyAllyHeroes + #nNearbyEnemyHeroes >= 3
		-- and  #hEnemyHeroList - #nNearbyAllyHeroes <= 2
		-- and  ( #nNearbyEnemyHeroes >= 2 or ( #hEnemyHeroList <= 1 and #nNearbyEnemyHeroes >= 1 ) )
	-- then
	  	-- return BOT_ACTION_DESIRE_HIGH
	-- end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnMagicImmune( botTarget )
			--and #nNearbyAllyHeroes - #nNearbyEnemyHeroes <= 2
			and ( J.GetHP( botTarget ) > 0.5
				  or nHP < 0.7
				  or #nNearbyEnemyHeroes >= 2 )

		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end


	if J.IsInTeamFight( bot, 1200 )
	then
		if #nNearbyEnemyHeroes >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end


	if J.IsPushing( bot )
		and DotaTime() > 8 * 30
	then
		if ( #nNearbyEnemyTowers >= 1 or #nNearbyEnemyBarracks >= 1 )
			and #nNearbyAlliedCreeps >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end


	if bot:GetActiveMode() == BOT_MODE_RETREAT
		and nHP >= 0.5
		and J.IsValidHero( nNearbyEnemyHeroes[1] )
		and GetUnitToUnitDistance( bot, nNearbyEnemyHeroes[1] ) <= 700
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderD()
	if not J.CanCastAbility(abilityD) or bot:IsRooted() then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	if J.IsGoingOnSomeone(bot) then
		if J.IsValidHero(botTarget)
		and J.IsInRange(bot, botTarget, 1600)
		and not J.IsInRange(bot, botTarget, 300)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		then
			local vTargetLoc = botTarget:GetLocation()
			local nDist = GetUnitToLocationDistance(bot, vTargetLoc)
			return BOT_ACTION_DESIRE_HIGH, J.GetXUnitsTowardsLocation2(bot:GetLocation(), vTargetLoc, nDist + 250)
		end
	end

	if J.IsInTeamFight(bot, 1200) then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 1200, 350, 0, 0)
		if nLocationAoE.count >= 2 then
			local nDist = GetUnitToLocationDistance(bot, nLocationAoE.targetloc)
			if nDist > 300 then
				return BOT_ACTION_DESIRE_HIGH, J.GetXUnitsTowardsLocation2(bot:GetLocation(), nLocationAoE.targetloc, nDist + 200)
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

return X
-- dota2jmz@163.com QQ:2462331592..
