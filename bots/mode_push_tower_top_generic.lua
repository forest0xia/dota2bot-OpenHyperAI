-- Load probe (which files stop at load: 20 'error in error handling' at every start).
print('[Load] mode_push_tower_top_generic start')
local Push = require( GetScriptDirectory()..'/FunLib/aba_push')
local TeamPlan = require(GetScriptDirectory()..'/FunLib/team_plan')
local Objectives = require(GetScriptDirectory()..'/FunLib/objectives')
local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end
if bot.PushLaneDesire == nil then bot.PushLaneDesire = {0, 0, 0} end

function GetDesire()
    -- Objectives: join a push an ally started when the expected points are worth it.
    bot.PushLaneDesire[LANE_TOP] = Objectives.CapPushWhenLosing(bot, math.max(TeamPlan.AdjustPushDesire(bot, LANE_TOP, Push.GetPushDesire(bot, LANE_TOP)), Objectives.PushDesire(bot, LANE_TOP), Objectives.SplitPushDesire(bot, LANE_TOP)), LANE_TOP)
    return bot.PushLaneDesire[LANE_TOP]
end
function Think()
    -- Never over a channel (Black Hole, TP...): the formation step below
    -- ordered a move with no check and cut Enigma's Black Hole (9105652499).
    if bot:IsChanneling() or bot:IsCastingAbility() or bot:IsUsingAbility() then return end
    if Objectives.FinishTravel(bot, LANE_TOP) then return end -- finish: teleport in from far
    if Objectives.PushThink(bot, LANE_TOP) then return end -- get to the ally's push (TP if far)
    if Objectives.BaseSiegeThink(bot) then return end -- their high ground: barracks first
    if TeamPlan.PushFormationThink(bot, LANE_TOP) then return end -- tank goes first
    if Objectives.RangedSiegeThink(bot) then return end -- ranged: hit the tower from full range
    Push.PushThink(bot, LANE_TOP)
end

-- Per-mode timing (FunLib/prof).
local __Prof = require(GetScriptDirectory()..'/FunLib/prof')
if GetDesire then GetDesire = __Prof.Wrap('push_tower_top', GetDesire) end
if Think then Think = __Prof.Wrap('push_tower_top think', Think) end

print('[Load] mode_push_tower_top_generic end')
