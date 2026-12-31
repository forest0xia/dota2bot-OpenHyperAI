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

		if bot:DistanceFromFountain() < 1800 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 850 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		local mpThresh = (DotaTime() > 12 * 60) and 0.55 or 0.42

		if J.GetMP( bot ) < mpThresh
			and not bot:HasModifier( "modifier_clarity_potion" )
			and #nInRangeEnmyList == 0
			and not bot:WasRecentlyDamagedByAnyHero( 3.5 )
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
					and not npcAlly:WasRecentlyDamagedByAnyHero( 3.0 )
					and npcAlly:GetMaxMana() - npcAlly:GetMana() > 220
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

		if bot:DistanceFromFountain() < 2200 then return BOT_ACTION_DESIRE_NONE end

		-- Healing Salve breaks on ANY hero damage (ranged nukes easily reach 950-1150u even under tower aura!):
		-- Require >=1100u clearance when any visible enemy can poke/nuke from range (or Lv4+), else 950u/1120u.
		local hasTowerAura = bot:HasModifier( "modifier_tower_aura_bonus" )
		local nScanRadius = 1150
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nNearCandidates = J.GetNearbyHeroes(bot, nScanRadius, true, BOT_MODE_NONE )
		local nInRangeEnmyList = {}
		for _, e in pairs( nNearCandidates ) do
			if J.IsValidHero( e ) and not J.IsSuspiciousIllusion( e ) then
				local eDist = GetUnitToUnitDistance( bot, e )
				local eRange = (e.GetAttackRange and e:GetAttackRange()) or 150
				local eLv = (e.GetLevel and e:GetLevel()) or 1
				local reqSafe = (eRange >= 380 or eLv >= 4) and (hasTowerAura and 1080 or 1150) or (hasTowerAura and 900 or 1020)
				if eDist <= reqSafe then
					nInRangeEnmyList[#nInRangeEnmyList + 1] = e
				end
			end
		end
		local maxHp = math.max( 1, bot:OriginalGetMaxHealth() )
		local curHp = bot:OriginalGetHealth()
		local missingHp = maxHp - curHp

		if missingHp >= math.min( 420, maxHp * 0.45 )
			and ( curHp / maxHp ) <= 0.55
			and #nInRangeEnmyList == 0
			and not bot:WasRecentlyDamagedByAnyHero( 3.0 )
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

		if bot:DistanceFromFountain() < 1800 or bot:HasModifier( "modifier_tango_heal" ) then return 0 end

		local nCastRange = 300 + aetherRange
		local sCastType = 'tree'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nUseTangoLostHealth = ( DotaTime() > 12 * 60 ) and 75 or ( ( hItem:GetName() == 'item_tango' ) and 175 or 130 )
		local nLostHealth = bot:OriginalGetMaxHealth() - bot:OriginalGetHealth()

		-- Pick first visible tree (NOTE: trees are impassable obstacles in Dota 7.42 navmesh,
		-- so NEVER call IsLocationPassable on GetTreeLocation — it returns false for standing trees!)
		local function PickVisibleTree(trees, filterFn)
			if trees == nil then return nil end
			local limit = math.min(#trees, 6)
			for i = 1, limit do
				local tr = trees[i]
				if tr ~= nil then
					local loc = GetTreeLocation(tr)
					if loc ~= nil and IsLocationVisible(loc) and (filterFn == nil or filterFn(loc)) then
						return tr
					end
				end
			end
			return nil
		end

		-- 解开先知的树框
		if bot:HasModifier('modifier_furion_sprout_damage') then
			local nearbyTrees = bot:GetNearbyTrees( 280 )
			if nearbyTrees ~= nil and #nearbyTrees >= 8 then
				local tr = PickVisibleTree(nearbyTrees)
				if tr ~= nil then
					return BOT_ACTION_DESIRE_HIGH, tr, sCastType, '吃先知的树'
				end
			end
		end
		
		if J.IsWithoutTarget( bot )
			and not bot:HasModifier( "modifier_flask_healing" )
			and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
		then
			local trees = bot:GetNearbyTrees( 800 )
			local nearEnemyList = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
			local nearestEnemy = nearEnemyList[1]
			local nearTowerList = bot:GetNearbyTowers( 1400, true )
			local nearestTower = nearTowerList[1]

			--常规吃树 (allow safe nearby tree during laning even with enemy hero within 800u!)
			if nLostHealth > nUseTangoLostHealth and trees ~= nil and #trees > 0 then
				local targetTree = PickVisibleTree(trees, function(loc)
					local distToTree = GetUnitToLocationDistance( bot, loc )
					local safeFromEnemy = ( #nearEnemyList == 0 )
						or ( not J.IsInRange( bot, nearestEnemy, 650 ) and distToTree * 1.4 < GetUnitToUnitDistance( bot, nearestEnemy ) )
						or ( distToTree <= 450 and GetUnitToLocationDistance( nearestEnemy, loc ) > 480 )
					return safeFromEnemy and ( #nearTowerList == 0 or GetUnitToLocationDistance( nearestTower, loc ) > 850 )
				end)
				if targetTree ~= nil then
					return BOT_ACTION_DESIRE_HIGH, targetTree, sCastType, '800码内的树'
				end
			end

			--塔下吃树
			local nAllyTowerList = bot:GetNearbyTowers( 1100, false )
			if #nAllyTowerList >= 1 and nLostHealth > nUseTangoLostHealth + 20 then
				local nAllyTower = nAllyTowerList[1]
				if nAllyTower ~= nil then
					local nFindTreeDistance = math.max(250, 1100 - GetUnitToUnitDistance( bot, nAllyTower ))
					local targetTree = PickVisibleTree(bot:GetNearbyTrees( nFindTreeDistance ))
					if targetTree ~= nil then
						return BOT_ACTION_DESIRE_HIGH, targetTree, sCastType, '吃塔下的树'
					end
				end
			end

			--吃近处的树
			local nearTree = PickVisibleTree(bot:GetNearbyTrees( 300 ))
			if nearTree ~= nil then
				if nLostHealth > nUseTangoLostHealth then
					return BOT_ACTION_DESIRE_HIGH, nearTree, sCastType, '近处的树'
				end
				if nLostHealth > nUseTangoLostHealth * 0.38
					and bot:WasRecentlyDamagedByAnyHero( 2.0 )
					and ( bot:GetActiveMode() == BOT_MODE_ATTACK
						 or ( bot:GetActiveMode() == BOT_MODE_RETREAT
							 and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_HIGH ) )
				then
					return BOT_ACTION_DESIRE_HIGH, nearTree, sCastType, '提前吃树'
				end
			end
		end

		-- Mid/late game leftover tango consumption: eat nearby tree out of combat (past 18m eat even at full HP to clear slot!)
		if DotaTime() > 12 * 60 and hItem:GetName() == 'item_tango'
			and bot:DistanceFromFountain() > 1800
			and ( nLostHealth >= 25 or DotaTime() > 18 * 60 )
			and nMode ~= BOT_MODE_RUNE
			and not bot:HasModifier( "modifier_flask_healing" )
		then
			local hNearbyEnemy1000 = J.GetNearbyHeroes( bot, 1000, true, BOT_MODE_NONE )
			if #hNearbyEnemy1000 == 0 then
				local tr = PickVisibleTree(bot:GetNearbyTrees( 1000 ))
				if tr ~= nil then
					return BOT_ACTION_DESIRE_HIGH, tr, sCastType, '消耗剩余吃树'
				end
			end
		end

		if DotaTime() > 4 * 60 + 30 and botTarget == nil
			and hItem:GetName() == 'item_tango_single'
			and bot:DistanceFromFountain() > 2400
			and nMode ~= BOT_MODE_RUNE
		then
			local tCount = J.Item.GetItemCount( bot, "item_tango_single" )
			local hNearbyEnemyHeroList = J.GetNearbyHeroes(bot, 1400, true, BOT_MODE_NONE )
			if #hNearbyEnemyHeroList == 0 and (tCount >= 2 or (DotaTime() > 7 * 60 + 30 and nLostHealth > 60)) then
				local tr = PickVisibleTree(bot:GetNearbyTrees( 1200 ))
				if tr ~= nil then
					return BOT_ACTION_DESIRE_HIGH, tr, sCastType, '消耗共享吃树'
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
			local minSmokeTime = J.IsModeTurbo() and (8 * 60) or (14 * 60)
			if gankOrder ~= nil and gankOrder.active and gankOrder.wantSmoke then
				if DotaTime() >= minSmokeTime and not J.IsInLaningPhase() then
					local needed = math.max(3, math.min(gankOrder.squadCount or 3, 3))
					if (gankOrder.squadNearCarrier or 0) >= needed then
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
				return BOT_ACTION_DESIRE_NONE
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
			and DotaTime() >= minSmokeTime
			and nInRangeAlly ~= nil and #nInRangeAlly >= 3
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
		local nRadius = 1050

		if state.EnemyPIDs == nil then state.EnemyPIDs = GetTeamPlayers(GetOpposingTeam()) end

		if bot:HasModifier('modifier_sandking_sand_storm_slow')
		or bot:HasModifier('modifier_sandking_sand_storm_slow_aura_thinker')
		then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
		end

		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), nRadius) or {}
		local visSet = {}
		for _, enemyHero in pairs(nInRangeEnemy) do
			if J.IsValidHero(enemyHero) and not J.IsSuspiciousIllusion(enemyHero) then
				local epid = enemyHero:GetPlayerID()
				if epid ~= nil then visSet[epid] = true end
			end
		end

		-- 1. Teamfight-safe invisible-enemy detection (NO `#trees < 5` or `#nInRangeEnemy == 0` blinders!):
		--    (a) Alive non-visible enemy just vanished in our vision (Glimmer Cape / Shadow Blade / invis spell!)
		--    (b) Alive non-visible enemy is actively damaging us (e.g. Glimmered Witch Doctor Death Ward!)
		for _, id in pairs(state.EnemyPIDs) do
			if IsHeroAlive(id) and not visSet[id] then
				local info = GetHeroLastSeenInfo(id)
				local dInfo = info and info[1] or nil
				if dInfo ~= nil and dInfo.location ~= nil then
					local dLast = GetUnitToLocationDistance(bot, dInfo.location)
					if dLast <= nRadius - 40 then
						local vanishedInSight = (dInfo.time_since_seen >= 0.1 and dInfo.time_since_seen <= 4.0)
							and IsLocationVisible(dInfo.location)
						local hiddenAttacker = bot:WasRecentlyDamagedByPlayer(id, 1.5) and dInfo.time_since_seen <= 12.0
						if vanishedInSight or hiddenAttacker then
							return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
						end
					end
				end
			end
		end

		-- 2. Radiance burn with no visible enemies nearby
		if #nInRangeEnemy == 0 and bot:HasModifier('modifier_item_radiance_debuff') then
			return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
		end

		-- 3. Visible enemy fading into invisibility (Glimmer Cape / Shadow Blade / Wind Walk / Sand Storm)
		--    OR channeling an ultimate while holding Glimmer Cape / Shadow Amulet!
		for _, enemyHero in pairs(nInRangeEnemy) do
			if J.IsValidTarget(enemyHero)
			and not J.HasInvisCounterBuff(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero) then
				local willInvis = J.IsUnitWillGoInvisible(enemyHero)
					or enemyHero:IsInvisible()
					or (enemyHero:IsChanneling() and (J.HasItem(enemyHero, 'item_glimmer_cape') or J.HasItem(enemyHero, 'item_shadow_amulet')))
				if willInvis and not J.Site.IsLocationHaveTrueSight(enemyHero:GetLocation()) then
					return BOT_ACTION_DESIRE_HIGH, bot, 'none', nil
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

	--肉山战旗 (一次性反塔防道具: 推塔时插在塔下覆盖推进兵线，迫使敌方塔防白打战旗；绝不将其视为高价值死保对象)
	X.ConsiderItemDesire["item_roshans_banner"] = function( hItem )
		local bot = state.bot
		if not hItem:IsFullyCastable() or J.IsRetreating( bot ) or J.GetHP( bot ) < 0.38 then
			return BOT_ACTION_DESIRE_NONE
		end

		local nEnemyTowers = bot:GetNearbyTowers( 1100, true ) or {}
		local nEnemyRax = bot:GetNearbyBarracks( 1100, true ) or {}
		local targetBldg = nil
		for _, tw in ipairs( nEnemyTowers ) do
			if J.IsValidBuilding( tw )
			and not tw:HasModifier( 'modifier_backdoor_protection_active' )
			and not tw:HasModifier( 'modifier_backdoor_protection' )
			and not tw:HasModifier( 'modifier_fountain_glyph' )
			and not tw:HasModifier( 'modifier_invulnerable' ) then
				targetBldg = tw
				break
			end
		end
		if targetBldg == nil then
			for _, rax in ipairs( nEnemyRax ) do
				if J.IsValidBuilding( rax )
				and not rax:HasModifier( 'modifier_backdoor_protection_active' )
				and not rax:HasModifier( 'modifier_backdoor_protection' )
				and not rax:HasModifier( 'modifier_fountain_glyph' )
				and not rax:HasModifier( 'modifier_invulnerable' ) then
					targetBldg = rax
					break
				end
			end
		end
		if targetBldg == nil then
			return BOT_ACTION_DESIRE_NONE
		end

		local nAllies = J.GetNearbyHeroes( bot, 1400, false, BOT_MODE_NONE ) or {}
		local nEnemies = J.GetNearbyHeroes( bot, 1400, true, BOT_MODE_NONE ) or {}
		if #nEnemies > math.max( 1, #nAllies ) then
			return BOT_ACTION_DESIRE_NONE
		end
		if not J.IsPushing( bot ) and #nAllies < 2 then
			return BOT_ACTION_DESIRE_NONE
		end

		-- Require an active pushing wave (>=3 allied lane creeps near target tower/barracks)
		local bLoc = targetBldg:GetLocation()
		local sumX, sumY, creepCnt = 0, 0, 0
		for _, c in pairs( bot:GetNearbyLaneCreeps( 1200, false ) or {} ) do
			if J.IsValid( c ) and GetUnitToLocationDistance( c, bLoc ) <= 850 then
				local cLoc = c:GetLocation()
				sumX = sumX + cLoc.x
				sumY = sumY + cLoc.y
				creepCnt = creepCnt + 1
			end
		end
		if creepCnt < 3 then
			return BOT_ACTION_DESIRE_NONE
		end

		-- Plant right under the tower covering our pushing creeps (slightly toward tower, clamped to cast range)
		local waveCenter = Vector( sumX / creepCnt, sumY / creepCnt, bLoc.z )
		local desiredLoc = J.VectorTowards( waveCenter, bLoc, 120 )
		if J.GetDistance( desiredLoc, bLoc ) > 620 then
			desiredLoc = J.VectorTowards( bLoc, waveCenter, 580 )
		end
		local nCastRange = hItem:GetCastRange() or 500
		if nCastRange <= 100 then nCastRange = 500 end
		local botLoc = bot:GetLocation()
		local plantLoc = (J.GetDistance( botLoc, desiredLoc ) <= nCastRange)
			and desiredLoc
			or J.VectorTowards( botLoc, desiredLoc, nCastRange - 25 )
		if plantLoc ~= nil and IsLocationPassable( plantLoc ) then
			return BOT_ACTION_DESIRE_HIGH, plantLoc, 'ground', '推塔插战旗反塔防'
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
