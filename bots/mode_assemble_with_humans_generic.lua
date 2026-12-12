-- ============================================================================
-- mode_assemble_with_humans_generic.lua (Slot 15: BOT_MODE_ASSEMBLE_WITH_HUMANS)
-- Lua replication of CDOTA_BotMode_AssembleWithHumans (server.dll @ 0x182478ce0 / 0x1824979b0),
-- integrated with FunLib/aba_strategy.lua macro commitments!
--   * Solo-human games (<2 alive human allies outside fountain): immediately returns NONE (0 impact).
--   * Co-op games (2+ human allies grouped within 1000u): healthy bots (>75% HP) smoothly rally
--     to the human squad (desire 0.2..0.6) when no higher-priority macro commitment overrides.
-- ============================================================================

local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local Customize = require(GetScriptDirectory() .. '/Customize/general')

local assembleLoc = nil
local fNextJitterTime = 0

local function FindHumanClusterLocation()
	local fountain = J.GetTeamFountain()
	local humans = {}
	for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if J.IsValidHero(ally) and not ally:IsBot() and not ally:IsIllusion()
		and not J.IsMeepoClone(ally) and not ally:HasModifier('modifier_arc_warden_tempest_double') then
			local loc = ally:GetLocation()
			if fountain == nil or J.GetDistance(loc, fountain) > 1500 then
				humans[#humans + 1] = ally
			end
		end
	end

	-- Mirrors C++ 0x182478ce0: requires >= 2 alive human teammates within 1000u of each other
	if #humans < 2 then
		return nil, 0
	end

	local bestCount = 0
	local bestLoc = nil
	for i = 1, #humans do
		local anchorLoc = humans[i]:GetLocation()
		local sumX, sumY, cnt = anchorLoc.x, anchorLoc.y, 1
		for j = 1, #humans do
			if i ~= j then
				local l2 = humans[j]:GetLocation()
				if J.GetDistance(anchorLoc, l2) <= 1000 then
					sumX = sumX + l2.x
					sumY = sumY + l2.y
					cnt = cnt + 1
				end
			end
		end
		if cnt >= 2 and cnt > bestCount then
			bestCount = cnt
			bestLoc = Vector(sumX / cnt, sumY / cnt, anchorLoc.z)
		end
	end

	return bestLoc, bestCount
end

function GetDesire()
	if not bot:IsAlive() or bot:IsInvulnerable() or bot:IsIllusion()
	or J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		assembleLoc = nil
		return BOT_MODE_DESIRE_NONE
	end

	-- Mirrors C++ 0x182478ce0: require HP > 75% and post-early-laning
	local minTime = J.IsModeTurbo() and (5.5 * 60) or (8 * 60)
	if DotaTime() < minTime or J.GetHP(bot) <= 0.75 then
		assembleLoc = nil
		return BOT_MODE_DESIRE_NONE
	end

	-- Yield to higher-priority macro commitments (Tormentor, Roshan, Base Defense, Assigned Defense, Push Campaign)
	local myTeam = GetTeam()
	local ourAnc = GetAncient(myTeam)
	if Strategy.GetTormentorLockLevel() ~= "none"
	or Strategy.IsRoshanCommitted()
	or Strategy.ShouldJoinPushCampaign(bot)
	or Strategy.IsAssignedDefender(bot)
	or J.Utils.CountEnemyHeroesOnHighGround(myTeam) >= 1
	or (ourAnc ~= nil and J.Utils.CountEnemyHeroesNear(ourAnc:GetLocation(), 2400) >= 1) then
		assembleLoc = nil
		return BOT_MODE_DESIRE_NONE
	end

	-- Do not pull a behind Pos 1 carry out of comeback farm just to follow humans wandering
	if Strategy.IsBehindMidGame() and J.GetPosition(bot) == 1 then
		assembleLoc = nil
		return BOT_MODE_DESIRE_NONE
	end

	local clusterLoc, clusterCount = FindHumanClusterLocation()
	if clusterLoc == nil or clusterCount < 2 then
		assembleLoc = nil
		return BOT_MODE_DESIRE_NONE
	end

	-- Skip if walking straight into a hopeless suicide fight
	local fight = Strategy.EvaluateAreaFight(clusterLoc, 1500, bot)
	if fight.suicide then
		assembleLoc = nil
		return BOT_MODE_DESIRE_NONE
	end

	assembleLoc = clusterLoc
	local dist = GetUnitToLocationDistance(bot, clusterLoc)
	-- Mirrors C++ 0x182478ce0 exact scaling: clamp(dist / 3000, 0, 1) * 0.4 + 0.2 (0.2..0.6)
	local desire = Clamp(dist / 3000.0, 0.0, 1.0) * 0.4 + 0.2
	return desire
end

function OnStart()
end

function OnEnd()
	assembleLoc = nil
end

function Think()
	if not bot:IsAlive() or J.CanNotUseActionExceptQueue(bot) then return end
	if assembleLoc == nil then return end

	-- If enemy heroes are actively fighting near the human squad (and not suicide), pitch in!
	local nearEnemies = bot:GetNearbyHeroes(1200, true, BOT_MODE_NONE) or {}
	local bestEnemy = nil
	local bestScore = -1
	for _, e in ipairs(nearEnemies) do
		if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and J.CanBeAttacked(e)
		and GetUnitToLocationDistance(e, assembleLoc) <= 1100 then
			local sc = (1.3 - J.GetHP(e)) * (J.IsCore(e) and 1.3 or 1.0)
			if sc > bestScore then
				bestScore = sc
				bestEnemy = e
			end
		end
	end
	if bestEnemy ~= nil then
		bot:SetTarget(bestEnemy)
		bot:Action_AttackUnit(bestEnemy, false)
		return
	end

	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "assemble_humans") then return end

	local dist = GetUnitToLocationDistance(bot, assembleLoc)
	if dist > 420 then
		bot:Action_MoveToLocation(assembleLoc)
	elseif DotaTime() >= fNextJitterTime then
		-- Mirrors C++ 0x1824979b0: hold position within ~300u of the human squad
		bot:Action_MoveToLocation(assembleLoc + RandomVector(280))
		fNextJitterTime = DotaTime() + RandomFloat(0.9, 1.8)
	end
end
