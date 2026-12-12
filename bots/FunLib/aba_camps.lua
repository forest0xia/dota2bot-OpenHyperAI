-- ============================================================================
-- aba_camps.lua
-- Neutral-camp spawn-box helper built on the engine's GetNeutralSpawners().
--
-- Why this exists (7.42): camps re-check for blockers at every minute boundary,
-- so a bot or ward left inside a camp's spawn box prevents the next spawn.
--  * Out-of-combat ward placement must stay outside the box.
--  * Combat placements (dynamic sentries) may go inside - that is allowed.
--  * Bots that are merely passing/idling should step out before the tick.
--
-- Spawn-box half-size is approximated per camp type; the engine does not expose
-- the exact bounding box, so these radii are deliberately conservative.
-- ============================================================================

local C = {}

local SPAWN_RADIUS = {
	small = 240,
	medium = 280,
	large = 320,
	ancient = 380,
}
local DEFAULT_SPAWN_RADIUS = 280

local CampCache = { time = -100, list = {} }

-- All neutral spawners on the 7.42 map (cached for a couple of seconds).
function C.GetCamps()
	local now = DotaTime()
	if #CampCache.list > 0 and now - CampCache.time < 2.0 then
		return CampCache.list
	end
	local list = {}
	local spawners = GetNeutralSpawners() or {}
	for _, spawner in pairs(spawners) do
		if spawner ~= nil and spawner.location ~= nil then
			list[#list + 1] = spawner
		end
	end
	CampCache.time = now
	CampCache.list = list
	return list
end

function C.GetSpawnRadius(camp)
	local radius = camp ~= nil and SPAWN_RADIUS[camp.type] or nil
	return radius or DEFAULT_SPAWN_RADIUS
end

local function Distance2D(a, b)
	local dx, dy = a.x - b.x, a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

-- Returns the camp whose spawn box contains vLoc, or nil when outside every camp.
function C.GetBlockingCamp(vLoc, fExtraRadius)
	if vLoc == nil then return nil end
	fExtraRadius = fExtraRadius or 0
	for _, camp in pairs(C.GetCamps()) do
		if Distance2D(vLoc, camp.location) <= C.GetSpawnRadius(camp) + fExtraRadius then
			return camp
		end
	end
	return nil
end

-- Returns a point just outside the containing camp's spawn box, or nil when vLoc is already free.
function C.GetNearestLocationOutsideCamps(vLoc, fExtraRadius)
	local camp = C.GetBlockingCamp(vLoc, fExtraRadius)
	if camp == nil then return nil end
	fExtraRadius = fExtraRadius or 0
	local fRadius = C.GetSpawnRadius(camp) + fExtraRadius + 40
	local dx, dy = vLoc.x - camp.location.x, vLoc.y - camp.location.y
	local fLen = math.sqrt(dx * dx + dy * dy)
	if fLen < 1 then
		dx, dy, fLen = 1, 0, 1
	end
	local vOut = Vector(camp.location.x + dx / fLen * fRadius, camp.location.y + dy / fLen * fRadius, vLoc.z or 0)
	-- If the escape point happens to land in another camp, give up rather than bounce forever.
	if C.GetBlockingCamp(vOut, fExtraRadius) ~= nil then
		return nil
	end
	return vOut
end

-- True while aba_stack_pull is intentionally working a camp (stacking/pulling).
function C.IsStackingBot(bot)
	return bot ~= nil and bot._stackPullActive == true
end

return C
