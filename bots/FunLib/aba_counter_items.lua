-- ============================================================================
-- aba_counter_items.lua
-- Enemy-Lineup Dynamic Counter-Item Adaptation & Alchemist Aghanim's Scepter
-- Gifting Priority Engine (Patch 7.42).
--
-- Evaluates all 5 enemy heroes across 6 threat dimensions:
--   1. hardDisableScore  -> BKB timing (promote earlier vs heavy stun/hex/root)
--   2. magicBurstCount   -> Pipe / Mage Slayer / Glimmer Cape / BKB
--   3. physCarryCount    -> Assault Cuirass / Shiva's Guard / Crimson Guard
--   4. evasionCount      -> Monkey King Bar (for right-click cores)
--   5. regenHealCount    -> Shiva's Guard / Spirit Vessel
--   6. passiveBreakCount -> Silver Edge (vs Bristleback/Huskar/PA/Spectre/DK/etc.)
--
-- Guarantees zero duplicates, zero double-boots, team aura de-duplication
-- (Pipe / Crimson / Assault / Shiva / Vessel), and preserves each hero's
-- signature first core item & starting laning items.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Item = require(GetScriptDirectory() .. '/FunLib/aba_item')
local HeroRolesModule = require(GetScriptDirectory() .. '/FunLib/aba_hero_roles_map')
local HeroRolesMap = (HeroRolesModule and HeroRolesModule.HeroRolesMap) or {}

local CI = {}

-- Per-team shared cache of claimed unique team counter auras so 5 bots don't all buy Pipe/Assault/Shiva
local TeamAuraClaims = {} -- [itemName] = playerID

-- ----------------------------------------------------------------------------
-- Curated 7.42 Threat Classification Tables
-- ----------------------------------------------------------------------------
-- Weighted hard-disable threat (stuns / hexes / roots / long lockdown that mandate BKB).
-- Pure soft-silences (e.g. Drow Ranger Gust) receive low weight (0.4) since heroes like
-- Alchemist under Chemical Rage shrug off silence alone.
local HARD_DISABLE_WEIGHT = {
	-- Heavy multi-disable / chain-CC threats (1.5)
	npc_dota_hero_lion               = 1.5,
	npc_dota_hero_shadow_shaman      = 1.5,
	npc_dota_hero_bane               = 1.5,
	npc_dota_hero_earthshaker        = 1.5,
	npc_dota_hero_enigma             = 1.5,
	npc_dota_hero_magnataur          = 1.5,
	npc_dota_hero_tidehunter         = 1.5,
	npc_dota_hero_faceless_void      = 1.5,
	npc_dota_hero_sand_king          = 1.5,
	npc_dota_hero_primal_beast       = 1.5,
	npc_dota_hero_doom_bringer       = 1.5,
	npc_dota_hero_batrider           = 1.5,
	npc_dota_hero_beastmaster        = 1.5,
	npc_dota_hero_disruptor          = 1.4,
	npc_dota_hero_puck               = 1.3,
	npc_dota_hero_storm_spirit       = 1.3,
	npc_dota_hero_axe                = 1.3,
	npc_dota_hero_legion_commander   = 1.3,
	npc_dota_hero_winter_wyvern      = 1.3,
	npc_dota_hero_naga_siren         = 1.2,
	-- Reliable single-target / AoE hard disable (1.0)
	npc_dota_hero_rubick             = 1.0,
	npc_dota_hero_centaur            = 1.0,
	npc_dota_hero_slardar            = 1.0,
	npc_dota_hero_sven               = 1.0,
	npc_dota_hero_skeleton_king      = 1.0,
	npc_dota_hero_dragon_knight      = 1.0,
	npc_dota_hero_nyx_assassin       = 1.0,
	npc_dota_hero_pudge              = 1.0,
	npc_dota_hero_tiny               = 1.0,
	npc_dota_hero_tusk               = 1.0,
	npc_dota_hero_chaos_knight       = 1.0,
	npc_dota_hero_spirit_breaker     = 1.0,
	npc_dota_hero_ogre_magi          = 1.0,
	npc_dota_hero_vengefulspirit     = 1.0,
	npc_dota_hero_crystal_maiden     = 1.0,
	npc_dota_hero_jakiro             = 1.0,
	npc_dota_hero_lina               = 1.0,
	npc_dota_hero_leshrac            = 1.0,
	npc_dota_hero_invoker            = 1.2,
	npc_dota_hero_dark_willow        = 1.2,
	npc_dota_hero_hoodwink           = 1.0,
	npc_dota_hero_marci              = 1.0,
	npc_dota_hero_mars               = 1.2,
	npc_dota_hero_kunkka             = 1.1,
	npc_dota_hero_elder_titan        = 0.9,
	npc_dota_hero_earth_spirit       = 1.0,
	npc_dota_hero_ember_spirit       = 0.9,
	npc_dota_hero_void_spirit        = 1.0,
	npc_dota_hero_witch_doctor       = 1.0,
	npc_dota_hero_warlock            = 1.1,
	npc_dota_hero_treant             = 1.1,
	npc_dota_hero_underlord          = 0.9,
	npc_dota_hero_abyssal_underlord  = 0.9,
	npc_dota_hero_alchemist          = 1.0,
	npc_dota_hero_clockwerk          = 1.0,
	npc_dota_hero_rattletrap         = 1.0,
	npc_dota_hero_snapfire           = 0.9,
	npc_dota_hero_pangolier          = 1.1,
	npc_dota_hero_grimstroke         = 1.0,
	npc_dota_hero_silencer           = 1.0,
	npc_dota_hero_skywrath_mage      = 0.7,
	npc_dota_hero_ringmaster         = 1.1,
	npc_dota_hero_bex                = 1.2,
	-- Soft / conditional silence or slow (low BKB pressure alone)
	npc_dota_hero_drow_ranger        = 0.4,
	npc_dota_hero_death_prophet      = 0.6,
	npc_dota_hero_night_stalker      = 0.9,
	npc_dota_hero_riki               = 0.7,
	npc_dota_hero_bloodseeker        = 0.7,
}

local MAGIC_BURST_HEROES = {
	npc_dota_hero_zuus               = true,
	npc_dota_hero_leshrac            = true,
	npc_dota_hero_lina               = true,
	npc_dota_hero_queenofpain        = true,
	npc_dota_hero_invoker            = true,
	npc_dota_hero_tinker             = true,
	npc_dota_hero_skywrath_mage      = true,
	npc_dota_hero_storm_spirit       = true,
	npc_dota_hero_ember_spirit       = true,
	npc_dota_hero_void_spirit        = true,
	npc_dota_hero_venomancer         = true,
	npc_dota_hero_necrolyte          = true,
	npc_dota_hero_death_prophet      = true,
	npc_dota_hero_jakiro             = true,
	npc_dota_hero_sand_king          = true,
	npc_dota_hero_phoenix            = true,
	npc_dota_hero_pugna              = true,
	npc_dota_hero_disruptor          = true,
	npc_dota_hero_dark_willow        = true,
	npc_dota_hero_primal_beast       = true,
	npc_dota_hero_earthshaker        = true,
	npc_dota_hero_muerta             = true,
	npc_dota_hero_razor              = true,
	npc_dota_hero_luna               = true,
	npc_dota_hero_shredder           = true,
	npc_dota_hero_nevermore          = true,
	npc_dota_hero_lich               = true,
	npc_dota_hero_lion               = true,
	npc_dota_hero_crystal_maiden     = true,
	npc_dota_hero_ancient_apparition = true,
	npc_dota_hero_viper              = true,
	npc_dota_hero_gyrocopter         = true,
	npc_dota_hero_puck               = true,
	npc_dota_hero_obsidian_destroyer = true,
	npc_dota_hero_batrider           = true,
	npc_dota_hero_nyx_assassin       = true,
	npc_dota_hero_techies            = true,
	npc_dota_hero_snapfire           = true,
	npc_dota_hero_bex                = true,
}

local PHYS_CARRY_HEROES = {
	npc_dota_hero_drow_ranger        = true,
	npc_dota_hero_phantom_assassin   = true,
	npc_dota_hero_sven               = true,
	npc_dota_hero_juggernaut         = true,
	npc_dota_hero_terrorblade        = true,
	npc_dota_hero_slardar            = true,
	npc_dota_hero_templar_assassin   = true,
	npc_dota_hero_weaver             = true,
	npc_dota_hero_clinkz             = true,
	npc_dota_hero_sniper             = true,
	npc_dota_hero_luna               = true,
	npc_dota_hero_medusa             = true,
	npc_dota_hero_troll_warlord      = true,
	npc_dota_hero_ursa               = true,
	npc_dota_hero_skeleton_king      = true,
	npc_dota_hero_kez                = true,
	npc_dota_hero_marci              = true,
	npc_dota_hero_life_stealer       = true,
	npc_dota_hero_faceless_void      = true,
	npc_dota_hero_lycan              = true,
	npc_dota_hero_morphling          = true,
	npc_dota_hero_phantom_lancer     = true,
	npc_dota_hero_naga_siren         = true,
	npc_dota_hero_chaos_knight       = true,
	npc_dota_hero_antimage           = true,
	npc_dota_hero_slark              = true,
	npc_dota_hero_monkey_king        = true,
	npc_dota_hero_windrunner         = true,
	npc_dota_hero_lone_druid         = true,
	npc_dota_hero_meepo              = true,
	npc_dota_hero_broodmother        = true,
	npc_dota_hero_legion_commander   = true,
	npc_dota_hero_riki               = true,
	npc_dota_hero_bloodseeker        = true,
	npc_dota_hero_alchemist          = true,
	npc_dota_hero_nevermore          = true,
	npc_dota_hero_gyrocopter         = true,
	npc_dota_hero_dragon_knight      = true,
}

local EVASION_HEROES = {
	npc_dota_hero_phantom_assassin   = true,
	npc_dota_hero_windrunner         = true,
	npc_dota_hero_brewmaster         = true,
	npc_dota_hero_arc_warden         = true,
	npc_dota_hero_troll_warlord      = true,
	npc_dota_hero_tinker             = true,
}

local REGEN_HEAL_HEROES = {
	npc_dota_hero_alchemist          = true,
	npc_dota_hero_necrolyte          = true,
	npc_dota_hero_huskar             = true,
	npc_dota_hero_morphling          = true,
	npc_dota_hero_bristleback        = true,
	npc_dota_hero_shredder           = true,
	npc_dota_hero_dragon_knight      = true,
	npc_dota_hero_skeleton_king      = true,
	npc_dota_hero_wisp               = true,
	npc_dota_hero_chen               = true,
	npc_dota_hero_oracle             = true,
	npc_dota_hero_dazzle             = true,
	npc_dota_hero_abaddon            = true,
	npc_dota_hero_omniknight         = true,
	npc_dota_hero_pudge              = true,
	npc_dota_hero_life_stealer       = true,
	npc_dota_hero_bloodseeker        = true,
	npc_dota_hero_death_prophet      = true,
	npc_dota_hero_undying            = true,
	npc_dota_hero_pugna              = true,
	npc_dota_hero_slark              = true,
	npc_dota_hero_enchantress        = true,
	npc_dota_hero_treant             = true,
	npc_dota_hero_warlock            = true,
}

local PASSIVE_BREAK_HEROES = {
	npc_dota_hero_bristleback        = true,
	npc_dota_hero_huskar             = true,
	npc_dota_hero_phantom_assassin   = true,
	npc_dota_hero_spectre            = true,
	npc_dota_hero_dragon_knight      = true,
	npc_dota_hero_shredder           = true,
	npc_dota_hero_tidehunter         = true,
	npc_dota_hero_enchantress        = true,
	npc_dota_hero_viper              = true,
	npc_dota_hero_abaddon            = true,
	npc_dota_hero_skeleton_king      = true,
	npc_dota_hero_axe                = true,
	npc_dota_hero_mars               = true,
	npc_dota_hero_centaur            = true,
}

-- Enemies with dangerous silences (drives Manta Style over S&Y for Yasha carries like Lifestealer)
local SILENCE_HEROES = {
	npc_dota_hero_drow_ranger        = true,
	npc_dota_hero_silencer           = true,
	npc_dota_hero_death_prophet      = true,
	npc_dota_hero_skywrath_mage      = true,
	npc_dota_hero_puck               = true,
	npc_dota_hero_night_stalker      = true,
	npc_dota_hero_riki               = true,
	npc_dota_hero_bloodseeker        = true,
	npc_dota_hero_disruptor          = true,
	npc_dota_hero_doom_bringer       = true,
	npc_dota_hero_grimstroke         = true,
	npc_dota_hero_queenofpain        = true, -- common Orchid carrier
	npc_dota_hero_storm_spirit       = true, -- common Orchid carrier
	npc_dota_hero_clinkz             = true, -- common Orchid carrier
	npc_dota_hero_void_spirit        = true, -- common Orchid carrier
}

-- Extreme HP-regen / sustain monsters (triggers Skadi specifically for heroes like Lifestealer)
local MEGA_REGEN_HEROES = {
	npc_dota_hero_alchemist          = true,
	npc_dota_hero_dragon_knight      = true,
	npc_dota_hero_huskar             = true,
	npc_dota_hero_necrolyte          = true,
	npc_dota_hero_morphling          = true,
	npc_dota_hero_bristleback        = true,
	npc_dota_hero_shredder           = true,
}

-- Natural ethereal / dispellable-save heroes (drives Nullifier)
local SAVE_BUFF_HEROES = {
	npc_dota_hero_necrolyte          = true,
	npc_dota_hero_pugna              = true,
	npc_dota_hero_windrunner         = true,
	npc_dota_hero_omniknight         = true,
	npc_dota_hero_oracle             = true,
	npc_dota_hero_abaddon            = true,
}

-- Live defensive save items scanned on visible enemy heroes (drives mid-game Nullifier!)
local SAVE_ITEMS = {
	"item_glimmer_cape",
	"item_ghost",
	"item_ethereal_blade",
	"item_aeon_disk",
	"item_cyclone",
	"item_wind_waker",
	"item_force_staff",
}

-- Heroes whose Aghanim's Scepter upgrade is high impact for Alchemist gifting
local HIGH_VALUE_AGHS_HEROES = {
	npc_dota_hero_dark_willow        = 3.0,
	npc_dota_hero_invoker            = 2.6,
	npc_dota_hero_zuus               = 2.6,
	npc_dota_hero_earthshaker        = 2.7,
	npc_dota_hero_sand_king          = 2.5,
	npc_dota_hero_rubick             = 2.8,
	npc_dota_hero_witch_doctor       = 2.5,
	npc_dota_hero_warlock            = 2.5,
	npc_dota_hero_disruptor          = 2.8,
	npc_dota_hero_luna               = 2.4,
	npc_dota_hero_gyrocopter         = 2.6,
	npc_dota_hero_mirana             = 2.2,
	npc_dota_hero_tidehunter         = 2.4,
	npc_dota_hero_undying            = 2.5,
	npc_dota_hero_skeleton_king      = 2.6,
	npc_dota_hero_nevermore          = 2.4,
	npc_dota_hero_tiny               = 2.5,
	npc_dota_hero_leshrac            = 2.3,
	npc_dota_hero_pugna              = 2.2,
	npc_dota_hero_enigma             = 2.5,
	npc_dota_hero_faceless_void      = 2.3,
	npc_dota_hero_tinker             = 2.5,
	npc_dota_hero_queenofpain        = 2.5,
	npc_dota_hero_crystal_maiden     = 2.4,
	npc_dota_hero_lich               = 2.3,
	npc_dota_hero_lion               = 2.4,
	npc_dota_hero_ogre_magi          = 2.6,
	npc_dota_hero_jakiro             = 2.5,
	npc_dota_hero_venomancer         = 2.3,
	npc_dota_hero_phoenix            = 2.4,
	npc_dota_hero_ancient_apparition = 2.5,
	npc_dota_hero_axe                = 2.2,
	npc_dota_hero_sven               = 2.3,
	npc_dota_hero_drow_ranger        = 2.4,
	npc_dota_hero_juggernaut         = 2.5,
	npc_dota_hero_ursa               = 2.4,
	npc_dota_hero_phantom_assassin   = 2.4,
	npc_dota_hero_ember_spirit       = 2.4,
	npc_dota_hero_storm_spirit       = 2.5,
	npc_dota_hero_puck               = 2.6,
	npc_dota_hero_kunkka             = 2.5,
	npc_dota_hero_razor              = 2.3,
	npc_dota_hero_shadow_shaman      = 2.6,
	npc_dota_hero_bane               = 2.4,
	npc_dota_hero_silencer           = 2.3,
	npc_dota_hero_skywrath_mage      = 2.5,
	npc_dota_hero_necrolyte          = 2.4,
	npc_dota_hero_death_prophet      = 2.4,
	npc_dota_hero_bristleback        = 2.6,
	npc_dota_hero_magnataur          = 2.3,
	npc_dota_hero_marci              = 2.4,
	npc_dota_hero_kez                = 2.4,
	npc_dota_hero_muerta             = 2.3,
	npc_dota_hero_primal_beast       = 2.5,
	npc_dota_hero_hoodwink           = 2.3,
	npc_dota_hero_snapfire           = 2.3,
	npc_dota_hero_bex                = 2.5,
}

-- Early / starter / boots / non-major items to skip over when finding major item slot positions
local NON_MAJOR_ITEMS = {
	item_tango = true, item_double_tango = true, item_flask = true, item_double_flask = true,
	item_clarity = true, item_enchanted_mango = true, item_faerie_fire = true,
	item_blood_grenade = true, item_branches = true, item_double_branches = true,
	item_quelling_blade = true, item_magic_stick = true, item_magic_wand = true,
	item_recipe_magic_wand = true, item_infused_raindrop = true,
	item_orb_of_venom = true, item_blight_stone = true, item_orb_of_frost = true,
	item_gauntlets = true, item_slippers = true, item_mantle = true,
	item_circlet = true, item_ring_of_protection = true, item_ring_of_basilius = true,
	item_bracer = true, item_wraith_band = true, item_null_talisman = true,
	item_soul_ring = true, item_bottle = true, item_urn_of_shadows = true,
	item_wind_lace = true, item_buckler = true, item_headdress = true,
	item_boots = true, item_phase_boots = true, item_power_treads = true,
	item_power_treads_str = true, item_power_treads_agi = true, item_power_treads_int = true,
	item_tranquil_boots = true, item_arcane_boots = true,
	item_falcon_blade = true, item_oblivion_staff = true, item_hand_of_midas = true,
	item_bristleback_outfit = true, item_talisman_of_evasion = true,
	item_lifesteal = true, item_voodoo_mask = true, item_orb_of_corrosion = true,
	item_pavise = true, item_medallion_of_courage = true,
}

local function IsEarlyOrBootsItem(itemName)
	if itemName == nil then return true end
	if NON_MAJOR_ITEMS[itemName] then return true end
	if string.find(itemName, "_outfit") ~= nil then return true end
	if string.find(itemName, "item_double_") ~= nil then return true end
	if string.find(itemName, "item_recipe_") ~= nil then return true end
	return false
end

local function ListContains(list, target)
	for i = 1, #list do
		if list[i] == target then return i end
	end
	return nil
end

local function CopyList(list)
	local out = {}
	for i = 1, #list do
		out[i] = list[i]
	end
	return out
end

-- Check if any teammate already owns OR has claimed this unique team aura item
local function IsTeamAuraTaken(bot, itemName)
	local myPid = bot:GetPlayerID()
	if TeamAuraClaims[itemName] ~= nil and TeamAuraClaims[itemName] ~= myPid then
		return true
	end
	for i = 1, 5 do
		local ally = GetTeamMember(i)
		if ally ~= nil and not ally:IsNull() and ally ~= bot then
			if Item.HasItem(ally, itemName) then
				TeamAuraClaims[itemName] = ally:GetPlayerID()
				return true
			end
		end
	end
	return false
end

-- ----------------------------------------------------------------------------
-- Analyze Enemy Lineup Threat Profile (works from Pre-Game via GetSelectedHeroName!)
-- ----------------------------------------------------------------------------
function CI.AnalyzeEnemyLineup()
	local profile = {
		enemies = {},
		count = 0,
		hardDisableScore = 0,
		magicBurstCount = 0,
		physCarryCount = 0,
		evasionCount = 0,
		regenHealCount = 0,
		megaRegenCount = 0,
		passiveBreakCount = 0,
		silenceCount = 0,
		glimmerSaveCount = 0,
		liveGlimmerCount = 0,
		invisCount = 0,
	}

	local enemyTeam = GetOpposingTeam()
	local ids = GetTeamPlayers(enemyTeam) or {}
	for _, id in pairs(ids) do
		local hName = GetSelectedHeroName(id)
		if hName ~= nil and hName ~= "" then
			profile.count = profile.count + 1
			profile.enemies[#profile.enemies + 1] = hName

			local roles = HeroRolesMap[hName] or {}
			local dWeight = HARD_DISABLE_WEIGHT[hName]
			if dWeight == nil then
				local rDis = roles.disabler or 0
				if rDis >= 3 then dWeight = 1.4
				elseif rDis >= 2 then dWeight = 1.0
				elseif rDis >= 1 then dWeight = 0.5
				else dWeight = 0 end
			end
			profile.hardDisableScore = profile.hardDisableScore + dWeight

			if MAGIC_BURST_HEROES[hName] or (roles.nuker or 0) >= 2 then
				profile.magicBurstCount = profile.magicBurstCount + 1
			end
			if PHYS_CARRY_HEROES[hName] or (roles.carry or 0) >= 2 then
				profile.physCarryCount = profile.physCarryCount + 1
			end
			if EVASION_HEROES[hName] then
				profile.evasionCount = profile.evasionCount + 1
			end
			if REGEN_HEAL_HEROES[hName] or (roles.healer or 0) >= 1 then
				profile.regenHealCount = profile.regenHealCount + 1
			end
			if MEGA_REGEN_HEROES[hName] then
				profile.megaRegenCount = profile.megaRegenCount + 1
			end
			if PASSIVE_BREAK_HEROES[hName] then
				profile.passiveBreakCount = profile.passiveBreakCount + 1
			end
			if SILENCE_HEROES[hName] then
				profile.silenceCount = profile.silenceCount + 1
			end
			if SAVE_BUFF_HEROES[hName] then
				profile.glimmerSaveCount = profile.glimmerSaveCount + 1
			end
		end
	end

	-- Live scan visible enemy heroes for Glimmer Cape / Ghost / Aeon / Eul / Orchid (mid-game counter adaptation!)
	local liveEnemies = GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}
	for _, e in pairs(liveEnemies) do
		if e ~= nil and not e:IsNull() and e:IsHero() and not J.IsSuspiciousIllusion(e) then
			if Item.HasItem(e, "item_glimmer_cape") then
				profile.liveGlimmerCount = profile.liveGlimmerCount + 1
				profile.glimmerSaveCount = profile.glimmerSaveCount + 1
			else
				for _, sItem in ipairs(SAVE_ITEMS) do
					if sItem ~= "item_glimmer_cape" and Item.HasItem(e, sItem) then
						profile.glimmerSaveCount = profile.glimmerSaveCount + 1
						break
					end
				end
			end
			if Item.HasItem(e, "item_orchid") or Item.HasItem(e, "item_bloodthorn") then
				profile.silenceCount = profile.silenceCount + 1
			end
		end
	end

	return profile
end

-- Find the index in `list` corresponding to the Nth major item (1-based)
local function FindNthMajorIndex(list, nth)
	local seen = 0
	for i = 1, #list do
		if not IsEarlyOrBootsItem(list[i]) then
			seen = seen + 1
			if seen == nth then
				return i
			end
		end
	end
	return #list + 1
end

-- Mandatory hero core items (core items ALWAYS finish BEFORE any situational counter item inserts!).
-- For heroes not explicitly listed, Pos 1-3 automatically protect their first 2 major items and Pos 4-5 protect their first 1 major item.
local HERO_CORE_ITEMS = {
	npc_dota_hero_luna = { core = { "item_mask_of_madness", "item_manta" }, sup = { "item_aether_lens" } },
	npc_dota_hero_axe = { core = { "item_blink", "item_blade_mail" }, sup = { "item_blink" } },
	npc_dota_hero_nevermore = { core = { "item_cyclone", "item_ultimate_scepter" }, sup = { "item_cyclone" } },
	npc_dota_hero_drow_ranger = { core = { "item_dragon_lance", "item_manta" }, sup = { "item_force_staff" } },
	npc_dota_hero_crystal_maiden = { core = { "item_glimmer_cape", "item_aghanims_shard" }, sup = { "item_glimmer_cape" } },
	npc_dota_hero_lion = { core = { "item_blink", "item_kaya" }, sup = { "item_blink" } },
	npc_dota_hero_juggernaut = { core = { "item_maelstrom", "item_manta" }, sup = { "item_glimmer_cape" } },
	npc_dota_hero_antimage = { core = { "item_bfury", "item_manta" }, sup = { "item_glimmer_cape" } },
	npc_dota_hero_phantom_assassin = { core = { "item_bfury", "item_desolator" }, sup = { "item_glimmer_cape" } },
	npc_dota_hero_terrorblade = { core = { "item_dragon_lance", "item_manta" }, sup = { "item_glimmer_cape" } },
	npc_dota_hero_sven = { core = { "item_echo_sabre", "item_blink" }, sup = { "item_blink" } },
	npc_dota_hero_legion_commander = { core = { "item_blade_mail", "item_blink" }, sup = { "item_blink" } },
	npc_dota_hero_centaur = { core = { "item_blink", "item_crimson_guard" }, sup = { "item_blink" } },
	npc_dota_hero_earthshaker = { core = { "item_blink" }, sup = { "item_blink" } },
	npc_dota_hero_sand_king = { core = { "item_blink" }, sup = { "item_blink" } },
	npc_dota_hero_slardar = { core = { "item_blink", "item_echo_sabre" }, sup = { "item_blink" } },
	npc_dota_hero_mars = { core = { "item_blink" }, sup = { "item_blink" } },
	npc_dota_hero_tidehunter = { core = { "item_blink" }, sup = { "item_blink" } },
	npc_dota_hero_lina = { core = { "item_maelstrom", "item_orchid" }, sup = { "item_aether_lens" } },
	npc_dota_hero_bristleback = { core = { "item_vanguard", "item_blade_mail" }, sup = { "item_glimmer_cape" } },
}

-- Compute the earliest index strictly AFTER the hero's mandatory core items so situational counter items
-- (BKB promotion, Pipe, Crimson, Shiva, Vessel, Silver Edge, MKB, Nullifier) NEVER cut in front of core items!
local function FindAfterCoreItemsIndex(bot, list)
	local pos = J.GetPosition(bot) or 3
	local botName = bot:GetUnitName()
	local defaultCoreCount = (pos <= 3) and 2 or 1
	local minAfterIdx = FindNthMajorIndex(list, defaultCoreCount + 1)
	local spec = HERO_CORE_ITEMS[botName]
	local coreList = spec and ((pos <= 3) and spec.core or spec.sup) or nil
	if coreList ~= nil then
		for i = 1, #coreList do
			local cIdx = ListContains(list, coreList[i])
			if cIdx ~= nil and (cIdx + 1) > minAfterIdx then
				minAfterIdx = cIdx + 1
			end
		end
	end
	if pos <= 3 then
		local blinkIdx = ListContains(list, "item_blink")
		if blinkIdx ~= nil and blinkIdx <= FindNthMajorIndex(list, 3) and (blinkIdx + 1) > minAfterIdx then
			minAfterIdx = blinkIdx + 1
		end
	end
	return math.min(minAfterIdx, #list + 1)
end

local CORE_ITEM_UPGRADES = {
	item_blink = { "item_swift_blink", "item_overwhelming_blink", "item_arcane_blink" },
	item_mask_of_madness = { "item_satanic" },
	item_ultimate_scepter = { "item_ultimate_scepter_2" },
	item_cyclone = { "item_wind_waker" },
	item_maelstrom = { "item_mjollnir", "item_gungir" },
	item_vanguard = { "item_crimson_guard" },
	item_orchid = { "item_bloodthorn" },
	item_dragon_lance = { "item_hurricane_pike" },
}

-- Returns true once `unit` owns all of its mandatory hero core items (or equivalent upgrades),
-- falling back to an 8.8k NW readiness baseline for heroes without an explicit core table.
function CI.HasFinishedCoreItems(unit)
	if unit == nil or unit:IsNull() then return false end
	local pos = J.GetPosition(unit) or 3
	local spec = HERO_CORE_ITEMS[unit:GetUnitName()]
	local coreList = spec and ((pos <= 3) and spec.core or spec.sup) or nil
	if coreList == nil or #coreList == 0 then
		return ((unit.GetNetWorth and unit:GetNetWorth()) or 0) >= 8800
	end
	for i = 1, #coreList do
		local req = coreList[i]
		local owned = Item.HasItem(unit, req)
		if not owned and CORE_ITEM_UPGRADES[req] ~= nil then
			for _, upg in ipairs(CORE_ITEM_UPGRADES[req]) do
				if Item.HasItem(unit, upg) then owned = true; break end
			end
		end
		if not owned then return false end
	end
	return true
end

-- C-09 Resolution: Dynamic GPM-Based Counter-Item Completion ETA ("预期谁做得更快就让谁做")
-- Computes expected minutes until `unit` finishes `itemName` AFTER any unowned mandatory core items:
--   * Pos 1-3 cores must finish unowned `HERO_CORE_ITEMS[name].core` first (e.g. Axe Blink+BM, Luna MoM+Manta)
--   * Pos 4-5 supports have no heavy core gate (their bottleneck is GPM, not core slots!)
function CI.EstimateCounterItemETA(unit, itemName)
	if unit == nil or unit:IsNull() or not unit:IsAlive() then return 999 end
	if Item.HasItem(unit, itemName) then return 0 end
	local pos = J.GetPosition(unit) or 3
	local now = DotaTime()
	local mins = math.max(1.0, now / 60.0)
	local nw = (unit.GetNetWorth and unit:GetNetWorth()) or 0
	local defaultGpm = (pos == 1 and 520) or (pos == 2 and 490) or (pos == 3 and 430) or (pos == 4 and 290) or 250
	local liveGpm = (now >= 180 and nw > 600) and math.max(180, nw / mins) or defaultGpm

	local remCoreGold = 0
	if pos <= 3 then
		local spec = HERO_CORE_ITEMS[unit:GetUnitName()]
		local coreList = spec and spec.core or nil
		if coreList ~= nil then
			for i = 1, #coreList do
				if not Item.HasItem(unit, coreList[i]) then
					remCoreGold = remCoreGold + (GetItemCost(coreList[i]) or 2200)
				end
			end
		end
	end

	local itemCost = (type(itemName) == "number") and itemName or (GetItemCost(itemName) or 3000)
	local gold = (unit.GetGold and unit:GetGold()) or 0
	local needGold = math.max(0, remCoreGold + itemCost - gold)
	return needGold / math.max(180, liveGpm)
end

-- Pick the eligible allied hero who is projected to complete `itemName` in the fewest minutes!
function CI.PickFastestCounterBuilder(itemName, candidates)
	local pool = candidates
	if pool == nil then
		pool = {}
		local players = GetTeamPlayers(GetTeam()) or {}
		for i = 1, #players do
			local m = GetTeamMember(i)
			if m ~= nil and not m:IsNull() and m:IsAlive() and m:IsBot() then
				local mp = J.GetPosition(m) or 3
				if mp >= 3 then pool[#pool + 1] = m end
			end
		end
	end
	local bestPid, bestEta = nil, 9999
	for i = 1, #pool do
		local u = pool[i]
		if u ~= nil and not u:IsNull() then
			local eta = CI.EstimateCounterItemETA(u, itemName)
			if eta < bestEta then
				bestEta = eta
				bestPid = u:GetPlayerID()
			end
		end
	end
	return bestPid, bestEta
end

local function InsertMajorItemIfAbsent(bot, list, itemName, nthMajor, allowBeforeCore)
	if Item[itemName] == nil then return false end
	if ListContains(list, itemName) ~= nil then return false end
	if Item.HasItem(bot, itemName) then return false end
	local idx = FindNthMajorIndex(list, nthMajor)
	if not allowBeforeCore then
		local afterCoreIdx = FindAfterCoreItemsIndex(bot, list)
		if idx < afterCoreIdx then
			idx = afterCoreIdx
		end
	end
	if idx > #list + 1 then idx = #list + 1 end
	table.insert(list, idx, itemName)
	return true
end

-- ----------------------------------------------------------------------------
-- Adapt any hero's `sBuyList` dynamically against the 5 enemy heroes!
-- If `botBuild` provides `GetDynamicBuyList(bot, profile, baseList)`, calls it first.
-- ----------------------------------------------------------------------------
function CI.AdaptPurchaseList(bot, baseList, botBuild)
	if bot == nil or bot:IsNull() or baseList == nil or #baseList == 0 then
		return baseList
	end

	local profile = CI.AnalyzeEnemyLineup()
	if profile.count < 3 then
		return baseList
	end

	-- Allow hero-specific full dynamic build customization (e.g. hero_alchemist.lua)
	if botBuild ~= nil and type(botBuild.GetDynamicBuyList) == "function" then
		local ok, customList = pcall(botBuild.GetDynamicBuyList, bot, profile, CopyList(baseList))
		if ok and type(customList) == "table" and #customList > 0 then
			-- Register any unique team auras this custom build plans to buy
			local pid = bot:GetPlayerID()
			for _, auraName in ipairs({ "item_pipe", "item_crimson_guard", "item_assault", "item_shivas_guard", "item_spirit_vessel" }) do
				if ListContains(customList, auraName) ~= nil and TeamAuraClaims[auraName] == nil then
					TeamAuraClaims[auraName] = pid
				end
			end
			return customList
		end
	end

	local list = CopyList(baseList)
	local pos = J.GetPosition(bot) or 3
	local pid = bot:GetPlayerID()
	local botName = bot:GetUnitName()
	local roles = HeroRolesMap[botName] or {}
	local isPhysCore = (pos <= 2) and (PHYS_CARRY_HEROES[botName] or (roles.carry or 0) >= 2)
	local isTankFrontline = (pos == 3) or ((roles.durable or 0) >= 2 and pos <= 3)

	-- 1) BKB timing for Pos 1-3 cores vs heavy hard disables / magic burst (ALWAYS after mandatory core items!)
	if pos <= 3 then
		local bkbIdx = ListContains(list, "item_black_king_bar")
		local targetBkbIdx = math.max(FindNthMajorIndex(list, 3), FindAfterCoreItemsIndex(bot, list))
		if profile.hardDisableScore >= 2.8 or (profile.hardDisableScore >= 2.0 and profile.magicBurstCount >= 3) then
			if bkbIdx ~= nil and bkbIdx > targetBkbIdx then
				table.remove(list, bkbIdx)
				table.insert(list, targetBkbIdx, "item_black_king_bar")
			elseif bkbIdx == nil and not Item.HasItem(bot, "item_black_king_bar") and profile.hardDisableScore >= 3.2 then
				-- Avoid forcing BKB on pure illusion/passive carries that never buy BKB (e.g. PL/Naga/Meepo/Medusa)
				local skipBkb = (botName == "npc_dota_hero_phantom_lancer"
					or botName == "npc_dota_hero_naga_siren"
					or botName == "npc_dota_hero_meepo"
					or botName == "npc_dota_hero_medusa"
					or botName == "npc_dota_hero_spectre"
					or botName == "npc_dota_hero_lone_druid")
				if not skipBkb then
					InsertMajorItemIfAbsent(bot, list, "item_black_king_bar", 3)
				end
			end
		end
	end

	-- 2) Heavy Magic Damage -> Pipe assigned dynamically by live GPM-ETA (`PickFastestCounterBuilder` — C-09 Resolution!):
	--    Whoever finishes Pipe fastest (e.g. high-GPM Pos 3 after Blink+BM, OR rich Pos 5 with 0 core gates) builds Pipe!
	--    The other support keeps affordable Glimmer / Mekansm for team sustain!
	local pipeOwnerPid = (profile.magicBurstCount >= 3) and CI.PickFastestCounterBuilder("item_pipe") or nil
	if profile.magicBurstCount >= 3 then
		if pid == pipeOwnerPid and not IsTeamAuraTaken(bot, "item_pipe") then
			if InsertMajorItemIfAbsent(bot, list, "item_pipe", (pos <= 3) and 3 or 2, pos >= 4) then
				TeamAuraClaims["item_pipe"] = pid
			end
		elseif pos >= 4 then
			InsertMajorItemIfAbsent(bot, list, "item_glimmer_cape", 1)
		end
	end

	if ListContains(list, "item_mekansm") ~= nil or ListContains(list, "item_guardian_greaves") ~= nil then
		if TeamAuraClaims["item_mekansm"] == nil then TeamAuraClaims["item_mekansm"] = pid end
	elseif pos == 5 and pid ~= pipeOwnerPid and not IsTeamAuraTaken(bot, "item_mekansm") and not IsTeamAuraTaken(bot, "item_guardian_greaves") then
		if InsertMajorItemIfAbsent(bot, list, "item_mekansm", 1, true) then
			TeamAuraClaims["item_mekansm"] = pid
		end
	end

	-- 3) Heavy Physical Lineup -> Crimson Guard / Shiva's Guard / Assault Cuirass (Pos 3 frontline, team-deduped)
	if profile.physCarryCount >= 3 and isTankFrontline then
		if not IsTeamAuraTaken(bot, "item_crimson_guard") and ListContains(list, "item_shivas_guard") == nil and ListContains(list, "item_assault") == nil then
			if InsertMajorItemIfAbsent(bot, list, "item_crimson_guard", 2) then
				TeamAuraClaims["item_crimson_guard"] = pid
			end
		elseif not IsTeamAuraTaken(bot, "item_shivas_guard") and ListContains(list, "item_crimson_guard") == nil then
			if InsertMajorItemIfAbsent(bot, list, "item_shivas_guard", 3) then
				TeamAuraClaims["item_shivas_guard"] = pid
			end
		end
	end

	-- 4) Evasion Counter -> MKB for Pos 1-2 right-click physical carries
	if profile.evasionCount >= 1 and isPhysCore then
		if ListContains(list, "item_monkey_king_bar") == nil and ListContains(list, "item_bloodthorn") == nil then
			InsertMajorItemIfAbsent(bot, list, "item_monkey_king_bar", 4)
		end
	end

	-- 5) Heavy Regen / Healing Counter -> Shiva's Guard (Pos 3) or Spirit Vessel (Pos 4)
	if profile.regenHealCount >= 2 then
		if pos == 3 and not IsTeamAuraTaken(bot, "item_shivas_guard") and not IsTeamAuraTaken(bot, "item_spirit_vessel") then
			if InsertMajorItemIfAbsent(bot, list, "item_shivas_guard", 3) then
				TeamAuraClaims["item_shivas_guard"] = pid
			end
		elseif pos == 4 and not IsTeamAuraTaken(bot, "item_spirit_vessel") then
			if InsertMajorItemIfAbsent(bot, list, "item_spirit_vessel", 2) then
				TeamAuraClaims["item_spirit_vessel"] = pid
			end
		end
	end

	-- 6) Breakable Passive Counter -> Silver Edge for Pos 1-2 physical cores (1 per team)
	-- Never choke Manta agility stat-scaling carries (Luna/Medusa/TB/Naga/PL) out of Butterfly/Satanic!
	local skipSilverEdge = (botName == "npc_dota_hero_luna" or botName == "npc_dota_hero_medusa"
		or botName == "npc_dota_hero_terrorblade" or botName == "npc_dota_hero_naga_siren"
		or botName == "npc_dota_hero_phantom_lancer")
	if profile.passiveBreakCount >= 1 and isPhysCore and not skipSilverEdge and not IsTeamAuraTaken(bot, "item_silver_edge") then
		if ListContains(list, "item_silver_edge") == nil and ListContains(list, "item_invis_sword") == nil then
			local mantaIdx = ListContains(list, "item_manta")
			local seSlot = (mantaIdx ~= nil and mantaIdx <= FindNthMajorIndex(list, 4)) and 5 or 4
			if InsertMajorItemIfAbsent(bot, list, "item_silver_edge", seSlot) then
				TeamAuraClaims["item_silver_edge"] = pid
			end
		end
	end

	-- 7) Glimmer Cape / Ethereal / Save-Heavy Counter -> Nullifier for Pos 1-2 right-click cores (1 per team)
	if (profile.liveGlimmerCount >= 2 or profile.glimmerSaveCount >= 3) and isPhysCore and not IsTeamAuraTaken(bot, "item_nullifier") then
		if ListContains(list, "item_nullifier") == nil then
			if InsertMajorItemIfAbsent(bot, list, "item_nullifier", 4) then
				TeamAuraClaims["item_nullifier"] = pid
			end
		end
	end

	return list
end

-- ----------------------------------------------------------------------------
-- Alchemist Aghanim's Scepter Gifting Priority Selector
-- In 7.42, gifting Aghanim's Scepter to an ally who ALREADY bought Aghs/Blessing
-- refunds them 4200g / 5800g AND grants them slotless Aghs + Alchemist's Aghs bonus!
-- Alchemist can also gift Aghs to himself (slotless, no 1600g recipe!).
-- ----------------------------------------------------------------------------
function CI.PickAlchemistScepterRecipient(bot, maxRange)
	if bot == nil or bot:IsNull() or not bot:IsAlive() then return nil end
	local bestTarget = nil
	local bestScore = -1

	for i = 1, 5 do
		local ally = GetTeamMember(i)
		if ally ~= nil and not ally:IsNull() and ally:IsAlive() and not ally:IsIllusion()
		and not ally:HasModifier("modifier_item_ultimate_scepter_consumed_alchemist") then
			local dist = (ally == bot) and 0 or GetUnitToUnitDistance(bot, ally)
			if maxRange == nil or dist <= maxRange then
				local hName = ally:GetUnitName()
				local pos = J.GetPosition(ally) or 3
				local aghsVal = HIGH_VALUE_AGHS_HEROES[hName] or 1.4

				-- Base score: Aghs impact + core multiplier
				local score = aghsVal + (pos <= 3 and 0.45 or 0.15)
				-- Human teammate bonus (humans turn Aghs / 4200g-5800g refund into huge impact!)
				if not ally:IsBot() then
					score = score + 0.6
				end
				-- If ally already has Aghs/Blessing, gifting still refunds 4200g/5800g and frees a slot!
				-- Slightly prefer heroes who don't yet have Aghs unlocked first, then refund already-Aghs allies!
				local alreadyHasScepter = ally:HasScepter()
					or Item.HasItem(ally, "item_ultimate_scepter")
					or ally:HasModifier("modifier_item_ultimate_scepter_consumed")
				if alreadyHasScepter then
					score = score - 0.55
				end
				-- Alchemist himself gets a solid baseline score (usually 2nd or 3rd gift after top Aghs ally,
				-- or immediate if he is the only eligible hero left)
				if ally == bot then
					score = 1.65
				end
				-- Mild proximity tie-breaker when selecting an active cast target
				if maxRange ~= nil and dist > 0 then
					score = score - (dist / 4000)
				end

				if score > bestScore then
					bestScore = score
					bestTarget = ally
				end
			end
		end
	end

	return bestTarget
end

-- Reset per-team aura claims (useful for unit tests)
function CI.ResetTeamClaims()
	TeamAuraClaims = {}
end

return CI
