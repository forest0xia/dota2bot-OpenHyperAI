local Utils = require(GetScriptDirectory() .. '/FunLib/utils')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')
local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local FarmSafety = require(GetScriptDirectory() .. '/FunLib/farm/farm_safety')
local StackPull = require(GetScriptDirectory() .. '/FunLib/aba_stack_pull')
local M, DEFAULT_FARM_STATE_FARM, DEFAULT_COUNT_CD = {}, 1, 5.0

function M.GetDesireHelper(bot, state, deps)
	local safety = (deps and deps.FarmSafety) or FarmSafety
	local FARM_STATE_FARM = (deps and deps.FARM_STATE_FARM) or DEFAULT_FARM_STATE_FARM
	local countCD = (deps and deps.countCD) or DEFAULT_COUNT_CD

	-- Utils.PrintPings(0.15)

	if DotaTime() - state.CleanupCachedVarsTime > Utils.CachedVarsCleanTime then
		Utils.CleanupCachedVars()
		state.CleanupCachedVarsTime = DotaTime()
	end

	J.Utils['GameStates'] = J.Utils['GameStates'] or {}
	J.Utils['GameStates']['defendPings'] = J.Utils['GameStates']['defendPings'] or { pingedTime = -100 }
	if GameTime() - J.Utils['GameStates']['defendPings'].pingedTime <= 5.0 then
		-- Only pause farm for a live defend ping if >=2 enemies are actually still pressuring a standing T2/T3!
		local livePingThreat = false
		local myT = GetTeam()
		for _, sl in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2, TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3 }) do
			local tw = GetTower(myT, sl)
			if tw ~= nil and tw:IsAlive() and not Strategy.IsTowerUndefendable(tw)
			and #J.GetEnemiesNearLoc(tw:GetLocation(), 1300) >= 2 then
				livePingThreat = true
				break
			end
		end
		if livePingThreat then
			return BOT_MODE_DESIRE_NONE
		end
	end

	if bot:IsAlive()
	then
		-- Never let legacy farm ShouldRun (desire=1.1!) override an active high-priority RETREAT
		-- (where mode_retreat_generic uses defensive items, spells, and safe pathing), except Medusa gaze!
		local isUrgentRetreat = bot:GetActiveMode() == BOT_MODE_RETREAT
			and bot:GetActiveModeDesire() >= 0.70
			and not bot:HasModifier('modifier_medusa_stone_gaze_facing')
		if isUrgentRetreat then
			state.runTime = 0
			state.runMode = false
			return BOT_MODE_DESIRE_NONE
		end

		if state.runTime ~= 0
			and DotaTime() < state.runTime + state.shouldRunTime
		then
			return BOT_MODE_DESIRE_ABSOLUTE * 1.1
		else
			state.runTime = 0
			state.runMode = false
		end

		state.shouldRunTime = safety.ShouldRun(bot, state)
		if state.shouldRunTime ~= 0
		then
			if state.runTime == 0 then
				state.runTime = DotaTime()
				state.runMode = true
				state.preferedCamp = nil
				bot:Action_ClearActions(true)
			end
			return BOT_MODE_DESIRE_ABSOLUTE * 1.1
		end
	end

	if not state.bInitDone
	then
		state.bInitDone = true
		state.beNormalFarmer = J.GetPosition(bot) == 3
		state.beHighFarmer = J.GetPosition(bot) == 2
		state.beVeryHighFarmer = J.GetPosition(bot) == 1
	end

	local LoneDruid = J.CheckLoneDruid()
	local botActiveMode = bot:GetActiveMode()
	local botActiveModeDesire = bot:GetActiveModeDesire()
	local bAlive = bot:IsAlive()
	local bNotClone = not bot:HasModifier('modifier_arc_warden_tempest_double') and not J.IsMeepoClone(bot)

	-- Early exits first (cheap checks before expensive queries)
	-- C-02 exemption: hero actively clearing a neutral camp >1500u from an outer push finishes that camp first!
	local activeCampEarly = Strategy.GetActivePushCampaign and Strategy.GetActivePushCampaign() or nil
	local finishingDistantCampEarly = bNotClone and activeCampEarly ~= nil and activeCampEarly.active
		and (activeCampEarly.targetTier or 2) <= 2 and activeCampEarly.lane ~= nil
		and Strategy.IsBotFinishingDistantCamp ~= nil
		and Strategy.IsBotFinishingDistantCamp(bot, GetLaneFrontLocation(GetTeam(), activeCampEarly.lane, 0), activeCampEarly.targetTier)
	local blockedByPriorityMode = (not bAlive)
		or (J.IsDoingRoshan(bot) and bNotClone)
		or (J.IsDoingTormentor(bot) and bNotClone)
		or (bNotClone and (Strategy.GetTormentorLockLevel() ~= "none" or Strategy.IsRoshanCommitted() or (Strategy.ShouldJoinPushCampaign(bot) and not finishingDistantCampEarly)))
		or (bNotClone and not J.IsInLaningPhase() and J.GetHP(bot) >= 0.42 and Strategy.IsInGankSquad ~= nil and Strategy.IsInGankSquad(bot))
		or DotaTime() < 25
		or ((botActiveMode == BOT_MODE_SECRET_SHOP or botActiveMode == BOT_MODE_RUNE
			or botActiveMode == BOT_MODE_WARD or botActiveMode == BOT_MODE_OUTPOST) and botActiveModeDesire >= 0.50)
		or (botActiveMode == BOT_MODE_RETREAT and botActiveModeDesire >= 0.55)
		or (bNotClone and StackPull.ShouldYieldToStackPull ~= nil and StackPull.ShouldYieldToStackPull(bot))
	if blockedByPriorityMode then
		return BOT_MODE_DESIRE_NONE
	end

	-- Minute-0+ unclaimed lane-wave catch for Pos 4/5 + late-laning (8:30+) empty-wave camp clear for Pos 1/2/3!
	if J.IsInLaningPhase() then
		local myPosLane = J.GetPosition(bot)
		if myPosLane >= 4 and J.GetHP(bot) > 0.42
		and not Strategy.IsAssignedDefender(bot) and not bot:WasRecentlyDamagedByAnyHero(2.5) then
			local rawWave = bot:GetNearbyLaneCreeps(1200, true) or {}
			if #rawWave > 0 then
				local tw = (bot:GetNearbyTowers(1100, true) or {})[1]
				local safeWave = {}
				for i = 1, #rawWave do
					local c = rawWave[i]
					if J.IsValid(c) and (not J.IsValidBuilding(tw) or GetUnitToUnitDistance(c, tw) >= 800
						or Strategy.HasSafeTowerCreepCushion(bot, tw) or Strategy.CanTankTowerDamage(bot, tw)) then
						safeWave[#safeWave + 1] = c
					end
				end
				if #safeWave > 0 then
					local waveLoc = J.GetCenterOfUnits(safeWave)
					local contested = false
					for i = 1, 5 do
						local m = GetTeamMember(i)
						if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion()
						and m:DistanceFromFountain() >= 1400
						and not (J.IsRetreating(m) and m:GetActiveModeDesire() > 0.70) then
							if (not m:IsBot() or J.GetPosition(m) <= 3) and GetUnitToLocationDistance(m, waveLoc) <= 1250 then
								contested = true
								break
							end
						end
					end
					if not contested then
						local nearEnemies = J.GetEnemiesNearLoc(waveLoc, 950)
						local nearAllies = J.GetAlliesNearLoc(waveLoc, 1200)
						if #nearEnemies == 0 or (#nearAllies >= #nearEnemies and J.WeAreStronger(bot, 1200)) then
							state.hLaneCreepList = safeWave
							state.preferedCamp = nil
							state.farmTargetKind = "lane_wave"
							state.targetLane = nil
							bot.farmLocation = waveLoc
							return 0.56
						end
					end
				end
			end
			return BOT_MODE_DESIRE_NONE
		end
		-- Losing-Mid fallback (5:00+ / Turbo 3:00+, Lv>=5): after spell-shoving wave (or when zoned off),
		-- quickly clear the nearest safe Mid-adjacent neutral camp instead of dying in Mid lane!
		local losingMidStart = J.IsModeTurbo() and (3 * 60) or (5 * 60)
		local isLosingMidFarm = (myPosLane == 2) and DotaTime() >= losingMidStart
			and bot:GetLevel() >= 5 and J.GetHP(bot) >= 0.45
			and (Strategy.IsMidLosingLane and Strategy.IsMidLosingLane() or false)
		if isLosingMidFarm then
			local midLaneCreeps = bot:GetNearbyLaneCreeps(1100, true) or {}
			local midT1 = GetTower(GetTeam(), TOWER_MID_1)
			local safeWaveUnderT1 = false
			if #midLaneCreeps > 0 and midT1 ~= nil and midT1:IsAlive() then
				if GetUnitToUnitDistance(midLaneCreeps[1], midT1) <= 1350 then
					safeWaveUnderT1 = true
				end
			end
			local zonedOrCleared = (#midLaneCreeps == 0)
				or (not safeWaveUnderT1 and #J.GetEnemiesNearLoc(bot:GetLocation(), 1100) >= 1 and J.GetHP(bot) < 0.72)
			if zonedOrCleared then
				local availMid = J.Role['availableCampTable']
				if availMid == nil or #availMid == 0 then
					J.Role['availableCampTable'], J.Role['campCount'] = J.Site.RefreshCamp(bot)
					availMid = J.Role['availableCampTable']
				end
				local bestMidCamp, bestMidDist = nil, 2300
				local ourAncM = GetAncient(GetTeam()):GetLocation()
				local enAncM = GetAncient(GetOpposingTeam()):GetLocation()
				for _, camp in pairs(availMid or {}) do
					if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil and camp.cattr.type ~= "ancient" then
						local cLoc = camp.cattr.location
						local dBot = GetUnitToLocationDistance(bot, cLoc)
						if dBot < bestMidDist and J.GetDistance(cLoc, ourAncM) < J.GetDistance(cLoc, enAncM)
						and #J.GetEnemiesNearLoc(cLoc, 1300) == 0 and not J.Site.IsCampDangerous(bot, camp) then
							bestMidDist = dBot
							bestMidCamp = camp
						end
					end
				end
				if bestMidCamp ~= nil then
					state.preferedCamp = bestMidCamp
					state.hLaneCreepList = {}
					state.farmTargetKind = "camp"
					state.targetLane = nil
					bot.farmLocation = bestMidCamp.cattr.location
					return 0.78
				end
			end
		end
		-- Late laning (8:30+ / Turbo 5:00+): allow Pos 1/2/3 Lv>=7 to clear an adjacent safe camp between shoved waves!
		local lateLaningStart = J.IsModeTurbo() and (5 * 60) or (8.5 * 60)
		if myPosLane <= 3 and DotaTime() >= lateLaningStart and bot:GetLevel() >= 7 and J.GetHP(bot) >= 0.62
		and #(bot:GetNearbyLaneCreeps(1200, true) or {}) == 0
		and #(J.GetEnemiesNearLoc(bot:GetLocation(), 1300) or {}) == 0 then
			-- Fall through into neutral camp selection below instead of idling between waves!
		else
			return BOT_MODE_DESIRE_NONE
		end
	end

	-- Expensive queries (only after early exits)
	local botLevel = bot:GetLevel()
	local bCore = J.IsCore(bot)
	local bWeAreStronger = J.WeAreStronger(bot, 1600)
	local vTormentorLocation = J.GetTormentorLocation(GetTeam())
	local nInRangeAlly_tormentor = J.GetAlliesNearLoc(vTormentorLocation, 1600)
	local nInRangeAlly_roshan = J.GetAlliesNearLoc(J.GetCurrentRoshanLocation(), 1200)
	local bRoshanAlive = J.IsRoshanAlive()
	local teamNetworth, enemyNetworth = J.GetInventoryNetworth()
	local networthAdvantage = teamNetworth - enemyNetworth
	local nAliveEnemyCount = J.GetNumOfAliveHeroes(true)
	local nAliveAllyCount  = J.GetNumOfAliveHeroes(false)

	if (#nInRangeAlly_tormentor >= 2 and bot.tormentor_state == true)
	or (#nInRangeAlly_roshan >= 2 and bRoshanAlive and bNotClone)
	or (nAliveEnemyCount <= 1 and nAliveAllyCount >= 2)
	then
		return BOT_MODE_DESIRE_NONE
	end

	if state.teamPlayers == nil then state.teamPlayers = GetTeamPlayers(GetTeam()) end

	if DotaTime() < 50 or (botActiveMode == BOT_MODE_RUNE and botActiveModeDesire >= 0.50) then
		return 0.0
	end

	if safety.IsUnitAroundLocation(GetAncient(GetTeam()):GetLocation(), 3000)
	-- and aliveAllyCount >= aliveEnemyCount
	then
		return BOT_MODE_DESIRE_NONE
	end

	-- Minute-boundary guaranteed camp refresh (never rely on a 1-second :01 window that gets
	-- skipped whenever all 5 bots are in Roshan/Tormentor/Teamfight/Push at :00-:02!)
	local curFarmMin = math.floor(DotaTime() / 60)
	state.sec = math.floor(DotaTime()) % 60
	if curFarmMin >= 1 and J.Role['lastCampRefreshMin'] ~= curFarmMin then
		J.Role['availableCampTable'], J.Role['campCount'] = J.Site.RefreshCamp(bot)
		J.Role['lastCampRefreshMin'] = curFarmMin
		J.Role['hasRefreshDone'] = true
	end

	state.availableCamp = J.Role['availableCampTable']

	local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), 1550)
	if #nEnemyHeroes > 0 then
		local myAlliesNear = J.GetAlliesNearLoc(bot:GetLocation(), 1400)
		local nearestEnDist = GetUnitToUnitDistance(bot, nEnemyHeroes[1])
		-- Only hard-drop FARM if enemy is close (<=1200u) or bot is low HP (<52%); at 1200-1550u let safe-camp picker steer away cleanly!
		if (nearestEnDist <= 1200 or J.GetHP(bot) < 0.52)
		and (not bWeAreStronger or (#myAlliesNear <= 1 and J.GetPosition(bot) <= 2 and nearestEnDist <= 1200 and J.GetHP(nEnemyHeroes[1]) > 0.30)) then
			return BOT_MODE_DESIRE_NONE
		end

		for _, enemy in ipairs(nEnemyHeroes) do
			if J.IsValidHero(enemy) and enemy:GetAttackTarget() == bot then
				return BOT_MODE_DESIRE_NONE
			end
		end
	end

	local myPosF, myNWF = J.GetPosition(bot), (bot.GetNetWorth and bot:GetNetWorth()) or 0
	local hasFightCoreF = J.HasItem(bot, 'item_black_king_bar') or J.HasItem(bot, 'item_manta')
	-- Keep yield distance tightly aligned with native_attack rally range so early Pos 1 never drops FARM -> LANE(0.22)!
	local rallyYieldDist = (myPosF == 1) and (hasFightCoreF and 2500 or ((myNWF < 10500) and 1400 or 2000)) or 2300
	local nAllyHeroes_attacking = {}
	for i = 1, #GetTeamPlayers(GetTeam()) do
		local member = GetTeamMember(i)
		if bot ~= member and J.IsValidHero(member) and J.IsInRange(bot, member, rallyYieldDist) then
			local hTarget = member:GetAttackTarget()
			if J.IsGoingOnSomeone(member)
			or (member:WasRecentlyDamagedByAnyHero(2.5) and #J.GetEnemiesNearLoc(member:GetLocation(), 1200) >= 1)
			or (J.IsValidHero(hTarget) and J.IsChasingTarget(member, hTarget) and J.IsInRange(member, hTarget, 1000))
			then
				table.insert(nAllyHeroes_attacking, member)
			end
		end
	end

	local isBehindCore = Strategy.IsTeamBehind() and J.GetPosition(bot) <= 2

	if #nAllyHeroes_attacking > 0 then
		local atkCenter = J.GetCenterOfUnits(nAllyHeroes_attacking)
		local nInRangeEnemy = J.GetEnemiesNearLoc(atkCenter, 1200)
		if (#nAllyHeroes_attacking + 1 >= #nInRangeEnemy or #nAllyHeroes_attacking >= 2) and J.GetHP(bot) >= 0.42 then
			local afFarm = Strategy.EvaluateAreaFight(atkCenter, 1600, bot)
			local effAlliesJoin = math.max(afFarm.allyCount, #nAllyHeroes_attacking + 1)
			local staggerTrap = (afFarm.enemyCount >= effAlliesJoin + 2)
			local minJoinRatio = (effAlliesJoin >= 4) and 0.50 or ((effAlliesJoin >= 3) and 0.62 or 0.72)
			if not staggerTrap and afFarm.ratio >= minJoinRatio then
				return BOT_MODE_DESIRE_NONE
			end
		end
	end

	-- Retreating allies
	for i = 1, #GetTeamPlayers(GetTeam()) do
		local member = GetTeamMember(i)
		if bot ~= member and J.IsValidHero(member) and J.IsInRange(bot, member, 2000) and J.IsRetreating(member) then
			local nInRangeEnemy = J.GetEnemiesNearLoc(member:GetLocation(), 1200)
			for _, enemy in pairs(nInRangeEnemy) do
				if J.IsValidHero(enemy)
				and (J.IsChasingTarget(enemy, bot) or (enemy:GetAttackTarget() == member and J.GetHP(member) < 0.45 and Strategy.EvaluateAreaFight(member:GetLocation(), 1500, bot).ratio >= 0.82))
				then
					return BOT_MODE_DESIRE_NONE
				end
			end
		end
	end

	-- Live teamfight join: Pos 2-5 converge up to 3200u; Pos 1 protects early item timings until core-ready!
	local vTeamFightLocation = J.GetTeamFightLocation(bot)
	local tfYieldDist = (myPosF == 1) and ((not hasFightCoreF and myNWF < 10500) and 1500 or ((myNWF < 15000) and 2800 or 3500)) or 3200
	if vTeamFightLocation ~= nil and GetUnitToLocationDistance(bot, vTeamFightLocation) < tfYieldDist then
		local afTf = Strategy.EvaluateAreaFight(vTeamFightLocation, 1750, bot)
		local minTfRatio = (afTf.allyCount >= 4) and 0.50 or 0.64
		if (bot:GetLevel() >= 8 or not J.IsCore(bot)) and J.GetHP(bot) >= 0.42
		and afTf.enemyCount < afTf.allyCount + 2 and afTf.ratio >= minTfRatio then
			return BOT_MODE_DESIRE_NONE
		end
	end

	if bAlive and bot:HasModifier('modifier_arc_warden_tempest_double') then
		if bRoshanAlive then
			for _, ally in pairs(nInRangeAlly_roshan) do
				if ally ~= bot
				and J.IsValidHero(ally)
				and ally:GetUnitName() == 'npc_dota_hero_arc_warden'
				and J.IsDoingRoshan(ally)
				then
					local hTarget = ally:GetAttackTarget()
					if (J.IsRoshan(hTarget) and J.GetHP(hTarget) < 0.4)
					or (botActiveMode == BOT_MODE_ITEM)
					then
						if state.preferedCamp == nil then state.preferedCamp = J.Site.GetClosestNeutralSpwan(bot, state.availableCamp) end
						return RemapValClamped(J.GetHP(bot), 0.2, 0.7, BOT_MODE_DESIRE_MODERATE, BOT_MODE_DESIRE_VERYHIGH)
					end
				end
			end
		end
	end

	if bAlive and J.IsMeepoClone(bot) then
		if bRoshanAlive then
			for _, ally in pairs(nInRangeAlly_roshan) do
				if ally ~= bot
				and J.IsValidHero(ally)
				and not J.IsMeepoClone(ally)
				and ally:GetUnitName() == 'npc_dota_hero_meepo'
				and J.IsDoingRoshan(ally)
				then
					local hTarget = ally:GetAttackTarget()
					if (J.IsRoshan(hTarget) and J.GetHP(hTarget) < 0.25)
					or (botActiveMode == BOT_MODE_ITEM)
					then
						if state.preferedCamp == nil then state.preferedCamp = J.Site.GetClosestNeutralSpwan(bot, state.availableCamp) end
						return RemapValClamped(J.GetHP(bot), 0.2, 0.7, BOT_MODE_DESIRE_MODERATE, BOT_MODE_DESIRE_VERYHIGH)
					end
				end
			end
		end
	end

	-- Aegis push priority is governed directly by Strategy.ShouldJoinPushCampaign(bot) + bClampForPush;
	-- never hard-ban FARM for 5 minutes when holding Aegis while no push campaign is active!

	if DotaTime() > state.countTime + countCD
	then
		state.countTime  = DotaTime()
		state.allyKills  = J.GetNumOfTeamTotalKills(false)
		state.enemyKills = J.GetNumOfTeamTotalKills(true)

		if state.enemyKills > state.allyKills + state.nLostCount and J.Role.NotSayRate()
		then
			J.Role['sayRate'] = true
			if RandomInt(1, 6) < 3
			then
				bot:ActionImmediate_Chat(Localization.Get('say_will_lose'), true)
			else
				bot:ActionImmediate_Chat(Localization.Get('say_will_lose_2'), true)
			end
		end
		if state.allyKills > state.enemyKills + state.nWinCount and J.Role.NotSayRate()
		then
			J.Role['sayRate'] = true
			if RandomInt(1, 6) < 3
			then
				bot:ActionImmediate_Chat(Localization.Get('say_will_win'), true)
			else
				bot:ActionImmediate_Chat(Localization.Get('say_will_win_2'), true)
			end
		end
	end
	if state.allyKills > state.enemyKills + 20 and nAliveAllyCount >= 4
	then return BOT_MODE_DESIRE_NONE end

	-- Immediately yield farming when assigned to defend, in a gank squad, or our high ground/Ancient is under attack
	-- (During manageable-deficit 3-man HG defense, unassigned split-farming carries keep farming unless Ancient is threatened!)
	local ourAncFarm = GetAncient(state.team)
	local enemiesAtAncFarm = (ourAncFarm ~= nil) and J.Utils.CountEnemyHeroesNear(ourAncFarm:GetLocation(), 1650) or 0
	local hg3ManSkip = Strategy.IsHighGround3ManActive() and not Strategy.IsAssignedDefender(bot) and enemiesAtAncFarm == 0
	if Strategy.IsAssignedDefender(bot)
	or Strategy.IsInGankSquad(bot)
	or enemiesAtAncFarm >= 1
	or (not hg3ManSkip and (
		J.Utils.CountEnemyHeroesOnHighGround(state.team) >= 1
		or (ourAncFarm ~= nil and J.Utils.CountEnemyHeroesNear(ourAncFarm:GetLocation(), 2600) >= 1)
	))
	then
		return BOT_MODE_DESIRE_NONE
	end

	local nAlliesCount = J.GetAllyCount(bot, 1400)
	if nAlliesCount >= 4
	   or GetRoshanDesire() > BOT_MODE_DESIRE_VERYHIGH
	then
		local nNeutrals = bot:GetNearbyNeutralCreeps(bot:GetAttackRange())
		if #nNeutrals == 0
		then
			state.teamTime = DotaTime()
		end
	end

	local hItem = J.IsItemAvailable('item_hand_of_midas')
	if J.IsInAllyArea(bot) and J.CanCastAbility(hItem) then
		if state.preferedCamp == nil then state.preferedCamp = J.Site.GetClosestNeutralSpwan(bot, state.availableCamp) end
		return RemapValClamped(J.GetHP(bot), 0.2, 0.7, BOT_MODE_DESIRE_MODERATE, BOT_MODE_DESIRE_VERYHIGH)
	end

	if J.IsDefending(bot) and botActiveModeDesire >= 0.75 then
		local nDefendLane, nDefendDesire = J.GetMostDefendLaneDesire()
		local vDefendLocation  = GetLaneFrontLocation(GetTeam(), nDefendLane, -600)
		local nDefendAllies = J.GetAlliesNearLoc(vDefendLocation, 2200)

		local nNeutrals = bot:GetNearbyNeutralCreeps(Min(bot:GetAttackRange(), 1600))

		if #nNeutrals == 0 and #nDefendAllies >= 2 and (not state.beVeryHighFarmer or bot:GetLevel() >= 15 or J.IsLateGame()) then
			state.teamTime = DotaTime()
		end
	end

	if state.teamTime > DotaTime() - 3.0 and not state.beVeryHighFarmer and not state.beHighFarmer then return BOT_MODE_DESIRE_NONE end

	-- Keep Pos 1 & Pos 2 farming uninterrupted while Pos 3/4/5 group for 3v1 hunts!
	-- Only honor legacy BOT_MODE_ASSEMBLE/team-activity yield for Pos 3 when not actively clearing a camp.
	if state.farmState ~= FARM_STATE_FARM and state.beNormalFarmer and J.IsMidGame() then
		if bot:GetActiveMode() == BOT_MODE_ASSEMBLE then state.assembleTime = DotaTime() end
		if DotaTime() - state.assembleTime < 15.0 then return BOT_MODE_DESIRE_NONE end
	end

	-- Push-vs-Control-Zone-Squeeze farm discipline:
	--   * When an actual push/HG siege is viable (`activeCamp` / `hgEval.allowed`), yield to push (`0.34`)
	--     so we take outer towers & expand Map Control Zone!
	--   * When NO push/HG siege is currently viable (even with a >=6k lead or past 30m!), NEVER stop
	--     farming completely: instead let cores squeeze the map by stripping Enemy Control-Zone jungle
	--     camps + shoving lanes so our lead snowballs while starving enemy carries!
	local hgEval = Strategy.EvaluateHighGroundPush()
	local activeCamp = Strategy.GetActivePushCampaign()
	local behindMid = Strategy.IsBehindMidGame()
	local czState = Strategy.GetControlZoneState()
	local myPos = J.GetPosition(bot)
	local carriesNeedFarm = Strategy.HasActiveCarryFarmers()

	local bViablePushWindow = (activeCamp ~= nil and activeCamp.active)

	-- Proximity-based yield helper: check whether a camp/spot is contested by an alive allied core
	-- (with position <= `maxCorePos`) or a human ally. Never globally lock Pos 3/4/5 out of the
	-- entire map while vacant camps rot uncollected far from cores!
	local function isLocContestedByHigherPriorityAlly(vLoc, maxCorePos, coreDist, farmLocDist, humanDist)
		if vLoc == nil then return false end
		local hDist = humanDist or 1500
		for i = 1, 5 do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion()
			and m:DistanceFromFountain() >= 1400
			and not (J.IsRetreating(m) and m:GetActiveModeDesire() > 0.70) then
				if not m:IsBot() and GetUnitToLocationDistance(m, vLoc) <= hDist then
					return true
				end
				if J.GetPosition(m) <= maxCorePos then
					if GetUnitToLocationDistance(m, vLoc) <= coreDist then
						return true
					end
					if m.farmLocation ~= nil and J.GetDistance(m.farmLocation, vLoc) <= farmLocDist then
						return true
					end
				end
			end
		end
		return false
	end

	local function pickUncontestedVacantCamp(avail, maxCorePos, coreDist, farmLocDist, maxBotDist)
		if avail == nil or #avail == 0 then return nil end
		local botLvl = bot:GetLevel() or 1
		local botHP = J.GetHP(bot)
		local bestCamp = nil
		local bestDist = maxBotDist or 99999
		for _, camp in pairs(avail) do
			if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
				local cLoc = camp.cattr.location
				local isAncient = (camp.cattr.type == "ancient")
				if (not isAncient or (botLvl >= 12 and botHP >= 0.72))
				and (Strategy.CanSoloCrossHalfCourt == nil or Strategy.CanSoloCrossHalfCourt(bot, cLoc))
				and not J.Site.IsCampDangerous(bot, camp)
				and not isLocContestedByHigherPriorityAlly(cLoc, maxCorePos, coreDist, farmLocDist) then
					local dBot = GetUnitToLocationDistance(bot, cLoc)
					if dBot < bestDist then
						bestDist = dBot
						bestCamp = camp
					end
				end
			end
		end
		return bestCamp
	end

	-- Role farm discipline (proximity yield, NOT whole-map ban):
	-- Pos 4/5 supports always yield waves/camps near allied Pos 1-3 cores (and humans),
	-- catch unclaimed pushed-in lane waves (during down-hero periods: nearest-first safe wave
	-- catch when cores are farming jungle or dead, strictly stopping once pushed past our surviving tower!),
	-- or clear genuinely vacant nearby camps (>= 12m, Lv >= 7) that no allied core is farming.
	local function getLaneSafeTowerPushLine(lane)
		local myT = GetTeam()
		local ancLoc = GetAncient(myT):GetLocation()
		local slots = (lane == LANE_TOP and { TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3 })
			or (lane == LANE_MID and { TOWER_MID_1, TOWER_MID_2, TOWER_MID_3 })
			or { TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3 }
		for _, sl in ipairs(slots) do
			local tw = GetTower(myT, sl)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
				return J.GetDistance(tw:GetLocation(), ancLoc) + 900
			end
		end
		return 3600
	end

	local function isLocWithinDownHeroTowerSafeLine(vLoc)
		if vLoc == nil then return false end
		local ancLoc = GetAncient(GetTeam()):GetLocation()
		local bestLane, bestLaneD = LANE_MID, 99999
		for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
			local info = GetAmountAlongLane(ln, vLoc)
			if info ~= nil and (info.distance or 99999) < bestLaneD then
				bestLaneD = info.distance
				bestLane = ln
			end
		end
		return J.GetDistance(vLoc, ancLoc) <= getLaneSafeTowerPushLine(bestLane)
	end

	if myPos >= 4 and carriesNeedFarm then
		local isDownSup = Strategy.IsTeamDownHeroes and Strategy.IsTeamDownHeroes() or false
		local unclaimedWave = bot:GetNearbyLaneCreeps(1200, true)
		local waveLoc = (#unclaimedWave > 0) and J.GetCenterOfUnits(unclaimedWave) or nil
		if waveLoc ~= nil
		and J.GetHP(bot) > 0.42
		and (Strategy.CanSoloCrossHalfCourt == nil or Strategy.CanSoloCrossHalfCourt(bot, waveLoc))
		and (not isDownSup or isLocWithinDownHeroTowerSafeLine(waveLoc))
		and not isLocContestedByHigherPriorityAlly(waveLoc, 3, 1300, 950, 1250) then
			state.hLaneCreepList = unclaimedWave
			state.preferedCamp = nil
			state.farmTargetKind = "lane_wave"
			state.targetLane = nil
			bot.farmLocation = waveLoc
			return isDownSup and 0.70 or 0.62
		end

		-- Down-hero nearest-first safe lane wave catch: when cores are dead or farming jungle,
		-- Pos 4/5 walks to the closest incoming safe wave on our side, shoves it past our tower, and backs out!
		if isDownSup and J.GetHP(bot) > 0.48
		and not (J.IsDefending(bot) and (Strategy.IsAssignedDefender(bot) or botActiveModeDesire >= 0.72)) then
			local ancLocD = GetAncient(GetTeam()):GetLocation()
			local bestSupLane, bestSupLoc, bestSupDist = nil, nil, 4200
			for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
				local lf = GetLaneFrontLocation(GetTeam(), ln, 0)
				if lf ~= nil then
					local dBot = GetUnitToLocationDistance(bot, lf)
					if dBot < bestSupDist
					and J.GetDistance(lf, ancLocD) <= getLaneSafeTowerPushLine(ln) - 100
					and #J.GetLastSeenEnemiesNearLoc(lf, 2000) == 0
					and Strategy.IsLaneLocationSafeToFarm(ln, lf)
					and not isLocContestedByHigherPriorityAlly(lf, 3, 1800, 1500, 1600) then
						local closerOtherSup = false
						for i = 1, 5 do
							local m = GetTeamMember(i)
							if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion()
							and J.GetPosition(m) >= 4 and J.GetHP(m) > 0.48 and GetUnitToLocationDistance(m, lf) + 500 < dBot then
								closerOtherSup = true
								break
							end
						end
						if not closerOtherSup then
							bestSupDist = dBot
							bestSupLane = ln
							bestSupLoc = lf
						end
					end
				end
			end
			if bestSupLane ~= nil and bestSupLoc ~= nil then
				state.hLaneCreepList = {}
				state.preferedCamp = nil
				state.farmTargetKind = "lane_wave"
				state.targetLane = bestSupLane
				bot.farmLocation = bestSupLoc
				return 0.70
			end
		end

		local nSupJungleStart = J.IsModeTurbo() and 7 * 60 or 12 * 60
		if DotaTime() >= nSupJungleStart
		and bot:GetLevel() >= 7
		and J.GetHP(bot) > 0.45
		and not bViablePushWindow
		and not (J.IsDefending(bot) and (Strategy.IsAssignedDefender(bot) or botActiveModeDesire >= 0.72))
		and J.Site.IsModeSuitableToFarm(bot) then
			if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil then
				local pLoc = state.preferedCamp.cattr.location
				if isLocContestedByHigherPriorityAlly(pLoc, 3, 1500, 1250)
				or J.Site.IsCampDangerous(bot, state.preferedCamp)
				or GetUnitToLocationDistance(bot, pLoc) > 3200 then
					state.preferedCamp = nil
				end
			end
			if state.preferedCamp == nil then
				state.preferedCamp = pickUncontestedVacantCamp(state.availableCamp, 3, 1500, 1250, 3200)
			end
			if state.preferedCamp ~= nil then
				bot.farmLocation = state.preferedCamp.cattr.location
				return (state.farmState == FARM_STATE_FARM) and 0.66 or 0.62
			end
		end
		return BOT_MODE_DESIRE_NONE
	end

	-- Clean mode priority hierarchy (accounts for Dota 2 engine *1.10 active-mode hysteresis!):
	--   Farm Pos 1/2 = 0.74 (0.76 active -> 0.836 eff), Pos 3 = 0.70 -> beats casual push (0.42) & passive laning (0.36),
	--   while ALWAYS yielding immediately to Attack/Rally (0.89-0.95), Defend (0.84-0.96), Gank (0.82-0.90), and Push!
	local nFarmRampStart = J.IsModeTurbo() and 5.5 * 60 or 9.5 * 60
	local nFarmRampEnd   = J.IsModeTurbo() and 9 * 60 or 16 * 60
	local nBaseCapHi = (myPos <= 2) and 0.74 or 0.70
	local nBaseCapLo = (myPos <= 2) and 0.66 or 0.56
	local nFarmCap = RemapValClamped(DotaTime(), nFarmRampStart, nFarmRampEnd, nBaseCapLo, nBaseCapHi)
	local bActivePushJoin = Strategy.ShouldJoinPushCampaign(bot)
	-- C-02 Mid-Camp Finish ('超过1500码就接着打目前的野，从打野自然转到推线'):
	-- Do NOT clamp FARM down to 0.34 when hero is actively hitting a neutral camp >1500u from an outer push!
	local pushCampLocF = (activeCamp ~= nil and activeCamp.active and activeCamp.lane ~= nil)
		and GetLaneFrontLocation(GetTeam(), activeCamp.lane, 0) or nil
	local bFinishingDistantCamp = bActivePushJoin and activeCamp ~= nil and (activeCamp.targetTier or 2) <= 2
		and Strategy.IsBotFinishingDistantCamp ~= nil
		and Strategy.IsBotFinishingDistantCamp(bot, pushCampLocF, activeCamp.targetTier)
	local bClampForPush = bActivePushJoin and not bFinishingDistantCamp

	if bClampForPush then
		nFarmCap = math.min(nFarmCap, 0.34)
	elseif myPos <= 2 then
		if behindMid and not Strategy.CanBotDeviateFromTeamObjective(bot) and (activeCamp ~= nil and activeCamp.active) then
			nFarmCap = math.min(nFarmCap, 0.56)
		else
			nFarmCap = math.max(nFarmCap, (czState.hasInvasionControl or czState.towerLead > 0) and 0.74 or 0.72)
		end
	elseif myPos == 3 then
		nFarmCap = math.max(nFarmCap, 0.70)
	elseif not bViablePushWindow and (czState.hasSafeHomeControl or czState.hasInvasionControl) then
		nFarmCap = math.max(nFarmCap, 0.60)
	end

	-- Sticky camp finish lock (0.76 * 1.10 = 0.836 -> real fights/defenses/ganks/pushes ALWAYS override immediately!)
	local nActiveCampDesire = bClampForPush and nFarmCap or math.max(nFarmCap, (myPos <= 2) and 0.76 or 0.68)

	-- Alchemist Radiance-is-a-farming-item discipline:
	-- When holding naked Radiance without a real post-Radiance fighting item (Assault/BKB/Pipe/Shiva/SnY/Abyssal/etc.),
	-- prioritize farming that 1st fighting item quickly unless defending HG or locked onto Roshan/Tormentor!
	if state.botName == 'npc_dota_hero_alchemist'
	and J.HasItem(bot, 'item_radiance')
	and not (activeCamp ~= nil and activeCamp.active)
	and not hgEval.allowed
	and Strategy.GetTormentorLockLevel() == "none"
	and not Strategy.IsRoshanCommitted() then
		local okAlch, alchLib = pcall(require, GetScriptDirectory() .. '/BotLib/hero_alchemist')
		if okAlch and alchLib ~= nil and type(alchLib.HasPostRadianceFightingItem) == "function"
		and not alchLib.HasPostRadianceFightingItem(bot) then
			nFarmCap = math.max(nFarmCap, 0.56)
		end
	end

	-- Pause farming IMMEDIATELY whenever this bot is an assigned tower defender (fixes engine +10% active-mode
	-- hysteresis letting FARM(0.88) permanently override defend_proportional(0.78) & defend_group(0.86)!)
	local isDefAssigned = Strategy.IsAssignedDefender(bot)
	if isDefAssigned and DotaTime() >= 60 then
		return BOT_MODE_DESIRE_NONE
	end
	local team = GetTeam()
	local t3PlusSlots = hg3ManSkip and { TOWER_BASE_1, TOWER_BASE_2 } or { TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3, TOWER_BASE_1, TOWER_BASE_2 }
	for _, slot in pairs(t3PlusSlots) do
		local tw = GetTower(team, slot)
		if tw ~= nil and tw:IsAlive() then
			local nEnemiesAtTower = J.GetEnemiesNearLoc(tw:GetLocation(), 1600)
			if #nEnemiesAtTower >= 1 and (isDefAssigned or slot == TOWER_BASE_1 or slot == TOWER_BASE_2 or #nEnemiesAtTower >= 2) then
				return BOT_MODE_DESIRE_NONE
			end
		end
	end
	if isDefAssigned then
		local t2Slots = { TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 }
		for _, slot in pairs(t2Slots) do
			local tw = GetTower(team, slot)
			if tw ~= nil and tw:IsAlive() and not Strategy.IsTowerUndefendable(tw) then
				local nEnemiesAtTower = J.GetLastSeenEnemiesNearLoc(tw:GetLocation(), 1500)
				if #nEnemiesAtTower >= 3 and (GetUnitToUnitDistance(bot, tw) <= 4800 or J.Item.GetItemCharges(bot, 'item_tpscroll') >= 1) then
					return BOT_MODE_DESIRE_NONE
				end
			end
		end
	end

	local nCZFarmStart = J.IsModeTurbo() and 5 * 60 or 8.5 * 60
	local nCoreFarmMinTime = J.IsModeTurbo() and 5 * 60 or 8.5 * 60
	local bCoreNeedsItems = (myPos <= 3 and (bot:GetNextItemPurchaseValue() > 0 or not bot:HasModifier("modifier_item_moon_shard_consumed")))
	local bAllowControlZoneFarm = (not bClampForPush) and bCoreNeedsItems and (DotaTime() > nCZFarmStart)
	-- Bug #3 fix: <45% HP hero must not farm exposed river/mid-map waves outside own tower aura into missing fog!
	local ourAncF = GetAncient(GetTeam())
	local ourAncLocF = ourAncF ~= nil and ourAncF:GetLocation() or nil
	local function isLowHpExposedLoc(loc)
		if loc == nil or J.GetHP(bot) >= 0.45 then return false end
		if bot:WasRecentlyDamagedByAnyHero(4.0) or #J.GetLastSeenEnemiesNearLoc(loc, 2200) > 0 then return true end
		local exposedFar = (not bot:HasModifier('modifier_tower_aura_bonus'))
			and (ourAncLocF == nil or J.GetDistance(loc, ourAncLocF) > 4600)
		return exposedFar and J.GetNumOfAliveHeroes(true) >= 3 and #J.GetLastSeenEnemiesNearLoc(loc, 3600) == 0
	end
	if GetGameMode() ~= GAMEMODE_MO
	and (J.Site.IsTimeToFarm(bot) or bAllowControlZoneFarm or (myPos <= 3 and DotaTime() > nCoreFarmMinTime and not bClampForPush))
	and not (J.IsDefending(bot) and (isDefAssigned or botActiveModeDesire >= 0.72))
	and (bot:GetUnitName() ~= 'npc_dota_hero_lone_druid_bear' or (bot:HasScepter() and not J.IsValid(LoneDruid.hero)))
	and (DotaTime() > nCoreFarmMinTime or bot:GetLevel() >= 7 or (bot:GetAttackRange() < 220 and bot:GetLevel() >= 6))
	then
		if J.GetDistanceFromEnemyFountain(bot) > 4000
		then
			state.hLaneCreepList = bot:GetNearbyLaneCreeps(1600, true)
			if #state.hLaneCreepList == 0
			   and J.IsInAllyArea(bot)
			   and safety.IsNearLaneFront(bot)
			then
				state.hLaneCreepList = bot:GetNearbyLaneCreeps(1600, false)
			end
		end

		if #state.hLaneCreepList > 0
		then
			local creepCenter = J.GetCenterOfUnits(state.hLaneCreepList)
			if not isLowHpExposedLoc(creepCenter) and (Strategy.CanSoloCrossHalfCourt == nil or Strategy.CanSoloCrossHalfCourt(bot, creepCenter)) then
				state.farmTargetKind = "lane_wave"
				state.targetLane = nil
				state.preferedCamp = nil
				bot.farmLocation = creepCenter
				return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.50, 0.84), nFarmCap)
			end
			state.hLaneCreepList = {}
		end
		if #state.hLaneCreepList == 0
		then
			-- Optimal Farm Spot Picker for Pos 1 & Pos 2 (and free Pos 3):
			-- Enforces Invariant I-14 (never cross half-court solo without high-escape)
			-- and Invariant I-15 (Pos 1/2 partition Left-of-Mid vs Right-of-Mid on our own half)!
			local bestLane = nil
			local bestLaneFront = nil
			local bestLaneScore = -999999
			local maxWaveDist = (myPos <= 2) and 5800 or 4800
			for _, lane in pairs({LANE_TOP, LANE_MID, LANE_BOT}) do
				local laneFront = GetLaneFrontLocation(GetTeam(), lane, 0)
				local dist = GetUnitToLocationDistance(bot, laneFront)
				local nEnemiesAtLane = J.GetLastSeenEnemiesNearLoc(laneFront, 2200)
				local laneSafe = Strategy.IsLaneLocationSafeToFarm(lane, laneFront)
				local halfCourtOk = (Strategy.CanSoloCrossHalfCourt == nil) or Strategy.CanSoloCrossHalfCourt(bot, laneFront)
				if dist <= maxWaveDist and #nEnemiesAtLane == 0 and laneSafe and halfCourtOk and not isLowHpExposedLoc(laneFront)
				and (myPos > 2 or not Strategy.IsLocationThreatenedByEnemyCoreOrGroup(bot, laneFront, 2100)) then
					local laneScore = -dist + (Strategy.GetCoreHalfSidePreference and Strategy.GetCoreHalfSidePreference(bot, laneFront) or 0)
					-- Strongly separate Pos 1 & Pos 2 onto different lanes so both cores maximize team LH/min
					local claimedByOtherCore = false
					for i = 1, 5 do
						local m = GetTeamMember(i)
						if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and not m:IsIllusion()
						and (not m:IsBot() or J.GetPosition(m) <= 2) then
							local mDist = GetUnitToLocationDistance(m, laneFront)
							local mFarmDist = (m.farmLocation ~= nil) and J.GetDistance(m.farmLocation, laneFront) or 99999
							if mDist <= 1800 or mFarmDist <= 1600 then
								if myPos > J.GetPosition(m) or mDist + 400 < dist then
									claimedByOtherCore = true
									break
								end
								laneScore = laneScore - 2200
							end
						end
					end
					if not claimedByOtherCore then
						if behindMid and myPos <= 2 then
							local sc, isSafe = Strategy.GetSafeFarmScore(bot, laneFront, true)
							laneScore = isSafe and sc or -999999
						else
							-- Prefer catching waves pushed closer to our side (high gold, fast clear, safe)
							local ourAncLoc = GetAncient(GetTeam()):GetLocation()
							local distFromAnc = J.GetDistance(laneFront, ourAncLoc)
							if distFromAnc <= 6500 then laneScore = laneScore + 950 end
							if lane == bot:GetAssignedLane() and DotaTime() < 15 * 60 then laneScore = laneScore + 400 end
						end
						if laneScore > bestLaneScore then
							bestLaneScore = laneScore
							bestLane = lane
							bestLaneFront = laneFront
						end
					end
				end
			end

			local sh = (myPos <= 2 and Strategy.GetThreatLaneShadowState ~= nil) and Strategy.GetThreatLaneShadowState(bot) or nil
			if sh ~= nil and sh.active and sh.canCutWave and sh.waveCutLoc ~= nil
			and (bestLaneFront == nil or GetUnitToLocationDistance(bot, sh.waveCutLoc) + 1200 < GetUnitToLocationDistance(bot, bestLaneFront)) then
				bestLane, bestLaneFront = nil, sh.waveCutLoc
			end

			-- Unified farm-efficiency selection: evaluate safe neutral camp FIRST alongside safe lane wave,
			-- so finishing a camp chains into an adjacent live camp (<=1650u) instead of marathon-walking
			-- 3000-5800u across the map past live camps!
			if behindMid and myPos == 3 and carriesNeedFarm then
				if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil
				and (isLocContestedByHigherPriorityAlly(state.preferedCamp.cattr.location, 2, 1150, 950)
					or J.Site.IsCampDangerous(bot, state.preferedCamp)) then state.preferedCamp = nil end
				if state.preferedCamp == nil then state.preferedCamp = pickUncontestedVacantCamp(state.availableCamp, 2, 1150, 950, 4400) end
			elseif behindMid and myPos <= 2 then
				if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil then
					local pLocB = state.preferedCamp.cattr.location
					local _, pSafeB = Strategy.GetSafeFarmScore(bot, pLocB, false)
					if not pSafeB or Strategy.IsLocationThreatenedByEnemyCoreOrGroup(bot, pLocB) then state.preferedCamp = nil end
				end
				if state.preferedCamp == nil then state.preferedCamp = Strategy.PickBestSafeNeutralCamp(bot, state.availableCamp) end
			elseif state.preferedCamp == nil then
				state.preferedCamp = Strategy.PickControlZoneNeutralCamp(bot, state.availableCamp)
			end
			if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil
			and Strategy.CanSoloCrossHalfCourt ~= nil and not Strategy.CanSoloCrossHalfCourt(bot, state.preferedCamp.cattr.location) then
				state.preferedCamp = nil
			end

			local hasCampSustainF = (bot:GetHealthRegen() or 0) >= 14 or J.HasItem(bot, 'item_lifesteal') or J.HasItem(bot, 'item_mask_of_madness')
				or J.HasItem(bot, 'item_vladmir') or J.HasItem(bot, 'item_satanic') or J.HasItem(bot, 'item_vanguard') or J.HasItem(bot, 'item_crimson_guard')
				or J.HasItem(bot, 'item_heart') or J.HasItem(bot, 'item_tranquil_boots') or J.HasItem(bot, 'item_bloodstone')
			local lowHpNoCampSustain = (not hasCampSustainF) and (J.GetHP(bot) < 0.40 or bot:GetHealth() <= 400)
			local preferCampOverWave = false
			if not lowHpNoCampSustain and state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil and not J.Site.IsCampDangerous(bot, state.preferedCamp) then
				local cDist = GetUnitToLocationDistance(bot, state.preferedCamp.cattr.location)
				if bestLaneFront == nil or state.farmState == FARM_STATE_FARM then
					preferCampOverWave = true
				else
					local wDist = GetUnitToLocationDistance(bot, bestLaneFront)
					local wNearBase = ourAncLocF ~= nil and J.GetDistance(bestLaneFront, ourAncLocF) <= 5600
					local waveBias = wNearBase and 1250 or 900
					preferCampOverWave = (cDist <= 2800 and cDist + waveBias < wDist) or (cDist + 650 < wDist and cDist <= 2200)
				end
			end

			if bestLaneFront ~= nil and not preferCampOverWave then
				state.farmTargetKind = "lane_wave"
				state.targetLane = bestLane
				state.preferedCamp = nil
				bot.farmLocation = bestLaneFront
				return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.48, 0.82), nFarmCap)
			end
			if state.preferedCamp == nil and behindMid and myPos == 3 and carriesNeedFarm then
				return BOT_MODE_DESIRE_NONE
			end

			if state.preferedCamp ~= nil then
				-- Don't farm a camp where an ally is already farming -> repick cleanly via half-court-safe picker!
				local nCampAllies = J.GetAlliesNearLoc(state.preferedCamp.cattr.location, 800)
				for _, ally in pairs(nCampAllies) do
					if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion()
					and J.IsFarming(ally) then
						state.preferedCamp = nil
						break
					end
				end
				if state.preferedCamp == nil and myPos <= 2 then
					state.preferedCamp = Strategy.PickControlZoneNeutralCamp(bot, state.availableCamp)
				end
			end

			if state.preferedCamp ~= nil then
				if not J.Site.IsModeSuitableToFarm(bot)
				then
					return BOT_MODE_DESIRE_NONE
				elseif bot:GetHealth() <= 200 or lowHpNoCampSustain
				then
					state.teamTime = DotaTime()
					return BOT_MODE_DESIRE_VERYLOW
				elseif state.farmState == FARM_STATE_FARM
				then
					state.farmTargetKind = "camp"
					state.targetLane = nil
					return nActiveCampDesire
				else
					state.farmTargetKind = "camp"
					state.targetLane = nil
					bot.farmLocation = state.preferedCamp.cattr.location
					return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.50, 0.84), nFarmCap)
				end
			end
		end
	end

	if not J.IsInLaningPhase() and (bCore or (not carriesNeedFarm and (J.IsLateGame() or bot:GetLevel() >= 18))) then
		state.hLaneCreepList = bot:GetNearbyLaneCreeps(1600, true)
		if #state.hLaneCreepList > 0 and isLowHpExposedLoc(J.GetCenterOfUnits(state.hLaneCreepList)) then
			state.hLaneCreepList = {}
		end
		if behindMid and myPos == 3 and carriesNeedFarm then
			if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil
			and isLocContestedByHigherPriorityAlly(state.preferedCamp.cattr.location, 2, 1150, 950) then
				state.preferedCamp = nil
			end
			if state.preferedCamp == nil then
				state.preferedCamp = pickUncontestedVacantCamp(state.availableCamp, 2, 1150, 950, 4000)
			end
			if state.preferedCamp == nil and #state.hLaneCreepList == 0 then
				return BOT_MODE_DESIRE_NONE
			end
		elseif behindMid and myPos <= 2 then
			if state.preferedCamp == nil then
				state.preferedCamp = Strategy.PickBestSafeNeutralCamp(bot, state.availableCamp)
			end
		elseif state.preferedCamp == nil then
			state.preferedCamp = Strategy.PickControlZoneNeutralCamp(bot, state.availableCamp)
		end
		if state.farmState == FARM_STATE_FARM then
			local hasSust2 = (bot:GetHealthRegen() or 0) >= 14 or J.HasItem(bot, 'item_lifesteal') or J.HasItem(bot, 'item_mask_of_madness')
				or J.HasItem(bot, 'item_vladmir') or J.HasItem(bot, 'item_satanic') or J.HasItem(bot, 'item_vanguard') or J.HasItem(bot, 'item_crimson_guard') or J.HasItem(bot, 'item_heart')
			if hasSust2 or (J.GetHP(bot) >= 0.40 and bot:GetHealth() > 400) then
				return nActiveCampDesire
			end
			state.farmState = 0
		end
		if myPos <= 2 and not bClampForPush then
			local hasSust3 = (bot:GetHealthRegen() or 0) >= 14 or J.HasItem(bot, 'item_lifesteal') or J.HasItem(bot, 'item_mask_of_madness')
				or J.HasItem(bot, 'item_vladmir') or J.HasItem(bot, 'item_satanic') or J.HasItem(bot, 'item_vanguard') or J.HasItem(bot, 'item_crimson_guard') or J.HasItem(bot, 'item_heart')
			local canCampNow = hasSust3 or (J.GetHP(bot) >= 0.40 and bot:GetHealth() > 400)
			if (state.preferedCamp ~= nil and canCampNow) or #state.hLaneCreepList > 0 then
				return Min(0.74, nFarmCap)
			end
			-- All camps cleared near :45-:59 -> stage toward closest safe own-half lane wave (Invariant I-14/I-15)!
			local fbLane, fbLoc, fbScore = nil, nil, -999999
			for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
				local lf = GetLaneFrontLocation(GetTeam(), ln, 0)
				if lf ~= nil
				and not isLowHpExposedLoc(lf)
				and (Strategy.CanSoloCrossHalfCourt == nil or Strategy.CanSoloCrossHalfCourt(bot, lf))
				and #J.GetLastSeenEnemiesNearLoc(lf, 1800) == 0 then
					local scL = -GetUnitToLocationDistance(bot, lf) + (Strategy.GetCoreHalfSidePreference and Strategy.GetCoreHalfSidePreference(bot, lf) or 0)
					if scL > fbScore then fbScore, fbLane, fbLoc = scL, ln, lf end
				end
			end
			if fbLoc ~= nil then
				state.farmTargetKind = "lane_wave"
				state.targetLane = fbLane
				bot.farmLocation = fbLoc
				return Min(0.64, nFarmCap)
			end
		end
		if J.GetHP(bot) < 0.45 and state.preferedCamp == nil and #state.hLaneCreepList == 0 then
			return BOT_MODE_DESIRE_NONE
		end
		return Min(BOT_MODE_DESIRE_LOW, nFarmCap)
	end

	return BOT_MODE_DESIRE_NONE
end

return M
