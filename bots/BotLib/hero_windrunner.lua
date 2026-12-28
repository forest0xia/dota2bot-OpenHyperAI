local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local isSupportRole = (sRole == 'pos_4' or sRole == 'pos_5')

local tTalentTreeList = {
                        {--pos1,2,3 (Core)
                            ['t25'] = {10, 0},
                            ['t20'] = {10, 0},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {--pos4,5 (Support)
                            ['t25'] = {0, 10},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {0, 10},
                        },
}

local tAllAbilityBuildList = {
						{2,3,2,1,2,6,2,3,3,3,6,1,1,1,6},--pos1,2,3 (Core)
                        {2,1,2,3,2,6,2,1,1,1,6,3,3,3,6},--pos4,5 (Support)
}

local nAbilityBuildList = isSupportRole and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]
local nTalentBuildList = J.Skill.GetTalentBuild(isSupportRole and tTalentTreeList[2] or tTalentTreeList[1])

local sUtility = {"item_heavens_halberd", "item_nullifier"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_double_circlet",

    "item_magic_wand",
    "item_double_bracer",
    "item_power_treads",
    "item_maelstrom",
    "item_dragon_lance",
    "item_black_king_bar",--
    "item_mjollnir",--
    "item_greater_crit",--
    "item_ultimate_scepter",
    "item_force_staff",
    "item_hurricane_pike",--
    "item_travel_boots",
    "item_ultimate_scepter_2",
    "item_monkey_king_bar",--
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_double_circlet",

    "item_bottle",
    "item_magic_wand",
    "item_double_bracer",
    "item_power_treads",
    "item_maelstrom",
    "item_dragon_lance",
    "item_black_king_bar",--
    "item_mjollnir",--
    "item_greater_crit",--
    "item_ultimate_scepter",
    "item_sheepstick",--
    "item_travel_boots",
    "item_ultimate_scepter_2",
    "item_monkey_king_bar",--
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_double_circlet",

    "item_magic_wand",
    "item_double_bracer",
    "item_power_treads",
    "item_maelstrom",
    "item_black_king_bar",--
    "item_ultimate_scepter",
    nUtility,--
    "item_mjollnir",--
    "item_sheepstick",--
    "item_travel_boots",
    "item_ultimate_scepter_2",
    "item_monkey_king_bar",--
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_blood_grenade",

    "item_magic_wand",
    "item_arcane_boots",
    "item_glimmer_cape",--
    "item_blink",--
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_aghanims_shard",
    "item_sheepstick",--
    "item_wind_waker",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_blood_grenade",

    "item_magic_wand",
    "item_arcane_boots",
    "item_glimmer_cape",--
    "item_blink",--
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_aghanims_shard",
    "item_sheepstick",--
    "item_lotus_orb",--
    "item_ultimate_scepter_2",
}


X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_dragon_lance", "item_bottle",
	"item_black_king_bar", "item_bracer",
	"item_greater_crit", "item_magic_wand",
	"item_sheepstick", "item_dragon_lance",
	"item_travel_boots", "item_power_treads",
	"item_blink", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local ShackleShot   = bot:GetAbilityByName('windrunner_shackleshot')
local Powershot     = bot:GetAbilityByName('windrunner_powershot')
local Windrun       = bot:GetAbilityByName('windrunner_windrun')
local GaleForce     = bot:GetAbilityByName('windrunner_gale_force')
local FocusFire     = bot:GetAbilityByName('windrunner_focusfire')

local ShackleShotDesire, ShackleShotTarget
local PowershotDesire, PowershotLocation, PowershotTarget
local WindrunDesire
local GaleForceDesire, GaleForceLocation
local FocusFireDesire, FocusFireTarget

local botTarget
local psChannelActive = false
local psChannelStartTime = 0
local psChannelStartLoc = nil
local psChannelAimLoc = nil
local psChannelEndLoc = nil
local psChannelTarget = nil
local psChannelDamage = 0
local psChannelMaxTime = 1.0
local psChannelWidth = 125
local psChannelRange = 3000
local psChannelSpeed = 3000

function X.SkillsComplement()
    -- Early-release controller for Powershot (W) channel:
    -- Release early if Windrunner takes lethal incoming damage, a low-HP target
    -- on the line can die immediately, or the tracked target leaves the line.
    local isChannelingPowershot = false
    if bot:IsAlive()
    and not bot:IsStunned()
    and not bot:IsHexed()
    and not bot:IsSilenced()
    and bot:IsChanneling()
    then
        local activeAb = bot:GetCurrentActiveAbility()
        if activeAb ~= nil
        and not activeAb:IsNull()
        and activeAb:GetName() == 'windrunner_powershot'
        then
            isChannelingPowershot = true
            if not psChannelActive then
                psChannelActive = true
                psChannelStartTime = DotaTime()
                psChannelStartLoc = bot:GetLocation()
                if psChannelAimLoc ~= nil and GetUnitToLocationDistance(bot, psChannelAimLoc) > 1 then
                    psChannelEndLoc = psChannelStartLoc + (psChannelAimLoc - psChannelStartLoc):Normalized() * psChannelRange
                else
                    psChannelEndLoc = psChannelAimLoc
                end
            end

            local elapsed = DotaTime() - psChannelStartTime
            local ratio = math.min(1.0, math.max(0.0, elapsed / math.max(0.1, psChannelMaxTime)))
            local curDamage = psChannelDamage * ratio

            if elapsed >= 0.15
            and J.GetHP(bot) < 0.25
            and bot:WasRecentlyDamagedByAnyHero(1.0)
            then
                psChannelActive = false
                psChannelTarget = nil
                bot:Action_ClearActions(true)
                return
            end

            if elapsed >= 0.20 then
                if J.IsValid(psChannelTarget) and psChannelTarget:IsAlive() then
                    local tCur = nil
                    if psChannelStartLoc ~= nil and psChannelEndLoc ~= nil then
                        tCur = PointToLineDistance(psChannelStartLoc, psChannelEndLoc, psChannelTarget:GetLocation())
                    end
                    local curHitNow = (psChannelStartLoc == nil or psChannelEndLoc == nil)
                        or (tCur ~= nil and tCur.within and tCur.distance <= psChannelWidth)

                    if curHitNow and J.CanKillTarget(psChannelTarget, curDamage, DAMAGE_TYPE_MAGICAL) then
                        local attackTarget = psChannelTarget
                        psChannelActive = false
                        psChannelTarget = nil
                        if J.IsInRange(bot, attackTarget, bot:GetAttackRange() + 150) then
                            bot:Action_AttackUnit(attackTarget, true)
                        else
                            bot:Action_ClearActions(true)
                        end
                        return
                    end

                    if elapsed >= 0.45 and psChannelStartLoc ~= nil and psChannelEndLoc ~= nil then
                        local curOnLine = (tCur ~= nil and tCur.within and tCur.distance <= psChannelWidth + 100)
                        local remEta = math.max(0.0, psChannelMaxTime - elapsed)
                            + (GetUnitToUnitDistance(bot, psChannelTarget) / math.max(1, psChannelSpeed))
                        local tPred = PointToLineDistance(psChannelStartLoc, psChannelEndLoc, J.GetCorrectLoc(psChannelTarget, remEta))
                        local predOnLine = (tPred ~= nil and tPred.within and tPred.distance <= psChannelWidth + 140)
                        if not curOnLine and not predOnLine then
                            psChannelActive = false
                            psChannelTarget = nil
                            bot:Action_ClearActions(true)
                            return
                        end
                    end
                elseif psChannelStartLoc ~= nil and psChannelEndLoc ~= nil then
                    local tChannelEnemies = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
                    for _, enemyHero in pairs(tChannelEnemies) do
                        if J.IsValidHero(enemyHero)
                        and J.CanCastOnNonMagicImmune(enemyHero)
                        and not J.IsSuspiciousIllusion(enemyHero)
                        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
                        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
                        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
                        then
                            local tResult = PointToLineDistance(psChannelStartLoc, psChannelEndLoc, enemyHero:GetLocation())
                            if tResult ~= nil
                            and tResult.within
                            and tResult.distance <= psChannelWidth
                            and J.CanKillTarget(enemyHero, curDamage, DAMAGE_TYPE_MAGICAL)
                            then
                                psChannelActive = false
                                bot:Action_ClearActions(true)
                                return
                            end
                        end
                    end
                end
            end
        end
    end
    if not isChannelingPowershot then
        psChannelActive = false
    end

    if J.CanNotUseAbility(bot) then return end

    ShackleShot = bot:GetAbilityByName('windrunner_shackleshot')
    Powershot = bot:GetAbilityByName('windrunner_powershot')
    Windrun = bot:GetAbilityByName('windrunner_windrun')
    GaleForce = bot:GetAbilityByName('windrunner_gale_force')
    FocusFire = bot:GetAbilityByName('windrunner_focusfire')

    botTarget = J.GetProperTarget(bot)

    ShackleShotDesire, ShackleShotTarget = X.ConsiderShackleShot()
    if ShackleShotDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnEntity(ShackleShot, ShackleShotTarget)
        return
    end

    FocusFireDesire, FocusFireTarget = X.ConsiderFocusFire()
    if FocusFireDesire > 0
    then
        bot:Action_UseAbilityOnEntity(FocusFire, FocusFireTarget)
        return
    end

    PowershotDesire, PowershotLocation, PowershotTarget = X.ConsiderPowershot()
    if PowershotDesire > 0
    then
        psChannelActive = false
        psChannelStartTime = DotaTime()
        psChannelStartLoc = bot:GetLocation()
        psChannelAimLoc = PowershotLocation
        psChannelEndLoc = nil
        psChannelTarget = PowershotTarget
        psChannelDamage = Powershot:GetSpecialValueInt('powershot_damage')
        psChannelMaxTime = Powershot:GetChannelTime()
        if not psChannelMaxTime or psChannelMaxTime <= 0 then
            psChannelMaxTime = 1.0
        end
        psChannelWidth = Powershot:GetSpecialValueInt('arrow_width')
        if not psChannelWidth or psChannelWidth <= 0 then
            psChannelWidth = 125
        end
        psChannelRange = Powershot:GetCastRange()
        if not psChannelRange or psChannelRange <= 0 then
            psChannelRange = 3000
        end
        psChannelSpeed = Powershot:GetSpecialValueInt('arrow_speed')
        if not psChannelSpeed or psChannelSpeed <= 0 then
            psChannelSpeed = 3000
        end

        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnLocation(Powershot, PowershotLocation)
        return
    end

    WindrunDesire = X.ConsiderWindrun()
    if WindrunDesire > 0
    then
        bot:Action_UseAbility(Windrun)
        return
    end

    GaleForceDesire, GaleForceLocation = X.ConsiderGaleForce()
    if GaleForceDesire > 0
    then
        bot:Action_UseAbilityOnLocation(GaleForce, GaleForceLocation)
        return
    end
end

function X.ConsiderShackleShot()
    if not J.CanCastAbility(ShackleShot)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, ShackleShot:GetCastRange())
    local nRadius = ShackleShot:GetSpecialValueInt('shackle_distance')
    local nAngle = ShackleShot:GetSpecialValueInt('shackle_angle')
    local nStunDuration = ShackleShot:GetSpecialValueFloat('stun_duration')

    local tAllyHeroes = J.GetNearbyHeroes(bot,1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

	for _, enemyHero in pairs(tEnemyHeroes)
    do
		if J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and (enemyHero:IsChanneling() or enemyHero:HasModifier('modifier_teleporting'))
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
        local target = nil
        local targetAttackDamage = 0

        for _, enemy in pairs(tEnemyHeroes) do
            if J.IsValidTarget(enemy)
            and J.CanCastOnNonMagicImmune(enemy)
            and J.CanCastOnTargetAdvanced(enemy)
            and J.IsInRange(bot, enemy, nCastRange)
            and not J.IsDisabled(enemy)
            and not enemy:HasModifier('modifier_enigma_black_hole_pull')
            and not enemy:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local enemyAttackDamge = enemy:GetAttackDamage() * enemy:GetAttackSpeed()
                if enemyAttackDamge > targetAttackDamage then
                    target = enemy
                    targetAttackDamage = enemyAttackDamge
                end
            end
        end

        if target then
            local tAllyHeroes_attacking = J.GetSpecialModeAllies(bot, 900, BOT_MODE_ATTACK)
            if J.IsChasingTarget(bot, target) and #tAllyHeroes_attacking >= 2
            or J.IsAttacking(bot) and bot:GetEstimatedDamageToTarget(true, target, nStunDuration, DAMAGE_TYPE_ALL) > target:GetHealth() then
                local target__ = X.GetShackleTarget(bot, target, nRadius, nAngle, nCastRange)
                if target__ then
                    return BOT_ACTION_DESIRE_HIGH, target__
                end
            end
        end
	end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
	then
        for _, enemyHero in pairs(tEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsDisabled(enemyHero)
            and bot:WasRecentlyDamagedByHero(enemyHero, 3.0)
            then
                local target = X.GetShackleTarget(bot, enemyHero, nRadius, nAngle, nCastRange)
                if target ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, target
                end
            end
        end
	end

    for _, allyHero in pairs(tAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and J.IsRetreating(allyHero)
        and J.GetMP(bot) > 0.45
        and allyHero:WasRecentlyDamagedByAnyHero(3.0)
        and not J.IsRealInvisible(bot)
        and not allyHero:IsIllusion()
        then
            for _, enemyHero in pairs(tEnemyHeroes) do
                if J.IsValidHero(enemyHero)
                and J.IsInRange(allyHero, enemyHero, 1600)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and J.IsInRange(bot, enemyHero, nCastRange)
                and J.IsChasingTarget(enemyHero, allyHero)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    local target = X.GetShackleTarget(bot, enemyHero, nRadius, nAngle, nCastRange)
                    if target ~= nil
                    then
                        return BOT_ACTION_DESIRE_HIGH, target
                    end
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderPowershot()
    if not J.CanCastAbility(Powershot)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = Powershot:GetCastRange()
    local nCastPoint = Powershot:GetCastPoint()
    local nChannelTime = Powershot:GetChannelTime()
    if not nChannelTime or nChannelTime <= 0 then
        nChannelTime = 1.0
    end
	local nRadius = Powershot:GetSpecialValueInt('arrow_width')
	local nSpeed = Powershot:GetSpecialValueInt('arrow_speed')
    local nDamage = Powershot:GetSpecialValueInt('powershot_damage')
	local nAttackRange = bot:GetAttackRange()
    local botMP = J.GetMP(bot)

    local tEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(tEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsInRange(bot, enemyHero, nAttackRange - 100)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local eta = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint + nChannelTime
            return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(enemyHero, eta), enemyHero
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        if J.IsValidHero(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsInRange(bot, botTarget, nAttackRange)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local eta = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint + nChannelTime

            if bot:GetLevel() < 6 then
                if J.CanKillTarget(botTarget, nDamage + bot:GetAttackDamage() * 3, DAMAGE_TYPE_ALL) then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, eta), botTarget
                end
            else
                return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, eta), botTarget
            end
        end
	end

	if J.IsPushing(bot) or J.IsDefending(bot)
	then
        local tEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)
        if J.IsValid(tEnemyLaneCreeps[1])
        and J.CanBeAttacked(tEnemyLaneCreeps[1])
        and not J.IsRunning(tEnemyLaneCreeps[1])
        and botMP > 0.45 then
            local nLocationAoE = bot:FindAoELocation(true, false, tEnemyLaneCreeps[1]:GetLocation(), 0, nRadius, 0, 0)
            if nLocationAoE.count >= 4 then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end

        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), math.min(nCastRange, 1600), nRadius, 0, 0)
        if nLocationAoE.count >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
	end

    if J.IsFarming(bot)
    then
        if J.IsAttacking(bot)
        then
            local tCreeps = bot:GetNearbyCreeps(1600, true)
            if J.IsValid(tCreeps[1])
            and J.CanBeAttacked(tCreeps[1])
            and not J.IsRunning(tCreeps[1])
            and botMP > 0.33 then
                local nLocationAoE = bot:FindAoELocation(true, false, tCreeps[1]:GetLocation(), 0, nRadius, 0, 0)
                if nLocationAoE.count >= 3 or nLocationAoE.count >= 1 and tCreeps[1]:IsAncientCreep() then
                    return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
                end
            end
        end
    end

    if J.IsLaning(bot)
    and (J.IsCore(bot) or (not J.IsCore(bot) and not J.IsThereNonSelfCoreNearby(1200)))
	then
        local creepList = {}
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)

		for _, creep in pairs(nEnemyLaneCreeps)
		do
			if J.IsValid(creep)
			and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
            and creep:GetHealth() > bot:GetAttackDamage()
			and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
			then
				if J.GetMP(bot) > 0.3
                and J.CanBeAttacked(creep)
                and not J.IsRunning(creep)
                and not bot:WasRecentlyDamagedByTower(1)
				then
                    local bEnemyContesting = J.IsValidHero(tEnemyHeroes[1])
                        and not J.IsSuspiciousIllusion(tEnemyHeroes[1])
                        and not J.IsDisabled(tEnemyHeroes[1])
                        and GetUnitToUnitDistance(creep, tEnemyHeroes[1]) < tEnemyHeroes[1]:GetAttackRange() + 100
                    local bUncontestedOutOfRange = not J.IsInRange(bot, creep, nAttackRange) or botMP > 0.45
                    if bEnemyContesting or bUncontestedOutOfRange
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep:GetLocation(), creep
                    end
				end
			end

            if J.IsValid(creep)
            and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
            then
                if #creepList >  0 then
                    if J.IsInRange(creep, creepList[1], nRadius) then
                        table.insert(creepList, creep)
                    end
                else
                    table.insert(creepList, creep)
                end
            end
		end

        if #creepList >= 3
        and J.GetMP(bot) > 0.25
        and J.CanBeAttacked(creepList[1])
        and not J.IsRunning(creepList[1])
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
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

function X.ConsiderWindrun()
    if not J.CanCastAbility(Windrun)
    or bot:HasModifier('modifier_windrunner_windrun')
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local botManaAfter = J.GetManaAfter(Windrun:GetManaCost())
    local tEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            if (J.IsChasingTarget(bot, botTarget)
                and not J.IsInRange(bot, botTarget, bot:GetAttackRange())
                and (botTarget:GetCurrentMovementSpeed() > bot:GetCurrentMovementSpeed() + 10))
            or (bot:WasRecentlyDamagedByAnyHero(1.5) and X.IsBeingAttackedByRealHero(bot))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
	then
        if J.IsValidHero(tEnemyHeroes[1])
        and J.CanBeAttacked(bot)
        and J.IsChasingTarget(tEnemyHeroes[1], bot)
        and not J.IsSuspiciousIllusion(tEnemyHeroes[1])
        and not J.IsDisabled(tEnemyHeroes[1])
        and (bot:WasRecentlyDamagedByAnyHero(2.0) and X.IsBeingAttackedByRealHero(bot))
        then
            return BOT_ACTION_DESIRE_HIGH
        end
	end

    if J.IsLaning(bot)
	then
		if botManaAfter > 0.8
		and not bot:HasModifier('modifier_fountain_aura_buff')
		and J.IsInLaningPhase()
		and #tEnemyHeroes == 0
		then
			local nLane = bot:GetAssignedLane()
			local nLaneFrontLocation = GetLaneFrontLocation(GetTeam(), nLane, 0)
			if GetUnitToLocationDistance(bot, nLaneFrontLocation) > 800 then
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
            if J.GetHP(bot) < 0.5
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, bot:GetAttackRange())
        and J.IsAttacking(bot)
        then
            if J.GetHP(bot) < 0.5
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderFocusFire()
    if not J.CanCastAbility(FocusFire)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, FocusFire:GetCastRange())
	local nDamageReduction = 1 + (FocusFire:GetSpecialValueInt('focusfire_damage_reduction') / 100)
    local nDuration = FocusFire:GetDuration()
	local nDamage = bot:GetAttackDamage()
    local nBurstWindow = math.min(nDuration > 0 and nDuration or 20, 4.5)
    local nBonusAS = FocusFire:GetSpecialValueInt('bonus_attack_speed')
    local nCurAS = bot:GetAttackSpeed()
    local nSecPerAttack = bot:GetSecondsPerAttack()
    local nAttacksPerSec
    if nSecPerAttack > 0 and nCurAS > 0 then
        local nBAT = nSecPerAttack * nCurAS
        local nEffectiveAS = math.min(7.0, nCurAS + (nBonusAS / 100))
        nAttacksPerSec = nEffectiveAS / nBAT
    else
        nAttacksPerSec = 1 / 0.3
    end
    local nBurstDamage = (nDamage * nAttacksPerSec * nBurstWindow) * nDamageReduction

    local tEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(tEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanBeAttacked(enemyHero)
        and not J.IsInEtherealForm(enemyHero)
        and enemyHero:GetHealth() > bot:GetAttackDamage() * 2
        and J.CanCastOnTargetAdvanced(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanKillTarget(enemyHero, nBurstDamage, DAMAGE_TYPE_PHYSICAL)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        and not enemyHero:HasModifier('modifier_item_aeon_disk_buff')
        and not enemyHero:HasModifier('modifier_item_blade_mail_reflect')
        then
            if J.WeAreStronger(bot, 1600) then
                bot:SetTarget(enemyHero)
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        for _, enemyHero in pairs(tEnemyHeroes)
        do
            if J.IsValidTarget(enemyHero)
            and J.CanBeAttacked(enemyHero)
            and not J.IsInEtherealForm(enemyHero)
            and enemyHero:GetHealth() > bot:GetAttackDamage() * 3
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_item_aeon_disk_buff')
            and not enemyHero:HasModifier('modifier_item_blade_mail_reflect')
            then
                bot:SetTarget(enemyHero)
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.GetHP(botTarget) > 0.25
        and J.IsAttacking(bot)
        and not botTarget:HasModifier('modifier_roshan_spell_block')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.GetHP(botTarget) > 0.3
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderGaleForce()
    if not J.CanCastAbility(GaleForce)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, GaleForce:GetCastRange())
    local nRadius = GaleForce:GetSpecialValueInt('radius')
    local nCastPoint = GaleForce:GetCastPoint()

    if J.IsGoingOnSomeone(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), math.min(nCastRange, 1600), nRadius, nCastPoint, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

        if #nInRangeEnemy >= 2
        and not J.IsEnemyChronosphereInLocation(nLocationAoE.targetloc)
        and not J.IsEnemyBlackHoleInLocation(nLocationAoE.targetloc)
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        local tEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(tEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, 800)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                local nInRangeEnemy = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)

                if #nInRangeEnemy > #nInRangeAlly and bot:WasRecentlyDamagedByAnyHero(3.0)
                then
                    return BOT_ACTION_DESIRE_HIGH, (bot:GetLocation() + J.GetCenterOfUnits(nInRangeEnemy)) / 2
                end
            end
        end
    end

    local tAllyHeroes = J.GetNearbyHeroes(bot, 1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
    for _, allyHero in pairs(tAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and not allyHero:IsIllusion()
        and (J.IsRetreating(allyHero) or J.GetHP(allyHero) < 0.45)
        and allyHero:WasRecentlyDamagedByAnyHero(3.0)
        and not J.IsRealInvisible(bot)
        then
            for _, enemyHero in pairs(tEnemyHeroes)
            do
                if J.IsValidHero(enemyHero)
                and J.IsInRange(bot, enemyHero, math.min(nCastRange, 1600))
                and J.IsInRange(allyHero, enemyHero, 700)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and (J.IsChasingTarget(enemyHero, allyHero) or enemyHero:GetAttackTarget() == allyHero)
                then
                    local nCastLoc = (allyHero:GetLocation() + enemyHero:GetLocation()) / 2
                    if not J.IsEnemyChronosphereInLocation(nCastLoc)
                    and not J.IsEnemyBlackHoleInLocation(nCastLoc)
                    then
                        return BOT_ACTION_DESIRE_HIGH, nCastLoc
                    end
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

-- Helper Funcs
function X.GetShackleCreepTarget(hSource, hTarget, nRadius, nMaxAngle, nCastRange)
	local nCreeps = bot:GetNearbyCreeps(1600, true) or {}
	for _, creep in pairs(nCreeps)
    do
        if J.IsValid(creep)
        and J.IsInRange(hTarget, creep, nRadius)
        and J.IsInRange(hSource, creep, nCastRange)
        then
            local angle = X.GetAngleWithThreeVectors(hSource:GetLocation(), creep:GetLocation(), hTarget:GetLocation())

            if angle <= nMaxAngle then
                return creep
            end
        end
	end

	return nil
end

function X.GetShackleHeroTarget(hSource, hTarget, nRadius, nMaxAngle, nCastRange)
	local nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.IsInRange(hTarget, enemyHero, nRadius)
        and J.IsInRange(hSource, enemyHero, nCastRange)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and enemyHero ~= hTarget
        then
            local angle = X.GetAngleWithThreeVectors(hSource:GetLocation(), enemyHero:GetLocation(), hTarget:GetLocation())

            if angle <= nMaxAngle then
                return enemyHero
            end
        end
	end

	return nil
end

function X.CanShackleToCreep(hSource, hTarget, nRadius, nMaxAngle)
	local nCreeps = bot:GetNearbyCreeps(1600, true) or {}
	for _, creep in pairs(nCreeps)
    do
        if J.IsValid(creep)
        and J.IsInRange(hTarget, creep, nRadius)
        then
            local angle = X.GetAngleWithThreeVectors(hSource:GetLocation(), hTarget:GetLocation(), creep:GetLocation())
            if angle <= nMaxAngle then
                return true
            end
        end
	end

	return false
end

function X.CanShackleToHero(hSource, hTarget, nRadius, nMaxAngle)
	local nEnemyHeroes = J.GetEnemiesNearLoc(hTarget:GetLocation(), nRadius)

    -- real
	for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and enemyHero ~= hTarget
        then
            local angle = X.GetAngleWithThreeVectors(hSource:GetLocation(), hTarget:GetLocation(), enemyHero:GetLocation())
            if angle <= nMaxAngle then
                return true
            end
        end
	end

    -- include illusions
    nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.IsInRange(hTarget, enemyHero, nRadius)
        and enemyHero ~= hTarget
        then
            local angle = X.GetAngleWithThreeVectors(hSource:GetLocation(), hTarget:GetLocation(), enemyHero:GetLocation())
            if angle <= nMaxAngle then
                return true
            end
        end
	end

	return false
end

function X.CanShackleToTree(hSource, hTarget, nRadius, nMaxAngle)
	local nTrees = bot:GetNearbyTrees(1600) or {}
	for _, tree in pairs(nTrees) do
        if tree then
            local vTreeLoc = GetTreeLocation(tree)
            if GetUnitToLocationDistance(hTarget, vTreeLoc) <= nRadius then
                local angle = X.GetAngleWithThreeVectors(hSource:GetLocation(), hTarget:GetLocation(), vTreeLoc)
                if angle <= nMaxAngle then
                    return true
                end
            end
        end
	end

	return false
end

function X.GetShackleTarget(hSource, hTarget, nRadius, nMaxAngle, nCastRange)
	local sTarget = nil

    if X.CanShackleToHero(hSource, hTarget, nRadius, nMaxAngle)
    or X.CanShackleToTree(hSource, hTarget, nRadius, nMaxAngle)
    or X.CanShackleToCreep(hSource, hTarget, nRadius, nMaxAngle) then
        sTarget = hTarget
    else
        sTarget = X.GetShackleCreepTarget(hSource, hTarget, nRadius, nMaxAngle, nCastRange)

		if sTarget == nil then
			sTarget = X.GetShackleHeroTarget(hSource, hTarget, nRadius, nMaxAngle, nCastRange)
		end
    end

	return sTarget
end

function X.GetAngleWithThreeVectors(A, B, C)
    local abX, abY = B.x - A.x, B.y - A.y
    local bcX, bcY = C.x - B.x, C.y - B.y

    local magAB = math.sqrt(abX * abX + abY * abY)
    local magBC = math.sqrt(bcX * bcX + bcY * bcY)
    if magAB == 0 or magBC == 0 then
        return 180
    end

    local dot = abX * bcX + abY * bcY
    local cosAngle = math.max(-1, math.min(1, dot / (magAB * magBC)))

    return math.acos(cosAngle) * (180 / math.pi)
end

function X.IsBeingAttackedByRealHero(unit)
    for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
    do
        if J.IsValidHero(enemy)
        and not J.IsSuspiciousIllusion(enemy)
        and (enemy:GetAttackTarget() == unit or J.IsChasingTarget(enemy, unit))
        then
            return true
        end
    end

    return false
end

return X