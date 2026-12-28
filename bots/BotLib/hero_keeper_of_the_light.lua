-- Credit goes to Furious Puppy for Bot Experiment

local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						{
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {
                            ['t25'] = {0, 10},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        }
}

local tAllAbilityBuildList = {
						{1,3,1,3,1,6,1,3,3,2,6,2,2,2,6},--pos2
                        {1,3,1,3,1,6,1,3,3,2,6,2,2,2,6},--pos4,5
}

local nAbilityBuildList = tAllAbilityBuildList[1]
if sRole == 'pos_2' then nAbilityBuildList = tAllAbilityBuildList[1] end
if sRole == 'pos_4' then nAbilityBuildList = tAllAbilityBuildList[2] end
if sRole == 'pos_5' then nAbilityBuildList = tAllAbilityBuildList[2] end

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1])
if sRole == 'pos_2' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1]) end
if sRole == 'pos_4' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end
if sRole == 'pos_5' then nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2]) end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_2'] = {
    "item_faerie_fire",
    "item_mantle",
    "item_circlet",
    "item_double_branches",
    "item_tango",

    "item_null_talisman",
    "item_boots",
    "item_magic_wand",
    "item_spirit_vessel",--
    "item_travel_boots",
    "item_octarine_core",--
    "item_black_king_bar",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_sheepstick",--
    "item_cyclone",
    "item_wind_waker",--
    "item_aghanims_shard",
    "item_moon_shard",
    "item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_2']

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_2']

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_faerie_fire",
    "item_clarity",
    "item_blood_grenade",

    "item_boots",
    "item_urn_of_shadows", -- Alternative: item_essence_distiller (if not going spirit_vessel)
    "item_arcane_boots",
    "item_glimmer_cape",--
    "item_spirit_vessel",--
	"item_kaya_and_sange",--
    "item_guardian_greaves",--
    "item_octarine_core",--
    "item_sheepstick",--
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_faerie_fire",
    "item_blood_grenade",

    "item_arcane_boots",
    "item_solar_crest",--
    "item_glimmer_cape",--
    "item_mekansm",
    "item_cyclone",
    "item_guardian_greaves",--
    "item_lotus_orb",--
    "item_sheepstick",--
    "item_wind_waker",--
    "item_ultimate_scepter_2",
    "item_aghanims_shard",
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_octarine_core", "item_null_talisman",
    "item_black_king_bar", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end
end

-- Ability handles (re-fetched each tick in SkillsComplement for safety)
local Illuminate    = bot:GetAbilityByName('keeper_of_the_light_illuminate')
local IlluminateEnd = bot:GetAbilityByName('keeper_of_the_light_illuminate_end')
local BlindingLight = bot:GetAbilityByName('keeper_of_the_light_blinding_light')
local ChakraMagic   = bot:GetAbilityByName('keeper_of_the_light_chakra_magic')
local SolarBind     = bot:GetAbilityByName('keeper_of_the_light_radiant_bind')
local WillOWisp     = bot:GetAbilityByName('keeper_of_the_light_will_o_wisp')
local SpiritForm    = bot:GetAbilityByName('keeper_of_the_light_spirit_form')

local IlluminateDesire, IlluminateLocation
local IlluminateEndDesire
local BlindingLightDesire, BlindingLightLocation
local ChakraMagicDesire, ChakraMagicTarget
local SolarBindDesire, SolarBindTarget
local WillOWispDesire, WillOWispLocation
local SpiritFormDesire

local IlluminateCastedTime = -100

local nAllyHeroes, nEnemyHeroes
local botTarget
local botHP

function X.SkillsComplement()
    Illuminate    = bot:GetAbilityByName('keeper_of_the_light_illuminate')
    IlluminateEnd = bot:GetAbilityByName('keeper_of_the_light_illuminate_end')
    if bot:IsAlive()
    and not bot:IsStunned()
    and not bot:IsHexed()
    and not bot:IsSilenced()
    and not bot:IsNightmared()
    and not J.IsCommandRestricted(bot)
    then
        IlluminateEndDesire = X.ConsiderIlluminateEnd()
        if IlluminateEndDesire > 0 then
            bot:Action_UseAbility(IlluminateEnd)
            bot.illuminate_status = nil
            return
        end
    end

    if J.CanNotUseAbility(bot) then return end

    -- Re-fetch remaining ability handles each tick for safety
    BlindingLight = bot:GetAbilityByName('keeper_of_the_light_blinding_light')
    ChakraMagic   = bot:GetAbilityByName('keeper_of_the_light_chakra_magic')
    SolarBind     = bot:GetAbilityByName('keeper_of_the_light_radiant_bind')
    WillOWisp     = bot:GetAbilityByName('keeper_of_the_light_will_o_wisp')
    SpiritForm    = bot:GetAbilityByName('keeper_of_the_light_spirit_form')

    -- Cache per-tick variables
    nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
    botTarget = J.GetProperTarget(bot)
    botHP = J.GetHP(bot)

    SpiritFormDesire = X.ConsiderSpiritForm()
    if SpiritFormDesire > 0
    then
        bot:Action_UseAbility(SpiritForm)
        return
    end

    SolarBindDesire, SolarBindTarget = X.ConsiderSolarBind()
    if SolarBindDesire > 0
    then
        bot:Action_UseAbilityOnEntity(SolarBind, SolarBindTarget)
        return
    end

    WillOWispDesire, WillOWispLocation = X.ConsiderWillOWisp()
    if WillOWispDesire > 0
    then
        bot:Action_UseAbilityOnLocation(WillOWisp, WillOWispLocation)
        return
    end

    BlindingLightDesire, BlindingLightLocation = X.ConsiderBlindingLight()
    if BlindingLightDesire > 0
    then
        bot:Action_UseAbilityOnLocation(BlindingLight, BlindingLightLocation)
        return
    end

    IlluminateDesire, IlluminateLocation = X.ConsiderIlluminate()
    if IlluminateDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Illuminate, IlluminateLocation)
        IlluminateCastedTime = DotaTime()
        return
    end

    ChakraMagicDesire, ChakraMagicTarget = X.ConsiderChakraMagic()
    if ChakraMagicDesire > 0
    then
        bot:Action_UseAbilityOnEntity(ChakraMagic, ChakraMagicTarget)
        return
    end
end

function X.ConsiderIlluminate()
    if not J.CanCastAbility(Illuminate) then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    bot.illuminate_status = nil

    local nTravelDist = Illuminate:GetSpecialValueInt('range')
    local nRadius = Illuminate:GetSpecialValueInt('radius')
    local nMaxDamage = Illuminate:GetSpecialValueInt('total_damage')
    local nManaAfter = J.GetManaAfter(Illuminate:GetManaCost())

    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if  J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nTravelDist)
        and J.CanCastOnNonMagicImmune(enemyHero)
        then
            if J.CanKillTarget(enemyHero, nMaxDamage, DAMAGE_TYPE_MAGICAL)
            and not J.IsRunning(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            and not enemyHero:HasModifier('modifier_troll_warlord_battle_trance')
            then
                bot.illuminate_status = {'kill', enemyHero}
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end

            if J.IsInEtherealForm(enemyHero)
            or enemyHero:HasModifier('modifier_keeper_of_the_light_radiant_bind')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
		if  J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nTravelDist)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if J.IsFarming(bot) and nManaAfter > 0.25 then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(math.min(nTravelDist, 1200))
        local hValidNeutrals = {}
        for _, creep in pairs(nNeutralCreeps) do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and J.CanCastOnNonMagicImmune(creep)
            then
                table.insert(hValidNeutrals, creep)
            end
        end
        if #hValidNeutrals >= 2 or (#hValidNeutrals == 1 and hValidNeutrals[1]:GetHealth() >= 350) then
            bot.illuminate_status = {'farm', hValidNeutrals}
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(hValidNeutrals)
        end

        local nEnemyCreeps = bot:GetNearbyCreeps(800, true)
        if #nEnemyCreeps >= 2
        and J.IsValid(nEnemyCreeps[1])
        and J.CanBeAttacked(nEnemyCreeps[1])
        and not J.IsRunning(nEnemyCreeps[1])
        then
            local nLocationAoE = bot:FindAoELocation(true, false, nEnemyCreeps[1]:GetLocation(), 0, nRadius, 0, 0)
            if nLocationAoE.count >= 2
            then
                bot.illuminate_status = {'farm', nEnemyCreeps}
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(800, true)
    if J.IsPushing(bot) or J.IsDefending(bot)
    then
        if #nEnemyLaneCreeps >= 3
        and J.IsValid(nEnemyLaneCreeps[1])
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and not J.IsRunning(nEnemyLaneCreeps[1])
        then
            local nLocationAoE = bot:FindAoELocation(true, false, nEnemyLaneCreeps[1]:GetLocation(), 0, nRadius, 0, 0)
            if nLocationAoE.count >= 3 then
                bot.illuminate_status = {'farm', nEnemyLaneCreeps}
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    if  J.IsLaning(bot)
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
    and nManaAfter > 0.28
	then
        local hCreepList = {}
        local nNearbyTower = bot:GetNearbyTowers(1600, true)
		for _, creep in pairs(nEnemyLaneCreeps) do
			if  J.IsValid(creep)
			and J.IsKeyWordUnit('ranged', creep)
            and J.CanBeAttacked(creep)
            and not J.IsRunning(creep)
			and J.CanKillTarget(creep, nMaxDamage, DAMAGE_TYPE_MAGICAL)
			then
				if J.IsValidHero(nEnemyHeroes[1])
                and not J.IsSuspiciousIllusion(nEnemyHeroes[1])
				and GetUnitToUnitDistance(creep, nEnemyHeroes[1]) <= 600
                and (#nNearbyTower == 0 or J.IsValidBuilding(nNearbyTower[1]) and GetUnitToUnitDistance(nNearbyTower[1], creep) > 700)
				then
                    bot.illuminate_status = {'laning', creep}
					return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
				end
			end

            if  J.IsValid(creep)
            and J.CanKillTarget(creep, nMaxDamage, DAMAGE_TYPE_MAGICAL)
            then
                table.insert(hCreepList, creep)
            end
		end

        if #hCreepList >= 2 then
            bot.illuminate_status = {'farm', hCreepList}
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(hCreepList)
        end
	end

    if J.IsDoingRoshan(bot) then
		if J.IsRoshan(botTarget)
		and J.IsInRange(botTarget, bot, nTravelDist)
		and J.CanBeAttacked(botTarget)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if J.IsDoingTormentor(bot) then
		if J.IsTormentor(botTarget)
        and J.IsInRange(botTarget, bot, nTravelDist)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderIlluminateEnd()
    if not J.CanCastAbility(IlluminateEnd)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nChannelTime = (Illuminate ~= nil and not Illuminate:IsNull() and Illuminate:GetSpecialValueInt('max_channel_time') or 0)
    if nChannelTime <= 0 then nChannelTime = 3 end
    local nMaxDamage = (Illuminate ~= nil and not Illuminate:IsNull() and Illuminate:GetSpecialValueInt('total_damage') or 0)
    local nDamage = RemapValClamped(DotaTime(), IlluminateCastedTime, IlluminateCastedTime + nChannelTime, 0, nMaxDamage)

    if bot.illuminate_status ~= nil then
        if bot.illuminate_status[1] == 'kill' then
            if J.IsValidHero(bot.illuminate_status[2]) and J.CanKillTarget(bot.illuminate_status[2], nDamage, DAMAGE_TYPE_MAGICAL) then
                return BOT_ACTION_DESIRE_HIGH
            end
        elseif bot.illuminate_status[1] == 'laning' then
            if J.IsValid(bot.illuminate_status[2]) and J.CanKillTarget(bot.illuminate_status[2], nDamage, DAMAGE_TYPE_MAGICAL) then
                return BOT_ACTION_DESIRE_HIGH
            end
        elseif bot.illuminate_status[1] == 'farm' and type(bot.illuminate_status[2]) == 'table' then
            local aliveCount = 0
            local killableCount = 0
            local hasKillableRanged = false
            for _, creep in pairs(bot.illuminate_status[2]) do
                if J.IsValid(creep) then
                    aliveCount = aliveCount + 1
                    if J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL) then
                        killableCount = killableCount + 1
                        if J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) then
                            hasKillableRanged = true
                        end
                    end
                end
            end
            if aliveCount == 0
            or killableCount >= aliveCount
            or (DotaTime() - IlluminateCastedTime >= 0.8 and (killableCount >= 3 or (hasKillableRanged and killableCount >= 2)))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBlindingLight()
    if not J.CanCastAbility(BlindingLight)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, BlindingLight:GetCastRange())
	local nCastPoint = BlindingLight:GetCastPoint()
    local nDamage = BlindingLight:GetSpecialValueInt('damage')
    local nRadius = BlindingLight:GetSpecialValueInt('radius')
    local nBlindingLightLevel = BlindingLight:GetLevel()

    -- Kill secure: finish off low-HP enemies
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if  J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanCastOnNonMagicImmune(enemyHero)
        then
            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            and not enemyHero:HasModifier('modifier_troll_warlord_battle_trance')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end

            if (enemyHero:HasModifier('modifier_troll_warlord_battle_trance') and J.IsAttacking(enemyHero))
            or (enemyHero:HasModifier('modifier_legion_commander_duel') and J.GetHP(enemyHero) > 0.25)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end
        end
    end

    -- Offensive: push enemy TOWARD your team when going on someone
	if J.IsGoingOnSomeone(bot)
	then
		if  J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            if J.IsChasingTarget(bot, botTarget) then
                -- Place the light behind the target so the push goes toward us
                local vPushOrigin = J.VectorAway(botTarget:GetLocation(), bot:GetLocation(), nCastRange * 0.5)
                return BOT_ACTION_DESIRE_HIGH, vPushOrigin
            end
		end
	end

    -- Self-defense: push enemies away when retreating
	if J.IsRetreating(bot) and not J.IsRealInvisible(bot) and not J.CanCastAbility(SolarBind)
    and bot:WasRecentlyDamagedByAnyHero(3.0)
	then
        for _, enemy in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemy)
            and J.IsInRange(bot, enemy, nRadius)
            and J.IsChasingTarget(enemy, bot)
            and J.CanCastOnNonMagicImmune(enemy)
            and not J.IsDisabled(enemy)
            then
                return BOT_ACTION_DESIRE_HIGH, (bot:GetLocation() + enemy:GetLocation()) / 2
            end
        end
	end

    -- Ally protection: push enemy away from retreating ally
    for _, allyHero in pairs(nAllyHeroes)
    do
        if  J.IsValidHero(allyHero)
        and J.IsInRange(bot, allyHero, nCastRange)
        and J.IsRetreating(allyHero)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(nRadius, true, BOT_MODE_NONE)
            if J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_legion_commander_duel')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                -- Place between the enemy and ally so the knockback pushes the enemy away from the ally
                local vEnemyLoc = nAllyInRangeEnemy[1]:GetLocation()
                local vAllyLoc = allyHero:GetLocation()
                local vPushOrigin = vAllyLoc
                if J.GetDistance(vEnemyLoc, vAllyLoc) > 1 then
                    vPushOrigin = J.VectorTowards(vEnemyLoc, vAllyLoc, nRadius * 0.4)
                end
                if GetUnitToLocationDistance(bot, vPushOrigin) > nCastRange then
                    vPushOrigin = J.VectorTowards(bot:GetLocation(), vPushOrigin, nCastRange)
                end
                return BOT_ACTION_DESIRE_HIGH, vPushOrigin
            end
        end
    end

    -- Creep clearing: use Blinding Light on 4+ lane creeps when pushing/defending (level 3+)
    if nBlindingLightLevel >= 3 and (J.IsPushing(bot) or J.IsDefending(bot)) then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if #nEnemyLaneCreeps >= 4 then
            local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
            if nLocationAoE.count >= 4 then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderChakraMagic()
    if not J.CanCastAbility(ChakraMagic)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, ChakraMagic:GetCastRange())
    local nManaRestore = ChakraMagic:GetSpecialValueInt('mana_restore')

	if (bot:GetMaxMana() - bot:GetMana()) > nManaRestore * 1.2
    then
		return BOT_ACTION_DESIRE_HIGH, bot
	else
		local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)
		for _, allyHero in pairs(nInRangeAlly) do
			if J.IsValidHero(allyHero)
            and ((allyHero:GetMaxMana() - allyHero:GetMana()) > nManaRestore * 1.3)
            then
				return BOT_ACTION_DESIRE_HIGH, allyHero
			end
		end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderSolarBind()
    if not J.CanCastAbility(SolarBind)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, SolarBind:GetCastRange())

	if J.IsGoingOnSomeone(bot)
	then
		if  J.IsValidTarget(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_keeper_of_the_light_radiant_bind')
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if  J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    and not J.CanCastAbility(BlindingLight)
    and bot:WasRecentlyDamagedByAnyHero(3.0)
	then
        for _, enemy in pairs(nEnemyHeroes) do
            if J.IsValidHero(enemy)
            and J.IsInRange(bot, enemy, 400)
            and J.CanCastOnNonMagicImmune(enemy)
            and J.CanCastOnTargetAdvanced(enemy)
            and J.IsChasingTarget(enemy, bot)
            and not J.IsDisabled(enemy)
            and not enemy:HasModifier('modifier_keeper_of_the_light_radiant_bind')
            then
                return BOT_ACTION_DESIRE_HIGH, enemy
            end
        end
	end

    if not J.CanCastAbility(BlindingLight) then
        for _, allyHero in pairs(nAllyHeroes) do
            if  J.IsValidHero(allyHero)
            and J.IsInRange(bot, allyHero, nCastRange)
            and J.IsRetreating(allyHero)
            and not allyHero:IsIllusion()
            then
                local nAllyInRangeEnemy = allyHero:GetNearbyHeroes(400, true, BOT_MODE_NONE)
                if J.IsValidHero(nAllyInRangeEnemy[1])
                and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
                and J.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
                and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
                and not J.IsDisabled(nAllyInRangeEnemy[1])
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
                and not nAllyInRangeEnemy[1]:HasModifier('modifier_keeper_of_the_light_radiant_bind')
                then
                    return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if  J.IsRoshan(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        and not botTarget:HasModifier('modifier_roshan_spell_block')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot) then
        if  J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderWillOWisp()
    if not J.CanCastAbility(WillOWisp)
	then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = J.GetProperCastRange(false, bot, WillOWisp:GetCastRange())
    local nRadius = WillOWisp:GetSpecialValueInt('radius')
    local nCastPoint = WillOWisp:GetCastPoint()
    local nInitialDelay = WillOWisp:GetSpecialValueFloat('off_duration_initial')
    if nInitialDelay == nil or nInitialDelay == 0 then nInitialDelay = 1.0 end
    local nWispDuration = WillOWisp:GetSpecialValueFloat('wisp_duration_tooltip')
    if nWispDuration == nil or nWispDuration == 0 then nWispDuration = 13.4 end

    -- TP-cancel: catch enemies channeling a TP if Wisp can lock them down in time
    for _, enemyHero in pairs(nEnemyHeroes) do
        if  J.IsValidHero(enemyHero)
        and J.IsInRange(bot, enemyHero, nCastRange)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and enemyHero:HasModifier('modifier_teleporting')
        then
            local fTPRemaining = J.GetModifierTime(enemyHero, 'modifier_teleporting')
            -- We need cast point + initial delay to be less than remaining TP time,
            -- and Wisp duration must be enough to actually interrupt
            if fTPRemaining > nCastPoint + nInitialDelay and nWispDuration > 0.5 then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
            end
        end
    end

    -- Teamfight: place Wisp on 2+ enemies (at least one core)
	if J.IsInTeamFight(bot, 1200)
	then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
		if #nInRangeEnemy >= 2 and (J.IsCore(nInRangeEnemy[1]) or J.IsCore(nInRangeEnemy[2])) then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderSpiritForm()
    if not J.CanCastAbility(SpiritForm)
    then
        return BOT_ACTION_DESIRE_NONE
    end

	if J.IsGoingOnSomeone(bot)
	then
		if  J.IsValidTarget(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, 1200)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_troll_warlord_battle_trance')
        and not botTarget:HasModifier('modifier_ursa_enrage')
		then
            -- Transform when we are stronger OR when we can secure the kill
            if J.WeAreStronger(bot, 1600)
            or bot:GetEstimatedDamageToTarget(true, botTarget, 10.0, DAMAGE_TYPE_ALL) > botTarget:GetHealth()
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

return X
