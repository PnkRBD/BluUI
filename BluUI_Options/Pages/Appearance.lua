local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls = BUILib.Controls

local CONTROL_WIDTH = 200
local PRESET_DROPDOWN_WIDTH = 140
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

local Window = BUI.OptionsKit.Window

local function General()
	return BUI.GetDB().general
end

local Hex = BUILib.Layout.HexColor

local function Same(red, green, blue, color)
	return math.abs(red - color[1]) + math.abs(green - color[2]) + math.abs(blue - color[3]) < 0.01
end

local function RefreshAllVisuals()
	BUI.RefreshAllFonts()
	BUI.UnitFrames.InvalidateSettingsCache()
	BUI.UnitFrames:Refresh()
	BUI.UnitFrames.UpdatePreviews()
	BUI.CastBar.RefreshAll()
	BUI.CDM.RefreshAll()
	BUI.CustomBars.RefreshAllBars()
	BUI.Power.Primary.Apply()
	BUI.Power.Secondary.UpdateAppearance()
	BUI.Auras.Update()
	BUI.CombatTimer.ApplySettings()
	BUI.Datatext.Apply()
	BUI.Minimap.ApplySettings()
	BUI.CombatMessage.Refresh()
	BUI.GroupFrames.RefreshAll()
	BUI.BuffTracking.Display.RefreshAll()
	Window():Repaint()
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
	ApplyAccent()
end

local function UseClassColor()
	General().useClassColorTheme = true
	ApplyAccent()
end

local function PickAccent(anchor)
	local general = General()
	local color = general.themeColor
	local red, green, blue = color[1], color[2], color[3]
	local wasClass = general.useClassColorTheme
	Controls.OpenColorPicker({
		r = red, g = green, b = blue, a = 1, hasOpacity = false, anchorTo = anchor,
		callback = function(newRed, newGreen, newBlue, _, cancelled, phase)
			if cancelled then
				color[1], color[2], color[3] = red, green, blue
				general.useClassColorTheme = wasClass
			else
				general.useClassColorTheme = false
				color[1], color[2], color[3], color[4] = newRed, newGreen, newBlue, 1
			end
			if phase == 'preview' then Window():Repaint() else ApplyAccent() end
		end,
	})
end

local function SetFont(name)
	General().font = name
	RefreshAllVisuals()
end

local function SetTexture(name)
	General().texture = name
	RefreshAllVisuals()
end

local function SetSmoothBars(value)
	General().smoothBars = value
	local smoothing = value and Enum.StatusBarInterpolation.ExponentialEaseOut or nil
	BUI.GroupFrames.EachChild(function(child)
		if child.Health then child.Health.smoothing = smoothing end
		if child.Power then child.Power.smoothing = smoothing end
	end)
	BUI.UnitFrames.InvalidateSettingsCache()
	BUI.UnitFrames:Refresh()
	Window():Repaint()
end

local function RaidFrames()
	return BUI.GroupFrames.GetDB().raid
end

local function ApplyDeadBackground()
	BUI.GroupFrames.RefreshColors()
	BUI.UnitFrames.RefreshLifeVisuals()
	Window():Repaint()
end

local function SetDeadBackground(value)
	RaidFrames().deadBackground = value
	ApplyDeadBackground()
end

local function ResetDeadColor()
	RaidFrames().deadBackgroundColor = CopyTable(BUI.Defaults.profile.groupFrames.raid.deadBackgroundColor)
	ApplyDeadBackground()
end

local function PickDeadColor(anchor)
	local color = RaidFrames().deadBackgroundColor
	local red, green, blue, alpha = color[1], color[2], color[3], color[4]
	Controls.OpenColorPicker({ r = red, g = green, b = blue, a = alpha, hasOpacity = true, anchorTo = anchor, callback = function(newRed, newGreen, newBlue, newAlpha, cancelled, phase)
		if cancelled then
			color[1], color[2], color[3], color[4] = red, green, blue, alpha
		else
			color[1], color[2], color[3], color[4] = newRed, newGreen, newBlue, newAlpha
		end
		if phase == 'preview' then Window():Repaint() else ApplyDeadBackground() end
	end })
end

local function DeadColorCustom()
	local color, default = RaidFrames().deadBackgroundColor, BUI.Defaults.profile.groupFrames.raid.deadBackgroundColor
	return not (Same(color[1], color[2], color[3], default) and math.abs(color[4] - default[4]) < 0.01)
end

local function AccentName()
	local general = General()
	if general.useClassColorTheme then return 'Class color' end
	for _, entry in ipairs(PALETTE) do
		if Same(general.themeColor[1], general.themeColor[2], general.themeColor[3], entry.color) then return entry.name end
	end
	return 'Custom'
end

local function AccentItems(anchor)
	local name = AccentName()
	local items = { { text = 'Class color', checked = General().useClassColorTheme, callback = UseClassColor }, { title = 'Palette' } }
	for _, entry in ipairs(PALETTE) do
		items[#items + 1] = { text = entry.name, checked = name == entry.name, callback = function() SetAccent(entry.color[1], entry.color[2], entry.color[3]) end }
	end
	items[#items + 1] = { separator = true }
	items[#items + 1] = { text = 'Custom color', checked = name == 'Custom', callback = function() PickAccent(anchor) end }
	return items
end

local function AddAccentRow(ui, board)
	board:AddPicker('Accent', 'The highlight color for every BluUI window, tab and control. Class color follows the character you are on.', {
		width = PRESET_DROPDOWN_WIDTH,
		search = 'Accent color class palette custom',
		sample = function(row, size) return ui.Swatch(row, size, PickAccent) end,
		paint = function(swatch)
			local red, green, blue = Window():Color('accent')
			swatch.fill:SetVertexColor(red, green, blue, 1)
		end,
		readout = function()
			local red, green, blue = Window():Color('accent')
			return Hex(red, green, blue)
		end,
		items = AccentItems,
		label = AccentName,
		custom = function() return not General().useClassColorTheme end,
		resetTip = 'Back to the class color',
		reset = UseClassColor,
	})
end

local function FontItems(current, pick)
	local items = {}
	for _, font in ipairs(BUI.BuildFontDropdownItems()) do
		items[#items + 1] = { text = font.text, fontPath = font.fontPath, checked = font.value == current, callback = function() pick(font.value) end }
	end
	return items
end

local function AddModuleFontRow(board, entry)
	local function Current() return General()[entry.key] end
	local function Pick(name)
		General()[entry.key] = name
		RefreshAllVisuals()
	end
	local function UseGlobalFont() Pick(nil) end

	board:AddPicker(entry.name, entry.sub, {
		width = CONTROL_WIDTH,
		items = function()
			local items = FontItems(Current(), Pick)
			table.insert(items, 1, { text = 'Global font', checked = Current() == nil, callback = UseGlobalFont })
			return items
		end,
		label = function() return Current() or 'Global font' end,
		custom = function() return Current() ~= nil end,
		resetTip = 'Back to the global font',
		reset = UseGlobalFont,
	})
end

local function AddTextGroup(board)
	board:AddCaption('Text', 'The font every module inherits, how it renders, and the modules that use a font of their own.')
	board:AddPicker('Font', 'Every module inherits this unless it picks its own', {
		width = CONTROL_WIDTH,
		items = function() return FontItems(General().font, SetFont) end,
		label = function() return General().font end,
		custom = function() return General().font ~= BUI.C.DEFAULT_FONT end,
		resetTip = 'Back to the BluUI font',
		reset = function() SetFont(BUI.C.DEFAULT_FONT) end,
	})
	board:AddSwitchRow('Slug rendering', 'Sharper outlined text', function() return General().fontSlug end, function(value)
		General().fontSlug = value
		RefreshAllVisuals()
	end)
	for _, entry in ipairs(FONT_OVERRIDES) do AddModuleFontRow(board, entry) end
end

local function BarSample(ui, row)
	local sample = CreateFrame('Frame', nil, row)
	sample:SetSize(BAR_SAMPLE.width, BAR_SAMPLE.height)
	ui.Fill(sample, 'control', 'ARTWORK'):SetAllPoints()
	sample.fill = sample:CreateTexture(nil, 'ARTWORK', nil, 1)
	sample.fill:SetPoint('TOPLEFT')
	sample.fill:SetPoint('BOTTOMLEFT')
	sample.fill:SetWidth(BAR_SAMPLE.filled)
	Window():Paint(sample.fill, 'accent')
	return sample
end

local function TextureItems()
	local items = {}
	for _, texture in ipairs(BUI.BuildTextureDropdownItems()) do
		items[#items + 1] = { text = texture.text, checked = texture.value == General().texture, callback = function() SetTexture(texture.value) end }
	end
	return items
end

local function AddBarGroup(ui, board)
	board:AddCaption('Bars', 'The texture every statusbar inherits, motion, and the dead color raid and unit frames share.')
	board:AddPicker('Bar texture', 'Every statusbar inherits it unless its page picks another', {
		width = CONTROL_WIDTH,
		sample = function(row) return BarSample(ui, row) end,
		paint = function(sample) sample.fill:SetTexture(BUI.GetGlobalTexture()) end,
		items = TextureItems,
		label = function() return General().texture end,
		custom = function() return General().texture ~= BUI.C.DEFAULT_TEXTURE end,
		resetTip = 'Back to the BluUI texture',
		reset = function() SetTexture(BUI.C.DEFAULT_TEXTURE) end,
	})
	board:AddSwitchRow('Smooth bars', 'Animate health and power changes on the frames', function() return General().smoothBars end, SetSmoothBars)
	board:AddSwitchRow('Dead background', 'Raid frames and unit frames change color when the unit is dead', function() return RaidFrames().deadBackground end, SetDeadBackground)
	board:AddColor('Dead color', 'The color Dead background uses', {
		get = function() return unpack(RaidFrames().deadBackgroundColor) end,
		custom = DeadColorCustom,
		pick = PickDeadColor,
		reset = ResetDeadColor,
	})
end

local function ApplyGameColors()
	BUI.ApplyColors()
	Window():Repaint()
end

local function PickGameColor(entry, anchor)
	local red, green, blue, alpha = entry.get()
	Controls.OpenColorPicker({ r = red, g = green, b = blue, a = alpha, hasOpacity = true, anchorTo = anchor, callback = function(newRed, newGreen, newBlue, newAlpha, cancelled, phase)
		if cancelled then
			entry.set(red, green, blue, alpha)
		else
			entry.set(newRed, newGreen, newBlue, newAlpha)
		end
		if phase ~= 'preview' then BUI.ApplyColors() end
		Window():Repaint()
	end })
end

local function AddGameColor(board, entry)
	local default = entry.def
	board:AddColor(entry.label, Hex(default[1], default[2], default[3]) .. ' by default', {
		get = entry.get,
		custom = function()
			local red, green, blue, alpha = entry.get()
			return not (Same(red, green, blue, default) and math.abs(alpha - (default[4] or 1)) < 0.01)
		end,
		pick = function(anchor) PickGameColor(entry, anchor) end,
		reset = function()
			entry.reset()
			ApplyGameColors()
		end,
	})
end

local function AddColorGroup(board, card)
	board:AddCaption(card.name, COLOR_DESCRIPTIONS[card.name], {
		{ text = 'Reset', icon = 'reset', onClick = function()
			BUI.Colors.ResetGroup(card.name)
			ApplyGameColors()
		end },
	})
	table.sort(card.colors, function(first, second) return first.label < second.label end)
	for _, entry in ipairs(card.colors) do AddGameColor(board, entry) end
end

local function Sections(ui, _, parent, width)
	local board = ui.Board(parent, width, {
		stacked = true,
		compact = true,
		title = 'Appearance',
		description = 'The accent, fonts, bars and colors every module shares. Hover a name to see what it changes.',
	})
	board:AddCaption('Accent')
	AddAccentRow(ui, board)
	AddTextGroup(board)
	AddBarGroup(ui, board)
	for _, card in ipairs(BUI.Colors.BuildCards()) do AddColorGroup(board, card) end
	return { board }
end

BUI.AppearancePage = { Sections = Sections }

function BUI.OpenAppearance()
	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToTab('settings', 'appearance')
end
