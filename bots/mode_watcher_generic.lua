local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Customize = require(GetScriptDirectory()..'/Customize/general')

local targetWatcher = nil
local targetWatcherDist = 10000
local channelAttemptStart = 0
local channelAttemptWatcher = nil
local watcherBlacklist = {} -- [watcherKey] = expireTime

local WATCHER_SEARCH_RANGE = 1400
local WATCHER_CAST_RANGE = 190
local WATCHER_CHANNEL_TIMEOUT = 1.8
local WATCHER_BLACKLIST_DURATION = 25.0

local function GetWatcherKey(unit)
	local loc = unit:GetLocation()
	return tostring(math.floor(loc.x / 64)) .. '_' .. tostring(math.floor(loc.y / 64))
end

local function IsWatcherBlacklisted(unit)
	local key = GetWatcherKey(unit)
	local untilTime = watcherBlacklist[key]
	if untilTime ~= nil then
		if DotaTime() < untilTime then
			return true
		end
		watcherBlacklist[key] = nil
	end
	return false
end

local function BlacklistWatcher(unit)
	if unit == nil or unit:IsNull() then return end
	watcherBlacklist[GetWatcherKey(unit)] = DotaTime() + WATCHER_BLACKLIST_DURATION
end

local function IsSuitableToCaptureWatcher()
	if J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return false
	end
	if J.GetEnemiesAroundAncient(bot, 3200) > 0 then
		return false
	end
	if J.GetHP(bot) < 0.5 then
		return false
	end

	local botTarget = J.GetProperTarget(bot)
	if (J.IsGoingOnSomeone(bot) and J.IsValidTarget(botTarget) and GetUnitToUnitDistance(bot, botTarget) < 900)
	or J.IsDefending(bot)
	or (J.IsDoingTormentor(bot) and J.IsTormentor(botTarget))
	or (J.IsDoingRoshan(bot) and J.IsRoshan(botTarget))
	or (J.IsRetreating(bot) and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE)
	or bot:WasRecentlyDamagedByAnyHero(5)
	or bot:GetActiveMode() == BOT_MODE_DEFEND_ALLY
	then
		return false
	end

	local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
	if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1 then
		return false
	end

	return true
end

local function FindClosestActivatableWatcher()
	local closest = nil
	local bestDist = WATCHER_SEARCH_RANGE
	local myTeam = GetTeam()

	for _, unit in pairs(GetUnitList(UNIT_LIST_ALL)) do
		if unit ~= nil
		and not unit:IsNull()
		and unit:GetUnitName() == 'npc_dota_lantern'
		and unit:GetTeam() ~= myTeam
		and not IsWatcherBlacklisted(unit)
		then
			local d = GetUnitToUnitDistance(bot, unit)
			if d < bestDist then
				closest = unit
				bestDist = d
			end
		end
	end

	return closest, bestDist
end

function GetDesire()
	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then
		return BOT_MODE_DESIRE_NONE
	end

	-- Dota 2 7.41+/7.42 no longer pre-grants ability_lamp_use on npc_dota_hero_base;
	-- Valve's C++ CDOTA_BotMode_Watcher::Think calls FindAbilityByName("ability_lamp_use"),
	-- gets NULL, and traps bots moving onto the Watcher forever.
	-- Return NONE unless ability_lamp_use actually exists on this hero (e.g. granted by
	-- FretBots/Buff InteractAbilities or a future Valve fix).
	local hLampUse = bot:GetAbilityByName('ability_lamp_use')
	if hLampUse == nil then
		return BOT_MODE_DESIRE_NONE
	end

	if DotaTime() < 0 then
		return BOT_MODE_DESIRE_NONE
	end

	if bot:IsChanneling() and targetWatcher ~= nil and not targetWatcher:IsNull()
	and GetUnitToUnitDistance(bot, targetWatcher) <= WATCHER_CAST_RANGE + 80
	then
		return BOT_MODE_DESIRE_HIGH
	end

	if not IsSuitableToCaptureWatcher() then
		return BOT_MODE_DESIRE_NONE
	end

	targetWatcher, targetWatcherDist = FindClosestActivatableWatcher()
	if targetWatcher ~= nil then
		return RemapValClamped(targetWatcherDist, WATCHER_SEARCH_RANGE, 0, BOT_MODE_DESIRE_VERYLOW, BOT_MODE_DESIRE_MODERATE)
	end

	return BOT_MODE_DESIRE_NONE
end

function OnStart()
	channelAttemptStart = 0
	channelAttemptWatcher = nil
end

function OnEnd()
	targetWatcher = nil
	targetWatcherDist = 10000
	channelAttemptStart = 0
	channelAttemptWatcher = nil
end

function Think()
	if J.CanNotUseActionExceptQueue(bot) then return end
	if bot:IsChanneling() then
		channelAttemptStart = 0
		return
	end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "watcher") then return end

	local hLampUse = bot:GetAbilityByName('ability_lamp_use')
	if hLampUse == nil or targetWatcher == nil or targetWatcher:IsNull() or targetWatcher:GetTeam() == GetTeam() then
		targetWatcher = nil
		return
	end

	local dist = GetUnitToUnitDistance(bot, targetWatcher)
	if dist > WATCHER_CAST_RANGE then
		channelAttemptStart = 0
		bot:Action_MoveToLocation(targetWatcher:GetLocation())
		return
	end

	-- Guard against cooldown/disabled Watchers whose internal modifier_watcher_state == 0
	-- cannot be inspected directly from Bot VM: if channeling does not begin promptly,
	-- blacklist this Watcher temporarily so the bot never gets stuck.
	local now = DotaTime()
	if channelAttemptWatcher ~= targetWatcher or channelAttemptStart == 0 then
		channelAttemptWatcher = targetWatcher
		channelAttemptStart = now
	elseif now - channelAttemptStart > WATCHER_CHANNEL_TIMEOUT then
		BlacklistWatcher(targetWatcher)
		targetWatcher = nil
		channelAttemptStart = 0
		channelAttemptWatcher = nil
		return
	end

	bot:Action_UseAbilityOnEntity(hLampUse, targetWatcher)
end
