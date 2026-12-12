-- Deterministic harness for dota2bot laning/rune desire arbitration.
-- Loads the REAL bots/mode_laning_generic.lua and bots/mode_rune_generic.lua with a
-- stubbed engine + mocked J/Strategy/Lotus, then asserts user-visible behaviour:
--   1. a nearby bounty rune must outbid lane farming for a core
--   2. a healthy laner must not walk 900u back just because creeps hit them
--   3. a laner with creep advantage must harass an enemy hero in range
--   4. a support must be able to claim a bounty even when a core is nominally closer
--   5. (guard) the only hero holding a lane must not chase a distant bounty
--   6. (guard) a sidelaner must not steal Mid's river power rune during laning
--
-- It needs a standalone Lua 5.3+ interpreter; no game, engine, or repo deps:
--   npx --yes --package=fengari-node-cli fengari tools/qa/laning_rune_harness.lua
-- or with any lua5.3/lua5.4 on PATH:
--   lua tools/qa/laning_rune_harness.lua
-- Exit code 0 = all checks pass. Set D2BOT_REPO=<repo root> if auto-detection fails.

-- Locate the repo root from this script's path (tools/qa/ -> ../..).
local function findRepoRoot()
  local here = (arg and arg[0]) or ""
  here = here:gsub("\\", "/")
  local dir = here:match("^(.*)/[^/]*$") or "."
  local candidates = { dir .. "/../..", dir .. "/..", "." }
  local envRepo = os.getenv("D2BOT_REPO")
  if envRepo ~= nil and envRepo ~= "" then
    table.insert(candidates, 1, envRepo)
  end
  for _, candidate in ipairs(candidates) do
    if candidate ~= "" then
      -- loadfile works under both stock Lua and fengari-node-cli (io.open may be absent there)
      local probe = loadfile(candidate .. "/bots/mode_rune_generic.lua")
      if probe ~= nil then
        return (candidate:gsub("/$", ""))
      end
    end
  end
  error("cannot locate repo root; set D2BOT_REPO to the repository path")
end

local REPO = findRepoRoot()

------------------------------------------------------------------ constants
BOT_MODE_DESIRE_NONE = 0.0
BOT_MODE_DESIRE_VERYLOW = 0.1
BOT_MODE_DESIRE_LOW = 0.25
BOT_MODE_DESIRE_MODERATE = 0.5
BOT_MODE_DESIRE_HIGH = 0.7
BOT_MODE_DESIRE_VERYHIGH = 0.9
BOT_MODE_DESIRE_ABSOLUTE = 1.0

BOT_ACTION_DESIRE_NONE = 0.0
BOT_ACTION_DESIRE_LOW = 0.25
BOT_ACTION_DESIRE_MODERATE = 0.5
BOT_ACTION_DESIRE_HIGH = 0.7

BOT_MODE_NONE = 0
BOT_MODE_LANING = 1
BOT_MODE_ATTACK = 2
BOT_MODE_ROAM = 3

LANE_TOP = 1
LANE_MID = 2
LANE_BOT = 3

TEAM_RADIANT = 2
TEAM_DIRE = 3
TEAM_NEUTRAL = 4

GAMEMODE_MO = 1
GAMEMODE_1V1MID = 2
GAMEMODE_CM = 3
GAMEMODE_REVERSE_CM = 4
GAMEMODE_ALL_PICK = 22

RUNE_INVALID = -1
RUNE_POWERUP_1 = 0
RUNE_POWERUP_2 = 1
RUNE_BOUNTY_1 = 2
RUNE_BOUNTY_2 = 3
RUNE_BOUNTY_3 = 4
RUNE_BOUNTY_4 = 5
RUNE_BOUNTY = 5
RUNE_POWERUP = 1
RUNE_WATER = 8
-- Rune TYPE constants returned by GetRuneType (separate enum from the spawn-slot ids above)
RUNE_DOUBLEDAMAGE = 0
RUNE_HASTE = 1
RUNE_ILLUSION = 2
RUNE_INVISIBILITY = 3
RUNE_REGENERATION = 4
RUNE_ARCANE = 6
RUNE_SHIELD = 7

RUNE_STATUS_UNKNOWN = 0
RUNE_STATUS_AVAILABLE = 1
RUNE_STATUS_MISSING = 2

BOT_ACTION_TYPE_PICK_UP_RUNE = 13

ITEM_SLOT_TYPE_MAIN = 0
ITEM_SLOT_TYPE_BACKPACK = 2

DAMAGE_TYPE_PHYSICAL = 1
DAMAGE_TYPE_MAGICAL = 2
DAMAGE_TYPE_ALL = 4
ATTRIBUTE_INTELLECT = 1

UNIT_LIST_ALLIED_HEROES = 1
UNIT_LIST_ENEMY_HEROES = 2
UNIT_LIST_ALL = 3
UNIT_LIST_NEUTRAL_CREEPS = 4
UNIT_LIST_ENEMY_WARDS = 10

-- Tower slots used as keys by aba_ward_utility's ward-spot tables.
TOWER_TOP_1 = 1
TOWER_TOP_2 = 2
TOWER_TOP_3 = 3
TOWER_MID_1 = 4
TOWER_MID_2 = 5
TOWER_MID_3 = 6
TOWER_BOT_1 = 7
TOWER_BOT_2 = 8
TOWER_BOT_3 = 9
TOWER_BASE_1 = 10
TOWER_BASE_2 = 11

------------------------------------------------------------------ vector
local VMT = {}
VMT.__index = VMT
local function Vector(x, y, z) return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VMT) end
function VMT.__add(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
function VMT.__sub(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
function VMT.__eq(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end

local function dist(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return math.sqrt(dx * dx + dy * dy)
end

------------------------------------------------------------------ state
local STATE = {}

local function resetState(o)
  STATE.time = o.time or 0
  STATE.botHP = o.hp or 1.0
  STATE.botMP = o.mp or 1.0
  STATE.pos = o.pos or 1
  STATE.lane = o.lane or LANE_BOT
  STATE.laning = (o.laning ~= false)
  STATE.team = o.team or TEAM_RADIANT
  STATE.soleLaner = o.soleLaner or false
  STATE.midNeedsHelp = o.midNeedsHelp or false
  STATE.lanePushed = (o.lanePushed ~= false)
  STATE.joiningPush = o.joiningPush or false
  STATE.tormentorLock = o.tormentorLock or "none"
  STATE.roshanCommitted = o.roshanCommitted or false
  STATE.damagedByHero = o.damagedByHero or false
  STATE.damagedByCreep = o.damagedByCreep or false
  STATE.botLoc = o.botLoc or Vector(0, 0, 0)
  STATE.enemyCreeps = o.enemyCreeps or {}
  STATE.allyCreeps = o.allyCreeps or {}
  STATE.closeEnemyCreeps = o.closeEnemyCreeps or STATE.enemyCreeps
  STATE.nearbyEnemies = o.nearbyEnemies or {}
  STATE.nearbyAllies = o.nearbyAllies or {}
  STATE.teamMembers = o.teamMembers or {}
  STATE.runeSpots = o.runeSpots or {}
  STATE.runeStatus = o.runeStatus or {}
  STATE.runeTypes = o.runeTypes or {}
  STATE.actions = {}
  STATE.level = o.level or 6
  STATE.networth = o.networth or 5000
  STATE.stronger = (o.stronger ~= false)
  STATE.coreNearby = o.coreNearby or false
  STATE.units = o.units or {}
  STATE.hasBottle = o.hasBottle or false
  STATE.actionType = o.actionType or 0
  STATE.camps = o.camps or {}
  STATE.teamPlayers = o.teamPlayers or {}
  STATE.enemyPlayers = o.enemyPlayers or {}
  STATE.abilities = o.abilities or {}
  STATE.fight = o.fight or nil
  if STATE.bot ~= nil then
    STATE.bot.hpFrac = STATE.botHP
    STATE.bot._runePickSlot = nil
    STATE.bot._runePickSince = nil
    STATE.bot._runePickupSince = nil
  end
end

------------------------------------------------------------------ units
local UNIT_MT = {
  __index = function(t, k)
    -- Dota bot API methods are PascalCase; data fields (bot.rune, bot._flags, ...) are not.
    if type(k) == "string" and string.match(k, "^[A-Z]") then
      return function() return nil end
    end
    return nil
  end,
}

local function newUnit(o)
  local u = {
    loc = o.loc or Vector(0, 0, 0),
    hero = o.hero or false,
    team = o.team or TEAM_DIRE,
    name = o.name or "npc_dota_creep_lane",
    hp = o.hp or 500,
    maxhp = o.maxhp or 500,
    hpFrac = o.hpFrac or 1.0,
    pos = o.pos or 1,
    bot = (o.bot ~= false),
    level = o.level or 6,
    atkRange = o.atkRange or 500,
    atkDamage = o.atkDamage or 50,
  }
  u.GetLocation = function(self) return self.loc end
  u.GetUnitName = function(self) return self.name end
  u.IsHero = function(self) return self.hero end
  u.IsRealHero = function(self) return self.hero end
  u.IsAlive = function(self) return true end
  u.IsNull = function(self) return false end
  u.IsIllusion = function(self) return false end
  u.IsClone = function(self) return false end
  u.IsCreepHero = function(self) return false end
  u.IsTempestDouble = function(self) return false end
  u.IsBot = function(self) return self.bot end
  u.GetTeam = function(self) return self.team end
  u.GetPlayerID = function(self) return self.pid end
  u.GetHealth = function(self) return self.hp end
  u.GetMaxHealth = function(self) return self.maxhp end
  u.GetLevel = function(self) return self.level end
  u.GetAttackRange = function(self) return self.atkRange end
  u.GetAttackDamage = function(self) return self.atkDamage end
  u.GetAttackSpeed = function(self) return 100 end
  u.GetBoundingRadius = function(self) return 24 end
  u.GetOffensivePower = function(self) return 100 end
  u.GetRawOffensivePower = function(self) return 100 end
  u.GetNetWorth = function(self) return 5000 end
  u.GetPosition = function(self) return self.pos end
  u.GetAssignedLane = function(self) return self.lane or LANE_BOT end
  u.GetPrimaryAttribute = function(self) return ATTRIBUTE_INTELLECT end
  u.IsFacingLocation = function(self) return false end
  u.GetMostRecentPing = function(self) return nil end
  u.CanBeSeen = function(self) return true end
  u.GetNearbyHeroes = function(self) return {} end
  u.GetNearbyLaneCreeps = function(self) return {} end
  u.GetNearbyCreeps = function(self) return {} end
  u.GetNearbyNeutralCreeps = function(self) return {} end
  u.GetNearbyTowers = function(self) return {} end
  u.GetNearbyBarracks = function(self) return {} end
  u.GetNearbyTrees = function(self) return {} end
  u.GetItemInSlot = function(self) return nil end
  u.FindItemSlot = function(self) return -1 end
  u.GetItemSlotType = function(self) return ITEM_SLOT_TYPE_MAIN end
  u.HasModifier = function(self) return false end
  u.NumModifiers = function(self) return 0 end
  u.WasRecentlyDamagedByAnyHero = function(self) return STATE.damagedByHero end
  u.WasRecentlyDamagedByCreep = function(self) return STATE.damagedByCreep end
  u.WasRecentlyDamagedByTower = function(self) return false end
  u.IsInvulnerable = function(self) return false end
  u.IsCastingAbility = function(self) return false end
  u.IsUsingAbility = function(self) return false end
  u.IsChanneling = function(self) return false end
  u.IsStunned = function(self) return false end
  u.IsNightmared = function(self) return false end
  u.IsDisarmed = function(self) return false end
  u.IsSilenced = function(self) return false end
  u.IsRooted = function(self) return false end
  u.IsHexed = function(self) return false end
  u.IsAttackImmune = function(self) return false end
  u.GetActiveMode = function(self) return BOT_MODE_LANING end
  u.GetActiveModeDesire = function(self) return 0.5 end
  u.GetCurrentActionType = function(self) return STATE.actionType or 0 end
  u.GetAttackTarget = function(self) return nil end
  u.GetTarget = function(self) return nil end
  u.DistanceFromFountain = function(self) return 3000 end
  u.OriginalGetHealth = function(self) return self.hp end
  u.OriginalGetMaxHealth = function(self) return self.maxhp end
  u.GetMana = function(self) return 500 end
  u.GetMP = function(self) return 1.0 end
  u.GetHP = function(self) return self.hpFrac end
  u.NumQueuedActions = function(self) return 0 end
  u.Action_AttackUnit = function(self, t, b) table.insert(STATE.actions, { kind = "AttackUnit", target = t }) end
  u.Action_MoveToLocation = function(self, l) table.insert(STATE.actions, { kind = "MoveToLocation", loc = l }) end
  u.Action_MoveToUnit = function(self, t) table.insert(STATE.actions, { kind = "MoveToUnit", target = t }) end
  u.Action_PickUpRune = function(self, r) table.insert(STATE.actions, { kind = "PickUpRune", rune = r }) end
  u.Action_MoveDirectly = function(self, l) table.insert(STATE.actions, { kind = "MoveDirectly", loc = l }) end
  u.Action_ClearActions = function(self) table.insert(STATE.actions, { kind = "ClearActions" }) end
  u.Action_UseAbilityOnTree = function(self, i, t) table.insert(STATE.actions, { kind = "UseAbilityOnTree", item = i, target = t }) end
  u.Action_UseAbility = function(self, a) table.insert(STATE.actions, { kind = "UseAbility", ability = a }) end
  u.SetTarget = function(self, t) self.target = t end
  for k, v in pairs(o.methods or {}) do u[k] = v end
  return setmetatable(u, UNIT_MT)
end

------------------------------------------------------------------ engine stubs
local function registerGlobals()
  _G.Vector = Vector
  RandomVector = function(n) return Vector(0, 0, 0) end
  RandomFloat = function(a, b) return a end
  GetBot = function() return STATE.bot end
  DotaTime = function() return STATE.time end
  GameTime = function() return STATE.time end
  GetGameMode = function() return GAMEMODE_ALL_PICK end
  GetGameState = function() return 5 end
  GetTeam = function() return STATE.team end
  GetOpposingTeam = function() return STATE.team == TEAM_RADIANT and TEAM_DIRE or TEAM_RADIANT end
  GetTeamPlayers = function(t)
    if t == STATE.team then return STATE.teamPlayers end
    return STATE.enemyPlayers
  end
  GetTeamMember = function(i) return STATE.teamMembers[i] end
  GetScriptDirectory = function() return REPO .. "/bots" end
  -- Undefined rune spots default far away (never on top of the test bot).
  GetRuneSpawnLocation = function(r) return STATE.runeSpots[r] or Vector(9000 + (r or 0) * 300, 9000, 0) end
  GetRuneStatus = function(r) return STATE.runeStatus[r] or RUNE_STATUS_MISSING end
  GetRuneType = function(r) return STATE.runeTypes[r] or RUNE_BOUNTY end
  GetUnitToLocationDistance = function(u, loc)
    if u == nil or loc == nil then return 9999 end
    local ul = (u.GetLocation and u:GetLocation()) or u.loc
    return dist(ul, loc)
  end
  GetUnitToUnitDistance = function(a, b)
    if a == nil or b == nil then return 9999 end
    local al = (a.GetLocation and a:GetLocation()) or a.loc
    local bl = (b.GetLocation and b:GetLocation()) or b.loc
    return dist(al, bl)
  end
  GetLaneFrontLocation = function(team, lane, off)
    return Vector(STATE.botLoc.x + (off or 0), STATE.botLoc.y, STATE.botLoc.z)
  end
  GetLaneFrontAmount = function() return 0 end
  GetAncient = function(team) return newUnit({ loc = Vector(0, 0, 0) }) end
  GetNeutralSpawners = function() return STATE.camps end
  GetTower = function(team, slot) return nil end
  GetUnitList = function(list) return STATE.units[list] or {} end
  GetTreeLocation = function(t) return Vector(0, 0, 0) end
  IsLocationVisible = function(l) return true end
  IsLocationPassable = function(l) return true end
  GetItemCost = function(n) return 0 end
  Clamp = function(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
  end
  RemapValClamped = function(v, inMin, inMax, outMin, outMax)
    if inMin == inMax then return outMin end
    local f = (v - inMin) / (inMax - inMin)
    if f < 0 then f = 0 end
    if f > 1 then f = 1 end
    return outMin + (outMax - outMin) * f
  end
  Max = function(a, b) if a > b then return a end return b end
  Min = function(a, b) if a < b then return a end return b end
  GetHeroKills = function(pid) return 0 end
  GetHeroAssists = function(pid) return 0 end
end

------------------------------------------------------------------ mocks
local function makeJ()
  local J = {}
  J.Utils = {
    GameStates = {},
    GetLastSeenEnemyIdsNearLocation = function() return {} end,
    IsTeamPushingSecondTierOrHighGround = function() return false end,
    CountEnemyHeroesNear = function() return 0 end,
    CountEnemyHeroesOnHighGround = function() return 0 end,
    NumHumanBotPlayersInTeam = function() return 0, 0 end,
    GetCachedVars = function() return nil end,
    SetCachedVars = function() end,
    IsBotThinkingMeaningfulAction = function() return false end,
  }
  J.GetHP = function(u) return u ~= nil and u.hpFrac or 1.0 end
  J.GetMP = function(u) return 1.0 end
  J.GetPosition = function(u)
    if u == nil then return 1 end
    if u == STATE.bot then return STATE.pos end
    if u.GetPosition then return u:GetPosition() end
    return u.pos or 1
  end
  J.IsInLaningPhase = function() return STATE.laning end
  J.IsModeTurbo = function() return false end
  J.IsLateGame = function() return STATE.time >= 30 * 60 end
  J.IsEarlyGame = function() return STATE.time < 10 * 60 end
  J.IsCore = function(u) return (u == STATE.bot and STATE.pos <= 3) end
  J.IsThereCoreNearby = function() return STATE.coreNearby end
  J.IsThereNonSelfCoreNearby = function() return STATE.coreNearby end
  J.GetCoresAverageNetworth = function() return STATE.networth end
  J.GetEnemiesAroundAncient = function() return 0 end
  J.WeAreStronger = function() return STATE.stronger end
  J.IsValid = function(u) return u ~= nil end
  J.IsValidHero = function(u) return u ~= nil and u:IsHero() end
  J.IsValidBuilding = function(u) return u ~= nil end
  J.CanBeAttacked = function(u) return u ~= nil end
  J.IsSuspiciousIllusion = function(u) return false end
  J.IsMeepoClone = function() return false end
  J.IsRealInvisible = function() return false end
  J.IsAttacking = function() return false end
  J.IsRetreating = function() return false end
  J.CanCastAbility = function(ability) return ability ~= nil and ability.ready == true end
  J.GetAttackProDelayTime = function() return 0.2 end
  J.WillKillTarget = function(u, dmg) return u ~= nil and u.hp <= dmg end
  J.CanKillTarget = function(u, dmg) return u ~= nil and u.hp <= dmg end
  J.GetHeroesTargetingUnit = function(list, u) return STATE.heroesTargeting or {} end
  J.GetNearbyHeroes = function(b, r, enemy, mode)
    if enemy then return STATE.nearbyEnemies end
    return STATE.nearbyAllies
  end
  J.FindItemSlotNotInNonbackpack = function() return -1 end
  J.IsPosxHuman = function() return false end
  J.CanNotUseAction = function() return false end
  J.CanNotUseActionExceptQueue = function() return false end
  J.IsInRange = function(a, b, r) return a ~= nil and b ~= nil and GetUnitToUnitDistance(a, b) <= r end
  J.GetDistance = function(a, b) return dist(a, b) end
  J.GetLocationToLocationDistance = function(a, b) return dist(a, b) end
  J.GetEnemiesNearLoc = function(loc, r) return STATE.nearbyEnemies end
  J.GetAlliesNearLoc = function(loc, r) return STATE.nearbyAllies end
  J.GetDistanceFromEnemyFountain = function() return 9000 end
  J.GetTeamFightLocation = function() return nil end
  J.Site = {
    IsLocationHaveTrueSight = function(loc) return STATE.trueSight ~= false end,
  }
  return J
end

local function makeStrategy()
  return {
    GetTormentorLockLevel = function() return STATE.tormentorLock end,
    IsRoshanCommitted = function() return STATE.roshanCommitted end,
    ShouldJoinPushCampaign = function() return STATE.joiningPush end,
    IsOnlyAllyHoldingLane = function() return STATE.soleLaner end,
    DoesMidNeedRuneHelp = function() return STATE.midNeedsHelp end,
    IsLanePushedToEnemyTower = function() return STATE.lanePushed end,
    CanTankTowerDamage = function() return false end,
    HasAlliedMeleeCreepTankingTower = function() return true end,
    EvaluateAreaFight = function() return { enemyCount = 0, ratio = 2.0 } end,
    EvaluateLocalFight = function()
      return STATE.fight or { allyPower = 1200, enemyPower = 800, ratio = 1.3, allyCount = 3, enemyCount = 2, winnable = true, suicide = false }
    end,
    IsAssignedDefender = function() return false end,
  }
end

local function makeLotus()
  return {
    GetDesire = function() return 0, "mock" end,
    HasActiveTarget = function() return false end,
    OnStart = function() end,
    OnEnd = function() end,
    Think = function() return false end,
  }
end

local MOCKS = {
  ["/FunLib/jmz_func"] = makeJ(),
  ["/FunLib/aba_strategy"] = makeStrategy(),
  ["/FunLib/aba_lotus"] = makeLotus(),
  ["/Customize/general"] = { ThinkLess = 1, Enable = false },
  ["/FunLib/version"] = { number = "test" },
  ["/FunLib/localization"] = {
    Get = function(key)
      if key == "welcome_msgs" then return {} end
      return nil
    end,
  },
}

local function mockRequire(path)
  for suffix, mod in pairs(MOCKS) do
    if string.sub(path, -#suffix) == suffix then return mod end
  end
  local function loadRealWardUtility()
    local env = setmetatable({ require = mockRequire }, { __index = _G })
    local chunk, err = loadfile(REPO .. "/bots/FunLib/aba_ward_utility.lua", "t", env)
    assert(chunk, err)
    return chunk()
  end
  if string.sub(path, -#"/FunLib/aba_camps") == "/FunLib/aba_camps" then
    local env = setmetatable({ require = mockRequire }, { __index = _G })
    local chunk, err = loadfile(REPO .. "/bots/FunLib/aba_camps.lua", "t", env)
    assert(chunk, err)
    return chunk()
  end
  if string.sub(path, -#"/FunLib/aba_ward_utility") == "/FunLib/aba_ward_utility" then
    return loadRealWardUtility()
  end
  error("unmocked require: " .. tostring(path))
end

local function loadModule(file)
  local env = setmetatable({ require = mockRequire }, { __index = _G })
  local chunk, err = loadfile(file, "t", env)
  assert(chunk, err)
  local mod = chunk()
  -- Mode files export globals (GetDesire/Think); library files return a table - expose both.
  if type(mod) == "table" then
    for key, value in pairs(mod) do env[key] = value end
  end
  return env
end

------------------------------------------------------------------ helpers
local function newAbility(ready)
  local a = { ready = (ready ~= false), level = 1 }
  a.IsPassive = function() return false end
  a.IsHidden = function() return false end
  a.IsNull = function() return false end
  a.GetLevel = function(self) return self.level end
  a.GetName = function() return "mock_ability" end
  return a
end

local function newCreep(o)
  local u = newUnit(o)
  u.GetUnitName = function() return o.name or "npc_dota_creep_badguys_melee" end
  u.GetHealth = function() return u.hp end
  u.IsHero = function() return false end
  u.GetAttackRange = function() return 100 end
  u.GetTeam = function() return o.enemy and TEAM_DIRE or TEAM_RADIANT end
  return u
end

local function newHero(o)
  local u = newUnit(o)
  u.hero = true
  u.GetUnitName = function() return "npc_dota_hero_lina" end
  u.IsHero = function() return true end
  u.GetTeam = function() return TEAM_DIRE end
  u.GetAttackRange = function() return 600 end
  u.GetHealth = function() return 700 end
  u.GetMaxHealth = function() return 1000 end
  u.hpFrac = 0.7
  return u
end

local function botWithState()
  local b = newUnit({ hero = true, team = TEAM_RADIANT, pos = 1 })
  b.GetUnitName = function(self) return "npc_dota_hero_lina" end
  b.IsHero = function() return true end
  b.GetLevel = function() return STATE.level end
  b.GetAttackRange = function() return 500 end
  b.GetAttackDamage = function() return 50 end
  b.GetNearbyLaneCreeps = function(self, r, enemy)
    if enemy then
      if r <= 600 then return STATE.closeEnemyCreeps end
      return STATE.enemyCreeps
    end
    return STATE.allyCreeps
  end
  b.GetNearbyCreeps = function(self, r, enemy) return STATE.enemyCreeps end
  b.GetNearbyHeroes = function(self, r, enemy, mode)
    if enemy then return STATE.nearbyEnemies end
    return STATE.nearbyAllies
  end
  b.GetNearbyTowers = function() return {} end
  b.GetNearbyTrees = function() return {} end
  b.GetNearbyNeutralCreeps = function() return {} end
  b.GetNearbyBarracks = function() return {} end
  b.FindItemSlot = function() return STATE.hasBottle and 0 or -1 end
  b.GetAbilityInSlot = function(self, index) return STATE.abilities[(index or 0) + 1] end
  b.GetAssignedLane = function() return STATE.lane end
  b.GetLocation = function() return STATE.botLoc end
  b.GetHP = function() return STATE.botHP end
  b.hpFrac = 1.0
  b.GetNetWorth = function() return STATE.networth end
  b.GetHealth = function() return 1000 * STATE.botHP end
  b.GetMaxHealth = function() return 1000 end
  b.OriginalGetHealth = function() return 1000 * STATE.botHP end
  b.OriginalGetMaxHealth = function() return 1000 end
  b.GetPlayerID = function() return 0 end
  return b
end

------------------------------------------------------------------ boot
registerGlobals()
STATE.bot = botWithState()
local laneEnv = loadModule(REPO .. "/bots/mode_laning_generic.lua")
local runeEnv = loadModule(REPO .. "/bots/mode_rune_generic.lua")
local attackEnv = loadModule(REPO .. "/bots/mode_attack_generic.lua")
local campsEnv = loadModule(REPO .. "/bots/FunLib/aba_camps.lua")
local wardEnv = loadModule(REPO .. "/bots/FunLib/aba_ward_utility.lua")
local wardModeEnv = loadModule(REPO .. "/bots/mode_ward_generic.lua")
local strategyEnv = loadModule(REPO .. "/bots/FunLib/aba_strategy.lua")

local failures = 0
local function check(name, cond, detail)
  if cond then
    print(string.format("PASS  %s", name))
  else
    failures = failures + 1
    print(string.format("FAIL  %s  (%s)", name, tostring(detail)))
  end
end

local function actionsSince(n)
  local out = {}
  for i = n + 1, #STATE.actions do out[#out + 1] = STATE.actions[i] end
  return out
end

local function hasPickUpRune(acts, expectedSlot)
  for _, a in ipairs(acts) do
    if a.kind == "PickUpRune" and (expectedSlot == nil or a.rune == expectedSlot) then
      return true
    end
  end
  return false
end

local function formatActions(acts)
  if #acts == 0 then return "no action" end
  local parts = {}
  for _, a in ipairs(acts) do
    if a.kind == "PickUpRune" then
      parts[#parts + 1] = string.format("PickUpRune(%s)", tostring(a.rune))
    else
      parts[#parts + 1] = tostring(a.kind)
    end
  end
  return table.concat(parts, ", ")
end

------------------------------------------------------------------ scenarios
-- Scenario 1: core with a last-hit available ignores a bounty rune 800u away.
resetState({
  time = 210, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = { [RUNE_BOUNTY_2] = Vector(800, 0, 0), [RUNE_BOUNTY_1] = Vector(-2600, 0, 0), [RUNE_POWERUP_1] = Vector(-1800, -1200, 0), [RUNE_POWERUP_2] = Vector(1800, 1200, 0) },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
local laneDesire = laneEnv.GetDesire()
local runeDesire = runeEnv.GetDesire()
check("core: bounty rune outbids lane farming", runeDesire > laneDesire,
  string.format("runes=%.3f lane=%.3f", runeDesire, laneDesire))

-- Scenario 2: healthy laner (60% HP) hit by creeps must keep farming, not retreat 900u.
resetState({
  time = 300, pos = 1, lane = LANE_BOT, hp = 0.60, laning = true,
  damagedByCreep = true,
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
  allyCreeps = { newCreep({ hp = 400 }), newCreep({ hp = 400 }), newCreep({ hp = 400 }) },
})
laneEnv.GetDesire()
local n0 = #STATE.actions
laneEnv.Think()
local acts = actionsSince(n0)
local attackedCreep = false
for _, a in ipairs(acts) do
  if a.kind == "AttackUnit" then attackedCreep = true end
end
check("lane: 60% HP + creep aggro keeps farming", attackedCreep, formatActions(acts))

-- Scenario 3: laner with creep advantage must harass an enemy hero in range.
resetState({
  time = 300, pos = 1, lane = LANE_BOT, hp = 0.90, laning = true,
  enemyCreeps = { newCreep({ hp = 500, enemy = true }), newCreep({ hp = 500, enemy = true }) },
  closeEnemyCreeps = { newCreep({ hp = 500, enemy = true }), newCreep({ hp = 500, enemy = true }) },
  allyCreeps = { newCreep({ hp = 400 }), newCreep({ hp = 400 }) },
  nearbyEnemies = { newHero({ loc = Vector(300, 0, 0) }) },
})
laneEnv.GetDesire()
n0 = #STATE.actions
laneEnv.Think()
acts = actionsSince(n0)
local attackedHero = false
for _, a in ipairs(acts) do
  if a.kind == "AttackUnit" and a.target ~= nil and a.target:IsHero() then attackedHero = true end
end
check("lane: harass hero with creep advantage", attackedHero, formatActions(acts))

-- Scenario 4: support can claim a bounty even when a core is nominally closer.
resetState({
  time = 270, pos = 4, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = { [RUNE_BOUNTY_2] = Vector(1100, 0, 0), [RUNE_BOUNTY_1] = Vector(-2600, 0, 0), [RUNE_POWERUP_1] = Vector(-1800, -1200, 0), [RUNE_POWERUP_2] = Vector(1800, 1200, 0) },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
})
local core = newUnit({ hero = true, team = TEAM_RADIANT, pos = 1, loc = Vector(700, 0, 0) })
core.IsHero = function() return true end
core.GetAssignedLane = function() return LANE_MID end
STATE.teamMembers = { STATE.bot, core }
local supLaneDesire = laneEnv.GetDesire()
local supRuneDesire = runeEnv.GetDesire()
check("support: bounty rune outbids lane farming", supRuneDesire > supLaneDesire,
  string.format("runes=%.3f lane=%.3f", supRuneDesire, supLaneDesire))

-- Scenario 5: the only hero holding a lane must NOT abandon it for a distant bounty.
resetState({
  time = 240, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true, soleLaner = true,
  runeSpots = { [RUNE_BOUNTY_2] = Vector(1500, 0, 0), [RUNE_BOUNTY_1] = Vector(-2600, 0, 0), [RUNE_POWERUP_1] = Vector(-1800, -1200, 0), [RUNE_POWERUP_2] = Vector(1800, 1200, 0) },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
})
laneEnv.GetDesire()
local guardRune = runeEnv.GetDesire()
check("guard: sole laner does not chase a 1500u bounty", guardRune <= 0.01,
  string.format("runes=%.3f", guardRune))

-- Scenario 6: a sidelaner must not steal Mid's river power rune during laning.
resetState({
  time = 300, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = { [RUNE_BOUNTY_2] = Vector(-2600, 0, 0), [RUNE_BOUNTY_1] = Vector(-2600, 500, 0), [RUNE_POWERUP_1] = Vector(-1800, -1200, 0), [RUNE_POWERUP_2] = Vector(600, 0, 0) },
  runeStatus = { [RUNE_POWERUP_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_POWERUP_2] = RUNE_POWERUP },
})
laneEnv.GetDesire()
local guardPower = runeEnv.GetDesire()
check("guard: sidelaner respects Mid rune ownership", guardPower <= 0.01,
  string.format("runes=%.3f", guardPower))

-- Scenario 7: a support in a push (attack mode, no valid hero target) must clear the enemy wave
-- instead of standing idle behind it. This is the "push, but supports never hit creeps" report.
resetState({
  time = 20 * 60, pos = 4, lane = LANE_BOT, hp = 0.90, laning = false, joiningPush = true,
  enemyCreeps = { newCreep({ hp = 300, enemy = true }), newCreep({ hp = 120, enemy = true }) },
  closeEnemyCreeps = { newCreep({ hp = 300, enemy = true }), newCreep({ hp = 120, enemy = true }) },
  nearbyEnemies = {},
})
n0 = #STATE.actions
attackEnv.Think()
acts = actionsSince(n0)
local clearedCreep = false
for _, a in ipairs(acts) do
  if a.kind == "AttackUnit" and a.target ~= nil and not a.target:IsHero() then clearedCreep = true end
end
check("push: support clears enemy creeps instead of idling", clearedCreep, formatActions(acts))

-- Scenario 8: a mid without a Bottle must still detour for a river power rune (lane farm is 0.62).
resetState({
  time = 240, pos = 2, lane = LANE_MID, hp = 1.0, laning = true, hasBottle = false,
  runeSpots = { [RUNE_POWERUP_1] = Vector(1200, 0, 0), [RUNE_POWERUP_2] = Vector(3000, 0, 0), [RUNE_BOUNTY_1] = Vector(-2600, 0, 0), [RUNE_BOUNTY_2] = Vector(-2600, 500, 0) },
  runeStatus = { [RUNE_POWERUP_1] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_POWERUP_1] = RUNE_DOUBLEDAMAGE },
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
laneDesire = laneEnv.GetDesire()
runeDesire = runeEnv.GetDesire()
check("mid: river power rune outbids lane farming", runeDesire > laneDesire,
  string.format("runes=%.3f lane=%.3f", runeDesire, laneDesire))

-- Scenario 9: the common mid case with a Bottle.
resetState({
  time = 240, pos = 2, lane = LANE_MID, hp = 1.0, laning = true, hasBottle = true,
  runeSpots = { [RUNE_POWERUP_1] = Vector(1200, 0, 0), [RUNE_POWERUP_2] = Vector(3000, 0, 0), [RUNE_BOUNTY_1] = Vector(-2600, 0, 0), [RUNE_BOUNTY_2] = Vector(-2600, 500, 0) },
  runeStatus = { [RUNE_POWERUP_1] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_POWERUP_1] = RUNE_DOUBLEDAMAGE },
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
laneDesire = laneEnv.GetDesire()
runeDesire = runeEnv.GetDesire()
check("mid: Bottle power rune outbids lane farming", runeDesire > laneDesire,
  string.format("runes=%.3f lane=%.3f", runeDesire, laneDesire))

-- Scenario 10: spells ready + allies nearby + winnable local fight must make the bot START the fight.
-- (Reported bug: bots never initiate, they only counter-attack once jumped.)
resetState({
  time = 20 * 60, pos = 3, lane = LANE_MID, hp = 0.85, laning = false,
  nearbyEnemies = { newHero({ loc = Vector(900, 0, 0) }) },
  nearbyAllies = { newHero({ loc = Vector(200, 0, 0) }), newHero({ loc = Vector(300, 0, 0) }) },
  abilities = { newAbility(true), newAbility(true), newAbility(true), newAbility(true) },
  fight = { allyPower = 1400, enemyPower = 900, ratio = 1.35, allyCount = 3, enemyCount = 2, winnable = true, suicide = false },
})
local initiateDesire = 0
for _ = 1, 12 do initiateDesire = attackEnv.GetDesire() end
check("initiate: spells ready + allies nearby starts the fight", initiateDesire > 0.70,
  string.format("desire=%.3f", initiateDesire))

-- Guard 11: half the kit on cooldown -> do not start the fight.
resetState({
  time = 20 * 60, pos = 3, lane = LANE_MID, hp = 0.85, laning = false,
  nearbyEnemies = { newHero({ loc = Vector(900, 0, 0) }) },
  nearbyAllies = { newHero({ loc = Vector(200, 0, 0) }), newHero({ loc = Vector(300, 0, 0) }) },
  abilities = { newAbility(false), newAbility(false), newAbility(true), newAbility(true) },
  fight = { allyPower = 1400, enemyPower = 900, ratio = 1.35, allyCount = 3, enemyCount = 2, winnable = true, suicide = false },
})
initiateDesire = 0
for _ = 1, 12 do initiateDesire = attackEnv.GetDesire() end
check("guard: no initiation while spells are on cooldown", initiateDesire <= 0.20,
  string.format("desire=%.3f", initiateDesire))

-- Guard 12: spells ready but no teammate beside us -> do not start the fight alone.
resetState({
  time = 20 * 60, pos = 3, lane = LANE_MID, hp = 0.85, laning = false,
  nearbyEnemies = { newHero({ loc = Vector(900, 0, 0) }) },
  nearbyAllies = {},
  abilities = { newAbility(true), newAbility(true), newAbility(true), newAbility(true) },
  fight = { allyPower = 700, enemyPower = 900, ratio = 0.78, allyCount = 1, enemyCount = 2, winnable = false, suicide = true },
})
initiateDesire = 0
for _ = 1, 12 do initiateDesire = attackEnv.GetDesire() end
check("guard: no solo initiation without teammates", initiateDesire <= 0.20,
  string.format("desire=%.3f", initiateDesire))

-- Scenario 13: a river rune the mid ignores must be claimed by the nearest bot after the grace period
-- (human mid case: Mid ownership used to starve every other bot).
local midCore = newUnit({ hero = true, team = TEAM_RADIANT, pos = 2, loc = Vector(6000, 0, 0) })
midCore.IsHero = function() return true end
midCore.GetAssignedLane = function() return LANE_MID end
resetState({
  time = 240, pos = 4, lane = LANE_BOT, hp = 1.0, laning = true, coreNearby = true,
  teamMembers = { STATE.bot, midCore },
  runeSpots = { [RUNE_POWERUP_1] = Vector(1200, 0, 0), [RUNE_POWERUP_2] = Vector(3000, 0, 0), [RUNE_BOUNTY_1] = Vector(-2600, 0, 0), [RUNE_BOUNTY_2] = Vector(-2600, 500, 0) },
  runeStatus = { [RUNE_POWERUP_1] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_POWERUP_1] = RUNE_HASTE },
  enemyCreeps = {},
})
laneEnv.GetDesire()
local blockedDesire = runeEnv.GetDesire()
STATE.time = 240 + 31
local unattendedDesire = runeEnv.GetDesire()
laneDesire = laneEnv.GetDesire()
check("runes: ignored river rune claimed after grace period",
  blockedDesire <= 0.01 and unattendedDesire > laneDesire,
  string.format("before=%.3f after=%.3f lane=%.3f", blockedDesire, unattendedDesire, laneDesire))

-- Scenario 14: a revealed enemy ward must be attacked (7.42 pip-health wards take several hits).
local enemyWard = newUnit({ name = "npc_dota_observer_wards", loc = Vector(300, 0, 0), team = TEAM_DIRE })
resetState({
  time = 20 * 60, pos = 4, lane = LANE_BOT, hp = 0.90, laning = false,
  nearbyEnemies = {}, enemyCreeps = {}, allyCreeps = {},
  units = { [UNIT_LIST_ENEMY_WARDS] = { enemyWard } },
})
n0 = #STATE.actions
attackEnv.Think()
acts = actionsSince(n0)
local dewarded = false
for _, a in ipairs(acts) do
  if a.kind == "AttackUnit" and a.target == enemyWard then dewarded = true end
end
check("wards: revealed enemy ward is attacked", dewarded, formatActions(acts))

-- Scenario 15: neutral camp spawn-box helpers + out-of-combat ward filter.
local testCamps = { { idx = 1, type = "large", team = TEAM_NEUTRAL, location = Vector(2000, 0, 0) } }
resetState({
  time = 20 * 60, pos = 4, lane = LANE_BOT, hp = 0.9, laning = false,
  camps = testCamps, nearbyEnemies = {},
})
local insideCamp = campsEnv.GetBlockingCamp(Vector(2100, 0, 0))
local outsideCamp = campsEnv.GetBlockingCamp(Vector(3000, 0, 0))
local escapeLoc = campsEnv.GetNearestLocationOutsideCamps(Vector(2050, 0, 0), 40)
check("camps: spawn box detected correctly",
  insideCamp ~= nil and outsideCamp == nil,
  string.format("inside=%s outside=%s", tostring(insideCamp ~= nil), tostring(outsideCamp ~= nil)))
check("camps: escape point leaves the box",
  escapeLoc ~= nil and campsEnv.GetBlockingCamp(escapeLoc, 40) == nil,
  tostring(escapeLoc))

local insideSpot = { location = Vector(2050, 0, 0) }
local outsideSpot = { location = Vector(3000, 0, 0) }
local filteredSpots = wardEnv.FilterSpotsOutsideCampBoxes({ insideSpot, outsideSpot })
check("wards: out-of-combat spots avoid camp boxes",
  #filteredSpots == 1 and filteredSpots[1] == outsideSpot,
  string.format("kept=%d", #filteredSpots))

-- Scenario 16: a ward bot left standing inside a camp steps out.
resetState({
  time = 20 * 60 + 10, pos = 4, lane = LANE_BOT, hp = 0.9, laning = false,
  botLoc = Vector(2020, 0, 0), camps = testCamps, nearbyEnemies = {},
})
n0 = #STATE.actions
wardModeEnv.Think()
acts = actionsSince(n0)
local leftCamp = acts[1] ~= nil and acts[1].kind == "MoveToLocation"
  and acts[1].loc ~= nil and campsEnv.GetBlockingCamp(acts[1].loc, 40) == nil
check("wards: bot standing in a camp steps out", leftCamp, formatActions(acts))

-- Scenario 17: Tormentor must no longer force a pre-spawn team gathering at 15:00.
resetState({ time = 14 * 60, pos = 2, lane = LANE_MID, hp = 0.9, laning = false, teamMembers = {} })
local torDecEarly = strategyEnv.EvaluateTormentorDecision(STATE.bot)
check("tormentor: no pre-spawn gathering before 15:00",
  torDecEarly ~= nil and torDecEarly.active == false,
  string.format("active=%s phase=%s", tostring(torDecEarly and torDecEarly.active), tostring(torDecEarly and torDecEarly.phase)))

-- Scenario 18: a lone hero must not start the Tormentor (natural numbers required nearby).
local torUnit = newUnit({ name = "npc_dota_miniboss", loc = Vector(6000, 0, 0), team = TEAM_NEUTRAL })
resetState({
  time = 15 * 60 + 10, pos = 2, lane = LANE_MID, hp = 0.9, laning = false,
  botLoc = Vector(6000, 500, 0), teamMembers = {},
  units = { [UNIT_LIST_ALL] = { torUnit }, [UNIT_LIST_NEUTRAL_CREEPS] = { torUnit } },
})
local torDecSolo = strategyEnv.EvaluateTormentorDecision(STATE.bot)
check("tormentor: no solo engagement",
  torDecSolo ~= nil and torDecSolo.active == false,
  string.format("active=%s phase=%s", tostring(torDecSolo and torDecSolo.active), tostring(torDecSolo and torDecSolo.phase)))

-- Scenario 19: three locally-present allies that can break the shield -> natural engagement fires.
local function newTorAlly(pid, loc)
  local u = newUnit({ hero = true, team = TEAM_RADIANT, loc = loc, level = 20, atkDamage = 300, hp = 4000, maxhp = 4000, hpFrac = 1.0 })
  u.pid = pid
  u.GetPlayerID = function() return pid end
  u.GetHealth = function() return 4000 end
  u.GetMaxHealth = function() return 4000 end
  u.GetLevel = function() return 20 end
  u.GetAttackDamage = function() return 300 end
  u.IsBot = function() return true end
  u.GetNetWorth = function() return 20000 end
  return u
end
STATE.bot.GetAttackDamage = function() return 300 end
STATE.bot.GetMaxHealth = function() return 4000 end
STATE.bot.GetHealth = function() return 4000 end
STATE.bot.GetLevel = function() return 20 end
local torUnit2 = newUnit({ name = "npc_dota_miniboss", loc = Vector(6000, 0, 0), team = TEAM_NEUTRAL })
resetState({
  time = 15 * 60 + 30, pos = 2, lane = LANE_MID, hp = 0.9, laning = false,
  botLoc = Vector(6000, 400, 0),
  teamPlayers = { 0, 1, 2 },
  teamMembers = { STATE.bot, newTorAlly(1, Vector(6100, 200, 0)), newTorAlly(2, Vector(5900, -200, 0)) },
  units = { [UNIT_LIST_ALL] = { torUnit2 }, [UNIT_LIST_NEUTRAL_CREEPS] = { torUnit2 } },
})
local torDecTeam = strategyEnv.EvaluateTormentorDecision(STATE.bot)
check("tormentor: natural engagement when allies are already there",
  torDecTeam ~= nil and torDecTeam.active == true and (torDecTeam.desire or 0) >= 0.8,
  string.format("active=%s desire=%s phase=%s", tostring(torDecTeam and torDecTeam.active), tostring(torDecTeam and torDecTeam.desire), tostring(torDecTeam and torDecTeam.phase)))

-- Scenario 20: only a short "soft" lock while actually fighting; it expires shortly after.
local lockWhileEngaged = strategyEnv.GetTormentorLockLevel()
STATE.time = 940
local lockExpired = strategyEnv.GetTormentorLockLevel()
check("tormentor: soft lock only while engaged, never hard",
  lockWhileEngaged == "soft" and lockExpired == "none",
  string.format("engaged=%s expired=%s", tostring(lockWhileEngaged), tostring(lockExpired)))

-- Scenario 21: dedicated bounty spots (RUNE_BOUNTY_3/4) on the 4-minute cycle.
local allRunesFar = {
  [RUNE_BOUNTY_1] = Vector(-2600, 0, 0), [RUNE_BOUNTY_2] = Vector(-2600, 500, 0),
  [RUNE_BOUNTY_3] = Vector(2600, 500, 0), [RUNE_BOUNTY_4] = Vector(2600, 0, 0),
  [RUNE_POWERUP_1] = Vector(-1800, -1200, 0), [RUNE_POWERUP_2] = Vector(1800, 1200, 0),
}
resetState({
  time = 4 * 60 + 4, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = { [RUNE_BOUNTY_3] = Vector(1000, 0, 0), [RUNE_BOUNTY_4] = Vector(2600, 0, 0), [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_2] = allRunesFar[RUNE_BOUNTY_2], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1], [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2] },
  runeStatus = { [RUNE_BOUNTY_3] = RUNE_STATUS_UNKNOWN },
  runeTypes = {},
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
laneDesire = laneEnv.GetDesire()
runeDesire = runeEnv.GetDesire()
check("bounty spots: scheduled check on the 4-minute mark", runeDesire > laneDesire,
  string.format("runes=%.3f lane=%.3f", runeDesire, laneDesire))

-- Scenario 22 (guard): outside the spawn window an unscouted bounty spot is not chased.
resetState({
  time = 4 * 60 + 30, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = { [RUNE_BOUNTY_3] = Vector(1000, 0, 0), [RUNE_BOUNTY_4] = Vector(2600, 0, 0), [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_2] = allRunesFar[RUNE_BOUNTY_2], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1], [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2] },
  runeStatus = { [RUNE_BOUNTY_3] = RUNE_STATUS_UNKNOWN },
  runeTypes = {},
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
laneEnv.GetDesire()
local offWindowDesire = runeEnv.GetDesire()
check("bounty spots: no chase outside the spawn window", offWindowDesire <= 0.01,
  string.format("runes=%.3f", offWindowDesire))

-- Scenario 23: a spawned bounty at RUNE_BOUNTY_4 is collected like any other bounty.
resetState({
  time = 4 * 60 + 40, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = { [RUNE_BOUNTY_4] = Vector(800, 0, 0), [RUNE_BOUNTY_3] = Vector(2600, 0, 0), [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_2] = allRunesFar[RUNE_BOUNTY_2], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1], [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2] },
  runeStatus = { [RUNE_BOUNTY_4] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_4] = RUNE_BOUNTY },
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
laneDesire = laneEnv.GetDesire()
runeDesire = runeEnv.GetDesire()
check("bounty spots: spawned RUNE_BOUNTY_4 is collected", runeDesire > laneDesire,
  string.format("runes=%.3f lane=%.3f", runeDesire, laneDesire))

-- Scenario 24: the 0:00 opening bounty set is checked even when the spot is still unscouted.
resetState({
  time = 1, pos = 2, lane = LANE_MID, hp = 1.0, laning = true,
  runeSpots = { [RUNE_POWERUP_1] = Vector(1200, 0, 0), [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_2] = allRunesFar[RUNE_BOUNTY_2], [RUNE_BOUNTY_3] = allRunesFar[RUNE_BOUNTY_3], [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_2] = Vector(2600, 0, 0) },
  runeStatus = { [RUNE_POWERUP_1] = RUNE_STATUS_MISSING },
  runeTypes = {},
  enemyCreeps = {},
})
laneDesire = laneEnv.GetDesire()
runeDesire = runeEnv.GetDesire()
check("river bounty: 0:00 opening set checked while unscouted", runeDesire > laneDesire,
  string.format("runes=%.3f lane=%.3f", runeDesire, laneDesire))

-- Scenario 25: a core must collect a known bounty that is a moderate detour (1500u) when the lane
-- is not left empty.
resetState({
  time = 4 * 60 + 30, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = {
    [RUNE_BOUNTY_2] = Vector(1500, 0, 0),
    [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_3] = allRunesFar[RUNE_BOUNTY_3],
    [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1],
    [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2],
  },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
laneDesire = laneEnv.GetDesire()
runeDesire = runeEnv.GetDesire()
check("core: known bounty 1500u away is collected", runeDesire > laneDesire,
  string.format("runes=%.3f lane=%.3f", runeDesire, laneDesire))

-- Scenario 26: a support being nominally closer must not block the core from claiming the bounty.
local nearbySupport = newUnit({ hero = true, team = TEAM_RADIANT, pos = 4, loc = Vector(1450, 0, 0) })
nearbySupport.pid = 1
nearbySupport.GetPlayerID = function() return 1 end
nearbySupport.GetAssignedLane = function() return LANE_BOT end
nearbySupport.GetNetWorth = function() return 5000 end
nearbySupport.IsBot = function() return true end
resetState({
  time = 4 * 60 + 30, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  botLoc = Vector(1100, 0, 0),
  teamMembers = { STATE.bot, nearbySupport },
  runeSpots = {
    [RUNE_BOUNTY_2] = Vector(1500, 0, 0),
    [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_3] = allRunesFar[RUNE_BOUNTY_3],
    [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1],
    [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2],
  },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
  enemyCreeps = { newCreep({ hp = 40, enemy = true }) },
})
runeDesire = runeEnv.GetDesire()
check("core: closer support does not block the core's bounty", runeDesire > 0.01,
  string.format("runes=%.3f", runeDesire))

-- Scenario 27: pickup must use the CURRENT distance and pass the exact rune slot ID.
resetState({
  time = 250, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = {
    [RUNE_BOUNTY_2] = Vector(1000, 0, 0),
    [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_3] = allRunesFar[RUNE_BOUNTY_3],
    [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1],
    [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2],
  },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
  enemyCreeps = {},
})
runeEnv.GetDesire() -- stores the far distance in bot.rune.normal
STATE.botLoc = Vector(990, 0, 0)
n0 = #STATE.actions
runeEnv.Think()
acts = actionsSince(n0)
check("runes: pickup uses fresh distance and exact slot",
  hasPickUpRune(acts, RUNE_BOUNTY_2),
  formatActions(acts))

-- Scenario 28: a stalled PICK_UP_RUNE order must be dropped so the bot can retry.
resetState({
  time = 260, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  actionType = BOT_ACTION_TYPE_PICK_UP_RUNE,
  runeSpots = {}, runeStatus = {}, runeTypes = {}, enemyCreeps = {},
})
STATE.bot._runePickupSince = DotaTime() - 2
n0 = #STATE.actions
runeEnv.Think()
acts = actionsSince(n0)
check("runes: stalled pickup order is cleared",
  acts[1] ~= nil and acts[1].kind == "ClearActions",
  formatActions(acts))

-- Scenario 29: a rune right under the bot is collected with its exact slot even when the stored target is invalid.
resetState({
  time = 280, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  runeSpots = {
    [RUNE_BOUNTY_3] = Vector(25, 0, 0),
    [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_2] = allRunesFar[RUNE_BOUNTY_2],
    [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1],
    [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2],
  },
  runeStatus = { [RUNE_BOUNTY_3] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_3] = RUNE_BOUNTY },
  enemyCreeps = {},
})
runeEnv.GetDesire()
STATE.bot.rune.normal.location = RUNE_INVALID
STATE.bot.rune.normal.status = RUNE_STATUS_MISSING
n0 = #STATE.actions
runeEnv.Think()
acts = actionsSince(n0)
check("runes: rune under the bot is collected despite a stale target",
  hasPickUpRune(acts, RUNE_BOUNTY_3),
  formatActions(acts))

-- Scenario 30: multi-tick walk-in arrival without resetting internal throttle fields.
resetState({
  time = 250, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  botLoc = Vector(0, 0, 0),
  runeSpots = {
    [RUNE_BOUNTY_2] = Vector(900, 0, 0),
    [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_3] = allRunesFar[RUNE_BOUNTY_3],
    [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1],
    [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2],
  },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
  enemyCreeps = {},
})
runeEnv.GetDesire()
runeEnv.Think() -- tick 1: walking toward rune
STATE.time = 252.5
STATE.botLoc = Vector(880, 0, 0) -- arrived at pad; keep _runePick* intact
runeEnv.GetDesire()
n0 = #STATE.actions
runeEnv.Think() -- tick 2: at the pad
acts = actionsSince(n0)
check("runes: multi-tick arrival picks up bounty without throttle wipe",
  hasPickUpRune(acts, RUNE_BOUNTY_2),
  formatActions(acts))

-- Scenario 31: after a stalled pickup is cleared on the pad, the next tick must retry pickup.
resetState({
  time = 260, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  botLoc = Vector(980, 0, 0),
  actionType = BOT_ACTION_TYPE_PICK_UP_RUNE,
  runeSpots = {
    [RUNE_BOUNTY_2] = Vector(1000, 0, 0),
    [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_3] = allRunesFar[RUNE_BOUNTY_3],
    [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1],
    [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2],
  },
  runeStatus = { [RUNE_BOUNTY_2] = RUNE_STATUS_AVAILABLE },
  runeTypes = { [RUNE_BOUNTY_2] = RUNE_BOUNTY },
  enemyCreeps = {},
})
runeEnv.GetDesire()
STATE.bot._runePickupSince = DotaTime() - 2.5
runeEnv.Think() -- tick 1: clears stalled pickup
STATE.time = 260.5
STATE.actionType = 0 -- engine cleared the action
n0 = #STATE.actions
runeEnv.Think() -- tick 2: must retry pickup rather than staying locked out
acts = actionsSince(n0)
check("runes: retries bounty pickup after clearing a stalled order",
  hasPickUpRune(acts, RUNE_BOUNTY_2),
  formatActions(acts))

-- Scenario 32: bot waiting at the bounty pad before 4:00 picks up the rune as soon as it spawns,
-- even before GetDesire() refreshes cached rune status.
resetState({
  time = 239, pos = 1, lane = LANE_BOT, hp = 1.0, laning = true,
  botLoc = Vector(985, 0, 0),
  runeSpots = {
    [RUNE_BOUNTY_3] = Vector(1000, 0, 0),
    [RUNE_BOUNTY_1] = allRunesFar[RUNE_BOUNTY_1], [RUNE_BOUNTY_2] = allRunesFar[RUNE_BOUNTY_2],
    [RUNE_BOUNTY_4] = allRunesFar[RUNE_BOUNTY_4], [RUNE_POWERUP_1] = allRunesFar[RUNE_POWERUP_1],
    [RUNE_POWERUP_2] = allRunesFar[RUNE_POWERUP_2],
  },
  runeStatus = { [RUNE_BOUNTY_3] = RUNE_STATUS_MISSING },
  runeTypes = {},
  enemyCreeps = {},
})
runeEnv.GetDesire()
runeEnv.Think() -- tick 1: waiting on empty pad
STATE.time = 240.2
STATE.runeStatus[RUNE_BOUNTY_3] = RUNE_STATUS_AVAILABLE
STATE.runeTypes[RUNE_BOUNTY_3] = RUNE_BOUNTY
n0 = #STATE.actions
runeEnv.Think() -- tick 2: rune just spawned, GetDesire not yet re-run
acts = actionsSince(n0)
check("runes: waiting bot collects freshly spawned bounty immediately",
  hasPickUpRune(acts, RUNE_BOUNTY_3),
  formatActions(acts))

print(string.format("\n%d failure(s)", failures))
os.exit(failures == 0 and 0 or 1)