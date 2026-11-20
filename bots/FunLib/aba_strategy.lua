-- ============================================================================
-- aba_strategy.lua
-- Shared team-level macro decision engine for Open Hyper AI:
--   1. Live ally/enemy net worth & remaining respawn tracker (Bot VM legal)
--   2. Push timeline (14m T1 / 20m T2; Turbo 10m / 14m)
--   3. High-ground siege economic gate:
--        a = sum(alive ally NW) + sum(dead ally NW w/ BoT & revive < 10s * (10-r)/10)
--        b = sum(alive enemy NW) + sum(dead enemy NW w/ revive < 15s * (15-r)/15)
--        allow high-ground push iff a > b + 5000 (or enemy team wiped)
--   4. Tower defense economics, proportional force allocation, human chat
--      callouts, and Glyph conservation (T1 n=2000, T2 n=5000, T3+ n=+inf)
--   5. Coordinated 2-3 hero gank & enemy-jungle invasion squad planner
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local S = {}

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

-- Shared per-team VM state
local State = {
	lastTrackerUpdate = -100,
	allies = {},        -- [pid] = { pid, unit, nw, alive, reviveTime, hasBoT, canTP, isHuman, pos }
	enemies = {},       -- [pid] = { pid, nw, alive, reviveTime, lastNWTime, lastLoc, lastSeenAgo, level }
	deathTime = {},     -- [pid] = DotaTime() when alive -> false
	wasAlive = {},      -- [pid] = bool
	fullRespawn = {},   -- [pid] = seconds

	lastHGUpdate = -100,
	hgCache = nil,

	lastDefendEval = {}, -- [lane] = { t, result }
	chatCooldown = {},   -- [key] = lastGameTime
	undefendable = {},   -- [lane] = { untilTime, tower }
	assignedDefenders = {}, -- [pid] = { lane, untilTime }

	gankPlan = nil,      -- { kind, targetPid, targetLoc, squad = { [pid]=true }, squadList, createdAt, expiresAt, targetNW, squadNW }
	lastGankPlanEval = -100,
	lastJungleInvadeAt = -999,
}

local function IsTurbo()
	return GetGameMode() == 23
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
	local total = 0
	for slot = 0, 8 do
		local item = unit:GetItemInSlot(slot)
		if item ~= nil then
			total = total + (GetItemCost(item:GetName()) or 0)
		end
	end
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
	-- Check TP scroll in slot 15
	local tp = unit:GetItemInSlot(15)
	if tp ~= nil and (tp:GetCooldownTimeRemaining() or 999) <= 3.0 and (tp:GetCurrentCharges() == nil or tp:GetCurrentCharges() > 0) then
		return true
	end
	-- Check Boots of Travel in active inventory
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
	-- Check global mobility spells
	local uName = unit:GetUnitName()
	if uName == 'npc_dota_hero_furion' then
		local ab = unit:GetAbilityByName('furion_teleportation')
		if ab ~= nil and ab:IsTrained() and ab:GetCooldownTimeRemaining() <= 3.0 then
			return true
		end
	elseif uName == 'npc_dota_hero_tinker' then
		local ab = unit:GetAbilityByName('tinker_keen_teleport')
		if ab ~= nil and ab:IsTrained() and ab:GetCooldownTimeRemaining() <= 3.0 then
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

local function SendTeamChatOnce(bot, cooldownKey, msg, cooldownSec)
	if bot == nil or not msg or #msg == 0 then return false end
	local gt = GameTime()
	local last = State.chatCooldown[cooldownKey] or -999
	if gt - last < (cooldownSec or 30) then return false end
	State.chatCooldown[cooldownKey] = gt
	pcall(bot.ActionImmediate_Chat, bot, msg, false)
	return true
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

-- ============================================================================
-- 1. Live Economy & Respawn Tracker (cached every 0.5s)
-- ============================================================================
function S.UpdateTracker()
	local now = DotaTime()
	if now - State.lastTrackerUpdate < 0.5 then
		return State
	end
	State.lastTrackerUpdate = now

	local myTeam = GetTeam()
	local enemyTeam = GetOpposingTeam()
	local turbo = IsTurbo()

	-- Allies (match exact handles by PlayerID so order never desyncs)
	local memberByPid = {}
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m ~= nil and not m:IsNull() then
			local mPid = m:GetPlayerID()
			if mPid ~= nil then
				memberByPid[mPid] = m
			end
		end
	end

	local allyPlayers = GetTeamPlayers(myTeam) or {}
	for i = 1, #allyPlayers do
		local pid = allyPlayers[i]
		local member = (pid ~= nil and memberByPid[pid]) or GetTeamMember(i)
		if member ~= nil and not member:IsNull() then
			pid = member:GetPlayerID()
			local alive = member:IsAlive()
			local nw = (member.GetNetWorth and member:GetNetWorth()) or 0
			local invCost = GetInventoryCost(member)
			if invCost > nw then nw = invCost end
			local fullRespawn = (not alive and member.GetRespawnTime) and member:GetRespawnTime() or nil
			local reviveTime = TrackRespawn(pid, alive, member:GetLevel(), fullRespawn)

			State.allies[pid] = {
				pid = pid,
				unit = member,
				nw = nw,
				alive = alive,
				reviveTime = reviveTime,
				hasBoT = UnitHasBootsOfTravel(member),
				canTP = UnitCanTeleportSoon(member),
				isHuman = not member:IsBot(),
				pos = J.GetPosition(member),
				loc = member:GetLocation(),
				hp = J.GetHP(member),
				mp = J.GetMP(member),
			}
		elseif pid ~= nil then
			local alive = IsHeroAlive(pid)
			local level = GetHeroLevel(pid) or 1
			local reviveTime = TrackRespawn(pid, alive, level, nil)
			local prev = State.allies[pid]
			State.allies[pid] = {
				pid = pid,
				unit = nil,
				nw = prev and prev.nw or (1000 + level * 650),
				alive = alive,
				reviveTime = reviveTime,
				hasBoT = prev and prev.hasBoT or false,
				canTP = false,
				isHuman = not IsPlayerBot(pid),
				pos = prev and prev.pos or 3,
				loc = nil,
				hp = alive and 1.0 or 0,
				mp = alive and 1.0 or 0,
			}
		end
	end

	-- Visible enemies: refresh exact NW / inventory cost
	local visibleEnemies = {}
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and not enemy:HasModifier('modifier_arc_warden_tempest_double')
		and not string.find(enemy:GetUnitName(), 'lone_druid_bear')
		and not J.IsMeepoClone(enemy)
		then
			local pid = enemy:GetPlayerID()
			if pid ~= nil then
				visibleEnemies[pid] = enemy
			end
		end
	end

	local enemyPlayers = GetTeamPlayers(enemyTeam) or {}
	for _, pid in ipairs(enemyPlayers) do
		local alive = IsHeroAlive(pid)
		local level = GetHeroLevel(pid) or 1
		local reviveTime = TrackRespawn(pid, alive, level, nil)
		local prev = State.enemies[pid]
		local lastSeenNW = prev and prev.lastSeenNW or (900 + level * 650)
		local lastNWTime = prev and prev.lastNWTime or now
		local nw = lastSeenNW

		local vis = visibleEnemies[pid]
		if vis ~= nil then
			local directNW = (vis.GetNetWorth and vis:GetNetWorth()) or 0
			local invCost = GetInventoryCost(vis)
			local measured = math.max(directNW, invCost)
			if measured > 0 then
				lastSeenNW = measured
				nw = measured
				lastNWTime = now
			end
		else
			-- Non-compounding fog growth estimate from lastSeenNW (capped at 90s drift)
			local dtFog = math.max(0, now - lastNWTime)
			local baseline = 900 + level * 700
			if lastSeenNW < baseline then lastSeenNW = baseline end
			local fogBonus = 0
			if alive and dtFog > 5 then
				local gps = turbo and 12 or 6
				fogBonus = math.min(dtFog, 90) * gps
			end
			nw = lastSeenNW + fogBonus
		end

		local lastLoc = nil
		local lastSeenAgo = 999
		if vis ~= nil then
			lastLoc = vis:GetLocation()
			lastSeenAgo = 0
		else
			local info = GetHeroLastSeenInfo(pid)
			if info ~= nil and info[1] ~= nil then
				local locCandidate = info[1].location
				if locCandidate ~= nil and (locCandidate.x ~= 0 or locCandidate.y ~= 0) then
					lastLoc = locCandidate
					lastSeenAgo = info[1].time_since_seen or 999
				end
			end
		end

		State.enemies[pid] = {
			pid = pid,
			unit = vis,
			nw = nw,
			lastSeenNW = lastSeenNW,
			alive = alive,
			reviveTime = reviveTime,
			lastNWTime = lastNWTime,
			lastLoc = lastLoc,
			lastSeenAgo = lastSeenAgo,
			level = level,
		}
	end

	return State
end

-- ============================================================================
-- 2. Push Timeline (14m T1 / 20m T2; Turbo 10m / 14m)
-- ============================================================================
function S.GetPushTimelineState()
	local now = DotaTime()
	local turbo = IsTurbo()
	local t1Deadline = turbo and (10 * 60) or (14 * 60)
	local t2Deadline = turbo and (14 * 60) or (20 * 60)
	local enemyTeam = GetOpposingTeam()

	local t1Standing = {
		[LANE_TOP] = GetTower(enemyTeam, TOWER_TOP_1) ~= nil,
		[LANE_MID] = GetTower(enemyTeam, TOWER_MID_1) ~= nil,
		[LANE_BOT] = GetTower(enemyTeam, TOWER_BOT_1) ~= nil,
	}
	local t2Standing = {
		[LANE_TOP] = GetTower(enemyTeam, TOWER_TOP_2) ~= nil,
		[LANE_MID] = GetTower(enemyTeam, TOWER_MID_2) ~= nil,
		[LANE_BOT] = GetTower(enemyTeam, TOWER_BOT_2) ~= nil,
	}

	local anyT1 = t1Standing[LANE_TOP] or t1Standing[LANE_MID] or t1Standing[LANE_BOT]
	local anyT2 = t2Standing[LANE_TOP] or t2Standing[LANE_MID] or t2Standing[LANE_BOT]

	return {
		isTurbo = turbo,
		t1Deadline = t1Deadline,
		t2Deadline = t2Deadline,
		t1Standing = t1Standing,
		t2Standing = t2Standing,
		anyT1 = anyT1,
		anyT2 = anyT2,
		pushT1Now = (now >= t1Deadline) and anyT1,
		pushT2Now = (now >= t2Deadline) and anyT2,
	}
end

-- ============================================================================
-- 3. High-Ground Siege Net Worth Gate (a > b + 5000)
-- ============================================================================
function S.EvaluateHighGroundPush()
	local now = DotaTime()
	if State.hgCache ~= nil and (now - State.lastHGUpdate) < 0.5 then
		return State.hgCache
	end
	State.lastHGUpdate = now
	S.UpdateTracker()

	local a = 0
	local b = 0
	local aliveAllies = 0
	local aliveEnemies = 0

	for _, ally in pairs(State.allies) do
		if ally.alive then
			a = a + ally.nw
			aliveAllies = aliveAllies + 1
		elseif ally.hasBoT and ally.reviveTime < 10.0 then
			-- Dead ally with Boots of Travel reviving in <10s can TP directly onto creeps
			a = a + ally.nw * ((10.0 - ally.reviveTime) / 10.0)
		end
	end

	for _, enemy in pairs(State.enemies) do
		if enemy.alive then
			b = b + enemy.nw
			aliveEnemies = aliveEnemies + 1
		elseif enemy.reviveTime < 15.0 then
			-- Dead enemy reviving in <15s spawns right inside their base to defend HG
			b = b + enemy.nw * ((15.0 - enemy.reviveTime) / 15.0)
		end
	end

	local lead = a - b
	local allowed = (lead > 5000) or (b == 0 and aliveAllies >= 2)

	State.hgCache = {
		allowed = allowed,
		allyPower = math.floor(a),
		enemyPower = math.floor(b),
		lead = math.floor(lead),
		aliveAllies = aliveAllies,
		aliveEnemies = aliveEnemies,
	}
	return State.hgCache
end

-- ============================================================================
-- 4. Tower Defense Economics, Proportional Allocation & Human Callout
-- ============================================================================
local function GetEnemyAttackersNear(loc, radius)
	local attackers = {}
	local attackerNW = 0
	local seen = {}

	for pid, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 6.0 then
			if J.GetDistance(enemy.lastLoc, loc) <= radius then
				seen[pid] = true
				attackers[#attackers + 1] = enemy
				attackerNW = attackerNW + enemy.nw
			end
		end
	end

	-- Include incoming enemy TPs near the building
	local enemyTeamIds = {}
	for _, pid in ipairs(GetTeamPlayers(GetOpposingTeam()) or {}) do
		enemyTeamIds[pid] = true
	end
	for _, tp in ipairs(GetIncomingTeleports() or {}) do
		if tp ~= nil and enemyTeamIds[tp.playerid] and not seen[tp.playerid] then
			if J.GetDistance(tp.location, loc) <= radius + 400 then
				local enemy = State.enemies[tp.playerid]
				if enemy ~= nil then
					seen[tp.playerid] = true
					attackers[#attackers + 1] = enemy
					attackerNW = attackerNW + enemy.nw
				end
			end
		end
	end

	return attackers, attackerNW
end

function S.EvaluateTowerDefense(bot, lane, building, tier)
	S.UpdateTracker()
	if bot == nil or building == nil or building:IsNull() then
		return { decision = "none", assigned = false, desire = 0 }
	end

	local now = DotaTime()
	local cached = State.lastDefendEval[lane]
	local eval = nil
	if cached ~= nil and (now - cached.t) < 0.45 and cached.building == building then
		eval = cached.eval
	else
		local loc = building:GetLocation()
		local attackers, attackerNW = GetEnemyAttackersNear(loc, 2200)
		local attackerCount = #attackers

		if attackerCount == 0 then
			eval = {
				decision = "no_heroes",
				attackerCount = 0,
				attackerNW = 0,
				assignedIds = {},
				undefendable = false,
				needHuman = false,
			}
		else
			-- Gather allies who can respond (already close <= 3000u, TP/BoT ready, or TPing in)
			local incomingAllyTp = {}
			local myTeamIds = {}
			for _, pid in ipairs(GetTeamPlayers(GetTeam()) or {}) do
				myTeamIds[pid] = true
			end
			for _, tp in ipairs(GetIncomingTeleports() or {}) do
				if tp ~= nil and myTeamIds[tp.playerid] and J.GetDistance(tp.location, loc) <= 2800 then
					incomingAllyTp[tp.playerid] = true
				end
			end

			local botResponders = {}
			local humanResponders = {}
			local botRespondNW = 0
			local humanRespondNW = 0
			local humanAlreadyThere = false

			for pid, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil then
					local dist = J.GetDistance(ally.loc, loc)
					local isClose = dist <= 3000
					local isTPing = incomingAllyTp[pid] == true
					local canReach = isClose or isTPing or ally.canTP or (tier >= 3)
					if canReach then
						local entry = {
							pid = pid,
							ally = ally,
							dist = dist,
							isClose = isClose,
							isTPing = isTPing,
						}
						if ally.isHuman then
							humanResponders[#humanResponders + 1] = entry
							humanRespondNW = humanRespondNW + ally.nw
							if dist <= 2800 or isTPing then
								humanAlreadyThere = true
							end
						else
							botResponders[#botResponders + 1] = entry
							botRespondNW = botRespondNW + ally.nw
						end
					end
				end
			end

			local totalRespondNW = botRespondNW + humanRespondNW
			-- Tower home-turf advantage n: T1=2000, T2=5000, T3+=+inf (always defend)
			local towerAdvantage = (tier == 1 and 2000) or (tier == 2 and 5000) or math.huge

			-- Case 1: T1/T2 undefendable even with all responders (including human)
			if tier <= 2 and (totalRespondNW + towerAdvantage < attackerNW) then
				State.undefendable[lane] = { untilTime = now + 14.0, tower = building }
				J.Utils.GameStates = J.Utils.GameStates or {}
				J.Utils.GameStates.undefendableTowers = State.undefendable

				local laneName = GetLaneDisplayName(lane)
				local fmt = Localization.Get('say_defend_give_up')
				if fmt then
					SendTeamChatOnce(bot, 'defend_give_up_' .. tostring(lane), string.format(fmt, laneName), 40)
				end

				eval = {
					decision = "give_up",
					attackerCount = attackerCount,
					attackerNW = attackerNW,
					totalRespondNW = totalRespondNW,
					botRespondNW = botRespondNW,
					assignedIds = {},
					undefendable = true,
					needHuman = false,
				}
			else
				State.undefendable[lane] = nil
				J.Utils.GameStates = J.Utils.GameStates or {}
				J.Utils.GameStates.undefendableTowers = State.undefendable

				local needHuman = (#humanResponders > 0) and (not humanAlreadyThere) and (
					(tier <= 2 and (botRespondNW + towerAdvantage < attackerNW))
					or (tier >= 3 and (botRespondNW < attackerNW))
				)

				if needHuman then
					local laneName = GetLaneDisplayName(lane)
					local fmt = Localization.Get('say_defend_need_human')
					if fmt then
						if SendTeamChatOnce(bot, 'defend_need_human_' .. tostring(lane), string.format(fmt, laneName), 25) then
							pcall(bot.ActionImmediate_Ping, bot, loc.x, loc.y, false)
						end
					end
				end

				local assignedIds = {}

				if tier >= 3 then
					-- T3 / Barracks / T4 / Ancient: ALL alive bots must defend!
					for _, r in ipairs(botResponders) do
						assignedIds[r.pid] = true
						State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
					end
					eval = {
						decision = "must_defend",
						attackerCount = attackerCount,
						attackerNW = attackerNW,
						totalRespondNW = totalRespondNW,
						botRespondNW = botRespondNW,
						assignedIds = assignedIds,
						undefendable = false,
						needHuman = needHuman,
					}
				elseif attackerCount <= 2 then
					-- Single or dual enemy push on T1/T2: proportional force allocation!
					-- Prefer already-close heroes and supports first; keep other jungle cores farming.
					table.sort(botResponders, function(x, y)
						local sx = x.dist + ((x.ally.pos <= 2 and not x.isClose) and 2200 or 0)
						local sy = y.dist + ((y.ally.pos <= 2 and not y.isClose) and 2200 or 0)
						return sx < sy
					end)

					local assignedNW = humanAlreadyThere and humanRespondNW or 0
					local assignedCount = humanAlreadyThere and #humanResponders or 0
					for _, r in ipairs(botResponders) do
						if assignedNW + towerAdvantage < attackerNW or assignedCount < attackerCount then
							assignedIds[r.pid] = true
							assignedNW = assignedNW + r.ally.nw
							assignedCount = assignedCount + 1
							State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
						end
					end

					-- If bots alone still can't beat attackerNW and human hasn't arrived yet:
					-- don't feed 1-by-1 into a fed solo/duo pusher on T1/T2
					local waitHuman = needHuman and (not humanAlreadyThere) and (botRespondNW + towerAdvantage < attackerNW)
					eval = {
						decision = waitHuman and "wait_human" or "defend_proportional",
						attackerCount = attackerCount,
						attackerNW = attackerNW,
						totalRespondNW = totalRespondNW,
						botRespondNW = botRespondNW,
						assignedIds = assignedIds,
						undefendable = false,
						needHuman = needHuman,
					}
				else
					-- Group push (3+ enemies) on T1/T2 that is defendable: rally responders
					local waitHuman = needHuman and (not humanAlreadyThere) and (botRespondNW + towerAdvantage < attackerNW)
					if not waitHuman then
						for _, r in ipairs(botResponders) do
							assignedIds[r.pid] = true
							State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
						end
					end
					eval = {
						decision = waitHuman and "wait_human" or "defend_group",
						attackerCount = attackerCount,
						attackerNW = attackerNW,
						totalRespondNW = totalRespondNW,
						botRespondNW = botRespondNW,
						assignedIds = assignedIds,
						undefendable = false,
						needHuman = needHuman,
					}
				end
			end
		end

		State.lastDefendEval[lane] = { t = now, building = building, eval = eval }
	end

	local pid = bot:GetPlayerID()
	local isAssigned = eval.assignedIds ~= nil and eval.assignedIds[pid] == true
	local desire = 0
	if eval.decision == "must_defend" then
		desire = 0.96
	elseif eval.decision == "defend_group" and isAssigned then
		desire = 0.86
	elseif eval.decision == "defend_proportional" and isAssigned then
		desire = 0.80
	elseif eval.decision == "wait_human" then
		desire = 0
	end

	return {
		decision = eval.decision,
		assigned = isAssigned,
		desire = desire,
		attackerCount = eval.attackerCount or 0,
		attackerNW = eval.attackerNW or 0,
		undefendable = eval.undefendable == true,
		needHuman = eval.needHuman == true,
	}
end

function S.IsTowerUndefendable(tower)
	if tower == nil or tower:IsNull() then return false end
	local now = DotaTime()
	for lane, entry in pairs(State.undefendable) do
		if entry ~= nil and entry.untilTime ~= nil and now <= entry.untilTime then
			if entry.tower == tower then
				return true
			end
		end
	end
	return false
end

function S.IsAssignedDefender(bot)
	if bot == nil then return false end
	local pid = bot:GetPlayerID()
	local entry = State.assignedDefenders[pid]
	return entry ~= nil and DotaTime() <= (entry.untilTime or -1)
end

-- ============================================================================
-- 5. Coordinated 2-3 Hero Gank & Enemy Jungle Invasion Squad
-- ============================================================================
local function CountOtherEnemiesNear(targetPid, loc, radius)
	local c = 0
	for pid, enemy in pairs(State.enemies) do
		if pid ~= targetPid and enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 12.0 then
			if J.GetDistance(enemy.lastLoc, loc) <= radius then
				c = c + 1
			end
		end
	end
	return c
end

local function RefreshGankPlan(bot)
	local now = DotaTime()
	if now - State.lastGankPlanEval < 1.5 then
		return State.gankPlan
	end
	State.lastGankPlanEval = now
	S.UpdateTracker()

	local turbo = IsTurbo()
	local minGankTime = turbo and (5.5 * 60) or (8 * 60)
	if now < minGankTime then
		State.gankPlan = nil
		return nil
	end

	-- Pause ganking if our base/high ground is under attack
	local myTeam = GetTeam()
	local ourAncient = GetAncient(myTeam)
	local enemyAncient = GetAncient(GetOpposingTeam())
	if ourAncient == nil or enemyAncient == nil then
		State.gankPlan = nil
		return nil
	end
	if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
	or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2800) >= 1 then
		State.gankPlan = nil
		return nil
	end

	-- Revalidate existing active plan
	local plan = State.gankPlan
	if plan ~= nil then
		if now > plan.expiresAt then
			plan = nil
		elseif plan.kind == "hunt_hero" then
			local target = State.enemies[plan.targetPid]
			if target == nil or not target.alive or target.lastLoc == nil or target.lastSeenAgo > 12.0 then
				plan = nil
			elseif CountOtherEnemiesNear(plan.targetPid, target.lastLoc, 1800) >= 3 then
				-- Target grouped up with whole enemy team -> abort gank (push/group counters gank!)
				plan = nil
			else
				plan.targetLoc = target.lastLoc
			end
		elseif plan.kind == "invade_jungle" then
			-- If a squad member reached the jungle waypoint and saw nobody, finish sweep
			local reachedCount = 0
			for _, pid in ipairs(plan.squadList) do
				local ally = State.allies[pid]
				if ally ~= nil and ally.alive and ally.loc ~= nil then
					if J.GetDistance(ally.loc, plan.targetLoc) <= 500 then
						reachedCount = reachedCount + 1
					end
				end
			end
			if reachedCount >= 1 and (now - plan.createdAt) >= 8.0 then
				plan = nil
			end
		end
		if plan ~= nil then
			State.gankPlan = plan
			return plan
		end
	end

	-- Try Priority A: Visible / recently seen isolated high-NW farmer
	local bestTarget = nil
	local bestScore = -1
	for pid, enemy in pairs(State.enemies) do
		if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
			local distToEnemyBase = J.GetDistance(enemy.lastLoc, enemyAncient:GetLocation())
			if distToEnemyBase > 3600 then
				local nearbyEnemyAllies = CountOtherEnemiesNear(pid, enemy.lastLoc, 2000)
				if nearbyEnemyAllies <= 1 then
					-- Prefer richer, more isolated targets
					local score = enemy.nw * (nearbyEnemyAllies == 0 and 1.35 or 0.9)
					if score > bestScore then
						bestScore = score
						bestTarget = enemy
					end
				end
			end
		end
	end

	local targetLoc = nil
	local targetPid = nil
	local targetNW = 0
	local planKind = nil

	if bestTarget ~= nil then
		planKind = "hunt_hero"
		targetLoc = bestTarget.lastLoc
		targetPid = bestTarget.pid
		targetNW = bestTarget.nw
	else
		-- Priority B: Enemy jungle invasion sweep (after 12m / Turbo 8m, every 55s)
		local invadeStart = turbo and (8 * 60) or (12 * 60)
		local missingAlive = 0
		local maxMissingNW = 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastSeenAgo >= 8.0 then
				missingAlive = missingAlive + 1
				if enemy.nw > maxMissingNW then maxMissingNW = enemy.nw end
			end
		end
		if now >= invadeStart and missingAlive >= 1 and (now - State.lastJungleInvadeAt) >= 55.0 then
			local spots = (myTeam == TEAM_RADIANT) and DIRE_JUNGLE_SPOTS or RADIANT_JUNGLE_SPOTS
			planKind = "invade_jungle"
			targetLoc = spots[RandomInt(1, #spots)]
			targetNW = math.max(maxMissingNW, 6000)
		end
	end

	if planKind == nil or targetLoc == nil then
		State.gankPlan = nil
		return nil
	end

	-- Select 2-3 healthy, high-tempo allies within 5800u whose combined NW beats targetNW * 1.15
	local candidates = {}
	for pid, ally in pairs(State.allies) do
		if ally.alive and not ally.isHuman and ally.loc ~= nil
		and ally.hp >= 0.65 and ally.mp >= 0.35
		and not S.IsAssignedDefender(ally.unit) then
			local dist = J.GetDistance(ally.loc, targetLoc)
			if dist <= 5800 then
				-- Prioritize active tempo cores (Pos 2/3) & supports (Pos 4/5) and richer heroes nearby
				local roleBonus = (ally.pos == 2 or ally.pos == 3 or ally.pos == 4) and 1.25 or 1.0
				local score = (ally.nw * roleBonus) / (1 + dist / 2500)
				candidates[#candidates + 1] = { pid = pid, ally = ally, dist = dist, score = score }
			end
		end
	end

	if #candidates < 2 then
		State.gankPlan = nil
		return nil
	end

	table.sort(candidates, function(a, b) return a.score > b.score end)

	local squad = {}
	local squadList = {}
	local squadNW = 0
	for i = 1, math.min(3, #candidates) do
		local c = candidates[i]
		squad[c.pid] = true
		squadList[#squadList + 1] = c.pid
		squadNW = squadNW + c.ally.nw
		if #squadList >= 2 and squadNW >= targetNW * 1.25 then
			break
		end
	end

	if #squadList < 2 or squadNW < targetNW * 1.10 then
		State.gankPlan = nil
		return nil
	end

	if planKind == "invade_jungle" then
		State.lastJungleInvadeAt = now
	end

	State.gankPlan = {
		kind = planKind,
		targetPid = targetPid,
		targetLoc = targetLoc,
		targetNW = targetNW,
		squad = squad,
		squadList = squadList,
		squadNW = squadNW,
		createdAt = now,
		expiresAt = now + (planKind == "hunt_hero" and 24.0 or 20.0),
	}

	local gankMsg = Localization.Get('say_gank_squad')
	if gankMsg then
		SendTeamChatOnce(bot, 'gank_squad_call', gankMsg, 50)
	end

	return State.gankPlan
end

function S.GetBotGankOrder(bot)
	if bot == nil or not bot:IsAlive() then
		return { active = false, desire = 0 }
	end
	local plan = RefreshGankPlan(bot)
	if plan == nil then
		return { active = false, desire = 0 }
	end
	local pid = bot:GetPlayerID()
	if not plan.squad[pid] then
		return { active = false, desire = 0 }
	end
	if J.GetHP(bot) < 0.45 then
		return { active = false, desire = 0 }
	end

	local distToTarget = GetUnitToLocationDistance(bot, plan.targetLoc)
	-- Check if at least one squadmate is within 1500u of us before diving deep
	local squadmatesNear = 0
	for _, matePid in ipairs(plan.squadList) do
		if matePid ~= pid then
			local mate = State.allies[matePid]
			if mate ~= nil and mate.alive and mate.loc ~= nil then
				if J.GetDistance(bot:GetLocation(), mate.loc) <= 1500 then
					squadmatesNear = squadmatesNear + 1
				end
			end
		end
	end

	local shouldWaitForSquad = (distToTarget < 1300) and (squadmatesNear == 0)
	local desire = (plan.kind == "hunt_hero") and 0.72 or 0.64

	return {
		active = true,
		kind = plan.kind,
		targetPid = plan.targetPid,
		targetLoc = plan.targetLoc,
		shouldWaitForSquad = shouldWaitForSquad,
		squadCount = #plan.squadList,
		desire = desire,
	}
end

function S.IsInGankSquad(bot)
	if bot == nil or State.gankPlan == nil then return false end
	if DotaTime() > State.gankPlan.expiresAt then return false end
	return State.gankPlan.squad[bot:GetPlayerID()] == true
end

function S.AnnounceHighGroundPush(bot)
	local msg = Localization.Get('say_push_highground')
	if msg then
		SendTeamChatOnce(bot, 'push_highground_call', msg, 45)
	end
end

return S
