-- ============================================================================
-- strategy/tower_defense.lua
-- Tower defense economics, proportional defender allocation, and high-ground focus.
-- ============================================================================

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Localization = require(GetScriptDirectory() .. '/FunLib/localization')

local M = {}

function M.Init(S, State, common)
	-- ============================================================================
	-- 5. Tower Defense Economics, Proportional Allocation & Human Callout
	-- ============================================================================
	local function GetEnemyAttackersNear(loc, radius)
		local attackers = {}
		local attackerNW = 0
		local seen = {}

		for pid, enemy in pairs(State.enemies) do
			if enemy.alive and enemy.lastLoc ~= nil and (enemy.lastLoc.x ~= 0 or enemy.lastLoc.y ~= 0) and enemy.lastSeenAgo <= 6.0 then
				if J.GetDistance(enemy.lastLoc, loc) <= radius then
					seen[pid] = true
					attackers[#attackers + 1] = enemy
					attackerNW = attackerNW + enemy.nw
				end
			end
		end

		local enemyTeamIds = {}
		for _, pid in ipairs(GetTeamPlayers(GetOpposingTeam()) or {}) do
			enemyTeamIds[pid] = true
		end
		for _, tp in ipairs(GetIncomingTeleports() or {}) do
			if tp ~= nil and enemyTeamIds[tp.playerid] and not seen[tp.playerid] then
				if J.GetDistance(tp.location, loc) <= radius + 400 then
					local enemy = State.enemies[tp.playerid]
					if enemy ~= nil then
						seen[tp.playerid] = true
						attackers[#attackers + 1] = enemy
						attackerNW = attackerNW + enemy.nw
					end
				end
			end
		end

		return attackers, attackerNW
	end

	function S.EvaluateTowerDefense(bot, lane, building, tier)
		S.UpdateTracker()
		if bot == nil or building == nil or building:IsNull() then
			return { decision = "none", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
		end

		-- First Tormentor hard lock: forbid tower defense until 1st Tormentor is killed
		if S.GetTormentorLockLevel() == "hard" then
			return { decision = "yield_tormentor", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
		end

		-- Don't peel off committed Roshan or lead/HG team push to defend outer T1/T2 towers
		if tier <= 2 then
			if S.IsRoshanCommitted() then
				return { decision = "yield_roshan", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
			end
			local camp = State.pushCampaign
			if camp ~= nil and camp.active and (camp.targetTier >= 3 or (not camp.isCounterPush and S.EvaluateHighGroundPush().lead >= 4000)) then
				return { decision = "skip_push_priority", assigned = false, desire = 0, attackerCount = 0, attackerNW = 0, undefendable = false, needHuman = false }
			end
		end

		local now = DotaTime()
		local turbo = common.IsTurbo()
		local cached = State.lastDefendEval[lane]
		local eval = nil
		if cached ~= nil and (now - cached.t) < 0.45 and cached.building == building then
			eval = cached.eval
		else
			local loc = building:GetLocation()
			-- Use tight 1500u threat radius for outer T1/T2 towers so normal laning creep waves (1800u+)
			-- are never misclassified as an enemy tower siege; keep 2000u for T3+/HG/Ancient.
			local threatRadius = (tier <= 2) and 1500 or 2000
			local attackers, attackerNW = GetEnemyAttackersNear(loc, threatRadius)
			local attackerCount = #attackers

			-- During laning phase, let standard laning + retreat handle normal 1v1 / 2v2 lanes on T1
			local inLaningWindow = now < (turbo and (5.5 * 60) or (11 * 60))
			if attackerCount == 0 or (inLaningWindow and tier == 1 and attackerCount <= 2) then
				if State.hg3ManDefense ~= nil and State.hg3ManDefense.lane == lane then
					State.hg3ManDefense = nil
				end
				eval = {
					decision = "no_heroes",
					attackerCount = 0,
					attackerNW = 0,
					assignedIds = {},
					undefendable = false,
					needHuman = false,
				}
			else
				local incomingAllyTp = {}
				local myTeamIds = {}
				for _, pid in ipairs(GetTeamPlayers(GetTeam()) or {}) do
					myTeamIds[pid] = true
				end
				for _, tp in ipairs(GetIncomingTeleports() or {}) do
					if tp ~= nil and myTeamIds[tp.playerid] and J.GetDistance(tp.location, loc) <= 2800 then
						incomingAllyTp[tp.playerid] = true
					end
				end

				local botResponders = {}
				local humanResponders = {}
				local botRespondNW = 0
				local humanRespondNW = 0
				local presentHumanNW = 0
				local missingHumans = {}

				for pid, ally in pairs(State.allies) do
					if ally.alive and ally.loc ~= nil then
						local dist = J.GetDistance(ally.loc, loc)
						local isClose = dist <= 3000
						local isTPing = incomingAllyTp[pid] == true
						local canReach = isClose or isTPing or ally.canTP or (tier >= 3)
						if canReach then
							local entry = {
								pid = pid,
								ally = ally,
								dist = dist,
								isClose = isClose,
								isTPing = isTPing,
							}
							if ally.isHuman then
								humanResponders[#humanResponders + 1] = entry
								humanRespondNW = humanRespondNW + ally.nw
								if dist <= 2800 or isTPing then
									presentHumanNW = presentHumanNW + ally.nw
								else
									missingHumans[#missingHumans + 1] = ally
								end
							else
								botResponders[#botResponders + 1] = entry
								botRespondNW = botRespondNW + ally.nw
							end
						end
					end
				end

				local totalRespondNW = botRespondNW + humanRespondNW
				-- Tower home-turf advantage n: T1=2000, T2=5000, T3+=+inf (always defend)
				local towerAdvantage = (tier == 1 and 2000) or (tier == 2 and 5000) or math.huge

				-- Also account for level/power disparity on T1/T2 so vastly underleveled bots don't feed a fed carry
				local attackerPower = 0
				for _, a in ipairs(attackers) do
					attackerPower = attackerPower + S.ComputeHeroPower(a.nw, a.level, math.max(0.5, a.hp))
				end
				local responderBasePower = 0
				local responderCount = #botResponders + #humanResponders
				for _, r in ipairs(botResponders) do
					responderBasePower = responderBasePower + S.ComputeHeroPower(r.ally.nw, r.ally.level, math.max(0.4, r.ally.hp))
				end
				for _, r in ipairs(humanResponders) do
					responderBasePower = responderBasePower + S.ComputeHeroPower(r.ally.nw, r.ally.level, math.max(0.4, r.ally.hp))
				end
				local responderPower = common.ApplyNumbersMultiplier(responderBasePower, responderCount, attackerCount) + (tier == 1 and 2500 or (tier == 2 and 5500 or 0))
				-- Only declare "give_up" (abandon tower + save Glyph) for real post-laning grouped pushes!
				local isGroupedPush = (not inLaningWindow) and ((attackerCount >= 3) or (tier == 2 and attackerCount >= 2))
				local nwUndefendable = isGroupedPush and (tier <= 2) and (totalRespondNW + towerAdvantage < attackerNW)
				local powerUndefendable = isGroupedPush and (tier <= 2) and (responderPower < attackerPower * 0.72)

				if nwUndefendable or powerUndefendable then
					State.undefendable[lane] = { untilTime = now + 14.0, tower = building }
					J.Utils.GameStates = J.Utils.GameStates or {}
					J.Utils.GameStates.undefendableTowers = State.undefendable

					local laneName = common.GetLaneDisplayName(lane)
					local fmt = Localization.Get('say_defend_give_up')
					local gtNow = GameTime()
					local lastGlobal = State.chatCooldown['defend_give_up_global'] or -999
					if fmt and (gtNow - lastGlobal) >= 35.0 then
						if common.SendTeamChatOnce(bot, 'defend_give_up_' .. tostring(lane), string.format(fmt, laneName), 65) then
							State.chatCooldown['defend_give_up_global'] = gtNow
						end
					end

					eval = {
						decision = "give_up",
						attackerCount = attackerCount,
						attackerNW = attackerNW,
						totalRespondNW = totalRespondNW,
						botRespondNW = botRespondNW,
						assignedIds = {},
						undefendable = true,
						needHuman = false,
					}
				else
					State.undefendable[lane] = nil
					J.Utils.GameStates = J.Utils.GameStates or {}
					J.Utils.GameStates.undefendableTowers = State.undefendable

					local needHuman = (#missingHumans > 0) and (
						(tier <= 2 and (botRespondNW + presentHumanNW + towerAdvantage < attackerNW))
						or (tier >= 3 and (botRespondNW + presentHumanNW < attackerNW))
					)

					if needHuman then
						local laneName = common.GetLaneDisplayName(lane)
						local missingNames = common.FormatPositionPlayers(missingHumans)
						local fmt = Localization.Get('say_defend_need_human')
						if fmt then
							local okFmt, msg = pcall(string.format, fmt, missingNames, laneName)
							if common.SendTeamChatOnce(bot, 'defend_need_human_' .. tostring(lane), okFmt and msg or fmt, 25) then
								pcall(bot.ActionImmediate_Ping, bot, loc.x, loc.y, false)
							end
						end
					end

					local assignedIds = {}

					if tier >= 3 then
						local myTeamDef = GetTeam()
						local ourAncDef = GetAncient(myTeamDef)
						local enemiesAtAncDef = (ourAncDef ~= nil) and J.Utils.CountEnemyHeroesNear(ourAncDef:GetLocation(), 1650) or 0
						local behindState = S.GetBehindState()

						-- Count how many of our 3 lanes still have standing barracks (avoid leaving last lane to mega creeps)
						local unrazedAlliedLanes = 0
						for _, lnCheck in ipairs({ LANE_TOP, LANE_MID, LANE_BOT }) do
							local rSlots = common.LANE_RAX_SLOTS[lnCheck]
							local b1 = GetBarracks(myTeamDef, rSlots[1])
							local b2 = GetBarracks(myTeamDef, rSlots[2])
							if (b1 ~= nil and b1:IsAlive()) or (b2 ~= nil and b2:IsAlive()) then
								unrazedAlliedLanes = unrazedAlliedLanes + 1
							end
						end

						-- Check if we have at least one distant farming Pos 1/2 carry who can safely keep farming
						local hasDistantFarmingCarry = false
						for _, r in ipairs(botResponders) do
							if r.ally.pos <= 2 and r.dist > 2800 then
								hasDistantFarmingCarry = true
								break
							end
						end

						-- Manageable-deficit 3-man High-Ground defense:
						-- When behind with a manageable deficit on T3/Barracks (Ancient/T4 safe, >=4 alive allies, >=2 lanes intact),
						-- assign 3 defenders (Pos 3/4/5 + closest HG wave-clearers) to hold HG & focus-fire burst 1-2 enemies,
						-- while letting 1-2 distant Pos 1/2 carries keep safely split-farming!
						local use3ManHG = (tier == 3)
							and (enemiesAtAncDef == 0)
							and behindState.manageableDeficit
							and ((#botResponders + #humanResponders) >= 4)
							and (unrazedAlliedLanes >= 2)
							and hasDistantFarmingCarry

						if use3ManHG then
							local slotsNeeded = math.max(1, 3 - (humanAlreadyThere and #humanResponders or 0))
							table.sort(botResponders, function(x, y)
								local px = x.dist + ((x.ally.pos <= 2 and x.dist > 2800) and 6500 or (x.ally.pos <= 2 and 600 or 0))
								local py = y.dist + ((y.ally.pos <= 2 and y.dist > 2800) and 6500 or (y.ally.pos <= 2 and 600 or 0))
								return px < py
							end)
							for idx = 1, math.min(slotsNeeded, #botResponders) do
								local r = botResponders[idx]
								assignedIds[r.pid] = true
								State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
							end
							State.hg3ManDefense = {
								active = true,
								lane = lane,
								assignedIds = assignedIds,
								untilTime = now + 2.0,
							}
							eval = {
								decision = "defend_hg_3man",
								attackerCount = attackerCount,
								attackerNW = attackerNW,
								totalRespondNW = totalRespondNW,
								botRespondNW = botRespondNW,
								assignedIds = assignedIds,
								undefendable = false,
								needHuman = false,
							}
						else
							State.hg3ManDefense = nil
							for _, r in ipairs(botResponders) do
								assignedIds[r.pid] = true
								State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
							end
							eval = {
								decision = "must_defend",
								attackerCount = attackerCount,
								attackerNW = attackerNW,
								totalRespondNW = totalRespondNW,
								botRespondNW = botRespondNW,
								assignedIds = assignedIds,
								undefendable = false,
								needHuman = needHuman,
							}
						end
					elseif attackerCount <= 2 then
						local behindMid = S.IsBehindMidGame()
						local carryPullPenalty = behindMid and 3600 or 2200
						table.sort(botResponders, function(x, y)
							local sx = x.dist + ((x.ally.pos <= 2 and not x.isClose) and carryPullPenalty or 0)
							local sy = y.dist + ((y.ally.pos <= 2 and not y.isClose) and carryPullPenalty or 0)
							return sx < sy
						end)

						local assignedNW = humanAlreadyThere and humanRespondNW or 0
						local assignedCount = humanAlreadyThere and #humanResponders or 0
						for _, r in ipairs(botResponders) do
							if assignedNW + towerAdvantage < attackerNW or assignedCount < attackerCount then
								assignedIds[r.pid] = true
								assignedNW = assignedNW + r.ally.nw
								assignedCount = assignedCount + 1
								State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
							end
						end

						local waitHuman = needHuman and (not humanAlreadyThere) and (botRespondNW + towerAdvantage < attackerNW)
						eval = {
							decision = waitHuman and "wait_human" or "defend_proportional",
							attackerCount = attackerCount,
							attackerNW = attackerNW,
							totalRespondNW = totalRespondNW,
							botRespondNW = botRespondNW,
							assignedIds = assignedIds,
							undefendable = false,
							needHuman = needHuman,
						}
					else
						local waitHuman = needHuman and (not humanAlreadyThere) and (botRespondNW + towerAdvantage < attackerNW)
						if not waitHuman then
							for _, r in ipairs(botResponders) do
								assignedIds[r.pid] = true
								State.assignedDefenders[r.pid] = { lane = lane, untilTime = now + 2.0 }
							end
						end
						eval = {
							decision = waitHuman and "wait_human" or "defend_group",
							attackerCount = attackerCount,
							attackerNW = attackerNW,
							totalRespondNW = totalRespondNW,
							botRespondNW = botRespondNW,
							assignedIds = assignedIds,
							undefendable = false,
							needHuman = needHuman,
						}
					end
				end
			end

			State.lastDefendEval[lane] = { t = now, building = building, eval = eval }
		end

		local pid = bot:GetPlayerID()
		local isAssigned = eval.assignedIds ~= nil and eval.assignedIds[pid] == true
		local desire = 0
		if eval.decision == "must_defend" then
			desire = 0.96
		elseif eval.decision == "defend_hg_3man" then
			desire = isAssigned and 0.96 or 0
		elseif eval.decision == "defend_group" and isAssigned then
			desire = 0.86
		elseif eval.decision == "defend_proportional" and isAssigned then
			desire = 0.78
		elseif eval.decision == "wait_human" then
			desire = 0
		end

		-- Don't trap a near-dead bot (<28% HP, e.g. exiting Roshan at 4% HP!) in 0.96 defend oscillation
		-- when the Ancient itself isn't under direct attack: let them heal 6s at fountain first!
		local ourAncCheck = GetAncient(GetTeam())
		local ancientThreatened = ourAncCheck ~= nil and J.Utils.CountEnemyHeroesNear(ourAncCheck:GetLocation(), 1600) >= 1
		if tier <= 3 and not ancientThreatened and desire > 0 and J.GetHP(bot) < 0.28 then
			desire = desire * 0.45
		end

		return {
			decision = eval.decision,
			assigned = isAssigned,
			desire = desire,
			attackerCount = eval.attackerCount or 0,
			attackerNW = eval.attackerNW or 0,
			undefendable = eval.undefendable == true,
			needHuman = eval.needHuman == true,
		}
	end

	function S.IsTowerUndefendable(tower)
		if tower == nil or tower:IsNull() then return false end
		local now = DotaTime()
		for _, entry in pairs(State.undefendable) do
			if entry ~= nil and entry.untilTime ~= nil and now <= entry.untilTime then
				if entry.tower == tower then
					return true
				end
			end
		end
		return false
	end

	function S.IsAssignedDefender(bot)
		if bot == nil then return false end
		local pid = bot:GetPlayerID()
		local entry = State.assignedDefenders[pid]
		return entry ~= nil and DotaTime() <= (entry.untilTime or -1)
	end

	function S.IsHighGround3ManActive()
		return State.hg3ManDefense ~= nil
			and State.hg3ManDefense.active == true
			and DotaTime() <= (State.hg3ManDefense.untilTime or -1)
	end

	-- Team-shared sticky High-Ground focus-fire target selector:
	-- Ensures all HG defenders (especially the 3-man HG squad) coordinate stuns, nukes, and attacks onto
	-- the EXACT SAME killable/exposed enemy stepping onto High Ground or hitting T3/Barracks!
	function S.GetHighGroundFocusTarget(bot, lane, hubLoc)
		if bot == nil or hubLoc == nil then return nil end
		S.UpdateTracker()
		local now = DotaTime()
		local myTeam = GetTeam()
		local ourAnc = GetAncient(myTeam)
		local ourAncLoc = ourAnc and ourAnc:GetLocation() or nil

		local function IsUnkillableImmune(u)
			return u:HasModifier('modifier_abaddon_borrowed_time')
				or u:HasModifier('modifier_necrolyte_reapers_scythe')
				or u:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
				or u:HasModifier('modifier_ursa_enrage')
				or u:HasModifier('modifier_item_aeon_disk_buff')
				or u:HasModifier('modifier_oracle_false_promise_timer')
				or u:HasModifier('modifier_dazzle_shallow_grave')
		end

		local prev = State.hgFocusTarget[lane]
		local stickyPid = nil
		if prev ~= nil and now <= (prev.lockUntil or -1) and prev.unit ~= nil and J.IsValidHero(prev.unit) and prev.unit:IsAlive() then
			if J.CanBeAttacked(prev.unit) and not prev.unit:IsInvulnerable() and not IsUnkillableImmune(prev.unit) then
				if GetUnitToLocationDistance(prev.unit, hubLoc) <= 1450 then
					stickyPid = prev.pid
				end
			end
		end

		local enemies = J.GetEnemiesNearLoc(hubLoc, 1650) or {}
		local bestTarget = nil
		local bestScore = -999999
		for _, e in ipairs(enemies) do
			if J.IsValidHero(e) and not J.IsSuspiciousIllusion(e) and e:IsAlive() and J.CanBeAttacked(e) and not e:IsInvulnerable() then
				local dHub = GetUnitToLocationDistance(e, hubLoc)
				local hpPct = J.GetHP(e)
				local curHP = math.max(1, e:GetHealth() or 1000)
				local score = 0

				-- Heavily prioritize enemies actually stepping onto High Ground / inside tower range (<= 950u)
				local onHG = (ourAncLoc ~= nil and GetUnitToLocationDistance(e, ourAncLoc) <= 4400)
				if dHub <= 950 or onHG then
					score = score + 450
				elseif dHub > 1250 then
					score = score - 360
				end

				-- Strongly prefer killable / burst-able targets over full-HP raid-boss tanks
				score = score + (1 - hpPct) * 650 + (2400 / math.max(700, curHP)) * 320

				-- Punish enemies actively hitting our T3/Barracks/Ancient
				local atkT = e:GetAttackTarget()
				if atkT ~= nil and not atkT:IsNull() and atkT:IsBuilding() and atkT:GetTeam() == myTeam then
					score = score + 260
				end

				-- Bonus for killable high-NW cores
				local eRec = State.enemies[e:GetPlayerID()]
				if eRec ~= nil and eRec.nw >= 8000 and (curHP <= 2600 or hpPct < 0.72) then
					score = score + 180
				end

				if IsUnkillableImmune(e) then
					score = score - 1800
				end

				if stickyPid ~= nil and e:GetPlayerID() == stickyPid then
					score = score + 260
				end

				if score > bestScore then
					bestScore = score
					bestTarget = e
				end
			end
		end

		if bestTarget ~= nil then
			State.hgFocusTarget[lane] = {
				unit = bestTarget,
				pid = bestTarget:GetPlayerID(),
				lockUntil = now + 2.2,
			}
		else
			State.hgFocusTarget[lane] = nil
		end
		return bestTarget
	end
end

return M
