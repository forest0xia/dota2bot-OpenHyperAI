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
						{--pos2
							['t25'] = {0, 10},
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {0, 10},
						},
						{--pos1,3
							['t25'] = {0, 10},
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {0, 10},
						},
						{--pos4,5
							['t25'] = {0, 10}, -- [7] +75 Spell Area of Effect
							['t20'] = {0, 10}, -- [5] -4s Torrent Cooldown
							['t15'] = {0, 10}, -- [3] +25% Torrent Damage/Knock Up Duration
							['t10'] = {0, 10}, -- [1] +1s Admiral's Rum Buff Duration
						},
}

local tAllAbilityBuildList = {
						{2,1,2,3,2,6,2,3,3,3,1,6,1,1,6},--pos2
						{2,1,2,3,2,6,2,3,3,3,6,1,1,1,6},--pos1,3
						{1,3,1,3,1,6,1,3,3,2,6,2,2,2,6},--pos4,5
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_2"
then
    nAbilityBuildList   = tAllAbilityBuildList[1]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[1])
elseif sRole == "pos_4" or sRole == "pos_5"
then
    nAbilityBuildList   = tAllAbilityBuildList[3]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[3])
else
    nAbilityBuildList   = tAllAbilityBuildList[2]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[2])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_gauntlets",
	"item_circlet",

	"item_bottle",
	"item_magic_wand",
	"item_bracer",
	"item_phase_boots",
	"item_blade_mail",
	"item_ultimate_scepter",
	"item_aghanims_shard",
	"item_black_king_bar",--
	"item_shivas_guard",--
	"item_heart",--
	"item_ultimate_scepter_2",
	"item_refresher",--
	"item_octarine_core",--
	"item_travel_boots_2",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_double_gauntlets",

	"item_magic_wand",
	"item_double_bracer",
	"item_phase_boots",
	"item_armlet",
	"item_ultimate_scepter",
	"item_aghanims_shard",
	"item_black_king_bar",--
	"item_berserkers_sabatons",--
	"item_shivas_guard",--
	"item_heart",--
	"item_ultimate_scepter_2",
	"item_refresher",--
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_4'] = {
	"item_double_tango",
	"item_faerie_fire",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_urn_of_shadows",
	"item_spirit_vessel",--
	"item_glimmer_cape",--
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_pipe",--
	"item_shivas_guard",--
	"item_lotus_orb",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_double_tango",
	"item_faerie_fire",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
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


X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_ultimate_scepter", "item_quelling_blade",
	"item_black_king_bar", "item_bottle",
	"item_shivas_guard", "item_bracer",
	"item_refresher", "item_blade_mail",
	"item_pipe", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_tank' }, {"item_power_treads", 'item_quelling_blade'} end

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

npc_dota_hero_kunkka

"Ability1"		"kunkka_torrent"
"Ability2"		"kunkka_tidebringer"
"Ability3"		"kunkka_x_marks_the_spot"
"Ability4"		"kunkka_torrent_storm"
"Ability5"		"generic_hidden"
"Ability6"		"kunkka_ghostship"
"Ability7"		"kunkka_return"
"Ability10"		"special_bonus_attack_damage_40"
"Ability11"		"special_bonus_armor_6"
"Ability12"		"special_bonus_hp_regen_12"
"Ability13"		"special_bonus_unique_kunkka_2"
"Ability14"		"special_bonus_unique_kunkka"
"Ability15"		"special_bonus_strength_25"
"Ability16"		"special_bonus_unique_kunkka_3"
"Ability17"		"special_bonus_unique_kunkka_4"

modifier_kunkka_torrent_thinker
modifier_kunkka_torrent
modifier_kunkka_torrent_slow
modifier_kunkka_tidebringer
modifier_kunkka_x_marks_the_spot
modifier_kunkka_x_marks_the_spot_marker
modifier_kunkka_x_marks_the_spot_thinker
modifier_kunkka_ghost_ship_fleet
modifier_kunkka_ghost_ship_knockback
modifier_kunkka_ghost_ship_loaded
modifier_kunkka_ghost_ship_damage_absorb
modifier_kunkka_ghost_ship_damage_delay

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityE2 = bot:GetAbilityByName( 'kunkka_return' )
-- local abilityD = bot:GetAbilityByName( sAbilityList[4] )
local kunkka_tidal_wave = bot:GetAbilityByName( 'kunkka_tidal_wave' )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )


local castQDesire, castQLocation
local castWDesire, castWTarget
local castEDesire, castETarget
local castASDesire, castASTarget
local castE2Desire
local castDDesire
local castRDesire, castRLocation
local Combo1Desire, C1Target, C1Location
local Combo2Desire, C2Target, C2Location
local Combo3Desire, C3Target, C3Location

local nKeepMana, nMP, nHP, nLV, hEnemyHeroList



local Combo1Time = 0 --X船水  0.4, 0.3, 0.4, 0.4.
local Combo2Time = 0 --X船
local Combo3Time = 0 --X水

local C1Delay = 2.25 --2.3MAX
local C2Delay = 2.75 --3.0MAX
local C3Delay = 1.95 --2.0MAX 0.4 + 0.4 + 1.6 - 0.4

function X.SkillsComplement()

	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityE2 = bot:GetAbilityByName( 'kunkka_return' )
	kunkka_tidal_wave = bot:GetAbilityByName( 'kunkka_tidal_wave' )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )

	if not bot:IsAlive()
	then
		Combo1Time = 0
		Combo2Time = 0
		Combo3Time = 0
	end

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end


	nKeepMana = 240
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	nLV = bot:GetLevel()
	hEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )



	--三连的最后一下
	if (abilityE2 == nil or abilityE2:IsNull() or abilityE2:IsHidden()) == false
		and J.CanCastAbility(abilityE2)
		and ( ( Combo3Time ~= 0 and DotaTime() >= Combo3Time + C3Delay )
			or ( Combo1Time ~= 0 and DotaTime() >= Combo1Time + C1Delay )
			or ( Combo2Time ~= 0 and DotaTime() >= Combo2Time + C2Delay ) )
	then
		Combo1Time = 0
		Combo2Time = 0
		Combo3Time = 0
		bot:Action_UseAbility( abilityE2 )
		return
	end

	if (abilityE2 == nil or abilityE2:IsNull() or abilityE2:IsHidden()) == true
		or J.CanCastAbility(abilityE)
	then
		Combo1Time = 0
		Combo2Time = 0
		Combo3Time = 0
	end

	--正在连招的过程中
	if Combo1Time ~= 0
		or Combo2Time ~= 0
		or Combo3Time ~= 0
	then
		return
	end

	--连招一 X船水
	Combo1Desire, C1Target, C1Location = X.ConsiderCombo1()
	if Combo1Desire > 0
	then
		Combo1Time = DotaTime()
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnEntity( abilityE, C1Target )
		bot:ActionQueue_UseAbilityOnLocation( abilityR, C1Location )
		bot:ActionQueue_UseAbilityOnLocation( abilityQ, C1Location )
		return
	end

	--连招二 X船
	Combo2Desire, C2Target, C2Location = X.ConsiderCombo2()
	if Combo2Desire > 0
	then
		Combo2Time = DotaTime()
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnEntity( abilityE, C2Target )
		bot:ActionQueue_UseAbilityOnLocation( abilityR, C2Location )
		return
	end

	--连招三 X水
	Combo3Desire, C3Target, C3Location = X.ConsiderCombo3()
	if Combo3Desire > 0
	then
		Combo3Time = DotaTime()
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnEntity( abilityE, C3Target )
		bot:ActionQueue_UseAbilityOnLocation( abilityQ, C3Location )
		return
	end

	--水
	castQDesire, castQLocation = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityQ, castQLocation )
		return
	end

	--X
	castEDesire, castETarget = X.ConsiderE()
	if ( castEDesire > 0 )
	then

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbilityOnEntity( abilityE, castETarget )
		return
	end

	--船
	castRDesire, castRLocation = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRLocation )
		return

	end

	--浪
	-- castDDesire, castDLocation = X.ConsiderD()
	-- if castDDesire > 0
	-- then
	-- 	J.SetQueuePtToINT( bot, true )

	-- 	bot:ActionQueue_UseAbilityOnLocation( abilityD, bot:GetLocation() )
	-- 	return

	-- end
	
	--魔晶
	castASDesire, castASTarget = X.ConsiderAS()
	if ( castASDesire > 0 )
	then
		
		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( kunkka_tidal_wave, castASTarget )
		return

	end

	--刀
	castWDesire, castWTarget = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		bot:Action_ClearActions( false )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return

	end

end


function X.GetTowardsFountainLocation( unitLoc, distance )
	local destination = {}
	if ( GetTeam() == TEAM_RADIANT ) then
		destination[1] = unitLoc[1] - distance / math.sqrt( 2 )
		destination[2] = unitLoc[2] - distance / math.sqrt( 2 )
	end

	if ( GetTeam() == TEAM_DIRE ) then
		destination[1] = unitLoc[1] + distance / math.sqrt( 2 )
		destination[2] = unitLoc[2] + distance / math.sqrt( 2 )
	end
	return Vector( destination[1], destination[2] )
end

--X船水
function X.ConsiderCombo1()

	if not J.CanCastAbility(abilityQ)
		or not J.CanCastAbility(abilityE)
		or not J.CanCastAbility(abilityR)
	then
		return BOT_ACTION_DESIRE_NONE, nil, nil
	end

	local CurrMana = bot:GetMana()

	local ComboMana = abilityQ:GetManaCost() + abilityE:GetManaCost() + abilityR:GetManaCost()

	if ComboMana > CurrMana then
		return BOT_ACTION_DESIRE_NONE, nil, nil
	end

	local nCastRange = abilityE:GetCastRange() + 38

	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if ( J.IsValidHero( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and GetUnitToUnitDistance( npcTarget, bot ) > nCastRange/2
			and GetUnitToUnitDistance( npcTarget, bot ) < nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget, J.GetFaceTowardDistanceLocation( npcTarget, 30 )
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil, nil
end


--X船
function X.ConsiderCombo2()

	if not J.CanCastAbility(abilityR) or not J.CanCastAbility(abilityE)
	then
		return BOT_ACTION_DESIRE_NONE, nil, {}
	end

	local CurrMana = bot:GetMana()

	local ComboMana = abilityR:GetManaCost() + abilityE:GetManaCost()

	if ComboMana > CurrMana then
		return BOT_ACTION_DESIRE_NONE, nil, {}
	end

	local nCastRange = abilityE:GetCastRange() + 38

	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if ( J.IsValidHero( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and GetUnitToUnitDistance( npcTarget, bot ) < nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget, npcTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil, {}
end


--X水
function X.ConsiderCombo3()
	if not J.CanCastAbility(abilityQ) or not J.CanCastAbility(abilityE) or J.CanCastAbility(abilityR)
	then
		return BOT_ACTION_DESIRE_NONE, nil, {}
	end

	local CurrMana = bot:GetMana()

	local ComboMana = abilityQ:GetManaCost() + abilityE:GetManaCost()

	if ComboMana > CurrMana then
		return BOT_ACTION_DESIRE_NONE, nil, {}
	end

	local nCastRange = abilityE:GetCastRange() + 38

	--打断持续施法
	local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange + 200, true, BOT_MODE_NONE )
	for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.IsInRange( bot, npcEnemy, nCastRange )
			and npcEnemy:IsChanneling()
		then
			return BOT_ACTION_DESIRE_MODERATE, npcEnemy, npcEnemy:GetLocation()
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if ( J.IsValidHero( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and GetUnitToUnitDistance( npcTarget, bot ) < nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget, J.GetFaceTowardDistanceLocation( npcTarget, 40 )
		end
	end


	return BOT_ACTION_DESIRE_NONE, nil, {}
end

-- function X.ConsiderD()

-- 	if not abilityD:IsFullyCastable()
-- 		or not bot:HasScepter()
-- 	then
-- 		return BOT_ACTION_DESIRE_NONE
-- 	end

-- 	if J.IsGoingOnSomeone( bot )
-- 	then
-- 		local npcTarget = J.GetProperTarget( bot )
-- 		if J.IsValidHero( npcTarget )
-- 			and J.IsInRange( bot, npcTarget, 300 )
-- 			and J.CanCastOnNonMagicImmune( npcTarget )
-- 		then
-- 			return BOT_ACTION_DESIRE_HIGH
-- 		end
-- 	end

-- 	if J.IsRetreating( bot ) or J.IsInTeamFight( bot, 1200 )
-- 	then
-- 		local nEnemyHeroList = J.GetEnemyList( bot, 1100 )
-- 		for _, enemy in pairs(nEnemyHeroList) do
-- 			if #nEnemyHeroList >= 3
-- 				or ( #nEnemyHeroList >= 2 and nHP <= 0.5 )
-- 				or ( #nEnemyHeroList >= 1 and nHP <= 0.4 and bot:WasRecentlyDamagedByHero( enemy, 3.0 ) )
-- 			then
-- 				return BOT_ACTION_DESIRE_HIGH
-- 			end
-- 		end
-- 	end

-- 	return BOT_ACTION_DESIRE_NONE

-- end


function X.ConsiderQ()

	if not J.CanCastAbility(abilityQ)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, abilityQ:GetCastRange())
	local nCastPoint = abilityQ:GetCastPoint()
	local nDelay = abilityQ:GetSpecialValueFloat( "delay" )
	local nRadius = abilityQ:GetSpecialValueInt( "radius" )
	if nRadius == nil or nRadius <= 0 then nRadius = 225 end
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetSpecialValueInt( "torrent_damage" )
	if nDamage == nil or nDamage <= 0 then nDamage = abilityQ:GetAbilityDamage() end
	local nCreepRange = math.min( nCastRange, 1600 )

	if ( bot:GetActiveMode() == BOT_MODE_ROSHAN )
	then
		local npcTarget = bot:GetAttackTarget()
		if ( J.IsRoshan( npcTarget ) and J.CanCastOnNonMagicImmune( npcTarget ) and J.IsInRange( npcTarget, bot, 600 ) )
		then
			return BOT_ACTION_DESIRE_LOW, npcTarget:GetLocation()
		end
	end

	-- 保护撤退队友
	local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	local nChaserCandidates = J.GetNearbyHeroes( bot, nCreepRange, true, BOT_MODE_NONE )
	for _, allyHero in pairs( nAllyHeroes )
	do
		if allyHero ~= bot
			and J.IsValidHero( allyHero )
			and not allyHero:IsIllusion()
			and J.IsRetreating( allyHero )
			and allyHero:WasRecentlyDamagedByAnyHero( 3.0 )
		then
			for _, npcEnemy in pairs( nChaserCandidates )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange )
					and J.IsInRange( allyHero, npcEnemy, 600 )
					and npcEnemy:IsFacingLocation( allyHero:GetLocation(), 45 )
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetExtrapolatedLocation( ( nDelay + nCastPoint ) * 0.68 )
				end
			end
		end
	end

	-- 打钱 (信任 Desire 层授权: pos 1-5 均可清野/清线)
	if J.IsFarming( bot ) and J.GetManaAfter( nManaCost ) > 0.35
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCreepRange )
		if nNeutralCreeps ~= nil
			and ( #nNeutralCreeps >= 3
				or ( #nNeutralCreeps >= 2 and J.IsValid( nNeutralCreeps[1] ) and nNeutralCreeps[1]:IsAncientCreep() ) )
		then
			local nLocationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
			if nLocationAoE.count >= 2
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
			if J.IsValid( nNeutralCreeps[1] ) and J.CanBeAttacked( nNeutralCreeps[1] )
			then
				return BOT_ACTION_DESIRE_HIGH, nNeutralCreeps[1]:GetLocation()
			end
		end

		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps( nCreepRange, true )
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		then
			local nAttackableCount = 0
			for _, creep in pairs( nEnemyLaneCreeps )
			do
				if J.IsValid( creep )
					and J.CanBeAttacked( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
				then
					nAttackableCount = nAttackableCount + 1
				end
			end
			if nAttackableCount >= 3
			then
				local nLocationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
				if nLocationAoE.count >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
				end
			end
		end
	end

	-- 推线 / 守线
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) ) and J.GetManaAfter( nManaCost ) > 0.4
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps( nCreepRange, true )
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
		then
			local nLocationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
			if nLocationAoE.count >= 4
				and J.IsValid( nEnemyLaneCreeps[1] )
				and J.CanBeAttacked( nEnemyLaneCreeps[1] )
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	-- 对线补刀与消耗
	if J.IsLaning( bot )
	then
		if ( J.IsCore( bot ) or not J.IsThereNonSelfCoreNearby( 1200 ) )
			and J.GetManaAfter( nManaCost ) > 0.4
		then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps( nCreepRange, true )
			if nEnemyLaneCreeps ~= nil
			then
				local nEnemyHeroes = J.GetNearbyHeroes( bot, 1200, true, BOT_MODE_NONE )
				for _, creep in pairs( nEnemyLaneCreeps )
				do
					if J.IsValid( creep )
						and J.CanBeAttacked( creep )
						and not creep:HasModifier( 'modifier_fountain_glyph' )
						and ( J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep ) )
						and nDamage > 0
						and J.CanKillTarget( creep, nDamage, DAMAGE_TYPE_MAGICAL )
						and ( #nEnemyHeroes >= 1 or GetUnitToUnitDistance( bot, creep ) > bot:GetAttackRange() + 150 )
					then
						return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
					end
				end

				if #nEnemyLaneCreeps >= 3
				then
					local nLocationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
					if nLocationAoE.count >= 3
						and J.IsValid( nEnemyLaneCreeps[1] )
						and J.CanBeAttacked( nEnemyLaneCreeps[1] )
					then
						return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
					end
				end
			end
		end

		if J.GetManaAfter( nManaCost ) > 0.5
		then
			local nEnemyHeroes = J.GetNearbyHeroes( bot, math.min( nCastRange, 1200 ), true, BOT_MODE_NONE )
			for _, npcEnemy in pairs( nEnemyHeroes )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange )
					and ( ( not J.IsRunning( npcEnemy ) and not J.IsMoving( npcEnemy ) )
						or J.IsAttacking( npcEnemy ) )
				then
					return BOT_ACTION_DESIRE_MODERATE, npcEnemy:GetExtrapolatedLocation( ( nDelay + nCastPoint ) * 0.5 )
				end
			end
		end
	end

	if (abilityE ~= nil and not abilityE:IsNull() and abilityE:GetLevel() or 0) >= 3
		and J.CanCastAbility(abilityE)
		and bot:GetMana() > 160
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	if J.IsRetreating( bot )
	then
		local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if ( bot:WasRecentlyDamagedByHero( npcEnemy, 1.0 ) )
			then
				return BOT_ACTION_DESIRE_MODERATE, npcEnemy:GetExtrapolatedLocation( ( nDelay + nCastPoint ) * 0.68 )
			end
		end
	end

	--打断持续施法
	local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.IsInRange( bot, npcEnemy, nCastRange )
			and npcEnemy:IsChanneling()
		then
			return BOT_ACTION_DESIRE_MODERATE, npcEnemy:GetLocation()
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if ( J.IsValidHero( npcTarget )
			and not J.IsRunning( npcTarget )
			and not J.IsMoving( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and GetUnitToUnitDistance( npcTarget, bot ) < 700 )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget:GetExtrapolatedLocation( ( nDelay + nCastPoint ) * 0.68 )
		end
	end

	return BOT_ACTION_DESIRE_NONE, {}
end


function X.ConsiderE()

	if not J.CanCastAbility(abilityE)
		or J.CanCastAbility(abilityQ)
		or J.CanCastAbility(abilityR)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = abilityE:GetCastRange()

	if J.IsRetreating( bot )
	then
		local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if J.IsValidHero( npcEnemy )
				and bot:WasRecentlyDamagedByHero( npcEnemy, 1.0 )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.IsInRange( bot, npcEnemy, nCastRange )
			then
				return BOT_ACTION_DESIRE_MODERATE, npcEnemy
			end
		end
	end

	-- 保护撤退队友
	local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	local nChaserCandidates = J.GetNearbyHeroes( bot, math.min( nCastRange, 1600 ), true, BOT_MODE_NONE )
	for _, allyHero in pairs( nAllyHeroes )
	do
		if allyHero ~= bot
			and J.IsValidHero( allyHero )
			and not allyHero:IsIllusion()
			and J.IsRetreating( allyHero )
			and allyHero:WasRecentlyDamagedByAnyHero( 3.0 )
		then
			for _, npcEnemy in pairs( nChaserCandidates )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange )
					and J.IsInRange( allyHero, npcEnemy, 600 )
					and npcEnemy:IsFacingLocation( allyHero:GetLocation(), 45 )
				then
					return BOT_ACTION_DESIRE_MODERATE, npcEnemy
				end
			end
		end
	end

	local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
	for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.IsInRange( bot, npcEnemy, nCastRange )
			and ( npcEnemy:IsChanneling()
				or ( bot:GetActiveMode() == BOT_MODE_ATTACK
					and #tableNearbyEnemyHeroes == 1
					and bot:GetLevel() >= 6
					and bot:IsFacingLocation( npcEnemy:GetLocation(), 30 )
					and npcEnemy:IsFacingLocation( J.GetEnemyFountain(), 30 ) ) )
		then
			return BOT_ACTION_DESIRE_MODERATE, npcEnemy
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end


function X.ConsiderR()

	if not J.CanCastAbility(abilityR) or J.CanCastAbility(abilityE) then
		return BOT_ACTION_DESIRE_NONE, nil
	end


	local nCastRange = abilityR:GetCastRange()
	local nRadius = abilityR:GetSpecialValueInt( "ghostship_width" )

	if J.IsRetreating( bot )
	then
		local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if ( bot:WasRecentlyDamagedByHero( npcEnemy, 1.0 ) )
			then
				return BOT_ACTION_DESIRE_MODERATE, X.GetTowardsFountainLocation( bot:GetLocation(), nCastRange - 200 )
			end
		end
	end

	--打断持续施法
	local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
	for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.IsInRange( bot, npcEnemy, nCastRange )
			and npcEnemy:IsChanneling()
		then
			return BOT_ACTION_DESIRE_MODERATE, npcEnemy:GetLocation()
		end
	end


	--团战AOE
	if J.IsInTeamFight( bot, 1200 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange * 0.8, nRadius, 0.8, 0 )
		local hTrueHeroList = J.GetEnemyList( bot, 1200 )
		if ( locationAoE.count >= 3 and #hTrueHeroList >= 2 )
		then
			return BOT_ACTION_DESIRE_MODERATE, locationAoE.targetloc
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end


function X.ConsiderW()

	if not J.IsRunning( bot )
		or abilityW == nil
		or not J.CanCastAbility(abilityW)
	then return 0 end

	local npcTarget = J.GetProperTarget( bot )
	if not J.IsValid( npcTarget ) then return 0 end

	local nAttackRange = bot:GetAttackRange() + 40

	if nAttackRange < 200  then nAttackRange = 200  end

	local nNearbyEnemy = X.GetNearbyUnit( bot, npcTarget )

	if J.IsValid( nNearbyEnemy )
		and GetUnitToUnitDistance( npcTarget, bot ) >  nAttackRange 
	then
		return BOT_ACTION_DESIRE_HIGH, nNearbyEnemy
	end

	return BOT_ACTION_DESIRE_NONE

end


function X.GetNearbyUnit( bot, npcTarget )


	if bot:IsFacingLocation( npcTarget:GetLocation(), 39 )
	then
		local bSupYieldLane = J.IsLaning( bot ) and not J.IsCore( bot ) and J.IsThereNonSelfCoreNearby( 1200 )
		if not bSupYieldLane
		then
			local nCreeps = bot:GetNearbyCreeps( 240, true )
			for _, creep in pairs( nCreeps )
			do
				if J.IsValid( creep )
					and bot:IsFacingLocation( creep:GetLocation(), 38 )
				then
					return creep
				end
			end
		end

		local nEnemys = J.GetNearbyHeroes(bot, 240, true, BOT_MODE_NONE )
		for _, enemy  in pairs( nEnemys )
		do
			if J.IsValid( enemy )
				and bot:IsFacingLocation( enemy:GetLocation(), 38 )
			then
				return enemy
			end
		end

	end


	return nil
end


function X.ConsiderAS()

	if (kunkka_tidal_wave == nil or kunkka_tidal_wave:IsNull() or not kunkka_tidal_wave:IsTrained())
		or not J.CanCastAbility(kunkka_tidal_wave)
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius = kunkka_tidal_wave:GetSpecialValueInt('radius')
	if nRadius == nil or nRadius <= 0 then nRadius = 750 end
	local nCastRange = J.GetProperCastRange(false, bot, kunkka_tidal_wave:GetCastRange())
	local nCastPoint = kunkka_tidal_wave:GetCastPoint()
	local nManaCost = kunkka_tidal_wave:GetManaCost()
	local nActualRange = kunkka_tidal_wave:GetCastRange()
	local nCreepRange = math.min( nCastRange, 1600 )

	if J.IsRetreating( bot )
	then
		local enemyHeroList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		local targetHero = enemyHeroList[1]
		if J.IsValidHero( targetHero )
			and J.CanCastOnNonMagicImmune( targetHero )
		then
			return BOT_ACTION_DESIRE_HIGH, targetHero:GetLocation()
		end
	end

	-- 保护撤退队友
	local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	local nChaserCandidates = J.GetNearbyHeroes( bot, nCreepRange, true, BOT_MODE_NONE )
	for _, allyHero in pairs( nAllyHeroes )
	do
		if allyHero ~= bot
			and J.IsValidHero( allyHero )
			and not allyHero:IsIllusion()
			and J.IsRetreating( allyHero )
			and allyHero:WasRecentlyDamagedByAnyHero( 3.0 )
		then
			for _, npcEnemy in pairs( nChaserCandidates )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange )
					and J.IsInRange( allyHero, npcEnemy, 500 )
				then
					local loc = npcEnemy:GetLocation()
					if J.GetDistance( bot:GetLocation(), loc ) > nActualRange
					then
						loc = J.VectorTowards( bot:GetLocation(), loc, nActualRange )
					end
					return BOT_ACTION_DESIRE_HIGH, loc
				end
			end
		end
	end

	if J.IsInTeamFight( bot, 1400 )
	then
		local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			local vBotLoc = bot:GetLocation()
			if J.GetDistance( vBotLoc, nAoeLoc ) <= 650
			then
				local loc = vBotLoc + (vBotLoc - nAoeLoc)
				return BOT_ACTION_DESIRE_HIGH, loc
			else
				local loc = nAoeLoc
				if J.GetDistance( vBotLoc, loc ) > nActualRange
				then
					loc = J.VectorTowards( vBotLoc, loc, nActualRange )
				end
				return BOT_ACTION_DESIRE_HIGH, loc
			end
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		local targetHero = J.GetProperTarget( bot )
		if J.IsValidHero( targetHero )
			and J.IsInRange( bot, targetHero, 400 )
			and J.CanCastOnNonMagicImmune( targetHero )
		then
			local loc = bot:GetLocation() + (bot:GetLocation() - targetHero:GetLocation())
			return BOT_ACTION_DESIRE_HIGH, loc
		end
	end

	-- 打钱 (信任 Desire 层授权: pos 1-5 均可清野/清线)
	if J.IsFarming( bot ) and J.GetManaAfter( nManaCost ) > 0.35
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCreepRange )
		if nNeutralCreeps ~= nil
			and ( #nNeutralCreeps >= 3
				or ( #nNeutralCreeps >= 2 and J.IsValid( nNeutralCreeps[1] ) and nNeutralCreeps[1]:IsAncientCreep() ) )
		then
			local nLocationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
			local loc = nil
			if nLocationAoE.count >= 2
			then
				loc = nLocationAoE.targetloc
			elseif J.IsValid( nNeutralCreeps[1] ) and J.CanBeAttacked( nNeutralCreeps[1] )
			then
				loc = nNeutralCreeps[1]:GetLocation()
			end
			if loc ~= nil
			then
				if J.GetDistance( bot:GetLocation(), loc ) > nActualRange
				then
					loc = J.VectorTowards( bot:GetLocation(), loc, nActualRange )
				end
				return BOT_ACTION_DESIRE_HIGH, loc
			end
		end

		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps( nCreepRange, true )
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		then
			local nAttackableCount = 0
			for _, creep in pairs( nEnemyLaneCreeps )
			do
				if J.IsValid( creep )
					and J.CanBeAttacked( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
				then
					nAttackableCount = nAttackableCount + 1
				end
			end
			if nAttackableCount >= 3
			then
				local nLocationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
				if nLocationAoE.count >= 3
				then
					local loc = nLocationAoE.targetloc
					if J.GetDistance( bot:GetLocation(), loc ) > nActualRange
					then
						loc = J.VectorTowards( bot:GetLocation(), loc, nActualRange )
					end
					return BOT_ACTION_DESIRE_HIGH, loc
				end
			end
		end
	end

	-- 推线 / 守线
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) ) and J.GetManaAfter( nManaCost ) > 0.35
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps( nCreepRange, true )
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		then
			local nLocationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
			if nLocationAoE.count >= 3
				and J.IsValid( nEnemyLaneCreeps[1] )
				and J.CanBeAttacked( nEnemyLaneCreeps[1] )
			then
				local loc = nLocationAoE.targetloc
				if J.GetDistance( bot:GetLocation(), loc ) > nActualRange
				then
					loc = J.VectorTowards( bot:GetLocation(), loc, nActualRange )
				end
				return BOT_ACTION_DESIRE_HIGH, loc
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end


return X
-- dota2jmz@163.com QQ:2462331592..
