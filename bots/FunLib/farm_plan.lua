-- Which neutral camp to farm next.
--
-- The default picked the closest camp. This picks the camp with the best gold
-- per second (walk + clear time from the hero's own damage) among the safe
-- ones:
--   * no enemy hero seen near it in the last few seconds;
--   * not next to an enemy tower;
--   * enemy jungle only when most enemies are visible and we aren't outnumbered;
--   * ancients only for heroes that clear them fast enough.
-- With no safe camp, it falls back to the default choice.

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local X = {}

local GOLD = { small = 55, medium = 85, large = 120, ancient = 170 }
local HP = { small = 900, medium = 1500, large = 2300, ancient = 4200 }
local TOWERS = { TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1, TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }

local function Dist(a, b) return (a - b):Length2D() end

local Objectives -- loaded on first use (it requires this file)

local function MissingAndRecent(loc, radius)
	local missing, recent = 0, false
	for _, pid in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(pid) then
			local info = GetHeroLastSeenInfo(pid)
			local d = info and info[1]
			if not d or d.time_since_seen > 6 then missing = missing + 1 end
			if d and d.time_since_seen < 8 and Dist(d.location, loc) < radius then
				-- In the fog for a few seconds: by the engine's map of where it
				-- can be now (it walked away from the camp, or not).
				local there = true
				if d.time_since_seen >= 2 and Objectives and Objectives.MayBeThere then
					local ok, r = pcall(Objectives.MayBeThere, pid, loc, radius, d)
					if ok and r == false then there = false end
				end
				if there then recent = true end
			end
		end
	end
	return missing, recent
end

local function NearEnemyTower(loc, r)
	for _, id in ipairs(TOWERS) do
		local t = GetTower(GetOpposingTeam(), id)
		if t and Dist(t:GetLocation(), loc) < r then return true end
	end
	return false
end

local function AliveCount(team)
	local n = 0
	for _, pid in pairs(GetTeamPlayers(team)) do if IsHeroAlive(pid) then n = n + 1 end end
	return n
end

local function Dps(bot)
	local spa = 1.7
	pcall(function() spa = bot:GetSecondsPerAttack() end)
	return bot:GetAttackDamage() / math.max(0.3, spa)
end

-- Returns safe, why (why: the reason it isn't, for the far-camp log).
-- An enemy seen by the camp doesn't close it by itself: our near camps
-- always have enemy heroes around them, and with the old "seen within 1500
-- in 8 s" veto 107 of 140 far-camp walks were for "near ones unsafe"
-- (9105791662). By strength instead: closed only where we don't win
-- (FightAt below 1.2 with this hero there, 1.5 in their jungle). A camp our
-- observer ward watches has no hidden enemies: only the seen ones count.
-- Cached 0.5 s per bot and camp: BestCamp, NextRate and the far-camp log
-- ask for every camp, several times a frame.
local safeCache = setmetatable({}, { __mode = 'k' })
local IsSafeRaw
function X.IsSafe(bot, camp)
	if not (bot and camp and camp.location) then return IsSafeRaw(bot, camp) end
	local now = DotaTime()
	local row = safeCache[bot]
	if not row then row = {} safeCache[bot] = row end
	local key = math.floor(camp.location.x)..':'..math.floor(camp.location.y)
	local c = row[key]
	if c and now - c.t < 0.5 and now >= c.t and not SIM_NO_CACHE then return c.safe, c.why end
	local safe, why = IsSafeRaw(bot, camp)
	row[key] = { t = now, safe = safe, why = why }
	return safe, why
end
IsSafeRaw = function(bot, camp)
	local loc = camp.location
	if Objectives == nil then
		local ok, O = pcall(require, GetScriptDirectory()..'/FunLib/objectives')
		Objectives = ok and O or false
	end
	if NearEnemyTower(loc, 1500) then return false, 'tower' end
	local missing, recent = MissingAndRecent(loc, 1500)
	local ours = camp.team == GetTeam()
	if recent then
		local need = ours and 1.2 or 1.5
		local okF, r = false, nil
		if Objectives and Objectives.FightAt then okF, r = pcall(Objectives.FightAt, loc, bot, false, true) end
		if not (okF and r) or r < need then return false, 'enemy seen' end
	end
	-- Alone out of tower cover where the unseen enemies may be: not there.
	if Objectives and Objectives.PickoffRisk and Objectives.PickoffRisk(bot, loc, ours) then return false, 'pickoff' end
	if not ours then
		local watched = Objectives and Objectives.Watched and Objectives.Watched(loc)
		if missing >= 2 and not watched then return false, 'enemies missing' end
		if AliveCount(GetOpposingTeam()) > AliveCount(GetTeam()) then return false, 'outnumbered' end
	end
	return true
end

-- What a camp costs in HP to clear: its attack damage per second (all its
-- neutrals; they drop as they die, ~0.6 of the full camp over the clear),
-- scaled by the hero's armor, plus the spells of the camp (stomps, shock
-- waves, chain lightning) by the magic resistance. Ranged heroes take a bit
-- less (some neutrals reach them late). Neutrals grow ~1/40 per minute.
-- Without it a level-3 carry took a large camp, came out at 30% and walked
-- or teleported away from the lane.
local CAMP_DPS = { small = 45, medium = 75, large = 110, ancient = 190 }
local CAMP_SPELL = { small = 0, medium = 60, large = 140, ancient = 300 }
-- A stack of n more camps: (1 + n) camps' gold; the clear takes 0.8 of a
-- camp's time per extra one (cleave and spells hit them all).
local function StackMult(camp)
	local n = X.Stacks and X.Stacks(camp) or 0
	return 1 + n, 1 + 0.8 * n
end
-- Heroes and items that hit the whole camp at once (bounces, cleave,
-- splash, burn): the single-target damage overstated their clear time, and
-- with it the HP a camp costs - Luna at 100% HP had "no camp: HP short 6"
-- at 15-20 min of 9106787501 (Moon Glaives hit every neutral).
local AOE_FARMERS = { npc_dota_hero_luna = true, npc_dota_hero_medusa = true, npc_dota_hero_gyrocopter = true,
	npc_dota_hero_sven = true, npc_dota_hero_magnataur = true, npc_dota_hero_kunkka = true,
	npc_dota_hero_alchemist = true, npc_dota_hero_ember_spirit = true, npc_dota_hero_juggernaut = true,
	npc_dota_hero_naga_siren = true, npc_dota_hero_phantom_lancer = true, npc_dota_hero_terrorblade = true,
	npc_dota_hero_dragon_knight = true, npc_dota_hero_axe = true, npc_dota_hero_troll_warlord = true }
local AOE_ITEMS = { 'item_bfury', 'item_radiance', 'item_maelstrom', 'item_mjollnir', 'item_gungir' }
local function AoeFactor(bot)
	local ok, name = pcall(function() return bot:GetUnitName() end)
	if ok and AOE_FARMERS[name] then return 0.55 end
	for _, it in ipairs(AOE_ITEMS) do
		local okS, slot = pcall(function() return bot:FindItemSlot(it) end)
		if okS and slot and slot >= 0 and slot <= 5 then return 0.6 end
	end
	return 1
end
X.AoeFactor = AoeFactor
function X.ClearTime(bot, camp)
	local kind = camp.type or 'medium'
	local dps = Dps(bot) * (1 + 0.15 * math.max(0, bot:GetLevel() - 6) / 6)
	local _, clearMult = StackMult(camp)
	return (HP[kind] or 1500) * clearMult * AoeFactor(bot) / math.max(30, dps)
end
function X.CampCost(bot, camp)
	local kind = camp.type or 'medium'
	-- Neutrals grow in steps over the game, not +50% damage by 20:00.
	local grow = 1 + DotaTime() / 60 / 80
	local armor = 0
	pcall(function() armor = bot:GetArmor() or 0 end)
	local phys = 1 - (0.06 * armor) / (1 + 0.06 * math.abs(armor))
	local mres = 0.25
	pcall(function() mres = bot:GetMagicResist() or 0.25 end)
	local ranged = 1
	pcall(function() if bot:GetAttackRange() > 350 then ranged = 0.75 end end)
	local hits = (CAMP_DPS[kind] or 75) * grow * phys * ranged * 0.6 * X.ClearTime(bot, camp)
	local spells = (CAMP_SPELL[kind] or 60) * grow * (1 - mres)
	return hits + spells
end
-- Enough HP (and mana in the laning stage) left after the clear to stay in
-- the lane: 55% of max HP and 40% mana before 10:00, 35% HP later.
function X.CanAffordCamp(bot, camp)
	local maxHP = math.max(1, bot:GetMaxHealth() or 1)
	local early = DotaTime() < 10 * 60
	-- A lost lane sent the core to the jungle (mode_laning _lostLaneUntil /
	-- _laneSwap): it has no lane to keep HP for. With the laning-stage 55% /
	-- 40% rule the jungle it was sent to had "no camp: 25 safe, 25 not
	-- taken" (Luna three times, Riki, WK, 9106490293).
	local lostLane = (bot._lostLaneUntil or -math.huge) > DotaTime()
	local after = (bot:GetHealth() - X.CampCost(bot, camp)) / maxHP
	local need = (early and not lostLane) and 0.55 or (lostLane and 0.3 or 0.35)
	if after < need then return false, 'hp' end
	if early and not lostLane then
		local okM, mp = pcall(function() return J.GetMP(bot) end)
		if okM and mp and mp < 0.4 then return false, 'mana' end
	end
	return true
end

-- Gold per second of a camp for this hero.
function X.CampRate(bot, camp)
	local kind = camp.type or 'medium'
	local dps = Dps(bot) * (1 + 0.15 * math.max(0, bot:GetLevel() - 6) / 6) -- spells help as levels go up
	local goldMult, clearMult = StackMult(camp)
	local clear = (HP[kind] or 1500) / math.max(30, dps)
	if kind == 'ancient' and (bot:GetLevel() < 12 or clear > 35 or J.GetHP(bot) < 0.7) then return 0 end
	clear = clear * clearMult * AoeFactor(bot)
	local walk = GetUnitToLocationDistance(bot, camp.location) / math.max(250, bot:GetCurrentMovementSpeed())
	local gold = (GOLD[kind] or 80) * (1 + DotaTime() / 60 / 60) * goldMult -- bounty grows ~1 g/min
	return gold / (walk + clear + 2)
end

-- Gold per second of the enemy wave in `lane` for this hero, like a camp's:
-- the wave's bounty (the creeps seen near our lane front, or a full wave
-- assumed) over walk + clear time, +20% for the lane XP. Farm decisions
-- compare it with the camps' rates instead of distances (the cores walked
-- between waves and far camps at 170-470 g/min while the human farmed 670).
local CREEP_GOLD = { melee = 40, ranged = 52, siege = 70, flagbearer = 40 }
function X.WaveRate(bot, lane)
	local front = GetLaneFrontLocation(GetTeam(), lane, 0)
	if not front then return 0, nil end
	local gold, hp, n = 0, 0, 0
	for _, c in pairs(GetUnitList(UNIT_LIST_ENEMY_CREEPS) or {}) do
		if c and not c:IsNull() and c:IsAlive() and Dist(c:GetLocation(), front) < 1200 then
			local name = c:GetUnitName() or ''
			local g = string.find(name, 'siege') and CREEP_GOLD.siege or string.find(name, 'ranged') and CREEP_GOLD.ranged
				or string.find(name, 'flagbearer') and CREEP_GOLD.flagbearer or string.find(name, 'creep') and CREEP_GOLD.melee or 0
			if g > 0 then gold, hp, n = gold + g, hp + c:GetHealth(), n + 1 end
		end
	end
	-- A wave not seen: the next one, after its wait - spawned every 30 s,
	-- ~12 s to the front. Without the wait the bots stood at an empty front
	-- between waves ("front" 57-85% of the farm time: Sven 230 and Keeper
	-- of the Light 366 gold/min while farming, 8.3k at 25:00, bot vs bot
	-- 9105606782) with camps next to them.
	local wait = 0
	if n == 0 then
		gold, hp = (3 * CREEP_GOLD.melee + CREEP_GOLD.ranged), 1950
		wait = (30 - DotaTime() % 30) + 12
	end
	gold = gold * (1 + DotaTime() / 60 / 60) * 1.2
	-- Waves bunch up: hits splash over several creeps with most cores' spells.
	local dps = Dps(bot) * (1 + 0.25 * math.max(0, bot:GetLevel() - 6) / 6)
	local clear = hp / math.max(30, dps)
	local walk = GetUnitToLocationDistance(bot, front) / math.max(250, bot:GetCurrentMovementSpeed())
	local rate = gold / (math.max(walk, wait) + clear + 2)
	-- Across the map the wave moves and meets ours elsewhere: lane-to-lane
	-- walks were what kept the cores poor.
	-- Our creeps kill much of it on the way, and the next wave is a walk back.
	local far = walk * math.max(250, bot:GetCurrentMovementSpeed())
	if far > 5000 then rate = rate * 0.5 elseif far > 3000 then rate = rate * 0.7 end
	return rate, front, n > 0
end

-- Deaths per lane and enemies lurking at a front: a wave where we keep
-- dying isn't 20-35 gold/s (Gyrocopter took the bottom wave again and again
-- after the laning stage and died there to Omniknight and Skywrath, 10
-- deaths by 21:42, bot vs bot 9105560137; only visible enemies counted).
local function NearestLane(loc)
	local best, bd
	for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
		local ok, a = pcall(GetAmountAlongLane, lane, loc)
		local d = ok and a and a.distance
		if d and (not bd or d < bd) then best, bd = lane, d end
	end
	return best, bd
end
-- By the death count (a mode's GetDesire may not run while dead): a new
-- death happened where we were last alive.
function X.NoteLife(bot)
	local okD, deaths = pcall(GetHeroDeaths, bot:GetPlayerID())
	deaths = okD and deaths or 0
	local new = deaths > (bot._deathsSeen or deaths)
	bot._deathsSeen = deaths
	if bot:IsAlive() and not new then
		bot._lastAliveLoc = bot:GetLocation()
	elseif new then
		local lane, d = NearestLane(bot._lastAliveLoc or bot:GetLocation())
		if lane and d and d < 2000 then
			bot._laneDeathsAt = bot._laneDeathsAt or {}
			table.insert(bot._laneDeathsAt, { lane = lane, t = DotaTime() })
		end
	end
end
-- 1 = safe, lower = riskier, 0 = not now.
function X.LaneDanger(bot, lane, front)
	local t = DotaTime()
	local mult = 1
	local recent, older = 0, 0
	for _, dth in ipairs(bot._laneDeathsAt or {}) do
		if dth.lane == lane then
			if t - dth.t < 180 then recent = recent + 1 elseif t - dth.t < 480 then older = older + 1 end
		end
	end
	if recent > 0 then return 0 end
	if older >= 2 then mult = mult * 0.4 elseif older == 1 then mult = mult * 0.7 end
	-- Enemies last seen at that front in the last 20 s (fog included).
	local seen = 0
	if front then
		for _, pid in pairs(GetTeamPlayers(GetOpposingTeam())) do
			if IsHeroAlive(pid) then
				local info = GetHeroLastSeenInfo(pid)
				local d = info and info[1]
				if d and d.time_since_seen < 20 and Dist(d.location, front) < 1800 then seen = seen + 1 end
			end
		end
	end
	if seen >= 2 then return 0 end
	if seen == 1 then mult = mult * 0.6 end
	return mult
end

-- Every camp on the map as { idx, cattr } entries, straight from the game:
-- the farm mode's own list (J.Role.availableCampTable) is refreshed only once
-- a minute from inside its GetDesire and was empty all game long (no bot
-- ever picked a camp in any match).
local function AllCamps()
	local list = {}
	for i, camp in pairs(GetNeutralSpawners and GetNeutralSpawners() or {}) do
		if camp and camp.location then table.insert(list, { idx = camp.idx or i, cattr = camp }) end
	end
	return list
end
X.AllCamps = AllCamps

-- Camps found empty this minute (they respawn on the minute): a bot standing
-- at one with no neutrals around marks it. Shared by the team.
local cleared = {}
local stacks = {} -- [camp key] = stacks made (X.NoteStack below)
local function CampKey(camp) return math.floor(camp.location.x)..':'..math.floor(camp.location.y) end
local function Minute() return math.floor(DotaTime() / 60) end
local function NoteEmpty(bot, camp)
	if GetUnitToLocationDistance(bot, camp.location) < 400 then
		local ok, n = pcall(function() return #bot:GetNearbyNeutralCreeps(700) end)
		if ok and n == 0 then cleared[CampKey(camp)] = Minute() stacks[CampKey(camp)] = nil end
	end
end
local function IsEmpty(camp) return cleared[CampKey(camp)] == Minute() end

-- Stacks our supports made (team_plan StackThink notes each finished pull):
-- a stacked camp is two or three camps' gold for one walk. 55 stacks by
-- Dire and 39 by Radiant in 9105791662, and the farm valued them as
-- single camps. Cleared when a bot finds the camp empty; up to 4.
function X.NoteStack(camp)
	if not (camp and camp.location) then return end
	local k = CampKey(camp)
	stacks[k] = math.min(4, (stacks[k] or 0) + 1)
	print(string.format('[Farm] stack noted at (%d, %d): x%d', camp.location.x, camp.location.y, stacks[k] + 1))
end
function X.Stacks(camp)
	if not (camp and camp.location) then return 0 end
	return stacks[CampKey(camp)] or 0
end
X.IsEmpty = IsEmpty

-- One farmer per camp: the bot that picked it holds it for 10 s, unless
-- another one is clearly closer. (J.Site.IsTheClosestOne looked members up
-- by player id with GetTeamMember, which counts 1-5 per team, and any
-- farming ally closer to a camp "took" it: "27 camps, 11 safe, 0 not taken".)
local claims = {}
local function TakenByOther(bot, camp)
	local c = claims[CampKey(camp)]
	if not c or c.bot == bot or DotaTime() - c.t > 10 then return false end
	if c.bot:IsNull() or not c.bot:IsAlive() then return false end
	-- Our own Tempest Double (same player) farming it: it's ours too.
	local ok, same = pcall(function() return c.bot:GetPlayerID() == bot:GetPlayerID() end)
	if ok and same then return false end
	return GetUnitToLocationDistance(c.bot, camp.location) < GetUnitToLocationDistance(bot, camp.location) + 300
end
-- Another hero's claim (an ally already farming that camp), so this bot's
-- next BestCamp passes over it.
function X.ClaimFor(other, camp)
	if other and camp and camp.location then claims[CampKey(camp)] = { bot = other, t = DotaTime() } end
end
local function Claim(bot, camp)
	claims[CampKey(camp)] = { bot = bot, t = DotaTime() }
	-- The supports ward where the carry farms (team_plan CarryWardSpot).
	bot._farmCampLoc, bot._farmCampAt = camp.location, DotaTime()
end

-- Why no camp: printed once a minute per bot.
local function Diag(bot, msg)
	if (bot._farmDiagT or -math.huge) < DotaTime() - 60 then
		bot._farmDiagT = DotaTime()
		print('[Farm] '..bot:GetUnitName()..': '..msg)
	end
end

-- One step ahead: the best camp of ours to farm next from `loc` (within
-- 1500 of it, not empty, safe, not another's), as gold per second from there
-- (walk from loc + clear). A camp or wave with another camp next to it is
-- worth more than a lone one across the map: Dragon Knight walked 3300-4900
-- to single camps with "near ones unsafe" (9105740279). Cached 2 s per spot.
local NEXT_SHARE = 0.35
local nextCache = {}
function X.NextRate(bot, loc, except)
	if not loc then return 0 end
	local okI, pid = pcall(function() return bot:GetPlayerID() end)
	local key = tostring(okI and pid or bot)..':'..math.floor(loc.x / 100)..':'..math.floor(loc.y / 100)..':'..tostring(except and except.location and math.floor(except.location.x) or '')
	local c = nextCache[key]
	if c and DotaTime() - c.t < 2 then return c.r end
	local best = 0
	local speed = 300
	pcall(function() speed = math.max(250, bot:GetCurrentMovementSpeed()) end)
	for _, entry in ipairs(AllCamps()) do
		local camp = entry.cattr
		if camp and camp.location and camp ~= except and camp.team == GetTeam() and camp.type ~= 'ancient'
		and Dist(camp.location, loc) < 1500 and not IsEmpty(camp) and not TakenByOther(bot, camp) and X.IsSafe(bot, camp) then
			local kind = camp.type or 'medium'
			local gold = (GOLD[kind] or 80) * (1 + DotaTime() / 3600) * StackMult(camp)
			local r = gold / (Dist(camp.location, loc) / speed + X.ClearTime(bot, camp) + 2)
			if r > best then best = r end
		end
	end
	nextCache[key] = { t = DotaTime(), r = best }
	return best
end
function X.RouteBonus(bot, loc, except) return NEXT_SHARE * X.NextRate(bot, loc, except) end

-- Drop-in for J.Site.GetClosestNeutralSpwan(bot, list): list entries are
-- { idx = ..., cattr = camp }.
function X.BestCamp(bot, list, fallback)
	-- Supports don't farm the jungle: they push lanes, ward and fight.
	if J.GetPosition(bot) >= 4 then return nil end
	if not list or #list == 0 then list = AllCamps() end
	if #list == 0 then Diag(bot, 'no camps from the game') return nil end
	local best, bestRate = nil, 0
	local nearBest, nearRate = nil, 0
	local nSafe, nFree = 0, 0
	local nHP, nMana, nFar, nZero = 0, 0, 0, 0
	local nearWhy = {}
	for _, entry in ipairs(list) do
		local camp = entry.cattr
		if camp and camp.location then NoteEmpty(bot, camp) end
		local near = camp and camp.location and GetUnitToLocationDistance(bot, camp.location) < 1500
		if camp and camp.location and not IsEmpty(camp) and X.IsSafe(bot, camp) then
			nSafe = nSafe + 1
			if not TakenByOther(bot, camp) then -- one farmer per camp
				nFree = nFree + 1
				local r = X.CampRate(bot, camp)
				if r <= 0 then nZero = nZero + 1 end
				local okAff, affWhy = X.CanAffordCamp(bot, camp)
				if not okAff then
					r = 0
					if affWhy == 'mana' then nMana = nMana + 1 else nHP = nHP + 1 end
				end
				if r > 0 then r = r + X.RouteBonus(bot, camp.location, camp) end
				-- Not across the map (Arc Warden walked 10200 for a camp):
				-- beyond 6000 the lanes are closer gold. Beyond 3500 only a
				-- medium or bigger camp, or a stacked one: Furion, Abaddon, WK
				-- and Riki walked 4000-5900 for small camps 15-25 times each
				-- (9106490293), "near ones: large empty".
				local dCamp = GetUnitToLocationDistance(bot, camp.location)
				if dCamp > 6000 or (dCamp > 3500 and camp.type == 'small' and X.Stacks(camp) == 0) then
					if r > 0 then nFar = nFar + 1 end
					r = 0
				end
				if r > bestRate then best, bestRate = entry, r end
				if near and r > nearRate then nearBest, nearRate = entry, r end
			elseif near then table.insert(nearWhy, tostring(camp.type)..' taken')
			end
		elseif near then
			local why = 'empty'
			if not IsEmpty(camp) then
				local _, w = X.IsSafe(bot, camp)
				why = 'unsafe: '..tostring(w)
			end
			table.insert(nearWhy, tostring(camp.type)..' '..why)
		end
	end
	-- A camp right here beats a far one unless the far one is clearly
	-- better: Chaos Knight walked to a far camp with two next to him. (Each
	-- camp's rate counts its own walk, not that the next camp is close too.)
	if nearBest and best ~= nearBest and nearRate >= bestRate * 0.75 then best, bestRate = nearBest, nearRate end
	if best and GetUnitToLocationDistance(bot, best.cattr.location) > 2500 and #nearWhy > 0
	and DotaTime() - (bot._farCampLogT or -math.huge) > 30 then
		bot._farCampLogT = DotaTime()
		print(string.format('[Farm] %s goes to a far %s camp (%d away); near ones: %s', bot:GetUnitName(),
			tostring(best.cattr.type), GetUnitToLocationDistance(bot, best.cattr.location), table.concat(nearWhy, ', ')))
	end
	-- Every free camp turned down for HP: the retreat sends it to heal
	-- (Outworld Destroyer sat at 39-45% HP with "HP short 25 of 25" and
	-- farmed nothing, 9106893779).
	if not best and nFree > 0 and nHP >= nFree - 1 then bot._noCampHPT = DotaTime() end
	if not best then Diag(bot, string.format('no camp: %d camps, %d safe, %d not taken (HP short %d, mana short %d, too far %d, no rate %d; HP %d%%)',
		#list, nSafe, nFree, nHP, nMana, nFar, nZero, J.GetHP(bot) * 100)) end
	if best then
		Claim(bot, best.cattr)
		if bot._farmCamp ~= best.idx then
			bot._farmCamp = best.idx
			local n = X.Stacks(best.cattr)
			print(string.format('[Farm] %s -> %s camp (%.1f gold/s%s)', bot:GetUnitName(), tostring(best.cattr.type), bestRate, n > 0 and string.format(', stacked x%d', n + 1) or ''))
		end
		return best
	end
	-- Nothing safe: the default choice, but only in our own jungle.
	local own = {}
	for _, entry in ipairs(list) do
		if entry.cattr and entry.cattr.team == GetTeam() then table.insert(own, entry) end
	end
	if #own == 0 then return nil end
	return fallback(bot, own)
end

-- In the laning stage, a core takes a camp of its own jungle between waves
-- (pro carries clear the nearby camp as soon as their wave is dead, then
-- come back for the next one): no enemy lane creeps around, HP over 50%,
-- a safe camp in our jungle within reach, walk + clear in 30 s or less (hits only, spells make it faster). Once
-- taken, the camp is kept for up to 25 s so it gets cleared.
-- The carry from 7:00; mid and offlaner from 8:00 (earlier they kept leaving
-- their lane for 2.5-3.5 gold/s camps and lost lane XP; without it they
-- stood in the laning mode by an empty lane 35-50% of 10-15 min, Sand King
-- and Viper farming 78-92 g/min). The wave coming back calls them back.
-- From the first minutes: a camp between waves when the hero clears it fast
-- (rate and time checks below; 7-8 minutes was a rule, not a measure).
local WAVE_FARM_FROM = { [1] = 2 * 60, [2] = 3 * 60, [3] = 2.5 * 60 }
-- The camp an ally support is pulling: its neutrals fight our wave, half
-- the clear is done for us.
local function BeingPulled(bot, camp)
	if not GetTeamMember then return false end
	for i = 1, 5 do
		local m = GetTeamMember(i)
		local P = m and m ~= bot and m._pull
		if P and P.camp and P.camp.location and (P.state == 'aggro' or P.state == 'drag')
		and Dist(P.camp.location, camp.location) < 300 then return true end
	end
	return false
end
-- Their wave in our lane within reach: lane creeps near our lane front
-- (within 3000 of us). Troll walked to a small camp while a whole wave died
-- under our tower: he had backed off from two heroes, the creeps were 1300+
-- away and "the wave is gone" said go.
local function WaveInReach(bot)
	local ok, lane = pcall(function() return bot:GetAssignedLane() end)
	if bot._laneSwap and DotaTime() < bot._laneSwap.untilT then ok, lane = true, bot._laneSwap.lane end
	local front = ok and lane and GetLaneFrontLocation(GetTeam(), lane, 0)
	if not front or GetUnitToLocationDistance(bot, front) > 3000 then return false end
	for _, c in pairs(GetUnitList(UNIT_LIST_ENEMY_CREEPS)) do
		if c and not c:IsNull() and c:IsAlive() and Dist(c:GetLocation(), front) < 1000 then
			local ok, lane = pcall(function() return c:GetTeam() ~= TEAM_NEUTRAL end)
			if ok and lane then return true end
		end
	end
	return false
end

function X.BetweenWaves(bot, list)
	local pos = J.GetPosition(bot)
	local from = WAVE_FARM_FROM[pos]
	if not from or DotaTime() < from then return nil end
	if not list or #list == 0 then list = AllCamps() end
	if J.GetHP(bot) < (DotaTime() < 7 * 60 and 0.6 or 0.5) then bot._waveCamp = nil return nil end
	local t = DotaTime()
	local w = bot._waveCamp
	if w then
		for _, entry in ipairs(list) do
			if entry.idx == w.idx and entry.cattr then
				NoteEmpty(bot, entry.cattr)
				-- Being cleared (we're at it and its neutrals are alive): keep it
				-- until it's done. WK dropped a half-cleared camp every 25 s for
				-- another one and farmed 165 gold/min in the farm mode.
				local atIt = GetUnitToLocationDistance(bot, entry.cattr.location) < 800
				local alive = false
				if atIt then pcall(function() alive = #bot:GetNearbyNeutralCreeps(800) > 0 end) end
				if not IsEmpty(entry.cattr) and X.IsSafe(bot, entry.cattr) and ((atIt and alive and t - w.t < 60) or (t - w.t < 25 and not WaveInReach(bot))) then
					return entry
				end
			end
		end
	end
	bot._waveCamp = nil
	-- A lost lane (team plan / laning mode set it): the jungle, wave or not.
	local lost = (bot._lostLaneUntil or -math.huge) > DotaTime()
	if not lost and (#bot:GetNearbyLaneCreeps(1300, true) > 0 or WaveInReach(bot)) then return nil end -- the wave is still there
	local best, bestRate
	for _, entry in ipairs(list) do
		local camp = entry.cattr
		if camp and camp.location then NoteEmpty(bot, camp) end
		if camp and camp.location and camp.team == GetTeam() and camp.type ~= 'ancient' and not IsEmpty(camp) and X.IsSafe(bot, camp)
		and not TakenByOther(bot, camp)
		and GetUnitToLocationDistance(bot, camp.location) < (DotaTime() > 10 * 60 and 2500 or 1500) then
			local rate = X.CampRate(bot, camp)
			if BeingPulled(bot, camp) then rate = rate * 1.5 end
			if not X.CanAffordCamp(bot, camp) then rate = 0 end
			local gold = (GOLD[camp.type or 'medium'] or 80) * (1 + DotaTime() / 3600)
			local secs = rate > 0 and gold / rate - 2 or 99 -- walk + clear
			if secs <= (lost and 45 or 30) and rate >= (lost and 2.5 or 3.5) and (not bestRate or rate > bestRate) then best, bestRate = entry, rate end
		end
	end
	if best then
		Claim(bot, best.cattr)
		bot._waveCamp = { idx = best.idx, t = t }
		print(string.format('[Farm] %s clears a %s camp between waves (%.1f gold/s)', bot:GetUnitName(), tostring(best.cattr.type), bestRate))
	end
	return best
end

return X
