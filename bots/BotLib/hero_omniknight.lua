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
						{-- Core (pos 1/2/3)
                            ['t25'] = {10, 0},
                            ['t20'] = {10, 0},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {-- Support (pos 4/5)
                            ['t25'] = {0, 10},
                            ['t20'] = {0, 10},
                            ['t15'] = {10, 0},
                            ['t10'] = {0, 10},
                        }
}

local tAllAbilityBuildList = {
						{3,1,3,2,3,6,3,1,1,1,6,2,2,2,6},--pos1/2/3 core: E-max
						{3,1,1,2,1,6,1,2,2,2,6,3,3,3,6},--pos4/5 support: Q-max
}

local nAbilityBuildList = tAllAbilityBuildList[1]
if sRole == 'pos_1' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_2' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_3' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_4' then nAbilityBuildList = tAllAbilityBuildList[2] end
if sRole == 'pos_5' then nAbilityBuildList = tAllAbilityBuildList[2] end

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1])
if sRole == 'pos_1' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_2' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_3' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_4' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end
if sRole == 'pos_5' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end

local utilityItems = {"item_crimson_guard", "item_pipe", "item_heavens_halberd"}
local sCrimsonPipeHalberd = utilityItems[RandomInt(1, #utilityItems)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_gauntlets",
	"item_circlet",

	"item_magic_wand",
	"item_bracer",
	"item_phase_boots",
	"item_soul_ring",
	"item_echo_sabre",
	"item_aghanims_shard",
	"item_harpoon",--
	"item_sange_and_yasha",--
	"item_black_king_bar",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_assault",--
	"item_abyssal_blade",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_gauntlets",
	"item_circlet",

	"item_magic_wand",
	"item_bracer",
	"item_phase_boots",
	"item_soul_ring",
	"item_echo_sabre",
	"item_aghanims_shard",
	"item_harpoon",--
	"item_blink",
	"item_black_king_bar",--
	"item_overwhelming_blink",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_assault",--
	"item_greater_crit",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_gauntlets",
	"item_circlet",

	"item_magic_wand",
	"item_bracer",
	"item_phase_boots",
	"item_soul_ring",
	"item_echo_sabre",
	"item_aghanims_shard",
	"item_harpoon",--
	"item_blink",
	sCrimsonPipeHalberd,--
	"item_black_king_bar",--
	"item_overwhelming_blink",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_assault",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_4'] = {
	"item_blood_grenade",
	"item_tango",
	"item_double_branches",
	"item_magic_wand",
	"item_tranquil_boots",
	"item_solar_crest",--
	"item_glimmer_cape",--
	"item_blink",--
	"item_boots_of_bearing",--
	"item_aghanims_shard",
	"item_consecrated_wraps",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_sheepstick",--
}

sRoleItemsBuyList['pos_5'] = {
	"item_blood_grenade",
	"item_mage_outfit",
	"item_ancient_janggo",
	"item_glimmer_cape",--
	"item_pavise",
	"item_solar_crest",--
	"item_boots_of_bearing",--
	"item_aghanims_shard",
	"item_pipe",--
	"item_cyclone",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_sheepstick",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_echo_sabre",
	"item_quelling_blade",

	"item_harpoon",
	"item_quelling_blade",

	"item_harpoon",
	"item_bracer",

	"item_blink",
	"item_soul_ring",

	"item_sange_and_yasha",
	"item_soul_ring",

	"item_black_king_bar",
	"item_soul_ring",

	"item_black_king_bar",
	"item_magic_wand",

	"item_consecrated_wraps",
	"item_magic_wand",

	"item_boots_of_bearing",
	"item_null_talisman",

	"item_pipe",
	"item_null_talisman",

	"item_sheepstick",
	"item_magic_wand",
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

npc_dota_hero_omniknight

"Ability1"		"omniknight_purification"
"Ability2"		"omniknight_repel"
"Ability3"		"omniknight_degen_aura"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"omniknight_guardian_angel"
"Ability10"		"special_bonus_unique_omniknight_5"
"Ability11"		"special_bonus_movement_speed_20"
"Ability12"		"special_bonus_unique_omniknight_6"
"Ability13"		"special_bonus_attack_damage_70"
"Ability14"		"special_bonus_unique_omniknight_2"
"Ability15"		"special_bonus_mp_regen_3"
"Ability16"		"special_bonus_unique_omniknight_1"
"Ability17"		"special_bonus_unique_omniknight_3"

modifier_omniknight_pacify
modifier_omniknight_repel
modifier_omniknight_degen_aura
modifier_omniknight_degen_aura_effect


--]]

local function ResolveOmniAbilities()
	local q = bot:GetAbilityByName( 'omniknight_purification' ) or (sAbilityList[1] and bot:GetAbilityByName( sAbilityList[1] )) or nil
	local w = bot:GetAbilityByName( 'omniknight_martyr' ) or bot:GetAbilityByName( 'omniknight_repel' ) or (sAbilityList[2] and bot:GetAbilityByName( sAbilityList[2] )) or nil
	local e = bot:GetAbilityByName( 'omniknight_hammer_of_purity' ) or (sAbilityList[3] and bot:GetAbilityByName( sAbilityList[3] )) or nil
	local r = bot:GetAbilityByName( 'omniknight_guardian_angel' ) or (sAbilityList[6] and bot:GetAbilityByName( sAbilityList[6] )) or nil
	return q, w, e, r
end

local abilityQ, abilityW, abilityE, abilityR = ResolveOmniAbilities()

local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castETarget
local castRDesire, castRTarget

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0


function X.SkillsComplement()

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	-- Re-fetch ability handles each tick for safety (explicit 7.42 names + sAbilityList fallback)
	abilityQ, abilityW, abilityE, abilityR = ResolveOmniAbilities()

	-- Cache per-tick variables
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

		local rBeh = abilityR:GetBehavior()
		local isUnitHandle = castRTarget ~= nil and (type(castRTarget) == "userdata" or type(castRTarget) == "table") and castRTarget.GetLocation ~= nil
		if type(rBeh) == "number" and bit.band( rBeh, ABILITY_BEHAVIOR_POINT ) ~= 0 and castRTarget ~= nil then
			local loc = isUnitHandle and castRTarget:GetLocation() or castRTarget
			bot:ActionQueue_UseAbilityOnLocation( abilityR, loc )
		elseif type(rBeh) == "number" and bit.band( rBeh, ABILITY_BEHAVIOR_UNIT_TARGET ) ~= 0 and isUnitHandle then
			bot:ActionQueue_UseAbilityOnEntity( abilityR, castRTarget )
		else
			bot:ActionQueue_UseAbility( abilityR )
		end
		return
	end


	castQDesire, castQTarget, sMotive = X.ConsiderQ()
	if castQDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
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

	castEDesire, castETarget, sMotive = X.ConsiderE()
	if castEDesire > 0
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:Action_UseAbilityOnEntity( abilityE, castETarget )
		return
	end

end


function X.ConsiderQ()


	if not J.CanCastAbility( abilityQ ) then return 0 end

	local bCore = J.IsCore( bot )
	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = abilityQ:GetCastRange() + aetherRange
	local nRadius = abilityQ:GetSpecialValueInt( 'radius' )
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetSpecialValueInt( 'heal' )

	local nDamageType = DAMAGE_TYPE_PURE
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange + nRadius )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 + nRadius )

	local nInRangeAllyHeroList = J.GetNearbyHeroes(bot, nCastRange + 350, false, BOT_MODE_NONE )
	local nInRangeAllyCreepList = bot:GetNearbyCreeps( nCastRange + 200, false )

	local hCastTarget = nil
	local sCastMotive = nil


	--击杀低血量敌人
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValid( npcEnemy )
			and J.CanCastOnMagicImmune( npcEnemy )
			and J.CanKillTarget( npcEnemy, nDamage , nDamageType )
			and not J.IsSuspiciousIllusion( npcEnemy )
			and not npcEnemy:HasModifier( 'modifier_abaddon_borrowed_time' )
			and not npcEnemy:HasModifier( 'modifier_dazzle_shallow_grave' )
			and not npcEnemy:HasModifier( 'modifier_necrolyte_reapers_scythe' )
			and not npcEnemy:HasModifier( 'modifier_oracle_false_promise_timer' )
		then
			local bestTarget = nil
			local bestTargetHP = 9

			--优先通过治疗队友来击杀
			for _, npcAlly in pairs( nInRangeAllyHeroList )
			do
				if J.IsInRange( bot, npcAlly, nCastRange )
					and J.IsInRange( npcAlly, npcEnemy, nRadius )
					and J.GetHP( npcAlly ) < bestTargetHP
				then
					bestTarget = npcAlly
					bestTargetHP = J.GetHP( npcAlly )
				end
			end
			if bestTarget ~= nil
			then
				hCastTarget = bestTarget
				sCastMotive = 'Q-击杀1'..J.Chat.GetNormName( npcEnemy )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end

			--通过治疗小兵击杀敌人
			for _, creep in pairs( nInRangeAllyCreepList )
			do
				if J.IsInRange( creep, npcEnemy, nRadius )
					and J.GetHP( creep ) < bestTargetHP
				then
					bestTarget = creep
					bestTargetHP = J.GetHP( creep )
				end
			end
			if bestTarget ~= nil
			then
				hCastTarget = bestTarget
				sCastMotive = 'Q-击杀2'..J.Chat.GetNormName( npcEnemy )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end


	--攻击和撤退
	if J.IsGoingOnSomeone( bot )
		or J.IsRetreating( bot )
	then

		local bestTarget = nil
		local bestAoeCount = 0

		for _, npcAlly in pairs( hAllyList )
		do
			if J.IsInRange( bot, npcAlly, nCastRange )
				and npcAlly:GetMaxHealth() - npcAlly:GetHealth() > nDamage + 50
			then
				local nearbyEnemyList = J.GetNearbyHeroes(npcAlly,  nRadius, true, BOT_MODE_NONE )
				if #nearbyEnemyList > bestAoeCount
				then
					bestAoeCount = #nearbyEnemyList
					bestTarget = npcAlly
				end
			end
		end

		if bestTarget ~= nil
		then
			local nearbyEnemyList = J.GetEnemiesNearLoc( bestTarget:GetLocation(), nRadius )
			for _, npcEnemy in pairs( nearbyEnemyList )
			do
				if J.CanCastOnMagicImmune( npcEnemy )
				then
					hCastTarget = bestTarget
					sCastMotive = 'Q-AOE:'..J.Chat.GetNormName( bestTarget )
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end
			end
		end


		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nRadius )
			and J.CanCastOnMagicImmune( botTarget )
			and	bot:GetMaxHealth() - bot:GetHealth() > nDamage
		then
			hCastTarget = bot
			sCastMotive = 'Q-攻击时奶自己'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	--奶队友 (supports prioritize injured allied cores)
	local bestHealAlly = nil
	local bestHealScore = -1
	for i = 1, #GetTeamPlayers( GetTeam() )
	do
		local npcAlly = GetTeamMember( i )
		if npcAlly ~= nil
			and npcAlly:IsAlive()
			and not npcAlly:HasModifier( 'modifier_fountain_aura' )
			and not npcAlly:HasModifier( 'modifier_fountain_aura_buff' )
			and J.IsInRange( bot, npcAlly, nCastRange )
		then
			local allyHP = J.GetHP( npcAlly )
			local missingHP = npcAlly:GetMaxHealth() - npcAlly:GetHealth()
			local bAlliedCore = ( npcAlly ~= bot and J.IsCore( npcAlly ) )
			local bNeedHeal = allyHP < 0.25
				or ( allyHP < 0.42 and npcAlly:WasRecentlyDamagedByAnyHero( 3.5 ) )
				or ( allyHP < 0.55 and nMP >= 0.45 and ( J.IsDoingRoshan( bot ) or J.IsDoingTormentor( bot ) or J.IsPushing( bot ) ) )
				or ( not bCore and bAlliedCore and allyHP < 0.50 and npcAlly:WasRecentlyDamagedByAnyHero( 3.5 ) )
				or ( not bCore and bAlliedCore and allyHP < 0.60 and missingHP >= nDamage and nMP >= 0.35 )

			if bNeedHeal
			then
				local score = ( 1.0 - allyHP ) * 3.0
				if allyHP < 0.25 then score = score + 2.0 end
				if not bCore and bAlliedCore then score = score + 1.5 end
				if npcAlly:WasRecentlyDamagedByAnyHero( 3.5 ) then score = score + 0.5 end
				if score > bestHealScore
				then
					bestHealScore = score
					bestHealAlly = npcAlly
				end
			end
		end
	end
	if bestHealAlly ~= nil
	then
		hCastTarget = bestHealAlly
		sCastMotive = 'Q-奶队友:'..J.Chat.GetNormName( hCastTarget )
		return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
	end


	--对线
	local enemyLaneCreepList = bot:GetNearbyLaneCreeps( 1600, true )
	if J.IsLaning( bot )
	then
		-- Prioritize healing ally + splashing nearby enemy hero
		for _, npcAlly in pairs( nInRangeAllyHeroList )
		do
			if J.IsInRange( bot, npcAlly, nCastRange )
				and npcAlly:GetMaxHealth() - npcAlly:GetHealth() > nDamage * 1.2
			then
				local nearbyEnemyList = J.GetNearbyHeroes(npcAlly,  nRadius - 20, true, BOT_MODE_NONE )
				if J.IsValidHero( nearbyEnemyList[1] )
					and J.CanCastOnMagicImmune(  nearbyEnemyList[1]  )
				then
					hCastTarget = npcAlly
					sCastMotive = 'Q-对线治疗'..J.Chat.GetNormName( npcAlly )
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end
			end
		end

		-- Support laning sustain for injured allied core
		if not bCore and nMP >= 0.35
		then
			for _, npcAlly in pairs( nInRangeAllyHeroList )
			do
				if npcAlly ~= bot
					and J.IsValidHero( npcAlly )
					and J.IsCore( npcAlly )
					and J.IsInRange( bot, npcAlly, nCastRange )
					and not npcAlly:HasModifier( 'modifier_fountain_aura' )
					and J.GetHP( npcAlly ) < 0.65
					and npcAlly:GetMaxHealth() - npcAlly:GetHealth() >= nDamage
				then
					hCastTarget = npcAlly
					sCastMotive = 'Q-对线辅助奶核心:'..J.Chat.GetNormName( npcAlly )
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end
			end
		end

		-- Core lane CS / waveclear (pos 4/5 yield when an allied core is within 1200u)
		if ( bCore or not J.IsThereNonSelfCoreNearby( 1200 ) )
			and J.IsAllowedToSpam( bot, nManaCost * 0.5 )
			and nMP >= 0.30
			and #enemyLaneCreepList >= 1
		then
			-- Priority 1: secure ranged / siege / flagbearer creep last hit
			for _, creep in pairs( enemyLaneCreepList )
			do
				if J.IsValid( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
					and ( J.IsKeyWordUnit( 'ranged', creep )
						or J.IsKeyWordUnit( 'siege', creep )
						or J.IsKeyWordUnit( 'flagbearer', creep ) )
					and J.CanKillTarget( creep, nDamage, nDamageType )
				then
					if J.IsInRange( bot, creep, nRadius - 10 )
					then
						hCastTarget = bot
						sCastMotive = 'Q-对线补远程/攻城兵(自身)'
						return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
					end
					for _, allyCreep in pairs( nInRangeAllyCreepList )
					do
						if J.IsValid( allyCreep )
							and J.IsInRange( bot, allyCreep, nCastRange )
							and J.IsInRange( allyCreep, creep, nRadius - 10 )
						then
							hCastTarget = allyCreep
							sCastMotive = 'Q-对线补远程/攻城兵(友兵)'
							return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
						end
					end
				end
			end

			-- Priority 2: multi-creep last hit or core waveclear
			if nMP >= 0.40
			then
				local selfKillCount = 0
				local selfHitCount = 0
				for _, creep in pairs( enemyLaneCreepList )
				do
					if J.IsValid( creep )
						and not creep:HasModifier( 'modifier_fountain_glyph' )
						and J.IsInRange( bot, creep, nRadius - 10 )
					then
						selfHitCount = selfHitCount + 1
						if J.CanKillTarget( creep, nDamage, nDamageType )
						then
							selfKillCount = selfKillCount + 1
						end
					end
				end
				if selfKillCount >= 2 or ( bCore and selfKillCount >= 1 and selfHitCount >= 3 )
				then
					hCastTarget = bot
					sCastMotive = 'Q-对线清兵(自身)'..selfKillCount
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end

				local bestCreepTarget = nil
				local bestKillCount = 0
				for _, allyCreep in pairs( nInRangeAllyCreepList )
				do
					if J.IsValid( allyCreep ) and J.IsInRange( bot, allyCreep, nCastRange )
					then
						local killCount = 0
						for _, creep in pairs( enemyLaneCreepList )
						do
							if J.IsValid( creep )
								and not creep:HasModifier( 'modifier_fountain_glyph' )
								and J.IsInRange( allyCreep, creep, nRadius - 10 )
								and J.CanKillTarget( creep, nDamage, nDamageType )
							then
								killCount = killCount + 1
							end
						end
						if killCount > bestKillCount
						then
							bestKillCount = killCount
							bestCreepTarget = allyCreep
						end
					end
				end
				if bestCreepTarget ~= nil and bestKillCount >= 2
				then
					hCastTarget = bestCreepTarget
					sCastMotive = 'Q-对线清兵(友兵)'..bestKillCount
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end
			end
		end
	end


	--推线 / 清线 (Trust Desire layer: inside J.IsFarming(bot), allow pos 1-5 freely)
	local bFarmingMode = J.IsFarming( bot )
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or bFarmingMode )
		and J.IsAllowedToSpam( bot, nManaCost * 0.5 )
		and nMP >= 0.30
		and ( bFarmingMode or #hAllyList <= 3 )
		and #enemyLaneCreepList >= 2
	then
		--以自己为Aoe中心
		local laneCreepList = bot:GetNearbyLaneCreeps( nRadius, true )
		if ( #laneCreepList >= 3 or ( #laneCreepList >= 2 and ( bCore or bFarmingMode ) and nMP >= 0.35 ) )
			and not laneCreepList[1]:HasModifier( "modifier_fountain_glyph" )
		then
			hCastTarget = bot
			sCastMotive = 'Q-带线AOE'..(#laneCreepList)
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end

		--以小兵为中心
		if enemyLaneCreepList[1] ~= nil
			and not enemyLaneCreepList[1]:HasModifier('modifier_fountain_glyph')
		then

			local bestTarget = nil
			local bestAoeCount = 0
			local bestHitCount = 0

			for _, creep in pairs( nInRangeAllyCreepList )
			do
				if J.IsValid( creep ) and J.IsInRange( bot, creep, nCastRange )
				then
					local creepCount = 0
					local hitCount = 0
					for i = 1, #enemyLaneCreepList
					do
						if J.IsInRange( creep, enemyLaneCreepList[i], nRadius )
						then
							hitCount = hitCount + 1
							if enemyLaneCreepList[i]:GetHealth() < nDamage
							then
								creepCount = creepCount + 1
							end
						end
					end

					if creepCount > bestAoeCount or ( creepCount == bestAoeCount and hitCount > bestHitCount )
					then
						bestTarget = creep
						bestAoeCount = creepCount
						bestHitCount = hitCount
					end
				end
			end

			if bestTarget ~= nil and ( bestAoeCount >= 2 or ( bestHitCount >= 3 and nMP >= 0.40 ) )
			then
				hCastTarget = bestTarget
				sCastMotive = 'Q-清兵AOE'..(bestAoeCount)
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end


	--打钱 (Trust Desire layer: allow pos 1-5 to clear neutral camps whenever mana permits)
	if bFarmingMode
		and J.IsAllowedToSpam( bot, nManaCost * 0.5 )
		and ( bot:GetMaxHealth() - bot:GetHealth() >= nDamage * 0.7 or nMP >= 0.30 )
	then
		local creepList = bot:GetNearbyNeutralCreeps( nRadius - 20 )

		if #creepList >= 2
			or ( #creepList >= 1 and J.IsValid( creepList[1] ) and creepList[1]:GetHealth() >= nDamage * 0.8 and nMP >= 0.40 )
		then
			hCastTarget = bot
			sCastMotive = 'Q-打野AOE'..(#creepList)
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	--肉山 (heal tanking/injured pit allies & deal pure AoE damage to Roshan; never gate on >660 flat mana!)
	if J.IsDoingRoshan( bot ) and ( bot:GetMana() >= nManaCost + 80 or nMP >= 0.30 )
	then
		local roshUnit = nil
		for _, c in pairs( bot:GetNearbyNeutralCreeps( 1200 ) or {} ) do
			if J.IsRoshan( c ) then
				roshUnit = c
				break
			end
		end
		local bestAlly = nil
		local bestScore = -1
		for _, npcAlly in pairs( nInRangeAllyHeroList ) do
			if J.IsValidHero( npcAlly ) and npcAlly:IsAlive() and not npcAlly:IsIllusion() then
				local allyHp = J.GetHP( npcAlly )
				local missingHp = npcAlly:GetMaxHealth() - npcAlly:GetHealth()
				local adjRosh = (roshUnit ~= nil and J.IsInRange( npcAlly, roshUnit, nRadius ))
					or (J.IsRoshan( npcAlly:GetAttackTarget() ) and J.IsInRange( npcAlly, npcAlly:GetAttackTarget(), nRadius ))
				local needsHeal = (missingHp >= nDamage * 0.65) or (allyHp < 0.72) or (adjRosh and nMP >= 0.70 and missingHp >= nDamage * 0.35)
				if needsHeal then
					local sc = (adjRosh and 2.0 or 0.0) + (1.0 - allyHp) * 3.0 + (allyHp < 0.45 and 0.6 or 0.0)
					if sc > bestScore then
						bestScore = sc
						bestAlly = npcAlly
					end
				end
			end
		end
		if bestAlly ~= nil then
			hCastTarget = bestAlly
			sCastMotive = 'Q-肉山:'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	--折磨者 (heal injured squad & splash pure AoE onto Tormentor; never gate on >660 flat mana!)
	if J.IsDoingTormentor( bot ) and ( bot:GetMana() >= nManaCost + 80 or nMP >= 0.30 )
	then
		local torUnit = nil
		for _, c in pairs( bot:GetNearbyNeutralCreeps( 1200 ) or {} ) do
			if J.IsTormentor( c ) then
				torUnit = c
				break
			end
		end
		local bestAlly = nil
		local bestScore = -1
		for _, npcAlly in pairs( nInRangeAllyHeroList ) do
			if J.IsValidHero( npcAlly ) and npcAlly:IsAlive() and not npcAlly:IsIllusion() then
				local allyHp = J.GetHP( npcAlly )
				local missingHp = npcAlly:GetMaxHealth() - npcAlly:GetHealth()
				local adjTor = (torUnit ~= nil and J.IsInRange( npcAlly, torUnit, nRadius ))
					or (J.IsTormentor( npcAlly:GetAttackTarget() ) and J.IsInRange( npcAlly, npcAlly:GetAttackTarget(), nRadius ))
				local needsHeal = (missingHp >= nDamage * 0.60) or (allyHp < 0.75) or (adjTor and nMP >= 0.65 and missingHp >= nDamage * 0.35)
				if needsHeal then
					local sc = (adjTor and 2.0 or 0.0) + (1.0 - allyHp) * 3.0 + (allyHp < 0.45 and 0.6 or 0.0)
					if sc > bestScore then
						bestScore = sc
						bestAlly = npcAlly
					end
				end
			end
		end
		if bestAlly ~= nil then
			hCastTarget = bestAlly
			sCastMotive = 'Q-折磨者:'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end


	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderW()


	if not J.CanCastAbility( abilityW ) then return 0 end

	local bCore = J.IsCore( bot )
	local nSkillLV = abilityW:GetLevel()
	local nCastRange = abilityW:GetCastRange() + aetherRange
	local nRadius = 600
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = 0
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nDuration = abilityW:GetSpecialValueInt( "duration" )
	if nDuration == nil or nDuration <= 0 then
		nDuration = 6
	end
	local nBaseHpRegen = abilityW:GetSpecialValueInt( "base_hpregen" )
	if nBaseHpRegen == nil or nBaseHpRegen <= 0 then
		nBaseHpRegen = 8 + 4 * ( nSkillLV - 1 )
	end
	local nHealHealth = nBaseHpRegen * nDuration
--	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
--	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil
	local bestPriority = -1

	for _, npcAlly in pairs( hAllyList )
	do
		if J.IsValidHero( npcAlly )
			and J.IsInRange( bot, npcAlly, nCastRange + 300 )
			and not npcAlly:HasModifier( 'modifier_omniknight_repel' )
			and not npcAlly:HasModifier( 'modifier_omniknight_martyr' )
			and not npcAlly:IsMagicImmune()
			and not npcAlly:IsInvulnerable()
			and not npcAlly:IsIllusion()
		then
			local bAlliedCore = ( npcAlly ~= bot and J.IsCore( npcAlly ) )
			local coreBonus = ( not bCore and bAlliedCore ) and 20 or 0
			local candPriority = -1
			local candMotive = nil

			--为被控制队友解状态 (highest priority dispel, especially for allied cores)
			if J.IsDisabled( npcAlly ) or npcAlly:IsSilenced() or npcAlly:IsRooted()
			then
				candPriority = 100 + coreBonus
				candMotive = 'W-解状态:'..J.Chat.GetNormName( npcAlly )
			--为撤退中的队友加血/解控
			elseif J.IsRetreating( npcAlly )
				and not npcAlly:HasModifier( 'modifier_fountain_aura' )
				and ( npcAlly:GetMaxHealth() - npcAlly:GetHealth() >= nHealHealth * 0.7 or ( not bCore and bAlliedCore and J.GetHP( npcAlly ) < 0.65 ) )
				and npcAlly:WasRecentlyDamagedByAnyHero( 3.0 )
			then
				candPriority = 80 + coreBonus
				candMotive = 'W-加撤退中的队友:'..J.Chat.GetNormName( npcAlly )
			--为加状态抗性 (human ally fighting)
			elseif not npcAlly:IsBot()
				and npcAlly:GetLevel() >= 6
				and npcAlly:GetAttackTarget() ~= nil
				and npcAlly:GetAttackTarget():IsHero()
				and npcAlly:GetMaxHealth() - npcAlly:GetHealth() >= nHealHealth * 0.8
			then
				candPriority = 70 + coreBonus
				candMotive = 'W-加状态抗性:'..J.Chat.GetNormName( npcAlly )
			--为准备打架的队友辅助
			elseif J.IsGoingOnSomeone( npcAlly )
			then
				local allyTarget = J.GetProperTarget( npcAlly )
				if J.IsValidHero( allyTarget )
					and npcAlly:IsFacingLocation( allyTarget:GetLocation(), 20 )
					and J.IsInRange( npcAlly, allyTarget, npcAlly:GetAttackRange() + 60 )
				then
					candPriority = 60 + coreBonus
					candMotive = 'W-进攻辅助队友:'..J.Chat.GetNormName( npcAlly )
				end
			--为残血队友buff
			elseif J.GetHP( npcAlly ) < 0.5
				and ( npcAlly:WasRecentlyDamagedByAnyHero( 5.0 ) or J.GetHP( npcAlly ) < 0.25 )
				and not npcAlly:HasModifier( 'modifier_fountain_aura' )
			then
				candPriority = 50 + coreBonus
				candMotive = 'W-为队友回血:'..J.Chat.GetNormName( npcAlly )
			end

			if candPriority > bestPriority
			then
				bestPriority = candPriority
				hCastTarget = npcAlly
				sCastMotive = candMotive
			end
		end
	end

	if hCastTarget ~= nil
	then
		return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
	end

	return BOT_ACTION_DESIRE_NONE


end



function X.ConsiderE()


	if not J.CanCastAbility( abilityE ) then return 0 end

	local bCore = J.IsCore( bot )
	local nCastRange = abilityE:GetCastRange()
	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nSkillLV = abilityE:GetLevel()
	local nBonusDamage = abilityE:GetSpecialValueInt( "bonus_damage" )
	if nBonusDamage == nil or nBonusDamage <= 0 then
		nBonusDamage = 25 + 20 * ( nSkillLV - 1 )
	end
	local nBaseDamagePct = abilityE:GetSpecialValueInt( "base_damage" )
	if nBaseDamagePct == nil or nBaseDamagePct <= 0 then
		nBaseDamagePct = 30 + 20 * ( nSkillLV - 1 )
	end
	local nBaseDamage = ( bot.GetBaseDamage ~= nil and bot:GetBaseDamage() ) or bot:GetAttackDamage() or 0
	if nBaseDamage <= 0 then
		nBaseDamage = bot:GetAttackDamage() or 0
	end
	local nDamage = nBonusDamage + ( nBaseDamagePct / 100 ) * nBaseDamage
	local nDamageType = DAMAGE_TYPE_PURE

	local allyList =  J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE )

	local nEnemysHerosInView = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )


	local nEnemysHerosInRange = J.GetNearbyHeroes(bot, nCastRange + 43, true, BOT_MODE_NONE )
	local nEnemysHerosInBonus = J.GetNearbyHeroes(bot, nCastRange + 330, true, BOT_MODE_NONE )

	--击杀
	for _, npcEnemy in pairs( nEnemysHerosInBonus )
	do
		if J.IsValid( npcEnemy )
			and J.CanCastOnMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and not J.IsSuspiciousIllusion( npcEnemy )
			and not npcEnemy:HasModifier( 'modifier_abaddon_borrowed_time' )
			and not npcEnemy:HasModifier( 'modifier_dazzle_shallow_grave' )
			and not npcEnemy:HasModifier( 'modifier_item_blade_mail_reflect' )
		then

			if GetUnitToUnitDistance( bot, npcEnemy ) <= nCastRange + 80
				and J.CanKillTarget( npcEnemy, nDamage * 1.18, nDamageType )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy
			end

		end
	end


	--辅助减速保护核心 (pos 4/5 slow peel for retreating or injured allied cores)
	if not bCore
	then
		for _, npcAlly in pairs( allyList )
		do
			if npcAlly ~= bot
				and J.IsValidHero( npcAlly )
				and J.IsCore( npcAlly )
				and not npcAlly:IsIllusion()
				and ( J.IsRetreating( npcAlly ) or J.GetHP( npcAlly ) < 0.55 )
				and npcAlly:WasRecentlyDamagedByAnyHero( 3.5 )
			then
				for _, npcEnemy in pairs( nEnemysHerosInBonus )
				do
					if J.IsValidHero( npcEnemy )
						and J.IsInRange( bot, npcEnemy, nCastRange + 150 )
						and ( J.IsInRange( npcAlly, npcEnemy, 500 ) or npcEnemy:GetAttackTarget() == npcAlly )
						and J.CanCastOnMagicImmune( npcEnemy )
						and J.CanCastOnTargetAdvanced( npcEnemy )
						and not J.IsDisabled( npcEnemy )
						and not J.IsSuspiciousIllusion( npcEnemy )
						and not npcEnemy:HasModifier( 'modifier_item_blade_mail_reflect' )
					then
						return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'E-辅助减速保核心:'..J.Chat.GetNormName( npcEnemy )
					end
				end
			end
		end
	end


	--对线期间对敌方英雄使用
	if bot:GetActiveMode() == BOT_MODE_LANING or nLV <= 5
	then
		for _, npcEnemy in pairs( nEnemysHerosInRange )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and not npcEnemy:HasModifier( 'modifier_item_blade_mail_reflect' )
				and J.GetHP( npcEnemy ) < 0.6
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy
			end
		end
	end


	--对线补刀 (Hammer of Purity last-hitting; pos 4/5 yield when an allied core is within 1200u)
	if J.IsLaning( bot )
		and ( bCore or not J.IsThereNonSelfCoreNearby( 1200 ) )
		and bot:GetMana() >= nManaCost
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange + 250, true )
		local nLastHitThreshold = nDamage + ( bot:GetAttackDamage() or 0 ) * 0.65
		local meleeCandidate = nil

		for _, creep in pairs( nLaneCreeps )
		do
			if J.IsValid( creep )
				and J.IsInRange( bot, creep, nCastRange + 150 )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and ( J.CanKillTarget( creep, nDamage, nDamageType ) or creep:GetHealth() <= nLastHitThreshold )
			then
				if J.IsKeyWordUnit( 'ranged', creep )
					or J.IsKeyWordUnit( 'siege', creep )
					or J.IsKeyWordUnit( 'flagbearer', creep )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, 'E-对线补远程/攻城/旗手兵'
				elseif bCore and meleeCandidate == nil and #nEnemysHerosInRange == 0
				then
					meleeCandidate = creep
				end
			end
		end

		if meleeCandidate ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, meleeCandidate, 'E-对线补近战兵'
		end
	end


	--打架时先手
	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = J.GetProperTarget( bot )
		if J.IsValidHero( npcTarget )
			and J.CanCastOnMagicImmune( npcTarget )
			and J.CanCastOnTargetAdvanced( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange + 80 )
			and not J.IsSuspiciousIllusion( npcTarget )
			and not npcTarget:HasModifier( 'modifier_abaddon_borrowed_time' )
			and not npcTarget:HasModifier( 'modifier_dazzle_shallow_grave' )
			and not npcTarget:HasModifier( 'modifier_item_blade_mail_reflect' )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget
		end
	end

	--撤退时保护自己
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nEnemysHerosInRange )
		do
			if J.IsValid( npcEnemy )
				and ( bot:WasRecentlyDamagedByHero( npcEnemy, 5.0 )
						or GetUnitToUnitDistance( bot, npcEnemy ) <= 400 )
				and J.CanCastOnMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not npcEnemy:HasModifier( 'modifier_item_blade_mail_reflect' )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy
			end
		end
	end

	--打钱 (Trust Desire layer: allow pos 1-5 to use Hammer of Purity freely in J.IsFarming)
	if J.IsFarming( bot )
		and bot:GetMana() >= nManaCost
		and #hEnemyList == 0
	then
		local targetCreep = bot:GetAttackTarget()

		if J.IsValid( targetCreep )
			and not targetCreep:IsHero()
			and not targetCreep:IsBuilding()
			and J.IsInRange( targetCreep, bot, nCastRange + 150 )
			and not targetCreep:HasModifier( 'modifier_fountain_glyph' )
			and not J.IsRoshan( targetCreep )
			and not J.IsTormentor( targetCreep )
			and not J.IsOtherAllysTarget( targetCreep )
		then
			return BOT_ACTION_DESIRE_HIGH, targetCreep, 'E-打钱'
		end

		local nCreeps = bot:GetNearbyNeutralCreeps( nCastRange + 150 )
		local bestCreep = nil
		local bestHP = 0
		for _, creep in pairs( nCreeps )
		do
			if J.IsValid( creep )
				and not J.IsRoshan( creep )
				and not J.IsTormentor( creep )
				and not J.IsOtherAllysTarget( creep )
				and creep:GetHealth() > bestHP
			then
				bestCreep = creep
				bestHP = creep:GetHealth()
			end
		end
		if bestCreep ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, bestCreep, 'E-打野'
		end
	end


	--打肉的时候输出 (7.42 Hammer of Purity costs 0 mana — never gate on >= 600 mana!)
	if bot:GetActiveMode() == BOT_MODE_ROSHAN
		and bot:GetMana() >= nManaCost
	then
		local npcTarget = bot:GetAttackTarget()
		if J.IsRoshan( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange + 150 )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget
		end
	end

	--折磨者
	if J.IsDoingTormentor( bot )
		and bot:GetMana() >= nManaCost
	then
		local npcTarget = bot:GetAttackTarget()
		if J.IsTormentor( npcTarget )
			and J.IsInRange( npcTarget, bot, nCastRange + 150 )
		then
			return BOT_ACTION_DESIRE_HIGH, npcTarget
		end
	end

	--受到伤害时保护自己
	if bot:WasRecentlyDamagedByAnyHero( 3.0 )
		and bot:GetActiveMode() ~= BOT_MODE_RETREAT
		and #nEnemysHerosInRange >= 1
		and nLV >= 8
	then
		for _, npcEnemy in pairs( nEnemysHerosInRange )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and npcEnemy:IsFacingLocation( bot:GetLocation(), 45 )
				and not npcEnemy:HasModifier( 'modifier_item_blade_mail_reflect' )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy
			end
		end
	end


	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderR()

	if abilityR == nil or not abilityR:IsFullyCastable() then return 0 end

	local nRadius = abilityR:GetSpecialValueInt( 'radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 700 end

	local bGlobal = bot:HasScepter()
	local bSelfHasGA = bot:HasModifier( 'modifier_omninight_guardian_angel' )

	local function EvaluateClusterAround( centerUnit )
		local allyList = J.GetAlliesNearLoc( centerUnit:GetLocation(), nRadius )
		local enemyList = J.GetNearbyHeroes( centerUnit, 1400, true, BOT_MODE_NONE )
		local realEnemies = {}
		for _, e in pairs( enemyList or {} ) do
			if J.IsValidHero( e ) and not J.IsSuspiciousIllusion( e ) then
				table.insert( realEnemies, e )
			end
		end
		if #realEnemies == 0 then return 0, 0, 0, nil, nil, 0 end

		local hurtScore = 0
		local hurtAllies = 0
		local physAttackers = 0
		local criticalAlly = nil
		local retreatingHurtAlly = nil
		local allySet = {}

		for _, allyHero in pairs( allyList or {} ) do
			if J.IsValidHero( allyHero ) and allyHero:IsAlive() and not allyHero:IsIllusion()
				and not allyHero:HasModifier( 'modifier_omninight_guardian_angel' )
			then
				allySet[allyHero] = true
				local hp = J.GetHP( allyHero )
				local recentHeroDmg = allyHero:WasRecentlyDamagedByAnyHero( 3.5 )
				local underFocus = false
				for _, e in pairs( realEnemies ) do
					if (e:GetAttackTarget() == allyHero) or (J.IsInRange( e, allyHero, 650 ) and e:IsFacingLocation( allyHero:GetLocation(), 40 )) then
						underFocus = true
						break
					end
				end

				if recentHeroDmg or underFocus then
					if hp < 0.82 then
						hurtAllies = hurtAllies + 1
						hurtScore = hurtScore + 1
					end
					if hp < 0.55 then
						hurtScore = hurtScore + 1
					end
					if hp < 0.36 then
						hurtScore = hurtScore + 1
						if criticalAlly == nil or hp < J.GetHP( criticalAlly ) then
							criticalAlly = allyHero
						end
					end
					if J.IsRetreating( allyHero ) and hp < 0.68 then
						if retreatingHurtAlly == nil or hp < J.GetHP( retreatingHurtAlly ) then
							retreatingHurtAlly = allyHero
						end
					end
				end
			end
		end

		for _, e in pairs( realEnemies ) do
			if not J.IsDisabled( e ) and not e:IsDisarmed() then
				local atkTgt = e:GetAttackTarget()
				if (atkTgt ~= nil and allySet[atkTgt]) or J.IsInRange( centerUnit, e, 750 ) then
					physAttackers = physAttackers + 1
				end
			end
		end

		return #realEnemies, hurtScore, hurtAllies, criticalAlly, retreatingHurtAlly, physAttackers
	end

	-- 1. Evaluate our immediate 700u aura (7.42 Guardian Angel is NO_TARGET around Omniknight!)
	if not bSelfHasGA then
		local nEnemies, hurtScore, hurtAllies, criticalAlly, retreatingHurtAlly, physAttackers = EvaluateClusterAround( bot )

		-- 1a. Active teamfight / skirmish save (do NOT require J.IsInTeamFight() alone!)
		if nEnemies >= 2 and ( hurtScore >= 2 or hurtAllies >= 2 or criticalAlly ~= nil or ( physAttackers >= 2 and hurtScore >= 1 ) ) then
			local target = criticalAlly or bot
			return BOT_ACTION_DESIRE_HIGH, target, 'R-团战物理免疫:'..J.Chat.GetNormName( target )
		end

		-- 1b. Large 3+ enemy clash where enemies are right on top of our squad
		if nEnemies >= 3 and J.IsInTeamFight( bot, 1300 ) and ( hurtScore >= 1 or physAttackers >= 2 ) then
			return BOT_ACTION_DESIRE_HIGH, bot, 'R-大型团战先手保护'
		end

		-- 1c. Retreat / disengage save (works even when the whole squad is retreating, #attackModeAlly == 0!)
		if ( retreatingHurtAlly ~= nil or ( J.IsRetreating( bot ) and nHP < 0.65 and bot:WasRecentlyDamagedByAnyHero( 4.0 ) ) )
			and ( nEnemies >= 2 or ( nEnemies >= 1 and physAttackers >= 1 and ( (retreatingHurtAlly and J.GetHP( retreatingHurtAlly ) < 0.45) or nHP < 0.45 ) ) )
		then
			local target = retreatingHurtAlly or bot
			return BOT_ACTION_DESIRE_HIGH, target, 'R-撤退保护:'..J.Chat.GetNormName( target )
		end

		-- 1d. 1v1 / solo self-defense before dying
		if nHP < 0.42 and bot:WasRecentlyDamagedByAnyHero( 3.5 ) and physAttackers >= 1 then
			return BOT_ACTION_DESIRE_HIGH, bot, 'R-危急自保'
		end
	end

	-- 2. Aghanim's Scepter global save for distant allies anywhere on the map
	if bGlobal then
		for i = 1, #GetTeamPlayers( GetTeam() ) do
			local npcAlly = GetTeamMember( i )
			if npcAlly ~= nil and npcAlly ~= bot and npcAlly:IsAlive() and not npcAlly:IsIllusion() then
				local nEnemies, hurtScore, hurtAllies, criticalAlly, retreatingHurtAlly, physAttackers = EvaluateClusterAround( npcAlly )
				if ( nEnemies >= 2 and ( hurtScore >= 2 or hurtAllies >= 2 or criticalAlly ~= nil ) )
					or ( retreatingHurtAlly ~= nil and nEnemies >= 2 and physAttackers >= 1 )
				then
					local target = criticalAlly or retreatingHurtAlly or npcAlly
					return BOT_ACTION_DESIRE_HIGH, target, 'R-神杖全图保护:'..J.Chat.GetNormName( target )
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

return X
