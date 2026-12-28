-- ============================================================================
-- strategy/neutral_farming.lua
-- Neutral camp clear-time estimator and opportunistic neutral farming.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 10. Neutral Camp Clear-Time Estimator & Opportunistic Farming (Patch 7.42)
	-- ============================================================================
	local PASSIVE_AOE_FARM_ABILITIES = {
		"sven_great_cleave",
		"luna_moon_glaive",
		"medusa_split_shot",
		"templar_assassin_psi_blades",
		"kunkka_tidebringer",
		"tiny_tree_grab",
		"axe_counter_helix",
		"meepo_divided_we_stand",
		"phantom_lancer_juxtapose",
		"naga_siren_mirror_image",
		"terrorblade_conjure_image",
		"magnataur_empower",
	}

	local ACTIVE_AOE_FARM_ABILITIES = {
		"alchemist_acid_spray",
		"bristleback_quill_spray",
		"leshrac_pulse_nova",
		"sandking_sand_storm",
		"gyrocopter_flak_cannon",
		"batrider_firefly",
		"lina_dragon_slave",
		"death_prophet_crypt_swarm",
		"razor_plasma_field",
		"shredder_whirling_death",
		"nevermore_shadowraze1",
		"queenofpain_scream_of_pain",
		"dark_seer_ion_shell",
		"primal_beast_trample",
		"meepo_poof",
		"slardar_slithereen_crush",
		"dragon_knight_breathe_fire",
		"jakiro_dual_breath",
		"bex_cosmic_horrors",
		"bex_shriek",
	}

	local function HeroHasTrainedAny(bot, abilityNames)
		if bot == nil or bot:IsNull() then return false end
		for i = 1, #abilityNames do
			local ab = bot:GetAbilityByName(abilityNames[i])
			if ab ~= nil and ab:IsTrained() then
				return true
			end
		end
		return false
	end

	-- Estimate realistic multi-target neutral camp clearing DPS for `bot`.
	-- Accounts for right-click DPS, cleave/lightning/Radiance items, and AoE farming skills.
	function S.EstimateHeroCampDPS(bot, creepCount)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return 0 end
		local n = math.max(1, creepCount or 1)
		local atkDmg = (bot.GetAttackDamage and bot:GetAttackDamage()) or 50
		if atkDmg < 20 then atkDmg = 20 end
		local aps = nil
		if bot.GetAttacksPerSecond then
			aps = bot:GetAttacksPerSecond()
		end
		if aps == nil or aps <= 0 then
			local spa = (bot.GetSecondsPerAttack and bot:GetSecondsPerAttack()) or 1.4
			aps = 1.0 / math.max(0.25, spa)
		end

		local baseAuto = math.max(20, atkDmg * aps)
		local totalDps = baseAuto
		local isMelee = (bot:GetAttackRange() or 150) <= 300

		-- Farming item bonuses
		if J.HasItem(bot, "item_bfury") then
			totalDps = totalDps + (isMelee and (15 * aps) or 0) + baseAuto * 0.55 * math.min(n - 1, 3)
		elseif J.HasItem(bot, "item_quelling_blade") then
			totalDps = totalDps + (isMelee and 8 or 4) * aps
		end
		if J.HasItem(bot, "item_mjollnir") then
			totalDps = totalDps + 0.30 * 180 * math.min(n, 4) * aps
		elseif J.HasItem(bot, "item_maelstrom") or J.HasItem(bot, "item_gleipnir") then
			totalDps = totalDps + 0.30 * 140 * math.min(n, 4) * aps
		end
		if J.HasItem(bot, "item_radiance") then
			totalDps = totalDps + 55 * n
		end

		-- Built-in cleave / bounce / illusion / AoE farm abilities
		if n >= 2 and HeroHasTrainedAny(bot, PASSIVE_AOE_FARM_ABILITIES) then
			totalDps = totalDps + baseAuto * 0.42 * math.min(n - 1, 3)
		end
		if J.GetMP(bot) >= 0.35 and HeroHasTrainedAny(bot, ACTIVE_AOE_FARM_ABILITIES) then
			local lvl = bot:GetLevel() or 1
			totalDps = totalDps + (28 + lvl * 6) * math.min(n, 3) * 0.65
		end

		return totalDps
	end

	-- Estimate seconds required for `bot` to walk to and clear a cluster of neutral creeps.
	-- Returns { clearSec, creepCount, totalEHP, target, hasAncient, injured }.
	function S.EstimateCampClearTime(bot, creeps)
		local empty = { clearSec = 999, creepCount = 0, totalEHP = 0, target = nil, hasAncient = false, injured = false }
		if bot == nil or bot:IsNull() or not bot:IsAlive() or creeps == nil then
			return empty
		end

		local valid = {}
		local totalEHP = 0
		local hasAncient = false
		local injured = false
		local minDist = 99999
		local maxHpCreep = nil
		local maxHp = -1
		local minHpCreep = nil
		local minHp = 999999

		for _, c in pairs(creeps) do
			if J.IsValid(c) and c:IsAlive() and c:CanBeSeen() and J.CanBeAttacked(c)
			and c:GetTeam() == TEAM_NEUTRAL
			and not J.IsRoshan(c) and not J.IsTormentor(c) then
				valid[#valid + 1] = c
				local hp = c:GetHealth() or 0
				local maxH = c:GetMaxHealth() or hp
				if maxH > 0 and hp < maxH * 0.85 then
					injured = true
				end
				local armor = (c.GetArmor and c:GetArmor()) or 0
				local armMult = 1.0 + (0.06 * armor) / (1.0 + 0.06 * math.abs(armor))
				totalEHP = totalEHP + hp * math.max(0.7, armMult)
				if c.IsAncientCreep and c:IsAncientCreep() then
					hasAncient = true
				end
				local d = GetUnitToUnitDistance(bot, c)
				if d < minDist then minDist = d end
				if hp > maxHp then
					maxHp = hp
					maxHpCreep = c
				end
				if hp < minHp then
					minHp = hp
					minHpCreep = c
				end
			end
		end

		local n = #valid
		if n == 0 then return empty end

		local botLvl = bot:GetLevel() or 1
		local botPos = J.GetPosition(bot)
		local hasAoeItem = J.HasItem(bot, "item_bfury") or J.HasItem(bot, "item_maelstrom")
			or J.HasItem(bot, "item_mjollnir") or J.HasItem(bot, "item_radiance") or J.HasItem(bot, "item_gleipnir")
		local target = hasAoeItem and maxHpCreep or minHpCreep

		-- Never lure low-level heroes or supports into Ancients opportunistically
		if hasAncient and (botLvl < 11 or (botPos >= 4 and botLvl < 16)) then
			return { clearSec = 999, creepCount = n, totalEHP = totalEHP, target = target, hasAncient = true, injured = injured }
		end

		local dps = S.EstimateHeroCampDPS(bot, n)
		local atkRange = math.max(150, bot:GetAttackRange() or 150)
		local ms = math.max(260, bot:GetCurrentMovementSpeed() or 320)
		local walkSec = math.max(0, minDist - atkRange) / ms
		local clearSec = walkSec + totalEHP / math.max(20, dps)

		return {
			clearSec = clearSec,
			creepCount = n,
			totalEHP = totalEHP,
			target = target,
			hasAncient = hasAncient,
			injured = injured,
		}
	end

	-- Find a visible neutral camp creep within `maxRange` that `bot` can clear in <= `maxClearSec` seconds
	-- without delaying pushes/rotations or stealing from nearby humans/cores.
	function S.FindFastOpportunisticNeutralTarget(bot, maxRange, maxClearSec)
		if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion() then return nil end
		if J.GetHP(bot) < 0.55 then return nil end
		if bot:WasRecentlyDamagedByAnyHero(2.5) or bot:WasRecentlyDamagedByTower(2.0) then return nil end
		if #J.GetEnemiesNearLoc(bot:GetLocation(), 1400) > 0 then return nil end

		local scanRange = math.min(1600, maxRange or 700)
		local neutrals = bot:GetNearbyNeutralCreeps(scanRange)
		if neutrals == nil or #neutrals == 0 then return nil end

		local myPos = J.GetPosition(bot)
		local carriesNeedFarm = S.HasActiveCarryFarmers()
		local alliedHeroes = GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}

		local anchor = nil
		local bestDist = 99999
		for _, c in pairs(neutrals) do
			if J.IsValid(c) and c:IsAlive() and c:CanBeSeen() and J.CanBeAttacked(c)
			and c:GetTeam() == TEAM_NEUTRAL
			and not J.IsRoshan(c) and not J.IsTormentor(c) then
				local blockedByAlly = false
				for _, ally in pairs(alliedHeroes) do
					if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() then
						local dAlly = GetUnitToUnitDistance(ally, c)
						if not ally:IsBot() and dAlly <= 750 then
							blockedByAlly = true
							break
						end
						if myPos >= 4 and carriesNeedFarm and J.IsCore(ally) and dAlly <= 900 then
							blockedByAlly = true
							break
						end
					end
				end
				if not blockedByAlly then
					local d = GetUnitToUnitDistance(bot, c)
					if d < bestDist then
						bestDist = d
						anchor = c
					end
				end
			end
		end

		if anchor == nil then return nil end

		-- Group creeps belonging to the same camp (within 650u of anchor)
		local cluster = {}
		local anchorLoc = anchor:GetLocation()
		for _, c in pairs(neutrals) do
			if J.IsValid(c) and c:IsAlive() and J.CanBeAttacked(c)
			and c:GetTeam() == TEAM_NEUTRAL
			and not J.IsRoshan(c) and not J.IsTormentor(c)
			and GetUnitToLocationDistance(c, anchorLoc) <= 650 then
				cluster[#cluster + 1] = c
			end
		end

		local est = S.EstimateCampClearTime(bot, cluster)
		if est.target == nil or est.creepCount == 0 then return nil end
		if est.hasAncient and J.GetHP(bot) < 0.68 then return nil end

		-- Small hysteresis (+1.8s) if we already damaged this camp so we finish it cleanly
		local limit = (maxClearSec or 5.0) + (est.injured and 1.8 or 0)
		if est.clearSec <= limit then
			return est.target
		end
		return nil
	end

	-- During push wave-wait intervals, if `bot` is a fast clearer and an un-cleared camp sits in fog
	-- right beside `anchorLoc` (<= 850u), return its location so the bot peeks & clears it fast.
	function S.FindQuickPushGapCampToPeek(bot, anchorLoc, maxDistFromAnchor)
		if bot == nil or bot:IsNull() or not bot:IsAlive() or bot:IsIllusion() or anchorLoc == nil then return nil end
		if J.GetHP(bot) < 0.62 then return nil end
		if bot:WasRecentlyDamagedByAnyHero(2.5) or bot:WasRecentlyDamagedByTower(2.0) then return nil end
		if #J.GetEnemiesNearLoc(bot:GetLocation(), 1400) > 0 then return nil end

		local myPos = J.GetPosition(bot)
		if myPos >= 4 and S.HasActiveCarryFarmers() then
			-- Yield only when an alive allied core or human is actually near this push anchor
			for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
				if ally ~= bot and J.IsValidHero(ally) and not ally:IsIllusion() then
					local dA = GetUnitToLocationDistance(ally, anchorLoc)
					if (not ally:IsBot() and dA <= 1400) or (J.IsCore(ally) and dA <= 1800) then
						return nil
					end
				end
			end
		end
		-- Require solid clear speed before peeking a fogged camp during a push pause
		if S.EstimateHeroCampDPS(bot, 3) < 130 then return nil end

		local avail = J.Role and J.Role['availableCampTable'] or nil
		if avail == nil or #avail == 0 then return nil end

		local maxD = maxDistFromAnchor or 850
		local botLvl = bot:GetLevel() or 1
		local bestLoc = nil
		local bestDist = maxD + 1

		for _, camp in pairs(avail) do
			if camp ~= nil and camp.cattr ~= nil and camp.cattr.location ~= nil then
				local cLoc = camp.cattr.location
				local isAncient = (camp.cattr.type == "ancient")
				if (not isAncient or (botLvl >= 12 and J.GetHP(bot) >= 0.72))
				and not IsLocationVisible(cLoc) then
					local dAnchor = J.GetDistance(cLoc, anchorLoc)
					if dAnchor <= maxD and dAnchor < bestDist then
						local dBot = GetUnitToLocationDistance(bot, cLoc)
						if dBot <= maxD + 300 and #J.GetAlliesNearLoc(cLoc, 700) == 0 then
							bestDist = dAnchor
							bestLoc = cLoc
						end
					end
				end
			end
		end

		return bestLoc
	end
end

return M
