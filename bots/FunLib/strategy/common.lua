-- ============================================================================
-- strategy/common.lua
-- Shared constants and helper utilities for aba_strategy submodules.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

-- Official Dota 2 level-based base respawn durations (seconds), halved in Turbo
local RESPAWN_BY_LEVEL = {
	[1] = 12,  [2] = 14,  [3] = 16,  [4] = 18,  [5] = 20,
	[6] = 26,  [7] = 28,  [8] = 30,  [9] = 32,  [10] = 34,
	[11] = 36, [12] = 44, [13] = 46, [14] = 48, [15] = 50,
	[16] = 52, [17] = 54, [18] = 65, [19] = 70, [20] = 75,
	[21] = 80, [22] = 85, [23] = 90, [24] = 95, [25] = 100,
}

-- High-value jungle invasion waypoints (central/main jungle, far from towers)
local RADIANT_JUNGLE_SPOTS = {
	Vector(-1100, -3400, 128), -- Radiant main jungle center
	Vector(-4200,  -400, 128), -- Radiant triangle / ancients
	Vector( 1600, -4500, 128), -- Radiant safe-lane jungle
}
local DIRE_JUNGLE_SPOTS = {
	Vector( 1000,  3400, 128), -- Dire main jungle center
	Vector( 4100,   400, 128), -- Dire triangle / ancients
	Vector(-1600,  4500, 128), -- Dire safe-lane jungle
}

local LANE_TOWER_SLOTS = {
	[LANE_TOP] = { TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3 },
	[LANE_MID] = { TOWER_MID_1, TOWER_MID_2, TOWER_MID_3 },
	[LANE_BOT] = { TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3 },
}

local LANE_RAX_SLOTS = {
	[LANE_TOP] = { BARRACKS_TOP_MELEE, BARRACKS_TOP_RANGED },
	[LANE_MID] = { BARRACKS_MID_MELEE, BARRACKS_MID_RANGED },
	[LANE_BOT] = { BARRACKS_BOT_MELEE, BARRACKS_BOT_RANGED },
}

-- Exact 7.42 VPK single-Tormentor corners (Day = Bot-Right, Night = Top-Left)
-- Team-specific approach staging points keep Radiant & Dire staging on their own side before spawn
local TORMENTOR_DAY_LOC          = Vector( 7744, -6208,  64)
local TORMENTOR_DAY_WAIT_RADIANT = Vector( 6200, -6200, 128)
local TORMENTOR_DAY_WAIT_DIRE    = Vector( 7150, -5200, 128)
local TORMENTOR_NIGHT_LOC        = Vector(-7680,  6336, 128)
local TORMENTOR_NIGHT_WAIT_RADIANT = Vector(-7150,  5250, 128)
local TORMENTOR_NIGHT_WAIT_DIRE    = Vector(-6150,  6250, 128)

function M.Init(State)
	local common = {
		RESPAWN_BY_LEVEL = RESPAWN_BY_LEVEL,
		RADIANT_JUNGLE_SPOTS = RADIANT_JUNGLE_SPOTS,
		DIRE_JUNGLE_SPOTS = DIRE_JUNGLE_SPOTS,
		LANE_TOWER_SLOTS = LANE_TOWER_SLOTS,
		LANE_RAX_SLOTS = LANE_RAX_SLOTS,
		TORMENTOR_DAY_LOC = TORMENTOR_DAY_LOC,
		TORMENTOR_DAY_WAIT_RADIANT = TORMENTOR_DAY_WAIT_RADIANT,
		TORMENTOR_DAY_WAIT_DIRE = TORMENTOR_DAY_WAIT_DIRE,
		TORMENTOR_NIGHT_LOC = TORMENTOR_NIGHT_LOC,
		TORMENTOR_NIGHT_WAIT_RADIANT = TORMENTOR_NIGHT_WAIT_RADIANT,
		TORMENTOR_NIGHT_WAIT_DIRE = TORMENTOR_NIGHT_WAIT_DIRE,
	}

	local function IsTurbo()
		return GetGameMode() == 23
	end

	local function ClampNum(v, lo, hi)
		if v < lo then return lo end
		if v > hi then return hi end
		return v
	end

	local function EstimateRespawnDuration(level, fullOverride)
		if fullOverride ~= nil and fullOverride > 0 then
			return fullOverride
		end
		local lv = math.max(1, math.min(25, math.floor(level or 1)))
		local base = RESPAWN_BY_LEVEL[lv] or 100
		if IsTurbo() then
			return math.max(6, base * 0.5)
		end
		return base
	end

	local function GetInventoryCost(unit)
		if unit == nil or unit:IsNull() then return 0 end
		if unit:GetTeam() ~= GetTeam() and not unit:CanBeSeen() then return 0 end
		local total = 0
		for slot = 0, 8 do
			local item = unit:GetItemInSlot(slot)
			if item ~= nil then
				local name = item:GetName()
				if name ~= nil then
					total = total + (GetItemCost(name) or 0)
				end
			end
		end
		if unit:HasModifier('modifier_item_ultimate_scepter_consumed') then
			total = total + 5800
		elseif unit:HasModifier('modifier_item_ultimate_scepter_consumed_alchemist') then
			total = total + 4200
		end
		if unit:HasModifier('modifier_item_aghanims_shard') then total = total + 1400 end
		if unit:HasModifier('modifier_item_moon_shard_consumed') then total = total + 4000 end
		return total
	end

	local function UnitHasBootsOfTravel(unit)
		if unit == nil or unit:IsNull() then return false end
		for slot = 0, 5 do
			local item = unit:GetItemInSlot(slot)
			if item ~= nil then
				local n = item:GetName()
				if n == 'item_travel_boots' or n == 'item_travel_boots_2' then
					return true
				end
			end
		end
		return false
	end

	local function UnitCanTeleportSoon(unit)
		if unit == nil or unit:IsNull() or not unit:IsAlive() then return false end
		local tp = unit:GetItemInSlot(15)
		if tp ~= nil and (tp:GetCooldownTimeRemaining() or 999) <= 3.0 and (tp:GetCurrentCharges() == nil or tp:GetCurrentCharges() > 0) then
			return true
		end
		for slot = 0, 5 do
			local item = unit:GetItemInSlot(slot)
			if item ~= nil then
				local n = item:GetName()
				if (n == 'item_travel_boots' or n == 'item_travel_boots_2')
				and (item:GetCooldownTimeRemaining() or 999) <= 3.0 then
					return true
				end
			end
		end
		local uName = unit:GetUnitName()
		if uName == 'npc_dota_hero_furion' then
			local ab = unit:GetAbilityByName('furion_teleportation')
			if ab ~= nil and ab:IsTrained() and (ab:GetCooldownTimeRemaining() or 999) <= 3.0 then
				return true
			end
		elseif uName == 'npc_dota_hero_tinker' then
			local ab = unit:GetAbilityByName('tinker_keen_teleport')
			if ab ~= nil and ab:IsTrained() and (ab:GetCooldownTimeRemaining() or 999) <= 3.0 then
				return true
			end
		end
		return false
	end

	local function GetLaneDisplayName(lane)
		if lane == LANE_TOP then return Localization.Get('lane_top') or 'top' end
		if lane == LANE_MID then return Localization.Get('lane_mid') or 'mid' end
		if lane == LANE_BOT then return Localization.Get('lane_bot') or 'bot' end
		return Localization.Get('lane_mid') or 'mid'
	end

	local TOWER_SLOT_META = {
		[TOWER_TOP_1] = { lane = LANE_TOP, tier = 1 },
		[TOWER_TOP_2] = { lane = LANE_TOP, tier = 2 },
		[TOWER_TOP_3] = { lane = LANE_TOP, tier = 3 },
		[TOWER_MID_1] = { lane = LANE_MID, tier = 1 },
		[TOWER_MID_2] = { lane = LANE_MID, tier = 2 },
		[TOWER_MID_3] = { lane = LANE_MID, tier = 3 },
		[TOWER_BOT_1] = { lane = LANE_BOT, tier = 1 },
		[TOWER_BOT_2] = { lane = LANE_BOT, tier = 2 },
		[TOWER_BOT_3] = { lane = LANE_BOT, tier = 3 },
	}

	-- Format an exact standing tower name (e.g. "上路2塔" / "mid lane Tier 1 tower") without censored chars.
	local function GetTowerDisplayName(slot)
		local meta = slot and TOWER_SLOT_META[slot] or nil
		if meta ~= nil then
			local fmt = Localization.Get('say_tower_lane_tier') or "%s%d塔"
			return string.format(fmt, GetLaneDisplayName(meta.lane), meta.tier)
		end
		if slot == TOWER_BASE_1 or slot == TOWER_BASE_2 then
			return Localization.Get('tower_base') or "基地门牙塔"
		end
		return Localization.Get('tower_ancient') or "己方基地"
	end

	local function FormatShortHeroName(unit)
		if unit == nil or unit:IsNull() or not unit.GetUnitName then return nil end
		local raw = unit:GetUnitName()
		if type(raw) ~= "string" then return nil end
		local stripped = string.gsub(raw, "^npc_dota_hero_", "")
		stripped = string.gsub(stripped, "_", " ")
		stripped = string.gsub(stripped, "(%a)([%w]*)", function(first, rest)
			return string.upper(first) .. rest
		end)
		return (#stripped > 0) and stripped or nil
	end

	-- Format 1..5 specific players (e.g. missing humans) with exact position number + hero name,
	-- supporting 0..5 human players in a match cleanly in every locale (e.g. "1号位(Juggernaut)、3号位(Axe)").
	local function FormatPositionPlayers(alliesList)
		if alliesList == nil or #alliesList == 0 then
			return Localization.Get('team_allies_fallback') or "allies"
		end
		local sorted = {}
		for i = 1, #alliesList do
			sorted[i] = alliesList[i]
		end
		table.sort(sorted, function(x, y)
			local px, py = x.pos or 9, y.pos or 9
			if px ~= py then return px < py end
			return (x.pid or 0) < (y.pid or 0)
		end)
		local posFmt = Localization.Get('pos_label_fmt') or "Pos %d"
		local sep = Localization.Get('list_sep') or ", "
		local parts = {}
		for i = 1, #sorted do
			local a = sorted[i]
			local posStr = string.format(posFmt, a.pos or 3)
			local heroName = FormatShortHeroName(a.unit)
			if heroName ~= nil then
				parts[#parts + 1] = posStr .. "(" .. heroName .. ")"
			else
				parts[#parts + 1] = posStr
			end
		end
		return table.concat(parts, sep)
	end

	local function GetFirstAliveAllyBot()
		for _, ally in pairs(State.allies) do
			if ally.alive and not ally.isHuman and ally.unit ~= nil and not ally.unit:IsNull() then
				return ally.unit
			end
		end
		return nil
	end

	local function SendTeamChatOnce(bot, cooldownKey, msg, cooldownSec)
		if bot == nil or not msg or #msg == 0 then return false end
		local gt = GameTime()
		local last = State.chatCooldown[cooldownKey] or -999
		if gt - last < (cooldownSec or 30) then return false end
		State.chatCooldown[cooldownKey] = gt
		pcall(bot.ActionImmediate_Chat, bot, msg, false)
		return true
	end

	-- Detects a brand-new normal human ping near any location in `locations` within `radius`.
	-- IMPORTANT: Dota 2's `GetMostRecentPing().time` is in `GameTime()`, NOT `DotaTime()`!
	-- Strictly deduplicates via `ping.time > lastHandledPingTime` so each ping fires exactly once.
	local function DetectNewHumanPingNear(locations, radius, lastHandledPingTime)
		local gt = GameTime()
		local bestMember, bestPing = nil, nil
		local bestTime = lastHandledPingTime or -1
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() and not m:IsBot() then
				local ping = m:GetMostRecentPing()
				if ping ~= nil and ping.normal_ping and ping.location ~= nil and ping.time ~= nil and ping.time > 0 then
					if ping.time > bestTime and (gt - ping.time) >= -0.5 and (gt - ping.time) <= 6.0 then
						for j = 1, #locations do
							local loc = locations[j]
							if loc ~= nil and J.GetDistance(ping.location, loc) <= radius then
								bestTime = ping.time
								bestMember = m
								bestPing = ping
								break
							end
						end
					end
				end
			end
		end
		return bestMember, bestPing
	end

	local function TrackRespawn(pid, alive, level, unitFullRespawn)
		local now = DotaTime()
		local prevAlive = State.wasAlive[pid]
		if alive then
			State.wasAlive[pid] = true
			State.deathTime[pid] = nil
			State.fullRespawn[pid] = nil
			return 0
		end
		if prevAlive == true then
			State.deathCount[pid] = (State.deathCount[pid] or 0) + 1
		end
		if prevAlive == nil or prevAlive == true or State.deathTime[pid] == nil then
			State.deathTime[pid] = now
			State.fullRespawn[pid] = EstimateRespawnDuration(level, unitFullRespawn)
		elseif unitFullRespawn ~= nil and unitFullRespawn > 0 and (State.fullRespawn[pid] == nil or unitFullRespawn > State.fullRespawn[pid]) then
			State.fullRespawn[pid] = unitFullRespawn
		end
		State.wasAlive[pid] = false
		local elapsed = math.max(0, now - (State.deathTime[pid] or now))
		local full = State.fullRespawn[pid] or EstimateRespawnDuration(level, unitFullRespawn)
		return math.max(0, full - elapsed)
	end

	local function RecordBotHpSample(pid, curHp, now)
		if pid == nil or curHp == nil then return end
		local hist = State.hpSamples[pid]
		if hist == nil then
			hist = {}
			State.hpSamples[pid] = hist
		end
		local n = #hist
		if n == 0 or (now - hist[n].t) >= 0.25 then
			hist[n + 1] = { t = now, hp = curHp }
			-- Trim samples older than 2.6s (keep O(1) small array)
			while #hist > 12 or (#hist > 2 and (now - hist[1].t) > 2.6) do
				table.remove(hist, 1)
			end
		end
	end

	common.TOWER_SLOT_META = TOWER_SLOT_META
	common.IsTurbo = IsTurbo
	common.ClampNum = ClampNum
	common.EstimateRespawnDuration = EstimateRespawnDuration
	common.GetInventoryCost = GetInventoryCost
	common.UnitHasBootsOfTravel = UnitHasBootsOfTravel
	common.UnitCanTeleportSoon = UnitCanTeleportSoon
	common.GetLaneDisplayName = GetLaneDisplayName
	common.GetTowerDisplayName = GetTowerDisplayName
	common.FormatShortHeroName = FormatShortHeroName
	common.FormatPositionPlayers = FormatPositionPlayers
	common.GetFirstAliveAllyBot = GetFirstAliveAllyBot
	common.SendTeamChatOnce = SendTeamChatOnce
	common.DetectNewHumanPingNear = DetectNewHumanPingNear
	common.TrackRespawn = TrackRespawn
	common.RecordBotHpSample = RecordBotHpSample

	return common
end

return M
