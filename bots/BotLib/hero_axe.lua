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
						['t25'] = {0, 10},
						['t20'] = {10, 0},
						['t15'] = {10, 0},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
	{2,3,1,3,3,6,3,2,2,2,6,1,1,1,6},--core (pos1/2/3)
	{2,1,2,3,2,6,2,1,1,1,6,3,3,3,6},--support (pos4/5: max Battle Hunger + Berserker's Call!)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_sven_outfit",
	"item_blink",
	"item_blade_mail",--
	"item_aghanims_shard",
	"item_black_king_bar",--
	"item_abyssal_blade",--
	"item_overwhelming_blink",--
	"item_heart",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_sven_outfit",
	"item_blink",
	"item_blade_mail",--
	"item_aghanims_shard",
	"item_black_king_bar",--
	"item_shivas_guard",--
	"item_overwhelming_blink",--
	"item_heart",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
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
	"item_blink",--
	"item_urn_of_shadows",
	"item_force_staff",--
	"item_aghanims_shard",
	"item_spirit_vessel",--
	"item_ancient_janggo",
	"item_boots_of_bearing",--
	"item_lotus_orb",--
	"item_shivas_guard",--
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
	"item_pipe",--
	"item_lotus_orb",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}


X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_blink",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_bracer",

	"item_shivas_guard",
	"item_magic_wand",

	"item_abyssal_blade",
	"item_magic_wand",

	"item_travel_boots",
	"item_phase_boots",

	"item_force_staff",
	"item_blood_grenade",

	"item_lotus_orb",
	"item_blood_grenade",

	"item_lotus_orb",
	"item_magic_wand",

	"item_pipe",
	"item_blood_grenade",

	"item_pipe",
	"item_magic_wand",
}


if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_tank' }, {"item_heavens_halberd", 'item_quelling_blade'} end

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

npc_dota_hero_axe

"Ability1"		"axe_berserkers_call"
"Ability2"		"axe_battle_hunger"
"Ability3"		"axe_counter_helix"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"axe_culling_blade"
"Ability10"		"special_bonus_strength_8"
"Ability11"		"special_bonus_movement_speed_20"
"Ability12"		"special_bonus_mp_regen_2"
"Ability13"		"special_bonus_attack_speed_35"
"Ability14"		"special_bonus_hp_regen_20"
"Ability15"		"special_bonus_unique_axe_3"
"Ability16"		"special_bonus_unique_axe_2"
"Ability17"		"special_bonus_unique_axe"

modifier_axe_berserkers_call
modifier_axe_berserkers_call_armor
modifier_axe_battle_hunger
modifier_axe_battle_hunger_self
modifier_axe_counter_helix
modifier_axe_culling_blade_boost


--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local talent7 = bot:GetAbilityByName( sTalentList[7] )
local talent8 = bot:GetAbilityByName( sTalentList[8] )

local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castETarget
local castRDesire, castRTarget

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0


function X.SkillsComplement()

	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	talent7 = bot:GetAbilityByName( sTalentList[7] )
	talent8 = bot:GetAbilityByName( sTalentList[8] )

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	nKeepMana = 400
	aetherRange = 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana() / bot:GetMaxMana()
	nHP = bot:GetHealth() / bot:GetMaxHealth()
	botTarget = J.GetProperTarget( bot )
	hEnemyList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1600 )


	--计算天赋可能带来的通用变化
	local aether = J.IsItemAvailable( "item_aether_lens" )
	if aether ~= nil then aetherRange = 200 end
	
	castRDesire, castRTarget, sMotive = X.ConsiderR()
	if castRDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityR, castRTarget )
		return
	end

	local blinkCallDesire, blinkItem, blinkLoc, blinkMotive = X.ConsiderBlinkCall()
	if blinkCallDesire > 0 and blinkItem ~= nil and blinkLoc ~= nil
	then
		J.SetReportMotive( bDebugMode, blinkMotive )
		bot:Action_ClearActions( false )
		local bkbItem = J.IsItemAvailable( "item_black_king_bar" )
		if bkbItem ~= nil and bkbItem:IsFullyCastable() and not bot:IsMagicImmune()
		and #J.GetEnemiesNearLoc( blinkLoc, 950 ) >= 2 then
			bot:ActionQueue_UseAbility( bkbItem )
		end
		bot:ActionQueue_UseAbilityOnLocation( blinkItem, blinkLoc )
		local bladeMail = J.IsItemAvailable( "item_blade_mail" )
		if bladeMail ~= nil and bladeMail:IsFullyCastable() then
			bot:ActionQueue_UseAbility( bladeMail )
		end
		bot:ActionQueue_UseAbility( abilityQ )
		return
	end

	castQDesire, sMotive = X.ConsiderQ()
	if castQDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		local bladeMail = J.IsItemAvailable( "item_blade_mail" )
		if bladeMail ~= nil and bladeMail:IsFullyCastable() and #J.GetAroundEnemyHeroList( 360 ) >= 1 then
			bot:ActionQueue_UseAbility( bladeMail )
		end
		bot:ActionQueue_UseAbility( abilityQ )
		return
	end

	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if castWDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return
	end

	

end


local function GetReadyBlinkItem()
	local blinkNames = { 'item_overwhelming_blink', 'item_swift_blink', 'item_arcane_blink', 'item_blink' }
	for _, nm in ipairs( blinkNames ) do
		local it = J.IsItemAvailable( nm )
		if it ~= nil and it:IsFullyCastable() then
			return it, (nm == 'item_arcane_blink') and 1400 or 1200
		end
	end
	return nil, 0
end

-- Signature Blink -> Blade Mail -> Berserker's Call multi-target & priority-catch initiator!
function X.ConsiderBlinkCall()
	if not J.CanCastAbility( abilityQ ) or bot:IsRooted() or J.IsRetreating( bot ) then
		return BOT_ACTION_DESIRE_NONE, nil, nil, nil
	end
	local blinkItem, nBlinkRange = GetReadyBlinkItem()
	if blinkItem == nil then return BOT_ACTION_DESIRE_NONE, nil, nil, nil end
	if bot:GetMana() < abilityQ:GetManaCost() + 20 then return BOT_ACTION_DESIRE_NONE, nil, nil, nil end

	local nRadius = abilityQ:GetSpecialValueInt( 'radius' )
	if talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained() then
		nRadius = nRadius + talent7:GetSpecialValueInt( 'value' )
	end
	local nCallEffRadius = math.max( 240, nRadius - 25 )
	local enemyFtn = J.GetEnemyFountain()

	local hasBladeMail = J.HasItem( bot, "item_blade_mail" )
	local function IsSafeBlinkCallLoc( loc, catchCount )
		if loc == nil or not IsLocationPassable( loc ) then return false end
		local dist = GetUnitToLocationDistance( bot, loc )
		if dist < nCallEffRadius + 40 or dist > nBlinkRange then return false end
		if enemyFtn ~= nil and J.GetDistance( loc, enemyFtn ) <= 1350 then return false end
		if Strategy.IsPastEnemyBarracksLine( loc ) then return false end
		local alliesNear = J.GetAlliesNearLoc( loc, 1600 )
		local alliesAtMe = J.GetAlliesNearLoc( bot:GetLocation(), 1150 )
		local seenAlly = {}
		local otherAllies = 0
		for _, a in ipairs( alliesNear ) do
			if a ~= bot and J.IsValidHero( a ) and not a:IsIllusion() and not seenAlly[a] then
				seenAlly[a] = true
				otherAllies = otherAllies + 1
			end
		end
		for _, a in ipairs( alliesAtMe ) do
			if a ~= bot and J.IsValidHero( a ) and not a:IsIllusion() and not seenAlly[a] then
				seenAlly[a] = true
				otherAllies = otherAllies + 1
			end
		end
		local enemiesNear = J.GetEnemiesNearLoc( loc, 1100 )
		-- Never Blink downhill off our own High Ground T3 ramp into >=2 sieging enemies (leaves HG defenders behind!)
		if Strategy.IsDroppingOffOwnHighGround ~= nil and Strategy.IsDroppingOffOwnHighGround( bot, loc ) then
			local enSiege = J.GetEnemiesNearLoc( loc, 1500 )
			local enRecent = J.GetLastSeenEnemiesNearLoc( loc, 2200 )
			local ourAncA = GetAncient( GetTeam() )
			local ancUnderAtk = (ourAncA ~= nil and not ourAncA:IsNull() and J.Utils.CountEnemyHeroesNear( ourAncA:GetLocation(), 1650 ) >= 1)
			if not ancUnderAtk and (#enemiesNear >= 2 or #enSiege >= 2 or #enRecent >= 2) then
				return false
			end
		end
		-- Never solo-blink naked (without Blade Mail) into 2-3 enemies with 0 follow-up allies in range!
		if not hasBladeMail then
			if otherAllies >= 1 and (otherAllies + 1 >= #enemiesNear) and nHP >= 0.48 then return true end
			if catchCount >= 2 and otherAllies >= 2 and nHP >= 0.48 then return true end
			if #enemiesNear <= 1 and nHP >= 0.55 then return true end
			return false
		end
		if otherAllies + 1 >= #enemiesNear then return true end
		if catchCount >= 2 and otherAllies >= 1 and (otherAllies + 1 >= #enemiesNear - 1) and nHP >= 0.45 then return true end
		if bot:DistanceFromFountain() <= 4600 and otherAllies >= 2 and (otherAllies + 1 >= #enemiesNear - 1) and nHP >= 0.40 then return true end
		if #enemiesNear <= 1 and nHP >= 0.45 then return true end
		return false
	end

	-- 1. Multi-hero Blink + Call (2+ enemies clustered inside Call AoE!)
	local aoe = bot:FindAoELocation( true, true, bot:GetLocation(), nBlinkRange, nCallEffRadius, 0.25, 0 )
	if aoe ~= nil and aoe.count >= 2 and IsSafeBlinkCallLoc( aoe.targetloc, aoe.count ) then
		local inCluster = J.GetEnemiesNearLoc( aoe.targetloc, nCallEffRadius + 20 )
		local unDisabledCnt = 0
		for _, e in ipairs( inCluster ) do
			if J.IsValidHero( e ) and J.CanCastOnMagicImmune( e ) and J.CanChainDisable( e, 0.45 ) then
				unDisabledCnt = unDisabledCnt + 1
			end
		end
		if unDisabledCnt >= 1 then
			return BOT_ACTION_DESIRE_HIGH, blinkItem, aoe.targetloc, 'BlinkQ-多人先手:' .. tostring( aoe.count )
		end
	end

	-- 2. Interrupt channeling enemy hero (WD Death Ward, CM Freezing Field, TP, etc.)
	for _, npcEnemy in ipairs( hEnemyList ) do
		if J.IsValidHero( npcEnemy ) and npcEnemy:IsChanneling()
			and J.CanCastOnMagicImmune( npcEnemy )
			and IsSafeBlinkCallLoc( npcEnemy:GetLocation(), 1 )
		then
			return BOT_ACTION_DESIRE_HIGH, blinkItem, npcEnemy:GetLocation(), 'BlinkQ-打断:' .. J.Chat.GetNormName( npcEnemy )
		end
	end

	-- 2.5 Rescue an allied core actively under attack nearby (fixes 4v2 core abandoned at 600u while Axe holds Blink+Call!)
	for _, npcAlly in ipairs( hAllyList ) do
		if npcAlly ~= bot and J.IsValidHero( npcAlly ) and not npcAlly:IsIllusion()
		and J.IsCore( npcAlly ) and J.GetHP( npcAlly ) < 0.72 and npcAlly:WasRecentlyDamagedByAnyHero( 2.5 ) then
			for _, npcEnemy in ipairs( hEnemyList ) do
				if J.IsValidHero( npcEnemy ) and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnMagicImmune( npcEnemy ) and J.CanChainDisable( npcEnemy, 0.45 )
				and GetUnitToUnitDistance( npcAlly, npcEnemy ) <= 900
				and IsSafeBlinkCallLoc( npcEnemy:GetLocation(), 1 ) then
					return BOT_ACTION_DESIRE_HIGH, blinkItem, npcEnemy:GetLocation(), 'BlinkQ-救核心:' .. J.Chat.GetNormName( npcEnemy )
				end
			end
		end
	end

	-- 3. Priority single-target Blink + Call catch during gank / teamfight / GoingOnSomeone / tower defense
	if J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot, 1400 ) or J.IsDefending( bot ) then
		local catchTgt, bestCatchScore = nil, -1
		for _, e in ipairs( hEnemyList ) do
			if J.IsValidHero( e ) and not J.IsSuspiciousIllusion( e ) and J.CanCastOnMagicImmune( e )
			and J.CanChainDisable( e, 0.45 ) and IsSafeBlinkCallLoc( e:GetLocation(), 1 ) then
				local eHp = math.max( 1, e:GetHealth() or 1000 )
				local eArm = math.max( 0, (e.GetArmor and e:GetArmor()) or 0 )
				local eEhp = eHp * (1.0 + 0.06 * eArm)
				local sc = ((e:GetAttackRange() or 150) >= 400 and 400 or 100) + (2400 / math.max( 700, eHp )) * 250
				if e == botTarget and not (eEhp >= 5500 and J.GetHP( e ) >= 0.65) then sc = sc + 220 end
				if eEhp >= 5500 and J.GetHP( e ) >= 0.65 then sc = sc - 350 end
				if sc > bestCatchScore then bestCatchScore, catchTgt = sc, e end
			end
		end
		if J.IsValidHero( catchTgt ) then
			local predLoc = (catchTgt.GetExtrapolatedLocation ~= nil) and catchTgt:GetExtrapolatedLocation( 0.25 ) or catchTgt:GetLocation()
			if predLoc == nil or not IsLocationPassable( predLoc ) or GetUnitToLocationDistance( bot, predLoc ) > nBlinkRange then
				predLoc = catchTgt:GetLocation()
			end
			return BOT_ACTION_DESIRE_HIGH, blinkItem, predLoc, 'BlinkQ-先手:' .. J.Chat.GetNormName( catchTgt )
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil, nil, nil
end

function X.ConsiderQ()


	if not J.CanCastAbility(abilityQ) then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	
	local nRadius = abilityQ:GetSpecialValueInt( 'radius' )
	if (talent7 ~= nil and not talent7:IsNull() and talent7:IsTrained()) then nRadius = nRadius + talent7:GetSpecialValueInt( 'value' ) end
	
	local nCastRange = nRadius
	local nCallEffRadius = math.max( 275, nRadius - 10 )
	
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = 0
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCallEffRadius )
	local hCastTarget = nil
	local sCastMotive = nil
	
	--打断敌人施法
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do 
		if J.IsValidHero( npcEnemy )
			and npcEnemy:IsChanneling()
		then
			hCastTarget = npcEnemy
			sCastMotive = 'Q-打断'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, sCastMotive		
		end
	end

	--多目标嘲讽: 身边有2+名敌人且至少1名可无缝衔接控制 -> 立刻开吼!
	if #nInRangeEnemyList >= 2 then
		for _, npcEnemy in pairs( nInRangeEnemyList ) do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnMagicImmune( npcEnemy )
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.15 )
			then
				sCastMotive = 'Q-多人嘲讽:' .. tostring( #nInRangeEnemyList )
				return BOT_ACTION_DESIRE_HIGH, sCastMotive
			end
		end
	end
	
	--攻击敌人或团战时 (支持0空窗无缝链控!)
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( botTarget, bot, nCallEffRadius )
			and J.CanCastOnMagicImmune( botTarget )			
			and J.CanChainDisable( botTarget, nCastPoint + 0.15 )
		then			
			hCastTarget = botTarget
			sCastMotive = 'Q-先手'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, sCastMotive
		end
	end

	if J.IsInTeamFight( bot, 1200 ) or J.IsDefending( bot ) or J.IsPushing( bot )
		or ( bot:WasRecentlyDamagedByAnyHero( 2.0 ) and ( nHP < 0.72 or #hAllyList >= 2 ) )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList ) do
			if J.IsValidHero( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnMagicImmune( npcEnemy )
				and J.CanChainDisable( npcEnemy, nCastPoint + 0.15 )
			then
				sCastMotive = 'Q-近身反打:'..J.Chat.GetNormName( npcEnemy )
				return BOT_ACTION_DESIRE_HIGH, sCastMotive
			end
		end
	end
	


	--保护被追击的队友 (ALL positions including Pos 3 core Axe peel for injured allies!)
	for _, npcAlly in pairs( hAllyList ) do
		if J.IsValidHero( npcAlly )
			and npcAlly ~= bot
			and not npcAlly:IsIllusion()
			and ( J.IsRetreating( npcAlly ) or J.GetHP( npcAlly ) < 0.58 )
			and npcAlly:WasRecentlyDamagedByAnyHero( 2.5 )
		then
			for _, npcEnemy in pairs( nInRangeEnemyList ) do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnMagicImmune( npcEnemy )
					and not J.IsDisabled( npcEnemy )
					and J.IsInRange( npcAlly, npcEnemy, 520 )
				then
					hCastTarget = npcEnemy
					sCastMotive = 'Q-保护队友'..J.Chat.GetNormName( hCastTarget )
					return BOT_ACTION_DESIRE_HIGH, sCastMotive
				end
			end
		end
	end

	--带线时嘲讽小兵攻击自己
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
		and not ( J.IsLaning( bot ) and not J.IsCore( bot ) and J.IsThereNonSelfCoreNearby( 1200 ) )
		and J.IsAllowedToSpam( bot, nManaCost )
		and bot:GetAttackTarget() ~= nil
		and DotaTime() > 6 * 60
		and #hAllyList <= 2 
		and #hEnemyList == 0
	then
		local laneCreepList = bot:GetNearbyLaneCreeps( nRadius - 50, true )
		if #laneCreepList >= 4
			and not laneCreepList[1]:HasModifier( "modifier_fountain_glyph" )
		then
			sCastMotive = 'Q-带线'..(#laneCreepList)
			return BOT_ACTION_DESIRE_HIGH, sCastMotive
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if  J.IsRoshan(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:IsDisarmed()
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if  J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	--farming: taunt 3+ neutral creeps when healthy
	if J.IsFarming( bot )
		and #hEnemyList == 0
		and nHP > 0.5
		and J.GetManaAfter( nManaCost ) > 0.3
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nRadius - 50 )
		if #nNeutralCreeps >= 3
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderW()


	if not J.CanCastAbility(abilityW) then return 0 end

	local nSkillLV = abilityW:GetLevel()
	local nCastRange = abilityW:GetCastRange() + aetherRange
	local nRadius = 600
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	
	local nDuration = abilityW:GetSpecialValueInt( 'duration' )
	local nDamage = abilityW:GetSpecialValueInt( 'damage_per_second' ) * nDuration
	
	local nDamageType = DAMAGE_TYPE_PURE
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil
	
	
	--击杀低血量敌人
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do 
		if J.IsValid( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and J.CanKillTarget( npcEnemy, nDamage, DAMAGE_TYPE_PURE )
			and not npcEnemy:HasModifier( 'modifier_axe_battle_hunger' )
		then
			hCastTarget = npcEnemy
			sCastMotive = 'W-击杀'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	
	end
	
	
	--攻击敌人时
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )			
			and J.CanCastOnTargetAdvanced( botTarget )
			and not botTarget:HasModifier( 'modifier_axe_battle_hunger' )
		then			
			hCastTarget = botTarget
			sCastMotive = 'W-先手'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
	
	
	--团战中对血量最低的敌人使用
	if J.IsInTeamFight( bot, 1200 )
	then
		local npcWeakestEnemy = nil
		local npcWeakestEnemyHealth = 100000

		for _, npcEnemy in pairs( nInBonusEnemyList )
		do
			if J.IsValid( npcEnemy )
				and not npcEnemy:HasModifier( 'modifier_axe_battle_hunger' )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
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
		then
			hCastTarget = npcWeakestEnemy
			sCastMotive = 'W-团战'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
	
	
	--对线期间消耗 (Battle Hunger only targets enemy heroes; support Axe zones more actively)
	if J.IsLaning( bot ) and ( nMP > 0.5 or ( not J.IsCore( bot ) and nMP > 0.35 ) )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do 
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and npcEnemy:GetAttackTarget() == nil
				and not npcEnemy:HasModifier( 'modifier_axe_battle_hunger' )
			then
				hCastTarget = npcEnemy
				sCastMotive = 'W-对线消耗:'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		
		end	
	end
	
	
	
	--撤退时保护自己
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not npcEnemy:HasModifier( 'modifier_axe_battle_hunger' )
			then
				hCastTarget = npcEnemy
				sCastMotive = 'W-撤退:'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end
	
	--打野时
	if J.IsFarming( bot )
		and nSkillLV >= 2
		and J.GetManaAfter( nManaCost ) > 0.3
	then
		local neutralCreepList = bot:GetNearbyNeutralCreeps( nCastRange + 100 )

		local targetCreep = J.GetMostHpUnit( neutralCreepList )

		if J.IsValid( targetCreep )
			and not J.IsRoshan( targetCreep )
			and not targetCreep:HasModifier( 'modifier_axe_battle_hunger' )
			and not J.CanKillTarget( targetCreep, bot:GetAttackDamage() * 2.88, DAMAGE_TYPE_PHYSICAL )
		then
			hCastTarget = targetCreep
			sCastMotive = 'W-打野'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
	    end
	end


	if J.IsDoingRoshan(bot)
	then
		if  J.IsRoshan(botTarget)
        and not J.IsDisabled(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        and not botTarget:HasModifier('modifier_axe_battle_hunger')
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if  J.IsTormentor(botTarget)
        and not J.IsDisabled(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        and not botTarget:HasModifier('modifier_axe_battle_hunger')
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end


	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderR()


	if not J.CanCastAbility(abilityR) then return 0 end

	local nSkillLV = abilityR:GetLevel()
	local nCastRange = abilityR:GetCastRange()
	local nRadius = 600
	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()
	
	local nKillDamage = abilityR:GetSpecialValueInt( 'damage' )
	if nKillDamage == 0 then nKillDamage = abilityR:GetSpecialValueInt( 'kill_threshold' ) end
	if nKillDamage == 0 then nKillDamage = 175 + 100 * nSkillLV end
	if (talent8 ~= nil and not talent8:IsNull() and talent8:IsTrained())
		and nKillDamage < 175 + 100 * nSkillLV + 150
	then
		nKillDamage = nKillDamage + talent8:GetSpecialValueInt( 'value' )
	end
	
	local nDamageType = DAMAGE_TYPE_PURE
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 350 )
	local hCastTarget = nil
	local sCastMotive = nil
	
	
	--直接斩杀血量低于斩杀线的敌人
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do 
		if J.IsValidHero( npcEnemy )
			and npcEnemy:CanBeSeen()
			and npcEnemy:GetHealth() + npcEnemy:GetHealthRegen() * 0.8 < nKillDamage
			and not J.IsHaveAegis( npcEnemy )
			and not npcEnemy:IsInvulnerable()
			and not X.HasSpecialModifier( npcEnemy )
			and not X.IsKillBotAntiMage( npcEnemy )
		then
			hCastTarget = npcEnemy
			sCastMotive = 'R-击杀'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive			
		end
	end


	return BOT_ACTION_DESIRE_NONE


end


function X.HasSpecialModifier( npcEnemy )

	if npcEnemy:HasModifier( 'modifier_winter_wyvern_winters_curse' )
		or npcEnemy:HasModifier( 'modifier_winter_wyvern_winters_curse_aura' )
		or npcEnemy:HasModifier( 'modifier_antimage_spell_shield' )
		or npcEnemy:HasModifier( 'modifier_item_lotus_orb_active' )
		or npcEnemy:HasModifier( 'modifier_item_aeon_disk_buff' )
		or npcEnemy:HasModifier( 'modifier_item_sphere_target' )
		or npcEnemy:HasModifier( 'modifier_illusion' )
	then
		return true
	else
		return false	
	end

end


function X.IsKillBotAntiMage( npcEnemy )

	if not npcEnemy:IsBot() 
		or npcEnemy:GetUnitName() ~= 'npc_dota_hero_antimage'
		or npcEnemy:IsStunned()
		or npcEnemy:IsHexed()
		or npcEnemy:IsNightmared()
		or npcEnemy:IsChanneling()
		or J.IsTaunted( npcEnemy )
	then
		return false
	end
	
	return true

end


return X
-- dota2jmz@163.com QQ:2462331592..
