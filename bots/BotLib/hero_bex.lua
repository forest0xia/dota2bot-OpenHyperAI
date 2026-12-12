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
						{1,3,1,2,3,6,1,1,3,3,6,2,2,2,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_tango",
	"item_enchanted_mango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_essence_distiller",--
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_guardian_greaves",--
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_cyclone",
	"item_black_king_bar",--
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_magic_wand",
    "item_boots",
    "item_tranquil_boots",
	"item_glimmer_cape",--
    "item_pavise",
    'item_pipe',--
    "item_solar_crest",--
    "item_force_staff",--
    "item_boots_of_bearing",--
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_wind_waker",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_tango",
	"item_enchanted_mango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_veil_of_discord",--
	"item_aghanims_shard",
	"item_guardian_greaves",--
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_cyclone",
	"item_black_king_bar",--
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_enchanted_mango",

	"item_magic_wand",
	"item_arcane_boots",
	"item_essence_distiller",--
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_aghanims_shard",
	"item_cyclone",
	"item_black_king_bar",--
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_octarine_core",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",

}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_priest' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sAbilityList'] = sAbilityList

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = true
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

"npc_dota_hero_bex" ( HeroID 150 )

"Ability1"		"bex_cosmic_horrors"
"Ability2"		"bex_eldritch_grasp"
"Ability3"		"bex_shriek"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"bex_howling_mass"

Linked hidden abilities (fetched by name, refreshed every tick in SkillsComplement):
"bex_shriek_stop"	stops the bex_shriek channel
"bex_engorge"		becomes castable while bex_howling_mass is active
"bex_tendril"		granted by Aghanim's Scepter

Ability facts (7.42):
Q bex_cosmic_horrors	POINT | AOE, cast range 900, cast point 0.3, radius 275, damage 50/75/100/125, root 1/1.5/2/2.5s
W bex_eldritch_grasp	UNIT_TARGET (friendly), cast range 700, cast point 0, pulls enemies around the target toward the target and damages them
E bex_shriek		POINT | AOE channel, cast range 1100, cast point 0.3, channeled damage waves
R bex_howling_mass	NO_TARGET, cast point 1.0, shield 600/1200/1800, duration 12/13/14, damage aura radius 250
  bex_engorge		NO_TARGET, 30s cooldown, 100 mana, damage 150/225/300 radius 350
  bex_tendril		Aghanim's Scepter, POINT, cast range 900, 250 mana, 60s cooldown

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local abilityShriekStop = bot:GetAbilityByName( 'bex_shriek_stop' )
local abilityEngorge = bot:GetAbilityByName( 'bex_engorge' )
local abilityTendril = bot:GetAbilityByName( 'bex_tendril' )

local castQDesire, castQLocation
local castWDesire, castWTarget
local castEDesire, castELocation
local castRDesire
local castEngorgeDesire
local castTendrilDesire, castTendrilLocation

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0


function X.SkillsComplement()

	-- Linked abilities are added/removed by the engine at runtime, so refresh their handles every tick.
	abilityShriekStop = bot:GetAbilityByName( 'bex_shriek_stop' )
	abilityEngorge = bot:GetAbilityByName( 'bex_engorge' )
	abilityTendril = bot:GetAbilityByName( 'bex_tendril' )

	-- While the shriek channel is running J.CanNotUseAbility() blocks everything, so check the
	-- stop helper first: bail out of the channel when it is no longer worth it.
	local nShriekStopDesire, sStopMotive = X.ConsiderShriekStop()
	if ( nShriekStopDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sStopMotive )

		if abilityShriekStop ~= nil
			and not abilityShriekStop:IsNull()
			and abilityShriekStop:IsFullyCastable()
		then
			bot:Action_UseAbility( abilityShriekStop )
		else
			-- Safety net: break the channel the way other channeling heroes do.
			bot:Action_ClearActions( true )
		end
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
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1200 )

	local aether = J.IsItemAvailable( "item_aether_lens" )
	if aether ~= nil then aetherRange = 200 end


	-- 1) Ultimate first: big team fight / brawl, or a panic shield while being focused.
	castRDesire, sMotive = X.ConsiderR()
	if ( castRDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbility( abilityR )
		return
	end

	castEngorgeDesire, sMotive = X.ConsiderEngorge()
	if ( castEngorgeDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbility( abilityEngorge )
		return
	end


	-- 2) Shriek: channeled AOE damage when at least two enemy heroes can be hit.
	castEDesire, castELocation, sMotive = X.ConsiderE()
	if ( castEDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityE, castELocation )
		return
	end


	-- 3) Cosmic Horrors: main nuke / root, cast on the best AOE or current target location.
	castQDesire, castQLocation, sMotive = X.ConsiderQ()
	if ( castQDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityQ, castQLocation )
		return
	end


	-- 4) Eldritch Grasp: pull clustered enemies towards self or a nearby ally hero.
	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return
	end


	-- 5) Aghanim's Scepter tendril: long range catch.
	castTendrilDesire, castTendrilLocation, sMotive = X.ConsiderTendril()
	if ( castTendrilDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityTendril, castTendrilLocation )
		return
	end

end


-- Stops the bex_shriek channel when it is no longer worth the risk.
function X.ConsiderShriekStop()

	if not bot:IsAlive()
		or not bot:IsChanneling()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	-- bex_shriek is the only channel Bex has: stop it when it is not worth the risk anymore.
	if J.GetHP( bot ) < 0.3
	then
		return BOT_ACTION_DESIRE_HIGH, 'E-Stop:LowHP'
	end

	-- Nothing left in range to damage: cancel the channel.
	local nInRangeEnemyList = J.GetNearbyHeroes( bot, 1100, true, BOT_MODE_NONE )
	if nInRangeEnemyList == nil or #nInRangeEnemyList == 0
	then
		return BOT_ACTION_DESIRE_HIGH, 'E-Stop:NoEnemy'
	end

	return BOT_ACTION_DESIRE_NONE

end


-- bex_howling_mass: no-target shield + damage aura ultimate.
function X.ConsiderR()

	if abilityR == nil
		or abilityR:IsNull()
		or not abilityR:IsFullyCastable()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nManaCost = abilityR:GetManaCost()
	if bot:GetMana() < nManaCost
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nInRangeEnemyList = J.GetNearbyHeroes( bot, 1200, true, BOT_MODE_NONE )
	if nInRangeEnemyList == nil or #nInRangeEnemyList == 0
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nCloseEnemyList = J.GetNearbyHeroes( bot, 900, true, BOT_MODE_NONE )
	if nCloseEnemyList == nil then nCloseEnemyList = {} end

	-- Full fledged team fight: the shield + aura damage turn fights.
	if J.IsInTeamFight( bot, 1200 )
		and #nInRangeEnemyList >= 2
	then
		return BOT_ACTION_DESIRE_HIGH, 'R-Fight:'..( #nInRangeEnemyList )
	end

	-- Two or more enemy heroes close: pop it and walk into them.
	if #nCloseEnemyList >= 2
	then
		return BOT_ACTION_DESIRE_HIGH, 'R-Brawl:'..( #nCloseEnemyList )
	end

	-- HP is dropping and enemies are close: use the shield to survive / turn the dive.
	if nHP < 0.55
		and bot:WasRecentlyDamagedByAnyHero( 2.0 )
		and #nCloseEnemyList >= 1
	then
		return BOT_ACTION_DESIRE_HIGH, 'R-LowHP:'..( #nCloseEnemyList )
	end

	return BOT_ACTION_DESIRE_NONE

end


-- bex_engorge: becomes castable while bex_howling_mass is active.
function X.ConsiderEngorge()

	if abilityEngorge == nil
		or abilityEngorge:IsNull()
		or abilityEngorge:IsHidden()
		or not abilityEngorge:IsFullyCastable()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nManaCost = abilityEngorge:GetManaCost()
	if bot:GetMana() < nManaCost
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = abilityEngorge:GetSpecialValueInt( 'radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 350 end

	local nInRangeEnemyList = J.GetEnemiesNearLoc( bot:GetLocation(), nRadius )
	if nInRangeEnemyList == nil or #nInRangeEnemyList == 0
	then
		return BOT_ACTION_DESIRE_NONE
	end

	return BOT_ACTION_DESIRE_HIGH, 'R-Engorge:'..( #nInRangeEnemyList )

end


-- bex_shriek: point target channeled AOE damage.
function X.ConsiderE()

	if abilityE == nil
		or abilityE:IsNull()
		or not abilityE:IsFullyCastable()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nCastRange = abilityE:GetCastRange() + aetherRange
	local nManaCost = abilityE:GetManaCost()
	local nRadius = abilityE:GetSpecialValueInt( 'radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 350 end

	if bot:GetMana() < nManaCost
	then
		return BOT_ACTION_DESIRE_NONE
	end

	-- Do not plant ourselves and channel while running away below dangerous HP.
	if J.IsRetreating( bot ) and J.GetHP( bot ) < 0.4
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nInRangeEnemyList = J.GetNearbyHeroes( bot, nCastRange + 100, true, BOT_MODE_NONE )
	if nInRangeEnemyList == nil or #nInRangeEnemyList < 2
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
	if nAoeLoc ~= nil
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and J.IsInLocRange( npcEnemy, nAoeLoc, nRadius + 50 )
			then
				return BOT_ACTION_DESIRE_HIGH, nAoeLoc, 'E-Fight:'..( #nInRangeEnemyList )
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


-- bex_cosmic_horrors: point target AOE nuke + root.
function X.ConsiderQ()

	if abilityQ == nil
		or abilityQ:IsNull()
		or not abilityQ:IsFullyCastable()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = abilityQ:GetCastRange() + aetherRange
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nRadius = abilityQ:GetSpecialValueInt( 'impact_radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 275 end

	local nDamage = abilityQ:GetSpecialValueInt( 'impact_damage' )
	if nDamage == nil or nDamage <= 0 then nDamage = abilityQ:GetAbilityDamage() end
	if nDamage == nil or nDamage <= 0 then nDamage = 50 + ( nSkillLV - 1 ) * 25 end

	if bot:GetMana() < nManaCost
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nInRangeEnemyList = J.GetNearbyHeroes( bot, nCastRange + 32, true, BOT_MODE_NONE )
	if nInRangeEnemyList == nil then nInRangeEnemyList = {} end

	-- Kill secure / channel interrupt: the root also cancels channels.
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
		then
			local nDelayTime = nCastPoint + GetUnitToUnitDistance( bot, npcEnemy ) / 1000
			if J.WillMagicKillTarget( bot, npcEnemy, nDamage * 1.6, nDelayTime )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'Q-Kill:'..J.Chat.GetNormName( npcEnemy )
			end

			if npcEnemy:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'Q-Check:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end

	-- AOE: hit at least two enemy heroes with one cast.
	if #nInRangeEnemyList >= 2
	then
		local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			for _, npcEnemy in pairs( nInRangeEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and J.IsInLocRange( npcEnemy, nAoeLoc, nRadius + 50 )
				then
					return BOT_ACTION_DESIRE_HIGH, nAoeLoc, 'Q-Aoe:'..( #nInRangeEnemyList )
				end
			end
		end
	end

	-- Going on the current proper target.
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 32 )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
		then
			local nTargetLocation = J.GetCastLocation( bot, botTarget, nCastRange, nRadius )
			if nTargetLocation == nil then nTargetLocation = botTarget:GetLocation() end
			return BOT_ACTION_DESIRE_HIGH, nTargetLocation, 'Q-Attack:'..J.Chat.GetNormName( botTarget )
		end
	end

	-- Retreating: root whoever is chasing us.
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and bot:WasRecentlyDamagedByHero( npcEnemy, 3.0 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'Q-Retreat:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end

	-- Team fight fallback: root the first catchable enemy hero.
	if J.IsInTeamFight( bot, 1200 )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'Q-Fight:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


-- bex_eldritch_grasp: friendly unit target that drags the enemies around it towards it.
function X.ConsiderW()

	if abilityW == nil
		or abilityW:IsNull()
		or not abilityW:IsFullyCastable()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nCastRange = abilityW:GetCastRange() + aetherRange
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 700 end

	local nManaCost = abilityW:GetManaCost()
	if bot:GetMana() < nManaCost
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nGatherRadius = abilityW:GetSpecialValueInt( 'tentacle_range' )
	if nGatherRadius == nil or nGatherRadius <= 0 then nGatherRadius = 500 end

	local bInFight = J.IsInTeamFight( bot, 1200 ) or J.IsGoingOnSomeone( bot )
	if not bInFight
	then
		return BOT_ACTION_DESIRE_NONE
	end

	-- 1) Best on self: the enemies are already clustered around Bex.
	local nEnemyNearBot = J.GetEnemiesNearLoc( bot:GetLocation(), nGatherRadius )
	if nEnemyNearBot == nil then nEnemyNearBot = {} end
	if #nEnemyNearBot >= 2
	then
		return BOT_ACTION_DESIRE_HIGH, bot, 'W-Self:'..( #nEnemyNearBot )
	end

	-- 2) Best on a nearby ally hero the enemies are clustered around.
	local hBestAlly = nil
	local nBestAllyEnemyCount = 0
	if hAllyList ~= nil
	then
		for _, allyHero in pairs( hAllyList )
		do
			if allyHero ~= bot
				and J.IsValidHero( allyHero )
				and not J.IsSuspiciousIllusion( allyHero )
				and not J.IsRetreating( allyHero )
				and J.IsInRange( bot, allyHero, nCastRange )
			then
				local nEnemyNearAlly = J.GetEnemiesNearLoc( allyHero:GetLocation(), nGatherRadius )
				if nEnemyNearAlly ~= nil
					and #nEnemyNearAlly > nBestAllyEnemyCount
					and ( J.IsGoingOnSomeone( allyHero ) or J.IsInTeamFight( allyHero, 1200 ) )
				then
					hBestAlly = allyHero
					nBestAllyEnemyCount = #nEnemyNearAlly
				end
			end
		end
	end

	if hBestAlly ~= nil and nBestAllyEnemyCount >= 2
	then
		return BOT_ACTION_DESIRE_HIGH, hBestAlly, 'W-Ally:'..J.Chat.GetNormName( hBestAlly )
	end

	-- 3) Low priority: a single enemy close to us is still worth the pull + damage.
	if #nEnemyNearBot >= 1
		and bot:WasRecentlyDamagedByAnyHero( 2.0 )
	then
		return BOT_ACTION_DESIRE_MODERATE, bot, 'W-SelfLow:'..( #nEnemyNearBot )
	end

	if hBestAlly ~= nil and nBestAllyEnemyCount >= 1
	then
		return BOT_ACTION_DESIRE_MODERATE, hBestAlly, 'W-AllyLow:'..J.Chat.GetNormName( hBestAlly )
	end

	return BOT_ACTION_DESIRE_NONE

end


-- bex_tendril: Aghanim's Scepter long range catch.
function X.ConsiderTendril()

	if abilityTendril == nil
		or abilityTendril:IsNull()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	if not bot:HasScepter()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	if not abilityTendril:IsFullyCastable()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nManaCost = abilityTendril:GetManaCost()
	if bot:GetMana() < nManaCost
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nCastRange = abilityTendril:GetCastRange() + aetherRange
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 900 end

	local nInRangeEnemyList = J.GetNearbyHeroes( bot, nCastRange, true, BOT_MODE_NONE )
	if nInRangeEnemyList == nil
	then
		return BOT_ACTION_DESIRE_NONE
	end

	-- Prefer the current target, otherwise the first catchable enemy hero in range.
	if J.IsValidHero( botTarget )
		and J.IsInRange( bot, botTarget, nCastRange )
		and J.CanCastOnNonMagicImmune( botTarget )
		and J.CanCastOnTargetAdvanced( botTarget )
	then
		return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'Tendril-Target:'..J.Chat.GetNormName( botTarget )
	end

	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
		then
			return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'Tendril:'..J.Chat.GetNormName( npcEnemy )
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


return X
-- dota2jmz@163.com QQ:2462331592..
