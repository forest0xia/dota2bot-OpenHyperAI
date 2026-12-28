local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {0, 10},
						['t20'] = {0, 10},
						['t15'] = {10, 0},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
                        {1,3,1,3,1,6,1,3,3,2,2,6,2,2,6},--pos1,2
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--pos3
						{2,1,2,1,2,6,2,1,1,3,6,3,3,3,6},--support (pos4/5: max Howl + Wolves utility!)
}

local nAbilityBuildList = tAllAbilityBuildList[1]
if sRole == 'pos_1' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_2' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_3' then nAbilityBuildList = tAllAbilityBuildList[2] end
if sRole == 'pos_4' or sRole == 'pos_5' then nAbilityBuildList = tAllAbilityBuildList[3] end

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sUtility = {"item_pipe", "item_lotus_orb", "item_heavens_halberd", "item_crimson_guard"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_double_circlet",

    "item_magic_wand",
    "item_double_bracer",
    "item_power_treads",
    "item_ring_of_basilius",
    "item_echo_sabre",
    "item_manta",--
    "item_aghanims_shard",
    "item_harpoon",--
    "item_orchid",
    "item_black_king_bar",--
    "item_bloodthorn",--
    "item_skadi",--
    "item_moon_shard",
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_double_circlet",

    "item_bottle",
    "item_magic_wand",
    "item_double_bracer",
    "item_power_treads",
    "item_ring_of_basilius",
    "item_echo_sabre",
    "item_manta",--
    "item_aghanims_shard",
    "item_harpoon",--
    "item_black_king_bar",--
    "item_orchid",
    "item_bloodthorn",--
    "item_travel_boots",
    "item_skadi",--
    "item_moon_shard",
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_magic_stick",
    "item_quelling_blade",

    "item_magic_wand",
    "item_helm_of_the_dominator",--
    "item_vladmir",
    "item_ristuls_devotion",--
    "item_aghanims_shard",
    "item_black_king_bar",--
    "item_assault",--
    nUtility,--
    "item_travel_boots",
    "item_moon_shard",
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_vladmir",--
    "item_ancient_janggo",
    "item_pavise",
    "item_solar_crest",--
    "item_glimmer_cape",--
    "item_aghanims_shard",
    "item_boots_of_bearing",--
    "item_pipe",--
    "item_lotus_orb",--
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
    "item_vladmir",--
    "item_glimmer_cape",--
    "item_force_staff",--
    "item_aghanims_shard",
    "item_mekansm",
    "item_guardian_greaves",--
    "item_pavise",
    "item_solar_crest",--
    "item_lotus_orb",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_manta",
    "item_bottle",

    "item_manta",
    "item_bracer",

    "item_harpoon",
    "item_ring_of_basilius",

    "item_black_king_bar",
    "item_quelling_blade",

    "item_black_king_bar",
    "item_magic_wand",

    "item_travel_boots",
    "item_power_treads",

    "item_solar_crest",
    "item_blood_grenade",

    "item_pipe",
    "item_blood_grenade",

    "item_pipe",
    "item_magic_wand",

    "item_lotus_orb",
    "item_blood_grenade",

    "item_lotus_orb",
    "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local SummonWolves  = bot:GetAbilityByName('lycan_summon_wolves')
local Howl          = bot:GetAbilityByName('lycan_howl')
local FeralImpulse  = bot:GetAbilityByName('lycan_feral_impulse')
local WolfBite      = bot:GetAbilityByName('lycan_wolf_bite')
local ShapeShift    = bot:GetAbilityByName('lycan_shapeshift')

local SummonWolvesDesire
local HowlDesire
local WolfBiteDesire, WolfBiteTarget
local ShapeShiftDesire

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    SummonWolves = bot:GetAbilityByName('lycan_summon_wolves')
    Howl = bot:GetAbilityByName('lycan_howl')
    FeralImpulse = bot:GetAbilityByName('lycan_feral_impulse')
    WolfBite = bot:GetAbilityByName('lycan_wolf_bite')
    ShapeShift = bot:GetAbilityByName('lycan_shapeshift')

    ShapeShiftDesire = X.ConsiderShapeShift()
    if ShapeShiftDesire > 0
    then
        bot:Action_UseAbility(ShapeShift)
        return
    end

    HowlDesire = X.ConsiderHowl()
    if HowlDesire > 0
    then
        bot:Action_UseAbility(Howl)
        return
    end

    SummonWolvesDesire = X.ConsiderSummonWolves()
    if SummonWolvesDesire > 0
    then
        bot:Action_UseAbility(SummonWolves)
        return
    end

    WolfBiteDesire, WolfBiteTarget = X.ConsiderWolfBite()
    if WolfBiteDesire > 0
    then
        bot:Action_UseAbilityOnEntity(WolfBite, WolfBiteTarget)
        return
    end
end

function X.ConsiderSummonWolves()
    if not J.CanCastAbility(SummonWolves)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIES))
    do
        if J.IsValid(unit)
        and string.find( unit:GetUnitName(), "npc_dota_lycan_wolf" )
        then
            return BOT_ACTION_DESIRE_NONE
        end
    end

    local botTarget = J.GetProperTarget(bot)

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and not J.IsSuspiciousIllusion(botTarget)
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if (J.IsPushing(bot) or J.IsDefending(bot) or (J.IsLaning(bot) and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))))
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(800, true)

        if J.IsAttacking(bot)
        then
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            local nEnemyTowers = bot:GetNearbyTowers(600, true)
            if nEnemyTowers ~= nil and #nEnemyTowers >= 1
            and J.CanBeAttacked(nEnemyTowers[1])
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    if J.IsFarming(bot)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(600)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true)

        if J.IsAttacking(bot)
        then
            if (nNeutralCreeps ~= nil and #nNeutralCreeps >= 2)
            or (nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderHowl()
    if not J.CanCastAbility(Howl)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local timeOfDay = J.CheckTimeOfDay()
    local botTarget = J.GetProperTarget(bot)

    if timeOfDay == 'night'
    then
        for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
        do
            if J.IsValidHero(allyHero)
            and not allyHero:IsIllusion()
            then
                if J.IsCore(allyHero)
                and J.IsGoingOnSomeone(allyHero)
                then
                    local allyTarget = allyHero:GetAttackTarget()

                    if J.IsValidTarget(allyTarget)
                    and J.IsInRange(allyHero, allyTarget, allyHero:GetAttackRange() + 150)
                    and allyHero:IsFacingLocation(allyTarget:GetLocation(), 30)
                    and J.IsAttacking(allyHero)
                    and not J.IsSuspiciousIllusion(allyTarget)
                    then
                        return BOT_ACTION_DESIRE_HIGH
                    end
                end
            end
        end

        local nTeamFightLocation = J.GetTeamFightLocation(bot)

        if nTeamFightLocation ~= nil
        then
            if GetUnitToLocationDistance(bot, nTeamFightLocation) > 1600
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    -- Support Howl: reduce enemy armor & attack damage when an allied core is trading/fighting nearby
    if not J.IsCore(bot) and J.GetMP(bot) > 0.35 then
        local nInRangeAlly = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)
        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1 then
            for _, allyHero in pairs(nInRangeAlly) do
                if J.IsValidHero(allyHero)
                and allyHero ~= bot
                and not allyHero:IsIllusion()
                and J.IsCore(allyHero)
                and (J.IsGoingOnSomeone(allyHero) or allyHero:WasRecentlyDamagedByAnyHero(2.0))
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and not J.IsSuspiciousIllusion(botTarget)
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (J.GetHP(bot) < 0.75 and bot:WasRecentlyDamagedByAnyHero(1.7)))
        and J.IsValidHero(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], 450)
        and bot:IsFacingLocation(J.GetEscapeLoc(), 30)
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot))
	then
		local nEnemyLaneCreeps = bot:GetNearbyCreeps(600, true)

        if J.IsAttacking(bot)
        then
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            local nEnemyTowers = bot:GetNearbyTowers(600, true)
            if nEnemyTowers ~= nil and #nEnemyTowers >= 1
            and J.CanBeAttacked(nEnemyTowers[1])
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    if J.IsFarming(bot)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(300)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true)

        if J.IsAttacking(bot)
        then
            if (nNeutralCreeps ~= nil and #nNeutralCreeps >= 2)
            or (nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderShapeShift()
    if not J.CanCastAbility(ShapeShift)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsInTeamFight(bot, 1000)
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if J.IsGoingOnSomeone(bot) then
        local botTarget = J.GetProperTarget(bot)
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and not J.IsSuspiciousIllusion(botTarget)
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderWolfBite()
    if not bot:HasScepter()
    or not J.CanCastAbility(WolfBite)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, WolfBite:GetCastRange())
    local botTarget = J.GetProperTarget(bot)

    if J.IsInTeamFight(bot, 1200)
    or (J.IsGoingOnSomeone(bot)
        and J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 1000)
        and not J.IsSuspiciousIllusion(botTarget))
    or (J.IsDoingRoshan(bot)
        and J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and J.IsAttacking(bot)
        and J.CanBeAttacked(botTarget))
    or (J.IsDoingTormentor(bot)
        and J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and J.IsAttacking(bot)
        and J.CanBeAttacked(botTarget))
    then
        local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange + 150, false, BOT_MODE_NONE)
        local target = nil
        local targetDPS = 0

        if nAllyHeroes ~= nil then
            for _, ally in pairs(nAllyHeroes) do
                if J.IsValidHero(ally)
                and ally ~= bot
                and J.IsCore(ally)
                and not ally:IsIllusion()
                and not J.IsMeepoClone(ally)
                and not ally:HasModifier('modifier_lycan_shapeshift')
                and not ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not ally:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    local allyDPS = ally:GetAttackDamage() * ally:GetAttackSpeed()
                    if allyDPS > targetDPS then
                        targetDPS = allyDPS
                        target = ally
                    end
                end
            end
        end

        if target ~= nil then
            return BOT_ACTION_DESIRE_HIGH, target
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X