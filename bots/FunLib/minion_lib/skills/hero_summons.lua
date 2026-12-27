local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local M = {}

function M.Register(ConsiderSpellUsage, state)
    -- Beastmaster Hawk Dive (7.42)
    ConsiderSpellUsage['beastmaster_hawk_dive'] = function (hMinionUnit, ability)
        local bot = state.bot
        local botTarget = state.botTarget
        local nEnemyHeroes = state.nEnemyHeroes
        local nCastRange = ability:GetCastRange()
        if nCastRange <= 0 then nCastRange = 500 end

        for _, enemyHero in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and (enemyHero:IsChanneling() or J.IsGoingOnSomeone(bot))
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
            end
        end

        if J.IsGoingOnSomeone(bot) and J.IsValidTarget(botTarget)
        and J.IsInRange(hMinionUnit, botTarget, nCastRange)
        and J.CanCastOnNonMagicImmune(botTarget)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit'
        end

        return BOT_ACTION_DESIRE_NONE, nil, ''
    end
end

return M
