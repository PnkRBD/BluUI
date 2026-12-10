local _, BUI = ...

local function CenterWindow()
	BUI.PageEngine.Show()
	local frame = BUI.PageEngine.frame
	if not frame then return end
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', UIParent, 'CENTER', 0, 0)
	BUI.Print('Window centered.')
end

local function ScaleCommand(option)
	if option ~= 'reset' then
		BUI.Print('/bui scale reset puts the interface scale back to pixel perfect.')
		return
	end
	BUI.Scale.Reset()
	local width, height = GetPhysicalScreenSize()
	BUI.Print(('Scale reset to pixel perfect for %d x %d.'):format(width, height))
end

local TRACE_LINES = 12

local function ReportCombatEnd(trace)
	local totals = { handler = 0, deferred = 0, queued = 0 }
	local counts = { handler = 0, deferred = 0, queued = 0 }
	local waited = {}
	for index = 1, #trace do
		local entry = trace[index]
		totals[entry.kind] = totals[entry.kind] + entry.ms
		counts[entry.kind] = counts[entry.kind] + 1
		if entry.kind == 'queued' then waited[#waited + 1] = tostring(entry.name) end
	end
	table.sort(trace, function(left, right) return left.ms > right.ms end)
	BUI.Print(('Combat end: %d handlers %.2f ms, %d deferred updates %.2f ms, %d queued tasks %.2f ms.'):format(
		counts.handler, totals.handler, counts.deferred, totals.deferred, counts.queued, totals.queued))
	for index = 1, math.min(#trace, TRACE_LINES) do
		local entry = trace[index]
		local name = tostring(entry.name):gsub('^BUI_Dispatcher ', '')
		print(('  %6.2f ms  %-8s  %s'):format(entry.ms, entry.kind, name))
	end
	if waited[1] then print('  waited for combat to end: ' .. table.concat(waited, ', ')) end
end

local function PerfCommand(option)
	if option == 'combat' then
		BUI.Events:TraceCombatEnd(ReportCombatEnd)
		BUI.Print('Recording the next combat end. The report prints 3 seconds after you leave combat.')
	elseif option == 'handlers' then
		BUI.Perf.Handlers()
	elseif option == 'reset' then
		BUI.Perf.Reset()
	elseif option == 'now' then
		BUI.Perf.Report()
	elseif option == 'cdm' then
		BUI.CDM.Benchmark()
	elseif option:find('^listeners') then
		BUI.Perf.Listeners(option:match('^listeners%s+(.+)$'))
	else
		BUI.Perf.Toggle()
	end
end

local function PrintHelp()
	local function line(command, description)
		print('  |cff' .. BUI.C.COLOR_BRAND .. command .. '|r  ' .. description)
	end
	BUI.Print('Commands:')
	line('/bui', 'open/close the settings window')
	line('/bui center', 'recenter the settings window')
	line('/bui ?', 'this help')
	line('/bui install', 'run the setup wizard')
	line('/bui keybind', 'toggle action bar keybind mode (hover a button, press a key)')
	line('/bui scale reset', 'put the interface scale back to pixel perfect for your screen')
	line('/bui perf', 'start measuring; type it again after the pull for the report')
	line('/bui perf now', 'BluUI frame time since login')
	line('/bui perf handlers', 'heaviest BluUI handlers and hooks (needs scriptProfile 1 and a reload)')
	line('/bui perf reset', 'restart the handler timers')
	line('/bui perf cdm', 'benchmark the cooldown manager, one second, no reload needed')
	line('/bui perf combat', 'record what BluUI does when the next fight ends')
	line('/bui perf listeners', 'every event BluUI is listening to right now; add a word to filter, like unit_aura')
	line('/cdm', "toggle Blizzard's Cooldown Viewer settings")
	line('/rl', 'reload the UI')
	line('/edit', "open Blizzard's Edit Mode")
	line('/buitest', 'toggle unit frame test mode')
end

SLASH_BUI1 = '/bui'
SLASH_BUI2 = '/blu'
SLASH_BUI3 = '/bluui'
SlashCmdList['BUI'] = function(message)
	local command, rest = message:match('^%s*(%S*)%s*(.-)%s*$')
	command = command:lower()

	if command == '?' or command == 'help' then
		PrintHelp()
	elseif command == 'center' then
		CenterWindow()
	elseif command == 'install' then
		BUI.Installer.Open()
	elseif command == 'keybind' or command == 'kb' then
		BUI.ActionBars.ToggleKeybindMode()
	elseif command == 'scale' then
		ScaleCommand(rest:lower())
	elseif command == 'party' then
		BUI.Auras.KeystoneReminder.ToggleTest()
	elseif command == 'keys' then
		BUI.Auras.KeystoneReminder.Debug()
	elseif command == 'perf' then
		PerfCommand(rest:lower())
	else
		BUI.PageEngine.Toggle()
	end
end

SLASH_BUICDM1 = '/cdm'
SlashCmdList['BUICDM'] = function()
	C_Timer.After(0, function()
		CooldownViewerSettings:SetShown(not CooldownViewerSettings:IsShown())
	end)
end

SLASH_BUIRL1 = '/rl'
SlashCmdList['BUIRL'] = BUI.Reload

function BUI.ToggleEditMode()
	if InCombatLockdown() then
		BUI.Print('Edit Mode opens when combat ends.')
		BUI.Events:AfterCombat(BUI.ToggleEditMode, 'Core.ToggleEditMode')
		return
	end
	EditModeManagerFrame:SetShown(not EditModeManagerFrame:IsShown())
end

SLASH_BUIEDIT1 = '/edit'
SlashCmdList['BUIEDIT'] = BUI.ToggleEditMode

SLASH_BUITEST1 = '/buitest'
SlashCmdList['BUITEST'] = function()
	BUI.UnitFrames.TestMode.Toggle()
end