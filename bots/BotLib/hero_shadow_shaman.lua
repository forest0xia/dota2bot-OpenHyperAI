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
	{--pos1,2,3 (Core)
		['t25'] = {10, 0},
		['t20'] = {0, 10},
		['t15'] = {10, 0},
		['t10'] = {10, 0},
	},
	{--pos4,5 (Support)
		['t25'] = {10, 0},
		['t20'] = {0, 10},
		['t15'] = {10, 0},
		['t10'] = {10, 0},
	},
}

local tAllAbilityBuildList = {
	{1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},--pos1,2,3 (Core: max Q -> W -> E)
	{1,3,2,3,1,6,3,2,3,2,6,2,1,1,6},--pos4,5 (Support: early Hex/Shackles disable scaling)
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_4" or sRole == "pos_5"
then
	nAbilityBuildList = tAllAbilityBuildList[2]
	nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList[2] )
else
	nAbilityBuildList = tAllAbilityBuildList[1]
	nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList[1] )
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_blink",--
	"item_aether_lens",--
	"item_aghanims_shard",
	"item_glimmer_cape",--
	"item_ultimate_scepter",
	"item_guardian_greaves",--
	"item_black_king_bar",--
	"item_ultimate_scepter_2",
	"item_refresher",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_blood_grenade",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_blink",--
	"item_aghanims_shard",
	"item_force_staff",--
	"item_ultimate_scepter",
	"item_boots_of_bearing",--
	"item_aether_lens",--
	"item_ultimate_scepter_2",
	"item_refresher",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
	"item_crystal_maiden_outfit",
	"item_blink",--
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_black_king_bar",--
	"item_cyclone",
	"item_travel_boots",
	"item_sheepstick",--
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_refresher",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_circlet",
	"item_mantle",

	"item_bottle",
	"item_magic_wand",
	"item_null_talisman",
	"item_arcane_boots",
	"item_blink",--
	"item_aether_lens",--
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_black_king_bar",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_refresher",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_circlet",
	"item_gauntlets",

	"item_magic_wand",
	"item_bracer",
	"item_arcane_boots",
	"item_blink",--
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_black_king_bar",--
	"item_shivas_guard",--
	"item_octarine_core",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_refresher",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_blink",
	"item_magic_wand",

	"item_ultimate_scepter",
	"item_bottle",

	"item_black_king_bar",
	"item_null_talisman",

	"item_black_king_bar",
	"item_bracer",

	"item_travel_boots",
	"item_arcane_boots",
}


if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

--[[

npc_dota_hero_shadow_shaman

"Ability1"		"shadow_shaman_ether_shock"
"Ability2"		"shadow_shaman_voodoo"
"Ability3"		"shadow_shaman_shackles"
"Ability4"		"generic_hidden"
"Ability5"		"generic_hidden"
"Ability6"		"shadow_shaman_mass_serpent_ward"
"Ability10"		"special_bonus_hp_200"
"Ability11"		"special_bonus_exp_boost_20"
"Ability12"		"special_bonus_cast_range_125"
"Ability13"		"special_bonus_unique_shadow_shaman_5"
"Ability14"		"special_bonus_unique_shadow_shaman_2"
"Ability15"		"special_bonus_unique_shadow_shaman_1"
"Ability16"		"special_bonus_unique_shadow_shaman_3"
"Ability17"		"special_bonus_unique_shadow_shaman_4"

modifier_shadow_shaman_ethershock
modifier_shadow_shaman_voodoo
modifier_shadow_shaman_shackles
modifier_shadow_shaman_serpent_ward

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local Urnaconda = bot:GetAbilityByName( 'shadow_shaman_urnaconda' )

local castQDesire, castQTarget
local castWDesire, castWTarget
local castEDesire, castETarget
local castRDesire, castRLocation
local UrnacondaDesire, UrnacondaLocation


local nKeepMana, nMP, nHP, nLV, hEnemyList, hAllyList, botTarget, sMotive
local eChannelStartTime = 0
local eChannelTarget = nil
local bWasChannelingE = false


function X.SkillsComplement()

	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	Urnaconda = bot:GetAbilityByName( 'shadow_shaman_urnaconda' )

	-- Pre-lockout early-cancel controller for channeled Shackles (E):
	-- Must run before J.CanNotUseAbility(bot), which returns true while bot:IsChanneling().
	local bChannelingE = false
	if bot:IsAlive() and not bot:IsStunned() and not bot:IsHexed() and not bot:IsNightmared() and bot:IsChanneling() then
		local activeAb = bot:GetCurrentActiveAbility()
		if activeAb ~= nil and not activeAb:IsNull() and activeAb:GetName() == "shadow_shaman_shackles" then
			bChannelingE = true
			if not bWasChannelingE then
				eChannelStartTime = DotaTime()
				bWasChannelingE = true
			end

			local elapsed = DotaTime() - eChannelStartTime
			local curHP = bot:GetHealth() / math.max( 1, bot:GetMaxHealth() )

			-- Hold channel for at least 0.25s to prevent instant tick-1 self-interrupt loops
			if elapsed >= 0.25 then
				-- Cancel if the shackled target becomes null, dead, or invulnerable (avoid CanBeSeen() so Glimmered targets stay shackled)
				if eChannelTarget ~= nil
					and ( eChannelTarget:IsNull() or not eChannelTarget:IsAlive() or eChannelTarget:IsInvulnerable() )
				then
					bWasChannelingE = false
					eChannelStartTime = 0
					eChannelTarget = nil
					bot:Action_MoveToLocation( bot:GetLocation() )
					return
				end

				-- Safety abort below 25% HP only when a different non-disabled enemy hero is actively damaging Shadow Shaman
				if curHP < 0.25 then
					local nThreatEnemies = J.GetNearbyHeroes( bot, 1000, true, BOT_MODE_NONE )
					for _, otherEnemy in pairs( nThreatEnemies ) do
						if J.IsValidHero( otherEnemy )
							and otherEnemy ~= eChannelTarget
							and not J.IsDisabled( otherEnemy )
							and bot:WasRecentlyDamagedByHero( otherEnemy, 1.0 )
						then
							bWasChannelingE = false
							eChannelStartTime = 0
							eChannelTarget = nil
							bot:Action_MoveToLocation( bot:GetLocation() )
							return
						end
					end
				end

				if not bot:IsSilenced() then
					-- Cancel into Ether Shock (Q) for an urgent lethal kill
					if J.CanCastAbility( abilityQ ) then
						local nQRange = J.GetProperCastRange( false, bot, abilityQ:GetCastRange() )
						local nQDamage = abilityQ:GetSpecialValueInt( "damage" )
						local nQCastPoint = abilityQ:GetCastPoint()
						local nQEnemies = J.GetNearbyHeroes( bot, nQRange, true, BOT_MODE_NONE )
						for _, npcEnemy in pairs( nQEnemies ) do
							if J.IsValidHero( npcEnemy )
								and J.CanCastOnNonMagicImmune( npcEnemy )
								and J.CanCastOnTargetAdvanced( npcEnemy )
								and J.WillMagicKillTarget( bot, npcEnemy, nQDamage, nQCastPoint )
							then
								bWasChannelingE = false
								eChannelStartTime = 0
								eChannelTarget = nil
								bot:Action_UseAbilityOnEntity( abilityQ, npcEnemy )
								return
							end
						end
					end

					-- Cancel into Hex (W) for an urgent channel interrupt or defensive self-peel
					if J.CanCastAbility( abilityW ) then
						local nWRange = J.GetProperCastRange( false, bot, abilityW:GetCastRange() )
						local nWEnemies = J.GetNearbyHeroes( bot, nWRange, true, BOT_MODE_NONE )
						for _, npcEnemy in pairs( nWEnemies ) do
							if J.IsValidHero( npcEnemy )
								and npcEnemy ~= eChannelTarget
								and J.CanCastOnNonMagicImmune( npcEnemy )
								and J.CanCastOnTargetAdvanced( npcEnemy )
								and ( npcEnemy:IsChanneling()
									or ( curHP < 0.40 and bot:WasRecentlyDamagedByHero( npcEnemy, 1.5 ) and not J.IsDisabled( npcEnemy ) ) )
							then
								bWasChannelingE = false
								eChannelStartTime = 0
								eChannelTarget = nil
								bot:Action_UseAbilityOnEntity( abilityW, npcEnemy )
								return
							end
						end
					end
				end
			end
		end
	end

	if not bChannelingE and bWasChannelingE then
		bWasChannelingE = false
		eChannelStartTime = 0
		eChannelTarget = nil
	end

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	nKeepMana = 400
	nLV = bot:GetLevel()
	nMP = bot:GetMana()/bot:GetMaxMana()
	nHP = bot:GetHealth()/bot:GetMaxHealth()
	botTarget = J.GetProperTarget( bot )
	hEnemyList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
	hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 1600 )


	castWDesire, castWTarget, sMotive = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnEntity( abilityW, castWTarget )
		return
	end


	castRDesire, castRLocation, sMotive = X.ConsiderR()
	if ( castRDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRLocation )
		return

	end


	UrnacondaDesire, UrnacondaLocation, sMotive = X.ConsiderUrnaconda()
	if ( UrnacondaDesire > 0 )
	then
		J.SetReportMotive( bDebugMode, sMotive )

		J.SetQueuePtToINT( bot, true )

		bot:ActionQueue_UseAbilityOnLocation( Urnaconda, UrnacondaLocation )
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

		eChannelTarget = castETarget
		eChannelStartTime = 0
		bWasChannelingE = false
		bot:ActionQueue_UseAbilityOnEntity( abilityE, castETarget )
		return
	end


end


function X.ConsiderQ()


	if not J.CanCastAbility(abilityQ) then return 0 end

	local nSkillLV = abilityQ:GetLevel()
	local nCastRange = J.GetProperCastRange( false, bot, abilityQ:GetCastRange() )
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()
	local nDamage = abilityQ:GetSpecialValueInt( "damage" )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local nInBonusEnemyList = J.GetNearbyHeroes(bot, nCastRange + 220, true, BOT_MODE_NONE )


	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValid( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and J.WillMagicKillTarget( bot, npcEnemy, nDamage, nCastPoint )
		then
			return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'Q-kill'..J.Chat.GetNormName( npcEnemy )
		end
	end


	if J.IsInTeamFight( bot, 1200 ) and nLV >= 5
	then
		local nWeakestEnemy = nil
		local nWeakestEnemyHealth = 9999

		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				local npcEnemyHealth = npcEnemy:GetHealth()
				if ( npcEnemyHealth < nWeakestEnemyHealth )
				then
					nWeakestEnemyHealth = npcEnemyHealth
					nWeakestEnemy = npcEnemy
				end
			end
		end

		if ( nWeakestEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, nWeakestEnemy, "Q-Battle-Weakest:"..J.Chat.GetNormName( nWeakestEnemy )
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
		then
			if nSkillLV >= 2 or nMP > 0.7 or J.GetHP( botTarget ) < 0.5 or nHP < 0.4
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, 'Q-attack:'..J.Chat.GetNormName( botTarget )
			end
		end
	end


	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and ( bot:WasRecentlyDamagedByHero( npcEnemy, 4.0 )
						or nMP > 0.68
						or GetUnitToUnitDistance( bot, npcEnemy ) <= 400 )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and bot:IsFacingLocation( npcEnemy:GetLocation(), 30 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-Retreat:"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	if J.IsLaning( bot )
	then
		if nMP > 0.5
		then
			for _, npcEnemy in pairs( nInRangeEnemyList )
			do
				if J.IsValid( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and J.GetAttackEnemysAllyCreepCount( npcEnemy, 1400 ) >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, "Q-Laning:"..J.Chat.GetNormName( npcEnemy )
				end
			end
		end

		
		if J.IsCore( bot ) or not J.IsThereNonSelfCoreNearby( 1200 ) then
			local nEnemyCreeps = bot:GetNearbyLaneCreeps( 800, true )
			if nEnemyCreeps ~= nil then
				for _, creep in pairs( nEnemyCreeps )
				do
					if J.IsValid( creep )
						and not creep:HasModifier( 'modifier_fountain_glyph' )
						and not J.IsAllysTarget( creep )
					then
						if ( J.IsKeyWordUnit( 'ranged', creep )
							or J.IsKeyWordUnit( 'siege', creep )
							or J.IsKeyWordUnit( 'flagbearer', creep ) )
							and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
						then
							return BOT_ACTION_DESIRE_HIGH, creep, "Q-LaneRanged"
						end

						if J.IsKeyWordUnit( 'melee', creep )
							and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
						then
							if J.IsCore( bot )
								and ( nMP > 0.40 or bot:GetMana() > nManaCost + 120 )
								and ( #nInBonusEnemyList >= 1 or J.GetAroundTargetEnemyUnitCount( creep, 380 ) >= 2 )
							then
								return BOT_ACTION_DESIRE_HIGH, creep, "Q-LaneCoreMelee"
							end

							if bot:GetMana() > 320
								and not J.WillKillTarget( creep, nDamage * 0.5, nDamageType, nCastPoint )
							then
								return BOT_ACTION_DESIRE_HIGH, creep, "Q-LaneMelee"
							end
						end
					end
				end
			end
		end
	end


	if ( J.IsPushing( bot ) or J.IsDefending( bot ) )
		and J.IsAllowedToSpam( bot, nManaCost )
		and #hAllyList <= 3
	then
		local nEnemyCreeps = bot:GetNearbyLaneCreeps( math.min( nCastRange + 300, 1600 ), true )
		local nAllyCreeps = bot:GetNearbyLaneCreeps( 888, false )

		if nEnemyCreeps ~= nil and nAllyCreeps ~= nil then
			for _, creep in pairs( nEnemyCreeps )
			do
				if J.IsValid( creep )
					and not creep:HasModifier( "modifier_fountain_glyph" )
					and J.IsInRange( creep, bot, nCastRange )
				then

					if ( #nAllyCreeps == 0 or J.GetAroundTargetEnemyUnitCount( creep, 380 ) >= 2 )
						and #nEnemyCreeps >= 3
					then
						return BOT_ACTION_DESIRE_HIGH, creep, "Q-PushAoe"
					end

					if ( J.IsKeyWordUnit( 'ranged', creep )
						or J.IsKeyWordUnit( 'siege', creep )
						or J.IsKeyWordUnit( 'flagbearer', creep ) )
						and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
					then
						return BOT_ACTION_DESIRE_HIGH, creep, "Q-PushRanged"
					end

					if J.IsKeyWordUnit( 'melee', creep )
						and J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint )
						and ( J.GetAroundTargetEnemyUnitCount( creep, 380 ) >= 2 or nMP > 0.7 )
					then
						return BOT_ACTION_DESIRE_HIGH, creep, "Q-PushMelee"
					end

				end
			end
		end

	end


	-- Farming: trust Desire-layer authorization for positions 1-5 (no J.IsCore ban)
	if J.IsFarming( bot )
		and J.IsAllowedToSpam( bot, nManaCost )
	then
		local nFarmRange = math.min( nCastRange + 200, 1600 )
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nFarmRange, true )
		if nLaneCreeps ~= nil and #nLaneCreeps >= 1 then
			for _, creep in pairs( nLaneCreeps ) do
				if J.IsValid( creep )
					and not creep:HasModifier( "modifier_fountain_glyph" )
					and J.IsInRange( bot, creep, nCastRange )
					and ( #nLaneCreeps >= 2
						or J.WillKillTarget( creep, nDamage, nDamageType, nCastPoint ) )
				then
					return BOT_ACTION_DESIRE_HIGH, creep, "Q-FarmLane:"..( #nLaneCreeps )
				end
			end
		end

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nFarmRange )
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 then
			local targetCreep = nil
			local bestScore = -1
			for _, creep in pairs( nNeutralCreeps ) do
				if J.IsValid( creep )
					and J.IsInRange( bot, creep, nCastRange )
					and J.CanBeAttacked( creep )
					and J.CanCastOnNonMagicImmune( creep )
				then
					local nCluster = J.GetAroundTargetEnemyUnitCount( creep, 350 )
					local score = nCluster * 1000 + creep:GetHealth()
					if score > bestScore then
						bestScore = score
						targetCreep = creep
					end
				end
			end

			if targetCreep ~= nil
				and ( #nNeutralCreeps >= 2
					or ( nMP >= 0.45 and targetCreep:GetHealth() >= nDamage * 0.75 ) )
			then
				return BOT_ACTION_DESIRE_HIGH, targetCreep, "Q-Farm:"..( #nNeutralCreeps )
			end
		end
	end

	if J.IsDoingRoshan(bot) then
		if J.IsRoshan( botTarget )
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.CanBeAttacked(botTarget)
		and J.IsAttacking(bot)
		and not botTarget:HasModifier('modifier_roshan_spell_block')
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, ''
		end
	end

    if J.IsDoingTormentor(bot) then
		if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, ''
		end
	end

	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderW()


	if not J.CanCastAbility(abilityW) then return 0 end

	local nSkillLV = abilityW:GetLevel()
	local nCastRange = J.GetProperCastRange( false, bot, abilityW:GetCastRange() )
	local nCastPoint = abilityW:GetCastPoint()
	local nManaCost = abilityW:GetManaCost()
	local nDamage = abilityW:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local nInBonusEnemyList = J.GetNearbyHeroes(bot, nCastRange + 240, true, BOT_MODE_NONE )



	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
		then
			if npcEnemy:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'W-Check1:'..J.Chat.GetNormName( npcEnemy )
			end

			if npcEnemy:IsCastingAbility()
				and J.IsInRange( bot, npcEnemy, nCastRange + 50 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'W-Check2:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end



	if J.IsInTeamFight( bot, 1200 )
		and ( #nInBonusEnemyList >= 2 or #hAllyList >= 3 )
	then
		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0

		for _, npcEnemy in pairs( nInBonusEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not J.IsTaunted( npcEnemy )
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
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy, 'W-Battle:'..J.Chat.GetNormName( npcMostDangerousEnemy )
		end

	end



	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 32 )
			and not J.IsDisabled( botTarget )
			and not J.IsTaunted( botTarget )
			and not botTarget:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, 'W-Attack:'..J.Chat.GetNormName( botTarget )
		end
	end



	if bot:WasRecentlyDamagedByAnyHero( 3.0 ) and nLV >= 10
		and bot:GetActiveMode() ~= BOT_MODE_RETREAT
		and #nInRangeEnemyList >= 1
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not J.IsTaunted( npcEnemy )
				and not npcEnemy:IsDisarmed()
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'W-protect'
			end
		end
	end



	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and ( bot:WasRecentlyDamagedByHero( npcEnemy, 4.0 )
						or GetUnitToUnitDistance( bot, npcEnemy ) <= 500 )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not J.IsTaunted( npcEnemy )
				and not npcEnemy:IsDisarmed()
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, "W-Retreat:"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	-- Ally-peel: Hex the closest chasing enemy hero threatening a retreating or disabled ally
	local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	for _, ally in pairs( nAllyHeroes )
	do
		if J.IsValidHero( ally )
			and ally ~= bot
			and not ally:IsIllusion()
			and ( J.IsRetreating( ally )
				or J.IsDisabled( ally )
				or ( J.GetHP( ally ) < 0.45 and ally:WasRecentlyDamagedByAnyHero( 2.0 ) ) )
		then
			local npcClosestChaser = nil
			local nClosestDist = 99999
			for _, npcEnemy in pairs( nInBonusEnemyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange + 100 )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and not J.IsDisabled( npcEnemy )
					and not J.IsTaunted( npcEnemy )
					and not npcEnemy:IsDisarmed()
					and not J.IsSuspiciousIllusion( npcEnemy )
					and ( ally:WasRecentlyDamagedByHero( npcEnemy, 2.5 )
						or npcEnemy:GetAttackTarget() == ally
						or ( J.IsInRange( npcEnemy, ally, 550 ) and npcEnemy:IsFacingLocation( ally:GetLocation(), 35 ) ) )
				then
					local nDist = GetUnitToUnitDistance( ally, npcEnemy )
					if nDist < nClosestDist then
						nClosestDist = nDist
						npcClosestChaser = npcEnemy
					end
				end
			end

			if npcClosestChaser ~= nil then
				return BOT_ACTION_DESIRE_HIGH, npcClosestChaser, "W-PeelAlly:"..J.Chat.GetNormName( ally )
			end
		end
	end


	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderE()


	if not J.CanCastAbility(abilityE) then return 0 end

	local nSkillLV = abilityE:GetLevel()
	local nCastRange = J.GetProperCastRange( false, bot, abilityE:GetCastRange() )
	local nCastPoint = abilityE:GetCastPoint()
	local nManaCost = abilityE:GetManaCost()
	local nDamage = abilityE:GetSpecialValueInt( 'total_damage' )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local nInBonusEnemyList = J.GetNearbyHeroes(bot, nCastRange + 240, true, BOT_MODE_NONE )


	for _, npcEnemy in pairs( nInBonusEnemyList )
	do
		if J.IsValidHero( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
			and J.CanCastOnNonMagicImmune( npcEnemy )
		then
			if npcEnemy:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'E-Check1:'..J.Chat.GetNormName( npcEnemy )
			end

			if #hAllyList >= 2
				and npcEnemy:IsCastingAbility()
				and J.IsInRange( bot, npcEnemy, nCastRange + 30 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'E-Check2:'..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	if J.IsInTeamFight( bot, 1200 ) and nLV >= 5
	then
		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0

		for _, npcEnemy in pairs( nInBonusEnemyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not J.IsTaunted( npcEnemy )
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
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy, 'E-Battle:'..J.Chat.GetNormName( npcMostDangerousEnemy )
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 30 )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
			and not J.IsDisabled( botTarget )
			and not J.IsTaunted( botTarget )
			and not botTarget:IsDisarmed()
		then
			if nSkillLV >= 2 or nMP > 0.68 or J.GetHP( botTarget ) < 0.35 or nHP < 0.28
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, "E-Attack:"..J.Chat.GetNormName( botTarget )
			end
		end
	end


	if J.IsRetreating( bot )
		and nSkillLV >= 3
		and #hEnemyList == 1
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not J.IsDisabled( npcEnemy )
				and not J.IsTaunted( npcEnemy )
				and not npcEnemy:IsDisarmed()
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, "E-Retreat:"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end


	-- Ally-peel: Shackle the closest chasing enemy hero threatening a retreating or disabled ally
	if nHP > 0.25 then
		local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
		for _, ally in pairs( nAllyHeroes )
		do
			if J.IsValidHero( ally )
				and ally ~= bot
				and not ally:IsIllusion()
				and ( J.IsRetreating( ally )
					or J.IsDisabled( ally )
					or ( J.GetHP( ally ) < 0.45 and ally:WasRecentlyDamagedByAnyHero( 2.0 ) ) )
			then
				local npcClosestChaser = nil
				local nClosestDist = 99999
				for _, npcEnemy in pairs( nInBonusEnemyList )
				do
					if J.IsValidHero( npcEnemy )
						and J.IsInRange( bot, npcEnemy, nCastRange + 60 )
						and J.CanCastOnNonMagicImmune( npcEnemy )
						and J.CanCastOnTargetAdvanced( npcEnemy )
						and not J.IsDisabled( npcEnemy )
						and not J.IsTaunted( npcEnemy )
						and not npcEnemy:IsDisarmed()
						and not J.IsSuspiciousIllusion( npcEnemy )
						and ( ally:WasRecentlyDamagedByHero( npcEnemy, 2.5 )
							or npcEnemy:GetAttackTarget() == ally
							or ( J.IsInRange( npcEnemy, ally, 550 ) and npcEnemy:IsFacingLocation( ally:GetLocation(), 35 ) ) )
					then
						local nDist = GetUnitToUnitDistance( ally, npcEnemy )
						if nDist < nClosestDist then
							nClosestDist = nDist
							npcClosestChaser = npcEnemy
						end
					end
				end

				if npcClosestChaser ~= nil then
					return BOT_ACTION_DESIRE_HIGH, npcClosestChaser, "E-PeelAlly:"..J.Chat.GetNormName( ally )
				end
			end
		end
	end


	if bot:GetActiveMode() == BOT_MODE_ROSHAN
		and bot:GetMana() >= 800
	then
		if J.IsRoshan( botTarget )
			and J.GetHP( botTarget ) > 0.2
			and J.IsInRange( bot, botTarget, nCastRange + 100 )
			and not J.IsDisabled( botTarget )
			and not botTarget:IsDisarmed()
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, "E-Roshan"
		end
	end


	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderR()


	if not J.CanCastAbility(abilityR) then return 0 end

	local nSkillLV = abilityR:GetLevel()
	local nCastRange = J.GetProperCastRange( false, bot, abilityR:GetCastRange() )
	local nRadius = abilityR:GetSpecialValueInt( 'spawn_radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 150 end
	local nCastPoint = abilityR:GetCastPoint()
	local nManaCost = abilityR:GetManaCost()
	local nDamage = abilityR:GetAbilityDamage()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nInRangeEnemyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
	local targetLocation = nil

	if J.IsGoingOnSomeone( bot )
	then
		local nAoeLoc = J.GetAoeEnemyHeroLocation( bot, nCastRange + 100, nRadius, 2 )
		if nAoeLoc ~= nil
		then
			targetLocation = nAoeLoc
			return BOT_ACTION_DESIRE_HIGH, targetLocation, 'R-Aoe'
		end

		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnMagicImmune( botTarget )
			and botTarget:GetHealth() > bot:GetAttackDamage() * 3
		then
			targetLocation = botTarget:GetExtrapolatedLocation( nCastPoint )
			return BOT_ACTION_DESIRE_HIGH, targetLocation, "R-Attack:"..J.Chat.GetNormName( botTarget )
		end
	end


	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nInRangeEnemyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnMagicImmune( npcEnemy )
				and bot:WasRecentlyDamagedByHero( npcEnemy, 3.0 )
			then
				targetLocation = npcEnemy:GetExtrapolatedLocation( nCastPoint )
				return BOT_ACTION_DESIRE_HIGH, targetLocation, "R-Retreat:"..J.Chat.GetNormName( npcEnemy )
			end
		end
	end

	if J.IsPushing( bot )
	then
		local nTowerList = bot:GetNearbyTowers( 1100, true )
		local nBarrackList = bot:GetNearbyBarracks( 1100, true )
		local nEnemyAcient = GetAncient( GetOpposingTeam() )
		local hBuildingList = {
			nTowerList[1],
			nBarrackList[1],
			nEnemyAcient, 
		}

		for _, nBuilding in pairs( hBuildingList )
		do
			if J.IsValidBuilding( nBuilding )
				and J.IsInRange( bot, nBuilding, nCastRange + 500 )
				and not nBuilding:HasModifier( 'modifier_fountain_glyph' )
				and not nBuilding:HasModifier( 'modifier_invulnerable' )
				and not nBuilding:HasModifier( 'modifier_backdoor_protection' )
			then
				targetLocation = J.GetUnitTowardDistanceLocation( nBuilding, bot, 240 )
				if GetUnitToLocationDistance( bot, targetLocation ) < 180
				then
					targetLocation = J.GetUnitTowardDistanceLocation( bot, nBuilding, 240 )
				end
				if targetLocation ~= nil
				then
					return BOT_ACTION_DESIRE_HIGH, targetLocation, "R-Pushing"
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE


end

function X.ConsiderUrnaconda()

	if not J.CanCastAbility( Urnaconda ) then return BOT_ACTION_DESIRE_NONE end

	local nCastRange = J.GetProperCastRange( false, bot, Urnaconda:GetCastRange() )
	local nRadius = Urnaconda:GetSpecialValueInt( 'impact_radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 225 end
	local nDamage = Urnaconda:GetSpecialValueInt( 'impact_damage' )
	if nDamage == nil or nDamage <= 0 then nDamage = 275 end
	local nSpeed = Urnaconda:GetSpecialValueInt( 'speed' )
	if nSpeed == nil or nSpeed <= 0 then nSpeed = 1000 end
	local nCastPoint = Urnaconda:GetCastPoint()

	if J.IsInTeamFight( bot, 1200 )
	then
		local nLocationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0 )
		if nLocationAoE ~= nil and nLocationAoE.count >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'Urnaconda-Teamfight:'..nLocationAoE.count
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnMagicImmune( botTarget )
		then
			local fDelay = nCastPoint + GetUnitToUnitDistance( bot, botTarget ) / nSpeed
			if botTarget:GetHealth() > bot:GetAttackDamage() * 3
				or J.WillMagicKillTarget( bot, botTarget, nDamage, fDelay )
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation( fDelay ), 'Urnaconda-Attack:'..J.Chat.GetNormName( botTarget )
			end
		end
	end

	if J.IsPushing( bot )
	then
		local nBuildingRange = math.min( nCastRange + 300, 1600 )
		local nTowerList = bot:GetNearbyTowers( nBuildingRange, true )
		local nBarrackList = bot:GetNearbyBarracks( nBuildingRange, true )
		local nEnemyAncient = GetAncient( GetOpposingTeam() )
		local hBuildingList = {
			nTowerList ~= nil and nTowerList[1] or nil,
			nBarrackList ~= nil and nBarrackList[1] or nil,
			nEnemyAncient,
		}

		for _, nBuilding in pairs( hBuildingList )
		do
			if J.IsValidBuilding( nBuilding )
				and J.IsInRange( bot, nBuilding, nCastRange + 300 )
				and not nBuilding:HasModifier( 'modifier_fountain_glyph' )
				and not nBuilding:HasModifier( 'modifier_invulnerable' )
				and not nBuilding:HasModifier( 'modifier_backdoor_protection' )
			then
				local targetLocation = J.GetUnitTowardDistanceLocation( nBuilding, bot, 240 )
				if GetUnitToLocationDistance( bot, targetLocation ) < 180
				then
					targetLocation = J.GetUnitTowardDistanceLocation( bot, nBuilding, 240 )
				end
				if targetLocation ~= nil
					and GetUnitToLocationDistance( bot, targetLocation ) <= nCastRange
				then
					return BOT_ACTION_DESIRE_HIGH, targetLocation, 'Urnaconda-Pushing'
				end
			end
		end
	end

	if J.IsDoingRoshan( bot )
	then
		if J.IsRoshan( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanBeAttacked( botTarget )
			and J.IsAttacking( bot )
			and J.GetHP( botTarget ) > 0.25
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), 'Urnaconda-Roshan'
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


return X
-- dota2jmz@163.com QQ:2462331592..
