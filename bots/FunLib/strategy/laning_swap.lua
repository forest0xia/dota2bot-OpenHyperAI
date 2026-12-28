-- ============================================================================
-- strategy/laning_swap.lua
-- Laning phase lane-hold, mid power-rune ownership, threat eval, and mid-lane swap.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 11. Laning Phase Lane-Hold, Mid Power-Rune Ownership & Wave-Push Checks
	-- ============================================================================

	-- Returns true during laning phase if `bot` is the ONLY alive ally holding `lane`
	-- (so leaving for ganks/runes/distant wards would leave the lane completely empty!).
	function S.IsOnlyAllyHoldingLane(bot, lane)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
		if DotaTime() < 0 or not J.IsInLaningPhase() then return false end

		local targetLane = lane or bot:GetAssignedLane()
		if targetLane ~= LANE_TOP and targetLane ~= LANE_MID and targetLane ~= LANE_BOT then
			return false
		end

		local laneFront = GetLaneFrontLocation(GetTeam(), targetLane, 0)
		local otherHolders = 0
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive()
			and not m:IsIllusion() and not J.IsMeepoClone(m)
			and not m:HasModifier('modifier_arc_warden_tempest_double') then
				local mHealthy = m:DistanceFromFountain() > 1500 and J.GetHP(m) >= 0.28
					and not (J.IsRetreating(m) and m:GetActiveModeDesire() > 0.75)
				if mHealthy then
					local distToFront = GetUnitToLocationDistance(m, laneFront)
					if (m:GetAssignedLane() == targetLane and distToFront <= 2300) or distToFront <= 1400 then
						otherHolders = otherHolders + 1
					end
				end
			end
		end

		return otherHolders == 0
	end

	-- Returns true when our Mid laner is struggling, dead, low HP, or outnumbered at river
	-- so sidelane supports are allowed to rotate and help contest Power/Water Runes.
	function S.DoesMidNeedRuneHelp()
		S.UpdateTracker()
		local midAlly = nil
		for _, ally in pairs(State.allies) do
			if ally.pos == 2 or (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit:GetAssignedLane() == LANE_MID) then
				midAlly = ally
				break
			end
		end

		if midAlly == nil or not midAlly.alive then
			return true
		end
		if (midAlly.hp or 1.0) < 0.42 then
			return true
		end
		if midAlly.unit ~= nil and not midAlly.unit:IsNull() and midAlly.unit:DistanceFromFountain() < 1600 then
			return true
		end

		local midFront = GetLaneFrontLocation(GetTeam(), LANE_MID, 0)
		-- Enemy rotated a support to contest Mid/river rune
		if #J.GetEnemiesNearLoc(midFront, 1800) >= 2 then
			return true
		end

		-- Find enemy midlaner (closest enemy to Mid lane front) and check if our Mid is losing badly
		local enemyMid = nil
		local bestDist = 2600
		for _, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastSeenAgo or 999) <= 25.0 then
				local d = J.GetDistance(enemy.lastLoc, midFront)
				if d < bestDist then
					bestDist = d
					enemyMid = enemy
				end
			end
		end
		if enemyMid ~= nil then
			if (enemyMid.level or 1) >= (midAlly.level or 1) + 2 then
				return true
			end
			if (enemyMid.nw or 0) >= (midAlly.nw or 0) + 1000 then
				return true
			end
		end

		return false
	end

	-- Returns true if our lane creep wave on `lane` has pushed up to the enemy T1 tower
	-- (within `maxDistFromEnemyT1`, default 1500u, or if enemy T1 has already fallen).
	function S.IsLanePushedToEnemyTower(lane, maxDistFromEnemyT1)
		if lane ~= LANE_TOP and lane ~= LANE_MID and lane ~= LANE_BOT then
			return false
		end
		local enemyTeam = GetOpposingTeam()
		local t1Slot = (lane == LANE_TOP and TOWER_TOP_1) or (lane == LANE_MID and TOWER_MID_1) or TOWER_BOT_1
		local enemyT1 = GetTower(enemyTeam, t1Slot)
		if enemyT1 == nil or enemyT1:IsNull() or not enemyT1:IsAlive() then
			return true
		end

		local enemyT1Loc = enemyT1:GetLocation()
		local thresh = maxDistFromEnemyT1 or 1500
		local ourFront = GetLaneFrontLocation(GetTeam(), lane, 0)
		if J.GetDistance(ourFront, enemyT1Loc) <= thresh then
			return true
		end
		if S.CountAlliedWaveCreepsNear(enemyT1Loc, thresh) >= 2 then
			return true
		end
		return false
	end

	-- ============================================================================
	-- 11. State-Aware Bilateral Laning Threat Evaluator
	-- ============================================================================
	-- Evaluates BOTH sides' live state (local numbers 1v2 vs 2v2, 3s incoming enemy burst +
	-- 2s creep aggro vs bot HP+regen, enemy HP & level lead, allied tower aura, and counter-kill
	-- advantage) to classify laning posture:
	--   "critical"  : Lethal burst / outnumbered focus / heavy creep chunk -> yield to RETREAT / step back!
	--   "cautious"  : Disadvantaged (outnumbered, -2 levels, lower HP, high burst ratio) -> safer offset, skip suicide CS!
	--   "confident" : Even or favorable -> stay forward near creep equilibrium and contest CS/denies cleanly!
	function S.EvaluateLaningThreat(bot)
		local safeDefault = {
			posture = "confident",
			lethalRatio = 0,
			outnumbered = false,
			enemyLvlLead = 0,
			enemyCount = 0,
			allyCount = 1,
			heroAttackers = 0,
			creepDmg2s = 0,
			dangerousEnemy = nil,
			inAllyTowerAura = false,
		}
		if bot == nil or bot:IsNull() or not bot:IsAlive() then
			return safeDefault
		end

		local botHealth = math.max(1, bot:GetHealth() or 1)
		local botMaxHp = math.max(1, bot:GetMaxHealth() or 1)
		local botHp = botHealth / botMaxHp
		local botRegen = (bot.GetHealthRegen and bot:GetHealthRegen()) or 0
		local botLevel = (bot.GetLevel and bot:GetLevel()) or 1
		local inAllyTowerAura = bot:HasModifier('modifier_tower_aura') or bot:HasModifier('modifier_tower_aura_bonus')

		local nearbyAllies = bot:GetNearbyHeroes(1100, false, BOT_MODE_NONE) or {}
		local nearbyEnemies = bot:GetNearbyHeroes(1150, true, BOT_MODE_NONE) or {}

		local allyHealthyCount = 0
		local sawSelf = false
		for _, a in pairs(nearbyAllies) do
			if J.IsValidHero(a) and not J.IsSuspiciousIllusion(a) then
				if a == bot then sawSelf = true end
				if J.GetHP(a) >= 0.32 or a == bot then
					allyHealthyCount = allyHealthyCount + 1
				end
			end
		end
		if not sawSelf then
			allyHealthyCount = allyHealthyCount + 1
		end

		local enemyCount = 0
		local enemyHealthyCount = 0
		local maxEnemyLevel = 0
		local sumEnemyHp = 0
		local heroAttackers = 0
		local enemyBurst3s = 0
		local closestEnemy = nil
		local closestEnemyDist = math.huge
		local dangerousEnemy = nil
		local dangerousDist = math.huge

		for _, e in pairs(nearbyEnemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) then
				enemyCount = enemyCount + 1
				local eHp = J.GetHP(e)
				local eLv = (e.GetLevel and e:GetLevel()) or 1
				local eDist = GetUnitToUnitDistance(bot, e)
				local eRange = (e.GetAttackRange and e:GetAttackRange()) or 150
				local targetingMe = (e.GetAttackTarget and e:GetAttackTarget() == bot)
				if targetingMe then heroAttackers = heroAttackers + 1 end
				if eHp >= 0.28 then enemyHealthyCount = enemyHealthyCount + 1 end
				if eLv > maxEnemyLevel then maxEnemyLevel = eLv end
				sumEnemyHp = sumEnemyHp + eHp
				if eDist < closestEnemyDist then
					closestEnemyDist = eDist
					closestEnemy = e
				end
				if eHp >= 0.38 and eDist < dangerousDist then
					dangerousDist = eDist
					dangerousEnemy = e
				end

				if targetingMe or eDist <= eRange + 360 or eDist <= 700 then
					local est3s = 0
					if e.GetEstimatedDamageToTarget then
						est3s = e:GetEstimatedDamageToTarget(true, bot, 3.0, DAMAGE_TYPE_ALL) or 0
					end
					if est3s <= 1 then
						local eDmg = (e.GetAttackDamage and e:GetAttackDamage()) or 55
						est3s = eDmg * 2.5 + 75 + eLv * 22
					end
					-- Ambient (non-attacking) enemies shouldn't trigger fake full-HP "critical" retreats in
					-- even 2v2 lanes just because GetEstimatedDamageToTarget sums every off-CD spell!
					local weight = 0.18
					if targetingMe then
						weight = 1.0
					elseif eDist <= eRange + 120 then
						weight = 0.55
					elseif eDist <= 750 then
						weight = 0.30
					end
					local contrib = est3s * weight
					if not targetingMe then
						local ambientCap = math.max(120, botHealth + botRegen * 2.5) * 0.42
						if contrib > ambientCap then contrib = ambientCap end
					end
					enemyBurst3s = enemyBurst3s + contrib
				end
			end
		end

		local creepDmg2s = 0
		local enemyCreeps = bot:GetNearbyLaneCreeps(800, true) or {}
		for _, c in pairs(enemyCreeps) do
			if J.IsValid(c) and c.GetAttackTarget and c:GetAttackTarget() == bot then
				local raw = ((c.GetAttackDamage and c:GetAttackDamage()) or 20) * ((c.GetAttackSpeed and c:GetAttackSpeed()) or 1.0) * 2.0
				local act = (bot.GetActualIncomingDamage and bot:GetActualIncomingDamage(raw, DAMAGE_TYPE_PHYSICAL)) or raw
				creepDmg2s = creepDmg2s + act
			end
		end

		local recentlyDamagedHero = bot:WasRecentlyDamagedByAnyHero(2.0)
		local recentlyDamagedCreep = bot:WasRecentlyDamagedByCreep(1.2)
		local outnumbered = (enemyHealthyCount > allyHealthyCount)
		local enemyLvlLead = (enemyCount > 0) and (maxEnemyLevel - botLevel) or 0
		local avgEnemyHp = (enemyCount > 0) and (sumEnemyHp / enemyCount) or 0
		local enemyMuchHealthier = (enemyCount > 0) and ((avgEnemyHp - botHp) >= 0.25)

		local allySupportFactor = 1.0
		if allyHealthyCount > enemyHealthyCount then
			allySupportFactor = 0.75
		elseif allyHealthyCount == enemyHealthyCount and allyHealthyCount >= 2 then
			allySupportFactor = 0.85
		elseif outnumbered then
			allySupportFactor = 1.15 + 0.15 * math.max(0, enemyHealthyCount - allyHealthyCount - 1)
		end
		local towerFactor = inAllyTowerAura and 0.72 or 1.0
		local effectiveHp = math.max(120, botHealth + botRegen * 2.5)
		local lethalRatio = ((enemyBurst3s + creepDmg2s) * allySupportFactor * towerFactor) / effectiveHp

		-- Check if we have a decisive 1v1 kill advantage against a critically low enemy
		local enemyLowKillable = false
		if not outnumbered and enemyCount == 1 and closestEnemy ~= nil and J.GetHP(closestEnemy) <= 0.30 and botHp >= 0.30 then
			local ourDmg3s = (bot.GetEstimatedDamageToTarget and bot:GetEstimatedDamageToTarget(false, closestEnemy, 3.0, DAMAGE_TYPE_ALL)) or 0
			if ourDmg3s >= (closestEnemy:GetHealth() or 9999) * 0.85 then
				enemyLowKillable = true
			end
		end

		-- Respect Bex & Bogg innate Madness stacks (modifier_bex_madness_tracker, berserk triggers at 100!):
		-- Once stacks reach >= 50 during laning, back off / hold safe distance so stacks decay instead of feeding!
		local madnessStacks = 0
		if bot:HasModifier('modifier_bex_madness_tracker') then
			local mIdx = bot:GetModifierByName('modifier_bex_madness_tracker')
			if mIdx ~= nil and mIdx >= 0 then
				madnessStacks = bot:GetModifierStackCount(mIdx) or 0
			end
		end
		local bexClose = false
		if madnessStacks >= 50 then
			for _, e in pairs(nearbyEnemies) do
				if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and e:GetUnitName() == 'npc_dota_hero_bex' then
					if GetUnitToUnitDistance(bot, e) <= 950 then
						bexClose = true
						if dangerousEnemy == nil then dangerousEnemy = e end
						break
					end
				end
			end
		end

		local posture = "confident"
		local madnessCritical = (madnessStacks >= 75)
			or (madnessStacks >= 55 and (enemyCount >= 1 or recentlyDamagedHero or botHp < 0.78))
			or (madnessStacks >= 50 and bexClose)
		if madnessStacks >= 50 then
			lethalRatio = math.max(lethalRatio, 0.56 + (madnessStacks - 50) * 0.012)
		end

		local isCritical =
			madnessCritical
			or (enemyCount >= 1 and lethalRatio >= 1.25 and (botHp < 0.48 or (outnumbered and botHp < 0.62) or heroAttackers >= 2))
			or (recentlyDamagedHero and enemyCount >= 1 and (
				(lethalRatio >= 0.92 and botHp < 0.52)
				or botHp < 0.30
				or (outnumbered and botHp < 0.46)
				or (enemyLvlLead >= 2 and botHp < 0.42)
				or (heroAttackers >= 2 and botHp < 0.50)
			))
			or (recentlyDamagedCreep and not inAllyTowerAura and (
				(creepDmg2s / effectiveHp) >= 0.34
				or (botHp < 0.32 and creepDmg2s > 0)
			))

		if isCritical then
			posture = (enemyLowKillable and not madnessCritical) and "cautious" or "critical"
		elseif madnessStacks >= 50 or (enemyCount >= 1 and (
			lethalRatio >= 0.68
			or outnumbered
			or enemyLvlLead >= 2
			or botHp < 0.48
			or (enemyCount > 0 and (avgEnemyHp - botHp) >= 0.32)
		)) then
			posture = "cautious"
		end

		return {
			posture = posture,
			lethalRatio = lethalRatio,
			outnumbered = outnumbered,
			enemyLvlLead = enemyLvlLead,
			enemyCount = enemyCount,
			allyCount = allyHealthyCount,
			heroAttackers = heroAttackers,
			creepDmg2s = creepDmg2s,
			dangerousEnemy = dangerousEnemy,
			inAllyTowerAura = inAllyTowerAura,
			madnessStacks = madnessStacks,
		}
	end

	-- ============================================================================
	-- 12. Mid-Collapse Dynamic Lane Swap (Bot-Only)
	-- ============================================================================
	-- When a bot Mid laner snowballs into collapse from repeated deaths and has even fallen
	-- behind our own sidelanes (level + net worth), swap lanes with a healthier bot sidelaner
	-- so the collapsed Mid can recover farm while a stronger hero holds Mid!
	-- NEVER forces a human player to swap lanes.
	local function GetReadableHeroName(unit)
		if unit == nil or unit:IsNull() then return "Hero" end
		if J.Chat and J.Chat.GetNormName then
			local ok, name = pcall(J.Chat.GetNormName, unit)
			if ok and name ~= nil and #name > 0 then
				return name
			end
		end
		local raw = unit:GetUnitName() or "Hero"
		return (string.gsub(raw, "^npc_dota_hero_", ""))
	end

	local function GetObservedDeaths(pid)
		local tracked = State.deathCount[pid] or 0
		local apiDeaths = (GetHeroDeaths and pid ~= nil and GetHeroDeaths(pid)) or 0
		return math.max(tracked, apiDeaths)
	end

	function S.EvaluateMidLaneSwap(chatBot, skipTrackerUpdate)
		if not skipTrackerUpdate then
			S.UpdateTracker()
		end
		if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then
			return false
		end
		local now = DotaTime()
		local turbo = common.IsTurbo()
		local minSwapTime = turbo and (2.5 * 60) or (4.5 * 60)
		local maxSwapTime = turbo and (6.0 * 60) or (11.5 * 60)
		if now < minSwapTime or now > maxSwapTime then
			return false
		end
		if (State.midSwapCount or 0) >= 2 or now < (State.midSwapCooldownUntil or -100) then
			return false
		end

		-- Find current Mid laner (respects existing lane overrides!)
		local midAlly = nil
		local pos2Fallback = nil
		for _, ally in pairs(State.allies) do
			if ally.unit ~= nil and not ally.unit:IsNull() then
				if ally.unit:GetAssignedLane() == LANE_MID then
					midAlly = ally
					break
				end
				if pos2Fallback == nil and ally.pos == 2 then
					pos2Fallback = ally
				end
			end
		end
		midAlly = midAlly or pos2Fallback
		-- Never force a human Mid laner to swap!
		if midAlly == nil or midAlly.isHuman or midAlly.unit == nil or midAlly.unit:IsNull() then
			return false
		end

		local midDeaths = GetObservedDeaths(midAlly.pid)
		local midFront = GetLaneFrontLocation(GetTeam(), LANE_MID, 0)
		local enemyMid = nil
		local bestEnemyDist = 2600
		for _, enemy in pairs(State.enemies) do
			if enemy.lastLoc ~= nil and (enemy.lastSeenAgo or 999) <= 30.0 then
				local d = J.GetDistance(enemy.lastLoc, midFront)
				if d < bestEnemyDist then
					bestEnemyDist = d
					enemyMid = enemy
				end
			end
		end

		local behindEnemyMid = (enemyMid ~= nil)
			and (((enemyMid.level or 1) >= (midAlly.level or 1) + 2)
				or ((enemyMid.nw or 0) >= (midAlly.nw or 0) + 1100))
		local midCollapsed = (midDeaths >= 2)
			or (midDeaths >= 1 and behindEnemyMid)
			or (enemyMid ~= nil and (enemyMid.level or 1) >= (midAlly.level or 1) + 3)

		if not midCollapsed then
			return false
		end

		-- Find the strongest healthy BOT sidelaner who is ahead of our collapsed Mid!
		local myTeam = GetTeam()
		local bestCand = nil
		local bestCandLane = nil
		local bestScore = -1e9
		for _, cand in pairs(State.allies) do
			if cand.pid ~= midAlly.pid
			and not cand.isHuman
			and cand.unit ~= nil and not cand.unit:IsNull() then
				local candLane = cand.unit:GetAssignedLane()
				if candLane == LANE_TOP or candLane == LANE_BOT then
					local candDeaths = GetObservedDeaths(cand.pid)
					local lvlLead = (cand.level or 1) - (midAlly.level or 1)
					local nwLead = (cand.nw or 0) - (midAlly.nw or 0)
					local aheadOfMid = (lvlLead >= 1 and nwLead >= 350) or (nwLead >= 700 and lvlLead >= 0)
					local roleOk = (cand.pos == nil or cand.pos <= 4 or lvlLead >= 2)
					if candDeaths <= 1 and aheadOfMid and roleOk then
						local t1Slot = (candLane == LANE_TOP) and TOWER_TOP_1 or TOWER_BOT_1
						local t1Alive = (GetTower(myTeam, t1Slot) ~= nil)
						local roleBonus = (cand.pos == 3 and 520) or (cand.pos == 1 and 440) or (cand.pos == 4 and 180) or 0
						local score = lvlLead * 380 + nwLead * 0.45 + roleBonus + (t1Alive and 220 or 0) - candDeaths * 250
						if score > bestScore then
							bestScore = score
							bestCand = cand
							bestCandLane = candLane
						end
					end
				end
			end
		end

		if bestCand == nil or bestCandLane == nil then
			return false
		end

		-- Apply synchronized lane overrides (read by aba_global_overrides:GetAssignedLane & override_generic/mode_laning_generic!)
		if J.Role._laneOverrides == nil then
			J.Role._laneOverrides = {}
		end
		J.Role._laneOverrides[midAlly.pid] = bestCandLane
		J.Role._laneOverrides[bestCand.pid] = LANE_MID
		State.midSwapCount = (State.midSwapCount or 0) + 1
		State.midSwapCooldownUntil = now + (turbo and 60.0 or 90.0)

		local announcer = chatBot or midAlly.unit or bestCand.unit
		local fmt = Localization.Get('say_mid_lane_swap')
		if fmt and announcer ~= nil and not announcer:IsNull() then
			local okFmt, msg = pcall(string.format, fmt,
				GetReadableHeroName(midAlly.unit),
				common.GetLaneDisplayName(bestCandLane),
				GetReadableHeroName(bestCand.unit))
			common.SendTeamChatOnce(announcer, 'mid_lane_swap_' .. tostring(State.midSwapCount), okFmt and msg or fmt, 10.0)
		end
		return true, midAlly.pid, bestCand.pid, bestCandLane
	end
end

return M
