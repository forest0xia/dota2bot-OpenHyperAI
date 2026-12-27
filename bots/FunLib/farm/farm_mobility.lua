local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.CouldBlade(bot, nLocation)
	local blade = J.IsItemAvailable("item_quelling_blade")
	if blade == nil then blade = J.IsItemAvailable("item_bfury") end

	if blade ~= nil
	   and blade:IsFullyCastable()
	then
		local trees = bot:GetNearbyTrees(380)
		local dist = GetUnitToLocationDistance(bot, nLocation)
		local vStart = J.Site.GetXUnitsTowardsLocation(bot, nLocation, 32)
		local vEnd = J.Site.GetXUnitsTowardsLocation(bot, nLocation, dist - 32)
		for _, t in pairs(trees)
		do
			if t ~= nil
			then
				local treeLoc = GetTreeLocation(t)
				local tResult = PointToLineDistance(vStart, vEnd, treeLoc)
				if tResult ~= nil
				   and tResult.within
				   and tResult.distance <= 96
				   and J.GetLocationToLocationDistance(treeLoc, nLocation) < dist
				then
					bot:Action_UseAbilityOnTree(blade, t)
					return true
				end
			end
		end
	end

	return false
end

function M.CouldBlink(bot, botName, nLocation)
	botName = botName or bot:GetUnitName()

	local maxBlinkDist = 1199
	local blink = J.IsItemAvailable("item_blink")

	if botName == "npc_dota_hero_antimage"
	then
		blink = bot:GetAbilityByName("antimage_blink")
		maxBlinkDist = blink:GetSpecialValueInt('AbilityCastRange')
	end

	if botName == "npc_dota_hero_queenofpain"
	then
		blink = bot:GetAbilityByName("queenofpain_blink")
		maxBlinkDist = J.GetProperCastRange(false, bot, blink:GetCastRange())
	end

	if blink ~= nil
	   and blink:IsFullyCastable()
	   and J.IsRunning(bot)
	then
		local bDist = GetUnitToLocationDistance(bot, nLocation)
		local maxBlinkLoc = J.Site.GetXUnitsTowardsLocation(bot, nLocation, maxBlinkDist)
		if bDist <= 600 -- recommend by oyster 2019/4/16
		then
			return false
		elseif bDist < maxBlinkDist + 1
		then
			if botName == "npc_dota_hero_antimage"
			then
				bot:Action_ClearActions(true)

				if not J.IsPTReady(bot, ATTRIBUTE_INTELLECT)
				then
					J.SetQueueSwitchPtToINT(bot)
				end

				bot:ActionQueue_UseAbilityOnLocation(blink, nLocation)

				return true
			end

			bot:Action_UseAbilityOnLocation(blink, nLocation)
			return true
		elseif IsLocationPassable(maxBlinkLoc)
		then
			if botName == "npc_dota_hero_antimage"
			then
				bot:Action_ClearActions(true)

				if not J.IsPTReady(bot, ATTRIBUTE_INTELLECT)
				then
					J.SetQueueSwitchPtToINT(bot)
				end

				bot:ActionQueue_UseAbilityOnLocation(blink, maxBlinkLoc)

				return true
			end

			bot:Action_UseAbilityOnLocation(blink, maxBlinkLoc)
			return true
		end
	end

	return false
end

return M
