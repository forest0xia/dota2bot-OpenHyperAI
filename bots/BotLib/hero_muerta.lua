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
		['t25'] = {0, 10},
		['t20'] = {0, 10},
		['t15'] = {0, 10},
		['t10'] = {10, 0},
	},
	{--pos4,5 (Support): [1, 3, 6, 8]
		['t25'] = {10, 0}, -- [8] 2 Dead Shot Charges
		['t20'] = {10, 0}, -- [6] +20% The Calling Movement Slow
		['t15'] = {0, 10}, -- [3] The Calling +2 Additional Revenants
		['t10'] = {0, 10}, -- [1] +300 Dead Shot Cast Range
	},
}

local tAllAbilityBuildList = {
	{1,2,1,3,1,6,1,3,3,3,2,6,2,2,6},--pos1,2,3 (Core: max Q -> E -> W)
	{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos4,5 (Support: max Q -> W -> E)
}

local nAbilityBuildList
local nTalentBuildList

if sRole == 'pos_4' or sRole == 'pos_5'
then
	nAbilityBuildList = tAllAbilityBuildList[2]
	nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList[2] )
else
	nAbilityBuildList = tAllAbilityBuildList[1]
	nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList[1] )
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_magic_wand",
	"item_falcon_blade",
	"item_power_treads",
	"item_maelstrom",
	"item_dragon_lance",
	"item_black_king_bar",--
	"item_mjollnir",--
	"item_hurricane_pike",--
	"item_lesser_crit",
	"item_greater_crit",--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_satanic",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_magic_wand",
	"item_null_talisman",
	"item_power_treads",
	"item_maelstrom",
	"item_dragon_lance",
	"item_black_king_bar",--
	"item_hurricane_pike",--
	"item_mjollnir",--
	"item_lesser_crit",
	"item_greater_crit",--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_sheepstick",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_magic_wand",
	"item_bracer",
	"item_power_treads",
	"item_dragon_lance",
	"item_maelstrom",
	"item_black_king_bar",--
	"item_hurricane_pike",--
	"item_aghanims_shard",
	"item_shivas_guard",--
	"item_mjollnir",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_sheepstick",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_faerie_fire",

	"item_magic_wand",
	"item_arcane_boots",
	"item_urn_of_shadows",
	"item_glimmer_cape",--
	"item_spirit_vessel",--
	"item_aghanims_shard",
	"item_guardian_greaves",--
	"item_force_staff",--
	"item_solar_crest",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_faerie_fire",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_solar_crest",--
	"item_aghanims_shard",
	"item_boots_of_bearing",--
	"item_aeon_disk",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_black_king_bar", "item_magic_wand",
	"item_hurricane_pike", "item_bracer",
	"item_hurricane_pike", "item_null_talisman",
	"item_lesser_crit", "item_falcon_blade",
	"item_travel_boots", "item_power_treads",
	"item_aeon_disk", "item_magic_wand",
	"item_sheepstick", "item_magic_wand",
	"item_sheepstick", "item_blood_grenade",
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

npc_dota_hero_muerta

Modifier or ability names not supported as of 5.5.2024

--]]

local abilityQ = bot:GetAbilityByName( sAbilityList[1] )
local abilityW = bot:GetAbilityByName( sAbilityList[2] )
local abilityE = bot:GetAbilityByName( sAbilityList[3] )
local abilityR = bot:GetAbilityByName( sAbilityList[6] )
local abilityAS = bot:GetAbilityByName( sAbilityList[4] )

local castQDesire, castQTarget
local castWDesire, castWLocation
local castEDesire, castRDesire
local castASDesire, castASTarget

local nKeepMana = 280
local botTarget = nil

function X.SkillsComplement()

	X.ConsiderTarget()
	J.ConsiderForMkbDisassembleMask( bot )

	if J.CanNotUseAbility( bot ) or bot:IsInvisible() then return end

	-- Re-fetch ability handles each tick for safety against Aghs upgrades
	abilityQ = bot:GetAbilityByName( sAbilityList[1] )
	abilityW = bot:GetAbilityByName( sAbilityList[2] )
	abilityE = bot:GetAbilityByName( sAbilityList[3] )
	abilityR = bot:GetAbilityByName( sAbilityList[6] )
	abilityAS = bot:GetAbilityByName( sAbilityList[4] )

	-- Cache per-tick variables
	botTarget = J.GetProperTarget(bot)

    castQDesire, castQTarget = X.ConsiderQ()
    if castQDesire > 0
    then
        bot:Action_UseAbilityOnEntity(abilityQ, castQTarget)
        -- bot:Action_UseAbilityOnTree(abilityQ, castQTarget) -- dont know how to choose release angle.
        return
    end

	castRDesire = X.ConsiderR()
	if ( castRDesire > 0 )
	then
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbility( abilityR )
		return
	end

	castWDesire, castWLocation = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetQueuePtToINT( bot, false )
		bot:ActionQueue_UseAbilityOnLocation( abilityW, castWLocation )
		return
	end
	
	castEDesire = X.ConsiderE()
	if ( castEDesire > 0 )
	then
		bot:Action_ClearActions( false )
		bot:ActionQueue_UseAbility( abilityE )
		return
	end

	castASDesire, castASTarget = X.ConsiderAS()
	if ( castASDesire > 0 )
	then
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnEntity( abilityAS, castASTarget )
		return
	end


end

function X.ConsiderTarget()
	if not J.IsRunning( bot )
		or bot:HasModifier( "modifier_item_hurricane_pike_range" )
	then return end

	local nAttackRange = math.min(1600, bot:GetAttackRange() + 60)
	local nInAttackRangeWeakestEnemyHero = J.GetAttackableWeakestUnit( bot, nAttackRange, true, true )

	local npcTarget = J.GetProperTarget( bot )
	local nTargetUint = nil

	if J.IsValidHero( npcTarget )
		and GetUnitToUnitDistance( npcTarget, bot ) > nAttackRange
		and J.IsValidHero( nInAttackRangeWeakestEnemyHero )
	then
		nTargetUint = nInAttackRangeWeakestEnemyHero
		bot:SetTarget( nTargetUint )
		return
	end

end

function X.ConsiderQ()
	if not J.CanCastAbility(abilityQ) then return 0 end

	local nCastRange = J.GetProperCastRange(false, bot, abilityQ:GetCastRange())
	local nDamage = abilityQ:GetSpecialValueInt('damage')
	if nDamage == nil or nDamage <= 0 then nDamage = abilityQ:GetAbilityDamage() end
	local nCastPoint = abilityQ:GetCastPoint()
	local nManaCost = abilityQ:GetManaCost()

	local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)

	-- Interrupt channeling enemies (high priority)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero( enemyHero )
		and J.IsInRange( bot, enemyHero, nCastRange )
		and J.CanCastOnNonMagicImmune( enemyHero )
		and J.CanCastOnTargetAdvanced( enemyHero )
		and enemyHero:IsChanneling()
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero, 'Q-InterruptChannel'
		end
	end

	-- get the kill
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero( enemyHero )
		and J.IsInRange( bot, enemyHero, nCastRange )
		and J.CanCastOnNonMagicImmune( enemyHero )
		and J.CanCastOnTargetAdvanced( enemyHero )
		and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero, 'Q-Kill'
		end
	end

	-- Ally-peel: fear enemy hero attacking or chasing a low-HP nearby ally
	local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	for _, ally in pairs( nAllyHeroes )
	do
		if J.IsValidHero( ally )
			and ally ~= bot
			and not ally:IsIllusion()
			and ( J.GetHP( ally ) < 0.45 or ( J.IsRetreating( ally ) and J.GetHP( ally ) < 0.60 ) )
		then
			for _, npcEnemy in pairs( nEnemyHeroes )
			do
				if J.IsValidHero( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and not J.IsDisabled( npcEnemy )
					and not J.IsSuspiciousIllusion( npcEnemy )
					and ( ally:WasRecentlyDamagedByHero( npcEnemy, 2.0 )
						or npcEnemy:GetAttackTarget() == ally
						or ( J.IsInRange( npcEnemy, ally, 550 ) and npcEnemy:IsFacingLocation( ally:GetLocation(), 35 ) ) )
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'Q-PeelAlly'
				end
			end
		end
	end

	--进攻
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, 'Q-Attack'
		end
	end

	--撤退
	if J.IsRetreating( bot )
	then
		for _, npcEnemy in pairs( nEnemyHeroes )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and bot:WasRecentlyDamagedByHero( npcEnemy, 3.0 )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'Q-Retreat'
			end
		end
	end

	--对线补刀远程/攻城兵 (Supports yield when an allied core is nearby)
	if J.IsLaning( bot )
		and ( J.IsCore( bot ) or not J.IsThereNonSelfCoreNearby( 1200 ) )
		and J.GetMP( bot ) > 0.35
		and bot:GetMana() - nManaCost >= 100
	then
		local nLaneCreeps = bot:GetNearbyLaneCreeps( math.min( nCastRange, 1600 ), true )
		for _, creep in pairs( nLaneCreeps )
		do
			if J.IsValid( creep )
				and J.CanCastOnNonMagicImmune( creep )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and ( J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep ) )
				and J.WillMagicKillTarget( bot, creep, nDamage, nCastPoint )
			then
				return BOT_ACTION_DESIRE_HIGH, creep, 'Q-LaneLastHit'
			end
		end
	end

	--打野 / 推进 / 防守 (Trust Desire layer: pos 1-5 cast freely when mana exceeds reserve)
	if ( J.IsFarming( bot ) or J.IsPushing( bot ) or J.IsDefending( bot ) )
		and J.GetMP( bot ) > 0.30
		and bot:GetMana() - nManaCost >= 150
	then
		local nCreepRange = math.min( nCastRange, 1600 )
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCreepRange, true )
		for _, creep in pairs( nLaneCreeps )
		do
			if J.IsValid( creep )
				and J.CanCastOnNonMagicImmune( creep )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and ( J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep ) )
				and J.WillMagicKillTarget( bot, creep, nDamage, nCastPoint )
			then
				return BOT_ACTION_DESIRE_HIGH, creep, 'Q-WaveLastHit'
			end
		end

		if #nLaneCreeps >= 2
		then
			local bestLaneCreep = nil
			local bestLaneHP = 0
			for _, creep in pairs( nLaneCreeps )
			do
				if J.IsValid( creep )
					and J.CanCastOnNonMagicImmune( creep )
					and not creep:HasModifier( 'modifier_fountain_glyph' )
					and creep:GetHealth() > bestLaneHP
				then
					bestLaneHP = creep:GetHealth()
					bestLaneCreep = creep
				end
			end
			if bestLaneCreep ~= nil
			then
				return BOT_ACTION_DESIRE_HIGH, bestLaneCreep, 'Q-WaveClear'
			end
		end

		if J.IsFarming( bot )
		then
			local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCreepRange )
			local nValidNeutrals = 0
			local bHasAncient = false
			local bestNeutral = nil
			local bestNeutralHP = 0
			for _, creep in pairs( nNeutralCreeps )
			do
				if J.IsValid( creep ) and J.CanCastOnNonMagicImmune( creep )
				then
					nValidNeutrals = nValidNeutrals + 1
					if creep:IsAncientCreep() then bHasAncient = true end
					if creep:GetHealth() > bestNeutralHP
					then
						bestNeutralHP = creep:GetHealth()
						bestNeutral = creep
					end
				end
			end
			if bestNeutral ~= nil and ( nValidNeutrals >= 2 or bHasAncient )
			then
				return BOT_ACTION_DESIRE_HIGH, bestNeutral, 'Q-FarmNeutral'
			end
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderW()

	if not J.CanCastAbility(abilityW) then return 0 end

	local nCastRange = abilityW:GetCastRange()
	local nSkillLV = abilityW:GetLevel()
	local nRadius = abilityW:GetAOERadius()
	local nCastPoint = abilityW:GetCastPoint()
	local botLocation = bot:GetLocation()

	local nEnemysHeroesInSkillRange = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

	-- Interrupt channeling enemies: center The Calling silence on them
	for _, enemyHero in pairs(nEnemysHeroesInSkillRange)
	do
		if J.IsValidHero( enemyHero )
		and J.IsInRange( bot, enemyHero, nCastRange )
		and J.CanCastOnNonMagicImmune( enemyHero )
		and enemyHero:IsChanneling()
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
		end
	end

	local nCanHurtHeroLocationAoE = bot:FindAoELocation( true, true, botLocation, nCastRange, nRadius-30, 0.8, 0 )

	--对多个敌方英雄使用
	if #nEnemysHeroesInSkillRange >= 2
		and ( nCanHurtHeroLocationAoE.count ~= nil and nCanHurtHeroLocationAoE.count >= 2 )
		and bot:GetActiveMode() ~= BOT_MODE_LANING
		and ( bot:GetActiveMode() ~= BOT_MODE_RETREAT or ( bot:GetActiveMode() == BOT_MODE_RETREAT and bot:GetActiveModeDesire() < 0.6 ) )
	then
		return BOT_ACTION_DESIRE_HIGH, nCanHurtHeroLocationAoE.targetloc
	end

	-- Ally-peel: place The Calling on enemies pressuring a low-HP nearby ally
	local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	for _, ally in pairs( nAllyHeroes )
	do
		if J.IsValidHero( ally )
			and ally ~= bot
			and not ally:IsIllusion()
			and ( J.GetHP( ally ) < 0.45 or ( J.IsRetreating( ally ) and J.GetHP( ally ) < 0.60 ) )
		then
			for _, npcEnemy in pairs( nEnemysHeroesInSkillRange )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and not J.IsSuspiciousIllusion( npcEnemy )
					and ( ally:WasRecentlyDamagedByHero( npcEnemy, 2.0 )
						or npcEnemy:GetAttackTarget() == ally
						or ( J.IsInRange( npcEnemy, ally, 550 ) and npcEnemy:IsFacingLocation( ally:GetLocation(), 35 ) ) )
				then
					local nCastLocation = ( ally:GetLocation() + npcEnemy:GetLocation() ) / 2
					if GetUnitToLocationDistance( bot, nCastLocation ) > nCastRange
					then
						nCastLocation = npcEnemy:GetLocation()
					end
					return BOT_ACTION_DESIRE_HIGH, nCastLocation
				end
			end
		end
	end

	--对当前目标英雄使用
	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
			and ( nSkillLV >= 3 or bot:GetMana() >= nKeepMana )
		then

			if botTarget:IsFacingLocation( J.GetEnemyFountain(), 30 )
				and J.GetHP( botTarget ) < 0.4
				and J.IsRunning( botTarget )
			then
				--追击减速当前目标
				for i=0, 800, 200
				do
					local nCastLocation = J.GetLocationTowardDistanceLocation( botTarget, J.GetEnemyFountain(), nRadius + 800 - i )
					if GetUnitToLocationDistance( bot, nCastLocation ) <= nCastRange
					then
						return BOT_ACTION_DESIRE_HIGH, nCastLocation
					end
				end
			end

			--对当前目标使用技能
			local npcTargetLocInFuture = J.GetCorrectLoc( botTarget, nCastPoint + 1.8 )
			if J.GetLocationToLocationDistance( botTarget:GetLocation(), npcTargetLocInFuture ) > 300
				and botTarget:GetMovementDirectionStability() > 0.4
				and GetUnitToLocationDistance( bot, npcTargetLocInFuture ) <= nCastRange
			then
				return BOT_ACTION_DESIRE_HIGH, npcTargetLocInFuture
			end

			--近处预测将到近处来的目标
			local castDistance = GetUnitToUnitDistance( bot, botTarget )
			if botTarget:IsFacingLocation( botLocation, 30 ) and J.IsMoving( botTarget )
			then
				if castDistance > 400
				then
					castDistance = castDistance - 200
				end
				return BOT_ACTION_DESIRE_HIGH, J.GetUnitTowardDistanceLocation( bot, botTarget, castDistance )
			end

			--远处预测将到远处去的目标
			if bot:IsFacingLocation( botTarget:GetLocation(), 30 )
			then
				if castDistance <= nCastRange - 200
				then
					castDistance = math.min( castDistance + 200, nCastRange )
				else
					castDistance = nCastRange
				end
				return BOT_ACTION_DESIRE_HIGH, J.GetUnitTowardDistanceLocation( bot, botTarget, castDistance )
			end

			--目标位置无规律
			return BOT_ACTION_DESIRE_HIGH, J.GetLocationTowardDistanceLocation( botTarget, J.GetEnemyFountain(), nRadius/2 )

		end
	end

	--撤退时
	if J.IsRetreating( bot )
		and not bot:IsInvisible()
	then
		local nCanHurtHeroLocationAoENearby = bot:FindAoELocation( true, true, botLocation, math.max( 150, nCastRange - 400 ), nRadius, 1.5, 0 )
		if nCanHurtHeroLocationAoENearby.count >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nCanHurtHeroLocationAoENearby.targetloc
		end

		if bot:GetActiveModeDesire() > 0.8
		then
			local nEnemyNearby = J.GetNearbyHeroes(bot, 800, true, BOT_MODE_NONE )
			for _, npcEnemy in pairs( nEnemyNearby )
			do
				if J.IsValid( npcEnemy )
					and bot:WasRecentlyDamagedByHero( npcEnemy, 2.0 )
					and J.CanCastOnNonMagicImmune( npcEnemy )
				then
					local nCastLocation = ( botLocation + npcEnemy:GetLocation() )/2
                    --对特定位置使用技能
                    return BOT_ACTION_DESIRE_HIGH, nCastLocation
				end
			end
		end
	end

	--打野 / 清线 (Trust Desire layer: pos 1-5 cast on 3+ neutral/lane creeps or 2+ ancients)
	if J.IsFarming( bot )
		and J.GetMP( bot ) > 0.35
		and bot:GetMana() >= nKeepMana
	then
		local nFarmRange = math.min( nCastRange, 1000 )
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nFarmRange )
		local nAncientCount = 0
		for _, creep in pairs( nNeutralCreeps )
		do
			if J.IsValid( creep ) and creep:IsAncientCreep()
			then
				nAncientCount = nAncientCount + 1
			end
		end

		if #nNeutralCreeps >= 3 or nAncientCount >= 2
		then
			local nAoE = bot:FindAoELocation( true, false, botLocation, nCastRange, nRadius, 0.5, 0 )
			if nAoE.count >= 3 or ( nAncientCount >= 2 and nAoE.count >= 2 )
			then
				return BOT_ACTION_DESIRE_HIGH, nAoE.targetloc
			end
		end

		local nLaneCreeps = bot:GetNearbyLaneCreeps( nFarmRange, true )
		if #nLaneCreeps >= 3
		then
			local nAoE = bot:FindAoELocation( true, false, botLocation, nCastRange, nRadius, 0.5, 0 )
			if nAoE.count >= 3
			then
				return BOT_ACTION_DESIRE_HIGH, nAoE.targetloc
			end
		end
	end

	if bot:GetActiveMode() == BOT_MODE_ROSHAN
	then
		local nAttackTarget = bot:GetAttackTarget()
		if J.IsValid( nAttackTarget )
			and J.GetHP( nAttackTarget ) > 0.5
			and J.IsInRange( nAttackTarget, bot, 600 )
		then
			local nAllies = J.GetNearbyHeroes(bot, 800, false, BOT_MODE_ROSHAN )
			if #nAllies >= 4
			then
				return BOT_ACTION_DESIRE_HIGH, nAttackTarget:GetLocation()
			end
		end
	end

	return 0
end

function X.ConsiderE()
	if (abilityE == nil or abilityE:IsNull() or not abilityE:IsTrained()) or not J.CanCastAbility(abilityE) then
        return BOT_ACTION_DESIRE_NONE 
    end

    if not abilityE:GetToggleState() then
        return BOT_ACTION_DESIRE_HIGH
    end
	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderR()

	if not J.CanCastAbility(abilityR) then return 0 end

    local nAttackRange = bot:GetAttackRange()
	local nEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )

    if J.IsRetreating( bot )
	then
		if bot:WasRecentlyDamagedByAnyHero( 2.0 ) and #nEnemyHeroes > 0 and J.GetHP(bot) < 0.5
		then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	if J.IsWithoutTarget( bot ) and J.GetAttackProjectileDamageByRange( bot, 800 ) >= bot:GetHealth()
	then
		return BOT_ACTION_DESIRE_MODERATE
	end

	if J.IsGoingOnSomeone( bot )
	then
		local npcTarget = botTarget
		if J.IsValidHero( npcTarget )
			and J.IsInRange( npcTarget, bot, nAttackRange )
		then
            if J.GetHP(npcTarget) <= 0.7 then return BOT_ACTION_DESIRE_MODERATE end

            if npcTarget:HasModifier('modifier_item_ethereal_blade_ethereal')
            or npcTarget:HasModifier('modifier_necrophos_death_seeker_ethereal')
            or npcTarget:HasModifier('modifier_necrolyte_sadist_active')
            or npcTarget:HasModifier('modifier_pugna_decrepify')
            or npcTarget:HasModifier('modifier_ghost_state')
            then
		        return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

	if not bot:IsMagicImmune()
    and not bot:IsInvulnerable()
    and J.IsInTeamFight(bot)
	then
        if J.GetEnemyCount(bot, 1000) >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
    end
	return 0
end

function X.ConsiderAS()

	if not J.HasAghanimsShard( bot )
		or not J.CanCastAbility( abilityAS )
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = abilityAS:GetCastRange()
	local nDamage = abilityAS:GetSpecialValueInt('damage')
	if nDamage <= 0 then nDamage = 125 end

	local nEnemyHeroes = J.GetNearbyHeroes( bot, nCastRange, true, BOT_MODE_NONE )

	-- Kill secure with Spectral Slug magic damage
	for _, enemyHero in pairs( nEnemyHeroes )
	do
		if J.IsValidHero( enemyHero )
			and J.IsInRange( bot, enemyHero, nCastRange )
			and J.CanCastOnNonMagicImmune( enemyHero )
			and J.CanCastOnTargetAdvanced( enemyHero )
			and J.CanKillTarget( enemyHero, nDamage, DAMAGE_TYPE_MAGICAL )
			and not J.IsSuspiciousIllusion( enemyHero )
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero, 'AS-Kill'
		end
	end

	-- Self-peel when retreating (knockback + 30% slow + ethereal disarm)
	if J.IsRetreating( bot )
		and ( bot:WasRecentlyDamagedByAnyHero( 3.0 ) or bot:GetActiveModeDesire() > 0.7 )
	then
		for _, npcEnemy in pairs( nEnemyHeroes )
		do
			if J.IsValidHero( npcEnemy )
				and J.IsInRange( bot, npcEnemy, nCastRange )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not npcEnemy:IsDisarmed()
				and not J.IsDisabled( npcEnemy )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'AS-Retreat'
			end
		end
	end

	-- Ally-peel: ethereal-disarm physical attackers targeting a low-HP nearby ally
	local nAllyHeroes = J.GetNearbyHeroes( bot, 1200, false, BOT_MODE_NONE )
	for _, ally in pairs( nAllyHeroes )
	do
		if J.IsValidHero( ally )
			and ally ~= bot
			and not ally:IsIllusion()
			and ( J.GetHP( ally ) < 0.45 or ( J.IsRetreating( ally ) and J.GetHP( ally ) < 0.60 ) )
		then
			local npcBestPeel = nil
			local nBestPhysicalPower = 0
			for _, npcEnemy in pairs( nEnemyHeroes )
			do
				if J.IsValidHero( npcEnemy )
					and J.IsInRange( bot, npcEnemy, nCastRange )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.CanCastOnTargetAdvanced( npcEnemy )
					and not npcEnemy:IsDisarmed()
					and not J.IsDisabled( npcEnemy )
					and not J.IsSuspiciousIllusion( npcEnemy )
					and ( ally:WasRecentlyDamagedByHero( npcEnemy, 2.0 )
						or npcEnemy:GetAttackTarget() == ally
						or ( J.IsInRange( npcEnemy, ally, 500 ) and npcEnemy:IsFacingLocation( ally:GetLocation(), 35 ) ) )
				then
					local nPhysicalPower = npcEnemy:GetEstimatedDamageToTarget( true, ally, 4.0, DAMAGE_TYPE_PHYSICAL )
					if nPhysicalPower > nBestPhysicalPower
					then
						nBestPhysicalPower = nPhysicalPower
						npcBestPeel = npcEnemy
					end
				end
			end
			if npcBestPeel ~= nil
			then
				return BOT_ACTION_DESIRE_HIGH, npcBestPeel, 'AS-PeelAlly'
			end
		end
	end

	-- Teamfight: ethereal-disarm highest physical-threat enemy
	if J.IsInTeamFight( bot, 1200 )
	then
		local npcStrongestEnemy = nil
		local nStrongestPower = 0
		local nEnemyCount = 0

		for _, npcEnemy in pairs( nEnemyHeroes )
		do
			if J.IsValidHero( npcEnemy )
				and J.IsInRange( bot, npcEnemy, nCastRange )
				and J.CanCastOnNonMagicImmune( npcEnemy )
			then
				nEnemyCount = nEnemyCount + 1
				if J.CanCastOnTargetAdvanced( npcEnemy )
					and not npcEnemy:IsDisarmed()
					and not J.IsSuspiciousIllusion( npcEnemy )
				then
					local nPhysicalPower = npcEnemy:GetEstimatedDamageToTarget( true, bot, 5.0, DAMAGE_TYPE_PHYSICAL )
					if nPhysicalPower > nStrongestPower
					then
						nStrongestPower = nPhysicalPower
						npcStrongestEnemy = npcEnemy
					end
				end
			end
		end

		if npcStrongestEnemy ~= nil and nEnemyCount >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, npcStrongestEnemy, 'AS-TeamFight'
		end
	end

	-- Offense: slow and burst target while going on someone
	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, 'AS-Attack'
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end


return X
