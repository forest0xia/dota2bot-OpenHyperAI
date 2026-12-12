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
	RUNE_POWERUP_1,
	RUNE_POWERUP_2,
}

local botHP, botMP, botPos, botActiveMode, botActiveModeDesire, botAssignedLane
local nAllyHeroes, nEnemyHeroes

local nHumanClaimedRuneTime = {}
local fRuneHoldUntil = -100
local fRuneHoldDesire = 0

local function IsHumanClaimingRune(nRune)
	local vRuneLoc = GetRuneSpawnLocation(nRune)
	if nHumanClaimedRuneTime[nRune] and GameTime() - nHumanClaimedRuneTime[nRune] < 5 then
		return true
	end
	local myDist = GetUnitToLocationDistance(bot, vRuneLoc)
	for i = 1, #GetTeamPlayers(GetTeam()) do
		local member = GetTeamMember(i)
		if member ~= nil and member:IsAlive() and not member:IsBot() then
			local hDist = GetUnitToLocationDistance(member, vRuneLoc)
			-- Only defer if human is RIGHT on the rune (<=650u and closer), actively walking directly toward it
			-- (<=1100u, facing within 35 deg, and closer), or explicitly pinged it!
			-- (Old 2000u check blocked BOTH river runes permanently whenever a human played Mid!)
			if (hDist <= 650 and hDist <= myDist + 100)
			or (hDist <= 1100 and hDist < myDist and member:IsFacingLocation(vRuneLoc, 35)) then
				return true
			end
			local ping = member:GetMostRecentPing()
			if ping ~= nil and ping.normal_ping
			and J.GetDistance(ping.location, vRuneLoc) < 800
			and GameTime() - ping.time < 8 then
				nHumanClaimedRuneTime[nRune] = GameTime()
				return true
			end
		end
	end
	return false
end

local function IsOwnTeamJungleBounty(nRune)
	if GetTeam() == TEAM_RADIANT then
		return nRune == RUNE_BOUNTY_2
	end
	return nRune == RUNE_BOUNTY_1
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

-- Valve server.dll Action_PickUpRune guard:
-- Bot VM Lua Action_PickUpRune(nRune) reads legacy GameRules->m_hPowerupRune (+0x1d00, single handle shared by
-- BOTH river spots) and m_hBountyRune_1/2 (+0x1d08/+0x1d0c), whereas GetRuneStatus reads teamData.runeInfo[].
-- Opening 0:00 river bounties, dual 2:00/4:00 water runes, and stacked jungle bounties can leave the legacy handle
-- NULL while GetRuneStatus stays RUNE_STATUS_AVAILABLE, causing bots to freeze IDLE for minutes.
-- Share an unpickable-rune blacklist per team until the next spawn cycle so nobody freezes on a broken handle.
local function GetRuneBlacklistTable()
	if J.Role._unpickableRuneUntil == nil then
		J.Role._unpickableRuneUntil = {}
	end
	return J.Role._unpickableRuneUntil
end

local function IsRuneBlacklisted(nRune)
	return DotaTime() < (GetRuneBlacklistTable()[nRune] or -100)
end

local function MarkRuneUnpickable(nRune)
	local dt = DotaTime()
	local unlockAt
	if nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2 then
		if dt < 110 then
			-- 0:00 opening river bounty is not stored in legacy m_hPowerupRune; unlock right before 2:00 water rune
			unlockAt = 116
		else
			local nextEven = (math.floor(dt / 120) + 1) * 120
			unlockAt = math.max(dt + 25, nextEven - 4)
		end
	else
		-- Bounty runes spawn every 3 minutes (180s)
		local nextBounty = (math.floor(dt / 180) + 1) * 180
		unlockAt = math.max(dt + 35, nextBounty + 2)
	end
	GetRuneBlacklistTable()[nRune] = unlockAt
end

local function IsNearRuneRespawnWindow(nRune)
	local dt = DotaTime()
	if dt < 0 then return true end
	local m = math.floor(dt / 60)
	local s = dt % 60
	if nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2 then
		return (m % 2 == 1 and s >= 48) or (m % 2 == 0 and s <= 4)
	else
		return (m % 3 == 2 and s >= 42) or (m % 3 == 0 and s <= 4)
	end
end

--------------------------------------------------------------------
-- GetDesire  (reference structure, with local additions)
--------------------------------------------------------------------
function GetDesire()
	X.InitRune()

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
	-- This prevents bots from walking into 5-man ambushes at rune spots.
	if #nEnemyHeroes > 0 then
		if #nEnemyHeroes > #nAllyHeroes then
			activeSubMode = "none"
			return BOT_MODE_DESIRE_NONE
		end
		if bot:WasRecentlyDamagedByAnyHero(2.0) and botHP < 0.7 then
			activeSubMode = "none"
			return BOT_MODE_DESIRE_NONE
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
			if IsRuneBlacklisted(rune.location) then
				activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end

			rune.type = GetRuneType(rune.location)
			rune.status = GetRuneStatus(rune.location)
			local isOpeningBounty = IsOpeningBountyWindow(rune.location)
			local postMidEra = IsPostMidRuneCutoff()

			-- Already standing on the rune spot while it is NOT available (and not about to spawn):
			-- leave immediately instead of idling on RUNE_STATUS_UNKNOWN / RUNE_STATUS_MISSING!
			if DotaTime() >= 2
			and rune.status ~= RUNE_STATUS_AVAILABLE
			and rune.distance < 240
			and not IsNearRuneRespawnWindow(rune.location)
			then
				activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end

			-- During an active team push campaign, ONLY grab an already-spawned Power Rune right along the path (<=900u)!
			if joiningPush then
				local isPower = (rune.location == RUNE_POWERUP_1 or rune.location == RUNE_POWERUP_2)
				if not (isPower and rune.status == RUNE_STATUS_AVAILABLE and rune.distance <= 900) then
					activeSubMode = "none"
					return BOT_MODE_DESIRE_NONE
				end
			end
			-- Laning-phase discipline (after 0:00 opening bounties, up to 14:00 / Turbo 10:00):
			-- 1. Opening 0:00 4 Bounty Runes are ALWAYS free to collect.
			-- 2. 2:00..14:00 River Water/Power Runes belong to Mid by default; sidelane supports can ALSO claim
			--    them if Mid needs help, if the rune is already spawned & sitting unclaimed past :16, or if right nearby!
			-- 3. Own team's 3:00/6:00/9:00/12:00 Jungle Bounty MUST be collected promptly (prevents stacking & handle bugs!).
			-- 4. After 14:00 (Turbo 10:00), NO Mid reservation: anyone passing by grabs any spawned rune!
			if DotaTime() >= 0 and not postMidEra and J.IsInLaningPhase() then
				local isMidLaner = (botAssignedLane == LANE_MID or botPos == 2)
				local soleLaner = Strategy.IsOnlyAllyHoldingLane(bot, botAssignedLane)
				if IsMidRuneOwnershipActive(rune.location) then
					if not isMidLaner then
						local rightOnSpawned = (rune.status == RUNE_STATUS_AVAILABLE and rune.distance <= 850)
						local unclaimedAfterGrace = (rune.status == RUNE_STATUS_AVAILABLE or (minute % 2 == 0 and second >= 16))
						local midNeedsHelp = Strategy.DoesMidNeedRuneHelp()
						if not rightOnSpawned then
							if soleLaner or botPos <= 2 or (not midNeedsHelp and not unclaimedAfterGrace) then
								activeSubMode = "none"
								return BOT_MODE_DESIRE_NONE
							end
						end
					end
				elseif not isOpeningBounty or DotaTime() >= 35 then
					-- Bounty rune during active laning: never leave lane completely empty for a distant bounty
					if soleLaner and rune.distance > 1400 then
						activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
				end
			end

			activeSubMode = "rune"

			local vRuneLocation = GetRuneSpawnLocation(rune.location)
			local isOwnBounty = IsOwnTeamJungleBounty(rune.location)
			local bountySpawnWindow = (DotaTime() > 2 * 60 + 40)
				and ((minute % 3 == 2 and second >= 42) or (minute % 3 == 0 and second <= 50))
			local powerPreWindow = (DotaTime() > 105)
				and (minute % 2 == 1 and second >= 48)
			local resDesire = BOT_MODE_DESIRE_NONE

			-- Opening 0:00 4 Bounty Runes: grab promptly!
			if isOpeningBounty and rune.status == RUNE_STATUS_AVAILABLE then
				if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end
				if rune.distance <= 2800 then
					resDesire = X.GetScaledDesire(BOT_MODE_DESIRE_VERYHIGH, rune.distance, 3400)
				end
			elseif rune.location == RUNE_BOUNTY_1 or rune.location == RUNE_BOUNTY_2 then
				if rune.status == RUNE_STATUS_AVAILABLE
				and (isOpeningBounty or postMidEra or isOwnBounty or X.IsTeamMustSaveRune(rune.location) or not J.IsInLaningPhase() or rune.distance <= 1400)
				then
					if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end

					if postMidEra and rune.distance <= 2400 then
						resDesire = X.GetScaledDesire(0.90, rune.distance, 3400)
					elseif isOwnBounty and (botPos >= 4 or not J.IsInLaningPhase() or rune.distance <= 2600) then
						-- Own jungle bounty: high enough desire (0.82-0.90) from up to 5400u so supports collect on time!
						resDesire = Clamp(RemapValClamped(rune.distance, 0, 5400, 0.90, 0.80), 0.78, 0.90)
					elseif bBottle or (botPos >= 4 and not X.IsThereAllyWithBottle(vRuneLocation, 1600)) then
						resDesire = X.GetScaledDesire(0.88, rune.distance, 4200)
					else
						resDesire = X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, 3800)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN
					and rune.distance >= 240
					and bountySpawnWindow
					and ((isOwnBounty and (botPos >= 4 or not J.IsInLaningPhase()) and rune.distance <= 5400)
						or rune.distance <= nProximityRadius * 2.0)
				then
					resDesire = isOwnBounty
						and Clamp(RemapValClamped(rune.distance, 0, 5400, 0.88, 0.78), 0.76, 0.88)
						or X.GetScaledDesire(BOT_MODE_DESIRE_HIGH, rune.distance, nProximityRadius * 2.0)
				elseif rune.status == RUNE_STATUS_MISSING
					and rune.distance >= 240
					and (minute % 3 == 2 and second >= 45)
					and ((isOwnBounty and botPos >= 4 and rune.distance <= 5400)
						or rune.distance <= nProximityRadius * 1.8)
				then
					resDesire = isOwnBounty
						and Clamp(RemapValClamped(rune.distance, 0, 5400, 0.86, 0.76), 0.75, 0.86)
						or X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius * 2.5)
				end
			else
				-- Power rune / water rune
				local isMidLaner = (botAssignedLane == LANE_MID or botPos == 2)
				if rune.status == RUNE_STATUS_AVAILABLE then
					if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end

					local nRuneType = rune.type
					-- Water rune support (2:00 / 4:00)
					if nRuneType == RUNE_WATER and (bBottle or isMidLaner or botHP < 0.70 or botMP < 0.65) then
						resDesire = X.GetScaledDesire(0.91, rune.distance, 3400)
					elseif nRuneType == RUNE_WATER then
						resDesire = X.GetScaledDesire(0.84, rune.distance, 2600)
					elseif postMidEra and rune.distance <= 2600 then
						-- Post-14:00 (Turbo 10:00): anyone passing within 2600u grabs it!
						resDesire = X.GetScaledDesire(0.90, rune.distance, 3200)
					elseif bBottle or isMidLaner or (not J.IsEarlyGame() and botPos <= 3) then
						resDesire = X.GetScaledDesire(0.92, rune.distance, 4000)
					else
						resDesire = X.GetScaledDesire(0.86, rune.distance, 3200)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN and rune.distance >= 240 and DotaTime() > 108 then
					local shouldContestNow = powerPreWindow or (minute % 2 == 0 and second <= 45) or postMidEra
					if shouldContestNow and (bBottle or isMidLaner or (not J.IsEarlyGame() and botPos <= 3) or rune.distance <= 2200) then
						local baseD = (isMidLaner or bBottle) and 0.88 or 0.82
						resDesire = X.GetScaledDesire(baseD, rune.distance, 3800)
					elseif rune.distance <= nProximityRadius * 1.6 then
						resDesire = X.GetScaledDesire(BOT_MODE_DESIRE_MODERATE, rune.distance, nProximityRadius * 1.8)
					end
				elseif rune.status == RUNE_STATUS_MISSING and powerPreWindow and rune.distance <= 3200 then
					local baseD = (isMidLaner or bBottle) and 0.88 or 0.78
					resDesire = X.GetScaledDesire(baseD, rune.distance, 3400)
				end
			end

			-- Smooth commitment hysteresis (1.5s) to prevent RUNE <-> LANING / TEAM_ROAM 0.3s flickering
			local now = DotaTime()
			if resDesire >= 0.70 then
				fRuneHoldUntil = now + 1.5
				fRuneHoldDesire = resDesire
			elseif botActiveMode == BOT_MODE_RUNE and activeSubMode == "rune" and now < fRuneHoldUntil and resDesire > 0 then
				resDesire = math.max(resDesire, fRuneHoldDesire * 0.94)
			end
			return resDesire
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
	bot._pickupRuneStart = nil
	Lotus.OnEnd(bot)
end

--------------------------------------------------------------------
-- Think  (reference structure)
--------------------------------------------------------------------
local fNextMovementTime = -math.huge
function Think()
	if not bot:IsAlive() then return end
	if bot:IsInvulnerable() and bot:DistanceFromFountain() < 500 then
		bot:Action_MoveToLocation(bot:GetLocation() + RandomVector(500))
		return
	end

	if J.CanNotUseActionExceptQueue(bot) then
		return
	end

	if bot:GetCurrentActionType() == BOT_ACTION_TYPE_PICK_UP_RUNE then
		local now = DotaTime()
		if bot._pickupRuneStart == nil then
			bot._pickupRuneStart = now
		end
		-- Guard against Valve's single m_hPowerupRune handle dragging bots all the way across the river
		local targetRune = bot.rune and bot.rune.normal and bot.rune.normal.location or -1
		local driftedTooFar = (targetRune ~= -1 and GetUnitToLocationDistance(bot, GetRuneSpawnLocation(targetRune)) > 2000)
		if now - bot._pickupRuneStart > 6.5 or driftedTooFar then
			bot:Action_ClearActions(false)
			if targetRune ~= -1 then
				MarkRuneUnpickable(targetRune)
			end
			bot._pickupRuneStart = nil
			bot._runeTryRune = nil
			bot._runeTryStart = nil
		end
		return
	else
		bot._pickupRuneStart = nil
	end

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

		-- Cover our pickable jungle bounty AND river 0:00 bounty spots before the horn!
		if GetTeam() == TEAM_RADIANT then
			if botAssignedLane == LANE_BOT or botPos == 5 then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_BOUNTY_2) + RandomVector(40))
				return
			elseif botAssignedLane == LANE_MID then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_POWERUP_2) + RandomVector(50))
				return
			else
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_POWERUP_1) + RandomVector(50))
				return
			end
		else
			if botAssignedLane == LANE_TOP or botPos == 5 then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_BOUNTY_1) + RandomVector(40))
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

	-- Post-horn rune pickup (reference pattern using bot.rune state)
	if bot.rune and bot.rune.normal then
		local botAttackRange = math.min(bot:GetAttackRange() + 150, 1200)
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), botAttackRange)
		local nEnemyCreeps = bot:GetNearbyCreeps(botAttackRange, true)
		local rune = bot.rune.normal

		local vRuneLocation = GetRuneSpawnLocation(rune.location)

		if rune.status == RUNE_STATUS_AVAILABLE then
			local now = DotaTime()
			local liveDist = GetUnitToLocationDistance(bot, vRuneLocation)

			if Bottle and J.CanCastAbility(Bottle) and liveDist < 1200 then
				local nCharges = Bottle:GetCurrentCharges()
				if nCharges > 0 and (botHP ~= 1 or botMP ~= 1) then
					bot:Action_UseAbility(Bottle)
					return
				end
			end

			-- Track arrival & pickup attempt timeout: if Action_PickUpRune silently fails (NULL legacy handle
			-- in server.dll for 0:00 river bounties, dual water runes, or stacked jungle bounties), blacklist
			-- this rune for the team until the next spawn cycle instead of freezing IDLE!
			if liveDist <= 220 then
				if bot._runeTryRune ~= rune.location or bot._runeTryStart == nil or (now - (bot._runeTryLast or 0)) > 4.0 then
					bot._runeTryRune = rune.location
					bot._runeTryStart = now
				end
				bot._runeTryLast = now
				local isOpeningRiver = IsOpeningBountyWindow(rune.location)
					and (rune.location == RUNE_POWERUP_1 or rune.location == RUNE_POWERUP_2)
				local failTimeout = isOpeningRiver and 1.1 or 2.6
				if now - bot._runeTryStart >= failTimeout then
					MarkRuneUnpickable(rune.location)
					bot._runeTryRune = nil
					bot._runeTryStart = nil
					return
				end
			end

			if liveDist > 260 then
				-- Only pause to trade/CS when still far (>950u) from an available rune — never lose a rune stopping for a creep!
				if liveDist > 950 then
					for _, enemyHero in pairs(nInRangeEnemy) do
						if J.IsValidHero(enemyHero)
						and (1.5 * bot:GetEstimatedDamageToTarget(false, enemyHero, 5.0, DAMAGE_TYPE_ALL) > enemyHero:GetEstimatedDamageToTarget(true, bot, 5.0, DAMAGE_TYPE_ALL))
						and botHP > 0.35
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

				bot.rune.location = vRuneLocation
				bot:Action_MoveToLocation(vRuneLocation)
				return
			else
				bot:Action_PickUpRune(rune.location)
				return
			end
		else
			if GetUnitToLocationDistance(bot, vRuneLocation) > 800 then
				for _, enemyHero in pairs(nInRangeEnemy) do
					if J.IsValidHero(enemyHero)
					and (1.6 * bot:GetEstimatedDamageToTarget(false, enemyHero, 5.0, DAMAGE_TYPE_ALL) > enemyHero:GetEstimatedDamageToTarget(true, bot, 5.0, DAMAGE_TYPE_ALL))
					and botHP > 0.35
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

			bot.rune.location = vRuneLocation
			bot:Action_MoveToLocation(vRuneLocation)
			return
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

	local vRuneLocation = GetRuneSpawnLocation(bot.rune.normal.location)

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
		if GetUnitToLocationDistance(hUnit, vRuneLocation) <= nRadius then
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

		if X.IsTheClosestAlly(bot, vRuneLocation, rune)
		and not IsRuneBlacklisted(rune)
		and not X.IsPingedByHumanPlayer(vRuneLocation, math.huge)
		and not IsHumanClaimingRune(rune)
		and not X.IsMissing(rune)
		then
			local isPower = (rune == RUNE_POWERUP_1 or rune == RUNE_POWERUP_2)
			local isOpeningBounty = IsOpeningBountyWindow(rune)
			local postMidEra = IsPostMidRuneCutoff()
			-- Opening 0:00 4 Bounty Runes and all runes after 14:00 (Turbo 10:00) are free for any passing hero!
			local allowedForRole = (not isPower) or isOpeningBounty or postMidEra or (J.IsCore(bot) or not J.IsThereCoreNearby(1200))
			-- During laning (2:00..14:00), Power/Water Runes belong to Mid unless Mid needs help or rune sits unclaimed!
			if IsMidRuneOwnershipActive(rune) then
				local isMidLaner = (botAssignedLane == LANE_MID or botPos == 2)
				if not isMidLaner then
					local distCheck = GetUnitToLocationDistance(bot, vRuneLocation)
					local rightOnSpawned = (GetRuneStatus(rune) == RUNE_STATUS_AVAILABLE and distCheck <= 850)
					local unclaimedAfterGrace = (GetRuneStatus(rune) == RUNE_STATUS_AVAILABLE or (minute % 2 == 0 and second >= 16))
					if not rightOnSpawned then
						if botPos <= 2 or Strategy.IsOnlyAllyHoldingLane(bot, botAssignedLane) or (not Strategy.DoesMidNeedRuneHelp() and not unclaimedAfterGrace) then
							allowedForRole = false
						end
					end
				end
			end
			if allowedForRole
			then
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
	local unclaimedAfterGrace = (GetRuneStatus(nRune) == RUNE_STATUS_AVAILABLE or (minute % 2 == 0 and second >= 16))
	local isOwnLaningBounty = IsOwnTeamJungleBounty(nRune) and DotaTime() >= 150 and J.IsInLaningPhase()
	local targetAlly = hUnit
	local hPos = J.GetPosition(hUnit)
	local hPenalty = (isOwnLaningBounty and hPos < 4) and 2800 or 0
	local targetAllyScore = GetUnitToLocationDistance(hUnit, vLocation) + hPenalty

	-- During laning (2:00..14:00), Mid has ownership priority for river Power/Water Runes unless Mid is struggling,
	-- dead, or (if human) left the rune unclaimed past :16.
	if isLaningPower and not midNeedsHelp then
		local hIsMid = (hUnit:GetAssignedLane() == LANE_MID or hPos == 2)
		if hIsMid and GetUnitToLocationDistance(hUnit, vLocation) <= 2600 then
			return true
		end
	end
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) then
			-- Skip human allies here (IsHumanClaimingRune already handles active human rune claims!):
			-- otherwise a human Mid sitting in mid lane (1800u away) prevents ALL bots from picking up ignored runes!
			if member:IsBot() or member == hUnit then
				local mPos = J.GetPosition(member)
				if isLaningPower and not midNeedsHelp and not unclaimedAfterGrace then
					local mIsMid = (member:GetAssignedLane() == LANE_MID or mPos == 2)
					if mIsMid and GetUnitToLocationDistance(member, vLocation) <= 2600 then
						return member == hUnit
					end
				end
				local mPenalty = (isOwnLaningBounty and mPos < 4) and 2800 or 0
				local memberScore = GetUnitToLocationDistance(member, vLocation) + mPenalty
				if memberScore < targetAllyScore then
					targetAlly = member
					targetAllyScore = memberScore
				end
			end
		end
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
	local preSec = (nRune == RUNE_BOUNTY_1 or nRune == RUNE_BOUNTY_2) and 42 or 48
	if second < preSec and GetRuneStatus(nRune) == RUNE_STATUS_MISSING then
		return true
	end
	return false
end

function X.IsEnemyPickRune(nRune)
	local vRuneLocation = GetRuneSpawnLocation(nRune)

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
