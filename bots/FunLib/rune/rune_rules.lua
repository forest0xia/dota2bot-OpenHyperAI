local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local M = {}

local nRuneList = {
	RUNE_BOUNTY_1,
	RUNE_BOUNTY_2,
	RUNE_POWERUP_1,
	RUNE_POWERUP_2,
}

M.nRuneList = nRuneList

function M.IsHumanClaimingRune(bot, state, nRune)
	local vRuneLoc = GetRuneSpawnLocation(nRune)
	local nHumanClaimedRuneTime = state.nHumanClaimedRuneTime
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

function M.IsOwnTeamJungleBounty(nRune)
	if GetTeam() == TEAM_RADIANT then
		return nRune == RUNE_BOUNTY_2
	end
	return nRune == RUNE_BOUNTY_1
end

-- Opening 0:00 spawns 4 Bounty Runes at ALL 4 rune spots (RUNE_BOUNTY_1/2 + RUNE_POWERUP_1/2).
-- Never lock those 4 opening Bounty Runes behind Mid-only Power/Water Rune ownership!
function M.IsOpeningBountyWindow(nRune)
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
function M.GetTeamMidLaner()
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

function M.DoesMidHaveBottle(midAlly)
	if midAlly == nil or midAlly:IsNull() then return false end
	local slot = midAlly:FindItemSlot('item_bottle')
	return slot ~= nil and slot >= 0 and slot <= 8
end

function M.IsEnemyContestingRiverRuneAheadOfMid(bot, state, nRune, midAlly, viewerUnit)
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

	local nEnemyHeroes = state and state.nEnemyHeroes or nil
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

function M.IsRiverPowerSpot(nRune)
	return (nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2) and not M.IsOpeningBountyWindow(nRune)
end

-- Returns: (allowed: bool, isDenySnatch: bool)
function M.CanUnitTakeRiverRune(bot, state, hUnit, nRune)
	if not M.IsRiverPowerSpot(nRune) then
		return true, false
	end
	local midAlly = M.GetTeamMidLaner()
	if midAlly == nil or hUnit == midAlly then
		return true, false
	end
	-- Case A: Mid does not own a Bottle (never bought or already sold) -> any ally may take the rune!
	if not M.DoesMidHaveBottle(midAlly) then
		return true, false
	end
	-- Case B: Enemy is coming to contest/grab the rune AND our Mid is farther than the enemy -> deny-snatch it!
	if M.IsEnemyContestingRiverRuneAheadOfMid(bot, state, nRune, midAlly, hUnit) then
		return true, true
	end
	-- Otherwise: Mid holds a Bottle and no enemy is beating Mid to the rune -> strictly yield to Mid!
	return false, false
end

-- Valve server.dll Action_PickUpRune guard:
-- Bot VM Lua Action_PickUpRune(nRune) reads legacy GameRules->m_hPowerupRune (+0x1d00, single handle shared by
-- BOTH river spots) and m_hBountyRune_1/2 (+0x1d08/+0x1d0c), whereas GetRuneStatus reads teamData.runeInfo[].
-- Opening 0:00 river bounties, dual 2:00/4:00 water runes, and stacked jungle bounties can leave the legacy handle
-- NULL while GetRuneStatus stays RUNE_STATUS_AVAILABLE, causing bots to freeze IDLE for minutes.
-- Share an unpickable-rune blacklist per team until the next spawn cycle so nobody freezes on a broken handle.
function M.GetRuneBlacklistTable()
	if J.Role._unpickableRuneUntil == nil then
		J.Role._unpickableRuneUntil = {}
	end
	return J.Role._unpickableRuneUntil
end

function M.IsRuneBlacklisted(nRune)
	return DotaTime() < (M.GetRuneBlacklistTable()[nRune] or -100)
end

function M.MarkRuneUnpickable(nRune)
	local dt = DotaTime()
	local unlockAt
	if nRune == RUNE_POWERUP_1 or nRune == RUNE_POWERUP_2 then
		if dt < 110 then
			-- At 0:00..0:08 both river bounties share Valve's single m_hPowerupRune_1 handle; once the enemy grabs
			-- the other river spot, ours becomes pickable! Retry after 6s on 1st failure before locking to 116s.
			J.Role._openingRiverFails = J.Role._openingRiverFails or {}
			local fails = (J.Role._openingRiverFails[nRune] or 0) + 1
			J.Role._openingRiverFails[nRune] = fails
			unlockAt = (dt < 18 and fails <= 1) and (dt + 6.0) or 116
		else
			local nextEven = (math.floor(dt / 120) + 1) * 120
			unlockAt = math.max(dt + 25, nextEven - 4)
		end
	else
		-- Patch 7.38+/7.42: Bounty runes spawn every 4 minutes (240s: 0:00, 4:00, 8:00, ...)
		local nextBounty = (math.floor(dt / 240) + 1) * 240
		unlockAt = math.max(dt + 35, nextBounty + 2)
	end
	M.GetRuneBlacklistTable()[nRune] = unlockAt
end

-- Empirically verified on Patch 7.42 (build 7052): Bot VM Action_PickUpRune(RUNE_POWERUP_1/2)
-- DOES pick up 0:00 opening river Bounty Runes (Workshop HyperAI grabs 3/4 = +120g/hero at 0:00
-- using only Action_PickUpRune on {RUNE_BOUNTY_1/2, RUNE_POWERUP_1/2}!).
-- Keep rune_think.lua's 2.0s failTimeout -> MarkRuneUnpickable as safety net against any stuck handle.
function M.IsUnpickableOpeningRiverBounty(_nRune)
	return false
end

function M.IsNearRuneRespawnWindow(nRune)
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

function M.HasHumanTeammate()
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if member ~= nil and not member:IsNull() and not member:IsBot() then
			return true
		end
	end
	return false
end

return M
