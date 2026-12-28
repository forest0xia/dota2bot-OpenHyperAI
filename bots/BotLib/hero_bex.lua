----------------------------------------------------------------------------------------------------
--- Open Hyper AI (OHA) — Bex & Bogg (npc_dota_hero_bex)
--- Patch 7.42a: Verified against local pak01_dir.vpk & server.dll
---
--- Hero Summary:
---   Ranged Intelligence | Support / Disabler / Initiator / Pusher / Durable
---   Innate (bex_madness): Attacks & spells stack Madness (0..100, modifier_bex_madness_tracker).
---     At 100, target enters 2.5s/3.5s forced friendly-fire (modifier_bex_madness_debuff),
---     gaining +150 AS, +35% MS, >=600 range, and applying +10 Madness per attack to allies.
---   Q (bex_cosmic_horrors): 900 range (min 200), 1.05s total delay, 275 AoE root (1.0-2.5s),
---     +8 Madness, spawns 1 uncontrollable Cosmic Horror per hit (inherits 50% armor/MR;
---     Shard: +5s lifetime & splits into 2 Lesser Horrors on death).
---   W (bex_eldritch_grasp): 0.0s instant cast, 700 range, friendly hero/tower/horror/tendril.
---     Grabs enemies in 425-575 (+50) radius, reveals invis, slows 25-40%, deals DoT + 4 Mad/s,
---     and pulls after 3.0s for 60-150 dmg + 14 Madness (snaps at 650-800 +50).
---   E (bex_shriek / bex_shriek_stop):
---     * Normal: POINT | AOE (1100 range, 4.0s cone, 50-200 DPS + 20 Madness/s, disarms + slow turn).
---     * During R (modifier_bex_howling_mass): GetBehavior() dynamically becomes NO_TARGET | AOE
---       (0x02040024) — MUST use Action_UseAbility(Shriek), 360 deg 550 radius, free movement!
---   R (bex_howling_mass -> bex_engorge): 1.0s cast + 0.5s transform, 12/13/14s duration,
---     600/1200/1800 all-damage barrier, 100% slow resist, free pathing, DISARMED, 250 AoE chew
---     (100/140/180 DPS + 18/20/22 Madness/s). Shard releases 1 Horror per 300 barrier lost.
---     Sub-ability Engorge (350 radius, 2.0s) swallows enemies (modifier_bex_engorge_victim) and
---     disgorges them in movement direction for 150/225/300 dmg + 25 Madness.
---     CRITICAL: Moving >425u in 0.05s (Blink) ejects victims early — NEVER Blink while engorging.
---   D (bex_tendril, Aghanim's Scepter): 900 range, 22s ward-like tentacle (15 hero hits),
---     auto-slams highest-Madness enemy in 800 range every 1.5s for 350 dmg + 15 Madness.
----------------------------------------------------------------------------------------------------
local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local isCoreRole = ( sRole == 'pos_1' or sRole == 'pos_2' or sRole == 'pos_3' )

-- 7.42a VPK Talent Map (npc_dota_hero_bex.txt):
--   Lv10: [1] Right -2s Cosmic Horrors CD               | [2] Left +50 Eldritch Grasp Radius
--   Lv15: [3] Right +175 Cosmic Horror Health           | [4] Left -15s The Howling Mass CD
--   Lv20: [5] Right -0.2% Magic Resist per Madness      | [6] Left Engorge +350 Barrier per Hero
--   Lv25: [7] Right +100 Cosmic Horror MS / AS          | [8] Left +1.0s Madness Duration
local tTalentTreeList = isCoreRole and {
	['t25'] = {10, 0}, -- [8] +1.0s Madness Duration (2.5s -> 3.5s)
	['t20'] = {10, 0}, -- [6] Engorge +350 Howling Mass barrier per hero (frontline sustain)
	['t15'] = {10, 0}, -- [4] -15s Howling Mass Cooldown
	['t10'] = {0, 10}, -- [1] -2s Cosmic Horrors Cooldown
} or {
	['t25'] = {10, 0}, -- [8] +1.0s Madness Duration (2.5s -> 3.5s)
	['t20'] = {0, 10}, -- [5] -0.2% Magic Resist per Madness stack (up to -20% MR amp!)
	['t15'] = {10, 0}, -- [4] -15s Howling Mass Cooldown
	['t10'] = {0, 10}, -- [1] -2s Cosmic Horrors Cooldown
}

local tAllAbilityBuildList = isCoreRole and {
	-- Pos 3 / 2 Tempo Core: Lv1 Q (root/harass) -> max E (waveclear + 80 Madness) -> max Q -> W
	{1,3,3,2,3,6,3,1,1,1,6,2,2,2,6},
} or {
	-- Pos 4 / 5 Fighting Support: max Q (2.5s root + stronger Horrors) -> max E -> W, 1pt W at Lv2
	{1,2,1,3,1,6,1,3,3,3,6,2,2,2,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )
local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

-- Pos 4 Fighting Support (Mainstream): Arcane -> Blink / Force -> Early Shard -> Aether Lens -> Shiva's (50% armor to Horrors!) -> Aghs / Hex
sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_wand",
	"item_arcane_boots",
	"item_blink",
	"item_force_staff",
	"item_aghanims_shard",
	"item_aether_lens",
	"item_shivas_guard",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",
	"item_lotus_orb",
	"item_moon_shard",
}

-- Pos 5 Hard Support: Arcane -> Glimmer / Force -> Early Shard -> Aether Lens -> Eul's -> Shiva's -> Aghs / Hex
sRoleItemsBuyList['pos_5'] = {
	"item_double_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_wand",
	"item_wind_lace",
	"item_arcane_boots",
	"item_glimmer_cape",
	"item_force_staff",
	"item_aghanims_shard",
	"item_aether_lens",
	"item_cyclone",
	"item_shivas_guard",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",
	"item_wind_waker",
	"item_moon_shard",
}

-- Pos 3 Tempo Offlane Caster (DP-style Ult Dive): Arcane -> Consecrated Wraps -> Blink -> Shard -> Shiva's -> BKB -> Aghs -> Octarine -> Hex
sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_magic_wand",
	"item_arcane_boots",
	"item_consecrated_wraps",
	"item_blink",
	"item_aghanims_shard",
	"item_shivas_guard",
	"item_black_king_bar",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_travel_boots_2",
	"item_octarine_core",
	"item_sheepstick",
	"item_moon_shard",
}

-- Pos 2 / 1 Mid Tempo Caster: Null -> Arcane -> Blink -> Shard -> Shiva's -> BKB -> Aghs -> Travel 2 -> Octarine -> Hex
sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_null_talisman",
	"item_magic_wand",
	"item_arcane_boots",
	"item_blink",
	"item_aghanims_shard",
	"item_shivas_guard",
	"item_black_king_bar",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_travel_boots_2",
	"item_octarine_core",
	"item_sheepstick",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']

-- Dynamic enemy-lineup adaptation for Bex & Bogg
function X.GetDynamicBuyList(hBot, enemyProfile, baseList)
	local pos = J.GetPosition(hBot) or 4
	local p = enemyProfile or {
		hardDisableScore = 2.0,
		magicBurstCount = 1,
		physCarryCount = 1,
		evasionCount = 0,
		megaRegenCount = 0,
		glimmerSaveCount = 0,
		liveGlimmerCount = 0,
	}

	if pos <= 3 then
		-- Core Pos 3 / 2 dynamic adaptation
		local build = {
			"item_tango",
			"item_double_branches",
		}
		if pos <= 2 then
			table.insert(build, "item_null_talisman")
		end
		table.insert(build, "item_magic_wand")
		table.insert(build, "item_arcane_boots")

		if pos == 3 or (p.magicBurstCount or 0) >= 2 then
			table.insert(build, "item_consecrated_wraps")
		end
		table.insert(build, "item_blink")
		table.insert(build, "item_aghanims_shard")

		-- Heavy hard lockdown -> prioritize BKB before Shiva's so Howling Mass dive isn't chain-stunned
		if (p.hardDisableScore or 0) >= 3.2 then
			table.insert(build, "item_black_king_bar")
			table.insert(build, "item_shivas_guard")
		else
			-- Shiva's Guard armor is 50% shared to Cosmic Horrors + cuts regen + AoE slow during R!
			table.insert(build, "item_shivas_guard")
			if (p.hardDisableScore or 0) >= 1.5 or (p.magicBurstCount or 0) >= 2 then
				table.insert(build, "item_black_king_bar")
			else
				table.insert(build, "item_lotus_orb")
			end
		end

		table.insert(build, "item_ultimate_scepter")
		table.insert(build, "item_ultimate_scepter_2")
		table.insert(build, "item_travel_boots_2")
		table.insert(build, "item_octarine_core")
		table.insert(build, "item_sheepstick")
		table.insert(build, "item_moon_shard")
		return build
	end

	-- Support Pos 4 / 5 dynamic adaptation
	local build = {
		pos == 5 and "item_double_tango" or "item_tango",
		"item_blood_grenade",
		"item_double_branches",
		"item_magic_wand",
		"item_arcane_boots",
	}
	if pos == 4 then
		table.insert(build, "item_blink")
		if (p.magicBurstCount or 0) >= 3 then
			table.insert(build, "item_glimmer_cape")
		else
			table.insert(build, "item_force_staff")
		end
	else
		table.insert(build, "item_glimmer_cape")
		table.insert(build, "item_force_staff")
	end

	table.insert(build, "item_aghanims_shard")
	table.insert(build, "item_aether_lens")

	local boughtCyclone = false
	if (p.hardDisableScore or 0) >= 2.8 then
		table.insert(build, "item_lotus_orb")
	elseif pos == 5 then
		table.insert(build, "item_cyclone")
		boughtCyclone = true
	end

	table.insert(build, "item_shivas_guard")
	table.insert(build, "item_ultimate_scepter")
	table.insert(build, "item_ultimate_scepter_2")
	table.insert(build, "item_sheepstick")
	if pos == 5 and boughtCyclone then
		table.insert(build, "item_wind_waker")
	elseif pos == 4 and (p.hardDisableScore or 0) < 2.8 then
		table.insert(build, "item_lotus_orb")
	end
	table.insert(build, "item_moon_shard")
	return build
end

X['sBuyList'] = sRoleItemsBuyList[sRole] or sRoleItemsBuyList['pos_4']

-- Paired { triggerItem, itemToSell } format required by item_purchase_generic.lua
X['sSellList'] = {
	"item_blink", "item_blood_grenade",
	"item_glimmer_cape", "item_blood_grenade",
	"item_force_staff", "item_blood_grenade",
	"item_shivas_guard", "item_null_talisman",
	"item_shivas_guard", "item_wind_lace",
	"item_shivas_guard", "item_aether_lens",
	"item_black_king_bar", "item_magic_wand",
	"item_lotus_orb", "item_magic_wand",
	"item_ultimate_scepter", "item_magic_wand",
	"item_travel_boots_2", "item_consecrated_wraps",
	"item_travel_boots_2", "item_arcane_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then
	X['sBuyList'], X['sSellList'] = { 'PvN_priest' }, { "item_arcane_boots", "item_magic_wand" }
end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] =
	J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink( hMinionUnit )
	if Minion.IsValidUnit( hMinionUnit ) then
		-- Cosmic Horrors and Tendril from Beyond are server-AI uncontrollable; handle illusions cleanly
		local uName = hMinionUnit:GetUnitName()
		if uName ~= 'npc_dota_bex_cosmic_horror'
		and uName ~= 'npc_dota_bex_cosmic_horror_lesser'
		and uName ~= 'npc_dota_bex_tendril'
		then
			Minion.IllusionThink( hMinionUnit )
		end
	end
end

-- Ability Handles (with safe sAbilityList fallbacks)
local CosmicHorrors = bot:GetAbilityByName( 'bex_cosmic_horrors' ) or ( sAbilityList[1] and bot:GetAbilityByName( sAbilityList[1] ) )
local EldritchGrasp = bot:GetAbilityByName( 'bex_eldritch_grasp' ) or ( sAbilityList[2] and bot:GetAbilityByName( sAbilityList[2] ) )
local Shriek        = bot:GetAbilityByName( 'bex_shriek' )         or ( sAbilityList[3] and bot:GetAbilityByName( sAbilityList[3] ) )
local Tendril       = bot:GetAbilityByName( 'bex_tendril' )
local ShriekStop    = bot:GetAbilityByName( 'bex_shriek_stop' )
local HowlingMass   = bot:GetAbilityByName( 'bex_howling_mass' )   or ( sAbilityList[6] and bot:GetAbilityByName( sAbilityList[6] ) )
local Engorge       = bot:GetAbilityByName( 'bex_engorge' )

local botTarget, botHP, botMP
local nAllyHeroes, nEnemyHeroes

-- ============================================================================
-- Helper Utilities
-- ============================================================================
local function GetMadnessStacks( unit )
	if not J.IsValidHero( unit ) then return 0 end
	local idx = unit:GetModifierByName( 'modifier_bex_madness_tracker' )
	if idx ~= nil and idx >= 0 then
		return unit:GetModifierStackCount( idx ) or 0
	end
	return 0
end

local function IsUnitMad( unit )
	return J.IsValidHero( unit ) and unit:HasModifier( 'modifier_bex_madness_debuff' )
end

local function IsEngorgeVictim( unit )
	return J.IsValidHero( unit ) and unit:HasModifier( 'modifier_bex_engorge_victim' )
end

local function IsHowlingMassActive()
	return bot:HasModifier( 'modifier_bex_howling_mass' )
end

local function IsEngorgingActive()
	return bot:HasModifier( 'modifier_bex_engorge' )
end

local function IsConeShriekActive()
	return bot:HasModifier( 'modifier_bex_shriek' )
end

local function IsRadialShriekActive()
	return bot:HasModifier( 'modifier_bex_shriek_radial' )
end

local function GetReadyBlink()
	local blinkNames = { 'item_arcane_blink', 'item_overwhelming_blink', 'item_swift_blink', 'item_blink' }
	for _, name in ipairs( blinkNames ) do
		local item = J.IsItemAvailable( name )
		if item ~= nil and item:IsFullyCastable() then
			local range = ( name == 'item_arcane_blink' ) and 1400 or 1200
			return item, range
		end
	end
	return nil, 0
end

local function ClampCosmicHorrorLoc( vLoc, nCastRange, nMinRange )
	local botLoc = bot:GetLocation()
	local dist = GetUnitToLocationDistance( bot, vLoc )
	if dist < nMinRange then
		if dist > 1 then
			vLoc = J.VectorTowards( botLoc, vLoc, nMinRange + 15 )
		else
			vLoc = botLoc + bot:GetForwardVector() * ( nMinRange + 15 )
		end
	elseif dist > nCastRange then
		vLoc = J.VectorTowards( botLoc, vLoc, nCastRange )
	end
	return vLoc
end

local function IsValidLiveEnemyHero( unit )
	return J.IsValidHero( unit )
		and J.CanCastOnNonMagicImmune( unit )
		and not J.IsSuspiciousIllusion( unit )
		and not IsEngorgeVictim( unit )
		and not unit:IsInvulnerable()
		and not unit:HasModifier( 'modifier_necrolyte_reapers_scythe' )
end

-- Priority weight for pushing an enemy hero over 100 Madness (physical cores + high stacks!)
local function GetMadnessTargetScore( enemy )
	local score = 1.0
	local stacks = GetMadnessStacks( enemy )
	if IsUnitMad( enemy ) then
		score = score * 0.75 -- already Mad; prefer spreading to nearby non-Mad allies
	elseif stacks >= 70 then
		score = score + 1.8 -- one spell pushes them over 100!
	elseif stacks >= 45 then
		score = score + 1.0
	elseif stacks >= 20 then
		score = score + 0.4
	end
	if J.IsCore( enemy ) then
		score = score + 0.8
	end
	if enemy:GetAttackDamage() >= 120 then
		score = score + 0.6 -- high physical DPS carries shred their own team when Mad
	end
	if enemy:IsChanneling() then
		score = score + 1.5
	end
	if J.IsDisabled( enemy ) or enemy:HasModifier( 'modifier_bex_cosmic_horrors_rooted' ) or enemy:HasModifier( 'modifier_bex_eldritch_grasp_latch' ) then
		score = score + 0.5
	end
	return score
end

-- ============================================================================
-- Main Ability Orchestration
-- ============================================================================
function X.SkillsComplement()
	if J.CanNotUseAbility( bot ) then return end

	-- Refresh dynamic handles in case abilities were granted/swapped
	CosmicHorrors = CosmicHorrors or bot:GetAbilityByName( 'bex_cosmic_horrors' )
	EldritchGrasp = EldritchGrasp or bot:GetAbilityByName( 'bex_eldritch_grasp' )
	Shriek        = Shriek        or bot:GetAbilityByName( 'bex_shriek' )
	Tendril       = Tendril       or bot:GetAbilityByName( 'bex_tendril' )
	ShriekStop    = ShriekStop    or bot:GetAbilityByName( 'bex_shriek_stop' )
	HowlingMass   = HowlingMass   or bot:GetAbilityByName( 'bex_howling_mass' )
	Engorge       = Engorge       or bot:GetAbilityByName( 'bex_engorge' )

	botHP = J.GetHP( bot )
	botMP = J.GetMP( bot )
	botTarget = J.GetProperTarget( bot )
	nAllyHeroes = bot:GetNearbyHeroes( 1600, false, BOT_MODE_NONE )
	nEnemyHeroes = bot:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )

	-- 0. Cone Shriek management (outside Howling Mass, modifier_bex_shriek disarms & motion-locks Bex)
	if IsConeShriekActive() then
		local stopDesire = X.ConsiderShriekStop()
		if stopDesire > 0 and ShriekStop ~= nil and not ShriekStop:IsNull() and not ShriekStop:IsHidden() and ShriekStop:IsFullyCastable() then
			bot:Action_UseAbility( ShriekStop )
			return
		end
		-- Allow instant 0.0s Eldritch Grasp during Shriek without cancelling it, otherwise hold cone!
		local graspDesire, graspTarget = X.ConsiderEldritchGrasp()
		if graspDesire >= BOT_ACTION_DESIRE_HIGH and graspTarget ~= nil then
			bot:Action_UseAbilityOnEntity( EldritchGrasp, graspTarget )
			return
		end
		return
	end

	-- 1. During Howling Mass: execute the rolling horror combo (Blink -> W -> Radial E -> Q -> Conditional Engorge)
	--    Cast Radial E (360-deg Shriek) BEFORE Engorge so we never make enemies invulnerable before E + allies burst them!
	if IsHowlingMassActive() then
		-- 1a. Blink into enemy cluster during Howling Mass (NEVER while Engorging — break_distance = 425!)
		if not IsEngorgingActive() then
			local blinkItem, blinkLoc = X.ConsiderBlinkInHowlingMass()
			if blinkItem ~= nil and blinkLoc ~= nil then
				bot:Action_UseAbilityOnLocation( blinkItem, blinkLoc )
				return
			end
		end

		-- 1b. Instant 0.0s Eldritch Grasp (W) on self / ally before or after Engorge
		if not IsEngorgingActive() then
			local graspDesire, graspTarget = X.ConsiderEldritchGrasp()
			if graspDesire > 0 and graspTarget ~= nil then
				bot:Action_UseAbilityOnEntity( EldritchGrasp, graspTarget )
				return
			end
		end

		-- 1c. Radial 360-deg Shriek (NO_TARGET during Howling Mass — main magic DPS + Madness generator!)
		if not IsRadialShriekActive() then
			local shriekDesire, _ = X.ConsiderShriekRadial()
			if shriekDesire > 0 then
				bot:Action_UseAbility( Shriek )
				return
			end
		end

		-- 1d. Cosmic Horrors (Q) on landing / nearby targets during Howling Mass
		local qDesire, qLoc = X.ConsiderCosmicHorrors()
		if qDesire > 0 and qLoc ~= nil then
			bot:Action_UseAbilityOnLocation( CosmicHorrors, qLoc )
			return
		end

		-- 1e. Conditional Engorge (swallowing makes enemies invulnerable to E + ally DPS — hold when ahead/bursting!)
		local engorgeDesire = X.ConsiderEngorge()
		if engorgeDesire > 0 then
			bot:Action_UseAbility( Engorge )
			return
		end

		-- 1f. Aghanim's Scepter Tendril from Beyond
		local tendrilDesire, tendrilLoc = X.ConsiderTendril()
		if tendrilDesire > 0 and tendrilLoc ~= nil then
			bot:Action_UseAbilityOnLocation( Tendril, tendrilLoc )
			return
		end

		return
	end

	-- 2. Standard Form Priority:
	--    Howling Mass (R) pre-cast -> Tendril (D) -> Eldritch Grasp (W, 0.0s!) -> Cosmic Horrors (Q) -> Cone Shriek (E)
	local ultDesire = X.ConsiderHowlingMass()
	if ultDesire > 0 then
		J.SetQueuePtToINT( bot, false )
		bot:ActionQueue_UseAbility( HowlingMass )
		return
	end

	local tendrilDesire, tendrilLoc = X.ConsiderTendril()
	if tendrilDesire > 0 and tendrilLoc ~= nil then
		J.SetQueuePtToINT( bot, false )
		bot:ActionQueue_UseAbilityOnLocation( Tendril, tendrilLoc )
		return
	end

	local graspDesire, graspTarget = X.ConsiderEldritchGrasp()
	if graspDesire > 0 and graspTarget ~= nil then
		J.SetQueuePtToINT( bot, false )
		bot:ActionQueue_UseAbilityOnEntity( EldritchGrasp, graspTarget )
		return
	end

	local qDesire, qLoc = X.ConsiderCosmicHorrors()
	if qDesire > 0 and qLoc ~= nil then
		J.SetQueuePtToINT( bot, false )
		bot:ActionQueue_UseAbilityOnLocation( CosmicHorrors, qLoc )
		return
	end

	local shriekDesire, shriekLoc = X.ConsiderShriekCone()
	if shriekDesire > 0 and shriekLoc ~= nil then
		-- Guard against R transform cast-point race: never queue POINT Shriek if R is winding up or Shriek already flipped to NO_TARGET
		local sBeh = Shriek ~= nil and not Shriek:IsNull() and Shriek:GetBehavior() or 0
		local isNoTargetShriek = ( type(sBeh) == "number" and bit.band( sBeh, ABILITY_BEHAVIOR_NO_TARGET ) ~= 0 )
		if ( HowlingMass == nil or not HowlingMass:IsInAbilityPhase() ) and not isNoTargetShriek then
			J.SetQueuePtToINT( bot, false )
			bot:ActionQueue_UseAbilityOnLocation( Shriek, shriekLoc )
			return
		end
	end
end

-- ============================================================================
-- 0. ConsiderShriekStop (Cancel Cone Shriek early when threatened or empty)
-- ============================================================================
function X.ConsiderShriekStop()
	if not IsConeShriekActive() then
		return BOT_ACTION_DESIRE_NONE
	end

	-- Emergency abort if dying and enemies are right on top of Bex
	local closeEnemies = bot:GetNearbyHeroes( 600, true, BOT_MODE_NONE )
	if J.IsRetreating( bot ) and botHP < 0.32 and #closeEnemies >= 1 then
		return BOT_ACTION_DESIRE_HIGH
	end
	if botHP < 0.22 and #closeEnemies >= 1 then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- Abort if no valid enemies or lane/neutral creeps remain within Shriek range (1100 + buffer)
	local hasHeroTarget = false
	for _, enemy in pairs( nEnemyHeroes ) do
		if IsValidLiveEnemyHero( enemy ) and J.IsInRange( bot, enemy, 1180 ) then
			hasHeroTarget = true
			break
		end
	end
	if not hasHeroTarget then
		local creeps = bot:GetNearbyCreeps( 1100, true )
		if creeps == nil or #creeps == 0 then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

-- ============================================================================
-- 1. ConsiderHowlingMass (R — The Howling Mass)
-- ============================================================================
function X.ConsiderHowlingMass()
	if not J.CanCastAbility( HowlingMass ) or IsHowlingMassActive() then
		return BOT_ACTION_DESIRE_NONE
	end

	-- Avoid wasting R right in front of an active Strong Dispel save if it's a solo skirmish,
	-- while still initiating full teamfights confidently.
	local blinkItem, blinkRange = GetReadyBlink()
	local nEngRange = ( blinkItem ~= nil ) and ( blinkRange + 350 ) or 750

	local nAliveEnemiesInEngage = {}
	for _, enemy in pairs( nEnemyHeroes ) do
		if IsValidLiveEnemyHero( enemy ) and J.IsInRange( bot, enemy, nEngRange ) then
			table.insert( nAliveEnemiesInEngage, enemy )
		end
	end

	if #nAliveEnemiesInEngage == 0 then
		return BOT_ACTION_DESIRE_NONE
	end

	-- Pre-cast R before Blinking into a multi-hero cluster (standard 4-step combo!)
	if blinkItem ~= nil and #nAliveEnemiesInEngage >= 2 then
		local nAlliesReady = J.GetAlliesNearLoc( bot:GetLocation(), 1400 )
		if #nAlliesReady >= 2 or ( isCoreRole and botHP > 0.65 ) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Teamfight initiation or counter-initiation
	if J.IsInTeamFight( bot, 1200 ) then
		local nNearEnemies = J.GetEnemiesNearLoc( bot:GetLocation(), 850 )
		if #nNearEnemies >= 2 then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Going on someone / diving enemy tower with allied support (DP-style barrier dive!)
	if J.IsGoingOnSomeone( bot ) and IsValidLiveEnemyHero( botTarget ) then
		local dist = GetUnitToUnitDistance( bot, botTarget )
		local nNearAllies = J.GetAlliesNearLoc( botTarget:GetLocation(), 1100 )
		local nNearEnemies = J.GetEnemiesNearLoc( botTarget:GetLocation(), 750 )
		if dist <= nEngRange and ( #nNearEnemies >= 2 or ( #nNearAllies >= 2 and J.IsCore( botTarget ) and J.GetHP( botTarget ) > 0.25 ) ) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- High-value survival barrier when focused in a skirmish (600/1200/1800 shield + free pathing + 100% slow resist)
	if J.IsRetreating( bot ) and not J.IsRealInvisible( bot ) and botHP < 0.45 and botHP > 0.12 then
		local nCloseEnemies = bot:GetNearbyHeroes( 700, true, BOT_MODE_NONE )
		if #nCloseEnemies >= 2 and bot:WasRecentlyDamagedByAnyHero( 2.0 ) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

-- ============================================================================
-- 1b. ConsiderBlinkInHowlingMass (Blink straight onto enemy cluster during R)
-- ============================================================================
function X.ConsiderBlinkInHowlingMass()
	if not IsHowlingMassActive() or IsEngorgingActive() or bot:IsRooted() then
		return nil, nil
	end
	-- Wait for 0.5s transform to finish so Engorge / chew aura starts immediately on arrival
	if bot:HasModifier( 'modifier_bex_howling_mass_transform' ) then
		return nil, nil
	end

	local blinkItem, blinkRange = GetReadyBlink()
	if blinkItem == nil then
		return nil, nil
	end

	local nEngorgeRadius = 350
	if Engorge ~= nil and not Engorge:IsNull() then
		local r = Engorge:GetSpecialValueInt( 'radius' )
		if r and r > 0 then nEngorgeRadius = r end
	end

	-- Find dense cluster of >=2 live enemy heroes at 380..blinkRange distance
	local nAoE = bot:FindAoELocation( true, true, bot:GetLocation(), blinkRange, nEngorgeRadius, 0, 0 )
	if nAoE ~= nil and nAoE.count >= 2 then
		local dist = GetUnitToLocationDistance( bot, nAoE.targetloc )
		if dist >= 380 and dist <= blinkRange then
			local nAlliesNear = J.GetAlliesNearLoc( nAoE.targetloc, 1300 )
			if #nAlliesNear >= 2 or botHP > 0.55 then
				return blinkItem, nAoE.targetloc
			end
		end
	end

	-- Single high-priority target when chasing in Howling Mass
	if J.IsGoingOnSomeone( bot ) and IsValidLiveEnemyHero( botTarget ) then
		local dist = GetUnitToUnitDistance( bot, botTarget )
		if dist >= 420 and dist <= blinkRange then
			local nEnemiesAtTarget = J.GetEnemiesNearLoc( botTarget:GetLocation(), 700 )
			local nAlliesAtTarget = J.GetAlliesNearLoc( botTarget:GetLocation(), 1200 )
			if #nAlliesAtTarget >= #nEnemiesAtTarget or botHP > 0.65 then
				return blinkItem, botTarget:GetLocation()
			end
		end
	end

	return nil, nil
end

-- ============================================================================
-- 2. ConsiderEngorge (Sub-ability during Howling Mass — 350 radius, 2.0s)
--    Swallowed enemies become invulnerable/hidden, pausing Radial E & ally DPS!
--    Therefore: HOLD when ahead & allies/E are bursting; USE to cancel channels,
--    neutralize high-DPS enemy cores when behind/outnumbered, peel for a dying
--    ally, trigger emergency barrier, or kidnap an isolated escaping core!
-- ============================================================================
function X.ConsiderEngorge()
	if not IsHowlingMassActive() or IsEngorgingActive() then
		return BOT_ACTION_DESIRE_NONE
	end
	if Engorge == nil or Engorge:IsNull() or Engorge:IsHidden() or not Engorge:IsFullyCastable() then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = Engorge:GetSpecialValueInt( 'radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 350 end
	local nEffectiveRadius = nRadius - 20 -- slight margin for 0.3s cast point
	local botLoc = bot:GetLocation()

	local nSwallowable = {}
	local bHasChanneling = false
	local bHasCoreThreat = false
	local bSavingLowAlly = false
	local nDyingSoonCount = 0

	local nearbyAllies = J.GetAlliesNearLoc( botLoc, 750 ) or {}
	local nHealthyBurstAllies = 0
	for _, ally in pairs( nearbyAllies ) do
		if J.IsValidHero( ally ) and ally ~= bot and ally:IsAlive() and not ally:IsIllusion() and J.GetHP( ally ) >= 0.35 then
			nHealthyBurstAllies = nHealthyBurstAllies + 1
		end
	end

	for _, enemy in pairs( nEnemyHeroes ) do
		if IsValidLiveEnemyHero( enemy ) and J.IsInRange( bot, enemy, nEffectiveRadius ) then
			table.insert( nSwallowable, enemy )
			if enemy:IsChanneling() then
				bHasChanneling = true
			end
			local eHp = J.GetHP( enemy )
			if eHp < 0.22 and nHealthyBurstAllies >= 1 then
				nDyingSoonCount = nDyingSoonCount + 1
			elseif J.IsCore( enemy ) and eHp >= 0.25 then
				bHasCoreThreat = true
			end
			for _, ally in pairs( nearbyAllies ) do
				if J.IsValidHero( ally ) and ally ~= bot and ally:IsAlive() and not ally:IsIllusion() and J.GetHP( ally ) < 0.38 then
					if enemy:GetAttackTarget() == ally or J.IsInRange( enemy, ally, 500 ) then
						bSavingLowAlly = true
					end
				end
			end
		end
	end

	if #nSwallowable == 0 then
		return BOT_ACTION_DESIRE_NONE
	end

	-- 1. Interrupt dangerous channeling immediately (Black Hole, Freezing Field, TP, Fiend's Grip, etc.)
	if bHasChanneling then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 2. Peel an attacker off a critically low ally (<38% HP)
	if bSavingLowAlly and nDyingSoonCount == 0 then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 3. Emergency survival / Lv20 barrier trigger when Bex is getting focused low
	if botHP < 0.38 and bot:WasRecentlyDamagedByAnyHero( 2.0 ) and nDyingSoonCount == 0 then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 4. Behind / outnumbered fight: shut down high-DPS enemy core(s) for 2.0s & reposition them!
	local areaFight = Strategy.EvaluateAreaFight( botLoc, 1300 )
	local bBehindOrOutnumbered = (#nEnemyHeroes > #nAllyHeroes) or (areaFight ~= nil and areaFight.enemyCount >= 1 and areaFight.ratio < 0.92)
	if bBehindOrOutnumbered and nDyingSoonCount == 0 then
		if #nSwallowable >= 2 or bHasCoreThreat then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- 5. Kidnap an isolated escaping core when Radial Shriek is not actively melting them and allies aren't bursting them
	if #nSwallowable == 1 and nDyingSoonCount == 0 and nHealthyBurstAllies <= 1 and not IsRadialShriekActive() then
		local victim = nSwallowable[1]
		if J.IsCore( victim ) and J.GetHP( victim ) >= 0.25 and J.IsRunning( victim ) then
			return BOT_ACTION_DESIRE_MODERATE
		end
	end

	-- Ahead / winning fight while Radial E & allies can kill them directly -> HOLD Engorge!
	return BOT_ACTION_DESIRE_NONE
end

-- ============================================================================
-- 3. ConsiderEldritchGrasp (W — 0.0s Instant Cast on Ally Hero / Self / Tower / Horror / Tendril)
-- ============================================================================
local function CanCastGraspOnAllyUnit( unit, nCastRange )
	if unit == nil or unit:IsNull() or not unit:IsAlive() then return false end
	if unit:IsCourier() then return false end
	if unit:HasModifier( 'modifier_bex_eldritch_grasp' ) then return false end
	if not J.IsInRange( bot, unit, nCastRange ) then return false end
	return true
end

local function ScoreGraspAnchor( anchor, nTentacleRange, bonusWeight )
	local anchorLoc = anchor:GetLocation()
	local score = 0
	local count = 0
	for _, enemy in pairs( nEnemyHeroes ) do
		if IsValidLiveEnemyHero( enemy ) then
			local d = GetUnitToLocationDistance( enemy, anchorLoc )
			if d <= nTentacleRange - 15 then
				count = count + 1
				local w = GetMadnessTargetScore( enemy )
				if J.IsRealInvisible( enemy ) then
					w = w + 1.5 -- Eldritch Grasp provides True Sight reveal!
				end
				score = score + w
			end
		end
	end
	if count == 0 then return 0, 0 end
	return score + bonusWeight, count
end

function X.ConsiderEldritchGrasp()
	if not J.CanCastAbility( EldritchGrasp ) then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nRawCastRange = EldritchGrasp:GetCastRange()
	if nRawCastRange == nil or nRawCastRange <= 0 then nRawCastRange = 700 end
	local nCastRange = ( IsConeShriekActive() or bot:IsRooted() ) and nRawCastRange or J.GetProperCastRange( false, bot, nRawCastRange )
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 700 end
	local nTentacleRange = EldritchGrasp:GetSpecialValueInt( 'tentacle_range' )
	if nTentacleRange == nil or nTentacleRange <= 0 then nTentacleRange = 475 end

	local nManaCost = EldritchGrasp:GetManaCost()
	local fManaAfter = J.GetManaAfter( nManaCost )
	local fManaThreshold = J.GetManaThreshold( bot, nManaCost, { HowlingMass, CosmicHorrors } )

	local bestAnchor = nil
	local bestScore = 0
	local bestCount = 0

	-- Candidate 1: Self (top priority during Howling Mass dive or when enemies jump Bex!)
	if CanCastGraspOnAllyUnit( bot, nCastRange ) then
		local selfBonus = IsHowlingMassActive() and 2.5 or 0.4
		local sc, cnt = ScoreGraspAnchor( bot, nTentacleRange, selfBonus )
		if sc > bestScore then
			bestScore, bestCount, bestAnchor = sc, cnt, bot
		end
	end

	-- Candidate 2: Allied Towers (anti-dive pull under tower!)
	local nAllyTowers = bot:GetNearbyTowers( nCastRange, false )
	if nAllyTowers ~= nil then
		for _, tower in pairs( nAllyTowers ) do
			if J.IsValidBuilding( tower ) and CanCastGraspOnAllyUnit( tower, nCastRange ) then
				local sc, cnt = ScoreGraspAnchor( tower, nTentacleRange, 1.8 )
				if sc > bestScore then
					bestScore, bestCount, bestAnchor = sc, cnt, tower
				end
			end
		end
	end

	-- Candidate 3: Allied Heroes (initiating melee offlaners, diving allies, or allies being jumped)
	for _, ally in pairs( nAllyHeroes ) do
		if ally ~= bot and J.IsValidHero( ally ) and not J.IsSuspiciousIllusion( ally )
		and CanCastGraspOnAllyUnit( ally, nCastRange )
		then
			local allyBonus = ( J.IsGoingOnSomeone( ally ) or ally:GetAttackRange() < 320 ) and 0.9 or 0.5
			local sc, cnt = ScoreGraspAnchor( ally, nTentacleRange, allyBonus )
			if sc > bestScore then
				bestScore, bestCount, bestAnchor = sc, cnt, ally
			end
		end
	end

	-- Candidate 4: Bex's Cosmic Horrors & Aghs Tendril from Beyond (anchor on chasing summons!)
	if bestCount == 0 then
		local nAllyUnits = GetUnitList( UNIT_LIST_ALLIED_OTHER )
		if nAllyUnits ~= nil then
			for _, u in pairs( nAllyUnits ) do
				if u ~= nil and not u:IsNull() and u:IsAlive() then
					local uName = u:GetUnitName()
					if ( uName == 'npc_dota_bex_cosmic_horror'
						or uName == 'npc_dota_bex_cosmic_horror_lesser'
						or uName == 'npc_dota_bex_tendril' )
					and CanCastGraspOnAllyUnit( u, nCastRange )
					then
						local sc, cnt = ScoreGraspAnchor( u, nTentacleRange, 0.3 )
						if sc > bestScore then
							bestScore, bestCount, bestAnchor = sc, cnt, u
						end
					end
				end
			end
		end
	end

	if bestAnchor == nil or bestCount == 0 then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	-- High desire for multi-enemy grasp, Howling Mass self-grasp, or anti-dive tower grasp
	if bestCount >= 2 or ( bestAnchor == bot and IsHowlingMassActive() ) or bestAnchor:IsBuilding() then
		return BOT_ACTION_DESIRE_HIGH, bestAnchor
	end

	-- Single-target grasp during engagement, laning trade, or retreat peel
	if J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot, 1200 ) or J.IsRetreating( bot ) then
		if fManaAfter > fManaThreshold or bestScore >= 2.2 then
			return BOT_ACTION_DESIRE_MODERATE, bestAnchor
		end
	elseif J.IsLaning( bot ) and fManaAfter > 0.45 and bestScore >= 1.8 then
		return BOT_ACTION_DESIRE_MODERATE, bestAnchor
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- ============================================================================
-- 4. ConsiderCosmicHorrors (Q — 900 range, min 200, 1.05s total delay, 275 AoE)
-- ============================================================================
function X.ConsiderCosmicHorrors()
	if not J.CanCastAbility( CosmicHorrors ) then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nRawCastRange = CosmicHorrors:GetCastRange()
	if nRawCastRange == nil or nRawCastRange <= 0 then nRawCastRange = 900 end
	local nCastRange = bot:IsRooted() and nRawCastRange or J.GetProperCastRange( false, bot, nRawCastRange )
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 900 end
	local nMinRange = CosmicHorrors:GetSpecialValueInt( 'min_range' )
	if nMinRange == nil or nMinRange <= 0 then nMinRange = 200 end
	local nRadius = CosmicHorrors:GetSpecialValueInt( 'impact_radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 275 end
	local fCastPoint = CosmicHorrors:GetCastPoint() or 0.3
	local fTravelTime = CosmicHorrors:GetSpecialValueFloat( 'projectile_travel_time' )
	if fTravelTime == nil or fTravelTime <= 0 then fTravelTime = 0.75 end
	local fTotalDelay = fCastPoint + fTravelTime -- 1.05s fixed arrival time!

	local nManaCost = CosmicHorrors:GetManaCost()
	local fManaAfter = J.GetManaAfter( nManaCost )
	local fManaThreshold1 = J.GetManaThreshold( bot, nManaCost, { HowlingMass, Shriek } )
	local fManaThreshold2 = J.GetManaThreshold( bot, nManaCost, { HowlingMass, Shriek, EldritchGrasp } )

	-- 1. Multi-hero AoE root + multiple Cosmic Horrors!
	local nAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, fTotalDelay, 0 )
	if nAoE ~= nil and nAoE.count >= 2 then
		local loc = ClampCosmicHorrorLoc( nAoE.targetloc, nCastRange, nMinRange )
		return BOT_ACTION_DESIRE_HIGH, loc
	end

	-- 2. Guaranteed / high-value single-target follow-up (stunned/slowed/latched/high-Madness/channeling)
	local bestTarget = nil
	local bestScore = 0
	for _, enemy in pairs( nEnemyHeroes ) do
		if IsValidLiveEnemyHero( enemy ) and J.IsInRange( bot, enemy, nCastRange + nRadius * 0.4 ) then
			local sc = GetMadnessTargetScore( enemy )
			if J.IsDisabled( enemy ) or enemy:HasModifier( 'modifier_bex_eldritch_grasp_latch' ) or enemy:HasModifier( 'modifier_bex_howling_mass_ejection_knockback' ) then
				sc = sc + 1.4
			end
			if sc > bestScore then
				bestScore = sc
				bestTarget = enemy
			end
		end
	end

	if bestTarget ~= nil and ( J.IsInTeamFight( bot, 1200 ) or J.IsGoingOnSomeone( bot ) or IsHowlingMassActive() ) then
		local leadDelay = ( J.IsDisabled( bestTarget ) or bestTarget:IsChanneling() ) and 0.25 or fTotalDelay
		local vLoc = ClampCosmicHorrorLoc( J.GetCorrectLoc( bestTarget, leadDelay ), nCastRange, nMinRange )
		return BOT_ACTION_DESIRE_HIGH, vLoc
	end

	-- 3. Retreat peel: root chasing enemy hero + spawn Horror to body-block/harass
	if J.IsRetreating( bot ) and not J.IsRealInvisible( bot ) then
		for _, enemy in pairs( nEnemyHeroes ) do
			if IsValidLiveEnemyHero( enemy ) and J.IsInRange( bot, enemy, nCastRange )
			and bot:WasRecentlyDamagedByHero( enemy, 3.0 )
			then
				local vLoc = ClampCosmicHorrorLoc( J.GetCorrectLoc( enemy, 0.7 ), nCastRange, nMinRange )
				return BOT_ACTION_DESIRE_HIGH, vLoc
			end
		end
	end

	-- 4. Laning harass: hit enemy laner (especially melee cores + lane creeps together!)
	if J.IsLaning( bot ) and fManaAfter > 0.35 and bestTarget ~= nil and J.IsInRange( bot, bestTarget, nCastRange ) then
		local vLoc = ClampCosmicHorrorLoc( J.GetCorrectLoc( bestTarget, fTotalDelay * 0.8 ), nCastRange, nMinRange )
		return BOT_ACTION_DESIRE_MODERATE, vLoc
	end

	-- 5. Waveclear / Pushing / Defending / Farming (spawns Horrors on creeps too!)
	--    Trust Desire layer: once in J.IsFarming(bot), Pos 1-5 all clear waves & neutral camps freely.
	if ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsFarming( bot ) )
	and fManaAfter > math.max( 0.38, fManaThreshold2 )
	then
		local nCreepAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, fTotalDelay * 0.5, 0 )
		if nCreepAoE ~= nil and nCreepAoE.count >= 3 then
			local loc = ClampCosmicHorrorLoc( nCreepAoE.targetloc, nCastRange, nMinRange )
			return BOT_ACTION_DESIRE_MODERATE, loc
		end

		if J.IsFarming( bot ) then
			local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
			local hValidNeutrals = {}
			if nNeutralCreeps ~= nil then
				for _, creep in pairs( nNeutralCreeps ) do
					if J.IsValid( creep ) and J.CanBeAttacked( creep ) and not J.IsRoshan( creep ) then
						table.insert( hValidNeutrals, creep )
					end
				end
			end
			if #hValidNeutrals >= 1 then
				local bestCluster = nil
				local hasAncientOrBig = false
				for _, creep in pairs( hValidNeutrals ) do
					local cluster = {}
					local clusterHasBig = false
					for _, other in pairs( hValidNeutrals ) do
						if GetUnitToUnitDistance( creep, other ) <= nRadius then
							table.insert( cluster, other )
							if other:IsAncientCreep() or other:GetHealth() >= 550 then
								clusterHasBig = true
							end
						end
					end
					if bestCluster == nil or #cluster > #bestCluster or ( #cluster == #bestCluster and clusterHasBig and not hasAncientOrBig ) then
						bestCluster = cluster
						hasAncientOrBig = clusterHasBig
					end
				end
				if bestCluster ~= nil and ( #bestCluster >= 2 or ( #bestCluster == 1 and hasAncientOrBig ) ) then
					local loc = ClampCosmicHorrorLoc( J.GetCenterOfUnits( bestCluster ), nCastRange, nMinRange )
					return BOT_ACTION_DESIRE_MODERATE, loc
				end
			end
		end
	end

	-- 6. Roshan / Tormentor DPS + Horror tanking
	if ( J.IsDoingRoshan( bot ) or J.IsDoingTormentor( bot ) ) and fManaAfter > fManaThreshold1 then
		if J.IsValidTarget( botTarget ) and J.IsInRange( bot, botTarget, nCastRange ) then
			local loc = ClampCosmicHorrorLoc( botTarget:GetLocation(), nCastRange, nMinRange )
			return BOT_ACTION_DESIRE_MODERATE, loc
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- ============================================================================
-- 5a. ConsiderShriekRadial (E during Howling Mass — NO_TARGET 360° 550 AoE!)
-- ============================================================================
function X.ConsiderShriekRadial()
	if not IsHowlingMassActive() or IsRadialShriekActive() then
		return BOT_ACTION_DESIRE_NONE, nil
	end
	if not J.CanCastAbility( Shriek ) then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nRadius = Shriek:GetSpecialValueInt( 'radial_blast_radius' )
	if nRadius == nil or nRadius <= 0 then nRadius = 550 end

	-- Wait until at least 1 LIVE (non-Engorge-invulnerable, non-magic-immune) enemy hero is in 550 AoE
	local nLiveInRange = 0
	for _, enemy in pairs( nEnemyHeroes ) do
		if IsValidLiveEnemyHero( enemy ) and J.IsInRange( bot, enemy, nRadius - 25 ) then
			nLiveInRange = nLiveInRange + 1
		end
	end

	if nLiveInRange >= 1 then
		return BOT_ACTION_DESIRE_HIGH, nil
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- ============================================================================
-- 5b. ConsiderShriekCone (E outside Howling Mass — POINT 1100 range, 4.0s cone)
-- ============================================================================
function X.ConsiderShriekCone()
	if IsHowlingMassActive() or IsConeShriekActive() then
		return BOT_ACTION_DESIRE_NONE, nil
	end
	if not J.CanCastAbility( Shriek ) then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	-- Don't root/disarm self in melee danger while low HP
	local nDangerClose = bot:GetNearbyHeroes( 425, true, BOT_MODE_NONE )
	if J.IsRetreating( bot ) or ( botHP < 0.35 and #nDangerClose >= 1 ) then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nRawCastRange = Shriek:GetCastRange()
	if nRawCastRange == nil or nRawCastRange <= 0 then nRawCastRange = 1100 end
	local nCastRange = bot:IsRooted() and nRawCastRange or J.GetProperCastRange( false, bot, nRawCastRange )
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 1100 end
	local nConeEndWidth = Shriek:GetSpecialValueInt( 'projectile_width_end' )
	if nConeEndWidth == nil or nConeEndWidth <= 0 then nConeEndWidth = 300 end

	local nManaCost = Shriek:GetManaCost()
	local fManaAfter = J.GetManaAfter( nManaCost )
	local fManaThreshold = J.GetManaThreshold( bot, nManaCost, { HowlingMass, CosmicHorrors } )

	-- 1. Multi-hero cone blast in teamfights
	local nAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 100, nConeEndWidth * 0.85, 0.3, 0 )
	if nAoE ~= nil and nAoE.count >= 2 then
		local nValidCount = 0
		for _, enemy in pairs( nEnemyHeroes ) do
			if IsValidLiveEnemyHero( enemy ) and GetUnitToLocationDistance( enemy, nAoE.targetloc ) <= nConeEndWidth then
				nValidCount = nValidCount + 1
			end
		end
		if nValidCount >= 2 then
			return BOT_ACTION_DESIRE_HIGH, nAoE.targetloc
		end
	end

	-- 2. Single priority target (especially rooted by Q, latched by W, stunned, or >=40 Madness!)
	if J.IsInTeamFight( bot, 1200 ) or J.IsGoingOnSomeone( bot ) then
		local bestEnemy = nil
		local bestScore = 0
		for _, enemy in pairs( nEnemyHeroes ) do
			if IsValidLiveEnemyHero( enemy ) and J.IsInRange( bot, enemy, nCastRange - 120 ) then
				local sc = GetMadnessTargetScore( enemy )
				if enemy:HasModifier( 'modifier_bex_cosmic_horrors_rooted' )
				or enemy:HasModifier( 'modifier_bex_eldritch_grasp_latch' )
				or J.IsDisabled( enemy )
				then
					sc = sc + 1.5
				end
				if sc > bestScore then
					bestScore = sc
					bestEnemy = enemy
				end
			end
		end
		if bestEnemy ~= nil and bestScore >= 1.6 then
			return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc( bestEnemy, 0.4 )
		end
	end

	-- 3a. Core Laning: secure contested or out-of-range ranged/siege creeps with Shriek Cone
	local bCore = J.IsCore( bot )
	local bSupYieldLane = J.IsLaning( bot ) and not bCore and J.IsThereNonSelfCoreNearby( 1200 )
	if J.IsLaning( bot ) and bCore
	and #nDangerClose == 0
	and fManaAfter > math.max( 0.40, fManaThreshold )
	then
		local nShriekDPS = Shriek:GetLevel() * 50
		local nLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange - 150, true )
		if nLaneCreeps ~= nil then
			for _, creep in pairs( nLaneCreeps ) do
				if J.IsValid( creep )
				and J.CanBeAttacked( creep )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and ( J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep ) )
				and J.WillMagicKillTarget( bot, creep, nShriekDPS * 1.5, 0.5 )
				and ( #nEnemyHeroes >= 1 or GetUnitToUnitDistance( bot, creep ) > bot:GetAttackRange() + 50 )
				then
					return BOT_ACTION_DESIRE_MODERATE, creep:GetLocation()
				end
			end
		end
	end

	-- 3b. Farming (Trust Desire layer: once in J.IsFarming(bot), Pos 1-5 share the same efficient wave & neutral thresholds!)
	if J.IsFarming( bot )
	and #nDangerClose == 0
	and fManaAfter > math.max( 0.35, fManaThreshold )
	and Shriek:GetLevel() >= 2
	then
		local nCreepAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange - 150, nConeEndWidth * 0.75, 0.3, 0 )
		if nCreepAoE ~= nil and nCreepAoE.count >= 3 then
			return BOT_ACTION_DESIRE_MODERATE, nCreepAoE.targetloc
		end

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange - 150 )
		local hValidNeutrals = {}
		if nNeutralCreeps ~= nil then
			for _, creep in pairs( nNeutralCreeps ) do
				if J.IsValid( creep ) and J.CanBeAttacked( creep ) and not J.IsRoshan( creep ) then
					table.insert( hValidNeutrals, creep )
				end
			end
		end
		if #hValidNeutrals >= 1 then
			local nClusterRadius = nConeEndWidth * 0.85
			local bestCluster = nil
			local hasAncientOrBig = false
			for _, creep in pairs( hValidNeutrals ) do
				local cluster = {}
				local clusterHasBig = false
				for _, other in pairs( hValidNeutrals ) do
					if GetUnitToUnitDistance( creep, other ) <= nClusterRadius then
						table.insert( cluster, other )
						if other:IsAncientCreep() or other:GetHealth() >= 550 then
							clusterHasBig = true
						end
					end
				end
				if bestCluster == nil or #cluster > #bestCluster or ( #cluster == #bestCluster and clusterHasBig and not hasAncientOrBig ) then
					bestCluster = cluster
					hasAncientOrBig = clusterHasBig
				end
			end
			if bestCluster ~= nil and ( #bestCluster >= 2 or ( #bestCluster == 1 and hasAncientOrBig ) ) then
				return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits( bestCluster )
			end
		end
	end

	-- 3c. Laning / Pushing / Defending waveclear (Pos 4/5 yield lane CS when an allied core is within 1200!)
	if ( J.IsLaning( bot ) or J.IsPushing( bot ) or J.IsDefending( bot ) )
	and not bSupYieldLane
	and #nDangerClose == 0
	and fManaAfter > math.max( 0.35, fManaThreshold )
	and Shriek:GetLevel() >= 2
	then
		local nCreepAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange - 150, nConeEndWidth * 0.75, 0.3, 0 )
		if nCreepAoE ~= nil and ( nCreepAoE.count >= 4 or ( bCore and nCreepAoE.count >= 3 ) ) then
			return BOT_ACTION_DESIRE_MODERATE, nCreepAoE.targetloc
		end
	end

	-- 4. Roshan / Tormentor high sustained magic DPS (up to 800 magic damage per cast!)
	if ( J.IsDoingRoshan( bot ) or J.IsDoingTormentor( bot ) ) and fManaAfter > fManaThreshold then
		if J.IsValidTarget( botTarget ) and J.IsInRange( bot, botTarget, nCastRange - 150 ) then
			return BOT_ACTION_DESIRE_MODERATE, botTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- ============================================================================
-- 6. ConsiderTendril (D — Aghanim's Scepter Tendril from Beyond, 900 range, 800 attack range)
-- ============================================================================
function X.ConsiderTendril()
	if Tendril == nil or Tendril:IsNull() or Tendril:IsHidden() or not J.CanCastAbility( Tendril ) then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nRawCastRange = Tendril:GetCastRange()
	if nRawCastRange == nil or nRawCastRange <= 0 then nRawCastRange = 900 end
	local nCastRange = bot:IsRooted() and nRawCastRange or J.GetProperCastRange( false, bot, nRawCastRange )
	if nCastRange == nil or nCastRange <= 0 then nCastRange = 900 end
	local nAttackRange = Tendril:GetSpecialValueInt( 'attack_range' )
	if nAttackRange == nil or nAttackRange <= 0 then nAttackRange = 800 end

	-- Place in teamfight where >=2 enemies are inside its 800 attack range (offset slightly toward Bex so it's harder to focus down)
	local nAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nAttackRange * 0.65, 0.3, 0 )
	if nAoE ~= nil and nAoE.count >= 2 then
		local vLoc = J.VectorTowards( nAoE.targetloc, bot:GetLocation(), 200 )
		if GetUnitToLocationDistance( bot, vLoc ) > nCastRange then
			vLoc = J.VectorTowards( bot:GetLocation(), nAoE.targetloc, nCastRange )
		end
		return BOT_ACTION_DESIRE_HIGH, vLoc
	end

	-- Place in intense teamfight / siege / Roshan skirmish even around 1 high-Madness core if allies are fighting
	if J.IsInTeamFight( bot, 1200 ) and IsValidLiveEnemyHero( botTarget ) and J.IsInRange( bot, botTarget, nCastRange ) then
		local vLoc = J.VectorTowards( botTarget:GetLocation(), bot:GetLocation(), 250 )
		return BOT_ACTION_DESIRE_MODERATE, vLoc
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

return X
