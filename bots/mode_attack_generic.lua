-- ============================================================================
-- mode_attack_generic.lua (Slot 2: BOT_MODE_ATTACK)
-- Unified 100%-Lua reimplementation of Valve's Patch 7.42 CDOTA_BotMode_Attack
-- for ALL 128 heroes (zero C++ fallback), powered by FunLib/attack/native_attack.
-- ============================================================================

local bot = GetBot()
local botName = bot and bot:GetUnitName() or ''
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, 'hero') or bot:IsIllusion() then
	return
end

local NativeAttack = require(GetScriptDirectory() .. '/FunLib/attack/native_attack')

local state = NativeAttack.CreateState()

function GetDesire()
	return NativeAttack.GetDesire(bot, state)
end

function OnStart()
	return NativeAttack.OnStart(bot, state)
end

function OnEnd()
	return NativeAttack.OnEnd(bot, state)
end

function Think()
	return NativeAttack.Think(bot, state)
end
