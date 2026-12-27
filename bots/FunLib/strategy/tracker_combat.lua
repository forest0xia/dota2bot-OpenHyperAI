-- ============================================================================
-- strategy/tracker_combat.lua
-- Live economy/respawn tracker and unified combat power model.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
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
		local turbo = common.IsTurbo()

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
				local level = member:GetLevel() or 1
				local nw = (member.GetNetWorth and member:GetNetWorth()) or 0
				if nw < 0 then nw = 0 end
				local invCost = common.GetInventoryCost(member)
				if invCost > nw then nw = invCost end
				local fullRespawn = (not alive and member.GetRespawnTime) and member:GetRespawnTime() or nil
				local reviveTime = common.TrackRespawn(pid, alive, level, fullRespawn)
				local curHp = J.GetHP(member)
				if alive then
					common.RecordBotHpSample(pid, curHp, now)
				else
					State.hpSamples[pid] = nil
				end

				State.allies[pid] = {
					pid = pid,
					unit = member,
					nw = nw,
					level = level,
					alive = alive,
					reviveTime = reviveTime,
					hasBoT = common.UnitHasBootsOfTravel(member),
					canTP = common.UnitCanTeleportSoon(member),
					isHuman = not member:IsBot(),
					pos = J.GetPosition(member),
					loc = member:GetLocation(),
					hp = curHp,
					mp = J.GetMP(member),
				}
			elseif pid ~= nil then
				local alive = IsHeroAlive(pid)
				local level = GetHeroLevel(pid) or 1
				local reviveTime = common.TrackRespawn(pid, alive, level, nil)
				local prev = State.allies[pid]
				State.allies[pid] = {
					pid = pid,
					unit = nil,
					nw = prev and prev.nw or (1000 + level * 650),
					level = level,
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
			local reviveTime = common.TrackRespawn(pid, alive, level, nil)
			local prev = State.enemies[pid]
			local kills = (GetHeroKills and GetHeroKills(pid)) or 0
			local assists = (GetHeroAssists and GetHeroAssists(pid)) or 0
			local fallbackBase = 450 + level * 320 + kills * 200 + assists * 80
			local lastSeenNW = (prev and prev.lastSeenNW and prev.lastSeenNW > 0) and prev.lastSeenNW or fallbackBase
			local lastNWTime = prev and prev.lastNWTime or now
			local nw = lastSeenNW

			local vis = visibleEnemies[pid]
			local hp = alive and (prev and prev.hp or 1.0) or 0
			if vis ~= nil then
				-- NEVER call vis:GetNetWorth() on enemies (server.dll @ 0x1824dd730 prints a warning and returns -1).
				-- Use J.GetEstimatedNetWorth(vis) which reads visible slots 0..8, consumed Scepter/Shard/Moon Shard,
				-- and public scoreboard KDA/level with zero C++ warnings.
				local measured = J.GetEstimatedNetWorth(vis)
				if measured > 0 then
					lastSeenNW = measured
					nw = measured
					lastNWTime = now
				end
				hp = J.GetHP(vis)
			else
				-- Non-compounding fog growth estimate from lastSeenNW without overwriting real observed NW with inflated floors
				local dtFog = math.max(0, now - lastNWTime)
				local fogBonus = 0
				if alive and dtFog > 5 then
					local gps = turbo and 8 or 4
					fogBonus = math.min(dtFog, 60) * gps
				end
				nw = lastSeenNW + fogBonus
				if alive and dtFog > 8 then
					hp = math.min(1.0, hp + 0.05)
				end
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
				hp = hp,
			}
		end

		-- Update team total NW & stalemate clock (neither side leading/trailing by >4000 gold)
		local sumAlly = 0
		for _, ally in pairs(State.allies) do
			sumAlly = sumAlly + (ally.nw or 0)
		end
		local sumEnemy = 0
		for _, enemy in pairs(State.enemies) do
			sumEnemy = sumEnemy + (enemy.nw or 0)
		end
		State.totalAllyNW = sumAlly
		State.totalEnemyNW = sumEnemy
		-- Only track mid-game stalemate clock after laning phase ends (12m normal / 6m Turbo),
		-- so normal laning parity never falsely triggers a 14:00 "stalemate" Roshan with Lv 7 heroes.
		local stalemateStart = turbo and (6 * 60) or (12 * 60)
		if now >= stalemateStart and math.abs(sumAlly - sumEnemy) <= 4000 then
			if State.stalemateSince == nil then
				State.stalemateSince = now
			end
		else
			State.stalemateSince = nil
		end

		-- Track allies who died during an active Tormentor window so they immediately TP after respawning
		local torFirstSpawn = turbo and (7.5 * 60) or (15 * 60)
		local torInterval = turbo and (5 * 60) or (10 * 60)
		local torNextSpawn = (State.tormentorKilledCount == 0) and torFirstSpawn or (State.tormentorLastKillTime + torInterval)
		local torWindowOpen = (now >= torNextSpawn - 60.0) and (State.tormentorKilledCount == 0 or (sumAlly - sumEnemy) < 4000)
		if torWindowOpen then
			local fountain = J.GetTeamFountain()
			for pid, ally in pairs(State.allies) do
				if not ally.alive then
					State.tormentorPendingRespawnTP[pid] = true
				elseif State.tormentorPendingRespawnTP[pid] and ally.loc ~= nil and fountain ~= nil then
					if J.GetDistance(ally.loc, fountain) > 2200 then
						State.tormentorPendingRespawnTP[pid] = nil
					end
				end
			end
		else
			State.tormentorPendingRespawnTP = {}
			State.tormentorHealFlags = {}
		end

		-- Passively monitor Tormentor death / empty-pit vision even when our team is NOT locked onto Tormentor
		-- (fixes seeing the enemy kill Tormentor under vision/wards while still believing it is alive!).
		if S.MonitorTormentorLifecycle ~= nil then
			S.MonitorTormentorLifecycle(now, false)
		end

		-- Periodically check whether a collapsed bot Mid laner has fallen behind sidelanes and should swap lanes
		if S.EvaluateMidLaneSwap ~= nil and (now - (State.midSwapLastEval or -100)) >= 3.0 then
			State.midSwapLastEval = now
			S.EvaluateMidLaneSwap(nil, true)
		end

		return State
	end

	function S.GetTeamEconomySummary()
		S.UpdateTracker()
		local now = DotaTime()
		return {
			totalAllyNW = math.floor(State.totalAllyNW),
			totalEnemyNW = math.floor(State.totalEnemyNW),
			totalLead = math.floor(State.totalAllyNW - State.totalEnemyNW),
			stalemateDuration = State.stalemateSince and math.max(0, now - State.stalemateSince) or 0,
		}
	end

	-- ============================================================================
	-- 2. Unified Combat Power Model (NW + Level + HP + Disable/Silence + Numbers + Tower)
	-- ============================================================================
	-- Stun/Hex/Hard-Disable >= 1s -> 0 effective power (linear recovery below 1s);
	-- Silence -> 0 spell damage (0.20x for INT/casters/supports, 0.62x for physical carries);
	-- Disarm -> 0.35x for right-click physical carries.
	function S.GetUnitDisablePowerMultiplier(unit)
		if unit == nil or unit:IsNull() or not unit:IsAlive() then return 1.0 end
		local remDisable = 0
		local remSilence = 0
		local remDisarm = 0
		local nMods = (unit.NumModifiers and unit:NumModifiers()) or 0
		for i = 0, nMods - 1 do
			local mName = unit:GetModifierName(i) or ""
			local rem = unit:GetModifierRemainingDuration(i) or 0
			if rem > 0 then
				if string.find(mName, "stun") or string.find(mName, "hex") or string.find(mName, "sheep")
				or string.find(mName, "voodoo") or string.find(mName, "shackle") or string.find(mName, "bash")
				or string.find(mName, "black_hole") or string.find(mName, "chronosphere") or string.find(mName, "fiends_grip")
				or string.find(mName, "ravage") or string.find(mName, "dismember") or string.find(mName, "nightmare")
				or string.find(mName, "sleep") or string.find(mName, "cyclone") or string.find(mName, "eul")
				or string.find(mName, "reverse_polarity") or string.find(mName, "primal_roar") or string.find(mName, "winters_curse") then
					if rem > remDisable then remDisable = rem end
				elseif string.find(mName, "silence") or string.find(mName, "orchid") or string.find(mName, "bloodthorn")
				or string.find(mName, "doom") or string.find(mName, "static_storm") or string.find(mName, "smoke_screen")
				or string.find(mName, "gust") or string.find(mName, "last_word") then
					if rem > remSilence then remSilence = rem end
				elseif string.find(mName, "disarm") or string.find(mName, "halberd") or string.find(mName, "deafening_blast") then
					if rem > remDisarm then remDisarm = rem end
				end
			end
		end
		if remDisable <= 0 and (unit:IsStunned() or unit:IsHexed() or unit:IsNightmared()) then
			remDisable = 1.2
		end
		if remSilence <= 0 and unit:IsSilenced() then
			remSilence = 1.2
		end
		if remDisarm <= 0 and unit:IsDisarmed() then
			remDisarm = 1.2
		end

		if remDisable >= 1.0 then return 0.0 end
		local mul = (remDisable > 0) and (1.0 - remDisable) or 1.0

		local dmg = (unit.GetAttackDamage and unit:GetAttackDamage()) or 70
		local lvl = (unit.GetLevel and unit:GetLevel()) or 1
		local isCaster = (unit.GetPrimaryAttribute and unit:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT) or (dmg < 85 + lvl * 4.5)
		if remSilence > 0 then
			local silF = math.min(1.0, remSilence)
			local silFloor = isCaster and 0.20 or 0.62
			mul = mul * (1.0 - silF * (1.0 - silFloor))
		end
		if remDisarm > 0 and not isCaster then
			local disF = math.min(1.0, remDisarm)
			mul = mul * (1.0 - disF * 0.65)
		end
		return mul
	end

	function S.ComputeHeroPower(nw, level, hpPct)
		local nwScore = math.max(0, nw or 0) + 1500
		local lvFactor = 0.70 + 0.04 * math.max(1, math.min(30, level or 1))
		local hpFactor = common.ClampNum(0.25 + 0.75 * (hpPct or 1.0), 0.25, 1.0)
		return nwScore * lvFactor * hpFactor
	end

	local function ApplyNumbersMultiplier(basePower, myCount, oppCount)
		if myCount > oppCount and oppCount >= 1 then
			-- Outnumbering enables chain-CC / focus-fire (+22% per extra hero, up to +66%)
			local diff = math.min(myCount - oppCount, 3)
			return basePower * (1.0 + 0.22 * diff)
		end
		return basePower
	end

	function S.EvaluateAreaFight(loc, radius, extraAllyBot)
		S.UpdateTracker()
		if loc == nil then
			return { allyPower = 0, enemyPower = 0, ratio = 1.0, allyCount = 0, enemyCount = 0, winnable = true, suicide = false }
		end
		local r = radius or 1500
		local allyBase = 0
		local enemyBase = 0
		local allyCount = 0
		local enemyCount = 0
		local extraPid = (extraAllyBot ~= nil and not extraAllyBot:IsNull()) and extraAllyBot:GetPlayerID() or nil
		local countedExtra = false

		for pid, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= r then
				local ccMul = S.GetUnitDisablePowerMultiplier(ally.unit)
				allyBase = allyBase + S.ComputeHeroPower(ally.nw, ally.level, ally.hp) * ccMul
				allyCount = allyCount + 1
				if pid == extraPid then countedExtra = true end
			end
		end
		if extraPid ~= nil and not countedExtra then
			local extra = State.allies[extraPid]
			if extra ~= nil and extra.alive then
				local ccMul = S.GetUnitDisablePowerMultiplier(extra.unit)
				allyBase = allyBase + S.ComputeHeroPower(extra.nw, extra.level, extra.hp) * ccMul
				allyCount = allyCount + 1
			end
		end

		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 5.0 then
				if J.GetDistance(enemy.lastLoc, loc) <= r then
					local ccMul = S.GetUnitDisablePowerMultiplier(enemy.unit)
					enemyBase = enemyBase + S.ComputeHeroPower(enemy.nw, enemy.level, enemy.hp) * ccMul
					enemyCount = enemyCount + 1
				end
			end
		end

		local allyPower = ApplyNumbersMultiplier(allyBase, allyCount, enemyCount)
		local enemyPower = ApplyNumbersMultiplier(enemyBase, enemyCount, allyCount)

		-- Add nearby tower defensive combat value
		local myTeam = GetTeam()
		local enemyTeam = GetOpposingTeam()
		for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local slots = common.LANE_TOWER_SLOTS[lane]
			for tier = 1, 3 do
				local twA = GetTower(myTeam, slots[tier])
				if twA ~= nil and J.GetDistance(twA:GetLocation(), loc) <= 900 then
					allyPower = allyPower + (tier == 1 and 2500 or (tier == 2 and 5500 or 9000))
				end
				local twE = GetTower(enemyTeam, slots[tier])
				if twE ~= nil and J.GetDistance(twE:GetLocation(), loc) <= 900 then
					enemyPower = enemyPower + (tier == 1 and 2500 or (tier == 2 and 5500 or 9000))
				end
			end
		end

		local ratio = (enemyPower <= 1) and 9.99 or (allyPower / enemyPower)
		return {
			allyPower = math.floor(allyPower),
			enemyPower = math.floor(enemyPower),
			ratio = ratio,
			allyCount = allyCount,
			enemyCount = enemyCount,
			winnable = (enemyCount == 0) or (ratio >= 0.85),
			suicide = (enemyCount > 0) and (ratio < 0.68),
		}
	end

	function S.EvaluateLocalFight(bot, radius)
		if bot == nil or bot:IsNull() then
			return { allyPower = 0, enemyPower = 0, ratio = 1.0, allyCount = 0, enemyCount = 0, winnable = true, suicide = false }
		end
		return S.EvaluateAreaFight(bot:GetLocation(), radius or 1400, bot)
	end

	function S.EvaluateTeamCombatPower()
		S.UpdateTracker()
		local allyBase = 0
		local enemyBase = 0
		local aliveAllies = 0
		local aliveEnemies = 0

		for _, ally in pairs(State.allies) do
			if ally.alive then
				allyBase = allyBase + S.ComputeHeroPower(ally.nw, ally.level, math.max(0.5, ally.hp))
				aliveAllies = aliveAllies + 1
			elseif ally.hasBoT and ally.reviveTime < 10.0 then
				local w = (10.0 - ally.reviveTime) / 10.0
				allyBase = allyBase + S.ComputeHeroPower(ally.nw, ally.level, 1.0) * w
			end
		end
		for _, enemy in pairs(State.enemies) do
			if enemy.alive then
				enemyBase = enemyBase + S.ComputeHeroPower(enemy.nw, enemy.level, math.max(0.6, enemy.hp))
				aliveEnemies = aliveEnemies + 1
			elseif enemy.reviveTime < 15.0 then
				local w = (15.0 - enemy.reviveTime) / 15.0
				enemyBase = enemyBase + S.ComputeHeroPower(enemy.nw, enemy.level, 1.0) * w
			end
		end

		local allyPower = ApplyNumbersMultiplier(allyBase, aliveAllies, aliveEnemies)
		local enemyPower = ApplyNumbersMultiplier(enemyBase, aliveEnemies, aliveAllies)
		local ratio = (enemyPower <= 1) and 9.99 or (allyPower / enemyPower)

		return {
			allyPower = math.floor(allyPower),
			enemyPower = math.floor(enemyPower),
			ratio = ratio,
			aliveAllies = aliveAllies,
			aliveEnemies = aliveEnemies,
		}
	end

	common.ApplyNumbersMultiplier = ApplyNumbersMultiplier
end

return M
