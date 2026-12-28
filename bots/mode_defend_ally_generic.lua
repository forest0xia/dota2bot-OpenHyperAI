-- ============================================================================
-- mode_defend_ally_generic.lua (Slot 18: BOT_MODE_DEFEND_ALLY)
-- Lua replication of CDOTA_BotMode_DefendAlly (server.dll @ 0x18247a110 / 0x182498340),
-- integrated with FunLib/aba_strategy.lua macro commitments & stun/silence combat power!
-- ============================================================================

local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

local J = require(GetScriptDirectory() .. '/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory() .. '/FunLib/aba_strategy')

local targetAlly = nil
local targetAttacker = nil

function GetDesire()
	if not bot:IsAlive() or bot:IsInvulnerable() or bot:IsIllusion()
	or J.IsMeepoClone(bot) or bot:HasModifier('modifier_arc_warden_tempest_double') then
		targetAlly = nil
		targetAttacker = nil
		return BOT_MODE_DESIRE_NONE
	end

	-- Yield to hard Tormentor lock or committed Roshan
	if Strategy.GetTormentorLockLevel() == "hard" or Strategy.IsRoshanCommitted() then
		targetAlly = nil
		targetAttacker = nil
		return BOT_MODE_DESIRE_NONE
	end

	local botHp = J.GetHP(bot)
	if botHp < 0.32 then
		targetAlly = nil
		targetAttacker = nil
		return BOT_MODE_DESIRE_NONE
	end

	local bestDesire = 0
	local bestAlly = nil
	local bestAttacker = nil

	for _, ally in pairs(GetUnitList(UNIT_LIST_ALLIED_HEROES) or {}) do
		if J.IsValidHero(ally) and ally ~= bot and not ally:IsIllusion()
		and not J.IsMeepoClone(ally) and not ally:HasModifier('modifier_arc_warden_tempest_double') then
			local dist = GetUnitToUnitDistance(bot, ally)
			-- Defend nearby human allies, retreating allies, OR any allied bot actively taking heavy hero focus
			local allyUnderFire = ally:WasRecentlyDamagedByAnyHero(2.0) and J.GetHP(ally) < 0.72
			if dist <= 3000 and (not ally:IsBot() or ally:GetActiveMode() == BOT_MODE_RETREAT or allyUnderFire) then
				local allyHp = J.GetHP(ally)
				if allyHp < 0.85 then
					local allyLoc = ally:GetLocation()
					local maxThreat = 0
					local worstEnemy = nil
					for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES) or {}) do
						if J.IsValidHero(enemy) and not J.IsSuspiciousIllusion(enemy) and J.CanBeAttacked(enemy) then
							local eDist = GetUnitToLocationDistance(enemy, allyLoc)
							if eDist <= 1300 then
								local activelyHitting = (enemy:GetAttackTarget() == ally) or ally:WasRecentlyDamagedByHero(enemy, 2.5)
								if activelyHitting or eDist <= 750 then
									local estDmg = (enemy.GetEstimatedDamageToTarget and enemy:GetEstimatedDamageToTarget(true, ally, 3.0, DAMAGE_TYPE_ALL)) or 300
									local threat = estDmg * (activelyHitting and 1.4 or 0.9)
									if threat > maxThreat then
										maxThreat = threat
										worstEnemy = enemy
									end
								end
							end
						end
					end

					if worstEnemy ~= nil then
						-- Gate by real combat power (includes stun/silence disable multiplier!) so we don't suicide 1v5
						local fight = Strategy.EvaluateAreaFight(allyLoc, 1500, bot)
						if not fight.suicide or (not ally:IsBot() and fight.ratio >= 0.58) then
							local base = 0.5 + (allyHp < 0.45 and 0.30 or 0.20)
							local distFactor = RemapValClamped(dist, 600, 3000, 1.0, 0.72)
							local desire = Clamp(base * (1.0 - allyHp) * botHp * distFactor * 1.25, 0.0, 0.86)
							if desire > bestDesire then
								bestDesire = desire
								bestAlly = ally
								bestAttacker = worstEnemy
							end
						end
					end
				end
			end
		end
	end

	targetAlly = bestAlly
	targetAttacker = bestAttacker
	return bestDesire
end

function OnStart()
end

function OnEnd()
	targetAlly = nil
	targetAttacker = nil
end

function Think()
	if not bot:IsAlive() or J.CanNotUseActionExceptQueue(bot) then return end

	if targetAttacker ~= nil and J.IsValidHero(targetAttacker) and targetAttacker:CanBeSeen() and J.CanBeAttacked(targetAttacker) then
		-- Avoid diving directly into enemy T3/T4 base towers unless target is nearly dead
		local enTowers = bot:GetNearbyTowers(950, true) or {}
		for _, tw in ipairs(enTowers) do
			if J.IsValidBuilding(tw) and GetUnitToUnitDistance(targetAttacker, tw) <= 820
			and not Strategy.CanTankTowerDamage(bot, tw) and J.GetHP(targetAttacker) > 0.20 then
				if targetAlly ~= nil and J.IsValidHero(targetAlly) then
					bot:Action_MoveToLocation(targetAlly:GetLocation())
				end
				return
			end
		end
		bot:SetTarget(targetAttacker)
		bot:Action_AttackUnit(targetAttacker, false)
		return
	end

	if targetAlly ~= nil and J.IsValidHero(targetAlly) then
		bot:Action_MoveToLocation(targetAlly:GetLocation())
	end
end
