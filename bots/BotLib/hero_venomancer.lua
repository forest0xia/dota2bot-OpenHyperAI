local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {--pos4,5
                        ['t25'] = {0, 10},
                        ['t20'] = {0, 10},
                        ['t15'] = {10, 0},
                        ['t10'] = {10, 0},
}

local tAllAbilityBuildList = ( sRole == 'pos_1' or sRole == 'pos_2' or sRole == 'pos_3' ) and {
						{1,2,3,3,3,6,3,2,2,2,6,1,1,1,6},--pos1,2,3 Core: max Plague Ward first for lane/jungle flash-farm!
} or {
						{1,2,2,3,2,6,2,3,3,3,6,1,1,1,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sUtility = {"item_pipe", "item_lotus_orb", "item_heavens_halberd", "item_glimmer_cape"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_urn_of_shadows", -- Alternative: item_essence_distiller (if not going spirit_vessel)
    "item_arcane_boots",
    "item_pavise",
    "item_guardian_greaves",--
    "item_solar_crest",--
    "item_spirit_vessel",--
    "item_force_staff",--
    "item_aghanims_shard",
    nUtility,--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_wind_waker",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_urn_of_shadows", -- Alternative: item_essence_distiller (if not going spirit_vessel)
    "item_tranquil_boots",
    "item_pavise",
    'item_pipe',--
    "item_solar_crest",--
    "item_spirit_vessel",--
    "item_force_staff",--
    "item_boots_of_bearing",--
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_wind_waker",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_circlet",

	"item_magic_wand",
	"item_boots",
	"item_ring_of_basilius",
	"item_arcane_boots",
	"item_guardian_greaves",--
	"item_shivas_guard",--
	"item_kaya_and_sange",--
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_octarine_core",--
	"item_refresher",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_1'] = {
	"item_crystal_maiden_outfit",
	"item_dragon_lance",
	"item_witch_blade",
	"item_hurricane_pike",--
	"item_black_king_bar",--
	"item_aghanims_shard",
    "item_ultimate_scepter",
	"item_sange_and_yasha",--
	"item_devastator",--
	"item_sheepstick",--
	"item_moon_shard",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_mid_outfit",
	"item_dragon_lance",
	"item_witch_blade",
	"item_hurricane_pike",--
	"item_black_king_bar",--
	"item_aghanims_shard",
    "item_ultimate_scepter",
	"item_kaya_and_sange",--
	"item_devastator",--
	"item_sheepstick",--
	"item_moon_shard",
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_travel_boots_2",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_force_staff",
	"item_magic_wand",

	"item_travel_boots",
	"item_power_treads",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local VenomousGale      = bot:GetAbilityByName('venomancer_venomous_gale')
local Snakebite         = bot:GetAbilityByName('venomancer_snakebite')
local PlagueWard        = bot:GetAbilityByName('venomancer_plague_ward')
-- local LatentToxicity    = bot:GetAbilityByName('venomancer_latent_poison')
-- local PoisonNova        = bot:GetAbilityByName('venomancer_poison_nova')
local NoxiousPlague     = bot:GetAbilityByName('venomancer_noxious_plague')

local VenomousGaleDesire, VenomousGaleLocation
local SnakebiteDesire, SnakebiteTarget
local PlagueWardDesire, PlagueWardLocation
-- local LatentToxicityDesire, LatentToxicityTarget
local NoxiousPlagueDesire, NoxiousPlagueTarget

local botTarget

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	VenomousGale = bot:GetAbilityByName('venomancer_venomous_gale')
	Snakebite = bot:GetAbilityByName('venomancer_snakebite')
	PlagueWard = bot:GetAbilityByName('venomancer_plague_ward')
	NoxiousPlague = bot:GetAbilityByName('venomancer_noxious_plague')

    botTarget = J.GetProperTarget(bot)

    NoxiousPlagueDesire, NoxiousPlagueTarget = X.ConsiderNoxiousPlague()
    if NoxiousPlagueDesire > 0
    then
        bot:Action_UseAbilityOnEntity(NoxiousPlague, NoxiousPlagueTarget)
        return
    end

    SnakebiteDesire, SnakebiteTarget = X.ConsiderSnakebite()
    if SnakebiteDesire > 0
    then
        bot:Action_UseAbilityOnEntity(Snakebite, SnakebiteTarget)
        return
    end

    VenomousGaleDesire, VenomousGaleLocation = X.ConsiderVenomousGale()
    if VenomousGaleDesire > 0
    then
        bot:Action_UseAbilityOnLocation(VenomousGale, VenomousGaleLocation)
        return
    end

    PlagueWardDesire, PlagueWardLocation = X.ConsiderPlagueWard()
    if PlagueWardDesire > 0
    then
        bot:Action_UseAbilityOnLocation(PlagueWard, PlagueWardLocation)
        return
    end
end

function X.ConsiderVenomousGale()
    if not J.CanCastAbility(VenomousGale)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, VenomousGale:GetCastRange())
	local nRadius = VenomousGale:GetSpecialValueInt('radius')
    local nInitDamage = VenomousGale:GetSpecialValueInt('strike_damage')
    local nTickDamage = VenomousGale:GetSpecialValueInt('tick_damage')
    local nDuration = VenomousGale:GetSpecialValueInt('duration')
    local nTickInterval = VenomousGale:GetSpecialValueInt('tick_interval')
    local nTicks = (nDuration > 0 and nTickInterval > 0) and math.floor(nDuration / nTickInterval) or 5
    local nTotalDamage = nInitDamage + nTickDamage * nTicks

    local nEnemyHeroes = bot:GetNearbyHeroes(nCastRange, true, BOT_MODE_NONE) or {}
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and (J.CanKillTarget(enemyHero, nInitDamage, DAMAGE_TYPE_MAGICAL)
            or J.CanKillTarget(enemyHero, nTotalDamage, DAMAGE_TYPE_MAGICAL))
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            if J.IsInLaningPhase()
            then
                local nAlliedTowers = bot:GetNearbyTowers(1600, false) or {}
                for _, tower in pairs(nAlliedTowers)
                do
                    if J.IsValidBuilding(tower)
                    and GetUnitToUnitDistance(tower, enemyHero) <= 700
                    and tower:GetAttackTarget() == enemyHero
                    then
                        local nInRangeEnemy = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)

                        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                        then
                            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
                        end

                        return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                    end
                end
            end

            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
        end
    end

    local nAllyHeroes = bot:GetNearbyHeroes(nCastRange, false, BOT_MODE_NONE) or {}
    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(1.5)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = J.GetEnemiesNearLoc(allyHero:GetLocation(), 1200) or {}
            for _, enemyHero in pairs(nAllyInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, nCastRange)
                and J.IsChasingTarget(enemyHero, allyHero)
                and not J.IsDisabled(enemyHero)
                and not J.IsTaunted(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)

                    if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly >= 1
                    then
                        return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nTargetInRangeAlly)
                    end

                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200) or {}
            local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200) or {}

            if #nInRangeAlly >= #nInRangeEnemy
            then
                nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), nRadius)

                if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
                end

                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
            end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeEnemy = bot:GetNearbyHeroes(nCastRange, true, BOT_MODE_NONE) or {}
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200) or {}
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200) or {}

                if (#nTargetInRangeAlly > #nInRangeAlly)
                or bot:WasRecentlyDamagedByAnyHero(2)
                then
                    nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)

                    if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly >= 1
                    then
                        return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nTargetInRangeAlly)
                    end

                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end
        end
	end

    local bCore = J.IsCore(bot)
    local nMP = J.GetMP(bot)

    -- Farming (neutral camps + lane waves; trust Desire layer for pos 1-5)
    if J.IsFarming(bot) and nMP > 0.40
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 then
            local validCount = 0
            local hasBig = false
            for _, creep in pairs(nNeutralCreeps) do
                if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep) then
                    validCount = validCount + 1
                    if creep:IsAncientCreep() or creep:GetHealth() >= 550 then
                        hasBig = true
                    end
                end
            end
            if validCount >= 2 or (validCount >= 1 and hasBig) then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nNeutralCreeps)
            end
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and J.IsValid(nEnemyLaneCreeps[1])
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and (bCore or not J.IsThereNonSelfCoreNearby(1200))
	then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and nLocationAoE.count >= 3
        and nMP > 0.45
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end

        nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if nLocationAoE.count >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
	end

    if J.IsLaning(bot)
    and (bCore or not J.IsThereNonSelfCoreNearby(1200))
	then
        local canKill = 0
        local creepList = {}
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true) or {}
        local nInRangeEnemy = bot:GetNearbyHeroes(nCastRange, true, BOT_MODE_NONE) or {}

		for _, creep in pairs(nEnemyLaneCreeps)
		do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            and creep:GetHealth() <= nInitDamage
            then
                canKill = canKill + 1
                table.insert(creepList, creep)
            end
		end

        if canKill >= 2
        and nMP > 0.41
        and (bCore or (nInRangeEnemy ~= nil and #nInRangeEnemy >= 1))
        and J.CanBeAttacked(creepList[1])
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderSnakebite()
    if not J.CanCastAbility(Snakebite)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, Snakebite:GetCastRange())
    local nBaseDamage = Snakebite:GetSpecialValueInt('base_damage')
    local nTickDamage = Snakebite:GetSpecialValueInt('tick_damage')
    local nDuration = Snakebite:GetSpecialValueInt('duration')
    if nDuration <= 0 then nDuration = 6 end
    local nTotalDamage = nBaseDamage + nTickDamage * nDuration

    local nEnemyHeroes = bot:GetNearbyHeroes(nCastRange, true, BOT_MODE_NONE) or {}
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        and (J.CanKillTarget(enemyHero, nBaseDamage, DAMAGE_TYPE_MAGICAL)
            or J.WillMagicKillTarget(bot, enemyHero, nTotalDamage, nDuration))
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    if J.IsInTeamFight(bot, 1200)
    then
        local hBestTarget = nil
        local nBestScore = -1
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nScore = enemyHero:GetAttackSpeed() * (J.IsAttacking(enemyHero) and 1.25 or 1.0)
                if nScore > nBestScore
                then
                    nBestScore = nScore
                    hBestTarget = enemyHero
                end
            end
        end

        if hBestTarget ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, hBestTarget
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        local hBestTarget = nil
        local nBestScore = -1
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nScore = enemyHero:GetAttackSpeed() * (enemyHero == botTarget and 1.25 or 1.0)
                if nScore > nBestScore
                then
                    nBestScore = nScore
                    hBestTarget = enemyHero
                end
            end
        end

        if hBestTarget ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, hBestTarget
        end

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsRetreating(bot) and not J.IsRealInvisible(bot)
    then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and (J.IsChasingTarget(enemyHero, bot) or bot:WasRecentlyDamagedByHero(enemyHero, 2.0))
            and J.GetMP(bot) > 0.35
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

    local bCore = J.IsCore(bot)
    local nMP = J.GetMP(bot)
    if J.IsLaning(bot)
    and ((bCore and nMP > 0.40) or (not bCore and nMP > 0.50 and not J.IsThereNonSelfCoreNearby(1200)))
    then
        local hBestTarget = nil
        local nBestScore = -1
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and (bCore or J.IsAttacking(enemyHero))
            then
                local nScore = enemyHero:GetAttackSpeed()
                if nScore > nBestScore
                then
                    nBestScore = nScore
                    hBestTarget = enemyHero
                end
            end
        end

        if hBestTarget ~= nil
        then
            return BOT_ACTION_DESIRE_MODERATE, hBestTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderPlagueWard()
    if not J.CanCastAbility(PlagueWard)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, PlagueWard:GetCastRange())

    local nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE) or {}
    local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE) or {}

	if J.IsGoingOnSomeone(bot) then
		if J.IsValidTarget(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nEnemyTowers = bot:GetNearbyTowers(1600, true) or {}
            local bNearEnemyTower = false
            for _, tower in pairs(nEnemyTowers) do
                if J.IsValidBuilding(tower)
                and GetUnitToUnitDistance(tower, botTarget) <= 700
                then
                    bNearEnemyTower = true
                    break
                end
            end

            if not bNearEnemyTower then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
            end
		end
	end

	if J.IsRetreating(bot) and not J.IsRealInvisible(bot) then
        for _, enemyHero in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemyHero)
            and J.CanBeAttacked(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                if (J.GetHP(bot) < 0.75 and bot:WasRecentlyDamagedByAnyHero(3.0))
                or (#nAllyHeroes < #nEnemyHeroes)
                then
                    return BOT_ACTION_DESIRE_HIGH, (bot:GetLocation() + enemyHero:GetLocation()) / 2
                end
            end
        end
	end

    local bCore = J.IsCore(bot)
    local nMP = J.GetMP(bot)
    local nWardLevel = PlagueWard:GetLevel()

    -- Farming (neutral camps + lane waves; trust Desire layer for pos 1-5 — Plague Wards make Veno a top-tier flash farmer!)
    if J.IsFarming(bot) and nMP > 0.25 then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange) or {}
        for _, creep in pairs(nNeutralCreeps) do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not J.IsRoshan(creep)
            then
                -- Place ward slightly toward bot from camp center so it attacks immediately without blocking spawns
                local vCenter = J.GetCenterOfUnits(nNeutralCreeps)
                local vSpot = J.VectorTowards(vCenter, bot:GetLocation(), 180)
                return BOT_ACTION_DESIRE_HIGH, vSpot
            end
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true) or {}
        if #nEnemyLaneCreeps >= 1
        and J.IsValid(nEnemyLaneCreeps[1])
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            local vSpot = J.VectorTowards(nEnemyLaneCreeps[1]:GetLocation(), bot:GetLocation(), 200)
            return BOT_ACTION_DESIRE_HIGH, vSpot
        end
    end

    -- Laning ward placement (Core or solo support; Lv>=2 + mana reserve + safe from enemy tower/heroes to avoid feeding ward gold!)
    if J.IsLaning(bot)
    and nWardLevel >= 2
    and nMP > 0.35
    and (bCore or not J.IsThereNonSelfCoreNearby(1200))
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true) or {}
        if #nEnemyLaneCreeps >= 2
        and J.IsValid(nEnemyLaneCreeps[1])
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            local vSpot = J.VectorTowards(nEnemyLaneCreeps[1]:GetLocation(), bot:GetLocation(), 260)
            local bUnsafe = false
            local nEnemyTowers = bot:GetNearbyTowers(1600, true) or {}
            for _, tower in pairs(nEnemyTowers) do
                if J.IsValidBuilding(tower) and GetUnitToLocationDistance(tower, vSpot) <= 780 then
                    bUnsafe = true
                    break
                end
            end
            if not bUnsafe then
                for _, enemyHero in pairs(nEnemyHeroes) do
                    if J.IsValidHero(enemyHero) and not J.IsSuspiciousIllusion(enemyHero)
                    and GetUnitToLocationDistance(enemyHero, vSpot) <= 550
                    then
                        bUnsafe = true
                        break
                    end
                end
            end
            if not bUnsafe then
                return BOT_ACTION_DESIRE_MODERATE, vSpot
            end
        end
    end

    if J.IsPushing(bot) or J.IsDefending(bot) then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true) or {}
        if #nEnemyLaneCreeps >= 1
        and J.IsValid(nEnemyLaneCreeps[1])
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and not J.IsRunning(nEnemyLaneCreeps[1])
        and ((bCore and nMP > 0.30) or nMP > 0.50)
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[1]:GetLocation()
        end

        if J.IsValidBuilding(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, 550)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsValid(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, (bot:GetLocation() + botTarget:GetLocation()) / 2
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsValid(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, (bot:GetLocation() + botTarget:GetLocation()) / 2
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderNoxiousPlague()
    if not J.CanCastAbility(NoxiousPlague)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, NoxiousPlague:GetCastRange())

    if J.IsGoingOnSomeone(bot)
	then
        local target = nil
        local dmg = 0
        local nInRangeEnemy = bot:GetNearbyHeroes(nCastRange, true, BOT_MODE_NONE) or {}

        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200) or {}
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200) or {}
                local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)

                if #nInRangeAlly >= #nTargetInRangeAlly
                and not (#nInRangeAlly >= #nTargetInRangeAlly + 2)
                and dmg < currDmg
                then
                    dmg = currDmg
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end


return X