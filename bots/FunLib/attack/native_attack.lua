-- ============================================================================
-- FunLib/attack/native_attack.lua
-- Faithful 100%-Lua reimplementation of Valve's Dota 2 Patch 7.42
-- CDOTA_BotMode_Attack (Attack_v2/v3/v4/v9/v14/v15/v16_Exact) for ALL 128
-- heroes (zero C++ fallback), fused with 7.42 safety & hero-specific upgrades.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')

local M, TEAM_FOCUS, CALLER_TARGET = {}, {}, {}

local HIGH_PRIORITY_BONUS = {
	npc_dota_hero_sniper = 0.22, npc_dota_hero_drow_ranger = 0.18, npc_dota_hero_crystal_maiden = 0.16,
	npc_dota_hero_nevermore = 0.16, npc_dota_hero_skywrath_mage = 0.15, npc_dota_hero_oracle = 0.16,
	npc_dota_hero_dazzle = 0.16, npc_dota_hero_zuus = 0.15, npc_dota_hero_warlock = 0.14,
	npc_dota_hero_lion = 0.14, npc_dota_hero_jakiro = 0.12, npc_dota_hero_bane = 0.14,
	npc_dota_hero_medusa = 0.10, npc_dota_hero_witch_doctor = 0.15,
}
local LOW_PRIORITY_TANKS = {
	npc_dota_hero_bristleback = true, npc_dota_hero_tidehunter = true, npc_dota_hero_centaur = true,
	npc_dota_hero_axe = true, npc_dota_hero_primal_beast = true, npc_dota_hero_abyssal_underlord = true,
}
local TOWER_HIGH_TIER_SLOTS = { TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3, TOWER_BASE_1, TOWER_BASE_2 }
local LANE_TOWER_SLOTS = {
	[LANE_TOP] = { TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3 },
	[LANE_MID] = { TOWER_MID_1, TOWER_MID_2, TOWER_MID_3 },
	[LANE_BOT] = { TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3 },
}
local BLINK_ITEMS = { 'item_blink', 'item_overwhelming_blink', 'item_swift_blink', 'item_arcane_blink', 'item_harpoon', 'item_force_staff', 'item_hurricane_pike' }
local SILENCE_ITEMS = { 'item_orchid', 'item_bloodthorn' }
local INVIS_ITEMS = { 'item_invis_sword', 'item_silver_edge', 'item_glimmer_cape' }
local SILVER_EDGE_ITEM = { 'item_silver_edge' }
local STUN_ITEMS = { { 'item_sheepstick', 3.5 }, { 'item_abyssal_blade', 2.0 }, { 'item_cyclone', 2.5 }, { 'item_wind_waker', 2.5 }, { 'item_gungir', 2.0 }, { 'item_rod_of_atos', 2.0 }, { 'item_basher', 1.2, true } }
local SLOW_ITEMS = { { 'item_diffusal_blade', 4.0 }, { 'item_disperser', 4.0 }, { 'item_shivas_guard', 4.0 }, { 'item_skadi', 3.0, true }, { 'item_witch_blade', 3.0, true }, { 'item_devastator', 3.0, true }, { 'item_orb_of_corrosion', 3.0, true }, { 'item_rod_of_atos', 2.0 } }
local BREAK_ABILITIES = { 'viper_viper_strike', 'hoodwink_sharpshooter', 'phantom_assassin_fan_of_knives', 'doom_bringer_doom', 'shadow_demon_demonic_purge', 'nyx_assassin_vendetta' }

-- ============================================================================
-- Math & Safe Human/Bot API Wrappers
-- ============================================================================

local function ClampNum(v, lo, hi) return (v < lo) and lo or ((v > hi) and hi or v) end

-- Exact Valve RemapValClamped(val, A, B, C, D), handles both A < B and A > B
local function Remap(val, a, b, c, d)
	if a == b then return (val >= b) and d or c end
	local t = (val - a) / (b - a)
	if t <= 0.0 then return c end
	if t >= 1.0 then return d end
	return c + (d - c) * t
end

local function SafeGetLoc(u) return (u ~= nil and not u:IsNull() and (u:IsBuilding() or u:CanBeSeen())) and u:GetLocation() or nil end
local function SafeDist(u1, u2) return (SafeGetLoc(u1) ~= nil and SafeGetLoc(u2) ~= nil) and GetUnitToUnitDistance(u1, u2) or 99999 end
local function SafeDistLoc(u, loc) return (loc ~= nil and SafeGetLoc(u) ~= nil) and GetUnitToLocationDistance(u, loc) or 99999 end

-- Generic bot-only pcall wrapper so human players NEVER crash C++ bot-only APIs
local function SafeBotCall(u, fnName, defaultVal, hasArg, arg1)
	if u == nil or u:IsNull() or not u:IsBot() then return defaultVal end
	local fn = u[fnName]
	if fn == nil then return defaultVal end
	local ok, res = hasArg and pcall(fn, u, arg1) or pcall(fn, u)
	return (ok and res ~= nil) and res or defaultVal
end

local function HasReadyItem(u, list)
	if u == nil or u:IsNull() or not u:CanBeSeen() or u:IsMuted() then return false end
	for i = 1, #list do
		local slot = u:FindItemSlot(list[i])
		if slot >= 0 and slot <= 5 then
			local it = u:GetItemInSlot(slot)
			if it ~= nil and not it:IsNull() and it:IsFullyCastable() then return true end
		end
	end
	return false
end

local function SafeCCDur(u, fnName, itemPairs)
	if u == nil or u:IsNull() or not u:CanBeSeen() or not u:IsAlive() then return 0.0 end
	local r = SafeBotCall(u, fnName, 0.0, true, true)
	if type(r) == 'number' and r > 0.0 then return r end
	local best, muted = 0.0, u:IsMuted()
	for i = 1, #itemPairs do
		local name, dur, passive = itemPairs[i][1], itemPairs[i][2], itemPairs[i][3]
		if dur > best then
			local slot = u:FindItemSlot(name)
			if slot >= 0 and slot <= 5 then
				local it = u:GetItemInSlot(slot)
				if it ~= nil and not it:IsNull() and (passive or (not muted and it:IsFullyCastable())) then best = dur end
			end
		end
	end
	return best
end

-- Exact Valve uStack_5fc damage-type bitmask (Pure=4, +Magical=2, +Physical=1)
local function GetDamageTypeMask(target)
	local bMagicImm, bAtkImm = target:IsMagicImmune(), target:IsAttackImmune()
	return DAMAGE_TYPE_PURE + (bMagicImm and 0 or DAMAGE_TYPE_MAGICAL) + (bAtkImm and 0 or DAMAGE_TYPE_PHYSICAL), bMagicImm, bAtkImm
end

-- Guarded GetEstimatedDamageToTarget: safe for humans AND Valve-buggy heroes lacking Bot KV
local function SafeEstDamage(attacker, target, dur, mask, bMagicImm, bAtkImm)
	if attacker == nil or attacker:IsNull() or not attacker:CanBeSeen() or not attacker:IsAlive() then return 0.0 end
	if target == nil or target:IsNull() or not target:CanBeSeen() or not target:IsAlive() then return 0.0 end
	local rcFloor = 0.0
	if not bAtkImm and not attacker:IsDisarmed() and attacker:GetTeam() ~= GetTeam() then
		local rawRc = math.max(0, (attacker.GetAttackDamage and attacker:GetAttackDamage()) or 60)
			* math.max(0.4, (attacker.GetAttackSpeed and attacker:GetAttackSpeed()) or 1.0) * dur * 0.55
		rcFloor = target:GetActualIncomingDamage(rawRc, DAMAGE_TYPE_PHYSICAL)
	end
	if attacker:IsBot() and attacker.GetEstimatedDamageToTarget ~= nil then
		local ok, est = pcall(attacker.GetEstimatedDamageToTarget, attacker, true, target, dur, mask)
		if ok and type(est) == 'number' and est > 1.0 then return math.max(est, rcFloor) end
	end
	-- Fallback only for human players or Valve-buggy heroes whose Bot KV returns <= 1.0
	local fallback = 0.0
	if not bAtkImm and not attacker:IsDisarmed() then
		local rawPhys = math.max(0, (attacker.GetAttackDamage and attacker:GetAttackDamage()) or 60)
			* math.max(0.4, (attacker.GetAttackSpeed and attacker:GetAttackSpeed()) or 1.0) * dur
		fallback = fallback + target:GetActualIncomingDamage(rawPhys, DAMAGE_TYPE_PHYSICAL)
	end
	if not bMagicImm and not attacker:IsSilenced() then
		local mana = (attacker.GetMana and attacker:GetMana()) or 0
		if mana >= 90 then
			local lvl = (attacker.GetLevel and attacker:GetLevel()) or 1
			local rawMag = (110 + lvl * 28) * math.min(1.0, mana / 260.0) * math.min(1.0, dur / 5.0)
			fallback = fallback + target:GetActualIncomingDamage(rawMag, DAMAGE_TYPE_MAGICAL)
		end
	end
	return math.max(fallback, rcFloor)
end

local function SafeHasBlink(u) return SafeBotCall(u, 'HasBlink', false, true, true) == true or HasReadyItem(u, BLINK_ITEMS) end
local function SafeHasSilence(u) return SafeBotCall(u, 'HasSilence', false, true, true) == true or HasReadyItem(u, SILENCE_ITEMS) end
local function SafeHasInvis(u)
	if u == nil or u:IsNull() or not u:CanBeSeen() then return false end
	return (u.IsInvisible ~= nil and u:IsInvisible()) or SafeBotCall(u, 'HasInvisibility', false, true, true) == true or HasReadyItem(u, INVIS_ITEMS)
end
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
	return IsRallyMode(ctx.activeMode) or (not ctx.bLaning and ctx.teamFightLoc ~= nil and #ctx.alliesWithin2000 >= 3)
end

local function GetFrontTower(team, lane)
	local slots = LANE_TOWER_SLOTS[lane]
	if slots == nil then return nil end
	for i = 1, #slots do
		local tw = GetTower(team, slots[i])
		if tw ~= nil and J.IsValidBuilding(tw) then return tw end
	end
	return nil
end

-- Attack_LocHelper @ 0x182ba5dc0: stand position at bot's attackRange toward target
local function ComputeAttackStandPos(botLoc, targetLoc, attackRange)
	local dx, dy = botLoc.x - targetLoc.x, botLoc.y - targetLoc.y
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist <= attackRange or dist < 1.0 then return botLoc end
	local s = attackRange / dist
	return Vector(targetLoc.x + dx * s, targetLoc.y + dy * s, targetLoc.z)
end

-- ============================================================================
-- Shared Team-Focus Rally Registry (Valve FUN_182c2b060 / FUN_182c38b10)
-- ============================================================================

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
	if targetPid == nil or targetPid < 0 then return end
	local tf = TEAM_FOCUS[team]
	if tf ~= nil then tf[targetPid] = nil end
end

local function RegisterTeamFocus(bot, target, now)
	if bot == nil or bot:IsNull() or target == nil or target:IsNull() then return end
	local team, botPid, tPid = GetTeam(), bot:GetPlayerID(), target:GetPlayerID()
	if botPid == nil or botPid < 0 or tPid == nil or tPid < 0 then return end
	local prevMap = CALLER_TARGET[team]
	if prevMap == nil then prevMap = {}; CALLER_TARGET[team] = prevMap end
	local prevTargetPid = prevMap[botPid]
	local tf = TEAM_FOCUS[team]
	if tf == nil then tf = {}; TEAM_FOCUS[team] = tf end
	if prevTargetPid ~= nil and prevTargetPid ~= tPid and tf[prevTargetPid] ~= nil then
		tf[prevTargetPid][botPid] = nil
	end
	local bucket = tf[tPid]
	if bucket == nil then bucket = {}; tf[tPid] = bucket end
	bucket[botPid] = { expire = now + 8.0, unit = bot }
	prevMap[botPid] = tPid
end

local function CountTeamFocusCallers(bot, target, ctx)
	local team, botPid, tPid = GetTeam(), bot:GetPlayerID(), target:GetPlayerID()
	local counted, count = {}, 0
	local tf = TEAM_FOCUS[team]
	if tf ~= nil and tPid ~= nil and tPid >= 0 and tf[tPid] ~= nil then
		local bucket = tf[tPid]
		for cPid, entry in pairs(bucket) do
			if entry.expire <= ctx.now or entry.unit == nil or entry.unit:IsNull() or not entry.unit:IsAlive() then
				bucket[cPid] = nil
			elseif cPid ~= botPid and SafeDist(entry.unit, target) <= 2200 then
				counted[cPid] = true
				count = count + 1
			end
		end
	end
	-- Also count allies actively in ROAM / TEAM_ROAM / DEFEND_ALLY targeting this enemy (NOT BOT_MODE_ATTACK, already scored via focusing)
	-- During laning, only rally-boost on genuinely killable (<52% HP) or disabled targets to prevent Lv1-4 chain-dives
	if ctx.bLaning and J.GetHP(target) >= 0.52 and not (target:IsStunned() or target:IsHexed() or target:IsRooted()) then
		return count
	end
	for i = 1, #ctx.alliesWithin2000 do
		local a = ctx.alliesWithin2000[i]
		if a ~= bot then
			local aPid = a:GetPlayerID()
			if (aPid == nil or not counted[aPid]) and SafeDist(a, target) <= 2200
			and IsRallyMode(SafeActiveMode(a)) and SafeTarget(a) == target then
				if aPid ~= nil then counted[aPid] = true end
				count = count + 1
			end
		end
	end
	return count
end

-- ============================================================================
-- Target Eligibility & Tower Safety (Attack_v15 + 7.42 Guards)
-- ============================================================================

local function SetSelectedTarget(state, enemy, isFog, isBanishWait)
	if enemy ~= nil and not enemy:IsNull() then
		state.targetUnit, state.targetId = enemy, (enemy:GetPlayerID() or -1)
		local loc = SafeGetLoc(enemy)
		if loc ~= nil then state.lastKnownLoc = loc end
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
	local coveringTowers, coveringHighTier, firstTower = 0, false, nil
	for i = 1, #ctx.enemyTowersAll do
		local tw = ctx.enemyTowersAll[i]
		if J.IsValidBuilding(tw) and GetUnitToLocationDistance(tw, attackPos) <= 860 then
			coveringTowers = coveringTowers + 1
			if firstTower == nil then firstTower = tw end
			local n = tw:GetUnitName() or ''
			if string.find(n, 'tower3') or string.find(n, 'tower4') then coveringHighTier = true end
		end
	end
	if coveringTowers == 0 then return false end

	if ctx.botName == 'npc_dota_hero_dark_willow' and coveringTowers == 1 then
		if bot:HasModifier('modifier_dark_willow_shadow_realm_buff')
		and J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff') > 0.75 then return false end
		if not coveringHighTier and ctx.botHP > 0.55 and J.GetHP(target) < 0.75 and bot:GetMana() >= 200 then
			local sr, bd = bot:GetAbilityByName('dark_willow_shadow_realm'), bot:GetAbilityByName('dark_willow_bedlam')
			if sr ~= nil and sr:IsFullyCastable() and bd ~= nil and bd:IsFullyCastable() then return false end
		end
	end

	local tHp = J.GetHP(target)
	-- Hard-reject double-tower (T4) and T3/T4 highground dives unless guaranteed execute
	if coveringTowers >= 2 then return not (tHp < 0.12 and ctx.botHP > 0.70 and SafeDist(bot, target) <= ctx.botAttackRange) end
	if coveringHighTier then return not (tHp < 0.20 and ctx.botHP > 0.55 and SafeDist(bot, target) <= ctx.botAttackRange + 80) end
	-- Single outer tower (T1/T2): hard-reject early-laning (<Lv6) untanked dives (1v1 AND 2v2! alliesWithin2000 includes self!)
	if ctx.bLaning and ctx.botLevel < 6 and #ctx.alliesWithin2000 <= 2 and tHp >= 0.28 then
		if firstTower ~= nil and (Strategy.HasAlliedMeleeCreepTankingTower(bot, firstTower) or Strategy.CanTankTowerDamage(bot, firstTower)) then
			return false
		end
		return true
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

	-- Valve Attack_v15 distance & team-awareness gate (tight 1150u laning leash for <Lv6 healthy targets)
	local dist = SafeDist(bot, enemy)
	if dist > 2000 then return false end
	if ctx.bLaning and ctx.botLevel < 6 and eHp > 0.30 and dist > 1150 then return false end
	if dist <= (ctx.bLaning and 1500 or 2000) then return true end
	if ctx.teamFightLoc ~= nil and SafeDistLoc(enemy, ctx.teamFightLoc) <= 1600 then return true end
	for i = 1, #ctx.alliesWithin2000 do
		local a = ctx.alliesWithin2000[i]
		if a ~= bot and (SafeTarget(a) == enemy or a:GetAttackTarget() == enemy) then return true end
	end
	return false
end

-- ============================================================================
-- Valve C++ Attack_v16_Exact Multi-Ally TTK & Tactical Scoring
-- ============================================================================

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
				local tanked = Strategy.HasAlliedMeleeCreepTankingTower(bot, tw) or Strategy.CanTankTowerDamage(bot, tw)
				cellDanger = cellDanger + towerW * (tanked and 1.0 or 3.0)
			end
			if GetUnitToLocationDistance(tw, midPos) <= 820 and not Strategy.HasAlliedMeleeCreepTankingTower(bot, tw) then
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

-- Incoming enemy damage/stun/slow onto bot (Valve Attack_v16 L252-422: ALL nearby creeps @1.0x in laning!)
local function EvaluateIncomingThreats(bot, target, attackPos, ctx)
	local dmg10s, eStun, eSlow = 0.0, 0.0, 0.0
	local unaggroCreepW = ctx.bLaning and 1.0 or 0.40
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
	for i = 1, #ctx.enemyHeroes do
		local e = ctx.enemyHeroes[i]
		local dBot = SafeDist(e, bot)
		if dBot <= 1200 or SafeDist(e, target) <= 1000 then
			local eRange = (e.GetAttackRange and e:GetAttackRange()) or 300
			local w = Remap(dBot, eRange + 300.0, eRange + 600.0, 1.0, 0.5)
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
			elseif aMode == BOT_MODE_ATTACK then commitW = 0.7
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

	-- Behind-game ISOLATED Pos 1/2 carry dodge (NEVER dodge grouped 3+/5v5 fights!)
	if ctx.behindCarryBase then
		local areaFight = Strategy.EvaluateAreaFight(targetLoc, 1400, bot)
		if areaFight.allyCount <= 2 then
			local freeKill = (J.GetHP(target) < 0.25 and ctx.botHP > 0.32 and areaFight.enemyCount <= areaFight.allyCount)
			if not freeKill and (areaFight.suicide or areaFight.ratio < 1.05) then return 0.0 end
		end
	end

	local dmgMask, bMagicImm, bAtkImm = GetDamageTypeMask(target)
	local cappedHP = math.min(math.max(1.0, target:GetHealth() or 100), 1500.0)
	local attackPos = ComputeAttackStandPos(ctx.botLocation, targetLoc, ctx.botRawRange)
	local enemyDmg10s, enemyStun, enemySlow = EvaluateIncomingThreats(bot, target, attackPos, ctx)
	local teamDmg10s, teamStun, teamSlow, focusing, committed, allyCount, engaged =
		EvaluateTeamOffense(bot, target, dmgMask, bMagicImm, bAtkImm, ctx)

	local enemyDps = math.max(1.0, enemyDmg10s / 10.0)
	-- Protect grouped (3+/5v5) backline supports (e.g. CM/Lion ~850 HP) from killScore collapse while keeping low-HP retreat safe
	local effBotHP = ctx.botHP_abs
	if allyCount >= 3 then
		effBotHP = math.max(effBotHP, 1100.0 * math.min(1.0, ctx.botHP / 0.55))
	end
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
	if target:IsChanneling() and (ctx.myStun > 0.0 or ctx.myHasSilence) then mult = mult + 0.5 end

	mult = mult + Remap(enemyStun / allyCount, 0.0, 5.0, 0.0, -0.3)
		+ Remap(enemySlow / allyCount, 0.0, 5.0, 0.0, -0.15) + Remap(focusing, 0.0, 2.0, 0.0, 0.4)
	if not ctx.myHasInvis and not ctx.myHasBlink then
		mult = mult + Remap(dist, ctx.botRawRange + 300.0, ctx.botRawRange + 600.0, 0.0, -0.4)
	end
	if ctx.currentTarget == target then
		if ctx.activeMode == BOT_MODE_ATTACK then mult = mult + 0.1
		elseif IsRallyMode(ctx.activeMode) then mult = mult + 0.6 end
	end

	local eName = target:GetUnitName() or ''
	if ctx.bLaning then
		if J.IsCore(target) then mult = mult + 0.05 end
	else
		mult = mult + (HIGH_PRIORITY_BONUS[eName] or (J.IsCore(target) and 0.05 or 0.0))
		if LOW_PRIORITY_TANKS[eName] and #ctx.enemyHeroes >= 2 then mult = mult - 0.12 end
	end
	if IsPushTowerMode(ctx.activeMode) and ctx.frontEnemyTower ~= nil and SafeDist(bot, ctx.frontEnemyTower) < 1000 then mult = mult - 0.2 end
	if ctx.bLaning and ctx.isHardLane and allyCount <= #ctx.enemyHeroes then mult = mult - 0.2 end
	if committed >= 1 then mult = mult + 0.4 end
	if IsDefendTowerMode(ctx.activeMode) and ctx.frontAllyTower ~= nil and SafeDist(bot, ctx.frontAllyTower) < 1200 then mult = mult + 0.3 end
	if ctx.bLaning and not ctx.myHasInvis then mult = mult - 0.2 end
	-- Valve FUN_182c38b10 shared 8s team-focus rally (+1.0..+1.5, plus +0.5 in 3+/5v5 teamfight -> +1.5..+2.0)
	local focusCallers = CountTeamFocusCallers(bot, target, ctx)
	local tHp = J.GetHP(target)
	if focusCallers >= 1 then
		mult = mult + Remap(focusCallers, 1.0, 3.0, 1.0, 1.5)
		if ctx.teamFightLoc ~= nil and allyCount >= 3 then mult = mult + 0.5 end
	elseif not ctx.bLaning and engaged >= 1 then
		mult = mult + Remap(engaged, 1.0, 3.0, 0.45, 0.95)
	end
	if targetStunned then mult = mult + 0.75 end

	-- Valve Attack_v16 epilogue * aggroScale (1.0 on Unfair; early-lane full-HP anti-chase & low-HP taper)
	local aggroScale = 1.0
	if ctx.bLaning then
		aggroScale = Remap(ctx.botHP, 0.25, 0.55, 0.45, 1.0)
		if tHp > 0.72 and not targetStunned and not target:IsChanneling()
		and allyCount <= #ctx.enemyHeroes and ctx.botLevel < 5 then
			aggroScale = aggroScale * 0.70
		end
	end
	return killScore * ClampNum(mult, 0.0, 3.0) * aggroScale
end

-- ============================================================================
-- Context Builder & Secondary Desire Helpers
-- ============================================================================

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
		and (a == bot or SafeDist(bot, a) <= 2000) then
			alliesWithin2000[#alliesWithin2000 + 1] = a
		end
	end
	if #alliesWithin2000 == 0 then alliesWithin2000[1] = bot end

	local enemyHeroes, allEnemies = {}, GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
	for i = 1, #allEnemies do
		local e = allEnemies[i]
		if J.IsValidHero(e) and e:CanBeSeen() and not J.IsSuspiciousIllusion(e) and SafeDist(bot, e) <= 2200 then
			enemyHeroes[#enemyHeroes + 1] = e
		end
	end

	local enemyTowersNear, enemyTowersAll, seenTw = bot:GetNearbyTowers(1600, true) or {}, {}, {}
	for i = 1, #enemyTowersNear do
		local tw = enemyTowersNear[i]
		if J.IsValidBuilding(tw) then seenTw[tw] = true; enemyTowersAll[#enemyTowersAll + 1] = tw end
	end
	for i = 1, #TOWER_HIGH_TIER_SLOTS do
		local tw = GetTower(enemyTeam, TOWER_HIGH_TIER_SLOTS[i])
		if tw ~= nil and not seenTw[tw] and J.IsValidBuilding(tw) then enemyTowersAll[#enemyTowersAll + 1] = tw end
	end

	local enemyLaneCreeps, bHeavyCreepAggro = bot:GetNearbyLaneCreeps(1000, true) or {}, false
	if bLaning then
		local dmg5s = 0.0
		for i = 1, #enemyLaneCreeps do
			local c = enemyLaneCreeps[i]
			if J.IsValid(c) and c:GetAttackTarget() == bot and SafeDist(bot, c) <= 600 then
				dmg5s = dmg5s + (bot:GetActualIncomingDamage((c:GetAttackDamage() or 22) * (c:GetAttackSpeed() or 1.0) * 5.0, DAMAGE_TYPE_PHYSICAL) - (bot:GetHealthRegen() or 0) * 5.0)
			end
		end
		bHeavyCreepAggro = (dmg5s / ((bot:GetHealth() or 100) + 1.0)) >= 0.25
	end

	return {
		now = DotaTime(), botName = bot:GetUnitName() or '', botLocation = bot:GetLocation(),
		botRawRange = rawRange, botAttackRange = rawRange + boundRad,
		botHP = J.GetHP(bot), botHP_abs = math.max(1.0, bot:GetHealth() or 100),
		botLevel = (bot.GetLevel and bot:GetLevel()) or 1,
		botMS = math.max(220.0, bot:GetCurrentMovementSpeed() or 300),
		activeMode = activeMode, currentTarget = SafeTarget(bot) or state.targetUnit,
		isHardLane = (myTeam == TEAM_RADIANT and assignedLane == LANE_TOP) or (myTeam ~= TEAM_RADIANT and assignedLane == LANE_BOT),
		bLaning = bLaning, bCore = J.IsCore(bot), bHeavyLaneCreepAggro = bHeavyCreepAggro,
		behindCarryBase = Strategy.IsTeamBehind() and J.GetPosition(bot) <= 2
			and not Strategy.IsAssignedDefender(bot) and J.Utils.CountEnemyHeroesOnHighGround(myTeam) == 0,
		tankiness = ComputeBotTankiness(bot),
		myStun = SafeCCDur(bot, 'GetStunDuration', STUN_ITEMS),
		mySlow = SafeCCDur(bot, 'GetSlowDuration', SLOW_ITEMS),
		myHasBlink = SafeHasBlink(bot), myHasSilence = SafeHasSilence(bot),
		myHasInvis = SafeHasInvis(bot), hasBreak = HasBreakAvailable(bot),
		teamFightLoc = J.GetTeamFightLocation(bot), enemyFountain = J.GetEnemyFountain(),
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

-- Short 2.5s fog-of-war chase on wounded enemy stepping into trees
local function TryFogChaseDesire(bot, state, ctx)
	if ctx.bLaning or state.targetUnit == nil or state.targetUnit:IsNull() or state.targetUnit:CanBeSeen()
	or state.targetId < 0 or state.lastKnownLoc == nil or ctx.botHP <= 0.45 or not IsHeroAlive(state.targetId) then return nil end
	local localFight = Strategy.EvaluateLocalFight(bot, 1500)
	if localFight.suicide or (ctx.behindCarryBase and localFight.allyCount <= 2) then return nil end

	local info = GetHeroLastSeenInfo(state.targetId)
	local dInfo = info and info[1] or nil
	if dInfo ~= nil and dInfo.location ~= nil and dInfo.time_since_seen > 0.25 and dInfo.time_since_seen < 2.5
	and J.GetDistance(dInfo.location, state.lastKnownLoc) <= 1000
	and GetUnitToLocationDistance(bot, dInfo.location) <= 1300
	and (ctx.enemyFountain == nil or J.GetDistance(dInfo.location, ctx.enemyFountain) > 1400) then
		state.fogChase, state.banishWait, state.lastKnownLoc = true, false, dInfo.location
		return 0.74
	end
	return nil
end

-- ============================================================================
-- Mode Callbacks: GetDesire (Attack_v9), OnStart (v2), OnEnd (v3), Think (v4)
-- ============================================================================

function M.CreateState()
	return {
		targetUnit = nil, targetId = -1, lastKnownLoc = nil, fogChase = false, banishWait = false,
		allowRally = false, lastScore = 0.0, chaseStartTime = -100, lastHitTime = {}, lastTargetHp = {},
	}
end

function M.OnStart(bot, state)
	if bot == nil or bot:IsNull() then return end
	local now = DotaTime()
	state.chaseStartTime = now
	if state.targetUnit ~= nil and not state.targetUnit:IsNull() and state.targetUnit:IsAlive() then
		bot:SetTarget(state.targetUnit)
		if state.allowRally then RegisterTeamFocus(bot, state.targetUnit, now) end
		local loc = SafeGetLoc(state.targetUnit)
		if loc ~= nil then state.lastKnownLoc = loc end
		local pid = state.targetUnit:GetPlayerID()
		if pid ~= nil and pid >= 0 then state.lastHitTime[pid] = now end
	end
end

function M.OnEnd(bot, state)
	ClearTeamFocusByCaller(bot)
	SetSelectedTarget(state, nil, false, false)
	state.allowRally, state.lastScore = false, 0.0
	if bot ~= nil and not bot:IsNull() then bot:SetTarget(nil) end
end

function M.GetDesire(bot, state)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion()
	or bot:IsInvulnerable() or bot:HasModifier('modifier_fountain_fury_swipes_damage_increase') then
		ClearTeamFocusByCaller(bot)
		SetSelectedTarget(state, nil, false, false)
		return BOT_MODE_DESIRE_NONE
	end
	if state.targetUnit ~= nil and (state.targetUnit:IsNull() or not state.targetUnit:IsAlive()) then
		bot.lastKillTime = DotaTime()
		ClearTeamFocusOnTarget(GetTeam(), state.targetId)
		ClearTeamFocusByCaller(bot)
		SetSelectedTarget(state, nil, false, false)
	end
	if Strategy.GetTormentorLockLevel() == 'hard' then
		ClearTeamFocusByCaller(bot)
		SetSelectedTarget(state, nil, false, false)
		return BOT_MODE_DESIRE_NONE
	end

	local ctx = BuildFrameContext(bot, state)
	UpdateChaseHitTracker(bot, state, ctx)
	local canRally = ShouldRegisterTeamFocus(ctx)
	local specialDesire = TryHeroSpecialDesire(bot, state, ctx)
	if specialDesire ~= nil then
		state.allowRally = canRally
		if state.targetUnit ~= nil then
			bot:SetTarget(state.targetUnit)
			if canRally then RegisterTeamFocus(bot, state.targetUnit, ctx.now) end
		end
		return specialDesire
	end

	-- Valve Attack_v9_Exact mode-dependent commit threshold & desire range (0x10 = BOT_MODE_TEAM_ROAM)
	local bStealth = (bot.IsInvisible ~= nil and bot:IsInvisible())
	local threshold, maxScore
	if ctx.activeMode == BOT_MODE_ATTACK or IsRallyMode(ctx.activeMode) then
		threshold, maxScore = bStealth and 0.4 or 0.5, 3.0
	elseif ctx.activeMode == BOT_MODE_RETREAT then
		threshold, maxScore = bStealth and 1.5 or 2.0, 3.0
	else
		threshold, maxScore = bStealth and 0.6 or 1.0, 2.0
	end

	if bot:HasModifier('modifier_aegis_reincarnation') or bot:HasModifier('modifier_abaddon_borrowed_time')
	or bot:HasModifier('modifier_dazzle_shallow_grave') or bot:HasModifier('modifier_oracle_false_promise_timer') then
		local atkAllies = 0
		for i = 1, #ctx.alliesWithin2000 do
			local a = ctx.alliesWithin2000[i]
			if a ~= bot and SafeDist(bot, a) <= 1200 and SafeActiveMode(a) == BOT_MODE_ATTACK then atkAllies = atkAllies + 1 end
		end
		if atkAllies >= 2 then threshold = 0.0 end
	end

	local bestTarget, bestScore = nil, 0.0
	for i = 1, #ctx.enemyHeroes do
		local e = ctx.enemyHeroes[i]
		if IsValidCombatEnemy(bot, e, ctx, false, false) then
			local sc = ScoreTarget(bot, e, state, ctx)
			if sc >= threshold and sc > bestScore then bestScore, bestTarget = sc, e end
		end
	end
	if bestTarget ~= nil and ctx.bHeavyLaneCreepAggro and bestScore < 1.85 and J.GetHP(bestTarget) >= 0.22 then
		bestTarget, bestScore = nil, 0.0
	end

	if bestTarget ~= nil then
		state.lastScore, state.allowRally = bestScore, canRally
		SetSelectedTarget(state, bestTarget, false, false)
		local desire = Remap(bestScore, threshold, maxScore, 0.50, 0.95)
		if ctx.activeMode == BOT_MODE_ATTACK and (bot:IsUsingAbility() or bot:IsChanneling() or J.GetHP(bestTarget) < 0.30) then
			desire = math.max(desire, 0.75)
		end
		if desire >= 0.50 then
			bot:SetTarget(bestTarget)
			if canRally then RegisterTeamFocus(bot, bestTarget, ctx.now) end
		end
		return desire
	end

	if ctx.activeMode == BOT_MODE_ATTACK and ctx.botHP > 0.35 then
		for i = 1, #ctx.enemyHeroes do
			if IsValidCombatEnemy(bot, ctx.enemyHeroes[i], ctx, true, true) then
				SetSelectedTarget(state, ctx.enemyHeroes[i], false, true)
				return 0.62
			end
		end
	end

	local fogDesire = TryFogChaseDesire(bot, state, ctx)
	if fogDesire ~= nil then return fogDesire end

	ClearTeamFocusByCaller(bot)
	state.fogChase, state.banishWait, state.lastScore = false, false, 0.0
	return BOT_MODE_DESIRE_NONE
end

-- Attack_v14: smart chase/intercept prediction
local function GetChaseInterceptLoc(target, state)
	local tLoc = SafeGetLoc(target)
	if tLoc == nil then return state.lastKnownLoc end
	if state.lastKnownLoc ~= nil and J.GetDistance(tLoc, state.lastKnownLoc) < 200 then return tLoc end
	local predLoc = (target.GetExtrapolatedLocation and target:GetExtrapolatedLocation(0.25)) or tLoc
	return (predLoc ~= nil and IsLocationPassable(predLoc)) and predLoc or tLoc
end

function M.Think(bot, state)
	if bot == nil or bot:IsNull() or not bot:IsAlive() or J.CanNotUseActionExceptQueue(bot) then return end
	local ctx = BuildFrameContext(bot, state)

	-- Bex & Bogg Engorge delivery toward nearest ally / allied tower / ancient
	if ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_engorge') then
		local bestLoc, bestDist = nil, 1e9
		for i = 1, #ctx.alliesWithin2000 do
			local a = ctx.alliesWithin2000[i]
			if a ~= bot then
				local d = SafeDist(bot, a)
				if d < bestDist then bestDist, bestLoc = d, SafeGetLoc(a) end
			end
		end
		if bestLoc == nil then
			local allyTws = bot:GetNearbyTowers(1600, false) or {}
			for i = 1, #allyTws do if J.IsValidBuilding(allyTws[i]) then bestLoc = allyTws[i]:GetLocation() break end end
		end
		bot:Action_MoveToLocation(bestLoc or GetAncient(GetTeam()):GetLocation())
		return
	end

	-- Break Pugna Life Drain / Razor Static Link tether (unless target is 1-hit kill)
	if bot:HasModifier('modifier_pugna_life_drain') or bot:HasModifier('modifier_razor_static_link_debuff') then
		local isPugna = bot:HasModifier('modifier_pugna_life_drain')
		for i = 1, #ctx.enemyHeroes do
			local e = ctx.enemyHeroes[i]
			local n, eLoc = (e:GetUnitName() or ''), SafeGetLoc(e)
			local match = isPugna and (n == 'npc_dota_hero_pugna' or n == 'npc_dota_hero_rubick') or (n == 'npc_dota_hero_razor')
			if match and eLoc ~= nil and SafeDist(bot, e) <= 750 and J.GetHP(e) >= 0.15 then
				bot:Action_MoveToLocation(J.VectorAway(ctx.botLocation, eLoc, 800))
				return
			end
		end
	end

	-- Drop untanked enemy tower aggro unless untargetable or finishing immediate 1-hit kill
	local untargetable = (ctx.botName == 'npc_dota_hero_dark_willow'
		and bot:HasModifier('modifier_dark_willow_shadow_realm_buff')
		and J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff') > 0.75)
		or (ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_howling_mass') and ctx.botHP > 0.45)

	if not untargetable then
		local immKill = state.targetUnit ~= nil and not state.targetUnit:IsNull() and state.targetUnit:IsAlive()
			and state.targetUnit:CanBeSeen() and J.GetHP(state.targetUnit) < 0.18 and SafeDist(bot, state.targetUnit) <= ctx.botAttackRange
		if not immKill then
			for i = 1, #ctx.enemyTowersNear do
				local tw = ctx.enemyTowersNear[i]
				if J.IsValidBuilding(tw) and tw:GetAttackTarget() == bot and not Strategy.CanTankTowerDamage(bot, tw) then
					bot:Action_MoveToLocation(J.VectorAway(ctx.botLocation, tw:GetLocation(), 950))
					return
				end
			end
		end
	end

	if state.fogChase and state.lastKnownLoc ~= nil then bot:Action_MoveToLocation(state.lastKnownLoc); return end

	-- Resolve active target (prefer GetDesire selection, else re-pick via ScoreTarget)
	local target = nil
	if state.targetUnit ~= nil then
		if state.banishWait and IsValidCombatEnemy(bot, state.targetUnit, ctx, true, true) then target = state.targetUnit
		elseif IsValidCombatEnemy(bot, state.targetUnit, ctx, false, false) then target = state.targetUnit end
	end
	if target == nil then
		local bestScore = -1.0
		for i = 1, #ctx.enemyHeroes do
			local e = ctx.enemyHeroes[i]
			if IsValidCombatEnemy(bot, e, ctx, false, false) then
				local sc = ScoreTarget(bot, e, state, ctx)
				if sc > bestScore then bestScore, target = sc, e end
			end
		end
	end
	if target == nil then return end

	local isBanished = target:IsInvulnerable()
	SetSelectedTarget(state, target, false, isBanished)
	-- CRITICAL: always set bot:SetTarget(target); only rally TEAM_FOCUS from rally modes or non-laning 3+/5v5 fights
	bot:SetTarget(target)
	local canRally = ShouldRegisterTeamFocus(ctx)
	state.allowRally = canRally
	if canRally then RegisterTeamFocus(bot, target, ctx.now) end

	if isBanished then
		local bLoc = SafeGetLoc(target)
		if bLoc ~= nil then bot:Action_MoveToLocation(bLoc) end
		return
	end
	if J.ShouldDarkWillowHoldShadowRealmAttack(bot, target) or (ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_howling_mass')) then
		bot:Action_MoveToLocation((target.GetExtrapolatedLocation and target:GetExtrapolatedLocation(0.25)) or target:GetLocation())
		return
	end
	if ctx.botName == 'npc_dota_hero_bex' and bot:HasModifier('modifier_bex_shriek') then
		bot:Action_MoveToLocation(target:GetLocation())
		return
	end

	if SafeDist(bot, target) <= ctx.botAttackRange then
		local orbLoc = J.GetOrbWalkChaseLocation(bot, target)
		if orbLoc ~= nil then bot:Action_MoveToLocation(orbLoc)
		elseif not (bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == target) then
			bot:Action_AttackUnit(target, not (ctx.botName == 'npc_dota_hero_dark_willow' and bot:HasScepter()))
		end
	else
		local moveLoc = GetChaseInterceptLoc(target, state)
		if moveLoc == nil then return end
		if not untargetable and J.GetHP(target) >= 0.20 then
			for i = 1, #ctx.enemyTowersAll do
				local tw = ctx.enemyTowersAll[i]
				if J.IsValidBuilding(tw) and GetUnitToLocationDistance(tw, moveLoc) <= 840 then
					local twName = tw:GetUnitName() or ''
					local block = string.find(twName, 'tower3') or string.find(twName, 'tower4')
						or (ctx.bLaning and ctx.botLevel < 6 and #ctx.alliesWithin2000 <= 2 and J.GetHP(target) >= 0.28)
					if block and not Strategy.HasAlliedMeleeCreepTankingTower(bot, tw) and not Strategy.CanTankTowerDamage(bot, tw) then
						bot:Action_MoveToLocation(J.VectorAway(ctx.botLocation, tw:GetLocation(), 900))
						return
					end
				end
			end
		end
		bot:Action_MoveToLocation(moveLoc)
	end
end

return M
