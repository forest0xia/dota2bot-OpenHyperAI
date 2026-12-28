local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local bSupportRole = ( sRole == 'pos_4' or sRole == 'pos_5' )

local tTalentTreeList = {
						{--core (pos_1, pos_2, pos_3)
							['t25'] = {10, 0},
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {10, 0},
						},
						{--support (pos_4, pos_5)
							['t25'] = {10, 0},
							['t20'] = {0, 10},
							['t15'] = {0, 10},
							['t10'] = {10, 0},
						},
}

local tAllAbilityBuildList = {
						{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--core (pos_1, pos_2, pos_3)
						{1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--support (pos_4, pos_5)
}

local nAbilityBuildList = bSupportRole and tAllAbilityBuildList[2] or tAllAbilityBuildList[1]

local nTalentBuildList = J.Skill.GetTalentBuild( bSupportRole and tTalentTreeList[2] or tTalentTreeList[1] )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_bottle",
    "item_soul_ring",
    "item_magic_wand",
    "item_blink",
    "item_kaya_and_sange",--
    "item_aether_lens",--
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_shivas_guard",--
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_overwhelming_blink",--
    "item_black_king_bar",--
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_soul_ring",
    "item_magic_wand",
    "item_blink",
    "item_kaya_and_sange",--
    "item_aether_lens",--
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_shivas_guard",--
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_overwhelming_blink",--
    "item_black_king_bar",--
}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_soul_ring",
    "item_magic_wand",
    "item_blink",
    "item_kaya_and_sange",--
    "item_shivas_guard",--
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_arcane_blink",--
    "item_octarine_core",--
    "item_black_king_bar",--
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_blood_grenade",

	"item_magic_wand",
	"item_arcane_boots",
	"item_rod_of_atos",
	"item_glimmer_cape",--
	"item_aether_lens",--
	"item_aghanims_shard",
	"item_guardian_greaves",--
	"item_octarine_core",--
	"item_gungir",--
	"item_shivas_guard",--
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_faerie_fire",
    "item_clarity",
    "item_blood_grenade",

    "item_boots",
    "item_urn_of_shadows", -- Alternative: item_essence_distiller (if not going spirit_vessel)
    "item_tranquil_boots",
    "item_spirit_vessel",--
    "item_glimmer_cape",--
    "item_pavise",
    "item_solar_crest",--
    "item_boots_of_bearing",--
    "item_octarine_core",--
    "item_sheepstick",--
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_kaya_and_sange", "item_bottle",
	"item_shivas_guard", "item_magic_wand",
	"item_sheepstick", "item_soul_ring",
	"item_gungir", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Laser                 = bot:GetAbilityByName('tinker_laser')
-- local HeatSeekingMissile    = bot:GetAbilityByName('tinker_heat_seeking_missile')
local MarchOfTheMachines    = bot:GetAbilityByName('tinker_march_of_the_machines')
local DeployTurrets         = bot:GetAbilityByName('tinker_deploy_turrets')
local WarpFlare             = bot:GetAbilityByName('tinker_warp_grenade')
local KeenConveyance        = bot:GetAbilityByName('tinker_keen_teleport')
local Rearm                 = bot:GetAbilityByName('tinker_rearm')

local lastMarchCastTime     = -999

local LaserDesire, LaserTarget
-- local HeatSeekingMissileDesire
local MarchOfTheMachinesDesire, MarchOfTheMachinesLocation
local DeployTurretsDesire, DeployTurretsLocation
local WarpFlareDesire, WarpFlareTarget
local KeenConveyanceDesire, KeenConveyanceTargetLocation
local KeenConveyanceCastTime = DotaTime()
local RearmDesire

local botTarget

local Blink = nil
local BlinkDesire, BlinkLocation

if bot.healInBase == nil then bot.healInBase = false end

function X.SkillsComplement()
    if J.GetMP(bot) > 0.8
    or bot:HasModifier('modifier_fountain_invulnerability')
    then
        bot.healInBase = false
    end

    -- Re-fetch ability handles each tick for safety against Aghs upgrades
    Laser = bot:GetAbilityByName('tinker_laser')
    MarchOfTheMachines = bot:GetAbilityByName('tinker_march_of_the_machines')
    DeployTurrets = bot:GetAbilityByName('tinker_deploy_turrets')
    WarpFlare = bot:GetAbilityByName('tinker_warp_grenade')
    KeenConveyance = bot:GetAbilityByName('tinker_keen_teleport')
    Rearm = bot:GetAbilityByName('tinker_rearm')

    -- Early-cancel controller for Rearm and Keen Conveyance channels:
    -- Abort channeling when lethal threat or melee enemies jump Tinker so he can Blink/Laser/WarpFlare/retreat.
    if bot:IsAlive()
    and not bot:IsStunned()
    and not bot:IsHexed()
    and not bot:IsSilenced()
    and (bot:IsChanneling() or bot:HasModifier('modifier_tinker_rearm') or bot:HasModifier('modifier_teleporting'))
    then
        local activeAb = bot:GetCurrentActiveAbility()
        local sActiveName = (activeAb ~= nil and not activeAb:IsNull()) and activeAb:GetName() or nil
        local bIsRearm = sActiveName == 'tinker_rearm' or bot:HasModifier('modifier_tinker_rearm')
        local bIsKeenTP = sActiveName == 'tinker_keen_teleport' or bot:HasModifier('modifier_teleporting')

        if bIsRearm or bIsKeenTP
        then
            local bInFountain = bot:HasModifier('modifier_fountain_invulnerability')
                or GetUnitToLocationDistance(bot, J.GetTeamFountain()) < 1000

            if not (bIsKeenTP and bInFountain)
            then
                local nHP = J.GetHP(bot)
                local nMeleeEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 450)
                local nThreatEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 800)
                local nActiveMelee = 0

                if nMeleeEnemies ~= nil
                then
                    for _, enemyHero in pairs(nMeleeEnemies)
                    do
                        if J.IsValidHero(enemyHero)
                        and not J.IsDisabled(enemyHero)
                        and not J.IsSuspiciousIllusion(enemyHero)
                        then
                            nActiveMelee = nActiveMelee + 1
                        end
                    end
                end

                local bLethalThreat = false
                if nThreatEnemies ~= nil and #nThreatEnemies > 0
                then
                    local estDmg = J.GetTotalEstimatedDamageToTarget(nThreatEnemies, bot) or 0
                    if (nHP < 0.35 and bot:WasRecentlyDamagedByAnyHero(1.2))
                    or (estDmg >= bot:GetHealth() * 0.85 and (bot:WasRecentlyDamagedByAnyHero(1.5) or nActiveMelee >= 1))
                    then
                        bLethalThreat = true
                    end
                end

                local bJumpedByMelee = nActiveMelee >= 1
                    and (nHP < 0.65 or nActiveMelee >= 2 or bot:WasRecentlyDamagedByAnyHero(1.2))

                if bLethalThreat or bJumpedByMelee
                then
                    bot:Action_ClearActions(true)
                    return
                end
            end
        end
    end

    if J.CanNotUseAbility(bot)
    or (Rearm ~= nil and not Rearm:IsNull() and Rearm:IsInAbilityPhase())
    or (KeenConveyance ~= nil and not KeenConveyance:IsNull() and KeenConveyance:IsInAbilityPhase())
    or bot:HasModifier('modifier_tinker_rearm')
    or bot:HasModifier('modifier_teleporting')
    then
        return
    end

    -- Cache per-tick variables
    botTarget = J.GetProperTarget(bot)

    if not J.IsGoingOnSomeone(bot)
    and not J.IsDoingRoshan(bot)
    and not J.IsDoingTormentor(bot)
    then
        if not bot.healInBase
        and KeenConveyance ~= nil and not KeenConveyance:IsNull()
        and KeenConveyance:IsTrained()
        and KeenConveyance:GetCooldownTimeRemaining() <= 3
        then
            local hBottle = J.GetItem('item_bottle')
            local bHasBottle = hBottle ~= nil and hBottle:IsFullyCastable() and hBottle:GetCurrentCharges() > 0
            local hSoulRing = J.GetItem('item_soul_ring')
            local bHasSoulRing = hSoulRing ~= nil and hSoulRing:IsFullyCastable()

            if J.IsInLaningPhase()
            then
                if J.GetHP(bot) < 0.25
                or (J.GetMP(bot) < 0.15 and not bHasBottle and not bHasSoulRing)
                then
                    bot.healInBase = true
                end
            else
                local hArcaneBoots = J.GetItem('item_arcane_boots')
                local bHasArcaneBoots = hArcaneBoots ~= nil and hArcaneBoots:IsFullyCastable()
                local hGreaves = J.GetItem('item_guardian_greaves')
                local bHasGreaves = hGreaves ~= nil and hGreaves:IsFullyCastable()

                if J.GetHP(bot) < 0.30
                or (J.GetMP(bot) < 0.18 and not bHasBottle and not bHasSoulRing and not bHasArcaneBoots and not bHasGreaves)
                then
                    bot.healInBase = true
                end
            end
        end
    end

    BlinkDesire, BlinkLocation = X.ConsiderBlink()
    if BlinkDesire > 0
    and Blink ~= nil and Blink:IsFullyCastable()
    and BlinkLocation ~= nil
    then
        bot:Action_UseAbilityOnLocation(Blink, BlinkLocation)
        return
    end

    DeployTurretsDesire, DeployTurretsLocation = X.ConsiderDeployTurrets()
    if DeployTurretsDesire > 0
    then
        bot:Action_UseAbilityOnLocation(DeployTurrets, DeployTurretsLocation)
        return
    end

    MarchOfTheMachinesDesire, MarchOfTheMachinesLocation = X.ConsiderMarchOfTheMachines()
    if MarchOfTheMachinesDesire > 0
    then
        bot:Action_UseAbilityOnLocation(MarchOfTheMachines, MarchOfTheMachinesLocation)
        lastMarchCastTime = DotaTime()
        return
    end

    LaserDesire, LaserTarget = X.ConsiderLaser()
    if LaserDesire > 0
    then
        bot:Action_UseAbilityOnEntity(Laser, LaserTarget)
        return
    end

    WarpFlareDesire, WarpFlareTarget = X.ConsiderWarpFlare()
    if WarpFlareDesire > 0
    then
        bot:ActionQueue_UseAbilityOnEntity(WarpFlare, WarpFlareTarget)
        return
    end

    RearmDesire = X.ConsiderRearm()
    if RearmDesire > 0
    then
        bot:Action_UseAbility(Rearm)
        return
    end

    local KeenConveyanceType
    KeenConveyanceDesire, KeenConveyanceTargetLocation, KeenConveyanceType = X.ConsiderKeenConveyance()
    if KeenConveyanceDesire > 0
    then
        if KeenConveyanceType == 'unit'
        then
            bot:Action_UseAbilityOnEntity(KeenConveyance, KeenConveyanceTargetLocation)
        else
            bot:Action_UseAbilityOnLocation(KeenConveyance, KeenConveyanceTargetLocation)
        end

        KeenConveyanceCastTime = DotaTime()
        return
    end

end

function X.ConsiderLaser()
    if not J.CanCastAbility(Laser)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, Laser:GetCastRange())
    local nDamage = Laser:GetSpecialValueInt('laser_damage')
    local nRadius = Laser:GetSpecialValueInt('radius_explosion') or 0
    local nManaCost = Laser:GetManaCost()

    local nEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PURE)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    -- Teamfight: blind the highest DPS enemy
    if J.IsInTeamFight(bot, 1200)
    then
        local bestTarget = nil
        local bestDPS = 0

        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsMeepoClone(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            then
                local currDPS = enemyHero:GetAttackDamage() * enemyHero:GetAttackSpeed()
                if currDPS > bestDPS
                then
                    bestDPS = currDPS
                    bestTarget = enemyHero
                end
            end
        end

        if bestTarget ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, bestTarget
        end
    end

	if J.IsGoingOnSomeone(bot)
    -- and (not CanDoCombo1()
    --     and not CanDoCombo2()
    --     and not CanDoCombo3()
    --     and not CanDoCombo4()
    --     and not CanDoCombo5())
	then
        local target = nil
        local dmg = 0

        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsMeepoClone(enemyHero)
            then
                local currDMG = enemyHero:GetAttackDamage() * enemyHero:GetAttackSpeed()
                if dmg < currDMG
                then
                    dmg = currDMG
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
	end

	if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
	then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and not J.IsInRange(bot, enemyHero, nCastRange / 2.5)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and (bot:WasRecentlyDamagedByHero(enemyHero, 3.5) or J.GetHP(bot) < 0.4)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
	end

    -- Ally peel: blind enemy heroes threatening a low-health or retreating allied core
    local nAllyHeroes = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange + 400)
    if nAllyHeroes ~= nil
    then
        for _, allyHero in pairs(nAllyHeroes)
        do
            if J.IsValidHero(allyHero)
            and allyHero ~= bot
            and not allyHero:IsIllusion()
            and J.IsCore(allyHero)
            and (J.GetHP(allyHero) < 0.45 or J.IsRetreating(allyHero))
            then
                local bestThreat = nil
                local bestDPS = 0
                for _, enemyHero in pairs(nEnemyHeroes)
                do
                    if J.IsValidHero(enemyHero)
                    and J.IsInRange(bot, enemyHero, nCastRange)
                    and J.IsInRange(allyHero, enemyHero, 650)
                    and J.CanCastOnNonMagicImmune(enemyHero)
                    and J.CanCastOnTargetAdvanced(enemyHero)
                    and not J.IsSuspiciousIllusion(enemyHero)
                    and not J.IsDisabled(enemyHero)
                    and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                    and (enemyHero:GetAttackTarget() == allyHero
                        or J.IsChasingTarget(enemyHero, allyHero)
                        or allyHero:WasRecentlyDamagedByHero(enemyHero, 2.5))
                    then
                        local currDPS = enemyHero:GetAttackDamage() * enemyHero:GetAttackSpeed()
                        if currDPS > bestDPS
                        then
                            bestDPS = currDPS
                            bestThreat = enemyHero
                        end
                    end
                end

                if bestThreat ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, bestThreat
                end
            end
        end
    end

    local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and J.GetMP(bot) > 0.35
    then
        if J.IsAttacking(bot)
        then
            if nRadius > 0
            then
                local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
                if J.CanBeAttacked(nEnemyLaneCreeps[1])
                and not J.IsRunning(nEnemyLaneCreeps[1])
                and #nEnemyLaneCreeps >= 2 and nLocationAoE.count >= 2
                then
                    return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[1]
                end
            else
                local bestCreep = nil
                local bestHP = 0
                for _, creep in pairs(nEnemyLaneCreeps)
                do
                    if J.IsValid(creep)
                    and J.CanBeAttacked(creep)
                    and not J.IsRunning(creep)
                    then
                        if J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep)
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep
                        end
                        if creep:GetHealth() > bestHP
                        then
                            bestHP = creep:GetHealth()
                            bestCreep = creep
                        end
                    end
                end
                if bestCreep ~= nil and J.GetHP(bestCreep) > 0.5
                then
                    return BOT_ACTION_DESIRE_HIGH, bestCreep
                end
            end
        end
    end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.3
    then
        if J.IsAttacking(bot)
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)

            if nRadius > 0
            then
                local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), 1200, nRadius, 0, 0)

                if J.IsValid(nNeutralCreeps[1])
                and ((#nNeutralCreeps >= 2 and nLocationAoE.count >= 2) or (#nNeutralCreeps == 1 and (nNeutralCreeps[1]:IsAncientCreep() or J.GetHP(nNeutralCreeps[1]) > 0.5)))
                then
                    return BOT_ACTION_DESIRE_HIGH, nNeutralCreeps[1]
                end

                if J.CanBeAttacked(nEnemyLaneCreeps[1])
                and not J.IsRunning(nEnemyLaneCreeps[1])
                and #nEnemyLaneCreeps >= 2 and nLocationAoE.count >= 2
                then
                    return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[1]
                end
            else
                local bestNeutral = nil
                local bestNeutralHP = 0
                for _, creep in pairs(nNeutralCreeps)
                do
                    if J.IsValid(creep)
                    and J.CanBeAttacked(creep)
                    and (creep:IsAncientCreep() or J.GetHP(creep) > 0.5)
                    and creep:GetHealth() > bestNeutralHP
                    then
                        bestNeutralHP = creep:GetHealth()
                        bestNeutral = creep
                    end
                end
                if bestNeutral ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, bestNeutral
                end

                local bestCreep = nil
                local bestCreepHP = 0
                for _, creep in pairs(nEnemyLaneCreeps)
                do
                    if J.IsValid(creep)
                    and J.CanBeAttacked(creep)
                    and not J.IsRunning(creep)
                    then
                        if J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep)
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep
                        end
                        if creep:GetHealth() > bestCreepHP
                        then
                            bestCreepHP = creep:GetHealth()
                            bestCreep = creep
                        end
                    end
                end
                if bestCreep ~= nil and J.GetHP(bestCreep) > 0.5
                then
                    return BOT_ACTION_DESIRE_HIGH, bestCreep
                end
            end
        end
    end

    if J.IsLaning(bot)
	then
        if J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200)
        then
            local creepList = {}

            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if J.IsValid(creep)
                and J.IsInRange(bot, creep, nCastRange)
                and J.CanBeAttacked(creep)
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                and creep:GetHealth() <= nDamage
                then
                    if J.IsValidHero(nEnemyHeroes[1])
                    and GetUnitToUnitDistance(creep, nEnemyHeroes[1]) < 600
                    and J.GetMP(bot) > 0.3
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep
                    end
                end

                if nRadius > 0
                and J.IsValid(creep)
                and J.CanBeAttacked(creep)
                then
                    creepList = J.GetCreepListAroundTargetCanKill(creep, nRadius, nDamage, true, false, true)

                    if #creepList >= 2
                    and J.GetMP(bot) > 0.25
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep
                    end
                end
            end
        end

        if J.IsValidHero(nEnemyHeroes[1])
        and J.IsInLaningPhase()
        then
            local nAllyTowers = bot:GetNearbyTowers(1600, false)
            if nAllyTowers ~= nil and #nAllyTowers >= 1
            and J.IsValidBuilding(nAllyTowers[1])
            and J.IsInRange(bot, nEnemyHeroes[1], nCastRange)
            and J.CanCastOnNonMagicImmune(nEnemyHeroes[1])
            and J.CanCastOnTargetAdvanced(nEnemyHeroes[1])
            and J.GetManaAfter(nManaCost) > 0.45
            and not nEnemyHeroes[1]:HasModifier('modifier_abaddon_borrowed_time')
            and not nEnemyHeroes[1]:HasModifier('modifier_dazzle_shallow_grave')
            and not nEnemyHeroes[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            and not nEnemyHeroes[1]:HasModifier('modifier_templar_assassin_refraction_absorb')
            and GetUnitToUnitDistance(nEnemyHeroes[1], nAllyTowers[1]) < 600
            and nAllyTowers[1]:GetAttackTarget() == nEnemyHeroes[1]
            then
                return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]
            end
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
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

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderMarchOfTheMachines()
    if not J.CanCastAbility(MarchOfTheMachines)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, MarchOfTheMachines:GetCastRange())
    local nCastPoint = MarchOfTheMachines:GetCastPoint()
    local nDistance = MarchOfTheMachines:GetSpecialValueInt('distance')
    local nRadius = MarchOfTheMachines:GetSpecialValueInt('radius')
    local nDuration = MarchOfTheMachines:GetSpecialValueInt('duration')
    local nDamage = MarchOfTheMachines:GetSpecialValueInt('damage')

    -- Overlap prevention: allow tighter recast during waveclear/farming for Rearm double-March
    local bFarmingOrWave = J.IsFarming(bot) or J.IsPushing(bot) or J.IsDefending(bot)
    local nOverlapDelay = bFarmingOrWave and 1.2 or (nDuration / 2)
    if DotaTime() < lastMarchCastTime + nOverlapDelay
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nEnemyHeroes = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nDistance)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage * nDuration, DAMAGE_TYPE_MAGICAL)
        and not J.IsChasingTarget(enemyHero, bot)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, enemyHero:GetLocation(), nCastRange)
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local nLocationAoE__A = bot:FindAoELocation(false, true, bot:GetLocation(), nDistance / 2, nRadius, 0, 0)
        local nLocationAoE__E = bot:FindAoELocation(true, true, bot:GetLocation(), nDistance / 2, nRadius, 0, 0)
        if not J.IsCore(bot)
        then
            if nLocationAoE__A.count > 0
            and J.GetDistance(nLocationAoE__A.targetloc, nLocationAoE__E.targetloc) <= nDistance
            then
                return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, nLocationAoE__A.targetloc, nCastRange)
            end
        end

        if #nEnemyHeroes <= 1
        and J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, nDistance)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, botTarget:GetLocation(), nCastRange)
		end

        if nLocationAoE__E.count > 0
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, nLocationAoE__E.targetloc, nCastRange)
        end
	end

    local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and J.GetMP(bot) > 0.35
    then
        if #nEnemyLaneCreeps >= 2
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetCenterOfUnits(nEnemyLaneCreeps), nCastRange)
        end

        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nDistance / 2, nRadius, nCastPoint, 0)
        if nLocationAoE.count >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, nLocationAoE.targetloc, nCastRange)
        end
    end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.22
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), 1200, nRadius, 0, 0)
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(1000)

        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1
        and J.CanBeAttacked(nNeutralCreeps[1])
        and ((#nNeutralCreeps >= 2 and nLocationAoE.count >= 2)
            or (#nNeutralCreeps == 1 and (nNeutralCreeps[1]:IsAncientCreep() or J.GetHP(nNeutralCreeps[1]) > 0.5)))
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetCenterOfUnits(nNeutralCreeps), nCastRange)
        end

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetCenterOfUnits(nEnemyLaneCreeps), nCastRange)
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, nDistance)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, botTarget:GetLocation(), nCastRange)
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nDistance)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, botTarget:GetLocation(), nCastRange)
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderDeployTurrets()
    if not J.CanCastAbility(DeployTurrets)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, DeployTurrets:GetCastRange())
    local nManaCost = DeployTurrets:GetManaCost()
    local nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)

    -- Mana management: reserve mana for Rearm + TP combo (exception: always deploy in teamfight)
    if not J.IsInTeamFight(bot, 1200)
    and J.GetManaAfter(nManaCost) < 0.25
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    -- When going on someone: deploy turrets at the target's location
    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    -- When retreating: deploy turrets near approaching enemies to slow their chase
    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end
        end
    end

    -- In teamfights: deploy turrets near the cluster of enemy heroes
    if J.IsInTeamFight(bot, 1200)
    then
        local nDropRadius = DeployTurrets:GetSpecialValueInt('drop_aoe_radius')
        if nDropRadius == nil or nDropRadius <= 0 then nDropRadius = 250 end
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nDropRadius, 0, 0)
        if nLocationAoE.count >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end

        if J.IsValidHero(nEnemyHeroes[1])
        and J.IsInRange(bot, nEnemyHeroes[1], nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]:GetLocation()
        end
    end

    -- When pushing: deploy turrets near enemy towers
    if J.IsPushing(bot)
    then
        local nEnemyTowers = bot:GetNearbyTowers(nCastRange, true)
        if nEnemyTowers ~= nil and #nEnemyTowers >= 1
        and J.IsValidBuilding(nEnemyTowers[1])
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyTowers[1]:GetLocation()
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if #nEnemyLaneCreeps >= 3
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end
    end

    -- When defending: deploy turrets near approaching enemies
    if J.IsDefending(bot)
    then
        if J.IsValidHero(nEnemyHeroes[1])
        and J.IsInRange(bot, nEnemyHeroes[1], nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]:GetLocation()
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if #nEnemyLaneCreeps >= 3
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end
    end

    -- When farming: deploy turrets to clear neutral camps and lane waves (trusts Desire layer for pos 1-5)
    if J.IsFarming(bot)
    and J.GetManaAfter(nManaCost) > 0.30
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1
        and J.CanBeAttacked(nNeutralCreeps[1])
        and (#nNeutralCreeps >= 2 or nNeutralCreeps[1]:IsAncientCreep() or J.GetHP(nNeutralCreeps[1]) > 0.5)
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nNeutralCreeps)
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end
    end

    -- When doing Roshan or Tormentor: deploy turrets at the target
    if J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)
    then
        if (J.IsRoshan(botTarget) or J.IsTormentor(botTarget))
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

local tpDelta = 7
function X.ConsiderKeenConveyance()
    if not J.CanCastAbility(KeenConveyance)
    or (bot.healInBase and GetUnitToLocationDistance(bot, J.GetTeamFountain()) < 1000)
    then
        return BOT_ACTION_DESIRE_NONE, nil, ''
    end

    local RoshanLocation = J.GetCurrentRoshanLocation()
    local TormentorLocation = J.GetTormentorLocation(GetTeam())
    local nAbilityLevel = (KeenConveyance ~= nil and not KeenConveyance:IsNull() and KeenConveyance:GetLevel() or 0)
    local nMode = bot:GetActiveMode()
    local nChannelTime = (KeenConveyance ~= nil and not KeenConveyance:IsNull() and KeenConveyance:GetChannelTime() or 0)
    local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), bot:GetCurrentVisionRange())

    local nAssignedLane = bot:GetAssignedLane() or LANE_MID

    if bot.healInBase
    and GetUnitToLocationDistance(bot, J.GetTeamFountain()) > 3200
    and nEnemyHeroes ~= nil and #nEnemyHeroes == 0
    then
        if J.IsInLaningPhase()
        then
            if GetLaneFrontAmount(GetTeam(), nAssignedLane, true) < 0.28
            then
                if bot:GetHealth() > J.GetTotalEstimatedDamageToTarget(nEnemyHeroes, bot)
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetTeamFountain(), 'loc'
                end
            end
        else
            return BOT_ACTION_DESIRE_HIGH, J.GetTeamFountain(), 'loc'
        end
    end

    if J.IsInTeamFight(bot, 1200)
    and not J.IsRetreating(bot)
    then
        return BOT_ACTION_DESIRE_NONE, 0, ''
    end

    local nTeamFightLocation = J.GetTeamFightLocation(bot)
    if nTeamFightLocation ~= nil
    and J.GetMP(bot) > 0.65
    and not J.IsRetreating(bot)
    and not J.IsInLaningPhase()
    and nEnemyHeroes ~= nil and #nEnemyHeroes == 0
    then
        local nInRangeAlly = J.GetAlliesNearLoc(nTeamFightLocation, 1200)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nTeamFightLocation, 1200)

        if GetUnitToLocationDistance(bot, nTeamFightLocation) > 4100
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and (#nInRangeAlly + 1) >= #nInRangeEnemy
        then
            if nAbilityLevel > 2 and #nInRangeAlly >= 1
            then
                local hSafeAlly = nil
                for _, allyHero in pairs(nInRangeAlly)
                do
                    if J.IsValidHero(allyHero)
                    and allyHero ~= bot
                    then
                        local nEnemiesNearAlly = J.GetEnemiesNearLoc(allyHero:GetLocation(), 600)
                        if nEnemiesNearAlly == nil or #nEnemiesNearAlly == 0
                        then
                            hSafeAlly = allyHero
                            break
                        end
                    end
                end

                if hSafeAlly ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, hSafeAlly, 'unit'
                end
            end

            local tpLoc = J.GetNearbyLocationToTp(nTeamFightLocation)
            if tpLoc ~= nil
            then
                return BOT_ACTION_DESIRE_HIGH, tpLoc, 'loc'
            end
        end
    end

    if DotaTime() < KeenConveyanceCastTime + tpDelta
    then
        return BOT_ACTION_DESIRE_NONE, 0, ''
    end

    if J.IsLaning(bot)
    and J.IsInLaningPhase()
    and nEnemyHeroes ~= nil and #nEnemyHeroes == 0
    then
        local botAmount = GetAmountAlongLane(nAssignedLane, bot:GetLocation())
        local laneFront = GetLaneFrontAmount(GetTeam(), nAssignedLane, false)
        if botAmount.distance > 4100
        or botAmount.amount < laneFront / 5
        then
            return BOT_ACTION_DESIRE_HIGH, GetLaneFrontLocation(GetTeam(), nAssignedLane, -300), 'loc'
        end
    end

    local aveDist = {0,0,0}
    local pushCount = {0,0,0}
    for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
    do
        if J.IsValidHero(allyHero)
        and bot ~= allyHero
        and not J.IsSuspiciousIllusion(allyHero)
        and not J.IsMeepoClone(allyHero)
        then
            if allyHero:GetActiveMode() == BOT_MODE_PUSH_TOWER_TOP
            and bot:GetActiveMode() == BOT_MODE_PUSH_TOWER_TOP
            then
                pushCount[1] = pushCount[1] + 1
                aveDist[1] = aveDist[1] + GetUnitToLocationDistance(allyHero, GetLaneFrontLocation(GetTeam(), LANE_TOP, 0))
            end

            if allyHero:GetActiveMode() == BOT_MODE_PUSH_TOWER_MID
            and bot:GetActiveMode() == BOT_MODE_PUSH_TOWER_MID
            then
                pushCount[2] = pushCount[2] + 1
                aveDist[2] = aveDist[2] + GetUnitToLocationDistance(allyHero, GetLaneFrontLocation(GetTeam(), LANE_MID, 0))
            end

            if allyHero:GetActiveMode() == BOT_MODE_PUSH_TOWER_BOT
            and bot:GetActiveMode() == BOT_MODE_PUSH_TOWER_BOT
            then
                pushCount[3] = pushCount[3] + 1
                aveDist[3] = aveDist[3] + GetUnitToLocationDistance(allyHero, GetLaneFrontLocation(GetTeam(), LANE_BOT, 0))
            end
        end
    end

    if pushCount[1] ~= nil and pushCount[1] >= 3 and (aveDist[1] / pushCount[1]) <= 1200
    then
        if GetUnitToLocationDistance(bot, GetLaneFrontLocation(GetTeam(), LANE_TOP, 0)) > 4000
        then
            if nAbilityLevel == 3
            then
                return BOT_ACTION_DESIRE_HIGH, GetLaneFrontLocation(GetTeam(), LANE_TOP, 0), 'loc'
            else
                local tpLoc = J.GetPushTPLocation(LANE_TOP)
                if tpLoc then return BOT_ACTION_DESIRE_HIGH, tpLoc, 'loc' end
            end
        end
    elseif pushCount[2] ~= nil and pushCount[2] >= 3 and (aveDist[2] / pushCount[2]) <= 1200
    then
        if GetUnitToLocationDistance(bot, GetLaneFrontLocation(GetTeam(), LANE_MID, 0)) > 4000
        then
            if nAbilityLevel == 3
            then
                return BOT_ACTION_DESIRE_HIGH, GetLaneFrontLocation(GetTeam(), LANE_MID, 0), 'loc'
            else
                local tpLoc = J.GetPushTPLocation(LANE_MID)
                if tpLoc then return BOT_ACTION_DESIRE_HIGH, tpLoc, 'loc' end
            end
        end
    elseif pushCount[3] ~= nil and pushCount[3] >= 3 and (aveDist[3] / pushCount[3]) <= 1200
    then
        if GetUnitToLocationDistance(bot, GetLaneFrontLocation(GetTeam(), LANE_BOT, 0)) > 4000
        then
            if nAbilityLevel == 3
            then
                return BOT_ACTION_DESIRE_HIGH, GetLaneFrontLocation(GetTeam(), LANE_BOT, 0), 'loc'
            else
                local tpLoc = J.GetPushTPLocation(LANE_BOT)
                if tpLoc then return BOT_ACTION_DESIRE_HIGH, tpLoc, 'loc' end
            end
        end
    end

    if J.IsDefending(bot)
    and nEnemyHeroes ~= nil and #nEnemyHeroes == 0
    and not J.IsInLaningPhase()
	then
		local nDefendLane = LANE_MID
		if nMode == BOT_MODE_DEFEND_TOWER_TOP then nDefendLane = LANE_TOP end
		if nMode == BOT_MODE_DEFEND_TOWER_BOT then nDefendLane = LANE_BOT end

		local botAmount = GetAmountAlongLane(nDefendLane, bot:GetLocation())
		local laneFront = GetLaneFrontAmount(GetTeam(), nDefendLane, false)
		if botAmount.distance > 3200
		or botAmount.amount < laneFront / 5
		then
			if GetUnitToLocationDistance(bot, J.GetDefendTPLocation(nDefendLane)) > 3200
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetDefendTPLocation(nDefendLane), 'loc'
            end
		end
	end

    if J.IsFarming(bot)
    and nEnemyHeroes ~= nil and #nEnemyHeroes == 0
    then
        local farmLane, mostFarmDesire = J.GetMostFarmLaneDesire(bot)

        if mostFarmDesire > 0.75 and farmLane ~= nil
        then
            local farmTpLoc = GetLaneFrontLocation(GetTeam(), farmLane, 0)
            local bestTpLoc = farmTpLoc ~= nil and J.GetNearbyLocationToTp(farmTpLoc) or nil

            if bestTpLoc ~= nil and farmTpLoc ~= nil
            and GetUnitToLocationDistance(bot, bestTpLoc) > 4000
            then
                local nEnemiesNearFarm = J.GetEnemiesNearLoc(farmTpLoc, 1400)
                if nEnemiesNearFarm ~= nil and #nEnemiesNearFarm == 0
                then
                    return BOT_ACTION_DESIRE_HIGH, farmTpLoc, 'loc'
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        local nInRangeAlly = J.GetAlliesNearLoc(RoshanLocation, 800)
        if nInRangeAlly ~= nil and #nInRangeAlly >= 1
        and GetUnitToLocationDistance(bot, RoshanLocation) > 3800
        and GetUnitToLocationDistance(bot, J.GetNearbyLocationToTp(RoshanLocation)) > 3800
        then
            if nAbilityLevel <= 2
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetNearbyLocationToTp(RoshanLocation), 'loc'
            else
                return BOT_ACTION_DESIRE_HIGH, nInRangeAlly[1], 'unit'
            end
        end
    end

    if J.IsDoingTormentor(bot)
    then
        local nInRangeAlly = J.GetAlliesNearLoc(TormentorLocation, 800)
        if nInRangeAlly ~= nil and #nInRangeAlly >= 2
        and GetUnitToLocationDistance(bot, TormentorLocation) > 3800
        and GetUnitToLocationDistance(bot, J.GetNearbyLocationToTp(TormentorLocation)) > 3800
        then
            if nAbilityLevel <= 2
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetNearbyLocationToTp(TormentorLocation), 'loc'
            else
                return BOT_ACTION_DESIRE_HIGH, nInRangeAlly[1], 'unit'
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil, ''
end

function X.ConsiderRearm()
    if not J.CanCastAbility(Rearm)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nChannelTime = Rearm:GetChannelTime() or 0
    local bHasSpellOnCooldown =
        (Laser ~= nil and not Laser:IsNull() and Laser:IsTrained() and Laser:GetCooldownTimeRemaining() > nChannelTime)
        or (MarchOfTheMachines ~= nil and not MarchOfTheMachines:IsNull() and MarchOfTheMachines:IsTrained() and MarchOfTheMachines:GetCooldownTimeRemaining() > nChannelTime)
        or (DeployTurrets ~= nil and not DeployTurrets:IsNull() and DeployTurrets:IsTrained() and DeployTurrets:GetCooldownTimeRemaining() > nChannelTime)

    local function IsSafeToRearm()
        local nDangerRange = J.GetHP(bot) < 0.65 and 850 or 700
        local nCloseEnemiesRaw = J.GetEnemiesNearLoc(bot:GetLocation(), nDangerRange)
        local nAlliesNearBot = J.GetAlliesNearLoc(bot:GetLocation(), 900)
        local nActiveCloseEnemies = 0
        if nCloseEnemiesRaw ~= nil
        then
            for _, enemyHero in pairs(nCloseEnemiesRaw)
            do
                if J.IsValidHero(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                then
                    nActiveCloseEnemies = nActiveCloseEnemies + 1
                end
            end
        end
        local nAllyCount = nAlliesNearBot ~= nil and #nAlliesNearBot or 0
        if nActiveCloseEnemies > 0 and nAllyCount <= nActiveCloseEnemies
        then
            return false
        end
        return true
    end

    local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1600)
    if bot.healInBase
    and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
    and KeenConveyance ~= nil and not KeenConveyance:IsNull() and KeenConveyance:IsTrained() and KeenConveyance:GetCooldownTimeRemaining() > nChannelTime
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    local bSafeToRearm = IsSafeToRearm()

    if bSafeToRearm
    and not J.IsRetreating(bot)
    and (J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot))
    and bHasSpellOnCooldown
    then
        return BOT_ACTION_DESIRE_HIGH
    end

	if bSafeToRearm
    and J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, 1500)
        and MarchOfTheMachines ~= nil and not MarchOfTheMachines:IsNull() and MarchOfTheMachines:GetCooldownTimeRemaining() > nChannelTime
		then
            return BOT_ACTION_DESIRE_HIGH
		end
	end

    local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)

    if bSafeToRearm
    and (J.IsPushing(bot) or J.IsDefending(bot))
    then
        -- if GetUnitToLocationDistance(bot, GetLaneFrontLocation(GetTeam(), bot.laneToPush, 0)) > 4000
        -- and KeenConveyance ~= nil and KeenConveyance:IsTrained() and KeenConveyance:GetCooldownTimeRemaining() > 5
        -- then
        --     return BOT_ACTION_DESIRE_HIGH
        -- end

        if #nEnemyLaneCreeps >= 2
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and bHasSpellOnCooldown
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 1600, 900, 0, 0)
        if nLocationAoE.count > 0
        and GetUnitToLocationDistance(bot, nLocationAoE.targetloc) > 880
        and MarchOfTheMachines ~= nil and not MarchOfTheMachines:IsNull() and MarchOfTheMachines:GetCooldownTimeRemaining() > nChannelTime
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if bSafeToRearm
    and J.IsFarming(bot)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(800)
        if nNeutralCreeps ~= nil
        and (#nNeutralCreeps >= 2 or (#nNeutralCreeps >= 1 and nNeutralCreeps[1]:IsAncientCreep()))
        and J.GetMP(bot) > 0.25
        and (Laser ~= nil and not Laser:IsNull() and Laser:GetCooldownTimeRemaining() > nChannelTime
            or MarchOfTheMachines ~= nil and not MarchOfTheMachines:IsNull() and MarchOfTheMachines:GetCooldownTimeRemaining() > nChannelTime)
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
        and J.GetMP(bot) > 0.25
        and (Laser ~= nil and not Laser:IsNull() and Laser:GetCooldownTimeRemaining() > nChannelTime
            or MarchOfTheMachines ~= nil and not MarchOfTheMachines:IsNull() and MarchOfTheMachines:GetCooldownTimeRemaining() > nChannelTime)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and J.IsAttacking(bot)
        and (DeployTurrets ~= nil and not DeployTurrets:IsNull() and DeployTurrets:GetCooldownTimeRemaining() > nChannelTime
            or MarchOfTheMachines ~= nil and not MarchOfTheMachines:IsNull() and MarchOfTheMachines:GetCooldownTimeRemaining() > nChannelTime)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and J.IsAttacking(bot)
        and (DeployTurrets ~= nil and not DeployTurrets:IsNull() and DeployTurrets:GetCooldownTimeRemaining() > nChannelTime
            or MarchOfTheMachines ~= nil and not MarchOfTheMachines:IsNull() and MarchOfTheMachines:GetCooldownTimeRemaining() > nChannelTime)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderWarpFlare()
    if not J.CanCastAbility(WarpFlare)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, WarpFlare:GetCastRange())

    if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
	end

    -- Ally peel: knock back enemies diving or chasing a low-health or retreating allied core
    local nAllyHeroes = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange + 400)
    if nAllyHeroes ~= nil
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
        for _, allyHero in pairs(nAllyHeroes)
        do
            if J.IsValidHero(allyHero)
            and allyHero ~= bot
            and not allyHero:IsIllusion()
            and J.IsCore(allyHero)
            and (J.GetHP(allyHero) < 0.45 or J.IsRetreating(allyHero))
            then
                for _, enemyHero in pairs(nInRangeEnemy)
                do
                    if J.IsValidHero(enemyHero)
                    and J.IsInRange(allyHero, enemyHero, 550)
                    and J.CanCastOnNonMagicImmune(enemyHero)
                    and not J.IsSuspiciousIllusion(enemyHero)
                    and not J.IsDisabled(enemyHero)
                    and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                    and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                    and (enemyHero:GetAttackTarget() == allyHero
                        or J.IsChasingTarget(enemyHero, allyHero)
                        or allyHero:WasRecentlyDamagedByHero(enemyHero, 2.5))
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero
                    end
                end
            end
        end
    end

    if J.IsPushing(bot) or J.IsDefending(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeEnemy > #nInRangeAlly
        then
            local target = nil
            local dmg = 0

            nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nCastRange)
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)
                    if currDmg > dmg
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
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

--------
-- Items
--------

local function HasBlink()
    Blink = nil
    local blink = nil

    for i = 0, 5
    do
		local item = bot:GetItemInSlot(i)

		if item ~= nil
        and (item:GetName() == "item_blink" or item:GetName() == "item_overwhelming_blink" or item:GetName() == "item_arcane_blink" or item:GetName() == "item_swift_blink")
        then
			blink = item
			break
		end
	end

    if blink ~= nil
    and blink:IsFullyCastable()
	then
        Blink = blink
        return true
	end

    return false
end

-- Blink Dagger (defensive escape toward fountain when threatened)
function X.ConsiderBlink()
    if not HasBlink()
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nHP = J.GetHP(bot)
    local nEnemies700 = J.GetNearbyHeroes(bot, 700, true, BOT_MODE_NONE)
    local nEnemies600 = J.GetNearbyHeroes(bot, 600, true, BOT_MODE_NONE)
    local nEnemies550 = J.GetNearbyHeroes(bot, 550, true, BOT_MODE_NONE)

    if (J.IsRetreating(bot) and nEnemies700 ~= nil and #nEnemies700 >= 1)
    or (nHP < 0.45 and nEnemies600 ~= nil and #nEnemies600 >= 1)
    or (nEnemies550 ~= nil and ((#nEnemies550 >= 1 and nHP < 0.70) or #nEnemies550 >= 2))
    then
        local vBlinkLoc = J.Site.GetXUnitsTowardsLocation(bot, J.GetTeamFountain(), 1199)
        BlinkLocation = vBlinkLoc
        return BOT_ACTION_DESIRE_HIGH, vBlinkLoc
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X
