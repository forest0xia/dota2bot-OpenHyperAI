local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local StackPull = require( GetScriptDirectory()..'/FunLib/aba_stack_pull' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {0, 10},
						['t20'] = {0, 10},
						['t15'] = {10, 0},
						['t10'] = {10, 0},
}

-- Max Acid Spray (Q) by Lv7 for wave/double-camp farm & -armor physical amp, paired with Unstable Concoction (W)
local tAllAbilityBuildList = {
						{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--core (pos1/2/3)
						{2,1,2,1,2,6,2,1,1,3,6,3,3,3,6},--support (pos4/5: max Unstable Concoction + Acid Spray!)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

-- Default balanced HP-quality (Armor + Magic Res + Lockdown) Alchemist build:
-- Chemical Rage gives flat HP regen -> Armor/MagicRes/StatusRes beat raw HP (Heart/BladeMail)!
-- Radiance is a farming item -> always follow with a real fighting item (Assault/Pipe/Shiva/SnY) + BKB (latest 3rd major)!
local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_sven_outfit",        -- Tango/Flask/Quelling/Branches/Bracer/Wand/Phase Boots (+4 Armor + active MS)
	"item_radiance",           -- Farming engine (NOT a fighting item by itself!)
	"item_assault",            -- Core fighting item #1: Armor + AS + -Armor (synergizes with Q/W & towers)
	"item_black_king_bar",     -- Latest 3rd major item vs hard disables (dynamically tuned below!)
	"item_sange_and_yasha",    -- Status resist + MS + EHP quality
	"item_aghanims_shard",     -- Berserk Potion dispel + AS/MS
	"item_travel_boots",       -- Global presence; bought before 6th permanent item so it lands in main slot
	"item_moon_shard",
	"item_abyssal_blade",      -- BKB-piercing lockdown + damage block
	"item_travel_boots_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']
sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_stick",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_pavise",
	"item_blink",--
	"item_solar_crest",--
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_ancient_janggo",
	"item_boots_of_bearing",--
	"item_pipe",--
	"item_lotus_orb",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_blood_grenade",
	"item_double_branches",
	"item_magic_stick",

	"item_magic_wand",
	"item_arcane_boots",
	"item_pavise",
	"item_glimmer_cape",--
	"item_solar_crest",--
	"item_force_staff",--
	"item_aghanims_shard",
	"item_mekansm",
	"item_guardian_greaves",--
	"item_pipe",--
	"item_lotus_orb",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_assault",
	"item_quelling_blade",

	"item_pipe",
	"item_quelling_blade",

	"item_shivas_guard",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_bracer",

	"item_silver_edge",
	"item_bracer",

	"item_sange_and_yasha",
	"item_bracer",

	"item_abyssal_blade",
	"item_bracer",

	"item_assault",
	"item_magic_wand",

	"item_black_king_bar",
	"item_magic_wand",

	"item_sange_and_yasha",
	"item_magic_wand",

	"item_silver_edge",
	"item_magic_wand",

	"item_monkey_king_bar",
	"item_magic_wand",

	"item_mage_slayer",
	"item_magic_wand",

	"item_shivas_guard",
	"item_magic_wand",

	"item_abyssal_blade",
	"item_magic_wand",

	"item_travel_boots",
	"item_phase_boots",

	"item_travel_boots_2",
	"item_phase_boots",

	"item_glimmer_cape",
	"item_blood_grenade",

	"item_pipe",
	"item_blood_grenade",

	"item_pipe",
	"item_magic_wand",

	"item_lotus_orb",
	"item_blood_grenade",

	"item_lotus_orb",
	"item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

-- ----------------------------------------------------------------------------
-- Dynamic Enemy-Lineup & Game-State Itemization Hook (called by aba_counter_items)
-- Rules:
--   1. Chemical Rage gives flat HP regen -> prioritize Armor & Magic Res (EHP quality), NOT raw HP.
--   2. Radiance is a FARMING item -> MUST follow with a real fighting item before brawling.
--   3. Normal/heavy disables -> BKB at latest 3rd major item (after Radiance + Assault/Pipe/Shiva).
--   4. Low enemy hard disables (e.g. <= 1.2 weight, only silence like Drow) -> BKB can be delayed/skipped
--      while snowballing with Assault -> Abyssal / Silver Edge / SnY!
--   5. Behind or specific threats -> Shiva's Guard / Pipe / Mage Slayer / Silver Edge / SnY / Abyssal.
--   6. Late game after core build -> item_purchase_generic automatically queues Aghanim's Scepter gifting
--      to allies & self (4200g/5800g refund for allies who already own Aghs!).
-- ----------------------------------------------------------------------------
function X.GetDynamicBuyList(hBot, enemyProfile, _baseList)
	if not J.IsCore(hBot) then return _baseList end

	local p = enemyProfile or {
		hardDisableScore = 2.0,
		magicBurstCount = 1,
		physCarryCount = 1,
		evasionCount = 0,
		regenHealCount = 0,
		passiveBreakCount = 0,
	}

	local econ = Strategy.GetTeamEconomySummary()
	local nwDiff = (econ and econ.totalLead) or 0
	local isAhead = (DotaTime() > 10 * 60) and (nwDiff >= 3500)
	local isBehind = (DotaTime() > 10 * 60) and (nwDiff <= -1500)

	local build = {
		"item_sven_outfit",
		"item_radiance",
	}

	local slotCount = 2 -- item_phase_boots (from item_sven_outfit) + item_radiance
	local added = { item_sven_outfit = true, item_phase_boots = true, item_radiance = true }
	local preSixthInserted = false
	local AddUnique
	local function EnsurePreSixthUpgrades()
		if preSixthInserted then return end
		preSixthInserted = true
		AddUnique("item_aghanims_shard", true)
		AddUnique("item_travel_boots", true)
		AddUnique("item_moon_shard", true)
	end
	AddUnique = function(itemName, isConsumable)
		if itemName == nil or added[itemName] then return false end
		if not isConsumable and slotCount >= 6 then return false end
		if not isConsumable and slotCount == 5 and not preSixthInserted then
			EnsurePreSixthUpgrades()
		end
		added[itemName] = true
		build[#build + 1] = itemName
		if not isConsumable then
			slotCount = slotCount + 1
		end
		return true
	end

	-- Major Item #2 (FIRST real fighting item after Radiance!)
	if p.magicBurstCount >= 3 or (p.magicBurstCount >= 2 and isBehind) then
		-- Heavy magic burst: Pipe (or Mage Slayer if team already has Pipe) raises Chemical Rage magic EHP!
		AddUnique("item_pipe")
	elseif (p.regenHealCount >= 2 and p.physCarryCount >= 2) or (isBehind and p.physCarryCount >= 3) then
		-- Heavy physical / healing or behind vs right-clickers: Shiva's Guard (+15 Armor + anti-heal + slow)
		AddUnique("item_shivas_guard")
	else
		-- Gold-standard balanced/ahead Alchemist item #2: Assault Cuirass (Armor + AS + -Armor for Q/W & towers)
		AddUnique("item_assault")
	end

	-- Major Item #3: BKB at latest 3rd major item whenever enemy has meaningful hard disables / heavy magic!
	-- When enemy has minimal hard disables (<= 1.2, e.g. only 1 stun + Drow silence), BKB can be deferred!
	local needsEarlyBKB = (p.hardDisableScore >= 1.5) or (p.magicBurstCount >= 2)
	if needsEarlyBKB then
		AddUnique("item_black_king_bar")
	elseif isAhead and p.hardDisableScore <= 1.2 and p.magicBurstCount <= 1 then
		-- Big lead + almost zero hard disables (Match 10 style): hyper-aggressive lockdown / break!
		if p.passiveBreakCount >= 1 then
			AddUnique("item_silver_edge")
		else
			AddUnique("item_abyssal_blade")
		end
	elseif p.passiveBreakCount >= 1 then
		AddUnique("item_silver_edge")
	else
		AddUnique("item_sange_and_yasha")
	end

	-- Major Item #4: Fill secondary HP-quality / counter slot (mutually exclusive to respect 6-slot cap)
	if not added["item_assault"] then
		AddUnique("item_assault")
	elseif p.passiveBreakCount >= 1 and not added["item_silver_edge"] then
		AddUnique("item_silver_edge")
	elseif p.evasionCount >= 1 and not added["item_monkey_king_bar"] then
		AddUnique("item_monkey_king_bar")
	elseif p.magicBurstCount >= 2 and not added["item_pipe"] and not added["item_mage_slayer"] then
		AddUnique("item_mage_slayer")
	elseif (p.regenHealCount >= 2 or isBehind) and not added["item_shivas_guard"] then
		AddUnique("item_shivas_guard")
	else
		AddUnique("item_sange_and_yasha")
	end

	-- Late safety BKB if deferred earlier and enemy still has any disable
	if not added["item_black_king_bar"] and p.hardDisableScore >= 0.8 then
		AddUnique("item_black_king_bar")
	end

	-- Major Item #5: Reliable BKB-piercing lockdown + melee damage block
	AddUnique("item_abyssal_blade")

	-- Ensure all 6 permanent slots are filled before late boot upgrade
	if slotCount < 6 then
		AddUnique("item_sange_and_yasha")
	end
	if slotCount < 6 then
		AddUnique("item_shivas_guard")
	end

	-- Late boot upgrade (upgrades item_travel_boots in-place; Aghanim's Scepter gifting begins automatically right after!)
	EnsurePreSixthUpgrades()
	AddUnique("item_travel_boots_2", true)

	return build
end

-- Returns true if Alchemist has completed Radiance AND at least 1 real fighting item
local FIGHTING_ITEMS = {
	"item_assault", "item_black_king_bar", "item_shivas_guard", "item_sange_and_yasha",
	"item_abyssal_blade", "item_silver_edge", "item_pipe", "item_crimson_guard",
	"item_mage_slayer", "item_skadi", "item_manta", "item_heart", "item_basher",
}

function X.HasPostRadianceFightingItem(hBot)
	local b = hBot or bot
	if b == nil or b:IsNull() then return false end
	for i = 1, #FIGHTING_ITEMS do
		if J.HasItem(b, FIGHTING_ITEMS[i]) then
			return true
		end
	end
	return false
end

-- ----------------------------------------------------------------------------
-- Precomputed Patch 7.42 Adjacent Double-Camp Pairs (same elevation, dist <= 1650u)
-- Used for Radiance + Acid Spray midpoint double-camp farming & :53 double-stacking!
-- ----------------------------------------------------------------------------
local DOUBLE_CAMP_PAIRS = nil

local function GetDoubleCampPairs()
	if DOUBLE_CAMP_PAIRS ~= nil then return DOUBLE_CAMP_PAIRS end
	DOUBLE_CAMP_PAIRS = {}
	local camps = StackPull.GetCampTable() or {}
	for i = 1, #camps do
		for j = i + 1, #camps do
			local a, b = camps[i], camps[j]
			if a.team == b.team then
				local d = J.GetDistance(a.loc, b.loc)
				local dz = math.abs((a.loc.z or 0) - (b.loc.z or 0))
				if d <= 1650 and dz <= 135 then
					DOUBLE_CAMP_PAIRS[#DOUBLE_CAMP_PAIRS + 1] = {
						a = a,
						b = b,
						team = a.team,
						dist = d,
						mid = Vector((a.loc.x + b.loc.x) * 0.5, (a.loc.y + b.loc.y) * 0.5, (a.loc.z + b.loc.z) * 0.5),
					}
				end
			end
		end
	end
	return DOUBLE_CAMP_PAIRS
end

-- Find an adjacent double-camp pair near `hBot` suitable for Radiance + Acid Spray double farming
function X.FindNearbyDoubleCampPair(hBot, maxBotDist)
	local b = hBot or bot
	if b == nil or b:IsNull() then return nil end
	local pairsList = GetDoubleCampPairs()
	local maxD = maxBotDist or 1000
	local bestPair = nil
	local bestDist = maxD + 1
	local botLoc = b:GetLocation()

	for i = 1, #pairsList do
		local pair = pairsList[i]
		local dMid = J.GetDistance(botLoc, pair.mid)
		local dA = J.GetDistance(botLoc, pair.a.loc)
		local dB = J.GetDistance(botLoc, pair.b.loc)
		local dMin = math.min(dMid, dA, dB)
		if dMin <= maxD and dMin < bestDist then
			bestDist = dMin
			bestPair = pair
		end
	end
	return bestPair
end

-- Helper called by mode_farm_generic when Alchemist holds Radiance:
-- pulls the second camp of an adjacent pair into the Acid Spray midpoint (and double-stacks at :52-:55!)
local lastDoublePullAt = -100
local doublePullCampTarget = nil
local doublePullUntil = -100

function X.GetRadianceDoubleCampMove(hBot)
	local b = hBot or bot
	if b == nil or b:IsNull() or not b:IsAlive() then return nil end
	if not J.HasItem(b, "item_radiance") then return nil end
	if #J.GetEnemiesNearLoc(b:GetLocation(), 1300) > 0 then return nil end

	local pair = X.FindNearbyDoubleCampPair(b, 950)
	if pair == nil then return nil end

	local now = DotaTime()
	local sec = now % 60
	local neutrals = b:GetNearbyNeutralCreeps(1200) or {}
	if #neutrals == 0 then return nil end

	-- Opportunistic double-stack near :52.5-:55.8 if we already have neutral creeps aggroed by Radiance!
	if sec >= 52.5 and sec <= 59.8 and b:WasRecentlyDamagedByCreep(2.0) then
		local campRef = (GetUnitToLocationDistance(b, pair.a.loc) <= GetUnitToLocationDistance(b, pair.b.loc)) and pair.a or pair.b
		local stackDest = Vector(campRef.loc.x + campRef.sdx * 1050, campRef.loc.y + campRef.sdy * 1050, campRef.loc.z)
		if IsLocationPassable(stackDest) then
			return stackDest
		end
	end

	-- Count how many creeps are near camp A vs camp B
	local nearA, nearB = 0, 0
	for _, nc in pairs(neutrals) do
		if J.IsValid(nc) and nc:IsAlive() and not J.IsRoshan(nc) and not J.IsTormentor(nc) then
			if GetUnitToLocationDistance(nc, pair.a.loc) <= 550 then nearA = nearA + 1 end
			if GetUnitToLocationDistance(nc, pair.b.loc) <= 550 then nearB = nearB + 1 end
		end
	end

	-- If currently luring the second camp toward the midpoint, finish walking back to midpoint once close
	if now < doublePullUntil and doublePullCampTarget ~= nil then
		if GetUnitToLocationDistance(b, doublePullCampTarget) <= 580 then
			-- Radiance burn (700u) has tagged the second camp -> drag it back to midpoint!
			doublePullCampTarget = nil
			doublePullUntil = now + 2.0
			if IsLocationPassable(pair.mid) then
				return pair.mid
			end
		else
			return doublePullCampTarget
		end
	end

	-- Trigger a short lure toward the second camp (max once every 14s) when we're fighting one camp
	if now - lastDoublePullAt >= 14.0 then
		local distA = GetUnitToLocationDistance(b, pair.a.loc)
		local distB = GetUnitToLocationDistance(b, pair.b.loc)
		if nearA >= 1 and nearB == 0 and distA <= 620 and distB > 650 then
			lastDoublePullAt = now
			doublePullCampTarget = pair.b.loc
			doublePullUntil = now + 3.2
			return pair.b.loc
		elseif nearB >= 1 and nearA == 0 and distB <= 620 and distA > 650 then
			lastDoublePullAt = now
			doublePullCampTarget = pair.a.loc
			doublePullUntil = now + 3.2
			return pair.a.loc
		end
	end

	-- Once creeps from BOTH camps are visible, stand near the midpoint so Radiance + Acid Spray burn both!
	if nearA >= 1 and nearB >= 1 and GetUnitToLocationDistance(b, pair.mid) > 280 and IsLocationPassable(pair.mid) then
		return pair.mid
	end

	return nil
end

function X.MinionThink(hMinionUnit)
	if Minion.IsValidUnit( hMinionUnit )
	then
		if J.IsValidHero(hMinionUnit) and hMinionUnit:IsIllusion()
		then
			Minion.IllusionThink( hMinionUnit )
		end
	end
end

local AcidSpray                 = bot:GetAbilityByName( "alchemist_acid_spray" )
local UnstableConcoction        = bot:GetAbilityByName( "alchemist_unstable_concoction" )
local UnstableConcoctionThrow   = bot:GetAbilityByName( "alchemist_unstable_concoction_throw" )
local ChemicalRage              = bot:GetAbilityByName( "alchemist_chemical_rage" )
local BerserkPotion             = bot:GetAbilityByName( "alchemist_berserk_potion" )

local AcidSprayDesire, AcidSprayLocation
local UnstableConcoctionDesire
local UnstableConcoctionThrowDesire, UnstableConcoctionThrowTarget
local BerserkPotionDesire, BerserkPotionTarget
local ChemicalRageDesire

local defDuration = 2.0
local offDuration = 4.05
local maxSafeBrewTime = 4.85
local ConcoctionBrewStartTime = -100
local LastConcoctionThrowTarget = nil
local LastConcoctionThrowTime = -100

local function IsBrewingConcoction()
	return bot:HasModifier('modifier_alchemist_unstable_concoction')
		or (UnstableConcoctionThrow ~= nil and not UnstableConcoctionThrow:IsNull() and not UnstableConcoctionThrow:IsHidden())
end

-- If silenced/unable to throw while brewing Unstable Concoction, self-detonation STILL stuns
-- enemies in 250u AoE! Walk straight onto the closest enemy hero so they eat the stun too!
local function TryHugEnemyForSelfDetonate()
	if not bot:IsAlive()
	or bot:IsStunned()
	or bot:IsHexed()
	or bot:IsRooted()
	or bot:IsNightmared()
	or bot:IsChanneling()
	or not IsBrewingConcoction() then
		return false
	end

	local brewElapsed = DotaTime() - ConcoctionBrewStartTime
	local cannotThrow = bot:IsSilenced()
		or UnstableConcoctionThrow == nil
		or (UnstableConcoctionThrow == nil or UnstableConcoctionThrow:IsNull() or UnstableConcoctionThrow:IsHidden())
		or (not J.CanCastAbility(UnstableConcoctionThrow) and brewElapsed >= 2.8)
	if not cannotThrow then
		return false
	end

	local enemies = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE) or {}
	local bestEnemy = nil
	local bestDist = 9999
	for _, e in pairs(enemies) do
		if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and not e:IsInvulnerable() then
			local d = GetUnitToUnitDistance(bot, e)
			-- Slightly prefer non-magic-immune heroes who will actually get stunned
			local effD = J.CanCastOnNonMagicImmune(e) and d or (d + 350)
			if effD < bestDist then
				bestDist = effD
				bestEnemy = e
			end
		end
	end

	if bestEnemy ~= nil then
		-- Hug within 140u (self-detonate AoE is 250u!)
		if GetUnitToUnitDistance(bot, bestEnemy) > 135 then
			bot:Action_MoveToLocation(bestEnemy:GetLocation())
		else
			bot:Action_AttackUnit(bestEnemy, false)
		end
		return true
	end
	return false
end

function X.SkillsComplement()
	-- Must run BEFORE J.CanNotUseAbility(bot) because J.CanNotUseAbility returns true when silenced!

	AcidSpray = bot:GetAbilityByName( "alchemist_acid_spray" )
	UnstableConcoction = bot:GetAbilityByName( "alchemist_unstable_concoction" )
	UnstableConcoctionThrow = bot:GetAbilityByName( "alchemist_unstable_concoction_throw" )
	ChemicalRage = bot:GetAbilityByName( "alchemist_chemical_rage" )
	BerserkPotion = bot:GetAbilityByName( "alchemist_berserk_potion" )

	if TryHugEnemyForSelfDetonate() then
		return
	end

	if J.CanNotUseAbility(bot) then return end

	ChemicalRageDesire = X.ConsiderChemicalRage()
	if ChemicalRageDesire > 0
	then
		bot:Action_UseAbility(ChemicalRage)
		return
	end

	-- Throw Unstable Concoction FIRST when ready, and record target so Acid Spray immediately follows up (-armor -> physical W!)
	UnstableConcoctionThrowDesire, UnstableConcoctionThrowTarget = X.ConsiderUnstableConcoctionThrow()
	if UnstableConcoctionThrowDesire > 0 and UnstableConcoctionThrowTarget ~= nil
	then
		LastConcoctionThrowTarget = UnstableConcoctionThrowTarget
		LastConcoctionThrowTime = DotaTime()
		bot:Action_UseAbilityOnEntity(UnstableConcoctionThrow, UnstableConcoctionThrowTarget)
		return
	end

	-- Immediate W->Q physical-damage combo: drop Acid Spray right onto the W target while projectile is flying!
	AcidSprayDesire, AcidSprayLocation = X.ConsiderAcidSpray()
	if AcidSprayDesire > 0
	then
		J.SetQueuePtToINT(bot, false)
		bot:Action_UseAbilityOnLocation(AcidSpray, AcidSprayLocation)
		return
	end

	UnstableConcoctionDesire = X.ConsiderUnstableConcoction()
	if UnstableConcoctionDesire > 0
	then
		bot:Action_UseAbility(UnstableConcoction)
		ConcoctionBrewStartTime = DotaTime()
		return
	end

	BerserkPotionDesire, BerserkPotionTarget = X.ConsiderBerserkPotion()
	if BerserkPotionDesire > 0
	then
		bot:Action_UseAbilityOnEntity(BerserkPotion, BerserkPotionTarget)
		return
	end
end

function X.ConsiderAcidSpray()
	if AcidSpray == nil or not J.CanCastAbility(AcidSpray)
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = AcidSpray:GetCastRange()
	local nCastPoint = AcidSpray:GetCastPoint()
	local nRadius = AcidSpray:GetSpecialValueInt('radius')
	if nRadius == nil or nRadius <= 0 then nRadius = 550 end
	local botTarget = J.GetProperTarget(bot)
	local now = DotaTime()

	-- Priority 1: W -> Q Physical Damage Combo!
	-- Unstable Concoction deals physical damage -> immediately drop Acid Spray under the target
	-- right after throwing W so the armor reduction amplifies W's impact damage!
	if LastConcoctionThrowTarget ~= nil and (now - LastConcoctionThrowTime) <= 1.4 then
		if J.IsValidHero(LastConcoctionThrowTarget)
		and LastConcoctionThrowTarget:IsAlive()
		and J.IsInRange(bot, LastConcoctionThrowTarget, nCastRange) then
			local loc = LastConcoctionThrowTarget:GetLocation()
			LastConcoctionThrowTarget = nil
			return BOT_ACTION_DESIRE_HIGH, loc
		end
	end

	if J.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
		if nLocationAoE.count >= 2
		then
			local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
			if realEnemyCount ~= nil and #realEnemyCount >= 2
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		then
			-- Drop Acid Spray slightly ahead of moving target or directly on stunned/fighting target
			local targetLoc = botTarget:GetLocation()
			if not J.IsDisabled(botTarget) and botTarget:GetCurrentMovementSpeed() > 100 then
				targetLoc = J.GetCorrectLoc(botTarget, 0.5)
			end
			if GetUnitToLocationDistance(bot, targetLoc) <= nCastRange then
				return BOT_ACTION_DESIRE_HIGH, targetLoc
			end
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and J.IsValidHero(nInRangeEnemy[1])
		and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
		and J.IsInRange(bot, nInRangeEnemy[1], 650)
		and J.IsRunning(nInRangeEnemy[1])
		and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 40)
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not J.IsDisabled(nInRangeEnemy[1])
		then
			local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)
			if nTargetInRangeAlly ~= nil
			and ((#nTargetInRangeAlly > #nInRangeAlly)
				or (J.GetHP(bot) < 0.45 and bot:WasRecentlyDamagedByAnyHero(2.5)))
			then
				return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
			end
		end
	end

	if (J.IsDefending(bot) or J.IsPushing(bot))
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
		and nLocationAoE.count >= 4
		and J.GetMP(bot) > 0.30
		then
			return BOT_ACTION_DESIRE_MODERATE, nLocationAoE.targetloc
		end
	end

	if J.IsFarming(bot)
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(850)
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(750, true)

		if J.GetMP(bot) > 0.28 then
			-- Radiance + Acid Spray Double-Camp Midpoint Farming:
			-- Cast Acid Spray at the midpoint of 2 adjacent camps so Radiance drags both camps into the acid!
			if (J.HasItem(bot, "item_radiance") or AcidSpray:GetLevel() >= 3)
			and nNeutralCreeps ~= nil and #nNeutralCreeps >= 2 then
				local pair = X.FindNearbyDoubleCampPair(bot, 900)
				if pair ~= nil and GetUnitToLocationDistance(bot, pair.mid) <= nCastRange then
					return BOT_ACTION_DESIRE_HIGH, pair.mid
				end
			end

			local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
			if J.IsAttacking(bot) or J.HasItem(bot, "item_radiance") then
				if nNeutralCreeps ~= nil
				and ((#nNeutralCreeps >= 2 and nLocationAoE.count >= 2)
					or (#nNeutralCreeps >= 1 and nNeutralCreeps[1]:IsAncientCreep()))
				then
					local targetLoc = (nLocationAoE.count >= 1) and nLocationAoE.targetloc or nNeutralCreeps[1]:GetLocation()
					return BOT_ACTION_DESIRE_HIGH, targetLoc
				end

				if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
				and nLocationAoE.count >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
				end
			end
		end
	end

	if J.IsLaning(bot)
	then
		local bCore = J.IsCore(bot)
		local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)

		if not bSupYieldLane then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(750, true)
			local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)

			if J.GetMP(bot) > 0.55
			and nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
			and nLocationAoE.count >= 3
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		elseif J.GetMP(bot) > 0.45 then
			-- Support lane zoning: drop Acid Spray on enemy hero away from friendly core's low-HP creeps
			local nLaneEnemies = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
			for _, enemyHero in pairs(nLaneEnemies) do
				if J.IsValidHero(enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				and J.IsInRange(bot, enemyHero, nCastRange - 50)
				then
					local nLowCreepsNear = 0
					local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
					for _, creep in pairs(nEnemyLaneCreeps) do
						if J.IsValid(creep)
						and GetUnitToUnitDistance(enemyHero, creep) <= nRadius
						and J.GetHP(creep) < 0.45
						then
							nLowCreepsNear = nLowCreepsNear + 1
						end
					end
					if nLowCreepsNear == 0 then
						return BOT_ACTION_DESIRE_MODERATE, enemyHero:GetLocation()
					end
				end
			end
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderUnstableConcoction()
	if UnstableConcoction == nil or not J.CanCastAbility(UnstableConcoction)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nCastRange = UnstableConcoction:GetCastRange()
	local nDamage = UnstableConcoction:GetSpecialValueInt('max_damage')

	local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and J.IsInRange(bot, enemyHero, nCastRange - 150)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			if enemyHero:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH
			end

			if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PHYSICAL)
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_abaddon_aphotic_shield')
			and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
			and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not enemyHero:HasModifier('modifier_item_solar_crest_armor_addition')
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange - 125, true, BOT_MODE_NONE)

		for _, enemyHero in pairs(nInRangeEnemy)
		do
			if J.IsValidTarget(enemyHero)
			and J.CanCastOnNonMagicImmune(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not J.IsDisabled(enemyHero)
			and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
			and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
			and not enemyHero:HasModifier('modifier_legion_commander_duel')
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			then
				local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1000, false, BOT_MODE_NONE)
				if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
				and #nInRangeAlly >= #nTargetInRangeAlly
				then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot, nCastRange + 175, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and J.IsValidHero(nInRangeEnemy[1])
		and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
		and J.IsInRange(bot, nInRangeEnemy[1], nCastRange - 150)
		and J.IsRunning(nInRangeEnemy[1])
		and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 35)
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not J.IsDisabled(nInRangeEnemy[1])
		and not nInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
		and not nInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not nInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)
			if nTargetInRangeAlly ~= nil
			and ((#nTargetInRangeAlly > #nInRangeAlly)
				or (J.GetHP(bot) < 0.6 and bot:WasRecentlyDamagedByAnyHero(2.2)))
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if not J.IsCore(bot) then
		-- Support peel & setup: brew concoction to protect a retreating/damaged ally or zone enemy diving a core
		local nInRangeAlly = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_NONE)
		for _, allyHero in pairs(nInRangeAlly) do
			if J.IsValidHero(allyHero)
			and allyHero ~= bot
			and not allyHero:IsIllusion()
			and (J.IsRetreating(allyHero) or J.GetHP(allyHero) < 0.55)
			and allyHero:WasRecentlyDamagedByAnyHero(2.5)
			then
				for _, enemyHero in pairs(nEnemyHeroes) do
					if J.IsValidHero(enemyHero)
					and J.CanCastOnNonMagicImmune(enemyHero)
					and not J.IsSuspiciousIllusion(enemyHero)
					and not J.IsDisabled(enemyHero)
					and J.IsInRange(bot, enemyHero, nCastRange - 125)
					and J.IsInRange(allyHero, enemyHero, 700)
					then
						return BOT_ACTION_DESIRE_HIGH
					end
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderUnstableConcoctionThrow()
	if UnstableConcoctionThrow == nil
	or UnstableConcoctionThrow:IsHidden()
	or not J.CanCastAbility(UnstableConcoctionThrow)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = UnstableConcoctionThrow:GetCastRange()
	local nDamage = (UnstableConcoction ~= nil and not UnstableConcoction:IsNull() and UnstableConcoction:GetSpecialValueInt("max_damage") or 0)
	local brewElapsed = DotaTime() - ConcoctionBrewStartTime

	local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			-- Interrupt channeling immediately (even before full brew!)
			if enemyHero:IsChanneling() and brewElapsed >= 0.8
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end

			if brewElapsed >= offDuration
			and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PHYSICAL)
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_abaddon_aphotic_shield')
			and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
			and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not enemyHero:HasModifier('modifier_item_solar_crest_armor_addition')
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange - 125, true, BOT_MODE_NONE)

		for _, enemyHero in pairs(nInRangeEnemy)
		do
			if J.IsValidTarget(enemyHero)
			and J.CanCastOnNonMagicImmune(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not J.IsDisabled(enemyHero)
			and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
			and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
			and not enemyHero:HasModifier('modifier_legion_commander_duel')
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			and brewElapsed >= offDuration
			then
				local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1000, false, BOT_MODE_NONE)
				if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
				and #nInRangeAlly >= #nTargetInRangeAlly
				then
					return BOT_ACTION_DESIRE_HIGH, enemyHero
				end
			end
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot, 800, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and J.IsValidHero(nInRangeEnemy[1])
		and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
		and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not nInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
		and not nInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not nInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
		and brewElapsed >= defDuration
		then
			local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)
			if nTargetInRangeAlly ~= nil
			and ((#nTargetInRangeAlly > #nInRangeAlly)
				or (J.GetHP(bot) < 0.6 and bot:WasRecentlyDamagedByAnyHero(2.2)))
			then
				return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]
			end
		end
	end

	-- Safety release before self-detonation: throw at ANY valid enemy hero in range once brew >= 4.4s
	-- (or >= 2.0s if enemy is about to leave cast range!)
	if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1 then
		for _, enemyHero in pairs(nEnemyHeroes) do
			if J.IsValidHero(enemyHero) and J.CanCastOnNonMagicImmune(enemyHero) and not J.IsSuspiciousIllusion(enemyHero) then
				local d = GetUnitToUnitDistance(bot, enemyHero)
				if brewElapsed >= maxSafeBrewTime - 0.55
				or (brewElapsed >= defDuration and d >= nCastRange - 110) then
					return BOT_ACTION_DESIRE_HIGH, enemyHero
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderChemicalRage()
	if ChemicalRage == nil or not J.CanCastAbility(ChemicalRage)
	then
		return BOT_ACTION_DESIRE_NONE
	end
	if bot:HasModifier('modifier_alchemist_chemical_rage') then
		return BOT_ACTION_DESIRE_NONE
	end

	local botHP = J.GetHP(bot)
	local botTarget = J.GetProperTarget(bot)

	-- 1) Cheap CD sustain rule: unconditionally pop Chemical Rage whenever HP < 50% outside fountain!
	if botHP < 0.50 and bot:DistanceFromFountain() > 1400 then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 2) Pre-teamfight / engagement: pop BEFORE taking burst so flat regen + MS + BAT are active immediately!
	if J.IsInTeamFight(bot, 1300)
	then
		local nRealInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1050)
		if nRealInRangeEnemy ~= nil and #nRealInRangeEnemy >= 1
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidHero(botTarget)
		and J.IsInRange(bot, botTarget, 950)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Even before active mode switches to ATTACK, if >=2 enemy heroes step within 950u -> pre-pop R!
	local closeEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 950)
	if closeEnemies ~= nil and #closeEnemies >= 2 and bot:DistanceFromFountain() > 1400 then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 3) Retreat escape / dispel / regen
	if J.IsRetreating(bot)
	then
		local nInRangeEnemy = J.GetNearbyHeroes(bot, 1100, true, BOT_MODE_NONE)
		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
		and (botHP < 0.65 or bot:WasRecentlyDamagedByAnyHero(2.0))
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- 4) Objective melting (Towers / Barracks / Roshan / Tormentor — no arbitrary minute cutoff!)
	if J.IsPushing(bot) and J.IsValidBuilding(botTarget) and J.IsInRange(bot, botTarget, 450) and J.IsAttacking(bot) then
		return BOT_ACTION_DESIRE_HIGH
	end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, 550)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
		and J.IsInRange(bot, botTarget, 450)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBerserkPotion()
	if BerserkPotion == nil
	or not BerserkPotion:IsTrained()
	or not J.CanCastAbility(BerserkPotion)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = BerserkPotion:GetCastRange()

	local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
	for _, allyHero in pairs(nAllyHeroes)
	do
		if J.IsValidHero(allyHero)
		and J.IsInRange(bot, allyHero, nCastRange)
		and not allyHero:HasModifier('modifier_legion_commander_press_the_attack')
		and not allyHero:HasModifier('modifier_item_satanic_unholy')
		and not allyHero:HasModifier('modifier_alchemist_berserk_potion')
		and not allyHero:IsInvulnerable()
		and not allyHero:IsIllusion()
		and allyHero:CanBeSeen()
		then
			if J.IsDisabled(allyHero)
			then
				return BOT_ACTION_DESIRE_HIGH, allyHero
			end

			if J.IsRetreating(allyHero)
			and J.IsRunning(allyHero)
			and J.GetHP(allyHero) < 0.6
			and allyHero:WasRecentlyDamagedByAnyHero(2.5)
			and allyHero:IsFacingLocation(GetAncient(GetTeam()):GetLocation(), 45)
			then
				return BOT_ACTION_DESIRE_HIGH, allyHero
			end

			if J.IsGoingOnSomeone(allyHero)
			then
				local allyTarget = J.GetProperTarget(allyHero)

				if J.IsValidHero(allyTarget)
				and allyHero:IsFacingLocation( allyTarget:GetLocation(), 20)
				and J.IsInRange(allyHero, allyTarget, allyHero:GetAttackRange() + 100)
				then
					return BOT_ACTION_DESIRE_HIGH, allyHero
				end

				if J.GetHP(allyHero) < 0.33
				then
					return BOT_ACTION_DESIRE_HIGH, allyHero
				end
			end

			if not J.IsCore(bot)
			and allyHero ~= bot
			and J.GetHP(allyHero) < 0.55
			and allyHero:WasRecentlyDamagedByAnyHero(3.0)
			then
				return BOT_ACTION_DESIRE_HIGH, allyHero
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

return X
