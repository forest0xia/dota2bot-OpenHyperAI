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

local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion')
local sTalentList = J.Skill.GetTalentList(bot)
local sAbilityList = J.Skill.GetAbilityList(bot)
local sRole = J.Item.GetRoleItemsBuyList(bot)

local tTalentTreeList = {
	{--core (pos1,2,3): [2, 3, 6, 7]
		['t25'] = {0, 10}, -- [7] +1 Mirror Image Illusion
		['t20'] = {10, 0}, -- [6] -6s Mirror Image Cooldown
		['t15'] = {0, 10}, -- [3] +10% Mirror Image Damage
		['t10'] = {10, 0}, -- [2] +30% Rip Tide Damage
	},
	{--support (pos4,5): [1, 4, 5, 7]
		['t25'] = {0, 10}, -- [7] +1 Mirror Image Illusion
		['t20'] = {0, 10}, -- [5] -20s Song of the Siren Cooldown
		['t15'] = {10, 0}, -- [4] +3% Eelskin Evasion Per Naga
		['t10'] = {0, 10}, -- [1] +125 Reel In Pull Speed
	},
}

local tAllAbilityBuildList = {
	{1,3,2,1,1,3,1,3,3,6,6,2,2,2,6},--pos1,2
	{1,3,2,1,1,6,1,2,2,2,6,3,3,3,6},--pos3 (lvl-6 Song + earlier Ensnare)
	{2,3,2,1,2,6,2,1,1,1,6,3,3,3,6},--pos4,5 (max Ensnare + lvl-6 Song)
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_4" or sRole == "pos_5"
then
	nAbilityBuildList = tAllAbilityBuildList[3]
	nTalentBuildList  = J.Skill.GetTalentBuild(tTalentTreeList[2])
elseif sRole == "pos_3"
then
	nAbilityBuildList = tAllAbilityBuildList[2]
	nTalentBuildList  = J.Skill.GetTalentBuild(tTalentTreeList[1])
else
	nAbilityBuildList = tAllAbilityBuildList[1]
	nTalentBuildList  = J.Skill.GetTalentBuild(tTalentTreeList[1])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_slippers",
	"item_circlet",
	"item_magic_wand",

	"item_wraith_band",
	"item_power_treads",
	"item_manta",--
	"item_orchid",
	"item_heart",--
	"item_butterfly",--
	"item_bloodthorn",--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_skadi",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_slippers",
	"item_circlet",
	"item_bottle",
	"item_magic_wand",

	"item_wraith_band",
	"item_power_treads",
	"item_manta",--
	"item_orchid",
	"item_skadi",--
	"item_aghanims_shard",
	"item_bloodthorn",--
	"item_butterfly",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_black_king_bar",--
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
	"item_power_treads",
	"item_manta",--
	"item_crimson_guard",--
	"item_pipe",--
	"item_aghanims_shard",
	"item_assault",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_heart",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_magic_wand",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_guardian_greaves",--
	"item_solar_crest",--
	"item_aghanims_shard",
	"item_blink",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_sheepstick",--
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_magic_wand",
	"item_tranquil_boots",
	"item_ancient_janggo",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_boots_of_bearing",--
	"item_aghanims_shard",
	"item_lotus_orb",--
	"item_aeon_disk",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_sheepstick",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_manta", "item_quelling_blade",
	"item_orchid", "item_wraith_band",
	"item_orchid", "item_bottle",
	"item_heart", "item_magic_wand",
	"item_skadi", "item_magic_wand",
	"item_crimson_guard", "item_bracer",
	"item_pipe", "item_magic_wand",
	"item_travel_boots", "item_power_treads",
	"item_guardian_greaves", "item_blood_grenade",
	"item_solar_crest", "item_magic_wand",
	"item_boots_of_bearing", "item_blood_grenade",
	"item_lotus_orb", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'],X['sSellList'] = { 'PvN_PL' }, {"item_manta",'item_quelling_blade'} end

nAbilityBuildList,nTalentBuildList,X['sBuyList'],X['sSellList'] = J.SetUserHeroInit(nAbilityBuildList,nTalentBuildList,X['sBuyList'],X['sSellList']);

X['sSkillList'] = J.Skill.GetSkillList(sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList)

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit(hMinionUnit)
	then
		if hMinionUnit:IsIllusion() then hMinionUnit.isIllusion = true end
		Minion.IllusionThink(hMinionUnit)
	end

end

--[[


npc_dota_hero_naga_siren


"Ability1"		"naga_siren_mirror_image"
"Ability2"		"naga_siren_ensnare"
"Ability3"		"naga_siren_rip_tide"
"Ability4"		"naga_siren_reel_in"
"Ability5"		"generic_hidden"
"Ability6"		"naga_siren_song_of_the_siren"
"Ability7"		"naga_siren_song_of_the_siren_cancel"
-- Dota 7.42 Talents (tTalentTreeList selects [2, 3, 6, 7]):
-- L10: +125 Reel In Pull Speed (1) | +30% Rip Tide Damage (2)
-- L15: +10% Mirror Image Damage (3) | +3% Eelskin Evasion Per Naga (4)
-- L20: -20s Song of the Siren Cooldown (5) | -6s Mirror Image Cooldown (6)
-- L25: +1 Mirror Image Illusion (7) | +25 Agility (8)

modifier_naga_siren_mirror_image
modifier_naga_siren_ensnare
modifier_naga_siren_rip_tide_passive
modifier_naga_siren_rip_tide
modifier_naga_siren_song_of_the_siren_aura
modifier_naga_siren_song_of_the_siren
modifier_naga_siren_song_of_the_siren_ignore_me

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local abilitySR = bot:GetAbilityByName( 'naga_siren_song_of_the_siren_cancel' )
local ReelIn = bot:GetAbilityByName( 'naga_siren_reel_in' )

local castQDesire, castQTarget
local castWDesire, castWTarget
local castRDesire, castRTarget
local castSRDesire, castSRTarget
local ReelInDesire

local nKeepMana,nMP,nHP,nLV,hEnemyList,hAllyList,botTarget,sMotive;
local aetherRange = 0

function X.SkillsComplement()


	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	abilitySR = bot:GetAbilityByName( 'naga_siren_song_of_the_siren_cancel' )
	ReelIn = bot:GetAbilityByName( 'naga_siren_reel_in' )

	-- Early-cancel controller for Reel In channel:
	-- Only act when actively channeling naga_siren_reel_in (never cancel TP scrolls or other channels).
	if bot:IsAlive() and not bot:IsStunned() and not bot:IsHexed() and bot:IsChanneling() then
		local activeAb = bot:GetCurrentActiveAbility()
		if activeAb ~= nil and not activeAb:IsNull() and activeAb:GetName() == 'naga_siren_reel_in' then
			local curHP = bot:GetHealth() / math.max( 1, bot:GetMaxHealth() )
			local bLethalThreat = curHP < 0.25 and bot:WasRecentlyDamagedByAnyHero( 1.0 )

			local nPullRange = 1400
			if ReelIn ~= nil and not ReelIn:IsNull() then
				local nRadius = ReelIn:GetSpecialValueInt( 'radius' )
				if nRadius ~= nil and nRadius > 0 then
					nPullRange = nRadius
				end
			end

			local bHasEnsnaredTarget = false
			local tNearbyEnemies = J.GetNearbyHeroes( bot, nPullRange, true, BOT_MODE_NONE )
			if tNearbyEnemies ~= nil then
				for _, npcEnemy in pairs( tNearbyEnemies ) do
					if J.IsValidHero( npcEnemy )
						and npcEnemy:HasModifier( 'modifier_naga_siren_ensnare' )
						and J.IsInRange( bot, npcEnemy, nPullRange )
					then
						bHasEnsnaredTarget = true
						break
					end
				end
			end

			if bLethalThreat or not bHasEnsnaredTarget then
				bot:Action_MoveToLocation( bot:GetLocation() )
				return
			end
		end
	end

	if J.CanNotUseAbility(bot) or bot:IsInvisible() then return end
	
	
	nKeepMana = 400
	aetherRange = 0
	nLV = bot:GetLevel();
	nMP = bot:GetMana()/bot:GetMaxMana();
	nHP = bot:GetHealth()/bot:GetMaxHealth();
	botTarget = J.GetProperTarget(bot);
	hEnemyList = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE);
	hAllyList = J.GetAlliesNearLoc(bot:GetLocation(), 1600);
	
	
	local aether = J.IsItemAvailable("item_aether_lens");
	if aether ~= nil then aetherRange = 200 end
	
	
	castQDesire, castQTarget, sMotive = X.ConsiderQ();
	if ( castQDesire > 0 ) 
	then
		J.SetReportMotive(bDebugMode,sMotive);		
	
		bot:Action_ClearActions( false )
	
		bot:Action_UseAbility( abilityQ )
		return;
	end
	
	castWDesire, castWTarget, sMotive = X.ConsiderW();
	if ( castWDesire > 0 ) 
	then
		J.SetReportMotive(bDebugMode,sMotive);
	
		J.SetQueuePtToINT(bot, true)
	
		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return;
	end

	ReelInDesire = X.ConsiderReelIn()
	if (ReelInDesire > 0)
	then
		bot:Action_UseAbility(ReelIn)
		return;
	end
	
	castRDesire, castRTarget, sMotive = X.ConsiderR();
	if ( castRDesire > 0 ) 
	then
		J.SetReportMotive(bDebugMode,sMotive);
	
		J.SetQueuePtToINT(bot, true)
	
		bot:ActionQueue_UseAbility( abilityR )
		return;
	
	end
	
	castSRDesire, castSRTarget, sMotive = X.ConsiderSR();
	if ( castSRDesire > 0 ) 
	then
		J.SetReportMotive(bDebugMode,sMotive)
		
		bot:Action_UseAbility( abilitySR )
		return;
	
	end

end


function X.ConsiderQ()


	if not J.CanCastAbility(abilityQ) then return 0 end
	
	local nSkillLV    = abilityQ:GetLevel(); 
	local nCastRange  = abilityQ:GetCastRange()
	local nCastPoint  = abilityQ:GetCastPoint()
	local nManaCost   = abilityQ:GetManaCost()
	local nDamage     = abilityQ:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( 800 )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( 1200 )
	local hCastTarget = nil
	local sCastMotive = nil
	
	
	if J.IsInTeamFight( bot, 1000 )
	then
		if #nInBonusEnemyList >= 2
		then
			hCastTarget = nInBonusEnemyList[1]
			sCastMotive = 'Q-团战'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget,sCastMotive	
		end
	end
	
	
	--攻击
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, 700 )
		then
			hCastTarget = botTarget
			sCastMotive = 'Q-攻击:'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget,sCastMotive	
		end
	end
	
	
	--对线
	if J.IsLaning( bot )
		and ( J.IsCore( bot ) or not J.IsThereNonSelfCoreNearby( 1200 ) )
	then
		local attackTarget = bot:GetAttackTarget()
		if J.IsValidHero( attackTarget )
			and J.IsInRange( bot, attackTarget, 600 )
		then
			hCastTarget = attackTarget
			sCastMotive = 'Q-对线'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive		
		end	
		
		if bot:WasRecentlyDamagedByAnyHero( 1.0 )
			and #nInRangeEnemyList >= 1
			and nMP > 0.4
		then
			hCastTarget = bot
			sCastMotive = 'Q-对线防御伤害'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive	
		end		
	end
	
	
	--打钱
	if J.IsFarming( bot )
	then
		local targetCreep = bot:GetAttackTarget()
		if J.IsValid( targetCreep )
			and not targetCreep:HasModifier( 'modifier_fountain_glyph' )
			and J.IsInRange( bot, targetCreep, 500 )
		then
			return BOT_ACTION_DESIRE_HIGH, targetCreep, "Q-打钱"
		end
	end
	
	
	--推线推塔
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
	then
		local laneCreepList = bot:GetNearbyLaneCreeps( 800, true )
		local enemyTowerList = bot:GetNearbyTowers( 800, true )
		local enemyBarrackList = bot:GetNearbyBarracks( 800, true )
		if #laneCreepList >= 1 or #enemyTowerList >= 1 or #enemyBarrackList >= 1
		then
			if botTarget ~= nil
			then
				hCastTarget = botTarget
				sCastMotive = 'Q-推线推塔'
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
		
		local attackTarget = bot:GetAttackTarget()
		if J.IsValidBuilding( attackTarget )
			and attackTarget:GetTeam() ~= bot:GetTeam()
		then
			hCastTarget = attackTarget
			sCastMotive = 'Q-拆建筑'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive		
		end
	end
	
	
	
	--撤退时掩护
	if J.IsRetreating( bot ) 
		and #nInRangeEnemyList >= 1
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnMagicImmune( npcEnemy )
			then
				hCastTarget = npcEnemy
				sCastMotive = 'Q-撤退时掩护'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end
	
	
	--通用的情况
	if nSkillLV >= 4
		and J.IsAllowedToSpam( bot, 80 )
		and ( J.IsCore( bot ) or not J.IsThereNonSelfCoreNearby( 1200 ) )
	then
		local enemyCreepList = bot:GetNearbyCreeps(1600, true)
		local enemyTowerList = bot:GetNearbyTowers(1600, true)
		if #enemyCreepList >= 1
			or #enemyTowerList >= 1
			or #hEnemyList >= 1
		then
			hCastTarget = bot
			sCastMotive = 'Q-通用的情况'
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end
	
	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan( botTarget )
		and J.IsInRange( botTarget, bot, 800 )
		and J.CanBeAttacked(botTarget)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
        and J.IsInRange( botTarget, bot, 800 )
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end
	
	return BOT_ACTION_DESIRE_NONE
	
end


function X.ConsiderW()


	if not J.CanCastAbility(abilityW) then return 0 end
	
	local nSkillLV    = abilityW:GetLevel(); 
	local nCastRange  = abilityW:GetCastRange() + aetherRange
	local nCastPoint  = abilityW:GetCastPoint()
	local nManaCost   = abilityW:GetManaCost()
	local nDamage     = abilityW:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange + 200 )
	local hCastTarget = nil
	local sCastMotive = nil
	
	
	--打断施法/TP
	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and ( J.CanCastOnNonMagicImmune( npcEnemy ) or ( J.CanCastOnMagicImmune( npcEnemy ) and bot:HasScepter() ) )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and npcEnemy:IsChanneling()
		then
			hCastTarget = npcEnemy
			sCastMotive = 'W-打断施法:'..J.Chat.GetNormName( npcEnemy )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
	end

	--保护低血量队友
	for _, npcAlly in pairs( hAllyList )
	do
		if J.IsValidHero( npcAlly )
			and npcAlly ~= bot
			and not npcAlly:IsIllusion()
			and J.GetHP( npcAlly ) < 0.55
			and ( J.IsRetreating( npcAlly ) or npcAlly:WasRecentlyDamagedByAnyHero( 2.5 ) )
		then
			for _, npcEnemy in pairs( nInRangeEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and ( J.CanCastOnNonMagicImmune( npcEnemy ) or ( J.CanCastOnMagicImmune( npcEnemy ) and bot:HasScepter() ) )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and not J.IsDisabled( npcEnemy )
					and not npcEnemy:IsDisarmed()
					and ( npcEnemy:GetAttackTarget() == npcAlly
						or ( J.IsInRange( npcEnemy, npcAlly, 550 ) and npcEnemy:IsFacingLocation( npcAlly:GetLocation(), 40 ) ) )
				then
					hCastTarget = npcEnemy
					sCastMotive = 'W-保护队友:'..J.Chat.GetNormName( npcAlly )
					return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
				end
			end
		end
	end
	
	
	
	--追击时
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
			and (J.CanCastOnNonMagicImmune( botTarget ) or (J.CanCastOnMagicImmune(botTarget) and bot:HasScepter()))
			and J.CanCastOnTargetAdvanced( botTarget )
			and not J.IsDisabled( botTarget )
		then
			hCastTarget = botTarget
			sCastMotive = 'W-攻击'..J.Chat.GetNormName( hCastTarget )
			return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
		end
		
		--攻击时显示隐身
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
			then
				if npcEnemy:HasModifier( 'modifier_item_glimmer_cape' )
					or npcEnemy:HasModifier( 'modifier_invisible' )
					or npcEnemy:HasModifier( 'modifier_item_shadow_amulet_fade' )
				then
					if ((J.CanCastOnNonMagicImmune( npcEnemy )) or (J.CanCastOnMagicImmune(npcEnemy) and bot:HasScepter()))
						and J.CanCastOnTargetAdvanced( npcEnemy )
						and not npcEnemy:HasModifier( 'modifier_item_dustofappearance' )
						and not npcEnemy:HasModifier( 'modifier_slardar_amplify_damage' )
						and not npcEnemy:HasModifier( 'modifier_bloodseeker_thirst_vision' )
						and not npcEnemy:HasModifier( 'modifier_sniper_assassinate' )
						and not npcEnemy:HasModifier( 'modifier_bounty_hunter_track' )
					then
						hCastTarget = npcEnemy
						sCastMotive = 'W-显隐'..J.Chat.GetNormName( hCastTarget )
						return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
					end
				end
			end
		end
	end
	
	
	
	
	--逃跑时减速
	if J.IsRetreating( bot ) 
		and bot:WasRecentlyDamagedByAnyHero( 5.0 )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )				
				and (J.CanCastOnNonMagicImmune( npcEnemy ) or (J.CanCastOnMagicImmune(npcEnemy) and bot:HasScepter()))
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not npcEnemy:IsDisarmed()
				and npcEnemy:IsFacingLocation( bot:GetLocation(), 30 )
			then
				hCastTarget = npcEnemy
				sCastMotive = 'W-撤退'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end
	
	
	return BOT_ACTION_DESIRE_NONE
	
end


function X.ConsiderR()


	if not J.CanCastAbility(abilityR) then return 0 end
	
	local nSkillLV    = abilityR:GetLevel(); 
	local nCastRange  = abilityR:GetSpecialValueInt( 'radius' )
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 900 end
	local nRadius     = nCastRange
	local nCastPoint  = abilityR:GetCastPoint();
	local nManaCost   = abilityR:GetManaCost();
	local nDamage     = 0
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetAroundEnemyHeroList( nCastRange - 200 )
	local nInBonusEnemyList = J.GetAroundEnemyHeroList( nCastRange )
	local hCastTarget = nil
	local sCastMotive = nil
	
	
	--进攻时控制
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and not J.IsInRange( bot, botTarget, math.min(800, nCastRange - 200) )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.GetHP( botTarget ) > 0.75
			and bot:IsFacingLocation( botTarget:GetLocation(), 20 )
		then
			local allyList = J.GetNearbyHeroes(botTarget,  700, true, BOT_MODE_NONE )
			if #allyList == 0
			then
				hCastTarget = botTarget
				sCastMotive = 'R-伏击:'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end
	
	
	
	--保护濒死队友/重开团战
	local bAllyCastingUlt = false
	for _, npcAlly in pairs( hAllyList )
	do
		if J.IsValidHero( npcAlly )
			and npcAlly ~= bot
			and not npcAlly:IsIllusion()
			and ( J.IsCastingUltimateAbility( npcAlly )
				or ( npcAlly:IsChanneling() and not npcAlly:HasModifier( 'modifier_teleporting' ) ) )
		then
			bAllyCastingUlt = true
			break
		end
	end

	if not bAllyCastingUlt
		and #nInBonusEnemyList >= 2
	then
		local bEnemyAboutToDie = false
		for _, npcEnemy in pairs( nInBonusEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.GetHP( npcEnemy ) < 0.20
			then
				bEnemyAboutToDie = true
				break
			end
		end

		if not bEnemyAboutToDie
		then
			for _, npcAlly in pairs( hAllyList )
			do
				if J.IsValidHero( npcAlly )
					and npcAlly ~= bot
					and not npcAlly:IsIllusion()
					and J.IsInRange( bot, npcAlly, nCastRange )
					and npcAlly:WasRecentlyDamagedByAnyHero( 2.5 )
					and ( ( J.IsCore( npcAlly ) and J.GetHP( npcAlly ) < 0.35 )
						or J.GetHP( npcAlly ) < 0.25 )
				then
					local tAllyNear = J.GetAlliesNearLoc( npcAlly:GetLocation(), 900 )
					local tEnemyNear = J.GetEnemiesNearLoc( npcAlly:GetLocation(), 900 )
					if #tEnemyNear >= 2 and #tEnemyNear > #tAllyNear
					then
						for _, npcEnemy in pairs( nInBonusEnemyList )
						do
							if J.IsValidHero( npcEnemy )
								and J.CanCastOnNonMagicImmune( npcEnemy )
								and J.IsInRange( npcEnemy, npcAlly, 700 )
							then
								hCastTarget = npcAlly
								sCastMotive = 'R-救队友:'..J.Chat.GetNormName( npcAlly )
								return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
							end
						end
					end
				end
			end
		end
	end

	--逃跑时防御
	if J.IsRetreating( bot ) 
		and bot:WasRecentlyDamagedByAnyHero( 3.0 )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )				
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not npcEnemy:IsDisarmed()
			then
				hCastTarget = npcEnemy
				sCastMotive = 'R-撤退'..J.Chat.GetNormName( hCastTarget )
				return BOT_ACTION_DESIRE_HIGH, hCastTarget, sCastMotive
			end
		end
	end
	
	
	return BOT_ACTION_DESIRE_NONE
	
end

function X.ConsiderSR()


	if (abilitySR == nil or abilitySR:IsNull() or abilitySR:IsHidden())
		or not abilitySR:IsTrained()
		or not J.CanCastAbility(abilitySR)
	then return 0 end

	local nCastRange = (abilityR ~= nil and not abilityR:IsNull()) and abilityR:GetSpecialValueInt('radius') or 1400
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 1400 end

	local nInRangeEnemyList = J.GetAroundEnemyHeroList(nCastRange)
	if nInRangeEnemyList ~= nil and #nInRangeEnemyList == 0
		and not J.HasAghanimsShard(bot)
	then
		return BOT_ACTION_DESIRE_HIGH, bot, 'SR-范围内无敌方英雄'
	end

	--进攻时撤销控制
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, 350 )
		then
			local allyList = {}
			for _, ally in pairs(J.GetAlliesNearLoc(botTarget:GetLocation(), 600))
			do
				if ally ~= bot
				then
					table.insert(allyList, ally)
				end
			end
			local enemyList = J.GetEnemiesNearLoc(botTarget:GetLocation(), 600)
			local bAlliedAdvantage = (#allyList >= 1 and (#allyList + 1) >= #enemyList)
			local bSoloKillable = (#enemyList <= 1
				and bot:GetEstimatedDamageToTarget(true, botTarget, 5.0, DAMAGE_TYPE_ALL) >= botTarget:GetHealth())
			if bAlliedAdvantage or bSoloKillable
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, 'SR-停止大招'
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE

end

function X.ConsiderReelIn()
	if not J.CanCastAbility(ReelIn)
	or J.IsInTeamFight(bot, 1400)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRange = 1400
	local nInRangeAllyList = J.GetNearbyHeroes(bot,nRange, false, BOT_MODE_NONE)
	local nInRangeEnemyList = J.GetNearbyHeroes(bot,nRange, true, BOT_MODE_NONE)

	for _, npcEnemy in pairs(nInRangeEnemyList)
	do
		if J.IsValidHero(npcEnemy)
		and J.IsInRange(bot, npcEnemy, nRange)
		and not J.IsInRange(bot, npcEnemy, bot:GetAttackRange() * 2)
		and npcEnemy:HasModifier('modifier_naga_siren_ensnare')
		and #nInRangeAllyList >= #nInRangeEnemyList
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidHero(botTarget)
		and J.IsInRange(bot, botTarget, nRange)
		and not J.IsInRange( bot, botTarget, bot:GetAttackRange() * 2)
		and bot:IsFacingLocation(botTarget:GetLocation(), 30)
		and botTarget:HasModifier('modifier_naga_siren_ensnare')
		and #nInRangeAllyList >= #nInRangeEnemyList
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

return X