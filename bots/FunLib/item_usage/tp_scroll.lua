-- Town Portal Scroll helpers and item_tpscroll handler.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )

local M = {}

function M.Register( X, state )
	function X.GetLaningTPLocation( bot, nMinTPDistance, botLocation )
		local team = state.team

		-- overridding for mid only modes
		if GetGameMode() == GAMEMODE_1V1MID or GetGameMode() == GAMEMODE_MO then
			return nil, false
		end

		local laneToTP
		local tp = false
		local position = J.GetPosition(bot)

		if team == TEAM_RADIANT then
			if position == 1 then
				laneToTP = LANE_BOT
			elseif position == 2 then
				laneToTP = LANE_MID
			elseif position == 3 or position == 4 then
				laneToTP = LANE_TOP
			elseif position == 5 then
				laneToTP = LANE_BOT
			end
		elseif team == TEAM_DIRE then
			if position == 1 then
				laneToTP = LANE_TOP
			elseif position == 2 then
				laneToTP = LANE_MID
			elseif position == 3 or position == 4 then
				laneToTP = LANE_BOT
			elseif position == 5 then
				laneToTP = LANE_TOP
			end
		end

		local botAmount = GetAmountAlongLane(laneToTP, botLocation)
		local laneFront = GetLaneFrontAmount(team, laneToTP, false)
		if botAmount.distance > nMinTPDistance
		or botAmount.amount < laneFront / 5
		then
			tp = true
		end

		return GetLaneFrontLocation(team, laneToTP, 100), tp
	end

	function X.GetDefendTPLocation( nLane )
		local team = state.team

		return GetLaneFrontLocation( team, nLane, -950 )

	end

	function X.GetPushTPLocation( nLane )
		local team = state.team

		local laneFront = GetLaneFrontLocation( team, nLane, 0 )
		local bestTpLoc = J.GetNearbyLocationToTp( laneFront )
		if J.GetLocationToLocationDistance( laneFront, bestTpLoc ) < 2000
		then
			return bestTpLoc
		end

	end


	function X.CanJuke()
		local bot = state.bot
		local hNearbyEnemyHeroList = state.hNearbyEnemyHeroList

		local allyTowers = bot:GetNearbyTowers( 350, false )

		if allyTowers[1] ~= nil
			and allyTowers[1]:DistanceFromFountain() > bot:DistanceFromFountain() + 100
			and J.GetEnemyCount( bot, 700 ) == 0
		then return true end

		if J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') > 3.0
			or J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 3.0
		then return true end

		local enemyPids = GetTeamPlayers( GetOpposingTeam() )

		local heroHG = GetHeightLevel( bot:GetLocation() )
		for i = 1, #enemyPids
		do
			local info = GetHeroLastSeenInfo( enemyPids[i] )
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil
					and dInfo.time_since_seen < 2.0
				then
					if GetUnitToLocationDistance( bot, dInfo.location ) < 1300
						and GetHeightLevel( dInfo.location ) < heroHG
					then
						return false
					end

					if GetUnitToLocationDistance( bot, dInfo.location ) < 600
					then
						local hNearbyEnemyHeroList = J.GetNearbyHeroes(bot, 600, true, BOT_MODE_NONE )
						if #hNearbyEnemyHeroList == 0
						then
							return false
						end
					end
				end
			end
		end

		local totalDamage = 0
		local nEnemies = J.GetNearbyHeroes(bot, 1200, true, BOT_MODE_NONE )
		for _, enemy in pairs( nEnemies )
		do
			local enemyDamage = enemy:GetEstimatedDamageToTarget( true, bot, 4.0, DAMAGE_TYPE_ALL )
			totalDamage = totalDamage + enemyDamage
			if bot:OriginalGetHealth() <= totalDamage
			then
				return false
			end
		end

		return true

	end


	function X.GetNumHeroWithinRange( nRange )
		local bot = state.bot

		local enemyPids = GetTeamPlayers( GetOpposingTeam() )

		local cHeroes = 0
		for i = 1, #enemyPids
		do
			local info = GetHeroLastSeenInfo( enemyPids[i] )
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil and dInfo.time_since_seen < 2.0
					and GetUnitToLocationDistance( bot, dInfo.location ) < nRange
				then
					cHeroes = cHeroes + 1
				end
			end
		end

		return cHeroes

	end


	function X.IsFarmingAlways( bot )
		local botName = state.botName
		local team = state.team

		local nTarget = bot:GetAttackTarget()
		if J.IsValid( nTarget )
			and nTarget:GetTeam() == TEAM_NEUTRAL
			and not J.IsRoshan( nTarget )
			and not J.IsKeyWordUnit( "warlock", nTarget )
			and X.GetNumEnemyNearby( GetAncient( team ) ) >= 2
		then
			return true
		end

		local nNearAllyList = J.GetNearbyHeroes(bot, 800, false, BOT_MODE_NONE )
		if J.IsValid( nTarget )
			and nTarget:IsAncientCreep()
			and not J.IsRoshan( nTarget )
			and not J.IsKeyWordUnit( "warlock", nTarget )
			and bot:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT
			and botName ~= 'npc_dota_hero_ogre_magi'
			and #nNearAllyList < 2
		then
			return true
		end

		if X.GetNumEnemyNearby( GetAncient( team ) ) >= 4
			and bot:DistanceFromFountain() >= 4800
			and #nNearAllyList < 2
		then
			return true
		end

		return false
	end

	function X.IsBaseTowerDestroyed()
		local bot = state.bot
		local team = state.team

		for i = 9, 10, 1
		do
			local tower = GetTower( team, i )
			if tower == nil
				or tower:GetHealth() / tower:GetMaxHealth() < 0.99
			then
				return true
			end
		end

		return false

	end

	-- Pre-landing secondary safety gate for ANY active teleport (TP scroll / Boots of Travel):
	-- Runs every frame while channeling; cancels teleport via Action_ClearActions(true) if the landing zone
	-- has turned into an isolated suicide trap right before arrival (never cancels safe Fountain escapes!).
	function X.ConsiderCancelDangerousTP( bot )
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
		local isTpChan = bot:HasModifier( 'modifier_teleporting' )
		local activeAb = bot.GetCurrentActiveAbility and bot:GetCurrentActiveAbility() or nil
		if not isTpChan and bot:IsChanneling() and activeAb ~= nil and not activeAb:IsNull() then
			local abName = activeAb:GetName()
			if abName == 'item_tpscroll' or abName == 'item_travel_boots' or abName == 'item_travel_boots_2' then
				isTpChan = true
			end
		end
		if not isTpChan then return false end

		local myPid = bot:GetPlayerID()
		local myTeam = bot:GetTeam()
		local enemyTeam = GetOpposingTeam()
		local myTp = nil
		local allTps = GetIncomingTeleports() or {}
		for _, tp in ipairs( allTps ) do
			if tp ~= nil and tp.playerid == myPid and tp.location ~= nil then
				myTp = tp
				break
			end
		end
		if myTp == nil then return false end

		local tpLoc = myTp.location
		local ftn = J.GetTeamFountain()
		if ftn ~= nil and J.GetDistance( tpLoc, ftn ) <= 1800 then
			return false
		end

		local rem = myTp.time_remaining
		if rem == nil then rem = myTp.time end
		if rem ~= nil and ( rem > 1.85 or rem < 0.10 ) then
			return false
		end

		-- Live enemy & ally counts around actual TP landing location (excluding fleeing/retreating allies!)
		local enAtDest = #J.GetLastSeenEnemiesNearLoc( tpLoc, 1800 )
		local alAtDest = 0
		for _, al in ipairs( J.GetAlliesNearLoc( tpLoc, 1600 ) or {} ) do
			if al ~= bot and J.IsValidHero( al ) and not al:IsIllusion()
			and J.GetHP( al ) >= 0.30 and not J.IsRetreating( al ) then
				alAtDest = alAtDest + 1
			end
		end
		for _, tp in ipairs( allTps ) do
			if tp ~= nil and tp.playerid ~= nil and tp.playerid ~= myPid and tp.location ~= nil then
				local tpTeam = GetTeamForPlayer( tp.playerid )
				if tpTeam == myTeam and J.GetDistance( tp.location, tpLoc ) <= 1500 then
					alAtDest = alAtDest + 1
				elseif tpTeam == enemyTeam and J.GetDistance( tp.location, tpLoc ) <= 1500 then
					enAtDest = enAtDest + 1
				end
			end
		end

		local ourAnc = GetAncient( myTeam )
		local nearAncient = ( ourAnc ~= nil and not ourAnc:IsNull() and J.GetDistance( tpLoc, ourAnc:GetLocation() ) <= 2600 )
		local recentSacrifice = ( J.GetPosition( bot ) <= 2 and J.GetHP( bot ) >= 0.58
			and Strategy.HadRecentAllyDeathNear ~= nil
			and Strategy.HadRecentAllyDeathNear( tpLoc, 2200, 7.0 )
			and alAtDest >= 1 )

		-- 1) Isolated arrival into overwhelming enemy numbers (e.g., 1v3/1v4/1v5 or 2v5 suicide landing)
		--    Allow a full-HP Pos 1/2 core to finish landing into a post-sacrifice cleanup ONLY if >=1 ally is still fighting!
		if not nearAncient and not recentSacrifice and enAtDest >= 3 and ( alAtDest + 1 ) <= ( enAtDest - 2 ) then
			bot:Action_ClearActions( true )
			return true
		end
		-- 2) Solo arrival straight into 2+ waiting enemies with zero living allies on site (never land 1v3/1v4 on outer graveyard!)
		if not nearAncient and alAtDest == 0 and ( enAtDest >= 3 or ( enAtDest >= 2 and J.GetHP( bot ) < 0.68 ) ) then
			bot:Action_ClearActions( true )
			return true
		end
		-- 3) Landing right onto an outer T1/T2 tower that is about to fall while locally outnumbered
		if not nearAncient and enAtDest >= 2 and ( alAtDest + 1 ) < enAtDest then
			for _, sl in ipairs( { TOWER_TOP_1, TOWER_MID_1, TOWER_BOT_1, TOWER_TOP_2, TOWER_MID_2, TOWER_BOT_2 } ) do
				local tw = GetTower( myTeam, sl )
				if tw ~= nil and not tw:IsNull() and tw:IsAlive() and J.GetDistance( tpLoc, tw:GetLocation() ) <= 750 then
					local twHp = tw:GetHealth() / math.max( 1, tw:GetMaxHealth() )
					if twHp < 0.22 or ( Strategy.IsTowerUndefendable and Strategy.IsTowerUndefendable( tw ) ) then
						bot:Action_ClearActions( true )
						return true
					end
				end
			end
		end
		-- 4) Landing directly inside an active directional line or circular AoE hazard without numbers advantage
		local inHazard = ( Strategy.IsLocationInHazard and Strategy.IsLocationInHazard( tpLoc, bot:IsMagicImmune() ) )
			or ( Strategy.IsLocationInLineHazard and Strategy.IsLocationInLineHazard( tpLoc, bot:IsMagicImmune() ) )
		if not nearAncient and inHazard
		and ( alAtDest + 1 ) <= enAtDest and enAtDest >= 1 then
			bot:Action_ClearActions( true )
			return true
		end

		return false
	end

	--TP
	if state.bot.useProphetTP == nil then state.bot.useProphetTP = false end
	if state.bot.ProphetTPLocation == nil then state.bot.ProphetTPLocation = state.bot:GetLocation() end

	local function EvalTpScrollDesire( hItem )
		local bot = state.bot
		local botName = state.botName
		local team = state.team
		local botTarget = state.botTarget
		local nMode = state.nMode

		if nMode == BOT_MODE_RUNE
			or ( bot:IsRooted() )
			or ( bot:HasModifier( "modifier_item_armlet_unholy_strength" ) )
			or ( bot:HasModifier( "modifier_kunkka_x_marks_the_spot" ) )
			or ( bot:HasModifier( "modifier_teleporting" ) )
			or ( bot:HasModifier( "modifier_sniper_assassinate" ) )
			or ( bot:HasModifier( "modifier_viper_nethertoxin" ) )
			or ( bot:HasModifier( "modifier_oracle_false_promise_timer" ) and J.GetModifierTime( bot, "modifier_oracle_false_promise_timer" ) <= 3.2 )
			or ( bot:HasModifier( "modifier_jakiro_macropyre_burn" ) and J.GetModifierTime( bot, "modifier_jakiro_macropyre_burn" ) >= 1.4 )
			or ( bot:HasModifier( "modifier_arc_warden_tempest_double" ) and bot:GetRemainingLifespan() < 3.3 )
			or (J.IsDoingRoshan(bot) and GetUnitToLocationDistance(bot, J.GetCurrentRoshanLocation()) <= 2800)
		then return BOT_ACTION_DESIRE_NONE end

		if bot:GetHealth() < 240
		then
			local nProDamage = J.GetAttackProjectileDamageByRange( bot, 1600 ) * 2
			if bot:GetHealth() < bot:GetActualIncomingDamage( nProDamage, DAMAGE_TYPE_PHYSICAL )
			then return BOT_ACTION_DESIRE_NONE end
		end

		if bot:HasModifier('modifier_spirit_breaker_charge_of_darkness')
		or bot.healInBase
		then
			return BOT_ACTION_DESIRE_NONE
		end

		local tpLoc = nil
		local sCastType = 'ground'
		local hEffectTarget = nil
		local sCastMotive = nil

		local nMinTPDistance = 5500
		local nMode = bot:GetActiveMode()
		local nModeDesire = bot:GetActiveModeDesire()
		local botLocation = bot:GetLocation()
		local botHP = J.GetHP( bot )
		local botMP = J.GetMP( bot )
		local nEnemyCount = X.GetNumHeroWithinRange( 1600 )
		local nAllyCount = J.GetAllyCount( bot, 1600 )
		local itemFlask = J.IsItemAvailable( "item_flask" )

		if bot:GetLevel() > 12 and bot:DistanceFromFountain() < 600 then nMinTPDistance = nMinTPDistance + 600 end

		-- Laning-phase return-to-lane TP from fountain for ALL Pos 1-5 (especially post-respawn free TP!)
		if nMode == BOT_MODE_LANING and J.IsInLaningPhase()
			and DotaTime() >= 60
			and bot:DistanceFromFountain() < 1200
			and botHP > 0.85 and botMP > 0.70
			and nEnemyCount == 0
		then
			local posL = J.GetPosition(bot)
			local assignedL = bot:GetAssignedLane()
			local laneFrontL = GetLaneFrontLocation(team, assignedL, 0)
			if laneFrontL ~= nil then
				local distFront = GetUnitToLocationDistance(bot, laneFrontL)
				local minDistL = (posL == 2) and 3800 or 4400
				if distFront > minDistL then
					local tpPtL = J.GetNearbyLocationToTp(laneFrontL)
					if tpPtL ~= nil and GetUnitToLocationDistance(bot, tpPtL) > 2200
						and J.GetLocationToLocationDistance(tpPtL, laneFrontL) + 1800 < distFront
					then
						return BOT_ACTION_DESIRE_HIGH, tpPtL, sCastType, '对线期TP回线'
					end
				end
			end
		end

		local hgMarchThreat = Strategy.GetEnemyGroupedPushThreat and Strategy.GetEnemyGroupedPushThreat() or nil
		local bEnemyMarchingOnHG = (hgMarchThreat ~= nil and hgMarchThreat.active and (hgMarchThreat.tier or 1) >= 3)
		local bEnemyHasAegis = (Strategy.DoesEnemyTeamHaveAegis ~= nil and Strategy.DoesEnemyTeamHaveAegis())
		local bEnemyGroupedT2Plus = (hgMarchThreat ~= nil and hgMarchThreat.active and (((hgMarchThreat.tier or 1) >= 2 and not hgMarchThreat.canBeatStraight) or bEnemyHasAegis or (hgMarchThreat.attackerCount or 0) >= 4))
		local ourAncTp = GetAncient( team )
		local bBaseUnderAttack = (J.Utils.CountEnemyHeroesOnHighGround( team ) >= 1)
			or (ourAncTp ~= nil and not ourAncTp:IsNull() and J.Utils.CountEnemyHeroesNear( ourAncTp:GetLocation(), 2600 ) >= 1)
			or Strategy.IsAssignedDefender( bot )

		local bInFountainPostLane = (not J.IsInLaningPhase()) and (bot:DistanceFromFountain() < 1200)
		if nMode == BOT_MODE_LANING and not J.IsInLaningPhase()
			and not bEnemyMarchingOnHG
			and not bEnemyGroupedT2Plus
			and not bBaseUnderAttack
			and nEnemyCount == 0
		then
			local shouldTp
			hEffectTarget, shouldTp = X.GetLaningTPLocation(bot, nMinTPDistance, botLocation)
			-- Preserve 80s Fountain TP post-laning when destination is <6800u away (walk to our own T2 and keep TP for fights!)
			if shouldTp and bInFountainPostLane and hEffectTarget ~= nil and GetUnitToLocationDistance(bot, hEffectTarget) < 6800 then
				shouldTp = false
			end
			sCastMotive = '出去发育'
			if shouldTp
			then
				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		-- Go complete items: NEVER burn an 80s TP scroll back to Fountain at healthy HP while Courier is alive!
		local hCourStash = GetCourier ~= nil and GetCourier(0) or nil
		local bCourierAlive = (hCourStash ~= nil and not hCourStash:IsNull() and GetCourierState ~= nil and GetCourierState(hCourStash) ~= COURIER_STATE_DEAD)
		if (not bCourierAlive or botHP < 0.35)
		and X.IsInvFull(bot) and X.GetNumStashItem(bot) >= 1
		and (X.IsThereRecipeInStash(bot) or (bot:GetStashValue() >= 1000 and bot:GetGold() > 1100))
		and not J.IsDoingRoshan(bot) and not J.IsDoingTormentor(bot)
		and bot:GetActiveMode() ~= BOT_MODE_PUSH_TOWER_TOP
		and bot:GetActiveMode() ~= BOT_MODE_PUSH_TOWER_MID
		and bot:GetActiveMode() ~= BOT_MODE_PUSH_TOWER_BOT
		and bot:GetActiveMode() ~= BOT_MODE_ATTACK
		and not J.IsInTeamFight(bot, 1000)
		and nEnemyCount == 0
		then
			hEffectTarget = J.GetTeamFountain()
			sCastMotive = '撤退:1'

			if botName == 'npc_dota_hero_furion'
			then
				local Teleportation = bot:GetAbilityByName('furion_teleportation')
				if Teleportation:IsTrained()
				and Teleportation:IsFullyCastable()
				then
					bot.useProphetTP = true
					bot.ProphetTPLocation = hEffectTarget
					return BOT_ACTION_DESIRE_NONE
				end
			end

			return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
		end

		-- Roshan: only TP when TP genuinely beats walking straight to Roshan by >=6.0s (7.5s post-HG)!
		-- After breaking a lane of High Ground, walking directly from enemy base to Roshan is often faster
		-- than TPing back to our own tower + marching, AND saves 80s TP cooldown + gather delay.
		if J.IsDoingRoshan(bot)
		and nEnemyCount == 0
		and not J.IsRoshanCloseToChangingSides()
		then
			local roshDec = Strategy.EvaluateRoshanDecision(bot)
			if roshDec ~= nil and roshDec.active and not roshDec.needHeal then
				local roshLoc = roshDec.roshanLoc or J.GetCurrentRoshanLocation()
				local destLoc = (roshDec.phase == "gather" and roshDec.stagingLoc) or roshLoc
				local targetLoc = J.GetNearbyLocationToTp(destLoc)
				local enAtRoshTp = targetLoc ~= nil and #J.GetLastSeenEnemiesNearLoc(targetLoc, 1800) or 0
				local alAtRoshTp = targetLoc ~= nil and #J.GetAlliesNearLoc(targetLoc, 1600) or 0
				if targetLoc ~= nil and enAtRoshTp > 0 and alAtRoshTp < enAtRoshTp then
					local saferRoshDest = J.VectorTowards(destLoc, J.GetTeamFountain(), 2400)
					targetLoc = J.GetNearbyLocationToTp(saferRoshDest)
					enAtRoshTp = targetLoc ~= nil and #J.GetLastSeenEnemiesNearLoc(targetLoc, 1800) or 99
					alAtRoshTp = targetLoc ~= nil and #J.GetAlliesNearLoc(targetLoc, 1600) or 0
				end
				if targetLoc ~= nil and (enAtRoshTp == 0 or alAtRoshTp >= enAtRoshTp) then
				local tpLocDist = GetUnitToLocationDistance(bot, targetLoc)
				local destDist = GetUnitToLocationDistance(bot, destLoc)
				local tpToDestDist = J.GetLocationToLocationDistance(targetLoc, destLoc)
				local distToRosh = GetUnitToLocationDistance(bot, roshLoc)
				local tpToRoshDist = J.GetLocationToLocationDistance(targetLoc, roshLoc)

				local ms = math.max(300, bot:GetCurrentMovementSpeed() or 360)
				local directWalkSec = distToRosh / ms
				local tpTotalSec = 3.5 + (tpToRoshDist / ms) -- 3.0s channel + cast/multi-TP margin
				local minTimeSavedSec = (roshDec.reason == "rosh_post_hg") and 7.5 or 6.0

				local roshCommitted = Strategy.IsRoshanCommitted()
				local minDist = roshCommitted and 4500 or 8000

				if tpLocDist > (roshCommitted and 2200 or 8000)
				and destDist > minDist
				and tpToDestDist + 1800 < destDist
				and (directWalkSec - tpTotalSec) >= minTimeSavedSec
				then
					if botName == 'npc_dota_hero_furion'
					then
						local Teleportation = bot:GetAbilityByName('furion_teleportation')
						if Teleportation:IsTrained()
						and Teleportation:IsFullyCastable()
						then
							bot.useProphetTP = true
							bot.ProphetTPLocation = targetLoc
							return BOT_ACTION_DESIRE_NONE
						end
					end

					return BOT_ACTION_DESIRE_HIGH, targetLoc, 'ground', 'tp_roshan'
				end
				end
			end
		end

		-- Immediate TP extraction after killing an enemy-half Tormentor so enemies cannot trap the corner exit!
		if nEnemyCount == 0
		and Strategy.ShouldTPExtractAfterEnemyTormentor ~= nil
		and Strategy.ShouldTPExtractAfterEnemyTormentor( bot )
		then
			local homeFtn = J.GetTeamFountain()
			if homeFtn ~= nil and GetUnitToLocationDistance( bot, homeFtn ) > 7500 then
				return BOT_ACTION_DESIRE_HIGH, homeFtn, sCastType, 'tormentor_extract'
			end
		end

		-- Tormentor (TP to nearest allied staging tower when far or right after respawning; skip while refilling HP/MP <50%!)
		if J.IsDoingTormentor(bot)
		and nEnemyCount == 0
		then
			local torDec = Strategy.EvaluateTormentorDecision(bot)
			if torDec ~= nil and torDec.active and not torDec.needHeal and torDec.phase ~= "pre_shove" then
				local destLoc = (torDec.phase == "gather" and torDec.stagingLoc) or torDec.tormentorLoc or J.GetTormentorLocation(team)
				local distToDest = GetUnitToLocationDistance(bot, destLoc)
				local minWalkDist = torDec.respawnedTP and 2400 or 3400
				if distToDest > minWalkDist then
					hEffectTarget = J.GetNearbyLocationToTp(destLoc)
					local distToTp = J.GetLocationToLocationDistance(bot:GetLocation(), hEffectTarget)
					local distTpToDest = J.GetLocationToLocationDistance(hEffectTarget, destLoc)
					local minSavings = torDec.respawnedTP and 700 or 1200
					sCastMotive = 'tormentor'
					if distToTp > 1800 and (distTpToDest + minSavings < distToDest)
					then
						if botName == 'npc_dota_hero_furion'
						then
							local Teleportation = bot:GetAbilityByName('furion_teleportation')
							if Teleportation:IsTrained()
							and Teleportation:IsFullyCastable()
							then
								bot.useProphetTP = true
								bot.ProphetTPLocation = hEffectTarget
								return BOT_ACTION_DESIRE_NONE
							end
						end
						return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
					end
				end
			end
		end

		--守塔 (TP directly behind the threatened allied tower — for T3/HG/Ancient, ALWAYS land cleanly INSIDE High Ground!)
		if J.IsDefending( bot )
			and ( nModeDesire >= 0.72 or Strategy.IsAssignedDefender( bot ) )
		then
			local nDefendLane, sLane = LANE_MID, 'tower_mid'
			local laneSlots = { TOWER_MID_1, TOWER_MID_2, TOWER_MID_3 }
			if nMode == BOT_MODE_DEFEND_TOWER_TOP then nDefendLane, sLane, laneSlots = LANE_TOP, 'tower_top', { TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3 } end
			if nMode == BOT_MODE_DEFEND_TOWER_BOT then nDefendLane, sLane, laneSlots = LANE_BOT, 'tower_bot', { TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3 } end

			local defAnchor, defTier = nil, 4
			for idx, sl in ipairs( laneSlots ) do
				local tw = GetTower( team, sl )
				local doomedOuter = (idx <= 2 and tw ~= nil and not tw:IsNull() and Strategy.IsTowerUndefendable ~= nil and Strategy.IsTowerUndefendable( tw ))
				if tw ~= nil and not tw:IsNull() and tw:IsAlive() and not doomedOuter then
					defAnchor = tw:GetLocation()
					defTier = idx
					break
				end
			end
			if defAnchor == nil then
				local ancD = GetAncient( team )
				defAnchor = ( ancD ~= nil and not ancD:IsNull() ) and ancD:GetLocation() or X.GetDefendTPLocation( nDefendLane )
			end

			local safeToChannelDefTp = ( nEnemyCount == 0 ) or ( defTier >= 3 and J.GetEnemyCount( bot, 950 ) == 0 )
			if safeToChannelDefTp and defAnchor ~= nil then
				local distToDef = GetUnitToLocationDistance( bot, defAnchor )
				local nDefEnemies = #J.GetLastSeenEnemiesNearLoc( defAnchor, 2000 )
				local minDefDist = ( defTier >= 3 or nDefEnemies >= 2 or Strategy.IsAssignedDefender( bot ) ) and 2200 or 2800
				if distToDef > minDefDist then
					local ftnLoc = J.GetTeamFountain()
					local pullBack = ( defTier >= 3 ) and 520 or 320
					local safeAnchor = J.VectorTowards( defAnchor, ftnLoc, pullBack )
					local bestDefTp = J.GetNearbyLocationToTp( safeAnchor )
					-- High-Ground interior safety: if enemies have ALREADY pushed onto T3's rear landing spot,
					-- TP directly inside our Ancient/T4 base interior so defenders never land mid-stun on the ramp!
					if defTier >= 3 and bestDefTp ~= nil and #J.GetLastSeenEnemiesNearLoc( bestDefTp, 850 ) >= 2 then
						local ancD = GetAncient( team )
						if ancD ~= nil and not ancD:IsNull() then
							local ancInterior = J.VectorTowards( ancD:GetLocation(), ftnLoc, 350 )
							bestDefTp = J.GetNearbyLocationToTp( ancInterior )
						end
					end
					local minSavings = ( defTier >= 3 ) and 900 or 1350
					if bestDefTp ~= nil
						and GetUnitToLocationDistance( bot, bestDefTp ) > 1800
						and J.GetLocationToLocationDistance( bestDefTp, defAnchor ) + minSavings < distToDef
					then
						tpLoc = bestDefTp
					end
				end
			end

			if tpLoc ~= nil then
				hEffectTarget = tpLoc
				sCastMotive = '前往守塔:'..sLane

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_ABSOLUTE, hEffectTarget, sCastType, sCastMotive
			end
		end


		--推塔 (普通TP仅用于已启动的团队推塔战役 `inCampPush`；非战役的普通带线跨图仅限飞鞋，避免把1/2号位每80秒TP去反边路打断刷钱锚点！)
		local hasBoTPush = J.IsItemAvailable( "item_travel_boots" ) or J.IsItemAvailable( "item_travel_boots_2" )
		local inCampPush = Strategy.ShouldJoinPushCampaign( bot )
		if J.IsPushing( bot )
			and ( inCampPush or hasBoTPush )
			and not bEnemyMarchingOnHG
			and not bEnemyGroupedT2Plus
			and not bBaseUnderAttack
			and nModeDesire >= BOT_MODE_DESIRE_MODERATE
			and nEnemyCount == 0
		then
			local nPushLane, sLane = LANE_MID, 'tower_mid'
			if nMode == BOT_MODE_PUSH_TOWER_TOP then nPushLane, sLane = LANE_TOP, 'tower_top' end
			if nMode == BOT_MODE_PUSH_TOWER_BOT then nPushLane, sLane = LANE_BOT, 'tower_bot' end

			local pushMinDist = inCampPush and 3600 or nMinTPDistance
			local botAmount = GetAmountAlongLane( nPushLane, botLocation )
			local laneFront = GetLaneFrontAmount( team, nPushLane, false )
			local laneFrontLocP = GetLaneFrontLocation( team, nPushLane, 0 )
			if botAmount.distance > pushMinDist
				or botAmount.amount < laneFront / 5
				or ( inCampPush and laneFrontLocP ~= nil and GetUnitToLocationDistance( bot, laneFrontLocP ) > 3800 )
			then
				tpLoc = X.GetPushTPLocation( nPushLane )
			end

			if tpLoc ~= nil
				and GetUnitToLocationDistance( bot, tpLoc ) > ( inCampPush and 2400 or ( nMinTPDistance - 600 ) )
			then
				local tpAmt = GetAmountAlongLane( nPushLane, tpLoc )
				-- Never TP backwards toward our own base when our front wave just died!
				if tpAmt ~= nil and botAmount ~= nil and tpAmt.amount <= botAmount.amount + 0.08 then
					tpLoc = nil
				elseif laneFrontLocP ~= nil and J.GetLocationToLocationDistance( tpLoc, laneFrontLocP ) + 1800 >= GetUnitToLocationDistance( bot, laneFrontLocP ) then
					tpLoc = nil
				elseif bInFountainPostLane and not inCampPush and GetUnitToLocationDistance( bot, tpLoc ) < 6800 then
					tpLoc = nil
				end
			end

			if tpLoc ~= nil
				and GetUnitToLocationDistance( bot, tpLoc ) > ( inCampPush and 2400 or ( nMinTPDistance - 600 ) )
			then
				hEffectTarget = tpLoc
				sCastMotive = '前往推塔:'..sLane

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		--保人
		if nMode == BOT_MODE_DEFEND_ALLY
			and nModeDesire >= BOT_MODE_DESIRE_MODERATE
			and J.Role.CanBeSupport( botName )
			and nEnemyCount == 0
		then
			local target = bot:GetTarget()
			if target ~= nil
				and target:IsHero()
				and GetUnitToUnitDistance( bot, target ) > nMinTPDistance
			then
				local bestTpLoc = J.GetNearbyLocationToTp( target:GetLocation() )
				if bestTpLoc ~= nil
					and GetUnitToLocationDistance( bot, bestTpLoc ) > nMinTPDistance - 800
				then
					tpLoc = bestTpLoc
				end
			end

			if tpLoc ~= nil
			then
				hEffectTarget = tpLoc
				sCastMotive = '支援队友:'..J.Chat.GetNormName( target )

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		-- Support team_roam invasion responses over long distances via TP
		if nMode == BOT_MODE_TEAM_ROAM
			and nModeDesire >= BOT_MODE_DESIRE_MODERATE
			and nEnemyCount == 0
			and bot.teamRoamTPLocation ~= nil
			and bot.teamRoamTPTime ~= nil
			and GameTime() - bot.teamRoamTPTime <= 5
		then
			local bestTpLoc = J.GetNearbyLocationToTp( bot.teamRoamTPLocation )
			if bestTpLoc ~= nil
				and GetUnitToLocationDistance( bot, bestTpLoc ) > nMinTPDistance
			then
				tpLoc = bestTpLoc
			end

			if tpLoc ~= nil
			then
				hEffectTarget = tpLoc
				sCastMotive = '支援入侵:团队游走TP'

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end


		--塔下保人



		--撤退
		if nMode == BOT_MODE_RETREAT
			and nModeDesire >= BOT_MODE_DESIRE_MODERATE
			and bot:GetLevel() >= 3
			and not bot:HasModifier( "modifier_arc_warden_tempest_double" )
		then

			local bLaningTowerSafe = J.IsInLaningPhase()
				and #(bot:GetNearbyTowers(750, false) or {}) > 0
				and J.GetEnemyCount(bot, 700) == 0
			local bHasLaneRecover = ((bot.GetCourierValue and (bot:GetCourierValue() or 0) > 0) or false)
				or (J.GetPosition(bot) == 2 and DotaTime() < 8 * 60 and (bot:GetGold() or 0) >= 110)
				or (J.Item.GetItemCharges(bot, 'item_magic_wand') >= 6)
				or (J.Item.GetItemCharges(bot, 'item_magic_stick') >= 6)
				or (J.Item.GetItemCharges(bot, 'item_bottle') > 0)
				or J.HasItem(bot, 'item_tango')

			--第一种情况:无敌人无大药回家恢复 (never burn laning TP behind own tower while courier/wand/tango can sustain;
			-- post-laning when critically battered <34% HP far across the map >6200u with 0 enemies, TP cleanly to Fountain instead of walking 9000u into an ambush!)
			local bPostLaneFarCritical = (not J.IsInLaningPhase()) and botHP < 0.34 and bot:DistanceFromFountain() > 6200
			if (bPostLaneFarCritical or (botHP < 0.19 and ( bot:WasRecentlyDamagedByAnyHero( 8.0 ) or botHP < 0.12 )))
				and not ( bLaningTowerSafe and botHP >= 0.15 and bHasLaneRecover )
				and botName ~= 'npc_dota_hero_huskar'
				and ( botName ~= 'npc_dota_hero_slark' or bot:GetLevel() <= 5 )
				and nEnemyCount == 0
				and itemFlask == nil
				and not bot:HasModifier( "modifier_tango_heal" )
				and not bot:HasModifier( "modifier_flask_healing" )
				and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
				and not bot:HasModifier( "modifier_item_urn_heal" )
				and not bot:HasModifier( "modifier_item_spirit_vessel_heal" )
				and bot:DistanceFromFountain() > nMinTPDistance
			then
				tpLoc = J.GetTeamFountain()
				sCastMotive = '撤退:1'

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
			end


			--第二种情况:有多个敌人但可以卡视野TP (in laning phase NEVER burn TP to Fountain behind own tower at 32%-62% HP!)
			local nAttackAllyList = J.GetNearbyHeroes(bot, 1500, false, BOT_MODE_ATTACK )
			local maxJukeTpHp = J.IsInLaningPhase() and 0.24 or ( 0.15 + 0.24 * nEnemyCount )
			if botHP < maxJukeTpHp
				and not ( J.IsInLaningPhase() and ( bLaningTowerSafe or ( botHP >= 0.18 and bHasLaneRecover ) ) )
				and #nAttackAllyList == 0
				and bot:WasRecentlyDamagedByAnyHero( 6.0 )
				and X.CanJuke()
				and nEnemyCount <= ( botHP < 0.4 and 2 or 3 )
				and nAllyCount <= 2
				and itemFlask == nil
				and not bot:HasModifier( "modifier_tango_heal" )
				and not bot:HasModifier( "modifier_flask_healing" )
				and not bot:HasModifier( "modifier_item_urn_heal" )
				and not bot:HasModifier( "modifier_item_spirit_vessel_heal" )
				and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
				and bot:DistanceFromFountain() > nMinTPDistance - 600
			then
				tpLoc = J.GetTeamFountain()
				sCastMotive = '撤退:2'

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
			end


			--第三种情况:只有一个敌人直接T回家
			if ( botHP < 0.34 or botHP + botMP < 0.43 )
				and #nAttackAllyList == 0
				and bot:GetLevel() >= 9
				and X.CanJuke()
				and nEnemyCount <= 1
				and nAllyCount <= 2
				and itemFlask == nil
				and bot:GetAttackTarget() == nil
				and botName ~= 'npc_dota_hero_huskar'
				and botName ~= 'npc_dota_hero_slark'
				and not bot:HasModifier( "modifier_flask_healing" )
				and not bot:HasModifier( "modifier_clarity_potion" )
				and not bot:HasModifier( "modifier_filler_heal" )
				and not bot:HasModifier( "modifier_item_urn_heal" )
				and not bot:HasModifier( "modifier_item_spirit_vessel_heal" )
				and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
				and not bot:HasModifier( "modifier_bottle_regeneration" )
				and not bot:HasModifier( "modifier_tango_heal" )
				and bot:DistanceFromFountain() > nMinTPDistance - 600
			then
				tpLoc = J.GetTeamFountain()
				sCastMotive = '撤退:3'

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
			end
		end


		--TP出去发育 (尊重 I-14 半场线 & I-15 1/2号位左右分边，且敌方成团逼近我方无二塔高地线时绝不从泉水烧TP到反边路！)
		local bDownHeroesTP = Strategy.IsTeamDownHeroes and Strategy.IsTeamDownHeroes() or false
		if nMode == BOT_MODE_FARM
			and not bEnemyMarchingOnHG
			and not bEnemyGroupedT2Plus
			and not bBaseUnderAttack
			and not (bDownHeroesTP and J.GetPosition(bot) >= 3)
			and bot:DistanceFromFountain() < 800
			and not X.IsBaseTowerDestroyed()
			and botHP > 0.9
			and botMP > 0.8
		then
			local bestFarmTpLoc, bestFarmTpScore = nil, -999999
			local myPosTp = J.GetPosition(bot)
			local minFarmFtnDist = bInFountainPostLane and 6800 or 3800
			for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
				local farmTpLoc = GetLaneFrontLocation( team, ln, 0 )
				local bestTpLoc = farmTpLoc ~= nil and J.GetNearbyLocationToTp( farmTpLoc ) or nil
				if bestTpLoc ~= nil and farmTpLoc ~= nil
					and J.IsLocHaveTower( 2000, false, farmTpLoc )
					and GetUnitToLocationDistance( bot, bestTpLoc ) > minFarmFtnDist
					and #J.GetLastSeenEnemiesNearLoc( farmTpLoc, 2000 ) == 0
					and ( Strategy.CanSoloCrossHalfCourt == nil or Strategy.CanSoloCrossHalfCourt( bot, farmTpLoc ) )
				then
					local pref = ( Strategy.GetCoreHalfSidePreference ~= nil ) and Strategy.GetCoreHalfSidePreference( bot, farmTpLoc ) or 0
					if myPosTp > 2 or pref >= 0 then
						local sc = pref + ( GetFarmLaneDesire and GetFarmLaneDesire( ln ) or 0.5 ) * 1200
						if sc > bestFarmTpScore then
							bestFarmTpScore = sc
							bestFarmTpLoc = bestTpLoc
						end
					end
				end
			end
			if bestFarmTpLoc ~= nil then
				tpLoc = bestFarmTpLoc
			end

			if tpLoc ~= nil
			then
				hEffectTarget = tpLoc
				sCastMotive = '出去发育'

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_ABSOLUTE, hEffectTarget, sCastType, sCastMotive
			end

		end


		--TP发育带线 (仅限飞鞋跨图带线！普通TP留给守塔/参团，避免把1/2号位TP到对面半区来回空跑)
		if bot:GetLevel() >= 10
			and nMode ~= BOT_MODE_ROSHAN
			and not X.IsBaseTowerDestroyed()
			and J.GetAllyCount( bot, 1600 ) <= 2
			and J.Role.ShouldTpToFarm()
			and not J.Role.IsAllyHaveAegis()
			and not J.Role.CanBeSupport( botName )
			and not J.IsEnemyHeroAroundLocation( GetAncient( team ):GetLocation(), 3300 )
		then
			local nAttackAllyList = J.GetNearbyHeroes(bot, 1600, false, BOT_MODE_ATTACK )
			local nNearEnemyList = J.GetNearbyHeroes(bot, 1400, true, BOT_MODE_NONE )
			local nCreeps= bot:GetNearbyCreeps( 1600, true )
			local mostFarmDesireLane, mostFarmDesire = J.GetMostFarmLaneDesire(bot)
			
			local isTravelBootsAvailable = false
			if J.IsItemAvailable( "item_travel_boots" )
				or J.IsItemAvailable( "item_travel_boots_2" )
			then
				isTravelBootsAvailable = true
			end

			if isTravelBootsAvailable
				and mostFarmDesire > 0.7
				and #nNearEnemyList == 0
				and #nCreeps == 0
				and #nAttackAllyList == 0
			then
				tpLoc = GetLaneFrontLocation( team, mostFarmDesireLane, - 600 )
				local nNearAllyList = J.GetAlliesNearLoc( tpLoc, 1600 )
				if tpLoc ~= nil
					and GetUnitToLocationDistance( bot, tpLoc ) > nMinTPDistance - 1500
					and #nNearAllyList == 0
					and #J.GetLastSeenEnemiesNearLoc( tpLoc, 2200 ) == 0
					and ( Strategy.CanSoloCrossHalfCourt == nil or Strategy.CanSoloCrossHalfCourt( bot, tpLoc ) )
				then
					J.Role['lastFarmTpTime'] = DotaTime()
					sCastMotive = '飞鞋带线'

					if botName == 'npc_dota_hero_furion'
					then
						local Teleportation = bot:GetAbilityByName('furion_teleportation')
						if Teleportation:IsTrained()
						and Teleportation:IsFullyCastable()
						then
							bot.useProphetTP = true
							bot.ProphetTPLocation = tpLoc
							return BOT_ACTION_DESIRE_NONE
						end
					end

					return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
				end
			end
		end


		--支援团战和守家 (含核心TP收割: 己方塔下前排/辅助吃掉第一轮技能和火力时，满状态核心立即TP塔下接管收割!)
		if bot:GetLevel() >= 7
			and nMode ~= BOT_MODE_SECRET_SHOP
			and nMode ~= BOT_MODE_ROSHAN
			and nMode ~= BOT_MODE_ATTACK
			and ( botTarget == nil or not botTarget:IsHero() )
			--and J.GetAllyCount( bot, 1600 ) <= 3 --守护遗迹bug
		then
			local nNearEnemyList = J.GetNearbyHeroes(bot, 1400, true, BOT_MODE_NONE )
			local nTeamFightLocation = J.GetTeamFightLocation( bot )
			local isTravelBootsAvailable = false
			if J.IsItemAvailable( "item_travel_boots" )
				or J.IsItemAvailable( "item_travel_boots_2" )
			then
				isTravelBootsAvailable = true
			end

			if botName == 'npc_dota_hero_spectre'
			then
				local ShadowStep = bot:GetAbilityByName('spectre_shadow_step')
				local Haunt = bot:GetAbilityByName('spectre_haunt')

				if (ShadowStep:IsFullyCastable())
				or (Haunt:IsTrained() and Haunt:IsFullyCastable())
				then
					return BOT_ACTION_DESIRE_NONE
				end
			end
			
			local tfFight = (nTeamFightLocation ~= nil) and Strategy.EvaluateAreaFight(nTeamFightLocation, 2000, bot) or nil
			local ourAncTf = GetAncient( team )
			local nearOwnAnc = (nTeamFightLocation ~= nil and ourAncTf ~= nil and J.GetDistance( nTeamFightLocation, ourAncTf:GetLocation() ) <= 2450)
			local nearConcededOuterTw = (not nearOwnAnc) and nTeamFightLocation ~= nil
				and Strategy.IsLocationNearUndefendableTower ~= nil
				and Strategy.IsLocationNearUndefendableTower( nTeamFightLocation, 2800 )
			local nearOwnTower = (not nearConcededOuterTw) and (nTeamFightLocation ~= nil and J.IsLocHaveTower( 2400, false, nTeamFightLocation ))
			local recentSacrifice = (nTeamFightLocation ~= nil and Strategy.HadRecentAllyDeathNear ~= nil
				and Strategy.HadRecentAllyDeathNear( nTeamFightLocation, 2400, 7.0 ))
			local outerAegisTrap = (not nearOwnAnc) and tfFight ~= nil and tfFight.enemyCount >= 4 and tfFight.allyCount <= 2
				and Strategy.DoesEnemyTeamHaveAegis ~= nil and Strategy.DoesEnemyTeamHaveAegis()
			-- tfFight.allyCount ALREADY includes `bot` (extraAllyBot), so >=2 means at least 1 living teammate is still fighting there!
			local coreTowerCleanup = (nearOwnTower or nearOwnAnc)
				and not outerAegisTrap
				and (J.GetPosition( bot ) <= 2)
				and botHP >= 0.55
				and tfFight ~= nil
				and tfFight.enemyCount >= 2
				and (tfFight.allyCount >= 2 or (nearOwnAnc and recentSacrifice and tfFight.allyCount >= 1))
			local hgImmediateReinforce = nearOwnAnc and tfFight ~= nil and tfFight.enemyCount >= 1 and tfFight.allyCount >= 1
			local levelOkForFight = (bot:GetLevel() > 10) or nearOwnAnc or nearOwnTower
			local fightViable = (not nearConcededOuterTw) and levelOkForFight and (
				hgImmediateReinforce
				or nearOwnAnc
				or coreTowerCleanup
				or (tfFight ~= nil and tfFight.allyCount >= 2 and not tfFight.suicide and tfFight.ratio >= 0.72)
			)
			local minFightTpHp = hgImmediateReinforce and 0.45 or 0.55
			local minFightTpDist = hgImmediateReinforce and 2500 or 2800
			local safeChannelFightTp = (#nNearEnemyList == 0) or (hgImmediateReinforce and J.GetEnemyCount(bot, 950) == 0)
			if safeChannelFightTp
				and nTeamFightLocation ~= nil
				and fightViable
				and botHP >= minFightTpHp
				and Strategy.GetTormentorLockLevel() ~= "hard"
				and not Strategy.IsRoshanCommitted()
				and GetUnitToLocationDistance( bot, nTeamFightLocation ) > minFightTpDist
			then

				if isTravelBootsAvailable
				then
					sCastMotive = '飞鞋支援团战距离:'..GetUnitToLocationDistance( bot, nTeamFightLocation )

					if botName == 'npc_dota_hero_furion'
					then
						local Teleportation = bot:GetAbilityByName('furion_teleportation')
						if Teleportation:IsTrained()
						and Teleportation:IsFullyCastable()
						then
							bot.useProphetTP = true
							bot.ProphetTPLocation = nTeamFightLocation
							return BOT_ACTION_DESIRE_NONE
						end
					end

					return BOT_ACTION_DESIRE_HIGH, nTeamFightLocation, sCastType, sCastMotive
				end

				local tpLookupLoc = nTeamFightLocation
				if (nearOwnAnc or coreTowerCleanup) and ourAncTf ~= nil then
					local ftnTf = J.GetTeamFountain()
					if ftnTf ~= nil and J.GetDistance( nTeamFightLocation, ourAncTf:GetLocation() ) <= 3200 then
						tpLookupLoc = J.VectorTowards( nTeamFightLocation, ftnTf, 480 )
					end
				end
				local bestTpLoc = J.GetNearbyLocationToTp( tpLookupLoc )
				local distToFight = GetUnitToLocationDistance( bot, nTeamFightLocation )
				local maxTpToFight = coreTowerCleanup and 2450 or 1800
				if bestTpLoc ~= nil
					and J.GetLocationToLocationDistance( bestTpLoc, nTeamFightLocation ) < maxTpToFight
					and J.GetLocationToLocationDistance( bestTpLoc, nTeamFightLocation ) + 1500 < distToFight
					and GetUnitToLocationDistance( bot, bestTpLoc ) > 2000
				then
					sCastMotive = '支援团战:'..GetUnitToLocationDistance( bot, nTeamFightLocation )

					if botName == 'npc_dota_hero_furion'
					then
						local Teleportation = bot:GetAbilityByName('furion_teleportation')
						if Teleportation:IsTrained()
						and Teleportation:IsFullyCastable()
						then
							bot.useProphetTP = true
							bot.ProphetTPLocation = bestTpLoc
							return BOT_ACTION_DESIRE_NONE
						end
					end

					return BOT_ACTION_DESIRE_HIGH, bestTpLoc, sCastType, sCastMotive
				end
			end

			--守护遗迹
			local nAncient = GetAncient( team )
			if bot:GetLevel() >= 15	
				and #nNearEnemyList == 0
				and J.Role.ShouldTpToFarm()
				and bot:DistanceFromFountain() > 2000
				and GetUnitToUnitDistance( bot, nAncient ) > nMinTPDistance - 200
				and J.GetAroundTargetAllyHeroCount( nAncient, 1400 ) == 0
			then
				local nEnemyLaneFront = J.GetNearestLaneFrontLocation( nAncient:GetLocation(), true, 400 )
				if nEnemyLaneFront ~= nil
					and GetUnitToLocationDistance( nAncient, nEnemyLaneFront ) <= 1600
				then

					J.Role['lastFarmTpTime'] = DotaTime()
					sCastMotive = '守护遗迹'

					if botName == 'npc_dota_hero_furion'
					then
						local Teleportation = bot:GetAbilityByName('furion_teleportation')
						if Teleportation:IsTrained()
						and Teleportation:IsFullyCastable()
						then
							bot.useProphetTP = true
							bot.ProphetTPLocation = nAncient:GetLocation()
							return BOT_ACTION_DESIRE_NONE
						end
					end

					return BOT_ACTION_DESIRE_HIGH, nAncient:GetLocation(), sCastType, sCastMotive
				end
				
				local ancientTower1 = GetTower(team, 9)
				local ancientTower2 = GetTower(team, 10)
				if ancientTower1 == nil and ancientTower2 == nil
	--				and nAncient:WasRecentlyDamagedByCreep( 5.0 )
				then
					local nAllEnemyCreeps = GetUnitList( UNIT_LIST_ENEMY_CREEPS )
					for _, creep in pairs( nAllEnemyCreeps )
					do
						if J.IsValid(creep)
						and GetUnitToUnitDistance( nAncient, creep ) <= 800
						and ( creep:GetAttackTarget() == nAncient or bot:GetLevel() >= 15 )
						then
							J.Role['lastFarmTpTime'] = DotaTime()
							sCastMotive = '保护遗迹'

							if botName == 'npc_dota_hero_furion'
							then
								local Teleportation = bot:GetAbilityByName('furion_teleportation')
								if Teleportation:IsTrained()
								and Teleportation:IsFullyCastable()
								then
									bot.useProphetTP = true
									bot.ProphetTPLocation = nAncient:GetLocation()
									return BOT_ACTION_DESIRE_NONE
								end
							end

							return BOT_ACTION_DESIRE_HIGH, nAncient:GetLocation(), sCastType, sCastMotive
						end
					end
				end
				
			end

		end

		--回复状态
		if ( botHP + botMP < 0.3 or botHP < 0.2 )
			and bot:GetLevel() >= 6
			and botName ~= 'npc_dota_hero_huskar'
			and botName ~= 'npc_dota_hero_slark'
			and not bot:HasModifier( "modifier_arc_warden_tempest_double" )
		then
			if	X.CanJuke()
				and bot:DistanceFromFountain() > nMinTPDistance + 200
				and nEnemyCount <= 1 and nAllyCount <= 1
				and J.GetProperTarget( bot ) == nil
				and itemFlask == nil
				and bot:GetAttackTarget() == nil
				and not bot:HasModifier( "modifier_flask_healing" )
				and not bot:HasModifier( "modifier_clarity_potion" )
				and not bot:HasModifier( "modifier_filler_heal" )
				and not bot:HasModifier( "modifier_item_urn_heal" )
				and not bot:HasModifier( "modifier_item_spirit_vessel_heal" )
				and not bot:HasModifier( "modifier_juggernaut_healing_ward_heal" )
				and not bot:HasModifier( "modifier_bottle_regeneration" )
				and not bot:HasModifier( "modifier_tango_heal" )
			then
				tpLoc = J.GetTeamFountain()
			end

			if tpLoc ~= nil
			then
				hEffectTarget = tpLoc
				sCastMotive = '回复状态'

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		--血魔大
		if bot:HasModifier( 'modifier_bloodseeker_rupture' ) and nEnemyCount <= 1
			and J.GetModifierTime( bot, "modifier_bloodseeker_rupture" ) >= 3.1
		then
			local nAllyCount = J.GetNearbyHeroes(bot, 1000, false, BOT_MODE_NONE )
			if #nAllyCount <= 1 and X.CanJuke()
			then
				tpLoc = J.GetTeamFountain()
			end

			if tpLoc ~= nil
			then
				hEffectTarget = tpLoc
				sCastMotive = '躲血魔大'

				if botName == 'npc_dota_hero_furion'
				then
					local Teleportation = bot:GetAbilityByName('furion_teleportation')
					if Teleportation:IsTrained()
					and Teleportation:IsFullyCastable()
					then
						bot.useProphetTP = true
						bot.ProphetTPLocation = hEffectTarget
						return BOT_ACTION_DESIRE_NONE
					end
				end

				return BOT_ACTION_DESIRE_HIGH, hEffectTarget, sCastType, sCastMotive
			end
		end

		--处理特殊情况一
		if X.IsFarmingAlways( bot )
		then
			tpLoc = GetAncient( team ):GetLocation()
			sCastMotive = '处理特殊情况一'

			if botName == 'npc_dota_hero_furion'
			then
				local Teleportation = bot:GetAbilityByName('furion_teleportation')
				if Teleportation:IsTrained()
				and Teleportation:IsFullyCastable()
				then
					bot.useProphetTP = true
					bot.ProphetTPLocation = tpLoc
					return BOT_ACTION_DESIRE_NONE
				end
			end

			return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
		end

		--处理特殊情况二
		if J.IsStuck( bot ) --and nEnemyCount == 0
		then
			tpLoc = GetAncient( team ):GetLocation()
			sCastMotive = '处理特殊情况二'

			if botName == 'npc_dota_hero_furion'
			then
				local Teleportation = bot:GetAbilityByName('furion_teleportation')
				if Teleportation:IsTrained()
				and Teleportation:IsFullyCastable()
				then
					bot.useProphetTP = true
					bot.ProphetTPLocation = tpLoc
					return BOT_ACTION_DESIRE_NONE
				end
			end

			return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
		end
		
		if J.Role.ShouldTpToDefend()
		and bot:DistanceFromFountain() > 3800
		then
			tpLoc = GetAncient( team ):GetLocation()
			sCastMotive = '立即TP守家'
			return BOT_ACTION_DESIRE_HIGH, tpLoc, sCastType, sCastMotive
		end

		return BOT_ACTION_DESIRE_NONE

	end

	X.ConsiderItemDesire["item_tpscroll"] = function( hItem )
		local prevFarmTpTime = J.Role['lastFarmTpTime']
		local desire, tpTarget, castType, motive = EvalTpScrollDesire( hItem )
		if desire == nil or desire <= BOT_ACTION_DESIRE_NONE then
			return BOT_ACTION_DESIRE_NONE
		end
		local bot = state.bot
		local nNearbyEnemyTowers = bot:GetNearbyTowers( 888, true )
		if #nNearbyEnemyTowers > 0 then
			-- Keep the 888u enemy-tower TP safety gate intact: step outside tower range FIRST, then TP!
			J.Role['lastFarmTpTime'] = prevFarmTpTime
			if not bot:IsChanneling() then
				local tower = nNearbyEnemyTowers[1]
				local botLoc = bot:GetLocation()
				local ftnLoc = J.GetTeamFountain()
				local stepLoc = J.VectorTowards( botLoc, ftnLoc, 1050 )
				if J.IsValidBuilding( tower ) then
					local twLoc = tower:GetLocation()
					local toFtn = J.VectorTowards( twLoc, ftnLoc, 1040 )
					local awayTw = J.VectorAway( botLoc, twLoc, 1040 )
					stepLoc = ( J.GetDistance( botLoc, toFtn ) <= J.GetDistance( botLoc, awayTw ) + 350 ) and toFtn or awayTw
					for i = 2, #nNearbyEnemyTowers do
						local tw2 = nNearbyEnemyTowers[i]
						if J.IsValidBuilding( tw2 ) and J.GetDistance( stepLoc, tw2:GetLocation() ) < 960 then
							stepLoc = J.VectorTowards( botLoc, ftnLoc, 1050 )
							break
						end
					end
				end
				bot._stepOutForTpLoc = stepLoc
				bot._stepOutForTpUntil = DotaTime() + 1.6
				bot:Action_MoveToLocation( stepLoc )
			end
			return BOT_ACTION_DESIRE_NONE
		end
		bot._stepOutForTpLoc = nil
		bot._stepOutForTpUntil = nil
		return desire, tpTarget, castType, motive
	end


	--骨灰
end

return M
