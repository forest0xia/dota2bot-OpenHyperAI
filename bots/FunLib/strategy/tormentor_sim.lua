-- ============================================================================
-- strategy/tormentor_sim.lua
-- Tormentor pit resolution, DPS modeling, and combat simulation.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 7. Tormentor State Machine (60s pre-stage, <50% heal, >=3 gather, hard/soft locks)
	-- ============================================================================
	local function GetTormentorCornerForTime(t)
		local cycle = (math.max(0, t)) % 600
		return (cycle < 300) and "day" or "night"
	end

	local function ScanLiveTormentor()
		local now = DotaTime()
		if now - State.tormentorLastScan < 0.5 and State.tormentorUnit ~= nil then
			if J.IsValid(State.tormentorUnit) and State.tormentorUnit:IsAlive() then
				return State.tormentorUnit
			end
			State.tormentorUnit = nil
		end
		State.tormentorLastScan = now

		local live = nil
		for _, u in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS) or {}) do
			if u ~= nil and not u:IsNull() and u:IsAlive() and string.find(u:GetUnitName(), 'miniboss') then
				live = u
				break
			end
		end
		if live == nil then
			for _, u in pairs(GetUnitList(UNIT_LIST_ALL) or {}) do
				if u ~= nil and not u:IsNull() and u:IsAlive() and string.find(u:GetUnitName(), 'miniboss') then
					live = u
					break
				end
			end
		end
		if live ~= nil then
			State.tormentorUnit = live
			State.tormentorLastLiveLoc = live:GetLocation()
			State.tormentorSeenAliveThisCycle = true
		end
		return live
	end

	local function GetTeamWaitingLoc(corner)
		local myTeam = GetTeam()
		if corner == "day" then
			return (myTeam == TEAM_RADIANT) and common.TORMENTOR_DAY_WAIT_RADIANT or common.TORMENTOR_DAY_WAIT_DIRE
		end
		return (myTeam == TEAM_RADIANT) and common.TORMENTOR_NIGHT_WAIT_RADIANT or common.TORMENTOR_NIGHT_WAIT_DIRE
	end

	local ALL_TOWER_SLOTS = {
		TOWER_TOP_1, TOWER_TOP_2, TOWER_TOP_3,
		TOWER_MID_1, TOWER_MID_2, TOWER_MID_3,
		TOWER_BOT_1, TOWER_BOT_2, TOWER_BOT_3,
		TOWER_BASE_1, TOWER_BASE_2,
	}

	-- Find the closest standing allied tower to `targetLoc` as the team staging rally point.
	-- Returns (stagingLoc, towerSlot) so callers can name the exact tower (e.g. 上路2塔) in team chat.
	local function GetNearestAlliedTowerStagingLoc(targetLoc)
		local myTeam = GetTeam()
		local bestTower = nil
		local bestSlot = nil
		local bestDist = 999999
		for _, slot in ipairs(ALL_TOWER_SLOTS) do
			local tw = GetTower(myTeam, slot)
			if tw ~= nil and not tw:IsNull() and tw:IsAlive() then
				local d = J.GetDistance(tw:GetLocation(), targetLoc)
				if d < bestDist then
					bestDist = d
					bestTower = tw
					bestSlot = slot
				end
			end
		end
		if bestTower ~= nil then
			return J.VectorTowards(bestTower:GetLocation(), targetLoc, 220), bestSlot
		end
		local anc = GetAncient(myTeam)
		if anc ~= nil then
			return anc:GetLocation(), nil
		end
		return targetLoc, nil
	end

	-- Shared fountain-refill check for Tormentor & Roshan:
	-- Never hike Tranquil/high-regen heroes (32-48% HP -> heals to 85% at tower in 20s!) or full-HP supports
	-- (>4500u from Fountain with low MP) 8,000u back to Fountain while 4 full-HP allies freeze and abort!
	local function CheckBotNeedsFountainRefill(bot, flagTable, objLoc, isGatherPhase)
		if bot == nil or bot:IsNull() then return false end
		local pid = bot:GetPlayerID()
		local hp = J.GetHP(bot)
		local hasMana = (bot:GetMaxMana() or 0) > 10 and bot:GetUnitName() ~= 'npc_dota_hero_huskar'
		local mp = hasMana and J.GetMP(bot) or 1.0
		local isSupport = not J.IsCore(bot)
		local distToObj = GetUnitToLocationDistance(bot, objLoc)
		local distToFtn = (bot.DistanceFromFountain and bot:DistanceFromFountain()) or 9999
		local hasFastHpRegen = ((bot.GetHealthRegen and bot:GetHealthRegen()) or 0) >= 12.0
			or J.HasItem(bot, 'item_tranquil_boots') or J.HasItem(bot, 'item_heart')
		local lowHpNeed = (hp < 0.32) or (hp < 0.45 and not hasFastHpRegen)
		local lowMpNeed = isSupport and hasMana and mp < 0.16 and (distToFtn <= 4500 or hp < 0.55)

		if (isGatherPhase or distToObj > 1500) and (lowHpNeed or lowMpNeed) then
			flagTable[pid] = true
		elseif flagTable[pid] then
			local hpReady = hp >= 0.80 or (hasFastHpRegen and hp >= 0.70)
			local mpReady = (not isSupport) or (not hasMana) or mp >= 0.48 or (distToFtn > 4500 and hp >= 0.65)
			if hpReady and mpReady then
				flagTable[pid] = false
			end
		end
		return flagTable[pid] == true
	end

	local function MaybeForwardStageAtWaitLoc(pitLoc, stLoc, waitLoc, stSlot, now, nextSpawn)
		if now == nil or nextSpawn == nil or now < nextSpawn or pitLoc == nil or stLoc == nil or waitLoc == nil then
			return stLoc, stSlot
		end
		if J.GetDistance(stLoc, pitLoc) <= 3800 then
			return stLoc, stSlot
		end
		local forwardHealthy = 0
		for pid, ally in pairs(State.allies or {}) do
			if ally.alive and ally.loc ~= nil and (ally.hp or 1.0) >= 0.45 and not State.tormentorHealFlags[pid] then
				if J.GetDistance(ally.loc, pitLoc) <= 3800 or J.GetDistance(ally.loc, waitLoc) <= 2800 then
					forwardHealthy = forwardHealthy + 1
				end
			end
		end
		if forwardHealthy < 3 then
			return stLoc, stSlot
		end
		local enemiesOnPit = 0
		for _, en in pairs(State.enemies or {}) do
			if en.alive and en.lastLoc ~= nil and (en.lastSeenAgo or 999) <= 6.0 and J.GetDistance(en.lastLoc, pitLoc) <= 2000 then
				enemiesOnPit = enemiesOnPit + 1
			end
		end
		if enemiesOnPit >= 3 then
			return stLoc, stSlot
		end
		return waitLoc, nil
	end

	local function ResolveTormentorLocations(nextSpawn, now)
		local clockCorner = GetTormentorCornerForTime(math.max(now, nextSpawn) + 1.0)
		if State.tormentorLastClockCorner ~= nil and State.tormentorLastClockCorner ~= clockCorner then
			-- Living Tormentor teleports between Top-Left (Night) and Bot-Right (Day) every 5-min boundary!
			State.tormentorPitOverride = nil
			State.tormentorTriedAltPit = false
			State.tormentorUnit = nil
			State.tormentorLastLiveLoc = nil
			State.tormentorEmptyPitSightSince = nil
		end
		State.tormentorLastClockCorner = clockCorner

		local live = ScanLiveTormentor()
		if live ~= nil then
			local loc = live:GetLocation()
			local corner = (loc.x >= 0) and "day" or "night"
			local waitLoc = GetTeamWaitingLoc(corner)
			local stLoc, stSlot = GetNearestAlliedTowerStagingLoc(loc)
			stLoc, stSlot = MaybeForwardStageAtWaitLoc(loc, stLoc, waitLoc, stSlot, now, nextSpawn)
			return loc, stLoc, waitLoc, live, stSlot
		end

		local corner = State.tormentorPitOverride or clockCorner
		local pitLoc = (corner == "day") and common.TORMENTOR_DAY_LOC or common.TORMENTOR_NIGHT_LOC
		local waitLoc = GetTeamWaitingLoc(corner)
		local stLoc, stSlot = GetNearestAlliedTowerStagingLoc(pitLoc)
		stLoc, stSlot = MaybeForwardStageAtWaitLoc(pitLoc, stLoc, waitLoc, stSlot, now, nextSpawn)
		return pitLoc, stLoc, waitLoc, nil, stSlot
	end

	-- Exact 7.42 VPK Tormentor combat model (scripts/npc/npc_units.txt + npc_abilities.txt):
	--   * npc_dota_miniboss:  StatusHealth = 1 (GetHP stays 1.0 until shield breaks!), ArmorPhysical = 20, MagicalResistance = 55%
	--   * Unyielding Shield:  4000 + 50/min(since 15m) HP; regen 20 + 5/min HP/s
	--   * Reflect:            15% + 1.5%/min (+5%/kill, cap +30%) of ALL PRE-MITIGATION incoming damage split as magical across heroes in 1200u
	--   * The Shining Aura:   20 + 2/min(since 15m) raw magical DPS to EACH hero within 1000u (active while taking damage)
	-- Single-target physical proc multipliers ONLY (excludes Luna glaives which cannot bounce on solo
	-- Tormentor, and SF/Slardar minus-armor which are already modeled explicitly in armorRed below!).
	local TORMENTOR_PROC_HEROES = {
		npc_dota_hero_ursa = 1.28,
		npc_dota_hero_troll_warlord = 1.20,
		npc_dota_hero_templar_assassin = 1.18,
		npc_dota_hero_phantom_assassin = 1.16,
		npc_dota_hero_huskar = 1.20,
		npc_dota_hero_meepo = 1.24,
		npc_dota_hero_slardar = 1.08,
		npc_dota_hero_alchemist = 1.14,
		npc_dota_hero_clinkz = 1.16,
		npc_dota_hero_drow_ranger = 1.10,
		npc_dota_hero_sniper = 1.10,
		npc_dota_hero_terrorblade = 1.20,
		npc_dota_hero_leshrac = 1.14,
		npc_dota_hero_lone_druid = 1.20,
	}

	local function UnitHasAnyItem(unit, names)
		if unit == nil or unit:IsNull() or not unit.GetItemInSlot then return false end
		for slot = 0, 5 do
			local item = unit:GetItemInSlot(slot)
			if item ~= nil and item.GetName then
				local n = item:GetName()
				if names[n] then return true end
			end
		end
		return false
	end

	local PROC_DPS_ITEMS = {
		item_greater_crit = true,
		item_monkey_king_bar = true,
		item_bloodthorn = true,
		item_mjollnir = true,
		item_maelstrom = true,
		item_lesser_crit = true,
		item_desolator = true,
		item_butterfly = true,
		item_moon_shard = true,
	}

	local LIFESTEAL_ITEMS = {
		item_satanic = 0.25,
		item_mask_of_madness = 0.18,
		item_vladmir = 0.12,
		item_lifesteal = 0.14,
		item_paladin_sword = 0.14,
	}

	local function ComputeSquadArmorAndMagicReduction(units)
		local armorRed = 0.0
		local magicResRed = 0.0
		local teamHealPerSec = 0.0
		local hasDeso, hasAC, hasSolar, hasBlight = false, false, false, false
		local hasVlad, hasPipe, hasMek, hasGreaves, hasGlimmer = false, false, false, false, false

		for i = 1, #units do
			local u = units[i]
			if u ~= nil and not u:IsNull() then
				local uName = (u.GetUnitName and u:GetUnitName()) or ""
				if uName == "npc_dota_hero_elder_titan" then
					local ab = u.GetAbilityByName and u:GetAbilityByName("elder_titan_natural_order") or nil
					local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 1
					if lv > 0 then
						-- Natural Order removes 40/60/80/100% of Tormentor's 20 base armor & 55% base MR (weighted by uptime)
						local pct = math.min(1.0, 0.20 + 0.20 * lv) * 0.65
						armorRed = armorRed + 20.0 * pct
						magicResRed = magicResRed + 0.55 * pct
					end
				elseif uName == "npc_dota_hero_slardar" then
					local ab = u.GetAbilityByName and u:GetAbilityByName("slardar_amplify_damage") or nil
					local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 0
					if lv > 0 then armorRed = armorRed + (6.0 + lv * 4.0) end
				elseif uName == "npc_dota_hero_nevermore" then
					local ab = u.GetAbilityByName and u:GetAbilityByName("nevermore_dark_lord") or nil
					local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 0
					if lv > 0 then armorRed = armorRed + (3.0 + lv) end
				elseif uName == "npc_dota_hero_templar_assassin" then
					local ab = u.GetAbilityByName and u:GetAbilityByName("templar_assassin_meld") or nil
					local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 0
					if lv > 0 then armorRed = armorRed + (2.0 + lv * 1.5) end
				elseif uName == "npc_dota_hero_vengefulspirit" then
					local ab = u.GetAbilityByName and u:GetAbilityByName("vengefulspirit_wave_of_terror") or nil
					local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 0
					if lv > 0 then armorRed = armorRed + (2.0 + lv) end
				elseif uName == "npc_dota_hero_dazzle" then
					local ab = u.GetAbilityByName and u:GetAbilityByName("dazzle_bad_juju") or nil
					local lv = (ab ~= nil and ab.GetLevel and ab:GetLevel()) or 0
					if lv > 0 then armorRed = armorRed + 3.0 end
				end

				if uName == "npc_dota_hero_juggernaut" or uName == "npc_dota_hero_witch_doctor"
				or uName == "npc_dota_hero_dazzle" or uName == "npc_dota_hero_abaddon"
				or uName == "npc_dota_hero_omniknight" or uName == "npc_dota_hero_necrolyte" then
					teamHealPerSec = teamHealPerSec + 7.0
				end

				if u.GetItemInSlot then
					for slot = 0, 5 do
						local item = u:GetItemInSlot(slot)
						if item ~= nil and item.GetName then
							local n = item:GetName()
							if n == "item_desolator" then hasDeso = true
							elseif n == "item_assault" then hasAC = true
							elseif n == "item_solar_crest" or n == "item_medallion_of_courage" then hasSolar = true
							elseif n == "item_blight_stone" then hasBlight = true
							elseif n == "item_vladmir" then hasVlad = true
							elseif n == "item_pipe" then hasPipe = true
							elseif n == "item_guardian_greaves" then hasGreaves = true
							elseif n == "item_mekansm" then hasMek = true
							elseif n == "item_glimmer_cape" then hasGlimmer = true
							end
						end
					end
				end
			end
		end

		if hasDeso then armorRed = armorRed + 6.0 end
		if hasAC then armorRed = armorRed + 5.0 end
		if hasSolar then armorRed = armorRed + 4.0 end
		if hasBlight and not hasDeso then armorRed = armorRed + 2.0 end
		if hasVlad then teamHealPerSec = teamHealPerSec + 4.0 end
		-- Real AoE burst HP/barrier mitigation (Pipe +420 magic barrier, Greaves +325 / Mek +275 heal per hero!)
		local teamBurstHp = (hasGreaves and 325.0 or (hasMek and 275.0 or 0.0)) + (hasPipe and 420.0 or 0.0)
		local glimmerBurstHp = hasGlimmer and 260.0 or 0.0

		-- 7.42 VPK: Unyielding Shield ("Armor can not go below 0")!
		local effArmor = math.max(0.0, 20.0 - math.min(20.0, armorRed))
		local physMult = 1.0 - (0.06 * effArmor) / (1.0 + 0.06 * math.abs(effArmor))
		local effMagicRes = math.max(0.10, 0.55 - math.min(0.45, magicResRed))
		local magicMult = 1.0 - effMagicRes
		return physMult, magicMult, math.min(35.0, teamHealPerSec), hasVlad, teamBurstHp, glimmerBurstHp
	end

	local function GetHeroTormentorAutoDPS(unit)
		if unit == nil or unit:IsNull() then return 0 end
		local dmg = (unit.GetAttackDamage and unit:GetAttackDamage()) or 70
		local spa = (unit.GetSecondsPerAttack and unit:GetSecondsPerAttack()) or 1.4
		if spa == nil or spa <= 0.12 then spa = 1.4 end
		return dmg / spa
	end

	local function GetHeroTormentorRawAndEffDPS(unit, physMult, magicMult)
		if unit == nil or unit:IsNull() then return 0, 0, 0 end
		local rawAuto = GetHeroTormentorAutoDPS(unit)
		local uName = (unit.GetUnitName and unit:GetUnitName()) or ""
		local procMult = TORMENTOR_PROC_HEROES[uName] or 1.0
		if UnitHasAnyItem(unit, PROC_DPS_ITEMS) then
			procMult = procMult * 1.12
		end
		if J.HasItem(unit, 'item_mask_of_madness') then procMult = procMult * 1.20 end
		if J.HasItem(unit, 'item_manta') then procMult = procMult * 1.25 end
		if J.HasItem(unit, 'item_orchid') or J.HasItem(unit, 'item_bloodthorn') then procMult = procMult * 1.12 end
		if J.HasItem(unit, 'item_echo_sabre') or J.HasItem(unit, 'item_harpoon') then procMult = procMult * 1.10 end
		-- Conservative stationary Tormentor uptime (0.80x) + modest real spell contribution so weak 15-19m squads
		-- never gamble on a 25s+ border-line Tormentor that triggers a peel-off cascade!
		rawAuto = rawAuto * math.min(1.78, procMult) * 0.82
		local lvl = (unit.GetLevel and unit:GetLevel()) or 8
		local rawSpell = 4.5 + lvl * 0.85
		local rawTotal = rawAuto + rawSpell
		local effTotal = rawAuto * physMult + rawSpell * magicMult

		-- 7.42: Unyielding Shield is an All-Damage Barrier (StatusHealth=1) -> ZERO lifesteal works on Tormentor!
		return rawTotal, effTotal, 0.0
	end

	local function GetHeroTormentorEffectiveDPS(unit)
		if unit == nil or unit:IsNull() then return 0 end
		-- Baseline 20 Armor (0.4545x) & 55% Magic Res (0.45x) for quick single-unit estimates
		local _, effDps = GetHeroTormentorRawAndEffDPS(unit, 0.4545, 0.45)
		return effDps
	end

	-- Exact Patch 7.42 server.dll formulas (ConVar dota_tormentor_upgrade_rate = 60.0s, timed from DotaTime() 0:00!):
	--   * shieldMax   = 4000 + 50 * m  (0x1816323a4)
	--   * shieldRegen = 20 + 5 * floor(m)  (0x18163498b)
	--   * reflectPct  = 15% + 1.5% * floor(m) + min(30%, 5% * kills)  (0x1816392bc)
	--   * auraDps     = 20 + 2 * floor(m), SPLIT evenly across heroes in 1000u  (0x1815e01bb)
	function S.GetTormentorStatsAtTime(now, turbo)
		local m = math.max(15.0, (turbo and (now * 2.0) or now) / 60.0)
		local fm = math.floor(m)
		local kills = State.tormentorKilledCount or 0
		return {
			shieldMax = 4000.0 + 50.0 * m,
			shieldRegen = 20.0 + 5.0 * fm,
			reflectPct = 0.15 + 0.015 * fm + math.min(0.30, 0.05 * kills),
			auraDps = 20.0 + 2.0 * fm,
		}
	end

	-- Exact 7.42 iterative peel-off Tormentor combat simulator (0.5s timestep):
	--   1. Reflects PRE-MITIGATION (raw) damage split across currently active attackers (NOT post-armor shield damage!).
	--   2. Adds The Shining aura (20 + 2/min raw magic DPS) to EVERY active attacker.
	--   3. Models peel-off snowballing: when a squishy hero drops to `peelPct` HP and steps out, remaining heroes
	--      both lose that hero's DPS (lengthening kill time & shield regen!) AND take a larger share of Reflect!
	--   4. Requires comfortable safety margin before committing (`relaxed == false`: zero peel-offs, >=26% min end HP, <=17.5s).
	function S.SimulateTormentorFight(units, remShield, useFullHp, now, turbo, relaxed, dpsScale)
		local stats = S.GetTormentorStatsAtTime(now, turbo)
		local count = (units ~= nil) and #units or 0
		if count < (relaxed and 2 or 3) then
			return {
				canKill = false,
				reason = "too_few_heroes",
				killSec = 999,
				netDps = 0,
				effDps = 0,
				rawDps = 0,
				peeledCount = 0,
				survivors = count,
				minEndHpPct = 0,
				stats = stats,
			}
		end

		local physMult, magicMult, teamHealPerSec, _, teamBurstHp, glimmerBurstHp = ComputeSquadArmorAndMagicReduction(units)
		local scale = (dpsScale ~= nil and dpsScale > 0) and dpsScale or 1.0
		local peelPct = relaxed and 0.16 or 0.19
		local maxSimSec = relaxed and 30.0 or 21.5
		local minNetDps = relaxed and 45.0 or 65.0

		local fighters = {}
		local initEffDps = 0.0
		local initRawDps = 0.0
		local lowestMaxHpIdx, lowestMaxHpVal = 1, 999999
		for i = 1, count do
			local u = units[i]
			local rawDps, effDps, selfLs = GetHeroTormentorRawAndEffDPS(u, physMult, magicMult)
			rawDps = rawDps * scale
			effDps = effDps * scale
			-- NEVER credit lifesteal (including Vlad's) against Tormentor's 1-HP All-Damage Barrier!
			local maxHp = (u.GetMaxHealth and u:GetMaxHealth()) or 1100
			if maxHp < 200 then maxHp = 1100 end
			local curHp = useFullHp and (maxHp * 0.92) or ((u.GetHealth and u:GetHealth()) or maxHp)
			local mr = (u.GetMagicResist and u:GetMagicResist()) or 0.25
			mr = common.ClampNum(mr, 0.15, 0.80)
			local regen = (u.GetHealthRegen and u:GetHealthRegen()) or 4.0
			if regen < 0 then regen = 0 end
			initEffDps = initEffDps + effDps
			initRawDps = initRawDps + rawDps
			if maxHp < lowestMaxHpVal then lowestMaxHpVal, lowestMaxHpIdx = maxHp, i end
			fighters[i] = {
				maxHp = maxHp,
				hp = curHp + (teamBurstHp or 0.0),
				peelHp = maxHp * peelPct,
				magicMult = 1.0 - mr,
				sustain = regen + selfLs + (teamHealPerSec / count),
				rawDps = rawDps,
				effDps = effDps,
				peeled = (curHp <= maxHp * peelPct),
			}
		end
		if (glimmerBurstHp or 0.0) > 0 and fighters[lowestMaxHpIdx] ~= nil then
			fighters[lowestMaxHpIdx].hp = fighters[lowestMaxHpIdx].hp + glimmerBurstHp
		end

		local simShield = remShield or stats.shieldMax
		local dt = 0.5
		local elapsed = 0.0
		local failReason = nil
		local peeledCount = 0
		for i = 1, count do
			if fighters[i].peeled then peeledCount = peeledCount + 1 end
		end

		while elapsed < maxSimSec and simShield > 0 do
			local activeCount = 0
			local activeRaw = 0.0
			local activeEff = 0.0
			for i = 1, count do
				local f = fighters[i]
				if not f.peeled then
					activeCount = activeCount + 1
					activeRaw = activeRaw + f.rawDps
					activeEff = activeEff + f.effDps
				end
			end

			if activeCount < (relaxed and 2 or 3) then
				failReason = "hp_peel_cascade"
				break
			end

			local netDps = activeEff - stats.shieldRegen
			if netDps < minNetDps then
				failReason = "dps_too_low"
				break
			end

			simShield = simShield - netDps * dt
			elapsed = elapsed + dt
			if simShield <= 0 then
				break
			end

			-- Exact 7.42 server.dll: Reflect splits received damage across heroes in 1200u AND The Shining aura splits across heroes in 1000u!
			local rawMagicEach = ((stats.reflectPct * activeEff + stats.auraDps) / activeCount) * dt
			for i = 1, count do
				local f = fighters[i]
				if not f.peeled then
					local netDmg = math.max(0.0, rawMagicEach * f.magicMult - f.sustain * dt)
					f.hp = f.hp - netDmg
					if f.hp <= f.peelHp then
						f.peeled = true
						peeledCount = peeledCount + 1
					end
				end
			end
		end

		local survivors = 0
		local minEndHpPct = 1.0
		for i = 1, count do
			local f = fighters[i]
			local pct = math.max(0.0, f.hp / f.maxHp)
			if pct < minEndHpPct then minEndHpPct = pct end
			if not f.peeled then survivors = survivors + 1 end
		end

		if simShield > 0 and failReason == nil then
			failReason = "kill_too_slow"
		end

		local canKill = false
		if simShield <= 0 then
			if relaxed then
				canKill = (survivors >= 2) and (peeledCount <= math.max(1, math.floor((count - 1) / 2)))
			else
				local countOk = (count >= 4) or (count >= 3 and elapsed <= 12.0 and minEndHpPct >= 0.34)
				local hpOk = (peeledCount == 0 and minEndHpPct >= 0.20)
				canKill = countOk and hpOk
				if not canKill then
					failReason = (not hpOk) and "hp_margin_low" or "need_more_allies"
				end
			end
		end

		return {
			canKill = canKill,
			reason = canKill and "ok" or (failReason or "cannot_kill"),
			killSec = elapsed,
			netDps = initEffDps - stats.shieldRegen,
			effDps = initEffDps,
			rawDps = initRawDps,
			peeledCount = peeledCount,
			survivors = survivors,
			minEndHpPct = minEndHpPct,
			stats = stats,
		}
	end


	-- Backward-compatible wrapper around SimulateTormentorFight
	local function EvaluateTormentorSquadCanKill(units, remShield, useMaxHp, now, turbo, relaxed, overrideEffDps)
		local scale = 1.0
		if overrideEffDps ~= nil and overrideEffDps > 0 and units ~= nil and #units > 0 then
			local physMult, magicMult = ComputeSquadArmorAndMagicReduction(units)
			local rawEff = 0
			for i = 1, #units do
				local _, e = GetHeroTormentorRawAndEffDPS(units[i], physMult, magicMult)
				rawEff = rawEff + e
			end
			if rawEff > 10 then
				scale = common.ClampNum(overrideEffDps / rawEff, 0.70, 1.30)
			end
		end
		local sim = S.SimulateTormentorFight(units, remShield, useMaxHp, now, turbo, relaxed, scale)
		return sim.canKill, sim.stats, sim.netDps, sim
	end

	-- Entry gate: can our full team (alive or reviving <= 25s, after fountain refill) comfortably kill Tormentor?
	-- Also checks if bots alone can kill it without the human player (`State.tormentorNeedsHuman`).
	-- Uses an EMA on team effective DPS + entry/exit hysteresis (`relaxed`) so temporary buffs never flap!
	local function EvaluateTeamTormentorReadiness(now, turbo, relaxed)
		local allUnits = {}
		local botUnits = {}
		local humanAliveOrSoon = false
		for _, ally in pairs(State.allies) do
			if ally.unit ~= nil and not ally.unit:IsNull() and (ally.alive or ally.reviveTime <= 25.0) then
				allUnits[#allUnits + 1] = ally.unit
				if ally.isHuman then
					humanAliveOrSoon = true
				else
					botUnits[#botUnits + 1] = ally.unit
				end
			end
		end
		if #allUnits < 3 then
			State.tormentorNeedsHuman = false
			return false
		end

		local physMult, magicMult = ComputeSquadArmorAndMagicReduction(allUnits)
		local rawEffDps = 0
		for i = 1, #allUnits do
			local _, e = GetHeroTormentorRawAndEffDPS(allUnits[i], physMult, magicMult)
			rawEffDps = rawEffDps + e
		end

		-- Smooth team DPS across ~8s so temporary buffs (Tree Grab / Decay / Warpath) cannot flap the gate
		local ema = State.tormentorDpsEma
		if ema == nil or math.abs(rawEffDps - ema) > 180 then
			ema = rawEffDps
		else
			ema = ema * 0.90 + rawEffDps * 0.10
		end
		State.tormentorDpsEma = ema

		local scale = (rawEffDps > 10) and common.ClampNum(ema / rawEffDps, 0.75, 1.25) or 1.0
		local fullSim = S.SimulateTormentorFight(allUnits, nil, true, now, turbo, relaxed == true, scale)
		if not fullSim.canKill then
			State.tormentorNeedsHuman = false
			return false
		end

		-- ALWAYS evaluate bots-only killability with strict (relaxed=false) margins:
		-- bots should NEVER assume they don't need the human just because relaxed mid-fight hysteresis passed!
		local botsSim = S.SimulateTormentorFight(botUnits, nil, true, now, turbo, false, scale)
		State.tormentorNeedsHuman = (not botsSim.canKill) and (#allUnits > #botUnits)
		if State.tormentorNeedsHuman and not humanAliveOrSoon then
			return false
		end
		return true
	end

	-- Live pit-squad gate: evaluate ALL healthy ready allies within 1800u of pitLoc
	-- (includes heroes standing outside The Shining's 1000u Radiance aura at ~1160u!).
	-- Tracks estimated remaining shield in State.tormentorEstShield because npc_dota_miniboss has StatusHealth = 1!
	local function EvaluatePitSquadCanKillTormentor(pitLoc, liveUnit, now, turbo, alreadyAttacking)
		local stats = S.GetTormentorStatsAtTime(now, turbo)
		local units = {}
		local activeUnits = {}
		local lowHpNearPit = 0
		for pid, ally in pairs(State.allies) do
			if ally.alive and ally.loc ~= nil and ally.unit ~= nil and not ally.unit:IsNull() then
				local dPit = J.GetDistance(ally.loc, pitLoc)
				if dPit <= 1800 then
					if not State.tormentorHealFlags[pid] and ally.hp >= 0.24 then
						units[#units + 1] = ally.unit
						if alreadyAttacking and dPit <= 950 then
							activeUnits[#activeUnits + 1] = ally.unit
						end
					elseif dPit <= 1450 and ally.hp < 0.24 then
						lowHpNearPit = lowHpNearPit + 1
					end
				end
			end
		end

		-- Track estimated remaining shield over time using exact armor/MR-mitigated active DPS!
		if State.tormentorEstShield == nil or liveUnit == nil or not (J.IsValid(liveUnit) and liveUnit:IsAlive()) then
			State.tormentorEstShield = stats.shieldMax
			State.tormentorLastShieldTick = now
		else
			local dt = math.max(0, math.min(1.0, now - (State.tormentorLastShieldTick or now)))
			State.tormentorLastShieldTick = now
			if dt > 0 then
				if #activeUnits >= 2 then
					local physMult, magicMult = ComputeSquadArmorAndMagicReduction(activeUnits)
					local activeEffDps = 0
					for i = 1, #activeUnits do
						local _, e = GetHeroTormentorRawAndEffDPS(activeUnits[i], physMult, magicMult)
						activeEffDps = activeEffDps + e
					end
					local net = math.max(0, activeEffDps - stats.shieldRegen)
					State.tormentorEstShield = math.max(350.0, State.tormentorEstShield - net * dt)
				else
					State.tormentorEstShield = math.min(stats.shieldMax, State.tormentorEstShield + stats.shieldRegen * dt)
				end
			end
		end

		local remShield = State.tormentorEstShield or stats.shieldMax
		if liveUnit ~= nil and J.IsValid(liveUnit) and liveUnit:IsAlive() and liveUnit:CanBeSeen() then
			local mh = liveUnit:GetMaxHealth() or 1
			if mh > 100 then
				remShield = liveUnit:GetHealth() or remShield
			end
		end

		local sim = S.SimulateTormentorFight(units, remShield, false, now, turbo, alreadyAttacking == true, 1.0)
		return sim.canKill, #units, sim.netDps, remShield, stats.shieldMax, sim, lowHpNearPit
	end

	common.GetTormentorCornerForTime = GetTormentorCornerForTime
	common.ScanLiveTormentor = ScanLiveTormentor
	common.GetNearestAlliedTowerStagingLoc = GetNearestAlliedTowerStagingLoc
	common.CheckBotNeedsFountainRefill = CheckBotNeedsFountainRefill
	common.ResolveTormentorLocations = ResolveTormentorLocations
	common.EvaluateTeamTormentorReadiness = EvaluateTeamTormentorReadiness
	common.EvaluatePitSquadCanKillTormentor = EvaluatePitSquadCanKillTormentor
end

return M
