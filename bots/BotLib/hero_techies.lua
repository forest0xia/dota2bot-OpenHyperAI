local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local TU            = dofile( GetScriptDirectory()..'/FunLib/techies_utility' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local bCore = J.IsCore( bot )

local tTalentTreeList = {
                        {--pos1,2,3 (Core)
                            ['t25'] = {0, 10},
                            ['t20'] = {10, 0},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {--pos4,5 (Support)
                            ['t25'] = {10, 0},
                            ['t20'] = {10, 0},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
}

local tAllAbilityBuildList = {
                        {1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},--pos1,2,3 (Core)
                        {1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},--pos4,5 (Support)
}

local nAbilityBuildList = bCore and tAllAbilityBuildList[1] or tAllAbilityBuildList[2]

local nTalentBuildList = J.Skill.GetTalentBuild( bCore and tTalentTreeList[1] or tTalentTreeList[2] )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_circlet",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_glimmer_cape",--
    "item_guardian_greaves",--
    "item_force_staff",--
    "item_consecrated_wraps",--
    "item_octarine_core",--
    "item_aghanims_shard",
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_circlet",

    "item_boots",
    "item_magic_wand",
    "item_tranquil_boots",
    "item_glimmer_cape",--
    "item_force_staff",--
    "item_boots_of_bearing",--
    "item_pipe",--
    "item_octarine_core",--
    "item_aghanims_shard",
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
}

sRoleItemsBuyList['pos_3'] = {
    "item_double_tango",
    "item_double_branches",
    "item_circlet",
    "item_gauntlets",

    "item_bracer",
    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_kaya",
    "item_kaya_and_sange",--
    "item_shivas_guard",--
    "item_black_king_bar",--
    "item_aghanims_shard",
    "item_lotus_orb",--
    "item_travel_boots",
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = {
	"item_crystal_maiden_outfit",
    "item_kaya",
    "item_kaya_and_sange",--
    "item_black_king_bar",--
    "item_shivas_guard",--
    "item_aghanims_shard",
	"item_octarine_core",--
    "item_travel_boots",
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_bottle",
    "item_magic_wand",
    "item_arcane_boots",
    "item_witch_blade",
    "item_kaya",
    "item_kaya_and_sange",--
    "item_black_king_bar",--
    "item_aghanims_shard",
    "item_devastator",--
    "item_octarine_core",--
    "item_travel_boots",
    "item_moon_shard",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_travel_boots_2",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {

	"item_guardian_greaves",
	"item_circlet",

	"item_boots_of_bearing",
	"item_circlet",

	"item_force_staff",
	"item_magic_wand",

	"item_kaya_and_sange",
	"item_bottle",

	"item_black_king_bar",
	"item_null_talisman",

	"item_black_king_bar",
	"item_magic_wand",

	"item_shivas_guard",
	"item_bracer",

}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local StickyBomb        = bot:GetAbilityByName('techies_sticky_bomb')
local ReactiveTazer     = bot:GetAbilityByName('techies_reactive_tazer')
local ReactiveTazerStop = bot:GetAbilityByName('techies_reactive_tazer_stop')
local BlastOff          = bot:GetAbilityByName('techies_suicide')
local MineFieldSign     = bot:GetAbilityByName('techies_minefield_sign')
local ProximityMines    = bot:GetAbilityByName('techies_land_mines')

local StickyBombDesire, StickyBombLocation
local ReactiveTazerDesire, ReactiveTazerTarget
-- local ReactiveTazerStopDesire
local BlastOffDesire, BlastOffLocation
local MineFieldSignDesire, MineFieldSignLocation
local ProximityMinesDesire, ProximityMinesLocation

local MineCooldownTime = 0

local ComboDesire, ComboLocation, Flag

local botTarget, nBlastOffDamage, nPMineDamage, nPMineTotalDmg, nComboDmg

local IsSuitableToPlaceMine
local IsEnemyCloserToWardLocation
local CanDoCombo1

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	StickyBomb = bot:GetAbilityByName('techies_sticky_bomb')
	ReactiveTazer = bot:GetAbilityByName('techies_reactive_tazer')
	ReactiveTazerStop = bot:GetAbilityByName('techies_reactive_tazer_stop')
	BlastOff = bot:GetAbilityByName('techies_suicide')
	MineFieldSign = bot:GetAbilityByName('techies_minefield_sign')
	ProximityMines = bot:GetAbilityByName('techies_land_mines')

    botTarget = J.GetProperTarget(bot)

    nBlastOffDamage = (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetSpecialValueInt('damage') or 0)
    nPMineDamage = (ProximityMines ~= nil and not ProximityMines:IsNull() and ProximityMines:GetSpecialValueInt('damage') or 0)
    nPMineTotalDmg = nPMineDamage * 2 -- ProximityMines:GetCurrentCharges()
    nComboDmg = nBlastOffDamage + nPMineTotalDmg

    ComboDesire, ComboLocation, Flag = X.ConsiderCombo()
    if ComboDesire > 0
    then
        bot:Action_ClearActions(false)
        local nCastPoint = (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetCastPoint() or 0)
        local nLeapDuration = (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetSpecialValueFloat('duration') or 0)

        if Flag == 1
        then
            if J.CheckBitfieldFlag((ReactiveTazer ~= nil and not ReactiveTazer:IsNull() and ReactiveTazer:GetBehavior() or 0), ABILITY_BEHAVIOR_UNIT_TARGET)
            then
                bot:ActionQueue_UseAbilityOnEntity(ReactiveTazer, bot)
            else
                bot:ActionQueue_UseAbility(ReactiveTazer)
            end

            bot:ActionQueue_Delay(0.6)
            bot:ActionQueue_UseAbilityOnLocation(BlastOff, ComboLocation)
            bot:ActionQueue_Delay(nCastPoint + nLeapDuration)
            if (ReactiveTazerStop ~= nil and not ReactiveTazerStop:IsNull() and not ReactiveTazerStop:IsHidden())
            then
                bot:ActionQueue_UseAbility(ReactiveTazerStop)
            end
        end

        return
    end

    StickyBombDesire, StickyBombLocation = X.ConsiderStickyBomb()
    if StickyBombDesire > 0
    then
        bot:Action_UseAbilityOnLocation(StickyBomb, StickyBombLocation)
        return
    end

    ReactiveTazerDesire, ReactiveTazerTarget = X.ConsiderReactiveTazer()
    if ReactiveTazerDesire > 0
    then
        if J.CheckBitfieldFlag((ReactiveTazer ~= nil and not ReactiveTazer:IsNull() and ReactiveTazer:GetBehavior() or 0), ABILITY_BEHAVIOR_UNIT_TARGET)
        then
            bot:Action_UseAbilityOnEntity(ReactiveTazer, ReactiveTazerTarget or bot)
        else
            bot:Action_UseAbility(ReactiveTazer)
        end

        return
    end

    BlastOffDesire, BlastOffLocation = X.ConsiderBlastOff()
    if BlastOffDesire > 0
    then
        bot:Action_UseAbilityOnLocation(BlastOff, BlastOffLocation)
        return
    end

    ProximityMinesDesire, ProximityMinesLocation = X.ConsiderProximityMines()
    if ProximityMinesDesire > 0
    then
        bot:Action_UseAbilityOnLocation(ProximityMines, ProximityMinesLocation)
        MineCooldownTime = DotaTime()
        return
    end

    MineFieldSignDesire, MineFieldSignLocation = X.ConsiderMineFieldSign()
    if MineFieldSignDesire > 0
    then
        bot:Action_UseAbilityOnLocation(MineFieldSign, MineFieldSignLocation)
        return
    end
end

function X.ConsiderStickyBomb()
    if not J.CanCastAbility(StickyBomb)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nCastRange = J.GetProperCastRange(false, bot, StickyBomb:GetCastRange())
    local nDamage = StickyBomb:GetSpecialValueInt('damage')
    local nSpeed = StickyBomb:GetSpecialValueInt('speed')
    local nAcceleration = StickyBomb:GetSpecialValueInt('acceleration')
    local nAbilityLevel = StickyBomb:GetLevel()

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local eta = J.GetETAWithAcceleration(GetUnitToUnitDistance(bot, enemyHero), nSpeed, nAcceleration)
            if J.IsChasingTarget(bot, enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(eta)
            else
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

        for _, enemyHero in pairs(nAllyInRangeEnemy)
        do
            if J.IsValidHero(allyHero)
            and J.IsRetreating(allyHero)
            and allyHero:WasRecentlyDamagedByAnyHero(1.5)
            and not allyHero:IsIllusion()
            then
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, nCastRange)
                and J.IsChasingTarget(enemyHero, allyHero)
                and not J.IsDisabled(enemyHero)
                and not J.IsTaunted(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    local eta = J.GetETAWithAcceleration(GetUnitToUnitDistance(bot, enemyHero), nSpeed, nAcceleration)
                    if J.IsChasingTarget(enemyHero, allyHero)
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(eta)
                    else
                        return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                    end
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
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                local eta = J.GetETAWithAcceleration(GetUnitToUnitDistance(bot, botTarget), nSpeed, nAcceleration)
                if J.IsChasingTarget(bot, botTarget)
                then
                    return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(eta)
                else
                    return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
                end
            end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    return BOT_ACTION_DESIRE_HIGH, (bot:GetLocation() + enemyHero:GetLocation()) / 2
                end
            end
        end
	end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and nAbilityLevel >= 3
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1000))
	then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
        and J.GetMP(bot) > 0.5
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end
	end

    if J.IsFarming(bot) and J.GetManaAfter(StickyBomb:GetManaCost()) > 0.3
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        if nNeutralCreeps ~= nil
        then
            if #nNeutralCreeps >= 2
            or (#nNeutralCreeps >= 1 and J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep())
            then
                return BOT_ACTION_DESIRE_HIGH, nNeutralCreeps[1]:GetLocation()
            end
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil
        then
            if #nEnemyLaneCreeps >= 3
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
            end
        end
    end

    if J.IsLaning(bot)
	then
        local creepList = {}
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(math.min(nCastRange, 1600), true)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, math.min(nCastRange, 1600), true, BOT_MODE_NONE)

        local nAlliedBuildings = GetUnitList(UNIT_LIST_ALLIED_BUILDINGS)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and nAlliedBuildings ~= nil
            then
                for _, tower in pairs(nAlliedBuildings)
                do
                    if J.IsValidBuilding(tower)
                    and tower:IsTower()
                    and GetUnitToUnitDistance(enemyHero, tower) <= 600
                    and tower:GetAttackTarget() == enemyHero
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                    end
                end
            end
        end

        if nEnemyLaneCreeps ~= nil
        then
            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and creep:GetHealth() <= nDamage
                then
                    if J.IsCore(bot)
                    and J.GetMP(bot) > 0.35
                    and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                    end
                    table.insert(creepList, creep)
                end
            end
        end

        if #creepList >= 2
        and J.GetMP(bot) > 0.35
        and J.CanBeAttacked(creepList[1])
        and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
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

    local creepList = {}
    local nCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
    for _, creep in pairs(nCreeps)
    do
        if J.IsValid(creep)
        and creep:GetHealth() <= nDamage
        then
            table.insert(creepList, creep)
        end
    end

    if #creepList >= 3
    and J.CanBeAttacked(creepList[1])
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
    then
        return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderReactiveTazer()
    if not J.CanCastAbility(ReactiveTazer)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nRadius = ReactiveTazer:GetSpecialValueInt('explosion_radius')
    if nRadius == nil or nRadius <= 0 then nRadius = 400 end

    if J.CheckBitfieldFlag(ReactiveTazer:GetBehavior(), ABILITY_BEHAVIOR_UNIT_TARGET)
    then
        local nCastRange = J.GetProperCastRange(false, bot, ReactiveTazer:GetCastRange())
        local nAllyHeroes = J.GetNearbyHeroes(bot, math.min(nCastRange, 1600), false, BOT_MODE_NONE)
        local hBestAlly = nil
        local nBestScore = 0

        if nAllyHeroes ~= nil
        then
            for _, allyHero in pairs(nAllyHeroes)
            do
                if allyHero ~= bot
                and J.IsValidHero(allyHero)
                and not allyHero:IsIllusion()
                and not allyHero:HasModifier('modifier_techies_reactive_tazer')
                and (J.IsRetreating(allyHero) or allyHero:WasRecentlyDamagedByAnyHero(2.0))
                then
                    local nNearbyEnemies = J.GetNearbyHeroes(allyHero, nRadius + 150, true, BOT_MODE_NONE)
                    local bThreatened = false
                    if nNearbyEnemies ~= nil
                    then
                        for _, enemyHero in pairs(nNearbyEnemies)
                        do
                            if J.IsValidHero(enemyHero)
                            and not J.IsSuspiciousIllusion(enemyHero)
                            and not J.IsDisabled(enemyHero)
                            and (enemyHero:GetAttackTarget() == allyHero
                                or J.IsChasingTarget(enemyHero, allyHero)
                                or GetUnitToUnitDistance(enemyHero, allyHero) <= nRadius)
                            then
                                bThreatened = true
                                break
                            end
                        end
                    end

                    if bThreatened
                    then
                        local nScore = (1 - J.GetHP(allyHero)) + (J.IsCore(allyHero) and 1.0 or 0.0)
                        if nScore > nBestScore
                        then
                            nBestScore = nScore
                            hBestAlly = allyHero
                        end
                    end
                end
            end
        end

        if hBestAlly ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, hBestAlly
        end
    end

    if J.IsGoingOnSomeone(bot)
    and not CanDoCombo1()
	then
		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                return BOT_ACTION_DESIRE_HIGH, bot
            end
		end
	end

    if J.IsRetreating(bot)
    and bot:GetActiveModeDesire() > BOT_ACTION_DESIRE_HIGH
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(1.5))
                then
                    return BOT_ACTION_DESIRE_HIGH, bot
                end
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderBlastOff()
    if not J.CanCastAbility(BlastOff)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, BlastOff:GetCastRange())
	local nCastPoint = BlastOff:GetCastPoint()
    local nRadius = BlastOff:GetSpecialValueInt('radius')
    local nLeapDuration = BlastOff:GetSpecialValueFloat('duration')

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                if enemyHero:IsChanneling()
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end
        end
    end

	if J.IsInTeamFight(bot, 1200)
    and not CanDoCombo1()
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius * 0.8)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
        and not J.IsLocationInChrono(J.GetCenterOfUnits(nInRangeEnemy))
        then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
		end
	end

	if J.IsGoingOnSomeone(bot)
    and not CanDoCombo1()
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                local flag = false
                local eta = nCastPoint + nLeapDuration
                local bEnemyTowerNearby = false

                if J.IsInLaningPhase()
                then
                    local nEnemyBuildings = GetUnitList(UNIT_LIST_ENEMY_BUILDINGS)
                    if nEnemyBuildings ~= nil
                    then
                        for _, tower in pairs(nEnemyBuildings)
                        do
                            if J.IsValidBuilding(tower)
                            and tower:IsTower()
                            and GetUnitToUnitDistance(botTarget, tower) <= 700
                            then
                                bEnemyTowerNearby = true
                                break
                            end
                        end
                    end
                end

                if J.IsChasingTarget(bot, botTarget)
                then
                    if bEnemyTowerNearby
                    then
                        flag = true
                    end

                    if not flag
                    then
                        return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(eta)
                    end
                else
                    if bEnemyTowerNearby
                    then
                        flag = true
                    end

                    if not flag
                    then
                        nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), nRadius)
                        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                        then
                            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
                        else
                            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
                        end
                    end
                end
            end
		end
	end

    if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    if J.GetHP(bot) < 0.5
                    and J.CanCastOnNonMagicImmune(enemyHero)
                    and bot:GetHealth() < J.GetTotalEstimatedDamageToTarget(nInRangeEnemy, bot)
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                    else
                        return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetTeamFountain(), nCastRange)
                    end
                end
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderMineFieldSign()
    if (ProximityMines == nil or ProximityMines:IsNull() or not ProximityMines:IsTrained())
    or not J.CanCastAbility(MineFieldSign)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nRadius = MineFieldSign:GetSpecialValueInt('aura_radius')
    local nSpots = TU.GetAvailableSpot()
    local MineLocation, MineLocationDistance = TU.GetClosestSpot(bot, nSpots)

    if MineLocation ~= nil
    and GetUnitToLocationDistance(bot, MineLocation) <= bot:GetCurrentVisionRange()
    and not IsEnemyCloserToWardLocation(MineLocation, MineLocationDistance)
    then
        -- Try 50 times
        for i = 0, 50
        do
            local loc = J.GetRandomLocationWithinDist(MineLocation, 0, nRadius * 3 + 100)
            if IsLocationPassable(loc)
            then
                local nMineList = J.GetTechiesMinesInLoc(loc, nRadius)
                if #nMineList >= 3
                then
                    return BOT_ACTION_DESIRE_HIGH, loc
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderProximityMines()
    if not J.CanCastAbility(ProximityMines)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, ProximityMines:GetCastRange())
    local nAffectRange = 400
    local nPManaCost = ProximityMines:GetManaCost()

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange + nAffectRange)
        -- and J.IsAttacking(bot)
        and not J.IsChasingTarget(bot, botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if J.CanKillTarget( botTarget, nPMineTotalDmg, DAMAGE_TYPE_MAGICAL )
                or (nInRangeAlly ~= nil and nInRangeEnemy ~= nil and #nInRangeAlly >= #nInRangeEnemy)
            then
                nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), TU.nMinMineDistance)
                if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                then
                    local desire, loc = TU.GetGoodPlaceForMiningNear(J.GetCenterOfUnits(nInRangeEnemy))
                    if desire > 0
                    then
                        return BOT_ACTION_DESIRE_HIGH, loc
                    end
                else
                    local desire, loc = TU.GetGoodPlaceForMiningNear(botTarget:GetLocation())
                    if desire > 0
                    then
                        return BOT_ACTION_DESIRE_HIGH, loc
                    end
                end
            end
		end
	end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange + nAffectRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.GetManaAfter(nPManaCost) > 0.5
        and not J.IsRetreating(bot)
        and J.GetHP(bot) > J.GetHP(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)
            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil and #nInRangeAlly >= #nInRangeEnemy then
                local loc = enemyHero:GetExtrapolatedLocation(0.5)
                if GetUnitToLocationDistance(bot, loc) < nCastRange + 100 then
                    return BOT_ACTION_DESIRE_HIGH, loc
                end
                loc = J.Utils.GetOffsetLocationTowardsTargetLocation(bot:GetLocation(), enemyHero:GetLocation(), nCastRange)
                if GetUnitToLocationDistance(bot, loc) < nCastRange + 100 then
                    return BOT_ACTION_DESIRE_HIGH, loc
                end
            end
        end
    end

	if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1000, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(1))
                and J.CanKillTarget(enemyHero, nPMineDamage, DAMAGE_TYPE_MAGICAL)
                then
                    local loc = (bot:GetLocation() + enemyHero:GetLocation()) / 2
                    if GetUnitToLocationDistance(bot, loc) <= nCastRange
                    then
                        return BOT_ACTION_DESIRE_HIGH, loc
                    else
                        return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
                    end
                end
            end
        end
	end

	if J.IsPushing(bot)
	then
		local nEnemyTowers = bot:GetNearbyTowers(1200, true)
		if nEnemyTowers ~= nil and #nEnemyTowers >= 1
        and J.IsValidBuilding(nEnemyTowers[1])
        and J.CanBeAttacked(nEnemyTowers[1])
        then
            local nInRangeAlly = J.GetAlliesNearLoc(nEnemyTowers[1]:GetLocation(), bot:GetAttackRange())
            local nInRangeEnemy = J.GetEnemiesNearLoc(nEnemyTowers[1]:GetLocation(), 1600)

            if nInRangeAlly ~= nil and #nInRangeAlly >= 1
            and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
            then
                return BOT_ACTION_DESIRE_HIGH, nEnemyTowers[1]:GetLocation() + RandomVector(200)
            end
		end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nAffectRange)
        and J.IsAttacking(bot)
        and not TU.IsOtherMinesClose(botTarget:GetLocation())
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        and not TU.IsOtherMinesClose(botTarget:GetLocation())
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsFarming(bot)
    and J.GetManaAfter(nPManaCost) > 0.3
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nAffectRange)
        if nNeutralCreeps ~= nil
        then
            if (#nNeutralCreeps > 1
                or (#nNeutralCreeps >= 1 and J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep()))
            and J.IsValid(nNeutralCreeps[1])
            and J.CanBeAttacked(nNeutralCreeps[1])
            and not TU.IsOtherMinesClose(nNeutralCreeps[1]:GetLocation())
            then
                return BOT_ACTION_DESIRE_HIGH, nNeutralCreeps[1]:GetLocation()
            end
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nAffectRange, true)
        if nEnemyLaneCreeps ~= nil
        then
            if #nEnemyLaneCreeps > 1
            and J.IsValid(nEnemyLaneCreeps[1])
            and J.CanBeAttacked(nEnemyLaneCreeps[1])
            and not TU.IsOtherMinesClose(nEnemyLaneCreeps[1]:GetLocation())
            then
                return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[1]:GetLocation()
            end
        end
    end

    -- General Mines
    local nManaCost = (ReactiveTazer ~= nil and not ReactiveTazer:IsNull() and ReactiveTazer:GetManaCost() or 0) + (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetManaCost() or 0)

    if DotaTime() > MineCooldownTime + 1.5
    and J.GetManaAfter(nManaCost) * bot:GetMana() > ProximityMines:GetManaCost() * 2
    and IsSuitableToPlaceMine()
    then
		local nSpots = TU.GetAvailableSpot()
		local MineLocation, MineLocationDistance = TU.GetClosestSpot(bot, nSpots)

		if MineLocation ~= nil
        and GetUnitToLocationDistance(bot, MineLocation) <= 2000
		and not IsEnemyCloserToWardLocation(MineLocation, MineLocationDistance)
		then
            for i = 0, 10
            do
                local loc = J.GetRandomLocationWithinDist(MineLocation, 0, TU.nMinMineDistance * 3 + 100)
                if IsLocationPassable(loc)
                and not TU.IsOtherMinesClose(loc)
                then
                    local nMineList = J.GetTechiesMinesInLoc(loc, TU.nMinMineDistance * 3 + 100) --☠️, fine..
                    if #nMineList < 3
                    then
                        return BOT_ACTION_DESIRE_HIGH, loc
                    end
                end
            end
		end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

-- Helper Funcs
function IsSuitableToPlaceMine()
	local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), 2000)

	local nMode = bot:GetActiveMode()
    local nTeamFightLocation = J.GetTeamFightLocation(bot)

	if (nMode == BOT_MODE_RETREAT
		and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_HIGH)
    or (nMode == BOT_MODE_RUNE and DotaTime() > 0)
    or nMode == BOT_MODE_DEFEND_ALLY
    or J.IsGoingOnSomeone(bot) and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE
    or J.IsPushing(bot) and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE
	or J.IsDefending(bot)
    or J.IsDoingRoshan(bot)
    or J.IsDoingTormentor(bot)
    or bot:GetLevel() <= 6
    or nTeamFightLocation ~= nil
	or nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
	then
		return false
	end

	return true
end

function IsEnemyCloserToWardLocation(wardLoc, botDist)
	for _, id in pairs(GetTeamPlayers(GetOpposingTeam()))
	do
		local info = GetHeroLastSeenInfo(id)

		if info ~= nil
		then
			local dInfo = info[1]

			if dInfo ~= nil
			and dInfo.time_since_seen < 5
			and J.GetDistance(dInfo.location, wardLoc) <  botDist
			then
				return true
			end
		end
	end

	return false
end

-- Combos
function X.ConsiderCombo()
    local ComboFlag = 0

    if CanDoCombo1()
    then
        ComboFlag = 1
    end

    if ComboFlag > 0
    then
        local nCastRange = J.GetProperCastRange(false, bot, (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetCastRange() or 0))
        local nCastPoint = (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetCastPoint() or 0)
        local nRadius = (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetSpecialValueInt('radius') or 0)
        local nLeapDuration = (BlastOff ~= nil and not BlastOff:IsNull() and BlastOff:GetSpecialValueFloat('duration') or 0)

        if J.IsInTeamFight(bot, 1200)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

            if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
            and (J.IsValidHero(nInRangeEnemy[1]) and not nInRangeEnemy[1]:IsMagicImmune()
                or J.IsValidHero(nInRangeEnemy[2]) and not nInRangeEnemy[2]:IsMagicImmune())
            and not J.IsLocationInChrono(J.GetCenterOfUnits(nInRangeEnemy))
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy), ComboFlag
            end
        end

        if J.IsGoingOnSomeone(bot)
        then
            if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(bot, botTarget, nCastRange)
            and not J.IsSuspiciousIllusion(botTarget)
            and not botTarget:IsMagicImmune()
            and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
                local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
                and #nInRangeAlly >= #nInRangeEnemy
                then
                    local eta = nCastPoint + nLeapDuration
                    if J.IsChasingTarget(bot, botTarget) or J.CanKillTarget( botTarget, nComboDmg, DAMAGE_TYPE_MAGICAL )
                    then
                        return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(eta), ComboFlag
                    else
                        nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), nRadius)
                        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                        then
                            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy), ComboFlag
                        else
                            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation(), ComboFlag
                        end
                    end
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0, 0
end

function CanDoCombo1()
    if J.CanCastAbility(ReactiveTazer)
    and J.CanCastAbility(BlastOff)
    then
        local nManaCost = ReactiveTazer:GetManaCost()
                        + BlastOff:GetManaCost()

        if bot:GetMana() >= nManaCost
        and J.GetHP(bot) > 0.35
        then
            return true
        end
    end

    return false
end

return X