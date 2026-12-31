local M = {}

function M.attach( J )

function J.CanKillTarget( npcTarget, dmg, dmgType )
	if dmgType == DAMAGE_TYPE_PURE then
		return dmg >= npcTarget:GetHealth()
	end

	return npcTarget:GetActualIncomingDamage( dmg, dmgType ) >= npcTarget:GetHealth()

end


--未计算技能增强
function J.WillKillTarget( npcTarget, dmg, dmgType, nDelay )

	local targetHealth = npcTarget:GetHealth() + npcTarget:GetHealthRegen() * nDelay + 0.8

	local nRealBonus = J.GetTotalAttackWillRealDamage( npcTarget, nDelay )

	local nTotalDamage = npcTarget:GetActualIncomingDamage( dmg, dmgType ) + nRealBonus

	return nTotalDamage > targetHealth and nRealBonus < targetHealth - 1

end


--未计算技能增强
function J.WillMixedDamageKillTarget( npcTarget, nPhysicalDamge, nMagicalDamage, nPureDamage, nDelay )

	local targetHealth = npcTarget:GetHealth() + npcTarget:GetHealthRegen() * nDelay + 0.8

	local nRealBonus = J.GetTotalAttackWillRealDamage( npcTarget, nDelay )

	local nRealPhysicalDamge = npcTarget:GetActualIncomingDamage( nPhysicalDamge, DAMAGE_TYPE_PHYSICAL )

	local nRealMagicalDamge = npcTarget:GetActualIncomingDamage( nMagicalDamage, DAMAGE_TYPE_MAGICAL )

	local nRealPureDamge = npcTarget:GetActualIncomingDamage( nPureDamage, DAMAGE_TYPE_PURE )

	local nTotalDamage = nRealPhysicalDamge + nRealMagicalDamge + nRealPureDamge + nRealBonus

	return nTotalDamage > targetHealth and nRealBonus < targetHealth - 1

end

--计算了技能增强
function J.WillMagicKillTarget( bot, npcTarget, dmg, nDelay )

	local nDamageType = DAMAGE_TYPE_MAGICAL

	local MagicResistReduce = 1 - npcTarget:GetMagicResist()

	if MagicResistReduce < 0.05 then MagicResistReduce = 0.05 end

	local HealthBack = npcTarget:GetHealthRegen() * nDelay

	local EstDamage = dmg * ( 1 + bot:GetSpellAmp() ) - HealthBack / MagicResistReduce

	if npcTarget:HasModifier( "modifier_medusa_mana_shield" )
	then
		local EstDamageMaxReduce = EstDamage * 0.98
		if npcTarget:GetMana() * 2.8 >= EstDamageMaxReduce
		then
			EstDamage = EstDamage * 0.04
		else
			EstDamage = EstDamage * 0.02 + EstDamageMaxReduce - npcTarget:GetMana() * 2.8
		end
	end

	if npcTarget:GetUnitName() == "npc_dota_hero_bristleback"
		and not npcTarget:IsFacingLocation( bot:GetLocation(), 120 )
	then
		EstDamage = EstDamage * 0.7
	end

	if npcTarget:HasModifier( "modifier_kunkka_ghost_ship_damage_delay" )
	then
		local buffTime = J.GetModifierTime( npcTarget, "modifier_kunkka_ghost_ship_damage_delay" )
		if buffTime >= nDelay then EstDamage = EstDamage * 0.55 end
	end

	if npcTarget:HasModifier( "modifier_templar_assassin_refraction_absorb" )
	then
		local buffTime = J.GetModifierTime( npcTarget, "modifier_templar_assassin_refraction_absorb" )
		if buffTime >= nDelay then EstDamage = 0 end
	end

	local nRealDamage = npcTarget:GetActualIncomingDamage( EstDamage, nDamageType )

	return nRealDamage >= npcTarget:GetHealth() --, nRealDamage

end

local function IsEnemyTerrorbladeNear(unit, nRadius)
	for _, enemy in pairs(GetUnitList(UNIT_LIST_ENEMY_HEROES)) do
		if J.IsValidHero(enemy)
		and J.IsInRange(unit, enemy, nRadius)
		and enemy:GetUnitName() == 'npc_dota_hero_terrorblade'
		and not J.IsSuspiciousIllusion(enemy)
		then
			return true
		end
	end

	return false
end

local function GetUnitAttackDamage(unit, fInterval, bIllusion)
	if J.IsValid(unit) then
		local nAttackDamage = unit:GetAttackDamage()
		local sUnitName = unit:GetUnitName()

		if bIllusion and J.IsSuspiciousIllusion(unit) then
			if string.find(sUnitName, 'phantom_lancer') then
				nAttackDamage = nAttackDamage * 0.19
			elseif string.find(sUnitName, 'naga_siren') then
				nAttackDamage = nAttackDamage * 0.4
			elseif string.find(sUnitName, 'chaos_knight') then
				-- full
			elseif string.find(sUnitName, 'terrorblade') then
				if IsEnemyTerrorbladeNear(unit, 1200) then
					nAttackDamage = nAttackDamage * 0.6 * (1.25)
				else
					nAttackDamage = nAttackDamage * 0.6 * (0.60)
				end
			elseif unit:HasModifier('modifier_darkseer_wallofreplica_illusion') then
				nAttackDamage = nAttackDamage * 0.9
			elseif unit:HasModifier('modifier_grimstroke_scepter_buff') then
				nAttackDamage = nAttackDamage * 1.5
			else
				nAttackDamage = nAttackDamage * 0.33
			end

			return nAttackDamage * unit:GetAttackSpeed() * fInterval
		else
			if not bIllusion then
				return nAttackDamage * unit:GetAttackSpeed() * fInterval
			end
		end
	end


	return nil
end

function J.GetAttackProDelayTime( bot, nCreep )
	if nCreep == nil then
		print('[ERROR] nil creep target')
		return 0
	end

	local botName = bot:GetUnitName()
	local botAttackRange = bot:GetAttackRange()
	local botAttackPoint = bot:GetAttackPoint()
	local botAttackSpeed = bot:GetAttackSpeed()
	local botProSpeed = bot:GetAttackProjectileSpeed()
	local botMoveSpeed = bot:GetCurrentMovementSpeed()
	local botAttackPointTime = botAttackPoint / botAttackSpeed
	local botAttackIdleTime = bot:GetSecondsPerAttack() - botAttackPointTime
	local nLastAttackRemainIdleTime = 0

	if GameTime() - bot:GetLastAttackTime() < botAttackIdleTime
	then
		nLastAttackRemainIdleTime = botAttackIdleTime - ( GameTime() - bot:GetLastAttackTime() )
	end

	local nAttackDamageDelayTime = botAttackPointTime + nLastAttackRemainIdleTime * 0.98
	local nDist = GetUnitToUnitDistance( bot, nCreep )

	if bot:CanBeSeen()
		and bot:GetAttackTarget() == nCreep
		and bot:GetAnimActivity() == 1503
		and bot:GetAnimCycle() < botAttackPoint
	then
		nAttackDamageDelayTime = 0.9 * ( botAttackPoint - bot:GetAnimCycle() ) / botAttackSpeed
	end

	if botAttackRange > 320 or botName == "npc_dota_hero_templar_assassin"
	then

		local ignoreDist = 39
		if bot:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT then ignoreDist = 59 end

		local projectMoveDist = nDist - ignoreDist

		if projectMoveDist < 0 then projectMoveDist = 0 end

		if projectMoveDist > botAttackRange then projectMoveDist = botAttackRange - 32 end

		nAttackDamageDelayTime = nAttackDamageDelayTime + projectMoveDist / botProSpeed

		if nDist > botAttackRange + ignoreDist / 1.2 and botName ~= "npc_dota_hero_sniper"
		then
			nAttackDamageDelayTime = nAttackDamageDelayTime + ( nDist - botAttackRange - ignoreDist / 1.2 ) / botMoveSpeed
		end

	end

	if botAttackRange < 326
		and nDist > botAttackRange + 50
		and botName ~= "npc_dota_hero_templar_assassin"
	then
		nAttackDamageDelayTime = nAttackDamageDelayTime + ( nDist - botAttackRange - 50 ) / botMoveSpeed
	end

	return nAttackDamageDelayTime

end


--当前点 * 攻击间隔 / 1.0 = 当前时
function J.GetCreepAttackActivityWillRealDamage( nUnit, nTime )

	local bot = GetBot()
	local botLV = bot:GetLevel()
	local gameTime = GameTime()
	local nDamage = 0
	local othersBeEnemy = true

	if nUnit:GetTeam() ~= bot:GetTeam() then othersBeEnemy = false end

	local nCreeps = bot:GetNearbyLaneCreeps( 1600, othersBeEnemy )
	for _, creep in pairs( nCreeps )
	do
		if creep:CanBeSeen()
			and creep:GetAttackTarget() == nUnit
			and creep:GetAnimActivity() == 1503
			and creep:GetLastAttackTime() < gameTime - 0.2
		then
			local attackPoint	= creep:GetAttackPoint()
			local animCycle	 = creep:GetAnimCycle()
			local attackPerTime = creep:GetSecondsPerAttack()

			if J.IsKeyWordUnit( 'melee', creep )
				and animCycle < attackPoint
				and ( attackPoint - animCycle ) * attackPerTime < nTime * ( 0.99 - botLV / 300 )
			then
				nDamage = nDamage + creep:GetAttackDamage() * 1
			end

			if J.IsKeyWordUnit( 'ranged', creep )
				and animCycle < attackPoint
			then
				local nDist = GetUnitToUnitDistance( creep, nUnit ) - 22
				local nProjectSpeed = creep:GetAttackProjectileSpeed()
				local nProjectTime = nDist / ( nProjectSpeed + 1 )
				if ( attackPoint - animCycle ) * attackPerTime + nProjectTime < nTime * ( 0.98 - botLV / 200 )
				then
					nDamage = nDamage + creep:GetAttackDamage() * 1
				end
			end

			if J.IsKeyWordUnit( 'siege', creep )
				and animCycle < 0.292 --0.285
			then
				local nDist = GetUnitToUnitDistance( creep, nUnit ) - 28
				local nProjectSpeed = creep:GetAttackProjectileSpeed()
				local nProjectTime = nDist / ( nProjectSpeed + 1 )
				if ( 0.292 - animCycle ) * 0.699 / 0.292 + nProjectTime < nTime * ( 0.9 - botLV / 150 )
				then
					nDamage = nDamage + creep:GetAttackDamage() * 1
				end
			end

		end
	end

	return nUnit:GetActualIncomingDamage( nDamage, DAMAGE_TYPE_PHYSICAL )

end


function J.GetCreepAttackProjectileWillRealDamage( nUnit, nTime )

	local nDamage = 0
	local incProj = nUnit:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if p.is_attack
			and p.caster ~= nil
		then
			local nProjectSpeed = p.caster:GetAttackProjectileSpeed()
			if p.caster:IsTower() then nProjectSpeed = nProjectSpeed * 0.93 end
			local nProjectDist = nProjectSpeed * nTime * 0.95
			local nDistance	 = GetUnitToLocationDistance( nUnit, p.location )
			if nProjectDist > nDistance * 1.02
			then
				nDamage = nDamage + p.caster:GetAttackDamage() * 1
			end
		end
	end

	return nUnit:GetActualIncomingDamage( nDamage, DAMAGE_TYPE_PHYSICAL )

end


function J.GetTotalAttackWillRealDamage( nUnit, nTime )

	 return J.GetCreepAttackProjectileWillRealDamage( nUnit, nTime ) + J.GetCreepAttackActivityWillRealDamage( nUnit, nTime )

end


function J.GetAttackProjectileDamageByRange( nUnit, nRadius )

	local nDamage = 0
	local incProj = nUnit:GetIncomingTrackingProjectiles()
	for _, p in pairs( incProj )
	do
		if p.is_attack and p.caster ~= nil
			and GetUnitToLocationDistance( nUnit, p.location ) < nRadius
		then
			nDamage = nDamage + p.caster:GetAttackDamage() * 1
		end
	end

	return nDamage

end

function J.GetHP( unit )
	if unit == nil or unit:IsNull() then return 0 end
	local myTeam = GetTeam()
	if unit:GetTeam() ~= myTeam and not unit:CanBeSeen() then
		return 1.0
	end
	local nCurHealth = unit:GetHealth()
    local nMaxHealth = unit:GetMaxHealth()
	if myTeam == unit:GetTeam() then
		nCurHealth = unit:OriginalGetHealth()
		nMaxHealth = unit:OriginalGetMaxHealth()
	end
	if nCurHealth <= 0 or nMaxHealth <= 0 then return 0 end
	return nCurHealth / nMaxHealth
end

function J.GetEffectiveHP( bot )
	if not J.IsValid(bot) then return 0 end

	local nCurHealth = bot:GetHealth()
	if nCurHealth <= 0 then return 0 end

	if bot:GetUnitName() == 'npc_dota_hero_medusa'
    then
		local mana = bot:GetMana()
		-- Assuming max level Mana Shield (95% absorption and 2.5 damage absorbed per point of mana)
		local manaAbsorptionRate = 0.95
		local damagePerMana = 2.6
		-- Calculate how much damage her current mana can absorb
		local manaEffectiveHP = mana * damagePerMana * manaAbsorptionRate
		-- Effective HP is her base HP plus the effective HP from her mana shield
		nCurHealth = nCurHealth + manaEffectiveHP
    end

	return nCurHealth
end


function J.GetMP( bot )
	if bot:GetUnitName() == 'npc_dota_hero_huskar' then
		return bot:GetHealth() / bot:GetMaxHealth()
	end
	return bot:GetMana() / bot:GetMaxMana()
end

local function GetEffectiveHealthFromArmor(nHealth, fArmor)
    local damageMultiplier = 1 - ((0.06 * fArmor) / (1 + 0.06 * math.abs(fArmor)))
    return nHealth / damageMultiplier
end

local function GetHealthMultiplier(hUnit)
	local mul = 1
	local sUnitName = hUnit:GetUnitName()
	local botHP = J.GetHP(hUnit) + (hUnit:GetHealthRegen() * 5.0 / hUnit:GetMaxHealth())
	local botMP = J.GetMP(hUnit) + (hUnit:GetManaRegen() * 5.0 / hUnit:GetMaxMana())
	if sUnitName == 'npc_dota_hero_huskar' then
		botHP = ((GetEffectiveHealthFromArmor(hUnit:GetHealth(), hUnit:GetArmor())) / hUnit:GetMaxHealth()) + (hUnit:GetHealthRegen() * 5.0 / hUnit:GetMaxHealth())
		mul = RemapValClamped(botHP, 0, 0.5, 0.5, 1)
	elseif sUnitName == 'npc_dota_hero_medusa' then
		local unitHealth = GetEffectiveHealthFromArmor(hUnit:GetHealth() - hUnit:GetMana(), hUnit:GetArmor())
		local unitMaxHealth = hUnit:GetMaxHealth() - hUnit:GetMaxMana()
		local nHealth = RemapValClamped(unitHealth / unitMaxHealth, 0, 1, 0, 1) * 0.2 + RemapValClamped(botMP, 0, 0.75, 0, 1) * 0.8
		mul = RemapValClamped(nHealth, 0.5, 1, 0.5, 1)
	else
		botHP = ((GetEffectiveHealthFromArmor(hUnit:GetHealth(), hUnit:GetArmor())) / hUnit:GetMaxHealth()) + (hUnit:GetHealthRegen() * 5.0 / hUnit:GetMaxHealth())
		local nHealth = RemapValClamped(botHP, 0, 0.75, 0, 1) * 0.8 + RemapValClamped(botMP, 0, 1, 0, 1) * 0.2
		mul = RemapValClamped(nHealth, 0.5, 1, 0.5, 1)
	end

	return mul
end

local function GetUnitDisablePowerFactor(unit)
	if unit == nil or unit:IsNull() or not unit:IsAlive() then return 0 end
	local remDisable = 0
	local remSilence = 0
	local remDisarm = 0
	local nMods = (unit.NumModifiers and unit:NumModifiers()) or 0
	for i = 0, nMods - 1 do
		local mName = unit:GetModifierName(i) or ""
		local rem = unit:GetModifierRemainingDuration(i) or 0
		if rem > 0 then
			if string.find(mName, "stun") or string.find(mName, "hex") or string.find(mName, "sheep")
			or string.find(mName, "voodoo") or string.find(mName, "shackle") or string.find(mName, "bash")
			or string.find(mName, "black_hole") or string.find(mName, "chronosphere") or string.find(mName, "fiends_grip")
			or string.find(mName, "ravage") or string.find(mName, "dismember") or string.find(mName, "nightmare")
			or string.find(mName, "sleep") or string.find(mName, "cyclone") or string.find(mName, "eul")
			or string.find(mName, "reverse_polarity") or string.find(mName, "primal_roar") or string.find(mName, "winters_curse") then
				if rem > remDisable then remDisable = rem end
			elseif string.find(mName, "silence") or string.find(mName, "orchid") or string.find(mName, "bloodthorn")
			or string.find(mName, "doom") or string.find(mName, "static_storm") or string.find(mName, "smoke_screen")
			or string.find(mName, "gust") or string.find(mName, "last_word") then
				if rem > remSilence then remSilence = rem end
			elseif string.find(mName, "disarm") or string.find(mName, "halberd") or string.find(mName, "deafening_blast") then
				if rem > remDisarm then remDisarm = rem end
			end
		end
	end
	if remDisable <= 0 and (unit:IsStunned() or unit:IsHexed() or unit:IsNightmared()) then
		remDisable = 1.2
	end
	if remSilence <= 0 and unit:IsSilenced() then
		remSilence = 1.2
	end
	if remDisarm <= 0 and unit:IsDisarmed() then
		remDisarm = 1.2
	end

	-- Stunned / hexed >= 1s -> 0 effective combat power; < 1s -> linear recovery!
	if remDisable >= 1.0 then return 0.0 end
	local mul = (remDisable > 0) and (1.0 - remDisable) or 1.0

	-- Silenced: spell output drops to 0 (deadly for INT/caster/support heroes -> 0.20x; physical carries -> 0.62x)
	local dmg = (unit.GetAttackDamage and unit:GetAttackDamage()) or 70
	local lvl = (unit.GetLevel and unit:GetLevel()) or 1
	local isCaster = (unit.GetPrimaryAttribute and unit:GetPrimaryAttribute() == ATTRIBUTE_INTELLECT) or (dmg < 85 + lvl * 4.5)
	if remSilence > 0 then
		local silF = math.min(1.0, remSilence)
		local silFloor = isCaster and 0.20 or 0.62
		mul = mul * (1.0 - silF * (1.0 - silFloor))
	end
	if remDisarm > 0 and not isCaster then
		local disF = math.min(1.0, remDisarm)
		mul = mul * (1.0 - disF * 0.65)
	end
	return mul
end

-- Warning-free net worth lookup / fair enemy net worth estimation.
-- In Dota 2 server.dll (CDOTA_Bot_Script::GetNetWorth @ 0x1824dd730), calling GetNetWorth()
-- on a non-teammate prints a console warning ("... that is not a teammate!") and returns -1.
-- For teammates we use exact GetNetWorth(); for enemies we ONLY inspect visible slots 0..8,
-- visible consumed Scepter/Shard/Moon Shard upgrades, and public scoreboard KDA/level (never
-- peeking enemy stash 9..14 and never triggering C++ team/vision warnings).
function J.GetEstimatedNetWorth(unit)
	if unit == nil or unit:IsNull() then return 0 end

	if unit:GetTeam() == GetTeam() then
		local nw = (unit.GetNetWorth and unit:GetNetWorth()) or 0
		if nw >= 0 then
			return nw
		end
	end

	local invCost = 0
	if unit:CanBeSeen() then
		for slot = 0, 8 do
			local item = unit:GetItemInSlot(slot)
			if item ~= nil then
				local name = item:GetName()
				if name ~= nil then
					invCost = invCost + (GetItemCost(name) or 0)
				end
			end
		end
		if unit:HasModifier('modifier_item_ultimate_scepter_consumed') then
			invCost = invCost + 5800
		elseif unit:HasModifier('modifier_item_ultimate_scepter_consumed_alchemist') then
			invCost = invCost + 4200
		end
		if unit:HasModifier('modifier_item_aghanims_shard') then
			invCost = invCost + 1400
		end
		if unit:HasModifier('modifier_item_moon_shard_consumed') then
			invCost = invCost + 4000
		end
	end

	local level = (unit.GetLevel and unit:GetLevel()) or 1
	local dt = DotaTime()
	if dt <= 0 then
		return math.max(600, invCost)
	end

	local pid = unit.GetPlayerID and unit:GetPlayerID() or nil
	local kills = (pid ~= nil and GetHeroKills) and (GetHeroKills(pid) or 0) or 0
	local assists = (pid ~= nil and GetHeroAssists) and (GetHeroAssists(pid) or 0) or 0

	if invCost > 0 then
		-- Account realistically for unspent gold + courier/stash components + neutral items scaling with game clock
		local unspentEst = math.min(1250, 150 + level * 35 + math.floor(dt / 60) * 16)
		local lowFloor = 300 + level * 160 + kills * 180 + assists * 70
		return math.max(invCost + unspentEst, lowFloor)
	end

	return math.max(600, 450 + level * 320 + kills * 200 + assists * 80)
end

-- Dark Willow Shadow Realm attack discipline:
-- * WITH Aghanim's Scepter: NEVER hold attacks (attacks do NOT break Shadow Realm; every hit adds +360 magic dmg!).
-- * WITHOUT Aghanim's Scepter: DO NOT auto-attack early (breaks Shadow Realm immediately!); instead hug target
--   so Bedlam deals full orbit damage, releasing the charged shot only right before expiry (<= 0.65s),
--   on lethal 1-shot HP, or if target is escaping out of Bedlam reach!
function J.ShouldDarkWillowHoldShadowRealmAttack(bot, target)
	if bot == nil or bot:IsNull() or bot:GetUnitName() ~= 'npc_dota_hero_dark_willow' then
		return false
	end
	if not bot:HasModifier('modifier_dark_willow_shadow_realm_buff') then
		return false
	end
	if bot:HasScepter() then
		return false
	end
	if not J.IsValidHero(target) or J.IsSuspiciousIllusion(target) then
		return false
	end

	local realmRem = J.GetModifierTime(bot, 'modifier_dark_willow_shadow_realm_buff')
	if realmRem <= 0.65 then
		return false
	end

	local sr = bot:GetAbilityByName('dark_willow_shadow_realm')
	local srLevel = (sr ~= nil and sr:GetLevel()) or 1
	local maxBonus = ({ 120, 200, 280, 360 })[srLevel] or 360
	local totalDur = (sr ~= nil and sr:GetSpecialValueFloat('duration')) or 5.0
	if totalDur <= 0 then totalDur = 5.0 end
	local elapsed = math.max(0, totalDur - realmRem)
	local chargeFrac = math.min(1.0, elapsed / 3.5)
	local estMagic = target:GetActualIncomingDamage(maxBonus * chargeFrac, DAMAGE_TYPE_MAGICAL)
	local estPhys = target:GetActualIncomingDamage(bot:GetAttackDamage(), DAMAGE_TYPE_PHYSICAL)
	if target:GetHealth() <= (estMagic + estPhys) * 0.92 then
		return false
	end

	local dist = GetUnitToUnitDistance(bot, target)
	if not bot:HasModifier('modifier_dark_willow_bedlam') and dist > 560 and realmRem <= 2.2 then
		return false
	end

	return true
end

function J.WeAreStronger(bot, nRadius)
	local cacheKey = 'WeAreStronger'..tostring(bot)..'-'..tostring(nRadius)
	local cachedVar = J.Utils.GetCachedVars(cacheKey, 0.35)
	if cachedVar ~= nil then return cachedVar end

	local tAllyHeroes = {}
	local tEnemyHeroes = {}
	local ourPower = 0
	local ourPowerRaw = 0
	local enemyPower = 0
	local botHealthRegen =  bot:GetHealthRegen() * 2.0

	for _, unit in pairs(GetUnitList(UNIT_LIST_ALL)) do
		if J.IsValidHero(unit)
		and GetUnitToUnitDistance(bot, unit) <= nRadius
		and J.GetHP(unit) > 0.1
		and not unit:HasModifier('modifier_necrolyte_reapers_scythe')
		and not unit:HasModifier('modifier_dazzle_nothl_projection_physical_body_debuff')
		and not unit:HasModifier('modifier_skeleton_king_reincarnation_scepter_active')
		and not unit:HasModifier('modifier_item_helm_of_the_undying_active')
		and not unit:HasModifier('modifier_teleporting')
		and unit:GetTeam() ~= TEAM_NEUTRAL
		and unit:GetTeam() ~= TEAM_NONE
		then
			local sUnitName = unit:GetUnitName()
			local fMul = GetHealthMultiplier(unit) * GetUnitDisablePowerFactor(unit)
			local fMul_Illusion = RemapValClamped(J.GetHP(unit), 0.25, 1, 0, 1)

			if GetTeam() == unit:GetTeam() then
				if not unit:HasModifier('modifier_arc_warden_tempest_double')
				and J.IsSuspiciousIllusion(unit)
				then
					local nDamage = GetUnitAttackDamage(unit, 5.0, true)
					if nDamage then
						ourPower = ourPower + (math.log(1 + unit:GetOffensivePower())) * ((math.sqrt(Max(0, nDamage)))) * fMul_Illusion
						ourPowerRaw = ourPowerRaw + (math.log(1 + unit:GetRawOffensivePower())) * (math.sqrt(Max(0, nDamage))) * fMul_Illusion
					end
				else
					if not J.IsMeepoClone(unit)
					and not string.find(sUnitName, 'lone_druid_bear')
					and not unit:HasModifier('modifier_item_helm_of_the_undying_active')
					then
						table.insert(tAllyHeroes, unit)
					end
					local nwA = J.GetEstimatedNetWorth(unit)
					local lvMulA = 0.70 + 0.04 * (unit:GetLevel() or 1)
					local econFactorA = math.sqrt((nwA + 1500) / 3000) * lvMulA
					ourPower = ourPower + (math.log(1 + unit:GetOffensivePower())) * (math.sqrt(unit:GetAttackDamage() * unit:GetAttackSpeed() * 5)) * fMul * econFactorA
					ourPowerRaw = ourPowerRaw + (math.log(1 + unit:GetRawOffensivePower())) * (math.sqrt(Max(0, unit:GetAttackDamage() * unit:GetAttackSpeed() * 5))) * fMul * econFactorA
				end
			else
				if not unit:HasModifier('modifier_arc_warden_tempest_double')
				and J.IsSuspiciousIllusion(unit)
				then
					local nDamage = GetUnitAttackDamage(unit, 5.0, true)
					if nDamage then
						enemyPower = enemyPower + (math.log(1 + unit:GetRawOffensivePower())) * (math.sqrt(Max(0, nDamage))) * fMul_Illusion
					end
				else
					if not J.IsMeepoClone(unit)
					and not string.find(sUnitName, 'lone_druid_bear')
					and not unit:HasModifier('modifier_item_helm_of_the_undying_active')
					then
						table.insert(tEnemyHeroes, unit)
					end
					local nwE = J.GetEstimatedNetWorth(unit)
					local lvMulE = 0.70 + 0.04 * (unit:GetLevel() or 1)
					local econFactorE = math.sqrt((nwE + 1500) / 3000) * lvMulE
					enemyPower = enemyPower + (math.log(1 + unit:GetRawOffensivePower())) * (math.sqrt(Max(0, unit:GetAttackDamage() * unit:GetAttackSpeed() * 5))) * fMul * econFactorE
				end
			end
		end
	end

	local nAllyTowers = bot:GetNearbyTowers(600, false)
	if J.IsValidBuilding(nAllyTowers[1]) then
		if nAllyTowers[1]:HasModifier('modifier_fountain_glyph') then
			local power = #nAllyTowers * (math.sqrt(Max(0, nAllyTowers[1]:GetAttackDamage() * nAllyTowers[1]:GetAttackSpeed() * 5.0 * 2)))
			ourPower = ourPower + power
			ourPowerRaw = ourPowerRaw + power
		else
			local power = #nAllyTowers * (math.sqrt(Max(0, nAllyTowers[1]:GetAttackDamage() * nAllyTowers[1]:GetAttackSpeed() * 5.0)))
			ourPower = ourPower + power
			ourPowerRaw = ourPowerRaw + power
		end
	end

	local nEnemyTowers = bot:GetNearbyTowers(600, true)
	if J.IsValidBuilding(nEnemyTowers[1]) then
		if nEnemyTowers[1]:HasModifier('modifier_fountain_glyph') then
			local power = #nEnemyTowers * (math.sqrt(Max(0, nEnemyTowers[1]:GetAttackDamage() * nEnemyTowers[1]:GetAttackSpeed() * 5.0 * 2)))
			enemyPower = enemyPower + power
		else
			local power = #nEnemyTowers * (math.sqrt(Max(0, nEnemyTowers[1]:GetAttackDamage() * nEnemyTowers[1]:GetAttackSpeed() * 5.0)))
			enemyPower = enemyPower + power
		end
	end

	-- Numbers / chain-CC advantage multiplier (outnumbering by 1+ enables chain-stuns)
	if #tAllyHeroes > #tEnemyHeroes and #tEnemyHeroes >= 1 then
		local numMul = 1.0 + 0.20 * math.min(#tAllyHeroes - #tEnemyHeroes, 3)
		ourPower = ourPower * numMul
		ourPowerRaw = ourPowerRaw * numMul
	elseif #tEnemyHeroes > #tAllyHeroes and #tAllyHeroes >= 1 then
		local numMul = 1.0 + 0.20 * math.min(#tEnemyHeroes - #tAllyHeroes, 3)
		enemyPower = enemyPower * numMul
	end

	if not J.IsEarlyGame() and J.IsInTeamFight(bot, 1600) and #tAllyHeroes >= #tEnemyHeroes then
		local vTeamFightLocation = J.GetTeamFightLocation(bot)
		if vTeamFightLocation ~= nil and (J.IsHumanInLoc(vTeamFightLocation, 1200) or #tAllyHeroes > #tEnemyHeroes) then
			ourPower = ourPower * 1.20
			ourPowerRaw = ourPowerRaw * 1.20
		end
	end

	local res = ourPowerRaw > enemyPower
	J.Utils.SetCachedVars(cacheKey, res)
	return res
end

function J.GetArmorReducers(hero)
	local reducedArmor = 0

	-- Items (Passives for now)
	if J.HasItem(hero, "item_desolator")
	and (hero:GetItemInSlot (6) ~= "item_desolator" or hero:GetItemInSlot(7) ~= "item_desolator" or hero:GetItemInSlot(8) ~= "item_desolator")
	then
		reducedArmor = reducedArmor + 6
	end

	if J.HasItem(hero, "item_assault")
	and (hero:GetItemInSlot (6) ~= "item_assault" or hero:GetItemInSlot(7) ~= "item_assault" or hero:GetItemInSlot(8) ~= "item_assault")
	then
		reducedArmor = reducedArmor + 5
	end

	if J.HasItem(hero, "item_blight_stone")
	and (hero:GetItemInSlot (6) ~= "item_blight_stone" or hero:GetItemInSlot(7) ~= "item_blight_stone" or hero:GetItemInSlot(8) ~= "item_blight_stone")
	then
		reducedArmor = reducedArmor + 2
	end

	-- Abilities (Passives for now)
	local NevermoreDarkLord = hero:GetAbilityByName("nevermore_dark_lord")
	if hero:GetUnitName() == "npc_dota_hero_nevermore"
	and NevermoreDarkLord ~= nil
	and NevermoreDarkLord:GetLevel() > 0
	then
		reducedArmor = reducedArmor + NevermoreDarkLord:GetSpecialValueInt("presence_armor_reduction")
	end

	local NagaSirenRiptide = hero:GetAbilityByName("naga_siren_rip_tide")
	if hero:GetUnitName() == "npc_dota_hero_naga_siren"
	and NagaSirenRiptide ~= nil
	and NagaSirenRiptide:GetLevel() > 0 then
		reducedArmor = reducedArmor + NagaSirenRiptide:GetSpecialValueInt("armor_reduction")
	end

	return reducedArmor
end

local killTime = 0.0
local roshKillCount = 0
function J.IsRoshanAlive()
	local apiKill = GetRoshanKillTime()
	if apiKill > killTime
	then
		killTime = apiKill
		roshKillCount = roshKillCount + 1
	end

	if apiKill == 0 then
		return true
	end

	-- If a live Roshan unit is directly visible in the pit, immediately report alive (handles early random spawns!)
	for _, c in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS) or {}) do
		if c ~= nil and not c:IsNull() and c:IsAlive() and string.find(c:GetUnitName() or '', 'roshan') ~= nil then
			return true
		end
	end

	-- Patch 7.42 Roshan respawn ceilings:
	--   Normal: 8:00-11:00 (660s ceiling)
	--   Turbo : 1st death 4:00-5:30 (330s), 2nd 3:30-5:00 (300s), 3rd 3:00-4:30 (270s), min cap 2:30-4:00 (240s)
	local maxRespawn = 11 * 60
	if J.IsModeTurbo() then
		local kills = math.max(1, roshKillCount)
		maxRespawn = math.max(4 * 60, (5.5 * 60) - 30 * (kills - 1))
	end

	if DotaTime() - killTime > maxRespawn
	then
		return true
	end

	return false
end

function J.HasEnoughDPSForRoshan(heroes)
    local DPS = 0
    local DPSThreshold = 0
    local plannedTimeToKill = 60

    -- Roshan Stats
    local baseHealth = 6000
    local baseArmor = 30
    local armorPerInterval = 0.375
    local maxHealthBonusPerInterval = 130 * 2

    local roshanHealth = baseHealth + maxHealthBonusPerInterval * math.floor(DotaTime() / 60)

    for _, h in pairs(heroes) do
        local roshanArmor = baseArmor + armorPerInterval * math.floor(DotaTime() / 60) - J.GetArmorReducers(h)

        -- Only right click damage for now
        local attackDamage = h:GetAttackDamage()
        local attackSpeed = h:GetAttackSpeed()

        local dps = attackDamage * attackSpeed * (1 - roshanArmor / (roshanArmor + 20))
        DPS = DPS + dps
    end

    DPS =  DPS / #heroes

    DPSThreshold = roshanHealth / plannedTimeToKill
    return DPS >= DPSThreshold
end

function J.GetTotalEstimatedDamageToTarget(nUnits, target)
	local dmg = 0

	for _, unit in pairs(nUnits)
	do
		if J.IsValid(unit)
		and J.IsValid(target)
		and not J.IsSuspiciousIllusion(unit)
		then
			dmg = dmg + unit:GetEstimatedDamageToTarget(true, target, 5, DAMAGE_TYPE_ALL)
		end
	end

	return dmg
end

function J.GetManaAfter(manaCost)
	local bot = GetBot()
	return (bot:GetMana() - manaCost) / bot:GetMaxMana()
end
function J.GetHealthAfter(hpCost)
	local bot = GetBot()
	return (bot:GetHealth() - hpCost) / bot:GetMaxHealth()
end

function J.GetCreepListAroundTargetCanKill(target, nRadius, damage, bEnemy, bNeutral, bLaneCreep)
	if nRadius > 1600 then nRadius = 1600 end
	local creepList = {}

	if target ~= nil
	then
		if bNeutral
		then
			for _, creep in pairs(GetUnitList(UNIT_LIST_NEUTRAL_CREEPS))
			do
				if J.IsValid(creep)
				and target ~= creep
				and GetUnitToUnitDistance(target, creep) <= nRadius
				and creep:GetHealth() <= damage
				then
					table.insert(creepList, creep)
				end
			end
		elseif bLaneCreep
		then
			local unitList = GetUnitList(UNIT_LIST_ALLIED_CREEPS)
			if bEnemy
			then
				unitList = GetUnitList(UNIT_LIST_ENEMY_CREEPS)
			end

			for _, creep in pairs(unitList)
			do
				if J.IsValid(creep)
				and target ~= creep
				and GetUnitToUnitDistance(target, creep) <= nRadius
				and creep:GetHealth() <= damage
				then
					table.insert(creepList, creep)
				end
			end
		else
			local unitList = GetUnitList(UNIT_LIST_ALLIED_CREEPS)
			if bEnemy
			then
				unitList = GetUnitList(UNIT_LIST_ENEMY_CREEPS)
			end

			for _, creep in pairs(unitList)
			do
				if J.IsValid(creep)
				and target ~= creep
				and GetUnitToUnitDistance(target, creep) <= nRadius
				and creep:GetHealth() <= damage
				then
					table.insert(creepList, creep)
				end
			end

			unitList = GetUnitList(UNIT_LIST_NEUTRAL_CREEPS)
			for _, creep in pairs(unitList)
			do
				if J.IsValid(creep)
				and target ~= creep
				and GetUnitToUnitDistance(target, creep) <= nRadius
				and creep:GetHealth() <= damage
				then
					table.insert(creepList, creep)
				end
			end			
		end
	end

	return creepList
end

end

return M
