local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {--pos1
						['t25'] = {0, 10},
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
						-- {1,3,3,2,3,2,3,2,2,1,1,1,6,6,6},--pos1
						{1,3,1,3,1,6,1,3,3,2,6,2,2,2,6},--core (pos1/2/3)
						{1,2,1,3,1,6,1,2,2,2,6,3,3,3,6},--support (pos4/5: Lucent Beam & Lunar Orbit caster)
}

local nAbilityBuildList = (sRole == "pos_4" or sRole == "pos_5") and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_slippers",
	"item_circlet",
	"item_magic_wand",

	"item_wraith_band",
	"item_power_treads",
	"item_mask_of_madness",
	"item_manta",--
	"item_black_king_bar",--
	"item_dragon_lance",
	"item_butterfly",--
	"item_satanic",--
	"item_aghanims_shard",
	"item_hurricane_pike",--
	"item_moon_shard",
	"item_travel_boots",
	"item_travel_boots_2",--
	"item_ultimate_scepter_2",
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
	"item_aether_lens",--
	"item_ancient_janggo",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_aghanims_shard",
	"item_boots_of_bearing",--
	"item_lotus_orb",--
	"item_sheepstick",--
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
	"item_mekansm",
	"item_glimmer_cape",--
	"item_force_staff",--
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_aether_lens",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_manta", "item_quelling_blade",
	"item_black_king_bar", "item_wraith_band",
	"item_hurricane_pike", "item_magic_wand",
	"item_satanic", "item_mask_of_madness",
	"item_travel_boots", "item_power_treads",
	"item_force_staff", "item_blood_grenade",
	"item_aether_lens", "item_blood_grenade",
	"item_aether_lens", "item_magic_wand",
	"item_lotus_orb", "item_blood_grenade",
	"item_lotus_orb", "item_magic_wand",
	"item_sheepstick", "item_blood_grenade",
	"item_sheepstick", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_ranged_carry' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	Minion.MinionThink(hMinionUnit)
end

local LucentBeam 	= bot:GetAbilityByName('luna_lucent_beam')
local LunarOrbit    = bot:GetAbilityByName("luna_lunar_orbit")
-- local LunarBlessing = bot:GetAbilityByName('luna_lunar_blessing')
local Eclipse 		= bot:GetAbilityByName('luna_eclipse')
local talent4 		= sTalentList[4] ~= nil and bot:GetAbilityByName(sTalentList[4]) or nil

local LucentBeamDesire, LucentBeamTarget
local LunarOrbitDesire
local EclipseDesire

local lucentBeamBonusDamage = 0

local botTarget

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	LucentBeam = bot:GetAbilityByName('luna_lucent_beam')
	LunarOrbit = bot:GetAbilityByName("luna_lunar_orbit")
	Eclipse = bot:GetAbilityByName('luna_eclipse')
	talent4 = sTalentList[4] ~= nil and bot:GetAbilityByName(sTalentList[4]) or nil

	botTarget = J.GetProperTarget(bot)
	J.ConsiderTarget()

	lucentBeamBonusDamage = 0
	if talent4 ~= nil and not talent4:IsNull() and talent4:IsTrained() then
		lucentBeamBonusDamage = talent4:GetSpecialValueInt('value')
	end

	LunarOrbitDesire = X.ConsiderLunarOrbit()
	if LunarOrbitDesire > 0
	then
		bot:Action_UseAbility(LunarOrbit)
		return
	end

	local bUrgentCombat = J.IsGoingOnSomeone(bot) or J.IsInTeamFight(bot, 1200) or J.IsRetreating(bot) or bot:WasRecentlyDamagedByAnyHero(2.5)

	EclipseDesire = X.ConsiderEclipse()
	if EclipseDesire > 0
	then
		if J.HasPowerTreads(bot) and not bUrgentCombat
		then
			J.SetQueuePtToINT(bot, false)

			if bot:HasScepter()
			then
				bot:ActionQueue_UseAbilityOnEntity(Eclipse, bot)
			else
				bot:ActionQueue_UseAbility(Eclipse)
			end
		else
			if bot:HasScepter()
			then
				bot:Action_UseAbilityOnEntity(Eclipse, bot)
			else
				bot:Action_UseAbility(Eclipse)
			end
		end

		return
	end

	LucentBeamDesire, LucentBeamTarget = X.ConsiderLucentBeam()
	if LucentBeamDesire > 0
	then
		if J.HasPowerTreads(bot) and not bUrgentCombat
		then
			J.SetQueuePtToINT(bot, false)
			bot:ActionQueue_UseAbilityOnEntity(LucentBeam, LucentBeamTarget)
		else
			bot:Action_UseAbilityOnEntity(LucentBeam, LucentBeamTarget)
		end

		return
	end
end

function X.ConsiderLucentBeam()
	if LucentBeam == nil or LucentBeam:IsNull() or not J.CanCastAbility(LucentBeam)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, LucentBeam:GetCastRange())
	local nAbilityLevel = LucentBeam:GetLevel()
	local nDamage = LucentBeam:GetSpecialValueInt('beam_damage') + lucentBeamBonusDamage

	local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange + 300, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and J.CanCastOnTargetAdvanced(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			if enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero)
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end

			if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end

		end
	end

	if J.IsInTeamFight(bot, 1200) or J.IsDefending(bot) or J.IsPushing(bot) or J.IsGoingOnSomeone(bot)
	then
		local npcWeakestEnemy = nil
		local npcWeakestEnemyHealth = 10000

		for _, enemyHero in pairs(nEnemyHeroes)
		do
			if J.IsValidHero(enemyHero)
			and J.CanCastOnNonMagicImmune(enemyHero)
			and J.CanCastOnTargetAdvanced(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			then
				local npcEnemyHealth = enemyHero:GetHealth()
				if npcEnemyHealth < npcWeakestEnemyHealth
				then
					npcWeakestEnemyHealth = npcEnemyHealth
					npcWeakestEnemy = enemyHero
				end
			end
		end

		if npcWeakestEnemy ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, npcWeakestEnemy
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.CanCastOnTargetAdvanced(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange + 75)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
			local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

			if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and (#nInRangeAlly + 1 >= #nInRangeEnemy or J.GetHP(botTarget) < 0.75 or bot:WasRecentlyDamagedByAnyHero(2.5) or J.IsDefending(bot))
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget
			end
		end
	end

	-- Self-defense counter-nuke when jumped instead of dying with spells uncast
	if bot:WasRecentlyDamagedByAnyHero(2.0) and #nEnemyHeroes >= 1 then
		for _, enemyHero in pairs(nEnemyHeroes) do
			if J.IsValidHero(enemyHero) and J.IsInRange(bot, enemyHero, nCastRange)
			and J.CanCastOnNonMagicImmune(enemyHero) and J.CanCastOnTargetAdvanced(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero)
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time') then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end
		end
	end

	if J.IsRetreating(bot)
	and bot:GetActiveModeDesire() > 0.5
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
			and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
			and not J.IsRealInvisible(bot)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

	if J.IsLaning(bot)
	then
		-- Pos 4/5 supports yield lane creep last hits when an allied core is nearby
		if not (not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200))
		then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange + 200, true)
			for _, creep in pairs(nEnemyLaneCreeps)
			do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
				and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
				and not J.IsInRange(bot, creep, bot:GetAttackRange() + 80)
				then
					return BOT_ACTION_DESIRE_HIGH, creep
				end
			end

			if nAbilityLevel >= 2
			or J.GetMP(bot) > 0.9
			then
				for _, creep in pairs(nEnemyLaneCreeps)
				do
					if J.IsValid(creep)
					and J.CanBeAttacked(creep)
					and J.IsKeyWordUnit('melee', creep)
					and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
					and not J.IsInRange(bot, creep, bot:GetAttackRange() + 80)
					then
						return BOT_ACTION_DESIRE_HIGH, creep
					end
				end
			end
		end

		-- Core & Support Lucent Beam lane harass on enemy heroes (after ranged/siege secure;
		-- save Core Lv1 Beam mana for ranged CS & kills instead of emptying mana at minute 1!)
		local nHarassMP = J.IsCore(bot) and (nAbilityLevel >= 2 and 0.40 or 0.78) or 0.35
		local nEnemyTowers = bot:GetNearbyTowers(780, true)
		if J.GetMP(bot) > nHarassMP and #nEnemyTowers == 0
		then
			for _, enemyHero in pairs(nEnemyHeroes)
			do
				if J.IsValidHero(enemyHero)
				and J.IsInRange(bot, enemyHero, nCastRange)
				and J.CanCastOnNonMagicImmune(enemyHero)
				and J.CanCastOnTargetAdvanced(enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				then
					return BOT_ACTION_DESIRE_MODERATE, enemyHero
				end
			end
		end
	end

	if J.IsFarming(bot)
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange + 100)
		local targetCreep = J.GetMostHpUnit(nNeutralCreeps)

		if J.IsValid(targetCreep)
		and (#nNeutralCreeps >= 2 or GetUnitToUnitDistance(targetCreep, bot) <= 450)
		and not J.IsRoshan(targetCreep)
		and not J.CanKillTarget(targetCreep, bot:GetAttackDamage() * 1.4, DAMAGE_TYPE_PHYSICAL)
		and (bot:GetMana() - LucentBeam:GetManaCost()) >= ((Eclipse ~= nil and not Eclipse:IsNull() and Eclipse:IsTrained() and Eclipse:GetManaCost() or 0) + 40)
		then
			return BOT_ACTION_DESIRE_HIGH, targetCreep
		end
	end

	if J.IsDoingRoshan(bot)
    then
		-- Remove Spell Block
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
		and J.IsAttacking(bot)
        and not J.IsDisabled(botTarget)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

	local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and J.IsCore(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(2)
        and allyHero:GetActiveModeDesire() >= 0.5
        and not allyHero:IsIllusion()
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and not J.IsChasingTarget(nAllyInRangeEnemy[1], bot)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]
            end
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end
function X.ConsiderLunarOrbit()
	if (LunarOrbit == nil or LunarOrbit:IsNull() or not LunarOrbit:IsTrained())
	or not J.CanCastAbility(LunarOrbit)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = LunarOrbit:GetSpecialValueInt('rotating_glaives_movement_radius')
	local nEnemyHeroes = J.GetNearbyHeroes(bot,700, true, BOT_MODE_NONE)

	if J.GetHP(bot) < 0.65
	and bot:WasRecentlyDamagedByAnyHero(1.5)
	and nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- Activate Lunar Orbit damage-reduction shield proactively in teamfights (Luna is ranged!)
	if J.IsInTeamFight(bot, 1000)
	and J.GetMP(bot) > 0.25
	and nEnemyHeroes ~= nil and #nEnemyHeroes >= 2
	and (bot:WasRecentlyDamagedByAnyHero(2.0) or J.IsGoingOnSomeone(bot))
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		and bot:WasRecentlyDamagedByAnyHero(1)
		and not J.IsDisabled(botTarget)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
			and J.IsInRange(bot, enemyHero, 700)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(1.5))
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

	if J.IsFarming(bot)
	then
		local nCreeps = bot:GetNearbyCreeps(nRadius, true)

		if nCreeps ~= nil
		and (#nCreeps >= 3 or (#nCreeps >= 2 and nCreeps[1]:IsAncientCreep()))
		and J.CanBeAttacked(nCreeps[1])
		and J.IsAttacking(bot)
		and (bot:GetMana() - LunarOrbit:GetManaCost()) >= ((Eclipse ~= nil and not Eclipse:IsNull() and Eclipse:IsTrained() and Eclipse:GetManaCost() or 0) + 30)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderEclipse()
	if Eclipse == nil or Eclipse:IsNull() or not J.CanCastAbility(Eclipse)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = Eclipse:GetSpecialValueInt('radius')
	if nRadius == nil or nRadius <= 0 then nRadius = 675 end
	local nBeamDamage = (LucentBeam ~= nil and not LucentBeam:IsNull() and LucentBeam:GetSpecialValueInt('beam_damage') or 0) + lucentBeamBonusDamage
	local nTotalBeams = Eclipse:GetSpecialValueInt('beams')
	local nMaxHits = Eclipse:GetSpecialValueInt('hit_count')

	-- Hard gate: Eclipse beams scatter onto creeps; only cast when enemy creeps in radius < enemy heroes in radius
	local nEclipseHeroCount = 0
	local nEclipseHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius + 75) or {}
	for _, e in pairs(nEclipseHeroes) do
		if J.IsValidHero(e) and J.CanCastOnNonMagicImmune(e) and not J.IsSuspiciousIllusion(e) then
			nEclipseHeroCount = nEclipseHeroCount + 1
		end
	end
	local nSeenCreeps = {}
	local nEclipseCreepCount = 0
	for _, c in pairs(bot:GetNearbyCreeps(nRadius, true) or {}) do
		if J.IsValid(c) and not nSeenCreeps[c] and not c:IsMagicImmune() and not c:IsInvulnerable() then
			nSeenCreeps[c] = true
			nEclipseCreepCount = nEclipseCreepCount + 1
		end
	end
	for _, c in pairs(bot:GetNearbyNeutralCreeps(nRadius) or {}) do
		if J.IsValid(c) and not nSeenCreeps[c] and not c:IsMagicImmune() and not c:IsInvulnerable() then
			nSeenCreeps[c] = true
			nEclipseCreepCount = nEclipseCreepCount + 1
		end
	end
	if nEclipseHeroCount == 0 or nEclipseCreepCount >= nEclipseHeroCount then
		return BOT_ACTION_DESIRE_NONE
	end
	if not bot:IsMagicImmune() then
		local bmReflecting, nonReflectValid = 0, 0
		for _, e in pairs(nEclipseHeroes) do
			if J.IsValidHero(e) and J.CanCastOnNonMagicImmune(e) and not J.IsSuspiciousIllusion(e) then
				if e:HasModifier('modifier_item_blade_mail_reflect') then
					bmReflecting = bmReflecting + 1
				else
					nonReflectValid = nonReflectValid + 1
				end
			end
		end
		if bmReflecting >= 1 and (nonReflectValid < 2 or J.GetHP(bot) < 0.65) then
			return BOT_ACTION_DESIRE_NONE
		end
	end

	if J.IsInTeamFight(bot, 1200) or J.IsDefending(bot) or J.IsGoingOnSomeone(bot)
	or J.IsPushing(bot) or bot:WasRecentlyDamagedByAnyHero(2.5)
	then
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius + 75)
		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
		then
			local validTargets, woundedOrCore = 0, false
			for _, enemyHero in pairs(nInRangeEnemy)
			do
				if J.IsValidHero(enemyHero)
				and J.CanCastOnNonMagicImmune(enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
				and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
				and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
				and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
				and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
				then
					validTargets = validTargets + 1
					if J.GetHP(enemyHero) < 0.85 or J.IsCore(enemyHero) then
						woundedOrCore = true
					end
				end
			end

			if validTargets >= 2 and (woundedOrCore or validTargets >= 3)
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		elseif nInRangeEnemy ~= nil and #nInRangeEnemy == 1 then
			local soloInRad = nInRangeEnemy[1]
			local widerEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 1350) or {}
			if #widerEnemies >= 2 and J.IsValidHero(soloInRad) and J.CanCastOnNonMagicImmune(soloInRad)
			and not J.IsSuspiciousIllusion(soloInRad) and soloInRad:GetHealth() > 350
			and not soloInRad:HasModifier('modifier_abaddon_borrowed_time')
			and not soloInRad:HasModifier('modifier_dazzle_shallow_grave') then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nRadius)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		and not (botTarget:GetHealth() <= bot:GetAttackDamage() * 3)
		then
			local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
			local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

			if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and #nInRangeAlly + 1 >= #nInRangeEnemy
			and not (#nInRangeAlly >= #nInRangeEnemy + 3)
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	-- Counter-Eclipse when ambushed in range so Luna never dies with ult off CD
	if J.GetHP(bot) < 0.62 and bot:WasRecentlyDamagedByAnyHero(2.0) then
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius + 40)
		local validCnt = 0
		local maxValidHp = 0
		for _, e in pairs(nInRangeEnemy or {}) do
			if J.IsValidHero(e) and J.CanCastOnNonMagicImmune(e) and not J.IsSuspiciousIllusion(e) then
				validCnt = validCnt + 1
				if (e:GetHealth() or 0) > maxValidHp then maxValidHp = e:GetHealth() or 0 end
			end
		end
		if validCnt >= 2 or (validCnt == 1 and maxValidHp >= 280) then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

return X