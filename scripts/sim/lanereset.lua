-- luajit scripts/sim/lanereset.lua bots : a hero hurt before the lane (no
-- enemy near, TP ready, far from the fountain) walks to the fountain, heals,
-- and after the horn teleports to its lane's T1 (Gyrocopter walked to his
-- T1 at 40% HP instead, 9106279973).
local BOTS = arg[1]
dofile(debug.getinfo(1).source:sub(2):gsub('lanereset.lua$', 'stub.lua'))
function GetScriptDirectory() return BOTS end
SIM_T = -30
function DotaTime() return SIM_T end
function GetTeam() return 2 end function GetOpposingTeam() return 3 end
function GetTeamPlayers() return {} end
function GetUnitList() return {} end
local t1 = { GetLocation = function() return Vector(4900, -6100) end }
function GetTower(team, id) if team == 2 and id == TOWER_BOT_1 then return t1 end end
local hp, fountainD, aura = 0.4, 7000, false
local tp = { IsFullyCastable = function() return true end }
local bot = { last = nil }
function bot:IsAlive() return true end function bot:GetLocation() return Vector(600, -4600) end
function bot:DistanceFromFountain() return fountainD end function bot:HasModifier(m) return aura and m == 'modifier_fountain_aura_buff' end
function bot:FindItemSlot(n) return n == 'item_tpscroll' and 15 or -1 end function bot:GetItemInSlot() return tp end
function bot:GetAssignedLane() return LANE_BOT end function bot:GetUnitName() return 'npc_dota_hero_gyrocopter' end
function bot:IsChanneling() return false end function bot:IsCastingAbility() return false end
function bot:Action_MoveToLocation(l) self.last = string.format('move %d,%d', l.x, l.y) end
function bot:Action_UseAbilityOnLocation(a, l) self.last = string.format('tp %d,%d', l.x, l.y) end
local J = { GetHP = function() return hp end, GetMP = function() return 1 end, GetTeamFountain = function() return Vector(-7000, -7000) end,
	IsValidHero = function(u) return u ~= nil end }
function require(p) if p:find('jmz_func') then return J end end
local O = dofile(BOTS..'/FunLib/objectives.lua')
assert(O.LaneReset(bot), 'hurt at 40% before the horn: reset')
O.LaneResetThink(bot) print('walking:', bot.last) assert(bot.last == 'move -7000,-7000')
fountainD, aura, SIM_T = 0, true, -5
O.LaneResetThink(bot) assert(bot.last:find('^move'), 'healing at the fountain')
hp = 1 O.LaneResetThink(bot) print('healed before the horn:', bot.last) assert(bot.last:find('^move'), 'no TP before the horn')
SIM_T = 1 O.LaneResetThink(bot) print('after the horn:', bot.last) assert(bot.last == 'tp 4900,-6100')
-- A second time in the game: no.
bot._laneReset = nil
local bot2 = setmetatable({ _laneResetDone = true }, { __index = bot })
hp, fountainD, aura, SIM_T = 0.4, 7000, false, 5
assert(not O.LaneReset(bot2), 'once a game')
-- After 0:15: the lane, not the fountain.
local bot3 = setmetatable({}, { __index = bot })
SIM_T = 20 assert(not O.LaneReset(bot3), 'too late')
print('lanereset ok')
