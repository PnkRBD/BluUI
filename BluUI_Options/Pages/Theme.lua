local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Modals = BUILib.Modals
local Toast = BUILib.Toast
local Kit = BUI.OptionsKit
local Window = Kit.Window

local MENU = { theme = 200, size = 112, font = 160, more = 150 }
local SEPARATOR_WIDTH = 150
local SEPARATORS = {
	{ value = false, text = 'Dotted' },
	{ value = true, text = 'Solid' },
}
local SAME_FONT = 'Same as Font'

local WINDOW_SCALES = {}
for index, percent in ipairs({ 120, 110, 100, 95, 90, 85, 80, 75, 70 }) do
	WINDOW_SCALES[index] = { value = percent, text = percent .. '%' }
end

local DEFAULT_PAGE = Layout.DefaultColor('page', 'dark')
local SKIN_FILL = Layout.DefaultColor('skinBackground', 'dark')
local SKIN_EDGE = Layout.DefaultColor('skinBorder', 'dark')
local SKIN_TILE = { 0.03, 0.03, 0.036, 1 }
local GLASS = { name = 'Glass', theme = {} }
local PRESETS = {
	GLASS,
	{ name = 'Solid', theme = { page = { DEFAULT_PAGE[1], DEFAULT_PAGE[2], DEFAULT_PAGE[3], 1 } } },
	{ name = 'Black', theme = { page = { 0, 0, 0, 1 }, sidebarEdge = { 0.12, 0.12, 0.13, 1 } } },
	{ name = 'Installer', theme = { page = SKIN_FILL, sidebarEdge = SKIN_EDGE, panel = SKIN_TILE, card = SKIN_TILE, cardEdge = SKIN_EDGE } },
	{ name = 'Graphite', theme = { page = { 0.11, 0.115, 0.125, 1 }, sidebarEdge = { 0.17, 0.18, 0.2, 1 } } },
	{ name = 'Forest', theme = { page = { 0.03, 0.06, 0.045, 1 }, sidebarEdge = { 0.09, 0.17, 0.125, 1 } } },
	{ name = 'Plum', theme = { page = { 0.06, 0.035, 0.075, 1 }, sidebarEdge = { 0.17, 0.1, 0.2, 1 } } },
}
-- a preset counts as picked when these match, the rest can be yours
local PRESET_ROLES = { 'page', 'bar', 'sidebar', 'sidebarEdge' }

local BASE_FONT = { role = 'base', name = 'Font', tip = 'Every kind of text, unless it picks its own' }
local OTHER_FONTS = {
	{ role = 'title', name = 'Titles', tip = 'Bold text: headings, names and the window name' },
	{ role = 'body', name = 'Descriptions', tip = 'Copy under titles and values in tables' },
	{ role = 'hint', name = 'Hints', tip = 'Column headings, captions and placeholders' },
	{ role = 'control', name = 'Controls', tip = 'Dropdowns, buttons and the search field' },
}

-- shown sits on the row, more is behind the cog
local COLOR_ROWS = {
	{
		name = 'Window', tip = 'What everything sits on',
		shown = {
			{ role = 'page', name = 'Page', tip = 'Behind everything in the window. Opacity is in the color picker' },
			{ role = 'panel', name = 'Panels', tip = 'Tables and grouped settings. Opacity is in the color picker' },
			{ role = 'card', name = 'Cards', tip = 'Dashboard, help and profile cards' },
		},
		more = {
			{ role = 'cardEdge', name = 'Card outline', tip = 'The thin line around each card' },
			{ role = 'sidebar', name = 'Sidebar', tip = 'Behind the page list' },
			{ role = 'sidebarEdge', name = 'Sidebar edge', tip = 'The line beside the page list' },
			{ role = 'rule', name = 'Lines', tip = 'Between rows and beside the rail' },
			{ role = 'dots', name = 'Dots', tip = 'Under headers, tabs and sections' },
		},
	},
	{
		name = 'Top bar', tip = 'The bar with the window name',
		shown = {
			{ role = 'bar', name = 'Bar', tip = 'Fill behind the title' },
			{ role = 'barText', name = 'Title', tip = 'The window name' },
		},
	},
	{
		name = 'Text', tip = 'Everything you read in here',
		shown = {
			{ role = 'text', name = 'Text', tip = 'Titles, names and values' },
			{ role = 'muted', name = 'Descriptions', tip = 'Copy under titles' },
		},
		more = {
			{ role = 'faint', name = 'Hints', tip = 'Column headings and placeholders' },
			{ role = 'reset', name = 'Reset links', tip = 'Reset and Reset all on every page. Default is your accent color' },
		},
	},
	{
		name = 'Controls', tip = 'What you click on',
		shown = {
			{ role = 'input', name = 'Inputs', tip = 'Dropdowns, buttons, number boxes and the search field' },
			{ role = 'control', name = 'Slider tracks', tip = 'The part of a slider that isn\'t filled' },
			{ role = 'secondary', name = 'Buttons', tip = 'The grey ones, the colored buttons follow your accent color' },
		},
	},
	{
		name = 'Blizzard windows', tip = 'Every game window with our skin on it',
		shown = {
			{ role = 'skinBackground', name = 'Background', tip = 'Behind every skinned game window. Opacity is in the color picker' },
			{ role = 'skinBorder', name = 'Borders', tip = 'Window, button and icon outlines' },
		},
		more = {
			{ role = 'skinTitle', name = 'Titles', tip = 'Headings and names' },
			{ role = 'skinText', name = 'Text', tip = 'Body text and buttons' },
			{ role = 'skinLabel', name = 'Labels', tip = 'Captions and disabled text' },
			{ role = 'skinLine', name = 'Lines', tip = 'Dividers under titles. Opacity is in the color picker' },
		},
	},
}

local function Store()
	return BUI.GetDB().windowTheme
end

local function SavedThemes()
	return BUI.db.global.savedThemes
end

local function ToastOptions()
	return { style = 'bar', parent = Window().frame }
end

local function Difference(wanted, red, green, blue, alpha)
	return math.abs(red - wanted[1]) + math.abs(green - wanted[2]) + math.abs(blue - wanted[3]) + math.abs(alpha - (wanted[4] or 1))
end

local function PresetMatches(preset)
	local window = Window()
	if window:GetMode() ~= 'dark' then return false end

	for _, role in ipairs(PRESET_ROLES) do
		local wanted = preset.theme[role] or Layout.DefaultColor(role, 'dark')
		if Difference(wanted, window:Color(role)) > 0.004 then return false end
	end
	return true
end

-- name is optional, without it the first one that looks the same will do
local function FindLook(name)
	for _, preset in ipairs(PRESETS) do
		if (not name or preset.name == name) and PresetMatches(preset) then return preset end
	end
	for _, saved in ipairs(SavedThemes()) do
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
	local border = store.dark and store.dark.edge
	-- there's no border setting anymore, Glass is the way back from an old one
	if preset == GLASS then
		border = nil
		store.edgeAccent = nil
	end

	store.dark = { edge = border }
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

local function Keep(name, theme, page, isCurrent)
	local savedThemes = SavedThemes()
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

			AskName('Name the theme', 'It goes into the Theme drop-down, under Saved.', detail or 'Imported', function(name) Keep(name, theme, page) end)
		end,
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

local function RemoveSaved(saved, page)
	Modals.Confirm({
		title = 'Remove theme',
		message = 'Remove "' .. saved.name .. '" from your saved themes? The window keeps its look.',
		confirmText = 'Remove',
		onConfirm = function()
			tDeleteItem(SavedThemes(), saved)
			page:RebuildCurrent()
		end,
	})
end

local function OpenThemeMenu(button, page)
	local items = {
		{ text = 'Save this look', callback = function() SaveCurrent(page) end },
		{ text = 'Import', callback = function() ImportTheme(page) end },
		{ text = 'Export', callback = ExportCurrent },
	}
	local look = ActiveLook()
	if tContains(SavedThemes(), look) then
		table.insert(items, { text = 'Remove ' .. look.name, callback = function() RemoveSaved(look, page) end })
	end
	Controls.ContextMenu(items, {
		anchor = button, width = MENU.more, point = 'TOPRIGHT', relPt = 'BOTTOMRIGHT', offsetY = -4, window = Window(),
	})
end

local function ThemeTool(page)
	local entries = {}
	for index, preset in ipairs(PRESETS) do entries[index] = { value = preset, text = preset.name } end
	if #SavedThemes() > 0 then table.insert(entries, { title = 'Saved' }) end
	for _, saved in ipairs(SavedThemes()) do table.insert(entries, { value = saved, text = saved.name }) end

	return {
		entries = entries,
		width = MENU.theme,
		get = function() return ActiveLook() or 'Custom' end,
		set = function(look)
			if tContains(PRESETS, look) then ApplyPreset(look) else ApplySaved(look, page) end
		end,
		default = function() return GLASS end,
	}
end

local function MoreTool(ui, page)
	return { slot = 'icon', build = function(row)
		local button
		button = ui.IconButton(row, 'more', 'Save, import, export', function() OpenThemeMenu(button, page) end)
		return button
	end }
end

local SIZE = {
	label = 'Window size',
	tip = 'Every page, menu and popup scales with it',
	entries = WINDOW_SCALES,
	width = MENU.size,
	get = function() return BUI.db.global.windowScale end,
	set = function(percent) BUI.PageEngine.SetWindowScale(percent) end,
	default = function() return 100 end,
}

local SEPARATOR = {
	label = 'Separators',
	tip = 'The lines under headers, tabs and sections',
	kind = 'choice',
	width = SEPARATOR_WIDTH,
	choices = SEPARATORS,
	get = function() return Window():Separators() == 'solid' end,
	set = function(isSolid)
		Store().separators = isSolid and 'solid' or nil
		Store().name = nil
	end,
	default = function() return false end,
}

local function FontName(role)
	local fonts = Store().fonts
	return fonts and fonts[role]
end

local function SetFont(role, name, page)
	local store = Store()
	store.fonts = store.fonts or {}
	store.fonts[role] = name
	store.name = nil
	if role == 'base' then
		BUI.ApplyWindowFont()
	else
		Kit.Repaint()
		BUI.Painter.Repaint()
	end
	page:Resize()
end

-- whatever the font falls back to doesn't get saved
local function FontOption(entry, page)
	local role = entry.role
	local fallback = role == 'base' and BUI.C.WINDOW_FONT or SAME_FONT
	local entries = BUI.BuildFontDropdownItems()
	if role ~= 'base' then table.insert(entries, 1, { value = SAME_FONT, text = SAME_FONT }) end

	return {
		label = entry.name,
		tip = entry.tip,
		entries = entries,
		width = MENU.font,
		get = function() return FontName(role) or fallback end,
		set = function(name) SetFont(role, name ~= fallback and name or nil, page) end,
		default = function() return fallback end,
	}
end

local function ColorOption(entry)
	local role = entry.role

	local function Default()
		return Layout.DefaultColor(role, Window():GetMode())
	end

	return {
		kind = 'swatch',
		label = entry.name,
		tip = entry.tip,
		tooltip = entry.name .. '\n' .. entry.tip,
		opacity = true,
		get = function() return Window():Color(role) end,
		-- any change by hand means it's not that preset or saved theme anymore
		set = function(red, green, blue, alpha)
			local store, mode = Store(), Window():GetMode()
			local isDefault = Difference(Default(), red, green, blue, alpha) < 0.001
			store[mode] = store[mode] or {}
			store[mode][role] = not isDefault and { red, green, blue, alpha } or nil
			store.name = nil
			if role:sub(1, 4) == 'skin' then BUI.Painter.Repaint() end
		end,
		default = function()
			local color = Default()
			return color[1], color[2], color[3], color[4] or 1
		end,
	}
end

local function MapOptions(entries, MakeOption, page)
	local options = {}
	for index, entry in ipairs(entries) do options[index] = MakeOption(entry, page) end
	return options
end

BUI.ThemePage = {}

function BUI.ThemePage.Sections(ui, _, parent, width, page)
	local look = Kit.Board(ui, parent, width, 'Theme')
	look:AddTools('Theme', 'A finished look for the whole window, it clears your other color changes', { ThemeTool(page), MoreTool(ui, page) })
	look:AddTools(BASE_FONT.name, BASE_FONT.tip, { FontOption(BASE_FONT, page), Kit.Letters('Other fonts', MapOptions(OTHER_FONTS, FontOption, page)) })
	Kit.AddRow(look, { SIZE, SEPARATOR })

	local colors = Kit.Board(ui, parent, width, 'Colors')
	for _, row in ipairs(COLOR_ROWS) do
		local tools = MapOptions(row.shown, ColorOption)
		if row.more then table.insert(tools, Kit.Cog(row.name, MapOptions(row.more, ColorOption))) end
		colors:AddTools(row.name, row.tip, tools)
	end
	return { look, colors }
end
