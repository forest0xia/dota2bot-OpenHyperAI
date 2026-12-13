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

-- River Power/Water Rune ownership rule:
-- Yielding river runes (RUNE_POWERUP_1/2) to Mid IS expected whenever Mid owns a Bottle.
-- Non-Mid allies may ONLY take a river rune in TWO exact situations:
--   Case A: Mid does NOT own a Bottle at all (not bought yet OR already sold; main/backpack slots 0..8).
--   Case B: An enemy hero is coming to contest/grab the rune AND our Mid is farther from the rune than that enemy
--           (so our non-Mid ally snatches/denies it before the enemy can take it).
local function GetTeamMidLaner()
	local pos2Fallback = nil
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if member ~= nil and not member:IsNull() and member:IsHero() then
			if member:GetAssignedLane() == LANE_MID then
				return member
			end
			if pos2Fallback == nil and J.GetPosition(member) == 2 then
				pos2Fallback = member
			end
		end
	end
	return pos2Fallback
end

local function DoesMidHaveBottle(midAlly)
	if midAlly == nil or midAlly:IsNull() then return false end
	local slot = midAlly:FindItemSlot('item_bottle')
	return slot ~= nil and slot >= 0 and slot <= 8
end

local function IsEnemyContestingRiverRuneAheadOfMid(nRune, midAlly, viewerUnit)
	local vRuneLoc = GetRuneSpawnLocation(nRune)
	local unit = viewerUnit or bot
	local myDist = GetUnitToLocationDistance(unit, vRuneLoc)
	local midDist = math.huge
	if midAlly ~= nil and not midAlly:IsNull() and midAlly:IsAlive() then
		midDist = GetUnitToLocationDistance(midAlly, vRuneLoc)
	end

	local checkedPids = {}
	local function checkEnemyUnit(enemy)
		if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
			local pid = enemy:GetPlayerID()
			if pid ~= nil then checkedPids[pid] = true end
			local eDist = GetUnitToLocationDistance(enemy, vRuneLoc)
			local enemyContesting = eDist <= 1800 and (
				eDist <= 750
				or enemy:IsFacingLocation(vRuneLoc, 50)
				or (not enemy:IsBot() and eDist <= 1300)
			)
			if enemyContesting and midDist > eDist + 60 and myDist <= 2200 and myDist <= eDist + 260 then
				return true
			end
		end
		return false
	end

	for _, enemy in pairs(nEnemyHeroes or {}) do
		if checkEnemyUnit(enemy) then return true end
	end
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
		if checkEnemyUnit(enemy) then return true end
	end
	-- Also check fresh last-seen info (<=2.5s) in case enemy stepped into river fog right next to rune
	for _, pid in pairs(GetTeamPlayers(GetOpposingTeam()) or {}) do
		if not checkedPids[pid] and IsHeroAlive(pid) then
			local info = GetHeroLastSeenInfo(pid)
			local dInfo = info and info[1] or nil
			if dInfo ~= nil and dInfo.location ~= nil and (dInfo.time_since_seen or 99) <= 2.5 then
				local eDist = J.GetDistance(dInfo.location, vRuneLoc)
				if eDist <= 1100 and midDist > eDist + 60 and myDist <= 2000 and myDist <= eDist + 220 then
					return true
				end
			end
		end
	end
	return false
end

local function IsRiverPowerSpot(nRune)
	return (nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2) and not IsOpeningBountyWindow(nRune)
end

-- Returns: (allowed: bool, isDenySnatch: bool)
local function CanUnitTakeRiverRune(hUnit, nRune)
	if not IsRiverPowerSpot(nRune) then
		return true, false
	end
	local midAlly = GetTeamMidLaner()
	if midAlly == nil or hUnit == midAlly then
		return true, false
	end
	-- Case A: Mid does not own a Bottle (never bought or already sold) -> any ally may take the rune!
	if not DoesMidHaveBottle(midAlly) then
		return true, false
	end
	-- Case B: Enemy is coming to contest/grab the rune AND our Mid is farther than the enemy -> deny-snatch it!
	if IsEnemyContestingRiverRuneAheadOfMid(nRune, midAlly, hUnit) then
		return true, true
	end
	-- Otherwise: Mid holds a Bottle and no enemy is beating Mid to the rune -> strictly yield to Mid!
	return false, false
end

X.GetTeamMidLaner = GetTeamMidLaner
X.DoesMidHaveBottle = DoesMidHaveBottle
X.IsEnemyContestingRiverRuneAheadOfMid = IsEnemyContestingRiverRuneAheadOfMid
X.CanUnitTakeRiverRune = CanUnitTakeRiverRune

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
			-- 0:00 opening river bounty is stored in m_hBountyRune_3/4 (not m_hPowerupRune_1); unlock right before 2:00 water rune
			unlockAt = 116
		else
			local nextEven = (math.floor(dt / 120) + 1) * 120
			unlockAt = math.max(dt + 25, nextEven - 4)
		end
	else
		-- Patch 7.38+/7.42: Bounty runes spawn every 4 minutes (240s: 0:00, 4:00, 8:00, ...)
		local nextBounty = (math.floor(dt / 240) + 1) * 240
		unlockAt = math.max(dt + 35, nextBounty + 2)
	end
	GetRuneBlacklistTable()[nRune] = unlockAt
end

-- Valve server.dll hard limitation (verified in 7.42 server.dll @ 0x201ae29, 0x2c01ae4, 0x1f8ed50):
-- At 0:00, river bounties are stored in m_hBountyRune_3/4 (+0x1d10/+0x1d14) while m_hPowerupRune_1 (+0x1d00)
-- stays INVALID_EHANDLE and Action_PickUpRune rejects nRuneLoc >= teamData->runeInfo.Count() (4).
-- Bots CAN pick up 0:00 jungle bounties (RUNE_BOUNTY_1/2), but CANNOT pick up 0:00 river bounties via Bot VM API.
-- Skip 0:00 river bounty pickup attempts post-horn so bots never stall or miss wave 1 chasing an unpickable handle.
local function IsUnpickableOpeningRiverBounty(nRune)
	local dt = DotaTime()
	return (nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2) and dt >= 0 and dt < 105
end

local function IsNearRuneRespawnWindow(nRune)
	local dt = DotaTime()
	if dt < 0 then return true end
	local m = math.floor(dt / 60)
	local s = dt % 60
	if nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2 then
		return (m % 2 == 1 and s >= 48) or (m % 2 == 0 and s <= 4)
	else
		-- Patch 7.38+/7.42: Bounty runes spawn every 4 minutes (0:00, 4:00, 8:00, ...)
		return (m % 4 == 3 and s >= 42) or (m % 4 == 0 and s <= 4)
	end
end

local function HasHumanTeammate()
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if member ~= nil and not member:IsNull() and not member:IsBot() then
			return true
		end
	end
	return false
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
						local wisdomDesire = X.GetWisdomDesire(vLocation)
						if wisdomDesire > 0 then
							activeSubMode = "wisdom"
							return wisdomDesire
						end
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
			if IsRuneBlacklisted(rune.location) or IsUnpickableOpeningRiverBounty(rune.location) then
				activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end

			rune.type = GetRuneType(rune.location)
			rune.status = GetRuneStatus(rune.location)
			local isOpeningBounty = IsOpeningBountyWindow(rune.location)
			if isOpeningBounty and DotaTime() >= 0 and rune.status == RUNE_STATUS_AVAILABLE then
				bot._openingBountySeenAvail = bot._openingBountySeenAvail or {}
				bot._openingBountySeenAvail[rune.location] = true
			end
			local openingAlreadyConsumed = isOpeningBounty
				and DotaTime() >= 0
				and rune.status == RUNE_STATUS_MISSING
				and bot._openingBountySeenAvail ~= nil
				and bot._openingBountySeenAvail[rune.location] == true
			if openingAlreadyConsumed then
				activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end
			local isRiverRune = IsRiverPowerSpot(rune.location)
			local canTakeRiver, isDenySnatch = CanUnitTakeRiverRune(bot, rune.location)
			local postLaning = not J.IsInLaningPhase()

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

			-- During an active team push campaign, grab an already-spawned (or unspotted along-the-way)
			-- Power Rune right along our path (<=950u) when safe and allowed by Mid Bottle rule!
			if joiningPush then
				local pushRuneOk = isRiverRune and canTakeRiver and rune.distance <= 950
					and (rune.status == RUNE_STATUS_AVAILABLE or (rune.status == RUNE_STATUS_UNKNOWN and #nEnemyHeroes == 0))
				if not pushRuneOk then
					activeSubMode = "none"
					return BOT_MODE_DESIRE_NONE
				end
			end

			-- Strict Mid river-rune ownership (all game while Mid holds a Bottle):
			-- Yield river runes to Mid unless Mid has no Bottle (never bought / sold) OR enemy is contesting ahead of Mid!
			if isRiverRune and not canTakeRiver then
				activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end

			-- Laning-phase lane-holding discipline (after 0:00 opening bounties):
			-- Never leave a lane completely empty for a distant rune unless actively deny-snatching a nearby river rune!
			if DotaTime() >= 35 and J.IsInLaningPhase() then
				local midAlly = GetTeamMidLaner()
				local isMidLaner = (bot == midAlly or botAssignedLane == LANE_MID or botPos == 2)
				local soleLaner = Strategy.IsOnlyAllyHoldingLane(bot, botAssignedLane)
				if isRiverRune then
					if not isMidLaner and soleLaner and not (isDenySnatch and rune.distance <= 1400) and rune.distance > 1400 then
						activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
				elseif not isOpeningBounty then
					if soleLaner and rune.distance > 1400 then
						activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
				end
			end

			activeSubMode = "rune"

			local vRuneLocation = GetRuneSpawnLocation(rune.location)
			local isOwnBounty = IsOwnTeamJungleBounty(rune.location)
			local nearRespawn = IsNearRuneRespawnWindow(rune.location)
			local canMoveOrHold = (rune.distance >= 240 or nearRespawn)
			-- Patch 7.38+/7.42: Bounty runes spawn every 4 minutes (0:00, 4:00, 8:00, ...)
			local bountySpawnWindow = (DotaTime() > 3 * 60 + 40)
				and ((minute % 4 == 3 and second >= 42) or (minute % 4 == 0 and second <= 50))
			local powerPreWindow = (DotaTime() > 105)
				and ((minute % 2 == 1 and second >= 48) or (minute % 2 == 0 and second <= 3))
			local resDesire = BOT_MODE_DESIRE_NONE

			-- Opening 0:00 Jungle Bounty Runes (RUNE_BOUNTY_1/2): hold briefly until horn spawn & grab immediately,
			-- then exit cleanly the instant it is consumed instead of idling until 00:04!
			if isOpeningBounty and rune.status == RUNE_STATUS_AVAILABLE then
				if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end
				if rune.distance <= 2800 then
					resDesire = X.GetScaledDesire(BOT_MODE_DESIRE_VERYHIGH, rune.distance, 3400)
				end
			elseif isOpeningBounty and DotaTime() >= 0 and DotaTime() <= 2.2
			and (rune.location == RUNE_BOUNTY_1 or rune.location == RUNE_BOUNTY_2)
			and rune.distance <= 800 then
				resDesire = 0.90
			elseif rune.location == RUNE_BOUNTY_1 or rune.location == RUNE_BOUNTY_2 then
				if rune.status == RUNE_STATUS_AVAILABLE
				and (isOpeningBounty or postLaning or isOwnBounty or X.IsTeamMustSaveRune(rune.location) or rune.distance <= 1400)
				then
					if X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end

					if postLaning and rune.distance <= 2600 then
						resDesire = X.GetScaledDesire(0.92, rune.distance, 3600)
					elseif isOwnBounty and (botPos >= 4 or postLaning or rune.distance <= 2600) then
						-- Own jungle bounty: high enough desire (0.82-0.91) from up to 5400u so supports collect on time!
						resDesire = Clamp(RemapValClamped(rune.distance, 0, 5400, 0.91, 0.80), 0.78, 0.91)
					elseif bBottle or (botPos >= 4 and not X.IsThereAllyWithBottle(vRuneLocation, 1600)) then
						resDesire = X.GetScaledDesire(0.90, rune.distance, 4200)
					else
						resDesire = X.GetScaledDesire(0.84, rune.distance, 3800)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN
					and canMoveOrHold
					and DotaTime() >= 222
				then
					-- Collect during 4-min respawn window (up to 5400u for own jungle) OR check missed fogged bounties
					-- sitting uncollected in our jungle/nearby so they NEVER sit in fog and stack!
					if bountySpawnWindow
					and ((isOwnBounty and (botPos >= 4 or postLaning) and rune.distance <= 5400)
						or rune.distance <= nProximityRadius * 2.0)
					then
						resDesire = isOwnBounty
							and Clamp(RemapValClamped(rune.distance, 0, 5400, 0.90, 0.79), 0.78, 0.90)
							or X.GetScaledDesire(0.84, rune.distance, nProximityRadius * 2.2)
					elseif DotaTime() >= 240
					and ((isOwnBounty and (botPos >= 4 or postLaning) and rune.distance <= 5400)
						or rune.distance <= 2400)
					then
						resDesire = isOwnBounty
							and Clamp(RemapValClamped(rune.distance, 0, 5400, 0.88, 0.78), 0.77, 0.88)
							or X.GetScaledDesire(0.82, rune.distance, 2600)
					end
				elseif rune.status == RUNE_STATUS_MISSING
					and canMoveOrHold
					and ((minute % 4 == 3 and second >= 42) or (minute % 4 == 0 and second <= 3))
					and ((isOwnBounty and (botPos >= 4 or postLaning) and rune.distance <= 5400)
						or rune.distance <= nProximityRadius * 1.8)
				then
					resDesire = isOwnBounty
						and Clamp(RemapValClamped(rune.distance, 0, 5400, 0.89, 0.78), 0.77, 0.89)
						or X.GetScaledDesire(0.80, rune.distance, nProximityRadius * 2.4)
				end
			else
				-- Power rune / water rune
				local midAlly = GetTeamMidLaner()
				local isMidLaner = (bot == midAlly or botAssignedLane == LANE_MID or botPos == 2)
				if rune.status == RUNE_STATUS_AVAILABLE then
					-- When actively deny-snatching a rune from an enemy who beats our Mid, do NOT yield to IsEnemyPickRune!
					if not isDenySnatch and X.IsEnemyPickRune(rune.location) then return BOT_MODE_DESIRE_NONE end

					local nRuneType = rune.type
					if isDenySnatch then
						resDesire = X.GetScaledDesire(0.92, rune.distance, 2600)
					elseif nRuneType == RUNE_WATER and (bBottle or isMidLaner or botHP < 0.70 or botMP < 0.65) then
						resDesire = X.GetScaledDesire(0.91, rune.distance, 3400)
					elseif nRuneType == RUNE_WATER then
						resDesire = X.GetScaledDesire(0.86, rune.distance, 2600)
					elseif bBottle or isMidLaner or (postLaning and rune.distance <= 2800) then
						resDesire = X.GetScaledDesire(0.92, rune.distance, 4000)
					else
						resDesire = X.GetScaledDesire(0.88, rune.distance, 3400)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN and canMoveOrHold and DotaTime() > 108 then
					local shouldContestNow = isDenySnatch or powerPreWindow or (minute % 2 == 0 and second <= 55) or postLaning
					if shouldContestNow and (isDenySnatch or bBottle or isMidLaner or postLaning or rune.distance <= 2600) then
						local baseD = (isDenySnatch or isMidLaner or bBottle) and 0.90 or 0.85
						resDesire = X.GetScaledDesire(baseD, rune.distance, 3800)
					elseif rune.distance <= 2400 then
						resDesire = X.GetScaledDesire(0.82, rune.distance, 2800)
					end
				elseif rune.status == RUNE_STATUS_MISSING and canMoveOrHold and powerPreWindow and rune.distance <= 3200 then
					local baseD = (isDenySnatch or isMidLaner or bBottle) and 0.90 or 0.82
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
		-- Guard against Valve's single m_hPowerupRune_1 handle dragging bots across the river toward the OTHER spot!
		-- We only issue Action_PickUpRune when liveDist <= 260u, so walking > 480u away proves wrong handle immediately.
		local targetRune = bot.rune and bot.rune.normal and bot.rune.normal.location or -1
		local driftedTooFar = (targetRune ~= -1 and GetUnitToLocationDistance(bot, GetRuneSpawnLocation(targetRune)) > 480)
		if now - bot._pickupRuneStart > 3.0 or driftedTooFar then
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

		-- Cover our pickable 0:00 jungle bounty (RUNE_BOUNTY_1/2) right until the horn!
		-- For 0:00 river bounties (unpickable by Bot VM due to server.dll m_hBountyRune_3/4 gap):
		-- if a human teammate is on our team, escort/contest the river spot until -1s;
		-- otherwise head to lane by -4s so Mid/offlane arrive cleanly for Wave 1 instead of wasting time.
		local hasHuman = HasHumanTeammate()
		if GetTeam() == TEAM_RADIANT then
			if botAssignedLane == LANE_BOT or botPos == 5 then
				bot:Action_MoveToLocation(GetRuneSpawnLocation(RUNE_BOUNTY_2) + RandomVector(40))
				return
			elseif not hasHuman and DotaTime() >= -4 then
				bot:Action_MoveToLocation(GetLaneFrontLocation(GetTeam(), botAssignedLane or bot:GetAssignedLane(), -450))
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
			elseif not hasHuman and DotaTime() >= -4 then
				bot:Action_MoveToLocation(GetLaneFrontLocation(GetTeam(), botAssignedLane or bot:GetAssignedLane(), -450))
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
		local isRiverRune = IsRiverPowerSpot(rune)
		local canTakeRiver, isDenySnatch = CanUnitTakeRiverRune(bot, rune)

		if (not isRiverRune or canTakeRiver)
		and not IsUnpickableOpeningRiverBounty(rune)
		and X.IsTheClosestAlly(bot, vRuneLocation, rune)
		and not IsRuneBlacklisted(rune)
		and not X.IsPingedByHumanPlayer(vRuneLocation, math.huge)
		and (isDenySnatch or not IsHumanClaimingRune(rune))
		and not X.IsMissing(rune)
		then
			local allowedForRole = true
			if isRiverRune and not isDenySnatch and not J.IsCore(bot) and J.IsThereCoreNearby(1200) then
				-- Even when Mid has no Bottle, let a nearby ally core take a Power Rune unless we are deny-snatching!
				allowedForRole = false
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
-- IsTheClosestAlly  (reference version — pure distance + Bottle Mid rule)
--------------------------------------------------------------------
function X.IsTheClosestAlly(hUnit, vLocation, nRune)
	local isRiverRune = IsRiverPowerSpot(nRune)
	if isRiverRune then
		local allowed, isDenySnatch = CanUnitTakeRiverRune(hUnit, nRune)
		if not allowed then
			return false
		end
		local midAlly = GetTeamMidLaner()
		-- When Mid owns a Bottle and no enemy is contesting ahead of Mid, Mid exclusively owns river runes!
		if midAlly ~= nil and DoesMidHaveBottle(midAlly) and not isDenySnatch then
			return hUnit == midAlly
		end
	end

	local isOwnLaningBounty = IsOwnTeamJungleBounty(nRune) and DotaTime() >= 210 and J.IsInLaningPhase()
	local targetAlly = hUnit
	local hPos = J.GetPosition(hUnit)
	local hPenalty = (isOwnLaningBounty and hPos < 4) and 2800 or 0
	local targetAllyScore = GetUnitToLocationDistance(hUnit, vLocation) + hPenalty

	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) then
			-- Skip human allies here (IsHumanClaimingRune + CanUnitTakeRiverRune already handle human claims & Mid Bottle!)
			if member:IsBot() or member == hUnit then
				local memberAllowed = (not isRiverRune) or CanUnitTakeRiverRune(member, nRune)
				if memberAllowed then
					local mPos = J.GetPosition(member)
					local mPenalty = (isOwnLaningBounty and mPos < 4) and 2800 or 0
					local memberScore = GetUnitToLocationDistance(member, vLocation) + mPenalty
					if memberScore < targetAllyScore then
						targetAlly = member
						targetAllyScore = memberScore
					end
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
	-- Exit immediately once a 0:00 opening jungle bounty was seen available and consumed.
	if DotaTime() >= 0 and DotaTime() <= 4.0
	and bot._openingBountySeenAvail ~= nil
	and bot._openingBountySeenAvail[nRune] == true
	and GetRuneStatus(nRune) == RUNE_STATUS_MISSING then
		return true
	end
	-- Never treat a rune as missing during the 0:00 horn spawn grace or active respawn arrival window!
	if (DotaTime() <= 2.2 and (nRune == RUNE_BOUNTY_1 or nRune == RUNE_BOUNTY_2)) or IsNearRuneRespawnWindow(nRune) then
		return false
	end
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
	-- Keep passing-by rune desire competitive against FARM/ROAM/WARD while capping very distant late-game detours
	local maxDesire = 0.92
	if nCurrDist > 2400 and (J.IsLateGame() or J.GetDistanceFromEnemyFountain(bot) < 5000) then
		maxDesire = 0.74
	elseif nCurrDist > 1200 then
		maxDesire = 0.88
	end
	local hp = J.GetHP(bot)
	local resDesire = Clamp(nBase * RemapValClamped(nCurrDist, 0, nMaxDist, 1, 0.72), 0, maxDesire)
	if hp < 0.40 then
		resDesire = RemapValClamped(hp, 0, 0.50, 0, resDesire)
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
	local enemyBountyTime = J.IsModeTurbo() and (6 * 60 + 45) or (10 * 60 + 45)
	if GetTeam() == TEAM_DIRE then
		return nRune == RUNE_BOUNTY_1
			or nRune == RUNE_POWERUP_2
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_1)
			or (DotaTime() > enemyBountyTime and nRune == RUNE_BOUNTY_2)
	else
		return nRune == RUNE_BOUNTY_2
			or nRune == RUNE_POWERUP_1
			or (DotaTime() > 1 * 60 + 45 and nRune == RUNE_POWERUP_2)
			or (DotaTime() > enemyBountyTime and nRune == RUNE_BOUNTY_1)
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
	-- Patch 7.42 server.dll: dota_xp_fountain_activation_interval = 420s (7:00) in BOTH Normal & Turbo (2x XP in Turbo).
	-- Compute floor(dt / 420) * 7 directly so skipping an exact minute tick can never miss a 7-min cycle!
	local dt = DotaTime()
	if dt < 420 then
		return 0
	end
	local curSlot = math.floor(dt / 420) * 7
	if curSlot > nMinuteLast then
		nMinuteLast = curSlot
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

	-- Don't walk away from a rune right at our feet (<=750u) that is already available or spawning in seconds!
	for _, r in pairs(nRuneList) do
		if not IsRuneBlacklisted(r) and not IsUnpickableOpeningRiverBounty(r) then
			if GetUnitToLocationDistance(bot, GetRuneSpawnLocation(r)) <= 750 then
				local st = GetRuneStatus(r)
				if st == RUNE_STATUS_AVAILABLE or IsNearRuneRespawnWindow(r) then
					return 0
				end
			end
		end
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
