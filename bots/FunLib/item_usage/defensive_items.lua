-- Defensive and sustain item handlers.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )

local M = {}

function M.Register( X, state )
	X.ConsiderItemDesire["item_armlet"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		if state.bDeafaultItemHero then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 1000
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		local bActive = hItem:GetToggleState()

		if ( J.IsValid( botTarget ) or J.IsValidBuilding( botTarget ) )
			and not botTarget:IsAttackImmune()
			and not botTarget:IsInvulnerable()
			and ( not botTarget:IsBuilding() or not J.IsKeyWordUnit( "OutpostName", botTarget ) )
			and not J.HasForbiddenModifier( botTarget )
			and J.IsInRange( bot, botTarget, bot:GetAttackRange() + 180 )
			and not bot:IsDisarmed()
		then
			state.nLastActiveArmletTime = DotaTime()
			if not bActive
			then
				hEffectTarget = botTarget
				sCastMotive = '激活臂章攻击'..( hEffectTarget:IsHero() and J.Chat.GetNormName( hEffectTarget ) or "非英雄" )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		if bot:OriginalGetHealth() <= 600
			and ( bot:WasRecentlyDamagedByAnyHero( 2.0 ) or J.IsAttackProjectileIncoming( bot, 1600 ) )
		then
			state.nLastActiveArmletTime = DotaTime()
			if not bActive
			then
				hEffectTarget = bot
				sCastMotive = '激活临时血量'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		if bActive
			and DotaTime() > state.nLastActiveArmletTime + 0.9
			and ( #nInRangeEnmyList == 0 or bot:OriginalGetHealth() > 990 )
		then
			hEffectTarget = bot
			sCastMotive = '关闭臂章'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType --, '关闭臂章'
		end

		return BOT_ACTION_DESIRE_NONE

	end

	-- 7.42: Sabatons of Mordiggian (Phase Boots + Armlet toggle -> unlimited-duration +20% MS + 40% slow resist!)
	X.ConsiderItemDesire["item_berserkers_sabatons"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		if state.bDeafaultItemHero then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 1350
		local sCastType = 'none'
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		local bActive = hItem:GetToggleState()
		local botHP = J.GetHP(bot)

		-- 1) Active chasing super-Phase Boots: toggle ON as soon as chasing an enemy hero within 1350u!
		local bChasingHero = J.IsGoingOnSomeone(bot)
			and J.IsValidHero(botTarget)
			and not J.IsSuspiciousIllusion(botTarget)
			and J.IsInRange(bot, botTarget, 1350)
			and botHP > 0.25

		-- 2) Active attacking target / building within reach
		local bAttackingTarget = ( J.IsValid( botTarget ) or J.IsValidBuilding( botTarget ) )
			and not botTarget:IsAttackImmune()
			and not botTarget:IsInvulnerable()
			and ( not botTarget:IsBuilding() or not J.IsKeyWordUnit( "OutpostName", botTarget ) )
			and not J.HasForbiddenModifier( botTarget )
			and J.IsInRange( bot, botTarget, bot:GetAttackRange() + 300 )
			and not bot:IsDisarmed()
			and botHP > 0.18

		if bChasingHero or bAttackingTarget then
			state.nLastActiveArmletTime = DotaTime()
			if not bActive then
				return BOT_ACTION_DESIRE_HIGH, botTarget, sCastType, bChasingHero and '激活护足追击' or '激活护足攻击'
			end
		end

		-- 3) Emergency HP / Retreat speed + slow resist
		if ( bot:OriginalGetHealth() <= 700 or (J.IsRetreating( bot ) and #nInRangeEnmyList > 0) )
			and bot:OriginalGetHealth() > 220
			and ( bot:WasRecentlyDamagedByAnyHero( 2.0 ) or J.IsAttackProjectileIncoming( bot, 1600 ) or J.IsRetreating( bot ) )
		then
			state.nLastActiveArmletTime = DotaTime()
			if not bActive
			then
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, '激活护足保命加速'
			end
		end

		-- 4) Turn OFF when out of combat/chasing so drain doesn't hurt while idle
		if bActive
			and not bChasingHero
			and not bAttackingTarget
			and DotaTime() > state.nLastActiveArmletTime + 0.9
			and ( #nInRangeEnmyList == 0 or bot:OriginalGetHealth() > 1100 or bot:OriginalGetHealth() < 200 )
			and not (J.IsRetreating( bot ) and #nInRangeEnmyList > 0)
		then
			return BOT_ACTION_DESIRE_HIGH, bot, sCastType, '关闭护足'
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--BKB
	X.ConsiderItemDesire["item_black_king_bar"] = function( hItem )
		local bot = state.bot
		if bot:HasModifier('modifier_dazzle_nothl_projection_soul_debuff') then
			return BOT_ACTION_DESIRE_NONE
		end

		local nCastRange = 1300
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if #nInRangeEnmyList > 0
			and not bot:IsMagicImmune()
			and not bot:IsInvulnerable()
			and not bot:HasModifier( 'modifier_item_lotus_orb_active' )
			and not bot:HasModifier( 'modifier_antimage_spell_shield' )
			and ( J.IsGoingOnSomeone( bot ) or J.IsDefending( bot ) or J.IsRetreating( bot ) or J.IsInTeamFight( bot, 1200 ) or bot:WasRecentlyDamagedByAnyHero( 1.5 ) )
		then
			local nearEnemyCount = J.GetEnemyCount( bot, 950 )
			if bot:IsRooted()
			then
				sCastMotive = '解缠绕'
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
			end

			if bot:IsSilenced()
				and bot:GetMana() > 100
				and not bot:HasModifier( "modifier_item_mask_of_madness_berserk" )
				and ( nearEnemyCount >= 2 or ( nearEnemyCount >= 1 and ( J.GetHP( bot ) < 0.85 or bot:WasRecentlyDamagedByAnyHero( 2.0 ) ) ) )
			then
				sCastMotive = '解沉默'
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
			end

			if J.IsNotAttackProjectileIncoming( bot, 450 )
			and nearEnemyCount >= 1
			then
				sCastMotive = '防御弹道'
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
			end

			if J.IsWillBeCastUnitTargetSpell( bot, nCastRange )
			and nearEnemyCount >= 1
			then
				sCastMotive = '防御指向技能'
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
			end

			if J.IsWillBeCastPointSpell( bot, nCastRange )
			and nearEnemyCount >= 1
			then
				sCastMotive = '防御地点技能'
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
			end

			if J.GetEnemyCount( bot, 1050 ) >= 3
				or ( J.GetEnemyCount( bot, 950 ) >= 2 and J.IsDefending( bot ) and ( J.GetHP( bot ) < 0.85 or bot:WasRecentlyDamagedByAnyHero( 2.0 ) or #J.GetAlliesNearLoc( bot:GetLocation(), 1100 ) >= 2 ) )
				or ( J.GetEnemyCount( bot, 1050 ) >= 2 and J.GetHP( bot ) < 0.72 and bot:WasRecentlyDamagedByAnyHero( 1.5 ) )
			then
				sCastMotive = '先开BKB切入'
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
			end

		end

		return BOT_ACTION_DESIRE_NONE

	end

	--刃甲
	X.ConsiderItemDesire["item_blade_mail"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if bot:HasModifier( 'modifier_axe_berserkers_call_armor' ) and #nInRangeEnmyList >= 1 then
			hEffectTarget = bot
			sCastMotive = '吼住开刃甲'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if bot:WasRecentlyDamagedByAnyHero( 1.2 ) and #nInRangeEnmyList >= 1
			and ( J.GetHP( bot ) < 0.78 or #nInRangeEnmyList >= 2 )
		then
			hEffectTarget = bot
			sCastMotive = '反弹团战爆发'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if J.IsNotAttackProjectileIncoming( bot, 366 )
			and #nInRangeEnmyList >= 1
		then
			hEffectTarget = bot
			sCastMotive = '反弹弹道'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		for _, npcEnemy in pairs( hNearbyEnemyHeroList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and npcEnemy:GetAttackTarget() == bot
				and ( bot:WasRecentlyDamagedByHero( npcEnemy, 5.0 )
					 or J.IsAttackProjectileIncoming( bot, 1000 ) )
			then
				hEffectTarget = npcEnemy
				sCastMotive = '反弹敌人伤害:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--血精石
	-- 7.41: Bloodstone active (Blood Pact) - increases spell lifesteal to 60% for the duration, self-cast
	X.ConsiderItemDesire["item_bloodstone"] = function( hItem )
		local bot = state.bot

		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )

		-- Don't use when silenced or mana too low
		if bot:IsSilenced() or bot:GetMana() < hItem:GetManaCost() then
			return BOT_ACTION_DESIRE_NONE
		end

		-- Don't use when no enemies nearby (wasted)
		if #nInRangeEnmyList == 0 and not J.IsDoingRoshan(bot) and not J.IsDoingTormentor(bot) then
			return BOT_ACTION_DESIRE_NONE
		end

		-- Use in teamfights with enemies nearby
		if J.IsInTeamFight( bot, 1200 ) and #nInRangeEnmyList >= 2
		then
			hEffectTarget = bot
			sCastMotive = 'Bloodstone: teamfight spell lifesteal'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		-- Use when going on someone and enemies within 1200
		if J.IsGoingOnSomeone( bot ) and #nInRangeEnmyList >= 1
		then
			hEffectTarget = bot
			sCastMotive = 'Bloodstone: going on target with spell lifesteal'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		-- Use when doing Roshan/Tormentor for sustain
		if J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)
		then
			hEffectTarget = bot
			sCastMotive = 'Bloodstone: Roshan/Tormentor sustain'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--赤红甲
	X.ConsiderItemDesire["item_crimson_guard"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		if bot:DistanceFromFountain() < 400 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 1200
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		local hNearbyAllyList = J.GetAllyList( bot, nCastRange )

		for _, npcAlly in pairs( hNearbyAllyList )
		do
			if J.IsValid( npcAlly )
				and npcAlly:OriginalGetHealth() / npcAlly:OriginalGetMaxHealth() < 0.8
				and npcAlly:WasRecentlyDamagedByAnyHero( 2.0 )
				and not npcAlly:HasModifier( "modifier_item_crimson_guard_nostack" )
				and #hNearbyEnemyHeroList > 0
			then
				hEffectTarget = npcAlly
				sCastMotive = '救救队友:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		local nNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
		local nNearbyEnemyTowers = bot:GetNearbyTowers( 800, true )
		if #hNearbyAllyList >= 2
			and ( #nNearbyEnemyHeroes + #nNearbyEnemyTowers >= 2 or #nNearbyEnemyHeroes >= 2 )
		then
			for _, npcAlly in pairs( hNearbyAllyList )
			do
				if npcAlly:WasRecentlyDamagedByAnyHero( 2.0 )
					and not npcAlly:HasModifier( "modifier_item_crimson_guard_nostack" )
				then
					hEffectTarget = npcAlly
					sCastMotive = '保护队友:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end


		return BOT_ACTION_DESIRE_NONE

	end

	--绿杖
	X.ConsiderItemDesire["item_ghost"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if bot:GetAttackTarget() == nil
			or bot:GetHealth() < 500
		then
			for _, npcEnemy in pairs( hNearbyEnemyHeroList )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnMagicImmune( npcEnemy )
					and J.IsInRange( bot, npcEnemy, npcEnemy:GetAttackRange() + 100 )
					and npcEnemy:GetAttackTarget() == bot
					and bot:WasRecentlyDamagedByHero( npcEnemy, 2.0 )
					and npcEnemy:GetAttackDamage() > bot:GetAttackDamage()
				then
					hEffectTarget = npcEnemy
					sCastMotive = "撤退"..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--微光
	X.ConsiderItemDesire["item_glimmer_cape"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local hNearbyEnemyTowerList = state.hNearbyEnemyTowerList
		local botTarget = state.botTarget

		local nCastRange = 800 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil


		if	bot:DistanceFromFountain() > 600
			and #hNearbyEnemyTowerList == 0
			and not bot:HasModifier( 'modifier_item_dustofappearance' )
			and not bot:HasModifier( 'modifier_slardar_amplify_damage' )
			and not bot:HasModifier( 'modifier_item_glimmer_cape' )
			and not bot:IsInvulnerable()
			and not bot:IsMagicImmune()
		then

			if bot:IsSilenced() or bot:IsRooted() or J.IsStunProjectileIncoming( bot, 1000 )
			then
				hEffectTarget = bot
				sCastMotive = '自己被缠绕或沉默了'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			if ( J.IsRetreating( bot ) 
					and bot:GetActiveModeDesire() >= BOT_MODE_DESIRE_VERYHIGH 
					and not bot:HasModifier("modifier_fountain_aura") )
				 or ( botTarget == nil 
						and #hNearbyEnemyHeroList > 0 
						and J.GetHP( bot ) < 0.36 + ( 0.09 * #hNearbyEnemyHeroList ) )
			then
				hEffectTarget = bot
				sCastMotive = '自己撤退'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			--------------------
			--use at npcAlly target
			--------------------
			local hAllyList = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE )
			for _, npcAlly in pairs( hAllyList )
			do
				if J.IsValid( npcAlly )
					and not npcAlly:IsIllusion()
					and not npcAlly:IsMagicImmune()
					and not npcAlly:IsInvulnerable()
					and not npcAlly:IsInvisible()
					and npcAlly:DistanceFromFountain() > 600
					and not npcAlly:HasModifier( 'modifier_item_glimmer_cape' )
					and not npcAlly:HasModifier( 'modifier_item_dustofappearance' )
					and not npcAlly:HasModifier( 'modifier_slardar_amplify_damage' )
					and not npcAlly:HasModifier( 'modifier_arc_warden_tempest_double' )
				then
					local nNearbyAllyEnemyTowers = npcAlly:GetNearbyTowers( 888, true )
					if #nNearbyAllyEnemyTowers == 0
					then
						-- Tormentor magical Reflect + The Shining barrier save
						if J.IsDoingTormentor( npcAlly ) and J.GetHP( npcAlly ) < 0.68 then
							hEffectTarget = npcAlly
							sCastMotive = '魔方微光护盾:'..J.Chat.GetNormName( hEffectTarget )
							return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
						end

						--retreat
						if J.GetHP( npcAlly ) < 0.35 + ( 0.05 * #hNearbyEnemyHeroList )
							and J.IsRetreating( npcAlly )
							and npcAlly:WasRecentlyDamagedByAnyHero( 4.0 )
						then
							hEffectTarget = npcAlly
							sCastMotive = '保护队友撤退:'..J.Chat.GetNormName( hEffectTarget )
							return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
						end

						--Disable
						if J.IsDisabled( npcAlly ) --debug
							or J.IsStunProjectileIncoming( npcAlly, 1000 )
						then
							hEffectTarget = npcAlly
							sCastMotive = '保护被控队友:'..J.Chat.GetNormName( hEffectTarget )
							return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
						end
					end
				end
			end

		end

		return BOT_ACTION_DESIRE_NONE

	end

	--大鞋
	X.ConsiderItemDesire["item_guardian_greaves"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local nCastRange = 1200
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil


		local inBossFight = J.IsDoingRoshan( bot ) or J.IsDoingTormentor( bot )
		local hAllyList = J.GetAllyList( bot, nCastRange )
		for _, npcAlly in pairs( hAllyList ) 
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and ( ( J.GetHP( npcAlly ) < 0.45 and #hNearbyEnemyHeroList > 0 )
					or ( inBossFight and J.GetHP( npcAlly ) < 0.62 ) )
			then
				hEffectTarget = npcAlly
				sCastMotive = '治疗队友'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		local needHPCount = 0
		local lowHurtAlly = nil
		for _, npcAlly in pairs( hAllyList )
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and npcAlly:GetMaxHealth() - npcAlly:GetHealth() > ( inBossFight and 260 or 400 )
			then
				needHPCount = needHPCount + 1
				if npcAlly:GetHealth() / npcAlly:GetMaxHealth() < ( inBossFight and 0.72 or 0.55 ) then
					lowHurtAlly = npcAlly
				end

				if needHPCount >= 2 and lowHurtAlly ~= nil
				then
					hEffectTarget = lowHurtAlly
					sCastMotive = '治疗二队友:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if needHPCount >= 3
				then
					hEffectTarget = npcAlly
					sCastMotive = '治疗多个队友:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		if bot:GetHealth() / bot:GetMaxHealth() < 0.5
			or bot:IsSilenced()
			or bot:IsRooted()
			or bot:HasModifier( "modifier_item_urn_damage" )
			or bot:HasModifier( "modifier_item_spirit_vessel_damage" )
		then
			hEffectTarget = bot
			sCastMotive = '治疗自己:'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		local nNeedMPCount = 0
		for _, npcAlly in pairs( hAllyList )
		do
			if npcAlly ~= nil
				and npcAlly:GetMaxMana()- npcAlly:GetMana() > 400
			then
				nNeedMPCount = nNeedMPCount + 1
			end

			if nNeedMPCount >= 2 and bot:GetMana() / bot:GetMaxMana() < 0.2
			then
				hEffectTarget = npcAlly
				sCastMotive = '回蓝二队友:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			if nNeedMPCount >= 3
			then
				hEffectTarget = npcAlly
				sCastMotive = '回蓝多个队友:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

		end

		local laneCreepList = bot:GetNearbyLaneCreeps( 1200, false )
		if #laneCreepList >= 9
		then
			local nAOELocation = bot:FindAoELocation( false, false, bot:GetLocation(), 100, 1100 , 0, 200 )
			if nAOELocation.count >= 6
				and GetUnitToLocationDistance( bot, nAOELocation.targetloc ) <= 200
			then
				hEffectTarget = bot
				sCastMotive = '治疗小兵们:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--圣洁吊坠
	X.ConsiderItemDesire["item_holy_locket"] = function( hItem )

		--给队友

		return X.ConsiderItemDesire["item_magic_wand"]( hItem )

	end

	--挑战 (removed in 7.33)
	X.ConsiderItemDesire["item_hood_of_defiance"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	--莲花
	X.ConsiderItemDesire["item_lotus_orb"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange

		local nCastRange = 1000 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nNearAllyList = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE )


		for _, npcAlly in pairs( nNearAllyList )
		do
			if J.IsValid( npcAlly )
				and not npcAlly:IsIllusion()
				and not npcAlly:IsMagicImmune()
				and not npcAlly:IsInvulnerable()
				and not npcAlly:HasModifier( 'modifier_item_lotus_orb_active' )
				and not npcAlly:HasModifier( 'modifier_antimage_spell_shield' )
			then

				if J.IsUnitTargetProjectileIncoming( npcAlly, 800 )
				then
					hEffectTarget = npcAlly
					sCastMotive = '反弹弹道'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if npcAlly:IsRooted()
					or ( npcAlly:IsSilenced() and not npcAlly:HasModifier( "modifier_item_mask_of_madness_berserk" ) )
					or ( npcAlly:IsDisarmed() and not npcAlly:HasModifier( "modifier_oracle_fates_edict" ) )
				then
					hEffectTarget = npcAlly
					sCastMotive = '驱散队友:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if J.IsWillBeCastUnitTargetSpell( npcAlly, 1200 )
				then
					hEffectTarget = npcAlly
					sCastMotive = '给队友反弹技能:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--魔棒
	X.ConsiderItemDesire["item_magic_stick"] = function( hItem )
		local bot = state.bot

		local nCastRange = 1000
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		local nEnemyCount = #nInRangeEnmyList
		local nHPrate = bot:GetHealth() / bot:GetMaxHealth()
		local nMPrate = bot:GetMana() / bot:GetMaxMana()
		local nCharges = hItem:GetCurrentCharges()

		if ( nHPrate < 0.5 or nMPrate < 0.3 ) and nEnemyCount >= 1 and nCharges >= 1
		then
			hEffectTarget = bot
			sCastMotive = '用途1'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if ( nHPrate + nMPrate < 1.1 and nCharges >= 7 and nEnemyCount >= 1 )
		then
			hEffectTarget = bot
			sCastMotive = '用途2'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if ( nCharges >= 9 and bot:GetItemInSlot( 6 ) ~= nil and ( nHPrate <= 0.7 or nMPrate <= 0.6 ) )
		then
			hEffectTarget = bot
			sCastMotive = '用途3'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--魔杖
	X.ConsiderItemDesire["item_magic_wand"] = function( hItem )
		local bot = state.bot

		if hItem:GetCurrentCharges() <= 0 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 1000
		local sCastType = 'none'
		if hItem:GetName() == 'item_holy_locket' then sCastType = 'unit' end
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		local nEnemyCount = #nInRangeEnmyList
		local nHPrate = bot:GetHealth() / bot:GetMaxHealth()
		local nMPrate = bot:GetMana() / bot:GetMaxMana()
		local nLostHP = bot:GetMaxHealth() - bot:GetHealth()
		local nLostMP = bot:GetMaxMana() - bot:GetMana()
		local nCharges = hItem:GetCurrentCharges()

		if ( ( nHPrate < 0.4 or nMPrate < 0.3 ) and nEnemyCount >= 1 and nCharges >= 1 )
		then
			hEffectTarget = bot
			sCastMotive = '用途1'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		-- Out-of-vision sustain pop: when low HP behind own tower / retreating with stacked Wand charges,
		-- heal immediately to stay in lane instead of holding 12-15 charges and walking/TPing to Fountain!
		if not bot:HasModifier( 'modifier_fountain_aura_buff' )
		and bot:DistanceFromFountain() > 2200
		and ( ( nHPrate < 0.46 and nCharges >= 8 ) or ( nHPrate < 0.32 and nCharges >= 4 ) )
		then
			hEffectTarget = bot
			sCastMotive = '用途1b:低血续航'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if ( nHPrate < 0.7 and nMPrate < 0.7 and nCharges >= 12 and nEnemyCount >= 1 ) 
		then
			hEffectTarget = bot
			sCastMotive = '用途2'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if ( nCharges >= 19 and bot:GetItemInSlot( 6 ) ~= nil and ( nHPrate <= 0.6 or nMPrate <= 0.5 ) ) 
		then
			hEffectTarget = bot
			sCastMotive = '用途3'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if ( nCharges == 20 and nEnemyCount >= 1 and nLostHP > 350 and nLostMP > 350 ) 
		then
			hEffectTarget = bot
			sCastMotive = '用途4'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--分身
	X.ConsiderItemDesire["item_manta"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		local nNearbyAttackingAlliedHeroes = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_ATTACK )
		local nNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
		local nNearbyEnemyTowers = bot:GetNearbyTowers( 800, true )
		local nNearbyEnemyBarracks = bot:GetNearbyBarracks( 600, true )
		local nNearbyAlliedCreeps = bot:GetNearbyLaneCreeps( 1000, false )
		local nNearbyEnemyCreeps = bot:GetNearbyLaneCreeps( 800, true )

		if J.IsPushing( bot )
		then
			if ( #nNearbyEnemyTowers >= 1 or #nNearbyEnemyBarracks >= 1 )
				and #nNearbyAlliedCreeps >= 1
			then
				hEffectTarget = bot
				sCastMotive = '推进'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if ( J.IsDoingTormentor( bot ) or J.IsDoingRoshan( bot ) )
			and J.IsValid( botTarget )
			and ( J.IsTormentor( botTarget ) or J.IsRoshan( botTarget ) )
			and J.IsInRange( bot, botTarget, bot:GetAttackRange() + 120 )
		then
			hEffectTarget = bot
			sCastMotive = '速杀魔方/肉山'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if ( J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot, 1200 ) )
			and ( ( J.IsValidHero( botTarget ) and J.CanCastOnMagicImmune( botTarget ) and J.IsInRange( bot, botTarget, bot:GetAttackRange() + 120 ) )
				or ( #nInRangeEnmyList >= 1 and J.IsInRange( bot, nInRangeEnmyList[1], bot:GetAttackRange() + 120 ) ) )
		then
			hEffectTarget = J.IsValidHero( botTarget ) and botTarget or nInRangeEnmyList[1]
			sCastMotive = '进攻:'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if bot:IsRooted()
			or ( bot:IsSilenced() and not bot:HasModifier( "modifier_item_mask_of_madness_berserk" ) )
			or bot:HasModifier( 'modifier_item_solar_crest_armor_reduction' )
			or bot:HasModifier( 'modifier_item_medallion_of_courage_armor_reduction' )
			or bot:HasModifier( 'modifier_item_spirit_vessel_damage' )
			or bot:HasModifier( 'modifier_dragonknight_breathefire_reduction' )
			or bot:HasModifier( 'modifier_slardar_amplify_damage' )
			or bot:HasModifier( 'modifier_item_dustofappearance' )
		then
			hEffectTarget = bot
			sCastMotive = '解Buff'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if not bot:IsMagicImmune()
			and not bot:HasModifier( "modifier_antimage_spell_shield" )
			and not bot:HasModifier( "modifier_item_sphere_target" )
			and not bot:HasModifier( "modifier_item_lotus_orb_active" )
			and J.IsNotAttackProjectileIncoming( bot, 70 )
		then
			hEffectTarget = bot
			sCastMotive = '躲弹道'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if J.IsRetreating( bot )
			and nNearbyEnemyHeroes[1] ~= nil
			and bot:DistanceFromFountain() > 600
		then
			hEffectTarget = bot
			sCastMotive = '撤退了'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if #nNearbyEnemyCreeps >= 8
		then
			hEffectTarget = bot
			sCastMotive = '刷小兵'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if bot:WasRecentlyDamagedByAnyHero( 5.0 )
			and bot:GetHealth() / bot:GetMaxHealth() < 0.18
			and bot:DistanceFromFountain() > 800
		then
			hEffectTarget = bot
			sCastMotive = '残血了'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--勋章
	X.ConsiderItemDesire["item_medallion_of_courage"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget

		local nCastRange = 900 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		-- local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and not botTarget:HasModifier( 'modifier_item_solar_crest_armor_reduction' )
				and not botTarget:HasModifier( 'modifier_item_medallion_of_courage_armor_reduction' )
				and J.CanCastOnNonMagicImmune( botTarget )
				and not botTarget:IsAncientCreep()
				and ( J.IsInRange( bot, botTarget, bot:GetAttackRange() + 150 )
					or ( J.IsInRange( bot, botTarget, 1000 )
						and J.GetAroundTargetOtherAllyHeroCount( bot, botTarget, 600 ) >= 1 ) )
			then
				hEffectTarget = botTarget
				sCastMotive = '进攻:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if #hNearbyEnemyHeroList == 0
		then
			if J.IsValid( botTarget )
				and not botTarget:HasModifier( 'modifier_item_solar_crest_armor_reduction' )
				and not botTarget:HasModifier( 'modifier_item_medallion_of_courage_armor_reduction' )
				and not botTarget:HasModifier( "modifier_fountain_glyph" )
				and not J.CanKillTarget( botTarget, bot:GetAttackDamage() * 2.38, DAMAGE_TYPE_PHYSICAL )
				and J.IsInRange( bot, botTarget, bot:GetAttackRange() + 150 )
			then
				hEffectTarget = botTarget
				sCastMotive = '刷小兵:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		--------
		local hAllyList = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_NONE )
		for _, npcAlly in pairs( hAllyList )
		do
			if npcAlly ~= bot
				and J.IsValidHero( npcAlly )
				and not npcAlly:IsIllusion()
				and J.CanCastOnNonMagicImmune( npcAlly )
				and not npcAlly:HasModifier( 'modifier_item_solar_crest_armor_addition' )
				and not npcAlly:HasModifier( 'modifier_item_medallion_of_courage_armor_addition' )
				and not npcAlly:HasModifier( "modifier_arc_warden_tempest_double" )
				and ( ( J.IsDisabled( npcAlly ) )
					or ( J.GetHP( npcAlly ) < 0.35 and #hNearbyEnemyHeroList > 0 and npcAlly:WasRecentlyDamagedByAnyHero( 2.0 ) )
					or ( J.IsValidHero( npcAlly:GetAttackTarget() ) and GetUnitToUnitDistance( npcAlly, npcAlly:GetAttackTarget() ) <= npcAlly:GetAttackRange() and #hNearbyEnemyHeroList == 0 ) )
			then
				hEffectTarget = npcAlly
				sCastMotive = '救队友:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_mekansm"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local nCastRange = 1200
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil


		local inBossFight = J.IsDoingRoshan( bot ) or J.IsDoingTormentor( bot )
		local hAllyList = J.GetAllyList( bot, nCastRange )
		for _, npcAlly in pairs( hAllyList ) 
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and ( ( J.GetHP( npcAlly ) < 0.45 and #hNearbyEnemyHeroList > 0 )
					or ( inBossFight and J.GetHP( npcAlly ) < 0.62 ) )
			then
				hEffectTarget = npcAlly
				sCastMotive = '治疗队友'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		local needHPCount = 0
		local lowHurtAlly = nil
		for _, npcAlly in pairs( hAllyList )
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and npcAlly:GetMaxHealth() - npcAlly:GetHealth() > ( inBossFight and 260 or 400 )
			then
				needHPCount = needHPCount + 1
				if npcAlly:GetHealth() / npcAlly:GetMaxHealth() < ( inBossFight and 0.72 or 0.55 ) then
					lowHurtAlly = npcAlly
				end

				if needHPCount >= 2 and lowHurtAlly ~= nil
				then
					hEffectTarget = lowHurtAlly
					sCastMotive = '治疗二队友:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if needHPCount >= 3
				then
					hEffectTarget = npcAlly
					sCastMotive = '治疗多个队友:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		if bot:GetHealth() / bot:GetMaxHealth() < 0.5
			or bot:IsSilenced()
			or bot:IsRooted()
			or bot:HasModifier( "modifier_item_urn_damage" )
			or bot:HasModifier( "modifier_item_spirit_vessel_damage" )
		then
			hEffectTarget = bot
			sCastMotive = '治疗自己:'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- 7.33 New Items
	X.ConsiderItemDesire["item_pavise"] = function(item)
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nCastRange = 1000 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		local nNearAllyList = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE )
		local health = bot:OriginalGetHealth() / bot:OriginalGetMaxHealth()

		--对可能被作为敌方目标的队友使用
		for _, npcAlly in pairs( nNearAllyList )
		do
			if J.IsValidHero( npcAlly )
				and npcAlly ~= bot
				and not npcAlly:IsMagicImmune()
				and not npcAlly:IsInvulnerable()
				and not npcAlly:IsIllusion()
				and not npcAlly:HasModifier( "modifier_item_pavise_shield" )
				and not npcAlly:HasModifier( 'modifier_antimage_spell_shield' )
				and ( J.IsUnitTargetProjectileIncoming( npcAlly, 800 )
					 or J.IsWillBeCastUnitTargetSpell( npcAlly, 1200 )
					 or health < 0.2 )
			then
				hEffectTarget = npcAlly
				sCastMotive = '帮助队友'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, 2400 )
			and not J.IsInRange( bot, botTarget, 800 )
		then
			if #nNearAllyList >= 2
			then
				local targetAlly = nil
				local targetDistance = 9999
				for _, npcAlly in pairs( nNearAllyList )
				do
					if npcAlly ~= bot
						and not npcAlly:IsIllusion()
						and J.IsInRange( npcAlly, botTarget, targetDistance )
						and not npcAlly:HasModifier( "modifier_item_pavise_shield" )
						and not npcAlly:HasModifier( 'modifier_antimage_spell_shield' )
					then
						targetAlly = npcAlly
						targetDistance = GetUnitToUnitDistance( botTarget, npcAlly )
						if J.IsHumanPlayer( npcAlly ) then break end
					end
				end
				if targetAlly ~= nil
				then
					hEffectTarget = targetAlly
					sCastMotive = '先给前排套上'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	--笛子
	X.ConsiderItemDesire["item_pipe"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local nCastRange = 1000
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		local hNearbyAllyList = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE )

		for _, npcAlly in pairs( hNearbyAllyList )
		do
			if J.IsValid( npcAlly )
				and not npcAlly:IsIllusion()
				and npcAlly:GetHealth() / npcAlly:GetMaxHealth() < 0.4
				and #hNearbyEnemyHeroList > 0
			then
				hEffectTarget = npcAlly
				sCastMotive = '保护队友:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		local nNearbyAllyHeroes = J.GetNearbyHeroes(bot, 1200, false, BOT_MODE_NONE )
		local nNearbyEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
		local nNearbyAllyTowers = bot:GetNearbyTowers( 1200, true )
		if ( #nNearbyAllyHeroes >= 2 and #nNearbyEnemyHeroes >= 2 )
			or ( #nNearbyEnemyHeroes >= 2 and #nNearbyAllyHeroes + #nNearbyAllyTowers >= 2 )
		then
			hEffectTarget = bot
			sCastMotive = '保护团队'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		-- Tormentor Reflect & The Shining aura are BOTH Magical damage -> Pipe barrier blocks ~2250 total damage!
		if J.IsDoingTormentor( bot ) and #nNearbyAllyHeroes >= 2 then
			local nearTor = bot:GetNearbyNeutralCreeps( 1100 ) or {}
			for _, nc in pairs( nearTor ) do
				if J.IsValid( nc ) and J.IsTormentor( nc ) then
					hEffectTarget = bot
					sCastMotive = '魔方笛子魔法护盾'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--撒旦
	X.ConsiderItemDesire["item_satanic"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		local nCastRange = bot:GetAttackRange() + 250
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if bot:OriginalGetHealth() / bot:OriginalGetMaxHealth() < 0.62
			and #nInRangeEnmyList > 0
			and ( J.IsValidHero( botTarget ) and J.IsInRange( bot, botTarget, nCastRange )
				 or ( J.IsValidHero( nInRangeEnmyList[1] ) and J.IsInRange( bot, nInRangeEnmyList[1], nCastRange) ) )
		then
			hEffectTarget = botTarget
			sCastMotive = '进攻'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--大勋章
	X.ConsiderItemDesire["item_solar_crest"] = function( hItem )
		local bot = state.bot

		local nCastRange = 1000
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local hAllyList = J.GetAlliesNearLoc(bot:GetLocation(), 1000)

		for _, npcAlly in pairs(hAllyList)
		do
			if J.IsValidHero( npcAlly )
			and J.IsInRange( bot, npcAlly, nCastRange )
			and not npcAlly:HasModifier( 'modifier_legion_commander_press_the_attack' )
			and not npcAlly:IsMagicImmune()
			and not npcAlly:IsInvulnerable()
			and npcAlly:CanBeSeen()
			then
				if not npcAlly:IsBot()
				and npcAlly:GetAttackTarget() ~= nil
				and npcAlly:GetMaxHealth() - npcAlly:GetHealth() >= 120
				then
					hEffectTarget = npcAlly
					sCastMotive = 'Solar Crest'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				-- Buff allied core attacking Tormentor for the Attack Speed boost to melt shield faster
				if J.IsDoingTormentor( npcAlly ) and J.IsCore( npcAlly ) and J.IsTormentor( npcAlly:GetAttackTarget() ) then
					hEffectTarget = npcAlly
					sCastMotive = 'Solar Crest Tormentor AS'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if J.IsGoingOnSomeone(npcAlly)
				then
					local allyTarget = J.GetProperTarget(npcAlly)

					if J.IsValidHero(allyTarget)
					and npcAlly:IsFacingLocation( allyTarget:GetLocation(), 20)
					and J.IsInRange(npcAlly, allyTarget, npcAlly:GetAttackRange() + 100)
					then
						hEffectTarget = npcAlly
						sCastMotive = 'Solar Crest'
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--林肯
	X.ConsiderItemDesire["item_sphere"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = 700 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		local nNearAllyList = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE )


		--对可能被作为敌方目标的队友使用
		for _, npcAlly in pairs( nNearAllyList )
		do
			if J.IsValidHero( npcAlly )
				and npcAlly ~= bot
				and not npcAlly:IsMagicImmune()
				and not npcAlly:IsInvulnerable()
				and not npcAlly:IsIllusion()
				and not npcAlly:HasModifier( "modifier_item_sphere_target" )
				and not npcAlly:HasModifier( 'modifier_antimage_spell_shield' )
				and ( J.IsUnitTargetProjectileIncoming( npcAlly, 800 )
					 or J.IsWillBeCastUnitTargetSpell( npcAlly, 1200 )
					 or bot:GetHealth() < 150 )
			then
				hEffectTarget = npcAlly
				sCastMotive = '帮助队友'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		if J.IsValidHero( botTarget )
			and J.IsInRange( bot, botTarget, 2400 )
			and not J.IsInRange( bot, botTarget, 800 )
		then
			if #nNearAllyList >= 2
			then
				local targetAlly = nil
				local targetDistance = 9999
				for _, npcAlly in pairs( nNearAllyList )
				do
					if npcAlly ~= bot
						and not npcAlly:IsIllusion()
						and J.IsInRange( npcAlly, botTarget, targetDistance )
						and not npcAlly:HasModifier( "modifier_item_sphere_target" )
						and not npcAlly:HasModifier( 'modifier_antimage_spell_shield' )
					then
						targetAlly = npcAlly
						targetDistance = GetUnitToUnitDistance( botTarget, npcAlly )
						if J.IsHumanPlayer( npcAlly ) then break end
					end
				end
				if targetAlly ~= nil
				then
					hEffectTarget = targetAlly
					sCastMotive = '先给前排套上'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--怨灵之契 (removed)
	X.ConsiderItemDesire["item_wraith_pact"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end
end

return M
