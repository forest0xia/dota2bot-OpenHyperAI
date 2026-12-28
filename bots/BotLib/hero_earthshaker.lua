local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
    [1] = {--pos1,2,3
        ['t25'] = {0, 10},
        ['t20'] = {0, 10},
        ['t15'] = {10, 0},
        ['t10'] = {10, 0},
    },
    [2] = {--pos4,5
        ['t25'] = {0, 10},
        ['t20'] = {0, 10},
        ['t15'] = {10, 0},
        ['t10'] = {10, 0},
    },
}

local tAllAbilityBuildList = {
    {1,2,3,2,2,6,2,3,3,3,6,1,1,1,6},--pos1,2,3
    {1,2,3,3,3,6,3,1,1,1,6,2,2,2,6},--pos4,5
}

local nAbilityBuildList = tAllAbilityBuildList[2]
local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2])
if sRole == 'pos_1' or sRole == 'pos_2' or sRole == 'pos_3'
then
    nAbilityBuildList = tAllAbilityBuildList[1]
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1])
end

local sRoleItemsBuyList = {}


sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_soul_ring",
	"item_blink",
	"item_ultimate_scepter",
	"item_black_king_bar",
	"item_octarine_core",
	"item_aghanims_shard",
	"item_ultimate_scepter_2",
	"item_refresher",
	"item_overwhelming_blink",
	"item_greater_crit",
	"item_moon_shard",
	"item_travel_boots",
	"item_travel_boots_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_soul_ring",
	"item_blink",
	"item_ultimate_scepter",
	"item_black_king_bar",
	"item_octarine_core",
	"item_aghanims_shard",
	"item_ultimate_scepter_2",
	"item_refresher",
	"item_overwhelming_blink",
	"item_shivas_guard",
	"item_moon_shard",
	"item_travel_boots",
	"item_travel_boots_2",
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_blink",
	"item_force_staff",
	"item_aghanims_shard",
	"item_black_king_bar",
	"item_octarine_core",
	"item_refresher",
	"item_overwhelming_blink",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_travel_boots",
	"item_travel_boots_2",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_blink",
	"item_glimmer_cape",
	"item_aghanims_shard",
	"item_force_staff",
	"item_octarine_core",
	"item_wind_waker",
	"item_overwhelming_blink",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_guardian_greaves",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_blink",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_magic_wand",

	"item_octarine_core",
	"item_soul_ring",

	"item_octarine_core",
	"item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Fissure       = bot:GetAbilityByName('earthshaker_fissure')
local EnchantTotem  = bot:GetAbilityByName('earthshaker_enchant_totem')
local Aftershock    = bot:GetAbilityByName('earthshaker_aftershock')
local EchoSlam      = bot:GetAbilityByName('earthshaker_echo_slam')

local FissureDesire, FissureLocation
local EnchantTotemDesire, EnchantTotemLocation, WantToJump
local EchoSlamDesire

local BlinkSlamDesire, BlinkSlamLocation
local TotemSlamDesire, TotemSlamLocation

local Blink

local botTarget

function X.SkillsComplement()
	Fissure = bot:GetAbilityByName('earthshaker_fissure')
	EnchantTotem = bot:GetAbilityByName('earthshaker_enchant_totem')
	Aftershock = bot:GetAbilityByName('earthshaker_aftershock')
	EchoSlam = bot:GetAbilityByName('earthshaker_echo_slam')

	if J.CanNotUseAbility(bot)
    or bot:NumQueuedActions() > 0
    then return end

    botTarget = J.GetProperTarget(bot)

    BlinkSlamDesire, BlinkSlamLocation = X.ConsiderBlinkSlam()
    if BlinkSlamDesire > 0
    then
        bot:Action_ClearActions(false)

        bot:ActionQueue_UseAbilityOnLocation(Blink, BlinkSlamLocation)
        bot:ActionQueue_Delay(0.1)
        bot:ActionQueue_UseAbility(EchoSlam)
        return
    end

    TotemSlamDesire, TotemSlamLocation = X.ConsiderTotemSlam()
    if TotemSlamDesire > 0
    then
        local nLeapDuration = (EnchantTotem ~= nil and not EnchantTotem:IsNull() and EnchantTotem:GetSpecialValueFloat('scepter_leap_duration') or 0)

        bot:Action_ClearActions(false)
        bot:ActionQueue_UseAbilityOnLocation(EnchantTotem, TotemSlamLocation)
        bot:ActionQueue_Delay(nLeapDuration + 0.1)
        bot:ActionQueue_UseAbility(EchoSlam)
        return
    end

    EchoSlamDesire = X.ConsiderEchoSlam()
    if EchoSlamDesire > 0
    then
        bot:Action_UseAbility(EchoSlam)
        return
    end

    EnchantTotemDesire, EnchantTotemLocation, WantToJump = X.ConsiderEnchantTotem()
    if EnchantTotemDesire > 0
    then
        if bot:HasScepter()
        then
            if WantToJump
            then
                bot:Action_UseAbilityOnLocation(EnchantTotem, EnchantTotemLocation)
            else
                bot:Action_UseAbilityOnEntity(EnchantTotem, bot)
            end

            return
        else
            bot:Action_UseAbility(EnchantTotem)
            return
        end
    end

    FissureDesire, FissureLocation = X.ConsiderFissure()
    if FissureDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Fissure, FissureLocation)
        return
    end
end

function X.ConsiderFissure()
    if not J.CanCastAbility(Fissure)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, Fissure:GetCastRange())
	local nCastPoint = Fissure:GetCastPoint()
	local nRadius = Fissure:GetSpecialValueInt('fissure_radius')
    local nDamage = Fissure:GetSpecialValueInt('fissure_damage')
    local nAbilityLevel = Fissure:GetLevel()

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            if enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end

            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nCastPoint)
            end
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot,1400, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and allyHero:GetActiveModeDesire() >= 0.5
        and not allyHero:IsIllusion()
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not J.IsChasingTarget(nAllyInRangeEnemy[1], bot)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetExtrapolatedLocation(nCastPoint + 0.1)
            end
        end
    end

	if J.IsInTeamFight(bot)
	then
        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nCastRange + 300)
        local target = nil
        local dmg = 0

        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local currDmg = enemyHero:GetEstimatedDamageToTarget(false, bot, 5, DAMAGE_TYPE_ALL)
                if currDmg > dmg
                then
                    dmg = currDmg
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            nInRangeEnemy = J.GetEnemiesNearLoc(target:GetLocation(), nRadius)
            if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
            else
                return BOT_ACTION_DESIRE_HIGH, target:GetExtrapolatedLocation(nCastPoint)
            end
        end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), nRadius)
                if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
                else
                    return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nCastPoint)
                end
            end
		end
	end

	if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeEnemy > #nInRangeAlly
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and J.IsChasingTarget(nInRangeEnemy[1], bot)
        and bot:WasRecentlyDamagedByAnyHero(2)
        and not J.IsInRange(bot, nInRangeEnemy[1], 300)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        then
            local firstEnemy = nInRangeEnemy[1]
            if J.IsValidHero(firstEnemy)
            then
                local nEnemiesNearFirst = J.GetEnemiesNearLoc(firstEnemy:GetLocation(), nRadius)
                if nEnemiesNearFirst ~= nil and #nEnemiesNearFirst >= 1
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemiesNearFirst)
                else
                    return BOT_ACTION_DESIRE_HIGH, firstEnemy:GetLocation()
                end
            end
        end
    end

    nEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)
    local nManaCost = Fissure:GetManaCost()
    local nEchoManaCost = (EchoSlam ~= nil and not EchoSlam:IsNull() and EchoSlam:GetManaCost() or 0)
	if (J.IsPushing(bot) or J.IsDefending(bot))
    and bot:GetMana() - nManaCost > nEchoManaCost + 100
    and nAbilityLevel >= 3
    and nEnemyHeroes ~= nil and #nEnemyHeroes == 0
    and not J.IsThereNonSelfCoreNearby(1000)
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
		and J.CanBeAttacked(nEnemyLaneCreeps[1])
		then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
		end
	end

	--Farming: use Fissure on neutral creeps
	if J.IsFarming(bot) and J.GetManaAfter(Fissure:GetManaCost()) > 0.4
	and nAbilityLevel >= 2
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 3
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nNeutralCreeps)
		end
		local nLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
		if nLaneCreeps ~= nil and #nLaneCreeps >= 4
		and J.CanBeAttacked(nLaneCreeps[1])
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nLaneCreeps)
		end
	end

	--Roshan: use Fissure on Roshan
	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.GetManaAfter(Fissure:GetManaCost()) > 0.4
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if J.IsLaning(bot)
    and J.IsInLaningPhase()
    and J.GetManaAfter(Fissure:GetManaCost()) > 0.45
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(math.min(nCastRange, 1600), true)
        for _, creep in pairs(nEnemyLaneCreeps or {})
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            and J.CanCastOnNonMagicImmune(creep)
            and (J.IsKeyWordUnit('ranged', creep)
                or J.IsKeyWordUnit('siege', creep)
                or J.IsKeyWordUnit('flagbearer', creep))
            and J.WillKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL, nCastPoint)
            then
                return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderEnchantTotem()
    if not J.CanCastAbility(EnchantTotem)
    then
        return BOT_ACTION_DESIRE_NONE, 0, false
    end

    local nCastRange = 0
    if bot:HasScepter()
    then
        nCastRange = EnchantTotem:GetCastRange()
        if nCastRange == nil or nCastRange <= 0
        then
            nCastRange = 950
        end
    end
	local nRadius = (Aftershock ~= nil and not Aftershock:IsNull() and Aftershock:GetSpecialValueInt('aftershock_range') or 0)
    local nLeapDuration = EnchantTotem:GetSpecialValueFloat('scepter_leap_duration')

	if bot:HasScepter() and J.IsStuck(bot)
	then
		return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetTeamFountain(), nCastRange), true
	end

	if J.IsInTeamFight(bot)
	then
        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)
        local nInRangeIllusion = J.GetIllusionsNearLoc(bot:GetLocation(), nRadius)

		if bot:HasScepter()
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nLeapDuration, 0)
            nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

            if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy), true
            end

            nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
            if nInRangeIllusion ~= nil and #nInRangeIllusion >= 2
            and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
            then
                return BOT_ACTION_DESIRE_HIGH, 0, false
            end
		else
            if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, 0, false
            end

            nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
            if nInRangeIllusion ~= nil and #nInRangeIllusion >= 2
            and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
            then
                return BOT_ACTION_DESIRE_HIGH, 0, false
            end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                if bot:HasScepter()
                then
                    if J.IsInRange(bot, botTarget, nCastRange)
                    and not J.IsInRange(bot, botTarget, nRadius)
                    and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    then
                        return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nLeapDuration), true
                    else
                        if J.IsInRange(bot, botTarget, nRadius - 50)
                        then
                            return BOT_ACTION_DESIRE_HIGH, 0, false
                        end
                    end
                else
                    if J.IsInRange(bot, botTarget, nRadius - 50)
                    then
                        return BOT_ACTION_DESIRE_HIGH, 0, false
                    end
                end
            end
		end
	end

    if J.IsRetreating(bot)
    and bot:GetActiveModeDesire() > 0.7
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    if bot:HasScepter()
                    then
                        return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetTeamFountain(), nCastRange), true
                    else
                        if J.IsInRange(bot, enemyHero, nRadius)
                        then
                            return BOT_ACTION_DESIRE_HIGH, 0, false
                        end
                    end
                end
            end
        end
    end

    local nManaCost = EnchantTotem:GetManaCost()
    local nFissureManaCost = (Fissure ~= nil and not Fissure:IsNull() and Fissure:GetManaCost() or 0)
    local nEchoManaCost = (EchoSlam ~= nil and not EchoSlam:IsNull() and EchoSlam:GetManaCost() or 0)
    if (J.IsPushing(bot) or J.IsDefending(bot))
    and bot:GetMana() - nManaCost > nFissureManaCost * 2
    and bot:GetMana() - nManaCost > nEchoManaCost + 100
    and not bot:HasModifier('modifier_earthshaker_enchant_totem')
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1400, true)

        if bot:HasScepter()
        then
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            and J.CanBeAttacked(nEnemyLaneCreeps[1])
            and not J.IsRunning(nEnemyLaneCreeps[1])
            then
                local nCreepCount = J.GetNearbyAroundLocationUnitCount(true, false, nRadius, nEnemyLaneCreeps[1]:GetLocation())
                if nCreepCount >= 3
                then
                    return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[1]:GetLocation(), true
                end
            end

            if J.IsValidBuilding(botTarget)
            and J.CanBeAttacked(botTarget)
            and J.IsInRange(bot, botTarget, bot:GetAttackRange() + 150)
            and J.IsAttacking(bot)
            then
                return BOT_ACTION_DESIRE_HIGH, 0, false
            end
        else
            nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            and J.CanBeAttacked(nEnemyLaneCreeps[1])
            then
                return BOT_ACTION_DESIRE_HIGH, 0, false
            end

            if J.IsValidBuilding(botTarget)
            and J.CanBeAttacked(botTarget)
            and J.IsInRange(bot, botTarget, bot:GetAttackRange() + 150)
            and J.IsAttacking(bot)
            then
                return BOT_ACTION_DESIRE_HIGH, 0, false
            end
        end
    end

    if J.IsFarming(bot)
    and not bot:HasModifier('modifier_earthshaker_enchant_totem')
    and J.GetManaAfter(nManaCost) > 0.30
    then
        local nFarmRadius = nRadius > 0 and nRadius or (bot:GetAttackRange() + 150)

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nFarmRadius)
        local nValidNeutralCount = 0
        local bHasLargeOrAncient = false
        for _, creep in pairs(nNeutralCreeps or {})
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            then
                nValidNeutralCount = nValidNeutralCount + 1
                if creep:IsAncientCreep() or creep:GetHealth() > 250
                then
                    bHasLargeOrAncient = true
                end
            end
        end

        if nValidNeutralCount >= 2 or (nValidNeutralCount >= 1 and bHasLargeOrAncient)
        then
            return BOT_ACTION_DESIRE_HIGH, 0, false
        end

        local nLaneCreeps = bot:GetNearbyLaneCreeps(nFarmRadius, true)
        if nLaneCreeps ~= nil and #nLaneCreeps >= 3
        and J.CanBeAttacked(nLaneCreeps[1])
        then
            return BOT_ACTION_DESIRE_HIGH, 0, false
        end

        if bot:HasScepter()
        and not bot:IsRooted()
        and nCastRange > nFarmRadius
        then
            local nLeapSearchRange = math.min(nCastRange, 1600)
            local nFarNeutrals = bot:GetNearbyNeutralCreeps(nLeapSearchRange)
            local tValidFarNeutrals = {}
            local hLargeFarNeutral = nil
            for _, creep in pairs(nFarNeutrals or {})
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                then
                    table.insert(tValidFarNeutrals, creep)
                    if hLargeFarNeutral == nil and (creep:IsAncientCreep() or creep:GetHealth() > 250)
                    then
                        hLargeFarNeutral = creep
                    end
                end
            end

            if #tValidFarNeutrals >= 2 or (#tValidFarNeutrals >= 1 and hLargeFarNeutral ~= nil)
            then
                local vTargetLoc = #tValidFarNeutrals >= 2 and J.GetCenterOfUnits(tValidFarNeutrals) or hLargeFarNeutral:GetLocation()
                if vTargetLoc ~= nil
                then
                    local nDist = GetUnitToLocationDistance(bot, vTargetLoc)
                    if nDist > nFarmRadius and nDist <= nCastRange
                    then
                        return BOT_ACTION_DESIRE_HIGH, vTargetLoc, true
                    end
                end
            end

            local nFarLaneCreeps = bot:GetNearbyLaneCreeps(nLeapSearchRange, true)
            if nFarLaneCreeps ~= nil and #nFarLaneCreeps >= 3
            and J.CanBeAttacked(nFarLaneCreeps[1])
            then
                local vTargetLoc = J.GetCenterOfUnits(nFarLaneCreeps)
                if vTargetLoc ~= nil
                then
                    local nDist = GetUnitToLocationDistance(bot, vTargetLoc)
                    if nDist > nFarmRadius and nDist <= nCastRange
                    then
                        return BOT_ACTION_DESIRE_HIGH, vTargetLoc, true
                    end
                end
            end
        end
    end

    if J.IsLaning(bot)
    and J.IsInLaningPhase()
    then
        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)
        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        and not nInRangeEnemy[1]:HasModifier('modifier_abaddon_borrowed_time')
        then
            return BOT_ACTION_DESIRE_HIGH, 0, false
        end

        if not bot:HasModifier('modifier_earthshaker_enchant_totem')
        and J.GetManaAfter(nManaCost) > 0.35
        and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
        then
            local nTotemPct = EnchantTotem:GetSpecialValueInt('totem_damage_percentage')
            if nTotemPct == nil or nTotemPct <= 0
            then
                nTotemPct = EnchantTotem:GetLevel() * 100
            end
            local nTotemDamage = bot:GetAttackDamage() * (1 + nTotemPct / 100)
            local nAttackPoint = (bot.GetAttackPoint and bot:GetAttackPoint()) or 0.467
            local nDelay = EnchantTotem:GetCastPoint() + nAttackPoint

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(bot:GetAttackRange() + 150, true)
            for _, creep in pairs(nEnemyLaneCreeps or {})
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep)
                    or J.IsKeyWordUnit('siege', creep)
                    or J.IsKeyWordUnit('flagbearer', creep))
                and J.WillKillTarget(creep, nTotemDamage, DAMAGE_TYPE_PHYSICAL, nDelay)
                then
                    return BOT_ACTION_DESIRE_HIGH, 0, false
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, 0, false
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, 0, false
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0, false
end

local function GetNonMagicImmuneEnemies(enemyList)
    local result = {}
    if enemyList ~= nil
    then
        for _, enemyHero in pairs(enemyList)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            then
                table.insert(result, enemyHero)
            end
        end
    end
    return result
end

function X.ConsiderEchoSlam()
    if not J.CanCastAbility(EchoSlam)
    then
        return BOT_ACTION_DESIRE_NONE
    end

	local nRadius = EchoSlam:GetSpecialValueInt('echo_slam_echo_range')

	if J.IsInTeamFight(bot, 1200)
	then
        local nInRangeEnemy = GetNonMagicImmuneEnemies(J.GetEnemiesNearLoc(bot:GetLocation(), nRadius / 2))
        if #nInRangeEnemy >= 2
        then
            return BOT_ACTION_DESIRE_HIGH
        end
	end

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nRadius / 2)
        -- and J.IsCore(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        and not botTarget:HasModifier('modifier_item_aeon_disk_buff')
        and not botTarget:IsInvulnerable()
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            then
                if #nInRangeAlly <= 1 and #nInRangeEnemy <= 1
                then
                    if botTarget:IsChanneling()
                    then
                        return BOT_ACTION_DESIRE_HIGH
                    end

                    if botTarget:GetHealth() <= bot:GetEstimatedDamageToTarget(true, botTarget, 5, DAMAGE_TYPE_ALL)
                    then
                        return BOT_ACTION_DESIRE_HIGH
                    end
                end

                if #nInRangeEnemy > #nInRangeAlly
                then
                    if botTarget:GetHealth() <= bot:GetEstimatedDamageToTarget(true, botTarget, 5, DAMAGE_TYPE_ALL)
                    then
                        return BOT_ACTION_DESIRE_HIGH
                    end
                end

                if #nInRangeAlly >= #nInRangeEnemy
                and not (#nInRangeAlly >= #nInRangeEnemy + 2)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

-- Blink > Echo
function X.ConsiderBlinkSlam()
    if X.CanDoBlinkSlam()
    then
        local nCastRange = 1199
        local nRadius = (EchoSlam ~= nil and not EchoSlam:IsNull() and EchoSlam:GetSpecialValueInt('echo_slam_echo_range') or 0)

        if J.IsGoingOnSomeone(bot)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            local nInRangeEnemy = GetNonMagicImmuneEnemies(J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius / 2))

            if #nInRangeEnemy >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.CanDoBlinkSlam()
    if X.HasBlink()
    and J.CanCastAbility(EchoSlam)
    then
        local nManaCost = EchoSlam:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            bot.shouldBlink = true
            return true
        end
    end

    bot.shouldBlink = false
    return false
end

-- Enchant Totem > Echo
function X.ConsiderTotemSlam()
    if X.CanDoTotemSlam()
    then
        local nETCastRange = 0
        if bot:HasScepter() and EnchantTotem ~= nil and not EnchantTotem:IsNull()
        then
            nETCastRange = EnchantTotem:GetCastRange()
            if nETCastRange == nil or nETCastRange <= 0
            then
                nETCastRange = 950
            end
        end
        local nETLeapDuration = (EnchantTotem ~= nil and not EnchantTotem:IsNull() and EnchantTotem:GetSpecialValueFloat('scepter_leap_duration') or 0)
        local nRadius = (EchoSlam ~= nil and not EchoSlam:IsNull() and EchoSlam:GetSpecialValueInt('echo_slam_echo_range') or 0)

        if J.IsInTeamFight(bot, 1200)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nETCastRange, nRadius, nETLeapDuration, 0)
            local nInRangeEnemy = GetNonMagicImmuneEnemies(J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius / 2))

            if #nInRangeEnemy >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.CanDoTotemSlam()
    if bot:HasScepter()
    and J.CanCastAbility(EnchantTotem)
    and J.CanCastAbility(EchoSlam)
    then
        local nManaCost = EnchantTotem:GetManaCost() + EchoSlam:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            return true
        end
    end

    return false
end

function X.CanJump()
    if bot:HasScepter()
    and J.CanCastAbility(EnchantTotem)
    then
        return true
    end

    return false
end

function X.HasBlink()
    local blink = nil

    for i = 0, 5
    do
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