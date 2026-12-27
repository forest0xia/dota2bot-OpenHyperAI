local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Lotus = require(GetScriptDirectory()..'/FunLib/aba_lotus')
local RuneRules = require(GetScriptDirectory()..'/FunLib/rune/rune_rules')
local RuneSelection = require(GetScriptDirectory()..'/FunLib/rune/rune_selection')

local M = {}

--------------------------------------------------------------------
-- OnStart / OnEnd
--------------------------------------------------------------------
function M.OnStart(bot, state, deps)
	local lotus = (deps and deps.lotus) or Lotus
	local nSlot = bot:FindItemSlot('item_bottle')
	if bot:GetItemSlotType(nSlot) == ITEM_SLOT_TYPE_MAIN then
		state.Bottle = bot:GetItemInSlot(nSlot)
	end
	if state.activeSubMode == "lotus" then
		lotus.OnStart(bot)
	end
end

function M.OnEnd(bot, state, deps)
	local lotus = (deps and deps.lotus) or Lotus
	state.Bottle = nil
	state.activeSubMode = "none"
	bot._pickupRuneStart = nil
	lotus.OnEnd(bot)
end

--------------------------------------------------------------------
-- Think  (reference structure)
--------------------------------------------------------------------
function M.Think(bot, state, deps)
	local lotus = (deps and deps.lotus) or Lotus
	local rules = (deps and deps.rules) or RuneRules
	local selection = (deps and deps.selection) or RuneSelection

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
		local targetRune = bot.rune and bot.rune.normal and bot.rune.normal.location
		local validTargetRune = type(targetRune) == 'number' and targetRune >= 0
		local driftedTooFar = validTargetRune and GetUnitToLocationDistance(bot, GetRuneSpawnLocation(targetRune)) > 480
		if now - bot._pickupRuneStart > 3.0 or driftedTooFar then
			bot:Action_ClearActions(false)
			if validTargetRune then
				rules.MarkRuneUnpickable(targetRune)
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
	if state.activeSubMode == "lotus" or lotus.HasActiveTarget(bot) then
		if lotus.Think(bot) then
			return
		end
	end

	-- Wisdom Rune
	local nShrineOfWisdomTeam = state.nShrineOfWisdomTeam
	local nShrineOfWisdomTime = state.nShrineOfWisdomTime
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

		local botAssignedLane = state.botAssignedLane
		local botPos = state.botPos

		-- If outnumbered near rune spot, retreat to tower safety instead
		local preGameEnemies = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE)
		local preGameAllies = bot:GetNearbyHeroes(1200, false, BOT_MODE_NONE)
		if #preGameEnemies > #preGameAllies and #preGameEnemies >= 2 then
			local safeLoc = GetLaneFrontLocation(GetTeam(), botAssignedLane or bot:GetAssignedLane(), -1500)
			bot:Action_MoveToLocation(safeLoc)
			return
		end

		if DotaTime() < -10 then
			local vLocation = selection.GetGoOutLocation(state)
			if GetUnitToLocationDistance(bot, vLocation) > 300 then
				bot:Action_MoveToLocation(vLocation)
				return
			else
				if DotaTime() >= state.fNextMovementTime then
					bot:Action_MoveToLocation(vLocation + RandomVector(150))
					state.fNextMovementTime = DotaTime() + RandomFloat(1, 3)
					return
				end
			end
			return
		end

		-- Cover our pickable 0:00 jungle bounty (RUNE_BOUNTY_1/2) right until the horn!
		-- For 0:00 river bounties (unpickable by Bot VM due to server.dll m_hBountyRune_3/4 gap):
		-- if a human teammate is on our team, escort/contest the river spot until -1s;
		-- otherwise head to lane by -4s so Mid/offlane arrive cleanly for Wave 1 instead of wasting time.
		local hasHuman = rules.HasHumanTeammate()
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
	if state.activeSubMode == "rune"
	and bot.rune and bot.rune.normal
	and type(bot.rune.normal.location) == 'number'
	and bot.rune.normal.location >= 0
	then
		local botAttackRange = math.min(bot:GetAttackRange() + 150, 1200)
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), botAttackRange)
		local nEnemyCreeps = bot:GetNearbyCreeps(botAttackRange, true)
		local rune = bot.rune.normal
		local botHP = state.botHP or J.GetHP(bot)
		local botMP = state.botMP or J.GetMP(bot)
		local Bottle = state.Bottle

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
				local isOpeningRiver = rules.IsOpeningBountyWindow(rune.location)
					and (rune.location == RUNE_POWERUP_1 or rune.location == RUNE_POWERUP_2)
				local failTimeout = isOpeningRiver and 1.1 or 2.6
				if now - bot._runeTryStart >= failTimeout then
					rules.MarkRuneUnpickable(rune.location)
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

return M
