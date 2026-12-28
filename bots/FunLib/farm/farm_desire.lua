local Utils = require(GetScriptDirectory() .. '/FunLib/utils')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')
local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local FarmSafety = require(GetScriptDirectory() .. '/FunLib/farm/farm_safety')

local M = {}

local DEFAULT_FARM_STATE_FARM = 1
local DEFAULT_COUNT_CD = 5.0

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
	J.Utils['GameStates']['defendPings'] = J.Utils['GameStates']['defendPings'] or { pingedTime = GameTime() }
	if GameTime() - J.Utils['GameStates']['defendPings'].pingedTime <= 5.0 then
		return BOT_MODE_DESIRE_NONE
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
	local blockedByPriorityMode = (not bAlive)
		or (J.IsDoingRoshan(bot) and bNotClone)
		or (J.IsDoingTormentor(bot) and bNotClone)
		or (bNotClone and (Strategy.GetTormentorLockLevel() ~= "none" or Strategy.IsRoshanCommitted() or Strategy.ShouldJoinPushCampaign(bot)))
		or DotaTime() < 50
		or ((botActiveMode == BOT_MODE_SECRET_SHOP
			or botActiveMode == BOT_MODE_RUNE
			or botActiveMode == BOT_MODE_WARD
			or botActiveMode == BOT_MODE_RETREAT
			or botActiveMode == BOT_MODE_OUTPOST) and botActiveModeDesire > 0)
	if blockedByPriorityMode then
		return BOT_MODE_DESIRE_NONE
	end

	-- Mid-early unclaimed lane-wave catch for Pos 4/5 (even during late laning 6:00-12:00!):
	-- When a core is dead/absent (including on another lane the support rotated to), catch the free
	-- lane creeps instead of letting gold & XP die to tower!
	if J.IsInLaningPhase() then
		local earlyCatchStart = J.IsModeTurbo() and (3.5 * 60) or (6 * 60)
		if J.GetPosition(bot) >= 4 and DotaTime() >= earlyCatchStart and J.GetHP(bot) > 0.42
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
							bot.farmLocation = waveLoc
							return 0.56
						end
					end
				end
			end
		end
		return BOT_MODE_DESIRE_NONE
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
	or (J.DoesTeamHaveAegis() and J.IsLateGame() and nAliveAllyCount >= 4)
	then
		return BOT_MODE_DESIRE_NONE
	end

	if state.teamPlayers == nil then state.teamPlayers = GetTeamPlayers(GetTeam()) end

	if DotaTime() < 50 or botActiveMode == BOT_MODE_RUNE then
		return 0.0
	end

	if safety.IsUnitAroundLocation(GetAncient(GetTeam()):GetLocation(), 3000)
	-- and aliveAllyCount >= aliveEnemyCount
	then
		return BOT_MODE_DESIRE_NONE
	end

	state.sec = math.floor(DotaTime()) % 60

	if not J.Role.IsCampRefreshDone()
	   and J.Role.GetAvailableCampCount() < J.Role.GetCampCount()
	   and (DotaTime() > 20 and state.sec > 0 and state.sec < 2)
	then
		J.Role['availableCampTable'], J.Role['campCount'] = J.Site.RefreshCamp(bot)
		J.Role['hasRefreshDone'] = true
	end

	if J.Role.IsCampRefreshDone() and state.sec > 52
	then
		J.Role['hasRefreshDone'] = false
	end

	state.availableCamp = J.Role['availableCampTable']

	local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
	if #nEnemyHeroes > 0 then
		if not bWeAreStronger then
			return BOT_MODE_DESIRE_NONE
		end

		for _, enemy in ipairs(nEnemyHeroes) do
			if J.IsValidHero(enemy) and enemy:GetAttackTarget() == bot then
				return BOT_MODE_DESIRE_NONE
			end
		end
	end

	local nAllyHeroes_attacking = {}
	for i = 1, #GetTeamPlayers(GetTeam()) do
		local member = GetTeamMember(i)
		if bot ~= member and J.IsValidHero(member) and J.IsInRange(bot, member, 1600) then
			local hTarget = member:GetAttackTarget()
			if J.IsGoingOnSomeone(member)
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
		if #nAllyHeroes_attacking + 1 >= #nInRangeEnemy then
			if not isBehindCore or Strategy.EvaluateAreaFight(atkCenter, 1500, bot).ratio >= 1.12 then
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
				and (J.IsChasingTarget(enemy, bot) or (enemy:GetAttackTarget() == member and J.GetHP(member) < 0.4 and (not isBehindCore or Strategy.EvaluateAreaFight(member:GetLocation(), 1400, bot).ratio >= 1.10)))
				then
					return BOT_MODE_DESIRE_NONE
				end
			end
		end
	end

	local vTeamFightLocation = J.GetTeamFightLocation(bot)
	if vTeamFightLocation ~= nil and GetUnitToLocationDistance(bot, vTeamFightLocation) < 2500 then
		if (bot:GetLevel() >= 18 or not J.IsCore(bot))
		and (not isBehindCore or Strategy.EvaluateAreaFight(vTeamFightLocation, 1600, bot).ratio >= 1.12) then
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

	if J.DoesTeamHaveAegis() and nAliveAllyCount >= 4 then
		return BOT_MODE_DESIRE_NONE
	end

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
	   or (bot:GetLevel() >= 23 and nAlliesCount >= 3)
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

	if state.teamTime > DotaTime() - 3.0 then return BOT_MODE_DESIRE_NONE end

	local aAliveCount = J.GetNumOfAliveHeroes(false)
	local eAliveCount = J.GetNumOfAliveHeroes(true)
	local aAliveCoreCount = J.GetAliveCoreCount(false)
	local eAliveCoreCount = J.GetAliveCoreCount(true)
	if eAliveCount == 0
	or aAliveCoreCount >= eAliveCoreCount
	or (aAliveCoreCount >= 1 and aAliveCount >= eAliveCount + 2)
	or J.IsLateGame()
	then
		-- Never force an active camp clearer (FARM_STATE_FARM) to abandon a half-dead neutral camp
		-- just because allies passed nearby, unless a real push/assemble is actually underway.
		if state.farmState ~= FARM_STATE_FARM
		and (state.beHighFarmer or (state.beNormalFarmer and J.IsMidGame()) or J.IsLateGame() or bot:GetNetWorth() >= 15000) then
			if bot:GetActiveMode() == BOT_MODE_ASSEMBLE then state.assembleTime = DotaTime() end
			if DotaTime() - state.assembleTime < 15.0 then return BOT_MODE_DESIRE_NONE end
			if J.IsTeamActivityCount(bot, 3) then return BOT_MODE_DESIRE_NONE end
		end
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

	local bViablePushWindow = (activeCamp ~= nil and activeCamp.active) or hgEval.allowed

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
	-- but may catch unclaimed pushed-in lane waves OR clear genuinely vacant nearby camps
	-- (>= 12m, Lv >= 7) that no allied core is farming, preventing support starvation & wasted map gold.
	if myPos >= 4 and carriesNeedFarm then
		local unclaimedWave = bot:GetNearbyLaneCreeps(1200, true)
		local waveLoc = (#unclaimedWave > 0) and J.GetCenterOfUnits(unclaimedWave) or nil
		if waveLoc ~= nil
		and J.GetHP(bot) > 0.42
		and not isLocContestedByHigherPriorityAlly(waveLoc, 3, 1300, 950, 1250) then
			state.hLaneCreepList = unclaimedWave
			state.preferedCamp = nil
			bot.farmLocation = waveLoc
			return 0.58
		end

		local nSupJungleStart = J.IsModeTurbo() and 7 * 60 or 12 * 60
		if DotaTime() >= nSupJungleStart
		and bot:GetLevel() >= 7
		and J.GetHP(bot) > 0.48
		and not bViablePushWindow
		and not J.IsDefending(bot)
		and J.Site.IsModeSuitableToFarm(bot) then
			if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil then
				local pLoc = state.preferedCamp.cattr.location
				if isLocContestedByHigherPriorityAlly(pLoc, 3, 2000, 1500)
				or J.Site.IsCampDangerous(bot, state.preferedCamp)
				or GetUnitToLocationDistance(bot, pLoc) > 2400 then
					state.preferedCamp = nil
				end
			end
			if state.preferedCamp == nil then
				state.preferedCamp = pickUncontestedVacantCamp(state.availableCamp, 3, 2200, 1600, 2200)
			end
			if state.preferedCamp ~= nil then
				bot.farmLocation = state.preferedCamp.cattr.location
				if state.farmState == FARM_STATE_FARM then
					return 0.56
				end
				return 0.44
			end
		end
		return BOT_MODE_DESIRE_NONE
	end

	local nFarmRampStart = J.IsModeTurbo() and 6 * 60 or 10 * 60
	local nFarmRampEnd   = J.IsModeTurbo() and 10 * 60 or 20 * 60
	local nBaseCapHi = (myPos <= 2) and 0.74 or 0.64
	local nBaseCapLo = (myPos <= 2) and 0.56 or 0.48
	local nFarmCap = RemapValClamped(DotaTime(), nFarmRampStart, nFarmRampEnd, nBaseCapLo, nBaseCapHi)
	local teamObj = Strategy.GetTeamObjective()
	local bRealTeamObj = (teamObj ~= nil and teamObj.active and not teamObj.isDefaultFocus)
	local bClampForPush = (bViablePushWindow and (hgEval.allowed or not Strategy.CanBotDeviateFromTeamObjective(bot)))
		or (bRealTeamObj and not behindMid and not Strategy.CanBotDeviateFromTeamObjective(bot))

	if bClampForPush then
		nFarmCap = math.min(nFarmCap, 0.34)
	elseif behindMid and myPos <= 2 and Strategy.CanBotDeviateFromTeamObjective(bot) then
		-- Behind-game split-farm doctrine: empower Pos 1 & Pos 2 to safely split-farm opposite quadrants & dodge enemy cores
		nFarmCap = math.max(nFarmCap, 0.72)
	elseif behindMid and myPos <= 2 then
		-- Another player occupies deviator slot during an active counter-push -> moderate farm cap
		nFarmCap = math.min(nFarmCap, 0.54)
	elseif behindMid and myPos == 3 then
		-- Mid-game behind: Pos 3 prioritizes creating space / 3-man smoke ganks with Pos 4/5 over passive jungling
		nFarmCap = math.min(nFarmCap, 0.42)
	elseif not bViablePushWindow and (czState.hasSafeHomeControl or czState.hasInvasionControl) then
		-- Active Control Zone (tower-protected home jungle OR exposed enemy quadrant) with no siege -> farm aggressively!
		nFarmCap = math.max(nFarmCap, (myPos <= 2) and 0.70 or 0.60)
	end

	-- Sticky camp finish lock: once a core has already engaged a neutral camp (`FARM_STATE_FARM`),
	-- hold desire strong enough to finish the camp cleanly unless a real fight/push/HG siege interrupts!
	local nActiveCampDesire = bViablePushWindow and nFarmCap or math.max(nFarmCap, (myPos <= 2) and 0.78 or 0.68)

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

	-- Pause farming to defend threatened Tier 3+/Base towers (unless unassigned carry during 3-man HG defense!) or defendable T2
	local team = GetTeam()
	local t3PlusSlots = hg3ManSkip and { TOWER_BASE_1, TOWER_BASE_2 } or { TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3, TOWER_BASE_1, TOWER_BASE_2 }
	for _, slot in pairs(t3PlusSlots) do
		local tw = GetTower(team, slot)
		if tw ~= nil and tw:IsAlive() then
			local nEnemiesAtTower = J.GetLastSeenEnemiesNearLoc(tw:GetLocation(), 1600)
			if #nEnemiesAtTower >= 1 then
				return BOT_MODE_DESIRE_NONE
			end
		end
	end
	if not (behindMid and myPos <= 2) then
		local t2Slots = { TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 }
		for _, slot in pairs(t2Slots) do
			local tw = GetTower(team, slot)
			if tw ~= nil and tw:IsAlive() and tw:GetHealth() < tw:GetMaxHealth() and not Strategy.IsTowerUndefendable(tw) then
				local nEnemiesAtTower = J.GetLastSeenEnemiesNearLoc(tw:GetLocation(), 1400)
				if #nEnemiesAtTower >= 2 then
					return BOT_MODE_DESIRE_NONE
				end
			end
		end
	end

	local nCZFarmStart = J.IsModeTurbo() and 6 * 60 or 10 * 60
	local nCoreFarmMinTime = J.IsModeTurbo() and 5.5 * 60 or 9 * 60
	local bCoreNeedsItems = (myPos <= 3 and (bot:GetNextItemPurchaseValue() > 0 or not bot:HasModifier("modifier_item_moon_shard_consumed")))
	local bAllowControlZoneFarm = (not bViablePushWindow) and bCoreNeedsItems and (DotaTime() > nCZFarmStart)
	if GetGameMode() ~= GAMEMODE_MO
	and (J.Site.IsTimeToFarm(bot) or bAllowControlZoneFarm or (myPos <= 3 and DotaTime() > nCoreFarmMinTime and not bViablePushWindow))
	and not J.IsDefending(bot)
	and (bot:GetUnitName() ~= 'npc_dota_hero_lone_druid_bear' or (bot:HasScepter() and not J.IsValid(LoneDruid.hero)))
	and (DotaTime() > 8 * 60 or bot:GetLevel() >= 8 or (bot:GetAttackRange() < 220 and bot:GetLevel() >= 6))
	and (networthAdvantage < 6000 or bAllowControlZoneFarm)
	and (not J.IsLateGame() or (behindMid and myPos <= 2) or bAllowControlZoneFarm)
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
			bot.farmLocation = J.GetCenterOfUnits(state.hLaneCreepList)
			return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.45, BOT_MODE_DESIRE_HIGH), nFarmCap)
		else
			-- Early game (or Control-Zone wave shove): prefer safe lane waves that are close,
			-- and when holding Map Control, invade & clear exposed enemy jungle camps!
			local bEarlyGame = (DotaTime() < (J.IsModeTurbo() and 13 * 60 or 25 * 60))
				and bot:GetNetWorth() < 15000
			local nDeaths = GetHeroDeaths(bot:GetPlayerID())

			-- When behind, Pos 1/2 carries pick the SAFEST lane FAR from enemy cores/groups & split from each other!
			if (bEarlyGame and nDeaths < 5) or (behindMid and myPos <= 2) then
				local bestLane = nil
				local bestDist = 99999
				local bestSafeScore = -999999
				for _, lane in pairs({LANE_TOP, LANE_MID, LANE_BOT}) do
					local laneFront = GetLaneFrontLocation(GetTeam(), lane, 0)
					local dist = GetUnitToLocationDistance(bot, laneFront)
					local nEnemiesAtLane = J.GetLastSeenEnemiesNearLoc(laneFront, 1800)
					local laneSafe = Strategy.IsLaneLocationSafeToFarm(lane, laneFront)
					if #nEnemiesAtLane == 0 and laneSafe then
						if behindMid and myPos <= 2 then
							if not Strategy.IsLocationThreatenedByEnemyCoreOrGroup(bot, laneFront) then
								local sc, isSafe = Strategy.GetSafeFarmScore(bot, laneFront, true)
								if isSafe and sc > bestSafeScore then
									bestSafeScore = sc
									bestLane = lane
								end
							end
						elseif dist < bestDist and (not czState.hasMapControl or dist <= 3200) then
							bestDist = dist
							bestLane = lane
						end
					end
				end

				if bestLane then
					local laneFront = GetLaneFrontLocation(GetTeam(), bestLane, 0)
					bot.farmLocation = laneFront
					return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.42, BOT_MODE_DESIRE_HIGH), nFarmCap)
				end
			end

			-- Neutral camp selection:
			--   * Behind-game Pos 3: leave camps near alive Pos 1/2 carries alone, but DO farm
			--     uncontested vacant camps (never globally lock Pos 3 out of the whole map!).
			--   * Behind-game Pos 1/2: pick safest neutral camps away from enemy threats.
			--   * Control-Zone / Ahead / Even: prioritize invading & stripping enemy jungle camps
			--     inside captured Control-Zone quadrants (2x net worth swing)!
			if behindMid and myPos == 3 and carriesNeedFarm then
				if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil
				and (isLocContestedByHigherPriorityAlly(state.preferedCamp.cattr.location, 2, 1900, 1500)
					or J.Site.IsCampDangerous(bot, state.preferedCamp)) then
					state.preferedCamp = nil
				end
				if state.preferedCamp == nil then
					state.preferedCamp = pickUncontestedVacantCamp(state.availableCamp, 2, 2000, 1600, 3600)
				end
				if state.preferedCamp == nil then
					return BOT_MODE_DESIRE_NONE
				end
			elseif behindMid and myPos <= 2 then
				if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil and Strategy.IsLocationThreatenedByEnemyCoreOrGroup(bot, state.preferedCamp.cattr.location) then
					state.preferedCamp = nil
				end
				if state.preferedCamp == nil then
					state.preferedCamp = Strategy.PickBestSafeNeutralCamp(bot, state.availableCamp)
				end
			elseif state.preferedCamp == nil then
				state.preferedCamp = Strategy.PickControlZoneNeutralCamp(bot, state.availableCamp)
					or J.Site.GetClosestNeutralSpwan(bot, state.availableCamp)
			end

			if state.preferedCamp ~= nil then
				-- Don't farm a camp where an ally is already farming
				local nCampAllies = J.GetAlliesNearLoc(state.preferedCamp.cattr.location, 800)
				for _, ally in pairs(nCampAllies) do
					if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion()
					and J.IsFarming(ally) then
						state.preferedCamp = nil
						return BOT_MODE_DESIRE_NONE
					end
				end

				if not J.Site.IsModeSuitableToFarm(bot)
				then
					return BOT_MODE_DESIRE_NONE
				elseif bot:GetHealth() <= 200
				then
					state.teamTime = DotaTime()
					return BOT_MODE_DESIRE_VERYLOW
				elseif state.farmState == FARM_STATE_FARM
				then
					return nActiveCampDesire
				else
					local farmDistance = GetUnitToLocationDistance(bot, state.preferedCamp.cattr.location)
					bot.farmLocation = state.preferedCamp.cattr.location
					return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.45, BOT_MODE_DESIRE_VERYHIGH), nFarmCap)
				end
			end
		end
	end

	if not J.IsInLaningPhase() and (bCore or (not carriesNeedFarm and (J.IsLateGame() or bot:GetLevel() >= 18))) then
		state.hLaneCreepList = bot:GetNearbyLaneCreeps(1600, true)
		if behindMid and myPos == 3 and carriesNeedFarm then
			if state.preferedCamp ~= nil and state.preferedCamp.cattr ~= nil
			and isLocContestedByHigherPriorityAlly(state.preferedCamp.cattr.location, 2, 1900, 1500) then
				state.preferedCamp = nil
			end
			if state.preferedCamp == nil then
				state.preferedCamp = pickUncontestedVacantCamp(state.availableCamp, 2, 2000, 1600, 3200)
			end
			if state.preferedCamp == nil and #state.hLaneCreepList == 0 then
				return BOT_MODE_DESIRE_NONE
			end
		elseif behindMid and myPos <= 2 then
			if state.preferedCamp == nil then state.preferedCamp = Strategy.PickBestSafeNeutralCamp(bot, state.availableCamp) end
		elseif state.preferedCamp == nil then
			state.preferedCamp = Strategy.PickControlZoneNeutralCamp(bot, state.availableCamp)
				or J.Site.GetClosestNeutralSpwan(bot, state.availableCamp)
		end
		if state.farmState == FARM_STATE_FARM then
			return nActiveCampDesire
		end
		return Min(BOT_MODE_DESIRE_LOW, nFarmCap)
	end

	return BOT_MODE_DESIRE_NONE
end

return M
