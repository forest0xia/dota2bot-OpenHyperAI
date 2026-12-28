local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						{--pos2
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {10, 0},
                            ['t10'] = {0, 10},
                        },
                        {--pos1,3
                            ['t25'] = {0, 10},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {--pos4,5
                            ['t25'] = {10, 0},
                            ['t20'] = {10, 0},
                            ['t15'] = {10, 0},
                            ['t10'] = {0, 10},
                        }
}

local tAllAbilityBuildList = {
						{1,2,2,3,1,6,1,1,2,2,6,3,3,3,6},--pos2
                        {1,2,2,3,2,6,2,3,3,3,6,1,1,1,6},--pos1,3
                        {1,2,2,3,1,6,1,1,2,2,3,6,3,3,6},--pos4,5
}

local nAbilityBuildList = tAllAbilityBuildList[2]
if sRole == 'pos_1' then nAbilityBuildList = tAllAbilityBuildList[2] end
if sRole == 'pos_2' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_3' then nAbilityBuildList = tAllAbilityBuildList[2] end
if sRole == 'pos_4' then nAbilityBuildList = tAllAbilityBuildList[3] end
if sRole == 'pos_5' then nAbilityBuildList = tAllAbilityBuildList[3] end

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2])
if sRole == 'pos_1' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end
if sRole == 'pos_2' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_3' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end
if sRole == 'pos_4' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[3]) end
if sRole == 'pos_5' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[3]) end

local sUtility = {"item_lotus_orb", "item_crimson_guard", "item_heart"}
local nUtility = sUtility[RandomInt(1, #sUtility)]

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",

    "item_bracer",
    "item_bottle",
    "item_magic_wand",
    "item_boots",
    "item_kaya_and_sange",--
    "item_ultimate_scepter",
    "item_pipe",--
    "item_travel_boots",
    "item_bloodstone",--
    "item_black_king_bar",--
    "item_ultimate_scepter_2",
    "item_shivas_guard",--
    "item_moon_shard",
    "item_travel_boots_2",--
    "item_aghanims_shard",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_boots",
    "item_phase_boots",
    "item_pipe",--
    "item_ultimate_scepter",
    "item_blink",
    "item_shivas_guard",--
    nUtility,--
    "item_ultimate_scepter_2",
    "item_black_king_bar",--
    "item_travel_boots",
    "item_overwhelming_blink",--
    "item_moon_shard",
    "item_travel_boots_2",--
    "item_aghanims_shard",
}

-- [Improvement #10] Pos 4 item build: rod_of_atos early for root -> hook setup
sRoleItemsBuyList['pos_4'] = {
	"item_blood_grenade",
	"item_tango",
	"item_double_branches",
	"item_tranquil_boots",
	"item_magic_wand",
	"item_rod_of_atos",
	"item_blink",
	"item_aghanims_shard",
	"item_boots_of_bearing",--
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_lotus_orb",--
	"item_ultimate_scepter_2",
	"item_gungir",--
	"item_overwhelming_blink",--
	"item_black_king_bar",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_flask",
    "item_enchanted_mango",
    "item_wind_lace",
    "item_blood_grenade",

    "item_magic_wand",
    "item_arcane_boots",
    "item_pipe",--
    "item_blink",
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_lotus_orb",--
    "item_overwhelming_blink",--
    "item_wind_waker",--
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",

    "item_bracer",
    "item_magic_wand",
    "item_bracer",
    "item_boots",
    "item_kaya_and_sange",--
    "item_ultimate_scepter",
    "item_pipe",--
    "item_travel_boots",
    "item_bloodstone",--
    "item_black_king_bar",--
    "item_ultimate_scepter_2",
    "item_shivas_guard",--
    "item_moon_shard",
    "item_travel_boots_2",--
    "item_aghanims_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_ultimate_scepter", "item_bracer",
	"item_pipe", "item_bottle",
	"item_shivas_guard", "item_magic_wand",
	"item_travel_boots", "item_phase_boots",
	"item_guardian_greaves", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

-- [Improvement #7] Priority hook targets: squishy backliners
local tPriorityHookTargets = {
    ['npc_dota_hero_sniper']            = true,
    ['npc_dota_hero_drow_ranger']       = true,
    ['npc_dota_hero_templar_assassin']  = true,
    ['npc_dota_hero_nevermore']         = true,
    ['npc_dota_hero_zuus']              = true,
    ['npc_dota_hero_lina']              = true,
    ['npc_dota_hero_silencer']          = true,
    ['npc_dota_hero_arc_warden']        = true,
}

local MeatHookDesire, MeatHookLocation
local RotDesire
local MeatShieldDesire
local DismemberDesire, DismemberTarget
local dismemberChannelTarget = nil
local dismemberChannelIsAlly = false
local dismemberChannelStartTime = nil

function X.SkillsComplement()
    local Eject = bot:GetAbilityByName('pudge_eject')
    local bSwallowingAlly = (Eject ~= nil and not Eject:IsNull() and not Eject:IsHidden())

    -- Early-cancel controller for Dismember (R) channel:
    -- Only act when actively channeling pudge_dismember (never cancel TP scrolls or Meteor Hammer).
    if bot:IsAlive() and not bot:IsStunned() and not bot:IsHexed() and bot:IsChanneling() then
        local activeAb = bot:GetCurrentActiveAbility()
        if activeAb ~= nil and not activeAb:IsNull() and activeAb:GetName() == 'pudge_dismember' then
            if dismemberChannelStartTime == nil then
                dismemberChannelStartTime = DotaTime()
            end
            local curHP = J.GetHP(bot)
            if dismemberChannelIsAlly then
                local bAllyDone = false
                local bAllyAlive = (dismemberChannelTarget ~= nil and not dismemberChannelTarget:IsNull() and dismemberChannelTarget:IsAlive())
                if not bAllyAlive then
                    bAllyDone = true
                else
                    local nEnemiesNearBot = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
                    if J.GetHP(dismemberChannelTarget) > 0.75 and #nEnemiesNearBot == 0 then
                        bAllyDone = true
                    elseif curHP < 0.20 and bot:WasRecentlyDamagedByAnyHero(1.0) then
                        bAllyDone = true
                    end
                end
                if bAllyDone then
                    dismemberChannelTarget = nil
                    dismemberChannelIsAlly = false
                    dismemberChannelStartTime = nil
                    bot:Action_ClearActions(true)
                    return
                end
            else
                local bTargetInvalid = false
                if dismemberChannelTarget ~= nil then
                    if dismemberChannelTarget:IsNull()
                    or not dismemberChannelTarget:IsAlive()
                    or dismemberChannelTarget:IsInvulnerable()
                    then
                        bTargetInvalid = true
                    end
                end
                local nEnemiesNearBot = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
                local bLethalThreat = (DotaTime() - dismemberChannelStartTime >= 0.5)
                    and curHP < 0.12
                    and bot:WasRecentlyDamagedByAnyHero(1.0)
                    and nEnemiesNearBot ~= nil and #nEnemiesNearBot >= 2
                    and (bTargetInvalid or dismemberChannelTarget == nil or J.GetHP(dismemberChannelTarget) > 0.35)
                if bTargetInvalid or bLethalThreat then
                    dismemberChannelTarget = nil
                    dismemberChannelIsAlly = false
                    dismemberChannelStartTime = nil
                    bot:Action_ClearActions(true)
                    return
                end
            end
        end
    elseif not bot:IsChanneling() and not bot:IsUsingAbility() and not bot:IsCastingAbility() and not J.HasQueuedAction(bot) and not bSwallowingAlly then
        dismemberChannelTarget = nil
        dismemberChannelIsAlly = false
        dismemberChannelStartTime = nil
    end

    if J.CanNotUseAbility(bot) then return end

    -- Release Shard-swallowed ally via pudge_eject once safe or if Pudge is critically low
    if bSwallowingAlly and J.CanCastAbility(Eject) then
        local curHP = J.GetHP(bot)
        local nEnemiesNearBot = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
        local bAllyAlive = (dismemberChannelTarget ~= nil and not dismemberChannelTarget:IsNull() and dismemberChannelTarget:IsAlive())
        local bAllySafe = (not bAllyAlive or J.GetHP(dismemberChannelTarget) > 0.75) and #nEnemiesNearBot == 0
        if bAllySafe or (curHP < 0.15 and bot:WasRecentlyDamagedByAnyHero(1.0)) then
            dismemberChannelTarget = nil
            dismemberChannelIsAlly = false
            dismemberChannelStartTime = nil
            bot:Action_UseAbility(Eject)
            return
        end
    end

    -- [Improvement #8] Re-fetch ability handles each tick
    local MeatHook   = bot:GetAbilityByName('pudge_meat_hook')
    local Rot        = bot:GetAbilityByName('pudge_rot')
    local MeatShield = bot:GetAbilityByName('pudge_flesh_heap')
    local Dismember  = bot:GetAbilityByName('pudge_dismember')

    -- [Improvement #9] Cache per-tick variables
    local botTarget = J.GetProperTarget(bot)
    local botHP = J.GetHP(bot)
    local nRotRadius = (Rot ~= nil and not Rot:IsNull() and Rot:GetSpecialValueInt('rot_radius') or 0)
    local nEnemyHeroesNearRot = J.GetNearbyHeroes(bot, nRotRadius + 50, true, BOT_MODE_NONE)

    MeatHookDesire, MeatHookLocation = X.ConsiderMeatHook(MeatHook, MeatShield, Dismember, botTarget, botHP, nEnemyHeroesNearRot)
    if MeatHookDesire > 0
    then
        bot:Action_UseAbilityOnLocation(MeatHook, MeatHookLocation)
        return
    end

    RotDesire = X.ConsiderRot(Rot, botTarget, botHP, nRotRadius, nEnemyHeroesNearRot)
    if RotDesire > 0
    then
        bot:Action_UseAbility(Rot)
        return
    end

    MeatShieldDesire = X.ConsiderMeatShield(MeatShield)
    if MeatShieldDesire > 0
    then
        bot:Action_UseAbility(MeatShield)
        return
    end

    DismemberDesire, DismemberTarget = X.ConsiderDismember(Dismember, botTarget, botHP, nEnemyHeroesNearRot)
    if DismemberDesire > 0
    then
        local bIsAllyTarget = J.IsValidHero(DismemberTarget) and DismemberTarget:GetTeam() == bot:GetTeam()
        dismemberChannelTarget = DismemberTarget
        dismemberChannelIsAlly = bIsAllyTarget
        dismemberChannelStartTime = nil
        -- [Fix #1] Use ActionQueue to properly sequence Rot -> Flesh Heap -> Dismember
        bot:Action_ClearActions(false)
        if not bIsAllyTarget and botHP > 0.3 and J.CanCastAbility(Rot) and not Rot:GetToggleState() then
            bot:ActionQueue_UseAbility(Rot)
        end
        if J.CanCastAbility(MeatShield) then
            bot:ActionQueue_UseAbility(MeatShield)
        end
        bot:ActionQueue_UseAbilityOnEntity(Dismember, DismemberTarget)
        return
    end
end

function X.ConsiderMeatHook(MeatHook, MeatShield, Dismember, botTarget, botHP, nEnemyHeroesNearRot)
    if not J.CanCastAbility(MeatHook)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, MeatHook:GetCastRange())
    local nCastPoint = MeatHook:GetCastPoint()
	local nRadius = MeatHook:GetSpecialValueInt('hook_width')
	local nSpeed = MeatHook:GetSpecialValueInt('hook_speed')
	local nDamage = MeatHook:GetSpecialValueInt('damage')
	local nManaCost = MeatHook:GetManaCost()

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            -- Channeling interrupt hook (existing)
            if enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero)
            then
                if not J.IsUnitBetweenMeAndLocation(bot, enemyHero, enemyHero:GetLocation(), nRadius)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end

            -- [Improvement #3] Hook TP-cancel: interrupt teleporting enemies
            if enemyHero:HasModifier('modifier_teleporting')
            then
                local fModifierTime = J.GetModifierTime(enemyHero, 'modifier_teleporting')
                local fHookTravelTime = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint

                if fModifierTime > fHookTravelTime
                and not J.IsUnitBetweenMeAndLocation(bot, enemyHero, enemyHero:GetLocation(), nRadius)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end

            -- Kill hook (existing)
            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PURE)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local eta = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                local targetLoc = J.GetCorrectLoc(enemyHero, eta)

                if not J.IsUnitBetweenMeAndLocation(bot, enemyHero, targetLoc, nRadius)
                and not J.IsLocationInChrono(targetLoc)
                and not J.IsLocationInBlackHole(targetLoc)
                then
                    return BOT_ACTION_DESIRE_HIGH, targetLoc
                end
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local strongestTarget = J.GetStrongestUnit(nCastRange, bot, true, true, 5)

        -- [Improvement #7] Priority hook targets: squishy backliners
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and #nInRangeAlly >= #nTargetInRangeAlly
                and tPriorityHookTargets[enemyHero:GetUnitName()]
                then
                    local eta = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                    local targetLoc = J.GetCorrectLoc(enemyHero, eta)

                    if not J.IsUnitBetweenMeAndLocation(bot, enemyHero, targetLoc, nRadius)
                    and not J.IsLocationInChrono(targetLoc)
                    and not J.IsLocationInBlackHole(targetLoc)
                    then
                        return BOT_ACTION_DESIRE_HIGH, targetLoc
                    end
                end
            end
        end

		if J.IsValidTarget(strongestTarget)
		and not J.IsSuspiciousIllusion(strongestTarget)
        and not strongestTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(strongestTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                local eta = (GetUnitToUnitDistance(bot, strongestTarget) / nSpeed) + nCastPoint
                local targetLoc = J.GetCorrectLoc(strongestTarget, eta)

                if not J.IsUnitBetweenMeAndLocation(bot, strongestTarget, targetLoc, nRadius)
                and not J.IsLocationInChrono(targetLoc)
                and not J.IsLocationInBlackHole(targetLoc)
                then
                    return BOT_ACTION_DESIRE_HIGH, targetLoc
                end
            end
		end
	end

    -- [Improvement #4] Mana reservation: don't hook when mana needed for kill combo (non-combat)
    if J.IsLaning(bot)
	then
        local fManaThreshold = J.GetManaThreshold(bot, nManaCost, {MeatShield, Dismember})

        if J.GetMP(bot) < fManaThreshold
        then
            -- Still allow kill hooks even when low mana
            -- but skip laning harassment hooks below
        else
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if  J.IsValid(creep)
                and not J.IsRunning(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('ranged', creep))
                and creep:GetHealth() <= nDamage
                then
                    local nCreepInRangeHero = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

                    if  ((J.IsValid(nCreepInRangeHero[1])
                        and GetUnitToUnitDistance(nCreepInRangeHero[1], creep) < 500)
                            or not J.IsInRange(bot, creep, bot:GetAttackRange() + 25))
                    and not J.IsUnitBetweenMeAndLocation(bot, creep, creep:GetLocation(), nRadius)
                    and (J.IsCore(bot) or (not J.IsCore(bot) and not J.IsThereNonSelfCoreNearby(1200)))
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                    end
                end
            end

            local nInRangeTower = bot:GetNearbyTowers(700, false)
            local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

            if J.IsValidBuilding(nInRangeTower[1])
            and J.IsValidHero(nInRangeEnemy[1])
            and J.IsInRange(bot, nInRangeTower[1], 500)
            then
                local towerTarget = nInRangeTower[1]:GetAttackTarget()

                if towerTarget == nil
                then
                    for _, enemyHero in pairs(nInRangeEnemy)
                    do
                        if  J.IsValidHero(enemyHero)
                        and not J.IsSuspiciousIllusion(enemyHero)
                        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                        and not enemyHero:HasModifier('modifier_abaddon_aphotic_shield')
                        then
                            local eta = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                            local targetLoc = J.GetCorrectLoc(enemyHero, eta)

                            if not J.IsUnitBetweenMeAndLocation(bot, enemyHero, targetLoc, nRadius)
                            then
                                return BOT_ACTION_DESIRE_HIGH, targetLoc
                            end
                        end
                    end
                end
            end
        end
	end

    if J.IsFarming(bot)
    then
        local fManaThreshold = J.GetManaThreshold(bot, nManaCost, {MeatShield, Dismember})
        if J.GetMP(bot) > math.max(fManaThreshold, 0.35)
        and #nEnemyHeroes == 0
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(math.min(nCastRange, 1000))
            if nNeutralCreeps ~= nil
            then
                local bestCreep = nil
                local bestHP = 0
                for _, creep in pairs(nNeutralCreeps)
                do
                    if  J.IsValid(creep)
                    and J.CanBeAttacked(creep)
                    and not J.IsRunning(creep)
                    and creep:GetHealth() >= 500
                    and creep:GetHealth() > bestHP
                    and not J.IsUnitBetweenMeAndLocation(bot, creep, creep:GetLocation(), nRadius)
                    then
                        bestCreep = creep
                        bestHP = creep:GetHealth()
                    end
                end

                if bestCreep ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, bestCreep:GetLocation()
                end
            end
        end
    end

    -- [Fix #2] Ally save hook: validate allyHero first and use non-bot-safe J.GetNearbyHeroes
    local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        if  J.IsValidHero(allyHero)
        and allyHero ~= bot
        and not allyHero:IsIllusion()
        then
            if  (allyHero:HasModifier('modifier_enigma_black_hole_pull')
                or allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze'))
            and not J.IsUnitBetweenMeAndLocation(bot, allyHero, allyHero:GetLocation(), nRadius)
            then
                return BOT_ACTION_DESIRE_HIGH, allyHero:GetLocation()
            end

            if  J.IsRetreating(allyHero)
            and allyHero:WasRecentlyDamagedByAnyHero(2.1)
            and J.GetMP(bot) > 0.31
            then
                local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

                if  nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
                and J.IsValidHero(nAllyInRangeEnemy[1])
                and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange * 0.5)
                and J.IsRunning(allyHero)
                and nAllyInRangeEnemy[1]:IsFacingLocation(allyHero:GetLocation(), 30)
                and GetUnitToLocationDistance(allyHero, J.GetEscapeLoc()) > GetUnitToLocationDistance(bot, J.GetEscapeLoc())
                and GetUnitToLocationDistance(allyHero, J.GetEscapeLoc()) - GetUnitToLocationDistance(bot, J.GetEscapeLoc()) > nCastRange * 0.4
                and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
                and not J.IsDisabled(nAllyInRangeEnemy[1])
                and not J.IsTaunted(nAllyInRangeEnemy[1])
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
                and not J.IsUnitBetweenMeAndLocation(bot, allyHero, allyHero:GetLocation(), nRadius)
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero:GetLocation()
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if  J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        and not J.IsUnitBetweenMeAndLocation(bot, botTarget, botTarget:GetLocation(), nRadius)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if  J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        and not J.IsUnitBetweenMeAndLocation(bot, botTarget, botTarget:GetLocation(), nRadius)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderRot(Rot, botTarget, botHP, nRotRadius, nEnemyHeroesNearRot)
    if not J.CanCastAbility(Rot)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsGoingOnSomeone(bot)
    then
        for _, enemyHero in pairs(nEnemyHeroesNearRot)
        do
            if J.IsValidHero(enemyHero)
            and (J.CanCastOnNonMagicImmune(enemyHero) or #nEnemyHeroesNearRot >= 2)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                if Rot:GetToggleState() == false
                then
                    return BOT_ACTION_DESIRE_HIGH
                else
                    return BOT_ACTION_DESIRE_NONE
                end
            end
        end
    end

    if J.IsRetreating(bot)
    then
        if botHP <= 0.20
        then
            if Rot:GetToggleState() == true
            then
                return BOT_ACTION_DESIRE_HIGH
            end
            return BOT_ACTION_DESIRE_NONE
        end

        for _, enemyHero in pairs(nEnemyHeroesNearRot)
        do
            if J.IsValidHero(enemyHero)
            and (J.CanCastOnNonMagicImmune(enemyHero) or #nEnemyHeroesNearRot >= 2)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                if Rot:GetToggleState() == false
                then
                    if botHP > 0.25
                    then
                        return BOT_ACTION_DESIRE_HIGH
                    else
                        return BOT_ACTION_DESIRE_NONE
                    end
                else
                    return BOT_ACTION_DESIRE_NONE
                end
            end
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRotRadius, true)

        if nEnemyLaneCreeps ~= nil
        then
            if #nEnemyLaneCreeps >= 1
            and Rot:GetToggleState() == false
            and J.IsAttacking(bot)
            and botHP > 0.2
            then
                return BOT_ACTION_DESIRE_HIGH
            else
                if (#nEnemyLaneCreeps == 0 or botHP <= 0.2)
                and Rot:GetToggleState() == true
                then
                    return BOT_ACTION_DESIRE_HIGH
                end

                return BOT_ACTION_DESIRE_NONE
            end
        end
    end

    if J.IsFarming(bot)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRotRadius)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1
        then
            if Rot:GetToggleState() == false
            and J.IsAttacking(bot)
            and botHP > 0.35
            then
                return BOT_ACTION_DESIRE_HIGH
            else
                if botHP <= 0.35
                and Rot:GetToggleState() == true
                then
                    return BOT_ACTION_DESIRE_HIGH
                end

                return BOT_ACTION_DESIRE_NONE
            end
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRotRadius, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 1
        then
            if Rot:GetToggleState() == false
            and J.IsAttacking(bot)
            and botHP > 0.2
            then
                return BOT_ACTION_DESIRE_HIGH
            else
                if botHP <= 0.2
                and Rot:GetToggleState() == true
                then
                    return BOT_ACTION_DESIRE_HIGH
                end

                return BOT_ACTION_DESIRE_NONE
            end
        end
    end

    if J.IsLaning(bot)
    and (J.IsCore(bot) or (not J.IsCore(bot) and not J.IsThereNonSelfCoreNearby(1200)))
	then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRotRadius, true)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

        if nEnemyLaneCreeps ~= nil
        and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
        then
            if #nEnemyLaneCreeps >= 1
            and Rot:GetToggleState() == false
            and J.IsAttacking(bot)
            and botHP > 0.5
            then
                return BOT_ACTION_DESIRE_HIGH
            else
                if (#nEnemyLaneCreeps == 0 or botHP <= 0.5)
                and Rot:GetToggleState() == true
                then
                    return BOT_ACTION_DESIRE_HIGH
                end

                return BOT_ACTION_DESIRE_NONE
            end
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nRotRadius)
        and J.IsAttacking(bot)
        then
            if Rot:GetToggleState() == false
            and botHP > 0.4
            then
                return BOT_ACTION_DESIRE_HIGH
            else
                if botHP <= 0.4
                and Rot:GetToggleState() == true
                then
                    return BOT_ACTION_DESIRE_HIGH
                end

                return BOT_ACTION_DESIRE_NONE
            end
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nRotRadius)
        and J.IsAttacking(bot)
        then
            if Rot:GetToggleState() == false
            and botHP > 0.65
            then
                return BOT_ACTION_DESIRE_HIGH
            else
                if botHP <= 0.65
                and Rot:GetToggleState() == true
                then
                    return BOT_ACTION_DESIRE_HIGH
                end

                return BOT_ACTION_DESIRE_NONE
            end
        end
    end

    if Rot:GetToggleState() == true
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderMeatShield(MeatShield)
    if not J.CanCastAbility(MeatShield)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if bot:HasModifier('modifier_pudge_rot')
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and J.IsValidHero(nInRangeEnemy[1])
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 1200, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (J.GetHP(bot) < 0.7 and bot:WasRecentlyDamagedByAnyHero(2.2)))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderDismember(Dismember, botTarget, botHP, nEnemyHeroesNearRot)
    if not J.CanCastAbility(Dismember)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, Dismember:GetCastRange())
    local nAttributeStrength = bot:GetAttributeValue(ATTRIBUTE_STRENGTH)
    local nSTRMul = Dismember:GetSpecialValueFloat('strength_damage')
    local nDuration = Dismember:GetChannelTime()
    if nDuration == nil or nDuration <= 0 then
        nDuration = Dismember:GetSpecialValueFloat('AbilityChannelTime')
    end
    if nDuration == nil or nDuration <= 0 then
        nDuration = 2.75
    end
    local nDamagePerSec = Dismember:GetSpecialValueInt('dismember_damage') + (nAttributeStrength * nSTRMul)
    local nTotalDamage = nDamagePerSec * nDuration

    -- Aghanim's Shard ally-save: swallow retreating or disabled allies under enemy focus
    if J.HasAghanimsShard(bot)
    and botHP > 0.30
    then
        local nAllySaveRange = math.max(nCastRange, 300)
        local nAllyHeroes = J.GetNearbyHeroes(bot, nAllySaveRange + 150, false, BOT_MODE_NONE)
        for _, allyHero in pairs(nAllyHeroes)
        do
            if  J.IsValidHero(allyHero)
            and allyHero ~= bot
            and not allyHero:IsIllusion()
            and not allyHero:IsInvulnerable()
            and not allyHero:HasModifier('modifier_pudge_swallow_hide')
            and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local allyHP = J.GetHP(allyHero)
                local nAllyEnemies = J.GetNearbyHeroes(allyHero, 900, true, BOT_MODE_NONE)
                local bUnderFocus = (nAllyEnemies ~= nil and #nAllyEnemies >= 1 and allyHero:WasRecentlyDamagedByAnyHero(2.0))
                local bTrappedInUlt = allyHero:HasModifier('modifier_enigma_black_hole_pull')
                    or allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    or allyHero:HasModifier('modifier_legion_commander_duel')

                if bTrappedInUlt
                or (bUnderFocus and ((J.IsRetreating(allyHero) and allyHP < 0.45)
                    or (J.IsDisabled(allyHero) and allyHP < 0.60)))
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero
                end
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local strongestTarget = J.GetStrongestUnit(nCastRange, bot, true, true, 5)

		if J.IsValidTarget(strongestTarget)
		and not J.IsSuspiciousIllusion(strongestTarget)
        and not strongestTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not strongestTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not strongestTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not strongestTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        -- [Improvement #5] Dismember pierces BKB: allow targeting magic immune enemies
        and (J.CanCastOnNonMagicImmune(strongestTarget) or J.CanCastOnMagicImmune(strongestTarget))
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(strongestTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, strongestTarget
            end
		end
	end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local weakestTarget = J.GetAttackableWeakestUnit(bot, nCastRange, true, true)

		if J.IsValidTarget(weakestTarget)
		and not J.IsSuspiciousIllusion(weakestTarget)
        and not weakestTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not weakestTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not weakestTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not weakestTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(weakestTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nTargetInRangeAlly > #nInRangeAlly
            and bot:WasRecentlyDamagedByAnyHero(2)
            then
                return BOT_ACTION_DESIRE_HIGH, weakestTarget
            end

            -- [Improvement #6] Dismember self-heal on retreat: use at low HP for sustain
            if botHP < 0.2
            and J.IsInRange(bot, weakestTarget, nCastRange)
            and bot:WasRecentlyDamagedByAnyHero(3)
            then
                return BOT_ACTION_DESIRE_HIGH, weakestTarget
            end
		end
    end

    if J.IsInLaningPhase(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange + 100, true, BOT_MODE_NONE)
        local nInRangeTower = bot:GetNearbyTowers(700, true)

        if nInRangeEnemy ~= nil and #nInRangeEnemy == 1
        and nInRangeTower ~= nil and #nInRangeTower == 0
        then
            if J.IsValidHero(nInRangeEnemy[1])
            and J.WillKillTarget(nInRangeEnemy[1], nTotalDamage, DAMAGE_TYPE_MAGICAL, nDuration)
            and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
            and not nInRangeEnemy[1]:HasModifier('modifier_abaddon_borrowed_time')
            and not nInRangeEnemy[1]:HasModifier('modifier_dazzle_shallow_grave')
            and not nInRangeEnemy[1]:HasModifier('modifier_oracle_false_promise_timer')
            and not nInRangeEnemy[1]:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and not botTarget:HasModifier('modifier_roshan_spell_block')
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X
