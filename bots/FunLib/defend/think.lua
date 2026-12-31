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
local Lane = ____dota.Lane
local Tower = ____dota.Tower
local UnitType = ____dota.UnitType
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
--- Role-aware geometric anti-clump formation for tower/high-ground defense.
-- Fans defenders across lateral flanks perpendicular to the lane axis so a single AoE stun
-- or line disable never chains 4-5 stacked heroes at once.
local function ComputeDefendFormationLoc(bot, anchor, ftn, scale)
    if not anchor or not ftn then
        return anchor
    end
    local dx = ftn.x - anchor.x
    local dy = ftn.y - anchor.y
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then
        return anchor
    end
    local bx = dx / len
    local by = dy / len
    local px = -by
    local py = bx
    local pos = jmz.GetPosition(bot)
    local atkRange = bot:GetAttackRange()
    local pid = bot:GetPlayerID() or 0
    local side = 0
    local depth = 140
    if pos == 3 or atkRange <= 350 then
        depth = 130
        side = pos == 3 and 0 or (pid % 2 == 0 and -170 or 170)
    elseif pos == 1 then
        side = -420
        depth = 270
    elseif pos == 2 then
        side = 420
        depth = 310
    elseif pos == 4 then
        side = -520
        depth = 440
    else
        side = 520
        depth = 520
    end
    local s = side * scale
    local d = depth * scale
    local fullCand = Vector(anchor.x + bx * d + px * s, anchor.y + by * d + py * s, anchor.z)
    if IsLocationPassable(fullCand) then
        return fullCand
    end
    local halfCand = Vector(anchor.x + bx * d + px * (s * 0.5), anchor.y + by * d + py * (s * 0.5), anchor.z)
    if IsLocationPassable(halfCand) then
        return halfCand
    end
    local tightCand = Vector(anchor.x + bx * d + px * (s * 0.25), anchor.y + by * d + py * (s * 0.25), anchor.z)
    if IsLocationPassable(tightCand) then
        return tightCand
    end
    local backCand = Vector(anchor.x + bx * d, anchor.y + by * d, anchor.z)
    return IsLocationPassable(backCand) and backCand or anchor
end
local function ShouldSpreadBeforeAttacking(bot, focusTarget, formSlot, attackRange)
    if attackRange <= 350 then
        return false
    end
    local distToSlot = GetUnitToLocationDistance(bot, formSlot)
    if distToSlot <= 240 then
        return false
    end
    local distToEnemy = GetUnitToUnitDistance(bot, focusTarget)
    if distToEnemy <= math.max(420, attackRange * 0.72) then
        return false
    end
    local nearAllies = jmz.GetAlliesNearLoc(
        bot:GetLocation(),
        300
    ) or ({})
    local otherAllies = 0
    for ____, al in ipairs(nearAllies) do
        if al ~= bot and jmz.IsValidHero(al) and not al:IsIllusion() then
            otherAllies = otherAllies + 1
        end
    end
    return otherAllies >= 2
end
--- Prevent outside-base defenders returning to a threatened T3 High Ground from walking straight
-- through >=2 sieging enemies standing at the ramp outside (e.g. Bot -> Mid T3 walking directly
-- into a 5-man Mid siege!). Reroutes safely through the enemy-free sidelane HG gate / Fountain side.
local function GetSafeHighGroundApproachLoc(bot, dest, teamFtn, ancient)
    if not dest or not teamFtn or not ancient then
        return dest
    end
    local botLoc = bot:GetLocation()
    local ancLoc = ancient:GetLocation()
    local distToAnc = GetUnitToLocationDistance(bot, ancLoc)
    local ancH = GetHeightLevel and GetHeightLevel(ancLoc) or nil
    local ____temp_2
    if ancH ~= nil then
        ____temp_2 = GetHeightLevel(botLoc) >= ancH and distToAnc <= 3200
    else
        ____temp_2 = distToAnc <= 2200
    end
    local onBasePlateau = ____temp_2
    if onBasePlateau then
        return dest
    end
    local dx = dest.x - botLoc.x
    local dy = dest.y - botLoc.y
    local segLenSq = dx * dx + dy * dy
    if segLenSq < 1200 * 1200 then
        return dest
    end
    local enTeam = GetOpposingTeam()
    local enIds = GetTeamPlayers(enTeam) or ({})
    local blockers = 0
    local bxSum = 0
    local bySum = 0
    for ____, pid in ipairs(enIds) do
        if IsHeroAlive(pid) then
            local info = GetHeroLastSeenInfo(pid)
            if info and info[1] and info[1].location and info[1].time_since_seen <= 10 then
                local el = info[1].location
                local t = ((el.x - botLoc.x) * dx + (el.y - botLoc.y) * dy) / segLenSq
                if t > 0.06 and t < 0.94 then
                    local px = botLoc.x + t * dx
                    local py = botLoc.y + t * dy
                    local perpDist = math.sqrt((el.x - px) * (el.x - px) + (el.y - py) * (el.y - py))
                    if perpDist <= 1650 then
                        blockers = blockers + 1
                        bxSum = bxSum + el.x
                        bySum = bySum + el.y
                    end
                end
            end
        end
    end
    if blockers < 2 then
        return dest
    end
    local blockCenter = Vector(bxSum / blockers, bySum / blockers, 128)
    local cands = {teamFtn}
    for ____, sl in ipairs({Tower.Top3, Tower.Bot3}) do
        local tw = GetTower(nTeam, sl)
        if tw and not tw:IsNull() then
            cands[#cands + 1] = jmz.AdjustLocationWithOffsetTowardsFountain(
                tw:GetLocation(),
                350
            )
        end
    end
    local bestGate = teamFtn
    local bestScore = -999999
    for ____, g in ipairs(cands) do
        local distFromBlockers = jmz.GetDistance(g, blockCenter)
        local distFromBot = jmz.GetDistance(botLoc, g)
        local sc = distFromBlockers * 1.6 - distFromBot * 0.45
        if distFromBlockers >= 2000 and sc > bestScore then
            bestScore = sc
            bestGate = g
        end
    end
    return bestGate
end
local function TryHighGroundCreepAggroPull(bot, edgeInside, ancient, attackRange, now)
    if attackRange > 350 or not ancient then
        return false
    end
    local pullBackUntil = bot._hgPullBackUntil or -99
    if now <= pullBackUntil then
        local pullBackLoc = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 420)
        bot:Action_MoveToLocation(pullBackLoc)
        return true
    end
    local lastPullAt = bot._hgPullAt or -99
    if now < lastPullAt + 4 then
        return false
    end
    local aggroCreeps = bot:GetNearbyLaneCreeps(500, true)
    if not aggroCreeps or #aggroCreeps == 0 then
        return false
    end
    local ancLoc = ancient:GetLocation()
    local ancH = GetHeightLevel and GetHeightLevel(ancLoc) or nil
    if ancH ~= nil and GetHeightLevel(bot:GetLocation()) < ancH then
        return false
    end
    local hasRampCreep = false
    local dBotAnc = GetUnitToLocationDistance(bot, ancLoc)
    for ____, c in ipairs(aggroCreeps) do
        if jmz.IsValid(c) and jmz.CanBeAttacked(c) then
            if GetUnitToLocationDistance(c, ancLoc) >= dBotAnc - 140 then
                hasRampCreep = true
                break
            end
        end
    end
    if not hasRampCreep then
        return false
    end
    local allEnemies = GetUnitList(UnitType.EnemyHeroes) or ({})
    local visibleEnemy = nil
    for ____, e in ipairs(allEnemies) do
        if jmz.IsValidHero(e) and e:CanBeSeen() and not jmz.IsSuspiciousIllusion(e) then
            visibleEnemy = e
            break
        end
    end
    if not visibleEnemy then
        return false
    end
    bot._hgPullAt = now
    bot._hgPullBackUntil = now + 0.95
    bot._hgPullBackLoc = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 420)
    bot._hgCreepAggroPullTick = GameTime()
    bot:Action_AttackUnit(visibleEnemy, true)
    if type(bot.ActionQueue_MoveToLocation) == "function" then
        bot:ActionQueue_MoveToLocation(bot._hgPullBackLoc)
    end
    return true
end
function ____exports.DefendThink(bot, lane)
    local now = DotaTime()
    if jmz.CanNotUseAction(bot) then
        return
    end
    local activePullBackUntil = bot._hgPullBackUntil or -99
    local activePullBackLoc = bot._hgPullBackLoc
    if now <= activePullBackUntil and activePullBackLoc then
        bot:Action_MoveToLocation(activePullBackLoc)
        return
    end
    local lineSidestep = Strategy.GetLineHazardSidestepLocation and Strategy.GetLineHazardSidestepLocation(bot)
    if lineSidestep then
        bot:Action_MoveToLocation(lineSidestep)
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
        local ancFocus = Strategy.GetHighGroundFocusTarget and Strategy.GetHighGroundFocusTarget(bot, lane, ancientLoc) or enemiesNear[1]
        local t4aBase = GetTower(nTeam, Tower.Base1)
        local t4bBase = GetTower(nTeam, Tower.Base2)
        local ancientExposedBase = not (IsValidBuildingTarget(t4aBase) or IsValidBuildingTarget(t4bBase)) or jmz.GetHP(ancient) < 0.85
        local enemiesNear2600 = jmz.GetEnemiesNearLoc(ancientLoc, 2600) or enemiesNear
        if not ancientExposedBase and #enemiesNear2600 >= 3 then
            local alliesNearAnc = jmz.GetAlliesNearLoc(ancientLoc, 2400) or ({})
            local healthyNearAnc = 0
            local baseAllyHit = false
            for ____, al in ipairs(alliesNearAnc) do
                if jmz.IsValidHero(al) and jmz.GetHP(al) >= 0.42 then
                    healthyNearAnc = healthyNearAnc + 1
                end
                if jmz.IsValidHero(al) and al:WasRecentlyDamagedByAnyHero(3) then
                    baseAllyHit = true
                end
            end
            local tpReinforceBase = baseAllyHit and Strategy.CountTPReadyAlliesOutside and Strategy.CountTPReadyAlliesOutside(ancientLoc, 2400) or 0
            local effHealthyNearAnc = healthyNearAnc + tpReinforceBase
            local ancFight = Strategy.EvaluateAreaFight(ancientLoc, 2600, bot)
            local enemyAegisBase = Strategy.DoesEnemyTeamHaveAegis and Strategy.DoesEnemyTeamHaveAegis()
            local baseStaggerHold = effHealthyNearAnc <= 2 and #enemiesNear2600 >= effHealthyNearAnc + 2 or effHealthyNearAnc <= 3 and #enemiesNear2600 >= 5 and (ancFight.suicide or enemyAegisBase)
            if baseStaggerHold then
                jmz.ClearCombatTarget(bot)
                if jmz.IsValidHero(ancFocus) and GetUnitToUnitDistance(bot, ancFocus) < math.max(
                    880,
                    bot:GetAttackRange() + 200
                ) then
                    local kiteAnc = jmz.AdjustLocationWithOffsetTowardsFountain(
                        bot:GetLocation(),
                        650
                    )
                    bot:Action_MoveToLocation(add(
                        kiteAnc,
                        jmz.RandomForwardVector(80)
                    ))
                    return
                end
                local holdDeepAnc = jmz.AdjustLocationWithOffsetTowardsFountain(ancientLoc, 920)
                if GetUnitToLocationDistance(bot, holdDeepAnc) > 200 then
                    bot:Action_MoveToLocation(holdDeepAnc)
                end
                return
            end
        end
        if jmz.IsValidHero(ancFocus) and jmz.IsInRange(bot, ancFocus, nSearchRange) then
            jmz.SetCombatTarget(bot, ancFocus)
            bot:Action_AttackUnit(ancFocus, true)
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
    local bld, _, rawBuildingTier = unpack(GetFurthestBuildingOnLane(lane))
    local laneDefendReason = bot._defendReasons and bot._defendReasons[lane] or bot._defendReason
    local isPrestageHG = laneDefendReason == "prestage_hg" and rawBuildingTier == 2
    local buildingTier = isPrestageHG and 3 or rawBuildingTier
    local hub = ds.defendLoc
    if isPrestageHG then
        local t3Slot = lane == Lane.Top and Tower.Top3 or (lane == Lane.Bot and Tower.Bot3 or Tower.Mid3)
        local t3Tw = GetTower(nTeam, t3Slot)
        hub = IsValidBuildingTarget(t3Tw) and t3Tw:GetLocation() or GetHighGroundEdgeWaitPoint(nTeam, lane)
    elseif IsValidBuildingTarget(bld) then
        hub = bld:GetLocation()
    end
    if not hub then
        hub = GetLaneFrontLocation(nTeam, lane, 0)
    end
    local teamFtn = jmz.GetTeamFountain()
    if buildingTier >= 3 then
        local edgeInside = GetHighGroundEdgeWaitPoint(nTeam, lane)
        local formEdge = ComputeDefendFormationLoc(bot, edgeInside, teamFtn, 1)
        local enemiesNearHG = jmz.GetEnemiesNearLoc(hub, 1800)
        local recentEnHG = jmz.GetLastSeenEnemiesNearLoc(hub, 2500)
        local ancient = GetAncient(nTeam)
        local baseEn2600 = ancient ~= nil and #jmz.GetEnemiesNearLoc(
            ancient:GetLocation(),
            2600
        ) or 0
        local effEnHG = math.max(#enemiesNearHG, #recentEnHG, baseEn2600)
        local enemiesAtAncientNow = ancient ~= nil and jmz.Utils.CountEnemyHeroesNear(
            ancient:GetLocation(),
            BASE_THREAT_RADIUS
        ) or 0
        local t4aHG = GetTower(nTeam, Tower.Base1)
        local t4bHG = GetTower(nTeam, Tower.Base2)
        local ancientExposedHG = ancient ~= nil and (not (IsValidBuildingTarget(t4aHG) or IsValidBuildingTarget(t4bHG)) or jmz.GetHP(ancient) < 0.85)
        local ancientEmergency = enemiesAtAncientNow > 0 and ancientExposedHG
        local ancLocStag = ancient ~= nil and ancient:GetLocation() or nil
        local ancHStag = ancLocStag ~= nil and GetHeightLevel and GetHeightLevel(ancLocStag) or nil
        local focusTarget = Strategy.GetHighGroundFocusTarget(bot, lane, hub) or enemiesNearHG[1]
        if jmz.IsValidHero(focusTarget) then
            local hgFight = Strategy.EvaluateAreaFight(hub, 1800, bot)
            local baseFightHG = ancLocStag ~= nil and Strategy.EvaluateAreaFight(ancLocStag, 2600, bot) or hgFight
            local hgSuicide = hgFight.suicide or baseFightHG.suicide
            local alliesAtHG = jmz.GetAlliesNearLoc(hub, 1650) or ({})
            local healthyAtHG = 0
            local hgDefenderAttacked = false
            for ____, al in ipairs(alliesAtHG) do
                if jmz.IsValidHero(al) and jmz.GetHP(al) >= 0.42 then
                    healthyAtHG = healthyAtHG + 1
                end
                if jmz.IsValidHero(al) and al:WasRecentlyDamagedByAnyHero(3) then
                    hgDefenderAttacked = true
                end
            end
            if hgDefenderAttacked and Strategy.CallHumanToActiveFight then
                Strategy.CallHumanToActiveFight(bot, lane, hub, buildingTier)
            end
            local tpReinforceHG = hgDefenderAttacked and Strategy.CountTPReadyAlliesOutside and Strategy.CountTPReadyAlliesOutside(hub, 1650) or 0
            local effHealthyAtHG = healthyAtHG + tpReinforceHG
            local targetDistToHub = GetUnitToLocationDistance(focusTarget, hub)
            local aliveAlliesNow = jmz.GetNumOfAliveHeroes(false)
            local minHoldAllies = buildingTier == 3 and effEnHG >= 3 and math.min(4, effEnHG) or math.min(
                math.max(2, effEnHG - 1),
                3
            )
            local teamGatheredOnHG = effHealthyAtHG >= minHoldAllies or effHealthyAtHG >= effEnHG or effHealthyAtHG >= 4
            local enemyAegisHG = Strategy.DoesEnemyTeamHaveAegis and Strategy.DoesEnemyTeamHaveAegis()
            local downBodiesOutnumberedHG = effEnHG >= 4 and effHealthyAtHG <= 3 and (effHealthyAtHG <= effEnHG - 2 or enemyAegisHG or hgSuicide)
            local staggerHGWait = buildingTier == 3 and not ancientEmergency and effEnHG >= 3 and effHealthyAtHG < minHoldAllies and (aliveAlliesNow > effHealthyAtHG or effHealthyAtHG <= 2 or downBodiesOutnumberedHG)
            local soloOutnumberedHG = not teamGatheredOnHG and effHealthyAtHG <= 2 and effEnHG >= effHealthyAtHG + 2 and hgSuicide and not ancientEmergency and buildingTier < 4
            local focusOnHGPlateau = ancHStag == nil or GetHeightLevel(focusTarget:GetLocation()) >= ancHStag
            local canFinishWoundedOnHG = focusOnHGPlateau and targetDistToHub <= 1150 and jmz.GetHP(focusTarget) <= 0.34 and jmz.GetHP(bot) >= 0.62 and effHealthyAtHG >= 2
            local severelyOutmatched = (staggerHGWait or soloOutnumberedHG) and not canFinishWoundedOnHG
            if severelyOutmatched then
                local closestEnemyDist = GetUnitToUnitDistance(bot, focusTarget)
                local incomingTpHG = #jmz.Utils.GetAllyIdsInTpToLocation(hub, 1150)
                local allyEngagedAtRamp = false
                if (effHealthyAtHG >= 3 or effHealthyAtHG + incomingTpHG >= 3) and (effHealthyAtHG + incomingTpHG >= effEnHG or not hgSuicide) then
                    for ____, al in ipairs(alliesAtHG) do
                        if al ~= bot and jmz.IsValidHero(al) and GetUnitToLocationDistance(al, hub) <= 1100 and (al:WasRecentlyDamagedByAnyHero(3) or al:GetActiveMode() == BotMode.Attack) then
                            allyEngagedAtRamp = true
                            break
                        end
                    end
                    if not allyEngagedAtRamp and incomingTpHG >= 1 then
                        allyEngagedAtRamp = true
                    end
                end
                local safeHoldBase = allyEngagedAtRamp and edgeInside or jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 480)
                if not allyEngagedAtRamp and ancLocStag ~= nil and (GetUnitToLocationDistance(focusTarget, safeHoldBase) < 920 or GetUnitToLocationDistance(focusTarget, ancLocStag) <= 2100) then
                    safeHoldBase = jmz.AdjustLocationWithOffsetTowardsFountain(ancLocStag, 900)
                end
                local safeHoldLoc = ComputeDefendFormationLoc(bot, safeHoldBase, teamFtn, 0.85)
                if allyEngagedAtRamp and closestEnemyDist <= math.max(520, attackRange + 60) and targetDistToHub <= 520 then
                    jmz.SetCombatTarget(bot, focusTarget)
                else
                    jmz.ClearCombatTarget(bot)
                    bot._hgHoldUntil = now + 0.65
                end
                local proactiveStaggerKite = (effHealthyAtHG <= 2 or hgSuicide) and closestEnemyDist < math.max(880, attackRange + 180)
                if proactiveStaggerKite or closestEnemyDist < math.max(580, attackRange - 40) and (bot:WasRecentlyDamagedByAnyHero(2.5) or jmz.GetHP(bot) < 0.65) then
                    local kiteLoc = jmz.AdjustLocationWithOffsetTowardsFountain(
                        bot:GetLocation(),
                        600
                    )
                    bot:Action_MoveToLocation(add(
                        kiteLoc,
                        jmz.RandomForwardVector(80)
                    ))
                    return
                end
                local safeCreeps = bot:GetNearbyLaneCreeps(
                    math.min(attackRange + 80, 750),
                    true
                )
                if safeCreeps and #safeCreeps > 0 and closestEnemyDist >= math.max(580, attackRange) then
                    for ____, c in ipairs(safeCreeps) do
                        local cOnHG = not ancHStag or GetHeightLevel(c:GetLocation()) >= ancHStag
                        if jmz.IsValid(c) and jmz.CanBeAttacked(c) and cOnHG and GetUnitToUnitDistance(bot, c) <= attackRange and GetUnitToUnitDistance(c, focusTarget) >= 360 then
                            bot:Action_AttackUnit(c, true)
                            return
                        end
                    end
                end
                if GetUnitToLocationDistance(bot, safeHoldLoc) > 180 then
                    bot:Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, safeHoldLoc, teamFtn, ancient))
                end
                return
            end
            local teamBehindHG = Strategy.IsTeamBehind()
            local holdHGStrict = effEnHG >= 2 or hgFight.ratio < 1.15 or enemyAegisHG or teamBehindHG
            local ancLocHG = ancient ~= nil and ancient:GetLocation() or nil
            local ancHeight = ancLocHG ~= nil and GetHeightLevel and GetHeightLevel(ancLocHG) or nil
            local focusLocHG = focusTarget:GetLocation()
            local botLocHG = bot:GetLocation()
            local focusOffHG = ancHeight ~= nil and GetHeightLevel(focusLocHG) < ancHeight
            local botOffHG = ancHeight ~= nil and GetHeightLevel(botLocHG) < ancHeight
            local maxChaseFromHub = buildingTier == 3 and (focusOffHG and (holdHGStrict and 380 or 620) or (holdHGStrict and 720 or 1150)) or 1150
            local distToFocusHG = GetUnitToUnitDistance(bot, focusTarget)
            local desiredStandRange = math.max(120, attackRange - 30)
            local attackPosHG = distToFocusHG > desiredStandRange and jmz.VectorTowards(focusLocHG, botLocHG, desiredStandRange) or botLocHG
            local attackPosOffHG = ancHeight ~= nil and GetHeightLevel(attackPosHG) < ancHeight
            local targetOffHG = buildingTier == 3 and focusOffHG and holdHGStrict and (botOffHG or attackPosOffHG or distToFocusHG > desiredStandRange)
            if (targetDistToHub > maxChaseFromHub or targetOffHG) and not ancientEmergency then
                jmz.ClearCombatTarget(bot)
                bot._hgHoldUntil = now + 0.65
                if TryHighGroundCreepAggroPull(
                    bot,
                    edgeInside,
                    ancient,
                    attackRange,
                    now
                ) then
                    return
                end
                if GetUnitToLocationDistance(bot, formEdge) > 190 then
                    bot:Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, formEdge, teamFtn, ancient))
                else
                    local hgCreeps = bot:GetNearbyLaneCreeps(
                        math.min(attackRange + 120, 950),
                        true
                    )
                    if hgCreeps and #hgCreeps > 0 then
                        for ____, c in ipairs(hgCreeps) do
                            if jmz.IsValid(c) and jmz.CanBeAttacked(c) and (not ancHeight or GetHeightLevel(c:GetLocation()) >= ancHeight or GetUnitToUnitDistance(bot, c) <= attackRange) then
                                bot:Action_AttackUnit(c, true)
                                return
                            end
                        end
                    end
                end
                return
            end
            jmz.SetCombatTarget(bot, focusTarget)
            if ShouldSpreadBeforeAttacking(bot, focusTarget, formEdge, attackRange) then
                bot:Action_MoveToLocation(formEdge)
            elseif jmz.IsInRange(
                bot,
                focusTarget,
                math.max(nSearchRange, 1200)
            ) then
                bot:Action_AttackUnit(focusTarget, true)
            elseif buildingTier == 3 then
                bot:Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, formEdge, teamFtn, ancient))
            else
                bot:Action_AttackMove(GetSafeHighGroundApproachLoc(
                    bot,
                    focusTarget:GetLocation(),
                    teamFtn,
                    ancient
                ))
            end
            return
        end
        if isPrestageHG then
            jmz.ClearCombatTarget(bot)
            bot._hgHoldUntil = now + 0.65
        end
        if buildingTier == 3 and enemiesAtAncientNow == 0 and #recentEnHG >= 3 then
            local alliesFogHG = jmz.GetAlliesNearLoc(hub, 1650) or ({})
            local healthyFogHG = 0
            for ____, al in ipairs(alliesFogHG) do
                if jmz.IsValidHero(al) and jmz.GetHP(al) >= 0.42 then
                    healthyFogHG = healthyFogHG + 1
                end
            end
            local aliveFog = jmz.GetNumOfAliveHeroes(false)
            if healthyFogHG <= 2 or healthyFogHG < math.min(3, #recentEnHG) and aliveFog > healthyFogHG then
                local fogHoldBase = jmz.AdjustLocationWithOffsetTowardsFountain(edgeInside, 480)
                local fogHoldLoc = ComputeDefendFormationLoc(bot, fogHoldBase, teamFtn, 0.85)
                local hgCreepsFog = bot:GetNearbyLaneCreeps(
                    math.min(attackRange + 60, 720),
                    true
                )
                if hgCreepsFog and #hgCreepsFog > 0 and GetUnitToLocationDistance(bot, fogHoldLoc) <= 420 then
                    for ____, c in ipairs(hgCreepsFog) do
                        local cOnHG = not ancHStag or GetHeightLevel(c:GetLocation()) >= ancHStag
                        if jmz.IsValid(c) and jmz.CanBeAttacked(c) and cOnHG and GetUnitToUnitDistance(bot, c) <= attackRange then
                            bot:Action_AttackUnit(c, true)
                            return
                        end
                    end
                end
                if GetUnitToLocationDistance(bot, fogHoldLoc) > 180 then
                    bot:Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, fogHoldLoc, teamFtn, ancient))
                end
                return
            end
        end
        if enemiesAtAncientNow == 0 and TryHighGroundCreepAggroPull(
            bot,
            edgeInside,
            ancient,
            attackRange,
            now
        ) then
            return
        end
        local ancLocCreep = ancient ~= nil and ancient:GetLocation() or nil
        local ancHCreep = ancLocCreep ~= nil and GetHeightLevel and GetHeightLevel(ancLocCreep) or nil
        local creepsAtHG = bot:GetNearbyLaneCreeps(1200, true)
        if creepsAtHG and #creepsAtHG > 0 and GetUnitToLocationDistance(bot, hub) <= 1400 then
            for ____, c in ipairs(creepsAtHG) do
                if jmz.IsValid(c) and jmz.CanBeAttacked(c) then
                    local cOnHG = not ancHCreep or GetHeightLevel(c:GetLocation()) >= ancHCreep
                    local cInAtkRange = GetUnitToUnitDistance(bot, c) <= attackRange
                    if cOnHG or cInAtkRange then
                        bot:Action_AttackUnit(c, true)
                        return
                    end
                end
            end
        end
        local enemyAtHG = jmz.Utils.CountEnemyHeroesOnHighGround(nTeam)
        local nearEdgeEnemies = jmz.GetLastSeenEnemiesNearLoc(edgeInside, 1600)
        if not isPrestageHG and enemyAtHG >= 1 and #nearEdgeEnemies > 0 then
            local moveTarget = nil
            for ____, enemyId in ipairs(nearEdgeEnemies) do
                local info = GetHeroLastSeenInfo(enemyId)
                if info and info[1] and info[1].location then
                    if not ancHCreep or GetHeightLevel(info[1].location) >= ancHCreep then
                        moveTarget = info[1].location
                        break
                    end
                end
            end
            bot:Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, moveTarget or formEdge, teamFtn, ancient))
        else
            bot:Action_MoveToLocation(GetSafeHighGroundApproachLoc(bot, formEdge, teamFtn, ancient))
        end
        return
    end
    local enemiesAtHub = jmz.GetEnemiesNearLoc(hub, SEARCH_RANGE_DEFAULT)
    local recentEnHub = jmz.GetLastSeenEnemiesNearLoc(hub, 2300)
    local effEnCount = math.max(#enemiesAtHub, #recentEnHub)
    local alliesAtHub = jmz.GetAlliesNearLoc(hub, 1500) or ({})
    local aliveAlliesOuter = jmz.GetNumOfAliveHeroes(false)
    local outerNeedAllies = math.min(
        effEnCount - 1,
        math.min(4, aliveAlliesOuter)
    )
    local nearestOuterEn = enemiesAtHub[1]
    local outerEnClose = jmz.IsValidHero(nearestOuterEn) and GetUnitToUnitDistance(bot, nearestOuterEn) <= math.max(700, attackRange + 80)
    if effEnCount >= 3 and #alliesAtHub < effEnCount then
        local waveCreeps = bot:GetNearbyLaneCreeps(
            math.min(attackRange + 140, 950),
            true
        )
        if waveCreeps and #waveCreeps > 0 and (not jmz.IsValidHero(nearestOuterEn) or GetUnitToUnitDistance(bot, nearestOuterEn) > attackRange + 80) then
            local bestWaveCreep = nil
            local bestWaveScore = -1
            for ____, c in ipairs(waveCreeps) do
                if jmz.IsValid(c) and jmz.CanBeAttacked(c) then
                    local distToEn = jmz.IsValidHero(nearestOuterEn) and GetUnitToUnitDistance(c, nearestOuterEn) or 9999
                    if distToEn >= 220 then
                        local sc = c:GetAttackDamage() + ((__TS__StringIncludes(
                            c:GetUnitName(),
                            "ranged"
                        ) or __TS__StringIncludes(
                            c:GetUnitName(),
                            "siege"
                        )) and 80 or 0)
                        if sc > bestWaveScore then
                            bestWaveScore = sc
                            bestWaveCreep = c
                        end
                    end
                end
            end
            if bestWaveCreep then
                bot:Action_AttackUnit(bestWaveCreep, true)
                return
            end
        end
    end
    local formHub = ComputeDefendFormationLoc(bot, hub, teamFtn, 0.92)
    if effEnCount >= 2 and Strategy.CallHumanToActiveFight then
        local outerAllyAttacked = bot:WasRecentlyDamagedByAnyHero(3)
        if not outerAllyAttacked then
            for ____, al in ipairs(alliesAtHub) do
                if jmz.IsValidHero(al) and al:WasRecentlyDamagedByAnyHero(3) then
                    outerAllyAttacked = true
                    break
                end
            end
        end
        if outerAllyAttacked then
            Strategy.CallHumanToActiveFight(bot, lane, hub, buildingTier)
        end
    end
    local isBehind345Hold = laneDefendReason == "defend_behind_345"
    local incomingTpOuter = #jmz.Utils.GetAllyIdsInTpToLocation(hub, 1500)
    local effOuterAllies = #alliesAtHub + incomingTpOuter
    if effEnCount >= 3 and (isBehind345Hold or effOuterAllies < outerNeedAllies and aliveAlliesOuter > #alliesAtHub) then
        local outerFight = Strategy.EvaluateAreaFight(hub, 1700, bot)
        local outnumberedBehind = outerFight.suicide or effOuterAllies < effEnCount and outerFight.ratio < 0.88
        if outerEnClose and isBehind345Hold and outnumberedBehind then
            jmz.ClearCombatTarget(bot)
            local kiteOuter = jmz.AdjustLocationWithOffsetTowardsFountain(
                bot:GetLocation(),
                620
            )
            bot:Action_MoveToLocation(ComputeDefendFormationLoc(bot, kiteOuter, teamFtn, 0.85))
            return
        end
        if not outerEnClose then
            local waitBase = jmz.AdjustLocationWithOffsetTowardsFountain(hub, 520)
            local waitBehindTower = ComputeDefendFormationLoc(bot, waitBase, teamFtn, 0.92)
            if GetUnitToLocationDistance(bot, waitBehindTower) > 180 then
                bot:Action_MoveToLocation(waitBehindTower)
            end
            return
        end
    end
    local defFocus = Strategy.GetHighGroundFocusTarget and Strategy.GetHighGroundFocusTarget(bot, lane, hub) or enemiesAtHub[1]
    if jmz.IsValidHero(defFocus) and jmz.IsInRange(
        bot,
        defFocus,
        math.max(nSearchRange, 1200)
    ) then
        jmz.SetCombatTarget(bot, defFocus)
        if ShouldSpreadBeforeAttacking(bot, defFocus, formHub, attackRange) then
            bot:Action_MoveToLocation(formHub)
            return
        end
        bot:Action_AttackUnit(defFocus, true)
        return
    end
    local nEnemyHeroes = bot:GetNearbyHeroes(SEARCH_RANGE_DEFAULT, true, BotMode.None)
    if jmz.IsValidHero(nEnemyHeroes[1]) and jmz.IsInRange(bot, nEnemyHeroes[1], nSearchRange) then
        jmz.SetCombatTarget(bot, nEnemyHeroes[1])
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
    local outerSafeMoveOnly = effEnCount >= 3 and (isBehind345Hold or #alliesAtHub < effEnCount)
    if bld and ShouldDefend(bot, bld, 1600) then
        if outerSafeMoveOnly then
            bot:Action_MoveToLocation(formHub)
        else
            bot:Action_AttackMove(formHub)
        end
        return
    end
    local dist = ds.distanceToLane[lane] or GetUnitToLocationDistance(bot, hub)
    if not outerSafeMoveOnly and (ds.weAreStronger or #ds.nInRangeAlly >= #ds.nInRangeEnemy) and dist < SEARCH_RANGE_DEFAULT then
        bot:Action_AttackMove(formHub)
    elseif dist > SEARCH_RANGE_DEFAULT * 1.7 then
        bot:Action_MoveToLocation(formHub)
    else
        bot:Action_MoveToLocation(formHub)
    end
end
function ____exports.OnEnd()
end
return ____exports
