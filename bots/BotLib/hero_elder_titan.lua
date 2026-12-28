local X             = {}
local bot           = GetBot()

local J             = require( GetScriptDirectory()..'/FunLib/jmz_func' )
local Minion        = dofile( GetScriptDirectory()..'/FunLib/aba_minion' )
local sTalentList   = J.Skill.GetTalentList( bot )
local sAbilityList  = J.Skill.GetAbilityList( bot )
local sRole   = J.Item.GetRoleItemsBuyList( bot )

local tTalentTreeList = {
	{--pos4,5
	['t25'] = {0, 10},
	['t20'] = {10, 0},
	['t15'] = {0, 10},
	['t10'] = {10, 0},
},
	{--pos1,3
	['t25'] = {0, 10},
	['t20'] = {0, 10},
	['t15'] = {10, 0},
	['t10'] = {10, 0},
}
}

local tAllAbilityBuildList = {
    {2,3,2,3,2,3,2,3,6,1,1,1,1,6,6},--pos1,2
    {2,1,2,3,2,6,1,2,3,3,6,3,1,1,6},--pos3
    {2,1,1,2,1,6,1,2,2,3,6,3,3,3,6},--pos4,5
}


local nAbilityBuildList
local nTalentBuildList

if sRole == "pos_1" or sRole == "pos_2"
then
    nAbilityBuildList   = tAllAbilityBuildList[1]
elseif sRole == "pos_3"
then
    nAbilityBuildList   = tAllAbilityBuildList[2]
else
    nAbilityBuildList   = tAllAbilityBuildList[3]
end

if sRole == "pos_1" or sRole == "pos_2" or sRole == "pos_3"
then
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[2])
else
    nTalentBuildList    = J.Skill.GetTalentBuild(tTalentTreeList[1])
end

local sRoleItemsBuyList = {}

sRoleItemsBuyList['pos_1'] = {
	"item_tango",
	"item_quelling_blade",
	"item_double_branches",
	"item_circlet",
	"item_gauntlets",
	"item_bracer",
	"item_magic_wand",
	"item_phase_boots",
	"item_echo_sabre",
	"item_ultimate_scepter",
	"item_black_king_bar",
	"item_harpoon",
	"item_greater_crit",
	"item_ultimate_scepter_2",
	"item_abyssal_blade",
	"item_assault",
	"item_travel_boots",
	"item_travel_boots_2",
	"item_aghanims_shard",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_3'] = {
	"item_tango",
	"item_quelling_blade",
	"item_double_branches",
	"item_circlet",
	"item_gauntlets",
	"item_bracer",
	"item_magic_wand",
	"item_phase_boots",
	"item_echo_sabre",
	"item_crimson_guard",
	"item_ultimate_scepter",
	"item_harpoon",
	"item_black_king_bar",
	"item_ultimate_scepter_2",
	"item_assault",
	"item_shivas_guard",
	"item_travel_boots",
	"item_travel_boots_2",
	"item_aghanims_shard",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_2'] = sRoleItemsBuyList['pos_1']

sRoleItemsBuyList['pos_4'] = {
	"item_priest_outfit",
	"item_mekansm",
	"item_glimmer_cape",
	"item_guardian_greaves",
	"item_spirit_vessel",
	"item_lotus_orb",
	"item_ultimate_scepter",
	"item_shivas_guard",
	"item_ultimate_scepter_2",
	"item_sheepstick",
	"item_aghanims_shard",
	"item_moon_shard",
}

sRoleItemsBuyList['pos_5'] = {
	"item_mage_outfit",
	"item_glimmer_cape",
	"item_pavise",
	"item_solar_crest",
	"item_boots_of_bearing",
	"item_lotus_orb",
	"item_pipe",
	"item_ultimate_scepter",
	"item_ultimate_scepter_2",
	"item_sheepstick",
	"item_aghanims_shard",
	"item_moon_shard",
}

X['sBuyList'] = sRoleItemsBuyList[sRole]

X['sSellList'] = {
	"item_echo_sabre",
	"item_quelling_blade",

	"item_echo_sabre",
	"item_bracer",

	"item_crimson_guard",
	"item_quelling_blade",

	"item_crimson_guard",
	"item_bracer",

	"item_solar_crest",
	"item_null_talisman",

	"item_lotus_orb",
	"item_magic_wand",
}


if J.Role.IsPvNMode() or J.Role.IsAllShadow() then X['sBuyList'], X['sSellList'] = { 'PvN_antimage' }, {} end

nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] = J.SetUserHeroInit( nAbilityBuildList, nTalentBuildList, X['sBuyList'], X['sSellList'] )

X['sSkillList'] = J.Skill.GetSkillList( sAbilityList, nAbilityBuildList, sTalentList, nTalentBuildList )

X['bDeafaultAbility'] = false
X['bDeafaultItem'] = false

local EchoStomp             = bot:GetAbilityByName('elder_titan_echo_stomp')
local AstralSpirit          = bot:GetAbilityByName('elder_titan_ancestral_spirit')
local ReturnAstralSpirit    = bot:GetAbilityByName('elder_titan_return_spirit')
local NaturalOrder          = bot:GetAbilityByName('elder_titan_natural_order')
local EarthSplitter         = bot:GetAbilityByName('elder_titan_earth_splitter')

local botTarget
local nEnemyHeroes, nAllyHeroes

local touchedUnits = {}
local touchedHeroes = {}
local touchedCreeps = {}
local AstralSpiritCastTime = 0
local lastSpiritMoveTime = 0
bot.theAstralSpirit = nil

local SPIRIT_TOUCH_DISTANCE = 200
local SPIRIT_MOVE_THROTTLE = 0.18
local SPIRIT_MAX_RETURN_TIME = 3.5

-- Forward declarations for local helpers
local SpiritShouldBeAvailable
local UpdateSpiritTouchedUnits
local GetNextSpiritMoveLocation
local ConsiderAstralSpirit
local ConsiderEarthSplitter
local ConsiderReturnMinion
local ConsiderEchoStomp

-- Helper: check if enemy is in Chronosphere or Black Hole
local function IsInChronoOrBlackHole(enemy)
	return enemy:HasModifier('modifier_faceless_void_chronosphere_freeze')
		or enemy:HasModifier('modifier_enigma_black_hole_pull')
end

-- Helper: check if enemy is in Chrono/BH with enough remaining duration for combo
local function IsInChronoOrBlackHoleWithDuration(enemy, minDuration)
	local modifiers = {
		'modifier_faceless_void_chronosphere_freeze',
		'modifier_enigma_black_hole_pull',
	}
	for _, modName in pairs(modifiers) do
		local modIdx = enemy:GetModifierByName(modName)
		if modIdx ~= -1 then
			local remaining = enemy:GetModifierRemainingDuration(modIdx)
			if remaining >= minDuration then
				return true
			end
		end
	end
	return false
end

local function IsEchoStompActive()
	return (EchoStomp ~= nil and not EchoStomp:IsNull() and EchoStomp:IsInAbilityPhase())
		or bot:IsChanneling()
end

SpiritShouldBeAvailable = function()
	return (ReturnAstralSpirit ~= nil and not ReturnAstralSpirit:IsNull() and not ReturnAstralSpirit:IsHidden())
		and ReturnAstralSpirit:GetCooldownTimeRemaining() == 0
end

UpdateSpiritTouchedUnits = function(hSpirit)
	if hSpirit == nil or hSpirit:IsNull() or not hSpirit:IsAlive() then return end

	local vSpiritLoc = hSpirit:GetLocation()
	local nNearbyHeroes = J.GetEnemiesNearLoc(vSpiritLoc, 1600)
	for _, enemy in pairs(nNearbyHeroes) do
		if J.IsValidHero(enemy)
		and not J.Utils.HasValue(touchedHeroes, enemy)
		and J.Utils.GetLocationToLocationDistance(vSpiritLoc, enemy:GetLocation()) <= SPIRIT_TOUCH_DISTANCE
		then
			table.insert(touchedHeroes, enemy)
			if not J.Utils.HasValue(touchedUnits, enemy) then
				table.insert(touchedUnits, enemy)
			end
		end
	end

	local nNearbyCreeps = hSpirit:GetNearbyCreeps(1200, true)
	if nNearbyCreeps == nil or #nNearbyCreeps == 0 then
		nNearbyCreeps = bot:GetNearbyCreeps(1600, true)
	end
	if nNearbyCreeps ~= nil then
		for _, creep in pairs(nNearbyCreeps) do
			if J.IsValid(creep)
			and not J.Utils.HasValue(touchedCreeps, creep)
			and J.Utils.GetLocationToLocationDistance(vSpiritLoc, creep:GetLocation()) <= SPIRIT_TOUCH_DISTANCE
			then
				table.insert(touchedCreeps, creep)
				if not J.Utils.HasValue(touchedUnits, creep) then
					table.insert(touchedUnits, creep)
				end
			end
		end
	end
end

GetNextSpiritMoveLocation = function(hSpirit)
	if hSpirit == nil or hSpirit:IsNull() or not hSpirit:IsAlive() then return nil end

	local vSpiritLoc = hSpirit:GetLocation()

	-- Prioritize closest untouched enemy hero first
	local bestHeroLoc = nil
	local bestHeroDist = math.huge
	local nNearbyHeroes = J.GetEnemiesNearLoc(vSpiritLoc, 1400)
	for _, enemy in pairs(nNearbyHeroes) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and not J.Utils.HasValue(touchedHeroes, enemy)
		then
			local dist = J.Utils.GetLocationToLocationDistance(vSpiritLoc, enemy:GetLocation())
			if dist > SPIRIT_TOUCH_DISTANCE and dist < bestHeroDist then
				bestHeroDist = dist
				bestHeroLoc = enemy:GetLocation()
			end
		end
	end
	if bestHeroLoc ~= nil then
		return bestHeroLoc
	end

	-- During laning, Support (pos 4/5) yields enemy lane creeps when an allied Core is nearby
	if J.IsLaning(bot) and J.IsInLaningPhase()
	and not J.IsCore(bot)
	and J.IsThereNonSelfCoreNearby(1200)
	then
		return nil
	end

	-- Then sweep closest untouched enemy creeps near the spirit
	local bestCreepLoc = nil
	local bestCreepDist = math.huge
	local nNearbyCreeps = hSpirit:GetNearbyCreeps(1000, true)
	if nNearbyCreeps == nil or #nNearbyCreeps == 0 then
		nNearbyCreeps = bot:GetNearbyCreeps(1600, true)
	end
	if nNearbyCreeps ~= nil then
		for _, creep in pairs(nNearbyCreeps) do
			if J.IsValid(creep)
			and not J.Utils.HasValue(touchedCreeps, creep)
			then
				local dist = J.Utils.GetLocationToLocationDistance(vSpiritLoc, creep:GetLocation())
				if dist > SPIRIT_TOUCH_DISTANCE and dist <= 1000 and dist < bestCreepDist then
					bestCreepDist = dist
					bestCreepLoc = creep:GetLocation()
				end
			end
		end
	end

	return bestCreepLoc
end

function X.MinionThink(hMinionUnit)
	if hMinionUnit == nil or hMinionUnit:IsNull() or not hMinionUnit:IsAlive() then return end

	-- Re-fetch ability handles each tick
	EchoStomp          = bot:GetAbilityByName('elder_titan_echo_stomp')
	ReturnAstralSpirit = bot:GetAbilityByName('elder_titan_return_spirit')
	EarthSplitter      = bot:GetAbilityByName('elder_titan_earth_splitter')

	if J.Utils.IsUnitWithName(hMinionUnit, 'elder_titan_ancestral_spirit') then
		if SpiritShouldBeAvailable() then
			if bot.theAstralSpirit ~= hMinionUnit then
				bot.theAstralSpirit = hMinionUnit
				touchedUnits = {}
				touchedHeroes = {}
				touchedCreeps = {}
				AstralSpiritCastTime = DotaTime()
				lastSpiritMoveTime = 0
			end

			-- Refresh combat context in case MinionThink runs before SkillsComplement
			nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true)
			nAllyHeroes = J.GetNearbyHeroes(bot, 1600, false)
			botTarget = J.GetProperTarget(bot)

			UpdateSpiritTouchedUnits(hMinionUnit)

			-- Never interrupt an active Echo Stomp channel/phase or return mid-stomp
			if IsEchoStompActive() then return end

			if not (J.CanNotUseAbility(bot) or bot:IsChanneling() or bot:IsCastingAbility() or bot:IsUsingAbility())
			and not (hMinionUnit:IsUsingAbility() or hMinionUnit:IsCastingAbility())
			then
				if ConsiderEchoStomp(bot.theAstralSpirit) > 0 then
					bot:Action_UseAbility(EchoStomp)
					return
				end

				if J.CanCastAbility(ReturnAstralSpirit) and ConsiderReturnMinion(hMinionUnit) > 0 then
					bot:Action_UseAbility(ReturnAstralSpirit)
					return
				end
			end

			-- Move spirit directly via minion action (throttled) so hero auto-attacks are never canceled
			local now = DotaTime()
			if now - lastSpiritMoveTime >= SPIRIT_MOVE_THROTTLE then
				local targetLoc = GetNextSpiritMoveLocation(hMinionUnit)
				if targetLoc ~= nil then
					hMinionUnit:Action_MoveToLocation(targetLoc)
					lastSpiritMoveTime = now
				end
			end
		end
		return
	end

	Minion.MinionThink(hMinionUnit)
end

function X.SkillsComplement()
	-- Early-cancel wasted Echo Stomp channel if no valid enemy hero (or farming creep) remains near bot or spirit
	if bot:IsAlive()
	and not bot:IsStunned()
	and not bot:IsHexed()
	and not bot:IsSilenced()
	and bot:IsChanneling()
	then
		EchoStomp = bot:GetAbilityByName('elder_titan_echo_stomp')
		local activeAb = bot:GetCurrentActiveAbility()
		if activeAb ~= nil and not activeAb:IsNull() and activeAb:GetName() == 'elder_titan_echo_stomp' then
			local nRadius = (EchoStomp ~= nil and not EchoStomp:IsNull()) and EchoStomp:GetSpecialValueInt('radius') or 475
			if nRadius == nil or nRadius <= 0 then nRadius = 475 end
			local nCheckRadius = nRadius + 100
			local vBotLoc = bot:GetLocation()
			local bHasSpirit = bot.theAstralSpirit ~= nil
				and not bot.theAstralSpirit:IsNull()
				and bot.theAstralSpirit:IsAlive()
			local vSpiritLoc = bHasSpirit and bot.theAstralSpirit:GetLocation() or nil

			local bHasValidTarget = false
			local nNearBotEnemies = J.GetEnemiesNearLoc(vBotLoc, nCheckRadius)
			for _, npcEnemy in pairs(nNearBotEnemies) do
				if J.IsValidHero(npcEnemy) and J.CanCastOnNonMagicImmune(npcEnemy) then
					bHasValidTarget = true
					break
				end
			end

			if not bHasValidTarget and vSpiritLoc ~= nil then
				local nNearSpiritEnemies = J.GetEnemiesNearLoc(vSpiritLoc, nCheckRadius)
				for _, npcEnemy in pairs(nNearSpiritEnemies) do
					if J.IsValidHero(npcEnemy) and J.CanCastOnNonMagicImmune(npcEnemy) then
						bHasValidTarget = true
						break
					end
				end
			end

			if not bHasValidTarget and J.IsFarming(bot) then
				local nSearchRange = bHasSpirit and 1600 or math.min(nCheckRadius, 1600)
				local nNeutrals = bot:GetNearbyNeutralCreeps(nSearchRange)
				if nNeutrals ~= nil then
					for _, creep in pairs(nNeutrals) do
						if J.IsValid(creep) and J.CanBeAttacked(creep) then
							local vCreepLoc = creep:GetLocation()
							if J.Utils.GetLocationToLocationDistance(vBotLoc, vCreepLoc) <= nCheckRadius
							or (vSpiritLoc ~= nil and J.Utils.GetLocationToLocationDistance(vSpiritLoc, vCreepLoc) <= nCheckRadius)
							then
								bHasValidTarget = true
								break
							end
						end
					end
				end
				if not bHasValidTarget then
					local nLaneCreeps = bot:GetNearbyLaneCreeps(nSearchRange, true)
					if nLaneCreeps ~= nil then
						for _, creep in pairs(nLaneCreeps) do
							if J.IsValid(creep) and J.CanBeAttacked(creep) then
								local vCreepLoc = creep:GetLocation()
								if J.Utils.GetLocationToLocationDistance(vBotLoc, vCreepLoc) <= nCheckRadius
								or (vSpiritLoc ~= nil and J.Utils.GetLocationToLocationDistance(vSpiritLoc, vCreepLoc) <= nCheckRadius)
								then
									bHasValidTarget = true
									break
								end
							end
						end
					end
				end
			end

			if not bHasValidTarget then
				bot:Action_ClearActions(true)
				return
			end
		end
	end

	if J.CanNotUseAbility(bot) or bot:IsCastingAbility() or bot:IsChanneling() then return end

	-- Re-fetch ability handles each tick
	EchoStomp          = bot:GetAbilityByName('elder_titan_echo_stomp')
	AstralSpirit       = bot:GetAbilityByName('elder_titan_ancestral_spirit')
	ReturnAstralSpirit = bot:GetAbilityByName('elder_titan_return_spirit')
	NaturalOrder       = bot:GetAbilityByName('elder_titan_natural_order')
	EarthSplitter      = bot:GetAbilityByName('elder_titan_earth_splitter')

	-- Clear stale spirit reference if it is no longer active
	if bot.theAstralSpirit ~= nil and (bot.theAstralSpirit:IsNull() or not bot.theAstralSpirit:IsAlive() or not SpiritShouldBeAvailable()) then
		bot.theAstralSpirit = nil
	end

	-- Cache per-tick variables
	nEnemyHeroes = J.GetNearbyHeroes(bot, 1600, true)
	nAllyHeroes = J.GetNearbyHeroes(bot, 1600, false)

	botTarget = J.GetProperTarget(bot)

	if ConsiderEchoStomp(bot) > 0 then
		bot:Action_UseAbility(EchoStomp)
		return
	end

	local AstralSpiritDesire, AstralSpiritLocation = ConsiderAstralSpirit()
	if AstralSpiritDesire > 0 then
		J.SetQueuePtToINT(bot, false)
		touchedUnits = {}
		touchedHeroes = {}
		touchedCreeps = {}
		AstralSpiritCastTime = DotaTime()
		lastSpiritMoveTime = 0
		bot:ActionQueue_UseAbilityOnLocation(AstralSpirit, AstralSpiritLocation)
		return
	end

	local EarthSplitterDesire, EarthSplitterLocation = ConsiderEarthSplitter()
	if EarthSplitterDesire > 0 then
		J.SetQueuePtToINT(bot, false)
		bot:ActionQueue_UseAbilityOnLocation(EarthSplitter, EarthSplitterLocation)
		return
	end
end

ConsiderAstralSpirit = function()
	if not J.CanCastAbility(AstralSpirit) then return BOT_ACTION_DESIRE_NONE end
	if bot:IsUsingAbility() or bot:IsCastingAbility() then return BOT_ACTION_DESIRE_NONE end

	local bInFight = J.IsInTeamFight(bot, 1600) or J.IsGoingOnSomeone(bot)
	if bot:HasModifier('modifier_elder_titan_ancestral_spirit_buff') then
		if SpiritShouldBeAvailable() then
			return BOT_ACTION_DESIRE_NONE
		end
		if not bInFight and J.GetModifierTime(bot, 'modifier_elder_titan_ancestral_spirit_buff') > 4.0 then
			return BOT_ACTION_DESIRE_NONE
		end
	end

	local nCastRange = J.GetProperCastRange(false, bot, AstralSpirit:GetCastRange())
	local nRadius = AstralSpirit:GetSpecialValueInt('radius')
	if nRadius == nil or nRadius <= 0 then nRadius = 275 end
	local fMana = J.GetMP(bot)

	-- Teamfight / Engage: hit >= 2 heroes or >= 1 valid botTarget in range
	if bInFight then
		local locationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
		if locationAoE.count >= 2 then
			return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
		end
		if J.IsValidHero(botTarget) and J.IsInRange(bot, botTarget, nCastRange) then
			return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
		end
	end

	-- Laning: harass enemy hero (or hero + creeps) and secure priority creeps
	if J.IsLaning(bot) and fMana > 0.35 then
		local locationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
		if locationAoE.count >= 2 then
			return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
		end

		-- Secure killable ranged / siege / flagbearer creeps (Core, or Support when no allied Core is nearby)
		if fMana > 0.45 and (J.IsCore(bot) or not J.IsThereNonSelfCoreNearby(1200)) then
			local nPassDamage = AstralSpirit:GetSpecialValueInt('pass_damage') or 0
			local nCastPoint = AstralSpirit:GetCastPoint() or 0.4
			if nPassDamage > 0 then
				local nEnemyLaneCreeps = bot:GetNearbyLaneCreeps(math.min(nCastRange, 1600), true)
				if nEnemyLaneCreeps ~= nil then
					for _, creep in pairs(nEnemyLaneCreeps) do
						if J.IsValid(creep)
						and J.CanBeAttacked(creep)
						and not creep:HasModifier('modifier_fountain_glyph')
						and (J.IsKeyWordUnit('ranged', creep)
							or J.IsKeyWordUnit('siege', creep)
							or J.IsKeyWordUnit('flagbearer', creep))
						and J.WillKillTarget(creep, nPassDamage, DAMAGE_TYPE_MAGICAL, nCastPoint)
						then
							return BOT_ACTION_DESIRE_HIGH, creep:GetLocation()
						end
					end
				end
			end
		end

		for _, npcEnemy in pairs(nEnemyHeroes) do
			if J.IsValidHero(npcEnemy)
			and not J.IsSuspiciousIllusion(npcEnemy)
			and J.IsInRange(bot, npcEnemy, nCastRange)
			then
				return BOT_ACTION_DESIRE_MODERATE, npcEnemy:GetLocation()
			end
		end
	end

	-- Farming: trust Desire-layer authorization for all 5 roles (2+ neutral creeps or 3+ lane creeps)
	if J.IsFarming(bot) and fMana > 0.40 then
		local locationAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
		if locationAoE.count >= 3 then
			return BOT_ACTION_DESIRE_MODERATE, locationAoE.targetloc
		end

		local nSearchRange = math.min(nCastRange, 1600)
		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nSearchRange)
		if nNeutralCreeps ~= nil and #nNeutralCreeps >= 2 then
			local hValidNeutrals = {}
			for _, creep in pairs(nNeutralCreeps) do
				if J.IsValid(creep) and J.CanBeAttacked(creep) then
					table.insert(hValidNeutrals, creep)
				end
			end
			if #hValidNeutrals >= 2 then
				return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(hValidNeutrals)
			end
		end

		local nLaneCreeps = bot:GetNearbyLaneCreeps(nSearchRange, true)
		if nLaneCreeps ~= nil and #nLaneCreeps >= 3 then
			local hValidLaneCreeps = {}
			for _, creep in pairs(nLaneCreeps) do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				then
					table.insert(hValidLaneCreeps, creep)
				end
			end
			if #hValidLaneCreeps >= 3 then
				return BOT_ACTION_DESIRE_MODERATE, J.GetCenterOfUnits(hValidLaneCreeps)
			end
		end
	end

	-- Defending / Pushing: cast on enemy heroes or 3+ lane creeps
	if J.IsDefending(bot) or J.IsPushing(bot) then
		local heroAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, nRadius, 0, 0)
		if heroAoE.count >= 2 then
			return BOT_ACTION_DESIRE_HIGH, heroAoE.targetloc
		end
		if J.IsDefending(bot) and fMana > 0.35 then
			if J.IsValidHero(botTarget) and J.IsInRange(bot, botTarget, nCastRange) then
				return BOT_ACTION_DESIRE_HIGH, botTarget:GetLocation()
			end
			for _, npcEnemy in pairs(nEnemyHeroes) do
				if J.IsValidHero(npcEnemy)
				and not J.IsSuspiciousIllusion(npcEnemy)
				and J.IsInRange(bot, npcEnemy, nCastRange)
				then
					return BOT_ACTION_DESIRE_MODERATE, npcEnemy:GetLocation()
				end
			end
		end
		if fMana > 0.40 then
			local creepAoE = bot:FindAoELocation(true, false, bot:GetLocation(), nCastRange, nRadius, 0, 0)
			if creepAoE.count >= 3 then
				return BOT_ACTION_DESIRE_MODERATE, creepAoE.targetloc
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

ConsiderEarthSplitter = function()
	if not J.CanCastAbility(EarthSplitter) then return BOT_ACTION_DESIRE_NONE end
	if bot:IsUsingAbility() or bot:IsCastingAbility() then return BOT_ACTION_DESIRE_NONE end

	local nCastRange = J.GetProperCastRange(false, bot, EarthSplitter:GetCastRange())
	local crack_width = EarthSplitter:GetSpecialValueInt('crack_width')
	if crack_width == nil or crack_width <= 0 then crack_width = 315 end
	local crack_time = EarthSplitter:GetSpecialValueFloat('crack_time')
	if crack_time == nil or crack_time <= 0 then crack_time = 2.7182 end
	local nDamagePct = (EarthSplitter:GetSpecialValueInt('damage_pct') or 30) / 100

	if J.IsInTeamFight(bot, 1600) or J.IsGoingOnSomeone(bot) or J.IsPushing(bot) or J.IsDefending(bot)
	then
		-- Check for enemies caught in Chronosphere/Black Hole with enough remaining duration
		for _, npcEnemy in pairs(nEnemyHeroes) do
			if J.IsValidHero(npcEnemy)
			and J.CanCastOnMagicImmune(npcEnemy)
			and J.IsInRange(bot, npcEnemy, nCastRange)
			and IsInChronoOrBlackHoleWithDuration(npcEnemy, 1.8)
			then
				return BOT_ACTION_DESIRE_VERYHIGH, npcEnemy:GetLocation()
			end
		end

		-- Combo onto Echo Stomp slept (>= 1.5s remaining) or >= 2 slept/disabled enemies
		local bestSleepLoc = nil
		local bestDisabledLoc = nil
		for _, npcEnemy in pairs(nEnemyHeroes) do
			if J.IsValidHero(npcEnemy)
			and not J.IsSuspiciousIllusion(npcEnemy)
			and J.CanCastOnMagicImmune(npcEnemy)
			and J.IsInRange(bot, npcEnemy, nCastRange)
			then
				local bSlept = npcEnemy:HasModifier('modifier_elder_titan_echo_stomp')
				local fSleepRem = bSlept and J.GetModifierTime(npcEnemy, 'modifier_elder_titan_echo_stomp') or 0
				local bDisabled = bSlept or J.IsDisabled(npcEnemy)

				if bDisabled then
					local nCluster = J.GetHeroesNearLocation(true, npcEnemy:GetLocation(), crack_width)
					local nClusterDisabled = 0
					for _, h in pairs(nCluster) do
						if J.IsValidHero(h) and not J.IsSuspiciousIllusion(h)
						and (h:HasModifier('modifier_elder_titan_echo_stomp') or J.IsDisabled(h))
						then
							nClusterDisabled = nClusterDisabled + 1
						end
					end
					if nClusterDisabled >= 2 then
						return BOT_ACTION_DESIRE_VERYHIGH, npcEnemy:GetLocation()
					end
				end

				if bSlept and fSleepRem >= 1.5 and bestSleepLoc == nil then
					bestSleepLoc = npcEnemy:GetLocation()
				elseif J.IsDisabled(npcEnemy)
				and (J.IsInTeamFight(bot, 1600) or J.IsGoingOnSomeone(bot))
				and (npcEnemy == botTarget or J.IsCore(npcEnemy))
				and bestDisabledLoc == nil
				then
					bestDisabledLoc = npcEnemy:GetLocation()
				end
			end
		end

		if bestSleepLoc ~= nil then
			return BOT_ACTION_DESIRE_VERYHIGH, bestSleepLoc
		end
		if bestDisabledLoc ~= nil then
			return BOT_ACTION_DESIRE_HIGH, bestDisabledLoc
		end

		-- AoE Earth Splitter with nMaxHealth = 0 (never filter out high-HP cores)
		local locationAoE = bot:FindAoELocation(true, true, bot:GetLocation(), nCastRange, crack_width, crack_time, 0)
		if locationAoE.count > 0 then
			local nHeroesInAoE = J.GetHeroesNearLocation(true, locationAoE.targetloc, crack_width)
			if #nHeroesInAoE >= 3 then
				return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
			end

			-- Require at least 1 core hero when hitting 2+ enemies
			if #nHeroesInAoE >= 2 then
				local bHasCore = false
				for _, enemy in pairs(nHeroesInAoE) do
					if J.IsValidHero(enemy) and J.IsCore(enemy) then
						bHasCore = true
						break
					end
				end
				if bHasCore then
					return BOT_ACTION_DESIRE_HIGH, locationAoE.targetloc
				end
			end
		end

		-- Single-target kill branch (guarded by nCastRange)
		if J.IsValidHero(botTarget)
		and J.IsInRange(bot, botTarget, nCastRange)
		and #nEnemyHeroes >= #nAllyHeroes
		and J.CanCastOnMagicImmune(botTarget)
		then
			local nHalfDmg = botTarget:GetMaxHealth() * nDamagePct * 0.5
			if botTarget:GetActualIncomingDamage(nHalfDmg, DAMAGE_TYPE_PHYSICAL)
				+ botTarget:GetActualIncomingDamage(nHalfDmg, DAMAGE_TYPE_MAGICAL) >= botTarget:GetHealth()
			then
				local loc = J.GetCorrectLoc(botTarget, crack_time)
				return BOT_ACTION_DESIRE_HIGH, loc
			end
		end

	end
	return BOT_ACTION_DESIRE_NONE
end

ConsiderReturnMinion = function(hSpirit)
	if IsEchoStompActive() then return BOT_ACTION_DESIRE_NONE end
	if bot:IsUsingAbility() or bot:IsCastingAbility() then return BOT_ACTION_DESIRE_NONE end
	if hSpirit == nil or hSpirit:IsNull() or not hSpirit:IsAlive() then return BOT_ACTION_DESIRE_NONE end

	local vSpiritLoc = hSpirit:GetLocation()
	local elapsed = (AstralSpiritCastTime > 0) and (DotaTime() - AstralSpiritCastTime) or 0

	-- Return after 3.5s elapsed so ET receives the damage/MS buff promptly
	if elapsed >= SPIRIT_MAX_RETURN_TIME then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- Count remaining untouched enemy heroes near the spirit
	local nUntouchedHeroes = 0
	local nNearbyHeroes = J.GetEnemiesNearLoc(vSpiritLoc, 1000)
	for _, enemy in pairs(nNearbyHeroes) do
		if J.IsValidHero(enemy)
		and not J.IsSuspiciousIllusion(enemy)
		and not J.Utils.HasValue(touchedHeroes, enemy)
		then
			nUntouchedHeroes = nUntouchedHeroes + 1
		end
	end

	-- Return once all nearby enemy heroes have been touched
	if #touchedHeroes >= 1 and nUntouchedHeroes == 0 then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- Return promptly when ET is fighting in melee (< 500u) with >= 1 hero or >= 3 creeps touched
	local bInMeleeFight = false
	if J.IsValidHero(botTarget) and J.IsInRange(bot, botTarget, 500) then
		bInMeleeFight = true
	else
		for _, enemy in pairs(nEnemyHeroes) do
			if J.IsValidHero(enemy) and J.IsInRange(bot, enemy, 500) then
				bInMeleeFight = true
				break
			end
		end
	end

	if bInMeleeFight and (#touchedHeroes >= 1 or #touchedCreeps >= 3) then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- Return if nothing left to touch near the spirit and we already gained buff stacks
	if nUntouchedHeroes == 0 and (#touchedHeroes >= 1 or #touchedCreeps >= 1) then
		local nextLoc = GetNextSpiritMoveLocation(hSpirit)
		if nextLoc == nil then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

ConsiderEchoStomp = function(evaluator)
	if not J.CanCastAbility(EchoStomp) then return BOT_ACTION_DESIRE_NONE end

	if evaluator == nil or evaluator:IsNull() or not evaluator:IsAlive() then
		evaluator = bot
	end

	local nRadius = EchoStomp:GetSpecialValueInt('radius')
	if nRadius == nil or nRadius <= 0 then nRadius = 475 end
	local nEffectiveRadius = math.max(nRadius - 60, 200)
	local vEvalLoc = evaluator:GetLocation()
	local bIsRemote = (evaluator ~= bot)

	local nInEchoRangeEnemyHeroes = J.GetEnemiesNearLoc(vEvalLoc, nRadius)

	-- 1. Interrupt any channeling non-magic-immune enemy hero within nRadius
	for _, npcEnemy in pairs(nInEchoRangeEnemyHeroes) do
		if J.IsValidHero(npcEnemy)
		and J.CanCastOnNonMagicImmune(npcEnemy)
		and npcEnemy:IsChanneling()
		then
			return BOT_ACTION_DESIRE_HIGH
		end
	end

	-- 2. Stomp >= 2 valid non-magic-immune enemy heroes within nRadius - 60 (or nRadius if disabled)
	local nStompableEnemies = 0
	for _, npcEnemy in pairs(nInEchoRangeEnemyHeroes) do
		if J.IsValidHero(npcEnemy)
		and not J.IsSuspiciousIllusion(npcEnemy)
		and J.CanCastOnNonMagicImmune(npcEnemy)
		then
			local dist = J.Utils.GetLocationToLocationDistance(vEvalLoc, npcEnemy:GetLocation())
			if dist <= nEffectiveRadius
			or J.IsDisabled(npcEnemy)
			or IsInChronoOrBlackHole(npcEnemy)
			then
				nStompableEnemies = nStompableEnemies + 1
			end
		end
	end

	if nStompableEnemies >= 2 then
		return BOT_ACTION_DESIRE_HIGH
	end

	-- 3. Safe retreat peel against close non-magic-immune pursuers
	if J.IsRetreating(bot) and (bIsRemote or J.GetHP(bot) > 0.35)
	then
		for _, npcEnemy in pairs(nInEchoRangeEnemyHeroes) do
			if J.IsValidHero(npcEnemy)
			and not J.IsSuspiciousIllusion(npcEnemy)
			and J.CanCastOnNonMagicImmune(npcEnemy)
			and (bot:WasRecentlyDamagedByHero(npcEnemy, 2.5)
				or J.IsInRange(bot, npcEnemy, nRadius))
			then
				local dist = J.Utils.GetLocationToLocationDistance(vEvalLoc, npcEnemy:GetLocation())
				if dist <= nEffectiveRadius
				or J.IsDisabled(npcEnemy)
				or IsInChronoOrBlackHole(npcEnemy)
				then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
	end

	-- 4. Fight / Engage / Push / Defend: stomp 1+ enemy around spirit or hero (especially for Earth Splitter setup)
	if J.IsInTeamFight(bot, 1200) or J.IsGoingOnSomeone(bot) or J.IsPushing(bot) or J.IsDefending(bot)
	then
		local bSplitterReady = J.CanCastAbility(EarthSplitter)

		if J.IsValidHero(botTarget)
		and not J.IsSuspiciousIllusion(botTarget)
		and J.CanCastOnNonMagicImmune(botTarget)
		then
			local dist = J.Utils.GetLocationToLocationDistance(vEvalLoc, botTarget:GetLocation())
			if dist <= nEffectiveRadius
			or (dist <= nRadius and (J.IsDisabled(botTarget) or IsInChronoOrBlackHole(botTarget) or bIsRemote or bSplitterReady))
			then
				return BOT_ACTION_DESIRE_HIGH
			end
		end

		for _, npcEnemy in pairs(nInEchoRangeEnemyHeroes) do
			if J.IsValidHero(npcEnemy)
			and not J.IsSuspiciousIllusion(npcEnemy)
			and J.CanCastOnNonMagicImmune(npcEnemy)
			and (bIsRemote or bSplitterReady or J.IsCore(npcEnemy))
			then
				local dist = J.Utils.GetLocationToLocationDistance(vEvalLoc, npcEnemy:GetLocation())
				if dist <= nEffectiveRadius
				or (dist <= nRadius and (J.IsDisabled(npcEnemy) or IsInChronoOrBlackHole(npcEnemy)))
				then
					return BOT_ACTION_DESIRE_HIGH
				end
			end
		end
	end

	-- 5. Farming: trust Desire-layer authorization for all 5 roles when safe and mana > 0.50
	if J.IsFarming(bot) and J.GetMP(bot) > 0.50 and #nInEchoRangeEnemyHeroes == 0 then
		local nSearchRange = bIsRemote and 1600 or math.min(nRadius, 1600)

		local nNeutralCreeps = bot:GetNearbyNeutralCreeps(nSearchRange)
		if nNeutralCreeps ~= nil then
			local nValidNeutrals = 0
			for _, creep in pairs(nNeutralCreeps) do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and J.Utils.GetLocationToLocationDistance(vEvalLoc, creep:GetLocation()) <= nRadius
				then
					nValidNeutrals = nValidNeutrals + 1
				end
			end
			if nValidNeutrals >= 3 then
				return BOT_ACTION_DESIRE_MODERATE
			end
		end

		local nLaneCreeps = bot:GetNearbyLaneCreeps(nSearchRange, true)
		if nLaneCreeps ~= nil then
			local nValidLaneCreeps = 0
			for _, creep in pairs(nLaneCreeps) do
				if J.IsValid(creep)
				and J.CanBeAttacked(creep)
				and not creep:HasModifier('modifier_fountain_glyph')
				and J.Utils.GetLocationToLocationDistance(vEvalLoc, creep:GetLocation()) <= nRadius
				then
					nValidLaneCreeps = nValidLaneCreeps + 1
				end
			end
			if nValidLaneCreeps >= 4 then
				return BOT_ACTION_DESIRE_MODERATE
			end
		end
	end

	return BOT_ACTION_DESIRE_NONE
end

return X