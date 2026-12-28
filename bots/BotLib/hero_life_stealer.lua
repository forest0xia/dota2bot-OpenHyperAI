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
-- Max Feast (3), Rage (1), and Open Wounds (2) before Infest (6): in Bot VM, non-Scepter Infest
-- freezes CDOTA_Bot::Think via MODIFIER_STATE_COMMAND_RESTRICTED (see docs/DOTA2_BOT_API_INTERNALS.md §6),
-- so Infest is only cast with Aghanim's Scepter (4.0s server auto-exit on enemy heroes).
local tAllAbilityBuildList = {
	{3,1,3,2,3,1,3,1,1,2,2,2,6,6,6}, -- pos1/2/3 (Core: Feast -> Rage -> Open Wounds -> Infest)
	{2,1,2,3,2,1,2,1,1,3,3,3,6,6,6}, -- pos4/5 (Support: Open Wounds -> Rage -> Feast -> Infest)
}

local nAbilityBuildList = (sRole == 'pos_4' or sRole == 'pos_5') and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]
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
	"item_abyssal_blade",      -- BKB-piercing lockdown
	"item_black_king_bar",     -- Combined debuff immunity with Rage
	"item_moon_shard",         -- Attack speed multiplier for Feast
	"item_ultimate_scepter_2", -- Ultra-late slotless luxury (unlocks safe 4.0s auto-exit enemy Infest!)
	"item_aghanims_shard",     -- Ultra-late Infest DoT upgrade (only valuable after Scepter!)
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
	"item_abyssal_blade",
	"item_moon_shard",
	"item_ultimate_scepter_2",
	"item_aghanims_shard",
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

	-- Mid-late Abyssal lockdown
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

	-- Ultra-late slotless luxury (Scepter unlocks safe 4.0s auto-exit enemy Infest; Shard adds Infest DoT after Scepter)
	AddUnique("item_ultimate_scepter_2")
	AddUnique("item_aghanims_shard")

	return build
end

local botTarget
local nAllyHeroes, nEnemyHeroes

function X.MinionThink(hMinionUnit)
	-- Note: Do NOT issue orders to infested creeps here. In Patch 7.42 server.dll, CDOTA_Team::Think
	-- skips CDOTA_Bot::Think() whenever MODIFIER_STATE_COMMAND_RESTRICTED is set (bit 20), which
	-- freezes UpdateMinionList so infested creeps are never added to m_vecMinions and every
	-- hMinionUnit:Action_* call is rejected by the engine. Non-Scepter Infest is therefore disabled
	-- in ConsiderInfest(); MinionThink only handles Manta illusions and standard summons.
	Minion.MinionThink(hMinionUnit)
end

local Rage       = bot:GetAbilityByName('life_stealer_rage')
local OpenWounds = bot:GetAbilityByName('life_stealer_open_wounds')
local Infest     = bot:GetAbilityByName('life_stealer_infest')

local RageDesire
local OpenWoundsDesire, OpenWoundsTarget
local InfestDesire, InfestTarget

local bAttacking = false
local botHP

function X.SkillsComplement()
	-- Re-fetch ability handles each tick for safety
	Rage       = bot:GetAbilityByName('life_stealer_rage')
	OpenWounds = bot:GetAbilityByName('life_stealer_open_wounds')
	Infest     = bot:GetAbilityByName('life_stealer_infest')

	bAttacking = J.IsAttacking(bot)
	botHP = J.GetHP(bot)
	botTarget = J.GetProperTarget(bot)
	nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE) or {}
	nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE) or {}

	if J.CanNotUseAbility(bot) then return end

	-- Priority 1: Rage (0.0s cast point instant reflex dodge / dispel / chase gap-close!)
	RageDesire = X.ConsiderRage()
	if RageDesire > 0 then
		bot:Action_UseAbility(Rage)
		return
	end

	-- Priority 2: Aghanim's Scepter Enemy-Hero Infest (4.0s server auto-exit disarm + 2x heal + burst)
	InfestDesire, InfestTarget = X.ConsiderInfest()
	if InfestDesire > 0 and InfestTarget ~= nil then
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
--   3. Retreating slow against chaser (self or retreating ally) / Roshan & Tormentor sustain when HP < 55%.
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
	local fManaThreshold1 = J.GetManaThreshold(bot, nManaCost, bot:HasScepter() and {Rage, Infest} or {Rage})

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

	-- Ally peel: slow the closest enemy hero pursuing a nearby retreating or low-HP ally
	-- Uses only bot-centered nAllyHeroes / nEnemyHeroes (never calls allyHero:GetNearby*)
	if not J.IsRealInvisible(bot) then
		local bestPeelTarget = nil
		local bestPeelDist = math.huge
		for _, allyHero in pairs(nAllyHeroes) do
			if allyHero ~= bot
			and J.IsValidHero(allyHero)
			and not allyHero:IsIllusion()
			and (J.IsRetreating(allyHero)
				or (J.GetHP(allyHero) < 0.50 and (allyHero:WasRecentlyDamagedByAnyHero(2.5) or J.IsRunning(allyHero))))
			then
				for _, enemy in pairs(nEnemyHeroes) do
					if J.IsValidHero(enemy)
					and not J.IsSuspiciousIllusion(enemy)
					and J.IsInRange(bot, enemy, nCastRange)
					and J.CanCastOnNonMagicImmune(enemy)
					and J.CanCastOnTargetAdvanced(enemy)
					and not J.IsDisabled(enemy)
					and not enemy:HasModifier('modifier_life_stealer_open_wounds')
					then
						local distToAlly = GetUnitToUnitDistance(enemy, allyHero)
						local bPursuingAlly = distToAlly <= 900
							and (J.IsChasingTarget(enemy, allyHero)
								or (enemy:IsFacingLocation(allyHero:GetLocation(), 45)
									and (enemy:GetAttackTarget() == allyHero
										or allyHero:WasRecentlyDamagedByHero(enemy, 3.0)
										or (J.IsRunning(enemy) and distToAlly <= 650))))
						if bPursuingAlly and distToAlly < bestPeelDist then
							bestPeelDist = distToAlly
							bestPeelTarget = enemy
						end
					end
				end
			end
		end
		if bestPeelTarget ~= nil then
			return BOT_ACTION_DESIRE_HIGH, bestPeelTarget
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
-- Infest (R) — Aghanim's Scepter Enemy-Hero ONLY in Bot VM!
--   IMPORTANT (verified against Patch 7.42 server.dll + live headless tests):
--   CDOTA_Team::Think (0x182c58f81) skips CDOTA_Bot::Think() whenever bit 20
--   (MODIFIER_STATE_COMMAND_RESTRICTED) is set on the hero. Because Infest applies
--   COMMAND_RESTRICTED, ALL of Lifestealer's Bot VM callbacks and action queue drain
--   freeze completely until the host dies (and UpdateMinionList freezes too, so
--   infested creep orders are rejected as "not the currently running bot or its minions").
--   NEVER re-enable allied-hero or creep Infest in Bot VM!
--   Aghanim's Scepter enemy-hero Infest IS 100% safe because modifier_life_stealer_infest_enemy_hero
--   auto-exits on a 4.0s server timer (pierces debuff immunity, disarms, 4 attacks, 2x regen, 400 AoE).
-- ----------------------------------------------------------------------------
function X.ConsiderInfest()
	if not J.CanCastAbility(Infest)
	or not bot:HasScepter()
	or bot:HasModifier('modifier_life_stealer_infest')
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, Infest:GetCastRange())
	local rageReady = J.CanCastAbility(Rage)

	-- 1) Emergency survival / sustain reset when low HP and Rage is down (BKB-piercing 4.0s heal + disarm!)
	if (botHP < 0.40 or (J.IsRetreating(bot) and botHP < 0.50 and bot:WasRecentlyDamagedByAnyHero(2.0)))
	and not rageReady
	and not J.IsRealInvisible(bot) then
		local bestTarget = nil
		local bestDist = nCastRange + 300
		for _, enemy in ipairs(nEnemyHeroes) do
			if J.IsValidHero(enemy)
			and not enemy:IsInvulnerable()
			and not J.IsSuspiciousIllusion(enemy)
			and J.CanCastOnTargetAdvanced(enemy) then
				local d = GetUnitToUnitDistance(bot, enemy)
				if d <= bestDist then
					bestDist = d
					bestTarget = enemy
				end
			end
		end
		if bestTarget ~= nil then
			return BOT_ACTION_DESIRE_HIGH, bestTarget
		end
	end

	-- 2) Offensive BKB-piercing disarm + free attacks + 2x regen burst during combat
	if (J.IsGoingOnSomeone(bot) or J.IsInTeamFight(bot, 1200))
	and not bot:IsMagicImmune()
	and botHP < 0.72 then
		if J.IsValidHero(botTarget)
		and not botTarget:IsInvulnerable()
		and not botTarget:IsDisarmed()
		and not J.IsSuspiciousIllusion(botTarget)
		and J.CanCastOnTargetAdvanced(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange + 220)
		and J.GetHP(botTarget) > 0.30
		and (botHP < 0.55 or (not rageReady and bot:WasRecentlyDamagedByAnyHero(2.0))) then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end

		if not rageReady and botHP < 0.58 then
			for _, enemy in ipairs(nEnemyHeroes) do
				if J.IsValidHero(enemy)
				and not enemy:IsInvulnerable()
				and not enemy:IsDisarmed()
				and not J.IsSuspiciousIllusion(enemy)
				and J.CanCastOnTargetAdvanced(enemy)
				and J.IsInRange(bot, enemy, nCastRange + 150)
				and (enemy:GetAttackTarget() == bot or J.GetHP(enemy) > 0.35) then
					return BOT_ACTION_DESIRE_HIGH, enemy
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

return X
