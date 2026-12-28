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
						['t20'] = {0, 10},
						['t15'] = {10, 0},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{1,3,3,2,3,6,3,2,2,2,6,1,1,1,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_circlet",
	"item_mantle",
	"item_magic_stick",
	"item_null_talisman",
	"item_magic_wand",
	"item_arcane_boots",
	"item_witch_blade",
	"item_kaya",
	"item_aghanims_shard",
	"item_kaya_and_sange",
	"item_force_staff",
	"item_hurricane_pike",
	"item_devastator",
	"item_black_king_bar",
	"item_sheepstick",
	"item_travel_boots",
	"item_travel_boots_2",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
	"item_priest_outfit",
	"item_mekansm",
	"item_glimmer_cape",
	"item_aether_lens",
	"item_blink",
	"item_aghanims_shard",
	"item_guardian_greaves",
	"item_spirit_vessel",
	"item_sheepstick",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
	"item_blood_grenade",
	"item_mage_outfit",
	"item_ancient_janggo",
	"item_glimmer_cape",
	"item_aether_lens",
	"item_force_staff",
	"item_boots_of_bearing",
	"item_aghanims_shard",
	"item_aeon_disk",
	"item_sheepstick",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_hurricane_pike",
	"item_null_talisman",

	"item_black_king_bar",
	"item_magic_wand",

	"item_travel_boots",
	"item_arcane_boots",

	"item_force_staff",
	"item_null_talisman",

	"item_sheepstick",
	"item_magic_wand",

	"item_sheepstick",
	"item_blood_grenade",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mage' }, {} end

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

npc_dota_hero_oracle

"Ability1"		"oracle_fortunes_end"
"Ability2"		"oracle_fates_edict"
"Ability3"		"oracle_purifying_flames"
"Ability4"		"oracle_rain_of_destiny"
"Ability5"		"generic_hidden"
"Ability6"		"oracle_false_promise"
"Ability10"		"special_bonus_unique_oracle_2"
"Ability11"		"special_bonus_intelligence_12"
"Ability12"		"special_bonus_unique_oracle_9"
"Ability13"		"special_bonus_unique_oracle_5"
"Ability14"		"special_bonus_unique_oracle_6"
"Ability15"		"special_bonus_unique_oracle_8"
"Ability16"		"special_bonus_unique_oracle_7"
"Ability17"		"special_bonus_unique_oracle"

modifier_oracle_fortunes_end_channel_target
modifier_oracle_fortunes_end_purge
modifier_oracle_fates_edict
modifier_oracle_purifying_flames
modifier_oracle_false_promise_timer
modifier_oracle_false_promise_invis
modifier_oracle_false_promise

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local abilityD = bot:GetAbilityByName( sAbilityList[4] )

local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castETarget
local castRDesire, castRTarget
local castDDesire, castDTarget

local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local aetherRange = 0
local qChannelStartTime = 0
local qChannelTarget = nil
local qChannelMode = nil -- "farm" (instant release for AoE/E-purge) or "hero" (short root + mid-flight E combo)

function X.SkillsComplement()

	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	abilityD = bot:GetAbilityByName( sAbilityList[4] )

	-- Early-release controller for Fortune's End (Q) channel:
	-- Channeling Q does NOT increase its AoE damage or dispel—only root duration!
	-- Release immediately when farming/waveclearing (zero 2.5s stall), and against heroes
	-- either release into mid-flight E purge combo or abort early on lethal threat.
	if bot:IsAlive() and not bot:IsStunned() and not bot:IsHexed() and not bot:IsSilenced() and bot:IsChanneling() then
		local activeAb = bot:GetCurrentActiveAbility()
		if activeAb ~= nil and not activeAb:IsNull() and activeAb:GetName() == "oracle_fortunes_end" then
			local elapsed = DotaTime() - qChannelStartTime
			if qChannelMode == "farm" and elapsed >= 0.05 then
				qChannelMode = nil
				if J.IsValid( qChannelTarget ) and qChannelTarget:IsAlive() then
					bot:Action_AttackUnit( qChannelTarget, true )
				else
					bot:Action_MoveToLocation( bot:GetLocation() )
				end
				return
			elseif qChannelMode == "hero" and elapsed >= 0.30 then
				local aetherNow = J.IsItemAvailable( "item_aether_lens" )
				local bonusRange = (aetherNow ~= nil) and 200 or 0
				local curHP = bot:GetHealth() / math.max( 1, bot:GetMaxHealth() )
				if J.IsValidHero( qChannelTarget )
					and J.CanCastAbility( abilityE )
					and J.CanCastOnNonMagicImmune( qChannelTarget )
				then
					local dTarget = GetUnitToUnitDistance( bot, qChannelTarget )
					local eRange = abilityE:GetCastRange() + bonusRange
					local qRange = abilityQ:GetCastRange() + bonusRange
					-- At >= 360u, releasing Q directly into E lets instant E land BEFORE Q's 1000-speed
					-- projectile arrives, so Q immediately purges E's heal while rooting!
					if dTarget >= 360 and dTarget <= eRange
						and ( elapsed >= 0.65 or dTarget >= qRange - 140 or curHP < 0.35 )
					then
						qChannelMode = nil
						bot:Action_UseAbilityOnEntity( abilityE, qChannelTarget )
						return
					end
				end
				if curHP < 0.25 and bot:WasRecentlyDamagedByAnyHero( 1.0 ) then
					qChannelMode = nil
					bot:Action_MoveToLocation( bot:GetLocation() )
					return
				end
			end
		end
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
--	if talent3:IsTrained() then aetherRange = aetherRange + talent3:GetSpecialValueInt( "value" ) end

	castRDesire, castRTarget, sMotive = X.ConsiderR()
	if ( castRDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityR, castRTarget )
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

	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, false )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return
	end

	local qMode
	castQDesire, castQTarget, sMotive, qMode = X.ConsiderQ()
	if ( castQDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		qChannelStartTime = DotaTime()
		qChannelTarget = castQTarget
		qChannelMode = qMode or "hero"
		bot:ActionQueue_UseAbilityOnEntity( abilityQ, castQTarget )
		return
	end
	
	castDDesire, castDTarget, sMotive = X.ConsiderD()
	if ( castDDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityD, castDTarget )
		return
	end

end




function X.ConsiderD()


	if (abilityD == nil or abilityD:IsNull() or not abilityD:IsTrained()) or not J.CanCastAbility(abilityD) then return 0 end

	local nSkillLV = abilityD:GetLevel()
	local nCastRange = 650 + aetherRange
	local nCastPoint = abilityD:GetCastPoint()
	local nManaCost = abilityD:GetManaCost()
	local nDamage = abilityD:GetSpecialValueInt( 'damage' )
	if nDamage == 0 then nDamage = 30 end
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nRadius = abilityD:GetSpecialValueInt( 'radius' )
	if nRadius == 0 then nRadius = 650 end

	for _, ally in pairs( hAllyList )
	do
		if J.IsValidHero( ally )
			and not ally:IsIllusion()
			and ally:HasModifier( 'modifier_oracle_false_promise_timer' )
			and J.IsInRange( bot, ally, nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, ally:GetLocation(), "D-FalsePromise"..J.Chat.GetNormName( ally )
		end
	end

	if J.IsInTeamFight( bot, 1200 )
	then
		local nLocationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
		if nLocationAoE.count >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, "D-TeamFight"
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
			and ( botTarget:GetAttackTarget() ~= nil or bot:GetAttackTarget() ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), "D-Attack"..J.Chat.GetNormName( botTarget )
		end
	end


	return BOT_ACTION_DESIRE_NONE


end



function X.ConsiderQ()


	if not J.CanCastAbility(abilityQ) then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = abilityQ:GetCastRange() + aetherRange
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetSpecialValueInt( 'damage' )
	if nDamage == 0 then nDamage = 120 + 60 * ( nSkillLV - 1 ) end
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nRadius = abilityQ:GetSpecialValueInt( 'radius' )
	if nRadius == 0 then nRadius = 350 end
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local bCore = J.IsCore( bot )

	-- 1. Immediately purge Purifying Flames heal off enemy heroes (completes E -> Q burst combo)
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and npcEnemy:HasModifier( 'modifier_oracle_purifying_flames' )
		then
			return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-PurgeE:"..J.Chat.GetNormName( npcEnemy ), "hero"
		end
	end

	-- 2. Combat / Teamfight / Kill-secure on enemy heroes
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, "Q-Attack"..J.Chat.GetNormName( botTarget ), "hero"
		end
	end

	if J.IsInTeamFight( bot, 1200 )
	then
		local bestHero = nil
		local bestScore = 0
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy ) and J.CanCastOnNonMagicImmune( npcEnemy ) then
				local score = 1
				if npcEnemy:IsChanneling() then score = score + 2 end
				for _, other in pairs( nInRangeEnemyList ) do
					if other ~= npcEnemy and J.IsValidHero( other ) and GetUnitToUnitDistance( npcEnemy, other ) <= nRadius then
						score = score + 1
					end
				end
				if score > bestScore then
					bestScore = score
					bestHero = npcEnemy
				end
			end
		end
		if bestHero ~= nil then
			return BOT_ACTION_DESIRE_HIGH, bestHero, "Q-TeamFight:"..J.Chat.GetNormName( bestHero ), "hero"
		end
	end

	-- 3. Laning harass combo (when E is ready, Q -> E mid-flight purge chunks enemy laner hard)
	if J.IsLaning( bot )
		and J.CanCastAbility( abilityE )
		and bot:GetMana() >= nManaCost + abilityE:GetManaCost() + 40
		and ( ( bCore and nMP > 0.45 ) or nMP > 0.65 )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and not npcEnemy:IsInvulnerable()
				and GetUnitToUnitDistance( bot, npcEnemy ) >= 340
			then
				return BOT_ACTION_DESIRE_MODERATE, npcEnemy, "Q-LaneHarass:"..J.Chat.GetNormName( npcEnemy ), "hero"
			end
		end
	end

	-- 4. Immediately purge Purifying Flames heal off lane/neutral creeps & blast 350-radius AoE!
	--    (Completes Core Oracle's E -> Q instant farm combo with zero heal & fast channel release;
	--     during laning, Pos 4/5 supports never steal creep waves while an allied core is in lane.)
	if J.IsFarming( bot ) or J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsLaning( bot )
	then
		local bSupYieldLane = J.IsLaning( bot ) and not bCore and J.IsThereNonSelfCoreNearby( 1200 )
		if not bSupYieldLane then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
			for _, creep in pairs( nLaneCreeps ) do
				if J.IsValid( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
					and creep:HasModifier( 'modifier_oracle_purifying_flames' )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-FarmPurgeLane", "farm"
				end
			end
		end

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		for _, creep in pairs( nNeutralCreeps ) do
			if J.IsValid( creep )
				and creep:HasModifier( 'modifier_oracle_purifying_flames' )
			then
				return BOT_ACTION_DESIRE_HIGH, creep, "Q-FarmPurgeNeutral", "farm"
			end
		end
	end

	-- 5. AoE waveclear & neutral camp clear (Q deals 120-300 AoE in 350 radius on instant tap!)
	--    Trust Desire layer: once `J.IsFarming(bot)` is active, any role (Pos 1-5) is authorized
	--    to clear that uncontested wave/camp quickly with spells!
	local bFarmingMode = J.IsFarming( bot )
	if ( bFarmingMode or J.IsPushing( bot ) or J.IsDefending( bot ) )
		and ( ( ( bCore or bFarmingMode ) and nMP > 0.28 ) or ( #hAllyList <= 2 and nMP > 0.50 ) )
		and J.IsAllowedToSpam( bot, nManaCost * 0.4 )
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if #nLaneCreeps >= 2 then
			local bestCreep = nil
			local bestHits = 0
			local hasKillableRanged = false
			for _, creep in pairs( nLaneCreeps ) do
				if J.IsValid( creep ) and not creep:HasModifier( 'modifier_fountain_glyph' ) then
					local hits = 0
					local rangedKill = false
					for _, other in pairs( nLaneCreeps ) do
						if J.IsValid( other ) and GetUnitToUnitDistance( creep, other ) <= nRadius then
							hits = hits + 1
							if J.IsKeyWordUnit( 'ranged', other ) and J.WillMagicKillTarget( bot, other, nDamage, nCastPoint ) then
								rangedKill = true
							end
						end
					end
					if hits > bestHits or ( hits == bestHits and rangedKill and not hasKillableRanged ) then
						bestHits = hits
						bestCreep = creep
						hasKillableRanged = rangedKill
					end
				end
			end
			local minHits = ( ( bCore or bFarmingMode ) and nMP > 0.35 ) and 2 or 3
			if bestCreep ~= nil and ( bestHits >= minHits or ( ( bCore or bFarmingMode ) and hasKillableRanged and bestHits >= 2 ) ) then
				return BOT_ACTION_DESIRE_HIGH, bestCreep, "Q-WaveClearAoE:"..bestHits, "farm"
			end
		end

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		if #nNeutralCreeps >= 2 then
			local bestCreep = nil
			local bestHits = 0
			for _, creep in pairs( nNeutralCreeps ) do
				if J.IsValid( creep ) and not J.IsRoshan( creep ) then
					local hits = 0
					for _, other in pairs( nNeutralCreeps ) do
						if J.IsValid( other ) and GetUnitToUnitDistance( creep, other ) <= nRadius then
							hits = hits + 1
						end
					end
					if hits > bestHits then
						bestHits = hits
						bestCreep = creep
					end
				end
			end
			if bestCreep ~= nil and bestHits >= 2 then
				return BOT_ACTION_DESIRE_HIGH, bestCreep, "Q-NeutralAoE:"..bestHits, "farm"
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderW()


	if not J.CanCastAbility(abilityW) then return 0 end

	local nSkillLV = abilityW:GetLevel()
	local nCastRange = abilityW:GetCastRange() + aetherRange
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

	-- 保护承受高额魔法伤害的队友
	for _, ally in pairs( hAllyList )
	do
		if J.IsValidHero( ally )
			and not ally:IsIllusion()
			and J.IsInRange( bot, ally, nCastRange )
			and not ally:IsMagicImmune()
			and not ally:IsInvulnerable()
			and not ally:HasModifier( 'modifier_oracle_fates_edict' )
			and ally:WasRecentlyDamagedByAnyHero( 2.0 )
			and J.GetHP( ally ) < 0.75
			and ( J.IsRetreating( ally ) or J.IsDisabled( ally ) or J.GetHP( ally ) < 0.40 or not J.IsAttacking( ally ) )
		then
			local nMagicDamage = 0
			for _, npcEnemy in pairs( hEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.IsInRange( npcEnemy, ally, 1000 )
				then
					nMagicDamage = nMagicDamage + npcEnemy:GetEstimatedDamageToTarget( false, ally, 3.0, DAMAGE_TYPE_MAGICAL )
				end
			end

			if nMagicDamage > ally:GetHealth() * 0.35
			then
				return BOT_ACTION_DESIRE_HIGH, ally, "W-MagicSave"..J.Chat.GetNormName( ally )
			end
		end
	end

	if J.IsInTeamFight( bot, 900 ) and #hEnemyList >= 3
	then
		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0

		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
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

		if ( npcMostDangerousEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy, "W-Battle"..J.Chat.GetNormName( npcMostDangerousEnemy )
		end

	end

	-- 配合E技能治疗受伤队友
	if J.CanCastAbility( abilityE )
		and bot:GetMana() >= nManaCost + abilityE:GetManaCost()
	then
		for _, ally in pairs( hAllyList )
		do
			if J.IsValidHero( ally )
				and not ally:IsIllusion()
				and J.IsInRange( bot, ally, nCastRange )
				and not ally:IsMagicImmune()
				and not ally:IsInvulnerable()
				and not ally:HasModifier( 'modifier_oracle_fates_edict' )
				and not ally:HasModifier( 'modifier_fountain_aura' )
				and not ally:HasModifier( 'modifier_fountain_aura_buff' )
				and J.GetHP( ally ) < 0.65
				and ( #hEnemyList == 0 or ( J.IsRetreating( ally ) and not J.IsAttacking( ally ) ) or ( ally == bot and not J.IsAttacking( bot ) ) )
			then
				return BOT_ACTION_DESIRE_HIGH, ally, "W-Heal"..J.Chat.GetNormName( ally )
			end
		end
	end

	--撤退时缴械攻击自己的( 远程 )敌人


	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsAttacking( botTarget )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, "W-Attack"..J.Chat.GetNormName( botTarget )
		end
	end

	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderE()


	if not J.CanCastAbility(abilityE) then return 0 end

	local nSkillLV = abilityE:GetLevel()
	local nCastRange = abilityE:GetCastRange() + aetherRange
	
	if nCastRange >= 1500 then nCastRange = 1500 end
	
	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nDamage = abilityE:GetSpecialValueInt( 'damage' )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange + 50, true, BOT_MODE_NONE )

	--击杀
	for _, npcEnemy in pairs( nInRangeEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.WillMagicKillTarget( bot, npcEnemy, nDamage, nCastPoint )
		then
			return BOT_ACTION_DESIRE_HIGH, npcEnemy, "E-击杀"..J.Chat.GetNormName( npcEnemy )
		end
	end

	--治疗队友
	for _, npcAlly in pairs( hAllyList )
	do
		if J.IsValidHero( npcAlly )
			and not npcAlly:IsIllusion()
			and J.IsInRange( bot, npcAlly, nCastRange )
			and J.CanCastOnNonMagicImmune( npcAlly )
		then
			if ( npcAlly:GetMagicResist() > 0.42 or npcAlly:HasModifier( 'modifier_oracle_fates_edict' ) )
				and J.GetHP( npcAlly ) < 0.8
				and ( #hEnemyList == 0 or npcAlly:GetHealth() > 999 or npcAlly:HasModifier( 'modifier_oracle_fates_edict' ) )
				and J.GetUniqueModifierCount( npcAlly, "modifier_oracle_purifying_flames" ) < 3
			then
				return BOT_ACTION_DESIRE_HIGH, npcAlly, "E-治疗"..J.Chat.GetNormName( npcAlly )
			end
		end

		if J.IsValidHero( npcAlly )
			and not npcAlly:IsIllusion()
			and npcAlly:HasModifier( 'modifier_oracle_false_promise_timer' )
			and J.GetModifierTime( npcAlly, 'modifier_oracle_false_promise_timer' ) > 3.8
			and J.IsInRange( bot, npcAlly, nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, npcAlly, "E-支援抢救"..J.Chat.GetNormName( npcAlly )
		end


	end


	--攻击 / 团战 E -> Q 爆发连招
	if J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot, 1200 )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 50 )
			and J.CanCastOnNonMagicImmune( botTarget )
			and botTarget:GetMagicResist() < 0.6
		then
			local nProjectList = botTarget:GetIncomingTrackingProjectiles()
			for _, p in pairs( nProjectList )
			do
				if not p.is_attack
					and p.ability ~= nil
					and p.ability:GetName() == "oracle_fortunes_end"
					and GetUnitToLocationDistance( botTarget, p.location ) > 330
				then
					return BOT_ACTION_DESIRE_HIGH, botTarget, "E-弹道前进攻"..J.Chat.GetNormName( botTarget )
				end
			end

			-- If Q is ready to immediately purge E's heal, open with E -> Q burst combo!
			if J.CanCastAbility( abilityQ )
				and bot:GetMana() >= nManaCost + abilityQ:GetManaCost()
				and not botTarget:HasModifier( 'modifier_oracle_purifying_flames' )
				and J.IsInRange( bot, botTarget, abilityQ:GetCastRange() + aetherRange )
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, "E-配合Q爆发"..J.Chat.GetNormName( botTarget )
			end

			if J.WillMagicKillTarget( bot, botTarget, nDamage * 1.6, nCastPoint )
			then
				local nNearTargetAllyList = J.GetAlliesNearLoc( botTarget:GetLocation(), 550 )
				if #nNearTargetAllyList >= 2
				then
					return BOT_ACTION_DESIRE_HIGH, botTarget, "E-击杀前进攻"..J.Chat.GetNormName( botTarget )
				end
			end

		end
	end


	local bCore = J.IsCore( bot )
	local qReadyForCombo = J.CanCastAbility( abilityQ )
		and bot:GetMana() >= nManaCost + abilityQ:GetManaCost() + 45

	--对线补刀 (Secure ranged/siege/contested creeps with low-CD E;
	--         Pos 4/5 supports NEVER steal creeps during laning when an allied core is nearby!)
	if J.IsLaning( bot )
		and ( ( bCore and bot:GetMana() >= nManaCost + 70 ) or ( not bCore and nMP > 0.40 and not J.IsThereNonSelfCoreNearby( 1200 ) ) )
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange + 120, true )
		for _, creep in pairs( nLaneCreeps )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and J.WillMagicKillTarget( bot, creep, nDamage, nCastPoint )
			then
				-- Always secure ranged/siege creeps; cores also secure contested/out-of-range melee creeps
				if J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "E-对线补远程兵"
				end
				if bCore and nSkillLV >= 2 and nMP > 0.32
					and ( #hEnemyList >= 1 or GetUnitToUnitDistance( bot, creep ) > bot:GetAttackRange() + 40 )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "E-对线核心补刀"
				end
			end
		end
	end


	--推进 / 清线 / 清野 (Trust Desire layer: once in J.IsFarming(bot), ANY role Pos 1-5 uses
	--                   fast E 1-shot + E->Q AoE purge combo to clear unclaimed waves & camps!)
	local bFarmingMode = J.IsFarming( bot )
	if ( bFarmingMode or J.IsPushing( bot ) or J.IsDefending( bot ) )
		and ( ( ( bCore or bFarmingMode ) and nMP > 0.22 ) or ( #hAllyList <= 2 and nSkillLV >= 2 and nMP > 0.42 ) )
		and J.IsAllowedToSpam( bot, 25 )
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange + 200, true )
		-- Priority 1: instant 1-shot execute on any lane creep (no heal happens when E kills!)
		for _, creep in pairs( nLaneCreeps )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and J.WillMagicKillTarget( bot, creep, nDamage, nCastPoint )
			then
				if ( bCore or bFarmingMode or not J.IsThereNonSelfCoreNearby( 1000 ) )
					and ( J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep ) )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "E-补刀远程兵"
				end
				if ( bCore or bFarmingMode or nSkillLV >= 3 ) and not J.IsOtherAllysTarget( creep ) then
					return BOT_ACTION_DESIRE_HIGH, creep, "E-补刀近战兵"
				end
			end
		end

		-- Priority 2: E -> Q waveclear combo on healthy lane creep (next tick Q purges heal + AoE clears wave)
		if ( bCore or bFarmingMode or nMP > 0.55 ) and nSkillLV >= 2 and qReadyForCombo and #nLaneCreeps >= 2 then
			local bestLaneCreep = nil
			local bestLaneHP = 0
			for _, creep in pairs( nLaneCreeps ) do
				if J.IsValid( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
					and not creep:HasModifier( 'modifier_oracle_purifying_flames' )
					and GetUnitToUnitDistance( bot, creep ) <= nCastRange
					and creep:GetHealth() > bestLaneHP
				then
					bestLaneHP = creep:GetHealth()
					bestLaneCreep = creep
				end
			end
			if bestLaneCreep ~= nil then
				return BOT_ACTION_DESIRE_HIGH, bestLaneCreep, "E-清线起手配合Q"
			end
		end

		-- Priority 3: E + quick right-click finish on lane creep (kills in 1-2 attacks before heal catches up)
		if ( bCore or bFarmingMode ) and nSkillLV >= 2 and nMP > 0.30 then
			local atkDmg = bot:GetAttackDamage()
			for _, creep in pairs( nLaneCreeps ) do
				if J.IsValid( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
					and not creep:HasModifier( 'modifier_oracle_purifying_flames' )
					and GetUnitToUnitDistance( bot, creep ) <= bot:GetAttackRange() + 120
				then
					local effEDmg = nDamage * ( 1 - creep:GetMagicResist() )
					if creep:GetHealth() <= effEDmg + atkDmg * 2.0 then
						return BOT_ACTION_DESIRE_HIGH, creep, "E-补刀平A斩杀"
					end
				end
			end
		end

		-- Neutral camp farming (Trust Desire layer: any role in J.IsFarming(bot) clears fast!)
		if bCore or bFarmingMode or #hAllyList <= 1
		then
			local nCreeps = bot:GetNearbyNeutralCreeps( nCastRange + 150 )
			-- 1) Instant 1-shot execute on any neutral creep
			for _, creep in pairs( nCreeps )
			do
				if J.IsValid( creep )
					and not J.IsRoshan( creep )
					and J.WillMagicKillTarget( bot, creep, nDamage, nCastPoint )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "E-补刀野怪"
				end
			end

			-- 2) E -> Q camp nuke combo on healthiest neutral (next tick Q purges heal + deals AoE!)
			if nSkillLV >= 2 and qReadyForCombo then
				local bestNeutral = nil
				local bestNeutralHP = 0
				for _, creep in pairs( nCreeps ) do
					if J.IsValid( creep )
						and not J.IsRoshan( creep )
						and not creep:IsMagicImmune()
						and not creep:HasModifier( 'modifier_oracle_purifying_flames' )
						and GetUnitToUnitDistance( bot, creep ) <= nCastRange
						and creep:GetHealth() > bestNeutralHP
					then
						bestNeutralHP = creep:GetHealth()
						bestNeutral = creep
					end
				end
				if bestNeutral ~= nil then
					return BOT_ACTION_DESIRE_HIGH, bestNeutral, "E-清野起手配合Q"
				end
			end

			-- 3) E + 1-2 auto-attack finish on neutral (dies within ~1.5s before heal outpaces DPS)
			if nSkillLV >= 2 and ( ( bCore or bFarmingMode ) and nMP > 0.28 or nMP > 0.50 ) then
				local atkDmg = bot:GetAttackDamage()
				for _, creep in pairs( nCreeps ) do
					if J.IsValid( creep )
						and not J.IsRoshan( creep )
						and not creep:IsMagicImmune()
						and not creep:HasModifier( 'modifier_oracle_purifying_flames' )
						and GetUnitToUnitDistance( bot, creep ) <= bot:GetAttackRange() + 150
					then
						local effEDmg = nDamage * ( 1 - creep:GetMagicResist() )
						if creep:GetHealth() <= effEDmg + atkDmg * 2.2 then
							return BOT_ACTION_DESIRE_HIGH, creep, "E-野怪斩杀"
						end
					end
				end
			end
		end

	end


	return BOT_ACTION_DESIRE_NONE


end


function X.ConsiderR()


	if not J.CanCastAbility(abilityR) then return 0 end

	local nSkillLV = abilityR:GetLevel()
	local nCastRange = abilityR:GetCastRange() + aetherRange
	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()
	local nDamage = abilityR:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


	for _, ally in pairs( hAllyList )
	do
		if J.IsValidHero( ally )
			and not ally:IsIllusion()
			and not ally:HasModifier( 'modifier_oracle_false_promise_timer' )
			and J.IsInRange( bot, ally, nCastRange + 50 )
			and ally:WasRecentlyDamagedByAnyHero( 2.0 )
			and J.GetHP( ally ) < 0.55
		then
			if J.IsRetreating( ally )
				and ( ally ~= bot or nHP < 0.25 )
			then
				return BOT_ACTION_DESIRE_HIGH, ally, "R-protect"..J.Chat.GetNormName( ally )
			end

			if J.IsGoingOnSomeone( ally ) and J.GetHP( ally ) < 0.3
			then
				local allyTarget = J.GetProperTarget( ally )
				if J.IsValidHero( allyTarget )
					and J.IsInRange( ally, allyTarget, 600 )
				then
					return BOT_ACTION_DESIRE_HIGH, ally, "R-support"..J.Chat.GetNormName( ally )
				end
			end

			if not ally:IsBot()
				and ally:GetAttackTarget() ~= nil
				and ally:GetAttackTarget():IsHero()
				and #hEnemyList >= 2
				and ( J.IsGoingOnSomeone( bot ) or J.IsGoingOnSomeone( ally ) )
			then
				return BOT_ACTION_DESIRE_HIGH, ally, "R-ally"..J.Chat.GetNormName( ally )
			end
		end
	end


	return BOT_ACTION_DESIRE_NONE


end


return X
-- dota2jmz@163.com QQ:2462331592..




