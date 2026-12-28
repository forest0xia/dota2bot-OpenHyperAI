local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
						['t25'] = {10, 0},
						['t20'] = {10, 0},
						['t15'] = {0, 10},
						['t10'] = {10, 0},
}

local tAllAbilityBuildList = {
						{1,2,1,3,1,6,1,2,2,2,6,3,3,3,6},--pos3 (Axes + Razorback + Raptors)
						{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos1/2 (Axes + Razorback + Raptors)
						{1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos4/5 (Support: Axes + Razorback utility first)
}

local nAbilityBuildList
if sRole == 'pos_1' or sRole == 'pos_2' then
	nAbilityBuildList = tAllAbilityBuildList[2]
elseif sRole == 'pos_4' or sRole == 'pos_5' then
	nAbilityBuildList = tAllAbilityBuildList[3]
else
	nAbilityBuildList = tAllAbilityBuildList[1]
end

local nTalentBuildList = J.Skill.GetTalentBuild( tTalentTreeList )

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_magic_wand",
	"item_bracer",
	"item_phase_boots",
	"item_echo_sabre",
	"item_black_king_bar",--
	"item_harpoon",--
	"item_blink",
	"item_assault",--
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_travel_boots",
	"item_overwhelming_blink",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_abyssal_blade",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_double_branches",
	"item_tango",
	"item_faerie_fire",
	"item_bottle",
	"item_magic_wand",
	"item_bracer",
	"item_phase_boots",
	"item_helm_of_the_dominator",
	"item_black_king_bar",--
	"item_blink",
	"item_ultimate_scepter",
	"item_aghanims_shard",
	"item_assault",--
	"item_travel_boots",
	"item_overwhelming_blink",--
	"item_refresher",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_abyssal_blade",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_double_branches",
	"item_quelling_blade",
	"item_magic_wand",
	"item_bracer",
	"item_phase_boots",
	"item_helm_of_the_dominator",
	"item_black_king_bar",--
	"item_blink",
	"item_ultimate_scepter",
	"item_aghanims_shard",
	"item_ristuls_devotion",--
	"item_assault",--
	"item_travel_boots",
	"item_overwhelming_blink",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_refresher",--
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_magic_wand",
	"item_arcane_boots",
	"item_mekansm",
	"item_ultimate_scepter",
	"item_blink",
	"item_guardian_greaves",--
	"item_aghanims_shard",
	"item_vladmir",--
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_overwhelming_blink",--
	"item_shivas_guard",--
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_blood_grenade",
	"item_magic_wand",
	"item_tranquil_boots",--
	"item_glimmer_cape",--
	"item_pavise",
	"item_ultimate_scepter",
	"item_solar_crest",--
	"item_pipe",--
	"item_blink",
	"item_aghanims_shard",
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_lotus_orb",--
	"item_overwhelming_blink",--
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_black_king_bar",
	"item_bottle",

	"item_black_king_bar",
	"item_quelling_blade",

	"item_black_king_bar",
	"item_magic_wand",

	"item_blink",
	"item_quelling_blade",

	"item_blink",
	"item_magic_wand",

	"item_blink",
	"item_bracer",

	"item_ultimate_scepter",
	"item_bracer",

	"item_assault",
	"item_bracer",

	"item_assault",
	"item_magic_wand",

	"item_ristuls_devotion",
	"item_helm_of_the_dominator",

	"item_assault",
	"item_helm_of_the_dominator",

	"item_abyssal_blade",
	"item_helm_of_the_dominator",

	"item_travel_boots",
	"item_phase_boots",

	"item_pipe",
	"item_magic_wand",

	"item_guardian_greaves",
	"item_blood_grenade",

	"item_vladmir",
	"item_blood_grenade",

	"item_glimmer_cape",
	"item_blood_grenade",

	"item_solar_crest",
	"item_blood_grenade",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

local function IsBoarUnit(hUnit)
	if not J.IsValid(hUnit) then return false end
	local sUnitName = hUnit:GetUnitName()
	if sUnitName == nil then return false end
	return string.find(sUnitName, 'beastmaster_boar') ~= nil
		or string.find(sUnitName, 'beastmaster_greater_boar') ~= nil
		or string.find(sUnitName, 'razorback') ~= nil
end

local function IsUnitTargetedByEnemyTower(hUnit)
	for _, bldg in pairs(GetUnitList(UNIT_LIST_ENEMY_BUILDINGS) or {}) do
		if J.IsValid(bldg)
		and bldg:IsTower()
		and bldg:GetAttackTarget() == hUnit
		then
			return true
		end
	end
	return false
end

local function IsLocationNearEnemyTower(vLoc, nRadius)
	for _, bldg in pairs(GetUnitList(UNIT_LIST_ENEMY_BUILDINGS) or {}) do
		if J.IsValid(bldg)
		and bldg:IsTower()
		and GetUnitToLocationDistance(bldg, vLoc) <= nRadius
		then
			return true
		end
	end
	return false
end

function X.MinionThink(hMinionUnit)
	if not J.IsValid(hMinionUnit) then return end

	if bot ~= nil and not bot:IsNull() and IsBoarUnit(hMinionUnit) then
		if hMinionUnit._bmLastThinkTime ~= nil and DotaTime() - hMinionUnit._bmLastThinkTime < 0.25 then
			return
		end
		hMinionUnit._bmLastThinkTime = DotaTime()

		-- Pull Boar back when under enemy tower fire or critically low HP
		if J.GetHP(hMinionUnit) < 0.25 or IsUnitTargetedByEnemyTower(hMinionUnit) then
			hMinionUnit:Action_MoveToLocation(J.GetTeamFountain())
			return
		end

		if J.IsLaning(bot) and bot:IsAlive() then
			local bSupYieldLane = (not J.IsCore(bot)) and J.IsThereNonSelfCoreNearby(1200)
			local nBoarDmg = hMinionUnit:GetAttackDamage()

			-- Secure low-HP lane creeps when not yielding to an allied core
			if not bSupYieldLane then
				local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(900, true)
				if nEnemyLaneCreeps ~= nil then
					local bestCreep = nil
					local lowestHP = 99999
					for _, creep in pairs(nEnemyLaneCreeps) do
						if J.IsValid(creep)
						and not creep:HasModifier('modifier_fountain_glyph')
						and not IsLocationNearEnemyTower(creep:GetLocation(), 750)
						and creep:GetHealth() <= nBoarDmg * 1.6
						and creep:GetHealth() < lowestHP
						then
							lowestHP = creep:GetHealth()
							bestCreep = creep
						end
					end
					if bestCreep ~= nil then
						hMinionUnit:Action_AttackUnit(bestCreep, false)
						return
					end
				end
			end

			-- Harass enemy laners with Boar slow when safe from enemy tower
			local nEnemyLaneHeroes = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
			if nEnemyLaneHeroes ~= nil then
				for _, enemyHero in pairs(nEnemyLaneHeroes) do
					if J.IsValidHero(enemyHero)
					and not J.IsSuspiciousIllusion(enemyHero)
					and not IsLocationNearEnemyTower(enemyHero:GetLocation(), 750)
					then
						hMinionUnit:Action_AttackUnit(enemyHero, false)
						return
					end
				end
			end
		end

		if J.IsFarming(bot) and bot:IsAlive() then
			local hBotAttackTarget = bot:GetAttackTarget()
			if J.IsValid(hBotAttackTarget)
			and hBotAttackTarget:IsCreep()
			and GetUnitToUnitDistance(hMinionUnit, hBotAttackTarget) <= 900
			then
				hMinionUnit:Action_AttackUnit(hBotAttackTarget, false)
				return
			end

			local bestCreep = nil
			local lowestHP = 99999
			local nNeutralCreeps = bot:GetNearbyNeutralCreeps(800)
			if nNeutralCreeps ~= nil then
				for _, creep in pairs(nNeutralCreeps) do
					if J.IsValid(creep) and creep:GetHealth() < lowestHP then
						lowestHP = creep:GetHealth()
						bestCreep = creep
					end
				end
			end
			if bestCreep == nil then
				local nLaneCreeps = bot:GetNearbyLaneCreeps(800, true)
				if nLaneCreeps ~= nil then
					for _, creep in pairs(nLaneCreeps) do
						if J.IsValid(creep) and creep:GetHealth() < lowestHP then
							lowestHP = creep:GetHealth()
							bestCreep = creep
						end
					end
				end
			end
			if bestCreep ~= nil then
				hMinionUnit:Action_AttackUnit(bestCreep, false)
				return
			end
		end
	end

	Minion.MinionThink(hMinionUnit)
end

-- Ability handles initialized at load time; re-fetched each tick in SkillsComplement for Aghs safety
local WildAxes          = bot:GetAbilityByName('beastmaster_wild_axes')
-- 7.42: Boar -> beastmaster_summon_razorback, Hawk -> beastmaster_summon_raptor, Scepter -> beastmaster_summon_thunderhide
local CallOfTheWildBoar = bot:GetAbilityByName('beastmaster_summon_razorback')
                          or (sAbilityList[2] and bot:GetAbilityByName(sAbilityList[2]))
local CallOfTheWildHawk = bot:GetAbilityByName('beastmaster_summon_raptor')
                          or (sAbilityList[3] and bot:GetAbilityByName(sAbilityList[3]))
local SummonThunderhide = bot:GetAbilityByName('beastmaster_summon_thunderhide')
local PrimalRoar        = bot:GetAbilityByName('beastmaster_primal_roar')

local WildAxesDesire, WildAxesLocation
local CallOfTheWildBoarDesire
local CallOfTheWildHawkDesire
local SummonThunderhideDesire
local PrimalRoarDesire, PrimalRoarTarget
local InnerBeastDesire
local BlackKingBar

local Blink
local BlinkLocation

local BlinkRoarDesire, BlinkRoarTarget
local botTarget

-- Cached per-tick variables
local botHP
local nAllyHeroes
local nEnemyHeroes

local CanDoBlinkRoar, HasBlink, CanBKB

if bot.shouldBlink == nil then bot.shouldBlink = false end

function X.SkillsComplement()
	if J.CanNotUseAbility(bot)
    then
        return
    end

    -- Re-fetch ability handles each tick for safety against Aghs upgrades
    WildAxes = bot:GetAbilityByName('beastmaster_wild_axes')
    CallOfTheWildBoar = bot:GetAbilityByName('beastmaster_summon_razorback')
                        or (sAbilityList[2] and bot:GetAbilityByName(sAbilityList[2]))
    CallOfTheWildHawk = bot:GetAbilityByName('beastmaster_summon_raptor')
                        or (sAbilityList[3] and bot:GetAbilityByName(sAbilityList[3]))
    SummonThunderhide = bot:GetAbilityByName('beastmaster_summon_thunderhide')
    PrimalRoar = bot:GetAbilityByName('beastmaster_primal_roar')

    -- Cache per-tick variables
    botTarget = J.GetProperTarget(bot)
    botHP = J.GetHP(bot)
    nAllyHeroes = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE)
    nEnemyHeroes = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)

    BlinkRoarDesire, BlinkRoarTarget = X.ConsiderBlinkRoar()
    if BlinkRoarDesire > 0
    then
        bot:Action_ClearActions(false)

        if CanBKB()
        then
            bot:ActionQueue_UseAbility(BlackKingBar)
            bot:ActionQueue_Delay(0.1)
        end

        bot:ActionQueue_UseAbilityOnLocation(Blink, BlinkLocation)
        bot:ActionQueue_Delay(0.1)
        bot:ActionQueue_UseAbilityOnEntity(PrimalRoar, BlinkRoarTarget)
        return
    end

    PrimalRoarDesire, PrimalRoarTarget = X.ConsiderPrimalRoar()
    if PrimalRoarDesire > 0
    then
        bot:Action_UseAbilityOnEntity(PrimalRoar, PrimalRoarTarget)
        return
    end

    CallOfTheWildBoarDesire = X.ConsiderCallOfTheWildBoar()
    if CallOfTheWildBoarDesire > 0
    then
        bot:Action_UseAbility(CallOfTheWildBoar)
        return
    end

    CallOfTheWildHawkDesire = X.ConsiderCallOfTheWildHawk()
    if CallOfTheWildHawkDesire > 0
    then
        bot:Action_UseAbility(CallOfTheWildHawk)
        return
    end

    SummonThunderhideDesire = X.ConsiderSummonThunderhide()
    if SummonThunderhideDesire > 0
    then
        bot:Action_UseAbility(SummonThunderhide)
        return
    end

    -- Inner Beast is now innate (passive) as of 7.41, no longer castable
    -- InnerBeastDesire = X.ConsiderInnerBeast()
    -- if InnerBeastDesire > 0
    -- then
    --     bot:Action_UseAbility(InnerBeast)
    --     return
    -- end

    WildAxesDesire, WildAxesLocation = X.ConsiderWildAxes()
    if WildAxesDesire > 0
    then
        bot:Action_UseAbilityOnLocation(WildAxes, WildAxesLocation)
        return
    end
end

-- Inner Beast is now innate (passive) as of 7.41, no longer castable
function X.ConsiderInnerBeast()
    return BOT_ACTION_DESIRE_NONE, 0
end

-- Helper: check if a target has aegis or WK reincarnation (not worth ulting)
local function HasAegisOrReincarnation(unit)
    if J.IsHaveAegis(unit) then return true end
    if unit:HasModifier('modifier_skeleton_king_reincarnation') then return true end
    return false
end

function X.ConsiderWildAxes()
    if not J.CanCastAbility(WildAxes)
    then
        return BOT_ACTION_DESIRE_NONE, 0
    end

    local nCastRange = WildAxes:GetCastRange()
    local nCastPoint = WildAxes:GetCastPoint()
    local nManaCost = WildAxes:GetManaCost()
    local nMana = bot:GetMana() / bot:GetMaxMana()
    local nRadius = WildAxes:GetSpecialValueInt('radius')
    local nDamage = WildAxes:GetSpecialValueInt('axe_damage')

    local nEnemyHeroesLocal = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
    for _, enemyHero in pairs(nEnemyHeroesLocal)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnNonMagicImmune(enemyHero)
        and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
        and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
        and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
        and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
        then
            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nCastPoint)
        end
    end

    if J.IsInTeamFight(bot, nCastRange)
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
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1000, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                -- Offset target location away from bot for better axe coverage
                local vTargetLoc = J.VectorAway(botTarget:GetLocation(), bot:GetLocation(), 350)
                return BOT_ACTION_DESIRE_HIGH, vTargetLoc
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
        and J.IsInRange(bot, nInRangeEnemy[1], 600)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (botHP < 0.57 and bot:WasRecentlyDamagedByAnyHero(2.7)))
            then
                return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetExtrapolatedLocation(nCastPoint)
            end
        end
    end

    if (J.IsPushing(bot) or J.IsDefending(bot))
	then
        -- Mana reservation: don't waste mana on wave clear if low
        if J.GetManaAfter(nManaCost) < 0.3
        then
            return BOT_ACTION_DESIRE_NONE, 0
        end

		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, nCastPoint, 0)

        if nLocationAoE.count >= 3
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end
	end

    if J.IsFarming(bot)
    then
        -- Mana reservation: keep enough mana for combat abilities
        if J.GetManaAfter(nManaCost) < 0.3
        then
            return BOT_ACTION_DESIRE_NONE, 0
        end

        local nEnemyLanecreeps = bot:GetNearbyLaneCreeps(800, true)
        local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), 800, nRadius, 0, 0)

        if nEnemyLanecreeps ~= nil and #nEnemyLanecreeps >= 2
        and nLocationAoE ~= nil and nLocationAoE.count >= 2
        then
            return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
        end

        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(700)
        if nNeutralCreeps ~= nil and nMana > 0.27
        then
            if #nNeutralCreeps >= 2 and nLocationAoE ~= nil and nLocationAoE.count >= 2
            then
                return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
            end

            if #nNeutralCreeps >= 1
            and J.IsValid(nNeutralCreeps[1])
            and nNeutralCreeps[1]:IsAncientCreep()
            then
                return BOT_ACTION_DESIRE_HIGH, nNeutralCreeps[1]:GetLocation()
            end
        end
    end

    if J.IsLaning(bot)
    then
        local bSupYieldLane = (not J.IsCore(bot)) and J.IsThereNonSelfCoreNearby(1200)
        if not bSupYieldLane
        then
            -- Mana reservation: keep mana for harassment and fights
            if J.GetManaAfter(nManaCost) < 0.3
            then
                return BOT_ACTION_DESIRE_NONE, 0
            end

            local nSearchRange = math.min(nCastRange, 1600)
            local canKill = 0
            local creepList = {}
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nSearchRange, true)
            local nInRangeEnemy = J.GetNearbyHeroes(bot, nSearchRange, true, BOT_MODE_NONE)

            if nEnemyLaneCreeps ~= nil then
                for _, creep in pairs(nEnemyLaneCreeps)
                do
                    if J.IsValid(creep)
                    and not creep:HasModifier('modifier_fountain_glyph')
                    then
                        -- Secure single killable ranged or siege creep
                        if nMana >= 0.35
                        and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
                        and J.CanKillTarget(creep, nDamage, DAMAGE_TYPE_MAGICAL)
                        then
                            return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
                        end

                        if creep:GetHealth() <= nDamage
                        then
                            canKill = canKill + 1
                            table.insert(creepList, creep)
                        end
                    end
                end
            end

            if canKill >= 2
            and J.GetMP(bot) > 0.25
            and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
            then
                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(creepList)
            end

            -- Harass enemy hero together with lane creep when mana is healthy
            if nMana >= 0.35
            and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
            and nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 1
            then
                for _, enemyHero in pairs(nInRangeEnemy) do
                    if J.IsValidHero(enemyHero)
                    and J.CanCastOnNonMagicImmune(enemyHero)
                    and not J.IsSuspiciousIllusion(enemyHero)
                    then
                        for _, creep in pairs(nEnemyLaneCreeps) do
                            if J.IsValid(creep)
                            and GetUnitToUnitDistance(enemyHero, creep) <= nRadius + 150
                            then
                                return BOT_ACTION_DESIRE_HIGH, enemyHero:GetExtrapolatedLocation(nCastPoint)
                            end
                        end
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

    return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderCallOfTheWildBoar()
	if not J.CanCastAbility(CallOfTheWildBoar)
    then
		return BOT_ACTION_DESIRE_NONE
	end

    local nAttackRange = bot:GetAttackRange()

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)
        local nInRangeEnemy = J.GetNearbyHeroes(bot,800, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 800)
        and nInRangeAlly ~= nil and nInRangeEnemy
        and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsLaning(bot)
    and J.GetMP(bot) >= 0.40
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1000, true)
        local nInRangeEnemy = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)
        if (nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 1)
        or (nInRangeEnemy ~= nil and #nInRangeEnemy >= 1)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

	if (J.IsPushing(bot) or J.IsDefending(bot))
	then
        if J.IsAttacking(bot)
        then
            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(700, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
            then
                return BOT_ACTION_DESIRE_HIGH
            end

            local nEnemyTowers = bot:GetNearbyTowers(700, true)
            if nEnemyTowers ~= nil and #nEnemyTowers > 0
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
	end

    if J.IsFarming(bot)
    and J.GetMP(bot) > 0.33
    then
        local nNeutralCreeps = bot:GetNearbyNeutralCreeps(700)
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(700, true)

        if nNeutralCreeps ~= nil
            and (#nNeutralCreeps >= 2
                or (#nNeutralCreeps >= 1 and J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep()))
        then
            return BOT_ACTION_DESIRE_HIGH
        end

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 2
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

    if J.IsDoingTormentor(bot)
	then
		if J.IsTormentor(botTarget)
        and J.IsInRange(bot, botTarget, 400)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderCallOfTheWildHawk()
    if not J.CanCastAbility(CallOfTheWildHawk)
    then
		return BOT_ACTION_DESIRE_NONE
	end

    if J.IsInTeamFight(bot, 1200)
    then
        local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 500, 500, 0, 0)

        if nLocationAoE.count >= 2
        then
            local realEnemyCount = J.GetEnemiesNearLoc(nLocationAoE.targetloc, 500)
            if realEnemyCount ~= nil and #realEnemyCount >= 2
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsGoingOnSomeone(bot)
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
        and J.CanCastOnNonMagicImmune(botTarget)
        and J.IsInRange(bot, botTarget, 450)
        and not J.IsSuspiciousIllusion(botTarget)
        and not J.IsDisabled(botTarget)
        and not J.IsTaunted(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 800, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
            and #nInRangeAlly >= #nTargetInRangeAlly
            then
                return BOT_ACTION_DESIRE_HIGH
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
        and J.IsInRange(bot, nInRangeEnemy[1], 450)
        and J.IsRunning(nInRangeEnemy[1])
        and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
        and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
        then
            local nTargetInRangeAlly = J.GetNearbyHeroes(nInRangeEnemy[1], 800, false, BOT_MODE_NONE)

            if nTargetInRangeAlly ~= nil
            and ((#nTargetInRangeAlly > #nInRangeAlly)
                or (botHP < 0.57 and bot:WasRecentlyDamagedByAnyHero(2.7)))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

	return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderSummonThunderhide()
    if not J.CanCastAbility(SummonThunderhide)
    then
        return BOT_ACTION_DESIRE_NONE
    end

    if J.IsGoingOnSomeone(bot)
    then
        if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, 900)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    if J.IsInTeamFight(bot, 1200)
    or ((J.IsPushing(bot) or J.IsDefending(bot) or J.IsFarming(bot)) and J.IsAttacking(bot))
    then
        return BOT_ACTION_DESIRE_HIGH
    end

    if J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)
    then
        if (J.IsRoshan(botTarget) or J.IsTormentor(botTarget))
        and J.IsInRange(bot, botTarget, 500)
        and J.IsAttacking(bot)
        then
            return BOT_ACTION_DESIRE_HIGH
        end
    end

    return BOT_ACTION_DESIRE_NONE
end

function X.ConsiderPrimalRoar()
	if not J.CanCastAbility(PrimalRoar)
    then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, PrimalRoar:GetCastRange())
    local nDuration = PrimalRoar:GetSpecialValueInt('duration')
    local nDamage = PrimalRoar:GetSpecialValueInt('damage')

    local nEnemyHeroesLocal = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

    -- HIGH PRIORITY: Cancel enemy TPs with Roar
    for _, enemyHero in pairs(nEnemyHeroesLocal)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and enemyHero:HasModifier('modifier_teleporting')
        then
            local fModifierTime = J.GetModifierTime(enemyHero, 'modifier_teleporting')
            if fModifierTime > 0
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

    -- Interrupt enemy ultimates and kill fleeing targets
    for _, enemyHero in pairs(nEnemyHeroesLocal)
    do
        if J.IsValidHero(enemyHero)
        and J.CanCastOnMagicImmune(enemyHero)
        and J.CanCastOnTargetAdvanced(enemyHero)
        and not J.IsSuspiciousIllusion(enemyHero)
        and not enemyHero:HasModifier("modifier_stunned")
        then
            if J.IsCastingUltimateAbility(enemyHero)
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end

            if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
            and J.IsRunning(enemyHero)
            and bot:IsFacingLocation(enemyHero:GetLocation(), 30)
            and not enemyHero:IsFacingLocation(bot:GetLocation(), 30)
            and not J.CanCastAbility(WildAxes)
            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
            and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

    -- Teamfight: pick the enemy that threatens us most instead of just strongest
	if J.IsInTeamFight(bot, 1200)
	then
        local bestTarget = nil
        local highestThreat = 0

        for _, enemyHero in pairs(nEnemyHeroesLocal)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and J.GetHP(enemyHero) > 0.5
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not J.IsTaunted(enemyHero)
            and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
            and not enemyHero:HasModifier('modifier_legion_commander_duel')
            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
            and not enemyHero:HasModifier("modifier_stunned")
            then
                local threat = enemyHero:GetEstimatedDamageToTarget(true, bot, 5, DAMAGE_TYPE_ALL)

                -- Deprioritize aegis/reincarnation targets if there are others
                if HasAegisOrReincarnation(enemyHero) then
                    threat = threat * 0.3
                end

                if threat > highestThreat then
                    highestThreat = threat
                    bestTarget = enemyHero
                end
            end
        end

        -- Fallback to GetStrongestUnit if no threat-based target found
        if bestTarget == nil then
            local strongestTarget = J.GetStrongestUnit(nCastRange, bot, true, false, nDuration)
            if strongestTarget == nil then
                strongestTarget = J.GetStrongestUnit(1199, bot, true, true, nDuration)
            end

            if J.IsValidTarget(strongestTarget)
            and J.CanCastOnMagicImmune(strongestTarget)
            and J.CanCastOnTargetAdvanced(strongestTarget)
            and J.GetHP(strongestTarget) > 0.5
            and not J.IsSuspiciousIllusion(strongestTarget)
            and not J.IsDisabled(strongestTarget)
            and not J.IsTaunted(strongestTarget)
            and not strongestTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not strongestTarget:HasModifier('modifier_enigma_black_hole_pull')
            and not strongestTarget:HasModifier('modifier_legion_commander_duel')
            and not strongestTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            and not strongestTarget:HasModifier("modifier_stunned")
            then
                bestTarget = strongestTarget
            end
        end

        if bestTarget ~= nil then
            return BOT_ACTION_DESIRE_HIGH, bestTarget
        end
	end

    if J.IsGoingOnSomeone(bot)
    and not CanDoBlinkRoar()
	then
        local nInRangeAlly = J.GetNearbyHeroes(bot,800, false, BOT_MODE_NONE)

        if nInRangeAlly ~= nil and (botHP > 0.35 or #nInRangeAlly >= 2)
        then
            local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

            -- Prefer targets without aegis/reincarnation
            local bestTarget = nil
            local bestTargetHasAegis = true

            for _, enemyHero in pairs(nInRangeEnemy)
            do
                if J.IsValidTarget(enemyHero)
                and J.CanCastOnMagicImmune(enemyHero)
                and J.CanCastOnTargetAdvanced(enemyHero)
                and not J.IsSuspiciousIllusion(enemyHero)
                and not J.IsDisabled(enemyHero)
                and not J.IsTaunted(enemyHero)
                and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
                and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
                and not enemyHero:HasModifier('modifier_enigma_black_hole_pull')
                and not enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
                and not enemyHero:HasModifier('modifier_legion_commander_duel')
                and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
                and not enemyHero:HasModifier("modifier_stunned")
                then
                    local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 800, false, BOT_MODE_NONE)

                    if nTargetInRangeAlly ~= nil
                    and #nInRangeAlly >= #nTargetInRangeAlly
                    and ((J.GetHP(enemyHero) < 0.5 and #nInRangeAlly == 1) or (J.GetHP(enemyHero) > 0.5 and #nInRangeAlly > #nTargetInRangeAlly))
                    then
                        local thisHasAegis = HasAegisOrReincarnation(enemyHero)
                        -- Pick non-aegis target over aegis target; otherwise pick first valid
                        if bestTarget == nil or (bestTargetHasAegis and not thisHasAegis) then
                            bestTarget = enemyHero
                            bestTargetHasAegis = thisHasAegis
                        end
                    end
                end
            end

            if bestTarget ~= nil then
                return BOT_ACTION_DESIRE_HIGH, bestTarget
            end
        end
	end

    -- Defensive peel when retreating at low HP with a chasing enemy in range
    if J.IsRetreating(bot)
    and botHP < 0.35
    then
        for _, enemyHero in pairs(nEnemyHeroesLocal)
        do
            if J.IsValidHero(enemyHero)
            and J.CanCastOnMagicImmune(enemyHero)
            and J.CanCastOnTargetAdvanced(enemyHero)
            and not J.IsSuspiciousIllusion(enemyHero)
            and not J.IsDisabled(enemyHero)
            and not enemyHero:HasModifier("modifier_stunned")
            and (enemyHero:IsFacingLocation(bot:GetLocation(), 45) or J.IsChasingTarget(enemyHero, bot))
            then
                return BOT_ACTION_DESIRE_HIGH, enemyHero
            end
        end
    end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderBlinkRoar()
    if CanDoBlinkRoar()
    and (botHP > 0.45 or CanBKB() or bot:IsMagicImmune())
    then
        local nDuration = (PrimalRoar ~= nil and not PrimalRoar:IsNull() and PrimalRoar:GetSpecialValueInt('duration') or 0)

        if J.IsGoingOnSomeone(bot)
        then
            local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
            local strongestTarget = J.GetStrongestUnit(1199, bot, true, false, nDuration)

            if strongestTarget == nil
            then
                strongestTarget = J.GetStrongestUnit(1199, bot, true, true, nDuration)
            end

            if J.IsValidTarget(strongestTarget)
            and J.CanCastOnMagicImmune(strongestTarget)
            and J.CanCastOnTargetAdvanced(strongestTarget)
            and J.IsInRange(bot, strongestTarget, 1199)
            and J.GetHP(strongestTarget) > 0.5
            and not J.IsSuspiciousIllusion(strongestTarget)
            and not J.IsDisabled(strongestTarget)
            and not J.IsTaunted(strongestTarget)
            and not strongestTarget:HasModifier('modifier_abaddon_borrowed_time')
            and not strongestTarget:HasModifier('modifier_dazzle_shallow_grave')
            and not strongestTarget:HasModifier('modifier_enigma_black_hole_pull')
            and not strongestTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
            and not strongestTarget:HasModifier('modifier_legion_commander_duel')
            and not strongestTarget:HasModifier('modifier_necrolyte_reapers_scythe')
            and not strongestTarget:HasModifier("modifier_stunned")
            then
                local nTargetInRangeAlly = J.GetNearbyHeroes(strongestTarget, 1200, false, BOT_MODE_NONE)
                local nInRangeEnemy = J.GetEnemiesNearLoc(strongestTarget:GetLocation(), 1200)

                local bUnderEnemyTower = IsLocationNearEnemyTower(strongestTarget:GetLocation(), 800)
                if bUnderEnemyTower
                and botHP < 0.70
                and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
                and #nInRangeAlly + 1 < #nInRangeEnemy
                then
                    bot.shouldBlink = false
                    return BOT_ACTION_DESIRE_NONE, nil
                end

                if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
                and #nInRangeAlly >= #nTargetInRangeAlly
                then
                    bot.shouldBlink = true
                    BlinkLocation = strongestTarget:GetLocation()
                    return BOT_ACTION_DESIRE_HIGH, strongestTarget
                end
            end
        end
    end

    bot.shouldBlink = false
    return BOT_ACTION_DESIRE_NONE, nil
end

CanDoBlinkRoar = function()
    if J.CanCastAbility(PrimalRoar)
    and HasBlink()
    then
        local nManaCost = PrimalRoar:GetManaCost()

        if bot:GetMana() >= nManaCost
        then
            return true
        end
    end

    return false
end

HasBlink = function()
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

CanBKB = function()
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
    and bot:GetMana() >= 75
	then
        BlackKingBar = bkb
        return true
	end

    return false
end

return X
