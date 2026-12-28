local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						{--pos1
                            ['t25'] = {10, 0},
                            ['t20'] = {10, 0},
                            ['t15'] = {10, 0},
                            ['t10'] = {10, 0},
                        },
                        {--pos2
                            ['t25'] = {10, 0},
                            ['t20'] = {10, 0},
                            ['t15'] = {10, 0},
                            ['t10'] = {10, 0},
                        }
}

local tAllAbilityBuildList = {
						{1,4,2,2,2,6,2,1,1,1,6,4,4,4,6},--pos1
                        {4,1,4,2,2,6,2,2,1,1,6,1,4,4,6},--pos2
                        {1,2,1,2,1,6,1,2,2,4,6,4,4,4,6},--support (pos4/5: Boundless Strike & Tree Dance max)
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_1"
then
    nAbilityBuildList   = tAllAbilityBuildList[1]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[1])
elseif sRole == "pos_4" or sRole == "pos_5"
then
    nAbilityBuildList   = tAllAbilityBuildList[3]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[2])
else
    nAbilityBuildList   = tAllAbilityBuildList[2]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[2])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_wraith_band",
    "item_magic_wand",
    "item_power_treads",
    "item_radiance",--
    "item_ultimate_scepter",--
    "item_black_king_bar",--
    "item_skadi",--
    "item_witch_blade",
    "item_devastator",--
    "item_ultimate_scepter_2",
    "item_basher",
    "item_abyssal_blade",--
    "item_travel_boots",
    "item_satanic",--
    "item_travel_boots_2",--
    "item_moon_shard",
    "item_aghanims_shard",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_quelling_blade",
    "item_wraith_band",
    "item_magic_wand",
    "item_power_treads",
    "item_orb_of_corrosion",
    "item_radiance",--
    "item_ultimate_scepter",--
    "item_black_king_bar",--
    "item_skadi",--
    "item_witch_blade",
    "item_devastator",--
    "item_ultimate_scepter_2",
    "item_basher",
    "item_abyssal_blade",--
    "item_travel_boots",
    "item_satanic",--
    "item_travel_boots_2",--
    "item_moon_shard",
    "item_aghanims_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_urn_of_shadows",
    "item_ancient_janggo",
    "item_glimmer_cape",--
    "item_spirit_vessel",--
    "item_aghanims_shard",
    "item_boots_of_bearing",--
    "item_blink",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",
    "item_magic_stick",

    "item_magic_wand",
    "item_arcane_boots",
    "item_mekansm",
    "item_glimmer_cape",--
    "item_force_staff",--
    "item_guardian_greaves",--
    "item_aghanims_shard",
    "item_solar_crest",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_radiance",
    "item_quelling_blade",
    "item_ultimate_scepter",
    "item_wraith_band",
    "item_black_king_bar",
    "item_magic_wand",
    "item_skadi",
    "item_orb_of_corrosion",
    "item_satanic",
    "item_radiance",
    "item_travel_boots",
    "item_power_treads",
    "item_blink",
    "item_blood_grenade",
    "item_blink",
    "item_magic_wand",
    "item_solar_crest",
    "item_blood_grenade",
    "item_solar_crest",
    "item_magic_wand",
    "item_lotus_orb",
    "item_blood_grenade",
    "item_lotus_orb",
    "item_magic_wand",
    "item_sheepstick",
    "item_blood_grenade",
    "item_sheepstick",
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

local BoundlessStrike   = bot:GetAbilityByName('monkey_king_boundless_strike')
local TreeDance         = bot:GetAbilityByName('monkey_king_tree_dance')
local PrimalSpring      = bot:GetAbilityByName('monkey_king_primal_spring')
local SpringEarly       = bot:GetAbilityByName('monkey_king_primal_spring_early')
-- local JinguMastery      = bot:GetAbilityByName('monkey_king_jingu_mastery')
local Mischief          = bot:GetAbilityByName('monkey_king_mischief')
local RevertForm        = bot:GetAbilityByName('monkey_king_untransform')
local WukongsCommand    = bot:GetAbilityByName('monkey_king_wukongs_command')

local BoundlessStrikeDesire, BoundlessStrikeLocation
local TreeDanceDesire, TreeDanceTarget
local PrimalSpringDesire, PrimalSpringLocation
local SpringEarlyDesire
local MischiefDesire
local WukongsCommandDesire, WukongsCommandLocation

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    BoundlessStrike = bot:GetAbilityByName('monkey_king_boundless_strike')
    TreeDance = bot:GetAbilityByName('monkey_king_tree_dance')
    PrimalSpring = bot:GetAbilityByName('monkey_king_primal_spring')
    SpringEarly = bot:GetAbilityByName('monkey_king_primal_spring_early')
    Mischief = bot:GetAbilityByName('monkey_king_mischief')
    RevertForm = bot:GetAbilityByName('monkey_king_untransform')
    WukongsCommand = bot:GetAbilityByName('monkey_king_wukongs_command')

    WukongsCommandDesire, WukongsCommandLocation = X.ConsiderWukongsCommand()
    if WukongsCommandDesire > 0
    then
        bot:Action_UseAbilityOnLocation(WukongsCommand, WukongsCommandLocation)
        return
    end

    BoundlessStrikeDesire, BoundlessStrikeLocation = X.ConsiderBoundlessStrike()
    if BoundlessStrikeDesire > 0
    then
        bot:Action_UseAbilityOnLocation(BoundlessStrike, BoundlessStrikeLocation)
        return
    end

    MischiefDesire = X.ConsiderMischief()
    if MischiefDesire > 0
    then
        bot:Action_ClearActions(false)
        bot:ActionQueue_UseAbility(Mischief)

        if RevertForm ~= nil and not RevertForm:IsNull() and (not RevertForm:IsHidden() or RevertForm:IsFullyCastable())
        then
            bot:ActionQueue_Delay(0.2)
            bot:ActionQueue_UseAbility(RevertForm)
        end

        return
    end

    PrimalSpringDesire, PrimalSpringLocation = X.ConsiderPrimalSpring()
    if PrimalSpringDesire > 0
    then
        bot:Action_UseAbilityOnLocation(PrimalSpring, PrimalSpringLocation)
        return
    end

    TreeDanceDesire, TreeDanceTarget = X.ConsiderTreeDance()
    if TreeDanceDesire > 0
    then
        bot:Action_UseAbilityOnTree(TreeDance, TreeDanceTarget)
        return
    end

    -- SpringEarlyDesire = X.ConsiderSpringEarly()

    -- RevertFormDesire = X.ConsiderRevertForm()
end

function X.ConsiderBoundlessStrike()
    if not J.CanCastAbility(BoundlessStrike)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, BoundlessStrike:GetCastRange())
    local nCastPoint = BoundlessStrike:GetCastPoint()
    local nRadius = BoundlessStrike:GetSpecialValueInt('strike_radius')
    local nDamage = bot:GetAttackDamage() * (BoundlessStrike:GetSpecialValueInt('strike_crit_mult') / 100) + BoundlessStrike:GetSpecialValueInt('strike_flat_damage')
    local botTarget = J.GetProperTarget(bot)

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            if bot:HasModifier('modifier_monkey_king_quadruple_tap_bonuses')
            and J.GetHP(enemyHero) < 0.5
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nCastPoint)
            end

            if enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end

            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PHYSICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nCastPoint)
            end
        end
	end

    if J.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

		if nLocationAoE.count >= 2
		then
            local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
            if realEnemyCount ~= nil and #realEnemyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
		end
	end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1000, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nCastPoint)
            end
		end
	end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (J.GetHP(bot) < 0.65 and bot:WasRecentlyDamagedByAnyHero(2.2)))
            then
                return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetExtrapolatedLocation(nCastPoint)
            end
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and not (J.IsInLaningPhase() and not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200))
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
        and nLocationAoE.count >= 4
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end

        nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        if nLocationAoE.count >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    if J.IsFarming(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

        if J.IsAttacking(bot)
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
            if nNeutralCreeps ~= nil
            and ((#nNeutralCreeps >= 3 and nLocationAoE.count >= 3)
                or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep() and nLocationAoE.count >= 2))
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
            and nLocationAoE.count >= 3
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    if J.IsLaning(bot)
    and not (not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200))
	then
        local canKill = 0
        local creepList = {}
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		for _, creep in pairs(nEnemyLaneCreeps)
		do
			-- if J.IsValid(creep)
			-- and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
			-- and creep:GetHealth() <= nDamage
			-- then
			-- 	local nCreepInRangeHero = creep:GetNearbyHeroes(500, false, BOT_MODE_NONE)

			-- 	if nCreepInRangeHero ~= nil and #nCreepInRangeHero >= 1
            --     and J.GetMP(bot) > 0.33
			-- 	then
			-- 		return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
			-- 	end
			-- end

            if J.IsValid(creep)
            and creep:GetHealth() <= nDamage
            then
                canKill = canKill + 1
                table.insert(creepList, creep)
            end
		end

        if canKill >= 2
        and J.GetMP(bot) > 0.25
        and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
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
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

        if (J.IsRetreating(allyHero) or (not J.IsCore(bot) and J.GetHP(allyHero) < 0.55))
        and allyHero:WasRecentlyDamagedByAnyHero(2.1)
        and not allyHero:IsIllusion()
        and (J.GetMP(bot) > 0.59 or (not J.IsCore(bot) and J.GetMP(bot) > 0.25))
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.IsInRange(allyHero, nAllyInRangeEnemy[1], 400)
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and (J.IsRunning(allyHero) or not J.IsCore(bot))
            and nAllyInRangeEnemy[1]:IsFacingLocation(allyHero:GetLocation(), 30)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetExtrapolatedLocation(nCastPoint)
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderTreeDance()
    if not J.CanCastAbility(TreeDance)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    if bot:HasModifier('modifier_monkey_king_bounce_perch')
    and not J.IsRetreating(bot)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = TreeDance:GetCastRange()
    local botTarget = J.GetProperTarget(bot)

	local nEnemyHeroes = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
	if nEnemyHeroes == nil
    then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	if J.IsGoingOnSomeone(bot)
    and PrimalSpring ~= nil
    and (PrimalSpring ~= nil and not PrimalSpring:IsNull() and PrimalSpring:IsCooldownReady())
    and bot:GetMana() >= (PrimalSpring ~= nil and not PrimalSpring:IsNull() and PrimalSpring:GetManaCost() or 0)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsInRange(bot, botTarget, 450)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			local nTrees = bot:GetNearbyTrees(nCastRange)

            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1000, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            and nTrees ~= nil and #nTrees >= 1
            then
                local bestTree = nil
                local bestDist = math.huge
                for _, tree in pairs(nTrees) do
                    local treeLoc = GetTreeLocation(tree)
                    if GetUnitToLocationDistance(bot, treeLoc) <= nCastRange
                    and (IsLocationVisible(treeLoc)
                        or IsLocationPassable(treeLoc))
                    then
                        local dist = GetUnitToLocationDistance(botTarget, treeLoc)
                        if dist < bestDist then
                            bestDist = dist
                            bestTree = tree
                        end
                    end
                end

                if bestTree ~= nil then
                    return BOT_ACTION_DESIRE_HIGH, bestTree
                end
            end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (J.GetHP(bot) < 0.65 and bot:WasRecentlyDamagedByAnyHero(2.2)))
            and bot:DistanceFromFountain() > 1000
            then
                local nTrees = bot:GetNearbyTrees(nCastRange)
                local furthest = GetFurthestTree(nTrees)

                if furthest ~= nil
                and (IsLocationVisible(GetTreeLocation(furthest))
			        or IsLocationPassable(GetTreeLocation(furthest)))
                then
                    return BOT_ACTION_DESIRE_HIGH, furthest
                end
            end
        end
	end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.35
    and PrimalSpring ~= nil
    and (PrimalSpring ~= nil and not PrimalSpring:IsNull() and PrimalSpring:IsCooldownReady())
    and bot:GetMana() >= (PrimalSpring ~= nil and not PrimalSpring:IsNull() and PrimalSpring:GetManaCost() or 0)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        if nNeutralCreeps ~= nil
        and ((#nNeutralCreeps >= 3)
            or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep()))
        then
            local nTrees = nNeutralCreeps[1]:GetNearbyTrees(nCastRange)

            if nTrees ~= nil and #nTrees >= 1
            then
                for _, tree in pairs(nTrees) do
                    local treeLoc = GetTreeLocation(tree)
                    if GetUnitToLocationDistance(bot, treeLoc) <= nCastRange
                    and (IsLocationVisible(treeLoc)
                        or IsLocationPassable(treeLoc))
                    then
                        return BOT_ACTION_DESIRE_HIGH, tree
                    end
                end
            end
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        then
            local nTrees = nEnemyLaneCreeps[1]:GetNearbyTrees(nCastRange)

            if nTrees ~= nil and #nTrees >= 1
            then
                for _, tree in pairs(nTrees) do
                    local treeLoc = GetTreeLocation(tree)
                    if GetUnitToLocationDistance(bot, treeLoc) <= nCastRange
                    and (IsLocationVisible(treeLoc)
                        or IsLocationPassable(treeLoc))
                    then
                        return BOT_ACTION_DESIRE_HIGH, tree
                    end
                end
            end
        end
    end

    -- Support Monkey King tree-perch scouting during roaming/warding
    if not J.IsCore(bot)
    and not J.IsInLaningPhase()
    and (bot:GetActiveMode() == BOT_MODE_ROAM or bot:GetActiveMode() == BOT_MODE_WARD)
    and #nEnemyHeroes == 0
    then
        local nTrees = bot:GetNearbyTrees(nCastRange)
        if nTrees ~= nil and #nTrees >= 1
        then
            local treeLoc = GetTreeLocation(nTrees[1])
            if GetUnitToLocationDistance(bot, treeLoc) <= nCastRange
            and (IsLocationVisible(treeLoc) or IsLocationPassable(treeLoc))
            then
                return BOT_ACTION_DESIRE_MODERATE, nTrees[1]
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderPrimalSpring()
    if (PrimalSpring == nil or PrimalSpring:IsNull() or PrimalSpring:IsHidden())
    or not J.CanCastAbility(PrimalSpring)
    or not PrimalSpring:IsActivated()
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nMaxDistance = PrimalSpring:GetCastRange()
    if not nMaxDistance or nMaxDistance <= 0 then
        nMaxDistance = 800
    end
	local nChannelTime = PrimalSpring:GetChannelTime()
	local nRadius = PrimalSpring:GetSpecialValueInt('impact_radius')

	if J.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nMaxDistance, nRadius, nChannelTime, 0)
		if nLocationAoE.count >= 2
		then
            local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
            if realEnemyCount ~= nil and #realEnemyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
		end
	end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local weakestTarget = J.GetAttackableWeakestUnit(bot, nMaxDistance, true, true)

        if J.IsValidTarget(weakestTarget)
        and not J.IsSuspiciousIllusion(weakestTarget)
        and not weakestTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not weakestTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not weakestTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        and not J.IsLocationInChrono(weakestTarget:GetLocation())
        and not J.IsLocationInBlackHole(weakestTarget:GetLocation())
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(weakestTarget, 1000, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, weakestTarget:GetExtrapolatedLocation(nChannelTime)
            end
		end
	end

    if J.IsRetreating(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], nMaxDistance)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (J.GetHP(bot) < 0.71 and bot:WasRecentlyDamagedByAnyHero(2.2)))
            then
                local loc = J.GetEscapeLoc()
		        return BOT_ACTION_DESIRE_MODERATE, J.Site.GetXUnitsTowardsLocation(bot, loc, nMaxDistance)
            end
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and not (J.IsInLaningPhase() and not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200))
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1000, true, BOT_MODE_NONE)
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nMaxDistance, nRadius, nChannelTime, 0)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nMaxDistance, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
        and nLocationAoE.count >= 4
        and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.35
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nMaxDistance, nRadius, nChannelTime, 0)

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nMaxDistance)
        if nNeutralCreeps ~= nil
        and ((#nNeutralCreeps >= 3 and nLocationAoE.count >= 3)
            or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep() and nLocationAoE.count >= 2))
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nMaxDistance, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and nLocationAoE.count >= 3
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    if J.IsLaning(bot)
    and not (not J.IsCore(bot) and J.IsThereNonSelfCoreNearby(1200))
    then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nMaxDistance, nRadius, nChannelTime, 0)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nMaxDistance, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
        and nLocationAoE.count >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderMischief()
    if not J.CanCastAbility(Mischief)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsStunProjectileIncoming(bot, 600)
	then
		return BOT_ACTION_DESIRE_HIGH
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderWukongsCommand()
    if not J.CanCastAbility(WukongsCommand)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = WukongsCommand:GetSpecialValueInt('cast_range')
	local nRadius = WukongsCommand:GetSpecialValueInt('second_radius')
    local botTarget = J.GetProperTarget(bot)

	if J.IsInTeamFight(bot, 1200)
	then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius / 2, 1, 0)
		if nLocationAoE.count >= 2
		then
            local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
            if realEnemyCount ~= nil and #realEnemyCount >= 2
            and not J.IsLocationInChrono(nLocationAoE.targetloc)
            and not J.IsLocationInBlackHole(nLocationAoE.targetloc)
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
		end
	end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.CanCastOnMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        -- and J.IsCore(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        and not J.IsLocationInChrono(botTarget:GetLocation())
        and not J.IsLocationInBlackHole(botTarget:GetLocation())
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1000, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(1)
            end
		end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

-- Helper Funcs
function GetFurthestTree(nTrees)
	if GetAncient(GetTeam()) == nil then return nil end

	local furthest = nil
	local fDist = 10000

	for _, tree in pairs(nTrees)
	do
		local dist = GetUnitToLocationDistance(GetAncient(GetTeam()), GetTreeLocation(tree))

		if dist < fDist
        then
			furthest = tree
			fDist = dist
		end
	end

	return furthest
end

return X