-- Consumable, ward, smoke, dust, lotus, and Roshan drop item handlers.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )

local M = {}

function M.Register( X, state )
	local function ConsiderHealingLotus(hItem, sLabel, nSelfHPRatio, nSelfMPRatio, nAllyHPRatio, nFountainDist, bCoresDrop, bEmergency, bPrioritizeCores)
		local bot = state.bot
		if bot:DistanceFromFountain() < nFountainDist then return BOT_ACTION_DESIRE_NONE end

		local sCastType = 'none'
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, 900, true, BOT_MODE_NONE)
		local botHP = J.GetHP(bot)
		local botMP = bot:GetMaxMana() > 0 and (bot:GetMana() / bot:GetMaxMana()) or 1

		-- Cores drop normal/great lotus after 30min (not worth the slot late game)
		if bCoresDrop and DotaTime() > 30 * 60 and J.IsCore(bot) then
			return BOT_ACTION_DESIRE_NONE
		end

		-- Emergency self-use in combat (greater lotus, or critical HP on any lotus)
		if bEmergency then
			if botHP < 0.35 or (botHP < 0.5 and botMP < 0.3) then
				if J.IsRetreating(bot) or J.IsGoingOnSomeone(bot) or #nInRangeEnmyList >= 1 then
					return BOT_ACTION_DESIRE_HIGH, bot, sCastType, 'Emergency self ('..sLabel..')'
				end
			end
		elseif botHP < 0.25 and (J.IsRetreating(bot) or #nInRangeEnmyList >= 1) then
			return BOT_ACTION_DESIRE_HIGH, bot, sCastType, 'Low-HP self ('..sLabel..')'
		end

		-- Use on self when safe and HP or mana is below threshold
		if (botHP < nSelfHPRatio or botMP < nSelfMPRatio)
			and #nInRangeEnmyList == 0
			and not bot:WasRecentlyDamagedByAnyHero(2.2)
			and not bot:HasModifier("modifier_flask_healing")
			and not bot:HasModifier("modifier_filler_heal")
		then
			return BOT_ACTION_DESIRE_HIGH, bot, sCastType, 'Self heal ('..sLabel..')'
		end

		return BOT_ACTION_DESIRE_NONE
	end

	--[[
	  Ally scoring uses (1 - HP%) + (1 - MP%) * 0.5 — a hero at 20% HP and 50% MP scores much higher than one at 80% HP and 10% MP, reflecting that HP is more critical than mana.
	  ┌────────────────────────┬───────┬─────────────┬───────────────────────────────┐
	  │                        │ Lotus │ Great Lotus │         Greater Lotus         │
	  ├────────────────────────┼───────┼─────────────┼───────────────────────────────┤
	  │ Self use when HP below │ 70%   │ 60%         │ 50%                           │
	  ├────────────────────────┼───────┼─────────────┼───────────────────────────────┤
	  │ Self use when MP below │ 50%   │ 40%         │ 30%                           │
	  ├────────────────────────┼───────┼─────────────┼───────────────────────────────┤
	  │ Ally use when HP below │ 60%   │ 50%         │ 50%                           │
	  ├────────────────────────┼───────┼─────────────┼───────────────────────────────┤
	  │ Emergency combat use   │ no    │ no          │ yes (HP<35% or HP<50%+MP<30%) │
	  ├────────────────────────┼───────┼─────────────┼───────────────────────────────┤
	  │ Prioritize cores       │ no    │ no          │ yes (1.5x score)              │
	  ├────────────────────────┼───────┼─────────────┼───────────────────────────────┤
	  │ Cores drop after 30min │ yes   │ yes         │ no                            │
	  └────────────────────────┴───────┴─────────────┴───────────────────────────────┘
	]]

	--魔瓶
	X.ConsiderItemDesire["item_bottle"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange

		if hItem:GetCurrentCharges() == 0
			or bot:HasModifier( "modifier_bottle_regeneration" )
		then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 400 + aetherRange
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nLostMana = bot:GetMaxMana() - bot:GetMana()
		local nLostHealth = bot:OriginalGetMaxHealth() - bot:OriginalGetHealth()


		--泉水喝
		if bot:HasModifier( "modifier_fountain_aura" )
		then
			hEffectTarget = bot
			sCastMotive = "在泉水里喝"
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		--自己喝
		if not bot:WasRecentlyDamagedByAnyHero( 3.0 )
		then
			if nLostHealth > 150 and nLostMana > 90
			then
				hEffectTarget = bot
				sCastMotive = "补血补篮"
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			if nLostHealth > 500 and J.GetHP( bot ) < 0.5
			then
				hEffectTarget = bot
				sCastMotive = "只补血"
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			if nLostMana > 280 and J.GetMP( bot ) < 0.4
			then
				hEffectTarget = bot
				sCastMotive = "只补篮"
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		return BOT_ACTION_DESIRE_NONE

	end

	--小净化
	X.ConsiderItemDesire["item_clarity"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange

		if bot:DistanceFromFountain() < 2000 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 800 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.GetMP( bot ) < 0.4
			and not bot:HasModifier( "modifier_clarity_potion" )
			and #nInRangeEnmyList == 0
			and not bot:WasRecentlyDamagedByAnyHero( 4.0 )
		then
			hEffectTarget = bot
			sCastMotive = '净化自己'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if #nInRangeEnmyList == 0 
		then
			local hAllyList = J.GetNearbyHeroes(bot, 600, false, BOT_MODE_NONE )
			local hNeedManaAlly = nil
			local nNeedManaAllyMana = 99999
			for _, npcAlly in pairs( hAllyList )
			do
				if J.IsValid( npcAlly )
					and npcAlly ~= bot
					and not npcAlly:IsIllusion()
					and not npcAlly:IsChanneling()
					and not npcAlly:HasModifier( "modifier_clarity_potion" )
					and not npcAlly:WasRecentlyDamagedByAnyHero( 4.0 )
					and npcAlly:GetMaxMana() - npcAlly:GetMana() > 350 
				then
					if( npcAlly:GetMana() < nNeedManaAllyMana )
					then
						hNeedManaAlly = npcAlly
						nNeedManaAllyMana = npcAlly:GetMana()
					end
				end
			end
			if( hNeedManaAlly ~= nil )
			then
				hEffectTarget = hNeedManaAlly
				sCastMotive = '净化队友:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--芒果
	X.ConsiderItemDesire["item_enchanted_mango"] = function( hItem )
		local bot = state.bot

		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil

		if bot:GetMana() < 150
		then
			hEffectTarget = bot
			sCastMotive = '自己吃'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--心火
	X.ConsiderItemDesire["item_faerie_fire"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nMode = state.nMode

		if bot:DistanceFromFountain() < 1800 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 300 + aetherRange
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if nMode == BOT_MODE_RETREAT
			 and bot:GetActiveModeDesire() >= BOT_MODE_DESIRE_HIGH
			 and bot:WasRecentlyDamagedByAnyHero( 3.0 )
			 and bot:OriginalGetHealth() < 90
		then
			hEffectTarget = bot
			sCastMotive = "撤退"
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		--攻击
		if J.IsGoingOnSomeone( bot )
			and J.GetHP( bot ) < 0.3
			and J.IsValidHero( botTarget )
			and bot:WasRecentlyDamagedByAnyHero( 3.0 )
		then
			hEffectTarget = bot
			sCastMotive = "进攻"
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		--自己吃
		if DotaTime() > 10 * 60
			and hItem:GetName() == "item_faerie_fire"
			and bot:GetItemInSlot( 6 ) ~= nil
			and bot:GetMaxHealth() - bot:OriginalGetHealth() > 200
		then
			hEffectTarget = bot
			sCastMotive = '自己吃'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--大药
	X.ConsiderItemDesire["item_flask"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		if bot:DistanceFromFountain() < 3000 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 900
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if bot:OriginalGetMaxHealth() - bot:OriginalGetHealth() > 500
			and #nInRangeEnmyList == 0
			and not bot:WasRecentlyDamagedByAnyHero( 2.2 )
			and not bot:HasModifier( "modifier_filler_heal" )
			and not bot:HasModifier( "modifier_elixer_healing" )
			and not bot:HasModifier( "modifier_flask_healing" )
			and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
		then
			hEffectTarget = bot
			sCastMotive = '自己吃'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		local hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 700 )
		local hNeedHealAlly = nil
		local nNeedHealAllyHealth = 99999
		for _, npcAlly in pairs( hAllyList )
		do
			if J.IsValid( npcAlly ) and npcAlly ~= bot
				and not npcAlly:HasModifier( "modifier_filler_heal" )
				and not npcAlly:HasModifier( "modifier_elixer_healing" )
				and not npcAlly:HasModifier( "modifier_flask_healing" )
				and not npcAlly:HasModifier( "modifier_juggernaut_healing_ward_heal" )
				and not npcAlly:WasRecentlyDamagedByAnyHero( 3.0 )
				and not npcAlly:IsIllusion()
				and not npcAlly:IsChanneling()
				and npcAlly:OriginalGetMaxHealth() - npcAlly:OriginalGetHealth() > 550 
			then
				if( npcAlly:OriginalGetHealth() < nNeedHealAllyHealth )
				then
					hNeedHealAlly = npcAlly
					nNeedHealAllyHealth = npcAlly:OriginalGetHealth()
				end
			end
		end
		if hNeedHealAlly ~= nil and #hNearbyEnemyHeroList == 0
		then
			hEffectTarget = hNeedHealAlly
			sCastMotive = '给队友贴:'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_famango"]         = function(h) return ConsiderHealingLotus(h, "lotus",         0.7, 0.5, 0.6, 3000, true,  false, false) end

	X.ConsiderItemDesire["item_great_famango"]   = function(h) return ConsiderHealingLotus(h, "great lotus",   0.6, 0.4, 0.5, 3000, true,  false, false) end

	X.ConsiderItemDesire["item_greater_famango"] = function(h) return ConsiderHealingLotus(h, "greater lotus", 0.5, 0.3, 0.5, 1200, false, true,  true)  end

	--吃树
	X.ConsiderItemDesire["item_tango"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local nMode = state.nMode

		local nCastRange = 300 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil


		--share tango
		local tCharge = hItem:GetCurrentCharges()
		if	bot:GetLevel() <= 12
				and ( #hNearbyEnemyHeroList == 0 or nMode == BOT_MODE_LANING )
				and tCharge >= 1
				and DotaTime() > 10
				and DotaTime() > J.Role['fLastGiveTangoTime'] + 40.0
			then
				local hAllyList = J.GetNearbyHeroes(bot, 800, false, BOT_MODE_NONE )
				for _, npcAlly in pairs( hAllyList )
				do
					if npcAlly ~= bot
					then
						local tangoSlot = npcAlly:FindItemSlot( 'item_tango' )
						if tangoSlot == -1
							and not npcAlly:IsIllusion()
							and npcAlly:OriginalGetMaxHealth() - npcAlly:OriginalGetHealth() > 200
							and not npcAlly:HasModifier( "modifier_tango_heal" )
							and not npcAlly:HasModifier( "modifier_arc_warden_tempest_double" )
							and not J.IsMeepoClone(bot)
							and not J.IsMeepoClone(npcAlly)
							and J.Item.GetItemCount( npcAlly, "item_tango_single" ) == 0
							and J.Item.GetEmptyInventoryAmount( npcAlly ) >= 4
						then
							J.Role['fLastGiveTangoTime'] = DotaTime()
							hEffectTarget = npcAlly
							sCastMotive = '分享队友吃树'
							return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
						end
					end
				end
		end

		local hTangoSingle = J.IsItemAvailable( 'item_tango_single' )
		if hTangoSingle ~= nil and hTangoSingle:IsFullyCastable() then return 0 end

		return X.ConsiderItemDesire["item_tango_single"]( hItem )

	end

	X.ConsiderItemDesire["item_tango_single"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget
		local nMode = state.nMode

		if bot:DistanceFromFountain() < 3300 or bot:HasModifier( "modifier_tango_heal" ) then return 0 end

		local nCastRange = 300 + aetherRange
		local sCastType = 'tree'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nUseTangoLostHealth = ( hItem:GetName() == 'item_tango' ) and 200 or 160
		local nLostHealth = bot:OriginalGetMaxHealth() - bot:OriginalGetHealth()

		-- 解开先知的树框。bug: 因为先知的树不是正常的树。GetNearbyTrees 不会返回先知的树，此方式行不通
		if bot:HasModifier('modifier_furion_sprout_damage') then
			local nearbyTrees = bot:GetNearbyTrees( 280 )
			if nearbyTrees ~= nil and #nearbyTrees >= 8
				and IsLocationVisible( GetTreeLocation( nearbyTrees[1] ) )
				and IsLocationPassable( GetTreeLocation( nearbyTrees[1] ) )
			then
				hEffectTarget = nearbyTrees[1]
				sCastMotive = '吃先知的树'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end
		
		if J.IsWithoutTarget( bot )
			and not bot:HasModifier( "modifier_flask_healing" )
			and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
		then
			local trees = bot:GetNearbyTrees( 800 )
			local targetTree = trees[1]
			local nearEnemyList = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
			local nearestEnemy = nearEnemyList[1]
			local nearTowerList = bot:GetNearbyTowers( 1400, true )
			local nearestTower = nearTowerList[1]


			--常规吃树
			if targetTree ~= nil
			then
				local targetTreeLoc = GetTreeLocation( targetTree )
				if nLostHealth > nUseTangoLostHealth
					and IsLocationVisible( targetTreeLoc )
					and IsLocationPassable( targetTreeLoc )
					and ( #nearEnemyList == 0 or not J.IsInRange( bot, nearestEnemy, 800 ) )
					and ( #nearEnemyList == 0 or GetUnitToLocationDistance( bot, targetTreeLoc ) * 1.6 < GetUnitToUnitDistance( bot, nearestEnemy ) )
					and ( #nearTowerList == 0 or GetUnitToLocationDistance( nearestTower, targetTreeLoc ) > 920 )
				then
					hEffectTarget = targetTree
					sCastMotive = '800码内的树'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end


			--塔下吃树
			local nAllyTowerList = bot:GetNearbyTowers( 1100, false )
			if #nAllyTowerList >= 1
				and nLostHealth > nUseTangoLostHealth + 20
			then
				local nAllyTower = nAllyTowerList[1]
				if nAllyTower ~= nil
				then
					local nFindTreeDistance = 1100 - GetUnitToUnitDistance( bot, nAllyTower )
					local nearTowerTrees = bot:GetNearbyTrees( nFindTreeDistance )
					local targetTree = nearTowerTrees[1]

					if targetTree ~= nil
					then
						local targetTreeLoc = GetTreeLocation( targetTree )
						if IsLocationVisible( targetTreeLoc )
							and IsLocationPassable( targetTreeLoc )
						then
							hEffectTarget = targetTree
							sCastMotive = '吃塔下的树'
							return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
						end
					end
				end
			end


			--吃近处的树
			local nearbyTrees = bot:GetNearbyTrees( 280 )
			if nearbyTrees[1] ~= nil
				and IsLocationVisible( GetTreeLocation( nearbyTrees[1] ) )
				and IsLocationPassable( GetTreeLocation( nearbyTrees[1] ) )
			then
				if nLostHealth > nUseTangoLostHealth
				then
					hEffectTarget = nearbyTrees[1]
					sCastMotive = '近处的树'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if nLostHealth > nUseTangoLostHealth * 0.38
					and bot:WasRecentlyDamagedByAnyHero( 2.0 )
					and ( bot:GetActiveMode() == BOT_MODE_ATTACK
						 or ( bot:GetActiveMode() == BOT_MODE_RETREAT
							 and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_HIGH ) )
				then
					hEffectTarget = nearbyTrees[1]
					sCastMotive = '提前吃树'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		if DotaTime() > 4 * 60 + 30 and botTarget == nil
			and hItem:GetName() == 'item_tango_single'
			and bot:DistanceFromFountain() > 3000
			and nMode ~= BOT_MODE_RUNE
		then
			local tCount = J.Item.GetItemCount( bot, "item_tango_single" )
			local hNearbyEnemyHeroList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
			if tCount >= 2
			then
				local trees = bot:GetNearbyTrees( 1200 )
				if trees[1] ~= nil
					and IsLocationVisible( GetTreeLocation( trees[1] ) )
					and IsLocationPassable( GetTreeLocation( trees[1] ) )
					and #hNearbyEnemyHeroList == 0
				then
					hEffectTarget = trees[1]
					sCastMotive = '消耗共享吃树'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

			if DotaTime() > 7 * 60 + 30
			then
				local trees = bot:GetNearbyTrees( 1200 )
				if trees[1] ~= nil
					and IsLocationVisible( GetTreeLocation( trees[1] ) )
					and IsLocationPassable( GetTreeLocation( trees[1] ) )
					and nLostHealth > 60
					and #hNearbyEnemyHeroList == 0
				then
					hEffectTarget = trees[1]
					sCastMotive = '用掉共享吃树'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

		end

		return BOT_ACTION_DESIRE_NONE

	end

	--经验书 (removed)
	X.ConsiderItemDesire["item_tome_of_knowledge"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	--奶酪
	X.ConsiderItemDesire["item_cheese"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		if bot:DistanceFromFountain() < 1200 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		local nLostHealth = bot:GetMaxHealth() - bot:GetHealth()
		local botHP = bot:GetHealth() / bot:GetMaxHealth()
		local nLostMana = bot:GetMaxMana() - bot:GetMana()
		local botMP = bot:GetMana() / bot:GetMaxMana()


		if ( nLostHealth > 2500 and nLostMana > 1500 )
			or ( nLostHealth > 2000 and nLostHealth + nLostMana > 3000 )
			or ( botHP < 0.4 and botMP < 0.4 )
			or ( botHP < 0.2 )
			or ( botMP < 0.06 )
		then
			if J.IsGoingOnSomeone( bot )
			then
				if J.IsValidHero( botTarget )
					and J.IsInRange( bot, botTarget, 2000 )
					and J.CanCastOnMagicImmune( botTarget )
				then
					hEffectTarget = bot
					sCastMotive = "进攻"
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

			if J.IsRetreating( bot )
				and bot:WasRecentlyDamagedByAnyHero( 4.0 )
			then
				hEffectTarget = bot
				sCastMotive = "撤退"
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_blood_grenade"] = function(item)
		local bot = state.bot
		local nCastRange = 900
		local nRadius = 300
		local nHealth = bot:GetHealth()
		local nHealthCost = 75
		local nImpactDamage = 50
		local nDPS = 15
		local nDuration = 5
		local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange, true, BOT_MODE_NONE)
		local totalDmg = nImpactDamage + (nDPS * nDuration)

		for _, enemyHero in pairs(nEnemyHeroes)
		do
			local canKillTarget = J.CanKillTarget(enemyHero, totalDmg, DAMAGE_TYPE_MAGICAL)
			if J.IsInRange(bot, enemyHero, bot:GetAttackRange()) and bot:IsFacingLocation(enemyHero:GetLocation(), 15) then
				canKillTarget = canKillTarget or J.CanKillTarget(enemyHero, totalDmg + 150, DAMAGE_TYPE_MAGICAL)
			end

			if J.IsValidHero(enemyHero)
			and J.CanCastOnNonMagicImmune(enemyHero)
			and canKillTarget
			and not J.IsSuspiciousIllusion(enemyHero)
			and nHealth > nHealthCost * 2
			then
				local nInRangeEnemy = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)

	            if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
	            then
	                return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nInRangeEnemy), 'ground', 'Blood Grenade'
	            end

	            return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'ground', 'Blood Grenade'
			end
		end

		if J.IsGoingOnSomeone(bot)
		then
			for _, enemyHero in pairs(nEnemyHeroes)
			do
				if J.IsValidHero(enemyHero)
				and J.CanCastOnNonMagicImmune(enemyHero)
				and J.IsChasingTarget(bot, enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				and nHealth > nHealthCost * 2
				then
					local nInRangeAlly = J.GetNearbyHeroes(enemyHero, 1200, true, BOT_MODE_NONE)
					local nInRangeEnemy = J.GetNearbyHeroes(enemyHero, 1200, false, BOT_MODE_NONE)
					
					if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
					and #nInRangeAlly >= #nInRangeEnemy
					and #nInRangeAlly >= 1
						and J.IsGoingOnSomeone(nInRangeAlly[1])
						and nInRangeAlly[1]:GetAttackTarget() == enemyHero
						and J.IsChasingTarget(nInRangeAlly[1], enemyHero)
						and not nInRangeAlly[1]:IsIllusion()
					and J.GetTotalEstimatedDamageToTarget(nInRangeAlly, enemyHero) >= enemyHero:GetHealth()
					then
						local nTargetInRangeAlly = J.GetEnemiesNearLoc(enemyHero:GetLocation(), nRadius)

						if nTargetInRangeAlly ~= nil and #nTargetInRangeAlly >= 1
						then
							return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits(nTargetInRangeAlly), 'ground', 'Blood Grenade'
						end
			
						return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'ground', 'Blood Grenade'
					end
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE, 0
	end

	X.ConsiderItemDesire["item_smoke_of_deceit"] = function(item)
		local bot = state.bot
		local nMode = state.nMode
		local nRadius = 1200
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = 'Smoke Of Deceit'

		local isThereEnemyNearby = false
		local nInRangeAlly = J.GetAllyList(bot, nRadius)
		local nInRangeEnemy = J.GetNearbyHeroes(bot,nRadius, true, BOT_MODE_NONE)
		local nInRangeTower = bot:GetNearbyTowers(nRadius, true)

		if DotaTime() < 0 and DotaTime() > -60
		then
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if (nInRangeEnemy ~= nil and #nInRangeEnemy >= 1)
		or (nInRangeTower ~= nil and #nInRangeTower >= 1)
		then
			isThereEnemyNearby = true
		else
			for _, allyHero in pairs(nInRangeAlly)
			do
				if J.IsValidHero(allyHero)
				then
					local nAllyInRangeEnemy = J.GetNearbyHeroes(allyHero, nRadius, true, BOT_MODE_NONE)
					local nAllyInRangeTower = allyHero:GetNearbyTowers(nRadius, true)

					if (nAllyInRangeEnemy ~= nil and #nAllyInRangeEnemy >= 1)
					or (nAllyInRangeTower ~= nil and #nAllyInRangeTower >= 1)
					then
						isThereEnemyNearby = true
						break
					end
				end
			end
		end

		if not isThereEnemyNearby
		then
			local nMode = bot:GetActiveMode()
			local timeOfDay = J.CheckTimeOfDay()
			hEffectTarget = bot

			local gankOrder = Strategy.GetBotGankOrder(bot)
			if gankOrder ~= nil and gankOrder.active and gankOrder.wantSmoke then
				local needed = math.min(gankOrder.squadCount or 2, 3)
				if (gankOrder.squadNearCarrier or 0) >= needed then
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
				return BOT_ACTION_DESIRE_NONE
			end

			if #nInRangeAlly >= 2
			and (nMode == BOT_MODE_ROAM
				or nMode == BOT_MODE_GANK)
			then
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
			
			if (timeOfDay == 'day' and GetUnitToLocationDistance(bot, J.Utils.RadiantRoshanLoc) < 600)
			or (timeOfDay == 'night' and GetUnitToLocationDistance(bot, J.Utils.DireRoshanLoc) < 600)
			then
				if GetRoshanKillTime() > state.roshDeathTime
				then
					state.roshDeathTime = GetRoshanKillTime()
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

			if nMode == BOT_MODE_ROSHAN
			and nInRangeAlly ~= nil and #nInRangeAlly >= 2
			then
				if timeOfDay == 'day'
				and GetUnitToLocationDistance(bot, J.Utils.RadiantRoshanLoc) > 3000
				then
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if timeOfDay == 'night'
				and GetUnitToLocationDistance(bot, J.Utils.DireRoshanLoc) > 3000
				then
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end
		
		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_dust"] = function(item)
		local bot = state.bot
		local team = state.team
		local RadiantFountain = state.RadiantFountain
		local DireFountain = state.DireFountain
		local nRadius = 1050

		if state.EnemyPIDs == nil then state.EnemyPIDs = GetTeamPlayers(GetOpposingTeam()) end

		local trees = bot:GetNearbyTrees(500)
		if #trees < 5 then
			for _, id in pairs(state.EnemyPIDs)
			do
				local info = GetHeroLastSeenInfo(id)

				if IsHeroAlive(id)
				and info ~= nil
				then
					local dInfo = info[1]

					if dInfo ~= nil
					and dInfo.time_since_seen > 0.2
					and dInfo.time_since_seen < 0.5
					and GetUnitToLocationDistance(bot, dInfo.location) < nRadius - 450
					and J.IsClosestToDustLocation(bot, dInfo.location)
					then
						local loc = J.GetXUnitsTowardsLocation2(dInfo.location, DireFountain, 200)
						if team == TEAM_DIRE
						then
							loc = J.GetXUnitsTowardsLocation2(dInfo.location, RadiantFountain, 200)
						end

						if IsLocationVisible(loc)
						and IsLocationPassable(loc)
						then
							return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
						end
					end
				end
			end
		end

		if bot:HasModifier('modifier_sandking_sand_storm_slow')
		or bot:HasModifier('modifier_sandking_sand_storm_slow_aura_thinker')
		then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
		end

		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius)
		if nInRangeEnemy ~= nil and #nInRangeEnemy == 0
		then
			if bot:HasModifier('modifier_item_radiance_debuff')
			then
				return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
			end

			for _, id in pairs(state.EnemyPIDs)
			do
				if IsHeroAlive(id)
				and bot:WasRecentlyDamagedByPlayer(id, 0.5)
				then
					local info = GetHeroLastSeenInfo(id)

					if info ~= nil
					then
						local dInfo = info[1]
						if dInfo ~= nil
						and GetUnitToLocationDistance(bot, dInfo.location) < nRadius
						then
							return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
						end
					end
				end
			end
		else
			for _, enemyHero in pairs(nInRangeEnemy)
			do
				if J.IsValidTarget(enemyHero)
				and J.IsUnitWillGoInvisible(enemyHero)
				and J.IsClosestToDustLocation(bot, enemyHero:GetLocation())
				and not J.HasInvisCounterBuff(enemyHero)
				and not J.IsSuspiciousIllusion(enemyHero)
				then
					local nEnemyTowers = enemyHero:GetNearbyTowers(700, true)
					if nEnemyTowers == nil or #nEnemyTowers == 0
					then
						return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
					end
				end	
			end	
		end

		return BOT_ACTION_DESIRE_NONE
	end

	X.ConsiderItemDesire["item_ward_sentry"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange

		local nCastRange = 500 + aetherRange
		local sCastType = 'ground'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
		local nAllyTowerList = bot:GetNearbyTowers( 1200, false )


		--进攻时对拥有隐身能力的敌人使用
		if J.IsGoingOnSomeone( bot )
			and #nInRangeEnmyList >= 1
		then
			local targetHero = nil
			for _, npcEnemy in pairs( nInRangeEnmyList )
			do
				if J.IsValidHero( npcEnemy )
					and J.IsInRange( bot, npcEnemy, 900 )
					and J.CanCastOnMagicImmune( npcEnemy )
					and J.HasInvisibilityOrItem( npcEnemy )
					and not npcEnemy:HasModifier( "modifier_slardar_amplify_damage" )
					and not npcEnemy:HasModifier( "modifier_item_dustofappearance" )
					and not J.Site.IsLocationHaveTrueSight( npcEnemy:GetLocation() )
				then
					hEffectTarget = J.GetUnitTowardDistanceLocation( bot, npcEnemy, nCastRange )
					sCastMotive = '插真眼针对:'..J.Chat.GetNormName( npcEnemy )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

		end


		return BOT_ACTION_DESIRE_NONE

	end

	--刷新碎片
	X.ConsiderItemDesire["item_refresher_shard"] = function( hItem )

		return X.ConsiderItemDesire["item_refresher"]( hItem )

	end

	--肉山A杖
	X.ConsiderItemDesire["item_ultimate_scepter_roshan"] = function( hItem )
		local bot = state.bot

		local nCastRange = 300
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		if hItem:IsFullyCastable()
		then
			hEffectTarget = bot
			sCastMotive = '吃A杖'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--肉山魔晶
	X.ConsiderItemDesire["item_aghanims_shard_roshan"] = function( hItem )
		local bot = state.bot

		local nCastRange = 300
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		if hItem:IsFullyCastable()
		then
			hEffectTarget = bot
			sCastMotive = '吃魔晶'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end
end

return M
