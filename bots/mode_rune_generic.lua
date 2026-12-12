local X = {}
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local Lotus = require(GetScriptDirectory()..'/FunLib/aba_lotus')
local Customize = require(GetScriptDirectory()..'/Customize/general')
Customize.ThinkLess = Customize.Enable and Customize.ThinkLess or 1

local bot = GetBot()
local activeSubMode = "none" -- "wisdom" | "lotus" | "rune"

local minute = 0
local second = 0

local bBottle = false

local nRuneList = {
	RUNE_BOUNTY_1,
	RUNE_BOUNTY_2,
	RUNE_BOUNTY_3,
	RUNE_BOUNTY_4,
	RUNE_POWERUP_1,
	RUNE_POWERUP_2,
}

local botHP, botMP, botPos, botActiveMode, botActiveModeDesire, botAssignedLane
local nAllyHeroes, nEnemyHeroes

local nHumanClaimedRuneTime = {}

local function IsValidRuneLocation(vLoc)
	return vLoc ~= nil and (vLoc.x ~= 0 or vLoc.y ~= 0)
end

local function IsHumanClaimingRune(nRune)
	local vRuneLoc = GetRuneSpawnLocation(nRune)
	if not IsValidRuneLocation(vRuneLoc) then
		return false
	end
	if nHumanClaimedRuneTime[nRune] and GameTime() - nHumanClaimedRuneTime[nRune] < 5 then
		return true
	end
	local botDist = GetUnitToLocationDistance(bot, vRuneLoc)
	for i = 1, #GetTeamPlayers(GetTeam()) do
		local member = GetTeamMember(i)
		if member ~= nil and member:IsAlive() and not member:IsBot() then
			local humanDist = GetUnitToLocationDistance(member, vRuneLoc)
			if humanDist < 1200 and (humanDist < botDist or humanDist < 400) then
				nHumanClaimedRuneTime[nRune] = GameTime()
				return true
			end
			local ping = member:GetMostRecentPing()
			if ping ~= nil and ping.normal_ping
			and J.GetDistance(ping.location, vRuneLoc) < 800
			and GameTime() - ping.time < 5 then
				nHumanClaimedRuneTime[nRune] = GameTime()
				return true
			end
		end
	end
	return false
end

-- Wisdom rune state (7.42 VPK npc_dota_xp_fountain)
local radiantWRLocation = Vector(-8088.0, 768.0, 39.0)
local direWRLocation = Vector(8167.4, -1142.1, 37.8)
local wisdomRuneSpots = { [TEAM_RADIANT] = radiantWRLocation, [TEAM_DIRE] = direWRLocation }
local nShrineOfWisdomTime = 0
local nShrineOfWisdomTeam = TEAM_RADIANT

-- Opening 0:00 spawns 4 Bounty Runes at ALL 4 rune spots (RUNE_BOUNTY_1/2 + RUNE_POWERUP_1/2).
-- Never lock those 4 opening Bounty Runes behind Mid-only Power/Water Rune ownership!
local function IsOpeningBountyWindow(nRune)
	local dt = DotaTime()
	if dt < 0 then return true end
	if dt < 90 then
		local rType = GetRuneType(nRune)
		if rType == RUNE_BOUNTY or rType == RUNE_INVALID or dt < 50 then
			return true
		end
	end
	return false
end

-- After 14:00 (Turbo 10:00), river runes are no longer reserved for Mid — any passing hero grabs them.
local function IsPostMidRuneCutoff()
	local cutoff = J.IsModeTurbo() and (10 * 60) or (14 * 60)
	return DotaTime() >= cutoff
end

local function IsMidRuneOwnershipActive(nRune)
	local isPowerSpot = (nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2)
	if not isPowerSpot then return false end
	if IsOpeningBountyWindow(nRune) or IsPostMidRuneCutoff() then return false end
	return DotaTime() >= 90 and J.IsInLaningPhase()
end

-- Tracks how long each river rune has been sitting unclaimed. The "power runes belong to Mid"
-- rule used to starve every other bot when Mid never came (e.g. a human mid ignoring the river),
-- so after a grace period and with nobody near the rune, the nearest bot may take it.
local RUNE_UNATTENDED_GRACE = 30.0
local tRuneSittingSince = {}

local function UpdateRuneSittingState()
	for _, rune in pairs(nRuneList) do
		local vLoc = GetRuneSpawnLocation(rune)
		if IsValidRuneLocation(vLoc) and GetRuneStatus(rune) == RUNE_STATUS_AVAILABLE then
			if tRuneSittingSince[rune] == nil then
				tRuneSittingSince[rune] = DotaTime()
			end
		else
			tRuneSittingSince[rune] = nil
		end
	end
end

local function IsRuneUnattended(nRune)
	local since = tRuneSittingSince[nRune]
	if since == nil or DotaTime() - since < RUNE_UNATTENDED_GRACE then
		return false
	end
	local vLoc = GetRuneSpawnLocation(nRune)
	if not IsValidRuneLocation(vLoc) then
		return false
	end
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) and GetUnitToLocationDistance(member, vLoc) <= 900 then
			return false
		end
	end
	return true
end

--------------------------------------------------------------------
-- GetDesire  (reference structure, with local additions)
--------------------------------------------------------------------
function GetDesire()
	X.InitRune()
	UpdateRuneSittingState()

	if (DotaTime() > 2 * 60 and DotaTime() < 6 * 60
		and GetRuneStatus(RUNE_POWERUP_2) ~= RUNE_STATUS_AVAILABLE
		and GetUnitToLocationDistance(bot, GetRuneSpawnLocation(RUNE_POWERUP_2)) < 80) then
		return BOT_MODE_DESIRE_NONE
	end

	bBottle = bot:FindItemSlot('item_bottle') >= 0
	botHP = J.GetHP(bot)
	botMP = J.GetMP(bot)
	botPos = J.GetPosition(bot)
	botActiveMode = bot:GetActiveMode()
	botActiveModeDesire = bot:GetActiveModeDesire()
	botAssignedLane = bot:GetAssignedLane()
	nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	if bot:IsInvulnerable() and botHP > 0.9 and bot:DistanceFromFountain() < 500 then
		activeSubMode = "rune"
		return BOT_MODE_DESIRE_ABSOLUTE
	end

	-- Yield completely during Tormentor / Roshan commitments
	if Strategy.GetTormentorLockLevel() ~= "none" or Strategy.IsRoshanCommitted() then
		activeSubMode = "none"
		Lotus.OnEnd(bot)
		return BOT_MODE_DESIRE_NONE
	end

	local joiningPush = Strategy.ShouldJoinPushCampaign(bot)

	-- Drop rune desire when outnumbered or taking damage so attack/retreat can take over.
	-- Exception: if already standing right on a spawned/opening rune at healthy HP, grab it first.
	if #nEnemyHeroes > 0 then
		local bGrabRightHere = false
		if botHP > 0.55 and not bot:WasRecentlyDamagedByAnyHero(1.5) then
			for _, slot in pairs(nRuneList) do
				local vLoc = GetRuneSpawnLocation(slot)
				if IsValidRuneLocation(vLoc)
				and GetUnitToLocationDistance(bot, vLoc) <= 400
				and (GetRuneStatus(slot) == RUNE_STATUS_AVAILABLE
					or (DotaTime() >= 0 and DotaTime() < 12 and IsOpeningBountyWindow(slot)))
				then
					bGrabRightHere = true
					break
				end
			end
		end
		if not bGrabRightHere then
			if #nEnemyHeroes > #nAllyHeroes then
				activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end
			if bot:WasRecentlyDamagedByAnyHero(2.0) and botHP < 0.7 then
				activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end
		end
	end

	-- Wisdom Rune (skip during active team push campaign so nobody splits off)
	if not joiningPush and bot:GetLevel() < 30 then
		nShrineOfWisdomTime = X.GetCurrentWisdomTime()
		X.UpdateWisdom()

		if  DotaTime() >= 7 * 60
		and not J.IsMeepoClone(bot)
		and not bot:HasModifier('modifier_arc_warden_tempest_double')
		and bot.rune and bot.rune.wisdom and bot.rune.wisdom[nShrineOfWisdomTime]
		then
			local wisdom = bot.rune.wisdom[nShrineOfWisdomTime]

			if DotaTime() < wisdom.time + 3.5 then
				if not bot:WasRecentlyDamagedByAnyHero(3.0) then
					activeSubMode = "wisdom"
					return BOT_MODE_DESIRE_ABSOLUTE
				end
			end

			local nEnemyTowers = bot:GetNearbyTowers(700, true)
			local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
			if (#nEnemyTowers > 0 and bot:WasRecentlyDamagedByTower(1.0) and botHP < 0.3)
			or (#nInRangeEnemy > 0 and not J.IsRealInvisible(bot))
			then
				activeSubMode = "none"
				return 0
			end

			nShrineOfWisdomTeam = X.GetShrineOfWisdomTeam()
			if nShrineOfWisdomTeam then
				local bChecked  = wisdom.spot[nShrineOfWisdomTeam].status
				local vLocation = wisdom.spot[nShrineOfWisdomTeam].location
				if bChecked == false then
					if bot == X.GetWisdomAlly(vLocation) then
						activeSubMode = "wisdom"
						return X.GetWisdomDesire(vLocation)
					end
				end
			end
		end
	end

	-- Patch 7.42 Lotus Pool (passive 350u capture; Dota 2 does NOT script-load slot 30!)
	if not joiningPush then
		local lotusDesire, lotusReason = Lotus.GetDesire(bot)
		if lotusDesire > 0 then
			activeSubMode = "lotus"
			bot._runeReason = lotusReason
			return lotusDesire
		end
	else
		Lotus.OnEnd(bot)
	end

	-- Don't leave high ground push or ancient defense for runes (local addition)
	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		activeSubMode = "none"
		return BOT_MODE_DESIRE_NONE
	end
	local enemiesAtAncient = J.Utils.CountEnemyHeroesNear(GetAncient(GetTeam()):GetLocation(), 3200)
	if enemiesAtAncient >= 1 then
		activeSubMode = "none"
		return BOT_MODE_DESIRE_NONE
	end

	-- Core rune logic using bot.rune state (reference pattern)
	if bot.rune and bot.rune.normal then
		local nProximityRadius = 1600
		local rune = bot.rune.normal

		rune.location, rune.distance = X.GetBestRune()

		-- Pre-game: move toward opening 0:00 bounty runes with high enough desire to hold position until horn
		if DotaTime() < 0 and not bot:WasRecentlyDamagedByAnyHero(10.0) then
			activeSubMode = "rune"
			return BOT_MODE_DESIRE_HIGH
		end

		if rune.location ~= -1 then
			rune.type = GetRuneType(rune.location)
			rune.status = GetRuneStatus(rune.location)
			local isOpeningBounty = IsOpeningBountyWindow(rune.location)
			local postMidEra = IsPostMidRuneCutoff()
			-- Any non-river rune location is a dedicated bounty spot (RUNE_BOUNTY_1..4).
			local bBountySlot = (rune.location ~= RUNE_POWERUP_1 and rune.location ~= RUNE_POWERUP_2)

			-- During an active team push campaign, ONLY grab an already-spawned Power Rune right along the path (<=900u)!
			if joiningPush then
				local isPower = (rune.location == RUNE_POWERUP_1 or rune.location == RUNE_POWERUP_2)
				if not (isPower and rune.status == RUNE_STATUS_AVAILABLE and rune.distance <= 900) then
					activeSubMode = "none"
					return BOT_MODE_DESIRE_NONE
				end
			end
			-- Laning-phase discipline (after 0:00 opening bounties, up to 14:00 / Turbo 10:00):
			-- 1. Opening 0:00 4 Bounty Runes are ALWAYS free to collect (never blocked by Mid-only or sole-laner gates!).
			-- 2. 2:00..14:00 River Water/Power Runes belong to Mid by default; sidelaners only help if Mid needs help
			--    AND after shoving their own lane wave into enemy T1 first.
			-- 3. Never abandon a lane empty (IsOnlyAllyHoldingLane) for a distant (>1200u) Bounty rune once creeps meet (>=0:35).
			-- 4. After 14:00 (Turbo 10:00), NO Mid reservation: anyone passing by grabs any spawned rune!
			if DotaTime() >= 0 and not postMidEra and J.IsInLaningPhase() then
				local isMidLaner = (botAssignedLane == LANE_MID or botPos == 2)
				local soleLaner = Strategy.IsOnlyAllyHoldingLane(bot, botAssignedLane)
				if IsMidRuneOwnershipActive(rune.location) then
					if not isMidLaner then
						local rightOnSpawned = (rune.status == RUNE_STATUS_AVAILABLE and rune.distance <= 450)
						if not rightOnSpawned and not IsRuneUnattended(rune.location) then
							if soleLaner or botPos <= 2 or not Strategy.DoesMidNeedRuneHelp() then
								activeSubMode = "none"
								return BOT_MODE_DESIRE_NONE
							end
							-- Sidelane helper assisting Mid MUST push their lane wave into enemy T1 first!
							if not Strategy.IsLanePushedToEnemyTower(botAssignedLane, 1400) then
								bot._shoveLaneForRuneUntil = DotaTime() + 8.0
								activeSubMode = "none"
								return BOT_MODE_DESIRE_NONE
							end
						end
					end
				elseif not isOpeningBounty or DotaTime() >= 35 then
					-- Bounty rune during active laning: never leave lane completely empty for a distant bounty
					if soleLaner and rune.distance > 1200 then
						activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
				end
			end

			activeSubMode = "rune"

			local vRuneLocation = GetRuneSpawnLocation(rune.location)

			-- Defer to human players who are right on the rune or closer than us
			if rune.distance < 1200 then
				for _, ally in pairs(nAllyHeroes) do
					if ally ~= nil and not ally:IsBot() then
						local humanDist = GetUnitToLocationDistance(ally, vRuneLocation)
						if humanDist < 1200 and (humanDist < rune.distance or humanDist < 400) then
							return BOT_MODE_DESIRE_NONE
						end
					end
				end
			end

			-- Opening 0:00 bounty set (4 runes across the river/bounty spots): grab promptly. During
			-- the first seconds the spot can still be UNKNOWN/MISSING, so go check it anyway.
			if isOpeningBounty and (rune.status == RUNE_STATUS_AVAILABLE or (DotaTime() >= 0 and DotaTime() < 12)) then
				if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end
				if rune.distance <= 2800 then
					return X.GetScaledDesire(BOT_MODE_DESIRE_VERYHIGH, rune.distance, 3400)
				end
			end

			if bBountySlot then
				if rune.status == RUNE_STATUS_AVAILABLE
				and (isOpeningBounty or postMidEra or X.IsTeamMustSaveRune(rune.location) or not J.IsInLaningPhase()
					or GetUnitToLocationDistance(bot, vRuneLocation) <= (botPos >= 4 and 1800 or 1600))
				then
					if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end

					-- Bounty runes are only worth 5s: when one is a moderate detour, outbid lane farming
					-- (laning mode caps at 0.62) so cores/supports actually collect them.
					if not postMidEra and rune.distance <= 1600 then
						return X.GetScaledDesire(BOT_MODE_DESIRE_VERYHIGH, rune.distance, 3000)
					elseif postMidEra and rune.distance <= 1800 then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, 3000)
					elseif bBottle or (botPos >= 4 and not X.IsThereAllyWithBottle(vRuneLocation, 1600)) then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, 3500)
					else
						return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, 3500)
					end
				elseif rune.status ~= RUNE_STATUS_AVAILABLE
					and rune.distance <= 2200
					and DotaTime() > 30
					and ((minute % 4 == 0 and second <= 25) or (minute % 4 == 3 and second >= 40))
				then
					-- 7.38+: dedicated bounty spots spawn every 4 minutes and never despawn. Without
					-- team vision the status stays UNKNOWN, so make the short trip and check/collect.
					-- The FIRST set at 0:00 is handled by the opening-bounty branch above.
					local nBase = (rune.status == RUNE_STATUS_UNKNOWN)
						and BOT_MODE_DESIRE_VERYHIGH or BOT_MODE_DESIRE_HIGH
					return X.GetScaledDesire(nBase, rune.distance, 3000)
				end
			else
				-- Power rune / water rune
				if rune.status == RUNE_STATUS_AVAILABLE then
					if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end

					-- River runes are a short detour: outbid lane farming (capped at 0.62), otherwise
					-- the mid never leaves the lane and river runes are ignored all game.
					if rune.distance <= 1500 then
						return X.GetScaledDesire(BOT_MODE_DESIRE_VERYHIGH, rune.distance, 2600)
					end

					local nRuneType = rune.type
					-- Water rune support (local addition)
					if nRuneType == RUNE_WATER and (bBottle or botHP < 0.6 or botMP < 0.5) then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, 3200)
					elseif nRuneType == RUNE_WATER and not bBottle then
						return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius)
					end

					-- Post-14:00 (Turbo 10:00): no longer reserved for Mid — any hero passing by grabs it!
					if postMidEra and rune.distance <= 1500 then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, 2600)
					elseif bBottle or (not J.IsEarlyGame() and botPos <= 3) then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, nProximityRadius * 2.5)
					else
						return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius * 2.5)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN and DotaTime() > 113 then
					if bBottle or (not J.IsEarlyGame() and botPos <= 3) then
						return X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, nProximityRadius * 2.5)
					else
						return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius)
					end
				elseif rune.status == RUNE_STATUS_MISSING and DotaTime() > 60 and (minute % 2 == 1 and second > 53) then
					return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius)
				elseif rune.status == RUNE_STATUS_UNKNOWN and X.IsTeamMustSaveRune(rune.location) and DotaTime() > 113 and rune.distance <= nProximityRadius * 2 then
					return X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius * 2)
				end
			end
		end
	end

	return BOT_MODE_DESIRE_NONE
end

--------------------------------------------------------------------
-- OnStart / OnEnd
--------------------------------------------------------------------
local Bottle = nil
function OnStart()
	local nSlot = bot:FindItemSlot('item_bottle')
	if bot:GetItemSlotType(nSlot) == ITEM_SLOT_TYPE_MAIN then
		Bottle = bot:GetItemInSlot(nSlot)
	end
	if activeSubMode == "lotus" then
		Lotus.OnStart(bot)
	end
end

function OnEnd()
	Bottle = nil
	activeSubMode = "none"
	bot._runePickSlot = nil
	bot._runePickSince = nil
	bot._runePickupSince = nil
	Lotus.OnEnd(bot)
end

--------------------------------------------------------------------
-- Think  (reference structure)
--------------------------------------------------------------------
local fNextMovementTime = -math.huge
function Think()
	if bot:IsInvulnerable() and bot:DistanceFromFountain() < 500 then
		bot:Action_MoveToLocation(bot:GetLocation() + RandomVector(500))
		return
	end

	if J.CanNotUseActionExceptQueue(bot) then
		return
	end

	-- A pending rune pickup order can stall (the bot just stands on the rune forever). Give it a
	-- short grace period, then drop it and reset pickup tracking so the next tick retries cleanly.
	if bot:GetCurrentActionType() == BOT_ACTION_TYPE_PICK_UP_RUNE then
		if bot._runePickupSince == nil then
			bot._runePickupSince = DotaTime()
		elseif DotaTime() - bot._runePickupSince > 1.5 then
			bot._runePickupSince = nil
			bot._runePickSlot = nil
			bot._runePickSince = nil
			bot:Action_ClearActions(true)
			return
		end
		return
	end
	bot._runePickupSince = nil

	-- Lotus Pool capture (active when Lotus.GetDesire won)
	if activeSubMode == "lotus" or Lotus.HasActiveTarget(bot) then
		if Lotus.Think(bot) then
			return
		end
	end

	-- Wisdom Rune
	if nShrineOfWisdomTeam and DotaTime() >= 7 * 60
	and bot.rune and bot.rune.wisdom and bot.rune.wisdom[nShrineOfWisdomTime]
	then
		local wisdom = bot.rune.wisdom[nShrineOfWisdomTime]
		if wisdom then
			local vLocation = wisdom.spot[nShrineOfWisdomTeam].location
			local nInRangeEnemy = J.GetEnemiesNearLoc(vLocation, 1600)

			if wisdom.spot[nShrineOfWisdomTeam].status == false then
				for _, enemyHero in pairs(nInRangeEnemy) do
					if J.IsValidHero(enemyHero)
					and ((not enemyHero:IsBot())
						or (GetUnitToLocationDistance(enemyHero, vLocation) + 400 < GetUnitToLocationDistance(bot, vLocation)))
					then
						wisdom.spot[nShrineOfWisdomTeam].status = true
					end
				end

				if GetUnitToLocationDistance(bot, vLocation) < 250 then
					if wisdom.spot[nShrineOfWisdomTeam].status == false then
						wisdom.time = DotaTime()
					end
					wisdom.spot[nShrineOfWisdomTeam].status = true
				end

				bot.rune.location = vLocation
				bot:Action_MoveDirectly(vLocation)
				return
			else
				nInRangeEnemy = J.GetEnemiesNearLoc(vLocation, 300)
				if GetUnitToLocationDistance(bot, vLocation) < 300 and #nInRangeEnemy > 0 then
					wisdom.spot[nShrineOfWisdomTeam].status = false
					wisdom.time = DotaTime()
				end
			end

			if DotaTime() < wisdom.time + 3.5 then
				bot:Action_ClearActions(false)
				return
			end
		end
	end

	-- Pre-game movement
	if DotaTime() < 0 then
		if J.IsModeTurbo() and DotaTime() < -50 then
			return
		end

		-- If outnumbered near rune spot, retreat to tower safety instead
		local preGameEnemies = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)
		local preGameAllies = bot:GetNearbyHeroes(1200, false, BOT_MODE_NONE)
		if #preGameEnemies > #preGameAllies and #preGameEnemies >= 2 then
			local safeLoc = GetLaneFrontLocation(GetTeam(), botAssignedLane or bot:GetAssignedLane(), -1500)
			bot:Action_MoveToLocation(safeLoc)
			return
		end

		if DotaTime() < -10 then
			local vLocation = X.GetGoOutLocation()
			if GetUnitToLocationDistance(bot, vLocation) > 300 then
				bot:Action_MoveToLocation(vLocation)
				return
			else
				if DotaTime() >= fNextMovementTime then
					bot:Action_MoveToLocation(vLocation + RandomVector(150))
					fNextMovementTime = DotaTime() + RandomFloat(1, 3)
					return
				end
			end
			return
		end

		-- Cover our jungle bounty AND both river 0:00 bounty spots (Top & Bot river) before the horn!
		if GetTeam() == TEAM_RADIANT then
			if botAssignedLane == LANE_BOT then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_BOUNTY_2) + RandomVector(50))
				return
			elseif botAssignedLane == LANE_MID then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_POWERUP_2) + RandomVector(50))
				return
			else
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_POWERUP_1) + RandomVector(50))
				return
			end
		else
			if botAssignedLane == LANE_TOP then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_BOUNTY_1) + RandomVector(50))
				return
			elseif botAssignedLane == LANE_MID then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_POWERUP_1) + RandomVector(50))
				return
			else
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_POWERUP_2) + RandomVector(50))
				return
			end
		end
	end

	-- Post-horn rune pickup.
	if bot.rune and bot.rune.normal then
		local botAttackRange = math.min(bot:GetAttackRange() + 150, 1200)
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), botAttackRange)
		local nEnemyCreeps = bot:GetNearbyCreeps(botAttackRange, true)
		local rune = bot.rune.normal

		-- GetDesire can early-return (lotus / push / outnumbered / wisdom...) and leave a stale
		-- snapshot behind. Always re-resolve the target from live state, otherwise the bot can keep
		-- walking to a stale coordinate (or a Vector-typed location) while standing on the rune.
		local nRuneSlot = rune.location
		if type(nRuneSlot) ~= "number" or nRuneSlot < 0 then
			local nBestLoc = X.GetBestRune()
			if nBestLoc ~= -1 then
				nRuneSlot = nBestLoc
			end
		end

		local vRuneLocation = nil
		local nRuneStatus = nil
		if type(nRuneSlot) == "number" and nRuneSlot >= 0 then
			local vCand = GetRuneSpawnLocation(nRuneSlot)
			if IsValidRuneLocation(vCand) then
				vRuneLocation = vCand
				nRuneStatus = GetRuneStatus(nRuneSlot)
			end
		end

		-- Safety net: an AVAILABLE rune right beside us must be collected even when the claiming /
		-- eligibility bookkeeping no longer selects it (or if the engine reports it on another slot).
		for _, slot in pairs(nRuneList) do
			local vLoc = GetRuneSpawnLocation(slot)
			if IsValidRuneLocation(vLoc) and GetRuneStatus(slot) == RUNE_STATUS_AVAILABLE then
				local fDist = GetUnitToLocationDistance(bot, vLoc)
				if fDist <= 350
					and (vRuneLocation == nil or nRuneStatus ~= RUNE_STATUS_AVAILABLE or fDist < GetUnitToLocationDistance(bot, vRuneLocation))
				then
					nRuneSlot, vRuneLocation, nRuneStatus = slot, vLoc, RUNE_STATUS_AVAILABLE
				end
			end
		end

		if vRuneLocation ~= nil and nRuneStatus ~= nil then
			local fDistToRune = GetUnitToLocationDistance(bot, vRuneLocation)
			local bOpeningWindow = (DotaTime() >= 0 and DotaTime() < 15 and IsOpeningBountyWindow(nRuneSlot))
			rune.location, rune.status, rune.distance = nRuneSlot, nRuneStatus, fDistToRune
			rune.type = GetRuneType(nRuneSlot)

			if nRuneStatus == RUNE_STATUS_AVAILABLE then
				if Bottle and J.CanCastAbility(Bottle) and fDistToRune < 1200 then
					local nCharges = Bottle:GetCurrentCharges()
					if nCharges > 0 and (botHP ~= 1 or botMP ~= 1) then
						bot:Action_UseAbility(Bottle)
						return
					end
				end

				if fDistToRune > 350 then
					if not bOpeningWindow and fDistToRune > 450 then
						for _, enemyHero in pairs(nInRangeEnemy) do
							if J.IsValidHero(enemyHero)
							and (1.5 * bot:GetEstimatedDamageToTarget(false, enemyHero, 5.0, DAMAGE_TYPE_ALL) > enemyHero:GetEstimatedDamageToTarget(true, bot, 5.0, DAMAGE_TYPE_ALL))
							and botHP > 0.3
							then
								bot:Action_AttackUnit(enemyHero, true)
								return
							end
						end

						if J.IsValid(nEnemyCreeps[1])
						and J.CanBeAttacked(nEnemyCreeps[1])
						and J.CanKillTarget(nEnemyCreeps[1], bot:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL)
						then
							bot:Action_AttackUnit(nEnemyCreeps[1], true)
							return
						end
					end

					bot:Action_MoveToLocation(vRuneLocation)
					return
				end

				-- Close enough: issue PickUpRune directly so hero collision around contested runes
				-- does not keep the bot stuck outside a tight movement threshold.
				if bot._runePickSlot ~= nRuneSlot then
					bot._runePickSlot = nRuneSlot
					bot._runePickSince = DotaTime()
				end
				bot:Action_PickUpRune(nRuneSlot)
				return
			else
				-- During the 0:00 opening bounty window, GetRuneStatus on river slots can still report
				-- UNKNOWN/MISSING while the bounty rune is already on the pad. Attempt pickup directly
				-- once close instead of pacing around the spot.
				if bOpeningWindow and fDistToRune <= 350 then
					if bot._runePickSlot ~= nRuneSlot then
						bot._runePickSlot = nRuneSlot
						bot._runePickSince = DotaTime()
					end
					bot:Action_PickUpRune(nRuneSlot)
					return
				end

				if not bOpeningWindow then
					for _, enemyHero in pairs(nInRangeEnemy) do
						if J.IsValidHero(enemyHero)
						and (1.6 * bot:GetEstimatedDamageToTarget(false, enemyHero, 5.0, DAMAGE_TYPE_ALL) > enemyHero:GetEstimatedDamageToTarget(true, bot, 5.0, DAMAGE_TYPE_ALL))
						and botHP > 0.3
						then
							bot:Action_AttackUnit(enemyHero, true)
							return
						end
					end

					if J.IsValid(nEnemyCreeps[1])
					and J.CanBeAttacked(nEnemyCreeps[1])
					and J.CanKillTarget(nEnemyCreeps[1], bot:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL)
					then
						bot:Action_AttackUnit(nEnemyCreeps[1], true)
						return
					end
				end

				-- Not spawned / already gone: walk there only while still far (scheduled check).
				if fDistToRune > 260 then
					bot:Action_MoveToLocation(vRuneLocation)
					return
				end
				-- Wait near the spot for the upcoming spawn instead of standing frozen on it.
				bot:Action_MoveToLocation(vRuneLocation + RandomVector(110))
				return
			end
		end
	end
end

--------------------------------------------------------------------
-- InitRune  (from reference — stores rune state on bot handle)
--------------------------------------------------------------------
function X.InitRune()
	if bot.rune == nil then
		bot.rune = {
			normal = {
				time = 0,
				type = nil,
				location = nil,
				distance = 0,
				status = RUNE_STATUS_MISSING,
			},
			wisdom = {},
			location = nil,
		}
	elseif bot.rune.wisdom == nil then
		bot.rune.wisdom = {}
	end
end

--------------------------------------------------------------------
-- IsSuitableToPickRune  (reference version — no last-seen check)
--------------------------------------------------------------------
function X.IsSuitableToPickRune()
	if X.IsNearRune(bot, 550) then return true end

	if (J.IsRetreating(bot) and botActiveModeDesire > BOT_MODE_DESIRE_HIGH)
	or (#nEnemyHeroes >= 1 and #J.GetHeroesTargetingUnit(nEnemyHeroes, bot) > 0)
	or (bot:WasRecentlyDamagedByAnyHero(5.0) and J.IsRetreating(bot))
	or (GetUnitToUnitDistance(bot, GetAncient(GetTeam())) < 2500 and DotaTime() > 0)
	or GetUnitToUnitDistance(bot, GetAncient(GetOpposingTeam())) < 4000
	or bot:HasModifier('modifier_item_shadow_amulet_fade')
	then
		return false
	end

	return true
end

function X.IsNearRune(hUnit, nRadius)
	nRadius = nRadius or 600
	for _, rune in pairs(nRuneList) do
		local vRuneLocation = GetRuneSpawnLocation(rune)
		if IsValidRuneLocation(vRuneLocation) and GetUnitToLocationDistance(hUnit, vRuneLocation) <= nRadius then
			return true
		end
	end
	return false
end

--------------------------------------------------------------------
-- GetBestRune  (reference version — simple closest ally check)
--------------------------------------------------------------------
function X.GetBestRune()
	minute = math.floor(DotaTime() / 60)
	second = DotaTime() % 60

	local targetRune = -1
	local targetRuneDistance = math.huge
	for _, rune in pairs(nRuneList) do
		local vRuneLocation = GetRuneSpawnLocation(rune)

		if IsValidRuneLocation(vRuneLocation)
		and X.IsTheClosestAlly(bot, vRuneLocation, rune)
		and not X.IsPingedByHumanPlayer(vRuneLocation, math.huge)
		and not IsHumanClaimingRune(rune)
		and not X.IsMissing(rune)
		then
			local isPower = (rune == RUNE_POWERUP_1 or rune == RUNE_POWERUP_2)
			local isOpeningBounty = IsOpeningBountyWindow(rune)
			local postMidEra = IsPostMidRuneCutoff()
			-- Opening 0:00 4 Bounty Runes and all runes after 14:00 (Turbo 10:00) are free for any passing hero!
			local allowedForRole = (not isPower) or isOpeningBounty or postMidEra or (J.IsCore(bot) or not J.IsThereCoreNearby(1200))
			-- During laning (2:00..14:00), Power/Water Runes belong to Mid unless Mid needs help (and sidelane helper pushed lane)
			if IsMidRuneOwnershipActive(rune) then
				local isMidLaner = (botAssignedLane == LANE_MID or botPos == 2)
				if not isMidLaner then
					local distCheck = GetUnitToLocationDistance(bot, vRuneLocation)
					local rightOnSpawned = (GetRuneStatus(rune) == RUNE_STATUS_AVAILABLE and distCheck <= 450)
					if IsRuneUnattended(rune) then
						allowedForRole = true
					elseif not rightOnSpawned then
						if botPos <= 2 or Strategy.IsOnlyAllyHoldingLane(bot, botAssignedLane) or not Strategy.DoesMidNeedRuneHelp() then
							allowedForRole = false
						end
					end
				end
			end
			if allowedForRole then
				local dist = GetUnitToLocationDistance(bot, vRuneLocation)
				if dist < targetRuneDistance then
					targetRune = rune
					targetRuneDistance = dist
				end
			end
		end
	end

	return targetRune, targetRuneDistance
end

--------------------------------------------------------------------
-- IsTheClosestAlly  (reference version — pure distance)
--------------------------------------------------------------------
function X.IsTheClosestAlly(hUnit, vLocation, nRune)
	local isLaningPower = IsMidRuneOwnershipActive(nRune)
	local midNeedsHelp = isLaningPower and Strategy.DoesMidNeedRuneHelp() or false
	local targetAlly = hUnit
	local targetAllyDistance = GetUnitToLocationDistance(hUnit, vLocation)
	-- During laning (2:00..14:00), Mid has ownership priority for river Power/Water Runes unless Mid is struggling/dead.
	-- Opening 0:00 Bounty Runes and post-14:00 runes use pure closest-ally distance so anyone passing by eats them!
	if isLaningPower and not midNeedsHelp then
		local hIsMid = (hUnit:GetAssignedLane() == LANE_MID or J.GetPosition(hUnit) == 2)
		if hIsMid and targetAllyDistance <= 2600 then
			return true
		end
	end
	-- Bounty spots are shared team objectives: do NOT enforce a single "closest ally" owner, otherwise
	-- an ally that is far away or busy can block the whole team (e.g. a core standing next to the
	-- rune could never claim it because a support was nominally closer).
	local bBountySlot = (nRune ~= RUNE_POWERUP_1 and nRune ~= RUNE_POWERUP_2)
	if bBountySlot and targetAllyDistance <= 1600 then
		return true
	end
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) then
			if isLaningPower and not midNeedsHelp then
				local mIsMid = (member:GetAssignedLane() == LANE_MID or J.GetPosition(member) == 2)
				if mIsMid and GetUnitToLocationDistance(member, vLocation) <= 2600 then
					return member == hUnit
				end
			end
			local memberDistance = GetUnitToLocationDistance(member, vLocation)
			if memberDistance < targetAllyDistance then
				targetAlly = member
				targetAllyDistance = memberDistance
			end
		end
	end
	-- Bounty deadlock fix: the nominally closest ally used to block everyone else, so when that
	-- ally was a core busy last-hitting the rune was ignored by the whole team. Let a support on a
	-- short detour claim it instead (the core keeps farming; worst case both walk over).
	if targetAlly ~= hUnit
		and (nRune ~= RUNE_POWERUP_1 and nRune ~= RUNE_POWERUP_2)
		and J.GetPosition(hUnit) >= 4
		and GetUnitToLocationDistance(hUnit, vLocation) <= 1200
		and J.GetPosition(targetAlly) <= 3
		and targetAllyDistance > 300
	then
		return true
	end

	return targetAlly == hUnit
end

function X.IsThereAllyWithBottle(vLocation, nRadius)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member)
		and member ~= bot
		and GetUnitToLocationDistance(member, vLocation) <= nRadius
		and member:FindItemSlot('item_bottle') >= 0
		then
			return true
		end
	end
	return false
end

function X.IsTherePosition(nPos, nRuneLoc, nRadius)
	local vRuneLocation = GetRuneSpawnLocation(nRuneLoc)
	if not IsValidRuneLocation(vRuneLocation) then return false end
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) and J.GetPosition(member) == nPos and bot ~= member then
			local dist1 = GetUnitToLocationDistance(bot, vRuneLocation)
			local dist2 = GetUnitToLocationDistance(member, vRuneLocation)
			if dist1 <= nRadius and dist2 <= nRadius then
				return true
			end
		end
	end
	return false
end

--------------------------------------------------------------------
-- Utility functions
--------------------------------------------------------------------
local pingTimeDelta = 30
function X.IsPingedByHumanPlayer(vLocation, nRadius)
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member)
		and not member:IsBot()
		and GetUnitToLocationDistance(member, vLocation) <= nRadius
		then
			local ping = member:GetMostRecentPing()
			if ping then
				if not ping.normal_ping
				and J.GetDistance(ping.location, vLocation) <= 800
				and GameTime() - ping.time < pingTimeDelta
				then
					return true
				end
			end
		end
	end
	return false
end

function X.IsPowerRune(nRuneLoc)
	local nRuneType = GetRuneType(nRuneLoc)
	if nRuneType == RUNE_DOUBLEDAMAGE
	or nRuneType == RUNE_HASTE
	or nRuneType == RUNE_ILLUSION
	or nRuneType == RUNE_INVISIBILITY
	or nRuneType == RUNE_REGENERATION
	or nRuneType == RUNE_ARCANE
	or nRuneType == RUNE_SHIELD
	then
		return true
	end
	return false
end

function X.IsMissing(nRune)
	if second < 52 and GetRuneStatus(nRune) == RUNE_STATUS_MISSING then
		-- The 0:00 opening bounty set may still be unscouted: let the opening branch go check.
		if DotaTime() >= 0 and DotaTime() < 12 then
			return false
		end
		-- Dedicated bounty spots spawn every 4 minutes: allow the scheduled check window even when
		-- the last scout saw the spot empty (the rune may have spawned since).
		local bBountySlot = (nRune ~= RUNE_POWERUP_1 and nRune ~= RUNE_POWERUP_2)
		if bBountySlot and ((minute % 4 == 0 and second <= 25) or (minute % 4 == 3 and second >= 40)) then
			return false
		end
		return true
	end
	return false
end

function X.IsEnemyPickRune(nRune)
	local vRuneLocation = GetRuneSpawnLocation(nRune)
	if not IsValidRuneLocation(vRuneLocation) then return false end

	if GetUnitToLocationDistance(bot, vRuneLocation) < 600 then return false end

	for _, enemy in pairs(nEnemyHeroes) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and (enemy:IsFacingLocation(vRuneLocation, 30) or GetUnitToLocationDistance(enemy, vRuneLocation) < 600)
		and (GetUnitToLocationDistance(enemy, vRuneLocation) < GetUnitToLocationDistance(bot, vRuneLocation) + 300)
		then
			return true
		end
	end

	return false
end

function X.IsUnitAroundLocation(vLoc, nRadius)
	for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) then
			local info = GetHeroLastSeenInfo(id)
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil and J.GetDistance(vLoc, dInfo.location) <= nRadius and dInfo.time_since_seen < 1.0 then
					return true
				end
			end
		end
	end
	return false
end

function X.GetScaledDesire(nBase, nCurrDist, nMaxDist)
	-- Local enhancement: cap desire for distant runes in late game
	local maxDesire = 0.92
	if nCurrDist > 2000 and (J.IsLateGame() or J.GetDistanceFromEnemyFountain(bot) < 5500) then
		maxDesire = 0.55
	elseif nCurrDist > 1200 then
		maxDesire = 0.85
	end
	local hp = J.GetHP(bot)
	local resDesire = Clamp(nBase * RemapValClamped(nCurrDist, 0, nMaxDist, 1, 0.5), 0, maxDesire)
	if hp < 0.6 then
		resDesire = RemapValClamped(hp, 0, 0.8, 0, resDesire)
	end
	return resDesire
end

local vGoOutLoc = nil
function X.GetGoOutLocation()
	if vGoOutLoc then return vGoOutLoc end

	if GetTeam() == TEAM_RADIANT then
		if botPos == 1 or botPos == 5 then
			local locs = { Vector(526.370239, -3893.405762, 256.000000), Vector(1999.415894, -4838.790039, 256.000000) }
			vGoOutLoc = locs[RandomInt(1, #locs)]
		elseif botPos == 2 or botPos == 3 or botPos == 4 then
			local locs = { Vector(-3456.702637, 649.725403, 256.000000), Vector(-1945.830322, 60.404663, 128.000000) }
			vGoOutLoc = locs[RandomInt(1, #locs)]
		end
	elseif GetTeam() == TEAM_DIRE then
		if botPos == 1 or botPos == 5 then
			local locs = { Vector(-1051.021973, 3384.059082, 256.000000), Vector(-2415.422119, 4641.448242, 256.000000) }
			vGoOutLoc = locs[RandomInt(1, #locs)]
		elseif botPos == 2 or botPos == 3 or botPos == 4 then
			local locs = { Vector(2734.819580, -1155.105225, 256.000000), Vector(1142.979614, -337.891663, 128.000000) }
			vGoOutLoc = locs[RandomInt(1, #locs)]
		end
	end

	return vGoOutLoc
end

function X.CouldBlink(vLocation)
	local blinkSlot = bot:FindItemSlot("item_blink")
	if bot:GetItemSlotType(blinkSlot) == ITEM_SLOT_TYPE_MAIN
	or (bot:GetUnitName() == "npc_dota_hero_antimage" or bot:GetUnitName() == "npc_dota_hero_queenofpain")
	then
		local blink = bot:GetItemInSlot(blinkSlot)
		if bot:GetUnitName() == "npc_dota_hero_antimage" then
			blink = bot:GetAbilityByName("antimage_blink")
		end
		if bot:GetUnitName() == "npc_dota_hero_queenofpain" then
			blink = bot:GetAbilityByName("queenofpain_blink")
		end
		if J.CanCastAbility(blink) then
			local bDist = GetUnitToLocationDistance(bot, vLocation)
			local maxBlinkLoc = J.Site.GetXUnitsTowardsLocation(bot, vLocation, 1199)
			if bDist <= 500 then
				return false
			elseif bDist < 1200 then
				bot:Action_UseAbilityOnLocation(blink, vLocation)
				return true
			elseif IsLocationPassable(maxBlinkLoc) then
				bot:Action_UseAbilityOnLocation(blink, maxBlinkLoc)
				return true
			end
		end
	end
	return false
end

function X.IsTeamMustSaveRune(nRune)
	if GetTeam() == TEAM_DIRE then
		return nRune == RUNE_BOUNTY_1
			or nRune == RUNE_POWERUP_2
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_1)
			or (DotaTime() > 10 * 60 + 45 and nRune == RUNE_BOUNTY_2)
	else
		return nRune == RUNE_BOUNTY_2
			or nRune == RUNE_POWERUP_1
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_2)
			or (DotaTime() > 10 * 60 + 45 and nRune == RUNE_BOUNTY_1)
	end
end

--------------------------------------------------------------------
-- Wisdom Rune helpers
--------------------------------------------------------------------
function X.UpdateWisdom()
	if nShrineOfWisdomTime >= 7 and nShrineOfWisdomTime % 7 == 0 and bot.rune then
		for i = 1, 5 do
			local member = GetTeamMember(i)
			if member and member == bot then
				if bot.rune.wisdom[nShrineOfWisdomTime] == nil then
					bot.rune.wisdom[nShrineOfWisdomTime] = {
						spot = {
							[TEAM_RADIANT] = { status = false, location = radiantWRLocation },
							[TEAM_DIRE] = { status = false, location = direWRLocation },
						},
						time = 0,
					}
				end
				if member.rune then member.rune.wisdom = bot.rune.wisdom end
			end

			if member and member.rune and member.rune.wisdom
			and member.rune.wisdom[nShrineOfWisdomTime]
			and bot.rune and bot.rune.wisdom
			and bot.rune.wisdom[nShrineOfWisdomTime]
			then
				for _, team in pairs({TEAM_RADIANT, TEAM_DIRE}) do
					if member.rune.wisdom[nShrineOfWisdomTime].spot[team].status == true then
						bot.rune.wisdom[nShrineOfWisdomTime].spot[team].status = true
					end
				end
			end
		end
	end
end

local nMinuteLast = 0
function X.GetCurrentWisdomTime()
	local nMinuteCurr = math.floor(DotaTime() / 60)
	if nMinuteCurr > nMinuteLast and nMinuteCurr % 7 == 0 then
		nMinuteLast = nMinuteCurr
	end
	return nMinuteLast
end

function X.GetWisdomAlly(vLocation)
	local target = nil
	local targetDistance = math.huge
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) and not J.IsDoingTormentor(member) then
			local memberDistance = GetUnitToLocationDistance(member, vLocation)
			if memberDistance < targetDistance then
				target = member
				targetDistance = memberDistance
			end
		end
	end
	return target
end

function X.GetWisdomDesire(vLocation)
	if (J.IsDefending(bot) and botActiveModeDesire > 0.7)
	or J.IsInTeamFight(bot, 1600) then
		return 0
	end

	local nDesire = 0
	local botLevel = bot:GetLevel()
	local distance = GetUnitToLocationDistance(bot, vLocation)

	if botLevel < 12 then
		nDesire = RemapValClamped(distance, 6400, 3200, 0.75, 0.95)
	elseif botLevel < 18 then
		nDesire = RemapValClamped(distance, 6400, 3200, 0.65, 0.95)
	elseif botLevel < 25 then
		nDesire = RemapValClamped(distance, 6400, 2400, 0.55, 0.95)
	elseif botLevel < 30 then
		nDesire = RemapValClamped(distance, 6400, 2400, 0.45, 0.95)
	end

	return nDesire
end

function X.GetShrineOfWisdomTeam()
	local dist1 = GetUnitToLocationDistance(bot, radiantWRLocation)
	local dist2 = GetUnitToLocationDistance(bot, direWRLocation)

	if GetTeam() == TEAM_RADIANT then
		if dist1 < dist2 then
			return TEAM_RADIANT
		else
			local hTower = GetTower(GetOpposingTeam(), TOWER_BOT_1)
			if hTower == nil or not hTower:IsAlive() or dist2 <= 1600 then
				return TEAM_DIRE
			end
		end
	elseif GetTeam() == TEAM_DIRE then
		if dist1 > dist2 then
			return TEAM_DIRE
		else
			local hTower = GetTower(GetOpposingTeam(), TOWER_TOP_1)
			if hTower == nil or not hTower:IsAlive() or dist1 <= 1600 then
				return TEAM_RADIANT
			end
		end
	end

	return nil
end
