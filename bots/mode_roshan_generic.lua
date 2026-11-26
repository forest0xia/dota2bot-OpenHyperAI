-- Load probe (which files stop at load: 20 'error in error handling' at every start).
print('[Load] mode_roshan_generic start')
local bot = GetBot()
local botName = bot:GetUnitName();
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Customize = require( GetScriptDirectory()..'/Customize/general' )

local killTime = 0.0
local shouldKillRoshan = false
local DoingRoshanMessage = DotaTime()

-- local rTwinGate = nil
-- local dTwinGate = nil
-- local rTwinGateLoc = Vector(5888, -7168, 256)
-- local dTwinGateLoc = Vector(6144, 7552, 256)

local sinceRoshAliveTime = 0
local roshTimeFlag = false
local initDPSFlag = false

local Roshan

-- Roshan is a team call: the desire (the engine's team Roshan desire per
-- bot) went to whoever had nothing better, and Dragon Knight walked in and
-- hit Roshan alone while the others farmed (bot vs bot 9105606782). Each
-- bot that wants Roshan notes it here; the mode is on only while at least
-- three alive heroes (all of them if fewer are alive) want it, or Roshan is
-- under half HP with us at it. Think waits at the pit until they're there.
RoshanCall = RoshanCall or {}
local function RoshanGroup()
	local calls = RoshanCall[GetTeam()] or {}
	local n, alive = 0, 0
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m and m:IsAlive() then
			alive = alive + 1
			local tc = calls[m:GetPlayerID()]
			if (tc and DotaTime() - tc < 3) or m:GetActiveMode() == BOT_MODE_ROSHAN then n = n + 1 end
		end
	end
	return n, math.max(1, math.min(3, alive))
end
-- Which pit: the day/night guess can be wrong (the Dire bots stood at an
-- empty pit for 20-30 s each in the roshan mode, 9105791662). A pit found
-- empty from close is marked for 2 minutes and the other one is used.
RoshanBadPit = RoshanBadPit or {}
local function PitLocation()
	local loc = J.GetCurrentRoshanLocation()
	local bad = RoshanBadPit[GetTeam()]
	if bad and DotaTime() < bad.untilT and (bad.loc - loc):Length2D() < 500 then
		local r, d = J.Utils.RadiantRoshanLoc, J.Utils.DireRoshanLoc
		if r and d then loc = ((loc - r):Length2D() < (loc - d):Length2D()) and d or r end
	end
	return loc
end
local function RoshanHere()
	local loc = PitLocation()
	for _, c in pairs(bot:GetNearbyNeutralCreeps(1600)) do
		if c and not c:IsNull() and c:IsAlive() and c:GetUnitName() == 'npc_dota_roshan' then return c, loc end
	end
	return nil, loc
end

-- Why no Roshan: once a minute after 15:00 for the first bot of the team
-- (no Roshan kill in 9105761054, 9105791662, and the mode never came on in
-- 9106279973). The engine's own team desire is in the line too.
local roshNoT = -math.huge
local roshProbe = false
local function RoshNo(why)
	-- Once per bot after 15:00: the check runs at all, and who is "first".
	if DotaTime() > 15 * 60 and not roshProbe then
		roshProbe = true
		local f = J.GetFirstBotInTeam()
		print('[Rosh] '..botName..' Roshan check runs (first bot '..tostring(f and f:GetUnitName())..', same: '..tostring(J.IsFirstBotInTeam(bot))..')')
	end
	if DotaTime() > 15 * 60 and DotaTime() - roshNoT > 60 and J.IsFirstBotInTeam(bot) then
		roshNoT = DotaTime()
		print(string.format('[Rosh] team %d no Roshan: %s (team desire %.2f)', GetTeam(), why, GetRoshanDesire()))
	end
	return BOT_ACTION_DESIRE_NONE
end

local TeamPlan
function GetDesire()
	local res = GetDesireHelper()
	-- The team chose Roshan after a won fight (team_plan RoshanAfterFight):
	-- all go, unless enemies are at the pit or our ancient.
	if TeamPlan == nil then
		local ok, T = pcall(require, GetScriptDirectory()..'/FunLib/team_plan')
		TeamPlan = ok and T or false
	end
	if TeamPlan and TeamPlan.RoshanNow then
		local ok, now = pcall(TeamPlan.RoshanNow, bot)
		if ok and now and #J.GetEnemiesNearLoc(PitLocation(), 1600) == 0 and J.GetEnemiesAroundAncient(bot, 3200) == 0 then
			res = math.max(res, 0.9)
		end
	end
	RoshanCall[GetTeam()] = RoshanCall[GetTeam()] or {}
	if res > 0.4 then RoshanCall[GetTeam()][bot:GetPlayerID()] = DotaTime() end
	if res > 0 then
		local rosh = RoshanHere()
		local finishing = rosh and rosh:GetHealth() / math.max(1, rosh:GetMaxHealth()) < 0.5
		local n, need = RoshanGroup()
		if not finishing and n < need then
			if DotaTime() - (bot._roshWaitLogT or -math.huge) > 60 and res > 0.4 then
				bot._roshWaitLogT = DotaTime()
				print(string.format('[Rosh] %s wants Roshan, %d of %d needed want it: not yet', botName, n, need))
			end
			return math.min(res, 0.3)
		end
	end
	if res > 0.6 then J.ModeAnnounce(bot, 'say_roshan', 30) end
	return res
end

-- At the pit: hit Roshan once enough of us are there (or he's under half
-- HP, or he's already on one of us); otherwise wait at the entrance. The
-- Aegis for the richest core at the pit, other drops for whoever is closest.
function Think()
	if J.CanNotUseAction(bot) then return end
	local rosh, loc = RoshanHere()
	for _, d in pairs(GetDroppedItemList() or {}) do
		if d and d.item and d.location and GetUnitToLocationDistance(bot, d.location) < 1200 then
			local name = d.item:GetName()
			if name == 'item_aegis' then
				-- The richest core at the pit takes it, a full one too: it drops its
				-- cheapest item first. Only cores with a free backpack slot counted,
				-- and Ogre took the third Aegis while Sniper (68k) and Gyrocopter
				-- stood there full (9106279973, 80:43). Anyone takes it once it has
				-- lain 6 s (the core may have left the Roshan mode).
				AegisSeenT = AegisSeenT or {}
				local seen = AegisSeenT[GetTeam()]
				if not seen or DotaTime() - seen > 60 then AegisSeenT[GetTeam()] = DotaTime() seen = DotaTime() end
				local richest, nw = nil, -1
				for i = 1, 5 do
					local m = GetTeamMember(i)
					if m and m:IsAlive() and J.IsCore(m) and GetUnitToLocationDistance(m, d.location) < 1500 and m:GetNetWorth() > nw then
						richest, nw = m, m:GetNetWorth()
					end
				end
				if richest == bot then
					local free = 0
					for sl = 0, 8 do if bot:GetItemInSlot(sl) == nil then free = free + 1 end end
					if free == 0 then
						local keep = { item_aegis = true, item_gem = true, item_rapier = true, item_black_king_bar = true }
						local dropSlot, dropCost = nil, math.huge
						for sl = 0, 8 do
							local it = bot:GetItemInSlot(sl)
							if it then
								local n = it:GetName()
								local c = GetItemCost(n) or 0
								if not keep[n] and c > 0 and c < dropCost then dropSlot, dropCost = sl, c end
							end
						end
						if dropSlot and DotaTime() - (bot._aegisDropT or -math.huge) > 3 then
							local it = bot:GetItemInSlot(dropSlot)
							bot._aegisDropT = DotaTime()
							bot._aegisDropped = { name = it:GetName(), loc = bot:GetLocation(), t = DotaTime() }
							print('[Rosh] '..botName..' drops '..it:GetName()..' to take the Aegis')
							bot:Action_DropItem(it, bot:GetLocation())
							return
						end
					end
					bot:Action_PickUpItem(d.item)
					return
				end
				if richest == nil or DotaTime() - seen > 6 then bot:Action_PickUpItem(d.item) return end
			elseif name == 'item_cheese' or name == 'item_refresher_shard' or name == 'item_roshans_banner' then
				bot:Action_PickUpItem(d.item)
				return
			end
		end
	end
	local present, alive = 0, 0
	for i = 1, 5 do
		local m = GetTeamMember(i)
		if m and m:IsAlive() then
			alive = alive + 1
			if GetUnitToLocationDistance(m, loc) < 1600 then present = present + 1 end
		end
	end
	local need = math.max(1, math.min(3, alive))
	if rosh then
		local tgt = rosh:GetAttackTarget()
		local onUs = tgt and not tgt:IsNull() and tgt:GetTeam() == GetTeam()
		if present >= need or onUs or rosh:GetHealth() / math.max(1, rosh:GetMaxHealth()) < 0.5 then
			bot:Action_AttackUnit(rosh, false)
			return
		end
	end
	-- At the pit and no Roshan within 1600 for 2 s: the wrong pit.
	if not rosh and GetUnitToLocationDistance(bot, loc) < 500 then
		bot._roshEmptySince = bot._roshEmptySince or DotaTime()
		if DotaTime() - bot._roshEmptySince > 2 then
			RoshanBadPit[GetTeam()] = { loc = loc, untilT = DotaTime() + 120 }
			bot._roshEmptySince = nil
			print('[Rosh] '..botName..': no Roshan at the pit ('..math.floor(loc.x)..', '..math.floor(loc.y)..'), trying the other one')
		end
	else
		bot._roshEmptySince = nil
	end
	-- Wait at the entrance, on our side.
	local toUs = J.GetTeamFountain() - loc
	local wait = loc + toUs / math.max(1, toUs:Length2D()) * 900
	if rosh == nil and present >= need then wait = loc end
	if GetUnitToLocationDistance(bot, wait) > 150 then bot:Action_MoveToLocation(wait) end
end
local helperProbe = false
function GetDesireHelper()
	-- Once per bot after 15:00: which early exit (no Roshan line came from
	-- any of the later ones in 9106787501 or 9106819081).
	if DotaTime() > 15 * 60 and not helperProbe then
		helperProbe = true
		print(string.format('[Rosh] %s helper: invulnerable %s, hero %s, alive %s, illusion %s, pushing HG %s',
			botName, tostring(bot:IsInvulnerable()), tostring(bot:IsHero()), tostring(bot:IsAlive()), tostring(bot:IsIllusion()),
			tostring(J.Utils.IsTeamPushingSecondTierOrHighGround(bot))))
	end
	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return BOT_MODE_DESIRE_NONE end
    if Roshan == nil then
        local nCreeps = bot:GetNearbyNeutralCreeps(700)
        for _, creepOrRoshan in pairs(nCreeps)
        do
            if creepOrRoshan:GetUnitName() == "npc_dota_roshan"
            then
                Roshan = creepOrRoshan
            end
        end
    end

	-- 如果在打高地 就别撤退去干别的
	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return RoshNo('pushing their T2 or high ground')
	end

	if J.GetEnemiesAroundAncient(bot, 3200) > 0 or J.GetHP(GetAncient(bot:GetTeam())) < 0.8 then
		return RoshNo('enemies at our ancient / it is hurt')
	end

    local timeOfDay = J.CheckTimeOfDay()

    local nTeamFightLocation = J.GetTeamFightLocation(bot)
    if nTeamFightLocation ~= nil
    then
        if timeOfDay == 'day'
        and GetUnitToLocationDistance(bot, J.Utils.RadiantRoshanLoc) < 1600
        and GetUnitToLocationDistance(bot, nTeamFightLocation) < 2000
        then
            return RoshNo('team fight by the pit (day)')
        else
            if timeOfDay == 'night'
            and GetUnitToLocationDistance(bot, J.Utils.DireRoshanLoc) < 1600
            and GetUnitToLocationDistance(bot, nTeamFightLocation) < 2000
            then
                return RoshNo('team fight by the pit (night)')
            end
        end
    end

    local lEnemyHeroesAroundLoc = J.GetLastSeenEnemiesNearLoc(bot:GetLocation(), 1200)
    if #lEnemyHeroesAroundLoc >= 2 then
        return RoshNo('2+ enemies seen near')
    end

    -- if Roshan is about to get killed, kill it unless there are other absolute actions.
    if J.Utils.IsValidUnit(Roshan) then
        local roshHP = Roshan:GetHealth() / Roshan:GetMaxHealth()
        if roshHP < 0.5 and #lEnemyHeroesAroundLoc == 0 then
            return RemapValClamped(roshHP, 100, 0, BOT_MODE_DESIRE_MODERATE, BOT_MODE_DESIRE_ABSOLUTE )
        end
    end

    local aliveAlly = J.GetNumOfAliveHeroes(false)
    local aliveEnemy = J.GetNumOfAliveHeroes(true)
    local hasSameOrMoreHero = aliveAlly >= aliveEnemy

    if not hasSameOrMoreHero then
        return RoshNo('fewer heroes alive than them')
    end

    -- Not when nobody can carry the drops: "two cores with a full backpack"
    -- turned Roshan off for the rest of a late game. Any hero with a free
    -- backpack slot takes the Aegis (Think gives it to the richest core
    -- that can).
    local nWithSlot = 0
    local aliveHeroesList = {}
    for _, h in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
        if h:IsAlive()
        then
            if J.Utils.CountBackpackEmptySpace(h) > 0 then nWithSlot = nWithSlot + 1 end
            table.insert(aliveHeroesList, h)
        end
    end
    if nWithSlot == 0 then return RoshNo('no free slot for the drops') end

    shouldKillRoshan = J.IsRoshanAlive()

    if shouldKillRoshan
    and not roshTimeFlag
    then
        sinceRoshAliveTime = DotaTime()
        roshTimeFlag = true
    else
        if not shouldKillRoshan
        then
            sinceRoshAliveTime = 0
            roshTimeFlag = false
        end
    end

    if J.HasEnoughDPSForRoshan(aliveHeroesList)
    then
        initDPSFlag = true
    end

    if J.IsRoshanCloseToChangingSides()
    then
        local botTarget = J.GetProperTarget(bot)
        if J.IsRoshan(botTarget) then
            return RemapValClamped(J.GetHP(botTarget), 1, 0, BOT_ACTION_DESIRE_NONE, BOT_ACTION_DESIRE_VERYHIGH )
        end
        if not J.IsValid(botTarget) or not J.IsRoshan(botTarget) then
            return RoshNo('Roshan about to change pits')
        end
    end

    local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), 1300)
    if nEnemyHeroes ~= nil and #nEnemyHeroes > 0
    then
        return RoshNo('enemies within 1300')
    end

    if shouldKillRoshan
    and initDPSFlag
    then
        local human, humanPing = J.GetHumanPing()
        if human ~= nil and DotaTime() > 5.0 then
            if humanPing ~= nil
            and humanPing.normal_ping
            and GetUnitToLocationDistance(human, J.GetCurrentRoshanLocation()) < 4500
            and J.GetDistance(humanPing.location, J.GetCurrentRoshanLocation()) < 600
            and DotaTime() < humanPing.time + 5.0
            then
                return 0.95
            end
        end

        local mul = RemapValClamped(DotaTime(), sinceRoshAliveTime, sinceRoshAliveTime + (2.5 * 60), 1, 2)
        local nRoshanDesire = (GetRoshanDesire() * mul)

        if hasSameOrMoreHero or (not hasSameOrMoreHero and J.HasEnoughDPSForRoshan(aliveHeroesList)) then
            if nRoshanDesire < 0.4 then RoshNo(string.format('the engine wants it at %.2f only', nRoshanDesire)) end
            return Clamp(nRoshanDesire, 0, 0.95)
        end
    end

    return RoshNo((not shouldKillRoshan) and 'Roshan dead (respawn timer)' or 'not enough damage')
end

-- Per-mode timing (FunLib/prof).
local __Prof = require(GetScriptDirectory()..'/FunLib/prof')
if GetDesire then GetDesire = __Prof.Wrap('roshan', GetDesire) end
if Think then Think = __Prof.Wrap('roshan think', Think) end

print('[Load] mode_roshan_generic end')
