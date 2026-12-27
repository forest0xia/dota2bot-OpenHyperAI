local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local U = require(GetScriptDirectory()..'/FunLib/minion_lib/utils')
local I = dofile(GetScriptDirectory()..'/FunLib/minion_lib/illusions')

local NeutralCreepsCombat = require(GetScriptDirectory()..'/FunLib/minion_lib/skills/neutral_creeps_combat')
local NeutralCreepsAncientAnd742 = require(GetScriptDirectory()..'/FunLib/minion_lib/skills/neutral_creeps_ancient_and_742')
local NeutralCreepsUtility = require(GetScriptDirectory()..'/FunLib/minion_lib/skills/neutral_creeps_utility')
local FrogmenCreeps = require(GetScriptDirectory()..'/FunLib/minion_lib/skills/frogmen_creeps')
local HeroSummons = require(GetScriptDirectory()..'/FunLib/minion_lib/skills/hero_summons')

local X = {}

X.ConsiderSpellUsage = {}

local state = {
	bot = nil,
	botTarget = nil,
	nAllyHeroes = {},
	nEnemyHeroes = {},
}

function X.Think(ownerBot, hMinionUnit)
	state.bot = ownerBot

	if U.CanNotUseAbility(hMinionUnit) then I.Think(state.bot, hMinionUnit) return end
	if hMinionUnit.abilities == nil then U.InitiateAbility(hMinionUnit) end
	if #hMinionUnit.abilities <= 0 then I.Think(state.bot, hMinionUnit) return end

	for i = 1, #hMinionUnit.abilities
	do
		local ability = hMinionUnit:GetAbilityByName(hMinionUnit.abilities[i]:GetName())
		if J.CanCastAbility(ability)
		then
			state.botTarget = J.GetProperTarget(state.bot)
			state.nAllyHeroes = hMinionUnit:GetNearbyHeroes(1600, false, BOT_MODE_NONE)
			state.nEnemyHeroes = hMinionUnit:GetNearbyHeroes(1600, true, BOT_MODE_NONE)

			local considerFunc = X.ConsiderSpellUsage[ability:GetName()] or X.ConsiderSpellUsage['default']
			hMinionUnit.cast_desire, hMinionUnit.cast_target, hMinionUnit.cast_type = considerFunc(hMinionUnit, ability)
			if hMinionUnit.cast_desire > 0
			then
				if hMinionUnit.cast_type == 'unit'
				then
					hMinionUnit:Action_UseAbilityOnEntity(ability, hMinionUnit.cast_target)
					return
				elseif hMinionUnit.cast_type == 'point'
				then
					hMinionUnit:Action_UseAbilityOnLocation(ability, hMinionUnit.cast_target)
					return
				elseif hMinionUnit.cast_type == 'none'
				then
					hMinionUnit:Action_UseAbility(ability)
					return
				end
			end

			if J.CheckBitfieldFlag(ability:GetBehavior(), ABILITY_BEHAVIOR_UNIT_TARGET)
			then
				hMinionUnit.cast_desire, hMinionUnit.cast_target = X.ConsiderUnitTarget(hMinionUnit, ability)
				if hMinionUnit.cast_desire > 0
				then
					hMinionUnit:Action_UseAbilityOnEntity(ability, hMinionUnit.cast_target)
					return
				end
			end
		end
	end

	-- Attack, Move
	-- TODO: Personalize for select minions.
	I.Think(state.bot, hMinionUnit)
end

function X.ConsiderUnitTarget(hMinionUnit, ability)
	local nCastRange = ability:GetCastRange()

	-- break linken
	for _, enemyHero in pairs(state.nEnemyHeroes) do
		if  J.IsValidHero(enemyHero)
		and J.IsInRange(hMinionUnit, enemyHero, nCastRange)
		-- and (enemyHero:HasModifier('modifier_item_sphere_target') or enemyHero:HasModifier('modifier_mirror_shield_delay'))
		then
			return BOT_ACTION_DESIRE_HIGH, enemyHero, 'unit'
		end
	end

	return BOT_ACTION_DESIRE_NONE, nil
end

-- Cast Spells

X.ConsiderSpellUsage['default'] = function (hMinionUnit, ability)
	print("[WARN] No function for the usage of ability: " .. ability:GetName() .. ', for unit owned by: ' .. state.bot:GetUnitName())
	return 0, nil, nil
end

NeutralCreepsCombat.Register(X.ConsiderSpellUsage, state)
NeutralCreepsAncientAnd742.Register(X.ConsiderSpellUsage, state)
NeutralCreepsUtility.Register(X.ConsiderSpellUsage, state)
FrogmenCreeps.Register(X.ConsiderSpellUsage, state)
HeroSummons.Register(X.ConsiderSpellUsage, state)

return X
