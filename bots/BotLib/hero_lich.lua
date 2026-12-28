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
						['t15'] = {0, 10},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
	{1,2,1,3,1,6,1,2,2,2,6,3,3,3,6}, -- core (pos1/2/3: max Frost Blast -> Frost Shield, early value Sinister Gaze)
	{1,3,1,2,1,6,1,3,2,3,6,3,2,2,6}, -- support (pos4/5: max Frost Blast -> Sinister Gaze / Frost Shield utility)
}

local nAbilityBuildList = ( sRole == 'pos_4' or sRole == 'pos_5' ) and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_double_tango",
	"item_faerie_fire",
	"item_enchanted_mango",
	"item_blood_grenade",

	"item_boots",
	"item_magic_wand",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_blink",--
	"item_force_staff",--
	"item_aeon_disk",--
	"item_boots_of_bearing",--
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_double_tango",
	"item_faerie_fire",
	"item_enchanted_mango",
	"item_blood_grenade",

	"item_boots",
	"item_magic_wand",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_blink",--
	"item_force_staff",--
	"item_aeon_disk",--
	"item_boots_of_bearing",--
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_crystal_maiden_outfit",
	"item_kaya",
	"item_kaya_and_sange",--
	"item_aghanims_shard",
	"item_shivas_guard",--
	"item_black_king_bar",--
	"item_sheepstick",--
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_travel_boots",
	"item_refresher",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_crystal_maiden_outfit",
    "item_kaya",
	"item_force_staff",
	"item_kaya_and_sange",--
	"item_rod_of_atos",
	"item_aghanims_shard",
	"item_hurricane_pike",--
	"item_shivas_guard",--
	"item_octarine_core",--
	"item_gungir",--
	"item_moon_shard",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = {
	"item_crystal_maiden_outfit",
    "item_kaya",
	"item_force_staff",
	"item_kaya_and_sange",--
    "item_dagon_2",
	"item_rod_of_atos",
	"item_aghanims_shard",
	"item_dagon_5",--
	"item_hurricane_pike",--
	"item_shivas_guard",--
	-- "item_sheepstick",--
	"item_gungir",--
	"item_moon_shard",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_travel_boots_2",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_aeon_disk", "item_magic_wand",
	"item_ultimate_scepter", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_priest' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = true
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
		and hMinionUnit:GetUnitName() ~= 'npc_dota_lich_ice_spire'
	then
		Minion.IllusionThink( hMinionUnit )
	end

end


--[[

"npc_dota_hero_lich"

"Ability1"		"lich_frost_nova"
"Ability2"		"lich_frost_shield"
"Ability3"		"lich_sinister_gaze"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"lich_chain_frost"
"Ability10"		"special_bonus_hp_200"
"Ability11"		"special_bonus_movement_speed_20"
"Ability12"		"special_bonus_attack_damage_120"
"Ability13"		"special_bonus_unique_lich_3"
"Ability14"		"special_bonus_cast_range_150"
"Ability15"		"special_bonus_unique_lich_4"
"Ability16"		"special_bonus_unique_lich_1"
"Ability17"		"special_bonus_unique_lich_2"


modifier_lich_attack_slow
modifier_lich_attack_slow_debuff
modifier_lich_frostnova_slow
modifier_lich_sinister_gaze
modifier_lich_dark_sorcery_buff
modifier_lich_frost_aura_aura
modifier_lich_frost_aura
modifier_lich_frost_aura_slow
modifier_lich_chainfrost_slow
modifier_lich_frost_armor_autocast
modifier_lich_frost_armor
modifier_lich_frostarmor_slow
modifier_lich_frost_shield
modifier_lich_frost_shield_slow
modifier_lich_chain_frost_thinker

--]]


local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityAS = bot:GetAbilityByName( 'lich_ice_spire' )
local abilitySacrifice = bot:GetAbilityByName( 'lich_death_charge' )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local talent1 = bot:GetAbilityByName( sTalentList[1] )
local talent2 = bot:GetAbilityByName( sTalentList[2] )
local talent7 = bot:GetAbilityByName( sTalentList[7] )

local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castETarget
local castRDesire, castRTarget
local castASDesire, castASTarget
local castSacrificeDesire, castSacrificeTarget


local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0
local eChannelTarget = nil

local function GetNearbyCreepsAroundUnit( hSourceCreeps, hUnit, nRadius )
	local tResult = {}
	if hSourceCreeps == nil or not J.IsValid( hUnit ) then return tResult end
	for _, creep in pairs( hSourceCreeps )
	do
		if J.IsValid( creep ) and GetUnitToUnitDistance( hUnit, creep ) <= nRadius
		then
			tResult[#tResult + 1] = creep
		end
	end
	return tResult
end


function X.SkillsComplement()


	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityAS = bot:GetAbilityByName( 'lich_ice_spire' )
	abilitySacrifice = bot:GetAbilityByName( 'lich_death_charge' )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	talent1 = bot:GetAbilityByName( sTalentList[1] )
	talent2 = bot:GetAbilityByName( sTalentList[2] )
	talent7 = bot:GetAbilityByName( sTalentList[7] )

	-- Early-cancel controller for Sinister Gaze (E) channel:
	-- Only act when actively channeling lich_sinister_gaze (never cancel TP scrolls or Meteor Hammer).
	if bot:IsAlive() and not bot:IsStunned() and not bot:IsHexed() and bot:IsChanneling() then
		local activeAb = bot:GetCurrentActiveAbility()
		if activeAb ~= nil and not activeAb:IsNull() and activeAb:GetName() == 'lich_sinister_gaze' then
			local curHP = bot:GetHealth() / math.max( 1, bot:GetMaxHealth() )
			local bLethalThreat = ( J.IsRetreating( bot ) or curHP < 0.25 )
				and curHP < 0.35
				and bot:WasRecentlyDamagedByAnyHero( 1.0 )
			local bTargetInvalid = false
			if not bot:HasScepter() and eChannelTarget ~= nil then
				if not J.IsValid( eChannelTarget )
					or not eChannelTarget:IsAlive()
					or not J.CanCastOnNonMagicImmune( eChannelTarget )
				then
					bTargetInvalid = true
				end
			end
			if bLethalThreat or bTargetInvalid then
				eChannelTarget = nil
				bot:Action_ClearActions( true )
				return
			end
		end
	elseif not bot:IsChanneling() and not bot:IsUsingAbility() and not bot:IsCastingAbility() and not J.HasQueuedAction( bot ) then
		eChannelTarget = nil
	end

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end


	nKeepMana = 330
	aetherRange = 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	botTarget = J.GetProperTarget( bot )
	hEnemyList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1200 )


	local aether = J.IsItemAvailable( "item_aether_lens" )
	if aether ~= nil then aetherRange = 200 end
--	if talent1:IsTrained() then aetherRange = aetherRange + talent1:GetSpecialValueInt( "value" ) end


	castASDesire, castASTarget, sMotive = X.ConsiderAS()
	if ( castASDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityAS, castASTarget )
		return

	end

	castRDesire, castRTarget, sMotive = X.ConsiderR()
	if ( castRDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityR, castRTarget )
		return

	end

	castQDesire, castQTarget, sMotive = X.ConsiderQ()
	if ( castQDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
		return
	end

	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return
	end

	castEDesire, castETarget, sMotive = X.ConsiderE()
	if ( castEDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		eChannelTarget = castETarget
		if bot:HasScepter()
		then
			bot:ActionQueue_UseAbilityOnLocation( abilityE, castETarget:GetLocation() )
		else
			bot:ActionQueue_UseAbilityOnEntity( abilityE, castETarget )
		end
		return
	end

	castSacrificeDesire, castSacrificeTarget, sMotive = X.ConsiderSacrifice()
	if ( castSacrificeDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		bot:ActionQueue_UseAbilityOnEntity( abilitySacrifice, castSacrificeTarget )
		return
	end


end


function X.ConsiderQ()


	if not J.CanCastAbility(abilityQ) then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = abilityQ:GetCastRange() + aetherRange
	local nRealRange = nCastRange

	if #hEnemyList <= 2 and nCastRange < 700 then nCastRange = nCastRange + 100 end

	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nMainDamage = abilityQ:GetSpecialValueInt( 'damage' )
	local nAoeDamage = abilityQ:GetSpecialValueInt( "aoe_damage" )
	if talent2 ~= nil and not talent2:IsNull() and talent2:IsTrained() then nAoeDamage = nAoeDamage + talent2:GetSpecialValueInt( 'value' ) end
	local nDamage = nMainDamage + nAoeDamage
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nRadius = abilityQ:GetSpecialValueInt( "radius" )


	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange + 32, true, BOT_MODE_NONE )
	local nInBonusEnemyList = J.GetNearbyHeroes(bot, nCastRange + 150, true, BOT_MODE_NONE )
	local nEmemysCreepsInRange = bot:GetNearbyCreeps( nCastRange + 43, true )


	--击杀
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and J.WillMagicKillTarget( bot, npcEnemy, nDamage, nCastPoint )
		then
			if J.WillMagicKillTarget( bot, npcEnemy, nAoeDamage, nCastPoint )
			then
				local nBetterTarget = nil
				local nAllEnemyUnits = J.CombineTwoTable( nInRangeEnemyList, nEmemysCreepsInRange )
				for _, enemy in pairs( nAllEnemyUnits )
				do
					if J.IsValid( enemy )
						and enemy ~= npcEnemy
						and J.IsInRange( npcEnemy, enemy, nRadius )
						and J.CanCastOnNonMagicImmune( enemy )
						and J.CanCastOnTargetAdvanced( enemy )
					then
						nBetterTarget = enemy
						break
					end
				end

				if nBetterTarget ~= nil
				then
					return BOT_ACTION_DESIRE_HIGH, nBetterTarget, "Q-优化击杀:"..J.Chat.GetNormName( nBetterTarget )
				end
			end

			return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-击杀:"..J.Chat.GetNormName( npcEnemy )
		end
	end

	--团战
	if J.IsInTeamFight( bot, 1200 )
	then
		local npcMostAoeEnemy = nil
		local nMostAoeECount = 1
		local nAllEnemyUnits = J.CombineTwoTable( nInRangeEnemyList, nEmemysCreepsInRange )

		local nWeakestEnemy = nil
		local nWeakestEnemyHealth = 9999

		for _, npcEnemy in pairs( nAllEnemyUnits )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then

				local nEnemyHeroCount = J.GetAroundTargetEnemyHeroCount( npcEnemy, nRadius )
				if ( nEnemyHeroCount > nMostAoeECount )
				then
					nMostAoeECount = nEnemyHeroCount
					npcMostAoeEnemy = npcEnemy
				end

				if npcEnemy:IsHero()
				then
					local npcEnemyHealth = npcEnemy:GetHealth()
					if ( npcEnemyHealth < nWeakestEnemyHealth )
					then
						nWeakestEnemyHealth = npcEnemyHealth
						nWeakestEnemy = npcEnemy
					end
				end
			end
		end

		if ( npcMostAoeEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostAoeEnemy, "Q-团战最优目标:"..nMostAoeECount
		end

		if ( nWeakestEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, nWeakestEnemy, "Q-团战最弱目标:"..J.Chat.GetNormName( nWeakestEnemy )
		end
	end

	--对线
	if J.IsLaning( bot )
	then

		if nMP > 0.5
		then
			for _, npcEnemy in pairs( nInRangeEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and J.GetAttackEnemysAllyCreepCount( npcEnemy, 1400 ) >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-对线消耗:"..J.Chat.GetNormName( npcEnemy )
				end
			end
		end

		if J.IsCore( bot ) or not J.IsThereNonSelfCoreNearby( 1200 ) then
			local nEnemyCreeps = bot:GetNearbyLaneCreeps( 800, true )
			local nRangedManaThreshold = J.IsCore( bot ) and 0.35 or 0.45
			local nMeleeManaThreshold = J.IsCore( bot ) and 0.50 or 0.60
			for _, creep in pairs( nEnemyCreeps )
			do
				if J.IsValid( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
				then
					if ( J.IsKeyWordUnit( 'ranged', creep )
						or J.IsKeyWordUnit( 'siege', creep )
						or J.IsKeyWordUnit( 'flagbearer', creep ) )
						and nMP > nRangedManaThreshold
						and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
						and not J.IsAllysTarget( creep )
					then
						return BOT_ACTION_DESIRE_HIGH, creep, "Q-对线补刀远程"
					end

					if nMP > nMeleeManaThreshold
						and J.IsKeyWordUnit( 'melee', creep )
						and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
						and not J.WillKillTarget( creep, nDamage * 0.5, nDamageType, nCastPoint )
						and not J.IsAllysTarget( creep )
					then
						return BOT_ACTION_DESIRE_HIGH, creep, "Q-对线补刀近战"
					end
				end
			end
		end

	end

	--打架时先手
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 30 )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
		then
			if nSkillLV >= 2 or nMP > 0.68 or J.GetHP( botTarget ) < 0.48 or nHP < 0.28
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, "Q-攻击:"..J.Chat.GetNormName( botTarget )
			end
		end
	end


	--撤退时保护自己
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.IsInRange( bot, npcEnemy, nRealRange )
				and ( bot:WasRecentlyDamagedByHero( npcEnemy, 4.0 ) or nMP > 0.68
						or GetUnitToUnitDistance( bot, npcEnemy ) <= 400 )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-撤退时减速:"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end

	--打钱
	if J.IsFarming( bot ) and nSkillLV >= 2
		and J.IsAllowedToSpam( bot, nManaCost )
		and #hEnemyList == 0
		and not ( J.IsPushing( bot ) or J.IsDefending( bot ) )
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange + 100 )
		if #nNeutralCreeps >= 2
		then
			for _, creep in pairs( nNeutralCreeps )
			do
				if J.IsValid( creep )
					and bot:IsFacingLocation( creep:GetLocation(), 30 )
					and creep:GetHealth() >= 300
					and creep:GetMagicResist() < 0.3
					and J.GetAroundTargetEnemyUnitCount( creep, nRadius ) >= 2
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-打野:"..( #nNeutralCreeps )
				end
			end
		end
	end


	--推进
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
		and J.IsAllowedToSpam( bot, 30 )
		and nSkillLV >= 3
		and #hEnemyList == 0
	then
		local nEnemyCreeps = bot:GetNearbyLaneCreeps( 999, true )
		local nAllyCreeps = bot:GetNearbyLaneCreeps( 888, false )

		for _, creep in pairs( nEnemyCreeps )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and J.IsInRange( creep, bot, nCastRange + 300 )
			then

				if #nAllyCreeps == 0
					and J.GetAroundTargetEnemyUnitCount( creep, nRadius ) >= 4
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-推线AoE"
				end

				if ( J.IsKeyWordUnit( 'ranged', creep )
					or J.IsKeyWordUnit( 'siege', creep )
					or J.IsKeyWordUnit( 'flagbearer', creep ) )
					and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-推线补刀远程"
				end

				if J.IsKeyWordUnit( 'melee', creep )
					and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
					and ( J.GetAroundTargetEnemyUnitCount( creep, nRadius ) >= 2 or nMP > 0.8 )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-推线补刀近战"
				end

			end
		end

	end

	--打肉的时候输出
	if bot:GetActiveMode() == BOT_MODE_ROSHAN
		and bot:GetMana() >= 600
	then
		if J.IsRoshan( botTarget ) and J.GetHP( botTarget ) > 0.2
			and J.IsInRange( bot, botTarget, nRealRange )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, nRealRange)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	--通用受到伤害时保护自己
	if bot:WasRecentlyDamagedByAnyHero( 3.0 )
		and bot:GetActiveMode() ~= BOT_MODE_RETREAT
		and #nInRangeEnemyList >= 1
		and nSkillLV >= 4
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.IsInRange( bot, npcEnemy, nRealRange )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and bot:IsFacingLocation( npcEnemy:GetLocation(), 45 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-保护自己:"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end

	--通用消耗敌人
	if ( #hEnemyList > 0 or bot:WasRecentlyDamagedByAnyHero( 3.0 ) )
		and ( bot:GetActiveMode() ~= BOT_MODE_RETREAT or #hAllyList >= 2 )
		and #nInRangeEnemyList >= 1
		and nSkillLV >= 4 and bot:GetMana() > nKeepMana
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.IsInRange( bot, npcEnemy, nRealRange )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-消耗敌人:"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderW()


	if not J.CanCastAbility(abilityW) then return 0 end

	local nSkillLV = abilityW:GetLevel()
	local nCastRange = abilityW:GetCastRange() + aetherRange
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeAllyList = J.GetAlliesNearLoc( bot:GetLocation(), nCastRange + 50 )

	local nRadius = abilityW:GetSpecialValueInt( "radius" )

	--团战保护
	if J.IsInTeamFight( bot, 900 )
	then
		local nTargetAlly = nil
		local nMostScore = 39
		local nBotEnemyCreepList = bot:GetNearbyCreeps( 1600, true )

		for _, npcAlly in pairs( nInRangeAllyList )
		do
			local nEnemyHeroList = J.GetNearbyHeroes(npcAlly,  1600, true, BOT_MODE_NONE )
			local nEnemyCreepList = GetNearbyCreepsAroundUnit( nBotEnemyCreepList, npcAlly, 1000 )
			local nAllyScore = 0

			for _, npcEnemy in pairs( nEnemyHeroList )
			do
				if npcEnemy:GetAttackTarget() == npcAlly
					or npcEnemy:IsFacingLocation( npcAlly:GetLocation(), 12 )
				then
					nAllyScore = nAllyScore + 30
				end
			end

			for _, nCreep in pairs( nEnemyCreepList )
			do
				if nCreep:GetAttackTarget() == npcAlly
				then
					nAllyScore = nAllyScore + 10
				end
			end

			if nAllyScore > nMostScore
			then
				nTargetAlly = npcAlly
				nMostScore = nAllyScore
			end

		end

		if nTargetAlly ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, nTargetAlly, "W-团战保护:"..nMostScore
		end

	end


	--修塔兵营基地
	if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
	then
		local nTowerList = bot:GetNearbyTowers( nCastRange + 50, false )
		for _, target in pairs( nTowerList )
		do
			if J.IsValidBuilding( target )
				and target:GetMaxHealth() - target:GetHealth() > 600
				and ( #hEnemyList == 0 or hEnemyList[1]:GetAttackTarget() == target )
			then
				return BOT_ACTION_DESIRE_HIGH, target, "W-修塔"
			end
		end

		local nBarrackList = bot:GetNearbyBarracks( nCastRange + 50, false )
		for _, target in pairs( nBarrackList )
		do
			if J.IsValidBuilding( target )
				and target:GetMaxHealth() - target:GetHealth() > 800
				and ( #hEnemyList == 0 or hEnemyList[1]:GetAttackTarget() == target )
			then
				return BOT_ACTION_DESIRE_HIGH, target, "W-修兵营"
			end
		end

		local nAncient = GetAncient( GetTeam() )
		if J.IsInRange( bot, nAncient, nCastRange )
			and nAncient:GetMaxHealth() - nAncient:GetHealth() > 1000
		then
			return BOT_ACTION_DESIRE_HIGH, nAncient, "W-修基地"
		end
	end


	--肉山
	if J.IsDoingRoshan( bot )
	then
		if J.IsRoshan( botTarget )
			and botTarget:GetAttackTarget() ~= nil
		then
			local nRoshanTarget = botTarget:GetAttackTarget()
			for _, npcAlly in pairs( nInRangeAllyList )
			do
				if nRoshanTarget == npcAlly
				then
					return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-肉山"
				end
			end
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, 800)
		and J.IsAttacking(bot)
		then
			local hWeakestAlly = J.GetAttackableWeakestUnit(bot, nCastRange, true, false)
			if hWeakestAlly ~= nil then
				return BOT_ACTION_DESIRE_HIGH, hWeakestAlly, ''
			end
		end
	end

	--对每个友军
	for _, npcAlly in pairs( nInRangeAllyList )
	do
		--Aoe
		local nEnemyHeroList = J.GetNearbyHeroes(npcAlly,  nRadius -20, true, BOT_MODE_NONE )
		if #nEnemyHeroList >= 3
		then
			return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-Aoe:"..( #nEnemyHeroList )
		end

		--撤退
		if J.IsRetreating( npcAlly )
		then
			for _, npcEnemy in pairs( nEnemyHeroList )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnMagicImmune( npcEnemy )
					and ( npcAlly == npcEnemy:GetAttackTarget()
							or ( npcAlly:IsBot() and npcAlly:GetActiveModeDesire() > 0.85 )
							or npcAlly:WasRecentlyDamagedByHero( npcEnemy, 4.0 ) )
				then
					return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-保护队友:"..J.Chat.GetNormName( npcEnemy )
				end
			end
		end


		--进攻
		if J.IsGoingOnSomeone( npcAlly )
		then
			local allyTarget = J.GetProperTarget( npcAlly )
			if J.IsValidHero( allyTarget )
				and J.CanCastOnNonMagicImmune( allyTarget )
				and J.IsInRange( npcAlly, allyTarget, nRadius )
			then
				--protect
				if allyTarget:GetAttackTarget() == npcAlly
				then
					return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-保护被攻击队友"..J.Chat.GetNormName( allyTarget )
				end

				--assist
				if npcAlly:IsFacingLocation( allyTarget:GetLocation(), 20 )
					and not allyTarget:IsFacingLocation( npcAlly:GetLocation(), 120 )
					and J.IsRunning( allyTarget )
				then
					return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-辅助队友进攻"..J.Chat.GetNormName( allyTarget )
				end
			end
		end


		--推进
		if J.IsPushing( npcAlly ) and nSkillLV >= 4 and J.IsAllowedToSpam( bot, nManaCost )
			and #hAllyList <= 2 and #hEnemyList == 0
		then
			local nCreeps = GetNearbyCreepsAroundUnit( bot:GetNearbyLaneCreeps( 1600, true ), npcAlly, nRadius )
			if #nCreeps >= 4
				and not nCreeps[1]:HasModifier( "modifier_fountain_glyph" )
			then
				return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-带线推进"..( #nCreeps )
			end
		end


		--打野
		if J.IsFarming( npcAlly ) and nSkillLV >= 4 and J.IsAllowedToSpam( bot, nManaCost )
			and #hAllyList <= 3 and #hEnemyList == 0
		then
			local nCreeps = GetNearbyCreepsAroundUnit( bot:GetNearbyNeutralCreeps( 1600 ), npcAlly, nRadius )
			if #nCreeps >= 4
				and nCreeps[1]:GetMagicResist() < 0.3
			then
				return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-打野"..( #nCreeps )
			end
		end

		if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
			and J.IsAllowedToSpam( bot, nManaCost )
			and #hEnemyList == 0
		then
			if J.GetHP( npcAlly ) < 0.38
			then
				return BOT_ACTION_DESIRE_HIGH, npcAlly, "W-治疗队友:"..J.Chat.GetNormName( npcAlly )
			end
		end

	end

	--冰柱治疗/护盾 (Frost Shield heals Ice Spire 1 pip per tick)
	for _, unit in pairs( GetUnitList( UNIT_LIST_ALLIES ) or {} )
	do
		if J.IsValid( unit )
			and unit:GetUnitName() == 'npc_dota_lich_ice_spire'
			and J.IsInRange( bot, unit, nCastRange )
			and not unit:HasModifier( 'modifier_lich_frost_shield' )
			and unit:GetHealth() < unit:GetMaxHealth()
		then
			return BOT_ACTION_DESIRE_HIGH, unit, "W-治疗冰柱"
		end
	end

	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderE()


	if not J.CanCastAbility(abilityE) then return 0 end

	local nSkillLV = abilityE:GetLevel()
	local nCastRange = abilityE:GetCastRange() + aetherRange

	if #hEnemyList <= 2 and nCastRange < 630 then nCastRange = nCastRange + 150 end

	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nDamage = abilityE:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange + 50, true, BOT_MODE_NONE )


	--打断
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValidHero( npcEnemy )
		then
			if npcEnemy:IsChanneling()
				and J.CanCastOnNonMagicImmune( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'E-打断施法:'..J.Chat.GetNormName( npcEnemy )
			end

			if J.IsCastingUltimateAbility( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'E-打断大招:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	--团战中对输出最强的敌人使用
	if J.IsInTeamFight( bot, 900 )
	then
		local nInBonusEnemyList = J.GetEnemyList( bot, nCastRange + 420 )
		if #nInBonusEnemyList >= 2 or #hAllyList >= 3
		then
			local npcMostDangerousEnemy = nil
			local nMostDangerousDamage = 0

			for _, npcEnemy in pairs( nInBonusEnemyList )
			do
				if J.IsValid( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and not J.IsDisabled( npcEnemy )
					and not npcEnemy:IsDisarmed()
				then
					local npcEnemyDamage = npcEnemy:GetEstimatedDamageToTarget( false, bot, 3.0, DAMAGE_TYPE_PHYSICAL )
					if ( npcEnemyDamage > nMostDangerousDamage )
					then
						nMostDangerousDamage = npcEnemyDamage
						npcMostDangerousEnemy = npcEnemy
					end
				end
			end

			if npcMostDangerousEnemy ~= nil
				and J.IsInRange( bot, npcMostDangerousEnemy, nCastRange + 50 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy, 'E-团战控制:'..J.Chat.GetNormName( npcMostDangerousEnemy )
			end

		end
	end


	--牵引
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 32 )
			and not J.IsInRange( bot, botTarget, nCastRange -200 )
			and bot:IsFacingLocation( botTarget:GetLocation(), 30 )
			and not botTarget:IsFacingLocation( bot:GetLocation(), 100 )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, 'E-攻击:'..J.Chat.GetNormName( botTarget )
		end
	end


	--肉山
	if J.IsDoingRoshan( bot ) and nMP > 0.6
	then
		if J.IsRoshan( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and not J.IsDisabled( botTarget )
			and not botTarget:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, "E-肉山"
		end
	end


	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderR()


	if not J.CanCastAbility(abilityR) then return 0 end

	local nSkillLV = abilityR:GetLevel()
	local nCastRange = abilityR:GetCastRange() + aetherRange
	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()
	local nDamage = abilityR:GetSpecialValueInt( 'damage' )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange + 50, true, BOT_MODE_NONE )

	local nRadius = abilityR:GetSpecialValueInt( 'jump_range' )/2

	--击杀
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
		then
			local nDelayTime = nCastPoint + GetUnitToUnitDistance( bot, npcEnemy )/850
			if J.WillMagicKillTarget( bot, npcEnemy, nDamage, nDelayTime )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'R-直接击杀:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	--Aoe
	if #nInRangeEnemyList >= 1
	then
		local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			for _, npcEnemy in pairs( nInRangeEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and J.IsInLocRange( npcEnemy, nAoeLoc, nRadius )
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'R-Aoe:'..J.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end


	--进攻
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
		then
			local nEnemyCreepList = GetNearbyCreepsAroundUnit( bot:GetNearbyCreeps( 1600, true ), botTarget, nRadius * 1.9 )
			local nEnemyHeroList = J.GetNearbyHeroes(botTarget,  nRadius * 1.9, false, BOT_MODE_NONE )
			local bHasNearbySpire = false
			for _, unit in pairs( GetUnitList( UNIT_LIST_ALLIES ) or {} )
			do
				if J.IsValid( unit )
					and unit:GetUnitName() == 'npc_dota_lich_ice_spire'
					and J.IsInRange( botTarget, unit, nRadius * 1.9 )
				then
					bHasNearbySpire = true
					break
				end
			end
			if #nEnemyCreepList >= 2 or #nEnemyHeroList >= 2 or bHasNearbySpire or nHP < 0.28
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, 'R-攻击:'..J.Chat.GetNormName( botTarget )
			end
		end
	end


	--撤退
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and bot:WasRecentlyDamagedByHero( npcEnemy, 4.0 )
			then
				local nEnemyCreepList = GetNearbyCreepsAroundUnit( bot:GetNearbyCreeps( 1600, true ), npcEnemy, nRadius * 1.9 )
				local nEnemyHeroList = J.GetNearbyHeroes(npcEnemy,  nRadius * 1.9, false, BOT_MODE_NONE )
				if #nEnemyCreepList + #nEnemyHeroList >= 2 or nHP < 0.38
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'R-撤退时减速:'..J.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderAS()

	if not J.CanCastAbility( abilityAS )
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius = abilityAS:GetSpecialValueInt( 'aura_radius' )
	if nRadius <= 0 then nRadius = 550 end
	local nCastRange = abilityAS:GetCastRange() + aetherRange
	local nCastPoint = abilityAS:GetCastPoint()
	local nManaCost = abilityAS:GetManaCost()

	-- Chain Frost combo: drop Ice Spire for an isolated enemy hero in Chain Frost range
	if abilityR ~= nil and J.CanCastAbility(abilityR)
		and not J.IsRetreating( bot )
		and ( J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot, 1400 ) )
		and bot:GetMana() >= nManaCost + abilityR:GetManaCost()
	then
		local nComboRange = math.min( nCastRange, abilityR:GetCastRange() + aetherRange )
		local nJumpRange = abilityR:GetSpecialValueInt( 'jump_range' )
		if nJumpRange <= 0 then nJumpRange = 600 end
		local nInComboEnemyList = J.GetNearbyHeroes( bot, nComboRange, true, BOT_MODE_NONE )
		for _, npcEnemy in pairs( nInComboEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				local nNearbyCreeps = GetNearbyCreepsAroundUnit( bot:GetNearbyCreeps( 1600, true ), npcEnemy, nJumpRange * 0.95 )
				local nNearbyHeroes = J.GetNearbyHeroes( npcEnemy, nJumpRange * 0.95, false, BOT_MODE_NONE )
				local bHasNearbySpire = false
				for _, unit in pairs( GetUnitList( UNIT_LIST_ALLIES ) or {} )
				do
					if J.IsValid( unit )
						and unit:GetUnitName() == 'npc_dota_lich_ice_spire'
						and J.IsInRange( npcEnemy, unit, nJumpRange * 0.95 )
					then
						bHasNearbySpire = true
						break
					end
				end
				if #nNearbyCreeps < 2 and #nNearbyHeroes < 2 and not bHasNearbySpire
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), "AS-配合大招弹射:"..J.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end

	if J.IsRetreating( bot )
	then
		local enemyHeroList = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE )
		local targetHero = enemyHeroList[1]
		if J.IsValidHero( targetHero )
			and J.CanCastOnNonMagicImmune( targetHero )
		then
			return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
		end		
	end
	

	-- Reserve mana for Chain Frost if R is ready and Lich cannot afford both AS + R
	if abilityR ~= nil and J.CanCastAbility(abilityR)
		and bot:GetMana() < nManaCost + abilityR:GetManaCost()
	then
		return BOT_ACTION_DESIRE_NONE, 0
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
		local targetHero = J.GetProperTarget( bot )
		if J.IsValidHero( targetHero )
			and not J.IsSuspiciousIllusion( targetHero )
			and J.IsInRange( bot, targetHero, nCastRange )
			and J.CanCastOnNonMagicImmune( targetHero )
		then
			local bHasNearbySpire = false
			for _, unit in pairs( GetUnitList( UNIT_LIST_ALLIES ) or {} )
			do
				if J.IsValid( unit )
					and unit:GetUnitName() == 'npc_dota_lich_ice_spire'
					and J.IsInRange( targetHero, unit, nRadius )
				then
					bHasNearbySpire = true
					break
				end
			end
			if not bHasNearbySpire
			then
				return BOT_ACTION_DESIRE_HIGH, targetHero:GetLocation()
			end
		end
	end
	
	return BOT_ACTION_DESIRE_NONE, 0

end


function X.ConsiderSacrifice()

	if abilitySacrifice == nil
		or not J.CanCastAbility(abilitySacrifice)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	if J.IsRetreating( bot )
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	-- Bot VM GetCurrentCharges is items-only and logs C++ engine warnings when called
	-- on non-item abilities (see hero_sniper.lua); IsFullyCastable() already requires >= 1 charge.
	local nMissingMana = bot:GetMaxMana() - bot:GetMana()
	if nMissingMana <= bot:GetMaxMana() * 0.25
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = abilitySacrifice:GetCastRange()
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 700 end
	nCastRange = nCastRange + aetherRange

	local nAllyLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, false )
	local hBestCreep = nil
	local nHighestHP = 0
	for _, creep in pairs( nAllyLaneCreeps )
	do
		if J.IsValid( creep )
			and creep:CanBeSeen()
			and not creep:IsAncientCreep()
			and not J.IsKeyWordUnit( 'siege', creep )
			and J.GetHP( creep ) >= 0.5
			and creep:GetHealth() > nHighestHP
		then
			nHighestHP = creep:GetHealth()
			hBestCreep = creep
		end
	end

	if hBestCreep ~= nil
	then
		return BOT_ACTION_DESIRE_HIGH, hBestCreep, "Sacrifice-回蓝"
	end

	return BOT_ACTION_DESIRE_NONE, nil

end


return X
-- dota2jmz@163.com QQ:2462331592..


