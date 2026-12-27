local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')

local M = {}

local nLaneList = {LANE_TOP, LANE_MID, LANE_BOT}

function M.IsNearLaneFront(bot)
	local testDist = 1600
	for _, lane in pairs(nLaneList)
	do
		local tFLoc = GetLaneFrontLocation(GetTeam(), lane, 0)
		if GetUnitToLocationDistance(bot, tFLoc) <= testDist
		then
			return true
		end
	end
	return false
end

function M.IsUnitAroundLocation(vLoc, nRadius)
	for i, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) and i <= 3 then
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

function M.IsLocCanBeSeen(bot, vLoc)
	if GetUnitToLocationDistance(bot, vLoc) < 180 then return true end

	local tempLocUp    = vLoc + Vector(5, 0)
	local tempLocDown  = vLoc + Vector(0, 10)
	local tempLocLeft  = vLoc + Vector(-15, 0)
	local tempLocRight = vLoc + Vector(0, -20)

	return IsLocationVisible(tempLocRight)
		   and IsLocationVisible(tempLocLeft)
		   and IsLocationVisible(tempLocUp)
		   and IsLocationVisible(tempLocDown)
		   and IsRadiusVisible(vLoc, 10)
end

function M.ShouldRun(bot, state)
	state = state or {}

	if bot:HasModifier('modifier_medusa_stone_gaze_facing')
	then
		local AttackTarget = bot:GetAttackTarget()
		if AttackTarget ~= nil and AttackTarget:GetUnitName() == "npc_dota_hero_medusa"
		and J.IsOtherAllyCanKillTarget(bot, AttackTarget)
		then

		else
			return 3.33
		end
	end

	if bot:IsChanneling()
	   or not bot:IsAlive()
	then
		return 0
	end

	local botLevel    = bot:GetLevel()
	local botMode     = bot:GetActiveMode()
	local botTarget   = J.GetProperTarget(bot)
	local hEnemyHeroList = J.GetEnemyList(bot, 1600)
	local hAllyHeroList  = J.GetAllyList(bot, 1600)
	local enemyFountainDistance = J.GetDistanceFromEnemyFountain(bot)
	local enemyAncient = GetAncient(GetOpposingTeam())
	local enemyAncientDistance = GetUnitToUnitDistance(bot, enemyAncient)
	local aliveEnemyCount = J.GetNumOfAliveHeroes(true)
	local rushEnemyTowerDistance = 250

	if enemyFountainDistance < 1000
	then
		return 2
	end

	-- Never let legacy farm ShouldRun (desire=1.1!) hijack committed team push campaigns, Roshan, or Tormentor!
	-- High-ground push safety, tower tanking, and fountain refills are governed directly by aba_strategy / mode_retreat / mode_roshan.
	if Strategy.ShouldJoinPushCampaign(bot)
	or Strategy.IsRoshanCommitted()
	or Strategy.GetTormentorLockLevel() ~= "none"
	then
		return 0
	end

	if bot:DistanceFromFountain() < 200
		and botMode ~= BOT_MODE_RETREAT
		and (J.GetHP(bot) + J.GetMP(bot) < 1.7)
	then
		return 3
	end

	-- Do not hijack active RETREAT or normal LANING wave-farming/CS with legacy FARM(1.1) flee locks!
	-- (Legacy <8111u enemy-fountain & WasRecentlyDamagedByCreep blocks cancelled melee last-hits and
	-- yanked Earthshaker/Juggernaut out of lane ~20 times in 5 minutes; laning safety is governed by
	-- Strategy.EvaluateLaningThreat + mode_laning_generic + mode_retreat_generic.)
	if botMode == BOT_MODE_RETREAT and bot:GetActiveModeDesire() >= 0.70 then
		return 0
	end

	local nEnemyTowers = bot:GetNearbyTowers(898, true)
	local nEnemyBrracks = bot:GetNearbyBarracks(800, true)

	if #nEnemyBrracks >= 1 and aliveEnemyCount >= 2 and #hEnemyHeroList >= #hAllyHeroList
	then
		if #nEnemyTowers >= 2
		   or enemyAncientDistance <= 1314
		   or enemyFountainDistance <= 2828
		then
			return 2
		end
	end

	if nEnemyTowers[1] ~= nil and botLevel < 16
		and botMode ~= BOT_MODE_LANING
		and botMode ~= BOT_MODE_RETREAT
	then
		if nEnemyTowers[1]:HasModifier("modifier_invulnerable") and aliveEnemyCount > 1
		then
			return 2.5
		end

		if enemyAncientDistance > 2100
			and enemyAncientDistance < GetUnitToUnitDistance(nEnemyTowers[1], enemyAncient) - rushEnemyTowerDistance
		then
			local nTarget = J.GetProperTarget(bot)
			if nTarget == nil
			then
				return 3.9
			end

			if J.IsValidHero(nTarget) and aliveEnemyCount > 2
			then
				local assistAlly = false

				for _, ally in pairs(hAllyHeroList)
				do
					if GetUnitToUnitDistance(ally, nTarget) <= ally:GetAttackRange() + 100
						and (ally:GetAttackTarget() == nTarget or ally:GetTarget() == nTarget)
					then
						assistAlly = true
						break
					end
				end

				if not assistAlly
				then
					return 2.5
				end
			end
		end
	end

	-- Early solo tower-dive guard: ONLY fire when actually taking tower shots outside LANING/RETREAT
	-- (Old 1100-1200u proximity checks falsely triggered FARM(1.1) in the middle of Mid river at 100% HP!)
	if botLevel <= 10 and DotaTime() > 0
		and botMode ~= BOT_MODE_LANING
		and botMode ~= BOT_MODE_RETREAT
	then
		local nCloseEnemyTowers = bot:GetNearbyTowers(820, true)
		if nCloseEnemyTowers[1] ~= nil
			and nCloseEnemyTowers[1]:CanBeSeen()
			and nCloseEnemyTowers[1]:GetAttackTarget() == bot
			and not Strategy.CanTankTowerDamage(bot, nCloseEnemyTowers[1])
			and #hAllyHeroList <= 1
		then
			return 1.2
		end
	end

	if #hAllyHeroList <= 1
	   and botMode ~= BOT_MODE_TEAM_ROAM
	   and botMode ~= BOT_MODE_LANING
	   and botMode ~= BOT_MODE_RETREAT
	   and (botLevel <= 1 or botLevel > 5)
	   and bot:DistanceFromFountain() > 1400
	then
		if state.enemyPids == nil then
			state.enemyPids = GetTeamPlayers(GetOpposingTeam())
		end
		local enemyCount = 0
		for i = 1, #state.enemyPids do
			local info = GetHeroLastSeenInfo(state.enemyPids[i])
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil and dInfo.time_since_seen < 2.0
					and GetUnitToLocationDistance(bot, dInfo.location) < 1000
				then
					enemyCount = enemyCount + 1
				end
			end
		end
		if (enemyCount >= 4 or #hEnemyHeroList >= 4)
			and botMode ~= BOT_MODE_ATTACK
			and botMode ~= BOT_MODE_TEAM_ROAM
			and bot:GetCurrentMovementSpeed() > 300
		then
			local nNearByHeroes = bot:GetNearbyHeroes(700, true, BOT_MODE_NONE)
			if #nNearByHeroes < 2
			then
				return 4
			end
		end
		if botLevel >= 9 and botLevel <= 17
			and (enemyCount >= 3 or #hEnemyHeroList >= 3)
			and botMode ~= BOT_MODE_LANING
			and bot:GetCurrentMovementSpeed() > 300
		then
			local nNearByHeroes = bot:GetNearbyHeroes(700, true, BOT_MODE_NONE)
			if #nNearByHeroes < 2
			then
				return 3
			end
		end
		local nEnemy = bot:GetNearbyHeroes(800, true, BOT_MODE_NONE)
		for _, enemy in pairs(nEnemy)
		do
			if J.IsValid(enemy)
				and enemy:GetUnitName() == "npc_dota_hero_necrolyte"
				and enemy:GetMana() >= 200
				and J.GetHP(bot) < 0.45
				and enemy:IsFacingLocation(bot:GetLocation(), 20)
			then
				return 3
			end
		end
	end

	return 0
end

function M.IsThereT3Detroyed()
	local T3s = {
		TOWER_TOP_3,
		TOWER_MID_3,
		TOWER_BOT_3
	}

	for _, t in pairs(T3s) do
		local tower = GetTower(GetOpposingTeam(), t)
		if tower == nil or not tower:IsAlive() then
			return true
		end
	end
	return false
end

return M
