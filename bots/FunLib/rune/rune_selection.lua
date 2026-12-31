local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local RuneRules = require(GetScriptDirectory()..'/FunLib/rune/rune_rules')

local M = {}

local pingTimeDelta = 30

--------------------------------------------------------------------
-- InitRune  (from reference — stores rune state on bot handle)
--------------------------------------------------------------------
function M.InitRune(bot)
	if bot.rune == nil then
		bot.rune = {
			normal = {
				time = 0,
				type = nil,
				location = -1,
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
function M.IsSuitableToPickRune(bot, state)
	if M.IsNearRune(bot, 550) then return true end

	local nEnemyHeroes = state.nEnemyHeroes

	if (J.IsRetreating(bot) and state.botActiveModeDesire > BOT_MODE_DESIRE_HIGH)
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

function M.IsNearRune(hUnit, nRadius)
	nRadius = nRadius or 600
	for _, rune in pairs(RuneRules.nRuneList) do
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
function M.GetBestRune(bot, state)
	state.minute = math.floor(DotaTime() / 60)
	state.second = DotaTime() % 60

	local targetRune = -1
	local targetRuneDistance = math.huge
	for _, rune in pairs(RuneRules.nRuneList) do
		local vRuneLocation = GetRuneSpawnLocation(rune)
		local isRiverRune = RuneRules.IsRiverPowerSpot(rune)
		local canTakeRiver, isDenySnatch = RuneRules.CanUnitTakeRiverRune(bot, state, bot, rune)

		if (not isRiverRune or canTakeRiver)
		and not RuneRules.IsUnpickableOpeningRiverBounty(rune)
		and M.IsTheClosestAlly(bot, state, bot, vRuneLocation, rune)
		and not RuneRules.IsRuneBlacklisted(rune)
		and not M.IsPingedByHumanPlayer(vRuneLocation, math.huge)
		and (isDenySnatch or not RuneRules.IsHumanClaimingRune(bot, state, rune))
		and not M.IsMissing(bot, state, rune)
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
function M.IsTheClosestAlly(bot, state, hUnit, vLocation, nRune)
	local isRiverRune = RuneRules.IsRiverPowerSpot(nRune)
	if isRiverRune then
		local allowed, isDenySnatch = RuneRules.CanUnitTakeRiverRune(bot, state, hUnit, nRune)
		if not allowed then
			return false
		end
		local midAlly = RuneRules.GetTeamMidLaner()
		-- When Mid owns a Bottle and no enemy is contesting ahead of Mid, Mid exclusively owns river runes!
		if midAlly ~= nil and RuneRules.DoesMidHaveBottle(midAlly) and not isDenySnatch then
			return hUnit == midAlly
		end
	end

	local isOwnLaningBounty = RuneRules.IsOwnTeamJungleBounty(nRune) and DotaTime() >= 210 and J.IsInLaningPhase()
	local targetAlly = hUnit
	local hPos = J.GetPosition(hUnit)
	local hPenalty = (isOwnLaningBounty and hPos < 4) and 2800 or 0
	local targetAllyScore = GetUnitToLocationDistance(hUnit, vLocation) + hPenalty

	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) then
			-- Skip human allies here (IsHumanClaimingRune + CanUnitTakeRiverRune already handle human claims & Mid Bottle!)
			if member:IsBot() or member == hUnit then
				local memberAllowed = (not isRiverRune) or RuneRules.CanUnitTakeRiverRune(bot, state, member, nRune)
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

function M.IsThereAllyWithBottle(bot, vLocation, nRadius)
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

function M.IsTherePosition(bot, nPos, nRuneLoc, nRadius)
	if type(nRuneLoc) ~= 'number' or nRuneLoc < 0 then return false end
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
function M.IsPingedByHumanPlayer(vLocation, nRadius)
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

function M.IsPowerRune(nRuneLoc)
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

function M.IsMissing(bot, state, nRune)
	-- Exit immediately once a 0:00 opening jungle bounty was seen available and consumed.
	if DotaTime() >= 0 and DotaTime() <= 4.0
	and bot._openingBountySeenAvail ~= nil
	and bot._openingBountySeenAvail[nRune] == true
	and GetRuneStatus(nRune) == RUNE_STATUS_MISSING then
		return true
	end
	-- Never treat a rune as missing during the 0:00 horn spawn grace or active respawn arrival window!
	if DotaTime() <= 2.4 or RuneRules.IsNearRuneRespawnWindow(nRune) then
		return false
	end
	local preSec = (nRune == RUNE_BOUNTY_1 or nRune == RUNE_BOUNTY_2) and 42 or 48
	if state.second < preSec and GetRuneStatus(nRune) == RUNE_STATUS_MISSING then
		return true
	end
	return false
end

function M.IsEnemyPickRune(bot, state, nRune)
	if type(nRune) ~= 'number' or nRune < 0 then return false end
	local vRuneLocation = GetRuneSpawnLocation(nRune)

	if GetUnitToLocationDistance(bot, vRuneLocation) < 600 then return false end

	for _, enemy in pairs(state.nEnemyHeroes) do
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

function M.IsUnitAroundLocation(vLoc, nRadius)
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

function M.GetScaledDesire(bot, nBase, nCurrDist, nMaxDist)
	-- Keep passing-by rune desire competitive against FARM/ROAM/WARD while capping very distant late-game detours
	local maxDesire = 0.92
	if nCurrDist > 2400 and (J.IsLateGame() or J.GetDistanceFromEnemyFountain(bot) < 5000) then
		maxDesire = 0.74
	elseif nCurrDist > 1200 then
		maxDesire = 0.88
	end
	local hp = J.GetHP(bot)
	local resDesire = Clamp(nBase * RemapValClamped(nCurrDist, 0, nMaxDist, 1, 0.72), 0, maxDesire)
	-- Only damp rune desire at 20-40% HP when enemies are actually close (<=1050u); when safe & low-HP,
	-- grabbing an uncontested Water/Power Rune IS the hero's lifesaving sustain!
	local enemiesNear = #(bot:GetNearbyHeroes(1050, true, BOT_MODE_NONE) or {})
	if hp < 0.20 or (hp < 0.40 and enemiesNear >= 1) then
		resDesire = RemapValClamped(hp, 0, 0.50, 0, resDesire)
	end
	return resDesire
end

function M.GetGoOutLocation(state)
	if state.vGoOutLoc then return state.vGoOutLoc end

	local botPos = state.botPos
	if GetTeam() == TEAM_RADIANT then
		if botPos == 1 or botPos == 5 then
			local locs = { Vector(526.370239, -3893.405762, 256.000000), Vector(1999.415894, -4838.790039, 256.000000) }
			state.vGoOutLoc = locs[RandomInt(1, #locs)]
		elseif botPos == 2 or botPos == 3 or botPos == 4 then
			local locs = { Vector(-3456.702637, 649.725403, 256.000000), Vector(-1945.830322, 60.404663, 128.000000) }
			state.vGoOutLoc = locs[RandomInt(1, #locs)]
		end
	elseif GetTeam() == TEAM_DIRE then
		if botPos == 1 or botPos == 5 then
			local locs = { Vector(-1051.021973, 3384.059082, 256.000000), Vector(-2415.422119, 4641.448242, 256.000000) }
			state.vGoOutLoc = locs[RandomInt(1, #locs)]
		elseif botPos == 2 or botPos == 3 or botPos == 4 then
			local locs = { Vector(2734.819580, -1155.105225, 256.000000), Vector(1142.979614, -337.891663, 128.000000) }
			state.vGoOutLoc = locs[RandomInt(1, #locs)]
		end
	end

	return state.vGoOutLoc
end

function M.CouldBlink(bot, vLocation)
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

function M.IsTeamMustSaveRune(nRune)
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

return M
