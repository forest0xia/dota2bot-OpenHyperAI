-- Load probe (which files stop at load: 20 'error in error handling' at every start).
print('[Load] mode_push_tower_bot_generic start')
local Push = require( GetScriptDirectory()..'/FunLib/aba_push')
local TeamPlan = require(GetScriptDirectory()..'/FunLib/team_plan')
local Objectives = require(GetScriptDirectory()..'/FunLib/objectives')
local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end
if bot.PushLaneDesire == nil then bot.PushLaneDesire = {0, 0, 0} end

function GetDesire()
    -- Objectives: join a push an ally started when the expected points are worth it.
    bot.PushLaneDesire[LANE_BOT] = Objectives.CapPushWhenLosing(bot, math.max(TeamPlan.AdjustPushDesire(bot, LANE_BOT, Push.GetPushDesire(bot, LANE_BOT)), Objectives.PushDesire(bot, LANE_BOT), Objectives.SplitPushDesire(bot, LANE_BOT)), LANE_BOT)
    return bot.PushLaneDesire[LANE_BOT]
end
function Think()
    -- Never over a channel (Black Hole, TP...): the formation step below
    -- ordered a move with no check and cut Enigma's Black Hole (9105652499).
    if bot:IsChanneling() or bot:IsCastingAbility() or bot:IsUsingAbility() then return end
    if Objectives.FinishTravel(bot, LANE_BOT) then return end -- finish: teleport in from far
    if Objectives.PushThink(bot, LANE_BOT) then return end -- get to the ally's push (TP if far)
    if Objectives.BaseSiegeThink(bot) then return end -- their high ground: barracks first
    if TeamPlan.PushFormationThink(bot, LANE_BOT) then return end -- tank goes first
    if Objectives.RangedSiegeThink(bot) then return end -- ranged: hit the tower from full range
    Push.PushThink(bot, LANE_BOT)
end

-- Per-mode timing (FunLib/prof).
local __Prof = require(GetScriptDirectory()..'/FunLib/prof')
if GetDesire then GetDesire = __Prof.Wrap('push_tower_bot', GetDesire) end
if Think then Think = __Prof.Wrap('push_tower_bot think', Think) end

print('[Load] mode_push_tower_bot_generic end')
