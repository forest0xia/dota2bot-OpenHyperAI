local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						{--core (pos1/2/3)
							['t25'] = {10, 0}, -- [8] +125 Chronosphere AoE (use {0, 10} for [7] +20% Backtrack Chance)
							['t20'] = {0, 10}, -- [5] +80 Attack Speed during Chronosphere
							['t15'] = {0, 10}, -- [3] +35 Time Lock Damage
							['t10'] = {10, 0}, -- [2] +0.5s Time Walk Backtrack Duration
						},
						{--support (pos4/5)
							['t25'] = {10, 0}, -- [8] +125 Chronosphere AoE (use {0, 10} for [7] +20% Backtrack Chance)
							['t20'] = {0, 10}, -- [5] +80 Attack Speed during Chronosphere
							['t15'] = {0, 10}, -- [3] +35 Time Lock Damage
							['t10'] = {10, 0}, -- [2] +0.5s Time Walk Backtrack Duration
						},
}

local tAllAbilityBuildList = {
						{1,2,3,3,3,6,3,1,1,1,2,6,2,2,6},--core (pos1/2/3)
						{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--support (pos4/5)
}

local nAbilityBuildList = (sRole == 'pos_4' or sRole == 'pos_5') and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( (sRole == 'pos_4' or sRole == 'pos_5') and tTalentTreeList[2] or tTalentTreeList[1] )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_wraith_band",
	"item_power_treads",
	"item_magic_wand",
	"item_mask_of_madness",
	"item_maelstrom",
	"item_mjollnir",
	"item_manta",
	"item_black_king_bar",
	"item_aghanims_shard",
	"item_butterfly",
	"item_satanic",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_travel_boots",
	"item_travel_boots_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_bracer",
	"item_power_treads",
	"item_magic_wand",
	"item_mask_of_madness",
	"item_maelstrom",
	"item_mjollnir",
	"item_black_king_bar",
	"item_aghanims_shard",
	"item_manta",
	"item_skadi",
	"item_satanic",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_travel_boots",
	"item_travel_boots_2",
}

sRoleItemsBuyList['pos_4'] = {
	"item_double_tango",
	"item_double_branches",
	"item_magic_wand",
	"item_arcane_boots",
	"item_pavise",
	"item_solar_crest",
	"item_vladmir",
	"item_force_staff",
	"item_aghanims_shard",
	"item_glimmer_cape",
	"item_black_king_bar",
	"item_guardian_greaves",
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = sRoleItemsBuyList['pos_4']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_maelstrom", "item_quelling_blade",
	"item_manta", "item_wraith_band",
	"item_manta", "item_bracer",
	"item_black_king_bar", "item_magic_wand",
	"item_satanic", "item_mask_of_madness",
	"item_travel_boots", "item_power_treads",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

local TimeWalk 			= bot:GetAbilityByName('faceless_void_time_walk')
local TimeDilation 		= bot:GetAbilityByName('faceless_void_time_dilation')
local Chronosphere 		= bot:GetAbilityByName('faceless_void_chronosphere')
local TimeWalkReverse 	= bot:GetAbilityByName('faceless_void_time_walk_reverse')

local TimeWalkDesire, TimeWalkLocation, bTimeWalkDefensive
local TimeDilationDesire
local ChronosphereDesire, ChronosphereLocation, bChronoNeedTimeWalk, TimeWalkInitLocation
local TimeWalkReverseDesire

local TimeWalkPrevLocation
local tHpHistory = {}

local botTarget
local IsAllowedToCast

local function RecordHealthHistory(nWindow)
	local now = DotaTime()
	tHpHistory[#tHpHistory + 1] = { time = now, hp = bot:GetHealth() }
	local cutoff = now - math.max(nWindow, 2.5)
	while #tHpHistory > 1 and tHpHistory[1].time < cutoff do
		table.remove(tHpHistory, 1)
	end
end

local function GetBacktrackHealAmount(nWindow)
	local now = DotaTime()
	local cutoff = now - nWindow
	local maxHpInWindow = bot:GetHealth()
	for i = 1, #tHpHistory do
		if tHpHistory[i].time >= cutoff and tHpHistory[i].hp > maxHpInWindow then
			maxHpInWindow = tHpHistory[i].hp
		end
	end
	return math.max(0, maxHpInWindow - bot:GetHealth())
end

function X.SkillsComplement()
	TimeWalk = bot:GetAbilityByName('faceless_void_time_walk')
	TimeDilation = bot:GetAbilityByName('faceless_void_time_dilation')
	Chronosphere = bot:GetAbilityByName('faceless_void_chronosphere')
	TimeWalkReverse = bot:GetAbilityByName('faceless_void_time_walk_reverse')

	if bot:IsAlive() then
		local nDamageWindow = 2.0
		if TimeWalk ~= nil and not TimeWalk:IsNull() then
			local twWindow = TimeWalk:GetSpecialValueFloat('backtrack_duration')
			if twWindow ~= nil and twWindow > 0 then
				nDamageWindow = twWindow
			end
		end
		RecordHealthHistory(nDamageWindow)
	end

	if J.CanNotUseAbility(bot) then return end

	botTarget = J.GetProperTarget(bot)

	TimeWalkReverseDesire = X.ConsiderTimeWalkReverse()
	if TimeWalkReverseDesire > 0
	then
		bot:Action_UseAbility(TimeWalkReverse)
		return
	end

	TimeWalkDesire, TimeWalkLocation, bTimeWalkDefensive = X.ConsiderTimeWalk()
	if TimeWalkDesire > 0 and bTimeWalkDefensive
	then
		J.SetQueuePtToINT(bot, false)

		TimeWalkPrevLocation = bot:GetLocation()
		bot:Action_UseAbilityOnLocation(TimeWalk, TimeWalkLocation)
		return
	end

	ChronosphereDesire, ChronosphereLocation, bChronoNeedTimeWalk, TimeWalkInitLocation = X.ConsiderChronosphere()
	if ChronosphereDesire > 0
	then
		if bChronoNeedTimeWalk
		and TimeWalkInitLocation ~= nil
		and J.CanCastAbility(TimeWalk)
		and bot:GetMana() >= TimeWalk:GetManaCost() + Chronosphere:GetManaCost()
		then
			J.SetQueuePtToINT(bot, false)

			TimeWalkPrevLocation = bot:GetLocation()
			bot:Action_UseAbilityOnLocation(TimeWalk, TimeWalkInitLocation)
			return
		elseif not bChronoNeedTimeWalk
		then
			bot:Action_UseAbilityOnLocation(Chronosphere, ChronosphereLocation)
			return
		end
	end

	if TimeWalkDesire > 0
	and IsAllowedToCast((TimeWalk ~= nil and not TimeWalk:IsNull() and TimeWalk:GetManaCost() or 0))
	then
		J.SetQueuePtToINT(bot, false)

		TimeWalkPrevLocation = bot:GetLocation()
		bot:Action_UseAbilityOnLocation(TimeWalk, TimeWalkLocation)
		return
	end

	TimeDilationDesire = X.ConsiderTimeDilation()
	if TimeDilationDesire > 0
	and IsAllowedToCast((TimeDilation ~= nil and not TimeDilation:IsNull() and TimeDilation:GetManaCost() or 0))
	then
		J.SetQueuePtToINT(bot, false)

		bot:Action_UseAbility(TimeDilation)
		return
	end
end

function X.CanUseRefresherShard()
	local nCastRange = 1000
	local sCastType = 'none'
	local hEffectTarget = nil
	local sCastMotive = '刷新技能'
	local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

	if #nInRangeEnmyList > 0
		and ( J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot ) )
		and J.CanUseRefresherShard( bot )
		and not bot:HasModifier("modifier_faceless_void_chronosphere_speed")
	then
		return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
	end

	return false
end

function X.ConsiderTimeWalk()
	if not J.CanCastAbility(TimeWalk)
	or bot:IsRooted()
	or bot:HasModifier("modifier_faceless_void_chronosphere_speed")
	then
		return BOT_ACTION_DESIRE_NONE, 0, false
	end

	local nCastRange = TimeWalk:GetSpecialValueInt('range')
	local nCastPoint = TimeWalk:GetCastPoint()
	local nSpeed = TimeWalk:GetSpecialValueInt('speed')
	local nDamageWindow = TimeWalk:GetSpecialValueFloat('backtrack_duration')
	if nDamageWindow == nil or nDamageWindow <= 0 then
		nDamageWindow = 2.0
	end
	local nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)

	if J.IsStuck(bot)
	then
		return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nCastRange), true
	end

	if J.IsStunProjectileIncoming(bot, 600)
	or J.IsUnitTargetProjectileIncoming(bot, 400)
    then
        return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nCastRange), true
    end

	if not bot:HasModifier('modifier_sniper_assassinate')
	and not bot:IsMagicImmune()
	then
		if J.IsWillBeCastUnitTargetSpell(bot, 400)
		then
			return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nCastRange), true
		end
	end

	-- Mid-fight Backtrack burst-damage heal
	local nHeal = GetBacktrackHealAmount(nDamageWindow)
	local nMaxHP = bot:GetMaxHealth()
	if nMaxHP > 0
	and #nEnemyHeroes >= 1
	and (nHeal >= nMaxHP * 0.32 or (nHeal >= nMaxHP * 0.25 and J.GetHP(bot) < 0.55))
	then
		local vDest
		if J.IsRetreating(bot) or J.GetHP(bot) < 0.35 then
			vDest = J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nCastRange)
		else
			local nNearbyAllies = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
			local vAnchor = J.GetEscapeLoc()
			for _, ally in pairs(nNearbyAllies) do
				if ally ~= bot and J.IsValidHero(ally) and GetUnitToUnitDistance(bot, ally) > 200 then
					vAnchor = ally:GetLocation()
					break
				end
			end
			vDest = J.Site.GetXUnitsTowardsLocation(bot, vAnchor, math.floor(nCastRange * 0.6))
		end

		if IsLocationPassable(vDest) then
			return BOT_ACTION_DESIRE_HIGH, vDest, true
		else
			return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nCastRange), true
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:IsAttackImmune()
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
			local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)
			local eta = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
			local loc = J.Site.GetXUnitsTowardsLocation(bot, botTarget:GetExtrapolatedLocation(eta), nCastRange)

			if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and #nInRangeAlly >= #nInRangeEnemy
			and IsLocationPassable(loc)
			and not J.IsLocationInArena(loc, 600)
			then
				if GetUnitToLocationDistance(bot, loc) > bot:GetAttackRange() * 2
				then
					if J.IsInLaningPhase()
					then
						local nEnemyTowers = bot:GetNearbyTowers(1600, true)
						local bTargetNearEnemyTower = false
						if nEnemyTowers ~= nil
						then
							for _, tower in pairs(nEnemyTowers)
							do
								if J.IsValidBuilding(tower)
								and GetUnitToUnitDistance(tower, botTarget) <= 700
								then
									bTargetNearEnemyTower = true
									break
								end
							end
						end
						if not bTargetNearEnemyTower
						then
							return BOT_ACTION_DESIRE_HIGH, loc, false
						end
					else
						return BOT_ACTION_DESIRE_HIGH, loc, false
					end
				end
			end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)
		for _, enemyHero in pairs(nInRangeEnemy)
        do
			if J.IsValidHero(enemyHero)
			and J.IsInRange(bot, enemyHero, nCastRange)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not J.IsDisabled(enemyHero)
			and not J.IsRealInvisible(bot)
			then
				local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
				local nTargetInRangeAlly = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

				if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
				and ((#nTargetInRangeAlly > #nInRangeAlly)
					or bot:WasRecentlyDamagedByHero(enemyHero, nDamageWindow))
				then
					return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nCastRange), true
				end
			end
        end
	end

	if J.IsPushing(bot)
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		and GetUnitToLocationDistance(bot, J.GetCenterOfUnits(nEnemyLaneCreeps)) > 500
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps), false
		end
	end

	if J.IsFarming(bot)
	then
		if J.IsValid(botTarget)
		and GetUnitToUnitDistance(bot, botTarget) > 500
		and IsLocationPassable(botTarget:GetLocation())
		and J.GetManaAfter(TimeWalk:GetManaCost()) > 0.35
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), false
		end
	end

	if J.IsLaning(bot)
	then
		if ((bot:GetMana() - TimeWalk:GetManaCost()) / bot:GetMaxMana()) > 0.85
		and bot:DistanceFromFountain() > 100
		and bot:DistanceFromFountain() < 6000
		and J.IsInLaningPhase()
		and #nEnemyHeroes == 0
		then
			local nLane = bot:GetAssignedLane()
			local nLaneFrontLocation = GetLaneFrontLocation(GetTeam(), nLane, 0)
			local nDistFromLane = GetUnitToLocationDistance(bot, nLaneFrontLocation)

			if nDistFromLane > nCastRange
			then
				local nLocation = J.Site.GetXUnitsTowardsLocation(bot, nLaneFrontLocation, nCastRange)
				if IsLocationPassable(nLocation)
				then
					return BOT_ACTION_DESIRE_HIGH, nLocation, false
				end
			end
		end
	end

	if J.IsDoingRoshan(bot)
    then
		local roshLoc = J.GetCurrentRoshanLocation()
        if GetUnitToLocationDistance(bot, roshLoc) > nCastRange
        then
			local targetLoc = J.Site.GetXUnitsTowardsLocation(bot, roshLoc, nCastRange)
			local nInRangeEnemy = J.GetEnemiesNearLoc(roshLoc, 1600)

			if nInRangeEnemy ~= nil and #nInRangeEnemy == 0
			and IsLocationPassable(targetLoc)
			then
				return BOT_ACTION_DESIRE_HIGH, targetLoc, false
			end
        end
    end

    if J.IsDoingTormentor(bot)
    then
		local tormentorLoc = J.GetTormentorLocation(GetTeam())
        if GetUnitToLocationDistance(bot, tormentorLoc) > nCastRange
        then
			local targetLoc = J.Site.GetXUnitsTowardsLocation(bot, tormentorLoc, nCastRange)
			local nInRangeEnemy = J.GetEnemiesNearLoc(targetLoc, 1600)

			if nInRangeEnemy ~= nil and #nInRangeEnemy == 0
			and IsLocationPassable(targetLoc)
			then
				return BOT_ACTION_DESIRE_HIGH, targetLoc, false
			end

        end
    end

	return BOT_ACTION_DESIRE_NONE, 0, false
end

function X.ConsiderTimeDilation()
	if not J.CanCastAbility(TimeDilation)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = TimeDilation:GetSpecialValueInt('radius')
	if nRadius == nil or nRadius <= 0
	then
		nRadius = 775
	end

	if J.IsInTeamFight(bot, 1200)
	then
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)
		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeEnemy = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE)
		for _, enemyHero in pairs(nInRangeEnemy)
		do
			if J.IsValidHero(enemyHero)
			and J.CanCastOnNonMagicImmune(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not J.IsDisabled(enemyHero)
			then
				local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
				local nTargetInRangeAlly = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

				if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
				and (#nTargetInRangeAlly > #nInRangeAlly
					or bot:WasRecentlyDamagedByHero(enemyHero, 2.5))
				then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
	end

	local nNearbyAllies = J.GetAlliesNearLoc(bot:GetLocation(), 1000)
	local nInRangeEnemy = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE)
	if nNearbyAllies ~= nil and nInRangeEnemy ~= nil and #nInRangeEnemy > 0
	then
		for _, allyHero in pairs(nNearbyAllies)
		do
			if allyHero ~= bot
			and J.IsValidHero(allyHero)
			and not J.IsSuspiciousIllusion(allyHero)
			and (J.IsRetreating(allyHero) or J.GetHP(allyHero) < 0.45)
			then
				for _, enemyHero in pairs(nInRangeEnemy)
				do
					if J.IsValidHero(enemyHero)
					and J.CanCastOnNonMagicImmune(enemyHero)
					and not J.IsSuspiciousIllusion(enemyHero)
					and not J.IsDisabled(enemyHero)
					and (J.IsChasingTarget(enemyHero, allyHero) or allyHero:WasRecentlyDamagedByHero(enemyHero, 2.5))
					then
						return BOT_ACTION_DESIRE_HIGH
					end
				end
			end
		end
	end

	if J.IsLaning(bot)
	and J.IsInLaningPhase()
	and J.GetManaAfter(TimeDilation:GetManaCost()) > 0.45
	then
		if nInRangeEnemy ~= nil
		then
			for _, enemyHero in pairs(nInRangeEnemy)
			do
				if J.IsValidHero(enemyHero)
				and J.CanCastOnNonMagicImmune(enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				then
					local bDamagedTeam = bot:WasRecentlyDamagedByHero(enemyHero, 3.0) or J.IsAttacking(enemyHero)
					if not bDamagedTeam and nNearbyAllies ~= nil
					then
						for _, allyHero in pairs(nNearbyAllies)
						do
							if allyHero ~= bot
							and J.IsValidHero(allyHero)
							and not J.IsSuspiciousIllusion(allyHero)
							and allyHero:WasRecentlyDamagedByHero(enemyHero, 3.0)
							then
								bDamagedTeam = true
								break
							end
						end
					end

					if bDamagedTeam
					then
						return BOT_ACTION_DESIRE_HIGH
					end
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

local function CountFrozenAllies(vLoc, nRadius)
	local nCount = 0
	local nCoreCount = 0
	local nAllies = J.GetAlliesNearLoc(vLoc, nRadius)
	for _, ally in pairs(nAllies) do
		if ally ~= bot and J.IsValidHero(ally) and not J.IsSuspiciousIllusion(ally) then
			nCount = nCount + 1
			if J.IsCore(ally) then
				nCoreCount = nCoreCount + 1
			end
		end
	end
	return nCount, nCoreCount
end

local CHRONO_OFFSET_DIRS = {
	{ 1, 0 },
	{ -1, 0 },
	{ 0, 1 },
	{ 0, -1 },
	{ 0.7071, 0.7071 },
	{ -0.7071, 0.7071 },
	{ 0.7071, -0.7071 },
	{ -0.7071, -0.7071 },
}

local function FindSafeChronoLocation(vCenter, nRadius, nCastRange, nEnemyCount, hRequiredTarget)
	if vCenter == nil then return nil end

	local function isValidDomeLoc(vLoc)
		if hRequiredTarget ~= nil
		and GetUnitToLocationDistance(hRequiredTarget, vLoc) > nRadius - 40
		then
			return false
		end
		return not J.IsLocationInChrono(vLoc)
			and not J.IsLocationInBlackHole(vLoc)
			and not J.IsLocationInArena(vLoc, nRadius)
	end

	local nCenterFrozen, nCenterFrozenCores = CountFrozenAllies(vCenter, nRadius)
	if nCenterFrozen == 0 and isValidDomeLoc(vCenter) then
		return vCenter
	end

	local bestLoc = nil
	local bestFrozen = 99
	local bestCaught = -1

	local nCenterCaught = #J.GetEnemiesNearLoc(vCenter, nRadius)
	if isValidDomeLoc(vCenter)
	and nCenterCaught >= math.max(nEnemyCount, 3)
	and nCenterFrozen <= 1
	and nCenterFrozenCores == 0
	then
		bestLoc = vCenter
		bestFrozen = nCenterFrozen
		bestCaught = nCenterCaught
	end

	local tSteps = { nRadius * 0.35, nRadius * 0.6 }
	for _, nStep in ipairs(tSteps) do
		for _, dir in ipairs(CHRONO_OFFSET_DIRS) do
			local vCand = Vector(vCenter.x + dir[1] * nStep, vCenter.y + dir[2] * nStep, vCenter.z)
			if GetUnitToLocationDistance(bot, vCand) > nCastRange then
				vCand = J.Site.GetXUnitsTowardsLocation(bot, vCand, nCastRange)
			end

			if isValidDomeLoc(vCand) then
				local nCaught = #J.GetEnemiesNearLoc(vCand, nRadius)
				if nCaught >= nEnemyCount then
					local nFrozen, nFrozenCores = CountFrozenAllies(vCand, nRadius)
					local bAllowed = (nFrozen == 0) or (nCaught >= 3 and nFrozen <= 1 and nFrozenCores == 0)
					if bAllowed then
						if nFrozen < bestFrozen or (nFrozen == bestFrozen and nCaught > bestCaught) then
							bestLoc = vCand
							bestFrozen = nFrozen
							bestCaught = nCaught
						end
					end
				end
			end
		end
	end

	return bestLoc
end

local function EstimateChronoDamage(hTarget, vChronoLoc, nRadius, nDuration)
	local nAPS = (bot.GetAttacksPerSecond and bot:GetAttacksPerSecond()) or (1 / math.max(bot:GetSecondsPerAttack(), 0.2))
	local nAttackDamage = bot:GetAttackDamage()
	local nProcChance = 0
	local nBonusDmg = 0

	local TimeLock = bot:GetAbilityByName('faceless_void_time_lock')
	if TimeLock ~= nil and not TimeLock:IsNull() and TimeLock:IsTrained() then
		local nChancePct = TimeLock:GetSpecialValueFloat('chance_pct')
		if nChancePct ~= nil and nChancePct > 0 then
			nProcChance = nChancePct / 100
		else
			nProcChance = 0.12 + 0.04 * (TimeLock:GetLevel() - 1)
		end
		nBonusDmg = TimeLock:GetSpecialValueInt('bonus_damage') or 0
	end

	local nPhysicalDmg = nAttackDamage * nAPS * nDuration * (1 + nProcChance)
	local nMagicDmg = nAPS * nDuration * nProcChance * nBonusDmg

	local nNearbyAllies = J.GetAlliesNearLoc(vChronoLoc, nRadius + 900)
	for _, ally in pairs(nNearbyAllies) do
		if ally ~= bot
		and J.IsValidHero(ally)
		and not J.IsSuspiciousIllusion(ally)
		and not J.IsDisabled(ally)
		and ally:GetAttackRange() >= 350
		and GetUnitToLocationDistance(ally, vChronoLoc) > nRadius + 50
		and GetUnitToUnitDistance(ally, hTarget) <= ally:GetAttackRange() + 150
		then
			local nAllyAPS = (ally.GetAttacksPerSecond and ally:GetAttacksPerSecond()) or (1 / math.max(ally:GetSecondsPerAttack(), 0.2))
			nPhysicalDmg = nPhysicalDmg + ally:GetAttackDamage() * nAllyAPS * nDuration * 0.7
		end
	end

	return hTarget:GetActualIncomingDamage(nPhysicalDmg, DAMAGE_TYPE_PHYSICAL)
		+ hTarget:GetActualIncomingDamage(nMagicDmg, DAMAGE_TYPE_MAGICAL)
end

function X.ConsiderChronosphere()
	if not J.CanCastAbility(Chronosphere)
	then
		return BOT_ACTION_DESIRE_NONE, 0, false, nil
	end

	local nCastRange = Chronosphere:GetCastRange()
	local nCastPoint = Chronosphere:GetCastPoint()
	local nRadius = Chronosphere:GetSpecialValueInt('radius')
	local nDuration = Chronosphere:GetSpecialValueFloat('duration')
	local nSearchRadius = math.max(nRadius - 40, 300)

	if J.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nSearchRadius, nCastPoint, 0)
		local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nSearchRadius)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			local safeLoc = FindSafeChronoLocation(nLocationAoE.targetloc, nRadius, nCastRange, 2)
			if safeLoc ~= nil
			then
				local targetHero = nil
				local currHeroHP = 10000
				local nCaughtEnemies = J.GetEnemiesNearLoc(safeLoc, nRadius)

				for _, enemyHero in pairs(nCaughtEnemies)
				do
					if J.IsValidHero(enemyHero)
					and not J.IsSuspiciousIllusion(enemyHero)
					and not enemyHero:IsAttackImmune()
					and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
					and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
					and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
					and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
					and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
					and enemyHero:GetHealth() < currHeroHP
					then
						currHeroHP = enemyHero:GetHealth()
						targetHero = enemyHero
					end
				end

				if targetHero ~= nil
				then
					bot:SetTarget(targetHero)
					return BOT_ACTION_DESIRE_HIGH, safeLoc, false, nil
				end
			end
		end

		-- TimeWalk -> Chronosphere initiation when target cluster is beyond Chrono cast range
		if J.CanCastAbility(TimeWalk)
		and not bot:IsRooted()
		and bot:GetMana() >= TimeWalk:GetManaCost() + Chronosphere:GetManaCost()
		then
			local nTWRange = TimeWalk:GetSpecialValueInt('range')
			local nInitRange = nCastRange + math.floor(nTWRange * 0.75)
			local nInitAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nInitRange, nSearchRadius, nCastPoint, 0)
			local nInitEnemies = J.GetEnemiesNearLoc(nInitAoE.targetloc, nSearchRadius)

			if nInitEnemies ~= nil and #nInitEnemies >= 2
			and GetUnitToLocationDistance(bot, nInitAoE.targetloc) > nCastRange
			then
				local safeLoc = FindSafeChronoLocation(nInitAoE.targetloc, nRadius, nInitRange, 2)
				if safeLoc ~= nil
				then
					local nDistToLoc = GetUnitToLocationDistance(bot, safeLoc)
					local nJumpDist = math.min(nTWRange, math.max(nDistToLoc - math.floor(nCastRange * 0.5), 150))
					local vInitLoc = J.Site.GetXUnitsTowardsLocation(bot, safeLoc, nJumpDist)

					if IsLocationPassable(vInitLoc)
					and not J.IsLocationInArena(vInitLoc, 600)
					then
						local targetHero = nil
						local currHeroHP = 10000
						local nCaughtEnemies = J.GetEnemiesNearLoc(safeLoc, nRadius)

						for _, enemyHero in pairs(nCaughtEnemies)
						do
							if J.IsValidHero(enemyHero)
							and not J.IsSuspiciousIllusion(enemyHero)
							and not enemyHero:IsAttackImmune()
							and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
							and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
							and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
							and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
							and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
							and enemyHero:GetHealth() < currHeroHP
							then
								currHeroHP = enemyHero:GetHealth()
								targetHero = enemyHero
							end
						end

						if targetHero ~= nil
						then
							bot:SetTarget(targetHero)
							return BOT_ACTION_DESIRE_HIGH, safeLoc, true, vInitLoc
						end
					end
				end
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
		and J.CanCastOnMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange + nRadius)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:IsAttackImmune()
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
		and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			local nInRangeAlly = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
			local nInRangeEnemy = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)

			if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			then
				local nOtherAllies = math.max(0, #nInRangeAlly - 1)
				if #nInRangeAlly >= #nInRangeEnemy
				and #nInRangeEnemy <= 2
				and nOtherAllies <= 2
				then
					local loc = J.Site.GetXUnitsTowardsLocation(bot, botTarget:GetLocation(), nCastRange)
					local safeLoc = FindSafeChronoLocation(loc, nRadius, nCastRange, 1, botTarget)

					if safeLoc ~= nil
					and J.CanKillTarget(botTarget, EstimateChronoDamage(botTarget, safeLoc, nRadius, nDuration), DAMAGE_TYPE_PURE)
					then
						bot:SetTarget(botTarget)
						return BOT_ACTION_DESIRE_HIGH, safeLoc, false, nil
					end
				end
			end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)

        for _, enemyHero in pairs(nInRangeEnemy)
        do
			if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and J.IsValidHero(enemyHero)
			and J.IsChasingTarget(enemyHero, bot)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not J.IsDisabled(enemyHero)
			and not enemyHero:HasModifier('modifier_legion_commander_duel')
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			then
				local nTargetInRangeAlly = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

				if nTargetInRangeAlly ~= nil
				and #nTargetInRangeAlly > #nInRangeAlly + 2
				and #nInRangeAlly <= 1
				then
					local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
					local nTargetLocInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

					if nTargetLocInRangeEnemy ~= nil and #nTargetLocInRangeEnemy >= 1
					and CountFrozenAllies(nLocationAoE.targetloc, nRadius) == 0
					and not J.IsLocationInChrono(nLocationAoE.targetloc)
					and not J.IsLocationInBlackHole(nLocationAoE.targetloc)
					and not J.IsLocationInArena(nLocationAoE.targetloc, nRadius)
					then
						return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, false, nil
					end
				end
			end
        end
	end

	return BOT_ACTION_DESIRE_NONE, 0, false, nil
end

function X.ConsiderTimeWalkReverse()
	if (TimeWalkReverse == nil or TimeWalkReverse:IsNull() or not TimeWalkReverse:IsTrained())
	or not J.CanCastAbility(TimeWalkReverse)
	or not TimeWalkReverse:IsActivated()
	or bot:IsRooted()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	if J.IsStunProjectileIncoming(bot, 600)
	or J.IsUnitTargetProjectileIncoming(bot, 400)
    then
        return BOT_ACTION_DESIRE_HIGH
    end

	if not bot:HasModifier('modifier_sniper_assassinate')
	and not bot:IsMagicImmune()
	then
		if J.IsWillBeCastUnitTargetSpell(bot, 400)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if TimeWalkPrevLocation == nil
	then
		return BOT_ACTION_DESIRE_NONE
	end

	if not bot:HasModifier('modifier_faceless_void_chronosphere_speed')
	and J.IsValidTarget(botTarget)
	and J.IsInRange(bot, botTarget, bot:GetCurrentVisionRange())
	and not J.IsSuspiciousIllusion(botTarget)
	then
		local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
		local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		then
			if #nInRangeEnemy > #nInRangeAlly
			and GetUnitToLocationDistance(bot, TimeWalkPrevLocation) > GetUnitToLocationDistance(botTarget, TimeWalkPrevLocation)
			and GetUnitToLocationDistance(bot, TimeWalkPrevLocation) > GetUnitToUnitDistance(bot, botTarget)
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end

		-- if TimeDilation:IsTrained() and TimeDilation:IsFullyCastable()
		-- and J.IsGoingOnSomeone(bot)
		-- then
		-- 	return BOT_ACTION_DESIRE_HIGH
		-- end
	end

	return BOT_ACTION_DESIRE_NONE
end

--Helper Funcs
function IsAllowedToCast(manaCost)
	if Chronosphere ~= nil
	and not Chronosphere:IsNull()
	and Chronosphere:IsTrained()
	and J.CanCastAbility(Chronosphere)
	then
		local nNearbyEnemies = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
		if nNearbyEnemies ~= nil and #nNearbyEnemies >= 1
		then
			local ultCost = Chronosphere:GetManaCost()
			return (bot:GetMana() - manaCost) >= ultCost
		end
	end

	return true
end

return X