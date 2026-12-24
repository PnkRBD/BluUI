local BUI = BluUI
local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget
local Kit = BUI.OptionsKit

local CARD = { minHeight = 420, pageRest = 130, descriptionY = 42 }
local BOX = { top = 92, bottom = 44, pad = 12, radius = 6 }
local MOST_ADDONS = 10

local function Megabytes(kilobytes)
	return ('%.1f MB'):format(kilobytes / 1024)
end

local function CVar(name)
	return tostring(GetCVar(name))
end

local function HoursAndMinutes(seconds)
	seconds = math.max(0, math.floor(seconds))
	return ('%dh %02dm'):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
end

local Report = {}

function Report:Line(text)
	table.insert(self, text)
end

function Report:Row(label, value)
	self:Line(label .. ': ' .. tostring(value))
end

local function BluUISection(report)
	local theme = BUI.GetDB().windowTheme
	local fonts = theme.fonts or {}
	report:Row('Version', BUI.Version)
	report:Row('Profile', BUI.db:GetCurrentProfile())
	report:Row('Theme', theme.name or 'Custom')
	report:Row('Window font', fonts.base or 'Default')
	for _, role in ipairs({ 'title', 'body', 'hint', 'control' }) do
		if fonts[role] then report:Row('Font for ' .. role, fonts[role]) end
	end
	report:Row('Color overrides', CountTable(theme.dark or {}))
	report:Row('Saved themes', #BUI.db.global.savedThemes)
end

local function GroupText()
	if IsInRaid() then return 'Raid of ' .. GetNumGroupMembers() end
	return IsInGroup() and 'Party of ' .. GetNumGroupMembers() or 'Solo'
end

local function InstanceText()
	local name, instanceType, _, difficulty = GetInstanceInfo()
	if instanceType == 'none' then return 'None' end
	return name .. ' (' .. (difficulty ~= '' and difficulty or instanceType) .. ')'
end

local function CharacterSection(report)
	report:Row('Name', UnitName('player') .. ' - ' .. GetRealmName())
	local className, classFile = UnitClass('player')
	report:Row('Class', className .. ' (' .. classFile .. ')')
	local specIndex = C_SpecializationInfo.GetSpecialization()
	report:Row('Spec', specIndex and select(2, C_SpecializationInfo.GetSpecializationInfo(specIndex)) or 'none')
	report:Row('Race', (UnitRace('player')))
	report:Row('Faction', (UnitFactionGroup('player')))
	report:Row('Level', UnitLevel('player'))
	local overall, equipped = GetAverageItemLevel()
	report:Row('Item level', ('%.1f equipped, %.1f overall'):format(equipped, overall))
	local money = GetMoney()
	report:Row('Gold', ('%s gold %d silver'):format(BreakUpLargeNumbers(math.floor(money / 10000)), math.floor(money / 100) % 100))
	report:Row('Group', GroupText())
	local subZone = GetSubZoneText()
	report:Row('Zone', GetZoneText() .. (subZone ~= '' and ' / ' .. subZone or ''))
	report:Row('Instance', InstanceText())
	report:Row('Mythic+ rating', C_ChallengeMode.GetOverallDungeonScore())
	report:Row('Session', HoursAndMinutes(GetSessionTime()))
end

local function ClientSection(report)
	local version, build, buildDate, interface = GetBuildInfo()
	report:Row('Version', version .. ' (build ' .. build .. ', ' .. buildDate .. ')')
	report:Row('TOC', interface)
	report:Row('Locale', GetLocale())
	report:Row('Region', GetCurrentRegionName())
	report:Row('Frame rate', ('%d fps'):format(GetFramerate()))
	local download, upload, home, world = GetNetStats()
	report:Row('Latency', ('%d ms home, %d ms world'):format(home, world))
	report:Row('Bandwidth', ('%.1f KB/s in, %.1f KB/s out'):format(download, upload))
end

local function DisplaySection(report)
	local width, height = GetPhysicalScreenSize()
	report:Row('Monitor', ('%d x %d'):format(width, height))
	report:Row('Logical size', ('%d x %d'):format(GetScreenWidth(), GetScreenHeight()))
	report:Row('Resolution', CVar('gxWindowedResolution') .. ' windowed, ' .. CVar('gxFullscreenResolution') .. ' fullscreen')
	report:Row('Window mode', 'gxWindow ' .. CVar('gxWindow') .. ', gxMaximize ' .. CVar('gxMaximize'))
	report:Row('Monitor index', CVar('gxMonitor'))
	report:Row('Render scale', CVar('renderScale'))
	report:Row('Graphics quality', CVar('graphicsQuality'))
	report:Row('VSync', CVar('vsync'))
	report:Row('FPS cap', CVar('maxFPS') .. ' foreground, ' .. CVar('maxFPSBk') .. ' background')
	report:Row('UI scale', CVar('uiScale') .. ' (useUiScale ' .. CVar('useUiScale') .. ')')
	report:Row('UIParent scale', ('%.4f effective'):format(UIParent:GetEffectiveScale()))
	report:Row('Pixel perfect scale', ('%.4f'):format(768 / height))
	local frame = Kit.Window().frame
	report:Row('BluUI window', ('%d x %d at %.4f effective'):format(frame:GetWidth(), frame:GetHeight(), frame:GetEffectiveScale()))
end

local function MemorySection(report)
	UpdateAddOnMemoryUsage()
	report:Row('Lua heap', Megabytes(collectgarbage('count')))
	report:Row('BluUI', Megabytes(GetAddOnMemoryUsage('BluUI')))
	report:Row('BluUI_Options', Megabytes(GetAddOnMemoryUsage('BluUI_Options')))

	local addons, total = {}, 0
	for index = 1, C_AddOns.GetNumAddOns() do
		if C_AddOns.IsAddOnLoaded(index) then
			local memory = GetAddOnMemoryUsage(index)
			total = total + memory
			table.insert(addons, { name = (C_AddOns.GetAddOnInfo(index)), memory = memory })
		end
	end
	table.sort(addons, function(first, second) return first.memory > second.memory end)
	report:Row('All addons', Megabytes(total))
	report:Line('Heaviest:')
	for index = 1, math.min(MOST_ADDONS, #addons) do
		report:Line(('  %-30s %s'):format(addons[index].name, Megabytes(addons[index].memory)))
	end
end

local function SettingsSection(report)
	local general = BUI.GetDB().general
	report:Row('Global font', general.font)
	report:Row('Slug rendering', general.fontSlug)
	report:Row('Texture', general.texture)
	report:Row('Class color theme', general.useClassColorTheme)
	report:Row('Theme color', ('%.2f, %.2f, %.2f'):format(unpack(general.themeColor, 1, 3)))
	report:Row('Smooth bars', general.smoothBars)
end

local function ModulesSection(report)
	local modules = BUI.GetDB().modules
	local keys = GetKeysArray(modules)
	table.sort(keys)
	for _, key in ipairs(keys) do report:Line(('  %-16s %s'):format(key, modules[key] and 'on' or 'off')) end
end

local function PositionsSection(report)
	for _, line in ipairs(BUI.MoveFrames.Report()) do report:Line(line) end
end

local function AddonsSection(report)
	local loaded, waiting = {}, 0
	for index = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(index)
		if C_AddOns.IsAddOnLoaded(index) then
			local version = C_AddOns.GetAddOnMetadata(name, 'Version') or ''
			table.insert(loaded, version ~= '' and name .. ' v' .. version or name)
		elseif C_AddOns.GetAddOnEnableState(index, UnitName('player')) > 0 then
			waiting = waiting + 1
		end
	end
	table.sort(loaded, function(first, second) return first:lower() < second:lower() end)

	local count = #loaded .. ' of ' .. C_AddOns.GetNumAddOns()
	report:Row('Loaded', waiting > 0 and count .. ', ' .. waiting .. ' enabled but not loaded' or count)
	for _, addon in ipairs(loaded) do report:Line('  ' .. addon) end
end

local SECTIONS = {
	{ 'BluUI', BluUISection },
	{ 'Character', CharacterSection },
	{ 'Client', ClientSection },
	{ 'Display', DisplaySection },
	{ 'Memory', MemorySection },
	{ 'Settings', SettingsSection },
	{ 'Modules', ModulesSection },
	{ 'Frame positions', PositionsSection },
	{ 'Addons', AddonsSection },
}

local function WriteReport()
	local report = Mixin({}, Report)
	for index, section in ipairs(SECTIONS) do
		local title, Fill = unpack(section)
		report:Line((index > 1 and '\n' or '') .. '== ' .. title .. ' ==')
		Fill(report)
	end
	return table.concat(report, '\n')
end

-- you can type in it, but nothing reads that back
local function ReportBox(card, inset, width)
	local window = Kit.Window()
	local box = CreateFrame('Frame', nil, card)
	box:SetPoint('TOPLEFT', inset, -BOX.top)
	box:SetPoint('BOTTOMRIGHT', -inset, inset + BOX.bottom)
	for _, piece in ipairs(Widget.DrawRoundedRect(box, BOX.radius, { 1, 1, 1, 1 }, 'BACKGROUND', 0, 0)) do window:Paint(piece, 'input') end

	local edit, scroll = Kit.TextBox(box, BOX.pad)
	-- it starts out hidden, so give it a width before the first text goes in
	edit:SetWidth(width - BOX.pad * 2)
	box:Hide()

	function box:ShowText(text)
		edit:SetText(text)
		self:Show()
		scroll:SetVerticalScroll(0)
		edit:SetFocus()
		edit:HighlightText()
	end
	return box
end

BUI.HelpPage = {}

function BUI.HelpPage.Sections(ui, _, parent, width)
	local window = Kit.Window()
	local cards = BUILib.Layout.CardKit(window)
	local pad = cards.PAD
	local innerWidth = width - pad * 2
	local height = math.max(CARD.minHeight, window.content:GetHeight() - CARD.pageRest)
	local host = CreateFrame('Frame', nil, parent)
	host:SetSize(width, height)

	local card = cards.Card(host, 0, 0, width, height)
	cards.Title(card, 'Report')
	cards.Description(card,
		'Gathers your character, client, settings, addon list and frame positions. Nothing leaves your computer until you paste it with what happened.',
		pad, CARD.descriptionY, innerWidth)
	local box = ReportBox(card, pad, innerWidth)

	ui.Button(card, 'Generate report', 'primary', function() box:ShowText(WriteReport()) end, 'copy'):SetPoint('BOTTOMLEFT', pad, pad)
	ui.Button(card, 'Copy the issues link', 'secondary', function()
		BUILib.Modals.Copy({
			title = 'Issues page',
			message = 'The link is selected. Press Ctrl+C to copy it.',
			text = 'https://github.com/PnkRBD/BluUI/issues',
		})
	end, 'copy'):SetPoint('BOTTOMRIGHT', -pad, pad)
	return { host }
end
