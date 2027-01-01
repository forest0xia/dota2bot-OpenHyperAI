local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )

-- Meepo clones and Arc Warden's Tempest Double can't pick up items, so keep the
-- default item (pick-up) mode from pulling them around the map. Every other bot
-- keeps the built-in behavior because no GetDesire is defined for it.
if J.IsMeepoClone(bot)
or bot:HasModifier('modifier_arc_warden_tempest_double')
then

function GetDesire()
	return BOT_MODE_DESIRE_NONE
end

end
