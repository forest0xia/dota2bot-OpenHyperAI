local X = {}
local bot = GetBot()

local Utils = require( GetScriptDirectory()..'/FunLib/utils' )
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

if Utils.GetLoneDruid(bot).hero == nil then Utils.GetLoneDruid(bot).hero = bot end

local tTalentTreeList = {
    ['t25'] = {10, 0},
    ['t20'] = {10, 0},
    ['t15'] = {10, 0},
    ['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
    {1,2,1,2,1,6,1,2,3,2,6,3,3,3,6},--core (pos1/2/3)
    {1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--support (pos4/5: earlier Savage Roar peel)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

local sUtility = {"item_butterfly", "item_disperser", "item_skadi", "item_monkey_king_bar"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

sRoleItemsBuyList['pos_1'] = {
    "item_ranged_carry_outfit",
    "item_orb_of_corrosion",
    "item_maelstrom",
    "item_mjollnir",
    "item_ultimate_scepter",
    "item_black_king_bar",
    "item_invis_sword",
    "item_silver_edge",
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    nUtility,
    "item_satanic",
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",
}

sRoleItemsBuyList['pos_1_w_bear'] = sRoleItemsBuyList['pos_1']
sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']
sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']
sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_ancient_janggo",
    "item_vladmir",--
    "item_glimmer_cape",--
    "item_solar_crest",--
    "item_aghanims_shard",
    "item_boots_of_bearing",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_arcane_boots",
    "item_mekansm",
    "item_glimmer_cape",--
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_aghanims_shard",
    "item_solar_crest",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_invis_sword",
    "item_wraith_band",

    "item_silver_edge",
    "item_orb_of_corrosion",

    "item_travel_boots",
    "item_power_treads",

    "item_solar_crest",
    "item_blood_grenade",

    "item_lotus_orb",
    "item_blood_grenade",

    "item_lotus_orb",
    "item_magic_wand",

    "item_sheepstick",
    "item_blood_grenade",

    "item_sheepstick",
    "item_magic_wand",
}

if Utils.GetLoneDruid(bot).roleType == nil then
    Utils.GetLoneDruid(bot).roleType = 'pos_1_w_bear'
end


if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Entangle          = bot:GetAbilityByName('lone_druid_entangle')
local SummonSpiritBear  = bot:GetAbilityByName('lone_druid_spirit_bear')
-- local SpiritLink        = bot:GetAbilityByName('lone_druid_spirit_link')
local SavageRoar        = bot:GetAbilityByName('lone_druid_savage_roar')
local TrueForm          = bot:GetAbilityByName('lone_druid_true_form')

local EntangleDesire, EntangleLocation
local SummonSpiritBearDesire
local SavageRoarDesire
local TrueFormDesire

local botTarget

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    Entangle = bot:GetAbilityByName('lone_druid_entangle')
    SummonSpiritBear = bot:GetAbilityByName('lone_druid_spirit_bear')
    SavageRoar = bot:GetAbilityByName('lone_druid_savage_roar')
    TrueForm = bot:GetAbilityByName('lone_druid_true_form')

    botTarget = J.GetProperTarget(bot)

    TrueFormDesire = X.ConsiderTrueForm()
    if TrueFormDesire > 0
    then
        bot:Action_UseAbility(TrueForm)
        return
    end

    SavageRoarDesire = X.ConsiderSavageRoar()
    if SavageRoarDesire > 0
    then
        bot:Action_UseAbility(SavageRoar)
        return
    end

    EntangleDesire, EntangleLocation = X.ConsiderEntangle()
    if EntangleDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Entangle, EntangleLocation)
        return
    end

    SummonSpiritBearDesire = X.ConsiderSummonSpiritBear()
    if SummonSpiritBearDesire > 0
    then
        bot:Action_UseAbility(SummonSpiritBear)
        return
    end
end

function X.ConsiderEntangle()
    if Entangle == nil or not J.CanCastAbility(Entangle)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, Entangle:GetCastRange())
    if nCastRange <= 0 then nCastRange = 700 end

    local nRadius = Entangle:GetSpecialValueInt('active_radius')
    if nRadius <= 0 then nRadius = 350 end

    if not J.IsRealInvisible(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if nLocationAoE.count >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        and J.CanCastOnMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, 0.3)
        end
    end

    if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(enemyHero, 0.3)
            end
        end
    end

    -- Proactive support Entangle peel on enemies chasing a retreating ally
    local nNearbyAllies = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
    local nNearbyEnemies = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    for _, allyHero in pairs(nNearbyAllies)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and J.IsRetreating(allyHero)
        and J.GetHP(allyHero) < 0.55
        and allyHero:WasRecentlyDamagedByAnyHero(2.0)
        then
            for _, enemyHero in pairs(nNearbyEnemies)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnMagicImmune(enemyHero)
                and J.IsChasingTarget(enemyHero, allyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(enemyHero, 0.3)
                end
            end
        end
    end

    local bSupYieldLane = (J.IsLaning(bot) or J.IsInLaningPhase())
        and not J.IsCore(bot)
        and J.IsThereNonSelfCoreNearby(1200)

    if (J.IsFarming(bot) or (J.IsPushing(bot) and not bSupYieldLane))
    and not J.IsRealInvisible(bot)
    and J.GetMP(bot) > 0.45
    then
        local nCreepAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if nCreepAoE.count >= 3
        then
            return BOT_ACTION_DESIRE_MODERATE, nCreepAoE.targetloc
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderSummonSpiritBear()
    if SummonSpiritBear == nil or not J.CanCastAbility(SummonSpiritBear) or Utils.GetLoneDruid(bot).roleType ~= 'pos_1_w_bear'
    then
        return BOT_ACTION_DESIRE_NONE
    end

	if Utils.GetLoneDruid(bot).bear == nil or not Utils.GetLoneDruid(bot).bear:IsAlive()
    then
		return BOT_ACTION_DESIRE_HIGH
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSavageRoar()
    if SavageRoar == nil or not J.CanCastAbility(SavageRoar)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nRadius = SavageRoar:GetSpecialValueInt('radius')
    if nRadius <= 0 then nRadius = 350 end

    local nInRangeEnemy = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(nInRangeEnemy) do
        if J.IsValidTarget(enemyHero)
        and enemyHero:IsChanneling()
        and not J.IsSuspiciousIllusion(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsRetreating(bot) or J.GetHP(bot) < 0.45
    then
        for _, enemyHero in pairs(nInRangeEnemy) do
            if J.IsValidTarget(enemyHero)
            and (J.IsChasingTarget(enemyHero, bot)
                or J.IsAttacking(enemyHero))
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    -- Proactive support ally peel: cast Savage Roar to fear enemies attacking/chasing a low-HP or retreating ally
    local nNearbyAllies = J.GetNearbyHeroes(bot, nRadius + 300, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nNearbyAllies) do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and not allyHero:IsIllusion()
        and (J.IsRetreating(allyHero) or J.GetHP(allyHero) < 0.55)
        and allyHero:WasRecentlyDamagedByAnyHero(2.0)
        then
            for _, enemyHero in pairs(nInRangeEnemy) do
                if J.IsValidTarget(enemyHero)
                and (J.IsChasingTarget(enemyHero, allyHero) or enemyHero:GetAttackTarget() == allyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderTrueForm()
    if TrueForm == nil
    or TrueForm:IsHidden()
    or not J.CanCastAbility(TrueForm)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, bot:GetCurrentVisionRange())
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            and J.GetHP(bot) < 0.85
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    if J.IsInTeamFight(bot, 1200) and J.GetHP(bot) < 0.85 then
        return BOT_ACTION_DESIRE_HIGH
    end

    if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1000)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and J.GetHP(bot) < 0.45
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(1.5))
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE
end

return X