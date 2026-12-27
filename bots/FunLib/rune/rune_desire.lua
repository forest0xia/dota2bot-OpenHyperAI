local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local Lotus = require(GetScriptDirectory()..'/FunLib/aba_lotus')
local RuneRules = require(GetScriptDirectory()..'/FunLib/rune/rune_rules')
local RuneSelection = require(GetScriptDirectory()..'/FunLib/rune/rune_selection')
local RuneWisdom = require(GetScriptDirectory()..'/FunLib/rune/rune_wisdom')

local M = {}

--------------------------------------------------------------------
-- GetDesire  (reference structure, with local additions)
--------------------------------------------------------------------
function M.GetDesire(bot, state, deps)
	local strategy = (deps and deps.strategy) or Strategy
	local lotus = (deps and deps.lotus) or Lotus
	local rules = (deps and deps.rules) or RuneRules
	local selection = (deps and deps.selection) or RuneSelection
	local wisdomMod = (deps and deps.wisdom) or RuneWisdom

	selection.InitRune(bot)

	local bBottle = bot:FindItemSlot('item_bottle') >= 0
	local botHP = J.GetHP(bot)
	local botMP = J.GetMP(bot)
	local botPos = J.GetPosition(bot)
	local botActiveMode = bot:GetActiveMode()
	local botActiveModeDesire = bot:GetActiveModeDesire()
	local botAssignedLane = bot:GetAssignedLane()
	local nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	state.bBottle = bBottle
	state.botHP = botHP
	state.botMP = botMP
	state.botPos = botPos
	state.botActiveMode = botActiveMode
	state.botActiveModeDesire = botActiveModeDesire
	state.botAssignedLane = botAssignedLane
	state.nAllyHeroes = nAllyHeroes
	state.nEnemyHeroes = nEnemyHeroes

	if bot:IsInvulnerable() and botHP > 0.9 and bot:DistanceFromFountain() < 500 then
		state.activeSubMode = "rune"
		return BOT_MODE_DESIRE_ABSOLUTE
	end

	-- Yield completely during Tormentor / Roshan commitments
	if strategy.GetTormentorLockLevel() ~= "none" or strategy.IsRoshanCommitted() then
		state.activeSubMode = "none"
		lotus.OnEnd(bot)
		return BOT_MODE_DESIRE_NONE
	end

	local joiningPush = strategy.ShouldJoinPushCampaign(bot)

	-- Drop rune desire when outnumbered or taking damage so attack/retreat can take over.
	-- This prevents bots from walking into 5-man ambushes at rune spots.
	if #nEnemyHeroes > 0 then
		if #nEnemyHeroes > #nAllyHeroes then
			state.activeSubMode = "none"
			return BOT_MODE_DESIRE_NONE
		end
		if bot:WasRecentlyDamagedByAnyHero(2.0) and botHP < 0.7 then
			state.activeSubMode = "none"
			return BOT_MODE_DESIRE_NONE
		end
	end

	-- Wisdom Rune (skip during active team push campaign so nobody splits off)
	if not joiningPush and bot:GetLevel() < 30 then
		state.nShrineOfWisdomTime = wisdomMod.GetCurrentWisdomTime(state)
		wisdomMod.UpdateWisdom(bot, state)

		if  DotaTime() >= 7 * 60
		and not J.IsMeepoClone(bot)
		and not bot:HasModifier('modifier_arc_warden_tempest_double')
		and bot.rune and bot.rune.wisdom and bot.rune.wisdom[state.nShrineOfWisdomTime]
		then
			local wisdom = bot.rune.wisdom[state.nShrineOfWisdomTime]

			if DotaTime() < wisdom.time + 3.5 then
				if not bot:WasRecentlyDamagedByAnyHero(3.0) then
					state.activeSubMode = "wisdom"
					return BOT_MODE_DESIRE_ABSOLUTE
				end
			end

			local nEnemyTowers = bot:GetNearbyTowers(700, true)
			local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
			if (#nEnemyTowers > 0 and bot:WasRecentlyDamagedByTower(1.0) and botHP < 0.3)
			or (#nInRangeEnemy > 0 and not J.IsRealInvisible(bot))
			then
				state.activeSubMode = "none"
				return 0
			end

			state.nShrineOfWisdomTeam = wisdomMod.GetShrineOfWisdomTeam(bot)
			if state.nShrineOfWisdomTeam then
				local bChecked  = wisdom.spot[state.nShrineOfWisdomTeam].status
				local vLocation = wisdom.spot[state.nShrineOfWisdomTeam].location
				if bChecked == false then
					if bot == wisdomMod.GetWisdomAlly(vLocation) then
						local wisdomDesire = wisdomMod.GetWisdomDesire(bot, state, vLocation, rules)
						if wisdomDesire > 0 then
							state.activeSubMode = "wisdom"
							return wisdomDesire
						end
					end
				end
			end
		end
	end

	-- Patch 7.42 Lotus Pool (passive 350u capture; Dota 2 does NOT script-load slot 30!)
	if not joiningPush then
		local lotusDesire, lotusReason = lotus.GetDesire(bot)
		if lotusDesire > 0 then
			state.activeSubMode = "lotus"
			bot._runeReason = lotusReason
			return lotusDesire
		end
	else
		lotus.OnEnd(bot)
	end

	-- Don't leave high ground push or ancient defense for runes (local addition)
	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		state.activeSubMode = "none"
		return BOT_MODE_DESIRE_NONE
	end
	local enemiesAtAncient = J.Utils.CountEnemyHeroesNear(GetAncient(GetTeam()):GetLocation(), 3200)
	if enemiesAtAncient >= 1 then
		state.activeSubMode = "none"
		return BOT_MODE_DESIRE_NONE
	end

	-- Core rune logic using bot.rune state (reference pattern)
	if bot.rune and bot.rune.normal then
		local nProximityRadius = 1600
		local rune = bot.rune.normal

		rune.location, rune.distance = selection.GetBestRune(bot, state)

		-- Pre-game: move toward opening 0:00 bounty runes with high enough desire to hold position until horn
		if DotaTime() < 0 and not bot:WasRecentlyDamagedByAnyHero(10.0) then
			state.activeSubMode = "rune"
			return BOT_MODE_DESIRE_HIGH
		end

		if rune.location ~= -1 then
			if rules.IsRuneBlacklisted(rune.location) or rules.IsUnpickableOpeningRiverBounty(rune.location) then
				state.activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end

			rune.type = GetRuneType(rune.location)
			rune.status = GetRuneStatus(rune.location)
			local isOpeningBounty = rules.IsOpeningBountyWindow(rune.location)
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
				state.activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end
			local isRiverRune = rules.IsRiverPowerSpot(rune.location)
			local canTakeRiver, isDenySnatch = rules.CanUnitTakeRiverRune(bot, state, bot, rune.location)
			local postLaning = not J.IsInLaningPhase()

			-- Already standing on the rune spot while it is NOT available (and not about to spawn):
			-- leave immediately instead of idling on RUNE_STATUS_UNKNOWN / RUNE_STATUS_MISSING!
			if DotaTime() >= 2
			and rune.status ~= RUNE_STATUS_AVAILABLE
			and rune.distance < 240
			and not rules.IsNearRuneRespawnWindow(rune.location)
			then
				state.activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end

			-- During an active team push campaign, grab an already-spawned (or unspotted along-the-way)
			-- Power Rune right along our path (<=950u) when safe and allowed by Mid Bottle rule!
			if joiningPush then
				local pushRuneOk = isRiverRune and canTakeRiver and rune.distance <= 950
					and (rune.status == RUNE_STATUS_AVAILABLE or (rune.status == RUNE_STATUS_UNKNOWN and #nEnemyHeroes == 0))
				if not pushRuneOk then
					state.activeSubMode = "none"
					return BOT_MODE_DESIRE_NONE
				end
			end

			-- Strict Mid river-rune ownership (all game while Mid holds a Bottle):
			-- Yield river runes to Mid unless Mid has no Bottle (never bought / sold) OR enemy is contesting ahead of Mid!
			if isRiverRune and not canTakeRiver then
				state.activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end

			-- Laning-phase lane-holding discipline (after 0:00 opening bounties):
			-- Never leave a lane completely empty for a distant rune unless actively deny-snatching a nearby river rune!
			if DotaTime() >= 35 and J.IsInLaningPhase() then
				local midAlly = rules.GetTeamMidLaner()
				local isMidLaner = (bot == midAlly or botAssignedLane == LANE_MID or botPos == 2)
				local soleLaner = strategy.IsOnlyAllyHoldingLane(bot, botAssignedLane)
				if isRiverRune then
					if not isMidLaner and soleLaner and not (isDenySnatch and rune.distance <= 1400) and rune.distance > 1400 then
						state.activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
				elseif not isOpeningBounty then
					if soleLaner and rune.distance > 1400 then
						state.activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
				end
			end

			state.activeSubMode = "rune"

			local vRuneLocation = GetRuneSpawnLocation(rune.location)
			local isOwnBounty = rules.IsOwnTeamJungleBounty(rune.location)
			local nearRespawn = rules.IsNearRuneRespawnWindow(rune.location)
			local canMoveOrHold = (rune.distance >= 240 or nearRespawn)
			local minute = state.minute
			local second = state.second
			-- Patch 7.38+/7.42: Bounty runes spawn every 4 minutes (0:00, 4:00, 8:00, ...)
			local bountySpawnWindow = (DotaTime() > 3 * 60 + 40)
				and ((minute % 4 == 3 and second >= 42) or (minute % 4 == 0 and second <= 50))
			local powerPreWindow = (DotaTime() > 105)
				and ((minute % 2 == 1 and second >= 48) or (minute % 2 == 0 and second <= 3))
			local resDesire = BOT_MODE_DESIRE_NONE

			-- Opening 0:00 Jungle Bounty Runes (RUNE_BOUNTY_1/2): hold briefly until horn spawn & grab immediately,
			-- then exit cleanly the instant it is consumed instead of idling until 00:04!
			if isOpeningBounty and rune.status == RUNE_STATUS_AVAILABLE then
				if selection.IsEnemyPickRune(bot, state, rune.location) then return BOT_MODE_DESIRE_NONE end
				if rune.distance <= 2800 then
					resDesire = selection.GetScaledDesire(bot, BOT_MODE_DESIRE_VERYHIGH, rune.distance, 3400)
				end
			elseif isOpeningBounty and DotaTime() >= 0 and DotaTime() <= 2.2
			and (rune.location == RUNE_BOUNTY_1 or rune.location == RUNE_BOUNTY_2)
			and rune.distance <= 800 then
				resDesire = 0.90
			elseif rune.location == RUNE_BOUNTY_1 or rune.location == RUNE_BOUNTY_2 then
				if rune.status == RUNE_STATUS_AVAILABLE
				and (isOpeningBounty or postLaning or isOwnBounty or selection.IsTeamMustSaveRune(rune.location) or rune.distance <= 1400)
				then
					if selection.IsEnemyPickRune(bot, state, rune.location) then return BOT_MODE_DESIRE_NONE end

					if postLaning and rune.distance <= 2600 then
						resDesire = selection.GetScaledDesire(bot, 0.92, rune.distance, 3600)
					elseif isOwnBounty and (botPos >= 4 or postLaning or rune.distance <= 2600) then
						-- Own jungle bounty: high enough desire (0.82-0.91) from up to 5400u so supports collect on time!
						resDesire = Clamp(RemapValClamped(rune.distance, 0, 5400, 0.91, 0.80), 0.78, 0.91)
					elseif bBottle or (botPos >= 4 and not selection.IsThereAllyWithBottle(bot, vRuneLocation, 1600)) then
						resDesire = selection.GetScaledDesire(bot, 0.90, rune.distance, 4200)
					else
						resDesire = selection.GetScaledDesire(bot, 0.84, rune.distance, 3800)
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
							or selection.GetScaledDesire(bot, 0.84, rune.distance, nProximityRadius * 2.2)
					elseif DotaTime() >= 240
					and ((isOwnBounty and (botPos >= 4 or postLaning) and rune.distance <= 5400)
						or rune.distance <= 2400)
					then
						resDesire = isOwnBounty
							and Clamp(RemapValClamped(rune.distance, 0, 5400, 0.88, 0.78), 0.77, 0.88)
							or selection.GetScaledDesire(bot, 0.82, rune.distance, 2600)
					end
				elseif rune.status == RUNE_STATUS_MISSING
					and canMoveOrHold
					and ((minute % 4 == 3 and second >= 42) or (minute % 4 == 0 and second <= 3))
					and ((isOwnBounty and (botPos >= 4 or postLaning) and rune.distance <= 5400)
						or rune.distance <= nProximityRadius * 1.8)
				then
					resDesire = isOwnBounty
						and Clamp(RemapValClamped(rune.distance, 0, 5400, 0.89, 0.78), 0.77, 0.89)
						or selection.GetScaledDesire(bot, 0.80, rune.distance, nProximityRadius * 2.4)
				end
			else
				-- Power rune / water rune
				local midAlly = rules.GetTeamMidLaner()
				local isMidLaner = (bot == midAlly or botAssignedLane == LANE_MID or botPos == 2)
				if rune.status == RUNE_STATUS_AVAILABLE then
					-- When actively deny-snatching a rune from an enemy who beats our Mid, do NOT yield to IsEnemyPickRune!
					if not isDenySnatch and selection.IsEnemyPickRune(bot, state, rune.location) then return BOT_MODE_DESIRE_NONE end

					local nRuneType = rune.type
					if isDenySnatch then
						resDesire = selection.GetScaledDesire(bot, 0.92, rune.distance, 2600)
					elseif nRuneType == RUNE_WATER and (bBottle or isMidLaner or botHP < 0.70 or botMP < 0.65) then
						resDesire = selection.GetScaledDesire(bot, 0.91, rune.distance, 3400)
					elseif nRuneType == RUNE_WATER then
						resDesire = selection.GetScaledDesire(bot, 0.86, rune.distance, 2600)
					elseif bBottle or isMidLaner or (postLaning and rune.distance <= 2800) then
						resDesire = selection.GetScaledDesire(bot, 0.92, rune.distance, 4000)
					else
						resDesire = selection.GetScaledDesire(bot, 0.88, rune.distance, 3400)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN and canMoveOrHold and DotaTime() > 108 then
					local shouldContestNow = isDenySnatch or powerPreWindow or (minute % 2 == 0 and second <= 55) or postLaning
					if shouldContestNow and (isDenySnatch or bBottle or isMidLaner or postLaning or rune.distance <= 2600) then
						local baseD = (isDenySnatch or isMidLaner or bBottle) and 0.90 or 0.85
						resDesire = selection.GetScaledDesire(bot, baseD, rune.distance, 3800)
					elseif rune.distance <= 2400 then
						resDesire = selection.GetScaledDesire(bot, 0.82, rune.distance, 2800)
					end
				elseif rune.status == RUNE_STATUS_MISSING and canMoveOrHold and powerPreWindow and rune.distance <= 3200 then
					local baseD = (isDenySnatch or isMidLaner or bBottle) and 0.90 or 0.82
					resDesire = selection.GetScaledDesire(bot, baseD, rune.distance, 3400)
				end
			end

			-- Smooth commitment hysteresis (1.5s) to prevent RUNE <-> LANING / TEAM_ROAM 0.3s flickering
			local now = DotaTime()
			if resDesire >= 0.70 then
				state.fRuneHoldUntil = now + 1.5
				state.fRuneHoldDesire = resDesire
			elseif botActiveMode == BOT_MODE_RUNE and state.activeSubMode == "rune" and now < state.fRuneHoldUntil and resDesire > 0 then
				resDesire = math.max(resDesire, state.fRuneHoldDesire * 0.94)
			end
			return resDesire
		end
	end

	return BOT_MODE_DESIRE_NONE
end

return M
