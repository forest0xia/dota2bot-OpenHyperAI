local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
                        {--pos3
                            ['t25'] = {0, 10},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {--pos4,5
                            ['t25'] = {0, 10},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        }
}

local tAllAbilityBuildList = {
                        {1,3,1,3,1,6,1,2,3,3,6,2,2,2,6},--pos3
                        {2,3,2,3,2,6,2,1,1,1,6,1,3,3,6},--pos4,5
}

local nAbilityBuildList = tAllAbilityBuildList[1]
if sRole == 'pos_3' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_4' then nAbilityBuildList = tAllAbilityBuildList[2] end
if sRole == 'pos_5' then nAbilityBuildList = tAllAbilityBuildList[2] end

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) 
if sRole == 'pos_3' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_4' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end
if sRole == 'pos_5' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end

local sUtility = {"item_heavens_halberd", "item_crimson_guard"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_magic_stick",
    "item_double_branches",
    "item_circlet",

    "item_magic_wand",
    "item_bracer",
    "item_power_treads",
    "item_mage_slayer",--
    "item_force_staff",
    "item_hurricane_pike",--
    nUtility,--
    "item_pipe",--
    "item_assault",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_blood_grenade",

    "item_magic_wand",
    "item_boots",
    "item_force_staff",
    "item_guardian_greaves",--
    "item_hurricane_pike",--
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_mage_slayer",--
    "item_bloodthorn",--
    "item_ultimate_scepter_2",
    "item_solar_crest",--
    "item_sheepstick",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_blood_grenade",

    "item_magic_wand",
    "item_boots",
    "item_force_staff",
    "item_pavise",
    "item_pipe",--
    "item_solar_crest",--
    "item_hurricane_pike",--
    "item_aghanims_shard",
    "item_boots_of_bearing",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_bloodthorn",--
    "item_sheepstick",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
    "item_ranged_carry_outfit",
    "item_dragon_lance",
    "item_force_staff",
    "item_hurricane_pike",--
    "item_ultimate_scepter",
    "item_black_king_bar",--
    "item_mage_slayer",--
    "item_bloodthorn",--
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_black_king_bar",
    "item_wraith_band",

    "item_pipe",
    "item_bracer",

    "item_pipe",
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

local Impetus           = bot:GetAbilityByName('enchantress_impetus')
local Enchant           = bot:GetAbilityByName('enchantress_enchant')
local NaturesAttendant  = bot:GetAbilityByName('enchantress_natures_attendants')
local Sproink           = bot:GetAbilityByName('enchantress_bunny_hop')
local LittleFriends     = bot:GetAbilityByName('enchantress_little_friends')
-- local Untouchable       = bot:GetAbilityByName('enchantress_untouchable')

local EnchantDesire, EnchantTarget
local NaturesAttendantDesire
local SproinkDesire
local LittleFriendsDesire, LittleFriendsTarget

function X.SkillsComplement()
	Impetus = bot:GetAbilityByName('enchantress_impetus')
	Enchant = bot:GetAbilityByName('enchantress_enchant')
	NaturesAttendant = bot:GetAbilityByName('enchantress_natures_attendants')
	Sproink = bot:GetAbilityByName('enchantress_bunny_hop')
	LittleFriends = bot:GetAbilityByName('enchantress_little_friends')

	if J.CanNotUseAbility(bot)
    then
        return
    end

    LittleFriendsDesire, LittleFriendsTarget = X.ConsiderLittleFriends()
    if LittleFriendsDesire > 0
    then
        bot:Action_UseAbilityOnEntity(LittleFriends, LittleFriendsTarget)
        return
    end

    X.ConsiderImpetus()

    SproinkDesire = X.ConsiderSproink()
    if SproinkDesire > 0
    then
        bot:Action_UseAbility(Sproink)
        return
    end

    NaturesAttendantDesire = X.ConsiderNaturesAttendant()
    if NaturesAttendantDesire > 0
    then
        bot:Action_UseAbility(NaturesAttendant)
        return
    end

    EnchantDesire, EnchantTarget = X.ConsiderEnchant()
    if EnchantDesire > 0
    then
        bot:Action_UseAbilityOnEntity(Enchant, EnchantTarget)
        return
    end
end

function X.ConsiderImpetus()
    if not J.CanCastAbility(Impetus)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nAttackRange = bot:GetAttackRange()
    local nAbilityLevel = Impetus:GetLevel()
    local botTarget = J.GetProperTarget(bot)
    local nMP = J.GetMP(bot)
    local bCore = J.IsCore(bot)

    if J.IsGoingOnSomeone(bot)
    or J.IsInTeamFight(bot, 1200)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and (#nInRangeAlly >= #nInRangeEnemy or J.IsInTeamFight(bot, 1200) or J.GetMP(bot) >= 0.2)
        then
            if not Impetus:GetAutoCastState()
            then
                Impetus:ToggleAutoCast()
                return BOT_ACTION_DESIRE_HIGH
            else
                return BOT_ACTION_DESIRE_NONE
            end
        end
    end

    if J.IsLaning(bot)
    then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if J.IsValidHero(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nAttackRange + 150)
        and not J.IsSuspiciousIllusion(botTarget)
        and ((bCore and nMP >= 0.30) or (not bCore and nMP >= 0.42))
        then
            if not Impetus:GetAutoCastState()
            then
                Impetus:ToggleAutoCast()
                return BOT_ACTION_DESIRE_HIGH
            end
            return BOT_ACTION_DESIRE_NONE
        end

        if not bSupYieldLane
        and J.IsValid(botTarget)
        and botTarget:IsCreep()
        and not botTarget:HasModifier('modifier_fountain_glyph')
        and (J.IsKeyWordUnit('ranged', botTarget) or J.IsKeyWordUnit('siege', botTarget)
            or (bCore and botTarget:GetHealth() <= bot:GetAttackDamage() * 1.8))
        and ((bCore and nMP >= 0.35) or (not bCore and nMP >= 0.48))
        then
            if not Impetus:GetAutoCastState()
            then
                Impetus:ToggleAutoCast()
                return BOT_ACTION_DESIRE_HIGH
            end
            return BOT_ACTION_DESIRE_NONE
        end
    end

    if J.IsFarming(bot)
    and (bCore or nAbilityLevel >= 2)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nAttackRange + 100)
        local nLaneCreeps = bot:GetNearbyLaneCreeps(nAttackRange + 100, true)

        if (nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 and J.IsValid(nNeutralCreeps[1]))
        or (nLaneCreeps ~= nil and #nLaneCreeps >= 1 and J.IsValid(nLaneCreeps[1]) and nMP >= 0.35)
        then
            if nMP >= 0.25
            then
                if not Impetus:GetAutoCastState()
                then
                    Impetus:ToggleAutoCast()
                    return BOT_ACTION_DESIRE_HIGH
                end
            else
                if Impetus:GetAutoCastState()
                then
                    Impetus:ToggleAutoCast()
                    return BOT_ACTION_DESIRE_HIGH
                end
            end

            return BOT_ACTION_DESIRE_NONE
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            if J.GetMP(bot) >= 0.25
            then
                if not Impetus:GetAutoCastState()
                then
                    Impetus:ToggleAutoCast()
                    return BOT_ACTION_DESIRE_HIGH
                end
            else
                if Impetus:GetAutoCastState()
                then
                    Impetus:ToggleAutoCast()
                    return BOT_ACTION_DESIRE_HIGH
                end
            end

            return BOT_ACTION_DESIRE_NONE
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            if J.GetMP(bot) >= 0.25
            then
                if not Impetus:GetAutoCastState()
                then
                    Impetus:ToggleAutoCast()
                    return BOT_ACTION_DESIRE_HIGH
                end
            else
                if Impetus:GetAutoCastState()
                then
                    Impetus:ToggleAutoCast()
                    return BOT_ACTION_DESIRE_HIGH
                end
            end

            return BOT_ACTION_DESIRE_NONE
        end
    end

    if Impetus:GetAutoCastState()
    then
        Impetus:ToggleAutoCast()
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderEnchant()
    if not J.CanCastAbility(Enchant)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = Enchant:GetCastRange()
    local nMaxLevel = Enchant:GetSpecialValueInt('level_req')
    local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
    local botTarget = J.GetProperTarget(bot)

    local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

        if J.IsRetreating(allyHero)
        and nAllyInRangeEnemy ~= nil
        and J.IsValidHero(nAllyInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
        and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
        and not J.IsDisabled(nAllyInRangeEnemy[1])
        then
            if J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot, nCastRange + 100, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and ((#nInRangeAlly >= #nInRangeEnemy) or (#nInRangeEnemy > #nInRangeAlly and J.WeAreStronger(bot, nCastRange + 100)))
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if not J.IsInTeamFight(bot, 1200)
    then
        local nGoodCreep = {
            "npc_dota_neutral_alpha_wolf",
            "npc_dota_neutral_centaur_khan",
            "npc_dota_neutral_polar_furbolg_ursa_warrior",
            "npc_dota_neutral_dark_troll_warlord",
            "npc_dota_neutral_satyr_hellcaller",
            "npc_dota_neutral_enraged_wildkin",
            "npc_dota_neutral_warpine_raider",
        }

        for _, creep in pairs(nNeutralCreeps)
        do
            if J.IsValid(creep)
            and creep:GetLevel() <= nMaxLevel
            then
                for _, gCreep in pairs(nGoodCreep)
                do
                    if creep:GetUnitName() == gCreep
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep
                    end
                end
            end
        end

        if J.IsFarming(bot) and J.GetMP(bot) > 0.35
        then
            local bestCreep = nil
            local bestHP = 0
            for _, creep in pairs(nNeutralCreeps)
            do
                if J.IsValid(creep)
                and creep:GetLevel() <= nMaxLevel
                and not creep:IsAncientCreep()
                and creep:GetHealth() > bestHP
                then
                    bestHP = creep:GetHealth()
                    bestCreep = creep
                end
            end
            if bestCreep ~= nil
            then
                return BOT_ACTION_DESIRE_HIGH, bestCreep
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderNaturesAttendant()
    if not J.CanCastAbility(NaturesAttendant)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsRetreating(bot)
    then
        if J.GetHP(bot) < 0.65
        and bot:DistanceFromFountain() > 800
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if (J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot))
    and J.GetHP(bot) < 0.70
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    local nRadius = NaturesAttendant:GetSpecialValueInt('radius')
    if nRadius == nil or nRadius <= 0 then nRadius = 275 end
    local nAllyHeroes = J.GetNearbyHeroes(bot, nRadius, false, BOT_MODE_NONE)
    if nAllyHeroes ~= nil
    then
        for _, allyHero in pairs(nAllyHeroes)
        do
            if J.IsValidHero(allyHero)
            and not allyHero:IsIllusion()
            and J.GetHP(allyHero) < 0.55
            and bot:DistanceFromFountain() > 800
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSproink()
    if (Sproink == nil or Sproink:IsNull() or not Sproink:IsTrained())
    or not J.CanCastAbility(Sproink)
    or bot:IsRooted()
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nAttackRange = bot:GetAttackRange()
    local nBonusRange = Sproink:GetSpecialValueInt('bonus_attack_range')
    if nBonusRange == nil or nBonusRange <= 0 then nBonusRange = 100 end
    local nSproinkRange = nAttackRange + nBonusRange

    local nAllyHeroes = J.GetNearbyHeroes(bot, nSproinkRange, false, BOT_MODE_NONE)
    local nEnemyHeroes = J.GetNearbyHeroes(bot, nSproinkRange, true, BOT_MODE_NONE)
    local nImpetusMul = (Impetus ~= nil and not Impetus:IsNull() and Impetus:GetSpecialValueFloat('distance_damage_pct') or 0) / 100
    local botTarget = J.GetProperTarget(bot)

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nImpetusMul * GetUnitToUnitDistance(bot, enemyHero), DAMAGE_TYPE_PURE)
        and bot:IsFacingLocation(enemyHero:GetLocation(), 15)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nSproinkRange)
        and bot:IsFacingLocation(botTarget:GetLocation(), 15)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsRetreating(bot)
    then
        if nAllyHeroes ~= nil and nEnemyHeroes ~= nil
        and #nEnemyHeroes > #nAllyHeroes
        and J.IsValidHero(nEnemyHeroes[1])
        and bot:IsFacingLocation(nEnemyHeroes[1]:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nEnemyHeroes[1])
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderLittleFriends()
    if (LittleFriends == nil or LittleFriends:IsNull() or not LittleFriends:IsTrained())
    or not J.CanCastAbility(LittleFriends)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = LittleFriends:GetCastRange()
    local nRadius = LittleFriends:GetSpecialValueInt('radius')

    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and J.GetHP(enemyHero) < 0.33
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
        then
            bot:SetTarget(enemyHero)
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        local botTarget = J.GetProperTarget(bot)
        local nInRangeAlly = J.GetNearbyHeroes(bot, nCastRange + 150, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeAlly >= #nInRangeEnemy
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        then
            local nEnemyCreeps = botTarget:GetNearbyCreeps(nRadius, true)
            local nAllyCreeps = botTarget:GetNearbyCreeps(nRadius, false)
            local nCreepCount = (nEnemyCreeps ~= nil and #nEnemyCreeps or 0) + (nAllyCreeps ~= nil and #nAllyCreeps or 0)

            if nCreepCount >= 1
            or J.IsInTeamFight(bot, 1200)
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget
            end
        end
    end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot, nCastRange + 150, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeEnemy > #nInRangeAlly
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.CanCastOnTargetAdvanced(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]
        end
    end

    if J.IsDoingRoshan(bot)
    then
        local botTarget = bot:GetAttackTarget()

        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X