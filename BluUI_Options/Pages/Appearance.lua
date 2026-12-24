local BUI = BluUI
local BUILib = BUI.BUILibClient
local Hex = BUILib.Layout.HexColor
local Kit = BUI.OptionsKit

local MENU_WIDTH = 200
local BAR_SAMPLE = { width = 60, height = 10, filled = 46 }

local PALETTE = {
	{ name = 'Magenta', color = { 0.83, 0, 0.37 } },
	{ name = 'Crimson', color = { 0.86, 0.16, 0.2 } },
	{ name = 'Ember', color = { 0.95, 0.45, 0.15 } },
	{ name = 'Amber', color = { 0.95, 0.7, 0.2 } },
	{ name = 'Lime', color = { 0.55, 0.85, 0.35 } },
	{ name = 'Emerald', color = { 0.2, 0.75, 0.5 } },
	{ name = 'Teal', color = { 0.35, 0.8, 0.8 } },
	{ name = 'Sky', color = { 0.3, 0.62, 0.95 } },
	{ name = 'Cobalt', color = { 0.25, 0.4, 0.95 } },
	{ name = 'Violet', color = { 0.6, 0.45, 0.95 } },
	{ name = 'Rose', color = { 0.92, 0.4, 0.5 } },
	{ name = 'Snow', color = { 0.92, 0.92, 0.95 } },
}

local FONT_OVERRIDES = {
	{ key = 'cdmFont', name = 'Cooldown Manager', sub = 'Keybind and cooldown text on the icons' },
	{ key = 'powerFont', name = 'Power Bar', sub = 'The primary power bar value' },
	{ key = 'secondaryPowerFont', name = 'Class Resources', sub = 'Combo points, runes and the like' },
	{ key = 'trackingFont', name = 'Custom Bars', sub = 'Text on custom tracking bars' },
}

local COLOR_DESCRIPTIONS = {
	['Power'] = 'Shared by the power bars, unit frames and group frames.',
	['Class Resources'] = 'Combo points, runes, holy power and the rest.',
	['Dispel Types'] = 'Used by dispel highlights, badges and debuff icon borders.',
}

local function General()
	return BUI.GetDB().general
end

local function RaidFrames()
	return BUI.GroupFrames.GetDB().raid
end

local function IsSame(red, green, blue, color)
	return math.abs(red - color[1]) + math.abs(green - color[2]) + math.abs(blue - color[3]) < 0.01
end

local function RefreshAllVisuals()
	BUI.RefreshAllFonts()
	BUI.UnitFrames:Refresh()
	BUI.UnitFrames.UpdatePreviews()
	BUI.CastBar.RefreshAll()
	BUI.CDM.RefreshAll()
	BUI.CustomBars.RefreshAllBars()
	BUI.Power.Primary.Apply()
	BUI.Power.Secondary.UpdateAppearance()
	BUI.Auras.RefreshAll()
	BUI.Datatext.Apply()
	BUI.Minimap.ApplySettings()
	BUI.GroupFrames.RefreshAll()
	BUI.BuffTracking.Display.RefreshAll()
	Kit.Repaint()
end

local function SetGeneral(key, value)
	General()[key] = value
	RefreshAllVisuals()
end

-- while you drag only the page repaints, the real thing waits until you let go
local function PickColor(anchor, color)
	local red, green, blue, alpha = color.get()
	BUILib.Controls.OpenColorPicker({
		r = red, g = green, b = blue, a = alpha, hasOpacity = not color.isSolid, anchorTo = anchor,
		callback = function(newRed, newGreen, newBlue, newAlpha, isCancelled, phase)
			if isCancelled then
				color.set(red, green, blue, alpha, true)
			else
				color.set(newRed, newGreen, newBlue, newAlpha)
			end
			if phase == 'preview' then Kit.Repaint() else color.apply() end
		end,
	})
end

local function AddColorRow(board, name, sub, color)
	local default = color.default
	board:AddColor(name, sub, {
		get = color.get,
		custom = function()
			local red, green, blue, alpha = color.get()
			return not IsSame(red, green, blue, default) or math.abs(alpha - (default[4] or 1)) >= 0.01
		end,
		pick = function(anchor) PickColor(anchor, color) end,
		reset = function()
			color.reset()
			color.apply()
		end,
	})
end

local function ApplyAccent()
	BUILib.Colors.RefreshAccent()
	BUI.PageEngine.MarkPagesStale()
end

local function SetAccent(red, green, blue)
	local general = General()
	local color = general.themeColor
	general.useClassColorTheme = false
	color[1], color[2], color[3], color[4] = red, green, blue, 1
end

local function UseClassColor()
	General().useClassColorTheme = true
	ApplyAccent()
end

local function PickAccent(anchor)
	local wasClassColor = General().useClassColorTheme
	PickColor(anchor, {
		isSolid = true,
		get = function() return unpack(General().themeColor, 1, 3) end,
		set = function(red, green, blue, _, isCancelled)
			SetAccent(red, green, blue)
			General().useClassColorTheme = isCancelled and wasClassColor or false
		end,
		apply = ApplyAccent,
	})
end

local function AccentName()
	local general = General()
	if general.useClassColorTheme then return 'Class color' end

	local red, green, blue = unpack(general.themeColor)
	for _, entry in ipairs(PALETTE) do
		if IsSame(red, green, blue, entry.color) then return entry.name end
	end
	return 'Custom'
end

local function AccentItems(anchor)
	local name = AccentName()
	local items = {
		{ text = 'Class color', checked = General().useClassColorTheme, callback = UseClassColor },
		{ title = 'Palette' },
	}
	for _, entry in ipairs(PALETTE) do
		table.insert(items, { text = entry.name, checked = name == entry.name, callback = function()
			SetAccent(unpack(entry.color))
			ApplyAccent()
		end })
	end
	table.insert(items, { separator = true })
	table.insert(items, { text = 'Custom color', checked = name == 'Custom', callback = function() PickAccent(anchor) end })
	return items
end

local function AddAccent(ui, board)
	board:AddCaption('Accent')
	board:AddPicker('Accent', 'The highlight color for every BluUI window, tab and control. Class color follows the character you are on.', {
		width = 140,
		search = 'Accent color class palette custom',
		sample = function(row, size) return ui.Swatch(row, size, PickAccent) end,
		paint = function(swatch)
			local red, green, blue = BUILib.Theme.GetAccent()
			swatch.fill:SetVertexColor(red, green, blue, 1)
		end,
		readout = function() return Hex(BUILib.Theme.GetAccent()) end,
		items = AccentItems,
		label = AccentName,
		custom = function() return not General().useClassColorTheme end,
		resetTip = 'Back to the class color',
		reset = UseClassColor,
	})
end

local function AddModuleFont(board, entry)
	local key = entry.key
	local function Pick(name) SetGeneral(key, name) end
	local function UseGlobalFont() SetGeneral(key, nil) end

	board:AddPicker(entry.name, entry.sub, {
		width = MENU_WIDTH,
		items = function()
			local current = General()[key]
			local items = Kit.MenuItems(BUI.BuildFontDropdownItems(), current, Pick)
			table.insert(items, 1, { text = 'Global font', checked = current == nil, callback = UseGlobalFont })
			return items
		end,
		label = function() return General()[key] or 'Global font' end,
		custom = function() return General()[key] ~= nil end,
		resetTip = 'Back to the global font',
		reset = UseGlobalFont,
	})
end

local function AddText(board)
	local function SetFont(name) SetGeneral('font', name) end

	board:AddCaption('Text', 'The font every module inherits, how it renders, and the modules that use a font of their own.')
	board:AddPicker('Font', 'Every module inherits this unless it picks its own', {
		width = MENU_WIDTH,
		items = function() return Kit.MenuItems(BUI.BuildFontDropdownItems(), General().font, SetFont) end,
		label = function() return General().font end,
		custom = function() return General().font ~= BUI.C.DEFAULT_FONT end,
		resetTip = 'Back to the BluUI font',
		reset = function() SetFont(BUI.C.DEFAULT_FONT) end,
	})
	board:AddSwitchRow('Slug rendering', 'Sharper text, except with a shadow or thick outline',
		function() return General().fontSlug end, function(value) SetGeneral('fontSlug', value) end)
	for _, entry in ipairs(FONT_OVERRIDES) do AddModuleFont(board, entry) end
end

local function BarSample(ui, row)
	local sample = CreateFrame('Frame', nil, row)
	sample:SetSize(BAR_SAMPLE.width, BAR_SAMPLE.height)
	ui.Fill(sample, 'control', 'ARTWORK'):SetAllPoints()
	sample.fill = ui.Fill(sample, 'accent', 'ARTWORK', 1)
	sample.fill:SetPoint('TOPLEFT')
	sample.fill:SetPoint('BOTTOMLEFT')
	sample.fill:SetWidth(BAR_SAMPLE.filled)
	return sample
end

local function SetSmoothBars(value)
	General().smoothBars = value
	local smoothing = value and Enum.StatusBarInterpolation.ExponentialEaseOut or nil
	BUI.GroupFrames.EachChild(function(child)
		if child.Health then child.Health.smoothing = smoothing end
		if child.Power then child.Power.smoothing = smoothing end
	end)
	BUI.UnitFrames:Refresh()
	Kit.Repaint()
end

local function ApplyDeadBackground()
	BUI.GroupFrames.RefreshColors()
	BUI.UnitFrames.RefreshLifeVisuals()
	Kit.Repaint()
end

local function DeadColor()
	local default = BUI.Defaults.profile.groupFrames.raid.deadBackgroundColor
	local function Set(red, green, blue, alpha)
		RaidFrames().deadBackgroundColor = { red, green, blue, alpha }
	end

	return {
		default = default,
		get = function() return unpack(RaidFrames().deadBackgroundColor) end,
		set = Set,
		apply = ApplyDeadBackground,
		reset = function() Set(unpack(default)) end,
	}
end

local function AddBars(ui, board)
	local function SetTexture(name) SetGeneral('texture', name) end

	board:AddCaption('Bars', 'The texture every statusbar inherits, motion, and the dead color raid and unit frames share.')
	board:AddPicker('Bar texture', 'Every statusbar inherits it unless its page picks another', {
		width = MENU_WIDTH,
		sample = function(row) return BarSample(ui, row) end,
		paint = function(sample) sample.fill:SetTexture(BUI.GetGlobalTexture()) end,
		items = function() return Kit.MenuItems(BUI.BuildTextureDropdownItems(), General().texture, SetTexture) end,
		label = function() return General().texture end,
		custom = function() return General().texture ~= BUI.C.DEFAULT_TEXTURE end,
		resetTip = 'Back to the BluUI texture',
		reset = function() SetTexture(BUI.C.DEFAULT_TEXTURE) end,
	})
	board:AddSwitchRow('Smooth bars', 'Animate health and power changes on the frames', function() return General().smoothBars end, SetSmoothBars)
	board:AddSwitchRow('Dead background', 'Raid frames and unit frames change color when the unit is dead',
		function() return RaidFrames().deadBackground end,
		function(value)
			RaidFrames().deadBackground = value
			ApplyDeadBackground()
		end)
	AddColorRow(board, 'Dead color', 'The color Dead background uses', DeadColor())
end

local function ApplyGameColors()
	BUI.ApplyColors()
	Kit.Repaint()
end

local function AddGameColors(board, group)
	board:AddCaption(group.name, COLOR_DESCRIPTIONS[group.name], {
		{ text = 'Reset', icon = 'reset', onClick = function()
			BUI.Colors.ResetGroup(group.name)
			ApplyGameColors()
		end },
	})
	table.sort(group.colors, function(first, second) return first.label < second.label end)
	for _, color in ipairs(group.colors) do
		AddColorRow(board, color.label, Hex(unpack(color.def)) .. ' by default', {
			default = color.def,
			get = color.get,
			set = color.set,
			reset = color.reset,
			apply = ApplyGameColors,
		})
	end
end

BUI.AppearancePage = {}

function BUI.AppearancePage.Sections(ui, _, parent, width)
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Appearance',
		description = 'The accent, fonts, bars and colors every module shares. Hover a name to see what it changes.',
	})
	AddAccent(ui, board)
	AddText(board)
	AddBars(ui, board)
	for _, group in ipairs(BUI.Colors.BuildCards()) do AddGameColors(board, group) end
	return { board }
end

function BUI.OpenAppearance()
	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToTab('settings', 'appearance')
end
