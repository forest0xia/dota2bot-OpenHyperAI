-- ============================================================================
-- strategy/team_objective.lua
-- Unified team objective selection, human intent inference, and deviator budget.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
	function S.GetActivePushCampaign()
		return State.pushCampaign
	end

	-- Infer what an allied human player is currently doing (mode + lane + whether deviating from `obj`)
	-- using live position, 1.5~3s movement vector toward objective, and nearby objectives/towers.
	local function InferHumanIntent(obj, now)
		local myTeam = GetTeam()
		local fountain = J.GetTeamFountain()
		local roshLoc = J.GetCurrentRoshanLocation()
		local humanMode = "none"
		local humanLane = nil
		local humanDeviating = false

		for pid, ally in pairs(State.allies) do
			if ally.isHuman then
				if not ally.alive or ally.loc == nil then
					humanMode = "dead"
					State.humanTrack[pid] = nil
					break
				end
				local hLoc = ally.loc
				local tr = State.humanTrack[pid]
				if tr == nil then
					tr = { prevLoc = hLoc, prevTime = now }
					State.humanTrack[pid] = tr
				end
				local prevLoc = tr.prevLoc
				if (now - tr.prevTime) >= 2.0 then
					tr.prevLoc = hLoc
					tr.prevTime = now
				end

				if fountain ~= nil and J.GetDistance(hLoc, fountain) <= 1500 then
					humanMode = "fountain"
					humanDeviating = false
					break
				end

				-- Classify human's likely current activity
				if roshLoc ~= nil and J.GetDistance(hLoc, roshLoc) <= 2400 then
					humanMode = "roshan"
				elseif J.GetDistance(hLoc, common.TORMENTOR_DAY_LOC) <= 2400 or J.GetDistance(hLoc, common.TORMENTOR_NIGHT_LOC) <= 2400 then
					humanMode = "tormentor"
				else
					-- Check if human is defending a threatened allied tower
					local defendLane = nil
					for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
						local slots = common.LANE_TOWER_SLOTS[ln]
						for _, sl in ipairs(slots) do
							local tw = GetTower(myTeam, sl)
							if tw ~= nil and tw:IsAlive() and J.GetDistance(hLoc, tw:GetLocation()) <= 2200
							and J.Utils.CountEnemyHeroesNear(tw:GetLocation(), 1800) >= 1 then
								defendLane = ln
								break
							end
						end
						if defendLane ~= nil then break end
					end

					if defendLane ~= nil then
						humanMode = "defend"
						humanLane = defendLane
					else
						-- Check if human is actively pushing / pressuring a specific lane front or enemy tower
						local bestLane = nil
						local bestDist = 2200
						for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
							local lf = GetLaneFrontLocation(myTeam, ln, 0)
							local lt = S.GetLaneTier(ln)
							local objL = common.GetLaneObjectiveLocation(ln, lt)
							local dLf = lf and J.GetDistance(hLoc, lf) or 99999
							local dObj = objL and J.GetDistance(hLoc, objL) or 99999
							local dMin = math.min(dLf, dObj)
							if dMin < bestDist then
								bestDist = dMin
								bestLane = ln
							end
						end
						if bestLane ~= nil then
							humanMode = "push"
							humanLane = bestLane
						else
							humanMode = "farm"
						end
					end
				end

				-- Evaluate whether human is aligned with or deviating from the current team objective
				if obj ~= nil and obj.active and obj.loc ~= nil then
					local distNow = J.GetDistance(hLoc, obj.loc)
					local movingToObj = (prevLoc ~= nil) and ((J.GetDistance(prevLoc, obj.loc) - distNow) >= 220)
					local aligned = (distNow <= 2800)
						or movingToObj
						or (obj.type == "push" and humanMode == "push" and humanLane == obj.lane)
						or (obj.type == "roshan" and humanMode == "roshan")
						or (obj.type == "tormentor" and humanMode == "tormentor")
						or (obj.type == "defend" and humanMode == "defend")
					humanDeviating = not aligned
				end
				break
			end
		end

		return humanMode, humanLane, humanDeviating
	end

	-- Mid-game unified Team Objective (active from 12:00 / Turbo 8:00 onward):
	-- Gives all 5 team members ONE coherent objective so bots never split-push multiple lanes!
	-- Mid-game unified Team Objective (active from 12:00 / Turbo 8:00 onward):
	-- Splits clearly into TWO postures so team goals stay sticky & cohesive:
	--   * "offensive" (ahead): press advantage (push tower / HG / Roshan / Tormentor) as 5 — ZERO bots split off to jungle!
	--   * "defensive" (behind): defend towers, 3-2 gank squad (Pos 3/4/5 hunt lane/enemy jungle while carries farm),
	--     or 4-1 / 5-0 counter-push onto an unguarded opposite lane.
	function S.GetTeamObjective()
		S.UpdateTracker()
		local now = DotaTime()
		if State.teamObjectiveCache ~= nil and (now - State.lastTeamObjEval) < 0.45 then
			return State.teamObjectiveCache
		end
		State.lastTeamObjEval = now

		local midGameStart = common.IsTurbo() and (8 * 60) or (12 * 60)
		if now < midGameStart then
			State.teamObjectiveCache = {
				active = false,
				posture = "neutral",
				type = "none",
				lane = nil,
				targetTier = 0,
				loc = nil,
				allowDeviator = true,
				humanMode = "laning",
				humanLane = nil,
				humanDeviating = false,
			}
			return State.teamObjectiveCache
		end

		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		local totalLead = State.totalAllyNW - State.totalEnemyNW
		local teamPower = S.EvaluateTeamCombatPower()
		local hgEval = S.EvaluateHighGroundPush()
		local deadEnemies = 5 - hgEval.aliveEnemies
		local isOffensive = (totalLead >= 2500) or (teamPower.ratio >= 1.04) or hgEval.allowed or (deadEnemies >= 2 and hgEval.aliveAllies >= 4)
		local posture = isOffensive and "offensive" or "defensive"
		local obj = nil

		-- 1. Base Defense (0 deviators unless manageable-deficit 3-man HG defense is active!)
		if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
		or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2200) >= 1) then
			local ancientDirectThreat = (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 1650) >= 1)
			obj = {
				active = true,
				posture = "defensive",
				type = "defend",
				lane = LANE_MID,
				targetTier = ancientDirectThreat and 4 or 3,
				loc = ourAnc and ourAnc:GetLocation() or J.GetTeamFountain(),
				allowDeviator = (not ancientDirectThreat) and S.IsHighGround3ManActive(),
			}
		-- 2. Tormentor commitment (0 deviators)
		elseif S.GetTormentorLockLevel() ~= "none" then
			local tLoc = State.tormentorLastLiveLoc or J.GetTormentorLocation(myTeam)
			obj = {
				active = true,
				posture = posture,
				type = "tormentor",
				lane = nil,
				targetTier = 0,
				loc = tLoc,
				allowDeviator = false,
			}
		-- 3. Roshan commitment (0 deviators)
		elseif S.IsRoshanCommitted() then
			obj = {
				active = true,
				posture = posture,
				type = "roshan",
				lane = nil,
				targetTier = 0,
				loc = J.GetCurrentRoshanLocation(),
				allowDeviator = false,
			}
		-- 4. Committed Push Campaign:
		--    * HG (T3+) or enemy-dead outer push windows: ALL bots unite (allowDeviator = false)
		--    * Outer-tower (T1/T2) campaign when all 5 enemies are alive OR defensive counter-push:
		--      allow 1 far-away Pos 1 carry to finish nearby wave/camp instead of walking 5000u empty-handed!
		elseif State.pushCampaign ~= nil and State.pushCampaign.active then
			local camp = State.pushCampaign
			State.stickyFocusLane = camp.lane
			State.stickyFocusUntil = math.max(State.stickyFocusUntil or -100, now + 20.0)
			-- On decisive pickoffs (>=2 enemies dead) or HG siege, ALL 5 unite; on 0-1 dead outer push,
			-- allow a far-away Pos 1 carry (>3000u) to finish core farm while 4 allies take the outer tower!
			local allowOuterDeviator = (camp.targetTier <= 2) and (hgEval.aliveEnemies >= 4) and (hgEval.aliveAllies >= 4)
			obj = {
				active = true,
				posture = camp.isCounterPush and "defensive" or posture,
				type = "push",
				lane = camp.lane,
				targetTier = camp.targetTier,
				loc = common.GetLaneObjectiveLocation(camp.lane, camp.targetTier),
				allowDeviator = allowOuterDeviator,
				isDefaultFocus = false,
			}
		-- 5. Active Gank / Space-Push Squad (defensive 3-2 tempo plan or opportunistic hunt)
		elseif State.gankPlan ~= nil and State.gankPlan.targetLoc ~= nil then
			obj = {
				active = true,
				posture = posture,
				type = "gank",
				lane = State.gankPlan.lane,
				targetTier = 0,
				loc = State.gankPlan.targetLoc,
				allowDeviator = true,
			}
		-- 6. Default Mid-Game Unified Focus Lane (STICKY 35s lock so team goal never jitters between lanes!)
		else
			local hModePre, hLanePre = InferHumanIntent(nil, now)
			local focusLane = nil
			local focusTier = 0
			local botSiegeLane, botSiegeTier = nil, 0
			if hModePre == "push" and hLanePre ~= nil then
				-- 4+1 split-push guard: if >=3 allied bots are already sieging an undefended outer tower on another lane
				-- while enemies are drawn to the human's lane, keep bots finishing that free outer tower!
				local hObj = common.GetLaneObjectiveLocation(hLanePre, S.GetLaneTier(hLanePre))
				local enemiesOnHuman = (hObj ~= nil) and #J.GetLastSeenEnemiesNearLoc(hObj, 3200) or 0
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					if ln ~= hLanePre and not S.IsLaneRazed(ln) then
						local lt = S.GetLaneTier(ln)
						local oLoc = (lt <= 2) and common.GetLaneObjectiveLocation(ln, lt) or nil
						if oLoc ~= nil and #J.GetAlliesNearLoc(oLoc, 2800) >= 3 and #J.GetLastSeenEnemiesNearLoc(oLoc, 2600) <= 1 and enemiesOnHuman >= 2 then
							botSiegeLane, botSiegeTier = ln, lt
							break
						end
					end
				end
			end
			if S.AreAllLanesRazed() then
				focusLane = LANE_MID
				focusTier = 4
			elseif botSiegeLane ~= nil then
				focusLane = botSiegeLane
				focusTier = botSiegeTier
			elseif hModePre == "push" and hLanePre ~= nil and not S.IsLaneRazed(hLanePre) then
				focusLane = hLanePre
				focusTier = S.GetLaneTier(hLanePre)
			elseif State.stickyFocusLane ~= nil and now < (State.stickyFocusUntil or -100) and not S.IsLaneRazed(State.stickyFocusLane) then
				focusLane = State.stickyFocusLane
				focusTier = S.GetLaneTier(focusLane)
			else
				local bestScore = -999999
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					if not S.IsLaneRazed(ln) then
						local t = S.GetLaneTier(ln)
						local lf = GetLaneFrontLocation(myTeam, ln, 0)
						local alliesNear = lf and #J.GetAlliesNearLoc(lf, 2400) or 0
						local frontAmt = GetLaneFrontAmount(myTeam, ln, false) or 0
						local score = (5 - t) * 100 + alliesNear * 35 + frontAmt * 40
						if score > bestScore then
							bestScore = score
							focusLane = ln
							focusTier = t
						end
					end
				end
				if focusLane ~= nil then
					State.stickyFocusLane = focusLane
					State.stickyFocusUntil = now + 35.0
				end
			end
			if focusLane ~= nil then
				obj = {
					active = true,
					posture = posture,
					type = "push",
					lane = focusLane,
					targetTier = focusTier,
					loc = common.GetLaneObjectiveLocation(focusLane, focusTier),
					allowDeviator = true,
					isDefaultFocus = true,
				}
			else
				obj = { active = false, posture = posture, type = "none", lane = nil, targetTier = 0, loc = nil, allowDeviator = true, isDefaultFocus = true }
			end
		end

		local hMode, hLane, hDev = InferHumanIntent(obj, now)
		obj.humanMode = hMode
		obj.humanLane = hLane
		obj.humanDeviating = hDev
		State.teamObjectiveCache = obj
		return obj
	end

	-- Enforces the mid-game "at most 1 player across the entire 5-man team may deviate from Team Objective" rule:
	--   * Offensive posture (ahead), Base Defense, Tormentor, Roshan, HG Push: 0 bots may deviate!
	--   * Defensive posture (behind): if an alive human player is already deviating (farming/splitting),
	--     human uses the 1 slot -> 0 bots may deviate; otherwise at most 1 sticky Pos 1 carry may farm safely.
	function S.CanBotDeviateFromTeamObjective(bot)
		if bot == nil or bot:IsNull() then return false end
		local obj = S.GetTeamObjective()
		if obj == nil or not obj.active or obj.isDefaultFocus then
			return true
		end
		local pid = bot:GetPlayerID()
		local selfAlly = State.allies[pid]
		-- Aegis carrier ALWAYS joins the active push window (never splits off to farm while holding Aegis!)
		if obj.type == "push" and selfAlly ~= nil and selfAlly.hasAegis then
			return false
		end
		-- Dynamic Push Squad allocation: bots selected into `pushSquad` unite; unselected extra cores farm freely!
		if obj.type == "push" and State.pushCampaign ~= nil and State.pushCampaign.active and State.pushCampaign.pushSquad ~= nil then
			return not State.pushCampaign.pushSquad[pid]
		end
		if not obj.allowDeviator then
			return false
		end
		-- Manageable-deficit 3-man HG defense: unassigned split-farming carries stay out on safe map!
		if obj.type == "defend" and S.IsHighGround3ManActive() then
			return not S.IsAssignedDefender(bot)
		end

		-- Behind-game split-farm doctrine: when behind and NOT in an active committed team push campaign,
		-- allow BOTH Pos 1 & Pos 2 cores (not assigned to defend/gank) to split-farm separate safe quadrants!
		local behindState = S.GetBehindState()
		local inActivePushCamp = (State.pushCampaign ~= nil and State.pushCampaign.active)
		if behindState.isBehind and not inActivePushCamp and obj.type ~= "defend" then
			local ally = State.allies[pid]
			local myPos = (ally ~= nil and ally.pos) or J.GetPosition(bot)
			if myPos <= 2 and not S.IsAssignedDefender(bot) and not S.IsInGankSquad(bot) then
				return true
			end
		end

		if obj.humanDeviating then
			-- Human player already takes the team's single allowed deviator slot -> ALL 4 bots must stay united!
			State.designatedDeviatorPid = nil
			return false
		end

		local now = DotaTime()
		-- Keep sticky single designated deviator for 12s while alive & still eligible
		if State.designatedDeviatorPid ~= nil and now < State.designatedDeviatorUntil then
			local cur = State.allies[State.designatedDeviatorPid]
			if cur ~= nil and cur.alive and not cur.isHuman then
				return pid == State.designatedDeviatorPid
			end
		end

		-- Pick at most ONE bot (Pos 1 carry needing farm far from objective) to hold the single deviator slot
		local chosenPid = nil
		local behind = S.IsBehindMidGame()
		for aPid, ally in pairs(State.allies) do
			if ally.alive and not ally.isHuman and ally.pos == 1 then
				local farFromObj = (obj.loc == nil or ally.loc == nil) or (J.GetDistance(ally.loc, obj.loc) > 3000)
				if (ally.nw < 18000 or behind) and farFromObj then
					chosenPid = aPid
					break
				end
			end
		end

		State.designatedDeviatorPid = chosenPid
		State.designatedDeviatorUntil = now + 12.0
		return chosenPid ~= nil and pid == chosenPid
	end

	-- Returns true if `bot` should unite with the active team push campaign.
	-- Enforces the mid-game max-1-deviator budget (including inferred human deviation!).
	function S.ShouldJoinPushCampaign(bot)
		local camp = State.pushCampaign
		if camp == nil or not camp.active or bot == nil or bot:IsNull() then
			return false
		end
		return not S.CanBotDeviateFromTeamObjective(bot)
	end
end

return M
