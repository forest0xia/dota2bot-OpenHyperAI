local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {--pos4,5
                        ['t25'] = {0, 10},
                        ['t20'] = {10, 0},
                        ['t15'] = {10, 0},
                        ['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_essence_distiller",
    "item_consecrated_wraps",--
    "item_aghanims_shard",
    "item_blink",
    "item_cyclone",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_boots_of_bearing",--
    "item_octarine_core",--
    "item_arcane_blink",--
    "item_wind_waker",--
    "item_aeon_disk",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_magic_wand",
    "item_arcane_boots",
    "item_consecrated_wraps",--
    "item_aghanims_shard",
    "item_force_staff",--
    "item_blink",
    "item_cyclone",
    "item_guardian_greaves",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_aeon_disk",--
    "item_arcane_blink",--
    "item_wind_waker",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
    "item_double_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_magic_wand",
    "item_power_treads",
    "item_dagon",
    "item_dagon_2",
    "item_dagon_3",
    "item_dagon_4",
    "item_dagon_5",--
    "item_blink",
    "item_aghanims_shard",
    "item_kaya_and_sange",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_ethereal_blade",--
    "item_arcane_blink",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_bottle",
    "item_magic_wand",
    "item_arcane_boots",
    "item_dagon",
    "item_dagon_2",
    "item_dagon_3",
    "item_dagon_4",
    "item_dagon_5",--
    "item_blink",
    "item_aghanims_shard",
    "item_kaya_and_sange",--
    "item_cyclone",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_arcane_blink",--
    "item_wind_waker",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
    "item_double_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_magic_wand",
    "item_arcane_boots",
    "item_dagon",
    "item_dagon_2",
    "item_dagon_3",
    "item_dagon_4",
    "item_dagon_5",--
    "item_aghanims_shard",
    "item_blink",
    "item_cyclone",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_shivas_guard",--
    "item_octarine_core",--
    "item_arcane_blink",--
    "item_wind_waker",--
    "item_travel_boots",
    "item_travel_boots_2",--
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_dagon_5", "item_quelling_blade",
    "item_blink", "item_magic_wand",
    "item_blink", "item_bottle",
    "item_octarine_core", "item_essence_distiller",
    "item_travel_boots", "item_power_treads",
    "item_travel_boots_2", "item_power_treads",
    "item_travel_boots", "item_arcane_boots",
    "item_travel_boots_2", "item_arcane_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Impale            = bot:GetAbilityByName('nyx_assassin_impale')
local Mindflare         = bot:GetAbilityByName('nyx_assassin_jolt')
local SpikedCarapace    = bot:GetAbilityByName('nyx_assassin_spiked_carapace')
local Burrow            = bot:GetAbilityByName('nyx_assassin_burrow')
local UnBurrow          = bot:GetAbilityByName('nyx_assassin_unburrow')
local Vendetta          = bot:GetAbilityByName('nyx_assassin_vendetta')

local ImpaleDesire, ImpaleLocation
local MindflareDesire, MindflareTarget
local SpikedCarapaceDesire
local BurrowDesire
local UnBurrowDesire
local VendettaDesire

if bot.canVendettaKill == nil then bot.canVendettaKill = false end
if bot.vendettaTarget == nil then bot.vendettaTarget = nil end

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	Impale = bot:GetAbilityByName('nyx_assassin_impale')
	Mindflare = bot:GetAbilityByName('nyx_assassin_jolt')
	SpikedCarapace = bot:GetAbilityByName('nyx_assassin_spiked_carapace')
	Burrow = bot:GetAbilityByName('nyx_assassin_burrow')
	UnBurrow = bot:GetAbilityByName('nyx_assassin_unburrow')
	Vendetta = bot:GetAbilityByName('nyx_assassin_vendetta')

    VendettaDesire = X.ConsiderVendetta()
    if VendettaDesire > 0
    then
        bot:Action_UseAbility(Vendetta)
        return
    end

    SpikedCarapaceDesire = X.ConsiderSpikedCarapace()
    if SpikedCarapaceDesire > 0
    then
        bot:Action_UseAbility(SpikedCarapace)
        return
    end

    ImpaleDesire, ImpaleLocation = X.ConsiderImpale()
    if ImpaleDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Impale, ImpaleLocation)
        return
    end

    MindflareDesire, MindflareTarget = X.ConsiderMindflare()
    if MindflareDesire > 0
    then
        bot:Action_UseAbilityOnEntity(Mindflare, MindflareTarget)
        return
    end

    BurrowDesire = X.ConsiderBurrow()
    if BurrowDesire > 0
    then
        bot:Action_UseAbility(Burrow)
        return
    end

    UnBurrowDesire = X.ConsiderUnBurrow()
    if UnBurrowDesire > 0
    then
        bot:Action_UseAbility(UnBurrow)
        return
    end
end

function X.ConsiderImpale()
    if not J.CanCastAbility(Impale)
    or bot:HasModifier('modifier_nyx_assassin_vendetta')
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = bot:HasModifier('modifier_nyx_assassin_burrow') and Impale:GetCastRange() or J.GetProperCastRange(false, bot, Impale:GetCastRange())
    local nCastPoint = Impale:GetCastPoint()
    local nStunDuration = Impale:GetSpecialValueFloat('duration')
    local nSpeed = Impale:GetSpecialValueInt('speed')
    if nSpeed <= 0 then nSpeed = 1600 end
    local nDamage = Impale:GetSpecialValueInt('impale_damage')
    local botTarget = J.GetProperTarget(bot)

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            if enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end

            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nDelay)
            end
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

        if J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(2.1)
        and not allyHero:IsIllusion()
        and J.GetMP(bot) > 0.31
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.IsInRange(allyHero, nAllyInRangeEnemy[1], 400)
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and J.IsRunning(allyHero)
            and nAllyInRangeEnemy[1]:IsFacingLocation(allyHero:GetLocation(), 30)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nDelay = (GetUnitToUnitDistance(bot, nAllyInRangeEnemy[1]) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetExtrapolatedLocation(nDelay)
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
        local strongestTarget = J.GetStrongestUnit(nCastRange, bot, true, false, nStunDuration)
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)

		if J.IsValidTarget(strongestTarget)
        and J.CanCastOnNonMagicImmune(strongestTarget)
        and J.IsInRange(bot, strongestTarget, nCastRange)
        and not J.IsSuspiciousIllusion(strongestTarget)
        and not J.IsDisabled(strongestTarget)
        and not J.IsTaunted(strongestTarget)
        and not strongestTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not strongestTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not strongestTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not strongestTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not strongestTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not strongestTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(strongestTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                local nDelay = (GetUnitToUnitDistance(bot, strongestTarget) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, strongestTarget:GetExtrapolatedLocation(nDelay)
            end
		end
	end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (J.GetHP(bot) < 0.82 and bot:WasRecentlyDamagedByAnyHero(1.5)))
            then
                local nDelay = (GetUnitToUnitDistance(bot, nInRangeEnemy[1]) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetExtrapolatedLocation(nDelay)
            end
        end
    end

    local bCore = J.IsCore(bot)
    local bFarmingMode = J.IsFarming(bot)

    if J.IsLaning(bot)
	then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane then
            local canKill = 0
            local creepList = {}
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)

            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
                then
                    if (bCore and J.GetMP(bot) > 0.30) or (not bCore and J.GetMP(bot) > 0.45)
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                    end
                end

                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and creep:GetHealth() <= nDamage
                then
                    canKill = canKill + 1
                    table.insert(creepList, creep)
                end
            end

            if canKill >= 2
            and J.GetMP(bot) > (bCore and 0.25 or 0.40)
            and (bCore or (nInRangeEnemy ~= nil and #nInRangeEnemy >= 1))
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
            end
        end
	end

    if (bFarmingMode or J.IsPushing(bot) or J.IsDefending(bot))
    and J.GetMP(bot) > ((bCore or bFarmingMode) and 0.30 or 0.45)
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nNeutralCreeps)
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        and not J.IsDisabled(botTarget)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderMindflare()
    if not J.CanCastAbility(Mindflare)
    or bot:HasModifier('modifier_nyx_assassin_vendetta')
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = bot:HasModifier('modifier_nyx_assassin_burrow') and Mindflare:GetCastRange() or J.GetProperCastRange(false, bot, Mindflare:GetCastRange())
	local nDmgPct = Mindflare:GetSpecialValueInt('max_mana_as_damage_pct')

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and J.CanKillTarget(enemyHero, enemyHero:GetMaxMana() * (nDmgPct / 100), DAMAGE_TYPE_MAGICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
        local bestTarget = nil
        local maxMana = 0
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local enemyMaxMana = enemyHero:GetMaxMana()
                if enemyMaxMana > maxMana
                then
                    maxMana = enemyMaxMana
                    bestTarget = enemyHero
                end
            end
        end

        if bestTarget ~= nil
        then
            local nInRangeAlly = J.GetNearbyHeroes(bot, 800, false, BOT_MODE_NONE)
            local nTargetInRangeAlly = J.GetNearbyHeroes(bestTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, bestTarget
            end
        end
	end

    local bCore = J.IsCore(bot)
    local bFarmingMode = J.IsFarming(bot)

    if J.IsLaning(bot)
    then
        if nEnemyHeroes ~= nil and J.GetMP(bot) > (bCore and 0.40 or 0.55)
        then
            local bestHero = nil
            local maxMana = 0
            for _, enemyHero in pairs(nEnemyHeroes)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and enemyHero:GetMaxMana() > maxMana
                then
                    maxMana = enemyHero:GetMaxMana()
                    bestHero = enemyHero
                end
            end
            if bestHero ~= nil and maxMana >= 300
            then
                return BOT_ACTION_DESIRE_MODERATE, bestHero
            end
        end

        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane and ((bCore and J.GetMP(bot) > 0.35) or (not bCore and J.GetMP(bot) > 0.50))
        then
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            for _, creep in pairs(nEnemyLaneCreeps or {})
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and creep:GetMaxMana() > 0
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
                and J.CanKillTarget(creep, creep:GetMaxMana() * (nDmgPct / 100), DAMAGE_TYPE_MAGICAL)
                then
                    return BOT_ACTION_DESIRE_HIGH, creep
                end
            end
        end
    end

    if (bFarmingMode or J.IsPushing(bot))
    and J.GetMP(bot) > ((bCore or bFarmingMode) and 0.32 or 0.48)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        local bestNeutral = nil
        local bestScore = 0
        for _, creep in pairs(nNeutralCreeps or {})
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not J.IsRoshan(creep)
            and creep:GetMaxMana() > 0
            then
                local score = creep:GetMaxMana()
                if score > bestScore
                then
                    bestScore = score
                    bestNeutral = creep
                end
            end
        end
        if bestNeutral ~= nil
        then
            return BOT_ACTION_DESIRE_MODERATE, bestNeutral
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        for _, creep in pairs(nEnemyLaneCreeps or {})
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            and creep:GetMaxMana() > 0
            and J.IsKeyWordUnit('ranged', creep)
            then
                return BOT_ACTION_DESIRE_MODERATE, creep
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderSpikedCarapace()
    if not J.CanCastAbility(SpikedCarapace)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if bot:HasModifier('modifier_nyx_assassin_burrow')
    then
        local nRadius = Burrow and (Burrow ~= nil and not Burrow:IsNull() and Burrow:GetSpecialValueInt('carapace_radius') or 0) or 350
        if nRadius <= 0 then nRadius = 350 end
        local nEnemyHeroes = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsUnitTargetProjectileIncoming(bot, 400)
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	if not bot:HasModifier('modifier_sniper_assassinate')
	and not bot:IsMagicImmune()
	then
		if J.IsWillBeCastUnitTargetSpell(bot, 1400)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBurrow()
    if bot:HasModifier('modifier_nyx_assassin_burrow') or not J.CanCastAbility(Burrow)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nCarapaceRadius = Burrow:GetSpecialValueInt('carapace_radius')

    if J.IsInTeamFight(bot, 1200)
    then
        local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), nCarapaceRadius)

        if realEnemyCount ~= nil and #realEnemyCount >= 2
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderUnBurrow()
    if not bot:HasModifier('modifier_nyx_assassin_burrow') or not J.CanCastAbility(UnBurrow)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, 1150, true, BOT_MODE_NONE)
    if #nEnemyHeroes < 1
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if J.IsRetreating(bot)
    and J.GetHP(bot) < 0.25
    and #nEnemyHeroes >= 1
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderVendetta()
    if not J.CanCastAbility(Vendetta)
    or bot:HasModifier('modifier_nyx_assassin_burrow')
    or J.IsRealInvisible(bot)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nDamage = Vendetta:GetSpecialValueInt('bonus_damage')
    local botTarget = J.GetProperTarget(bot)

    local nEnemyHeroes = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PURE)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
            local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                bot.canVendettaKill = true
                bot.vendettaTarget = enemyHero
                return BOT_ACTION_DESIRE_HIGH
            else
                bot.canVendettaKill = false
                bot.vendettaTarget = nil
            end
        end
    end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1600, false, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 2200)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not J.IsTaunted(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1600, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

return X