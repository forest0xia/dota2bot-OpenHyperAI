-- ============================================================================
-- strategy/behind_safe_farm.lua
-- Behind-game detection, enemy core/cluster threat zones, and safe farming.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
	-- Unified behind-game assessment (does NOT prematurely turn off when J.IsLateGame() triggers!)
	function S.GetBehindState()
		S.UpdateTracker()
		local now = DotaTime()
		local turbo = common.IsTurbo()
		local startT = turbo and (5.5 * 60) or (10 * 60)
		if now < startT then
			return { isBehind = false, manageableDeficit = false, nwDeficit = 0, powerRatio = 1.0 }
		end
		if State.pushCampaign ~= nil and State.pushCampaign.active and not State.pushCampaign.isCounterPush then
			return { isBehind = false, manageableDeficit = false, nwDeficit = 0, powerRatio = 1.0 }
		end
		local teamPower = S.EvaluateTeamCombatPower()
		local nwDeficit = math.max(0, (State.totalEnemyNW or 0) - (State.totalAllyNW or 0))
		local minDeficit = turbo and 3500 or 3000
		local isBehind = (teamPower.ratio < 0.92) or (nwDeficit >= minDeficit)
		local maxManageable = turbo and 15000 or 14000
		local manageableDeficit = isBehind and (teamPower.ratio >= 0.64) and (nwDeficit <= maxManageable)
		return {
			isBehind = isBehind,
			manageableDeficit = manageableDeficit,
			nwDeficit = nwDeficit,
			powerRatio = teamPower.ratio,
		}
	end

	function S.IsTeamBehind()
		return S.GetBehindState().isBehind
	end

	-- True when behind post-laning (not under direct Ancient siege):
	-- Pos 1/2 carries split-farm safe lanes/jungle avoiding enemy cores,
	-- while Pos 3/4/5 ward defensively, hold 3-man HG when manageable, or 3-man smoke gank split enemies!
	function S.IsBehindMidGame()
		local behind = S.GetBehindState()
		if not behind.isBehind then
			return false
		end
		local myTeam = GetTeam()
		local ourAncient = GetAncient(myTeam)
		if ourAncient ~= nil and J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 1650) >= 1 then
			return false
		end
		if J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1 and not S.IsHighGround3ManActive() then
			return false
		end
		return true
	end

	-- Identify recently seen enemy cores & multi-hero clusters so behind carries dodge them and make rotations whiff!
	function S.GetEnemyCoreAndClusterZones(maxAge)
		S.UpdateTracker()
		local ageLimit = maxAge or 18.0
		local aliveEnemies = {}
		local sumNW = 0
		for pid, enemy in pairs(State.enemies) do
			if enemy.alive then
				aliveEnemies[#aliveEnemies + 1] = enemy
				sumNW = sumNW + (enemy.nw or 0)
			end
		end
		table.sort(aliveEnemies, function(a, b) return (a.nw or 0) > (b.nw or 0) end)
		local topCorePids = {}
		for i = 1, math.min(2, #aliveEnemies) do
			topCorePids[aliveEnemies[i].pid] = true
		end
		local avgNW = (#aliveEnemies > 0) and (sumNW / #aliveEnemies) or 0

		local zones = {}
		for _, enemy in ipairs(aliveEnemies) do
			if enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= ageLimit then
				local othersNear = 0
				for _, other in ipairs(aliveEnemies) do
					if other.pid ~= enemy.pid and other.lastLoc ~= nil and (other.lastLoc.x ~= 0 or other.lastLoc.y ~= 0) and other.lastSeenAgo <= ageLimit then
						if J.GetDistance(enemy.lastLoc, other.lastLoc) <= 2200 then
							othersNear = othersNear + 1
						end
					end
				end
				local isCore = (topCorePids[enemy.pid] == true) or (avgNW > 0 and enemy.nw >= avgNW * 1.15)
				local isCluster = (othersNear >= 1)
				zones[#zones + 1] = {
					pid = enemy.pid,
					loc = enemy.lastLoc,
					isCore = isCore,
					isCluster = isCluster,
					clusterSize = othersNear + 1,
					nw = enemy.nw,
					age = enemy.lastSeenAgo,
					radius = isCluster and 2800 or (isCore and 2400 or 1800),
				}
			end
		end
		return zones
	end

	function S.IsLocationThreatenedByEnemyCoreOrGroup(bot, loc, customRadius)
		if loc == nil then return false end
		local zones = S.GetEnemyCoreAndClusterZones(14.0)
		local safeEnemies = 0
		for _, enemy in pairs(State.enemies) do
			if not enemy.alive then
				safeEnemies = safeEnemies + 1
			elseif enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 8.0 then
				if J.GetDistance(enemy.lastLoc, loc) >= 4500 then
					safeEnemies = safeEnemies + 1
				end
			end
		end
		if safeEnemies >= 4 then
			return false
		end
		for _, z in ipairs(zones) do
			if z.isCore or z.isCluster then
				local r = customRadius or (z.isCluster and 2200 or 1850)
				if J.GetDistance(loc, z.loc) <= r then
					return true
				end
			end
		end
		return false
	end

	-- Scores a candidate farm spot (lane front or neutral camp) for behind-game split-farming:
	-- Higher = safer, further from enemy cores/groups, and better separated from our other farming cores!
	function S.GetSafeFarmScore(bot, loc, isLane)
		if bot == nil or loc == nil then return -999999, false end
		S.UpdateTracker()
		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		local enAnc = GetAncient(GetOpposingTeam())
		local botPid = bot:GetPlayerID()
		local myPos = J.GetPosition(bot)
		local score = 0
		local isSafe = true

		-- 1. Avoid recently seen enemy cores & enemy clusters; reward opposite-quadrant farm so enemy whiffs!
		local zones = S.GetEnemyCoreAndClusterZones(18.0)
		for _, z in ipairs(zones) do
			local d = J.GetDistance(loc, z.loc)
			if (z.isCore or z.isCluster) and d < 1900 then
				score = score - 5200 - (1900 - d)
				if z.age <= 12.0 then
					isSafe = false
				end
			elseif d < z.radius then
				local mult = z.isCluster and 1.35 or (z.isCore and 1.15 or 0.65)
				score = score - (z.radius - d) * mult
			else
				-- Opposite side of map from enemy carry/group = huge safety & makes enemy rotations whiff
				local weight = (z.isCore or z.isCluster) and 0.48 or 0.20
				score = score + math.min(2400, (d - z.radius) * weight)
			end
		end

		-- 2. Split-farm spread: keep Pos 1 and Pos 2 in DIFFERENT safe quadrants!
		for pid, ally in pairs(State.allies) do
			if pid ~= botPid and ally.alive and ally.pos <= 3 then
				local allyFarmLoc = (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit.farmLocation) or ally.loc
				if allyFarmLoc ~= nil then
					local dAlly = J.GetDistance(loc, allyFarmLoc)
					if dAlly < 2400 then
						score = score - 2600 - (2400 - dAlly) * 0.5
						if ally.pos == 1 and myPos >= 2 then
							score = score - 1400
						end
					end
				end
			end
		end

		-- 3. Fog safety: penalize enemy-half farming when enemies are missing in fog; reward allied-half safety
		if ourAnc ~= nil and enAnc ~= nil then
			local dOur = J.GetDistance(loc, ourAnc:GetLocation())
			local dEn = J.GetDistance(loc, enAnc:GetLocation())
			local inEnemyHalf = dEn < dOur
			local missingAlive = 0
			for _, enemy in pairs(State.enemies) do
				if enemy.alive and enemy.lastSeenAgo > 8.0 then
					missingAlive = missingAlive + 1
				end
			end
			if inEnemyHalf and missingAlive >= 2 then
				score = score - 2600
			elseif not inEnemyHalf and dOur >= 1800 and dOur <= 7400 then
				score = score + 850
			end
		end

		-- Home tower-protected quadrant Control-Zone safety bonus (+700)
		local ctrlInfo = S.GetLocationControlInfo and S.GetLocationControlInfo(loc) or nil
		if ctrlInfo ~= nil and not ctrlInfo.isEnemySide and (ctrlInfo.control or 0) >= 0.40 then
			score = score + 700
		end

		-- 4. Distance tie-breaker (prefer closer among equally safe opposite-quadrant options)
		local distBot = GetUnitToLocationDistance(bot, loc)
		score = score - distBot * (isLane and 0.28 or 0.35)
		return score, isSafe
	end

	-- Behind-game neutral camp selector: maximizes distance from enemy cores/clusters and splits Pos 1 vs Pos 2
	function S.PickBestSafeNeutralCamp(bot, availableCampList)
		if bot == nil or availableCampList == nil or #availableCampList == 0 then return nil end
		local botLvl = bot:GetLevel()
		local bestCamp = nil
		local bestScore = -999999
		for _, camp in ipairs(availableCampList) do
			if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
				local loc = camp.cattr.location
				local isAncient = (camp.type == "ancient") or (J.Site ~= nil and J.Site.IsAncientCamp ~= nil and J.Site.IsAncientCamp(camp))
				if botLvl >= 10 or not isAncient then
					-- Never steal a camp another ally is already actively farming right next to
					local occupied = false
					for _, ally in pairs(J.GetAlliesNearLoc(loc, 850) or {}) do
						if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() and J.IsFarming(ally) then
							occupied = true
							break
						end
					end
					if not occupied then
						local sc, isSafe = S.GetSafeFarmScore(bot, loc, false)
						if isSafe and sc > bestScore then
							bestScore = sc
							bestCamp = camp
						end
					end
				end
			end
		end
		return bestCamp
	end

	-- Defensive observer ward scoring bonus when behind:
	-- Prioritize own jungle entrances / triangle / river chokes watching enemy carry & group approach paths!
	function S.GetDefensiveWardBonus(bot, spotLoc)
		if bot == nil or spotLoc == nil then return 0 end
		S.UpdateTracker()
		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		local enAnc = GetAncient(GetOpposingTeam())
		if ourAnc == nil or enAnc == nil then return 0 end

		local dOur = J.GetDistance(spotLoc, ourAnc:GetLocation())
		local dEn = J.GetDistance(spotLoc, enAnc:GetLocation())
		local inEnemyHalf = dEn < dOur
		local bonus = 0

		if not inEnemyHalf and dOur >= 2000 and dOur <= 7400 then
			bonus = bonus + 2200
		elseif inEnemyHalf and dEn < 4200 and not J.IsRealInvisible(bot) then
			-- Avoid suicidal deep enemy-half warding while behind
			bonus = bonus - 2600
		elseif inEnemyHalf then
			bonus = bonus + 400
		end

		-- Extra priority if spot guards the approach toward our split-farming Pos 1/2 carries or spots enemy cores!
		local zones = S.GetEnemyCoreAndClusterZones(20.0)
		for _, ally in pairs(State.allies) do
			if ally.alive and ally.pos <= 2 then
				local carryLoc = (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit.farmLocation) or ally.loc
				if carryLoc ~= nil then
					local dCarry = J.GetDistance(spotLoc, carryLoc)
					if dCarry >= 1100 and dCarry <= 3600 then
						bonus = bonus + 900
						-- Even higher if spot sits between a recently-seen enemy core/cluster and our carry!
						for _, z in ipairs(zones) do
							if z.isCore or z.isCluster then
								local dEnemyCarry = J.GetDistance(z.loc, carryLoc)
								local dSpotEnemy = J.GetDistance(spotLoc, z.loc)
								if dSpotEnemy < dEnemyCarry and dCarry < dEnemyCarry then
									bonus = bonus + 850
									break
								end
							end
						end
						break
					end
				end
			end
		end

		return bonus
	end

	-- True while at least one Pos 1 or Pos 2 carry still needs farm (not yet 6-slotted)
	function S.HasActiveCarryFarmers()
		S.UpdateTracker()
		for _, ally in pairs(State.allies) do
			if ally.pos <= 2 and ally.nw < 24000 then
				if ally.alive or ally.reviveTime <= 18.0 then
					return true
				end
			end
		end
		return false
	end
end

return M
