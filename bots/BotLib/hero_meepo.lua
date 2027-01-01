local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{2,3,6,1,2,2,2,3,3,6,3,1,1,1,6,6},--pos1,2 (ult at 3)
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_wraith_band",
    "item_boots",
    "item_magic_wand",
    "item_power_treads",
    "item_diffusal_blade",
    "item_aghanims_shard",
    "item_blink",
    "item_skadi",--
    "item_nullifier",--
    "item_ultimate_scepter",
    "item_sheepstick",--
    "item_disperser",--
    "item_ultimate_scepter_2",
    "item_swift_blink",--
    -- "item_moon_shard", -- reported to crash the game on Meepo since 7.41
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_wraith_band",
    "item_boots",
    "item_magic_wand",
    "item_power_treads",
    "item_diffusal_blade",
    "item_aghanims_shard",
    "item_blink",
    "item_skadi",--
    "item_sheepstick",--
    "item_ultimate_scepter",
    "item_disperser",--
    "item_ultimate_scepter_2",
    "item_swift_blink",--
    -- "item_moon_shard", -- reported to crash the game on Meepo since 7.41
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",

    "item_wraith_band",
    "item_boots",
    "item_magic_wand",
    "item_power_treads",
    "item_diffusal_blade",
    "item_aghanims_shard",
    "item_blink",
    "item_skadi",--
    "item_ultimate_scepter",
    "item_sheepstick",--
    "item_disperser",--
    "item_ultimate_scepter_2",
    "item_swift_blink",--
    -- "item_moon_shard", -- reported to crash the game on Meepo since 7.41
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_4'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_5'] = sRoleItemsBuyList['pos_3']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_wraith_band",
	"item_quelling_blade",
	"item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

----------------------------------------------
-- EarthBind deduplication across clones
----------------------------------------------
local function IsEarthBindCoveredByClone(location, radius)
    local now = GameTime()
    local checkRadius = radius * 1.5

    for _, member in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
    do
        if member ~= bot
        and J.IsValidHero(member)
        and member:GetUnitName() == 'npc_dota_hero_meepo'
        and member.earth_bind_cast ~= nil
        and (now - member.earth_bind_cast.time) < 2.0
        then
            local dist = GetUnitToLocationDistance(bot, member.earth_bind_cast.location)
            -- Use distance between the two cast locations
            local dx = location.x - member.earth_bind_cast.location.x
            local dy = location.y - member.earth_bind_cast.location.y
            local castDist = math.sqrt(dx * dx + dy * dy)
            if castDist < checkRadius then
                return true
            end
        end
    end

    return false
end

local function RecordEarthBindCast(location)
    bot.earth_bind_cast = {
        time = GameTime(),
        location = location,
    }
end

----------------------------------------------
-- Ability handles (re-fetched in SkillsComplement)
----------------------------------------------
local EarthBind         = bot:GetAbilityByName('meepo_earthbind')
local Poof              = bot:GetAbilityByName('meepo_poof')
local Dig               = bot:GetAbilityByName('meepo_petrify')
-- 7.42: MegaMeepo removed. Divided We Stand gains a shard active (pick up an
-- allied Meepo/creep) with the 'meepo_fling_release' sub-ability to throw it.
local DivideWeStand     = bot:GetAbilityByName('meepo_divided_we_stand')
local Fling             = bot:GetAbilityByName('meepo_fling_release')

local EarthBindDesire, EarthBindLocation
local PoofDesire, PoofTarget
local DigDesire
local DivideWeStandDesire, DivideWeStandTarget
local FlingLocation = nil
local FlingPickupTime = -100

local Meepos = {}

-- Cached per-tick variables
local botTarget
local botHP
local nAllyHeroes
local nEnemyHeroes
local bAttacking

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    -- Re-fetch ability handles each tick for safety
    EarthBind      = bot:GetAbilityByName('meepo_earthbind')
    Poof           = bot:GetAbilityByName('meepo_poof')
    Dig            = bot:GetAbilityByName('meepo_petrify')
    DivideWeStand  = bot:GetAbilityByName('meepo_divided_we_stand')
    Fling          = bot:GetAbilityByName('meepo_fling_release')

    -- Cache per-tick variables
    Meepos       = J.GetMeepos()
    botTarget    = J.GetProperTarget(bot)
    botHP        = J.GetHP(bot)
    nAllyHeroes  = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
    nEnemyHeroes = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)
    bAttacking   = J.IsAttacking(bot)

    PoofDesire, PoofTarget = X.ConsiderPoof()
    if PoofDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnEntity(Poof, PoofTarget)
        return
    end

    DigDesire = X.ConsiderDig()
    if DigDesire > 0
    then
        bot:ActionQueue_UseAbility(Dig)
        return
    end

    -- Throw the carried unit picked up by Divided We Stand (shard).
    if FlingLocation ~= nil
    then
        if J.CanCastAbility(Fling)
        then
            bot:Action_UseAbilityOnLocation(Fling, FlingLocation)
            FlingLocation = nil
            return
        end

        -- Pickup failed or the carried unit was dropped.
        if DotaTime() > FlingPickupTime + 2.0
        then
            FlingLocation = nil
        end
    end

    EarthBindDesire, EarthBindLocation = X.ConsiderEarthBind()
    if EarthBindDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnLocation(EarthBind, EarthBindLocation)
        RecordEarthBindCast(EarthBindLocation)
        return
    end

    DivideWeStandDesire, DivideWeStandTarget = X.ConsiderDivideWeStand()
    if DivideWeStandDesire > 0
    then
        bot:Action_UseAbilityOnEntity(DivideWeStand, DivideWeStandTarget)
        FlingPickupTime = DotaTime()
        return
    end
end

function X.ConsiderEarthBind()
    if not EarthBind:IsFullyCastable()
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, EarthBind:GetCastRange())
    local nCastPoint = EarthBind:GetCastPoint()
	local nRadius = EarthBind:GetSpecialValueInt('radius')
	local nSpeed = EarthBind:GetSpecialValueInt('speed')
    local nModeDesire = bot:GetActiveModeDesire()

    local nEnemyHeroesInRange = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroesInRange)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            local loc = enemyHero:GetLocation()
            if not IsEarthBindCoveredByClone(loc, nRadius) then
                return BOT_ACTION_DESIRE_HIGH, loc
            end
        end
    end

    if J.IsInTeamFight(bot, 1200)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        if nLocationAoE.count >= 2
        then
            if not IsEarthBindCoveredByClone(nLocationAoE.targetloc, nRadius) then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not J.IsTaunted(botTarget)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_meepo_earthbind')
        and nInRangeAlly ~= nil and nInRangeEnemy
        and #nInRangeAlly >= #nInRangeEnemy
        then
            local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
            local loc = botTarget:GetExtrapolatedLocation(nDelay)
            if not IsEarthBindCoveredByClone(loc, nRadius) then
                return BOT_ACTION_DESIRE_HIGH, loc
            end
        end
	end

    if J.IsRetreating(bot)
    and nModeDesire > BOT_ACTION_DESIRE_HIGH
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (botHP < 0.62 and bot:WasRecentlyDamagedByAnyHero(2)))
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        and not nInRangeEnemy[1]:HasModifier('modifier_meepo_earthbind')
        then
            local nDelay = (GetUnitToUnitDistance(bot, nInRangeEnemy[1]) / nSpeed) + nCastPoint
            local loc = nInRangeEnemy[1]:GetExtrapolatedLocation(nDelay)
            if not IsEarthBindCoveredByClone(loc, nRadius) then
                return BOT_ACTION_DESIRE_HIGH, loc
            end
        end
    end

    local nAllyHeroesInRange = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroesInRange)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

        if J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(2.1)
        and not allyHero:IsIllusion()
        and J.GetMP(bot) > 0.48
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
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_meepo_earthbind')
            then
                local nDelay = (GetUnitToUnitDistance(bot, nAllyInRangeEnemy[1]) / nSpeed) + nCastPoint
                local loc = nAllyInRangeEnemy[1]:GetExtrapolatedLocation(nDelay + nCastPoint)
                if not IsEarthBindCoveredByClone(loc, nRadius) then
                    return BOT_ACTION_DESIRE_HIGH, loc
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderPoof()
    if not Poof:IsFullyCastable()
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nRadius = Poof:GetSpecialValueInt('radius')
	local nDamage = Poof:GetAbilityDamage()

    ----------------------------------------------------------------
    -- Poof-to-clone: Fountain escape
    -- If HP < 0.5, not stunned, and a clone is near fountain, poof to it
    ----------------------------------------------------------------
    if botHP < 0.5
    and J.IsRetreating(bot)
    then
        for _, meepo in pairs(Meepos)
        do
            if meepo ~= bot
            and meepo:DistanceFromFountain() < 800
            and not J.IsStunProjectileIncoming(bot, 400)
            then
                return BOT_ACTION_DESIRE_ABSOLUTE, meepo
            end
        end
    end

    ----------------------------------------------------------------
    -- Poof-to-clone: Push/Defend lane front
    -- If a clone is near lane front and bot is far (>3200), poof there
    ----------------------------------------------------------------
    if (J.IsPushing(bot) or J.IsDefending(bot))
    and not J.IsRetreating(bot)
    then
        local laneFrontLoc = GetLaneFrontLocation(GetTeam(), bot:GetAssignedLane(), 0)

        for _, meepo in pairs(Meepos)
        do
            if meepo ~= bot
            and GetUnitToLocationDistance(meepo, laneFrontLoc) < 1200
            and GetUnitToLocationDistance(bot, laneFrontLoc) > 3200
            and botHP > 0.6
            then
                return BOT_ACTION_DESIRE_HIGH, meepo
            end
        end
    end

    ----------------------------------------------------------------
    -- Poof-to-clone: Rescue retreating clone
    -- If a clone is being chased, bot has good HP and allies >= enemies, poof to help
    ----------------------------------------------------------------
    if botHP > 0.5
    and not J.IsRetreating(bot)
    then
        for _, meepo in pairs(Meepos)
        do
            if meepo ~= bot
            and J.IsRetreating(meepo)
            and meepo:WasRecentlyDamagedByAnyHero(2.0)
            and J.GetHP(meepo) < 0.5
            and GetUnitToUnitDistance(bot, meepo) > 1200
            then
                local cloneAlly = J.GetNearbyHeroes(meepo, 1200, false, BOT_MODE_NONE)
                local cloneEnemy = J.GetNearbyHeroes(meepo, 1200, true, BOT_MODE_NONE)

                if cloneAlly ~= nil and cloneEnemy ~= nil
                and #cloneAlly >= #cloneEnemy
                and #cloneEnemy >= 1
                then
                    return BOT_ACTION_DESIRE_HIGH, meepo
                end
            end
        end
    end

    ----------------------------------------------------------------
    -- Existing logic: Poof to clone that is going on someone
    ----------------------------------------------------------------
    for _, meepo in pairs(Meepos)
    do
        local mTarget = meepo:GetAttackTarget()

        if J.IsGoingOnSomeone(meepo)
        then
            local nInRangeAlly = J.GetNearbyHeroes(meepo, 1000, false, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(meepo, 800, true, BOT_MODE_NONE)

            if J.IsValidTarget(mTarget)
            and J.IsInRange(meepo, mTarget, 800)
            and not J.IsRetreating(bot)
            and not J.IsSuspiciousIllusion(mTarget)
            and nInRangeAlly ~= nil and nInRangeEnemy
            and #nInRangeAlly >= #nInRangeEnemy
            and GetUnitToUnitDistance(bot, meepo) > 1600
            then
                return BOT_ACTION_DESIRE_HIGH, meepo
            end
        end

        if J.IsLaning(bot)
        and J.IsLaning(meepo)
        and meepo ~= bot
        then
            local laneFrontLoc = GetLaneFrontLocation(GetTeam(), bot:GetAssignedLane(), 0)

            if GetUnitToLocationDistance(bot, laneFrontLoc) > 1600
            and GetUnitToLocationDistance(meepo, laneFrontLoc) < 600
            then
                return BOT_ACTION_DESIRE_HIGH, meepo
            end
        end

        if J.IsDoingRoshan(meepo)
        then
            local nInRangeEnemy = J.GetNearbyHeroes(meepo, 800, true, BOT_MODE_NONE)

            if J.IsRoshan(mTarget)
            and J.IsInRange(meepo, mTarget, 400)
            and J.GetHP(mTarget) > 0.33
            and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
            then
                return BOT_ACTION_DESIRE_HIGH, meepo
            end
        end

        if J.IsDoingTormentor(meepo)
        then
            local nInRangeEnemy = J.GetNearbyHeroes(meepo, 800, true, BOT_MODE_NONE)

            if J.IsTormentor(mTarget)
            and J.IsInRange(meepo, mTarget, 400)
            and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
            then
                return BOT_ACTION_DESIRE_HIGH, meepo
            end
        end

        if botHP < 0.3
        and J.IsRetreating(bot)
        and meepo ~= bot
        and meepo:DistanceFromFountain() < 500
        then
            return BOT_ACTION_DESIRE_HIGH, meepo
        end
    end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (botHP < 0.8 and bot:WasRecentlyDamagedByAnyHero(1.3)))
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], 1000)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local targetMeepo = nil
            local dist = 0

            for _, meepo in pairs(Meepos)
            do
                if GetUnitToUnitDistance(bot, meepo) > dist
                then
                    targetMeepo = meepo
                    dist = GetUnitToUnitDistance(bot, meepo)
                end
            end

            if targetMeepo ~= nil and targetMeepo ~= bot
            then
                return BOT_ACTION_DESIRE_HIGH, targetMeepo
            end
        end
	end

    if J.IsFarming(bot)
    then
        if bAttacking
        then
            local nEnemyLanecreeps = bot:GetNearbyLaneCreeps(nRadius, true)
            if nEnemyLanecreeps ~= nil and #nEnemyLanecreeps >= 3
            and J.GetMP(bot) > 0.33
            then
                return BOT_ACTION_DESIRE_HIGH, bot
            end

            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius)
            if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
            and J.GetMP(bot) > 0.26
            then
                return BOT_ACTION_DESIRE_HIGH, bot
            end
        end
    end

    if J.IsLaning(bot)
    and J.GetMP(bot) > 0.29
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
        local canKillCreepsCount = 0

		for _, creep in pairs(nEnemyLaneCreeps)
		do
			if J.IsValid(creep)
			and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
			then
                canKillCreepsCount = canKillCreepsCount + 1
			end
		end

        if canKillCreepsCount >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, bot
        end

        local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius / 2.1, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            and J.GetMP(bot) > 0.76
            then
                return BOT_ACTION_DESIRE_HIGH, bot
            end
        end

		for _, creep in pairs(nEnemyLaneCreeps)
		do
			if J.IsValid(creep)
			and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
			and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
			then
				nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

				if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
				and GetUnitToUnitDistance(creep, nInRangeEnemy[1]) <= 500
                and botHP > 0.5 and not bot:WasRecentlyDamagedByAnyHero(2.7)
				then
					return BOT_ACTION_DESIRE_HIGH, bot
				end
			end
		end
	end

	if (J.IsDefending(bot) or J.IsPushing(bot))
	then
		local nEnemyLanecreeps = bot:GetNearbyLaneCreeps(nRadius, true)
		if nEnemyLanecreeps ~= nil and #nEnemyLanecreeps >= 4
		then
			return BOT_ACTION_DESIRE_HIGH, bot
		end
	end

	if botHP
    and not J.IsRetreating(bot)
    then
		for _, meepo in pairs(Meepos)
        do
            local nInRangeAlly = J.GetNearbyHeroes(meepo, 800, false, BOT_MODE_NONE)
			local nInRangeEnemy = J.GetNearbyHeroes(meepo, 1200, true, BOT_MODE_NONE)

			if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and ((#Meepos >= #nInRangeEnemy)
                or (#nInRangeAlly >= #nInRangeEnemy))
            and GetUnitToUnitDistance(bot, meepo) > 1600
            and meepo:WasRecentlyDamagedByAnyHero(1.1)
            then
				return BOT_ACTION_DESIRE_HIGH, meepo
			end
		end
	end

	if botHP
    and not J.IsRetreating(bot)
    then
		for _, meepo in pairs(Meepos)
        do
            local nInRangeAlly = J.GetNearbyHeroes(meepo, 800, false, BOT_MODE_NONE)
			local nInRangeEnemy = J.GetNearbyHeroes(meepo, 324, true, BOT_MODE_NONE)

			if nInRangeEnemy ~= nil
            and botHP - J.GetHP(meepo) > 0.2
            then
				if J.IsValidHero(nInRangeEnemy[1])
                and ((#Meepos >= #nInRangeEnemy)
                    or (#nInRangeAlly >= #nInRangeEnemy))
                and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
                and not J.IsLaning(meepo)
                then
					return BOT_ACTION_DESIRE_HIGH, meepo
				end
			end
		end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderDig()
    if not Dig:IsTrained()
    or not Dig:IsFullyCastable()
    then
        return BOT_ACTION_DESIRE_NONE
    end

    -- Modifier awareness: skip Dig when it won't help or interferes
    if bot:HasModifier('modifier_doom_bringer_doom') then
        -- Doom prevents all abilities/items; Dig heal is negligible, waste of time
        return BOT_ACTION_DESIRE_NONE
    end

    if bot:HasModifier('modifier_oracle_false_promise_timer') then
        -- False Promise delays damage; digging during it interferes with Oracle's save
        return BOT_ACTION_DESIRE_NONE
    end

    if bot:HasModifier('modifier_ice_blast') then
        -- Ice Blast prevents healing; only dig if we were recently hit (to dodge further damage)
        if not bot:WasRecentlyDamagedByAnyHero(1.5) then
            return BOT_ACTION_DESIRE_NONE
        end
        -- If recently damaged, still consider digging for invulnerability
    end

    if botHP < 0.49
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    return BOT_ACTION_DESIRE_NONE
end

-- 7.42 Aghanim's Shard: Divided We Stand picks up an allied Meepo or creep,
-- then 'meepo_fling_release' throws it at a location (damage + slow on impact).
-- Sets FlingLocation for SkillsComplement to throw once the pickup lands.
function X.ConsiderDivideWeStand()
    if DivideWeStand == nil
    or Fling == nil
    or not J.HasAghanimsShard(bot)
    or not DivideWeStand:IsTrained()
    or DivideWeStand:IsHidden()
    or not DivideWeStand:IsFullyCastable()
    or bot:HasModifier('modifier_meepo_petrify')
    or FlingLocation ~= nil
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = DivideWeStand:GetCastRange()
    if nCastRange == nil or nCastRange <= 0 then nCastRange = 250 end
    local nFlingRange = Fling:GetSpecialValueInt('range')
    if nFlingRange == nil or nFlingRange <= 0 then nFlingRange = 600 end
    local nFlingDamage = Fling:GetSpecialValueInt('fling_damage')
    local nFlingSpeed = Fling:GetSpecialValueInt('fling_movespeed')
    if nFlingSpeed == nil or nFlingSpeed <= 0 then nFlingSpeed = 1000 end

    -- Pick up an allied lane creep to throw at an enemy.
    local nAllyCreeps = bot:GetNearbyLaneCreeps(nCastRange + 100, false)
    local hCreep = nil
    for _, creep in pairs(nAllyCreeps)
    do
        if J.IsValid(creep) and not creep:IsBuilding()
        then
            hCreep = creep
            break
        end
    end

    if hCreep ~= nil
    then
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsInRange(bot, enemyHero, nFlingRange)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            then
                local eta = GetUnitToUnitDistance(bot, enemyHero) / nFlingSpeed + 0.5
                if J.WillKillTarget(enemyHero, nFlingDamage, DAMAGE_TYPE_MAGICAL, eta)
                then
                    FlingLocation = J.GetCorrectLoc(enemyHero, eta)
                    return BOT_ACTION_DESIRE_HIGH, hCreep
                end
            end
        end

        if J.IsGoingOnSomeone(bot)
        and J.IsValidHero(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nFlingRange)
        and not J.IsInRange(bot, botTarget, bot:GetAttackRange() + 150)
        and J.IsChasingTarget(bot, botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            local eta = GetUnitToUnitDistance(bot, botTarget) / nFlingSpeed + 0.5
            FlingLocation = J.GetCorrectLoc(botTarget, eta)
            return BOT_ACTION_DESIRE_HIGH, hCreep
        end
    end

    -- Save another Meepo that is about to die/be disabled,
    -- by picking it up and throwing it towards our fountain.
    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and allyHero:GetUnitName() == 'npc_dota_hero_meepo' -- 7.42: can only pick up a Meepo or a friendly creep
        and J.IsInRange(bot, allyHero, nCastRange + 100)
        and not allyHero:IsMagicImmune()
        and not allyHero:IsChanneling()
        and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not allyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not allyHero:HasModifier('modifier_meepo_petrify')
        and J.IsRetreating(allyHero)
        and J.GetHP(allyHero) < 0.35
        and allyHero:WasRecentlyDamagedByAnyHero(2.0)
        then
            FlingLocation = J.VectorTowards(allyHero:GetLocation(), J.GetTeamFountain(), nFlingRange)
            return BOT_ACTION_DESIRE_HIGH, allyHero
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X
