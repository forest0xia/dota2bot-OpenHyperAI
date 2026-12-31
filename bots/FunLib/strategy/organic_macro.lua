-- ============================================================================
-- strategy/organic_macro.lua
-- Global First-Principle Macro Engine (I-5 / C-02 / C-03 / C-05 Resolution):
--   1. Tower Hero-Equivalent Value: `1.15 - n * 0.15` (no phantom fog inflation)
--   2. Enemy Grouped Push Detection -> Immediate Opposite-2-Lane Counter-Push
--      by nearest-lane proximity when behind / unable to win straight-up fight
--   3. Advantage Organic 3-Lane Local-Outnumber Push (no single-lane 0.18 lock!)
--   4. >1500u Active Neutral Camp Finish (smooth jungle -> lane push flow)
--   5. HG Threat-Lane TP-Ready Core Exemption (avoid 5-man passive HG turtling)
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

local OTHER_LANES = {
	[LANE_TOP] = { LANE_MID, LANE_BOT },
	[LANE_MID] = { LANE_TOP, LANE_BOT },
	[LANE_BOT] = { LANE_TOP, LANE_MID },
}

function M.Init(S, State, common)
	-- Exact User Spec (C-05): When n enemies push a tower, model tower value as (1.15 - n * 0.15) heroes.
	-- n=1 -> 1.00, n=2 -> 0.85, n=3 -> 0.70, n=4 -> 0.55, n=5 -> 0.40 (floor 0.25).
	function S.GetTowerHeroEquivalent(nEnemies)
		local n = math.max(1, nEnemies or 1)
		return math.max(0.25, 1.15 - n * 0.15)
	end

	-- Count incoming enemy teleports arriving near `loc` within `radius`.
	function S.CountIncomingEnemyTPsNear(loc, radius)
		if loc == nil then return 0 end
		local r = radius or 2400
		local enTeam = GetOpposingTeam()
		local cnt = 0
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp ~= nil and tp.playerid ~= nil and GetTeamForPlayer(tp.playerid) == enTeam
			and tp.location ~= nil and J.GetDistance(tp.location, loc) <= r then
				cnt = cnt + 1
			end
		end
		return cnt
	end

	-- Detect whether the enemy team has shown grouped pushing one of our lanes (the instant they show!)
	-- and evaluate whether we can beat them straight-up (including tower value 1.15 - 0.15*n) or should
	-- immediately counter-push the OTHER two lanes by nearest-lane proximity!
	function S.GetEnemyGroupedPushThreat()
		S.UpdateTracker()
		local myTeam = GetTeam()
		local bestLane, bestCnt, bestTier, bestAttackerNW, bestLoc = nil, 0, 1, 0, nil

		for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local slots = common.LANE_TOWER_SLOTS[ln]
			local frontTw, frontTier = nil, 3
			for t = 1, 3 do
				local tw = GetTower(myTeam, slots[t])
				if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
					frontTw, frontTier = tw, t
					break
				end
			end
			local checkLoc = (frontTw ~= nil) and frontTw:GetLocation() or GetLaneFrontLocation(myTeam, ln, 0)
			if checkLoc ~= nil then
				-- Detect enemy 3+ man marches EARLY across ALL tiers (even 40s before reaching T2/T3!) on our half of the lane
				-- so opposite lanes immediately build threat-lane pressure and respawned heroes never burn TP away!
				local scanR = (frontTier >= 3) and 3400 or 2600
				local corridorMax = (frontTier >= 3) and 6200 or 5000
				local cnt, nwSum = 0, 0
				for _, en in pairs(State.enemies) do
					if en.alive and en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0)
					and (en.lastSeenAgo or 999) <= 8.0 then
						local dCheck = J.GetDistance(en.lastLoc, checkLoc)
						local matched = (dCheck <= scanR)
						if not matched and dCheck <= corridorMax then
							local czEn = S.GetLocationControlInfo and S.GetLocationControlInfo(en.lastLoc) or nil
							if czEn ~= nil and not czEn.isEnemySide and GetAmountAlongLane ~= nil then
								local okA, lInfo = pcall(GetAmountAlongLane, ln, en.lastLoc)
								if okA and lInfo ~= nil and (lInfo.distance or 9999) <= 1350 then
									matched = true
								end
							end
						end
						if matched then
							cnt = cnt + 1
							nwSum = nwSum + (en.nw or 0) * (en.hasAegis and 1.65 or 1.0)
						end
					end
				end
				if cnt > bestCnt then
					bestLane, bestCnt, bestTier, bestAttackerNW, bestLoc = ln, cnt, frontTier, nwSum, checkLoc
				end
			end
		end

		if bestLane == nil or bestCnt < 3 then
			return { active = false, lane = nil, enemyCount = 0, tier = 0, canBeatStraight = true, counterLanes = {} }
		end

		local aliveAllyNW, aliveAllyCnt = 0, 0
		for _, al in pairs(State.allies) do
			if al.alive then
				aliveAllyNW = aliveAllyNW + (al.nw or 0) * (al.hasAegis and 2.0 or 1.0)
				aliveAllyCnt = aliveAllyCnt + 1
			end
		end
		local avgAllyNW = (aliveAllyCnt > 0) and (aliveAllyNW / aliveAllyCnt) or 6000
		local towerEqNW = S.GetTowerHeroEquivalent(bestCnt) * avgAllyNW
		local totalLead = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		local canBeatStraight = (aliveAllyCnt >= bestCnt)
			and (aliveAllyNW + towerEqNW >= bestAttackerNW * 1.04)
			and (totalLead >= -2500)

		return {
			active = true,
			lane = bestLane,
			tier = bestTier,
			loc = bestLoc,
			enemyCount = bestCnt,
			canBeatStraight = canBeatStraight,
			counterLanes = OTHER_LANES[bestLane] or {},
		}
	end

	-- C-02 HG Threat-Lane Core Exemption:
	-- During an enemy T3 High-Ground push (Ancient NOT directly threatened) while behind, ALWAYS preserve ONE
	-- threat-lane core pushing an opposite lane instead of 5-man passive HG turtling!
	-- Priority 1: A distant Pos 1/2 core already >4200u away with NO TP ready (walking back takes 12-30s, destroys
	--             the threat lane, and feeds 1v5; let TP-ready teammates TP straight inside HG to wave-clear & Glyph!).
	-- Priority 2: Otherwise (>=4 alive), keep the furthest TP-ready Pos 1/2 core (>2800u) pushing the threat lane
	--             (TPs home immediately if a fight breaks out or enemies hit Ancient!).
	function S.GetHGThreatLaneCorePid(defendLane)
		S.UpdateTracker()
		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		if ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 1650) >= 1 then
			return nil
		end
		local totalLead = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		if totalLead >= -1500 then
			return nil
		end
		local aliveCnt = 0
		for _, al in pairs(State.allies) do if al.alive then aliveCnt = aliveCnt + 1 end end
		if aliveCnt < 3 then return nil end

		local slots = common.LANE_TOWER_SLOTS[defendLane]
		local t3 = (slots ~= nil) and GetTower(myTeam, slots[3]) or nil
		local ourAncLoc = (ourAnc ~= nil and not ourAnc:IsNull()) and ourAnc:GetLocation() or nil
		local hubLoc = (t3 ~= nil and not t3:IsNull() and t3:IsAlive()) and t3:GetLocation() or ourAncLoc
		if hubLoc == nil then return nil end

		-- C-02 Immediate Combat-TP Release: the instant HG defenders actually take hero damage or suffer a death,
		-- STOP exempting any TP-ready core so they switch to DTOP/DMID/DBOT(0.96) and TP inside High Ground on Tick 1!
		local hgCombatActive = (S.HadRecentAllyDeathNear ~= nil and S.HadRecentAllyDeathNear(hubLoc, 1950, 7.0))
		if not hgCombatActive then
			for _, al in pairs(State.allies) do
				if al.alive and al.unit ~= nil and not al.unit:IsNull() and al.loc ~= nil
				and J.GetDistance(al.loc, hubLoc) <= 1850
				and al.unit:WasRecentlyDamagedByAnyHero(3.5) then
					hgCombatActive = true
					break
				end
			end
		end

		-- Never exempt a core who is ALREADY inside/adjacent to our own base (<=3800u from Ancient, e.g. Top T3
		-- is 4400u from Bot T3 yet still inside our own base!) — threat-lane cores must actually be out on the map!
		local function IsOutsideOwnBase(alLoc, minAncDist)
			return ourAncLoc == nil or J.GetDistance(alLoc, ourAncLoc) > (minAncDist or 3800)
		end

		-- Priority 1: Distant Pos 1/2 core (>4200u from T3 AND outside own base) without TP ready — walking back
		-- takes 12-30s and kills our threat lane!
		local bestNoTpPid, bestNoTpDist = nil, 4200
		for pid, al in pairs(State.allies) do
			if al.alive and (al.pos == 1 or al.pos == 2) and not al.canTP and al.loc ~= nil and IsOutsideOwnBase(al.loc, 4200) then
				local d = J.GetDistance(al.loc, hubLoc)
				if d > bestNoTpDist then
					bestNoTpDist = d
					bestNoTpPid = pid
				end
			end
		end
		if bestNoTpPid ~= nil then
			return bestNoTpPid
		end

		-- Once HG combat has erupted, NEVER keep a TP-ready core exempted away from the base fight!
		if hgCombatActive or aliveCnt < 4 then return nil end

		-- Priority 2: Furthest alive Pos 1/2 core with ready TP scroll (>2800u from T3 AND outside own base)
		local bestPid, bestDist = nil, 2800
		for pid, al in pairs(State.allies) do
			if al.alive and (al.pos == 1 or al.pos == 2) and al.canTP and al.loc ~= nil and IsOutsideOwnBase(al.loc, 3800) then
				local d = J.GetDistance(al.loc, hubLoc)
				if d > bestDist then
					bestDist = d
					bestPid = pid
				end
			end
		end
		if bestPid ~= nil then
			return bestPid
		end

		-- Priority 3: Guarantee at least ONE threat-lane core ALREADY outside our base (>4600u from Ancient)
		-- stays pushing whenever >=4 allies are alive and Ancient is safe — never walk a core OUT of our own base!
		local bestOutPid, bestOutDist = nil, 2200
		for pid, al in pairs(State.allies) do
			if al.alive and (al.pos == 1 or al.pos == 2) and al.loc ~= nil and IsOutsideOwnBase(al.loc, 4600) then
				local d = J.GetDistance(al.loc, hubLoc)
				if d > bestOutDist then
					bestOutDist = d
					bestOutPid = pid
				end
			end
		end
		return bestOutPid
	end

	-- C-02 Mid-Camp Finish Rule ('超过1500码就接着打目前的野，从打野自然转到推线'):
	-- ONLY applies when the hero is ALREADY actively hitting a neutral camp in BOT_MODE_FARM
	-- (injured creep <96% HP or current attack target within engage range), NEVER when a hero
	-- marching to a team push walks past untouched sleeping jungle camps!
	function S.IsBotFinishingDistantCamp(bot, pushObjLoc, pushTier)
		if bot == nil or bot:IsNull() or not bot:IsAlive() or pushObjLoc == nil then return false end
		if (pushTier or 2) >= 3 then return false end -- HG/Ancient siege never delays for a camp
		if S.GetTormentorLockLevel() ~= "none" or S.IsRoshanCommitted() then return false end
		if S.IsAssignedDefender(bot) then return false end
		local curMode = bot:GetActiveMode()
		if curMode == BOT_MODE_PUSH_TOWER_TOP or curMode == BOT_MODE_PUSH_TOWER_MID or curMode == BOT_MODE_PUSH_TOWER_BOT then
			return false
		end
		local distToPush = GetUnitToLocationDistance(bot, pushObjLoc)
		if distToPush <= 1500 then return false end
		local atkTarget = bot:GetAttackTarget()
		local engageRange = math.max(460, ((bot.GetAttackRange and bot:GetAttackRange()) or 300) + 180)
		local neutrals = bot:GetNearbyNeutralCreeps(math.min(720, engageRange)) or {}
		for i = 1, #neutrals do
			local c = neutrals[i]
			if J.IsValid(c) and c:IsAlive() and not J.IsRoshan(c) and not J.IsTormentor(c) then
				if c == atkTarget or J.GetHP(c) < 0.96 then
					return true
				end
			end
		end
		return false
	end

	-- Deterministic Pos 1 / Pos 2 Opposite-2-Lane Split (Invariant I-15):
	-- When enemies group on one lane, Pos 1 and Pos 2 split across the OTHER TWO lanes respecting
	-- Left-of-Mid vs Right-of-Mid ownership so both cores NEVER collide onto the same side lane!
	--   * Radiant: Pos 1 owns BOT (or MID when Bot is pushed), Pos 2 owns TOP (or MID when Top is pushed)
	--   * Dire:    Pos 1 owns TOP (or MID when Top is pushed), Pos 2 owns BOT (or MID when Bot is pushed)
	function S.GetAssignedCounterPushLane(bot, threat)
		if bot == nil or bot:IsNull() or threat == nil or not threat.active then return nil end
		local myTeam = GetTeam()
		local valid = {}
		for _, cLn in ipairs(threat.counterLanes or {}) do
			if not S.IsLaneRazed(cLn) and S.GetLaneTier(cLn) <= 3 then
				valid[#valid + 1] = cLn
			end
		end
		if #valid == 0 then return nil end
		if #valid == 1 then return valid[1] end

		local myPos = J.GetPosition(bot) or 3
		if myPos == 1 or myPos == 2 then
			local ownSideLane = (myTeam == TEAM_RADIANT)
				and ((myPos == 1) and LANE_BOT or LANE_TOP)
				or ((myPos == 1) and LANE_TOP or LANE_BOT)
			local preferred = (threat.lane == ownSideLane) and LANE_MID or ownSideLane
			local hasPreferred = (valid[1] == preferred) or (valid[2] == preferred)
			if hasPreferred then
				local partnerPos = (myPos == 1) and 2 or 1
				local partnerActive = false
				for pid, ally in pairs(State.allies) do
					if ally.pos == partnerPos and (ally.alive or (ally.reviveTime or 999) <= 30.0) then
						local isPartnerDef = State.assignedDefenders ~= nil
							and State.assignedDefenders[pid] ~= nil
							and (State.assignedDefenders[pid].untilTime or 0) >= DotaTime()
						if not isPartnerDef then
							partnerActive = true
							break
						end
					end
				end
				if partnerActive then
					return preferred
				end
				-- If partner is dead >30s or locked defending HG, stay on the other counter-lane ONLY if already right on it
				local otherLn = (valid[1] == preferred) and valid[2] or valid[1]
				local otherLf = GetLaneFrontLocation(myTeam, otherLn, 0)
				if otherLf ~= nil and GetUnitToLocationDistance(bot, otherLf) <= 2200 then
					return otherLn
				end
				return preferred
			end
		end

		local nearestCounter, bestDist = nil, 999999
		for _, cLn in ipairs(valid) do
			local clf = GetLaneFrontLocation(myTeam, cLn, 0)
			local d = (clf ~= nil) and GetUnitToLocationDistance(bot, clf) or 99999
			if d < bestDist then
				bestDist = d
				nearestCounter = cLn
			end
		end
		return nearestCounter
	end

	-- Threat-Lane Shadow Loop (User Spec):
	-- When a healthy Pos 1/2 core pressures their opposite threat lane and draws 1 enemy defender while >=3 other
	-- enemies show far away (or dead+far >= 4 accounted for), peel cleanly from the defender and strip adjacent
	-- enemy jungle camps (>=1550u from defender); if defender leaves -> counter_push resumes immediately; if
	-- defender pushes our wave back past half-court -> cut the next enemy wave behind them; if the main pushed
	-- lane breaks into a real clash -> tp_scroll immediately TPs in to clean up!
	function S.GetThreatLaneShadowState(bot)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return nil end
		local myPos = J.GetPosition(bot) or 3
		if myPos ~= 1 and myPos ~= 2 then return nil end
		if J.GetHP(bot) < 0.55 or S.IsAssignedDefender(bot) then return nil end
		local threat = S.GetEnemyGroupedPushThreat()
		if threat == nil or not threat.active or (threat.enemyCount or 0) < 3 or threat.loc == nil then return nil end
		local cLane = S.GetAssignedCounterPushLane(bot, threat)
		if cLane == nil or cLane == threat.lane then return nil end

		local myTeam = GetTeam()
		local enemyTeam = GetOpposingTeam()
		local botLoc = bot:GetLocation()
		if J.GetDistance(botLoc, threat.loc) < 4200 then return nil end

		local targetQuad
		if cLane == LANE_BOT then
			targetQuad = (myTeam == TEAM_RADIANT) and "enemy_triangle" or "enemy_safe"
		elseif cLane == LANE_TOP then
			targetQuad = (myTeam == TEAM_RADIANT) and "enemy_safe" or "enemy_triangle"
		else
			targetQuad = (myPos == 1) and "enemy_triangle" or "enemy_safe"
		end

		local cTier = S.GetLaneTier(cLane)
		local cFront = GetLaneFrontLocation(myTeam, cLane, 0)
		local cObj = common.GetLaneObjectiveLocation(cLane, cTier) or cFront
		local botInfo = S.GetLocationControlInfo and S.GetLocationControlInfo(botLoc) or nil
		local nearThreatLane = (botInfo ~= nil and botInfo.quadrant == targetQuad)
			or (cObj ~= nil and J.GetDistance(botLoc, cObj) <= 3800)
			or (cFront ~= nil and J.GetDistance(botLoc, cFront) <= 3200)
		if not nearThreatLane then return nil end

		local defenders, farOrDead = 0, 0
		local defLoc = nil
		local seenDefPids = {}
		for pid, en in pairs(State.enemies) do
			if not en.alive then
				farOrDead = farOrDead + 1
			elseif en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0) and (en.lastSeenAgo or 999) <= 10.0 then
				local dBot = J.GetDistance(en.lastLoc, botLoc)
				local dObj = (cObj ~= nil) and J.GetDistance(en.lastLoc, cObj) or 99999
				local dFront = (cFront ~= nil) and J.GetDistance(en.lastLoc, cFront) or 99999
				if dBot <= 3200 or dObj <= 3000 or dFront <= 2800 then
					defenders = defenders + 1
					seenDefPids[pid] = true
					defLoc = en.lastLoc
				elseif (en.lastSeenAgo or 999) <= 8.0 and dBot >= 4200 then
					farOrDead = farOrDead + 1
				end
			end
		end
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp ~= nil and tp.playerid ~= nil and not seenDefPids[tp.playerid]
			and GetTeamForPlayer(tp.playerid) == enemyTeam and tp.location ~= nil then
				if J.GetDistance(tp.location, botLoc) <= 2800
				or (cObj ~= nil and J.GetDistance(tp.location, cObj) <= 2600)
				or (cFront ~= nil and J.GetDistance(tp.location, cFront) <= 2400) then
					defenders = defenders + 1
					seenDefPids[tp.playerid] = true
					defLoc = tp.location
				end
			end
		end
		if defenders ~= 1 or (farOrDead + defenders) < 4 then
			return nil
		end

		-- Wave-cut check: if the defender pushed our lane front back across half-court onto our side,
		-- locate a safe intercept point behind the defender on enemy half (outside living towers, >=1550u from enemies)!
		local canCutWave, waveCutLoc = false, nil
		local frontInfo = (cFront ~= nil and S.GetLocationControlInfo) and S.GetLocationControlInfo(cFront) or nil
		if frontInfo ~= nil and not frontInfo.isEnemySide and GetLocationAlongLane ~= nil then
			local enAnc = GetAncient(enemyTeam)
			local enAncLoc = (enAnc ~= nil) and enAnc:GetLocation() or nil
			local slots = common.LANE_TOWER_SLOTS[cLane] or {}
			local bestCutDist = 99999
			for _, a in ipairs({ 0.18, 0.24, 0.30, 0.36, 0.64, 0.70, 0.76, 0.82 }) do
				local pt = GetLocationAlongLane(cLane, a)
				if pt ~= nil then
					local ptInfo = S.GetLocationControlInfo(pt)
					local dEnAnc = (enAncLoc ~= nil) and J.GetDistance(pt, enAncLoc) or 9999
					if ptInfo ~= nil and ptInfo.isEnemySide and dEnAnc >= 2900 and dEnAnc <= 7400 then
						local clearTw = true
						for t = 1, 3 do
							local tw = GetTower(enemyTeam, slots[t])
							if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(pt, tw:GetLocation()) < 980 then
								clearTw = false
								break
							end
						end
						if clearTw and (defLoc == nil or J.GetDistance(pt, defLoc) >= 1550) then
							local dB = J.GetDistance(botLoc, pt)
							if dB < bestCutDist then
								bestCutDist = dB
								waveCutLoc = pt
							end
						end
					end
				end
			end
			canCutWave = (waveCutLoc ~= nil)
		end

		return {
			active = true,
			lane = cLane,
			enemyQuad = targetQuad,
			defenderLoc = defLoc,
			canCutWave = canCutWave,
			waveCutLoc = waveCutLoc,
		}
	end

	-- Unified Organic Push Evaluator for ANY lane (called by push/desire.ts):
	--   1. Mass enemy TP incoming -> mustPeel = true (C-03)
	--   2. Behind & enemies show grouped pushing another lane -> immediate 2-lane counter-push split (Global Rule!)
	--   3. Advantage / even & local allies outnumber visible+TP enemies on this lane -> continue pushing (C-02!)
	function S.EvaluateOrganicLanePush(bot, lane)
		S.UpdateTracker()
		if bot == nil or bot:IsNull() or not bot:IsAlive() or S.IsLaneRazed(lane) then
			return { allow = false, mustPeel = false, desire = 0, mode = "none", reason = "invalid" }
		end
		local now = DotaTime()
		local turbo = common.IsTurbo()
		if now < (turbo and (5.5 * 60) or (10 * 60)) then
			return { allow = false, mustPeel = false, desire = 0, mode = "none", reason = "early_laning" }
		end

		local myTeam = GetTeam()
		local laneTier = S.GetLaneTier(lane)
		local laneFront = GetLaneFrontLocation(myTeam, lane, 0)
		local objLoc = common.GetLaneObjectiveLocation(lane, laneTier) or laneFront
		local botLoc = bot:GetLocation()

		-- Local ally vs visible+TP enemy count around this lane
		local alliesNear = (laneFront ~= nil) and #J.GetAlliesNearLoc(laneFront, 2200) or 0
		local alliesAtBot = #J.GetAlliesNearLoc(botLoc, 1600)
		local effAllies = math.max(alliesNear, alliesAtBot)
		local enemiesNear = (laneFront ~= nil) and #J.GetLastSeenEnemiesNearLoc(laneFront, 2200) or 0
		local incomingTps = S.CountIncomingEnemyTPsNear(objLoc or laneFront, 2400)
		local effEnemies = enemiesNear + incomingTps

		-- C-03 Mass TP Peel: seeing >=2 enemy TPs making us locally outnumbered -> peel immediately!
		if incomingTps >= 2 and effEnemies > effAllies then
			return { allow = false, mustPeel = true, desire = 0, mode = "peel_tp", reason = "ret_mass_enemy_tp" }
		end

		-- Global Unifying Rule: Behind & enemies show grouped pushing another lane ->
		-- IMMEDIATELY counter-push our nearest opposite lane(s) ALL THE WAY TO ENEMY T3 HIGH GROUND (laneTier <= 3)!
		-- When the enemy-threatened lane's T2 is ALREADY dead (next tower is T3 High Ground), keep Pos 3/4/5
		-- at home staging T3 defense while the exempted threat-lane Pos 1/2 core pushes enemy T2/T3 HG!
		local threat = S.GetEnemyGroupedPushThreat()
		local threatOurTier = (threat.active and threat.tier) or 1
		local hgThreatPid = (threat.active and threatOurTier >= 3) and S.GetHGThreatLaneCorePid(threat.lane) or nil
		local isExemptHgCore = (hgThreatPid ~= nil and bot:GetPlayerID() == hgThreatPid)
		if threat.active and (not threat.canBeatStraight or isExemptHgCore) and lane ~= threat.lane and laneTier <= 3 then
			local myPos = J.GetPosition(bot) or 3
			local ourAncOrg = GetAncient(myTeam)
			local alreadyAtOurHG = (threatOurTier >= 3) and (
				(ourAncOrg ~= nil and GetUnitToLocationDistance(bot, ourAncOrg:GetLocation()) <= 3400)
				or (threat.loc ~= nil and GetUnitToLocationDistance(bot, threat.loc) <= 2800)
			)
			-- Behind enemy-push role split: ONLY Pos 1 & Pos 2 counter-push the opposite two lanes (trading towers
			-- & farming); when enemies already siege our T3 High Ground, ONLY the exempted outside threat-lane core
			-- stays out — NEVER pull a core ALREADY standing on our High Ground away to counter-push!
			local canCounterOnHgThreat = (myPos <= 2) and not alreadyAtOurHG and ((threatOurTier < 3) or isExemptHgCore)
			local maxCounterEnemies = (effAllies >= 2) and 1 or 0
			if canCounterOnHgThreat and not S.IsAssignedDefender(bot) and effEnemies <= maxCounterEnemies then
				local assignedCounter = S.GetAssignedCounterPushLane(bot, threat)
				if assignedCounter == lane then
					return { allow = true, mustPeel = false, desire = 0.84, mode = "counter_push", reason = "ok_immediate_counter_push" }
				end
			end
		end

		-- C-02 Organic 3-Lane Local-Outnumber Push ('任何路我方人多则续推'):
		-- Any lane where our local allies outnumber visible+TP enemies naturally continues pushing without
		-- throttling push desire for fog; when enemies are already marching 3+ onto a T2-less T3 HG lane,
		-- keep Pos 3/4/5 staging T3 defense instead of pulling the whole team away into another lane!
		if laneTier <= 2 then
			local hgBlockOtherLane = false
			if threat.active and threatOurTier >= 3 and lane ~= threat.lane then
				local myPos = J.GetPosition(bot) or 3
				local meState = State.allies[bot:GetPlayerID()]
				if not (myPos <= 2 and meState ~= nil and (meState.canTP or isExemptHgCore) and not S.IsAssignedDefender(bot)) then
					hgBlockOtherLane = true
				end
			end
			local totalLead = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
			local botNearLane = (laneFront ~= nil and GetUnitToLocationDistance(bot, laneFront) <= 2400)
				or (objLoc ~= nil and GetUnitToLocationDistance(bot, objLoc) <= 2600)
			-- Count alive enemies NOT confirmed visibly far (>=3800u) from this lane objective so an even/slight-lead
			-- squad never walks blind into a fog-covered enemy T2 TP trap without PushCampaign!
			local unconfirmedEnemies = 0
			local aliveEnOrg = 0
			for _, en in pairs(State.enemies) do
				if en.alive then
					aliveEnOrg = aliveEnOrg + 1
					local seenFar = en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0)
						and (en.lastSeenAgo or 999) <= 8.0 and objLoc ~= nil
						and J.GetDistance(en.lastLoc, objLoc) >= 3800
					if not seenFar then unconfirmedEnemies = unconfirmedEnemies + 1 end
				end
			end
			local minAlliesOrg = (laneTier == 2) and 3
				or ((now < (turbo and (7 * 60) or (14 * 60)) and J.GetPosition(bot) == 1) and 3 or 2)
			-- Never hijack an active gank/hunt/invasion squad mid-execution with casual local_outnumber T1/T2 pushing!
			local inActiveHuntSquad = S.IsInGankSquad(bot) and State.gankPlan ~= nil and State.gankPlan.kind ~= "space_push"
			-- Require a core, low-HP tower (<35%), 4+ group, confirmed fog advantage, or >=+2.5k lead before pushing
			-- a standing enemy T1 via local_outnumber so support/offlane trios never walk blind into fog T1 traps!
			local hasPushCoreNear = (J.GetPosition(bot) <= 2)
			if not hasPushCoreNear and laneFront ~= nil then
				for _, alOrg in pairs(State.allies) do
					if alOrg.alive and (alOrg.pos or 5) <= 2 and alOrg.loc ~= nil
					and (J.GetDistance(alOrg.loc, laneFront) <= 2200 or J.GetDistance(alOrg.loc, botLoc) <= 1600) then
						hasPushCoreNear = true
						break
					end
				end
			end
			local t1HpPctOrg = 1.0
			if laneTier == 1 and common.LANE_TOWER_SLOTS[lane] ~= nil then
				local enT1 = GetTower(GetOpposingTeam(), common.LANE_TOWER_SLOTS[lane][1])
				if enT1 ~= nil and not enT1:IsNull() and enT1:IsAlive() and enT1:GetMaxHealth() > 0 then
					t1HpPctOrg = enT1:GetHealth() / enT1:GetMaxHealth()
				end
			end
			local safeT1Org = (t1HpPctOrg < 0.35) or hasPushCoreNear or (effAllies >= 4) or (unconfirmedEnemies < effAllies) or (totalLead >= 2500)
			-- Tier 2 towers add ~1 hero equivalent of defensive power (C-05): never walk into 4-in-fog + T2 after T1 falls
			-- when PushCampaign declined T2! Require +2 confirmed hero margin (unconfirmedEnemies + 1 < effAllies) OR >=+3.5k lead.
			local t2PostCooldownBlock = (laneTier == 2) and (now < (State.pushCooldownUntil or -100)) and (aliveEnOrg >= 4) and (totalLead < 3500)
			local safeFogPush = (laneTier == 1 and safeT1Org) or (laneTier == 2 and (not t2PostCooldownBlock) and ((totalLead >= 3500 and unconfirmedEnemies < effAllies) or (unconfirmedEnemies + 1 < effAllies)))
			local enemyGroupedOnThisLane = threat.active and lane == threat.lane and (not threat.canBeatStraight or (threat.enemyCount or 0) >= effAllies)
			-- Never clump a behind team (<-1.5k, >=4 enemies alive) into a 4-5 man T1/T2 push when enemies aren't pushing,
			-- and never pull a distant core (>1600u) to pile onto a T1 already covered by >=2 allies when not ahead!
			local allowBehindOrgPush = (totalLead >= -1500) or (aliveEnOrg <= 3)
			local avoidT1CoreClump = (laneTier == 1) and (totalLead < 1500) and (aliveEnOrg >= 4)
				and ((J.GetPosition(bot) or 3) <= 2) and (alliesNear >= 2)
				and (objLoc ~= nil and GetUnitToLocationDistance(bot, objLoc) > 1600)
			if not inActiveHuntSquad and not hgBlockOtherLane and not enemyGroupedOnThisLane and not avoidT1CoreClump and botNearLane and effAllies >= minAlliesOrg and effAllies > effEnemies
			and safeFogPush and allowBehindOrgPush then
				if S.IsBotFinishingDistantCamp(bot, objLoc, laneTier) then
					return { allow = false, mustPeel = false, desire = 0, mode = "finish_camp", reason = "ret_finish_camp_1500" }
				end
				return { allow = true, mustPeel = false, desire = 0.84, mode = "local_outnumber", reason = "ok_local_outnumber_push" }
			end
		end

		return { allow = false, mustPeel = false, desire = 0, mode = "none", reason = "no_organic_trigger" }
	end
end

return M
