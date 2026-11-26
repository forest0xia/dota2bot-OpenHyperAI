-- luajit scripts/sim/cooldowns.lua bots : what we see an enemy use is down
-- for its cooldown - its ultimate (seen cast) and key items (the cast
-- callback: BKB, blink); Refresher makes them ready again.
local BOTS = arg[1]
dofile(debug.getinfo(1).source:sub(2):gsub('cooldowns.lua$', 'stub.lua'))
function GetScriptDirectory() return BOTS end
SIM_T = 1800
function DotaTime() return SIM_T end
function GetTeam() return 2 end function GetOpposingTeam() return 3 end
function GetTeamPlayers(t) return t == 3 and { 7 } or { 1 } end
local function ability(name, cd, lvlReq, maxLvl, item)
	local a = { name = name }
	function a:GetName() return self.name end function a:IsNull() return false end function a:IsItem() return item or false end
	function a:GetCooldown() return cd end function a:GetAbilityDamage() return 0 end function a:GetSpecialValueFloat() return 0 end
	function a:GetHeroLevelRequiredToUpgrade() return lvlReq end function a:GetMaxLevel() return maxLvl end
	return a
end
local chrono = ability('faceless_void_chronosphere', 120, 6, 3)
local walk = ability('faceless_void_time_walk', 12, 1, 4)
local bkb = ability('item_black_king_bar', 75, 1, 1, true)
local tango = ability('item_tango', 0, 1, 1, true)
local refresher = ability('item_refresher', 180, 1, 1, true)
local void = { active = nil }
function void:GetCurrentActiveAbility() return self.active end function void:IsIllusion() return false end
function void:GetUnitName() return 'npc_dota_hero_faceless_void' end
function GetUnitList() return { void } end
local hook
function InstallCastCallback(pid, fn) hook = fn end
local J = { IsValidHero = function(u) return u ~= nil end }
function require(p) if p:find('jmz_func') then return J end end
local O = dofile(BOTS..'/FunLib/objectives.lua')
void.active = walk O.NoteEnemyCasts()
assert(O.EnemyDown(void, 'ult') == 0, 'a basic spell is not the ultimate')
void.active = chrono O.NoteEnemyCasts() void.active = nil
SIM_T = SIM_T + 50
print('chrono down', O.EnemyDown(void, 'ult'))
assert(math.abs(O.EnemyDown(void, 'ult') - 70) < 0.01)
assert(hook, 'cast callback installed')
hook({ unit = void, ability = bkb, player_id = 7 })
hook({ unit = void, ability = tango, player_id = 7 })
print('bkb down', O.EnemyDown(void, 'bkb'))
assert(O.EnemyDown(void, 'bkb') == 75)
SIM_T = SIM_T + 2
hook({ unit = void, ability = refresher, player_id = 7 })
print('after refresher: chrono', O.EnemyDown(void, 'ult'), 'bkb', O.EnemyDown(void, 'bkb'))
assert(O.EnemyDown(void, 'ult') == 0 and O.EnemyDown(void, 'bkb') == 0)
SIM_T = SIM_T + 200
assert(O.EnemyDown(void, 'ult') == 0)
-- Sprout: a hero inside one cuts the tree nearest home with Quelling Blade.
do
	local sprout = ability('furion_sprout', 11, 1, 4)
	hook({ unit = void, ability = sprout, player_id = 7, location = Vector(100, 100) })
	J.GetTeamFountain = function() return Vector(-7000, -7000) end
	local trees = { [1] = Vector(300, 100), [2] = Vector(-50, -50), [3] = Vector(100, 350) }
	function GetTreeLocation(id) return trees[id] end
	local qb = { IsFullyCastable = function() return true end, GetName = function() return 'item_quelling_blade' end }
	local kez = { loc = Vector(100, 100) }
	function kez:GetLocation() return self.loc end function kez:GetUnitName() return 'npc_dota_hero_juggernaut' end
	function kez:GetNearbyTrees() return { 1, 2, 3 } end function kez:GetAbilityByName() return nil end
	function kez:FindItemSlot(n) return n == 'item_quelling_blade' and 0 or -1 end function kez:GetItemInSlot() return qb end
	function kez:Action_UseAbilityOnTree(it, id) self.cut = id end
	assert(O.SproutEscape(kez) and kez.cut == 2, 'cuts the tree toward home')
	kez.cut = nil
	assert(not O.SproutEscape(kez), 'one cut per Sprout')
	print('sprout: cut tree', 2)
end
print('cooldowns ok')
