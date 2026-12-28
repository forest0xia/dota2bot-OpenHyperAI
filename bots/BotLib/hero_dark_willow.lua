-- Upgraded 7.42 Dark Willow AI (Core Aghs machine-gun + Support + Level 6 Bedlam/ShadowRealm combo)

local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

-- Right-side talent selections ({0, 10} -> odd talent indices 1,3,5,7):
-- Lv10: +1.0s Bedlam duration | Lv15: +30 Bedlam damage | Lv20: +1.5s Shadow Realm duration | Lv25: +2 Bedlam targets
local tTalentTreeList = {
						['t25'] = {0, 10},
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {0, 10},
}

-- Standard 1-3-1-1 at Level 6 (1 Bramble Maze, 3 Shadow Realm, 1 Cursed Crown, 1 Bedlam/Terrorize)
-- Max Shadow Realm first (Lv7), then Bramble Maze, then Cursed Crown!
local tAllAbilityBuildList = {
						{2,1,2,3,2,4,2,1,1,1,4,3,3,3,4},--1-3-1-1 at Lv6
}

local nAbilityBuildList = J.Skill.GetRandomBuild( tAllAbilityBuildList )

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

-- Support Dark Willow (Pos 4 / Pos 5): utility/control items (does NOT rush Aghs), shares full Lv6 kill combo
sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_enchanted_mango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_glimmer_cape",--
    "item_cyclone",
    "item_aghanims_shard",
    "item_blink",--
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_wind_waker",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_enchanted_mango",
    "item_double_branches",
    "item_blood_grenade",

    "item_boots",
    "item_magic_wand",
    "item_tranquil_boots",
    "item_glimmer_cape",--
    "item_cyclone",
    "item_aghanims_shard",
    "item_force_staff",--
    "item_boots_of_bearing",--
    "item_aeon_disk",--
    "item_wind_waker",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_circlet",
    "item_mantle",
    "item_faerie_fire",

    "item_null_talisman",
    "item_magic_wand",
    "item_power_treads",
    "item_witch_blade",
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_black_king_bar",--
    "item_devastator",--
    "item_octarine_core",--
    "item_travel_boots",
    "item_ultimate_scepter_2",
    "item_wind_waker",--
    "item_sheepstick",--
    "item_travel_boots_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']
sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_2']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_cyclone",
    "item_magic_wand",
    "item_ultimate_scepter",
    "item_magic_wand",
    "item_octarine_core",
    "item_null_talisman",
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

local BrambleMaze   = bot:GetAbilityByName('dark_willow_bramble_maze')
local ShadowRealm   = bot:GetAbilityByName('dark_willow_shadow_realm')
local CurseCrown    = bot:GetAbilityByName('dark_willow_cursed_crown')
local Bedlam        = bot:GetAbilityByName('dark_willow_bedlam')
local Terrorize     = bot:GetAbilityByName('dark_willow_terrorize')

local BrambleMazeDesire, BrambleMazeLocation
local ShadowRealmDesire
local CurseCrownDesire, CurseCrownTarget
local BedlamDesire, BedlamTarget
local TerrorizeDesire, TerrorizeLocation

local BedlamTime    = 0
local TerrorizeTime = 0

local function CanCommitComboTarget(target)
    return J.IsValidHero(target)
        and not J.IsSuspiciousIllusion(target)
        and not target:HasModifier('modifier_abaddon_borrowed_time')
        and not target:HasModifier('modifier_dazzle_shallow_grave')
        and not target:HasModifier('modifier_necrolyte_reapers_scythe')
        and not target:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
        and not target:HasModifier('modifier_item_aeon_disk_buff')
end

function X.SkillsComplement()
	BrambleMaze = bot:GetAbilityByName('dark_willow_bramble_maze')
	ShadowRealm = bot:GetAbilityByName('dark_willow_shadow_realm')
	CurseCrown = bot:GetAbilityByName('dark_willow_cursed_crown')
	Bedlam = bot:GetAbilityByName('dark_willow_bedlam')
	Terrorize = bot:GetAbilityByName('dark_willow_terrorize')

	if J.CanNotUseAbility(bot)
    then
        return
    end

    local inRealm = bot:HasModifier('modifier_dark_willow_shadow_realm_buff')
    local hasScepter = bot:HasScepter()

    -- 1. Emergency defensive Shadow Realm (instant 0-cast-point untargetable save!)
    if J.CanCastAbility(ShadowRealm) and not inRealm then
        local nearEnemies = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)
        local nearTowers = bot:GetNearbyTowers(880, true)
        local towerAggro = J.IsValidBuilding(nearTowers[1]) and nearTowers[1]:GetAttackTarget() == bot
        if towerAggro
        or J.IsStunProjectileIncoming(bot, 700)
        or (J.IsRetreating(bot) and #nearEnemies >= 1 and (J.GetHP(bot) < 0.55 or bot:WasRecentlyDamagedByAnyHero(2.0)))
        or (bot:HasModifier('modifier_dark_willow_bedlam') and #nearEnemies >= 1)
        then
            bot:Action_UseAbility(ShadowRealm)
            return
        end
    end

    -- 2. Combo opener #1: Cursed Crown (apply 4s stun clock BEFORE Bramble Maze so moving -> root, standing -> stun!)
    --    Skip casting spells while machine-gunning with Aghs Shadow Realm unless Crown/Bramble secures a kill or target isn't controlled yet
    CurseCrownDesire, CurseCrownTarget = X.ConsiderCurseCrown()
    if CurseCrownDesire > 0
    then
        bot:Action_UseAbilityOnEntity(CurseCrown, CurseCrownTarget)
        return
    end

    -- 3. Combo opener #2: Bramble Maze (even on stationary targets -> forces root if they move, Crown stun if they stay!)
    BrambleMazeDesire, BrambleMazeLocation = X.ConsiderBrambleMaze()
    if BrambleMazeDesire > 0
    then
        bot:Action_UseAbilityOnLocation(BrambleMaze, BrambleMazeLocation)
        return
    end

    -- 4. Combo finisher / Aghs machine-gun:
    --    * WITH Aghs: pop Shadow Realm immediately and stand at range firing +360 magic dmg every attack!
    --    * WITHOUT Aghs: pop Bedlam + Shadow Realm (untargetable, tower-dive safe!) then hug target until expiry!
    if hasScepter then
        ShadowRealmDesire = X.ConsiderShadowRealm()
        if ShadowRealmDesire > 0
        then
            bot:Action_UseAbility(ShadowRealm)
            return
        end

        BedlamDesire = X.ConsiderBedlam()
        if BedlamDesire > 0
        then
            bot:Action_UseAbility(Bedlam)
            BedlamTime = DotaTime()
            return
        end
    else
        BedlamDesire = X.ConsiderBedlam()
        if BedlamDesire > 0
        then
            bot:Action_UseAbility(Bedlam)
            BedlamTime = DotaTime()
            return
        end

        ShadowRealmDesire = X.ConsiderShadowRealm()
        if ShadowRealmDesire > 0
        then
            bot:Action_UseAbility(ShadowRealm)
            return
        end
    end

    TerrorizeDesire, TerrorizeLocation = X.ConsiderTerrorize()
    if TerrorizeDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Terrorize, TerrorizeLocation)
        TerrorizeTime = DotaTime()
        return
    end
end

function X.ConsiderBrambleMaze()
    if not J.CanCastAbility(BrambleMaze)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, BrambleMaze:GetCastRange())
	local nRadius = BrambleMaze:GetSpecialValueInt('placement_range')
	if nRadius == nil or nRadius <= 0 then nRadius = 500 end
	local nEnemyHeroes = J.GetNearbyHeroes(bot, math.min(nCastRange, 1600), true, BOT_MODE_NONE)
    local botTarget = J.GetProperTarget(bot)

    -- Interrupt channeling / ultimates
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValid(enemyHero)
		and (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
		end
	end

    -- Combo trap: drop right on target (whether moving OR stationary!) so moving hits a bramble & staying eats Cursed Crown stun
	if J.IsGoingOnSomeone(bot) or J.IsInTeamFight(bot, 1200)
	then
		if CanCommitComboTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not botTarget:IsRooted()
		then
            -- Wait a brief moment ONLY if we're currently mid-Aghs Shadow Realm and enemy is already stunned/rooted
            if not (bot:HasScepter() and bot:HasModifier('modifier_dark_willow_shadow_realm_buff') and J.IsDisabled(botTarget)) then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(0.35)
            end
		end
        -- Multi-hero AoE Bramble in teamfights
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0.3, 0)
        if nLocationAoE.count >= 2 then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
	end

	if J.IsRetreating(bot)
    and	J.IsValid(nEnemyHeroes[1])
    and J.CanCastOnNonMagicImmune(nEnemyHeroes[1])
    and not J.IsDisabled(nEnemyHeroes[1])
    and not J.IsRealInvisible(bot)
    and not J.IsSuspiciousIllusion(nEnemyHeroes[1])
	then
		return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1]:GetExtrapolatedLocation(0.3)
	end

    -- Waveclear & neutral camp farming (trust Desire layer inside J.IsFarming for pos 1-5)
    local nMP = J.GetMP(bot)
    local bCore = J.IsCore(bot)
    if J.IsFarming(bot) and nMP > 0.35 then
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

        local nLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nLaneCreeps ~= nil and #nLaneCreeps >= 3
        and J.IsValid(nLaneCreeps[1])
        and J.CanBeAttacked(nLaneCreeps[1])
        and not nLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nLaneCreeps)
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and (bCore or not J.IsThereNonSelfCoreNearby(1200))
    and nMP > 0.45
    then
        local nLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nLaneCreeps ~= nil and #nLaneCreeps >= 4
        and J.IsValid(nLaneCreeps[1])
        and J.CanBeAttacked(nLaneCreeps[1])
        and not nLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(nLaneCreeps)
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderShadowRealm()
    if not J.CanCastAbility(ShadowRealm)
    or bot:HasModifier('modifier_dark_willow_shadow_realm_buff')
    then
        return BOT_ACTION_DESIRE_NONE
    end

	local nRangeBonus = ShadowRealm:GetSpecialValueInt('attack_range_bonus')
    if nRangeBonus == nil or nRangeBonus <= 0 then nRangeBonus = 600 end
    local nAttackRange = bot:GetAttackRange()
    local totalRealmRange = math.min(nAttackRange + nRangeBonus, 1600)
    local nEnemyHeroes = J.GetNearbyHeroes(bot, totalRealmRange, true, BOT_MODE_NONE)
    local botTarget = J.GetProperTarget(bot)
    local hasScepter = bot:HasScepter()

    -- 1. Core Aghanim's Scepter machine-gun: pop Shadow Realm immediately in fights/kills to fire +360 dmg/hit!
    if hasScepter and (J.IsGoingOnSomeone(bot) or J.IsInTeamFight(bot, 1400)) then
        if CanCommitComboTarget(botTarget)
        and J.IsInRange(bot, botTarget, totalRealmRange)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
        for _, enemy in pairs(nEnemyHeroes) do
            if CanCommitComboTarget(enemy) then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    -- 2. Level 6 Bedlam + Shadow Realm untargetable combo (works under enemy towers!):
    --    If Bedlam is active or ready and we're committing onto a target, enter Shadow Realm immediately
    --    and hug the target (mode_attack/mode_team_roam holds attack until expiry/lethal)!
	if J.IsGoingOnSomeone(bot)
	then
		if CanCommitComboTarget(botTarget)
        and J.IsInRange(bot, botTarget, hasScepter and totalRealmRange or 650)
		then
            if bot:HasModifier('modifier_dark_willow_bedlam') then
                return BOT_ACTION_DESIRE_HIGH
            end
            -- Dive/burst: pop Shadow Realm when Crown/Bramble are down or target is within combo range
            local crownOnCD = (CurseCrown == nil or CurseCrown:IsNull() or not CurseCrown:IsTrained()) or not J.CanCastAbility(CurseCrown)
            local brambleOnCD = (BrambleMaze == nil or BrambleMaze:IsNull() or not BrambleMaze:IsTrained()) or not J.CanCastAbility(BrambleMaze)
            if (crownOnCD and brambleOnCD)
            or J.GetHP(bot) < 0.60
            or #(bot:GetNearbyTowers(880, true) or {}) >= 1
            or (J.GetHP(botTarget) < 0.45 and J.IsInRange(bot, botTarget, totalRealmRange))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    -- 3. Laning / pre-6 long-range harass, kill secure & Core/solo-support ranged/siege CS
    local bCore = J.IsCore(bot)
    local nMP = J.GetMP(bot)
    local nMaxRealmDmg = ShadowRealm:GetSpecialValueInt('damage')
    if nMaxRealmDmg == nil or nMaxRealmDmg <= 0 then nMaxRealmDmg = 120 end

    if J.IsLaning(bot) and J.GetHP(bot) > 0.55 then
        if (bCore and nMP > 0.45) or nMP > 0.60 then
            local weakest = J.GetWeakestUnit(nEnemyHeroes)
            if CanCommitComboTarget(weakest) and J.GetHP(weakest) < 0.60 then
                return BOT_ACTION_DESIRE_MODERATE
            end
        end

        if (bCore and nMP > 0.45) or (not bCore and nMP > 0.60 and not J.IsThereNonSelfCoreNearby(1200)) then
            local nLaneCreeps = bot:GetNearbyLaneCreeps(math.min(totalRealmRange, 1000), true)
            local nBurstDmg = bot:GetAttackDamage() + nMaxRealmDmg * 0.65
            for _, creep in pairs(nLaneCreeps or {}) do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                and creep:GetHealth() <= nBurstDmg
                and (#nEnemyHeroes >= 1 or GetUnitToUnitDistance(bot, creep) > nAttackRange + 40)
                then
                    return BOT_ACTION_DESIRE_MODERATE
                end
            end
        end
    end

    -- 4. Neutral camp & waveclear burst while farming (Aghs machine-gun clears camps ultra-fast!)
    if J.IsFarming(bot) and nMP > 0.35 then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(math.min(totalRealmRange, 900))
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 then
            local validCount = 0
            local hasBig = false
            for _, creep in pairs(nNeutralCreeps) do
                if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep) then
                    validCount = validCount + 1
                    if creep:IsAncientCreep() or creep:GetHealth() >= 450 then
                        hasBig = true
                    end
                end
            end
            if hasScepter or validCount >= 2 or hasBig then
                return BOT_ACTION_DESIRE_MODERATE
            end
        end

        if hasScepter then
            local nLaneCreeps = bot:GetNearbyLaneCreeps(math.min(totalRealmRange, 1000), true)
            if nLaneCreeps ~= nil and #nLaneCreeps >= 3 then
                return BOT_ACTION_DESIRE_MODERATE
            end
        end
    end

	if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    and nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
	then
        if (J.DidEnemyCastAbility() or J.GetHP(bot) < 0.55 or J.IsStunProjectileIncoming(bot, 800))
        then
            return BOT_ACTION_DESIRE_HIGH
        end

		return BOT_ACTION_DESIRE_MODERATE
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderCurseCrown()
	if not J.CanCastAbility(CurseCrown)
    then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, CurseCrown:GetCastRange())
    local nMana = bot:GetMana() / bot:GetMaxMana()
	local nEnemysHeroesInRange = J.GetNearbyHeroes(bot,nCastRange + 50, true, BOT_MODE_NONE)
	local nEnemysHeroesInBonus = J.GetNearbyHeroes(bot,nCastRange + 150, true, BOT_MODE_NONE)
	local nWeakestEnemyHeroInRange = J.GetWeakestUnit(nEnemysHeroesInRange)
	local nWeakestEnemyHeroInBonus = J.GetWeakestUnit(nEnemysHeroesInBonus)

	local nTowers = bot:GetNearbyTowers(900, true)

	if J.IsInTeamFight(bot, 1200)
	then
		local npcMostDangerousEnemy = nil
		local nMostDangerousDamage = 0
		local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange + 100, true, BOT_MODE_NONE)

		for _, enemyHero in pairs(nEnemyHeroes)
		do
			if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsDisabled(enemyHero)
			then
				local npcEnemyDamage = enemyHero:GetEstimatedDamageToTarget(false, bot, 3.5, DAMAGE_TYPE_ALL)

				if npcEnemyDamage > nMostDangerousDamage
				then
					nMostDangerousDamage = npcEnemyDamage
					npcMostDangerousEnemy = enemyHero
				end
			end
		end

		if npcMostDangerousEnemy ~= nil
		then
			return BOT_ACTION_DESIRE_HIGH, npcMostDangerousEnemy
		end
	end

    if J.IsGoingOnSomeone(bot)
	then
		local botTarget = J.GetProperTarget(bot)

		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsDisabled(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsRetreating(bot)
	then
		for _, enemyHero in pairs(nEnemysHeroesInRange)
		do
			if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and bot:WasRecentlyDamagedByHero(enemyHero, 3.5)
            and bot:IsFacingLocation(enemyHero:GetLocation(), 45)
            and not J.IsDisabled(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end
		end
	end

	if bot:WasRecentlyDamagedByAnyHero(2)
    and nEnemysHeroesInRange[1] ~= nil
    and #nEnemysHeroesInRange >= 1
	then
		for _, enemyHero in pairs(nEnemysHeroesInRange)
		do
			if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and bot:IsFacingLocation(enemyHero:GetLocation(), 30)
            and not J.IsDisabled(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end
		end
	end


	if (J.IsLaning(bot) and #nTowers == 0) or DotaTime() > 12 * 60
	then
		if nMana > 0.7
		then
			if J.IsValidHero(nWeakestEnemyHeroInRange)
            and J.CanCastOnNonMagicImmune(nWeakestEnemyHeroInRange)
            and J.CanCastOnTargetAdvanced(nWeakestEnemyHeroInRange)
            and not J.IsDisabled(nWeakestEnemyHeroInRange)
            and not J.IsSuspiciousIllusion(nWeakestEnemyHeroInRange)
			then
                return BOT_ACTION_DESIRE_HIGH, nWeakestEnemyHeroInRange
			end
		end

		if nMana > 0.88
		then
			local nEnemysCreeps = bot:GetNearbyCreeps(1200, true)

			if J.IsValidHero(nWeakestEnemyHeroInBonus)
            and J.CanCastOnNonMagicImmune(nWeakestEnemyHeroInBonus)
            and J.CanCastOnTargetAdvanced(nWeakestEnemyHeroInBonus)
            and J.GetHP(bot) > 0.6
            and #nTowers == 0
            and ((#nEnemysCreeps + #nEnemysHeroesInBonus ) <= 5 or DotaTime() > 12 * 60)
            and not J.IsDisabled(nWeakestEnemyHeroInBonus)
            and not J.IsSuspiciousIllusion(nWeakestEnemyHeroInBonus)
			then
                return BOT_ACTION_DESIRE_HIGH, nWeakestEnemyHeroInBonus
			end
		end

		if J.IsValidHero(nWeakestEnemyHeroInRange)
        and J.CanCastOnNonMagicImmune(nWeakestEnemyHeroInRange)
        and J.CanCastOnTargetAdvanced(nWeakestEnemyHeroInRange)
        and not J.IsSuspiciousIllusion(nWeakestEnemyHeroInRange)
        and J.GetHP(nWeakestEnemyHeroInRange) < 0.4
		then
            return BOT_ACTION_DESIRE_HIGH, nWeakestEnemyHeroInRange
		end
	end

	-- Neutral camp AoE stun/control while farming (trust Desire layer for pos 1-5)
	if J.IsFarming(bot) and nMana > 0.45 then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2 then
			local bestCreep = nil
			local bestHP = 0
			for _, creep in pairs(nNeutralCreeps) do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and J.CanCastOnNonMagicImmune(creep)
				and not J.IsRoshan(creep)
				and creep:GetHealth() > bestHP
				then
					bestHP = creep:GetHealth()
					bestCreep = creep
				end
			end
			if bestCreep ~= nil and bestHP >= 450 then
				return BOT_ACTION_DESIRE_MODERATE, bestCreep
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderBedlam()
    if not J.CanCastAbility(Bedlam)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if Terrorize ~= nil and not Terrorize:IsNull() and Terrorize:IsTrained()
    then
        local nFearDuration = (Terrorize ~= nil and not Terrorize:IsNull() and Terrorize:GetSpecialValueFloat('destination_status_duration') or 0) or 3.0
        if DotaTime() - TerrorizeTime <= nFearDuration
        then
            return BOT_ACTION_DESIRE_NONE
        end
    end

    local hasScepter = bot:HasScepter()
    local botTarget = J.GetProperTarget(bot)
    -- With Aghs: stay at max attack range machine-gunning; only trigger Bedlam if an enemy is ALREADY in close orbit (<= 330u)!
    -- Without Aghs: trigger Bedlam as soon as we're within 480u of our kill target (paired with Shadow Realm hug)!
    local engageRadius = hasScepter and 330 or 480
    local nEnemyHeroes = J.GetNearbyHeroes(bot, engageRadius, true, BOT_MODE_NONE)

	if J.IsInTeamFight(bot, 1200)
	then
        for _, enemy in pairs(nEnemyHeroes) do
            if CanCommitComboTarget(enemy) and J.CanCastOnNonMagicImmune(enemy) then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    if J.IsGoingOnSomeone(bot)
	then
        if CanCommitComboTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, engageRadius)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderTerrorize()
    if not J.CanCastAbility(Terrorize)
    or bot:HasModifier('modifier_dark_willow_bedlam')
    or DotaTime() - BedlamTime <= 5.5
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, Terrorize:GetCastRange())
	local nRadius   = Terrorize:GetSpecialValueInt('destination_radius')
	local nCastPoint = Terrorize:GetCastPoint()
	local nEnemysHeroesInBonus = J.GetNearbyHeroes(bot, nCastRange + 150, true, BOT_MODE_NONE)

	if J.IsInTeamFight(bot, 1200)
	then
        local nTeamFightLocation = J.GetTeamFightLocation(bot)
		local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
        local nDisabledAllies = 0
        local nInArenaEnemy = 0
        local IsCoreAllyInChronosphere = false
        local nChronodAlly = nil

        if nTeamFightLocation ~= nil
        then
            nAllyHeroes = J.GetAlliesNearLoc(nTeamFightLocation, nRadius)
        end

        -----
        local nEnemyHeroes = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and enemyHero:HasModifier('modifier_mars_arena_of_blood')
            then
                nInArenaEnemy = nInArenaEnemy + 1
            end
        end

        if nInArenaEnemy >= 2
        then
			local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

			if nLocationAoE.count >= 2
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
        -----

		for _, allyHero in pairs(nAllyHeroes)
        do
			if J.IsValidHero(allyHero)
            and J.IsDisabled(allyHero)
            and not allyHero:IsIllusion()
            then
				nDisabledAllies = nDisabledAllies + 1
			end

            -----
            if J.IsValidHero(allyHero)
            and J.IsCore(allyHero)
            and allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            then
                local nNearbyEnemyWithAlly = J.GetNearbyHeroes(allyHero, 400, true, BOT_MODE_NONE)

                if nNearbyEnemyWithAlly ~= nil and #nNearbyEnemyWithAlly >= 1
                then
                    IsCoreAllyInChronosphere = true
                    nChronodAlly = allyHero
                    break
                end
            end
            -----
		end

        -----
        if nChronodAlly ~= nil
        and IsCoreAllyInChronosphere
        and J.IsInRange(bot, nChronodAlly, nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, nChronodAlly:GetLocation()
        end
        -----

		if nDisabledAllies >= 2
        then
			local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

			if nLocationAoE.count >= 2
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	if J.IsRetreating(bot)
	then
		local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if bot:WasRecentlyDamagedByAnyHero(2.0)
        and #nEnemyHeroes >= 2
		then
			local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

			if nLocationAoE.count >= 2
			then
				return BOT_ACTION_DESIRE_MODERATE, nLocationAoE.targetloc
			end
		end
	end

	--打断
	for _, npcEnemy in pairs( nEnemysHeroesInBonus )
	do
		if J.IsValid( npcEnemy )
			and (npcEnemy:IsChanneling() or npcEnemy:HasModifier( 'modifier_teleporting' ))
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and J.CanCastOnTargetAdvanced( npcEnemy )
		then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
            if nLocationAoE.count >= 2
            and GetUnitToLocationDistance(npcEnemy, nLocationAoE.targetloc) <= nRadius - 50
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
			return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation()
		end
	end

    local nAllyHeroes = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and J.GetHP(allyHero) < 0.4
        and J.IsCore(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(2)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, allyHero:GetLocation(), 600, nRadius, nCastPoint, 0)
            if nLocationAoE.count >= 2
            and GetUnitToLocationDistance(bot, nLocationAoE.targetloc) <= nCastRange
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

return X