-- luajit scripts/sim/perf.lua bots : FightAt is reused for 0.2 s per spot,
-- joining heroes and flags, then computed again; the profiler wraps a mode
-- and reports it every 5 game minutes.
local BOTS = arg[1]
dofile(debug.getinfo(1).source:sub(2):gsub('perf.lua$', 'stub.lua'))
SIM_NO_CACHE = false
function GetScriptDirectory() return BOTS end
SIM_T = 900
function DotaTime() return SIM_T end
function GetTeam() return 2 end function GetOpposingTeam() return 3 end
function GetTeamPlayers(t) return {} end
local calls = 0
function GetUnitList() calls = calls + 1 return {} end
local J = { IsValidHero = function(u) return u ~= nil end }
function require(p) if p:find('jmz_func') then return J end end
local O = dofile(BOTS..'/FunLib/objectives.lua')
local a = O.FightAt(Vector(100, 100))
local n1 = calls
O.FightAt(Vector(120, 110)) -- same 150 cell
local n2 = calls
O.FightAt(Vector(100, 100), nil, true) -- other flags
local n3 = calls
SIM_T = SIM_T + 0.3
O.FightAt(Vector(100, 100))
local n4 = calls
print('engine list calls: first', n1, 'cached', n2 - n1, 'other flags', n3 - n2, 'after 0.3 s', n4 - n3)
assert(n2 == n1 and n3 > n2 and n4 > n3)
-- Profiler.
local rt = 0 function RealTime() return rt end
local bot = {} function bot:GetUnitName() return 'npc_dota_hero_sven' end function GetBot() return bot end
local P = dofile(BOTS..'/FunLib/prof.lua')
local out = {}
local oldPrint = print
print = function(s) table.insert(out, s) end
local f = P.Wrap('farm', function(x) rt = rt + 0.003 return x * 2 end)
for i = 1, 5 do assert(f(i) == i * 2) end
SIM_T = 1201 f(1)
print = oldPrint
print(out[1])
assert(out[1] and out[1]:find('perf sven: farm 18 ms') and out[1]:find('6 over 2 ms'))
print('perf ok')
