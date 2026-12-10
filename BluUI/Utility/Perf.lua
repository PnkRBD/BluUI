local _, BUI = ...

local Perf = {}
BUI.Perf = Perf

local ADDON = 'BluUI'
local TOP_HANDLERS = 20
local TOP_FRAMES = 12
local TOP_ROOTS = 8
local TOP_FUNCTIONS = 15
local TOP_CALLERS = 3
local NAMESPACE_DEPTH = 3
local NAMESPACE_SKIP = { db = true, Perf = true, C = true, oUF = true, Events = true, Dispatcher = true, Scheduler = true }
local SHARED_HELPER_TABLES = { context = true }
local SECRET_CHECK = 'Tools.IsSecretValue'
local SITE_FIRST, SITE_MID, SITE_EVERY, SITE_RARE = 100, 2000, 16, 256
local SAMPLE_SECONDS = 1
local CALIBRATION_CALLS = 20000
local HANDLER_EVENTS = 3
local SOURCE_CVAR = 'enableSourceLocationLookup'
local BENCH_FRAMES = 60
local BENCH_FPS = 60
local SCRIPTS = {
	'OnEvent', 'OnUpdate', 'OnShow', 'OnHide', 'OnSizeChanged', 'OnAttributeChanged', 'OnValueChanged', 'OnMinMaxChanged',
	'OnEnter', 'OnLeave', 'OnClick', 'OnDoubleClick', 'OnMouseDown', 'OnMouseUp', 'OnMouseWheel',
	'OnDragStart', 'OnDragStop', 'OnReceiveDrag', 'OnKeyDown', 'OnEnable', 'OnDisable', 'OnCooldownDone',
	'OnVerticalScroll', 'OnScrollRangeChanged', 'OnTextChanged', 'OnCursorChanged', 'OnEditFocusGained', 'OnEditFocusLost',
	'OnEnterPressed', 'OnEscapePressed', 'OnHyperlinkEnter', 'OnHyperlinkLeave',
}
local scriptFrames = {}
local outsideFrames = {}
local handlerEvents = {}
local handlerFrames = {}
local tracked = {}
local trackedCallbacks = {}
local byWrapper = {}
local session
local current
local resetFrame
local benchFrame, benchTitle, benchCases, benchLeft

function Perf.Track(name, callback)
	if not callback or trackedCallbacks[callback] then return end
	trackedCallbacks[callback] = true
	tracked[#tracked + 1] = { name = name, callback = callback }
end

function Perf.Hook(name, target, method, handler)
	if handler then
		hooksecurefunc(target, method, handler)
		Perf.Track(name, handler)
	else
		hooksecurefunc(target, method)
		Perf.Track(name, method)
	end
end
BUI.Hook = Perf.Hook

local function Line(label, value)
	print('  |cff' .. BUI.C.COLOR_BRAND .. label .. '|r  ' .. value)
end

local function Ms(value)
	return ('%.2f ms'):format(value or 0)
end

local function Metric(metric)
	return C_AddOnProfiler.GetAddOnMetric(ADDON, metric) or 0
end

local function Duration(seconds)
	return ('%dm %02ds'):format(math.floor(seconds / 60), math.floor(seconds % 60))
end

local function ScriptProfiling()
	if not GetFunctionCPUUsage or not C_CVar.GetCVarBool('scriptProfile') then return false end
	local probe = function() end
	probe()
	local _, calls = GetFunctionCPUUsage(probe, false)
	return calls > 0
end

local function CountMetrics()
	local metrics = Enum.AddOnProfilerMetric
	return { metrics.CountTimeOver5Ms, metrics.CountTimeOver10Ms, metrics.CountTimeOver50Ms, metrics.CountTimeOver100Ms }
end

local function Snapshot()
	local counts = {}
	for index, metric in ipairs(CountMetrics()) do counts[index] = Metric(metric) end
	return counts
end

local function Sample()
	local value = Metric(Enum.AddOnProfilerMetric.RecentAverageTime)
	session.sum, session.count = session.sum + value, session.count + 1
	if value > session.max then session.max = value end
end

local function CallSites(stack)
	local parts = {}
	for line in stack:gmatch('[^\n]+') do
		if line ~= '...' then
			local site
			if line:find('^%[C%]') then
				site = '[C]'
			else
				line = line:gsub('^%[string "', ''):gsub('^%[', ''):gsub('"?%]:', ':'):gsub('Interface/AddOns/BluUI/', '')
				site = line:match('^(.-:%d+):') or line
			end
			local named = line:match("in function '([^']+)'")
			parts[#parts + 1] = named and (site .. ' in ' .. named) or site
		end
	end
	if #parts == 0 then return '?' end
	return table.concat(parts, ' <- ')
end

local function Finish(previous, ...)
	current = previous
	return ...
end

local function Tally(entry, level)
	local callers = entry.callers
	entry.count = entry.count + 1
	if current then
		callers[current] = (callers[current] or 0) + 1
		return
	end
	local external = entry.external + 1
	entry.external = external
	local weight = 0
	if external <= SITE_FIRST then
		weight = 1
	elseif external <= SITE_MID then
		weight = external % SITE_EVERY == 0 and SITE_EVERY or 0
	else
		weight = external % SITE_RARE == 0 and SITE_RARE or 0
	end
	if weight > 0 then
		local stack = debugstack(level, 2, 0)
		local site = issecretvalue(stack) and 'outside BluUI, stack hidden by the client' or CallSites(stack)
		callers[site] = (callers[site] or 0) + weight
	end
end

local function Wrap(entry)
	local name, original = entry.name, entry.original
	return function(...)
		if not entry.active then return original(...) end
		local previous = current
		Tally(entry, 3)
		current = name
		return Finish(previous, original(...))
	end
end

local function Collect(tbl, prefix, depth, seen, entries, queue)
	for key, value in pairs(tbl) do
		if type(key) == 'string' then
			local kind = type(value)
			if kind == 'function' and pcall(setfenv, value, getfenv(value)) then
				local wrapped = byWrapper[value]
				local original = wrapped and wrapped.original or value
				if not seen[original] then
					seen[original] = true
					entries[#entries + 1] = { owner = tbl, key = key, name = prefix .. key, original = original, count = 0, external = 0, callers = {} }
				end
			elseif kind == 'table' and depth < NAMESPACE_DEPTH and not seen[value] and type(rawget(value, 0)) ~= 'userdata' and not (depth == 0 and NAMESPACE_SKIP[key]) and not SHARED_HELPER_TABLES[key] then
				seen[value] = true
				queue[#queue + 1] = { value, prefix .. key .. '.', depth + 1 }
			end
		end
	end
end

local function CollectAll()
	local entries, seen, queue = {}, { [BUI] = true }, { { BUI, '', 0 } }
	local index = 1
	while queue[index] do
		local item = queue[index]
		Collect(item[1], item[2], item[3], seen, entries, queue)
		index = index + 1
	end
	return entries
end

local function WrapAll()
	local entries = CollectAll()
	for _, entry in ipairs(entries) do
		entry.active = true
		if entry.name == SECRET_CHECK then
			BUI.Tools.TallySecretChecks(function() Tally(entry, 4) end)
		else
			entry.wrapper = Wrap(entry)
			byWrapper[entry.wrapper] = entry
			entry.owner[entry.key] = entry.wrapper
		end
	end
	if not resetFrame then
		resetFrame = CreateFrame('Frame')
		resetFrame._buiPerfName = 'BUI_PerfReset'
		resetFrame:SetScript('OnUpdate', function() current = nil end)
	end
	resetFrame:Show()
	return entries
end

local function UnwrapAll(entries)
	resetFrame:Hide()
	current = nil
	BUI.Tools.TallySecretChecks(nil)
	for _, entry in ipairs(entries) do
		entry.active = false
		if entry.wrapper then
			if entry.owner[entry.key] == entry.wrapper then entry.owner[entry.key] = entry.original end
			byWrapper[entry.wrapper] = nil
		end
	end
end

local function Start()
	session = { startedAt = GetTime(), counts = Snapshot(), sum = 0, max = 0, count = 0 }
	session.ticker = C_Timer.NewTicker(SAMPLE_SECONDS, Sample)
	if ResetCPUUsage then ResetCPUUsage() end
	session.entries = WrapAll()
	if ScriptProfiling() then
		BUI.Print('Measuring with the script profiler on, counting every BluUI function and who calls it. Type /bui perf again when the pull is over.')
	elseif C_CVar.GetCVarBool('scriptProfile') then
		BUI.Print('scriptProfile is set but does not run until you reload. Counting every BluUI function and who calls it, without timings. Type /bui perf again when the pull is over.')
	else
		BUI.Print('Counting every BluUI function and who calls it. For timings too, set /console scriptProfile 1 and reload first. Type /bui perf again when the pull is over.')
	end
end

local function PrintTimed(rows, label, limit)
	table.sort(rows, function(a, b) return a.usage > b.usage end)
	BUI.Print(label)
	local shown = math.min(limit or TOP_HANDLERS, #rows)
	for index = 1, shown do
		local row = rows[index]
		Line(row.name, ('%s over %d calls, %.3f ms each'):format(Ms(row.usage), row.calls, row.usage / row.calls))
	end
	if #rows > shown then
		local usage, calls = 0, 0
		for index = shown + 1, #rows do
			usage, calls = usage + rows[index].usage, calls + rows[index].calls
		end
		Line(('%d more rows below the cut'):format(#rows - shown), ('%s over %d calls'):format(Ms(usage), calls))
	end
	if #rows == 0 then Line('none', '-') end
end

local function PrintCallers(callers, tallied)
	local list = {}
	for name, count in pairs(callers) do list[#list + 1] = { name = name, calls = count } end
	if #list == 0 then
		if tallied then Line('      from', 'stored references only, callers not visible') end
		return
	end
	table.sort(list, function(a, b) return a.calls > b.calls end)
	for index = 1, math.min(TOP_CALLERS, #list) do
		Line('      from ' .. list[index].name, ('%d'):format(list[index].calls))
	end
end

local function PrintCalled(rows, label, limit)
	table.sort(rows, function(a, b) return a.calls > b.calls end)
	BUI.Print(label)
	for index = 1, math.min(limit, #rows) do
		local row = rows[index]
		if row.timed then
			Line(row.name, ('%d calls, %s own, %s with callees'):format(row.calls, Ms(row.usage), Ms(row.total)))
		else
			Line(row.name, ('%d calls'):format(row.calls))
		end
		PrintCallers(row.callers, row.tallied)
	end
	if #rows == 0 then Line('none', '-') end
end

local function GlobalNames()
	local names = {}
	for name, value in pairs(_G) do
		if type(name) == 'string' then
			if type(value) == 'function' then
				names[value] = name
			elseif type(value) == 'table' and name:find('Mixin$') then
				for key, method in pairs(value) do
					if type(method) == 'function' and type(key) == 'string' and not names[method] then names[method] = name .. '.' .. key end
				end
			end
		end
	end
	return names
end

local function EventList(events)
	local names = {}
	for event in pairs(events) do names[#names + 1] = event end
	table.sort(names)
	local extra = #names - HANDLER_EVENTS
	if extra <= 0 then return table.concat(names, ', ') end
	return ('%s and %d more'):format(table.concat(names, ', ', 1, HANDLER_EVENTS), extra)
end

local function FrameRows(scripts)
	local rows, total = {}, 0
	local globals = GlobalNames()
	for callback, name in pairs(scripts) do
		local usage, calls = GetFunctionCPUUsage(callback, true)
		if calls > 0 then
			local globalName = globals[callback]
			local events = handlerEvents[callback]
			if events then
				name = ('%s handler shared by %d unit frames, first seen on %s'):format(EventList(events), handlerFrames[callback], name)
			else
				if globalName then name = 'Blizzard ' .. globalName .. ' across the whole UI, first seen on ' .. name end
				local shared = scriptFrames[callback]
				if shared and shared > 1 then name = ('%s on %d frames'):format(name, shared) end
				local outside = outsideFrames[callback]
				if outside then name = ('%s, same timer as %d frames outside BluUI'):format(name, outside) end
			end
			rows[#rows + 1] = { name = name, usage = usage, calls = calls }
			if not globalName and not outsideFrames[callback] then total = total + usage end
		end
	end
	return rows, total
end

local function HandlerRows()
	local rows = {}
	BUI.Events:EachHandler(function(event, key, callback, unit)
		local usage, calls = GetFunctionCPUUsage(callback, true)
		if calls > 0 then
			rows[#rows + 1] = { name = key .. ' on ' .. (unit and (event .. ' ' .. unit) or event), usage = usage, calls = calls }
		end
	end)
	return rows
end

local function HookRows()
	local rows, byName, total = {}, {}, 0
	for _, entry in ipairs(tracked) do
		local usage, calls = GetFunctionCPUUsage(entry.callback, true)
		if calls > 0 then
			local row = byName[entry.name]
			if not row then
				row = { name = entry.name, usage = 0, calls = 0 }
				byName[entry.name] = row
				rows[#rows + 1] = row
			end
			row.usage, row.calls = row.usage + usage, row.calls + calls
			total = total + usage
		end
	end
	return rows, total
end

local function NamespaceRows(entries)
	local timing = ScriptProfiling()
	local rows = {}
	for _, entry in ipairs(entries) do
		local usage, total, calls = 0, 0, entry.count
		if timing then
			usage, calls = GetFunctionCPUUsage(entry.original, false)
			total = GetFunctionCPUUsage(entry.original, true)
		end
		if calls > 0 then
			rows[#rows + 1] = { name = entry.name, usage = usage, total = total, calls = calls, callers = entry.callers, timed = timing, tallied = entry.active ~= nil }
		end
	end
	return rows
end

local function CallCount(rows)
	local calls = 0
	for _, row in ipairs(rows) do calls = calls + row.calls end
	return calls
end

local function ProfilerOverhead(calls)
	local probe = function() end
	local started = debugprofilestop()
	for _ = 1, CALIBRATION_CALLS do probe() end
	return (debugprofilestop() - started) / CALIBRATION_CALLS * calls
end

local function Breakdown(scripts, entries)
	UpdateAddOnCPUUsage()
	local total = GetAddOnCPUUsage(ADDON)
	Line('total Lua time, every entry point', Ms(total))
	local frameRows, frameTotal = FrameRows(scripts)
	PrintTimed(frameRows, 'Heaviest frame scripts, one row per script function on frames BluUI owns', TOP_FRAMES)
	local handlerRows = HandlerRows()
	PrintTimed(handlerRows, 'Heaviest event handlers')
	local hookRows, hookTotal = HookRows()
	PrintTimed(hookRows, 'Watched hooks, ticks and layout passes')
	local functionRows = NamespaceRows(entries or CollectAll())
	PrintCalled(functionRows, 'Most called BluUI functions and who called them', TOP_FUNCTIONS)
	PrintTimed(functionRows, 'Heaviest BluUI functions by own time, callees excluded', TOP_FUNCTIONS)
	local named = 0
	for _, row in ipairs(functionRows) do named = named + row.usage end
	Line('own time in functions this list can name', ('%s of %s; the rest runs in file-local functions, which only show up through the frame script, handler or hook that calls them'):format(Ms(named), Ms(total)))
	local calls = CallCount(frameRows) + CallCount(handlerRows) + CallCount(hookRows)
	Line('coverage', ('frame scripts add up to %s and watched hooks to %s, against %s of BluUI Lua. Both sums include whatever a script or hook calls, Blizzard code too, and count a script twice when it fires inside another, so they overlap, can pass the total and leave no remainder to read. Blizzard template rows and scripts shared with frames outside BluUI are kept out of the frame script sum. Timer callbacks, scripts cleared before this report and frames not tied to BluUI only appear when tracked by name. Counting these %d calls costs about %s'):format(Ms(frameTotal), Ms(hookTotal), Ms(total), calls, Ms(ProfilerOverhead(calls))))
end

local function RootName(root)
	local name = root._buiPerfName or root:GetName()
	if type(name) ~= 'string' then name = root._bluHolder and 'group header' or '(unnamed)' end
	return name
end

local function CreationSite(frame)
	local location = frame:GetSourceLocation()
	if type(location) ~= 'string' then return end
	local _, last = location:lower():find('addons[\\/]bluui[\\/]')
	return last and location:sub(last + 1)
end

local function Inspect(frame)
	local root = frame
	local parent = root:GetParent()
	while parent and parent ~= UIParent do
		root = parent
		parent = root:GetParent()
	end
	local rootName, regions = RootName(root), frame:GetNumRegions()
	if rootName:find('^BUI') or rootName == 'group header' or root._buiAuraContainer then return rootName, regions, rootName end
	local site = CreationSite(frame)
	if site then return 'frames created in ' .. site:gsub(':%d+$', '', 1), regions, site end
end

local function NoteHandler(callback, event, rootName, scripts, counted)
	if not scripts[callback] then scripts[callback] = rootName end
	local events = handlerEvents[callback]
	if not events then
		events = {}
		handlerEvents[callback] = events
	end
	events[event] = true
	if counted[callback] then return end
	counted[callback] = true
	handlerFrames[callback] = (handlerFrames[callback] or 0) + 1
end

local function NoteOutsideScripts(frame)
	for _, script in ipairs(SCRIPTS) do
		if frame:HasScript(script) then
			local callback = frame:GetScript(script)
			if callback then outsideFrames[callback] = (outsideFrames[callback] or 0) + 1 end
		end
	end
end

local function CollectScripts(frame, rootName, scripts)
	local own = frame._buiPerfName or frame:GetName()
	local label = type(own) == 'string' and own ~= rootName and (own .. ' under ' .. rootName) or rootName
	for _, script in ipairs(SCRIPTS) do
		if frame:HasScript(script) then
			local callback = frame:GetScript(script)
			if callback then
				if not scripts[callback] then scripts[callback] = label .. ' ' .. script end
				scriptFrames[callback] = (scriptFrames[callback] or 0) + 1
			end
		end
	end
	if not frame.__unit then return end
	local counted = {}
	for key, value in pairs(frame) do
		if type(key) == 'string' and key:find('^[A-Z][A-Z_0-9]+$') then
			if type(value) == 'function' then
				NoteHandler(value, key, rootName, scripts, counted)
			elseif type(value) == 'table' then
				for _, callback in pairs(value) do
					if type(callback) == 'function' then NoteHandler(callback, key, rootName, scripts, counted) end
				end
			end
		end
	end
end

local function ClientLoad()
	local timing = ScriptProfiling()
	local total, ownedFrames, ownedRegions = 0, 0, 0
	local roots, scripts = {}, {}
	wipe(scriptFrames)
	wipe(outsideFrames)
	wipe(handlerEvents)
	wipe(handlerFrames)
	local frame = EnumerateFrames()
	while frame do
		total = total + 1
		local ok, rootName, regions, label = pcall(Inspect, frame)
		if ok and rootName then
			ownedFrames, ownedRegions = ownedFrames + 1, ownedRegions + regions
			local entry = roots[rootName] or { name = rootName, frames = 0, regions = 0 }
			roots[rootName] = entry
			entry.frames, entry.regions = entry.frames + 1, entry.regions + regions
			if timing then pcall(CollectScripts, frame, label, scripts) end
		elseif timing then
			pcall(NoteOutsideScripts, frame)
		end
		frame = EnumerateFrames(frame)
	end
	Line('frames in the whole UI', ('%d, BluUI owns %d frames and %d textures or texts'):format(total, ownedFrames, ownedRegions))
	if not C_CVar.GetCVarBool(SOURCE_CVAR) then
		Line('not counted', ('unnamed frames outside a BUI_ parent; set /console %s 1 and reload to tie them to the file that created them'):format(SOURCE_CVAR))
	end
	local list = {}
	for _, entry in pairs(roots) do list[#list + 1] = entry end
	table.sort(list, function(a, b) return a.frames + a.regions > b.frames + b.regions end)
	for index = 1, math.min(TOP_ROOTS, #list) do
		Line(list[index].name, ('%d frames, %d textures or texts'):format(list[index].frames, list[index].regions))
	end
	if BUI.AuraEngine and BUI.AuraEngine.CountAuraGroups then
		local containers, shown, groups, slots = BUI.AuraEngine.CountAuraGroups()
		Line('native aura containers', ('%d shown of %d, %d aura groups active, %d icon slots'):format(shown, containers, groups, slots))
	end
	return scripts
end

local function Stop()
	session.ticker:Cancel()
	Sample()
	UnwrapAll(session.entries)
	local before, now = session.counts, Snapshot()
	BUI.Print(('BluUI over %s'):format(Duration(GetTime() - session.startedAt)))
	Line('average per frame', Ms(session.count > 0 and session.sum / session.count or 0))
	Line('worst second', Ms(session.max))
	Line('frames over 5 / 10 / 50 / 100 ms', ('%d / %d / %d / %d'):format(now[1] - before[1], now[2] - before[2], now[3] - before[3], now[4] - before[4]))
	local scripts = ClientLoad()
	if ScriptProfiling() then
		Breakdown(scripts, session.entries)
	else
		PrintCalled(NamespaceRows(session.entries), 'Most called BluUI functions and who called them', TOP_FUNCTIONS)
		Line('note', 'counts only; for timings, hooks run from Blizzard code and frame scripts, set /console scriptProfile 1 and reload')
	end
	session = nil
end

function Perf.Toggle()
	if not C_AddOnProfiler then
		BUI.Print('This client has no addon profiler.')
		return
	end
	if session then Stop() else Start() end
end

function Perf.Report()
	if not C_AddOnProfiler then
		BUI.Print('This client has no addon profiler.')
		return
	end
	local metrics = Enum.AddOnProfilerMetric
	BUI.Print('BluUI since login')
	Line('encounter average', Ms(Metric(metrics.EncounterAverageTime)))
	Line('last 60 frames', Ms(Metric(metrics.RecentAverageTime)))
	Line('session average', Ms(Metric(metrics.SessionAverageTime)))
	Line('worst frame', Ms(Metric(metrics.PeakTime)))
	Line('frames over 5 / 10 / 50 / 100 ms', ('%d / %d / %d / %d'):format(
		Metric(metrics.CountTimeOver5Ms), Metric(metrics.CountTimeOver10Ms), Metric(metrics.CountTimeOver50Ms), Metric(metrics.CountTimeOver100Ms)))
	local scripts = ClientLoad()
	if ScriptProfiling() then Breakdown(scripts, session and session.entries) end
end

function Perf.Handlers()
	if not GetFunctionCPUUsage then
		BUI.Print('This client cannot time individual functions.')
		return
	end
	if not ScriptProfiling() then
		BUI.Print('Function timing is off. Run /console scriptProfile 1 and /reload, then /bui perf before and after a pull. Afterwards run /console scriptProfile 0 and /reload, since timing costs frames on its own.')
		return
	end
	Breakdown(ClientLoad(), session and session.entries)
end

function Perf.Reset()
	if ResetCPUUsage then ResetCPUUsage() end
	BUI.Print('Function timers reset.')
end

function Perf.Listeners(filter)
	local eventsByOwner, owners, total = {}, {}, 0
	BUI.Events:EachHandler(function(event, key, _, unit)
		local owner = tostring(key)
		local label = unit and (event .. ' ' .. unit) or event
		if not filter or label:lower():find(filter, 1, true) or owner:lower():find(filter, 1, true) then
			local events = eventsByOwner[owner]
			if not events then
				events = {}
				eventsByOwner[owner] = events
				owners[#owners + 1] = owner
			end
			events[#events + 1] = label
			total = total + 1
		end
	end)
	table.sort(owners)
	BUI.Print(('%d listeners from %d owners registered right now'):format(total, #owners))
	for _, owner in ipairs(owners) do
		table.sort(eventsByOwner[owner])
		Line(owner, table.concat(eventsByOwner[owner], ', '))
	end
end

function Perf.Callback(name)
	for _, entry in ipairs(tracked) do
		if entry.name == name then return entry.callback end
	end
end

local function Median(samples)
	table.sort(samples)
	return samples[math.ceil(#samples / 2)]
end

local function BenchReport()
	local framerate = math.floor(GetFramerate() + 0.5)
	local total = 0
	BUI.Print(('%s, median of %d frames'):format(benchTitle, BENCH_FRAMES))
	for _, case in ipairs(benchCases) do
		if case.text then
			Line(case.name, case.text)
		else
			local elapsed = Median(case.times)
			local value
			if case.everyFrame then
				value = ('%.4f ms each frame, %.2f ms per second at %d fps'):format(elapsed, elapsed * framerate, framerate)
			else
				total = total + elapsed
				value = ('%.4f ms'):format(elapsed)
				if case.count then value = ('%s, %.4f ms per %s over %d'):format(value, elapsed / case.count, case.unit, case.count) end
			end
			local garbage = math.floor(math.max(0, Median(case.garbage)) * 1024 + 0.5)
			Line(case.name, ('%s, %d bytes of garbage'):format(value, garbage))
			if case.finish then case.finish() end
		end
	end
	Line('all of the event work in one frame', ('%.4f ms, %.2f%% of a frame at %d fps'):format(total, total * BENCH_FPS / 10, BENCH_FPS))
end

local function BenchStep(self)
	local sample = benchLeft
	benchLeft = sample - 1
	if benchLeft == 0 then self:Hide() end
	for index = 1, #benchCases do
		local case = benchCases[index]
		local run = case.run
		if run then
			local memory = collectgarbage('count')
			local started = debugprofilestop()
			run()
			local elapsed = debugprofilestop() - started
			local grown = collectgarbage('count') - memory
			case.times[sample], case.garbage[sample] = elapsed, grown
		end
	end
	if benchLeft == 0 then BenchReport() end
end

function Perf.Bench(title, cases)
	if not benchFrame then
		benchFrame = CreateFrame('Frame')
		benchFrame._buiPerfName = 'BUI_PerfBench'
		benchFrame:Hide()
		benchFrame:SetScript('OnUpdate', BenchStep)
	end
	if benchFrame:IsShown() then
		BUI.Print('A benchmark is already running.')
		return
	end
	for _, case in ipairs(cases) do
		if case.run then case.times, case.garbage = {}, {} end
	end
	benchTitle, benchCases, benchLeft = title, cases, BENCH_FRAMES
	benchFrame:Show()
	BUI.Print(('Measuring for %d frames.'):format(BENCH_FRAMES))
end
