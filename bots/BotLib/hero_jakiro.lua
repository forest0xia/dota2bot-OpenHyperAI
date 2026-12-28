----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------
local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local isCoreCarry = ( sRole == 'pos_1' or sRole == 'pos_2' )

-- 7.42 VPK Talent Map (npc_dota_hero_jakiro.txt):
--   Lv10: [1] -30 Liquid Fire AS slow          | [2] +100 Ice Path damage
--   Lv15: [3] +175 Attack Range                | [4] -3.5s Dual Breath cooldown
--   Lv20: [5] +0.4s Ice Path stun & duration   | [6] +25 Macropyre damage
--   Lv25: [7] +100% Dual Breath dmg & range    | [8] +3.5% Max HP/s Liquid Fire & Liquid Ice
local tTalentTreeList = isCoreCarry and {
	['t25'] = {10, 0}, -- [8] +3.5% Max HP/s Liquid Fire & Ice
	['t20'] = {0, 10}, -- [5] +0.4s Ice Path stun
	['t15'] = {0, 10}, -- [3] +175 Attack Range (core Double-Trouble right-click scaling!)
	['t10'] = {0, 10}, -- [1] -30 Liquid Fire AS slow
} or {
	['t25'] = {10, 0}, -- [8] +3.5% Max HP/s Liquid Fire & Ice
	['t20'] = {0, 10}, -- [5] +0.4s Ice Path stun
	['t15'] = {10, 0}, -- [4] -3.5s Dual Breath CD
	['t10'] = {0, 10}, -- [1] -30 Liquid Fire AS slow
}

local tAllAbilityBuildList = isCoreCarry and {
	-- Pos 1/2 Core: max Q (waveclear/slow) + max E (Liquid Fire/Ice harass, tower melt, 15m Shard dual-orb), 1pt W at Lv4
	{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},
} or {
	-- Pos 3/4/5 Support/Utility: max Q -> max W (hard stun) -> E
	{1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_null_talisman",
	"item_magic_wand",
	"item_power_treads_int",
	"item_maelstrom",
	"item_aghanims_shard", -- Early 15m Shard: 0-mana independent Liquid Fire + Liquid Ice!
	"item_mjollnir",
	"item_dragon_lance",
	"item_hurricane_pike",
	"item_shivas_guard",
	"item_black_king_bar",
	"item_sheepstick",
	"item_travel_boots_2",
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
	"item_blood_grenade",
	"item_priest_outfit",
	"item_mekansm",
	"item_glimmer_cape",
	"item_aghanims_shard", -- Early 15m Shard: dual-orb slow + burn + 0 mana!
	"item_force_staff",
	"item_guardian_greaves",
	"item_spirit_vessel",
	"item_ultimate_scepter",
	"item_shivas_guard",
	"item_ultimate_scepter_2",
	"item_sheepstick",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_blood_grenade",
	"item_priest_outfit",
	"item_force_staff",
	"item_glimmer_cape",
	"item_aghanims_shard", -- Early 15m Shard: dual-orb Liquid Fire + Liquid Ice!
	"item_mekansm",
	"item_guardian_greaves",
	"item_pipe",
	"item_cyclone",
	"item_sheepstick",
	"item_wind_waker",
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

-- Pos 1/2 Physical On-Hit Carry Jakiro (Patch 7.42 Double Trouble innate):
--   * Double Trouble fires a second attack 0.2s later (-20% dmg at Lv30 = 1.6x DPS + DOUBLE on-hit proc frequency!)
--   * 1st core: Maelstrom -> early 15m Shard -> Mjollnir (double lightning procs, flash farm, magic dmg vs high armor)
--   * 2nd core: Dragon Lance -> Specialist's Array -> Hydra's Breath (split multi-target attacks + attack range)
--   * 3rd core: Skull Basher (ultra-fast double-head attack frequency procs ranged 10% bash reliably) + BKB/Bloodthorn!
sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_null_talisman",
	"item_magic_wand",
	"item_power_treads_int",
	"item_maelstrom",
	"item_aghanims_shard",
	"item_mjollnir",
	"item_dragon_lance",
	"item_specialists_array",
	"item_hydras_breath",
	"item_travel_boots_2",
	"item_ultimate_scepter_2",
	"item_basher",
	"item_black_king_bar",
	"item_bloodthorn",
	"item_abyssal_blade",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']

-- Dynamic enemy-lineup adaptation for Core Pos 1/2 Physical On-Hit Jakiro
function X.GetDynamicBuyList(hBot, enemyProfile, baseList)
	local pos = J.GetPosition(hBot) or 5
	if pos >= 3 then
		return baseList
	end

	local p = enemyProfile or {
		hardDisableScore = 2.0,
		magicBurstCount = 1,
		physCarryCount = 1,
		evasionCount = 0,
		megaRegenCount = 0,
		glimmerSaveCount = 0,
		liveGlimmerCount = 0,
	}

	local build = {
		"item_tango",
		"item_double_branches",
		"item_null_talisman",
		"item_magic_wand",
		"item_power_treads_int",
		"item_maelstrom",
		"item_aghanims_shard",
		"item_mjollnir",
		"item_dragon_lance",
		"item_specialists_array",
		"item_hydras_breath",
		"item_travel_boots_2",
		"item_ultimate_scepter_2",
	}
	local added = {}
	for _, it in ipairs(build) do added[it] = true end
	local function AddUnique(it)
		if it ~= nil and not added[it] then
			added[it] = true
			build[#build + 1] = it
		end
	end

	local lateSlots = 0
	local MAX_LATE_SLOTS = 3
	local function AddLateSlot(it)
		if it ~= nil and not added[it] and lateSlots < MAX_LATE_SLOTS then
			added[it] = true
			build[#build + 1] = it
			lateSlots = lateSlots + 1
			return true
		end
		return false
	end

	-- Collect situational counter items first so they replace Bloodthorn / Abyssal instead of exceeding 6 slots
	local situational = {}
	if (p.evasionCount or 0) >= 1 then
		situational[#situational + 1] = "item_monkey_king_bar"
	end
	if (p.megaRegenCount or 0) >= 1 then
		situational[#situational + 1] = "item_skadi"
	end
	if (p.liveGlimmerCount or 0) >= 2 or (p.glimmerSaveCount or 0) >= 3 then
		situational[#situational + 1] = "item_nullifier"
	end

	local needBKB = ((p.hardDisableScore or 0) >= 2.0 or (p.magicBurstCount or 0) >= 2)
	local bkbFirst = ((p.hardDisableScore or 0) >= 3.0 or (p.magicBurstCount or 0) >= 2)
	local wantBasher = (MAX_LATE_SLOTS - (needBKB and 1 or 0) - #situational) >= 1

	-- Squishy Int core vulnerable to initiation: prioritize BKB right after Hydra's Breath vs heavy disables/burst
	if bkbFirst then
		AddLateSlot("item_black_king_bar")
		if wantBasher then
			AddLateSlot("item_basher")
		end
	else
		if wantBasher then
			AddLateSlot("item_basher")
		end
		if needBKB then
			AddLateSlot("item_black_king_bar")
		end
	end

	-- On-hit / counter scaling (Double Trouble doubles proc frequency for MKB / Bloodthorn / Basher!)
	for _, it in ipairs(situational) do
		AddLateSlot(it)
	end

	AddLateSlot("item_bloodthorn")
	AddLateSlot("item_sheepstick")
	if added["item_basher"] then
		AddUnique("item_abyssal_blade")
	end
	AddUnique("item_moon_shard")
	return build
end

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_mjollnir",
	"item_null_talisman",

	"item_hydras_breath",
	"item_null_talisman",

	"item_shivas_guard",
	"item_null_talisman",

	"item_pipe",
	"item_urn_of_shadows",

	"item_basher",
	"item_magic_wand",

	"item_black_king_bar",
	"item_magic_wand",

	"item_monkey_king_bar",
	"item_magic_wand",

	"item_skadi",
	"item_magic_wand",

	"item_nullifier",
	"item_magic_wand",

	"item_black_king_bar",
	"item_quelling_blade",

	"item_ultimate_scepter",
	"item_magic_wand",

	"item_cyclone",
	"item_magic_wand",

	"item_shivas_guard",
	'item_magic_wand',

	"item_travel_boots_2",
	"item_magic_wand",

	"item_travel_boots_2",
	"item_power_treads",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = true

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

npc_dota_hero_jakiro (Patch 7.42)

"Ability1"		"jakiro_dual_breath"
"Ability2"		"jakiro_ice_path"
"Ability3"		"jakiro_liquid_fire"
"Ability4"		"jakiro_liquid_ice"
"Ability5"		"jakiro_double_trouble"
"Ability6"		"jakiro_macropyre"

--]]

local abilityQ = bot:GetAbilityByName('jakiro_dual_breath')
local abilityW = bot:GetAbilityByName('jakiro_ice_path')
local abilityE = bot:GetAbilityByName('jakiro_liquid_fire')
local abilityAS = bot:GetAbilityByName('jakiro_liquid_ice')
local abilityR = bot:GetAbilityByName('jakiro_macropyre')

local castQDesire, castQTarget
local castWDesire, castWLocation
local castEDesire, castETarget
local castASDesire, castASTarget
local castRDesire, castRLocation

function X.SkillsComplement()
	if J.CanNotUseAbility( bot ) then return end

	abilityQ  = bot:GetAbilityByName('jakiro_dual_breath')
	abilityW  = bot:GetAbilityByName('jakiro_ice_path')
	abilityE  = bot:GetAbilityByName('jakiro_liquid_fire')
	abilityAS = bot:GetAbilityByName('jakiro_liquid_ice')
	abilityR  = bot:GetAbilityByName('jakiro_macropyre')

	-- Teamfight rhythm ("roll keyboard then right-click"):
	--   1) W Ice Path (hard stun) -> 2) R Macropyre (burn zone) -> 3) Q Dual Breath (heavy slow+burn)
	--   -> 4) E Liquid Fire (AS slow+burn) -> 5) AS Liquid Ice (MS slow+bonus dmg; independent 0-mana CD with Shard!)
	--   Once spells are on CD, auto-attack continuously with Double Trouble + Mjollnir/Hydra/Basher!
	castWDesire, castWLocation = X.ConsiderW()
	if ( castWDesire > 0 )
	then
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnLocation( abilityW, castWLocation )
		return
	end

	castRDesire, castRLocation = X.ConsiderR()
	if ( castRDesire > 0 )
	then
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnLocation( abilityR, castRLocation )
		return
	end

	castQDesire, castQTarget = X.ConsiderQ()
	if ( castQDesire > 0 )
	then
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnLocation( abilityQ, castQTarget )
		return
	end

	castEDesire, castETarget = X.ConsiderE()
	if ( castEDesire > 0 )
	then
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnEntity( abilityE, castETarget )
		return
	end

	castASDesire, castASTarget = X.ConsiderAS()
	if ( castASDesire > 0 )
	then
		J.SetQueuePtToINT( bot, true )
		bot:ActionQueue_UseAbilityOnEntity( abilityAS, castASTarget )
		return
	end
end

function X.ConsiderQ()
	if not J.CanCastAbility(abilityQ) then return 0 end

	local nCastRange = J.GetProperCastRange(false, bot, abilityQ:GetCastRange())
	local nCastPoint = abilityQ:GetCastPoint()
	local manaCost = abilityQ:GetManaCost()
	local nRadius = abilityQ:GetSpecialValueInt( "start_radius" )
	local nDuration = abilityQ:GetDuration()
	nDuration = (nDuration and nDuration > 0) and nDuration or 5
	local nSpeed = abilityQ:GetSpecialValueInt( 'speed' )
	local nDamage = abilityQ:GetSpecialValueInt( 'burn_damage' )

	local botTarget = J.GetProperTarget( bot )
	local nEnemyHeroes = bot:GetNearbyHeroes( 1600, true, BOT_MODE_NONE )

    for _, enemy in pairs(nEnemyHeroes)
    do
        if  J.IsValidHero(enemy)
        and J.IsInRange(bot, enemy, nCastRange)
        and J.CanCastOnNonMagicImmune(enemy)
        and J.WillKillTarget(enemy, nDamage * nDuration, DAMAGE_TYPE_MAGICAL, nDuration)
        and not enemy:HasModifier('modifier_abaddon_borrowed_time')
        and not enemy:HasModifier('modifier_dazzle_shallow_grave')
        and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemy:HasModifier('modifier_oracle_false_promise_timer')
        and not enemy:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(enemy, nCastPoint)
        end
    end

	if J.IsInTeamFight( bot, 1300 )
	then
		local nLocationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
		local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

		if #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_LOW, nLocationAoE.targetloc
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
		and J.CanCastOnNonMagicImmune( botTarget )
		and J.IsInRange( botTarget, bot, nCastRange )
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, nCastPoint)
		end
	end

	if J.IsRetreating( bot )
	and not J.IsRealInvisible(bot)
	and bot:WasRecentlyDamagedByAnyHero(3.0)
	then
        if J.IsValidHero(nEnemyHeroes[1])
        and J.CanCastOnNonMagicImmune(nEnemyHeroes[1])
        and J.IsInRange(bot, nEnemyHeroes[1], nCastRange)
        and J.IsChasingTarget(nEnemyHeroes[1], bot)
        and not nEnemyHeroes[1]:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]:GetLocation()
		end

		local nLocationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 100, nRadius * 1.6, nCastPoint, 0 )
		if nLocationAoE.count >= 2 and #nEnemyHeroes >= 2
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	local tEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
	local bCore = J.IsCore(bot)

	if J.IsLaning(bot) then
		-- Core laning harass
		if bCore and J.GetManaAfter(manaCost) >= 0.45 then
			for _, enemy in pairs(nEnemyHeroes) do
				if J.IsValidHero(enemy)
				and J.IsInRange(bot, enemy, nCastRange)
				and J.CanCastOnNonMagicImmune(enemy)
				and not J.IsSuspiciousIllusion(enemy)
				then
					return BOT_ACTION_DESIRE_MODERATE, J.GetCorrectLoc(enemy, nCastPoint)
				end
			end
		end

		-- Laning CS: Pos 4/5 supports yield when allied core is within 1200
		if (bCore and J.GetManaAfter(manaCost) >= 0.35)
		or (not bCore and J.GetManaAfter(manaCost) >= 0.45 and not J.IsThereNonSelfCoreNearby(1200))
		then
			local killable = {}
			local nBurstDamage = nDamage * 2.5
			for _, creep in pairs(tEnemyLaneCreeps or {}) do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				and J.WillKillTarget(creep, nBurstDamage, DAMAGE_TYPE_MAGICAL, 1.5)
				then
					if J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep) then
						return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
					end
					table.insert(killable, creep)
				end
			end
			if #killable >= 2 then
				return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(killable)
			end
		end
	end

	if J.IsPushing(bot)
	and J.GetManaAfter(manaCost) >= 0.40
	and (bCore or not J.IsThereNonSelfCoreNearby(1200))
	then
		if #tEnemyLaneCreeps >= 3
		and J.CanBeAttacked(tEnemyLaneCreeps[1])
		and not tEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(tEnemyLaneCreeps)
		end
	end

	if J.IsDefending(bot)
	and J.GetManaAfter(manaCost) >= 0.35
	then
		if #tEnemyLaneCreeps >= 3
		and J.CanBeAttacked(tEnemyLaneCreeps[1])
		and not tEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(tEnemyLaneCreeps)
		end
	end

	-- Farming (neutral camps + lane waves; trust Desire layer for pos 1-5)
	if J.IsFarming(bot)
	and J.GetManaAfter(manaCost) >= 0.30
	then
		local tNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
		if tNeutralCreeps ~= nil and #tNeutralCreeps >= 1 then
			local validCount = 0
			local hasBig = false
			for _, creep in pairs(tNeutralCreeps) do
				if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep) then
					validCount = validCount + 1
					if creep:IsAncientCreep() or creep:GetHealth() >= 500 then
						hasBig = true
					end
				end
			end
			if validCount >= 2 or (validCount >= 1 and hasBig) then
				return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(tNeutralCreeps)
			end
		end

		local tCreeps = bot:GetNearbyCreeps(nCastRange, true)
		if #tCreeps >= 2
		and J.CanBeAttacked(tCreeps[1])
		and not tCreeps[1]:HasModifier('modifier_fountain_glyph')
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(tCreeps)
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if  J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if  J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0

end

function X.ConsiderW()

	if not J.CanCastAbility(abilityW) then return 0 end

	local nCastRange = J.GetProperCastRange(false, bot, abilityW:GetCastRange())
	local nCastPoint = abilityW:GetCastPoint()
	local manaCost = abilityW:GetManaCost()
	local nRadius = abilityW:GetSpecialValueInt( "path_radius" )
	local nDelay = abilityW:GetSpecialValueFloat( 'path_delay' )
	local nDamage = abilityW:GetSpecialValueInt( 'damage' )

	local botTarget = J.GetProperTarget( bot )
	local nEnemyHeroes = bot:GetNearbyHeroes( nCastRange + 200, true, BOT_MODE_NONE )
	local hNearEnemyHeroList = bot:GetNearbyHeroes( nCastRange, true, BOT_MODE_NONE )

	for _, enemy in pairs( nEnemyHeroes )
	do
		if J.IsValidHero(enemy)
		and J.IsInRange(bot, enemy, nCastRange + 200)
		and J.CanCastOnNonMagicImmune(enemy)
		then
			if enemy:IsChanneling() then
				return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation()
			end
		end
	end

	if J.IsRetreating( bot )
	and not J.IsRealInvisible(bot)
	then
		if #nEnemyHeroes > 0 and bot:WasRecentlyDamagedByAnyHero( 2.0 ) then
			local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 100, nRadius * 1.6, nCastPoint, 0 )
			if locationAoE.count >= 1 and #hNearEnemyHeroList >= 1
			then
				return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
			end
		end
	end


	if ( J.IsPushing( bot ) or J.IsDefending( bot ) ) and J.IsAllowedToSpam( bot, manaCost )
	then
		local lanecreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		local locationAoE = bot:FindAoELocation( true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0 )
		if ( locationAoE.count >= 6 and #lanecreeps >= 6 )
		then
			return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
		end
	end


	if J.IsInTeamFight( bot, 1300 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, nDelay + nCastPoint, 0 )
		local nInRangeEnemy = J.GetEnemiesNearLoc(locationAoE.targetloc, nRadius)
		if #nInRangeEnemy >= 2
		then
			return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
		and J.CanCastOnNonMagicImmune( botTarget )
		and J.IsInRange( botTarget, bot, nCastRange - 150 )
		and not J.IsDisabled( botTarget )
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, nDelay + nCastPoint)
		end
	end

	return BOT_ACTION_DESIRE_NONE

end


function X.ConsiderE()

	if not J.CanCastAbility(abilityE) then return 0 end

	local nCastRange = bot:GetAttackRange() + 200
	if nCastRange > 1300 then nCastRange = 1300 end

	local botTarget = J.GetProperTarget( bot )
	local aTarget = bot:GetAttackTarget()
	local nEnemyHeroes = bot:GetNearbyHeroes( nCastRange, true, BOT_MODE_NONE )
	local nRadius = 300

	--团战中对作用数量最多或物理输出最强的敌人使用
	if J.IsInTeamFight( bot, 1200 )
	then
		local npcMostAoeEnemy = nil
		local nMostAoeECount = 1
		local nEnemysHerosInBonus = bot:GetNearbyHeroes( nCastRange + 299, true, BOT_MODE_NONE )
		local nEnemysHerosInRange = bot:GetNearbyHeroes( nCastRange + 43, true, BOT_MODE_NONE )
		local nEmemysCreepsInRange = bot:GetNearbyCreeps( nCastRange + 43, true )
		local nAllEnemyUnits = J.CombineTwoTable( nEnemysHerosInRange, nEmemysCreepsInRange )

		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0

		for _, npcEnemy in pairs( nAllEnemyUnits )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
			then

				local nEnemyHeroCount = J.GetAroundTargetEnemyHeroCount( npcEnemy, nRadius )
				if ( nEnemyHeroCount > nMostAoeECount )
				then
					nMostAoeECount = nEnemyHeroCount
					npcMostAoeEnemy = npcEnemy
				end

				if npcEnemy:IsHero()
				then
					local npcEnemyDamage = npcEnemy:GetEstimatedDamageToTarget( false, bot, 3.0, DAMAGE_TYPE_PHYSICAL )
					if ( npcEnemyDamage > nMostDangerousDamage )
					then
						nMostDangerousDamage = npcEnemyDamage
						npcMostDangerousEnemy = npcEnemy
					end
				end
			end
		end

		if ( npcMostAoeEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostAoeEnemy
		end

		if ( npcMostDangerousEnemy ~= nil )
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy
		end
	end


	if J.IsValidBuilding(aTarget)
	and J.IsInRange( aTarget, bot, nCastRange )
	then
		return BOT_ACTION_DESIRE_HIGH, aTarget
	end


	if aTarget == nil and #nEnemyHeroes == 0
	then
		local hEnemyTowerList = bot:GetNearbyTowers( nCastRange + 36, true )
		local hEnemyBarrackList = bot:GetNearbyBarracks( nCastRange + 36, true )
		local hTarget = hEnemyTowerList[1]
		if hTarget == nil then hTarget = hEnemyBarrackList[1] end
		if hTarget ~= nil
			and not hTarget:IsAttackImmune()
			and not hTarget:IsInvulnerable()
			and not hTarget:HasModifier( "modifier_fountain_glyph" )
			and not hTarget:HasModifier( "modifier_backdoor_protection_active" )
		then
			return BOT_ACTION_DESIRE_HIGH, hTarget
		end
	end


	if ( J.IsPushing( bot ) or J.IsDefending( bot ) )
	then
		local towers = bot:GetNearbyTowers( nCastRange, true )
		if J.IsValidBuilding(towers[1]) and J.CanBeAttacked(towers[1])
		then
			return BOT_ACTION_DESIRE_HIGH, towers[1]
		end
		local barracks = bot:GetNearbyBarracks( nCastRange, true )
		if J.IsValidBuilding(barracks[1]) and J.CanBeAttacked(barracks[1])
		then
			return BOT_ACTION_DESIRE_HIGH, barracks[1]
		end
		local creeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if #creeps >= 2 and J.IsValid(creeps[1]) and J.CanBeAttacked(creeps[1])
		then
			return BOT_ACTION_DESIRE_HIGH, creeps[1]
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if  J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if  J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	-- Laning harass & CS (Liquid Fire is 0-mana orb; Pos 4/5 yield creep last hits when allied core nearby)
	local bCore = J.IsCore(bot)
	if J.IsLaning(bot) then
		if bCore and #nEnemyHeroes >= 1 then
			for _, enemy in pairs(nEnemyHeroes) do
				if J.IsValidHero(enemy)
				and J.CanCastOnNonMagicImmune(enemy)
				and not J.IsSuspiciousIllusion(enemy)
				then
					return BOT_ACTION_DESIRE_MODERATE, enemy
				end
			end
		end

		if bCore or not J.IsThereNonSelfCoreNearby(1200) then
			local laneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
			for _, creep in pairs(laneCreeps or {}) do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
				then
					return BOT_ACTION_DESIRE_MODERATE, creep
				end
			end
			if laneCreeps ~= nil and #laneCreeps >= 2 and J.IsValid(laneCreeps[1]) and J.CanBeAttacked(laneCreeps[1]) then
				return BOT_ACTION_DESIRE_MODERATE, laneCreeps[1]
			end
		end
	end

	-- Fast wave / neutral camp clear when farming (free with Shard, very cheap without; trust Desire layer for pos 1-5)
	if J.IsFarming(bot) and (bot:HasModifier('modifier_item_aghanims_shard') or J.GetMP(bot) >= 0.30) then
		local neutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
		if neutralCreeps ~= nil and #neutralCreeps >= 1 then
			local bestCreep = nil
			local bestHP = 0
			for _, c in pairs(neutralCreeps) do
				if J.IsValid(c) and J.CanBeAttacked(c) and not J.IsRoshan(c) and c:GetHealth() > bestHP then
					bestHP = c:GetHealth()
					bestCreep = c
				end
			end
			if bestCreep ~= nil and (#neutralCreeps >= 2 or bestHP >= 250) then
				return BOT_ACTION_DESIRE_HIGH, bestCreep
			end
		end

		local creeps = bot:GetNearbyCreeps(nCastRange, true)
		if creeps ~= nil and #creeps >= 2 and J.IsValid(creeps[1]) and J.CanBeAttacked(creeps[1]) then
			return BOT_ACTION_DESIRE_HIGH, creeps[1]
		end
	end

	return BOT_ACTION_DESIRE_NONE

end

function X.ConsiderAS()
	if not J.CanCastAbility(abilityAS) then return 0 end

	-- Patch 7.42 VPK: jakiro_liquid_ice targets HERO | BASIC (NOT buildings!).
	-- With Aghanim's Shard, shares_cooldown = 0 and mana cost = 0 -> independent 4s CD orb alongside Liquid Fire!
	local nCastRange = bot:GetAttackRange() + 200
	if nCastRange > 1300 then nCastRange = 1300 end

	local hasShard = bot:HasModifier('modifier_item_aghanims_shard')
	local botTarget = J.GetProperTarget( bot )
	local nEnemyHeroes = bot:GetNearbyHeroes( nCastRange, true, BOT_MODE_NONE )

	-- Teamfight: apply heavy MS slow + bonus damage per spell/attack instance to priority enemy hero!
	if J.IsInTeamFight( bot, 1200 ) then
		local bestTarget = nil
		local bestScore = -1
		for _, enemy in pairs( nEnemyHeroes or {} ) do
			if J.IsValidHero( enemy )
			and not J.IsSuspiciousIllusion( enemy )
			and J.CanCastOnNonMagicImmune( enemy )
			then
				local sc = (J.IsCore(enemy) and 1.3 or 1.0) * (1.2 - J.GetHP(enemy))
				if enemy == botTarget then sc = sc + 0.5 end
				if sc > bestScore then
					bestScore = sc
					bestTarget = enemy
				end
			end
		end
		if bestTarget ~= nil then
			return BOT_ACTION_DESIRE_HIGH, bestTarget
		end
	end

	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsRetreating( bot ) and not J.IsRealInvisible( bot ) then
		if J.IsValidHero( nEnemyHeroes[1] )
		and J.CanCastOnNonMagicImmune( nEnemyHeroes[1] )
		and J.IsInRange( bot, nEnemyHeroes[1], nCastRange )
		then
			return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]
		end
	end

	if J.IsDoingRoshan( bot ) then
		if J.IsRoshan( botTarget )
		and J.CanCastOnNonMagicImmune( botTarget )
		and J.IsInRange( bot, botTarget, nCastRange )
		and J.IsAttacking( bot )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsDoingTormentor( bot ) then
		if J.IsTormentor( botTarget )
		and J.IsInRange( bot, botTarget, nCastRange )
		and J.IsAttacking( bot )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	-- Laning harass & CS (Core harass; Pos 4/5 yield creep CS when allied core nearby)
	local bCore = J.IsCore(bot)
	if J.IsLaning( bot ) and (hasShard or J.GetMP( bot ) >= 0.45) then
		if bCore and #nEnemyHeroes >= 1 then
			for _, enemy in pairs( nEnemyHeroes ) do
				if J.IsValidHero( enemy )
				and J.CanCastOnNonMagicImmune( enemy )
				and not J.IsSuspiciousIllusion( enemy )
				then
					return BOT_ACTION_DESIRE_MODERATE, enemy
				end
			end
		end

		if bCore or not J.IsThereNonSelfCoreNearby( 1200 ) then
			local laneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
			for _, creep in pairs( laneCreeps or {} ) do
				if J.IsValid( creep )
				and J.CanBeAttacked( creep )
				and not creep:HasModifier( 'modifier_fountain_glyph' )
				and (J.IsKeyWordUnit( 'ranged', creep ) or J.IsKeyWordUnit( 'siege', creep ) or J.IsKeyWordUnit( 'flagbearer', creep ))
				then
					return BOT_ACTION_DESIRE_MODERATE, creep
				end
			end
		end
	end

	-- Neutral camp & lane wave clear when farming/pushing/defending (0 mana with Shard, cheap without; trust Desire layer for pos 1-5)
	if (hasShard or (J.IsFarming( bot ) and J.GetMP( bot ) >= 0.40))
	and (J.IsFarming( bot ) or J.IsPushing( bot ) or J.IsDefending( bot ))
	then
		local neutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		local bestCreep = nil
		local bestHp = 0
		for _, c in pairs( neutralCreeps or {} ) do
			if J.IsValid( c ) and J.CanBeAttacked( c ) and not J.IsRoshan( c ) and not c:IsAncientCreep() and c:GetHealth() > bestHp then
				bestHp = c:GetHealth()
				bestCreep = c
			end
		end
		if bestCreep ~= nil and bestHp >= 250 then
			return BOT_ACTION_DESIRE_HIGH, bestCreep
		end

		local creeps = bot:GetNearbyCreeps( nCastRange, true )
		for _, c in pairs( creeps or {} ) do
			if J.IsValid( c ) and J.CanBeAttacked( c ) and not c:IsAncientCreep() and c:GetHealth() > bestHp then
				bestHp = c:GetHealth()
				bestCreep = c
			end
		end
		if bestCreep ~= nil and bestHp >= 250 then
			return BOT_ACTION_DESIRE_HIGH, bestCreep
		end
	end

	return BOT_ACTION_DESIRE_NONE

end




function X.ConsiderR()
	if not J.CanCastAbility(abilityR) then return 0 end

	local nCastRange = J.GetProperCastRange(false, bot, abilityR:GetCastRange())
	if nCastRange > 1500 then nCastRange = 1500 end
	local nCastPoint = abilityR:GetCastPoint()
	local manaCost = abilityR:GetManaCost()
	local nWidth = abilityR:GetSpecialValueInt( "path_width" )
	local nRadius = (nWidth > 0) and math.floor(nWidth / 2) or 250
	local nDamage = abilityR:GetSpecialValueInt( 'damage' )

	local botTarget = J.GetProperTarget( bot )
	local nEnemyHeroes = bot:GetNearbyHeroes( nCastRange, true, BOT_MODE_NONE )

	for _, enemy in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemy)
		and J.GetHP(bot) > 0.5
		and not J.IsSuspiciousIllusion(enemy)
		then
			if enemy:HasModifier('modifier_faceless_void_chronosphere_freeze')
			or enemy:HasModifier('modifier_enigma_black_hole_pull')
			then
				return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation()
			end
		end
	end


	if J.IsRetreating( bot )
	and not J.IsRealInvisible(bot)
	then
		if #nEnemyHeroes > 0 and bot:WasRecentlyDamagedByAnyHero( 2.0 )
		then
			local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange - 100, nRadius * 1.6, nCastPoint, 0 )
			local nInRangeEnemy = J.GetEnemiesNearLoc(locationAoE.targetloc, nRadius)
			if #nInRangeEnemy >= 2
			then
				return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
			end
		end
	end


	if ( J.IsPushing( bot ) or J.IsDefending( bot ) )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0 )
		if locationAoE.count >= 2
		then
			local hTrueHeroList = J.GetEnemyList( bot, 1200 )
			if #hTrueHeroList >= 2
			then
				return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
			end
		end
	end


	if J.IsInTeamFight( bot, 1300 )
	then
		local locationAoE = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0 )
		if locationAoE.count >= 2
		then
			local hTrueHeroList = J.GetEnemyList( bot, 1300 )
			if #hTrueHeroList >= 2
			then
				return BOT_ACTION_DESIRE_LOW, locationAoE.targetloc
			end
		end
	end


	if J.IsGoingOnSomeone( bot )
	then
		if J.IsValidHero( botTarget )
			and botTarget:GetHealth() > 550
			and (J.CanCastOnNonMagicImmune( botTarget ) or bot:HasScepter())
			and J.IsInRange( botTarget, bot, nCastRange - 200 )
			and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			local targetAllies = botTarget:GetNearbyHeroes( 2 * nRadius, false, BOT_MODE_NONE )
			local targetDisabledOrSlowed = J.IsDisabled( botTarget )
				or botTarget:HasModifier('modifier_jakiro_dual_breath_slow')
				or botTarget:HasModifier('modifier_jakiro_liquid_ice')
			if #targetAllies >= 2 or targetDisabledOrSlowed or J.IsInRange( botTarget, bot, math.max(700, bot:GetAttackRange() + 100) )
			then
				return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, nCastPoint)
			end
		end
	end


	return BOT_ACTION_DESIRE_NONE

end

return X
