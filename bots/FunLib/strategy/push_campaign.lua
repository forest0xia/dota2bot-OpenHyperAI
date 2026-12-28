-- ============================================================================
-- strategy/push_campaign.lua
-- High-ground economic gate and sticky team push campaign state machine.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

function M.Init(S, State, common)
	local function GetLaneObjectiveBuilding(lane, tier)
		local enemyTeam = GetOpposingTeam()
		if tier <= 3 then
			local tSlots = common.LANE_TOWER_SLOTS[lane] or common.LANE_TOWER_SLOTS[LANE_MID]
			local tw = GetTower(enemyTeam, tSlots[tier])
			if tw ~= nil then return tw end
			if tier == 3 then
				local rSlots = common.LANE_RAX_SLOTS[lane] or common.LANE_RAX_SLOTS[LANE_MID]
				local rm = GetBarracks(enemyTeam, rSlots[1])
				if rm ~= nil then return rm end
				local rr = GetBarracks(enemyTeam, rSlots[2])
				if rr ~= nil then return rr end
			end
		end
		return GetAncient(enemyTeam)
	end

	local function GetLaneObjectiveLocation(lane, tier)
		local b = GetLaneObjectiveBuilding(lane, tier)
		if b ~= nil then return b:GetLocation() end
		return GetLaneFrontLocation(GetTeam(), lane, 0)
	end

	-- ============================================================================
	-- 4. High-Ground Economic Gate & Sticky Team Push Campaign (with Rally Cooldown!)
	--    Evaluates honest team-wide alive NW (NO deduction for absent live humans);
	--    human participation is handled via Tormentor-style rally callouts + multi-minute
	--    cooldown on gather timeout inside GetHighGroundStagingStatus!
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
				-- Dead enemy reviving in <15s spawns inside base to defend HG
				b = b + enemy.nw * ((15.0 - enemy.reviveTime) / 15.0)
			end
		end

		local turbo = common.IsTurbo()
		local lead = a - b
		local wipeWindow = (b == 0 and aliveAllies >= 2) or (aliveEnemies <= 1 and aliveAllies >= 2)
		local onRallyCooldown = (now < (State.hgRallyCooldownUntil or -100)) and not wipeWindow

		local allowed = false
		if not onRallyCooldown then
			if wipeWindow then
				allowed = true
			elseif aliveEnemies == 2 and aliveAllies >= 3 and lead > 500 then
				allowed = true
			elseif aliveEnemies == 3 and aliveAllies >= 4 and lead > 2500 then
				allowed = true
			elseif aliveAllies >= aliveEnemies then
				local earlyFullDef = (now < (turbo and 10 * 60 or 18 * 60)) and aliveEnemies >= 5
				local reqLead = earlyFullDef and (J.DoesTeamHaveAegis() and 4500 or 7000) or 5000
				allowed = lead > reqLead
			else
				-- Alive teammates outnumbered (dead ally/core): never force early outnumbered HG;
				-- late game requires >=4 alive crushing 5 defenders by >8500 NW!
				local minShortTime = turbo and (12 * 60) or (22 * 60)
				allowed = (now >= minShortTime) and (aliveAllies >= 4) and (lead > 8500)
			end
		end

		State.hgCache = {
			allowed = allowed,
			onRallyCooldown = onRallyCooldown,
			allyPower = math.floor(a),
			enemyPower = math.floor(b),
			lead = math.floor(lead),
			aliveAllies = aliveAllies,
			aliveEnemies = aliveEnemies,
		}
		return State.hgCache
	end

	-- Check if our pushing squad is battered/low-HP after a fight AND enemy high-value cores
	-- are about to respawn (or already back at full HP). Even with a net worth lead, fighting
	-- full-HP respawned cores on low HP is a bad trade — disband & reset cleanly!
	local function EvaluateEnemyRespawnDisband(lane, tier, now)
		local allRazed = S.AreAllLanesRazed()
		local enemyTeam = GetOpposingTeam()
		local enemyAncient = GetAncient(enemyTeam)
		if allRazed and enemyAncient ~= nil and enemyAncient:CanBeSeen() and enemyAncient:GetMaxHealth() > 0 then
			if enemyAncient:GetHealth() / enemyAncient:GetMaxHealth() < 0.25 then
				return false
			end
		end

		-- 1. Identify enemy high-value targets (top 2 NW + any 3rd enemy >= 72% of top NW)
		local sortedEnemies = {}
		local aliveEnemies = 0
		for _, enemy in pairs(State.enemies) do
			sortedEnemies[#sortedEnemies + 1] = enemy
			if enemy.alive then
				aliveEnemies = aliveEnemies + 1
			end
		end
		table.sort(sortedEnemies, function(a, b)
			local nwa = a.nw or 0
			local nwb = b.nw or 0
			if nwa ~= nwb then return nwa > nwb end
			return (a.level or 1) > (b.level or 1)
		end)
		if #sortedEnemies == 0 then return false end

		local turbo = common.IsTurbo()
		local warnWindow = (tier >= 3) and (turbo and 9.0 or 12.0)
			or ((tier == 2) and (turbo and 8.0 or 10.0) or (turbo and 6.0 or 8.0))

		local topNW = sortedEnemies[1].nw or 0
		local aliveHV = 0
		local imminentHV = 0
		local minHVRevive = math.huge
		for i = 1, #sortedEnemies do
			local e = sortedEnemies[i]
			local isHV = (i <= 2) or (i == 3 and topNW > 0 and (e.nw or 0) >= topNW * 0.72)
			if isHV then
				if e.alive then
					aliveHV = aliveHV + 1
				else
					local rev = e.reviveTime or 999
					if rev < minHVRevive then minHVRevive = rev end
					if rev <= warnWindow then
						imminentHV = imminentHV + 1
					end
				end
			end
		end

		local imminentTotal = 0
		for _, e in pairs(sortedEnemies) do
			if (not e.alive) and (e.reviveTime or 999) <= warnWindow then
				imminentTotal = imminentTotal + 1
			end
		end

		-- While enemy high-value targets are dead with plenty of time left, pushing is pressure-free -> KEEP PUSHING!
		local enemyThreatImminent = (imminentHV >= 1 and (aliveEnemies + imminentTotal) >= 2)
		local enemyThreatAlive = (aliveHV >= 1 and aliveEnemies >= 2)
		if not enemyThreatImminent and not enemyThreatAlive then
			return false
		end

		-- 2. Measure our pushing squad's health near the objective (fallback to all alive allies)
		local objLoc = GetLaneObjectiveLocation(lane, tier)
		local nearCount, nearHP, nearLow, nearHealthy = 0, 0, 0, 0
		local allCount, allHP, allLow, allHealthy = 0, 0, 0, 0
		for _, ally in pairs(State.allies) do
			if ally.alive then
				local hp = ally.hp or 1.0
				allCount = allCount + 1
				allHP = allHP + hp
				if hp < 0.48 then allLow = allLow + 1 end
				if hp >= 0.65 then allHealthy = allHealthy + 1 end
				if objLoc ~= nil and ally.loc ~= nil and J.GetDistance(ally.loc, objLoc) <= 2800 then
					nearCount = nearCount + 1
					nearHP = nearHP + hp
					if hp < 0.48 then nearLow = nearLow + 1 end
					if hp >= 0.65 then nearHealthy = nearHealthy + 1 end
				end
			end
		end

		local squadCount = (nearCount >= 2) and nearCount or allCount
		local squadAvgHP = (nearCount >= 2) and (nearHP / nearCount) or (allCount > 0 and (allHP / allCount) or 1.0)
		local squadLow = (nearCount >= 2) and nearLow or allLow
		local squadHealthy = (nearCount >= 2) and nearHealthy or allHealthy
		if squadCount == 0 then return false end

		local batteredSquad = (squadHealthy <= 1)
			and ((squadAvgHP < 0.52) or (squadAvgHP < 0.58 and squadLow >= math.max(2, math.ceil(squadCount * 0.6))))
		if not batteredSquad then
			return false
		end

		-- Allow 3-4s to finish a nearly-dead building (<16% HP) if no HV enemy is alive yet and respawn > 4s away
		local objBuilding = GetLaneObjectiveBuilding(lane, tier)
		if objBuilding ~= nil and objBuilding:CanBeSeen() and objBuilding:GetMaxHealth() > 0 then
			if (objBuilding:GetHealth() / objBuilding:GetMaxHealth()) < 0.16 and aliveHV == 0 and minHVRevive > 4.0 then
				return false
			end
		end

		if enemyThreatImminent then
			return true
		end
		-- Enemy high-value core already up with teammates while our pushing squad is critically battered (<45% avg HP)
		if enemyThreatAlive and squadAvgHP < 0.45 then
			return true
		end
		return false
	end

	function S.ShouldDisbandLowHPPush(bot)
		return DotaTime() < (State.lowHPDisbandUntil or -100)
	end

	local function AnnouncePushCampaign(bot, lane, tier, allRazed, isCounterPush)
		if bot == nil then return end
		local laneName = common.GetLaneDisplayName(lane)
		local pingLoc = GetLaneObjectiveLocation(lane, tier)
		local msg = nil
		local key = nil

		if allRazed or tier >= 4 then
			msg = Localization.Get('say_push_end')
			key = 'push_campaign_end'
		elseif tier == 3 then
			local fmt = Localization.Get('say_push_highground')
			if fmt then msg = string.format(fmt, laneName) end
			key = 'push_campaign_hg_' .. tostring(lane)
		elseif isCounterPush then
			local fmt = Localization.Get('say_counter_push')
			if fmt then msg = string.format(fmt, laneName, tier) end
			key = 'push_campaign_counter_' .. tostring(lane) .. '_' .. tostring(tier)
		else
			local fmt = Localization.Get('say_push_outer')
			if fmt then msg = string.format(fmt, laneName, tier) end
			key = 'push_campaign_outer_' .. tostring(lane) .. '_' .. tostring(tier)
		end

		if msg and common.SendTeamChatOnce(bot, key, msg, 30) then
			if pingLoc ~= nil then
				pcall(bot.ActionImmediate_Ping, bot, pingLoc.x, pingLoc.y, true)
			end
		end
	end

	local function GetAlliedFrontTowerOnLane(team, lane)
		local slots = common.LANE_TOWER_SLOTS[lane]
		if slots == nil then return nil end
		for i = 1, #slots do
			local tw = GetTower(team, slots[i])
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
				return tw
			end
		end
		return nil
	end

	-- Returns true when >=2 enemies are actively pushing / contesting OUR side of `lane`
	-- (near our front allied tower on `lane`, or pushing along `lane` on our half of the map).
	-- Prevents behind-team `counter_push` from walking down the EXACT same lane the enemy is pushing
	-- (which caused mutual creep-cutting in front of each other's T2 towers at 23:00!).
	function S.IsEnemyPushingOurLane(lane)
		local myTeam = GetTeam()
		local enemyTeam = GetOpposingTeam()
		local ourAnc = GetAncient(myTeam)
		local enemyAnc = GetAncient(enemyTeam)
		local ourAncLoc = ourAnc and ourAnc:GetLocation() or J.GetTeamFountain()
		local enemyAncLoc = enemyAnc and enemyAnc:GetLocation() or nil
		local ownTower = GetAlliedFrontTowerOnLane(myTeam, lane)
		local ownTowerLoc = ownTower and ownTower:GetLocation() or ourAncLoc
		local enemyLaneFront = GetLaneFrontLocation(enemyTeam, lane, 0)
		local enemyFrontOnOurHalf = (enemyLaneFront ~= nil and enemyAncLoc ~= nil)
			and (J.GetDistance(enemyLaneFront, ourAncLoc) < J.GetDistance(enemyLaneFront, enemyAncLoc) + 900)

		local enemiesOnOurLane = 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and (enemy.lastSeenAgo or 999) <= 10.0 then
				local eLoc = enemy.lastLoc
				local nearOwnTower = (ownTowerLoc ~= nil and J.GetDistance(eLoc, ownTowerLoc) <= 2300)
				local nearEnemyFrontOnOurSide = enemyFrontOnOurHalf and (J.GetDistance(eLoc, enemyLaneFront) <= 1900)
				local onThisLaneOurHalf = false
				if enemyAncLoc ~= nil and GetAmountAlongLane ~= nil then
					local okAmt, lInfo = pcall(GetAmountAlongLane, lane, eLoc)
					if okAmt and lInfo ~= nil and (lInfo.distance or 9999) <= 1350
					and J.GetDistance(eLoc, ourAncLoc) < J.GetDistance(eLoc, enemyAncLoc) + 600 then
						onThisLaneOurHalf = true
					end
				end
				if nearOwnTower or nearEnemyFrontOnOurSide or onThisLaneOurHalf then
					enemiesOnOurLane = enemiesOnOurLane + 1
				end
			end
		end
		return enemiesOnOurLane >= 2, enemiesOnOurLane
	end


	local function CountAliveAlliesNearLoc(loc, radius)
		if loc == nil then return 0 end
		local count = 0
		for _, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= radius then
				count = count + 1
			end
		end
		return count
	end

	local ROSH_KILLER_HEROES = {
		npc_dota_hero_ursa = true,
		npc_dota_hero_templar_assassin = true,
		npc_dota_hero_troll_warlord = true,
		npc_dota_hero_huskar = true,
		npc_dota_hero_lycan = true,
		npc_dota_hero_nevermore = true,
		npc_dota_hero_slardar = true,
		npc_dota_hero_alchemist = true,
		npc_dota_hero_meepo = true,
		npc_dota_hero_lone_druid = true,
	}

	local function CountAliveOuterTowers(team)
		local n = 0
		for _, sl in ipairs({ TOWER_TOP_1, TOWER_TOP_2, TOWER_MID_1, TOWER_MID_2, TOWER_BOT_1, TOWER_BOT_2 }) do
			if GetTower(team, sl) ~= nil then
				n = n + 1
			end
		end
		return n
	end

	local function IsEnemyPressingAnyT2OrHGLane()
		local myTeam = GetTeam()
		for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local slots = common.LANE_TOWER_SLOTS[lane]
			local t1 = GetTower(myTeam, slots[1])
			-- Check any lane where T1 has already fallen (enemies pressing T2 or T3!)
			if t1 == nil or t1:IsNull() or not t1:IsAlive() then
				local pushed, cnt = S.IsEnemyPushingOurLane(lane)
				if pushed and cnt >= 2 then
					return true, lane, cnt
				end
			end
		end
		return false, nil, 0
	end

	local function IsEnemyThreateningOurHighGround()
		local myTeam = GetTeam()
		if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1 then
			return true
		end
		for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local t3 = GetTower(myTeam, common.LANE_TOWER_SLOTS[lane][3])
			if t3 ~= nil and not t3:IsNull() and t3:IsAlive() then
				if J.Utils.CountEnemyHeroesNear(t3:GetLocation(), 1850) >= 2 then
					return true
				end
			end
		end
		return false
	end

	local function CanTeamTakeRoshanNow(now, isWindow)
		local turbo = common.IsTurbo()
		local aliveUnits = {}
		local totalLevel = 0
		for _, ally in pairs(State.allies) do
			if ally.alive and ally.unit ~= nil and not ally.unit:IsNull() then
				aliveUnits[#aliveUnits + 1] = ally.unit
				totalLevel = totalLevel + (ally.level or (ally.unit.GetLevel and ally.unit:GetLevel()) or 1)
			end
		end
		if #aliveUnits < 4 then return false end
		local avgLevel = totalLevel / #aliveUnits

		-- Always verify real 7.42 Roshan armor/HP/sustain feasibility (prevents Lv10-11 paper squads dying to Roshan!)
		local eval = S.EvaluateRoshanSquadCanKill and S.EvaluateRoshanSquadCanKill(aliveUnits, now, turbo, true) or nil
		if eval ~= nil and not eval.canKill then
			return false
		end

		if isWindow then
			return avgLevel >= (turbo and 9.0 or 10.0) and (eval == nil or eval.killSec <= 35.0)
		end

		-- Pure stalemate Roshan (5v5 enemies alive): require mid-game timing, faster clean kill (<=30s),
		-- no active enemy T2/T3 lane push against us, and not trailing heavily!
		if IsEnemyPressingAnyT2OrHGLane() or IsEnemyThreateningOurHighGround() then
			return false
		end
		local stalemateMinTime = turbo and (9.5 * 60) or (18 * 60)
		if now < stalemateMinTime then
			return false
		end
		if avgLevel < (turbo and 10.5 or 11.5) then
			return false
		end
		if eval ~= nil and eval.killSec > 30.0 then
			return false
		end
		local myTeam = GetTeam()
		local enemyTeam = GetOpposingTeam()
		local nwLead = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		if nwLead < -2000 then
			return false
		end
		if CountAliveOuterTowers(myTeam) + 2 <= CountAliveOuterTowers(enemyTeam) then
			return false
		end
		return true
	end

	-- Helper used by PushCampaign to hand off cleanly to Roshan right after a tower/barracks falls
	-- (or when no push is active and Roshan stalemate/window is ready).
	local function IsTeamRoshanReadyNow(now)
		if not J.IsRoshanAlive() then return false end
		if S.GetTormentorLockLevel() == "hard" then return false end
		if now < (State.roshanAbortCooldownUntil or -100) then return false end
		if (now % 300) >= 250 then return false end
		local turbo = common.IsTurbo()
		local minRoshTime = turbo and (8 * 60) or (14 * 60)
		if now < minRoshTime then return false end

		local aliveAllies = 0
		local longDeadEnemies = 0
		local longDeadThreshold = turbo and 15.0 or 30.0
		for _, ally in pairs(State.allies) do
			if ally.alive then aliveAllies = aliveAllies + 1 end
		end
		if aliveAllies < 5 then return false end

		for _, enemy in pairs(State.enemies) do
			if not enemy.alive and enemy.reviveTime > longDeadThreshold then
				longDeadEnemies = longDeadEnemies + 1
			end
		end
		local stalemateNeeded = turbo and (2.5 * 60) or (5 * 60)
		local isStalemate = State.stalemateSince ~= nil and (now - State.stalemateSince) >= stalemateNeeded
		local isWindow = longDeadEnemies >= 2
		if not (isStalemate or isWindow) then return false end
		if not CanTeamTakeRoshanNow(now, isWindow) then return false end

		local myTeam = GetTeam()
		local ourAncient = GetAncient(myTeam)
		local baseSafe = J.Utils.CountEnemyHeroesOnHighGround(myTeam) == 0
			and (ourAncient == nil or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2400) == 0)
		return baseSafe
	end

	local function MakeIdleCampaign(reason, hgEval, teamPower)
		return {
			active = false,
			lane = nil,
			targetTier = 0,
			reason = reason,
			hgAllowed = hgEval.allowed,
			lead = hgEval.lead,
			teamPowerRatio = teamPower.ratio,
			startedAt = 0,
			isCounterPush = false,
		}
	end

	local function MakeStagingResult(ready, aliveAllies, stagedAllies, aliveEnemies, waveCreeps)
		return {
			ready = ready,
			aliveAllies = aliveAllies,
			stagedAllies = stagedAllies,
			aliveEnemies = aliveEnemies,
			waveCreeps = waveCreeps,
		}
	end

	function S.EvaluatePushCampaign(bot, preferredLane)
		S.UpdateTracker()
		local now = DotaTime()
		local myTeam = GetTeam()
		local ourAncient = GetAncient(myTeam)
		local turbo = common.IsTurbo()

		-- Explicit human ping on an enemy T3/Barracks/Ancient resets HG rally cooldown & gather timer!
		local hgTargets = {}
		local hgTargetLanes = {}
		for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			if S.GetLaneTier(ln) >= 3 and not S.IsLaneRazed(ln) then
				local bLoc = GetLaneObjectiveLocation(ln, 3)
				if bLoc ~= nil then
					hgTargets[#hgTargets + 1] = bLoc
					hgTargetLanes[#hgTargetLanes + 1] = ln
				end
			end
		end
		local enemyAncObj = GetAncient(GetOpposingTeam())
		if enemyAncObj ~= nil then
			hgTargets[#hgTargets + 1] = enemyAncObj:GetLocation()
			hgTargetLanes[#hgTargetLanes + 1] = LANE_MID
		end
		if #hgTargets > 0 then
			local pingHuman, hgPing = common.DetectNewHumanPingNear(hgTargets, 1100, State.lastHGPingTime)
			if pingHuman ~= nil and hgPing ~= nil then
				State.lastHGPingTime = hgPing.time
				State.hgRallyCooldownUntil = -100
				State.hgRallyFailCount = 0
				State.hgCache = nil
				local pingLane = preferredLane or LANE_MID
				local bestD = 99999
				for idx = 1, #hgTargets do
					local d = J.GetDistance(hgPing.location, hgTargets[idx])
					if d < bestD then
						bestD = d
						pingLane = hgTargetLanes[idx]
					end
				end
				if State.pushCampaign ~= nil and State.pushCampaign.targetTier >= 3 then
					local waitSec = turbo and 25.0 or 35.0
					State.pushCampaign.hgWaitDeadline = now + waitSec
					State.pushCampaign.hgLastCallAt = now
					local fmt = Localization.Get('say_hg_ping_reset')
					if fmt and bot ~= nil and not bot:IsNull() then
						local okFmt, msg = pcall(string.format, fmt, common.GetLaneDisplayName(State.pushCampaign.lane), math.ceil(waitSec))
						common.SendTeamChatOnce(bot, 'hg_ping_reset', okFmt and msg or fmt, 1.0)
					end
				elseif pingLane ~= nil then
					preferredLane = pingLane
				end
			end
		end

		local hgEval = S.EvaluateHighGroundPush()
		local teamPower = S.EvaluateTeamCombatPower()
		local timeline = S.GetPushTimelineState()
		local allRazed = S.AreAllLanesRazed()

		-- Yield immediately if Tormentor, Roshan commitment, or Post-HG Roshan handoff is active
		if S.GetTormentorLockLevel() ~= "none"
		or S.IsRoshanCommitted()
		or (now <= (State.postHGRoshanPendingUntil or -100) and J.IsRoshanAlive() and not allRazed) then
			if State.pushCampaign ~= nil and (State.pushCampaign.targetTier or 0) <= 2 then
				State.lastOuterPushEndedAt = now
			end
			State.pushCampaign = nil
			return MakeIdleCampaign("yield_objective", hgEval, teamPower)
		end

		-- Always abort push campaign if our own High Ground / Ancient is under attack
		if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
		or (ourAncient ~= nil and J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2000) >= 1) then
			if State.pushCampaign ~= nil and (State.pushCampaign.targetTier or 0) <= 2 then
				State.lastOuterPushEndedAt = now
			end
			State.pushCampaign = nil
			return MakeIdleCampaign("abort_defend_base", hgEval, teamPower)
		end

		-- 1. Check existing committed campaign (with LOWER hysteresis exit threshold!)
		local camp = State.pushCampaign
		if camp ~= nil then
			local curTier = S.GetLaneTier(camp.lane)
			local objectiveDone = false
			if camp.targetTier == 1 and curTier > 1 then
				objectiveDone = true
			elseif camp.targetTier == 2 and curTier > 2 then
				objectiveDone = true
			elseif camp.targetTier == 3 and S.IsLaneRazed(camp.lane) then
				-- Tier 3 campaign stays committed through T3 AND BOTH Melee & Ranged Barracks!
				objectiveDone = true
			end

			if objectiveDone then
				local finishedTier = camp.targetTier
				if finishedTier <= 2 then
					State.lastOuterPushEndedAt = now
				end
				State.pushCampaign = nil
				State.stickyFocusLane = nil
				State.stickyFocusUntil = -100
				camp = nil

				-- Post-High-Ground Roshan Transition:
				-- Right after breaking a High Ground (T3 + both Barracks), ALWAYS reset to take Roshan
				-- BEFORE pushing the 2nd High Ground (provided Roshan is alive, >=4 allies alive, not all 3 lanes razed)!
				if finishedTier == 3 and not allRazed and J.IsRoshanAlive() and S.GetTormentorLockLevel() ~= "hard" and hgEval.aliveAllies >= 4 then
					State.postHGRoshanPendingUntil = now + 12.0
					State.pushCooldownUntil = math.max(State.pushCooldownUntil, now + 8.0)
					return MakeIdleCampaign("post_hg_roshan_handoff", hgEval, teamPower)
				end

				if not allRazed and IsTeamRoshanReadyNow(now) then
					State.pushCooldownUntil = math.max(State.pushCooldownUntil, now + 4.0)
					return MakeIdleCampaign("objective_done_roshan_handoff", hgEval, teamPower)
				end
			else
				-- Check failure / abort (much more forgiving than entry so team doesn't flap!)
				local wiped = (hgEval.aliveAllies <= 2 and hgEval.aliveEnemies >= hgEval.aliveAllies + 1)
					or (hgEval.aliveAllies <= hgEval.aliveEnemies - 2)
				local enemyDead = 5 - hgEval.aliveEnemies
				local objLoc = GetLaneObjectiveLocation(camp.lane, camp.targetTier)
				local activelySieging = (enemyDead >= 2) or (CountAliveAlliesNearLoc(objLoc, 2600) >= 1)
				local timedOut = (not activelySieging) and ((now - camp.startedAt) > (camp.isCounterPush and 75.0 or 95.0))
				local ecoCollapsed = false

				if camp.isCounterPush then
					-- Behind-team empty-lane counter-push:
					-- 1) Abort cleanly without feeding if >=2 enemies rotate to defend & outgun us!
					-- 2) Abort if enemies are pushing OUR own towers on this exact same lane (prevents mutual creep-cutting!)
					if objLoc ~= nil then
						local localFight = S.EvaluateAreaFight(objLoc, 2200)
						if localFight.enemyCount >= 2 and localFight.ratio < 0.78 then
							ecoCollapsed = true
						end
					end
					if not ecoCollapsed and S.IsEnemyPushingOurLane(camp.lane) then
						local alliedCreepsAtObj = (objLoc ~= nil) and S.CountAlliedWaveCreepsNear(objLoc, 1800) or 0
						if alliedCreepsAtObj < 3 then
							ecoCollapsed = true
						end
					end
				elseif camp.targetTier >= 3 then
					-- HG Hysteresis: Entry requires +5000 lead (or enemy down heroes); STAY allowed down to +1500
					-- (or -1000 with numbers edge); abort cleanly if dead allies leave us outnumbered without huge lead!
					local shortHanded = (hgEval.aliveAllies < hgEval.aliveEnemies) and hgEval.enemyPower > 0
					local hasNumbersEdge = (hgEval.aliveAllies >= hgEval.aliveEnemies + 1) and (hgEval.lead > -1000)
					local powerStillAhead = (not shortHanded) and (teamPower.ratio >= 1.05)
					if (shortHanded and hgEval.lead < 6000)
					or (hgEval.aliveAllies < 3 and hgEval.aliveEnemies >= 2)
					or (hgEval.lead < 1500 and not hasNumbersEdge and not powerStillAhead and hgEval.enemyPower > 0) then
						ecoCollapsed = true
					end
				else
					-- Outer tower hysteresis: Entry requires >= 0.88 combat ratio; STAY allowed down to 0.70!
					if teamPower.ratio < 0.70 and hgEval.aliveAllies <= hgEval.aliveEnemies then
						ecoCollapsed = true
					end
				end

				local lowHPRespawnDisband = EvaluateEnemyRespawnDisband(camp.lane, camp.targetTier, now)
				if lowHPRespawnDisband then
					if camp.targetTier <= 2 then
						State.lastOuterPushEndedAt = now
					end
					State.pushCampaign = nil
					State.stickyFocusLane = nil
					State.stickyFocusUntil = -100
					State.pushCooldownUntil = now + (camp.targetTier <= 2 and 35.0 or 22.0)
					State.lowHPDisbandUntil = now + 12.0
					common.SendTeamChatOnce(bot, "push_disband_respawn", Localization.Get('say_push_disband_respawn'), 30)
					return MakeIdleCampaign("disband_low_hp_respawn", hgEval, teamPower)
				end

				if wiped or timedOut or ecoCollapsed then
					local wasCounter = camp.isCounterPush
					local endedTier = camp.targetTier
					State.pushCampaign = nil
					camp = nil
					if endedTier <= 2 then
						State.lastOuterPushEndedAt = now
						State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + 35.0)
					elseif wiped or ecoCollapsed then
						State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + (wasCounter and 15.0 or 18.0))
					end
				end
			end
		end

		-- 2. Try starting a new campaign if none active and off failure cooldown
		-- Never start team push campaigns during early laning phase (fixes 8:00 mid push callout!)
		local minCampaignTime = timeline.isTurbo and (8 * 60) or (12 * 60)
		local earlyWipeTime = timeline.isTurbo and (7 * 60) or (11 * 60)
		if camp == nil and now >= State.pushCooldownUntil and now >= (State.lowHPDisbandUntil or -100) and now >= earlyWipeTime then
			local lane = allRazed and LANE_MID or preferredLane
			if lane ~= nil and (allRazed or not S.IsLaneRazed(lane)) then
				local tier = allRazed and 4 or S.GetLaneTier(lane)
				if EvaluateEnemyRespawnDisband(lane, tier, now) then
					return MakeIdleCampaign("disband_low_hp_respawn", hgEval, teamPower)
				end
				-- If team Roshan is ready right now (stalemate or river wipe) and we are NOT already pressing this enemy tower,
				-- yield to Roshan rather than starting a brand-new push campaign ahead of Slot 18!
				local candidateObjLoc = GetLaneObjectiveLocation(lane, tier)
				if not allRazed and IsTeamRoshanReadyNow(now) and CountAliveAlliesNearLoc(candidateObjLoc, 2600) < 2 then
					return MakeIdleCampaign("yield_roshan_ready", hgEval, teamPower)
				end
				local enemyDead = 5 - hgEval.aliveEnemies
				local timelineUrgent = (tier == 1 and timeline.pushT1Now) or (tier == 2 and timeline.pushT2Now)
				local pickoffWindow = (now >= minCampaignTime and enemyDead >= 1 and hgEval.aliveAllies > hgEval.aliveEnemies)
					or (now >= earlyWipeTime and enemyDead >= 2)

				if tier >= 3 then
					-- Entry for HG / Final Ancient push (respects hgRallyCooldownUntil inside EvaluateHighGroundPush!)
					local enoughHeroes = (hgEval.aliveAllies >= 3) or (hgEval.enemyPower == 0 and hgEval.aliveAllies >= 2)
					if hgEval.allowed and enoughHeroes then
						camp = {
							active = true,
							lane = lane,
							targetTier = tier,
							startedAt = now,
							hgWaitStartAt = nil,
							hgWaitDeadline = nil,
							hgLastCallAt = nil,
							isCounterPush = false,
						}
						State.pushCampaign = camp
						AnnouncePushCampaign(bot, lane, tier, allRazed, false)
					end
				else
					-- Entry for T1 / T2 push: avoid infinite 14:00 5-man deadlock; require a real pickoff,
					-- decisive advantage, or periodic even-game tempo window (>=55s after last outer push ended)
					local nwLead = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
					local strongUrgentWindow = timelineUrgent
						and (teamPower.ratio >= 1.08 or nwLead >= 2800 or hgEval.aliveAllies > hgEval.aliveEnemies)
					local evenTempoWindow = timelineUrgent
						and teamPower.ratio >= 0.94
						and (now - (State.lastOuterPushEndedAt or -999)) >= 55.0
					if (pickoffWindow or strongUrgentWindow or evenTempoWindow) and hgEval.aliveAllies >= 2 then
						camp = {
							active = true,
							lane = lane,
							targetTier = tier,
							startedAt = now,
							hgWaitStartAt = nil,
							isCounterPush = false,
						}
						State.pushCampaign = camp
						AnnouncePushCampaign(bot, lane, tier, false, false)
					end
				end
			end

			-- Behind-team 5-man or 4+1 empty-lane counter-push: even when behind in NW,
			-- taking an unguarded OPPOSITE outer tower (T1/T2) opens up farming space!
			-- STRICT RULE: NEVER pick a lane where enemies are actively pushing our own side of that SAME lane
			-- (otherwise both teams walk past each other and mutually creep-cut with 0 allied waves!).
			local counterStart = timeline.isTurbo and (9 * 60) or (13 * 60)
			if camp == nil and now >= counterStart and hgEval.aliveAllies >= 3 and not allRazed then
				local bestLane = nil
				local bestTier = 0
				local bestScore = -1
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					local t = S.GetLaneTier(ln)
					local enemyPushingHere, enemiesOnOurSide = S.IsEnemyPushingOurLane(ln)
					if t <= 2 and not enemyPushingHere then
						local objLoc = GetLaneObjectiveLocation(ln, t)
						if objLoc ~= nil then
							local awayOrDead = 0
							local nearTower = 0
							local minEnemyDist = 99999
							for _, enemy in pairs(State.enemies) do
								if not enemy.alive then
									awayOrDead = awayOrDead + 1
								elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
									local d = J.GetDistance(enemy.lastLoc, objLoc)
									if d < minEnemyDist then minEnemyDist = d end
									if d >= 3600 then
										awayOrDead = awayOrDead + 1
									elseif d <= 2400 then
										nearTower = nearTower + 1
									end
								end
							end
							local ourFrontAmt = GetLaneFrontAmount(myTeam, ln, false) or 0.5
							-- Prefer uncontested opposite lanes where our creep wave actually has lane progress
							if awayOrDead >= 2 and nearTower <= 1 and (ourFrontAmt >= 0.25 or enemiesOnOurSide == 0) then
								local score = math.min(minEnemyDist, 10000) + ourFrontAmt * 3000 - enemiesOnOurSide * 1800
								if score > bestScore then
									bestScore = score
									bestLane = ln
									bestTier = t
								end
							end
						end
					end
				end
				if bestLane ~= nil then
					camp = {
						active = true,
						lane = bestLane,
						targetTier = bestTier,
						startedAt = now,
						hgWaitStartAt = nil,
						isCounterPush = true,
					}
					State.pushCampaign = camp
					AnnouncePushCampaign(bot, bestLane, bestTier, false, true)
				end
			end
		end

		if camp ~= nil then
			local reason = camp.isCounterPush and ("ok_counter_push_t" .. tostring(camp.targetTier))
				or (camp.targetTier >= 4 and "ok_end_mid"
				or (camp.targetTier == 3 and ("ok_hg_lead(" .. tostring(hgEval.lead) .. ")")
				or ("ok_campaign_t" .. tostring(camp.targetTier))))
			return {
				active = true,
				lane = camp.lane,
				targetTier = camp.targetTier,
				reason = reason,
				hgAllowed = true,
				lead = hgEval.lead,
				teamPowerRatio = teamPower.ratio,
				startedAt = camp.startedAt,
				isCounterPush = camp.isCounterPush == true,
			}
		end

		local idleReason = hgEval.onRallyCooldown and "ret_hg_rally_cooldown" or (hgEval.allowed and "idle_no_lane" or "ret_hg_nw_gate")
		return MakeIdleCampaign(idleReason, hgEval, teamPower)
	end

	-- Tormentor-style HG rally & staging status (supports 0..5 human players cleanly!):
	-- If missing human player(s) are needed for HG, call them by exact position + hero name
	-- with a countdown; on gather timeout without on-site advantage, cancel HG push and enter a
	-- multi-minute rally cooldown (3-4 min; reset immediately on enemy wipe or human HG ping!).
	function S.GetHighGroundStagingStatus(lane, laneFrontLoc)
		S.UpdateTracker()
		local now = DotaTime()
		local aliveAllies = 0
		local aliveBots = 0
		local stagedAllies = 0
		local stagedBots = 0
		local stagedPower = 0
		local enemyPower = 0
		local aliveEnemies = 0
		local missingHumans = {}
		local enemyAncient = GetAncient(GetOpposingTeam())
		local enemyAncLoc = enemyAncient and enemyAncient:GetLocation() or nil

		for _, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil then
				aliveAllies = aliveAllies + 1
				if not ally.isHuman then aliveBots = aliveBots + 1 end
				local nearFront = J.GetDistance(ally.loc, laneFrontLoc) <= 2400
				local nearEnemyBase = (enemyAncLoc ~= nil) and (J.GetDistance(ally.loc, enemyAncLoc) <= 4400)
				if nearFront or nearEnemyBase then
					stagedAllies = stagedAllies + 1
					stagedPower = stagedPower + (ally.nw or 0)
					if not ally.isHuman then stagedBots = stagedBots + 1 end
				elseif ally.isHuman then
					missingHumans[#missingHumans + 1] = ally
				end
			end
		end
		for _, enemy in pairs(State.enemies) do
			if enemy.alive then
				aliveEnemies = aliveEnemies + 1
				enemyPower = enemyPower + (enemy.nw or 0)
			elseif (enemy.reviveTime or 999) < 15.0 then
				enemyPower = enemyPower + (enemy.nw or 0) * ((15.0 - enemy.reviveTime) / 15.0)
			end
		end

		-- Count valid allied wave creeps near laneFrontLoc (<=2 creeps is NOT considered a wave!)
		local waveCreeps = S.CountAlliedWaveCreepsNear(laneFrontLoc, 1600)
		local alliesAlreadyInsideBase = (enemyAncLoc ~= nil) and (#J.GetAlliesNearLoc(enemyAncLoc, 3400) >= 2)
		local hasRealWave = (waveCreeps >= 3) or alliesAlreadyInsideBase

		-- Enemy essentially wiped -> push immediately without stalling
		if aliveEnemies <= 1 then
			if State.pushCampaign ~= nil then
				State.pushCampaign.hgWaitDeadline = nil
				State.pushCampaign.hgLastCallAt = nil
			end
			State.hgRallyFailCount = 0
			local wipeReady = hasRealWave or (waveCreeps >= 1 and aliveEnemies == 0)
			return { ready = wipeReady, aliveAllies = aliveAllies, stagedAllies = stagedAllies, aliveEnemies = aliveEnemies, waveCreeps = waveCreeps }
		end

		local stagedLead = stagedPower - enemyPower
		local turbo = common.IsTurbo()
		local stagedCanClimbAlone = (aliveEnemies == 2 and stagedAllies >= 3 and stagedLead > 500)
			or (aliveEnemies == 3 and stagedAllies >= 4 and stagedLead > 2500)
			or (stagedAllies >= aliveEnemies and stagedLead > 6500)
			or (stagedAllies >= 4 and now >= (turbo and 12 * 60 or 22 * 60) and stagedLead > 8500)

		local camp = State.pushCampaign
		if stagedAllies >= aliveAllies or stagedCanClimbAlone then
			if camp ~= nil then
				camp.hgWaitDeadline = nil
				camp.hgLastCallAt = nil
			end
			if stagedAllies >= aliveAllies then
				State.hgRallyFailCount = 0
			end
			return MakeStagingResult(hasRealWave, aliveAllies, stagedAllies, aliveEnemies, waveCreeps)
		end

		-- Tormentor-style rally callout when 1..N human players are absent & staged bots cannot climb alone
		if #missingHumans > 0 and camp ~= nil and camp.targetTier >= 3 then
			local botsReadyToWait = (stagedBots >= math.max(1, aliveBots - 1)) or (stagedAllies >= 2) or (camp.hgWaitDeadline ~= nil)
			if botsReadyToWait then
				local waitSec = turbo and 25.0 or 35.0
				if camp.hgWaitDeadline == nil then
					camp.hgWaitDeadline = now + waitSec
					camp.hgLastCallAt = nil
				end
				local announcer = common.GetFirstAliveAllyBot()
				local laneName = common.GetLaneDisplayName(lane)
				local missingNames = common.FormatPositionPlayers(missingHumans)

				if now >= camp.hgWaitDeadline then
					-- Rally failed -> announce abort & enter multi-minute cooldown (3m / 4m; Turbo 100s / 150s)
					if announcer ~= nil then
						local fmt = Localization.Get('say_hg_abort_rally')
						if fmt then
							local okFmt, msg = pcall(string.format, fmt, laneName, missingNames)
							common.SendTeamChatOnce(announcer, 'hg_abort_rally', okFmt and msg or fmt, 15.0)
						end
					end
					State.hgRallyFailCount = (State.hgRallyFailCount or 0) + 1
					local cd = (State.hgRallyFailCount >= 2) and (turbo and 150.0 or 240.0) or (turbo and 100.0 or 180.0)
					State.hgRallyCooldownUntil = now + cd
					State.pushCampaign = nil
					State.stickyFocusLane = nil
					State.stickyFocusUntil = -100
					State.hgCache = nil
					return MakeStagingResult(false, aliveAllies, stagedAllies, aliveEnemies, waveCreeps)
				elseif announcer ~= nil and (camp.hgLastCallAt == nil or (now - camp.hgLastCallAt) >= 11.0) then
					local remSec = math.max(1, math.ceil(camp.hgWaitDeadline - now))
					local fmt = Localization.Get('say_hg_call_human_countdown')
					if fmt then
						local okFmt, msg = pcall(string.format, fmt, laneName, missingNames, remSec)
						if common.SendTeamChatOnce(announcer, 'hg_human_countdown_' .. tostring(lane), okFmt and msg or fmt, 10.0) then
							pcall(announcer.ActionImmediate_Ping, announcer, laneFrontLoc.x, laneFrontLoc.y, true)
						end
					end
					camp.hgLastCallAt = now
				end
			end
			return MakeStagingResult(false, aliveAllies, stagedAllies, aliveEnemies, waveCreeps)
		elseif camp ~= nil then
			camp.hgWaitDeadline = nil
			camp.hgLastCallAt = nil
		end

		-- Pure-bot staging (0 missing humans): require full alive squad + real wave
		local ready = (stagedAllies >= math.max(2, aliveAllies)) and hasRealWave
		return MakeStagingResult(ready, aliveAllies, stagedAllies, aliveEnemies, waveCreeps)
	end

	function S.AnnounceHighGroundPush(bot, lane)
		local l = lane or LANE_MID
		AnnouncePushCampaign(bot, l, S.AreAllLanesRazed() and 4 or 3, S.AreAllLanesRazed())
	end

	common.GetLaneObjectiveLocation = GetLaneObjectiveLocation
	common.CountAliveAlliesNearLoc = CountAliveAlliesNearLoc
	common.IsEnemyThreateningOurHighGround = IsEnemyThreateningOurHighGround
	common.CanTeamTakeRoshanNow = CanTeamTakeRoshanNow
end

return M
