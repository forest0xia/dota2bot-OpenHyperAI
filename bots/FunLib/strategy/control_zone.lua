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

	-- Classify any world point into one of the 4 Dota 2 jungle quadrants using the TRUE Dota 2 river line
	-- (Top River (-6200, +3600) -> Mid (0, 0) -> Bot River (+6200, -3600), slope y = -0.58*x!) and main diagonal (x = y):
	--   Radiant half (0.58*x + y < 0):
	--     x >= y -> "rad_safe"     (protected by Radiant BOT T1/T2)
	--     x <  y -> "rad_triangle" (protected by Radiant TOP T1/T2)
	--   Dire half (0.58*x + y >= 0):
	--     x <  y -> "dire_safe"     (protected by Dire TOP T1/T2 — incl. (-5722, +4900)!)
	--     x >= y -> "dire_triangle" (protected by Dire BOT T1/T2 — incl. (+6026, -1328)!)
	local function ClassifyWorldQuadrant(loc)
		if loc == nil then return "rad_safe" end
		local isDireHalf = (loc.x * 0.58 + loc.y) >= 0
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
		-- Whenever we lead in outer towers (or broke an outer tower while competitive), invade & strip enemy jungle!
		local hasInvasionControl = hasEnemyQuadrantOpen and (towerLead >= 1 or (nwAdv >= -2500 and teamPower.ratio >= 0.92))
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

	local BLINK_ESCAPE_SPELLS = {
		npc_dota_hero_antimage = "antimage_blink",
		npc_dota_hero_furion = "furion_teleportation",
		npc_dota_hero_queenofpain = "queenofpain_blink",
		npc_dota_hero_puck = "puck_illusory_orb",
		npc_dota_hero_ember_spirit = "ember_spirit_activate_fire_remnant",
		npc_dota_hero_storm_spirit = "storm_spirit_ball_lightning",
		npc_dota_hero_weaver = "weaver_shukuchi",
	}

	local MAGIC_IMMUNE_TP_SPELLS = {
		npc_dota_hero_juggernaut = "juggernaut_blade_fury",
		npc_dota_hero_life_stealer = "life_stealer_rage",
	}

	local function HasReadyTpEscape(bot)
		if bot == nil or bot:IsNull() then return false end
		for _, nm in ipairs({ "item_tpscroll", "item_travel_boots", "item_travel_boots_2" }) do
			local sl = bot:FindItemSlot(nm)
			if sl ~= nil and sl >= 0 and (sl <= 5 or sl == 15) then
				local it = bot:GetItemInSlot(sl)
				if it ~= nil and not it:IsNull() and it:GetCooldownTimeRemaining() <= 2.0 then
					if nm ~= "item_tpscroll" or (it:GetCurrentCharges() or 0) >= 1 then
						return true
					end
				end
			end
		end
		return false
	end

	-- Invariant I-14: High-escape solo split-pusher check (blink/teleport OR magic-immune + TP ready).
	function S.HasHighSoloEscape(bot)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
		local name = bot:GetUnitName()
		local escName = BLINK_ESCAPE_SPELLS[name]
		if escName ~= nil then
			local ab = bot:GetAbilityByName(escName)
			if ab ~= nil and not ab:IsNull() and ab:IsTrained() and ab:GetCooldownTimeRemaining() <= 2.5 then
				if name == "npc_dota_hero_storm_spirit" and J.GetMP(bot) < 0.35 then
					return false
				end
				return bot:GetMana() >= (ab:GetManaCost() or 0)
			end
			return false
		end
		local miName = MAGIC_IMMUNE_TP_SPELLS[name]
		if miName ~= nil then
			local ab = bot:GetAbilityByName(miName)
			if ab ~= nil and not ab:IsNull() and ab:IsTrained() and ab:GetCooldownTimeRemaining() <= 2.5
			and bot:GetMana() >= (ab:GetManaCost() or 0) and HasReadyTpEscape(bot) then
				return true
			end
		end
		return false
	end

	local function IsOppositeSideClearForSolo(bot, loc)
		if bot == nil or bot:IsNull() or loc == nil or J.GetHP(bot) < 0.60 then return false end
		S.UpdateTracker()
		local aliveCnt, spottedFar, spottedNear, missingMaxNW = 0, 0, 0, 0
		for _, enemy in pairs(State.enemies) do
			if enemy.alive then
				aliveCnt = aliveCnt + 1
				local hasLoc = enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0)
				if hasLoc and (enemy.lastSeenAgo or 999) <= 10.0 and J.GetDistance(enemy.lastLoc, loc) <= 3000 then
					spottedNear = spottedNear + 1
				elseif hasLoc and (enemy.lastSeenAgo or 999) <= 6.5 and J.GetDistance(enemy.lastLoc, loc) >= 4400 then
					spottedFar = spottedFar + 1
				elseif (enemy.nw or 0) > missingMaxNW then
					missingMaxNW = enemy.nw or 0
				end
			end
		end
		if spottedNear > 0 then return false end
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp ~= nil and tp.playerid ~= nil and GetTeamForPlayer(tp.playerid) == GetOpposingTeam()
			and tp.location ~= nil and J.GetDistance(tp.location, loc) <= 2600 then
				return false
			end
		end
		if aliveCnt > 0 and spottedFar >= aliveCnt then return true end
		if aliveCnt >= 4 and spottedFar >= 3 and (aliveCnt - spottedFar) <= 1 and J.GetPosition(bot) <= 3 and J.GetHP(bot) >= 0.68 then
			local myAlly = State.allies[bot:GetPlayerID()]
			if ((myAlly and myAlly.nw) or 0) >= missingMaxNW * 0.95 then return true end
		end
		return false
	end

	-- Canonical SSOT Half-Court Solo Discipline (Invariant I-14):
	-- NEVER cross river into enemy half solo unless:
	--   (1) loc is on our own half, (2) <=1 enemy alive, (3) grouped with enough alive allies nearby
	--   (behind Pos 1/2 carries require >=2 nearby allies so stray duos never feed across river!),
	--   (4) hero has high-escape kit ready, OR (5) enemy threats are clearly spotted far away on the opposite side.
	function S.CanSoloCrossHalfCourt(bot, loc)
		if bot == nil or bot:IsNull() or loc == nil then return false end
		local info = S.GetLocationControlInfo(loc)
		if not info.isEnemySide then return true end
		if J.GetNumOfAliveHeroes(true) <= 1 then return true end
		local myPid = bot:GetPlayerID()
		local aliveEnemiesCZ = J.GetNumOfAliveHeroes(true)
		local aliveAlliesCZ = J.GetNumOfAliveHeroes(false)
		local enAncCZ = GetAncient(GetOpposingTeam())
		local deepNearEnBase = (enAncCZ ~= nil and J.GetDistance(loc, enAncCZ:GetLocation()) <= 4300)
		local isBehindCarry = S.IsTeamBehind() and J.GetPosition(bot) <= 2
		-- Require >=3 grouped allies (needAllies=2) when behind carry, down heroes (e.g. 4v5 after outer push),
		-- or lingering deep near enemy base (<=4300u) while >=3 enemies are alive!
		local needAllies = (isBehindCarry or (aliveEnemiesCZ >= 3 and (aliveAlliesCZ < aliveEnemiesCZ or deepNearEnBase))) and 2 or 1
		local nearAllies = 0
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() and m:GetPlayerID() ~= myPid and m:IsAlive() and not m:IsIllusion() then
				if GetUnitToLocationDistance(m, loc) <= 1900 or GetUnitToUnitDistance(m, bot) <= 1650 then
					nearAllies = nearAllies + 1
					if nearAllies >= needAllies then return true end
				end
			end
		end
		if S.HasHighSoloEscape(bot) then return true end
		-- Threat-Lane Shadow Loop: while >=3 enemies show on the main push lane and 1 defender answers our threat lane,
		-- allow stripping adjacent enemy jungle camps (or cutting behind the defender) strictly >=1550u from all enemies!
		local shadow = S.GetThreatLaneShadowState and S.GetThreatLaneShadowState(bot) or nil
		if shadow ~= nil and shadow.active then
			local enAnc = GetAncient(GetOpposingTeam())
			local dEnAnc = (enAnc ~= nil) and J.GetDistance(loc, enAnc:GetLocation()) or 9999
			local inShadowZone = (info.quadrant == shadow.enemyQuad)
				or (shadow.canCutWave and shadow.waveCutLoc ~= nil and J.GetDistance(loc, shadow.waveCutLoc) <= 1250)
			if inShadowZone and dEnAnc >= 2800 then
				local clearOfEnemies = true
				for _, enemy in pairs(State.enemies) do
					if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0)
					and (enemy.lastSeenAgo or 999) <= 10.0 and J.GetDistance(enemy.lastLoc, loc) < 1550 then
						clearOfEnemies = false
						break
					end
				end
				if clearOfEnemies then
					for _, tp in ipairs(GetIncomingTeleports() or {}) do
						if tp ~= nil and tp.playerid ~= nil and GetTeamForPlayer(tp.playerid) == GetOpposingTeam()
						and tp.location ~= nil and J.GetDistance(tp.location, loc) < 1600 then
							clearOfEnemies = false
							break
						end
					end
				end
				if clearOfEnemies then return true end
			end
		end
		return IsOppositeSideClearForSolo(bot, loc)
	end

	-- Canonical SSOT Mid-Game Pos 1 / Pos 2 Half-Map Partition (Invariant I-15):
	-- Splits BOTH our half AND enemy half along the Mid diagonal (x = y):
	--   * Pos 1 owns `our_safe` + `enemy_triangle` (Radiant: Right of Mid / Bot; Dire: Left of Mid / Top)
	--   * Pos 2 owns `our_triangle` + `enemy_safe` (Radiant: Left of Mid / Top; Dire: Right of Mid / Bot)
	--   * Mid corridor (|x - y| <= 1350) is neutral. Keep half ownership while partner is alive OR respawning soon (<=30s)!
	function S.GetCoreHalfSidePreference(bot, loc)
		if bot == nil or bot:IsNull() or loc == nil then return 0 end
		local myPos = J.GetPosition(bot)
		if myPos ~= 1 and myPos ~= 2 then return 0 end
		local info = S.GetLocationControlInfo(loc)
		local partnerOwnsHalf = false
		local partnerPos = (myPos == 1) and 2 or 1
		for _, ally in pairs(State.allies) do
			if ally.pos == partnerPos and (ally.alive or (ally.reviveTime or 999) <= 30.0) then
				partnerOwnsHalf = true
				break
			end
		end
		if info.isEnemySide then
			if math.abs(loc.x - loc.y) <= 1350 then
				return (myPos == 2) and 180 or 0
			end
			local ownEnQuad = (myPos == 1) and "enemy_triangle" or "enemy_safe"
			if info.quadrant == ownEnQuad then
				return 1100
			elseif partnerOwnsHalf then
				return -1100
			end
			return 0
		end
		if math.abs(loc.x - loc.y) <= 1350 then
			return (myPos == 2) and 220 or 0
		end
		local cz = S.GetControlZoneState()
		local ownQuad = (myPos == 1) and "our_safe" or "our_triangle"
		local otherQuad = (myPos == 1) and "our_triangle" or "our_safe"
		local ownInvaded = (cz.enemyInQuad[ownQuad] or 0) >= 1
		local otherInvaded = (cz.enemyInQuad[otherQuad] or 0) >= 1
		if ownInvaded and not otherInvaded then
			return (info.quadrant == otherQuad) and 1500 or -2200
		end
		-- Symmetric dynamic Pos 1 <-> Pos 2 half-map swap (prevents 10,000u musical-chairs crossing!):
		-- If Pos 1 is already in our_triangle AND Pos 2 is already in our_safe (e.g. after Top T1 push),
		-- BOTH keep their current quadrants cleanly instead of walking 10,000u past each other!
		if not ownInvaded and not otherInvaded then
			local p1Quad, p2Quad = nil, nil
			for _, ally in pairs(State.allies) do
				if ally.alive and (ally.pos == 1 or ally.pos == 2) then
					local aLoc = (ally.unit ~= nil and not ally.unit:IsNull() and ally.unit.farmLocation) or ally.loc
					if aLoc ~= nil and math.abs(aLoc.x - aLoc.y) > 1350 then
						local aInfo = S.GetLocationControlInfo(aLoc)
						if aInfo ~= nil and not aInfo.isEnemySide then
							if ally.pos == 1 then p1Quad = aInfo.quadrant else p2Quad = aInfo.quadrant end
						end
					end
				end
			end
			if p1Quad == "our_triangle" and p2Quad ~= "our_triangle" then
				local swappedOwn = (myPos == 1) and "our_triangle" or "our_safe"
				return (info.quadrant == swappedOwn) and 1500 or -1600
			end
		end
		if info.quadrant == ownQuad then
			return 1600
		elseif partnerOwnsHalf then
			return -1600
		end
		return 0
	end

	-- Control-Zone neutral camp picker:
	-- Pos 1/2 stay strictly on OUR half split Left-of-Mid vs Right-of-Mid (Invariant I-14/I-15)
	-- unless grouped or high-escape; Pos 3/4/5 group up via gank_squad to invade enemy jungle.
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

		local bestCamp = nil
		local bestScore = -999999

		for _, camp in ipairs(availableCampList) do
			if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
				local loc = camp.cattr.location
				local isAncient = (camp.type == "ancient")
					or (camp.cattr.type == "ancient")
					or (J.Site ~= nil and J.Site.IsAncientCamp ~= nil and J.Site.IsAncientCamp(camp))
				if ((not isAncient) or (botLvl >= 10 and (botPos <= 3 or botLvl >= 15)))
				and S.CanSoloCrossHalfCourt(bot, loc)
				and not (S.IsBaseLockdownBlocked and S.IsBaseLockdownBlocked(bot, loc)) then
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
						local shadow = S.GetThreatLaneShadowState and S.GetThreatLaneShadowState(bot) or nil
						local dEnAnc = (enAncLoc ~= nil) and J.GetDistance(loc, enAncLoc) or 9999
						local minEnAnc = (shadow ~= nil and shadow.active) and 2800 or 3300
						if dEnAnc >= minEnAnc then
							local info = S.GetLocationControlInfo(loc)
							local distBot = GetUnitToLocationDistance(bot, loc)
							local halfPref = S.GetCoreHalfSidePreference(bot, loc)
							-- If a live neutral camp is right in front of us (<=1050u) and partner core is >2500u away,
							-- sweep it en route instead of walking 6,500u past an uncontested live camp!
							if halfPref < -300 and distBot <= 1050 and botPos <= 2 then
								local pPos = (botPos == 1) and 2 or 1
								local partnerFar = true
								for _, ally in pairs(State.allies) do
									if ally.pos == pPos and ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, loc) <= 2500 then
										partnerFar = false; break
									end
								end
								if partnerFar then halfPref = -300 end
							end
							local score = -distBot * 0.78 + halfPref
							local isShadowCamp = (shadow ~= nil and shadow.active and info.isEnemySide and info.quadrant == shadow.enemyQuad
								and (shadow.defenderLoc == nil or J.GetDistance(loc, shadow.defenderLoc) >= 1550))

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
								local alliesNearCamp = #J.GetAlliesNearLoc(loc, 2000)
								if isShadowCamp then
									score = score + 1500
								elseif (botPos >= 4 and alliesNearCamp < 2) or botHp < 0.65 then
									score = score - 3400
								elseif info.control >= 0.70 and alliesNearCamp >= 2 then
									score = score + 1600
								elseif info.control >= 0.25 and (alliesNearCamp >= 2 or S.HasHighSoloEscape(bot) or IsOppositeSideClearForSolo(bot, loc)) then
									score = score + 700
								else
									score = score - 2600
								end

								if not isShadowCamp then
									if info.enemiesHere >= 2 and alliesNearCamp < info.enemiesHere then
										score = score - 3200
									elseif info.aliveMissing >= 3 and not IsLocationVisible(loc) and alliesNearCamp < 2 and cz.nwAdv < 8000 then
										score = score - 1800
									end
								end
							else
								-- Our own half of the map: tower-protected home quadrants are valid safe Control Zones!
								if info.enemiesHere >= 1 then
									score = score - 2200
								elseif info.control < 0.0 and info.aliveMissing >= 2 and not IsLocationVisible(loc) then
									score = score - 950
								elseif info.control >= 0.70 then
									score = score + 700
								elseif info.control >= 0.40 then
									score = score + 450
								end
							end

							-- High priority for own-side ancients once Pos 1/2 can clear them (e.g. Lv10+ with farm/lifesteal item or Lv12+)
							local canFastAncient = (botLvl >= 12) or (botLvl >= 10 and (J.HasItem(bot, 'item_mask_of_madness')
								or J.HasItem(bot, 'item_lifesteal') or J.HasItem(bot, 'item_bfury') or J.HasItem(bot, 'item_maelstrom')
								or J.HasItem(bot, 'item_mjollnir') or J.HasItem(bot, 'item_manta') or J.HasItem(bot, 'item_radiance')))
							if isAncient and canFastAncient and botPos <= 2 and not info.isEnemySide then
								score = score + 950
							elseif isAncient and botLvl >= 13 and botPos <= 2 then
								score = score + 450
							end

							-- Never pick a camp directly on top of a recently spotted enemy core/cluster
							if not isShadowCamp and S.IsLocationThreatenedByEnemyCoreOrGroup(bot, loc, 2200) then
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

		local now = DotaTime()
		local midGameHunt = now >= (common.IsTurbo() and 6 * 60 or 10 * 60) and now <= (common.IsTurbo() and 22 * 60 or 34 * 60)
		if info.isEnemySide then
			if info.control >= 0.70 then
				-- Captured enemy quadrant (T1+T2 fallen): top priority choking vision!
				bonus = bonus + 2800
			elseif info.control >= 0.25 then
				-- Exposed enemy quadrant (T1 fallen): strong offensive jungle ward!
				bonus = bonus + 2200
			elseif midGameHunt and cz.nwAdv >= -4000 then
				-- Mid-game Pos 3/4/5 offensive vision supporting 3v1 hunt in enemy farming quadrants!
				bonus = bonus + 1500
			elseif (cz.hasInvasionControl or info.control >= -0.30) and info.control >= -0.50 then
				bonus = bonus + 900
			elseif info.control < -0.50 and not J.IsRealInvisible(bot) then
				bonus = bonus - 1400
			end
			-- Extra priority for dark enemy-side spots right along the active Pos 3/4/5 3v1 hunt path!
			if State.gankPlan ~= nil and State.gankPlan.targetLoc ~= nil
			and J.GetDistance(spotLoc, State.gankPlan.targetLoc) <= 2600 then
				bonus = bonus + 1200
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
