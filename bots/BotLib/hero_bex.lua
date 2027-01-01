-- Bex & Bogg (npc_dota_hero_bex), hero 150 (7.42a). Ranged INT support / disabler / initiator.
-- Ability and modifier names are from the game files (d2vpkr npc_dota_hero_bex.txt and
-- abilities_english.txt).
-- Not yet played in a live lobby: watch casts in a test game.
-- Slot layout: 0 Q, 1 W, 2 E, 3 bex_tendril (hidden, scepter), 4 bex_shriek_stop (hidden),
-- 5 R, 6 bex_engorge (hidden sub-ability), 7 bex_madness (innate), 8 generic_hidden.
-- J.Skill.GetAbilityList skips the hidden not-learnable slots, so Q/W/E are 1/2/3 and R is 6.
--   Q bex_cosmic_horrors  point AOE: root + damage + Madness, spawns an uncontrollable horror per enemy hit
--   W bex_eldritch_grasp  ally/building target: tentacles latch enemies near it, slow, then pull them in
--   E bex_shriek          channelled cone (4s, Bex disarmed); no-target ring during The Howling Mass
--   D bex_tendril         Aghanim's Scepter: line slam + a tentacle turret for 22s
--   R bex_howling_mass    no target: roll as a ball with a barrier, chew nearby enemies
--     bex_engorge         only during The Howling Mass: swallow nearby enemies, spit them out
--   innate bex_madness    passive
local X = {}
local bDebugMode = ( 1 == 10 )
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

-- sTalentList (slot order): 1 Cosmic Horrors cooldown / 2 Eldritch Grasp radius (10),
-- 3 horror health / 4 Howling Mass cooldown (15), 5 Madness magic resist per stack /
-- 6 Engorge barrier (20), 7 horror haste / 8 Madness duration (25).
-- {0, 10} takes the first of a pair, {10, 0} the second (J.Skill.GetTalentBuild).
local tTalentTreeList = {
						{--pos4
					['t25'] = {10, 0},
					['t20'] = {0, 10},
					['t15'] = {10, 0},
					['t10'] = {0, 10},
						},
						{--pos5
					['t25'] = {10, 0},
					['t20'] = {0, 10},
					['t15'] = {10, 0},
					['t10'] = {0, 10},
						},
}

local tAllAbilityBuildList = {
						{1,2,1,3,1,6,1,2,2,2,6,3,3,3,6},--pos4
						{1,2,1,3,1,6,1,2,2,2,6,3,3,3,6},--pos5
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_5"
then
	nAbilityBuildList   = tAllAbilityBuildList[2]
	nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[2])
else
	nAbilityBuildList   = tAllAbilityBuildList[1]
	nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[1])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_4'] = {
	"item_double_tango",
	"item_enchanted_mango",
	"item_blood_grenade",
	"item_priest_outfit",
	"item_glimmer_cape",--
	"item_force_staff",
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_boots_of_bearing",--
	"item_hurricane_pike",--
	"item_sheepstick",--
	"item_octarine_core",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_double_tango",
	"item_faerie_fire",
	"item_enchanted_mango",
	"item_blood_grenade",
	"item_priest_outfit",
	"item_glimmer_cape",--
	"item_force_staff",
	"item_aghanims_shard",
	"item_guardian_greaves",--
	"item_ultimate_scepter",
	"item_lotus_orb",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_mage_outfit",
	"item_blink",
	"item_glimmer_cape",--
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_pipe",--
	"item_shivas_guard",--
	"item_octarine_core",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_2'] = {
	"item_crystal_maiden_outfit",
	"item_kaya",
	"item_force_staff",
	"item_kaya_and_sange",--
	"item_aghanims_shard",
	"item_ultimate_scepter",
	"item_shivas_guard",--
	"item_octarine_core",--
	"item_sheepstick",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
	"item_travel_boots_2",--
}

sRoleItemsBuyList['pos_1'] = sRoleItemsBuyList['pos_3']

X['sBuyList'] = sRoleItemsBuyList[sRole]

-- Pairs: once the first item is bought, sell the second.
X['sSellList'] = {
	"item_ultimate_scepter",
	"item_magic_wand",

	"item_sheepstick",
	"item_urn_of_shadows",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_tank' }, {"item_power_treads", 'item_quelling_blade'} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

-- Cosmic Horrors and the Tendril are uncontrollable; only illusions reach here.
function X.MinionThink(hMinionUnit)
	-- the Tendril turret and Cosmic Horrors also come through here; ordering them logs
	-- "isn't the currently running bot or its minions", so only drive illusions
	if Minion.IsValidUnit( hMinionUnit ) and hMinionUnit:IsIllusion()
	then
		Minion.IllusionThink( hMinionUnit )
	end
end

local CosmicHorrors  = bot:GetAbilityByName('bex_cosmic_horrors')
local EldritchGrasp  = bot:GetAbilityByName('bex_eldritch_grasp')
local Shriek         = bot:GetAbilityByName('bex_shriek')
local Tendril        = bot:GetAbilityByName('bex_tendril')
local HowlingMass    = bot:GetAbilityByName('bex_howling_mass')
local Engorge        = bot:GetAbilityByName('bex_engorge')
local ShriekStop     = bot:GetAbilityByName('bex_shriek_stop')

local CosmicHorrorsDesire, CosmicHorrorsLocation
local EldritchGraspDesire, EldritchGraspTarget
local ShriekDesire, ShriekLocation
local TendrilDesire, TendrilLocation
local HowlingMassDesire
local EngorgeDesire
local ShriekStopDesire

local bAttacking = false
local botTarget, botHP
local nAllyHeroes, nEnemyHeroes
local bInMass = false

local function IsGoodTarget(hUnit)
	return J.IsValidHero(hUnit)
		and J.CanBeAttacked(hUnit)
		and J.CanCastOnNonMagicImmune(hUnit)
		and not J.IsSuspiciousIllusion(hUnit)
		and not hUnit:HasModifier('modifier_abaddon_borrowed_time')
		and not hUnit:HasModifier('modifier_dazzle_shallow_grave')
		and not hUnit:HasModifier('modifier_necrolyte_reapers_scythe')
		and not hUnit:HasModifier('modifier_oracle_false_promise_timer')
end

function X.SkillsComplement()
	-- Shriek is a channel, and J.CanNotUseAbility is true while channeling, so check Stop first.
	if bot:IsAlive() and bot:IsChanneling() then
		ShriekStopDesire = X.ConsiderShriekStop()
		if ShriekStopDesire > 0 then
			bot:Action_UseAbility(ShriekStop)
		end
		return
	end

	if J.CanNotUseAbility(bot) then return end

	bAttacking = J.IsAttacking(bot)
	botHP = J.GetHP(bot)
	botTarget = J.GetProperTarget(bot)
	nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	bInMass = bot:HasModifier('modifier_bex_howling_mass')

	EngorgeDesire = X.ConsiderEngorge()
	if EngorgeDesire > 0 then
		bot:Action_UseAbility(Engorge)
		return
	end

	HowlingMassDesire = X.ConsiderHowlingMass()
	if HowlingMassDesire > 0 then
		J.SetQueuePtToINT(bot, false)
		bot:ActionQueue_UseAbility(HowlingMass)
		return
	end

	CosmicHorrorsDesire, CosmicHorrorsLocation = X.ConsiderCosmicHorrors()
	if CosmicHorrorsDesire > 0 then
		J.SetQueuePtToINT(bot, false)
		bot:ActionQueue_UseAbilityOnLocation(CosmicHorrors, CosmicHorrorsLocation)
		return
	end

	EldritchGraspDesire, EldritchGraspTarget = X.ConsiderEldritchGrasp()
	if EldritchGraspDesire > 0 then
		J.SetQueuePtToINT(bot, false)
		bot:ActionQueue_UseAbilityOnEntity(EldritchGrasp, EldritchGraspTarget)
		return
	end

	TendrilDesire, TendrilLocation = X.ConsiderTendril()
	if TendrilDesire > 0 then
		J.SetQueuePtToINT(bot, false)
		bot:ActionQueue_UseAbilityOnLocation(Tendril, TendrilLocation)
		return
	end

	ShriekDesire, ShriekLocation = X.ConsiderShriek()
	if ShriekDesire > 0 then
		if bInMass then
			-- During The Howling Mass the Shriek is no-target: a ring around Bex. If the API
			-- still reports it as point-target, cast it on Bex's own spot.
			if J.CheckBitfieldFlag(Shriek:GetBehavior(), ABILITY_BEHAVIOR_NO_TARGET) then
				bot:Action_UseAbility(Shriek)
			else
				bot:Action_UseAbilityOnLocation(Shriek, bot:GetLocation())
			end
		else
			J.SetQueuePtToINT(bot, false)
			bot:ActionQueue_UseAbilityOnLocation(Shriek, ShriekLocation)
		end
		return
	end
end

-- Q: root glob. Catch, peel, interrupt channels; waves and camps when mana allows.
function X.ConsiderCosmicHorrors()
	if not J.CanCastAbility(CosmicHorrors) then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = J.GetProperCastRange(false, bot, CosmicHorrors:GetCastRange())
	local nRadius = CosmicHorrors:GetSpecialValueInt('impact_radius')
	local nDamage = CosmicHorrors:GetSpecialValueInt('impact_damage')
	local nManaCost = CosmicHorrors:GetManaCost()
	local fManaAfter = J.GetManaAfter(nManaCost)
	local fManaThreshold1 = J.GetManaThreshold(bot, nManaCost, {EldritchGrasp, Shriek, HowlingMass})

	for _, enemyHero in pairs(nEnemyHeroes) do
		if IsGoodTarget(enemyHero)
		and J.IsInRange(bot, enemyHero, nCastRange)
		then
			if enemyHero:IsChanneling() then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end

			if J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL) then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
		end
	end

	if J.IsInTeamFight(bot, 1200) then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
		if nLocationAoE.count >= 2 then
			local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)
			if #nInRangeEnemy >= 2 then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	if J.IsGoingOnSomeone(bot) then
		if IsGoodTarget(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and not botTarget:IsRooted()
		and not J.IsDisabled(botTarget)
		then
			return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, 0.75)
		end
	end

	if J.IsRetreating(bot) and not J.IsRealInvisible(bot) then
		for _, enemyHero in pairs(nEnemyHeroes) do
			if IsGoodTarget(enemyHero)
			and J.IsInRange(bot, enemyHero, Min(nCastRange, 700))
			and J.IsChasingTarget(enemyHero, bot)
			and not J.IsDisabled(enemyHero)
			and not enemyHero:IsRooted()
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
		end
	end

	-- Save an ally that is being chased.
	for _, allyHero in pairs(nAllyHeroes) do
		if J.IsValidHero(allyHero)
		and bot ~= allyHero
		and J.IsRetreating(allyHero)
		and allyHero:WasRecentlyDamagedByAnyHero(3.0)
		and not allyHero:IsIllusion()
		then
			for _, enemyHero in pairs(nEnemyHeroes) do
				if IsGoodTarget(enemyHero)
				and J.IsInRange(bot, enemyHero, nCastRange)
				and J.IsInRange(allyHero, enemyHero, 700)
				and J.IsChasingTarget(enemyHero, allyHero)
				and not J.IsDisabled(enemyHero)
				and not enemyHero:IsRooted()
				then
					return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
				end
			end
		end
	end

	local nEnemyCreeps = bot:GetNearbyCreeps(Min(nCastRange + 300, 1600), true)

	if (J.IsPushing(bot) or J.IsDefending(bot)) and bAttacking and #nEnemyHeroes == 0 and fManaAfter > fManaThreshold1 + 0.15 then
		for _, creep in pairs(nEnemyCreeps) do
			if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRunning(creep) then
				local nLocationAoE = bot:FindAoELocation(true, false, creep:GetLocation(), 0, nRadius, 0, 0)
				if nLocationAoE.count >= 4 then
					return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
				end
			end
		end
	end

	if J.IsFarming(bot) and bAttacking and fManaAfter > fManaThreshold1 + 0.1 then
		for _, creep in pairs(nEnemyCreeps) do
			if J.IsValid(creep) and J.CanBeAttacked(creep) and not J.IsRunning(creep) then
				local nLocationAoE = bot:FindAoELocation(true, false, creep:GetLocation(), 0, nRadius, 0, 0)
				if nLocationAoE.count >= 3 or (nLocationAoE.count >= 2 and creep:IsAncientCreep()) then
					return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
				end
			end
		end
	end

	if J.IsDoingRoshan(bot) then
		if J.IsRoshan(botTarget) and J.CanBeAttacked(botTarget) and J.IsInRange(bot, botTarget, nCastRange)
		and bAttacking and fManaAfter > fManaThreshold1 then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	if J.IsDoingTormentor(bot) then
		if J.IsTormentor(botTarget) and J.IsInRange(bot, botTarget, nCastRange)
		and bAttacking and fManaAfter > fManaThreshold1 then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

-- W: cast on an ally (or Bex, or a tower) with enemies around it. The tentacles slow the
-- enemies and pull them to that unit. Pick the friendly unit with the most enemies in reach.
function X.ConsiderEldritchGrasp()
	if not J.CanCastAbility(EldritchGrasp) then
		return BOT_ACTION_DESIRE_NONE, nil
	end

	local nCastRange = J.GetProperCastRange(false, bot, EldritchGrasp:GetCastRange())
	local nRadius = EldritchGrasp:GetSpecialValueInt('tentacle_range')
	if nRadius <= 0 then nRadius = 425 end
	local nManaCost = EldritchGrasp:GetManaCost()
	local fManaAfter = J.GetManaAfter(nManaCost)
	local fManaThreshold1 = J.GetManaThreshold(bot, nManaCost, {CosmicHorrors, Shriek, HowlingMass})

	local bFight = J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot)

	local hBest, nBestCount = nil, 0
	for _, allyHero in pairs(nAllyHeroes) do
		if J.IsValidHero(allyHero)
		and J.IsInRange(bot, allyHero, nCastRange + 150)
		and not allyHero:IsIllusion()
		and not allyHero:HasModifier('modifier_necrolyte_reapers_scythe')
		then
			local nCount = 0
			for _, enemyHero in pairs(J.GetEnemiesNearLoc(allyHero:GetLocation(), nRadius)) do
				if IsGoodTarget(enemyHero) then
					nCount = nCount + 1
				end
			end

			-- Only on an ally that wants the fight: the pull drags the enemies onto that ally,
			-- so casting it on a retreating ally would deliver the chasers to them.
			if nCount > 0 and not J.IsRetreating(allyHero) and (bFight or J.IsGoingOnSomeone(allyHero)) then
				if J.IsCore(allyHero) and allyHero ~= bot then nCount = nCount + 0.5 end
				if nCount > nBestCount then
					hBest, nBestCount = allyHero, nCount
				end
			end
		end
	end

	if hBest then
		return BOT_ACTION_DESIRE_HIGH, hBest
	end

	-- Defending, or being chased past our tower: pull the enemies under it.
	if (J.IsDefending(bot) or J.IsRetreating(bot)) and #nEnemyHeroes > 0 then
		local nTowers = bot:GetNearbyTowers(nCastRange + 150, false)
		for _, tower in pairs(nTowers) do
			if J.IsValidBuilding(tower) then
				for _, enemyHero in pairs(J.GetEnemiesNearLoc(tower:GetLocation(), nRadius)) do
					if IsGoodTarget(enemyHero) then
						return BOT_ACTION_DESIRE_HIGH, tower
					end
				end
			end
		end
	end

	-- Camps and Roshan: the tentacles tick on creeps too.
	if (J.IsFarming(bot) or J.IsDoingRoshan(bot)) and bAttacking and fManaAfter > fManaThreshold1 + 0.15 then
		local nEnemyCreeps = bot:GetNearbyCreeps(nRadius, true)
		if #nEnemyCreeps >= 3 or (J.IsRoshan(botTarget) and J.IsInRange(bot, botTarget, nRadius)) then
			return BOT_ACTION_DESIRE_HIGH, bot
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- E: 4s channel, Bex disarmed. Only when it is safe to stand still: targets rooted or in a
-- fight with allies in front, or a wave with no enemy heroes. In The Howling Mass it is a ring.
function X.ConsiderShriek()
	if not J.CanCastAbility(Shriek) then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nManaCost = Shriek:GetManaCost()
	local fManaAfter = J.GetManaAfter(nManaCost)
	local fManaThreshold1 = J.GetManaThreshold(bot, nManaCost, {CosmicHorrors, EldritchGrasp, HowlingMass})

	if bInMass then
		local nRingRadius = Shriek:GetSpecialValueInt('radial_blast_radius')
		if nRingRadius <= 0 then nRingRadius = 550 end
		for _, enemyHero in pairs(nEnemyHeroes) do
			if IsGoodTarget(enemyHero) and J.IsInRange(bot, enemyHero, nRingRadius - 100) then
				return BOT_ACTION_DESIRE_HIGH, 0
			end
		end
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = Min(Shriek:GetCastRange(), 1000)
	local nEndWidth = Shriek:GetSpecialValueInt('projectile_width_end')
	if nEndWidth <= 0 then nEndWidth = 300 end

	-- Never channel with an enemy hero on top of Bex unless allies are there to take the hits.
	local nCloseEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 450)
	local nCloseAlly = J.GetAlliesNearLoc(bot:GetLocation(), 700)
	local bSafeToChannel = #nCloseEnemy == 0 or #nCloseAlly >= #nCloseEnemy + 1
	if J.IsRetreating(bot) or botHP < 0.35 or not bSafeToChannel then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	if J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot) then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange * 0.8, nEndWidth, 0, 0)
		if nLocationAoE.count >= 2 then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end

		if IsGoodTarget(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange * 0.8)
		and (botTarget:IsRooted() or J.IsDisabled(botTarget) or botTarget:HasModifier('modifier_bex_eldritch_grasp_latch'))
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	if (J.IsPushing(bot) or J.IsDefending(bot)) and #nEnemyHeroes == 0 and fManaAfter > fManaThreshold1 + 0.2 then
		local nEnemyCreeps = bot:GetNearbyCreeps(nCastRange * 0.7, true)
		if #nEnemyCreeps >= 4 then
			local nLocationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange * 0.7, nEndWidth, 0, 0)
			if nLocationAoE.count >= 4 then
				return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

-- Stop Shriek (bex_shriek_stop, linked to bex_shriek): end the channel early when the cone has
-- nothing left to hit, or when Bex is about to die standing still.
function X.ConsiderShriekStop()
	local hActive = bot:GetCurrentActiveAbility()
	if hActive == nil or hActive:IsNull() or hActive:GetName() ~= 'bex_shriek'
	or not J.CanCastAbility(ShriekStop)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local hp = J.GetHP(bot)
	local tCloseEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 500)
	if hp < 0.25 and #tCloseEnemy > 0 and bot:WasRecentlyDamagedByAnyHero(1.5) then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- In The Howling Mass the shriek is a ring, so only the ring radius matters.
	if bot:HasModifier('modifier_bex_howling_mass') then
		local nRingRadius = Shriek:GetSpecialValueInt('radial_blast_radius')
		if nRingRadius <= 0 then nRingRadius = 550 end
		if #J.GetEnemiesNearLoc(bot:GetLocation(), nRingRadius) == 0 then
			return BOT_ACTION_DESIRE_HIGH
		end
		return BOT_ACTION_DESIRE_NONE
	end

	-- Cone: anything (hero or creep) still in front of Bex and in range keeps the channel.
	local nRange = Shriek:GetCastRange()
	if nRange <= 0 then nRange = 1100 end
	for _, enemyHero in pairs(J.GetEnemiesNearLoc(bot:GetLocation(), nRange)) do
		if J.IsValidHero(enemyHero) and bot:IsFacingLocation(enemyHero:GetLocation(), 30) then
			return BOT_ACTION_DESIRE_NONE
		end
	end
	for _, creep in pairs(bot:GetNearbyCreeps(Min(nRange, 1600), true)) do
		if J.IsValid(creep) and bot:IsFacingLocation(creep:GetLocation(), 30) then
			return BOT_ACTION_DESIRE_NONE
		end
	end

	return BOT_ACTION_DESIRE_HIGH
end

-- D (Scepter): line slam and a tentacle turret that hits the most Mad target in range.
function X.ConsiderTendril()
	if not J.CanCastAbility(Tendril) then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nCastRange = J.GetProperCastRange(false, bot, Tendril:GetCastRange())

	if J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot) then
		local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, 250, 0, 0)
		if nLocationAoE.count >= 2 then
			return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc
		end

		if IsGoodTarget(botTarget) and J.IsInRange(bot, botTarget, nCastRange) then
			return BOT_ACTION_DESIRE_HIGH, J.GetCorrectLoc(botTarget, 0.5)
		end
	end

	if J.IsDefending(bot) and #nEnemyHeroes > 0 then
		for _, enemyHero in pairs(nEnemyHeroes) do
			if IsGoodTarget(enemyHero) and J.IsInRange(bot, enemyHero, nCastRange) then
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation()
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE, 0
end

-- R: roll into the enemy team (barrier, free pathing, slow immunity), or roll out of a gank.
function X.ConsiderHowlingMass()
	if bInMass or not J.CanCastAbility(HowlingMass) then
		return BOT_ACTION_DESIRE_NONE
	end

	if J.IsInTeamFight(bot, 1200) then
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 900)
		local nCount = 0
		for _, enemyHero in pairs(nInRangeEnemy) do
			if IsGoodTarget(enemyHero) then nCount = nCount + 1 end
		end
		if nCount >= 2 then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if J.IsGoingOnSomeone(bot) then
		if IsGoodTarget(botTarget)
		and J.IsInRange(bot, botTarget, 700)
		and not J.IsInRange(bot, botTarget, 250)
		and #J.GetAlliesNearLoc(bot:GetLocation(), 1200) >= 2
		and (J.IsChasingTarget(bot, botTarget) or J.GetHP(botTarget) < 0.5)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Escape: the barrier and slow immunity carry Bex out.
	if J.IsRetreating(bot) and not J.IsRealInvisible(bot) and botHP < 0.45 then
		for _, enemyHero in pairs(nEnemyHeroes) do
			if J.IsValidHero(enemyHero)
			and J.IsInRange(bot, enemyHero, 700)
			and bot:WasRecentlyDamagedByHero(enemyHero, 2.0)
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

-- Engorge (only in The Howling Mass): swallow the enemies around the ball.
function X.ConsiderEngorge()
	if not bInMass or not J.CanCastAbility(Engorge) then
		return BOT_ACTION_DESIRE_NONE
	end

	local nRadius = Engorge:GetSpecialValueInt('radius')
	if nRadius <= 0 then nRadius = 350 end

	local nCount = 0
	for _, enemyHero in pairs(J.GetEnemiesNearLoc(bot:GetLocation(), nRadius - 50)) do
		if IsGoodTarget(enemyHero) then
			nCount = nCount + 1
			-- A lone swallow still lifts a channeller or a low target out of the fight.
			if enemyHero:IsChanneling() or J.GetHP(enemyHero) < 0.35 then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	if nCount >= 2 or (nCount >= 1 and J.IsGoingOnSomeone(bot)) then
		return BOT_ACTION_DESIRE_HIGH
	end

	return BOT_ACTION_DESIRE_NONE
end

return X
