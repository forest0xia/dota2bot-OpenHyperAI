local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')

local M = {}

function M.SetupTwinGates()
	local TwinGates = J.Utils.GameStates.twinGates
	if #TwinGates == 0 then
		for _, unit in pairs(GetUnitList(UNIT_LIST_ALL))
		do
			local name = unit:GetUnitName()
			if name == 'npc_dota_unit_twin_gate'
			then
				table.insert(TwinGates, unit)
				print("Twin gate: " .. name .. ". " .. tostring(unit:GetLocation()))
			end
			if #TwinGates >= 2 then
				break
			end
		end
	end
end

function M.IsInHealthyState(bot, state)
	return state.botName ~= 'npc_dota_hero_huskar' and J.GetHP(bot) > 0.7 and J.GetMP(bot) > 0.6
end

function M.HasSufficientMana(bot, state, nMana)
	return bot:GetMana() > nMana and state.botName ~= 'npc_dota_hero_huskar'
end

function M.GetGateNearLane(laneLoc)
	local TwinGates = J.Utils.GameStates.twinGates
	local minDis = 99999
	local tGate
	for _, gate in pairs(TwinGates)
	do
		local distanceToGate = GetUnitToLocationDistance(gate, laneLoc)
		if distanceToGate < minDis then
			tGate = gate
			minDis = distanceToGate
		end
	end
	return tGate
end

function M.CheckLaneToGank(bot, state, botPosition)
	-- Don't gank if enemies are already near us (we're in a fight)
	if #J.GetEnemiesNearLoc(bot:GetLocation(), 800) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

	-- If we committed to a gank, REVALIDATE before continuing
	-- (enemy may have left the lane since we decided)
	if DotaTime() - state.lastGankDecisionTime <= state.gankDecisionHoldTime and state.laneToGank ~= nil then
		local nEnemiesStillThere = J.GetEnemyCountInLane(state.laneToGank)
		if nEnemiesStillThere == 0 then
			-- Enemy left — cancel the gank, go back to what we were doing
			state.laneToGank = nil
			state.lastGankDecisionTime = 0
			return BOT_MODE_DESIRE_NONE
		end
		return BOT_ACTION_DESIRE_VERYHIGH
	end

	-- Cores should NOT gank during laning — they lose too much farm/XP;
	-- and NEVER leave a lane empty (guarantee >=1 hero holding every lane during laning!)
	local nPos = J.GetPosition(bot)
	if J.IsInLaningPhase() then
		if nPos == 1 or nPos == 2 then
			return BOT_MODE_DESIRE_NONE
		end
		if Strategy.IsOnlyAllyHoldingLane(bot, bot:GetAssignedLane()) then
			return BOT_MODE_DESIRE_NONE
		end
	end

	local botLvlTooLow = (nPos == 1 and botLevel < 10) or
		(nPos == 2 and botLevel < 8) or
		(nPos == 3 and botLevel < 6) or
		(nPos == 4 and botLevel < 4) or
		(nPos == 5 and botLevel < 3)

	if (DotaTime() - state.lastGankDecisionTime < state.gankGapTime and state.lastGankDecisionTime ~= 0)
		or botLvlTooLow then
		return BOT_MODE_DESIRE_NONE
	end

	if not M.HasSufficientMana(bot, state, 300) then
		return BOT_MODE_DESIRE_NONE
	end

	-- Evaluate each lane for gank viability
	local bestLane = nil
	local bestDesire = 0

	for _, lane in pairs(state.laneAndT1s) do
		local enemyCountInLane = J.GetEnemyCountInLane(lane[1])
		if enemyCountInLane > 0 then
			local tTower = GetTower(GetTeam(), lane[2])
			if tTower ~= nil then
				local laneFront = GetLaneFrontLocation(GetTeam(), lane[1], 0)
				local laneFrontToT1Dist = GetUnitToLocationDistance(tTower, laneFront)
				local nInRangeAlly = J.GetAlliesNearLoc(laneFront, 1200)
				local botDistToLane = GetUnitToLocationDistance(bot, laneFront)

				-- Skip this lane if it's too far (> 4000 units — would take too long)
				-- or if this is our own assigned lane (don't "gank" our own lane)
				if not (botDistToLane > 4000 and not J.HasItem(bot, 'item_tpscroll'))
				and lane[1] ~= bot:GetAssignedLane() then
					-- Better gank conditions: enemy is pushed forward (closer to our tower)
					-- AND we have at least 1 ally there to help
					local bEnemyOverextended = laneFrontToT1Dist < 2500
					local bAllyPresent = #nInRangeAlly >= 1

					if bEnemyOverextended and bAllyPresent then
						local desire = RemapValClamped(botDistToLane, 4000, 600, BOT_ACTION_DESIRE_MODERATE, BOT_ACTION_DESIRE_HIGH)
						-- Bonus desire if enemy is outnumbered
						if enemyCountInLane <= #nInRangeAlly then
							desire = desire + 0.1
						end
						if desire > bestDesire then
							bestDesire = desire
							bestLane = lane[1]
						end
					end
				end
			end
		end
	end

	if bestLane then
		state.laneToGank = bestLane
		state.lastGankDecisionTime = DotaTime()
		return Clamp(bestDesire, 0, BOT_ACTION_DESIRE_VERYHIGH)
	end

	return BOT_MODE_DESIRE_NONE
end

function M.ActualGankDesire(bot, state)
	M.SetupTwinGates()

	if J.IsInLaningPhase()
	and not bot:WasRecentlyDamagedByAnyHero(2)
	and (state.botTarget == nil or #state.nInRangeEnemy <= 0 or state.nInRangeEnemy[1] ~= state.botTarget) then
		local botLvl = bot:GetLevel()
		if (J.GetPosition(bot) == 2 and botLvl >= 6 and J.GetHP(bot) > 0.7 and J.GetMP(bot) > 0.5) -- mid player roaming
		or (J.GetPosition(bot) > 3 and botLvl > 3 and J.GetHP(bot) > 0.6 and J.GetMP(bot) > 0.5) -- supports roaming
		then
			return M.CheckLaneToGank(bot, state, J.GetPosition(bot))
		end
	end
	return BOT_MODE_DESIRE_NONE
end

function M.ThinkActualGankingInLanes(bot, state)
	if state.laneToGank ~= nil then
		-- Abort gank if the target lane no longer has enemies (they left)
		local nEnemiesInGankLane = J.GetEnemyCountInLane(state.laneToGank)
		if nEnemiesInGankLane == 0 then
			state.laneToGank = nil
			return
		end

		local targetLoc = GetLaneFrontLocation(GetTeam(), state.laneToGank, -300)
		local distanceToGankLoc = GetUnitToLocationDistance(bot, targetLoc)
		if distanceToGankLoc > 5000 then
			if J.GetPosition(bot) > 3
			and state.targetGate ~= nil
			and state.enableGateUsage
			then
				print('Trying to use gate '..state.botName)
				local distanceToGate = GetUnitToUnitDistance(bot, state.targetGate)
				if state.gateWarp == nil then
					state.gateWarp = bot:GetAbilityByName("twin_gate_portal_warp")
				end
				if state.gateWarp == nil then
					-- Interact ability not present on hero; fall back to normal travel
				elseif distanceToGate > 350 then
					bot:Action_MoveToLocation(state.targetGate:GetLocation())
					return
				elseif state.gateWarp:IsFullyCastable()
				then
					bot:Action_UseAbilityOnEntity(state.gateWarp, state.targetGate)
					return
				end
			end
		end

		if distanceToGankLoc > bot:GetAttackRange() + 300 and bot:WasRecentlyDamagedByAnyHero(1.5) then
			bot:Action_MoveToLocation(targetLoc)
			return
		end
		if distanceToGankLoc < 600 and DotaTime() - state.arriveGankLocTime > state.gankTimeAfterArrival * 1.1 then
			state.arriveGankLocTime = DotaTime()
		end
		if DotaTime() - state.arriveGankLocTime > state.gankTimeAfterArrival then
			state.laneToGank = nil
		end
	end
end

local function TryMoveSmokeToMain(unit)
	if unit == nil or unit:IsNull() then return nil, false end
	local smokeItem, smokeSlot = nil, -1
	for i = 0, 8 do
		local it = unit:GetItemInSlot(i)
		if it ~= nil and not it:IsNull() and it:GetName() == 'item_smoke_of_deceit' then
			smokeItem = it
			smokeSlot = i
			break
		end
	end
	if smokeItem == nil then return nil, false end
	if smokeSlot >= 0 and smokeSlot <= 5 then
		return smokeItem, true
	end
	-- Swap smoke out of backpack into an empty or least-expensive non-critical main slot
	local targetMain = nil
	for ms = 0, 5 do
		if unit:GetItemInSlot(ms) == nil then
			targetMain = ms
			break
		end
	end
	if targetMain == nil then
		local minCost = 999999
		for ms = 0, 5 do
			local it = unit:GetItemInSlot(ms)
			if it ~= nil then
				local n = it:GetName()
				if n ~= 'item_aegis' and n ~= 'item_rapier' and n ~= 'item_gem'
				and not string.find(n, 'boots') and n ~= 'item_power_treads' and n ~= 'item_guardian_greaves' then
					local c = GetItemCost(n) or 99999
					if c < minCost then
						minCost = c
						targetMain = ms
					end
				end
			end
		end
	end
	if targetMain ~= nil then
		if unit:ActionImmediate_SwapItems(smokeSlot, targetMain) then
			local now = DotaTime()
			unit._smokeProtectedUntil = now + 15
			if unit:DistanceFromFountain() > 0 and unit:DistanceFromSecretShop() > 0 then
				unit._smokeSwapReadyAt = now + 6.25
			end
		end
	end
	return smokeItem, false
end

local ENEMY_TOWER_SLOTS = {
	TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1,
	TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2,
	TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3,
}

local function IsLocUnderAliveEnemyTower(bot, loc, margin)
	if loc == nil then return false, nil end
	local r = margin or 880
	local enTeam = GetOpposingTeam()
	for i = 1, #ENEMY_TOWER_SLOTS do
		local tw = GetTower(enTeam, ENEMY_TOWER_SLOTS[i])
		if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance(loc, tw:GetLocation()) <= r then
			if not Strategy.CanTankTowerDamage(bot, tw) and not Strategy.HasSafeTowerCreepCushion(bot, tw) then
				return true, tw
			end
		end
	end
	return false, nil
end

-- Detour cleanly around any alive enemy tower along the march segment so gank squads never walk under T1/T2!
local function ComputeTowerSafeMoveLoc(bot, dest)
	if dest == nil then return nil end
	local bLoc = bot:GetLocation()
	local ftn = J.GetTeamFountain()
	local enTeam = GetOpposingTeam()
	local dx, dy = dest.x - bLoc.x, dest.y - bLoc.y
	local segLen = math.sqrt(dx * dx + dy * dy)
	if segLen < 120 then return dest end
	for i = 1, #ENEMY_TOWER_SLOTS do
		local tw = GetTower(enTeam, ENEMY_TOWER_SLOTS[i])
		if tw ~= nil and not tw:IsNull() and tw:IsAlive()
		and not Strategy.CanTankTowerDamage(bot, tw) and not Strategy.HasSafeTowerCreepCushion(bot, tw) then
			local tLoc = tw:GetLocation()
			if J.GetDistance(dest, tLoc) <= 920 then
				return J.VectorAway(dest, tLoc, 1020)
			end
			-- Closest point on segment [bLoc -> dest] to tower tLoc
			local proj = ((tLoc.x - bLoc.x) * dx + (tLoc.y - bLoc.y) * dy) / (segLen * segLen)
			if proj > 0.05 and proj < 0.95 then
				local cx, cy = bLoc.x + proj * dx, bLoc.y + proj * dy
				local cd = J.GetDistance(Vector(cx, cy, tLoc.z), tLoc)
				if cd <= 930 then
					-- Step around perpendicular toward our fountain side of the tower
					local nx, ny = -dy / segLen, dx / segLen
					local candA = Vector(tLoc.x + nx * 1120, tLoc.y + ny * 1120, tLoc.z)
					local candB = Vector(tLoc.x - nx * 1120, tLoc.y - ny * 1120, tLoc.z)
					local pickA = (ftn == nil) or (J.GetDistance(candA, ftn) <= J.GetDistance(candB, ftn))
					local wp = pickA and candA or candB
					if not IsLocationPassable(wp) then wp = pickA and candB or candA end
					if IsLocationPassable(wp) then return wp end
				end
			end
		end
	end
	return dest
end

function M.ThinkStrategyGankSquad(bot, state)
	local order = state.activeGankOrder
	if order == nil or not order.active or order.targetLoc == nil then return end
	local now = DotaTime()

	-- Immediate tower-aggro peel during ganks/invades (fixes 18:00 dying under alive enemy T1/T2!)
	for _, tw in ipairs(bot:GetNearbyTowers(920, true) or {}) do
		if J.IsValidBuilding(tw) and tw:GetAttackTarget() == bot and not Strategy.CanTankTowerDamage(bot, tw) then
			bot:Action_MoveToLocation(J.VectorAway(bot:GetLocation(), tw:GetLocation(), 1020))
			return
		end
	end

	-- Engage visible enemy hero if squad is synchronized (or clear solo advantage / free kill);
	-- expanded 1500u sight acquisition so Blink initiators lock J.SetCombatTarget the very frame target appears!
	local localFight = Strategy.EvaluateLocalFight(bot, 1500)
	local nearbyEnemies = bot:GetNearbyHeroes(1500, true, BOT_MODE_NONE)
	if nearbyEnemies ~= nil and #nearbyEnemies > 0 then
		if (order.kind == "space_push"
			or (#nearbyEnemies >= 2 and localFight.ratio < 0.85)
			or (order.isBehind and #nearbyEnemies > localFight.allyCount and localFight.ratio < 0.90)) then
			-- Enemy team rotated/baited with superior force -> disengage cleanly without feeding!
			local safeBack = J.VectorTowards(bot:GetLocation(), J.GetTeamFountain(), 950)
			bot:Action_MoveToLocation(safeBack)
			return
		end
		local bestEnemy = nil
		local bestDist = 99999
		for _, e in ipairs(nearbyEnemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e)
			and not Strategy.IsPastEnemyBarracksLine(e:GetLocation()) then
				local underTw = IsLocUnderAliveEnemyTower(bot, e:GetLocation(), 860)
				if not underTw or J.GetHP(e) < 0.20 then
					if order.targetPid ~= nil and e:GetPlayerID() == order.targetPid then
						bestEnemy = e
						break
					end
					local d = GetUnitToUnitDistance(bot, e)
					if d < bestDist then
						bestDist = d
						bestEnemy = e
					end
				end
			end
		end
		if bestEnemy ~= nil then
			local bFreeKill = J.GetHP(bestEnemy) < 0.35
			-- Remember recently spotted gank target for 4.2s so Drow Gust / brief fog NEVER makes us farm neutrals!
			bot._gankChasePid = bestEnemy:GetPlayerID()
			bot._gankChaseLoc = bestEnemy:GetLocation()
			bot._gankChaseUntil = now + 4.2
			if order.shouldWaitForSquad and not bFreeKill and localFight.ratio < 1.15 then
				local stageLoc = J.VectorTowards(bestEnemy:GetLocation(), J.GetTeamFountain(), 1150)
				bot:Action_MoveToLocation(ComputeTowerSafeMoveLoc(bot, stageLoc))
				return
			end
			if localFight.ratio >= 0.72 or bFreeKill or (#nearbyEnemies == 1 and localFight.allyCount >= 2) then
				J.SetCombatTarget(bot, bestEnemy, 4.5)
				bot:Action_AttackUnit(bestEnemy, true)
				return
			end
			-- NEVER fall through into camp farming while an enemy hero is right in front of us!
			bot:Action_MoveToLocation(J.VectorTowards(bot:GetLocation(), J.GetTeamFountain(), 850))
			return
		end
	elseif bot._gankChasePid ~= nil and now <= (bot._gankChaseUntil or -1) and IsHeroAlive(bot._gankChasePid) then
		-- Short 4s fog-chase continuation (fixes 16:00 Drow Gust -> ducking into trees -> bots farming camp in place!)
		local info = GetHeroLastSeenInfo(bot._gankChasePid)
		local dInfo = info and info[1] or nil
		local chaseLoc = (dInfo ~= nil and dInfo.location ~= nil and dInfo.time_since_seen <= 3.8) and dInfo.location or bot._gankChaseLoc
		if chaseLoc ~= nil and GetUnitToLocationDistance(bot, chaseLoc) <= 1350
		and not Strategy.IsPastEnemyBarracksLine(chaseLoc) and not IsLocUnderAliveEnemyTower(bot, chaseLoc, 860) then
			if GetUnitToLocationDistance(bot, chaseLoc) > 140 then
				bot:Action_MoveToLocation(ComputeTowerSafeMoveLoc(bot, chaseLoc))
				return
			end
		end
		bot._gankChasePid = nil
	end

	-- Pos 3/4/5 three-man Smoke of Deceit staging & coordinated pop out of enemy vision (>=14m, >=3 gathered)!
	if order.wantSmoke and not order.isSmoked and order.smokeRallyLoc ~= nil then
		local smokeItem, smokeInMain = nil, false
		if order.smokeCarrierPid == bot:GetPlayerID() then
			smokeItem, smokeInMain = TryMoveSmokeToMain(bot)
		end
		local neededGroup = math.max(3, math.min(order.squadCount or 3, 3))
		local groupedEnough = (order.squadNearCarrier or 0) >= neededGroup
		if groupedEnough and smokeItem ~= nil and smokeInMain and DotaTime() >= (bot._smokeSwapReadyAt or 0) then
			local nearEn = bot:GetNearbyHeroes(1150, true, BOT_MODE_NONE) or {}
			local nearTw = bot:GetNearbyTowers(1150, true) or {}
			local safeToPop = (#nearEn == 0 and #nearTw == 0)
			if safeToPop then
				for _, allyHero in pairs(J.GetAllyList(bot, 1150) or {}) do
					if J.IsValidHero(allyHero) then
						local aEn = J.GetNearbyHeroes(allyHero, 1100, true, BOT_MODE_NONE) or {}
						local aTw = allyHero:GetNearbyTowers(1100, true) or {}
						if #aEn >= 1 or #aTw >= 1 then
							safeToPop = false
							break
						end
					end
				end
			end
			if safeToPop and smokeItem:IsFullyCastable() then
				bot:Action_UseAbility(smokeItem)
				return
			end
		end
		-- Rally squadmates together at smokeRallyLoc (and hold briefly while carrier swaps smoke out of backpack & pops!)
		if GetUnitToLocationDistance(bot, order.smokeRallyLoc) > 260 then
			bot:Action_MoveToLocation(order.smokeRallyLoc + RandomVector(90))
			return
		elseif not groupedEnough or (smokeItem ~= nil and DotaTime() < (bot._smokeSwapReadyAt or 0)) or order.smokeCarrierPid ~= bot:GetPlayerID() then
			bot:Action_MoveToLocation(order.smokeRallyLoc + RandomVector(60))
			return
		end
	end

	-- Pos 3/4/5 opposite-lane space-making pressure push: shove lane creeps & chip outer tower behind creeps!
	if order.kind == "space_push" then
		local enemyLaneCreeps = bot:GetNearbyLaneCreeps(1200, true)
		if enemyLaneCreeps ~= nil and #enemyLaneCreeps > 0 and J.IsValid(enemyLaneCreeps[1]) and J.CanBeAttacked(enemyLaneCreeps[1]) then
			bot:Action_AttackUnit(enemyLaneCreeps[1], true)
			return
		end
		local enemyTowers = bot:GetNearbyTowers(1100, true)
		if enemyTowers ~= nil and #enemyTowers > 0 and J.IsValidBuilding(enemyTowers[1]) and J.CanBeAttacked(enemyTowers[1]) then
			if (enemyTowers[1]:GetAttackTarget() ~= bot and Strategy.HasAlliedMeleeCreepTankingTower(bot, enemyTowers[1]))
			or Strategy.CanTankTowerDamage(bot, enemyTowers[1]) then
				bot:Action_AttackUnit(enemyTowers[1], false)
				return
			else
				local behind = J.VectorTowards(enemyTowers[1]:GetLocation(), J.GetTeamFountain(), 950)
				bot:Action_MoveToLocation(behind)
				return
			end
		end
		local dist = GetUnitToLocationDistance(bot, order.targetLoc)
		if order.shouldWaitForSquad and dist < 1200 then
			local holdLoc = J.VectorTowards(order.targetLoc, J.GetTeamFountain(), 950)
			bot:Action_MoveToLocation(holdLoc)
			return
		end
		local pushPt = J.VectorTowards(order.targetLoc, J.GetTeamFountain(), 220)
		bot:Action_AttackMove(pushPt)
		return
	end

	-- Stage on OUR safe side of the river until the squad actually gathers (NEVER send 1-2 heroes solo into enemy deathball!)
	-- While waiting at rallyLoc (when unsmoked), farm any nearby neutral camp or safe lane wave instead of standing idle with 0 LH!
	local dist = GetUnitToLocationDistance(bot, order.targetLoc)
	if order.shouldWaitForSquad then
		if (order.kind == "invade_jungle" or order.kind == "hunt_hero" or order.kind == "counter_gank") and order.rallyLoc ~= nil then
			if not order.isSmoked and Strategy.TryFarmDuringStagingWait ~= nil
			and Strategy.TryFarmDuringStagingWait(bot, order.rallyLoc, 1350, 10.5, true) then
				return
			end
			if GetUnitToLocationDistance(bot, order.rallyLoc) > 300 then
				bot:Action_MoveToLocation(order.rallyLoc + RandomVector(90))
			else
				bot:Action_MoveToLocation(order.rallyLoc + RandomVector(120))
			end
			return
		elseif dist < 1100 then
			local holdLoc = J.VectorTowards(order.targetLoc, J.GetTeamFountain(), 1050)
			bot:Action_MoveToLocation(holdLoc)
			return
		end
	end

	-- Persistent Enemy-Jungle Farm-Invasion (`invade_jungle`):
	-- When no enemy hero is spotted here, Pos 3/4/5 DO NOT disband! Pos 3 clears enemy neutral camps
	-- continuously (taking gold/XP & starving enemy carries), Pos 4/5 bodyguard + chip high-HP neutrals
	-- (>180 HP so Pos 3 gets last hits!) + plant offensive wards, then rotate camp-to-camp across enemy jungle!
	if order.kind == "invade_jungle" then
		local myPos = J.GetPosition(bot)
		local planStamp = order.createdAt or 0
		if bot._invadePlanStamp ~= planStamp then
			bot._invadePlanStamp = planStamp
			bot._invadeWpIdx = 1
		end
		local nearNeutrals = {}
		if not order.isSmoked then
			for _, nc in ipairs(bot:GetNearbyNeutralCreeps(950) or {}) do
				if J.IsValid(nc) and nc:IsAlive() and J.CanBeAttacked(nc)
				and not J.IsRoshan(nc) and not J.IsTormentor(nc)
				and (bot:GetLevel() >= 10 or not nc:IsAncientCreep()) then
					nearNeutrals[#nearNeutrals + 1] = nc
				end
			end
		end
		if #nearNeutrals > 0 then
			if myPos <= 3 then
				local farmT = J.Site.FindFarmNeutralTarget(nearNeutrals) or nearNeutrals[1]
				if J.IsValid(farmT) then
					bot:SetTarget(farmT)
					bot:Action_AttackUnit(farmT, false)
					return
				end
			else
				-- Pos 4/5: help damage high-HP neutrals while yielding last hits to nearby Pos 3!
				local pos3Near = false
				for _, a in ipairs(J.GetAlliesNearLoc(bot:GetLocation(), 1100) or {}) do
					if a ~= bot and J.IsValidHero(a) and J.GetPosition(a) == 3 then pos3Near = true break end
				end
				local bestChip, maxHp = nil, 0
				for _, nc in ipairs(nearNeutrals) do
					local hp = nc:GetHealth() or 0
					if (not pos3Near or hp > 180) and hp > maxHp then
						maxHp, bestChip = hp, nc
					end
				end
				if J.IsValid(bestChip) then
					bot:Action_AttackUnit(bestChip, false)
					return
				end
				bot:Action_MoveToLocation(ComputeTowerSafeMoveLoc(bot, order.targetLoc + RandomVector(180)))
				return
			end
		end
		if not order.isSmoked then
			local invLaneCreeps = bot:GetNearbyLaneCreeps(700, true) or {}
			if #invLaneCreeps > 0 and J.IsValid(invLaneCreeps[1]) and J.CanBeAttacked(invLaneCreeps[1])
			and not IsLocUnderAliveEnemyTower(bot, invLaneCreeps[1]:GetLocation(), 900) then
				bot:Action_AttackUnit(invLaneCreeps[1], true)
				return
			end
		end
		-- C-08 Safe Geometric Highground Waypoints: step cleanly through ordered highground waypoints before deep sweep!
		if not order.isSmoked and order.routeWaypoints ~= nil and #order.routeWaypoints >= 2 then
			local wpIdx = bot._invadeWpIdx or 1
			if wpIdx <= #order.routeWaypoints then
				local wp = order.routeWaypoints[wpIdx]
				if wp ~= nil and GetUnitToLocationDistance(bot, wp) <= 520 then
					bot._invadeWpIdx = wpIdx + 1
				elseif wp ~= nil and dist > 750 then
					bot:Action_MoveToLocation(ComputeTowerSafeMoveLoc(bot, wp))
					return
				end
			end
		elseif not order.isSmoked and order.flankWaypoint ~= nil then
			local dFlank = GetUnitToLocationDistance(bot, order.flankWaypoint)
			if dFlank <= 550 then
				bot._passedFlankAt = now
			elseif now > (bot._passedFlankAt or -100) + 18.0 and dist > 750
			and dFlank < dist + 950 then
				bot:Action_MoveToLocation(ComputeTowerSafeMoveLoc(bot, order.flankWaypoint))
				return
			end
		end
		if dist <= 520 and IsLocationVisible(order.targetLoc) then
			-- Enemy camp cleared -> immediately step to the NEXT uncleared enemy jungle camp!
			local nextCamp = Strategy.AdvanceInvadeJungleCamp(bot)
			if nextCamp ~= nil then
				bot:Action_MoveToLocation(ComputeTowerSafeMoveLoc(bot, nextCamp))
				return
			end
		end
		-- Travel cleanly via tower-safe path (MoveToLocation to avoid agroing random lane creeps and revealing!)
		local moveDest = ComputeTowerSafeMoveLoc(bot, order.targetLoc)
		if order.isSmoked or dist > 900 then
			bot:Action_MoveToLocation(moveDest)
		else
			bot:Action_AttackMove(moveDest)
		end
		return
	end

	-- Fast en-route neutral camp clear for cores rotating across map (<=480u & clearSec <= 3.8s)
	if dist > 2200 and not order.shouldWaitForSquad and not order.isSmoked and J.IsCore(bot) and #(state.nInRangeEnemy or {}) == 0 and J.GetHP(bot) >= 0.65 then
		local fastNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 480, 3.8)
		if fastNeutral ~= nil then
			bot:Action_AttackUnit(fastNeutral, true)
			return
		end
	end

	local safeDest = ComputeTowerSafeMoveLoc(bot, order.targetLoc)
	if order.isSmoked then
		bot:Action_MoveToLocation(safeDest)
	elseif dist > 450 then
		bot:Action_MoveToLocation(safeDest)
	else
		bot:Action_AttackMove(safeDest + RandomVector(260))
	end
end

return M
