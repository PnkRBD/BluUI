local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Modals = BUILib.Modals
local Toast = BUILib.Toast
local Kit = BUI.OptionsKit
local Window = Kit.Window

local MENU_WIDTH = { small = 112, preset = 140, font = 200 }
local SAVED = { room = 300, swatch = 22, swatchGap = 90, gap = 10 }

local function PercentEntries(...)
	local entries = {}
	for index, percent in ipairs({ ... }) do entries[index] = { value = percent, text = percent .. '%' } end
	return entries
end

local OPACITIES = PercentEntries(100, 98, 97, 95, 90, 85, 80, 70, 50, 30, 20, 10)
local WINDOW_SCALES = PercentEntries(120, 110, 100, 95, 90, 85, 80, 75, 70)
local SEPARATORS = {
	{ value = 'dotted', text = 'Dotted' },
	{ value = 'solid', text = 'Solid' },
}

local DEFAULT_PAGE = Layout.DefaultColor('page', 'dark')
local SKIN_FILL = Layout.DefaultColor('skinBackground', 'dark')
local SKIN_EDGE = Layout.DefaultColor('skinBorder', 'dark')
local SKIN_TILE = { 0.03, 0.03, 0.036, 1 }
local PRESETS = {
	{ name = 'Glass', theme = {} },
	{ name = 'Solid', theme = { page = { DEFAULT_PAGE[1], DEFAULT_PAGE[2], DEFAULT_PAGE[3], 1 } } },
	{ name = 'Black', theme = { page = { 0, 0, 0, 1 }, sidebarEdge = { 0.12, 0.12, 0.13, 1 } } },
	{ name = 'Installer', theme = { page = SKIN_FILL, sidebarEdge = SKIN_EDGE, panel = SKIN_TILE, card = SKIN_TILE, cardEdge = SKIN_EDGE } },
	{ name = 'Graphite', theme = { page = { 0.11, 0.115, 0.125, 1 }, sidebarEdge = { 0.17, 0.18, 0.2, 1 } } },
	{ name = 'Forest', theme = { page = { 0.03, 0.06, 0.045, 1 }, sidebarEdge = { 0.09, 0.17, 0.125, 1 } } },
	{ name = 'Plum', theme = { page = { 0.06, 0.035, 0.075, 1 }, sidebarEdge = { 0.17, 0.1, 0.2, 1 } } },
}
-- a preset counts as picked when these match, the rest can be yours
local PRESET_ROLES = { 'page', 'bar', 'sidebar', 'sidebarEdge' }

local FONT_ROLES = {
	{ role = 'base', name = 'Font', sub = 'Every kind of text, unless it picks its own below' },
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

local function Store()
	return BUI.GetDB().windowTheme
end

-- game windows listen to the painter, ours only need the repaint
local function Repaint(isSkinned)
	Kit.Repaint()
	if isSkinned then BUI.Painter.Repaint() end
end

-- any change by hand means it's not that preset or saved theme anymore
local function Touch(isSkinned)
	Store().name = nil
	Repaint(isSkinned)
end

local function ToastOptions()
	return { style = 'bar', parent = Window().frame }
end

local function CustomColors()
	return Store()[Window():GetMode()]
end

local function CustomColor(role)
	local colors = CustomColors()
	return colors and colors[role]
end

local function IsSkinRole(role)
	return role:sub(1, 4) == 'skin'
end

local function SetRole(role, color)
	local store, mode = Store(), Window():GetMode()
	store[mode] = store[mode] or {}
	store[mode][role] = color
	Touch(IsSkinRole(role))
end

local function ResetRoles(entries)
	local colors, isSkinned = CustomColors() or {}, false
	for _, entry in ipairs(entries) do
		colors[entry.role] = nil
		isSkinned = isSkinned or IsSkinRole(entry.role)
	end
	Touch(isSkinned)
end

local function PickRole(role, anchor)
	local previous = CustomColor(role)
	local red, green, blue, alpha = Window():Color(role)
	BUILib.Controls.OpenColorPicker({
		r = red, g = green, b = blue, a = alpha, hasOpacity = true, anchorTo = anchor,
		callback = function(newRed, newGreen, newBlue, newAlpha, isCancelled)
			local picked = { newRed, newGreen, newBlue, newAlpha }
			if isCancelled then picked = previous end
			SetRole(role, picked)
		end,
	})
end

local function AddColorRow(board, entry)
	local role = entry.role
	board:AddColor(entry.name, entry.sub, {
		get = function() return Window():Color(role) end,
		custom = function() return CustomColor(role) ~= nil end,
		pick = function(anchor) PickRole(role, anchor) end,
		reset = function() SetRole(role, nil) end,
	})
end

local function AddOpacityRow(board, entry)
	local role = entry.role

	local function Opacity()
		local _, _, _, alpha = Window():Color(role)
		return math.round(alpha * 100)
	end

	local function DefaultOpacity()
		return math.round(Layout.DefaultColor(role, Window():GetMode())[4] * 100)
	end

	local function SetOpacity(percent)
		local red, green, blue = Window():Color(role)
		SetRole(role, { red, green, blue, percent / 100 })
	end

	board:AddPicker(entry.name .. ' opacity', 'How much of the game shows through', {
		width = MENU_WIDTH.small,
		search = entry.name .. ' opacity see through',
		items = function() return Kit.MenuItems(OPACITIES, Opacity(), SetOpacity) end,
		label = function() return Opacity() .. '%' end,
		custom = function() return Opacity() ~= DefaultOpacity() end,
		resetTip = 'Back to default',
		reset = function() SetOpacity(DefaultOpacity()) end,
	})
end

local function AddSeparatorRow(board)
	local function Separators() return Window():Separators() end
	local function SetSeparators(value)
		Store().separators = value ~= 'dotted' and value or nil
		Touch(false)
	end

	board:AddPicker('Separators', 'The lines under headers, tabs and sections', {
		width = MENU_WIDTH.small,
		search = 'Separators dotted solid lines',
		items = function() return Kit.MenuItems(SEPARATORS, Separators(), SetSeparators) end,
		label = function() return Separators() == 'solid' and 'Solid' or 'Dotted' end,
		custom = function() return Separators() ~= 'dotted' end,
		resetTip = 'Back to dotted',
		reset = function() SetSeparators('dotted') end,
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

local function PresetMatches(preset)
	local window = Window()
	if window:GetMode() ~= 'dark' then return false end

	for _, role in ipairs(PRESET_ROLES) do
		local red, green, blue, alpha = window:Color(role)
		local wanted = preset.theme[role] or Layout.DefaultColor(role, 'dark')
		local difference = math.abs(red - wanted[1]) + math.abs(green - wanted[2]) + math.abs(blue - wanted[3]) + math.abs(alpha - wanted[4])
		if difference > 0.004 then return false end
	end
	return true
end

-- name is optional, without it the first one that looks the same will do
local function FindLook(name)
	for _, preset in ipairs(PRESETS) do
		if (not name or preset.name == name) and PresetMatches(preset) then return preset end
	end
	for _, saved in ipairs(BUI.db.global.savedThemes) do
		if (not name or saved.name == name) and BUI.SameThemeLook(saved.theme, Store()) then return saved end
	end
end

-- two looks can match, the name says which one was picked
local function ActiveLook()
	local name = Store().name
	return name and FindLook(name) or FindLook()
end

local function ApplyPreset(preset)
	local store = Store()
	store.dark = { edge = store.dark and store.dark.edge }
	MergeTable(store.dark, CopyTable(preset.theme))
	store.name = preset.name
	Window():SetMode('dark')
	BUI.Painter.Repaint()
end

local function ApplySaved(saved, page)
	local store = Store()
	wipe(store)
	MergeTable(store, CopyTable(saved.theme))
	store.name = saved.name
	BUI.ApplyWindowFont()
	BUI.Painter.Repaint()
	page:Resize()
end

local function LookItems(page)
	local active = ActiveLook()
	local items = {}
	for index, preset in ipairs(PRESETS) do
		items[index] = { text = preset.name, checked = preset == active, callback = function() ApplyPreset(preset) end }
	end

	local savedThemes = BUI.db.global.savedThemes
	if #savedThemes > 0 then table.insert(items, { title = 'Saved' }) end
	for _, saved in ipairs(savedThemes) do
		table.insert(items, { text = saved.name, checked = saved == active, callback = function() ApplySaved(saved, page) end })
	end
	return items
end

local function AddPresetRow(ui, board, page)
	board:AddPicker('Preset', 'A finished look for the whole window. It keeps your border and clears your other color changes.', {
		width = MENU_WIDTH.preset,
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
		custom = function() return next(CustomColors() or {}) ~= nil or Store().edgeAccent ~= nil end,
		resetTip = 'Back to the default colors',
		reset = function()
			Store()[Window():GetMode()] = nil
			Store().edgeAccent = nil
			Touch(true)
		end,
	})
end

local function AddSizeRow(board)
	local function Scale() return BUI.db.global.windowScale end
	local function SetScale(percent)
		BUI.PageEngine.SetWindowScale(percent)
		Kit.Repaint()
	end

	board:AddPicker('Size', 'Shrink or grow the whole window. Every page, menu and popup scales with it.', {
		width = MENU_WIDTH.small,
		search = 'Window size scale smaller bigger',
		items = function() return Kit.MenuItems(WINDOW_SCALES, Scale(), SetScale) end,
		label = function() return Scale() .. '%' end,
		custom = function() return Scale() ~= 100 end,
		resetTip = 'Back to full size',
		reset = function() SetScale(100) end,
	})
end

local function Keep(name, theme, page, isCurrent)
	local savedThemes = BUI.db.global.savedThemes
	local _, existing = FindInTableIf(savedThemes, function(saved) return saved.name == name end)

	local function Write()
		local saved = existing or {}
		saved.name, saved.theme, saved.time = name, theme, time()
		if not existing then table.insert(savedThemes, saved) end
		if isCurrent then Store().name = name end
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
	AskName('Save theme', 'Name the look you have now.', '', function(name)
		local theme = CopyTable(Store())
		theme.name = nil
		Keep(name, theme, page, true)
	end)
end

local function ImportTheme(page)
	Modals.Input({
		title = 'Import theme',
		message = 'Paste a BluUI theme string.',
		confirmText = 'Import',
		onConfirm = function(text)
			-- the second one is its name, or what went wrong
			local theme, detail = BUI.ExportImport.DecodeTheme(text)
			if not theme then return Toast.Error('Import failed', detail, ToastOptions()) end

			AskName('Name the theme', 'It goes into your saved themes, ready to apply.', detail or 'Imported', function(name) Keep(name, theme, page) end)
		end,
	})
end

local function ShowExport(title, name, theme)
	Modals.Copy({
		title = title,
		message = 'The string is selected. Press Ctrl+C to copy it.',
		text = BUI.ExportImport.ExportTheme(name, theme),
	})
end

local function ForgetSaved(index, saved, page)
	Modals.Confirm({
		title = 'Forget theme',
		message = 'Remove "' .. saved.name .. '" from your saved themes?',
		confirmText = 'Remove',
		onConfirm = function()
			table.remove(BUI.db.global.savedThemes, index)
			page:RebuildCurrent()
		end,
	})
end

local function CountText(custom)
	local count = CountTable(custom or {})
	return count > 0 and count .. ' custom' or 'Default'
end

local function AddSavedRow(ui, board, page, index, saved)
	local theme = saved.theme
	local about = ('Saved %s. Colors: %s. Fonts: %s.'):format(date('%d %b %Y', saved.time), CountText(theme.dark), CountText(theme.fonts))
	local row = board:AddRow(saved.name, about, SAVED.room)

	local forget = ui.IconButton(row, 'delete', 'Forget this theme', function() ForgetSaved(index, saved, page) end, 'danger')
	forget:SetPoint('RIGHT', -ui.ROW_INSET, 0)
	local export = ui.Button(row, 'Export', 'secondary', function() ShowExport('Export "' .. saved.name .. '"', saved.name, theme) end, 'copy')
	export:SetPoint('RIGHT', forget, 'LEFT', -SAVED.gap, 0)
	local apply = ui.Button(row, 'Apply', 'primary', function() ApplySaved(saved, page) end)
	apply:SetPoint('RIGHT', export, 'LEFT', -SAVED.gap, 0)
	local applied = ui.Status(row, 'Applied')
	applied:SetPoint('RIGHT', export, 'LEFT', -SAVED.gap, 0)

	local swatch = ui.SplitSwatch(row, SAVED.swatch)
	swatch:SetPoint('RIGHT', export, 'LEFT', -SAVED.swatchGap, 0)
	swatch.left:SetVertexColor(Layout.ThemeColor(theme, 'page', 'dark'))
	swatch.right:SetVertexColor(Layout.ThemeColor(theme, 'text', 'dark'))

	ui.Bind(row, function()
		local isActive = ActiveLook() == saved
		apply:SetShown(not isActive)
		applied:SetShown(isActive)
	end)
end

local function AddSavedThemes(ui, board, page)
	board:AddCaption('Saved themes', 'Keep the look you have now under a name, bring it back later, or pass it on as a string.', {
		{ text = 'Import', onClick = function() ImportTheme(page) end },
		{ text = 'Export', icon = 'copy', onClick = function()
			local look = ActiveLook()
			ShowExport('Export theme', look and look.name or 'Theme', Store())
		end },
		{ style = 'primary', text = 'Save current', icon = 'save', onClick = function() SaveCurrent(page) end },
	})
	local savedThemes = BUI.db.global.savedThemes
	if #savedThemes == 0 then board:AddRow('Nothing saved yet', 'Save current keeps the look you have now') end
	for index, saved in ipairs(savedThemes) do AddSavedRow(ui, board, page, index, saved) end
end

local function FontName(role)
	local fonts = Store().fonts
	return fonts and fonts[role]
end

local function ShownFont(role)
	return FontName(role) or FontName('base') or BUI.C.WINDOW_FONT
end

local function SetFont(role, name, page)
	local store = Store()
	store.fonts = store.fonts or {}
	store.fonts[role] = name
	store.name = nil
	if role == 'base' then BUI.ApplyWindowFont() else Repaint(true) end
	page:Resize()
end

local function AddFontRow(board, page, entry)
	local role = entry.role
	local isMain = role == 'base'

	local function Pick(name)
		-- the shipped font doesn't get saved
		if isMain and name == BUI.C.WINDOW_FONT then name = nil end
		SetFont(role, name, page)
	end

	local function Reset()
		SetFont(role, nil, page)
	end

	board:AddPicker(entry.name, entry.sub, {
		width = MENU_WIDTH.font,
		items = function()
			if isMain then return Kit.MenuItems(BUI.BuildFontDropdownItems(), ShownFont(role), Pick) end

			local items = Kit.MenuItems(BUI.BuildFontDropdownItems(), FontName(role), Pick)
			table.insert(items, 1, { text = 'Same as Font', checked = FontName(role) == nil, callback = Reset })
			return items
		end,
		label = function() return ShownFont(role) end,
		custom = function() return FontName(role) ~= nil end,
		resetTip = isMain and 'Back to the BluUI font' or 'Back to the main font',
		reset = Reset,
	})
end

local function AddFonts(board, page)
	board:AddCaption('Fonts', 'Pick a font for the whole window, then give any kind of text its own face if you want.', {
		{ text = 'Reset', icon = 'reset', onClick = function()
			Store().fonts = nil
			Store().name = nil
			BUI.ApplyWindowFont()
			page:Resize()
		end },
	})
	for _, entry in ipairs(FONT_ROLES) do AddFontRow(board, page, entry) end
end

BUI.ThemePage = {}

function BUI.ThemePage.Sections(ui, _, parent, width, page)
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Theme',
		description = 'The size, colors and fonts of every BluUI window. Hover a name to see what it changes.',
	})
	board:AddCaption('Window')
	AddSizeRow(board)
	AddPresetRow(ui, board, page)
	AddSavedThemes(ui, board, page)
	AddFonts(board, page)
	for _, group in ipairs(COLOR_SECTIONS) do AddColorGroup(board, group) end
	return { board }
end
