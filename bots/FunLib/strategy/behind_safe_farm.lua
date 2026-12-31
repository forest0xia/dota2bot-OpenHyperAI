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

	-- Base-Lockdown Survivor Discipline:
	-- When >=3 teammates are dead (<=2 allies alive) AND >=3 alive enemies patrol right outside our base
	-- (<=4400u from our Ancient), a survivor inside High Ground (<=2700u from Ancient) MUST NOT walk outside
	-- High Ground (>2550u from Ancient) into a 1v5/2v5 ambush!
	function S.IsBaseLockdownBlocked(bot, loc)
		if loc == nil then return false end
		S.UpdateTracker()
		local ourAnc = GetAncient(GetTeam())
		if ourAnc == nil then return false end
		local ourAncLoc = ourAnc:GetLocation()
		if J.GetDistance(loc, ourAncLoc) <= 2550 then return false end
		local aliveAllies = 0
		for _, al in pairs(State.allies) do
			if al.alive then aliveAllies = aliveAllies + 1 end
		end
		if aliveAllies > 2 then return false end
		if bot ~= nil and not bot:IsNull() and GetUnitToLocationDistance(bot, ourAncLoc) > 2700 then
			return false
		end
		local enemiesNearBase = 0
		for _, en in pairs(State.enemies) do
			if en.alive and en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0)
			and (en.lastSeenAgo or 999) <= 12.0 and J.GetDistance(en.lastLoc, ourAncLoc) <= 4400 then
				enemiesNearBase = enemiesNearBase + 1
			end
		end
		return enemiesNearBase >= 3
	end

	-- Scores a candidate farm spot (lane front or neutral camp) for behind-game split-farming:
	-- Higher = safer, further from enemy cores/groups, and better separated from our other farming cores!
	function S.GetSafeFarmScore(bot, loc, isLane)
		if bot == nil or loc == nil then return -999999, false end
		if S.IsBaseLockdownBlocked(bot, loc) then return -999999, false end
		S.UpdateTracker()
		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		local enAnc = GetAncient(GetOpposingTeam())
		local botPid = bot:GetPlayerID()
		local myPos = J.GetPosition(bot)
		local score = 0
		local isSafe = true

		-- 1. Avoid recently seen enemy cores & enemy clusters; reward opposite-quadrant farm so enemy whiffs!
		-- Cap aggregate away-bonus across all enemies (<=2400) so 5 enemies on our side never add +12,000 to deep enemy corners!
		local ctrlInfo = S.GetLocationControlInfo and S.GetLocationControlInfo(loc) or nil
		local shadow = S.GetThreatLaneShadowState and S.GetThreatLaneShadowState(bot) or nil
		local dEnForShadow = (enAnc ~= nil) and J.GetDistance(loc, enAnc:GetLocation()) or 9999
		local isShadowSpot = (shadow ~= nil and shadow.active and ctrlInfo ~= nil and ctrlInfo.isEnemySide and dEnForShadow >= 2800
			and (ctrlInfo.quadrant == shadow.enemyQuad or (shadow.canCutWave and shadow.waveCutLoc ~= nil and J.GetDistance(loc, shadow.waveCutLoc) <= 1250))
			and (shadow.defenderLoc == nil or J.GetDistance(loc, shadow.defenderLoc) >= 1550))
		local zones = S.GetEnemyCoreAndClusterZones(18.0)
		local totalAwayBonus = 0
		for _, z in ipairs(zones) do
			local d = J.GetDistance(loc, z.loc)
			local nearCutoff = (isShadowSpot and not z.isCluster) and 1550 or 1900
			if (z.isCore or z.isCluster) and d < nearCutoff then
				score = score - 5200 - (nearCutoff - d)
				if z.age <= 12.0 then
					isSafe = false
				end
			elseif d < z.radius and not (isShadowSpot and not z.isCluster and d >= 1550) then
				local mult = z.isCluster and 1.35 or (z.isCore and 1.15 or 0.65)
				score = score - (z.radius - d) * mult
			else
				local weight = (z.isCore or z.isCluster) and 0.25 or 0.12
				totalAwayBonus = totalAwayBonus + math.min(450, (d - z.radius) * weight)
			end
		end
		score = score + math.min(1200, totalAwayBonus)

		-- 2. Split-farm spread: keep Pos 1 and Pos 2 in DIFFERENT quadrants & never let a non-farming Pos 3 evict Pos 1!
		for pid, ally in pairs(State.allies) do
			local allyIsFarmingP3 = (ally.pos == 3) and (ally.unit ~= nil and not ally.unit:IsNull() and (J.IsFarming(ally.unit) or ally.unit.farmLocation ~= nil))
			if pid ~= botPid and ally.alive and (ally.pos <= 2 or allyIsFarmingP3) then
				local allyFarmLoc = (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit.farmLocation) or ally.loc
				if allyFarmLoc ~= nil then
					local dAlly = J.GetDistance(loc, allyFarmLoc)
					local allyQuad = (S.GetLocationControlInfo ~= nil) and S.GetLocationControlInfo(allyFarmLoc).quadrant or nil
					local sameCoreQuad = (myPos <= 2 and ally.pos <= 2 and ctrlInfo ~= nil and allyQuad ~= nil and allyQuad == ctrlInfo.quadrant)
					if dAlly < 2400 then
						score = score - 2600 - (2400 - dAlly) * 0.5
						if ally.pos == 1 and myPos >= 2 then
							score = score - 1400
						end
					elseif sameCoreQuad then
						-- Even if >2400u apart inside the same half-map quadrant, yield cleanly to Pos 1
						-- (-4200 beats GetCoreHalfSidePreference's +/-1600 swing + distance tie-breaker!)
						if ally.pos < myPos then
							score = score - 4200
						elseif dAlly < 3400 then
							score = score - 1600
						end
					end
				end
			end
		end

		-- 3. Strict SSOT Half-Court Solo Discipline (Invariant I-14) + Pos 1/2 Left/Right Split (Invariant I-15):
		if S.CanSoloCrossHalfCourt and not S.CanSoloCrossHalfCourt(bot, loc) then
			score = score - 6000
			isSafe = false
		elseif ourAnc ~= nil and enAnc ~= nil then
			local dOur = J.GetDistance(loc, ourAnc:GetLocation())
			local inEnemyHalf = (ctrlInfo ~= nil) and (ctrlInfo.isEnemySide == true) or (J.GetDistance(loc, enAnc:GetLocation()) < dOur)
			local missingAlive, deadEnemies = 0, 0
			for _, enemy in pairs(State.enemies) do
				if not enemy.alive then
					deadEnemies = deadEnemies + 1
				elseif enemy.lastSeenAgo > 8.0 then
					missingAlive = missingAlive + 1
				end
			end
			if inEnemyHalf then
				local capturedEnemyQuad = (ctrlInfo ~= nil and (ctrlInfo.control or 0) >= 0.70)
				if isShadowSpot then
					score = score + ((isLane and shadow.canCutWave) and 1700 or 1500)
				elseif deadEnemies < 3 and not capturedEnemyQuad then
					score = score - 4800
					isSafe = false
				elseif missingAlive >= 2 then
					score = score - 2600
				end
			elseif dOur >= 1800 and dOur <= 7400 then
				score = score + 850
			end
		end

		-- Home tower-protected quadrant Control-Zone safety bonus + Pos 1/2 Left-of-Mid vs Right-of-Mid partition
		if ctrlInfo ~= nil and not ctrlInfo.isEnemySide and (ctrlInfo.control or 0) >= 0.40 then
			score = score + 700
		end
		if S.GetCoreHalfSidePreference then
			score = score + S.GetCoreHalfSidePreference(bot, loc)
		end

		-- 4. Strong distance efficiency penalty: chain adjacent safe camps inside our half (~1500-2500u/30s)
		--    instead of running 8000-10000u cross-map marathons every time an enemy briefly flashes!
		local distBot = GetUnitToLocationDistance(bot, loc)
		score = score - distBot * (isLane and 0.52 or 0.90)
		return score, isSafe
	end

	-- Behind-game neutral camp selector: maximizes distance from enemy cores/clusters and splits Pos 1 vs Pos 2
	function S.PickBestSafeNeutralCamp(bot, availableCampList)
		if bot == nil or availableCampList == nil or #availableCampList == 0 then return nil end
		local botLvl = bot:GetLevel()
		local botPos = J.GetPosition(bot)
		local canFastAncient = (botPos <= 2) and ((botLvl >= 12) or (botLvl >= 10 and (J.HasItem(bot, 'item_mask_of_madness')
			or J.HasItem(bot, 'item_lifesteal') or J.HasItem(bot, 'item_bfury') or J.HasItem(bot, 'item_maelstrom')
			or J.HasItem(bot, 'item_mjollnir') or J.HasItem(bot, 'item_manta') or J.HasItem(bot, 'item_radiance'))))
		local bestCamp = nil
		local bestScore = -999999
		for _, camp in ipairs(availableCampList) do
			if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
				local loc = camp.cattr.location
				local isAncient = (camp.type == "ancient") or (camp.cattr.type == "ancient") or (J.Site ~= nil and J.Site.IsAncientCamp ~= nil and J.Site.IsAncientCamp(camp))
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
						if isSafe and isAncient and canFastAncient then
							local cInfo = S.GetLocationControlInfo and S.GetLocationControlInfo(loc) or nil
							if cInfo == nil or not cInfo.isEnemySide then sc = sc + 950 end
						end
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
