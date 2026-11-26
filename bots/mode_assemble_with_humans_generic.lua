-- Load probe (which files stop at load: 20 'error in error handling' at every start).
print('[Load] mode_assemble_with_humans_generic start')
local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

function GetDesire()
	return BOT_MODE_DESIRE_NONE
end

-- Per-mode timing (FunLib/prof).
local __Prof = require(GetScriptDirectory()..'/FunLib/prof')
if GetDesire then GetDesire = __Prof.Wrap('assemble_with_humans', GetDesire) end

print('[Load] mode_assemble_with_humans_generic end')
