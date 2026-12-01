-- Load probe (which files stop at load: 20 'error in error handling' at every start).
print('[Load] mode_retreat_generic start')
local Objectives = require(GetScriptDirectory()..'/FunLib/objectives')
local X = {}

local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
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
                    if string.find(name, 'tower') then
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

-- Why this bot retreats: the branch that set the desire (RWhy), summed
-- while the retreat mode is on, printed every 5 game minutes:
--   [Score] retreat why spectre: enemies near (formula) 34 s, fight hint 20 s, ...
local rWhy = '?'
local function RWhy(w) rWhy = w end
local whyT, whyLastT, whySlot = {}, nil, nil
local function TallyWhy(res)
    local now = DotaTime()
    if whyLastT and bot:GetActiveMode() == BOT_MODE_RETREAT then
        local dt = math.min(1, now - whyLastT)
        if dt > 0 then whyT[bot._rwhyLast or '?'] = (whyT[bot._rwhyLast or '?'] or 0) + dt end
    end
    whyLastT = now
    bot._rwhyLast = rWhy
    local slot = math.floor(now / 300)
    if whySlot == nil then whySlot = slot
    elseif slot > whySlot then
        whySlot = slot
        local list = {}
        for k, v in pairs(whyT) do if v >= 1 then table.insert(list, { k = k, v = v }) end end
        table.sort(list, function(a, b) return a.v > b.v end)
        local parts = {}
        for i = 1, math.min(6, #list) do table.insert(parts, string.format('%s %d s', list[i].k, list[i].v)) end
        if #parts > 0 then print('[Score] retreat why '..bot:GetUnitName():gsub('npc_dota_hero_', '')..': '..table.concat(parts, ', ')) end
        whyT = {}
    end
end

-- All enemies dead, nothing hitting us, at their base: finish the throne
-- (Gyrocopter at 5% teleported home from it with no enemy alive, 9106279973).
local function FinishingTheBase()
    for _, pid in pairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(pid) then return false end
    end
    if bot:WasRecentlyDamagedByTower(2.0) or bot:WasRecentlyDamagedByCreep(1.5) then return false end
    local anc = GetAncient(GetOpposingTeam())
    return anc ~= nil and GetUnitToUnitDistance(bot, anc) < 3500
end
function GetDesire()
    rWhy = '?'
    -- No camp it can afford for HP, under 55%: heal instead of standing.
    if J.GetPosition(bot) <= 3 and not J.IsInLaningPhase() and J.GetHP(bot) < 0.55
    and DotaTime() - (bot._noCampHPT or -math.huge) < 3 then
        RWhy('heal: every camp costs too much HP')
        pcall(TallyWhy, 0.6)
        return 0.6
    end
    local okF, finishing = pcall(FinishingTheBase)
    if okF and finishing then
        RWhy('none: finishing their base')
        pcall(TallyWhy, 0)
        return BOT_MODE_DESIRE_NONE
    end
    -- Hurt before the lane: fountain, then TP (Objectives.LaneReset).
    local okR, reset = pcall(Objectives.LaneReset, bot)
    if okR and reset then
        RWhy('reset before the lane')
        pcall(TallyWhy, 0.85)
        return 0.85
    end
    local resOut = GetDesireOuter()
    pcall(TallyWhy, resOut)
    bot._retreatDesireNow, bot._retreatDesireT = resOut, DotaTime()
    return resOut
end

-- The engine kept the retreat on while it wanted nothing: "no retreat
-- wanted (mode lingers)" 37 s for Spectre, 41 s for Enigma by 10:00 of
-- 9113222904, each a walk away from the lane. In the laning stage such a
-- retreat plays the lane instead (LanePlay), out of it the normal step.
local LanePlayLib
local function LingerLane()
    if (bot._retreatDesireNow or 1) > 0.05 or DotaTime() - (bot._retreatDesireT or -math.huge) > 1 then return false end
    if not J.IsInLaningPhase() then return false end
    if LanePlayLib == nil then
        local ok, LP = pcall(require, GetScriptDirectory()..'/FunLib/lane_play')
        LanePlayLib = ok and LP or false
    end
    if not LanePlayLib then return false end
    if LanePlayLib.UseSupportThink and LanePlayLib.UseSupportThink(bot) then
        LanePlayLib.SupportThink(bot)
        return true
    elseif LanePlayLib.UseCoreThink and LanePlayLib.UseCoreThink(bot) then
        LanePlayLib.CoreThink(bot)
        return true
    end
    return false
end

function GetDesireOuter()
    -- local cacheKey = 'GetRetreatDesire'..tostring(bot:GetPlayerID())
    -- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35 * (1 + Customize.ThinkLess))
    -- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end
    local res = GetDesireHelper()
    if rWhy == '?' then RWhy(res <= 0 and 'no retreat wanted (mode lingers)' or 'unlabelled') end
    -- Laning: the default formula adds up "more enemies than allies", "each
    -- hero hitting me" and "we aren't stronger", so in a 2v1 lane any harass
    -- at 70% HP beat the lane desire (WK spent 24% of the first 10 minutes
    -- retreating). Without real danger it stays under the lane (0.4): HP over
    -- 45%, the fight check says they don't kill us within 3 s, no tower on us.
    -- Real danger comes from the fight hint below.
    if res > 0.4 and J.IsInLaningPhase() and J.GetHP(bot) > 0.45 and not bot:WasRecentlyDamagedByTower(1.5) then
        local c = bot._combat
        if not (c and c.ttkThem and c.ttkThem <= 3) then res = 0.4 end
    end
    -- J.Utils.SetCachedVars(cacheKey, res)
    -- Fight value (FunLib/objectives.lua): leave fights that cost more than they bring.
    local ok, hint = pcall(Objectives.FightHint, bot)
    if ok and hint and hint > res then res = hint RWhy('fight hint') end
    -- Laning: a last hit or deny ready right now (in range, dies to one hit)
    -- goes first unless it's real danger (WK stepped back from one hit of
    -- Grimstroke and Grimstroke denied the creep).
    -- A retreat that won holds 2.5 s (no last-hit pull-back inside it), and
    -- a last-hit pull-back holds 1.5 s: Legion flipped retreat/laning every
    -- second at his tower for 8 s ("dithers 8 s within 119: retreat>laning>
    -- retreat>..."), neither walking out nor hitting, and died 4 times by
    -- 10:00 (9102662640).
    local now = DotaTime()
    local hold = bot._retreatHold
    if hold and now < hold.untilT then
        if hold.kind == 'retreat' then
            if hold.val > res then RWhy('hold after a retreat') end
            return math.max(res, hold.val)
        end
        if hold.kind == 'lasthit' and res < 0.75 then return 0.3 end
    end
    if res > 0.3 and J.IsInLaningPhase() and J.GetHP(bot) > 0.35 and not bot:IsChanneling() then
        local c = bot._combat
        local danger = c and c.ttkThem and c.ttkThem <= 2
        -- Being hit by a hero under 60% HP is danger too: Crystal Maiden
        -- last hit at 26% inside Pudge's Rot ("they kill us in 3.0 s") and
        -- died (a human Pudge, 9105594922, 2:50).
        if bot:WasRecentlyDamagedByAnyHero(1.5) and J.GetHP(bot) < 0.6 then danger = true end
        if not danger and LastHitReady() then
            bot._retreatHold = { kind = 'lasthit', untilT = now + 1.5 }
            return 0.3
        end
    end
    if res >= 0.45 and bot:GetActiveMode() ~= BOT_MODE_RETREAT then
        bot._retreatHold = { kind = 'retreat', untilT = now + 2.5, val = math.min(res, 0.7) }
    end
    return res
end

function LastHitReady()
    local dmg = bot:GetAttackDamage()
    local reach = bot:GetAttackRange() + 100
    for _, enemy in ipairs({ true, false }) do
        for _, cr in pairs(bot:GetNearbyLaneCreeps(reach, enemy)) do
            if J.IsValid(cr) and J.CanBeAttacked(cr) and (enemy or J.GetHP(cr) < 0.5) then
                local delay = J.GetAttackProDelayTime(bot, cr)
                if J.WillKillTarget(cr, dmg, DAMAGE_TYPE_PHYSICAL, delay) then return true end
            end
        end
    end
    return false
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

    if DotaTime() < 0 and botHP < 1 then
        for _, enemy in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemy) and not enemy:IsBot() then
                RWhy('hurt before the horn, human near')
                return RemapValClamped(botHP, 1, 0.1, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
            end
        end
    end

    if botHP < 0.3 and #nEnemyHeroes >= 2 and bot:WasRecentlyDamagedByAnyHero(1) then
        RWhy('low HP, 2+ enemies')
        return RemapValClamped(botHP, 0.5, 0, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end
    if X.LowChanceToRun() then
        RWhy('low chance to run')
        return BOT_MODE_DESIRE_MODERATE
    end

    -- Not part of actual retreat
    if (botName == 'npc_dota_hero_lone_druid' and DotaTime() > 25 and DotaTime() < fRetreatFromRoshanTime + 6.5) then
        RWhy('lone druid roshan')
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
            RWhy('lone druid aegis')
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
            RWhy('after roshan')
            return BOT_MODE_DESIRE_MODERATE
        end
    end

    if bot:HasModifier('modifier_fountain_fury_swipes_damage_increase')
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_skeleton_king_reincarnation_scepter_active'))
        or (not bTeamFight and J.IsTargetedByEnemyWithModifier(nEnemyHeroes, 'modifier_item_helm_of_the_undying_active'))
    then
        RWhy('swipes or an undying enemy')
        return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_VERYLOW, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if (bot:HasModifier('modifier_doom_bringer_doom_aura_enemy') and (#nEnemyHeroes > 0 or #nEnemyHeroes > #nAllyHeroes + 1))
        or (bot:HasModifier('modifier_razor_static_link_debuff') and J.IsUnitNearby(bot ,nEnemyHeroes, 700, 'npc_dota_hero_razor', true) and #nEnemyHeroes >= #nAllyHeroes)
        or (bot:HasModifier('modifier_ursa_fury_swipes_damage_increase') and not bTeamFight and J.IsUnitNearby(bot, nEnemyHeroes, 700, 'npc_dota_hero_ursa', true))
        or (bot:HasModifier('modifier_ice_blast') and not bTeamFight and #nEnemyHeroes > #nAllyHeroes)
    then
        RWhy('debuff (doom, static link, swipes, ice blast)')
        return RemapValClamped(botHP, 0.9, 0.6, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
    end

    if botName == 'npc_dota_hero_huskar' and not bot:HasModifier('modifier_item_spirit_vessel_damage') then
        local hAbility = bot:GetAbilityByName('huskar_berserkers_blood')
        if hAbility and hAbility:IsTrained() and hAbility:GetLevel() >= 3 then
            if botHP > 0.2 and botHealthRegen > 30 then botHP = 1 end
            if botHP < 0.3 and (#nEnemyHeroes == 0 and J.HasItem(bot, 'item_armlet')) then botHP = 1 end
        end
    end

    if ((botMP < 0.4) and bot:DistanceFromFountain() <= 4000 and not bTeamFight) then
        RWhy('low mana near base')
        return RemapValClamped(botHP, 0.9, 0.2, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
    end

    if bot:HasModifier('modifier_fountain_aura_buff') then
        if botHP <= 0.9 or (botMP <= 0.8 and botName ~= 'npc_dota_hero_huskar') then
            RWhy('healing at the fountain')
            return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_ABSOLUTE)
        end

        if (#nEnemyHeroes > #nAllyHeroes) and not bWeAreStronger and not J.CanBeAttacked(hTeamAncient)
        then
            RWhy('at the fountain, outnumbered')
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

        if creepDamage / (botHealth + botHealthRegen * 3.0) > 0.15 then
            RWhy('creeps hitting')
            return RemapValClamped(botHP, 0.9, 0.5, BOT_MODE_DESIRE_HIGH, BOT_MODE_DESIRE_VERYHIGH)
        end
    end

    -- should directly run
    if bot:IsAlive() then
        if fCurrentRunTime ~= 0 and DotaTime() < fCurrentRunTime + fShouldRunTime then
            RWhy('should run')
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        else
            fCurrentRunTime = 0
        end

        fShouldRunTime = X.ShouldRun()
        if fShouldRunTime ~= 0 then
            if fCurrentRunTime == 0 then
                fCurrentRunTime = DotaTime()
            end
            RWhy('should run')
            return BOT_MODE_DESIRE_ABSOLUTE * 1.1
        end
    end

    -- try complete items
    local nCompletItemDesire = X.ConsiderCompleteItem()
    if nCompletItemDesire > 0 then
        RWhy('complete an item')
        return nCompletItemDesire
    end

    -- ==== nearby counts (reusing context + last-seen augmentation) ====
    local nEnemyNearbyCount = #nEnemyHeroes
    local nAllyNearbyCount  = #nAllyHeroes

    local unseenCount = 0
    for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
        if IsHeroAlive(id) then
            local info = GetHeroLastSeenInfo(id)
            if info ~= nil then
                local dInfo = info[1]
                if dInfo ~= nil and GetUnitToLocationDistance(bot, dInfo.location) <= 3200 and dInfo.time_since_seen <= 5.0 then
                    unseenCount = unseenCount + 1
                end
            end
        end
    end
    if unseenCount > #nEnemyHeroes then nEnemyNearbyCount = unseenCount end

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
        -- Effective HP with Mana Shield: each point of mana soaks ~2 damage.
        -- (It was "HP minus mana" weighted 20% and mana 80%: the shield
        -- drains mana, so Medusa at full HP retreated - 17-38% of her first
        -- 20 minutes in 9102358727, 70 last hits and 5.2k at 20:00.)
        local shield = bot:HasModifier('modifier_medusa_mana_shield')
        local k = shield and 2.0 or 0
        local eff    = bot:GetHealth() + bot:GetMana() * k
        local effMax = bot:GetMaxHealth() + bot:GetMaxMana() * k
        nHealth = math.min(1, eff / math.max(1, effMax) + (botHealthRegen * 5.0 / bot:GetMaxHealth()))
    elseif botName == 'npc_dota_hero_huskar' then
        nHealth = botHP
    else
        nHealth = botHP * 0.8 + botMP * 0.2
    end

    local nDesire = 1 - ((nHealth + 1 - (1 - nHealth) ^ 4) / 2)

    -- By strength, not heads, out of the laning stage: the "+0.19 per extra
    -- enemy seen within 3200 in 5 s, +0.25 unless WeAreStronger" terms pull
    -- a lone carry off its farm at half HP whenever an enemy showed up,
    -- whoever wins there (Spectre retreated 19-29% of 5-15 min, Sven up to
    -- 25%, 9105791662). They count only where FightAt (this hero, fog
    -- enemies included) says we don't win; real danger comes from the fight
    -- hint (Objectives.FightHint) either way.
    local bCountEnemies = true
    if not J.IsInLaningPhase() and nEnemyNearbyCount > 0 and Objectives and Objectives.FightAt then
        local okF, r = pcall(Objectives.FightAt, botLocation, bot, false, true)
        if okF and r and r >= 1.3 then bCountEnemies = false end
    end
    RWhy(bCountEnemies and nEnemyNearbyCount > 0 and 'enemies near (formula)' or 'low HP (formula)')

    if nEnemyNearbyCount > 0 and bCountEnemies then
        if nEnemyNearbyCount - nAllyNearbyCount > 0 then
            nDesire = nDesire + (nEnemyNearbyCount - nAllyNearbyCount) * (0.75 / 4)
            if J.IsInLaningPhase() then
                nDesire = nDesire + (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot)) * (0.75 / 4)
            end
        end

        if not bWeAreStronger and nEnemyNearbyCount >= nAllyNearbyCount then nDesire = nDesire + 0.25 end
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
        if not bot:WasRecentlyDamagedByAnyHero(3.0)
            and botHP > 0.25
            and bot:DistanceFromFountain() > 4000
            and (#J.GetHeroesTargetingUnit(nEnemyHeroes, bot) == 0)
        then
            nDesire = nDesire - 0.75
        end
    end

    -- nDesire = nDesire + X.GetUnitDesire(1200) -- (left commented as original)
    nDesire = nDesire + X.RetreatWhenTowerTargetedDesire()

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

        if nEnemyTowers[1]:GetAttackTarget() == bot then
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

    if botLevel < 6
		and DotaTime() > 30
		and DotaTime() < 8 * 60
		and enemyFountainDistance < 8111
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
    if nEnemyTowers[1] ~= nil and botLevel < 16
	then
		if nEnemyTowers[1]:HasModifier("modifier_invulnerable") and aliveEnemyCount > 1
		then
			return 2.5;
		end
		
		if  enemyAncientDistance > 2100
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


-- Retreat movement (the default one walked straight to the fountain past the
-- enemies): towards a safe tower or the fountain, bending away from enemies.
function Think()
	if J.CanNotUseAction(bot) then return end
	local okR, did = pcall(Objectives.LaneResetThink, bot)
	if okR and did then return end
	local okL, laned = pcall(LingerLane)
	if okL and laned then return end
	local ok, loc = pcall(Objectives.RetreatStep, bot)
	if ok and loc then
		bot:Action_MoveToLocation(loc)
	else
		bot:Action_MoveToLocation(J.GetTeamFountain())
	end
end

-- Per-mode timing (FunLib/prof).
local __Prof = require(GetScriptDirectory()..'/FunLib/prof')
if GetDesire then GetDesire = __Prof.Wrap('retreat', GetDesire) end
if Think then Think = __Prof.Wrap('retreat think', Think) end
print('[Load] mode_retreat_generic end')



return X
