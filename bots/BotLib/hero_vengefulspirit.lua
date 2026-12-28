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
                        ['t10'] = {0, 10},
}

local tAllAbilityBuildList = ( sRole == 'pos_1' or sRole == 'pos_2' or sRole == 'pos_3' ) and {
						{2,1,1,3,1,6,1,3,3,3,6,2,2,2,6},--pos1,2,3 Core: early Vengeance Aura for CS & jungle scaling
} or {
						{2,1,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
    "item_double_tango",
    "item_double_branches",
    "item_blood_grenade",
    "item_circlet",

    "item_boots",
    "item_magic_wand",
    "item_arcane_boots",
    "item_pavise",
    "item_solar_crest",--
    "item_glimmer_cape",--
    "item_guardian_greaves",--
    "item_ultimate_scepter",
    "item_aghanims_shard",
    "item_force_staff",
    "item_lotus_orb",--
    "item_hurricane_pike",--
    "item_moon_shard",
    "item_ultimate_scepter_2",
	"item_sheepstick",--
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_tango",
	"item_double_branches",
	"item_enchanted_mango",
	"item_enchanted_mango",
	"item_blood_grenade",

	"item_magic_wand",
	"item_tranquil_boots",
	"item_force_staff",
	"item_glimmer_cape",--
	"item_pipe",
	"item_boots_of_bearing",--
    "item_pavise",
    "item_solar_crest",--
	"item_aghanims_shard",
	"item_hurricane_pike",--
	"item_sheepstick",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",
	"item_enchanted_mango",

	"item_magic_wand",
	"item_power_treads",
	"item_dragon_lance",
	"item_manta",--
	"item_hurricane_pike",--
	"item_ultimate_scepter",
	"item_aghanims_shard",
	"item_black_king_bar",--
	"item_butterfly",--
	"item_travel_boots",
	"item_ultimate_scepter_2",
	"item_greater_crit",--
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_3']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_pipe", "item_magic_wand",
	"item_hurricane_pike", "item_magic_wand",
	"item_travel_boots", "item_power_treads",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local MagicMissile  = bot:GetAbilityByName('vengefulspirit_magic_missile')
local WaveOfTerror  = bot:GetAbilityByName('vengefulspirit_wave_of_terror')
-- local VengeanceAura = bot:GetAbilityByName('vengefulspirit_command_aura')
local NetherSwap    = bot:GetAbilityByName('vengefulspirit_nether_swap')

local MagicMissileDesire, MagicMissileTarget
local WaveOfTerrorDesire, WaveOfTerrorLocation
local NetherSwapDesire, NetherSwapTarget

local botTarget

function X.SkillsComplement()
	if J.CanNotUseAbility(bot) then return end

	MagicMissile = bot:GetAbilityByName('vengefulspirit_magic_missile')
	WaveOfTerror = bot:GetAbilityByName('vengefulspirit_wave_of_terror')
	NetherSwap = bot:GetAbilityByName('vengefulspirit_nether_swap')

    botTarget = J.GetProperTarget(bot)

    NetherSwapDesire, NetherSwapTarget = X.ConsiderNetherSwap()
    if NetherSwapDesire > 0
    then
        bot:Action_UseAbilityOnEntity(NetherSwap, NetherSwapTarget)
        return
    end

    MagicMissileDesire, MagicMissileTarget = X.ConsiderMagicMissile()
    if MagicMissileDesire > 0
    then
        bot:Action_UseAbilityOnEntity(MagicMissile, MagicMissileTarget)
        return
    end

    WaveOfTerrorDesire, WaveOfTerrorLocation = X.ConsiderWaveOfTerror()
    if WaveOfTerrorDesire > 0
    then
        bot:Action_UseAbilityOnLocation(WaveOfTerror, WaveOfTerrorLocation)
        return
    end
end

function X.ConsiderMagicMissile()
    if not J.CanCastAbility(MagicMissile)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, MagicMissile:GetCastRange())
    local nDamage = MagicMissile:GetSpecialValueInt('magic_missile_damage')

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        then
            if enemyHero:IsChanneling()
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

            if J.IsInLaningPhase()
            then
                local nAllyTowers = bot:GetNearbyTowers(1600, false)

                if nAllyTowers ~= nil
                then
                    for _, tower in pairs(nAllyTowers)
                    do
                        if J.IsValidBuilding(tower)
                        and J.IsInRange(enemyHero, tower, 700)
                        and tower:GetAttackTarget() == enemyHero
                        then
                            return BOT_ACTION_DESIRE_HIGH, enemyHero
                        end
                    end
                end
            end
        end
    end

    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and J.IsRetreating(allyHero)
        and allyHero:WasRecentlyDamagedByAnyHero(1.5)
        and not allyHero:IsIllusion()
        then
            local nAllyInRangeEnemy = J.GetEnemiesNearLoc(allyHero:GetLocation(), 1200)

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
            and not nAllyInRangeEnemy[1]:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local target = nil
        local dmg = 0
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)
                local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and #nInRangeAlly >= #nTargetInRangeAlly
                and dmg < currDmg
                then
                    dmg = currDmg
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            return BOT_ACTION_DESIRE_HIGH, target
        end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2))
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
	end

    if J.IsLaning(bot)
	then
		local bCore = J.IsCore(bot)
		local nMP = J.GetMP(bot)

		-- Core laning harass to win trades
		if bCore and nMP > 0.50 then
			for _, enemyHero in pairs(nEnemyHeroes) do
				if J.IsValidHero(enemyHero)
				and J.CanCastOnNonMagicImmune(enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				and not J.IsDisabled(enemyHero)
				then
					return BOT_ACTION_DESIRE_MODERATE, enemyHero
				end
			end
		end

		-- Laning CS: Pos 4/5 supports yield lane creeps when allied core is within 1200
		if (bCore and nMP > 0.35) or (not bCore and nMP > 0.45 and not J.IsThereNonSelfCoreNearby(1200)) then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
			for _, creep in pairs(nEnemyLaneCreeps or {})
			do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
				and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
				then
					local nCreepInRangeHero = creep:GetNearbyHeroes(500, false, BOT_MODE_NONE)
					if bCore or (nCreepInRangeHero ~= nil and #nCreepInRangeHero >= 1)
					then
						return BOT_ACTION_DESIRE_HIGH, creep
					end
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
            return BOT_ACTION_DESIRE_HIGH, botTarget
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

function X.ConsiderWaveOfTerror()
    if not J.CanCastAbility(WaveOfTerror)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = J.GetProperCastRange(false, bot, WaveOfTerror:GetCastRange())
	local nRadius = WaveOfTerror:GetSpecialValueInt('wave_width')
    local nDamage = WaveOfTerror:GetSpecialValueInt('damage')
    if nDamage == nil or nDamage <= 0 then nDamage = WaveOfTerror:GetAbilityDamage() end

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)

            if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly >= 1
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nTargetInRangeAlly)
            end

            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
        local target = nil
        local dmg = 0
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)
                local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and #nInRangeAlly >= #nTargetInRangeAlly
                and dmg < currDmg
                then
                    dmg = currDmg
                    target = enemyHero
                end
            end
        end

        if target ~= nil
        then
            nInRangeEnemy = J.GetEnemiesNearLoc(target:GetLocation(), nRadius)
            if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy)
            end

            return BOT_ACTION_DESIRE_HIGH, target:GetLocation()
        end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        for _, enemyHero in pairs(nInRangeEnemy)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsChasingTarget(enemyHero, bot)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            then
                local nInRangeAlly = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and ((#nTargetInRangeAlly > #nInRangeAlly)
                    or bot:WasRecentlyDamagedByAnyHero(2.5))
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end
            end
        end
	end

	local bCore = J.IsCore(bot)
	local nMP = J.GetMP(bot)

	-- Farming (armor-shred + AoE damage on neutral camps & lane waves; trust Desire layer for pos 1-5)
	if J.IsFarming( bot ) and nMP > 0.25
	then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( nCastRange )
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 then
			local validCount = 0
			local hasBig = false
			for _, creep in pairs( nNeutralCreeps ) do
				if J.IsValid( creep ) and J.CanBeAttacked( creep ) and not J.IsRoshan( creep ) then
					validCount = validCount + 1
					if creep:IsAncientCreep() or creep:GetHealth() >= 450 then
						hasBig = true
					end
				end
			end
			if validCount >= 2 or (validCount >= 1 and hasBig) then
				return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits( nNeutralCreeps )
			end
		end

		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps( nCastRange, true )
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
		and J.IsValid( nEnemyLaneCreeps[1] )
		and J.CanBeAttacked( nEnemyLaneCreeps[1] )
		and not nEnemyLaneCreeps[1]:HasModifier( 'modifier_fountain_glyph' )
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits( nEnemyLaneCreeps )
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot))
    and (bCore or not J.IsThereNonSelfCoreNearby(1200))
	then
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
        and nLocationAoE.count >= 3
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
        end

        nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
        if nLocationAoE.count >= 1
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
	end

    if J.IsLaning(bot)
	then
        -- Core laning harass + armor shred
        if bCore and nMP > 0.40 and #nEnemyHeroes >= 1 then
            for _, enemyHero in pairs(nEnemyHeroes) do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                then
                    return BOT_ACTION_DESIRE_MODERATE, enemyHero:GetLocation()
                end
            end
        end

        -- Laning CS: Pos 4/5 supports yield lane creeps when allied core is within 1200
        if bCore or not J.IsThereNonSelfCoreNearby(1200) then
            local canKill = 0
            local creepList = {}
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
            local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)

            for _, creep in pairs(nEnemyLaneCreeps or {})
            do
                if J.IsValid(creep)
                and J.CanBeAttacked(creep)
                and not creep:HasModifier('modifier_fountain_glyph')
                and creep:GetHealth() <= nDamage
                then
                    if bCore and nMP > 0.30
                    and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep))
                    then
                        return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                    end
                    canKill = canKill + 1
                    table.insert(creepList, creep)
                end
            end

            if canKill >= 2
            and nMP > 0.30
            and (bCore or (nInRangeEnemy ~= nil and #nInRangeEnemy >= 1))
            and J.CanBeAttacked(creepList[1])
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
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
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    if J.IsDoingTormentor(bot)
    then
        if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
        end
    end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderNetherSwap()
    if not J.CanCastAbility(NetherSwap)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, NetherSwap:GetCastRange())

    local vTeamFountain = J.GetTeamFountain()
    local nEnemiesNearBot = J.GetEnemiesNearLoc(bot:GetLocation(), 900)
    local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        if J.IsValidHero(allyHero)
        and allyHero ~= bot
        -- and J.IsCore(allyHero)
        and not J.IsSuspiciousIllusion(allyHero)
        then
            if allyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            or allyHero:HasModifier('modifier_enigma_black_hole_pull')
            or allyHero:HasModifier('modifier_legion_commander_duel')
            or (allyHero:HasModifier('modifier_mars_arena_of_blood_leash')
                and not bot:HasModifier('modifier_mars_arena_of_blood_leash'))
            then
                return BOT_ACTION_DESIRE_HIGH, allyHero
            elseif J.IsCore(allyHero)
            and J.GetHP(allyHero) < 0.30
            and (J.IsDisabled(allyHero) or allyHero:WasRecentlyDamagedByAnyHero(2.0))
            and not bot:HasModifier('modifier_mars_arena_of_blood_leash')
            then
                local nEnemiesNearAlly = J.GetEnemiesNearLoc(allyHero:GetLocation(), 900)
                if nEnemiesNearBot ~= nil and nEnemiesNearAlly ~= nil
                and #nEnemiesNearAlly >= 1
                and #nEnemiesNearBot < #nEnemiesNearAlly
                and GetUnitToLocationDistance(bot, vTeamFountain) < GetUnitToLocationDistance(allyHero, vTeamFountain) - 200
                then
                    return BOT_ACTION_DESIRE_HIGH, allyHero
                end
            end
        end
    end

    local nEnemyHeroes = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
    local bMagicMissileReady = J.CanCastAbility(MagicMissile)
    local nMissileRange = bMagicMissileReady and J.GetProperCastRange(false, bot, MagicMissile:GetCastRange()) or 0
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnMagicImmune(enemyHero)
        and enemyHero:IsChanneling()
        then
            local bMissileCanHandle = bMagicMissileReady
                and J.CanCastOnNonMagicImmune(enemyHero)
                and J.IsInRange(bot, enemyHero, nMissileRange)

            if not bMissileCanHandle
            then
                local bSafeToSwap = true
                if bMagicMissileReady and J.CanCastOnNonMagicImmune(enemyHero)
                then
                    local nEnemyTowers = bot:GetNearbyTowers(1600, true)
                    local bNearEnemyTower = false
                    if nEnemyTowers ~= nil
                    then
                        for _, tower in pairs(nEnemyTowers)
                        do
                            if J.IsValidBuilding(tower)
                            and J.IsInRange(enemyHero, tower, 750)
                            then
                                bNearEnemyTower = true
                                break
                            end
                        end
                    end

                    local nAlliesNearTarget = J.GetAlliesNearLoc(enemyHero:GetLocation(), 1200)
                    local nEnemiesNearTarget = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)
                    if (bNearEnemyTower and J.GetHP(bot) < 0.5)
                    or #nEnemiesNearTarget > #nAlliesNearTarget + 1
                    then
                        bSafeToSwap = false
                    end
                end

                if bSafeToSwap
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local bHasScepter = bot:HasScepter()
        if J.GetHP(bot) >= (bHasScepter and 0.25 or 0.45)
        then
            local nAlliesNearBot = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
            if nAlliesNearBot ~= nil and #nAlliesNearBot >= 2
            then
                local target = nil
                local dmg = 0
                local nInRangeEnemy = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE)
                local nEnemyTowers = bot:GetNearbyTowers(1600, true)
                local vEnemyFountain = J.GetEnemyFountain()

                for _, enemyHero in pairs(nInRangeEnemy)
                do
                    if J.IsValidHero(enemyHero)
                    and J.CanCastOnMagicImmune(enemyHero)
                    and not J.IsInRange(bot, enemyHero, nCastRange / 2)
                    and not J.IsSuspiciousIllusion(enemyHero)
                    and not J.IsDisabled(enemyHero)
                    and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                    and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                    and not enemyHero:HasModifier('modifier_legion_commander_duel')
                    and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                    and GetUnitToLocationDistance(enemyHero, vEnemyFountain) > 1400
                    then
                        local bNearEnemyTower = false
                        if nEnemyTowers ~= nil
                        then
                            for _, tower in pairs(nEnemyTowers)
                            do
                                if J.IsValidBuilding(tower)
                                and J.IsInRange(enemyHero, tower, 750)
                                then
                                    bNearEnemyTower = true
                                    break
                                end
                            end
                        end

                        if not (bNearEnemyTower and not bHasScepter and J.GetHP(bot) < 0.75)
                        then
                            local nEnemiesNearTarget = J.GetEnemiesNearLoc(enemyHero:GetLocation(), 1200)
                            local currDmg = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)

                            if nEnemiesNearTarget ~= nil
                            and #nAlliesNearBot >= #nEnemiesNearTarget
                            and not (#nAlliesNearBot > #nEnemiesNearTarget + 2)
                            and dmg < currDmg
                            then
                                dmg = currDmg
                                target = enemyHero
                            end
                        end
                    end
                end

                if target ~= nil
                then
                    return BOT_ACTION_DESIRE_HIGH, target
                end
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X