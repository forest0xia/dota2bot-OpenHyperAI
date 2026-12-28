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
		-- Miniboss Alleviation leaves a 900u healing aura for 15s where Tormentor died -> hold up to 12s to soak free heal!
		State.tormentorPostKillLoc = killedHereLoc
		State.tormentorPostKillUntil = (killedHereLoc ~= nil) and (t + 12.0) or 0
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

	-- Passive + active Tormentor lifecycle monitor (runs inside UpdateTracker EVERY tick regardless of lockLevel!).
	-- Fixes:
	--   1. Seeing the enemy kill Tormentor under wards/Watcher/hero vision (>500u) or while lockLevel == "none"
	--      now IMMEDIATELY records the kill instead of thinking Tormentor is still alive!
	--   2. Seeing an empty active-corner pit under direct vision (`IsLocationVisible(pitLoc)`) outside the +-20s
	--      5-min day/night transition window marks Tormentor dead immediately without sending all 5 bots to the
	--      wrong inactive opposite corner.
	--   3. Observing a live Tormentor earlier than estimated self-corrects `tormentorLastKillTime`.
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

	-- Returns:
	--   "hard" : First Tormentor window (once team DPS/HP meets unified 7.42 kill threshold, until 1st Tormentor dies) -> blocks ALL other modes!
	--   "soft" : Subsequent Tormentors when team has NO economic advantage (<4000 lead) AND meets DPS/HP threshold -> allows tower defense!
	--   "none" : No Tormentor lock active (or team cannot beat Tormentor -> NEVER enter gather logic!).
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

		if now < nextSpawn - 60.0 or now < (State.tormentorUnkillableUntil or -100) or now < (State.tormentorDropCooldownUntil or -100) then
			State.tormentorLockActive = false
			State.tormentorHumanTriggered = false
			return "none"
		end

		local wasLocked = (State.tormentorLockActive == true)
		local humanTriggered = (State.tormentorHumanTriggered == true)
		-- Do not START a new bot-initiated Tormentor gather within 55s of the 5-minute day/night Tormentor teleport
		if not wasLocked and not humanTriggered and now >= firstSpawn and (now % 300) >= 245 then
			State.tormentorLockActive = false
			return "none"
		end

		-- First-Tormentor "hard" lock is ONLY valid during the early/mid first-spawn window (<=25m normal, <=12.5m turbo)
		-- and before 2 failed kill attempts (prevents underpowered lineups from hard-locking 10+ min on Tormentor!).
		local firstHardCutoff = turbo and (12.5 * 60) or (25 * 60)
		local eligibleForHard = (State.tormentorKilledCount == 0 and now <= firstHardCutoff and (State.tormentorFailCount or 0) < 2)

		-- Never pull 5 heroes off an active High-Ground (T3+) push campaign for a non-hard bot-initiated Tormentor!
		local pCamp = State.pushCampaign
		if not eligibleForHard and not humanTriggered and pCamp ~= nil and pCamp.active and (pCamp.targetTier or 0) >= 3 then
			if wasLocked then
				State.tormentorDropCooldownUntil = now + (turbo and 35.0 or 60.0)
			end
			State.tormentorLockActive = false
			return "none"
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
				State.tormentorRegroupStallAt = nil
				State.tormentorEstShield = nil
				return "none"
			end
		elseif State.tormentorWindowOpenedAt == nil then
			State.tormentorWindowOpenedAt = now
		end

		-- Failsafe #2: If >180s past window open (after spawn) with no live Tormentor actively engaged, release lock cleanly
		local timeoutAnchor = math.max(nextSpawn, State.tormentorWindowOpenedAt or nextSpawn)
		if now > timeoutAnchor + 180.0 and not (State.tormentorUnit ~= nil and J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive()) then
			S.RecordTormentorKilled(now)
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
		-- Subsequent (or late-game >25m) Tormentors: ONLY gather when team does NOT have a strong economic lead.
		-- Apply strong entry/exit hysteresis + drop cooldown so fog NW updates never ping-pong 5 heroes across the map!
		local totalLead = State.totalAllyNW - State.totalEnemyNW
		if wasLocked then
			if State.tormentorStage == "attack" or totalLead < 5500 then
				State.tormentorLockActive = true
				return "soft"
			end
			State.tormentorDropCooldownUntil = now + (turbo and 35.0 or 60.0)
			State.tormentorLockActive = false
			return "none"
		end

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
		if not baseThreat and activeDefenders < 2 and totalLead < 3500 then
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
				local eligibleCycle = (State.tormentorKilledCount == 0) or ((State.totalAllyNW - State.totalEnemyNW) < 3500)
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

			-- Post-kill Alleviation healing zone (7.42: 900u radius, 15s duration):
			-- Stay inside the free healing aura for a few seconds after killing Tormentor instead of walking home injured!
			local healLoc = State.tormentorPostKillLoc
			if healLoc ~= nil and now < (State.tormentorPostKillUntil or 0)
			and bot ~= nil and not bot:IsNull() and bot:IsAlive()
			and GetUnitToLocationDistance(bot, healLoc) <= 1350 then
				local myTeam = GetTeam()
				local ourAnc = GetAncient(myTeam)
				local baseThreat = J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
					or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1)
				local enemiesNear = J.GetEnemiesNearLoc(healLoc, 1200)
				local botHp = J.GetHP(bot)
				local justKilledGrace = (now - (State.tormentorLastKillTime or -999)) <= 3.5
				if (not baseThreat) and (enemiesNear == nil or #enemiesNear == 0)
				and (botHp < 0.90 or (justKilledGrace and botHp < 0.96)) then
					return {
						active = true,
						lockLevel = "none",
						phase = "post_kill_heal",
						tormentorLoc = healLoc,
						stagingLoc = healLoc,
						waitingLoc = healLoc,
						desire = 0.92,
						canAttack = false,
						needHeal = false,
						criticalLow = false,
						respawnedTP = false,
						holdOutside = false,
						exitAura = false,
						alliesReady = 0,
					}
				end
			end

			return {
				active = false,
				lockLevel = "none",
				phase = "inactive",
				desire = 0,
				canAttack = false,
				needHeal = false,
				criticalLow = false,
				respawnedTP = false,
				holdOutside = false,
				alliesReady = 0,
			}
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
					local enemiesNear = healLoc and J.GetEnemiesNearLoc(healLoc, 1200) or nil
					if healLoc ~= nil and botHp < 0.96 and (enemiesNear == nil or #enemiesNear == 0) then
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

				if gatherSim.canKill and (fullTeamReady or botsReadyAfterGrace or (now >= nextSpawn and noBotStraggler)) then
					State.tormentorStage = "attack"
					State.tormentorAttackEnteredAt = now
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
				elseif State.tormentorHumanWaitDeadline == nil and now >= nextSpawn + 28.0 and gatherElapsed >= 42.0 and not gatherSim.canKill then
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
			end
		end

		local inAttackPhase = (State.tormentorStage == "attack")
		local isEngagingPit = inAttackPhase and (now >= nextSpawn) and (liveUnit ~= nil) and (alliesAtPit >= 2)
		local pitCanKill, pitHealthyCount, _, remShieldVal, shieldMaxVal, _, lowHpNearPit = common.EvaluatePitSquadCanKillTormentor(pitLoc, liveUnit, now, turbo, isEngagingPit)
		local canAttack = inAttackPhase and (now >= nextSpawn) and pitCanKill

		-- Fast battered-squad / stall abort:
		-- 1) If allies are at pit past spawn and LIVE squad fails SimulateTormentorFight (e.g. 2+ heroes dropped low HP),
		--    abort in 5.5s (NOT 20s stranded outside the aura while Tormentor full-regens!)
		-- 2) If attack phase past spawn exceeds 55s with Tormentor still >35% shield (or unspotted), abort cleanly!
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
			local engagedElapsed = now - math.max(nextSpawn, State.tormentorAttackEnteredAt)
			if engagedElapsed >= 55.0 and (liveUnit == nil or (remShieldVal or 9999) > (shieldMaxVal or 4000) * 0.35) then
				abortReason = "abort_timeout"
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
			State.tormentorRegroupStallAt = nil
			State.tormentorEstShield = nil
			return { active = false, lockLevel = "none", phase = abortReason, desire = 0, canAttack = false, needHeal = false, criticalLow = false, respawnedTP = false, holdOutside = false, exitAura = false, pastSpawn = (now >= nextSpawn + 3.0), alliesReady = pitHealthyCount }
		end
		-- If we are in attack phase past spawn and bots are at the pit, but LIVE DPS/HP cannot burst Tormentor
		-- without wiping to Reflect + Radiance -> STOP attacking & exit the 1200u Radiance aura to wait for full squad!
		local exitAura = inAttackPhase and (now >= nextSpawn) and (not canAttack) and (alliesAtPit >= 1)
		local phase = inAttackPhase and (canAttack and "attack" or (exitAura and "regroup_aura" or "march")) or "gather"
		-- Hard lock: 0.97 beats all modes; Soft lock: 0.76 yields cleanly to Defend (0.78/0.86/0.96) while blocking Push/Farm/Ward/Rune/Roam
		local desire = (lockLevel == "hard") and 0.97 or 0.76

		return {
			active = true,
			lockLevel = lockLevel,
			phase = phase,
			tormentorLoc = pitLoc,
			stagingLoc = stagingLoc,
			waitingLoc = waitLoc,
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
end

return M
