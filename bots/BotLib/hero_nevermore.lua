----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------
local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
                        {--pos1, pos3
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {--pos2
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {10, 0},
                            ['t10'] = {0, 10},
                        },
                        {--pos4, pos5
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {0, 10},
                        },
}

local tAllAbilityBuildList = {
						{1, 5, 1, 4, 1, 6, 1, 4, 4, 4, 6, 5, 5, 5, 6}, -- Core (pos1/2/3): max Shadowraze -> Feast of Souls, value Presence at lvl 2
						{1, 5, 1, 5, 1, 6, 1, 5, 5, 4, 6, 4, 4, 4, 6}, -- Support (pos4/5): max Shadowraze -> Presence of the Dark Lord utility
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_1" or sRole == "pos_3" then
    nAbilityBuildList = tAllAbilityBuildList[1]
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1])
elseif sRole == "pos_2" then
    nAbilityBuildList = tAllAbilityBuildList[1]
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2])
else
    nAbilityBuildList = tAllAbilityBuildList[2]
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[3])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_magic_wand",
	"item_falcon_blade",
	"item_power_treads",
	"item_dragon_lance",
	"item_black_king_bar",--
	"item_lesser_crit",
	"item_hurricane_pike",--
	"item_greater_crit",--
	"item_butterfly",--
	"item_satanic",--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_travel_boots_2",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_bottle",
	"item_magic_wand",
	"item_power_treads",
	"item_dragon_lance",
	"item_black_king_bar",--
	"item_orchid",
	"item_hurricane_pike",--
	"item_bloodthorn",--
	"item_greater_crit",--
	"item_satanic",--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_travel_boots_2",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_clarity",

	"item_magic_wand",
	"item_null_talisman",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_guardian_greaves",--
	"item_force_staff",
	"item_cyclone",
	"item_octarine_core",--
	"item_hurricane_pike",--
	"item_sheepstick",--
	"item_aghanims_shard",
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_clarity",

	"item_magic_wand",
	"item_null_talisman",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_pipe",--
	"item_force_staff",
	"item_cyclone",
	"item_boots_of_bearing",--
	"item_octarine_core",--
	"item_hurricane_pike",--
	"item_aghanims_shard",
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_black_king_bar", "item_magic_wand",
	"item_hurricane_pike", "item_falcon_blade",
	"item_hurricane_pike", "item_bottle",
	"item_travel_boots", "item_power_treads",
	"item_travel_boots_2", "item_power_treads",
	"item_guardian_greaves", "item_null_talisman",
	"item_pipe", "item_null_talisman",
	"item_octarine_core", "item_magic_wand",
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

npc_dota_hero_nevermore

"Ability1"		"nevermore_shadowraze1"
"Ability2"		"nevermore_shadowraze2"
"Ability3"		"nevermore_shadowraze3"
"Ability4"		"nevermore_frenzy"
"Ability5"		"nevermore_dark_lord"
"Ability6"		"nevermore_requiem"
"Innate"		"nevermore_necromastery"
-- sTalentList[1]: special_bonus_unique_nevermore_7 (+30 Shadowraze stack damage, linked into stack_bonus_damage)
-- sTalentList[4]: special_bonus_unique_nevermore_frenzy_heal_per_soul

modifier_nevermore_shadowraze_debuff
modifier_nevermore_shadowraze_counter
modifier_nevermore_presence_aura
modifier_nevermore_presence
modifier_nevermore_requiem_invis_break
modifier_nevermore_requiem_thinker
modifier_nevermore_requiem_aura
modifier_nevermore_requiem
modifier_nevermore_necromastery

--]]

local abilityZ = bot:GetAbilityByName( sAbilityList[1] )
local abilityX = bot:GetAbilityByName( sAbilityList[2] )
local abilityC = bot:GetAbilityByName( sAbilityList[3] )
local FeastOfSouls = bot:GetAbilityByName('nevermore_frenzy')
local abilityR = bot:GetAbilityByName( sAbilityList[6] )

local castZDesire
local castXDesire
local castCDesire
local FeastOfSoulsDesire
local castRDesire

local nKeepMana, nMP, nHP, nLV, nInRangeEnemy, botTarget

local function GetSoulCount()
	local nModIdx = bot:GetModifierByName( 'modifier_nevermore_necromastery' )
	if nModIdx ~= nil and nModIdx >= 0
	then
		return bot:GetModifierStackCount( nModIdx ) or 0
	end
	return 0
end

function X.SkillsComplement()
	abilityZ = bot:GetAbilityByName( sAbilityList[1] )
	abilityX = bot:GetAbilityByName( sAbilityList[2] )
	abilityC = bot:GetAbilityByName( sAbilityList[3] )
	FeastOfSouls = bot:GetAbilityByName('nevermore_frenzy')
	abilityR = bot:GetAbilityByName( sAbilityList[6] )

	if bot.invisUltCombo then return end

	J.ConsiderTarget()
	if J.CanNotUseAbility( bot ) then return end

	nKeepMana = 340
	nLV = bot:GetLevel()
	nMP = bot:GetMana() / bot:GetMaxMana()
	nHP = bot:GetHealth() / bot:GetMaxHealth()
	nInRangeEnemy = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
	botTarget = J.GetProperTarget(bot)

	castRDesire = X.ConsiderR()
	if castRDesire > 0
	then

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbility ( abilityR )
		return

	end

	-- invis ult can be a good combo, dont use other spells yet.
	if J.CanCastAbility(abilityR)
	and J.Utils.IsTruelyInvisible(bot)
	then return end

	-- this one is more important
	castXDesire = X.Consider( abilityX, 450 )
	if castXDesire > 0
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbility( abilityX )
		return
	end

	castCDesire = X.Consider( abilityC, 700 )
	if castCDesire > 0
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbility( abilityC )
		return
	end

	castZDesire = X.Consider( abilityZ, 200 )
	if castZDesire > 0
	then

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbility( abilityZ )
		return

	end
	
	FeastOfSoulsDesire = X.ConsiderFeastOfSouls()
	if FeastOfSoulsDesire > 0
	then
		J.SetQueuePtToINT(bot, false)
		bot:ActionQueue_UseAbility(FeastOfSouls)
		return
	end
end

function X.ConsiderR()
	-- the ult can be used for dealing with dmg or retreating like when hp is low.
	if not J.CanCastAbility(abilityR)
	then
		return 0
	end

	-- less souls = no fear
	local nSoulCount = GetSoulCount()
	-- if less souls and have sufficient hp, dont use ult yet. may collect more souls or use ult for retreating.
	if nSoulCount < 10 and nHP > 0.5 then return 0 end

	local nEnemysHerosInLong	 = J.GetEnemyList( bot, 1200 )
	local nEnemysHerosInSkillRange = J.GetEnemyList( bot, 750 )
	local nEnemysHerosNearby	 = J.GetEnemyList( bot, 350 )

	for _, enemy in pairs( nEnemysHerosNearby )
	do
		local cycloneTime = math.max(
			J.GetModifierTime( enemy, "modifier_eul_cyclone" ),
			J.GetModifierTime( enemy, "modifier_brewmaster_storm_cyclone" )
		)
		if J.IsValidHero( enemy )
		and ((cycloneTime > 0 and cycloneTime <= 1.66)
			or J.Utils.IsTruelyInvisible(bot))
		and enemy:GetHealth() > 700
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Defensive retreat fear when enemies close in
	if J.IsRetreating( bot )
		and nSoulCount >= 10
		and not J.Utils.IsTruelyInvisible( bot )
	then
		local nCloseThreat = 0
		local nMidThreat = 0
		for _, enemy in pairs( nEnemysHerosInSkillRange )
		do
			if J.IsValidHero( enemy )
				and not J.IsSuspiciousIllusion( enemy )
				and J.CanCastOnNonMagicImmune( enemy )
				and not J.IsDisabled( enemy )
			then
				local nDist = GetUnitToUnitDistance( bot, enemy )
				if nDist <= 450 then
					nCloseThreat = nCloseThreat + 1
				end
				if nDist <= 600 then
					nMidThreat = nMidThreat + 1
				end
			end
		end
		if ( nCloseThreat >= 1 and nHP < 0.45 and bot:WasRecentlyDamagedByAnyHero( 2.0 ) )
			or ( nMidThreat >= 2 and nHP < 0.65 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Ally-peel fear when an enemy dives a low-HP ally nearby
	if nSoulCount >= 10
		and not J.Utils.IsTruelyInvisible( bot )
		and #nEnemysHerosInSkillRange >= 1
	then
		local nAllies = J.GetNearbyHeroes( bot, 600, false, BOT_MODE_NONE )
		for _, ally in pairs( nAllies )
		do
			if ally ~= bot
				and J.IsValidHero( ally )
				and not ally:IsIllusion()
				and J.GetHP( ally ) < 0.45
				and ( J.IsRetreating( ally ) or ally:WasRecentlyDamagedByAnyHero( 2.0 ) )
			then
				for _, enemy in pairs( nEnemysHerosInSkillRange )
				do
					if J.IsValidHero( enemy )
						and not J.IsSuspiciousIllusion( enemy )
						and J.CanCastOnNonMagicImmune( enemy )
						and not J.IsDisabled( enemy )
						and GetUnitToUnitDistance( bot, enemy ) <= 600
						and GetUnitToUnitDistance( ally, enemy ) <= 500
					then
						return BOT_ACTION_DESIRE_HIGH
					end
				end
			end
		end
	end

	if J.IsInTeamFight( bot, 1000 ) or J.IsGoingOnSomeone( bot )
	then
		if #nEnemysHerosInSkillRange >= 3
			or ( #nEnemysHerosNearby >= 1 and #nEnemysHerosInSkillRange >= 2 )
			or ( #nEnemysHerosInLong >= 3 and #nEnemysHerosInSkillRange >= 2 )
			or ( #nEnemysHerosInLong >= 4 and #nEnemysHerosNearby >= 1 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		local nAoe = bot:FindAoELocation( true, true, bot:GetLocation(), 100, 800, 1.67, 0 )
		if nAoe.count >= 3
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		local npcTarget = J.GetProperTarget( bot )
		if J.IsValidHero( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and not J.IsDisabled( npcTarget )
			and GetUnitToUnitDistance( npcTarget, bot ) <= 400
			and npcTarget:GetHealth() > 700
		then
			return BOT_ACTION_DESIRE_HIGH
		end

	end

	return 0
end


function X.Consider( nAbility, nDistance )

	if not J.CanCastAbility(nAbility) then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius	 = 248
	local nCastLocation = J.GetFaceTowardDistanceLocation( bot, nDistance )
	local nCastPoint = nAbility:GetCastPoint()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nSkillLV	 = nAbility:GetLevel()
	local nSoulCount = GetSoulCount()
	local nDamage	 = nAbility:GetSpecialValueInt( 'shadowraze_damage' ) + nAbility:GetSpecialValueInt( 'damage_per_soul' ) * nSoulCount
	local nBonus	 = nAbility:GetSpecialValueInt( 'stack_bonus_damage' )
	local keyWord	 = "ranged"
	local nEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
	local npcTarget = J.GetProperTarget( bot )

	if J.IsValidHero( npcTarget )
		and J.CanCastOnNonMagicImmune( npcTarget )
		and X.IsUnitNearLoc( npcTarget, nCastLocation, nRadius - 20, nCastPoint )
		and ( not ( bot:GetMana() <= nKeepMana * ( 1 - nSkillLV/4 ) )
				or X.IsUnitCanBeKill( npcTarget, nDamage, nBonus, nCastPoint )
				or npcTarget:HasModifier("modifier_nevermore_requiem_fear") )
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	for _, enemy in pairs( nEnemyHeroes )
	do
		if J.IsValidHero( enemy )
			and J.CanCastOnNonMagicImmune( enemy )
			and X.IsUnitNearLoc( enemy, nCastLocation, nRadius - 30, nCastPoint )
			and ( not ( bot:GetMana() <= nKeepMana * ( 1 - nSkillLV/4 ) )
			or X.IsUnitCanBeKill( enemy, nDamage, nBonus, nCastPoint )
			or enemy:HasModifier("modifier_nevermore_requiem_fear") )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Laning phase: Core secures single ranged/siege/flagbearer CS; pos 4/5 yields when an allied core is within 1200
	if J.IsLaning( bot )
	then
		local bCore = J.IsCore( bot )
		if bCore or not J.IsThereNonSelfCoreNearby( 1200 )
		then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( 1000, true )
			local keyCount = 0
			local nKillCount = 0
			for _, creep in pairs( nLaneCreeps )
			do
				if J.IsValid( creep )
					and not creep:HasModifier( "modifier_fountain_glyph" )
					and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
					and X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nKillCount = nKillCount + 1
					if J.IsKeyWordUnit( keyWord, creep )
						or J.IsKeyWordUnit( "siege", creep )
						or J.IsKeyWordUnit( "flagbearer", creep )
					then
						keyCount = keyCount + 1
					end
				end
			end
			if keyCount >= 1 and ( ( bCore and nMP > 0.25 ) or nMP > 0.40 )
			then
				return BOT_ACTION_DESIRE_HIGH
			end
			if nKillCount >= 2 and ( ( bCore and nMP > 0.25 ) or nMP > 0.45 )
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
		return 0
	end

	-- Desire-authorized farming: trust Desire layer so pos 1-5 clear neutral camps and lane waves freely
	if J.IsFarming( bot )
		and nMP > 0.25
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( 1000 )
		local nNeutralHurt = 0
		local nNeutralKill = 0
		for _, creep in pairs( nNeutralCreeps )
		do
			if J.IsValid( creep )
				and not creep:IsMagicImmune()
				and ( creep:GetMagicResist() < 0.7 or nMP > 0.6 )
				and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
			then
				nNeutralHurt = nNeutralHurt + 1
				if X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nNeutralKill = nNeutralKill + 1
				end
			end
		end
		if nNeutralHurt >= 2 or nNeutralKill >= 1 or ( nNeutralHurt >= 1 and nMP > 0.35 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		local nFarmLaneCreeps = bot:GetNearbyLaneCreeps( 1000, true )
		local nLaneHurt = 0
		local nLaneKill = 0
		for _, creep in pairs( nFarmLaneCreeps )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
			then
				nLaneHurt = nLaneHurt + 1
				if X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nLaneKill = nLaneKill + 1
				end
			end
		end
		if nLaneKill >= 1 or nLaneHurt >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if not J.IsRetreating( bot )
	then
		local nEnemysCreeps = bot:GetNearbyCreeps( 1200, true )
		local tableLaneCreeps = bot:GetNearbyLaneCreeps( nDistance + nRadius * 1.5, true )
		local nCanHurtCount = 0
		local nCanKillCount = 0
		for _, creep in pairs( nEnemysCreeps )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and ( creep:GetMagicResist() < 0.4 or nMP > 0.9 )
				and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
			then
				nCanHurtCount = nCanHurtCount + 1
				if X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nCanKillCount = nCanKillCount + 1
				end
			end
		end

		if nEnemyHeroes[1] == nil
		then
			if ( nCanHurtCount >= 4 and nMP > 0.45 )
				or ( nCanHurtCount >= 3 and nMP > 0.55 )
				or ( nCanKillCount >= 2 and nCanHurtCount == #tableLaneCreeps )
				or ( nCanHurtCount >= 2 and nMP > 0.7 and #nEnemysCreeps == 2 )
				or ( nCanHurtCount >= 2 and nLV > 24 and #nEnemysCreeps == 2 and J.IsAllowedToSpam( bot, 180 ) )
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end

		if nCanKillCount >= 2 and ( nCanHurtCount == #tableLaneCreeps or nMP > 0.65 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		if nCanKillCount >= 3
		then
			--可击杀3小兵
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return 0
end

function X.ConsiderFeastOfSouls()
	if not J.CanCastAbility(FeastOfSouls)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nAttackRange = bot:GetAttackRange()
	local nManaAfter = J.GetManaAfter(FeastOfSouls:GetManaCost())

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, nAttackRange)
        and not J.IsChasingTarget(bot, botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    if J.IsFarming(bot)
	and nManaAfter > 0.3
    then
        if J.IsAttacking(bot)
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(1000)
            if nNeutralCreeps ~= nil
            and (#nNeutralCreeps >= 3
                or (#nNeutralCreeps >= 2 and J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep()))
            then
				return BOT_ACTION_DESIRE_HIGH
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1000, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
            then
				return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsPushing(bot) or J.IsDefending(bot)
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1000, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
		and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
		and nManaAfter > 0.3
        then
			return BOT_ACTION_DESIRE_HIGH
        end

		if J.IsValidBuilding(botTarget)
		and J.CanBeAttacked(botTarget)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
    end

	if J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)
	then
		if (J.IsRoshan(botTarget) or J.IsTormentor(botTarget))
        and J.IsInRange(bot, botTarget, nAttackRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.IsUnitNearLoc( nUnit, vLoc, nRange, nDely )

	if GetUnitToLocationDistance( nUnit, vLoc ) > 250
	then
		return false
	end

	local nMoveSta = nUnit:GetMovementDirectionStability()
	if nMoveSta < 0.98 then nRange = nRange - 14 end
	if nMoveSta < 0.91 then nRange = nRange - 26 end
	if nMoveSta < 0.81 then nRange = nRange - 30 end

	local fLoc = J.GetCorrectLoc( nUnit, nDely )
	if J.GetLocationToLocationDistance( fLoc, vLoc ) < nRange
	then
		return true
	end

	return false

end


function X.IsUnitCanBeKill( nUnit, nDamage, nBonus, nCastPoint )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nStack = J.GetModifierCount( nUnit, "modifier_nevermore_shadowraze_debuff" )

	local nRealDamage = nDamage + nStack * nBonus

	return J.WillKillTarget( nUnit, nRealDamage, nDamageType, nCastPoint )

end


return X
-- dota2jmz@163.com QQ:2462331592..
