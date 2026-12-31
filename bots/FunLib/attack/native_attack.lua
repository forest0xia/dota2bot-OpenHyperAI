-- FunLib/attack/native_attack.lua: 100%-Lua CDOTA_BotMode_Attack for all 128 heroes.
local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')

local M, TEAM_FOCUS, CALLER_TARGET = {}, {}, {}
local HIGH_PRIORITY_BONUS = {
	npc_dota_hero_sniper = 0.22, npc_dota_hero_drow_ranger = 0.18, npc_dota_hero_crystal_maiden = 0.16,
	npc_dota_hero_nevermore = 0.16, npc_dota_hero_skywrath_mage = 0.15, npc_dota_hero_oracle = 0.16,
	npc_dota_hero_dazzle = 0.16, npc_dota_hero_zuus = 0.15, npc_dota_hero_warlock = 0.14,
	npc_dota_hero_lion = 0.14, npc_dota_hero_jakiro = 0.12, npc_dota_hero_bane = 0.14,
	npc_dota_hero_medusa = 0.10, npc_dota_hero_witch_doctor = 0.15, npc_dota_hero_lina = 0.16,
}
local LOW_PRIORITY_TANKS = {
	npc_dota_hero_bristleback = true, npc_dota_hero_tidehunter = true, npc_dota_hero_centaur = true,
	npc_dota_hero_axe = true, npc_dota_hero_primal_beast = true, npc_dota_hero_abyssal_underlord = true,
}
local TOWER_HIGH_TIER_SLOTS = { TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3, TOWER_BASE_1, TOWER_BASE_2 }
local LANE_TOWER_SLOTS = { [LANE_TOP] = { TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3 }, [LANE_MID] = { TOWER_MID_1, TOWER_MID_2, TOWER_MID_3 }, [LANE_BOT] = { TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3 } }
local BLINK_ITEMS = { 'item_blink', 'item_overwhelming_blink', 'item_swift_blink', 'item_arcane_blink', 'item_harpoon', 'item_force_staff', 'item_hurricane_pike' }
local SILENCE_ITEMS, INVIS_ITEMS, SILVER_EDGE_ITEM = { 'item_orchid', 'item_bloodthorn' }, { 'item_invis_sword', 'item_silver_edge', 'item_glimmer_cape' }, { 'item_silver_edge' }
local STUN_ITEMS = { { 'item_sheepstick', 3.5 }, { 'item_abyssal_blade', 2.0 }, { 'item_cyclone', 2.5 }, { 'item_wind_waker', 2.5 }, { 'item_gungir', 2.0 }, { 'item_rod_of_atos', 2.0 }, { 'item_basher', 1.2, true } }
local SLOW_ITEMS = { { 'item_diffusal_blade', 4.0 }, { 'item_disperser', 4.0 }, { 'item_shivas_guard', 4.0 }, { 'item_skadi', 3.0, true }, { 'item_witch_blade', 3.0, true }, { 'item_devastator', 3.0, true }, { 'item_orb_of_corrosion', 3.0, true }, { 'item_rod_of_atos', 2.0 } }
local BREAK_ABILITIES = { 'viper_viper_strike', 'hoodwink_sharpshooter', 'phantom_assassin_fan_of_knives', 'doom_bringer_doom', 'shadow_demon_demonic_purge', 'nyx_assassin_vendetta' }
local function ClampNum(v, lo, hi) return (v < lo) and lo or ((v > hi) and hi or v) end
local function Remap(val, a, b, c, d)
	if a == b then return (val >= b) and d or c end
	local t = (val - a) / (b - a)
	return (t <= 0.0) and c or ((t >= 1.0) and d or (c + (d - c) * t))
end
local function SafeGetLoc(u) return (u ~= nil and not u:IsNull() and (u:IsBuilding() or u:CanBeSeen())) and u:GetLocation() or nil end
local function SafeDist(u1, u2) return (SafeGetLoc(u1) ~= nil and SafeGetLoc(u2) ~= nil) and GetUnitToUnitDistance(u1, u2) or 99999 end
local function SafeDistLoc(u, loc) return (loc ~= nil and SafeGetLoc(u) ~= nil) and GetUnitToLocationDistance(u, loc) or 99999 end
local function SafeBotCall(u, fnName, defaultVal, hasArg, arg1)
	if u == nil or u:IsNull() or not u:IsBot() or u:GetTeam() ~= GetTeam() then return defaultVal end
	local fn = u[fnName]; if fn == nil then return defaultVal end
	local ok, res; if hasArg then ok, res = pcall(fn, u, arg1) else ok, res = pcall(fn, u) end
	return (ok and res ~= nil) and res or defaultVal
end
local function HasReadyItem(u, list)
	if u == nil or u:IsNull() or not u:CanBeSeen() or u:IsMuted() then return false end
	for i = 1, #list do local s = u:FindItemSlot(list[i]); if s >= 0 and s <= 5 then local it = u:GetItemInSlot(s); if it ~= nil and not it:IsNull() and it:IsFullyCastable() then return true end end end
	return false
end
local function SafeCCDur(u, fnName, itemPairs)
	if u == nil or u:IsNull() or not u:CanBeSeen() or not u:IsAlive() then return 0.0 end
	local r = SafeBotCall(u, fnName, 0.0, true, true); if type(r) == 'number' and r > 0.0 then return r end
	local best, muted = 0.0, u:IsMuted()
	for i = 1, #itemPairs do local nm, dur, pas = itemPairs[i][1], itemPairs[i][2], itemPairs[i][3]; if dur > best then local s = u:FindItemSlot(nm); if s >= 0 and s <= 5 then local it = u:GetItemInSlot(s); if it ~= nil and not it:IsNull() and (pas or (not muted and it:IsFullyCastable())) then best = dur end end end end
	return best
end
local function GetDamageTypeMask(target)
	local bMagicImm, bAtkImm = target:IsMagicImmune(), target:IsAttackImmune()
	return DAMAGE_TYPE_PURE + (bMagicImm and 0 or DAMAGE_TYPE_MAGICAL) + (bAtkImm and 0 or DAMAGE_TYPE_PHYSICAL), bMagicImm, bAtkImm
end

-- Guarded GetEstimatedDamageToTarget: safe for humans AND Valve-buggy heroes lacking Bot KV
local function SafeEstDamage(attacker, target, dur, mask, bMagicImm, bAtkImm)
	if attacker == nil or attacker:IsNull() or not attacker:CanBeSeen() or not attacker:IsAlive() then return 0.0 end
	if target == nil or target:IsNull() or not target:CanBeSeen() or not target:IsAlive() then return 0.0 end
	local rcFloor, fullPhys = 0.0, 0.0
	if not bAtkImm and not attacker:IsDisarmed() then
		local aps = 1.0 / math.max(0.25, (attacker.GetSecondsPerAttack and attacker:GetSecondsPerAttack()) or 1.4)
		local rawPhys = math.max(0, (attacker.GetAttackDamage and attacker:GetAttackDamage()) or 60) * aps * dur
		fullPhys = target:GetActualIncomingDamage(rawPhys, DAMAGE_TYPE_PHYSICAL)
		rcFloor = fullPhys * 0.60
	end
	-- Post-silence spell floor: temporary silences (e.g. Drow Gust 3-5s) should NOT zero out 10s team burst!
	local postSilFloor = rcFloor
	if not bMagicImm and attacker:IsSilenced() and dur >= 6.0 then
		local mana = (attacker.GetMana and attacker:GetMana()) or 0
		if mana >= 90 then
			local lvl = (attacker.GetLevel and attacker:GetLevel()) or 1
			local rawMag = (110 + lvl * 28) * math.min(1.0, mana / 260.0) * math.min(1.0, math.max(0.0, dur - 3.5) / 5.0)
			postSilFloor = rcFloor + target:GetActualIncomingDamage(rawMag, DAMAGE_TYPE_MAGICAL) * 0.70
		end
	end
	if attacker:IsBot() and attacker.GetEstimatedDamageToTarget ~= nil then
		local ok, est = pcall(attacker.GetEstimatedDamageToTarget, attacker, true, target, dur, mask)
		if ok and type(est) == 'number' and est > 1.0 then return math.max(est, postSilFloor) end
	end
	local fallback = fullPhys
	if not bMagicImm and not attacker:IsSilenced() then
		local mana = (attacker.GetMana and attacker:GetMana()) or 0
		if mana >= 90 then
			local lvl = (attacker.GetLevel and attacker:GetLevel()) or 1
			local rawMag = (110 + lvl * 28) * math.min(1.0, mana / 260.0) * math.min(1.0, dur / 5.0)
			fallback = fallback + target:GetActualIncomingDamage(rawMag, DAMAGE_TYPE_MAGICAL)
		end
	end
	return math.max(fallback, postSilFloor)
end

local function SafeHasBlink(u) return SafeBotCall(u, 'HasBlink', false, true, true) == true or HasReadyItem(u, BLINK_ITEMS) end
local function SafeHasSilence(u) return SafeBotCall(u, 'HasSilence', false, true, true) == true or HasReadyItem(u, SILENCE_ITEMS) end
local function SafeHasInvis(u) return (u ~= nil and not u:IsNull() and u:CanBeSeen()) and ((u.IsInvisible ~= nil and u:IsInvisible()) or SafeBotCall(u, 'HasInvisibility', false, true, true) == true or HasReadyItem(u, INVIS_ITEMS)) or false end
local function SafeActiveMode(u) return SafeBotCall(u, 'GetActiveMode', nil, false) end
local function SafeActiveDesire(u) return SafeBotCall(u, 'GetActiveModeDesire', 0.0, false) end
local function SafeTarget(u) return SafeBotCall(u, 'GetTarget', nil, false) end
local function HasBreakAvailable(bot)
	if bot:HasModifier('modifier_item_silver_edge_windwalk') or HasReadyItem(bot, SILVER_EDGE_ITEM) then return true end
	if not bot:IsSilenced() then
		for i = 1, #BREAK_ABILITIES do
			local ab = bot:GetAbilityByName(BREAK_ABILITIES[i])
			if ab ~= nil and not ab:IsNull() and ab:IsFullyCastable() then return true end
		end
	end
	return false
end
local function IsDefendTowerMode(m) return m == BOT_MODE_DEFEND_TOWER_TOP or m == BOT_MODE_DEFEND_TOWER_MID or m == BOT_MODE_DEFEND_TOWER_BOT end
local function IsPushTowerMode(m) return m == BOT_MODE_PUSH_TOWER_TOP or m == BOT_MODE_PUSH_TOWER_MID or m == BOT_MODE_PUSH_TOWER_BOT end
local function IsRallyMode(m) return m == BOT_MODE_ROAM or m == BOT_MODE_TEAM_ROAM or m == BOT_MODE_DEFEND_ALLY end
local function ShouldRegisterTeamFocus(ctx)
	return ctx.activeMode == BOT_MODE_ATTACK or IsRallyMode(ctx.activeMode)
		or (not ctx.bLaning and ctx.teamFightLoc ~= nil and #ctx.alliesWithin2000 >= 3)
end
local function GetFrontTower(team, lane)
	local slots = LANE_TOWER_SLOTS[lane]
	if slots == nil then return nil end
	for i = 1, #slots do local tw = GetTower(team, slots[i]); if tw ~= nil and J.IsValidBuilding(tw) then return tw end end
	return nil
end
local function ComputeAttackStandPos(botLoc, targetLoc, attackRange)
	local dx, dy = botLoc.x - targetLoc.x, botLoc.y - targetLoc.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist <= attackRange or dist < 1.0 then return botLoc end
	local s = attackRange / dist
	return Vector(targetLoc.x + dx * s, targetLoc.y + dy * s, targetLoc.z)
end

local function ClearTeamFocusByCaller(bot)
	if bot == nil or bot:IsNull() then return end
	local team, botPid = GetTeam(), bot:GetPlayerID()
	if botPid == nil or botPid < 0 then return end
	local prevMap = CALLER_TARGET[team]
	local prevTargetPid = prevMap and prevMap[botPid] or nil
	if prevTargetPid ~= nil then
		local tf = TEAM_FOCUS[team]
		if tf ~= nil and tf[prevTargetPid] ~= nil then tf[prevTargetPid][botPid] = nil end
		prevMap[botPid] = nil
	end
end
local function ClearTeamFocusOnTarget(team, targetPid)
	if targetPid ~= nil and targetPid >= 0 and TEAM_FOCUS[team] ~= nil then TEAM_FOCUS[team][targetPid] = nil end
end
local function RegisterTeamFocus(bot, target, now)
	if bot == nil or bot:IsNull() or target == nil or target:IsNull() then return end
	local team, botPid, tPid = GetTeam(), bot:GetPlayerID(), target:GetPlayerID()
	if botPid == nil or botPid < 0 or tPid == nil or tPid < 0 then return end
	local prevMap = CALLER_TARGET[team]; if prevMap == nil then prevMap = {}; CALLER_TARGET[team] = prevMap end
	local prevTargetPid, tf = prevMap[botPid], TEAM_FOCUS[team]
	if tf == nil then tf = {}; TEAM_FOCUS[team] = tf end
	if prevTargetPid ~= nil and prevTargetPid ~= tPid and tf[prevTargetPid] ~= nil then tf[prevTargetPid][botPid] = nil end
	local bucket = tf[tPid]; if bucket == nil then bucket = {}; tf[tPid] = bucket end
	bucket[botPid] = { expire = now + 4.5, unit = bot }; prevMap[botPid] = tPid
end
local function CountTeamFocusCallers(bot, target, ctx)
	local team, botPid, tPid = GetTeam(), bot:GetPlayerID(), target:GetPlayerID()
	local counted, count, tf = {}, 0, TEAM_FOCUS[team]
	if tf ~= nil and tPid ~= nil and tPid >= 0 and tf[tPid] ~= nil then
		local bucket = tf[tPid]
		for cPid, entry in pairs(bucket) do
			if entry.expire <= ctx.now or entry.unit == nil or entry.unit:IsNull() or not entry.unit:IsAlive()
			or target:IsInvulnerable() or SafeDist(entry.unit, target) > 1850 then bucket[cPid] = nil
			elseif cPid ~= botPid then counted[cPid] = true; count = count + 1 end
		end
	end
	for i = 1, #ctx.alliesWithin2000 do
		local a = ctx.alliesWithin2000[i]
		if a ~= bot then
			local aPid = a:GetPlayerID()
			if (aPid == nil or not counted[aPid]) and SafeDist(a, target) <= 2200
			and IsRallyMode(SafeActiveMode(a)) and SafeTarget(a) == target then
				if aPid ~= nil then counted[aPid] = true end; count = count + 1
			end
		end
	end
	return count
end
local function SetSelectedTarget(state, enemy, isFog, isBanishWait)
	if enemy ~= nil and not enemy:IsNull() then
		state.targetUnit, state.targetId = enemy, (enemy:GetPlayerID() or -1)
		local loc = SafeGetLoc(enemy); if loc ~= nil then state.lastKnownLoc = loc end
		state.fogChase, state.banishWait = (isFog == true), (isBanishWait == true)
	else
		state.targetUnit, state.targetId, state.lastKnownLoc = nil, -1, nil
		state.fogChase, state.banishWait = false, false
	end
end

local function IsUnderDangerousEnemyTower(bot, target, ctx)
	local tLoc = SafeGetLoc(target)
	if tLoc == nil then return false end
	-- Check where WE must stand to attack (ranged heroes shooting from outside tower range stay safe!)
	local attackPos = ComputeAttackStandPos(ctx.botLocation, tLoc, ctx.botRawRange)
	-- SSOT HG & Alive-T2 Depth Guard (Invariant I-3): NEVER cross Barracks Line or dive behind alive T2s into T3 pocket!
	if Strategy.IsPastEnemyBarracksLine(attackPos) then return true end
	local tHp = J.GetHP(target)
	if ctx.bLaning and ctx.botLevel < 6 and ctx.enemyAncient ~= nil and tHp >= 0.18 then
		local eaL = ctx.enemyAncient:GetLocation()
		for i = 1, #ctx.enemyTowersNear do
			local tw = ctx.enemyTowersNear[i]; if J.IsValidBuilding(tw) and J.GetDistance(attackPos, eaL) < J.GetDistance(tw:GetLocation(), eaL) - 140 then return true end
		end
	end
	if not ctx.bLaning and ctx.enemyAncient ~= nil and tHp >= 0.16 and (not ctx.inPushCamp or #ctx.enemyHeroes >= 2) and J.GetDistance(attackPos, ctx.enemyAncient:GetLocation()) < 4250 then
		local et, aliveT2 = GetOpposingTeam(), 0
		for _, sl in ipairs({ TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 }) do local tw2 = GetTower(et, sl); if tw2 ~= nil and not tw2:IsNull() and tw2:IsAlive() then aliveT2 = aliveT2 + 1 end end
		if aliveT2 >= 2 then return true end
	end
	local coveringTowers, coveringHighTier, coveringT2, firstTower = 0, false, false, nil
	for i = 1, #ctx.enemyTowersAll do
		local tw = ctx.enemyTowersAll[i]
		if J.IsValidBuilding(tw) and GetUnitToLocationDistance(tw, attackPos) <= 860 then
			coveringTowers = coveringTowers + 1
			if firstTower == nil then firstTower = tw end
			local n = tw:GetUnitName() or ''
			if string.find(n, 'tower3') or string.find(n, 'tower4') then coveringHighTier = true
			elseif string.find(n, 'tower2') then coveringT2 = true end
		end
	end
	if coveringTowers == 0 then return false end
	if ctx.botName == 'npc_dota_hero_dark_willow' and coveringTowers == 1 then
		if bot:HasModifier('modifier_dark_willow_shadow_realm_buff') and J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff') > 0.75 then return false end
		local sr, bd = bot:GetAbilityByName('dark_willow_shadow_realm'), bot:GetAbilityByName('dark_willow_bedlam')
		if not coveringHighTier and ctx.botHP > 0.55 and tHp < 0.75 and bot:GetMana() >= 200 and sr ~= nil and sr:IsFullyCastable() and bd ~= nil and bd:IsFullyCastable() then return false end
	end
	if coveringTowers >= 2 then return true end
	local outnumDiveOk = (not ctx.bLaning) and (#ctx.alliesWithin2000 > #ctx.enemyHeroes) and (ctx.botHP >= 0.45 or bot:WasRecentlyDamagedByHero(target, 2.5) or target:IsChanneling())
	if coveringHighTier then return not ((firstTower ~= nil and (Strategy.HasSafeTowerCreepCushion(bot, firstTower) or Strategy.CanTankTowerDamage(bot, firstTower))) or (outnumDiveOk and #ctx.alliesWithin2000 >= #ctx.enemyHeroes + 2) or (tHp < 0.14 and ctx.botHP > 0.65 and SafeDist(bot, target) <= ctx.botAttackRange)) end
	if coveringT2 and firstTower ~= nil and not Strategy.HasSafeTowerCreepCushion(bot, firstTower) and not Strategy.CanTankTowerDamage(bot, firstTower) then
		local t2Name = firstTower:GetUnitName() or ''
		local t1Slot = string.find(t2Name, 'top') and TOWER_TOP_1 or (string.find(t2Name, 'bot') and TOWER_BOT_1 or TOWER_MID_1)
		local t1StillAlive = J.IsValidBuilding(GetTower(GetOpposingTeam(), t1Slot))
		local aliveEnemies = J.GetNumOfAliveHeroes(true)
		local czT2 = Strategy.GetControlZoneState and Strategy.GetControlZoneState() or nil
		local missingEn = czT2 and (czT2.aliveMissing or 0) or 0
		local pushCounterHit = IsPushTowerMode(ctx.activeMode) and bot:WasRecentlyDamagedByHero(target, 2.5) and #ctx.enemyHeroes <= 2
		-- Block diving un-cushioned T2 when its T1 still stands with alive enemy reinforcements,
		-- OR diving healthy (>=28% HP) targets with >=2 alive enemies missing in fog (unless counter-hitting on push)!
		local t2FogOutnumbered = (not pushCounterHit) and (missingEn >= 2) and (aliveEnemies >= #ctx.alliesWithin2000 + 1) and (#ctx.alliesWithin2000 <= 3) and (tHp >= 0.28)
		if (t1StillAlive and tHp >= 0.22 and aliveEnemies > #ctx.alliesWithin2000) or t2FogOutnumbered
		or ((not outnumDiveOk or (#ctx.enemyHeroes >= 2 and tHp >= 0.25 and not pushCounterHit))
			and (tHp >= 0.22 or Strategy.IsTeamBehind() or #ctx.enemyHeroes >= #ctx.alliesWithin2000)) then return true end
	end
	if firstTower ~= nil and not Strategy.HasSafeTowerCreepCushion(bot, firstTower) and not Strategy.CanTankTowerDamage(bot, firstTower) then
		if (ctx.bLaning and ((ctx.botLevel < 6 and #ctx.alliesWithin2000 <= 2 and tHp >= 0.28)
			or (tHp >= 0.24 and (ctx.botHP < 0.58 or #ctx.enemyHeroes >= #ctx.alliesWithin2000))))
		or (not ctx.bLaning and tHp >= 0.24 and (#ctx.enemyHeroes >= #ctx.alliesWithin2000 or ctx.botHP < 0.62)) then return true end
	end
	return false
end

-- Faithful Attack_v15 + Attack_PickBestTarget Pass 3 (bBanishWait) + 7.42 unkillable/reflect guards
local function IsValidCombatEnemy(bot, enemy, ctx, skipDistGate, bBanishWait)
	if enemy == nil or enemy:IsNull() or not enemy:IsHero() or not enemy:IsAlive()
	or not enemy:CanBeSeen() or J.IsSuspiciousIllusion(enemy) or SafeGetLoc(enemy) == nil then return false end
	if string.find(enemy:GetUnitName() or '', 'plasma') then return false end
	if enemy:HasModifier('modifier_brewmaster_primal_split') or enemy:HasModifier('modifier_life_stealer_infest')
	or enemy:HasModifier('modifier_abaddon_borrowed_time') or enemy:HasModifier('modifier_skeleton_king_reincarnation_scepter_active') then return false end
	if ctx.enemyFountain ~= nil and SafeDistLoc(enemy, ctx.enemyFountain) <= 1350 then return false end

	if bBanishWait then
		return enemy:IsInvulnerable() and SafeDist(bot, enemy) <= 1100 and not IsUnderDangerousEnemyTower(bot, enemy, ctx)
	end
	if not J.IsValidHero(enemy) or enemy:IsInvulnerable() or not J.CanBeAttacked(enemy) then return false end
	if enemy:IsAttackImmune() and enemy:IsMagicImmune() then return false end
	if enemy:HasModifier('modifier_necrolyte_reapers_scythe') or enemy:HasModifier('modifier_troll_warlord_battle_trance')
	or enemy:HasModifier('modifier_item_aeon_disk_buff') then return false end

	local eHp = J.GetHP(enemy)
	if enemy:HasModifier('modifier_winter_wyvern_cold_embrace') and (eHp > 0.16 or bot:IsSilenced()) then return false end
	if enemy:HasModifier('modifier_ursa_enrage') and eHp > 0.12 and not ctx.hasBreak then return false end
	if enemy:HasModifier('modifier_item_blade_mail_reflect') and not (eHp < 0.15 and ctx.botHP > 0.55) then return false end
	if IsUnderDangerousEnemyTower(bot, enemy, ctx) then return false end
	if skipDistGate then return true end

	-- Valve Attack_v15 distance & team-awareness gate (1450u <Lv6 laning leash; 1700u if ally already attacking)
	local dist = SafeDist(bot, enemy)
	if dist > 2000 then return false end
	local allyAttacking = false
	for i = 1, #ctx.alliesWithin2000 do
		local a = ctx.alliesWithin2000[i]
		if a ~= bot and (SafeTarget(a) == enemy or a:GetAttackTarget() == enemy) then allyAttacking = true; break end
	end
	if ctx.bLaning and ctx.botLevel < 6 and eHp > 0.30 and dist > (allyAttacking and 1700 or 1450) then return false end
	if dist <= (ctx.bLaning and 1500 or 2000) or allyAttacking then return true end
	if ctx.teamFightLoc ~= nil and SafeDistLoc(enemy, ctx.teamFightLoc) <= 1600 then return true end
	return false
end

-- Valve C++ Attack_v16_Exact Multi-Ally TTK & Tactical Scoring
-- Bot_OffensivePower_Exact @ 0x182bb7d50: survivability/tankiness in [0.0, 1.0]
local function ComputeBotTankiness(bot)
	local armor = (bot.GetArmor and bot:GetArmor()) or 3.0
	local physRed = (0.06 * armor) / (1.0 + 0.06 * math.abs(armor))
	local sum = Remap(physRed, 0.3, 1.0, 0.0, 3.0) + Remap((bot.GetLevel and bot:GetLevel()) or 1, 0.0, 30.0, 0.0, 1.5)
		+ Remap(math.max(0.0, armor), 0.0, 40.0, 0.0, 1.5) + Remap(bot:GetHealth() or 600, 1500.0, 4000.0, 0.0, 3.0)
	return Remap(sum, 0.0, 3.5, 0.0, 1.0)
end

-- Attack_LaneDanger_Exact @ 0x182babce0 + Bot_DangerWeight_b45b0 @ 0x182bb45b0
local function ComputeLocationDanger(bot, target, attackPos, ctx)
	local hpAbs, tk = ctx.botHP_abs, ctx.tankiness
	local towerW = Remap(tk, 0.2, 1.0, 10.0, 0.0) + Remap(hpAbs, 0.0, 2000.0, 30.0, 5.0)
	local creepW = Remap(tk, 0.0, 0.75, 3.0, 0.0) + Remap(hpAbs, 0.0, 300.0, 5.0, 0.0)
	local heroW = (Remap(tk, 0.0, 1.0, 4.0, 0.0) + Remap(hpAbs, 0.0, 1000.0, 10.0, 4.0)) * ((ctx.activeMode == BOT_MODE_ATTACK) and 0.33 or 1.0)
	local cellDanger, pathDanger = 0.0, 0.0
	local midPos = Vector((ctx.botLocation.x + attackPos.x) * 0.5, (ctx.botLocation.y + attackPos.y) * 0.5, ctx.botLocation.z)

	if ctx.enemyFountain ~= nil then
		if J.GetDistance(attackPos, ctx.enemyFountain) <= 1350 then cellDanger = cellDanger + towerW * 100.0 end
		if J.GetDistance(midPos, ctx.enemyFountain) <= 1350 then pathDanger = pathDanger + 100.0 end
	end
	for i = 1, #ctx.enemyTowersAll do
		local tw = ctx.enemyTowersAll[i]
		if J.IsValidBuilding(tw) then
			if GetUnitToLocationDistance(tw, attackPos) <= 850 then
				local tanked = Strategy.HasSafeTowerCreepCushion(bot, tw) or Strategy.CanTankTowerDamage(bot, tw)
				cellDanger = cellDanger + towerW * (tanked and 1.0 or 3.0)
			end
			if GetUnitToLocationDistance(tw, midPos) <= 820 and not Strategy.HasSafeTowerCreepCushion(bot, tw) then
				pathDanger = pathDanger + towerW * 2.0
			end
		end
	end
	for i = 1, #ctx.enemyLaneCreeps do
		local c = ctx.enemyLaneCreeps[i]
		if J.IsValid(c) then
			if GetUnitToLocationDistance(c, attackPos) <= 550 then cellDanger = cellDanger + creepW end
			if ctx.bLaning and GetUnitToLocationDistance(c, midPos) <= 420 then pathDanger = pathDanger + creepW * 0.8 end
		end
	end
	for i = 1, #ctx.enemyHeroes do
		if ctx.enemyHeroes[i] ~= target and SafeDistLoc(ctx.enemyHeroes[i], attackPos) <= 900 then cellDanger = cellDanger + heroW end
	end
	return cellDanger, Remap(pathDanger, 0.0, 100.0, 0.0, -1.0)
end

-- Incoming enemy damage/stun/slow onto bot (aggroed creeps @1.0x, unaggroed laning creeps @0.55x)
local function EvaluateIncomingThreats(bot, target, attackPos, ctx)
	local dmg10s, eStun, eSlow = 0.0, 0.0, 0.0
	local unaggroCreepW = ctx.bLaning and 0.55 or 0.40
	for i = 1, #ctx.enemyLaneCreeps do
		local c = ctx.enemyLaneCreeps[i]
		if J.IsValid(c) then
			local cW = (c:GetAttackTarget() == bot) and 1.0
				or ((GetUnitToLocationDistance(c, attackPos) <= 550 or SafeDist(c, bot) <= 550) and unaggroCreepW or 0.0)
			if cW > 0.0 then
				local aps = 1.0 / math.max(0.25, (c.GetSecondsPerAttack and c:GetSecondsPerAttack()) or 1.0)
				dmg10s = dmg10s + bot:GetActualIncomingDamage((c:GetAttackDamage() or 22) * aps * 10.0, DAMAGE_TYPE_PHYSICAL) * cW
			end
		end
	end
	local allyN = #ctx.alliesWithin2000
	for i = 1, #ctx.enemyHeroes do
		local e = ctx.enemyHeroes[i]
		local dBot = SafeDist(e, bot)
		if dBot <= 1200 or SafeDist(e, target) <= 1000 then
			local eRange = (e.GetAttackRange and e:GetAttackRange()) or 300
			local targetingMe = (e:GetAttackTarget() == bot) or bot:WasRecentlyDamagedByHero(e, 2.0) or J.IsChasingTarget(e, bot)
			local focusW = targetingMe and 1.0 or ((allyN >= 3) and 0.28 or ((allyN == 2) and 0.45 or 0.85))
			local w = Remap(dBot, eRange + 300.0, eRange + 600.0, 1.0, 0.5) * focusW
			dmg10s = dmg10s + SafeEstDamage(e, bot, 10.0, DAMAGE_TYPE_ALL, false, false) * w
			eStun = eStun + SafeCCDur(e, 'GetStunDuration', STUN_ITEMS) * w
			eSlow = eSlow + SafeCCDur(e, 'GetSlowDuration', SLOW_ITEMS) * w
		end
	end
	for i = 1, #ctx.enemyTowersNear do
		local tw = ctx.enemyTowersNear[i]
		if J.IsValidBuilding(tw) and tw:GetAttackTarget() == bot then
			dmg10s = dmg10s + bot:GetActualIncomingDamage((tw:GetAttackDamage() or 110) * (tw:GetAttackSpeed() or 1.0) * 10.0, DAMAGE_TYPE_PHYSICAL)
		end
	end
	return dmg10s, eStun, eSlow
end

-- Our team's 10s damage/CC onto target within 2000u (Attack_v16 L524-936)
local function EvaluateTeamOffense(bot, target, dmgMask, bMagicImm, bAtkImm, ctx)
	local dmg10s, tStun, tSlow = 0.0, 0.0, 0.0
	local focusing, committed, allyCount, engaged = 0, 0, 0, 0
	local inTF = (ctx.teamFightLoc ~= nil and SafeDistLoc(target, ctx.teamFightLoc) <= 1600)

	for i = 1, #ctx.alliesWithin2000 do
		local ally = ctx.alliesWithin2000[i]
		allyCount = allyCount + 1
		local isSelf, aMode = (ally == bot), SafeActiveMode(ally)
		local aFocus = (not isSelf) and ((aMode == BOT_MODE_ATTACK and SafeTarget(ally) == target) or ally:GetAttackTarget() == target)
		if aFocus then focusing, engaged = focusing + 1, engaged + 1
		elseif (not isSelf) and (target:GetAttackTarget() == ally or ally:WasRecentlyDamagedByHero(target, 2.5)) then engaged = engaged + 1 end

		local commitW
		if isSelf or aFocus or IsDefendTowerMode(aMode) then
			commitW = 1.0
			if (not isSelf) or (not ctx.bLaning) then committed = committed + 1 end
		elseif not ally:IsBot() then
			commitW = (J.GetHP(ally) >= 0.35) and 0.75 or 0.25
		else
			local aDes = SafeActiveDesire(ally)
			if aDes < 0.75 or IsPushTowerMode(aMode) then commitW = 0.8
			elseif aMode == BOT_MODE_ATTACK or (aMode == BOT_MODE_FARM and aDes <= 0.82) then commitW = 0.75
			elseif aDes < 0.90 then commitW = 0.5
			else commitW = 0.0 end
		end

		if commitW > 0.0 then
			local aRange = (ally.GetAttackRange and ally:GetAttackRange()) or 300
			local maxD = (inTF or aFocus or SafeHasBlink(ally)) and 2000.0 or (aRange + 600.0)
			local w = commitW * Remap(SafeDist(ally, target), aRange + 300.0, maxD, 1.0, 0.3)
			dmg10s = dmg10s + SafeEstDamage(ally, target, 10.0, dmgMask, bMagicImm, bAtkImm) * w
			tStun = tStun + SafeCCDur(ally, 'GetStunDuration', STUN_ITEMS) * w
			tSlow = tSlow + SafeCCDur(ally, 'GetSlowDuration', SLOW_ITEMS) * w
		end
	end
	if inTF and engaged < 1 then engaged = math.min(3, math.max(1, allyCount - 1)) end
	return dmg10s, tStun, tSlow, focusing, committed, math.max(1, allyCount), engaged
end

-- Faithful Attack_v16_Exact target scoring (returns score in [0.0, ~3.0+])
local function ScoreTarget(bot, target, state, ctx)
	local targetLoc = SafeGetLoc(target)
	if targetLoc == nil then return 0.0 end

	local attackPos = ComputeAttackStandPos(ctx.botLocation, targetLoc, ctx.botRawRange)
	if not ctx.bLaning then
		-- Committed live Roshan pit leash: never abandon the pit to chase an enemy >1500u away into enemy jungle!
		if Strategy.IsRoshanCommitted() and J.IsRoshanAlive() then
			local rLoc = J.GetCurrentRoshanLocation()
			if rLoc ~= nil and J.GetDistance(ctx.botLocation, rLoc) <= 2400 and J.GetDistance(targetLoc, rLoc) > 1500 then return 0.0 end
		end
		local af = Strategy.EvaluateAreaFight(targetLoc, 1500, bot)
		local ancExp = (ctx.allyAncient ~= nil and (J.GetHP(ctx.allyAncient) < 0.85 or GetTower(GetTeam(), TOWER_BASE_1) == nil or GetTower(GetTeam(), TOWER_BASE_2) == nil))
		local nearAnc = (ancExp and J.GetDistance(targetLoc, ctx.allyAncient:GetLocation()) <= 1650)
		local freeFinish = (J.GetHP(target) < 0.16 and SafeDist(bot, target) <= ctx.botRawRange + 100)
		local hgScanRad = (Strategy.IsTeamBehind() or (Strategy.DoesEnemyTeamHaveAegis and Strategy.DoesEnemyTeamHaveAegis())) and 2600 or 1800
		local nearRecentEn = #J.GetLastSeenEnemiesNearLoc(targetLoc, hgScanRad)
		if not nearAnc and not freeFinish and Strategy.IsDroppingOffOwnHighGround ~= nil
		and Strategy.IsDroppingOffOwnHighGround(bot, attackPos) and (af.enemyCount >= 2 or nearRecentEn >= 2) and af.allyCount < math.max(af.enemyCount, nearRecentEn) + 2 then return 0.0 end
		if ctx.enemyAncient ~= nil and ctx.allyAncient ~= nil and J.GetHP(target) >= 0.20 then
			local deepEnemyHalf = J.GetDistance(targetLoc, ctx.enemyAncient:GetLocation()) < J.GetDistance(targetLoc, ctx.allyAncient:GetLocation()) - 1400
			if deepEnemyHalf then
				-- Never solo/duo chase a healthy retreating enemy past a standing enemy tower deep into enemy half while >=3 enemies are alive!
				local diveBehindTw = false
				if af.allyCount <= 2 and J.GetNumOfAliveHeroes(true) >= 3 then
					local tEnAncD = J.GetDistance(targetLoc, ctx.enemyAncient:GetLocation())
					for ti = 1, #ctx.enemyTowersNear do
						local tw = ctx.enemyTowersNear[ti]
						if J.IsValidBuilding(tw) and GetUnitToLocationDistance(tw, targetLoc) <= 1800
						and tEnAncD < J.GetDistance(tw:GetLocation(), ctx.enemyAncient:GetLocation()) - 150 then
							diveBehindTw = true; break
						end
					end
				end
				if diveBehindTw and not freeFinish then return 0.0 end
				if not ctx.inPushCamp then
					local chaseTravel, chaseElapsed = state.chaseStartLoc and J.GetDistance(ctx.botLocation, state.chaseStartLoc) or 0, (ctx.activeMode == BOT_MODE_ATTACK) and (ctx.now - (state.chaseStartTime or ctx.now)) or 0
					if Strategy.IsTeamBehind() and (chaseTravel > 2600 or chaseElapsed > 7.5 or (af.allyCount <= 2 and af.enemyCount >= af.allyCount and not freeFinish)) then return 0.0 end
					if Strategy.GetTeamEconomySummary().totalLead < 4500 and J.GetHP(target) >= 0.24 and (chaseTravel > 2800 or chaseElapsed > 8.0 or (af.enemyCount >= af.allyCount + 1 and af.ratio < 0.85)) then return 0.0 end
				end
			end
		end
		if ctx.behindCarryBase and af.allyCount <= 1 then
			local freeKill = (J.GetHP(target) < 0.25 and ctx.botHP > 0.32 and af.enemyCount <= af.allyCount)
			if not freeKill and (af.suicide or af.ratio < 1.05) then return 0.0 end
		elseif not nearAnc and not freeFinish then
			local onOwnHG = (ctx.allyAncient ~= nil and J.GetDistance(ctx.botLocation, ctx.allyAncient:GetLocation()) <= 3000)
			if onOwnHG and not ancExp then
				local ancL = ctx.allyAncient:GetLocation()
				local hgBaseAf, hgHit = Strategy.EvaluateAreaFight(ancL, 2600, bot), false
				for _, al in ipairs(ctx.alliesWithin2000) do
					if J.GetDistance(al:GetLocation(), ancL) <= 2600 and al:WasRecentlyDamagedByAnyHero(3.0) then hgHit = true; break end
				end
				local tpIn = (hgHit and Strategy.CountTPReadyAlliesOutside) and Strategy.CountTPReadyAlliesOutside(ancL, 2600) or 0
				local hgReady = hgBaseAf.allyCount + tpIn
				if hgBaseAf.enemyCount >= 4 and SafeDist(bot, target) > 420
				and (hgReady <= 2 or (hgReady <= 3 and hgReady <= hgBaseAf.enemyCount - 2 and hgBaseAf.suicide)) then return 0.0 end
			end
			if not onOwnHG and Strategy.IsLocationNearUndefendableTower ~= nil and Strategy.IsLocationNearUndefendableTower(targetLoc, 2100) and (af.enemyCount >= 3 or (Strategy.DoesEnemyTeamHaveAegis and Strategy.DoesEnemyTeamHaveAegis())) then return 0.0 end
			local hopelessTrap = (af.allyCount <= 2 and af.enemyCount >= af.allyCount + 2 and (af.suicide or af.ratio < 0.80))
				or (not onOwnHG and af.suicide and af.enemyCount > af.allyCount and ((af.allyCount <= 3 and af.ratio < 0.72) or af.ratio < 0.58))
			local lowHpSquishySuicide = (not onOwnHG and not bot:IsMagicImmune() and not bot:HasModifier('modifier_aegis_reincarnation')
				and ((ctx.botHP < 0.34 and af.enemyCount >= af.allyCount and (af.suicide or af.ratio < 0.85))
					or (ctx.botHP < 0.44 and af.enemyCount > af.allyCount and af.ratio < 0.90)))
			local corneredLastStand = (ctx.botHP < 0.20 and SafeDist(bot, target) <= ctx.botRawRange + 40)
			if (hopelessTrap and not corneredLastStand) or lowHpSquishySuicide then return 0.0 end
			if SafeDist(bot, target) > ctx.botRawRange + 360 and ((af.enemyCount >= 3 and af.allyCount <= 2 and af.ratio < 0.78) or (af.enemyCount >= 5 and af.allyCount <= 3 and af.ratio < 0.54)) then return 0.0 end
		end
	end

	local dmgMask, bMagicImm, bAtkImm = GetDamageTypeMask(target)
	local cappedHP = math.min(math.max(1.0, target:GetHealth() or 100), 1500.0)
	local enemyDmg10s, enemyStun, enemySlow = EvaluateIncomingThreats(bot, target, attackPos, ctx)
	local teamDmg10s, teamStun, teamSlow, focusing, committed, allyCount, engaged =
		EvaluateTeamOffense(bot, target, dmgMask, bMagicImm, bAtkImm, ctx)

	local enemyDps = math.max(1.0, enemyDmg10s / 10.0)
	local effBotHP = (allyCount >= 3) and math.max(ctx.botHP_abs, 1100.0 * math.min(1.0, ctx.botHP / 0.55)) or ctx.botHP_abs
	local survivalSolo = (effBotHP / enemyDps) * Remap(allyCount, 1.0, 4.0, 1.0, 2.0)
	local survivalSplit = (effBotHP / enemyDps) * allyCount
	local targetTTK = cappedHP / math.max(1.0, teamDmg10s / 10.0)

	local killScore = Remap(survivalSolo / targetTTK, 0.5, 1.5, 0.0, 1.7)
	if killScore <= 0.001 then return 0.0 end

	local mult = 1.0 + Remap(survivalSplit / targetTTK, 0.75, 2.0, 0.0, 0.5)
	local dist = SafeDist(bot, target)
	local targetRetreating = (SafeActiveMode(target) == BOT_MODE_RETREAT)
		or (dist > ctx.botRawRange + 60 and target.IsFacingLocation ~= nil and not target:IsFacingLocation(ctx.botLocation, 100))

	if targetRetreating and ctx.myStun <= 0.0 and ctx.mySlow <= 0.0 and not ctx.myHasBlink then
		local tMs = (target:IsStunned() or target:IsRooted()) and 0.0 or (target:GetCurrentMovementSpeed() or 300)
		local bMs = (bot:IsStunned() or bot:IsRooted()) and 0.0 or ctx.botMS
		local msDiff = tMs - bMs
		local msTerm = (msDiff <= 0.0) and (msDiff * 4.0) or math.min(350.0, msDiff * 2.0)
		mult = mult + Remap(msTerm + dist - (ctx.botRawRange + 100.0), -100.0, 600.0, 0.2, -0.6)
	end
	if ctx.activeMode == BOT_MODE_ATTACK and ctx.currentTarget == target and targetRetreating then
		local pid = target:GetPlayerID()
		local lastHitAt = (pid ~= nil and pid >= 0 and state.lastHitTime[pid]) or state.chaseStartTime or ctx.now
		mult = mult + Remap(math.max(0.0, ctx.now - lastHitAt), 2.0, 8.0, 0.0, -1.5)
	end
	if ctx.bLaning then mult = mult + Remap(targetTTK, 3.0, 6.0, 0.0, -0.4) end

	local cellDanger, pathPenalty = ComputeLocationDanger(bot, target, attackPos, ctx)
	mult = mult + pathPenalty + Remap(cellDanger / allyCount, 15.0, 80.0, 0.0, -1.0) + Remap(survivalSplit, 0.0, 4.0, -0.6, 0.0)

	local targetStunned = target:IsStunned() or target:IsHexed()
	if not bMagicImm then
		mult = mult + Remap(teamStun, 0.0, 5.0, 0.0, 0.3) + Remap(teamSlow, 0.0, 5.0, 0.0, 0.15)
		if targetStunned then mult = mult + 0.4 end
		if target:IsRooted() or target:IsNightmared() or target:IsSilenced() then mult = mult + 0.2 end
	end
	if target:IsChanneling() then
		mult = mult + ((ctx.myStun > 0.0 or ctx.myHasSilence) and 0.85 or 0.45)
	end

	mult = mult + Remap(enemyStun / allyCount, 0.0, 5.0, 0.0, -0.3)
		+ Remap(enemySlow / allyCount, 0.0, 5.0, 0.0, -0.15) + Remap(focusing, 0.0, 2.0, 0.0, 0.4)
	if not ctx.myHasInvis and not ctx.myHasBlink then
		mult = mult + Remap(dist, ctx.botRawRange + 300.0, ctx.botRawRange + 600.0, 0.0, -0.4)
	end
	if ctx.currentTarget == target then
		if ctx.activeMode == BOT_MODE_ATTACK then mult = mult + 0.1
		elseif IsRallyMode(ctx.activeMode) then mult = mult + 0.6 end
	end

	local eName, tHp, durPen, durRally = target:GetUnitName() or '', J.GetHP(target), 0.0, 1.0
	if ctx.bLaning then if J.IsCore(target) then mult = mult + 0.05 end
	else
		mult = mult + (HIGH_PRIORITY_BONUS[eName] or (J.IsCore(target) and 0.05 or 0.0))
		if Strategy.GetTargetDurabilityPenalty ~= nil then durPen, durRally = Strategy.GetTargetDurabilityPenalty(bot, target, ctx.enemyHeroes, ctx.hasBreak) end
		if durPen > 0 then mult = mult - durPen elseif #ctx.enemyHeroes >= 2 and LOW_PRIORITY_TANKS[eName] then mult = mult - 0.45 end
		if #ctx.enemyHeroes >= 2 and target:HasModifier('modifier_item_blade_mail_reflect') then mult = mult - 0.85 end
	end
	if IsPushTowerMode(ctx.activeMode) and ctx.frontEnemyTower ~= nil and SafeDist(bot, ctx.frontEnemyTower) < 1000 and not target:IsChanneling() and not bot:WasRecentlyDamagedByHero(target, 2.5) and dist > ctx.botRawRange + 120 then mult = mult - 0.2 end
	if ctx.bLaning and ctx.isHardLane and allyCount <= #ctx.enemyHeroes then mult = mult - 0.2 end
	if committed >= 1 then mult = mult + 0.4 end
	if IsDefendTowerMode(ctx.activeMode) and ctx.frontAllyTower ~= nil and SafeDist(bot, ctx.frontAllyTower) < 1200 then mult = mult + 0.3 end
	if ctx.bLaning and not ctx.myHasInvis then mult = mult - 0.2 end
	local hasOtherValid, hasCloserSwitch = false, false
	if not ctx.bLaning and #ctx.enemyHeroes >= 2 then
		for i = 1, #ctx.enemyHeroes do
			local o = ctx.enemyHeroes[i]
			if o ~= target and not o:IsInvulnerable() and not o:HasModifier('modifier_item_blade_mail_reflect') then
				hasOtherValid = true
				if SafeDist(bot, o) <= ctx.botRawRange + 200 and (not LOW_PRIORITY_TANKS[o:GetUnitName() or ''] or J.GetHP(o) < 0.45) then
					hasCloserSwitch = true; break
				end
			end
		end
	end
	local bSwitchFar = hasCloserSwitch and not ctx.myHasBlink and dist > ctx.botRawRange + 420
	if bSwitchFar then mult = mult - 0.55 end
	if hasOtherValid and bMagicImm and tHp > 0.22 then mult = mult - (ctx.bCore and 0.25 or 0.85) end
	if hasOtherValid and bAtkImm and ctx.bCore then mult = mult - 0.95 end
	local focusCallers = CountTeamFocusCallers(bot, target, ctx)
	if focusCallers >= 1 then
		local fBonus = ctx.bLaning and Remap(focusCallers, 1.0, 3.0, 1.0, 1.5) or Remap(focusCallers, 1.0, 3.0, 1.15, 1.65)
		if bSwitchFar or (hasOtherValid and bMagicImm and not ctx.bCore and tHp > 0.22) then fBonus = fBonus * 0.35 elseif durRally < 1.0 then fBonus = fBonus * durRally end
		mult = mult + fBonus
	elseif not ctx.bLaning and engaged >= 1 then mult = mult + Remap(engaged, 1.0, 3.0, 0.45, 0.95) * durRally end
	local allyAttacked = (not ctx.bLaning) and dist <= 1150 and target:GetAttackTarget() ~= nil and target:GetAttackTarget():IsHero() and target:GetAttackTarget():GetTeam() == GetTeam()
	if not allyAttacked and not ctx.bLaning and dist <= 1150 then
		for i = 1, #ctx.alliesWithin2000 do
			local al = ctx.alliesWithin2000[i]
			if al ~= bot and J.GetHP(al) < 0.72 and al:WasRecentlyDamagedByHero(target, 2.5) and SafeDist(al, target) <= 950 then allyAttacked = true; break end
		end
	end
	if ctx.botHP >= 0.30 and (#ctx.alliesWithin2000 >= #ctx.enemyHeroes or tHp < 0.45) and ((dist <= ctx.botRawRange + 400 and (target:GetAttackTarget() == bot or bot:WasRecentlyDamagedByHero(target, 2.5) or (IsPushTowerMode(ctx.activeMode) and target:IsChanneling()))) or allyAttacked) then
		mult = mult + (IsPushTowerMode(ctx.activeMode) and 0.85 or (allyAttacked and 0.70 or 0.45))
	end
	if targetStunned then mult = mult + 0.75 end

	-- Gentle low-HP taper below 35% HP during laning (no double aggroScale crush!)
	local aggroScale = ctx.bLaning and Remap(ctx.botHP, 0.15, 0.35, 0.70, 1.0) or 1.0
	return killScore * ClampNum(mult, 0.0, 3.0) * aggroScale
end

-- Context Builder & Secondary Desire Helpers
local function BuildFrameContext(bot, state)
	local rawRange = (bot.GetAttackRange and bot:GetAttackRange()) or 150
	local boundRad = (bot.GetBoundingRadius and bot:GetBoundingRadius()) or 24
	local activeMode = SafeActiveMode(bot) or BOT_MODE_NONE
	local assignedLane = (bot.GetAssignedLane and bot:GetAssignedLane()) or LANE_MID
	local bLaning, myTeam, enemyTeam = J.IsInLaningPhase(), GetTeam(), GetOpposingTeam()
	local alliesWithin2000, allAllies = {}, GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}
	for i = 1, #allAllies do
		local a = allAllies[i]
		if J.IsValidHero(a) and not J.IsSuspiciousIllusion(a) and not a:HasModifier('modifier_teleporting')
		and (a == bot or SafeDist(bot, a) <= 2000) then alliesWithin2000[#alliesWithin2000 + 1] = a end
	end
	if #alliesWithin2000 == 0 then alliesWithin2000[1] = bot end
	local enemyHeroes, allEnemies = {}, GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
	for i = 1, #allEnemies do
		local e = allEnemies[i]
		if J.IsValidHero(e) and e:CanBeSeen() and not J.IsSuspiciousIllusion(e) and SafeDist(bot, e) <= 2200 then enemyHeroes[#enemyHeroes + 1] = e end
	end
	local enemyTowersNear, enemyTowersAll, seenTw = bot:GetNearbyTowers(1600, true) or {}, {}, {}
	for i = 1, #enemyTowersNear do local tw = enemyTowersNear[i]; if J.IsValidBuilding(tw) then seenTw[tw] = true; enemyTowersAll[#enemyTowersAll + 1] = tw end end
	for i = 1, #TOWER_HIGH_TIER_SLOTS do
		local tw = GetTower(enemyTeam, TOWER_HIGH_TIER_SLOTS[i])
		if tw ~= nil and not seenTw[tw] and J.IsValidBuilding(tw) then enemyTowersAll[#enemyTowersAll + 1] = tw end
	end
	local enemyLaneCreeps = bot:GetNearbyLaneCreeps(1000, true) or {}

	return {
		now = DotaTime(), botName = bot:GetUnitName() or '', botLocation = bot:GetLocation(),
		botRawRange = rawRange, botAttackRange = rawRange + boundRad,
		botHP = J.GetHP(bot), botHP_abs = math.max(1.0, bot:GetHealth() or 100),
		botLevel = (bot.GetLevel and bot:GetLevel()) or 1,
		botMS = math.max(220.0, bot:GetCurrentMovementSpeed() or 300),
		activeMode = activeMode, currentTarget = SafeTarget(bot) or state.targetUnit,
		isHardLane = (myTeam == TEAM_RADIANT and assignedLane == LANE_TOP) or (myTeam ~= TEAM_RADIANT and assignedLane == LANE_BOT),
		bLaning = bLaning, bCore = J.IsCore(bot),
		behindCarryBase = Strategy.IsTeamBehind() and J.GetPosition(bot) <= 2
			and not Strategy.IsAssignedDefender(bot) and J.Utils.CountEnemyHeroesOnHighGround(myTeam) == 0,
		tankiness = ComputeBotTankiness(bot),
		myStun = SafeCCDur(bot, 'GetStunDuration', STUN_ITEMS),
		mySlow = SafeCCDur(bot, 'GetSlowDuration', SLOW_ITEMS),
		myHasBlink = SafeHasBlink(bot), myHasSilence = SafeHasSilence(bot),
		myHasInvis = SafeHasInvis(bot), hasBreak = HasBreakAvailable(bot),
		teamFightLoc = J.GetTeamFightLocation(bot), allyFountain = J.GetTeamFountain(), allyAncient = GetAncient(myTeam),
		enemyFountain = J.GetEnemyFountain(), enemyAncient = GetAncient(enemyTeam),
		inPushCamp = Strategy.ShouldJoinPushCampaign and Strategy.ShouldJoinPushCampaign(bot) or false,
		alliesWithin2000 = alliesWithin2000, enemyHeroes = enemyHeroes,
		enemyTowersNear = enemyTowersNear, enemyTowersAll = enemyTowersAll, enemyLaneCreeps = enemyLaneCreeps,
		frontEnemyTower = IsPushTowerMode(activeMode) and GetFrontTower(enemyTeam, assignedLane) or nil,
		frontAllyTower = IsDefendTowerMode(activeMode) and GetFrontTower(myTeam, assignedLane) or nil,
	}
end

local function UpdateChaseHitTracker(bot, state, ctx)
	local t = state.targetUnit
	if t == nil or t:IsNull() or not t:IsAlive() or not t:CanBeSeen() then return end
	local pid = t:GetPlayerID()
	if pid == nil or pid < 0 then return end
	local curHp, prevHp = t:GetHealth() or 0, state.lastTargetHp[pid]
	if prevHp ~= nil and curHp < prevHp - 5 then
		state.lastHitTime[pid] = ctx.now
	elseif bot:GetAttackTarget() == t and SafeDist(bot, t) <= ctx.botAttackRange + 40
	and (GameTime() - ((bot.GetLastAttackTime and bot:GetLastAttackTime()) or -999)) <= 0.6 then
		state.lastHitTime[pid] = ctx.now
	elseif state.lastHitTime[pid] == nil then
		state.lastHitTime[pid] = ctx.now
	end
	state.lastTargetHp[pid] = curHp
end

-- Dark Willow Shadow Realm / Bedlam / Aghs & Bex Engorge / HowlingMass / Shriek locks
local function TryHeroSpecialDesire(bot, state, ctx)
	if #ctx.enemyHeroes == 0 then return nil end
	local maxR, des, maxHp = 0, 0, 2.0
	if ctx.botName == 'npc_dota_hero_dark_willow' then
		local inRealm = bot:HasModifier('modifier_dark_willow_shadow_realm_buff')
		local rem = inRealm and J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff') or 0
		if inRealm and rem > 0.4 then
			if bot:HasScepter() then maxR, des = ctx.botAttackRange, 0.90
			elseif bot:HasModifier('modifier_dark_willow_bedlam') and rem > 0.65 then maxR, des = 800, 0.92 end
		elseif bot:GetLevel() >= 6 and ctx.botHP >= 0.60 and bot:GetMana() >= 220 then
			local sr, bd = bot:GetAbilityByName('dark_willow_shadow_realm'), bot:GetAbilityByName('dark_willow_bedlam')
			if sr ~= nil and sr:IsFullyCastable() and bd ~= nil and bd:IsFullyCastable()
			and #J.GetEnemiesNearLoc(ctx.botLocation, 1200) <= #J.GetAlliesNearLoc(ctx.botLocation, 1200) + 1 then
				maxR, des, maxHp = 750, 0.84, 0.78
			end
		end
	elseif ctx.botName == 'npc_dota_hero_bex' then
		if bot:HasModifier('modifier_bex_engorge') then return 0.94 end
		if bot:HasModifier('modifier_bex_howling_mass') and ctx.botHP > 0.32 then maxR, des = 1100, 0.90
		elseif bot:HasModifier('modifier_bex_shriek') and ctx.botHP > 0.30 then maxR, des = 1150, 0.86 end
	end
	if maxR > 0 then
		for i = 1, #ctx.enemyHeroes do
			local e = ctx.enemyHeroes[i]
			if IsValidCombatEnemy(bot, e, ctx, true, false) and SafeDist(bot, e) <= maxR and J.GetHP(e) < maxHp then
				SetSelectedTarget(state, e, false, false)
				return des
			end
		end
	end
	return nil
end

-- Post-laning ally fight-rally (only counts healthy non-retreating converging allies & respects conceded outer towers!)
local function TryAllyFightRally(bot, state, ctx)
	local myAncD0 = (ctx.allyAncient ~= nil) and J.GetDistance(ctx.botLocation, ctx.allyAncient:GetLocation()) or 9999
	if ctx.bLaning or ctx.botHP < ((myAncD0 <= 2800) and 0.42 or 0.50) then return nil end
	local myPos, myNW = J.GetPosition(bot), (bot.GetNetWorth and bot:GetNetWorth()) or 0
	local hasFightCore = J.HasItem(bot, 'item_black_king_bar') or J.HasItem(bot, 'item_manta')
	local hUltR = J.GetUltimateAbility and J.GetUltimateAbility(bot) or nil
	local ultReady = hUltR ~= nil and not hUltR:IsNull() and hUltR:IsTrained() and hUltR:IsFullyCastable()
	local maxDist = (myPos == 1) and (hasFightCore and 4200 or ((myNW >= 8000 or (ultReady and ctx.botHP >= 0.65)) and 3600 or 2400)) or 4200
	local bestT, bestPri, bestMulti = nil, -1, false
	local allAllies, allEnemies = GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}, GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
	for i = 1, #allAllies do
		local a = allAllies[i]
		if a ~= bot and J.IsValidHero(a) and not J.IsSuspiciousIllusion(a) and not a:HasModifier('modifier_teleporting') then
			local dAlly, aMode = SafeDist(bot, a), SafeActiveMode(a)
			if dAlly <= maxDist and (aMode == BOT_MODE_ATTACK or IsRallyMode(aMode) or a:WasRecentlyDamagedByAnyHero(2.5)) then
				local cand = SafeTarget(a) or a:GetAttackTarget()
				if cand == nil or not IsValidCombatEnemy(bot, cand, ctx, true, false) then
					cand = nil; local bestED = 1250
					for j = 1, #allEnemies do
						local e = allEnemies[j]
						if IsValidCombatEnemy(bot, e, ctx, true, false) then
							local ed = SafeDist(a, e); if ed < bestED then bestED, cand = ed, e end
						end
					end
				end
				if cand ~= nil then
					local tLoc = SafeGetLoc(cand)
					local af = tLoc and Strategy.EvaluateAreaFight(tLoc, 1600, bot)
					local convAllies = 1
					if tLoc ~= nil then
						for k = 1, #allAllies do
							local al = allAllies[k]
							if al ~= bot and J.IsValidHero(al) and not J.IsSuspiciousIllusion(al) and J.GetHP(al) >= 0.48 then
								local alM, alD = SafeActiveMode(al), GetUnitToLocationDistance(al, tLoc)
								if alM ~= BOT_MODE_RETREAT and (alD <= 2200 or (alD <= 2800 and (alM == BOT_MODE_ATTACK or IsRallyMode(alM) or al:HasModifier('modifier_teleporting')))) then
									convAllies = convAllies + 1
								end
							end
						end
					end
					local tAncD = (tLoc ~= nil and ctx.allyAncient ~= nil) and J.GetDistance(tLoc, ctx.allyAncient:GetLocation()) or 9999
					local ancExpR = (ctx.allyAncient ~= nil and (J.GetHP(ctx.allyAncient) < 0.85 or GetTower(GetTeam(), TOWER_BASE_1) == nil or GetTower(GetTeam(), TOWER_BASE_2) == nil))
					local nearAncR = (tLoc ~= nil and ancExpR and tAncD <= 1650)
					local onOwnHG = (tAncD <= 3000)
					local nearConcededOuter = (not onOwnHG and tLoc ~= nil and Strategy.IsLocationNearUndefendableTower ~= nil and Strategy.IsLocationNearUndefendableTower(tLoc, 2100))
					local deepBehindR = (tLoc ~= nil and not ctx.inPushCamp and ctx.enemyAncient ~= nil and ctx.allyAncient ~= nil
						and J.GetDistance(tLoc, ctx.enemyAncient:GetLocation()) < tAncD - 1400
						and ((Strategy.IsTeamBehind() and dAlly > 2000) or (Strategy.GetTeamEconomySummary().totalLead < 4500 and (dAlly > 1600 or (af ~= nil and (af.enemyCount >= convAllies or af.ratio < 0.88))))))
					local dropOffHGR = (tLoc ~= nil and not nearAncR and Strategy.IsDroppingOffOwnHighGround ~= nil and Strategy.IsDroppingOffOwnHighGround(bot, tLoc) and af ~= nil and af.enemyCount >= 2 and convAllies < af.enemyCount + 2)
					local roshLeashR = (tLoc ~= nil and Strategy.IsRoshanCommitted() and J.IsRoshanAlive() and J.GetCurrentRoshanLocation() ~= nil and J.GetDistance(ctx.botLocation, J.GetCurrentRoshanLocation()) <= 2400 and J.GetDistance(tLoc, J.GetCurrentRoshanLocation()) > 1500)
					local outerSuicide = (af ~= nil and not onOwnHG and (af.suicide or (af.enemyCount > convAllies and af.ratio < 0.78)))
					local severelyOut = (af ~= nil and not nearAncR and ((af.enemyCount >= convAllies + 2 and af.ratio < 0.68) or outerSuicide))
					local lowHpFinisher = (J.GetHP(cand) < 0.35 and (af == nil or (not af.suicide and af.enemyCount <= convAllies + 1)))
					if not dropOffHGR and not roshLeashR and not deepBehindR and not nearConcededOuter and not severelyOut and (af == nil or (onOwnHG and convAllies >= 4 and af.ratio >= 0.50) or (convAllies >= 3 and af.ratio >= 0.72) or ((not af.suicide) and af.ratio >= 0.78) or lowHpFinisher) then
						local isMulti = (convAllies >= 3) or (af ~= nil and af.allyCount >= 2)
						local pri = (1.4 - J.GetHP(cand)) * 2000 - dAlly + (isMulti and 1200 or 0)
						if pri > bestPri then bestPri, bestT, bestMulti = pri, cand, isMulti end
					end
				end
			end
		end
	end
	if bestT ~= nil then SetSelectedTarget(state, bestT, false, false); J.SetCombatTarget(bot, bestT); RegisterTeamFocus(bot, bestT, ctx.now); return bestMulti and 0.92 or 0.89 end
	return nil
end

-- Short 2.5s fog-of-war chase on wounded enemy stepping into trees
local function TryFogChaseDesire(bot, state, ctx)
	if ctx.bLaning or state.targetUnit == nil or state.targetUnit:IsNull() or state.targetUnit:CanBeSeen()
	or state.targetId < 0 or state.lastKnownLoc == nil or ctx.botHP <= 0.45 or not IsHeroAlive(state.targetId) then return nil end
	local localFight = Strategy.EvaluateLocalFight(bot, 1500)
	if localFight.suicide or (ctx.behindCarryBase and localFight.allyCount <= 1) then return nil end
	local info = GetHeroLastSeenInfo(state.targetId)
	local dInfo = info and info[1] or nil
	if dInfo ~= nil and dInfo.location ~= nil and dInfo.time_since_seen > 0.20 and dInfo.time_since_seen < 3.2
	and J.GetDistance(dInfo.location, state.lastKnownLoc) <= 1050 and GetUnitToLocationDistance(bot, dInfo.location) <= 1350
	and (ctx.enemyFountain == nil or J.GetDistance(dInfo.location, ctx.enemyFountain) > 1400)
	and not Strategy.IsPastEnemyBarracksLine(dInfo.location) then
		state.fogChase, state.banishWait, state.lastKnownLoc = true, false, dInfo.location
		return 0.88
	end
	return nil
end

-- Mode Callbacks: GetDesire (Attack_v9), OnStart (v2), OnEnd (v3), Think (v4)
function M.CreateState()
	return { targetUnit = nil, targetId = -1, lastKnownLoc = nil, fogChase = false, banishWait = false,
		allowRally = false, lastScore = 0.0, chaseStartTime = -100, chaseStartLoc = nil, lastHitTime = {}, lastTargetHp = {} }
end
function M.OnStart(bot, state)
	if bot == nil or bot:IsNull() then return end
	local now = DotaTime(); state.chaseStartTime, state.chaseStartLoc = now, bot:GetLocation()
	if state.targetUnit ~= nil and not state.targetUnit:IsNull() and state.targetUnit:IsAlive() then
		J.SetCombatTarget(bot, state.targetUnit); RegisterTeamFocus(bot, state.targetUnit, now)
		local loc, pid = SafeGetLoc(state.targetUnit), state.targetUnit:GetPlayerID()
		if loc ~= nil then state.lastKnownLoc = loc end
		if pid ~= nil and pid >= 0 then state.lastHitTime[pid] = now end
	end
end
function M.OnEnd(bot, state)
	ClearTeamFocusByCaller(bot); SetSelectedTarget(state, nil, false, false); state.allowRally, state.lastScore, state.chaseStartLoc = false, 0.0, nil
	if bot ~= nil and not bot:IsNull() then
		local m = bot:GetActiveMode()
		if m == BOT_MODE_RETREAT or m == BOT_MODE_EVASIVE_MANEUVERS or m == BOT_MODE_FARM then J.ClearCombatTarget(bot) end
	end
end

function M.GetDesire(bot, state)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion()
	or bot:IsInvulnerable() or bot:HasModifier('modifier_fountain_fury_swipes_damage_increase') then
		ClearTeamFocusByCaller(bot); SetSelectedTarget(state, nil, false, false); return BOT_MODE_DESIRE_NONE
	end
	if state.targetUnit ~= nil and (state.targetUnit:IsNull() or not state.targetUnit:IsAlive()) then
		bot.lastKillTime = DotaTime(); ClearTeamFocusOnTarget(GetTeam(), state.targetId); ClearTeamFocusByCaller(bot); SetSelectedTarget(state, nil, false, false)
	end
	if Strategy.GetTormentorLockLevel() == 'hard' or (Strategy.ShouldExitEnemyBaseAfterRax and Strategy.ShouldExitEnemyBaseAfterRax(bot)) then
		ClearTeamFocusByCaller(bot); SetSelectedTarget(state, nil, false, false); return BOT_MODE_DESIRE_NONE
	end
	local ctx = BuildFrameContext(bot, state); UpdateChaseHitTracker(bot, state, ctx)
	local canRally, specialDesire = ShouldRegisterTeamFocus(ctx), TryHeroSpecialDesire(bot, state, ctx)
	if specialDesire ~= nil then
		state.allowRally = canRally
		if state.targetUnit ~= nil then J.SetCombatTarget(bot, state.targetUnit); if canRally then RegisterTeamFocus(bot, state.targetUnit, ctx.now) end end
		return specialDesire
	end
	-- Valve Attack_v9_Exact mode-dependent commit threshold & desire range (0x10 = BOT_MODE_TEAM_ROAM)
	local bStealth = (bot.IsInvisible ~= nil and bot:IsInvisible())
	local threshold, maxScore
	if ctx.activeMode == BOT_MODE_ATTACK or IsRallyMode(ctx.activeMode) then threshold, maxScore = bStealth and 0.4 or 0.5, 3.0
	elseif ctx.activeMode == BOT_MODE_RETREAT then threshold, maxScore = bStealth and 1.5 or 2.0, 3.0
	else threshold, maxScore = bStealth and 0.6 or 1.0, 2.0 end
	if bot:HasModifier('modifier_aegis_reincarnation') or bot:HasModifier('modifier_abaddon_borrowed_time')
	or bot:HasModifier('modifier_dazzle_shallow_grave') or bot:HasModifier('modifier_oracle_false_promise_timer') then
		local atkAllies = 0
		for i = 1, #ctx.alliesWithin2000 do local a = ctx.alliesWithin2000[i]; if a ~= bot and SafeDist(bot, a) <= 1200 and SafeActiveMode(a) == BOT_MODE_ATTACK then atkAllies = atkAllies + 1 end end
		if atkAllies >= 2 then threshold = 0.0 end
	end
	local bestTarget, bestScore = nil, 0.0
	for i = 1, #ctx.enemyHeroes do local e = ctx.enemyHeroes[i]; if IsValidCombatEnemy(bot, e, ctx, false, false) then local sc = ScoreTarget(bot, e, state, ctx); if sc >= threshold and sc > bestScore then bestScore, bestTarget = sc, e end end end

	if bestTarget ~= nil then
		state.lastScore, state.allowRally = bestScore, canRally; SetSelectedTarget(state, bestTarget, false, false)
		local desire = Remap(bestScore, threshold, maxScore, 0.50, 0.95)
		-- Laning Lv1-5 Core CS & 1v2 safety discipline: never override native_laning (0.84) to dive 1v2 while
		-- support is pulling/warding, nor chase a >48% HP enemy past attack range into a 2v2/creep wave!
		if ctx.bLaning and ctx.bCore and ctx.botLevel < 6 then
			if #ctx.enemyHeroes >= 2 and #ctx.alliesWithin2000 <= 1 and J.GetHP(bestTarget) > 0.25 then desire = math.min(desire, 0.58)
			elseif J.GetHP(bestTarget) > 0.48 and not bot:WasRecentlyDamagedByHero(bestTarget, 2.0) then
				local hardCC, farOrEqual = bestTarget:IsStunned() or bestTarget:IsHexed(), SafeDist(bot, bestTarget) > ctx.botAttackRange + 120 or #ctx.enemyHeroes >= #ctx.alliesWithin2000
				if (not hardCC) and (farOrEqual or J.GetHP(bestTarget) > 0.56) then desire = math.min(desire, 0.78) end
			end
		end
		if ctx.activeMode == BOT_MODE_ATTACK and (bot:IsUsingAbility() or bot:IsChanneling() or J.GetHP(bestTarget) < 0.30) then
			desire = math.max(desire, 0.75)
		end
		if desire >= 0.50 then
			J.SetCombatTarget(bot, bestTarget)
			if canRally then RegisterTeamFocus(bot, bestTarget, ctx.now) end
		end
		return desire
	end
	if ctx.activeMode == BOT_MODE_ATTACK and ctx.botHP > 0.35 then
		for i = 1, #ctx.enemyHeroes do
			if IsValidCombatEnemy(bot, ctx.enemyHeroes[i], ctx, true, true) then
				SetSelectedTarget(state, ctx.enemyHeroes[i], false, true); return 0.62
			end
		end
	end
	local rallyDesire = TryAllyFightRally(bot, state, ctx)
	if rallyDesire ~= nil then return rallyDesire end
	local fogDesire = TryFogChaseDesire(bot, state, ctx)
	if fogDesire ~= nil then return fogDesire end
	ClearTeamFocusByCaller(bot); state.fogChase, state.banishWait, state.lastScore = false, false, 0.0
	return BOT_MODE_DESIRE_NONE
end

local function GetChaseInterceptLoc(target, state)
	local tLoc = SafeGetLoc(target)
	if tLoc == nil then return state.lastKnownLoc end
	if state.lastKnownLoc ~= nil and J.GetDistance(tLoc, state.lastKnownLoc) < 200 then return tLoc end
	local predLoc = (target.GetExtrapolatedLocation and target:GetExtrapolatedLocation(0.25)) or tLoc
	return (predLoc ~= nil and IsLocationPassable(predLoc)) and predLoc or tLoc
end

function M.Think(bot, state)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or J.CanNotUseActionExceptQueue(bot) then return end
	local sideLoc = Strategy.GetLineHazardSidestepLocation and Strategy.GetLineHazardSidestepLocation(bot) or nil
	if sideLoc ~= nil then bot:Action_MoveToLocation(sideLoc); return end
	local ctx = BuildFrameContext(bot, state)
	-- Protect Shadow Fiend Eul's -> stand-on-top Requiem walk & cast from mode_attack overwrites!
	if ctx.botName == 'npc_dota_hero_nevermore' then
		local abR = bot:GetAbilityByName('nevermore_requiem')
		if abR ~= nil and abR:IsFullyCastable() then
			for _, e in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
				if e ~= nil and not e:IsNull() and e:IsHero() and e:IsAlive() and e:CanBeSeen() and SafeDist(bot, e) <= 750 then
					local cycT = math.max(J.GetModifierTime(e, 'modifier_eul_cyclone'), J.GetModifierTime(e, 'modifier_wind_waker'))
					if cycT > 0.85 then if cycT > 1.76 or SafeDist(bot, e) > 260 then bot:Action_MoveToLocation(e:GetLocation()) end; return end
				end
			end
		end
	end
	if ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_engorge') then
		local bestLoc, bestDist = nil, 1e9
		for i = 1, #ctx.alliesWithin2000 do
			local a = ctx.alliesWithin2000[i]
			if a ~= bot then local d = SafeDist(bot, a); if d < bestDist then bestDist, bestLoc = d, SafeGetLoc(a) end end
		end
		if bestLoc == nil then for _, tw in ipairs(bot:GetNearbyTowers(1600, false) or {}) do if J.IsValidBuilding(tw) then bestLoc = tw:GetLocation(); break end end end
		bot:Action_MoveToLocation(bestLoc or GetAncient(GetTeam()):GetLocation()); return
	end
	if bot:HasModifier('modifier_pugna_life_drain') or bot:HasModifier('modifier_razor_static_link_debuff') then
		local isPugna = bot:HasModifier('modifier_pugna_life_drain')
		for i = 1, #ctx.enemyHeroes do
			local e = ctx.enemyHeroes[i]; local n, eLoc = (e:GetUnitName() or ''), SafeGetLoc(e)
			if ((isPugna and (n == 'npc_dota_hero_pugna' or n == 'npc_dota_hero_rubick')) or n == 'npc_dota_hero_razor') and eLoc ~= nil and SafeDist(bot, e) <= 750 and J.GetHP(e) >= 0.15 then
				bot:Action_MoveToLocation(J.VectorAway(ctx.botLocation, eLoc, 800)); return
			end
		end
	end
	local untargetable = (ctx.botName == 'npc_dota_hero_dark_willow' and bot:HasModifier('modifier_dark_willow_shadow_realm_buff') and J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff') > 0.75)
		or (ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_howling_mass') and ctx.botHP > 0.45)
	if not untargetable then
		local immKill = state.targetUnit ~= nil and not state.targetUnit:IsNull() and state.targetUnit:IsAlive() and state.targetUnit:CanBeSeen() and J.GetHP(state.targetUnit) < 0.18 and SafeDist(bot, state.targetUnit) <= ctx.botAttackRange
		if not immKill then
			for i = 1, #ctx.enemyTowersNear do
				local tw = ctx.enemyTowersNear[i]
				if J.IsValidBuilding(tw) and tw:GetAttackTarget() == bot and not Strategy.CanTankTowerDamage(bot, tw) then bot:Action_MoveToLocation(J.VectorAway(ctx.botLocation, tw:GetLocation(), 950)); return end
			end
		end
	end
	if state.fogChase and state.lastKnownLoc ~= nil then bot:Action_MoveToLocation(state.lastKnownLoc); return end
	local target = nil
	if state.targetUnit ~= nil then
		if state.banishWait and IsValidCombatEnemy(bot, state.targetUnit, ctx, true, true) then target = state.targetUnit
		elseif IsValidCombatEnemy(bot, state.targetUnit, ctx, SafeDist(bot, state.targetUnit) <= 4200, false) then target = state.targetUnit end
	end
	if target == nil then
		local bestScore = -1.0
		for i = 1, #ctx.enemyHeroes do
			local e = ctx.enemyHeroes[i]
			if IsValidCombatEnemy(bot, e, ctx, false, false) then local sc = ScoreTarget(bot, e, state, ctx); if sc > bestScore then bestScore, target = sc, e end end
		end
	end
	if target == nil then return end
	local isBanished = target:IsInvulnerable()
	SetSelectedTarget(state, target, false, isBanished); J.SetCombatTarget(bot, target)
	state.allowRally = ShouldRegisterTeamFocus(ctx); if state.allowRally then RegisterTeamFocus(bot, target, ctx.now) end
	if isBanished then local bLoc = SafeGetLoc(target); if bLoc ~= nil then bot:Action_MoveToLocation(bLoc) end; return end
	if J.ShouldDarkWillowHoldShadowRealmAttack(bot, target) or (ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_howling_mass')) then bot:Action_MoveToLocation((target.GetExtrapolatedLocation and target:GetExtrapolatedLocation(0.25)) or target:GetLocation()); return end
	if ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_shriek') then bot:Action_MoveToLocation(target:GetLocation()); return end
	if SafeDist(bot, target) <= ctx.botAttackRange then
		local spreadLoc = Strategy.GetCombatAntiClumpLocation and Strategy.GetCombatAntiClumpLocation(bot, target) or nil
		local orbLoc = spreadLoc or J.GetOrbWalkChaseLocation(bot, target)
		if orbLoc ~= nil then bot:Action_MoveToLocation(orbLoc)
		elseif not (bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == target) then
			bot:Action_AttackUnit(target, not (ctx.botName == 'npc_dota_hero_dark_willow' and bot:HasScepter()))
		end
	else
		local moveLoc = GetChaseInterceptLoc(target, state)
		if moveLoc == nil then return end
		local ourAncLoc = GetAncient(GetTeam()):GetLocation()
		if Strategy.IsPastEnemyBarracksLine(moveLoc) then bot:Action_MoveToLocation(J.VectorTowards(ctx.botLocation, ourAncLoc, 600)); return end
		local myAncD, moveAncD = J.GetDistance(ctx.botLocation, ourAncLoc), J.GetDistance(moveLoc, ourAncLoc)
		local dropOffHG = (Strategy.IsDroppingOffOwnHighGround ~= nil and Strategy.IsDroppingOffOwnHighGround(bot, moveLoc))
			or (myAncD <= 2850 and moveAncD > myAncD + 80 and #ctx.alliesWithin2000 < #ctx.enemyHeroes)
			or (myAncD <= 2600 and moveAncD > 2550 and moveAncD > myAncD + 120)
		if dropOffHG and #ctx.enemyHeroes >= 2 and #ctx.alliesWithin2000 < #ctx.enemyHeroes + 2 and J.GetHP(target) >= 0.22 then
			bot:Action_MoveToLocation(J.VectorTowards(ctx.botLocation, ourAncLoc, 260)); return
		end
		if not untargetable then
			for i = 1, #ctx.enemyTowersAll do
				local tw = ctx.enemyTowersAll[i]
				if J.IsValidBuilding(tw) then
					local twName = tw:GetUnitName() or ''
					local isHighTw, isT2Tw = string.find(twName, 'tower3') or string.find(twName, 'tower4'), string.find(twName, 'tower2')
					if isHighTw and #ctx.enemyHeroes >= 3 and GetUnitToLocationDistance(tw, moveLoc) <= 1050 then bot:Action_MoveToLocation(J.VectorAway(ctx.botLocation, tw:GetLocation(), 550)); return end
					if J.GetHP(target) >= 0.20 and GetUnitToLocationDistance(tw, moveLoc) <= 840 and not Strategy.HasSafeTowerCreepCushion(bot, tw) and not Strategy.CanTankTowerDamage(bot, tw) then
						if isHighTw or (isT2Tw and (#ctx.enemyHeroes >= #ctx.alliesWithin2000 or J.GetHP(target) >= 0.25 or Strategy.IsTeamBehind()))
						or (ctx.bLaning and ctx.botLevel < 6 and #ctx.alliesWithin2000 <= 2 and J.GetHP(target) >= 0.28) then
							bot:Action_MoveToLocation(J.VectorAway(ctx.botLocation, tw:GetLocation(), 900)); return
						end
					end
				end
			end
		end
		bot:Action_MoveToLocation(moveLoc)
	end
end

return M
