-- strategy/push_campaign.lua: High-ground economic gate and sticky team push campaign state machine.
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

	local function CountAliveEnemyT2()
		local et, n = GetOpposingTeam(), 0
		for _, sl in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 }) do
			local tw = GetTower(et, sl)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() then n = n + 1 end
		end
		return n
	end

	-- 4. High-Ground Economic Gate & Sticky Team Push Campaign (with I-16 T2 Gate & Rally Cooldown!)
	function S.EvaluateHighGroundPush()
		local now = DotaTime()
		if State.hgCache ~= nil and (now - State.lastHGUpdate) < 0.5 then
			return State.hgCache
		end
		State.lastHGUpdate = now
		local eff = S.GetEffectiveTeamNW()
		local a, b = eff.allyLiveNW, eff.enemyLiveNW
		local aliveAllies, aliveEnemies = eff.aliveAllies, eff.aliveEnemies
		local lead = eff.liveLead
		local wipeWindow = (b == 0 and aliveAllies >= 2) or (aliveEnemies <= 1 and aliveAllies >= 2)

		-- Auto-clear stale HG rally cooldown if ALL alive allies (including humans!) are actually assembled at HG!
		local hgLanes = {}
		local bestHgTowerNW = 6500
		local enemyAnc = GetAncient(GetOpposingTeam())
		local enemyAncLoc = (enemyAnc ~= nil and not enemyAnc:IsNull()) and enemyAnc:GetLocation() or nil
		for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			if not S.IsLaneRazed(ln) and S.GetLaneTier(ln) >= 3 then
				local bLoc = GetLaneObjectiveLocation(ln, 3)
				hgLanes[#hgLanes + 1] = bLoc
				local tnw = S.GetTargetTowerVirtualNW(ln, 3)
				if tnw < bestHgTowerNW then bestHgTowerNW = tnw end
			end
		end
		if now < (State.hgRallyCooldownUntil or -100) and aliveAllies >= 3 and #hgLanes > 0 then
			for _, bLoc in ipairs(hgLanes) do
				local gathered = 0
				for _, ally in pairs(State.allies) do
					if ally.alive and ally.loc ~= nil
					and (J.GetDistance(ally.loc, bLoc) <= 2650 or (enemyAncLoc ~= nil and J.GetDistance(ally.loc, enemyAncLoc) <= 4200)) then
						gathered = gathered + 1
					end
				end
				if gathered >= aliveAllies then
					State.hgRallyCooldownUntil, State.hgRallyFailCount = -100, 0
					break
				end
			end
		end

		local onRallyCooldown = (now < (State.hgRallyCooldownUntil or -100)) and not wipeWindow
		-- Invariant I-16: Destroy at least 2 enemy T2s before normal HG siege (unless >=2 enemies dead & squad already on-site!).
		local aliveEnemyT2 = CountAliveEnemyT2()
		local blockedByT2Rule = false
		if aliveEnemyT2 >= 2 and not wipeWindow then
			local onSiteAtHG = false
			if (5 - aliveEnemies) >= 2 then
				for _, bLoc in ipairs(hgLanes) do
					local nearCnt = 0
					for _, ally in pairs(State.allies) do
						if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, bLoc) <= 3200 then nearCnt = nearCnt + 1 end
					end
					if nearCnt >= math.min(3, aliveAllies) then onSiteAtHG = true; break end
				end
			end
			if not onSiteAtHG then blockedByT2Rule = true end
		end

		local allowed = false
		if not onRallyCooldown and not blockedByT2Rule then
			if wipeWindow then allowed = true
			elseif aliveAllies >= 3 and lead >= bestHgTowerNW then allowed = true
			elseif aliveEnemies <= 2 and aliveAllies >= 3 and lead > math.min(bestHgTowerNW, 2500) then allowed = true end
		end

		State.hgCache = {
			allowed = allowed, onRallyCooldown = onRallyCooldown, blockedByT2Rule = blockedByT2Rule,
			aliveEnemyT2 = aliveEnemyT2, allyPower = a, enemyPower = b, lead = lead,
			aliveAllies = aliveAllies, aliveEnemies = aliveEnemies,
		}
		return State.hgCache
	end

	-- Check if our pushing squad is battered/low-HP after a fight AND enemy high-value cores
	-- are about to respawn (or already back at full HP). Even with a net worth lead, fighting
	-- full-HP respawned cores on low HP is a bad trade — disband & reset cleanly!
	local function EvaluateEnemyRespawnDisband(lane, tier, now)
		local enemyAncient = GetAncient(GetOpposingTeam())
		if S.AreAllLanesRazed() and enemyAncient ~= nil and enemyAncient:CanBeSeen() and enemyAncient:GetMaxHealth() > 0
		and (enemyAncient:GetHealth() / enemyAncient:GetMaxHealth()) < 0.25 then return false end

		-- 1. Identify enemy high-value targets (top 2 NW + any 3rd enemy >= 72% of top NW)
		local sortedEnemies, aliveEnemies = {}, 0
		for _, enemy in pairs(State.enemies) do
			sortedEnemies[#sortedEnemies + 1] = enemy
			if enemy.alive then aliveEnemies = aliveEnemies + 1 end
		end
		table.sort(sortedEnemies, function(a, b)
			local nwa, nwb = a.nw or 0, b.nw or 0
			if nwa ~= nwb then return nwa > nwb end
			return (a.level or 1) > (b.level or 1)
		end)
		if #sortedEnemies == 0 then return false end

		local turbo = common.IsTurbo()
		local objLoc = GetLaneObjectiveLocation(lane, tier)
		local warnWindow = (tier >= 3) and (turbo and 6.0 or 8.0) or (turbo and 5.0 or 7.0)
		local incomingEnemyTpAtObj, enTeamDis = {}, GetOpposingTeam()
		if objLoc ~= nil then
			for _, tp in ipairs(GetIncomingTeleports() or {}) do
				if tp ~= nil and tp.playerid ~= nil and GetTeamForPlayer(tp.playerid) == enTeamDis
				and tp.location ~= nil and J.GetDistance(tp.location, objLoc) <= 2600 then
					incomingEnemyTpAtObj[tp.playerid] = true
				end
			end
		end
		local topNW, aliveHVNear, aliveEnemiesNear, imminentHV, minHVRevive, imminentTotal = sortedEnemies[1].nw or 0, 0, 0, 0, math.huge, 0
		for i = 1, #sortedEnemies do
			local e, rev, isNearObj = sortedEnemies[i], sortedEnemies[i].reviveTime or 999, false
			if e.alive then
				if incomingEnemyTpAtObj[e.pid] or (objLoc ~= nil and e.lastLoc ~= nil and (e.lastLoc.x ~= 0 or e.lastLoc.y ~= 0)
				and (e.lastSeenAgo or 999) <= 10.0 and J.GetDistance(e.lastLoc, objLoc) <= 3200) then
					isNearObj = true; aliveEnemiesNear = aliveEnemiesNear + 1
				end
			elseif rev <= warnWindow then imminentTotal = imminentTotal + 1 end
			if (i <= 2) or (i == 3 and topNW > 0 and (e.nw or 0) >= topNW * 0.72) then
				if e.alive then if isNearObj then aliveHVNear = aliveHVNear + 1 end
				else
					if rev < minHVRevive then minHVRevive = rev end
					if rev <= warnWindow then imminentHV = imminentHV + 1 end
				end
			end
		end
		local enemyThreatImminent = (imminentHV >= 1 and (aliveEnemies + imminentTotal) >= 2)
		local enemyThreatAliveNear = (aliveHVNear >= 1 and aliveEnemiesNear >= 2) or (aliveEnemiesNear >= 2)
		if not enemyThreatImminent and not enemyThreatAliveNear then return false end
		local nearCount, nearHP, nearLow, nearHealthy, allCount, allHP, allLow, allHealthy = 0, 0, 0, 0, 0, 0, 0, 0
		for _, ally in pairs(State.allies) do
			if ally.alive then
				local hp = ally.hp or 1.0
				allCount, allHP = allCount + 1, allHP + hp
				if hp < 0.48 then allLow = allLow + 1 end
				if hp >= 0.65 then allHealthy = allHealthy + 1 end
				if objLoc ~= nil and ally.loc ~= nil and J.GetDistance(ally.loc, objLoc) <= 2800 then
					nearCount, nearHP = nearCount + 1, nearHP + hp
					if hp < 0.48 then nearLow = nearLow + 1 end
					if hp >= 0.65 then nearHealthy = nearHealthy + 1 end
				end
			end
		end
		local squadCount = (nearCount >= 2) and nearCount or allCount
		local squadAvgHP = (nearCount >= 2) and (nearHP / nearCount) or (allCount > 0 and (allHP / allCount) or 1.0)
		local squadLow, squadHealthy = (nearCount >= 2) and nearLow or allLow, (nearCount >= 2) and nearHealthy or allHealthy
		if squadCount == 0 then return false end
		if aliveEnemiesNear >= 2 and squadAvgHP < 0.42 and squadCount <= aliveEnemiesNear + 1 then return true end
		if not (squadHealthy <= 1 and ((squadAvgHP < 0.52) or (squadAvgHP < 0.58 and squadLow >= math.max(2, math.ceil(squadCount * 0.6))))) then return false end
		-- Outnumbering contesting enemies by >=2 (e.g. 5v2) -> keep pushing tower until dead cores enter pre-respawn window!
		if not enemyThreatImminent and squadCount >= aliveEnemiesNear + 2 then return false end
		local objBuilding = GetLaneObjectiveBuilding(lane, tier)
		if objBuilding ~= nil and objBuilding:CanBeSeen() and objBuilding:GetMaxHealth() > 0
		and (objBuilding:GetHealth() / objBuilding:GetMaxHealth()) < 0.28 and aliveHVNear == 0 and minHVRevive > 3.0 then return false end
		return enemyThreatImminent or (enemyThreatAliveNear and squadAvgHP < 0.45)
	end

	function S.ShouldDisbandLowHPPush(bot) return DotaTime() < (State.lowHPDisbandUntil or -100) end

	local function AnnouncePushCampaign(bot, lane, tier, allRazed, isCounterPush)
		if bot == nil then return end
		local laneName, pingLoc, msg, key = common.GetLaneDisplayName(lane), GetLaneObjectiveLocation(lane, tier), nil, nil
		if allRazed or tier >= 4 then
			msg, key = Localization.Get('say_push_end'), 'push_campaign_end'
		elseif tier == 3 then
			local fmt = Localization.Get('say_push_highground'); if fmt then msg = string.format(fmt, laneName) end
			key = 'push_campaign_hg_' .. tostring(lane)
		elseif isCounterPush then
			local fmt = Localization.Get('say_counter_push'); if fmt then msg = string.format(fmt, laneName, tier) end
			key = 'push_campaign_counter_' .. tostring(lane) .. '_' .. tostring(tier)
		else
			local fmt = Localization.Get('say_push_outer'); if fmt then msg = string.format(fmt, laneName, tier) end
			key = 'push_campaign_outer_' .. tostring(lane) .. '_' .. tostring(tier)
		end
		if msg and common.SendTeamChatOnce(bot, key, msg, 30) and pingLoc ~= nil then
			pcall(bot.ActionImmediate_Ping, bot, pingLoc.x, pingLoc.y, true)
		end
	end

	local function GetAlliedFrontTowerOnLane(team, lane)
		local slots = common.LANE_TOWER_SLOTS[lane]
		if slots == nil then return nil end
		for i = 1, #slots do
			local tw = GetTower(team, slots[i])
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() then return tw end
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
			if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= radius then count = count + 1 end
		end
		return count
	end

	local function IsEnemyPressingAnyT2OrHGLane()
		local myTeam = GetTeam()
		for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local t1 = GetTower(myTeam, common.LANE_TOWER_SLOTS[lane][1])
			if t1 == nil or t1:IsNull() or not t1:IsAlive() then
				local pushed, cnt = S.IsEnemyPushingOurLane(lane)
				if pushed and cnt >= 2 then return true, lane, cnt end
			end
		end
		return false, nil, 0
	end

	local function IsEnemyThreateningOurHighGround()
		local myTeam = GetTeam()
		if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1 then return true end
		for _, lane in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local t3 = GetTower(myTeam, common.LANE_TOWER_SLOTS[lane][3])
			if t3 ~= nil and not t3:IsNull() and t3:IsAlive() and J.Utils.CountEnemyHeroesNear(t3:GetLocation(), 1850) >= 2 then
				return true
			end
		end
		return false
	end

	local function CanTeamTakeRoshanNow(now, isWindow)
		local turbo = common.IsTurbo()
		local eff = S.GetEffectiveTeamNW()
		local aliveUnits, totalLevel, aliveCores, sumCoreHp, minCoreHp, topCoreDead = {}, 0, 0, 0, 1.0, false
		for _, ally in pairs(State.allies) do
			if ally.alive and ally.unit ~= nil and not ally.unit:IsNull() then
				aliveUnits[#aliveUnits + 1] = ally.unit
				totalLevel = totalLevel + (ally.level or (ally.unit.GetLevel and ally.unit:GetLevel()) or 1)
				if (ally.pos or 5) <= 3 then
					local chp = ally.hp or 1.0
					aliveCores = aliveCores + 1; sumCoreHp = sumCoreHp + chp
					if chp < minCoreHp then minCoreHp = chp end
				end
			elseif (ally.pos or 5) <= 2 then
				topCoreDead = true
			end
		end
		if #aliveUnits < 4 and not (eff.deadEnemies >= 3 and #aliveUnits >= 3) then return false end
		if aliveCores < 2 and eff.deadEnemies < 3 then return false end
		if aliveCores > 0 and ((sumCoreHp / aliveCores) < 0.72 or (eff.deadEnemies < 2 and minCoreHp < 0.56)) and eff.deadEnemies < 3 then return false end
		if topCoreDead and eff.deadEnemies < 2 and eff.liveLead < 4200 then return false end
		if IsEnemyThreateningOurHighGround() then return false end
		local avgLevel = totalLevel / #aliveUnits

		-- Always verify real 7.42 Roshan armor/HP/Slam/sustain & live HP feasibility (no 64%-HP premature aborts!)
		local eval = S.EvaluateRoshanSquadCanKill and S.EvaluateRoshanSquadCanKill(aliveUnits, now, turbo, eff.deadEnemies >= 3) or nil
		if eval ~= nil and not eval.canKill then
			return false
		end

		-- Exact 60-Second End-to-End Roshan Budget (Invariant I-4 — from decision start to Aegis drop <= 60s!):
		-- Sum REAL uncapped travel time + pre-shove overhead + realistic pit combat killSec (0.72 uptime already baked in).
		local roshLoc = J.GetCurrentRoshanLocation and J.GetCurrentRoshanLocation() or nil
		local realTravelSec, ourRoshNW = 10.0, 0
		for _, ally in pairs(State.allies) do
			if ally.alive then ourRoshNW = ourRoshNW + (ally.nw or 0) * (ally.hasAegis and 2.0 or 1.0) end
		end
		if roshLoc ~= nil then
			local walkList = {}
			for _, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil then
					local ws = J.GetDistance(ally.loc, roshLoc) / 345.0
					if ally.canTP and ws > 9.0 then ws = math.min(ws, 9.0) end
					walkList[#walkList + 1] = ws
				end
			end
			table.sort(walkList, function(a, b) return a > b end)
			realTravelSec = walkList[2] or walkList[1] or 10.0
		end
		local advLanesNow, myTeamR = 0, GetTeam()
		for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			if (GetLaneFrontAmount(myTeamR, ln, false) or 0.5) >= 0.50 then advLanesNow = advLanesNow + 1 end
		end
		local totalPlanSec = realTravelSec + ((advLanesNow < 2 and eff.deadEnemies < 2) and 8.0 or 0.0) + ((eval ~= nil and eval.killSec) or 60.0)
		if totalPlanSec > 75.0 then return false end

		local contest = S.EvaluateEnemyRoshanContest(roshLoc, totalPlanSec)
		local pitBuffer = (contest.contestCount <= 2) and 0 or (contest.hasHeavyPitAoE and 1800 or 1000)
		local enemiesNearPit = (roshLoc ~= nil) and #J.GetLastSeenEnemiesNearLoc(roshLoc, 2200) or 0
		if enemiesNearPit >= 3 and ourRoshNW < contest.enemyContestNW + pitBuffer then return false end

		-- Temporary-advantage / Disadvantage-pickoff Roshan:
		-- Trading 1 non-HG outer tower (T1/T2) for Roshan+Aegis is a huge net WIN; only High Ground blocks Roshan!
		if isWindow or contest.blockedDead >= 1 then
			return avgLevel >= (turbo and 9.5 or 10.5)
				and ourRoshNW >= (contest.enemyContestNW + pitBuffer)
		end

		-- All 5 enemies can contest: require clear NW lead (+2800 late / +4000 mid) and fast <=62s total plan!
		if now < (turbo and 10 * 60 or 18 * 60) then return false end
		if avgLevel < (turbo and 10.5 or 11.5) then return false end
		if totalPlanSec > 62.0 then return false end
		local lateLeadReq = (now >= (turbo and 15 * 60 or 28 * 60)) and 2800 or 4000
		return ourRoshNW >= (contest.enemyContestNW + math.max(lateLeadReq, pitBuffer + 1000))
	end

	-- Helper used by PushCampaign to hand off cleanly to Roshan right after a tower/barracks falls
	local function IsTeamRoshanReadyNow(now)
		if not J.IsRoshanAlive() then return false end
		if S.GetTormentorLockLevel() == "hard" then return false end
		if now < (State.roshanAbortCooldownUntil or -100) then return false end
		if (now % 300) >= 250 then return false end
		local turbo = common.IsTurbo()
		if now < (turbo and 8 * 60 or 14 * 60) then return false end

		local eff = S.GetEffectiveTeamNW()
		if eff.teamHasAegis then return false end
		if eff.aliveAllies < 4 then return false end
		local roshLongDead, roshCoreDead = 0, 0
		local totalLeadR = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		local behindRoshWin = (totalLeadR < -3200)
		local isFastRoshEra = (not behindRoshWin) and (now >= (turbo and 14 * 60 or 26 * 60))
		local roshLongThresh = behindRoshWin and (turbo and 16.0 or 26.0) or (turbo and (isFastRoshEra and 11.0 or 14.0) or (isFastRoshEra and 18.0 or 24.0))
		local enemyListR = {}
		for _, enemy in pairs(State.enemies) do enemyListR[#enemyListR + 1] = enemy end
		table.sort(enemyListR, function(a, b) return (a.nw or 0) > (b.nw or 0) end)
		for idx, enemy in ipairs(enemyListR) do
			if not enemy.alive and (enemy.reviveTime or 0) > roshLongThresh then
				roshLongDead = roshLongDead + 1
				if idx <= 2 then roshCoreDead = roshCoreDead + 1 end
			end
		end
		-- Behind teams ONLY sneak Roshan on >=2 long-dead enemies (>=26s) + clear liveLead; ahead/even fast-convert!
		local isWindow = behindRoshWin and (roshLongDead >= 2 and eff.liveLead >= 1800)
			or ((not behindRoshWin) and ((roshLongDead >= 2 and eff.liveLead >= (isFastRoshEra and 600 or 1200))
				or (roshLongDead >= 1 and roshCoreDead >= 1 and eff.liveLead >= (isFastRoshEra and 1800 or 3500))))
		local isStrongLead = (not behindRoshWin) and (eff.aliveAllies >= 5 and eff.liveLead >= (isFastRoshEra and 2800 or 4200))
		if not (isWindow or isStrongLead) then return false end
		if not CanTeamTakeRoshanNow(now, isWindow) then return false end

		local myTeam = GetTeam()
		local ourAncient = GetAncient(myTeam)
		return J.Utils.CountEnemyHeroesOnHighGround(myTeam) == 0
			and (ourAncient == nil or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2400) == 0)
	end

	local function MakeIdleCampaign(reason, hgEval, teamPower)
		return { active = false, lane = nil, targetTier = 0, reason = reason, hgAllowed = hgEval.allowed, lead = hgEval.lead, teamPowerRatio = teamPower.ratio, startedAt = 0, isCounterPush = false }
	end

	local function MakeStagingResult(ready, aliveAllies, stagedAllies, aliveEnemies, waveCreeps)
		return { ready = ready, aliveAllies = aliveAllies, stagedAllies = stagedAllies, aliveEnemies = aliveEnemies, waveCreeps = waveCreeps }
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
				local finishedTier, finishedLane = camp.targetTier, camp.lane
				if finishedTier <= 2 then State.lastOuterPushEndedAt = now end
				State.pushCampaign = nil
				State.stickyFocusLane = nil
				State.stickyFocusUntil = -100
				camp = nil

				if finishedTier == 3 and not allRazed then
					if hgEval.aliveEnemies >= 1 then State.postHGRetreatUntil = now + 8.0 end
					if J.IsRoshanAlive() and S.GetTormentorLockLevel() ~= "hard" and hgEval.aliveAllies >= 4 then
						State.postHGRoshanPendingUntil = now + 14.0
						State.pushCooldownUntil = math.max(State.pushCooldownUntil, now + 10.0)
						return MakeIdleCampaign("post_hg_roshan_handoff", hgEval, teamPower)
					end
					if hgEval.aliveEnemies >= 1 then
						State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + 10.0)
						return MakeIdleCampaign("post_hg_clean_exit", hgEval, teamPower)
					end
				end

				if not allRazed and IsTeamRoshanReadyNow(now) then
					State.pushCooldownUntil = math.max(State.pushCooldownUntil, now + 4.0)
					return MakeIdleCampaign("objective_done_roshan_handoff", hgEval, teamPower)
				end
				-- Seamless post-T1 -> T2 pressure & healthy post-T2 -> HG continuation when advantaged!
				if finishedTier <= 2 and not allRazed and hgEval.aliveEnemies >= 2 then
					local cSum, cCnt = 0, 0
					for _, ally in pairs(State.allies) do
						if ally.alive and (ally.pos or 5) <= 3 then cSum = cSum + (ally.hp or 1.0); cCnt = cCnt + 1 end
					end
					local coreAvgHp = (cCnt > 0) and (cSum / cCnt) or 1.0
					local effNow = S.GetEffectiveTeamNW()
					local continueT2 = (finishedTier == 1 and coreAvgHp >= 0.62
						and (hgEval.aliveAllies > hgEval.aliveEnemies or (effNow.teamHasAegis and hgEval.aliveAllies >= 4)))
					local continueHG = (finishedTier == 2 and CountAliveEnemyT2() <= 1 and hgEval.allowed and coreAvgHp >= 0.72
						and hgEval.aliveAllies >= 4 and (hgEval.aliveAllies > hgEval.aliveEnemies or effNow.teamHasAegis))
					if continueT2 or continueHG then
						State.stickyFocusLane, State.stickyFocusUntil = finishedLane, now + 20.0
					else
						State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + (finishedTier == 2 and 20.0 or 10.0))
					end
				end
			else
				-- Check failure / abort (much more forgiving than entry so team doesn't flap!)
				local objLoc = GetLaneObjectiveLocation(camp.lane, camp.targetTier)
				local wiped = (hgEval.aliveAllies <= 2 and hgEval.aliveEnemies >= hgEval.aliveAllies + 1)
					or (camp.targetTier <= 2 and hgEval.aliveAllies <= 2 and hgEval.aliveEnemies >= 2)
					or (camp.targetTier <= 2 and (State.totalAllyNW - State.totalEnemyNW) < -2500 and hgEval.aliveAllies <= 3 and hgEval.aliveEnemies >= 2 and CountAliveAlliesNearLoc(objLoc, 2200) < 2)
					or (hgEval.aliveAllies <= hgEval.aliveEnemies - 2)
				local enemyDead = 5 - hgEval.aliveEnemies
				local activelySieging = (enemyDead >= 2) or (CountAliveAlliesNearLoc(objLoc, 2600) >= 1)
				local timedOut = (not activelySieging) and ((now - camp.startedAt) > (camp.isCounterPush and 45.0 or 95.0))
				local ecoCollapsed = false

				if not camp.isCounterPush and EvaluateEnemyRespawnDisband(camp.lane, camp.targetTier, now) then
					if camp.targetTier <= 2 then State.lastOuterPushEndedAt = now end
					State.pushCampaign, State.stickyFocusLane, State.stickyFocusUntil = nil, nil, -100
					State.pushCooldownUntil = now + (camp.targetTier <= 2 and 35.0 or 22.0)
					State.lowHPDisbandUntil = now + 12.0
					common.SendTeamChatOnce(bot, "push_disband_respawn", Localization.Get('say_push_disband_respawn'), 30)
					return MakeIdleCampaign("disband_low_hp_respawn", hgEval, teamPower)
				end
				if camp.isCounterPush then
					-- Behind-team empty-lane counter-push:
					-- 1) Abort immediately if enemies are pressing ANY of our T2/HG towers or <4 allies alive!
					-- 2) Abort cleanly without feeding if >=2 enemies rotate to defend & outgun us!
					-- 3) Abort if enemies are pushing OUR own towers on this exact same lane!
					if hgEval.aliveAllies < 4 or IsEnemyPressingAnyT2OrHGLane() then
						ecoCollapsed = true
					elseif objLoc ~= nil then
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
					-- Unified Live Effective NW (Aegis 2x!) vs Target HG Tower Virtual NW with stay hysteresis
					local staySquad = S.BuildPushSquad(camp.lane, camp.targetTier, objLoc, true)
					if staySquad == nil then
						ecoCollapsed = true
					else
						for pid, v in pairs(camp.pushSquad or {}) do if v and State.allies[pid] and State.allies[pid].alive then staySquad[pid] = true end end
						camp.pushSquad = staySquad
					end
				else
					-- Unified Advantage-Push / Disadvantage-Gank check for outer towers (T1/T2):
					local staySquad = S.BuildPushSquad(camp.lane, camp.targetTier, objLoc, true)
					if staySquad == nil then
						State.lastOuterPushEndedAt = now
						State.failedPushLaneUntil = State.failedPushLaneUntil or {}
						State.failedPushLaneUntil[camp.lane] = now + 75.0
						State.pushCampaign, State.stickyFocusLane, State.stickyFocusUntil = nil, nil, -100
						State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + 45.0)
						return MakeIdleCampaign("reset_disadvantage_hunt", hgEval, teamPower)
					end
					for pid, v in pairs(camp.pushSquad or {}) do if v and State.allies[pid] and State.allies[pid].alive then staySquad[pid] = true end end
					camp.pushSquad = staySquad
				end

				if camp.isCounterPush and EvaluateEnemyRespawnDisband(camp.lane, camp.targetTier, now) then
					State.pushCampaign, State.stickyFocusLane, State.stickyFocusUntil = nil, nil, -100
					State.pushCooldownUntil = now + 22.0
					State.lowHPDisbandUntil = now + 12.0
					common.SendTeamChatOnce(bot, "push_disband_respawn", Localization.Get('say_push_disband_respawn'), 30)
					return MakeIdleCampaign("disband_low_hp_respawn", hgEval, teamPower)
				end

				if wiped or timedOut or ecoCollapsed then
					local wasCounter, endedTier, endedLane = camp.isCounterPush, camp.targetTier, camp.lane
					State.pushCampaign, camp = nil, nil
					if endedTier <= 2 then
						State.lastOuterPushEndedAt = now
						State.failedPushLaneUntil = State.failedPushLaneUntil or {}
						State.failedPushLaneUntil[endedLane] = now + 75.0
						State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + 45.0)
					elseif wiped or ecoCollapsed then
						State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + (wasCounter and 15.0 or 22.0))
					end
				end
			end
		end

		-- Clear stale push cooldown early ONLY on a decisive >=2-enemy pickoff with >=4 alive allies!
		if camp == nil and (5 - hgEval.aliveEnemies) >= 2 and hgEval.aliveAllies >= 4 and hgEval.aliveAllies > hgEval.aliveEnemies then
			State.pushCooldownUntil = math.min(State.pushCooldownUntil or -100, now)
		end

		-- 2. Try starting a new campaign if none active and off failure cooldown
		local minCampaignTime = timeline.isTurbo and (6 * 60) or (10 * 60)
		local earlyWipeTime = timeline.isTurbo and (5.5 * 60) or (9.5 * 60)
		if camp == nil and now >= State.pushCooldownUntil and now >= (State.lowHPDisbandUntil or -100) and now >= earlyWipeTime then
			local enemyDead = 5 - hgEval.aliveEnemies
			local pickoffWindow = (now >= minCampaignTime and enemyDead >= 1 and hgEval.aliveAllies > hgEval.aliveEnemies)
				or (now >= earlyWipeTime and enemyDead >= 2)
			local lane = allRazed and LANE_MID or preferredLane
			-- On pickoff OR when HG is gated (I-16 >=2 T2s alive / rally CD), redirect cleanly to best outer T1/T2 lane!
			local preferOuter = not allRazed and (pickoffWindow or (lane ~= nil and S.GetLaneTier(lane) >= 3 and not hgEval.allowed))
			if preferOuter then
				local bestPickLane, bestPickScore = nil, -999999
				local tcx, tcy, tcc = 0, 0, 0
				for _, al in pairs(State.allies) do
					if al.alive and al.loc ~= nil then tcx, tcy, tcc = tcx + al.loc.x, tcy + al.loc.y, tcc + 1 end
				end
				local teamCen = (tcc > 0) and Vector(tcx / tcc, tcy / tcc, 0) or nil
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					local t = S.GetLaneTier(ln)
					if t <= 2 then
						local oLoc = GetLaneObjectiveLocation(ln, t)
						local tSlots = common.LANE_TOWER_SLOTS[ln]
						local tw = (tSlots ~= nil) and GetTower(GetOpposingTeam(), tSlots[t]) or nil
						local twHp = (tw ~= nil and not tw:IsNull() and tw:IsAlive()) and J.GetHP(tw) or 1.0
						local nearAl = oLoc and CountAliveAlliesNearLoc(oLoc, 3400) or 0
						local cenDist = (oLoc ~= nil and teamCen ~= nil) and J.GetDistance(oLoc, teamCen) or 4500
						local fAmt = GetLaneFrontAmount(myTeam, ln, false) or 0.5
						local failPen = (State.failedPushLaneUntil ~= nil and now < (State.failedPushLaneUntil[ln] or -100)) and -1800 or 0
						local sc = (3 - t) * 450 + nearAl * 900 - cenDist * 0.25 + fAmt * 550 + (1.0 - twHp) * 500 + (ln == LANE_MID and 120 or 0) + failPen
						if sc > bestPickScore then bestPickScore, bestPickLane = sc, ln end
					end
				end
				if bestPickLane ~= nil then lane = bestPickLane end
			end
			if lane ~= nil and (allRazed or not S.IsLaneRazed(lane)) then
				local tier = allRazed and 4 or S.GetLaneTier(lane)
				if EvaluateEnemyRespawnDisband(lane, tier, now) then
					return MakeIdleCampaign("disband_low_hp_respawn", hgEval, teamPower)
				end
				local candidateObjLoc = GetLaneObjectiveLocation(lane, tier)
				if not allRazed and IsTeamRoshanReadyNow(now) and CountAliveAlliesNearLoc(candidateObjLoc, 2600) < 2 then
					return MakeIdleCampaign("yield_roshan_ready", hgEval, teamPower)
				end
				local timelineUrgent = (tier == 1 and timeline.pushT1Now) or (tier == 2 and timeline.pushT2Now)

				if tier >= 3 then
					local enoughHeroes = (hgEval.aliveAllies >= 3) or (hgEval.enemyPower == 0 and hgEval.aliveAllies >= 2)
					local pushSq = (hgEval.allowed and enoughHeroes) and S.BuildPushSquad(lane, tier, candidateObjLoc, false) or nil
					if pushSq ~= nil then
						camp = {
							active = true, lane = lane, targetTier = tier, startedAt = now,
							pushSquad = pushSq, hgWaitStartAt = nil, hgWaitDeadline = nil, hgLastCallAt = nil, isCounterPush = false,
						}
						State.pushCampaign = camp
						AnnouncePushCampaign(bot, lane, tier, allRazed, false)
					end
				else
					-- Unified Advantage-Push vs Disadvantage-Gank:
					-- Start outer push whenever dynamic push squad beats (enemyLiveNW + targetTowerVirtualNW)
					-- — automatically fires on pickoffs, Aegis window, or real lead, and stays in gank mode otherwise!
					local canStartOuter = (hgEval.aliveAllies >= 3)
						or (hgEval.aliveAllies >= 2 and hgEval.aliveEnemies == 0 and CountAliveAlliesNearLoc(candidateObjLoc, 2800) >= 2)
					local pushSq = canStartOuter and S.BuildPushSquad(lane, tier, candidateObjLoc, false) or nil
					if pushSq ~= nil then
						camp = {
							active = true, lane = lane, targetTier = tier, startedAt = now,
							pushSquad = pushSq, sawEnemyDead = (enemyDead >= 1), hgWaitStartAt = nil, isCounterPush = false,
						}
						State.pushCampaign = camp
						AnnouncePushCampaign(bot, lane, tier, false, false)
					end
				end
			end
			-- Strict Advantage-Push / Disadvantage-Gank discipline:
			-- When behind and dynamic BuildPushSquad returns nil, stay in Pos 1/2 farm + Pos 3/4/5 gank mode (no suicide counter-push)!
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

	function S.ShouldExitEnemyBaseAfterRax(bot)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
		if DotaTime() >= (State.postHGRetreatUntil or -100) or S.AreAllLanesRazed() then return false end
		local enAnc = GetAncient(GetOpposingTeam())
		if enAnc == nil or GetUnitToUnitDistance(bot, enAnc) >= 2950 then return false end
		return S.EvaluateHighGroundPush().aliveEnemies >= 1
	end

	-- Outer T1/T2 squad-staging gate with 4+1 split-push awareness & anti-deadlock timeout:
	-- When enemies are visibly occupied >=4500u away (e.g. chasing a split-pushing human carry),
	-- evaluate LOCAL enemy defense instead of blocking 4 bots outside an unguarded outer tower!
	function S.GetOuterPushStagingReady(lane, tier, objLoc)
		if tier > 2 or objLoc == nil then return true end
		local camp = State.pushCampaign
		if camp == nil or not camp.active or camp.lane ~= lane then return true end
		local eff = S.GetEffectiveTeamNW()
		if eff.aliveEnemies <= 1 then return true end
		local now = DotaTime()
		local towerNW = S.GetTargetTowerVirtualNW(lane, tier)
		local defenseNW = eff.enemyLiveNW + towerNW

		-- Measure enemies visibly occupied on the opposite side of the map (>=4500u away, FRESH <=4.5s sight!) vs local/fog threats
		local farOccupied, localEnemyNW = 0, 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive then
				local hasLoc = enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0)
				if hasLoc and (enemy.lastSeenAgo or 999) <= 4.5 and J.GetDistance(enemy.lastLoc, objLoc) >= 4500 then
					farOccupied = farOccupied + 1
				else
					localEnemyNW = localEnemyNW + (enemy.nw or 0) * (enemy.hasAegis and 2.0 or 1.0)
				end
			end
		end
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp ~= nil and tp.playerid ~= nil and GetTeamForPlayer(tp.playerid) == GetOpposingTeam()
			and tp.location ~= nil and J.GetDistance(tp.location, objLoc) <= 2400 then
				local en = State.enemies[tp.playerid]
				localEnemyNW = localEnemyNW + ((en and en.nw) or 4000)
			end
		end
		local localDefenseNW = localEnemyNW + towerNW

		local stagedNW, stagedCount, stagedAssigned, totalAssigned, stagedBots, aliveBots = 0, 0, 0, 0, 0, 0
		local missingBotCore, missingHumanCore, missingCarryOrAegis, stagedHasAegis = false, false, false, false
		local stageRadius = (tier == 2) and 2650 or 2100
		for pid, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil then
				if not ally.isHuman then aliveBots = aliveBots + 1 end
				local inSquad = (camp.pushSquad == nil) or (camp.pushSquad[pid] == true)
				local nearObj = J.GetDistance(ally.loc, objLoc) <= stageRadius
				if nearObj then
					stagedNW = stagedNW + (ally.nw or 0) * (ally.hasAegis and 2.0 or 1.0)
					stagedCount = stagedCount + 1
					if ally.hasAegis then stagedHasAegis = true end
					if not ally.isHuman then stagedBots = stagedBots + 1 end
				end
				if inSquad then
					totalAssigned = totalAssigned + 1
					if nearObj then stagedAssigned = stagedAssigned + 1
					else
						if ally.hasAegis or (ally.pos or 5) <= 2 then missingCarryOrAegis = true end
						if (ally.pos or 5) <= ((eff.aliveEnemies >= 3) and 3 or 2) then
							if ally.isHuman then missingHumanCore = true else missingBotCore = true end
						end
					end
				end
			end
		end
		if totalAssigned > 0 and stagedAssigned >= totalAssigned then camp.outerStageSince = nil; return true end
		-- 4-man double-carry release: Pos 1/2 (+ Aegis) on site dominating local defense while Pos 3 split-pushes
		if not missingCarryOrAegis and stagedCount >= math.min(4, eff.aliveAllies) and stagedNW >= localDefenseNW + ((eff.aliveEnemies <= 3) and 1200 or 3200) then camp.outerStageSince = nil; return true end
		-- 4+1 split-push release: >=3 enemies freshly tied up across map
		if (((farOccupied >= 3 and stagedCount >= 3 and (not missingBotCore or eff.aliveEnemies <= 2)) or (missingHumanCore and farOccupied >= 2 and not missingBotCore and stagedBots >= math.min(3, aliveBots)))) and stagedNW >= localDefenseNW - 400 then camp.outerStageSince = nil; return true end
		if missingHumanCore and not missingBotCore and stagedBots >= math.min(3, aliveBots) and stagedNW >= localDefenseNW + 600 then camp.outerStageSince = nil; return true end
		local missingCore = missingBotCore or missingHumanCore
		if not missingCore and stagedCount >= math.min(4, eff.aliveAllies) and stagedNW >= defenseNW - 400 then camp.outerStageSince = nil; return true end
		if (not missingCore or eff.aliveEnemies <= 2) and stagedCount >= math.min(3, eff.aliveAllies) and stagedNW >= defenseNW + 2800 then camp.outerStageSince = nil; return true end
		-- Staging timeout: never release without carry/Aegis core; allow extra time when escorting a distant wave or pure-bot walk
		if stagedCount >= 2 then
			if camp.outerStageSince == nil then camp.outerStageSince = now end
			local waited = now - camp.outerStageSince
			local wf = GetLaneFrontLocation(GetTeam(), lane, 0)
			local abortSec = (wf ~= nil and J.GetDistance(wf, objLoc) > 2200) and 48.0 or (missingHumanCore and 22.0 or 36.0)
			if waited >= 14.0 and stagedCount >= 3 and not missingCarryOrAegis and ((not missingBotCore and (stagedHasAegis or stagedNW >= localDefenseNW - 600)) or stagedNW >= localDefenseNW + 2500) then
				camp.outerStageSince = nil; return true
			elseif waited >= abortSec then
				State.lastOuterPushEndedAt = now
				State.failedPushLaneUntil = State.failedPushLaneUntil or {}
				State.failedPushLaneUntil[lane] = now + 75.0
				State.pushCampaign = nil
				State.pushCooldownUntil = math.max(State.pushCooldownUntil or -100, now + 18.0)
				return false
			end
		else camp.outerStageSince = nil end
		return false
	end

	function S.AnnounceHighGroundPush(bot, lane) AnnouncePushCampaign(bot, lane or LANE_MID, S.AreAllLanesRazed() and 4 or 3, S.AreAllLanesRazed()) end
	common.GetLaneObjectiveLocation, common.CountAliveAlliesNearLoc = GetLaneObjectiveLocation, CountAliveAlliesNearLoc
	common.IsEnemyThreateningOurHighGround, common.CanTeamTakeRoshanNow = IsEnemyThreateningOurHighGround, CanTeamTakeRoshanNow
end

return M
