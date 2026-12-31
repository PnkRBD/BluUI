local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Modals = BUILib.Modals
local Toast = BUILib.Toast
local Difference = BUI.ThemeColors.Difference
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

-- finished themes set every color, in the hex their palette publishes
local FINISHED = {
	{ name = 'Tokyo Night', colors = {
		page = '1A1B26', sidebar = '16161E', edge = '292E42', sidebarEdge = '101014', panel = '1D1F2B', card = '202330', cardEdge = '292E42',
		rule = '292E42', dots = '3B4261', input = '16161E', inputEdge = '292E42', control = '3B4261', secondary = '292E42', secondaryText = 'C0CAF5',
		text = 'C0CAF5', muted = '9AA5CE', faint = '737AA2', accent = '7AA2F7', positive = '9ECE6A', danger = 'F7768E',
		skinBorder = '292E42', skinLine = '24283B', skinTitle = 'C0CAF5', skinText = 'A9B1D6', skinLabel = '9AA5CE',
	} },
	{ name = 'Dracula', colors = {
		page = '282A36', sidebar = '21222C', edge = '343746', sidebarEdge = '191A21', panel = '2E313E', card = '343746', cardEdge = '44475A',
		rule = '44475A', dots = '44475A', input = '21222C', inputEdge = '191A21', control = '44475A', secondary = '44475A', secondaryText = 'F8F8F2',
		text = 'F8F8F2', muted = 'ADB5CE', faint = '8F9ABD', accent = 'BD93F9', positive = '50FA7B', danger = 'FF5555',
		skinBorder = '44475A', skinLine = '343746', skinTitle = 'F8F8F2', skinText = 'F8F8F2', skinLabel = 'ADB5CE',
	} },
	{ name = 'Ayu Dark', colors = {
		page = '10141C', sidebar = '0D1017', edge = '1B1F29', sidebarEdge = '1B1F29', panel = '181D27', card = '141821', cardEdge = '262B37',
		rule = '262B37', dots = '262B37', input = '0D1017', inputEdge = '262B37', control = '2C3341', secondary = '262B37', secondaryText = 'FCF8EC',
		text = 'FCF8EC', muted = '8E9CBA', faint = '6A758D', accent = 'E6B450', positive = 'AAD94C', danger = 'F07178',
		skinBorder = '262B37', skinLine = '1B1F29', skinTitle = 'FCF8EC', skinText = 'BFBDB6', skinLabel = '8E9CBA',
	} },
	{ name = 'Synthwave \'84', colors = {
		page = '262335', sidebar = '241B2F', edge = '463465', sidebarEdge = '171520', panel = '302743', card = '2A2139', cardEdge = '463465',
		rule = '463465', dots = '463465', input = '171520', inputEdge = '37294D', control = '463465', secondary = '463465', secondaryText = 'FFFFFF',
		text = 'FFFFFF', muted = 'B6B1B1', faint = '848BBD', accent = 'FF7EDB', positive = '72F1B8', danger = 'FE4450',
		skinBorder = '463465', skinLine = '37294D', skinTitle = 'FFFFFF', skinText = 'FFFFFF', skinLabel = 'B6B1B1',
	} },
	{ name = 'Rosé Pine', colors = {
		page = '191724', sidebar = '191724', edge = '26233A', sidebarEdge = '26233A', panel = '1F1D2E', card = '1F1D2E', cardEdge = '393552',
		rule = '393552', dots = '393552', input = '26233A', inputEdge = '26233A', control = '393552', secondary = '26233A', secondaryText = 'E0DEF4',
		text = 'E0DEF4', muted = '908CAA', faint = '7F7B98', accent = 'EB6F92', positive = '9CCFD8', danger = 'EB6F92',
		skinBorder = '393552', skinLine = '26233A', skinTitle = 'E0DEF4', skinText = 'E0DEF4', skinLabel = '908CAA',
	} },
}
-- these take the color of another one
local FOLLOWS = { bar = 'sidebar', skinBackground = 'page', captionLine = 'rule', textbox = 'input', controlText = 'text', barText = 'text', barIcon = 'muted' }

local function Color(hex)
	local red, green, blue = hex:match('(%x%x)(%x%x)(%x%x)')
	return { tonumber(red, 16) / 255, tonumber(green, 16) / 255, tonumber(blue, 16) / 255, 1 }
end

for _, look in ipairs(FINISHED) do
	local theme = {}
	for role, hex in pairs(look.colors) do theme[role] = Color(hex) end
	for role, source in pairs(FOLLOWS) do theme[role] = Color(look.colors[source]) end
	-- as see-through as Glass
	theme.page[4], theme.skinBackground[4] = DEFAULT_PAGE[4], SKIN_FILL[4]
	table.insert(PRESETS, { name = look.name, theme = theme })
end

-- a preset counts as picked when these match, the rest can be yours
local PRESET_ROLES = { 'page', 'bar', 'sidebar', 'sidebarEdge' }

local BASE_FONT = { role = 'base', name = 'Font', tip = 'Every kind of text, unless it picks its own' }
local OTHER_FONTS = {
	{ role = 'title', name = 'Titles', tip = 'Bold text: headings, names and the window name' },
	{ role = 'body', name = 'Descriptions', tip = 'Copy under titles and values in tables' },
	{ role = 'hint', name = 'Hints', tip = 'Column headings, captions and placeholders' },
	{ role = 'control', name = 'Controls', tip = 'Dropdowns, buttons and the search field' },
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

-- a finished theme's border goes with it, it isn't an old one of yours
local function IsThemeBorder(border)
	for _, preset in ipairs(PRESETS) do
		local edge = preset.theme.edge
		if edge and Difference(edge, border[1], border[2], border[3], border[4] or 1) < 0.004 then return true end
	end
	return false
end

-- a look can bring an accent, or take one away
local function RefreshAccent()
	BUILib.Colors.RefreshAccent()
	BUI.PageEngine.MarkPagesStale()
end

local function ApplyPreset(preset)
	local store = Store()
	local border = store.dark and store.dark.edge
	-- there's no border setting anymore, Glass is the way back from an old one
	if preset == GLASS then
		border = nil
		store.edgeAccent = nil
	elseif border and IsThemeBorder(border) then
		border = nil
	end

	store.dark = { edge = border }
	MergeTable(store.dark, CopyTable(preset.theme))
	store.name = preset.name
	Window():SetMode('dark')
	RefreshAccent()
	BUI.Painter.Repaint()
end

local function ApplySaved(saved, page)
	local store = Store()
	wipe(store)
	MergeTable(store, CopyTable(saved.theme))
	store.name = saved.name
	BUI.ApplyWindowFont()
	RefreshAccent()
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
	-- left of the drop-down, so it lines up with the one under it
	return { slot = 'swatch', build = function(row)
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

local function OtherFonts(page)
	local options = {}
	for index, entry in ipairs(OTHER_FONTS) do options[index] = FontOption(entry, page) end

	local tool = Kit.Letters('Other fonts', options)
	tool.slot = 'swatch'
	return tool
end

BUI.ThemePage = {}

function BUI.ThemePage.Sections(ui, _, parent, width, page)
	local look = Kit.Board(ui, parent, width, 'Look')
	local left, right = look:AddHalves()
	look:AddTools('Theme', 'A finished look for the whole window, it clears your other color changes', { half = left, ThemeTool(page), MoreTool(ui, page) })
	look:AddTools(BASE_FONT.name, BASE_FONT.tip, { half = right, FontOption(BASE_FONT, page), OtherFonts(page) })
	Kit.AddRow(look, { SIZE, SEPARATOR })
	return { look, BUI.ThemeColors.Board(ui, parent, width) }
end
