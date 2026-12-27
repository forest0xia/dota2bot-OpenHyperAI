--[[ Generated with https://github.com/TypeScriptToLua/TypeScriptToLua ]]
-- Lua Library inline imports
local function __TS__StringStartsWith(self, searchString, position)
    if position == nil or position < 0 then
        position = 0
    end
    return string.sub(self, position + 1, #searchString + position) == searchString
end

local function __TS__StringIncludes(self, searchString, position)
    if not position then
        position = 1
    else
        position = position + 1
    end
    local index = string.find(self, searchString, position, true)
    return index ~= nil
end

local function __TS__New(target, ...)
    local instance = setmetatable({}, target.prototype)
    instance:____constructor(...)
    return instance
end

local function __TS__Class(self)
    local c = {prototype = {}}
    c.prototype.__index = c.prototype
    c.prototype.constructor = c
    return c
end

local function __TS__ClassExtends(target, base)
    target.____super = base
    local staticMetatable = setmetatable({__index = base}, base)
    setmetatable(target, staticMetatable)
    local baseMetatable = getmetatable(base)
    if baseMetatable then
        if type(baseMetatable.__index) == "function" then
            staticMetatable.__index = baseMetatable.__index
        end
        if type(baseMetatable.__newindex) == "function" then
            staticMetatable.__newindex = baseMetatable.__newindex
        end
    end
    setmetatable(target.prototype, base.prototype)
    if type(base.prototype.__index) == "function" then
        target.prototype.__index = base.prototype.__index
    end
    if type(base.prototype.__newindex) == "function" then
        target.prototype.__newindex = base.prototype.__newindex
    end
    if type(base.prototype.__tostring) == "function" then
        target.prototype.__tostring = base.prototype.__tostring
    end
end

local Error, RangeError, ReferenceError, SyntaxError, TypeError, URIError
do
    local function getErrorStack(self, constructor)
        if debug == nil then
            return nil
        end
        local level = 1
        while true do
            local info = debug.getinfo(level, "f")
            level = level + 1
            if not info then
                level = 1
                break
            elseif info.func == constructor then
                break
            end
        end
        if __TS__StringIncludes(_VERSION, "Lua 5.0") then
            return debug.traceback(("[Level " .. tostring(level)) .. "]")
        else
            return debug.traceback(nil, level)
        end
    end
    local function wrapErrorToString(self, getDescription)
        return function(self)
            local description = getDescription(self)
            local caller = debug.getinfo(3, "f")
            local isClassicLua = __TS__StringIncludes(_VERSION, "Lua 5.0") or _VERSION == "Lua 5.1"
            if isClassicLua or caller and caller.func ~= error then
                return description
            else
                return (description .. "\n") .. tostring(self.stack)
            end
        end
    end
    local function initErrorClass(self, Type, name)
        Type.name = name
        return setmetatable(
            Type,
            {__call = function(____, _self, message) return __TS__New(Type, message) end}
        )
    end
    local ____initErrorClass_1 = initErrorClass
    local ____class_0 = __TS__Class()
    ____class_0.name = ""
    function ____class_0.prototype.____constructor(self, message)
        if message == nil then
            message = ""
        end
        self.message = message
        self.name = "Error"
        self.stack = getErrorStack(nil, self.constructor.new)
        local metatable = getmetatable(self)
        if metatable and not metatable.__errorToStringPatched then
            metatable.__errorToStringPatched = true
            metatable.__tostring = wrapErrorToString(nil, metatable.__tostring)
        end
    end
    function ____class_0.prototype.__tostring(self)
        return self.message ~= "" and (self.name .. ": ") .. self.message or self.name
    end
    Error = ____initErrorClass_1(nil, ____class_0, "Error")
    local function createErrorClass(self, name)
        local ____initErrorClass_3 = initErrorClass
        local ____class_2 = __TS__Class()
        ____class_2.name = ____class_2.name
        __TS__ClassExtends(____class_2, Error)
        function ____class_2.prototype.____constructor(self, ...)
            ____class_2.____super.prototype.____constructor(self, ...)
            self.name = name
        end
        return ____initErrorClass_3(nil, ____class_2, name)
    end
    RangeError = createErrorClass(nil, "RangeError")
    ReferenceError = createErrorClass(nil, "ReferenceError")
    SyntaxError = createErrorClass(nil, "SyntaxError")
    TypeError = createErrorClass(nil, "TypeError")
    URIError = createErrorClass(nil, "URIError")
end

local function __TS__ObjectGetOwnPropertyDescriptors(object)
    local metatable = getmetatable(object)
    if not metatable then
        return {}
    end
    return rawget(metatable, "_descriptors") or ({})
end

local function __TS__Delete(target, key)
    local descriptors = __TS__ObjectGetOwnPropertyDescriptors(target)
    local descriptor = descriptors[key]
    if descriptor then
        if not descriptor.configurable then
            error(
                __TS__New(
                    TypeError,
                    ((("Cannot delete property " .. tostring(key)) .. " of ") .. tostring(target)) .. "."
                ),
                0
            )
        end
        descriptors[key] = nil
        return true
    end
    target[key] = nil
    return true
end

local function __TS__ObjectKeys(obj)
    local result = {}
    local len = 0
    for key in pairs(obj) do
        len = len + 1
        result[len] = key
    end
    return result
end

local function __TS__ArrayForEach(self, callbackFn, thisArg)
    for i = 1, #self do
        callbackFn(thisArg, self[i], i - 1, self)
    end
end
-- End of Lua Library inline imports
local ____exports = {}
local jmz = require(GetScriptDirectory().."/FunLib/jmz_func")
local Strategy = require(GetScriptDirectory().."/FunLib/aba_strategy")
local ____dota = require(GetScriptDirectory().."/ts_libs/dota/index")
local BotMode = ____dota.BotMode
local ____native_2Doperators = require(GetScriptDirectory().."/ts_libs/utils/native-operators")
local add = ____native_2Doperators.add
local ____cache = require(GetScriptDirectory().."/FunLib/defend/cache")
local BASE_LEASH_OUTBOUND = ____cache.BASE_LEASH_OUTBOUND
local BASE_THREAT_RADIUS = ____cache.BASE_THREAT_RADIUS
local getDefendState = ____cache.getDefendState
local GetHighGroundEdgeWaitPoint = ____cache.GetHighGroundEdgeWaitPoint
local IsBaseThreatActive = ____cache.IsBaseThreatActive
local IsValidBuildingTarget = ____cache.IsValidBuildingTarget
local nTeam = ____cache.nTeam
local SEARCH_RANGE_DEFAULT = ____cache.SEARCH_RANGE_DEFAULT
local ____threat_buildings = require(GetScriptDirectory().."/FunLib/defend/threat_buildings")
local GetFurthestBuildingOnLane = ____threat_buildings.GetFurthestBuildingOnLane
local ShouldDefend = ____threat_buildings.ShouldDefend
local Customize = require(GetScriptDirectory().."/Customize/general")
local ____Customize_1 = Customize
local ____Customize_Enable_0
if Customize.Enable then
    ____Customize_Enable_0 = Customize.ThinkLess
else
    ____Customize_Enable_0 = 1
end
____Customize_1.ThinkLess = ____Customize_Enable_0
function ____exports.DefendThink(bot, lane)
    local now = DotaTime()
    if jmz.CanNotUseAction(bot) then
        return
    end
    if jmz.Utils.IsBotThinkingMeaningfulAction(bot, Customize.ThinkLess, "defend") then
        return
    end
    local botLocation = bot:GetLocation()
    local pathCacheKey = (("pathEnemies_" .. tostring(bot:GetPlayerID())) .. "_") .. tostring(math.floor(now * 2))
    local pathEnemies
    if not bot[pathCacheKey] then
        pathEnemies = jmz.GetLastSeenEnemiesNearLoc(botLocation, 1600)
        bot[pathCacheKey] = pathEnemies
        __TS__ArrayForEach(
            __TS__ObjectKeys(bot),
            function(____, key)
                if __TS__StringStartsWith(key, "pathEnemies_") and key ~= pathCacheKey then
                    __TS__Delete(bot, key)
                end
            end
        )
    else
        pathEnemies = bot[pathCacheKey]
    end
    local ds = getDefendState(bot)
    if bot:WasRecentlyDamagedByAnyHero(5) and #pathEnemies > #ds.nInRangeEnemy then
        local safe = jmz.AdjustLocationWithOffsetTowardsFountain(
            bot:GetLocation(),
            700
        )
        bot:Action_MoveToLocation(add(
            safe,
            jmz.RandomForwardVector(120)
        ))
        return
    end
    if IsBaseThreatActive() then
        local ancient = GetAncient(nTeam)
        local anchor = jmz.AdjustLocationWithOffsetTowardsFountain(
            ancient:GetLocation(),
            200
        )
        local toAnc = GetUnitToUnitDistance(bot, ancient)
        if toAnc > BASE_LEASH_OUTBOUND then
            local moveLoc = add(
                anchor,
                jmz.RandomForwardVector(250)
            )
            bot:Action_MoveToLocation(moveLoc)
            return
        end
        local nSearchRange = 2200
        local ancientLoc = ancient:GetLocation()
        local enemiesCacheKey = "ancientEnemies_" .. tostring(math.floor(now * 5))
        local enemiesNear
        if not jmz.Utils[enemiesCacheKey] then
            enemiesNear = jmz.GetEnemiesNearLoc(ancientLoc, nSearchRange)
            jmz.Utils[enemiesCacheKey] = enemiesNear
            local utils = jmz.Utils
            __TS__ArrayForEach(
                __TS__ObjectKeys(utils),
                function(____, key)
                    if type(key) == "string" and __TS__StringStartsWith(key, "ancientEnemies_") and key ~= enemiesCacheKey then
                        __TS__Delete(utils, key)
                    end
                end
            )
        else
            enemiesNear = jmz.Utils[enemiesCacheKey]
        end
        if jmz.IsValidHero(enemiesNear[1]) and jmz.IsInRange(bot, enemiesNear[1], nSearchRange) then
            bot:Action_AttackUnit(enemiesNear[1], true)
            return
        end
        local attackMoveLoc = add(
            anchor,
            jmz.RandomForwardVector(300)
        )
        bot:Action_AttackMove(attackMoveLoc)
        return
    end
    local attackRange = bot:GetAttackRange()
    local nSearchRange = attackRange < 900 and 900 or math.min(attackRange, SEARCH_RANGE_DEFAULT)
    if not ds.defendLoc then
        ds.defendLoc = GetLaneFrontLocation(nTeam, lane, 0)
    end
    local bld, _, buildingTier = unpack(GetFurthestBuildingOnLane(lane))
    local hub = ds.defendLoc
    if IsValidBuildingTarget(bld) then
        hub = bld:GetLocation()
    end
    if not hub then
        hub = GetLaneFrontLocation(nTeam, lane, 0)
    end
    if buildingTier >= 3 then
        local edgeInside = GetHighGroundEdgeWaitPoint(nTeam, lane)
        local enemiesNearHG = jmz.GetEnemiesNearLoc(hub, 1800)
        local ancient = GetAncient(nTeam)
        local enemiesAtAncientNow = ancient ~= nil and jmz.Utils.CountEnemyHeroesNear(
            ancient:GetLocation(),
            BASE_THREAT_RADIUS
        ) or 0
        local focusTarget = Strategy.GetHighGroundFocusTarget(bot, lane, hub) or enemiesNearHG[1]
        if jmz.IsValidHero(focusTarget) then
            local hgFight = Strategy.EvaluateAreaFight(hub, 1800, bot)
            local alliesAtHG = jmz.GetAlliesNearLoc(hub, 1800) or ({})
            local targetDistToHub = GetUnitToLocationDistance(focusTarget, hub)
            local canHoldAndBurst = #alliesAtHG >= 2 and targetDistToHub <= 980 and hgFight.ratio >= 0.42
            local severelyOutmatched = hgFight.suicide and not canHoldAndBurst and enemiesAtAncientNow == 0 and buildingTier < 4
            if severelyOutmatched then
                local closestEnemyDist = GetUnitToUnitDistance(bot, focusTarget)
                local safeHoldLoc = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 480)
                if closestEnemyDist < math.max(580, attackRange - 40) and (bot:WasRecentlyDamagedByAnyHero(2.5) or jmz.GetHP(bot) < 0.65) then
                    local kiteLoc = jmz.AdjustLocationWithOffsetTowardsFountain(
                        bot:GetLocation(),
                        550
                    )
                    bot:Action_MoveToLocation(add(
                        kiteLoc,
                        jmz.RandomForwardVector(80)
                    ))
                    return
                end
                local safeCreeps = bot:GetNearbyLaneCreeps(
                    math.min(attackRange + 120, 900),
                    true
                )
                if safeCreeps and #safeCreeps > 0 and closestEnemyDist >= math.max(550, attackRange - 60) then
                    for ____, c in ipairs(safeCreeps) do
                        if jmz.IsValid(c) and jmz.CanBeAttacked(c) and GetUnitToUnitDistance(c, focusTarget) >= 320 then
                            bot:Action_AttackUnit(c, true)
                            return
                        end
                    end
                end
                if GetUnitToLocationDistance(bot, safeHoldLoc) > 220 then
                    bot:Action_MoveToLocation(add(
                        safeHoldLoc,
                        jmz.RandomForwardVector(110)
                    ))
                end
                return
            end
            bot:SetTarget(focusTarget)
            if targetDistToHub > 1280 and enemiesAtAncientNow == 0 and GetUnitToLocationDistance(bot, edgeInside) > 260 then
                bot:Action_MoveToLocation(add(
                    edgeInside,
                    jmz.RandomForwardVector(110)
                ))
            elseif jmz.IsInRange(
                bot,
                focusTarget,
                math.max(nSearchRange, 1200)
            ) then
                bot:Action_AttackUnit(focusTarget, true)
            else
                bot:Action_AttackMove(focusTarget:GetLocation())
            end
            return
        end
        local creepsAtHG = bot:GetNearbyLaneCreeps(1200, true)
        if creepsAtHG and #creepsAtHG > 0 and GetUnitToLocationDistance(bot, hub) <= 1400 then
            for ____, c in ipairs(creepsAtHG) do
                if jmz.IsValid(c) and jmz.CanBeAttacked(c) then
                    bot:Action_AttackUnit(c, true)
                    return
                end
            end
        end
        local enemyAtHG = jmz.Utils.CountEnemyHeroesOnHighGround(nTeam)
        local nearEdgeEnemies = jmz.GetLastSeenEnemiesNearLoc(edgeInside, 1600)
        if enemyAtHG >= 1 and #nearEdgeEnemies > 0 then
            local moveTarget = nil
            for ____, enemyId in ipairs(nearEdgeEnemies) do
                local info = GetHeroLastSeenInfo(enemyId)
                if info and info[1] and info[1].location then
                    moveTarget = info[1].location
                    break
                end
            end
            bot:Action_AttackMove(moveTarget or add(
                edgeInside,
                jmz.RandomForwardVector(140)
            ))
        else
            local attackMoveLoc = add(
                edgeInside,
                jmz.RandomForwardVector(140)
            )
            bot:Action_AttackMove(attackMoveLoc)
        end
        return
    end
    local enemiesAtHub = jmz.GetEnemiesNearLoc(hub, SEARCH_RANGE_DEFAULT)
    if jmz.IsValidHero(enemiesAtHub[1]) and jmz.IsInRange(bot, enemiesAtHub[1], nSearchRange) then
        bot:Action_AttackUnit(enemiesAtHub[1], true)
        return
    end
    local nEnemyHeroes = bot:GetNearbyHeroes(SEARCH_RANGE_DEFAULT, true, BotMode.None)
    if jmz.IsValidHero(nEnemyHeroes[1]) and jmz.IsInRange(bot, nEnemyHeroes[1], nSearchRange) then
        bot:Action_AttackUnit(nEnemyHeroes[1], true)
        return
    end
    local creeps = bot:GetNearbyCreeps(900, true)
    if creeps and #creeps > 0 and (not enemiesAtHub or #enemiesAtHub == 0) then
        local best = nil
        local bestDmg = -1
        for ____, c in ipairs(creeps) do
            if jmz.IsValid(c) and jmz.CanBeAttacked(c) then
                local dmg = c:GetAttackDamage()
                if dmg > bestDmg then
                    best = c
                    bestDmg = dmg
                end
            end
        end
        if best then
            bot:Action_AttackUnit(best, true)
            return
        end
    end
    if bld and ShouldDefend(bot, bld, 1600) then
        local attackMoveLoc = add(
            hub,
            jmz.RandomForwardVector(300)
        )
        bot:Action_AttackMove(attackMoveLoc)
        return
    end
    local dist = ds.distanceToLane[lane] or GetUnitToLocationDistance(bot, hub)
    if (ds.weAreStronger or #ds.nInRangeAlly >= #ds.nInRangeEnemy) and dist < SEARCH_RANGE_DEFAULT then
        local attackMoveLoc = add(
            hub,
            jmz.RandomForwardVector(300)
        )
        bot:Action_AttackMove(attackMoveLoc)
    elseif dist > SEARCH_RANGE_DEFAULT * 1.7 then
        local moveLoc = add(
            hub,
            jmz.RandomForwardVector(300)
        )
        bot:Action_MoveToLocation(moveLoc)
    else
        local moveLoc = add(
            hub,
            jmz.RandomForwardVector(1000)
        )
        bot:Action_MoveToLocation(moveLoc)
    end
end
function ____exports.OnEnd()
end
return ____exports
