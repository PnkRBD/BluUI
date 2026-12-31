local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout = BUILib.Controls, BUILib.Layout
local Colors = BUI.Colors
local Kit = BUI.OptionsKit

local MENU_WIDTH = 160
local SQUARE = { size = 20, gap = 7, ring = 2 }
local BAR = { row = 34, height = 26, gap = 14, textSize = 12, textInset = 7, icon = 24, filled = 0.72 }
local SEGMENT = { count = 5, filled = 4, width = 22, height = 14, gap = 2 }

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
local CLASS_COLOR = 'Class color'

local OWN_FONTS = {
	{ key = 'cdmFont', label = 'Cooldown Manager', tip = 'Keybind and cooldown text on the icons' },
	{ key = 'powerFont', label = 'Power bar', tip = 'The number on the primary power bar' },
	{ key = 'secondaryPowerFont', label = 'Class resources', tip = 'Combo points, runes and the like' },
	{ key = 'trackingFont', label = 'Custom bars', tip = 'Text on your own tracking bars' },
}

-- a debuff everybody knows for each type, only for the picture
local DISPEL_SPELLS = { Bleed = 1943, Curse = 702, Disease = 55078, Magic = 589, Poison = 2818 }

local function General()
	return BUI.GetDB().general
end

local function RefreshLook()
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
end

local function RefreshSmoothBars()
	local smoothing = General().smoothBars and Enum.StatusBarInterpolation.ExponentialEaseOut or nil
	BUI.GroupFrames.EachChild(function(child)
		if child.Health then child.Health.smoothing = smoothing end
		if child.Power then child.Power.smoothing = smoothing end
	end)
	BUI.UnitFrames:Refresh()
end

local function RefreshDead()
	BUI.GroupFrames.RefreshColors()
	BUI.UnitFrames.RefreshLifeVisuals()
end

local function RefreshGameColors()
	BUI.ApplyColors()
	Kit.Repaint()
end

-- while you drag only the page repaints, the real thing waits until you let go
local function PickColor(anchor, color)
	local red, green, blue, alpha = color.get()
	Controls.OpenColorPicker({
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

local function PaletteName(color)
	for _, entry in ipairs(PALETTE) do
		if Colors.IsSame(color[1], color[2], color[3], unpack(entry.color)) then return entry.name end
	end
end

-- a finished theme keeps its accent here, there's none before a theme was ever picked
local function ThemeLook()
	local theme = BUI.GetDB().windowTheme
	return theme[theme.mode or 'dark']
end

-- an accent picked here wins over the theme's
local function DropThemeAccent()
	local look = ThemeLook()
	if look then look.accent = nil end
end

-- with the theme's accent on, none of the squares is the one in use
local function AccentName()
	local general = General()
	local look = ThemeLook()
	if look and look.accent then return 'Theme' end
	if general.useClassColorTheme then return CLASS_COLOR end
	return PaletteName(general.themeColor) or 'Custom'
end

local function RefreshAccent()
	BUILib.Colors.RefreshAccent()
	BUI.PageEngine.MarkPagesStale()
end

local function SetAccent(red, green, blue)
	local general = General()
	local color = general.themeColor
	general.useClassColorTheme = false
	color[1], color[2], color[3], color[4] = red, green, blue, 1
	DropThemeAccent()
end

local function UseClassColor()
	General().useClassColorTheme = true
	DropThemeAccent()
	RefreshAccent()
end

local function UsePalette(entry)
	local general = General()
	-- or your own one is gone after a look at another
	if not PaletteName(general.themeColor) then general.customAccent = CopyTable(general.themeColor) end
	SetAccent(unpack(entry.color))
	RefreshAccent()
end

local function CustomAccent()
	local general = General()
	local color = PaletteName(general.themeColor) and general.customAccent or general.themeColor
	return color[1], color[2], color[3]
end

local function PickAccent(anchor)
	local general = General()
	local wasClassColor = general.useClassColorTheme
	local red, green, blue = unpack(general.themeColor)
	local look = ThemeLook()
	local themeAccent = look and look.accent
	PickColor(anchor, {
		isSolid = true,
		get = CustomAccent,
		set = function(newRed, newGreen, newBlue, _, isCancelled)
			if not isCancelled then return SetAccent(newRed, newGreen, newBlue) end
			SetAccent(red, green, blue)
			general.useClassColorTheme = wasClassColor
			if themeAccent then look.accent = themeAccent end
		end,
		apply = RefreshAccent,
	})
end

local function AccentSquares(ui, row)
	local step = SQUARE.size + SQUARE.gap
	local count = #PALETTE + 2
	local squares = CreateFrame('Frame', nil, row)
	squares:SetSize(count * step - SQUARE.gap, SQUARE.size)

	local function Add(index, name, GetColor, onClick)
		local square = ui.Swatch(squares, SQUARE.size, onClick)
		square:SetPoint('LEFT', (index - 1) * step, 0)
		Layout.RowTip(square, name)
		local ring = ui.Fill(square, 'text')
		ring:SetPoint('TOPLEFT', -SQUARE.ring, SQUARE.ring)
		ring:SetPoint('BOTTOMRIGHT', SQUARE.ring, -SQUARE.ring)
		ui.Bind(square, function()
			square.fill:SetVertexColor(GetColor())
			ring:SetShown(AccentName() == name)
		end)
		return square
	end

	Add(1, CLASS_COLOR, function() return BUI.Tools.GetUnitClassColor('player') end, UseClassColor)
	for index, entry in ipairs(PALETTE) do
		Add(index + 1, entry.name, function() return unpack(entry.color) end, function() UsePalette(entry) end)
	end
	local custom = Add(count, 'Custom', CustomAccent, PickAccent)
	ui.Glyph(custom, 'pencil', 11, 'text', 'OVERLAY'):SetPoint('CENTER')
	return squares
end

local function AccentTool(ui)
	return {
		build = function(row) return AccentSquares(ui, row) end,
		get = AccentName,
		set = UseClassColor,
		default = function() return CLASS_COLOR end,
	}
end

local function OwnFonts()
	local fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	local options = {}
	for index, entry in ipairs(OWN_FONTS) do
		options[index] = Kit.OwnFont(entry.key, fonts, { label = entry.label, tip = entry.tip, width = MENU_WIDTH })
	end

	local tool = Kit.Letters('Their own font', options)
	-- left of the drop-down, so it lines up with the one under it
	tool.slot = 'swatch'
	return tool
end

local function LookBoard(ui, parent, width)
	local general, raid = General(), BUI.GroupFrames.GetDB().raid
	local font = Kit.Menu(general, 'font', BUI.BuildFontDropdownItems(), MENU_WIDTH)
	font.default = function() return BUI.C.DEFAULT_FONT end
	local texture = Kit.Menu(general, 'texture', BUI.BuildTextureDropdownItems(), MENU_WIDTH)
	texture.default = function() return BUI.C.DEFAULT_TEXTURE end

	local board = Kit.Board(ui, parent, width, 'Look')
	board:AddTools('Accent', 'The highlight color of every BluUI window. The first one follows your class', { AccentTool(ui) })

	local left, right = board:AddHalves()
	board:AddTools('Font', 'Everything uses it, unless it has its own', { half = left, font, OwnFonts() }, RefreshLook)
	board:AddTools('Slug rendering', 'Sharper text, except with a shadow or thick outline', { half = right, Kit.Toggle(general, nil, 'fontSlug') }, RefreshLook)

	left, right = board:AddHalves()
	board:AddTools('Bar texture', 'Every bar uses it, unless its page picks another', { half = left, texture }, RefreshLook)
	board:AddTools('Smooth bars', 'Health and power slide instead of jump', { half = right, Kit.Toggle(general, nil, 'smoothBars') }, RefreshSmoothBars)

	board:AddTools('Dead background', 'Raid and unit frames change color when someone is dead', {
		Kit.Color(raid, 'Dead color', 'deadBackgroundColor'),
		Kit.Toggle(raid, nil, 'deadBackground'),
	}, RefreshDead)
	return board
end

local function PowerBar(sample, name)
	local box = sample:AddBar(BAR.filled)
	box:SetAllPoints()
	sample:AddText(box.bar, name, BAR.textSize, 'LEFT', BAR.textInset)
	sample:AddText(box.bar, '72%', BAR.textSize, 'RIGHT', -BAR.textInset)
end

local function Segments(sample, name)
	sample:AddText(sample, name, BAR.textSize, 'LEFT', 0)
	for index = 1, SEGMENT.count do
		local box = sample:AddBar(index <= SEGMENT.filled and 1 or 0)
		box:SetSize(SEGMENT.width, SEGMENT.height)
		box:SetPoint('RIGHT', (index - SEGMENT.count) * (SEGMENT.width + SEGMENT.gap), 0)
	end
end

local function DispelBar(sample, name)
	local box = sample:AddBar(1)
	box:SetAllPoints()
	local icon = box.bar:CreateTexture(nil, 'OVERLAY')
	icon:SetTexture(C_Spell.GetSpellTexture(DISPEL_SPELLS[name]))
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetPoint('TOPLEFT')
	icon:SetPoint('BOTTOMLEFT')
	icon:SetWidth(BAR.icon)
	sample:AddText(box.bar, name, BAR.textSize, 'LEFT', BAR.icon + BAR.textInset)
end

local DRAWN_AS = {
	['Power'] = { perRow = 3, Draw = PowerBar, GetFont = BUI.GetPowerFont },
	['Class Resources'] = { perRow = 3, Draw = Segments, GetFont = BUI.GetSecondaryPowerFont },
	['Dispel Types'] = { perRow = 5, Draw = DispelBar, GetFont = BUI.GetGlobalFont },
}

local function ColorButton(ui, row, entry, look)
	local key = entry.key
	local button = Kit.Sample(row, look.GetFont)
	look.Draw(button, entry.label)
	ui.Bind(button, function() button:Paint(Colors.Get(key)) end)

	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	button:SetScript('OnClick', function(_, mouseButton)
		if mouseButton == 'RightButton' then
			Colors.Reset(key)
			return RefreshGameColors()
		end
		PickColor(button, {
			get = function() return Colors.Get(key) end,
			set = function(red, green, blue, alpha) Colors.Set(key, red, green, blue, alpha) end,
			apply = RefreshGameColors,
		})
	end)
	Layout.RowTip(button, function()
		return Colors.IsChanged(key) and 'Click to change the color, right-click for the default' or 'Click to change the color'
	end)
	return button
end

local function ColorBoard(ui, parent, width, group)
	local look = DRAWN_AS[group.name]
	local board = ui.Board(parent, width, { compact = true, striped = false, title = group.name })
	local step = (width + BAR.gap) / look.perRow
	local row
	for index, entry in ipairs(group.colors) do
		local column = (index - 1) % look.perRow
		if column == 0 then
			row = Layout.TableSection.AddRow(board, '')
			row:SetHeight(BAR.row)
		end
		-- one row, but the search has to find every name on it
		local line = board.rows[#board.rows]
		line.search = line.search .. ' ' .. entry.label:lower()

		local left = math.round(column * step)
		local button = ColorButton(ui, row, entry, look)
		button:SetPoint('LEFT', left, 0)
		button:SetSize(math.round((column + 1) * step) - BAR.gap - left, BAR.height)
	end

	board:AddTitleLink(BUI.ResetLink(ui, board.frame, 'Reset all', function()
		Colors.ResetGroup(group.name)
		RefreshGameColors()
	end, function() return Colors.IsGroupChanged(group) end))
	return board
end

BUI.AppearancePage = {}

function BUI.AppearancePage.Sections(ui, _, parent, width)
	local boards = { LookBoard(ui, parent, width) }
	for _, group in ipairs(Colors.GROUPS) do table.insert(boards, ColorBoard(ui, parent, width, group)) end
	return boards
end
