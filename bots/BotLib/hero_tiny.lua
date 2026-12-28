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
						['t20'] = {0, 10},
						['t15'] = {0, 10},
						['t10'] = {10, 0},
                    },
                    {--pos2, pos3
                        ['t25'] = {10, 0},
                        ['t20'] = {0, 10},
                        ['t15'] = {10, 0},
                        ['t10'] = {10, 0},
                    },
                    {--pos4, pos5
                        ['t25'] = {10, 0},
                        ['t20'] = {0, 10},
                        ['t15'] = {10, 0},
                        ['t10'] = {0, 10},
                    },
}

local tAllAbilityBuildList = {
						{3,1,3,2,3,6,3,1,1,1,6,2,2,2,6},--pos1
                        {3,1,1,2,1,6,1,2,2,2,6,3,3,3,6},--pos2, pos3
                        {1,2,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos4, pos5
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
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[3])
else
    nAbilityBuildList   = tAllAbilityBuildList[2]
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[2])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
    "item_tango",
    "item_quelling_blade",
    "item_slippers",
    "item_circlet",
    "item_double_branches",

    "item_wraith_band",
    "item_magic_wand",
    "item_power_treads",
    "item_echo_sabre",
    "item_blink",
    "item_aghanims_shard",
    "item_harpoon",--
    "item_black_king_bar",--
    "item_greater_crit",--
    "item_satanic",--
    "item_moon_shard",
    "item_swift_blink",--
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = {
    "item_tango",
    "item_double_branches",
    "item_faerie_fire",
    "item_quelling_blade",

    "item_bottle",
    "item_power_treads",
    "item_magic_wand",
    "item_blink",
    "item_echo_sabre",
    "item_aghanims_shard",
    "item_harpoon",--
    "item_black_king_bar",--
    "item_greater_crit",--
    "item_assault",--
    "item_moon_shard",
    "item_swift_blink",--
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_3'] = {
    "item_tango",
    "item_quelling_blade",
    "item_double_branches",

    "item_magic_wand",
    "item_power_treads",
    "item_blink",
    "item_echo_sabre",
    "item_aghanims_shard",
    "item_harpoon",--
    "item_black_king_bar",--
    "item_heart",--
    "item_assault",--
    "item_overwhelming_blink",--
    "item_travel_boots_2",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_4'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",

    "item_magic_wand",
    "item_arcane_boots",
    "item_blink",
    "item_force_staff",--
    "item_aghanims_shard",
    "item_glimmer_cape",--
    "item_mekansm",
    "item_guardian_greaves",--
    "item_black_king_bar",--
    "item_overwhelming_blink",--
    "item_sheepstick",--
    "item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_5'] = {
    "item_tango",
    "item_blood_grenade",
    "item_double_branches",

    "item_magic_wand",
    "item_tranquil_boots",
    "item_glimmer_cape",--
    "item_ancient_janggo",
    "item_force_staff",--
    "item_boots_of_bearing",--
    "item_aghanims_shard",
    "item_solar_crest",--
    "item_blink",
    "item_lotus_orb",--
    "item_overwhelming_blink",--
    "item_ultimate_scepter_2",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
    "item_harpoon",
    "item_quelling_blade",

    "item_black_king_bar",
    "item_wraith_band",

    "item_black_king_bar",
    "item_bottle",

    "item_greater_crit",
    "item_magic_wand",

    "item_heart",
    "item_magic_wand",

    "item_glimmer_cape",
    "item_magic_wand",

    "item_travel_boots_2",
    "item_power_treads",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)
	if Minion.IsValidUnit( hMinionUnit )
	then
		if J.IsValidHero(hMinionUnit) and hMinionUnit:IsIllusion()
		then
			Minion.IllusionThink( hMinionUnit )
		end
	end
end

local Avalanche     = bot:GetAbilityByName("tiny_avalanche")
local Toss          = bot:GetAbilityByName("tiny_toss")
local TreeGrab      = bot:GetAbilityByName("tiny_tree_grab")
local TreeThrow     = bot:GetAbilityByName("tiny_toss_tree")
local TreeVolley    = bot:GetAbilityByName("tiny_tree_channel")
local Grow          = bot:GetAbilityByName("tiny_grow")

local AvalancheDesire, AvalancheTarget
local TossDesire, TossTarget
local TreeGrabDesire, TreeGrabTarget
local TreeThrowDesire, TreeThrowTarget
local TreeVolleyDesire, TreeVolleyTarget

local BlinkTossDesire, BlinkTossTarget

local Blink
local BlinkLocation
local treeVolleyLoc = nil
local treeVolleyCastTime = 0
local treeVolleyChannelStartTime = nil

local function HasBlink()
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

local function CanDoBlinkToss()
    if J.CanCastAbility(Toss)
    and not bot:IsRooted()
    and HasBlink()
    and Blink ~= nil and Blink:IsFullyCastable()
    then
        local manaCost = Toss:GetManaCost()

        if bot:GetMana() >= manaCost
        then
            return true
        end
    end

    return false
end

function X.SkillsComplement()
	Avalanche = bot:GetAbilityByName("tiny_avalanche")
	Toss = bot:GetAbilityByName("tiny_toss")
	TreeGrab = bot:GetAbilityByName("tiny_tree_grab")
	TreeThrow = bot:GetAbilityByName("tiny_toss_tree")
	TreeVolley = bot:GetAbilityByName("tiny_tree_channel")
	Grow = bot:GetAbilityByName("tiny_grow")

	-- Early-cancel controller for Tree Volley (tiny_tree_channel):
	-- Cancel channel when facing lethal damage or when no enemy heroes remain near the target area.
	local bChannelingTreeVolley = false
	if bot:IsAlive() and not bot:IsStunned() and not bot:IsHexed() and not bot:IsSilenced() and bot:IsChanneling() then
		local activeAb = bot:GetCurrentActiveAbility()
		if activeAb ~= nil and not activeAb:IsNull() and activeAb:GetName() == "tiny_tree_channel" then
			bChannelingTreeVolley = true
			if treeVolleyChannelStartTime == nil then
				treeVolleyChannelStartTime = DotaTime()
			end
			local elapsed = DotaTime() - treeVolleyChannelStartTime
			if J.GetHP(bot) < 0.25 and bot:WasRecentlyDamagedByAnyHero(1.0) then
				treeVolleyLoc = nil
				treeVolleyChannelStartTime = nil
				bot:Action_ClearActions(true)
				return
			end
			if elapsed >= 0.50 and treeVolleyLoc ~= nil then
				local nSplashRadius = (TreeVolley ~= nil and not TreeVolley:IsNull()) and TreeVolley:GetSpecialValueInt('splash_radius') or 400
				local nEnemiesAtLoc = J.GetEnemiesNearLoc(treeVolleyLoc, math.max(nSplashRadius + 200, 550))
				if nEnemiesAtLoc == nil or #nEnemiesAtLoc == 0 then
					treeVolleyLoc = nil
					treeVolleyChannelStartTime = nil
					bot:Action_ClearActions(true)
					return
				end
			end
			return
		end
	end

	if not bChannelingTreeVolley and treeVolleyLoc ~= nil then
		local bInWindup = bot:IsAlive()
			and treeVolleyChannelStartTime == nil
			and ((TreeVolley ~= nil and not TreeVolley:IsNull() and TreeVolley:IsInAbilityPhase())
				or (DotaTime() - treeVolleyCastTime < 1.0))
		if not bInWindup then
			treeVolleyLoc = nil
			treeVolleyChannelStartTime = nil
		end
	end

	if J.CanNotUseAbility(bot) then return end

	-- Not sure why not tossing to ally..?
	BlinkTossDesire, BlinkTossTarget = X.ConsiderBlinkToss()
	if BlinkTossDesire > 0
	then
		bot:Action_ClearActions(false)
		bot:ActionQueue_UseAbilityOnLocation(Blink, BlinkLocation)
		bot:ActionQueue_Delay(0.1)
		bot:ActionQueue_UseAbilityOnEntity(Toss, BlinkTossTarget)
		return
	end

	AvalancheDesire, AvalancheTarget = X.ConsiderAvalanche()
	if AvalancheDesire > 0
	then
		bot:Action_UseAbilityOnLocation(Avalanche, AvalancheTarget)
		return
	end

	TossDesire, TossTarget = X.ConsiderToss()
	if TossDesire > 0
	then
		bot:Action_UseAbilityOnEntity(Toss, TossTarget)
		return
	end

	TreeGrabDesire, TreeGrabTarget = X.ConsiderTreeGrab()
	if TreeGrabDesire > 0
	then
		bot:Action_UseAbilityOnTree(TreeGrab, TreeGrabTarget)
		return
	end

	TreeThrowDesire, TreeThrowTarget = X.ConsiderTreeThrow()
	if TreeThrowDesire > 0
	then
		bot:Action_UseAbilityOnEntity(TreeThrow, TreeThrowTarget)
		return
	end

	TreeVolleyDesire, TreeVolleyTarget = X.ConsiderTreeVolley()
	if TreeVolleyDesire > 0
	then
		treeVolleyLoc = TreeVolleyTarget
		treeVolleyCastTime = DotaTime()
		treeVolleyChannelStartTime = nil
		bot:Action_UseAbilityOnLocation(TreeVolley, TreeVolleyTarget)
		return
	end
end

function X.ConsiderAvalanche()
    if not J.CanCastAbility(Avalanche)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, Avalanche:GetCastRange())
	local nRadius = Avalanche:GetSpecialValueInt('radius')
	local nDamage = Avalanche:GetSpecialValueInt('avalanche_damage') * (1 + bot:GetSpellAmp())
	local nManaCost = Avalanche:GetManaCost()
	local botTarget = J.GetProperTarget(bot)

	local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			if (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end

			if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
			and not enemyHero:HasModifier('modifier_abaddon_aphotic_shield')
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 200, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange - 50)
		and not J.IsSuspiciousIllusion(botTarget)
		and not J.IsDisabled(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_aphotic_shield')
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 200, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and ((#nInRangeEnemy > #nInRangeAlly)
			or (J.GetHP(bot) < 0.58 and bot:WasRecentlyDamagedByAnyHero(2)))
		and J.IsValidHero(nInRangeEnemy[1])
		and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
		and J.IsInRange(bot, nInRangeEnemy[1], nCastRange)
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not J.IsDisabled(nInRangeEnemy[1])
		then
			return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1]:GetLocation()
		end
	end

	-- Ally peel: stun enemy heroes threatening a low-HP or retreating ally
	local nAllyHeroes = J.GetNearbyHeroes(bot, nCastRange + 300, false, BOT_MODE_NONE)
	if nAllyHeroes ~= nil and nEnemyHeroes ~= nil and #nEnemyHeroes > 0 then
		for _, allyHero in pairs(nAllyHeroes) do
			if allyHero ~= bot
			and J.IsValidHero(allyHero)
			and not allyHero:IsIllusion()
			and (J.IsRetreating(allyHero) or (J.GetHP(allyHero) < 0.45 and allyHero:WasRecentlyDamagedByAnyHero(2.0)))
			then
				for _, enemyHero in pairs(nEnemyHeroes) do
					if J.IsValidHero(enemyHero)
					and J.CanCastOnNonMagicImmune(enemyHero)
					and not J.IsSuspiciousIllusion(enemyHero)
					and not J.IsDisabled(enemyHero)
					and GetUnitToUnitDistance(enemyHero, allyHero) <= 500
					then
						return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
					end
				end
			end
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot))
	and J.CanSpamSpell(bot, nManaCost)
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)

		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
		and nLocationAoE.count >= 4
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end
	end

	if J.IsFarming(bot)
	and J.GetManaAfter(nManaCost) > 0.30
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
		local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)

		if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
		and nLocationAoE.count >= 3
		then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end

		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 1 then
			if (#nNeutralCreeps >= 2 and nLocationAoE.count >= 2)
			or (J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep())
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.count >= 1 and nLocationAoE.targetloc or nNeutralCreeps[1]:GetLocation()
			end
		end
	end

	if J.IsLaning(bot)
	and J.IsAllowedToSpam(bot, nManaCost)
	and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)

		if nEnemyLaneCreeps ~= nil then
			for _, creep in pairs(nEnemyLaneCreeps)
			do
				if J.IsValid(creep)
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
				and creep:GetHealth() <= nDamage
				then
					local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

					if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
					and GetUnitToUnitDistance(creep, nInRangeEnemy[1]) <= 600
					then
						return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
					end
				end
			end
		end
	end

	if J.IsDoingRoshan(bot)
	then
		if J.IsRoshan(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		then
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
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderToss()
    if not J.CanCastAbility(Toss)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, Toss:GetCastRange())
	local nGrowBonus = (Grow ~= nil and not Grow:IsNull() and Grow:IsTrained()) and Grow:GetSpecialValueInt('toss_bonus_damage') or 0
	local nDamage = (Toss:GetSpecialValueInt('toss_damage') + nGrowBonus) * (1 + bot:GetSpellAmp())
	local nRadius = Toss:GetSpecialValueInt('grab_radius')
	local nManaCost = Toss:GetManaCost()
	local botTarget = J.GetProperTarget(bot)

	local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.CanCastOnNonMagicImmune(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			if (enemyHero:IsChanneling() or J.IsCastingUltimateAbility(enemyHero))
			and (Avalanche ~= nil and not Avalanche:IsNull() and Avalanche:IsTrained()) and not Avalanche:IsCooldownReady()
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end

			if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
			and not enemyHero:HasModifier('modifier_abaddon_aphotic_shield')
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	and not CanDoBlinkToss()
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 200, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		and not J.IsSuspiciousIllusion(botTarget)
		and not J.IsDisabled(botTarget)
		and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
		and not botTarget:HasModifier('modifier_legion_commander_duel')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		then
			if J.IsInRange(bot, botTarget, nRadius)
			then
				local chronodTarget = nil
				local nInRangeEnemy2 = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
				for _, enemyHero in pairs(nInRangeEnemy2)
				do
					if J.IsValidHero(enemyHero)
					and J.CanCastOnNonMagicImmune(enemyHero)
					and J.IsInRange(bot, enemyHero, nCastRange)
					and not J.IsSuspiciousIllusion(enemyHero)
					and enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
					then
						chronodTarget = enemyHero
						break
					end
				end

				if chronodTarget ~= nil
				then
					for _, enemyHero in pairs(nInRangeEnemy2)
					do
						if J.IsValidHero(enemyHero)
						and J.CanCastOnNonMagicImmune(enemyHero)
						and J.IsInRange(bot, enemyHero, nRadius)
						and not J.IsSuspiciousIllusion(enemyHero)
						then
							return BOT_ACTION_DESIRE_HIGH, chronodTarget
						end
					end
				end

				return BOT_ACTION_DESIRE_HIGH, botTarget
			else
				if J.IsInRange(bot, botTarget, nCastRange)
				then
					local nAllyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, false)
					local nCreeps = bot:GetNearbyCreeps(nRadius, true)

					if (nAllyLaneCreeps ~= nil and #nAllyLaneCreeps >= 1)
					or (nCreeps ~= nil and #nCreeps >= 1)
					then
						return BOT_ACTION_DESIRE_HIGH, botTarget
					end

					local nTargetAllies = J.GetEnemiesNearLoc(botTarget:GetLocation(), nRadius)
					if nTargetAllies ~= nil and #nTargetAllies <= 1
					then
						local nInRangeAllyToToss = J.GetNearbyHeroes(bot,nRadius, false, BOT_MODE_NONE)
						if nInRangeAllyToToss ~= nil
						and GetUnitToUnitDistance(bot, botTarget) > nRadius + 75
						then
							local closestAlly = nil
							local closestDist = nRadius + 1
							for _, ally in pairs(nInRangeAllyToToss) do
								if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() then
									local d = GetUnitToUnitDistance(bot, ally)
									if d < closestDist then
										closestDist = d
										closestAlly = ally
									end
								end
							end
							-- Never toss a fragile, low-HP, or retreating ally onto the enemy
							if closestAlly ~= nil
							and not J.IsRetreating(closestAlly)
							and J.GetHP(closestAlly) >= 0.65
							and (closestAlly:GetAttackRange() <= 350 or J.GetHP(closestAlly) >= 0.75)
							then
								return BOT_ACTION_DESIRE_HIGH, botTarget
							end
						end
					end
				end
			end
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 200, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and ((#nInRangeEnemy > #nInRangeAlly)
			or (J.GetHP(bot) < 0.55 and bot:WasRecentlyDamagedByAnyHero(2)))
		and J.IsValidHero(nInRangeEnemy[1])
		and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
		and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
		and not J.IsDisabled(nInRangeEnemy[1])
		then
			local loc = J.GetEscapeLoc()
			local furthestTarget = J.GetFurthestUnitToLocationFrommAll(bot, nCastRange, loc)

			if furthestTarget ~= nil
			and GetUnitToUnitDistance(bot, furthestTarget) > nRadius
			then
				local tTarget = J.GetClosestUnitToLocationFrommAll2(bot, nRadius, bot:GetLocation())

				if J.IsValidTarget(tTarget)
				and tTarget:GetTeam() ~= bot:GetTeam()
				then
					return BOT_ACTION_DESIRE_MODERATE, furthestTarget
				end
			elseif furthestTarget ~= nil and GetUnitToUnitDistance(furthestTarget, bot) <= nRadius
			then
				local tTarget = J.GetClosestUnitToLocationFrommAll2(bot, nRadius, bot:GetLocation())

				if J.IsValidTarget(tTarget)
				and tTarget:GetTeam() ~= bot:GetTeam()
				then
					return BOT_ACTION_DESIRE_MODERATE, tTarget
				end
			end
		end
	end

	-- Ally peel: toss a pursuing enemy away from an endangered ally, or toss an endangered ally to safety
	local nPeelAllies = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE)
	if nPeelAllies ~= nil then
		local closestGrabUnit = J.GetClosestUnitToLocationFrommAll2(bot, nRadius, bot:GetLocation())
		if closestGrabUnit ~= nil and J.IsValid(closestGrabUnit) then
			for _, allyHero in pairs(nPeelAllies) do
				if allyHero ~= bot
				and J.IsValidHero(allyHero)
				and not allyHero:IsIllusion()
				and (J.IsRetreating(allyHero) or (J.GetHP(allyHero) < 0.45 and allyHero:WasRecentlyDamagedByAnyHero(2.0)))
				then
					-- Case 1: Closest unit in grab radius is a pursuing enemy hero -> toss them away from the endangered ally
					if closestGrabUnit:GetTeam() ~= bot:GetTeam()
					and closestGrabUnit:IsHero()
					and J.CanCastOnNonMagicImmune(closestGrabUnit)
					and not J.IsSuspiciousIllusion(closestGrabUnit)
					and GetUnitToUnitDistance(closestGrabUnit, allyHero) <= 500
					then
						local furthestUnit = J.GetFurthestUnitToLocationFrommAll(bot, nCastRange, allyHero:GetLocation())
						if furthestUnit ~= nil
						and furthestUnit ~= closestGrabUnit
						and (furthestUnit:GetTeam() ~= bot:GetTeam() or not furthestUnit:IsHero() or J.GetHP(furthestUnit) >= 0.60)
						and GetUnitToUnitDistance(furthestUnit, allyHero) > GetUnitToUnitDistance(closestGrabUnit, allyHero) + 300
						then
							return BOT_ACTION_DESIRE_HIGH, furthestUnit
						end
					-- Case 2: Closest unit in grab radius is the endangered ally -> toss them toward a safe backline ally closer to fountain
					elseif closestGrabUnit == allyHero then
						local fountainLoc = J.GetTeamFountain()
						local allyFountainDist = GetUnitToLocationDistance(allyHero, fountainLoc)
						for _, safeAlly in pairs(nPeelAllies) do
							if safeAlly ~= bot and safeAlly ~= allyHero
							and J.IsValidHero(safeAlly)
							and not safeAlly:IsIllusion()
							and GetUnitToLocationDistance(safeAlly, fountainLoc) + 300 < allyFountainDist
							then
								local enemiesNearSafe = J.GetEnemiesNearLoc(safeAlly:GetLocation(), 500)
								if enemiesNearSafe == nil or #enemiesNearSafe == 0 then
									return BOT_ACTION_DESIRE_HIGH, safeAlly
								end
							end
						end
					end
				end
			end
		end
	end

	-- Helper guard: ensure no allied hero is inside grab_radius before tossing creeps for waveclear/farming
	local bAllyHeroInGrabRadius = false
	local nGrabAllies = J.GetNearbyHeroes(bot, nRadius, false, BOT_MODE_NONE)
	if nGrabAllies ~= nil then
		for _, ally in pairs(nGrabAllies) do
			if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() then
				bAllyHeroInGrabRadius = true
				break
			end
		end
	end

	if not bAllyHeroInGrabRadius then
		if (J.IsPushing(bot) or J.IsDefending(bot))
		and J.CanSpamSpell(bot, nManaCost)
		then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
			local nGrabEnemyCreeps = bot:GetNearbyCreeps(nRadius, true)
			local nGrabAllyCreeps = bot:GetNearbyLaneCreeps(nRadius, false)
			if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
			and ((nGrabEnemyCreeps ~= nil and #nGrabEnemyCreeps >= 1)
				or (nGrabAllyCreeps ~= nil and #nGrabAllyCreeps >= 1))
			then
				local targetCreep = nEnemyLaneCreeps[1]
				for _, creep in pairs(nEnemyLaneCreeps) do
					if J.IsValid(creep) and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep)) then
						targetCreep = creep
						break
					end
				end
				if J.IsValid(targetCreep) then
					return BOT_ACTION_DESIRE_MODERATE, targetCreep
				end
			end
		end

		if J.IsFarming(bot)
		and J.GetManaAfter(nManaCost) > 0.35
		then
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nCastRange, true)
			local nGrabEnemyCreeps = bot:GetNearbyCreeps(nRadius, true)
			local nGrabAllyCreeps = bot:GetNearbyLaneCreeps(nRadius, false)
			if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
			and ((nGrabEnemyCreeps ~= nil and #nGrabEnemyCreeps >= 1)
				or (nGrabAllyCreeps ~= nil and #nGrabAllyCreeps >= 1))
			then
				local bestCreep = nEnemyLaneCreeps[1]
				for _, creep in pairs(nEnemyLaneCreeps) do
					if J.IsValid(creep) and creep:GetHealth() > (J.IsValid(bestCreep) and bestCreep:GetHealth() or 0) then
						bestCreep = creep
					end
				end
				if J.IsValid(bestCreep) then
					return BOT_ACTION_DESIRE_MODERATE, bestCreep
				end
			end

			local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nCastRange)
			local nGrabNeutrals = bot:GetNearbyNeutralCreeps(nRadius)
			if nNeutralCreeps ~= nil and nGrabNeutrals ~= nil and #nGrabNeutrals >= 1
			and (#nNeutralCreeps >= 2 or (J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep()))
			then
				local bestNeutral = nNeutralCreeps[1]
				for _, creep in pairs(nNeutralCreeps) do
					if J.IsValid(creep) and creep:GetHealth() > (J.IsValid(bestNeutral) and bestNeutral:GetHealth() or 0) then
						bestNeutral = creep
					end
				end
				if J.IsValid(bestNeutral) then
					return BOT_ACTION_DESIRE_MODERATE, bestNeutral
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderTreeGrab()
	if not J.CanCastAbility(TreeGrab)
	or bot:HasModifier('modifier_tiny_tree_grab')
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nEnemyHeroes = J.GetNearbyHeroes(bot, 700, true, BOT_MODE_NONE)

	if not J.IsRetreating(bot)
	and J.GetHP(bot) > 0.15
	and bot:DistanceFromFountain() > 800
	then
		if nEnemyHeroes == nil or #nEnemyHeroes == 0 then
			local nTrees = bot:GetNearbyTrees(1200)

			if nTrees ~= nil and #nTrees > 0
			and (IsLocationVisible(GetTreeLocation(nTrees[1]))
				or IsLocationPassable(GetTreeLocation(nTrees[1])))
			then
				return BOT_ACTION_DESIRE_HIGH, nTrees[1]
			end
		elseif J.IsCore(bot)
		and J.GetHP(bot) > 0.40
		and not J.IsDisabled(bot)
		and not (bot:WasRecentlyDamagedByAnyHero(0.8) and J.GetHP(bot) < 0.60)
		then
			-- Safe combat re-grab: grab an immediately adjacent tree during skirmishes if not outnumbered
			local nInRangeAlly = J.GetNearbyHeroes(bot, 900, false, BOT_MODE_NONE)
			if nInRangeAlly ~= nil and #nInRangeAlly >= #nEnemyHeroes then
				local nGrabSearchRadius = math.max(TreeGrab:GetCastRange() + 150, 350)
				local nTrees = bot:GetNearbyTrees(nGrabSearchRadius)

				if nTrees ~= nil and #nTrees > 0
				and (IsLocationVisible(GetTreeLocation(nTrees[1]))
					or IsLocationPassable(GetTreeLocation(nTrees[1])))
				then
					return BOT_ACTION_DESIRE_HIGH, nTrees[1]
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderTreeThrow()
	if not J.CanCastAbility(TreeThrow)
	or not bot:HasModifier('modifier_tiny_tree_grab')
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = TreeThrow:GetSpecialValueInt('range')
	local nDamage = bot:GetAttackDamage()
	local nAttackCount = bot:GetModifierStackCount(bot:GetModifierByName('modifier_tiny_tree_grab'))
	local botTarget = J.GetProperTarget(bot)

	local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
	for _, enemyHero in pairs(nEnemyHeroes)
	do
		if J.IsValidHero(enemyHero)
		and J.IsInRange(bot, enemyHero, nCastRange)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			if (J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PHYSICAL)
				or J.IsRetreating(bot) and J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_PHYSICAL))
			and not enemyHero:HasModifier('modifier_abaddon_aphotic_shield')
			and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
			and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
			and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
			and not enemyHero:HasModifier('modifier_templar_assassin_refraction_absorb')
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 100, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and not J.IsInRange(bot, botTarget, bot:GetAttackRange() + 50)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_aphotic_shield')
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
		and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		and nAttackCount <= 2
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget
		end
	end

	if J.IsRetreating(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 100, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
		local weakestTarget = J.GetVulnerableWeakestUnit(bot, true, true, nCastRange)

		if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and ((#nInRangeEnemy > #nInRangeAlly)
			or (J.GetHP(bot) < 0.65 and bot:WasRecentlyDamagedByAnyHero(2)))
		and J.IsValidTarget(weakestTarget)
		and not J.IsSuspiciousIllusion(weakestTarget)
		and not weakestTarget:HasModifier('modifier_abaddon_aphotic_shield')
		and not weakestTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not weakestTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not weakestTarget:HasModifier('modifier_oracle_false_promise_timer')
		and not weakestTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		then
			return BOT_ACTION_DESIRE_HIGH, weakestTarget
		end
	end

	if J.IsLaning(bot)
	and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200))
	then
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(math.min(nCastRange, 1600), true)

		if nEnemyLaneCreeps ~= nil then
			for _, creep in pairs(nEnemyLaneCreeps)
			do
				if J.IsValid(creep)
				and (J.IsKeyWordUnit('ranged', creep) or J.IsKeyWordUnit('siege', creep))
				and creep:GetHealth() <= nDamage
				then
					local nInRangeEnemy = J.GetNearbyHeroes(bot,1600, true, BOT_MODE_NONE)

					if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
					and GetUnitToUnitDistance(creep, nInRangeEnemy[1]) <= 600
					then
						return BOT_ACTION_DESIRE_HIGH, creep
					end
				end
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

function X.ConsiderTreeVolley()
	if not bot:HasScepter()
	or not J.CanCastAbility(TreeVolley)
	then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = TreeVolley:GetCastRange()
	local nCastPoint = TreeVolley:GetCastPoint()
	local nRadius = TreeVolley:GetSpecialValueInt('tree_grab_radius')
	local nSplashRadius = TreeVolley:GetSpecialValueInt('splash_radius')
	local botTarget = J.GetProperTarget(bot)

	if J.IsInTeamFight(bot, 1200)
	then
		local nTrees = bot:GetNearbyTrees(nRadius)

		if nTrees ~= nil and #nTrees >= 3
		then
			local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nSplashRadius, nCastPoint, 0)

			if nLocationAoE.count >= 2
			then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	if J.IsGoingOnSomeone(bot)
	then
		local nInRangeAlly = J.GetNearbyHeroes(bot,nCastRange + 100, false, BOT_MODE_NONE)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsValidTarget(botTarget)
		and not J.IsSuspiciousIllusion(botTarget)
		and not botTarget:HasModifier('modifier_abaddon_aphotic_shield')
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
		and not botTarget:HasModifier('modifier_oracle_false_promise_timer')
		and not botTarget:HasModifier('modifier_templar_assassin_refraction_absorb')
		and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
		and #nInRangeAlly >= #nInRangeEnemy
		and J.IsInRange(bot, botTarget, nCastRange)
		and GetUnitToUnitDistance(bot, botTarget) >= 500
		then
			local nTrees = bot:GetNearbyTrees(nRadius)

			if nTrees ~= nil and #nTrees >= 3
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

function X.ConsiderBlinkToss()
    if CanDoBlinkToss()
    then
		local nBlinkRange = 1150
		local nTossRange = (Toss ~= nil and not Toss:IsNull() and Toss:GetCastRange() or 0)
		local nRadius = (Toss ~= nil and not Toss:IsNull() and Toss:GetSpecialValueInt('grab_radius') or 0)
		local botTarget = J.GetProperTarget(bot)

		if J.IsGoingOnSomeone(bot)
		then
			local nInRangeAlly = J.GetNearbyHeroes(bot, nBlinkRange, false, BOT_MODE_NONE)
			local nInRangeEnemy = J.GetNearbyHeroes(bot, nBlinkRange, true, BOT_MODE_NONE)

			if J.IsValidTarget(botTarget)
			and J.CanCastOnNonMagicImmune(botTarget)
			and not J.IsSuspiciousIllusion(botTarget)
			and not J.IsDisabled(botTarget)
			and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
			and not botTarget:HasModifier('modifier_legion_commander_duel')
			and nInRangeAlly ~= nil and nInRangeEnemy ~= nil
			and #nInRangeAlly >= #nInRangeEnemy
			then
				if J.IsInRange(bot, botTarget, nBlinkRange)
				and GetUnitToUnitDistance(bot, botTarget) > nRadius
				then
					local targetLoc = botTarget:GetLocation()
					local hTossAlly = nil
					for _, ally in pairs(nInRangeAlly)
					do
						if ally ~= bot
						and J.IsValidHero(ally)
						and not ally:IsIllusion()
						and GetUnitToLocationDistance(ally, targetLoc) <= nTossRange
						then
							hTossAlly = ally
						end
					end

					if hTossAlly ~= nil
					then
						BlinkLocation = targetLoc
						return BOT_ACTION_DESIRE_HIGH, hTossAlly
					end
				end
			end
		end
    end

    return BOT_ACTION_DESIRE_NONE, nil
end

return X