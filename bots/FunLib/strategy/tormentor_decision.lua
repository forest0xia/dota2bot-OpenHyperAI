-- ============================================================================
-- strategy/tormentor_decision.lua
-- Tormentor lifecycle monitoring, lock levels, and team decision state machine.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

function M.Init(S, State, common)
	function S.RecordTormentorKilled(killTime, killedHereLoc)
		local t = killTime or DotaTime()
		if State.tormentorLastKillTime > 0 and (t - State.tormentorLastKillTime) < 30.0 then
			return
		end
		State.tormentorKilledCount = State.tormentorKilledCount + 1
		State.tormentorLastKillTime = t
		local onEnHalfKill = (killedHereLoc ~= nil and S.GetLocationControlInfo ~= nil)
			and (S.GetLocationControlInfo(killedHereLoc).isEnemySide == true) or false
		local aliveEnKill = (S.EvaluateHighGroundPush ~= nil) and (S.EvaluateHighGroundPush().aliveEnemies or 5) or 5
		-- Never linger 12s soaking Alleviation in an enemy-half corner while >=3 enemies can trap the exit!
		local postHoldDur = (onEnHalfKill and aliveEnKill >= 3) and 1.5 or 12.0
		State.tormentorPostKillLoc = killedHereLoc
		State.tormentorPostKillUntil = (killedHereLoc ~= nil) and (t + postHoldDur) or 0
		State.tormentorLastKillOnEnemyHalf = onEnHalfKill
		State.tormentorSeenAliveThisCycle = false
		State.tormentorTriedAltPit = false
		State.tormentorPitOverride = nil
		State.tormentorLastLiveLoc = nil
		State.tormentorUnit = nil
		State.tormentorLockActive = false
		State.tormentorEstShield = nil
		State.tormentorLastShieldTick = nil
		State.tormentorStage = "gather"
		State.tormentorGatherStartedAt = nil
		State.tormentorFullBotsAt = nil
		State.tormentorAttackEnteredAt = nil
		State.tormentorPitArrivedAt = nil
		State.tormentorRegroupStallAt = nil
		State.tormentorHumanTriggered = false
		State.tormentorHumanWaitDeadline = nil
		State.tormentorLastHumanCallAt = nil
		State.tormentorFailCount = 0
		State.tormentorWindowOpenedAt = nil
		State.tormentorEmptyPitSightSince = nil
		State.tormentorEnemySeenAtPitAt = -999
		State.tormentorHealFlags = {}
		State.tormentorPendingRespawnTP = {}
	end

	local function IsLikelyOurTormentorKill(loc)
		if loc == nil then return false end
		local alliesNear = 0
		for _, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= 1300 then
				alliesNear = alliesNear + 1
			end
		end
		if alliesNear == 0 then return false end
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and enemy.lastSeenAgo <= 5.0
			and J.GetDistance(enemy.lastLoc, loc) <= 1250 then
				return false
			end
		end
		return true
	end

	local function HasAlleviationAuraNear(loc)
		if loc == nil then return false end
		for _, ally in pairs(State.allies) do
			if ally.alive and ally.unit ~= nil and not ally.unit:IsNull()
			and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= 1200 then
				if ally.unit:HasModifier('modifier_miniboss_alleviation')
				or ally.unit:HasModifier('modifier_miniboss_alleviation_aura') then
					return true
				end
			end
		end
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.unit ~= nil and not enemy.unit:IsNull()
			and enemy.lastLoc ~= nil and J.GetDistance(enemy.lastLoc, loc) <= 1200 then
				if enemy.unit:HasModifier('modifier_miniboss_alleviation')
				or enemy.unit:HasModifier('modifier_miniboss_alleviation_aura') then
					return true
				end
			end
		end
		return false
	end

	-- Passive + active Tormentor lifecycle monitor (runs inside UpdateTracker EVERY tick regardless of lockLevel):
	-- detects enemy kills under vision, empty-pit deaths outside +-20s day/night shifts, and self-corrects respawn timers.
	function S.MonitorTormentorLifecycle(now, bForce)
		now = now or DotaTime()
		if not bForce and (now - (State.tormentorLifecycleLastTick or -100)) < 0.4 then
			return State.tormentorUnit, false
		end
		State.tormentorLifecycleLastTick = now

		local turbo = common.IsTurbo()
		local firstSpawn = turbo and (7.5 * 60) or (15 * 60)
		local respawnInterval = turbo and (5 * 60) or (10 * 60)
		if now < firstSpawn - 5.0 then
			return nil, false
		end

		local nextSpawn = (State.tormentorKilledCount == 0) and firstSpawn or (State.tormentorLastKillTime + respawnInterval)
		local clockCorner = common.GetTormentorCornerForTime(math.max(now, nextSpawn) + 1.0)
		if State.tormentorLastClockCorner ~= nil and State.tormentorLastClockCorner ~= clockCorner then
			State.tormentorPitOverride = nil
			State.tormentorTriedAltPit = false
			State.tormentorUnit = nil
			State.tormentorLastLiveLoc = nil
			State.tormentorEmptyPitSightSince = nil
		end
		State.tormentorLastClockCorner = clockCorner

		local corner = State.tormentorPitOverride or clockCorner
		local pitLoc = (corner == "day") and common.TORMENTOR_DAY_LOC or common.TORMENTOR_NIGHT_LOC
		local cycleRem = math.max(0, now) % 300
		local nearBoundary = (cycleRem <= 20.0 or cycleRem >= 280.0)

		-- 1. Direct death observation of previously seen Tormentor handle
		if State.tormentorUnit ~= nil then
			if State.tormentorUnit:IsNull() or not State.tormentorUnit:IsAlive() then
				local lastLoc = State.tormentorLastLiveLoc or pitLoc
				State.tormentorUnit = nil
				if not nearBoundary and (lastLoc == nil or IsLocationVisible(lastLoc)) then
					local killedHere = IsLikelyOurTormentorKill(lastLoc) and lastLoc or nil
					S.RecordTormentorKilled(now, killedHere)
					return nil, true
				end
			end
		end

		-- 2. Scan live neutral creeps / units for a living Tormentor
		local live = common.ScanLiveTormentor()
		if live ~= nil then
			State.tormentorEmptyPitSightSince = nil
			-- Self-correct if enemy killed previous Tormentor earlier than we discovered and the next one already spawned!
			if State.tormentorKilledCount > 0 and now < nextSpawn - 60.0 then
				State.tormentorLastKillTime = math.max(0, now - respawnInterval)
			end
			return live, false
		end

		-- 3. Past spawn time: detect enemy/ally kill via Alleviation aura or direct vision of an empty pit
		if now >= nextSpawn then
			local enemiesNearPit = 0
			for _, enemy in pairs(State.enemies) do
				if enemy.alive and enemy.lastLoc ~= nil and enemy.lastSeenAgo <= 5.0
				and J.GetDistance(enemy.lastLoc, pitLoc) <= 1200 then
					enemiesNearPit = enemiesNearPit + 1
				end
			end
			if enemiesNearPit >= 2 then
				State.tormentorEnemySeenAtPitAt = now
			end

			if HasAlleviationAuraNear(pitLoc) then
				local killedHere = IsLikelyOurTormentorKill(pitLoc) and pitLoc or nil
				S.RecordTormentorKilled(now, killedHere)
				return nil, true
			end

			if now >= nextSpawn + 4.0 and IsLocationVisible(pitLoc) then
				if State.tormentorEmptyPitSightSince == nil then
					State.tormentorEmptyPitSightSince = now
				end
				local requiredSight = State.tormentorSeenAliveThisCycle and 0.4 or 1.5
				if (now - State.tormentorEmptyPitSightSince) >= requiredSight then
					local enemyRecentlyAtPit = (now - (State.tormentorEnemySeenAtPitAt or -999)) <= 35.0
					if State.tormentorSeenAliveThisCycle then
						local killedLoc = State.tormentorLastLiveLoc or pitLoc
						local killedHere = IsLikelyOurTormentorKill(killedLoc) and killedLoc or nil
						S.RecordTormentorKilled(now, killedHere)
						return nil, true
					elseif nearBoundary and not enemyRecentlyAtPit and not State.tormentorTriedAltPit then
						-- Only probe the opposite corner right across a 5-min day/night boundary when not killed by enemies!
						State.tormentorTriedAltPit = true
						State.tormentorPitOverride = (corner == "day") and "night" or "day"
						State.tormentorEmptyPitSightSince = nil
						State.tormentorStage = "gather"
						State.tormentorGatherStartedAt = now
						State.tormentorFullBotsAt = nil
						return nil, false
					else
						-- Outside the +-20s day/night transition (or enemy just fought here, or alt pit already empty):
						-- Tormentor is definitely dead!
						local killedHere = IsLikelyOurTormentorKill(pitLoc) and pitLoc or nil
						S.RecordTormentorKilled(now, killedHere)
						return nil, true
					end
				end
			else
				State.tormentorEmptyPitSightSince = nil
			end
		end

		return nil, false
	end

	-- Returns: "hard" (1st Tormentor window), "soft" (subsequent/demoted, yields to defend), or "none".
	function S.GetTormentorLockLevel()
		local now = DotaTime()
		-- Failsafe #1: NEVER lock other modes if the Tormentor driver mode is not actively ticking!
		if (now - (State.tormentorDriverLastTick or -999)) > 5.0 then
			State.tormentorLockActive = false
			return "none"
		end

		-- Never hijack an already-committed Roshan fight!
		if S.IsRoshanCommitted() then
			State.tormentorLockActive = false
			State.tormentorHumanTriggered = false
			return "none"
		end

		local turbo = common.IsTurbo()
		local firstSpawn = turbo and (7.5 * 60) or (15 * 60)
		local respawnInterval = turbo and (5 * 60) or (10 * 60)
		local nextSpawn = (State.tormentorKilledCount == 0) and firstSpawn or (State.tormentorLastKillTime + respawnInterval)

		local preWindow = turbo and 26.0 or 42.0
		if now < nextSpawn - preWindow or now < (State.tormentorUnkillableUntil or -100) or now < (State.tormentorDropCooldownUntil or -100) then
			State.tormentorLockActive = false
			State.tormentorHumanTriggered = false
			return "none"
		end

		local wasLocked = (State.tormentorLockActive == true)
		local humanTriggered = (State.tormentorHumanTriggered == true)
		local torClockCorner = (math.floor(math.max(0, now) / 300) % 2 == 0) and "day" or "night"
		local torPitCheck = ((State.tormentorPitOverride or torClockCorner) == "day") and common.TORMENTOR_DAY_LOC or common.TORMENTOR_NIGHT_LOC
		local alliesNearTor = (torPitCheck ~= nil) and #J.GetAlliesNearLoc(torPitCheck, 3800) or 0
		local stageLocCheck = (torPitCheck ~= nil and common.GetNearestAlliedTowerStagingLoc ~= nil)
			and common.GetNearestAlliedTowerStagingLoc(torPitCheck) or nil
		local stagePitDist = (torPitCheck ~= nil and stageLocCheck ~= nil) and J.GetDistance(stageLocCheck, torPitCheck) or 3000
		-- Do not START a new bot-initiated Tormentor gather right before the 5-minute day/night Tormentor teleport
		-- (require >=105s when marching >7000u from Base T3 so a cross-map walk never arrives right as it teleports!)
		local preTpCutoff = (alliesNearTor >= 3) and 245 or ((stagePitDist > 7000) and 195 or 215)
		if not wasLocked and not humanTriggered and now >= firstSpawn and (now % 300) >= preTpCutoff then
			State.tormentorLockActive = false
			return "none"
		end

		-- 1st Tormentor (<=25m / <=12.5m turbo, <2 fails) uses "hard" lock, unless:
		-- (a) prior attempt failed & behind past first 5m cycle, OR (b) past first 5m cycle in ENEMY-HALF corner
		-- while >=4 enemies are alive and we are neither on-site nor massively ahead (demote to soft -> wait for pickoff or 25m shift!).
		local firstHardCutoff = turbo and (12.5 * 60) or (25 * 60)
		local pastFirstCycle = (now >= firstSpawn + (turbo and 150 or 300))
		local onEnemyHalfNow = (torPitCheck ~= nil and S.GetLocationControlInfo ~= nil)
			and (S.GetLocationControlInfo(torPitCheck).isEnemySide == true) or false
		local aliveEnNow = (S.EvaluateHighGroundPush ~= nil) and (S.EvaluateHighGroundPush().aliveEnemies or 5) or 5
		local teamNwAdvNow = (S.GetControlZoneState ~= nil) and ((S.GetControlZoneState().nwAdv) or 0) or 0
		local enemyHalfCornerTrap = onEnemyHalfNow and pastFirstCycle and (not wasLocked)
			and (alliesNearTor < 3) and (aliveEnNow >= 4) and (teamNwAdvNow < 6500)
		local retryBehindLate = (State.tormentorFailCount or 0) >= 1 and pastFirstCycle
			and (S.IsTeamBehind ~= nil and S.IsTeamBehind())
		local eligibleForHard = (State.tormentorKilledCount == 0 and now <= firstHardCutoff
			and (State.tormentorFailCount or 0) < 2 and not retryBehindLate and not enemyHalfCornerTrap)

		local pCamp = State.pushCampaign
		-- NEVER let a soft subsequent Tormentor hijack ANY active committed push campaign (fixes 47.5m 5-man T2 push -> 15,000u corner detour!)
		if not eligibleForHard and not humanTriggered and pCamp ~= nil and pCamp.active then
			if wasLocked then
				State.tormentorDropCooldownUntil = now + (turbo and 35.0 or 60.0)
			end
			State.tormentorLockActive = false
			return "none"
		end

		-- Check alive allies & base threat (outer-tower sieges only block subsequent non-hard Tormentors!)
		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		local baseThreat = J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
			or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1)
		local activeDefenders = 0
		for _, dInfo in pairs(State.assignedDefenders or {}) do
			if dInfo ~= nil and now < (dInfo.untilTime or -100) then
				activeDefenders = activeDefenders + 1
			end
		end
		local aliveAlliesCnt = 0
		for _, ally in pairs(State.allies) do
			if ally.alive then aliveAlliesCnt = aliveAlliesCnt + 1 end
		end
		-- Subsequent non-hard ("soft") Tormentor safety + 1st Tormentor down-hero/enemy-ambush guard:
		-- Never start 1st Tormentor while down a hero (e.g. dead tank) or march single-file through >=3 enemies blocking the pit!
		local downNow = S.IsTeamDownHeroes and S.IsTeamDownHeroes() or (aliveAlliesCnt < 4)
		local hardTorUnsafe = false
		if eligibleForHard and not humanTriggered then
			if not wasLocked and (downNow or (now >= firstSpawn + 180 and activeDefenders >= 2)) then
				hardTorUnsafe = true
			elseif wasLocked and State.tormentorStage ~= "attack" and aliveAlliesCnt <= 3 then
				hardTorUnsafe = true
			elseif torPitCheck ~= nil and (not wasLocked or State.tormentorStage ~= "attack") then
				local enNearPit = #J.GetLastSeenEnemiesNearLoc(torPitCheck, 2600)
				local alNearPit = #J.GetAlliesNearLoc(torPitCheck, 2600)
				if enNearPit >= 3 and alNearPit < enNearPit then
					hardTorUnsafe = true
				end
			end
		end
		local softTorUnsafe = false
		if not eligibleForHard and not humanTriggered then
			local enAegisNow = S.DoesEnemyTeamHaveAegis and S.DoesEnemyTeamHaveAegis() or false
			local allyAegisNow = S.GetEffectiveTeamNW and S.GetEffectiveTeamNW().teamHasAegis or false
			-- Pitfall #11 SSOT: always use control_zone river diagonal, NEVER Euclidean Ancient distance!
			local onEnemyHalfTor = (torPitCheck ~= nil and S.GetLocationControlInfo ~= nil)
				and (S.GetLocationControlInfo(torPitCheck).isEnemySide == true) or false
			local aliveEnTor = S.EvaluateHighGroundPush().aliveEnemies
			local activeClashTor = 0
			if not wasLocked then
				for _, al in pairs(State.allies) do
					if al.alive and al.unit ~= nil and not al.unit:IsNull()
					and (al.unit:GetActiveMode() == BOT_MODE_ATTACK or al.unit:WasRecentlyDamagedByAnyHero(3.0)) then
						activeClashTor = activeClashTor + 1
					end
				end
			end
			local farEnemyCorner = (not wasLocked) and onEnemyHalfTor and alliesNearTor < 3 and aliveEnTor >= 4
			local lateCornerRisk = now >= (turbo and 19 * 60 or 38 * 60) and onEnemyHalfTor and aliveAlliesCnt <= 5 and aliveEnTor >= 4
			local lateRoshPriority = now >= (turbo and 15 * 60 or 30 * 60) and J.IsRoshanAlive() and aliveEnTor >= 4 and alliesNearTor < 3
			if downNow or enAegisNow or allyAegisNow or activeClashTor >= 2 or farEnemyCorner or lateCornerRisk or lateRoshPriority or (onEnemyHalfTor and S.IsTeamBehind and S.IsTeamBehind()) then
				softTorUnsafe = true
			end
		end
		if baseThreat or (not humanTriggered and not wasLocked and aliveAlliesCnt < 4) or hardTorUnsafe or (softTorUnsafe and (not wasLocked or State.tormentorStage ~= "attack")) then
			if wasLocked and State.tormentorStage ~= "attack" then
				State.tormentorDropCooldownUntil = now + (turbo and 35.0 or (eligibleForHard and 45.0 or 75.0))
			end
			State.tormentorLockActive = false
			State.tormentorWindowOpenedAt = nil
			State.tormentorStage = "gather"
			State.tormentorGatherStartedAt = nil
			State.tormentorPitArrivedAt = nil
			return "none"
		end
		if not eligibleForHard and not humanTriggered and activeDefenders >= 2 then
			local torAlreadyEngaged = (State.tormentorStage == "attack") and (alliesNearTor >= 3)
				and (State.tormentorUnit ~= nil and J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive())
			if not torAlreadyEngaged then
				if wasLocked then State.tormentorDropCooldownUntil = now + (turbo and 25.0 or 45.0) end
				State.tormentorLockActive = false
				State.tormentorWindowOpenedAt = nil
				State.tormentorStage = "gather"
				State.tormentorGatherStartedAt = nil
				State.tormentorPitArrivedAt = nil
				return "none"
			end
		end

		-- Unified team killability gate with entry/exit hysteresis + mandatory cooldown on drop!
		local teamReady = common.EvaluateTeamTormentorReadiness(math.max(now, nextSpawn), turbo, wasLocked or humanTriggered)
		if not teamReady then
			local stats = S.GetTormentorStatsAtTime(math.max(now, nextSpawn), turbo)
			local torDamaged = (State.tormentorUnit ~= nil and J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive()
				and State.tormentorEstShield ~= nil and State.tormentorEstShield < stats.shieldMax * 0.80)
			if not torDamaged then
				if wasLocked then
					-- Dropped out of an active Tormentor attempt -> enforce longer cooldown & track fail count so we NEVER loop!
					State.tormentorFailCount = (State.tormentorFailCount or 0) + 1
					local cd = (State.tormentorFailCount >= 2) and (turbo and 150.0 or 270.0) or (turbo and 100.0 or 180.0)
					State.tormentorUnkillableUntil = now + cd
				end
				State.tormentorLockActive = false
				State.tormentorHumanTriggered = false
				State.tormentorHumanWaitDeadline = nil
				State.tormentorLastHumanCallAt = nil
				State.tormentorWindowOpenedAt = nil
				State.tormentorStage = "gather"
				State.tormentorGatherStartedAt = nil
				State.tormentorFullBotsAt = nil
				State.tormentorAttackEnteredAt = nil
				State.tormentorPitArrivedAt = nil
				State.tormentorRegroupStallAt = nil
				State.tormentorEstShield = nil
				return "none"
			end
		elseif State.tormentorWindowOpenedAt == nil then
			State.tormentorWindowOpenedAt = now
		end

		-- Failsafe #2: Release lock cleanly if squad stalls without engaging Tormentor; scale allowance by
		-- actual march distance from nearest standing tower so Base-T3 -> Corner marches (~11,600u) finish!
		local gatherAnchor = State.tormentorGatherStartedAt or State.tormentorWindowOpenedAt or nextSpawn
		local timeoutAnchor = math.max(nextSpawn, gatherAnchor)
		local failsafeWindow = (State.tormentorStage == "attack") and math.max(60.0, stagePitDist / 250.0 + 42.0) or 94.0
		if now > timeoutAnchor + failsafeWindow and not (State.tormentorUnit ~= nil and J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive()) then
			State.tormentorFailCount = (State.tormentorFailCount or 0) + 1
			State.tormentorUnkillableUntil = now + ((State.tormentorFailCount >= 2) and (turbo and 150.0 or 270.0) or (turbo and 90.0 or 165.0))
			State.tormentorLockActive = false
			State.tormentorHumanTriggered = false
			State.tormentorWindowOpenedAt = nil
			State.tormentorStage = "gather"
			State.tormentorGatherStartedAt = nil
			State.tormentorPitArrivedAt = nil
			return "none"
		end

		if eligibleForHard then
			State.tormentorLockActive = true
			return "hard"
		end
		if humanTriggered then
			State.tormentorLockActive = true
			return "soft"
		end
		-- Subsequent Tormentors (225*5 + 1400g Shard + Horn = 2525g swing!): contest whenever NOT stomping >14k lead!
		local totalLead = State.totalAllyNW - State.totalEnemyNW
		if wasLocked then
			if State.tormentorStage == "attack" or totalLead < 17000 then
				State.tormentorLockActive = true
				return "soft"
			end
			State.tormentorDropCooldownUntil = now + (turbo and 35.0 or 60.0)
			State.tormentorLockActive = false
			return "none"
		end

		if totalLead < 14000 then
			State.tormentorLockActive = true
			return "soft"
		end
		State.tormentorLockActive = false
		return "none"
	end

	function S.EvaluateTormentorDecision(bot)
		S.UpdateTracker()
		local now = DotaTime()
		-- Refresh driver heartbeat BEFORE checking lock level so active mode_outpost_generic always passes!
		State.tormentorDriverLastTick = now
		local turbo = common.IsTurbo()
		local firstSpawn = turbo and (7.5 * 60) or (15 * 60)
		local respawnInterval = turbo and (5 * 60) or (10 * 60)
		local nextSpawn = (State.tormentorKilledCount == 0) and firstSpawn or (State.tormentorLastKillTime + respawnInterval)
		local humanWaitSec = turbo and 35.0 or 45.0

		-- Handle explicit human pings on Tormentor (evaluate killability & reply explicitly; re-ping resets wait timer!)
		local prePitLoc, preStagingLoc, _, _, preStagingSlot = common.ResolveTormentorLocations(nextSpawn, now)
		local pingHuman, torPing = common.DetectNewHumanPingNear({ prePitLoc, common.TORMENTOR_DAY_LOC, common.TORMENTOR_NIGHT_LOC }, 1150, State.lastTormentorPingTime)
		if pingHuman ~= nil and torPing ~= nil then
			State.lastTormentorPingTime = torPing.time
			local replyBot = (bot ~= nil and not bot:IsNull()) and bot or nil
			local towerName = common.GetTowerDisplayName(preStagingSlot)
			if now < nextSpawn - 60.0 then
				local secLeft = math.max(1, math.ceil(nextSpawn - now))
				local fmt = Localization.Get('say_tormentor_ping_not_up')
				if fmt and replyBot ~= nil then
					local okFmt, msg = pcall(string.format, fmt, secLeft)
					common.SendTeamChatOnce(replyBot, 'tormentor_ping_reply', okFmt and msg or fmt, 1.0)
				end
			elseif State.tormentorLockActive == true then
				-- Already gathering/active -> reset human arrival wait timer cleanly!
				State.tormentorHumanWaitDeadline = math.max(now, nextSpawn) + humanWaitSec
				State.tormentorGatherStartedAt = now
				State.tormentorLastHumanCallAt = now
				local remSec = math.max(1, math.ceil(State.tormentorHumanWaitDeadline - now))
				local fmt = Localization.Get('say_tormentor_ping_reset')
				if fmt and replyBot ~= nil then
					local okFmt, msg = pcall(string.format, fmt, remSec, towerName)
					if common.SendTeamChatOnce(replyBot, 'tormentor_ping_reply', okFmt and msg or fmt, 1.0) then
						pcall(replyBot.ActionImmediate_Ping, replyBot, preStagingLoc.x, preStagingLoc.y, true)
					end
				end
			else
				-- Evaluate full alive/reviving-soon squad vs bots-only using the 7.42 combat simulator
				local allUnits, botUnits = {}, {}
				for _, ally in pairs(State.allies) do
					if ally.unit ~= nil and not ally.unit:IsNull() and (ally.alive or ally.reviveTime <= 25.0) then
						allUnits[#allUnits + 1] = ally.unit
						if not ally.isHuman then
							botUnits[#botUnits + 1] = ally.unit
						end
					end
				end
				local myTeam = GetTeam()
				local ourAnc = GetAncient(myTeam)
				local baseThreat = J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
					or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1)
				local fullSim = S.SimulateTormentorFight(allUnits, nil, true, math.max(now, nextSpawn), turbo, false, 1.0)
				if baseThreat or #allUnits < 3 or not fullSim.canKill then
					local msg = Localization.Get('say_tormentor_ping_reject')
					if msg and replyBot ~= nil then
						common.SendTeamChatOnce(replyBot, 'tormentor_ping_reply', msg, 1.0)
					end
				else
					local botsSim = S.SimulateTormentorFight(botUnits, nil, true, math.max(now, nextSpawn), turbo, false, 1.0)
					local cycleTagPre = tostring(State.tormentorKilledCount)
					State.tormentorUnkillableUntil = -100
					State.tormentorDropCooldownUntil = -100
					State.tormentorDpsEma = nil
					State.roshanCampaign = nil
					State.pushCampaign = nil
					State.gankPlan = nil
					State.tormentorHumanTriggered = true
					State.tormentorNeedsHuman = (not botsSim.canKill)
					State.tormentorStage = "gather"
					State.tormentorGatherStartedAt = now
					State.tormentorFullBotsAt = nil
					State.tormentorAttackEnteredAt = nil
					State.tormentorPitArrivedAt = nil
					State.tormentorHumanWaitDeadline = State.tormentorNeedsHuman and (math.max(now, nextSpawn) + humanWaitSec) or nil
					State.tormentorLastHumanCallAt = now
					-- Suppress redundant say_tormentor_prestage/go on the same tick we send the ping acceptance reply
					State.chatCooldown['tormentor_pre_' .. cycleTagPre] = GameTime()
					State.chatCooldown['tormentor_go_' .. cycleTagPre] = GameTime()
					local fmt = Localization.Get('say_tormentor_ping_accept')
					if fmt and replyBot ~= nil then
						local okFmt, msg = pcall(string.format, fmt, math.max(5, math.ceil(fullSim.killSec)), towerName)
						if common.SendTeamChatOnce(replyBot, 'tormentor_ping_reply', okFmt and msg or fmt, 1.0) then
							pcall(replyBot.ActionImmediate_Ping, replyBot, preStagingLoc.x, preStagingLoc.y, true)
						end
					end
				end
			end
		end

		local lockLevel = S.GetTormentorLockLevel()
		if lockLevel == "none" then
			State.tormentorStage = "gather"
			State.tormentorGatherStartedAt = nil
			State.tormentorFullBotsAt = nil
			State.tormentorAttackEnteredAt = nil
			State.tormentorPitArrivedAt = nil
			State.tormentorRegroupStallAt = nil
			State.tormentorHumanTriggered = false
			State.tormentorHumanWaitDeadline = nil
			State.tormentorLastHumanCallAt = nil

			-- Pre-spawn callout: within 60s before Tormentor spawns, if the team evaluates that our full squad
			-- cannot beat Tormentor safely, explicitly announce it ONCE in team chat so human players know why we aren't gathering!
			if bot ~= nil and not bot:IsNull() and bot:IsAlive()
			and now >= nextSpawn - 60.0 and now < nextSpawn
			and not S.IsRoshanCommitted()
			and State.tormentorWeakAnnouncedCycle ~= State.tormentorKilledCount then
				local eligibleCycle = (State.tormentorKilledCount == 0) or ((State.totalAllyNW - State.totalEnemyNW) < 14000)
				if eligibleCycle and not common.EvaluateTeamTormentorReadiness(nextSpawn, turbo, false) then
					local secLeft = math.max(1, math.ceil(nextSpawn - now))
					local fmt = Localization.Get('say_tormentor_prespawn_weak')
					if fmt then
						local okFmt, msg = pcall(string.format, fmt, secLeft)
						if common.SendTeamChatOnce(bot, 'tormentor_weak_pre_' .. tostring(State.tormentorKilledCount), okFmt and msg or fmt, 180) then
							State.tormentorWeakAnnouncedCycle = State.tormentorKilledCount
						end
					end
				end
			end

			local healLoc = State.tormentorPostKillLoc
			if healLoc ~= nil and now < (State.tormentorPostKillUntil or 0)
			and bot ~= nil and not bot:IsNull() and bot:IsAlive()
			and GetUnitToLocationDistance(bot, healLoc) <= 1350 then
				local myTeam = GetTeam()
				local ourAnc = GetAncient(myTeam)
				local baseThreat = J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
					or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1)
				local enemiesNear = J.GetLastSeenEnemiesNearLoc(healLoc, 2200)
				local botHp = J.GetHP(bot)
				local justKilledGrace = (now - (State.tormentorLastKillTime or -999)) <= 3.5
				if (not baseThreat) and (enemiesNear == nil or #enemiesNear == 0)
				and not State.tormentorLastKillOnEnemyHalf
				and (botHp < 0.90 or (justKilledGrace and botHp < 0.96)) then
					return { active = true, lockLevel = "none", phase = "post_kill_heal", tormentorLoc = healLoc, stagingLoc = healLoc, waitingLoc = healLoc, desire = 0.92, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, alliesReady = 0 }
				end
			end

			return { active = false, lockLevel = "none", phase = "inactive", desire = 0, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, alliesReady = 0 }
		end

		local pitLoc, stagingLoc, waitLoc, liveUnit, stagingTowerSlot = common.ResolveTormentorLocations(nextSpawn, now)

		-- Verify live status once past spawn time via direct bot check + unified lifecycle monitor (wards/heroes/enemies)
		if now >= nextSpawn + 4.0 and liveUnit == nil then
			if bot ~= nil and not bot:IsNull() and bot:IsAlive() and GetUnitToLocationDistance(bot, pitLoc) <= 950 then
				local creeps = bot:GetNearbyNeutralCreeps(1100)
				for _, c in pairs(creeps or {}) do
					if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'miniboss') then
						liveUnit = c
						State.tormentorUnit = c
						State.tormentorLastLiveLoc = c:GetLocation()
						State.tormentorSeenAliveThisCycle = true
						State.tormentorEmptyPitSightSince = nil
						break
					end
				end
			end
			if liveUnit == nil then
				local monLive, justKilled = S.MonitorTormentorLifecycle(now, true)
				if monLive ~= nil then
					liveUnit = monLive
				elseif justKilled then
					local healLoc = State.tormentorPostKillLoc
					local botHp = (bot ~= nil and not bot:IsNull()) and J.GetHP(bot) or 1.0
					local enemiesNear = healLoc and J.GetLastSeenEnemiesNearLoc(healLoc, 2200) or nil
					if healLoc ~= nil and not State.tormentorLastKillOnEnemyHalf and botHp < 0.96 and (enemiesNear == nil or #enemiesNear == 0) then
						return { active = true, lockLevel = "none", phase = "post_kill_heal", tormentorLoc = healLoc, stagingLoc = healLoc, waitingLoc = healLoc, desire = 0.92, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, alliesReady = 0 }
					end
					return { active = false, lockLevel = "none", phase = "already_taken", desire = 0, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, alliesReady = 0 }
				else
					pitLoc, stagingLoc, waitLoc, liveUnit, stagingTowerSlot = common.ResolveTormentorLocations(nextSpawn, now)
				end
			end
		end

		-- Clear competing macro campaigns while Tormentor is active
		State.pushCampaign = nil
		State.gankPlan = nil
		if lockLevel == "hard" then
			State.roshanCampaign = nil
		end

		-- Announce + ping exact staging tower 60s before spawn, and pit when attacking!
		if bot ~= nil and not bot:IsNull() and bot:IsAlive() then
			local cycleTag = tostring(State.tormentorKilledCount)
			if now < nextSpawn then
				local fmt = Localization.Get('say_tormentor_prestage')
				if fmt then
					local towerName = common.GetTowerDisplayName(stagingTowerSlot)
					local okFmt, msg = pcall(string.format, fmt, towerName)
					msg = okFmt and msg or fmt
					if common.SendTeamChatOnce(bot, 'tormentor_pre_' .. cycleTag, msg, 70) then
						pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
					end
				end
			else
				local msg = Localization.Get('say_tormentor_go')
				if msg and common.SendTeamChatOnce(bot, 'tormentor_go_' .. cycleTag, msg, 45) then
					pcall(bot.ActionImmediate_Ping, bot, pitLoc.x, pitLoc.y, true)
				end
			end
		end

		-- Subsequent Tormentors allow Tower Defense ("soft" lock)
		if lockLevel == "soft" and bot ~= nil and not bot:IsNull() then
			local myTeam = GetTeam()
			local ourAnc = GetAncient(myTeam)
			if S.IsAssignedDefender(bot)
			or J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
			or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1) then
				return {
					active = false,
					lockLevel = "soft",
					phase = "yield_defend",
					tormentorLoc = pitLoc,
					stagingLoc = stagingLoc,
					waitingLoc = waitLoc,
					desire = 0,
					canAttack = false,
					needHeal = false,
					criticalLow = false,
					respawnedTP = false,
					holdOutside = false,
					alliesReady = 0,
				}
			end
		end

		-- Per-bot HP < 50% OR MP < 50% fountain refill rule
		local needHeal = common.CheckBotNeedsFountainRefill(bot, State.tormentorHealFlags, pitLoc, State.tormentorStage ~= "attack")
		local criticalLow = false
		local respawnedTP = false
		if bot ~= nil and not bot:IsNull() then
			local pid = bot:GetPlayerID()
			local hp = J.GetHP(bot)
			local distToPit = GetUnitToLocationDistance(bot, pitLoc)
			criticalLow = (distToPit <= 1500 and hp < 0.18)
			respawnedTP = (State.tormentorPendingRespawnTP[pid] == true)
		end

		-- Count alive allies gathered at the nearest allied tower (`stagingLoc`) or already at pit,
		-- collect their actual unit handles to dynamically simulate whether the CURRENTLY gathered squad
		-- can safely kill remaining Tormentor shield without low-HP peel-off cascading!
		local aliveAllies = 0
		local aliveBots = 0
		local gatheredAllies = 0
		local gatheredBots = 0
		local missingHumans = {}
		local alliesAtPit = 0
		local approachingBotNearby = false
		local gatheredUnits = {}
		for pid, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil then
				aliveAllies = aliveAllies + 1
				if not ally.isHuman then aliveBots = aliveBots + 1 end
				local dPit = J.GetDistance(ally.loc, pitLoc)
				local dWait = J.GetDistance(ally.loc, waitLoc)
				local dStage = J.GetDistance(ally.loc, stagingLoc)
				local atPit = dPit <= 1350 or dWait <= 1050
				local atTower = dStage <= 1400
				if atPit then alliesAtPit = alliesAtPit + 1 end
				if (atTower or atPit) and not State.tormentorHealFlags[pid] and (ally.hp or 1.0) >= 0.45 then
					gatheredAllies = gatheredAllies + 1
					if not ally.isHuman then
						gatheredBots = gatheredBots + 1
					end
					if ally.unit ~= nil and not ally.unit:IsNull() then
						gatheredUnits[#gatheredUnits + 1] = ally.unit
					end
				elseif ally.isHuman then
					missingHumans[#missingHumans + 1] = ally
				elseif (not State.tormentorHealFlags[pid]) and (dStage <= 3000 or dPit <= 3000) then
					approachingBotNearby = true
				end
			end
		end

		-- Count visible enemies controlling the pit
		local enemiesAtPit = 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 6.0 then
				if J.GetDistance(enemy.lastLoc, pitLoc) <= 1250 then
					enemiesAtPit = enemiesAtPit + 1
				end
			end
		end

		local curStats = S.GetTormentorStatsAtTime(math.max(now, nextSpawn), turbo)
		local estRemShield = State.tormentorEstShield or curStats.shieldMax
		local alreadyDamaged = (liveUnit ~= nil and State.tormentorEstShield ~= nil and State.tormentorEstShield < curStats.shieldMax * 0.90)
		local cycleTag = tostring(State.tormentorKilledCount)

		-- Dynamically evaluate whether the CURRENTLY gathered squad can safely beat the remaining shield!
		local gatherSim = S.SimulateTormentorFight(gatheredUnits, estRemShield, false, math.max(now, nextSpawn), turbo, false, 1.0)
		local abortReason = nil

		-- Two-phase sticky state machine: "gather" (at nearest allied tower) -> "attack" (march to pit)
		if State.tormentorStage ~= "attack" then
			if State.tormentorGatherStartedAt == nil then
				State.tormentorGatherStartedAt = now
			end
			local gatherElapsed = now - State.tormentorGatherStartedAt
			local towerName = common.GetTowerDisplayName(stagingTowerSlot)

			-- Multi-human aware (0..5 humans): if current gathered squad cannot beat Tormentor and 1+ human
			-- players have not arrived yet, call out their exact position(s) + hero name(s) on a 10s countdown!
			local botsInsufficientWithoutHuman = State.tormentorNeedsHuman
				or (aliveAllies > aliveBots and gatheredBots >= aliveBots)
			local waitingForHuman = (#missingHumans > 0)
				and not gatherSim.canKill
				and (botsInsufficientWithoutHuman or State.tormentorHumanTriggered)
				and (State.tormentorHumanTriggered or (now >= nextSpawn - 15.0 and (gatheredBots >= math.max(1, aliveBots - 1) or now >= nextSpawn)))

			if waitingForHuman then
				if State.tormentorHumanWaitDeadline == nil then
					State.tormentorHumanWaitDeadline = math.max(now, nextSpawn) + humanWaitSec
				end
				if now >= State.tormentorHumanWaitDeadline then
					abortReason = "abort_gather_weak"
				elseif bot ~= nil and not bot:IsNull() and bot:IsAlive() then
					if State.tormentorLastHumanCallAt == nil or (now - State.tormentorLastHumanCallAt) >= 10.0 then
						local remSec = math.max(1, math.ceil(State.tormentorHumanWaitDeadline - now))
						local missingNames = common.FormatPositionPlayers(missingHumans)
						local fmt = Localization.Get('say_tormentor_call_human_countdown')
						if fmt then
							local okFmt, msg = pcall(string.format, fmt, missingNames, remSec, towerName)
							if common.SendTeamChatOnce(bot, 'tormentor_human_countdown_' .. cycleTag, okFmt and msg or fmt, 9.5) then
								pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
							end
						end
						State.tormentorLastHumanCallAt = now
					end
				end
			elseif #missingHumans == 0 or gatherSim.canKill then
				State.tormentorHumanWaitDeadline = nil
				State.tormentorLastHumanCallAt = nil
			elseif bot ~= nil and not bot:IsNull() and bot:IsAlive() and now >= nextSpawn - 45.0 and gatherElapsed >= 6.0 then
				if not gatherSim.canKill and gatheredAllies >= 2 and gatheredAllies < aliveAllies then
					local fmt = Localization.Get('say_tormentor_gather_wait')
					if fmt then
						local okFmt, msg = pcall(string.format, fmt, gatheredAllies, aliveAllies)
						common.SendTeamChatOnce(bot, 'tormentor_gather_wait_' .. cycleTag, okFmt and msg or fmt, 22)
					end
				end
			end

			-- Only leave staging tower once within 15s of spawn AND the CURRENTLY gathered squad passes SimulateTormentorFight!
			if abortReason == nil and now >= nextSpawn - 15.0 then
				if aliveBots >= 3 and gatheredBots >= aliveBots then
					if State.tormentorFullBotsAt == nil then
						State.tormentorFullBotsAt = now
					end
				else
					State.tormentorFullBotsAt = nil
				end

				local fullTeamReady = (gatheredAllies >= aliveAllies and aliveAllies >= 3)
				local botsReadyAfterGrace = (State.tormentorFullBotsAt ~= nil and (now - State.tormentorFullBotsAt) >= 8.0)
				local noBotStraggler = (not approachingBotNearby) or (now >= nextSpawn + 8.0)
				local gather4FastGo = false
				if (not gatherSim.canKill) and gatheredAllies >= 4 and now >= nextSpawn and gatherElapsed >= 14.0 and (not approachingBotNearby or gatherElapsed >= 24.0) then
					local sim4 = S.SimulateTormentorFight(gatheredUnits, estRemShield, false, math.max(now, nextSpawn), turbo, true, 1.0)
					if sim4.canKill and (sim4.killSec or 99) <= 18.0 and (sim4.peeledCount or 0) <= 1 then
						gather4FastGo = true; gatherSim = sim4
					end
				end

				if (gatherSim.canKill or gather4FastGo) and (fullTeamReady or botsReadyAfterGrace or gather4FastGo or (now >= nextSpawn and noBotStraggler)) then
					State.tormentorStage = "attack"
					State.tormentorAttackEnteredAt = now
					State.tormentorPitArrivedAt = nil
					State.tormentorHumanWaitDeadline = nil
					if bot ~= nil and not bot:IsNull() and bot:IsAlive() then
						local fmt = Localization.Get('say_tormentor_ready_go')
						if fmt then
							local okFmt, msg = pcall(string.format, fmt, #gatheredUnits, math.max(5, math.ceil(gatherSim.killSec)))
							if common.SendTeamChatOnce(bot, 'tormentor_ready_go_' .. cycleTag, okFmt and msg or fmt, 35) then
								pcall(bot.ActionImmediate_Ping, bot, pitLoc.x, pitLoc.y, true)
							end
						end
					end
				elseif State.tormentorHumanWaitDeadline == nil and now >= nextSpawn + 14.0 and gatherElapsed >= ((gatheredBots >= aliveBots) and 22.0 or (approachingBotNearby and 42.0 or 32.0)) and not gatherSim.canKill then
					-- Gathered squad STILL cannot safely beat Tormentor (non-human-wait case) -> abort BEFORE marching!
					abortReason = "abort_gather_weak"
				end
			end
		else
			if State.tormentorAttackEnteredAt == nil then
				State.tormentorAttackEnteredAt = now
			end
			-- If squad got wiped/scattered at a contested pit, fall back to "gather" at nearest tower instead of feeding 1-by-1!
			if alliesAtPit <= 1 and enemiesAtPit >= 2 and not alreadyDamaged and aliveAllies >= 2 then
				State.tormentorStage = "gather"
				State.tormentorGatherStartedAt = now
				State.tormentorFullBotsAt = nil
				State.tormentorAttackEnteredAt = nil
				State.tormentorPitArrivedAt = nil
			end
		end

		local inAttackPhase = (State.tormentorStage == "attack")
		if inAttackPhase and (now >= nextSpawn) and alliesAtPit >= 2 and State.tormentorPitArrivedAt == nil then
			State.tormentorPitArrivedAt = now
		end
		local isEngagingPit = inAttackPhase and (now >= nextSpawn) and (liveUnit ~= nil) and (alliesAtPit >= 2)
		local pitCanKill, pitHealthyCount, _, remShieldVal, shieldMaxVal, _, lowHpNearPit = common.EvaluatePitSquadCanKillTormentor(pitLoc, liveUnit, now, turbo, isEngagingPit)
		local canAttack = inAttackPhase and (now >= nextSpawn) and pitCanKill

		-- Fast battered-squad / stall abort:
		-- 1) If allies are at pit past spawn and LIVE squad fails SimulateTormentorFight (e.g. 2+ heroes dropped low HP),
		--    abort in 5.5s (NOT 20s stranded outside the aura while Tormentor full-regens!)
		-- 2) Combat timeout (38s) starts ONLY once >=2 allies ACTUALLY arrive at pit (`tormentorPitArrivedAt`);
		--    while still marching from a distant Base T3 (~11,600u), allow realistic travel time (`marchDist/250 + 22s`)!
		if abortReason == nil and inAttackPhase and (now >= nextSpawn) and (not canAttack) and (alliesAtPit >= 2 or lowHpNearPit >= 1) then
			local stallLimit = (alreadyDamaged or lowHpNearPit >= 2) and 5.5 or 14.0
			if State.tormentorRegroupStallAt == nil then
				State.tormentorRegroupStallAt = now
			elseif (now - State.tormentorRegroupStallAt) >= stallLimit then
				abortReason = (lowHpNearPit >= 1 or alreadyDamaged) and "abort_low_hp" or "abort_too_weak"
			end
		else
			State.tormentorRegroupStallAt = nil
		end
		if abortReason == nil and inAttackPhase and (now >= nextSpawn) and State.tormentorAttackEnteredAt ~= nil then
			local shieldStillHigh = (liveUnit == nil or (remShieldVal or 9999) > (shieldMaxVal or 4000) * 0.35)
			if State.tormentorPitArrivedAt ~= nil then
				if (now - State.tormentorPitArrivedAt) >= 38.0 and shieldStillHigh then
					abortReason = "abort_timeout"
				end
			else
				local marchDist = (stagingLoc ~= nil and pitLoc ~= nil) and J.GetDistance(stagingLoc, pitLoc) or 3000
				local marchLimit = math.max(42.0, marchDist / 250.0 + 22.0)
				if (now - math.max(nextSpawn, State.tormentorAttackEnteredAt)) >= marchLimit and shieldStillHigh then
					abortReason = "abort_timeout"
				end
			end
		end
		if abortReason ~= nil then
			if bot ~= nil and not bot:IsNull() and bot:IsAlive() then
				local chatKey = (abortReason == "abort_low_hp") and 'say_tormentor_abort_hp' or 'say_tormentor_abort_weak'
				local msg = Localization.Get(chatKey)
				if msg then
					common.SendTeamChatOnce(bot, 'tormentor_abort_' .. cycleTag, msg, 35)
				end
			end
			State.tormentorFailCount = (State.tormentorFailCount or 0) + 1
			local cd = (State.tormentorFailCount >= 2) and (turbo and 150.0 or 270.0) or (turbo and 100.0 or 180.0)
			State.tormentorUnkillableUntil = now + cd
			State.tormentorLockActive = false
			State.tormentorHumanTriggered = false
			State.tormentorHumanWaitDeadline = nil
			State.tormentorLastHumanCallAt = nil
			State.tormentorWindowOpenedAt = nil
			State.tormentorStage = "gather"
			State.tormentorGatherStartedAt = nil
			State.tormentorFullBotsAt = nil
			State.tormentorAttackEnteredAt = nil
			State.tormentorPitArrivedAt = nil
			State.tormentorRegroupStallAt = nil
			State.tormentorEstShield = nil
			return { active = false, lockLevel = "none", phase = abortReason, desire = 0, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, pastSpawn = (now >= nextSpawn + 3.0), alliesReady = pitHealthyCount }
		end
		-- Per-bot `pre_shove` wave clear BEFORE leaving lane to gather for Tormentor!
		-- Each laner shoves out their current nearby lane wave during [nextSpawn-42s .. nextSpawn-14s]
		-- so enemy waves cannot walk down 2-3 undefended towers while we kill Tormentor in 1-2 minutes!
		local needPreShove, shoveLoc = false, nil
		if State.tormentorStage ~= "attack" and not needHeal and bot ~= nil and not bot:IsNull() and bot:IsAlive()
		and now < nextSpawn - 14.0 and GetUnitToLocationDistance(bot, stagingLoc) > 1500 then
			local enemyWave = bot:GetNearbyLaneCreeps(1350, true) or {}
			if #enemyWave >= 1 then
				local enemiesRightHere = bot:GetNearbyHeroes(1100, true, BOT_MODE_NONE) or {}
				if #enemiesRightHere <= 1 or J.GetHP(bot) >= 0.65 then
					needPreShove = true
					shoveLoc = J.GetCenterOfUnits(enemyWave)
				end
			else
				-- Also catch an incoming wave right near our own side of our closest lane (<=2000u away)
				local myTeamPre = GetTeam()
				local ourF = J.GetTeamFountain()
				local enF = J.GetEnemyFountain()
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					local lf = GetLaneFrontLocation(myTeamPre, ln, 0)
					if lf ~= nil and GetUnitToLocationDistance(bot, lf) <= 1900
					and ourF ~= nil and enF ~= nil and J.GetDistance(lf, ourF) < J.GetDistance(lf, enF) - 600 then
						local eNearLn = J.GetEnemiesNearLoc(lf, 1300) or {}
						if #eNearLn <= 1 then
							needPreShove = true
							shoveLoc = lf
							break
						end
					end
				end
			end
		end

		-- En-route ambush yield: NEVER let a 0.97 hard-lock force a lone bot marching cross-map (>1800u from pit
		-- and >1600u from staging tower) to zombie-walk through enemy heroes without retreating or casting spells!
		if bot ~= nil and not bot:IsNull() and bot:IsAlive()
		and GetUnitToLocationDistance(bot, pitLoc) > 1800
		and GetUnitToLocationDistance(bot, stagingLoc) > 1600 then
			local enEnroute = bot:GetNearbyHeroes(1150, true, BOT_MODE_NONE) or {}
			if #enEnroute >= 1 then
				local alEnroute = bot:GetNearbyHeroes(1150, false, BOT_MODE_NONE) or {}
				if bot:WasRecentlyDamagedByAnyHero(2.5) or #enEnroute > #alEnroute or J.GetHP(bot) < 0.55 then
					return { active = false, lockLevel = "none", phase = "enroute_threat", desire = 0, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, pastSpawn = (now >= nextSpawn + 3.0), alliesReady = pitHealthyCount }
				end
			end
		end

		-- If we are in attack phase past spawn and bots are at the pit, but LIVE DPS/HP cannot burst Tormentor
		-- without wiping to Reflect + Radiance -> STOP attacking & exit the 1200u Radiance aura to wait for full squad!
		local exitAura = inAttackPhase and (now >= nextSpawn) and (not canAttack) and (alliesAtPit >= 1)
		local phase = inAttackPhase and (canAttack and "attack" or (exitAura and "regroup_aura" or "march"))
			or (needPreShove and "pre_shove" or "gather")
		-- Hard lock: 0.97 beats all modes; Soft lock: 0.76 yields cleanly to Defend (0.78/0.86/0.96) while blocking Push/Farm/Ward/Rune/Roam
		local desire = (lockLevel == "hard") and 0.97 or 0.76

		return {
			active = true,
			lockLevel = lockLevel,
			phase = phase,
			tormentorLoc = pitLoc,
			stagingLoc = stagingLoc,
			waitingLoc = waitLoc,
			shoveLoc = shoveLoc,
			tormentorUnit = liveUnit,
			alliesReady = alliesAtPit,
			canAttack = canAttack,
			needHeal = needHeal,
			criticalLow = criticalLow,
			respawnedTP = respawnedTP,
			holdOutside = false,
			exitAura = exitAura,
			pastSpawn = (now >= nextSpawn + 3.0),
			desire = desire,
		}
	end
	-- Safe TP extraction right after killing an enemy-half Tormentor before enemies bottle up the corner exit!
	function S.ShouldTPExtractAfterEnemyTormentor(bot)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
		local now = DotaTime()
		if not State.tormentorLastKillOnEnemyHalf or State.tormentorPostKillLoc == nil then return false end
		if (now - (State.tormentorLastKillTime or -999)) > 16.0 then return false end
		if GetUnitToLocationDistance(bot, State.tormentorPostKillLoc) > 2600 then return false end
		if bot:DistanceFromFountain() < 8000 then return false end
		local aliveEn = (S.EvaluateHighGroundPush ~= nil) and (S.EvaluateHighGroundPush().aliveEnemies or 5) or 5
		if aliveEn < 3 then return false end
		return J.GetHP(bot) < 0.85 or aliveEn >= 4
	end

	-- Compact wrapper keeping file <1000L
	function S.IsTormentorPostKillEnemyCorner() return State.tormentorLastKillOnEnemyHalf == true end
end

return M
