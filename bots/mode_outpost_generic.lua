-- Load probe (which files stop at load: 20 'error in error handling' at every start).
print('[Load] mode_outpost_generic start')
local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Customize = require( GetScriptDirectory()..'/Customize/general' )
local StuckGuard = require(GetScriptDirectory()..'/FunLib/stuck_guard')
local Objectives = require(GetScriptDirectory()..'/FunLib/objectives')

local Outposts = {}
local DidWeGetOutpost = false
local ClosestOutpost = nil
local ClosestOutpostDist = 10000

local IsEnemyTier2Down = false
local hAbilityCapture = bot:GetAbilityByName('ability_capture')

function GetDesire()
	-- local cacheKey = 'GetOutpostDesire'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.5 * (1 + Customize.ThinkLess))
	-- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
	if StuckGuard.Blocked(bot, 'outpost', BOT_MODE_OUTPOST, 120) then return BOT_ACTION_DESIRE_NONE end
	if Objectives.IsIdle(bot) then return BOT_ACTION_DESIRE_NONE end
	local res = GetDesireHelper()
	-- J.Utils.SetCachedVars(cacheKey, res)
	return res
end
function GetDesireHelper()
	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return BOT_MODE_DESIRE_NONE end

	if not IsEnemyTier2Down
	then
		if GetTower(GetOpposingTeam(), TOWER_TOP_2) == nil
		or GetTower(GetOpposingTeam(), TOWER_MID_2) == nil
		or GetTower(GetOpposingTeam(), TOWER_BOT_2) == nil
		then
			IsEnemyTier2Down = true
		end
	end

	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return BOT_MODE_DESIRE_NONE;
	end

	if J.GetEnemiesAroundAncient(bot, 3200) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

	-- local botMode = bot:GetActiveMode()
	-- if (J.IsPushing(bot) or J.IsDefending(bot) or J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)
	-- or botMode == BOT_MODE_RUNE or botMode == BOT_MODE_SECRET_SHOP or botMode == BOT_MODE_WARD or botMode == BOT_MODE_ROAM)
	-- and bot:GetActiveModeDesire() >= BOT_MODE_DESIRE_HIGH then
	-- 	return BOT_MODE_DESIRE_NONE
	-- end

	----------
	-- Outpost
	----------

	if not IsEnemyTier2Down then return BOT_ACTION_DESIRE_NONE end

	if not DidWeGetOutpost
	then
		if botName == 'npc_dota_hero_invoker' then return BOT_ACTION_DESIRE_NONE end
		for _, unit in pairs(GetUnitList(UNIT_LIST_ALL))
		do
			if unit:GetUnitName() == '#DOTA_OutpostName_North'
			or unit:GetUnitName() == '#DOTA_OutpostName_South'
			then
				table.insert(Outposts, unit)
			end
		end

		DidWeGetOutpost = true
	end

	if (bot.outpostBanUntil or -math.huge) > DotaTime() then return BOT_ACTION_DESIRE_NONE end
	ClosestOutpost, ClosestOutpostDist = GetClosestOutpost()
	if ClosestOutpost ~= nil and ClosestOutpostDist < 3000
	and not IsEnemyCloserToOutpostLoc(ClosestOutpost:GetLocation(), ClosestOutpostDist)
	and IsSuitableToCaptureOutpost()
	then
		if GetUnitToUnitDistance(bot, ClosestOutpost) < 600
		then
			local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), bot:GetCurrentVisionRange())
			if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
			then
				return BOT_ACTION_DESIRE_NONE
			end
		end

		return RemapValClamped(GetUnitToUnitDistance(bot, ClosestOutpost), 3000, 0, BOT_ACTION_DESIRE_VERYLOW, BOT_ACTION_DESIRE_HIGH )
	end

	return BOT_ACTION_DESIRE_NONE
end

function OnStart()

end

function OnEnd()
	ClosestOutpost = nil
	ClosestOutpostDist = 10000
	ShouldWaitInBaseToHeal = false
end

function Think()
	if J.CanNotUseAction(bot) then return end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "outpost") then return end

	if ClosestOutpost ~= nil
	then
		-- The outpost's hull keeps a hero ~400 from its center: "> 300" walked
		-- into it forever and nobody ever captured one (outposts_captured 0
		-- for all ten, Riki/Undying/Sniper "stand still 5 s in outpost" at
		-- 0.79, bot vs bot 9105279794). No closer for 1 s within 650 = there.
		local d = GetUnitToUnitDistance(bot, ClosestOutpost)
		local t = DotaTime()
		if not bot._opApproach or bot._opApproach.u ~= ClosestOutpost or d < bot._opApproach.d - 20 then
			bot._opApproach = { u = ClosestOutpost, d = d, t = t }
		end
		local there = d <= 300 or (d <= 650 and t - bot._opApproach.t > 1.0)
		if not there
		then
			bot.outpostNearSince = nil
			bot:Action_MoveToLocation(ClosestOutpost:GetLocation())
			return
		else
			-- Capturing is a channel: re-issuing the order every frame cancels it.
			if bot:IsChanneling() or bot:IsUsingAbility() then return end
			bot.outpostNearSince = bot.outpostNearSince or DotaTime()
			if DotaTime() - bot.outpostNearSince > 8 then
				-- Standing there without capturing: give up on it for a while.
				print('[Outpost] '..botName..' could not capture '..ClosestOutpost:GetUnitName()..', skipping it')
				bot.outpostBanUntil = DotaTime() + 180
				bot.outpostNearSince = nil
				ClosestOutpost = nil
				return
			end
			hAbilityCapture = bot:GetAbilityByName('ability_capture')
			if hAbilityCapture then
				bot:Action_UseAbilityOnEntity(hAbilityCapture, ClosestOutpost)
			else
				bot:Action_AttackUnit(ClosestOutpost, false)
			end
			return
		end
	end
end

function GetClosestOutpost()
	local closest = nil
	local dist = 10000

	for i = 1, 2
	do
		if Outposts[i] ~= nil
		and Outposts[i]:GetTeam() ~= GetTeam()
		and GetUnitToUnitDistance(bot, Outposts[i]) < dist
		and not Outposts[i]:IsNull()
		and not Outposts[i]:IsInvulnerable()
		then
			closest = Outposts[i]
			dist = GetUnitToUnitDistance(bot, Outposts[i])
		end
	end

	return closest, dist
end

function IsEnemyCloserToOutpostLoc(opLoc, botDist)
	for _, id in pairs(GetTeamPlayers(GetOpposingTeam()))
	do
		local info = GetHeroLastSeenInfo(id)

		if info ~= nil
		then
			local dInfo = info[1]
			if dInfo ~= nil
			then
				if dInfo ~= nil
				and dInfo.time_since_seen < 5
				and J.GetDistance(dInfo.location, opLoc) < botDist
				then
					return true
				end
			end
		end
	end

	return false
end

function IsSuitableToCaptureOutpost()
	local botTarget = J.GetProperTarget(bot)

	if (J.IsGoingOnSomeone(bot) and J.IsValidTarget(botTarget) and GetUnitToUnitDistance(bot, botTarget) < 700)
	or J.IsDefending(bot)
	or (J.IsDoingTormentor(bot) and J.IsTormentor(botTarget) and J.IsAttacking(bot))
	or (J.IsDoingRoshan(bot) and J.IsRoshan(botTarget) and J.IsAttacking(bot))
	or (J.IsRetreating(bot) and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_HIGH)
	or bot:WasRecentlyDamagedByAnyHero(5)
	or bot:GetActiveMode() == BOT_MODE_DEFEND_ALLY
	or J.GetNumOfAliveHeroes( false ) < J.GetNumOfAliveHeroes( true )
	then
		return false
	end

	return true
end

-- The Tormentor rides on this mode (the engine skips the side shop mode
-- it lived in): whichever wants more wins; its Think runs while it does.
do
	local okT, Torm = pcall(dofile, GetScriptDirectory()..'/mode_side_shop_generic')
	print('[Torm] '..botName..' Tormentor logic: '..(okT and type(Torm) or ('load error '..tostring(Torm))))
	if okT and type(Torm) == 'table' and Torm.GetDesire and Torm.Think then
		local OutpostGetDesire, OutpostThink = GetDesire, Think
		local tormOn = false
		GetDesire = function()
			local o = OutpostGetDesire() or 0
			local okD, t = pcall(Torm.GetDesire)
			t = (okD and type(t) == 'number') and t or 0
			if t > o and not tormOn then print('[Torm] '..botName..' goes for the Tormentor ('..string.format('%.2f', t)..')') end
			tormOn = t > o
			return tormOn and t or o
		end
		Think = function()
			if tormOn then return Torm.Think() end
			return OutpostThink()
		end
	elseif not okT then
		print('[Diag] Tormentor logic failed to load: '..tostring(Torm))
	end
end

-- Per-mode timing (FunLib/prof).
local __Prof = require(GetScriptDirectory()..'/FunLib/prof')
if GetDesire then GetDesire = __Prof.Wrap('outpost', GetDesire) end
if Think then Think = __Prof.Wrap('outpost think', Think) end

print('[Load] mode_outpost_generic end')
