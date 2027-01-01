local Defend = require( GetScriptDirectory()..'/FunLib/aba_defend')

local bot = GetBot()
local botName = bot:GetUnitName()

if bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

-- Our defend wish per lane, for J.GetIdleRelocation
if bot.DefendModeDesire == nil then bot.DefendModeDesire = {0, 0, 0} end

function GetDesire()
	bot.DefendModeDesire[LANE_TOP] = Defend.GetDefendDesire(bot, LANE_TOP)
	return bot.DefendModeDesire[LANE_TOP]
end
function Think() Defend.DefendThink(bot, LANE_TOP) end
