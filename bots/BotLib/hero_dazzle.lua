local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

if not J.Utils.GameStates.dazzleNothl then J.Utils.GameStates.dazzleNothl = {[bot:GetPlayerID()] = {body = bot}} end
if not J.Utils.GameStates.dazzleNothl[bot:GetPlayerID()] then J.Utils.GameStates.dazzleNothl[bot:GetPlayerID()] = {body = bot} end

local tTalentTreeList = {
    {--pos1,2,3 (core: +15% Slow, +50 Poison Touch DPS, -15s Nothl Projection CD, Undispellable Poison Touch)
        ['t25'] = {0, 10},
        ['t20'] = {10, 0},
        ['t15'] = {0, 10},
        ['t10'] = {0, 10},
    },
    {--pos4,5 (support: +100 Shadow Wave Cast Range, Shadow Wave Heal/Dmg, -4s Grave CD, +1s Grave Duration)
        ['t25'] = {10, 0},
        ['t20'] = {0, 10},
        ['t15'] = {10, 0},
        ['t10'] = {10, 0},
    }
}

local tAllAbilityBuildList = {
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--core (pos1/2/3: max Poison Touch + Shadow Wave)
						{1,3,1,2,2,6,2,3,2,3,6,3,1,1,6},--support (pos4/5: early Shallow Grave scaling)
}

local nAbilityBuildList = (sRole == 'pos_4' or sRole == 'pos_5') and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2])
if sRole == 'pos_1' or sRole == 'pos_2' or sRole == 'pos_3' then
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_null_talisman",
    "item_magic_wand",
    "item_arcane_boots",
    "item_force_staff",
    "item_orchid",
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_black_king_bar",--
    "item_hurricane_pike",--
    "item_bloodthorn",--
    "item_ultimate_scepter_2",
    "item_travel_boots",
    "item_sheepstick",--
    "item_wind_waker",--
    "item_travel_boots_2",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_bottle",
    "item_null_talisman",
    "item_magic_wand",
    "item_arcane_boots",
    "item_orchid",
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_black_king_bar",--
    "item_octarine_core",--
    "item_force_staff",
    "item_bloodthorn",--
    "item_ultimate_scepter_2",
    "item_travel_boots",
    "item_hurricane_pike",--
    "item_wind_waker",--
    "item_travel_boots_2",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_holy_locket",--
    "item_glimmer_cape",--
    "item_aghanims_shard",
    "item_blink",--
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_holy_locket",--
    "item_glimmer_cape",--
    "item_aghanims_shard",
    "item_guardian_greaves",--
    "item_aeon_disk",--
    "item_pipe",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_ultimate_scepter",
    "item_magic_wand",
    "item_black_king_bar",
    "item_null_talisman",
    "item_octarine_core",
    "item_bottle",
    "item_travel_boots",
    "item_arcane_boots",
    "item_glimmer_cape",
    "item_blood_grenade",
    "item_guardian_greaves",
    "item_blood_grenade",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_priest' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

	-- print("dazzle minion")
	-- J.Utils.PrintTable(hMinionUnit)
end

--[[

npc_dota_hero_dazzle

"Ability1"		"dazzle_poison_touch"
"Ability2"		"dazzle_shallow_grave"
"Ability3"		"dazzle_shadow_wave"
"Ability4"		"generic_hidden"
"Ability5"		"dazzle_good_juju"
"Ability6"		"dazzle_bad_juju"
"Ability10"		"special_bonus_attack_damage_50"
"Ability11"		"special_bonus_mp_regen_175"
"Ability12"		"special_bonus_unique_dazzle_2"
"Ability13"		"special_bonus_attack_speed_60"
"Ability14"		"special_bonus_unique_dazzle_5"
"Ability15"		"special_bonus_unique_dazzle_3"
"Ability16"		"special_bonus_unique_dazzle_1"
"Ability17"		"special_bonus_unique_dazzle_4"

modifier_dazzle_poison_touch
modifier_dazzle_shallow_grave
modifier_dazzle_weave_armor
modifier_dazzle_bad_juju
modifier_dazzle_bad_juju_armor

--]]

local abilityQ = sAbilityList[1] and bot:GetAbilityByName( sAbilityList[1] ) or nil
local abilityW = sAbilityList[2] and bot:GetAbilityByName( sAbilityList[2] ) or nil
local abilityE = sAbilityList[3] and bot:GetAbilityByName( sAbilityList[3] ) or nil
local abilityF = sAbilityList[5] and bot:GetAbilityByName( sAbilityList[5] ) or nil
local abilityR = sAbilityList[6] and bot:GetAbilityByName( sAbilityList[6] ) or nil
local NothlProjection = bot:GetAbilityByName("dazzle_nothl_projection")
local NothlProjectionEnd = bot:GetAbilityByName("dazzle_nothl_projection_end")
local ThroughTheRealm = bot:GetAbilityByName("dazzle_through_the_realm")

local talent3 = sTalentList[3] and bot:GetAbilityByName( sTalentList[3] ) or nil
local talent4 = sTalentList[4] and bot:GetAbilityByName( sTalentList[4] ) or nil
local talent6 = sTalentList[6] and bot:GetAbilityByName( sTalentList[6] ) or nil

local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castETarget
local castFDesire, castFTarget
local castRDesire, castRTarget
local NothlProjectionDesire, NothlProjectionLocation, NothlProjectionEndDesire, ThroughTheRealmDesire

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0
local talent4Damage = 0


function X.SkillsComplement()

	talent3 = sTalentList[3] and bot:GetAbilityByName( sTalentList[3] ) or nil
	talent4 = sTalentList[4] and bot:GetAbilityByName( sTalentList[4] ) or nil
	talent4Damage = (talent4 ~= nil and not talent4:IsNull() and talent4:IsTrained()) and talent4:GetSpecialValueInt('value') or 0
	talent6 = sTalentList[6] and bot:GetAbilityByName( sTalentList[6] ) or nil

	local isPhysicalBody = bot:HasModifier('modifier_dazzle_nothl_projection_physical_body_debuff')
	if isPhysicalBody then J.Utils.GameStates.dazzleNothl[bot:GetPlayerID()].body = bot end
	if J.CanNotUseAbility( bot ) or bot:IsInvisible() or isPhysicalBody then return end

	-- Re-fetch ability handles each tick
	abilityQ = sAbilityList[1] and bot:GetAbilityByName( sAbilityList[1] ) or nil
	abilityW = sAbilityList[2] and bot:GetAbilityByName( sAbilityList[2] ) or nil
	abilityE = sAbilityList[3] and bot:GetAbilityByName( sAbilityList[3] ) or nil
	abilityF = sAbilityList[5] and bot:GetAbilityByName( sAbilityList[5] ) or nil
	abilityR = sAbilityList[6] and bot:GetAbilityByName( sAbilityList[6] ) or nil
	NothlProjection = bot:GetAbilityByName("dazzle_nothl_projection")
	NothlProjectionEnd = bot:GetAbilityByName("dazzle_nothl_projection_end")
	ThroughTheRealm = bot:GetAbilityByName("dazzle_through_the_realm")

	-- Cache per-tick variables
	nKeepMana = 400
	aetherRange = 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana() / bot:GetMaxMana()
	nHP = bot:GetHealth() / bot:GetMaxHealth()
	botTarget = J.GetProperTarget( bot )
	hEnemyList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1600 )


	local aether = J.IsItemAvailable( "item_aether_lens" )
	if aether ~= nil then aetherRange = 200 end

	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return
	end

	NothlProjectionDesire, NothlProjectionLocation = X.ConsiderNothlProjection()
	if NothlProjectionDesire > 0 then
		J.SetReportMotive( bDebugMode, sMotive )
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnLocation( NothlProjection, NothlProjectionLocation )
		return
	end

	ThroughTheRealmDesire = X.ConsiderThroughTheRealm()
	if ThroughTheRealmDesire > 0 then
		bot:ActionQueue_UseAbility( ThroughTheRealm )
		return
	end

	NothlProjectionEndDesire = X.ConsiderNothlProjectionEnd()
	if NothlProjectionEndDesire > 0 then
		bot:ActionQueue_UseAbility( NothlProjectionEnd )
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


	castEDesire, castETarget, sMotive = X.ConsiderE()
	if ( castEDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityE, castETarget )
		return
	end

	-- castRDesire, castRTarget, sMotive = X.ConsiderR()
	-- if ( castRDesire > 0 )
	-- then
	-- 	J.SetReportMotive( bDebugMode, sMotive )

	-- 	-- J.SetQueuePtToINT( bot, true )
	-- 	J.SetQueuePtToINT( bot, true )

	-- 	bot:ActionQueue_UseAbility( abilityR )
	-- 	return
	-- end
end

function X.ConsiderNothlProjection()
    if not J.CanCastAbility(NothlProjection) or bot:HasModifier('modifier_dazzle_nothl_projection_soul_debuff')
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

	local hCloseEnemyList = J.GetNearbyHeroes(bot, 400, true, BOT_MODE_NONE )
	if #hCloseEnemyList >= 1 then
        return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = NothlProjection:GetCastRange()

	if J.IsGoingOnSomeone(bot) then
		if J.IsValidHero(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.CanBeAttacked(botTarget)
		and J.GetHP(botTarget) < 0.7
		and not J.IsChasingTarget(bot, botTarget)
		and not J.CannotBeKilled(bot, botTarget)
		then
			local nAllyHeroes = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
			local nEnemyHeroes = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)
			local nEnemyTowers = bot:GetNearbyTowers(900, true)
			if #nAllyHeroes >= #nEnemyHeroes
			and not (#nAllyHeroes >= #nEnemyHeroes + 2)
			and #nEnemyTowers == 0
			then
				if #nEnemyHeroes <= 1 then
					local nDamage = bot:GetEstimatedDamageToTarget(true, botTarget, 5.0, DAMAGE_TYPE_ALL)
					if (botTarget:GetActualIncomingDamage(nDamage, DAMAGE_TYPE_ALL) / math.max(1, botTarget:GetHealth())) >= 0.4 then
						return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
					end
				else
					return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
				end
			end
		end
	end

	--进攻
	if J.IsInTeamFight(bot, 1200)
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
			and J.CanCastOnTargetAdvanced( botTarget )
			and J.GetHP(botTarget) < 0.7
			and J.GetHP(bot) > 0.5
		then
			-- J.Utils.PrintAllAbilities(bot)
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation() + RandomVector(100)
		end
	end
	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderNothlProjectionEnd()
    if not J.CanCastAbility(NothlProjectionEnd)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end
	if #hEnemyList <= 0 then
		return BOT_ACTION_DESIRE_HIGH
	end
	local _bot = J.Utils.GameStates.dazzleNothl[bot:GetPlayerID()].body
	if J.IsValid(_bot) then
		if J.IsRetreating( _bot )
		and J.GetHP(_bot) < 0.6
		and #hEnemyList >= 1
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end
	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderThroughTheRealm()
	if not J.CanCastAbility(ThroughTheRealm) then
		return BOT_ACTION_DESIRE_NONE
	end
	local _bot = J.Utils.GameStates.dazzleNothl[bot:GetPlayerID()] and J.Utils.GameStates.dazzleNothl[bot:GetPlayerID()].body
	if J.IsValid(_bot) and not _bot:IsRooted() and J.GetHP(_bot) < 0.35 and J.IsRetreating(_bot) and #hEnemyList >= 1 then
		return BOT_ACTION_DESIRE_HIGH
	end
	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderR()
	if abilityR == nil or not J.CanCastAbility(abilityR) then return 0 end
	if (abilityQ == nil or not J.CanCastAbility(abilityQ))
		and (abilityW == nil or not J.CanCastAbility(abilityW))
		and (abilityE == nil or not J.CanCastAbility(abilityE))
	then
		local enemyList = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE )
		if #enemyList >= 1
		then
			return BOT_ACTION_DESIRE_HIGH, 'none', "R-refresh"
		end
	end
	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderQ()

	if abilityQ == nil or not J.CanCastAbility(abilityQ) then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = abilityQ:GetCastRange()
	local nRadius = 600
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nPerDamage = abilityQ:GetSpecialValueInt( "damage" )

	if talent3 ~= nil and not talent3:IsNull() and talent3:IsTrained() then nPerDamage = nPerDamage + talent3:GetSpecialValueInt( "value" ) end

	local nDuration = abilityQ:GetSpecialValueFloat( "duration" )

	local nDamage = nPerDamage * nDuration

	local nDamageType = DAMAGE_TYPE_PHYSICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil

	--击杀
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValid( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and J.CanKillTarget( npcEnemy, nDamage, nDamageType )
		then
			hCastTarget = npcEnemy
			sCastMotive = 'Q-击杀:'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	local bSupYieldLane = J.IsLaning(bot) and not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200)

	-- Lane creep farming: cast Q on enemy creeps when laning/pushing with 3+ creeps and enough mana
	-- (Pos 4/5 supports yield lane creeps when an allied core is nearby)
	if ( J.IsLaning(bot) or J.IsPushing(bot) )
		and not bSupYieldLane
		and nMP > 0.4
		and #hEnemyList == 0
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if #nLaneCreeps >= 3 then
			local targetCreep = nLaneCreeps[1]
			if J.IsValid( targetCreep )
				and not targetCreep:HasModifier( "modifier_fountain_glyph" )
			then
				hCastTarget = targetCreep
				sCastMotive = 'Q-farming creeps'
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end


	--团战中对血量最低的敌人使用
	if J.IsInTeamFight( bot, 1200 )
	then
		local npcWeakestEnemy = nil
		local npcWeakestEnemyHealth = 10000

		for _, npcEnemy in pairs( hEnemyList )
		do
			if J.IsValid( npcEnemy )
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
			and J.IsInRange( bot, npcWeakestEnemy, nCastRange + 100 )
		then
			hCastTarget = npcWeakestEnemy
			sCastMotive = 'Q-团战:'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	--进攻
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange + 50 )
			and J.CanCastOnTargetAdvanced( botTarget )
		then
			if nSkillLV >= 2 or nMP > 0.68 or J.GetHP( botTarget ) < 0.43 or nHP <= 0.4
			then
				hCastTarget = botTarget
				sCastMotive = 'Q-进攻:'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end


	--撤退
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and bot:WasRecentlyDamagedByHero( npcEnemy, 5.0 )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				hCastTarget = npcEnemy
				sCastMotive = 'Q-撤退时减速:'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end

	--打野 (Trust Desire layer: once J.IsFarming(bot) is active, Pos 1-5 may cast Q to clear camps)
	if J.IsFarming( bot )
		and nMP > 0.28
		and J.IsAllowedToSpam( bot, nManaCost * 0.25 )
	then
		local nCreeps = bot:GetNearbyNeutralCreeps( nCastRange + 200 )

		local targetCreep = J.GetMostHpUnit( nCreeps )

		if J.IsValid( targetCreep )
			and not J.IsRoshan( targetCreep )
			and J.CanBeAttacked( targetCreep )
			and ( #nCreeps >= 2 or targetCreep:IsAncientCreep() )
			and bot:IsFacingLocation( targetCreep:GetLocation(), 45 )
			and not J.CanKillTarget( targetCreep, bot:GetAttackDamage() * 1.88, DAMAGE_TYPE_PHYSICAL )
		then
			hCastTarget = targetCreep
			sCastMotive = 'Q-打野'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	--推线
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
		and J.IsAllowedToSpam( bot, nManaCost )
		and nSkillLV >= 3 and DotaTime() > 6 * 60
		and #hAllyList <= 2 and #hEnemyList == 0
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange + 300, true )
		local targetCreep = nLaneCreeps[3]

		if #nLaneCreeps >= 4
			and J.IsValid( targetCreep )
			and not targetCreep:HasModifier( "modifier_fountain_glyph" )
			and not J.CanKillTarget( targetCreep, bot:GetAttackDamage() * 1.88, DAMAGE_TYPE_PHYSICAL )
		then
			hCastTarget = targetCreep
			sCastMotive = 'Q-推线'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan( botTarget )
        and J.CanBeAttacked(botTarget)
        and J.IsInRange( botTarget, bot, nCastRange )
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor( botTarget )
        and J.IsInRange( botTarget, bot, nCastRange )
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end


	--常规
	if ( #hEnemyList > 0 or bot:WasRecentlyDamagedByAnyHero( 3.0 ) )
		and ( bot:GetActiveMode() ~= BOT_MODE_RETREAT or #hAllyList >= 2 )
		and #nInRangeEnemyList >= 1
		and nSkillLV >= 4
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				hCastTarget = npcEnemy
				sCastMotive = 'Q-常规:'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end



	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderW()


	if abilityW == nil or not J.CanCastAbility(abilityW) then return 0 end

	local nSkillLV = abilityW:GetLevel()
	local nCastRange = abilityW:GetCastRange() + aetherRange
	local nRadius = 600
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_PHYSICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil

	-- Preemptive grave: check if ally will die from incoming attack projectiles
	for _, npcAlly in pairs( hAllyList )
	do
		if J.IsValidHero( npcAlly )
			and J.IsInRange( bot, npcAlly, nCastRange + 200 )
			and not npcAlly:HasModifier( 'modifier_dazzle_shallow_grave' )
			and J.GetHP( npcAlly ) < 0.5
		then
			local nProjectileDamage = J.GetAttackProjectileDamageByRange( npcAlly, 1600 )
			if nProjectileDamage > 0 and nProjectileDamage >= npcAlly:GetHealth()
			then
				hCastTarget = npcAlly
				sCastMotive = "W-incoming projectile kill on:"..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end


	for _, npcAlly in pairs( hAllyList )
	do
		if J.IsValidHero( npcAlly )
			and J.IsInRange( bot, npcAlly, nCastRange + 600 )
			and not npcAlly:HasModifier( 'modifier_dazzle_shallow_grave' )
			and J.GetHP( npcAlly ) < 0.4
			and npcAlly:WasRecentlyDamagedByAnyHero( 3.5 )
		then
			local nCastDelay = X.GetCastAbilityWDelay( npcAlly, nCastRange ) * 1.1
			if X.GetEnemyFacingAllyDamage( npcAlly, 1100, nCastDelay ) > npcAlly:GetHealth()
			then
				hCastTarget = npcAlly
				sCastMotive = "W-保护可能被击杀的队友:"..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end

			if npcAlly:GetHealth() < 200
			then

				if npcAlly:HasModifier( 'modifier_sniper_assassinate' )
				then
					hCastTarget = npcAlly
					sCastMotive = "W-保护被暗杀的队友:"..J.Chat.GetNormName( hCastTarget )
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end

				if npcAlly:HasModifier( 'modifier_huskar_burning_spear_counter' )
					or npcAlly:HasModifier( 'modifier_jakiro_macropyre_burn' )
					or npcAlly:HasModifier( 'modifier_necrolyte_reapers_scythe' )
					or npcAlly:HasModifier( 'modifier_viper_viper_strike_slow' )
					or npcAlly:HasModifier( 'modifier_viper_nethertoxin' )
					or npcAlly:HasModifier( 'modifier_viper_poison_attack_slow' )
					or npcAlly:HasModifier( 'modifier_maledict' )
				then
					hCastTarget = npcAlly
					sCastMotive = "W-防止队友被Debuff击杀:"..J.Chat.GetNormName( hCastTarget )
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end

			end

			if J.GetHP( npcAlly ) < 0.13
				and J.IsInRange( bot, npcAlly, nCastRange + 200 )
				and J.GetEnemyCount( npcAlly, 600 ) >= 1
			then
				hCastTarget = npcAlly
				sCastMotive = "W-防止低血量队友被击杀:"..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end

		end
	end


	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderE()


	if abilityE == nil or not J.CanCastAbility(abilityE) then return 0 end

	local nSkillLV = abilityE:GetLevel()
	local nCastRange = abilityE:GetCastRange() + aetherRange
	local nRadius = abilityE:GetSpecialValueInt( 'damage_radius' )
	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nDamage = abilityE:GetSpecialValueInt( 'damage' ) + talent4Damage
	local nMaxHealCount = abilityE:GetSpecialValueInt( 'tooltip_max_targets_inc_dazzle' )
	local nDamageType = DAMAGE_TYPE_PHYSICAL
	local nInRangeAllyList = J.GetAlliesNearLoc( bot:GetLocation(), nCastRange + 300 )
	local hCastTarget = nil
	local sCastMotive = nil

	local nWeakestAlly = J.GetLeastHpUnit( nInRangeAllyList )


	--治疗队友
	local nNeedHealHeroCount = 0
	for _, npcAlly in pairs( hAllyList )
	do
		if npcAlly:GetMaxHealth() - npcAlly:GetHealth() > nDamage
		then
			nNeedHealHeroCount = nNeedHealHeroCount + 1
		end
	end
	if nWeakestAlly ~= nil
	then
		if J.GetHP( nWeakestAlly ) < 0.8
			and ( nNeedHealHeroCount >= nMaxHealCount - 2 or nNeedHealHeroCount >= 4 )
		then
			hCastTarget = nWeakestAlly
			sCastMotive = "E-治疗多个队友:"..J.Chat.GetNormName( hCastTarget )
			return 	BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end

		if J.GetHP( nWeakestAlly ) < 0.6
			and ( nMP > 0.9
					or nNeedHealHeroCount >= nMaxHealCount - 3
					or nNeedHealHeroCount >= 3 )
		then
			hCastTarget = nWeakestAlly
			sCastMotive = "E-治疗半血队友:"..J.Chat.GetNormName( hCastTarget )
			return 	BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end

		if J.GetHP( nWeakestAlly ) < 0.35
			or ( J.GetHP( nWeakestAlly ) < 0.5 and nNeedHealHeroCount >= 2 )
		then
			hCastTarget = nWeakestAlly
			sCastMotive = "E-紧急治疗队友:"..J.Chat.GetNormName( hCastTarget )
			return 	BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end

	end


	local bSupYieldLane = J.IsLaning(bot) and not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200)

	--治疗小兵 (Pos 4/5 supports yield lane creeps during laning when an allied core is nearby)
	if #hAllyList <= 2
		and #hEnemyList == 0
		and not bSupYieldLane
		and nSkillLV >= 3
		and J.IsAllowedToSpam( bot, 90 )
	then
		local allyCreepList = bot:GetNearbyLaneCreeps( 1400, false )
		local needHealCreepCount = 0
		for _, creep in pairs( allyCreepList )
		do
			if creep:GetMaxHealth() - creep:GetHealth() > nDamage
			then
				needHealCreepCount = needHealCreepCount + 1
			elseif creep:GetMaxHealth() - creep:GetHealth() > nDamage * 0.6
			then
				needHealCreepCount = needHealCreepCount + 0.6
			end
		end
		if needHealCreepCount >= nMaxHealCount - 1
		then
			local nWeakestCreep = J.GetLeastHpUnit( allyCreepList )
			if nWeakestCreep ~= nil
			then
				hCastTarget = nWeakestCreep
				sCastMotive = "E-治疗兵线:"..needHealCreepCount
				return 	BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end

	--打野 (Neutral camp heal-bomb farming across Pos 1-5 once Desire layer authorizes J.IsFarming)
	if J.IsFarming( bot )
		and nMP > 0.28
		and J.IsAllowedToSpam( bot, nManaCost * 0.4 )
	then
		local nEffectiveRadius = nRadius > 0 and nRadius or 185
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( math.min( 1600, nCastRange + nEffectiveRadius ) )
		if #nNeutralCreeps >= 1 then
			local nBestHits = 0
			local hBestHealTarget = nil
			local bHasAncient = false

			-- Check self-cast (Shadow Wave always heals Dazzle and damages enemies within nRadius around him)
			local nSelfHits = 0
			local bSelfAncient = false
			for _, creep in pairs( nNeutralCreeps ) do
				if J.IsValid( creep )
					and not J.IsRoshan( creep )
					and J.CanBeAttacked( creep )
					and J.IsInRange( bot, creep, nEffectiveRadius )
				then
					nSelfHits = nSelfHits + 1
					if creep:IsAncientCreep() then bSelfAncient = true end
				end
			end
			if nSelfHits > nBestHits then
				nBestHits = nSelfHits
				hBestHealTarget = bot
				bHasAncient = bSelfAncient
			end

			-- Check nearby allied units (summons/creeps/allies) in cast range next to neutral creeps
			local allyCreeps = bot:GetNearbyCreeps( math.min( 1600, nCastRange ), false )
			local allyUnits = J.CombineTwoTable( allyCreeps, nInRangeAllyList )
			for _, ally in pairs( allyUnits ) do
				if J.IsValid( ally ) and ally ~= bot and J.IsInRange( bot, ally, nCastRange ) then
					local nHits = 0
					local bAncient = false
					for _, creep in pairs( nNeutralCreeps ) do
						if J.IsValid( creep )
							and not J.IsRoshan( creep )
							and J.CanBeAttacked( creep )
							and J.IsInRange( ally, creep, nEffectiveRadius )
						then
							nHits = nHits + 1
							if creep:IsAncientCreep() then bAncient = true end
						end
					end
					if nHits > nBestHits or ( nHits == nBestHits and bAncient and not bHasAncient ) then
						nBestHits = nHits
						hBestHealTarget = ally
						bHasAncient = bAncient
					end
				end
			end

			if hBestHealTarget ~= nil and ( nBestHits >= 2 or ( bHasAncient and nBestHits >= 1 ) ) then
				return BOT_ACTION_DESIRE_HIGH, hBestHealTarget, 'E-打野'
			end
		end
	end


	--伤害敌人
	local abilityETotalDamage = 0
	for _, npcEnemy in pairs( hEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.IsInRange( bot, npcEnemy, nCastRange + 300 )
			and J.CanCastOnMagicImmune( npcEnemy )
		then
			local allyUnitCount = J.GetUnitAllyCountAroundEnemyTarget( npcEnemy, nRadius )
			if J.CanKillTarget( npcEnemy, allyUnitCount * nDamage, nDamageType )
			then
				hCastTarget = X.GetBestHealTarget( npcEnemy, nRadius, nCastRange )
				if hCastTarget ~= nil
				then
					sCastMotive = "E-击杀敌人:"..J.Chat.GetNormName( npcEnemy )
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end
			end

			--Aoe效果
			if allyUnitCount >= 1 and nSkillLV >= 3
			then
				abilityETotalDamage = abilityETotalDamage + allyUnitCount * nDamage
			end
			if abilityETotalDamage >= 800
				and nWeakestAlly ~= nil
				and J.IsInRange( bot, nWeakestAlly, nCastRange + 50 )
			then
				hCastTarget = nWeakestAlly
				sCastMotive = "E-Aoe伤害:"..abilityETotalDamage
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end


	--攻击敌人
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 200 )
			and J.CanCastOnMagicImmune( botTarget )
		then
			local allyUnitCount = J.GetUnitAllyCountAroundEnemyTarget( botTarget, nRadius )
			if allyUnitCount >= nMaxHealCount - 2
				or allyUnitCount >= 4
			then
				hCastTarget = X.GetBestHealTarget( botTarget, nRadius, nCastRange )
				if hCastTarget ~= nil
				then
					sCastMotive = "E-伤害目标:"..J.Chat.GetNormName( botTarget )
					return 	BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE


end

function X.GetBestHealTarget( npcEnemy, nRadius, nCastRange )

	local bestTarget = nil
	local maxLostHealth = -1
	nCastRange = nCastRange or (abilityE ~= nil and (abilityE:GetCastRange() + aetherRange) or 900)

	local allyCreepList = bot:GetNearbyCreeps( 1600, false )
	local allyHeroList = J.GetNearbyHeroes(bot, 1600, false, BOT_MODE_NONE )
	local allyUnit = J.CombineTwoTable( allyCreepList, allyHeroList )


	for _, unit in pairs( allyUnit )
	do
		if J.IsInRange( npcEnemy, unit, nRadius + 9 )
			and J.IsInRange( bot, unit, nCastRange )
			and unit:GetMaxHealth() - unit:GetHealth() > maxLostHealth
		then
			maxLostHealth = unit:GetMaxHealth() - unit:GetHealth()
			bestTarget = unit
		end
	end

	return bestTarget

end


function X.GetCastAbilityWDelay( npcAlly, nCastRange )

	if not J.IsInRange( bot, npcAlly, nCastRange )
	then
		local nDistance = GetUnitToUnitDistance( bot, npcAlly ) - nCastRange
		local moveDelay = nDistance/bot:GetCurrentMovementSpeed()

		return 0.4 + moveDelay + 1.3
	end

	return 0.4 + 1.1

end


function X.GetAbilityEMaxDamage( npcEnemy )

	if abilityE == nil then return 0 end
	local nRadius = (abilityE ~= nil and not abilityE:IsNull() and abilityE:GetSpecialValueInt( 'damage_radius' ) or 0)

	local allyUnitCount = J.GetUnitAllyCountAroundEnemyTarget( npcEnemy, nRadius )

	local abilityEDamge = (abilityE ~= nil and not abilityE:IsNull() and abilityE:GetSpecialValueInt( 'damage' ) or 0) + talent4Damage

	return allyUnitCount * abilityEDamge

end


function X.GetEnemyFacingAllyDamage( npcAlly, nRadius, nDelay )

	local enemyList = J.GetEnemyList( npcAlly, nRadius )
	local totalDamage = 0

	for _, npcEnemy in pairs( enemyList )
	do
		if npcEnemy:IsFacingLocation( npcAlly:GetLocation(), 15 )
			or npcEnemy:GetAttackTarget() == npcAlly
		then
			local enemyDamage = npcEnemy:GetEstimatedDamageToTarget( false, npcAlly, nDelay, DAMAGE_TYPE_ALL )
			totalDamage = totalDamage + enemyDamage
		end
	end

	return totalDamage

end


return X
-- dota2jmz@163.com QQ:2462331592..
