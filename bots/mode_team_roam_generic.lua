local bot = GetBot()
local botName = bot:GetUnitName()
if bot == nil or bot:IsInvulnerable() or not bot:IsHero() or not bot:IsAlive() or not string.find(botName, "hero") or bot:IsIllusion() then return end

local Utils = require(GetScriptDirectory()..'/FunLib/utils')
local EnemyRoles = require(GetScriptDirectory()..'/FunLib/enemy_role_estimation')
local Localization = require(GetScriptDirectory()..'/FunLib/localization')
local Customize = require(GetScriptDirectory()..'/Customize/general')
Customize.ThinkLess = Customize.Enable and Customize.ThinkLess or 1
local J = require(GetScriptDirectory()..'/FunLib/jmz_func')
local Strategy = require(GetScriptDirectory()..'/FunLib/aba_strategy')
local Item = require(GetScriptDirectory()..'/FunLib/aba_item')
local Roles = require(GetScriptDirectory()..'/FunLib/aba_role')
local AttackSpecialUnit = dofile(GetScriptDirectory()..'/FunLib/aba_special_units')

local Helpers = require(GetScriptDirectory()..'/FunLib/team_roam/helpers')
local HelpAlly = require(GetScriptDirectory()..'/FunLib/team_roam/help_ally')
local TargetSelection = require(GetScriptDirectory()..'/FunLib/team_roam/target_selection')
local ItemOps = require(GetScriptDirectory()..'/FunLib/team_roam/item_ops')
local Desire = require(GetScriptDirectory()..'/FunLib/team_roam/desire')

local X = {}
local team = GetTeam()

-- ==============================
-- Per-bot runtime state
-- ==============================
local state = {
    botName = botName,
    team = team,
    AttackSpecialUnit = AttackSpecialUnit,

    targetUnit = nil,
    towerCreepMode = false,
    towerCreep = nil,
    towerTime = 0,
    towerCreepTime = 0,
    nTpSolt = 15,

    beInitDone = false,
    IsSupport = false,
    IsHeroCore = false,
    bePvNMode = false,
    ShouldAttackSpecialUnit = false,
    lastIdleStateCheck = -1,
    isInIdleState = false,
    ShouldHelpAlly = false,
    ShouldHelpWhenCoreIsTargeted = false,
    nearbyAllies = nil,
    nearbyEnemies = nil,

    -- Pickup / swap timers
    PickedItem = nil,
    minPickItemCost = 200,
    ignorePickupList = {},
    tryPickCount = 0,
    ConsiderDroppedTime = -90,
    SwappedCheeseTime = -90,
    SwappedClarityTime = -90,
    SwappedFlaskTime = -90,
    SwappedSmokeTime = -90,
    SwappedRefresherShardTime = -90,
    SwappedMoonshardTime = -90,
    lastCheckBotToDropTime = 0,

    IsAvoidingAbilityZone = false,

    hTargetCreep = nil,
    hTargetCreepLockUntil = -90,
    fLastHitCooldownUntil = -90,

    -- Target stickiness + desire clamp
    TARGET_LOCK_SEC = 1.2,
    targetLockUntil = -90,

    -- Helper caches / timers
    bHumanAlly = nil,
    courierFindCD = 0.1,
    lastFindTime = -90,
    lastUpdateTime = 0,
    fLastReturnTime = 0,
}

-- ==============================
-- Valve mode callbacks
-- ==============================
function GetDesire()
    return Desire.GetDesire(bot, state)
end

function OnStart()
    Desire.OnStart(bot, state)
end

function OnEnd()
    Desire.OnEnd(bot, state)
end

function Think()
    Desire.Think(bot, state)
end

function J.FindLeastExpensiveItemSlot()
    return ItemOps.FindLeastExpensiveItemSlot(bot)
end

-- ==============================
-- Backwards-compatible X.* exports
-- ==============================
function X.GetLastHitCreep()
    return Helpers.GetLastHitCreep(bot)
end

function X.SupportFindTarget()
    return TargetSelection.SupportFindTarget(bot, state)
end

function X.CarryFindTarget()
    return TargetSelection.CarryFindTarget(bot, state)
end

function X.HasHumanAlly(b)
    return Helpers.HasHumanAlly(b, state)
end

function X.IsCreepTarget(nUnit)
    return Helpers.IsCreepTarget(bot, nUnit)
end

function X.IsValid(u)
    return Helpers.IsValid(u)
end

function X.GetAttackDamageToCreep(b)
    return Helpers.GetAttackDamageToCreep(b)
end

function X.CanNotUseAttack(b)
    return Helpers.CanNotUseAttack(b)
end

function X.WillBreakInvisible(b)
    return Helpers.WillBreakInvisible(b)
end

function X.CanBeAttacked(unit)
    return Helpers.CanBeAttacked(unit, state)
end

function X.GetEnemyCourier(b, nRadius)
    return Helpers.GetEnemyCourier(b, nRadius, state)
end

function X.WeakestUnitExceptRangeCanBeAttacked(bHero, bEnemy, nRange, nRadius, b)
    return Helpers.WeakestUnitExceptRangeCanBeAttacked(bHero, bEnemy, nRange, nRadius, b, state)
end

function X.GetNearbyLastHitCreep(ignorAlly, bEnemy, nDamage, nRadius, b)
    return Helpers.GetNearbyLastHitCreep(ignorAlly, bEnemy, nDamage, nRadius, b, state)
end

function X.GetExceptRangeLastHitCreep(bEnemy, nDamage, nRange, nRadius, b)
    return Helpers.GetExceptRangeLastHitCreep(bEnemy, nDamage, nRange, nRadius, b, state)
end

function X.IsLastHitCreep(nCreep, nDamage)
    return Helpers.IsLastHitCreep(nCreep, nDamage, state)
end

function X.GetLastHitHealth(b, nCreep)
    return Helpers.GetLastHitHealth(b, nCreep, state)
end

function X.IsAllysTarget(unit)
    return Helpers.IsAllysTarget(bot, unit)
end

function X.IsEnemysTarget(unit)
    return Helpers.IsEnemysTarget(bot, unit)
end

function X.CanAttackTogether(b)
    return Helpers.CanAttackTogether(b)
end

function X.GetMostDamageUnit(nUnits)
    return Helpers.GetMostDamageUnit(nUnits)
end

function X.GetCanTogetherCount(nAllies)
    return Helpers.GetCanTogetherCount(nAllies)
end

function X.IsOthersTarget(nUnit)
    return Helpers.IsOthersTarget(bot, nUnit)
end

function X.CanBeInVisible(b)
    return Helpers.CanBeInVisible(b)
end

function X.UpdateCommonCamp(creep, AvailableCamp)
    return Helpers.UpdateCommonCamp(creep, AvailableCamp, state)
end

function X.ConsiderHelpWhenCoreIsTargeted()
    return HelpAlly.ConsiderHelpWhenCoreIsTargeted(bot)
end

function X.IsModeSuitToHitCreep(b)
    return Helpers.IsModeSuitToHitCreep(b)
end

function X.IsMostAttackDamage(b)
    return Helpers.IsMostAttackDamage(b)
end

function X.ShouldNotRetreat(b)
    return Helpers.ShouldNotRetreat(b, state)
end

function X.ShouldAttackTowerCreep(b)
    return Helpers.ShouldAttackTowerCreep(b, state)
end

X.GetDesire = GetDesire
X.Think = Think

return X
