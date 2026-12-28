local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {--pos4,5
                        ['t25'] = {10, 0},
                        ['t20'] = {0, 10},
                        ['t15'] = {10, 0},
                        ['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{3,1,2,3,3,6,3,2,2,2,6,1,1,1,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_faerie_fire",
    "item_wind_lace",

    "item_magic_wand",
    "item_arcane_boots",
    "item_blink",--
    "item_guardian_greaves",--
    "item_cyclone",
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_black_king_bar",--
    "item_lotus_orb",--
    "item_ultimate_scepter_2",
    "item_solar_crest",--
    "item_wind_waker",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_faerie_fire",
    "item_wind_lace",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_boots_of_bearing",--
    "item_pipe",--
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_pavise",
    "item_blink",--
    "item_solar_crest",--
	"item_heavens_halberd",--
    "item_ultimate_scepter_2",
    "item_lotus_orb",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
	"item_tank_outfit",
	"item_echo_sabre",
	"item_blink",
	"item_desolator",--
	"item_black_king_bar",--
	"item_harpoon",--
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_assault",--
	"item_travel_boots",
	"item_aghanims_shard",
	"item_overwhelming_blink",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_desolator",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_magic_wand",

	"item_harpoon",
	"item_bracer",

	"item_pipe",
	"item_magic_wand",

	"item_travel_boots",
	"item_power_treads",

	"item_travel_boots_2",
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

local IceShards         = bot:GetAbilityByName('tusk_ice_shards')
local Snowball          = bot:GetAbilityByName('tusk_snowball')
local LaunchSnowball    = bot:GetAbilityByName('tusk_launch_snowball')
local TagTeam           = bot:GetAbilityByName('tusk_tag_team')
local WalrusKick        = bot:GetAbilityByName('tusk_walrus_kick')
local WalrusPunch       = bot:GetAbilityByName('tusk_walrus_punch')
local DrinkingBuddies   = bot:GetAbilityByName('tusk_drinking_buddies')

local IceShardsDesire, IceShardsLocation
local SnowballDesire, SnowballTarget
local LaunchSnowballDesire
local TagTeamDesire
local WalrusKickDesire, WalrusKickTarget
local WalrusPunchDesire, WalrusPunchTarget
local DrinkingBuddiesDesire, DrinkingBuddiesTarget

local botTarget

if bot.snowballHeroRetreat then bot.snowballHeroRetreat = false end

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	IceShards = bot:GetAbilityByName('tusk_ice_shards')
	Snowball = bot:GetAbilityByName('tusk_snowball')
	LaunchSnowball = bot:GetAbilityByName('tusk_launch_snowball')
	TagTeam = bot:GetAbilityByName('tusk_tag_team')
	WalrusKick = bot:GetAbilityByName('tusk_walrus_kick')
	WalrusPunch = bot:GetAbilityByName('tusk_walrus_punch')
	DrinkingBuddies = bot:GetAbilityByName('tusk_drinking_buddies')

    if LaunchSnowball == nil or LaunchSnowball:IsNull() or LaunchSnowball:IsHidden() then
        bot.snowballHeroRetreat = false
    end

    botTarget = J.GetProperTarget(bot)

    TagTeamDesire = X.ConsiderTagTeam()
    if TagTeamDesire > 0
    then
        bot:Action_UseAbility(TagTeam)
        return
    end

    DrinkingBuddiesDesire, DrinkingBuddiesTarget = X.ConsiderDrinkingBuddies()
    if DrinkingBuddiesDesire > 0 then
        bot:Action_UseAbilityOnEntity(DrinkingBuddies, DrinkingBuddiesTarget)
        return
    end

    IceShardsDesire, IceShardsLocation = X.ConsiderIceShards()
    if IceShardsDesire > 0
    then
        bot:Action_UseAbilityOnLocation(IceShards, IceShardsLocation)
        return
    end

    LaunchSnowballDesire = X.ConsiderLaunchSnowball()
    if LaunchSnowballDesire > 0
    then
        bot:Action_UseAbility(LaunchSnowball)
        bot.snowballHeroRetreat = false
        return
    end

    WalrusPunchDesire, WalrusPunchTarget = X.ConsiderWalrusPunch()
    if WalrusPunchDesire > 0 and J.IsValid(WalrusPunchTarget) and not WalrusPunchTarget:IsAttackImmune()
    then
        bot:Action_UseAbilityOnEntity(WalrusPunch, WalrusPunchTarget)
        return
    end

    SnowballDesire, SnowballTarget = X.ConsiderSnowball()
    if SnowballDesire > 0
    then
        bot:Action_UseAbilityOnEntity(Snowball, SnowballTarget)
        return
    end

    WalrusKickDesire, WalrusKickTarget = X.ConsiderWalrusKick()
    if WalrusKickDesire > 0
    then
        bot:Action_UseAbilityOnEntity(WalrusKick, WalrusKickTarget)
        return
    end
end

function X.ConsiderIceShards()
    if not J.CanCastAbility(IceShards)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, IceShards:GetCastRange())
	local nCastPoint = IceShards:GetCastPoint()
    local nRadius = IceShards:GetSpecialValueInt('shard_width')
	local nDamage = IceShards:GetSpecialValueInt('shard_damage')
	local nSpeed = IceShards:GetSpecialValueInt('shard_speed')
	if nSpeed <= 0 then nSpeed = 1200 end

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local eta = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
            local vLoc = enemyHero:GetExtrapolatedLocation(eta)
            if GetUnitToLocationDistance(bot, vLoc) > nCastRange then
                vLoc = J.VectorTowards(bot:GetLocation(), vLoc, nCastRange)
            end
            return BOT_ACTION_DESIRE_HIGH, vLoc
        end
    end

    if J.IsInTeamFight(bot, 1200)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

        if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
        and not J.IsLocationInChrono(nLocationAoE.targetloc)
        and not J.IsLocationInBlackHole(nLocationAoE.targetloc)
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.IsValid(botTarget)
        and J.CanCastOnMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
            local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly + 1 >= #nInRangeEnemy
            then
                local eta = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint + 0.35
                local vLoc = botTarget:GetExtrapolatedLocation(eta)
                if GetUnitToLocationDistance(bot, vLoc) > nCastRange then
                    vLoc = J.VectorTowards(bot:GetLocation(), vLoc, nCastRange)
                end
                return BOT_ACTION_DESIRE_HIGH, vLoc
            end
		end
	end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        then
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.IsChasingTarget(enemyHero, bot)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not enemyHero:HasModifier('modifier_legion_commander_duel')
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                and (bot:WasRecentlyDamagedByAnyHero(2.5) or #nInRangeEnemy > #nInRangeAlly)
                then
                    local vLoc = enemyHero:GetExtrapolatedLocation(0.3)
                    if GetUnitToLocationDistance(bot, vLoc) > nCastRange then
                        vLoc = J.VectorTowards(bot:GetLocation(), vLoc, nCastRange)
                    end

                    local bTrapsRetreatingAlly = false
                    local nAlliesNearWall = J.GetAlliesNearLoc(vLoc, nRadius)
                    for _, allyHero in pairs(nAlliesNearWall)
                    do
                        if allyHero ~= bot
                        and J.IsValidHero(allyHero)
                        and J.IsRetreating(allyHero)
                        then
                            bTrapsRetreatingAlly = true
                            break
                        end
                    end

                    if not bTrapsRetreatingAlly
                    then
                        return BOT_ACTION_DESIRE_HIGH, vLoc
                    end
                end
            end
        end
    end

    local bCore = J.IsCore(bot)
    local bFarmingMode = J.IsFarming(bot)

    if J.IsLaning(bot)
	then
        local bSupYieldLane = not bCore and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane then
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            if nEnemyLaneCreeps ~= nil and ((bCore and J.GetMP(bot) > 0.35) or (not bCore and J.GetMP(bot) > 0.55))
            then
                for _, creep in pairs(nEnemyLaneCreeps)
                do
                    if J.IsValid(creep)
                    and J.CanBeAttacked(creep)
                    and not creep:HasModifier('modifier_fountain_glyph')
                    and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
                    and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                    end
                end

                if #nEnemyLaneCreeps >= 3 and ((bCore and J.GetMP(bot) > 0.42) or (not J.IsInLaningPhase() and J.GetMP(bot) > 0.55))
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
                end
            end
        end
	end

    if (bFarmingMode or J.IsPushing(bot) or J.IsDefending(bot))
    and J.GetMP(bot) > ((bCore or bFarmingMode) and 0.30 or 0.45)
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nNeutralCreeps)
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

-- no alt-cast support from the api
function X.ConsiderDrinkingBuddies()
    if not J.CanCastAbility(DrinkingBuddies) then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, DrinkingBuddies:GetCastRange())
    local nAllyHeroes = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)

    local hTarget = nil
	local nMaxDamage = 0
    for _, allyHero in pairs(nAllyHeroes) do
        if allyHero ~= bot and J.IsValidHero(allyHero) and not allyHero:IsIllusion() then
            if J.IsStuck(bot) or J.IsStuck(allyHero) then
                return BOT_ACTION_DESIRE_HIGH, allyHero
            end

            if J.IsDoingRoshan(bot)
            then
                if  J.IsRoshan(botTarget)
                and J.CanBeAttacked(botTarget)
                and J.IsInRange(bot, botTarget, 500)
                and J.IsAttacking(bot)
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero
                end
            end

            if J.IsDoingTormentor(bot)
            then
                if  J.IsTormentor(botTarget)
                and J.IsInRange(bot, botTarget, 500)
                and J.IsAttacking(bot)
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero
                end
            end

            if not J.IsDisabled(allyHero)
            and (not J.IsWithoutTarget(allyHero))
            and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not allyHero:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
            then
                local nDamage = allyHero:GetAttackDamage() * allyHero:GetAttackSpeed()
                if nDamage > nMaxDamage then
                    hTarget = allyHero
                    nMaxDamage = nDamage
                end
            end
        end
    end

    if J.IsGoingOnSomeone(bot) and hTarget ~= nil then
		if  J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 1000)
        and J.CanBeAttacked(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local bBotChasing = J.IsChasingTarget(bot, botTarget)
            local bAllyChasing = J.IsChasingTarget(hTarget, botTarget)
            local distbotToTarget = GetUnitToUnitDistance(bot, botTarget)
            local distAllyToTarget = GetUnitToUnitDistance(hTarget, botTarget)
            if (not bBotChasing or (bBotChasing and bAllyChasing and distAllyToTarget < distbotToTarget and distAllyToTarget < 500))
            then
                return BOT_ACTION_DESIRE_HIGH, hTarget
            end
		end
	end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)

    if J.IsRetreating(bot)
	and not J.IsRealInvisible(bot)
	and not bot:HasModifier('modifier_fountain_aura_buff')
    and #nAllyHeroes > 1
	then
        for _, enemyHero in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemyHero)
            and J.IsInRange(bot, enemyHero, 800)
            and J.IsChasingTarget(enemyHero, bot)
            then
                if (bot:WasRecentlyDamagedByAnyHero(3.0) and not J.IsSuspiciousIllusion(enemyHero))
                or (#nAllyHeroes + 2 <= #nEnemyHeroes)
                then
                    for _, allyHero in pairs(nAllyHeroes) do
                        if allyHero ~= bot
                        and J.IsValidHero(allyHero)
                        and not allyHero:IsIllusion()
                        and J.IsRetreating(allyHero)
                        and GetUnitToUnitDistance(allyHero, enemyHero) > GetUnitToUnitDistance(bot, enemyHero)
                        and GetUnitToLocationDistance(enemyHero, ((bot:GetLocation() + allyHero:GetLocation()) / 2)) > 500
                        then
                            return BOT_ACTION_DESIRE_HIGH, allyHero
                        end
                    end
                end
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderSnowball()
    if not J.CanCastAbility(Snowball)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, Snowball:GetCastRange())
    local nDuration = Snowball:GetSpecialValueFloat('snowball_duration')

    local nNearbyEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nNearbyEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and enemyHero:IsChanneling()
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
            local nInRangeEnemy = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly + 1 >= #nInRangeEnemy
            then
                bot.snowballHeroRetreat = false
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

    if J.IsInTeamFight(bot, 1200)
    then
        local strongestTarget = nil
        local dmg = 0
        local lowestHPTarget = nil
        local minHP = math.huge

        for _, enemyHero in pairs(nNearbyEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_legion_commander_duel')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local currDmg = enemyHero:GetEstimatedDamageToTarget(false, bot, nDuration, DAMAGE_TYPE_ALL)
                if currDmg > dmg
                then
                    dmg = currDmg
                    strongestTarget = enemyHero
                end
                local currHP = enemyHero:GetHealth()
                if currHP < minHP
                then
                    minHP = currHP
                    lowestHPTarget = enemyHero
                end
            end
        end

        local hTarget = strongestTarget or lowestHPTarget
        if hTarget ~= nil and J.IsValid(hTarget)
        then
            local nInRangeAlly = J.GetAlliesNearLoc(hTarget:GetLocation(), 1200)
            local nInRangeEnemy = J.GetEnemiesNearLoc(hTarget:GetLocation(), 1200)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= 1
            and #nInRangeAlly + 1 >= #nInRangeEnemy
            then
                bot.snowballHeroRetreat = false
                return BOT_ACTION_DESIRE_HIGH, hTarget
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
		local strongestTarget = nil
		local dmg = 0

		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
		for _, enemyHero in pairs(nInRangeEnemy)
		do
			if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_legion_commander_duel')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
			then
				local currDmg = enemyHero:GetEstimatedDamageToTarget(false, bot, nDuration, DAMAGE_TYPE_ALL)
				if currDmg > dmg
				then
					dmg = currDmg
					strongestTarget = enemyHero
				end
			end
		end

		if strongestTarget ~= nil and J.IsValid(strongestTarget)
		then
            local nInRangeAlly = J.GetAlliesNearLoc(strongestTarget:GetLocation(), 1200)
            nInRangeEnemy = J.GetEnemiesNearLoc(strongestTarget:GetLocation(), 1200)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                bot.snowballHeroRetreat = false
                return BOT_ACTION_DESIRE_HIGH, strongestTarget
            end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)
        local targetCreep = nil
        local dist = 0

        if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeEnemy > #nInRangeAlly
        then
            local hAncient = GetAncient(GetTeam())
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, 600)
                and J.IsChasingTarget(enemyHero, bot)
                and bot:WasRecentlyDamagedByHero(enemyHero, 1.5)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and hAncient ~= nil
                then
                    local vAncientLoc = hAncient:GetLocation()
                    local nCreeps = bot:GetNearbyCreeps(nCastRange, true)
                    for _, creep in pairs(nCreeps)
                    do
                        if J.IsValid(creep)
                        and GetUnitToLocationDistance(creep, vAncientLoc) < GetUnitToLocationDistance(bot, vAncientLoc)
                        and GetUnitToUnitDistance(bot, creep) > nCastRange / 2
                        and dist < GetUnitToUnitDistance(bot, creep)
                        then
                            dist = GetUnitToUnitDistance(bot, creep)
                            targetCreep = creep
                        end
                    end
                end
            end

            if targetCreep ~= nil
            then
                bot.snowballHeroRetreat = false
                return BOT_ACTION_DESIRE_HIGH, targetCreep
            end

            nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, 600)
                and J.IsChasingTarget(enemyHero, bot)
                and bot:WasRecentlyDamagedByHero(enemyHero, 1.5)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not enemyHero:HasModifier('modifier_legion_commander_duel')
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    bot.snowballHeroRetreat = true
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            bot.snowballHeroRetreat = false
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            bot.snowballHeroRetreat = false
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderLaunchSnowball()
    if (LaunchSnowball == nil or LaunchSnowball:IsNull() or LaunchSnowball:IsHidden())
    or not J.CanCastAbility(LaunchSnowball)
    or bot.snowballHeroRetreat
    then
        return BOT_ACTION_DESIRE_NONE
    end

    return BOT_ACTION_DESIRE_HIGH
end

function X.ConsiderTagTeam()
    if not J.CanCastAbility(TagTeam) then
        return BOT_ACTION_DESIRE_NONE
    end

    local nRadius = TagTeam:GetSpecialValueInt('radius')

	if J.IsInTeamFight(bot, 1200)
	then
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius + 100)
		local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
        and nInRangeAlly ~= nil and #nInRangeAlly >= 2
        then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.IsValid(botTarget)
        and J.IsInRange(bot, botTarget, nRadius + 150)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
            local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly + 1 >= #nInRangeEnemy
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    if J.IsDoingRoshan(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,600, false, BOT_MODE_NONE)

        if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        and nInRangeAlly ~= nil and #nInRangeAlly >= 2
        and J.IsAttacking(nInRangeAlly[1])
        and J.IsAttacking(nInRangeAlly[2])
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if (J.IsFarming(bot) or J.IsPushing(bot))
    and J.GetMP(bot) > 0.30
    and J.IsAttacking(bot)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius + 150)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        local nLaneCreeps = bot:GetNearbyLaneCreeps(nRadius + 150, true)
        if nLaneCreeps ~= nil and #nLaneCreeps >= 3
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderWalrusPunch()
    if not J.CanCastAbility(WalrusPunch)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, WalrusPunch:GetCastRange())
    local nSearchRange = math.max(nCastRange, bot:GetAttackRange()) + 225
    local nNearbyEnemyHeroes = J.GetNearbyHeroes(bot, nSearchRange, true, BOT_MODE_NONE)

    for _, enemyHero in pairs(nNearbyEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and enemyHero:IsChanneling()
        and J.CanCastOnMagicImmune(enemyHero)
        and not enemyHero:IsAttackImmune()
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero
        end
    end

    if J.IsInTeamFight(bot, 1200)
    then
        local strongestTarget = nil
        local dmg = 0
        local lowestHPTarget = nil
        local minHP = math.huge

        for _, enemyHero in pairs(nNearbyEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnMagicImmune(enemyHero)
            and not enemyHero:IsAttackImmune()
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_legion_commander_duel')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local currDmg = enemyHero:GetEstimatedDamageToTarget(false, bot, 4, DAMAGE_TYPE_ALL)
                if currDmg > dmg
                then
                    dmg = currDmg
                    strongestTarget = enemyHero
                end
                local currHP = enemyHero:GetHealth()
                if currHP < minHP
                then
                    minHP = currHP
                    lowestHPTarget = enemyHero
                end
            end
        end

        local hTarget = strongestTarget or lowestHPTarget
        if hTarget ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, hTarget
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
		local strongestTarget = nil
		local dmg = 0
		local lowestHPTarget = nil
		local minHP = math.huge

		for _, enemyHero in pairs(nNearbyEnemyHeroes)
		do
			if J.IsValidHero(enemyHero)
            and J.CanCastOnMagicImmune(enemyHero)
            and not enemyHero:IsAttackImmune()
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_legion_commander_duel')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
			then
				local currDmg = enemyHero:GetEstimatedDamageToTarget(false, bot, 4, DAMAGE_TYPE_ALL)
				if currDmg > dmg
				then
					dmg = currDmg
					strongestTarget = enemyHero
				end
				local currHP = enemyHero:GetHealth()
				if currHP < minHP
				then
					minHP = currHP
					lowestHPTarget = enemyHero
				end
			end
		end

		local hTarget = strongestTarget or lowestHPTarget
		if hTarget ~= nil
		then
            return BOT_ACTION_DESIRE_HIGH, hTarget
		end
	end

    if J.IsDoingRoshan(bot)
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,600, false, BOT_MODE_NONE)

        if J.IsRoshan(botTarget)
        and J.CanCastOnMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        and nInRangeAlly ~= nil and #nInRangeAlly >= 2
        and J.IsAttacking(nInRangeAlly[1])
        and J.IsAttacking(nInRangeAlly[2])
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.35
    and J.IsAttacking(bot)
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nSearchRange)
        local strongestCreep = nil
        local maxHP = 0
        for _, creep in pairs(nNeutralCreeps or {})
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not J.IsRoshan(creep)
            and creep:GetHealth() >= 550
            and creep:GetHealth() > maxHP
            then
                maxHP = creep:GetHealth()
                strongestCreep = creep
            end
        end
        if strongestCreep ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, strongestCreep
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderWalrusKick()
    if not J.CanCastAbility(WalrusKick)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, WalrusKick:GetCastRange())
    local nDamage = WalrusKick:GetSpecialValueInt('damage')
    if nDamage == 0 then nDamage = 550 end
    local nPushLength = WalrusKick:GetSpecialValueInt('push_length')
    if nPushLength == 0 then nPushLength = 1200 end

    if J.IsRetreating(bot)
    and bot:GetActiveModeDesire() > 0.5
    and not J.IsRealInvisible(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange + 75, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange + 75)
        and J.CanCastOnMagicImmune(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            if J.CanKillTarget(botTarget, nDamage, DAMAGE_TYPE_MAGICAL)
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget
            end

            local vKickEndLoc = GetUnitToUnitDistance(bot, botTarget) > 0
                and J.VectorTowards(bot:GetLocation(), botTarget:GetLocation(), nPushLength)
                or J.GetFaceTowardDistanceLocation(bot, nPushLength)
            local nAlliesNearEnd = J.GetAlliesNearLoc(vKickEndLoc, 600)
            for _, allyHero in pairs(nAlliesNearEnd)
            do
                if allyHero ~= bot
                and J.IsValidHero(allyHero)
                and not allyHero:IsIllusion()
                and bot:IsFacingLocation(allyHero:GetLocation(), 45)
                and GetUnitToLocationDistance(allyHero, vKickEndLoc) < GetUnitToUnitDistance(botTarget, allyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH, botTarget
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X