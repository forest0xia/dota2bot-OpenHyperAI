-- luajit scripts/sim/roshan.lua bots : after a won fight the team takes
-- Roshan first when the dead have 30+ s left, no Aegis is ours and the push
-- would go into their high ground (or the pit is nearer than the lane);
-- otherwise it pushes. No team killed Roshan in 9105791662 (90 minutes).
local BOTS = arg[1]
dofile(debug.getinfo(1).source:sub(2):gsub('roshan.lua$', 'stub.lua'))
function GetScriptDirectory() return BOTS end
SIM_T = 30 * 60
local function hero(name, pos, loc)
	local u = { name = name, pos = pos, loc = loc, aegis = false }
	function u:GetUnitName() return 'npc_dota_hero_'..name end function u:GetLocation() return self.loc end
	function u:IsAlive() return true end function u:IsBot() return true end function u:IsHero() return true end
	function u:IsIllusion() return false end function u:GetPlayerID() return pos end
	function u:FindItemSlot(n) return (n == 'item_aegis' and self.aegis) and 0 or -1 end
	return u
end
local mates = { hero('am', 1, Vector(0, 0)), hero('sf', 2, Vector(100, 0)), hero('axe', 3, Vector(0, 100)), hero('lion', 4, Vector(-100, 0)), hero('cm', 5, Vector(0, -100)) }
function GetTeamMember(i) return mates[i] end
function GetTeamPlayers(t) return t == 2 and { 1, 2, 3, 4, 5 } or { 6, 7, 8, 9, 10 } end
function IsHeroAlive() return true end
function GetUnitList() return {} end
local towers = {}
function GetTower(team, id) return towers[id] end
function GetLaneFrontLocation() return Vector(5000, 5000) end
local roshAlive = true
local pit = Vector(-2984, 2349)
local J = { GetPosition = function(u) return u.pos end, GetHP = function() return 0.8 end, IsValid = function(h) return h ~= nil end,
	IsRoshanAlive = function() return roshAlive end, GetCurrentRoshanLocation = function() return pit end,
	HasEnoughDPSForRoshan = function() return true end, GetAverageLevel = function() return 20 end,
	Utils = { RadiantRoshanLoc = Vector(-2984, 2349), DireRoshanLoc = Vector(2980, -2816) } }
function require(p)
	if p:find('jmz_func') then return J end
	if p:find('objectives') then return {} end
	if p:find('roles_map') then return { HeroRolesMap = {}, IsDisabler = function() return false end, HasEscape = function() return false end } end
end
local P = dofile(BOTS..'/FunLib/team_plan.lua')
local function Try(deadAgo, lane)
	local S = { phase = 'finish', finishLane = lane, deadAt = { [6] = SIM_T - deadAgo, [7] = SIM_T - deadAgo } }
	P.RoshanAfterFight(S, SIM_T)
	return S.roshUntil ~= nil, S
end
-- Their mid T1 and T2 down: the push goes into the high ground -> Roshan.
local hg = Try(5, LANE_MID)
print('high ground next, 45 s left: roshan', hg)
assert(hg)
-- Dead for 40 s already (respawn 6 + 2.2 x 20 = 50 s): 10 s left -> push.
local late = Try(40, LANE_MID)
print('10 s left: roshan', late)
assert(not late)
-- Their T1 still up and the lane nearer than the pit -> push.
towers[TOWER_MID_1] = { GetLocation = function() return Vector(5000, 5000) end }
mates[1].loc, mates[2].loc, mates[3].loc, mates[4].loc, mates[5].loc = Vector(4000, 4000), Vector(4100, 4000), Vector(4000, 4100), Vector(3900, 4000), Vector(4000, 3900)
local t1 = Try(5, LANE_MID)
print('their T1 up, lane nearer: roshan', t1)
assert(not t1)
-- The Aegis is ours already -> push.
towers = {}
mates[1].aegis = true
local aeg = Try(5, LANE_MID)
print('aegis ours: roshan', aeg)
assert(not aeg)
mates[1].aegis = false
-- RoshanNow: on while the finish lasts and Roshan lives (the team back by
-- the pit; 7000+ away it doesn't go).
for i, m in ipairs(mates) do m.loc = Vector(i * 100, 0) end
local _, S = Try(5, LANE_MID)
TeamPlanState = { [2] = S }
local now1 = P.RoshanNow(mates[2])
roshAlive = false
local now2 = P.RoshanNow(mates[2])
print('roshan now', now1, 'after the kill', now2)
assert(now1 and not now2)
-- No enemy alive: an advantage whatever our HP (Radiant left Dire's throne
-- at "advantage lost: 5 vs 0", 9106279973).
J.GetAverageLevel = function() return 30 end
local adv, why = P.HasPushAdvantage(0, 5, 0.95)
print('5 vs 0 at 80% HP, 95% needed:', adv, why)
assert(adv == true)
print('roshan ok')
