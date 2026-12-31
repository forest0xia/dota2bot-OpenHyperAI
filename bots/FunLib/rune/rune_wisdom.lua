local J = require(GetScriptDirectory()..'/FunLib/jmz_func')

local M = {}

-- Wisdom rune state (7.42 VPK npc_dota_xp_fountain)
local radiantWRLocation = Vector(-8088.0, 768.0, 39.0)
local direWRLocation = Vector(8167.4, -1142.1, 37.8)
local wisdomRuneSpots = { [TEAM_RADIANT] = radiantWRLocation, [TEAM_DIRE] = direWRLocation }

M.radiantWRLocation = radiantWRLocation
M.direWRLocation = direWRLocation
M.wisdomRuneSpots = wisdomRuneSpots

function M.UpdateWisdom(bot, state)
	local nShrineOfWisdomTime = state.nShrineOfWisdomTime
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

function M.GetCurrentWisdomTime(state)
	-- Patch 7.42 server.dll: dota_xp_fountain_activation_interval = 420s (7:00) in BOTH Normal & Turbo (2x XP in Turbo).
	-- Compute floor(dt / 420) * 7 directly so skipping an exact minute tick can never miss a 7-min cycle!
	local dt = DotaTime()
	if dt < 420 then
		return 0
	end
	local curSlot = math.floor(dt / 420) * 7
	if curSlot > state.nMinuteLast then
		state.nMinuteLast = curSlot
	end
	return state.nMinuteLast
end

function M.GetWisdomAlly(vLocation)
	local target = nil
	local targetScore = math.huge
	for i = 1, 5 do
		local member = GetTeamMember(i)
		if J.IsValidHero(member) and not J.IsDoingTormentor(member) then
			local pos = J.GetPosition(member)
			-- Prioritize Pos 4/5 supports (and low-level heroes); never pull Pos 1/2 across the map when a support can go!
			local posPenalty = (pos <= 2 and 3800) or (pos == 3 and 1600) or 0
			local memberScore = GetUnitToLocationDistance(member, vLocation) + posPenalty
			if memberScore < targetScore then
				target = member
				targetScore = memberScore
			end
		end
	end
	return target
end

function M.GetWisdomDesire(bot, state, vLocation, rules)
	if (J.IsDefending(bot) and state.botActiveModeDesire > 0.7)
	or J.IsInTeamFight(bot, 1600) then
		return 0
	end

	local botPos = J.GetPosition(bot)
	local distance = GetUnitToLocationDistance(bot, vLocation)
	local okS, Strat = pcall(require, GetScriptDirectory() .. '/FunLib/aba_strategy')
	local isBehindOrDown = okS and Strat ~= nil and ((Strat.IsTeamBehind and Strat.IsTeamBehind()) or (Strat.IsTeamDownHeroes and Strat.IsTeamDownHeroes()))
	-- NEVER hike across the map into the ENEMY team's Wisdom Shrine while >=4 enemies are alive without a squad!
	if state ~= nil and state.nShrineOfWisdomTeam ~= nil and state.nShrineOfWisdomTeam ~= GetTeam() then
		if distance > (isBehindOrDown and 1200 or 1600) then
			return 0
		end
		local tcp = okS and Strat ~= nil and Strat.EvaluateTeamCombatPower and Strat.EvaluateTeamCombatPower() or nil
		local alliesNear = #J.GetAlliesNearLoc(vLocation, 1800)
		if distance > 900 and alliesNear < 2 and (tcp == nil or (tcp.aliveEnemies or 5) >= 4) then
			return 0
		end
	end
	-- Mid/late-game grouping discipline: cores (>=21m) and supports (>=26m) never abandon 5v5s to hike 8,000u to corner Wisdom Shrine!
	local coreLateWisdom = J.IsModeTurbo() and (10.5 * 60) or (21 * 60)
	local supLateWisdom = J.IsModeTurbo() and (13 * 60) or (26 * 60)
	if botPos <= 3 and DotaTime() >= coreLateWisdom and distance > 2200 then
		return 0
	end
	if DotaTime() >= supLateWisdom and distance > (isBehindOrDown and 1800 or 2800) then
		return 0
	end
	-- Pos 1/2 cores never hike across the map for Wisdom Shrine (only grab if already nearby <= 2000u)
	if botPos <= 2 and distance > 2000 then
		return 0
	end

	-- Don't walk away from a rune right at our feet (<=750u) that is already available or spawning in seconds!
	if rules then
		for _, r in pairs(rules.nRuneList) do
			if not rules.IsRuneBlacklisted(r) and not rules.IsUnpickableOpeningRiverBounty(r) then
				if GetUnitToLocationDistance(bot, GetRuneSpawnLocation(r)) <= 750 then
					local st = GetRuneStatus(r)
					if st == RUNE_STATUS_AVAILABLE or rules.IsNearRuneRespawnWindow(r) then
						return 0
					end
				end
			end
		end
	end

	local nDesire = 0
	local botLevel = bot:GetLevel()

	if botLevel < 12 then
		nDesire = RemapValClamped(distance, 6400, 3200, 0.72, 0.84)
	elseif botLevel < 18 then
		nDesire = RemapValClamped(distance, 6400, 3200, 0.62, 0.82)
	elseif botLevel < 25 then
		nDesire = RemapValClamped(distance, 6400, 2400, 0.52, 0.80)
	elseif botLevel < 30 then
		nDesire = RemapValClamped(distance, 6400, 2400, 0.45, 0.78)
	end

	return nDesire
end

function M.GetShrineOfWisdomTeam(bot)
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

return M
