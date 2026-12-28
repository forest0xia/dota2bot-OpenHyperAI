local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

-- 7.42 Talent Priority:
--   Lv10: +30 Decay Damage (slot 1 -> {0, 10})
--   Lv15: +12 Soul Rip Damage/Heal per unit (slot 3 -> {0, 10})
--   Lv20: -2s Decay Cooldown (4s -> 2s CD for nonstop teamfight STR stacking! slot 5 -> {0, 10})
--   Lv25: Tombstone / Flesh Golem power spike (slot 8 -> {10, 0})
local tTalentTreeList = {
    ['t25'] = {10, 0},
    ['t20'] = {0, 10},
    ['t15'] = {0, 10},
    ['t10'] = {0, 10},
}

-- Max Decay (Q) by 7 for 4s CD lane/skirmish domination, early value point in Soul Rip (W) by 4 for burst heal/nuke & Tombstone save, max Tombstone (E) by 10!
local tAllAbilityBuildList = {
    {1,3,1,2,1,6,1,3,3,3,6,2,2,2,6},
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)
local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sRoleItemsBuyList = {}

-- Undying Itemization Philosophy (7.42):
--   * Decay + Flesh Golem already give massive raw HP while Soul Rip is a FLAT point heal (up to 500-620 HP / 6s).
--   * Therefore EHP QUALITY (Armor + Magic Resistance + Damage Block) multiplies every Soul Rip heal & stolen STR far better than Heart of Tarrasque!
--   * Casting Decay every 2-4s in extended fights requires steady Mana Sustain / Mana Pool (Arcane/Greaves, Pipe, Lotus, Shiva, Octarine, Aghs).
--   * Aghanim's Scepter doubles Decay STR steal (+4 -> +8 STR/hit); Octarine Core supercharges Decay/Soul Rip tempo.

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_magic_wand",
    "item_bracer",
    "item_arcane_boots",
    "item_blade_mail",
    "item_crimson_guard",
    "item_pipe",
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_shivas_guard",
    "item_lotus_orb",
    "item_ultimate_scepter_2",
    "item_octarine_core",
    "item_travel_boots",
    "item_travel_boots_2",
}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_magic_wand",
    "item_bracer",
    "item_arcane_boots",
    "item_blade_mail",
    "item_crimson_guard",
    "item_black_king_bar",
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_shivas_guard",
    "item_octarine_core",
    "item_travel_boots",
    "item_ultimate_scepter_2",
    "item_assault",
    "item_travel_boots_2",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
    "item_blood_grenade",
    "item_priest_outfit",
    "item_crimson_guard",
    "item_guardian_greaves",
    "item_aghanims_shard",
    "item_pipe",
    "item_lotus_orb",
    "item_shivas_guard",
    "item_ultimate_scepter_2",
    "item_octarine_core",
}

sRoleItemsBuyList['pos_5'] = {
    "item_blood_grenade",
    "item_priest_outfit",
    "item_glimmer_cape",
    "item_guardian_greaves",
    "item_aghanims_shard",
    "item_pipe",
    "item_lotus_orb",
    "item_solar_crest",
    "item_ultimate_scepter_2",
    "item_octarine_core",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_crimson_guard", "item_quelling_blade",
    "item_pipe", "item_bracer",
    "item_black_king_bar", "item_bracer",
    "item_shivas_guard", "item_blade_mail",
    "item_shivas_guard", "item_magic_wand",
    "item_lotus_orb", "item_urn_of_shadows",
    "item_lotus_orb", "item_magic_wand",
    "item_solar_crest", "item_magic_wand",
    "item_travel_boots", "item_arcane_boots",
    "item_travel_boots_2", "item_arcane_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_tank' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Decay         = bot:GetAbilityByName('undying_decay')
local SoulRip       = bot:GetAbilityByName('undying_soul_rip')
local Tombstone     = bot:GetAbilityByName('undying_tombstone')
local ZombieBite    = bot:GetAbilityByName('undying_bite')
local FleshGolem    = bot:GetAbilityByName('undying_flesh_golem')

local DecayDesire, DecayLocation
local SoulRipDesire, SoulRipTarget
local TombstoneDesire, TombstoneLocation
local ZombieBiteDesire, ZombieBiteTarget
local FleshGolemDesire

local botTarget

local function ClampCastLoc(targetLoc, nCastRange)
    if GetUnitToLocationDistance(bot, targetLoc) > nCastRange then
        return J.Site.GetXUnitsTowardsLocation(bot, targetLoc, nCastRange)
    end
    return targetLoc
end

-- Accurate 7.42 Soul Rip unit counter (all heroes + creeps + zombies/summons within 1300u around target, capped at max_units = 10)
local function CountSoulRipUnitsNear(targetUnit, nRadius, nMaxUnits)
    if targetUnit == nil or targetUnit:IsNull() then return 0 end
    local tLoc = targetUnit:GetLocation()
    local cnt = 0
    for _, u in pairs(GetUnitList(UNIT_LIST_ALL) or {}) do
        if u ~= nil and not u:IsNull() and u ~= targetUnit and u:IsAlive()
        and not u:IsBuilding() and not u:IsInvulnerable()
        and (u:IsHero() or u:IsCreep() or string.find(u:GetUnitName(), 'zombie'))
        and not string.find(u:GetUnitName(), 'courier')
        and not string.find(u:GetUnitName(), 'ward')
        and GetUnitToLocationDistance(u, tLoc) <= nRadius then
            cnt = cnt + 1
            if cnt >= nMaxUnits then
                return nMaxUnits
            end
        end
    end
    return cnt
end

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    Decay      = bot:GetAbilityByName('undying_decay')
    SoulRip    = bot:GetAbilityByName('undying_soul_rip')
    Tombstone  = bot:GetAbilityByName('undying_tombstone')
    ZombieBite = bot:GetAbilityByName('undying_bite')
    FleshGolem = bot:GetAbilityByName('undying_flesh_golem')
    botTarget  = J.GetProperTarget(bot)

    -- 1. Instant 0.0 cast-point Flesh Golem first for immediate STR/HP surge + slow + 20-30% dmg amp
    FleshGolemDesire = X.ConsiderFleshGolem()
    if FleshGolemDesire > 0 then
        bot:Action_UseAbility(FleshGolem)
        return
    end

    -- 2. Emergency Soul Rip (critical <38% ally/self save, kill secure, or saving damaged Tombstone!)
    SoulRipDesire, SoulRipTarget = X.ConsiderSoulRip(true)
    if SoulRipDesire > 0 and SoulRipTarget ~= nil then
        bot:Action_UseAbilityOnEntity(SoulRip, SoulRipTarget)
        return
    end

    -- 3. Decay FIRST in combat rotation (4s/2s CD — maximizing Decay casts per fight is Undying's #1 power engine!)
    DecayDesire, DecayLocation = X.ConsiderDecay()
    if DecayDesire > 0 then
        bot:Action_UseAbilityOnLocation(Decay, DecayLocation)
        return
    end

    -- 4. Protected Tombstone placement
    TombstoneDesire, TombstoneLocation = X.ConsiderTombstone()
    if TombstoneDesire > 0 then
        bot:Action_UseAbilityOnLocation(Tombstone, TombstoneLocation)
        return
    end

    -- 5. Zombie Bite
    ZombieBiteDesire, ZombieBiteTarget = X.ConsiderZombieBite()
    if ZombieBiteDesire > 0 and ZombieBiteTarget ~= nil then
        bot:Action_UseAbilityOnEntity(ZombieBite, ZombieBiteTarget)
        return
    end

    -- 6. Routine Soul Rip heal / sustain / harass
    SoulRipDesire, SoulRipTarget = X.ConsiderSoulRip(false)
    if SoulRipDesire > 0 and SoulRipTarget ~= nil then
        bot:Action_UseAbilityOnEntity(SoulRip, SoulRipTarget)
        return
    end
end

function X.ConsiderDecay()
    if not J.CanCastAbility(Decay) then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, Decay:GetCastRange())
    local nRadius = Decay:GetSpecialValueInt('radius')
    if nRadius <= 0 then nRadius = 325 end
    local nDamage = Decay:GetSpecialValueInt('decay_damage')
    local nAbilityLevel = Decay:GetLevel()
    local nMP = J.GetMP(bot)

    -- 1. Guaranteed kill secure on any enemy hero (also try to clip extra heroes in AoE)
    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange + nRadius, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes or {}) do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        then
            local nInRangeEnemy = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
            local aimLoc = (nInRangeEnemy ~= nil and #nInRangeEnemy >= 2) and J.GetCenterOfUnits(nInRangeEnemy) or enemyHero:GetLocation()
            return BOT_ACTION_DESIRE_HIGH, ClampCastLoc(aimLoc, nCastRange)
        end
    end

    -- 2. Any 2+ enemy heroes grouped inside AoE -> ALWAYS cast Decay immediately (even outnumbered/defending/retreating!)
    if nEnemyHeroes ~= nil and #nEnemyHeroes >= 2 then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if nLocationAoE ~= nil and nLocationAoE.count >= 2 then
            return BOT_ACTION_DESIRE_HIGH, ClampCastLoc(nLocationAoE.targetloc, nCastRange)
        end
    end

    -- 3. Active fight / skirmish / siege / defend / retreat-kite: spam Decay off cooldown on heroes to continuously stack STR!
    if J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot) or J.IsDefending(bot) or J.IsPushing(bot) or J.IsRetreating(bot) then
        if J.IsValidHero(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange + nRadius * 0.85)
        then
            local nNear = J.GetEnemiesNearLoc(botTarget:GetLocation(), nRadius)
            local aimLoc = (nNear ~= nil and #nNear >= 2) and J.GetCenterOfUnits(nNear) or botTarget:GetLocation()
            return BOT_ACTION_DESIRE_HIGH, ClampCastLoc(aimLoc, nCastRange)
        end

        for _, enemyHero in pairs(nEnemyHeroes or {}) do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            then
                -- Even while retreating, hitting a chaser steals +4/+8 STR -> instant HP boost + weakens pursuer!
                if not J.IsRetreating(bot) or J.IsInRange(bot, enemyHero, nCastRange) then
                    return BOT_ACTION_DESIRE_HIGH, ClampCastLoc(enemyHero:GetLocation(), nCastRange)
                end
            end
        end
    end

    local bCore = J.IsCore(bot)
    local bFarmingMode = J.IsFarming(bot)

    -- 4. Laning phase pressure & core CS: bully with Lv1+ Decay; Pos 4/5 supports yield lane CS when core is nearby
    if J.IsLaning(bot) then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        local laneEnemies = J.GetNearbyHeroes(bot, nCastRange + nRadius * 0.75, true, BOT_MODE_NONE)
        local laneCreeps = bot:GetNearbyLaneCreeps(nCastRange + nRadius, true)
        local creepDmg = nDamage * 2.0

        if laneEnemies ~= nil and #laneEnemies >= 1 then
            local bestHero = nil
            for _, eh in ipairs(laneEnemies) do
                if J.IsValidHero(eh) and J.CanCastOnNonMagicImmune(eh) and not J.IsSuspiciousIllusion(eh) then
                    bestHero = eh
                    break
                end
            end
            if bestHero ~= nil then
                -- Check if we can clip a low-HP creep (2x creep damage!) along with the enemy hero (only when not yielding lane CS)
                if not bSupYieldLane then
                    for _, c in ipairs(laneCreeps or {}) do
                        if J.IsValid(c) and not c:HasModifier('modifier_fountain_glyph')
                        and c:GetHealth() <= creepDmg and GetUnitToUnitDistance(c, bestHero) <= nRadius * 1.45 then
                            local midPt = (bestHero:GetLocation() + c:GetLocation()) / 2
                            return BOT_ACTION_DESIRE_HIGH, ClampCastLoc(midPt, nCastRange)
                        end
                    end
                end
                if nMP > (bCore and 0.38 or 0.45) then
                    return BOT_ACTION_DESIRE_MODERATE, ClampCastLoc(bestHero:GetLocation(), nCastRange)
                end
            end
        end

        if not bSupYieldLane and laneCreeps ~= nil then
            -- Secure ranged/siege creep with 2.0x creep damage
            if (bCore and nMP > 0.35) or (not bCore and nMP > 0.50) then
                for _, c in ipairs(laneCreeps) do
                    if J.IsValid(c) and J.CanBeAttacked(c)
                    and not c:HasModifier('modifier_fountain_glyph')
                    and (J.IsKeyWordUnit('ranged', c) or J.IsKeyWordUnit('siege', c))
                    and J.CanKillTarget(c, creepDmg, DAMAGE_TYPE_MAGICAL) then
                        return BOT_ACTION_DESIRE_HIGH, ClampCastLoc(c:GetLocation(), nCastRange)
                    end
                end
            end

            -- 7.42 Decay deals 2.0x damage to creeps -> fast wave shove!
            if #laneCreeps >= 3
            and ((bCore and nAbilityLevel >= 2 and nMP > 0.38) or (nAbilityLevel >= 3 and nMP > 0.50)) then
                local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
                if nLocationAoE ~= nil and nLocationAoE.count >= 3 then
                    return BOT_ACTION_DESIRE_MODERATE, ClampCastLoc(nLocationAoE.targetloc, nCastRange)
                end
            end
        end
    end

    -- 5. Wave-clear & neutral-camp farming (leverages 2.0x creep_damage_multiplier; trusts Desire-layer IsFarming)
    if (bFarmingMode or J.IsPushing(bot) or J.IsDefending(bot))
    and (( (bCore or bFarmingMode) and nAbilityLevel >= 2 and nMP > 0.30 ) or ( nAbilityLevel >= 3 and nMP > 0.45 )) then
        local nLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange + nRadius, true)
        if nLaneCreeps ~= nil and #nLaneCreeps >= 3 then
            local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            if nLocationAoE ~= nil and nLocationAoE.count >= 3 then
                return BOT_ACTION_DESIRE_MODERATE, ClampCastLoc(nLocationAoE.targetloc, nCastRange)
            end
        end

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange + nRadius)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2 then
            return BOT_ACTION_DESIRE_MODERATE, ClampCastLoc(J.GetCenterOfUnits(nNeutralCreeps), nCastRange)
        end
    end

    -- 6. Roshan / Tormentor chip
    if (J.IsDoingRoshan(bot) and J.IsRoshan(botTarget)) or (J.IsDoingTormentor(bot) and J.IsTormentor(botTarget)) then
        if J.CanCastOnNonMagicImmune(botTarget) and J.IsInRange(bot, botTarget, nCastRange) and J.IsAttacking(bot) and nAbilityLevel >= 3 and nMP > 0.35 then
            return BOT_ACTION_DESIRE_MODERATE, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderSoulRip(bUrgentOnly)
    if not J.CanCastAbility(SoulRip) then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, SoulRip:GetCastRange())
    local nRadius = SoulRip:GetSpecialValueInt('radius')
    if nRadius <= 0 then nRadius = 1300 end
    local nDmgPerUnit = SoulRip:GetSpecialValueInt('damage_per_unit')
    if nDmgPerUnit <= 0 then nDmgPerUnit = 26 end
    local nMaxUnits = SoulRip:GetSpecialValueInt('max_units')
    if nMaxUnits <= 0 then nMaxUnits = 10 end

    -- 1. URGENT: Kill-secure any enemy hero within cast range (FIXED: casts on enemyHero, NOT bot!)
    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange + 50, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes or {}) do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        then
            local unitCnt = CountSoulRipUnitsNear(enemyHero, nRadius, nMaxUnits)
            local totalDmg = unitCnt * nDmgPerUnit
            if unitCnt >= 3 and J.CanKillTarget(enemyHero, totalDmg, DAMAGE_TYPE_MAGICAL) then
                return BOT_ACTION_DESIRE_VERYHIGH, enemyHero
            end
        end
    end

    -- 2. URGENT: Heal own damaged Tombstone when enemies are trying to destroy it!
    for _, u in pairs(GetUnitList(UNIT_LIST_ALLIES) or {}) do
        if u ~= nil and not u:IsNull() and u:IsAlive()
        and string.find(u:GetUnitName(), 'tombstone')
        and J.IsInRange(bot, u, nCastRange)
        and J.GetHP(u) <= 0.65
        then
            local enemiesNearTomb = J.GetEnemiesNearLoc(u:GetLocation(), 950)
            if enemiesNearTomb ~= nil and #enemiesNearTomb >= 1 then
                local unitCnt = CountSoulRipUnitsNear(u, nRadius, nMaxUnits)
                if unitCnt >= 2 then
                    return BOT_ACTION_DESIRE_HIGH, u
                end
            end
        end
    end

    -- 3. Ally & self healing by HP RATIO (FIXED: removed broken `hp = 1000` ceiling so high-HP cores & Flesh Golem Undying get healed!)
    local bestAlly = nil
    local bestHpPct = 1.0
    local nInRangeAllies = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
    local candidates = {}
    for _, a in pairs(nInRangeAllies or {}) do
        if J.IsValidHero(a) and not J.IsSuspiciousIllusion(a) then
            candidates[#candidates + 1] = a
        end
    end
    -- Always include self
    local hasSelf = false
    for _, a in ipairs(candidates) do
        if a == bot then hasSelf = true; break end
    end
    if not hasSelf then candidates[#candidates + 1] = bot end

    local inFight = J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot) or J.IsRetreating(bot)
        or J.IsDefending(bot) or J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)

    for _, allyHero in ipairs(candidates) do
        local hpPct = J.GetHP(allyHero)
        local missingHp = allyHero:GetMaxHealth() - allyHero:GetHealth()
        if hpPct < (bUrgentOnly and 0.38 or 0.74) then
            local unitCnt = CountSoulRipUnitsNear(allyHero, nRadius, nMaxUnits)
            local healAmt = unitCnt * nDmgPerUnit
            local minUnits = (hpPct < 0.38) and 2 or 4
            local worthyHeal = (hpPct < 0.38 and unitCnt >= minUnits)
                or (not bUrgentOnly and unitCnt >= minUnits and missingHp >= math.min(healAmt * 0.65, 220) and (inFight or J.GetMP(bot) > 0.38))
            if worthyHeal and hpPct < bestHpPct then
                bestHpPct = hpPct
                bestAlly = allyHero
            end
        end
    end

    if bestAlly ~= nil then
        local desire = (bestHpPct < 0.40) and BOT_ACTION_DESIRE_VERYHIGH or BOT_ACTION_DESIRE_HIGH
        return desire, bestAlly
    end

    if bUrgentOnly then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    -- 4. Offensive burst nuke in active skirmish when allies are healthy and >=7 units surround target
    if (J.IsGoingOnSomeone(bot) or J.IsInTeamFight(bot, 1200)) and J.GetMP(bot) > 0.35 then
        if J.IsValidHero(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.GetHP(bot) > 0.65
        then
            local unitCnt = CountSoulRipUnitsNear(botTarget, nRadius, nMaxUnits)
            if unitCnt >= 7 then
                return BOT_ACTION_DESIRE_MODERATE, botTarget
            end
        end
    end

    -- 5. Laning ranged/siege CS (cores & solo supports; Pos 4/5 yield when allied core is nearby)
    local bCore = J.IsCore(bot)
    if J.IsLaning(bot) and J.GetHP(bot) > 0.65 then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane and ((bCore and J.GetMP(bot) > 0.35) or (not bCore and J.GetMP(bot) > 0.50)) then
            local laneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            for _, creep in ipairs(laneCreeps or {}) do
                if J.IsValid(creep) and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep)) then
                    local unitCnt = CountSoulRipUnitsNear(creep, nRadius, nMaxUnits)
                    local totalDmg = unitCnt * nDmgPerUnit
                    if unitCnt >= 3 and J.CanKillTarget(creep, totalDmg, DAMAGE_TYPE_MAGICAL) then
                        return BOT_ACTION_DESIRE_MODERATE, creep
                    end
                end
            end
        end
    end

    -- 6. Neutral-camp burst farming (trust Desire-layer IsFarming across roles)
    if J.IsFarming(bot) and J.GetHP(bot) > 0.65 and J.GetMP(bot) > 0.35 then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        local bestNeutral = nil
        local maxHP = 0
        for _, creep in ipairs(nNeutralCreeps or {}) do
            if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep)
            and creep:GetHealth() > maxHP then
                maxHP = creep:GetHealth()
                bestNeutral = creep
            end
        end
        if bestNeutral ~= nil and maxHP >= 300 then
            local unitCnt = CountSoulRipUnitsNear(bestNeutral, nRadius, nMaxUnits)
            if unitCnt >= 3 then
                return BOT_ACTION_DESIRE_MODERATE, bestNeutral
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

-- Place Tombstone slightly behind Undying (protected from instant melee focus-fire) while keeping enemies deep inside 1200u spawn radius!
local function ComputeSafeTombstoneLoc(enemyCenter, nCastRange, nSpawnRadius)
    local botLoc = bot:GetLocation()
    local fountain = J.GetTeamFountain()
    local backAnchor = (fountain ~= nil)
        and J.VectorTowards(botLoc, fountain, 260)
        or J.VectorTowards(botLoc, enemyCenter, -260)
    -- Ensure enemies are still well within Tombstone's 1200u zombie-spawn radius (<= 900u)
    if J.GetDistance(backAnchor, enemyCenter) > math.min(900, nSpawnRadius - 250) then
        backAnchor = J.VectorTowards(enemyCenter, botLoc, math.min(520, nCastRange))
    end
    local loc = ClampCastLoc(backAnchor, nCastRange)
    if J.IsLocationInChrono(loc) or J.IsLocationInBlackHole(loc) or J.IsLocationInArena(loc, 450) then
        loc = botLoc
    end
    return loc
end

function X.ConsiderTombstone()
    if not J.CanCastAbility(Tombstone) then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, Tombstone:GetCastRange())
    if nCastRange <= 0 then nCastRange = 500 end
    local nRadius = Tombstone:GetSpecialValueInt('radius')
    if nRadius <= 0 then nRadius = 1200 end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, 1100, true, BOT_MODE_NONE)
    if nEnemyHeroes == nil or #nEnemyHeroes == 0 then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    -- 1. Teamfight (>=2 enemy heroes nearby)
    if #nEnemyHeroes >= 2 and (J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot) or J.IsDefending(bot) or J.IsPushing(bot)) then
        local enemyCenter = J.GetCenterOfUnits(nEnemyHeroes)
        return BOT_ACTION_DESIRE_HIGH, ComputeSafeTombstoneLoc(enemyCenter, nCastRange, nRadius)
    end

    -- 2. Committed 1v1 / tower-siege / high-ground pressure skirmish against a real enemy hero
    if (J.IsGoingOnSomeone(bot) or J.IsPushing(bot) or J.IsDefending(bot))
    and J.IsValidHero(botTarget)
    and not J.IsSuspiciousIllusion(botTarget)
    and J.IsInRange(bot, botTarget, 850)
    and J.GetHP(botTarget) > 0.32
    and (J.IsCore(botTarget) or J.GetHP(bot) < 0.70 or J.IsPushing(bot) or J.IsDefending(bot))
    then
        return BOT_ACTION_DESIRE_MODERATE, ComputeSafeTombstoneLoc(botTarget:GetLocation(), nCastRange, nRadius)
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderFleshGolem()
    if not J.CanCastAbility(FleshGolem) then
        return BOT_ACTION_DESIRE_NONE
    end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)
    if nEnemyHeroes == nil or #nEnemyHeroes == 0 then
        return BOT_ACTION_DESIRE_NONE
    end

    -- 1. Teamfight (>=2 enemy heroes)
    if #nEnemyHeroes >= 2 and (J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot) or J.IsDefending(bot) or J.IsPushing(bot)) then
        return BOT_ACTION_DESIRE_HIGH
    end

    -- 2. Committed duel / tower siege / survival surge (instant massive STR + HP + 30-40% slow + 20-30% amp!)
    if J.GetHP(bot) < 0.58 and #nEnemyHeroes >= 1 and J.IsInRange(bot, nEnemyHeroes[1], 700) then
        return BOT_ACTION_DESIRE_HIGH
    end
    if J.IsGoingOnSomeone(bot) and J.IsValidHero(botTarget) and not J.IsSuspiciousIllusion(botTarget)
    and J.IsCore(botTarget) and J.IsInRange(bot, botTarget, 650) and J.GetHP(botTarget) > 0.40 then
        return BOT_ACTION_DESIRE_MODERATE
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderZombieBite()
    if not J.CanCastAbility(ZombieBite) then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, ZombieBite:GetCastRange())
    if nCastRange <= 0 then nCastRange = 400 end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes or {}) do
        if J.IsValidHero(enemyHero)
        and J.CanBeAttacked(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and enemyHero:IsChanneling()
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    if J.IsGoingOnSomeone(bot) then
        if J.IsValidTarget(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange + 75)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsRetreating(bot) then
        local nInRangeEnemy = bot:GetNearbyHeroes(nCastRange + 50, true, BOT_MODE_NONE)
        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanBeAttacked(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        then
            return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]
        end
    end

    local nNearEnemies = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
    if (nNearEnemies == nil or #nNearEnemies == 0) or J.GetHP(bot) < 0.35 then
        local nEnemyCreeps = bot:GetNearbyCreeps(nCastRange, true)
        if nEnemyCreeps ~= nil and #nEnemyCreeps >= 1 then
            for _, creep in pairs(nEnemyCreeps) do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:IsAncientCreep()
                and not J.IsRoshan(creep)
                and not J.IsTormentor(creep)
                and (J.IsFarming(bot) or J.IsPushing(bot) or J.GetHP(bot) < 0.75)
                then
                    return BOT_ACTION_DESIRE_MODERATE, creep
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X
