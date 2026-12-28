-- Currently bugged internally. Just adding her here in case Valve fixes her and (others) in the future...
-- Wasted my f- time...

local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {--pos4,5
                        ['t25'] = {0, 10},
                        ['t20'] = {10, 0},
                        ['t15'] = {10, 0},
                        ['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{1,2,1,3,1,6,1,3,3,3,2,6,2,2,6},--pos4,5
}

local nAbilityBuildList = J.Skill.GetRandomBuild(tAllAbilityBuildList)

local nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList)

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_enchanted_mango",
	"item_blood_grenade",
	"item_priest_outfit",
	"item_essence_distiller",
	"item_blink",
	"item_aghanims_shard",
	"item_force_staff",
	"item_consecrated_wraps",
	"item_ultimate_scepter_2",
	"item_sheepstick",
	"item_guardian_greaves",
}

sRoleItemsBuyList['pos_5'] = {
	"item_blood_grenade",
	"item_mage_outfit",
	"item_glimmer_cape",
	"item_ancient_janggo",
	"item_boots_of_bearing",
	"item_force_staff",
	"item_aghanims_shard",
	"item_consecrated_wraps",
	"item_blink",
	"item_sheepstick",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_blight_stone",
	"item_tranquil_boots",
	"item_magic_wand",
	"item_mage_slayer",
	"item_maelstrom",
	"item_force_staff",
	"item_mjollnir",
	"item_boots_of_bearing",
	"item_hurricane_pike",
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",
	"item_greater_crit",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_1'] = {
	"item_ranged_carry_outfit",
	"item_dragon_lance",
	"item_maelstrom",
	"item_black_king_bar",
	"item_mjollnir",
	"item_aghanims_shard",
	"item_force_staff",
	"item_hurricane_pike",
	"item_orchid",
	"item_bloodthorn",
	"item_travel_boots",
	"item_travel_boots_2",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_butterfly",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_consecrated_wraps",
	"item_magic_wand",

	"item_mjollnir",
	"item_blight_stone",

	"item_hurricane_pike",
	"item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
    Minion.MinionThink(hMinionUnit)
end

local AcornShot           = bot:GetAbilityByName('hoodwink_acorn_shot')
local Bushwhack           = bot:GetAbilityByName('hoodwink_bushwhack')
local Scurry              = bot:GetAbilityByName('hoodwink_scurry')
local HuntersBoomerang    = bot:GetAbilityByName('hoodwink_hunters_boomerang')
local Decoy               = bot:GetAbilityByName('hoodwink_decoy')
local Sharpshooter        = bot:GetAbilityByName('hoodwink_sharpshooter')
local SharpshooterRelease = bot:GetAbilityByName('hoodwink_sharpshooter_release')

local AcornShotDesire, AcornShotLocation
local BushwhackDesire, BushwhackLocation
local ScurryDesire
local HuntersBoomerangDesire, HuntersBoomerangTarget
local DecoyDesire
local SharpshooterDesire, SharpshooterLocation
local SharpshooterReleaseDesire

local SharpshooterCastTime = 0

function X.SkillsComplement()
	AcornShot = bot:GetAbilityByName('hoodwink_acorn_shot')
	Bushwhack = bot:GetAbilityByName('hoodwink_bushwhack')
	Scurry = bot:GetAbilityByName('hoodwink_scurry')
	HuntersBoomerang = bot:GetAbilityByName('hoodwink_hunters_boomerang')
	Decoy = bot:GetAbilityByName('hoodwink_decoy')
	Sharpshooter = bot:GetAbilityByName('hoodwink_sharpshooter')
	SharpshooterRelease = bot:GetAbilityByName('hoodwink_sharpshooter_release')

	if bot:HasModifier('modifier_hoodwink_sharpshooter_windup')
	then
		if bot:IsAlive()
		and not bot:IsStunned()
		and not bot:IsHexed()
		and not bot:IsSilenced()
		and not bot:IsNightmared()
		then
			SharpshooterReleaseDesire = X.ConsiderSharpshooterRelease()
			if SharpshooterReleaseDesire > 0
			then
				bot:Action_UseAbility(SharpshooterRelease)
				return
			end
		end
		return
	end

	if J.CanNotUseAbility(bot)
    then
        return
    end

    AcornShotDesire, AcornShotLocation = X.ConsiderAcornShot()
    if AcornShotDesire > 0
    then
        bot:Action_UseAbilityOnLocation(AcornShot, AcornShotLocation)
        return
    end

    BushwhackDesire, BushwhackLocation = X.ConsiderBushwhack()
    if BushwhackDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Bushwhack, BushwhackLocation)
        return
    end

    ScurryDesire = X.ConsiderScurry()
    if ScurryDesire > 0
    then
        bot:Action_UseAbility(Scurry)
        return
    end

    HuntersBoomerangDesire, HuntersBoomerangTarget = X.ConsiderHuntersBoomerang()
    if HuntersBoomerangDesire > 0
    then
        bot:Action_UseAbilityOnEntity(HuntersBoomerang, HuntersBoomerangTarget)
        return
    end

    DecoyDesire = X.ConsiderDecoy()
    if DecoyDesire > 0
    then
        bot:Action_UseAbility(Decoy)
        return
    end

    SharpshooterDesire, SharpshooterLocation = X.ConsiderSharpshooter()
    if SharpshooterDesire > 0
    then
        bot:Action_UseAbilityOnLocation(Sharpshooter, SharpshooterLocation)
        SharpshooterCastTime = DotaTime()
        return
    end
end

function X.ConsiderAcornShot()
    if not J.CanCastAbility(AcornShot)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    -- Always Point Target
    if not AcornShot:GetAutoCastState()
    then
        AcornShot:ToggleAutoCast()
    end

	local nCastRange = J.GetProperCastRange(false, bot, AcornShot:GetCastRange())
	local nCastPoint = AcornShot:GetCastPoint()
	local nRadius = AcornShot:GetSpecialValueInt('bounce_range')
    local nBaseDamagePct = AcornShot:GetSpecialValueInt('base_damage_pct')
    if nBaseDamagePct <= 0 then nBaseDamagePct = 80 end
    local nDamage = AcornShot:GetSpecialValueInt('acorn_shot_damage') + bot:GetAttackDamage() * (nBaseDamagePct / 100)
    local nSpeed = AcornShot:GetSpecialValueInt('projectile_speed')
    local nAbilityLevel = AcornShot:GetLevel()
    local botTarget = J.GetProperTarget(bot)

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanBeAttacked(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PHYSICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nDelay)
		end
    end

    local nAllyHeroes  = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

        if J.IsValidHero(allyHero)
        and (J.IsRetreating(allyHero)
            and J.GetHP(allyHero) < 0.75
            and allyHero:WasRecentlyDamagedByAnyHero(2))
        and not allyHero:IsIllusion()
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            then
                local nDelay = (GetUnitToUnitDistance(bot, nAllyInRangeEnemy[1]) / nSpeed) + nCastPoint
                return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetExtrapolatedLocation(nDelay)
            end
        end
    end

	if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 100, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
		and not J.IsDisabled(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
        and #nInRangeAlly >= #nInRangeEnemy
		then
			local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
            return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nDelay)
		end
	end

    if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 100, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (J.GetHP(bot) < 0.65 and bot:WasRecentlyDamagedByAnyHero(2.5)))
        and J.IsValidHero(nInRangeEnemy[1])
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
		then
			return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetLocation()
		end
	end

	local bCore = J.IsCore(bot)
	local nMP = J.GetMP(bot)

	if J.IsLaning(bot) then
		-- Core laning harass
		if bCore and nMP > 0.50 then
			for _, enemyHero in pairs(nEnemyHeroes) do
				if J.IsValidHero(enemyHero)
				and J.CanBeAttacked(enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				then
					local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
					return BOT_ACTION_DESIRE_MODERATE, enemyHero:GetExtrapolatedLocation(nDelay)
				end
			end
		end

		-- Laning CS: Pos 4/5 supports yield when allied core is within 1200
		if (bCore and nMP > 0.30) or (not bCore and nMP > 0.45 and not J.IsThereNonSelfCoreNearby(1200)) then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
			local killable = {}
			for _, creep in pairs(nEnemyLaneCreeps or {}) do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_PHYSICAL)
				then
					if J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep) or J.IsKeyWordUnit('flagbearer', creep) then
						return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
					end
					table.insert(killable, creep)
				end
			end
			if #killable >= 2 then
				return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(killable)
			end
		end
	end

	-- Farming (lane wave + neutral camps; trust Desire layer for pos 1-5)
	if J.IsFarming(bot) and nMP > 0.30 then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 then
			local validCount = 0
			local hasBig = false
			for _, creep in pairs(nNeutralCreeps) do
				if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep) then
					validCount = validCount + 1
					if creep:IsAncientCreep() or creep:GetHealth() >= 500 then
						hasBig = true
					end
				end
			end
			if validCount >= 2 or (validCount >= 1 and hasBig) then
				return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nNeutralCreeps)
			end
		end

		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
		and J.IsValid(nEnemyLaneCreeps[1])
		and J.CanBeAttacked(nEnemyLaneCreeps[1])
		and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
		then
			local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
			if nLocationAoE.count >= 2 then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
			return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nEnemyLaneCreeps)
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot))
    and (bCore or not J.IsThereNonSelfCoreNearby(1200))
    and nMP > 0.35
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)
        local bHasLightning = J.HasItem(bot, 'item_maelstrom') or J.HasItem(bot, 'item_mjollnir') or J.HasItem(bot, 'item_gungir')
        local minCreeps = (bCore or bHasLightning) and 3 or 4

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= minCreeps
        and nLocationAoE.count >= minCreeps
        and not nEnemyLaneCreeps[1]:HasModifier('modifier_fountain_glyph')
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderBushwhack()
    if not J.CanCastAbility(Bushwhack)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = J.GetProperCastRange(false, bot, Bushwhack:GetCastRange())
    local nCastPoint = Bushwhack:GetCastPoint()
    local nDamage = Bushwhack:GetSpecialValueInt('total_damage')
	local nRadius = Bushwhack:GetSpecialValueInt('trap_radius')
    local nSpeed = Bushwhack:GetSpecialValueInt('projectile_speed')
    local botTarget = J.GetProperTarget(bot)

    local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroes)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
		then
            local nTrees = enemyHero:GetNearbyTrees(nRadius - 25)

            if nTrees ~= nil and #nTrees > 0
            then
                if enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero)
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
                end

                if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
                and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
                and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
                and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
                then
                    local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                    return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nDelay)
                end
            end
		end
    end

    local nAllyHeroes  = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
    for _, allyHero in pairs(nAllyHeroes)
    do
        local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nCastRange, true, BOT_MODE_NONE)

        if J.IsValidHero(allyHero)
        and (J.IsRetreating(allyHero)
            and allyHero:WasRecentlyDamagedByAnyHero(2.5))
        and not allyHero:IsIllusion()
        then
            if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
            and J.IsValidHero(nAllyInRangeEnemy[1])
            and J.IsInRange(bot, nAllyInRangeEnemy[1], nCastRange)
            and not J.IsSuspiciousIllusion(nAllyInRangeEnemy[1])
            and not J.IsDisabled(nAllyInRangeEnemy[1])
            then
                local nTrees = nAllyInRangeEnemy[1]:GetNearbyTrees(nRadius - 25)

                if nTrees ~= nil and #nTrees > 0
                then
                    local nDelay = (GetUnitToUnitDistance(bot, nAllyInRangeEnemy[1]) / nSpeed) + nCastPoint
                    return BOT_ACTION_DESIRE_HIGH, nAllyInRangeEnemy[1]:GetExtrapolatedLocation(nDelay)
                end
            end
        end
    end

    if J.IsInTeamFight(bot, 1200)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

        if nLocationAoE.count >= 2
        then
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and GetUnitToLocationDistance(enemyHero, nLocationAoE.targetloc) <= nRadius
                then
                    local nTrees = enemyHero:GetNearbyTrees(nRadius - 25)

                    if nTrees ~= nil and #nTrees > 0
                    then
                        local nDelay = (GetUnitToUnitDistance(bot, enemyHero) / nSpeed) + nCastPoint
                        return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nDelay)
                    end
                end
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
		then
			local nTrees = botTarget:GetNearbyTrees(nRadius - 25)

			if nTrees ~= nil and #nTrees > 0
            then
                local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nCastPoint
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nDelay)
			end
		end
	end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 100, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and nInRangeEnemy
        and ((#nInRangeEnemy > #nInRangeAlly)
            or (J.GetHP(bot) < 0.65 and bot:WasRecentlyDamagedByAnyHero(2.5)))
        and J.IsValidHero(nInRangeEnemy[1])
        and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        and not J.IsDisabled(nInRangeEnemy[1])
		then
            local nTrees = nInRangeEnemy[1]:GetNearbyTrees(nRadius - 25)

            if nTrees ~= nil and #nTrees > 0
            then
                return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetLocation()
            end
		end
	end

	-- Waveclear & neutral-camp AoE clear near trees (combos with Acorn Shot's planted tree!)
	local nMP = J.GetMP(bot)
	local bCore = J.IsCore(bot)
	local function HasTreeNearUnit(trees, unit, radius)
		for _, tree in pairs(trees) do
			if GetUnitToLocationDistance(unit, GetTreeLocation(tree)) <= radius then
				return true
			end
		end
		return false
	end

	if J.IsFarming(bot) and nMP > 0.38 then
		local nTrees = bot:GetNearbyTrees(math.min(nCastRange + nRadius, 1600))
		if nTrees ~= nil and #nTrees > 0 then
			local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
			if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2 then
				for _, creep in pairs(nNeutralCreeps) do
					if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRoshan(creep)
					and HasTreeNearUnit(nTrees, creep, nRadius - 25)
					then
						local nearby = 0
						for _, other in pairs(nNeutralCreeps) do
							if J.IsValid(other) and GetUnitToUnitDistance(creep, other) <= nRadius then
								nearby = nearby + 1
							end
						end
						if nearby >= 2 or creep:IsAncientCreep() then
							return BOT_ACTION_DESIRE_MODERATE, creep:GetLocation()
						end
					end
				end
			end

			local nLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
			if nLaneCreeps ~= nil and #nLaneCreeps >= 3 then
				for _, creep in pairs(nLaneCreeps) do
					if J.IsValid(creep) and J.CanBeAttacked(creep) and not creep:HasModifier('modifier_fountain_glyph')
					and HasTreeNearUnit(nTrees, creep, nRadius - 25)
					then
						local nearby = 0
						for _, other in pairs(nLaneCreeps) do
							if J.IsValid(other) and GetUnitToUnitDistance(creep, other) <= nRadius then
								nearby = nearby + 1
							end
						end
						if nearby >= 3 then
							return BOT_ACTION_DESIRE_MODERATE, creep:GetLocation()
						end
					end
				end
			end
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot))
	and (bCore or not J.IsThereNonSelfCoreNearby(1200))
	and nMP > 0.45
	then
		local nTrees = bot:GetNearbyTrees(math.min(nCastRange + nRadius, 1600))
		if nTrees ~= nil and #nTrees > 0 then
			local nLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
			if nLaneCreeps ~= nil and #nLaneCreeps >= 3 then
				for _, creep in pairs(nLaneCreeps) do
					if J.IsValid(creep) and J.CanBeAttacked(creep) and not creep:HasModifier('modifier_fountain_glyph')
					and HasTreeNearUnit(nTrees, creep, nRadius - 25)
					then
						local nearby = 0
						for _, other in pairs(nLaneCreeps) do
							if J.IsValid(other) and GetUnitToUnitDistance(creep, other) <= nRadius then
								nearby = nearby + 1
							end
						end
						if nearby >= 3 then
							return BOT_ACTION_DESIRE_MODERATE, creep:GetLocation()
						end
					end
				end
			end
		end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderScurry()
    if not J.CanCastAbility(Scurry)
    or bot:HasModifier('modifier_hoodwink_scurry_active')
    or J.IsRealInvisible(bot)
    then
        return BOT_ACTION_DESIRE_NONE
    end

	if J.IsRetreating(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,600, true, BOT_MODE_NONE)
        local loc = J.GetEscapeLoc()

        if bot:IsFacingLocation(loc, 30)
        then
            if nInRangeAlly ~= nil and nInRangeEnemy
            and ((#nInRangeEnemy > #nInRangeAlly)
                or (J.GetHP(bot) < 0.55 and bot:WasRecentlyDamagedByAnyHero(2)))
            and J.IsValidHero(nInRangeEnemy[1])
            and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
            and not J.IsDisabled(nInRangeEnemy[1])
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            if J.GetHP(bot) < 0.55 and bot:WasRecentlyDamagedByTower(2.5)
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSharpshooter()
    if not J.CanCastAbility(Sharpshooter)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

	local nCastRange = 1600
	local nAttackRange = bot:GetAttackRange()
	local nSpeed = Sharpshooter:GetSpecialValueInt('arrow_speed')
	if nSpeed <= 0 then nSpeed = 2200 end
	local nMaxChargeTime = Sharpshooter:GetSpecialValueFloat('max_charge_time')
	if nMaxChargeTime <= 0 then nMaxChargeTime = 3.0 end
	local nChargeWindup = nMaxChargeTime * 0.5
    local botTarget = J.GetProperTarget(bot)

	if J.IsGoingOnSomeone(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, nCastRange)
        and not J.IsInRange(bot, botTarget, nAttackRange)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			if J.IsDisabled(botTarget)
			or botTarget:IsRooted()
			or botTarget:IsChanneling()
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
			end

			local nDelay = (GetUnitToUnitDistance(bot, botTarget) / nSpeed) + nChargeWindup
			local stability = botTarget:GetMovementDirectionStability()
			if stability >= 0.95
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetExtrapolatedLocation(nDelay)
			elseif botTarget:GetCurrentMovementSpeed() <= 320
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
			end
		end
	end

	if J.IsDefending(bot)
	then
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		for _, enemyHero in pairs(nInRangeEnemy)
        do
			if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and J.IsInRange(bot, enemyHero, nCastRange)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
			then
                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
		end
	end

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderSharpshooterRelease()
    if not bot:HasModifier('modifier_hoodwink_sharpshooter_windup')
    or SharpshooterRelease == nil
    or SharpshooterRelease:IsNull()
    or SharpshooterRelease:IsHidden()
    or not J.CanCastAbility(SharpshooterRelease)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nMaxChargeTime = 3.0
    local nMaxDamage = 550
    local nArrowRange = 3000
    local nArrowWidth = 125
    if Sharpshooter ~= nil and not Sharpshooter:IsNull()
    then
        local fMaxCharge = Sharpshooter:GetSpecialValueFloat('max_charge_time')
        if fMaxCharge ~= nil and fMaxCharge > 0 then nMaxChargeTime = fMaxCharge end
        local fMaxDmg = Sharpshooter:GetSpecialValueInt('max_damage')
        if fMaxDmg ~= nil and fMaxDmg > 0 then nMaxDamage = fMaxDmg end
        local fRange = Sharpshooter:GetSpecialValueInt('arrow_range')
        if fRange ~= nil and fRange > 0 then nArrowRange = fRange end
        local fWidth = Sharpshooter:GetSpecialValueInt('arrow_width')
        if fWidth ~= nil and fWidth > 0 then nArrowWidth = fWidth end
    end

    local fChargeElapsed = DotaTime() - SharpshooterCastTime
    if fChargeElapsed >= nMaxChargeTime
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if fChargeElapsed > 0.25
    then
        local fChargeRatio = math.min(1.0, fChargeElapsed / nMaxChargeTime)
        local nCurrentDamage = nMaxDamage * fChargeRatio
        local vStart = bot:GetLocation()
        local vEnd = J.GetFaceTowardDistanceLocation(bot, nArrowRange)
        local nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)

        for _, enemyHero in pairs(nEnemyHeroes)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnNonMagicImmune(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                local tResult = PointToLineDistance(vStart, vEnd, enemyHero:GetLocation())
                if tResult ~= nil
                and tResult.within
                and tResult.distance <= nArrowWidth
                and J.CanKillTarget(enemyHero, nCurrentDamage, DAMAGE_TYPE_MAGICAL)
                then
                    return BOT_ACTION_DESIRE_HIGH
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderHuntersBoomerang()
    if (HuntersBoomerang == nil or HuntersBoomerang:IsNull() or not HuntersBoomerang:IsTrained())
    or not J.CanCastAbility(HuntersBoomerang)
    then
        return BOT_ACTION_DESIRE_NONE, nil
    end

    local nCastRange = J.GetProperCastRange(false, bot, HuntersBoomerang:GetCastRange())
    local nRadius = HuntersBoomerang:GetSpecialValueInt('radius')
    local nCastPoint = HuntersBoomerang:GetCastPoint()

    if J.IsInTeamFight(bot, 1200)
    then
        local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

        if nLocationAoE.count >= 2
        then
            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidHero(enemyHero)
                and J.CanCastOnNonMagicImmune(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
                and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
                and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and GetUnitToLocationDistance(enemyHero, nLocationAoE.targetloc) <= nRadius
                then
                    return BOT_ACTION_DESIRE_HIGH, enemyHero
                end
            end
        end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderDecoy()
    if (Decoy == nil or Decoy:IsNull() or not Decoy:IsTrained())
    or not J.CanCastAbility(Decoy)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    local nEnemyTowers = bot:GetNearbyTowers(900, true)
    local nEnemyHeroes = J.GetNearbyHeroes(bot,900, true, BOT_MODE_NONE)
    local botTarget = J.GetProperTarget(bot)

	if	bot:DistanceFromFountain() > 600
    and nEnemyTowers ~= nil and #nEnemyTowers == 0
    and not bot:HasModifier('modifier_item_dustofappearance')
    and not bot:HasModifier('modifier_slardar_amplify_damage')
    and not bot:HasModifier('modifier_item_glimmer_cape')
    and not bot:IsInvulnerable()
    and not bot:IsMagicImmune()
	then
		if bot:IsRooted()
        or J.IsStunProjectileIncoming(bot, bot:GetAttackRange())
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		if (J.IsRetreating(bot)
		    and bot:GetActiveModeDesire() >= BOT_MODE_DESIRE_HIGH
		    and not bot:HasModifier('modifier_fountain_aura'))
		or (botTarget == nil
			and nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
			and J.GetHP(bot) < 0.33 + ( 0.09 * #nEnemyHeroes ))
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    return BOT_ACTION_DESIRE_NONE
end

return X