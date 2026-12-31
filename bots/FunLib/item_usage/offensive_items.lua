-- Offensive, disable, and summon item handlers.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Utils = require( GetScriptDirectory()..'/FunLib/utils' )

local M = {}

function M.Register( X, state )
	X.ConsiderItemDesire["item_abyssal_blade"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nMode = state.nMode

		local nCastRange = 175 + aetherRange + 50
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil

		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		for _, npcEnemy in pairs( nInRangeEnmyList )
		do

			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and X.IsWithoutSpellShield( npcEnemy )
			then
				--打断
				if npcEnemy:IsChanneling() or npcEnemy:IsCastingAbility()
				then
					hEffectTarget = npcEnemy
					sCastMotive = "打断:"..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				--撤退
				if 	nMode == BOT_MODE_RETREAT
					and not J.IsDisabled( npcEnemy )
				then
					hEffectTarget = npcEnemy
					sCastMotive = "撤退:"..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

		end

		--进攻
		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange + 50 )
				and J.CanCastOnNonMagicImmune( botTarget ) --bug
				and X.IsWithoutSpellShield( botTarget )
				and not J.IsDisabled( botTarget )
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--血棘
	X.ConsiderItemDesire["item_bloodthorn"] = function( hItem )

		return X.ConsiderItemDesire["item_orchid"]( hItem )

	end

	--紫苑
	X.ConsiderItemDesire["item_orchid"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = 900 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		for _, npcEnemy in pairs( nInRangeEnmyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and X.IsWithoutSpellShield( npcEnemy )
			then
				if ( npcEnemy:IsChanneling() or npcEnemy:IsCastingAbility() )
				then
					hEffectTarget = npcEnemy
					sCastMotive = "打断:"..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if J.IsRetreating( bot )
				then
					if not J.IsDisabled( npcEnemy )
					then
						hEffectTarget = npcEnemy
						sCastMotive = "撤退:"..J.Chat.GetNormName( hEffectTarget )
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end
		end

		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
				and not J.IsDisabled( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and X.IsWithoutSpellShield( botTarget )
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--大根
	-- 7.41: Dagon no longer instakills non-ancient creeps and no longer heals the user.
	-- Only target heroes with Dagon.
	X.ConsiderItemDesire["item_dagon"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = hItem:GetCastRange() + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange + 100, true, BOT_MODE_NONE )
		local nDamage = hItem:GetSpecialValueInt( "damage" )

		if bot:HasModifier('modifier_nyx_assassin_vendetta')
		then
			return BOT_ACTION_DESIRE_NONE
		end

		--击杀
		for _, npcEnemy in pairs( nInRangeEnmyList )
		do
			if J.IsValidHero( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and X.IsWithoutSpellShield( npcEnemy )
				and J.CanKillTarget( npcEnemy, nDamage, DAMAGE_TYPE_MAGICAL )
			then
				hEffectTarget = npcEnemy
				sCastMotive = "击杀:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		--攻击
		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and X.IsWithoutSpellShield( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_dagon_2"] = function( hItem )

		return X.ConsiderItemDesire["item_dagon"]( hItem )

	end

	X.ConsiderItemDesire["item_dagon_3"] = function( hItem )

		return X.ConsiderItemDesire["item_dagon"]( hItem )

	end

	X.ConsiderItemDesire["item_dagon_4"] = function( hItem )

		return X.ConsiderItemDesire["item_dagon"]( hItem )

	end

	X.ConsiderItemDesire["item_dagon_5"] = function( hItem )

		return X.ConsiderItemDesire["item_dagon"]( hItem )

	end

	--散失
	X.ConsiderItemDesire["item_diffusal_blade"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget
		local nMode = state.nMode

		local nCastRange = 630 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if( nMode == BOT_MODE_RETREAT )
		then
			for _, npcEnemy in pairs( hNearbyEnemyHeroList )
			do
				if J.IsValid( npcEnemy )
					and J.IsMoving( npcEnemy )
					and J.IsInRange( npcEnemy, bot, nCastRange )
					and bot:WasRecentlyDamagedByHero( npcEnemy, 4.0 )
					and npcEnemy:GetCurrentMovementSpeed() > 200
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and X.IsWithoutSpellShield( npcEnemy )
					and not J.IsDisabled( npcEnemy ) 
				then
					hEffectTarget = npcEnemy
					sCastMotive = "撤退:"..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.IsMoving( botTarget )
				and botTarget:GetCurrentMovementSpeed() > 200
				and J.IsInRange( botTarget, bot, nCastRange )
				and J.CanCastOnNonMagicImmune( botTarget )
				and X.IsWithoutSpellShield( botTarget )
				and not J.IsDisabled( botTarget ) 
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		local npcEnemy = hNearbyEnemyHeroList[1]
		if J.IsValidHero( npcEnemy )
			and J.IsInRange( bot, npcEnemy, nCastRange - 100 )
			and J.CanCastOnNonMagicImmune( npcEnemy )
			and X.IsWithoutSpellShield( npcEnemy )
			and not J.IsDisabled( npcEnemy )
			and J.IsMoving( npcEnemy )
			and J.IsRunning( npcEnemy )
			and npcEnemy:GetCurrentMovementSpeed() > bot:GetCurrentMovementSpeed() * 0.8
		then
			hEffectTarget = npcEnemy
			sCastMotive = '减速:'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_disperser"] = function(item)
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nCastRange = 600 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil

		local nAttackRange = bot:GetAttackRange()
		local botTarget = J.GetProperTarget(bot)
		local nAllyHeroes = J.GetNearbyHeroes(bot,nCastRange, false, BOT_MODE_NONE)
		local nEnemyHeroes = J.GetNearbyHeroes(bot,nCastRange + nAttackRange, true, BOT_MODE_NONE)

		if J.IsDisabled(bot)
		then
			if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
			then
				hEffectTarget = bot
				sCastMotive = 'Disperser'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		for _, allyHero in pairs(nAllyHeroes)
		do
			if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
			and allyHero:WasRecentlyDamagedByAnyHero(2)
			and not J.IsSuspiciousIllusion(allyHero)
			then
				hEffectTarget = allyHero
				sCastMotive = 'Disperser'

				if J.IsDisabled(allyHero)
				then
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if allyHero:GetActiveMode() == BOT_MODE_RETREAT
				and J.GetHP(allyHero) < 0.42
				then
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidTarget(botTarget)
			and J.CanCastOnNonMagicImmune(botTarget)
			and J.IsInRange(bot, botTarget, nCastRange)
			and not J.IsSuspiciousIllusion(botTarget)
			and not J.IsDisabled(botTarget)
			then
				if botTarget:GetCurrentMovementSpeed() > bot:GetCurrentMovementSpeed()
				and bot:IsFacingLocation(botTarget:GetLocation(), 30)
				and not botTarget:IsFacingLocation(bot:GetLocation(), 30)
				then
					hEffectTarget = RandomInt(1, 100) > 20 and botTarget or bot -- 20% ourself, more fun
					sCastMotive = 'Disperser'

					if J.WeAreStronger(bot, nCastRange + nAttackRange)
					then
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					else
						return BOT_ACTION_DESIRE_MODERATE, hEffectTarget, sCastType, sCastMotive
					end
				end
			end
		end

		if J.IsInTeamFight(bot, nCastRange + nAttackRange)
		then
			local nNearbyAllies = J.GetAlliesNearLoc(bot:GetLocation(), nCastRange)

			if nNearbyAllies ~= nil and #nNearbyAllies >= 1
			and nEnemyHeroes ~= nil and #nEnemyHeroes >= 2
			then
				hEffectTarget = bot
				sCastMotive = 'Disperser'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if J.IsRetreating(bot)
		then
			if nEnemyHeroes ~= nil and #nEnemyHeroes >= 1
			then
				if not J.WeAreStronger(bot, nCastRange + nAttackRange)
				or J.GetHP(bot) < 0.33
				then
					hEffectTarget = RandomInt(1, 100) > 10 and bot or botTarget -- 90% ourself, more fun
					sCastMotive = 'Disperser'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	--虚灵
	X.ConsiderItemDesire["item_ethereal_blade"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = 800 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and J.CanCastOnTargetAdvanced( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--天堂
	X.ConsiderItemDesire["item_heavens_halberd"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		if bot:GetMana() < hItem:GetManaCost() then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 500 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		local targetHero = nil
		local targetHeroDamage = 0
		for _, npcEnemy in pairs( nInRangeEnmyList )
		do
			if J.IsValidHero( npcEnemy )
				and not npcEnemy:IsDisarmed()
				and not J.IsDisabled( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and X.IsWithoutSpellShield( npcEnemy )
				and npcEnemy:GetAttackTarget() ~= nil
				and ( npcEnemy:GetPrimaryAttribute() ~= ATTRIBUTE_INTELLECT or npcEnemy:GetAttackDamage() > 180 )
			then
				local nEnemyDamage = npcEnemy:GetEstimatedDamageToTarget( false, bot, 3.0, DAMAGE_TYPE_PHYSICAL )
				if ( nEnemyDamage > targetHeroDamage )
				then
					targetHeroDamage = nEnemyDamage
					targetHero = npcEnemy
				end
			end
		end
		if targetHero ~= nil
		then
			hEffectTarget = targetHero
			sCastMotive = '缴械敌人:'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if ( bot:GetActiveMode() == BOT_MODE_ROSHAN )
		then
			local botTarget = bot:GetAttackTarget()
			if J.IsRoshan( botTarget )
				and not J.IsDisabled( botTarget )
				and not botTarget:IsDisarmed()
			then
				hEffectTarget = botTarget
				sCastMotive = '缴械肉山'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--否决 (Purge Glimmer Cape / Ghost / Windrun / Aeon Disk / defensive buffs + continuous dispel!)
	X.ConsiderItemDesire["item_nullifier"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = 800 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		-- Priority 1: Immediately purge high-value defensive buffs (Glimmer / Ghost / Aeon / Windrun / Necro Shroud)
		for _, npcEnemy in pairs( nInRangeEnmyList )
		do
			if J.IsValidHero( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
				and not npcEnemy:HasModifier( "modifier_item_nullifier_mute" )
				and ( npcEnemy:HasModifier( "modifier_item_glimmer_cape_fade" )
					or npcEnemy:HasModifier( "modifier_ghost_state" )
					or npcEnemy:HasModifier( "modifier_item_ethereal_blade_ethereal" )
					or npcEnemy:HasModifier( "modifier_necrolyte_sadist_active" )
					or npcEnemy:HasModifier( "modifier_windrunner_windrun" )
					or npcEnemy:HasModifier( "modifier_item_aeon_disk_buff" )
					or npcEnemy:HasModifier( "modifier_item_solar_crest_armor_addition" ) )
			then
				return BOT_ACTION_DESIRE_HIGH, npcEnemy, sCastType, '净化防御状态:'..J.Chat.GetNormName( npcEnemy )
			end
		end

		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and J.CanCastOnTargetAdvanced( botTarget )
				and J.IsInRange( botTarget, bot, nCastRange )
				and not botTarget:HasModifier( "modifier_item_nullifier_mute" )
			then
				hEffectTarget = botTarget
				sCastMotive = '进攻:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--阿托斯
	X.ConsiderItemDesire["item_rod_of_atos"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nMode = state.nMode

		local nCastRange = 1100 + aetherRange
		local sCastType = 'unit'
		if hItem:GetName() == "item_gungir" then sCastType = 'ground' end
		local hEffectTarget = nil
		local sCastMotive = nil
		local nEnemysHerosInCastRange = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		for _, npcEnemy in pairs( nEnemysHerosInCastRange )
		do
			if J.IsValid( npcEnemy )
				and npcEnemy:IsChanneling()
				and npcEnemy:HasModifier( "modifier_teleporting" )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and J.CanCastOnTargetAdvanced( npcEnemy )
			then
				hEffectTarget = npcEnemy
				sCastMotive = '打断:'..J.Chat.GetNormName( hEffectTarget )
				
				if hItem:GetName() == "item_gungir" then hEffectTarget = hEffectTarget:GetLocation() end
				
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if nMode == BOT_MODE_RETREAT
			and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE
			and	J.IsValid( nEnemysHerosInCastRange[1] )
			and J.CanCastOnNonMagicImmune( nEnemysHerosInCastRange[1] )
			and J.CanCastOnTargetAdvanced( nEnemysHerosInCastRange[1] )
			and not J.IsDisabled( nEnemysHerosInCastRange[1] )
		then
			hEffectTarget = nEnemysHerosInCastRange[1]
			sCastMotive = '撤退了'
			
			if hItem:GetName() == "item_gungir" then hEffectTarget = hEffectTarget:GetLocation() end
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and not J.IsDisabled( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and J.CanCastOnTargetAdvanced( botTarget )
				and GetUnitToUnitDistance( botTarget, bot ) <= nCastRange
				and J.IsMoving( botTarget )
			then
				hEffectTarget = botTarget
				sCastMotive = '进攻:'..J.Chat.GetNormName( hEffectTarget )
				if hItem:GetName() == "item_gungir" then hEffectTarget = hEffectTarget:GetLocation() end
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--缚灵索
	X.ConsiderItemDesire["item_gungir"] = function( hItem )
		local bot = state.bot
		local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1000)
		for _, enemyHero in pairs(nInRangeEnemy)
		do
			if J.IsValidTarget(enemyHero)
			and J.IsUnitWillGoInvisible(enemyHero)
			and J.IsClosestToDustLocation(bot, enemyHero:GetLocation())
			and not J.HasInvisCounterBuff(enemyHero)
			and not J.IsSuspiciousIllusion(enemyHero)
			then
				local hEffectTarget = nil
				if hItem:GetName() == "item_gungir" then hEffectTarget = enemyHero:GetLocation() end
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, 'unit', 'Stop invis'
			end	
		end	

		return X.ConsiderItemDesire["item_rod_of_atos"]( hItem )

	end

	--羊刀
	X.ConsiderItemDesire["item_sheepstick"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget

		local nCastRange = 700 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		for _, npcEnemy in pairs( nInRangeEnmyList )
		do
			if J.IsValid( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and X.IsWithoutSpellShield( npcEnemy )
			then
				if ( npcEnemy:IsChanneling() or npcEnemy:IsCastingAbility() )
				then
					hEffectTarget = npcEnemy
					sCastMotive = "打断:"..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if J.IsRetreating( bot )
				then
					if not J.IsDisabled( npcEnemy )
						and not npcEnemy:IsDisarmed()
					then
						hEffectTarget = npcEnemy
						sCastMotive = "撤退:"..J.Chat.GetNormName( hEffectTarget )
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end
		end

		if J.IsGoingOnSomeone( bot )
		then
			if	J.IsValidHero( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
				and not J.IsDisabled( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and X.IsWithoutSpellShield( botTarget )
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--希瓦
	X.ConsiderItemDesire["item_shivas_guard"] = function( hItem )
		local bot = state.bot

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange + 50, true, BOT_MODE_NONE )


		local hNearbyCreepList = bot:GetNearbyCreeps( nCastRange, true )
		if #hNearbyCreepList >= 6
			or #nInRangeEnmyList >= 1
		then
			hEffectTarget = bot
			sCastMotive = '启动希瓦'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--大骨灰
	X.ConsiderItemDesire["item_spirit_vessel"] = function( hItem )

		return X.ConsiderItemDesire["item_urn_of_shadows"]( hItem )

	end

	--骨灰
	X.ConsiderItemDesire["item_urn_of_shadows"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget

		if hItem:GetCurrentCharges() == 0 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 950 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget ) and 
				((J.CanCastOnNonMagicImmune( botTarget )
					and J.IsInRange( bot, botTarget, nCastRange )
					and not botTarget:HasModifier( "modifier_item_urn_damage" )
					and not botTarget:HasModifier( "modifier_item_spirit_vessel_damage" )
					and not botTarget:HasModifier( "modifier_arc_warden_tempest_double" )
					and ( J.GetHP( botTarget ) < 0.95 or J.IsInRange( bot, botTarget, 700 ) ))
				or botTarget:HasModifier( "modifier_invoker_cold_snap_freeze" ) -- 配合急速冷却
			) then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if bot:GetActiveMode() ~= BOT_MODE_ROSHAN
		then
			local hAllyList = J.GetNearbyHeroes(bot, nCastRange + 80, false, BOT_MODE_NONE )
			local hNeedHealAlly = nil
			local nNeedHealAllyHealth = 99999
			for _, npcAlly in pairs( hAllyList )
			do
				if J.IsValid( npcAlly )
					and not npcAlly:IsIllusion()
					and npcAlly:DistanceFromFountain() > 800
					and J.CanCastOnNonMagicImmune( npcAlly )
					and not npcAlly:WasRecentlyDamagedByAnyHero( 3.1 )
					and not npcAlly:HasModifier( "modifier_item_spirit_vessel_heal" )
					and not npcAlly:HasModifier( "modifier_item_urn_heal" )
					and not npcAlly:HasModifier( "modifier_fountain_aura" )
					and not npcAlly:HasModifier( "modifier_arc_warden_tempest_double" )
					and npcAlly:OriginalGetMaxHealth() - npcAlly:OriginalGetHealth() > 450
					and #hNearbyEnemyHeroList == 0 
				then
					if( npcAlly:OriginalGetHealth() < nNeedHealAllyHealth )
					then
						hNeedHealAlly = npcAlly
						nNeedHealAllyHealth = npcAlly:OriginalGetHealth()
					end
				end
			end

			if( hNeedHealAlly ~= nil )
			then
				hEffectTarget = hNeedHealAlly
				sCastMotive = '治疗:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--纷争
	X.ConsiderItemDesire["item_veil_of_discord"] = function( hItem )
		local bot = state.bot

		local nCastRange = 900
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange + 50, true, BOT_MODE_NONE )

		local hNearbyCreepList = bot:GetNearbyCreeps( nCastRange, true )
		if #hNearbyCreepList >= 6
			or #nInRangeEnmyList >= 1
		then
			hEffectTarget = bot
			sCastMotive = '启动希瓦'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	-- Meteor Hammer & 7.42 Starforge (channeled AoE stun/building siege)
	X.ConsiderItemDesire["item_meteor_hammer"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local nMode = state.nMode

		if bot:GetMana() < hItem:GetManaCost()
			or bot:WasRecentlyDamagedByAnyHero( 1.5 )
			or J.IsRetreating( bot )
		then
			return BOT_ACTION_DESIRE_NONE
		end

		local nCastRange = 600 + aetherRange
		local nInRangeEnmyList = J.GetNearbyHeroes( bot, nCastRange, true, BOT_MODE_NONE )

		-- Channel onto already-disabled enemy heroes when team is unlikely to get interrupted
		if #hNearbyEnemyHeroList <= 2
		then
			for _, npcEnemy in pairs( nInRangeEnmyList )
			do
				if J.IsValidHero( npcEnemy )
					and not J.IsSuspiciousIllusion( npcEnemy )
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and J.IsDisabled( npcEnemy )
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy:GetLocation(), 'ground', '砸陨星控制:'..J.Chat.GetNormName( npcEnemy )
				end
			end
		end

		-- Channel onto enemy structures when safely pushing with no nearby enemy heroes
		if #hNearbyEnemyHeroList == 0
			and ( J.IsPushing( bot ) or nMode == BOT_MODE_ATTACK )
		then
			local nEnemyTowers = bot:GetNearbyTowers( nCastRange, true )
			if J.IsValidBuilding( nEnemyTowers[1] ) and J.CanBeAttacked( nEnemyTowers[1] )
			then
				return BOT_ACTION_DESIRE_HIGH, nEnemyTowers[1]:GetLocation(), 'ground', '砸塔'
			end
			local nEnemyBarracks = bot:GetNearbyBarracks( nCastRange, true )
			if J.IsValidBuilding( nEnemyBarracks[1] ) and J.CanBeAttacked( nEnemyBarracks[1] )
			then
				return BOT_ACTION_DESIRE_HIGH, nEnemyBarracks[1]:GetLocation(), 'ground', '砸兵营'
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_harpoon"] = function(item)
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nCastRange = 700 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil

		local nAttackRange = bot:GetAttackRange()
		local botTarget = J.GetProperTarget(bot)

		if J.IsGoingOnSomeone(bot)
		then
			if J.IsValidTarget(botTarget)
			and J.IsInRange(bot, botTarget, nCastRange + nAttackRange)
			and not J.IsInRange(bot, botTarget, nCastRange / 2)
			and not J.IsSuspiciousIllusion(botTarget)
			then
				hEffectTarget = botTarget
				sCastMotive = 'Harpoon'

				if J.WeAreStronger(bot, nCastRange + nAttackRange)
				then
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				else
					return BOT_ACTION_DESIRE_MODERATE, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	--亡魂胸针 (passive Tier 3 neutral in 7.42)
	X.ConsiderItemDesire["item_revenants_brooch"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	--大电锤
	X.ConsiderItemDesire["item_mjollnir"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget

		local nCastRange = 800 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		local nNearbyAllyList = J.GetNearbyHeroes(bot, nCastRange + 100, false, BOT_MODE_NONE);

		--团战中对被攻击频率最高的用
		if J.IsInTeamFight( bot, 900 )
		then
			local targetAlly = nil
			local maxTargetCount = 1
			for _, npcAlly in pairs(nNearbyAllyList)
			do
				if J.IsValid( npcAlly )
					and not npcAlly:IsIllusion()
					and not npcAlly:HasModifier( "modifier_item_mjollnir_static" )
				then
					local nAllyCount = 0 ;
					local nEnemyHeroes = J.GetNearbyHeroes(npcAlly, 1400, true, BOT_MODE_NONE);
					local nEnemyCreeps = npcAlly:GetNearbyCreeps(1000, true);
					for _, unit in pairs(nEnemyHeroes)
					do
						if unit ~= nil and unit:IsAlive()
							and unit:GetAttackTarget() == npcAlly
						then
							nAllyCount = nAllyCount + 1
						end
					end
					for _, unit in pairs(nEnemyCreeps)
					do
						if unit ~= nil and unit:IsAlive()
							and unit:GetAttackTarget() == npcAlly
						then
							nAllyCount = nAllyCount + 1
						end
					end
					if nAllyCount > maxTargetCount
					then
						maxTargetCount = nAllyCount
						targetAlly = npcAlly
					end
				end
			end

			if targetAlly ~= nil
			then
				hEffectTarget = targetAlly
				sCastMotive = '团战中套电锤给队友:'..J.Chat.GetNormName(hEffectTarget)
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if J.IsValidHero(botTarget)
		then
			local nAllies = J.GetAlliesNearLoc(botTarget:GetLocation(),1400)
			if J.IsValid(nAllies[1])
			then
				local targetAlly = nil
				local targetDis = 9999
				for _, npcAlly in pairs(nAllies)
				do
					if J.IsValid( npcAlly )
						and GetUnitToUnitDistance( bot, npcAlly ) < nCastRange + 200
						and GetUnitToUnitDistance( botTarget, npcAlly ) < targetDis
						and not npcAlly:HasModifier( "modifier_item_mjollnir_static" )
					then
						targetAlly = npcAlly
						targetDis = GetUnitToUnitDistance( botTarget, npcAlly )
					end
				end
				if targetAlly ~= nil
				then
					hEffectTarget = targetAlly
					sCastMotive = '攻击前套电锤给队友:'..J.Chat.GetNormName(hEffectTarget)
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		if hNearbyEnemyHeroList[1] == nil
		then
			local nAllyCreeps = bot:GetNearbyLaneCreeps(1000,false);
			local nEnemyCreeps = bot:GetNearbyLaneCreeps(1000,true);
			if #nAllyCreeps >= 1 and #nEnemyCreeps == 0
			then
				local targetCreep = nil
				local targetDis = 0
				for _, creep in pairs(nAllyCreeps)
				do
					if J.IsValid(creep)
						and J.GetHP(creep) > 0.6
						and creep:DistanceFromFountain() > targetDis
					then
						targetCreep = creep;
						targetDis = creep:DistanceFromFountain();
					end
				end
				if targetCreep ~= nil
				then
					hEffectTarget = targetCreep
					sCastMotive = '给前排小兵套上'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end


		if J.IsValidHero(hNearbyEnemyHeroList[1])
		   and hNearbyEnemyHeroList[1]:GetAttackTarget() == bot
		then
			if not bot:HasModifier("modifier_item_mjollnir_static")
			then
				hEffectTarget = bot
				sCastMotive = '给自己套上'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--疯脸
	X.ConsiderItemDesire["item_mask_of_madness"] = function( hItem )
		local bot = state.bot
		local botName = state.botName

		if botName == 'npc_dota_hero_drow_ranger' then return BOT_ACTION_DESIRE_NONE end

		local nAttackTarget = bot:GetAttackTarget()
		local nCastRange = bot:GetAttackRange() + 100
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		-- local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if ( J.IsValid( nAttackTarget ) or J.IsValidBuilding( nAttackTarget ) )
			and J.CanBeAttacked( nAttackTarget )
			and J.IsInRange( bot, nAttackTarget, nCastRange )
			and ( J.IsTormentor( nAttackTarget )
				 or not J.CanKillTarget( nAttackTarget, bot:GetAttackDamage() * 2, DAMAGE_TYPE_PHYSICAL )
				 or J.GetAroundTargetEnemyUnitCount( bot, nCastRange ) >= 2 )
		then
			local nEnemyHeroInView = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
			if nAttackTarget:IsHero()
				or ( #nEnemyHeroInView == 0 and not bot:WasRecentlyDamagedByAnyHero( 2.0 ) )
			then
				local bAllowMoM = ( #nEnemyHeroInView == 0 )
				if not bAllowMoM then
					if botName == "npc_dota_hero_faceless_void" then
						local hUlt = J.GetUltimateAbility( bot )
						local bUltReady = hUlt ~= nil and not hUlt:IsNull() and hUlt:IsTrained() and hUlt:GetCooldownTimeRemaining() <= 0
						-- Never silence Faceless Void while Chronosphere is ready; activate freely inside Chrono or while on CD
						bAllowMoM = bot:HasModifier( "modifier_faceless_void_chronosphere_speed" ) or not bUltReady
					elseif botName == "npc_dota_hero_luna" then
						-- Never silence Luna while Eclipse is ready (or Lucent Beam is ready on an in-range non-BKB target),
						-- and avoid -8 armor self-debuff when low (<65% HP) against 2+ non-stunned enemy heroes without BKB!
						local hUlt = bot:GetAbilityByName( "luna_eclipse" )
						local hBeam = bot:GetAbilityByName( "luna_lucent_beam" )
						local bUltReady = hUlt ~= nil and not hUlt:IsNull() and hUlt:IsTrained() and hUlt:IsFullyCastable()
						if bUltReady then
							-- If enemy creeps around Luna >= enemy heroes, Eclipse is creep-gated and will not cast;
							-- allow MoM activation instead of starving Luna of +110 AS & lifesteal all fight!
							local nCr = #(bot:GetNearbyCreeps( 675, true ) or {})
							local nHr = #(J.GetEnemiesNearLoc( bot:GetLocation(), 750 ) or {})
							if nCr >= math.max( 1, nHr ) then bUltReady = false end
						end
						local bBeamReady = hBeam ~= nil and not hBeam:IsNull() and hBeam:IsTrained() and hBeam:IsFullyCastable()
							and J.CanCastOnNonMagicImmune( nAttackTarget )
						local bTooSquishy = ( #nEnemyHeroInView >= 2 and J.GetHP( bot ) < 0.65 and not bot:IsMagicImmune() )
						bAllowMoM = ( not bUltReady ) and ( not bBeamReady ) and ( not bTooSquishy )
					else
						bAllowMoM = ( #nEnemyHeroInView <= 1 or J.GetHP( bot ) >= 0.55 or bot:IsMagicImmune() )
					end
				end
				if bAllowMoM then
					bot:SetTarget( nAttackTarget )
					hEffectTarget = nAttackTarget
					sCastMotive = '启动'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--点金
	X.ConsiderItemDesire["item_hand_of_midas"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local nCastRange = 990 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil


		if #hNearbyEnemyHeroList >= 1 then nCastRange = 628 end
		local hNearbyCreepList = bot:GetNearbyCreeps( nCastRange, true )
		local targetCreep = nil
		local targetCreepLV = 0

		for _, creep in pairs( hNearbyCreepList )
		do
			if J.IsValid( creep )
			 and not creep:IsMagicImmune()
			 and not creep:IsAncientCreep()
			then
				if creep:GetLevel() > targetCreepLV
				then
					targetCreepLV = creep:GetLevel()
					targetCreep = creep
				end
			end

		end

		if targetCreep ~= nil
		then
			hEffectTarget = targetCreep
			sCastMotive = '点金小兵:'..hEffectTarget:GetUnitName()
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--支配
	X.ConsiderItemDesire["item_helm_of_the_dominator"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange

		local nCastRange = 1000 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil

		for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIED_CREEPS))
		do
			if J.IsValid(unit)
			and unit:HasModifier('modifier_dominated')
			and unit:IsAncientCreep()
			then
				return BOT_ACTION_DESIRE_NONE, hEffectTarget, 'sCastType', sCastMotive
			end
		end

		local maxHP = 0
		local hCreep = nil
		local hNearbyCreepList = bot:GetNearbyCreeps( nCastRange, true )
		if #hNearbyCreepList >= 2
		then
			for _, creep in pairs( hNearbyCreepList )
			do
				if J.IsValid( creep )
				then
					local nCreepHP = creep:GetHealth()
					if nCreepHP > maxHP
						and ( creep:GetHealth() / creep:GetMaxHealth() ) > 0.75
						and ( not creep:IsAncientCreep() or hItem:GetName() == "item_helm_of_the_overlord" )
						and not J.IsKeyWordUnit( "siege", creep )
					then
						hCreep = creep
						maxHP = nCreepHP
					end
				end
			end
		end
		if hCreep ~= nil
		then
			hEffectTarget = hCreep
			sCastMotive = '支配:'..hEffectTarget:GetUnitName()
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--大支配 (removed in 7.42)
	X.ConsiderItemDesire["item_helm_of_the_overlord"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	--银月
	X.ConsiderItemDesire["item_moon_shard"] = function( hItem )
		local bot = state.bot
		local msSlot = bot:FindItemSlot('item_moon_shard')
		local inMain = (msSlot >= 0 and msSlot <= 5)
		if bot:GetNetWorth() < 18000 or (not inMain and Utils.CountBackpackEmptySpace(bot) >= 3)
		then
			return BOT_ACTION_DESIRE_NONE
		end

		local nCastRange = 2000
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil


		if not bot:HasModifier( "modifier_item_moon_shard_consumed" )
		then
			if bot.moonSharedTime == nil --添加使用延迟避免吃得过快以为没出
			then
				bot.moonSharedTime = DotaTime()
			elseif bot.moonSharedTime < DotaTime() - 2.0
			then
				bot.moonSharedTime = nil
				hEffectTarget = bot
				sCastMotive = "自己吃"
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		local targetMember = nil
		local targetDamage = 0
		for i = 1, #GetTeamPlayers( GetTeam() )
		do
			local member = GetTeamMember( i )
			if member ~= nil and member:IsAlive()
			 and member:GetAttackDamage() > targetDamage
			 and not member:HasModifier( "modifier_item_moon_shard_consumed" )
			then
				targetMember = member
				targetDamage = member:GetAttackDamage()
			end
		end
		if targetMember ~= nil
		then
			if bot.moonSharedTime == nil
			then
				bot.moonSharedTime = DotaTime()
			elseif bot.moonSharedTime < DotaTime() - 3.0
			then
				bot.moonSharedTime = nil
				hEffectTarget = targetMember
				sCastMotive = "给队友"
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		return BOT_ACTION_DESIRE_NONE

	end

	--死灵书 (removed)
	X.ConsiderItemDesire["item_necronomicon"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_necronomicon_2"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_necronomicon_3"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end

	--刷新球
	-- 7.41: Refresher Orb only refreshes ABILITIES, not items.
	-- Do not add logic that chains Refresher with item re-use (e.g. BKB).
	X.ConsiderItemDesire["item_refresher"] = function( hItem )
		local bot = state.bot

		local nCastRange = 1000
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = '刷新技能'
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		-- if bot has an overrided version of CanUseRefresherShard logic:
		if state.BotBuild ~= nil and state.BotBuild.CanUseRefresherShard ~= nil and state.BotBuild.CanUseRefresherShard() then
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if #nInRangeEnmyList > 0
			and ( J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot ) )
			and J.CanUseRefresherShard( bot )
		then
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--炼金术士养A杖 (7.42: 对已有A杖队友施放会退还4200/5800金且不占格子，也可养给自己)
	X.ConsiderItemDesire["item_ultimate_scepter"] = function( hItem )
		local bot = state.bot
		local botName = state.botName
		if botName ~= 'npc_dota_hero_alchemist' then
			return BOT_ACTION_DESIRE_NONE
		end
		if hItem == nil or not hItem:IsFullyCastable() then
			return BOT_ACTION_DESIRE_NONE
		end
		if J.IsRetreating(bot) then
			return BOT_ACTION_DESIRE_NONE
		end

		local CounterItems = require( GetScriptDirectory()..'/FunLib/aba_counter_items' )
		-- Prefer nearby allies (<= 1300u; Action_UseAbilityOnEntity walks into 600u cast range cleanly)
		-- when safe, or cast on self if no other eligible ally is within walking reach.
		local enemiesClose = J.GetEnemiesNearLoc(bot:GetLocation(), 750)
		local searchRange = (enemiesClose ~= nil and #enemiesClose > 0) and 600 or 1300
		local targetAlly = CounterItems.PickAlchemistScepterRecipient(bot, searchRange)
		if targetAlly ~= nil then
			bot._alchBuyingGiftScepter = nil
			return BOT_ACTION_DESIRE_HIGH, targetAlly, 'unit', '炼金养A杖'
		end

		return BOT_ACTION_DESIRE_NONE
	end
end

return M
