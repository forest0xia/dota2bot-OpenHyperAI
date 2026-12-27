local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local RetreatThreat = require(GetScriptDirectory()..'/FunLib/retreat/retreat_threat')

local M = {}

-- ============================================================================
-- Lua replication of CDOTA_BotMode_Retreat::Think (server.dll @ 0x1824b81c0)
-- Ensures 100% Lua control with zero C++ fallback across all heroes!
-- ============================================================================
function M.FindNearbyHealingAlly(bot, botLoc)
	local bestAlly = nil
	local bestDist = 3000
	for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if J.IsValidHero(ally) and ally ~= bot and not ally:IsIllusion() then
			local d = GetUnitToUnitDistance(bot, ally)
			if d < bestDist and d > 250 then
				local hasHealItem = false
				for slot = 0, 5 do
					local it = ally:GetItemInSlot(slot)
					if it ~= nil and (it:GetCooldownTimeRemaining() or 99) <= 2.0 then
						local iname = it:GetName()
						if iname == 'item_mekansm' or iname == 'item_guardian_greaves'
						or iname == 'item_flask' or iname == 'item_spirit_vessel' or iname == 'item_urn_of_shadows' then
							hasHealItem = true
							break
						end
					end
				end
				if hasHealItem and #J.GetEnemiesNearLoc(ally:GetLocation(), 1400) == 0 then
					bestDist = d
					bestAlly = ally
				end
			end
		end
	end
	return bestAlly
end

function M.Think(bot, state, deps)
	local Threat = (deps and deps.RetreatThreat) or RetreatThreat

	if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsChanneling() or J.CanNotUseActionExceptQueue(bot) then
		return
	end

	local fountain = J.GetTeamFountain()
	if fountain == nil then return end
	local botLoc = bot:GetLocation()
	local distFountain = GetUnitToLocationDistance(bot, fountain)

	-- 1. Inside fountain: drop duplicate/excess Gems (mirrors C++ 0x1824b81c0) & stay inside regen aura
	if distFountain <= 600 then
		local gems = {}
		for slot = 0, 8 do
			local it = bot:GetItemInSlot(slot)
			if it ~= nil and it:GetName() == 'item_gem' then
				gems[#gems + 1] = it
			end
		end
		if #gems > 1 or (#gems == 1 and not Threat.HasEnemyInvisThreat() and bot:GetActiveModeDesire() < 0.5) then
			bot:Action_DropItem(gems[#gems], fountain)
			return
		end
		if distFountain > 220 then
			bot:Action_MoveToLocation(fountain)
		end
		return
	end

	-- 2. Low-urgency retreat (<50% HP, desire <= 0.5): regroup toward a safe nearby ally with healing items (C++ 0x1824a5e40)
	local curDesire = bot:GetActiveModeDesire() or 0
	if curDesire <= 0.5 and J.GetHP(bot) < 0.50 then
		local healer = M.FindNearbyHealingAlly(bot, botLoc)
		if healer ~= nil then
			bot:Action_MoveToLocation(healer:GetLocation())
			return
		end
	end

	-- 3. Default retreat vector toward allied fountain, nudging slightly away from immediate close pursuers (<850u)
	local targetLoc = fountain
	local nearEnemies = bot:GetNearbyHeroes(850, true, BOT_MODE_NONE) or {}
	if #nearEnemies > 0 then
		local toFountain = J.VectorTowards(botLoc, fountain, 700)
		local avgEnemyX, avgEnemyY, eCount = 0, 0, 0
		for _, e in ipairs(nearEnemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) then
				local el = e:GetLocation()
				avgEnemyX = avgEnemyX + el.x
				avgEnemyY = avgEnemyY + el.y
				eCount = eCount + 1
			end
		end
		if eCount > 0 then
			local eCenter = Vector(avgEnemyX / eCount, avgEnemyY / eCount, botLoc.z)
			local awayFromEnemy = J.VectorAway(botLoc, eCenter, 700)
			-- Blend 70% toward fountain + 30% away from enemy cluster so we never run straight into pursuers
			local blended = Vector(
				toFountain.x * 0.7 + awayFromEnemy.x * 0.3,
				toFountain.y * 0.7 + awayFromEnemy.y * 0.3,
				botLoc.z
			)
			if IsLocationPassable(blended) then
				targetLoc = blended
			end
		end
	end

	bot:Action_MoveToLocation(targetLoc)
end

return M
