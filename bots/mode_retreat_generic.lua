local X = {}

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local Customize = require(GetScriptDirectory()..'/Customize/general')

local bot = GetBot()

local botHP, botMP, botName, botHealth, botHealthRegen, botManaRegen, botLocation, botTarget
local botLevel, botActiveMode
local nAllyHeroes, nEnemyHeroes

local fRetreatFromTormentorTime = 0
local fRetreatFromRoshanTime   = 0

local fCurrentRunTime = 0
local fShouldRunTime  = 0

local hTeamAncient, hEnemyAncient

-- === NEW: lightweight world context built once per GetDesireHelper() ===
local C = {
    allyHeroes = {},
    enemyHeroes = {},
    enemyNearbyExtra = 0, -- warlock golem / tombstone / phoenix sun / tower danger within 1200
    allyNearbyExtra  = 0, -- allied phoenix sun within 1200
    haveEnemyTowerThreat = false,
    enemyTowers1200 = nil,
    allyTowers1200  = nil,
    enemyLaneCreeps1200 = nil,
    aegisNearby1200 = false, -- reused by roshan logic branches
}

local function scanDroppedForAegis(radius)
    for _, dropped in pairs(GetDroppedItemList()) do
        if dropped and dropped.item:GetName() == 'item_aegis'
           and GetUnitToLocationDistance(bot, dropped.location) < radius
        then
            return true
        end
    end
    return false
end

local function buildContext()
	-- local cacheKey = 'buildContext'..tostring(bot:GetPlayerID())
	-- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35 * (1 + Customize.ThinkLess))
	-- if cachedVar ~= nil then return cachedVar end

    -- reset
    C.allyHeroes, C.enemyHeroes = {}, {}
    C.enemyNearbyExtra, C.allyNearbyExtra = 0, 0
    C.haveEnemyTowerThreat = false

    -- cache these (used multiple times downstream)
    C.allyTowers1200       = bot:GetNearbyTowers(1200, false)
    C.enemyTowers1200      = bot:GetNearbyTowers(1200, true)
    C.enemyLaneCreeps1200  = bot:GetNearbyLaneCreeps(1200, true)

    -- single pass over ALL units; do 2 distance checks so we can fill both 1600-hero lists and 1200-specials
    local unitList = GetUnitList(UNIT_LIST_ALL)
    for _, u in pairs(unitList) do
        if J.IsValid(u)
           and u:GetTeam() ~= TEAM_NEUTRAL
           and u:GetTeam() ~= TEAM_NONE
           and not string.find(botName, 'lone_druid_bear')
           and not u:HasModifier('modifier_necrolyte_reapers_scythe')
           and not u:HasModifier('modifier_dazzle_nothl_projection_physical_body_debuff')
           and not u:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
           and not u:HasModifier('modifier_item_helm_of_the_undying_active')
           and not u:HasModifier('modifier_teleporting')
        then
            -- fill hero lists within 1600 (original semantics)
            if J.IsValidHero(u)
               and GetUnitToUnitDistance(bot, u) <= 1600
               and ((J.IsSuspiciousIllusion(u) and u:HasModifier('modifier_arc_warden_tempest_double')) or not J.IsSuspiciousIllusion(u))
               and not J.IsMeepoClone(u)
            then
                if GetTeam() == u:GetTeam() then
                    table.insert(C.allyHeroes, u)
                else
                    table.insert(C.enemyHeroes, u)
                end
            end

            -- special nearby adjustments within 1200
            if J.IsInRange(bot, u, 1200) then
                local name = u:GetUnitName()
                if bot:GetTeam() ~= u:GetTeam() then
                    if string.find(name, 'warlock_golem')
                        or string.find(name, 'tombstone')
                        or string.find(name, 'npc_dota_phoenix_sun')
                    then
                        C.enemyNearbyExtra = C.enemyNearbyExtra + 1
                    end
                    if string.find(name, 'tower') and not Strategy.CanTankTowerDamage(bot, u) then
                        local towerDamage = bot:GetActualIncomingDamage(u:GetAttackDamage() * u:GetAttackSpeed() * 5.0, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                        if towerDamage / botHealth >= 0.5 then
                            C.enemyNearbyExtra = C.enemyNearbyExtra + 1
                            C.haveEnemyTowerThreat = true
                        end
                    end
                else
                    if string.find(name, 'npc_dota_phoenix_sun') then
                        C.allyNearbyExtra = C.allyNearbyExtra + 1
                    end
                end
            end
        end
    end

    -- cache aegis proximity (used twice originally)
    C.aegisNearby1200 = scanDroppedForAegis(1200)

	-- J.Utils.SetCachedVars(cacheKey, C)
	return C
end

-- === existing functions, now reusing context ===

local fRetreatHoldUntil = -90
local fRetreatHoldDesire = 0

function GetDesire()
    -- local cacheKey = 'GetRetreatDesire'..tostring(bot:GetPlayerID())
    -- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35 * (1 + Customize.ThinkLess))
    -- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
    local res = GetDesireHelper()
    -- Retreat hysteresis (laning + mid/late): prevent 0.25-0.6s RETREAT <-> LANING/PUSH/DEFEND ping-pong
    -- when stepping 80u back crosses the unseen-enemy or aggro boundary and causes a sudden desire cliff.
    local now = DotaTime()
    if bot:IsAlive() and bot:DistanceFromFountain() > 1400 and not bot:HasModifier('modifier_fountain_aura_buff') then
        if J.IsInLaningPhase() then
            if res >= 0.55 then
                fRetreatHoldUntil = now + 1.10
                fRetreatHoldDesire = math.min(res, 0.74)
            elseif bot:GetActiveMode() == BOT_MODE_RETREAT and now < fRetreatHoldUntil then
                res = math.max(res, fRetreatHoldDesire * 0.95)
            end
        else
            if res >= 0.50 then
                fRetreatHoldUntil = now + 0.95
                fRetreatHoldDesire = math.min(res, 0.78)
            elseif bot:GetActiveMode() == BOT_MODE_RETREAT and now < fRetreatHoldUntil then
                res = math.max(res, fRetreatHoldDesire * 0.92)
            end
        end
    else
        fRetreatHoldUntil = -90
        fRetreatHoldDesire = 0
    end
    -- During 1st Tormentor hard lock, don't let low-mana / stash-item retreat hijack healthy bots
    -- (<50% HP heal-at-fountain is already handled cleanly inside mode_side_shop_generic!)
    if Strategy.GetTormentorLockLevel() == "hard"
    and J.GetHP(bot) >= 0.45
    and not bot:HasModifier('modifier_fountain_aura_buff')
    and res > 0.85 then
        res = 0.85
    end
    -- J.Utils.SetCachedVars(cacheKey, res)
    return res
end

function GetDesireHelper()
    botActiveMode = bot:GetActiveMode()

    if not bot:IsAlive()
    or bot:HasModifier('modifier_dazzle_nothl_projection_soul_clone')
    or bot:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
    or bot:HasModifier('modifier_item_helm_of_the_undying_active')
    or (botActiveMode == BOT_MODE_EVASIVE_MANEUVERS)
    or (bot:GetUnitName() == 'npc_dota_hero_lone_druid' and bot:HasModifier('modifier_fountain_aura_buff') and DotaTime() < 0)
    or bot:HasModifier('modifier_item_satanic_unholy')
    or J.GetModifierTime(bot, "modifier_abaddon_borrowed_time") > 2
    or J.GetModifierTime(bot, "modifier_muerta_pierce_the_veil_buff") > 2
    or J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') > 3
    or J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 3
    or (bot:GetUnitName() == 'npc_dota_hero_dark_willow'
        and bot:HasModifier('modifier_dark_willow_shadow_realm_buff')
        and J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff') > 0.75
        and (bot:HasModifier('modifier_dark_willow_bedlam') or (bot:HasScepter() and J.GetHP(bot) > 0.35)))
    or (bot:GetUnitName() == 'npc_dota_hero_bex'
        and bot:HasModifier('modifier_bex_howling_mass')
        and J.GetModifierTime(bot, 'modifier_bex_howling_mass') > 2.0
        and J.GetHP(bot) > 0.35)
    then
        return BOT_MODE_DESIRE_NONE
    end

    -- cache bot state
    botHP          = J.GetHP(bot)
    botMP          = J.GetMP(bot)
    botName        = bot:GetUnitName()
    botHealth      = bot:GetHealth()
    botHealthRegen = bot:GetHealthRegen()
    botManaRegen   = bot:GetManaRegen()
    botLocation    = bot:GetLocation()
    botTarget      = J.GetProperTarget(bot)
    botLevel       = bot:GetLevel()
    hTeamAncient   = GetAncient(GetTeam())
    hEnemyAncient  = GetAncient(GetOpposingTeam())

    -- build world once
    buildContext()
    nAllyHeroes  = C.allyHeroes
    nEnemyHeroes = C.enemyHeroes

    local nAllyTowers      = C.allyTowers1200
    local nEnemyTowers     = C.enemyTowers1200
    local nEnemyLaneCreeps = C.enemyLaneCreeps1200

    local bWeAreStronger = J.WeAreStronger(bot, 1600)
    local bTeamFight     = J.IsInTeamFight(bot, 1200)

    if bTeamFight and botName == "npc_dota_hero_skeleton_king"
        and bot:GetLevel() >= 6
    then
        local abilityR = bot:GetAbilityByName("skeleton_king_reincarnation")
        if abilityR:GetCooldownTimeRemaining() <= 1.0 and bot:GetMana() >= 160 then
            return BOT_MODE_DESIRE_NONE
        end
    end

    -- Don't abort Ursa solo Roshan mid-stack when lifesteal is sustaining him and no enemy heroes are present
    if botName == 'npc_dota_hero_ursa'
        and botActiveMode == BOT_MODE_ROSHAN
        and botHP >= 0.22
        and #nEnemyHeroes == 0
    then
        return BOT_MODE_DESIRE_NONE
    end

    if DotaTime() < 0 and botHP < 1 then
        for _, enemy in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemy) and not enemy:IsBot() then
                return RemapValClamped(botHP, 1, 0.1, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
            end
        end
    end

    if botHP < 0.3 and #nEnemyHeroes >= 2 and bot:WasRecentlyDamagedByAnyHero(1) then
        return RemapValClamped(botHP, 0.5, 0, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end
    -- Even vs a SINGLE fed enemy hero (e.g. raid-boss Undying on High Ground), a critically low bot (<26% HP)
    -- taking hero damage must be able to beat 0.96 defend/roam locks and disengage to fountain (unless Ancient is dying!)
    if botHP < 0.26 and #nEnemyHeroes >= 1 and bot:WasRecentlyDamagedByAnyHero(1.8) then
        local ancientDying = hTeamAncient ~= nil and J.GetHP(hTeamAncient) < 0.45 and J.Utils.CountEnemyHeroesNear(hTeamAncient:GetLocation(), 1550) >= 1
        local enemyAboutToDie = J.IsValidHero(nEnemyHeroes[1]) and J.GetHP(nEnemyHeroes[1]) < 0.14 and GetUnitToUnitDistance(bot, nEnemyHeroes[1]) <= bot:GetAttackRange() + 180
        if not ancientDying and not enemyAboutToDie then
            return RemapValClamped(botHP, 0.26, 0.08, 0.94, BOT_MODE_DESIRE_ABSOLUTE)
        end
    end
    if X.LowChanceToRun() then
        return BOT_MODE_DESIRE_MODERATE
    end

    -- Not part of actual retreat
    if (botName == 'npc_dota_hero_lone_druid' and DotaTime() > 25 and DotaTime() < fRetreatFromRoshanTime + 6.5) then
        return 3.33
    end

    local vRoshanLocation = J.GetCurrentRoshanLocation()

    if botName == 'npc_dota_hero_lone_druid'
        and botActiveMode == BOT_MODE_ITEM
        and GetUnitToLocationDistance(bot, vRoshanLocation)
        and IsLocationVisible(vRoshanLocation)
    then
        if C.aegisNearby1200 then
            fRetreatFromRoshanTime = DotaTime()
            return 3.33
        end
    end

    -- when roshan dies, every desire sometimes drops to 0 somehow and it lingers in Roshan mode (which is also 0)
    if botActiveMode == BOT_MODE_ROSHAN
        and not J.IsRoshanAlive()
        and GetUnitToLocationDistance(bot, vRoshanLocation)
        and IsLocationVisible(vRoshanLocation)
    then
        if not C.aegisNearby1200 then
            return BOT_MODE_DESIRE_MODERATE
        end
    end

    if bot:HasModifier('modifier_fountain_fury_swipes_damage_increase')
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_skeleton_king_reincarnation_scepter_active'))
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_item_helm_of_the_undying_active'))
    then
        return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_VERYLOW, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if (bot:HasModifier('modifier_doom_bringer_doom_aura_enemy') and (#nEnemyHeroes > 0 or #nEnemyHeroes > #nAllyHeroes + 1))
        or (bot:HasModifier('modifier_razor_static_link_debuff') and J.IsUnitNearby(bot ,nEnemyHeroes, 700, 'npc_dota_hero_razor', true) and #nEnemyHeroes >= #nAllyHeroes)
        or (bot:HasModifier('modifier_ursa_fury_swipes_damage_increase') and not bTeamFight and J.IsUnitNearby(bot, nEnemyHeroes, 700, 'npc_dota_hero_ursa', true))
        or (bot:HasModifier('modifier_ice_blast') and not bTeamFight and #nEnemyHeroes > #nAllyHeroes)
    then
        return RemapValClamped(botHP, 0.9, 0.6, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if botName == 'npc_dota_hero_huskar' and not bot:HasModifier('modifier_item_spirit_vessel_damage') then
        local hAbility = bot:GetAbilityByName('huskar_berserkers_blood')
        if hAbility and hAbility:IsTrained() and hAbility:GetLevel() >= 3 then
            if botHP > 0.2 and botHealthRegen > 30 then botHP = 1 end
            if botHP < 0.3 and (#nEnemyHeroes == 0 and J.HasItem(bot, 'item_armlet')) then botHP = 1 end
        end
    end

    -- Clean post-push disband retreat: when enemy high-value cores are about to respawn
    -- and our battered pushing squad disbanded, disengage cleanly to heal/reset!
    if Strategy.ShouldDisbandLowHPPush(bot)
        and botHP < 0.65
        and bot:DistanceFromFountain() > 3500
    then
        return BOT_MODE_DESIRE_VERYHIGH
    end

    if ((botMP < 0.4) and bot:DistanceFromFountain() <= 4000 and not bTeamFight) then
        return RemapValClamped(botHP, 0.9, 0.2, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
    end

    if bot:HasModifier('modifier_fountain_aura_buff') then
        if botHP <= 0.9 or (botMP <= 0.8 and botName ~= 'npc_dota_hero_huskar') then
            return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
        end

        if (#nEnemyHeroes > #nAllyHeroes) and not bWeAreStronger and not J.CanBeAttacked(hTeamAncient)
        then
            return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_HIGH)
        end
    end

    if J.IsInLaningPhase() or botHP < 0.35 then
        local creepDamage = 0
        local nEnemyCreeps = bot:GetNearbyCreeps(1200, true)
        for _, creep in pairs(nEnemyCreeps) do
            if J.IsValid(creep)
                and not J.IsRoshan(creep)
                and not J.IsTormentor(creep)
                and creep:GetAttackTarget() == bot
            then
                creepDamage = creepDamage + bot:GetActualIncomingDamage(creep:GetAttackDamage() * creep:GetAttackSpeed() * 3.0, DAMAGE_TYPE_PHYSICAL)
            end
        end

        -- Avoid fleeing at 80-95% HP just because 2 melee lane creeps briefly aggroed while stepping up to last hit!
        local creepRatio = creepDamage / (botHealth + botHealthRegen * 3.0)
        local creepThreshold = (botHP < 0.48) and 0.18 or 0.34
        if creepRatio > creepThreshold then
            return RemapValClamped(botHP, 0.9, 0.45, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
        end
    end

    -- should directly run
    if bot:IsAlive() then
        if fCurrentRunTime ~= 0 and DotaTime() < fCurrentRunTime + fShouldRunTime then
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        else
            fCurrentRunTime = 0
        end

        fShouldRunTime = X.ShouldRun()
        if fShouldRunTime ~= 0 then
            if fCurrentRunTime == 0 then
                fCurrentRunTime = DotaTime()
            end
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        end
    end

    -- try complete items
    local nCompletItemDesire = X.ConsiderCompleteItem()
    if nCompletItemDesire > 0 then
        return nCompletItemDesire
    end

    -- ==== nearby counts (reusing context + last-seen augmentation) ====
    local nEnemyNearbyCount = #nEnemyHeroes
    local nAllyNearbyCount  = #nAllyHeroes

    local unseenCount = 0
    -- Spatial hysteresis band: enter retreat at 2000u (pushing) / 2300u (normal),
    -- exit retreat only after pulling back past 2800u so bots never ping-pong 80u across the circle edge!
    local unseenScanRadius = (botActiveMode == BOT_MODE_RETREAT) and 2800
        or (J.IsPushing(bot) and 2000 or 2300)
    for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(id) then
            local info = GetHeroLastSeenInfo(id)
            if info ~= nil then
                local dInfo = info[1]
                if dInfo ~= nil and GetUnitToLocationDistance(bot, dInfo.location) <= unseenScanRadius and dInfo.time_since_seen <= 4.0 then
                    unseenCount = unseenCount + 1
                end
            end
        end
    end
    if unseenCount > #nEnemyHeroes then
        nEnemyNearbyCount = unseenCount
        -- Keep ally comparison radius symmetric with unseen-enemy scan so pushing squads never panic-flee
        -- from fogged enemies 2000u away behind towers when their teammates are grouped right behind them!
        local symAllies = #J.GetAlliesNearLoc(botLocation, unseenScanRadius)
        if symAllies > nAllyNearbyCount then
            nAllyNearbyCount = symAllies
        end
    end

    -- apply single-pass extras (golem/tombstone/sun/tower danger; ally sun)
    nEnemyNearbyCount = nEnemyNearbyCount + C.enemyNearbyExtra
    nAllyNearbyCount  = nAllyNearbyCount  + C.allyNearbyExtra

    if J.IsInLaningPhase()
        and J.IsValidBuilding(nAllyTowers[1])
        and bot:HasModifier('modifier_tower_aura_bonus')
        and #nEnemyLaneCreeps <= 1
    then
        nAllyNearbyCount = nAllyNearbyCount + 1
    end

    -- regen over 5s lookahead (unchanged)
    botHP = botHP + (botHealthRegen * 5.0 / bot:GetMaxHealth())
    botMP = botMP + (botManaRegen * 5.0 / bot:GetMaxMana())

    local nHealth = 0
    if botName == 'npc_dota_hero_medusa' then
        local unitHealth    = botHealth - bot:GetMana()
        local unitMaxHealth = bot:GetMaxHealth() - bot:GetMaxMana()
        nHealth = (unitHealth / unitMaxHealth) * 0.2 + botMP * 0.8
    elseif botName == 'npc_dota_hero_huskar' then
        nHealth = botHP
    else
        nHealth = botHP * 0.8 + botMP * 0.2
    end

    local nDesire = 1 - ((nHealth + 1 - (1 - nHealth) ^ 4) / 2)

    if nEnemyNearbyCount > 0 then
        if nEnemyNearbyCount - nAllyNearbyCount > 0 then
            nDesire = nDesire + (nEnemyNearbyCount - nAllyNearbyCount) * (0.75 / 4)
            if J.IsInLaningPhase() then
                nDesire = nDesire + (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot)) * (0.75 / 4)
            end
        end

        if not bWeAreStronger and nEnemyNearbyCount >= nAllyNearbyCount then nDesire = nDesire + 0.25 end
        -- Real NW + level + numbers combat-power awareness: back off proactively when severely outgunned!
        -- Only exempt direct Ancient/T4 last-stand (<=1350u with enemies hitting Ancient) — NEVER blind T3 High Ground!
        local localFight = Strategy.EvaluateLocalFight(bot, 1500)
        local defendingAncient = hTeamAncient ~= nil
            and GetUnitToUnitDistance(bot, hTeamAncient) <= 1350
            and J.Utils.CountEnemyHeroesNear(hTeamAncient:GetLocation(), 1550) >= 1
        if localFight.suicide and not defendingAncient then
            local powerFear = RemapValClamped(localFight.ratio, 0.25, 0.68, 0.65, 0.35)
            nDesire = nDesire + powerFear
        end
        -- Behind-game farming core proactive dodge: peel out EARLY when an enemy core/group approaches
        -- so enemy gank rotations whiff instead of catching our farming carry in open field!
        if not defendingAncient
            and not Strategy.IsAssignedDefender(bot)
            and Strategy.IsTeamBehind()
            and J.GetPosition(bot) <= 2
            and localFight.ratio < 0.98
            and Strategy.IsLocationThreatenedByEnemyCoreOrGroup(bot, botLocation, 2100)
        then
            nDesire = math.max(nDesire, 0.84)
        end
        if nAllyNearbyCount >= nEnemyNearbyCount or bWeAreStronger then
            if bot:HasModifier('modifier_oracle_false_promise_timer') and J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 2.0 and J.IsUnitNearby(bot, nAllyHeroes, 1200, 'npc_dota_hero_oracle', true) then
                nDesire = nDesire - 0.25
            end
            if bot:HasModifier('modifier_dazzle_shallow_grave') and J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') >= 2.0 and J.IsUnitNearby(bot, nAllyHeroes, 1200, 'npc_dota_hero_dazzle', true) then
                nDesire = nDesire - 0.2
            end
            if bot:HasModifier('modifier_item_satanic_unholy') then
                nDesire = nDesire - 0.3
            end

            local hAbility = bot:GetAbilityByName('slark_shadow_dance')
            if J.CanCastAbility(hAbility)
                or (hAbility ~= nil and hAbility:IsTrained() and hAbility:GetCooldownTimeRemaining() <= 3 and bot:GetMana() >= 150)
                or (bot:HasModifier('modifier_slark_shadow_dance') and J.GetModifierTime(bot, 'modifier_slark_shadow_dance') > 1.5)
            then
                nDesire = nDesire - 0.3
            end
        end
    end

    if bot:DistanceFromFountain() > 4000 then
        if (nEnemyNearbyCount == 0 and unseenCount == 0) and #nEnemyTowers == 0 then nDesire = nDesire - 0.25 end
    end

    if J.IsInLaningPhase() then
        local laningThreat = Strategy.EvaluateLaningThreat(bot)
        if laningThreat.posture == "critical" then
            -- Proactively beat laning's 0.85 CS lock when facing lethal burst / outnumbered focus!
            local critDesire = RemapValClamped(laningThreat.lethalRatio, 0.55, 1.15, 0.86, 0.96)
            if nDesire < critDesire then
                nDesire = critDesire
            end
        elseif laningThreat.posture == "confident"
            and not bot:WasRecentlyDamagedByAnyHero(3.0)
            and botHP > 0.25
            and bot:DistanceFromFountain() > 4000
            and (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot) == 0)
        then
            nDesire = nDesire - 0.75
        elseif not bot:WasRecentlyDamagedByAnyHero(3.0)
            and botHP > 0.40
            and bot:DistanceFromFountain() > 4000
            and (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot) == 0)
        then
            -- Cautious posture: hold back in lane without immediately running all the way to fountain
            nDesire = nDesire - 0.55
        end
    end

    -- nDesire = nDesire + X.GetUnitDesire(1200) -- (left commented as original)
    nDesire = nDesire + X.RetreatWhenTowerTargetedDesire()

    -- Siege / HG push highest-HP tank & Heart of Tarrasque rule:
    -- If this bot is the highest-current-HP ally on an active push OR holds Heart of Tarrasque
    -- (and team is NOT disbanding for low HP + enemy respawn, nor losing a suicide fight to enemy heroes),
    -- do NOT peel off and retreat from chip/tower damage!
    if J.IsPushing(bot)
        and not Strategy.ShouldDisbandLowHPPush(bot)
        and botHP >= 0.35
        and (#nEnemyHeroes == 0 or not Strategy.EvaluateLocalFight(bot, 1500).suicide)
        and Strategy.IsSiegeTankOrHeartHolder(bot, botLocation)
    then
        nDesire = math.min(nDesire, 0.25)
    end

    return Min(nDesire, 1.0)
end

function X.LowChanceToRun()
    local nEnemysHeroes = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
    if #nEnemysHeroes >= 3 and #nEnemysHeroes >= #nAllyHeroes and botHP < 0.4
        and bot:WasRecentlyDamagedByAnyHero(1) and bot:GetCurrentMovementSpeed() < 330
    then
        if J.IsValidHero(botTarget) and J.CanKillTarget(botTarget, bot:GetAttackDamage() * 2.5, DAMAGE_TYPE_PHYSICAL) then
            return true
        end
        for _, enemy in pairs(nEnemysHeroes) do
            if J.IsValidHero(enemy) and J.CanKillTarget(enemy, bot:GetAttackDamage() * 2.5, DAMAGE_TYPE_PHYSICAL) then
                if not J.IsValidHero(botTarget) then
                    bot:SetTarget(enemy)
                end
                return true
            end
        end
    end
    return false
end

function X.GetUnitDesire(nRadius)
    local unitList = GetUnitList(UNIT_LIST_ENEMIES)
    for _, unit in pairs(unitList) do
        if J.IsValid(unit)
            and not unit:IsBuilding()
            and J.IsInRange(bot, unit, nRadius)
        then
            local sUnitName = unit:GetUnitName()
            local unitDamage = 0
            local bIsTargetingThisBot = J.IsChasingTarget(unit, bot) or unit:GetAttackTarget() == bot

            if not unit:HasModifier('modifier_arc_warden_tempest_double') and J.IsSuspiciousIllusion(unit) then
                local tIllusions = J.GetSameUnitType(bot, 1600, sUnitName, false)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tIllusions, 5.0)
                local illusionDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if illusionDamage / botHealth > 0.5 then
                    if illusionDamage / botHealth > 0.65 then return 0.9 else return 0.75 end
                end
            elseif string.find(sUnitName, 'warlock_golem') and bIsTargetingThisBot then
                local tWarlockGolems = J.GetSameUnitType(bot, 1600, sUnitName, false)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tWarlockGolems, 5.0)
                local golemsDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if golemsDamage / botHealth > 0.45 then return 0.9 end
            elseif string.find(sUnitName, 'spiderlings') and bIsTargetingThisBot and not J.IsInTeamFight(bot, 1600) then
                local tSpiderlings = J.GetSameUnitType(bot, 1600, sUnitName, true)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tSpiderlings, 5.0)
                local spiderlingsDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if spiderlingsDamage / botHealth > 0.25 then return 0.75 end
            elseif string.find(sUnitName, 'eidolon') and bIsTargetingThisBot and not J.IsInTeamFight(bot, 1600) then
                local tEidolons = J.GetSameUnitType(bot, 1600, sUnitName, true)
                unitDamage = J.GetUnitListTotalAttackDamage(bot, tEidolons, 5.0)
                local eidolonDamage = bot:GetActualIncomingDamage(unitDamage, DAMAGE_TYPE_PHYSICAL) - botHealthRegen * 5.0
                if eidolonDamage / botHealth > 0.25 then return 0.9 end
            end
        end
    end
    return 0
end

function X.RetreatWhenTowerTargetedDesire()
    if DotaTime() > 10 * 60 or J.IsInTeamFight(bot, 1600) then
        return 0
    end

    local nEnemyTowers = bot:GetNearbyTowers(800, true)

    if J.IsValidBuilding(nEnemyTowers[1]) and not J.IsPushing(bot) then
        if J.IsGoingOnSomeone(bot) then
            if J.IsValidHero(botTarget)
                and not J.IsSuspiciousIllusion(botTarget)
                and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
                and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nDamage = bot:GetEstimatedDamageToTarget(true, botTarget, 5.0, DAMAGE_TYPE_ALL) * 1.2
                nDamage = botTarget:GetActualIncomingDamage(nDamage, DAMAGE_TYPE_ALL)
                if nDamage / botTarget:GetHealth() < 0.88 then
                    return 0.9
                end
            end
        end

        if nEnemyTowers[1]:GetAttackTarget() == bot and not Strategy.CanTankTowerDamage(bot, nEnemyTowers[1]) then
            return 0.9
        end
    end

    return 0
end

local enemyPids = nil;
function X.ShouldRun()
    if bot:HasModifier('modifier_medusa_stone_gaze_facing') 
	then
		AttackTarget=bot:GetAttackTarget()
		if AttackTarget~=nil and AttackTarget:GetUnitName() == "npc_dota_hero_medusa"  
		and J.IsOtherAllyCanKillTarget( bot, AttackTarget )
		then
			
		else  
			return 3.33
		end
	end
    
		
	if bot:IsChanneling() 
    or not bot:IsAlive()
    then
        return 0
    end	   
    
    local botMode     = bot:GetActiveMode();
    local hEnemyHeroList = J.GetEnemyList(bot,1600);
    local hAllyHeroList  = J.GetAllyList(bot,1600);
    local enemyFountainDistance = J.GetDistanceFromEnemyFountain(bot);
    local enemyAncient = GetAncient(GetOpposingTeam());
    local enemyAncientDistance = GetUnitToUnitDistance(bot,enemyAncient);
    local aliveEnemyCount = J.GetNumOfAliveHeroes(true)
    local rushEnemyTowerDistance = 250;

    if enemyFountainDistance < 1000
    then
        return 2;
    end

    if bot:DistanceFromFountain() < 200
		and botMode ~= BOT_MODE_RETREAT
		and ( J.GetHP(bot) + J.GetMP(bot) < 1.7 )
	then
		return 3;
	end

    -- Early anti-tower-dive guard (under Lv6): ONLY trigger when actually diving under an enemy tower
    -- or deep past enemy T1 while injured — NEVER trigger 1.1 hard-flee at 90% HP in normal mid/sidelane trades!
    if botLevel < 6
		and DotaTime() > 30
		and DotaTime() < 8 * 60
		and ((#C.enemyTowers1200 >= 1 and J.IsValidBuilding(C.enemyTowers1200[1]) and GetUnitToUnitDistance(bot, C.enemyTowers1200[1]) <= 950)
			or (enemyFountainDistance < 5800 and botHP < 0.65))
	then
		if botTarget ~= nil and botTarget:IsHero()
		   and J.GetHP(botTarget) > 0.35
		   and (  not J.IsInRange(bot,botTarget,bot:GetAttackRange() + 150) 
				  or not J.CanKillTarget(botTarget, bot:GetAttackDamage() * 2.33, DAMAGE_TYPE_PHYSICAL) )
		then
			return 2.88;
		end
	end

    for _, enemyHero in pairs(nEnemyHeroes) do
        if J.IsValidHero(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local enemyHeroAttackRange = enemyHero:GetAttackRange()
            if (enemyHero:HasModifier('modifier_muerta_pierce_the_veil_buff') and J.IsInRange(bot, enemyHero, enemyHeroAttackRange) and botHP < 0.5) then
                local fModifierTime = J.GetModifierTime(enemyHero, 'modifier_muerta_pierce_the_veil_buff')
                if enemyHero:GetEstimatedDamageToTarget(false, bot, fModifierTime, DAMAGE_TYPE_MAGICAL) >= (botHealth + botHealthRegen * fModifierTime) then
                    return fModifierTime
                end
            elseif (enemyHero:HasModifier('modifier_bristleback_active_conical_quill_spray') and J.IsInRange(bot, enemyHero, 400) and not enemyHero:IsFacingLocation(botLocation, 70)) then
                return 3
            end
        end
    end

    local nEnemyTowers = bot:GetNearbyTowers(898, true);
	local nEnemyBrracks = bot:GetNearbyBarracks(800,true);
	
	if #nEnemyBrracks >= 1 and aliveEnemyCount >= 2 and #hEnemyHeroList >= #hAllyHeroList
	then
		if #nEnemyTowers >= 2
		   or enemyAncientDistance <= 1314
		   or enemyFountainDistance <= 2828
		then
			return 2;
		end
	end
    if nEnemyTowers[1] ~= nil and botLevel < 16 and not Strategy.CanTankTowerDamage(bot, nEnemyTowers[1])
	then
		if nEnemyTowers[1]:HasModifier("modifier_invulnerable") and aliveEnemyCount > 1
		then
			return 2.5;
		end
		
		local safeWipeBasePush = (aliveEnemyCount == 0
			and not nEnemyTowers[1]:HasModifier("modifier_invulnerable")
			and not nEnemyTowers[1]:HasModifier("modifier_backdoor_protection_active")
			and botHP >= 0.38
			and #hAllyHeroList >= 2)
		if  not safeWipeBasePush
			and enemyAncientDistance > 2100
			and enemyAncientDistance < GetUnitToUnitDistance(nEnemyTowers[1],enemyAncient) - rushEnemyTowerDistance
		then
			local nTarget = J.GetProperTarget(bot);
			if nTarget == nil
			then
				return 3.9;
			end
			
			if J.IsValidHero(nTarget) and aliveEnemyCount > 2
			then
				
				local assistAlly = false;
				
				for _,ally in pairs(hAllyHeroList)
				do
					if GetUnitToUnitDistance(ally,nTarget) <= ally:GetAttackRange() + 100
						and (ally:GetAttackTarget() == nTarget or ally:GetTarget() == nTarget)
					then
						assistAlly = true;
						break;
					end
				end
				
				if not assistAlly 
				then
					return 2.5;
				end
				
			end
		end
    end
        
	-- 前期谨慎冲塔
	if botLevel <= 10 and DotaTime() > 0
    and (#hEnemyHeroList > 0 or bot:GetHealth() < 800)
    then
        local nLongEnemyTowers = bot:GetNearbyTowers(1200, true);
        if bot:GetAssignedLane() == LANE_MID
        then
            nLongEnemyTowers = bot:GetNearbyTowers(1100, true);
            nEnemyTowers     = bot:GetNearbyTowers(980, true);
        end
        if ( botLevel <= 5 or DotaTime() < 5 * 60 )
            and nEnemyTowers[1] ~= nil
        then
            return 2;
        end
        if botLevel <= 9
            and nEnemyTowers[1] ~= nil
            and nEnemyTowers[1]:CanBeSeen()
            and nEnemyTowers[1]:GetAttackTarget() == bot
            and #hAllyHeroList <= 1
        then
            return 2;
        end
    end

    if #hAllyHeroList <= 1 
    and botMode ~= BOT_MODE_TEAM_ROAM
    and botMode ~= BOT_MODE_LANING
    and botMode ~= BOT_MODE_RETREAT
    and ( botLevel <= 1 or botLevel > 5 ) 
    and bot:DistanceFromFountain() > 1400
    then
        if enemyPids == nil then
            enemyPids = GetTeamPlayers(GetOpposingTeam())
        end	
        local enemyCount = 0
        for i = 1, #enemyPids do
            local info = GetHeroLastSeenInfo(enemyPids[i])
            if info ~= nil then
                local dInfo = info[1]; 
                if dInfo ~= nil and dInfo.time_since_seen < 2.0  
                    and GetUnitToLocationDistance(bot,dInfo.location) < 1000 
                then
                    enemyCount = enemyCount +1;
                end
            end	
        end
        if (enemyCount >= 4 or #hEnemyHeroList >= 4) 
            and botMode ~= BOT_MODE_ATTACK
            and botMode ~= BOT_MODE_TEAM_ROAM
            and bot:GetCurrentMovementSpeed() > 300
        then
            local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
            if #nNearByHeroes < 2
            then
                return 4;
            end
        end	
        if  botLevel >= 9 and botLevel <= 17  
            and (enemyCount >= 3 or #hEnemyHeroList >= 3) 
            and botMode ~= BOT_MODE_LANING
            and bot:GetCurrentMovementSpeed() > 300
        then
            local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
            if #nNearByHeroes < 2
            then
                return 3;
            end
        end
        local nEnemy = bot:GetNearbyHeroes(800,true,BOT_MODE_NONE);
        for _,enemy in pairs(nEnemy) do
            if J.IsValid(enemy)
                and enemy:GetUnitName() == "npc_dota_hero_necrolyte"
                and enemy:GetMana() >= 200
                and J.GetHP(bot) < 0.45
                and enemy:IsFacingLocation(bot:GetLocation(),20)
            then
                return 3;
            end
        end
	end

    if J.Utils.HasModifierContainsName(bot, "warlock_golem") then
        local nUnits = GetUnitList(UNIT_LIST_ENEMIES)
        for _, unit in pairs(nUnits) do
            if J.IsValid(unit)
                and J.IsInRange(bot, unit, unit:GetAttackRange() + 400)
            then
                if ((J.GetHP(bot) < J.GetHP(unit) and J.GetHP(bot) < 0.75) or J.GetHP(bot) < 0.5) then
                    return 3
                end
            end
        end
    end

    if botLevel < 10
        and bot:GetAttackDamage() < 133
        and J.IsValid(botTarget)
        and botTarget:IsAncientCreep()
        and #nAllyHeroes <= 1
        and bot:DistanceFromFountain() > 3000
    then
        return 6.21
    end

    if J.IsRealInvisible(bot)
        and not J.IsEarlyGame()
        and J.IsRetreating(bot)
        and bot:GetActiveModeDesire() > 0.4
        and #nAllyHeroes <= 1
        and J.IsValidHero(nEnemyHeroes[1])
        and botName ~= "npc_dota_hero_riki"
        and botName ~= "npc_dota_hero_bounty_hunter"
        and botName ~= "npc_dota_hero_slark"
        and J.GetDistanceFromAncient(bot, false) < J.GetDistanceFromAncient(nEnemyHeroes[1], false)
    then
        return 5
    end

    return 0
end

function X.ConsiderCompleteItem()
    local nTeamFightLocation = J.GetTeamFightLocation(bot)
    if nTeamFightLocation == nil and #nEnemyHeroes == 0 and bot:DistanceFromFountain() < 4400 and not bot:HasModifier('modifier_fountain_aura_buff') then
        if J.Item.GetEmptyInventoryAmount(bot) == 0 then
            -- check if stash has recipe
            local bRecipeInStash = false
            local sItemRecipe = ''
            for i = 9, 14 do
                local hStashItem = bot:GetItemInSlot(i)
                if hStashItem then
                    if string.find(hStashItem:GetName(), 'item_recipe') then
                        sItemRecipe = hStashItem:GetName()
                        bRecipeInStash = true
                        break
                    end
                end
            end

            if bRecipeInStash then
                local sItemName = string.gsub(sItemRecipe, '_recipe', '')
                local tItemComponents = GetItemComponents(sItemName)[1]
                local count = 0
                for i = 0, 14 do
                    local hItem = bot:GetItemInSlot(i)
                    if hItem and not hItem:IsCombineLocked() then
                        local sItemName_ = hItem:GetName()
                        if i <= 8 and string.find(sItemName_, 'recipe') then
                            return 0
                        end
                        for j = 1, #tItemComponents do
                            if sItemName_ == tItemComponents[j] then
                                count = count + 1
                            end
                        end
                    end
                end

                if count > 0 and count == #tItemComponents then
                    return BOT_MODE_DESIRE_ABSOLUTE * 1.5
                end
            end
        end
    end
    return 0
end

-- ============================================================================
-- Lua replication of CDOTA_BotMode_Retreat::Think (server.dll @ 0x1824b81c0)
-- Ensures 100% Lua control with zero C++ fallback across all heroes!
-- ============================================================================
local function HasEnemyInvisThreat()
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
		if J.IsValidHero(enemy) then
			local n = enemy:GetUnitName() or ""
			if n == 'npc_dota_hero_riki' or n == 'npc_dota_hero_bounty_hunter' or n == 'npc_dota_hero_clinkz'
			or n == 'npc_dota_hero_nyx_assassin' or n == 'npc_dota_hero_weaver' or n == 'npc_dota_hero_mirana'
			or n == 'npc_dota_hero_sand_king' or n == 'npc_dota_hero_templar_assassin' or n == 'npc_dota_hero_treant'
			or n == 'npc_dota_hero_invoker' or n == 'npc_dota_hero_broodmother' then
				return true
			end
			for slot = 0, 5 do
				local it = enemy:GetItemInSlot(slot)
				if it ~= nil then
					local iname = it:GetName()
					if iname == 'item_invis_sword' or iname == 'item_silver_edge' or iname == 'item_glimmer_cape' then
						return true
					end
				end
			end
		end
	end
	return false
end

local function FindNearbyHealingAlly(botLoc)
	local bestAlly = nil
	local bestDist = 3000
	for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if J.IsValidHero(ally) and ally ~= bot and not ally:IsIllusion() then
			local d = GetUnitToUnitDistance(bot, ally)
			if d < bestDist and d > 250 then
				local hasHealItem = false
				for slot = 0, 5 do
					local it = ally:GetItemInSlot(slot)
					if it ~= nil and (it:GetCooldownTimeRemaining() or 99) <= 2.0 then
						local iname = it:GetName()
						if iname == 'item_mekansm' or iname == 'item_guardian_greaves'
						or iname == 'item_flask' or iname == 'item_spirit_vessel' or iname == 'item_urn_of_shadows' then
							hasHealItem = true
							break
						end
					end
				end
				if hasHealItem and #J.GetEnemiesNearLoc(ally:GetLocation(), 1400) == 0 then
					bestDist = d
					bestAlly = ally
				end
			end
		end
	end
	return bestAlly
end

function Think()
	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsChanneling() or J.CanNotUseActionExceptQueue(bot) then
		return
	end

	local fountain = J.GetTeamFountain()
	if fountain == nil then return end
	local botLoc = bot:GetLocation()
	local distFountain = GetUnitToLocationDistance(bot, fountain)

	-- 1. Inside fountain: drop duplicate/excess Gems (mirrors C++ 0x1824b81c0) & stay inside regen aura
	if distFountain <= 600 then
		local gems = {}
		for slot = 0, 8 do
			local it = bot:GetItemInSlot(slot)
			if it ~= nil and it:GetName() == 'item_gem' then
				gems[#gems + 1] = it
			end
		end
		if #gems > 1 or (#gems == 1 and not HasEnemyInvisThreat() and bot:GetActiveModeDesire() < 0.5) then
			bot:Action_DropItem(gems[#gems], fountain)
			return
		end
		if distFountain > 220 then
			bot:Action_MoveToLocation(fountain)
		end
		return
	end

	-- 2. Low-urgency retreat (<50% HP, desire <= 0.5): regroup toward a safe nearby ally with healing items (C++ 0x1824a5e40)
	local curDesire = bot:GetActiveModeDesire() or 0
	if curDesire <= 0.5 and J.GetHP(bot) < 0.50 then
		local healer = FindNearbyHealingAlly(botLoc)
		if healer ~= nil then
			bot:Action_MoveToLocation(healer:GetLocation())
			return
		end
	end

	-- 3. Default retreat vector toward allied fountain, nudging slightly away from immediate close pursuers (<850u)
	local targetLoc = fountain
	local nearEnemies = bot:GetNearbyHeroes(850, true, BOT_MODE_NONE) or {}
	if #nearEnemies > 0 then
		local toFountain = J.VectorTowards(botLoc, fountain, 700)
		local avgEnemyX, avgEnemyY, eCount = 0, 0, 0
		for _, e in ipairs(nearEnemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) then
				local el = e:GetLocation()
				avgEnemyX = avgEnemyX + el.x
				avgEnemyY = avgEnemyY + el.y
				eCount = eCount + 1
			end
		end
		if eCount > 0 then
			local eCenter = Vector(avgEnemyX / eCount, avgEnemyY / eCount, botLoc.z)
			local awayFromEnemy = J.VectorAway(botLoc, eCenter, 700)
			-- Blend 70% toward fountain + 30% away from enemy cluster so we never run straight into pursuers
			local blended = Vector(
				toFountain.x * 0.7 + awayFromEnemy.x * 0.3,
				toFountain.y * 0.7 + awayFromEnemy.y * 0.3,
				botLoc.z
			)
			if IsLocationPassable(blended) then
				targetLoc = blended
			end
		end
	end

	bot:Action_MoveToLocation(targetLoc)
end

return X
