-- Neutral items and Dota 7.38-7.42 active item handlers.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )

local M = {}

function M.Register( X, state )
	X.ConsiderItemDesire["item_ironwood_tree"] = function( hItem )
		local bot = state.bot

		local nCastRange = 600
		local sCastType = 'ground'
		local hEffectTarget = nil
		local sCastMotive = nil

		if state.lastKACount == -1 then state.lastKACount = GetHeroKills( bot:GetPlayerID() ) + GetHeroAssists( bot:GetPlayerID() ) end

		if state.lastKACount < GetHeroKills( bot:GetPlayerID() ) + GetHeroAssists( bot:GetPlayerID() )
		then
			state.lastKACount = -1
			hEffectTarget = J.GetFaceTowardDistanceLocation( bot, nCastRange )
			sCastMotive = 'GG'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--精华指环
	X.ConsiderItemDesire["item_essence_ring"] = function( hItem )
		local bot = state.bot

		if bot:DistanceFromFountain() < 1000 then return 0 end

		local nCastRange = 600
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, 1400, true, BOT_MODE_NONE )

		if bot:GetMaxHealth() - bot:GetHealth() > 600
			and J.IsAllowedToSpam( bot, 200 )
		then
			hEffectTarget = bot
			sCastMotive = '治疗自己'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return X.ConsiderItemDesire["item_faerie_fire"]( hItem )

	end

	X.ConsiderItemDesire["item_ash_legion_shield"] = function( hItem )
		local bot = state.bot
		local nRadius = hItem:GetSpecialValueInt('block_radius')
		local unitList = GetUnitList(UNIT_LIST_ALLIES)

		local countControlledCreep = 0
		local countControlledHero = 0

		for _, unit in pairs(unitList) do
			if J.IsValid(unit) and J.IsInRange(bot, unit, nRadius) then
				local sUnitName = unit:GetUnitName()

				if unit:IsHero() and (unit:IsIllusion() or string.find(sUnitName, 'bear')) then
					countControlledHero = countControlledHero + 1
				end

				if string.find(sUnitName, 'golem') then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
				end

				if string.find(sUnitName, 'spiderlings')
				or string.find(sUnitName, 'forge_spirit')
				or string.find(sUnitName, 'golem')
				or string.find(sUnitName, 'boar')
				or string.find(sUnitName, 'furion_treant')
				or string.find(sUnitName, 'familiars')
				or unit:IsDominated()
				or unit:HasModifier('modifier_chen_holy_persuasion')
				then
					countControlledCreep = countControlledCreep + 1
				end
			end
		end

		if J.IsGoingOnSomeone(bot) then
			if bot:WasRecentlyDamagedByAnyHero(2.0) and (countControlledCreep >= 2 or countControlledHero >= 2) then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_flayers_bota"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

		if J.IsGoingOnSomeone(bot) then
			if  J.IsValidHero(botTarget)
			and J.CanBeAttacked(botTarget)
			and not J.IsSuspiciousIllusion(botTarget)
			and bAttacking
			then
				return BOT_ACTION_DESIRE_HIGH, nil, ITEM_TARGET_TYPE_NONE
			end
		end

		if J.IsDoingRoshan(bot) then
			if J.IsRoshan(botTarget)
			and J.CanBeAttacked(botTarget)
			and J.IsInRange(bot, botTarget, botAttackRange + 150)
			and #nEnemyHeroes == 0
			and bAttacking
			then
				return BOT_ACTION_DESIRE_HIGH, nil, ITEM_TARGET_TYPE_NONE
			end
		end

		if J.IsDoingTormentor(bot) then
			if J.IsTormentor(botTarget)
			and J.IsInRange(bot, botTarget, botAttackRange + 150)
			and #nEnemyHeroes == 0
			and bAttacking
			then
				return BOT_ACTION_DESIRE_HIGH, nil, ITEM_TARGET_TYPE_NONE
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_idol_of_screeauk"] = function( hItem )
		local bot = state.bot

		if J.IsGoingOnSomeone(bot) then
			if bot:WasRecentlyDamagedByAnyHero(2.0) and J.IsRunning(bot) then
				return BOT_ACTION_DESIRE_HIGH, nil, ITEM_TARGET_TYPE_NONE
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_jidi_pollen_bag"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		local nRadius = hItem:GetSpecialValueInt('debuff_radius')

		local nInRangeEnemy = J.GetEnemiesNearLoc(botLocation, nRadius)

		if J.IsInTeamFight(bot, 1200) then
	        if #nInRangeEnemy >= 2 then
	            local count = 0
	            for _, enemyHero in pairs(nInRangeEnemy) do
	                if J.IsValidHero(enemyHero)
	                and J.CanBeAttacked(enemyHero)
	                and J.CanCastOnNonMagicImmune(enemyHero)
					and not enemyHero:HasModifier('modifier_doom_bringer_doom_aura_enemy')
					and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
					and not enemyHero:HasModifier('modifier_ice_blast')
					and not enemyHero:HasModifier('modifier_item_spirit_vessel_damage')
	                then
	                    count = count + 1
	                end
	            end

	            if count >= 2 then
	                return BOT_ACTION_DESIRE_HIGH, nil, ITEM_TARGET_TYPE_NONE
	            end
	        end
	    end

	    if J.IsGoingOnSomeone(bot) then
	        if  J.IsValidHero(botTarget)
	        and J.CanBeAttacked(botTarget)
	        and J.IsInRange(bot, botTarget, nRadius)
	        and J.CanCastOnNonMagicImmune(botTarget)
	        and not botTarget:HasModifier('modifier_doom_bringer_doom_aura_enemy')
			and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
			and not botTarget:HasModifier('modifier_ice_blast')
			and not botTarget:HasModifier('modifier_item_spirit_vessel_damage')
	        then
				return BOT_ACTION_DESIRE_HIGH, nil, ITEM_TARGET_TYPE_NONE
	        end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_metamorphic_mandible"] = function( hItem )
		local bot = state.bot

		local nDuration = hItem:GetSpecialValueInt('duration')
		local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

		if J.IsGoingOnSomeone(bot) then
			if bot:WasRecentlyDamagedByAnyHero(2.0) then
				local enemyDamage = 0
				for _, enemyHero in pairs(nEnemyHeroes) do
					if  J.IsValidHero(enemyHero)
					and not J.IsSuspiciousIllusion(enemyHero)
					and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
					and not enemyHero:IsChanneling()
					then
						if enemyHero:GetAttackTarget() == bot
						or J.IsChasingTarget(enemyHero, bot)
						or enemyHero:IsFacingLocation(bot:GetLocation(), 15)
						or bot:WasRecentlyDamagedByHero(enemyHero, 3.0)
						then
							enemyDamage = enemyDamage + (enemyHero:GetAttackDamage() * enemyHero:GetAttackSpeed() * nDuration)
						end
					end
				end

				if bot:GetActualIncomingDamage(enemyDamage * 1.5, DAMAGE_TYPE_PHYSICAL) < bot:GetHealth() then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_riftshadow_prism"] = function( hItem )
		local bot = state.bot
		local fHealthCostPct = hItem:GetSpecialValueInt('health_cost')

		if J.IsGoingOnSomeone(bot) then
			if bot:WasRecentlyDamagedByAnyHero(2.0) and J.GetHealthAfter(bot:GetHealth() * fHealthCostPct) > 0.2 then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	--网虫腿
	X.ConsiderItemDesire["item_spider_legs"] = function( hItem )

		return X.ConsiderItemDesire["item_phase_boots"]( hItem )

	end

	--闪灵
	X.ConsiderItemDesire["item_flicker"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		if bot:DistanceFromFountain() < 600 or bot:IsRooted() then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 600
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, 800, true, BOT_MODE_NONE )

		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and bot:IsSilenced()
			then
				hEffectTarget = bot
				sCastMotive = '驱散沉默'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		-- Only use Flicker to blink while escaping if not hit by a player in last 3s (otherwise 7.42 blinks in place)
		if J.IsRetreating( bot )
			and #nInRangeEnmyList >= 1
			and ( not bot:WasRecentlyDamagedByAnyHero( 3.0 ) or bot:IsSilenced() )
		then
			hEffectTarget = bot
			sCastMotive = "撤退"
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end


		return BOT_ACTION_DESIRE_NONE

	end

	--幻术师披风
	X.ConsiderItemDesire["item_illusionsts_cape"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil

		if J.IsValid( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
		then
			hEffectTarget = botTarget
			sCastMotive = "辅助攻击"
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return X.ConsiderItemDesire["item_manta"]( hItem )

	end

	--林地神行靴
	X.ConsiderItemDesire["item_woodland_striders"] = function( hItem )
		local bot = state.bot

		if bot:DistanceFromFountain() < 600 then return 0 end

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil

		if J.IsRetreating( bot )
			and bot:WasRecentlyDamagedByAnyHero( 4.0 )
		then
			hEffectTarget = bot
			sCastMotive = "撤退"
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--堕天斧
	X.ConsiderItemDesire["item_fallen_sky"] = function( hItem )
		local bot = state.bot
		local team = state.team
		local botTarget = state.botTarget

		local nCastRange = 1600
		local sCastType = 'ground'
		local nRadius = 315
		local nCastDelay = 0.5
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )


		if J.IsGoingOnSomeone( bot )
		then
			local nAoeLocation = J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, 2 )
			if nAoeLocation ~= nil
			then
				hEffectTarget = nAoeLocation
				sCastMotive = 'Aoe'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			if J.IsValidHero( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
			then
				local nCastLocation = J.GetDelayCastLocation( bot, botTarget, nCastRange, nRadius, nCastDelay )
				if nCastLocation ~= nil
				then
					hEffectTarget = nCastLocation
					sCastMotive = "进攻"
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		if J.IsRetreating( bot )
			and bot:WasRecentlyDamagedByAnyHero( 3.0 )
		then
			local bLocation = J.GetLocationTowardDistanceLocation( bot, GetAncient( team ):GetLocation(), 1600 )
			local nAttackAllyList = J.GetNearbyHeroes(bot, 800, false, BOT_MODE_ATTACK )
			if bot:DistanceFromFountain() > 800
				and IsLocationPassable( bLocation )
				and ( #nAttackAllyList == 0 or bot:GetActiveModeDesire() > BOT_MODE_DESIRE_VERYHIGH * 0.9 )
				and #nInRangeEnmyList >= 1
			then
				hEffectTarget = bLocation
				sCastMotive = "撤退"
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--机械之心
	X.ConsiderItemDesire["item_ex_machina"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
			then
				local nSoltList = { 0, 1, 2, 3, 4, 5 }
				local nRemainTime = 0
				for _, nSlot in pairs( nSoltList )
				do
					local hItem = bot:GetItemInSlot( nSlot )
					if hItem ~= nil and hItem:GetName() ~= 'item_refresher'
					then
						local nCooldownTime = hItem:GetCooldownTimeRemaining()
						nRemainTime = nRemainTime + nCooldownTime
					end
				end

				if nRemainTime >= 30
				then
					hEffectTarget = botTarget
					sCastMotive = "刷新CD"
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--风暴宝器 (passive in 7.42)
	X.ConsiderItemDesire["item_stormcrafter"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	--杂技玩具
	X.ConsiderItemDesire["item_pogo_stick"] = function( hItem )
		local bot = state.bot
		local team = state.team
		local botTarget = state.botTarget
		local nMode = state.nMode

		local nCastRange = 1000
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		--追击敌人
		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.IsInRange( bot, botTarget, bot:GetAttackRange() + 400 )
				and J.CanCastOnMagicImmune( botTarget )
				and J.IsChasingTarget( bot, botTarget )
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( botTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end
		
		--撤退了推自己
		if ( nMode == BOT_MODE_RETREAT and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_HIGH )
		then
			
			if bot:IsFacingLocation( GetAncient( team ):GetLocation(), 20 )
				and bot:DistanceFromFountain() > 600
				and #nInRangeEnmyList >= 1
			then
				hEffectTarget = bot
				sCastMotive = '撤退了推自己'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--仙灵榴弹
	X.ConsiderItemDesire["item_paintball"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = 900 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.IsValidHero( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and J.CanCastOnTargetAdvanced( botTarget )
			and J.IsInRange( botTarget, bot, nCastRange )
		then
			hEffectTarget = botTarget
			sCastMotive = '仙灵榴弹:'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--行巫之祸
	X.ConsiderItemDesire["item_heavy_blade"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		local nCastRange = 500
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		--驱散友军
		for i = 1, #GetTeamPlayers( GetTeam() )
		do 
			local npcAlly = GetTeamMember( i )
			if J.IsValidHero( npcAlly )
				and J.IsInRange( bot, npcAlly, nCastRange + 100 )
			then
				if ( J.IsGoingOnSomeone( npcAlly ) or J.IsRetreating( npcAlly ) )
					and npcAlly:WasRecentlyDamagedByAnyHero( 2.0 )
					and J.GetHP( npcAlly ) < 0.85
				then
					local nEnemyList = J.GetNearbyHeroes(npcAlly,  300, true, BOT_MODE_NONE )
					local npcEnemy = nEnemyList[1]
					if J.IsValidHero( npcEnemy )
						and J.CanCastOnMagicImmune( npcEnemy )
					then
						hEffectTarget = npcAlly
						sCastMotive = "行巫之祸驱散友军:"..J.Chat.GetNormName( npcAlly )
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end	
		end
		
			
		--驱散敌军
		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
				and J.CanCastOnNonMagicImmune( botTarget )
			then
				-- if botTarget:HasModifier("")
					-- or botTarget:HasModifier("")
				if J.GetHP( botTarget ) < 0.7
				then
					hEffectTarget = botTarget
					sCastMotive = "行巫之祸驱散敌军:"..J.Chat.GetNormName( botTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end
		

		return BOT_ACTION_DESIRE_NONE

	end

	-- Trusty Shovel
	X.ConsiderItemDesire["item_trusty_shovel"] = function(hItem)
		local bot = state.bot
		if GetTeamMember(1):IsBot() then return BOT_ACTION_DESIRE_NONE end

		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1000)

		if nInRangeEnemy ~= nil and #nInRangeEnemy == 0
		then
			return BOT_ACTION_DESIRE_HIGH, bot:GetLocation(), 'ground', nil
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Arcane Ring
	X.ConsiderItemDesire["item_arcane_ring"] = function(hItem)
		return X.ConsiderItemDesire["item_arcane_boots"](hItem)
	end

	-- Pig Pole
	X.ConsiderItemDesire["item_unstable_wand"] = function(hItem)
		local bot = state.bot
		local nCastRange = 1600
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if nInRangeEnemy ~= nil and #nInRangeEnemy == 0
		and J.GetMP(bot) > 0.5
		and (J.IsRetreating(bot) or J.IsGoingOnSomeone(bot))
		then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Seeds of Serenity
	X.ConsiderItemDesire["item_seeds_of_serenity"] = function(hItem)
		local bot = state.bot
		local botTarget = state.botTarget
		local nRadius = 400
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)
		local nInRangeTower = bot:GetNearbyTowers(700, true)

		if J.IsFarming(bot)
		then	
			if J.IsAttacking(bot)
			then
				local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nRadius)
				if nNeutralCreeps ~= nil
				and ((#nNeutralCreeps >= 3)
					or (#nNeutralCreeps >= 2 and nNeutralCreeps[1]:IsAncientCreep()))
				then
					return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
				end

				local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(nRadius, true)
				if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 3
				then
					return BOT_ACTION_DESIRE_HIGH, bot:GetLocation()
				end
			end
		end

		if J.IsPushing(bot)
		then
			if nInRangeTower ~= nil and #nInRangeTower >= 1
			and J.IsValidBuilding(botTarget)
			and J.IsValidBuilding(nInRangeTower[1])
			and J.IsAttacking(bot)
			and botTarget == nInRangeTower[1]
			then
				return BOT_ACTION_DESIRE_HIGH, bot:GetLocation(), 'ground', nil
			end
		end

		if J.IsDoingRoshan(bot)
	    then
	        if J.IsRoshan(botTarget)
	        and J.IsInRange(bot, botTarget, nRadius)
	        and J.IsAttacking(bot)
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot:GetLocation(), 'ground', nil
	        end
	    end

	    if J.IsDoingTormentor(bot)
	    then
	        if J.IsTormentor(botTarget)
	        and J.IsInRange(bot, botTarget, nRadius)
	        and J.IsAttacking(bot)
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot:GetLocation(), 'ground', nil
	        end
	    end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Dagger of Ristul: self-cast, consume 100 HP for +25 damage for 8s, 30s CD
	X.ConsiderItemDesire["item_dagger_of_ristul"] = function(hItem)
		local bot = state.bot
		local botTarget = state.botTarget
		local sCastType = 'none'

		-- Don't use when low HP (costs 100 HP)
		if J.GetHP(bot) < 0.4 then return BOT_ACTION_DESIRE_NONE end

		-- Use when going on someone and have enough HP
		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidTarget(botTarget)
			and J.IsInRange(bot, botTarget, 800)
			and J.GetHP(bot) > 0.5
			then
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, nil
			end
		end

		-- Use when farming neutrals and healthy
		if J.IsFarming(bot) and J.IsAttacking(bot)
		and J.GetHP(bot) > 0.7
		then
			local nNeutralCreeps = bot:GetNearbyNeutralCreeps(600)
			if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2
			then
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Stonefeather Satchel: toggle between Feathers (MS) and Rocks (armor), 6s CD
	X.ConsiderItemDesire["item_stonefeather_satchel"] = function(hItem)
		local bot = state.bot
		local sCastType = 'none'
		local nEnemyHeroes = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE)

		-- Toggle to Rocks (armor) mode when in danger
		if #nEnemyHeroes >= 1
		and (J.IsRetreating(bot) or J.GetHP(bot) < 0.5)
		and not bot:HasModifier('modifier_item_stonefeather_satchel_rocks')
		then
			return BOT_ACTION_DESIRE_HIGH, bot, sCastType, nil
		end

		-- Toggle to Feathers (MS) mode when safe
		if #nEnemyHeroes == 0
		and not bot:HasModifier('modifier_item_stonefeather_satchel_feathers')
		then
			return BOT_ACTION_DESIRE_MODERATE, bot, sCastType, nil
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_royal_jelly"] = function(hItem)
		if state.royalJellyTime == nil
		then
			state.royalJellyTime = DotaTime()
		else
			if state.royalJellyTime < DotaTime() - 2.0
			then
				local targetAlly = nil

				for i = 1, #GetTeamPlayers( GetTeam() )
				do
					local allyHero = GetTeamMember(i)

					if J.IsValidHero(allyHero)
					and J.IsCore(allyHero)
					and not allyHero:IsIllusion()
					and not allyHero:HasModifier('modifier_royal_jelly')
					then
						targetAlly = allyHero
					end
				end

				if targetAlly ~= nil
				then
					state.royalJellyTime = nil
					return BOT_ACTION_DESIRE_HIGH, targetAlly, 'unit', nil
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Bullwhip
	X.ConsiderItemDesire["item_bullwhip"] = function(hItem)
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nCastRange = 850 + aetherRange

		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidHero(botTarget)
			and J.CanCastOnNonMagicImmune(botTarget)
			and J.IsChasingTarget(bot, botTarget)
			and not J.IsDisabled(botTarget)
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit', nil
			end
		end

		local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)
		for _, allyHero in pairs(nInRangeAlly)
		do
			if J.IsValidHero(allyHero)
			and J.CanCastOnNonMagicImmune(allyHero)
			then
				local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

				if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
				and J.IsRetreating(allyHero)
				and allyHero:DistanceFromFountain() > 1200
				and not J.IsRealInvisible(allyHero)
				and not J.IsDisabled(allyHero)
				then
					return BOT_ACTION_DESIRE_HIGH, allyHero, 'unit', nil
				end
			end
		end

		if hItem:IsFullyCastable()
		then
			return BOT_ACTION_DESIRE_HIGH, bot, 'unit', nil
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Light Collector
	X.ConsiderItemDesire["item_light_collector"] = function(hItem)
		local bot = state.bot
		local nRadius = 325
		local nInRangeTrees = bot:GetNearbyTrees(nRadius)

		if J.IsGoingOnSomeone(bot)
		then
			if nInRangeTrees ~= nil and #nInRangeTrees >= 3
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Iron Talon (removed in 7.42)
	X.ConsiderItemDesire["item_iron_talon"] = function(hItem)
		return BOT_ACTION_DESIRE_NONE
	end

	-- Craggy Coat
	X.ConsiderItemDesire["item_craggy_coat"] = function(hItem)
		local bot = state.bot
		local botTarget = state.botTarget
		local nRadius = 1200

		if J.IsInTeamFight(bot)
		then
			local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)

	        if realEnemyCount ~= nil and #realEnemyCount >= 2
			and bot:WasRecentlyDamagedByAnyHero(1.5)
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
		end

	    if J.IsGoingOnSomeone(bot)
		then
			local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)

	        if J.IsValidTarget(botTarget)
	        and J.IsAttacking(botTarget)
			and bot:WasRecentlyDamagedByAnyHero(1.3)
	        and J.IsInRange(bot, botTarget, 600)
	        and not J.IsSuspiciousIllusion(botTarget)
	        then
	            local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

	            if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
	            and #nInRangeAlly >= #nTargetInRangeAlly
	            then
	                return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	            end
	        end
		end

		if J.IsDoingRoshan(bot)
	    then
	        if J.IsRoshan(botTarget)
	        and J.IsInRange(bot, botTarget, 500)
	        and J.IsAttacking(bot)
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

	    if J.IsDoingTormentor(bot)
	    then
	        if J.IsTormentor(botTarget)
	        and J.IsInRange(bot, botTarget, 500)
	        and J.IsAttacking(bot)
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Psychic Headband
	X.ConsiderItemDesire["item_psychic_headband"] = function(hItem)
		local bot = state.bot
		local aetherRange = state.aetherRange
		local nCastRange = 600 + aetherRange
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nCastRange)

		if J.IsRetreating(bot)
		then	
			if J.IsValidHero(nInRangeEnemy[1])
			and J.CanCastOnNonMagicImmune(nInRangeEnemy[1])
			and J.IsRunning(nInRangeEnemy[1])
			and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
			and not J.IsSuspiciousIllusion(nInRangeEnemy[1])
			and not J.IsDisabled(nInRangeEnemy[1])
			then
				return BOT_ACTION_DESIRE_HIGH, nInRangeEnemy[1], 'unit', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Ogre Seal Totem
	X.ConsiderItemDesire["item_ogre_seal_totem"] = function(hItem)
		local bot = state.bot
		local botTarget = state.botTarget
		local nFlopRadius = 275
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nFlopRadius * 2)

		if J.IsGoingOnSomeone(bot)
		then
			local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)

			if J.IsValidTarget(botTarget)
			and J.CanCastOnNonMagicImmune(botTarget)
			and bot:IsFacingLocation(botTarget:GetLocation(), 5)
			and J.IsInRange(bot, botTarget, nFlopRadius * 2)
			and not J.IsInRange(bot, botTarget, nFlopRadius - 75)
			and not J.IsSuspiciousIllusion(botTarget)
			and not bot:HasModifier('modifier_abaddon_borrowed_time')
			and not bot:HasModifier('modifier_necrolyte_reapers_scythe')
			and not J.IsLocationInChrono(botTarget:GetLocation())
			and not J.IsLocationInBlackHole(botTarget:GetLocation())
			then
				local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1000, false, BOT_MODE_NONE)

				if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
				and #nInRangeAlly >= #nTargetInRangeAlly
				then
					return BOT_ACTION_DESIRE_HIGH, bot, 'unit', nil
				end
			end
		end

		if J.IsRetreating(bot)
		then	
			if J.IsValidHero(nInRangeEnemy[1])
			and J.IsRunning(nInRangeEnemy[1])
			and bot:IsFacingLocation(J.GetEscapeLoc(), 15)
			and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_doubloon"] = function(hItem)
		local bot = state.bot
		local botTarget = state.botTarget
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1000)

		if J.IsGoingOnSomeone(bot)
		then
			local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)

			if J.IsValidTarget(botTarget)
			and J.IsInRange(bot, botTarget, 1000)
			and J.GetHP(bot) > 0.8
			and J.GetMP(bot) < 0.5
			and state.currState == 'mana'
			and not J.IsSuspiciousIllusion(botTarget)
			then
				state.currState = 'health'
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		if J.IsRetreating(bot)
		then	
			if J.IsValidHero(nInRangeEnemy[1])
			and J.IsRunning(nInRangeEnemy[1])
			and nInRangeEnemy[1]:IsFacingLocation(bot:GetLocation(), 30)
			and bot:WasRecentlyDamagedByAnyHero(1.5)
			and J.GetHP(bot) < 0.5
			and J.GetMP(bot) > 0.75
			and state.currState == 'health'
			then
				state.currState = 'mana'
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Ninja Gear
	X.ConsiderItemDesire["item_ninja_gear"] = function(hItem)
		local bot = state.bot
		local team = state.team
		local botTarget = state.botTarget
		local nMode = state.nMode
		local nCastRange = 1600

		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidTarget(botTarget)
			and J.CanCastOnMagicImmune(botTarget)
			and J.IsInRange(bot, botTarget, 2800)
			and not J.IsInRange(bot, botTarget, botTarget:GetCurrentVisionRange() + 200)
			and not J.IsSuspiciousIllusion(botTarget)
			then
				local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(800, true)
				local nEnemyTowers = bot:GetNearbyTowers(700, true)

				if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps == 0
				and nEnemyTowers ~= nil and #nEnemyTowers == 0
				then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
				end
			end
		end

		if J.IsDefending(bot)
		then
			local nMode = bot:GetActiveMode()
			local nLane = LANE_MID

			if nMode == BOT_MODE_PUSH_TOWER_TOP then nLane = LANE_TOP end
			if nMode == BOT_MODE_PUSH_TOWER_BOT then nLane = LANE_BOT end

			local nPushLoc = GetLaneFrontLocation(team, nLane, 0)
			if GetUnitToLocationDistance(bot, nPushLoc) > 3200
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		if J.IsDoingRoshan(bot)
	    then
	        if J.CheckTimeOfDay() == 'day'
	        and GetUnitToLocationDistance(bot, J.Utils.RadiantRoshanLoc) > 3200
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end

			if J.CheckTimeOfDay() == 'night'
	        and GetUnitToLocationDistance(bot, J.Utils.DireRoshanLoc) > 3200
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Trickster Cloak
	X.ConsiderItemDesire["item_trickster_cloak"] = function(hItem)
		return X.ConsiderItemDesire["item_invis_sword"](hItem)
	end

	-- Havoc Hammer
	X.ConsiderItemDesire["item_havoc_hammer"] = function(hItem)
		local bot = state.bot
		local botTarget = state.botTarget
		local nRadius = 400
		local nDamage = 175 + bot:GetAttributeValue(ATTRIBUTE_STRENGTH) * 1.5

		local nEnemyHeroes = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)
	    for _, enemyHero in pairs(nEnemyHeroes)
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
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

		if J.IsInTeamFight(bot, 1200)
		then
			local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1000)

			if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
	        then
	            local realEnemyCount = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)

	            if realEnemyCount ~= nil and #realEnemyCount >= 2
	            and not J.IsLocationInChrono(nInRangeEnemy[1]:GetLocation())
	            and not J.IsLocationInBlackHole(nInRangeEnemy[1]:GetLocation())
	            then
	                return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	            end
			end
		end

		if J.IsGoingOnSomeone(bot)
		then
			local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)

			if J.IsValidTarget(botTarget)
			and J.CanCastOnNonMagicImmune(botTarget)
			and J.IsInRange(bot, botTarget, nRadius)
			and J.IsRunning(botTarget)
			and bot:IsFacingLocation(botTarget:GetLocation(), 30)
			and not botTarget:IsFacingLocation(bot:GetLocation(), 90)
			and not J.IsSuspiciousIllusion(botTarget)
			and not J.IsDisabled(botTarget)
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		if J.IsDoingRoshan(bot)
	    then
	        if J.IsRoshan(botTarget)
	        and J.IsInRange(bot, botTarget, nRadius)
	        and J.IsAttacking(bot)
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

	    if J.IsDoingTormentor(bot)
	    then
	        if J.IsTormentor(botTarget)
	        and J.IsInRange(bot, botTarget, nRadius)
	        and J.IsAttacking(bot)
	        then
	            return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Martyrdom
	X.ConsiderItemDesire["item_martyrs_plate"] = function(hItem)
		local bot = state.bot
		local nRadius = 900

		if J.IsInTeamFight(bot)
		then
			local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), nRadius)
			local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)

			if nInRangeEnemy ~= nil and #nInRangeEnemy >= 2
			then
				if J.IsValidHero(nInRangeEnemy[1])
				and J.IsValidHero(nInRangeEnemy[2])
				and J.IsAttacking(nInRangeEnemy[1])
				and J.IsAttacking(nInRangeEnemy[2])
				and J.GetHP(bot) > 0.88
				and bot:GetHealth() >= 3800
				and not bot:WasRecentlyDamagedByAnyHero(0.8)
				then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Force Boots
	X.ConsiderItemDesire["item_force_boots"] = function( hItem )
		local bot = state.bot
		local team = state.team
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nCastRange = 700 + aetherRange
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)

		if J.IsStuck(bot)
		then
			return BOT_ACTION_DESIRE_HIGH, bot, 'unit', nil
		end

		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidTarget(botTarget)
			and J.IsInRange(bot, botTarget, 900)
			and X.IsWithoutSpellShield(botTarget)
			and not J.IsSuspiciousIllusion(botTarget)
			and not J.IsLocationInChrono(botTarget:GetLocation())
			and not J.IsLocationInBlackHole(botTarget:GetLocation())
			and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
			then
				local nInRangeAlly = J.GetNearbyHeroes(bot,1200, false, BOT_MODE_NONE)
				local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

				if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
				and #nInRangeAlly >= #nTargetInRangeAlly
				then
					if bot:IsFacingLocation(botTarget:GetLocation(), 15)
					and #nInRangeAlly >= #nTargetInRangeAlly + 1
					then
						return BOT_ACTION_DESIRE_HIGH, bot, 'unit', nil
					end

					local allyCenterLocation = J.GetCenterOfUnits(nInRangeAlly)
					if botTarget:IsFacingLocation(allyCenterLocation, 15)
					and GetUnitToLocationDistance(bot, allyCenterLocation ) >= 750
					then
						return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit', nil
					end	
				end		
			end
		end

		if J.IsRetreating(bot)
		then
			if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
			and bot:IsFacingLocation(J.GetEscapeLoc(), 30)
			and bot:DistanceFromFountain() > 600
			and not J.IsRealInvisible(bot)
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'unit', nil
			end
		end

		local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)
		for _, allyHero in pairs(nInRangeAlly)
		do
			if J.IsValidHero(allyHero)
			and J.CanCastOnNonMagicImmune(allyHero)
			then
				local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

				if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
				and J.IsRetreating(allyHero)
				and allyHero:IsFacingLocation(J.GetEscapeLoc(), 30)
				and allyHero:DistanceFromFountain() > 600
				and allyHero:WasRecentlyDamagedByAnyHero(2.2)
				and not J.IsRealInvisible(allyHero)
				then
					return BOT_ACTION_DESIRE_HIGH, allyHero, 'unit', nil
				end

				if J.IsGoingOnSomeone(allyHero)
				then
					local allyTarget = J.GetProperTarget(allyHero)

					if J.IsValidHero(allyTarget)
					and J.CanCastOnNonMagicImmune(allyTarget)
					and allyHero:IsFacingLocation(allyTarget:GetLocation(), 15 )
					and GetUnitToUnitDistance(allyHero, allyTarget) > allyHero:GetAttackRange() + 50
					and GetUnitToUnitDistance(allyHero, allyTarget) < allyHero:GetAttackRange() + 700
					and J.IsRunning(allyTarget)
					and J.GetEnemyCount(allyHero, 1600) <= 3
					and not allyTarget:IsFacingLocation(allyHero:GetLocation(), 40)
					and not J.IsSuspiciousIllusion(allyTarget)
					then
						return BOT_ACTION_DESIRE_HIGH, allyHero, 'unit', nil
					end
				end

				if J.IsStuck(allyHero)
				then
					return BOT_ACTION_DESIRE_HIGH, allyHero, 'unit', nil
				end
			end

		end

		if bot:DistanceFromFountain() < 2800
		then
			for _, enemyHero in pairs(nInRangeEnemy)
			do
				if J.IsValidHero(enemyHero)
				and J.CanCastOnMagicImmune(enemyHero)
				and enemyHero:IsFacingLocation(GetAncient(team):GetLocation(), 30)
				and GetUnitToLocationDistance(enemyHero, GetAncient(team):GetLocation()) < 1600
				and not J.IsSuspiciousIllusion(enemyHero)
				then
					local nInRangeAlly = J.GetNearbyHeroes(bot,1000, false, BOT_MODE_NONE)
					local nTargetInRangeAlly = J.GetNearbyHeroes(enemyHero, 1000, false, BOT_MODE_NONE)

					if nInRangeAlly ~= nil and nTargetInRangeAlly ~= nil
					and #nInRangeAlly >= #nTargetInRangeAlly
					then
						return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit', nil
					end
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Seer Stone
	X.ConsiderItemDesire["item_seer_stone"] = function(hItem)
		local bot = state.bot
		local nRadius = 800

		-- In Fights
		if J.IsGoingOnSomeone(bot)
		then
			local nLocationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), 1600, nRadius, 0, 0)
			local nInRangeEnemy = J.GetEnemiesNearLoc(nLocationAoE.targetloc, nRadius)

			local targetHero = nil
			for _, enemyHero in pairs(nInRangeEnemy)
			do
				if J.IsValidHero(enemyHero)
				and J.IsInRange(bot, enemyHero, nRadius)
				and J.CanCastOnMagicImmune(enemyHero)
				and J.HasInvisibilityOrItem(enemyHero)
				and not enemyHero:HasModifier('modifier_slardar_amplify_damage')
				and not enemyHero:HasModifier('modifier_item_dustofappearance')
				and not J.Site.IsLocationHaveTrueSight(enemyHero:GetLocation())
				then
					return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'ground', nil
				end
			end

		end

		-- For Roshan Scout
		local nInSightEnemy = 0
		for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
		do
			if J.IsValidHero(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero)
			then
				nInSightEnemy = nInSightEnemy + 1
			end
		end

		if J.IsRoshanAlive()
		and nInSightEnemy == 0
		then
			if J.CheckTimeOfDay() == 'day'
			and GetUnitToLocationDistance(bot, J.Utils.RadiantRoshanLoc) > 1600
			then
				return BOT_ACTION_DESIRE_HIGH, J.Utils.RadiantRoshanLoc, 'ground', nil
			end

			if J.CheckTimeOfDay() == 'night'
			and GetUnitToLocationDistance(bot, J.Utils.DireRoshanLoc) > 1600
			then
				return BOT_ACTION_DESIRE_HIGH, J.Utils.DireRoshanLoc, 'ground', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Book of the Dead
	X.ConsiderItemDesire["item_demonicon"] = function(hItem)
		local bot = state.bot
		local botTarget = state.botTarget
		local nCastRange = 750
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		if J.IsPushing(bot)
		then
			local nEnemyTowers = bot:GetNearbyTowers(900, true)
			local nLaneCreeps = bot:GetNearbyLaneCreeps(900, false)

			if nEnemyTowers ~= nil and #nEnemyTowers >= 1
			and nLaneCreeps ~= nil and #nLaneCreeps >= 3
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		if J.IsValidTarget(botTarget)
		and J.IsInRange(bot, botTarget, 1000)
		and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
		then
			local nTargetInRangeAlly = J.GetNearbyHeroes(botTarget, 1000, false, BOT_MODE_NONE)

			if nTargetInRangeAlly ~= nil
			then
				if #nTargetInRangeAlly == 0
				-- and J.IsCore(botTarget)
				then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
				end

				if #nTargetInRangeAlly >= 1
				then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Arcanist's Armor
	X.ConsiderItemDesire["item_force_field"] = function(hItem)
		local bot = state.bot
		local nRadius = 1200
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)


		for _, enemyHero in pairs(nInRangeEnemy)
		do
			if J.IsValidHero(enemyHero)
			and enemyHero:GetAttackTarget() == bot
			and (bot:WasRecentlyDamagedByHero(enemyHero, 5)
				or J.IsAttackProjectileIncoming(bot, 500))
			and not J.IsSuspiciousIllusion(enemyHero)
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Pirate Hat (removed in 7.42)
	X.ConsiderItemDesire["item_pirate_hat"] = function(hItem)
		return BOT_ACTION_DESIRE_NONE
	end

	-- Mana Draught
	X.ConsiderItemDesire["item_mana_draught"] = function( hItem )
		local bot = state.bot
		local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

		if #nEnemyHeroes == 0
		or (J.IsValidHero(nEnemyHeroes[1]) and not J.IsInRange(bot, nEnemyHeroes[1], 800) and not bot:WasRecentlyDamagedByAnyHero(5.0))
		then
			if J.GetMP(bot) < 0.5 then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Pollywog Charm
	X.ConsiderItemDesire["item_polliwog_charm"] = function( hItem )
		local bot = state.bot
		local nCastRange = 1000

		if bot:GetMana() < 75 + 40 then
			return BOT_ACTION_DESIRE_NONE
		end

		local nAllyHeroes = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)
		local hNeedHealAlly = nil
		local nNeedHealAllyHealth = 99999
		for _, allyHero in pairs(nAllyHeroes) do
			if J.IsValidHero(allyHero)
			and not allyHero:IsIllusion()
			and not allyHero:HasModifier("modifier_abaddon_borrowed_time")
			and not allyHero:HasModifier("modifier_necrolyte_reapers_scythe")
			and not allyHero:HasModifier("modifier_filler_heal")
			and not allyHero:HasModifier("modifier_elixer_healing")
			and not allyHero:HasModifier("modifier_flask_healing")
			and not allyHero:HasModifier("modifier_juggernaut_healing_ward_heal")
			and not allyHero:HasModifier("modifier_juggernaut_healing_ward_heal")
			and not allyHero:IsChanneling()
			and (allyHero:GetMaxHealth() - allyHero:GetHealth() > 100)
			then
				if allyHero:GetHealth() < nNeedHealAllyHealth then
					hNeedHealAlly = allyHero
					nNeedHealAllyHealth = allyHero:GetHealth()
				end
			end
		end

		if hNeedHealAlly ~= nil then
			return BOT_ACTION_DESIRE_HIGH, hNeedHealAlly, 'unit', nil
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Ripper's Lash
	X.ConsiderItemDesire["item_rippers_lash"] = function( hItem )
		local bot = state.bot
		local nCastRange = 700
		local nRadius = 200

		local nAllyHeroes = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)
		for _, allyHero in pairs(nAllyHeroes) do
			if J.IsValidHero(allyHero) and not allyHero:IsIllusion() then
				local hAllyTarget = allyHero:GetAttackTarget()
				if J.IsGoingOnSomeone(allyHero) and J.IsAttacking(allyHero) then
					if J.IsValidHero(hAllyTarget)
					and J.CanBeAttacked(hAllyTarget)
					and J.IsInRange(allyHero, hAllyTarget, allyHero:GetAttackRange() + 50)
					and J.IsInRange(bot, hAllyTarget, nCastRange)
					and not J.IsSuspiciousIllusion(hAllyTarget)
					and not hAllyTarget:HasModifier('modifier_abaddon_borrowed_time')
					and not hAllyTarget:HasModifier('modifier_necrolyte_reapers_scythe')
					and not hAllyTarget:HasModifier('modifier_dazzle_shallow_grave')
					then
						local nLocationAoE = bot:FindAoELocation(true, true, hAllyTarget:GetLocation(), 0, nRadius, 0, 0)
						if nLocationAoE.count >= 2 then
							return BOT_ACTION_DESIRE_HIGH, nLocationAoE.targetloc, 'point', nil
						else
							return BOT_ACTION_DESIRE_HIGH, hAllyTarget:GetLocation(), 'point', nil
						end
					end
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Gale Guard
	X.ConsiderItemDesire["item_gale_guard"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget
	    local nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	    local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

		if bot:HasModifier('modifier_abaddon_aphotic_shield') or not J.CanBeAttacked(bot) then
			return BOT_ACTION_DESIRE_NONE
		end

		if bot:IsRooted() and #nEnemyHeroes > 0 then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
		end

		if J.IsGoingOnSomeone(bot) then
			if J.IsValidHero(botTarget)
			and J.IsInRange(bot, botTarget, bot:GetAttackRange() + 300)
			and (J.GetHP(bot) < 0.65 and bot:WasRecentlyDamagedByAnyHero(3.0))
			and not J.IsSuspiciousIllusion(botTarget)
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

		if J.IsRetreating(bot) and not J.IsRealInvisible(bot) then
			for _, enemyHero in pairs(nEnemyHeroes) do
	            if J.IsValidHero(enemyHero)
	            and J.IsInRange(bot, enemyHero, 800)
	            and J.IsChasingTarget(enemyHero, bot)
				and not J.IsSuspiciousIllusion(enemyHero)
	            then
	                if #nEnemyHeroes > #nAllyHeroes or (J.GetHP(bot) < 0.55 and bot:WasRecentlyDamagedByAnyHero(3.0)) then
	                    return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	                end
	            end
	        end
		end

	    if J.IsFarming(bot) then
	        local nEnemyCreeps = bot:GetNearbyCreeps(1600, true)
			if nEnemyCreeps then
				if  J.IsValid(nEnemyCreeps[1])
				and J.CanBeAttacked(nEnemyCreeps[1])
				and J.GetHP(bot) < 0.25
				and J.IsAttacking(bot)
				then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
				end
			end
	    end

	    if J.IsDoingRoshan(bot) then
	        if  J.IsRoshan(botTarget)
			and J.CanBeAttacked(botTarget)
	        and J.IsInRange(bot, botTarget, 500)
	        and J.IsAttacking(bot)
			and J.GetHP(bot) < 0.5
	        then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

	    if J.IsDoingTormentor(bot) then
	        if  J.IsTormentor(botTarget)
	        and J.IsInRange(bot, botTarget, 400)
	        and J.IsAttacking(bot)
			and J.GetHP(bot) < 0.5
	        then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	        end
	    end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Crippling Crossbow
	X.ConsiderItemDesire["item_crippling_crossbow"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget
		local nCastRange = J.GetProperCastRange(false, bot, hItem:GetCastRange())
		local nDamage = hItem:GetSpecialValueInt('damage')

		local nAllyHeroes = bot:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
	    local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

		for _, enemyHero in pairs(nEnemyHeroes) do
	        if  J.IsValidHero(enemyHero)
	        and J.IsInRange(bot, enemyHero, nCastRange)
			and not J.IsInRange(bot, enemyHero, nCastRange / 2)
	        and J.CanCastOnNonMagicImmune(enemyHero)
	        and J.CanCastOnTargetAdvanced(enemyHero)
	        then
	            if  J.CanKillTarget(enemyHero, nDamage, DAMAGE_TYPE_MAGICAL)
	            and not enemyHero:HasModifier('modifier_abaddon_borrowed_time')
	            and not enemyHero:HasModifier('modifier_dazzle_shallow_grave')
	            and not enemyHero:HasModifier('modifier_necrolyte_reapers_scythe')
	            and not enemyHero:HasModifier('modifier_oracle_false_promise_timer')
	            then
	                return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit', nil
	            end
	        end
	    end

		if J.IsGoingOnSomeone(bot) then
			if J.IsValidHero(botTarget)
			and J.CanBeAttacked(botTarget)
			and J.CanCastOnNonMagicImmune(botTarget)
			and J.CanCastOnTargetAdvanced(botTarget)
			and J.IsInRange(bot, botTarget, nCastRange)
			and not J.IsInRange(bot, botTarget, nCastRange / 2)
			and J.IsChasingTarget(bot, botTarget)
			then
				return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit', nil
			end
		end

		if J.IsRetreating(bot) and not J.IsRealInvisible(bot) then
			for _, enemyHero in pairs(nEnemyHeroes) do
	            if  J.IsValidHero(enemyHero)
	            and J.IsInRange(bot, enemyHero, nCastRange)
	            and J.CanCastOnNonMagicImmune(enemyHero)
	            and J.CanCastOnTargetAdvanced(enemyHero)
	            and J.IsChasingTarget(enemyHero, bot)
	            and not J.IsDisabled(enemyHero)
	            then
	                if #nEnemyHeroes > #nAllyHeroes or (J.GetHP(bot) < 0.55 and bot:WasRecentlyDamagedByAnyHero(3.0)) then
	                    return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit', nil
	                end
	            end
	        end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Pyrrhic Cloak
	X.ConsiderItemDesire["item_pyrrhic_cloak"] = function( hItem )
		local bot = state.bot
		local nCastRange = J.GetProperCastRange(false, bot, hItem:GetCastRange())

	    local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

		if J.IsNotAttackProjectileIncoming(bot, 400)
		and J.IsValidHero(nEnemyHeroes[1])
		and J.IsInRange(bot, nEnemyHeroes[1], nCastRange)
		and J.CanCastOnNonMagicImmune(nEnemyHeroes[1])
		and J.CanCastOnTargetAdvanced(nEnemyHeroes[1])
		then
			return BOT_ACTION_DESIRE_HIGH, nEnemyHeroes[1], 'unit', nil
		end

		for _, enemyHero in pairs(nEnemyHeroes)do
			if J.IsValidHero(enemyHero)
			and J.IsInRange(bot, enemyHero, nCastRange)
			and J.CanCastOnNonMagicImmune(enemyHero)
			and J.CanCastOnTargetAdvanced(enemyHero)
			and (enemyHero:GetAttackTarget() == bot)
			and (bot:WasRecentlyDamagedByHero(enemyHero, 3.0) or J.IsAttackProjectileIncoming(bot, 1000))
			then
				return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit', nil
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Minotaur Horn
	X.ConsiderItemDesire["item_minotaur_horn"] = function( hItem )
		local bot = state.bot
		if bot:IsMagicImmune()
		or not J.CanBeAttacked(bot)
		or not bot:HasModifier('modifier_item_lotus_orb_active')
	    or not bot:HasModifier('modifier_antimage_spell_shield')
		then
	        return BOT_ACTION_DESIRE_NONE
	    end

	    local nEnemyHeroes = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

		if (J.IsGoingOnSomeone(bot) or (J.IsRetreating(bot) and not J.IsRealInvisible(bot)))
	    and #nEnemyHeroes > 0
		then
			if bot:IsRooted() then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end

	        local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 600)
			if bot:IsSilenced()
	        and #nInRangeEnemy >= 2
	        and not bot:HasModifier('modifier_item_mask_of_madness_berserk')
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end

			if J.IsNotAttackProjectileIncoming(bot, 300)
			or J.IsWillBeCastUnitTargetSpell(bot, 300)
			or J.IsWillBeCastPointSpell(bot, 300)
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end

	        nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)
			if #nInRangeEnemy > #nAllyHeroes
	        and J.GetHP(bot) < 0.6
	        and J.IsValidHero(nInRangeEnemy[1])
	        and (J.IsChasingTarget(nInRangeEnemy[1], bot) or nInRangeEnemy[1]:GetAttackTarget() == bot)
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end
		end

	    if bot:HasModifier('modifier_jakiro_macropyre_burn')
	    or bot:HasModifier('modifier_lich_chainfrost_slow')
	    or bot:HasModifier('modifier_crystal_maiden_freezing_field_slow')
	    or bot:HasModifier('modifier_puck_coiled')
	    or bot:HasModifier('modifier_skywrath_mystic_flare_aura_effect')
	    or bot:HasModifier('modifier_snapfire_magma_burn_slow')
	    or bot:HasModifier('modifier_sand_king_epicenter_slow')
	    then
	        return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
	    end

		return BOT_ACTION_DESIRE_NONE
	end

	-- Book of Shadows
	X.ConsiderItemDesire["item_book_of_shadows"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local nCastRange = 700 + aetherRange
		local nInRangeAlly = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

		for _, allyHero in pairs(nInRangeAlly)
		do
			if J.IsValidHero(allyHero)
			and J.CanCastOnNonMagicImmune(allyHero)
			and allyHero:WasRecentlyDamagedByAnyHero(3)
			then
				local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, 1200, true, BOT_MODE_NONE)

				if nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1
				and J.IsRetreating(allyHero)
				and not J.IsRealInvisible(allyHero)
				and not J.IsDisabled(allyHero)
				and allyHero:DistanceFromFountain() > 1200
				then
					return BOT_ACTION_DESIRE_HIGH, allyHero, 'unit', nil
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_starforge"] = function( hItem )

		return X.ConsiderItemDesire["item_meteor_hammer"]( hItem )

	end

	-- 7.42: Greater Horn of Battle (Tormentor drop, usable from backpack, summons Mega Creep wave in every lane)
	X.ConsiderItemDesire["item_horn_of_battle_greater"] = function( hItem )
		local bot = state.bot

		if bot:IsAlive() then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', '召唤超级兵波次'
		end

		return BOT_ACTION_DESIRE_NONE

	end

	-- 7.42: Brick (Tier 2 neutral: destroys barriers and deals physical damage)
	X.ConsiderItemDesire["item_brick"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = 600 + aetherRange
		local nInRangeEnmyList = J.GetNearbyHeroes( bot, nCastRange, true, BOT_MODE_NONE )

		-- Prioritize enemy with active damage barriers
		for _, npcEnemy in pairs( nInRangeEnmyList )
		do
			if J.IsValidHero( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanBeAttacked( npcEnemy )
				and ( npcEnemy:HasModifier( 'modifier_abaddon_aphotic_shield' )
					or npcEnemy:HasModifier( 'modifier_item_pipe_barrier' )
					or npcEnemy:HasModifier( 'modifier_item_pavise_shield' )
					or npcEnemy:HasModifier( 'modifier_item_glimmer_cape_fade' )
					or npcEnemy:HasModifier( 'modifier_ember_spirit_flame_guard' )
					or npcEnemy:HasModifier( 'modifier_tinker_defense_matrix' )
					or npcEnemy:HasModifier( 'modifier_item_consecrated_wraps_auto_barrier' )
					or npcEnemy:HasModifier( 'modifier_item_ash_legion_shield' )
					or npcEnemy:HasModifier( 'modifier_frogmen_water_bubble' )
					or npcEnemy:HasModifier( 'modifier_obsidian_destroyer_equilibrium_barrier' )
					or npcEnemy:HasModifier( 'modifier_crystal_maiden_crystal_nova_barrier' ) )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'unit', 'Brick破盾:'..J.Chat.GetNormName( npcEnemy )
			end
		end

		if J.IsGoingOnSomeone( bot )
			and J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange )
			and J.CanBeAttacked( botTarget )
			and not J.IsSuspiciousIllusion( botTarget )
		then
			return BOT_ACTION_DESIRE_HIGH, botTarget, 'unit', 'Brick进攻:'..J.Chat.GetNormName( botTarget )
		end

		return BOT_ACTION_DESIRE_NONE

	end

	-- 7.42: Kobold Cup (Tier 1 neutral: +10% MS aura 1000u for 8s)
	X.ConsiderItemDesire["item_kobold_cup"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget

		if bot:GetMana() < hItem:GetManaCost() then return BOT_ACTION_DESIRE_NONE end

		if J.IsRetreating( bot ) and #hNearbyEnemyHeroList >= 1
		then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', 'KoboldCup撤退加速'
		end

		if J.IsGoingOnSomeone( bot )
			and J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, 1200 )
		then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', 'KoboldCup追击加速'
		end

		if J.GetMP( bot ) > 0.55
			and ( J.IsPushing( bot ) or J.IsDefending( bot ) or J.IsInTeamFight( bot, 1200 ) )
		then
			local nAllies = J.GetAlliesNearLoc( bot:GetLocation(), 950 )
			if #nAllies >= 2 then
				return BOT_ACTION_DESIRE_MODERATE, bot, 'none', 'KoboldCup团队加速'
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	-- 7.42: Red Ledger (Tier 1 neutral: refresh bounty hit list out of combat)
	X.ConsiderItemDesire["item_red_ledger"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		if DotaTime() > 90
			and #hNearbyEnemyHeroList == 0
			and not J.IsRetreating( bot )
			and not J.IsGoingOnSomeone( bot )
		then
			return BOT_ACTION_DESIRE_LOW, bot, 'none', 'RedLedger刷新悬赏名单'
		end

		return BOT_ACTION_DESIRE_NONE

	end
end

return M
