local X = {}
local bear = GetBot()

local Utils = require( GetScriptDirectory()..'/FunLib/utils' )
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )

if Utils.GetLoneDruid(bear).bear == nil or not Utils.GetLoneDruid(bear).bear:IsAlive() then Utils.GetLoneDruid(bear).bear = bear end
local ldHero = Utils.GetLoneDruid(bear).hero
if ldHero ~= nil then bear.assignedRole = ldHero.assignedRole end
bear.isBear = true

local sTalentList = J.Skill.GetTalentList( bear )
local sRole = J.Item.GetRoleItemsBuyList( bear )

local tTalentTreeList = {
    ['t25'] = {10, 0},
    ['t20'] = {10, 0},
    ['t15'] = {10, 0},
    ['t10'] = {0, 10},
}

local nAbilityBuildList = {}

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = { }

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_5'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_black_king_bar",
	"item_quelling_blade",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = {}
for i = 1, #nTalentBuildList do
    X['sSkillList'][i] = sTalentList[nTalentBuildList[i]]
end

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

-- Ability usage logic
local abilityQ = bear:GetAbilityByName('lone_druid_spirit_bear_return')
local SavageRoar = bear:GetAbilityByName('lone_druid_savage_roar_bear')
local SummonDruid = bear:GetAbilityByName('lone_druid_spirit_bear_summon_druid')

local castQDesire
local castSavageRoarDesire

local hEnemyList, hAllyList, botTarget, distanceFromHero

function X.SkillsComplement()

    abilityQ = bear:GetAbilityByName('lone_druid_spirit_bear_return')
    SavageRoar = bear:GetAbilityByName('lone_druid_savage_roar_bear')

    if J.CanNotUseAbility(bear) or bear:IsInvisible() then return end

    SummonDruid = bear:GetAbilityByName('lone_druid_spirit_bear_summon_druid')
    if SummonDruid ~= nil
    and not SummonDruid:IsNull()
    and not SummonDruid:IsHidden()
    and SummonDruid:IsActivated()
    and J.CanCastAbility(SummonDruid)
    then
        bear:Action_UseAbility(SummonDruid)
        return
    end

    local Fetch = bear:GetAbilityByName('lone_druid_spirit_bear_fetch')
    if J.CanCastAbility(Fetch)
    and not Fetch:IsHidden()
    then
        local nFetchRange = J.GetProperCastRange(false, bear, Fetch:GetCastRange())
        if nFetchRange <= 0 then nFetchRange = 300 end
        local nEnemies = J.GetNearbyHeroes(bear, nFetchRange, true, BOT_MODE_NONE)
        if nEnemies ~= nil and #nEnemies >= 1 then
            for _, enemyHero in pairs(nEnemies) do
                if J.IsValidHero(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    bear:Action_UseAbilityOnEntity(Fetch, enemyHero)
                    return
                end
            end
        end
    end

    local hero = Utils.GetLoneDruid(bear).hero
    if hero ~= nil and not hero:IsNull() then
        botTarget = J.GetProperTarget(hero)
        if botTarget ~= nil then bear:SetTarget(botTarget) end
        distanceFromHero = GetUnitToUnitDistance(hero, bear)
    else
        distanceFromHero = 0
    end
    botTarget = J.GetProperTarget(bear)

    -- hEnemyList = J.GetNearbyHeroes(bear, 1600, true, BOT_MODE_NONE)
    -- hAllyList = J.GetNearbyHeroes(bear, 1600, false, BOT_MODE_NONE)

    castQDesire = X.ConsiderQ()
    if castQDesire > 0 then
        bear:Action_UseAbility(abilityQ)
        return
    end

    castSavageRoarDesire = X.ConsiderSavageRoar()
    if castSavageRoarDesire > 0 then
        bear:Action_UseAbility(SavageRoar)
        return
    end

end

function X.ConsiderQ()
    if abilityQ == nil or not J.CanCastAbility(abilityQ) or bear:IsRooted() then return 0 end
    local hero = Utils.GetLoneDruid(bear).hero
    if hero == nil or hero:IsNull() or not hero:IsAlive() then return 0 end

    if J.GetHP(bear) < 0.9 and bear:DistanceFromFountain() < 450 then return 0 end

    local bBearScepter = bear:HasScepter() or J.Item.HasItem(bear, 'item_ultimate_scepter')
    local nReturnDist = bBearScepter and 1450 or 1250

    -- too far from hero
    if distanceFromHero > nReturnDist
    and J.GetHP(bear) > 0.25
    and not J.IsRetreating(bear) then
        return BOT_ACTION_DESIRE_HIGH
    end

    -- hero is being attacked
    if hero:WasRecentlyDamagedByAnyHero(2)
    and J.GetHP(hero) < 0.9
    and J.GetHP(bear) > 0.25
    and not J.IsRetreating(bear)
    and distanceFromHero > nReturnDist then
        local nInRangeEnemy = J.GetNearbyHeroes(hero, 1000, true, BOT_MODE_NONE)
        if #nInRangeEnemy >= 1 then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSavageRoar()
    if SavageRoar == nil or not J.CanCastAbility(SavageRoar) then return 0 end

    local nRadius = SavageRoar:GetSpecialValueInt('radius')
    if nRadius <= 0 then nRadius = 375 end

    local nInRangeEnemy = J.GetNearbyHeroes(bear, nRadius, true, BOT_MODE_NONE)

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

    if J.IsRetreating(bear) or J.GetHP(bear) < 0.45
    then
        for _, enemyHero in pairs(nInRangeEnemy) do
            if J.IsValidTarget(enemyHero)
            and (J.IsChasingTarget(enemyHero, bear)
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

    return BOT_ACTION_DESIRE_NONE
end

return X