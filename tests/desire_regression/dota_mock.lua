-- ============================================================================
-- dota_mock.lua
-- Deterministic Lua 5.1 / Dota 2 Bot VM mock + assertion harness for offline
-- desire, strategy, and mode-interaction regression testing.
-- ============================================================================

-- 1. Lua 5.1 compatibility shims when running inside Lua 5.4 (wasmoon)
if unpack == nil then unpack = table.unpack end
if loadstring == nil then loadstring = load end
if math.pow == nil then math.pow = function(a, b) return a ^ b end end
if bit == nil then
	bit = {
		band = function(a, b) return math.floor(a) & math.floor(b) end,
		bor = function(a, b) return math.floor(a) | math.floor(b) end,
		bxor = function(a, b) return math.floor(a) ~ math.floor(b) end,
		lshift = function(a, n) return math.floor(a) << math.floor(n) end,
		rshift = function(a, n) return math.floor(a) >> math.floor(n) end,
	}
end

-- 2. Module loader wired to host filesystem (supports fresh isolation per test!)
local _origLoaded = {}
for k, v in pairs(package.loaded) do _origLoaded[k] = v end

function GetScriptDirectory()
	return __BOTS_ROOT__
end

local function LoadLuaChunk(modPath)
	local src = __HOST_READ_LUA__(modPath)
	if src == nil then return nil, "module not found: " .. tostring(modPath) end
	local resolved = __HOST_RESOLVE_PATH__(modPath) or tostring(modPath)
	local fn, err = load(src, "@" .. resolved)
	if not fn then return nil, err end
	return fn
end

function dofile(filePath)
	local fn, err = LoadLuaChunk(filePath)
	if not fn then error("dofile failed (" .. tostring(filePath) .. "): " .. tostring(err)) end
	return fn()
end

local _customSearcher = function(modName)
	local fn, err = LoadLuaChunk(modName)
	if fn then return fn end
	return "\n\tno dota bot file for '" .. tostring(modName) .. "'"
end
table.insert(package.searchers or package.loaders, 1, _customSearcher)

-- Also intercept absolute/slash require paths like GetScriptDirectory() .. '/FunLib/...'
local _builtinRequire = require
function require(modName)
	if package.loaded[modName] ~= nil then
		return package.loaded[modName]
	end
	local key = tostring(modName):gsub("\\", "/")
	if package.loaded[key] ~= nil then
		return package.loaded[key]
	end
	local fn, err = LoadLuaChunk(key)
	if fn then
		local res = fn(key)
		if res == nil then res = true end
		package.loaded[modName] = res
		package.loaded[key] = res
		return res
	end
	return _builtinRequire(modName)
end

-- 3. Minimal JSON serializer for test report export
local function JsonEscape(s)
	return tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', '\\r'):gsub('\t', '\\t')
end
local function JsonEncode(v)
	local t = type(v)
	if v == nil then return "null"
	elseif t == "boolean" then return v and "true" or "false"
	elseif t == "number" then return (v ~= v or v == math.huge or v == -math.huge) and "0" or tostring(v)
	elseif t == "string" then return '"' .. JsonEscape(v) .. '"'
	elseif t == "table" then
		local isArr, n = true, #v
		for k in pairs(v) do
			if type(k) ~= "number" or k < 1 or k > n or math.floor(k) ~= k then isArr = false; break end
		end
		local parts = {}
		if isArr then
			for i = 1, n do parts[i] = JsonEncode(v[i]) end
			return "[" .. table.concat(parts, ",") .. "]"
		else
			for k, val in pairs(v) do
				parts[#parts + 1] = '"' .. JsonEscape(k) .. '":' .. JsonEncode(val)
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return "null"
end
__ENCODE_RESULTS__ = JsonEncode

-- 4. Dota 2 Bot VM Constants
TEAM_RADIANT = 2
TEAM_DIRE = 3
TEAM_NEUTRAL = 4

LANE_NONE = 0
LANE_TOP = 1
LANE_MID = 2
LANE_BOT = 3

TOWER_TOP_1 = 0; TOWER_TOP_2 = 1; TOWER_TOP_3 = 2
TOWER_MID_1 = 3; TOWER_MID_2 = 4; TOWER_MID_3 = 5
TOWER_BOT_1 = 6; TOWER_BOT_2 = 7; TOWER_BOT_3 = 8
TOWER_BASE_1 = 9; TOWER_BASE_2 = 10

BARRACKS_TOP_MELEE = 0; BARRACKS_TOP_RANGED = 1
BARRACKS_MID_MELEE = 2; BARRACKS_MID_RANGED = 3
BARRACKS_BOT_MELEE = 4; BARRACKS_BOT_RANGED = 5

BOT_MODE_NONE = 0
BOT_MODE_LANING = 1
BOT_MODE_ATTACK = 2
BOT_MODE_ROAM = 3
BOT_MODE_RETREAT = 4
BOT_MODE_SECRET_SHOP = 5
BOT_MODE_SIDE_SHOP = 6
BOT_MODE_RUNE = 7
BOT_MODE_PUSH_TOWER_TOP = 8
BOT_MODE_PUSH_TOWER_MID = 9
BOT_MODE_PUSH_TOWER_BOT = 10
BOT_MODE_DEFEND_TOWER_TOP = 11
BOT_MODE_DEFEND_TOWER_MID = 12
BOT_MODE_DEFEND_TOWER_BOT = 13
BOT_MODE_ASSEMBLE = 14
BOT_MODE_ASSEMBLE_WITH_HUMANS = 15
BOT_MODE_TEAM_ROAM = 16
BOT_MODE_FARM = 17
BOT_MODE_DEFEND_ALLY = 18
BOT_MODE_EVASIVE_MANEUVERS = 19
BOT_MODE_ROSHAN = 20
BOT_MODE_ITEM = 21
BOT_MODE_WARD = 22
BOT_MODE_COMPANION = 23
BOT_MODE_MINION = 24
BOT_MODE_OUTPOST = 26

BOT_MODE_DESIRE_NONE = 0.0
BOT_MODE_DESIRE_VERYLOW = 0.1
BOT_MODE_DESIRE_LOW = 0.25
BOT_MODE_DESIRE_MODERATE = 0.5
BOT_MODE_DESIRE_HIGH = 0.75
BOT_MODE_DESIRE_VERYHIGH = 0.9
BOT_MODE_DESIRE_ABSOLUTE = 1.0

BOT_ACTION_DESIRE_NONE = 0.0
BOT_ACTION_DESIRE_VERYLOW = 0.1
BOT_ACTION_DESIRE_LOW = 0.25
BOT_ACTION_DESIRE_MODERATE = 0.5
BOT_ACTION_DESIRE_HIGH = 0.75
BOT_ACTION_DESIRE_VERYHIGH = 0.9
BOT_ACTION_DESIRE_ABSOLUTE = 1.0

BOT_ACTION_TYPE_NONE = 0
BOT_ACTION_TYPE_IDLE = 1
BOT_ACTION_TYPE_MOVE_TO = 2
BOT_ACTION_TYPE_MOVE_TO_DIRECTLY = 3
BOT_ACTION_TYPE_ATTACK = 4
BOT_ACTION_TYPE_ATTACKMOVE = 5
BOT_ACTION_TYPE_USE_ABILITY = 6
BOT_ACTION_TYPE_PICK_UP_RUNE = 7
BOT_ACTION_TYPE_PICK_UP_ITEM = 8
BOT_ACTION_TYPE_DROP_ITEM = 9
BOT_ACTION_TYPE_SHRINE = 10
BOT_ACTION_TYPE_DELAY = 11

UNIT_LIST_ALL = 0
UNIT_LIST_ALLIED_HEROES = 1
UNIT_LIST_ALLIED_CREEPS = 2
UNIT_LIST_ALLIED_WARDS = 3
UNIT_LIST_ALLIED_BUILDINGS = 4
UNIT_LIST_ALLIED_OTHER = 5
UNIT_LIST_ENEMY_HEROES = 6
UNIT_LIST_ENEMY_CREEPS = 7
UNIT_LIST_ENEMY_WARDS = 8
UNIT_LIST_ENEMY_BUILDINGS = 9
UNIT_LIST_NEUTRAL_CREEPS = 10

DAMAGE_TYPE_PHYSICAL = 1
DAMAGE_TYPE_MAGICAL = 2
DAMAGE_TYPE_PURE = 4
DAMAGE_TYPE_ALL = 7

ATTRIBUTE_STRENGTH = 0
ATTRIBUTE_AGILITY = 1
ATTRIBUTE_INTELLECT = 2
ATTRIBUTE_ALL = 3

GAMEMODE_AP = 1
GAMEMODE_CM = 2
GAMEMODE_MO = 11
GAMEMODE_1V1MID = 21
GAMEMODE_TURBO = 23

GAME_STATE_PRE_GAME = 4
GAME_STATE_GAME_IN_PROGRESS = 5

RUNE_POWERUP_1 = 0; RUNE_POWERUP_2 = 1
RUNE_BOUNTY_1 = 2; RUNE_BOUNTY_2 = 3; RUNE_BOUNTY_3 = 4; RUNE_BOUNTY_4 = 5
RUNE_STATUS_UNKNOWN = 0; RUNE_STATUS_AVAILABLE = 1; RUNE_STATUS_MISSING = 2
RUNE_INVALID = -1; RUNE_DOUBLEDAMAGE = 0; RUNE_HASTE = 1; RUNE_ILLUSION = 2
RUNE_INVISIBILITY = 3; RUNE_REGENERATION = 4; RUNE_BOUNTY = 5; RUNE_ARCANE = 6; RUNE_WATER = 7; RUNE_SHIELD = 8

PURCHASE_ITEM_SUCCESS = -1
ITEM_SLOT_TYPE_INVALID = -1; ITEM_SLOT_TYPE_MAIN = 0; ITEM_SLOT_TYPE_BACKPACK = 1; ITEM_SLOT_TYPE_STASH = 2

-- 5. Vector class with full Dota 2 Bot VM methods, operators & [1]/[2]/[3] indexing
local VecMT = {}
VecMT.__index = function(self, k)
	if k == 1 then return rawget(self, "x")
	elseif k == 2 then return rawget(self, "y")
	elseif k == 3 then return rawget(self, "z")
	else return VecMT[k] end
end
VecMT.__newindex = function(self, k, v)
	if k == 1 then rawset(self, "x", v)
	elseif k == 2 then rawset(self, "y", v)
	elseif k == 3 then rawset(self, "z", v)
	else rawset(self, k, v) end
end
function Vector(x, y, z)
	return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VecMT)
end
function PointToLineDistance(a, b, p)
	local abx, aby = b.x - a.x, b.y - a.y
	local len2 = abx * abx + aby * aby
	if len2 < 1e-6 then
		return { within = false, distance = math.sqrt((p.x - a.x)^2 + (p.y - a.y)^2), closest_point = a }
	end
	local t = ((p.x - a.x) * abx + (p.y - a.y) * aby) / len2
	local within = (t >= 0 and t <= 1)
	local tc = math.max(0, math.min(1, t))
	local cx, cy = a.x + tc * abx, a.y + tc * aby
	return { within = within, distance = math.sqrt((p.x - cx)^2 + (p.y - cy)^2), closest_point = Vector(cx, cy, a.z or 0) }
end
function VecMT:__add(b) return Vector(self.x + b.x, self.y + b.y, (self.z or 0) + (b.z or 0)) end
function VecMT:__sub(b) return Vector(self.x - b.x, self.y - b.y, (self.z or 0) - (b.z or 0)) end
function VecMT:__mul(s)
	if type(self) == "number" then return Vector(s.x * self, s.y * self, (s.z or 0) * self) end
	return Vector(self.x * s, self.y * s, (self.z or 0) * s)
end
function VecMT:__div(s) return Vector(self.x / s, self.y / s, (self.z or 0) / s) end
function VecMT:__unm() return Vector(-self.x, -self.y, -(self.z or 0)) end
function VecMT:__tostring() return string.format("Vector(%.1f, %.1f, %.1f)", self.x, self.y, self.z) end
function VecMT:Length2D() return math.sqrt(self.x * self.x + self.y * self.y) end
function VecMT:Length() return math.sqrt(self.x * self.x + self.y * self.y + self.z * self.z) end
function VecMT:Normalized()
	local l = self:Length2D()
	if l < 1e-6 then return Vector(1, 0, 0) end
	return Vector(self.x / l, self.y / l, 0)
end

-- Math globals from Valve Bot VM
function Clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi else return v end end
function Min(a, b) return (a < b) and a or b end
function Max(a, b) return (a > b) and a or b end
function RemapVal(v, a, b, c, d)
	if math.abs(b - a) < 1e-9 then return c end
	return c + (d - c) * ((v - a) / (b - a))
end
function RemapValClamped(v, a, b, c, d)
	if math.abs(b - a) < 1e-9 then return c end
	local t = Clamp((v - a) / (b - a), 0.0, 1.0)
	return c + (d - c) * t
end
function RandomInt(a, b) return math.floor((a + b) / 2) end
function RandomFloat(a, b) return (a + b) * 0.5 end
function RandomVector(len) return Vector(len or 0, 0, 0) end

-- 6. Canonical Patch 7.42 Map Coordinates
local MAP = {
	fountain = {
		[TEAM_RADIANT] = Vector(-6619, -6336, 384),
		[TEAM_DIRE]    = Vector( 6710,  6160, 384),
	},
	ancient = {
		[TEAM_RADIANT] = Vector(-5864, -5340, 256),
		[TEAM_DIRE]    = Vector( 5514,  4986, 256),
	},
	towers = {
		[TEAM_RADIANT] = {
			[TOWER_TOP_1]  = Vector(-6200,  1800, 128),
			[TOWER_TOP_2]  = Vector(-6150,  -850, 128),
			[TOWER_TOP_3]  = Vector(-6591, -3408, 256),
			[TOWER_MID_1]  = Vector(-1540, -1400, 128),
			[TOWER_MID_2]  = Vector(-3550, -2780, 128),
			[TOWER_MID_3]  = Vector(-4645, -4141, 256),
			[TOWER_BOT_1]  = Vector( 4900, -6100, 128),
			[TOWER_BOT_2]  = Vector( -100, -6120, 128),
			[TOWER_BOT_3]  = Vector(-3952, -6112, 256),
			[TOWER_BASE_1] = Vector(-5400, -5150, 256),
			[TOWER_BASE_2] = Vector(-5650, -4900, 256),
		},
		[TEAM_DIRE] = {
			[TOWER_TOP_1]  = Vector(-4700,  6000, 128),
			[TOWER_TOP_2]  = Vector(  100,  6000, 128),
			[TOWER_TOP_3]  = Vector( 3550,  5770, 256),
			[TOWER_MID_1]  = Vector(  520,   650, 128),
			[TOWER_MID_2]  = Vector( 2480,  2120, 128),
			[TOWER_MID_3]  = Vector( 4270,  3760, 256),
			[TOWER_BOT_1]  = Vector( 6200, -1800, 128),
			[TOWER_BOT_2]  = Vector( 6400,   400, 128),
			[TOWER_BOT_3]  = Vector( 6280,  3040, 256),
			[TOWER_BASE_1] = Vector( 4950,  4750, 256),
			[TOWER_BASE_2] = Vector( 5220,  4480, 256),
		},
	},
	barracks = {
		[TEAM_RADIANT] = {
			[BARRACKS_TOP_MELEE]  = Vector(-6400, -3720, 256),
			[BARRACKS_TOP_RANGED] = Vector(-6780, -3720, 256),
			[BARRACKS_MID_MELEE]  = Vector(-4780, -4450, 256),
			[BARRACKS_MID_RANGED] = Vector(-5020, -4220, 256),
			[BARRACKS_BOT_MELEE]  = Vector(-4260, -5920, 256),
			[BARRACKS_BOT_RANGED] = Vector(-4260, -6300, 256),
		},
		[TEAM_DIRE] = {
			[BARRACKS_TOP_MELEE]  = Vector( 3880,  5560, 256),
			[BARRACKS_TOP_RANGED] = Vector( 3880,  5960, 256),
			[BARRACKS_MID_MELEE]  = Vector( 4560,  3880, 256),
			[BARRACKS_MID_RANGED] = Vector( 4340,  4120, 256),
			[BARRACKS_BOT_MELEE]  = Vector( 6080,  3360, 256),
			[BARRACKS_BOT_RANGED] = Vector( 6460,  3360, 256),
		},
	},
}

-- Basic Item Cost lookup
local ITEM_COSTS = {
	item_tango = 90, item_flask = 100, item_clarity = 50, item_blood_grenade = 50,
	item_branches = 50, item_magic_stick = 200, item_magic_wand = 450, item_wraith_band = 505,
	item_bracer = 505, item_null_talisman = 505, item_bottle = 675, item_quelling_blade = 100,
	item_boots = 500, item_power_treads = 1400, item_phase_boots = 1500, item_arcane_boots = 1400,
	item_tranquil_boots = 900, item_travel_boots = 2500, item_travel_boots_2 = 4500,
	item_tpscroll = 100, item_ward_observer = 0, item_ward_sentry = 50, item_ward_dispenser = 50,
	item_smoke_of_deceit = 50, item_dust = 80,
	item_mask_of_madness = 1900, item_manta = 4650, item_black_king_bar = 4050,
	item_dragon_lance = 1900, item_hurricane_pike = 4450, item_butterfly = 5450,
	item_satanic = 5050, item_cyclone = 2600, item_wind_waker = 6825,
	item_ultimate_scepter = 4200, item_aghanims_shard = 1400, item_blink = 2250,
	item_blade_mail = 2100, item_glimmer_cape = 2150, item_force_staff = 2200,
	item_pipe = 3725, item_mekansm = 1775, item_guardian_greaves = 5050,
	item_crimson_guard = 3725, item_shivas_guard = 5175, item_assault = 5125,
	item_aegis = 0, item_heart = 5100, item_sheepstick = 5200, item_orchid = 3275,
	item_bloodthorn = 6625, item_mjollnir = 5500, item_spirit_vessel = 2780,
	item_solar_crest = 2600, item_aether_lens = 2275, item_boots_of_bearing = 4275,
}
function GetItemCost(name) return ITEM_COSTS[name] or 1000 end
function GetItemComponents(name) return {{}} end

-- 7. World State container (completely reset before EVERY test!)
WORLD = nil

local function Dist2D(a, b)
	if a == nil or b == nil then return 99999 end
	local dx, dy = (a.x or 0) - (b.x or 0), (a.y or 0) - (b.y or 0)
	return math.sqrt(dx * dx + dy * dy)
end

-- Mock Item
local function MakeItem(spec)
	if type(spec) == "string" then spec = { name = spec } end
	local it = {
		_name = spec.name,
		_cd = spec.cd or 0,
		_charges = spec.charges,
		_mana = spec.mana or 0,
		_castRange = spec.castRange or 550,
		_null = false,
	}
	function it:GetName() return self._name end
	function it:IsNull() return self._null end
	function it:IsFullyCastable() return (self._cd or 0) <= 0 and (self._charges == nil or self._charges > 0) end
	function it:IsCooldownReady() return (self._cd or 0) <= 0 end
	function it:GetCooldownTimeRemaining() return self._cd or 0 end
	function it:GetCurrentCharges() return self._charges or 1 end
	function it:GetManaCost() return self._mana or 0 end
	function it:GetCastRange() return self._castRange or 550 end
	function it:IsCombineLocked() return false end
	function it:IsPassive() return false end
	function it:IsToggle() return false end
	function it:IsUltimate() return false end
	function it:IsHidden() return false end
	function it:IsActivated() return true end
	function it:IsTrained() return true end
	function it:GetLevel() return 1 end
	return it
end

-- Mock Ability
local function MakeAbility(spec)
	local ab = {
		_name = spec.name,
		_level = spec.level or 1,
		_cd = spec.cd or 0,
		_mana = spec.mana or 100,
		_castRange = spec.castRange or 600,
		_damage = spec.damage or 150,
		_castPoint = spec.castPoint or 0.3,
		_isUlt = spec.isUlt == true,
		_specials = spec.specials or {},
		_null = false,
	}
	function ab:GetName() return self._name end
	function ab:IsNull() return self._null end
	function ab:IsTrained() return (self._level or 0) > 0 end
	function ab:GetLevel() return self._level or 0 end
	function ab:IsFullyCastable() return self:IsTrained() and (self._cd or 0) <= 0 end
	function ab:IsCooldownReady() return (self._cd or 0) <= 0 end
	function ab:GetCooldownTimeRemaining() return self._cd or 0 end
	function ab:GetManaCost() return self._mana or 0 end
	function ab:GetCastRange() return self._castRange or 600 end
	function ab:GetCastPoint() return self._castPoint or 0.3 end
	function ab:GetAbilityDamage() return self._damage or 0 end
	function ab:IsUltimate() return self._isUlt end
	function ab:IsPassive() return false end
	function ab:IsToggle() return false end
	function ab:GetSpecialValueInt(k) return self._specials[k] or 0 end
	function ab:GetSpecialValueFloat(k) return self._specials[k] or 0 end
	return ab
end

-- Mock Unit prototype matching Dota 2 Bot VM's `CDOTA_Bot_Script` class
CDOTA_Bot_Script = {}
CDOTA_Bot_Script.__index = CDOTA_Bot_Script

function CDOTA_Bot_Script:IsNull() return self._null end
function CDOTA_Bot_Script:IsAlive() return self._alive end
function CDOTA_Bot_Script:IsHero() return self._isHero end
function CDOTA_Bot_Script:IsBuilding() return self._isBuilding end
function CDOTA_Bot_Script:IsTower() return self._isTower end
function CDOTA_Bot_Script:IsCreep() return self._isCreep end
function CDOTA_Bot_Script:IsAncientCreep() return self._isAncient end
function CDOTA_Bot_Script:IsCourier() return false end
function CDOTA_Bot_Script:IsIllusion() return self._isIllusion end
function CDOTA_Bot_Script:IsBot() return self._isBot end
function CDOTA_Bot_Script:CanBeSeen() return self._canBeSeen end
function CDOTA_Bot_Script:IsInvulnerable() return self._invuln end
function CDOTA_Bot_Script:IsMagicImmune() return self._magicImmune end
function CDOTA_Bot_Script:IsAttackImmune() return false end
function CDOTA_Bot_Script:IsStunned() return self._stunned end
function CDOTA_Bot_Script:IsRooted() return self._rooted end
function CDOTA_Bot_Script:IsHexed() return self._hexed end
function CDOTA_Bot_Script:IsNightmared() return false end
function CDOTA_Bot_Script:IsSilenced() return self._silenced end
function CDOTA_Bot_Script:IsDisarmed() return self._disarmed end
function CDOTA_Bot_Script:IsMuted() return self._muted end
function CDOTA_Bot_Script:IsInvisible() return false end
function CDOTA_Bot_Script:IsChanneling() return self._channeling end
function CDOTA_Bot_Script:IsUsingAbility() return self._usingAbility end
function CDOTA_Bot_Script:IsCastingAbility() return self._castingAbility == true end
function CDOTA_Bot_Script:IsDominated() return false end
function CDOTA_Bot_Script:IsSpeciallyDeniable() return false end
function CDOTA_Bot_Script:GetUnitName() return self._name end
function CDOTA_Bot_Script:GetTeam() return self._team end
function CDOTA_Bot_Script:GetPlayerID() return self._id end
function CDOTA_Bot_Script:GetLocation() return self._loc end
function CDOTA_Bot_Script:GetExtrapolatedLocation(t) return self._loc end
function CDOTA_Bot_Script:GetLevel() return self._level end
function CDOTA_Bot_Script:GetHealth() return self._hp end
function CDOTA_Bot_Script:GetMaxHealth() return self._maxHp end
function CDOTA_Bot_Script:GetHealthRegen() return 5.0 end
function CDOTA_Bot_Script:GetMana() return self._mp end
function CDOTA_Bot_Script:GetMaxMana() return self._maxMp end
function CDOTA_Bot_Script:GetManaRegen() return 3.0 end
function CDOTA_Bot_Script:GetNetWorth() return self._nw end
function CDOTA_Bot_Script:GetGold() return self._gold end
function CDOTA_Bot_Script:GetAttackDamage() return self._atkDmg end
function CDOTA_Bot_Script:GetAttackRange() return self._atkRange end
function CDOTA_Bot_Script:GetAttackSpeed() return 1.0 / math.max(0.2, self._spa) end
function CDOTA_Bot_Script:GetSecondsPerAttack() return self._spa end
function CDOTA_Bot_Script:GetAttacksPerSecond() return 1.0 / math.max(0.2, self._spa) end
function CDOTA_Bot_Script:GetAttackPoint() return 0.35 end
function CDOTA_Bot_Script:GetAttackProjectileSpeed() return 900 end
function CDOTA_Bot_Script:GetBoundingRadius() return 24 end
function CDOTA_Bot_Script:GetArmor() return self._armor end
function CDOTA_Bot_Script:GetMagicResist() return 0.25 end
function CDOTA_Bot_Script:GetCurrentMovementSpeed() return self._ms end
function CDOTA_Bot_Script:GetBaseMovementSpeed() return self._ms end
function CDOTA_Bot_Script:GetFacing() return self._facing or 0 end
function CDOTA_Bot_Script:GetCurrentActiveAbility() return self._activeAbility end
function CDOTA_Bot_Script:GetPrimaryAttribute() return self._primaryAttr end
function CDOTA_Bot_Script:GetAttributeValue(attr) return 22 + (self._level or 12) * 2.5 end
function CDOTA_Bot_Script:GetAssignedLane() return self._assignedLane end
function CDOTA_Bot_Script:GetActiveMode() return self._activeMode end
function CDOTA_Bot_Script:GetActiveModeDesire() return self._activeModeDesire end
function CDOTA_Bot_Script:GetCurrentActionType() return self._actionType end
function CDOTA_Bot_Script:GetAttackTarget() return self._attackTarget end
function CDOTA_Bot_Script:GetTarget() return self._target end
function CDOTA_Bot_Script:SetTarget(t) self._target = t end
function CDOTA_Bot_Script:GetAnimActivity() return 0 end
function CDOTA_Bot_Script:NumQueuedActions() return self._queued end
function CDOTA_Bot_Script:GetNextItemPurchaseValue() return 2000 end
function CDOTA_Bot_Script:GetStashValue() return 0 end
function CDOTA_Bot_Script:GetCourierValue() return 0 end
function CDOTA_Bot_Script:GetMovementDirectionStability() return 1.0 end
function CDOTA_Bot_Script:IsFacingLocation(loc, deg) return true end
function CDOTA_Bot_Script:HasScepter() return self:FindItemSlot("item_ultimate_scepter") >= 0 end
function CDOTA_Bot_Script:GetRespawnTime() return self._alive and 0 or self._respawnRemaining end
function CDOTA_Bot_Script:GetStunDuration(bAvail) return self._stunDur end
function CDOTA_Bot_Script:GetSlowDuration(bAvail) return self._slowDur end
function CDOTA_Bot_Script:GetOffensivePower() return self._nw * 0.1 + self._level * 100 end
function CDOTA_Bot_Script:GetRawOffensivePower() return self._nw * 0.1 + self._level * 100 end
function CDOTA_Bot_Script:GetEstimatedDamageToTarget(bAvail, tgt, dur, dType)
	local dps = (self._atkDmg / math.max(0.25, self._spa)) * 0.8 + (self._level * 18)
	return dps * (dur or 3.0)
end
function CDOTA_Bot_Script:GetActualIncomingDamage(dmg, dType)
	if dType == DAMAGE_TYPE_MAGICAL then return dmg * 0.75 end
	if dType == DAMAGE_TYPE_PHYSICAL then return dmg * 0.70 end
	return dmg
end
function CDOTA_Bot_Script:DistanceFromFountain()
	return Dist2D(self._loc, MAP.fountain[self._team] or Vector(0, 0, 0))
end
function CDOTA_Bot_Script:DistanceFromSecretShop() return 4000 end
function CDOTA_Bot_Script:WasRecentlyDamagedByAnyHero(sec)
	if type(self._recentHeroDmg) == "number" then return self._recentHeroDmg <= sec end
	return self._recentHeroDmg == true
end
function CDOTA_Bot_Script:WasRecentlyDamagedByHero(h, sec) return self:WasRecentlyDamagedByAnyHero(sec) end
function CDOTA_Bot_Script:WasRecentlyDamagedByTower(sec) return self._recentTowerDmg == true end
function CDOTA_Bot_Script:WasRecentlyDamagedByCreep(sec) return false end
function CDOTA_Bot_Script:TimeSinceDamagedByAnyHero()
	if type(self._recentHeroDmg) == "number" then return self._recentHeroDmg end
	return self._recentHeroDmg and 0.5 or 99.0
end
function CDOTA_Bot_Script:HasModifier(name) return self._modifiers[name] ~= nil end
function CDOTA_Bot_Script:GetModifierByName(name) return self._modifiers[name] ~= nil and name or -1 end
function CDOTA_Bot_Script:GetModifierStackCount(idx)
	local m = self._modifiers[idx]
	return m and (m.stacks or 1) or 0
end
function CDOTA_Bot_Script:NumModifiers()
	local c = 0; for _ in pairs(self._modifiers) do c = c + 1 end; return c
end
function CDOTA_Bot_Script:GetModifierName(i)
	local k = 0
	for name in pairs(self._modifiers) do if k == i then return name end; k = k + 1 end
	return ""
end
function CDOTA_Bot_Script:GetModifierRemainingDuration(i)
	local k = 0
	for _, m in pairs(self._modifiers) do if k == i then return m.time or 0 end; k = k + 1 end
	return 0
end
function CDOTA_Bot_Script:GetItemInSlot(slot) return self._items[slot] end
function CDOTA_Bot_Script:FindItemSlot(name)
	for sl, it in pairs(self._items) do
		if it and it:GetName() == name then return sl end
	end
	return -1
end
function CDOTA_Bot_Script:GetItemSlotType(slot)
	if slot >= 0 and slot <= 5 then return ITEM_SLOT_TYPE_MAIN
	elseif slot >= 6 and slot <= 8 then return ITEM_SLOT_TYPE_BACKPACK
	elseif slot >= 9 and slot <= 14 then return ITEM_SLOT_TYPE_STASH
	else return ITEM_SLOT_TYPE_INVALID end
end
function CDOTA_Bot_Script:GetAbilityByName(name) return self._abilities[name] end
function CDOTA_Bot_Script:GetAbilityInSlot(i)
	local k = 0
	for _, ab in pairs(self._abilities) do if k == i then return ab end; k = k + 1 end
	return nil
end
function CDOTA_Bot_Script:GetNearbyHeroes(rad, bEnemies, modeFilter)
	local out = {}
	local targetTeam = bEnemies and (self._team == TEAM_RADIANT and TEAM_DIRE or TEAM_RADIANT) or self._team
	for _, h in ipairs(WORLD.heroes) do
		if h ~= self and h:IsAlive() and h:GetTeam() == targetTeam
		and (not bEnemies or h:CanBeSeen())
		and Dist2D(self._loc, h._loc) <= rad
		and (modeFilter == nil or modeFilter == BOT_MODE_NONE or h:GetActiveMode() == modeFilter) then
			out[#out + 1] = h
		end
	end
	table.sort(out, function(a, b) return Dist2D(self._loc, a._loc) < Dist2D(self._loc, b._loc) end)
	return out
end
function CDOTA_Bot_Script:GetNearbyTowers(rad, bEnemies)
	local out = {}
	local targetTeam = bEnemies and (self._team == TEAM_RADIANT and TEAM_DIRE or TEAM_RADIANT) or self._team
	for _, tw in pairs(WORLD.towers[targetTeam] or {}) do
		if tw:IsAlive() and Dist2D(self._loc, tw._loc) <= rad then out[#out + 1] = tw end
	end
	table.sort(out, function(a, b) return Dist2D(self._loc, a._loc) < Dist2D(self._loc, b._loc) end)
	return out
end
function CDOTA_Bot_Script:GetNearbyBarracks(rad, bEnemies)
	local out = {}
	local targetTeam = bEnemies and (self._team == TEAM_RADIANT and TEAM_DIRE or TEAM_RADIANT) or self._team
	for _, b in pairs(WORLD.barracks[targetTeam] or {}) do
		if b:IsAlive() and Dist2D(self._loc, b._loc) <= rad then out[#out + 1] = b end
	end
	return out
end
function CDOTA_Bot_Script:GetNearbyLaneCreeps(rad, bEnemies)
	local out = {}
	local targetTeam = bEnemies and (self._team == TEAM_RADIANT and TEAM_DIRE or TEAM_RADIANT) or self._team
	for _, c in ipairs(WORLD.laneCreeps) do
		if c:IsAlive() and c:GetTeam() == targetTeam and Dist2D(self._loc, c._loc) <= rad then
			out[#out + 1] = c
		end
	end
	return out
end
function CDOTA_Bot_Script:GetNearbyNeutralCreeps(rad)
	local out = {}
	for _, c in ipairs(WORLD.neutralCreeps) do
		if c:IsAlive() and Dist2D(self._loc, c._loc) <= rad then out[#out + 1] = c end
	end
	return out
end
function CDOTA_Bot_Script:GetNearbyCreeps(rad, bEnemies)
	local out = self:GetNearbyLaneCreeps(rad, bEnemies)
	if bEnemies then
		for _, c in ipairs(self:GetNearbyNeutralCreeps(rad)) do out[#out + 1] = c end
	end
	return out
end
function CDOTA_Bot_Script:GetNearbyTrees(rad) return {} end
function CDOTA_Bot_Script:GetIncomingTrackingProjectiles() return {} end
function CDOTA_Bot_Script:Action_MoveToLocation(loc) self._actions[#self._actions + 1] = { kind = "move", loc = loc } end
function CDOTA_Bot_Script:Action_MoveDirectly(loc) self._actions[#self._actions + 1] = { kind = "move_direct", loc = loc } end
function CDOTA_Bot_Script:Action_AttackUnit(tgt, once) self._actions[#self._actions + 1] = { kind = "attack", target = tgt, once = once } end
function CDOTA_Bot_Script:Action_AttackMove(loc) self._actions[#self._actions + 1] = { kind = "attack_move", loc = loc } end
function CDOTA_Bot_Script:Action_UseAbility(ab) self._actions[#self._actions + 1] = { kind = "ability", ability = ab } end
function CDOTA_Bot_Script:Action_UseAbilityOnEntity(ab, tgt) self._actions[#self._actions + 1] = { kind = "ability_unit", ability = ab, target = tgt } end
function CDOTA_Bot_Script:Action_UseAbilityOnLocation(ab, loc) self._actions[#self._actions + 1] = { kind = "ability_loc", ability = ab, loc = loc } end
function CDOTA_Bot_Script:Action_UseAbilityOnTree(ab, tr) self._actions[#self._actions + 1] = { kind = "ability_tree", ability = ab, tree = tr } end
function CDOTA_Bot_Script:ActionPush_UseAbility(ab) self:Action_UseAbility(ab) end
function CDOTA_Bot_Script:ActionPush_UseAbilityOnEntity(ab, tgt) self:Action_UseAbilityOnEntity(ab, tgt) end
function CDOTA_Bot_Script:ActionPush_UseAbilityOnLocation(ab, loc) self:Action_UseAbilityOnLocation(ab, loc) end
function CDOTA_Bot_Script:ActionPush_UseAbilityOnTree(ab, tr) self:Action_UseAbilityOnTree(ab, tr) end
function CDOTA_Bot_Script:ActionQueue_UseAbility(ab) self:Action_UseAbility(ab) end
function CDOTA_Bot_Script:ActionQueue_UseAbilityOnEntity(ab, tgt) self:Action_UseAbilityOnEntity(ab, tgt) end
function CDOTA_Bot_Script:ActionQueue_UseAbilityOnLocation(ab, loc) self:Action_UseAbilityOnLocation(ab, loc) end
function CDOTA_Bot_Script:ActionQueue_UseAbilityOnTree(ab, tr) self:Action_UseAbilityOnTree(ab, tr) end
function CDOTA_Bot_Script:Action_PickUpItem(it) self._actions[#self._actions + 1] = { kind = "pickup", item = it } end
function CDOTA_Bot_Script:Action_DropItem(it, loc) self._actions[#self._actions + 1] = { kind = "drop", item = it, loc = loc } end
function CDOTA_Bot_Script:Action_ClearActions(bStop) self._actions[#self._actions + 1] = { kind = "clear", stop = bStop }; self._queued = 0 end
function CDOTA_Bot_Script:ActionImmediate_Chat(msg, bAll) self._actions[#self._actions + 1] = { kind = "chat", msg = msg } end
function CDOTA_Bot_Script:ActionImmediate_Ping(x, y, bNormal) self._actions[#self._actions + 1] = { kind = "ping", x = x, y = y } end
function CDOTA_Bot_Script:ActionImmediate_Glyph() self._actions[#self._actions + 1] = { kind = "glyph" } end
function CDOTA_Bot_Script:ActionImmediate_SwapItems(s1, s2) self._actions[#self._actions + 1] = { kind = "swap", s1 = s1, s2 = s2 } end
function CDOTA_Bot_Script:ActionImmediate_PurchaseItem(name) self._actions[#self._actions + 1] = { kind = "buy", name = name }; return PURCHASE_ITEM_SUCCESS end
function CDOTA_Bot_Script:ActionImmediate_SellItem(it) self._actions[#self._actions + 1] = { kind = "sell", item = it } end
function CDOTA_Bot_Script:Action_PickUpRune(r) self._actions[#self._actions + 1] = { kind = "rune", rune = r } end
function CDOTA_Bot_Script:GetMostRecentPing() return nil end

local _pristineBotProto = {}
for k, v in pairs(CDOTA_Bot_Script) do _pristineBotProto[k] = v end

-- Mock Unit (Hero / Building / Creep / Roshan / Tormentor)
local function MakeUnit(spec)
	local u = setmetatable({
		_id = spec.pid or -1,
		_name = spec.name or "npc_dota_hero_luna",
		_team = spec.team or TEAM_RADIANT,
		_loc = spec.loc or Vector(-6000, -5500, 128),
		_alive = (spec.alive ~= false),
		_isHero = (spec.isHero ~= false),
		_isBuilding = (spec.isBuilding == true),
		_isTower = (spec.isTower == true),
		_isCreep = (spec.isCreep == true),
		_isAncient = (spec.isAncient == true),
		_isIllusion = (spec.isIllusion == true),
		_isBot = (spec.isBot ~= false),
		_canBeSeen = (spec.canBeSeen ~= false),
		_level = spec.level or 12,
		_maxHp = spec.maxHp or 1600,
		_hp = nil,
		_maxMp = spec.maxMp or 800,
		_mp = nil,
		_nw = spec.nw or 8000,
		_gold = spec.gold or 500,
		_atkDmg = spec.atkDmg or 110,
		_atkRange = spec.atkRange or 350,
		_spa = spec.spa or 0.85,
		_armor = spec.armor or 8,
		_ms = spec.ms or 350,
		_pos = spec.pos or 1,
		_assignedLane = spec.lane or LANE_BOT,
		_activeMode = spec.activeMode or BOT_MODE_NONE,
		_activeModeDesire = spec.activeModeDesire or 0.0,
		_actionType = spec.actionType or BOT_ACTION_TYPE_NONE,
		_attackTarget = spec.attackTarget,
		_target = spec.target,
		_modifiers = {},
		_items = {},
		_abilities = {},
		_recentHeroDmg = spec.recentHeroDmg or false,
		_recentTowerDmg = spec.recentTowerDmg or false,
		_stunDur = spec.stunDur or 0,
		_slowDur = spec.slowDur or 0,
		_invuln = spec.invuln == true,
		_magicImmune = spec.magicImmune == true,
		_stunned = spec.stunned == true,
		_rooted = spec.rooted == true,
		_hexed = spec.hexed == true,
		_silenced = spec.silenced == true,
		_disarmed = spec.disarmed == true,
		_muted = spec.muted == true,
		_channeling = spec.channeling == true,
		_usingAbility = spec.usingAbility == true,
		_primaryAttr = spec.primaryAttr or ATTRIBUTE_AGILITY,
		_respawnRemaining = spec.respawnRemaining or 0,
		_lastSeenAgo = spec.lastSeenAgo or 0.0,
		_lastSeenLoc = spec.lastSeenLoc,
		_actions = {},
		_queued = 0,
		_null = false,
	}, CDOTA_Bot_Script)
	u._hp = spec.hp or math.floor(u._maxHp * (spec.hpPct or 1.0))
	u._mp = spec.mp or math.floor(u._maxMp * (spec.mpPct or 1.0))

	if spec.modifiers then
		for k, v in pairs(spec.modifiers) do
			if type(k) == "number" then u._modifiers[v] = { time = 5.0, stacks = 1 }
			elseif type(v) == "table" then u._modifiers[k] = v
			elseif type(v) == "number" then u._modifiers[k] = { time = v, stacks = 1 }
			elseif v == true then u._modifiers[k] = { time = 5.0, stacks = 1 } end
		end
	end
	if spec.items then
		for slot, itSpec in pairs(spec.items) do
			local idx = (type(slot) == "number") and (slot - 1) or slot
			if type(slot) == "number" and slot >= 0 and spec.items[0] ~= nil then idx = slot end
			if itSpec == "item_tpscroll" or (type(itSpec) == "table" and itSpec.name == "item_tpscroll") then
				u._items[15] = MakeItem(itSpec)
			else
				u._items[idx] = MakeItem(itSpec)
			end
		end
	end
	if spec.hasAegis and u._isHero then
		u._items[4] = MakeItem({ name = "item_aegis" })
	end
	if spec.hasTP ~= false and u._isHero and u._items[15] == nil then
		u._items[15] = MakeItem({ name = "item_tpscroll", cd = spec.tpCd or 0, charges = spec.tpCharges or 1 })
	end
	if spec.abilities then
		for _, abSpec in ipairs(spec.abilities) do
			local ab = MakeAbility(abSpec)
			u._abilities[ab._name] = ab
		end
	end
	return u
end

-- 8. Global Dota 2 Bot VM API bindings
function GetTeam() return WORLD.myTeam end
function GetOpposingTeam() return (WORLD.myTeam == TEAM_RADIANT) and TEAM_DIRE or TEAM_RADIANT end
function GetBot() return WORLD.activeBot end
function DotaTime() return WORLD.time end
function GameTime() return WORLD.time + 90 end
function GetGameMode() return WORLD.gameMode or GAMEMODE_AP end
function GetGameState() return GAME_STATE_GAME_IN_PROGRESS end
function GetWorldBounds() return { -8288, -8288, 8288, 8288 } end
function GetHeightLevel(loc)
	if WORLD ~= nil and WORLD.heightFn ~= nil and loc ~= nil then return WORLD.heightFn(loc) end
	return 128
end
function IsLocationPassable(loc) return loc ~= nil end
function IsLocationVisible(loc) return true end
function IsRadiusVisible(loc, r) return true end
function GetTimeOfDay() return (math.floor(math.max(0, WORLD.time) / 300) % 2 == 0) and 0.5 or 0.1 end
function GetRoshanKillTime() return WORLD.roshanKillTime or -1000 end
function GetGlyphCooldown() return WORLD.glyphCd or 0 end
function GetLinearProjectiles() return WORLD.linearProjectiles or {} end
function GetAvoidanceZones() error("FORBIDDEN: GetAvoidanceZones() crashes 7.42 server.dll!") end
function GetDroppedItemList() return WORLD.droppedItems or {} end
function GetIncomingTeleports() return WORLD.incomingTPs or {} end
function GetNeutralSpawners() return WORLD.neutralSpawners or {} end
function GetRuneSpawnLocation(r)
	local locs = {
		[RUNE_POWERUP_1] = Vector(-1640, 1112, 128),
		[RUNE_POWERUP_2] = Vector( 1180, -1200, 128),
		[RUNE_BOUNTY_1]  = Vector(-4100,  1600, 128),
		[RUNE_BOUNTY_2]  = Vector( 3600, -1800, 128),
		[RUNE_BOUNTY_3]  = Vector(-3100, -2800, 128),
		[RUNE_BOUNTY_4]  = Vector( 3100,  2800, 128),
	}
	return locs[r] or Vector(0, 0, 128)
end
function GetRuneStatus(r) return WORLD.runeStatus[r] or RUNE_STATUS_AVAILABLE end
function GetRuneType(r) return (r >= RUNE_BOUNTY_1) and RUNE_BOUNTY or RUNE_HASTE end
function GetRuneTimeSinceSeen(r) return 0 end

function GetAncient(team) return WORLD.ancients[team] end
function GetTower(team, slot)
	local tw = WORLD.towers[team] and WORLD.towers[team][slot]
	if tw ~= nil and tw:IsAlive() then return tw end
	return nil
end
function GetBarracks(team, slot)
	local b = WORLD.barracks[team] and WORLD.barracks[team][slot]
	if b ~= nil and b:IsAlive() then return b end
	return nil
end

function GetTeamPlayers(team)
	local out = {}
	for _, h in ipairs(WORLD.heroes) do
		if h:GetTeam() == team then out[#out + 1] = h:GetPlayerID() end
	end
	return out
end
function GetTeamMember(idx)
	local cnt = 0
	for _, h in ipairs(WORLD.heroes) do
		if h:GetTeam() == WORLD.myTeam then
			cnt = cnt + 1
			if cnt == idx then return h end
		end
	end
	return nil
end
function GetTeamForPlayer(pid)
	local h = WORLD.heroByPid[pid]
	return h and h:GetTeam() or TEAM_RADIANT
end
function IsHeroAlive(pid)
	local h = WORLD.heroByPid[pid]
	return h ~= nil and h:IsAlive()
end
function IsPlayerBot(pid)
	local h = WORLD.heroByPid[pid]
	return h == nil or h:IsBot()
end
function GetHeroLevel(pid)
	local h = WORLD.heroByPid[pid]
	return h and h:GetLevel() or 1
end
function GetSelectedHeroName(pid)
	local h = WORLD.heroByPid[pid]
	return h and h:GetUnitName() or ""
end
function GetHeroKills(pid) return 0 end
function GetHeroDeaths(pid) return 0 end
function GetHeroAssists(pid) return 0 end
function GetHeroLastSeenInfo(pid)
	local h = WORLD.heroByPid[pid]
	if h == nil then return {} end
	return { { location = h._lastSeenLoc or h._loc, time_since_seen = h._lastSeenAgo or 0.0 } }
end
function GetUnitList(listType)
	local out = {}
	if listType == UNIT_LIST_ALLIED_HEROES then
		for _, h in ipairs(WORLD.heroes) do if h:GetTeam() == WORLD.myTeam then out[#out + 1] = h end end
	elseif listType == UNIT_LIST_ENEMY_HEROES then
		for _, h in ipairs(WORLD.heroes) do if h:GetTeam() == GetOpposingTeam() and h:CanBeSeen() then out[#out + 1] = h end end
	elseif listType == UNIT_LIST_ALLIED_CREEPS then
		for _, c in ipairs(WORLD.laneCreeps) do if c:GetTeam() == WORLD.myTeam then out[#out + 1] = c end end
	elseif listType == UNIT_LIST_ENEMY_CREEPS then
		for _, c in ipairs(WORLD.laneCreeps) do if c:GetTeam() == GetOpposingTeam() then out[#out + 1] = c end end
	elseif listType == UNIT_LIST_NEUTRAL_CREEPS then
		for _, c in ipairs(WORLD.neutralCreeps) do out[#out + 1] = c end
	elseif listType == UNIT_LIST_ALLIED_WARDS then
		for _, w in ipairs(WORLD.wards) do if w:GetTeam() == WORLD.myTeam then out[#out + 1] = w end end
	elseif listType == UNIT_LIST_ENEMY_WARDS then
		for _, w in ipairs(WORLD.wards) do if w:GetTeam() == GetOpposingTeam() then out[#out + 1] = w end end
	elseif listType == UNIT_LIST_ALLIED_BUILDINGS then
		for _, tw in pairs(WORLD.towers[WORLD.myTeam] or {}) do if tw:IsAlive() then out[#out + 1] = tw end end
		for _, b in pairs(WORLD.barracks[WORLD.myTeam] or {}) do if b:IsAlive() then out[#out + 1] = b end end
		out[#out + 1] = WORLD.ancients[WORLD.myTeam]
	elseif listType == UNIT_LIST_ENEMY_BUILDINGS then
		for _, tw in pairs(WORLD.towers[GetOpposingTeam()] or {}) do if tw:IsAlive() then out[#out + 1] = tw end end
		for _, b in pairs(WORLD.barracks[GetOpposingTeam()] or {}) do if b:IsAlive() then out[#out + 1] = b end end
		out[#out + 1] = WORLD.ancients[GetOpposingTeam()]
	elseif listType == UNIT_LIST_ALL then
		for _, h in ipairs(WORLD.heroes) do
			if h:GetTeam() == WORLD.myTeam or h:CanBeSeen() then out[#out + 1] = h end
		end
		for _, c in ipairs(WORLD.laneCreeps) do out[#out + 1] = c end
		for _, c in ipairs(WORLD.neutralCreeps) do out[#out + 1] = c end
		for _, w in ipairs(WORLD.wards) do out[#out + 1] = w end
		for _, teamId in ipairs({ TEAM_RADIANT, TEAM_DIRE }) do
			for _, tw in pairs(WORLD.towers[teamId] or {}) do if tw:IsAlive() then out[#out + 1] = tw end end
			for _, b in pairs(WORLD.barracks[teamId] or {}) do if b:IsAlive() then out[#out + 1] = b end end
			if WORLD.ancients[teamId] then out[#out + 1] = WORLD.ancients[teamId] end
		end
	end
	return out
end

function GetUnitToUnitDistance(a, b)
	if a == nil or b == nil then return 99999 end
	return Dist2D(a:GetLocation(), b:GetLocation())
end
function GetUnitToLocationDistance(u, loc)
	if u == nil or loc == nil then return 99999 end
	return Dist2D(u:GetLocation(), loc)
end
function GetLaneFrontAmount(team, lane, bIgnoreTowers)
	return (WORLD.laneFrontAmount[team] and WORLD.laneFrontAmount[team][lane]) or 0.5
end
function GetLocationAlongLane(lane, amt)
	amt = Clamp(amt or 0.5, 0.0, 1.0)
	if lane == LANE_TOP then
		if amt <= 0.5 then return Vector(-6200, -4500 + amt * 2 * 10500, 128)
		else return Vector(-6200 + (amt - 0.5) * 2 * 10500, 6000, 128) end
	elseif lane == LANE_BOT then
		if amt <= 0.5 then return Vector(-4500 + amt * 2 * 10700, -6100, 128)
		else return Vector(6200, -6100 + (amt - 0.5) * 2 * 9600, 128) end
	else
		return Vector(-5200 + amt * 10200, -4800 + amt * 9200, 128)
	end
end
function GetLaneFrontLocation(team, lane, delta)
	if WORLD.laneFrontLoc[team] and WORLD.laneFrontLoc[team][lane] then
		local base = WORLD.laneFrontLoc[team][lane]
		if delta == nil or delta == 0 then return base end
		local anc = MAP.ancient[team]
		local dir = (base - anc):Normalized()
		return base + dir * delta
	end
	local amt = GetLaneFrontAmount(team, lane, false)
	if team == TEAM_DIRE then amt = 1.0 - amt end
	local base = GetLocationAlongLane(lane, amt)
	if delta == nil or delta == 0 then return base end
	local anc = MAP.ancient[team]
	local dir = (base - anc):Normalized()
	return base + dir * delta
end
function GetAmountAlongLane(lane, loc)
	local bestAmt, bestD = 0.5, 99999
	for i = 0, 20 do
		local a = i / 20.0
		local p = GetLocationAlongLane(lane, a)
		local d = Dist2D(loc, p)
		if d < bestD then bestD, bestAmt = d, a end
	end
	return { amount = bestAmt, distance = bestD }
end
function GetPushLaneDesire(lane) return WORLD.nativePushDesire[lane] or 0.5 end
function GetDefendLaneDesire(lane) return WORLD.nativeDefendDesire[lane] or 0.5 end
function GetFarmLaneDesire(lane) return 0.5 end
function GetRoshanDesire() return WORLD.roshanDesire or 0.0 end
function GetNumCouriers() return 0 end
function GetCourier(i) return nil end
function IsCourierAvailable() return false end

-- Snapshot pristine globals patched by aba_global_overrides.lua
local _pristineGlobals = {
	GetTeamPlayers = GetTeamPlayers,
	GetUnitToUnitDistance = GetUnitToUnitDistance,
	RandomFloat = RandomFloat,
	print = print,
}

-- 9. Fresh World Builder + Module Reset Helper
function ResetModules()
	for k in pairs(package.loaded) do
		if _origLoaded[k] == nil then package.loaded[k] = nil end
	end
	for k in pairs(CDOTA_Bot_Script) do CDOTA_Bot_Script[k] = nil end
	for k, v in pairs(_pristineBotProto) do CDOTA_Bot_Script[k] = v end
	for k, v in pairs(_pristineGlobals) do _G[k] = v end
end

function BuildWorld(cfg)
	cfg = cfg or {}
	ResetModules()
	local myTeam = cfg.myTeam or TEAM_RADIANT
	local enTeam = (myTeam == TEAM_RADIANT) and TEAM_DIRE or TEAM_RADIANT

	WORLD = {
		myTeam = myTeam,
		time = cfg.time or 1500, -- default 25:00
		gameMode = cfg.gameMode or GAMEMODE_AP,
		roshanKillTime = cfg.roshanKillTime or -1000, -- Roshan alive by default
		glyphCd = cfg.glyphCd or 0,
		heroes = {},
		heroByPid = {},
		towers = { [TEAM_RADIANT] = {}, [TEAM_DIRE] = {} },
		barracks = { [TEAM_RADIANT] = {}, [TEAM_DIRE] = {} },
		ancients = {},
		laneCreeps = {},
		neutralCreeps = {},
		wards = {},
		incomingTPs = cfg.incomingTPs or {},
		droppedItems = cfg.droppedItems or {},
		linearProjectiles = cfg.linearProjectiles or {},
		runeStatus = cfg.runeStatus or {},
		laneFrontAmount = { [TEAM_RADIANT] = { 0.5, 0.5, 0.5 }, [TEAM_DIRE] = { 0.5, 0.5, 0.5 } },
		laneFrontLoc = { [TEAM_RADIANT] = {}, [TEAM_DIRE] = {} },
		nativePushDesire = cfg.nativePushDesire or { [LANE_TOP] = 0.5, [LANE_MID] = 0.5, [LANE_BOT] = 0.5 },
		nativeDefendDesire = cfg.nativeDefendDesire or { [LANE_TOP] = 0.5, [LANE_MID] = 0.5, [LANE_BOT] = 0.5 },
		roshanDesire = cfg.roshanDesire or 0.0,
		activeBot = nil,
	}

	if cfg.laneFrontAmount then
		for tm, tbl in pairs(cfg.laneFrontAmount) do
			for ln, amt in pairs(tbl) do WORLD.laneFrontAmount[tm][ln] = amt end
		end
	end
	if cfg.laneFrontLoc then
		for tm, tbl in pairs(cfg.laneFrontLoc) do
			for ln, loc in pairs(tbl) do WORLD.laneFrontLoc[tm][ln] = loc end
		end
	end

	-- Create Ancients
	for _, tm in ipairs({ TEAM_RADIANT, TEAM_DIRE }) do
		WORLD.ancients[tm] = MakeUnit({
			name = (tm == TEAM_RADIANT) and "dota_goodguys_fort" or "dota_badguys_fort",
			team = tm, loc = MAP.ancient[tm], isHero = false, isBuilding = true, maxHp = 4500, hpPct = 1.0,
		})
	end

	-- Create Towers (default all alive unless listed in deadTowers)
	local deadMap = cfg.deadTowers or {}
	for _, tm in ipairs({ TEAM_RADIANT, TEAM_DIRE }) do
		local tmDead = deadMap[tm] or {}
		for slot, loc in pairs(MAP.towers[tm]) do
			local tier = (slot % 3) + 1
			if slot >= TOWER_BASE_1 then tier = 4 end
			local alive = (tmDead[slot] ~= true)
			local tName = ((tm == TEAM_RADIANT) and "npc_dota_goodguys_tower" or "npc_dota_badguys_tower") .. tostring(tier)
			WORLD.towers[tm][slot] = MakeUnit({
				name = tName, team = tm, loc = loc, alive = alive, isHero = false,
				isBuilding = true, isTower = true, maxHp = 2500, hpPct = 1.0, atkDmg = 170, atkRange = 700,
			})
		end
	end

	-- Create Barracks
	local deadRax = cfg.deadBarracks or {}
	for _, tm in ipairs({ TEAM_RADIANT, TEAM_DIRE }) do
		local tmDead = deadRax[tm] or {}
		for slot, loc in pairs(MAP.barracks[tm]) do
			WORLD.barracks[tm][slot] = MakeUnit({
				name = "npc_dota_rax_" .. tostring(slot), team = tm, loc = loc, alive = (tmDead[slot] ~= true),
				isHero = false, isBuilding = true, maxHp = 2200, hpPct = 1.0,
			})
		end
	end

	-- Default 5v5 neutral generic teams if not overridden (zero concrete Dota hero names!)
	local defaultAllies = cfg.allies or {
		{ pid = 0, pos = 1, lane = LANE_BOT, nw = 12000, level = 15, loc = Vector(1000, -4500, 128) },
		{ pid = 1, pos = 2, lane = LANE_MID, nw = 11500, level = 15, loc = Vector(-2000, -1500, 128) },
		{ pid = 2, pos = 3, lane = LANE_TOP, nw = 10000, level = 14, loc = Vector(-4000, 500, 128), stunDur = 2.5 },
		{ pid = 3, pos = 4, lane = LANE_TOP, nw = 6500,  level = 12, loc = Vector(-4200, 300, 128), stunDur = 3.0, primaryAttr = ATTRIBUTE_INTELLECT },
		{ pid = 4, pos = 5, lane = LANE_BOT, nw = 6000,  level = 12, loc = Vector(600, -4800, 128), stunDur = 2.0, primaryAttr = ATTRIBUTE_INTELLECT },
	}
	local defaultEnemies = cfg.enemies or {
		{ pid = 5, pos = 1, lane = LANE_TOP, nw = 12000, level = 15, loc = Vector(-1000, 4500, 128) },
		{ pid = 6, pos = 2, lane = LANE_MID, nw = 11500, level = 15, loc = Vector(2000, 1500, 128) },
		{ pid = 7, pos = 3, lane = LANE_BOT, nw = 10000, level = 14, loc = Vector(4000, -500, 128) },
		{ pid = 8, pos = 4, lane = LANE_BOT, nw = 6500,  level = 12, loc = Vector(4200, -300, 128) },
		{ pid = 9, pos = 5, lane = LANE_TOP, nw = 6000,  level = 12, loc = Vector(-800, 4600, 128) },
	}

	local allies, enemies = {}, {}
	for i, s in ipairs(defaultAllies) do
		s.team = myTeam
		s.pid = s.pid or (i - 1)
		if s.name == nil then s.name = "npc_dota_hero_generic_a" .. tostring(i) end
		local h = MakeUnit(s)
		WORLD.heroes[#WORLD.heroes + 1] = h
		WORLD.heroByPid[h._id] = h
		allies[i] = h
	end
	for i, s in ipairs(defaultEnemies) do
		s.team = enTeam
		s.pid = s.pid or (4 + i)
		if s.name == nil then s.name = "npc_dota_hero_generic_e" .. tostring(i) end
		local h = MakeUnit(s)
		WORLD.heroes[#WORLD.heroes + 1] = h
		WORLD.heroByPid[h._id] = h
		enemies[i] = h
	end

	-- Creeps
	for _, cs in ipairs(cfg.laneCreeps or {}) do
		cs.isHero = false; cs.isCreep = true; cs.maxHp = cs.maxHp or 550; cs.atkDmg = cs.atkDmg or 25
		if cs.name == nil then cs.name = (cs.team == TEAM_RADIANT) and "npc_dota_creep_goodguys_melee" or "npc_dota_creep_badguys_melee" end
		WORLD.laneCreeps[#WORLD.laneCreeps + 1] = MakeUnit(cs)
	end
	for _, ns in ipairs(cfg.neutralCreeps or {}) do
		ns.isHero = false; ns.isCreep = true; ns.team = TEAM_NEUTRAL; ns.maxHp = ns.maxHp or 700; ns.atkDmg = ns.atkDmg or 35
		if ns.name == nil then ns.name = "npc_dota_neutral_generic" end
		WORLD.neutralCreeps[#WORLD.neutralCreeps + 1] = MakeUnit(ns)
	end

	WORLD.activeBot = allies[cfg.activeBotIdx or 1]

	-- Wire J.GetPosition / J.GetEstimatedNetWorth to honor mock fields deterministically
	local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
	J.GetPosition = function(u) return (u and u._pos) or 3 end
	J.IsCore = function(u) return ((u and u._pos) or 3) <= 3 end
	J.GetEstimatedNetWorth = function(u)
		if u ~= nil and u._nw ~= nil then return u._nw end
		return 5000
	end
	J.Role['availableCampTable'] = cfg.camps or {
		{ idx = 1, type = "medium", cattr = { type = "medium", speed = "fast", location = Vector(-1800, -4200, 128) } },
		{ idx = 2, type = "large",  cattr = { type = "large",  speed = "fast", location = Vector( 1200, -4600, 128) } },
		{ idx = 3, type = "large",  cattr = { type = "large",  speed = "fast", location = Vector(-4200,  -400, 128) } },
		{ idx = 4, type = "large",  cattr = { type = "large",  speed = "fast", location = Vector( 1064,  2580, 128) } },
		{ idx = 5, type = "large",  cattr = { type = "large",  speed = "fast", location = Vector( 3392, -1408, 128) } },
		{ idx = 6, type = "large",  cattr = { type = "large",  speed = "fast", location = Vector(-4824,  3914, 128) } },
	}
	J.Role['lastCampRefreshMin'] = math.floor(WORLD.time / 60)

	local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
	-- Seed enemy NW directly into tracker (since bot VM hides enemy inventory in fog until seen!)
	local stFinal = Strategy.UpdateTracker()
	if stFinal then
		for _, e in ipairs(enemies) do
			if stFinal.enemies and stFinal.enemies[e._id] then
				stFinal.enemies[e._id].nw = e._nw
				stFinal.enemies[e._id].lastSeenNW = e._nw
				stFinal.enemies[e._id].level = e._level
				stFinal.enemies[e._id].hp = e._hp / math.max(1, e._maxHp)
				stFinal.enemies[e._id].hasAegis = e:FindItemSlot("item_aegis") >= 0
				stFinal.enemies[e._id].hasBKB = e:FindItemSlot("item_black_king_bar") >= 0
				if e._alive then
					stFinal.enemies[e._id].lastLoc = e._lastSeenLoc or e._loc
					stFinal.enemies[e._id].lastSeenAgo = e._lastSeenAgo or 0.0
				end
			end
		end
		local sumA, sumE = 0, 0
		for _, a in pairs(stFinal.allies) do sumA = sumA + (a.nw or 0) end
		for _, e in pairs(stFinal.enemies) do sumE = sumE + (e.nw or 0) end
		stFinal.totalAllyNW = sumA
		stFinal.totalEnemyNW = sumE
	end

	return {
		J = J,
		Strategy = Strategy,
		State = stFinal,
		allies = allies,
		enemies = enemies,
		bot = WORLD.activeBot,
		MAP = MAP,
		MakeUnit = MakeUnit,
		spawnRoshan = function(hpPct)
			local pit = J.GetCurrentRoshanLocation()
			local u = MakeUnit({
				name = "npc_dota_roshan", team = TEAM_NEUTRAL, isHero = false, isCreep = true,
				loc = pit, maxHp = 9500, hpPct = hpPct or 1.0, armor = 28, atkDmg = 110,
			})
			WORLD.neutralCreeps[#WORLD.neutralCreeps + 1] = u
			return u
		end,
		spawnEnemyWard = function(loc)
			local wUnit = MakeUnit({
				team = enTeam, loc = loc, name = "npc_dota_observer_wards",
				isHero = false, isCreep = false, isBuilding = false, maxHp = 200, hpPct = 1.0,
			})
			WORLD.wards[#WORLD.wards + 1] = wUnit
			return wUnit
		end,
		glyphTower = function(team, towerSlot)
			local tw = WORLD.towers[team] and WORLD.towers[team][towerSlot]
			if tw ~= nil then
				tw._modifiers["modifier_fountain_glyph"] = 5.0
			end
			return tw
		end,
		setUnitReflect = function(u, on)
			if u ~= nil then u._modifiers["modifier_item_blade_mail_reflect"] = on and 4.5 or nil end
		end,
		setUnitMagicImmune = function(u, on)
			if u ~= nil then u._magicImmune = (on == true) end
		end,
		startEnemyLineUltWindup = function(u, facingDeg)
			if u == nil then return end
			u._castingAbility = true
			u._facing = facingDeg or 0
			u._activeAbility = {
				GetName = function() return "jakiro_macropyre" end,
				IsNull = function() return false end,
				GetCooldownTimeRemaining = function() return 0 end,
			}
			if Strategy.ResetHazardsForTest then Strategy.ResetHazardsForTest() end
		end,
		startEnemyChanneledCircleUlt = function(u, wardLoc, isInvuln)
			if u == nil then return end
			u._channeling = true
			u._castingAbility = true
			if isInvuln then
				u._invulnerable = true
				u._modifiers["modifier_witch_doctor_voodoo_switcheroo"] = 3.0
			else
				u._activeAbility = {
					GetName = function() return "witch_doctor_death_ward" end,
					IsNull = function() return false end,
					GetCooldownTimeRemaining = function() return 0 end,
				}
			end
			if wardLoc ~= nil then
				local wUnit = MakeUnit({
					team = enTeam, loc = wardLoc, name = "npc_dota_witch_doctor_death_ward",
					isHero = false, isCreep = false, isBuilding = false, maxHp = 1000, hpPct = 1.0,
				})
				WORLD.wards[#WORLD.wards + 1] = wUnit
			end
			if Strategy.ResetHazardsForTest then Strategy.ResetHazardsForTest() end
		end,
		evalPreLandingTpCancel = function(bot, tpLoc, remTime)
			local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
			local TpScroll = require(GetScriptDirectory() .. '/FunLib/item_usage/tp_scroll')
			bot._channeling = true
			bot._modifiers["modifier_teleporting"] = remTime or 0.9
			bot._actions = {}
			WORLD.incomingTPs = WORLD.incomingTPs or {}
			WORLD.incomingTPs[#WORLD.incomingTPs + 1] = {
				playerid = bot:GetPlayerID(),
				location = tpLoc,
				time_remaining = remTime or 0.9,
			}
			local tpState = {
				bot = bot, botName = bot:GetUnitName(), team = bot:GetTeam(),
				botLocation = bot:GetLocation(),
				nMode = bot:GetActiveMode(), nModeDesire = bot:GetActiveModeDesire(),
				hNearbyEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE),
			}
			local X = { ConsiderItemDesire = {} }
			TpScroll.Register(X, tpState, { J = J, Strategy = Strategy, Utils = J.Utils })
			return X.ConsiderCancelDangerousTP(bot)
		end,
		evalDefendTp = function(bot)
			local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
			local TpScroll = require(GetScriptDirectory() .. '/FunLib/item_usage/tp_scroll')
			local tpState = {
				bot = bot, botName = bot:GetUnitName(), team = bot:GetTeam(),
				botLocation = bot:GetLocation(),
				nMode = bot:GetActiveMode(), nModeDesire = bot:GetActiveModeDesire(),
				hNearbyEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE),
			}
			local X = {
				ConsiderItemDesire = {},
				IsInvFull = function() return false end,
				GetNumStashItem = function() return 0 end,
				IsThereRecipeInStash = function() return false end,
				GetNumEnemyNearby = function(u) return u and #J.GetEnemiesNearLoc(u:GetLocation(), 1600) or 0 end,
			}
			TpScroll.Register(X, tpState, { J = J, Strategy = Strategy, Utils = J.Utils })
			local tpItem = bot:GetItemInSlot(15)
			if tpItem == nil then
				tpItem = {
					_name = "item_tpscroll",
					GetName = function() return "item_tpscroll" end,
					IsNull = function() return false end,
					IsFullyCastable = function() return true end,
					GetCooldownTimeRemaining = function() return 0 end,
				}
			end
			return X.ConsiderItemDesire["item_tpscroll"](tpItem)
		end,
		setActiveBot = function(h) WORLD.activeBot = h end,
		advanceTime = function(dt)
			WORLD.time = WORLD.time + dt
			local st = Strategy.UpdateTracker()
			if st then
				for _, e in ipairs(enemies) do
					if st.enemies and st.enemies[e._id] then
						st.enemies[e._id].nw = e._nw
						st.enemies[e._id].lastSeenNW = e._nw
					end
				end
			end
		end,
		loadMode = function(relPath)
			GetDesire, Think, OnStart, OnEnd = nil, nil, nil, nil
			dofile(GetScriptDirectory() .. '/' .. relPath)
			return { GetDesire = GetDesire, Think = Think, OnStart = OnStart, OnEnd = OnEnd }
		end,
	}
end

-- 10. Assertion & Test Registration API (supports conflict_group tags!)
function AssertTrue(cond, msg)
	if not cond then error(msg or "expected true, got false", 2) end
end
function AssertFalse(cond, msg)
	if cond then error(msg or "expected false, got true", 2) end
end
function AssertEq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "mismatch", tostring(expected), tostring(actual)), 2)
	end
end
function AssertGe(actual, minVal, label)
	if not (type(actual) == "number" and actual >= minVal) then
		error(string.format("%s: expected >= %s, got %s", label or "value", tostring(minVal), tostring(actual)), 2)
	end
end
function AssertLe(actual, maxVal, label)
	if not (type(actual) == "number" and actual <= maxVal) then
		error(string.format("%s: expected <= %s, got %s", label or "value", tostring(maxVal), tostring(actual)), 2)
	end
end
function AssertGt(actual, minVal, label)
	if not (type(actual) == "number" and actual > minVal) then
		error(string.format("%s: expected > %s, got %s", label or "value", tostring(minVal), tostring(actual)), 2)
	end
end
function AssertLt(actual, maxVal, label)
	if not (type(actual) == "number" and actual < maxVal) then
		error(string.format("%s: expected < %s, got %s", label or "value", tostring(maxVal), tostring(actual)), 2)
	end
end

function Test(meta, fn)
	local ok, err = pcall(fn)
	__TEST_RESULTS__[#__TEST_RESULTS__ + 1] = {
		suite = __CURRENT_SUITE__,
		id = meta.id,
		name = meta.name,
		source = meta.source or "",
		conflict = meta.conflict or nil,
		ok = ok,
		error = ok and nil or tostring(err),
	}
end
