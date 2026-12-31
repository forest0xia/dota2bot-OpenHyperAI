local Utils = require(GetScriptDirectory()..'/FunLib/utils')
local EnemyRoles = require(GetScriptDirectory()..'/FunLib/enemy_role_estimation')
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')

local Helpers = require(GetScriptDirectory()..'/FunLib/team_roam/helpers')
local HelpAlly = require(GetScriptDirectory()..'/FunLib/team_roam/help_ally')
local TargetSelection = require(GetScriptDirectory()..'/FunLib/team_roam/target_selection')
local ItemOps = require(GetScriptDirectory()..'/FunLib/team_roam/item_ops')

local M = {}

function M.SetStickyTarget(bot, state, t)
    if t == nil then return end
    -- Don't switch targets too fast
    if state.targetUnit ~= nil and state.targetUnit ~= t and DotaTime() < state.targetLockUntil then
        return
    end
    state.targetUnit = t
    bot:SetTarget(t)
    state.targetLockUntil = DotaTime() + state.TARGET_LOCK_SEC
end

function M.CapForLanePush(bot, desire, state)
    -- First Tormentor hard lock or post-rax clean exit: never break off for team roam!
    local torLock = Strategy.GetTormentorLockLevel()
    if torLock == "hard" or (Strategy.ShouldExitEnemyBaseAfterRax and Strategy.ShouldExitEnemyBaseAfterRax(bot)) then
        return BOT_MODE_DESIRE_NONE
    end
    -- Committed Roshan or subsequent Tormentor: cap unless Ancient is under 4+ hero siege
    if Strategy.IsRoshanCommitted() or torLock == "soft" then
        if not bot._teamRoamBaseEmergency and desire > 0.50 then
            return 0.50
        end
    end
    -- Allow immediate close-range teamfight defense when an ally is being jumped right beside us
    -- during a push/defense (<=1600u); still cap distant chases so pushes don't scatter!
    local bCloseAllyFight = state ~= nil
        and (state.ShouldHelpWhenCoreIsTargeted or state.ShouldHelpAlly)
        and J.IsValidHero(state.targetUnit)
        and GetUnitToUnitDistance(bot, state.targetUnit) <= 1600
    -- Keep "team roam" from splintering a committed push campaign, gank squad, or tower defense
    if J.IsInLaningPhase() then
        if not bCloseAllyFight and desire > 0.9 then return 0.72 end  -- soft ceiling
    elseif Strategy.ShouldJoinPushCampaign(bot) or Strategy.IsInGankSquad(bot) then
        if not bot._teamRoamBaseEmergency and not bCloseAllyFight and desire > 0.52 then
            return 0.52
        end
    elseif J.IsPushing(bot) or J.IsDefending(bot) or Strategy.IsAssignedDefender(bot) then
        if not bot._teamRoamBaseEmergency and not bCloseAllyFight and desire > 0.52 then
            return 0.52
        end
    end
    return desire
end

function M.GetDesire(bot, state)
    -- local cacheKey = 'GetTeamRoamDesire'..tostring(bot:GetPlayerID())
    -- local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.2 * (1 + Customize.ThinkLess))
    -- if DotaTime() > 30 and cachedVar ~= nil then return cachedVar end

    bot._teamRoamBaseEmergency = false
    local res = M.GetDesireHelper(bot, state)
    res = M.CapForLanePush(bot, res, state)

    -- J.Utils.SetCachedVars(cacheKey, res)
    return res
end

function M.GetDesireHelper(bot, state)
    if bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(state.botName, "hero") or bot:IsIllusion() then
        return BOT_MODE_DESIRE_NONE
    end

    Utils.SetFrameProcessTime(bot)
    EnemyRoles.UpdateEnemyHeroPositions()

    state.IsAvoidingAbilityZone = false

    bot.laneToPush   = J.GetMostPushLaneDesire()
    bot.laneToDefend = J.GetMostDefendLaneDesire()

    if DotaTime() - state.lastIdleStateCheck >= 1 or state.isInIdleState then
        state.isInIdleState = J.CheckBotIdleState()
        state.lastIdleStateCheck = DotaTime()
    end

    if not state.beInitDone then
        state.beInitDone = true
        state.bePvNMode = J.Role.IsPvNMode()
        state.IsHeroCore = J.IsCore(bot)
        state.IsSupport  = not state.IsHeroCore
    end

    -- Defend against enemy base/half-map invasions
    if DotaTime() > 0 then
        local hAllyAncient   = GetAncient(GetTeam())
        local hEnemyAncient  = GetAncient(GetOpposingTeam())
        local nEnemiesInOurHalf = 0
        local nEnemiesNearBase  = 0
        local nEnemiesInOurHalfTotal = 0
        local vInvasionCenter = nil

        for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)) do
            if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) and hAllyAncient ~= nil and hEnemyAncient ~= nil then
                local distAlly  = GetUnitToUnitDistance(enemy, hAllyAncient)
                local distEnemy = GetUnitToUnitDistance(enemy, hEnemyAncient)
                if distAlly + 1200 < distEnemy then
                    nEnemiesInOurHalf = nEnemiesInOurHalf + 1
                    nEnemiesInOurHalfTotal = nEnemiesInOurHalfTotal + 1
                    if vInvasionCenter == nil then
                        vInvasionCenter = enemy:GetLocation()
                    else
                        vInvasionCenter = vInvasionCenter + enemy:GetLocation()
                    end
                end
                if distAlly < 2900 then
                    nEnemiesNearBase = nEnemiesNearBase + 1
                end
            end
        end

        if nEnemiesInOurHalfTotal > 0 and vInvasionCenter ~= nil then
            vInvasionCenter = vInvasionCenter / nEnemiesInOurHalfTotal
        end

        local ancLocPre = hAllyAncient and hAllyAncient:GetLocation() or bot:GetLocation()
        local enemiesAtAncPre = hAllyAncient ~= nil and J.Utils.CountEnemyHeroesNear(ancLocPre, 1650) or 0
        local hg3ManSkipRoam = Strategy.IsHighGround3ManActive() and not Strategy.IsAssignedDefender(bot) and enemiesAtAncPre == 0

        if nEnemiesNearBase >= 4 and J.IsLateGame() and not hg3ManSkipRoam then
            -- Never override critical low-HP retreat (4-28% HP bots must heal in fountain, not suicide 1v5!)
            if J.GetHP(bot) < 0.30 and bot:WasRecentlyDamagedByAnyHero(2.0) then
                return BOT_MODE_DESIRE_NONE
            end
            bot._teamRoamBaseEmergency = true
            if hAllyAncient then
                bot.ohaInvasionUntil = GameTime() + 6
                bot.ohaInvasionLoc = hAllyAncient:GetLocation()
            end
            local ancLoc = ancLocPre
            local baseFight = Strategy.EvaluateAreaFight(ancLoc, 2400, bot)
            local enemiesAtAnc = enemiesAtAncPre
            -- If severely outnumbered/outpowered and Ancient itself isn't under direct siege, let aba_defend stage safely
            if baseFight.suicide and enemiesAtAnc == 0 and (hAllyAncient == nil or J.GetHP(hAllyAncient) > 0.50) then
                return 0.70
            end
            return 0.93
        elseif nEnemiesNearBase >= 2 and not hg3ManSkipRoam then
            if J.GetHP(bot) < 0.28 and bot:WasRecentlyDamagedByAnyHero(2.0) then
                return BOT_MODE_DESIRE_NONE
            end
            local baseFight2 = Strategy.EvaluateAreaFight(vInvasionCenter or ancLocPre, 2000, bot)
            -- Let defend/think.ts handle outmatched HG defense instead of TROAM(0.86) charging 1v5 into enemies!
            if enemiesAtAncPre == 0 and baseFight2.suicide then
                return BOT_MODE_DESIRE_NONE
            end
            if hAllyAncient then
                bot.ohaInvasionUntil = GameTime() + 6
                bot.ohaInvasionLoc = vInvasionCenter or hAllyAncient:GetLocation()
            end
            return 0.78
        end

        if GameTime() < (bot.ohaInvasionUntil or -1) and bot.ohaInvasionLoc ~= nil and not hg3ManSkipRoam then
            if enemiesAtAncPre == 0 and Strategy.EvaluateAreaFight(bot.ohaInvasionLoc, 1800, bot).suicide then
                bot.ohaInvasionUntil = -1
            else
                return 0.65
            end
        end
        if not J.IsInLaningPhase() and nEnemiesInOurHalf >= 2 and vInvasionCenter ~= nil and not hg3ManSkipRoam then
            local invFight = Strategy.EvaluateAreaFight(vInvasionCenter, 1800, bot)
            local botDist = GetUnitToLocationDistance(bot, vInvasionCenter)
            local isBehindFarmCarry = Strategy.IsTeamBehind() and J.GetPosition(bot) <= 2

            if invFight.ratio >= 0.75 and state.IsSupport and botDist <= 3500 and J.GetHP(bot) > 0.5 then
                bot.teamRoamTPLocation = vInvasionCenter
                bot.teamRoamTPTime = GameTime()
                bot.ohaInvasionUntil = GameTime() + 6
                bot.ohaInvasionLoc = vInvasionCenter
                return 0.65
            end

            local minInvRatio = isBehindFarmCarry and 1.12 or 0.75
            if invFight.ratio >= minInvRatio and state.IsHeroCore and J.GetPosition(bot) <= 3 and botDist <= (isBehindFarmCarry and 2400 or 5000) then
                local bIsNearestCore = true
                local nAllySupportNear = 0
                for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
                    if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() then
                        local allyDist = GetUnitToLocationDistance(ally, vInvasionCenter)
                        if J.IsCore(ally) and allyDist < botDist then
                            bIsNearestCore = false
                        end
                        if not J.IsCore(ally) and allyDist <= 3500 and J.GetHP(ally) > 0.5 then
                            nAllySupportNear = nAllySupportNear + 1
                        end
                    end
                end
                if bIsNearestCore then
                    if nAllySupportNear >= 1 then
                        bot.teamRoamTPLocation = vInvasionCenter
                        bot.teamRoamTPTime = GameTime()
                        bot.ohaInvasionUntil = GameTime() + 6
                        bot.ohaInvasionLoc = vInvasionCenter
                        return 0.85
                    else
                        return 0.3
                    end
                end
            end
        end
    end

    -- Success/failure tracking for Help Ally
    if bot.helpAllyActive then
        if DotaTime() - bot.helpAllyStartTime > 20.0 then
            bot.helpAllyActive = false
            bot.lastHelpAllyTime = DotaTime()
            bot.helpAllyCooldown = 90.0
        else
            local targetDead = false
            if bot.helpAllyTargetUnit ~= nil and (not J.IsValidHero(bot.helpAllyTargetUnit) or not bot.helpAllyTargetUnit:IsAlive()) then
                targetDead = true
            end
            if targetDead then
                bot.helpAllyActive = false
                bot.lastHelpAllyTime = DotaTime()
                bot.helpAllyCooldown = 30.0
            end
        end
    end

    local onCooldown = false
    if bot.lastHelpAllyTime ~= nil and bot.helpAllyCooldown ~= nil then
        if DotaTime() - bot.lastHelpAllyTime < bot.helpAllyCooldown then
            onCooldown = true
        end
    end

    ItemOps.ItemOpsDesire(bot, state)

    local target
    target, state.ShouldHelpWhenCoreIsTargeted = HelpAlly.ConsiderHelpWhenCoreIsTargeted(bot)
    if state.ShouldHelpWhenCoreIsTargeted and J.IsValidHero(target) then
        local tLocH = target:GetLocation()
        local hf1 = Strategy.EvaluateAreaFight(tLocH, 1600, bot)
        if Strategy.IsPastEnemyBarracksLine(tLocH) or hf1.suicide or hf1.ratio < 0.72 or (hf1.enemyCount >= hf1.allyCount + 2 and hf1.ratio < 0.85) then
            state.ShouldHelpWhenCoreIsTargeted = false
        else
            M.SetStickyTarget(bot, state, target)
            state.targetUnit = target
            return RemapValClamped(J.GetHP(bot), 0, 0.5, BOT_MODE_DESIRE_NONE, 0.86)
        end
    end

    state.nearbyAllies = J.GetAlliesNearLoc(bot:GetLocation(), 2200)
    state.nearbyEnemies = J.GetEnemiesNearLoc(bot:GetLocation(), 2000)

    target, state.ShouldHelpAlly = nil, false
    if not onCooldown then
        target, state.ShouldHelpAlly = HelpAlly.ConsiderHelpAlly(bot)
    end
    if state.ShouldHelpAlly and J.IsValidHero(target) then
        local tLocH2 = target:GetLocation()
        local hf2 = Strategy.EvaluateAreaFight(tLocH2, 1600, bot)
        if Strategy.IsPastEnemyBarracksLine(tLocH2) or hf2.suicide or hf2.ratio < 0.72 or (hf2.enemyCount >= hf2.allyCount + 2 and hf2.ratio < 0.85) then
            state.ShouldHelpAlly = false
        else
            bot.helpAllyActive = true
            bot.helpAllyStartTime = DotaTime()
            bot.helpAllyTargetUnit = target
            bot.helpAllyCooldown = nil
            M.SetStickyTarget(bot, state, target)
            state.targetUnit = target
            return RemapValClamped(J.GetHP(bot), 0, 0.6, BOT_MODE_DESIRE_NONE, 0.86)
        end
    end

	local now = DotaTime()
	-- During laning phase, native_laning.lua owns 100% of last-hits & denies with Valve creep-timeline prediction
	-- and STOP-HOLD micro — never let team_roam hijack BOT_MODE_LANING at 0.92!
	-- Post-laning, allow opportunistic 0.52 last-hit grab when roaming past a dying lane creep.
	local bAllowTeamRoamLH = not J.IsInLaningPhase()
	if bAllowTeamRoamLH then
		if J.IsValid(state.hTargetCreep)
		and state.hTargetCreep:IsAlive()
		and J.CanBeAttacked(state.hTargetCreep)
		and now < state.hTargetCreepLockUntil
		and not J.IsRetreating(bot)
		and not J.IsPushing(bot)
		and not J.IsDefending(bot)
		and not J.IsInTeamFight(bot, 1200)
		and J.IsInRange(bot, state.hTargetCreep, bot:GetAttackRange() + 320)
		and state.hTargetCreep:GetHealth() <= bot:GetAttackDamage() * 1.55
		then
			return J.IsInLaningPhase() and 0.92 or 0.52
		elseif state.hTargetCreep ~= nil then
			state.hTargetCreep = nil
			state.fLastHitCooldownUntil = now + 0.45
		end

		if now >= state.fLastHitCooldownUntil then
			state.hTargetCreep = Helpers.GetLastHitCreep(bot)
			if J.IsValid(state.hTargetCreep) and J.CanBeAttacked(state.hTargetCreep) then
				if bot:GetActiveMode() == BOT_MODE_LANING and bot:GetAttackTarget() == state.hTargetCreep then
					state.hTargetCreep = nil
				else
					state.hTargetCreepLockUntil = now + 0.70
					return J.IsInLaningPhase() and 0.92 or 0.52
				end
			end
		end
	else
		state.hTargetCreep = nil
	end

    if not bot:IsAlive() or bot:GetCurrentActionType() == BOT_ACTION_TYPE_DELAY then
        return BOT_MODE_DESIRE_NONE
    end

    local nDesire = state.AttackSpecialUnit.GetDesire(bot)
    if nDesire > 0 then
        state.ShouldAttackSpecialUnit = true
        return RemapValClamped(J.GetHP(bot), 0.1, 0.8, BOT_MODE_DESIRE_NONE, nDesire)
    end

    if J.IsInLaningPhase() and bot:HasModifier('modifier_warlock_upheaval') then
        state.IsAvoidingAbilityZone = true
        return BOT_ACTION_DESIRE_VERYHIGH + 0.1
    end

    local hazardSide = Strategy.GetLineHazardSidestepLocation and Strategy.GetLineHazardSidestepLocation(bot) or nil
    if hazardSide ~= nil then
        state.IsAvoidingAbilityZone = true
        state.avoidanceMoveLoc = hazardSide
        return BOT_ACTION_DESIRE_HIGH
    end

    if Helpers.HasModifierThatNeedToAvoidEffects(bot) then
        state.IsAvoidingAbilityZone = true
        state.avoidanceMoveLoc = nil
        return RemapValClamped(J.GetHP(bot), 0.3, 1, BOT_ACTION_DESIRE_VERYHIGH, BOT_ACTION_DESIRE_NONE)
    end

    if not J.IsFarming(bot) and not J.IsPushing(bot) and not J.IsDefending(bot)
    and not J.IsDoingRoshan(bot) and not J.IsDoingTormentor(bot)
    and bot:GetActiveMode() ~= BOT_MODE_RUNE
    and bot:GetActiveMode() ~= BOT_MODE_SECRET_SHOP
    and bot:GetActiveMode() ~= BOT_MODE_OUTPOST
    and bot:GetActiveMode() ~= BOT_MODE_WARD
    and bot:GetActiveMode() ~= BOT_MODE_ATTACK
    and bot:GetActiveMode() ~= BOT_MODE_DEFEND_ALLY
    and bot:GetActiveMode() ~= BOT_MODE_ROAM
    and bot:GetActiveMode() ~= BOT_MODE_TEAM_ROAM then
        return BOT_ACTION_DESIRE_NONE
    elseif #state.nearbyAllies >= #state.nearbyEnemies and not Strategy.IsInGankSquad(bot) then
        if state.IsHeroCore then
            local localFightTR = Strategy.EvaluateLocalFight(bot, 1500)
            local staggerTR = (localFightTR.enemyCount >= 3 and localFightTR.allyCount < math.min(localFightTR.enemyCount - 1, 3))
            local minTRRatio = (localFightTR.allyCount <= 2) and 1.05 or 0.80
            local avoidBehindFight = staggerTR or (Strategy.IsTeamBehind()
                and J.GetPosition(bot) <= 2
                and not Strategy.IsAssignedDefender(bot)
                and J.Utils.CountEnemyHeroesOnHighGround(GetTeam()) == 0
                and localFightTR.ratio < minTRRatio)
            local botTarget, targetDesire = nil, 0
            if not avoidBehindFight then
                botTarget, targetDesire = TargetSelection.CarryFindTarget(bot, state)
            end
            if botTarget ~= nil and botTarget:IsHero() and botTarget:GetTeam() ~= bot:GetTeam()
            and Strategy.IsPastEnemyBarracksLine(botTarget:GetLocation()) then
                botTarget = nil
            end
            if botTarget ~= nil then
                state.targetUnit = botTarget
                if botTarget:IsHero() and botTarget:GetTeam() ~= bot:GetTeam() then
                    J.SetCombatTarget(bot, botTarget)
                else
                    bot:SetTarget(botTarget)
                end
                local cappedD = (botTarget:IsCourier() or botTarget:GetTeam() == bot:GetTeam()) and targetDesire or math.min(targetDesire, 0.86)
                return RemapValClamped(J.GetHP(bot), 0, 0.4, BOT_MODE_DESIRE_NONE, cappedD)
            end
        end
        if state.IsSupport then
            local botTarget, targetDesire = TargetSelection.SupportFindTarget(bot, state)
            if botTarget ~= nil and botTarget:IsHero() and botTarget:GetTeam() ~= bot:GetTeam()
            and Strategy.IsPastEnemyBarracksLine(botTarget:GetLocation()) then
                botTarget = nil
            end
            if botTarget ~= nil then
                state.targetUnit = botTarget
                if botTarget:IsHero() and botTarget:GetTeam() ~= bot:GetTeam() then
                    J.SetCombatTarget(bot, botTarget)
                else
                    bot:SetTarget(botTarget)
                end
                local cappedD = (botTarget:IsCourier() or botTarget:GetTeam() == bot:GetTeam()) and targetDesire or math.min(targetDesire, 0.86)
                return RemapValClamped(J.GetHP(bot), 0, 0.4, BOT_MODE_DESIRE_NONE, cappedD)
            end
        end

        if not J.IsInLaningPhase() and bot:IsAlive() and bot:DistanceFromFountain() > 4600 then
            local tcFight = Strategy.EvaluateLocalFight(bot, 1800)
            if tcFight.suicide or (tcFight.enemyCount >= 3 and tcFight.allyCount < tcFight.enemyCount) then
                state.towerTime, state.towerCreepMode = 0, false
            else
                if state.towerTime ~= 0 and Helpers.IsValid(state.towerCreep) and DotaTime() < state.towerTime + state.towerCreepTime then
                    return RemapValClamped(J.GetHP(bot), 0, 0.4, BOT_MODE_DESIRE_NONE, 0.9)
                else
                    state.towerTime, state.towerCreepMode = 0, false
                end

                state.towerCreepTime, state.towerCreep = Helpers.ShouldAttackTowerCreep(bot, state)
                if state.towerCreepTime ~= 0 and state.towerCreep ~= nil then
                    if state.towerTime == 0 then
                        state.towerTime = DotaTime()
                        state.towerCreepMode = true
                    end
                    bot:SetTarget(state.towerCreep)
                    return RemapValClamped(J.GetHP(bot), 0, 0.4, BOT_MODE_DESIRE_NONE, 0.9)
                end
            end
        end
    end

    return 0.0
end

-- ==============================
-- Lifecycle
-- ==============================
function M.OnStart(bot, state) end

function M.OnEnd(bot, state)
    state.towerTime = 0
    state.towerCreepMode = false
    state.PickedItem = nil
    state.targetUnit = nil
    bot.helpAllyActive = false
end

-- ==============================
-- Think
-- ==============================
function M.Think(bot, state)
    if J.CanNotUseActionExceptQueue(bot) then return end
    if bot._eulComboTarget ~= nil and DotaTime() <= (bot._eulComboUntil or -1) then
        local cTgt = bot._eulComboTarget
        if cTgt ~= nil and not cTgt:IsNull() and cTgt:IsAlive() and cTgt:CanBeSeen()
        and (cTgt:HasModifier("modifier_eul_cyclone") or cTgt:HasModifier("modifier_wind_waker")) then
            return
        end
    end
	-- diabled think less to avoid failing to last hit
    -- if J.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "team_roam") then return end

    ItemOps.ItemOpsThink(bot, state)

	if J.IsValid(state.hTargetCreep) then
		bot:Action_AttackUnit(state.hTargetCreep, true)
		return
	end

	-- Leash & validity guard to prevent pacing back and forth or chasing past enemy Barracks Line
	if state.targetUnit ~= nil then
		if (not J.Utils.IsValidUnit(state.targetUnit))
		or (not Helpers.CanBeAttacked(state.targetUnit, state))
		or (state.targetUnit:IsHero() and state.targetUnit:GetTeam() ~= bot:GetTeam() and Strategy.IsPastEnemyBarracksLine(state.targetUnit:GetLocation()))
		or (GetUnitToUnitDistance(bot, state.targetUnit) > 1800)  -- too far = drop it
		or (bot:GetActiveMode() == BOT_MODE_LANING and GetUnitToUnitDistance(bot, state.targetUnit) > bot:GetAttackRange() + 250)
		then
			state.targetUnit = nil
		end
	end

    if state.IsAvoidingAbilityZone then
        local avoidLoc = (Strategy.GetLineHazardSidestepLocation and Strategy.GetLineHazardSidestepLocation(bot)) or state.avoidanceMoveLoc
        if avoidLoc ~= nil then
            bot:Action_MoveToLocation(avoidLoc)
        else
            bot:Action_MoveToLocation(Utils.GetOffsetLocationTowardsTargetLocation(bot:GetLocation(), J.GetTeamFountain(), 600) + RandomVector(200))
        end
        return
    end

    if state.ShouldAttackSpecialUnit then
        state.AttackSpecialUnit.Think()
    end

    if state.towerCreepMode then
        bot:Action_AttackUnit(state.towerCreep, false)
        return
    end

    if state.isInIdleState then
        state.isInIdleState = J.CheckBotIdleState()
    end

    if GameTime() < (bot.ohaInvasionUntil or -1) and bot.ohaInvasionLoc ~= nil then
        local nInvasionEnemies = J.GetEnemiesNearLoc(bot.ohaInvasionLoc, 3600)
        local hInvTarget = nil
        local bestDist = 99999
        for _, enemy in ipairs(nInvasionEnemies) do
            if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) and Helpers.CanBeAttacked(enemy, state) then
                local d = GetUnitToUnitDistance(bot, enemy)
                if d < bestDist then
                    bestDist = d
                    hInvTarget = enemy
                end
            end
        end
        if hInvTarget ~= nil then
            state.targetUnit = hInvTarget
            bot:SetTarget(hInvTarget)
            if J.ShouldDarkWillowHoldShadowRealmAttack(bot, hInvTarget) then
                bot:Action_MoveToLocation(hInvTarget:GetExtrapolatedLocation(0.25))
            else
                local orbLoc = J.GetOrbWalkChaseLocation(bot, hInvTarget)
                if orbLoc ~= nil then
                    bot:Action_MoveToLocation(orbLoc)
                else
                    bot:Action_AttackUnit(hInvTarget, true)
                end
            end
            return
        end
        if GetUnitToLocationDistance(bot, bot.ohaInvasionLoc) > 600 then
            bot:Action_AttackMove(bot.ohaInvasionLoc + RandomVector(250))
            return
        end
        bot:Action_AttackMove(bot.ohaInvasionLoc + RandomVector(450))
        return
    end

    if state.ShouldHelpAlly and J.Utils.IsValidUnit(state.targetUnit) then
        if J.ShouldDarkWillowHoldShadowRealmAttack(bot, state.targetUnit) then
            bot:Action_MoveToLocation(state.targetUnit:GetExtrapolatedLocation(0.25))
        else
            local orbLoc = J.GetOrbWalkChaseLocation(bot, state.targetUnit)
            if orbLoc ~= nil then
                bot:Action_MoveToLocation(orbLoc)
            else
                bot:Action_AttackUnit(state.targetUnit, false)
            end
        end
        return
    end

    if (state.IsHeroCore or state.IsSupport) and J.Utils.IsValidUnit(state.targetUnit) then
        if J.ShouldDarkWillowHoldShadowRealmAttack(bot, state.targetUnit) then
            bot:Action_MoveToLocation(state.targetUnit:GetExtrapolatedLocation(0.25))
        else
            local orbLoc = J.GetOrbWalkChaseLocation(bot, state.targetUnit)
            if orbLoc ~= nil then
                bot:Action_MoveToLocation(orbLoc)
            else
                bot:Action_AttackUnit(state.targetUnit, false)
            end
        end
        return
    end
end

return M
