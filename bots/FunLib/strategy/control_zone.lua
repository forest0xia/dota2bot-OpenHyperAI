-- ============================================================================
-- strategy/control_zone.lua
-- Dota 2 Map Control-Zone Doctrine:
--   * Outer tower destruction opens the corresponding enemy jungle quadrant
--     as OUR Control Zone (loss of enemy TP support turns safe jungle unsafe).
--   * When ahead or holding tower control (and not in an active push/siege),
--     cores invade & strip enemy jungle camps inside our Control Zone first
--     (2x economic swing: +farm for us AND -farm denied to enemy carries!).
--   * Supports advance Observer Wards into captured enemy quadrants to lock
--     down vision, spot enemy core rotations, and suffocate enemy farm space.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
	local function IsTowerAlive(team, slot)
		local tw = GetTower(team, slot)
		return tw ~= nil and not tw:IsNull() and tw:IsAlive()
	end

	-- Classify any world point into one of the 4 Dota 2 jungle quadrants using
	-- the river diagonal (x + y = 0) and main-lane diagonal (x - y = 0):
	--   Radiant half (x + y < 0):
	--     x >= y -> "rad_safe"     (protected by Radiant BOT T1/T2)
	--     x <  y -> "rad_triangle" (protected by Radiant TOP T1/T2)
	--   Dire half (x + y >= 0):
	--     x <  y -> "dire_safe"     (protected by Dire TOP T1/T2)
	--     x >= y -> "dire_triangle" (protected by Dire BOT T1/T2)
	local function ClassifyWorldQuadrant(loc)
		if loc == nil then return "rad_safe" end
		local isDireHalf = (loc.x + loc.y) >= 0
		if not isDireHalf then
			return (loc.x >= loc.y) and "rad_safe" or "rad_triangle"
		else
			return (loc.x < loc.y) and "dire_safe" or "dire_triangle"
		end
	end

	local function RelativeQuadrant(worldQuad, myTeam)
		if myTeam == TEAM_RADIANT then
			if worldQuad == "rad_safe" then return "our_safe", false end
			if worldQuad == "rad_triangle" then return "our_triangle", false end
			if worldQuad == "dire_safe" then return "enemy_safe", true end
			return "enemy_triangle", true
		else
			if worldQuad == "dire_safe" then return "our_safe", false end
			if worldQuad == "dire_triangle" then return "our_triangle", false end
			if worldQuad == "rad_safe" then return "enemy_safe", true end
			return "enemy_triangle", true
		end
	end

	-- Compute team-wide Map Control Zone state (cached 1.0s per team VM).
	function S.GetControlZoneState()
		local now = DotaTime()
		if State.controlZoneCache ~= nil and (now - (State.lastControlZoneEval or -100)) < 1.0 then
			return State.controlZoneCache
		end

		S.UpdateTracker()
		local myTeam = GetTeam()
		local enemyTeam = GetOpposingTeam()

		local ourTop1 = IsTowerAlive(myTeam, TOWER_TOP_1)
		local ourTop2 = IsTowerAlive(myTeam, TOWER_TOP_2)
		local ourMid1 = IsTowerAlive(myTeam, TOWER_MID_1)
		local ourMid2 = IsTowerAlive(myTeam, TOWER_MID_2)
		local ourBot1 = IsTowerAlive(myTeam, TOWER_BOT_1)
		local ourBot2 = IsTowerAlive(myTeam, TOWER_BOT_2)

		local enTop1 = IsTowerAlive(enemyTeam, TOWER_TOP_1)
		local enTop2 = IsTowerAlive(enemyTeam, TOWER_TOP_2)
		local enMid1 = IsTowerAlive(enemyTeam, TOWER_MID_1)
		local enMid2 = IsTowerAlive(enemyTeam, TOWER_MID_2)
		local enBot1 = IsTowerAlive(enemyTeam, TOWER_BOT_1)
		local enBot2 = IsTowerAlive(enemyTeam, TOWER_BOT_2)

		local ourOuterAlive = (ourTop1 and 1 or 0) + (ourTop2 and 1 or 0)
			+ (ourMid1 and 1 or 0) + (ourMid2 and 1 or 0)
			+ (ourBot1 and 1 or 0) + (ourBot2 and 1 or 0)
		local enOuterAlive = (enTop1 and 1 or 0) + (enTop2 and 1 or 0)
			+ (enMid1 and 1 or 0) + (enMid2 and 1 or 0)
			+ (enBot1 and 1 or 0) + (enBot2 and 1 or 0)

		local ourOuterDown = 6 - ourOuterAlive
		local enOuterDown = 6 - enOuterAlive

		-- Map our/enemy safe & triangle quadrants to their guarding T1/T2 towers
		local ourSafe1, ourSafe2, ourTri1, ourTri2
		local enSafe1, enSafe2, enTri1, enTri2
		if myTeam == TEAM_RADIANT then
			ourSafe1, ourSafe2 = ourBot1, ourBot2
			ourTri1, ourTri2 = ourTop1, ourTop2
			enSafe1, enSafe2 = enTop1, enTop2
			enTri1, enTri2 = enBot1, enBot2
		else
			ourSafe1, ourSafe2 = ourTop1, ourTop2
			ourTri1, ourTri2 = ourBot1, ourBot2
			enSafe1, enSafe2 = enBot1, enBot2
			enTri1, enTri2 = enTop1, enTop2
		end

		local function ScoreOurQuad(t1Alive, t2Alive, mid1Alive, mid2Alive)
			if t1Alive and t2Alive then
				return 0.90
			elseif t2Alive or t1Alive then
				return 0.45
			else
				return mid2Alive and -0.30 or -0.55
			end
		end

		local function ScoreEnemyQuad(t1Alive, t2Alive, mid1Alive, mid2Alive)
			if t1Alive and t2Alive then
				return mid1Alive and -0.85 or -0.25
			elseif t2Alive then
				return mid1Alive and 0.35 or 0.55
			else
				return mid2Alive and 0.85 or 0.95
			end
		end

		-- Count recent enemy presence per relative quadrant so contested pockets are damped
		local enemyInQuad = { our_safe = 0, our_triangle = 0, enemy_safe = 0, enemy_triangle = 0 }
		local aliveMissing = 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive then
				if enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 12.0 then
					local rq = RelativeQuadrant(ClassifyWorldQuadrant(enemy.lastLoc), myTeam)
					enemyInQuad[rq] = (enemyInQuad[rq] or 0) + 1
				else
					aliveMissing = aliveMissing + 1
				end
			end
		end

		local quads = {
			our_safe = ScoreOurQuad(ourSafe1, ourSafe2, ourMid1, ourMid2),
			our_triangle = ScoreOurQuad(ourTri1, ourTri2, ourMid1, ourMid2),
			enemy_safe = ScoreEnemyQuad(enSafe1, enSafe2, enMid1, enMid2),
			enemy_triangle = ScoreEnemyQuad(enTri1, enTri2, enMid1, enMid2),
		}

		local teamPower = S.EvaluateTeamCombatPower()
		local nwAdv = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		local towerLead = enOuterDown - ourOuterDown
		local hasSafeHomeControl = (quads.our_safe >= 0.35) or (quads.our_triangle >= 0.35)
		local hasEnemyQuadrantOpen = (quads.enemy_safe >= 0.25) or (quads.enemy_triangle >= 0.25)
		local hasInvasionControl = hasEnemyQuadrantOpen and (nwAdv >= -1500 and teamPower.ratio >= 0.94)
		local hasMapControl = hasInvasionControl

		local result = {
			quads = quads,
			enemyInQuad = enemyInQuad,
			aliveMissing = aliveMissing,
			ourOuterDown = ourOuterDown,
			enOuterDown = enOuterDown,
			towerLead = towerLead,
			nwAdv = nwAdv,
			powerRatio = teamPower.ratio,
			hasSafeHomeControl = hasSafeHomeControl,
			hasInvasionControl = hasInvasionControl,
			hasMapControl = hasMapControl,
			enMidDown = not enMid1,
		}
		State.controlZoneCache = result
		State.lastControlZoneEval = now
		return result
	end

	-- Inspect control-zone status for any map location.
	function S.GetLocationControlInfo(loc)
		local cz = S.GetControlZoneState()
		local myTeam = GetTeam()
		local worldQuad = ClassifyWorldQuadrant(loc)
		local relQuad, isEnemySide = RelativeQuadrant(worldQuad, myTeam)
		local baseControl = cz.quads[relQuad] or 0
		return {
			quadrant = relQuad,
			isEnemySide = isEnemySide,
			control = baseControl,
			enemiesHere = cz.enemyInQuad[relQuad] or 0,
			hasSafeHomeControl = cz.hasSafeHomeControl,
			hasInvasionControl = cz.hasInvasionControl,
			hasMapControl = cz.hasMapControl,
			aliveMissing = cz.aliveMissing,
		}
	end

	-- Control-Zone neutral camp picker for even / ahead / map-control states:
	-- Prioritizes invading and stripping enemy jungle camps inside captured
	-- Control-Zone quadrants (2x economic swing: +gold/XP for us, -gold/XP
	-- for the enemy!) while respecting safety when enemies are missing in fog.
	function S.PickControlZoneNeutralCamp(bot, availableCampList)
		if bot == nil or bot:IsNull() or availableCampList == nil or #availableCampList == 0 then
			return nil
		end
		local cz = S.GetControlZoneState()
		local botLvl = bot:GetLevel()
		local botPos = J.GetPosition(bot)
		local botPid = bot:GetPlayerID()
		local botHp = J.GetHP(bot)
		local enAnc = GetAncient(GetOpposingTeam())
		local enAncLoc = (enAnc ~= nil) and enAnc:GetLocation() or nil
		local isInvasionReady = cz.hasInvasionControl and botHp >= 0.55 and botLvl >= 8

		local bestCamp = nil
		local bestScore = -999999

		for _, camp in ipairs(availableCampList) do
			if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
				local loc = camp.cattr.location
				local isAncient = (camp.type == "ancient")
					or (camp.cattr.type == "ancient")
					or (J.Site ~= nil and J.Site.IsAncientCamp ~= nil and J.Site.IsAncientCamp(camp))
				if (not isAncient) or (botLvl >= 10 and (botPos <= 3 or botLvl >= 15)) then
					-- Avoid colliding with an ally already clearing this camp
					local occupied = false
					for _, ally in pairs(J.GetAlliesNearLoc(loc, 850) or {}) do
						if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() and J.IsFarming(ally) then
							occupied = true
							break
						end
					end

					if not occupied then
						-- Never wander right into enemy fountain/T3 high ground
						local dEnAnc = (enAncLoc ~= nil) and J.GetDistance(loc, enAncLoc) or 9999
						if dEnAnc >= 3300 then
							local info = S.GetLocationControlInfo(loc)
							local distBot = GetUnitToLocationDistance(bot, loc)
							local score = -distBot * 0.48

							-- Spread farming cores across different camps instead of clumping on one spot
							for pid, ally in pairs(State.allies) do
								if pid ~= botPid and ally.alive and ally.pos <= 3 then
									local aLoc = (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit.farmLocation) or ally.loc
									if aLoc ~= nil and J.GetDistance(loc, aLoc) < 1400 then
										score = score - 1100
									end
								end
							end

							if info.isEnemySide then
								if info.control >= 0.70 and isInvasionReady then
									-- Enemy T1 & T2 down: CAPTURED CONTROL ZONE! Strip their camps first!
									score = score + 2400
								elseif info.control >= 0.25 and isInvasionReady then
									-- Enemy T1 down: exposed enemy outer jungle -> steal if safe!
									score = score + 1500
								elseif info.control < 0.0 then
									-- Deep protected enemy jungle (T1+T2 alive): avoid solo feeding
									score = score - 3600
								end

								-- Safety damper when invading enemy side without vision / allies nearby
								if info.enemiesHere >= 2 and #J.GetAlliesNearLoc(loc, 2200) < info.enemiesHere then
									score = score - 3200
								elseif info.aliveMissing >= 3 and not IsLocationVisible(loc) and #J.GetAlliesNearLoc(loc, 2600) == 0 and cz.nwAdv < 8000 then
									score = score - 1600
								elseif IsLocationVisible(loc) and info.enemiesHere == 0 then
									-- Confirmed clear under our offensive control-zone ward -> prime steal!
									score = score + 550
								end
							else
								-- Our own half of the map: tower-protected home quadrants are valid safe Control Zones!
								if info.control < 0.0 and info.aliveMissing >= 2 and not IsLocationVisible(loc) then
									-- Our outer T1 & T2 fell here -> exposed quadrant, slightly penalize dark farming
									score = score - 950
								elseif info.control >= 0.70 then
									score = score + 700
								elseif info.control >= 0.40 then
									score = score + 450
								end
							end

							-- Small bonus for ancients once core can clear them fast
							if isAncient and botLvl >= 13 and botPos <= 2 then
								score = score + 450
							end

							-- Never pick a camp directly on top of a recently spotted enemy core/cluster
							if S.IsLocationThreatenedByEnemyCoreOrGroup(bot, loc, 2200) and (not info.isEnemySide or info.enemiesHere >= 2) then
								score = score - 2800
							end

							if score > bestScore then
								bestScore = score
								bestCamp = camp
							end
						end
					end
				end
			end
		end

		return bestCamp
	end

	-- Control-Zone Observer Ward scoring bonus (used when NOT behind):
	-- Aggressively advances vision into enemy quadrants whose T1/T2 towers have fallen,
	-- and protects our own lost quadrants when outer towers go down.
	function S.GetControlZoneWardBonus(bot, spotLoc)
		if bot == nil or spotLoc == nil then return 0 end
		local cz = S.GetControlZoneState()
		local info = S.GetLocationControlInfo(spotLoc)
		local bonus = 0

		if info.isEnemySide then
			if info.control >= 0.70 then
				-- Captured enemy quadrant (T1+T2 fallen): top priority choking vision!
				bonus = bonus + 2800
			elseif info.control >= 0.25 then
				-- Exposed enemy quadrant (T1 fallen): strong offensive jungle ward!
				bonus = bonus + 1900
			elseif (cz.hasInvasionControl or info.control >= -0.30) and info.control >= -0.50 then
				-- Mid T1 down / strong map control: river & triangle entrance vision
				bonus = bonus + 900
			elseif info.control < -0.50 and not J.IsRealInvisible(bot) then
				-- Deep protected enemy jungle: avoid suiciding to ward behind live T1+T2
				bonus = bonus - 1400
			end
		else
			-- Our own side: if our T1/T2 fell, defend the exposed jungle entrance with vision
			if info.control < 0.35 then
				bonus = bonus + 1350
			else
				bonus = bonus + 350
			end
		end

		-- Extra value when spot is currently dark (expands real fog-of-war control)
		if not IsLocationVisible(spotLoc) then
			bonus = bonus + 450
		end

		return bonus
	end
end

return M
