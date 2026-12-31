
-- macOS compatibility: Valve's VScript on Mac resolves require() paths differently.
-- Extend package.path to include the script directory so both path styles work.
if package and package.path then
	local scriptPath = GetScriptDirectory()
	if not string.find(package.path, scriptPath, 1, true) then
		package.path = package.path .. ";" .. scriptPath .. "/?.lua"
		package.path = package.path .. ";" .. scriptPath .. "/?/init.lua"
	end
end

local Utils = require( GetScriptDirectory()..'/FunLib/utils')

-- Override this func for the script to use
local orig_GetTeamPlayers = GetTeamPlayers
local direTeamPlaters = nil
function GetTeamPlayers(nTeam, bypass)
	if bypass then return orig_GetTeamPlayers(nTeam) end
	-- local cacheKey = 'GetTeamPlayers'..tostring(nTeam)
	-- local cache = Utils.GetCachedVars(cacheKey, 5)
	-- if cache ~= nil then return cache end

	local nIDs = orig_GetTeamPlayers(nTeam)
	if nTeam == TEAM_DIRE then
		if direTeamPlaters ~= nil then
			return direTeamPlaters
		end
		
		local sHuman = {}
		for idx, id in pairs(nIDs) do
			if not IsPlayerBot(id)
			then
				table.insert(sHuman, id)
			end
		end

		if #sHuman > 0 then
			local nBotIDs = {5, 6, 7, 8, 9}
			nIDs = {}

			for i = 1, #nBotIDs do table.insert(nIDs, nBotIDs[i]) end

			-- Map it directly
			for i = 1, #sHuman do
				for j = 1, 5 do
					if sHuman[i] + 5 == nBotIDs[j]
					then
						nIDs[j] = sHuman[i]
					end
				end
			end

			-- "Shift" > 4
			for i = #nIDs, 1, -1 do
				local hCount = 0
				if nIDs[i] > 4 then
					for j = 1, #nIDs do
						if nIDs[j + i] ~= nil and nIDs[j + i] < 5 then
							hCount = hCount + 1
						end
					end
					nIDs[i] = nIDs[i] + hCount
				end
			end
		end
		direTeamPlaters = nIDs
	end
	-- Utils.SetCachedVars(cacheKey, nIDs)
	return nIDs
end

-- Override the print function
local orig_print = print
function print(...)
    if not Utils.DebugMode then return end

    local args = {...}
    for i, v in ipairs(args) do
        args[i] = tostring(v) -- Convert all arguments to strings
    end
    local output = table.concat(args, "\t") -- Concatenate with tab as separator

    orig_print(output)
end

local original_GetUnitToUnitDistance = GetUnitToUnitDistance
function GetUnitToUnitDistance(unit1, unit2)
	if not unit1 then
		print("[Error] GetUnitToUnitDistance called with invalid unit 1")
		if debug and debug.traceback then print("Stack Trace:", debug.traceback()) end
		return 1000
	end
	if unit2 == nil or unit2:GetLocation() == nil then
		if unit1 then
			print("[Error] GetUnitToUnitDistance called with invalid unit 2, the unit 1 is: " .. unit1:GetUnitName())
			if debug and debug.traceback then print("Stack Trace:", debug.traceback()) end
		end
		return 1000
	end
	return original_GetUnitToUnitDistance(unit1, unit2)
end

local originalWasRecentlyDamagedByAnyHero = CDOTA_Bot_Script.WasRecentlyDamagedByAnyHero
function CDOTA_Bot_Script:WasRecentlyDamagedByAnyHero(fInterval)
    if self == nil or self:IsNull() or not self:IsHero() or self:GetTeam() ~= GetTeam() then
		return false
	end
    return originalWasRecentlyDamagedByAnyHero(self, fInterval)
end

local originalWasRecentlyDamagedByHero = CDOTA_Bot_Script.WasRecentlyDamagedByHero
function CDOTA_Bot_Script:WasRecentlyDamagedByHero(hHero, fInterval)
    if self == nil or self:IsNull() or not self:IsHero() or self:GetTeam() ~= GetTeam() then
		return false
	end
    if hHero == nil or hHero:IsNull() then
		return false
	end
    return originalWasRecentlyDamagedByHero(self, hHero, fInterval)
end

local originalGetNearbyTowers = CDOTA_Bot_Script.GetNearbyTowers
function CDOTA_Bot_Script:GetNearbyTowers(nRadius, bEnemies)
    if not self:IsHero() then
		-- print("GetNearbyTowers has been called on non hero")
		-- print("Stack Trace:", debug.traceback())
		return nil
	end
    return originalGetNearbyTowers(self, math.min(nRadius, 1600), bEnemies)
end

local originalIsIllusion = CDOTA_Bot_Script.IsIllusion
function CDOTA_Bot_Script:IsIllusion()
    if not self:IsHero() then
		-- print("IsIllusion has been called on non hero")
		-- print("Stack Trace:", debug.traceback())
		return nil
	end
    if not self:CanBeSeen() then
		-- print("IsIllusion has been called on non hero")
		-- print("Stack Trace:", debug.traceback())
		return nil
	end

	if self:GetTeam() ~= GetTeam() then
		return false
	end
    return originalIsIllusion(self)
end

local originalHasModifier = CDOTA_Bot_Script.HasModifier
function CDOTA_Bot_Script:HasModifier(sModifierName)
    if not self:CanBeSeen() then
		return false
		-- print("HasModifier has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
	end
    -- if not self:IsHero() then
	-- 	print("HasModifier has been called on non hero")
	-- 	print("Stack Trace:", debug.traceback())
	-- end
    return originalHasModifier(self, sModifierName)
end

local originalGetLocation = CDOTA_Bot_Script.GetLocation
function CDOTA_Bot_Script:GetLocation()
    if self == nil or (not self:IsBuilding() and not self:CanBeSeen()) then
		return nil
		-- print("GetLocation has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
	end
    return originalGetLocation(self)
end
local originalGetMagicResist = CDOTA_Bot_Script.GetMagicResist
function CDOTA_Bot_Script:GetMagicResist()
    if self == nil or not self:CanBeSeen() then
		return 1
		-- print("GetMagicResist has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
	end
    return originalGetMagicResist(self)
end

local originalIsInvulnerable = CDOTA_Bot_Script.IsInvulnerable
function CDOTA_Bot_Script:IsInvulnerable()
    if not self:CanBeSeen() then
		-- print("IsInvulnerable has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
		return false
	end
	if self:HasModifier('modifier_dazzle_nothl_projection_soul_debuff') then
		return false
	end
	-- Patch 7.31-7.42 respawn fountain protection lasts FOREVER until the hero issues an order!
	-- Treating it as invulnerable freezes every mode (IsInvulnerable() -> return 0) causing 5-10m AFK abandons!
	if self:GetTeam() == GetTeam() and self:HasModifier('modifier_fountain_invulnerability') then
		return false
	end
    return originalIsInvulnerable(self)
end

local originalIsAttackImmune = CDOTA_Bot_Script.IsAttackImmune
function CDOTA_Bot_Script:IsAttackImmune()
    if not self:CanBeSeen() then
		-- print("IsAttackImmune has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
		return false
	end
    return originalIsAttackImmune(self)
end

local originalIsUsingAbility = CDOTA_Bot_Script.IsUsingAbility
function CDOTA_Bot_Script:IsUsingAbility()
    if not self:CanBeSeen() or not self:IsHero() then
		-- print("IsUsingAbility has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
		return false
	end
    return originalIsUsingAbility(self)
end

local originalIsChanneling = CDOTA_Bot_Script.IsChanneling
function CDOTA_Bot_Script:IsChanneling()
    if not self:CanBeSeen() then
		-- print("IsChanneling has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
		return false
	end
    return originalIsChanneling(self)
end

local originalGetAttackTarget = CDOTA_Bot_Script.GetAttackTarget
function CDOTA_Bot_Script:GetAttackTarget()
    if not self:CanBeSeen() then
		-- print("GetAttackTarget has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
		return nil
	end
    return originalGetAttackTarget(self)
end

local originalGetNearbyHeroes = CDOTA_Bot_Script.GetNearbyHeroes
function CDOTA_Bot_Script:GetNearbyHeroes(nRadius, bEnemies, nMode)
    if not self:CanBeSeen() then
		-- print("GetNearbyHeroes has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
		return nil
	end
    return originalGetNearbyHeroes(self, math.min(nRadius, 1600), bEnemies, nMode)
end

local originalIsMagicImmune = CDOTA_Bot_Script.IsMagicImmune
function CDOTA_Bot_Script:IsMagicImmune()
	if not self then return false end
	-- local cacheKey = 'IsMagicImmune'..self:GetUnitName()
	-- local cache = Utils.GetCachedVars(cacheKey, 0.15)
	-- if cache ~= nil then return cache end

	if self:CanBeSeen() then
        if originalIsMagicImmune(self)
        or self:HasModifier('modifier_magic_immune')
        or self:HasModifier('modifier_juggernaut_blade_fury')
        or self:HasModifier('modifier_life_stealer_rage')
        or self:HasModifier('modifier_black_king_bar_immune')
        or self:HasModifier('modifier_huskar_life_break_charge')
        or self:HasModifier('modifier_grimstroke_scepter_buff')
        or self:HasModifier('modifier_pangolier_rollup')
        or self:HasModifier('modifier_lion_mana_drain_immunity')
        or self:HasModifier('modifier_dawnbreaker_fire_wreath_magic_immunity_tooltip')
        or self:HasModifier('modifier_rattletrap_cog_immune')
        or self:HasModifier('modifier_legion_commander_press_the_attack_immunity')
        then
			-- Utils.SetCachedVars(cacheKey, true)
            return true
        end
    end
	-- Utils.SetCachedVars(cacheKey, false)
    return false
end

local o_RandomFloat = RandomFloat
local epsilon = 0.00000001
function RandomFloat(fMin, fMax)
	return fMin + math.random() * (fMax - fMin + epsilon)
end

local originalGetNearbyNeutralCreeps = CDOTA_Bot_Script.GetNearbyNeutralCreeps
function CDOTA_Bot_Script:GetNearbyNeutralCreeps( nRadius)
    return originalGetNearbyNeutralCreeps(self, math.min(nRadius, 1600))
end

local originalGetNearbyLaneCreeps = CDOTA_Bot_Script.GetNearbyLaneCreeps
function CDOTA_Bot_Script:GetNearbyLaneCreeps( nRadius, bEnemies)
    -- if not self or not self:IsBot() then
	-- 	print("GetNearbyLaneCreeps has been called on unit is not a bot")
	-- 	print("Stack Trace:", debug.traceback())
	-- 	return nil
	-- end
    return originalGetNearbyLaneCreeps(self, math.min(nRadius, 1600), bEnemies)
end

local originalGetNearbyCreeps = CDOTA_Bot_Script.GetNearbyCreeps
function CDOTA_Bot_Script:GetNearbyCreeps( nRadius, bEnemies)
    return originalGetNearbyCreeps(self, math.min(nRadius, 1600), bEnemies)
end

local originalGetUnitName = CDOTA_Bot_Script.GetUnitName
function CDOTA_Bot_Script:GetUnitName()
	local uName = originalGetUnitName(self)
	if string.find( uName, "lone_druid_bear" ) then
		uName = 'npc_dota_hero_lone_druid_bear'
	end
	return uName
end

local function IsUnitInShop(unit)
	if unit == nil or unit:IsNull() then return false end
	return (unit.DistanceFromFountain and unit:DistanceFromFountain() == 0)
		or (unit.DistanceFromSecretShop and unit:DistanceFromSecretShop() == 0)
end

local function IsItemInActiveSlot(unit, hItem)
	if unit == nil or hItem == nil or hItem:IsNull() then return false end
	local slots = { 0, 1, 2, 3, 4, 5, 15, 16 }
	for i = 1, #slots do
		if unit:GetItemInSlot(slots[i]) == hItem then
			return true
		end
	end
	if hItem:GetName() == 'item_horn_of_battle_greater' then
		for s = 6, 8 do
			if unit:GetItemInSlot(s) == hItem then
				return true
			end
		end
	end
	return false
end

local function IsItemOnBackpackCooldown(unit, hItem)
	if unit == nil or hItem == nil or hItem:IsNull() then return false end
	local name = hItem:GetName()
	if name == 'item_horn_of_battle_greater' then return false end
	if IsUnitInShop(unit) then
		if unit._bpItemReadyAt then unit._bpItemReadyAt[hItem] = nil end
		if unit._bpNameReadyAt and name then unit._bpNameReadyAt[name] = nil end
		return false
	end
	local now = DotaTime()
	if unit._bpItemReadyAt and unit._bpItemReadyAt[hItem] ~= nil and now < unit._bpItemReadyAt[hItem] then
		return true
	end
	if unit._bpNameReadyAt and name ~= nil and unit._bpNameReadyAt[name] ~= nil and now < unit._bpNameReadyAt[name] then
		return true
	end
	return false
end

local COMMAND_RESTRICTED_MODIFIERS = {
	'modifier_axe_berserkers_call',
	'modifier_bex_engorge_victim',
	'modifier_bex_madness_debuff',
	'modifier_bex_madness_debuff_attack_logic',
	'modifier_bex_howling_mass_transform',
	'modifier_bex_howling_mass_ejection_knockback',
	'modifier_bex_howling_mass_force_ult_death_anim',
	'modifier_bex_eldritch_grasp_pull',
	'modifier_juggernaut_omnislash',
	'modifier_juggernaut_omnislash_invulnerability',
	'modifier_faceless_void_time_walk',
	'modifier_storm_spirit_ball_lightning',
	'modifier_ember_spirit_sleight_of_fist_caster',
	'modifier_morphling_waveform',
	'modifier_void_spirit_astral_step_caster',
	'modifier_legion_commander_duel',
	'modifier_winter_wyvern_winters_curse',
	'modifier_huskar_life_break_charge',
	'modifier_spirit_breaker_charge_of_darkness',
	'modifier_lich_sinister_gaze',
	'modifier_dark_willow_debuff_fear',
	'modifier_lone_druid_savage_roar',
	'modifier_terrorblade_fear',
	'modifier_muerta_dead_shot_fear',
	'modifier_queenofpain_sonic_wave_fear',
	'modifier_pudge_meat_hook',
}

local function IsUnitCommandRestricted(unit)
	if unit == nil or unit:IsNull() then return true end
	for i = 1, #COMMAND_RESTRICTED_MODIFIERS do
		if unit:HasModifier(COMMAND_RESTRICTED_MODIFIERS[i]) then
			return true
		end
	end
	return false
end

local _cachedMapBounds = nil
local function GetSafeMapBounds()
	if _cachedMapBounds ~= nil then
		return _cachedMapBounds
	end
	if type(GetWorldBounds) == 'function' then
		local ok, b1, b2, b3, b4 = pcall(GetWorldBounds)
		if ok then
			local minX, minY, maxX, maxY
			if type(b1) == 'table' then
				minX, minY, maxX, maxY = b1[1], b1[2], b1[3], b1[4]
			elseif type(b1) == 'number' and type(b2) == 'number' and type(b3) == 'number' and type(b4) == 'number' then
				minX, minY, maxX, maxY = b1, b2, b3, b4
			end
			if type(minX) == 'number' and type(minY) == 'number'
			and type(maxX) == 'number' and type(maxY) == 'number'
			and maxX > minX + 4000 and maxY > minY + 4000 then
				-- Keep 16u safety margin inside real engine world bounds so order 45 never fires
				-- while preserving Wisdom Shrines (±8167), outer camps (±8430), and outer ward spots (±8433).
				_cachedMapBounds = { minX + 16, minY + 16, maxX - 16, maxY - 16 }
				return _cachedMapBounds
			end
		end
	end
	-- Patch 7.33-7.42 expanded map fallback
	_cachedMapBounds = { -8550, -8550, 8550, 8550 }
	return _cachedMapBounds
end

local function ClampLocToMap(vLocation)
	if vLocation == nil then return nil end
	local t = type(vLocation)
	if t ~= 'userdata' and t ~= 'table' then return vLocation end
	local x, y = vLocation.x, vLocation.y
	if x == nil or y == nil then return vLocation end
	local b = GetSafeMapBounds()
	if x > b[3] or x < b[1] or y > b[4] or y < b[2] then
		return Vector(math.max(b[1], math.min(b[3], x)), math.max(b[2], math.min(b[4], y)), vLocation.z or 128)
	end
	return vLocation
end

local function IsAbilityAnItem(hAbility)
	if hAbility == nil or hAbility.IsNull == nil or hAbility:IsNull() or hAbility.GetName == nil then return false end
	local name = hAbility:GetName()
	return name ~= nil and string.sub(name, 1, 5) == 'item_'
end

local function CanUnitCastAbilitySafe(unit, hAbility)
	if unit == nil or unit.IsNull == nil or unit:IsNull() or unit.IsAlive == nil or not unit:IsAlive() then
		return false
	end
	if hAbility == nil then
		return false
	end
	local abType = type(hAbility)
	if (abType ~= 'table' and abType ~= 'userdata') or hAbility.IsNull == nil or hAbility:IsNull() or hAbility.GetName == nil then
		return false
	end
	if hAbility.IsHidden ~= nil and hAbility:IsHidden() then
		return false
	end
	local abName = hAbility:GetName()
	-- Lifestealer Consume is UNRESTRICTED | IMMEDIATE and legally castable while infested
	if abName ~= 'life_stealer_consume' and IsUnitCommandRestricted(unit) then
		return false
	end
	if IsAbilityAnItem(hAbility) then
		if hAbility.IsActivated and not hAbility:IsActivated() then
			return false
		end
		if not IsItemInActiveSlot(unit, hAbility) then
			return false
		end
		if IsItemOnBackpackCooldown(unit, hAbility) then
			return false
		end
	end
	return true
end

local function IsInvalidDeadEntityTarget(hTarget)
	if hTarget == nil then
		return true
	end
	local t = type(hTarget)
	if t ~= 'table' and t ~= 'userdata' then
		return true
	end
	if hTarget.IsNull == nil or hTarget:IsNull() then
		return true
	end
	-- Reject non-unit handles (e.g. ability/item handles or vectors accidentally passed as hTarget)
	-- while never blocking valid map entities (Watchers/Outposts/Lotus Pools/Twin Gates) which expose CDOTA_BaseNPC methods
	if hTarget.IsHero == nil or hTarget.IsCreep == nil or hTarget.IsAlive == nil then
		return true
	end
	-- Guard dead hero/creep targets (order 19) while never blocking non-living map entities (Watchers/Outposts/Lotus Pools)
	if (hTarget:IsHero() or hTarget:IsCreep()) and not hTarget:IsAlive() then
		return true
	end
	return false
end

local originalAction_UseAbility = CDOTA_Bot_Script.Action_UseAbility
if originalAction_UseAbility then
	function CDOTA_Bot_Script:Action_UseAbility(hAbility)
		if not CanUnitCastAbilitySafe(self, hAbility) then
			return nil
		end
		return originalAction_UseAbility(self, hAbility)
	end
end

local originalActionPush_UseAbility = CDOTA_Bot_Script.ActionPush_UseAbility
if originalActionPush_UseAbility then
	function CDOTA_Bot_Script:ActionPush_UseAbility(hAbility)
		if not CanUnitCastAbilitySafe(self, hAbility) then
			return nil
		end
		return originalActionPush_UseAbility(self, hAbility)
	end
end

local originalActionQueue_UseAbility = CDOTA_Bot_Script.ActionQueue_UseAbility
if originalActionQueue_UseAbility then
	function CDOTA_Bot_Script:ActionQueue_UseAbility(hAbility)
		if not CanUnitCastAbilitySafe(self, hAbility) then
			return nil
		end
		return originalActionQueue_UseAbility(self, hAbility)
	end
end

-- Unified High-Ground Elevation Lock (engine action boundary):
-- Prevents ANY mode or ANY hero skill (Move / Attack / Spell / Blink) from walking a defender standing ON
-- our High Ground down the ramp onto low ground into >=2-3 sieging enemies, while still allowing:
--   * Ranged attacks & spells cast WITHIN range from High Ground (zero down-ramp movement!),
--   * Single-frame melee creep-aggro pull onto High Ground (_hgCreepAggroPullTick == GameTime()),
--   * Fighting enemies ON High Ground, winning chases (+2 outnumber), and exiting via a clear opposite lane!
local function IsBlockedHighGroundRampDrop(unit, targetLoc, allowRange, hAbility)
	if unit == nil or targetLoc == nil or GetHeightLevel == nil then return false end
	if unit.IsBot == nil or not unit:IsBot() or unit.IsHero == nil or not unit:IsHero() then return false end
	if unit.IsIllusion ~= nil and unit:IsIllusion() then return false end
	if hAbility ~= nil and hAbility.GetName ~= nil then
		local abName = hAbility:GetName() or ''
		if abName == 'item_tpscroll' or abName == 'item_travel_boots' or abName == 'item_travel_boots_2' then
			return false
		end
		if abName == 'item_blink' or abName == 'item_overwhelming_blink'
		or abName == 'item_swift_blink' or abName == 'item_arcane_blink' then
			allowRange = 0
		elseif allowRange == nil then
			local cr = (hAbility.GetCastRange ~= nil) and hAbility:GetCastRange() or 0
			if cr >= 2400 then return false end
			allowRange = cr
		end
	end
	local myTeam = unit:GetTeam()
	local ourAnc = GetAncient ~= nil and GetAncient(myTeam) or nil
	if ourAnc == nil or ourAnc:IsNull() then return false end
	local ancLoc = ourAnc:GetLocation()
	local botLoc = unit:GetLocation()
	if ancLoc == nil or botLoc == nil then return false end
	local dBotAnc = math.sqrt((botLoc.x - ancLoc.x)^2 + (botLoc.y - ancLoc.y)^2)
	if dBotAnc > 3250 then return false end
	local ancH = GetHeightLevel(ancLoc)
	if GetHeightLevel(botLoc) < ancH then return false end
	local dTgtAnc = math.sqrt((targetLoc.x - ancLoc.x)^2 + (targetLoc.y - ancLoc.y)^2)
	if GetHeightLevel(targetLoc) >= ancH and dTgtAnc <= 3450 then return false end
	local dToTgt = math.sqrt((targetLoc.x - botLoc.x)^2 + (targetLoc.y - botLoc.y)^2)
	if (allowRange or 0) > 0 then
		if dToTgt <= (allowRange - 15) then return false end
		-- Check the exact cast/attack stop position: if stepping forward to cast still keeps the bot ON High Ground
		-- (e.g. support standing 350u behind T3 stepping onto the HG edge to Hex/Impale an enemy at the ramp!), ALLOW it!
		local standBack = math.max(0, (allowRange or 0) - 25)
		if dToTgt > 1 and standBack > 0 then
			local ratio = standBack / dToTgt
			local standX = targetLoc.x + (botLoc.x - targetLoc.x) * ratio
			local standY = targetLoc.y + (botLoc.y - targetLoc.y) * ratio
			local standPos = Vector(standX, standY, botLoc.z)
			local dStandAnc = math.sqrt((standX - ancLoc.x)^2 + (standY - ancLoc.y)^2)
			if GetHeightLevel(standPos) >= ancH and dStandAnc <= 3450 then
				return false
			end
		end
	end

	local enTeam = (myTeam == TEAM_RADIANT) and TEAM_DIRE or TEAM_RADIANT
	local enIds = (GetTeamPlayers ~= nil) and (GetTeamPlayers(enTeam) or {}) or {}
	local enNearBase, enNearTarget = 0, 0
	for _, pid in ipairs(enIds) do
		if IsHeroAlive ~= nil and IsHeroAlive(pid) then
			local info = GetHeroLastSeenInfo ~= nil and GetHeroLastSeenInfo(pid) or nil
			if info ~= nil and info[1] ~= nil and info[1].location ~= nil and (info[1].time_since_seen or 999) <= 10.0 then
				local el = info[1].location
				if math.sqrt((el.x - ancLoc.x)^2 + (el.y - ancLoc.y)^2) <= 4600 then
					enNearBase = enNearBase + 1
				end
				if math.sqrt((el.x - targetLoc.x)^2 + (el.y - targetLoc.y)^2) <= 2700 then
					enNearTarget = enNearTarget + 1
				end
			end
		end
	end
	if enNearBase < 2 and enNearTarget < 3 then return false end

	local alNearBase = 0
	for i = 1, 5 do
		local m = GetTeamMember ~= nil and GetTeamMember(i) or nil
		if m ~= nil and not m:IsNull() and m:IsAlive() and not m:IsIllusion() then
			local ml = m:GetLocation()
			if ml ~= nil and math.sqrt((ml.x - ancLoc.x)^2 + (ml.y - ancLoc.y)^2) <= 3600 then
				alNearBase = alNearBase + 1
			end
		end
	end
	if alNearBase >= math.max(enNearBase, enNearTarget) + 2 then return false end

	-- Base-Lockdown Survivor Discipline (engine boundary):
	-- When <=2 allies are alive near base while >=3 enemies actively surround our base (<=4600u),
	-- NEVER walk off High Ground in ANY mode (FARM / LANING / PUSH / ROAM / DEFEND)!
	if alNearBase <= 2 and enNearBase >= 3 then
		return true
	end

	local mode = unit.GetActiveMode ~= nil and unit:GetActiveMode() or BOT_MODE_NONE
	local isDefenseOrFightMode = (mode == BOT_MODE_DEFEND_TOWER_TOP
		or mode == BOT_MODE_DEFEND_TOWER_MID
		or mode == BOT_MODE_DEFEND_TOWER_BOT
		or mode == BOT_MODE_ATTACK
		or mode == BOT_MODE_TEAM_ROAM)
	if isDefenseOrFightMode then
		return (enNearBase >= 3) or (enNearBase >= 2 and alNearBase <= enNearBase) or (enNearTarget >= 3 and alNearBase <= enNearTarget)
	end
	return enNearTarget >= 2
end

local originalAction_UseAbilityOnEntity = CDOTA_Bot_Script.Action_UseAbilityOnEntity
if originalAction_UseAbilityOnEntity then
	function CDOTA_Bot_Script:Action_UseAbilityOnEntity(hAbility, hTarget)
		if not CanUnitCastAbilitySafe(self, hAbility) or IsInvalidDeadEntityTarget(hTarget) then
			return nil
		end
		if hTarget.GetLocation ~= nil and IsBlockedHighGroundRampDrop(self, hTarget:GetLocation(), nil, hAbility) then
			return nil
		end
		return originalAction_UseAbilityOnEntity(self, hAbility, hTarget)
	end
end

local originalActionQueue_UseAbilityOnEntity = CDOTA_Bot_Script.ActionQueue_UseAbilityOnEntity
if originalActionQueue_UseAbilityOnEntity then
	function CDOTA_Bot_Script:ActionQueue_UseAbilityOnEntity(hAbility, hTarget)
		if not CanUnitCastAbilitySafe(self, hAbility) or IsInvalidDeadEntityTarget(hTarget) then
			return nil
		end
		if hTarget.GetLocation ~= nil and IsBlockedHighGroundRampDrop(self, hTarget:GetLocation(), nil, hAbility) then
			return nil
		end
		return originalActionQueue_UseAbilityOnEntity(self, hAbility, hTarget)
	end
end

local originalAction_UseAbilityOnLocation = CDOTA_Bot_Script.Action_UseAbilityOnLocation
if originalAction_UseAbilityOnLocation then
	function CDOTA_Bot_Script:Action_UseAbilityOnLocation(hAbility, vLocation)
		if not CanUnitCastAbilitySafe(self, hAbility) or vLocation == nil then
			return nil
		end
		if IsBlockedHighGroundRampDrop(self, vLocation, nil, hAbility) then
			return nil
		end
		return originalAction_UseAbilityOnLocation(self, hAbility, ClampLocToMap(vLocation))
	end
end

local originalActionQueue_UseAbilityOnLocation = CDOTA_Bot_Script.ActionQueue_UseAbilityOnLocation
if originalActionQueue_UseAbilityOnLocation then
	function CDOTA_Bot_Script:ActionQueue_UseAbilityOnLocation(hAbility, vLocation)
		if not CanUnitCastAbilitySafe(self, hAbility) or vLocation == nil then
			return nil
		end
		if IsBlockedHighGroundRampDrop(self, vLocation, nil, hAbility) then
			return nil
		end
		return originalActionQueue_UseAbilityOnLocation(self, hAbility, ClampLocToMap(vLocation))
	end
end

local originalAction_UseAbilityOnTree = CDOTA_Bot_Script.Action_UseAbilityOnTree
if originalAction_UseAbilityOnTree then
	function CDOTA_Bot_Script:Action_UseAbilityOnTree(hAbility, nTree)
		if not CanUnitCastAbilitySafe(self, hAbility) or nTree == nil then
			return nil
		end
		return originalAction_UseAbilityOnTree(self, hAbility, nTree)
	end
end

local originalActionQueue_UseAbilityOnTree = CDOTA_Bot_Script.ActionQueue_UseAbilityOnTree
if originalActionQueue_UseAbilityOnTree then
	function CDOTA_Bot_Script:ActionQueue_UseAbilityOnTree(hAbility, nTree)
		if not CanUnitCastAbilitySafe(self, hAbility) or nTree == nil then
			return nil
		end
		return originalActionQueue_UseAbilityOnTree(self, hAbility, nTree)
	end
end

local originalActionPush_UseAbilityOnEntity = CDOTA_Bot_Script.ActionPush_UseAbilityOnEntity
if originalActionPush_UseAbilityOnEntity then
	function CDOTA_Bot_Script:ActionPush_UseAbilityOnEntity(hAbility, hTarget)
		if not CanUnitCastAbilitySafe(self, hAbility) or IsInvalidDeadEntityTarget(hTarget) then
			return nil
		end
		if hTarget.GetLocation ~= nil and IsBlockedHighGroundRampDrop(self, hTarget:GetLocation(), nil, hAbility) then
			return nil
		end
		return originalActionPush_UseAbilityOnEntity(self, hAbility, hTarget)
	end
end

local originalActionPush_UseAbilityOnLocation = CDOTA_Bot_Script.ActionPush_UseAbilityOnLocation
if originalActionPush_UseAbilityOnLocation then
	function CDOTA_Bot_Script:ActionPush_UseAbilityOnLocation(hAbility, vLocation)
		if not CanUnitCastAbilitySafe(self, hAbility) or vLocation == nil then
			return nil
		end
		if IsBlockedHighGroundRampDrop(self, vLocation, nil, hAbility) then
			return nil
		end
		return originalActionPush_UseAbilityOnLocation(self, hAbility, ClampLocToMap(vLocation))
	end
end

local originalActionPush_UseAbilityOnTree = CDOTA_Bot_Script.ActionPush_UseAbilityOnTree
if originalActionPush_UseAbilityOnTree then
	function CDOTA_Bot_Script:ActionPush_UseAbilityOnTree(hAbility, nTree)
		if not CanUnitCastAbilitySafe(self, hAbility) or nTree == nil then
			return nil
		end
		return originalActionPush_UseAbilityOnTree(self, hAbility, nTree)
	end
end

local originalAction_PickUpItem = CDOTA_Bot_Script.Action_PickUpItem
if originalAction_PickUpItem then
	function CDOTA_Bot_Script:Action_PickUpItem(hItem)
		if self == nil or self:IsNull() or not self:IsAlive() or IsUnitCommandRestricted(self) or hItem == nil or hItem:IsNull() then
			return nil
		end
		-- Require a genuinely empty main slot (0..5); relying on stackable overlap fails on capped stacks
		-- (e.g. 2/2 blood_grenade, 3/3 famango) or non-owned tangoes and emits invalid order 68.
		local hasRoom = false
		for slot = 0, 5 do
			if self:GetItemInSlot(slot) == nil then
				hasRoom = true
				break
			end
		end
		if not hasRoom then
			return nil
		end
		return originalAction_PickUpItem(self, hItem)
	end
end

local originalAction_DropItem = CDOTA_Bot_Script.Action_DropItem
if originalAction_DropItem then
	function CDOTA_Bot_Script:Action_DropItem(hItem, vLocation)
		if self == nil or self:IsNull() or not self:IsAlive() or IsUnitCommandRestricted(self) or hItem == nil or hItem:IsNull() or vLocation == nil then
			return nil
		end
		return originalAction_DropItem(self, hItem, ClampLocToMap(vLocation))
	end
end

local originalAction_MoveToLocation = CDOTA_Bot_Script.Action_MoveToLocation
if originalAction_MoveToLocation then
	function CDOTA_Bot_Script:Action_MoveToLocation(vLocation)
		if self == nil or self:IsNull() or not self:IsAlive() or IsUnitCommandRestricted(self) or vLocation == nil then
			return nil
		end
		if IsBlockedHighGroundRampDrop(self, vLocation, 0, nil) then
			return nil
		end
		return originalAction_MoveToLocation(self, ClampLocToMap(vLocation))
	end
end

local originalAction_MoveDirectly = CDOTA_Bot_Script.Action_MoveDirectly
if originalAction_MoveDirectly then
	function CDOTA_Bot_Script:Action_MoveDirectly(vLocation)
		if self == nil or self:IsNull() or not self:IsAlive() or IsUnitCommandRestricted(self) or vLocation == nil then
			return nil
		end
		if IsBlockedHighGroundRampDrop(self, vLocation, 0, nil) then
			return nil
		end
		return originalAction_MoveDirectly(self, ClampLocToMap(vLocation))
	end
end

local originalAction_PickUpRune = CDOTA_Bot_Script.Action_PickUpRune
if originalAction_PickUpRune then
	function CDOTA_Bot_Script:Action_PickUpRune(nRune)
		if self == nil or self:IsNull() or not self:IsAlive() or IsUnitCommandRestricted(self)
		or type(nRune) ~= 'number' or nRune < 0 then
			return nil
		end
		return originalAction_PickUpRune(self, nRune)
	end
end

local originalAction_AttackUnit = CDOTA_Bot_Script.Action_AttackUnit
if originalAction_AttackUnit then
	function CDOTA_Bot_Script:Action_AttackUnit(hUnit, bOnce)
		if self == nil or self:IsNull() or not self:IsAlive() or IsUnitCommandRestricted(self) or hUnit == nil or hUnit:IsNull() or not hUnit:IsAlive() then
			return nil
		end
		local isAggroPull = (self._hgCreepAggroPullTick ~= nil and GameTime ~= nil and self._hgCreepAggroPullTick == GameTime())
		if not isAggroPull and hUnit.GetLocation ~= nil then
			local atkR = (self.GetAttackRange ~= nil and self:GetAttackRange()) or 150
			if IsBlockedHighGroundRampDrop(self, hUnit:GetLocation(), atkR, nil) then
				return nil
			end
		end
		return originalAction_AttackUnit(self, hUnit, bOnce)
	end
end

local originalAction_AttackMove = CDOTA_Bot_Script.Action_AttackMove
if originalAction_AttackMove then
	function CDOTA_Bot_Script:Action_AttackMove(vLocation)
		if self == nil or self:IsNull() or not self:IsAlive() or IsUnitCommandRestricted(self) or vLocation == nil then
			return nil
		end
		if IsBlockedHighGroundRampDrop(self, vLocation, 0, nil) then
			return nil
		end
		return originalAction_AttackMove(self, ClampLocToMap(vLocation))
	end
end

-- local originalAction_AttackUnit = CDOTA_Bot_Script.Action_AttackUnit
-- function CDOTA_Bot_Script:Action_AttackUnit(hUnit, bOnce)
--     if hUnit:GetUnitName() == 'npc_dota_warlock_minor_imp' then
-- 		print("Action_AttackUnit has been called on entity npc_dota_warlock_minor_imp")
-- 		print("Stack Trace:", debug.traceback())
-- 		return nil
-- 	end
--     return originalAction_AttackUnit(self, hUnit, bOnce)
-- end

local originalGetTarget = CDOTA_Bot_Script.GetTarget
function CDOTA_Bot_Script:GetTarget()
    if not self or not self:IsBot() then
		-- print("GetTarget has been called on unit is not a bot")
		-- print("Stack Trace:", debug.traceback())
		return nil
	end
    return originalGetTarget(self)
end

local originalGetAttackRange = CDOTA_Bot_Script.GetAttackRange
function CDOTA_Bot_Script:GetAttackRange()
    if not self:CanBeSeen() then
		-- print("GetAttackRange has been called on unit can't be seen")
		-- print("Stack Trace:", debug.traceback())
		return 200
	end
    return originalGetAttackRange(self)
end

-- Override GetAssignedLane for allied heroes so `!pos X` swaps and Valve-buggy heroes (e.g. Marci, Muerta,
-- Primal Beast, Kez) ALWAYS return the exact lane synced with Role.RoleAssignment / Role.HeroPositions!
local originalGetAssignedLane = CDOTA_Bot_Script.GetAssignedLane
local cachedRoleModule = nil
local inAssignedLaneOverride = false
function CDOTA_Bot_Script:GetAssignedLane()
	if not inAssignedLaneOverride
	and self ~= nil and not self:IsNull()
	and self:IsHero() and not self:IsIllusion()
	and self:GetTeam() == GetTeam()
	and GetGameMode() ~= GAMEMODE_MO and GetGameMode() ~= GAMEMODE_1V1MID then
		inAssignedLaneOverride = true
		if cachedRoleModule == nil then
			local ok, mod = pcall(require, GetScriptDirectory() .. '/FunLib/aba_role')
			if ok and mod ~= nil then
				cachedRoleModule = mod
			end
		end
		local role = nil
		if cachedRoleModule ~= nil then
			local pid = self:GetPlayerID()
			if pid ~= nil then
				if cachedRoleModule._laneOverrides ~= nil and cachedRoleModule._laneOverrides[pid] ~= nil then
					local overrideLane = cachedRoleModule._laneOverrides[pid]
					inAssignedLaneOverride = false
					return overrideLane
				end
				if cachedRoleModule.HeroPositions ~= nil and cachedRoleModule.HeroPositions[pid] ~= nil then
					role = cachedRoleModule.HeroPositions[pid]
				elseif cachedRoleModule.RoleAssignment ~= nil then
					local myTeam = GetTeam()
					local teamName = (myTeam == TEAM_RADIANT) and 'TEAM_RADIANT' or 'TEAM_DIRE'
					local assign = cachedRoleModule.RoleAssignment[teamName]
					local teamPlayers = GetTeamPlayers(myTeam)
					if assign ~= nil and teamPlayers ~= nil then
						for idx = 1, #teamPlayers do
							if teamPlayers[idx] == pid then
								role = assign[idx]
								break
							end
						end
					end
				end
			end
		end
		inAssignedLaneOverride = false
		if role ~= nil then
			if role == 2 then return LANE_MID end
			if role == 1 or role == 5 then
				return (GetTeam() == TEAM_RADIANT) and LANE_BOT or LANE_TOP
			end
			if role == 3 or role == 4 then
				return (GetTeam() == TEAM_RADIANT) and LANE_TOP or LANE_BOT
			end
		end
	end
	return originalGetAssignedLane(self)
end

local originalActionImmediate_SwapItems = CDOTA_Bot_Script.ActionImmediate_SwapItems
local originalActionImmediate_PurchaseItem = CDOTA_Bot_Script.ActionImmediate_PurchaseItem
local SLOTLESS_PURCHASE_ITEMS = {
	item_tpscroll = true, item_aghanims_shard = true, item_ultimate_scepter_2 = true,
}
local STACKABLE_PURCHASE_ITEMS = {
	item_tango = true, item_clarity = true, item_flask = true, item_dust = true,
	item_smoke_of_deceit = true, item_ward_observer = true, item_ward_sentry = true,
}
local cachedItemRecipesTbl = nil
local function GetCustomRecipeComponents(name)
	if cachedItemRecipesTbl == nil then
		local ok, mod = pcall(require, GetScriptDirectory()..'/FunLib/aba_item')
		if ok and type(mod) == "table" then cachedItemRecipesTbl = mod else cachedItemRecipesTbl = false end
	end
	if cachedItemRecipesTbl and type(cachedItemRecipesTbl[name]) == "table" and #cachedItemRecipesTbl[name] >= 2 then
		return cachedItemRecipesTbl[name]
	end
	return nil
end
local function CompletesRecipeInRange(unit, targetName, buyName, s0, s1, depth)
	if targetName == nil or targetName == buyName or (depth or 0) > 3 then return false end
	local list = GetCustomRecipeComponents(targetName)
	if list == nil and GetItemComponents ~= nil then
		local comps = GetItemComponents(targetName)
		list = comps and comps[1] or nil
	end
	if list == nil or #list < 2 then return false end
	local req, matchedBuy = {}, false
	for i = 1, #list do
		local c = list[i]
		if not matchedBuy and c == buyName then matchedBuy = true
		else req[c] = (req[c] or 0) + 1 end
	end
	if matchedBuy then
		for s = s0, s1 do
			local it = unit:GetItemInSlot(s)
			if it ~= nil and not it:IsCombineLocked() then
				local nm = it:GetName()
				if req[nm] and req[nm] > 0 then req[nm] = req[nm] - 1 end
			end
		end
		local ok = true
		for _, rem in pairs(req) do if rem > 0 then ok = false; break end end
		if ok then return true end
	end
	for i = 1, #list do
		local c = list[i]
		if c ~= buyName and string.find(c, "^item_recipe_") == nil and unit:FindItemSlot(c) < 0 then
			if CompletesRecipeInRange(unit, c, buyName, s0, s1, (depth or 0) + 1) then return true end
		end
	end
	return false
end
local UPGRADED_BOOTS_GUARD = {
	item_phase_boots = true, item_power_treads = true, item_tranquil_boots = true, item_arcane_boots = true,
	item_guardian_greaves = true, item_travel_boots = true, item_travel_boots_2 = true,
	item_boots_of_bearing = true, item_berserkers_sabatons = true,
}
if originalActionImmediate_PurchaseItem then
	function CDOTA_Bot_Script:ActionImmediate_PurchaseItem(sItemName)
		if self ~= nil and not self:IsNull() and self:IsHero() and sItemName ~= nil
		and not SLOTLESS_PURCHASE_ITEMS[sItemName] then
			local occupied, canStack, hasRawBoots, hasUpgBoots = 0, false, false, false
			for s = 0, 14 do
				local it = self:GetItemInSlot(s)
				if it ~= nil then
					occupied = occupied + 1
					local nm = it:GetName()
					if nm == 'item_boots' then hasRawBoots = true elseif UPGRADED_BOOTS_GUARD[nm] then hasUpgBoots = true end
					if STACKABLE_PURCHASE_ITEMS[sItemName] then
						if nm == sItemName or ((sItemName == 'item_ward_observer' or sItemName == 'item_ward_sentry') and nm == 'item_ward_dispenser') then
							canStack = true
						end
					end
				end
			end
			if sItemName == 'item_boots' then
				local cour = self.theCourier
				if cour ~= nil and not cour:IsNull() then
					for s = 0, 8 do
						local it = cour:GetItemInSlot(s)
						if it ~= nil and not it:IsNull() then
							local nm = it:GetName()
							if nm == 'item_boots' then hasRawBoots = true elseif UPGRADED_BOOTS_GUARD[nm] then hasUpgBoots = true end
						end
					end
				end
				if hasRawBoots or (hasUpgBoots and self.currBuyingItemInPurchaseList ~= 'item_travel_boots') then return -99 end
			end
			if occupied >= 9 and not canStack then
				local s0, s1 = 0, 14
				if self:DistanceFromFountain() > 0 and self:DistanceFromSecretShop() == 0 then
					s0, s1 = 0, 8
				elseif self:DistanceFromFountain() > 0 and self:GetItemInSlot(14) ~= nil then
					s0, s1 = 9, 14
				end
				if not CompletesRecipeInRange(self, self.currBuyingItemInPurchaseList, sItemName, s0, s1, 0) then
					-- IMPORTANT: PURCHASE_ITEM_SUCCESS is -1 in Dota 2 Lua API! Never return -1 on rejection!
					return -99
				end
			end
		end
		return originalActionImmediate_PurchaseItem(self, sItemName)
	end
end
local itemSwapGapTime = 6 + 5 -- 6s item cd after swap, 5s delta time for item usage reaction.
function CDOTA_Bot_Script:ActionImmediate_SwapItems(intnSlot1, intnSlot2)
	if self == nil or self:IsNull() or not self:IsAlive() then
		return false
	end
	if self.itemSwapTime == nil then
		self.itemSwapTime = -999
	end
	local inShop = IsUnitInShop(self)
	local gap = inShop and 0.25 or itemSwapGapTime
	if (inShop or #self:GetNearbyHeroes(1000, true, BOT_MODE_NONE) == 0) and (DotaTime() - self.itemSwapTime > gap) then
		local movedInItem = nil
		if intnSlot1 >= 6 and intnSlot1 <= 8 and intnSlot2 >= 0 and intnSlot2 <= 5 then
			movedInItem = self:GetItemInSlot(intnSlot1)
		elseif intnSlot2 >= 6 and intnSlot2 <= 8 and intnSlot1 >= 0 and intnSlot1 <= 5 then
			movedInItem = self:GetItemInSlot(intnSlot2)
		end
		self.itemSwapTime = DotaTime()
		originalActionImmediate_SwapItems(self, intnSlot1, intnSlot2)
		if movedInItem ~= nil and not movedInItem:IsNull() then
			local mName = movedInItem:GetName()
			if not inShop then
				local readyAt = DotaTime() + 6.25
				self._bpItemReadyAt = self._bpItemReadyAt or {}
				self._bpNameReadyAt = self._bpNameReadyAt or {}
				self._bpItemReadyAt[movedInItem] = readyAt
				if mName ~= nil then
					self._bpNameReadyAt[mName] = readyAt
				end
			else
				if self._bpItemReadyAt then self._bpItemReadyAt[movedInItem] = nil end
				if self._bpNameReadyAt and mName then self._bpNameReadyAt[mName] = nil end
			end
		end
		return true
	end
	return false
end

local originalGetUnitToLocationDistance = CDOTA_Bot_Script.GetUnitToLocationDistance
-- Override the GetUnitToLocationDistance function with caching
function CDOTA_Bot_Script:GetUnitToLocationDistance(unit, location)
    if location == nil then
		print("GetUnitToLocationDistance error arg.")
		if debug and debug.traceback then print("Stack Trace:", debug.traceback()) end
		return 200
	end
    return originalGetUnitToLocationDistance(self, unit, location)
end

local original_GetHealth = CDOTA_Bot_Script.GetHealth
function CDOTA_Bot_Script:GetHealth()
    if self == nil or not self:CanBeSeen() then return 666 end
    local nCurHealth = original_GetHealth(self)
    if self:GetUnitName() == 'npc_dota_hero_medusa' and nCurHealth > 0 then
        local rate = self:GetLevel() < 12 and 0.5 or 0.95
        return nCurHealth + self:GetMana() * 2.6 * rate
    end
    return nCurHealth
end
local originalGetMaxHealth = CDOTA_Bot_Script.GetMaxHealth
function CDOTA_Bot_Script:GetMaxHealth()
    if self ~= nil and self:GetUnitName() == 'npc_dota_hero_medusa' then
        local rate = self:GetLevel() < 12 and 0.5 or 0.95
        return originalGetMaxHealth(self) + self:GetMaxMana() * 2.6 * rate
    end
    return originalGetMaxHealth(self)
end
function CDOTA_Bot_Script:OriginalGetHealth()
    return original_GetHealth(self)
end
function CDOTA_Bot_Script:OriginalGetMaxHealth()
    return originalGetMaxHealth(self)
end

local originalGetMana = CDOTA_Bot_Script.GetMana
function CDOTA_Bot_Script:GetMana()
    if self ~= nil and (self:GetUnitName() == 'npc_dota_hero_huskar')
    then
        return 0
    end
    return originalGetMana(self)
end
local originalGetMaxMana = CDOTA_Bot_Script.GetMaxMana
function CDOTA_Bot_Script:GetMaxMana()
    if self ~= nil and (self:GetUnitName() == 'npc_dota_hero_huskar')
    then
        return 0
    end
    return originalGetMaxMana(self)
end

local X = {
	orig_GetTeamPlayers = orig_GetTeamPlayers,
	GetTeamPlayers = GetTeamPlayers
}

return X