local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local R             = dofile( GetScriptDirectory()..'/FunLib/rubick_utility' )
local SPL           = dofile( GetScriptDirectory()..'/FunLib/spell_prob_list' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {--pos4,5
                        ['t25'] = {10, 0},
                        ['t20'] = {10, 0},
                        ['t15'] = {10, 0},
                        ['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{1,2,2,3,2,6,2,3,3,3,1,6,1,1,6},--pos4,5
						{2,1,2,3,2,6,2,3,3,3,1,6,1,1,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_bottle",
    "item_boots",
    "item_magic_wand",
    "item_essence_distiller",
    "item_blink",
    "item_aether_lens",
    "item_travel_boots",
    "item_cyclone",
    "item_aghanims_shard",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_shivas_guard",
    "item_travel_boots_2",--
    "item_wind_waker",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_magic_stick",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_essence_distiller",
    "item_glimmer_cape",--
    "item_aether_lens",
    "item_aghanims_shard",
    "item_consecrated_wraps",
    "item_force_staff",--
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_guardian_greaves",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_magic_stick",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_essence_distiller",
    "item_blink",
    "item_aether_lens",
    "item_aghanims_shard",
    "item_consecrated_wraps",
    "item_aeon_disk",
    "item_ultimate_scepter",
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_arcane_blink",--
    "item_guardian_greaves",--
    "item_moon_shard",
}
sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",

    "item_boots",
    "item_magic_wand",
    "item_dagon_2",
    "item_travel_boots",
    "item_cyclone",
    "item_ultimate_scepter",
    "item_octarine_core",--
    "item_dagon_5",--
    "item_aghanims_shard",
    "item_ultimate_scepter_2",
    "item_shivas_guard",--
    "item_sheepstick",--
    "item_travel_boots_2",--
    "item_wind_waker",--
    "item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_magic_stick",
    "item_ring_of_protection",

    "item_helm_of_iron_will",
    "item_boots",
    "item_magic_wand",
    "item_phase_boots",
    "item_veil_of_discord",
    "item_lotus_orb",--
    "item_ultimate_scepter",
    "item_blink",
    "item_shivas_guard",--
    "item_black_king_bar",--
    "item_travel_boots",
    "item_overwhelming_blink",--
    "item_ultimate_scepter_2",
    "item_octarine_core",--
    "item_travel_boots_2",--
    "item_aghanims_shard",
    "item_moon_shard",
}


X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_travel_boots",
	"item_bottle",

	"item_consecrated_wraps",
	"item_magic_wand",

	"item_aeon_disk",
	"item_magic_wand",

	"item_aeon_disk",
	"item_essence_distiller",

	"item_force_staff",
	"item_essence_distiller",

	"item_octarine_core",
	"item_essence_distiller",

	"item_ultimate_scepter",
	"item_magic_wand",

	"item_travel_boots_2",
	"item_arcane_boots",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Telekinesis       = bot:GetAbilityByName('rubick_telekinesis')
local TelekinesisLand   = bot:GetAbilityByName('rubick_telekinesis_land')
local FadeBolt          = bot:GetAbilityByName('rubick_fade_bolt')
-- local ArcaneSupremacy   = bot:GetAbilityByName('rubick_null_field')
local StolenSpell1      = bot:GetAbilityByName('rubick_empty1')
local StolenSpell2      = bot:GetAbilityByName('rubick_empty2')
local SpellSteal        = bot:GetAbilityByName('rubick_spell_steal')

local TelekinesisDesire, TelekinesisTarget
local TelekinesisLandDesire, TelekinesisLandLocation
local FadeBoltDesire, FadeBoltTarget
local SpellStealDesire, SpellStealTarget

local botTarget
local lastTimeStealSpell = 0

if bot.shouldBlink == nil then bot.shouldBlink = false end

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	Telekinesis = bot:GetAbilityByName('rubick_telekinesis')
	TelekinesisLand = bot:GetAbilityByName('rubick_telekinesis_land')
	FadeBolt = bot:GetAbilityByName('rubick_fade_bolt')
	SpellSteal = bot:GetAbilityByName('rubick_spell_steal')

    -- if Rubick is in good health condition and is casting an ability with some enmey still nearby, don't consider any other spells.
    if J.GetHP(bot) > 0.3
    and not J.IsRetreating(bot)
    and (bot:IsChanneling()
    or bot:IsUsingAbility()
    or bot:IsCastingAbility())
    then
        local nEnemyHeroes = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)
        if nEnemyHeroes ~= nil and #nEnemyHeroes > 0 then
            return
        end
    end

    botTarget = J.GetProperTarget(bot)
    StolenSpell1 = bot:GetAbilityInSlot(3)
    StolenSpell2 = bot:GetAbilityInSlot(4)

    -- consider using whatever it has first
    if X.ConsiderStolenSpell1() then return end
    if X.ConsiderStolenSpell2() then return end

    -- consdier stealing
    SpellStealDesire, SpellStealTarget = X.ConsiderSpellSteal()
    if SpellStealDesire > 0
    then
        bot:Action_UseAbilityOnEntity(SpellSteal, SpellStealTarget)
        lastTimeStealSpell = DotaTime()
        return
    end

    TelekinesisDesire, TelekinesisTarget = X.ConsiderTelekinesis()
    if TelekinesisDesire > 0
    then
        bot.teleTarget = TelekinesisTarget
        bot:Action_UseAbilityOnEntity(Telekinesis, TelekinesisTarget)
        return
    end

    TelekinesisLandDesire, TelekinesisLandLocation = X.ConsiderTelekinesisLand()
    if TelekinesisLandDesire > 0
    then
        bot:Action_UseAbilityOnLocation(TelekinesisLand, TelekinesisLandLocation)
        bot.isChannelLand = false
        bot.isSaveUltLand= false
        bot.isEngagingLand = false
        bot.isRetreatLand = false
        bot.isSaveAllyLand = false
        return
    end

    FadeBoltDesire, FadeBoltTarget = X.ConsiderFadeBolt()
    if FadeBoltDesire > 0
    then
        bot:Action_UseAbilityOnEntity(FadeBolt, FadeBoltTarget)
        return
    end
end

function X.ConsiderTelekinesis()
    if (Telekinesis == nil or Telekinesis:IsNull() or Telekinesis:IsHidden())
    or not J.CanCastAbility(Telekinesis)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, Telekinesis:GetCastRange())

	local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange + 300, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
		then
            if enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero)
            then
                bot.isChannelLand = true
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
		end
	end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
        if J.HasAghanimsShard(bot)
        then
            for _, allyHero in pairs(nInRangeAlly)
            do
                if J.IsValidHero(allyHero)
                and J.IsCore(allyHero)
                and J.IsInRange(bot, allyHero, nCastRange)
                and not J.IsSuspiciousIllusion(allyHero)
                and not allyHero:IsInvulnerable()
                and not allyHero:IsAttackImmune()
                and not allyHero:HasModifier('modifier_furion_sprout_damage')
                and not allyHero:HasModifier('modifier_legion_commander_duel')
                and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                then
                    if allyHero:HasModifier('modifier_enigma_black_hole_pull')
                    or allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    then
                        bot.isSaveUltLand = true
                        return BOT_ACTION_DESIRE_HIGH, allyHero
                    end
                end
            end
        end

		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange + 150)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_furion_sprout_damage')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            nInRangeAlly =  J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
            nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            and not (#nInRangeEnemy == 0 and #nInRangeAlly >= #nInRangeEnemy + 2)
            then
                bot.isEngagingLand = true
                return BOT_ACTION_DESIRE_HIGH, botTarget
            end
		end
	end

    if J.IsRetreating(bot)
	then
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
		for _, enemyHero in pairs(nInRangeEnemy)
		do
			if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_furion_sprout_damage')
			then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and (#nTargetInRangeAlly > #nInRangeAlly
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    bot.isRetreatLand = true
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
			end
		end
	end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(2)
        and not allyHero:IsIllusion()
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and nAllyInRangeEnemy[1]:IsFacingLocation(allyHero:GetLocation(), 30)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_legion_commander_duel')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_enigma_black_hole_pull')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_furion_sprout_damage')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                bot.isSaveAllyLand = true
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]
            end
        end
    end

	if J.IsDoingRoshan(bot)
	then
        -- Remove Spell Block
		if J.IsRoshan(botTarget)
        and J.CanCastOnMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        and botTarget:HasModifier('modifier_roshan_spell_block')
		then
			return BOT_ACTION_DESIRE_LOW, botTarget
		end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderTelekinesisLand()
    if (TelekinesisLand == nil or TelekinesisLand:IsNull() or TelekinesisLand:IsHidden())
    or not J.CanCastAbility(TelekinesisLand)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nDistance = Telekinesis ~= nil and not Telekinesis:IsNull() and Telekinesis:GetSpecialValueInt('max_land_distance') or 0
    if nDistance <= 0 then nDistance = 375 end

    local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
    local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

    if J.IsValidHero(botTarget)
    and not J.IsSuspiciousIllusion(botTarget)
    then
        nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
        nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)
    end

    if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
    and J.IsValid(bot.teleTarget)
    then
        if bot.isChannelLand ~= nil
        and bot.isChannelLand == true
        then
            if #nInRangeAlly >= #nInRangeEnemy
            then
                if J.IsInRange(bot, bot.teleTarget, nDistance)
                then
                    return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
                end

                if not J.IsInRange(bot, bot.teleTarget, nDistance)
                then
                    return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot.teleTarget, bot:GetLocation(), nDistance)
                end
            end

            if #nInRangeEnemy > #nInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot.teleTarget, J.GetEnemyFountain(), nDistance)
            end
        end

        if bot.isSaveUltLand ~= nil
        and bot.isSaveUltLand == true
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot.teleTarget, J.GetTeamFountain(), nDistance)
        end

        if bot.isEngagingLand ~= nil
        and bot.isEngagingLand == true
        then
            if J.IsInRange(bot, bot.teleTarget, nDistance)
            then
                return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
            end

            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot.teleTarget, bot:GetLocation(), nDistance)
        end

        if bot.isRetreatLand ~= nil
        and bot.isRetreatLand == true
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot.teleTarget, J.GetEnemyFountain(), nDistance)
        end

        if bot.isSaveAllyLand ~= nil
        and bot.isSaveAllyLand == true
        then
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot.teleTarget, J.GetEnemyFountain(), nDistance)
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderFadeBolt()
    if not J.CanCastAbility(FadeBolt)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, FadeBolt:GetCastRange())
    local nDamage = FadeBolt:GetSpecialValueInt('damage')
    local nRadius = FadeBolt:GetSpecialValueInt('radius')

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_rubick_telekinesis')
        then
            if J.IsInEtherealForm(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end

            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(1.5)
        and not allyHero:IsIllusion()
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.CanCastOnNonMagicImmune(nAllyInRangeEnemy[1])
            and J.CanCastOnTargetAdvanced(nAllyInRangeEnemy[1])
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and J.IsChasingTarget(nAllyInRangeEnemy[1], allyHero)
            and J.IsAttacking(nAllyInRangeEnemy[1])
            and nAllyInRangeEnemy[1]:IsFacingLocation(allyHero:GetLocation(), 30)
            and not J.IsChasingTarget(nAllyInRangeEnemy[1], bot)
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            and not J.IsTaunted(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_rubick_telekinesis')
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]
            end
        end
    end

    if J.IsInTeamFight(bot, 1200)
    then
        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nCastRange)
        local target = nil
        local hp = 100000

        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_rubick_telekinesis')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)
                local currHP = enemyHero:GetHealth()

                if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly >= 1
                and currHP < hp
                then
                    hp = currHP
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.CanCastOnTargetAdvanced(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
        and not botTarget:HasModifier('modifier_rubick_telekinesis')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(bot,1200, true, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and #nInRangeAlly >= #nInRangeEnemy
            then
                return BOT_ACTION_DESIRE_HIGH, botTarget
            end
        end
    end

    if J.IsRetreating(bot)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and J.IsAttacking(enemyHero)
            and not J.IsInRange(bot, enemyHero, 300)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
                local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

    local bCore = J.IsCore(bot)
    local nMP = J.GetMP(bot)

    -- Farming (neutral camps + lane waves; trust Desire layer for pos 1-5)
    if J.IsFarming(bot) and nMP > 0.30
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
        if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 then
            local validCount = 0
            local bestCreep = nil
            local bestHP = 0
            for _, creep in pairs(nNeutralCreeps) do
                if J.IsValid(creep) and J.CanBeAttacked(creep) and J.CanCastOnNonMagicImmune(creep) and not J.IsRoshan(creep) then
                    validCount = validCount + 1
                    if creep:GetHealth() > bestHP then
                        bestHP = creep:GetHealth()
                        bestCreep = creep
                    end
                end
            end
            if bestCreep ~= nil and (validCount >= 2 or bestCreep:IsAncientCreep() or bestHP >= 500) then
                return BOT_ACTION_DESIRE_HIGH, bestCreep
            end
        end

        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
        and J.IsValid(nEnemyLaneCreeps[1])
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[1]
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
    and (bCore or not J.IsThereNonSelfCoreNearby(1200))
    and nMP > 0.30
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and J.IsValid(nEnemyLaneCreeps[1])
        and J.CanBeAttacked(nEnemyLaneCreeps[1])
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, nEnemyLaneCreeps[1]
        end
    end

    if J.IsLaning(bot)
	then
        -- Core laning harass (chunks enemy laner and reduces their attack damage!)
        if bCore and nMP > 0.45 then
            for _, enemyHero in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                then
                    return BOT_ACTION_DESIRE_MODERATE, enemyHero
                end
            end
        end

        -- Laning CS: Pos 4/5 supports yield when allied core is within 1200
        if bCore or not J.IsThereNonSelfCoreNearby(1200) then
            local creepList = {}
            local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            for _, creep in pairs(nEnemyLaneCreeps)
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                and creep:GetHealth() <= nDamage
                and nMP > 0.30
                then
                    if bCore
                    or (nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
                        and GetUnitToUnitDistance(creep, nInRangeEnemy[1]) < 500)
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep
                    end
                end

                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and creep:GetHealth() <= nDamage
                then
                    table.insert(creepList, creep)
                end
            end

            if nMP > 0.30
            and (bCore or (nInRangeEnemy ~= nil and #nInRangeEnemy >= 1))
            and #creepList >= 2
            and J.CanBeAttacked(creepList[1])
            then
                return BOT_ACTION_DESIRE_HIGH, creepList[1]
            end
        end
	end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not botTarget:HasModifier('modifier_roshan_spell_block')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderStolenSpell1()
    if StolenSpell1 == nil
    or StolenSpell1:GetName() == 'rubick_empty1'
    or not J.CanCastAbility(StolenSpell1)
    then
        return false
    end

    return R.ConsiderStolenSpell(StolenSpell1)
end

function X.ConsiderStolenSpell2()
    if StolenSpell2 == nil
    or StolenSpell2:GetName() == 'rubick_empty2'
    or not J.CanCastAbility(StolenSpell2)
    then
        return false
    end

    return R.ConsiderStolenSpell(StolenSpell2)
end

function X.ConsiderSpellSteal()
    if not J.CanCastAbility(SpellSteal)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end
    if DotaTime() - lastTimeStealSpell < 60 then
        -- or low cd high dmg spells
        if StolenSpell1 ~= nil and J.CanCastAbility(StolenSpell1) and StolenSpell1:IsUltimate() and not bot:HasScepter() then
            return BOT_ACTION_DESIRE_NONE, nil
        end
        if StolenSpell2 ~= nil and J.CanCastAbility(StolenSpell2) and StolenSpell2:IsUltimate() then
            return BOT_ACTION_DESIRE_NONE, nil
        end
    end
    if StolenSpell1 ~= nil and not StolenSpell1:IsNull() and StolenSpell1:GetCooldownTimeRemaining() < 5
        and math.max((StolenSpell1 ~= nil and not StolenSpell1:IsNull() and StolenSpell1:GetAbilityDamage() or 0) or 0, StolenSpell1:GetSpecialValueInt('damage') or 0) >= 280 then
        return BOT_ACTION_DESIRE_NONE, nil
    end
    if StolenSpell2 ~= nil and not StolenSpell2:IsNull() and StolenSpell2:GetCooldownTimeRemaining() < 5
        and math.max((StolenSpell2 ~= nil and not StolenSpell2:IsNull() and StolenSpell2:GetAbilityDamage() or 0) or 0, StolenSpell2:GetSpecialValueInt('damage') or 0) >= 280 then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, SpellSteal:GetCastRange())

    local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nCastRange + 300)
    for _, enemyHero in pairs(nInRangeEnemy)
    do
        -- print("Rubick considering spell steal on an enemy...")
        if J.IsValidHero(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not J.IsMeepoClone(enemyHero)
        then
            -- print("Rubick considering spell steal on a valid target enemy...")
            if enemyHero:IsUsingAbility()
            or enemyHero:IsCastingAbility()
            or J.IsCastingUltimateAbility(enemyHero)
            or enemyHero:GetLevel() > 10
            then
                -- print("Rubick considering spell steal on a valid target enemy that casted an ability...")
                local ss1Weight = (StolenSpell1 ~= nil and SPL.GetSpellReplaceWeight(StolenSpell1:GetName()) or 1) * 100
                local ranInt = RandomInt(1, 70)
                -- print("Rubick considering spell steal on a valid target enemy that casted an ability: weight="..ss1Weight..", random int="..ranInt)

                if bot:HasScepter()
                then
                    local ss2Weight = (StolenSpell2 ~= nil and SPL.GetSpellReplaceWeight(StolenSpell2:GetName()) or 1) * 100

                    if ss1Weight >= ranInt
                    and ss2Weight >= RandomInt(1, 70)
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero
                    end

                    if ss2Weight >= ranInt
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero
                    end
                else
                    if ss1Weight >= ranInt
                    then
                        return BOT_ACTION_DESIRE_HIGH, enemyHero
                    end
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X