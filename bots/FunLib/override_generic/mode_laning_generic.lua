--------------------------------------------------------------------
-- mode_laning_generic.lua (override delegating cleanly to native_laning)
--------------------------------------------------------------------
local NativeLaning = require(GetScriptDirectory() .. '/FunLib/laning/native_laning')

BotsInit = require('game/botsinit')
local X = BotsInit.CreateGeneric()

local bot = GetBot()
local laningState = NativeLaning.CreateState()

function X.OnStart()
	NativeLaning.OnStart(bot, laningState)
end

function X.OnEnd()
	NativeLaning.OnEnd(bot, laningState)
end

function X.GetBotTargetLane()
	return NativeLaning.GetBotTargetLane(bot, laningState)
end

GetBotTargetLane = X.GetBotTargetLane

function X.GetDesire()
	return NativeLaning.GetDesire(bot, laningState)
end

function X.Think()
	NativeLaning.Think(bot, laningState)
end

return X
