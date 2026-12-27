-- ============================================================================
-- strategy/gank_squad.lua
-- Coordinated 2-3 hero gank and enemy jungle invasion squad planner.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 6. Coordinated 2-3 Hero Gank & Enemy Jungle Invasion Squad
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

	local function FindSmokeInAnySlot(unit)
		if unit == nil or unit:IsNull() then return nil, -1 end
		for i = 0, 8 do
			local it = unit:GetItemInSlot(i)
			if it ~= nil and not it:IsNull() and it:GetName() == 'item_smoke_of_deceit' then
				return it, i
			end
		end
		return nil, -1
	end

	local function ComputeSafeSmokeRallyLoc(squadList, targetLoc)
		local myTeam = GetTeam()
		local fountain = J.GetTeamFountain()
		local sx, sy, cnt = 0, 0, 0
		for _, pid in ipairs(squadList or {}) do
			local ally = State.allies[pid]
			if ally ~= nil and ally.alive and ally.loc ~= nil then
				sx = sx + ally.loc.x
				sy = sy + ally.loc.y
				cnt = cnt + 1
			end
		end
		local rally = (cnt > 0) and Vector(sx / cnt, sy / cnt, 128) or fountain
		-- Ensure smoke rally point is safely outside enemy hero & tower break range (>= 1450u)
		local unsafe = (targetLoc ~= nil and J.GetDistance(rally, targetLoc) < 1500)
		if not unsafe then
			for _, enemy in pairs(State.enemies) do
				if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 12.0 then
					if J.GetDistance(rally, enemy.lastLoc) < 1450 then
						unsafe = true
						break
					end
				end
			end
		end
		if not unsafe then
			local enTeam = GetOpposingTeam()
			for _, slot in ipairs({ TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1, TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
				local tw = GetTower(enTeam, slot)
				if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(rally, tw:GetLocation()) < 1450 then
					unsafe = true
					break
				end
			end
		end
		if unsafe and fountain ~= nil then
			rally = J.VectorTowards(rally, fountain, 750)
		end
		return rally
	end

	local function BuildGankSquad(planKind, targetLoc, targetPower, behindMid, strictPos345)
		local candidates = {}
		local pos345Count = 0
		for pid, ally in pairs(State.allies) do
			if ally.alive and not ally.isHuman and ally.loc ~= nil
			and ally.hp >= 0.55 and ally.mp >= 0.25
			and not S.IsAssignedDefender(ally.unit) then
				if ally.pos >= 3 then
					pos345Count = pos345Count + 1
				end
			end
		end

		for pid, ally in pairs(State.allies) do
			if ally.alive and not ally.isHuman and ally.loc ~= nil
			and ally.hp >= 0.55 and ally.mp >= 0.25
			and not S.IsAssignedDefender(ally.unit) then
				local dist = J.GetDistance(ally.loc, targetLoc)
				local maxDist = (planKind == "space_push") and 7200 or (behindMid and 7800 or 6200)
				local allowThisRole = true
				if planKind == "space_push" then
					allowThisRole = (ally.pos >= 3)
				elseif behindMid or strictPos345 then
					-- Behind-game 3-man Pos 3/4/5 smoke-gank squad: NEVER pull Pos 1 out of split-farm;
					-- keep Pos 2 farming too whenever Pos 3/4/5 can form the 3-man squad (or Pos 2 isn't right next to a free kill).
					if ally.pos == 1 then
						allowThisRole = false
					elseif ally.pos == 2 and (strictPos345 or pos345Count >= 3 or planKind ~= "hunt_hero" or dist > 1800) then
						allowThisRole = false
					end
				end
				if allowThisRole and dist <= maxDist then
					local roleBonus = ((behindMid or strictPos345) and ally.pos >= 3) and 2.10
						or ((ally.pos == 2 or ally.pos == 3 or ally.pos == 4) and 1.25 or 1.0)
					local pwr = S.ComputeHeroPower(ally.nw, ally.level, ally.hp)
					local score = (pwr * roleBonus) / (1 + dist / 2800)
					candidates[#candidates + 1] = { pid = pid, ally = ally, power = pwr, dist = dist, score = score }
				end
			end
		end

		if #candidates < 2 then
			return nil, nil, 0
		end

		table.sort(candidates, function(a, b) return a.score > b.score end)

		local squad = {}
		local squadList = {}
		local squadBasePower = 0
		for i = 1, math.min(3, #candidates) do
			local c = candidates[i]
			squad[c.pid] = true
			squadList[#squadList + 1] = c.pid
			squadBasePower = squadBasePower + c.power
			local effPower = common.ApplyNumbersMultiplier(squadBasePower, #squadList, 1)
			-- When behind or space-pushing, prefer gathering all 3 (Pos 3/4/5) for full 1.44x chain-CC power
			if not behindMid and not strictPos345 and planKind ~= "space_push" and #squadList >= 2 and effPower >= targetPower * 1.25 then
				break
			end
		end

		local finalSquadPower = common.ApplyNumbersMultiplier(squadBasePower, #squadList, 1)
		-- 3-man chain-CC smoke squad can reliably pick off a lone higher-NW split-pusher (0.72 gate vs 1.05 for 2-man)
		local requiredPowerRatio = (#squadList >= 3) and ((behindMid or strictPos345) and 0.72 or 0.80) or 1.05
		if #squadList < 2 or (planKind ~= "space_push" and finalSquadPower < targetPower * requiredPowerRatio) then
			return nil, nil, 0
		end
		return squad, squadList, finalSquadPower
	end

	local function RefreshGankPlan(bot)
		local now = DotaTime()
		if now - State.lastGankPlanEval < 1.5 then
			return State.gankPlan
		end
		State.lastGankPlanEval = now
		S.UpdateTracker()

		local turbo = common.IsTurbo()
		local minGankTime = turbo and (5.5 * 60) or (8 * 60)
		if now < minGankTime then
			State.gankPlan = nil
			return nil
		end

		-- Don't peel off from Tormentor, Roshan, active committed team push campaign, or base defense
		if S.GetTormentorLockLevel() ~= "none"
		or S.IsRoshanCommitted()
		or (State.pushCampaign ~= nil and State.pushCampaign.active) then
			State.gankPlan = nil
			return nil
		end

		local myTeam = GetTeam()
		local ourAncient = GetAncient(myTeam)
		local enemyAncient = GetAncient(GetOpposingTeam())
		if ourAncient == nil or enemyAncient == nil then
			State.gankPlan = nil
			return nil
		end
		if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
		or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2600) >= 1 then
			State.gankPlan = nil
			return nil
		end

		-- Keep existing gank plan sticky (prevents entering and immediately exiting!)
		local plan = State.gankPlan
		if plan ~= nil then
			local aliveSquadCount = 0
			for _, pid in ipairs(plan.squadList) do
				local ally = State.allies[pid]
				if ally ~= nil and ally.alive and ally.hp >= 0.35 then
					aliveSquadCount = aliveSquadCount + 1
				end
			end
			if now > plan.expiresAt or aliveSquadCount < 2 then
				plan = nil
			elseif plan.kind == "hunt_hero" then
				local target = State.enemies[plan.targetPid]
				if target == nil or not target.alive or target.lastLoc == nil or target.lastSeenAgo > 16.0 then
					plan = nil
				elseif CountOtherEnemiesNear(plan.targetPid, target.lastLoc, 1800) >= 2 then
					-- Target grouped up with 2+ allies -> abort gank (group counters gank!)
					plan = nil
				else
					plan.targetLoc = target.lastLoc
				end
			elseif plan.kind == "space_push" then
				if plan.lane == nil or S.IsLaneRazed(plan.lane) or S.GetLaneTier(plan.lane) >= 3 then
					plan = nil
				else
					local lf = GetLaneFrontLocation(myTeam, plan.lane, 0)
					local enemiesNearLane = 0
					for _, enemy in pairs(State.enemies) do
						if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
							if J.GetDistance(enemy.lastLoc, lf) <= 2500 then
								enemiesNearLane = enemiesNearLane + 1
							end
						end
					end
					if enemiesNearLane >= 2 then
						plan = nil
					else
						plan.targetLoc = lf
					end
				end
			elseif plan.kind == "invade_jungle" then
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

		local behindMid = S.IsTeamBehind()
		local teamPower = S.EvaluateTeamCombatPower()
		local chosen = nil

		-- Priority A: Visible / recently seen isolated hero or 4-1 split-pusher!
		-- When enemies split 4-1, prioritize assembling a Pos 3/4/5 3-man smoke gank squad to punish the lone hero!
		local bestTarget = nil
		local bestScore = -1
		local bestIs41Split = false
		for pid, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 10.0 then
				local distToEnemyBase = J.GetDistance(enemy.lastLoc, enemyAncient:GetLocation())
				if distToEnemyBase > 3200 then
					local nearbyEnemyAllies = CountOtherEnemiesNear(pid, enemy.lastLoc, 2200)
					if nearbyEnemyAllies <= 1 then
						local farVisibleEnemies = 0
						for oPid, other in pairs(State.enemies) do
							if oPid ~= pid and other.alive and other.lastLoc ~= nil and (other.lastLoc.x ~= 0 or other.lastLoc.y ~= 0) and other.lastSeenAgo <= 12.0 then
								if J.GetDistance(other.lastLoc, enemy.lastLoc) >= 3400 then
									farVisibleEnemies = farVisibleEnemies + 1
								end
							end
						end
						local is41Split = (nearbyEnemyAllies == 0) and (farVisibleEnemies >= 2)
						local splitMul = is41Split and 1.70 or (nearbyEnemyAllies == 0 and 1.35 or 0.85)
						local score = math.max(2500, enemy.nw) * splitMul
						if score > bestScore then
							bestScore = score
							bestTarget = enemy
							bestIs41Split = is41Split
						end
					end
				end
			end
		end
		if bestTarget ~= nil then
			local tPower = S.ComputeHeroPower(bestTarget.nw, bestTarget.level, math.max(0.5, bestTarget.hp))
			local strict345 = behindMid or bestIs41Split
			local sq, sqList, sqPow = BuildGankSquad("hunt_hero", bestTarget.lastLoc, tPower, behindMid, strict345)
			if sq ~= nil then
				chosen = {
					kind = "hunt_hero",
					lane = nil,
					targetPid = bestTarget.pid,
					targetLoc = bestTarget.lastLoc,
					targetPower = tPower,
					squad = sq,
					squadList = sqList,
					squadPower = sqPow,
					is41Split = bestIs41Split,
				}
			end
		end

		-- Priority B (Fall-through!): Pos 3/4/5 group-pressure an opposite empty outer lane (T1/T2)
		-- when 2+ enemies are dead or showing far away, forcing rotations to make space for Pos 1/2!
		if chosen == nil and (behindMid or teamPower.ratio < 0.98) then
			local visibleLocs = {}
			local deadEnemies = 0
			for _, enemy in pairs(State.enemies) do
				if not enemy.alive then
					deadEnemies = deadEnemies + 1
				elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
					visibleLocs[#visibleLocs + 1] = enemy.lastLoc
				end
			end
			if (#visibleLocs + deadEnemies) >= 2 then
				local bestLane = nil
				local bestLaneLoc = nil
				local bestMinEnemyDist = -1
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					local tier = S.GetLaneTier(ln)
					if tier <= 2 then
						local lf = GetLaneFrontLocation(myTeam, ln, 0)
						local minD = 99999
						local awayCount = deadEnemies
						for _, eloc in ipairs(visibleLocs) do
							local d = J.GetDistance(lf, eloc)
							if d < minD then minD = d end
							if d >= 3400 then awayCount = awayCount + 1 end
						end
						if awayCount >= 2 and minD >= 3200 and minD > bestMinEnemyDist then
							bestMinEnemyDist = minD
							bestLane = ln
							bestLaneLoc = lf
						end
					end
				end
				if bestLane ~= nil and bestLaneLoc ~= nil then
					local sq, sqList, sqPow = BuildGankSquad("space_push", bestLaneLoc, 1, behindMid)
					if sq ~= nil then
						chosen = {
							kind = "space_push",
							lane = bestLane,
							targetPid = nil,
							targetLoc = bestLaneLoc,
							targetPower = 1,
							squad = sq,
							squadList = sqList,
							squadPower = sqPow,
						}
					end
				end
			end
		end

		-- Priority C (Fall-through!): Enemy jungle invasion sweep (3-2 gank squad for behind team OR offensive sweep!)
		-- Behind teams explicitly use Pos 3/4/5 to hunt enemy farmers in enemy jungle while Pos 1/2 farm own jungle safely.
		if chosen == nil and (behindMid or teamPower.ratio >= 0.85) then
			local invadeStart = turbo and (8 * 60) or (11 * 60)
			local invadeCD = behindMid and 35.0 or 55.0
			local missingAlive = 0
			local maxMissingPower = 0
			for _, enemy in pairs(State.enemies) do
				if enemy.alive and enemy.lastSeenAgo >= 6.0 then
					missingAlive = missingAlive + 1
					local p = S.ComputeHeroPower(enemy.nw, enemy.level, 1.0)
					if p > maxMissingPower then maxMissingPower = p end
				end
			end
			if now >= invadeStart and missingAlive >= 1 and (now - State.lastJungleInvadeAt) >= invadeCD then
				local spots = (myTeam == TEAM_RADIANT) and common.DIRE_JUNGLE_SPOTS or common.RADIANT_JUNGLE_SPOTS
				local spot = spots[RandomInt(1, #spots)]
				local tPower = math.max(maxMissingPower, 7000)
				local sq, sqList, sqPow = BuildGankSquad("invade_jungle", spot, tPower, behindMid)
				if sq ~= nil and (not behindMid or #sqList >= 3) then
					State.lastJungleInvadeAt = now
					chosen = {
						kind = "invade_jungle",
						lane = nil,
						targetPid = nil,
						targetLoc = spot,
						targetPower = tPower,
						squad = sq,
						squadList = sqList,
						squadPower = sqPow,
					}
				end
			end
		end

		if chosen == nil then
			State.gankPlan = nil
			return nil
		end

		-- Detect Smoke of Deceit carrier inside the squad so 3-man Pos 3/4/5 squad rallies & pops smoke safely!
		local smokeCarrierPid = nil
		local alreadySmoked = false
		if chosen.kind ~= "space_push" then
			for _, mPid in ipairs(chosen.squadList or {}) do
				local mate = State.allies[mPid]
				if mate ~= nil and mate.unit ~= nil and not mate.unit:IsNull() then
					if mate.unit:HasModifier('modifier_smoke_of_deceit') then
						alreadySmoked = true
					end
					if smokeCarrierPid == nil then
						local smokeIt = FindSmokeInAnySlot(mate.unit)
						if smokeIt ~= nil then
							smokeCarrierPid = mPid
						end
					end
				end
			end
		end
		local wantSmoke = (smokeCarrierPid ~= nil) and (not alreadySmoked) and (behindMid or chosen.is41Split or #(chosen.squadList or {}) >= 3)
		local smokeRallyLoc = wantSmoke and ComputeSafeSmokeRallyLoc(chosen.squadList, chosen.targetLoc) or nil

		State.gankPlan = {
			kind = chosen.kind,
			lane = chosen.lane,
			targetPid = chosen.targetPid,
			targetLoc = chosen.targetLoc,
			targetPower = chosen.targetPower,
			squad = chosen.squad,
			squadList = chosen.squadList,
			squadPower = chosen.squadPower,
			is41Split = chosen.is41Split == true,
			wantSmoke = wantSmoke,
			smokeCarrierPid = smokeCarrierPid,
			smokeRallyLoc = smokeRallyLoc,
			smokePopped = alreadySmoked,
			smokeWaitUntil = wantSmoke and (now + 10.5) or -1,
			createdAt = now,
			expiresAt = now + (wantSmoke and 34.0 or (chosen.kind == "space_push" and 30.0 or (chosen.kind == "hunt_hero" and 24.0 or 20.0))),
		}

		if chosen.kind == "space_push" and chosen.lane ~= nil then
			local fmt = Localization.Get('say_space_push')
			if fmt then
				common.SendTeamChatOnce(bot, 'space_push_call', string.format(fmt, common.GetLaneDisplayName(chosen.lane)), 55)
			end
		elseif wantSmoke then
			local smokeMsg = Localization.Get('say_smoke_gank_squad') or Localization.Get('say_gank_squad')
			if smokeMsg then
				common.SendTeamChatOnce(bot, 'gank_squad_call', smokeMsg, 50)
			end
		else
			local gankMsg = Localization.Get('say_gank_squad')
			if gankMsg then
				common.SendTeamChatOnce(bot, 'gank_squad_call', gankMsg, 50)
			end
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
		if J.GetHP(bot) < 0.42 then
			return { active = false, desire = 0 }
		end

		local now = DotaTime()
		local isSmoked = bot:HasModifier('modifier_smoke_of_deceit')
		if isSmoked then
			plan.smokePopped = true
		else
			for _, matePid in ipairs(plan.squadList) do
				local mate = State.allies[matePid]
				if mate ~= nil and mate.unit ~= nil and not mate.unit:IsNull() and mate.unit:HasModifier('modifier_smoke_of_deceit') then
					plan.smokePopped = true
					break
				end
			end
		end

		local distToTarget = GetUnitToLocationDistance(bot, plan.targetLoc)
		local squadmatesNear = 0
		for _, matePid in ipairs(plan.squadList) do
			if matePid ~= pid then
				local mate = State.allies[matePid]
				if mate ~= nil and mate.alive and mate.loc ~= nil then
					if J.GetDistance(bot:GetLocation(), mate.loc) <= 1600 then
						squadmatesNear = squadmatesNear + 1
					end
				end
			end
		end

		local smokeActive = (plan.wantSmoke == true) and (not plan.smokePopped) and (now <= (plan.smokeWaitUntil or -1))
		local rallyCenter = plan.smokeRallyLoc
		if plan.smokeCarrierPid ~= nil then
			local carrier = State.allies[plan.smokeCarrierPid]
			if carrier ~= nil and carrier.alive and carrier.loc ~= nil then
				-- Re-anchor rally around smoke carrier if carrier is already outside enemy vision
				if J.GetDistance(carrier.loc, plan.targetLoc) >= 1450 then
					rallyCenter = carrier.loc
				end
			else
				smokeActive = false
			end
		end

		local squadNearCarrier = 0
		if rallyCenter ~= nil then
			for _, matePid in ipairs(plan.squadList) do
				local mate = State.allies[matePid]
				if mate ~= nil and mate.alive and mate.loc ~= nil and J.GetDistance(mate.loc, rallyCenter) <= 1050 then
					squadNearCarrier = squadNearCarrier + 1
				end
			end
		end

		local shouldWaitForSquad = (distToTarget < 1300) and (squadmatesNear == 0)
		local desire = (plan.kind == "hunt_hero") and (smokeActive and 0.82 or 0.78) or (plan.kind == "space_push" and 0.74 or 0.68)

		return {
			active = true,
			kind = plan.kind,
			lane = plan.lane,
			targetPid = plan.targetPid,
			targetLoc = plan.targetLoc,
			shouldWaitForSquad = shouldWaitForSquad,
			squadCount = #plan.squadList,
			wantSmoke = smokeActive,
			smokeCarrierPid = plan.smokeCarrierPid,
			smokeRallyLoc = rallyCenter,
			squadNearCarrier = squadNearCarrier,
			isSmoked = isSmoked,
			is41Split = plan.is41Split == true,
			isBehind = S.IsTeamBehind(),
			desire = desire,
		}
	end

	function S.IsInGankSquad(bot)
		if bot == nil or State.gankPlan == nil then return false end
		if DotaTime() > State.gankPlan.expiresAt then return false end
		return State.gankPlan.squad[bot:GetPlayerID()] == true
	end
end

return M
