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

	if DotaTime() < 0 and bot:IsInvulnerable() and botHP > 0.9 and bot:DistanceFromFountain() < 500 then
		state.activeSubMode = "rune"
		return BOT_MODE_DESIRE_ABSOLUTE
	end

	-- Yield completely during Tormentor / Roshan commitments, active tower/Ancient defense, or nearby post-laning teamfights!
	if strategy.GetTormentorLockLevel() ~= "none" or strategy.IsRoshanCommitted()
	or strategy.IsAssignedDefender(bot)
	or J.Utils.CountEnemyHeroesNear(GetAncient(GetTeam()):GetLocation(), 3200) >= 1 then
		state.activeSubMode = "none"
		lotus.OnEnd(bot)
		return BOT_MODE_DESIRE_NONE
	end
	if not J.IsInLaningPhase() then
		local tfLoc = J.GetTeamFightLocation(bot)
		if tfLoc ~= nil and GetUnitToLocationDistance(bot, tfLoc) <= 3200 then
			state.activeSubMode = "none"
			lotus.OnEnd(bot)
			return BOT_MODE_DESIRE_NONE
		end
	end

	local joiningPush = strategy.ShouldJoinPushCampaign(bot)
	local inGankSquad = (not J.IsInLaningPhase()) and strategy.IsInGankSquad ~= nil and strategy.IsInGankSquad(bot)
	if not J.IsInLaningPhase() and strategy.GetEnemyGroupedPushThreat ~= nil then
		local threat = strategy.GetEnemyGroupedPushThreat()
		if threat ~= nil and threat.active then
			state.activeSubMode = "none"
			lotus.OnEnd(bot)
			return BOT_MODE_DESIRE_NONE
		end
	end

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

	-- Wisdom Rune (skip during active team push or coordinated gank squad so nobody splits off!)
	if not joiningPush and not inGankSquad and bot:GetLevel() < 30 then
		state.nShrineOfWisdomTime = wisdomMod.GetCurrentWisdomTime(state)
		wisdomMod.UpdateWisdom(bot, state)

		if  DotaTime() >= 7 * 60
		and not J.IsMeepoClone(bot)
		and not bot:HasModifier('modifier_arc_warden_tempest_double')
		and bot.rune and bot.rune.wisdom and bot.rune.wisdom[state.nShrineOfWisdomTime]
		then
			local wisdom = bot.rune.wisdom[state.nShrineOfWisdomTime]

			state.nShrineOfWisdomTeam = wisdomMod.GetShrineOfWisdomTeam(bot)
			if state.nShrineOfWisdomTeam then
				local bChecked  = wisdom.spot[state.nShrineOfWisdomTeam].status
				local vLocation = wisdom.spot[state.nShrineOfWisdomTeam].location
				-- Only the designated collector already at the shrine holds the 3.5s channel window
				-- (NEVER pull all 5 bots via shared `wisdom.time`!)
				if DotaTime() < wisdom.time + 3.5 and GetUnitToLocationDistance(bot, vLocation) <= 650 then
					if not bot:WasRecentlyDamagedByAnyHero(3.0) and #nEnemyHeroes <= #nAllyHeroes then
						state.activeSubMode = "wisdom"
						return 0.88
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

				local wFight = strategy.EvaluateAreaFight(vLocation, 1400, bot)
				if bChecked == false and (wFight.enemyCount == 0 or (not wFight.suicide and wFight.ratio >= 0.90)) then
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
	if not joiningPush and not inGankSquad then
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

		-- Pre-game: start marching to opening 0:00 bounty runes at -26s (synced with rune_think.lua!) so Pos 2/3/4 beat LANE(0.84) and arrive before horn!
		if DotaTime() < 0 and not bot:WasRecentlyDamagedByAnyHero(10.0) then
			state.activeSubMode = "rune"
			return (DotaTime() >= -26 and botHP >= 0.55) and 0.90 or BOT_MODE_DESIRE_HIGH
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
					local ownBountyQuick = rules.IsOwnTeamJungleBounty(rune.location)
						and (rune.status == RUNE_STATUS_AVAILABLE or rules.IsNearRuneRespawnWindow(rune.location))
					local soleLimit = ownBountyQuick and 2800 or 1400
					if soleLaner and rune.distance > soleLimit then
						state.activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
					-- Don't abandon a pressured/low-HP core 1v2 in lane to walk 4000u for a jungle bounty
					-- (but still grab a nearby <=2600u own-side jungle bounty unless core is critically <45% HP)!
					if botPos >= 4 and rune.distance > (ownBountyQuick and 2600 or 1800) and #nEnemyHeroes >= 2 then
						for _, al in pairs(nAllyHeroes) do
							if al ~= bot and J.IsValidHero(al) and J.IsCore(al) and J.GetHP(al) < (ownBountyQuick and 0.45 or 0.65) then
								state.activeSubMode = "none"
								return BOT_MODE_DESIRE_NONE
							end
						end
					end
				end
			end

			state.activeSubMode = "rune"

			local vRuneLocation = GetRuneSpawnLocation(rune.location)
			-- Never break a coordinated gank/invade squad to detour for a rune (only snag an available rune <=450u right under our feet)!
			if postLaning and inGankSquad and not (rune.status == RUNE_STATUS_AVAILABLE and rune.distance <= 450) then
				state.activeSubMode = "none"
				return BOT_MODE_DESIRE_NONE
			end
			-- Never conga-line into an enemy-guarded OR dark fog-trapped river/enemy rune when behind!
			if DotaTime() >= 60 then
				local rFight = strategy.EvaluateAreaFight(vRuneLocation, 1400, bot)
				if rFight.enemyCount >= 1 and (rFight.suicide or rFight.ratio < 0.88) then
					state.activeSubMode = "none"
					return BOT_MODE_DESIRE_NONE
				end
				if postLaning and (isRiverRune or not rules.IsOwnTeamJungleBounty(rune.location)) then
					local czR = strategy.GetControlZoneState and strategy.GetControlZoneState() or nil
					local alliesAtRune = #J.GetAlliesNearLoc(vRuneLocation, 1800)
					if strategy.IsLocationThreatenedByEnemyCoreOrGroup ~= nil
					and strategy.IsLocationThreatenedByEnemyCoreOrGroup(bot, vRuneLocation, 2100)
					and alliesAtRune < 2 then
						state.activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
					if czR ~= nil and czR.nwAdv < -2500 and czR.aliveMissing >= 3
					and not IsLocationVisible(vRuneLocation) and alliesAtRune < 2 and rune.distance > 900 then
						state.activeSubMode = "none"
						return BOT_MODE_DESIRE_NONE
					end
				end
			end
			local isOwnBounty = rules.IsOwnTeamJungleBounty(rune.location)
			local nearRespawn = rules.IsNearRuneRespawnWindow(rune.location)
			local canMoveOrHold = (rune.distance >= 240 or nearRespawn)
			local minute = state.minute
			local second = state.second
			-- Patch 7.38+/7.42: Bounty runes spawn every 4 minutes (0:00, 4:00, 8:00, ...)
			local bountySpawnWindow = (DotaTime() > 3 * 60 + 40)
				and ((minute % 4 == 3 and second >= 44) or (minute % 4 == 0 and second <= 45))
			local powerPreSec = postLaning and 48 or 53
			local powerPreWindow = (DotaTime() > 110)
				and ((minute % 2 == 1 and second >= powerPreSec) or (minute % 2 == 0 and second <= 3))
			local resDesire = BOT_MODE_DESIRE_NONE

			-- Opening 0:00 Bounty Runes: race to click immediately on tick 1 without yielding when right on top (<=600u),
			-- AND keep marching toward a fogged opening bounty (RUNE_STATUS_UNKNOWN) during 0:00..0:45 instead of abandoning it!
			if isOpeningBounty and rune.status == RUNE_STATUS_AVAILABLE then
				if rune.distance > 600 and selection.IsEnemyPickRune(bot, state, rune.location) then return BOT_MODE_DESIRE_NONE end
				if rune.distance <= 2800 then
					resDesire = selection.GetScaledDesire(bot, 0.95, rune.distance, 3400)
				end
			elseif isOpeningBounty and DotaTime() >= 0 and DotaTime() <= 2.4
			and rune.distance <= 800 then
				resDesire = 0.92
			elseif isOpeningBounty and DotaTime() >= 0 and DotaTime() <= 45
			and rune.status == RUNE_STATUS_UNKNOWN and rune.distance <= 2800 then
				resDesire = selection.GetScaledDesire(bot, 0.90, rune.distance, 3200)
			elseif rune.location == RUNE_BOUNTY_1 or rune.location == RUNE_BOUNTY_2 then
				-- Post-laning farming discipline: Pos 1/2 cores ONLY grab a visible bounty rune right on their path (<=1500u);
				-- and nobody hikes solo across the map onto the ENEMY bounty rune while >=4 enemies are alive!
				local isCarryPostLane = postLaning and botPos <= 2
				local isSupportOrPos3 = (botPos >= 4) or (botPos == 3 and rune.distance <= 2800)
				local enemyBountyBlocked = false
				if postLaning and not isOwnBounty then
					if rune.distance > 2000 then
						enemyBountyBlocked = true
					elseif rune.distance > 900 and #J.GetAlliesNearLoc(vRuneLocation, 1800) < 2 then
						local tcpB = strategy.EvaluateTeamCombatPower and strategy.EvaluateTeamCombatPower() or nil
						if tcpB == nil or (tcpB.aliveEnemies or 5) >= 4 then enemyBountyBlocked = true end
					end
				end
				if not enemyBountyBlocked and rune.status == RUNE_STATUS_AVAILABLE
				and (isOpeningBounty or (not isCarryPostLane and (postLaning or isOwnBounty or selection.IsTeamMustSaveRune(rune.location))) or rune.distance <= 1500)
				then
					if selection.IsEnemyPickRune(bot, state, rune.location) then return BOT_MODE_DESIRE_NONE end

					if isCarryPostLane then
						if rune.distance <= 1500 then
							resDesire = selection.GetScaledDesire(bot, 0.76, rune.distance, 1800)
						end
					elseif postLaning and rune.distance <= 2600 then
						resDesire = selection.GetScaledDesire(bot, 0.84, rune.distance, 3400)
					elseif isOwnBounty and (isSupportOrPos3 or rune.distance <= 2600) then
						resDesire = Clamp(RemapValClamped(rune.distance, 0, 5000, 0.84, 0.72), 0.70, 0.84)
					elseif bBottle or (botPos >= 4 and not selection.IsThereAllyWithBottle(bot, vRuneLocation, 1600)) then
						resDesire = selection.GetScaledDesire(bot, 0.84, rune.distance, 3800)
					else
						resDesire = selection.GetScaledDesire(bot, 0.78, rune.distance, 3200)
					end
				elseif not enemyBountyBlocked and not isCarryPostLane
					and rune.status == RUNE_STATUS_UNKNOWN
					and canMoveOrHold
					and DotaTime() >= 222
				then
					if bountySpawnWindow
					and ((isOwnBounty and isSupportOrPos3 and rune.distance <= 5000)
						or rune.distance <= nProximityRadius * 1.8)
					then
						resDesire = isOwnBounty
							and Clamp(RemapValClamped(rune.distance, 0, 5000, 0.83, 0.72), 0.70, 0.83)
							or selection.GetScaledDesire(bot, 0.78, rune.distance, nProximityRadius * 2.0)
					elseif DotaTime() >= 240
					and ((isOwnBounty and botPos >= 4 and rune.distance <= 5000)
						or rune.distance <= 2000)
					then
						resDesire = isOwnBounty
							and Clamp(RemapValClamped(rune.distance, 0, 5000, 0.81, 0.71), 0.70, 0.81)
							or selection.GetScaledDesire(bot, 0.76, rune.distance, 2400)
					end
				elseif not enemyBountyBlocked and not isCarryPostLane
					and rune.status == RUNE_STATUS_MISSING
					and canMoveOrHold
					and ((minute % 4 == 3 and second >= 42) or (minute % 4 == 0 and second <= 3))
					and ((isOwnBounty and isSupportOrPos3 and rune.distance <= 5000)
						or rune.distance <= nProximityRadius * 1.6)
				then
					resDesire = isOwnBounty
						and Clamp(RemapValClamped(rune.distance, 0, 5000, 0.82, 0.71), 0.70, 0.82)
						or selection.GetScaledDesire(bot, 0.76, rune.distance, nProximityRadius * 2.2)
				end
			else
				-- Power rune / water rune
				local midAlly = rules.GetTeamMidLaner()
				local isMidLaner = (bot == midAlly or botAssignedLane == LANE_MID or botPos == 2)
				local cycleKey = math.floor(DotaTime() / 120)
				local powerRuneTakenThisCycle = (DotaTime() >= 355) and (bot._lastPowerRuneCycle == cycleKey)
				if rune.status == RUNE_STATUS_AVAILABLE then
					-- When actively deny-snatching a rune from an enemy who beats our Mid, do NOT yield to IsEnemyPickRune!
					if not isDenySnatch and selection.IsEnemyPickRune(bot, state, rune.location) then return BOT_MODE_DESIRE_NONE end

					local nRuneType = rune.type
					if isDenySnatch then
						resDesire = selection.GetScaledDesire(bot, 0.92, rune.distance, 2600)
					elseif nRuneType == RUNE_WATER then
						-- During laning without Bottle & healthy HP/MP, don't drop a dying mid wave for a distant water rune
						local needWater = bBottle or botHP < 0.78 or botMP < 0.72 or rune.distance <= 1150
						if needWater then
							resDesire = selection.GetScaledDesire(bot, (bBottle or isMidLaner) and 0.91 or 0.86, rune.distance, 3200)
						end
					elseif bBottle or isMidLaner or (postLaning and rune.distance <= 2400) then
						resDesire = selection.GetScaledDesire(bot, postLaning and 0.80 or 0.92, rune.distance, postLaning and 2800 or 4000)
					elseif not postLaning or rune.distance <= 1800 then
						resDesire = selection.GetScaledDesire(bot, postLaning and 0.76 or 0.88, rune.distance, postLaning and 2200 or 3400)
					end
				elseif rune.status == RUNE_STATUS_UNKNOWN and canMoveOrHold and DotaTime() > 112 then
					-- Laning discipline: check fogged river spot in [X:53..X:14] normally, AND allow an unrefilled
					-- Mid / Bottle carrier to sweep an unchecked Water Rune (2:00/4:00) or the remaining Power Rune
					-- (6:00+, especially when the opposite river spot is already MISSING!) up to X:55 / next X+1:25
					-- instead of leaving free runes sitting in fog for 2 minutes while holding an empty Bottle!
					local otherRiver = (rune.location == RUNE_POWERUP_1) and RUNE_POWERUP_2 or RUNE_POWERUP_1
					local otherKnownMissing = (GetRuneStatus(otherRiver) == RUNE_STATUS_MISSING)
					local bottleLowCharges = bBottle and ((J.Item.GetItemCharges and J.Item.GetItemCharges(bot, 'item_bottle') or 0) <= 1)
					local isWaterCycle = (DotaTime() >= 120 and DotaTime() < 350)
					local midNeedsSweep = (isMidLaner or bBottle) and not powerRuneTakenThisCycle
						and rune.distance <= 2800 and (isWaterCycle or bottleLowCharges or otherKnownMissing or botHP < 0.65 or botMP < 0.55)
					local earlyEvenCheck = (minute % 2 == 0 and second <= (midNeedsSweep and 55 or (postLaning and 24 or 14)))
						or (midNeedsSweep and (isWaterCycle or otherKnownMissing or bottleLowCharges) and minute % 2 == 1 and second <= 25)
					local shouldContestNow = isDenySnatch or powerPreWindow or earlyEvenCheck or (postLaning and rune.distance <= 1500)
					local waterNeeded = (DotaTime() >= 350) or bBottle or botHP < 0.78 or botMP < 0.72
					if shouldContestNow and not powerRuneTakenThisCycle and (waterNeeded or isDenySnatch)
					and (not postLaning or rune.distance <= 1800)
					and (isDenySnatch or bBottle or isMidLaner or postLaning or rune.distance <= 2400) then
						local baseD = postLaning and 0.70 or ((isDenySnatch or isMidLaner or bBottle) and 0.89 or 0.84)
						resDesire = selection.GetScaledDesire(bot, baseD, rune.distance, postLaning and 2000 or 3400)
					end
				elseif rune.status == RUNE_STATUS_MISSING and canMoveOrHold and powerPreWindow and not powerRuneTakenThisCycle and rune.distance <= (postLaning and 1800 or 3000) then
					local waterNeeded = (DotaTime() >= 350) or bBottle or botHP < 0.78 or botMP < 0.72
					if waterNeeded or isDenySnatch then
						local baseD = postLaning and 0.70 or ((isDenySnatch or isMidLaner or bBottle) and 0.88 or 0.82)
						resDesire = selection.GetScaledDesire(bot, baseD, rune.distance, postLaning and 2000 or 3200)
					end
				end
				-- Laning Mid sits 1750-2350u from river rune spots where distance decay shrinks 0.89 -> 0.74 (< LANING 0.76/0.84):
				-- guarantee a clean priority floor (0.86-0.87) over LANING while still yielding to RETREAT/DEFEND/TORMENTOR!
				if resDesire > 0 and not postLaning and (isMidLaner or bBottle) and rune.distance <= 2700
				and (botHP >= 0.25 or #(bot:GetNearbyHeroes(1050, true, BOT_MODE_NONE) or {}) == 0) then
					local midFloor = (bBottle or DotaTime() < 350 or botHP < 0.65 or botMP < 0.55) and 0.87 or 0.855
					resDesire = math.max(resDesire, midFloor)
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
