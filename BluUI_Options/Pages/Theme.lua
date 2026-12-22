local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Controls = BUILib.Controls
local Modals = BUILib.Modals
local Toast = BUILib.Toast

local DROPDOWN_WIDTH = 112
local PRESET_DROPDOWN_WIDTH = 140
local FONT_DROPDOWN_WIDTH = 200
local SWATCH_SIZE = 22
local BUTTON_GAP = 10
local SAVED_ROOM = 300
local SAVED_SWATCH_GAP = 90
local OPACITY_STEPS = { 100, 98, 97, 95, 90, 85, 80, 70, 50, 30, 20, 10 }
local WINDOW_SCALE_STEPS = { 120, 110, 100, 95, 90, 85, 80, 75, 70 }

local DEFAULT_PAGE = Layout.DefaultColor('page', 'dark')
local SHELL_FILL = { unpack(Layout.DefaultColor('skinBackground', 'dark')) }
local SHELL_EDGE = { unpack(Layout.DefaultColor('skinBorder', 'dark')) }
local SHELL_TILE = { 0.03, 0.03, 0.036, 1 }
local PRESETS = {
	{ name = 'Glass', theme = {} },
	{ name = 'Solid', theme = { page = { DEFAULT_PAGE[1], DEFAULT_PAGE[2], DEFAULT_PAGE[3], 1 } } },
	{ name = 'Black', theme = { page = { 0, 0, 0, 1 }, sidebarEdge = { 0.12, 0.12, 0.13, 1 } } },
	{ name = 'Installer', theme = { page = SHELL_FILL, sidebarEdge = SHELL_EDGE, panel = SHELL_TILE, card = SHELL_TILE, cardEdge = SHELL_EDGE } },
	{ name = 'Graphite', theme = { page = { 0.11, 0.115, 0.125, 1 }, sidebarEdge = { 0.17, 0.18, 0.2, 1 } } },
	{ name = 'Forest', theme = { page = { 0.03, 0.06, 0.045, 1 }, sidebarEdge = { 0.09, 0.17, 0.125, 1 } } },
	{ name = 'Plum', theme = { page = { 0.06, 0.035, 0.075, 1 }, sidebarEdge = { 0.17, 0.1, 0.2, 1 } } },
}
local PRESET_ROLES = { 'page', 'bar', 'sidebar', 'sidebarEdge' }
local FONT_ROLES = {
	{ role = 'base', name = 'Font', sub = 'Every kind of text, unless it picks its own below', main = true },
	{ role = 'title', name = 'Titles', sub = 'Bold text: headings, names and the window name' },
	{ role = 'body', name = 'Descriptions', sub = 'Copy under titles and values in tables' },
	{ role = 'hint', name = 'Hints', sub = 'Column headings, captions and placeholders' },
	{ role = 'control', name = 'Controls', sub = 'Dropdowns, buttons and the search field' },
}

local COLOR_SECTIONS = {
	{
		title = 'Surfaces',
		description = 'The page, the sidebar, the panels and cards that hold content, and the lines between rows and sections.',
		separators = true,
		roles = {
			{ role = 'page', name = 'Page', sub = 'Behind everything in the window', opacity = true },
			{ role = 'sidebar', name = 'Sidebar', sub = 'Behind the page list' },
			{ role = 'sidebarEdge', name = 'Sidebar edge', sub = 'The line beside the page list' },
			{ role = 'panel', name = 'Panels', sub = 'Tables and grouped settings', opacity = true },
			{ role = 'card', name = 'Cards', sub = 'Dashboard, help and profile cards' },
			{ role = 'cardEdge', name = 'Card outline', sub = 'The thin line around each card' },
			{ role = 'rule', name = 'Lines', sub = 'Between rows and beside the rail' },
			{ role = 'dots', name = 'Dots', sub = 'Under headers, tabs and sections' },
			{ role = 'input', name = 'Inputs', sub = 'Dropdowns, buttons, number boxes and the search field' },
		},
	},
	{
		title = 'Top bar',
		description = 'The strip across the top that holds your portrait, the title and the close button.',
		roles = {
			{ role = 'bar', name = 'Bar', sub = 'Fill behind the title' },
			{ role = 'barText', name = 'Title', sub = 'The window name' },
		},
	},
	{
		title = 'Text',
		description = 'Three shades of text carry every page. Keep the shades apart so titles stand out from hints.',
		roles = {
			{ role = 'text', name = 'Text', sub = 'Titles, names and values' },
			{ role = 'muted', name = 'Descriptions', sub = 'Copy under titles, like this' },
			{ role = 'faint', name = 'Hints', sub = 'Column headings and placeholders' },
			{ role = 'reset', name = 'Reset links', sub = 'Reset and Reset all on every page. Default is your accent color' },
		},
	},
	{
		title = 'Controls',
		description = 'The grey buttons and slider tracks. The colored buttons follow your accent color.',
		roles = {
			{ role = 'control', name = 'Controls', sub = 'Slider tracks' },
			{ role = 'secondary', name = 'Buttons', sub = 'Actions like Reset' },
		},
	},
	{
		title = 'Blizzard windows',
		description = 'Every skinned game window, like the character sheet, Adventure Guide and Group Finder. Changes show straight away.',
		roles = {
			{ role = 'skinBackground', name = 'Background', sub = 'Behind every skinned window', opacity = true },
			{ role = 'skinBorder', name = 'Borders', sub = 'Window, button and icon outlines' },
			{ role = 'skinLine', name = 'Lines', sub = 'Dividers under titles', opacity = true },
			{ role = 'skinTitle', name = 'Titles', sub = 'Headings and names' },
			{ role = 'skinText', name = 'Text', sub = 'Body text and buttons' },
			{ role = 'skinLabel', name = 'Labels', sub = 'Captions and disabled text' },
		},
	},
}

local Kit = BUI.OptionsKit
local Window = Kit.Window

local function Store()
	return BUI.GetDB().windowTheme
end

local function Skinned(role)
	return role:sub(1, 4) == 'skin'
end

local function Repaint(skinned)
	Kit.Repaint()
	if skinned then BUI.Painter.Repaint() end
end

local function ToastOptions()
	return { style = 'bar', position = 'bottom', parent = Window().frame }
end

local function Touch(skinned)
	Store().name = nil
	Repaint(skinned)
end

local function Overrides(create)
	local store, mode = Store(), Window():GetMode()
	if create and not store[mode] then store[mode] = {} end
	return store[mode]
end

local function HasOverrides()
	local overrides = Overrides()
	return (overrides ~= nil and next(overrides) ~= nil) or Store().edgeAccent ~= nil
end

local function IsCustom(role)
	local overrides = Overrides()
	return overrides ~= nil and overrides[role] ~= nil
end

local function SetRole(role, color)
	Overrides(true)[role] = color
	Touch(Skinned(role))
end

local function ResetRoles(entries)
	local overrides, skinned = Overrides(), false
	for _, entry in ipairs(entries) do
		if overrides then overrides[entry.role] = nil end
		skinned = skinned or Skinned(entry.role)
	end
	Touch(skinned)
end

local function PickRole(role, anchor)
	local previous = IsCustom(role) and CopyTable(Overrides()[role]) or nil
	local red, green, blue, alpha = Window():Color(role)
	local skinned = Skinned(role)
	Controls.OpenColorPicker({
		r = red, g = green, b = blue, a = alpha, hasOpacity = true, anchorTo = anchor,
		callback = function(newRed, newGreen, newBlue, newAlpha, cancelled)
			if cancelled then return SetRole(role, previous) end
			local color = Overrides(true)[role]
			if not color then return SetRole(role, { newRed, newGreen, newBlue, newAlpha }) end
			color[1], color[2], color[3], color[4] = newRed, newGreen, newBlue, newAlpha
			Touch(skinned)
		end,
	})
end

local function Opacity(role)
	local _, _, _, alpha = Window():Color(role)
	return math.floor(alpha * 100 + 0.5)
end

local function DefaultOpacity(role)
	local color = Layout.DefaultColor(role, Window():GetMode())
	return math.floor(color[4] * 100 + 0.5)
end

local function SetOpacity(role, percent)
	local red, green, blue = Window():Color(role)
	Overrides(true)[role] = { red, green, blue, percent / 100 }
	Touch(Skinned(role))
end

local function PresetColor(preset, role)
	local color = preset.theme[role] or Layout.DefaultColor(role, 'dark')
	return color[1], color[2], color[3], color[4]
end

local function PresetMatches(preset)
	local window = Window()
	if window:GetMode() ~= 'dark' then return false end
	for _, role in ipairs(PRESET_ROLES) do
		local red, green, blue, alpha = window:Color(role)
		local wantedRed, wantedGreen, wantedBlue, wantedAlpha = PresetColor(preset, role)
		if math.abs(red - wantedRed) + math.abs(green - wantedGreen) + math.abs(blue - wantedBlue) + math.abs(alpha - wantedAlpha) > 0.004 then return false end
	end
	return true
end

local function ActivePreset()
	for _, preset in ipairs(PRESETS) do
		if PresetMatches(preset) then return preset end
	end
end

local function ApplyPreset(preset)
	local store = Store()
	local overrides = store.dark
	store.dark = { edge = overrides and overrides.edge }
	for role, value in pairs(preset.theme) do store.dark[role] = CopyTable(value) end
	store.name = preset.name
	Window():SetMode('dark')
	BUI.Painter.Repaint()
end

local function ResetAll()
	local store = Store()
	store[Window():GetMode()] = nil
	store.edgeAccent = nil
	Touch(true)
end

local function FontName(role)
	local fonts = Store().fonts
	return fonts and fonts[role]
end

local function SetFontRole(role, name, page)
	local store = Store()
	store.fonts = store.fonts or {}
	if role == 'base' and name == BUI.C.WINDOW_FONT then name = nil end
	store.fonts[role] = name
	store.name = nil
	if role == 'base' then BUI.ApplyWindowFont() else Repaint(true) end
	page:Resize()
end

local function ResetFonts(page)
	local store = Store()
	store.fonts = nil
	store.name = nil
	BUI.ApplyWindowFont()
	page:Resize()
end

local function EffectiveFont(role)
	return FontName(role) or FontName('base') or BUI.C.WINDOW_FONT
end

local function SavedThemes()
	return BUI.db.global.savedThemes
end

local function FindSaved(name)
	for index, saved in ipairs(SavedThemes()) do
		if saved.name == name then return index, saved end
	end
end

local function ActiveLook()
	local store = Store()
	local name = store.name
	if name then
		for _, preset in ipairs(PRESETS) do
			if preset.name == name and PresetMatches(preset) then return preset end
		end
		local _, saved = FindSaved(name)
		if saved and BUI.SameThemeLook(saved.theme, store) then return saved end
	end
	local preset = ActivePreset()
	if preset then return preset end
	for _, saved in ipairs(SavedThemes()) do
		if BUI.SameThemeLook(saved.theme, store) then return saved end
	end
end

local function CurrentLook()
	local theme = CopyTable(Store())
	theme.name = nil
	return theme
end

local function ApplySaved(saved, page)
	local store = Store()
	wipe(store)
	for key, value in pairs(CopyTable(saved.theme)) do store[key] = value end
	store.name = saved.name
	BUI.ApplyWindowFont()
	BUI.Painter.Repaint()
	page:Resize()
end

local function Keep(name, theme, page, adopt)
	local _, existing = FindSaved(name)
	local function Write()
		local saved = SavedThemes()
		local entry = existing or {}
		entry.name, entry.theme, entry.time = name, theme, time()
		if not existing then saved[#saved + 1] = entry end
		if adopt then Store().name = name end
		page:RebuildCurrent()
		Toast.Success(existing and 'Theme replaced' or 'Theme saved', name, ToastOptions())
	end
	if not existing then return Write() end
	Modals.Confirm({
		title = 'Replace theme',
		message = '"' .. name .. '" is already saved. Replace it with this look?',
		confirmText = 'Replace',
		onConfirm = Write,
	})
end

local function AskName(title, message, defaultName, onName)
	Modals.Input({
		title = title,
		message = message,
		defaultText = defaultName,
		confirmText = 'Save',
		onConfirm = function(text)
			local name = strtrim(text)
			if name ~= '' then onName(name) end
		end,
	})
end

local function SaveCurrent(page)
	AskName('Save theme', 'Name the look you have now.', '', function(name) Keep(name, CurrentLook(), page, true) end)
end

local function ImportTheme(page)
	Modals.Input({
		title = 'Import theme',
		message = 'Paste a BluUI theme string.',
		confirmText = 'Import',
		onConfirm = function(text)
			local theme, detail = BUI.ExportImport.DecodeTheme(text)
			if not theme then
				Toast.Error('Import failed', detail, ToastOptions())
				return
			end
			AskName('Name the theme', 'It goes into your saved themes, ready to apply.', detail or 'Imported', function(name) Keep(name, theme, page) end)
		end,
	})
end

local function ExportSaved(saved)
	Modals.Copy({
		title = 'Export "' .. saved.name .. '"',
		message = 'The string is selected. Press Ctrl+C to copy it.',
		text = BUI.ExportImport.ExportTheme(saved.name, saved.theme),
	})
end

local function ExportCurrent()
	local look = ActiveLook()
	Modals.Copy({
		title = 'Export theme',
		message = 'The string is selected. Press Ctrl+C to copy it.',
		text = BUI.ExportImport.ExportTheme(look and look.name or 'Theme', Store()),
	})
end

local function ForgetSaved(index, saved, page)
	Modals.Confirm({
		title = 'Forget theme',
		message = 'Remove "' .. saved.name .. '" from your saved themes?',
		confirmText = 'Remove',
		onConfirm = function()
			table.remove(SavedThemes(), index)
			page:RebuildCurrent()
		end,
	})
end

local function Count(map)
	local count = 0
	if map then
		for _ in pairs(map) do count = count + 1 end
	end
	return count
end

local function CountText(count)
	return count > 0 and (count .. ' custom') or 'Default'
end

local function SavedColor(theme, role)
	local color = theme.dark and theme.dark[role] or Layout.DefaultColor(role, 'dark')
	return color[1], color[2], color[3], color[4] or 1
end

local function ColorNote(theme)
	return 'Colors: ' .. CountText(Count(theme.dark)) .. '. Fonts: ' .. CountText(Count(theme.fonts))
end

local function AddColorRow(board, entry)
	board:AddColor(entry.name, entry.sub, {
		get = function() return Window():Color(entry.role) end,
		custom = function() return IsCustom(entry.role) end,
		pick = function(anchor) PickRole(entry.role, anchor) end,
		reset = function() SetRole(entry.role, nil) end,
	})
end

local function PercentItems(steps, current, onPick)
	local items = {}
	for _, step in ipairs(steps) do
		items[#items + 1] = { text = step .. '%', checked = step == current, callback = function() onPick(step) end }
	end
	return items
end

local function WindowScale()
	return BUI.db.global.windowScale
end

local function SetWindowScale(percent)
	BUI.PageEngine.SetWindowScale(percent)
	Repaint()
end

local function AddSizeRow(board)
	board:AddPicker('Size', 'Shrink or grow the whole window. Every page, menu and popup scales with it.', {
		width = DROPDOWN_WIDTH,
		search = 'Window size scale smaller bigger',
		items = function() return PercentItems(WINDOW_SCALE_STEPS, WindowScale(), SetWindowScale) end,
		label = function() return WindowScale() .. '%' end,
		custom = function() return WindowScale() ~= 100 end,
		resetTip = 'Back to full size',
		reset = function() SetWindowScale(100) end,
	})
end

local function LookItems(page)
	local active = ActiveLook()
	local items = {}
	for _, preset in ipairs(PRESETS) do
		items[#items + 1] = { text = preset.name, checked = preset == active, callback = function() ApplyPreset(preset) end }
	end

	local saved = SavedThemes()
	if #saved > 0 then items[#items + 1] = { title = 'Saved' } end
	for _, entry in ipairs(saved) do
		items[#items + 1] = { text = entry.name, checked = entry == active, callback = function() ApplySaved(entry, page) end }
	end
	return items
end

local function AddPresetRow(ui, board, page)
	board:AddPicker('Preset', 'A finished look for the whole window. It keeps your border and clears your other color changes.', {
		width = PRESET_DROPDOWN_WIDTH,
		sample = ui.SplitSwatch,
		paint = function(swatch)
			swatch.left:SetVertexColor(Window():Color('page'))
			swatch.right:SetVertexColor(Window():Color('text'))
		end,
		items = function() return LookItems(page) end,
		label = function()
			local active = ActiveLook()
			return active and active.name or 'Custom'
		end,
		custom = HasOverrides,
		resetTip = 'Back to the default colors',
		reset = ResetAll,
	})
end

local function AddSavedRow(ui, board, page, index, entry)
	local row = board:AddRow(entry.name, 'Saved ' .. date('%d %b %Y', entry.time) .. '. ' .. ColorNote(entry.theme) .. '.', SAVED_ROOM)

	local forget = ui.IconButton(row, 'delete', 'Forget this theme', function() ForgetSaved(index, entry, page) end, 'danger')
	forget:SetPoint('RIGHT', -ui.ROW_INSET, 0)
	local export = ui.Button(row, 'Export', 'secondary', function() ExportSaved(entry) end, 'copy')
	export:SetPoint('RIGHT', forget, 'LEFT', -BUTTON_GAP, 0)
	local apply = ui.Button(row, 'Apply', 'primary', function() ApplySaved(entry, page) end)
	apply:SetPoint('RIGHT', export, 'LEFT', -BUTTON_GAP, 0)
	local applied = ui.Status(row, 'Applied')
	applied:SetPoint('RIGHT', export, 'LEFT', -BUTTON_GAP, 0)

	local swatch = ui.SplitSwatch(row, SWATCH_SIZE)
	swatch:SetPoint('RIGHT', export, 'LEFT', -SAVED_SWATCH_GAP, 0)
	swatch.left:SetVertexColor(SavedColor(entry.theme, 'page'))
	swatch.right:SetVertexColor(SavedColor(entry.theme, 'text'))

	ui.Bind(row, function()
		local active = ActiveLook() == entry
		apply:SetShown(not active)
		applied:SetShown(active)
	end)
end

local function AddSavedThemes(ui, board, page)
	board:AddCaption('Saved themes', 'Keep the look you have now under a name, bring it back later, or pass it on as a string.', {
		{ text = 'Import', onClick = function() ImportTheme(page) end },
		{ text = 'Export', icon = 'copy', onClick = ExportCurrent },
		{ style = 'primary', text = 'Save current', icon = 'save', onClick = function() SaveCurrent(page) end },
	})
	local saved = SavedThemes()
	if #saved == 0 then board:AddRow('Nothing saved yet', 'Save current keeps the look you have now') end
	for index, entry in ipairs(saved) do AddSavedRow(ui, board, page, index, entry) end
end

local SEPARATORS = {
	{ value = 'dotted', text = 'Dotted' },
	{ value = 'solid', text = 'Solid' },
}

local function SetSeparators(value)
	Store().separators = value ~= 'dotted' and value or nil
	Touch(false)
end

local function AddSeparatorRow(board)
	board:AddPicker('Separators', 'The lines under headers, tabs and sections', {
		width = DROPDOWN_WIDTH,
		search = 'Separators dotted solid lines',
		items = function()
			local current = Window():Separators()
			local items = {}
			for _, entry in ipairs(SEPARATORS) do
				items[#items + 1] = { text = entry.text, checked = entry.value == current, callback = function() SetSeparators(entry.value) end }
			end
			return items
		end,
		label = function() return Window():Separators() == 'solid' and 'Solid' or 'Dotted' end,
		custom = function() return Window():Separators() ~= 'dotted' end,
		resetTip = 'Back to dotted',
		reset = function() SetSeparators('dotted') end,
	})
end

local function AddOpacityRow(board, entry)
	local role = entry.role
	board:AddPicker(entry.name .. ' opacity', 'How much of the game shows through', {
		width = DROPDOWN_WIDTH,
		search = entry.name .. ' opacity see through',
		items = function() return PercentItems(OPACITY_STEPS, Opacity(role), function(percent) SetOpacity(role, percent) end) end,
		label = function() return Opacity(role) .. '%' end,
		custom = function() return Opacity(role) ~= DefaultOpacity(role) end,
		resetTip = 'Back to default',
		reset = function() SetOpacity(role, DefaultOpacity(role)) end,
	})
end

local function AddFontRow(board, page, entry)
	local role = entry.role
	board:AddPicker(entry.name, entry.sub, {
		width = FONT_DROPDOWN_WIDTH,
		items = function()
			local current = entry.main and EffectiveFont(role) or FontName(role)
			local items = {}
			if not entry.main then
				items[1] = { text = 'Same as Font', checked = current == nil, callback = function() SetFontRole(role, nil, page) end }
			end
			for _, font in ipairs(BUI.BuildFontDropdownItems()) do
				items[#items + 1] = { text = font.text, fontPath = font.fontPath, checked = font.value == current, callback = function() SetFontRole(role, font.value, page) end }
			end
			return items
		end,
		label = function() return EffectiveFont(role) end,
		custom = function() return FontName(role) ~= nil end,
		resetTip = entry.main and 'Back to the BluUI font' or 'Back to the main font',
		reset = function() SetFontRole(role, nil, page) end,
	})
end

local function AddColorGroup(board, group)
	board:AddCaption(group.title, group.description, {
		{ text = 'Reset', icon = 'reset', onClick = function() ResetRoles(group.roles) end },
	})
	for _, entry in ipairs(group.roles) do
		AddColorRow(board, entry)
		if entry.opacity then AddOpacityRow(board, entry) end
	end
	if group.separators then AddSeparatorRow(board) end
end

local function ThemeSections(ui, _, parent, width, page)
	local board = ui.Board(parent, width, {
		stacked = true,
		compact = true,
		title = 'Theme',
		description = 'The size, colors and fonts of every BluUI window. Hover a name to see what it changes.',
	})
	board:AddCaption('Window')
	AddSizeRow(board)
	AddPresetRow(ui, board, page)

	AddSavedThemes(ui, board, page)

	board:AddCaption('Fonts', 'Pick a font for the whole window, then give any kind of text its own face if you want.', {
		{ text = 'Reset', icon = 'reset', onClick = function() ResetFonts(page) end },
	})
	for _, entry in ipairs(FONT_ROLES) do AddFontRow(board, page, entry) end

	for _, group in ipairs(COLOR_SECTIONS) do AddColorGroup(board, group) end
	return { board }
end

BUI.ThemePage = { Sections = ThemeSections }
