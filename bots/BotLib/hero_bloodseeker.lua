local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						{--pos1,2
							['t25'] = {0, 10},
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {10, 0},
						},
						{--pos3
							['t25'] = {0, 10},
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {0, 10},
						}
}

local tAllAbilityBuildList = {
						{3,2,3,1,3,6,1,1,1,3,6,2,2,2,6},--pos1,2
						{2,3,3,1,3,6,3,1,1,1,6,2,2,2,6},--pos3
						{2,3,2,1,2,6,2,1,1,1,6,3,3,3,6},--support (pos4/5: Blood Rite silence max)
}

local nAbilityBuildList = tAllAbilityBuildList[2]
if sRole == 'pos_1' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_2' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_3' then nAbilityBuildList = tAllAbilityBuildList[2] end
if sRole == 'pos_4' or sRole == 'pos_5' then nAbilityBuildList = tAllAbilityBuildList[3] end

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2])
if sRole == 'pos_1' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_2' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_3' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end

local sUtility = {"item_crimson_guard", "item_pipe"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_slippers",
	"item_circlet",
	"item_magic_wand",

	"item_wraith_band",
	"item_phase_boots",
	"item_maelstrom",
	"item_yasha",
	"item_black_king_bar",--
	"item_sange_and_yasha",--
	"item_mjollnir",--
	"item_aghanims_shard",
	"item_basher",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_butterfly",--
	"item_abyssal_blade",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_slippers",
	"item_circlet",
	"item_magic_wand",

	"item_wraith_band",
	"item_bottle",
	"item_phase_boots",
	"item_maelstrom",
	"item_yasha",
	"item_black_king_bar",--
	"item_sange_and_yasha",--
	"item_mjollnir",--
	"item_aghanims_shard",
	"item_basher",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_sheepstick",--
	"item_abyssal_blade",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_magic_wand",

	"item_wraith_band",
	"item_phase_boots",
	"item_maelstrom",
	"item_black_king_bar",--
	"item_mjollnir",--
	"item_heavens_halberd",--
	nUtility,--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_basher",
	"item_abyssal_blade",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_stick",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_urn_of_shadows",
	"item_ancient_janggo",
	"item_glimmer_cape",--
	"item_spirit_vessel",--
	"item_aghanims_shard",
	"item_boots_of_bearing",--
	"item_force_staff",--
	"item_lotus_orb",--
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
	"item_mekansm",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_solar_crest",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_maelstrom",
	"item_quelling_blade",

	"item_maelstrom",
	"item_bottle",

	"item_yasha",
	"item_wraith_band",

	"item_black_king_bar",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_bottle",

	"item_black_king_bar",
	"item_magic_wand",

	"item_sange_and_yasha",
	"item_wraith_band",

	"item_mjollnir",
	"item_wraith_band",

	"item_mjollnir",
	"item_magic_wand",

	"item_heavens_halberd",
	"item_wraith_band",

	"item_heavens_halberd",
	"item_magic_wand",

	"item_abyssal_blade",
	"item_magic_wand",

	"item_travel_boots",
	"item_phase_boots",

	"item_force_staff",
	"item_blood_grenade",

	"item_solar_crest",
	"item_blood_grenade",

	"item_solar_crest",
	"item_magic_wand",

	"item_lotus_orb",
	"item_blood_grenade",

	"item_lotus_orb",
	"item_magic_wand",

	"item_sheepstick",
	"item_blood_grenade",

	"item_sheepstick",
	"item_magic_wand",

}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_melee_carry' }, {"item_power_treads", 'item_quelling_blade'} end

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

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )

local castQDesire = 0
local castWDesire, castWLocation = 0
local castRDesire, castRTarget = 0
local botTarget

local nKeepMana, nMP, nHP, nLV, hEnemyHeroList

function X.SkillsComplement()

	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	nKeepMana = 300
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	nLV = bot:GetLevel()
	hEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )

	botTarget = J.GetProperTarget(bot)

	castRDesire, castRTarget = X.ConsiderR()
	if ( castRDesire > 0 )
	then

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbilityOnEntity( abilityR, castRTarget )
		return

	end

	castQDesire = X.ConsiderQ()
	if ( castQDesire > 0 )
	then

		bot:Action_UseAbility( abilityQ )
		return

	end

	castWDesire, castWLocation = X.ConsiderW()
	if ( castWDesire > 0 )
	then

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbilityOnLocation( abilityW, castWLocation )
		return
	end


end

function X.ConsiderQ()

	-- 7.41: Bloodrage is now a no-target self-buff (no longer unit-target)
	if not J.CanCastAbility(abilityQ) then return 0 end

	if bot:HasModifier( 'modifier_bloodseeker_bloodrage' ) then return 0 end

	local nDamage = bot:GetAttackDamage()

	--团战 (Support Bloodseeker also buffs self for spell amp before Blood Rite/Rupture when healthy)
	if J.IsInTeamFight( bot, 1200 ) or J.IsPushing( bot ) or J.IsDefending( bot )
	then
		local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
		if #tableNearbyEnemyHeroes >= 1 and ( J.IsCore( bot ) or nHP > 0.45 ) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Support skirmish spell-amp buff when allies are fighting nearby
	if not J.IsCore( bot ) and nHP > 0.50 and J.CanCastAbility( abilityW )
	then
		local tableNearbyEnemyHeroes = J.GetNearbyHeroes( bot, 1100, true, BOT_MODE_NONE )
		local tableNearbyAllyHeroes = J.GetNearbyHeroes( bot, 1000, false, BOT_MODE_NONE )
		if #tableNearbyEnemyHeroes >= 1 and #tableNearbyAllyHeroes >= 2 then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnMagicImmune( botTarget )
			and J.IsInRange( botTarget, bot, 600 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	--打野时加速
	if J.IsValid( botTarget ) and botTarget:GetTeam() == TEAM_NEUTRAL and nHP > 0.3
	then
		local tableNearbyCreeps = bot:GetNearbyCreeps( 1000, true )
		for _, ECreep in pairs( tableNearbyCreeps )
		do
			if J.IsValid( ECreep ) and not J.CanKillTarget( ECreep, nDamage, DAMAGE_TYPE_PHYSICAL )
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, bot:GetAttackRange())
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, bot:GetAttackRange())
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE

end

function X.ConsiderW()

	if not J.CanCastAbility(abilityW)  then return 0 end

	local nRadius = abilityW:GetSpecialValueInt( 'radius' )
	local nCastRange = abilityW:GetCastRange()
	local nCastPoint = abilityW:GetCastPoint()
	local nDelay = abilityW:GetSpecialValueFloat( 'delay' )
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetSpecialValueInt( 'damage' )

	local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local tableNearbyAllyHeroes = J.GetNearbyHeroes(bot, 800, false, BOT_MODE_NONE )

	for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
	do
		if J.IsValid( npcEnemy ) and J.CanCastOnNonMagicImmune( npcEnemy ) and J.CanKillTarget( npcEnemy, nDamage, DAMAGE_TYPE_PURE )
		then
			if npcEnemy:GetMovementDirectionStability() >= 0.75 then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetExtrapolatedLocation( nDelay )
			else
				return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation()
			end
		end
	end

	--对线期补兵 (Pos 4/5 supports yield lane CS when an allied core is nearby)
	if bot:GetActiveMode() == BOT_MODE_LANING and J.IsAllowedToSpam( bot, nManaCost )
		and not ( not J.IsCore( bot ) and J.IsThereNonSelfCoreNearby( 1200 ) )
	then
		local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), 1000, nRadius/2, nCastPoint, nDamage )
		if ( locationAoE.count >= 4 )
		then
			return BOT_ACTION_DESIRE_MODERATE, locationAoE.targetloc
		end
	end

	--清线/打野 (Trust Desire layer: once in J.IsFarming(bot), any role clears uncontested waves/camps)
	if J.IsFarming( bot ) and J.IsAllowedToSpam( bot, nManaCost )
	then
		local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), 1000, nRadius/2, nCastPoint, nDamage )
		if ( locationAoE.count >= 3 )
		then
			return BOT_ACTION_DESIRE_MODERATE, locationAoE.targetloc
		end
	end

	--推进带线
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) ) and J.IsAllowedToSpam( bot, nManaCost )
		and not ( J.IsInLaningPhase() and not J.IsCore( bot ) and J.IsThereNonSelfCoreNearby( 1200 ) )
		and ( tableNearbyEnemyHeroes == nil or #tableNearbyEnemyHeroes == 0 )
		and #tableNearbyAllyHeroes <= 2
	then
		local lanecreeps = bot:GetNearbyLaneCreeps( 1000, true )
		local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), 1000, nRadius/2, nCastPoint, nDamage )
		if ( locationAoE.count >= 4 and #lanecreeps >= 4 )
		then
			return BOT_ACTION_DESIRE_MODERATE, locationAoE.targetloc
		end
	end

	-- Support Blood Rite silence peel for threatened allies
	if not J.IsCore( bot ) and #tableNearbyAllyHeroes >= 2
	then
		for _, npcAlly in pairs( tableNearbyAllyHeroes )
		do
			if J.IsValidHero( npcAlly ) and npcAlly ~= bot and J.GetHP( npcAlly ) < 0.55 and npcAlly:WasRecentlyDamagedByAnyHero( 1.5 )
			then
				for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
				do
					if J.IsValidHero( npcEnemy )
						and J.CanCastOnNonMagicImmune( npcEnemy )
						and J.IsInRange( npcAlly, npcEnemy, 600 )
					then
						return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation()
					end
				end
			end
		end
	end

	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if ( J.IsValid( npcEnemy ) and bot:WasRecentlyDamagedByHero( npcEnemy, 1.0 ) and J.CanCastOnNonMagicImmune( npcEnemy ) )
			then
				return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
			end
		end
	end

	--团战
	if J.IsInTeamFight( bot, 1200 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 200, nRadius/2, nCastPoint, 0 )
		if ( locationAoE.count >= 2 )
		then
			local nInvUnit = J.GetInvUnitInLocCount( bot, nCastRange, nRadius/2, locationAoE.targetloc, false )
			if nInvUnit >= locationAoE.count then
				return BOT_ACTION_DESIRE_MODERATE, locationAoE.targetloc
			end
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange + nRadius )
		then
			local nCastLoc = J.GetDelayCastLocation( bot, botTarget, nCastRange, nRadius, nDelay + nCastPoint )
			if nCastLoc ~= nil
			then
				return BOT_ACTION_DESIRE_HIGH, nCastLoc
			end
		end
	end

    if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end

function X.ConsiderR()

	if not J.CanCastAbility(abilityR) then 	return 0 end

	local nCastRange = abilityR:GetCastRange()
	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()

	local tableNearbyEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange + 200, true, BOT_MODE_NONE )

	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if bot:WasRecentlyDamagedByHero( npcEnemy, 1.0 )
				and J.CanCastOnMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not npcEnemy:HasModifier('modifier_bloodseeker_rupture')
			then
				return BOT_ACTION_DESIRE_MODERATE, npcEnemy
			end
		end
	end

	if J.IsInTeamFight( bot, 1200 )
	then
		for _, npcEnemy in pairs( tableNearbyEnemyHeroes )
		do
			if J.CanCastOnMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and J.Role.IsCarry( npcEnemy:GetUnitName() )
				and not npcEnemy:HasModifier('modifier_bloodseeker_rupture')
				and not J.IsDisabled( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy
			end
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange + 100 )
			and not botTarget:HasModifier('modifier_bloodseeker_rupture')
			and not J.IsDisabled( botTarget )
		then
			local allies = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE )
			if J.GetHP( botTarget ) > 0.25
				and ( ( allies ~= nil and #allies >= 1 ) or J.IsChasingTarget( bot, botTarget ) )
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end


return X
-- dota2jmz@163.com QQ:2462331592..
