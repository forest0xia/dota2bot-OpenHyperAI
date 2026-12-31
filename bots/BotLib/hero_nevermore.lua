----------------------------------------------------------------------------------------------------
--- The Creation Come From: BOT EXPERIMENT Credit:FURIOUSPUPPY
--- BOT EXPERIMENT Author: Arizona Fauzie 2018.11.21
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=837040016
--- Refactor: 决明子 Email: dota2jmz@163.com 微博@Dota2_决明子
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1573671599
--- Link:http://steamcommunity.com/sharedfiles/filedetails/?id=1627071163
----------------------------------------------------------------------------------------------------
local X = {}
local bot = GetBot()

local J = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList = J.Skill.GetTalentList( bot )
local sAbilityList = J.Skill.GetAbilityList( bot )
local sRole = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
                        {--pos1, pos3
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {10, 0},
                        },
                        {--pos2
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {10, 0},
                            ['t10'] = {0, 10},
                        },
                        {--pos4, pos5
                            ['t25'] = {10, 0},
                            ['t20'] = {0, 10},
                            ['t15'] = {0, 10},
                            ['t10'] = {0, 10},
                        },
}

local tAllAbilityBuildList = {
						{1, 5, 1, 4, 1, 6, 1, 4, 4, 4, 6, 5, 5, 5, 6}, -- Core (pos1/2/3): max Shadowraze -> Feast of Souls, value Presence at lvl 2
						{1, 5, 1, 5, 1, 6, 1, 5, 5, 4, 6, 4, 4, 4, 6}, -- Support (pos4/5): max Shadowraze -> Presence of the Dark Lord utility
}

local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_1" or sRole == "pos_3" then
    nAbilityBuildList = tAllAbilityBuildList[1]
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[1])
elseif sRole == "pos_2" then
    nAbilityBuildList = tAllAbilityBuildList[1]
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[2])
else
    nAbilityBuildList = tAllAbilityBuildList[2]
    nTalentBuildList = J.Skill.GetTalentBuild(tTalentTreeList[3])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_magic_wand",
	"item_falcon_blade",
	"item_power_treads",
	"item_dragon_lance",
	"item_black_king_bar",--
	"item_lesser_crit",
	"item_hurricane_pike",--
	"item_greater_crit",--
	"item_butterfly",--
	"item_satanic",--
	"item_aghanims_shard",
	"item_travel_boots",
	"item_travel_boots_2",--
	"item_moon_shard",
	"item_ultimate_scepter_2",
}

sRoleItemsBuyList['pos_2'] = {
	"item_tango",
	"item_double_branches",
	"item_faerie_fire",

	"item_bottle",
	"item_magic_wand",
	"item_power_treads",
	"item_cyclone",--
	"item_ultimate_scepter",--
	"item_black_king_bar",--
	"item_aghanims_shard",
	"item_dragon_lance",
	"item_hurricane_pike",--
	"item_greater_crit",--
	"item_wind_waker",--
	"item_travel_boots",
	"item_travel_boots_2",--
	"item_ultimate_scepter_2",
	"item_satanic",--
	"item_moon_shard",
}

sRoleItemsBuyList['pos_4'] = {
	"item_tango",
	"item_double_branches",
	"item_clarity",

	"item_magic_wand",
	"item_null_talisman",
	"item_arcane_boots",
	"item_glimmer_cape",--
	"item_guardian_greaves",--
	"item_force_staff",
	"item_cyclone",
	"item_octarine_core",--
	"item_hurricane_pike",--
	"item_sheepstick",--
	"item_aghanims_shard",
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_tango",
	"item_double_branches",
	"item_clarity",

	"item_magic_wand",
	"item_null_talisman",
	"item_tranquil_boots",
	"item_glimmer_cape",--
	"item_pipe",--
	"item_force_staff",
	"item_cyclone",
	"item_boots_of_bearing",--
	"item_octarine_core",--
	"item_hurricane_pike",--
	"item_aghanims_shard",
	"item_wind_waker",--
	"item_ultimate_scepter_2",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = sRoleItemsBuyList['pos_1']

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_black_king_bar", "item_magic_wand",
	"item_dragon_lance", "item_bottle",
	"item_hurricane_pike", "item_falcon_blade",
	"item_hurricane_pike", "item_bottle",
	"item_travel_boots", "item_power_treads",
	"item_travel_boots_2", "item_power_treads",
	"item_guardian_greaves", "item_null_talisman",
	"item_pipe", "item_null_talisman",
	"item_octarine_core", "item_magic_wand",
}

if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_mid' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

function X.MinionThink(hMinionUnit)

	if Minion.IsValidUnit( hMinionUnit )
	then
		Minion.IllusionThink( hMinionUnit )
	end

end

--[[

npc_dota_hero_nevermore

"Ability1"		"nevermore_shadowraze1"
"Ability2"		"nevermore_shadowraze2"
"Ability3"		"nevermore_shadowraze3"
"Ability4"		"nevermore_frenzy"
"Ability5"		"nevermore_dark_lord"
"Ability6"		"nevermore_requiem"
"Innate"		"nevermore_necromastery"
-- sTalentList[1]: special_bonus_unique_nevermore_7 (+30 Shadowraze stack damage, linked into stack_bonus_damage)
-- sTalentList[4]: special_bonus_unique_nevermore_frenzy_heal_per_soul

modifier_nevermore_shadowraze_debuff
modifier_nevermore_shadowraze_counter
modifier_nevermore_presence_aura
modifier_nevermore_presence
modifier_nevermore_requiem_invis_break
modifier_nevermore_requiem_thinker
modifier_nevermore_requiem_aura
modifier_nevermore_requiem
modifier_nevermore_necromastery

--]]

local abilityZ = bot:GetAbilityByName( sAbilityList[1] )
local abilityX = bot:GetAbilityByName( sAbilityList[2] )
local abilityC = bot:GetAbilityByName( sAbilityList[3] )
local FeastOfSouls = bot:GetAbilityByName('nevermore_frenzy')
local abilityR = bot:GetAbilityByName( sAbilityList[6] )

local castZDesire
local castXDesire
local castCDesire
local FeastOfSoulsDesire
local castRDesire

local nKeepMana, nMP, nHP, nLV, nInRangeEnemy, botTarget

local function GetSoulCount()
	local nModIdx = bot:GetModifierByName( 'modifier_nevermore_necromastery' )
	if nModIdx ~= nil and nModIdx >= 0
	then
		return bot:GetModifierStackCount( nModIdx ) or 0
	end
	return 0
end

-- Exact Eul's -> stand-on-top Requiem -> Z-Raze -> 2 auto-attacks guaranteed lethal damage.
-- Patch 7.42 VPK: requiem_soul_conversion=1, max_soul_release=20, AbilityDamage=80/120/160,
-- Aghs returning lines=100% dmg (credit +2 conservative return lines on feared target).
local function ComputeEulComboDamage(target, includeEulDrop)
	if not J.IsValidHero(target) or abilityR == nil or not abilityR:IsTrained() then
		return 0
	end
	local souls = GetSoulCount()
	local conv = abilityR:GetSpecialValueInt('requiem_soul_conversion')
	if conv == nil or conv <= 0 then conv = 1 end
	local maxRel = abilityR:GetSpecialValueInt('max_soul_release')
	if maxRel == nil or maxRel <= 0 then maxRel = 20 end
	local lines = math.min(maxRel, math.floor(souls / conv))
	if lines <= 0 then return 0 end

	local lineDmg = abilityR:GetAbilityDamage()
	if lineDmg == nil or lineDmg <= 0 then
		local rLv = abilityR:GetLevel() or 1
		lineDmg = 40 + rLv * 40
	end
	local rawMagic = lines * lineDmg
	if bot:HasScepter() then
		local scepPct = abilityR:GetSpecialValueInt('requiem_damage_pct_scepter')
		if scepPct == nil or scepPct <= 0 then scepPct = 100 end
		-- Conservative guarantee: all outgoing lines hit at 0u overlap + at least 2 returning lines
		rawMagic = rawMagic + math.min(lines, 2) * lineDmg * (scepPct / 100.0)
	end
	if includeEulDrop then
		rawMagic = rawMagic + 50
	end

	-- Add 1x Z-Raze if available & affordable after Requiem
	if abilityZ ~= nil and abilityZ:IsTrained()
	and (abilityZ:GetCooldownTimeRemaining() or 0) <= 1.7
	and bot:GetMana() >= (abilityR:GetManaCost() + abilityZ:GetManaCost()) then
		local zBase = abilityZ:GetSpecialValueInt('shadowraze_damage')
		if zBase == nil or zBase <= 0 then
			zBase = 20 + (abilityZ:GetLevel() or 1) * 65
		end
		local zPerSoul = abilityZ:GetSpecialValueInt('damage_per_soul') or 0
		local zStackBonus = abilityZ:GetSpecialValueInt('stack_bonus_damage') or 0
		local zStacks = J.GetModifierCount(target, 'modifier_nevermore_shadowraze_debuff')
		rawMagic = rawMagic + zBase + zPerSoul * souls + zStackBonus * zStacks
	end

	local spellAmp = 1.0 + (bot.GetSpellAmp and bot:GetSpellAmp() or 0)
	local actualMagic = target:GetActualIncomingDamage(rawMagic * spellAmp, DAMAGE_TYPE_MAGICAL)
	-- Guaranteed 2 auto-attacks follow-up during Requiem fear (armor already includes Presence aura)
	local actualPhys = target:GetActualIncomingDamage((bot:GetAttackDamage() or 80) * 2.0, DAMAGE_TYPE_PHYSICAL)
	return actualMagic + actualPhys
end

function X.SkillsComplement()
	abilityZ = bot:GetAbilityByName( sAbilityList[1] )
	abilityX = bot:GetAbilityByName( sAbilityList[2] )
	abilityC = bot:GetAbilityByName( sAbilityList[3] )
	FeastOfSouls = bot:GetAbilityByName('nevermore_frenzy')
	abilityR = bot:GetAbilityByName( sAbilityList[6] )

	if bot.invisUltCombo then return end

	J.ConsiderTarget()
	if J.CanNotUseAbility( bot ) then return end

	-- Only reserve Requiem mana once Requiem is actually trained & castable (never lock Lv1-5 Shadowraze!)
	nKeepMana = (abilityR ~= nil and not abilityR:IsNull() and abilityR:IsTrained() and abilityR:IsFullyCastable())
		and (abilityR:GetManaCost() or 150) or 0
	nLV = bot:GetLevel()
	nMP = bot:GetMana() / bot:GetMaxMana()
	nHP = bot:GetHealth() / bot:GetMaxHealth()
	nInRangeEnemy = J.GetNearbyHeroes(bot, 1600, true, BOT_MODE_NONE)
	botTarget = J.GetProperTarget(bot)

	-- Exact Eul's + Requiem of Souls stand-on-top one-shot combo (2.50s Cyclone vs 1.67s Requiem cast point):
	-- MUST use GetUnitList(UNIT_LIST_ENEMY_HEROES) directly because J.GetNearbyHeroes & J.IsValidHero reject IsInvulnerable()!
	if J.CanCastAbility( abilityR ) and GetSoulCount() >= 8 then
		for _, enemy in pairs( GetUnitList( UNIT_LIST_ENEMY_HEROES ) or {} ) do
			if enemy ~= nil and not enemy:IsNull() and enemy:IsHero() and enemy:IsAlive() and enemy:CanBeSeen()
			and not J.IsSuspiciousIllusion( enemy ) and GetUnitToUnitDistance( bot, enemy ) <= 750 then
				local cycT = math.max(
					J.GetModifierTime( enemy, "modifier_eul_cyclone" ),
					J.GetModifierTime( enemy, "modifier_wind_waker" ),
					J.GetModifierTime( enemy, "modifier_brewmaster_storm_cyclone" )
				)
				if cycT > 0 then
					local dE = GetUnitToUnitDistance( bot, enemy )
					if cycT > 1.74 and dE > 48 then
						bot._eulComboTarget = enemy
						bot._eulComboUntil = DotaTime() + 4.8
						bot:Action_MoveToLocation( enemy:GetLocation() )
						return
					elseif cycT <= 1.76 and cycT >= 0.70 and dE <= 420 then
						bot._eulComboTarget = enemy
						bot._eulComboUntil = DotaTime() + 4.8
						bot:SetTarget( enemy )
						local bkb = J.IsItemAvailable('item_black_king_bar')
						if bkb ~= nil and bkb:IsFullyCastable() and not bot:IsMagicImmune() and #J.GetEnemiesNearLoc(bot:GetLocation(), 1000) >= 2 then
							bot:Action_ClearActions( false )
							bot:ActionQueue_UseAbility( bkb )
							bot:ActionQueue_UseAbility( abilityR )
						else
							bot:Action_UseAbility( abilityR )
						end
						return
					elseif cycT > 1.25 and dE > 420 then
						bot._eulComboTarget = enemy
						bot._eulComboUntil = DotaTime() + 4.8
						bot:Action_MoveToLocation( enemy:GetLocation() )
						return
					end
				end
			end
		end
	end

	-- Immediate post-Requiem combo finisher: Z-Raze + right-click onto the feared Eul's target!
	if bot._eulComboTarget ~= nil and DotaTime() <= (bot._eulComboUntil or -1) then
		local cTgt = bot._eulComboTarget
		if J.IsValidHero( cTgt ) and cTgt:IsAlive()
		and not cTgt:HasModifier( "modifier_eul_cyclone" )
		and not cTgt:HasModifier( "modifier_brewmaster_storm_cyclone" ) then
			local dC = GetUnitToUnitDistance( bot, cTgt )
			if dC <= 460 and J.CanCastOnNonMagicImmune( cTgt ) then
				bot:SetTarget( cTgt )
				if J.CanCastAbility( abilityZ ) and dC <= 320 and bot:IsFacingLocation( cTgt:GetLocation(), 35 ) then
					bot:Action_UseAbility( abilityZ )
					return
				elseif J.CanCastAbility( abilityX ) and dC > 300 and dC <= 580 and bot:IsFacingLocation( cTgt:GetLocation(), 35 ) then
					bot:Action_UseAbility( abilityX )
					return
				end
			end
		else
			if not J.IsValidHero( cTgt ) or not cTgt:IsAlive() then
				bot._eulComboTarget = nil
			end
		end
	end

	castRDesire = X.ConsiderR()
	if castRDesire > 0 then
		J.SetQueuePtToINT( bot, false )
		local bkb = J.IsItemAvailable('item_black_king_bar')
		if bkb ~= nil and bkb:IsFullyCastable() and not bot:IsMagicImmune() and #J.GetEnemiesNearLoc(bot:GetLocation(), 1050) >= 2 then
			bot:ActionQueue_UseAbility( bkb )
		end
		bot:ActionQueue_UseAbility( abilityR )
		return
	end
	if J.CanCastAbility(abilityR) and J.Utils.IsTruelyInvisible(bot) then return end
	castXDesire = X.Consider( abilityX, 450 )
	if castXDesire > 0 then J.SetQueuePtToINT( bot, true ); bot:ActionQueue_UseAbility( abilityX ); return end
	castCDesire = X.Consider( abilityC, 700 )
	if castCDesire > 0 then J.SetQueuePtToINT( bot, true ); bot:ActionQueue_UseAbility( abilityC ); return end
	castZDesire = X.Consider( abilityZ, 200 )
	if castZDesire > 0 then J.SetQueuePtToINT( bot, true ); bot:ActionQueue_UseAbility( abilityZ ); return end

	-- Turn-and-Raze: actively face enemy heroes (up to 880u C-Raze, outranging 670u Lina!)
	-- as well as laning waves (Lv5+ fast-shove -> Mid camp) & neutral camps instead of only
	-- casting when SF happens to already face the target!
	if X.TryTurnAndRaze() then
		return
	end
	
	FeastOfSoulsDesire = X.ConsiderFeastOfSouls()
	if FeastOfSoulsDesire > 0
	then
		J.SetQueuePtToINT(bot, false)
		bot:ActionQueue_UseAbility(FeastOfSouls)
		return
	end
end

function X.ConsiderR()
	-- the ult can be used for dealing with dmg or retreating like when hp is low.
	if not J.CanCastAbility(abilityR)
	then
		return 0
	end

	-- less souls = no fear
	local nSoulCount = GetSoulCount()
	-- if less souls and have sufficient hp, dont use ult yet. may collect more souls or use ult for retreating.
	if nSoulCount < 10 and nHP > 0.5 then return 0 end

	local nEnemysHerosInLong	 = J.GetEnemyList( bot, 1200 )
	local nEnemysHerosInSkillRange = J.GetEnemyList( bot, 900 )
	local nEnemysHerosNearby	 = J.GetEnemyList( bot, 500 )

	for _, enemy in pairs( GetUnitList( UNIT_LIST_ENEMY_HEROES ) or {} ) do
		if enemy ~= nil and not enemy:IsNull() and enemy:IsHero() and enemy:IsAlive() and enemy:CanBeSeen()
		and not J.IsSuspiciousIllusion( enemy ) and GetUnitToUnitDistance( bot, enemy ) <= 350 then
			local cycloneTime = math.max(
				J.GetModifierTime( enemy, "modifier_eul_cyclone" ),
				J.GetModifierTime( enemy, "modifier_wind_waker" ),
				J.GetModifierTime( enemy, "modifier_brewmaster_storm_cyclone" )
			)
			if ((cycloneTime > 0 and cycloneTime <= 1.72 and cycloneTime >= 1.00 and GetUnitToUnitDistance( bot, enemy ) <= 220)
				or J.Utils.IsTruelyInvisible(bot))
			and enemy:GetHealth() > 450 then
				return BOT_ACTION_DESIRE_HIGH
			end
		end
	end

	-- Defensive retreat fear when enemies close in
	if J.IsRetreating( bot )
		and nSoulCount >= 10
		and not J.Utils.IsTruelyInvisible( bot )
	then
		local nCloseThreat = 0
		local nMidThreat = 0
		for _, enemy in pairs( nEnemysHerosInSkillRange )
		do
			if J.IsValidHero( enemy )
				and not J.IsSuspiciousIllusion( enemy )
				and J.CanCastOnNonMagicImmune( enemy )
				and not J.IsDisabled( enemy )
			then
				local nDist = GetUnitToUnitDistance( bot, enemy )
				if nDist <= 450 then
					nCloseThreat = nCloseThreat + 1
				end
				if nDist <= 600 then
					nMidThreat = nMidThreat + 1
				end
			end
		end
		if ( nCloseThreat >= 1 and nHP < 0.45 and bot:WasRecentlyDamagedByAnyHero( 2.0 ) )
			or ( nMidThreat >= 2 and nHP < 0.65 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Ally-peel fear when an enemy dives a low-HP ally nearby
	if nSoulCount >= 10
		and not J.Utils.IsTruelyInvisible( bot )
		and #nEnemysHerosInSkillRange >= 1
	then
		local nAllies = J.GetNearbyHeroes( bot, 600, false, BOT_MODE_NONE )
		for _, ally in pairs( nAllies )
		do
			if ally ~= bot
				and J.IsValidHero( ally )
				and not ally:IsIllusion()
				and J.GetHP( ally ) < 0.45
				and ( J.IsRetreating( ally ) or ally:WasRecentlyDamagedByAnyHero( 2.0 ) )
			then
				for _, enemy in pairs( nEnemysHerosInSkillRange )
				do
					if J.IsValidHero( enemy )
						and not J.IsSuspiciousIllusion( enemy )
						and J.CanCastOnNonMagicImmune( enemy )
						and not J.IsDisabled( enemy )
						and GetUnitToUnitDistance( bot, enemy ) <= 600
						and GetUnitToUnitDistance( ally, enemy ) <= 500
					then
						return BOT_ACTION_DESIRE_HIGH
					end
				end
			end
		end
	end

	if J.IsInTeamFight( bot, 1100 ) or J.IsGoingOnSomeone( bot ) or J.IsDefending( bot ) or (nHP < 0.48 and bot:WasRecentlyDamagedByAnyHero( 2.0 ))
	then
		if #nEnemysHerosInSkillRange >= 3
			or ( #nEnemysHerosNearby >= 1 and #nEnemysHerosInSkillRange >= 2 )
			or ( J.IsDefending( bot ) and #nEnemysHerosInSkillRange >= 2 )
			or ( #nEnemysHerosInLong >= 3 and #nEnemysHerosInSkillRange >= 2 )
			or ( #nEnemysHerosInLong >= 4 and #nEnemysHerosNearby >= 1 )
			or ( nHP < 0.48 and #nEnemysHerosInSkillRange >= 2 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		local nAoe = bot:FindAoELocation( true, true, bot:GetLocation(), 100, 850, 1.67, 0 )
		if nAoe.count >= 3
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		local npcTarget = J.GetProperTarget( bot )
		local eulItem = J.IsItemAvailable('item_cyclone') or J.IsItemAvailable('item_wind_waker')
		-- Only withhold raw Requiem for Eul-Requiem in isolated 1v1 when Eul is castable & target is within Eul walk range!
		local hasReadyEul = (eulItem ~= nil and eulItem:IsFullyCastable()
			and #nEnemysHerosInLong <= 1
			and bot:GetMana() >= (abilityR:GetManaCost() + eulItem:GetManaCost())
			and nHP >= 0.48)
		if not hasReadyEul
			and J.IsValidHero( npcTarget )
			and J.CanCastOnNonMagicImmune( npcTarget )
			and not J.IsDisabled( npcTarget )
			and GetUnitToUnitDistance( npcTarget, bot ) <= 520
			and (npcTarget:GetHealth() > 500 or nHP < 0.45)
		then
			return BOT_ACTION_DESIRE_HIGH
		end

	end

	return 0
end


function X.Consider( nAbility, nDistance )

	if not J.CanCastAbility(nAbility) then
		return BOT_ACTION_DESIRE_NONE, 0
	end

	local nRadius	 = 248
	local nCastLocation = J.GetFaceTowardDistanceLocation( bot, nDistance )
	local nCastPoint = nAbility:GetCastPoint()
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nSkillLV	 = nAbility:GetLevel()
	local nSoulCount = GetSoulCount()
	local nDamage	 = nAbility:GetSpecialValueInt( 'shadowraze_damage' ) + nAbility:GetSpecialValueInt( 'damage_per_soul' ) * nSoulCount
	local nBonus	 = nAbility:GetSpecialValueInt( 'stack_bonus_damage' )
	local keyWord	 = "ranged"
	local nEnemyHeroes = J.GetNearbyHeroes(bot, 1000, true, BOT_MODE_NONE )
	local npcTarget = J.GetProperTarget( bot )

	if J.IsValidHero( npcTarget )
		and J.CanCastOnNonMagicImmune( npcTarget )
		and X.IsUnitNearLoc( npcTarget, nCastLocation, nRadius - 20, nCastPoint )
		and ( not (J.IsLaning(bot) and nSkillLV == 1 and nMP <= 0.72 and J.GetModifierCount(npcTarget, "modifier_nevermore_shadowraze_debuff") == 0)
			or X.IsUnitCanBeKill( npcTarget, nDamage, nBonus, nCastPoint ) )
		and ( not ( bot:GetMana() <= nKeepMana * ( 1 - nSkillLV/4 ) )
				or X.IsUnitCanBeKill( npcTarget, nDamage, nBonus, nCastPoint )
				or npcTarget:HasModifier("modifier_nevermore_requiem_fear") )
	then
		return BOT_ACTION_DESIRE_HIGH
	end

	for _, enemy in pairs( nEnemyHeroes )
	do
		if J.IsValidHero( enemy )
			and J.CanCastOnNonMagicImmune( enemy )
			and X.IsUnitNearLoc( enemy, nCastLocation, nRadius - 30, nCastPoint )
			and ( not (J.IsLaning(bot) and nSkillLV == 1 and nMP <= 0.72 and J.GetModifierCount(enemy, "modifier_nevermore_shadowraze_debuff") == 0)
				or X.IsUnitCanBeKill( enemy, nDamage, nBonus, nCastPoint ) )
			and ( not ( bot:GetMana() <= nKeepMana * ( 1 - nSkillLV/4 ) )
			or X.IsUnitCanBeKill( enemy, nDamage, nBonus, nCastPoint )
			or enemy:HasModifier("modifier_nevermore_requiem_fear") )
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- Laning phase: Core secures single ranged/siege/flagbearer CS; pos 4/5 yields when an allied core is within 1200
	if J.IsLaning( bot )
	then
		local bCore = J.IsCore( bot )
		if bCore or not J.IsThereNonSelfCoreNearby( 1200 )
		then
			local nLaneCreeps = bot:GetNearbyLaneCreeps( 1000, true )
			local keyCount = 0
			local nKillCount = 0
			for _, creep in pairs( nLaneCreeps )
			do
				if J.IsValid( creep )
					and not creep:HasModifier( "modifier_fountain_glyph" )
					and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
					and X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nKillCount = nKillCount + 1
					if J.IsKeyWordUnit( keyWord, creep )
						or J.IsKeyWordUnit( "siege", creep )
						or J.IsKeyWordUnit( "flagbearer", creep )
					then
						keyCount = keyCount + 1
					end
				end
			end
			if keyCount >= 1 and ( ( bCore and nMP > 0.25 ) or nMP > 0.40 )
			then
				return BOT_ACTION_DESIRE_HIGH
			end
			if nKillCount >= 2 and ( ( bCore and nMP > 0.25 ) or nMP > 0.45 )
			then
				return BOT_ACTION_DESIRE_HIGH
			end
			-- Lv3+ Core fast wave-shove with Shadowraze (Raze Lv2+ @38% MP, Lv3+ @30% MP) to build souls & control runes
			if bCore and ((nSkillLV >= 3 and nMP > 0.30) or (nSkillLV >= 2 and nMP > 0.38)) then
				local nHurtCount = 0
				for _, creep in pairs( nLaneCreeps ) do
					if J.IsValid( creep ) and not creep:HasModifier( "modifier_fountain_glyph" )
					and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint ) then
						nHurtCount = nHurtCount + 1
					end
				end
				if nHurtCount >= 3 or ( nHurtCount >= 2 and nMP > 0.45 ) then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
		return 0
	end

	-- Desire-authorized farming: trust Desire layer so pos 1-5 clear neutral camps and lane waves freely
	if J.IsFarming( bot ) and nMP > 0.18 then
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps( 1000 )
		local nNeutralHurt = 0
		local nNeutralKill = 0
		for _, creep in pairs( nNeutralCreeps )
		do
			if J.IsValid( creep )
				and not creep:IsMagicImmune()
				and ( creep:GetMagicResist() < 0.7 or nMP > 0.6 )
				and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
			then
				nNeutralHurt = nNeutralHurt + 1
				if X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nNeutralKill = nNeutralKill + 1
				end
			end
		end
		if nNeutralHurt >= 2 or nNeutralKill >= 1 or ( nNeutralHurt >= 1 and nMP > 0.35 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		local nFarmLaneCreeps = bot:GetNearbyLaneCreeps( 1000, true )
		local nLaneHurt = 0
		local nLaneKill = 0
		for _, creep in pairs( nFarmLaneCreeps )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
			then
				nLaneHurt = nLaneHurt + 1
				if X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nLaneKill = nLaneKill + 1
				end
			end
		end
		if nLaneKill >= 1 or nLaneHurt >= 2
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	if not J.IsRetreating( bot )
	then
		local nEnemysCreeps = bot:GetNearbyCreeps( 1200, true )
		local tableLaneCreeps = bot:GetNearbyLaneCreeps( nDistance + nRadius * 1.5, true )
		local nCanHurtCount = 0
		local nCanKillCount = 0
		for _, creep in pairs( nEnemysCreeps )
		do
			if J.IsValid( creep )
				and not creep:HasModifier( "modifier_fountain_glyph" )
				and ( creep:GetMagicResist() < 0.4 or nMP > 0.9 )
				and X.IsUnitNearLoc( creep, nCastLocation, nRadius, nCastPoint )
			then
				nCanHurtCount = nCanHurtCount + 1
				if X.IsUnitCanBeKill( creep, nDamage, nBonus, nCastPoint )
				then
					nCanKillCount = nCanKillCount + 1
				end
			end
		end

		if nEnemyHeroes[1] == nil
		then
			if ( nCanHurtCount >= 4 and nMP > 0.45 )
				or ( nCanHurtCount >= 3 and nMP > 0.55 )
				or ( nCanKillCount >= 2 and nCanHurtCount == #tableLaneCreeps )
				or ( nCanHurtCount >= 2 and nMP > 0.7 and #nEnemysCreeps == 2 )
				or ( nCanHurtCount >= 2 and nLV > 24 and #nEnemysCreeps == 2 and J.IsAllowedToSpam( bot, 180 ) )
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end

		if nCanKillCount >= 2 and ( nCanHurtCount == #tableLaneCreeps or nMP > 0.65 )
		then
			return BOT_ACTION_DESIRE_HIGH
		end

		if nCanKillCount >= 3
		then
			--可击杀3小兵
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return 0
end

function X.PickMatchingRaze( dist )
	local razes = {
		{ ab = abilityC, d = 700 },
		{ ab = abilityX, d = 450 },
		{ ab = abilityZ, d = 200 },
	}
	local bestAb, bestErr = nil, 999
	for i = 1, 3 do
		local r = razes[i]
		if J.CanCastAbility( r.ab ) then
			local err = math.abs( dist - r.d )
			if err <= 185 and err < bestErr then
				bestErr = err
				bestAb = r.ab
			end
		end
	end
	return bestAb
end

function X.TryTurnAndRaze()
	local now = DotaTime()
	if now - (bot._sfTurnRazeAt or -100) < 0.42 then return false end
	if not (J.CanCastAbility( abilityZ ) or J.CanCastAbility( abilityX ) or J.CanCastAbility( abilityC )) then
		return false
	end

	local botLoc = bot:GetLocation()
	local nSoulCount = GetSoulCount()
	local refAb = abilityX or abilityZ or abilityC
	local nSkillLV = refAb and refAb:GetLevel() or 1
	local nBaseDmg = (refAb and refAb:GetSpecialValueInt( 'shadowraze_damage' ) or 90)
		+ (refAb and refAb:GetSpecialValueInt( 'damage_per_soul' ) or 0) * nSoulCount
	local nBonus = refAb and refAb:GetSpecialValueInt( 'stack_bonus_damage' ) or 50
	local razeCost = refAb and refAb:GetManaCost() or 75

	-- 1. Enemy Hero Turn-and-Raze (harass, stack-combo, & teamfight burst up to 885u; survival-guarded vs outnumbered dives)
	local nEnemies = J.GetNearbyHeroes( bot, 920, true, BOT_MODE_NONE ) or {}
	local nAlliesNear = J.GetAlliesNearLoc( botLoc, 1200 ) or {}
	local bOutnumbered = (#nEnemies >= #nAlliesNear + 1)
	local bUnderEnemyTower = #(bot:GetNearbyTowers( 840, true ) or {}) > 0
	local bRetreating = J.IsRetreating( bot )
	local bActiveFight = J.IsGoingOnSomeone( bot ) or J.IsInTeamFight( bot, 1200 )
	local bestHero, bestHeroAb, bestHeroLoc, bestHeroScore = nil, nil, nil, -1
	for _, enemy in pairs( nEnemies ) do
		if J.IsValidHero( enemy ) and not J.IsSuspiciousIllusion( enemy )
		and J.CanCastOnNonMagicImmune( enemy ) then
			local predLoc = J.GetCorrectLoc( enemy, 0.62 )
			local dPred = GetUnitToLocationDistance( bot, predLoc )
			local facing = bot:IsFacingLocation( predLoc, 22 )
			local effDist = facing and dPred or math.max( 120, dPred - 28 )
			local ab = X.PickMatchingRaze( effDist )
			if ab ~= nil then
				local stacks = J.GetModifierCount( enemy, "modifier_nevermore_shadowraze_debuff" )
				local canKill = X.IsUnitCanBeKill( enemy, nBaseDmg, nBonus, 0.62 )
				local manaOk = canKill or stacks >= 1
					or (bot:GetMana() >= razeCost + nKeepMana * (nLV >= 6 and 0.65 or 0))
				local safeRange = (dPred >= 420) or bActiveFight or (not bUnderEnemyTower and nHP >= 0.48)
				local lv1SaveForCS = J.IsLaning( bot ) and nSkillLV == 1 and not canKill and stacks == 0 and nMP <= 0.72
				local safeToTurn = (not lv1SaveForCS) and ((canKill and (not bRetreating or (#nEnemies <= 1 and dPred <= 560)))
					or (bActiveFight and not bRetreating and not bUnderEnemyTower and nHP >= 0.34)
					or (not bRetreating and not bOutnumbered and not bUnderEnemyTower
						and ((nHP >= 0.44 and safeRange) or (stacks >= 1 and nHP >= 0.36 and dPred >= 380))))
				if manaOk and safeToTurn then
					local sc = (canKill and 1000 or 0) + stacks * 240 + (1.0 - J.GetHP( enemy )) * 200 - dPred * 0.1
					if sc > bestHeroScore then
						bestHeroScore = sc
						bestHero = enemy
						bestHeroAb = ab
						bestHeroLoc = predLoc
					end
				end
			end
		end
	end

	if bestHero ~= nil and bestHeroAb ~= nil and bestHeroLoc ~= nil then
		bot._sfTurnRazeAt = now
		if bot:IsFacingLocation( bestHeroLoc, 22 ) then
			J.SetQueuePtToINT( bot, true )
			bot:ActionQueue_UseAbility( bestHeroAb )
		else
			bot:Action_MoveToLocation( J.VectorTowards( botLoc, bestHeroLoc, 24 ) )
			bot:ActionQueue_UseAbility( bestHeroAb )
		end
		return true
	end

	-- Never block farming/pushing Shadowraze just because SF is mid-autoattack (1503); only preserve laning LH swings!
	local bLaningAtk = J.IsLaning( bot ) and bot.GetAnimActivity and bot:GetAnimActivity() == 1503
	if bRetreating or bOutnumbered or nHP < (J.IsFarming( bot ) and 0.22 or 0.30) or bLaningAtk then return false end

	-- 2. Laning (Core Lv5+ fast wave-shove or ranged/2-creep CS) & Farming (neutral camp + wave clear)
	local bCore = J.IsCore( bot )
	local creepPool = nil
	local minCluster = 3
	if J.IsFarming( bot ) and nMP > 0.18 then
		local neutrals = bot:GetNearbyNeutralCreeps( 880 ) or {}
		local lanes = bot:GetNearbyLaneCreeps( 880, true ) or {}
		creepPool = (#neutrals > 0) and neutrals or lanes
		minCluster = (#neutrals > 0 and nMP > 0.28) and 1 or 2
	elseif (J.IsPushing( bot ) or J.IsDefending( bot )) and nMP > 0.22 then
		creepPool = bot:GetNearbyLaneCreeps( 880, true ) or {}
		minCluster = (nMP > 0.32) and 2 or 3
	elseif J.IsLaning( bot ) and (bCore or not J.IsThereNonSelfCoreNearby( 1200 )) and nMP > 0.28 then
		creepPool = bot:GetNearbyLaneCreeps( 880, true ) or {}
		minCluster = (bCore and (nSkillLV >= 3 or (nSkillLV >= 2 and nMP > 0.38))) and 3 or 99
	end

	if creepPool ~= nil and #creepPool > 0 then
		local validCreeps = {}
		local killClusterTarget = nil
		for _, c in pairs( creepPool ) do
			if J.IsValid( c ) and not c:HasModifier( "modifier_fountain_glyph" ) and not c:IsMagicImmune() then
				validCreeps[#validCreeps + 1] = c
				if J.IsLaning( bot ) and X.IsUnitCanBeKill( c, nBaseDmg, nBonus, 0.60 )
				and (J.IsKeyWordUnit( "ranged", c ) or J.IsKeyWordUnit( "siege", c ) or J.IsKeyWordUnit( "flagbearer", c )) then
					killClusterTarget = c:GetLocation()
				end
			end
		end
		local aimLoc = nil
		if #validCreeps >= minCluster then
			local cLoc = J.GetCenterOfUnits( validCreeps )
			local hitCnt = 0
			for _, c in ipairs( validCreeps ) do
				if GetUnitToLocationDistance( c, cLoc ) <= 235 then hitCnt = hitCnt + 1 end
			end
			if hitCnt >= minCluster then aimLoc = cLoc end
		end
		if aimLoc == nil and killClusterTarget ~= nil then
			aimLoc = killClusterTarget
		end
		if aimLoc ~= nil then
			local dAim = GetUnitToLocationDistance( bot, aimLoc )
			local facing = bot:IsFacingLocation( aimLoc, 22 )
			local ab = X.PickMatchingRaze( facing and dAim or math.max( 120, dAim - 28 ) )
			if ab ~= nil then
				bot._sfTurnRazeAt = now
				if facing then
					J.SetQueuePtToINT( bot, true )
					bot:ActionQueue_UseAbility( ab )
				else
					bot:Action_MoveToLocation( J.VectorTowards( botLoc, aimLoc, 28 ) )
					bot:ActionQueue_UseAbility( ab )
				end
				return true
			end
		end
	end

	return false
end

function X.ConsiderFeastOfSouls()
	if not J.CanCastAbility(FeastOfSouls)
	then
		return BOT_ACTION_DESIRE_NONE
	end

	local nAttackRange = bot:GetAttackRange()
	local nManaAfter = J.GetManaAfter(FeastOfSouls:GetManaCost())

	if J.IsGoingOnSomeone(bot) or J.IsInTeamFight(bot, 1000) or J.IsDefending(bot)
	then
		if J.IsValidTarget(botTarget)
        and J.IsInRange(bot, botTarget, nAttackRange + 140)
        and not J.IsSuspiciousIllusion(botTarget)
        and not botTarget:HasModifier('modifier_abaddon_borrowed_time')
        and not botTarget:HasModifier('modifier_dazzle_shallow_grave')
        and not botTarget:HasModifier('modifier_necrolyte_reapers_scythe')
		then
            local nInRangeAlly = J.GetNearbyHeroes(botTarget, 1200, true, BOT_MODE_NONE)
            local nInRangeEnemy = J.GetNearbyHeroes(botTarget, 1200, false, BOT_MODE_NONE)

            if nInRangeAlly ~= nil and nInRangeEnemy ~= nil
            and (#nInRangeAlly + 1 >= #nInRangeEnemy or J.IsInTeamFight(bot, 1000))
            then
                return BOT_ACTION_DESIRE_HIGH
            end
		end
	end

    if J.IsFarming(bot)
	and nManaAfter > 0.3
    then
        if J.IsAttacking(bot)
        then
            local nNeutralCreeps = bot:GetNearbyNeutralCreeps(1000)
            if nNeutralCreeps ~= nil
            and (#nNeutralCreeps >= 3
                or (#nNeutralCreeps >= 2 and J.IsValid(nNeutralCreeps[1]) and nNeutralCreeps[1]:IsAncientCreep()))
            then
				return BOT_ACTION_DESIRE_HIGH
            end

            local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1000, true)
            if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
            then
				return BOT_ACTION_DESIRE_HIGH
            end
        end
    end

    if J.IsPushing(bot) or J.IsDefending(bot)
    then
        local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(1000, true)

        if nEnemyLaneCreeps ~= nil and #nEnemyLaneCreeps >= 4
		and nInRangeEnemy ~= nil and #nInRangeEnemy == 0
		and nManaAfter > 0.3
        then
			return BOT_ACTION_DESIRE_HIGH
        end

		if J.IsValidBuilding(botTarget)
		and J.CanBeAttacked(botTarget)
		and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
    end

	if J.IsDoingRoshan(bot) or J.IsDoingTormentor(bot)
	then
		if (J.IsRoshan(botTarget) or J.IsTormentor(botTarget))
        and J.IsInRange(bot, botTarget, nAttackRange)
        and J.IsAttacking(bot)
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

function X.IsUnitNearLoc( nUnit, vLoc, nRange, nDely )

	if GetUnitToLocationDistance( nUnit, vLoc ) > 250
	then
		return false
	end

	local nMoveSta = nUnit:GetMovementDirectionStability()
	if nMoveSta < 0.98 then nRange = nRange - 14 end
	if nMoveSta < 0.91 then nRange = nRange - 26 end
	if nMoveSta < 0.81 then nRange = nRange - 30 end

	local fLoc = J.GetCorrectLoc( nUnit, nDely )
	if J.GetLocationToLocationDistance( fLoc, vLoc ) < nRange
	then
		return true
	end

	return false

end


function X.IsUnitCanBeKill( nUnit, nDamage, nBonus, nCastPoint )
	local nDamageType = DAMAGE_TYPE_MAGICAL
	local nStack = J.GetModifierCount( nUnit, "modifier_nevermore_shadowraze_debuff" )

	local nRealDamage = nDamage + nStack * nBonus

	return J.WillKillTarget( nUnit, nRealDamage, nDamageType, nCastPoint )

end


return X
-- dota2jmz@163.com QQ:2462331592..
