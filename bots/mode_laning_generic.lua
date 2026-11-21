local Utils = require( GetScriptDirectory()..'/FunLib/utils')
local J = require( GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy')

local Version      = require(GetScriptDirectory()..'/FunLib/version')
local Localization = require(GetScriptDirectory()..'/FunLib/localization')


local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local local_mode_laning_generic = nil
local nAllyCreeps = nil
local nEnemyCreeps = nil
local nFurthestEnemyAttackRange = 0
local nInRangeEnemy = nil
local botAssignedLane = nil
local botAttackRange = bot:GetAttackRange()
local attackDamage = bot:GetAttackDamage()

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

if Utils.BuggyHeroesDueToValveTooLazy[botName] then local_mode_laning_generic = dofile( GetScriptDirectory().."/FunLib/override_generic/mode_laning_generic" ) end

function GetDesire()
	PickOneAnnouncer()
	AnnounceMessages()

	if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return BOT_MODE_DESIRE_NONE end
	local botLV = bot:GetLevel()
	local currentTime = DotaTime()

	botAttackRange = bot:GetAttackRange()
	nAllyCreeps = bot:GetNearbyLaneCreeps(1200, false)
	nEnemyCreeps = bot:GetNearbyLaneCreeps(800, true)
	nInRangeEnemy = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	nFurthestEnemyAttackRange = GetFurthestEnemyAttackRange(nInRangeEnemy)
	if local_mode_laning_generic then
		botAssignedLane = local_mode_laning_generic.GetBotTargetLane()
	else
		botAssignedLane = bot:GetAssignedLane()
	end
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

	-- if DotaTime() > 20 and DotaTime() - skipLaningState.lastCheckTime < skipLaningState.checkGap then
	-- 	if skipLaningState.count > 6 then
	-- 		print('[WARN] Bot ' ..botName.. ' switching modes too often, now stop it for laning to avoid conflicts.')
	-- 		return 0
	-- 	end
	-- else
	-- 	skipLaningState.lastCheckTime = DotaTime()
	-- 	skipLaningState.count = 0
	-- end

	if J.GetEnemiesAroundAncient(bot, 3200) > 0 then
		return BOT_MODE_DESIRE_NONE
	end

	-- if J.GetDistanceFromAncient( bot, true ) < 6900 then
	-- 	return BOT_MODE_DESIRE_NONE
	-- end

	if bot:WasRecentlyDamagedByAnyHero(5)
	and #J.Utils.GetLastSeenEnemyIdsNearLocation(bot:GetLocation(), 800) > 0 then
		local nLaneFrontLocation = GetLaneFrontLocation(GetTeam(), bot:GetAssignedLane(), 0)
		local nDistFromLane = GetUnitToLocationDistance(bot, nLaneFrontLocation)
		if not J.WeAreStronger(bot, 1200) or (nDistFromLane > 700 and J.GetHP(bot) < 0.7) then
			return BOT_MODE_DESIRE_NONE
		end
	end

	-- Yield cleanly when Tormentor, Roshan, or a committed team push campaign is active
	if Strategy.GetTormentorLockLevel() == "hard"
	or Strategy.IsRoshanCommitted()
	or Strategy.ShouldJoinPushCampaign(bot)
	or J.Utils.IsTeamPushingSecondTierOrHighGround(bot) then
		return BOT_MODE_DESIRE_NONE
	end
	-- if J.ShouldGoFarmDuringLaning(bot) then
	-- 	return 0.2
	-- end

	-- AI cores should contest both last hits and denies when a human player
	-- is supporting them.
	local bHumanSupport = IsHumanSupportOnTeam()
	if local_mode_laning_generic or (IsCoreRole() and bHumanSupport) then
		if J.IsInLaningPhase() then
			local hitCreep, _ = GetBestLastHitCreep(nEnemyCreeps)
			local denyCreep = nil
			if IsCoreRole() and bHumanSupport then
				denyCreep = GetBestDenyCreep(nAllyCreeps)
			end

			if J.IsValid(hitCreep) or J.IsValid(denyCreep) then
				-- this is for e.g lone druid bear as pos1-2 with core LD nearby to do last hit.
				-- Supports only get the last-hit desire boost when no core is around.
				local nCoreRadius = IsSupportRole() and 1000 or 700
				if J.GetPosition(bot) <= 2 or not J.IsThereNonSelfCoreNearby(nCoreRadius)
				then
					return 0.9
				end
			end
		end
	end
	if local_mode_laning_generic and local_mode_laning_generic.GetDesire ~= nil then return local_mode_laning_generic.GetDesire() end

	if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then
		return 1
	end

	if currentTime <= 10 then return 0.268 end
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
	local dmgDelta = attackDamage * 0.7

	local moveToCreep = nil
	for _, creep in pairs(hCreepList) do
		if J.IsValid(creep) and J.CanBeAttacked(creep) then
			local nDelay = J.GetAttackProDelayTime(bot, creep)
			if J.WillKillTarget(creep, attackDamage, DAMAGE_TYPE_PHYSICAL, nDelay) then
				return creep, false
			end
			if J.WillKillTarget(creep, attackDamage + dmgDelta, DAMAGE_TYPE_PHYSICAL, nDelay) then
				moveToCreep = creep
			end
		end
	end
	if moveToCreep then
		return moveToCreep, true
	end

	return nil
end

function GetBestDenyCreep(hCreepList)
	local fallbackCreep = nil
	for _, creep in pairs(hCreepList)
	do
		if J.IsValid(creep)
		and J.GetHP(creep) < 0.49
		and J.CanBeAttacked(creep)
		and creep:GetHealth() <= attackDamage
		and string.find(creep:GetUnitName(), 'npc_dota_creep_')
		then
			-- Prefer a deny that can be executed immediately; otherwise keep
			-- the first valid creep as a fallback.
			if GetUnitToUnitDistance(bot, creep) <= botAttackRange + 100 then
				return creep
			end
			if fallbackCreep == nil then fallbackCreep = creep end
		end
	end

	return fallbackCreep
end

if local_mode_laning_generic or (IsCoreRole() and IsHumanSupportOnTeam()) or IsSupportRole() then
	function Think()
		local bSupport = IsSupportRole()
		local bHumanNearby = false
		for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
			if J.IsValidHero(ally) and not ally:IsBot() and GetUnitToUnitDistance(bot, ally) <= 700 then
				bHumanNearby = true
				break
			end
		end

		-- Supports prioritize denies over last hits so cores get the farm.
		if bSupport then
			local denyCreep = GetBestDenyCreep(nAllyCreeps)
			if J.IsValid(denyCreep) then
				bot:SetTarget(denyCreep)
				bot:Action_AttackUnit(denyCreep, true)
				return
			end
		end

		local hitCreep, moveToCreep = GetBestLastHitCreep(nEnemyCreeps)
		if J.IsValid(hitCreep) then
			local bCanLastHit
			if bSupport then
				-- Do not compete with a nearby core or human ally for last hits.
				bCanLastHit = not bHumanNearby and not J.IsThereNonSelfCoreNearby(1000)
			else
				bCanLastHit = not bHumanNearby or J.GetPosition(bot) <= 2 or not J.IsThereNonSelfCoreNearby(700)
			end

			if bCanLastHit then
				if GetUnitToUnitDistance(bot, hitCreep) > botAttackRange
				or (moveToCreep and GetUnitToUnitDistance(bot, hitCreep) > botAttackRange * 0.8) then
					bot:Action_MoveToUnit(hitCreep)
					return
				else
					bot:SetTarget(hitCreep)
					bot:Action_AttackUnit(hitCreep, true)
					return
				end
			end

			-- If yielding last-hit to a human ally, pressure nearby enemies instead of idling.
			if bHumanNearby and J.GetPosition(bot) > 2 and J.GetHP(bot) > 0.55 then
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
		end

		if not bSupport then
			local denyCreep = GetBestDenyCreep(nAllyCreeps)
			if J.IsValid(denyCreep) then
				bot:SetTarget(denyCreep)
				bot:Action_AttackUnit(denyCreep, true)
				return
			end
		end

		if local_mode_laning_generic then
			local_mode_laning_generic.Think()
		end

		-- Supports: harass an enemy hero only when creep aggro is low.
		if bSupport and J.GetHP(bot) > 0.5 then
			local nCloseEnemyCreeps = bot:GetNearbyLaneCreeps(600, true)
			if #nCloseEnemyCreeps <= 1 then
				for _, enemy in pairs(nInRangeEnemy) do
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

		-- When lane has no creeps to interact with, clear adjacent side neutrals if uncontested.
		if #nEnemyCreeps == 0 and #nAllyCreeps == 0 then
			local nNeutrals = bot:GetNearbyNeutralCreeps(800)
			if #nNeutrals > 0 and J.IsValid(nNeutrals[1]) then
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
				if not bHumanFarmingHere and not (bSupport and bCoreFarmingHere) then
					bot:SetTarget(nNeutrals[1])
					bot:Action_AttackUnit(nNeutrals[1], true)
					return
				end
			end
		end

		-- Safely chip enemy tower whenever at least 1 allied melee creep (>50 HP) is closer to the tower than us
		-- (or >=20m / Turbo 14m high-armor/Heart hero can tank <2%/s HP with >50% HP & creeps present!)
		local nEnemyTowers = bot:GetNearbyTowers(1100, true)
		if #nEnemyTowers > 0
		and J.IsValidBuilding(nEnemyTowers[1])
		and J.CanBeAttacked(nEnemyTowers[1])
		and J.GetHP(bot) > 0.45
		and ((nEnemyTowers[1]:GetAttackTarget() ~= bot and Strategy.HasAlliedMeleeCreepTankingTower(bot, nEnemyTowers[1]))
			or Strategy.CanTankTowerDamage(bot, nEnemyTowers[1]))
		then
			local alliesHere = J.GetAlliesNearLoc(bot:GetLocation(), 1200)
			if #nInRangeEnemy == 0 or #alliesHere >= #nInRangeEnemy then
				bot:SetTarget(nEnemyTowers[1])
				bot:Action_AttackUnit(nEnemyTowers[1], false)
				return
			end
		end

		local fLaneFrontAmount = GetLaneFrontAmount(GetTeam(), botAssignedLane, false)
		local fLaneFrontAmount_enemy = GetLaneFrontAmount(GetOpposingTeam(), botAssignedLane, false)

		local nLongestAttackRange = math.max(botAttackRange, 250, nFurthestEnemyAttackRange)

		local target_loc = GetLaneFrontLocation(GetTeam(), botAssignedLane, -nLongestAttackRange)
		if fLaneFrontAmount_enemy < fLaneFrontAmount then
			target_loc = GetLaneFrontLocation(GetOpposingTeam(), botAssignedLane, -nLongestAttackRange)
		end

		bot:Action_MoveToLocation(target_loc + RandomVector(150))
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
