local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Widget = BUILib.Layout, BUILib.Widget
local Kit = BUI.OptionsKit

local TEXTURES = 'Interface\\AddOns\\BluUI\\Media\\Textures\\'
local ART = { file = TEXTURES .. 'temple_blur.tga' }
local STAGE = { height = 356, windowTop = 28 }
local LABEL = { width = 146, height = 29, step = 34, inset = 14 }
local LINE = { thin = 3, lit = 4, alpha = 0.55, dot = 6 }
local FIELD = { width = 80, height = 21 }
local ROW_HEIGHT = 35
local LISTING_HEIGHT = 32

local CHOICES = {
	{ value = false, text = 'BluUI' },
	{ value = true, text = 'Blizzard' },
}
-- key level and how many are in the group
local LISTINGS = { { 17, 2 }, { 16, 4 }, { 16, 1 }, { 15, 3 } }

-- top to bottom like in the window, or the lines cross
local BLUUI = {
	isBlizzard = false, width = 340, height = 300,
	left = {
		{ role = 'barText', name = 'Title', tip = 'The window name' },
		{ role = 'sidebar', name = 'Sidebar', tip = 'Behind the page list' },
		{ role = 'sidebarEdge', name = 'Sidebar edge', tip = 'The line beside the page list' },
		{ role = 'panel', name = 'Panels', tip = 'Tables and grouped settings. Opacity is in the color picker' },
		{ role = 'faint', name = 'Hints', tip = 'Column headings and placeholders' },
		{ role = 'card', name = 'Cards', tip = 'The boxes in Setup and the spell search' },
		{ role = 'cardEdge', name = 'Card outline', tip = 'The thin line around each card' },
	},
	right = {
		{ role = 'bar', name = 'Bar', tip = 'Fill behind the title' },
		{ role = 'reset', name = 'Reset links', tip = 'Reset and Reset all on every page. Default is your accent color' },
		{ role = 'text', name = 'Text', tip = 'Titles, names and values' },
		{ role = 'dots', name = 'Dots', tip = 'Under headers, tabs and sections' },
		{ role = 'muted', name = 'Descriptions', tip = 'Copy under titles' },
		{ role = 'control', name = 'Slider tracks', tip = 'The part of a slider that isn\'t filled' },
		{ role = 'rule', name = 'Lines', tip = 'Between rows and beside the rail' },
		{ role = 'input', name = 'Inputs', tip = 'Dropdowns, buttons, number boxes and the search field' },
		{ role = 'secondary', name = 'Buttons', tip = 'The grey ones' },
		{ role = 'page', name = 'Page', tip = 'Behind everything in the window. Opacity is in the color picker' },
	},
}
local BLIZZARD = {
	isBlizzard = true, width = 300, height = 280,
	left = {
		{ role = 'skinTitle', name = 'Titles', tip = 'Headings and names' },
		{ role = 'skinLine', name = 'Lines', tip = 'Dividers under titles. Opacity is in the color picker' },
		{ role = 'skinText', name = 'Text', tip = 'Body text and buttons' },
	},
	right = {
		{ role = 'skinBorder', name = 'Borders', tip = 'Window, button and icon outlines' },
		{ role = 'skinLabel', name = 'Labels', tip = 'Captions and disabled text' },
		{ role = 'skinBackground', name = 'Background', tip = 'Behind every skinned game window. Opacity is in the color picker' },
	},
}

local ThemeColors = {}
BUI.ThemeColors = ThemeColors

-- which of the two windows the page shows
local isBlizzard = false

function ThemeColors.Difference(wanted, red, green, blue, alpha)
	return math.abs(red - wanted[1]) + math.abs(green - wanted[2]) + math.abs(blue - wanted[3]) + math.abs(alpha - (wanted[4] or 1))
end

local function DefaultColor(role)
	return Layout.DefaultColor(role, Kit.Window():GetMode())
end

local function IsDefault(role, red, green, blue, alpha)
	return ThemeColors.Difference(DefaultColor(role), red, green, blue, alpha) < 0.001
end

local function IsChanged(role)
	return not IsDefault(role, Kit.Window():Color(role))
end

-- any change by hand means it's not that preset or saved theme anymore
local function SaveColor(role, color)
	local window = Kit.Window()
	local theme, mode = window.theme, window:GetMode()
	theme[mode] = theme[mode] or {}
	theme[mode][role] = color
	theme.name = nil
end

local function Piece(parent, x, y, width, height)
	local piece = CreateFrame('Frame', nil, parent)
	piece:SetPoint('TOPLEFT', x, -y)
	piece:SetSize(width, height)
	return piece
end

-- goes over the whole width
local function Across(line, inset, y)
	line:SetPoint('TOPLEFT', inset, -y)
	line:SetPoint('TOPRIGHT', -inset, -y)
	return line
end

local function DrawTopBar(ui, window, ends)
	local bar = Piece(window, 1, 1, window:GetWidth() - 2, 27)
	ui.Fill(bar, 'bar'):SetAllPoints()
	local name = ui.Text(bar, 'BluUI', 12, 'barText')
	name:SetPoint('LEFT', 10, 0)
	ui.Glyph(bar, 'x', 9, 'barIcon'):SetPoint('RIGHT', -10, 0)

	ends.barText = { 'LEFT', name, -6, 0 }
	ends.bar = { 'RIGHT', bar, -32, 0 }
end

local function DrawSidebar(ui, window, ends)
	local sidebar = Piece(window, 1, 28, 85, window:GetHeight() - 29)
	ui.Fill(sidebar, 'sidebar'):SetAllPoints()
	local edge = ui.Fill(sidebar, 'sidebarEdge', 'ARTWORK')
	edge:SetPoint('TOPRIGHT')
	edge:SetPoint('BOTTOMRIGHT')
	Widget.HairlineWidth(edge)

	for index, name in ipairs({ 'Dashboard', 'Cursor', 'Minimap' }) do
		local isPicked = name == 'Cursor'
		local line = Piece(sidebar, 0, 6 + (index - 1) * 26, 84, 24)
		if isPicked then ui.Fill(line, 'panel'):SetAllPoints() end
		ui.Text(line, name, 11, isPicked and 'text' or 'muted'):SetPoint('LEFT', 9, 0)
	end

	ends.sidebar = { 'TOPLEFT', sidebar, 5, -96 }
	ends.sidebarEdge = { 'TOPRIGHT', sidebar, 0, -122 }
end

local function DrawTitle(ui, page, ends)
	local title = ui.Text(page, 'Cursor', 14, 'text')
	title:SetPoint('TOPLEFT', 6, -9)
	local reset = ui.Text(page, 'Reset', 11, 'reset')
	reset:SetPoint('TOPRIGHT', -6, -11)
	local note = ui.Text(page, 'Follows your mouse', 11, 'muted')
	note:SetPoint('TOPLEFT', 6, -29)
	local dots = Across(ui.DottedRule(page), 0, 52)

	ends.text = { 'RIGHT', title, 5, 0 }
	ends.reset = { 'RIGHT', reset, 5, 0 }
	ends.muted = { 'RIGHT', note, 5, 0 }
	ends.dots = { 'RIGHT', dots, 0, 0 }
end

local function DrawSettings(ui, page, ends)
	local rows = Piece(page, 0, 64, page:GetWidth(), ROW_HEIGHT * 3)
	ui.Fill(rows, 'panel'):SetAllPoints()
	for index, name in ipairs({ 'Size', 'Shape', 'Color' }) do
		ui.Text(rows, name, 12, 'text'):SetPoint('LEFT', rows, 'TOPLEFT', 12, -(index - 0.5) * ROW_HEIGHT)
	end
	local rule = Across(ui.Fill(rows, 'rule', 'ARTWORK'), 0, ROW_HEIGHT)
	Widget.HairlineHeight(rule)
	Widget.HairlineHeight(Across(ui.Fill(rows, 'rule', 'ARTWORK'), 0, ROW_HEIGHT * 2))

	local fieldX = rows:GetWidth() - FIELD.width - 12
	local track = Piece(rows, fieldX, 16, FIELD.width, 4)
	ui.Fill(track, 'control'):SetAllPoints()
	local filled = ui.Fill(track, 'accent', 'ARTWORK')
	filled:SetPoint('LEFT')
	filled:SetSize(FIELD.width * 0.55, 4)

	local input = Piece(rows, fieldX, ROW_HEIGHT + 7, FIELD.width, FIELD.height)
	ui.Box(input, 'input', 'inputEdge')
	ui.Text(input, 'Ring', 11, 'text', nil, 'control'):SetPoint('LEFT', 8, 0)
	local button = Piece(rows, fieldX, ROW_HEIGHT * 2 + 7, FIELD.width, FIELD.height)
	ui.Fill(button, 'secondary'):SetAllPoints()
	ui.Text(button, 'Pick', 11, 'secondaryText'):SetPoint('CENTER')

	ends.panel = { 'LEFT', rows, 0, -27 }
	ends.rule = { 'RIGHT', rule, 0, 0 }
	ends.control = { 'RIGHT', track, 0, 0 }
	ends.input = { 'RIGHT', input, 0, 0 }
	ends.secondary = { 'RIGHT', button, 0, 0 }
end

local function DrawBluUI(ui, window, ends)
	Layout.FrameChrome(Kit.Window(), window)
	DrawTopBar(ui, window, ends)
	DrawSidebar(ui, window, ends)

	local page = Piece(window, 98, 28, 228, 272)
	DrawTitle(ui, page, ends)
	DrawSettings(ui, page, ends)
	local hint = ui.Text(page, 'Hold Shift to drag it', 11, 'faint')
	hint:SetPoint('TOPLEFT', 6, -177)
	local card = Piece(page, 0, 200, page:GetWidth(), 58)
	ui.Box(card, 'card', 'cardEdge')
	ui.Text(card, 'Your rings', 12, 'text'):SetPoint('TOPLEFT', 14, -10)

	ends.faint = { 'LEFT', hint, -5, 0 }
	ends.card = { 'TOPLEFT', card, 6, -16 }
	ends.cardEdge = { 'BOTTOMLEFT', card, 0, 10 }
	ends.page = { 'TOPRIGHT', window, -7, -212 }
end

local function DrawBlizzard(ui, window, ends)
	ui.Box(window, 'skinBackground', 'skinBorder')
	local title = ui.Text(window, 'Group Finder', 15, 'skinTitle', nil, 'title')
	title:SetPoint('TOPLEFT', 16, -18)
	local line = Across(ui.Fill(window, 'skinLine', 'ARTWORK'), 16, 52)
	Widget.HairlineHeight(line)

	local dungeons = BUI.PortalData.seasons[1].dungeons
	for index, listing in ipairs(LISTINGS) do
		local level, members = unpack(listing)
		local row = Piece(window, 16, 62 + (index - 1) * LISTING_HEIGHT, window:GetWidth() - 32, LISTING_HEIGHT)
		local name = ui.Text(row, dungeons[index] .. ' +' .. level, 12, 'skinText', nil, 'body')
		name:SetPoint('LEFT')
		local count = ui.Text(row, members .. ' of 5', 12, 'skinLabel', nil, 'body')
		count:SetPoint('RIGHT')
		if index == 1 then
			ends.skinText = { 'LEFT', name, -6, 0 }
			ends.skinLabel = { 'RIGHT', count, 6, 0 }
		end
	end

	ends.skinTitle = { 'LEFT', title, -6, 0 }
	ends.skinLine = { 'LEFT', line, 0, 0 }
	ends.skinBorder = { 'TOPRIGHT', window, 0, -28 }
	ends.skinBackground = { 'BOTTOMRIGHT', window, -32, 28 }
end

local function SetThickness(line, pixel)
	line:SetThickness(pixel * (line.isLit and LINE.lit or LINE.thin))
end

local function Light(line, isLit)
	line.isLit = isLit
	line:SetAlpha(isLit and 1 or LINE.alpha)
	SetThickness(line, Widget.OnePixel(line))
end

local function SetDotSize(dot, pixel)
	dot:SetSize(pixel * LINE.dot, pixel * LINE.dot)
end

local function AddLine(parent, button, point, target)
	local targetPoint, region, x, y = unpack(target)
	local line = parent:CreateLine(nil, 'ARTWORK')
	-- the game doesn't smooth lines, the texture has soft sides instead
	line:SetTexture(TEXTURES .. 'soft_line.tga')
	line:SetSnapToPixelGrid(false)
	line:SetTexelSnappingBias(0)
	line:SetStartPoint(point, button)
	line:SetEndPoint(targetPoint, region, x, y)
	line:SetAlpha(LINE.alpha)
	Widget.KeepHairline(line, SetThickness)

	local edge = parent:CreateTexture(nil, 'OVERLAY')
	edge:SetColorTexture(0, 0, 0)
	edge:SetPoint('CENTER', region, targetPoint, x, y)
	Widget.KeepHairline(edge, SetDotSize)
	local dot = parent:CreateTexture(nil, 'OVERLAY', nil, 1)
	dot:SetColorTexture(1, 1, 1)
	Widget.PixelPoint(dot, 'TOPLEFT', edge, nil, 1, -1)
	Widget.PixelPoint(dot, 'BOTTOMRIGHT', edge, nil, -1, 1)
	return line
end

local function ColorButton(ui, parent, entry, Apply)
	local role = entry.role
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(LABEL.width, LABEL.height)
	ui.Fill(button, 'input'):SetAllPoints()
	ui.Hover(button, true)
	ui.Text(button, entry.name, 12, 'text'):SetPoint('LEFT', 11, 0)

	local swatch = ui.ColorSwatch(button, {
		opacity = true,
		get = function() return Kit.Window():Color(role) end,
		set = function(...) SaveColor(role, not IsDefault(role, ...) and { ... } or nil) end,
	}, Apply)
	swatch:EnableMouse(false)
	swatch:SetPoint('RIGHT', -6, 0)

	button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	button:SetScript('OnClick', function(_, mouseButton)
		if mouseButton == 'LeftButton' then return swatch:Click() end
		if not IsChanged(role) then return end

		SaveColor(role, nil)
		Apply()
		Kit.Repaint()
	end)
	Layout.RowTip(button, function()
		local hint = IsChanged(role) and 'Click to change the color, right-click for the default' or 'Click to change the color'
		return entry.tip .. '\n' .. hint
	end)
	return button
end

local function AddSide(ui, stage, entries, side)
	local isLeft = side == 'LEFT'
	local x = isLeft and LABEL.inset or -LABEL.inset
	local first = (STAGE.height - #entries * LABEL.step) / 2
	for index, entry in ipairs(entries) do
		local button = ColorButton(ui, stage.view, entry, stage.Apply)
		button:SetPoint('TOP' .. side, x, -(first + (index - 1) * LABEL.step))
		local line = AddLine(stage.lines, button, isLeft and 'RIGHT' or 'LEFT', stage.ends[entry.role])
		button:HookScript('OnEnter', function() Light(line, true) end)
		button:HookScript('OnLeave', function() Light(line, false) end)
	end
end

-- not inside the painting, that's one too deep for the search
local function AddPicture(ui, row, picture, Draw)
	local view = CreateFrame('Frame', nil, row)
	view:SetAllPoints()
	view:SetFrameLevel(row:GetFrameLevel() + 2)
	ui.Bind(view, function() view:SetShown(picture.isBlizzard == isBlizzard) end)

	local window = Piece(view, (row:GetWidth() - picture.width) / 2, STAGE.windowTop, picture.width, picture.height)
	local lines = CreateFrame('Frame', nil, view)
	lines:SetAllPoints()
	lines:SetFrameLevel(window:GetFrameLevel() + 10)

	-- the game windows don't repaint with ours
	local stage = { view = view, lines = lines, ends = {}, Apply = picture.isBlizzard and BUI.Painter.Repaint or nop }
	Draw(ui, window, stage.ends)
	AddSide(ui, stage, picture.left, 'LEFT')
	AddSide(ui, stage, picture.right, 'RIGHT')
end

local function ShownColors()
	local picture = isBlizzard and BLIZZARD or BLUUI
	return { picture.left, picture.right }
end

local function AnyChanged()
	for _, entries in ipairs(ShownColors()) do
		for _, entry in ipairs(entries) do
			if IsChanged(entry.role) then return true end
		end
	end
	return false
end

local function ResetShown()
	for _, entries in ipairs(ShownColors()) do
		for _, entry in ipairs(entries) do SaveColor(entry.role, nil) end
	end
	if isBlizzard then BUI.Painter.Repaint() end
	Kit.Repaint()
end

-- so the search on the page finds every color
local function SearchWords()
	local words = {}
	for _, picture in ipairs({ BLUUI, BLIZZARD }) do
		for _, entries in ipairs({ picture.left, picture.right }) do
			for _, entry in ipairs(entries) do table.insert(words, entry.name .. ' ' .. entry.tip) end
		end
	end
	return table.concat(words, ' ')
end

function ThemeColors.Board(ui, parent, width)
	local board = ui.Board(parent, width, { compact = true, striped = false, title = 'Colors' })
	local row = Layout.TableSection.AddRow(board, SearchWords())
	row:SetHeight(STAGE.height)
	ui.ArtCard(row, width, STAGE.height, ART):SetPoint('TOPLEFT')
	AddPicture(ui, row, BLUUI, DrawBluUI)
	AddPicture(ui, row, BLIZZARD, DrawBlizzard)

	board:AddTitleLink(ui.Tool(board.frame, {
		kind = 'choice', width = 150, choices = CHOICES,
		get = function() return isBlizzard end,
		set = function(value) isBlizzard = value end,
	}))
	board:AddTitleLink(BUI.ResetLink(ui, board.frame, 'Reset all', ResetShown, AnyChanged))
	return board
end
