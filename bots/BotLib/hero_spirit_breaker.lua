local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local isSupportRole = (sRole == "pos_4" or sRole == "pos_5")

local tTalentTreeList = {
						{--pos1,2,3
							['t25'] = {0, 10},
							['t20'] = {10, 0},
							['t15'] = {10, 0},
							['t10'] = {0, 10},
						},
						{--pos4,5
							['t25'] = {0, 10},
							['t20'] = {10, 0},
							['t15'] = {10, 0},
							['t10'] = {0, 10},
						},
}

local tAllAbilityBuildList = {
						{3,1,2,3,3,6,3,1,1,1,6,2,2,2,6},--pos1,2,3
						{1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = isSupportRole and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild(isSupportRole and tTalentTreeList[2] or tTalentTreeList[1])

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_bracer",
    "item_phase_boots",
    "item_magic_wand",
    "item_echo_sabre",
    "item_invis_sword",
    "item_black_king_bar",--
    "item_aghanims_shard",
    "item_harpoon",--
    "item_silver_edge",--
    "item_assault",--
    "item_satanic",--
    "item_ultimate_scepter_2",
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_quelling_blade",

    "item_bottle",
    "item_phase_boots",
    "item_magic_wand",
    "item_wind_lace",
    "item_invis_sword",
    "item_black_king_bar",--
    "item_cyclone",
    "item_aghanims_shard",
    "item_kaya_and_sange",--
    "item_silver_edge",--
    "item_octarine_core",--
    "item_wind_waker",--
    "item_ultimate_scepter_2",
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
    "item_quelling_blade",
    "item_tango",
    "item_double_branches",

    "item_bracer",
    "item_wind_lace",
    "item_phase_boots",
    "item_magic_wand",
    "item_ancient_janggo",
    "item_invis_sword",
    "item_black_king_bar",--
    "item_consecrated_wraps",--
    "item_cyclone",
    "item_aghanims_shard",
    "item_silver_edge",--
    "item_octarine_core",--
    "item_wind_waker",--
    "item_ultimate_scepter_2",
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_urn_of_shadows",
    "item_tranquil_boots",
    "item_ancient_janggo",
    "item_spirit_vessel",--
    "item_force_staff",--
    "item_aghanims_shard",
    "item_boots_of_bearing",--
    "item_glimmer_cape",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_tranquil_boots",
    "item_pavise",
    "item_glimmer_cape",--
    "item_solar_crest",--
    "item_aghanims_shard",
    "item_force_staff",--
    "item_ancient_janggo",
    "item_boots_of_bearing",--
    "item_lotus_orb",--
    "item_pipe",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_black_king_bar",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_magic_wand",

	"item_consecrated_wraps",
	"item_bracer",

	"item_harpoon",
	"item_bracer",

	"item_kaya_and_sange",
	"item_bottle",

	"item_octarine_core",
	"item_ancient_janggo",

	"item_octarine_core",
	"item_bottle",

	"item_boots_of_bearing",
	"item_magic_wand",

	"item_lotus_orb",
	"item_magic_wand",

	"item_travel_boots",
	"item_phase_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

local ChargeOfDarkness  = bot:GetAbilityByName('spirit_breaker_charge_of_darkness')
local Bulldoze          = bot:GetAbilityByName('spirit_breaker_bulldoze')
local GreaterBash       = bot:GetAbilityByName('spirit_breaker_greater_bash')
local PlanarPocket      = bot:GetAbilityByName('spirit_breaker_planar_pocket')
local NetherStrike      = bot:GetAbilityByName('spirit_breaker_nether_strike')

local ChargeOfDarknessDesire, ChargeOfDarknessTarget
local BulldozeDesire
local PlanarPocketDesire, PlanarPocketTarget
local NetherStrikeDesire, NetherStrikeTarget
local nInRangeEnemy

if bot.chargeRetreat == nil then bot.chargeRetreat = false end

function X.SkillsComplement()
	ChargeOfDarkness = bot:GetAbilityByName('spirit_breaker_charge_of_darkness')
	Bulldoze = bot:GetAbilityByName('spirit_breaker_bulldoze')
	GreaterBash = bot:GetAbilityByName('spirit_breaker_greater_bash')
	PlanarPocket = bot:GetAbilityByName('spirit_breaker_planar_pocket')
	NetherStrike = bot:GetAbilityByName('spirit_breaker_nether_strike')

    nInRangeEnemy = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)

    local bIsCharging = bot:HasModifier('modifier_spirit_breaker_charge_of_darkness')
    local bInChargePhase = (ChargeOfDarkness ~= nil and not ChargeOfDarkness:IsNull() and ChargeOfDarkness:IsInAbilityPhase())

    if bIsCharging or bInChargePhase then
        local bCanCancelMove = bot:IsAlive() and not bot:IsStunned() and not bot:IsHexed()

        if bCanCancelMove and bot.chargeRetreat and (nInRangeEnemy == nil or #nInRangeEnemy == 0)
        then
            bot:Action_MoveToLocation(bot:GetLocation() + RandomVector(150))
            bot.chargeRetreat = false
            return
        end

        if bCanCancelMove and bIsCharging and J.GetHP(bot) < 0.25
        then
            local vEnemyFountain = J.GetEnemyFountain()
            local bNearEnemyFountain = (vEnemyFountain ~= nil and GetUnitToLocationDistance(bot, vEnemyFountain) < 1600)
            local nNearbyAllies = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
            local nNearbyEnemies = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)
            local nAllyCount = nNearbyAllies ~= nil and #nNearbyAllies or 1
            local nEnemyCount = nNearbyEnemies ~= nil and #nNearbyEnemies or 0
            local bOutnumbered = (nEnemyCount > nAllyCount)

            if bNearEnemyFountain or (not bot.chargeRetreat and bOutnumbered)
            then
                bot:Action_MoveToLocation(bot:GetLocation())
                bot.chargeRetreat = false
                return
            end
        end

        if bIsCharging and not J.CanNotUseAbility(bot)
        then
            BulldozeDesire = X.ConsiderBulldoze()
            if BulldozeDesire > 0
            then
                bot:Action_UseAbility(Bulldoze)
            end
        end

        return
    end

	if J.CanNotUseAbility(bot) then return end

    ChargeOfDarknessDesire, ChargeOfDarknessTarget = X.ConsiderChargeOfDarkness()
    if ChargeOfDarknessDesire > 0
    then
        bot:Action_UseAbilityOnEntity(ChargeOfDarkness, ChargeOfDarknessTarget)
        return
    end

    BulldozeDesire = X.ConsiderBulldoze()
    if BulldozeDesire > 0
    then
        bot:Action_UseAbility(Bulldoze)
        return
    end

    PlanarPocketDesire, PlanarPocketTarget = X.ConsiderPlanarPocket()
    if PlanarPocketDesire > 0 and PlanarPocketTarget ~= nil
    then
        bot:Action_UseAbilityOnEntity(PlanarPocket, PlanarPocketTarget)
        return
    end

    NetherStrikeDesire, NetherStrikeTarget = X.ConsiderNetherStrike()
    if NetherStrikeDesire > 0
    then
        bot:Action_UseAbilityOnEntity(NetherStrike, NetherStrikeTarget)
        return
    end
end

function X.ConsiderChargeOfDarkness()
    if not J.CanCastAbility(ChargeOfDarkness)
    or bot:HasModifier('modifier_spirit_breaker_charge_of_darkness')
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    if not J.IsRetreating(bot) then
        bot.chargeRetreat = false
    end

    local nRadius = ChargeOfDarkness:GetSpecialValueInt('bash_radius')
    local botTarget = J.GetProperTarget(bot)

    for _, enemyHero in pairs(nInRangeEnemy)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not J.IsLocationInChrono(enemyHero:GetLocation())
        then
            local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1600, true, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy
            and #nInRangeAlly >= #nInRangeEnemy
            then
                if enemyHero:IsChanneling()
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

    local nTeamFightLocation = J.GetTeamFightLocation(bot)
    if nTeamFightLocation ~= nil
    and GetUnitToLocationDistance(bot, nTeamFightLocation) > 1600
    and not J.IsInLaningPhase()
    then
        local nTeamFightEnemies = J.GetEnemiesNearLoc(nTeamFightLocation, 1200)
        if nTeamFightEnemies ~= nil and #nTeamFightEnemies >= 1
        and not J.IsLocationInChrono(nTeamFightLocation)
        then
            for _, enemyHero in pairs(nTeamFightEnemies)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsLocationInChrono(enemyHero:GetLocation())
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local target = nil
        local dmg = 0

        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not J.IsLocationInChrono(enemyHero:GetLocation())
            and not enemyHero:HasModifier('modifier_legion_commander_duel')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)
                local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)

                if nInRangeAlly ~= nil and nTargetInRangeAlly
                and #nInRangeAlly >= #nTargetInRangeAlly
                and currDmg > dmg
                then
                    dmg = currDmg
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
	end

	if J.IsRetreating(bot)
    and J.GetHP(bot) < 0.5
    and J.IsValidHero(nInRangeEnemy[1])
    and J.IsInRange(bot, nInRangeEnemy[1], 500)
	then
		for _, creep in pairs(GetUnitList(UNIT_LIST_ENEMY_CREEPS))
		do
			if J.IsValid(creep)
            and GetUnitToUnitDistance(creep, bot) > 1600
            then
                bot.chargeRetreat = true
                return BOT_ACTION_DESIRE_HIGH, creep
			end
		end

        for _, creep in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS))
		do
			if J.IsValid(creep)
            and GetUnitToUnitDistance(creep, bot) > 1600
            then
                bot.chargeRetreat = true
                return BOT_ACTION_DESIRE_HIGH, creep
			end
		end
	end

    if J.IsPushing(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), bot:GetCurrentVisionRange(), nRadius, 0, 0)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
        and nLocationAoE.count >= 4
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[4]
        end
    end

    if J.IsFarming(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), 700, nRadius, 0, 0)

        if J.GetMP(bot) > 0.25
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(700)
            if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
            and nLocationAoE.count >= 2
            then
                local targetCreep = nNeutralCreeps[#nNeutralCreeps]
                if J.IsValid(targetCreep) and J.CanBeAttacked(targetCreep)
                then
                    return BOT_ACTION_DESIRE_HIGH, targetCreep
                end
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(700, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            and nLocationAoE.count >= 3
            then
                local targetCreep = nEnemyLaneCreeps[3]
                if J.IsValid(targetCreep) and J.CanBeAttacked(targetCreep)
                then
                    return BOT_ACTION_DESIRE_HIGH, targetCreep
                end
            end
        end
    end

    if J.IsLaning(bot)
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
	then
        local canKill = 0
        local creepList = {}
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1000, true)
        local nEnemyTowers = bot:GetNearbyTowers(1200, true)
        local bHasGreaterBash = (GreaterBash ~= nil and not GreaterBash:IsNull() and GreaterBash:IsTrained())

        for _, creep in pairs(nEnemyLaneCreeps)
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and J.GetHP(creep) <= 0.33
            then
                local bUnderTower = false
                if nEnemyTowers ~= nil then
                    for _, tower in pairs(nEnemyTowers) do
                        if J.IsValidBuilding(tower)
                        and GetUnitToUnitDistance(creep, tower) <= 700
                        then
                            bUnderTower = true
                            break
                        end
                    end
                end

                if not bUnderTower
                then
                    if J.IsCore(bot)
                    and bHasGreaterBash
                    and J.GetMP(bot) > 0.30
                    and J.GetHP(bot) > 0.45
                    and (nInRangeEnemy == nil or #nInRangeEnemy <= 1)
                    and (J.IsKeyWordUnit('ranged', creep)
                        or J.IsKeyWordUnit('siege', creep)
                        or J.IsKeyWordUnit('flagbearer', creep))
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep
                    end

                    canKill = canKill + 1
                    table.insert(creepList, creep)
                end
            end
        end

        if canKill >= 2
        and J.GetMP(bot) > 0.25
        and J.CanBeAttacked(creepList[1])
        and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
        and bHasGreaterBash and GreaterBash:GetLevel() >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, creepList[2]
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.GetHP(bot) > 0.30 and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
    then
        local nNearbyAllies = J.GetNearbyHeroes(bot, 1600, false, BOT_MODE_NONE)
        if nNearbyAllies ~= nil
        then
            for _, allyHero in pairs(nNearbyAllies)
            do
                if J.IsValidHero(allyHero)
                and allyHero ~= bot
                and not allyHero:IsIllusion()
                and not J.IsMeepoClone(allyHero)
                and not allyHero:HasModifier('modifier_arc_warden_tempest_double')
                and J.IsRetreating(allyHero)
                and J.GetHP(allyHero) < 0.45
                then
                    for _, enemyHero in pairs(nInRangeEnemy)
                    do
                        if J.IsValidHero(enemyHero)
                        and J.CanCastOnNonMagicImmune(enemyHero)
                        and J.CanCastOnTargetAdvanced(enemyHero)
                        and not J.IsSuspiciousIllusion(enemyHero)
                        and not J.IsDisabled(enemyHero)
                        and not J.IsLocationInChrono(enemyHero:GetLocation())
                        and J.IsInRange(allyHero, enemyHero, 700)
                        and (J.IsChasingTarget(enemyHero, allyHero) or enemyHero:GetAttackTarget() == allyHero)
                        then
                            return BOT_ACTION_DESIRE_HIGH, enemyHero
                        end
                    end
                end
            end
        end
    end

    for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
    do
        if J.IsValidHero(allyHero)
        and J.IsGoingOnSomeone(allyHero)
        and not J.IsMeepoClone(allyHero)
        and not allyHero:IsIllusion()
        and not allyHero:HasModifier('modifier_arc_warden_tempest_double')
        then
            local allyTarget = allyHero:GetAttackTarget()
            if J.IsValidTarget(allyTarget)
            and J.CanCastOnNonMagicImmune(allyTarget)
            and not J.IsSuspiciousIllusion(allyTarget)
            and not J.IsLocationInChrono(allyTarget:GetLocation())
            then
                local distance = GetUnitToUnitDistance(bot, allyTarget)
                if (J.IsChasingTarget(allyHero, allyTarget) or J.IsAttacking(allyHero))
                and distance > 600
                and distance < 1900
                then
                    return BOT_ACTION_DESIRE_HIGH, allyTarget
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderBulldoze()
    if not J.CanCastAbility(Bulldoze)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local botTarget = J.GetProperTarget(bot)

    if bot:HasModifier('modifier_spirit_breaker_charge_of_darkness')
    then
        if bot:WasRecentlyDamagedByAnyHero(1)
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        local nCloseEnemies = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)
        if nCloseEnemies ~= nil
        then
            for _, enemyHero in pairs(nCloseEnemies)
            do
                if J.IsValidHero(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end

        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 600)
        and bot:WasRecentlyDamagedByAnyHero(1)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
		then
            return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsRetreating(bot)
	then
        if J.IsValidHero(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], 600)
        and J.IsChasingTarget(nInRangeEnemy[1], bot)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderNetherStrike()
    if not J.CanCastAbility(NetherStrike)
    or bot:IsRooted()
    or bot:HasModifier('modifier_spirit_breaker_charge_of_darkness')
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = NetherStrike:GetCastRange()
    local nDamage = NetherStrike:GetSpecialValueInt('damage')
    if nDamage == nil or nDamage <= 0 then nDamage = 50 + NetherStrike:GetLevel() * 100 end

    for _, enemyHero in pairs(nInRangeEnemy)
    do
        if J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanCastOnMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not J.IsLocationInChrono(enemyHero:GetLocation())
        then
            if enemyHero:IsChanneling()
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end

            if J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local target = nil
        local dmg = 0

        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.CanCastOnMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not J.IsLocationInChrono(enemyHero:GetLocation())
            and not enemyHero:HasModifier('modifier_legion_commander_duel')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)
                local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)

                if nInRangeAlly ~= nil and nTargetInRangeAlly
                and #nInRangeAlly >= #nTargetInRangeAlly
                and currDmg > dmg
                then
                    dmg = currDmg
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
	end

    local nNearbyAllies = J.GetNearbyHeroes(bot, nCastRange + 500, false, BOT_MODE_NONE)
    if nNearbyAllies ~= nil and nInRangeEnemy ~= nil
    then
        for _, allyHero in pairs(nNearbyAllies)
        do
            if J.IsValidHero(allyHero)
            and allyHero ~= bot
            and not allyHero:IsIllusion()
            and not J.IsMeepoClone(allyHero)
            and not allyHero:HasModifier('modifier_arc_warden_tempest_double')
            and J.IsRetreating(allyHero)
            and J.GetHP(allyHero) < 0.45
            then
                for _, enemyHero in pairs(nInRangeEnemy)
                do
                    if J.IsValidHero(enemyHero)
                    and J.IsInRange(bot, enemyHero, nCastRange)
                    and J.CanCastOnMagicImmune(enemyHero)
                    and not J.IsSuspiciousIllusion(enemyHero)
                    and not J.IsDisabled(enemyHero)
                    and not J.IsLocationInChrono(enemyHero:GetLocation())
                    and J.IsInRange(allyHero, enemyHero, 650)
                    and (J.IsChasingTarget(enemyHero, allyHero) or enemyHero:GetAttackTarget() == allyHero)
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero
                    end
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderPlanarPocket()
    if not J.CanCastAbility(PlanarPocket)
    or bot:HasModifier('modifier_spirit_breaker_charge_of_darkness')
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = PlanarPocket:GetCastRange()
    if nCastRange == nil or nCastRange <= 0 then nCastRange = 700 end

    local nRadius = PlanarPocket:GetSpecialValueInt('radius')
    if nRadius == nil or nRadius <= 0 then nRadius = 900 end

    local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
    if nAllyHeroes == nil then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local bInTeamFight = J.IsInTeamFight(bot, 1200)
    local bestAlly = nil
    local lowestHP = 1.1

    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and not allyHero:IsIllusion()
        and not allyHero:IsInvulnerable()
        and not J.IsMeepoClone(allyHero)
        and not allyHero:HasModifier('modifier_arc_warden_tempest_double')
        then
            local nAllyInRangeEnemy = J.GetEnemiesNearLoc(allyHero:GetLocation(), nRadius)
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            then
                local allyHP = J.GetHP(allyHero)
                local bNeedsProtection = J.IsDisabled(allyHero)
                    or (J.IsRetreating(allyHero) and (allyHero:WasRecentlyDamagedByAnyHero(1.5) or allyHP < 0.7))
                    or (bInTeamFight and (allyHero:WasRecentlyDamagedByAnyHero(1.5) or allyHP < 0.75))
                    or (allyHero:WasRecentlyDamagedByAnyHero(1.5) and allyHP < 0.65)

                if bNeedsProtection and allyHP < lowestHP
                then
                    lowestHP = allyHP
                    bestAlly = allyHero
                end
            end
        end
    end

    if bestAlly ~= nil
    then
        return BOT_ACTION_DESIRE_HIGH, bestAlly
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X