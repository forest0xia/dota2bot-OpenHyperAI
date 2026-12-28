local Customize = require(GetScriptDirectory() .. '/Customize/general')
local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')
local FarmMobility = require(GetScriptDirectory() .. '/FunLib/farm/farm_mobility')
local FarmSafety = require(GetScriptDirectory() .. '/FunLib/farm/farm_safety')

local M = {}

local DEFAULT_FARM_STATE_NONE = 0
local DEFAULT_FARM_STATE_FARM = 1
local DEFAULT_RB = Vector(-7174.000000, -6671.00000, 0.000000)
local DEFAULT_DB = Vector(7023.000000, 6450.000000, 0.000000)

function M.Think(bot, state, deps)
	local mobility = (deps and deps.FarmMobility) or FarmMobility
	local safety = (deps and deps.FarmSafety) or FarmSafety
	local FARM_STATE_NONE = (deps and deps.FARM_STATE_NONE) or DEFAULT_FARM_STATE_NONE
	local FARM_STATE_FARM = (deps and deps.FARM_STATE_FARM) or DEFAULT_FARM_STATE_FARM
	local RB = (deps and deps.RB) or DEFAULT_RB
	local DB = (deps and deps.DB) or DEFAULT_DB

	if J.CanNotUseActionExceptQueue(bot) then return end
	if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "farm") then return end
	state.sec = math.floor(DotaTime()) % 60
	if state.runMode
	then
		if not bot:IsInvisible() and bot:GetLevel() >= 15
			and not bot:HasModifier('modifier_medusa_stone_gaze_facing')
		then
			local botAttackRange = bot:GetAttackRange()
			if botAttackRange > 1400 then botAttackRange = 1400 end
			local runModeAllies = bot:GetNearbyHeroes(900, false, BOT_MODE_NONE)
			local runModeEnemyHeroes = bot:GetNearbyHeroes(botAttackRange + 50, true, BOT_MODE_NONE)
			if J.IsValid(runModeEnemyHeroes[1])
				and #runModeAllies >= 2
				and not runModeEnemyHeroes[1]:IsAttackImmune()
				and state.botName ~= "npc_dota_hero_bristleback"
				and J.GetDistanceFromEnemyFountain(bot) > 2200
			then
				bot:Action_AttackUnit(runModeEnemyHeroes[1], true)
				return
			end
			local runModeBarracks = bot:GetNearbyBarracks(botAttackRange + 150, true)
			if J.IsValid(runModeBarracks[1])
				and not bot:WasRecentlyDamagedByAnyHero(1.0)
				and not runModeBarracks[1]:IsAttackImmune()
				and not runModeBarracks[1]:IsInvulnerable()
				and not runModeBarracks[1]:HasModifier("modifier_fountain_glyph")
				and not runModeBarracks[1]:HasModifier("modifier_invulnerable")
				and not runModeBarracks[1]:HasModifier("modifier_backdoor_protection_active")
			then
				bot:Action_AttackUnit(runModeBarracks[1], true)
				return
			end
		end
		if J.IsInAllyArea(bot) or J.GetDistanceFromEnemyFountain(bot) < 2600
		then
			if bot:GetTeam() == TEAM_RADIANT
			then
				bot:Action_MoveToLocation(RB)
				return
			else
				bot:Action_MoveToLocation(DB)
				return
			end
		else
			if bot:GetTeam() == TEAM_RADIANT
			then
				local mLoc = J.GetLocationTowardDistanceLocation(bot, DB, -700)
				bot:Action_MoveToLocation(mLoc)
				return
			else
				local mLoc = J.GetLocationTowardDistanceLocation(bot, RB, -700)
				bot:Action_MoveToLocation(mLoc)
				return
			end
		end
	end

	-- Ability-specific farm range detection
	local nEffectiveRange = bot:GetAttackRange()
	local StaticRemnant = bot:GetAbilityByName('storm_spirit_static_remnant')
	local Firefly = bot:GetAbilityByName('batrider_firefly')
	local ShadowWave = bot:GetAbilityByName('dazzle_shadow_wave')
	local InnerFire = bot:GetAbilityByName('huskar_inner_fire')
	if J.CanCastAbility(StaticRemnant) then
		nEffectiveRange = StaticRemnant:GetSpecialValueInt('static_remnant_radius')
	elseif J.CanCastAbility(Firefly) or bot:HasModifier('modifier_batrider_firefly') then
		nEffectiveRange = Firefly:GetSpecialValueInt('radius')
	elseif J.CanCastAbility(ShadowWave) then
		nEffectiveRange = ShadowWave:GetSpecialValueInt('damage_radius')
	elseif J.CanCastAbility(InnerFire) then
		nEffectiveRange = InnerFire:GetSpecialValueInt('radius')
	end

	state.hLaneCreepList = bot:GetNearbyLaneCreeps(1250, true) -- always refresh to avoid stale data
	if state.hLaneCreepList ~= nil and #state.hLaneCreepList > 0 and J.IsValid(state.hLaneCreepList[1]) then
		-- Yield lane creeps to nearby human allies (pos 3+ unless no other core nearby)
		local bHumanNearby = false
		for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
			if J.IsValidHero(ally) and not ally:IsBot() and GetUnitToUnitDistance(bot, ally) <= 700 then
				bHumanNearby = true
				break
			end
		end
		if bHumanNearby and J.GetPosition(bot) > 2 and (J.GetPosition(bot) >= 4 or J.IsThereNonSelfCoreNearby(700)) then
			local allyCreeps = bot:GetNearbyLaneCreeps(900, false)
			local denyTarget = nil
			for _, c in ipairs(allyCreeps) do
				if J.IsValid(c)
				and c:GetHealth() < 0.5 * c:GetMaxHealth()
				and c:GetTeam() == bot:GetTeam()
				and string.find(c:GetUnitName(), 'npc_dota_creep_')
				then
					if denyTarget == nil or c:GetHealth() < denyTarget:GetHealth() then
						denyTarget = c
					end
				end
			end
			if J.IsValid(denyTarget) then
				bot:SetTarget(denyTarget)
				bot:Action_AttackUnit(denyTarget, true)
				return
			end
			local nNeutrals = bot:GetNearbyNeutralCreeps(800)
			local bHumanFarmingHere = false
			for _, ally2 in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
				if J.IsValidHero(ally2) and not ally2:IsBot()
				and #nNeutrals > 0
				and GetUnitToUnitDistance(ally2, nNeutrals[1]) <= 700 then
					bHumanFarmingHere = true
					break
				end
			end
			if #nNeutrals > 0 and not bHumanFarmingHere then
				bot:Action_AttackUnit(nNeutrals[1], true)
				return
			end
			bot:Action_MoveToLocation(GetLaneFrontLocation(GetTeam(), bot:GetAssignedLane(), -400))
			return
		end
		local farmTarget = J.Site.GetFarmLaneTarget(state.hLaneCreepList)
		local nSearchRange = bot:GetAttackRange() + 180
		if nSearchRange > 1600 then nSearchRange = 1600 end
		local nNeutrals = bot:GetNearbyNeutralCreeps(nSearchRange)
		if J.IsValid(farmTarget) and (#nNeutrals == 0 or state.preferedCamp == nil) then
			if farmTarget:GetTeam() ~= bot:GetTeam() then
				local nEnemyTowers = bot:GetNearbyTowers(1600, true)
				if J.IsValidBuilding(nEnemyTowers[1]) then
					if nEnemyTowers[1]:GetAttackTarget() == bot or bot:WasRecentlyDamagedByTower(5.0)
					or (GetUnitToUnitDistance(farmTarget, nEnemyTowers[1]) < 800
						and not Strategy.HasSafeTowerCreepCushion(bot, nEnemyTowers[1])
						and not Strategy.CanTankTowerDamage(bot, nEnemyTowers[1])) then
						bot:Action_MoveToLocation(J.VectorAway(bot:GetLocation(), nEnemyTowers[1]:GetLocation(), 950))
						return
					end
				end

				local nFarmRange = math.max(nEffectiveRange, bot:GetAttackRange())
				if GetUnitToUnitDistance(bot, farmTarget) > nFarmRange then
					bot:Action_MoveToLocation(farmTarget:GetLocation())
					return
				else
					bot:Action_AttackUnit(farmTarget, true)
					return
				end
			end
		end
	end

	-- During early/mid-early laning unclaimed-wave catch, Pos 4/5 never fall through into jungle camps
	if J.GetPosition(bot) >= 4 and (J.IsInLaningPhase() or DotaTime() < (J.IsModeTurbo() and 7 * 60 or 12 * 60)) then
		return
	end

	bot._farm_repick_at = bot._farm_repick_at or 0
	if GameTime() >= (bot._farm_repick_at or 0) then
		bot._farm_repick_at = GameTime() + 1.0

		local old = state.preferedCamp
		if old then
			local oldDist = old and GetUnitToLocationDistance(bot, old.cattr.location) or 9e9

			local avail = J.Role['availableCampTable']
			local nearest = J.Site.GetClosestNeutralSpwan(bot, avail)

			if nearest then
				local newDist = GetUnitToLocationDistance(bot, nearest.cattr.location)
				-- switch if we save >200 units and danger isn't worse; supports never repick into a core's camp
				local supBlocked = false
				if J.GetPosition(bot) >= 4 then
					for _, ally in pairs(J.GetAlliesNearLoc(nearest.cattr.location, 1800)) do
						if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() and (J.IsCore(ally) or not ally:IsBot()) then
							supBlocked = true
							break
						end
					end
				end
				if not supBlocked and newDist + 200 < oldDist and not J.Site.IsCampDangerous(bot, nearest) then
					state.preferedCamp = nearest
				end
			end
		else
			state.preferedCamp = J.Site.GetClosestNeutralSpwan(bot, state.availableCamp)
		end
	end

	if state.preferedCamp == nil then state.preferedCamp = J.Site.GetClosestNeutralSpwan(bot, state.availableCamp) end
	if state.preferedCamp ~= nil then
		local targetFarmLoc = state.preferedCamp.cattr.location
		local cDist = GetUnitToLocationDistance(bot, targetFarmLoc)
		local nNeutrals = bot:GetNearbyCreeps(900, true)

		-- Don't steal farm from an ally already at this camp
		local nAllyNearCamp = J.GetAlliesNearLoc(targetFarmLoc, 800)
		local bAllyFarming = false
		for _, ally in pairs(nAllyNearCamp) do
			if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion()
			and J.IsFarming(ally) and J.IsAttacking(ally) then
				bAllyFarming = true
				break
			end
		end
		-- Supports always yield camps near allied cores regardless of momentary attack state
		if not bAllyFarming and J.GetPosition(bot) >= 4 then
			for _, ally in pairs(nAllyNearCamp) do
				if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() and J.IsCore(ally) then
					bAllyFarming = true
					break
				end
			end
		end
		if bAllyFarming and cDist > 400 then
			-- Pick a different camp instead
			J.Role['availableCampTable'], state.preferedCamp = J.Site.UpdateAvailableCamp(bot, state.preferedCamp, J.Role['availableCampTable'])
			state.availableCamp = J.Role['availableCampTable']
			state.preferedCamp = J.Site.GetClosestNeutralSpwan(bot, state.availableCamp)
			if state.preferedCamp == nil then return end
			targetFarmLoc = state.preferedCamp.cattr.location
			cDist = GetUnitToLocationDistance(bot, targetFarmLoc)
			nNeutrals = bot:GetNearbyCreeps(900, true)
		end

		-- Do not steal camps that a human ally is actively farming
		local nearestNeutral = nil
		local nearestDist = 99999
		for _, neutral in ipairs(nNeutrals) do
			if J.IsValid(neutral) and neutral:GetTeam() == TEAM_NEUTRAL then
				local d = GetUnitToUnitDistance(bot, neutral)
				if d < nearestDist then
					nearestDist = d
					nearestNeutral = neutral
				end
			end
		end
		if nearestNeutral ~= nil then
			for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
				if J.IsValidHero(ally) and not ally:IsBot()
				and GetUnitToUnitDistance(ally, nearestNeutral) <= 700 then
					return
				end
			end
		end

		-- Alchemist Radiance Double-Camp Farming & Opportunistic :53 Double-Stacking:
		-- Pull adjacent neutral camp into Acid Spray midpoint so both camps burn simultaneously!
		if state.botName == 'npc_dota_hero_alchemist' and J.HasItem(bot, 'item_radiance') then
			local okAlch, alchLib = pcall(require, GetScriptDirectory() .. '/BotLib/hero_alchemist')
			if okAlch and alchLib ~= nil and type(alchLib.GetRadianceDoubleCampMove) == "function" then
				local doubleLoc = alchLib.GetRadianceDoubleCampMove(bot)
				if doubleLoc ~= nil then
					bot:Action_MoveToLocation(doubleLoc)
					return
				end
			end
		end

		if #nNeutrals >= 3 and cDist <= 600 and cDist > 240
		   and (bot:GetLevel() >= 10 or not nNeutrals[1]:IsAncientCreep())
		then state.farmState = FARM_STATE_FARM end

		if state.farmState == FARM_STATE_NONE
		   and (J.IsValid(nNeutrals[1]) or #nNeutrals > 1)
		   and not J.IsRoshan(nNeutrals[1])
		   and (bot:GetLevel() >= 10 or not nNeutrals[1]:IsAncientCreep())
		then
			if GetUnitToUnitDistance(bot, nNeutrals[1]) < bot:GetAttackRange() + 150
				and J.HasNotActionLast(4.0, 'creep')
			then
				J.Role['availableCampTable'] = J.Site.UpdateCommonCamp(nNeutrals[1], J.Role['availableCampTable'])
			end

			-- Use ability-specific range for neutral farming too
			local nFarmRange = math.max(nEffectiveRange, bot:GetAttackRange())
			local farmTarget = J.Site.FindFarmNeutralTarget(nNeutrals)
			if J.IsValid(farmTarget)
			then
				bot:SetTarget(farmTarget)
				bot:Action_AttackUnit(farmTarget, true)
				return
			elseif J.IsValid(nNeutrals[1]) then
				bot:SetTarget(nNeutrals[1])
				bot:Action_AttackUnit(nNeutrals[1], true)
				return
			end

		elseif state.farmState == FARM_STATE_NONE
				and (#nNeutrals == 0 and GetUnitToLocationDistance(bot, targetFarmLoc) < 600)
				and cDist > 240
				and (not safety.IsLocCanBeSeen(bot, targetFarmLoc) or cDist > 600)
		then
			if J.IsValid(state.hLaneCreepList[1])
			then
				bot:Action_MoveToLocation(state.hLaneCreepList[1]:GetLocation())
				return
			end

			if mobility.CouldBlink(bot, state.botName, targetFarmLoc) then return end

			if mobility.CouldBlade(bot, targetFarmLoc) then return end

			bot:Action_MoveToLocation(targetFarmLoc)
			return
		else
			local neutralCreeps = bot:GetNearbyCreeps(1000, true)

			if #neutralCreeps >= 2 then
				state.farmState = FARM_STATE_FARM

				local farmTarget = J.Site.FindFarmNeutralTarget(neutralCreeps)
				if J.IsValid(farmTarget)
				then
					bot:SetTarget(farmTarget)
					bot:Action_AttackUnit(farmTarget, true)
					return
				end

			elseif (safety.IsLocCanBeSeen(bot, targetFarmLoc) and cDist <= 600) or cDist <= 240
			then
				state.farmState = FARM_STATE_NONE
				J.Role['availableCampTable'], state.preferedCamp = J.Site.UpdateAvailableCamp(bot, state.preferedCamp, J.Role['availableCampTable'])
				state.availableCamp = J.Role['availableCampTable']
				state.preferedCamp  = J.Site.GetClosestNeutralSpwan(bot, state.availableCamp)

				local farmTarget = J.Site.FindFarmNeutralTarget(neutralCreeps)
				if J.IsValid(farmTarget)
				then
					bot:SetTarget(farmTarget)
					bot:Action_AttackUnit(farmTarget, true)
					return
				end
			else
				local farmTarget = J.Site.FindFarmNeutralTarget(neutralCreeps)
				if J.IsValid(farmTarget)
				then
					bot:SetTarget(farmTarget)
					bot:Action_AttackUnit(farmTarget, true)
					return
				end

				if cDist > 200 then bot:Action_MoveToLocation(targetFarmLoc) return end
			end
		end
	end

	bot:Action_MoveToLocation((RB + DB) / 2)
	return
end

return M
