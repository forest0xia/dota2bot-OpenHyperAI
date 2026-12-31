local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')

local M = {}

local function IsAllyInRealLaningDanger(ally, nInRangeAlly, nInRangeEnemy)
    if ally == nil or ally:IsNull() then return false end
    local allyHp = J.GetHP(ally)
    if allyHp < 0.58 then return true end
    if ally:IsStunned() or ally:IsRooted() or ally:IsHexed() or ally:IsNightmared() then return true end
    if allyHp < 0.68 and J.IsRetreating(ally) and (ally.GetActiveModeDesire and ally:GetActiveModeDesire() >= 0.65) then return true end
    if #nInRangeEnemy > #nInRangeAlly then return true end
    return false
end

local function IsEnemySafeUnderUntankedTower(bot, enemyHero)
    if enemyHero == nil or enemyHero:IsNull() then return false end
    -- SSOT HG discipline (Invariant I-3): never dive past enemy Barracks Line to help-chase!
    if Strategy.IsPastEnemyBarracksLine(enemyHero:GetLocation()) then
        return true
    end
    if J.GetHP(enemyHero) <= 0.30 then return false end
    local enTowers = bot:GetNearbyTowers(1200, true) or {}
    for i = 1, #enTowers do
        local tw = enTowers[i]
        if J.IsValidBuilding(tw) and GetUnitToUnitDistance(enemyHero, tw) <= 820
        and not Strategy.HasAlliedMeleeCreepTankingTower(bot, tw)
        and not Strategy.CanTankTowerDamage(bot, tw) then
            return true
        end
    end
    return false
end

-- ==============================
-- Desire Helpers
-- ==============================
function M.ConsiderHelpAlly(bot)
    if J.GetHP(bot) < 0.42 then return nil, false end
    if J.IsRetreating(bot) and J.GetHP(bot) < 0.55 then return nil, false end
    -- Yield during an active Push Campaign (HG / T2 siege) so push/think + native_attack enforce T3/T4 anti-dive!
    if Strategy.ShouldJoinPushCampaign(bot) then return nil, false end

    local bLaning = J.IsInLaningPhase()
    local isBehindFarmCarry = Strategy.IsTeamBehind() and J.GetPosition(bot) <= 2 and not Strategy.IsAssignedDefender(bot)
    local nRadius = isBehindFarmCarry and 1500 or 3500
    if bLaning and Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane()) then
        nRadius = 1400
    end
    local nModeDesire = bot:GetActiveModeDesire()
    local nClosestAlly = J.GetClosestAlly(bot, nRadius)

    if  nClosestAlly ~= nil
    and J.GetHP(bot) >= J.GetHP(nClosestAlly)
    and (not J.IsCore(bot) or (J.IsCore(bot) and (not bLaning or J.IsInRange(bot, nClosestAlly, 1600))))
    and (bot:GetActiveMode() == BOT_MODE_TEAM_ROAM or not J.IsGoingOnSomeone(bot))
    and not (J.IsRetreating(bot) and nModeDesire > 0.8) then
        local nInRangeAlly = J.GetAlliesNearLoc(nClosestAlly:GetLocation(), 1200)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nClosestAlly:GetLocation(), 1600)
        -- During laning, do NOT hijack both sidelaners at 0.98 desire over routine 95% HP poke!
        if bLaning and not IsAllyInRealLaningDanger(nClosestAlly, nInRangeAlly, nInRangeEnemy) then
            return nil, false
        end
        local helpFight = Strategy.EvaluateAreaFight(nClosestAlly:GetLocation(), 1600, bot)
        local minHelpRatio = (isBehindFarmCarry and helpFight.allyCount <= 2) and 1.05 or 0.74
        if helpFight.ratio < minHelpRatio then
            return nil, false
        end

        for _, enemyHero in pairs(nInRangeEnemy) do
            if J.IsValidHero(enemyHero)
            and GetUnitToUnitDistance(enemyHero, nClosestAlly) <= 1600
            and (#nInRangeAlly + 1 >= #nInRangeEnemy)
            and not IsEnemySafeUnderUntankedTower(bot, enemyHero) then
                if (enemyHero:GetAttackTarget() == nClosestAlly or J.IsChasingTarget(enemyHero, nClosestAlly))
                or nClosestAlly:WasRecentlyDamagedByHero(enemyHero, 2.5) then
                    return enemyHero, true
                end
            end
        end
    end

    return nil, false
end

-- ==============================
-- Help when core targeted
-- ==============================
function M.ConsiderHelpWhenCoreIsTargeted(bot)
    if J.GetHP(bot) < 0.45 then return nil, false end
    if J.IsRetreating(bot) and J.GetHP(bot) < 0.55 then return nil, false end
    if Strategy.ShouldJoinPushCampaign(bot) then return nil, false end
    local bLaning = J.IsInLaningPhase()
    local nRadius = 3500
    if bLaning and Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane()) then
        nRadius = 1400
    end
    local nModeDesire = bot:GetActiveModeDesire()
    local nClosestCore = J.GetClosestCore(bot, nRadius)

    if  nClosestCore ~= nil
    and J.GetHP(nClosestCore) > 0.2
    and (not J.IsCore(bot) or bot.isBear or (J.IsCore(bot) and (not bLaning or J.IsInRange(bot, nClosestCore, 1600))))
    and (bot:GetActiveMode() == BOT_MODE_TEAM_ROAM or not J.IsGoingOnSomeone(bot))
    and not (J.IsRetreating(bot) and nModeDesire > 0.8) then
        local nInRangeAlly = J.GetAlliesNearLoc(nClosestCore:GetLocation(), 1200)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nClosestCore:GetLocation(), 1600)
        -- During laning, only rally at 0.98 when the core is genuinely threatened (not routine 90% HP poke!)
        if bLaning and not IsAllyInRealLaningDanger(nClosestCore, nInRangeAlly, nInRangeEnemy) then
            return nil, false
        end
        local coreFight = Strategy.EvaluateAreaFight(nClosestCore:GetLocation(), 1600, bot)
        if coreFight.ratio < 0.72 then
            return nil, false
        end

        for _, enemyHero in pairs(nInRangeEnemy) do
            if  J.IsValidHero(enemyHero)
            and GetUnitToUnitDistance(enemyHero, nClosestCore) <= 1600
            and (#nInRangeAlly + 1 >= #nInRangeEnemy)
            and not IsEnemySafeUnderUntankedTower(bot, enemyHero) then
                if (enemyHero:GetAttackTarget() == nClosestCore or J.IsChasingTarget(enemyHero, nClosestCore))
                or nClosestCore:WasRecentlyDamagedByHero(enemyHero, 2.5) then
                    return enemyHero, true
                end
            end
        end
    end

    return nil, false
end

return M
