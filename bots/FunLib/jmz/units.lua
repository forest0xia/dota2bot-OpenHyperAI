local M = {}

function M.attach( J )

function J.GetUnitAllyCountAroundEnemyTarget( target, nRadius )

	local targetLoc = target:GetLocation()
	local heroCount = J.GetNearbyAroundLocationUnitCount( false, true, nRadius, targetLoc )
	local creepCount = J.GetNearbyAroundLocationUnitCount( false, false, nRadius, targetLoc )

	return heroCount + creepCount

end


--敌军生物数量
function J.GetAroundTargetEnemyUnitCount( target, nRadius )
	local targetLoc = target:GetLocation()
	return J.GetAroundTargetLocEnemyUnitCount( targetLoc, nRadius )
end

function J.GetAroundTargetLocEnemyUnitCount( targetLoc, nRadius )
	local heroCount = J.GetNearbyAroundLocationUnitCount( true, true, nRadius, targetLoc )
	local creepCount = J.GetNearbyAroundLocationUnitCount( true, false, nRadius, targetLoc )
	return heroCount + creepCount
end

--敌军英雄数量
function J.GetAroundTargetEnemyHeroCount( target, nRadius )

	return J.GetNearbyAroundLocationUnitCount( true, true, nRadius, target:GetLocation() )

end


--通用数量
function J.GetNearbyAroundLocationUnitCount( bEnemy, bHero, nRadius, vLoc )
	-- local cacheKey = 'GetNearbyAroundLocationUnitCount'..tostring(nRadius) ..'-'..tostring(bEnemy)..'-'..tostring(bHero)..'-'..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local nCount = 0

	if bHero
	then
		if bEnemy then
			nCount = #J.GetEnemiesNearLoc(vLoc, nRadius)
		else
			nCount = #J.GetAlliesNearLoc( vLoc, nRadius )
		end
	else
		if bEnemy then
			for _, unit in pairs(GetUnitList(UNIT_LIST_ENEMIES))
			do
				if J.IsValid(unit)
				and GetUnitToLocationDistance(unit, vLoc) <= nRadius
				then
					nCount = nCount + 1
				end
			end
		else
			for _, unit in pairs(GetUnitList(UNIT_LIST_ALLIES))
			do
				if J.IsValid(unit)
				and GetUnitToLocationDistance(unit, vLoc) <= nRadius
				then
					nCount = nCount + 1
				end
			end
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, nCount)
	return nCount

end


function J.GetAttackEnemysAllyCreepCount( target, nRadius )

	local bot = GetBot()
	local nAllyCreeps = bot:GetNearbyCreeps( nRadius, false )
	local nAttackEnemyCount = 0
	for _, creep in pairs( nAllyCreeps )
	do
		if creep:IsAlive()
			and creep:CanBeSeen()
			and creep:GetAttackTarget() == target
		then
			nAttackEnemyCount = nAttackEnemyCount + 1
		end
	end

	return nAttackEnemyCount

end

function J.GetVulnerableWeakestUnit( bot, bHero, bEnemy, nRadius )
	local unitList = {}
	if bHero
	then
		unitList = J.GetNearbyHeroes(bot, nRadius, bEnemy, BOT_MODE_NONE )
	else
		unitList = bot:GetNearbyLaneCreeps( nRadius, bEnemy )
	end
    return J.GetAttackableWeakestUnitFromList( bot, unitList )
end


function J.GetVulnerableUnitNearLoc( bot, bHero, bEnemy, nCastRange, nRadius, vLoc )

	local unitList = {}
	local weakest = nil
	local weakestHP = 10000

	if bHero
	then
		unitList = J.GetNearbyHeroes(bot, nCastRange, bEnemy, BOT_MODE_NONE )
	else
		unitList = bot:GetNearbyLaneCreeps( nCastRange, bEnemy )
	end

	for _, u in pairs( unitList )
	do
		if GetUnitToLocationDistance( u, vLoc ) < nRadius
			and u:GetHealth() < weakestHP
			and J.CanCastOnNonMagicImmune( u )
		then
			weakest = u
			weakestHP = u:GetHealth()
		end
	end

	return weakest

end


function J.GetAoeEnemyHeroLocation( bot, nCastRange, nRadius, nCount )
	-- local cacheKey = 'GetAoeEnemyHeroLocation'..tostring(bot:GetPlayerID())..'-'..tostring(nCastRange) --..'-'..tostring(nRadius)..'-'..tostring(nCount)
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.2)
	-- if cache ~= nil then return cache end

	local nAoe = bot:FindAoELocation( true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0 )

	if nAoe.count >= nCount
	then
		local nEnemyHeroList = J.GetEnemyList( bot, 1600 )
		local nTrueCount = 0
		for _, enemy in pairs( nEnemyHeroList )
		do
			if GetUnitToLocationDistance( enemy, nAoe.targetloc ) <= nRadius
				and not enemy:IsMagicImmune()
			then
				nTrueCount = nTrueCount + 1
			end
		end

		if nTrueCount >= nCount
		then
			-- J.Utils.SetCachedVars(cacheKey, nAoe.targetloc)
			return nAoe.targetloc
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, nil)
	return nil

end


function J.IsWithoutTarget( bot )

	return bot:CanBeSeen()
			and bot:GetAttackTarget() == nil
			and ( bot:GetTeam() == GetBot():GetTeam() and bot:GetTarget() == nil ) 
end


function J.SetCombatTarget( bot, target, ttl )
	if bot == nil or bot:IsNull() then return end
	if target ~= nil and not target:IsNull() and target:IsAlive() and target:GetTeam() ~= bot:GetTeam() then
		bot._luaCombatTarget = target
		bot._luaCombatTargetUntil = DotaTime() + (ttl or 1.25)
		bot:SetTarget( target )
	else
		bot._luaCombatTarget = nil
		bot._luaCombatTargetUntil = nil
		bot:SetTarget( nil )
	end
end

function J.ClearCombatTarget( bot )
	if bot == nil or bot:IsNull() then return end
	bot._luaCombatTarget = nil
	bot._luaCombatTargetUntil = nil
	bot:SetTarget( nil )
end

function J.GetCombatTarget( bot )
	if bot == nil or bot:IsNull() then return nil end
	local t = bot._luaCombatTarget
	if t ~= nil and not t:IsNull() and t:IsAlive() and t:GetTeam() ~= bot:GetTeam()
	and (bot._luaCombatTargetUntil == nil or DotaTime() <= bot._luaCombatTargetUntil) then
		return t
	end
	return nil
end

function J.GetProperTarget( bot )

	local target = nil
	
	if ( bot:GetTeam() == GetBot():GetTeam() )
	then
		target = J.GetCombatTarget( bot )
		if target == nil then
			target = bot:GetTarget()
		end
	end

	if target == nil and bot:CanBeSeen()
	then
		target = bot:GetAttackTarget()
	end

	if target ~= nil
		and target:GetTeam() == bot:GetTeam()
		and ( target:IsHero() or target:IsBuilding() )
	then
		target = nil
	end

	return target

end


function J.IsAllyCanKill( target )
	-- local cacheKey = 'IsAllyCanKill'..tostring(target:GetPlayerID())
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	if target:GetHealth() / target:GetMaxHealth() > 0.38
	then
		-- J.Utils.SetCachedVars(cacheKey, false)
		return false
	end

	local nTotalDamage = 0
	local nDamageType = DAMAGE_TYPE_PHYSICAL
	local nTeamMember = GetTeamPlayers( GetTeam() )
	for i = 1, #nTeamMember
	do
		local ally = GetTeamMember( i )
		if ally ~= nil and ally:IsAlive() and ally:CanBeSeen()
			and ( ally:GetAttackTarget() == target )
			and GetUnitToUnitDistance( ally, target ) <= ally:GetAttackRange() + 50
		then
			nTotalDamage = nTotalDamage + ally:GetAttackDamage()
		end
	end

	nTotalDamage = nTotalDamage * 2.44 + J.GetAttackProjectileDamageByRange( target, 1200 )

	if J.CanKillTarget( target, nTotalDamage, nDamageType )
	then
		-- J.Utils.SetCachedVars(cacheKey, true)
		return true
	end

	-- J.Utils.SetCachedVars(cacheKey, false)
	return false

end


function J.IsOtherAllyCanKillTarget( bot, target )
	-- local cacheKey = 'IsOtherAllyCanKillTarget'..tostring(target:GetPlayerID())
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	if not J.IsValid(target) then
		-- J.Utils.SetCachedVars(cacheKey, false)
		return false
	end

	if target:GetHealth() / target:GetMaxHealth() > 0.38
	then
		-- J.Utils.SetCachedVars(cacheKey, false)
		return false
	end

	local nTotalDamage = 0
	local nDamageType = DAMAGE_TYPE_PHYSICAL
	local nTeamMember = GetTeamPlayers( GetTeam() )

	for i = 1, #nTeamMember
	do
		local ally = GetTeamMember( i )
		if J.IsValidTarget(ally)
			and ally ~= bot
			and not J.IsDisabled( ally )
			and ally:GetHealth() / ally:GetMaxHealth() > 0.15
			and ally:IsFacingLocation( target:GetLocation(), 20 )
			and GetUnitToUnitDistance( ally, target ) <= ally:GetAttackRange() + 50
		then
			local allyTarget = J.GetProperTarget( ally )
			if allyTarget == nil or allyTarget == target or J.IsHumanPlayer( ally )
			then
				local allyDamageTime = J.IsHumanPlayer( ally ) and 6.0 or 2.0
				nTotalDamage = nTotalDamage + ally:GetEstimatedDamageToTarget( true, target, allyDamageTime, DAMAGE_TYPE_PHYSICAL )
			end
		end
	end

	if nTotalDamage > target:GetHealth()
	then
		-- J.Utils.SetCachedVars(cacheKey, true)
		return true
	end

	-- J.Utils.SetCachedVars(cacheKey, false)
	return false
end


function J.GetRetreatingAlliesNearLoc( vLoc, nRadius )
	-- local cacheKey = 'GetRetreatingAlliesNearLoc'..tostring(nRadius) ..tostring(J.ToNearest500(vLoc.x))..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local allies = {}
	for i = 1, #GetTeamPlayers( GetTeam() )
	do
		local member = GetTeamMember( i )
		if member ~= nil
			and member:IsAlive()
			and GetUnitToLocationDistance( member, vLoc ) <= nRadius
			and J.IsRetreating( member )
		then
			table.insert( allies, member )
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, allies)

	return allies

end

function J.GetAlliesNearLoc( vLoc, nRadius )
	local allies = {}
	if vLoc == nil or nRadius == nil then return allies end
	-- local cacheKey = 'GetAlliesNearLoc'..tostring(nRadius) ..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	for i = 1, #GetTeamPlayers( GetTeam() )
	do
		local member = GetTeamMember( i )
		if member ~= nil
			and member:IsAlive()
			and GetUnitToLocationDistance( member, vLoc ) <= nRadius
		then
			table.insert( allies, member )
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, allies)

	return allies

end

function J.GetEnemiesNearLoc(vLoc, nRadius)
	-- local cacheKey = 'GetEnemiesNearLoc'..tostring(nRadius) ..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local enemies = {}
	if vLoc == nil or nRadius == nil then return enemies end
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if J.IsValidHero(enemyHero)
		and GetUnitToLocationDistance(enemyHero, vLoc) <= nRadius
		and not J.IsSuspiciousIllusion(enemyHero)
		and not J.IsMeepoClone(enemyHero)
		and not enemyHero:HasModifier('modifier_arc_warden_tempest_double')
		then
			table.insert(enemies, enemyHero)
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, enemies)

	return enemies
end

function J.GetAnyEnemiesNearLoc(vLoc, nRadius)
	-- local cacheKey = 'GetAnyEnemiesNearLoc'..tostring(nRadius) ..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local enemies = {}
	if vLoc == nil or nRadius == nil then return enemies end
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if J.IsValidHero(enemyHero)
		and GetUnitToLocationDistance(enemyHero, vLoc) <= nRadius
		then
			table.insert(enemies, enemyHero)
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, enemies)

	return enemies
end

function J.GetIllusionsNearLoc(vLoc, nRadius)
	-- local cacheKey = 'GetIllusionsNearLoc'..tostring(nRadius) ..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local illusions = {}
	for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
	do
		if J.IsValidHero(enemyHero)
		and GetUnitToLocationDistance(enemyHero, vLoc) <= nRadius
		and J.IsSuspiciousIllusion(enemyHero)
		and not J.IsMeepoClone(enemyHero)
		then
			table.insert(illusions, enemyHero)
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, illusions)

	return illusions
end


function J.IsAllyHeroBetweenAllyAndEnemy( hAlly, hEnemy, vLoc, nRadius )

	local vStart = hAlly:GetLocation()
	local vEnd = vLoc
	local heroList = J.GetNearbyHeroes( hAlly, 1600, false, BOT_MODE_NONE )
	for i, hero in pairs( heroList )
	do
		if hero ~= hAlly
		then
			local tResult = PointToLineDistance( vStart, vEnd, hero:GetLocation() )
			if tResult ~= nil
				and tResult.within
				and tResult.distance <= nRadius + 50
			then
				return true
			end
		end
	end

	heroList = J.GetNearbyHeroes( hEnemy, 1600, true, BOT_MODE_NONE )
	for i, hero in pairs( heroList )
	do
		if hero ~= hAlly
		then
			local tResult = PointToLineDistance( vStart, vEnd, hero:GetLocation() )
			if tResult ~= nil
				and tResult.within
				and tResult.distance <= nRadius + 50
			then
				return true
			end
		end
	end

	return false

end

function J.IsUnderLongDurationStun(enemyHero)
    return enemyHero:HasModifier('modifier_bane_fiends_grip')
    or enemyHero:HasModifier('modifier_legion_commander_duel')
    or enemyHero:HasModifier('modifier_enigma_black_hole_pull')
    or enemyHero:HasModifier('modifier_faceless_void_chronosphere_freeze')
    or enemyHero:HasModifier('modifier_magnataur_reverse_polarity')
    or enemyHero:HasModifier('modifier_tidehunter_ravage')
	or enemyHero:HasModifier('modifier_winter_wyvern_winters_curse_aura')
end

function J.IsExistInTable( u, tUnit )

	for _, t in pairs( tUnit )
	do
		if u == t
		then
			return true
		end
	end

	return false

end


function J.CombineTwoTable( tableA, tableB )

	local targetTable = tableA
	local Num = #tableA

	for i, u in pairs( tableB )
	do
		targetTable[Num + i] = u
	end

	return targetTable
end


function J.GetInvUnitInLocCount( bot, nRadius, nFindRadius, vLocation, pierceImmune )

	local nUnits = 0
	if nRadius > 1600 then nRadius = 1600 end
	local unitList = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE )
	for _, u in pairs( unitList ) do
		if ( ( pierceImmune and J.CanCastOnMagicImmune( u ) )
			 or ( not pierceImmune and J.CanCastOnNonMagicImmune( u ) ) )
			and GetUnitToLocationDistance( u, vLocation ) <= nFindRadius
		then
			nUnits = nUnits + 1
		end
	end

	return nUnits

end


function J.GetInLocLaneCreepCount( bot, nRadius, nFindRadius, vLocation )

	local nUnits = 0
	if nRadius > 1600 then nRadius = 1600 end
	local unitList = bot:GetNearbyLaneCreeps( nRadius, true )
	for _, u in pairs( unitList ) do
		if GetUnitToLocationDistance( u, vLocation ) <= nFindRadius
		then
			nUnits = nUnits + 1
		end
	end

	return nUnits

end


function J.GetInvUnitCount( pierceImmune, unitList )

	local nUnits = 0
	if unitList ~= nil
	then
		for _, u in pairs( unitList )
		do
			if ( pierceImmune and J.CanCastOnMagicImmune( u ) )
				or ( not pierceImmune and J.CanCastOnNonMagicImmune( u ) )
			then
				nUnits = nUnits + 1
			end
		end
	end

	return nUnits

end

function J.HasHealingItem(bot)
	return (J.HasItem(bot, "item_tango") or bot:HasModifier("modifier_tango_heal"))
		or (J.HasItem(bot, "item_flask") or bot:HasModifier("modifier_flask_healing"))
		or (J.HasItem(bot, "item_bottle") or bot:HasModifier("modifier_bottle_regeneration"))
end

function J.ShouldGoFarmDuringLaning(bot)
	-- laning is too hard for the bot, try go farming somewhere else.
	local lane = bot:GetAssignedLane()
	return J.IsInLaningPhase()
	and GetHeroDeaths(bot:GetPlayerID()) >= 4
	and (GetHeroKills(bot:GetPlayerID()) == 0 or GetHeroKills(bot:GetPlayerID()) / GetHeroDeaths(bot:GetPlayerID()) < 0.5)
	and J.IsCore(bot)
	and bot:GetLevel() >= 4
	and bot:GetLevel() < 10
	and J.GetEnemyCountInLane(lane) >= 1
end

--------------------------------------------------ew functions 2018.12.7

function J.GetDistanceFromEnemyFountain( bot )

	local EnemyFountain = J.GetEnemyFountain()
	local Distance = GetUnitToLocationDistance( bot, EnemyFountain )

	return Distance

end


function J.GetDistanceFromAllyFountain( bot )

	local OurFountain = J.GetTeamFountain()
	local Distance = GetUnitToLocationDistance( bot, OurFountain )

	return Distance

end


function J.GetDistanceFromAncient( bot, bEnemy )

	local targetAncient = GetAncient( GetTeam() )

	if bEnemy then targetAncient = GetAncient( GetOpposingTeam() ) end

	return GetUnitToUnitDistance( bot, targetAncient )

end


function J.GetAroundTargetAllyHeroCount( target, nRadius )

	local heroList = J.GetAlliesNearLoc( target:GetLocation(), nRadius )

	return #heroList

end


function J.GetAroundTargetOtherAllyHeroCount( bot, target, nRadius )

	local heroList = J.GetAlliesNearLoc( target:GetLocation(), nRadius )

	if GetUnitToUnitDistance( bot, target ) <= nRadius
	then
		return #heroList - 1
	end

	return #heroList

end


function J.GetAllyCreepNearLoc( bot, vLoc, nRadius )

	local AllyCreepsAll = bot:GetNearbyCreeps( 1600, false )
	local allyCreepList = { }

	for _, creep in pairs( AllyCreepsAll )
	do
		if creep ~= nil
			and creep:IsAlive()
			and GetUnitToLocationDistance( creep, vLoc ) <= nRadius
		then
			table.insert( allyCreepList, creep )
		end
	end

	return allyCreepList

end


function J.GetAllyUnitCountAroundEnemyTarget( bot, target, nRadius )

	local heroList = J.GetAlliesNearLoc( target:GetLocation(), nRadius )
	local creepList = J.GetAllyCreepNearLoc( bot, target:GetLocation(), nRadius )

	return #heroList + #creepList

end


-- local NearbyHeroMap = {
	-- 'hero_unit_name' = {
	-- 	'enemy' = {
	-- 		'1600' = { 
	-- 			'time' = DotaTime(),
	-- 			'heroes' = {}
	-- 		},
	-- 		'1000' = { },
	-- 	},
	-- 	'ally' = {
	-- 		'1600' = { },
	-- 		'1000' = { },
	-- 	}
	-- }
-- }
-- Cache duration in seconds
local nearByHeroCacheDuration = 0.1 -- 0.xxx = xxx ms. if you have 60 frames per second, it's 1000/60 = 16.7ms per frame. higher fps, smaller ms per frame.
-- Check the current time
local currentTime
local cacheNearbyTable
local printN = 0

-- Method to refresh and cache nearby hero lists for each hero unit
-- Unknown why but it seems to cause dota2 to crash due to changing the caching frequence, or maybe it's due to some nil exceptions.
function J.GetNearbyHeroes(bot, nRadius, bEnemy, bBotMode)
	if bot == nil or (bot.IsNull ~= nil and bot:IsNull()) then
		return {}
	end
	if nRadius == nil or nRadius <= 0 then
		return {}
	end
	if not bBotMode then bBotMode = BOT_MODE_NONE end

	-- Patch 7.42 server.dll: CDOTA_Bot_Script::GetNearbyHeroes checks m_pBot != nullptr
	-- and logs "isn't a bot!" + returns nil for human players, illusions, creeps, and enemy units.
	local nearby = nil
	if bot:IsBot() and not bot:IsIllusion() and bot:GetTeam() == GetTeam() then
		nearby = bot:GetNearbyHeroes(math.min(nRadius, 1600), bEnemy, bBotMode)
	end

	if nearby == nil then
		local heroes = {}
		local vLoc = bot:GetLocation()
		if vLoc ~= nil and not bot:HasModifier('modifier_arc_warden_tempest_double') then
			local bSameTeam = (bot:GetTeam() == GetTeam())
			local listType = ((bEnemy == true) == bSameTeam) and UNIT_LIST_ENEMY_HEROES or UNIT_LIST_ALLIED_HEROES
			local unitList = GetUnitList(listType) or {}
			for _, hero in pairs(unitList) do
				if J.IsValidHero(hero)
				and not J.IsMeepoClone(hero)
				and GetUnitToLocationDistance(hero, vLoc) <= nRadius
				and (bBotMode == BOT_MODE_NONE or (hero:IsBot() and hero:GetTeam() == GetTeam() and hero:GetActiveMode() == bBotMode))
				then
					table.insert(heroes, hero)
				end
			end
		end
		return heroes
	end

	local heroes = {}
	for _, hero in pairs( nearby )
	do
		if J.IsValidHero(hero)
		and not J.IsMeepoClone(hero)
		and not bot:HasModifier('modifier_arc_warden_tempest_double') then
			table.insert(heroes, hero)
		end
	end
	return heroes

    -- Cap the radius to a maximum value
    -- if nRadius > 1600 then nRadius = 1600 end

    -- -- Initialize the bot's cache table if it doesn't exist
    -- bot.nearbyHeroes = bot.nearbyHeroes or { ally = {}, enemy = {} }

    -- -- Select the appropriate cache based on whether we're looking for enemies or allies
    -- cacheNearbyTable = bEnemy and bot.nearbyHeroes.enemy or bot.nearbyHeroes.ally

    -- -- Check the current time
    -- currentTime = DotaTime()

    -- -- Initialize or update the cache for the specific radius
	-- if cacheNearbyTable[nRadius] == nil or
	-- 	currentTime - cacheNearbyTable[nRadius].time >= nearByHeroCacheDuration
	-- then
	-- 	cacheNearbyTable[nRadius] = {
	-- 		time = currentTime,
	-- 		heroes = bot:GetNearbyHeroes(nRadius, bEnemy, BOT_MODE_NONE)
	-- 	}
	-- end

	-- -- J.Utils.PrintTable(cacheNearbyTable[nRadius].heroes)
    -- -- Return the cached nearby heroes
    -- return cacheNearbyTable[nRadius].heroes
end

function J.GetAroundBotUnitList( bot, nRadius, bEnemy )

	if nRadius > 1600 then nRadius = 1600 end

	local heroList = J.GetNearbyHeroes(bot, nRadius, bEnemy, BOT_MODE_NONE )
	local creepList = bot:GetNearbyCreeps( nRadius, bEnemy )
	local unitList = {}

	if #heroList > 0 and #creepList > 0
	then
		unitList = heroList
		for i = 1, #creepList
		do
			table.insert( unitList, creepList[1] )
		end
	elseif #heroList == 0
	then
		unitList = creepList
	elseif #creepList == 0
	then
		unitList = heroList
	end

	return unitList

end

function J.GetAttackableWeakestUnit( bot, nRadius, bHero, bEnemy )
    local unitList = {}
	if nRadius > 1600 then nRadius = 1600 end
    if bHero then
        unitList = J.GetNearbyHeroes(bot, nRadius, bEnemy, BOT_MODE_NONE )
    else
        unitList = bot:GetNearbyLaneCreeps( nRadius, bEnemy )
    end
    return J.GetAttackableWeakestUnitFromList( bot, unitList )
end

-- The arg `bot` here can be nil
function J.GetAttackableWeakestUnitFromList( bot, unitList )
	if bot == nil then bot = GetBot() end

    local weakest = nil
    local bestScore = math.huge
	local attackRange = bot:GetAttackRange()

    for _, unit in pairs( unitList ) do
		if J.IsValidTarget(unit) then
			local hp = unit:GetHealth()
			local offensivePower = 0
			local distance = GetUnitToUnitDistance(bot, unit)
			if J.IsValidHero(unit) then
				offensivePower = unit:GetRawOffensivePower()
			end
			if J.IsValid( unit )
				and not unit:IsAttackImmune()
				and not unit:IsInvulnerable()
				and not J.HasForbiddenModifier( unit )
				and not J.IsSuspiciousIllusion( unit )
				--and not J.IsAllyCanKill( unit )
				and not J.CannotBeKilled(bot, unit)
			then
				-- Calculate score: lower score is better
				-- Can adjust the weight factors for hp and offensive power to tune the behavior
				local hpWeight = 0.7
				local powerWeight = 0.3
				local score = (hp * hpWeight) - (offensivePower * powerWeight) -- - math.min(1, attackRange / distance) * 100
	
				-- If the new score is lower, choose this unit as the weakest
				if score < bestScore then
					bestScore = score
					weakest = unit
				end
			end
		end
    end

    return weakest
end

function J.CannotBeKilled(bot, botTarget)
	return J.IsValidHero( botTarget )
	and (
		(J.GetModifierTime(botTarget, 'modifier_dazzle_shallow_grave') > 0.6 and J.GetHP(botTarget) < 0.15 and (bot == nil or bot:GetUnitName() ~= "npc_dota_hero_axe"))
		or J.GetModifierTime(botTarget, 'modifier_oracle_false_promise_timer') > 0.6
		or botTarget:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
		or botTarget:HasModifier('modifier_item_helm_of_the_undying_active')
		or botTarget:HasModifier('modifier_item_aeon_disk_buff')
		or botTarget:HasModifier('modifier_abaddon_borrowed_time')
	)
end

function J.CanIgnoreLowHp(bot)
	return J.GetModifierTime(bot, 'modifier_dazzle_shallow_grave') > 0.6
	or J.GetModifierTime(bot, 'modifier_oracle_false_promise_timer') > 0.6
end

-- Per-bot chase fatigue tracking.
-- NOTE: Each bot runs in its own Lua sandbox, so module-level state is per-bot only.
-- Cross-bot coordination uses Valve API (GetAttackTarget, GetActiveMode) not shared Lua state.

-- Score an enemy for target prioritization. Higher score = better target.
-- Uses Valve API for cross-bot coordination (ally:GetAttackTarget()).
-- Per-bot state (chase fatigue) stored on bot handle to survive across ticks.
function J.ScoreEnemyTarget(bot, enemy, alliesNearby)
	if not J.IsValidHero(enemy) or not J.CanBeAttacked(enemy) or J.IsSuspiciousIllusion(enemy) then
		return -1
	end
	if J.CannotBeKilled(bot, enemy) then return -1 end
	if J.HasForbiddenModifier(enemy) then return -1 end

	-- Skip enemies in dangerous defensive states
	if enemy:HasModifier('modifier_abaddon_borrowed_time')
	or enemy:HasModifier('modifier_item_aeon_disk_buff')
	or enemy:HasModifier('modifier_ursa_enrage')
	or enemy:HasModifier('modifier_troll_warlord_battle_trance')
	or enemy:HasModifier('modifier_winter_wyvern_cold_embrace')
	then
		return -1
	end

	local score = 0
	local dist = GetUnitToUnitDistance(bot, enemy)
	local enemyHP = J.GetHP(enemy)

	-- 1. Killability: low HP enemies are highest priority
	score = score + (1 - enemyHP) * 50

	-- 2. Offensive threat: dangerous enemies should be dealt with
	local offPower = enemy:GetRawOffensivePower()
	score = score + math.min(offPower / 100, 20)

	-- 3. Distance penalty: prefer closer targets
	score = score - (dist / 200)

	-- 4. Ally focus bonus: query Valve API for what allies are attacking (works cross-sandbox)
	local allyAttackingCount = 0
	if alliesNearby then
		for _, ally in pairs(alliesNearby) do
			if J.IsValidHero(ally) and ally ~= bot then
				local allyTarget = ally:GetAttackTarget()
				if allyTarget == enemy then
					allyAttackingCount = allyAttackingCount + 1
				end
			end
		end
	end
	score = score + allyAttackingCount * 12

	-- 5. Core/support priority: prefer killing supports (squishier, high-value disables)
	--    but also weight high-threat cores that are low HP
	if J.IsCore(enemy) then
		score = score + 5  -- slight bonus for removing core damage
	else
		score = score + 8  -- supports are easier kills, remove their disables
	end

	-- 6. Chase fatigue: per-bot tracking stored on bot handle
	if bot._chaseFatigue == nil then bot._chaseFatigue = {} end
	local enemyID = enemy:GetPlayerID()
	if enemyID and bot._chaseFatigue[enemyID] then
		local fatigue = bot._chaseFatigue[enemyID]
		local chaseDuration = DotaTime() - fatigue.startTime
		-- If chasing for over 4 seconds and enemy HP hasn't dropped much, apply penalty
		if chaseDuration > 4 and enemyHP > 0.5 then
			score = score - chaseDuration * 2
		end
		-- If enemy is moving away (distance increasing), more penalty
		if fatigue.lastDist and dist > fatigue.lastDist + 50 then
			score = score - 8
		end
	end

	-- 7. Bonus if enemy is dealing damage to us — don't ignore threats hitting us
	if bot:WasRecentlyDamagedByHero(enemy, 2.0) then
		score = score + 18
	end

	-- 8. Blade mail penalty
	if J.GetModifierTime(enemy, "modifier_item_blade_mail_reflect") > 0.2 then
		score = score - 30
	end

	return score
end

-- Pick the best target for coordinated focus. Returns the best enemy to attack, or nil.
-- Cross-bot coordination happens naturally: all bots running the same scoring algorithm
-- with the same Valve API inputs (ally:GetAttackTarget()) will converge on the same target.
function J.GetBestTeamTarget(bot, enemyHeroes, allyHeroes)
	if not enemyHeroes or #enemyHeroes == 0 then return nil end

	local bestTarget = nil
	local bestScore = -999

	for _, enemy in pairs(enemyHeroes) do
		local score = J.ScoreEnemyTarget(bot, enemy, allyHeroes)
		if score > bestScore then
			bestScore = score
			bestTarget = enemy
		end
	end

	-- Update per-bot chase fatigue tracking
	if bot._chaseFatigue == nil then bot._chaseFatigue = {} end
	if bestTarget then
		local targetID = bestTarget:GetPlayerID()
		if targetID then
			local dist = GetUnitToUnitDistance(bot, bestTarget)
			if not bot._chaseFatigue[targetID] then
				bot._chaseFatigue[targetID] = { startTime = DotaTime(), lastDist = dist }
			else
				bot._chaseFatigue[targetID].lastDist = dist
			end
		end
	end

	-- Clean up stale fatigue entries
	for id, fatigue in pairs(bot._chaseFatigue) do
		if DotaTime() - fatigue.startTime > 10 then
			bot._chaseFatigue[id] = nil
		end
	end

	return bestTarget
end

function J.CanBeAttacked( unit )
	return  unit ~= nil
			and not J.HasForbiddenModifier( unit )
			and unit:IsAlive()
			and unit:CanBeSeen()
			and not unit:IsNull()
			and not unit:IsAttackImmune()
			and not unit:IsInvulnerable()
			and not unit:HasModifier("modifier_fountain_glyph")
			and not unit:HasModifier("modifier_omninight_guardian_angel")
			and not unit:HasModifier("modifier_winter_wyvern_cold_embrace")
			and not unit:HasModifier("modifier_dark_willow_shadow_realm_buff")
			and not unit:HasModifier("modifier_ringmaster_the_box_buff")
			and not unit:HasModifier("modifier_dazzle_nothl_projection_soul_debuff")
			and (unit:GetTeam() == GetTeam() 
					or not unit:HasModifier("modifier_crystal_maiden_frostbite") )
			and (unit:GetTeam() ~= GetTeam() 
			     or ( unit:GetUnitName() ~= "npc_dota_wraith_king_skeleton_warrior" 
					  and unit:GetHealth()/unit:GetMaxHealth() < 0.5 ) )
end

function J.GetAllyList( bot, nRadius )

	if nRadius > 1600 then nRadius = 1600 end

	local nRealAllyList = {}
	local nCandidate = J.GetNearbyHeroes(bot, nRadius, false, BOT_MODE_NONE )
	if nCandidate == nil or #nCandidate <= 1 then return nCandidate or {} end

	for _, ally in pairs( nCandidate )
	do
		if ally ~= nil and ally:IsAlive()
			and not ally:IsIllusion()
		then
			table.insert( nRealAllyList, ally )
		end
	end

	return nRealAllyList

end


function J.GetAllyCount( bot, nRadius )

	local nRealAllyList = J.GetAllyList( bot, nRadius )

	return #nRealAllyList

end


function J.GetAroundEnemyHeroList( nRadius )

	if nRadius > 1600 then nRadius = 1600 end

	return J.GetNearbyHeroes(GetBot(), nRadius, true, BOT_MODE_NONE )

end


function J.GetAroundCreepList( nRadius, bEnemy, bNeutral, bLaneCreep )

	local bot = GetBot()
	if nRadius > 1600 then nRadius = 1600 end
	local creepList = {}

	if bNeutral
	then
		creepList = bot:GetNearbyNeutralCreeps( nRadius )
	elseif bLaneCreep
	then
		creepList = bot:GetNearbyLaneCreeps( nRadius, bEnemy )
	else
		creepList = bot:GetNearbyCreeps( nRadius, bEnemy )
	end

	return creepList

end


function J.GetAroundBuildingList( nRadius, bEnemy, bTower, bShrine, bFiller, bBarrack, bAcient )

	local bot = GetBot()
	if nRadius > 1600 then nRadius = 1600 end
	local buildingList = {}

	-- GetNearbyBarracks( nRadius, bEnemies )
	-- GetNearbyTowers( nRadius, bEnemies )
	-- GetNearbyShrines( nRadius, bEnemies )
	-- GetNearbyFillers( nRadius, bEnemies )
	-- GetAncient( nTeam )

	return buildingList

end


function J.GetEnemyList( bot, nRadius )

	if nRadius > 1600 then nRadius = 1600 end
	local nRealEnemyList = {}
	local nCandidate = J.GetNearbyHeroes(bot, nRadius, true, BOT_MODE_NONE )
	if nCandidate == nil or nCandidate[1] == nil then return {} end

	for _, enemy in pairs( nCandidate )
	do
		if enemy ~= nil and type(enemy) == "table" and enemy:IsAlive()
			and not J.IsSuspiciousIllusion( enemy )
		then
			table.insert( nRealEnemyList, enemy )
		end
	end

	return nRealEnemyList

end


function J.GetEnemyCount( bot, nRadius )

	local nRealEnemyList = J.GetEnemyList( bot, nRadius )

	return #nRealEnemyList

end

function J.ConsiderTarget()

	local bot = GetBot()

	if not J.IsRunning( bot )
		or bot:HasModifier( "modifier_item_hurricane_pike_range" )
	then return end

	local npcTarget = J.GetProperTarget( bot )
	if not J.IsValidHero( npcTarget ) then return end

	local nAttackRange = bot:GetAttackRange() + 69
	if nAttackRange > 1600 then nAttackRange = 1600 end
	if nAttackRange < 300 then nAttackRange = 350 end

	local nInAttackRangeWeakestEnemyHero = J.GetAttackableWeakestUnit( bot, nAttackRange, true, true )

	if J.IsValidHero( nInAttackRangeWeakestEnemyHero )
		and ( GetUnitToUnitDistance( npcTarget, bot ) > nAttackRange or J.HasForbiddenModifier( npcTarget ) )
	then
		bot:SetTarget( nInAttackRangeWeakestEnemyHero )
		return
	end

end

function J.IsAnyAllyHeroSurroundedByManyAllies()

	for i = 1, #GetTeamPlayers( GetTeam() )
	do
		local npcAlly = GetTeamMember( i )
		if npcAlly ~= nil
			and npcAlly:IsAlive()
			and #J.GetNearbyHeroes(npcAlly, 1600, false, BOT_MODE_NONE) >= 3
		then
			return true
		end
	end

	return false

end

function J.IsAllyHeroAroundLocation( vLoc, nRadius )

	for i = 1, #GetTeamPlayers( GetTeam() )
	do
		local npcAlly = GetTeamMember( i )
		if npcAlly ~= nil
			and npcAlly:IsAlive()
			and GetUnitToLocationDistance( npcAlly, vLoc ) <= nRadius
		then
			return true
		end
	end

	return false

end


function J.IsEnemyHeroAroundLocation( vLoc, nRadius )
	-- local cacheKey = 'IsEnemyHeroAroundLocation'..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))..'-'..tostring(nRadius)
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
	do
		if IsHeroAlive( id ) then
			local info = GetHeroLastSeenInfo( id )
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil
					and J.GetLocationToLocationDistance( vLoc, dInfo.location ) <= nRadius
					and dInfo.time_since_seen < 2.0
				then
					-- J.Utils.SetCachedVars(cacheKey, true)
					return true
				end
			end
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, false)
	return false

end

function J.GetLastSeenEnemiesNearLoc(vLoc, nRadius)
	-- local cacheKey = 'GetLastSeenEnemiesNearLoc'..tostring(nRadius) ..'-'..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local enemies = {}

	for i, id in pairs( GetTeamPlayers( GetOpposingTeam() ) )
	do
		if IsHeroAlive( id ) then
			local info = GetHeroLastSeenInfo( id )
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil
					and J.GetLocationToLocationDistance( vLoc, dInfo.location ) <= nRadius
					and dInfo.time_since_seen < 5.0
				then
					table.insert(enemies, id)
				end
			end
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, enemies)
	return enemies
end

function J.GetNumOfAliveHeroes( bEnemy )
	local count = 0
	local nTeam = GetTeam()
	if bEnemy then nTeam = GetOpposingTeam() end

	-- local cacheKey = 'GetNumOfAliveHeroes'..tostring(nTeam)
	-- local cache = J.Utils.GetCachedVars(cacheKey, 1)
	-- if cache ~= nil then return cache end

	for i, id in pairs( GetTeamPlayers( nTeam ) )
	do
		if IsHeroAlive( id )
		then
			count = count + 1
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, count)
	return count

end

function J.GetNumOfHeroesNearLocation( bEnemy, location, distance )
	local count = 0
	local heroList = bEnemy and GetUnitList( UNIT_LIST_ENEMY_HEROES ) or GetUnitList( UNIT_LIST_ALLIED_HEROES )
	for _, hero in pairs( heroList )
	do
		if hero ~= nil and hero:IsAlive() and hero:CanBeSeen() and GetUnitToLocationDistance(hero, location) <= distance then
			count = count + 1
		end
	end
	return count
end

function J.GetHeroesNearLocation( bEnemy, location, distance )
	local heroes = { }
	local heroList = bEnemy and GetUnitList( UNIT_LIST_ENEMY_HEROES ) or GetUnitList( UNIT_LIST_ALLIED_HEROES )
	for _, hero in pairs( heroList )
	do
		if hero ~= nil and hero:IsAlive() and hero:CanBeSeen() and GetUnitToLocationDistance(hero, location) <= distance then
			table.insert(heroes, hero)
		end
	end
	return heroes

end

function J.GetAverageLevel( bEnemy )
	local count = 0
	local sum = 0
	local nTeam = GetTeam()
	if bEnemy then nTeam = GetOpposingTeam() end

	-- local cacheKey = 'GetAverageLevel'..tostring(nTeam)
	-- local cache = J.Utils.GetCachedVars(cacheKey, 1)
	-- if cache ~= nil then return cache end

	for i, id in pairs( GetTeamPlayers( nTeam ) )
	do
		sum = sum + GetHeroLevel( id )
		count = count + 1
	end

	local res = sum / count

	-- J.Utils.SetCachedVars(cacheKey, res)
	return res

end

function J.GetNumOfTeamTotalKills( bEnemy )

	local count = 0
	local nTeam = GetOpposingTeam()
	if bEnemy then nTeam = GetTeam() end

	-- local cacheKey = 'GetNumOfTeamTotalKills'..tostring(nTeam)
	-- local cache = J.Utils.GetCachedVars(cacheKey, 1)
	-- if cache ~= nil then return cache end

	for i, id in pairs( GetTeamPlayers( nTeam ) )
	do
		count = count + GetHeroDeaths( id )
	end

	-- J.Utils.SetCachedVars(cacheKey, count)
	return count

end

function J.IsEarlyGame()
	return DotaTime() < (J.IsModeTurbo() and 7.5 * 60 or 15 * 60)
end

function J.IsMidGame()
	local t = DotaTime()
	local bTurbo = J.IsModeTurbo()
	return t >= (bTurbo and 7.5 * 60 or 15 * 60) and t < (bTurbo and 15 * 60 or 30 * 60)
end

function J.IsLateGame()
	return DotaTime() >= (J.IsModeTurbo() and 15 * 60 or 30 * 60)
end

function J.IsNotSelf(bot, ally)
	if bot:GetUnitName() ~= ally:GetUnitName()
	then
		return true
	end

	return false
end

function J.IsThereNonSelfCoreNearby(nRadius)
	local selfBot = GetBot()
	-- local cacheKey = 'IsThereNonSelfCoreNearby'..tostring(selfBot:GetPlayerID())
	-- local cache = J.Utils.GetCachedVars(cacheKey, 2)
	-- if cache ~= nil then return cache end

    local nAllyHeroes = J.GetNearbyHeroes(selfBot, nRadius, false, BOT_MODE_NONE)

    for _, ally in pairs(nAllyHeroes) do
        if J.IsCore(ally) and selfBot ~= ally
        then
            -- J.Utils.SetCachedVars(cacheKey, true)
            return true
        end
    end

    -- J.Utils.SetCachedVars(cacheKey, false)
    return false
end

function J.GetAliveAllyCoreCount()
	local count = 0
	for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
	do
		if J.IsValidHero(allyHero)
		and J.IsCore(allyHero)
		and not allyHero:IsIllusion()
		then
			count = count + 1
		end
	end

	return count
end

function J.GetStrongestUnit(nRange, hUnit, bEnemy, bMagicImune, fTime)
	local units = J.GetNearbyHeroes(hUnit,nRange, bEnemy, BOT_MODE_NONE)
	local strongest = nil
	local maxPower = 0

	for i = 1, #units do
		if J.IsValidTarget(units[i])
		and J.IsValidTarget(hUnit)
		and ((bMagicImune == true and J.CanCastOnMagicImmune(units[i]) == true) or (bMagicImune == false and J.CanCastOnNonMagicImmune(units[i]) == true))
		then
			local power = units[i]:GetEstimatedDamageToTarget(true, hUnit, fTime, DAMAGE_TYPE_ALL)

			if power > maxPower
			then
				maxPower = power
				strongest = units[i]
			end
		end
	end
	return strongest
end

function J.GetStrongestEnemyHero(enemies)
	local strongestenemy = nil
	local highesthealth = 0

	for v, enemy in pairs(enemies) do
		if J.IsValidTarget(enemy) and J.IsNotImmune(enemy) and not J.IsSuspiciousIllusion(enemy) then
			if enemy:GetHealth() > highesthealth then
				strongestenemy = enemy
				highesthealth = enemy:GetHealth()
			end
		end
	end
	return strongestenemy
end

function J.GetEnemiesAroundAncient(bot, nRadius)
	if bot == nil then bot = GetBot() end
	return J.GetEnemiesAroundLoc(GetAncient(bot:GetTeam()):GetLocation(), nRadius)
end

function J.GetEnemiesAroundLoc(vLoc, nRadius)
	if not nRadius then nRadius = 2000 end
	-- local cacheKey = 'GetEnemiesAroundLoc'..tostring(nRadius) ..'-'..tostring(J.ToNearest500(vLoc.x))..'-'..tostring(J.ToNearest500(vLoc.y))
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local nUnitCount = 0
	local ancientLoc = GetAncient(GetBot():GetTeam()):GetLocation()

	-- Check Heroes. 
	for _, id in pairs(GetTeamPlayers(GetOpposingTeam())) do
		if IsHeroAlive(id) then
			local info = GetHeroLastSeenInfo(id)
			if info ~= nil then
				local dInfo = info[1]
				if dInfo ~= nil
				and J.GetLocationToLocationDistance(vLoc, dInfo.location) <= nRadius
				and dInfo.time_since_seen < 5.0
				then
					nUnitCount = nUnitCount + GetHeroLevel(id) / 3
					if J.GetLocationToLocationDistance(ancientLoc, vLoc) < 1600 then
						nUnitCount = nUnitCount + 2 -- Increase weight for critical defense.
					end
				end
			end
		end
	end

	for _, unit in pairs(GetUnitList(UNIT_LIST_ENEMIES))
	do
		if J.IsValid(unit)
		and GetUnitToLocationDistance(unit, vLoc) <= nRadius
		then
			local unitName = unit:GetUnitName()
			if unit:IsCreep() then
				nUnitCount = nUnitCount + 1
				if unit:IsAncientCreep()
				or unit:HasModifier('modifier_chen_holy_persuasion')
				or unit:HasModifier('modifier_dominated') then
					nUnitCount = nUnitCount + 1
				end
			elseif string.find(unit:GetUnitName(), 'spiderling') then nUnitCount = nUnitCount + 0.1
			elseif string.find(unit:GetUnitName(), 'eidolon') then nUnitCount = nUnitCount + 0.3
			elseif string.find(unitName, 'siege') and not string.find(unitName, 'upgraded') then
				nUnitCount = nUnitCount + 0.6
			elseif string.find(unitName, 'upgraded') then nUnitCount = nUnitCount + 1
			elseif string.find(unitName, 'warlock_golem') then
				if DotaTime() < 10 * 60 then nUnitCount = nUnitCount + 3
				elseif DotaTime() < 20 * 60 then nUnitCount = nUnitCount + 2.5
				elseif DotaTime() < 30 * 60 then nUnitCount = nUnitCount + 2
				else nUnitCount = nUnitCount + 1.5 end
			elseif string.find(unitName, 'lone_druid_bear') then nUnitCount = nUnitCount + 3
			elseif string.find(unitName, 'shadow_shaman_ward') then nUnitCount = nUnitCount + 2
			elseif string.find(unit:GetUnitName(), "tombstone") then nUnitCount = nUnitCount + 2
			elseif J.IsSuspiciousIllusion(unit) then
				if unit:HasModifier('modifier_arc_warden_tempest_double')
					or string.find(unit:GetUnitName(), 'chaos_knight')
					or string.find(unit:GetUnitName(), 'naga_siren') then nUnitCount = nUnitCount + 2 end
			elseif not (string.find(unitName, 'observer_wards') or string.find(unitName, 'sentry_wards')) then nUnitCount = nUnitCount + 1 end
			if J.GetLocationToLocationDistance(ancientLoc, vLoc) < 1600 then nUnitCount = nUnitCount + 2 end
		end
	end

	-- J.Utils.SetCachedVars('GetEnemiesAroundLoc'..cacheKey, nUnitCount)
	return nUnitCount
end

function J.FindEnemyUnit(name)
	for _, unit in pairs(GetUnitList(UNIT_LIST_ENEMIES))
	do
		if J.IsValid(unit)
		then
			if string.find(unit:GetUnitName(), name) then
				return unit
			end
		end
	end
	return nil
end

function J.GetAliveCoreCount(nEnemy)
	-- local cacheKey = 'GetAliveCoreCount'..tostring(GetTeam())
	-- local cache = J.Utils.GetCachedVars(cacheKey, 0.5)
	-- if cache ~= nil then return cache end

	local count = 0
	if nEnemy then
		for _, enemyHero in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES))
		do
			if J.IsValidHero(enemyHero) and not J.IsSuspiciousIllusion(enemyHero) and J.IsCore(enemyHero) then
				count = count + 1
			end
		end
	else
		for _, allyHero in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES))
		do
			if J.IsValidHero(allyHero) and not allyHero:IsIllusion() and J.IsCore(allyHero) then
				count = count + 1
			end
		end
	end

	-- J.Utils.SetCachedVars(cacheKey, count)
	return count
end

function J.GetEnemyCountInLane(lane)
	local count = 0
	local laneFront = GetLaneFrontLocation(GetTeam(), lane, 0)
	for _, id in pairs( GetTeamPlayers( GetOpposingTeam()))
	do
		if IsHeroAlive(id)
		then
			local info = GetHeroLastSeenInfo(id)

			if info ~= nil
			then
				local dInfo = info[1]

				if dInfo ~= nil
				and J.GetDistance(laneFront, dInfo.location) < 1600
				and dInfo.time_since_seen < 6
				then
					count = count + 1
				end
			end
		end
	end

	return count
end

function J.GetAllyCountInLane(lane, nRadius) -- not including self.
	local count = 0
	local laneFront = GetLaneFrontLocation(GetTeam(), lane, 0)
	for i, id in pairs(GetTeamPlayers(GetTeam()))
	do
		local member = GetTeamMember(i)
		if member:IsAlive()
		and member ~= GetBot()
		and not member:IsIllusion()
		and GetUnitToLocationDistance(member, laneFront) <= nRadius
		then
			count = count + 1
		end
	end
	return count
end

function J.GetHeroCountAttackingTarget(nUnits, target)
	local count = 0
	for _, hero in pairs(nUnits)
	do
		if J.IsValidHero(hero)
		and J.IsInRange(hero, target, 1600)
		and J.IsGoingOnSomeone(hero)
		and hero:CanBeSeen()
		and (hero:GetAttackTarget() == target or hero:GetTarget() == target)
		and not J.IsSuspiciousIllusion(hero)
		then
			count = count + 1
		end
	end

	return count
end

function J.GetHighestRightClickDamageHero(nUnits)
	local target = nil
	local dmg = 0
	for _, hero in pairs(nUnits)
	do
		if J.IsValidHero(hero)
		and not J.IsMeepoClone(hero)
		and not J.IsSuspiciousIllusion(hero)
		then
			if dmg < hero:GetAttackDamage()
			then
				dmg = hero:GetAttackDamage()
				target = hero
			end
		end
	end

	return target
end

function J.IsBigCamp(nUnits)
	for _, creep in pairs(nUnits)
	do
		if J.IsValid(creep)
		then
			if creep:GetUnitName() == 'npc_dota_neutral_satyr_hellcaller'
			or creep:GetUnitName() == 'npc_dota_neutral_polar_furbolg_ursa_warrior'
			or creep:GetUnitName() == 'npc_dota_neutral_dark_troll_warlord'
			or creep:GetUnitName() == 'npc_dota_neutral_centaur_khan'
			or creep:GetUnitName() == 'npc_dota_neutral_enraged_wildkin'
			or creep:GetUnitName() == 'npc_dota_neutral_warpine_raider'
			then
				return true
			end
		end
	end
end

end

return M
