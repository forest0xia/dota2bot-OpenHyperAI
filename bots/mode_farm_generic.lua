-- Load probe (which files stop at load: 20 'error in error handling' at every start).
print('[Load] mode_farm_generic start')
if GetBot():IsInvulnerable() or not GetBot():IsHero() or not string.find(GetBot():GetUnitName(), "hero") or GetBot():IsIllusion() then
	return;
end

local Utils = require( GetScriptDirectory()..'/FunLib/utils' )
local Objectives = require(GetScriptDirectory()..'/FunLib/objectives')
local FarmPlan = require(GetScriptDirectory()..'/FunLib/farm_plan') -- safe camp with the best gold/s
local Version = require(GetScriptDirectory()..'/FunLib/version')
local Localization = require( GetScriptDirectory()..'/FunLib/localization' )
local Customize = require( GetScriptDirectory()..'/Customize/general' )

local bot = GetBot();
local X = {}
local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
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

-- Why the farm wants nothing (the last zero, with its time): the laning
-- mode reports it when it wins after the laning stage with nothing to do
-- (Troll and Pangolier stood 5 s in it at desire 0.10-0.11 at 31-35 min,
-- 9106279973).
local function FarmNo(why)
	bot._farmNo, bot._farmNoT = why, DotaTime()
	return BOT_MODE_DESIRE_NONE
end

function GetDesire()
	if FarmPlan.NoteLife then pcall(FarmPlan.NoteLife, bot) end
	-- Losing to the camp itself: out (ancients nearly killed Arc Warden).
	if J.GetHP(bot) < 0.35 and #bot:GetNearbyNeutralCreeps(600) > 0 and bot:WasRecentlyDamagedByCreep(1.5) then
		return BOT_MODE_DESIRE_NONE
	end
	-- local cacheKey = 'GetFarmDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.4)
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	local res = GetDesireHelper()
	-- A camp we started: finish it (up to 12 s) unless an enemy hero is near.
	-- Slark hit a camp at 15:24, a push took over and he walked off, the camp
	-- half dead behind him (bot vs bot 9104356633).
	if bot:GetActiveMode() == BOT_MODE_FARM and J.GetHP(bot) > 0.4 then
		local started = false
		for _, n in pairs(bot:GetNearbyNeutralCreeps(500)) do
			if J.IsValid(n) and n:GetHealth() < n:GetMaxHealth() then started = true break end
		end
		local t = DotaTime()
		if started then
			bot._campHoldT = bot._campHoldT or t
			-- Not while chased: hit by a hero in the last 4 s, or one seen
			-- within 1600 in the last 3 s (fog too) - the hold kept a fleeing
			-- Gyrocopter in a camp next to Puck (9105560137, 24:35).
			local chased = bot:WasRecentlyDamagedByAnyHero(4.0)
			if not chased then
				for _, pid in pairs(GetTeamPlayers(GetOpposingTeam())) do
					if IsHeroAlive(pid) then
						local info = GetHeroLastSeenInfo(pid)
						local d = info and info[1]
						if d and d.time_since_seen < 3 and GetUnitToLocationDistance(bot, d.location) < 1600 then chased = true break end
					end
				end
			end
			if t - bot._campHoldT < 12 and not chased and #J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE) == 0 then
				res = math.max(res, 0.8)
			end
		else
			bot._campHoldT = nil
		end
	else
		bot._campHoldT = nil
	end
	-- At an open enemy tower (split push): hit the tower, not the camp next to it.
	if Objectives.SplitPushing(bot) then res = math.min(res, 0.6) end
	-- Team siege (team plan): the cores come out of the jungle.
	local TS = TeamPlanState and TeamPlanState[GetTeam()]
	if TS and TS.phase == 'siege' and TS.siegeAll and J.GetHP(bot) >= 0.3
	and not (Objectives.CarryFarming and Objectives.CarryFarming(bot)) then res = math.min(res, 0.6) end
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
		return FarmNo('defend ping')
	end

	if bot:IsAlive()
	then
		if runTime ~= 0
			and DotaTime() < runTime + shouldRunTime
		then
			bot._runUntil = runTime + shouldRunTime -- the mode report shows it as "run"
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
			bot._runUntil = runTime + shouldRunTime
			return BOT_MODE_DESIRE_ABSOLUTE * 1.1;
		end
	end

	-- Supports don't farm (jungle camps or lanes): pushing, wards and fights
	-- are their jobs (FunLib/team_plan.lua).
	-- Not while being chased: hit by a hero in the last 4 s, or low with
	-- enemies around lately (Bristleback stopped in a camp, low, chased).
	-- Chased, not just hit once: a hero's hit in the last 1.5 s with that
	-- hero (or another) still within 1000, or any hit in 4 s under 60% HP.
	-- One Mirana arrow switched the farm off for 4 s every time and the
	-- laning/retreat modes took the cores (Muerta 14-20% "laning" at 15-25
	-- min, 6k at 25:00, 9105761054).
	if bot:WasRecentlyDamagedByAnyHero(4.0) then
		local nearHero = #J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE) > 0
		if (bot:WasRecentlyDamagedByAnyHero(1.5) and nearHero) or J.GetHP(bot) < 0.6 then
			return FarmNo('chased (hit by a hero, low or one near)')
		end
	end
	if J.GetHP(bot) < 0.4 then
		for _, pid in pairs(GetTeamPlayers(GetOpposingTeam())) do
			if IsHeroAlive(pid) then
				local info = GetHeroLastSeenInfo(pid)
				local d = info and info[1]
				if d and d.time_since_seen < 5 and GetUnitToLocationDistance(bot, d.location) < 2000 then return FarmNo('under 40% HP, an enemy seen near') end
			end
		end
	end
	-- Supports never farm camps: they push lanes, ward and fight (late game
	-- too; they went to the jungle after 30:00 instead of pushing).
	if J.GetPosition(bot) >= 4 then
		return FarmNo('support')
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
	or (J.IsInLaningPhase() and J.GetPosition(bot) >= 4)
	or (J.IsDoingRoshan(bot) and bNotClone)
	or (J.IsDoingTormentor(bot) and bNotClone)
    or DotaTime() < 50
    -- Those modes keep the bot only while they really want it: "> 0" made a
    -- retreat at 0.15 unbeatable (farm 0 against it, so it stayed the winner)
    -- - cores 15-25% in retreat, Spectre 27% "laning" at 25-30 min with
    -- farm the loser, 7.3k at 30:00 (bot vs bot 9105791662).
    or ((botActiveMode == BOT_MODE_SECRET_SHOP
		or botActiveMode == BOT_MODE_RUNE
		or botActiveMode == BOT_MODE_WARD
		or botActiveMode == BOT_MODE_RETREAT
		or botActiveMode == BOT_MODE_OUTPOST) and botActiveModeDesire > 0.4)
    then
        return FarmNo('rune/shop/ward/retreat/outpost mode on')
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

	-- The team at Roshan or the Tormentor stops the farm of those near
	-- (within 4000), not every core on the map (two allies passing the pit
	-- switched everyone's farm off).
	local nearPit = GetUnitToLocationDistance(bot, J.GetCurrentRoshanLocation()) < 4000
	local nearTorm = GetUnitToLocationDistance(bot, vTormentorLocation) < 4000
	if (#nInRangeAlly_tormentor >= 2 and bot.tormentor_state == true and nearTorm)
    or (#nInRangeAlly_roshan >= 2 and bRoshanAlive and bNotClone and nearPit)
    or (nAliveEnemyCount <= 1 and nAliveAllyCount >= 2)
    or (J.DoesTeamHaveAegis() and J.IsLateGame() and nAliveAllyCount >= 4)
    then
        return FarmNo('team at Roshan/Tormentor, enemies dead or Aegis')
    end
	
	if teamPlayers == nil then teamPlayers = GetTeamPlayers(GetTeam()) end

	if DotaTime() < 50 or botActiveMode == BOT_MODE_RUNE then
		return 0.0
	end
	
	if X.IsUnitAroundLocation(GetAncient(GetTeam()):GetLocation(), 3000) 
	-- and aliveAllyCount >= aliveEnemyCount
	then
		return FarmNo('enemies at our ancient');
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

	-- Laning stage: only a camp between waves (cores), else the lane.
	if J.IsInLaningPhase() then
		local camp = FarmPlan.BetweenWaves(bot, availableCamp)
		if camp then preferedCamp = camp bot._farmBranch = 'between_waves' return 0.5 end
		return FarmNo('laning stage, no camp between waves')
	end

    local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
    if #nEnemyHeroes > 0 then
		-- Who kills whom (FunLib/objectives.lua) instead of "are we stronger"
		-- by heads and levels: farm on unless they can kill us within 4 s
		-- and we don't kill first (WK stayed off his creeps next to a weak LC).
		local c = Objectives.Combat(bot)
		if c and c.retreat then return FarmNo('fight check: retreat') end
		if c and c.ttkThem <= 4 and c.ttkUs > c.ttkThem then return FarmNo('fight check: they kill us first') end
		if not c and not bWeAreStronger then return FarmNo('enemies near, not stronger') end

		for _, enemy in ipairs(nEnemyHeroes) do
			if J.IsValidHero(enemy) and enemy:GetAttackTarget() == bot and J.GetHP(bot) < 0.5 then
				return FarmNo('an enemy hits us under 50%')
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

    -- Allies on an enemy hero next to us: the farm waits for the fight -
    -- only with an enemy there and the fight within 1200 of us (we join
    -- it). "No enemy there" passed the count (1 + 1 >= 0) and a bot 1600
    -- away stood in the laning mode instead: 20 of 64 late laning idles by
    -- 30:00 of 9106490293.
    if #nAllyHeroes_attacking > 0 then
        local center = J.GetCenterOfUnits(nAllyHeroes_attacking)
        local nInRangeEnemy = J.GetEnemiesNearLoc(center, 1200)
        if #nInRangeEnemy >= 1 and #nAllyHeroes_attacking + 1 >= #nInRangeEnemy
        and GetUnitToLocationDistance(bot, center) < 1200 then
            return FarmNo('allies fighting near')
        end
    end

	-- Retreating allies
    for i = 1, #GetTeamPlayers( GetTeam() ) do
		local member = GetTeamMember(i)
		if bot ~= member and J.IsValidHero(member) and J.IsInRange(bot, member, 2000) and J.IsRetreating(member) then
            local nInRangeEnemy = J.GetEnemiesNearLoc(member:GetLocation(), 1200)
            for _, enemy in pairs(nInRangeEnemy) do
                if J.IsValidHero(enemy)
                and (J.IsChasingTarget(enemy, bot) or enemy:GetAttackTarget() == member and J.GetHP(member) < 0.4)
                then
                    return FarmNo('an ally is chased near')
                end
            end
		end
	end

    local vTeamFightLocation = J.GetTeamFightLocation(bot)
    if vTeamFightLocation ~= nil and GetUnitToLocationDistance(bot, vTeamFightLocation) < 2500 then
        if bot:GetLevel() >= 18 or not J.IsCore(bot) then
            return FarmNo('team fight near')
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
						if preferedCamp == nil then preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan) end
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
						if preferedCamp == nil then preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan) end
                        return RemapValClamped(J.GetHP(bot), 0.2, 0.7, BOT_MODE_DESIRE_MODERATE, BOT_MODE_DESIRE_VERYHIGH)
                    end
                end
            end
        end
    end
	
	if J.DoesTeamHaveAegis() and nAliveAllyCount >= 4 then
		return FarmNo('team has the Aegis');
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
	-- No "20 kills ahead: no farm" and no "4 allies within 1400: no farm for
	-- 3 s" any more: the team's calls take the cores when it has a plan
	-- (0.85+), and the free time is farm (a winning team stood grouped
	-- with nothing to push). Only the team's Roshan stops it here.
	if GetRoshanDesire() > BOT_MODE_DESIRE_VERYHIGH
	then
		local nNeutrals = bot:GetNearbyNeutralCreeps( bot:GetAttackRange() ); 
		if #nNeutrals == 0 
		then 
		    teamTime = DotaTime();
		end
	end

    local hItem = J.IsItemAvailable('item_hand_of_midas')
    if J.IsInAllyArea(bot) and J.CanCastAbility(hItem) then
        if preferedCamp == nil then preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan) end;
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

	if teamTime > DotaTime() - 3.0 then return FarmNo('team time (defense/Roshan)') end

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
			if DotaTime() - assembleTime < 15.0 then return FarmNo('assemble') end
			-- No "allies together, so no farm": the team plan calls the cores
			-- to a fight (finish/siege desires 0.85-0.95, hunts); otherwise
			-- they farm (PA stood in a top camp 15:10-15:45 at "retreat 0.13"
			-- while three allies finished at mid, bot vs bot 9105560137).
		end
	end

	-- Gradual farm desire cap: ramps from 0.3 during laning to 0.6 by 20min (turbo: 14min)
	-- Keeps jungle farming as a secondary priority — never dominant over teamfight/push/defend
	local nFarmRampStart = J.IsModeTurbo() and 8 * 60 or 10 * 60
	local nFarmRampEnd   = J.IsModeTurbo() and 14 * 60 or 20 * 60
	local nFarmCap = RemapValClamped(DotaTime(), nFarmRampStart, nFarmRampEnd, 0.3, 0.6)
	-- Cores farm unless the team calls them: the team plan's calls are 0.85+
	-- (finish/siege pushes, defend assignments 0.88), and a 0.3-0.5 cap lost
	-- to every default push/defend/roam desire - carries farmed 35-50% of the
	-- time, 126-334 gold/min, PA 10k and Gyrocopter 7.6k at 30:00 (bot vs
	-- bot 9105560137).
	local pos = J.GetPosition(bot)
	if pos == 1 then nFarmCap = RemapValClamped(DotaTime(), nFarmRampStart, nFarmRampEnd, 0.55, 0.7)
	elseif pos == 2 then nFarmCap = RemapValClamped(DotaTime(), nFarmRampStart, nFarmRampEnd, 0.5, 0.65)
	elseif pos == 3 then nFarmCap = RemapValClamped(DotaTime(), nFarmRampStart, nFarmRampEnd, 0.45, 0.6) end

	-- The planner below (wave or camp by gold per second, safety, route) ran
	-- only before 30:00 (IsLateGame), under a 6k networth lead and while
	-- IsTimeToFarm (cores under level 20 / 16k...): after that the cores got
	-- the fallback at the end, desire 0.25, and lost to every push and roam
	-- - Spectre farmed 186-301 gold/min at 35-45 min in 9105791662, its
	-- "wave 100%" a label left from 30:00. Now it runs for every core out of
	-- the laning stage; a hero that "has its items" (not IsTimeToFarm) or a
	-- late game farms at a lower cap (0.5), so the team's calls (0.85+) and
	-- the default pushes and defenses take it, and the free time is farm.
	local bTimeToFarm = J.Site.IsTimeToFarm(bot)
	local bCoreFree = pos <= 3 and not J.IsInLaningPhase() and DotaTime() < 90 * 60
	if not bTimeToFarm or J.IsLateGame() then nFarmCap = math.min(nFarmCap, 0.5) end
	if GetGameMode() ~= GAMEMODE_MO
	and (bTimeToFarm or bCoreFree)
	and not J.IsDefending(bot)
	and (bot:GetUnitName() ~= 'npc_dota_hero_lone_druid_bear' or (bot:HasScepter() and not J.IsValid(LoneDruid.hero)))
	and (DotaTime() > 8 * 60 or bot:GetLevel() >= 8 or ( bot:GetAttackRange() < 220 and bot:GetLevel() >= 6 ))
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
			bot._farmBranch = 'wave'
			return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.4, BOT_MODE_DESIRE_HIGH), nFarmCap)
		else
			-- Early game: prefer lane farming over jungle
			-- Lane creeps give more gold/XP per minute than jungle camps,
			-- especially before the bot has farming items.
			-- Waves stay the main farm until the core has its items: match
			-- 9102024904, after 20:00 the cores farmed camps only, 280 g/min
			-- (waves 800 g/min at 15:00), and ended 30:00 on 7.6k. The front
			-- itself is checked for a pick-off below.
			-- Waves at any time and networth (they were off after 40:00 or 20k):
			-- the gold-per-second comparison with the camps decides, and a
			-- wave in their half is checked for a pick-off.
			local bEarlyGame = true

			-- The lane and camp comparison is cached 0.5 s per bot: farm was the
			-- heaviest mode once it ran all game (0.6-0.8 ms a call, up to 8 ms,
			-- 30-50 calls over 2 ms per 5 min, 9106279973).
			local pc = bot._farmPlanCache
			local cached = pc and DotaTime() - pc.t < 0.5 and DotaTime() >= pc.t
			if bEarlyGame and cached then
				if pc.lane then
					bot.farmLocation = GetLaneFrontLocation(GetTeam(), pc.lane, 0)
					bot._farmBranch = 'front'
					return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.35, BOT_MODE_DESIRE_HIGH), nFarmCap)
				end
				if pc.camp then preferedCamp = pc.camp end
			end
			if bEarlyGame and not cached then
				-- The best wave by gold per second (walk + clear), our own lane
				-- first by a bit; never a lane another of our cores is farming
				-- (MK walked to mid and took SF's creeps), nor a risky front.
				local bestLane, bestRate = nil, 0
				for _, lane in pairs({LANE_TOP, LANE_MID, LANE_BOT}) do
					local laneFront = GetLaneFrontLocation(GetTeam(), lane, 0)
					local nEnemiesAtLane = J.GetEnemiesNearLoc(laneFront, 1400)
					local bTaken = false
					for i = 1, 5 do
						local m = GetTeamMember(i)
						if m and m ~= bot and m:IsAlive() and J.GetPosition(m) <= 3 and m:GetAssignedLane() == lane
						and GetUnitToLocationDistance(m, laneFront) < 2500 then
							bTaken = true
						end
					end
					local risky = Objectives and Objectives.PickoffRisk and Objectives.PickoffRisk(bot, laneFront, false)
					local committed = Objectives and Objectives.CommittedLane and Objectives.CommittedLane(bot)
					if committed and committed ~= lane then risky = true end
					local danger = FarmPlan.LaneDanger and FarmPlan.LaneDanger(bot, lane, laneFront) or 1
					if #nEnemiesAtLane == 0 and not bTaken and not risky and danger > 0 then
						local wr, wFront, seen = FarmPlan.WaveRate(bot, lane)
						local r = wr * danger
						-- A wave with a camp next to it: the next step counts.
						if r > 0 and FarmPlan.RouteBonus then r = r + FarmPlan.RouteBonus(bot, wFront) * danger end
						if lane == bot:GetAssignedLane() then r = r * 1.15 end
						-- Stick to the lane picked: Weaver switched 1 -> 3 -> 2 -> 1
						-- in five minutes for 1-2 gold/s more on paper, walked
						-- across the map each time ("front" 42% of the farm time,
						-- 198 g/min, bot vs bot 9103068510). Another lane only
						-- for 1.6x, and not within 60 s.
						-- (A wave there to farm, not one to wait for: the boost kept
						-- the bots waiting at an empty front.)
						if seen and lane == bot._farmLane and DotaTime() - (bot._farmLaneT or -math.huge) < 120 then
							r = r * (DotaTime() - bot._farmLaneT < 60 and 3 or 1.6)
						end
						if r > bestRate then bestLane, bestRate = lane, r end
					end
				end

				-- A camp only when its gold per second beats the wave's (each
				-- counts its own walk, so the next camp next door wins after a
				-- camp, and the wave wins once it is the closer gold).
				local nearCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan)
				local campRate = nearCamp and nearCamp.cattr and FarmPlan.CampRate(bot, nearCamp.cattr) or 0
				if campRate > 0 and FarmPlan.RouteBonus then campRate = campRate + FarmPlan.RouteBonus(bot, nearCamp.cattr.location, nearCamp.cattr) end
				if nearCamp and (not bestLane or campRate > bestRate) then
					preferedCamp = nearCamp
					bestLane = nil
				end
				-- A camp we already hit is finished first: Gyrocopter hit a camp,
				-- left it for a wave worth more on paper, then walked back
				-- (bot vs bot 9105159777).
				if bestLane and preferedCamp and preferedCamp.cattr and preferedCamp.cattr.location
				and GetUnitToLocationDistance(bot, preferedCamp.cattr.location) < 900 then
					for _, n in pairs(bot:GetNearbyNeutralCreeps(700)) do
						if J.IsValid(n) and n:GetHealth() < n:GetMaxHealth() then bestLane = nil break end
					end
				end
				bot._farmPlanCache = { t = DotaTime(), lane = bestLane, rate = bestRate, camp = (not bestLane) and preferedCamp or nil }
				if bestLane and DotaTime() - (bot._waveLogT or -math.huge) > 60 then
					bot._waveLogT = DotaTime()
					print(string.format('[Farm] %s -> wave in lane %d (%.1f gold/s, best camp %.1f)', bot:GetUnitName(), bestLane, bestRate, campRate))
				end
				if bestLane then
					local laneFront = GetLaneFrontLocation(GetTeam(), bestLane, 0)
					bot.farmLocation = laneFront
					bot._farmBranch = 'front'
					if bot._farmLane ~= bestLane or DotaTime() - (bot._farmLaneT or -math.huge) > 120 then
						bot._farmLane, bot._farmLaneT = bestLane, DotaTime()
					end
					return Min(RemapValClamped(J.GetHP(bot), 0.2, 0.7, 0.35, BOT_MODE_DESIRE_HIGH), nFarmCap)
				end
			end

			-- Late game or dangerous lanes: farm jungle camps. (A camp kept from
			-- the laning stage is re-checked, not followed blindly.)
			bot._farmBranch = 'camp'
			if preferedCamp == nil or FarmPlan.IsEmpty(preferedCamp.cattr) or not FarmPlan.IsSafe(bot, preferedCamp.cattr) then preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan);end

			if preferedCamp ~= nil then
				-- Don't farm a camp where an ally is already farming
				-- An ally already farms it: the next camp, not no farm (10 of 52
				-- late laning idles by 40:00 of 9113222904 were this).
				local nCampAllies = J.GetAlliesNearLoc(preferedCamp.cattr.location, 800)
				for _, ally in pairs(nCampAllies) do
					if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion()
					and J.IsFarming(ally) then
						if FarmPlan.ClaimFor then FarmPlan.ClaimFor(ally, preferedCamp.cattr) end
						local other = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan)
						if other and other.cattr ~= preferedCamp.cattr then
							preferedCamp = other
							break
						end
						return FarmNo('an ally farms that camp')
					end
				end

				-- The laning mode after the laning stage doesn't block the farm:
				-- it wins at 0.1 only because the farm wants nothing, and the
				-- farm wanted nothing because the bot was in the laning mode -
				-- 19 of 33 late laning idles by 20:00 of 9106490293.
				-- Nor any weak mode (under 0.3): Luna still had "mode not suitable
				-- to farm" idles at 15-20 min of 9106787501 with a weak team_roam
				-- or defend on.
				local laningLock = (bot:GetActiveMode() == BOT_MODE_LANING and not J.IsInLaningPhase())
					or (not J.IsInLaningPhase() and bot:GetActiveModeDesire() < 0.3)
					-- The farm mode itself: under level 8 IsModeSuitableToFarm turned the
					-- active farm off every other frame - CK and SK (level 7 at 18:00 of
					-- 9141863817) flipped farm>laning with "mode 17 at 0.68".
					or bot:GetActiveMode() == BOT_MODE_FARM
				if not J.Site.IsModeSuitableToFarm(bot) and not laningLock
				then
					return FarmNo(string.format('mode not suitable to farm: mode %d at %.2f, level %d', bot:GetActiveMode(), bot:GetActiveModeDesire(), bot:GetLevel()));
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

	if not J.IsInLaningPhase() and (bCore or J.IsLateGame() or bot:GetLevel() >= 18) then
		bot._farmBranch = 'fallback'
		hLaneCreepList = bot:GetNearbyLaneCreeps(1600, true)
		if preferedCamp == nil then preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan) end
		return Min(BOT_MODE_DESIRE_LOW, nFarmCap)
	end

	return FarmNo('nothing: no wave, no camp')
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
	if J.CanNotUseAction(bot) then return end
	-- A ranged hero at a camp keeps its distance: between attacks it steps
	-- away from a neutral that is hitting it (Arc Warden walked right into
	-- the ancients at 20:10 and nearly died).
	if bot:GetAttackRange() > 400 and not runMode then
		local close
		for _, n in pairs(bot:GetNearbyNeutralCreeps(350)) do
			if J.IsValid(n) and n:GetAttackTarget() == bot then close = n break end
		end
		local sinceAttack = GameTime() - bot:GetLastAttackTime()
		if close and sinceAttack > 0.15 and sinceAttack < bot:GetSecondsPerAttack() - 0.25 then
			local away = bot:GetLocation() - close:GetLocation()
			if away:Length2D() < 1 then away = Vector(1, 0, 0) end
			bot:Action_MoveToLocation(bot:GetLocation() + away:Normalized() * 250)
			return
		end
	end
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

	-- The wave the desire picked: go to it. Think went to the camp logic
	-- whenever no enemy creep was within 900, so the bot walked towards a
	-- camp while the desire kept choosing the wave ("front" 49% of the farm
	-- time, 211 g/min for Slark by 20:00, bot vs bot 9102944605).
	if bot._farmBranch == 'front' and bot._farmLane then
		local front = GetLaneFrontLocation(GetTeam(), bot._farmLane, -200)
		if front then
			if GetUnitToLocationDistance(bot, front) > 250 then bot:Action_MoveToLocation(front) end
			return -- there: wait for the wave
		end
	end
	-- The wave seen 900-1600 away: walk to it, not to a camp.
	if bot._farmBranch == 'wave' and bot.farmLocation and GetUnitToLocationDistance(bot, bot.farmLocation) > 250 then
		bot:Action_MoveToLocation(bot.farmLocation)
		return
	end

	bot._farm_repick_at = bot._farm_repick_at or 0
	if GameTime() >= (bot._farm_repick_at or 0) then
		bot._farm_repick_at = GameTime() + 1.0

		local old = preferedCamp
		if old then
			local oldDist = old and GetUnitToLocationDistance(bot, old.cattr.location) or 9e9
	
			local avail = J.Role['availableCampTable']
			local nearest = FarmPlan.BestCamp(bot, avail, J.Site.GetClosestNeutralSpwan)
	
			if nearest then
				local newDist = GetUnitToLocationDistance(bot, nearest.cattr.location)
				-- switch if we save >800 units or ETA improves a lot and danger isn’t worse
				if newDist + 200 < oldDist and FarmPlan.IsSafe(bot, nearest) then
					preferedCamp = nearest
				end
			end
		else
			preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan);
		end
	end
	
	
	if preferedCamp == nil then preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan);end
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
		if bAllyFarming and cDist > 400 then
			-- Pick a different camp instead
			J.Role['availableCampTable'], preferedCamp = J.Site.UpdateAvailableCamp(bot, preferedCamp, J.Role['availableCampTable']);
			availableCamp = J.Role['availableCampTable']
			preferedCamp = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan)
			if preferedCamp == nil then return end
			targetFarmLoc = preferedCamp.cattr.location
			cDist = GetUnitToLocationDistance(bot, targetFarmLoc)
			nNeutrals = bot:GetNearbyCreeps(900, true)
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
					preferedCamp  = FarmPlan.BestCamp(bot, availableCamp, J.Site.GetClosestNeutralSpwan);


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
-- An enemy tower that shoots us or will: its target is us, or we're in its
-- reach (~830 from its center) with none of our creeps under it.
function X.TowerThreat(bot, tw)
	if not tw then return false end
	local okT, tgt = pcall(function() return tw:GetAttackTarget() end)
	if okT and tgt == bot then return true end
	if GetUnitToUnitDistance(bot, tw) > 830 then return false end
	for _, c in pairs(bot:GetNearbyLaneCreeps(1600, false)) do
		if J.IsValid(c) and GetUnitToUnitDistance(c, tw) < 750 then return false end
	end
	return true
end
-- Which escape rule fired (printed at most every 20 s per bot).
function X.RunWhy(bot, secs, why)
	if secs > 0 and (bot._runLogT or -math.huge) < DotaTime() - 20 then
		bot._runLogT = DotaTime()
		print(string.format('[Diag] %s runs %.1f s (%s, level %d, HP %d%%)', bot:GetUnitName(), secs, why, bot:GetLevel(), math.floor(J.GetHP(bot) * 100)))
	end
	return secs
end

function X.ShouldRun(bot)
	if bot:HasModifier('modifier_medusa_stone_gaze_facing') 
	then
		AttackTarget=bot:GetAttackTarget()
		if AttackTarget~=nil and AttackTarget:GetUnitName() == "npc_dota_hero_medusa"  
		and J.IsOtherAllyCanKillTarget( bot, AttackTarget )
		then
			
		else  
			return X.RunWhy(bot, 3.33, 'rule 1')
		end
	end

		
	if bot:IsChanneling() 
	   or not bot:IsAlive()
	then
		return X.RunWhy(bot, 0, 'rule 2')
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
		return X.RunWhy(bot, 2, 'rule 3')
	end

	if bot:DistanceFromFountain() < 200
		and botMode ~= BOT_MODE_RETREAT
		and ( J.GetHP(bot) + J.GetMP(bot) < 1.7 )
	then
		return X.RunWhy(bot, 3, 'rule 4')
	end

	-- A target picked on purpose (a harass or fight window, a kill combo, the
	-- fight check's "go") isn't a reason to run: these two rules cancelled
	-- every lane harass (Undying "farmed" = ran 19% of the first 5 minutes).
	local bDeliberate = (bot.forceFightUntil or -math.huge) > DotaTime()
		or (bot._killCombo ~= nil)
		or (bot._combat ~= nil and bot._combat.go and DotaTime() - (bot._fightHintT or -math.huge) < 1.5)
	if botLevel < 6
		and not bDeliberate
		and DotaTime() > 30
		and DotaTime() < 8 * 60
		and enemyFountainDistance < 8111
	then
		if botTarget ~= nil and botTarget:IsHero()
		   and J.GetHP(botTarget) > 0.35
		   and (  not J.IsInRange(bot,botTarget,bot:GetAttackRange() + 150) 
				  or not J.CanKillTarget(botTarget, bot:GetAttackDamage() * 2.33, DAMAGE_TYPE_PHYSICAL) )
		then
			return X.RunWhy(bot, 2.88, 'rule 5')
		end
	end

	if not X.IsThereT3Detroyed() 
	   and aliveEnemyCount >= 3 
	   and #hAllyHeroList < aliveEnemyCount + 2
	   and not J.Role.IsPvNMode()
	   and ( DotaTime() % 600 > 285 or DotaTime() < 18 * 60 )--处于夜间或小于18分钟
	then
		local allyLevel = J.GetAverageLevel(false);
		local enemyLevel = J.GetAverageLevel(true);
		if enemyFountainDistance < 4765
		then
			local nAllyLaneCreeps = bot:GetNearbyLaneCreeps(550,false);
			if( allyLevel - 4 < enemyLevel and allyLevel < 24 )
			   and not ( allyLevel - 2 > enemyLevel and aliveEnemyCount == 3)
			   and #nAllyLaneCreeps <= 4
			then
				return X.RunWhy(bot, 1.33, 'rule 6')
			end
		end
				
	end
	
	-- 前期线上别顶着小兵打太凶
	if botLevel < 5
	and not bDeliberate
	and bot:WasRecentlyDamagedByCreep(1)
	and J.GetHP(bot) < 0.5
	and botTarget ~= nil and botTarget:IsHero() -- last hitting a creep draws creep hits; that's normal (24 runs in 5 min)
	and J.GetHP(botTarget) > J.GetHP(bot) - 0.15 then
		return X.RunWhy(bot, 2, 'rule 7')
	end

	local nEnemyTowers = bot:GetNearbyTowers(898, true);
	local nEnemyBrracks = bot:GetNearbyBarracks(800,true);
	
	if #nEnemyBrracks >= 1 and aliveEnemyCount >= 2 and #hEnemyHeroList >= #hAllyHeroList
	then
		if #nEnemyTowers >= 2
		   or enemyAncientDistance <= 1314
		   or enemyFountainDistance <= 2828
		then
			return X.RunWhy(bot, 2, 'rule 8')
		end
	end
	

	if nEnemyTowers[1] ~= nil and botLevel < 16
	then
		if nEnemyTowers[1]:HasModifier("modifier_invulnerable") and aliveEnemyCount > 1
		then
			return X.RunWhy(bot, 2.5, 'rule 9')
		end
		
		if  enemyAncientDistance > 2100
			and enemyAncientDistance < GetUnitToUnitDistance(nEnemyTowers[1],enemyAncient) - rushEnemyTowerDistance
		then
			local nTarget = J.GetProperTarget(bot);
			-- Past their tower: only when it's on us (or will be). A melee
			-- hero walking round the tower with our wave under it counted as
			-- "past it" and ran 3.9 s (Wraith King at their T1, 9105652499).
			if nTarget == nil and X.TowerThreat(bot, nEnemyTowers[1])
			then
				return X.RunWhy(bot, 3.9, 'rule 10')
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
					return X.RunWhy(bot, 2.5, 'rule 11')
				end
				
			end
		end
	end
	

	-- 前期谨慎冲塔
	if botLevel <= 10 and DotaTime() > 0
		and (#hEnemyHeroList > 0 or bot:GetHealth() < 700)
	then
		local nLongEnemyTowers = bot:GetNearbyTowers(1200, true);
		if bot:GetAssignedLane() == LANE_MID
		then
			 nLongEnemyTowers = bot:GetNearbyTowers(1100, true);
			 nEnemyTowers     = bot:GetNearbyTowers(980, true);
		end
		-- Only when the tower is actually on us: standing near it (an
		-- offlaner's wave at their tower) made bots run 20 times in 5 min.
		local bTowerOnMe = (nLongEnemyTowers[1] ~= nil and nLongEnemyTowers[1]:GetAttackTarget() == bot) or bot:WasRecentlyDamagedByTower(1.0)
		if ( botLevel <= 2 or DotaTime() < 2 * 60 )
			and nLongEnemyTowers[1] ~= nil and bTowerOnMe
		then
			return X.RunWhy(bot, 2, 'rule 12')
		end
		if ( botLevel <= 4 or DotaTime() < 3 * 60 )
			and nEnemyTowers[1] ~= nil and bTowerOnMe
		then
			return X.RunWhy(bot, 2, 'rule 13')
		end
		if botLevel <= 9
			and nEnemyTowers[1] ~= nil
			and nEnemyTowers[1]:CanBeSeen()
			and nEnemyTowers[1]:GetAttackTarget() == bot
			and #hAllyHeroList <= 1
		then
			return X.RunWhy(bot, 2, 'rule 14')
		end
	end

	if  botLevel <= 10
		and (#hEnemyHeroList > 0 or bot:GetHealth() < 700)
	then
		local nLongEnemyTowers = bot:GetNearbyTowers(999, true);
		if bot:GetAssignedLane() == LANE_MID 
		then 
			 nLongEnemyTowers = bot:GetNearbyTowers(988, true); 
			 nEnemyTowers     = bot:GetNearbyTowers(966, true); 
		end
		-- An enemy tower near: run only when it shoots us or will (in its
		-- reach, ~830 from its center, with none of our creeps under it).
		-- "Within 999 / 898" ran the offlaner off every creep meeting by
		-- their T1 (Dragon Knight, "rule 15" from 1:00, lost last hits,
		-- 9105606782).
		local function TowerThreat(tw) return X.TowerThreat(bot, tw) end
		if ( botLevel <= 2 or DotaTime() < 2 * 60 )
			and TowerThreat(nLongEnemyTowers[1])
		then
			return X.RunWhy(bot, 1, 'rule 15')
		end	
		if ( botLevel <= 4 or DotaTime() < 3 * 60 )
			and TowerThreat(nEnemyTowers[1])
		then
			return X.RunWhy(bot, 1, 'rule 16')
		end	
		if botLevel <= 9
			and nEnemyTowers[1] ~= nil
			and nEnemyTowers[1]:CanBeSeen()
			and nEnemyTowers[1]:GetAttackTarget() == bot
			and #hAllyHeroList <= 1
		then
			return X.RunWhy(bot, 1, 'rule 17')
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
				return X.RunWhy(bot, 4, 'rule 18')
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
				return X.RunWhy(bot, 3, 'rule 19')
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
				return X.RunWhy(bot, 3, 'rule 20')
			end
		end
	end
	return X.RunWhy(bot, 0, 'rule 21')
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

-- Per-mode timing (FunLib/prof).
local __Prof = require(GetScriptDirectory()..'/FunLib/prof')
if GetDesire then GetDesire = __Prof.Wrap('farm', GetDesire) end
if Think then Think = __Prof.Wrap('farm think', Think) end

print('[Load] mode_farm_generic end')
