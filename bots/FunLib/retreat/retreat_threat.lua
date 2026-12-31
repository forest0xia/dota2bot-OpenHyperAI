local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')

local M = {}

function M.ScanDroppedForAegis(bot, radius)
    for _, dropped in pairs(GetDroppedItemList()) do
        if dropped and dropped.item:GetName() == 'item_aegis'
           and GetUnitToLocationDistance(bot, dropped.location) < radius
        then
            return true
        end
    end
    return false
end

function M.BuildContext(bot, state)
    -- local cacheKey = 'buildContext'..tostring(bot:GetPlayerID())
    -- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35 * (1 + Customize.ThinkLess))
    -- if cachedVar ~= nil then return cachedVar end

    local C = state.C
    if C == nil then
        C = {}
        state.C = C
    end

    local botName        = state.botName
    local botHealth      = state.botHealth
    local botHealthRegen = state.botHealthRegen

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
    C.aegisNearby1200 = M.ScanDroppedForAegis(bot, 1200)

    -- J.Utils.SetCachedVars(cacheKey, C)
    return C
end

function M.LowChanceToRun(bot, state)
    local nAllyHeroes = state.nAllyHeroes
    local botHP       = state.botHP
    local botTarget   = state.botTarget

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

function M.GetUnitDesire(bot, state, nRadius)
    local botHealthRegen = state.botHealthRegen
    local botHealth      = state.botHealth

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

function M.RetreatWhenTowerTargetedDesire(bot, state)
    local botTarget = state.botTarget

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

function M.ShouldRun(bot, state)
    if bot:HasModifier('modifier_medusa_stone_gaze_facing')
    then
        local AttackTarget = bot:GetAttackTarget()
        if AttackTarget ~= nil and AttackTarget:GetUnitName() == "npc_dota_hero_medusa"
        and J.IsOtherAllyCanKillTarget(bot, AttackTarget)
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

    local C              = state.C
    local botLevel       = state.botLevel
    local botHP          = state.botHP
    local botTarget      = state.botTarget
    local botHealth      = state.botHealth
    local botHealthRegen = state.botHealthRegen
    local botLocation    = state.botLocation
    local botName        = state.botName
    local nAllyHeroes    = state.nAllyHeroes
    local nEnemyHeroes   = state.nEnemyHeroes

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

    -- Early anti-tower-dive guard (under Lv6): ONLY trigger when actually inside untanked enemy tower range
    -- or directly targeted by enemy T1 (NEVER 2.88s 1.10 lock at 850-950u outside tower range or when creeps tank!)
    if botLevel < 6
        and DotaTime() > 30
        and DotaTime() < 8 * 60
    then
        local tw = C.enemyTowers1200[1]
        local bInRealTowerDanger = J.IsValidBuilding(tw)
            and (tw:GetAttackTarget() == bot
                or (GetUnitToUnitDistance(bot, tw) <= 750
                    and not Strategy.HasAlliedMeleeCreepTankingTower(bot, tw)
                    and not Strategy.CanTankTowerDamage(bot, tw)))
        if bInRealTowerDanger or (enemyFountainDistance < 5800 and botHP < 0.60) then
            if botTarget ~= nil and botTarget:IsHero()
               and J.GetHP(botTarget) > 0.35
               and (  not J.IsInRange(bot,botTarget,bot:GetAttackRange() + 150)
                      or not J.CanKillTarget(botTarget, bot:GetAttackDamage() * 2.33, DAMAGE_TYPE_PHYSICAL) )
            then
                return 1.2;
            end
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
        and (#hAllyHeroList <= 1 or nEnemyTowers[1]:GetAttackTarget() == bot or botHP < 0.38)
    then
        if nEnemyTowers[1]:HasModifier("modifier_invulnerable") and aliveEnemyCount > 1 and #hAllyHeroList <= 1
        then
            return 1.8;
        end

        local safeWipeBasePush = (aliveEnemyCount == 0
            and not nEnemyTowers[1]:HasModifier("modifier_invulnerable")
            and not nEnemyTowers[1]:HasModifier("modifier_backdoor_protection_active")
            and botHP >= 0.38
            and #hAllyHeroList >= 2)
        if  not safeWipeBasePush
            and #hAllyHeroList <= 1
            and enemyAncientDistance > 2100
            and enemyAncientDistance < GetUnitToUnitDistance(nEnemyTowers[1],enemyAncient) - rushEnemyTowerDistance
        then
            local nTarget = J.GetProperTarget(bot);
            if nTarget == nil
            then
                return 2.2;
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
                        break
                    end
                end

                if not assistAlly
                then
                    return 1.8;
                end
            end
        end
    end

    -- 前期谨慎冲塔 (only hard-flee if actually targeted by tower OR inside its 720u attack range untanked!)
    if botLevel <= 10 and DotaTime() > 0
    and (#hEnemyHeroList > 0 or bot:GetHealth() < 800)
    then
        local nDangerTowers = bot:GetNearbyTowers(800, true)
        if ( botLevel <= 5 or DotaTime() < 5 * 60 )
            and nDangerTowers[1] ~= nil
            and J.IsValidBuilding(nDangerTowers[1])
            and (nDangerTowers[1]:GetAttackTarget() == bot
                or (GetUnitToUnitDistance(bot, nDangerTowers[1]) <= 720
                    and not Strategy.HasAlliedMeleeCreepTankingTower(bot, nDangerTowers[1])
                    and not Strategy.CanTankTowerDamage(bot, nDangerTowers[1])))
        then
            return 0.85;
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

    local alliesWithin2400 = #J.GetAlliesNearLoc(botLocation, 2400)
    local bInActiveTeamMode = (botMode == BOT_MODE_ATTACK or botMode == BOT_MODE_TEAM_ROAM or botMode == BOT_MODE_ROAM
        or botMode == BOT_MODE_DEFEND_TOWER_TOP or botMode == BOT_MODE_DEFEND_TOWER_MID or botMode == BOT_MODE_DEFEND_TOWER_BOT
        or botMode == BOT_MODE_PUSH_TOWER_TOP or botMode == BOT_MODE_PUSH_TOWER_MID or botMode == BOT_MODE_PUSH_TOWER_BOT)
    if #hAllyHeroList <= 1 and alliesWithin2400 <= 1
    and not (bInActiveTeamMode and botHP >= 0.55)
    and botMode ~= BOT_MODE_LANING
    and botMode ~= BOT_MODE_RETREAT
    and ( botLevel <= 1 or botLevel > 5 )
    and bot:DistanceFromFountain() > 1400
    then
        if state.enemyPids == nil then
            state.enemyPids = GetTeamPlayers(GetOpposingTeam())
        end
        local enemyPids = state.enemyPids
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
            and bot:GetCurrentMovementSpeed() > 300
        then
            local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
            if #nNearByHeroes < 2
            then
                return 1.5;
            end
        end
        if  botLevel >= 9 and botLevel <= 17
            and (enemyCount >= 3 or #hEnemyHeroList >= 3)
            and bot:GetCurrentMovementSpeed() > 300
        then
            local nNearByHeroes = bot:GetNearbyHeroes(700,true,BOT_MODE_NONE);
            if #nNearByHeroes < 2
            then
                return 1.2;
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

function M.HasEnemyInvisThreat()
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

return M
