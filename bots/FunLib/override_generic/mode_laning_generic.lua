--------------------------------------------------------------------
-- mode_laning_generic.lua (override for weak/buggy heroes)
--------------------------------------------------------------------
local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy')

BotsInit = require( "game/botsinit" )
local X = BotsInit.CreateGeneric()

local bot = GetBot()

function X.OnStart() end
function X.OnEnd() end

local assignedLane
local lastAssignedRole
local tangoDesire, tangoTarget, tangoSlot
local fNextMovementTime = 0

function X.GetBotTargetLane()
	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then
		return LANE_MID
	end
	local pid = bot:GetPlayerID()
	if pid ~= nil and J.Role._laneOverrides ~= nil and J.Role._laneOverrides[pid] ~= nil then
		assignedLane = J.Role._laneOverrides[pid]
		return assignedLane
	end
	local curPos = J.GetPosition(bot)
	if assignedLane ~= nil and lastAssignedRole == curPos then
		return assignedLane
	end
	lastAssignedRole = curPos
	if GetTeam() == TEAM_RADIANT then
		if curPos == 2 then assignedLane = LANE_MID
		elseif curPos == 1 or curPos == 5 then assignedLane = LANE_BOT
		elseif curPos == 3 or curPos == 4 then assignedLane = LANE_TOP
		end
	else
		if curPos == 2 then assignedLane = LANE_MID
		elseif curPos == 1 or curPos == 5 then assignedLane = LANE_TOP
		elseif curPos == 3 or curPos == 4 then assignedLane = LANE_BOT
		end
	end
	return assignedLane or bot:GetAssignedLane()
end

GetBotTargetLane = X.GetBotTargetLane

function X.GetDesire()
	if Strategy.EvaluateLaningThreat(bot).posture == "critical" then
		return BOT_MODE_DESIRE_NONE
	end
	tangoDesire, tangoTarget = ConsiderTango()
	if tangoDesire > 0 then
		return BOT_MODE_DESIRE_ABSOLUTE
	end

	assignedLane = X.GetBotTargetLane()

	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then return 1 end

	local currentTime = DotaTime()
	local botLV = bot:GetLevel()

	if GetGameMode() == 23 then currentTime = currentTime * 1.65 end
	if currentTime <= 10 then return 0.268 end
	if currentTime <= 9 * 60 and botLV <= 7 then return 0.446 end
	if currentTime <= 12 * 60 and botLV <= 11 then return 0.369 end
	if botLV <= 15 and J.GetCoresAverageNetworth() < 12000 then return 0.228 end

	return BOT_MODE_DESIRE_VERYLOW
end

--------------------------------------------------------------------
-- Think (reference structure with local additions)
--------------------------------------------------------------------
function X.Think()
	if not bot:IsAlive() or J.CanNotUseAction(bot) or bot:IsUsingAbility() or bot:IsChanneling() or bot:IsDisarmed() then return end

	local botAttackRange = bot:GetAttackRange()
	local botAssignedLane = X.GetBotTargetLane()
	local nAllyCreeps = bot:GetNearbyLaneCreeps(1200, false)
	local nEnemyCreeps = bot:GetNearbyLaneCreeps(1200, true)
	local tEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	local tEnemyTowers = bot:GetNearbyTowers(1200, true)

	-- Tango usage (local addition)
	if tangoDesire and tangoDesire > 0 and tangoTarget then
		local hItem = bot:GetItemInSlot(tangoSlot)
		bot:Action_UseAbilityOnTree(hItem, tangoTarget)
		return
	end

	-- Safety: state-aware bilateral threat assessment + enemy tower targeting
	local threat = Strategy.EvaluateLaningThreat(bot)
	local botHp = J.GetHP(bot)
	if (J.IsValidBuilding(tEnemyTowers[1]) and tEnemyTowers[1]:GetAttackTarget() == bot)
	or threat.posture == "critical" then
		local safeLoc = GetLaneFrontLocation(GetTeam(), botAssignedLane, -850)
		bot:Action_MoveToLocation(safeLoc)
		return
	end

	-- Drop tower aggro (reference pattern)
	if bot:WasRecentlyDamagedByTower(1.0) and #nEnemyCreeps > 0 then
		local nEnemyTowersClose = bot:GetNearbyTowers(750, true)
		if #nEnemyTowersClose > 0 then
			for _, creep in pairs(nEnemyCreeps) do
				if J.IsValid(creep) and GetUnitToUnitDistance(creep, nEnemyTowersClose[1]) < 700 then
					bot:Action_AttackUnit(creep, true)
					return
				end
			end
		end
	end

	-- Stay away from enemy tower if few creeps
	if J.IsValidBuilding(tEnemyTowers[1]) then
		local dist = GetUnitToUnitDistance(bot, tEnemyTowers[1])
		if dist < 800 and #nEnemyCreeps < 3 then
			bot:Action_MoveToLocation(J.VectorAway(bot:GetLocation(), tEnemyTowers[1]:GetLocation(), 800))
			return
		end
	end

	local bSupport = J.GetPosition(bot) >= 4

	-- Supports deny first and leave the last hits to their core.
	if bSupport then
		local denyCreep = GetBestDenyCreep(nAllyCreeps)
		if J.IsValid(denyCreep) then
			bot:Action_AttackUnit(denyCreep, true)
			return
		end
	end

	-- Last-hit with support suppression (reference: lane partner check)
	local hitCreep = GetBestLastHitCreep(nEnemyCreeps)
	if J.IsValid(hitCreep) then
		local bCanLastHit
		if bSupport then
			-- Supports only farm when no core is nearby to take the creep.
			bCanLastHit = not J.IsThereNonSelfCoreNearby(1000)
		else
			local nLanePartner = J.GetLanePartner(bot)
			-- Support defers to core lane partner if partner is alive and nearby
			bCanLastHit = (
				nLanePartner == nil
				or J.IsCore(bot)
				or (not J.IsCore(bot) and J.IsCore(nLanePartner)
					and (not nLanePartner:IsAlive() or not J.IsInRange(bot, nLanePartner, 800)))
			)
		end

		local unsafeNearKiller = (threat.posture == "cautious" and threat.dangerousEnemy ~= nil and threat.lethalRatio >= 0.55)
			and GetUnitToUnitDistance(hitCreep, threat.dangerousEnemy) <= 360
			and GetUnitToUnitDistance(bot, hitCreep) > botAttackRange + 40

		if bCanLastHit and not unsafeNearKiller then
			if GetUnitToUnitDistance(bot, hitCreep) > botAttackRange then
				bot:Action_MoveToUnit(hitCreep)
			else
				bot:Action_AttackUnit(hitCreep, true)
			end
			return
		end
	end

	-- Deny (cores; supports already checked above)
	if not bSupport then
		local denyCreep = GetBestDenyCreep(nAllyCreeps)
		if J.IsValid(denyCreep) then
			bot:Action_AttackUnit(denyCreep, true)
			return
		end
	end

	-- Support harass: only when few enemy creeps nearby AND posture is confident
	local nCloseEnemyCreeps = bot:GetNearbyLaneCreeps(600, true)
	if threat.posture == "confident" and #nCloseEnemyCreeps <= 1 and not J.IsCore(bot) then
		local harassTarget = GetHarassTarget(tEnemyHeroes)
		if J.IsValidHero(harassTarget) then
			bot:Action_AttackUnit(harassTarget, true)
			return
		end
	end

	-- Positioning (state-aware posture offset)
	local desiredOffset
	if botAttackRange <= 300 then
		if threat.posture == "confident" then
			desiredOffset = 265
		elseif threat.outnumbered or threat.enemyLvlLead >= 2 or threat.lethalRatio >= 0.60 then
			desiredOffset = 460
		else
			desiredOffset = 395
		end
	else
		desiredOffset = (threat.posture == "cautious")
			and Clamp(botAttackRange * 0.88, 380, 560)
			or Clamp(botAttackRange * 0.78, 300, 480)
	end

	local fLaneFrontAmount = GetLaneFrontAmount(GetTeam(), botAssignedLane, false)
	local fLaneFrontAmount_enemy = GetLaneFrontAmount(GetOpposingTeam(), botAssignedLane, false)

	local target_loc = GetLaneFrontLocation(GetTeam(), botAssignedLane, -desiredOffset)
	if fLaneFrontAmount_enemy < fLaneFrontAmount then
		target_loc = GetLaneFrontLocation(GetOpposingTeam(), botAssignedLane, -desiredOffset)
	end

	if DotaTime() >= fNextMovementTime then
		local dAnchor = GetUnitToLocationDistance(bot, target_loc)
		bot:Action_MoveToLocation(target_loc + RandomVector(85))
		fNextMovementTime = DotaTime() + (dAnchor > 170 and RandomFloat(0.28, 0.50) or RandomFloat(0.95, 1.55))
	end
end

--------------------------------------------------------------------
-- Helper functions
--------------------------------------------------------------------
function GetBestLastHitCreep(hCreepList)
	local attackDamage = bot:GetAttackDamage()
	if bot:GetItemSlotType(bot:FindItemSlot("item_quelling_blade")) == ITEM_SLOT_TYPE_MAIN then
		if bot:GetAttackRange() > 310 or bot:GetUnitName() == "npc_dota_hero_templar_assassin" then
			attackDamage = attackDamage + 4
		else
			attackDamage = attackDamage + 8
		end
	end

	for _, creep in pairs(hCreepList) do
		if J.IsValid(creep) and J.CanBeAttacked(creep) then
			local nDelay = J.GetAttackProDelayTime(bot, creep)
			if J.WillKillTarget(creep, attackDamage, DAMAGE_TYPE_PHYSICAL, nDelay) then
				return creep
			end
		end
	end
	return nil
end

function GetBestDenyCreep(hCreepList)
	local fallbackCreep = nil
	for _, creep in pairs(hCreepList) do
		if J.IsValid(creep)
		and J.GetHP(creep) < 0.49
		and J.CanBeAttacked(creep)
		and creep:GetHealth() <= bot:GetAttackDamage()
		and string.find(creep:GetUnitName(), 'npc_dota_creep_')
		then
			-- Prefer a deny that can be executed immediately; otherwise keep
			-- the first valid creep as a fallback.
			if GetUnitToUnitDistance(bot, creep) <= bot:GetAttackRange() + 100 then
				return creep
			end
			if fallbackCreep == nil then fallbackCreep = creep end
		end
	end
	return fallbackCreep
end

function GetHarassTarget(hEnemyList)
	for _, enemyHero in pairs(hEnemyList) do
		if J.IsValidHero(enemyHero)
		and J.IsInRange(bot, enemyHero, bot:GetAttackRange() + 150)
		and J.CanBeAttacked(enemyHero)
		and not J.IsSuspiciousIllusion(enemyHero)
		then
			return enemyHero
		end
	end
	return nil
end

function GetFurthestEnemyAttackRange(enemyList)
	local attackRange = 0
	for _, enemy in pairs(enemyList) do
		if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) then
			local enemyAttackRange = enemy:GetAttackRange()
			if enemyAttackRange > attackRange then
				attackRange = enemyAttackRange
			end
		end
	end
	return attackRange
end

function ConsiderTango()
	if bot:HasModifier('modifier_tango_heal') then return BOT_ACTION_DESIRE_NONE, nil end

	tangoDesire = 0
	tangoSlot = J.FindItemSlotNotInNonbackpack(bot, "item_tango")
	if tangoSlot < 0 then
		tangoSlot = J.FindItemSlotNotInNonbackpack(bot, "item_tango_single")
	end
	if tangoSlot >= 0
	and bot:OriginalGetMaxHealth() - bot:OriginalGetHealth() > 250
	and J.GetHP(bot) > 0.15
	and not J.IsAttacking(bot)
	and not bot:WasRecentlyDamagedByAnyHero(2) then
		local trees = bot:GetNearbyTrees(800)
		local targetTree = trees[1]
		local nearEnemyList = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)
		local nearestEnemy = nearEnemyList[1]
		local nearTowerList = bot:GetNearbyTowers(1400, true)
		local nearestTower = nearTowerList[1]
		if targetTree ~= nil then
			local targetTreeLoc = GetTreeLocation(targetTree)
			if IsLocationVisible(targetTreeLoc)
			and IsLocationPassable(targetTreeLoc)
			and (#nearEnemyList == 0 or GetUnitToLocationDistance(bot, targetTreeLoc) * 1.6 < GetUnitToUnitDistance(bot, nearestEnemy))
			and (#nearTowerList == 0 or GetUnitToLocationDistance(nearestTower, targetTreeLoc) > 920)
			then
				return BOT_ACTION_DESIRE_HIGH, targetTree
			end
		end
	end
	return BOT_ACTION_DESIRE_NONE
end

return X
