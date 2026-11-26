-- Time spent per mode: the engine warned "Script function 'GetDesire' on
-- bot X took 3 ms" 11528 times in 9105791662 (up to 10 ms) without saying
-- which mode. Each mode's GetDesire/Think is wrapped (Wrap); every 5 game
-- minutes a bot prints its heaviest ones:
--   [Score] perf <hero>: farm 412 ms (desire 1.9 ms max 6.2, 37 over 2 ms), ...
-- RealTime() is wall time (it doesn't pause); without it nothing is wrapped.

local X = {}
-- Per bot (the bots may share one Lua state: RoshanCall and TeamPlanState
-- are globals keyed by team): ProfStats[bot name][mode] = { total, n, max, slow }.
ProfStats = ProfStats or {}
ProfSlot = ProfSlot or {}

local function Now()
	local ok, t = pcall(RealTime)
	return ok and t or nil
end

local function Report(bot, name)
	local stats = ProfStats[name] or {}
	local list = {}
	for k, s in pairs(stats) do table.insert(list, { k = k, s = s }) end
	table.sort(list, function(a, b) return a.s.total > b.s.total end)
	local parts = {}
	for i = 1, math.min(5, #list) do
		local e = list[i]
		table.insert(parts, string.format('%s %d ms (%.2f ms avg, max %.1f, %d over 2 ms)', e.k, e.s.total * 1000,
			e.s.total * 1000 / math.max(1, e.s.n), e.s.max * 1000, e.s.slow))
	end
	if #parts > 0 then print('[Score] perf '..name:gsub('npc_dota_hero_', '')..': '..table.concat(parts, ', ')) end
	ProfStats[name] = {}
end

function X.Wrap(name, fn)
	if type(fn) ~= 'function' or not Now() then return fn end
	return function(...)
		local t0 = Now()
		local r1, r2, r3 = fn(...)
		local t1 = Now()
		local bot = GetBot and GetBot()
		local okN, bname = pcall(function() return bot:GetUnitName() end)
		if t0 and t1 and okN and bname then
			local stats = ProfStats[bname] or {}
			ProfStats[bname] = stats
			local dt = t1 - t0
			local s = stats[name]
			if not s then s = { total = 0, n = 0, max = 0, slow = 0 } stats[name] = s end
			s.total, s.n = s.total + dt, s.n + 1
			if dt > s.max then s.max = dt end
			if dt > 0.002 then s.slow = s.slow + 1 end
			local slot = math.floor((DotaTime and DotaTime() or 0) / 300)
			if ProfSlot[bname] == nil then ProfSlot[bname] = slot
			elseif slot > ProfSlot[bname] then
				ProfSlot[bname] = slot
				pcall(Report, bot, bname)
			end
		end
		return r1, r2, r3
	end
end

return X
