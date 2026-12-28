local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Helpers = require(GetScriptDirectory()..'/FunLib/team_roam/helpers')

local M = {}

-- ==============================
-- Support / Carry target selection
-- (guarded by emergency retreat)
-- ==============================
function M.SupportFindTarget(bot, state)
    if Helpers.CanNotUseAttack(bot) or DotaTime() < 0 then return nil, 0 end

    local IsModeSuitHit = Helpers.IsModeSuitToHitCreep(bot)
    local nAttackRange = math.min(bot:GetAttackRange() + 50, 1200)

    local nTarget = J.GetProperTarget(bot)
    local botMode = bot:GetActiveMode()
    local botLV   = bot:GetLevel()
    local botAD   = bot:GetAttackDamage()
    local botBAD  = Helpers.GetAttackDamageToCreep(bot) - 1

    if Helpers.CanBeAttacked(nTarget, state) and nTarget == state.targetUnit and GetUnitToUnitDistance(bot, nTarget) <= 1600 then
        if nTarget:GetTeam() == bot:GetTeam() then
            if nTarget:GetHealth() > Helpers.GetLastHitHealth(bot, nTarget, state) then
                return nTarget, BOT_MODE_DESIRE_VERYHIGH * 1.08
            end
            return nTarget, BOT_MODE_DESIRE_VERYHIGH * 1.04
        end
        if nTarget:IsCourier()
        and GetUnitToUnitDistance(bot, nTarget) <= nAttackRange + 300
        and J.GetHP(bot) > 0.3 and not J.IsRetreating(bot) then
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 1.5
        end
        if nTarget:IsHero() and (bot:GetCurrentMovementSpeed() < 300 or botLV >= 25) then
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 1.2
        end
        if J.IsPushing(bot) and not nTarget:IsHero() then return nil, 0 end
        if not nTarget:IsHero() and GetUnitToUnitDistance(bot, nTarget) < nAttackRange + 50 then
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 0.98
        end
        if not nTarget:IsHero() and GetUnitToUnitDistance(bot, nTarget) > nAttackRange + 300 then
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 0.7
        end
        return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 0.96
    end

	-- Avoid derailing laning/pushing for courier hunts
	if not J.IsInLaningPhase() and not J.IsPushing(bot) then
		local enemyCourier = Helpers.GetEnemyCourier(bot, nAttackRange + botLV * 2 + 20, state)  -- or +30 in carry version
		if enemyCourier ~= nil and not enemyCourier:IsAttackImmune() and not enemyCourier:IsInvulnerable()
		and J.GetHP(bot) > 0.3 and not J.IsRetreating(bot) then
			return enemyCourier, BOT_MODE_DESIRE_ABSOLUTE * 1.2
		end
	end

    if botMode == BOT_MODE_RETREAT and botLV > 9 and not Helpers.CanBeInVisible(bot) and Helpers.ShouldNotRetreat(bot, state) then
        nTarget = J.GetAttackableWeakestUnit(bot, nAttackRange + 50, true, true)
        if nTarget ~= nil then return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 1.09 end
    end

    local attackDamage = botBAD - 1
    local bSupYieldLaneCS = J.IsInLaningPhase() and J.GetPosition(bot) >= 4 and J.IsThereNonSelfCoreNearby(1200)
    if IsModeSuitHit and not bSupYieldLaneCS and not Helpers.HasHumanAlly(bot, state) and (J.GetHP(bot) > 0.5 or not bot:WasRecentlyDamagedByAnyHero(2.0)) then
        local nBonusRange = botLV > 20 and 200 or (botLV > 12 and 300 or 400)
        nTarget = Helpers.GetNearbyLastHitCreep(false, true, attackDamage, nAttackRange + nBonusRange, bot, state)
        if nTarget ~= nil then return nTarget, BOT_MODE_DESIRE_ABSOLUTE end

        local nEnemyTowers = bot:GetNearbyTowers(nAttackRange + 150, true)
        if Helpers.CanBeAttacked(nEnemyTowers[1], state) and J.IsWithoutTarget(bot) and Helpers.IsLastHitCreep(nEnemyTowers[1], botAD * 2, state) then
            return nEnemyTowers[1], BOT_MODE_DESIRE_ABSOLUTE
        end

        local nNeutrals = bot:GetNearbyNeutralCreeps(nAttackRange + 150)
        local nAllies = J.GetNearbyHeroes(bot, 1300, false, BOT_MODE_NONE)
        local bSupportYield = J.GetPosition(bot) >= 4
        if J.IsWithoutTarget(bot) and botMode ~= BOT_MODE_FARM and #nNeutrals > 0 and #nAllies <= 1 then
            for i = 1, #nNeutrals do
                local bHumanFarming = false
                local bCoreFarming = false
                for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
                    if J.IsValidHero(ally) then
                        local dToNeutral = GetUnitToUnitDistance(ally, nNeutrals[i])
                        if not ally:IsBot() and dToNeutral <= 700 then
                            bHumanFarming = true
                            break
                        end
                        if ally ~= bot and J.IsCore(ally) and dToNeutral <= 700 then
                            bCoreFarming = true
                        end
                    end
                end
                if bHumanFarming then break end
                if bSupportYield and bCoreFarming then break end

                if Helpers.CanBeAttacked(nNeutrals[i], state) and not Helpers.IsAllysTarget(bot, nNeutrals[i])
                and not J.IsTormentor(nNeutrals[i]) and not J.IsRoshan(nNeutrals[i])
                and Helpers.IsLastHitCreep(nNeutrals[i], attackDamage, state) then
                    return nNeutrals[i], BOT_MODE_DESIRE_ABSOLUTE
                end
            end
        end
    end

    local denyDamage = botAD + 3
    local nNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 750, true, BOT_MODE_NONE)
    if IsModeSuitHit and bot:GetLevel() <= 8
    and bot:GetNetWorth() < 13998
    and (J.GetHP(bot) > 0.38 or not bot:WasRecentlyDamagedByAnyHero(3.0))
    and (nNearbyEnemyHeroes[1] == nil or nNearbyEnemyHeroes[1]:GetLevel() < 10)
    and bot:DistanceFromFountain() > 3800
    and J.GetDistanceFromEnemyFountain(bot) > 5000 then

        local nWillAttackCreeps = Helpers.GetExceptRangeLastHitCreep(true, attackDamage * 1.1, 0, nAttackRange + 60, bot, state)
        if nWillAttackCreeps == nil or denyDamage > 130 or not Helpers.IsOthersTarget(bot, nWillAttackCreeps) or not Helpers.IsMostAttackDamage(bot) then
            nTarget = Helpers.GetNearbyLastHitCreep(false, false, denyDamage, nAttackRange + 300, bot, state)
            if nTarget ~= nil then return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 0.97 end
        end

        local nAllyTowers = bot:GetNearbyTowers(nAttackRange + 300, false)
        if J.IsWithoutTarget(bot) and #nAllyTowers > 0 then
            if Helpers.CanBeAttacked(nAllyTowers[1], state) and J.GetHP(nAllyTowers[1]) < 0.08 and Helpers.IsLastHitCreep(nAllyTowers[1], denyDamage * 3, state) then
                return nAllyTowers[1], BOT_MODE_DESIRE_ABSOLUTE
            end
        end
    end

    return nil, 0
end

function M.CarryFindTarget(bot, state)
    if Helpers.CanNotUseAttack(bot) or DotaTime() < 0 then return nil, 0 end

    local botName = state.botName
    local IsModeSuitHit = Helpers.IsModeSuitToHitCreep(bot)
    local nAttackRange = math.min(bot:GetAttackRange() + 50, 1170)
    if botName == "npc_dota_hero_templar_assassin" then nAttackRange = nAttackRange + 100 end

	local nTarget = J.GetProperTarget(bot);	
	local botHP   = bot:GetHealth()/bot:GetMaxHealth();
	local botMode = bot:GetActiveMode();
	local botLV   = bot:GetLevel();
    local botAD   = bot:GetAttackDamage() - 0.8
    local botBAD  = Helpers.GetAttackDamageToCreep(bot) - 1.2

    if Helpers.CanBeAttacked(nTarget, state) and nTarget == state.targetUnit and GetUnitToUnitDistance(bot, nTarget) <= 1600 then
        if nTarget:GetTeam() == bot:GetTeam() then
            if nTarget:GetHealth() > Helpers.GetLastHitHealth(bot, nTarget, state) then
                return nTarget, BOT_MODE_DESIRE_VERYHIGH * 1.08
            end
            return nTarget, BOT_MODE_DESIRE_VERYHIGH * 1.04
        end
        if nTarget:IsCourier()
        and GetUnitToUnitDistance(bot, nTarget) <= nAttackRange + 300
        and J.GetHP(bot) > 0.3 and not J.IsRetreating(bot) then
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 1.5
        end
        if nTarget:IsHero() and (bot:GetCurrentMovementSpeed() < 300 or botLV >= 25) then
            if botName == "npc_dota_hero_antimage" then
                local bAbility = bot:GetAbilityByName("antimage_blink")
                if bAbility ~= nil and bAbility:IsFullyCastable() then return nil, BOT_MODE_DESIRE_NONE end
            end
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 1.2
        end
        if J.IsPushing(bot) and not nTarget:IsHero() then return nil, 0 end
        if not nTarget:IsHero() and GetUnitToUnitDistance(bot, nTarget) < nAttackRange + 50 then
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 0.98
        end
        if not nTarget:IsHero() and GetUnitToUnitDistance(bot, nTarget) > nAttackRange + 300 then
            return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 0.7
        end
        return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 0.96
    end

    if bot:HasModifier('modifier_phantom_lancer_phantom_edge_boost') then
        return nil, 0
    end

	-- Avoid derailing laning/pushing for courier hunts
	if not J.IsInLaningPhase() and not J.IsPushing(bot) then
		local enemyCourier = Helpers.GetEnemyCourier(bot, nAttackRange + botLV * 2 + 20, state)  -- or +30 in carry version
		if enemyCourier ~= nil and not enemyCourier:IsAttackImmune() and not enemyCourier:IsInvulnerable()
		and J.GetHP(bot) > 0.3 and not J.IsRetreating(bot) then
			return enemyCourier, BOT_MODE_DESIRE_ABSOLUTE * 1.2
		end
	end

    if botMode == BOT_MODE_RETREAT
    and botName ~= "npc_dota_hero_bristleback"
    and botLV > 9
    and not Helpers.CanBeInVisible(bot)
    and Helpers.ShouldNotRetreat(bot, state) then
        nTarget = J.GetAttackableWeakestUnit(bot, nAttackRange + 50, true, true)
        if nTarget ~= nil then return nTarget, BOT_MODE_DESIRE_ABSOLUTE * 1.09 end
    end

    local cItem = J.IsItemAvailable("item_echo_sabre")
    if  cItem ~= nil and (cItem:IsFullyCastable() or cItem:GetCooldownTimeRemaining() < bot:GetAttackPoint() +0.8)
		and IsModeSuitHit
		and (botHP > 0.35 or not bot:WasRecentlyDamagedByAnyHero(1.0))
	then
		local echoDamage = botBAD *2;
		if (cItem:IsFullyCastable() or cItem:GetCooldownTimeRemaining() <  bot:GetAttackPoint())
		then
			nTarget = Helpers.GetNearbyLastHitCreep(true, true, echoDamage, 350, bot, state);
			if nTarget ~= nil then return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.98; end
		end
		local nEnemyTowers = bot:GetNearbyTowers(1000,true);			
		if (cItem:IsFullyCastable() or cItem:GetCooldownTimeRemaining() <  bot:GetAttackPoint() +0.8)
			and #nEnemyTowers == 0
		then
			for i=400, 580, 60 do
				nTarget = Helpers.GetExceptRangeLastHitCreep(true, echoDamage, 350, i, bot, state);
				if nTarget ~= nil 
				   then return nTarget,BOT_MODE_DESIRE_HIGH; end
			end
		end
	end

	local attackDamage = botBAD;
	if  IsModeSuitHit
		and not Helpers.HasHumanAlly( bot, state )
		and ( botHP > 0.5 or not bot:WasRecentlyDamagedByAnyHero(2.0))
	then
		local nBonusRange = 430;
		if botLV > 12 then nBonusRange = 380; end
		if botLV > 20 then nBonusRange = 330; end

		nTarget = Helpers.GetNearbyLastHitCreep(true, true, attackDamage, nAttackRange + nBonusRange, bot, state);
		if nTarget ~= nil
		then
			return nTarget,BOT_MODE_DESIRE_ABSOLUTE;
		end
	end

	local denyDamage = botAD + 3
	local nNearbyEnemyHeroes = bot:GetNearbyHeroes(650,true,BOT_MODE_NONE);
	if  IsModeSuitHit 
		and ( botHP > 0.38 or not bot:WasRecentlyDamagedByAnyHero(3.0))
		and (nNearbyEnemyHeroes[1] == nil or nNearbyEnemyHeroes[1]:GetLevel() < 12)
		and bot:DistanceFromFountain() > 3800
		and J.GetDistanceFromEnemyFountain(bot) > 5000
	then
		if bot:GetLevel() <= 8
		then
			local nWillAttackCreeps = Helpers.GetExceptRangeLastHitCreep(true, attackDamage *1.5, 0, nAttackRange +60, bot, state);
			if nWillAttackCreeps == nil
				or denyDamage > 130
				or not Helpers.IsOthersTarget(bot, nWillAttackCreeps)
				or not Helpers.IsMostAttackDamage(bot)
			then
				nTarget = Helpers.GetNearbyLastHitCreep(false, false, denyDamage, nAttackRange +300, bot, state);
				if nTarget ~= nil then
					return nTarget,BOT_MODE_DESIRE_ABSOLUTE *0.97;
				end
			end
		end

		local nAllyTowers = bot:GetNearbyTowers(nAttackRange + 300, false);
		if J.IsWithoutTarget(bot)
		   and #nAllyTowers > 0
		then
			if Helpers.CanBeAttacked(nAllyTowers[1], state)
			   and J.GetHP(nAllyTowers[1]) < 0.05
			   and Helpers.IsLastHitCreep(nAllyTowers[1],denyDamage * 3, state)
			then
				return nAllyTowers[1],BOT_MODE_DESIRE_ABSOLUTE;
			end
		end
	end

	if  IsModeSuitHit
		and bot:GetLevel() <= 8
		and Helpers.CanAttackTogether(bot)
		and (nNearbyEnemyHeroes[1] == nil or nNearbyEnemyHeroes[1]:GetLevel() < 12)
		and bot:DistanceFromFountain() > 3800
		and J.GetDistanceFromEnemyFountain(bot) > 5000
	 then
	     local nAllies = bot:GetNearbyHeroes(1200,false,BOT_MODE_NONE);
		 local nNum = Helpers.GetCanTogetherCount(nAllies)
		 local centerAlly = Helpers.GetMostDamageUnit(nAllies);
		 if centerAlly ~= nil and nNum >= 2
		 then
			local nTowerCreeps = centerAlly:GetNearbyLaneCreeps(1600,true);
			local nAllyTower = bot:GetNearbyTowers(1400,false);
			if(nAllyTower[1] ~= nil and nAllyTower[1]:GetAttackTarget() ~= nil)
			then
				local nTowerDamage = nAllyTower[1]:GetAttackDamage();
				local nTowerTarget = nAllyTower[1]:GetAttackTarget();
				for _,creep in pairs(nTowerCreeps)
				do
					if  nTowerTarget == creep
						and Helpers.CanBeAttacked(creep, state)
						and creep:GetHealth() < Helpers.GetLastHitHealth(nAllyTower[1],creep, state)
						and creep:GetHealth() > Helpers.GetLastHitHealth(bot,creep, state)
					then
						local togetherDamage = 0;
						local togetherCount = 0;
						for _,ally in pairs(nAllies)
						do
							if Helpers.CanAttackTogether(ally)
								and GetUnitToUnitDistance(ally,creep) <= ally:GetAttackRange() +50
							then
								togetherDamage = ally:GetAttackDamage() + togetherDamage;
								togetherCount =  togetherCount +1;
							end
						end
						if Helpers.IsLastHitCreep(creep,togetherDamage, state)
						   and togetherCount >= 2
						   and GetUnitToUnitDistance(bot,creep) <= bot:GetAttackRange() +50
						then
							return creep,BOT_MODE_DESIRE_ABSOLUTE;
						end
					end
				end
		    end

			local nWillAttackCreeps = Helpers.GetExceptRangeLastHitCreep(true, centerAlly:GetAttackDamage() *1.2, 0, 800, centerAlly, state);
			if nWillAttackCreeps == nil 
				or not Helpers.IsOthersTarget(bot, nWillAttackCreeps)
			then
				local nDenyCreeps = centerAlly:GetNearbyCreeps(1600,false);
				for _,creep in pairs(nDenyCreeps)
				do
					if Helpers.CanBeAttacked(creep, state)
					and creep:GetHealth()/creep:GetMaxHealth() < 0.5
					and not Helpers.IsLastHitCreep(creep,denyDamage, state)
					and not J.IsTormentor(creep)
					and not J.IsRoshan(creep)
					and string.find(creep:GetUnitName(), 'npc_dota_creep_')
					then
						local togetherDamage = 0;
						local togetherCount = 0;
						for _,ally in pairs(nAllies)
						do
							if Helpers.CanAttackTogether(ally)
								and GetUnitToUnitDistance(ally,creep) <= ally:GetAttackRange() + 150 
							then
								togetherDamage = ally:GetAttackDamage() + togetherDamage;
								togetherCount = togetherCount +1;
							end
						end
						if Helpers.IsLastHitCreep(creep,togetherDamage, state)
						   and togetherCount >= 2
						   and GetUnitToUnitDistance(bot,creep) <= bot:GetAttackRange() + 150
						then
							return creep,BOT_MODE_DESIRE_HIGH;
						end
					end
				end
			end
		end

	end

	local nNearbyEnemyHeroes = bot:GetNearbyHeroes(1600,true,BOT_MODE_NONE);
	local nEnemyLaneCreep = bot:GetNearbyLaneCreeps(1200, true);
	local nWillAttackCreeps = Helpers.GetExceptRangeLastHitCreep(true, attackDamage *1.2, 0, nAttackRange + 120, bot, state);
	if  IsModeSuitHit
		and botLV >= 8
		and nNearbyEnemyHeroes[1] == nil
		and ( attackDamage > 118 or bot:GetSecondsPerAttack() < 0.7 )
		and ( nWillAttackCreeps == nil or not Helpers.IsMostAttackDamage(bot) or not Helpers.IsOthersTarget(bot, nWillAttackCreeps))
	then
		local nEnemyTowers = bot:GetNearbyTowers(900,true);
		if botName ~= "npc_dota_hero_templar_assassin"
		then
			local nTwoHitCreeps = bot:GetNearbyLaneCreeps(nAttackRange +150, true);
			for _,creep in pairs(nTwoHitCreeps)
			do
				if Helpers.CanBeAttacked(creep, state)
				   and not Helpers.IsLastHitCreep(creep,attackDamage *1.2, state)
				   and not Helpers.IsOthersTarget(bot, creep)
				then
					local nAllyLaneCreep = bot:GetNearbyLaneCreeps(600, false);
					if Helpers.IsLastHitCreep(creep,attackDamage *2, state)
					then
						return creep,BOT_MODE_DESIRE_ABSOLUTE;
					elseif Helpers.IsLastHitCreep(creep,attackDamage *3 - 5, state) 
							and #nAllyLaneCreep == 0 and botLV >= 3						
						then
							return creep,BOT_MODE_DESIRE_ABSOLUTE *0.9;
					end
				end
			end
		end

		if  bot:DistanceFromFountain() > 3800 
			and not state.bePvNMode and bot:GetLevel() <= 6
			and J.GetDistanceFromEnemyFountain(bot) > 5000
			and nEnemyTowers[1] == nil
			and bot:GetNetWorth() < 19800
			and denyDamage > 110
		then
			local nTwoHitDenyCreeps = bot:GetNearbyCreeps(nAttackRange +120, false);
			for _,creep in pairs(nTwoHitDenyCreeps)
			do
				if Helpers.CanBeAttacked(creep, state)
				and creep:GetHealth()/creep:GetMaxHealth() < 0.5
				and Helpers.IsLastHitCreep(creep,denyDamage *2, state)
				and ( not Helpers.IsLastHitCreep(creep,denyDamage *1.2, state) or #nEnemyLaneCreep == 0 )
				and not Helpers.IsOthersTarget(bot, creep)
				and not J.IsTormentor(creep)
				and not J.IsRoshan(creep)
				and string.find(creep:GetUnitName(), 'npc_dota_creep_')
				then
					return creep,BOT_MODE_DESIRE_ABSOLUTE;
				end
			end
		end

		local nEnemysCreeps = bot:GetNearbyCreeps(1600,true)
		local nAttackAlly = J.GetSpecialModeAllies(bot, 2500, BOT_MODE_ATTACK);
		local nTeamFightLocation = J.GetTeamFightLocation(bot);
		local nDefendLane,nDefendDesire = J.GetMostDefendLaneDesire();
		if  Helpers.CanBeAttacked(nEnemysCreeps[1], state)
		and bot:GetHealth() > 300
		and not Helpers.IsAllysTarget(bot, nEnemysCreeps[1])
		and not J.IsRoshan(nEnemysCreeps[1])
		and (nEnemysCreeps[1]:GetTeam() == TEAM_NEUTRAL or attackDamage > 110)
		and ( not nEnemysCreeps[1]:IsAncientCreep() or attackDamage > 150 )
		and ( not J.IsKeyWordUnit("warlock", nEnemysCreeps[1]) or J.GetHP(bot) > 0.58 )		
		and ( nTeamFightLocation == nil or GetUnitToLocationDistance(bot,nTeamFightLocation) >= 3000 )
		and ( nDefendDesire <= 0.8 )
		and botMode ~= BOT_MODE_FARM
		and botMode ~= BOT_MODE_RUNE
		and botMode ~= BOT_MODE_LANING
		and botMode ~= BOT_MODE_ASSEMBLE
		and botMode ~= BOT_MODE_SECRET_SHOP
		and botMode ~= BOT_MODE_SIDE_SHOP
		and botMode ~= BOT_MODE_WARD
		and GetRoshanDesire() < BOT_MODE_DESIRE_HIGH	
		and not bot:WasRecentlyDamagedByAnyHero(2.0)
		and bot:GetAttackTarget() == nil
		and botLV >= 10
		and #nAttackAlly == 0
		and #nEnemyTowers == 0
		and not J.IsTormentor(nEnemysCreeps[1])
		and not J.IsRoshan(nEnemysCreeps[1])
		then
			if nEnemysCreeps[1]:GetTeam() == TEAM_NEUTRAL 
			   and J.IsInRange(bot, nEnemysCreeps[1], nAttackRange + 100)
			   and ( #nEnemysCreeps <= 2 
			         or attackDamage > 220 
					 or botName == "npc_dota_hero_antimage" )
			then
				J.Role['availableCampTable'] = Helpers.UpdateCommonCamp(nEnemysCreeps[1], J.Role['availableCampTable'], state);
			end
			return nEnemysCreeps[1],BOT_MODE_DESIRE_ABSOLUTE;
		end

		if bot:GetHealth() > 160 
		   and J.IsWithoutTarget(bot)
		then
			local nNeutrals = bot:GetNearbyNeutralCreeps(nAttackRange + 150);
			if #nNeutrals > 0
			   and botMode ~= BOT_MODE_FARM
			then
				for i = 1,#nNeutrals
				do
					local bHumanFarming = false
					local bCoreFarming = false
					for _, ally in ipairs(GetUnitList(UNIT_LIST_ALLIED_HEROES)) do
						if J.IsValidHero(ally) then
							local dToNeutral = GetUnitToUnitDistance(ally, nNeutrals[i])
							if not ally:IsBot() and dToNeutral <= 700 then
								bHumanFarming = true
								break
							end
							if ally ~= bot and J.IsCore(ally) and dToNeutral <= 700 then
								bCoreFarming = true
							end
						end
					end
					if bHumanFarming then break end
					if J.GetPosition(bot) >= 4 and bCoreFarming then break end

					if Helpers.CanBeAttacked(nNeutrals[i], state)
						and not Helpers.IsAllysTarget(bot, nNeutrals[i])
						and not J.IsTormentor(nNeutrals[i])
						and not J.IsRoshan(nNeutrals[i])
						and Helpers.IsLastHitCreep(nNeutrals[i],attackDamage * 2, state)
					then
						return nNeutrals[i],BOT_MODE_DESIRE_ABSOLUTE; 
					end
				end
			end
		end
	end
    return nil,0;
end

return M
