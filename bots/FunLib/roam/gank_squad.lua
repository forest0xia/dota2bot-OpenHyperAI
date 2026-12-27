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

function M.ThinkStrategyGankSquad(bot, state)
	local order = state.activeGankOrder
	if order == nil or not order.active or order.targetLoc == nil then return end

	-- Engage visible enemy hero if combat power favors us or they are low
	local localFight = Strategy.EvaluateLocalFight(bot, 1400)
	local nearbyEnemies = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)
	if nearbyEnemies ~= nil and #nearbyEnemies > 0 then
		if (order.kind == "space_push" or (order.isBehind and #nearbyEnemies >= 3)) and localFight.ratio < 0.78 then
			-- Enemy team rotated/baited -> disengage cleanly without feeding!
			local safeBack = J.VectorTowards(bot:GetLocation(), J.GetTeamFountain(), 900)
			bot:Action_MoveToLocation(safeBack)
			return
		end
		local bestEnemy = nil
		local bestDist = 99999
		for _, e in ipairs(nearbyEnemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e) then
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
		if bestEnemy ~= nil and (localFight.ratio >= 0.82 or J.GetHP(bestEnemy) < 0.35) then
			bot:SetTarget(bestEnemy)
			bot:Action_AttackUnit(bestEnemy, true)
			return
		end
	end

	-- Pos 3/4/5 three-man Smoke of Deceit staging & coordinated pop out of enemy vision!
	if order.wantSmoke and not order.isSmoked and order.smokeRallyLoc ~= nil then
		local smokeItem, smokeInMain = nil, false
		if order.smokeCarrierPid == bot:GetPlayerID() then
			smokeItem, smokeInMain = TryMoveSmokeToMain(bot)
		end
		local neededGroup = math.min(order.squadCount or 2, 3)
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

	-- Stage just outside vision until at least one squadmate closes in
	local dist = GetUnitToLocationDistance(bot, order.targetLoc)
	if order.shouldWaitForSquad and dist < 1100 then
		local holdLoc = J.VectorTowards(order.targetLoc, J.GetTeamFountain(), 1050)
		bot:Action_MoveToLocation(holdLoc)
		return
	end

	-- Fast en-route neutral camp clear for cores rotating across map (<=480u & clearSec <= 3.8s)
	if dist > 2200 and not order.shouldWaitForSquad and J.IsCore(bot) and #(state.nInRangeEnemy or {}) == 0 and J.GetHP(bot) >= 0.65 then
		local fastNeutral = Strategy.FindFastOpportunisticNeutralTarget(bot, 480, 3.8)
		if fastNeutral ~= nil then
			bot:Action_AttackUnit(fastNeutral, true)
			return
		end
	end

	if dist > 450 then
		bot:Action_AttackMove(order.targetLoc)
	else
		bot:Action_AttackMove(order.targetLoc + RandomVector(350))
	end
end

return M
