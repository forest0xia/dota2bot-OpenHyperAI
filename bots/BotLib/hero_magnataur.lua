local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {10, 0},
						['t15'] = {10, 0},
						['t10'] = {0, 10},
}

local tAllAbilityBuildList = {
    ["pos_1"]= {1,3,2,2,2,6,2,3,3,3,6,1,1,1,6},
    ["pos_2"]= {1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},
    ["pos_3"]= {1,3,1,2,1,6,1,2,2,2,6,3,3,3,6},
    ["pos_4"]= {1,3,1,2,1,6,1,2,3,3,6,3,2,2,6},
    ["pos_5"]= {1,3,1,2,1,6,1,2,3,3,6,3,2,2,6},
}

local nAbilityBuildList = tAllAbilityBuildList[sRole] or {1,3,2,2,2,6,2,3,3,3,6,1,1,1,6}

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_double_branches",
    "item_double_circlet",

    "item_bracer",
    "item_wraith_band",
    "item_magic_wand",
    "item_power_treads",
    "item_blink",
    "item_echo_sabre",
    "item_black_king_bar",--
    "item_harpoon",--
    "item_refresher",--
    "item_aghanims_shard",
    "item_sheepstick",--
    "item_travel_boots",
    "item_arcane_blink",--
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_2'] = {
    "item_quelling_blade",
    "item_double_branches",
    "item_tango",
    "item_circlet",
    "item_bottle",
    "item_wraith_band",
    "item_magic_wand",
    "item_power_treads",
    "item_blink",
    "item_echo_sabre",
    "item_black_king_bar",--
    "item_harpoon",--
    "item_greater_crit",--
    "item_refresher",--
    "item_aghanims_shard",
    "item_travel_boots",
    "item_moon_shard",
    "item_arcane_blink",--
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_magic_wand",
    "item_arcane_boots",
    "item_blink",
    "item_force_staff",--
    "item_glimmer_cape",--
    "item_guardian_greaves",--
    "item_aghanims_shard",
    "item_black_king_bar",--
    "item_refresher",--
    "item_arcane_blink",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_magic_wand",
    "item_arcane_boots",
    "item_glimmer_cape",--
    "item_blink",
    "item_force_staff",--
    "item_pipe",--
    "item_guardian_greaves",--
    "item_aghanims_shard",
    "item_refresher",--
    "item_arcane_blink",--
    "item_ultimate_scepter_2",
    "item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_echo_sabre", "item_quelling_blade",
    "item_black_king_bar", "item_bracer",
    "item_black_king_bar", "item_wraith_band",
    "item_black_king_bar", "item_bottle",
    "item_harpoon", "item_magic_wand",
    "item_glimmer_cape", "item_magic_wand",
    "item_guardian_greaves", "item_magic_wand",
    "item_pipe", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local Shockwave         = bot:GetAbilityByName('magnataur_shockwave')
local Empower           = bot:GetAbilityByName('magnataur_empower')
local Skewer            = bot:GetAbilityByName('magnataur_skewer')
local HornToss          = bot:GetAbilityByName('magnataur_horn_toss')
local ReversePolarity   = bot:GetAbilityByName('magnataur_reverse_polarity')

local ShockwaveDesire, ShockwaveLocation
local EmpowerDesire, EmpowerTarget
local SkewerDesire, SkewerLocation
local HornTossDesire
local ReversePolarityDesire

local Blink
local BlinkLocation
local BlackKingBar

local BlinkRPDesire

local BlinkSkewerDesire
local BlinkRPSkewerDesire
local BlinkHornTossSkewerDesire

if bot.shouldBlink == nil then bot.shouldBlink = false end

local function GetPostBlinkSkewerLocation(blinkLoc)
    local nDist = (Skewer ~= nil and not Skewer:IsNull() and Skewer:GetSpecialValueInt('range') or 0)
    local targetLoc = J.GetEscapeLoc()
    local nearestDist = math.huge
    local nAllies = J.GetAlliesNearLoc(blinkLoc, 1200)

    for _, allyHero in pairs(nAllies)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and not allyHero:IsIllusion()
        then
            local d = GetUnitToLocationDistance(allyHero, blinkLoc)
            if d > 50 and d < nearestDist
            then
                nearestDist = d
                targetLoc = allyHero:GetLocation()
            end
        end
    end

    return J.VectorTowards(blinkLoc, targetLoc, nDist)
end

local function HasBlink()
    if bot:IsRooted() then return false end

    local blink = nil

    for i = 0, 5
    do
		local item = bot:GetItemInSlot(i)

		if item ~= nil
        and (item:GetName() == "item_blink" or item:GetName() == "item_overwhelming_blink" or item:GetName() == "item_arcane_blink" or item:GetName() == "item_swift_blink")
        then
			blink = item
			break
		end
	end

    if blink ~= nil
    and blink:IsFullyCastable()
	then
        Blink = blink
        return true
	end

    return false
end

local function CanBKB(nComboMana)
    local bkb = nil

    for i = 0, 5
    do
		local item = bot:GetItemInSlot(i)

		if item ~= nil
        and item:GetName() == "item_black_king_bar"
        then
			bkb = item
			break
		end
	end

    if bkb ~= nil
    and bkb:IsFullyCastable()
    and bot:GetMana() >= (nComboMana or 0) + bkb:GetManaCost()
	then
        BlackKingBar = bkb
        return true
	end

    return false
end

local function CanDoBlinkRP()
    if J.CanCastAbility(ReversePolarity)
    and HasBlink()
    then
        local nManaCost = ReversePolarity:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            bot.shouldBlink = true
            return true
        end
    end

    bot.shouldBlink = false
    return false
end

local function CanDoBlinkSkewer()
    if J.CanCastAbility(Skewer)
    and HasBlink()
    then
        local nManaCost = Skewer:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            bot.shouldBlink = true
            return true
        end
    end

    bot.shouldBlink = false
    return false
end

local function CanDoBlinkRPSkewer()
    if J.CanCastAbility(Skewer)
    and J.CanCastAbility(ReversePolarity)
    and HasBlink()
    then
        local nManaCost = Skewer:GetManaCost() + ReversePolarity:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            bot.shouldBlink = true
            return true
        end
    end

    bot.shouldBlink = false
    return false
end

local function CanDoBlinkHornTossSkewer()
    if J.CanCastAbility(HornToss)
    and J.CanCastAbility(Skewer)
    and HasBlink()
    then
        local nManaCost = Skewer:GetManaCost() + HornToss:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            bot.shouldBlink = true
            return true
        end
    end

    bot.shouldBlink = false
    return false
end

function X.SkillsComplement()
    if J.CanNotUseAbility(bot) then return end

    Shockwave = bot:GetAbilityByName('magnataur_shockwave')
    Empower = bot:GetAbilityByName('magnataur_empower')
    Skewer = bot:GetAbilityByName('magnataur_skewer')
    HornToss = bot:GetAbilityByName('magnataur_horn_toss')
    ReversePolarity = bot:GetAbilityByName('magnataur_reverse_polarity')

    BlinkRPSkewerDesire = X.ConsiderBlinkRPSkewer()
    if BlinkRPSkewerDesire > 0
    then
        bot:Action_ClearActions(false)

        if CanBKB((ReversePolarity ~= nil and not ReversePolarity:IsNull() and ReversePolarity:GetManaCost() or 0) + (Skewer ~= nil and not Skewer:IsNull() and Skewer:GetManaCost() or 0))
        then
            bot:ActionQueue_UseAbility(BlackKingBar)
        end

        bot:ActionQueue_UseAbilityOnLocation(Blink, BlinkLocation)
        bot:ActionQueue_Delay(0.1)
        bot:ActionQueue_UseAbility(ReversePolarity)
        bot:ActionQueue_Delay(0.3)
        bot:ActionQueue_UseAbilityOnLocation(Skewer, GetPostBlinkSkewerLocation(BlinkLocation))

        return
    end

    BlinkSkewerDesire = X.ConsiderBlinkForSkewer()
    if BlinkSkewerDesire > 0
    then
        bot:Action_ClearActions(false)

        if CanBKB((Skewer ~= nil and not Skewer:IsNull() and Skewer:GetManaCost() or 0))
        then
            bot:ActionQueue_UseAbility(BlackKingBar)
        end

        bot:ActionQueue_UseAbilityOnLocation(Blink, BlinkLocation)
        bot:ActionQueue_Delay(0.1)
        bot:ActionQueue_UseAbilityOnLocation(Skewer, GetPostBlinkSkewerLocation(BlinkLocation))

        return
    end

    BlinkRPDesire = X.ConsiderBlinkRP()
    if BlinkRPDesire > 0
    then
        bot:Action_ClearActions(false)

        if CanBKB((ReversePolarity ~= nil and not ReversePolarity:IsNull() and ReversePolarity:GetManaCost() or 0))
        then
            bot:ActionQueue_UseAbility(BlackKingBar)
        end

        bot:ActionQueue_UseAbilityOnLocation(Blink, BlinkLocation)
        bot:ActionQueue_Delay(0.1)
        bot:ActionQueue_UseAbility(ReversePolarity)
        return
    end

    BlinkHornTossSkewerDesire = X.ConsiderBlinkForHornTossSkewer()
    if BlinkHornTossSkewerDesire > 0
    then
        bot:Action_ClearActions(false)

        if CanBKB((HornToss ~= nil and not HornToss:IsNull() and HornToss:GetManaCost() or 0) + (Skewer ~= nil and not Skewer:IsNull() and Skewer:GetManaCost() or 0))
        then
            bot:ActionQueue_UseAbility(BlackKingBar)
        end

        bot:ActionQueue_UseAbilityOnLocation(Blink, BlinkLocation)
        bot:ActionQueue_Delay(0.1)
        bot:ActionQueue_UseAbility(HornToss)
        bot:ActionQueue_Delay(0.6)
        bot:ActionQueue_UseAbilityOnLocation(Skewer, GetPostBlinkSkewerLocation(BlinkLocation))

        return
    end

    ReversePolarityDesire = X.ConsiderReversePolarity()
    if ReversePolarityDesire > 0
    then
        bot:Action_UseAbility(ReversePolarity)
        return
    end

    HornTossDesire = X.ConsiderHornToss()
    if HornTossDesire > 0
    then
        bot:Action_UseAbility(HornToss)
        return
    end

    SkewerDesire, SkewerLocation = X.ConsiderSkewer()
    if SkewerDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Skewer, SkewerLocation)
        return
    end

    ShockwaveDesire, ShockwaveLocation = X.ConsiderShockwave()
    if ShockwaveDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Shockwave, ShockwaveLocation)
        return
    end

    EmpowerDesire, EmpowerTarget = X.ConsiderEmpower()
    if EmpowerDesire > 0
    then
        bot:Action_UseAbilityOnEntity(Empower, EmpowerTarget)
        return
    end
end

function X.ConsiderShockwave()
    if not J.CanCastAbility(Shockwave)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, Shockwave:GetCastRange())
	local nCastPoint = Shockwave:GetCastPoint()
    local nRadius = Shockwave:GetSpecialValueInt('shock_width')
	local nDamage = Shockwave:GetSpecialValueInt('shock_damage')
	local nSpeed = Shockwave:GetSpecialValueInt('shock_speed')
    local nMana = bot:GetMana() / bot:GetMaxMana()
    local botTarget = J.GetProperTarget(bot)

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
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nDelay)
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange - 200)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not J.IsTaunted(botTarget)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and nInRangeAlly ~= nil and nInRangeEnemy
        and #nInRangeAlly >= #nInRangeEnemy
        then
            local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nDelay)
        end
	end

	if (J.IsDefending(bot) or J.IsPushing(bot))
	then
		local nEnemyLanecreeps = bot:GetNearbyLaneCreeps(nCastRange - 200, true)
		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange - 200, nRadius, 0, 0)

		if nEnemyLanecreeps ~= nil and #nEnemyLanecreeps >= 4
        and nLocationAoE.count >= 4
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end

        nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange - 200, nRadius, 0, 0)
        if nLocationAoE.count >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
	end

    if J.IsFarming(bot)
    then
        local nEnemyLanecreeps = bot:GetNearbyLaneCreeps(800, true)
		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), 800, nRadius, 0, 0)

        if J.IsAttacking(bot)
        then
            if nEnemyLanecreeps ~= nil and #nEnemyLanecreeps >= 3
            and nLocationAoE.count >= 3
            and nMana > 0.27
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end

            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(600)
            if nNeutralCreeps ~= nil
            and ((#nNeutralCreeps >= 3 and nLocationAoE.count >= 3)
                or (#nNeutralCreeps >= 2 and nLocationAoE.count >= 2 and nNeutralCreeps[1]:IsAncientCreep()))
            and nMana > 0.27
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end
        end
    end

    if J.IsLaning(bot)
    and nMana > 0.39
    and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

		for _, creep in pairs(nEnemyLaneCreeps)
		do
			if J.IsValid(creep)
			and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
			and creep:GetHealth() <= nDamage
			then
				local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

				if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
				and GetUnitToUnitDistance(creep, nInRangeEnemy[1]) <= 500
				then
					return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
				end
			end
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

        if J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(2.1)
        and not allyHero:IsIllusion()
        and nMana > 0.48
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
            then
                local nDelay = (GetUnitToUnitDistance(bot, nAllyInRangeEnemy[1]) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetExtrapolatedLocation(nDelay)
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderEmpower()
    if not J.CanCastAbility(Empower)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, Empower:GetCastRange())
	local nAttackRange = bot:GetAttackRange()
    local nMana = bot:GetMana() / bot:GetMaxMana()
    local botTarget = J.GetProperTarget(bot)

    -- 7.41: Empower can no longer target self (Magnus always has 30% bonus passively)
    local buffAllyUnit = nil
	local nMaxDamage = 0
    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
	for _, allyHero in pairs(nAllyHeroes)
	do
		if J.IsValidHero(allyHero)
        and allyHero ~= bot
        and J.IsCore(allyHero)
        and not allyHero:IsIllusion()
        and not J.IsDisabled(allyHero)
        and not J.IsWithoutTarget(allyHero)
        and not allyHero:HasModifier('modifier_magnataur_empower')
        and (allyHero:GetAttackDamage() * allyHero:GetAttackSpeed()) > nMaxDamage
		then
			buffAllyUnit = allyHero
			nMaxDamage = allyHero:GetAttackDamage() * allyHero:GetAttackSpeed()
		end
	end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.CanBeAttacked(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
        and nInRangeAlly ~= nil and nInRangeEnemy
        and #nInRangeAlly >= #nInRangeEnemy
		then
            if buffAllyUnit ~= nil
            and J.IsInRange(buffAllyUnit, botTarget, buffAllyUnit:GetAttackRange() + 100)
            and J.IsInRange(bot, buffAllyUnit, nCastRange)
            then
                return BOT_ACTION_DESIRE_HIGH, buffAllyUnit
            end
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot))
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
        and buffAllyUnit ~= nil
        then
			return BOT_ACTION_DESIRE_HIGH, buffAllyUnit
		end

		local nEnemyTowers = bot:GetNearbyTowers(700, true)
		if nEnemyTowers ~= nil and #nEnemyTowers > 0
        and buffAllyUnit ~= nil
        and J.IsInRange(buffAllyUnit, nEnemyTowers[1], buffAllyUnit:GetAttackRange() + 100)
        and J.IsInRange(bot, buffAllyUnit, nCastRange)
        then
            return BOT_ACTION_DESIRE_HIGH, buffAllyUnit
		end
	end

    -- 7.41: Empower cannot target self (Magnus has passive 30% bonus); proactively buff laning/farming allied cores
    if nMana > 0.35
    and not J.IsRetreating(bot)
    then
        local bestMeleeCore = nil
        local bestMeleeDPS = 0
        local bestRangedCore = nil
        local bestRangedDPS = 0

        for _, allyHero in pairs(nAllyHeroes)
        do
            if J.IsValidHero(allyHero)
            and allyHero ~= bot
            and J.IsCore(allyHero)
            and not allyHero:IsIllusion()
            and not J.IsDisabled(allyHero)
            and not allyHero:HasModifier('modifier_magnataur_empower')
            then
                local bAllyActive = false
                if allyHero:IsBot()
                then
                    bAllyActive = J.IsLaning(allyHero) or J.IsFarming(allyHero)
                else
                    bAllyActive = J.IsLaning(bot)
                        or J.IsFarming(bot)
                        or J.IsAttacking(allyHero)
                        or allyHero:GetAttackTarget() ~= nil
                end

                if bAllyActive
                then
                    local nDPS = allyHero:GetAttackDamage() * allyHero:GetAttackSpeed()
                    if allyHero:GetAttackRange() <= 326
                    then
                        if nDPS > bestMeleeDPS
                        then
                            bestMeleeDPS = nDPS
                            bestMeleeCore = allyHero
                        end
                    else
                        if nDPS > bestRangedDPS
                        then
                            bestRangedDPS = nDPS
                            bestRangedCore = allyHero
                        end
                    end
                end
            end
        end

        local farmAlly = bestMeleeCore or bestRangedCore
        if farmAlly ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, farmAlly
        end
    end

	if J.IsDoingRoshan(bot)
    and buffAllyUnit ~= nil
	then
		if J.IsRoshan(botTarget)
		and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(buffAllyUnit)
		then
			return BOT_ACTION_DESIRE_HIGH, buffAllyUnit
		end
	end

    if J.IsDoingTormentor(bot)
    and buffAllyUnit ~= nil
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(buffAllyUnit)
        then
            return BOT_ACTION_DESIRE_HIGH, buffAllyUnit
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderSkewer()
    if not J.CanCastAbility(Skewer) or bot:IsRooted()
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nDist = Skewer:GetSpecialValueInt('range')
	local nCastPoint = Skewer:GetCastPoint()
	local nSpeed = Skewer:GetSpecialValueInt('skewer_speed')
    local nRadius = Skewer:GetSpecialValueInt('skewer_radius')
    local botTarget = J.GetProperTarget(bot)

	if J.IsStuck(bot)
	then
		local loc = J.GetEscapeLoc()
		return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, loc, nDist)
	end

	if J.IsGoingOnSomeone(bot)
    and (not CanDoBlinkSkewer() and not CanDoBlinkRPSkewer() and not CanDoBlinkHornTossSkewer())
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,1000, true, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and nInRangeAlly ~= nil and nInRangeEnemy
        and #nInRangeAlly >= #nInRangeEnemy
        then
            if J.IsEnemyBetweenMeAndLocation(bot, J.GetEscapeLoc(), nDist)
            and J.IsInRange(bot, botTarget, nRadius)
            then
                local skewerAlly = nil
                if #nInRangeAlly >= 2
                then
                    for i = #nInRangeAlly, 1, -1
                    do
                        local allyHero = nInRangeAlly[i]
                        if J.IsValidHero(allyHero)
                        and allyHero ~= bot
                        and not allyHero:IsIllusion()
                        then
                            skewerAlly = allyHero
                            break
                        end
                    end
                end

                if skewerAlly ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, skewerAlly:GetLocation(), nDist)
                else
                    return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, J.GetEscapeLoc(), nDist)
                end
            end

            if J.IsRunning(bot)
            and J.IsRunning(botTarget)
            and J.IsInRange(bot, botTarget, nDist)
            and bot:IsFacingLocation(botTarget:GetLocation(), 30)
            and not botTarget:IsFacingLocation(bot:GetLocation(), 30)
            then
                local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nDelay)
            end
        end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,600, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (J.GetHP(bot) < 0.68 and bot:WasRecentlyDamagedByAnyHero(1.9)))
        and J.IsValidHero(nInRangeEnemy[1])
        and J.IsInRange(bot, nInRangeEnemy[1], 575)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
        and not J.IsTaunted(nInRangeEnemy[1])
        then
            local loc = J.GetEscapeLoc()
            return BOT_ACTION_DESIRE_HIGH, J.Site.GetXUnitsTowardsLocation(bot, loc, nDist)
        end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderReversePolarity()
    if not J.CanCastAbility(ReversePolarity)
    or bot:HasModifier('modifier_magnataur_skewer_movement')
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nRadius = ReversePolarity:GetSpecialValueInt('pull_radius')
	local nDamage = ReversePolarity:GetSpecialValueInt('polarity_damage')

    if J.IsInTeamFight(bot, 1200)
    and (not CanDoBlinkRP() and not CanDoBlinkRPSkewer())
	then
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

		if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
        then
            local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)

            if realEnemyCount ~= nil and #realEnemyCount >= 2
            and not J.IsLocationInChrono(nInRangeEnemy[1]:GetLocation())
            and not J.IsLocationInBlackHole(nInRangeEnemy[1]:GetLocation())
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nRadius + 200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (J.GetHP(bot) < 0.5 and bot:WasRecentlyDamagedByAnyHero(1.6)))
        then
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, nRadius)
                and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not J.IsTaunted(enemyHero)
                and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
                and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
                and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderHornToss()
    if not J.CanCastAbility(HornToss)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nRadius = HornToss:GetSpecialValueInt('radius')
    local botTarget = J.GetProperTarget(bot)

    if J.IsGoingOnSomeone(bot)
    and not CanDoBlinkHornTossSkewer()
    then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

        if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nRadius)
        and bot:IsFacingLocation(botTarget:GetLocation(), 15)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
        and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
        and not botTarget:HasModifier('modifier_legion_commander_duel')
        and nInRangeAlly ~= nil and nInRangeEnemy
        and #nInRangeAlly >= #nInRangeEnemy
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nRadius + 200, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (J.GetHP(bot) < 0.61 and bot:WasRecentlyDamagedByAnyHero(2)))
        then
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, nRadius)
                and J.IsEnemyBetweenMeAndLocation(bot, J.GetEscapeLoc(), nRadius)
                and not J.IsSuspiciousIllusion(enemyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBlinkRP()
    if CanDoBlinkRP()
    then
        local nCastRange = 1199
        local nCastPoint = (ReversePolarity ~= nil and not ReversePolarity:IsNull() and ReversePolarity:GetCastPoint() or 0)
        local nRadius = (ReversePolarity ~= nil and not ReversePolarity:IsNull() and ReversePolarity:GetSpecialValueInt('pull_radius') or 0)

        if J.IsInTeamFight(bot, 1200)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

            if nLocationAoE.count >= 2
            then
                local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

                if realEnemyCount ~= nil and #realEnemyCount >= 2
                and not J.IsLocationInChrono(nLocationAoE.targetloc)
                and not J.IsLocationInBlackHole(nLocationAoE.targetloc)
                then
                    BlinkLocation = nLocationAoE.targetloc
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBlinkForSkewer()
    if CanDoBlinkSkewer()
    then
        local botTarget = J.GetProperTarget(bot)

        if J.IsGoingOnSomeone(bot)
        then
            local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

            if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(bot, botTarget, 1199)
            and not J.IsSuspiciousIllusion(botTarget)
            and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
            and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and nInRangeAlly ~= nil and nInRangeEnemy
            and #nInRangeAlly >= #nInRangeEnemy
            then
                BlinkLocation = botTarget:GetLocation()
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBlinkRPSkewer()
    if CanDoBlinkRPSkewer()
    then
        local nCastRange = 1199
        local nCastPoint = (Skewer ~= nil and not Skewer:IsNull() and Skewer:GetCastPoint() or 0) + (ReversePolarity ~= nil and not ReversePolarity:IsNull() and ReversePolarity:GetCastPoint() or 0)
        local nRPRadius = (ReversePolarity ~= nil and not ReversePolarity:IsNull() and ReversePolarity:GetSpecialValueInt('pull_radius') or 0)

        if J.IsInTeamFight(bot, 1200)
        then
            local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRPRadius, nCastPoint, 0)

            if nLocationAoE.count >= 2
            then
                BlinkLocation = nLocationAoE.targetloc
                local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRPRadius)

                if realEnemyCount ~= nil and #realEnemyCount >= 2
                and not J.IsLocationInChrono(nLocationAoE.targetloc)
                and not J.IsLocationInBlackHole(nLocationAoE.targetloc)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderBlinkForHornTossSkewer()
    if CanDoBlinkHornTossSkewer()
    then
        local botTarget = J.GetProperTarget(bot)

        if J.IsGoingOnSomeone(bot)
        then
            local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

            if J.IsValidTarget(botTarget)
            and J.CanCastOnNonMagicImmune(botTarget)
            and J.IsInRange(bot, botTarget, 1199)
            and not J.IsSuspiciousIllusion(botTarget)
            and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
            and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not botTarget:HasModifier('modifier_legion_commander_duel')
            and nInRangeAlly ~= nil and nInRangeEnemy
            and #nInRangeAlly >= #nInRangeEnemy
            then
                BlinkLocation = botTarget:GetLocation()
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

return X