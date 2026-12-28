local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
    ['t25'] = {10, 0}, -- special_bonus_unique_dark_seer_3
    ['t20'] = {0, 10}, -- special_bonus_unique_dark_seer_13
    ['t15'] = {0, 10}, -- special_bonus_unique_dark_seer_2 (-4s Vacuum CD in 7.42)
    ['t10'] = {10, 0}, -- special_bonus_armor_4 (+4 Armor in 7.42)
}

local tAllAbilityBuildList = {
    {2,3,2,1,2,6,2,3,3,3,6,1,1,1,6}, -- core (pos1/2/3: Ion Shell max -> Surge -> Vacuum; Ult at idx 6,11,15 = Lv6,12,18)
    {2,3,1,3,1,6,1,3,1,3,6,2,2,2,6}, -- support (pos4/5: earlier Vacuum & Surge utility; Ult at idx 6,11,15 = Lv6,12,18)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_magic_stick",
    "item_quelling_blade",
    "item_enchanted_mango",

    "item_magic_wand",
    "item_arcane_boots",
    "item_crimson_guard",
    "item_blink",
    "item_ultimate_scepter",
    "item_black_king_bar",
    "item_shivas_guard",
    "item_ultimate_scepter_2",
    "item_sheepstick",
    "item_arcane_blink",
    "item_travel_boots",
    "item_travel_boots_2",
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']
sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_double_branches",
    "item_magic_stick",
    "item_enchanted_mango",

    "item_magic_wand",
    "item_arcane_boots",
    "item_guardian_greaves",
    "item_blink",
    "item_lotus_orb",
    "item_ultimate_scepter",
    "item_black_king_bar",
    "item_shivas_guard",
    "item_ultimate_scepter_2",
    "item_sheepstick",
    "item_arcane_blink",
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_double_branches",
    "item_magic_stick",
    "item_enchanted_mango",

    "item_magic_wand",
    "item_arcane_boots",
    "item_pipe",
    "item_guardian_greaves",
    "item_blink",
    "item_ultimate_scepter",
    "item_black_king_bar",
    "item_shivas_guard",
    "item_ultimate_scepter_2",
    "item_sheepstick",
    "item_arcane_blink",
    "item_aghanims_shard",
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_ultimate_scepter",
    "item_magic_wand",

    "item_blink",
    "item_quelling_blade",

    "item_travel_boots",
    "item_arcane_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

local Vacuum            = bot:GetAbilityByName('dark_seer_vacuum')
local IonShell          = bot:GetAbilityByName('dark_seer_ion_shell')
local Surge             = bot:GetAbilityByName('dark_seer_surge')
-- local NormalPunch       = bot:GetAbilityByName('dark_seer_normal_punch')
local WallOfReplica     = bot:GetAbilityByName('dark_seer_wall_of_replica')

local VacuumDesire, VacuumLocation
local IonShellDesire, IonShellTarget
local SurgeDesire, SurgeTarget
local WallOfReplicaDesire, WallOfReplicaLocation

local VacuumWallDesire, VacuumwallLocation
local Blink

local botTarget

if bot.shouldBlink == nil then bot.shouldBlink = false end

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	Vacuum = bot:GetAbilityByName('dark_seer_vacuum')
	IonShell = bot:GetAbilityByName('dark_seer_ion_shell')
	Surge = bot:GetAbilityByName('dark_seer_surge')
	WallOfReplica = bot:GetAbilityByName('dark_seer_wall_of_replica')

    botTarget = J.GetProperTarget(bot)

    VacuumWallDesire, VacuumwallLocation = X.ConsiderVacuumWall()
    if VacuumWallDesire > 0
    then
        local nVacuumCastRange = J.GetProperCastRange(false, bot, (Vacuum ~= nil and not Vacuum:IsNull() and Vacuum:GetCastRange() or 0))
        local distToLoc = GetUnitToLocationDistance(bot, VacuumwallLocation)
        bot:Action_ClearActions(false)
        if J.CanCastAbility(Blink) and distToLoc > nVacuumCastRange
        then
            local blinkDist = math.min(1199, math.max(0, distToLoc - 350))
            local blinkLoc = J.Site.GetXUnitsTowardsLocation(bot, VacuumwallLocation, blinkDist)
            bot:ActionQueue_UseAbilityOnLocation(Blink, blinkLoc)
            bot:ActionQueue_Delay(0.1)
        end
        bot:ActionQueue_UseAbilityOnLocation(Vacuum, VacuumwallLocation)
        bot:ActionQueue_Delay(0.45)
        bot:ActionQueue_UseAbilityOnLocation(WallOfReplica, VacuumwallLocation)
        return
    end

    VacuumDesire, VacuumLocation = X.ConsiderVacuum()
    if VacuumDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Vacuum, VacuumLocation)
        return
    end

    WallOfReplicaDesire, WallOfReplicaLocation = X.ConsiderWallOfReplica()
    if WallOfReplicaDesire > 0
    then
        bot:Action_UseAbilityOnLocation(WallOfReplica, WallOfReplicaLocation)
        return
    end

    SurgeDesire, SurgeTarget = X.ConsiderSurge()
    if SurgeDesire > 0
    then
        bot:Action_UseAbilityOnEntity(Surge, SurgeTarget)
        return
    end

    IonShellDesire, IonShellTarget = X.ConsiderIonShell()
    if IonShellDesire > 0
    then
        bot:Action_UseAbilityOnEntity(IonShell, IonShellTarget)
        return
    end
end

function X.ConsiderVacuum()
    if not J.CanCastAbility(Vacuum)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, Vacuum:GetCastRange())
    local nCastPoint = Vacuum:GetCastPoint()
    local nRadius = Vacuum:GetSpecialValueInt('radius')
    local nDamage = Vacuum:GetSpecialValueInt('damage')
    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsInTeamFight(bot, 1200)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
        end
    end

	if J.IsInTeamFight(bot, 1200)
    and not CanDoVacuumWall()
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange + nRadius)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier("modifier_legion_commander_duel")
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                if not J.IsInRange(bot, botTarget, nCastRange)
                then
                    return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, botTarget:GetLocation(), nCastRange)
                else
                    return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
                end
            end
		end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderIonShell()
	if not J.CanCastAbility(IonShell)
    then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, IonShell:GetCastRange())
    local nRadius = IonShell:GetSpecialValueInt('radius')
    local nAbilityLevel = IonShell:GetLevel()

	if J.IsGoingOnSomeone(bot)
	then
		local target = nil
		local maxTargetCount = 0

        local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
        if nAllyHeroes ~= nil and #nAllyHeroes >= 1
        then
            for _, allyHero in pairs(nAllyHeroes)
            do
                if J.IsValid(allyHero)
                and not allyHero:IsIllusion()
                and not allyHero:HasModifier('modifier_dark_seer_ion_shell')
                and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    local nAllyCount = 0
                    local nAllyEnemyHeroes = J.GetEnemiesNearLoc(allyHero:GetLocation(), 1200)
                    local nBotEnemyCreeps = bot:GetNearbyCreeps(1600, true)

                    if nAllyEnemyHeroes ~= nil
                    then
                        for _, allyEnemyHero in pairs(nAllyEnemyHeroes)
                        do
                            if allyEnemyHero ~= nil
                            and allyEnemyHero:IsAlive()
                            and allyEnemyHero:GetAttackTarget() == allyHero
                            and not J.IsSuspiciousIllusion(allyEnemyHero)
                            and allyHero:GetAttackRange() <= 326
                            then
                                nAllyCount = nAllyCount + 1
                            end
                        end
                    end

                    if nBotEnemyCreeps ~= nil
                    then
                        for _, creep in pairs(nBotEnemyCreeps)
                        do
                            if creep ~= nil
                            and creep:IsAlive()
                            and GetUnitToUnitDistance(creep, allyHero) <= 1200
                            and creep:GetAttackTarget() == allyHero
                            and creep:GetAttackRange() <= 326
                            then
                                nAllyCount = nAllyCount + 1
                            end
                        end
                    end

                    if nAllyCount > maxTargetCount
                    then
                        maxTargetCount = nAllyCount
                        target = allyHero
                    end
                end
            end
        end

        if target == nil
        then
            if J.IsValidTarget(botTarget)
            and J.IsInRange(bot, botTarget, nRadius + 100)
            and not J.IsSuspiciousIllusion(botTarget)
            and not bot:HasModifier('modifier_dark_seer_ion_shell')
            then
                target = bot
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
	end

    if J.IsRetreating(bot)
    and bot:GetActiveModeDesire() > 0.75
    and not J.CanCastAbility(Vacuum)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not bot:HasModifier('modifier_dark_seer_ion_shell')
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not J.IsRealInvisible(bot)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    return BOT_ACTION_DESIRE_HIGH, bot
                end
            end
        end
	end

	if J.IsPushing(bot) or J.IsDefending(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
        if nInRangeEnemy ~= nil and #nInRangeEnemy == 0
        then
            local nAllyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, false)
            if nAllyLaneCreeps ~= nil and #nAllyLaneCreeps >= 1
            then
                local targetCreep = nil
                local targetDis = 0

                for _, creep in pairs(nAllyLaneCreeps)
                do
                    if J.IsValid(creep)
                    and J.GetHP(creep) > 0.75
                    and creep:DistanceFromFountain() > targetDis
                    and creep:GetAttackRange() <= 326
                    and not creep:HasModifier('modifier_dark_seer_ion_shell')
                    then
                        targetCreep = creep
                        targetDis = creep:DistanceFromFountain()
                    end
                end

                if targetCreep ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, targetCreep
                end
            end
        end
	end

    if J.IsFarming(bot)
    then
        local botAttackTarget = bot:GetAttackTarget()
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius + bot:GetAttackRange())

        if J.IsValid(botAttackTarget)
        and botAttackTarget:IsCreep()
        and nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
        then
            if not bot:HasModifier('modifier_dark_seer_ion_shell')
            then
                return BOT_ACTION_DESIRE_HIGH, bot
            end
        end
    end

    if J.IsLaning(bot)
    then
        local bSupYieldLane = J.IsLaning(bot) and not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200)

        if bSupYieldLane
        then
            if J.GetMP(bot) > 0.45
            then
                local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
                if nAllyHeroes ~= nil
                then
                    for _, allyHero in pairs(nAllyHeroes)
                    do
                        if allyHero ~= bot
                        and J.IsValidHero(allyHero)
                        and not allyHero:IsIllusion()
                        and J.IsCore(allyHero)
                        and allyHero:GetAttackRange() <= 326
                        and not allyHero:HasModifier('modifier_dark_seer_ion_shell')
                        and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                        then
                            local nAllyEnemyHeroes = J.GetEnemiesNearLoc(allyHero:GetLocation(), nRadius + 150)
                            local allyTarget = allyHero:GetAttackTarget()
                            if (nAllyEnemyHeroes ~= nil and #nAllyEnemyHeroes >= 1)
                            or (J.IsValidHero(allyTarget) and not J.IsSuspiciousIllusion(allyTarget))
                            or allyHero:WasRecentlyDamagedByAnyHero(2.0)
                            then
                                return BOT_ACTION_DESIRE_HIGH, allyHero
                            end
                        end
                    end
                end
            end
        else
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
            local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
            local nEnemyTowers = bot:GetNearbyTowers(700, true)

            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
            and nEnemyTowers ~= nil and #nEnemyTowers == 0
            and nAbilityLevel >= 2
            then
                if J.IsAttacking(bot)
                and J.CanBeAttacked(nEnemyLaneCreeps[1])
                and not bot:HasModifier('modifier_dark_seer_ion_shell')
                then
                    return BOT_ACTION_DESIRE_HIGH, bot
                end
            end

            if J.GetMP(bot) > 0.45
            then
                local nAllyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, false)
                if nAllyLaneCreeps ~= nil and #nAllyLaneCreeps >= 1
                then
                    for _, creep in pairs(nAllyLaneCreeps)
                    do
                        if J.IsValid(creep)
                        and J.GetHP(creep) > 0.7
                        and creep:GetAttackRange() <= 326
                        and not creep:HasModifier('modifier_dark_seer_ion_shell')
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep
                        end
                    end
                end
            end
        end
    end

    if J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)
	then
		if (J.IsRoshan(botTarget) or J.IsTormentor(botTarget))
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
        and not bot:HasModifier('modifier_dark_seer_ion_shell')
		then
			return BOT_ACTION_DESIRE_HIGH, bot
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderSurge()
	if not J.CanCastAbility(Surge)
    then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, Surge:GetCastRange())
    local nAbilityLevel = Surge:GetLevel()
    local RoshanLocation = J.GetCurrentRoshanLocation()
    local TormentorLocation = J.GetTormentorLocation(GetTeam())

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 1200)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nAllyHeroes = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
			local tToMeDist = GetUnitToUnitDistance(bot, botTarget)
			local targetHero = bot

			for _, allyHero in pairs(nAllyHeroes)
            do
                local allyTarget = J.GetProperTarget(allyHero)
				local dist = GetUnitToUnitDistance(allyHero, botTarget)

				if dist < tToMeDist
                and dist < nCastRange
                and J.IsValidTarget(allyTarget)
                and not J.IsSuspiciousIllusion(allyTarget)
                and not allyTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not allyTarget:HasModifier('modifier_necrolyte_reapers_scythe')
                and allyHero:IsFacingLocation(allyTarget:GetLocation(), 30)
                then
					tToMeDist = dist
					targetHero = allyHero
				end
			end

			return BOT_ACTION_DESIRE_HIGH, targetHero
		end
	end

    if J.IsRetreating(bot)
    and bot:GetActiveModeDesire() > 0.75
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and J.IsInRange(bot, enemyHero, 600)
            and not bot:HasModifier('modifier_dark_seer_surge')
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not J.IsRealInvisible(bot)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(1.5))
                then
                    return BOT_ACTION_DESIRE_HIGH, bot
                end
            end
        end
	end

    if J.IsDoingRoshan(bot)
	then
        if GetUnitToLocationDistance(bot, RoshanLocation) > 1600
        and (bot:GetMana() - Surge:GetManaCost()) > (Vacuum ~= nil and not Vacuum:IsNull() and Vacuum:GetManaCost() or 0)
        and (bot:GetMana() - Surge:GetManaCost()) > (WallOfReplica ~= nil and not WallOfReplica:IsNull() and WallOfReplica:GetManaCost() or 0)
        and nAbilityLevel >= 3
        then
            return BOT_ACTION_DESIRE_HIGH, bot
        end
	end

    if J.IsDoingTormentor(bot)
	then
        if GetUnitToLocationDistance(bot, TormentorLocation) > 1600
        and (bot:GetMana() - Surge:GetManaCost()) > (Vacuum ~= nil and not Vacuum:IsNull() and Vacuum:GetManaCost() or 0)
        and (bot:GetMana() - Surge:GetManaCost()) > (WallOfReplica ~= nil and not WallOfReplica:IsNull() and WallOfReplica:GetManaCost() or 0)
        and nAbilityLevel >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, bot
        end
	end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(1.5)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = J.GetEnemiesNearLoc(allyHero:GetLocation(), 1200)

            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and allyHero:GetCurrentMovementSpeed() < nAllyInRangeEnemy[1]:GetCurrentMovementSpeed()
            and allyHero:IsFacingLocation(J.GetTeamFountain(), 30)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, allyHero
            end
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderWallOfReplica()
	if not J.CanCastAbility(WallOfReplica)
    or CanDoVacuumWall()
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = J.GetProperCastRange(false, bot, WallOfReplica:GetCastRange())
	local nCastPoint = WallOfReplica:GetCastPoint() + 0.73
	local nRadius = (Vacuum ~= nil and not Vacuum:IsNull() and Vacuum:GetSpecialValueInt('radius') or 0)
	if nRadius <= 0 then nRadius = 325 end

	if J.IsInTeamFight(bot, 1200)
	then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
        end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderVacuumWall()
    if CanDoVacuumWall()
    then
        local nWallOfReplicaCastPoint = (WallOfReplica ~= nil and not WallOfReplica:IsNull() and WallOfReplica:GetCastPoint() or 0) + 0.73
        local nVacuumRadius = (Vacuum ~= nil and not Vacuum:IsNull() and Vacuum:GetSpecialValueInt('radius') or 0)
        if nVacuumRadius <= 0 then nVacuumRadius = 325 end

        if J.IsInTeamFight(bot, 1600)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 1199, nVacuumRadius, nWallOfReplicaCastPoint, 0)
            local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nVacuumRadius)

            if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function CanDoVacuumWall()
    if J.CanCastAbility(Vacuum)
    and J.CanCastAbility(WallOfReplica)
    and HasBlink()
    then
        local manaCost = Vacuum:GetManaCost() + WallOfReplica:GetManaCost()

        if bot:GetMana() >= manaCost
        then
            bot.shouldBlink = true
            return true
        end
    end

    bot.shouldBlink = false
    return false
end

function HasBlink()
    local blink = nil

    for i = 0, 5 do
		local item = bot:GetItemInSlot(i)

		if item ~= nil
        and (item:GetName() == "item_blink" or item:GetName() == "item_overwhelming_blink" or item:GetName() == "item_arcane_blink" or item:GetName() == "item_swift_blink")
        then
			blink = item
			break
		end
	end

    if blink ~= nil
    and blink:IsFullyCastable()
	then
        Blink = blink
        return true
	end

    return false
end

return X