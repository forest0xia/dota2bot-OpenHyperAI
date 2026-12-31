-- Mobility and utility item handlers.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )

local M = {}

function M.Register( X, state )
	--跳刀
	X.ConsiderItemDesire["item_blink"] = function( hItem )
		local bot = state.bot
		local botName = state.botName
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nCastRange = 1200
		if hItem:GetName() == 'item_arcane_blink' then
			nCastRange = 1400
		end

		nCastRange = nCastRange + aetherRange

		if J.HasItemInInventory('item_magnifying_monocle') then
			nCastRange = nCastRange + 100
		end

		if J.HasItemInInventory('item_enhancement_keen_eyed') then
			if DotaTime() >= (J.IsModeTurbo() and 7.5*60 or 15*60) then
				nCastRange = nCastRange + 125
			elseif DotaTime() >= (J.IsModeTurbo() and 12.5*60 or 25*60) then
				nCastRange = nCastRange + 135
			end
		end

		if J.HasItemInInventory('item_enhancement_mystical') then
			if DotaTime() >= (J.IsModeTurbo() and 17.5*60 or 35*60) then
				nCastRange = nCastRange + 100
			end
		end

		if J.HasItemInInventory('item_enhancement_boundless') then
			if DotaTime() >= (J.IsModeTurbo() and 30*60 or 60*60) then
				nCastRange = nCastRange + 350
			end
		end

		local botName = bot:GetUnitName()

		if bot:IsRooted()
		or bot:HasModifier('modifier_nyx_assassin_vendetta')
		or bot:HasModifier('modifier_bex_engorge')
		or bot:HasModifier('modifier_bex_shriek')
		then
			return BOT_ACTION_DESIRE_NONE
		end

		if J.IsStuck(bot)
		then
			local loc = J.GetLocationTowardDistanceLocation(bot, GetAncient(GetTeam()):GetLocation(), nCastRange)
			return BOT_ACTION_DESIRE_HIGH, loc, 'ground', nil
		end

		local nInRangeAlly = bot:GetNearbyHeroes(800, false, BOT_MODE_ATTACK)

		if  J.IsRetreating(bot)
		and not J.IsRealInvisible(bot)
		and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE
		then
			local vLocation = J.GetLocationTowardDistanceLocation(bot, GetAncient(GetTeam()):GetLocation(), nCastRange)
			local nInRangeEnemy = J.GetEnemiesNearLoc(bot:GetLocation(), 1200)

			if  bot:DistanceFromFountain() > 900
			and IsLocationPassable(vLocation)
			and (#nInRangeAlly <= 1
				or bot:GetActiveModeDesire() > BOT_MODE_DESIRE_VERYHIGH * 0.9)
			and nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
			then
				return BOT_ACTION_DESIRE_HIGH, vLocation, 'ground', nil
			end
		end

		nInRangeAlly = bot:GetNearbyHeroes(1600, false, BOT_MODE_ATTACK)

		if #nInRangeAlly <= 1 and (botTarget == nil or not botTarget:IsHero())
		and J.IsFarming(bot)
		and not bot:WasRecentlyDamagedByAnyHero(3.1)
		and not J.IsPushing(bot)
		and not J.IsDefending(bot)
		then
			local nAOELocation = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, 500, 0, 0)
			local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1600, true)
			local nInRangeEnemy = J.GetEnemiesNearLoc(nAOELocation.targetloc, 1600)

			if  nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
			and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
			and nAOELocation.count >= 4
			then
				local bCenter = J.GetCenterOfUnits(nEnemyLaneCreeps)
				local bDist = GetUnitToLocationDistance(bot, bCenter)
				local vLocation = J.GetLocationTowardDistanceLocation(bot, bCenter, bDist + 550)
				local bLocation = J.GetLocationTowardDistanceLocation(bot, bCenter, bDist - 300)

				if bDist > nCastRange then bLocation = J.GetLocationTowardDistanceLocation(bot, bCenter, nCastRange) end

				if  IsLocationPassable(bLocation)
				and GetUnitToLocationDistance(bot, bLocation) > 600
				and IsLocationVisible(vLocation)
				and not J.IsLocHaveTower(700, true, bLocation)
				then
					return BOT_ACTION_DESIRE_HIGH, bLocation, 'ground', nil
				end
			end
		end

		local bHoldBlinkForInit = (botName == 'npc_dota_hero_axe'
			or botName == 'npc_dota_hero_earthshaker'
			or botName == 'npc_dota_hero_magnataur'
			or botName == 'npc_dota_hero_centaur'
			or botName == 'npc_dota_hero_slardar'
			or botName == 'npc_dota_hero_sand_king'
			or botName == 'npc_dota_hero_tidehunter'
			or botName == 'npc_dota_hero_enigma'
			or botName == 'npc_dota_hero_nevermore'
			or botName == 'npc_dota_hero_lion')
		if  J.IsProjectileIncoming(bot, 1200)
		and (J.IsRetreating(bot) or J.GetHP(bot) < 0.42)
		and not (bHoldBlinkForInit and J.GetHP(bot) >= 0.42)
		and (botTarget == nil
			or not botTarget:IsHero()
			or not J.IsInRange(bot, botTarget, bot:GetAttackRange() + 100))
		then
			local loc = J.GetLocationTowardDistanceLocation(bot, GetAncient(GetTeam()):GetLocation(), 1199)
			return BOT_ACTION_DESIRE_HIGH, loc, 'ground', nil
		end

		if J.IsGoingOnSomeone(bot) then
			-- for their queued spell combos
			if  bot.shouldBlink ~= nil
			and bot.shouldBlink
			and (botName == 'npc_dota_hero_batrider'
				or botName == 'npc_dota_hero_beastmaster'
				or botName == 'npc_dota_hero_dark_seer'
				or botName == 'npc_dota_hero_earthshaker'
				or botName == 'npc_dota_hero_magnataur'
				or botName == 'npc_dota_hero_rubick'
				-- or botName == 'npc_dota_hero_tinker'
				or botName == 'npc_dota_hero_tiny'
				or botName == 'npc_dota_hero_treant')
			then
				return BOT_ACTION_DESIRE_NONE
			end

			if botName == 'npc_dota_hero_nevermore' then
				local RequiemOfSouls = bot:GetAbilityByName('nevermore_requiem')
				if J.CanCastAbility(RequiemOfSouls) then
					return BOT_ACTION_DESIRE_NONE
				end
			end

			if botName == 'npc_dota_hero_axe' then
				local BerserkersCall = bot:GetAbilityByName('axe_berserkers_call')
				if J.CanCastAbility(BerserkersCall) then
					return BOT_ACTION_DESIRE_NONE
				end
			end

			if botName == 'npc_dota_hero_lion' then
				local Hex = bot:GetAbilityByName('lion_voodoo')
				if J.CanCastAbility(Hex) then
					return BOT_ACTION_DESIRE_NONE
				end
			end

			if  J.IsValidTarget(botTarget)
			and J.IsInRange(bot, botTarget, nCastRange)
			and J.CanBeAttacked(botTarget)
			and not J.IsInRange(bot, botTarget, 500)
			and not botTarget:HasModifier('modifier_faceless_void_chronosphere_freeze')
			and not botTarget:HasModifier('modifier_enigma_black_hole_pull')
			then
				local nInRangeAlly = J.GetAlliesNearLoc(botTarget:GetLocation(), 1200)
				local nInRangeEnemy = J.GetEnemiesNearLoc(botTarget:GetLocation(), 1200)
				local bWeAreStronger = J.WeAreStronger(bot, 1200)
				local nNearbyEnemyHeroCount = 0
				for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
					if IsHeroAlive(id) then
						local info = GetHeroLastSeenInfo(id)
						if info ~= nil then
							local dInfo = info[1]
							if dInfo ~= nil and dInfo.time_since_seen < 3.0 and GetUnitToLocationDistance(botTarget, dInfo.location) <= 1200 then
								nNearbyEnemyHeroCount = nNearbyEnemyHeroCount + 1
							end
						end
					end
				end

				if (#nInRangeAlly >= nNearbyEnemyHeroCount and bWeAreStronger) then
					local rawDist = GetUnitToUnitDistance(bot, botTarget)
					-- Ranged casters/supports blink to safe attack/cast distance instead of 0u melee face-tanking!
					local atkR = bot:GetAttackRange() or 150
					local standOff = (atkR >= 400) and math.min(420, atkR - 80) or 0
					local nDistance = Min(nCastRange, math.max(250, rawDist - standOff))
					local vLocation = J.GetUnitTowardDistanceLocation(bot, botTarget, nDistance) + RandomVector(120)
					local dropOffHG = (Strategy.IsDroppingOffOwnHighGround ~= nil and Strategy.IsDroppingOffOwnHighGround(bot, vLocation) and nNearbyEnemyHeroCount >= 2)
					if IsLocationPassable(vLocation) and not Strategy.IsPastEnemyBarracksLine(vLocation) and not dropOffHG then
						return BOT_ACTION_DESIRE_HIGH, vLocation, 'ground', nil
					end
				end
			end
		end

		if J.IsDoingTormentor(bot) and not J.IsRealInvisible(bot) then
			local vTormentorLocation = J.GetTormentorLocation(GetTeam())
			if GetUnitToLocationDistance(bot, vTormentorLocation) > 2000 then
				local vLocation = J.VectorTowards(bot:GetLocation(), vTormentorLocation, nCastRange)
				local nInRangeEnemy = J.GetEnemiesNearLoc(vLocation, 1200)
				if IsLocationPassable(vLocation) and #nInRangeEnemy == 0 then
					return BOT_ACTION_DESIRE_HIGH, vLocation, 'ground', nil
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	--盛世闪光
	X.ConsiderItemDesire["item_overwhelming_blink"] = function( hItem )

		return X.ConsiderItemDesire["item_blink"]( hItem )

	end

	--迅疾闪光
	X.ConsiderItemDesire["item_swift_blink"] = function( hItem )

		return X.ConsiderItemDesire["item_blink"]( hItem )

	end

	--秘奥闪光
	X.ConsiderItemDesire["item_arcane_blink"] = function( hItem )

		return X.ConsiderItemDesire["item_blink"]( hItem )

	end

	--推推
	X.ConsiderItemDesire["item_force_staff"] = function( hItem )
		local bot = state.bot
		local team = state.team
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget

		local nCastRange = 550 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		if bot:HasModifier('modifier_nyx_assassin_vendetta')
		then
			return BOT_ACTION_DESIRE_NONE
		end

		-- 解开先知的树框。bug: 因为先知的树不是正常的树。GetNearbyTrees 不会返回先知的树
		if bot:HasModifier('modifier_furion_sprout_damage') then
			hEffectTarget = bot
			sCastMotive = '解开先知的树框'..J.Chat.GetNormName( hEffectTarget )
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		local hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 600 )
		for _, npcAlly in pairs( hAllyList )
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and J.CanCastOnNonMagicImmune( npcAlly )
			then
				local nNearAllysEnemyList = J.GetNearbyHeroes(npcAlly,  1200, true, BOT_MODE_NONE )
				if #nNearAllysEnemyList >= 1
					and not npcAlly:IsInvisible()
					and npcAlly:GetActiveMode() == BOT_MODE_RETREAT
					and npcAlly:IsFacingLocation( GetAncient( team ):GetLocation(), 30 )
					and npcAlly:DistanceFromFountain() > 600
					and npcAlly:WasRecentlyDamagedByAnyHero( 4.0 )
				then
					hEffectTarget = npcAlly
					sCastMotive = '帮队友撤退'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end

				if J.IsGoingOnSomeone( npcAlly )
				then
					local hAllyTarget = J.GetProperTarget( npcAlly )
					if J.IsValidHero( hAllyTarget )
						and npcAlly:IsFacingLocation( hAllyTarget:GetLocation(), 15 )
						and J.CanCastOnNonMagicImmune( hAllyTarget )
						and GetUnitToUnitDistance( hAllyTarget, npcAlly ) > npcAlly:GetAttackRange() + 50
						and GetUnitToUnitDistance( hAllyTarget, npcAlly ) < npcAlly:GetAttackRange() + 700
						and not hAllyTarget:IsFacingLocation( npcAlly:GetLocation(), 40 )
						and J.GetEnemyCount( npcAlly, 1600 ) <= 3
						and not Strategy.IsPastEnemyBarracksLine( J.GetFaceTowardDistanceLocation( npcAlly, 600 ) )
					then
						hEffectTarget = npcAlly
						sCastMotive = '帮队友进攻'..J.Chat.GetNormName( hEffectTarget )
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end

				if J.IsStuck( npcAlly ) or npcAlly:HasModifier('modifier_furion_sprout_damage')
				then
					hEffectTarget = npcAlly
					sCastMotive = '队友卡地形了'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

		end

		for _, npcAlly in pairs( hAllyList )
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and npcAlly:GetUnitName() == "npc_dota_hero_crystal_maiden"
				and J.CanCastOnNonMagicImmune( npcAlly )
				and ( npcAlly:IsInvisible() or npcAlly:GetHealth() / npcAlly:GetMaxHealth() > 0.8 )
				and ( npcAlly:IsChanneling() and not npcAlly:HasModifier( "modifier_teleporting" ) )
			then
				local enemyHeroesNearbyCM = J.GetNearbyHeroes(npcAlly,  1200, true, BOT_MODE_NONE )
				for _, npcEnemy in pairs( enemyHeroesNearbyCM )
				do
					if npcEnemy ~= nil and npcEnemy:IsAlive()
						and J.CanCastOnNonMagicImmune( npcEnemy )
						and GetUnitToUnitDistance( npcEnemy, npcAlly ) > 835
						and npcAlly:IsFacingLocation( npcEnemy:GetLocation(), 30 )
					then
						hEffectTarget = npcAlly
						sCastMotive = '推冰女'
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end
		end

		if bot:DistanceFromFountain() < 2600
		then
			for _, npcEnemy in pairs( hNearbyEnemyHeroList )
			do
				if J.IsValidHero( npcEnemy )
					and J.CanCastOnMagicImmune( npcEnemy )
					and npcEnemy:IsFacingLocation( GetAncient( team ):GetLocation(), 40 )
					and GetUnitToLocationDistance( npcEnemy, GetAncient( team ):GetLocation() ) < 1200
				then
					hEffectTarget = npcEnemy
					sCastMotive = '推人入泉'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end
		
		
		--推敌人靠近自己
		if J.IsGoingOnSomeone(bot) and #hAllyList >= 2
		then
			if J.IsValidHero( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
				and J.CanCastOnNonMagicImmune( botTarget )
				and X.IsWithoutSpellShield( botTarget )
			then
				local allyCenterLocation = J.GetCenterOfUnits( hAllyList )
				if botTarget:IsFacingLocation( allyCenterLocation, 28 )
					and GetUnitToLocationDistance( bot, allyCenterLocation ) >= 500
				then
					hEffectTarget = botTarget
					sCastMotive = '推敌人靠近自己'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end			
			end
		end	

		return BOT_ACTION_DESIRE_NONE

	end

	--大推推
	X.ConsiderItemDesire["item_hurricane_pike"] = function( hItem )
		local bot = state.bot
		local team = state.team
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget
		local nMode = state.nMode

		local nCastRange = 800 + aetherRange
		local nNearRange = 450 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nNearRange, true, BOT_MODE_NONE )


		if ( nMode == BOT_MODE_RETREAT and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_HIGH )
		then
			for _, npcEnemy in pairs( hNearbyEnemyHeroList )
			do
				if ( J.IsInRange( bot, npcEnemy, nNearRange ) 
					and J.CanCastOnNonMagicImmune( npcEnemy ) )
				then
					hEffectTarget = npcEnemy
					sCastMotive = '撤退了推敌人'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

			if bot:IsFacingLocation( GetAncient( team ):GetLocation(), 20 )
				and bot:DistanceFromFountain() > 600
				and #hNearbyEnemyHeroList >= 1
			then
				hEffectTarget = bot
				sCastMotive = '撤退了推自己'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.CanCastOnNonMagicImmune( botTarget )
				and GetUnitToUnitDistance( botTarget, bot ) > bot:GetAttackRange() + 100
				and GetUnitToUnitDistance( botTarget, bot ) < bot:GetAttackRange() + 700
				and GetUnitToUnitDistance( botTarget, bot ) < GetUnitToLocationDistance( bot, J.GetCorrectLoc( botTarget, 1.0 ) ) - 100
				and bot:IsFacingLocation( botTarget:GetLocation(), 20 )
				and not botTarget:IsFacingLocation( bot:GetLocation(), 120 )
				and J.GetEnemyCount( bot, 1600 ) <= 2
				and not Strategy.IsPastEnemyBarracksLine( J.GetFaceTowardDistanceLocation( bot, 600 ) )
			then
				hEffectTarget = bot
				sCastMotive = "进攻"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if J.HasItem(bot, "item_hurricane_pike")
		then
			for _, npcEnemy in pairs( hNearbyEnemyHeroList )
			do
				if npcEnemy ~= nil
					and J.CanCastOnNonMagicImmune( npcEnemy )
					and GetUnitToUnitDistance( npcEnemy, bot ) <= nNearRange
					and J.CanCastOnNonMagicImmune( npcEnemy )
				then
					bot:SetTarget( npcEnemy )
					hEffectTarget = npcEnemy
					sCastMotive = '推开'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		local hAllyList = J.GetNearbyHeroes(bot, nCastRange, false, BOT_MODE_NONE )
		for _, npcAlly in pairs( hAllyList )
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and npcAlly:GetUnitName() == "npc_dota_hero_crystal_maiden"
				and J.CanCastOnNonMagicImmune( npcAlly )
				and X.IsWithoutSpellShield( npcAlly )
				and ( npcAlly:IsInvisible() or npcAlly:GetHealth() / npcAlly:GetMaxHealth() > 0.8 )
				and ( npcAlly:IsChanneling() and not npcAlly:HasModifier( "modifier_teleporting" ) )
			then
				local enemyHeroesNearbyCM = J.GetNearbyHeroes(npcAlly,  1200, true, BOT_MODE_NONE )
				for _, npcEnemy in pairs( enemyHeroesNearbyCM )
				do
					if npcEnemy ~= nil and npcEnemy:IsAlive()
						and J.CanCastOnNonMagicImmune( npcEnemy )
						and GetUnitToUnitDistance( npcEnemy, npcAlly ) > 835
						and npcAlly:IsFacingLocation( npcEnemy:GetLocation(), 30 )
					then
						hEffectTarget = npcAlly
						sCastMotive = '推CM'
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--吹风
	X.ConsiderItemDesire["item_cyclone"] = function( hItem )
		local bot = state.bot
		local botName = state.botName
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget

		local nCastRange = 550 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange + 140, true, BOT_MODE_NONE )

		if bot:HasModifier('modifier_nyx_assassin_vendetta')
		then
			return BOT_ACTION_DESIRE_NONE
		end

		-- Self-save & self-dispel Orchid/Silence/Root/Projectile FIRST before offensive target checks!
		if J.CanCastOnNonMagicImmune( bot )
			and #hNearbyEnemyHeroList > 0
		then
			if J.GetHP(bot) < 0.25 and bot:WasRecentlyDamagedByAnyHero( 3.0 )
			then
				hEffectTarget = bot
				sCastMotive = '撤退:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			local hasOrchidBurn = bot:HasModifier('modifier_orchid_malevolence_debuff')
				or bot:HasModifier('modifier_bloodthorn_debuff')
			if bot:IsRooted()
				or hasOrchidBurn
				or ( bot:IsSilenced() and (bot:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT or botName == "npc_dota_hero_nevermore" or J.GetHP(bot) < 0.65) )
			then
				hEffectTarget = bot
				sCastMotive = '风杖驱散沉默/缠绕:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			-- Don't let Shadow Fiend waste Eul's CD on minor ranged right-clicks while holding Requiem for Eul-Requiem one-shot!
			local sfHoldingEulCombo = (botName == "npc_dota_hero_nevermore" and J.GetHP(bot) > 0.35
				and bot:GetAbilityByName('nevermore_requiem') ~= nil and J.CanCastAbility(bot:GetAbilityByName('nevermore_requiem')))
			if not sfHoldingEulCombo and J.IsUnitTargetProjectileIncoming( bot, 800 )
			then
				hEffectTarget = bot
				sCastMotive = '防御弹道:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		---- Shadow Fiend Eul's -> stand-on-top -> Requiem + Z-Raze + 2 AA exact lethal combo (full 550u cast range + step-in!) ----
		if botName == "npc_dota_hero_nevermore" and not bot:IsSilenced() then
			local abR = bot:GetAbilityByName('nevermore_requiem')
			local abZ = bot:GetAbilityByName('nevermore_shadowraze1')
			local mIdx = bot:GetModifierByName('modifier_nevermore_necromastery')
			local souls = (mIdx ~= nil and mIdx >= 0) and (bot:GetModifierStackCount(mIdx) or 0) or 0
			-- 2.50s Cyclone - 1.67s Requiem cast point = 0.83s walk window; cap range by actual walk speed so SF lands on top before landing!
			local sfSpeed = (bot.GetCurrentMovementSpeed and bot:GetCurrentMovementSpeed()) or 360
			local maxEulRange = math.min(nCastRange, math.floor(sfSpeed * 0.85 + 140))
			if abR ~= nil and J.CanCastAbility(abR) and souls >= 8
			and bot:GetMana() >= (abR:GetManaCost() + hItem:GetManaCost()) then
				local sfCands = {}
				if J.IsValidHero(botTarget) then sfCands[1] = botTarget end
				for _, e in pairs(nInRangeEnmyList) do
					if e ~= botTarget then sfCands[#sfCands + 1] = e end
				end
				local conv = abR:GetSpecialValueInt('requiem_soul_conversion')
				if conv == nil or conv <= 0 then conv = 1 end
				local maxRel = abR:GetSpecialValueInt('max_soul_release')
				if maxRel == nil or maxRel <= 0 then maxRel = 20 end
				local lines = math.min(maxRel, math.floor(souls / conv))
				local lineDmg = abR:GetAbilityDamage()
				if lineDmg == nil or lineDmg <= 0 then lineDmg = 40 + (abR:GetLevel() or 1) * 40 end
				local spellAmp = 1.0 + (bot.GetSpellAmp and bot:GetSpellAmp() or 0)
				for _, cand in ipairs(sfCands) do
					if J.IsValidHero(cand) and not J.IsSuspiciousIllusion(cand)
					and J.CanCastOnNonMagicImmune(cand) and X.IsWithoutSpellShield(cand)
					and GetUnitToUnitDistance(bot, cand) <= maxEulRange
					and not cand:HasModifier('modifier_eul_cyclone')
					and not cand:HasModifier('modifier_wind_waker')
					and not cand:HasModifier('modifier_brewmaster_storm_cyclone')
					and not cand:HasModifier('modifier_abaddon_borrowed_time')
					and not cand:HasModifier('modifier_dazzle_shallow_grave')
					and not cand:HasModifier('modifier_oracle_false_promise_timer') then
						local rawMagic = lines * lineDmg + 50
						if bot:HasScepter() then
							local scepPct = abR:GetSpecialValueInt('requiem_damage_pct_scepter')
							if scepPct == nil or scepPct <= 0 then scepPct = 100 end
							rawMagic = rawMagic + math.min(lines, 2) * lineDmg * (scepPct / 100.0)
						end
						if abZ ~= nil and abZ:IsTrained() and (abZ:GetCooldownTimeRemaining() or 0) <= 2.2
						and bot:GetMana() >= (abR:GetManaCost() + hItem:GetManaCost() + abZ:GetManaCost()) then
							local zBase = abZ:GetSpecialValueInt('shadowraze_damage')
							if zBase == nil or zBase <= 0 then zBase = 20 + (abZ:GetLevel() or 1) * 65 end
							local zPerSoul = abZ:GetSpecialValueInt('damage_per_soul') or 0
							local zBonus = abZ:GetSpecialValueInt('stack_bonus_damage') or 0
							rawMagic = rawMagic + zBase + zPerSoul * souls + zBonus * J.GetModifierCount(cand, 'modifier_nevermore_shadowraze_debuff')
						end
						local comboDmg = cand:GetActualIncomingDamage(rawMagic * spellAmp, DAMAGE_TYPE_MAGICAL)
							+ cand:GetActualIncomingDamage((bot:GetAttackDamage() or 80) * 2.0, DAMAGE_TYPE_PHYSICAL)
						local tgtHP = cand:GetHealth() or 0
						local alliesNear = J.GetAlliesNearLoc(cand:GetLocation(), 750) or {}
						local enemiesNear = J.GetEnemiesNearLoc(cand:GetLocation(), 550) or {}
						if (tgtHP > 240 and comboDmg >= tgtHP * 0.78)
						or (tgtHP > 380 and (#alliesNear >= 2 or #enemiesNear >= 2) and comboDmg >= tgtHP * 0.58) then
							bot._eulComboTarget = cand
							bot._eulComboUntil = DotaTime() + 4.8
							hEffectTarget = cand
							sCastMotive = '影魔风杖精准秒杀:'..J.Chat.GetNormName( hEffectTarget )
							return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
						end
					end
				end
			end
		end

		-- Interrupt ANY nearby channeling enemy (Death Ward / Freezing Field / Black Hole / TP), not just botTarget!
		for _, chanEnemy in pairs( nInRangeEnmyList ) do
			if J.IsValidHero( chanEnemy ) and not J.IsSuspiciousIllusion( chanEnemy )
			and ( chanEnemy:IsChanneling() or chanEnemy:HasModifier( 'modifier_teleporting' ) )
			and J.CanCastOnNonMagicImmune( chanEnemy ) and X.IsWithoutSpellShield( chanEnemy ) then
				hEffectTarget = chanEnemy
				sCastMotive = '打断持续施法:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if J.IsValid( botTarget )
			and J.CanCastOnNonMagicImmune( botTarget )
			and X.IsWithoutSpellShield( botTarget )
			and J.IsInRange( bot, botTarget, nCastRange + 200 )
		then
			---- Invoker combo with item_cyclone ----
			if botName == "npc_dota_hero_invoker" and J.IsGoingOnSomeone(bot) then
				if J.IsValidHero(botTarget)
				and not J.IsSuspiciousIllusion(botTarget)
				and J.GetMP(bot) > 0.5 then
					-- Should check if the target is already stuned etc.
					hEffectTarget = botTarget
					sCastMotive = '预设连招:'..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end

			-- 别帮电脑减伤害/解状态
			if botTarget:HasModifier( 'modifier_invoker_cold_snap_freeze' ) 
			or botTarget:HasModifier('modifier_invoker_cold_snap') 
			or botTarget:HasModifier('modifier_invoker_chaos_meteor_burn') then
				return BOT_ACTION_DESIRE_NONE
			end

			---- Above for Invoker combo with item_cyclone ----


			if botTarget:HasModifier( 'modifier_teleporting' )
				 or botTarget:HasModifier( 'modifier_abaddon_borrowed_time' )
				 or botTarget:HasModifier( "modifier_ursa_enrage" )
				 or botTarget:HasModifier( "modifier_item_satanic_unholy" )
				 or botTarget:IsChanneling()
			then
				hEffectTarget = botTarget
				sCastMotive = '驱散Buff:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			if J.GetHP( botTarget ) > 0.49 and J.IsCastingUltimateAbility( botTarget )
			then
				hEffectTarget = botTarget
				sCastMotive = '打断大招:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end

			if J.IsRunning( botTarget ) and botTarget:GetCurrentMovementSpeed() > 440
			then
				hEffectTarget = botTarget
				sCastMotive = '阻止逃跑:'..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--风之杖
	X.ConsiderItemDesire["item_wind_waker"] = function( hItem )

		return X.ConsiderItemDesire["item_cyclone"]( hItem )

	end

	--隐刀
	X.ConsiderItemDesire["item_invis_sword"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local hNearbyEnemyTowerList = state.hNearbyEnemyTowerList
		local botTarget = state.botTarget

		if bot:IsInvisible()
			or #hNearbyEnemyTowerList > 0
			or bot:HasModifier( "modifier_item_dustofappearance" )
			or bot:HasModifier( "modifier_slardar_amplify_damage" )
		then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.IsRetreating( bot )
			and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE
			and #hNearbyEnemyHeroList > 0
		then
			hEffectTarget = bot
			sCastMotive = '撤退了'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if J.GetHP( bot ) < 0.166
			and ( #hNearbyEnemyHeroList > 0 or bot:WasRecentlyDamagedByAnyHero( 5.0 ) )
		then
			hEffectTarget = bot
			sCastMotive = '残血了'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		if J.IsGoingOnSomeone( bot )
		then
			if 	J.IsValidHero( botTarget )
				and J.CanCastOnMagicImmune( botTarget )
				and not J.IsInRange( bot, botTarget, botTarget:GetCurrentVisionRange() )
				and J.IsInRange( bot, botTarget, 2600 )
			then
				local hEnemyCreepList = bot:GetNearbyLaneCreeps( 800, true )
				if #hEnemyCreepList == 0 and #hNearbyEnemyHeroList == 0
				then
					hEffectTarget = botTarget
					sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--大隐刀
	X.ConsiderItemDesire["item_silver_edge"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyTowerList = state.hNearbyEnemyTowerList
		local botTarget = state.botTarget

		local nCastRange = 1600
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		--破被动
		if J.IsGoingOnSomeone( bot )
			and not bot:HasModifier( 'modifier_slardar_amplify_damage' )
			and not bot:HasModifier( 'modifier_item_dustofappearance' )
			and #hNearbyEnemyTowerList == 0
		then
			if J.IsValidHero( botTarget )
				and J.IsInRange( bot, botTarget, 2400 )
				and J.CanCastOnMagicImmune( botTarget )
			then
				local nearTargetTower = botTarget:GetNearbyTowers( 888, false )
				if #nearTargetTower == 0
				then
					hEffectTarget = botTarget
					sCastMotive = '破坏被动:'..J.Chat.GetNormName( botTarget )
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return X.ConsiderItemDesire["item_invis_sword"]( hItem )

	end

	--护符
	X.ConsiderItemDesire["item_shadow_amulet"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange

		local nCastRange = 600 + aetherRange
		local sCastType = 'unit'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if not bot:HasModifier( 'modifier_invisible' )
			and not bot:HasModifier( 'modifier_item_glimmer_cape' )
			and not bot:HasModifier( 'modifier_item_shadow_amulet_fade' )
			and not bot:HasModifier( 'modifier_slardar_amplify_damage' )
			and not bot:HasModifier( 'modifier_item_dustofappearance' )
		then
			local nEnemyList = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE )
			for _, enemy in pairs( nEnemyList )
			do
				if enemy:IsAlive()
					and ( enemy:GetAttackTarget() == bot or enemy:IsFacingLocation( bot:GetLocation(), 16 ) )
				then
					local nNearbyEnemyTowers = bot:GetNearbyTowers( 888, true )
					if #nNearbyEnemyTowers == 0
						and state.lastAmuletTime < DotaTime() - 1.28
						and not J.IsGoingOnSomeone(bot)
					then
						state.lastAmuletTime = DotaTime()
						hEffectTarget = bot
						sCastMotive = '自己用'
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end

			if bot:IsRooted()
				or J.IsStunProjectileIncoming( bot, 1000 )
			then
				local nNearbyEnemyTowers = bot:GetNearbyTowers( 888, true )
				if #nNearbyEnemyTowers == 0
					and state.lastAmuletTime < DotaTime() - 1.28
				then
					state.lastAmuletTime = DotaTime()
					hEffectTarget = bot
					sCastMotive = '撤退了'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		local nNearAllyList = J.GetNearbyHeroes(bot, 849, false, BOT_MODE_NONE )
		for _, npcAlly in pairs( nNearAllyList )
		do
			if J.IsValid( npcAlly )
				and npcAlly ~= bot
				and not npcAlly:IsIllusion()
				and not npcAlly:IsMagicImmune()
				and not npcAlly:IsInvisible()
				and not npcAlly:HasModifier( 'modifier_invisible' )
				and not npcAlly:HasModifier( 'modifier_item_glimmer_cape' )
				and not npcAlly:HasModifier( 'modifier_item_shadow_amulet_fade' )
				and not npcAlly:HasModifier( 'modifier_slardar_amplify_damage' )
				and not npcAlly:HasModifier( 'modifier_item_dustofappearance' )
				and ( npcAlly:IsStunned()
						or npcAlly:IsRooted()
						or J.IsStunProjectileIncoming( npcAlly, 1000 ) )
			then
				local nNearbyAllyEnemyTowers = npcAlly:GetNearbyTowers( 888, true )
				if #nNearbyAllyEnemyTowers == 0
				then
					hEffectTarget = npcAlly
					sCastMotive = '帮助队友隐身'
					return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--战鼓
	X.ConsiderItemDesire["item_ancient_janggo"] = function( hItem )
		local bot = state.bot
		local botTarget = state.botTarget

		if ( hItem:GetCurrentCharges() <= 0 and hItem:GetName() == "item_ancient_janggo" )
		then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 680
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )

		if bot:HasModifier('modifier_nyx_assassin_vendetta')
		then
			return BOT_ACTION_DESIRE_NONE
		end

		if J.IsGoingOnSomeone( bot )
		then
			if J.IsValidHero( botTarget )
				and J.CanCastOnMagicImmune( botTarget )
				and J.IsInRange( bot, botTarget, nCastRange )
			then
				hEffectTarget = botTarget
				sCastMotive = "进攻:"..J.Chat.GetNormName( hEffectTarget )
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--宽容之鞋
	X.ConsiderItemDesire["item_boots_of_bearing"] = function( hItem )

		return X.ConsiderItemDesire["item_ancient_janggo"]( hItem )

	end

	--秘法
	X.ConsiderItemDesire["item_arcane_boots"] = function( hItem )
		local bot = state.bot

		if bot:DistanceFromFountain() < 800 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 1200
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		local hNearbyAllyList = J.GetAllyList( bot, nCastRange )

		if #hNearbyAllyList >= 2
			and bot:GetHealth() <= 120
			and bot:WasRecentlyDamagedByAnyHero( 3.0 )
		then
			sCastMotive = '死前为队友用'
			return BOT_ACTION_DESIRE_HIGH, hNearbyAllyList[2], sCastType, sCastMotive
		end

		local nNeedMPCount = 0
		for _, npcAlly in pairs( hNearbyAllyList )
		do
			if npcAlly ~= nil and npcAlly:IsAlive()
				and npcAlly:GetMaxMana()- npcAlly:GetMana() > 180
			then
				nNeedMPCount = nNeedMPCount + 1
			end

			if nNeedMPCount >= 2
			then
				sCastMotive = '团队回蓝'
				return BOT_ACTION_DESIRE_HIGH, hNearbyAllyList[2], sCastType, sCastMotive
			end
		end

		if bot:GetMana() / bot:GetMaxMana() < 0.58
		then
			sCastMotive = '自己补蓝'
			return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
		end


		return BOT_ACTION_DESIRE_NONE

	end

	--相位
	X.ConsiderItemDesire["item_phase_boots"] = function( hItem )
		local bot = state.bot

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		if J.IsRunning( bot )
		then
			hEffectTarget = bot
			sCastMotive = '跑起来'
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--假腿
	X.ConsiderItemDesire["item_power_treads"] = function( hItem )
		local bot = state.bot
		local nMode = state.nMode

		if state.bDeafaultItemHero then return 0 end

		local nCastRange = 1000
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )


		local nPtStat = hItem:GetPowerTreadsStat()
		if nPtStat == ATTRIBUTE_INTELLECT
		then
			nPtStat = ATTRIBUTE_AGILITY
		elseif nPtStat == ATTRIBUTE_AGILITY
		then
			nPtStat = ATTRIBUTE_INTELLECT
		end

		if ( bot:HasModifier( "modifier_flask_healing" )
			 or bot:HasModifier( "modifier_clarity_potion" )
			 or bot:HasModifier( "modifier_item_urn_heal" )
			 or bot:HasModifier( "modifier_item_spirit_vessel_heal" )
			 or bot:HasModifier( "modifier_bottle_regeneration" ) )
			and nMode ~= BOT_MODE_ATTACK
			and nMode ~= BOT_MODE_RETREAT
		then
			if nPtStat ~= ATTRIBUTE_AGILITY
			then
				--切换敏捷腿回复
				state.lastSwitchPtTime = DotaTime()
				if nPtStat == ATTRIBUTE_STRENGTH
				then
					sCastMotive = '力量腿切敏捷回复'
					return BOT_ACTION_DESIRE_HIGH, bot, 'twice', sCastMotive
				else
					sCastMotive = '智力腿切敏捷回复'
					return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
				end

			end
		elseif ( nMode == BOT_MODE_RETREAT and bot:GetActiveModeDesire() > BOT_MODE_DESIRE_MODERATE )
				or nMode == BOT_MODE_EVASIVE_MANEUVERS
				or ( J.IsNotAttackProjectileIncoming( bot, 1200 ) )
				or ( bot:HasModifier( "modifier_sniper_assassinate" ) )
				or ( bot:GetHealth() / bot:GetMaxHealth() < 0.2 )
				or ( nPtStat == ATTRIBUTE_STRENGTH and bot:GetHealth() / bot:GetMaxHealth() < 0.3 )
				or ( nMode ~= BOT_MODE_LANING and bot:GetLevel() <= 10 and J.IsEnemyFacingUnit( bot, 800, 20 ) )
			then
				if nPtStat ~= ATTRIBUTE_STRENGTH
				then
					--切换力量腿吃伤害
					state.lastSwitchPtTime = DotaTime()
					if nPtStat == ATTRIBUTE_AGILITY
					then
						sCastMotive = '敏捷腿切换力量吃伤害'
						return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
					else
						sCastMotive = '智力腿切换力量吃伤害'
						return BOT_ACTION_DESIRE_HIGH, bot, 'twice', sCastMotive
					end

				end
		elseif nMode == BOT_MODE_ATTACK
				or nMode == BOT_MODE_TEAM_ROAM
			then
				if J.ShouldSwitchPTStat( bot, hItem )
					and state.lastSwitchPtTime < DotaTime() - 0.2
				then
					--切换主属性腿攻击
					sCastMotive = '切换主属性腿攻击'
					return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
				end
		elseif J.ShouldSwitchPTStat( bot, hItem )
				and state.lastSwitchPtTime < DotaTime() - 0.2
			then
				--默认为主属性腿
				sCastMotive = '默认为主属性腿'
				return BOT_ACTION_DESIRE_HIGH, bot, sCastType, sCastMotive
		end


		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_quelling_blade"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local nCastRange = 450 + aetherRange
		local sCastType = 'tree'
		local hEffectTarget = nil
		local sCastMotive = nil
		local nInRangeEnmyList = J.GetNearbyHeroes(bot, nCastRange, true, BOT_MODE_NONE )
		
		-- 解开先知的树框
		if bot:HasModifier('modifier_furion_sprout_damage') then
			local nearbyTrees = bot:GetNearbyTrees( 280 )
			if nearbyTrees ~= nil and #nearbyTrees >= 8
				and IsLocationVisible( GetTreeLocation( nearbyTrees[1] ) )
			then
				hEffectTarget = nearbyTrees[1]
				sCastMotive = '吃先知的树'
				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		if DotaTime() < 0 and not state.thereBeMonkey
		then
			for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
			do
				if GetSelectedHeroName( id ) == 'npc_dota_hero_monkey_king'
				then
					state.thereBeMonkey = true
				end
			end
		end

		if state.thereBeMonkey
		then
			local theMonkeyKing = nil
			for _, enemy in pairs( hNearbyEnemyHeroList )
			do
				if enemy:IsAlive()
					and enemy:GetUnitName() == "npc_dota_hero_monkey_king"
				then
					theMonkeyKing = enemy
					break
				end
			end

			if theMonkeyKing ~= nil
				and J.IsInRange( bot, theMonkeyKing, nCastRange )
			then
				local nTrees = bot:GetNearbyTrees( nCastRange )
				for _, tree in pairs( nTrees )
				do
					local treeLoc = GetTreeLocation( tree )
					if GetUnitToLocationDistance( theMonkeyKing, treeLoc ) < 30
					then
						sCastMotive = '砍大圣的树'
						return BOT_ACTION_DESIRE_HIGH, tree, sCastType, sCastMotive
					end
				end
			end
		end

		--开视野
		if DotaTime() > state.lastQuellingBladeUseTime + 0.8
			and ( J.IsGoingOnSomeone( bot ) or J.IsFarming( bot ) or J.IsRetreating( bot ) )
		then
			state.lastQuellingBladeUseTime = DotaTime()

			local nBladeRange = 350
			local nTrees = bot:GetNearbyTrees( nBladeRange )
			local nTreeCount = #nTrees
			if nTreeCount >= 1
			then
				for treeID = 1, nTreeCount
				do
					local tree = nTrees[treeID]
					if bot:IsFacingLocation( GetTreeLocation( tree ), 7 )
					then
						sCastMotive = '开视野'
						return BOT_ACTION_DESIRE_HIGH, tree, sCastType, sCastMotive
					end
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--狂战
	X.ConsiderItemDesire["item_bfury"] = function( hItem )

		return X.ConsiderItemDesire["item_quelling_blade"]( hItem )

	end

	--item_soul_ring
	X.ConsiderItemDesire["item_soul_ring"] = function(item)
		local bot = state.bot

		local sCastType = 'none'
		local hEffectTarget = bot
		local sCastMotive = nil
		local aMode = bot:GetActiveMode()

		local currMana = bot:GetMana() / bot:GetMaxMana()
		local currHealth = bot:OriginalGetHealth() / bot:OriginalGetMaxHealth()

		if (aMode == BOT_MODE_FARM or aMode == BOT_MODE_LANING)
		and currHealth > 0.5 and currMana < 0.5
		then
			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE
	end

	-- 7.42: Caduceus (Force Staff + Phylactery)
	X.ConsiderItemDesire["item_caduceus"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange

		if bot:GetMana() < hItem:GetManaCost() then return BOT_ACTION_DESIRE_NONE end

		local d, t, st, m = X.ConsiderItemDesire["item_force_staff"]( hItem )
		if d > 0 then
			return d, t, st, m
		end

		-- Enemy-targeted Empower Spell + Push has 850 base cast range in 7.42
		local nEnemyCastRange = 850 + aetherRange
		local nInRangeEnmyList = J.GetNearbyHeroes( bot, nEnemyCastRange, true, BOT_MODE_NONE )
		local hAllyList = J.GetAlliesNearLoc( bot:GetLocation(), 900 )

		for _, npcEnemy in pairs( nInRangeEnmyList )
		do
			if J.IsValidHero( npcEnemy )
				and not J.IsSuspiciousIllusion( npcEnemy )
				and J.CanCastOnNonMagicImmune( npcEnemy )
				and X.IsWithoutSpellShield( npcEnemy )
			then
				if J.CanKillTarget( npcEnemy, 175, DAMAGE_TYPE_MAGICAL )
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'unit', 'Caduceus斩杀:'..J.Chat.GetNormName( npcEnemy )
				end

				if J.IsGoingOnSomeone( bot )
					and #hAllyList >= 1
					and npcEnemy:IsFacingLocation( J.GetCenterOfUnits( hAllyList ), 40 )
					and GetUnitToLocationDistance( npcEnemy, bot:GetLocation() ) > 350
				then
					return BOT_ACTION_DESIRE_HIGH, npcEnemy, 'unit', 'Caduceus拉回:'..J.Chat.GetNormName( npcEnemy )
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE

	end

	--克雷拉斯权杖 (Crellas's Crozier - self-cast ghost form)
	X.ConsiderItemDesire["item_crellas_crozier"] = function( hItem )
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local nCastRange = 800
		local sCastType = 'none'
		local hEffectTarget = nil
		local sCastMotive = nil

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

	-- 7.42: Skypiercer (Heaven's Halberd + Sange + Talisman)
	X.ConsiderItemDesire["item_skypiercer"] = function( hItem )

		return X.ConsiderItemDesire["item_heavens_halberd"]( hItem )

	end

	--精华蒸馏器
	X.ConsiderItemDesire["item_essence_distiller"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList
		local botTarget = state.botTarget

		if hItem:GetCurrentCharges() == 0 then return BOT_ACTION_DESIRE_NONE end

		local nCastRange = 850 + aetherRange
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
					and not botTarget:HasModifier( "modifier_item_essence_distiller_damage" )
					and not botTarget:HasModifier( "modifier_arc_warden_tempest_double" )
					and ( J.GetHP( botTarget ) < 0.95 or J.IsInRange( bot, botTarget, 700 ) ))
				or botTarget:HasModifier( "modifier_invoker_cold_snap_freeze" )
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
					and not npcAlly:HasModifier( "modifier_item_essence_distiller_heal" )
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

	-- 7.42: Bloodslinger (upgrade of Blood Grenade: 1200 range, 0 health cost, 30s CD)
	X.ConsiderItemDesire["item_bloodslinger"] = function( hItem )
		local bot = state.bot
		local aetherRange = state.aetherRange
		local botTarget = state.botTarget
		local nCastRange = 1200 + aetherRange
		local nRadius = 300
		local nEnemyHeroes = J.GetNearbyHeroes( bot, nCastRange, true, BOT_MODE_NONE )
		local totalDmg = 50 + ( 15 * 5 )

		for _, enemyHero in pairs( nEnemyHeroes )
		do
			if J.IsValidHero( enemyHero )
				and J.CanCastOnNonMagicImmune( enemyHero )
				and not J.IsSuspiciousIllusion( enemyHero )
				and J.CanKillTarget( enemyHero, totalDmg, DAMAGE_TYPE_MAGICAL )
			then
				local nInRangeEnemy = J.GetEnemiesNearLoc( enemyHero:GetLocation(), nRadius )
				if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
				then
					return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits( nInRangeEnemy ), 'ground', 'Bloodslinger斩杀'
				end
				return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'ground', 'Bloodslinger斩杀'
			end
		end

		if J.IsGoingOnSomeone( bot )
		then
			for _, enemyHero in pairs( nEnemyHeroes )
			do
				if J.IsValidHero( enemyHero )
					and J.CanCastOnNonMagicImmune( enemyHero )
					and not J.IsSuspiciousIllusion( enemyHero )
					and ( enemyHero == botTarget or J.IsChasingTarget( bot, enemyHero ) )
				then
					local nInRangeEnemy = J.GetEnemiesNearLoc( enemyHero:GetLocation(), nRadius )
					if nInRangeEnemy ~= nil and #nInRangeEnemy >= 1
					then
						return BOT_ACTION_DESIRE_HIGH, J.GetCenterOfUnits( nInRangeEnemy ), 'ground', 'Bloodslinger追击'
					end
					return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'ground', 'Bloodslinger追击'
				end
			end
		end

		if J.IsRetreating( bot )
		then
			for _, enemyHero in pairs( nEnemyHeroes )
			do
				if J.IsValidHero( enemyHero )
					and J.CanCastOnNonMagicImmune( enemyHero )
					and not J.IsSuspiciousIllusion( enemyHero )
					and J.IsInRange( bot, enemyHero, 700 )
				then
					return BOT_ACTION_DESIRE_HIGH, enemyHero:GetLocation(), 'ground', 'Bloodslinger撤退减速'
				end
			end
		end

		return BOT_ACTION_DESIRE_NONE
	end

	--新物品 (placeholder)
	X.ConsiderItemDesire["item_new"] = function( hItem )

		return BOT_ACTION_DESIRE_NONE

	end
end

return M
