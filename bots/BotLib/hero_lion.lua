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
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )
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
						{1,3,1,2,3,6,1,1,3,3,6,2,2,2,6},--pos4,5
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--pos1,2,3
}

local nAbilityBuildList = tAllAbilityBuildList[2]
if sRole == 'pos_4' or sRole == 'pos_5' then nAbilityBuildList = tAllAbilityBuildList[1] end

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_blood_grenade",
	"item_tango",
	"item_double_branches",
	"item_magic_wand",
	"item_tranquil_boots",
	"item_blink",
	"item_aether_lens",
	"item_glimmer_cape",
	"item_force_staff",
	"item_aghanims_shard",
	"item_ancient_janggo",
	"item_boots_of_bearing",
	"item_sheepstick",
	"item_overwhelming_blink",
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_blood_grenade",
	"item_tango",
	"item_double_branches",
	"item_magic_wand",
	"item_tranquil_boots",
	"item_blink",
	"item_glimmer_cape",
	"item_force_staff",
	"item_aether_lens",
	"item_aghanims_shard",
	"item_ancient_janggo",
	"item_boots_of_bearing",
	"item_aeon_disk",
	"item_overwhelming_blink",
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_null_talisman",
	"item_magic_wand",
	"item_power_treads",
	"item_kaya",
	"item_kaya_and_sange",
	"item_blink",
	"item_force_staff",
	"item_hurricane_pike",
	"item_orchid",
	"item_aghanims_shard",
	"item_bloodthorn",
	"item_sheepstick",
	"item_travel_boots",
	"item_travel_boots_2",
	"item_overwhelming_blink",
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_null_talisman",
	"item_magic_wand",
	"item_power_treads",
	"item_blink",
	"item_kaya",
	"item_kaya_and_sange",
	"item_aether_lens",
	"item_black_king_bar",
	"item_aghanims_shard",
	"item_octarine_core",
	"item_travel_boots",
	"item_travel_boots_2",
	"item_overwhelming_blink",
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_2']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_kaya_and_sange",
	"item_null_talisman",

	"item_aether_lens",
	"item_magic_wand",

	"item_force_staff",
	"item_magic_wand",

	"item_travel_boots",
	"item_power_treads",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

npc_dota_hero_lion

"Ability1"		"lion_impale"
"Ability2"		"lion_voodoo"
"Ability3"		"lion_mana_drain"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"lion_finger_of_death"
"Ability10"		"special_bonus_cast_range_100"
"Ability11"		"special_bonus_attack_damage_90"
"Ability12"		"special_bonus_unique_lion_3"
"Ability13"		"special_bonus_gold_income_25"
"Ability14"		"special_bonus_hp_500"
"Ability15"		"special_bonus_unique_lion"
"Ability16"		"special_bonus_unique_lion_2"
"Ability17"		"special_bonus_unique_lion_4"

modifier_lion_impale
modifier_lion_voodoo
modifier_lion_mana_drain
modifier_lion_finger_of_death_kill_counter
modifier_lion_finger_of_death
modifier_lion_finger_of_death_delay
modifier_lion_arcana_kill_effect

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local talent7 = bot:GetAbilityByName( sTalentList[7] )

local castQDesire, castQLocation
local castWDesire, castWTarget
local castEDesire, castETarget
local castRDesire, castRTarget

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0
local lastCastQTime = -99


function X.SkillsComplement()

	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	talent7 = bot:GetAbilityByName( sTalentList[7] )

	if X.ConsiderStopDrain() > 0
	then
		bot:Action_ClearActions( true )
		return
	end

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	nKeepMana = 400
	aetherRange = 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	botTarget = J.GetProperTarget( bot )
	hEnemyList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1600 )

	local aether = J.IsItemAvailable( "item_aether_lens" )
	if aether ~= nil then aetherRange = 200 end
	

	castRDesire, castRTarget, sMotive = X.ConsiderR()
	if ( castRDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityR, castRTarget )
		return

	end


	local blinkHexDesire, blinkItem, blinkLoc, hexTarget, blinkMotive = X.ConsiderBlinkHex()
	if blinkHexDesire > 0 and blinkItem ~= nil and blinkLoc ~= nil and hexTarget ~= nil
	then
		J.SetReportMotive( bDebugMode, blinkMotive )
		bot:Action_ClearActions( false )
		bot:ActionQueue_UseAbilityOnLocation( blinkItem, blinkLoc )
		if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
		then
			bot:ActionQueue_UseAbilityOnLocation( abilityW, hexTarget:GetLocation() )
		else
			bot:ActionQueue_UseAbilityOnEntity( abilityW, hexTarget )
		end
		return
	end

	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
		then
			bot:ActionQueue_UseAbilityOnLocation( abilityW, castWTarget )
		else
			bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		end
		return
	end


	castQDesire, castQLocation, sMotive = X.ConsiderQ()
	if ( castQDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityQ, castQLocation )
		lastCastQTime = DotaTime()
		return
	end


	castEDesire, castETarget, sMotive = X.ConsiderE()
	if ( castEDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		bot:Action_ClearActions( false )

		bot:ActionQueue_UseAbilityOnEntity( abilityE, castETarget )
		return
	end


end

function X.ConsiderStopDrain()

	if X.IsAbilityEChanneling()
	then
		if J.IsRetreating( bot )
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		-- Release creep Mana Drain early once mana is full or when threatened by an enemy hero
		local bDrainingCreep = false
		local nEnemyCreepList = bot:GetNearbyCreeps( 1200, true )
		for _, nCreep in pairs( nEnemyCreepList )
		do
			if J.IsValid( nCreep ) and nCreep:HasModifier( "modifier_lion_mana_drain" )
			then
				bDrainingCreep = true
				break
			end
		end

		if bDrainingCreep
			and ( bot:GetMana() >= bot:GetMaxMana() * 0.95 or bot:WasRecentlyDamagedByAnyHero( 1.0 ) )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


function X.IsAbilityEChanneling()

	if bot:IsChanneling()
	then
		local nEnemyCreepList = bot:GetNearbyCreeps( 1200, true )
		for _, nCreep in pairs( nEnemyCreepList )
		do
			if nCreep:HasModifier( "modifier_lion_mana_drain" )
			then
				return true
			end
		end

		local nEnemyHeroList = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
		for _, npcEnemy in pairs( nEnemyHeroList )
		do
			if npcEnemy:HasModifier( "modifier_lion_mana_drain" )
			then
				return true
			end
		end
	end

	return false

end


function X.ConsiderQ()


	if not J.CanCastAbility(abilityQ) then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = math.min( abilityQ:GetCastRange() + aetherRange + 20, 1600 )
	local nRadius	 = abilityQ:GetSpecialValueInt( "width" )
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetSpecialValueInt( "damage" )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local nInBonusEnemyList = J.GetNearbyHeroes(bot, math.min( nCastRange + 200, 1600 ), true, BOT_MODE_NONE )
	local bCore = J.IsCore( bot )

	local nTargetLocation = nil

	--击杀
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.WillMagicKillTarget( bot, npcEnemy, nDamage, 5.0 )
		then
			nTargetLocation = npcEnemy:GetLocation()
			return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'Q-击杀'..J.Chat.GetNormName( npcEnemy )
		end
	end

	--Aoe
	local nCanHurtEnemyAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius + 10, 0, 0 )
	if nCanHurtEnemyAoE.count >= 3
	then
		nTargetLocation = nCanHurtEnemyAoE.targetloc
		return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'Q-Aoe:'..( nCanHurtEnemyAoE.count )
	end

	--团战
	if J.IsInTeamFight( bot, 1200 )
	then
		local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius + 20, 2 )
		if nAoeLoc ~= nil
		then
			nTargetLocation = nAoeLoc
			return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'Q-团控'
		end
	end


	--攻击/防守/保核心反手控 (无缝链控 + 绝不放任600码外友方核心被追死!)
	if J.IsGoingOnSomeone( bot ) or J.IsDefending( bot ) or J.IsInTeamFight( bot, 1200 )
	then
		local qCand = botTarget
		if not J.IsValidHero( qCand ) or not J.CanCastOnNonMagicImmune( qCand ) or not J.IsInRange( qCand, bot, nCastRange + 300 ) then
			for _, e in pairs( nInRangeEnemyList ) do
				if J.IsValidHero( e ) and not J.IsSuspiciousIllusion( e ) and J.CanCastOnNonMagicImmune( e ) then qCand = e; break end
			end
		end
		if J.IsValidHero( qCand )
			and J.CanCastOnNonMagicImmune( qCand )
			and J.IsInRange( qCand, bot, nCastRange + 300 )
		then
			local nDelayTime = nCastPoint + GetUnitToUnitDistance( bot, qCand )/1600
			if (nSkillLV >= 2 or nMP > 0.68 or J.GetHP( qCand ) < 0.5)
				and (J.CanChainDisable( qCand, nDelayTime + 0.12 ) or qCand:IsChanneling() or J.WillMagicKillTarget( bot, qCand, nDamage, nDelayTime ))
			then
				nTargetLocation = J.GetDelayCastLocation( bot, qCand, nCastRange, 260, nDelayTime )
				if nTargetLocation ~= nil
				then
					return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'Q-攻击:'..J.Chat.GetNormName( qCand )
				end
			end
		end
	end

	--保护被追击的友方核心/队友 (哪怕自己在撤退或刚结束推塔，也要反手穿刺保核心!)
	for _, npcAlly in pairs( hAllyList ) do
		if npcAlly ~= bot and J.IsValidHero( npcAlly ) and not npcAlly:IsIllusion()
		and ( J.GetHP( npcAlly ) < 0.72 or J.IsRetreating( npcAlly ) )
		and npcAlly:WasRecentlyDamagedByAnyHero( 2.5 ) then
			for _, npcEnemy in pairs( nInRangeEnemyList ) do
				if J.IsValidHero( npcEnemy ) and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and GetUnitToUnitDistance( npcAlly, npcEnemy ) <= 900
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.25 ) then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'Q-救队友:'..J.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end


	--撤退
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and ( bot:WasRecentlyDamagedByHero( npcEnemy, 5.0 ) or bot:GetActiveModeDesire() > 0.7 )
				and J.CanCastOnNonMagicImmune( npcEnemy )
			then
				nTargetLocation = npcEnemy:GetLocation()
				return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'Q-撤退:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	--对线消耗与补刀 (never walk Lv1-3 squishy Lion through creep wave into dual-ranged 1v2 without lane partner!)
	if J.IsLaning( bot )
	then
		if ( bCore and nMP > 0.38 ) or ( not bCore and nMP > 0.55 )
		then
			local nLaneAlliesQ = #(J.GetAlliesNearLoc(bot:GetLocation(), 900) or {})
			local nLaneCreepsQ = #(bot:GetNearbyLaneCreeps(450, true) or {})
			local nRangedEnemiesQ = 0
			for _, e in pairs( nInRangeEnemyList ) do
				if J.IsValidHero(e) and (e:GetAttackRange() or 150) >= 500 then nRangedEnemiesQ = nRangedEnemiesQ + 1 end
			end
			for _, npcEnemy in pairs( nInRangeEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and not J.IsSuspiciousIllusion( npcEnemy )
				then
					local dE = GetUnitToUnitDistance(bot, npcEnemy)
					local suicidePoke = (not bCore and nLV <= 3 and J.GetHP(npcEnemy) > 0.45
						and ((nRangedEnemiesQ >= 2 and nLaneAlliesQ <= 1) or (nLaneCreepsQ >= 3 and dE > nCastRange - 40 and #nInRangeEnemyList >= 2)))
					if not suicidePoke then
						return BOT_ACTION_DESIRE_MODERATE, npcEnemy:GetLocation(), 'Q-对线消耗:'..J.Chat.GetNormName( npcEnemy )
					end
				end
			end
		end

		local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby( 1200 )
		if not bSupYieldLane
			and ( ( bCore and bot:GetMana() >= nManaCost + 70 ) or ( not bCore and nMP > 0.45 ) )
		then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
			for _, creep in pairs( nLaneCreeps )
			do
				if J.IsValid( creep )
					and not creep:HasModifier( "modifier_fountain_glyph" )
					and ( J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep ) )
					and J.WillMagicKillTarget( bot, creep, nDamage, nCastPoint )
				then
					return BOT_ACTION_DESIRE_HIGH, creep:GetLocation(), "Q-对线补远程兵"
				end
			end

			if bCore and nMP > 0.35
			then
				local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius + 40, 0, nDamage )
				if locationAoE.count >= 2
				then
					return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc, "Q-对线核心AOE:"..locationAoE.count
				end
			end
		end
	end


	--Farm (trust Desire layer: pos 1-5 clear uncontested waves & camps fast)
	if J.IsFarming( bot )
		and J.GetManaAfter( nManaCost ) > 0.25
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		if #nNeutralCreeps >= 2
		then
			local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius + 50, 0, 0 )
			if locationAoE.count >= 2
			then
				nTargetLocation = locationAoE.targetloc
				return BOT_ACTION_DESIRE_HIGH, nTargetLocation, "Q-打钱:"..locationAoE.count
			end
		end
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if #nLaneCreeps >= 2
		then
			local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius + 50, 0, 0 )
			if locationAoE.count >= 2
			then
				nTargetLocation = locationAoE.targetloc
				return BOT_ACTION_DESIRE_HIGH, nTargetLocation, "Q-Farm:"..locationAoE.count
			end
		end
	end


	--Push
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
		and J.IsAllowedToSpam( bot, nManaCost )
		and nSkillLV >= 4 and DotaTime() > 9 * 60
		and #hAllyList <= 2 and #hEnemyList == 0
		and not bot:HasScepter()
	then
		local laneCreepList = bot:GetNearbyLaneCreeps( 1300, true )
		if #laneCreepList >= 5
			and J.IsValid( laneCreepList[1] )
			and not laneCreepList[1]:HasModifier( "modifier_fountain_glyph" )
		then
			local locationAoEHurt = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius + 90, 0, 0 )
			if locationAoEHurt.count >= 3
			then
				nTargetLocation = locationAoEHurt.targetloc
				return BOT_ACTION_DESIRE_HIGH, nTargetLocation, "Q-推线"..locationAoEHurt.count
			end
		end
	end


	--Roshan
	if J.IsDoingRoshan( bot )
		and J.GetManaAfter( nManaCost ) > 0.3
	then
		if J.IsRoshan( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
		then
			nTargetLocation = botTarget:GetLocation()
			return BOT_ACTION_DESIRE_HIGH, nTargetLocation
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), ''
		end
	end

	--常规: 任何局部交火/挨打/多打少场景中不要捏着Q去世 (移除原本Lv15才放宽的限制!)
	if ( #hEnemyList > 0 or bot:WasRecentlyDamagedByAnyHero( 3.0 ) )
		and ( bot:GetActiveMode() ~= BOT_MODE_RETREAT or #hAllyList >= 2 or nHP < 0.55 )
		and #nInRangeEnemyList >= 1
		and ( nLV >= 4 or nHP < 0.55 )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy ) 
				and J.IsInRange( bot, npcEnemy, nCastRange )
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.25 )
			then
				nTargetLocation = npcEnemy:GetLocation()
				return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'Q-常规'
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderBlinkHex()
	if not J.CanCastAbility( abilityW ) or bot:IsRooted() or J.IsRetreating( bot ) or nHP < 0.45 then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
	end
	local blinkItem = J.IsItemAvailable( "item_blink" ) or J.IsItemAvailable( "item_arcane_blink" )
	if blinkItem == nil or not blinkItem:IsFullyCastable() then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
	end
	if bot:GetMana() < abilityW:GetManaCost() + 80 then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
	end
	local nBlinkRange = (blinkItem:GetName() == "item_arcane_blink") and 1400 or 1200
	local nHexRange = abilityW:GetCastRange() + aetherRange
	local target = nil
	for _, e in ipairs( hEnemyList ) do
		if J.IsValidHero( e ) and not J.IsSuspiciousIllusion( e ) and e:IsChanneling()
		and J.CanCastOnNonMagicImmune( e ) and J.CanCastOnTargetAdvanced( e ) then
			target = e
			break
		end
	end
	if target == nil and (J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot, 1400 )) then
		if J.IsValidHero( botTarget ) and not J.IsSuspiciousIllusion( botTarget )
		and J.CanCastOnNonMagicImmune( botTarget ) and J.CanCastOnTargetAdvanced( botTarget )
		and J.CanChainDisable( botTarget, 0.30 ) then
			target = botTarget
		end
	end
	if target == nil then return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil end
	local dist = GetUnitToUnitDistance( bot, target )
	if dist <= nHexRange + 60 or dist > nBlinkRange + nHexRange - 120 then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
	end
	-- Blink to safe Hex cast range (~450u back from target), NEVER 0u melee range!
	local standDist = math.min( nHexRange - 60, 460 )
	local blinkDist = math.min( nBlinkRange - 40, math.max( 260, dist - standDist ) )
	local blinkLoc = J.VectorTowards( bot:GetLocation(), target:GetLocation(), blinkDist )
	if blinkLoc == nil or not IsLocationPassable( blinkLoc ) then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
	end
	local enFtn = J.GetEnemyFountain()
	if enFtn ~= nil and J.GetDistance( blinkLoc, enFtn ) <= 1400 then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
	end
	if Strategy.IsPastEnemyBarracksLine( blinkLoc ) then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
	end
	if Strategy.IsDroppingOffOwnHighGround ~= nil and Strategy.IsDroppingOffOwnHighGround( bot, blinkLoc ) then
		local enRecentB = J.GetLastSeenEnemiesNearLoc( blinkLoc, 2200 )
		local ourAncB = GetAncient( GetTeam() )
		local ancThreatB = (ourAncB ~= nil and not ourAncB:IsNull() and J.Utils.CountEnemyHeroesNear( ourAncB:GetLocation(), 1650 ) >= 1)
		if not ancThreatB and (#enRecentB >= 2 or (Strategy.DoesEnemyTeamHaveAegis and Strategy.DoesEnemyTeamHaveAegis())) then
			return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
		end
	end
	local alliesNear = J.GetAlliesNearLoc( target:GetLocation(), 1150 )
	local otherAllies = 0
	for _, a in ipairs( alliesNear ) do
		if a ~= bot and J.IsValidHero( a ) then otherAllies = otherAllies + 1 end
	end
	local enemiesNear = J.GetEnemiesNearLoc( target:GetLocation(), 1150 )
	if otherAllies >= 1 and (otherAllies + 1 >= #enemiesNear or target:IsChanneling()) then
		return BOT_ACTION_DESIRE_HIGH, blinkItem, blinkLoc, target, "BlinkW-安全先手:" .. J.Chat.GetNormName( target )
	end
	return BOT_ACTION_DESIRE_NONE, nil, nil, nil, nil
end

function X.ConsiderW()


	if not J.CanCastAbility(abilityW)
		or lastCastQTime > DotaTime() - 0.55
	then return 0 end

	local nSkillLV = abilityW:GetLevel()
	local nCastRange = abilityW:GetCastRange() + aetherRange
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local nInBonusEnemyList = J.GetNearbyHeroes(bot, nCastRange + 300, true, BOT_MODE_NONE )

	--打断
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and ( J.CanCastOnTargetAdvanced( npcEnemy ) or (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) )
			and J.CanCastOnNonMagicImmune( npcEnemy )
		then
			if npcEnemy:IsChanneling()
			then
				if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'W-打断吟唱:'..J.Chat.GetNormName( npcEnemy )
				else
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'W-打断吟唱:'..J.Chat.GetNormName( npcEnemy )
				end
			end

			if npcEnemy:IsCastingAbility()
				and J.IsInRange( bot, npcEnemy, nCastRange + 50 )
			then
				if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'W-打断施法:'..J.Chat.GetNormName( npcEnemy )
				else
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'W-打断施法:'..J.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end


	--团战中对最强的敌人使用
	if J.IsInTeamFight( bot, 1200 )
		and ( #nInBonusEnemyList >= 2 or #hAllyList >= 3 )
	then

		if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
		then
			local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, 250, 2 )
			if nAoeLoc ~= nil
			then
				return BOT_ACTION_DESIRE_HIGH, nAoeLoc, 'W-团控'
			end
		end


		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0
		for _, npcEnemy in pairs( nInBonusEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and ( J.CanCastOnTargetAdvanced( npcEnemy ) or (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) )
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.25 )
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
			if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
			then
				return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy:GetLocation(), 'W-团战:'..J.Chat.GetNormName( npcMostDangerousEnemy )
			else
				return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy, 'W-团战:'..J.Chat.GetNormName( npcMostDangerousEnemy )
			end
		end

	end


	--攻击/防守/保核心反手羊 (无缝链控: 在斧王吼/冰封/穿刺即将结束的0.25s窗口精准接羊，不给BKB逃生空窗!)
	if J.IsGoingOnSomeone( bot ) or J.IsDefending( bot ) or J.IsInTeamFight( bot, 1200 )
	then
		local wCand = botTarget
		if not J.IsValidHero( wCand ) or not J.CanCastOnNonMagicImmune( wCand ) or not J.IsInRange( bot, wCand, nCastRange + 150 ) then
			for _, e in pairs( nInRangeEnemyList ) do
				if J.IsValidHero( e ) and not J.IsSuspiciousIllusion( e ) and J.CanCastOnNonMagicImmune( e )
				and ( J.CanCastOnTargetAdvanced( e ) or (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) ) then
					wCand = e; break
				end
			end
		end
		if J.IsValidHero( wCand )
			and J.CanCastOnNonMagicImmune( wCand )
			and ( J.CanCastOnTargetAdvanced( wCand ) or (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) )
			and J.IsInRange( bot, wCand, nCastRange + 150 )
			and J.CanChainDisable( wCand, nCastPoint + 0.25 )
			and not wCand:IsDisarmed()
		then
			if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
			then
				return BOT_ACTION_DESIRE_HIGH, wCand:GetLocation(), 'W-进攻:'..J.Chat.GetNormName( wCand )
			else
				return BOT_ACTION_DESIRE_HIGH, wCand, 'W-进攻:'..J.Chat.GetNormName( wCand )
			end
		end
	end

	--保护被追击的友方核心/队友
	for _, npcAlly in pairs( hAllyList ) do
		if npcAlly ~= bot and J.IsValidHero( npcAlly ) and not npcAlly:IsIllusion()
		and ( J.GetHP( npcAlly ) < 0.72 or J.IsRetreating( npcAlly ) )
		and npcAlly:WasRecentlyDamagedByAnyHero( 2.5 ) then
			for _, npcEnemy in pairs( nInRangeEnemyList ) do
				if J.IsValidHero( npcEnemy ) and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and ( J.CanCastOnTargetAdvanced( npcEnemy ) or (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) )
				and GetUnitToUnitDistance( npcAlly, npcEnemy ) <= 900
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.25 )
				and not npcEnemy:IsDisarmed() then
					if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) then
						return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'W-救队友:'..J.Chat.GetNormName( npcEnemy )
					else
						return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'W-救队友:'..J.Chat.GetNormName( npcEnemy )
					end
				end
			end
		end
	end


	--保护自己
	if bot:WasRecentlyDamagedByAnyHero( 3.0 ) and nLV >= 10
		and bot:GetActiveMode() ~= BOT_MODE_RETREAT
		and #nInRangeEnemyList >= 1
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and ( J.CanCastOnTargetAdvanced( npcEnemy ) or (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) )
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.25 )
				and not npcEnemy:IsDisarmed()
			then
				if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'W-保护自己:'..J.Chat.GetNormName( npcEnemy )
				else
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'W-保护自己'
				end
			end
		end
	end


	--撤退
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and ( bot:WasRecentlyDamagedByHero( npcEnemy, 4.0 )
						or GetUnitToUnitDistance( bot, npcEnemy ) <= 600 )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and ( J.CanCastOnTargetAdvanced( npcEnemy ) or (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) )
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.25 )
				and not npcEnemy:IsDisarmed()
			then
				if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'W-撤退:'..J.Chat.GetNormName( npcEnemy )
				else
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, "W-撤退:"..J.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end

	--roshan
	if J.IsDoingRoshan( bot ) and nMP > 0.6
	then
		if J.IsRoshan( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and not J.IsDisabled( botTarget )
			and not botTarget:IsDisarmed()
		then
			if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained())
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'W-肉山:'..J.Chat.GetNormName( botTarget )
			else
				return BOT_ACTION_DESIRE_HIGH, botTarget, "W-肉山"
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderE()


	if not J.CanCastAbility(abilityE) then return 0 end

	local nSkillLV = abilityE:GetLevel()
	local nCastRange = abilityE:GetCastRange() + aetherRange
	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nDamage = abilityE:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

	local nDuration = abilityE:GetSpecialValueFloat( 'duration' )
	local nManaDrain = abilityE:GetSpecialValueInt( 'mana_per_second' ) * nDuration
	local nLostMana = bot:GetMaxMana() - bot:GetMana()

	local nEnemyTowers = bot:GetNearbyTowers( 1000, true )

	--缺蓝的时候抽蓝 (including proactive farming/laning mana sustain)
	if #hEnemyList == 0 and #nEnemyTowers == 0
		and not J.IsRetreating( bot )
		and not bot:WasRecentlyDamagedByAnyHero( 2.0 )
		and ( nLostMana > nManaDrain + bot:GetManaRegen() * nDuration + 50
				or nLostMana > 500
				or ( ( J.IsFarming( bot ) or J.IsLaning( bot ) ) and nMP < 0.70 ) )
	then
		local nSearchRange = ( J.IsFarming( bot ) or J.IsLaning( bot ) ) and nCastRange or 1600
		local nEnemyCreepList = bot:GetNearbyCreeps( nSearchRange, true )
		for _, nCreep in pairs( nEnemyCreepList )
		do
			if J.IsValid( nCreep )
				and ( nCreep:GetMana() > nManaDrain * 0.8 or nCreep:GetMana() > 349
					or ( ( J.IsFarming( bot ) or J.IsLaning( bot ) ) and nCreep:GetMana() >= 150 ) )
				and J.CanCastOnNonMagicImmune( nCreep )
			then
				return BOT_ACTION_DESIRE_HIGH, nCreep, 'E-补篮'
			end
		end
	end


	--秒杀幻像
	if #hEnemyList >= 1
	then
		local nTargetIllusion = nil
		local nMaxHealth = 0
		local nIllusionCount = 0
		for _, npcEnemy in pairs( hEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and npcEnemy:GetUnitName() ~= "npc_dota_hero_chaos_knight"
				and npcEnemy:GetUnitName() ~= "npc_dota_hero_vengefulspirit"
				and J.IsInRange( npcEnemy, bot, nCastRange + 300 )
				and J.IsSuspiciousIllusion( npcEnemy )
			then
				nIllusionCount = nIllusionCount + 1
				if npcEnemy:GetHealth() > nMaxHealth
				then
					nTargetIllusion = npcEnemy
					nMaxHealth = npcEnemy:GetHealth()
				end
			end
		end

		if nTargetIllusion ~= nil
			and ( nIllusionCount >= 2 or J.GetHP( nTargetIllusion ) > 0.9 )
		then
			return BOT_ACTION_DESIRE_HIGH, nTargetIllusion, 'E-清理幻像:'..J.Chat.GetNormName( nTargetIllusion )
		end
	end


	if X.IsOtherAbilityFullyCastable() or nSkillLV <= 1 then return 0 end

	--团战吸蓝
	if J.IsInTeamFight( bot, 1000 )
	then
		for _, npcEnemy in pairs( hEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.IsInRange( bot, npcEnemy, nCastRange )
				and not npcEnemy:HasModifier( "modifier_lion_finger_of_death" )
				and npcEnemy:GetMana() > 200
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and ( not J.IsValidHero( botTarget ) or not X.MayKillTarget( botTarget ) )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'E-团战吸篮:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	--打架抽蓝
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and not botTarget:HasModifier( "modifier_lion_finger_of_death" )
			and botTarget:GetMana() > 200
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
			and not J.IsDisabled( botTarget )
			and not X.MayKillTarget( botTarget )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, 'E-抽篮:'..J.Chat.GetNormName( botTarget )
		end
	end


	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderR()


	if not J.CanCastAbility(abilityR) then return 0 end

	local nSkillLV = abilityR:GetLevel()
	local nRadius	 = 0
	local nCastRange = abilityR:GetCastRange() + aetherRange
	if nCastRange > 1200 then nCastRange = 1200 end
	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()
	local nDamageBonus = X.GetAbilityRDamageBonus()
	local nRawDamage = abilityR:GetSpecialValueInt( "damage" )
	if bot:HasScepter()
	then
		nRadius = abilityR:GetSpecialValueInt( "splash_radius" )
	end

	local nDamage = nRawDamage + nDamageBonus
	local nDamageType = DAMAGE_TYPE_MAGICAL

	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local nInBonusEnemyList = J.GetNearbyHeroes(bot, nCastRange + 400, true, BOT_MODE_NONE )

	--击杀
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and X.CanCastAbilityROnTarget( npcEnemy )
		then
			if J.WillMagicKillTarget( bot, npcEnemy, nDamage, nCastPoint + 0.25 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'R击杀'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end

	--团战/守塔/多打少爆发削血与击杀核心 (绝不捏着死亡一指在高地/团战中阵亡!)
	if J.IsInTeamFight( bot, 1200 )
		or J.IsDefending( bot )
		or ( #hAllyList >= 2 and #nInRangeEnemyList >= 1 )
		or ( nHP < 0.48 and bot:WasRecentlyDamagedByAnyHero( 2.0 ) and nSkillLV >= 1 )
	then
		local npcWeakestEnemy = nil
		local npcWeakestEnemyHealth = 10000

		for _, npcEnemy in pairs( nInBonusEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and X.CanCastAbilityROnTarget( npcEnemy )
			then
				local npcEnemyHealth = npcEnemy:GetHealth()
				if ( npcEnemyHealth < npcWeakestEnemyHealth )
				then
					npcWeakestEnemyHealth = npcEnemyHealth
					npcWeakestEnemy = npcEnemy
				end
			end
		end

		if npcWeakestEnemy ~= nil
			and ( J.WillMagicKillTarget( bot, npcWeakestEnemy, nDamage * 1.9, nCastPoint + 0.25 )
				or J.GetHP( npcWeakestEnemy ) < 0.78
				or ( J.IsDefending( bot ) and J.IsInRange( bot, npcWeakestEnemy, nCastRange ) and J.GetHP( npcWeakestEnemy ) < 0.88 )
				or nHP < 0.48 )
		then
			return BOT_ACTION_DESIRE_HIGH, npcWeakestEnemy, 'R团战'..J.Chat.GetNormName( npcWeakestEnemy )
		end

		--有A后的团战Aoe
		if bot:HasScepter()
		then
			local hNearbyEnemyList = J.GetEnemyList( bot, nCastRange + nRadius + 200 )
			local nMaxAoeCount = 1
			local nBestAoeEnemy = nil
			for _, npcEnemy in pairs( nInBonusEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange + 150 )
					and not npcEnemy:IsMagicImmune()
					and not npcEnemy:IsInvulnerable()
				then
					local nAoeCount = 0
					for _, nEnemy in pairs( hNearbyEnemyList )
					do
						if J.IsInRange( npcEnemy, nEnemy, nRadius )
							and not nEnemy:IsMagicImmune()
							and not nEnemy:IsInvulnerable()
						then
							nAoeCount = nAoeCount + 1
						end
					end
					if nAoeCount > nMaxAoeCount
					then
						nMaxAoeCount = nAoeCount
						nBestAoeEnemy = npcEnemy
					end
				end
			end

			if nBestAoeEnemy ~= nil
				and ( nMaxAoeCount >= 4
					or ( nMaxAoeCount >= 3 and nHP < 0.46 ) )
			then
				return BOT_ACTION_DESIRE_HIGH, nBestAoeEnemy, 'R团战Aoe:'..J.Chat.GetNormName( nBestAoeEnemy )
			end
		end

	end


	--打架 (配合队友集火爆发，不必等死血才大!)
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and not J.IsSuspiciousIllusion( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange + 200 )
			and X.CanCastAbilityROnTarget( botTarget )
		then
			if J.WillMagicKillTarget( bot, botTarget, nDamage * 1.75, nCastPoint + 0.25 )
				or ( J.GetHP( botTarget ) < 0.70 and #hAllyList >= 2 )
				or ( nHP < 0.35 )
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, "R打架"..J.Chat.GetNormName( botTarget )
			end
		end
	end





	--撤退
	if J.IsRetreating( bot ) and nSkillLV >= 2
		and nHP < 0.3 and bot:WasRecentlyDamagedByAnyHero( 3.0 )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and X.CanCastAbilityROnTarget( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, "R死前大"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	--带线
	if bot:HasScepter()
		and ( J.IsPushing( bot ) or J.IsFarming( bot ) or J.IsDefending( bot ) )
		and nSkillLV >= 3
		and #hEnemyList == 0
		and #hAllyList <= 2
	then
		local nEnemyCreepList = bot:GetNearbyLaneCreeps( 1200, true )
		if #nEnemyCreepList >= 5
			and not nEnemyCreepList[1]:HasModifier( "modifier_fountain_glyph" )
		then
			local nMaxAoeCount = 4
			local nBestCreep = nil
			for _, nCreep in pairs( nEnemyCreepList )
			do
				local nAoeCount = J.GetNearbyAroundLocationUnitCount( true, false, nRadius, nCreep:GetLocation() )
				if nAoeCount > nMaxAoeCount
				then
					nBestCreep = nCreep
					nMaxAoeCount = nAoeCount
				end
			end
			if nBestCreep ~= nil
			then
				return BOT_ACTION_DESIRE_HIGH, nBestCreep, "R-带线"
			end
		end
	end

	--roshan
	if J.IsDoingRoshan( bot )
		and J.GetManaAfter( nManaCost ) > 0.3
	then
		if J.IsRoshan( botTarget ) and J.GetHP( botTarget ) > 0.2
			and J.IsInRange( bot, botTarget, nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	return BOT_ACTION_DESIRE_NONE


end


function X.GetAbilityRDamageBonus()

	local nDamageBonus = (abilityR ~= nil and not abilityR:IsNull() and abilityR:GetSpecialValueInt( 'damage_per_kill' ) or 0)
	local sModifierName = "modifier_lion_finger_of_death_kill_counter"
	local nModifierCount = J.GetModifierCount( bot, sModifierName )
	

	return nModifierCount * nDamageBonus

end


function X.CanCastAbilityROnTarget( nTarget )

	if J.CanCastOnTargetAdvanced( nTarget )
		and not nTarget:HasModifier( "modifier_arc_warden_tempest_double" )
		and not J.IsHaveAegis( nTarget )
		and not ( nTarget:HasModifier( "modifier_item_blade_mail_reflect" ) and not bot:IsMagicImmune() and J.GetHP( nTarget ) > 0.14 )
	then
		return J.CanCastOnNonMagicImmune( nTarget )
	end

	return false

end


function X.IsOtherAbilityFullyCastable()

	return J.CanCastAbility(abilityQ) or J.CanCastAbility(abilityW) or J.CanCastAbility(abilityR)

end


function X.MayKillTarget( nTarget )

	if not J.IsValid( nTarget ) then return false end

	if nTarget:HasModifier( "modifier_lion_finger_of_death" )
	then
		return true
	end

	local nDamageToTarget = bot:GetEstimatedDamageToTarget( true, nTarget, 9.0, DAMAGE_TYPE_PHYSICAL )
	if J.CanKillTarget( nTarget, nDamageToTarget, DAMAGE_TYPE_PHYSICAL )
	then
		return true
	end

	return false

end

return X
-- dota2jmz@163.com QQ:2462331592..
