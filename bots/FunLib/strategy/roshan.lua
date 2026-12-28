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

	-- Patch 7.42 Roshan squad feasibility evaluator:
	-- Models Roshan's HP (6000 + 130/min), 30 base armor minus squad armor-reduction items/heroes,
	-- Rosh-killer DPS bonuses, squad sustain/lifesteal, and reasonable kill duration (<=38s).
	function S.EvaluateRoshanSquadCanKill(units, now, turbo, assumeFullHp)
		if units == nil or #units == 0 then
			return { canKill = false, killSec = 999, effDps = 0, roshHp = 6000, reason = "no_units" }
		end
		if #units == 1 and S.CanUrsaSoloRoshan(units[1]) then
			return { canKill = true, killSec = 18.0, effDps = 450, roshHp = 7500, reason = "ursa_solo" }
		end

		local m = math.max(0, (now or 900) / 60.0) * (turbo and 1.4 or 1.0)
		local roshHp = 6000.0 + 130.0 * m
		local armorMinus = 0
		local hasDeso, hasAC, hasSolar = false, false, false
		local hasSustain = false
		for i = 1, #units do
			local u = units[i]
			if u ~= nil and not u:IsNull() then
				local uName = u:GetUnitName() or ""
				if not hasDeso and J.HasItem(u, 'item_desolator') then hasDeso = true; armorMinus = armorMinus + 6 end
				if not hasAC and J.HasItem(u, 'item_assault') then hasAC = true; armorMinus = armorMinus + 5 end
				if not hasSolar and (J.HasItem(u, 'item_solar_crest') or J.HasItem(u, 'item_blight_stone')) then hasSolar = true; armorMinus = armorMinus + 2 end
				if uName == 'npc_dota_hero_slardar' then armorMinus = armorMinus + 14
				elseif uName == 'npc_dota_hero_elder_titan' then armorMinus = armorMinus + 12
				elseif uName == 'npc_dota_hero_templar_assassin' or uName == 'npc_dota_hero_dazzle' then armorMinus = armorMinus + 6
				elseif uName == 'npc_dota_hero_nevermore' or uName == 'npc_dota_hero_vengefulspirit' or uName == 'npc_dota_hero_alchemist' then armorMinus = armorMinus + 5
				elseif uName == 'npc_dota_hero_snapfire' then armorMinus = armorMinus + 4 end

				if J.HasItem(u, 'item_lifesteal') or J.HasItem(u, 'item_vladmir') or J.HasItem(u, 'item_satanic')
				or J.HasItem(u, 'item_mask_of_madness') or J.HasItem(u, 'item_crimson_guard') or J.HasItem(u, 'item_mekansm') or J.HasItem(u, 'item_guardian_greaves')
				or uName == 'npc_dota_hero_ursa' or uName == 'npc_dota_hero_huskar' or uName == 'npc_dota_hero_life_stealer'
				or uName == 'npc_dota_hero_alchemist' or uName == 'npc_dota_hero_skeleton_king' or uName == 'npc_dota_hero_juggernaut'
				or uName == 'npc_dota_hero_abaddon' or uName == 'npc_dota_hero_omniknight' or uName == 'npc_dota_hero_dazzle'
				or uName == 'npc_dota_hero_witch_doctor' or uName == 'npc_dota_hero_warlock' or uName == 'npc_dota_hero_chen'
				or uName == 'npc_dota_hero_wisp' or uName == 'npc_dota_hero_troll_warlord' then
					hasSustain = true
				end
			end
		end

		local roshArmor = math.max(0.0, 30.0 - armorMinus)
		local physMult = 1.0 / (1.0 + 0.06 * roshArmor)
		local totalEffDps = 0
		local totalSquadHp = 0
		local maxHeroHp = 0
		local sumHpPct = 0
		local validCount = 0

		for i = 1, #units do
			local u = units[i]
			if u ~= nil and not u:IsNull() then
				validCount = validCount + 1
				local uName = u:GetUnitName() or ""
				local maxHp = math.max(400, (u.GetMaxHealth and u:GetMaxHealth()) or 1200)
				local curHp = assumeFullHp and maxHp or math.max(0, (u.GetHealth and u:GetHealth()) or maxHp)
				local hpPct = curHp / maxHp
				sumHpPct = sumHpPct + hpPct
				totalSquadHp = totalSquadHp + curHp
				if curHp > maxHeroHp then maxHeroHp = curHp end

				local dmg = (u.GetAttackDamage and u:GetAttackDamage()) or 65
				local spa = (u.GetSecondsPerAttack and u:GetSecondsPerAttack()) or 1.35
				if spa <= 0.12 then spa = 1.35 end
				local rawPhysDps = dmg / spa
				local lv = (u.GetLevel and u:GetLevel()) or 10

				-- Hero-specific Rosh-killing amplifiers
				local mult = 1.0
				local bonusEffDps = 0
				if uName == 'npc_dota_hero_ursa' then mult = 2.35
				elseif uName == 'npc_dota_hero_lone_druid' then mult = 1.65
				elseif uName == 'npc_dota_hero_meepo' then mult = 1.55
				elseif uName == 'npc_dota_hero_troll_warlord' then mult = 1.45
				elseif uName == 'npc_dota_hero_lycan' then mult = 1.35
				elseif uName == 'npc_dota_hero_templar_assassin' or uName == 'npc_dota_hero_slardar' or uName == 'npc_dota_hero_alchemist' then mult = 1.25
				elseif uName == 'npc_dota_hero_huskar' then bonusEffDps = 95 + lv * 6
				elseif uName == 'npc_dota_hero_phantom_assassin' or uName == 'npc_dota_hero_clinkz' or uName == 'npc_dota_hero_drow_ranger' then mult = 1.22
				elseif uName == 'npc_dota_hero_life_stealer' then bonusEffDps = 55 end

				-- Modest sustained spell DPS (against Roshan's 55% magic resistance)
				local spellEffDps = (22 + lv * 3.0) * 0.45
				totalEffDps = totalEffDps + (rawPhysDps * mult * physMult) + spellEffDps + bonusEffDps
			end
		end

		if validCount == 0 then
			return { canKill = false, killSec = 999, effDps = 0, roshHp = roshHp, reason = "no_units" }
		end

		local killSec = (totalEffDps > 1.0) and (roshHp / totalEffDps) or 999.0
		local roshOutDps = ((75.0 + 6.0 * m) / 1.8) * 0.62 + 16.0
		local totalIncoming = roshOutDps * killSec
		local sustainMult = hasSustain and 1.85 or 1.15
		local avgHpPct = sumHpPct / validCount

		local countOk = (validCount >= 2) or (validCount == 1 and hasSustain and killSec <= 25.0 and totalSquadHp >= 1800)
		local timeOk = killSec <= 38.0
		local tankOk = (totalSquadHp * sustainMult >= totalIncoming * 1.10) and (maxHeroHp >= 900) and (assumeFullHp or avgHpPct >= 0.45)
		local canKill = countOk and timeOk and tankOk
		local reason = canKill and "ok" or (not countOk and "too_few_heroes" or (not timeOk and "dps_too_low" or "hp_too_low"))

		return {
			canKill = canKill,
			killSec = killSec,
			effDps = totalEffDps,
			roshHp = roshHp,
			roshArmor = roshArmor,
			totalSquadHp = totalSquadHp,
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
				-- Brief grace (up to 5.5s) only while Aegis/Cheese/Shard is still on the ground
				if not HasRoshanDropsNear(roshLoc, 1200) or (now - camp.roshKilledAt) > 5.5 then
					shouldExit = true
					exitReason = "roshan_dead"
				end
			elseif deadAllies > deadEnemies + 1 then
				-- Ally deaths exceed enemy deaths by >1
				shouldExit = true
				exitReason = "ally_death_deficit"
			elseif aliveAllies < 3 then
				-- Fewer than 3 allies alive (bloodbath, neither side can kill Roshan)
				shouldExit = true
				exitReason = "too_few_allies"
			elseif ancientUnderSiege then
				shouldExit = true
				exitReason = "ancient_siege"
			elseif camp.reason ~= "rosh_human_ping" and common.IsEnemyThreateningOurHighGround() then
				local roshHpCheck = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive())
					and J.GetHP(State.roshanLiveUnit) or 1.0
				-- Never trade our High Ground / T3 + Barracks for a Roshan that isn't almost dead (>35% HP)!
				if camp.stage ~= "attack" or roshHpCheck > 0.35 then
					shouldExit = true
					exitReason = "enemy_pressing_hg"
				end
			elseif camp.stage == "attack" then
				-- Track when the squad actually engages Roshan inside the pit (not walking time from enemy HG!)
				local roshHpPct = (State.roshanLiveUnit ~= nil and J.IsValid(State.roshanLiveUnit) and State.roshanLiveUnit:IsAlive())
					and J.GetHP(State.roshanLiveUnit) or 1.0
				local alliesAtPit = 0
				for _, ally in pairs(State.allies) do
					if ally.alive and ally.loc ~= nil and J.GetDistance(ally.loc, roshLoc) <= 750 then
						alliesAtPit = alliesAtPit + 1
					end
				end
				if camp.pitEngagedAt == nil and (roshHpPct < 0.99 or alliesAtPit >= 2) then
					camp.pitEngagedAt = now
				end
				local pitCombatDur = camp.pitEngagedAt ~= nil and (now - camp.pitEngagedAt) or 0
				local totalCampaignDur = now - (camp.startedAt or now)
				if totalCampaignDur >= 105.0 and roshHpPct > 0.45 then
					shouldExit = true
					exitReason = "squad_battered"
				elseif pitCombatDur >= 6.0 and roshHpPct > 0.12 then
					-- Abort BEFORE anyone dies to Roshan: inspect pit fighters' highest remaining HP & core average!
					-- (Never lock behind roshHpPct > 0.55 — Dire lost 2 heroes when Roshan was ~45% HP!)
					local pitCores, pitCoreHp = 0, 0
					local pitFighters, maxFighterHpPct, maxFighterHp = 0, 0, 0
					for _, ally in pairs(State.allies) do
						if ally.alive and ally.loc ~= nil and ally.unit ~= nil and not ally.unit:IsNull() then
							local dPit = J.GetDistance(ally.loc, roshLoc)
							if dPit <= 1150 then
								local isCore = (ally.pos ~= nil and ally.pos <= 3)
								local isFighter = isCore or dPit <= 560
								if isFighter then
									local hpPct = ally.hp or 1.0
									local rawHp = ally.unit:GetHealth() or 0
									pitFighters = pitFighters + 1
									if hpPct > maxFighterHpPct then maxFighterHpPct = hpPct end
									if rawHp > maxFighterHp then maxFighterHp = rawHp end
									if isCore then
										pitCores = pitCores + 1
										pitCoreHp = pitCoreHp + hpPct
									end
								end
							end
						end
					end
					local avgCoreHp = (pitCores >= 1) and (pitCoreHp / pitCores) or maxFighterHpPct
					if (pitFighters >= 1 and (maxFighterHpPct < 0.26 or maxFighterHp < 340))
					or (pitCores >= 1 and avgCoreHp < 0.30 and roshHpPct > 0.18)
					or (pitCombatDur >= 20.0 and roshHpPct > 0.50 and avgCoreHp < 0.42)
					or (pitCombatDur >= 60.0 and roshHpPct > 0.25)
					then
						shouldExit = true
						exitReason = "squad_battered"
					end
				end
			end

			if shouldExit then
				if exitReason ~= "roshan_dead" then
					local abortCd = (exitReason == "squad_battered")
						and (turbo and 95.0 or 180.0)
						or (turbo and 75.0 or 120.0)
					State.roshanAbortCooldownUntil = now + abortCd
				end
				State.roshanCampaign = nil
				return { active = false, isSolo = false, phase = "exited", reason = exitReason, roshanLoc = roshLoc, stagingLoc = stagingLoc, needHeal = false, desire = 0 }
			end

			camp.healFlags = camp.healFlags or {}
			local needHeal = common.CheckBotNeedsFountainRefill(bot, camp.healFlags, roshLoc, camp.stage ~= "attack")

			-- Two-phase sticky transition: "gather" (at nearest allied tower) -> "attack" (march to Roshan pit!)
			if camp.stage ~= "attack" and roshAlive then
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

			local phase = (not roshAlive) and "pickup" or (camp.stage == "attack" and "attack" or "gather")
			return {
				active = true,
				isSolo = false,
				phase = phase,
				reason = camp.reason,
				roshanLoc = roshLoc,
				stagingLoc = stagingLoc,
				needHeal = needHeal,
				desire = 0.96,
			}
		end

		-- 2. Try starting a new team Roshan campaign:
		--    Precondition: 5 allies alive + >=14m (Turbo 10m) + Roshan alive + base safe
		--    Push-first rule: if an active team push campaign is already underway (e.g. just wiped
		--    the enemy mid-push!), finish taking that tower (and both Barracks for T3!) BEFORE Roshan!
		local minRoshTime = turbo and (10 * 60) or (14 * 60)
		local stalemateNeeded = turbo and (3.5 * 60) or (5 * 60)
		local stalemateDur = State.stalemateSince and (now - State.stalemateSince) or 0
		local isStalemate = stalemateDur >= stalemateNeeded
		local isWindow = longDeadEnemies >= 2

		local activePushInProgress = false
		local pCamp = State.pushCampaign
		if pCamp ~= nil and pCamp.active then
			local pObjLoc = common.GetLaneObjectiveLocation(pCamp.lane, pCamp.targetTier)
			local alliesPressingObj = common.CountAliveAlliesNearLoc(pObjLoc, 3200)
			-- Stay committed to finish our target tower (and BOTH Barracks for T3!) during any active push/wipe;
			-- only let a pure stalemate Roshan (not window, <2 enemies dead, nobody pressing outer tower) break an outer deadlock.
			if deadEnemies >= 2 or pCamp.targetTier >= 3 or alliesPressingObj >= 1 or not isStalemate then
				activePushInProgress = true
			end
		end

		local isPostHG = (now <= (State.postHGRoshanPendingUntil or -100))

		if roshAlive and baseSafe then
			local roshOnCooldown = (now < (State.roshanAbortCooldownUntil or -100))
			local nearPitRelocation = ((now % 300) >= 250)
			local teamTriggerReason = nil
			if humanPingApproved then
				teamTriggerReason = "rosh_human_ping"
			elseif isPostHG and aliveAllies >= 4 and not roshOnCooldown then
				-- Immediately take Roshan right after breaking High Ground (T3 + both Barracks) before 2nd HG!
				teamTriggerReason = "rosh_post_hg"
				State.postHGRoshanPendingUntil = -100
			elseif not activePushInProgress and not roshOnCooldown and not nearPitRelocation and aliveAllies >= 5 and now >= minRoshTime and (isStalemate or isWindow) then
				if common.CanTeamTakeRoshanNow(now, isWindow) then
					teamTriggerReason = isWindow and "rosh_window" or "rosh_stalemate"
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
					local groupedHealthy = 0
					local groupedHealthyCores = 0
					local sumDistRosh, sumDistStage = 0, 0
					for i = 1, #healthyAllies do
						if J.GetDistance(healthyAllies[i].loc, centroid) <= 2800 then
							groupedHealthy = groupedHealthy + 1
							if healthyAllies[i].isHuman then humanHealthyInGroup = true end
							if healthyAllies[i].pos ~= nil and healthyAllies[i].pos <= 3 then
								groupedHealthyCores = groupedHealthyCores + 1
							end
							sumDistRosh = sumDistRosh + J.GetDistance(healthyAllies[i].loc, roshLoc)
							sumDistStage = sumDistStage + J.GetDistance(healthyAllies[i].loc, stagingLoc)
						end
					end
					local stageToRosh = J.GetDistance(stagingLoc, roshLoc)
					if teamTriggerReason == "rosh_post_hg" and (groupedHealthy >= 4 or (groupedHealthy >= 3 and groupedHealthyCores >= 2)) then
						skipGather = true
					elseif groupedHealthy >= 4 and (sumDistRosh / groupedHealthy) <= ((sumDistStage / groupedHealthy) + stageToRosh + 800) then
						skipGather = true
					end
				end
				if needsHuman and not humanHealthyInGroup then
					skipGather = false
				end

				local initStage = skipGather and "attack" or "gather"
				State.roshanCampaign = {
					active = true,
					startedAt = now,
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
