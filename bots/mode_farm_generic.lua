if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or GetBot():IsIllusion() then
	return;
end

local Utils = require( GetScriptDirectory()..'/FunLib/utils' )
local Version = require(GetScriptDirectory()..'/FunLib/version')
local Localization = require( GetScriptDirectory()..'/FunLib/localization' )
local Customize = require( GetScriptDirectory()..'/Customize/general' )

local bot = GetBot();
local X = {}
local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy')
local RB = Vector(-7174.000000, -6671.00000, 0.000000)
local DB = Vector(7023.000000, 6450.000000, 0.000000)

local botName = bot:GetUnitName();
local sec = 0;
local preferedCamp = nil;
local availableCamp = {};
local hLaneCreepList = {};
local farmState = 0;
local FARM_STATE_NONE = 0;
local FARM_STATE_FARM = 1;
local teamPlayers = nil;
local nLaneList = {LANE_TOP, LANE_MID, LANE_BOT};
local assembleTime = 0;
local teamTime = 0;

local countTime = 0;
local countCD = 5.0;
local allyKills = 0;
local enemyKills = 0;

local nLostCount = RandomInt(35,45);
local nWinCount = RandomInt(24,34);

local bInitDone = false;
local beNormalFarmer = false;
local beHighFarmer = false;
local beVeryHighFarmer = false;
local team = GetTeam()
local isChangePosMessageDone = false
local nH, nB = J.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
local lastAnnouncePrintedTime = 0
local numberAnnouncePrinted = 1
local announcementGap = 6
local hasPickedOneAnnouncer = false
local CleanupCachedVarsTime = -100

local runTime = 0;
local shouldRunTime = 0
local runMode = false;


if bot.farmLocation == nil then bot.farmLocation = bot:GetLocation() end

function GetDesire()
	-- local cacheKey = 'GetFarmDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.4)
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	local res = GetDesireHelper()
	-- J.Utils.SetCachedVars(cacheKey, res)
	return res
end

function GetDesireHelper()
	-- Utils.PrintPings(0.15)

	if DotaTime() - CleanupCachedVarsTime > Utils.CachedVarsCleanTime then
		Utils.CleanupCachedVars()
		CleanupCachedVarsTime = DotaTime()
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
			runTime = 0;
			runMode = false;
			return BOT_MODE_DESIRE_NONE
		end

		if runTime ~= 0
			and DotaTime() < runTime + shouldRunTime
		then
			return BOT_MODE_DESIRE_ABSOLUTE * 1.1;
		else
			runTime = 0;
			runMode = false;
		end
		
		shouldRunTime = X.ShouldRun(bot);
		if shouldRunTime ~= 0
		then
			if runTime == 0 then 
				runTime = DotaTime(); 
				runMode = true;
				preferedCamp = nil;
				bot:Action_ClearActions(true);
			end
			return BOT_MODE_DESIRE_ABSOLUTE * 1.1;
		end
	end

	if not bInitDone
	then
		bInitDone = true
		beNormalFarmer = J.GetPosition(bot) == 3
		beHighFarmer = J.GetPosition(bot) == 2
		beVeryHighFarmer = J.GetPosition(bot) == 1
	end

	local LoneDruid = J.CheckLoneDruid()
    local botActiveMode = bot:GetActiveMode()
	local botActiveModeDesire = bot:GetActiveModeDesire()
    local bAlive = bot:IsAlive()
	local bNotClone = not bot:HasModifier('modifier_arc_warden_tempest_double') and not J.IsMeepoClone(bot)

	-- Early exits first (cheap checks before expensive queries)
    if not bAlive
	or J.IsInLaningPhase()
	or (J.IsDoingRoshan(bot) and bNotClone)
	or (J.IsDoingTormentor(bot) and bNotClone)
	or (bNotClone and (Strategy.GetTormentorLockLevel() ~= "none" or Strategy.IsRoshanCommitted() or Strategy.ShouldJoinPushCampaign(bot)))
    or DotaTime() < 50
    or ((botActiveMode == BOT_MODE_SECRET_SHOP
		or botActiveMode == BOT_MODE_RUNE
		or botActiveMode == BOT_MODE_WARD
		or botActiveMode == BOT_MODE_RETREAT
		or botActiveMode == BOT_MODE_OUTPOST) and botActiveModeDesire > 0)
    then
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
	
	if teamPlayers == nil then teamPlayers = GetTeamPlayers(GetTeam()) end

	if DotaTime() < 50 or botActiveMode == BOT_MODE_RUNE then
		return 0.0
	end
	
	if X.IsUnitAroundLocation(GetAncient(GetTeam()):GetLocation(), 3000) 
	-- and aliveAllyCount >= aliveEnemyCount
	then
		return BOT_MODE_DESIRE_NONE;
	end
	
	sec = math.floor(DotaTime()) % 60;
	
	if not J.Role.IsCampRefreshDone()
	   and J.Role.GetAvailableCampCount() < J.Role.GetCampCount()
	   and ( DotaTime() > 20 and  sec > 0 and sec < 2 )  
	then
		J.Role['availableCampTable'], J.Role['campCount'] = J.Site.RefreshCamp(bot);
		J.Role['hasRefreshDone'] = true;
	end
	
	if J.Role.IsCampRefreshDone() and sec > 52
	then
		J.Role['hasRefreshDone'] = false;
	end
	
	availableCamp = J.Role['availableCampTable'];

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
	for i = 1, #GetTeamPlayers( GetTeam() ) do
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
    for i = 1, #GetTeamPlayers( GetTeam() ) do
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
						if preferedCamp == nil then preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp) end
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
						if preferedCamp == nil then preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp) end
                        return RemapValClamped(J.GetHP(bot), 0.2, 0.7, BOT_MODE_DESIRE_MODERATE, BOT_MODE_DESIRE_VERYHIGH)
                    end
                end
            end
        end
    end
	
	if J.DoesTeamHaveAegis() and nAliveAllyCount >= 4 then
		return BOT_MODE_DESIRE_NONE;
	end
		
	if DotaTime() > countTime + countCD
	then
		countTime  = DotaTime();
		allyKills  = J.GetNumOfTeamTotalKills(false);
		enemyKills = J.GetNumOfTeamTotalKills(true);

		
		if enemyKills > allyKills + nLostCount and J.Role.NotSayRate() 
		then
			J.Role['sayRate'] = true;
			if RandomInt(1,6) < 3 
			then
				bot:ActionImmediate_Chat(Localization.Get('say_will_lose'),true);
			else
				bot:ActionImmediate_Chat(Localization.Get('say_will_lose_2'),true);
			end
		end
		if allyKills > enemyKills + nWinCount and J.Role.NotSayRate() 
		then
		    J.Role['sayRate'] = true;
			if RandomInt(1,6) < 3 
			then
				bot:ActionImmediate_Chat(Localization.Get('say_will_win'),true);
			else
				bot:ActionImmediate_Chat(Localization.Get('say_will_win_2'),true);
			end
		end
	
	end
	if allyKills > enemyKills + 20 and nAliveAllyCount >= 4
	then return BOT_MODE_DESIRE_NONE; end

	-- Immediately yield farming when assigned to defend, in a gank squad, or our high ground/Ancient is under attack
	-- (During manageable-deficit 3-man HG defense, unassigned split-farming carries keep farming unless Ancient is threatened!)
	local ourAncFarm = GetAncient(team)
	local enemiesAtAncFarm = (ourAncFarm ~= nil) and J.Utils.CountEnemyHeroesNear(ourAncFarm:GetLocation(), 1650) or 0
	local hg3ManSkip = Strategy.IsHighGround3ManActive() and not Strategy.IsAssignedDefender(bot) and enemiesAtAncFarm == 0
	if Strategy.IsAssignedDefender(bot)
	or Strategy.IsInGankSquad(bot)
	or enemiesAtAncFarm >= 1
	or (not hg3ManSkip and (
		J.Utils.CountEnemyHeroesOnHighGround(team) >= 1
		or (ourAncFarm ~= nil and J.Utils.CountEnemyHeroesNear(ourAncFarm:GetLocation(), 2600) >= 1)
	))
	then
		return BOT_MODE_DESIRE_NONE
	end

	local nAlliesCount = J.GetAllyCount(bot,1400);
	if nAlliesCount >= 4
	   or (bot:GetLevel() >= 23 and nAlliesCount >= 3)
	   or GetRoshanDesire() > BOT_MODE_DESIRE_VERYHIGH
	then
		local nNeutrals = bot:GetNearbyNeutralCreeps( bot:GetAttackRange() ); 
		if #nNeutrals == 0 
		then 
		    teamTime = DotaTime();
		end
	end

    local hItem = J.IsItemAvailable('item_hand_of_midas')
    if J.IsInAllyArea(bot) and J.CanCastAbility(hItem) then
        if preferedCamp == nil then preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp) end;
        return RemapValClamped(J.GetHP(bot), 0.2, 0.7, BOT_MODE_DESIRE_MODERATE, BOT_MODE_DESIRE_VERYHIGH)
    end

	if J.IsDefending(bot) and botActiveModeDesire >= 0.75 then
		local nDefendLane, nDefendDesire = J.GetMostDefendLaneDesire()
		local vDefendLocation  = GetLaneFrontLocation(GetTeam(), nDefendLane, -600)
		local nDefendAllies = J.GetAlliesNearLoc(vDefendLocation, 2200)

		local nNeutrals = bot:GetNearbyNeutralCreeps(Min(bot:GetAttackRange(), 1600))

		if #nNeutrals == 0 and #nDefendAllies >= 2 and (not beVeryHighFarmer or bot:GetLevel() >= 15 or J.IsLateGame()) then
		    teamTime = DotaTime()
		end
	end

	if teamTime > DotaTime() - 3.0 then return BOT_MODE_DESIRE_NONE end

	local aAliveCount = J.GetNumOfAliveHeroes(false)
    local eAliveCount = J.GetNumOfAliveHeroes(true)
    local aAliveCoreCount = J.GetAliveCoreCount(false)
    local eAliveCoreCount = J.GetAliveCoreCount(true)
	if eAliveCount == 0
	or aAliveCoreCount >= eAliveCoreCount
	or (aAliveCoreCount >= 1 and aAliveCount >= eAliveCount + 2)
	or J.IsLateGame()
	then
		if (beHighFarmer or (beNormalFarmer and J.IsMidGame()) or J.IsLateGame() or bot:GetNetWorth() >= 15000) then
			if bot:GetActiveMode() == BOT_MODE_ASSEMBLE then assembleTime = DotaTime() end
			if DotaTime() - assembleTime < 15.0 then return BOT_MODE_DESIRE_NONE end
			if J.IsTeamActivityCount(bot, 3)	then return BOT_MODE_DESIRE_NONE end
		end
	end

	-- Gradual farm desire cap: ramps from 0.35 during laning to 0.5 by 20min (turbo: 14min),
	-- and yields cleanly ONLY when a committed team push campaign is active or team is strong enough to push.
	local timeline = Strategy.GetPushTimelineState()
	local hgEval = Strategy.EvaluateHighGroundPush()
	local activeCamp = Strategy.GetActivePushCampaign()
	local teamPower = Strategy.EvaluateTeamCombatPower()
	local behindMid = Strategy.IsBehindMidGame()
	local myPos = J.GetPosition(bot)
	local carriesNeedFarm = Strategy.HasActiveCarryFarmers()

	-- Role farm discipline: Pos 4/5 supports NEVER eat allied jungle while Pos 1/2 carries still need farm!
	-- They may only catch an unclaimed pushed-in lane wave when no Pos 1/2/3 core is nearby.
	if myPos >= 4 and carriesNeedFarm then
		local unclaimedWave = bot:GetNearbyLaneCreeps(1100, true)
		local coreNearby = false
		if #unclaimedWave > 0 then
			for i = 1, 5 do
				local m = GetTeamMember(i)
				if m ~= nil and not m:IsNull() and m ~= bot and m:IsAlive() and J.GetPosition(m) <= 3 then
					if GetUnitToUnitDistance(m, bot) <= 2200 then
						coreNearby = true
						break
					end
				end
			end
		end
		if #unclaimedWave > 0 and not coreNearby and J.GetHP(bot) > 0.45 then
			hLaneCreepList = unclaimedWave
			bot.farmLocation = J.GetCenterOfUnits(hLaneCreepList)
			return 0.36
		end
		return BOT_MODE_DESIRE_NONE
	end

	local nFarmRampStart = J.IsModeTurbo() and 6 * 60 or 10 * 60
	local nFarmRampEnd   = J.IsModeTurbo() and 10 * 60 or 20 * 60
	local nFarmCap = RemapValClamped(DotaTime(), nFarmRampStart, nFarmRampEnd, 0.35, 0.5)
	local teamObj = Strategy.GetTeamObjective()
	if (activeCamp ~= nil and activeCamp.active)
	or hgEval.allowed
	or (teamPower.ratio >= 0.88 and (timeline.pushT1Now or timeline.pushT2Now))
	or (teamObj ~= nil and teamObj.active and not behindMid and not Strategy.CanBotDeviateFromTeamObjective(bot)) then
		nFarmCap = math.min(nFarmCap, 0.34)
	elseif behindMid and myPos <= 2 and Strategy.CanBotDeviateFromTeamObjective(bot) then
		-- Behind-game split-farm doctrine: empower Pos 1 & Pos 2 to safely split-farm opposite quadrants & dodge enemy cores
		nFarmCap = math.max(nFarmCap, 0.62)
	elseif behindMid and myPos <= 2 then
		-- Another player occupies deviator slot during an active counter-push -> moderate farm cap
		nFarmCap = math.min(nFarmCap, 0.48)
	elseif behindMid and myPos == 3 then
		-- Mid-game behind: Pos 3 prioritizes creating space / 3-man smoke ganks with Pos 4/5 over passive jungling
		nFarmCap = math.min(nFarmCap, 0.38)
	end

	-- Alchemist Radiance-is-a-farming-item discipline:
	-- When holding naked Radiance without a real post-Radiance fighting item (Assault/BKB/Pipe/Shiva/SnY/Abyssal/etc.),
	-- prioritize farming that 1st fighting item quickly unless defending HG or locked onto Roshan/Tormentor!
	if botName == 'npc_dota_hero_alchemist'
	and J.HasItem(bot, 'item_radiance')
	and not (activeCamp ~= nil and activeCamp.active)
	and not hgEval.allowed
	and Strategy.GetTormentorLockLevel() == "none"
	and not Strategy.IsRoshanCommitted() then
		local okAlch, alchLib = pcall(require, GetScriptDirectory()..'/BotLib/hero_alchemist')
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

	if GetGameMode() ~= GAMEMODE_MO
	and J.Site.IsTimeToFarm(bot)
	and not J.IsDefending(bot)
	and (bot:GetUnitName() ~= 'npc_dota_hero_lone_druid_bear' or (bot:HasScepter() and not J.IsValid(LoneDruid.hero)))
	and (DotaTime() > 8 * 60 or bot:GetLevel() >= 8 or ( bot:GetAttackRange() < 220 and bot:GetLevel() >= 6 ))
	and networthAdvantage < 6000
	and (not J.IsLateGame() or (behindMid and myPos <= 2))
	then
		if J.GetDistanceFromEnemyFountain(bot) > 4000
		then
			hLaneCreepList = bot:GetNearbyLaneCreeps(1600, true);
			if #hLaneCreepList == 0
			   and J.IsInAllyArea( bot )
			   and X.IsNearLaneFront( bot )
			then
				hLaneCreepList = bot:GetNearbyLaneCreeps(1600, false);
			end
		end;

		if #hLaneCreepList > 0
		then
			bot.farmLocation = J.GetCenterOfUnits(hLaneCreepList)
			return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.4, BOT_MODE_DESIRE_HIGH), nFarmCap)
		else
			-- Early game: prefer lane farming over jungle
			-- Lane creeps give more gold/XP per minute than jungle camps,
			-- especially before the bot has farming items.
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
						elseif dist < bestDist then
							bestDist = dist
							bestLane = lane
						end
					end
				end

				if bestLane then
					local laneFront = GetLaneFrontLocation(GetTeam(), bestLane, 0)
					bot.farmLocation = laneFront
					return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.35, BOT_MODE_DESIRE_HIGH), nFarmCap)
				end
			end

			-- Late game or dangerous lanes: farm jungle camps
			-- Behind-game: Pos 3 leaves allied-half safe jungle camps to Pos 1/2 carries!
			if behindMid and myPos == 3 and carriesNeedFarm then
				return BOT_MODE_DESIRE_NONE
			end
			if behindMid and myPos <= 2 then
				if preferedCamp ~= nil and preferedCamp.cattr ~= nil and Strategy.IsLocationThreatenedByEnemyCoreOrGroup(bot, preferedCamp.cattr.location) then
					preferedCamp = nil
				end
				if preferedCamp == nil then
					preferedCamp = Strategy.PickBestSafeNeutralCamp(bot, availableCamp)
				end
			elseif preferedCamp == nil then
				preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp)
			end

			if preferedCamp ~= nil then
				-- Don't farm a camp where an ally is already farming
				local nCampAllies = J.GetAlliesNearLoc(preferedCamp.cattr.location, 800)
				for _, ally in pairs(nCampAllies) do
					if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion()
					and J.IsFarming(ally) then
						return BOT_MODE_DESIRE_NONE
					end
				end

				if not J.Site.IsModeSuitableToFarm(bot)
				then
					return BOT_MODE_DESIRE_NONE;
				elseif bot:GetHealth() <= 200
					then
						teamTime = DotaTime();
						return BOT_MODE_DESIRE_VERYLOW;
				elseif farmState == FARM_STATE_FARM
					then
						return nFarmCap;
				else
					local farmDistance = GetUnitToLocationDistance(bot,preferedCamp.cattr.location);
					bot.farmLocation = preferedCamp.cattr.location
					return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.4, BOT_MODE_DESIRE_VERYHIGH), nFarmCap);
				end
			end
		end
	end

	if not J.IsInLaningPhase() and (bCore or (not carriesNeedFarm and (J.IsLateGame() or bot:GetLevel() >= 18))) then
		if behindMid and myPos == 3 and carriesNeedFarm then
			return BOT_MODE_DESIRE_NONE
		end
		hLaneCreepList = bot:GetNearbyLaneCreeps(1600, true)
		if behindMid and myPos <= 2 then
			if preferedCamp == nil then preferedCamp = Strategy.PickBestSafeNeutralCamp(bot, availableCamp) end
		elseif preferedCamp == nil then
			preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp)
		end
		return Min(BOT_MODE_DESIRE_LOW, nFarmCap)
	end

	return BOT_MODE_DESIRE_NONE
end


function OnStart()

end

function OnEnd()
	preferedCamp = nil;
	farmState = FARM_STATE_NONE;
	hLaneCreepList  = {};
	runMode = false;
	runTime = 0;
	bot:SetTarget(nil);
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "farm") then return end
	sec = math.floor(DotaTime()) % 60
	if runMode
	then
		if not bot:IsInvisible() and bot:GetLevel() >= 15
			and not bot:HasModifier('modifier_medusa_stone_gaze_facing')
		then
			local botAttackRange = bot:GetAttackRange();
			if botAttackRange > 1400 then botAttackRange = 1400 end;
			local runModeAllies = bot:GetNearbyHeroes(900,false,BOT_MODE_NONE);
			local runModeEnemyHeroes = bot:GetNearbyHeroes(botAttackRange +50,true,BOT_MODE_NONE);
			if J.IsValid(runModeEnemyHeroes[1])
				and #runModeAllies >= 2
				and not runModeEnemyHeroes[1]:IsAttackImmune()
				and botName ~= "npc_dota_hero_bristleback"
				and J.GetDistanceFromEnemyFountain(bot) > 2200
			then
				bot:Action_AttackUnit(runModeEnemyHeroes[1], true);
				return;
			end
			local runModeBarracks  = bot:GetNearbyBarracks(botAttackRange +150,true);
			if J.IsValid(runModeBarracks[1])
				and not bot:WasRecentlyDamagedByAnyHero(1.0)
				and not runModeBarracks[1]:IsAttackImmune()
				and not runModeBarracks[1]:IsInvulnerable()
				and not runModeBarracks[1]:HasModifier("modifier_fountain_glyph")
				and not runModeBarracks[1]:HasModifier("modifier_invulnerable")
				and not runModeBarracks[1]:HasModifier("modifier_backdoor_protection_active")
			then
				bot:Action_AttackUnit(runModeBarracks[1], true);
				return;
			end
		end
		if J.IsInAllyArea(bot) or J.GetDistanceFromEnemyFountain(bot) < 2600
		then
			if bot:GetTeam() == TEAM_RADIANT
			then
				bot:Action_MoveToLocation(RB);
				return;
			else
				bot:Action_MoveToLocation(DB);
				return;
			end
		else
			if bot:GetTeam() == TEAM_RADIANT
			then
			    local mLoc = J.GetLocationTowardDistanceLocation(bot,DB,-700);
				bot:Action_MoveToLocation(mLoc);
				return;
			else
			    local mLoc = J.GetLocationTowardDistanceLocation(bot,RB,-700);
				bot:Action_MoveToLocation(mLoc);
				return;
			end
		end
	end

	-- Ability-specific farm range detection
	local nEffectiveRange = bot:GetAttackRange()
	local StaticRemnant = bot:GetAbilityByName('storm_spirit_static_remnant')
	local Firefly = bot:GetAbilityByName('batrider_firefly')
	local ShadowWave = bot:GetAbilityByName('dazzle_shadow_wave')
	local InnerFire = bot:GetAbilityByName('huskar_inner_fire')
	if J.CanCastAbility(StaticRemnant) then
		nEffectiveRange = StaticRemnant:GetSpecialValueInt('static_remnant_radius')
	elseif J.CanCastAbility(Firefly) or bot:HasModifier('modifier_batrider_firefly') then
		nEffectiveRange = Firefly:GetSpecialValueInt('radius')
	elseif J.CanCastAbility(ShadowWave) then
		nEffectiveRange = ShadowWave:GetSpecialValueInt('damage_radius')
	elseif J.CanCastAbility(InnerFire) then
		nEffectiveRange = InnerFire:GetSpecialValueInt('radius')
	end

	hLaneCreepList = bot:GetNearbyLaneCreeps(900, true) -- always refresh to avoid stale data
	if hLaneCreepList ~= nil and #hLaneCreepList > 0 and J.IsValid(hLaneCreepList[1]) then
		-- Yield lane creeps to nearby human allies (pos 3+ unless no other core nearby)
		local bHumanNearby = false
		for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
			if J.IsValidHero(ally) and not ally:IsBot() and GetUnitToUnitDistance(bot, ally) <= 700 then
				bHumanNearby = true
				break
			end
		end
		if bHumanNearby and J.GetPosition(bot) > 2 and (J.GetPosition(bot) >= 4 or J.IsThereNonSelfCoreNearby(700)) then
			local allyCreeps = bot:GetNearbyLaneCreeps(900, false)
			local denyTarget = nil
			for _, c in ipairs(allyCreeps) do
				if J.IsValid(c)
				and c:GetHealth() < 0.5 * c:GetMaxHealth()
				and c:GetTeam() == bot:GetTeam()
				and string.find(c:GetUnitName(), 'npc_dota_creep_')
				then
					if denyTarget == nil or c:GetHealth() < denyTarget:GetHealth() then
						denyTarget = c
					end
				end
			end
			if J.IsValid(denyTarget) then
				bot:SetTarget(denyTarget)
				bot:Action_AttackUnit(denyTarget, true)
				return
			end
			local nNeutrals = bot:GetNearbyNeutralCreeps(800)
			local bHumanFarmingHere = false
			for _, ally2 in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
				if J.IsValidHero(ally2) and not ally2:IsBot()
				and #nNeutrals > 0
				and GetUnitToUnitDistance(ally2, nNeutrals[1]) <= 700 then
					bHumanFarmingHere = true
					break
				end
			end
			if #nNeutrals > 0 and not bHumanFarmingHere then
				bot:Action_AttackUnit(nNeutrals[1], true)
				return
			end
			bot:Action_MoveToLocation(GetLaneFrontLocation(GetTeam(), bot:GetAssignedLane(), -400))
			return
		end
		local farmTarget = J.Site.GetFarmLaneTarget(hLaneCreepList);
		local nSearchRange = bot:GetAttackRange() + 180
		if nSearchRange > 1600 then nSearchRange = 1600 end
		local nNeutrals = bot:GetNearbyNeutralCreeps(nSearchRange);
		if J.IsValid(farmTarget) and #nNeutrals == 0 then
			if farmTarget:GetTeam() ~= bot:GetTeam() then
				local nEnemyTowers = bot:GetNearbyTowers(1600, true)
				if J.IsValidBuilding(nEnemyTowers[1]) then
					if nEnemyTowers[1]:GetAttackTarget() == bot or bot:WasRecentlyDamagedByTower(5.0) then
						bot:Action_MoveToLocation(J.VectorAway(bot:GetLocation(), nEnemyTowers[1]:GetLocation(), 1600))
						return
					end
				end

				local nFarmRange = math.max(nEffectiveRange, bot:GetAttackRange())
				if GetUnitToUnitDistance(bot, farmTarget) > nFarmRange then
					bot:Action_MoveToLocation(farmTarget:GetLocation());
					return
				else
					bot:Action_AttackUnit(farmTarget, true);
					return
				end
			end
		end
	end

	bot._farm_repick_at = bot._farm_repick_at or 0
	if GameTime() >= (bot._farm_repick_at or 0) then
		bot._farm_repick_at = GameTime() + 1.0

		local old = preferedCamp
		if old then
			local oldDist = old and GetUnitToLocationDistance(bot, old.cattr.location) or 9e9
	
			local avail = J.Role['availableCampTable']
			local nearest = J.Site.GetClosestNeutralSpwan(bot, avail)
	
			if nearest then
				local newDist = GetUnitToLocationDistance(bot, nearest.cattr.location)
				-- switch if we save >800 units or ETA improves a lot and danger isn’t worse
				if newDist + 200 < oldDist and not J.Site.IsCampDangerous(bot, nearest) then
					preferedCamp = nearest
				end
			end
		else
			preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp);
		end
	end
	
	
	if preferedCamp == nil then preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp);end
	if preferedCamp ~= nil then
		local targetFarmLoc = preferedCamp.cattr.location;
		local cDist = GetUnitToLocationDistance(bot, targetFarmLoc);
		local nNeutrals = bot:GetNearbyCreeps(900, true);

		-- Don't steal farm from an ally already at this camp
		local nAllyNearCamp = J.GetAlliesNearLoc(targetFarmLoc, 800)
		local bAllyFarming = false
		for _, ally in pairs(nAllyNearCamp) do
			if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion()
			and J.IsFarming(ally) and J.IsAttacking(ally) then
				bAllyFarming = true
				break
			end
		end
		-- Supports always yield camps near allied cores regardless of momentary attack state
		if not bAllyFarming and J.GetPosition(bot) >= 4 then
			for _, ally in pairs(nAllyNearCamp) do
				if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() and J.IsCore(ally) then
					bAllyFarming = true
					break
				end
			end
		end
		if bAllyFarming and cDist > 400 then
			-- Pick a different camp instead
			J.Role['availableCampTable'], preferedCamp = J.Site.UpdateAvailableCamp(bot, preferedCamp, J.Role['availableCampTable']);
			availableCamp = J.Role['availableCampTable']
			preferedCamp = J.Site.GetClosestNeutralSpwan(bot, availableCamp)
			if preferedCamp == nil then return end
			targetFarmLoc = preferedCamp.cattr.location
			cDist = GetUnitToLocationDistance(bot, targetFarmLoc)
			nNeutrals = bot:GetNearbyCreeps(900, true)
		end

		-- Do not steal camps that a human ally is actively farming
		local nearestNeutral = nil
		local nearestDist = 99999
		for _, neutral in ipairs(nNeutrals) do
			if J.IsValid(neutral) and neutral:GetTeam() == TEAM_NEUTRAL then
				local d = GetUnitToUnitDistance(bot, neutral)
				if d < nearestDist then
					nearestDist = d
					nearestNeutral = neutral
				end
			end
		end
		if nearestNeutral ~= nil then
			for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
				if J.IsValidHero(ally) and not ally:IsBot()
				and GetUnitToUnitDistance(ally, nearestNeutral) <= 700 then
					return
				end
			end
		end

		-- Alchemist Radiance Double-Camp Farming & Opportunistic :53 Double-Stacking:
		-- Pull adjacent neutral camp into Acid Spray midpoint so both camps burn simultaneously!
		if botName == 'npc_dota_hero_alchemist' and J.HasItem(bot, 'item_radiance') then
			local okAlch, alchLib = pcall(require, GetScriptDirectory()..'/BotLib/hero_alchemist')
			if okAlch and alchLib ~= nil and type(alchLib.GetRadianceDoubleCampMove) == "function" then
				local doubleLoc = alchLib.GetRadianceDoubleCampMove(bot)
				if doubleLoc ~= nil then
					bot:Action_MoveToLocation(doubleLoc)
					return
				end
			end
		end

		if #nNeutrals >= 3 and cDist <= 600 and cDist > 240
		   and ( bot:GetLevel() >= 10 or not nNeutrals[1]:IsAncientCreep())
		then farmState = FARM_STATE_FARM end;

		if farmState == FARM_STATE_NONE
		   and ( J.IsValid(nNeutrals[1]) or #nNeutrals > 1)
		   and not J.IsRoshan(nNeutrals[1])
		   and ( bot:GetLevel() >= 10 or not nNeutrals[1]:IsAncientCreep())
		then

			if GetUnitToUnitDistance(bot,nNeutrals[1]) < bot:GetAttackRange() + 150
				and J.HasNotActionLast(4.0,'creep')
			then
				J.Role['availableCampTable'] = J.Site.UpdateCommonCamp(nNeutrals[1],J.Role['availableCampTable']);
			end

			-- Use ability-specific range for neutral farming too
			local nFarmRange = math.max(nEffectiveRange, bot:GetAttackRange())
			local farmTarget = J.Site.FindFarmNeutralTarget(nNeutrals)
			if J.IsValid(farmTarget)
			then
				bot:SetTarget(farmTarget);
				bot:Action_AttackUnit(farmTarget, true);
				return;
			elseif J.IsValid(nNeutrals[1]) then
				bot:SetTarget(nNeutrals[1]);
				bot:Action_AttackUnit(nNeutrals[1], true);
				return;
			end
			
		elseif  farmState == FARM_STATE_NONE
				and (#nNeutrals == 0 and GetUnitToLocationDistance(bot, targetFarmLoc) < 600)
		        and cDist > 240
		        and ( not X.IsLocCanBeSeen(targetFarmLoc) or cDist > 600 )
			then
				if J.IsValid(hLaneCreepList[1])
				then
					bot:Action_MoveToLocation( hLaneCreepList[1]:GetLocation() );
					return;
				end
				
				if X.CouldBlink(bot,targetFarmLoc) then return end;
				
				if X.CouldBlade(bot,targetFarmLoc) then return end;
							
				bot:Action_MoveToLocation(targetFarmLoc);
				return;
		else
			local neutralCreeps = bot:GetNearbyCreeps(1000, true); 
			
			if #neutralCreeps >= 2 then

				farmState = FARM_STATE_FARM;
				
				local farmTarget = J.Site.FindFarmNeutralTarget(neutralCreeps)
				if J.IsValid(farmTarget)
				then
					bot:SetTarget(farmTarget);
					bot:Action_AttackUnit(farmTarget, true);
					return;
				end
				
			elseif ( X.IsLocCanBeSeen(targetFarmLoc) and cDist <= 600 ) or cDist <= 240
				then
					
					farmState = FARM_STATE_NONE;
					J.Role['availableCampTable'], preferedCamp = J.Site.UpdateAvailableCamp(bot, preferedCamp, J.Role['availableCampTable']);
					availableCamp = J.Role['availableCampTable'];	
					preferedCamp  = J.Site.GetClosestNeutralSpwan(bot, availableCamp);


					local farmTarget = J.Site.FindFarmNeutralTarget(neutralCreeps)
					if J.IsValid(farmTarget)
					then
						bot:SetTarget(farmTarget);
						bot:Action_AttackUnit(farmTarget, true);
						return;
					end
			else
			
				local farmTarget = J.Site.FindFarmNeutralTarget(neutralCreeps)
				if J.IsValid(farmTarget)
				then
					bot:SetTarget(farmTarget);
					bot:Action_AttackUnit(farmTarget, true);
					return;
				end
				
				if cDist > 200 then bot:Action_MoveToLocation(targetFarmLoc) return end
			end
		end			
	end
	
	bot:Action_MoveToLocation( ( RB + DB )/2 );
	return;
end

function X.IsNearLaneFront( bot )
	local testDist = 1600;
	for _,lane in pairs(nLaneList)
	do
		local tFLoc = GetLaneFrontLocation(GetTeam(), lane, 0);
		if GetUnitToLocationDistance(bot,tFLoc) <= testDist
		then
		    return true;
		end		
	end
	return false;
end


function X.IsUnitAroundLocation(vLoc, nRadius)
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
	return false;
end

function X.CouldBlade(bot,nLocation) 
	local blade = J.IsItemAvailable("item_quelling_blade");
	if blade == nil then blade = J.IsItemAvailable("item_bfury"); end
	
	if blade ~= nil 
	   and blade:IsFullyCastable() 
	then
		local trees = bot:GetNearbyTrees(380);
		local dist = GetUnitToLocationDistance(bot,nLocation);
		local vStart = J.Site.GetXUnitsTowardsLocation(bot, nLocation, 32 );
		local vEnd  = J.Site.GetXUnitsTowardsLocation(bot, nLocation, dist - 32 );
		for _,t in pairs(trees)
		do
			if t ~= nil
			then
				local treeLoc = GetTreeLocation(t);
				local tResult = PointToLineDistance(vStart, vEnd, treeLoc);
				if tResult ~= nil 
				   and tResult.within 
				   and tResult.distance <= 96
				   and J.GetLocationToLocationDistance(treeLoc,nLocation) < dist
				then
					bot:Action_UseAbilityOnTree(blade, t);
					return true;
				end
			end			
		end
	end
	
	return false;
end


function X.CouldBlink(bot,nLocation)
	
	
	local maxBlinkDist = 1199;
	local blink = J.IsItemAvailable("item_blink");
	
	if botName == "npc_dota_hero_antimage"
	then
		blink = bot:GetAbilityByName( "antimage_blink" );
		maxBlinkDist = blink:GetSpecialValueInt('AbilityCastRange')
	end
	
	if botName == "npc_dota_hero_queenofpain"
	then
		blink = bot:GetAbilityByName( "queenofpain_blink" );
		maxBlinkDist = J.GetProperCastRange(false, bot, blink:GetCastRange())
	end
	
	if blink ~= nil 
	   and blink:IsFullyCastable() 
       and J.IsRunning(bot)
	then
		local bDist = GetUnitToLocationDistance(bot,nLocation);
		local maxBlinkLoc = J.Site.GetXUnitsTowardsLocation(bot, nLocation, maxBlinkDist );
		if bDist <= 600  -- recommend by oyster 2019/4/16
		then
			return false;
		elseif bDist < maxBlinkDist +1
			then
				if botName == "npc_dota_hero_antimage"
				then
					bot:Action_ClearActions(true);
		
					if not J.IsPTReady(bot,ATTRIBUTE_INTELLECT) 
					then
						J.SetQueueSwitchPtToINT(bot);
					end
							
					bot:ActionQueue_UseAbilityOnLocation(blink, nLocation);
									
					return true;
				end
			
				bot:Action_UseAbilityOnLocation(blink, nLocation);
				return true;
		elseif IsLocationPassable(maxBlinkLoc)
			then
				
				if botName == "npc_dota_hero_antimage"
				then
					bot:Action_ClearActions(true);
		
					if not J.IsPTReady(bot,ATTRIBUTE_INTELLECT) 
					then
						J.SetQueueSwitchPtToINT(bot);
					end
							
					bot:ActionQueue_UseAbilityOnLocation(blink, maxBlinkLoc);
									
					return true;
				end
				
				bot:Action_UseAbilityOnLocation(blink, maxBlinkLoc);
				return true;
		end
	end

	return false;
end


function X.IsLocCanBeSeen(vLoc)

	if GetUnitToLocationDistance(GetBot(),vLoc) < 180 then return true end
	
	local tempLocUp    = vLoc + Vector(5  ,0  );
	local tempLocDown  = vLoc + Vector(0  ,10 );
	local tempLocLeft  = vLoc + Vector(-15,0  );
	local tempLocRight = vLoc + Vector(0  ,-20);
	
	return IsLocationVisible(tempLocRight) 
		   and IsLocationVisible(tempLocLeft) 
	       and IsLocationVisible(tempLocUp) 
		   and IsLocationVisible(tempLocDown)
		   and IsRadiusVisible(vLoc,10)

end

function PickOneAnnouncer()
	if not hasPickedOneAnnouncer then
		for i, id in pairs(GetTeamPlayers(GetTeam())) do
			local hero = GetTeamMember(i)
			if hero ~= nil and hero.isAnnouncer then return end
		end
		bot.isAnnouncer = true
		hasPickedOneAnnouncer = true
		return
	end
end

function AnnounceMessages()
	if DotaTime() > 60 then return end

	local welcome_msgs = Localization.Get('welcome_msgs')
	if ((J.IsModeTurbo() and DotaTime() > -50 + team * 2) or (not J.IsModeTurbo() and DotaTime() > -75 + team * 2))
	and numberAnnouncePrinted < #welcome_msgs + 1
	and bot.isAnnouncer
	and DotaTime() < 0
	then
		if GameTime() - lastAnnouncePrintedTime >= announcementGap then
			local msg = welcome_msgs[numberAnnouncePrinted]
			local isFirstLine = numberAnnouncePrinted == 1
			if msg then
				bot:ActionImmediate_Chat(isFirstLine and msg .. Version.number or msg, nB == 0 or isFirstLine)
			end
			numberAnnouncePrinted = numberAnnouncePrinted + 1
			lastAnnouncePrintedTime = GameTime()
		end
	end

	if GetGameMode() ~= GAMEMODE_1V1MID and GetGameState() == GAME_STATE_PRE_GAME and bot.isBear == nil
	and (bot.announcedRole == nil or bot.announcedRole ~= J.GetPosition(bot)) then
		bot.announcedRole = J.GetPosition(bot)
		-- if GetTeam() == TEAM_DIRE then
		-- 	-- broken for 7.38 for now.
		-- 	return
		-- end
		bot:ActionImmediate_Chat(Localization.Get('say_play_pos')..J.GetPosition(bot), false)
	end
	if GetGameMode() ~= GAMEMODE_1V1MID
	and not isChangePosMessageDone
	and bot.isAnnouncer
	then
		local nH, nB = J.NumHumanBotPlayersInTeam()
		if DotaTime() >= 0 and nH > 0 and nB > 0
		then
			bot:ActionImmediate_Chat(Localization.Get('pos_select_closed'), true)
			isChangePosMessageDone = true
		end
	end
end


local enemyPids = nil;
function X.ShouldRun(bot)
	if bot:HasModifier('modifier_medusa_stone_gaze_facing') 
	then
		AttackTarget=bot:GetAttackTarget()
		if AttackTarget~=nil and AttackTarget:GetUnitName() == "npc_dota_hero_medusa"  
		and J.IsOtherAllyCanKillTarget( bot, AttackTarget )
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
	
	local botLevel    = bot:GetLevel();
	local botMode     = bot:GetActiveMode();
	local botTarget   = J.GetProperTarget(bot);
	local hEnemyHeroList = J.GetEnemyList(bot,1600);
	local hAllyHeroList  = J.GetAllyList(bot,1600);
	local enemyFountainDistance = J.GetDistanceFromEnemyFountain(bot);
	local enemyAncient = GetAncient(GetOpposingTeam());
	local enemyAncientDistance = GetUnitToUnitDistance(bot,enemyAncient);
	local aliveEnemyCount = J.GetNumOfAliveHeroes(true)
	local rushEnemyTowerDistance = 250;

	if enemyFountainDistance < 1000
	then
		return 2;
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
		and ( J.GetHP(bot) + J.GetMP(bot) < 1.7 )
	then
		return 3;
	end

	-- Do not hijack active RETREAT or normal LANING wave-farming/CS with legacy FARM(1.1) flee locks!
	-- (Legacy <8111u enemy-fountain & WasRecentlyDamagedByCreep blocks cancelled melee last-hits and
	-- yanked Earthshaker/Juggernaut out of lane ~20 times in 5 minutes; laning safety is governed by
	-- Strategy.EvaluateLaningThreat + mode_laning_generic + mode_retreat_generic.)
	if botMode == BOT_MODE_RETREAT and bot:GetActiveModeDesire() >= 0.70 then
		return 0
	end

	local nEnemyTowers = bot:GetNearbyTowers(898, true);
	local nEnemyBrracks = bot:GetNearbyBarracks(800,true);
	
	if #nEnemyBrracks >= 1 and aliveEnemyCount >= 2 and #hEnemyHeroList >= #hAllyHeroList
	then
		if #nEnemyTowers >= 2
		   or enemyAncientDistance <= 1314
		   or enemyFountainDistance <= 2828
		then
			return 2;
		end
	end
	

	if nEnemyTowers[1] ~= nil and botLevel < 16
		and botMode ~= BOT_MODE_LANING
		and botMode ~= BOT_MODE_RETREAT
	then
		if nEnemyTowers[1]:HasModifier("modifier_invulnerable") and aliveEnemyCount > 1
		then
			return 2.5;
		end
		
		if  enemyAncientDistance > 2100
			and enemyAncientDistance < GetUnitToUnitDistance(nEnemyTowers[1],enemyAncient) - rushEnemyTowerDistance
		then
			local nTarget = J.GetProperTarget(bot);
			if nTarget == nil
			then
				return 3.9;
			end
			
			if J.IsValidHero(nTarget) and aliveEnemyCount > 2
			then
				
				local assistAlly = false;
				
				for _,ally in pairs(hAllyHeroList)
				do
					if GetUnitToUnitDistance(ally,nTarget) <= ally:GetAttackRange() + 100
						and (ally:GetAttackTarget() == nTarget or ally:GetTarget() == nTarget)
					then
						assistAlly = true;
						break;
					end
				end
				
				if not assistAlly 
				then
					return 2.5;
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
		local nCloseEnemyTowers = bot:GetNearbyTowers(820, true);
		if nCloseEnemyTowers[1] ~= nil
			and nCloseEnemyTowers[1]:CanBeSeen()
			and nCloseEnemyTowers[1]:GetAttackTarget() == bot
			and not Strategy.CanTankTowerDamage(bot, nCloseEnemyTowers[1])
			and #hAllyHeroList <= 1
		then
			return 1.2;
		end
	end

	if #hAllyHeroList <= 1 
	   and botMode ~= BOT_MODE_TEAM_ROAM
	   and botMode ~= BOT_MODE_LANING
	   and botMode ~= BOT_MODE_RETREAT
	   and ( botLevel <= 1 or botLevel > 5 ) 
	   and bot:DistanceFromFountain() > 1400
	then
		if enemyPids == nil then
			enemyPids = GetTeamPlayers(GetOpposingTeam())
		end	
		local enemyCount = 0
		for i = 1, #enemyPids do
			local info = GetHeroLastSeenInfo(enemyPids[i])
			if info ~= nil then
				local dInfo = info[1]; 
				if dInfo ~= nil and dInfo.time_since_seen < 2.0  
					and GetUnitToLocationDistance(bot,dInfo.location) < 1000 
				then
					enemyCount = enemyCount +1;
				end
			end	
		end
		if (enemyCount >= 4 or #hEnemyHeroList >= 4) 
			and botMode ~= BOT_MODE_ATTACK
			and botMode ~= BOT_MODE_TEAM_ROAM
			and bot:GetCurrentMovementSpeed() > 300
		then
			local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
			if #nNearByHeroes < 2
	        then
				return 4;
			end
		end	
		if  botLevel >= 9 and botLevel <= 17  
			and (enemyCount >= 3 or #hEnemyHeroList >= 3) 
			and botMode ~= BOT_MODE_LANING
			and bot:GetCurrentMovementSpeed() > 300
		then
			local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
			if #nNearByHeroes < 2
	        then
				return 3;
			end
		end
		local nEnemy = bot:GetNearbyHeroes(800,true,BOT_MODE_NONE);
		for _,enemy in pairs(nEnemy)
		do
			if J.IsValid(enemy)
				and enemy:GetUnitName() == "npc_dota_hero_necrolyte"
				and enemy:GetMana() >= 200
				and J.GetHP(bot) < 0.45
				and enemy:IsFacingLocation(bot:GetLocation(),20)
			then
				return 3;
			end
		end
	end
	return 0
end

function X.IsThereT3Detroyed()
	
	local T3s = {
		TOWER_TOP_3,
		TOWER_MID_3,
		TOWER_BOT_3
	}
	
	for _,t in pairs(T3s) do
		local tower = GetTower(GetOpposingTeam(), t);
		if tower == nil or not tower:IsAlive() then
			return true;
		end
	end	
	return false;
end