local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local Utils = require( GetScriptDirectory()..'/FunLib/utils')
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')

local local_mode_attack_generic
if bot:IsInvulnerable() or not bot:IsHero() or not string.find(botName, "hero") or bot:IsIllusion() then
	return
end

if Utils.BuggyHeroesDueToValveTooLazy[botName] then
	local_mode_attack_generic = dofile( GetScriptDirectory().."/FunLib/override_generic/mode_attack_generic" )
end

local Generic = {}

local fLastAttackDesire = 0
local botAttackRange, botHP, botLocation

function Generic.OnStart() end
function Generic.OnEnd()
	fLastAttackDesire = 0
end

local function GetActualDesire(nDesire)
	local alpha = 0.3
	nDesire = fLastAttackDesire * (1 - alpha) + nDesire * alpha
	fLastAttackDesire = nDesire
	return nDesire
end

local function IsUnderDangerousEnemyTower(target, myHP)
	if not J.IsValidHero(target) then return false end
	local tLoc = target:GetLocation()
	local enemyTeam = GetOpposingTeam()
	local coveringTowers = 0
	local coveringHighTier = false

	-- Check nearby enemy towers + always check enemy T3/T4 towers against diving into enemy base!
	local nearTowers = bot:GetNearbyTowers(1600, true) or {}
	local checked = {}
	for _, tw in ipairs(nearTowers) do
		if J.IsValidBuilding(tw) then
			checked[tw] = true
			if GetUnitToLocationDistance(tw, tLoc) <= 880 then
				coveringTowers = coveringTowers + 1
				local n = tw:GetUnitName()
				if string.find(n, 'tower3') or string.find(n, 'tower4') then
					coveringHighTier = true
				end
			end
		end
	end
	for _, slot in ipairs({ TOWER_TOP_3, TOWER_MID_3, TOWER_BOT_3, TOWER_BASE_1, TOWER_BASE_2 }) do
		local tw = GetTower(enemyTeam, slot)
		if tw ~= nil and not checked[tw] and J.IsValidBuilding(tw) then
			if GetUnitToLocationDistance(tw, tLoc) <= 880 then
				coveringTowers = coveringTowers + 1
				coveringHighTier = true
			end
		end
	end

	if coveringTowers == 0 then
		return false
	end
	-- Never dive into double-tower (T4!) range unless target is 1-hit kill and we are full HP
	if coveringTowers >= 2 then
		return not (J.GetHP(target) < 0.12 and myHP > 0.70 and J.IsInRange(bot, target, botAttackRange))
	end
	-- Under T3/T4 or any tower: refuse to chase unless guaranteed instant kill right inside attack range
	if coveringHighTier then
		return not (J.GetHP(target) < 0.20 and myHP > 0.55 and J.IsInRange(bot, target, botAttackRange + 80))
	end
	return not (J.GetHP(target) < 0.22 and myHP > 0.45)
end

function Generic.GetDesire()
	if not bot:IsAlive()
	or bot:IsIllusion()
	or bot:HasModifier('modifier_fountain_fury_swipes_damage_increase')
	then
		return BOT_MODE_DESIRE_NONE
	end

	botAttackRange = bot:GetAttackRange() + bot:GetBoundingRadius()
	botHP = J.GetHP(bot)
	botLocation = bot:GetLocation()

	local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

	if #nEnemyHeroes == 0 then
		return GetActualDesire(BOT_MODE_DESIRE_NONE)
	end

	-- During 1st Tormentor hard lock, stay in Tormentor mode (mode_side_shop_generic handles pit fights)
	if Strategy.GetTormentorLockLevel() == "hard" then
		return GetActualDesire(BOT_MODE_DESIRE_NONE)
	end

	-- Avoid trading/counterattacking under lethal lane creep damage during laning
	if J.IsInLaningPhase() then
		local creepDmg = 0
		local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(600, true)
		for _, creep in pairs(nEnemyLaneCreeps) do
			if J.IsValid(creep) and creep:GetAttackTarget() == bot then
				creepDmg = creepDmg + (bot:GetActualIncomingDamage(creep:GetAttackDamage() * creep:GetAttackSpeed() * 5.0, DAMAGE_TYPE_PHYSICAL) - bot:GetHealthRegen() * 5.0)
			end
		end
		if creepDmg / (bot:GetHealth() + 1) >= 0.25 then
			return GetActualDesire(BOT_MODE_DESIRE_NONE)
		end
	end

	-- Counterattack enemy heroes attacking this bot within 1200u, gated by real combat power & anti-tower-dive!
	local localFight = Strategy.EvaluateLocalFight(bot, 1400)
	for _, enemy in ipairs(nEnemyHeroes) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and (enemy:GetAttackTarget() == bot or bot:WasRecentlyDamagedByHero(enemy, 2.5))
		and J.IsInRange(bot, enemy, 1200)
		and not IsUnderDangerousEnemyTower(enemy, botHP)
		then
			local nAllyNear = J.GetAlliesNearLoc(botLocation, 1200)
			local nEnemyNear = J.GetEnemiesNearLoc(botLocation, 1200)
			local freeKill = J.GetHP(enemy) < 0.25 and botHP > 0.35
			if freeKill then
				return GetActualDesire(0.92)
			end
			if localFight.ratio >= 0.72 and #nEnemyNear <= #nAllyNear + 1 and botHP > 0.28 then
				local atkDesire = (localFight.ratio >= 0.95) and 0.88 or 0.72
				return GetActualDesire(atkDesire)
			end
		end
	end

	-- Safe laning harass when not tanking tower or lethal burst
	if J.IsInLaningPhase() then
		local nAllyNear = J.GetAlliesNearLoc(botLocation, 1200)
		local nEnemyNear = J.GetEnemiesNearLoc(botLocation, 1200)
		local nEnemyTowers = bot:GetNearbyTowers(1200, true)
		local fEnemyDamage = 0
		for _, possibleEnemy in ipairs(nEnemyHeroes) do
			if J.IsValidHero(possibleEnemy)
			and J.GetHP(possibleEnemy) >= 0.25
			and J.IsInRange(bot, possibleEnemy, 900)
			then
				fEnemyDamage = fEnemyDamage + possibleEnemy:GetEstimatedDamageToTarget(false, bot, 3.0, DAMAGE_TYPE_ALL)
			end
		end
		if #nAllyNear >= #nEnemyNear
		and not bot:WasRecentlyDamagedByTower(2.0)
		and not (J.IsValidBuilding(nEnemyTowers[1]) and nEnemyTowers[1]:GetAttackTarget() == bot)
		and bot:GetHealth() > fEnemyDamage * 1.15
		then
			for _, enemy in ipairs(nEnemyHeroes) do
				if J.IsValidHero(enemy)
				and not J.IsSuspiciousIllusion(enemy)
				and J.IsInRange(bot, enemy, math.max(botAttackRange, 500))
				and not IsUnderDangerousEnemyTower(enemy, botHP)
				and botHP > 0.5
				then
					return GetActualDesire(0.42)
				end
			end
		end
	end

	return GetActualDesire(BOT_MODE_DESIRE_NONE)
end

function Generic.Think()
	if J.CanNotUseActionExceptQueue(bot) then
		return
	end

	botAttackRange = bot:GetAttackRange() + bot:GetBoundingRadius()
	botHP = J.GetHP(bot)
	botLocation = bot:GetLocation()

	local nEnemyHeroes = bot:GetNearbyHeroes(1600, true, BOT_MODE_NONE)
	local nEnemyTowers = bot:GetNearbyTowers(1600, true)

	-- Check ALL nearby enemy towers for aggro (prevents T4 double-tower dive deaths;
	-- after 20m / Turbo 14m, high-armor/Heart heroes losing <2%/s HP with >50% HP & creeps present can tank!)
	for _, tw in ipairs(nEnemyTowers or {}) do
		if J.IsValidBuilding(tw) and tw:GetAttackTarget() == bot and not Strategy.CanTankTowerDamage(bot, tw) then
			bot:Action_MoveToLocation(J.VectorAway(botLocation, tw:GetLocation(), 950))
			return
		end
	end

	local __target = nil
	for _, enemy in ipairs(nEnemyHeroes) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and J.CanBeAttacked(enemy)
		and J.IsInRange(bot, enemy, 1200)
		and not IsUnderDangerousEnemyTower(enemy, botHP)
		then
			if enemy:GetAttackTarget() == bot or bot:WasRecentlyDamagedByHero(enemy, 2.5) then
				__target = enemy
				break
			end
		end
	end

	if __target == nil then
		local targetScore = -1
		for _, enemy in pairs(nEnemyHeroes) do
			if J.IsValidHero(enemy)
			and not J.IsSuspiciousIllusion(enemy)
			and J.CanBeAttacked(enemy)
			and J.IsInRange(bot, enemy, math.max(botAttackRange + 200, 500))
			and not IsUnderDangerousEnemyTower(enemy, botHP)
			and not enemy:HasModifier('modifier_abaddon_borrowed_time')
			and not enemy:HasModifier('modifier_necrolyte_reapers_scythe')
			and not enemy:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
			and not enemy:HasModifier('modifier_ursa_enrage')
			and not enemy:HasModifier('modifier_item_aeon_disk_buff')
			then
				local mul = 1
				if J.IsCore(enemy) then mul = mul * 1.5 else mul = mul * 0.5 end
				local score = (1 - J.GetHP(enemy)) * mul
				if score > targetScore then
					targetScore = score
					__target = enemy
				end
			end
		end
	end

	if __target ~= nil then
		bot:SetTarget(__target)
		local dist = GetUnitToUnitDistance(bot, __target)
		if dist <= botAttackRange then
			bot:Action_AttackUnit(__target, true)
		else
			-- Double-check we don't step into enemy tower range without creeps tanking
			local tLoc = __target:GetLocation()
			for _, tw in ipairs(nEnemyTowers or {}) do
				if J.IsValidBuilding(tw) and GetUnitToLocationDistance(tw, tLoc) <= 860 then
					local allyCreepsNearTower = J.GetAlliesNearLoc(tw:GetLocation(), 800)
					if #allyCreepsNearTower < 2 and J.GetHP(__target) >= 0.22 then
						bot:Action_MoveToLocation(J.VectorAway(botLocation, tw:GetLocation(), 900))
						return
					end
				end
			end
			bot:Action_MoveToLocation(tLoc)
		end
		return
	end
end

if local_mode_attack_generic ~= nil then
	function GetDesire() return local_mode_attack_generic.GetDesire() end
	function Think() return local_mode_attack_generic.Think() end
	function OnStart() return local_mode_attack_generic.OnStart() end
	function OnEnd() return local_mode_attack_generic.OnEnd() end
else
	function GetDesire() return Generic.GetDesire() end
	function Think() return Generic.Think() end
	function OnStart() return Generic.OnStart() end
	function OnEnd() return Generic.OnEnd() end
end