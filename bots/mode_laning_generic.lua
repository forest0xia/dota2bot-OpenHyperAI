local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy')

local Version      = require(GetScriptDirectory()..'/FunLib/version')
local Localization = require(GetScriptDirectory()..'/FunLib/localization')


local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local nAllyCreeps = nil
local nEnemyCreeps = nil
local nFurthestEnemyAttackRange = 0
local nInRangeEnemy = nil
local botAssignedLane = nil
local botAttackRange = bot:GetAttackRange()
local attackDamage = bot:GetAttackDamage()
local tangoDesire, tangoTarget, tangoSlot = 0, nil, -1
local fNextLaneMoveTime = -100

local function ConsiderLaningTango()
	if bot:HasModifier('modifier_tango_heal') then return BOT_ACTION_DESIRE_NONE, nil, -1 end
	local slot = J.FindItemSlotNotInNonbackpack(bot, "item_tango")
	if slot < 0 then
		slot = J.FindItemSlotNotInNonbackpack(bot, "item_tango_single")
	end
	if slot >= 0
	and bot:OriginalGetMaxHealth() - bot:OriginalGetHealth() > 250
	and J.GetHP(bot) > 0.15
	and not J.IsAttacking(bot)
	and not bot:WasRecentlyDamagedByAnyHero(2) then
		local trees = bot:GetNearbyTrees(800)
		local targetTree = trees and trees[1] or nil
		local nearEnemyList = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE)
		local nearestEnemy = nearEnemyList and nearEnemyList[1] or nil
		local nearTowerList = bot:GetNearbyTowers(1400, true)
		local nearestTower = nearTowerList and nearTowerList[1] or nil
		if targetTree ~= nil then
			local targetTreeLoc = GetTreeLocation(targetTree)
			if IsLocationVisible(targetTreeLoc)
			and IsLocationPassable(targetTreeLoc)
			and (#nearEnemyList == 0 or GetUnitToLocationDistance(bot, targetTreeLoc) * 1.6 < GetUnitToUnitDistance(bot, nearestEnemy))
			and (#nearTowerList == 0 or GetUnitToLocationDistance(nearestTower, targetTreeLoc) > 920)
			then
				return BOT_ACTION_DESIRE_HIGH, targetTree, slot
			end
		end
	end
	return BOT_ACTION_DESIRE_NONE, nil, -1
end

-- Positions 1-3 are cores (the carry and solo laners).
local function IsCoreRole()
	return J.GetPosition(bot) <= 3
end

-- Positions 4 and 5 are supports. They should deny creeps for their core
-- instead of competing with the core for last hits.
local function IsSupportRole()
	return J.GetPosition(bot) >= 4
end

-- When a human player is supporting, the AI cores in the lane should farm
-- more actively (both last hits and denies).
local function IsHumanSupportOnTeam()
	return J.IsPosxHuman(4) or J.IsPosxHuman(5)
end
local nH, enemyBots = J.Utils.NumHumanBotPlayersInTeam(GetOpposingTeam())
local teamHumans, teamBots = J.Utils.NumHumanBotPlayersInTeam(GetTeam())

-- Announcer state
local hasPickedOneAnnouncer      = false
local lastAnnouncePrintedTime    = 0
local numberAnnouncePrinted      = 1
local announcementGapSeconds     = 6
local isChangePosMessageDone     = false

-- All heroes (including Valve-missing-"Bot"-KV heroes like Marci, Primal Beast, Muerta,
-- Dark Willow, Hoodwink, Kez, Io, Elder Titan) run directly through this unified Lua laning engine!
function GetDesire()
	PickOneAnnouncer()
	AnnounceMessages()

	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return BOT_MODE_DESIRE_NONE end
	local botLV = bot:GetLevel()
	local currentTime = DotaTime()

	botAttackRange = bot:GetAttackRange()
	nAllyCreeps = bot:GetNearbyLaneCreeps(1200, false)
	nEnemyCreeps = bot:GetNearbyLaneCreeps(1200, true)
	nInRangeEnemy = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	nFurthestEnemyAttackRange = GetFurthestEnemyAttackRange(nInRangeEnemy)
	-- aba_global_overrides syncs bot:GetAssignedLane() directly with Role.RoleAssignment / !pos swaps!
	botAssignedLane = bot:GetAssignedLane()
	attackDamage = bot:GetAttackDamage()
	if bot:GetItemSlotType(bot:FindItemSlot("item_quelling_blade")) == ITEM_SLOT_TYPE_MAIN then
		if bot:GetAttackRange() > 310 or bot:GetUnitName() == "npc_dota_hero_templar_assassin" then
			attackDamage = attackDamage + 4
		else
			attackDamage = attackDamage + 8
		end
	end

	if GetGameMode() == 23 then currentTime = currentTime * 1.65 end
	if currentTime < 0 then return BOT_ACTION_DESIRE_NONE end

	if J.GetEnemiesAroundAncient(bot, 3200) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

	-- State-aware bilateral threat assessment (numbers, 3s enemy burst + 2s creep aggro vs HP+regen,
	-- level lead, allied tower aura): yield immediately to RETREAT on "critical" lethal threat,
	-- while NEVER shutting off laning over a stray poke in a "confident" lane!
	local laningThreat = Strategy.EvaluateLaningThreat(bot)
	if laningThreat.posture == "critical" then
		return BOT_MODE_DESIRE_NONE
	end

	-- Yield cleanly when Tormentor, Roshan, or a committed team push campaign is active
	if Strategy.GetTormentorLockLevel() == "hard"
	or Strategy.IsRoshanCommitted()
	or Strategy.ShouldJoinPushCampaign(bot)
	or J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return BOT_MODE_DESIRE_NONE
	end

	tangoDesire, tangoTarget, tangoSlot = ConsiderLaningTango()
	if tangoDesire > 0 and J.IsInLaningPhase() then
		return BOT_MODE_DESIRE_HIGH
	end

	-- Active laning last-hit & deny boost for ALL roles (cores actively deny too when no enemy LH is immediate!)
	-- Supports NEVER compete with a nearby allied core (<=1200u) for lane last hits during laning phase!
	if J.IsInLaningPhase() then
		local canCheckLH = IsCoreRole() or not J.IsThereNonSelfCoreNearby(1200)
		local hitCreep, moveToCreep = nil, false
		if canCheckLH then
			hitCreep, moveToCreep = GetBestLastHitCreep(nEnemyCreeps)
			if J.IsValid(hitCreep) and laningThreat.posture == "cautious" and laningThreat.dangerousEnemy ~= nil and laningThreat.lethalRatio >= 0.55 then
				if GetUnitToUnitDistance(hitCreep, laningThreat.dangerousEnemy) <= 360 and (moveToCreep or GetUnitToUnitDistance(bot, hitCreep) > botAttackRange + 40) then
					hitCreep = nil
				end
			end
		end
		local denyCreep, moveToDeny = GetBestDenyCreep(nAllyCreeps)
		if J.IsValid(denyCreep) and laningThreat.posture == "cautious" and laningThreat.dangerousEnemy ~= nil and laningThreat.lethalRatio >= 0.55 then
			if GetUnitToUnitDistance(denyCreep, laningThreat.dangerousEnemy) <= 360 and (moveToDeny or GetUnitToUnitDistance(bot, denyCreep) > botAttackRange + 40) then
				denyCreep = nil
			end
		end
		if J.IsValid(hitCreep) or J.IsValid(denyCreep) then
			if IsSupportRole() or J.GetPosition(bot) <= 2 or not J.IsThereNonSelfCoreNearby(700) or J.IsValid(denyCreep) then
				-- Immediate killable CS gets 0.86 lock; immediate killable deny gets 0.82 lock; pre-approach stays 0.72
				if J.IsValid(hitCreep) and not moveToCreep then
					return 0.86
				end
				if J.IsValid(denyCreep) and not moveToDeny then
					return 0.82
				end
				return 0.72
			end
		end
	end

	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then
		return 1
	end

	if currentTime <= 10 then return 0.268 end
	-- Guarantee >=1 ally stays holding each lane during laning phase (higher anchor when sole laner)
	if J.IsInLaningPhase() and Strategy.IsOnlyAllyHoldingLane(bot, botAssignedLane) then
		return 0.52
	end
	if currentTime <= 9 * 60 and botLV <= 7 then return 0.446 end
	if currentTime <= 12 * 60 and botLV <= 11 then return 0.369 end
	if botLV <= 14 and J.GetCoresAverageNetworth() < 7000 then return 0.2 end

	J.Utils.GameStates.passiveLaningTime = true
	return 0.01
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

function GetBestLastHitCreep(hCreepList)
	if hCreepList == nil or #hCreepList == 0 then return nil, false end

	local isMelee = (botAttackRange <= 300)
	local bestKillCreep = nil
	local bestKillScore = 999999
	local bestPrepCreep = nil
	local bestPrepScore = 999999

	for _, creep in pairs(hCreepList) do
		if J.IsValid(creep) and J.CanBeAttacked(creep) then
			local cName = creep:GetUnitName() or ""
			local isHighValue = string.find(cName, "ranged") ~= nil
				or string.find(cName, "flagbearer") ~= nil
				or string.find(cName, "siege") ~= nil
			local cHp = creep:GetHealth()
			local actualDmg = creep:GetActualIncomingDamage(attackDamage, DAMAGE_TYPE_PHYSICAL)
			if actualDmg <= 1 then actualDmg = attackDamage * 0.85 end
			local dist = GetUnitToUnitDistance(bot, creep)
			local nDelay = J.GetAttackProDelayTime(bot, creep)

			-- 1. True immediate kill check: predicted kill with projectile/swing delay OR direct HP <= 1.06x actualDmg
			--    (fallback guarantees we still swing to contest dying creeps even when allied creeps also target them!)
			local directKill = (cHp <= actualDmg * 1.06) and (dist <= botAttackRange + 260)
			local predKill = J.WillKillTarget(creep, attackDamage, DAMAGE_TYPE_PHYSICAL, nDelay)
			if directKill or predKill then
				local sc = cHp + dist * 0.12 - (isHighValue and 90 or 0)
				if sc < bestKillScore then
					bestKillScore = sc
					bestKillCreep = creep
				end
			else
				-- 2. Pre-approach target: creep approaching kill threshold -> step into strike range WITHOUT attacking early!
				local prepMult = isMelee and 2.5 or 1.85
				local shortDelay = math.min(nDelay, 0.9)
				if cHp <= actualDmg * prepMult
				or J.WillKillTarget(creep, attackDamage * 1.8, DAMAGE_TYPE_PHYSICAL, shortDelay) then
					local sc = cHp + dist * 0.18 - (isHighValue and 70 or 0)
					if sc < bestPrepScore then
						bestPrepScore = sc
						bestPrepCreep = creep
					end
				end
			end
		end
	end

	if bestKillCreep ~= nil then
		return bestKillCreep, false
	end
	if bestPrepCreep ~= nil then
		return bestPrepCreep, true
	end
	return nil, false
end

function GetBestDenyCreep(hCreepList)
	if hCreepList == nil or #hCreepList == 0 then return nil, false end

	local isMelee = (botAttackRange <= 300)
	local bestKillCreep = nil
	local bestKillScore = 999999
	local bestPrepCreep = nil
	local bestPrepScore = 999999

	for _, creep in pairs(hCreepList)
	do
		if J.IsValid(creep)
		and J.GetHP(creep) < 0.495
		and J.CanBeAttacked(creep)
		and string.find(creep:GetUnitName() or "", 'npc_dota_creep_')
		then
			local cName = creep:GetUnitName() or ""
			local isHighValue = string.find(cName, "ranged") ~= nil
				or string.find(cName, "flagbearer") ~= nil
			local cHp = creep:GetHealth()
			local actualDmg = creep:GetActualIncomingDamage(attackDamage, DAMAGE_TYPE_PHYSICAL)
			if actualDmg <= 1 then actualDmg = attackDamage * 0.85 end
			local dist = GetUnitToUnitDistance(bot, creep)
			local nDelay = J.GetAttackProDelayTime(bot, creep)

			-- 1. True immediate deny check with exact swing + projectile travel prediction!
			local directKill = (cHp <= actualDmg * 1.08) and (dist <= botAttackRange + 240)
			local predKill = J.WillKillTarget(creep, attackDamage, DAMAGE_TYPE_PHYSICAL, nDelay)
			if directKill or predKill then
				local sc = cHp + dist * 0.12 - (isHighValue and 95 or 0)
				if sc < bestKillScore then
					bestKillScore = sc
					bestKillCreep = creep
				end
			else
				-- 2. Pre-approach target: allied creep dropping into deny range -> step into strike range without hitting early!
				local prepMult = isMelee and 2.1 or 1.65
				local shortDelay = math.min(nDelay, 0.85)
				if cHp <= actualDmg * prepMult
				or J.WillKillTarget(creep, attackDamage * 1.65, DAMAGE_TYPE_PHYSICAL, shortDelay) then
					local sc = cHp + dist * 0.18 - (isHighValue and 75 or 0)
					if sc < bestPrepScore then
						bestPrepScore = sc
						bestPrepCreep = creep
					end
				end
			end
		end
	end

	if bestKillCreep ~= nil then
		return bestKillCreep, false
	end
	if bestPrepCreep ~= nil then
		return bestPrepCreep, true
	end
	return nil, false
end

-- Unconditional Lua Think() for ALL heroes (completely bypasses Valve's broken C++ CDOTA_BotMode_Laning::Think
-- for Marci/Primal Beast/Muerta/Dark Willow/Hoodwink/Kez and guarantees uniform lane & tower discipline!)
function Think()
	if not bot:IsAlive() or J.CanNotUseAction(bot) or bot:IsUsingAbility() or bot:IsChanneling() or bot:IsDisarmed() then return end

	-- 1. Eat Tango if needed
	if tangoDesire and tangoDesire > 0 and tangoTarget ~= nil and tangoSlot >= 0 then
		local hItem = bot:GetItemInSlot(tangoSlot)
		if hItem ~= nil then
			bot:Action_UseAbilityOnTree(hItem, tangoTarget)
			return
		end
	end

	local lane = botAssignedLane or bot:GetAssignedLane()
	local nEnemyTowers = bot:GetNearbyTowers(1100, true)

	-- 2. Safety: state-aware bilateral threat assessment + tower targeting guard
	local towerTargetingUs = nEnemyTowers ~= nil and #nEnemyTowers > 0
		and J.IsValidBuilding(nEnemyTowers[1])
		and nEnemyTowers[1]:GetAttackTarget() == bot
		and not Strategy.CanTankTowerDamage(bot, nEnemyTowers[1])
	local threat = Strategy.EvaluateLaningThreat(bot)
	local botHp = J.GetHP(bot)
	if towerTargetingUs or threat.posture == "critical" then
		local safeLoc = GetLaneFrontLocation(GetTeam(), lane, -850)
		bot:Action_MoveToLocation(safeLoc)
		return
	end

	-- 2b. Preserve an in-progress last-hit or deny swing so idle repositioning NEVER cancels our attack mid-windup!
	if bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK then
		local curT = bot:GetAttackTarget()
		if J.IsValid(curT) and curT:IsCreep() and GetUnitToUnitDistance(bot, curT) <= botAttackRange + 110 then
			if curT:GetTeam() ~= bot:GetTeam() then
				local estActual = curT:GetActualIncomingDamage(attackDamage, DAMAGE_TYPE_PHYSICAL)
				if estActual <= 1 then estActual = attackDamage * 0.85 end
				if curT:GetHealth() <= estActual * 1.35 then
					return
				end
			elseif J.GetHP(curT) < 0.50 then
				return
			end
		end
	end

	-- 3. Drop tower aggro cleanly by stepping away when no melee creep tanks & <20m tank rule
	if nEnemyTowers ~= nil and #nEnemyTowers > 0 and J.IsValidBuilding(nEnemyTowers[1]) then
		local distToTw = GetUnitToUnitDistance(bot, nEnemyTowers[1])
		if distToTw < 780
		and not Strategy.HasAlliedMeleeCreepTankingTower(bot, nEnemyTowers[1])
		and not Strategy.CanTankTowerDamage(bot, nEnemyTowers[1]) then
			bot:Action_MoveToLocation(J.VectorAway(bot:GetLocation(), nEnemyTowers[1]:GetLocation(), 850))
			return
		end
	end

	local bSupport = IsSupportRole()
	local bHumanNearby = false
	for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
		if J.IsValidHero(ally) and not ally:IsBot() and GetUnitToUnitDistance(bot, ally) <= 700 then
			bHumanNearby = true
			break
		end
	end

	local denyCreep, moveToDeny = GetBestDenyCreep(nAllyCreeps)

	local function ExecuteDenyAction(dCreep, isPrep)
		if not J.IsValid(dCreep) then return false end
		local distToDeny = GetUnitToUnitDistance(bot, dCreep)
		local unsafeNearKiller = (threat.posture == "cautious" and threat.dangerousEnemy ~= nil and threat.lethalRatio >= 0.55)
			and GetUnitToUnitDistance(dCreep, threat.dangerousEnemy) <= 360
			and (isPrep or distToDeny > botAttackRange + 40)
		if unsafeNearKiller then return false end
		if not isPrep then
			if distToDeny > botAttackRange + 40 then
				bot:Action_MoveToUnit(dCreep)
			else
				bot:SetTarget(dCreep)
				bot:Action_AttackUnit(dCreep, true)
			end
			return true
		else
			local strikeStandDist = (botAttackRange <= 300) and 170 or math.min(botAttackRange * 0.80, 450)
			if distToDeny > strikeStandDist + 55 then
				local approachLoc = J.VectorTowards(dCreep:GetLocation(), J.GetTeamFountain(), strikeStandDist)
				bot:Action_MoveToLocation(approachLoc)
			elseif bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == dCreep then
				bot:Action_ClearActions(false)
			end
			return true
		end
	end

	-- 4. Supports prioritize immediate denies (then pre-approach denies) over last hits so cores get the farm.
	if bSupport and J.IsValid(denyCreep) and not moveToDeny then
		if ExecuteDenyAction(denyCreep, false) then return end
	end

	-- 4b. Pre-rotation wave shove: if preparing to rotate & help Mid contest a river rune,
	--     aggressively push enemy creeps into enemy T1 tower first before leaving lane!
	if DotaTime() < (bot._shoveLaneForRuneUntil or 0) and #(nEnemyCreeps or {}) > 0 then
		local shoveCreep = nil
		local bestHP = 999999
		for _, c in ipairs(nEnemyCreeps) do
			if J.IsValid(c) and J.CanBeAttacked(c) then
				local hp = c:GetHealth()
				local isRanged = string.find(c:GetUnitName() or "", "ranged") ~= nil
				local score = isRanged and (hp * 0.6) or hp
				if score < bestHP then
					bestHP = score
					shoveCreep = c
				end
			end
		end
		if J.IsValid(shoveCreep) then
			bot:SetTarget(shoveCreep)
			bot:Action_AttackUnit(shoveCreep, true)
			return
		end
	end

	-- 5. Last-hitting vs immediate denies:
	--    Priority: (a) Immediate killable enemy CS > (b) Immediate killable ally deny >
	--              (c) Pre-approach enemy CS > (d) Pre-approach ally deny!
	local hitCreep, moveToCreep = GetBestLastHitCreep(nEnemyCreeps)
	local bCanLastHit = false
	if J.IsValid(hitCreep) then
		if bSupport then
			bCanLastHit = not bHumanNearby and not J.IsThereNonSelfCoreNearby(1200)
		else
			bCanLastHit = not bHumanNearby or J.GetPosition(bot) <= 2 or not J.IsThereNonSelfCoreNearby(700)
		end
	end

	-- 5a. Immediate killable enemy last-hit ALWAYS takes #1 priority!
	if J.IsValid(hitCreep) and not moveToCreep and bCanLastHit then
		local distToCreep = GetUnitToUnitDistance(bot, hitCreep)
		local unsafeUnderTower = nEnemyTowers ~= nil and #nEnemyTowers > 0
			and J.IsValidBuilding(nEnemyTowers[1])
			and GetUnitToUnitDistance(hitCreep, nEnemyTowers[1]) < 780
			and not Strategy.HasAlliedMeleeCreepTankingTower(bot, nEnemyTowers[1])
			and not Strategy.CanTankTowerDamage(bot, nEnemyTowers[1])
		local unsafeNearKiller = (threat.posture == "cautious" and threat.dangerousEnemy ~= nil and threat.lethalRatio >= 0.55)
			and GetUnitToUnitDistance(hitCreep, threat.dangerousEnemy) <= 360
			and distToCreep > botAttackRange + 40
		if not unsafeUnderTower and not unsafeNearKiller then
			if distToCreep > botAttackRange + 40 then
				bot:Action_MoveToUnit(hitCreep)
			else
				bot:SetTarget(hitCreep)
				bot:Action_AttackUnit(hitCreep, true)
			end
			return
		end
	end

	-- 5b. Immediate killable ally deny takes #2 priority (NEVER blocked by a pre-approach enemy creep!)
	if J.IsValid(denyCreep) and not moveToDeny then
		if ExecuteDenyAction(denyCreep, false) then return end
	end

	-- 5c. Pre-approach enemy last-hit (step into strike range and hold; do NOT swing prematurely)
	if J.IsValid(hitCreep) and moveToCreep and bCanLastHit then
		local distToCreep = GetUnitToUnitDistance(bot, hitCreep)
		local unsafeUnderTower = nEnemyTowers ~= nil and #nEnemyTowers > 0
			and J.IsValidBuilding(nEnemyTowers[1])
			and GetUnitToUnitDistance(hitCreep, nEnemyTowers[1]) < 780
			and not Strategy.HasAlliedMeleeCreepTankingTower(bot, nEnemyTowers[1])
			and not Strategy.CanTankTowerDamage(bot, nEnemyTowers[1])
		local unsafeNearKiller = (threat.posture == "cautious" and threat.dangerousEnemy ~= nil and threat.lethalRatio >= 0.55)
			and GetUnitToUnitDistance(hitCreep, threat.dangerousEnemy) <= 360
		if not unsafeUnderTower and not unsafeNearKiller then
			local strikeStandDist = (botAttackRange <= 300) and 170 or math.min(botAttackRange * 0.80, 450)
			if distToCreep > strikeStandDist + 55 then
				local approachLoc = J.VectorTowards(hitCreep:GetLocation(), J.GetTeamFountain(), strikeStandDist)
				bot:Action_MoveToLocation(approachLoc)
			elseif bot:GetCurrentActionType() == BOT_ACTION_TYPE_ATTACK and bot:GetAttackTarget() == hitCreep then
				bot:Action_ClearActions(false)
			end
			return
		end
	end

	-- 5d. If yielding last-hit to a human ally, pressure nearby enemies instead of idling.
	if J.IsValid(hitCreep) and not bCanLastHit and bHumanNearby and J.GetPosition(bot) > 2 and J.GetHP(bot) > 0.55 then
		local pressRange = math.max(botAttackRange + 150, 500)
		for _, enemy in ipairs(nInRangeEnemy) do
			if J.IsValidHero(enemy)
			and not J.IsSuspiciousIllusion(enemy)
			and J.CanBeAttacked(enemy)
			and not enemy:HasModifier('modifier_abaddon_borrowed_time')
			and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
			and not enemy:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
			and not enemy:HasModifier('modifier_ursa_enrage')
			and not enemy:HasModifier('modifier_item_aeon_disk_buff')
			and J.IsInRange(bot, enemy, pressRange)
			then
				if GetUnitToUnitDistance(bot, enemy) > botAttackRange then
					bot:Action_MoveToLocation(enemy:GetLocation() + RandomVector(100))
				else
					bot:SetTarget(enemy)
					bot:Action_AttackUnit(enemy, true)
				end
				return
			end
		end
	end

	-- 6. Pre-approach ally deny when no enemy last-hit is pending
	if J.IsValid(denyCreep) and moveToDeny then
		if ExecuteDenyAction(denyCreep, true) then return end
	end

	-- 7. Harass an enemy hero when creep aggro is low AND our lane posture is confident
	if threat.posture == "confident" and J.GetHP(bot) > 0.55 then
		local nCloseEnemyCreeps = bot:GetNearbyLaneCreeps(600, true)
		if #nCloseEnemyCreeps <= 1 then
			for _, enemy in pairs(nInRangeEnemy or {}) do
				if J.IsValidHero(enemy)
				and J.CanBeAttacked(enemy)
				and not J.IsSuspiciousIllusion(enemy)
				and J.IsInRange(bot, enemy, botAttackRange + 150)
				then
					bot:Action_AttackUnit(enemy, true)
					return
				end
			end
		end
	end

	-- 8. When lane has no creeps to interact with, ONLY cores (Lv5+, healthy, actually near their lane)
	-- may clear an adjacent side neutral camp. Pos 4/5 supports NEVER stop to jungle in LANING mode
	-- (prevents Lv2/3 supports returning from pulls/bounty runes from getting trapped fighting neutrals!).
	if not bSupport
	and bot:GetLevel() >= 5
	and J.GetHP(bot) >= 0.65
	and #(nInRangeEnemy or {}) == 0
	and #(nEnemyCreeps or {}) == 0
	and #(nAllyCreeps or {}) == 0 then
		local laneFrontLoc = GetLaneFrontLocation(GetTeam(), lane, 0)
		if laneFrontLoc ~= nil and GetUnitToLocationDistance(bot, laneFrontLoc) <= 1600 then
			local nNeutrals = bot:GetNearbyNeutralCreeps(800)
			if #nNeutrals > 0 and J.IsValid(nNeutrals[1]) then
				local cName = nNeutrals[1]:GetUnitName() or ""
				local isHeavyEarly = bot:GetLevel() < 7 and (
					string.find(cName, "ancient") ~= nil
					or (nNeutrals[1]:GetMaxHealth() or 0) > 1100
				)
				if not isHeavyEarly then
					local bHumanFarmingHere = false
					local bCoreFarmingHere = false
					for _, ally2 in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
						if J.IsValidHero(ally2) then
							local dToCamp = GetUnitToUnitDistance(ally2, nNeutrals[1])
							if not ally2:IsBot() and dToCamp <= 700 then
								bHumanFarmingHere = true
								break
							end
							if ally2 ~= bot and J.IsCore(ally2) and dToCamp <= 700 then
								bCoreFarmingHere = true
							end
						end
					end
					if not bHumanFarmingHere and not bCoreFarmingHere then
						bot:SetTarget(nNeutrals[1])
						bot:Action_AttackUnit(nNeutrals[1], true)
						return
					end
				end
			end
		end
	end

	-- 9. Safely chip enemy tower whenever >=1 allied melee creep (>50 HP) is closer to tower than us
	-- (or >=20m / Turbo 14m high-armor/Heart hero can tank <2%/s HP with >50% HP & creeps present!)
	if nEnemyTowers ~= nil and #nEnemyTowers > 0
	and J.IsValidBuilding(nEnemyTowers[1])
	and J.CanBeAttacked(nEnemyTowers[1])
	and J.GetHP(bot) > 0.45
	and ((nEnemyTowers[1]:GetAttackTarget() ~= bot and Strategy.HasAlliedMeleeCreepTankingTower(bot, nEnemyTowers[1]))
		or Strategy.CanTankTowerDamage(bot, nEnemyTowers[1]))
	then
		local alliesHere = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
		if #(nInRangeEnemy or {}) == 0 or #alliesHere >= #nInRangeEnemy then
			bot:SetTarget(nEnemyTowers[1])
			bot:Action_AttackUnit(nEnemyTowers[1], false)
			return
		end
	end

	-- 10. Hold lane positioning cleanly according to live bilateral threat posture
	local fLaneFrontAmount = GetLaneFrontAmount(GetTeam(), lane, false)
	local fLaneFrontAmount_enemy = GetLaneFrontAmount(GetOpposingTeam(), lane, false)
	local desiredOffset
	if botAttackRange <= 300 then
		if threat.posture == "confident" then
			-- Confident melee: stay 1 step behind allied melee creeps (~265u) to contest CS cleanly!
			desiredOffset = 265
		elseif threat.outnumbered or threat.enemyLvlLead >= 2 or threat.lethalRatio >= 0.60 then
			desiredOffset = 460
		else
			desiredOffset = 395
		end
	else
		if threat.posture == "cautious" then
			desiredOffset = Clamp(botAttackRange * 0.88, 380, 560)
		else
			desiredOffset = Clamp(botAttackRange * 0.78, 300, 480)
		end
		if nFurthestEnemyAttackRange > botAttackRange and threat.posture ~= "confident" then
			desiredOffset = math.min(580, desiredOffset + 70)
		end
	end

	local target_loc = GetLaneFrontLocation(GetTeam(), lane, -desiredOffset)
	if fLaneFrontAmount_enemy < fLaneFrontAmount then
		target_loc = GetLaneFrontLocation(GetOpposingTeam(), lane, -desiredOffset)
	end

	local now = DotaTime()
	local distToAnchor = GetUnitToLocationDistance(bot, target_loc)
	if distToAnchor > 170 then
		if now >= fNextLaneMoveTime then
			bot:Action_MoveToLocation(target_loc + RandomVector(70))
			fNextLaneMoveTime = now + RandomFloat(0.28, 0.50)
		end
	elseif now >= fNextLaneMoveTime then
		bot:Action_MoveToLocation(target_loc + RandomVector(95))
		fNextLaneMoveTime = now + RandomFloat(0.95, 1.55)
	end
end


function PickOneAnnouncer()
	if not hasPickedOneAnnouncer then
		for i, _ in pairs(GetTeamPlayers(GetTeam())) do
			local member = GetTeamMember(i)
			if member ~= nil and member.isAnnouncer then return end
		end
		bot.isAnnouncer = true
		hasPickedOneAnnouncer = true
	end
end

function AnnounceMessages()
	-- Only pre-game chatter
	if DotaTime() > 60 then return end

	local welcomeMessages = Localization.Get('welcome_msgs')
	local inTurbo         = J.IsModeTurbo()

	-- Staggered lines during negative DotaTime pre-game
	if ((inTurbo and DotaTime() > -50 + GetTeam() * 2) or (not inTurbo and DotaTime() > -75 + GetTeam() * 2))
	   and numberAnnouncePrinted < #welcomeMessages + 1
	   and bot.isAnnouncer
	   and DotaTime() < 0
	then
		if GameTime() - lastAnnouncePrintedTime >= announcementGapSeconds then
			local message      = welcomeMessages[numberAnnouncePrinted]
			local isFirstLine  = (numberAnnouncePrinted == 1)
			if message then
				-- Match original behavior: first line (or if no enemy bots) can be global
				bot:ActionImmediate_Chat(isFirstLine and (message .. Version.number) or message, enemyBots == 0 or isFirstLine)
			end
			numberAnnouncePrinted   = numberAnnouncePrinted + 1
			lastAnnouncePrintedTime = GameTime()
		end
	end

	-- Announce role during pre-game
	if GetGameMode() ~= GAMEMODE_1V1MID
	   and GetGameState() == GAME_STATE_PRE_GAME
	   and (bot.announcedRole == nil or bot.announcedRole ~= J.GetPosition(bot))
	then
		bot.announcedRole = J.GetPosition(bot)
		bot:ActionImmediate_Chat(Localization.Get('say_play_pos') .. J.GetPosition(bot), false)
	end

	-- Close position selection after horn if humans and bots mixed
	if GetGameMode() ~= GAMEMODE_1V1MID and not isChangePosMessageDone then
		if DotaTime() >= 0 and teamHumans > 0 and teamBots > 0 then
			bot:ActionImmediate_Chat(Localization.Get('pos_select_closed'), true)
			isChangePosMessageDone = true
		end
	end
end
