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
                        ['t15'] = {0, 10},
                        ['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{3,1,3,2,3,6,3,1,1,1,6,2,2,2,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_faerie_fire",
	"item_magic_stick",
	"item_magic_wand",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_blink",--
	"item_aether_lens",--
	"item_aghanims_shard",
	"item_force_staff",--
	"item_guardian_greaves",--
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_faerie_fire",
	"item_magic_stick",
	"item_magic_wand",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_solar_crest",--
	"item_force_staff",--
	"item_aghanims_shard",
	"item_boots_of_bearing",--
	"item_cyclone",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_wind_waker",--
	"item_aeon_disk",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_circlet",
	"item_mantle",
	"item_magic_stick",
	"item_magic_wand",
	"item_null_talisman",
	"item_arcane_boots",
	"item_rod_of_atos",
	"item_gungir",--
	"item_force_staff",
	"item_shivas_guard",--
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_hurricane_pike",--
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_octarine_core",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_circlet",
	"item_mantle",
	"item_magic_stick",
	"item_magic_wand",
	"item_null_talisman",
	"item_arcane_boots",
	"item_rod_of_atos",
	"item_gungir",--
	"item_black_king_bar",--
	"item_travel_boots",
	"item_orchid",
	"item_bloodthorn",--
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",--
	"item_octarine_core",--
	"item_aghanims_shard",
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_blink",
	"item_magic_wand",

	"item_force_staff",
	"item_magic_wand",

	"item_gungir",
	"item_magic_wand",

	"item_shivas_guard",
	"item_null_talisman",

	"item_black_king_bar",
	"item_null_talisman",

	"item_travel_boots",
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

local TameTheBeasts         = bot:GetAbilityByName('ringmaster_tame_the_beasts')
local TameTheBeastsCrack    = bot:GetAbilityByName('ringmaster_tame_the_beasts_crack')
local EscapeAct             = bot:GetAbilityByName('ringmaster_the_box')
local ImpalementArts        = bot:GetAbilityByName('ringmaster_impalement')
local Spotlight             = bot:GetAbilityByName('ringmaster_spotlight')
local WheelOfWonder         = bot:GetAbilityByName('ringmaster_wheel')

-- Souvernirs
local EmptySouvenir         = bot:GetAbilityByName('ringmaster_empty_souvenir')
local FunhouseMirror        = bot:GetAbilityByName('ringmaster_funhouse_mirror')
local StrongmanTonic        = bot:GetAbilityByName('ringmaster_strongman_tonic')
local WhoopeeCushion        = bot:GetAbilityByName('ringmaster_whoopee_cushion')
local CrystalBall           = bot:GetAbilityByName("ringmaster_crystal_ball")
local WeightedPie           = bot:GetAbilityByName("ringmaster_weighted_pie")
local Unicycle              = bot:GetAbilityByName("ringmaster_summon_unicycle")

local TameTheBeastsDesire, TameTheBeastsLocation
local TameTheBeastsCrackDesire
local EscapeActDesire, EscapeActTarget
local ImpalementArtsDesire, ImpalementArtsLocation
local SpotlightDesire, SpotlightLocation
local WheelOfWonderDesire, WheelOfWonderLocation

local FunhouseMirrorDesire
local StrongmanTonicDesire, StrongmanTonicTarget
local WhoopeeCushionDesire
local CrystalBallDesire, CrystalBallLocation
local WeightedPieDesire, WeightedPieTarget
local UnicycleDesire

local TameTheBeastsCastTime = 0

local botTarget, botLevel

function X.SkillsComplement()
	TameTheBeasts = bot:GetAbilityByName('ringmaster_tame_the_beasts')
	TameTheBeastsCrack = bot:GetAbilityByName('ringmaster_tame_the_beasts_crack')
	EscapeAct = bot:GetAbilityByName('ringmaster_the_box')
	ImpalementArts = bot:GetAbilityByName('ringmaster_impalement')
	Spotlight = bot:GetAbilityByName('ringmaster_spotlight')
	WheelOfWonder = bot:GetAbilityByName('ringmaster_wheel')
	EmptySouvenir = bot:GetAbilityByName('ringmaster_empty_souvenir')
	FunhouseMirror = bot:GetAbilityByName('ringmaster_funhouse_mirror')
	StrongmanTonic = bot:GetAbilityByName('ringmaster_strongman_tonic')
	WhoopeeCushion = bot:GetAbilityByName('ringmaster_whoopee_cushion')
	CrystalBall = bot:GetAbilityByName("ringmaster_crystal_ball")
	WeightedPie = bot:GetAbilityByName("ringmaster_weighted_pie")
	Unicycle = bot:GetAbilityByName("ringmaster_summon_unicycle")

    botTarget = J.GetProperTarget(bot)
    botLevel = bot:GetLevel()

    if bot:IsAlive()
    and not bot:IsStunned()
    and not bot:IsHexed()
    and not bot:IsSilenced()
    and not bot:IsNightmared()
    and not J.IsCommandRestricted(bot)
    then
        TameTheBeastsCrackDesire = X.ConsiderTameTheBeastsCrack()
        if TameTheBeastsCrackDesire > 0
        then
            bot:Action_UseAbility(TameTheBeastsCrack)
            bot.whip_to_cancel = false
            bot.whip_to_kill = false
            bot.whip_to_kill_target = nil
            bot.whip_to_engage = false
            bot.whip_to_retreat = false
            bot.whip_to_push = false
            bot.whip_to_defend = false
            bot.whip_to_farm = false
            bot.whip_to_miniboss = false
            bot.whip_to_aoe_kill = false
            bot.whip_target_loc = nil
            return
        end
    end

	if J.CanNotUseAbility(bot) or bot:IsCastingAbility() or bot:IsChanneling() then return end

    WhoopeeCushionDesire = X.ConsiderWhoopeeCushion()
    if WhoopeeCushionDesire > 0
    then
        bot:Action_UseAbility(WhoopeeCushion)
        return
    end

    WheelOfWonderDesire, WheelOfWonderLocation = X.ConsiderWheelOfWonder()
    if WheelOfWonderDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnLocation(WheelOfWonder, WheelOfWonderLocation)
        return
    end

    TameTheBeastsDesire, TameTheBeastsLocation = X.ConsiderTameTheBeasts()
    if TameTheBeastsDesire > 0
    then
        J.SetQueuePtToINT(bot, true)
        bot:ActionQueue_UseAbilityOnLocation(TameTheBeasts, TameTheBeastsLocation)
        TameTheBeastsCastTime = DotaTime()
        return
    end

    EscapeActDesire, EscapeActTarget = X.ConsiderEscapeAct()
    if EscapeActDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnEntity(EscapeAct, EscapeActTarget)
        return
    end

    ImpalementArtsDesire, ImpalementArtsLocation = X.ConsiderImpalementArts()
    if ImpalementArtsDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnLocation(ImpalementArts, ImpalementArtsLocation)
        return
    end

    StrongmanTonicDesire, StrongmanTonicTarget = X.ConsiderStrongmanTonic()
    if StrongmanTonicDesire > 0
    then
        bot:Action_UseAbilityOnEntity(StrongmanTonic, StrongmanTonicTarget)
        return
    end

    SpotlightDesire, SpotlightLocation = X.ConsiderSpotlight()
    if SpotlightDesire > 0
    then
        J.SetQueuePtToINT(bot, false)
        bot:ActionQueue_UseAbilityOnLocation(Spotlight, SpotlightLocation)
        return
    end

    FunhouseMirrorDesire = X.ConsiderFunhouseMirror()
    if FunhouseMirrorDesire > 0
    then
        bot:Action_UseAbility(FunhouseMirror)
        return
    end

    CrystalBallDesire, CrystalBallLocation = X.ConsiderCrystalBall()
    if CrystalBallDesire > 0
    then
        bot:ActionQueue_UseAbilityOnLocation(CrystalBall, CrystalBallLocation)
        return
    end

    WeightedPieDesire, WeightedPieTarget = X.ConsiderWeightedPie()
    if WeightedPieDesire > 0
    then
        bot:Action_UseAbilityOnEntity(WeightedPie, WeightedPieTarget)
        return
    end

    UnicycleDesire = X.ConsiderUnicycle()
    if UnicycleDesire > 0
    then
        bot:Action_UseAbility(Unicycle)
        return
    end

end

function X.ConsiderTameTheBeasts()
    if not J.CanCastAbility(TameTheBeasts)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, TameTheBeasts:GetCastRange())
    local nCastPoint = TameTheBeasts:GetCastPoint()
    local nOuterRadius = TameTheBeasts:GetSpecialValueInt('start_width')
    local nInnerRadius = TameTheBeasts:GetSpecialValueInt('end_width')
    local nMinDamage = TameTheBeasts:GetSpecialValueInt('damage_min')
    local nMaxDamage = TameTheBeasts:GetSpecialValueInt('damage_max')
    local nManaCost = TameTheBeasts:GetManaCost()

    local tAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    for _, enemy in pairs(tEnemyHeroes)
    do
        if J.IsValidHero(enemy)
        and J.IsInRange(bot, enemy, nCastRange)
        and J.CanCastOnNonMagicImmune(enemy)
        then
            if enemy:HasModifier('modifier_teleporting')
            then
                bot.whip_to_cancel = true
                return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation()
            end

            if J.CanKillTarget(enemy, nMaxDamage, DAMAGE_TYPE_MAGICAL)
            and not enemy:HasModifier('modifier_abaddon_borrowed_time')
            and not enemy:HasModifier('modifier_dazzle_shallow_grave')
            and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemy:HasModifier('modifier_oracle_false_promise_timer')
            then
                bot.whip_to_kill = true
                bot.whip_to_kill_target = enemy
                return BOT_ACTION_DESIRE_HIGH, enemy:GetLocation()
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and (not J.IsChasingTarget(bot, botTarget) or J.IsInRange(bot, botTarget, nInnerRadius))
        and J.CanCastOnNonMagicImmune(botTarget)
        and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and not (#tAllyHeroes >= #tEnemyHeroes + 3)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, botTarget:GetLocation(), nOuterRadius, nOuterRadius, 0, 0)
            local targetLoc = botTarget:GetLocation()
            if nLocationAoE.count > 1
            then
                targetLoc = nLocationAoE.targetloc
            end

            bot.whip_to_engage = true
            return BOT_ACTION_DESIRE_HIGH, targetLoc
        end
    end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        for _, enemy in pairs(tEnemyHeroes)
        do
            if J.IsValidHero(enemy)
            and J.IsInRange(bot, enemy, nOuterRadius)
            and J.CanCastOnNonMagicImmune(enemy)
            and not J.IsDisabled(enemy)
            and bot:WasRecentlyDamagedByHero(enemy, 3.0)
            and (J.GetHP(bot) < 0.65 or J.IsChasingTarget(enemy, bot))
            then
                local nLocationAoE = bot:FindAoELocation(true, true, enemy:GetLocation(), nOuterRadius, nOuterRadius, 0, 0)
                local targetLoc = (bot:GetLocation() + enemy:GetLocation()) / 2
                if nLocationAoE.count > 1
                then
                    targetLoc = nLocationAoE.targetloc
                end

                bot.whip_to_retreat = true
                return BOT_ACTION_DESIRE_HIGH, targetLoc
            end
        end
    end

    local tEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange + 150, true)

    if J.IsPushing(bot)
    and J.GetManaAfter(nManaCost) > 0.45
    then
        if #tEnemyLaneCreeps >= 4
        and J.CanBeAttacked(tEnemyLaneCreeps[1])
        and not J.IsRunning(tEnemyLaneCreeps[1])
        and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1600))
        then
            local nLocationAoE = bot:FindAoELocation(true, false, tEnemyLaneCreeps[1]:GetLocation(), nInnerRadius, nInnerRadius, 0, 0)
            local targetLoc = J.GetCenterOfUnits(tEnemyLaneCreeps)
            if nLocationAoE.count >= 4
            then
                targetLoc = nLocationAoE.targetloc
            end

            bot.whip_to_push = true
            bot.whip_target_loc = targetLoc
            return BOT_ACTION_DESIRE_HIGH, targetLoc
        end
    end

    if J.IsDefending(bot)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nInnerRadius, 0, 0)
        if nLocationAoE.count >= 2
        then
            bot.whip_to_defend = true
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end

        if #tEnemyLaneCreeps >= 4
        and J.CanBeAttacked(tEnemyLaneCreeps[1])
        and not J.IsRunning(tEnemyLaneCreeps[1])
        and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1600))
        then
            nLocationAoE = bot:FindAoELocation(true, false, tEnemyLaneCreeps[1]:GetLocation(), nInnerRadius, nInnerRadius, 0, 0)
            local targetLoc = J.GetCenterOfUnits(tEnemyLaneCreeps)
            if nLocationAoE.count >= 4
            then
                targetLoc = nLocationAoE.targetloc
            end

            bot.whip_to_defend = true
            bot.whip_target_loc = targetLoc
            return BOT_ACTION_DESIRE_HIGH, targetLoc
        end
    end

    if J.IsFarming(bot)
    and J.GetManaAfter(nManaCost) > 0.30
    then
        local tNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange + 150)
        if tNeutralCreeps ~= nil and #tNeutralCreeps >= 1 then
            local validCount = 0
            local hasBig = false
            for _, creep in pairs(tNeutralCreeps) do
                if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep) then
                    validCount = validCount + 1
                    if creep:IsAncientCreep() or creep:GetHealth() >= 500 then
                        hasBig = true
                    end
                end
            end
            if validCount >= 2 or (validCount >= 1 and hasBig) then
                local targetLoc = J.GetCenterOfUnits(tNeutralCreeps)
                bot.whip_to_farm = true
                bot.whip_target_loc = targetLoc
                return BOT_ACTION_DESIRE_HIGH, targetLoc
            end
        end

        local tCreeps = bot:GetNearbyCreeps(nCastRange + 150, true)
        if #tCreeps >= 1
        and J.CanBeAttacked(tCreeps[1])
        and not J.IsRunning(tCreeps[1])
        and (#tCreeps >= 2 or tCreeps[1]:IsAncientCreep())
        then
            local nLocationAoE = bot:FindAoELocation(true, false, tCreeps[1]:GetLocation(), nInnerRadius, nInnerRadius, 0, 0)
            local targetLoc = J.GetCenterOfUnits(tCreeps)
            if nLocationAoE.count >= 4
            then
                targetLoc = nLocationAoE.targetloc
            end

            bot.whip_to_farm = true
            bot.whip_target_loc = targetLoc
            return BOT_ACTION_DESIRE_HIGH, targetLoc
        end
    end

    if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
            bot.whip_to_miniboss = true
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.IsAttacking(bot)
		then
            bot.whip_to_miniboss = true
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

    -- Laning / AoE kill secure (Pos 4/5 supports yield lane creeps when allied core is within 1200)
    if J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200)
    then
        local tCreeps = bot:GetNearbyCreeps(nCastRange, true)
        local tCreepsCanKill = {}
        for _, creep in pairs(tCreeps)
        do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not J.IsRunning(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            and J.CanKillTarget(creep, nMaxDamage, DAMAGE_TYPE_MAGICAL)
            then
                table.insert(tCreepsCanKill, creep)
            end
        end

        if J.IsValid(tCreepsCanKill[1])
        then
            local nLocationAoE = bot:FindAoELocation(true, false, tCreepsCanKill[1]:GetLocation(), nInnerRadius, nInnerRadius, 0, 0)
            if J.IsLaning(bot)
            then
                if #tCreepsCanKill >= 2
                or (#tCreepsCanKill == 1
                    and J.GetManaAfter(nManaCost) > 0.18
                    and (string.find(tCreepsCanKill[1]:GetUnitName(), 'ranged') or string.find(tCreepsCanKill[1]:GetUnitName(), 'siege') or string.find(tCreepsCanKill[1]:GetUnitName(), 'flagbearer'))
                    and (J.IsCore(bot) or (J.IsValidHero(tEnemyHeroes[1]) and J.IsInRange(tCreepsCanKill[1], tEnemyHeroes[1], nOuterRadius))))
                then
                    bot.whip_to_aoe_kill = true
                    bot.whip_target_loc = tCreepsCanKill[1]:GetLocation()
                    return BOT_ACTION_DESIRE_HIGH, tCreepsCanKill[1]:GetLocation()
                end
            end

            if nLocationAoE.count >= 4 and #tCreepsCanKill >= 3
            then
                bot.whip_to_aoe_kill = true
                bot.whip_target_loc = nLocationAoE.targetloc
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderTameTheBeastsCrack()
    if not J.CanCastAbility(TameTheBeastsCrack)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nChannelTime = (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetChannelTime() or 0)
    local nCastRange = J.GetProperCastRange(false, bot, (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetCastRange() or 0))
    local nCastPoint = (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetCastPoint() or 0)
    local nOuterRadius = (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetSpecialValueInt('start_width') or 0)
    local nInnerRadius = (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetSpecialValueInt('end_width') or 0)
    local nMinDamage = (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetSpecialValueInt('damage_min') or 0)
    local nMaxDamage = (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetSpecialValueInt('damage_max') or 0)
    local nManaCost = (TameTheBeasts ~= nil and not TameTheBeasts:IsNull() and TameTheBeasts:GetManaCost() or 0)

    local tAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    local nElapsed = (TameTheBeastsCastTime or 0) > 0 and (DotaTime() - TameTheBeastsCastTime) or 0
    local nSafeChannelTime = (nChannelTime ~= nil and nChannelTime > 0) and nChannelTime or 1.0
    local nDamageWindow = math.min(nElapsed, nSafeChannelTime)
    local nDamage = RemapValClamped(nDamageWindow, 0, nSafeChannelTime, nMinDamage, nMaxDamage)

    if bot.whip_to_aoe_kill
    then
        if J.GetHP(bot) < 0.15 then
            return BOT_ACTION_DESIRE_HIGH
        end
        local nCheckRadius = (nOuterRadius ~= nil and nOuterRadius > 0) and nOuterRadius or 350
        local tCreeps = bot:GetNearbyCreeps(nCastRange + nCheckRadius, true)
        local nKillableNow = 0
        local nKillableAtMax = 0
        for _, creep in pairs(tCreeps or {}) do
            if J.IsValid(creep)
            and J.CanBeAttacked(creep)
            and not creep:HasModifier('modifier_fountain_glyph')
            and (bot.whip_target_loc == nil or GetUnitToLocationDistance(creep, bot.whip_target_loc) <= nCheckRadius)
            then
                if J.CanKillTarget(creep, nMaxDamage, DAMAGE_TYPE_MAGICAL) then
                    nKillableAtMax = nKillableAtMax + 1
                    if J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL) then
                        nKillableNow = nKillableNow + 1
                    end
                end
            end
        end
        -- Release early as soon as charged damage kills all lethal target creeps!
        if nKillableAtMax > 0 and nKillableNow >= nKillableAtMax then
            return BOT_ACTION_DESIRE_HIGH
        end
        return BOT_ACTION_DESIRE_NONE
    end

    if bot.whip_to_cancel
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if bot.whip_to_kill
    then
        if J.IsValidHero(bot.whip_to_kill_target)
        and J.CanCastOnNonMagicImmune(bot.whip_to_kill_target)
        then
            if J.CanKillTarget(bot.whip_to_kill_target, nDamage, DAMAGE_TYPE_MAGICAL)
            and not bot.whip_to_kill_target:HasModifier('modifier_abaddon_borrowed_time')
            and not bot.whip_to_kill_target:HasModifier('modifier_dazzle_shallow_grave')
            and not bot.whip_to_kill_target:HasModifier('modifier_necrolyte_reapers_scythe')
            and not bot.whip_to_kill_target:HasModifier('modifier_oracle_false_promise_timer')
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if bot.whip_to_engage
    then
        if J.IsValidHero(tEnemyHeroes[1]) and botLevel < 15
        or J.GetHP(bot) < 0.15
        then
            if J.IsValidHero(tEnemyHeroes[1]) and J.IsInRange(bot, tEnemyHeroes[1], 350)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if bot.whip_to_retreat
    then
        if not J.IsRealInvisible(bot)
        or J.IsValidHero(tEnemyHeroes[1]) and botLevel < 15
        or J.GetHP(bot) < 0.15
        then
            if J.IsValidHero(tEnemyHeroes[1]) and J.IsInRange(bot, tEnemyHeroes[1], nInnerRadius)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if bot.whip_to_push
    or bot.whip_to_defend
    or bot.whip_to_farm
    or bot.whip_to_miniboss
    then
        if J.GetHP(bot) < 0.15
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        -- Early release for farm/push/defend once charged damage already kills every creep in the AoE
        -- (keeps full channel on high-HP neutrals/ancients/Roshan/Tormentor!)
        if bot.whip_to_farm or bot.whip_to_push or bot.whip_to_defend then
            local nCheckRadius = (nOuterRadius ~= nil and nOuterRadius > 0) and nOuterRadius or 350
            local tAllCreeps = bot:GetNearbyCreeps(nCastRange + nCheckRadius, true)
            local tNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange + nCheckRadius)
            local nTotalInAoE = 0
            local nKillableNow = 0
            local function CheckCreepList(list)
                for _, creep in pairs(list or {}) do
                    if J.IsValid(creep)
                    and J.CanBeAttacked(creep)
                    and not J.IsRoshan(creep)
                    and not creep:HasModifier('modifier_fountain_glyph')
                    and (bot.whip_target_loc == nil or GetUnitToLocationDistance(creep, bot.whip_target_loc) <= nCheckRadius)
                    then
                        nTotalInAoE = nTotalInAoE + 1
                        if J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL) then
                            nKillableNow = nKillableNow + 1
                        end
                    end
                end
            end
            if bot.whip_to_farm and tNeutralCreeps ~= nil and #tNeutralCreeps > 0 then
                CheckCreepList(tNeutralCreeps)
                if nTotalInAoE == 0 then
                    CheckCreepList(tAllCreeps)
                end
            else
                CheckCreepList(tAllCreeps)
            end
            if nTotalInAoE > 0 and nKillableNow >= nTotalInAoE then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderEscapeAct()
    if not J.CanCastAbility(EscapeAct)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, EscapeAct:GetCastRange())
    local nRadius = EscapeAct:GetSpecialValueFloat('leash_radius')
    local nDuration = EscapeAct:GetSpecialValueFloat('invis_duration')

    local tAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    for _, ally in pairs(tAllyHeroes)
    do
        if J.IsValidHero(ally)
        and not J.IsRealInvisible(ally)
        and J.IsInRange(bot, ally, nCastRange + 300)
        and J.IsCore(ally)
        and not ally:IsIllusion()
        and not ally:HasModifier('modifier_necrolyte_reapers_scythe')
        and J.CanBeAttacked(ally)
        then
            if ally:HasModifier('modifier_legion_commander_duel')
            or ally:HasModifier('modifier_enigma_black_hole_pull')
            or ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
            then
                return BOT_ACTION_DESIRE_HIGH, ally
            end

            local nAllyInRangeAlly = ally:GetNearbyHeroes(900, false, BOT_MODE_NONE)
            local nAllyInRangeEnemy = ally:GetNearbyHeroes(900, true, BOT_MODE_NONE)

            if J.IsValidHero(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and (nAllyInRangeEnemy[1]:GetAttackTarget() == ally or J.IsChasingTarget(nAllyInRangeEnemy[1], ally))
            and #nAllyInRangeEnemy >= #nAllyInRangeAlly
            and not ally:HasModifier('modifier_teleporting')
            and not J.IsInEtherealForm(ally)
            and J.GetHP(ally) < 0.5
            then
                return BOT_ACTION_DESIRE_HIGH, ally
            end
        end
    end

    if J.IsRoshan(botTarget) or J.IsTormentor(botTarget)
    then
        for _, ally in pairs(tAllyHeroes)
        do
            if J.IsValidHero(ally)
            and not ally:IsIllusion()
            then
                if (J.IsDoingRoshan(ally) or J.IsDoingTormentor(ally))
                and J.IsInRange(ally, botTarget, 900)
                then
                    if J.GetHP(ally) < 0.15
                    and not ally:HasModifier('modifier_teleporting')
                    then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end
                end

                if J.GetHP(ally) < 0.3
                and not J.IsInEtherealForm(ally)
                and J.CanBeAttacked(ally)
                and not ally:IsIllusion()
                and not ally:HasModifier('modifier_teleporting')
                and not ally:HasModifier('modifier_abaddon_borrowed_time')
                and not ally:HasModifier('modifier_dazzle_shallow_grave')
                and not ally:HasModifier('modifier_templar_assassin_refraction_absorb')
                and not ally:HasModifier('modifier_obsidian_destroyer_astral_imprisonment_prison')
                then
                    return BOT_ACTION_DESIRE_HIGH, ally
                end
            end
        end
    end

    if J.GetHP(bot) < 0.25 and X.IsBeingAttacked(bot)
    and not J.IsRealInvisible(bot)
    then
        return BOT_ACTION_DESIRE_HIGH, bot
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderImpalementArts()
    if not J.CanCastAbility(ImpalementArts)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, ImpalementArts:GetCastRange())
    local nRadius = ImpalementArts:GetSpecialValueInt('dagger_width')
    local nCastPoint = ImpalementArts:GetCastPoint()
    local nImpactDamage = ImpalementArts:GetSpecialValueInt('damage_impact')
    local nBleedPct = ImpalementArts:GetSpecialValueFloat('bleed_health_pct') / 100
    local nDuration = ImpalementArts:GetSpecialValueInt('bleed_duration')
    local nSpeed = ImpalementArts:GetSpecialValueInt('dagger_speed')
    local nAbilityLevel = ImpalementArts:GetLevel()

    local tAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    for _, enemy in pairs(tEnemyHeroes)
    do
        if J.IsValidHero(enemy)
        and J.IsInRange(bot, enemy, nCastRange)
        and J.CanCastOnNonMagicImmune(enemy)
        and not enemy:HasModifier('modifier_ringmaster_impalement_bleed')
        then
            local eta = (GetUnitToUnitDistance(bot, enemy) / nSpeed) + nCastPoint
            local targetLoc = J.GetCorrectLoc(enemy, eta)

            if not X.IsUnitBetweenMeAndLocation(bot, enemy, targetLoc, nRadius)
            and not enemy:HasModifier('modifier_abaddon_borrowed_time')
            and not enemy:HasModifier('modifier_dazzle_shallow_grave')
            and not enemy:HasModifier('modifier_oracle_false_promise_timer')
            then
                if J.CanKillTarget(enemy, nImpactDamage, DAMAGE_TYPE_MAGICAL)
                or J.CanKillTarget(enemy, nImpactDamage + enemy:GetMaxHealth() * nBleedPct * nDuration, DAMAGE_TYPE_MAGICAL)
                then
                    return BOT_ACTION_DESIRE_HIGH, targetLoc
                end
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not botTarget:IsInvulnerable()
        and not botTarget:HasModifier('modifier_ringmaster_impalement_bleed')
        then
            local eta = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
            local targetLoc = J.GetCorrectLoc(botTarget, eta)
            local nLocationAoE = bot:FindAoELocation(true, true, targetLoc, nRadius, nRadius, 0, 0)
            if nLocationAoE.count > 1
            then
                targetLoc = nLocationAoE.targetloc
            end

            if not X.IsUnitBetweenMeAndLocation(bot, botTarget, targetLoc, nRadius)
            then
                return BOT_ACTION_DESIRE_HIGH, targetLoc
            end
        end
    end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        for _, enemy in pairs(tEnemyHeroes)
        do
            if J.IsValidHero(enemy)
            and J.IsInRange(bot, enemy, 800)
            and J.CanCastOnNonMagicImmune(enemy)
            and bot:WasRecentlyDamagedByHero(enemy, 3.0)
            and (J.GetHP(bot) < 0.5 or J.IsChasingTarget(enemy, bot))
            and not enemy:HasModifier('modifier_ringmaster_impalement_bleed')
            then
                local nLocationAoE = bot:FindAoELocation(true, true, enemy:GetLocation(), nRadius, nRadius, 0, 0)
                local targetLoc = enemy:GetLocation()
                if nLocationAoE.count > 1
                then
                    targetLoc = nLocationAoE.targetloc
                end

                if not X.IsUnitBetweenMeAndLocation(bot, enemy, targetLoc, nRadius)
                then
                    return BOT_ACTION_DESIRE_HIGH, targetLoc
                end
            end
        end
    end

    if J.IsDoingRoshan(bot)
    then
        if J.IsRoshan(botTarget)
        and J.CanBeAttacked(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and botTarget:GetHealth() > (nImpactDamage + botTarget:GetMaxHealth() * nBleedPct * nDuration)
        and not botTarget:HasModifier('modifier_ringmaster_impalement_bleed')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if nAbilityLevel >= 3 and DotaTime() > 12 * 60
    and not J.IsRealInvisible(bot)
    then
        for _, enemy in pairs(tEnemyHeroes)
        do
            if J.IsValidHero(enemy)
            and not J.IsInRange(bot, enemy, 900)
            and J.IsInRange(bot, enemy, nCastRange)
            and J.CanCastOnNonMagicImmune(enemy)
            and not enemy:HasModifier('modifier_ringmaster_impalement_bleed')
            then
                local eta = (GetUnitToUnitDistance(bot, enemy) / nSpeed) + nCastPoint
                if not X.IsUnitBetweenMeAndLocation(bot, enemy, J.GetCorrectLoc(enemy, eta), nRadius)
                then
                    return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(enemy, eta)
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderSpotlight()
    if not J.CanCastAbility(Spotlight)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, Spotlight:GetCastRange())
    local nCastPoint = Spotlight:GetCastPoint()
    local nRadius = Spotlight:GetSpecialValueInt('radius')
    local nDuration = Spotlight:GetSpecialValueInt('duration')

    local tAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    if J.IsInTeamFight(bot, 1200)
    then
        local nLocationAoE = bot:FindAoELocation(false, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nInRangeAlly = J.GetAlliesNearLoc(nLocationAoE.targetloc, nRadius)
        if #nInRangeAlly >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    for _, ally in pairs(tAllyHeroes)
    do
        if J.IsValidHero(ally)
        and not J.IsRealInvisible(ally)
        and J.IsInRange(bot, ally, nCastRange + 300)
        and not ally:IsIllusion()
        and J.CanBeAttacked(ally)
        and not ally:HasModifier('modifier_necrolyte_reapers_scythe')
        then
            if ally:HasModifier('modifier_legion_commander_duel')
            or ally:HasModifier('modifier_enigma_black_hole_pull')
            or ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
            then
                return BOT_ACTION_DESIRE_HIGH, ally:GetLocation()
            end

            local nAllyInRangeEnemy = ally:GetNearbyHeroes(1200, true, BOT_MODE_NONE)

            if J.IsValidHero(nAllyInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not J.IsChasingTarget(nAllyInRangeEnemy[1], ally)
            and nAllyInRangeEnemy[1]:GetAttackTarget() == ally
            and not J.IsInEtherealForm(ally)
            then
                return BOT_ACTION_DESIRE_HIGH, ally:GetLocation()
            end
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and J.GetHP(botTarget) > 0.5
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderWheelOfWonder()
    if not J.CanCastAbility(WheelOfWonder)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, WheelOfWonder:GetCastRange())
    local nCastPoint = WheelOfWonder:GetCastPoint()
    local nRadius = WheelOfWonder:GetSpecialValueInt('mesmerize_radius')
    local nSpeed = WheelOfWonder:GetSpecialValueInt('projectile_speed')

    if J.IsInTeamFight(bot, 1600)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
        if #nInRangeEnemy >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

-- Souvenirs

function X.ConsiderFunhouseMirror()
    if not J.CanCastAbility(FunhouseMirror)
    or J.IsRealInvisible(bot)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsStunProjectileIncoming(bot, 350)
    or J.IsUnitTargetProjectileIncoming(bot, 350)
    then
        return BOT_ACTION_DESIRE_HIGH
    end

	if not bot:HasModifier('modifier_sniper_assassinate')
	and not bot:IsMagicImmune()
    and J.IsWillBeCastUnitTargetSpell(bot, 300)
	then
        return BOT_ACTION_DESIRE_HIGH
	end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, bot:GetAttackRange() + 300)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if (J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot))
    then
        if (J.IsRoshan(botTarget) or J.IsTormentor(botTarget))
        and J.IsInRange(bot, botTarget, 900)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderStrongmanTonic()
    if not J.CanCastAbility(StrongmanTonic)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, StrongmanTonic:GetCastRange())

    local tAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    for _, ally in pairs(tAllyHeroes)
    do
        if J.IsValidHero(ally)
        and J.IsInRange(bot, ally, nCastRange + 300)
        and not ally:IsIllusion()
        and not ally:HasModifier('modifier_necrolyte_reapers_scythe')
        and J.CanBeAttacked(ally)
        then
            if ally:HasModifier('modifier_legion_commander_duel')
            or ally:HasModifier('modifier_enigma_black_hole_pull')
            or ally:HasModifier('modifier_faceless_void_chronosphere_freeze')
            then
                return BOT_ACTION_DESIRE_HIGH, ally
            end

            local nAllyInRangeAlly = ally:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
            local nAllyInRangeEnemy = ally:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

            if J.IsValidHero(nAllyInRangeEnemy[1])
            and J.IsRetreating(ally)
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and J.IsChasingTarget(nAllyInRangeEnemy[1], ally)
            then
                return BOT_ACTION_DESIRE_HIGH, ally
            end
        end
    end

    if J.IsRoshan(botTarget) or J.IsTormentor(botTarget)
    then
        for _, ally in pairs(tAllyHeroes)
        do
            if J.IsValidHero(ally)
            and J.IsInRange(bot, ally, nCastRange)
            and not ally:IsIllusion()
            then
                if (J.IsDoingRoshan(ally) or J.IsDoingTormentor(ally))
                and J.IsInRange(ally, botTarget, 900)
                then
                    if J.GetHP(ally) < 0.15
                    then
                        return BOT_ACTION_DESIRE_HIGH, ally
                    end
                end

                if J.GetHP(ally) < 0.3
                and not J.IsInEtherealForm(ally)
                and J.CanBeAttacked(ally)
                and not ally:IsIllusion()
                and not ally:HasModifier('modifier_abaddon_borrowed_time')
                and not ally:HasModifier('modifier_dazzle_shallow_grave')
                and not ally:HasModifier('modifier_templar_assassin_refraction_absorb')
                and not ally:HasModifier('modifier_obsidian_destroyer_astral_imprisonment_prison')
                then
                    return BOT_ACTION_DESIRE_HIGH, ally
                end
            end
        end
    end

    if J.GetHP(bot) < 0.5 and X.IsBeingAttacked(bot)
    and not J.IsRealInvisible(bot)
    then
        return BOT_ACTION_DESIRE_HIGH, bot
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderWhoopeeCushion()
    if not J.CanCastAbility(WhoopeeCushion)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nLeapDistance = WhoopeeCushion:GetSpecialValueInt('leap_distance')
    local nFartRadius = WhoopeeCushion:GetSpecialValueInt('fart_cloud_radius')

    local tAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, nLeapDistance + nFartRadius)
        and not J.IsInRange(bot, botTarget, nLeapDistance)
        and J.CanBeAttacked(botTarget)
        and J.IsChasingTarget(bot, botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and #tAllyHeroes >= #tEnemyHeroes
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        if J.IsValidHero(tEnemyHeroes[1])
        and not J.IsSuspiciousIllusion(tEnemyHeroes[1])
        then
            if #tEnemyHeroes > #tAllyHeroes + 1
            and bot:IsFacingLocation(J.GetTeamFountain(), 30)
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            if J.IsInRange(bot, tEnemyHeroes[1], nFartRadius)
            and J.IsChasingTarget(tEnemyHeroes[1], bot)
            and bot:IsFacingLocation(J.GetTeamFountain(), 45)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderCrystalBall()
    if not J.CanCastAbility(CrystalBall)
    then
        return BOT_ACTION_DESIRE_NONE
    end
	for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
	do
		if IsHeroAlive( id ) then
			local info = GetHeroLastSeenInfo( id )
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil
					and J.GetLocationToLocationDistance( bot:GetLocation(), dInfo.location ) <= 100000
					and dInfo.time_since_seen > 3
				then
					return BOT_ACTION_DESIRE_HIGH, dInfo.location
				end
			end
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderWeightedPie()
    if not J.CanCastAbility(WeightedPie)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nCastRange = J.GetProperCastRange(false, bot, WeightedPie:GetCastRange())
    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange / 3)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not botTarget:IsInvulnerable()
        and not botTarget:HasModifier('modifier_ringmaster_weightedpie_blind')
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget
        end
    end

    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        for _, enemy in pairs(tEnemyHeroes)
        do
            if J.IsValidHero(enemy)
            and J.IsInRange(bot, enemy, nCastRange)
            and J.CanCastOnNonMagicImmune(enemy)
            and (J.GetHP(bot) < 0.5 or J.IsChasingTarget(enemy, bot))
            and not enemy:HasModifier('modifier_ringmaster_weightedpie_blind')
            then
                return BOT_ACTION_DESIRE_HIGH, enemy
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderUnicycle()
    if not J.CanCastAbility(Unicycle)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidHero(botTarget)
        and J.IsInRange(bot, botTarget, 2200)
        and not J.IsInRange(bot, botTarget, 700)
        and (J.GetHP(bot) > 0.7 or J.IsChasingTarget(bot, botTarget))
        and J.CanCastOnNonMagicImmune(botTarget)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
    if J.IsRetreating(bot)
    and not J.IsRealInvisible(bot)
    then
        for _, enemy in pairs(tEnemyHeroes)
        do
            if J.IsValidHero(enemy)
            and J.IsInRange(bot, enemy, 600)
            and J.CanCastOnNonMagicImmune(enemy)
            and (J.GetHP(bot) < 0.5 or J.IsChasingTarget(enemy, bot))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end
    return BOT_ACTION_DESIRE_NONE
end

function X.IsBeingAttacked(unit)
    if not J.IsValid(unit) then return false end

    for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMIES))
    do
        if J.IsValid(enemy)
        and enemy:GetAttackTarget() == unit
        then
            local enemyName = enemy:GetUnitName()
            if J.IsValidHero(enemy)
            or J.IsValidBuilding(enemy)
            or (enemyName ~= nil and string.find(enemyName, 'warlock_golem'))
            then
                return true
            end
        end
    end

    return false
end

function X.IsUnitBetweenMeAndLocation(hSource, hTarget, vTargetLoc, nRadius)
	local vStart = hSource:GetLocation()
	local vEnd = vTargetLoc

	for _, unit in pairs(GetUnitList(UNIT_LIST_ENEMIES))
	do
		if unit ~= nil
		and unit:CanBeSeen()
		and GetUnitToUnitDistance(GetBot(), unit) <= 1600
		and not unit:IsBuilding()
		and not string.find(unit:GetUnitName(), 'ward')
		and hSource ~= unit
		and hTarget ~= unit
		then
			local tResult = PointToLineDistance(vStart, vEnd, unit:GetLocation())
			if tResult ~= nil and tResult.within and tResult.distance <= nRadius then return true end
		end
	end

	return false
end

return X
