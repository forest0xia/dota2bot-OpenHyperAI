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
						{1,3,3,1,3,6,3,1,1,2,6,2,2,2,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_refresher",--
	"item_octarine_core",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_pipe",
	"item_aghanims_shard",
	"item_force_staff",--
	"item_boots_of_bearing",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_refresher",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
	"item_crystal_maiden_outfit",
	"item_hand_of_midas",
	"item_kaya",
	"item_aghanims_shard",
	"item_kaya_and_sange",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_refresher",--
	"item_ultimate_scepter_2",
	"item_travel_boots",
	"item_octarine_core",--
	"item_sheepstick",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_bottle",
	"item_null_talisman",
	"item_magic_wand",
	"item_arcane_boots",
	"item_kaya",
	"item_aghanims_shard",
	"item_kaya_and_sange",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_refresher",--
	"item_ultimate_scepter_2",
	"item_travel_boots",
	"item_octarine_core",--
	"item_sheepstick",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_crystal_maiden_outfit",
	"item_aghanims_shard",
	"item_shivas_guard",--
	"item_ultimate_scepter",
	"item_black_king_bar",--
	"item_refresher",--
	"item_ultimate_scepter_2",
	"item_travel_boots",
	"item_octarine_core",--
	"item_sheepstick",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_kaya_and_sange", "item_bottle",
	"item_kaya_and_sange", "item_null_talisman",
	"item_shivas_guard", "item_null_talisman",
	"item_shivas_guard", "item_magic_wand",
	"item_ultimate_scepter", "item_magic_wand",
	"item_refresher", "item_hand_of_midas",
	"item_travel_boots", "item_arcane_boots",
	"item_travel_boots", "item_tranquil_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_priest' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true


local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )


local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castELocation
local castRDesire, castRLocation
local castRFRDesire, castRFRLocation

local nKeepMana, nMP, nHP, nLV, hEnemyHeroList
local aetherRange = 0

local abilityRef = nil
local upheavalFarmLoc, upheavalFarmTime = nil, -100


function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
		and ( not J.IsKeyWordUnit( 'npc_dota_warlock_minor_imp', hMinionUnit ) )
	then
		Minion.IllusionThink( hMinionUnit )
	end

	-- if Minion.IsValidUnit( hMinionUnit )
	-- then
	-- 	if string.find(hMinionUnit:GetUnitName(), "warlock_golem") then
	-- 		local target = J.GetProperTarget( bot )
	-- 		local hMinionUnitTarget = hMinionUnit:GetTarget()
		
	-- 		if target ~= nil then
	-- 			hMinionUnit:Action_AttackUnit(target, false)
	-- 			return
	-- 		end
	-- 		if hMinionUnitTarget ~= nil then
	-- 			hMinionUnit:Action_AttackUnit(hMinionUnitTarget, false)
	-- 			return
	-- 		end

	-- 		if hEnemyHeroList == nil then
	-- 			hEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	-- 		end
			
	-- 		if bot:IsAlive() and #hEnemyHeroList <= 0 then
	-- 			if GetUnitToUnitDistance(hMinionUnit, bot) > 500 then
	-- 				hMinionUnit:Action_MoveToLocation(bot:GetLocation())
	-- 			else
	-- 				hMinionUnit:Action_MoveToLocation(bot:GetLocation() + RandomVector(200))
	-- 			end
	-- 			return
	-- 		end
	-- 	end

	-- 	Minion.MinionThink(hMinionUnit)
	-- end

end


function X.SkillsComplement()
	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )

	X.WarlockShouldMove()
	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	nKeepMana = 400
	aetherRange = 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	hEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	abilityRef = J.IsItemAvailable( "item_refresher" )

	local aether = J.IsItemAvailable( "item_aether_lens" )
	if aether ~= nil then aetherRange = 225 end


	castQDesire, castQTarget = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
		return
	end


	castRFRDesire, castRFRLocation = X.ConsiderRFR()
	if ( castRFRDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRFRLocation + RandomVector( 50 ) )
		bot:ActionQueue_UseAbility( abilityRef )
		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRFRLocation + RandomVector( 50 ) )
		return

	end


	castRDesire, castRLocation = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRLocation )
		return

	end


	castWDesire, castWTarget = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )
		
		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )

		return
	end

	castEDesire, castELocation = X.ConsiderE()
	if ( castEDesire > 0 )
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityE, castELocation )
		return
	end


end

function X.WarlockShouldMove()
	if not bot:IsChanneling() then
		if upheavalFarmLoc ~= nil and DotaTime() - upheavalFarmTime >= 1.5 then
			upheavalFarmLoc = nil
		end
		return
	end

	if bot:IsAlive()
	and not bot:HasModifier( "modifier_teleporting" )
	then
		if #J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE ) >= 1
		and bot:WasRecentlyDamagedByAnyHero(3)
		and J.GetHP(bot) < 0.5
		then
			upheavalFarmLoc = nil
			bot:Action_ClearActions( true )
			bot:Action_MoveToLocation(J.GetTeamFountain())
			return
		end

		local activeAb = bot:GetCurrentActiveAbility()
		if activeAb ~= nil
		and not activeAb:IsNull()
		and activeAb:GetName() == "warlock_upheaval"
		and upheavalFarmLoc ~= nil
		and DotaTime() - upheavalFarmTime >= 1.0
		then
			if #J.GetNearbyHeroes( bot, 1100, true, BOT_MODE_NONE ) >= 1 then
				upheavalFarmLoc = nil
				bot:Action_ClearActions( true )
				return
			end

			local nRadius = ( abilityE ~= nil and not abilityE:IsNull() and abilityE:GetSpecialValueInt( "aoe" ) or 500 )
			if nRadius <= 0 then nRadius = 500 end
			local bHasAliveCreep = false
			local nLaneCreeps = bot:GetNearbyLaneCreeps( 1600, true )
			if nLaneCreeps ~= nil then
				for _, creep in pairs( nLaneCreeps ) do
					if J.IsValid( creep ) and GetUnitToLocationDistance( creep, upheavalFarmLoc ) <= nRadius + 100 then
						bHasAliveCreep = true
						break
					end
				end
			end
			if not bHasAliveCreep then
				local nNeutralCreeps = bot:GetNearbyNeutralCreeps( 1600 )
				if nNeutralCreeps ~= nil then
					for _, creep in pairs( nNeutralCreeps ) do
						if J.IsValid( creep ) and GetUnitToLocationDistance( creep, upheavalFarmLoc ) <= nRadius + 100 then
							bHasAliveCreep = true
							break
						end
					end
				end
			end
			if not bHasAliveCreep then
				upheavalFarmLoc = nil
				bot:Action_ClearActions( true )
				return
			end
		end
	end
end

function X.ConsiderR()

	if not J.CanCastAbility(abilityR) then return BOT_ACTION_DESIRE_NONE, nil	end

	local nCastRange = abilityR:GetCastRange() + aetherRange
	local nCastPoint = abilityR:GetCastPoint()
	local manaCost = abilityR:GetManaCost()
	local nRadius = abilityR:GetSpecialValueInt( "aoe" )
	local hTrueHeroList = J.GetEnemyList( bot, 1400 )


	local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
	if ( locationAoE.count >= 2 and #hTrueHeroList >= 2 )
		or locationAoE.count >= 3
	then
		return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
	end
	if locationAoE.count >= 1 and J.GetHP( bot ) < 0.38 and #hTrueHeroList >= 1
	then
		return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
	end


	--进攻时
	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if J.IsValidHero( npcTarget )
			and J.CanCastOnMagicImmune( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange + 200 )
		then
			if #hTrueHeroList >= 2 then
				return BOT_ACTION_DESIRE_HIGH, npcTarget:GetExtrapolatedLocation( nCastPoint )
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderRFR()

	if not J.CanCastAbility(abilityR)
		or abilityRef == nil
		or not abilityRef:IsFullyCastable()
	then return BOT_ACTION_DESIRE_NONE, nil end

	if bot:GetMana() < abilityR:GetManaCost() * 2 + abilityRef:GetManaCost()
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = abilityR:GetCastRange() + aetherRange
	local nCastPoint = abilityR:GetCastPoint()
	local manaCost = abilityR:GetManaCost()
	local nRadius = abilityR:GetSpecialValueInt( "aoe" )
	local hTrueHeroList = J.GetEnemyList( bot, 1600 )

	--进攻时
	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if J.IsValidHero( npcTarget )
			and J.CanCastOnMagicImmune( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange + 200 )
		then
			if #hTrueHeroList >= 3 then
				return BOT_ACTION_DESIRE_HIGH, npcTarget:GetExtrapolatedLocation( nCastPoint )
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderE()

	if not J.CanCastAbility(abilityE) then return BOT_ACTION_DESIRE_NONE, nil end

	local nCastRange = abilityE:GetCastRange() + 30 + aetherRange
	local nCastPoint = abilityE:GetCastPoint()
	local manaCost = abilityE:GetManaCost()
	local nRadius = abilityE:GetSpecialValueInt( "aoe" )
	local bCore = J.IsCore( bot )
	local bSupYieldLane = J.IsLaning( bot ) and not bCore and J.IsThereNonSelfCoreNearby( 1200 )

	if J.IsInTeamFight( bot, 1200 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius/2, 0, 0 )
		if ( locationAoE.count >= 2 )
		then
			upheavalFarmLoc = nil
			return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if J.IsValidHero( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange + 200 )
		then
			local enemies = J.GetNearbyHeroes(npcTarget, nRadius, false, BOT_MODE_NONE )
			if #enemies >= 2 then
				upheavalFarmLoc = nil
				return BOT_ACTION_DESIRE_HIGH, npcTarget:GetExtrapolatedLocation( nCastPoint )
			end
		end
	end

	--清线 / 打野 (拥有魔晶或满级剧变且附近无敌方英雄时引导清兵清野; 信任 Desire 层 J.IsFarming 授权)
	local bFarmingMode = J.IsFarming( bot )
	if #hEnemyHeroList == 0
		and ( J.HasAghanimsShard( bot ) or abilityE:GetLevel() >= 3 )
		and nMP > 0.30
	then
		if bFarmingMode or ( bCore and ( J.IsPushing( bot ) or J.IsDefending( bot ) ) )
		then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
			if nLaneCreeps ~= nil and #nLaneCreeps >= 3
			then
				local loc = J.GetCenterOfUnits( nLaneCreeps )
				upheavalFarmLoc = loc
				upheavalFarmTime = DotaTime()
				return BOT_ACTION_DESIRE_HIGH, loc
			end

			local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
			local hValidNeutrals = {}
			for _, creep in pairs( nNeutralCreeps )
			do
				if J.IsValid( creep )
					and J.CanCastOnNonMagicImmune( creep )
					and not creep:IsAncientCreep()
				then
					table.insert( hValidNeutrals, creep )
				end
			end
			if #hValidNeutrals >= 2
			then
				local loc = J.GetCenterOfUnits( hValidNeutrals )
				upheavalFarmLoc = loc
				upheavalFarmTime = DotaTime()
				return BOT_ACTION_DESIRE_HIGH, loc
			end
		elseif J.IsLaning( bot )
			and not bSupYieldLane
			and bCore
			and J.HasAghanimsShard( bot )
			and nMP > 0.40
		then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
			if nLaneCreeps ~= nil and #nLaneCreeps >= 4
			then
				local loc = J.GetCenterOfUnits( nLaneCreeps )
				upheavalFarmLoc = loc
				upheavalFarmTime = DotaTime()
				return BOT_ACTION_DESIRE_MODERATE, loc
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

local lastCheck = -90
function X.ConsiderW()

	if not J.CanCastAbility(abilityW) then	return BOT_ACTION_DESIRE_NONE, nil	end

	local nCastRange = abilityW:GetCastRange() + 50 + aetherRange
	local nCastPoint = abilityW:GetCastPoint()
	local manaCost = abilityW:GetManaCost()

	if DotaTime() >= lastCheck + 0.5 then
		local weakest = nil
		local minHP = 100000
		local allies = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE )
		if #allies > 0 then
			for i=1, #allies do
				if not allies[i]:HasModifier( "modifier_warlock_shadow_word" )
					and J.CanCastOnMagicImmune( allies[i] )
					and allies[i]:GetHealth() <= minHP
	 				and allies[i]:GetHealth() <= 0.65 * allies[i]:GetMaxHealth()
				then
					weakest = allies[i]
					minHP = allies[i]:GetHealth()
				end
			end
		end
		if weakest ~= nil 
		then
			return BOT_ACTION_DESIRE_HIGH, weakest
		end
		lastCheck = DotaTime()
	end

	if J.IsInTeamFight( bot, 1200 )
	then
		local npcWeakestEnemy = nil
		local npcWeakestEnemyHealth = 10000
		local nEnemysHeroesInRange = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		for _, npcEnemy in pairs( nEnemysHeroesInRange )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not npcEnemy:HasModifier( "modifier_warlock_shadow_word" )
			then
				local npcEnemyHealth = npcEnemy:GetHealth()
				if ( npcEnemyHealth < npcWeakestEnemyHealth )
				then
					npcWeakestEnemyHealth = npcEnemyHealth
					npcWeakestEnemy = npcEnemy
				end
			end
		end

		if ( npcWeakestEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcWeakestEnemy
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		local target = J.GetProperTarget( bot )
		if J.IsValidHero( target )
			and J.CanCastOnNonMagicImmune( target )
			and J.CanCastOnTargetAdvanced( target )
			and J.IsInRange( target, bot, nCastRange )
			and not target:HasModifier( "modifier_warlock_shadow_word" )
		then
			return BOT_ACTION_DESIRE_HIGH, target
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderQ()

	if not J.CanCastAbility(abilityQ) then return BOT_ACTION_DESIRE_NONE, nil end

	local nCastRange = abilityQ:GetCastRange() + 50 + aetherRange
	local nCastPoint = abilityQ:GetCastPoint()
	local manaCost = abilityQ:GetManaCost()
	local nRadius = abilityQ:GetSpecialValueInt( "search_aoe" )
	local bCore = J.IsCore( bot )
	local bSupYieldLane = J.IsLaning( bot ) and not bCore and J.IsThereNonSelfCoreNearby( 1200 )


	if J.IsInTeamFight( bot, 1000 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
		if ( locationAoE.count >= 2 )
		then
			local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
			if J.IsValidHero( nEnemyHeroes[1] )
				and J.CanCastOnNonMagicImmune( nEnemyHeroes[1] )
				and J.CanCastOnTargetAdvanced( nEnemyHeroes[1] )
			then
				return  BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]
			end
		end
	end

	if J.IsRetreating( bot )
	then
		local target = J.GetVulnerableWeakestUnit( bot, true, true, nCastRange - 100 )
		if target ~= nil and J.GetAroundTargetEnemyUnitCount( target, nRadius ) >= 3 then
			return BOT_ACTION_DESIRE_HIGH, target
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		local target = J.GetProperTarget( bot )
		if J.IsValidHero( target )
			and J.CanCastOnNonMagicImmune( target )
			and J.CanCastOnTargetAdvanced( target )
			and J.IsInRange( target, bot, nCastRange )
		then
			if J.GetAroundTargetEnemyUnitCount( target, nRadius ) >= 3 then
				return BOT_ACTION_DESIRE_HIGH, target
			end
		end
	end

	--对线期核心致命连接消耗与推线 (Pos 4/5 严禁在友方核心1200码内对兵线使用)
	if J.IsLaning( bot )
	then
		if bCore and nMP > 0.38
		then
			local nEnemyHeroes = J.GetNearbyHeroes( bot, nCastRange, true, BOT_MODE_NONE )
			for _, enemyHero in pairs( nEnemyHeroes )
			do
				if J.IsValidHero( enemyHero )
					and J.CanCastOnNonMagicImmune( enemyHero )
					and J.CanCastOnTargetAdvanced( enemyHero )
					and J.GetAroundTargetEnemyUnitCount( enemyHero, nRadius ) >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, enemyHero
				end
			end
		end

		if not bSupYieldLane and bCore and nMP > 0.45
		then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
			if nLaneCreeps ~= nil and #nLaneCreeps >= 4
			then
				for _, creep in pairs( nLaneCreeps )
				do
					if J.IsValid( creep )
						and not creep:HasModifier( "modifier_fountain_glyph" )
						and J.GetAroundTargetEnemyUnitCount( creep, nRadius ) >= 4
					then
						return BOT_ACTION_DESIRE_MODERATE, creep
					end
				end
			end
		end
	end

	--清线 / 打野 (信任 Desire 层: 进入 J.IsFarming 时 pos 1-5 均可使用致命连接清线清野)
	local bFarmingMode = J.IsFarming( bot )
	if ( bFarmingMode or ( bCore and ( J.IsPushing( bot ) or J.IsDefending( bot ) ) ) )
		and nMP > 0.28
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if nLaneCreeps ~= nil and #nLaneCreeps >= 3
		then
			for _, creep in pairs( nLaneCreeps )
			do
				if J.IsValid( creep )
					and not creep:HasModifier( "modifier_fountain_glyph" )
					and J.GetAroundTargetEnemyUnitCount( creep, nRadius ) >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, creep
				end
			end
		end

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		local bestNeutral = nil
		local bestHP = 0
		local nValidNeutrals = 0
		for _, creep in pairs( nNeutralCreeps )
		do
			if J.IsValid( creep )
				and J.CanCastOnNonMagicImmune( creep )
				and not creep:IsAncientCreep()
			then
				nValidNeutrals = nValidNeutrals + 1
				if creep:GetHealth() > bestHP
				then
					bestHP = creep:GetHealth()
					bestNeutral = creep
				end
			end
		end
		if nValidNeutrals >= 2 and bestNeutral ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, bestNeutral
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

return X
-- dota2jmz@163.com QQ:2462331592..
