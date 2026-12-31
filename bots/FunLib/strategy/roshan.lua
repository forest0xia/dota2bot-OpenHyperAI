-- ============================================================================
-- strategy/roshan.lua
-- Roshan readiness evaluation, solo Ursa check, and committed Roshan state machine.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 8. Roshan State Machine (5 alive + 14m + Stalemate/Window + Solo Ursa + Strict Lock)
	-- ============================================================================
	local function HasRoshanDropsNear(loc, radius)
		for _, drop in pairs(GetDroppedItemList() or {}) do
			if drop ~= nil and drop.item ~= nil and drop.location ~= nil then
				local n = drop.item:GetName()
				if (n == 'item_aegis' or n == 'item_cheese' or n == 'item_refresher_shard' or n == 'item_roshans_banner')
				and J.GetDistance(drop.location, loc) <= radius then
					return true
				end
			end
		end
		return false
	end

	function S.CanUrsaSoloRoshan(bot)
		if bot == nil or bot:IsNull() or not bot:IsAlive() then return false end
		if bot:GetUnitName() ~= 'npc_dota_hero_ursa' then return false end
		if not J.IsRoshanAlive() then return false end

		local hasLifesteal = false
		for slot = 0, 5 do
			local item = bot:GetItemInSlot(slot)
			if item ~= nil then
				local n = item:GetName()
				if n == 'item_lifesteal' or n == 'item_vladmir' or n == 'item_satanic' or n == 'item_mask_of_madness' then
					hasLifesteal = true
					break
				end
			end
		end
		if not hasLifesteal then return false end

		local ab2 = bot:GetAbilityByName('ursa_overpower')
		local ab3 = bot:GetAbilityByName('ursa_fury_swipes')
		local abR = bot:GetAbilityByName('ursa_enrage')
		-- With Double-Overpower pre-charge (6s wait -> 12 consecutive hits) + Enrage (-80% dmg / -50% stun),
		-- Ursa can cleanly solo Roshan starting at Overpower Lv3 + Fury Swipes Lv4 + Enrage Lv1 + Morbid Mask!
		if ab2 == nil or ab2:GetLevel() < 3 then return false end
		if ab3 == nil or ab3:GetLevel() < 4 then return false end
		if abR == nil or abR:GetLevel() < 1 then return false end
		return true
	end

	function S.IsRoshanCommitted()
		return State.roshanCampaign ~= nil and State.roshanCampaign.active == true
	end

	local function ResolveRoshanLocation(bot, now, roshAlive)
		-- 1. If a live Roshan is visible anywhere (even walking between pits at dusk/dawn), track it directly!
		if State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive() then
			State.roshanPitOverride = nil
			return State.roshanLiveUnit:GetLocation()
		end
		State.roshanLiveUnit = nil
		if now - (State.roshanLastScan or -100) >= 0.6 then
			State.roshanLastScan = now
			for _, u in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS) or {}) do
				if u ~= nil and not u:IsNull() and u:IsAlive() and string.find(u:GetUnitName(), 'roshan') then
					State.roshanLiveUnit = u
					State.roshanPitOverride = nil
					return u:GetLocation()
				end
			end
		end

		-- 2. Use opposite-pit override if predicted pit was recently verified empty while Roshan is alive
		local loc = J.GetCurrentRoshanLocation()
		if State.roshanPitOverride ~= nil and now < State.roshanPitOverride.untilTime then
			loc = State.roshanPitOverride.loc
		else
			State.roshanPitOverride = nil
		end

		-- 3. Self-healing empty-pit check: if Roshan is alive and bot is inside the pit with vision but no Roshan,
		--    flip immediately to the other river pit (handles Night Stalker / Phoenix day-night shifts!)
		if roshAlive and bot ~= nil and not bot:IsNull() and bot:IsAlive() and GetUnitToLocationDistance(bot, loc) <= 340 then
			local found = false
			for _, c in pairs(bot:GetNearbyNeutralCreeps(850) or {}) do
				if J.IsValid(c) and c:IsAlive() and string.find(c:GetUnitName(), 'roshan') then
					State.roshanLiveUnit = c
					found = true
					break
				end
			end
			if not found and IsLocationVisible(loc) then
				local altLoc = (J.GetDistance(loc, J.Utils.RadiantRoshanLoc) < 500)
					and J.Utils.DireRoshanLoc
					or J.Utils.RadiantRoshanLoc
				State.roshanPitOverride = { loc = altLoc, untilTime = now + 25.0 }
				loc = altLoc
			end
		end

		return loc
	end

	-- Patch 7.42 Roshan squad feasibility evaluator (Solo Ursa handled separately by CanUrsaSoloRoshan):
	-- Pure PHYSICAL right-click DPS baseline ONLY (spells/items serve strictly as bonus acceleration!):
	--   1) Pure physical kill duration <= 60s (counting ONLY pit fighters who actually enter the pit),
	--   2) Zero deaths (pit fighters' HP + sustain cleanly absorbs Roshan auto-attacks + AoE Slam + Bash).
	function S.EvaluateRoshanSquadCanKill(units, now, turbo, assumeFullHp)
		if units == nil or #units == 0 then
			return { canKill = false, killSec = 999, effDps = 0, roshHp = 6000, reason = "no_units" }
		end
		if #units == 1 and S.CanUrsaSoloRoshan(units[1]) then
			return { canKill = true, killSec = 18.0, effDps = 450, roshHp = 7500, reason = "ursa_solo" }
		end

		local m = math.max(0, (now or 900) / 60.0) * (turbo and 1.4 or 1.0)
		local roshHp = 6000.0 + 130.0 * math.floor(m)
		local armorMinus = 0
		local hasDeso, hasAC, hasSolar = false, false, false
		local hasTeamSustain, hasMeleeTankSustain, hasMekBurst = false, false, false
		for i = 1, #units do
			local u = units[i]
			if u ~= nil and not u:IsNull() then
				local uName = u:GetUnitName() or ""
				local uRangeS = (u.GetAttackRange and u:GetAttackRange()) or 150
				if not hasDeso and J.HasItem(u, 'item_desolator') then hasDeso = true; armorMinus = armorMinus + 6 end
				if not hasAC and J.HasItem(u, 'item_assault') then hasAC = true; armorMinus = armorMinus + 5 end
				if not hasSolar and (J.HasItem(u, 'item_solar_crest') or J.HasItem(u, 'item_blight_stone')) then hasSolar = true; armorMinus = armorMinus + 2 end
				if uName == 'npc_dota_hero_slardar' then armorMinus = armorMinus + 14
				elseif uName == 'npc_dota_hero_elder_titan' then armorMinus = armorMinus + 12
				elseif uName == 'npc_dota_hero_templar_assassin' or uName == 'npc_dota_hero_dazzle' then armorMinus = armorMinus + 6
				elseif uName == 'npc_dota_hero_nevermore' or uName == 'npc_dota_hero_vengefulspirit' or uName == 'npc_dota_hero_alchemist' then armorMinus = armorMinus + 5
				elseif uName == 'npc_dota_hero_snapfire' then armorMinus = armorMinus + 4 end

				local holderReadyForPit = assumeFullHp
					or ((J.GetHP(u) >= 0.45) and (u.GetMaxMana == nil or (u:GetMaxMana() or 0) <= 0 or J.GetMP(u) >= 0.30))
				if holderReadyForPit and (J.HasItem(u, 'item_mekansm') or J.HasItem(u, 'item_guardian_greaves')) then hasMekBurst = true end
				-- Continuous team-wide sustain vs one-shot burst heals (Mekansm/Greaves = +275 flat HP/fighter, NOT +70% sustain!)
				-- NEVER credit ranged solo Mask of Madness OR one-shot Mekansm (held by an outside-pit support!) as continuous tank sustain!
				if J.HasItem(u, 'item_vladmir') or J.HasItem(u, 'item_crimson_guard')
				or uName == 'npc_dota_hero_juggernaut' or uName == 'npc_dota_hero_abaddon'
				or uName == 'npc_dota_hero_omniknight' or uName == 'npc_dota_hero_dazzle'
				or uName == 'npc_dota_hero_witch_doctor' or uName == 'npc_dota_hero_warlock'
				or uName == 'npc_dota_hero_chen' or uName == 'npc_dota_hero_wisp' then
					hasTeamSustain = true
				elseif (uRangeS <= 230 and (J.HasItem(u, 'item_lifesteal') or J.HasItem(u, 'item_satanic')))
				or uName == 'npc_dota_hero_ursa' or uName == 'npc_dota_hero_huskar' or uName == 'npc_dota_hero_life_stealer'
				or uName == 'npc_dota_hero_alchemist' or uName == 'npc_dota_hero_skeleton_king' or uName == 'npc_dota_hero_troll_warlord' then
					hasMeleeTankSustain = true
				end
			end
		end
		local hasRealSustain = hasTeamSustain or hasMeleeTankSustain

		-- Patch 7.42 live-verified Roshan armor: 30.0 + 0.4 * (floor(m) + 1) (30.4@0m, 34.4@10m, 40.0@24m!)
		local roshArmor = math.max(0.0, 30.0 + 0.4 * (math.floor(m) + 1) - armorMinus)
		local physMult = 1.0 / (1.0 + 0.06 * roshArmor)
		local totalEffDps = 0
		local totalLifestealDps = 0
		local totalPitHp = 0
		local totalPitArmor = 0
		local totalPitRegen = 0
		local maxHeroHp = 0
		local sumHpPct = 0
		local sumLevel = 0
		local coreCount = 0
		local pitFighterCount = 0
		local meleePitCount = 0
		local validCount = 0

		for i = 1, #units do
			local u = units[i]
			if u ~= nil and not u:IsNull() then
				validCount = validCount + 1
				local uName = u:GetUnitName() or ""
				local maxHp = math.max(400, (u.GetMaxHealth and u:GetMaxHealth()) or 1200)
				local curHp = assumeFullHp and maxHp or math.max(0, (u.GetHealth and u:GetHealth()) or maxHp)
				local hpPct = curHp / maxHp
				local dmg = (u.GetAttackDamage and u:GetAttackDamage()) or 65
				local spa = (u.GetSecondsPerAttack and u:GetSecondsPerAttack()) or 1.35
				if spa <= 0.12 then spa = 1.35 end
				local rawPhysDps = dmg / spa
				local lv = (u.GetLevel and u:GetLevel()) or 10
				local uPos = J.GetPosition(u) or 5
				local uRange = (u.GetAttackRange and u:GetAttackRange()) or 150
				sumLevel = sumLevel + lv
				if uPos <= 3 then coreCount = coreCount + 1 end

				-- Pit fighters tank & deal full DPS; ranged low-DPS caster supports still contribute 50% auto/spell assist from pit rim
				local entersPit = (uPos <= 3) or (uRange <= 230) or (rawPhysDps >= 95.0)
					or J.HasItem(u, 'item_desolator') or J.HasItem(u, 'item_assault')
				if entersPit then
					pitFighterCount = pitFighterCount + 1
					if uRange <= 230 then meleePitCount = meleePitCount + 1 end
					sumHpPct = sumHpPct + hpPct
					totalPitHp = totalPitHp + curHp
					totalPitArmor = totalPitArmor + math.max(0, (u.GetArmor and u:GetArmor()) or 8)
					totalPitRegen = totalPitRegen + math.max(0, (u.GetHealthRegen and u:GetHealthRegen()) or 5.0)
					if curHp > maxHeroHp then maxHeroHp = curHp end

					-- Hero & physical-item DPS multipliers (MoM active AS, Manta illusions, Daedalus/Butterfly/etc.)
					local mult = 1.0
					if uName == 'npc_dota_hero_ursa' then mult = 2.35
					elseif uName == 'npc_dota_hero_lone_druid' then mult = 1.65
					elseif uName == 'npc_dota_hero_meepo' then mult = 1.55
					elseif uName == 'npc_dota_hero_troll_warlord' then mult = 1.45
					elseif uName == 'npc_dota_hero_lycan' then mult = 1.35
					elseif uName == 'npc_dota_hero_templar_assassin' or uName == 'npc_dota_hero_slardar' or uName == 'npc_dota_hero_alchemist' then mult = 1.25
					elseif uName == 'npc_dota_hero_phantom_assassin' or uName == 'npc_dota_hero_clinkz' or uName == 'npc_dota_hero_drow_ranger' then mult = 1.22 end
					if J.HasItem(u, 'item_mask_of_madness') then
						mult = mult * 1.12
						if uRange <= 230 then totalPitArmor = math.max(0, totalPitArmor - 8) end
					end
					if J.HasItem(u, 'item_manta') then mult = mult * 1.32; totalPitHp = totalPitHp + curHp * 0.45 end
					if J.HasItem(u, 'item_greater_crit') then mult = mult * 1.25 end

					local heroEffDps = rawPhysDps * mult * physMult
					totalEffDps = totalEffDps + heroEffDps
					if J.HasItem(u, 'item_satanic') then totalLifestealDps = totalLifestealDps + heroEffDps * 0.28
					elseif J.HasItem(u, 'item_mask_of_madness') then totalLifestealDps = totalLifestealDps + heroEffDps * 0.22
					elseif J.HasItem(u, 'item_lifesteal') or J.HasItem(u, 'item_vladmir') then totalLifestealDps = totalLifestealDps + heroEffDps * 0.16 end
				else
					totalEffDps = totalEffDps + rawPhysDps * physMult * 0.50
				end
			end
		end

		if validCount == 0 or pitFighterCount == 0 then
			return { canKill = false, killSec = 999, effDps = 0, roshHp = roshHp, reason = "no_units" }
		end

		-- Patch 7.42 live-calibrated physics: Bash stuns + pit step-backs (~0.95x); subtract exact 20.0 HP/s Roshan regen!
		local realPitDps = totalEffDps * ((pitFighterCount >= 2) and 0.95 or 0.86)
		local netPitDps = math.max(1.0, realPitDps - 20.0)
		local killSec = (realPitDps > 21.0) and (roshHp / netPitDps) or 999.0
		local avgArmor = totalPitArmor / pitFighterCount
		local heroPhysTake = 1.0 / (1.0 + 0.06 * avgArmor)
		local singleTargetDps = ((75.0 + 6.0 * m) / 2.0) * heroPhysTake + 14.0
		-- Inside the 400u pit trigger volume, Roshan Slam hits frontline + nearby pit fighters (~1.25 avg targets when >=3 enter!)
		local slamTargets = (meleePitCount >= 3) and math.min(meleePitCount, 3)
			or ((meleePitCount >= 2) and 1.35 or ((meleePitCount == 1 and pitFighterCount >= 3) and 1.25 or ((pitFighterCount >= 3) and 0.65 or 0.0)))
		local slamDps = (slamTargets > 0) and (((70.0 + 10.0 * m) / 10.0) * slamTargets * 0.75) or 0.0
		local roshOutDps = singleTargetDps + slamDps
		local tankShare = (pitFighterCount >= 3) and 0.50 or ((pitFighterCount == 2) and 0.68 or 0.85)
		local totalIncoming = math.max(0, (roshOutDps - totalLifestealDps * 0.65 - totalPitRegen * 0.75)) * killSec
		local singleTankIncoming = math.max(0, (singleTargetDps - (totalPitRegen / pitFighterCount) - (hasMeleeTankSustain and totalLifestealDps * 0.55 or 0))) * killSec * tankShare
		local sustainMult = hasTeamSustain and 1.60 or (hasMeleeTankSustain and 1.35 or ((meleePitCount == 0) and 0.85 or 1.05))
		local tankSustainMult = hasTeamSustain and 1.70 or (hasMeleeTankSustain and 1.45 or 1.00)
		local avgHpPct = sumHpPct / pitFighterCount
		local avgLv = sumLevel / validCount

		local totalTeamLead = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		local behindRosh = (totalTeamLead < -2500)
		local minAvgLv = turbo and (behindRosh and 10.2 or 9.5) or (behindRosh and 11.5 or 10.5)
		local maxKillSec = behindRosh and 45.0 or 60.0
		local mekEach = hasMekBurst and 275 or 0
		if hasMekBurst then totalPitHp = totalPitHp + mekEach * pitFighterCount end
		local countOk = (validCount >= 3 and coreCount >= 2) or (validCount == 2 and coreCount >= 2 and hasRealSustain) or (validCount == 1 and hasRealSustain and killSec <= 30.0 and totalPitHp >= 1800)
		local levelOk = (avgLv >= minAvgLv) or (hasRealSustain and maxHeroHp >= 1750 and killSec <= 35.0)
		-- Pure physical right-click kill must complete within <= 60s (<= 54s with Mek, <= 48s no sustain; <= 45s behind)
		local timeOk = killSec <= maxKillSec
		-- Zero-death safety margin: BOTH combined pit HP AND rotated frontline tank MUST survive!
		local effMaxHeroHp = maxHeroHp + mekEach
		local frontTankOk = (effMaxHeroHp * tankSustainMult >= singleTankIncoming * 1.15)
			or (hasRealSustain and killSec <= 30.0 and effMaxHeroHp >= 1700)
			or (killSec <= 24.0 and totalPitHp >= 4200)
		local minTankHp = hasRealSustain and 1150 or 1450
		local tankOk = (totalPitHp * sustainMult >= totalIncoming * 1.20) and frontTankOk and (maxHeroHp >= minTankHp) and (assumeFullHp or avgHpPct >= 0.58)
		local canKill = countOk and levelOk and timeOk and tankOk
		local reason = canKill and "ok" or (not countOk and "too_few_heroes" or (not levelOk and "level_too_low" or (not timeOk and "phys_dps_too_low" or "hp_too_low")))

		return {
			canKill = canKill,
			killSec = killSec,
			effDps = realPitDps,
			roshHp = roshHp,
			roshArmor = roshArmor,
			totalSquadHp = totalPitHp,
			reason = reason,
		}
	end

	function S.EvaluateRoshanDecision(bot)
		S.UpdateTracker()
		local now = DotaTime()
		local turbo = common.IsTurbo()
		local roshAlive = J.IsRoshanAlive()
		local roshLoc = ResolveRoshanLocation(bot, now, roshAlive)
		local stagingLoc, stagingTowerSlot = common.GetNearestAlliedTowerStagingLoc(roshLoc)
		local towerName = common.GetTowerDisplayName(stagingTowerSlot)
		local humanWaitSec = turbo and 35.0 or 45.0

		local aliveAllies = 0
		local aliveBots = 0
		local aliveEnemies = 0
		local longDeadEnemies = 0
		local longDeadThreshold = turbo and 15.0 or 30.0
		local allAliveUnits, allAliveBotUnits = {}, {}
		for _, ally in pairs(State.allies) do
			if ally.alive then
				aliveAllies = aliveAllies + 1
				if ally.unit ~= nil and not ally.unit:IsNull() then
					allAliveUnits[#allAliveUnits + 1] = ally.unit
					if not ally.isHuman then
						allAliveBotUnits[#allAliveBotUnits + 1] = ally.unit
					end
				end
				if not ally.isHuman then aliveBots = aliveBots + 1 end
			end
		end
		for _, enemy in pairs(State.enemies) do
			if enemy.alive then
				aliveEnemies = aliveEnemies + 1
			elseif enemy.reviveTime > longDeadThreshold then
				longDeadEnemies = longDeadEnemies + 1
			end
		end
		local deadAllies = 5 - aliveAllies
		local deadEnemies = 5 - aliveEnemies

		local myTeam = GetTeam()
		local ourAncient = GetAncient(myTeam)
		local ancientUnderSiege = ourAncient ~= nil and J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 1600) >= 2 and J.GetHP(ourAncient) < 0.75
		local baseSafe = J.Utils.CountEnemyHeroesOnHighGround(myTeam) == 0
			and (ourAncient == nil or J.Utils.CountEnemyHeroesNear(ourAncient:GetLocation(), 2400) == 0)

		-- Detect brand-new human ping on Roshan pit (uses GameTime() + strict deduplication!)
		local humanPingApproved = false
		local humanPingFullEval = nil
		local humanPingBotsEval = nil
		local pingHuman, roshPing = common.DetectNewHumanPingNear({ roshLoc, J.Utils.RadiantRoshanLoc, J.Utils.DireRoshanLoc }, 1150, State.lastRoshanPingTime)
		if pingHuman ~= nil and roshPing ~= nil then
			State.lastRoshanPingTime = roshPing.time
			local replyBot = (bot ~= nil and not bot:IsNull()) and bot or nil
			local activeCamp = State.roshanCampaign
			if not roshAlive then
				local msg = Localization.Get('say_roshan_ping_not_up')
				if msg and replyBot ~= nil then
					common.SendTeamChatOnce(replyBot, 'roshan_ping_reply', msg, 1.0)
				end
			elseif activeCamp ~= nil and activeCamp.active then
				-- Already gathering/active -> reset human arrival wait timer cleanly!
				activeCamp.humanWaitDeadline = now + humanWaitSec
				activeCamp.gatherStartedAt = now
				activeCamp.lastHumanCallAt = now
				local remSec = math.max(1, math.ceil(activeCamp.humanWaitDeadline - now))
				local fmt = Localization.Get('say_roshan_ping_reset')
				if fmt and replyBot ~= nil then
					local okFmt, msg = pcall(string.format, fmt, remSec, towerName)
					if common.SendTeamChatOnce(replyBot, 'roshan_ping_reply', okFmt and msg or fmt, 1.0) then
						pcall(replyBot.ActionImmediate_Ping, replyBot, stagingLoc.x, stagingLoc.y, true)
					end
				end
			else
				humanPingFullEval = S.EvaluateRoshanSquadCanKill(allAliveUnits, now, turbo, true)
				humanPingBotsEval = S.EvaluateRoshanSquadCanKill(allAliveBotUnits, now, turbo, true)
				if not baseSafe or not humanPingFullEval.canKill then
					local msg = Localization.Get('say_roshan_ping_reject')
					if msg and replyBot ~= nil then
						common.SendTeamChatOnce(replyBot, 'roshan_ping_reply', msg, 1.0)
					end
				else
					humanPingApproved = true
					State.roshanAbortCooldownUntil = -100
					State.tormentorHumanTriggered = false
					State.tormentorLockActive = false
				end
			end
		end

		-- First Tormentor hard lock prevents STARTING a new bot-initiated Roshan, but NEVER hijacks
		-- an already-committed Roshan fight or an accepted human Roshan ping!
		if not S.IsRoshanCommitted() and not humanPingApproved and S.GetTormentorLockLevel() == "hard" then
			return { active = false, isSolo = false, phase = "yield_tormentor", reason = "tormentor_hard", roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
		end

		-- 1. Check active committed team Roshan campaign (STRICT exit rules + two-phase gather -> attack!)
		local camp = State.roshanCampaign
		if camp ~= nil and camp.active then
			local shouldExit = false
			local exitReason = nil

			if not roshAlive then
				if camp.roshKilledAt == nil then
					camp.roshKilledAt = now
				end
				-- Grace window (1.2s spawn bounce + up to 10s while drops remain on pit floor for human pass / slot handoff!)
				if ((now - camp.roshKilledAt >= 1.2 and not HasRoshanDropsNear(roshLoc, 1200)) or (now - camp.roshKilledAt) > 10.0) then
					shouldExit = true
					exitReason = "roshan_dead"
				end
			elseif aliveAllies < 2 then
				shouldExit = true
				exitReason = "too_few_allies"
			elseif ancientUnderSiege then
				shouldExit = true
				exitReason = "ancient_siege"
			elseif camp.startPitSide ~= nil and ((roshLoc.x < 0) and "top" or "bot") ~= camp.startPitSide
			and camp.reason ~= "rosh_human_ping" then
				-- Roshan relocated across the entire map at a 5-min day/night boundary!
				-- Abort cleanly unless enemy team is wiped (>=3 dead) and our squad is healthy (>=70% avg HP)
				-- so 5 battered heroes NEVER waste 2.5 minutes walking home & across the whole map!
				local sumHpR, cntHpR = 0, 0
				for _, al in pairs(State.allies) do if al.alive then sumHpR = sumHpR + (al.hp or 1.0); cntHpR = cntHpR + 1 end end
				local avgHpR = (cntHpR > 0) and (sumHpR / cntHpR) or 1.0
				if deadEnemies < 3 or avgHpR < 0.70 then
					shouldExit = true
					exitReason = "roshan_relocated"
				else
					camp.startPitSide = (roshLoc.x < 0) and "top" or "bot"
				end
			elseif camp.reason ~= "rosh_human_ping" and common.IsEnemyThreateningOurHighGround() then
				local roshHpCheck = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive())
					and J.GetHP(State.roshanLiveUnit) or 1.0
				if camp.stage ~= "attack" or roshHpCheck > 0.35 then
					shouldExit = true
					exitReason = "enemy_pressing_hg"
				end
			else
				-- Sole Enemy-Contest Abort Rule (Invariant I-4 — User Spec Verbatim):
				-- NEVER abort just because dead enemies respawned in their fountain (respawn is expected;
				-- the bet is finishing Roshan before they arrive!). Abort ONLY when ALL 3 hold simultaneously:
				--   1) Live/recent enemy heroes are ACTUALLY spotted right beside the Roshan pit (<=2200u);
				--   2) Our squad cannot beat the enemies contesting the pit;
				--   3) Roshan cannot be killed within ~5 seconds (otherwise burst-finish & snatch Aegis!).
				local liveEval = S.EvaluateRoshanSquadCanKill(allAliveUnits, now, turbo, false)
				local roshHasUnit = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive())
				local roshCurHp = roshHasUnit and (State.roshanLiveUnit:GetHealth() or liveEval.roshHp) or liveEval.roshHp
				local roshHpPct = roshHasUnit and J.GetHP(State.roshanLiveUnit) or 1.0
				local remKillSec = roshCurHp / math.max(1.0, liveEval.effDps or 1.0)
				local totalLeadR = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)

				local pitEnemyCount, pitEnemyNW = 0, 0
				for _, enemy in pairs(State.enemies) do
					if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0)
					and (enemy.lastSeenAgo or 999) <= 4.0 and J.GetDistance(enemy.lastLoc, roshLoc) <= 2200 then
						pitEnemyCount = pitEnemyCount + 1
						pitEnemyNW = pitEnemyNW + (enemy.nw or 0) * (enemy.hasAegis and 2.0 or 1.0)
					end
				end

				-- C-11 Casualty Matrix + Invariant I-4 (User Spec):
				--   * Our team suffered a casualty (aliveAllies < aliveEnemies) & Roshan > 5s left -> ABORT!
				--   * Neither side down (5v5) & we are BEHIND -> ABORT ONLY when enemies actually contest the pit
				--     (never abort just because a dead enemy respawned 10,000u away in their Fountain while Rosh is half-dead!)
				if remKillSec > 5.0 and camp.reason ~= "rosh_human_ping" then
					if aliveAllies < 5 and aliveAllies < aliveEnemies then
						shouldExit = true; exitReason = "ally_casualty"
					elseif aliveAllies == aliveEnemies and totalLeadR < -1500
					and (pitEnemyCount >= 2 or (camp.stage ~= "attack" and pitEnemyCount >= 1)) then
						shouldExit = true; exitReason = "behind_even_casualty"
					end
				end

				if not shouldExit and pitEnemyCount >= 1 and remKillSec > 5.0 and camp.reason ~= "rosh_human_ping" then
					local effNow = S.GetEffectiveTeamNW()
					local pitFight = S.EvaluateAreaFight(roshLoc, 2200)
					local cannotBeatPitEnemies = (pitFight.enemyCount >= 1 and pitFight.ratio < 0.82)
						or (pitEnemyCount >= 2 and effNow.allyLiveNW < pitEnemyNW + 1200)
					if cannotBeatPitEnemies then
						shouldExit = true
						exitReason = "enemy_contest_abort"
					end
				end
				-- Emergency anti-Roshan-death failsafe if frontline fighters are battered, Roshan > 6s left,
				-- AND either no healthy teammate (>=45% HP) remains OR >=2 pit fighters already dropped <34% HP while Roshan >25% HP!
				if not shouldExit and camp.stage == "attack" and remKillSec > 6.0 then
					local pitFighters, batteredFighters, maxFighterHpPct, maxFighterHp, healthyNearby, maxNearbyHpPct = 0, 0, 0, 0, 0, 0
					for _, ally in pairs(State.allies) do
						if ally.alive and ally.loc ~= nil and ally.unit ~= nil and not ally.unit:IsNull() then
							local dPit = J.GetDistance(ally.loc, roshLoc)
							local uRangeB = (ally.unit.GetAttackRange and ally.unit:GetAttackRange()) or 150
							local uDmgB = (ally.unit.GetAttackDamage and ally.unit:GetAttackDamage()) or 60
							local uSpaB = (ally.unit.GetSecondsPerAttack and ally.unit:GetSecondsPerAttack()) or 1.5
							if uSpaB <= 0.12 then uSpaB = 1.5 end
							local isPitCapable = ((ally.pos or 5) <= 3) or (uRangeB <= 350) or ((uDmgB / uSpaB) >= 95.0)
							if dPit <= 1600 and isPitCapable then
								if (ally.hp or 1.0) >= 0.45 then healthyNearby = healthyNearby + 1 end
								if (ally.hp or 1.0) > maxNearbyHpPct then maxNearbyHpPct = ally.hp or 1.0 end
							end
							if dPit <= 950 and ((ally.pos or 5) <= 3 or dPit <= 520) then
								pitFighters = pitFighters + 1
								if (ally.hp or 1.0) < 0.34 then batteredFighters = batteredFighters + 1 end
								if (ally.hp or 1.0) > maxFighterHpPct then maxFighterHpPct = ally.hp or 1.0 end
								if (ally.unit:GetHealth() or 0) > maxFighterHp then maxFighterHp = ally.unit:GetHealth() or 0 end
							end
						end
					end
					local twoCoresMauled = (batteredFighters >= 2 and roshHpPct > 0.25 and maxNearbyHpPct < 0.52)
					if pitFighters >= 1 and (twoCoresMauled or (healthyNearby == 0 and (maxFighterHpPct < 0.28 or maxFighterHp < 380))) then
						shouldExit = true
						exitReason = "squad_battered"
					end
				end
				if not shouldExit and aliveAllies < 5 and remKillSec > 5.0 and camp.reason ~= "rosh_human_ping" and not liveEval.canKill then
					shouldExit = true; exitReason = "squad_cannot_finish"
				end
			end

			if shouldExit then
				if exitReason ~= "roshan_dead" then
					local abortCd = (exitReason == "roshan_relocated") and 18.0
						or ((exitReason == "squad_battered") and (turbo and 95.0 or 180.0) or (turbo and 75.0 or 120.0))
					State.roshanAbortCooldownUntil = now + abortCd
				end
				State.roshanCampaign = nil
				return { active = false, isSolo = false, phase = "exited", reason = exitReason, roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
			end

			camp.healFlags = camp.healFlags or {}
			local needHeal = common.CheckBotNeedsFountainRefill(bot, camp.healFlags, roshLoc, camp.stage ~= "attack")

			-- Pre-shove >= 2 advantage lanes (GetLaneFrontAmount >= 0.50) BEFORE gathering for Roshan!
			local preShoveLoc = nil
			if camp.stage == "pre_shove" and roshAlive then
				local advLanes = 0
				local bestUnpushedLoc, bestUnpushedDist = nil, 99999
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					local amt = GetLaneFrontAmount(myTeam, ln, false) or 0.5
					if amt >= 0.50 then
						advLanes = advLanes + 1
					elseif bot ~= nil and not bot:IsNull() and bot:IsAlive() then
						local lf = GetLaneFrontLocation(myTeam, ln, 0)
						if lf ~= nil then
							local d = GetUnitToLocationDistance(bot, lf)
							local enNear = J.GetEnemiesNearLoc(lf, 1300) or {}
							if d <= 4200 and #enNear <= 1 and d < bestUnpushedDist then
								bestUnpushedDist = d
								bestUnpushedLoc = lf
							end
						end
					end
				end
				local preShoveMax = (camp.reason == "rosh_temp_adv") and 7.0 or 10.0
				if advLanes >= 2 or (now - (camp.startedAt or now)) >= preShoveMax or deadEnemies >= 2 then
					-- Go DIRECTLY to pit ("attack") when bots do not need to wait for a human — zero backward tower detour!
					camp.stage = camp.needsHuman and "gather" or "attack"
					camp.gatherStartedAt = now
					if camp.stage == "attack" then camp.attackStartedAt = now end
				elseif not needHeal and bestUnpushedLoc ~= nil and (J.GetPosition(bot) <= 4 or bestUnpushedDist <= 1800) then
					preShoveLoc = bestUnpushedLoc
				end
			end

			-- Two-phase sticky transition: "gather" (at nearest allied tower) -> "attack" (march to Roshan pit!)
			if camp.stage == "gather" and roshAlive then
				local gatheredAllies = 0
				local gatheredBots = 0
				local missingHumans = {}
				local gatheredUnits = {}
				for pid, ally in pairs(State.allies) do
					if ally.alive and ally.loc ~= nil then
						local atTower = J.GetDistance(ally.loc, stagingLoc) <= 1400
						local atPit = J.GetDistance(ally.loc, roshLoc) <= 1600
						if (atTower or atPit) and not camp.healFlags[pid] then
							gatheredAllies = gatheredAllies + 1
							if not ally.isHuman then
								gatheredBots = gatheredBots + 1
							end
							if ally.unit ~= nil and not ally.unit:IsNull() then
								gatheredUnits[#gatheredUnits + 1] = ally.unit
							end
						elseif ally.isHuman then
							missingHumans[#missingHumans + 1] = ally
						end
					end
				end
				if aliveBots >= 3 and gatheredBots >= aliveBots then
					if camp.fullBotsAt == nil then camp.fullBotsAt = now end
				else
					camp.fullBotsAt = nil
				end

				local gatherEval = S.EvaluateRoshanSquadCanKill(gatheredUnits, now, turbo, false)
				local roshDamaged = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and J.GetHP(State.roshanLiveUnit) < 0.95)

				-- Multi-human aware (0..5 humans): if current squad cannot beat Roshan and 1+ humans are absent,
				-- call them by exact position + hero name on a 10s countdown & disband on expiry!
				if (camp.needsHuman or #missingHumans > 0) and #missingHumans > 0 and not gatherEval.canKill and not roshDamaged then
					if camp.humanWaitDeadline == nil then
						camp.humanWaitDeadline = now + humanWaitSec
					end
					if now >= camp.humanWaitDeadline then
						if bot ~= nil and not bot:IsNull() then
							local msg = Localization.Get('say_roshan_abort_wait')
							if msg then common.SendTeamChatOnce(bot, 'roshan_abort_wait', msg, 10) end
						end
						State.roshanAbortCooldownUntil = now + (turbo and 55.0 or 90.0)
						State.roshanCampaign = nil
						return { active = false, isSolo = false, phase = "exited", reason = "human_wait_timeout", roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
					elseif bot ~= nil and not bot:IsNull() and bot:IsAlive() then
						if camp.lastHumanCallAt == nil or (now - camp.lastHumanCallAt) >= 10.0 then
							local remSec = math.max(1, math.ceil(camp.humanWaitDeadline - now))
							local missingNames = common.FormatPositionPlayers(missingHumans)
							local fmt = Localization.Get('say_roshan_call_human_countdown')
							if fmt then
								local okFmt, msg = pcall(string.format, fmt, missingNames, remSec, towerName)
								if common.SendTeamChatOnce(bot, 'roshan_human_countdown', okFmt and msg or fmt, 9.5) then
									pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
								end
							end
							camp.lastHumanCallAt = now
						end
					end
				else
					if #missingHumans == 0 or gatherEval.canKill then
						camp.humanWaitDeadline = nil
						camp.lastHumanCallAt = nil
					end
					local fullTeamReady = (aliveAllies >= 3 and gatheredAllies >= aliveAllies)
					local botsReadyAfterGrace = (camp.fullBotsAt ~= nil and (now - camp.fullBotsAt) >= 15.0 and gatheredBots >= math.min(4, aliveBots))
					local gatherTimeout = ((now - (camp.gatherStartedAt or camp.startedAt)) >= 40.0)
					if (gatherEval.canKill and (fullTeamReady or botsReadyAfterGrace or (gatherTimeout and gatheredAllies >= 3)))
					or (roshDamaged and gatheredAllies >= 3) then
						camp.stage = "attack"
						camp.attackStartedAt = now
					elseif gatherTimeout and not gatherEval.canKill then
						if bot ~= nil and not bot:IsNull() then
							local msg = Localization.Get('say_roshan_abort_wait')
							if msg then common.SendTeamChatOnce(bot, 'roshan_abort_wait', msg, 10) end
						end
						State.roshanAbortCooldownUntil = now + (turbo and 60.0 or 100.0)
						State.roshanCampaign = nil
						return { active = false, isSolo = false, phase = "exited", reason = "gather_weak_timeout", roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
					end
				end
			end

			local phase = (not roshAlive) and "pickup"
				or (camp.stage == "attack" and "attack"
				or (preShoveLoc ~= nil and "pre_shove" or "gather"))
			local roshDesire = roshAlive and 0.96 or 0.985
			-- Never yank a bot out of an active mid-lane teamfight (`ATK(0.95)`) while far (>2300u) from the Roshan pit,
			-- but keep full 0.96 pit lock inside <=2300u so lone pit scouts never hijack fighters into enemy jungle!
			if roshAlive and bot ~= nil and not bot:IsNull() and bot:IsAlive()
			and GetUnitToLocationDistance(bot, roshLoc) > 2300 and J.GetHP(bot) >= 0.30
			and #J.GetNearbyHeroes(bot, 1100, true, BOT_MODE_NONE) >= 1 then
				roshDesire = 0.86
			end
			return {
				active = true,
				isSolo = false,
				phase = phase,
				reason = camp.reason,
				roshanLoc = roshLoc,
				stagingLoc = stagingLoc,
				shoveLoc = preShoveLoc,
				needHeal = needHeal,
				desire = roshDesire,
			}
		end

		-- 1.5. C-11 Behind 5v5 Pit-Ambush Wait ('两个大队遇上: 自己劣势则让对面先打，排眼等待，打到一半对面血量降了再开战；己方减员则放弃'):
		-- Strictly require full 5 alive (no down-hero 3v5 suicide!) and manageable deficit (>=-8.5k);
		-- only switch from ambush_wait to ambush_engage once >=4 healthy allies are actually staged near pit!
		local totalLeadPre = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		if roshAlive and baseSafe and aliveAllies >= 5 and totalLeadPre < -1500 and totalLeadPre >= -8500 then
			local pitEnCnt, pitEnHpSum = 0, 0
			for _, en in pairs(State.enemies) do
				if en.alive and en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0)
				and (en.lastSeenAgo or 999) <= 6.0 and J.GetDistance(en.lastLoc, roshLoc) <= 1800 then
					pitEnCnt = pitEnCnt + 1
					local eHp = (en.unit ~= nil and not en.unit:IsNull() and en.unit:CanBeSeen()) and J.GetHP(en.unit) or (en.hp or 1.0)
					pitEnHpSum = pitEnHpSum + eHp
				end
			end
			if pitEnCnt >= 3 then
				local alliesStagedPit = 0
				for _, alP in pairs(State.allies) do
					if alP.alive and alP.loc ~= nil and (alP.hp or 1.0) >= 0.45 and J.GetDistance(alP.loc, roshLoc) <= 2600 then
						alliesStagedPit = alliesStagedPit + 1
					end
				end
				local avgEnHp = pitEnHpSum / pitEnCnt
				local roshHpP = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive())
					and J.GetHP(State.roshanLiveUnit) or 1.0
				local pitFightA = S.EvaluateAreaFight(roshLoc, 2200)
				local ambushHoldLoc = J.VectorTowards(roshLoc, J.GetTeamFountain(), 1150)
				if alliesStagedPit >= math.min(4, pitEnCnt) and (avgEnHp <= 0.68 or roshHpP <= 0.55 or pitFightA.ratio >= 0.96) then
					return {
						active = true, isSolo = false, phase = "ambush_engage", reason = "rosh_behind_ambush_engage",
						roshanLoc = roshLoc, stagingLoc = roshLoc, needHeal = false, desire = 0.95,
					}
				else
					return {
						active = true, isSolo = false, phase = "ambush_wait", reason = "rosh_behind_ambush_wait",
						roshanLoc = roshLoc, stagingLoc = ambushHoldLoc, needHeal = false, desire = 0.88,
					}
				end
			end
		end

		-- 2. Try starting a new team Roshan campaign:
		--    Precondition: 5 allies alive + >=14m (Turbo 10m) + Roshan alive + base safe
		--    Push-first rule: if an active team push campaign is already underway (e.g. just wiped
		--    the enemy mid-push!), finish taking that tower (and both Barracks for T3!) BEFORE Roshan!
		local eff = S.GetEffectiveTeamNW()
		local minRoshTime = turbo and (10 * 60) or (14 * 60)
		local roshLongDead, roshCoreDead = 0, 0
		local totalLeadR = (State.totalAllyNW or 0) - (State.totalEnemyNW or 0)
		local behindRoshWin = (totalLeadR < -3200)
		local isFastRoshEra = (not behindRoshWin) and (now >= (turbo and 14 * 60 or 26 * 60))
		local roshLongThresh = behindRoshWin and (turbo and 18.0 or 28.0) or (turbo and (isFastRoshEra and 11.0 or 14.0) or (isFastRoshEra and 18.0 or 24.0))
		local enemyListR = {}
		for _, enemy in pairs(State.enemies) do enemyListR[#enemyListR + 1] = enemy end
		table.sort(enemyListR, function(a, b) return (a.nw or 0) > (b.nw or 0) end)
		for idx, enemy in ipairs(enemyListR) do
			if not enemy.alive and (enemy.reviveTime or 0) > roshLongThresh then
				roshLongDead = roshLongDead + 1
				if idx <= 2 then roshCoreDead = roshCoreDead + 1 end
			end
		end
		-- Behind teams sneak Roshan on >=2 long-dead enemies (relaxed near-pit when >=3 allies already right next to pit!);
		-- Even/stalemate teams (>=22m / Turbo 11m, within -2800 NW, 5 alive) contest Roshan when enemies show far away or core dies!
		local nearPitAlliesPre = common.CountAliveAlliesNearLoc and common.CountAliveAlliesNearLoc(roshLoc, 2800) or 0
		local isWindow = behindRoshWin and ((roshLongDead >= 3 and eff.liveLead >= 1200) or (roshLongDead >= 2 and totalLeadR >= -6000 and (eff.liveLead >= 2200 or (nearPitAlliesPre >= 3 and eff.liveLead >= 800))))
			or ((not behindRoshWin) and ((roshLongDead >= 2 and eff.liveLead >= (isFastRoshEra and 600 or 1200))
				or (roshLongDead >= 1 and roshCoreDead >= 1 and eff.liveLead >= (isFastRoshEra and 1200 or 2600))))
		local isStrongLead = (not behindRoshWin) and (aliveAllies >= 5 and eff.liveLead >= (isFastRoshEra and 2400 or 3800))
		local ecoSumm = S.GetTeamEconomySummary and S.GetTeamEconomySummary() or nil
		local farEnemiesRosh = 0
		for _, en in pairs(State.enemies) do
			if en.alive and en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0)
			and (en.lastSeenAgo or 999) <= 8.0 and J.GetDistance(en.lastLoc, roshLoc) >= 3800 then
				farEnemiesRosh = farEnemiesRosh + 1
			end
		end
		local nearPitAlliesSneak = common.CountAliveAlliesNearLoc and common.CountAliveAlliesNearLoc(roshLoc, 3800) or nearPitAlliesPre
		local isStalemateSneak = (not behindRoshWin) and aliveAllies >= 5 and totalLeadR >= -2800
			and now >= (turbo and 11 * 60 or 22 * 60)
			and ((ecoSumm ~= nil and (ecoSumm.stalemateDuration or 0) >= (turbo and 75 or 150)
					and ((roshLongDead >= 1) or (farEnemiesRosh >= 3 and nearPitAlliesSneak >= 3)))
				or (farEnemiesRosh >= 4 and nearPitAlliesPre >= 3))

		local activePushInProgress = false
		local pCamp = State.pushCampaign
		if pCamp ~= nil and pCamp.active then
			-- Only delay Roshan for an already-committed Tier 3+ High-Ground siege (or when we already hold Aegis);
			-- never sacrifice a free Roshan window just to chip an outer T1/T2 tower!
			if pCamp.targetTier >= 3 or eff.teamHasAegis then
				activePushInProgress = true
			end
		end

		local isPostHG = (now <= (State.postHGRoshanPendingUntil or -100))

		if roshAlive and baseSafe and not eff.teamHasAegis then
			local roshOnCooldown = (now < (State.roshanAbortCooldownUntil or -100))
			local pitSecLeft = 300 - (now % 300)
			local nearPitAllies = common.CountAliveAlliesNearLoc and common.CountAliveAlliesNearLoc(roshLoc, 2800) or 0
			local nearPitRelocation = (pitSecLeft <= 45) or (pitSecLeft <= 68 and nearPitAllies < 3)
			local activeAwayClash = false
			local engagedAway = 0
			for _, ally in pairs(State.allies) do
				if ally.alive and ally.loc ~= nil and ally.unit ~= nil and not ally.unit:IsNull()
				and J.GetDistance(ally.loc, roshLoc) > 1800 and #J.GetNearbyHeroes(ally.unit, 1150, true, BOT_MODE_NONE) >= 1 then
					engagedAway = engagedAway + 1
				end
			end
			if engagedAway >= 2 then activeAwayClash = true end
			local teamTriggerReason = nil
			if humanPingApproved then
				teamTriggerReason = "rosh_human_ping"
			elseif isPostHG and aliveAllies >= 4 and not roshOnCooldown and not activeAwayClash then
				-- Immediately take Roshan right after breaking High Ground (T3 + both Barracks) before 2nd HG!
				teamTriggerReason = "rosh_post_hg"
				State.postHGRoshanPendingUntil = -100
			elseif not activePushInProgress and not activeAwayClash and not roshOnCooldown and not nearPitRelocation and aliveAllies >= 4 and now >= minRoshTime and (isWindow or isStrongLead or isStalemateSneak) then
				-- Blind 5v5 `rosh_lead` sanity check (e.g. 23:00 with all 5 enemies alive, >=3 in fog, enemy tower near pit,
				-- and an isolated enemy visible right nearby): briefly defer (<=18s) so 5-man picks off the isolated target FIRST!
				local deferForEasyPickoff = false
				if not isWindow and not isStalemateSneak and deadEnemies == 0 then
					local unseenCnt, isoEnemy = 0, nil
					for _, en in pairs(State.enemies) do
						if en.alive then
							local seenNow = en.lastLoc ~= nil and (en.lastLoc.x ~= 0 or en.lastLoc.y ~= 0) and (en.lastSeenAgo or 999) <= 5.0
							if not seenNow then
								unseenCnt = unseenCnt + 1
							elseif J.GetDistance(en.lastLoc, roshLoc) <= 3600 then
								local nearOthers = 0
								for _, oe in pairs(State.enemies) do
									if oe ~= en and oe.alive and oe.lastLoc ~= nil and (oe.lastSeenAgo or 999) <= 6.0
									and J.GetDistance(oe.lastLoc, en.lastLoc) <= 1800 then
										nearOthers = nearOthers + 1
									end
								end
								if nearOthers == 0 then isoEnemy = en end
							end
						end
					end
					if unseenCnt >= 3 and isoEnemy ~= nil then
						if State.roshPickoffDeferSince == nil then State.roshPickoffDeferSince = now end
						if (now - State.roshPickoffDeferSince) < 18.0 then deferForEasyPickoff = true end
					else
						State.roshPickoffDeferSince = nil
					end
				else
					State.roshPickoffDeferSince = nil
				end
				local pos1TooFarNoTp = false
				if not isWindow and deadEnemies < 2 then
					for _, al in pairs(State.allies) do
						if al.alive and al.pos == 1 and al.loc ~= nil and not al.canTP and J.GetDistance(al.loc, roshLoc) > 7200 then
							pos1TooFarNoTp = true; break
						end
					end
				end
				if not deferForEasyPickoff and not pos1TooFarNoTp and common.CanTeamTakeRoshanNow(now, isWindow or isStalemateSneak) then
					teamTriggerReason = isWindow and "rosh_temp_adv" or (isStalemateSneak and "rosh_stalemate" or "rosh_lead")
				end
			end

			if teamTriggerReason ~= nil then
				State.pushCampaign = nil
				State.gankPlan = nil
				local initHealFlags = {}
				local healthyAllies = {}
				local humanHealthyInGroup = false
				for pid, ally in pairs(State.allies) do
					if ally.alive and ally.unit ~= nil and not ally.unit:IsNull() and ally.loc ~= nil then
						local needsRefill = common.CheckBotNeedsFountainRefill(ally.unit, initHealFlags, roshLoc, true)
						if not needsRefill then
							healthyAllies[#healthyAllies + 1] = ally
						end
					end
				end

				local botsEval = humanPingBotsEval or S.EvaluateRoshanSquadCanKill(allAliveBotUnits, now, turbo, true)
				local fullEval = humanPingFullEval or S.EvaluateRoshanSquadCanKill(allAliveUnits, now, turbo, true)
				local needsHuman = (not botsEval.canKill) and (aliveAllies > aliveBots)

				-- Skip backward tower-gather when our healthy squad is ALREADY grouped together (especially right after
				-- breaking High Ground `rosh_post_hg`!) — UNLESS bots need the human and the human isn't in the group!
				local skipGather = false
				if #healthyAllies >= 3 then
					local cx, cy = 0, 0
					for i = 1, #healthyAllies do
						cx = cx + healthyAllies[i].loc.x
						cy = cy + healthyAllies[i].loc.y
					end
					cx = cx / #healthyAllies
					cy = cy / #healthyAllies
					local centroid = Vector(cx, cy, 0)
					local groupedHealthy, groupedHealthyCores, minCoreHp = 0, 0, 1.0
					local sumDistRosh, sumDistStage = 0, 0
					for i = 1, #healthyAllies do
						if J.GetDistance(healthyAllies[i].loc, centroid) <= 2800 then
							groupedHealthy = groupedHealthy + 1
							if healthyAllies[i].isHuman then humanHealthyInGroup = true end
							if healthyAllies[i].pos ~= nil and healthyAllies[i].pos <= 3 then
								groupedHealthyCores = groupedHealthyCores + 1
								if (healthyAllies[i].hp or 1.0) < minCoreHp then minCoreHp = healthyAllies[i].hp or 1.0 end
							end
							sumDistRosh = sumDistRosh + J.GetDistance(healthyAllies[i].loc, roshLoc)
							sumDistStage = sumDistStage + J.GetDistance(healthyAllies[i].loc, stagingLoc)
						end
					end
					local stageToRosh = J.GetDistance(stagingLoc, roshLoc)
					if minCoreHp >= 0.76 then
						if teamTriggerReason == "rosh_post_hg" and (groupedHealthy >= 4 or (groupedHealthy >= 3 and groupedHealthyCores >= 2)) then
							skipGather = true
						elseif (groupedHealthy >= 4 or (now >= (turbo and 13 * 60 or 26 * 60) and groupedHealthy >= 3 and groupedHealthyCores >= 2))
						and (sumDistRosh / groupedHealthy) <= ((sumDistStage / groupedHealthy) + stageToRosh + 800) then
							skipGather = true
						end
					end
				end
				if needsHuman and not humanHealthyInGroup then
					skipGather = false
				end

				local advLanesInit = 0
				for _, ln in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
					if (GetLaneFrontAmount(myTeam, ln, false) or 0.5) >= 0.50 then
						advLanesInit = advLanesInit + 1
					end
				end
				local needPreShoveInit = (advLanesInit < 2)
					and teamTriggerReason ~= "rosh_human_ping"
					and teamTriggerReason ~= "rosh_post_hg"
					and deadEnemies < 2
				-- Pure-bot teams march directly to pit (no 25s backward outer-tower gather detour!) so total time stays <=60s!
				if not needsHuman then skipGather = true end

				local initStage = needPreShoveInit and "pre_shove" or (skipGather and "attack" or "gather")
				State.roshanCampaign = {
					active = true,
					startedAt = now,
					startPitSide = (roshLoc.x < 0) and "top" or "bot",
					reason = teamTriggerReason,
					roshKilledAt = nil,
					stage = initStage,
					attackStartedAt = skipGather and now or nil,
					pitEngagedAt = nil,
					gatherStartedAt = now,
					fullBotsAt = nil,
					healFlags = initHealFlags,
					needsHuman = needsHuman,
					humanTriggered = (teamTriggerReason == "rosh_human_ping"),
					humanWaitDeadline = (needsHuman and not skipGather) and (now + humanWaitSec) or nil,
					lastHumanCallAt = now,
				}
				if bot ~= nil and not bot:IsNull() then
					if teamTriggerReason == "rosh_human_ping" then
						local fmt = Localization.Get('say_roshan_ping_accept')
						if fmt then
							local okFmt, msg = pcall(string.format, fmt, math.max(8, math.ceil(fullEval.killSec)), towerName)
							if common.SendTeamChatOnce(bot, 'roshan_ping_reply', okFmt and msg or fmt, 1.0) then
								local pLoc = skipGather and roshLoc or stagingLoc
								pcall(bot.ActionImmediate_Ping, bot, pLoc.x, pLoc.y, true)
							end
						end
					elseif skipGather then
						local msg = Localization.Get('say_roshan_go_direct')
						if msg and common.SendTeamChatOnce(bot, 'roshan_go_call', msg, 30) then
							pcall(bot.ActionImmediate_Ping, bot, roshLoc.x, roshLoc.y, true)
						end
					else
						local fmt = Localization.Get('say_roshan_go')
						if fmt then
							local okFmt, msg = pcall(string.format, fmt, towerName)
							msg = okFmt and msg or fmt
							if common.SendTeamChatOnce(bot, 'roshan_go_call', msg, 30) then
								pcall(bot.ActionImmediate_Ping, bot, stagingLoc.x, stagingLoc.y, true)
							end
						end
					end
				end
				local needHeal = common.CheckBotNeedsFountainRefill(bot, State.roshanCampaign.healFlags, roshLoc, not skipGather)
				return {
					active = true,
					isSolo = false,
					phase = initStage,
					reason = teamTriggerReason,
					roshanLoc = roshLoc,
					stagingLoc = stagingLoc,
					needHeal = needHeal,
					desire = 0.96,
				}
			end
		end

		-- 3. Special Solo Ursa Sneak: Morbid/Lifesteal + Overpower Lv4 + Fury Swipes Lv4 -> sneak solo whenever Rosh is alive!
		if bot ~= nil and not bot:IsNull() and baseSafe then
			if S.CanUrsaSoloRoshan(bot) then
				local enemiesAtPit = J.GetEnemiesNearLoc(roshLoc, 1200)
				if not (#enemiesAtPit >= 2 and J.GetHP(bot) < 0.35) then
					State.ursaRoshHealFlags = State.ursaRoshHealFlags or {}
					local needHeal = common.CheckBotNeedsFountainRefill(bot, State.ursaRoshHealFlags, roshLoc, false)
					return {
						active = true,
						isSolo = true,
						phase = "solo_ursa",
						reason = "ursa_solo_rosh",
						roshanLoc = roshLoc,
						stagingLoc = stagingLoc,
						needHeal = needHeal,
						desire = 0.92,
					}
				end
			elseif bot:GetUnitName() == 'npc_dota_hero_ursa' and not roshAlive and GetUnitToLocationDistance(bot, roshLoc) <= 1000 and HasRoshanDropsNear(roshLoc, 1000) then
				return {
					active = true,
					isSolo = true,
					phase = "pickup",
					reason = "ursa_pickup_aegis",
					roshanLoc = roshLoc,
					stagingLoc = stagingLoc,
					needHeal = false,
					desire = 0.95,
				}
			end
		end

		return {
			active = false,
			isSolo = false,
			phase = "inactive",
			reason = activePushInProgress and "defer_active_push" or "none",
			roshanLoc = roshLoc,
			stagingLoc = stagingLoc,
			needHeal = false,
			desire = 0,
		}
	end
end

return M
