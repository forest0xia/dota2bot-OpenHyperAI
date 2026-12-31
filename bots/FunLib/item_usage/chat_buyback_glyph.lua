-- Chat replies, buyback evaluation, and glyph usage.
local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Localization = require( GetScriptDirectory()..'/FunLib/localization' )
local Strategy = require( GetScriptDirectory()..'/FunLib/aba_strategy' )
local GAMEMODE_TURBO = GAMEMODE_TURBO or 23

local M = {}

function M.Register( X, state )
	function X.GetNumEnemyNearby( building )

		local nearbynum = 0
		for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
		do
			if IsHeroAlive( id )
			then
				local info = GetHeroLastSeenInfo( id )
				if info ~= nil
				then
					local dInfo = info[1]
					if dInfo ~= nil
						and GetUnitToLocationDistance( building, dInfo.location ) <= 3000
						and dInfo.time_since_seen < 1.0
					then
						nearbynum = nearbynum + 1
					end
				end
			end
		end

		return nearbynum

	end

	function X.GetRemainingRespawnTime()

		if state.fDeathTime == 0
		then
			return 0
		else
			return state.bot:GetRespawnTime() - ( DotaTime() - state.fDeathTime )
		end

	end

	function X.SetTalkMessage()

		local nBotID = state.bot:GetPlayerID()
		local nCurrentGold = state.bot:GetGold()
		local nCurrentKills = GetHeroKills( nBotID )
		local nCurrentDeaths = GetHeroDeaths( nBotID )
		local nRate = GetGameMode() == GAMEMODE_TURBO and 2.0 or 1.0

		--回复玩家的对话
		if nBotID == J.Role.GetReplyMemberID()
			and state.nReplyHumanCount <= state.nMaxReplyCount
		then
			if not state.bInstallChatCallbackDone and GetGameState() == GAME_STATE_GAME_IN_PROGRESS
			then
				state.bInstallChatCallbackDone = true
				--print(botName)
				InstallChatCallback( function( tChat ) X.SetReplyHumanTime( tChat ) end )
			end

			if state.sHumanString ~= nil
				and state.nReplyHumanTime ~= nil
				and DotaTime() > state.nReplyHumanTime + state.nTalkDelay
			then
				local chatString = J.Chat.GetReplyString( state.sHumanString, state.bAllChat )
				if chatString ~= nil
				then
					if state.nReplyHumanCount == state.nMaxReplyCount
					then chatString = J.Chat.GetStopReplyString() end

					state.bot:ActionImmediate_Chat( chatString, state.bAllChat )

					state.nReplyHumanCount = state.nReplyHumanCount + 1
					state.nTalkDelay = RandomInt( 6, 30 )/10
					if state.nTalkDelay > 2.0 then state.nTalkDelay = RandomInt( 6, 30 )/10 end
				end
				state.sHumanString = nil
				state.nReplyHumanTime = nil
			end
		end

		if J.Customize.Allow_Trash_Talk then
			--一血
			if DotaTime() < 600
				and state.bot:IsAlive()
				and nCurrentKills > state.nLastKillCount
				and J.GetNumOfTeamTotalKills( false ) == 1
				and J.GetNumOfTeamTotalKills( true ) == 0
				and RandomInt( 1, 9 ) > 4
			then
				local sTauntMark = Localization.Get('got_first_blood')[RandomInt( 1, #Localization.Get('got_first_blood') )]
				state.bot:ActionImmediate_Chat( sTauntMark, true )
			end

			--发问号
			if state.bot:IsAlive()
				and nCurrentGold > state.nLastGold + 300 * nRate
				and nCurrentKills > state.nLastKillCount
			then
				local sTauntMark = "?"
				if J.Customize.Trash_Talk_Level and J.Customize.Trash_Talk_Level >= 2 then
					if RandomInt( 1, 9 ) > 7 then sTauntMark = Localization.Get('got_a_kill')[RandomInt( 1, #Localization.Get('got_a_kill') )] end
					if nCurrentGold > state.nLastGold + 800 * nRate and RandomInt( 1, 9 ) > 4 then sTauntMark = Localization.Get('got_big_kill')[RandomInt( 1, #Localization.Get('got_big_kill') )] end
					if nCurrentGold > state.nLastGold + 1000 * nRate and RandomInt( 1, 9 ) > 3 then sTauntMark = Localization.Get('got_big_kill_2')[RandomInt( 1, #Localization.Get('got_big_kill_2') )] end
					if nCurrentGold > state.nLastGold + 1500 * nRate then sTauntMark = Localization.Get('got_big_kill_3')[RandomInt( 1, #Localization.Get('got_big_kill_3') )] end
				end
				if RandomInt( 1, 9 ) > 4 then state.bot:ActionImmediate_Chat( sTauntMark, true ) end
			end

			--发省略号
			if not state.bot:IsAlive()
			then
				if state.nContinueKillCount >= 8
					and state.nDeathReplyTime == -999
				then
					state.nDeathReplyTime = DotaTime()
					state.nContinueKillCount = 0
				end

				if state.nDeathReplyTime ~= -999
					and state.nDeathReplyTime < DotaTime() - state.nTalkDelay
				then
					state.bot:ActionImmediate_Chat( Localization.Get('kill_streak_ended')[RandomInt( 1, #Localization.Get('kill_streak_ended'))], true )
					state.nDeathReplyTime = -999
					state.nTalkDelay = RandomInt( 36, 49 )/10
				end
			end

			--发"jidi, xiayiba"
			if nCurrentKills == 0
				and nCurrentDeaths >= state.nJiDiCount
				and J.Role.NotSayJiDi()
			then
				state.bot:ActionImmediate_Chat( Localization.Get('say_end')[RandomInt( 1, #Localization.Get('say_end'))], true )
				J.Role['sayJiDi'] = true
			end
		end

		--计算连杀数量
		if state.nLastDeathCount == nCurrentDeaths
		then
			if nCurrentKills >= state.nLastKillCount + 1
			then
				state.nContinueKillCount = state.nContinueKillCount + 1
			end
		else
			state.nContinueKillCount = 0
		end

		state.nLastKillCount = GetHeroKills( nBotID )
		state.nLastDeathCount = GetHeroDeaths( nBotID )
		state.nLastGold = state.bot:GetGold()

	end


	function X.SetReplyHumanTime( tChat )

		local sChatString = tChat.string
		local nChatID = tChat.player_id

		if string.find(sChatString, "!sp") or string.find(sChatString, "!speak") then
			local action, target = J.Utils.TrimString(sChatString):match("^(%S+)%s+(.*)$")
			print("Set to speak: ".. target)
			J.Customize.Localization = target
			return
		end

		if sChatString ~= "-都来守家" or J.Role.IsAllyMemberID( nChatID )
		then
			J.Role.SetLastChatString( sChatString )
		end
			
		if not IsPlayerBot( nChatID )
			and ( tChat.team_only or J.Role.IsEnemyMemberID( nChatID ) )
		then
			state.sHumanString = sChatString
			state.nReplyHumanTime = DotaTime()
			state.bAllChat = not tChat.team_only
		end


	end


	local function BuybackUsageComplement()
		if J.IsMeepoClone(state.bot) then return end

		X.SetTalkMessage()

		if state.bot:GetLevel() <= 15
			or state.bot:HasModifier( 'modifier_arc_warden_tempest_double' )
			or not J.Role.ShouldBuyBack()
		then
			return
		end

		if state.bot:IsAlive() and state.fDeathTime ~= 0
		then
			state.fDeathTime = 0
		end

		if not state.bot:IsAlive()
		then
			if state.fDeathTime == 0 then state.fDeathTime = DotaTime() end
		end

		if state.bot:IsAlive() then return end

		if not state.bot:HasBuyback() then return end


		local ancient = GetAncient( GetTeam() )

		local nFullRespawnTime = state.bot:GetRespawnTime()
		local nRemainingRespawnTime = X.GetRemainingRespawnTime()

		if ancient ~= nil and ancient:GetMaxHealth() > 0 and (ancient:GetHealth() / ancient:GetMaxHealth()) < 0.8 then
			local nEnemyUnitsAroundAncient = J.GetEnemiesAroundLoc(ancient:GetLocation(), 1500)
			local nAllyUnitsAroundAncient = J.GetAlliesNearLoc(ancient:GetLocation(), 1500)
			if nEnemyUnitsAroundAncient > 1 and nAllyUnitsAroundAncient == 0 and nRemainingRespawnTime > 20 then
				J.Role['lastbbtime'] = DotaTime()
				state.bot:ActionImmediate_Buyback()
				return
			end
		end

		if nFullRespawnTime < 60 then
			return
		end

		if state.bot:GetLevel() > 24
			and nRemainingRespawnTime > 80
		then
			local nTeamFightLocation = J.GetTeamFightLocation( state.bot )
			if nTeamFightLocation ~= nil
			then
				J.Role['lastbbtime'] = DotaTime()
				state.bot:ActionImmediate_Buyback()
				return
			end
		end

		if nRemainingRespawnTime < 40
		then
			return
		end

		if ancient ~= nil
		then
			local nEnemyCount = X.GetNumEnemyNearby( ancient )
			local nAllyCount = J.GetNumOfAliveHeroes( false )
			-- NEVER solo-buyback 1v5 / 2v5 into a full team when Ancient/T4s aren't directly dying!
			-- Require either direct Ancient/T4 assault (<=1850u) OR enough alive/soon-reviving/BB-ready teammates
			-- so our buyback actually forms a real defense instead of feeding conga-line buyback deaths!
			local ancLoc = ancient:GetLocation()
			local directAncientAssault = (J.Utils and J.Utils.CountEnemyHeroesNear and J.Utils.CountEnemyHeroesNear(ancLoc, 1850) or 0) >= 1
			local soonOrBbAllies = 0
			for i = 1, 5 do
				local m = GetTeamMember(i)
				if m ~= nil and not m:IsNull() and m ~= state.bot and not m:IsAlive() then
					if (m:GetRespawnTime() or 99) <= 10.0 or (m.HasBuyback and m:HasBuyback()) then
						soonOrBbAllies = soonOrBbAllies + 1
					end
				end
			end
			local canFormRealDefense = (nAllyCount + 1 >= math.min(3, nEnemyCount))
				or (nAllyCount + 1 + soonOrBbAllies >= math.min(4, nEnemyCount) and nAllyCount >= 1)
			if nEnemyCount > 0 and nEnemyCount >= nAllyCount and (directAncientAssault or canFormRealDefense)
			then
				J.Role['lastbbtime'] = DotaTime()
				state.bot:ActionImmediate_Buyback()
				return
			end
		end

	end


	function X.IsTargetedByEnemy( building )

		local heroList = GetUnitList( UNIT_LIST_ENEMY_HEROES )
		for _, hero in pairs( heroList )
		do
			if J.IsValidHero(hero) then
				if ( GetUnitToUnitDistance( building, hero ) <= hero:GetAttackRange() + 200
					and hero:GetAttackTarget() == building )
				then
					return true
				end
			end
		end

		return false

	end

	local function UseGlyph()

		if GetGlyphCooldown( ) > 0
			or DotaTime() < 60
			or state.bot ~= GetTeamMember( 1 )
			or not GetTeamMember( 2 ):IsBot()
			or not GetTeamMember( 3 ):IsBot()
			or not GetTeamMember( 4 ):IsBot()
			or not GetTeamMember( 5 ):IsBot()
		then
			return
		end

		local T1 = {
			TOWER_TOP_1,
			TOWER_MID_1,
			TOWER_BOT_1,
			TOWER_TOP_2,
			TOWER_MID_2,
			TOWER_BOT_2,
			TOWER_TOP_3,
			TOWER_MID_3,
			TOWER_BOT_3,
			TOWER_BASE_1,
			TOWER_BASE_2
		}

		for _, t in pairs( T1 )
		do
			local tower = GetTower( state.team, t )
			if tower ~= nil and tower:GetHealth() > 0
				and tower:GetHealth() / tower:GetMaxHealth() < 0.36
				and tower:CanBeSeen()
				and X.IsTargetedByEnemy(tower)
				and not Strategy.IsTowerUndefendable(tower)
			then
				state.bot:ActionImmediate_Glyph( )
				return
			end
		end


		local MeleeBarrack = {
			BARRACKS_TOP_MELEE,
			BARRACKS_MID_MELEE,
			BARRACKS_BOT_MELEE
		}

		for _, b in pairs( MeleeBarrack )
		do
			local barrack = GetBarracks( state.team, b )
			if barrack ~= nil and barrack:GetHealth() > 0
				and barrack:GetHealth() / barrack:GetMaxHealth() < 0.5
				and X.IsTargetedByEnemy( barrack )
			then
				state.bot:ActionImmediate_Glyph( )
				return
			end
		end

		local Ancient = GetAncient( state.team )
		if Ancient ~= nil and Ancient:GetHealth() > 0
			and Ancient:GetHealth() / Ancient:GetMaxHealth() < 0.5
			and X.IsTargetedByEnemy( Ancient )
		then
			state.bot:ActionImmediate_Glyph( )
			return
		end

	end

	return {
		BuybackUsageComplement = BuybackUsageComplement,
		UseGlyph = UseGlyph,
	}
end

return M
