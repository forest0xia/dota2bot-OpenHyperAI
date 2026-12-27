local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')

local M = {}

-- ==============================
-- Desire Helpers
-- ==============================
function M.ConsiderHelpAlly(bot)
    if J.GetHP(bot) < 0.3 then return nil, false end

    local isBehindFarmCarry = Strategy.IsTeamBehind() and J.GetPosition(bot) <= 2 and not Strategy.IsAssignedDefender(bot)
    local nRadius = isBehindFarmCarry and 1500 or 3500
    if J.IsInLaningPhase() and Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane()) then
        nRadius = 1400
    end
    local nModeDesire = bot:GetActiveModeDesire()
    local nClosestAlly = J.GetClosestAlly(bot, nRadius)

    if  nClosestAlly ~= nil
    and J.GetHP(bot) >= J.GetHP(nClosestAlly)
    and (not J.IsCore(bot) or (J.IsCore(bot) and (not J.IsInLaningPhase() or J.IsInRange(bot, nClosestAlly, 1600))))
    and (bot:GetActiveMode() == BOT_MODE_TEAM_ROAM or not J.IsGoingOnSomeone(bot))
    and not (J.IsRetreating(bot) and nModeDesire > 0.8) then
        local nInRangeAlly = J.GetAlliesNearLoc(nClosestAlly:GetLocation(), 1200)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nClosestAlly:GetLocation(), 1600)
        local helpFight = Strategy.EvaluateAreaFight(nClosestAlly:GetLocation(), 1600, bot)
        local minHelpRatio = isBehindFarmCarry and 1.12 or 0.72
        if helpFight.ratio < minHelpRatio then
            return nil, false
        end

        for _, enemyHero in pairs(nInRangeEnemy) do
            if J.IsValidHero(enemyHero)
            and GetUnitToUnitDistance(enemyHero, nClosestAlly) <= 1600
            and (#nInRangeAlly + 1 >= #nInRangeEnemy) then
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
-- Help when core targeted (unchanged)
-- ==============================
function M.ConsiderHelpWhenCoreIsTargeted(bot)
    local nRadius = 3500
    if J.IsInLaningPhase() and Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane()) then
        nRadius = 1400
    end
    local nModeDesire = bot:GetActiveModeDesire()
    local nClosestCore = J.GetClosestCore(bot, nRadius)

    if  nClosestCore ~= nil
    and J.GetHP(nClosestCore) > 0.2
    and (not J.IsCore(bot) or bot.isBear or (J.IsCore(bot) and (not J.IsInLaningPhase() or J.IsInRange(bot, nClosestCore, 1600))))
    and (bot:GetActiveMode() == BOT_MODE_TEAM_ROAM or not J.IsGoingOnSomeone(bot))
    and not (J.IsRetreating(bot) and nModeDesire > 0.8) then
        local nInRangeAlly = J.GetAlliesNearLoc(nClosestCore:GetLocation(), 1200)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nClosestCore:GetLocation(), 1600)
        local coreFight = Strategy.EvaluateAreaFight(nClosestCore:GetLocation(), 1600, bot)
        if coreFight.ratio < 0.72 then
            return nil, false
        end

        for _, enemyHero in pairs(nInRangeEnemy) do
            if  J.IsValidHero(enemyHero)
            and GetUnitToUnitDistance(enemyHero, nClosestCore) <= 1600
            and (#nInRangeAlly + 1 >= #nInRangeEnemy) then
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
