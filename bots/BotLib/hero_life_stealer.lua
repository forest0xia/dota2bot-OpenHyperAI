local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

-- 7.42 Talents:
--   t10: [2] +15 Movement Speed (essential for chasing; pairs with Sabatons!)
--   t15: [4] special_bonus_unique_lifestealer_4
--   t20: [6] +25% Open Wounds lifesteal
--   t25: [7] +1.0% Feast damage/lifesteal
local tTalentTreeList = {
	['t25'] = {0, 10},
	['t20'] = {10, 0},
	['t15'] = {10, 0},
	['t10'] = {10, 0},
}

-- 7.42 Ability slots: 1=Rage (no AS, pure MS+Debuff Immunity), 2=Open Wounds, 3=Feast, 6=Infest
-- Max Feast (3) first for lane sustain & %maxHP physical damage, then max Rage (1) for 6s duration + 15% MS!
local tAllAbilityBuildList = {
	{3,1,3,2,3,6,3,1,1,1,2,6,2,2,6}, -- pos1/2/3
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )
local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

-- Default balanced Lifestealer build (dynamically tailored after Phase Boots & mid-game by GetDynamicBuyList):
-- Opener: Orb of Frost + Phase Boots -> Radiance -> Yasha -> S&Y/Manta -> Armlet -> Sabatons of Mordiggian -> Basher -> AC -> Abyssal -> BKB
-- (NEVER rush 2000g Sabatons recipe 2nd item, NEVER double-boots with Travel Boots, NO mid-game Aghs!)
local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_quelling_blade",
	"item_double_branches",
	"item_orb_of_frost",       -- Early slow/chase opener
	"item_magic_wand",
	"item_phase_boots",        -- Core chasing boot (upgrades into Sabatons of Mordiggian later!)
	"item_radiance",           -- 7.42 #1 mid-game farm & fight accelerator
	"item_yasha",              -- Cost-efficient chase MS
	"item_sange_and_yasha",    -- Dynamically swaps to item_manta vs enemy silences
	"item_armlet",             -- Pre-component for Sabatons (moved earlier when behind vs man-fighters)
	"item_berserkers_sabatons",-- Unlimited-duration super Phase Boots (+20% MS + 40% slow resist) — NO Travel Boots!
	"item_basher",             -- Stops enemy TPs, upgrades into Abyssal Blade
	"item_assault",            -- Attack speed + armor + -armor (amplifies Feast physical damage!)
	"item_aghanims_shard",     -- High-value Infest Open Wounds / burst upgrade
	"item_abyssal_blade",      -- BKB-piercing lockdown
	"item_black_king_bar",     -- Combined debuff immunity with Rage
	"item_moon_shard",         -- Attack speed multiplier for Feast
	"item_ultimate_scepter_2", -- Ultra-late slotless luxury only (NEVER mid-game!)
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']
sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
	'item_priest_outfit',
	"item_mekansm",
	"item_glimmer_cape",
	"item_guardian_greaves",
	"item_spirit_vessel",
	"item_pipe",
	"item_basher",
	"item_assault",
	"item_aghanims_shard",
	"item_abyssal_blade",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = sRoleItemsBuyList['pos_4']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_sange_and_yasha",
	"item_quelling_blade",

	"item_manta",
	"item_quelling_blade",

	"item_berserkers_sabatons",
	"item_orb_of_frost",

	"item_basher",
	"item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

-- ----------------------------------------------------------------------------
-- Dynamic Post-Phase-Boots & Enemy-Lineup Itemization (called by aba_counter_items)
--   1. Opener: Orb of Frost -> Phase Boots.
--   2. Big snowball lead -> Radiance (farms fast AND fights with Infest! Never pair with Mjollnir!).
--   3. Even/Behind fighting -> Basher (stops TPs) + Yasha -> Manta (if enemy silences) or S&Y;
--      Armlet before Basher ONLY when behind against heavy man-fighters;
--      Sabatons of Mordiggian comes AFTER Basher + Yasha (2000g recipe too steep as 2nd item; NO Travel Boots!).
--   4. Feast physical amp & attack speed -> Desolator / Assault Cuirass / Moon Shard (or Mjollnir without Radiance).
--   5. Enemy Glimmer Capes / saves -> Nullifier; Evasion -> MKB; Extreme chain-CC -> BKB (13-16s spell immunity);
--      Mega-regen (Alchemist/DK/Huskar/Necro/Morph/Bristle) -> Skadi (skip Skadi otherwise!).
--   6. Aghanim's Shard mid-late; NO mid-game Aghanim's Scepter (only ultra-late slotless Scepter 2).
-- ----------------------------------------------------------------------------
function X.GetDynamicBuyList(hBot, enemyProfile, baseList)
	local pos = J.GetPosition(hBot) or 1
	if pos >= 4 then
		return baseList
	end

	local p = enemyProfile or {
		hardDisableScore = 2.0,
		magicBurstCount = 1,
		physCarryCount = 1,
		evasionCount = 0,
		regenHealCount = 0,
		megaRegenCount = 0,
		passiveBreakCount = 0,
		silenceCount = 0,
		glimmerSaveCount = 0,
		liveGlimmerCount = 0,
	}

	local econ = Strategy.GetTeamEconomySummary()
	local nwDiff = (econ and econ.totalLead) or 0
	local now = DotaTime()
	local hasRadianceAlready = J.HasItem(hBot, "item_radiance")
	local isSnowballing = hasRadianceAlready or (now >= 6 * 60 and nwDiff >= 3000)
	local isBehind = (now >= 6 * 60 and nwDiff <= -1500)

	local build = {
		"item_tango",
		"item_quelling_blade",
		"item_double_branches",
		"item_orb_of_frost",
		"item_magic_wand",
		"item_phase_boots",
	}

	local added = { item_phase_boots = true }
	-- Reserve 3 mandatory final core slots: item_berserkers_sabatons, yashaUpgrade, and item_abyssal_blade.
	-- Starter items, consumed pre-components (phase_boots, armlet, yasha, basher), and slotless upgrades
	-- (aghanims_shard, moon_shard, ultimate_scepter_2) do not consume final coreSlots.
	local coreSlots = 3
	local function AddUnique(itemName)
		if itemName ~= nil and not added[itemName] then
			added[itemName] = true
			build[#build + 1] = itemName
		end
	end

	local function AddSituationalCore(itemName)
		if coreSlots < 6 and itemName ~= nil and not added[itemName] then
			AddUnique(itemName)
			coreSlots = coreSlots + 1
		end
	end

	local yashaUpgrade = (p.silenceCount >= 1) and "item_manta" or "item_sange_and_yasha"

	if isSnowballing then
		-- Big lead: Radiance accelerates farm AND works as a fighting item with Infest!
		AddSituationalCore("item_radiance")
		AddUnique("item_yasha")
		AddUnique(yashaUpgrade)
		AddUnique("item_basher")
		AddUnique("item_armlet")
		AddUnique("item_berserkers_sabatons")
	elseif isBehind and p.physCarryCount >= 2 then
		-- Behind vs heavy front-line man-fighters: Armlet first to win trades, then Basher + Yasha -> Sabatons
		AddUnique("item_armlet")
		AddUnique("item_basher")
		AddUnique("item_yasha")
		AddUnique(yashaUpgrade)
		AddUnique("item_berserkers_sabatons")
	else
		-- Standard / Comeback chasing path: Basher (stops TPs!) + Yasha (cheap chase MS) -> Manta/S&Y -> Armlet -> Sabatons
		AddUnique("item_basher")
		AddUnique("item_yasha")
		AddUnique(yashaUpgrade)
		AddUnique("item_armlet")
		AddUnique("item_berserkers_sabatons")
	end

	-- Enemy stacking Glimmer Capes / defensive saves -> Nullifier right after core chase/basher!
	if (p.liveGlimmerCount or 0) >= 2 or (p.glimmerSaveCount or 0) >= 3 then
		AddSituationalCore("item_nullifier")
	end

	-- Extreme enemy chain-CC (4.0+ hard disable score): BKB gives 13-16s combined spell immunity with Rage!
	if (p.hardDisableScore or 0) >= 4.0 then
		AddSituationalCore("item_black_king_bar")
	end

	-- Evasion counter -> MKB
	if (p.evasionCount or 0) >= 1 then
		AddSituationalCore("item_monkey_king_bar")
	end

	-- Core Feast physical damage amp & attack speed: Assault Cuirass!
	AddSituationalCore("item_assault")

	-- Ultra-high regen counter (Alchemist / DK / Huskar / Necro / Morph / Bristle ONLY — never build Skadi otherwise!)
	if (p.megaRegenCount or 0) >= 1 then
		AddSituationalCore("item_skadi")
	end

	-- Non-Radiance snowball armor shred
	if not added["item_radiance"] and not isBehind and (p.physCarryCount or 0) <= 2 and (p.evasionCount or 0) == 0 then
		AddSituationalCore("item_desolator")
	end

	-- Mid-late high-value Shard + Abyssal lockdown
	AddUnique("item_aghanims_shard")
	AddUnique("item_abyssal_blade")

	-- Attack speed finisher: Mjollnir ONLY if we did NOT build Radiance, else Moon Shard!
	if not added["item_radiance"] and (p.physCarryCount or 0) >= 3 and not added["item_desolator"] then
		AddSituationalCore("item_mjollnir")
	end
	for _, fallbackItem in ipairs({ "item_black_king_bar", "item_butterfly", "item_nullifier" }) do
		if coreSlots < 6 then
			AddSituationalCore(fallbackItem)
		end
	end
	AddUnique("item_moon_shard")

	-- Ultra-late slotless luxury (NEVER mid-game Aghs!)
	AddUnique("item_ultimate_scepter_2")

	return build
end

-- Allied gap-closers / initiators ideal for Lifestealer Infest bomb delivery
local INFEST_TAXI_HEROES = {
	npc_dota_hero_axe                = true,
	npc_dota_hero_centaur            = true,
	npc_dota_hero_slardar            = true,
	npc_dota_hero_spirit_breaker     = true,
	npc_dota_hero_earthshaker        = true,
	npc_dota_hero_sand_king          = true,
	npc_dota_hero_storm_spirit       = true,
	npc_dota_hero_ember_spirit       = true,
	npc_dota_hero_void_spirit        = true,
	npc_dota_hero_puck               = true,
	npc_dota_hero_primal_beast       = true,
	npc_dota_hero_magnataur          = true,
	npc_dota_hero_mars               = true,
	npc_dota_hero_tiny               = true,
	npc_dota_hero_tusk               = true,
	npc_dota_hero_marci              = true,
	npc_dota_hero_night_stalker      = true,
	npc_dota_hero_rattletrap         = true,
	npc_dota_hero_dawnbreaker        = true,
	npc_dota_hero_legion_commander   = true,
	npc_dota_hero_queenofpain        = true,
	npc_dota_hero_antimage           = true,
	npc_dota_hero_pangolier          = true,
	npc_dota_hero_riki               = true,
	npc_dota_hero_kez                = true,
}

local botTarget
local nAllyHeroes, nEnemyHeroes

function X.MinionThink(hMinionUnit)
	-- In Patch 7.42 server.dll:
	--   * CDOTA_Modifier_Life_Stealer_Infest_Creep auto-controls infested creeps (no legacy life_stealer_control)
	--     and grants a copy of `life_stealer_consume` directly to the creep.
	--   * CDOTA_Bot::UpdateMinionList skips all real heroes, so MinionThink ONLY receives infested creeps
	--     and illusions (e.g. Manta Style). Hero hosts are exited via bot:Action_UseAbility(Consume) in SkillsComplement.
	local hConsume = hMinionUnit:GetAbilityByName('life_stealer_consume')
	if hConsume ~= nil and not hConsume:IsNull()
		and (hMinionUnit:HasModifier('modifier_life_stealer_infest_creep') or J.CanCastAbility(hConsume))
	then
		local botHp = J.GetHP(bot)
		if bot._infestTime == nil then bot._infestTime = DotaTime() end
		local nInfestDuration = DotaTime() - bot._infestTime
		local bCanConsume = J.CanCastAbility(hConsume)

		local nNearbyEnemy = hMinionUnit:GetNearbyHeroes(1200, true, BOT_MODE_NONE) or {}
		local nCloseEnemy = hMinionUnit:GetNearbyHeroes(540, true, BOT_MODE_NONE) or {}
		local nNearbyAlly = hMinionUnit:GetNearbyHeroes(1200, false, BOT_MODE_NONE) or {}
		local allyCount = 1
		for _, a in ipairs(nNearbyAlly) do
			if a ~= bot and J.IsValidHero(a) and not J.IsSuspiciousIllusion(a) then
				allyCount = allyCount + 1
			end
		end
		local enemyCount = 0
		for _, e in ipairs(nNearbyEnemy) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) then
				enemyCount = enemyCount + 1
			end
		end

		if bCanConsume then
			-- 1. Hard anti-stuck timeout on creep host (allow brief extra flee time only if critically low HP near enemies)
			if nInfestDuration >= 15.0 or (nInfestDuration >= 12.0 and (botHp >= 0.45 or enemyCount == 0)) then
				hMinionUnit:Action_UseAbility(hConsume)
				return
			end

			-- 2. Pop out at fountain once healthy
			if botHp >= 0.85 and (hMinionUnit:HasModifier('modifier_fountain_aura_buff') or hMinionUnit:DistanceFromFountain() < 1200) then
				hMinionUnit:Action_UseAbility(hConsume)
				return
			end

			-- 3. Burst onto close enemies when healthy and numbers are favorable
			if #nCloseEnemy >= 1 and botHp >= 0.62 and allyCount >= enemyCount then
				hMinionUnit:Action_UseAbility(hConsume)
				return
			end

			-- 4. Safe & healed: exit host promptly so we don't waste farm/tempo
			if enemyCount == 0 and botHp >= 0.84 and nInfestDuration >= 1.5 then
				hMinionUnit:Action_UseAbility(hConsume)
				return
			end
			if botHp >= 0.92 and nInfestDuration >= 3.0 and allyCount >= enemyCount then
				hMinionUnit:Action_UseAbility(hConsume)
				return
			end
		end

		-- Steer infested creep: toward favorable teamfight when healthy, otherwise toward fountain
		local nTeamFightLocation = J.GetTeamFightLocation(bot)
		if nTeamFightLocation ~= nil and botHp >= 0.70 and allyCount >= enemyCount then
			hMinionUnit:Action_MoveToLocation(nTeamFightLocation)
		else
			hMinionUnit:Action_MoveToLocation(J.GetTeamFountain())
		end
		return
	end

	Minion.MinionThink(hMinionUnit)
end

local Rage       = bot:GetAbilityByName('life_stealer_rage')
local OpenWounds = bot:GetAbilityByName('life_stealer_open_wounds')
local Infest     = bot:GetAbilityByName('life_stealer_infest')
local Consume    = bot:GetAbilityByName('life_stealer_consume')

local RageDesire
local OpenWoundsDesire, OpenWoundsTarget
local InfestDesire, InfestTarget
local ConsumeDesire

local bAttacking = false
local botHP

function X.SkillsComplement()
	-- Re-fetch ability handles each tick for safety
	Rage       = bot:GetAbilityByName('life_stealer_rage')
	OpenWounds = bot:GetAbilityByName('life_stealer_open_wounds')
	Infest     = bot:GetAbilityByName('life_stealer_infest')
	Consume    = bot:GetAbilityByName('life_stealer_consume')

	bAttacking = J.IsAttacking(bot)
	botHP = J.GetHP(bot)
	botTarget = J.GetProperTarget(bot)
	nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE) or {}
	nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE) or {}

	-- While infested, AbilityUsageThink() reaches here because ability_item_usage_generic exempts
	-- modifier_life_stealer_infest from the bot:IsInvulnerable() gate. Handle Consume exclusively and return.
	if bot:HasModifier('modifier_life_stealer_infest') then
		if bot._infestTime == nil then
			bot._infestTime = DotaTime()
			if bot._pendingInfestTime ~= nil and (DotaTime() - bot._pendingInfestTime) <= 8.0 then
				bot._infestHostUnit = bot._pendingInfestHostUnit
				bot._infestHostType = bot._pendingInfestHostType
			end
			bot._pendingInfestTime = nil
			bot._pendingInfestHostUnit = nil
			bot._pendingInfestHostType = nil
		end
		ConsumeDesire = X.ConsiderConsume()
		if ConsumeDesire > 0 and Consume ~= nil and not Consume:IsNull() and not Consume:IsHidden() then
			bot:Action_UseAbility(Consume)
		end
		return
	else
		bot._infestTime = nil
		bot._infestHostType = nil
		bot._infestHostUnit = nil
	end

	if J.CanNotUseAbility(bot) then return end

	-- Priority 1: Rage (0.0s cast point instant reflex dodge / dispel / chase gap-close!)
	RageDesire = X.ConsiderRage()
	if RageDesire > 0 then
		bot:Action_UseAbility(Rage)
		return
	end

	-- Priority 2: Infest (emergency survival when Rage is down, OR initiator bomb delivery!)
	InfestDesire, InfestTarget = X.ConsiderInfest()
	if InfestDesire > 0 and InfestTarget ~= nil then
		bot._pendingInfestTime = DotaTime()
		bot._pendingInfestHostUnit = InfestTarget
		bot:Action_UseAbilityOnEntity(Infest, InfestTarget)
		return
	end

	-- Priority 3: Open Wounds (hold until enemy flees/turns back OR man-fight is going unfavorably!)
	OpenWoundsDesire, OpenWoundsTarget = X.ConsiderOpenWounds()
	if OpenWoundsDesire > 0 and OpenWoundsTarget ~= nil then
		bot:Action_UseAbilityOnEntity(OpenWounds, OpenWoundsTarget)
		return
	end
end

-- ----------------------------------------------------------------------------
-- Rage (Q) — 7.42: NO attack speed! Pure 0.0s-castpoint Debuff Immunity + +15% MS + Dispel.
-- Behave like Puck's Phase Shift in man-fights: hold Rage until an actual spell projectile /
-- disable / silence / root / lethal burst hits, OR use MS boost ONLY when enemy escapes melee range!
-- ----------------------------------------------------------------------------
function X.ConsiderRage()
	if not J.CanCastAbility(Rage)
	or bot:HasModifier('modifier_life_stealer_infest')
	or bot:IsMagicImmune()
	or bot:IsInvulnerable()
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200) or {}
	if #nInRangeEnemy == 0 then
		return BOT_ACTION_DESIRE_NONE
	end

	-- 1) Instant Reflex Dodge (Puck Phase-Shift style! Works at ANY HP, even 100% HP before first hit lands!)
	if not J.IsRealInvisible(bot) then
		if (J.IsStunProjectileIncoming and J.IsStunProjectileIncoming(bot, 480))
		or J.IsNotAttackProjectileIncoming(bot, 380)
		or J.IsWillBeCastUnitTargetSpell(bot, 550)
		or J.IsWillBeCastPointSpell(bot, 500)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- 2) Dangerous ground/DoT/slow spells active on Lifestealer
	if bot:HasModifier('modifier_jakiro_macropyre_burn')
	or bot:HasModifier('modifier_lich_chainfrost_slow')
	or bot:HasModifier('modifier_crystal_maiden_freezing_field_slow')
	or bot:HasModifier('modifier_puck_coiled')
	or bot:HasModifier('modifier_skywrath_mystic_flare_aura_effect')
	or bot:HasModifier('modifier_snapfire_magma_burn_slow')
	or bot:HasModifier('modifier_sand_king_epicenter_slow')
	or bot:HasModifier('modifier_venomancer_venomous_gale')
	or bot:HasModifier('modifier_viper_viper_strike_slow')
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 3) Immediate Dispel of Root while fighting or escaping
	if bot:IsRooted() then
		if J.IsRetreating(bot) then
			return BOT_ACTION_DESIRE_HIGH
		elseif J.IsGoingOnSomeone(bot) and J.IsValidTarget(botTarget)
		and not J.IsInRange(bot, botTarget, bot:GetAttackRange() + 40) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- 4) Chasing MS gap-close ONLY when fleeing enemy is actually pulling away outside melee range!
	--    NEVER waste Rage at point-blank melee range when simply trading right-clicks with no spell incoming!
	if J.IsGoingOnSomeone(bot)
	and J.IsValidHero(botTarget)
	and not J.IsSuspiciousIllusion(botTarget)
	and not J.IsDisabled(botTarget) then
		local dist = GetUnitToUnitDistance(bot, botTarget)
		local atkRange = bot:GetAttackRange() or 150
		local enemyFleeing = not botTarget:IsFacingLocation(bot:GetLocation(), 95) and J.IsRunning(botTarget)
		local isSlowed = (bot:GetCurrentMovementSpeed() or 320) < 280
		if enemyFleeing and dist > atkRange + 130 and dist <= 780 and (isSlowed or J.GetHP(botTarget) < 0.55) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- 5) Survival / Retreating / Focused in teamfight
	if J.IsRetreating(bot) and not J.IsRealInvisible(bot) then
		local nCloseEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 850) or {}
		if #nCloseEnemies >= 1 and (botHP < 0.50 or bot:WasRecentlyDamagedByAnyHero(1.8)) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	local nTeamFightEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 700) or {}
	if #nTeamFightEnemies >= 3
	and J.IsInTeamFight(bot, 1200)
	and #J.GetHeroesTargetingUnit(nTeamFightEnemies, bot) >= 2
	and botHP < 0.72
	and not J.IsRealInvisible(bot) then
		return BOT_ACTION_DESIRE_HIGH
	end

	return BOT_ACTION_DESIRE_NONE
end

-- ----------------------------------------------------------------------------
-- Open Wounds (W) — 0.2s super-short castpoint!
-- Hold W until:
--   1. Enemy starts FLEEING (back turned away from Lifestealer) -> maximize 50% slow during chase!
--   2. Man-fight is going unfavorably (our HP < 62% or losing HP trade) -> burst 20-50% lifesteal!
--   3. Retreating slow against chaser / Roshan & Tormentor sustain when HP < 55%.
-- NEVER waste W on frame 1 when a full-HP enemy is standing face-to-face trading with full-HP Lifestealer!
-- ----------------------------------------------------------------------------
function X.ConsiderOpenWounds()
	if not J.CanCastAbility(OpenWounds)
	or bot:HasModifier('modifier_life_stealer_infest')
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, OpenWounds:GetCastRange())
	local nManaCost = OpenWounds:GetManaCost()
	local fManaAfter = J.GetManaAfter(nManaCost)
	local fManaThreshold1 = J.GetManaThreshold(bot, nManaCost, {Rage, Infest})

	if J.IsGoingOnSomeone(bot) then
		if J.IsValidHero(botTarget)
		and J.CanBeAttacked(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.CanCastOnTargetAdvanced(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and not J.IsDisabled(botTarget)
		and not botTarget:HasModifier('modifier_life_stealer_open_wounds')
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			local dist = GetUnitToUnitDistance(bot, botTarget)
			local atkRange = bot:GetAttackRange() or 150
			local targetHP = J.GetHP(botTarget)

			-- Condition A: Enemy turned their back & started fleeing!
			local enemyFleeing = (not botTarget:IsFacingLocation(bot:GetLocation(), 95))
				and (J.IsRunning(botTarget) or dist > atkRange + 75)

			-- Condition B: Straight-up man-fight going unfavorably (need burst Open Wounds lifesteal to out-trade!)
			local losingManfight = (botHP < 0.62 and (botHP + 0.08 < targetHP or bot:WasRecentlyDamagedByHero(botTarget, 2.5)))
				or (botHP < 0.45)

			-- Condition C: Multiple allies focusing a healthy target (teamwide lifesteal burst!)
			local teamFocusBurst = (#J.GetHeroesTargetingUnit(nAllyHeroes, botTarget) >= 3 and targetHP > 0.35 and botHP < 0.80)

			if enemyFleeing or losingManfight or teamFocusBurst then
				if fManaAfter > fManaThreshold1 or losingManfight or targetHP < 0.35 then
					return BOT_ACTION_DESIRE_HIGH, botTarget
				end
			end
		end
	end

	if J.IsRetreating(bot) and not J.IsRealInvisible(bot) then
		for _, enemy in pairs(nEnemyHeroes) do
			if J.IsValidHero(enemy)
			and J.IsInRange(bot, enemy, nCastRange)
			and J.CanCastOnNonMagicImmune(enemy)
			and J.CanCastOnTargetAdvanced(enemy)
			and bot:WasRecentlyDamagedByHero(enemy, 3.0)
			and J.IsChasingTarget(enemy, bot)
			and not J.IsDisabled(enemy)
			and not enemy:IsDisarmed()
			and not enemy:HasModifier('modifier_life_stealer_open_wounds')
			then
				return BOT_ACTION_DESIRE_HIGH, enemy
			end
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot) or J.IsFarming(bot)) and botHP < 0.45 and (fManaAfter > fManaThreshold1 or botHP < 0.25) and bAttacking then
		if J.IsValid(botTarget)
		and J.CanBeAttacked(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.CanCastOnNonMagicImmune(botTarget)
		and botTarget:IsCreep()
		and J.GetHP(botTarget) >= 0.70
		and not J.CanKillTarget(botTarget, bot:GetAttackDamage() * 4, DAMAGE_TYPE_PHYSICAL)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsDoingRoshan(bot) then
		if J.IsRoshan(botTarget)
		and J.CanBeAttacked(botTarget)
		and J.CanCastOnTargetAdvanced(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.GetHP(botTarget) > 0.15
		and bAttacking
		and botHP < 0.55
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsDoingTormentor(bot) then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and bAttacking
		and botHP < 0.60
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- ----------------------------------------------------------------------------
-- Infest (R) — Re-enabled cleanly!
--   1. Emergency survival/reset when HP < 30% & Rage unavailable -> jump into healthy ally/creep!
--   2. Initiator Bomb Delivery: ride a nearby allied gap-closer/initiator diving >=2 enemies!
--   3. Ultra-late Scepter enemy-infest reset ONLY when HP < 38% & no creep/ally nearby.
-- ----------------------------------------------------------------------------
function X.ConsiderInfest()
	if not J.CanCastAbility(Infest)
	or bot:HasModifier('modifier_life_stealer_infest')
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, Infest:GetCastRange())
	local rageReady = J.CanCastAbility(Rage)

	-- 1) Emergency survival / reset when low HP and Rage is NOT available to save us
	if (botHP < 0.30 or (J.IsRetreating(bot) and botHP < 0.40 and bot:WasRecentlyDamagedByAnyHero(2.0)))
	and not rageReady
	and not J.IsRealInvisible(bot) then
		local closeEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 950) or {}
		if #closeEnemies >= 1 then
			-- Prefer healthy escaping allied hero first
			for _, allyHero in ipairs(nAllyHeroes) do
				if bot ~= allyHero
				and J.IsValidHero(allyHero)
				and J.GetHP(allyHero) > 0.45
				and J.IsInRange(bot, allyHero, nCastRange + 350)
				and not J.IsSuspiciousIllusion(allyHero)
				and not J.IsMeepoClone(allyHero)
				then
					bot.infest_target = 'hero'
					bot._pendingInfestHostType = 'ally_hero'
					return BOT_ACTION_DESIRE_HIGH, allyHero
				end
			end

			-- Next: nearest allied lane creep
			local nAllyLaneCreeps = bot:GetNearbyLaneCreeps(700, false) or {}
			for _, creep in ipairs(nAllyLaneCreeps) do
				if J.IsValid(creep) and creep:IsAlive() then
					bot.infest_target = 'creep'
					bot._pendingInfestHostType = 'creep'
					return BOT_ACTION_DESIRE_HIGH, creep
				end
			end

			-- Next: nearest enemy/neutral creep (7.42 Infest can target ancients)
			local nEnemyCreeps = bot:GetNearbyCreeps(700, true) or {}
			for _, creep in ipairs(nEnemyCreeps) do
				if J.IsValid(creep) and creep:IsAlive()
				and not J.IsRoshan(creep)
				and not J.IsTormentor(creep)
				and not creep:IsDominated()
				and not creep:HasModifier('modifier_chen_holy_persuasion')
				and not creep:HasModifier('modifier_dominated')
				then
					bot.infest_target = 'creep'
					bot._pendingInfestHostType = 'creep'
					return BOT_ACTION_DESIRE_HIGH, creep
				end
			end

			-- Ultra-late Scepter fallback: jump into an enemy hero to pause combat & heal
			if bot:HasScepter() then
				for _, enemy in ipairs(closeEnemies) do
					if J.IsValidHero(enemy)
					and J.IsInRange(bot, enemy, nCastRange + 300)
					and J.CanCastOnTargetAdvanced(enemy)
					and not J.IsSuspiciousIllusion(enemy) then
						bot.infest_target = 'hero'
						bot._pendingInfestHostType = 'enemy_hero'
						return BOT_ACTION_DESIRE_HIGH, enemy
					end
				end
			end
		end
	end

	-- 2) Initiator Bomb Delivery: ride an allied gap-closer diving into >= 2 enemies when we're healthy & outside melee range
	if J.IsGoingOnSomeone(bot) and botHP > 0.70 and J.IsValidHero(botTarget)
	and GetUnitToUnitDistance(bot, botTarget) > 520
	and GetUnitToUnitDistance(bot, botTarget) <= 1500 then
		local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 900) or {}
		if #nInRangeEnemy >= 2 then
			for _, allyHero in pairs(nAllyHeroes) do
				if bot ~= allyHero
				and J.IsValidHero(allyHero)
				and not allyHero:IsIllusion()
				and not J.IsMeepoClone(allyHero)
				and J.GetHP(allyHero) > 0.55
				and J.IsInRange(bot, allyHero, 550)
				and INFEST_TAXI_HEROES[allyHero:GetUnitName()]
				and (J.IsGoingOnSomeone(allyHero) or allyHero:GetAttackTarget() == botTarget or J.IsChasingTarget(allyHero, botTarget))
				then
					bot.infest_target = 'hero'
					bot._pendingInfestHostType = 'ally_hero'
					return BOT_ACTION_DESIRE_HIGH, allyHero
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderConsume()
	-- Must be infested and have an unhidden, castable Consume handle.
	-- Server swaps life_stealer_consume into the active slot (unhidden + trained) on Infest,
	-- and DOTA_ABILITY_BEHAVIOR_UNRESTRICTED | IMMEDIATE bypasses COMMAND_RESTRICTED on CastAbilityNoTarget.
	if not bot:HasModifier('modifier_life_stealer_infest')
	or Consume == nil or Consume:IsNull()
	or Consume:IsHidden()
	or not J.CanCastAbility(Consume)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nInfestDuration = (bot._infestTime ~= nil) and (DotaTime() - bot._infestTime) or 0
	local nDamage = (Infest ~= nil and not Infest:IsNull() and Infest:GetSpecialValueInt('damage')) or 275
	local nRadius = (Infest ~= nil and not Infest:IsNull() and Infest:GetSpecialValueInt('radius')) or 600
	if nRadius <= 0 then nRadius = 600 end

	local hostUnit = bot._infestHostUnit
	local bHostValid = hostUnit ~= nil and not hostUnit:IsNull() and hostUnit:CanBeSeen() and hostUnit:IsAlive()
	local hostType = bot._infestHostType
	-- Live host discovery fallback: server applies modifier_life_stealer_infest_effect to every host
	-- (and modifier_life_stealer_infest_enemy_hero to Scepter enemy hosts) and copies host AbsOrigin onto bot.
	if not bHostValid or hostType == nil then
		for _, ally in ipairs(nAllyHeroes) do
			if ally ~= bot and J.IsValidHero(ally) and J.IsInRange(bot, ally, 250)
			and ally:HasModifier('modifier_life_stealer_infest_effect') then
				hostUnit = ally
				bHostValid = true
				hostType = 'ally_hero'
				bot._infestHostUnit = ally
				bot._infestHostType = hostType
				break
			end
		end
		if not bHostValid then
			for _, enemy in ipairs(nEnemyHeroes) do
				if J.IsValidHero(enemy) and J.IsInRange(bot, enemy, 250)
				and (enemy:HasModifier('modifier_life_stealer_infest_enemy_hero')
					or enemy:HasModifier('modifier_life_stealer_infest_effect')) then
					hostUnit = enemy
					bHostValid = true
					hostType = 'enemy_hero'
					bot._infestHostUnit = enemy
					bot._infestHostType = hostType
					break
				end
			end
		end
	end
	if hostType == nil and bHostValid then
		if hostUnit:IsHero() then
			hostType = (hostUnit:GetTeam() == bot:GetTeam()) and 'ally_hero' or 'enemy_hero'
		else
			hostType = 'creep'
		end
	end

	-- Note: Do NOT gate exits on J.IsRetreating(bot) / J.IsGoingOnSomeone(bot) because mode_*_generic
	-- scripts bail on bot:IsInvulnerable() while infested. Use objective live world state instead
	-- (server continuously copies host AbsOrigin onto Lifestealer every tick).
	local allyCount = 1 -- include Lifestealer himself
	for _, ally in ipairs(nAllyHeroes) do
		if ally ~= bot and J.IsValidHero(ally)
		and not J.IsSuspiciousIllusion(ally)
		and not J.IsMeepoClone(ally)
		and J.IsInRange(bot, ally, 1200)
		then
			allyCount = allyCount + 1
		end
	end

	local enemyCount = 0
	local closeEnemies = {}
	local bInsideUltLock = false
	for _, enemy in ipairs(nEnemyHeroes) do
		if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
			if J.IsInRange(bot, enemy, 1200) then
				enemyCount = enemyCount + 1
			end
			if J.IsInRange(bot, enemy, nRadius - 60) then
				table.insert(closeEnemies, enemy)
				if enemy:HasModifier('modifier_enigma_black_hole_pull')
				or enemy:HasModifier('modifier_faceless_void_chronosphere_freeze') then
					bInsideUltLock = true
				end
			end
		end
	end

	-- 1) Hard anti-stuck timeout: Lifestealer must NEVER ride any host forever!
	if hostType == 'creep' then
		if nInfestDuration >= 15.0 or (nInfestDuration >= 12.0 and (botHP >= 0.45 or enemyCount == 0)) then
			return BOT_ACTION_DESIRE_HIGH
		end
	elseif hostType == 'enemy_hero' then
		-- Scepter enemy hero infest auto-pops after 4.0s (modifier_life_stealer_infest_enemy_hero);
		-- hard fallback at 6.0s just in case.
		if nInfestDuration >= 6.0 then
			return BOT_ACTION_DESIRE_HIGH
		end
	else
		-- Allied hero (or unknown host): never stay inside past 10s, or 7s once reasonably healthy
		if nInfestDuration >= 10.0 or (nInfestDuration >= 7.0 and botHP >= 0.72) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- 2) Pop out at fountain once healthy
	if botHP >= 0.85
	and (bot:DistanceFromFountain() < 1200
		or bot:HasModifier('modifier_fountain_aura_buff')
		or (bHostValid and hostUnit:HasModifier('modifier_fountain_aura_buff')))
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 3) Kill-secure AoE burst on any killable enemy inside burst radius
	for _, enemy in ipairs(closeEnemies) do
		if J.CanBeAttacked(enemy)
		and J.CanCastOnNonMagicImmune(enemy)
		and not enemy:HasModifier('modifier_abaddon_borrowed_time')
		and not enemy:HasModifier('modifier_dazzle_shallow_grave')
		and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			if (allyCount >= enemyCount or botHP >= 0.55)
			and J.CanKillTarget(enemy, nDamage, DAMAGE_TYPE_MAGICAL) then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	-- 4) Scepter enemy hero host: enjoy 4s of invulnerable attacks & 2x regen unless full HP & winning fight
	if hostType == 'enemy_hero' then
		if botHP >= 0.90 and allyCount >= enemyCount and nInfestDuration >= 2.0 then
			return BOT_ACTION_DESIRE_HIGH
		end
		return BOT_ACTION_DESIRE_NONE
	end

	-- 5) Allied hero host: taxi bomb delivery + survival heal exit
	if hostType == 'ally_hero' then
		-- Initiator delivered us into burst range of enemies: pop out and wreck them!
		if #closeEnemies >= 1 and not bInsideUltLock and botHP >= 0.65
		and (allyCount >= enemyCount or nInfestDuration >= 1.0) then
			return BOT_ACTION_DESIRE_HIGH
		end
		-- Host ally is about to die: pop out to AoE burst + turn fight if healthy enough
		if bHostValid and J.GetHP(hostUnit) < 0.30 and botHP >= 0.55 and allyCount >= enemyCount then
			return BOT_ACTION_DESIRE_HIGH
		end
		-- No enemies nearby and healed: stop wasting farm/tempo riding an ally
		if enemyCount == 0 and botHP >= 0.82 and nInfestDuration >= 1.5 then
			return BOT_ACTION_DESIRE_HIGH
		end
		-- High HP after a short ride: rejoin the map/fight
		if botHP >= 0.88 and nInfestDuration >= 2.5 and (allyCount >= enemyCount or #closeEnemies == 0) then
			return BOT_ACTION_DESIRE_HIGH
		end
		return BOT_ACTION_DESIRE_NONE
	end

	-- 6) Creep host (backup in sync with MinionThink, guarantees exit even if MinionThink throttles)
	if hostType == 'creep' then
		if #closeEnemies >= 1 and not bInsideUltLock and botHP >= 0.62 and allyCount >= enemyCount then
			return BOT_ACTION_DESIRE_HIGH
		end
		if enemyCount == 0 and botHP >= 0.84 and nInfestDuration >= 1.5 then
			return BOT_ACTION_DESIRE_HIGH
		end
		if botHP >= 0.92 and nInfestDuration >= 3.0 and allyCount >= enemyCount then
			return BOT_ACTION_DESIRE_HIGH
		end
		return BOT_ACTION_DESIRE_NONE
	end

	-- 7) Safe generic fallback for unknown hostType
	if botHP >= 0.85 and nInfestDuration >= 2.5 then
		return BOT_ACTION_DESIRE_HIGH
	end

	return BOT_ACTION_DESIRE_NONE
end

return X
