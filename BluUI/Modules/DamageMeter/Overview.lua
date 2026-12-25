local _, BUI = ...

local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget
local DamageMeter = BUI.DamageMeter
local OpenWindows, MostInARow = DamageMeter.OpenWindows, DamageMeter.MostInARow

local PAD = 14
local TILE = { width = 104, height = 62, inset = 7, rowGap = 20, bar = 6, barStep = 9, barsTop = 24 }
local SEAM = { width = 26, glyph = 14, height = 20 }
local LAYOUT = { size = 26, gap = 4, inset = 5 }
-- how many go in each row, top to bottom
local LAYOUTS = {
	{ tip = 'Two side by side', counts = { 2 } },
	{ tip = 'Two on top of each other', counts = { 1, 1 } },
	{ tip = 'Three side by side', counts = { 3 } },
	{ tip = 'Three on top of each other', counts = { 1, 1, 1 } },
	{ tip = 'One on top, two below', counts = { 1, 2 } },
	{ tip = 'Two on top, one below', counts = { 2, 1 } },
	{ tip = 'Two by two', counts = { 2, 2 } },
	{ tip = 'Two rows of three', counts = { 3, 3 } },
	{ tip = 'Three rows of two', counts = { 2, 2, 2 } },
}
local ADD = { width = 34, gap = 10, glyph = 12 }
local CLOSE = { size = 16, glyph = 8 }
local FOOT = { row = 26, inset = 12, switch = 30, switchHeight = 16, arrow = 9 }
local HINT_HEIGHT = 28
local LAYOUT_HEIGHT = LAYOUT.size + 10
local LEAST_ACROSS = 4
local TEXT_SIZE = 10
-- the made up bars in every tile
local BARS = { 0.9, 0.7, 0.45 }
local COLORS = {
	fill = { 0.08, 0.08, 0.105, 1 },
	edge = { 0, 0, 0, 1 },
	line = { 0.16, 0.16, 0.19, 1 },
	tile = { 0.1, 0.105, 0.137, 1 },
	tileEdge = { 0.2, 0.2, 0.25, 1 },
	bar = { 0.29, 0.3, 0.36, 1 },
	apart = { 0.36, 0.37, 0.42 },
}
local WHITE, GREY = DamageMeter.WHITE, DamageMeter.GREY

local panel
local tiles = {}

local Open

-- closing the window it hangs on hides it too, so it goes back up on one that's left
local function OpenAgain()
	local window = panel.window
	Open(window:IsOpen() and window or OpenWindows()[1])
end

local function NewText(parent, words)
	local text = BUI.Datatext.PanelText(parent, TEXT_SIZE)
	text:SetWordWrap(false)
	text:SetTextColor(unpack(WHITE))
	if words then text:SetText(words) end
	return text
end

local function TileUnderMouse(held)
	for _, tile in ipairs(tiles) do
		if tile ~= held and tile:IsShown() and tile:IsMouseOver() then return tile end
	end
end

local function DropTile(tile)
	tile:StopMovingOrSizing()
	tile:SetFrameLevel(panel:GetFrameLevel() + 1)
	local target = TileUnderMouse(tile)
	if target then DamageMeter.SwapWindows(tile.window, target.window) end
	OpenAgain()
end

local function BuildTile(index)
	local tile = CreateFrame('Button', nil, panel)
	tile:SetSize(TILE.width, TILE.height)
	tile.box = DamageMeter.BuildBox(tile)
	tile.name = NewText(tile)
	tile.bars = {}
	tile.name:SetJustifyH('LEFT')
	tile.name:SetPoint('TOPLEFT', TILE.inset, -TILE.inset)
	tile.name:SetPoint('RIGHT', -CLOSE.size, 0)
	for row, share in ipairs(BARS) do
		local bar = tile:CreateTexture(nil, 'ARTWORK')
		bar:SetColorTexture(unpack(COLORS.bar))
		bar:SetPoint('TOPLEFT', TILE.inset, -TILE.barsTop - (row - 1) * TILE.barStep)
		bar:SetHeight(TILE.bar)
		tile.bars[row] = bar
	end

	tile.close = DamageMeter.GlyphButton(tile, 'x', CLOSE.glyph, 'Close', function()
		DamageMeter.CloseWindow(tile.window)
		OpenAgain()
	end)
	tile.close:SetSize(CLOSE.size, CLOSE.size)
	tile.close:SetPoint('TOPRIGHT', -2, -4)

	-- the magnet between it and the one before, or the one above
	tile.seam = DamageMeter.GlyphButton(panel, 'magnet', SEAM.glyph, nil, function()
		DamageMeter.ToggleLink(tile.previous, tile.window)
		OpenAgain()
	end)

	tile:SetMovable(true)
	tile:RegisterForDrag('LeftButton')
	tile:SetScript('OnDragStart', function()
		tile:SetFrameLevel(panel:GetFrameLevel() + 10)
		tile:StartMoving()
	end)
	tile:SetScript('OnDragStop', DropTile)
	tiles[index] = tile
	return tile
end

local function BuildFootRow(words, bottom, onClick)
	local row = CreateFrame('Button', nil, panel)
	row:SetHeight(FOOT.row)
	row:SetPoint('BOTTOMLEFT', 1, bottom)
	row:SetPoint('BOTTOMRIGHT', -1, bottom)
	DamageMeter.AddHover(row)
	NewText(row, words):SetPoint('LEFT', FOOT.inset, 0)
	row:SetScript('OnClick', onClick)
	return row
end

local function ToggleLock()
	DamageMeter.ToggleLock()
	panel.lock:SetValue(BUI.GetDB().damageMeter.locked)
end

local function OpenSettings()
	panel:Hide()
	if not BUI.PageEngine.EnsureLoaded() then return end
	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToID('damagemeter')
end

local function BuildFoot()
	local settings = BuildFootRow('All settings', 1, OpenSettings)
	local arrow = settings:CreateTexture(nil, 'ARTWORK')
	arrow:SetPoint('RIGHT', -FOOT.inset, 0)
	arrow:SetSize(FOOT.arrow, FOOT.arrow)
	Widget.SetGlyph(arrow, BUILib.GetLibMedia('dropdown'))
	arrow:SetRotation(math.pi / 2)

	local lock = BuildFootRow('Lock in place', 1 + FOOT.row, ToggleLock)
	panel.lock = Widget.Unwrap(BUILib.Controls.SwitchToggle(lock, false, ToggleLock, FOOT.switch, FOOT.switchHeight))
	panel.lock:SetPoint('RIGHT', -FOOT.inset, 0)

	local line = panel:CreateTexture(nil, 'ARTWORK')
	line:SetColorTexture(unpack(COLORS.line))
	line:SetPoint('BOTTOMLEFT', 1, 1 + FOOT.row * 2)
	line:SetPoint('BOTTOMRIGHT', -1, 1 + FOOT.row * 2)
	Widget.HairlineHeight(line)
	panel.hint = NewText(panel)
	panel.hint:SetTextColor(unpack(GREY))
	panel.hint:SetPoint('BOTTOMLEFT', PAD, 1 + FOOT.row * 2 + 8)
end

-- a little drawing of it
local function BuildLayout(layout, index)
	local button = CreateFrame('Button', nil, panel)
	button:SetSize(LAYOUT.size, LAYOUT.size)
	button:SetPoint('BOTTOMLEFT', PAD + (index - 1) * (LAYOUT.size + LAYOUT.gap), FOOT.row * 2 + HINT_HEIGHT)
	button.box = DamageMeter.BuildBox(button)
	DamageMeter.AddHover(button)
	local room = LAYOUT.size - LAYOUT.inset * 2
	local height = (room - (#layout.counts - 1) * 2) / #layout.counts
	for number, count in ipairs(layout.counts) do
		local width = (room - (count - 1) * 2) / count
		for slot = 1, count do
			local block = button:CreateTexture(nil, 'ARTWORK')
			block:SetColorTexture(unpack(WHITE))
			block:SetSize(width, height)
			block:SetPoint('TOPLEFT', LAYOUT.inset + (slot - 1) * (width + 2), -LAYOUT.inset - (number - 1) * (height + 2))
		end
	end
	button:SetScript('OnEnter', function() DamageMeter.ShowTip(button, layout.tip) end)
	button:SetScript('OnLeave', GameTooltip_Hide)
	button:SetScript('OnClick', function()
		DamageMeter.UseLayout(panel.window, layout.counts)
		OpenAgain()
	end)
	panel.layouts[index] = button
end

local function BuildPanel()
	panel = DamageMeter.NewPanel('DamageMeter.Overview')
	panel:SetClampedToScreen(true)
	DamageMeter.PaintBox(panel.box, COLORS.fill, COLORS.edge)
	panel.add = DamageMeter.GlyphButton(panel, 'plus', ADD.glyph, 'Add a window', function()
		local open = DamageMeter.InOrder()
		DamageMeter.AddWindow(open[#open])
		OpenAgain()
	end)
	panel.add:SetSize(ADD.width, TILE.height)
	DamageMeter.PaintBox(DamageMeter.BuildBox(panel.add), COLORS.tile, COLORS.tileEdge)
	panel.layouts = {}
	for index, layout in ipairs(LAYOUTS) do BuildLayout(layout, index) end
	BuildFoot()
end

-- which of the drawings it is right now
local function PaintLayouts()
	local counts = {}
	for number, row in ipairs(DamageMeter.Rows(panel.window)) do counts[number] = #row end
	for index, layout in ipairs(LAYOUTS) do
		local isUsed = tCompare(counts, layout.counts)
		DamageMeter.PaintBox(panel.layouts[index].box, COLORS.tile, isUsed and WHITE or COLORS.tileEdge)
	end
end

local function PaintTile(tile, window, width, count)
	tile.window = window
	tile.name:SetText(window:ListName())
	tile.close:SetShown(count > 1)
	tile:SetWidth(width)
	for row, bar in ipairs(tile.bars) do bar:SetWidth((width - TILE.inset * 2) * BARS[row]) end
	DamageMeter.PaintBox(tile.box, COLORS.tile, window == panel.window and WHITE or COLORS.tileEdge)
	tile.seam:Hide()
	tile:Show()
end

local function ShowSeam(tile, previous, isLinked)
	tile.previous = previous
	tile.seam.tip = isLinked and 'Take them apart' or 'Link them'
	tile.seam.glyph:SetVertexColor(unpack(isLinked and WHITE or COLORS.apart))
	tile.seam:Show()
end

-- one block, with its rows as they are on your screen
local function FillBlock(rows, left, top, index, previous, count)
	local width = MostInARow(rows) * (TILE.width + SEAM.width) - SEAM.width
	for number, row in ipairs(rows) do
		local each = (width - (#row - 1) * SEAM.width) / #row
		local y = top - (number - 1) * (TILE.height + TILE.rowGap)
		for slot, window in ipairs(row) do
			index = index + 1
			local tile = tiles[index] or BuildTile(index)
			local x = left + (slot - 1) * (each + SEAM.width)
			PaintTile(tile, window, each, count)
			tile:ClearAllPoints()
			tile:SetPoint('TOPLEFT', x, y)
			tile.seam:ClearAllPoints()
			if slot > 1 or number == 1 then
				tile.seam:SetSize(SEAM.width, TILE.height)
				tile.seam:SetPoint('TOPLEFT', x - SEAM.width, y)
				local before = slot > 1 and row[slot - 1] or previous
				if before then ShowSeam(tile, before, slot > 1) end
			else
				tile.seam:SetSize(each, SEAM.height)
				tile.seam:SetPoint('BOTTOMLEFT', x, y)
				ShowSeam(tile, rows[number - 1][1], true)
			end
		end
	end
	return width, index
end

-- blocks next to each other until the line is full. a lot of them end up in a square
local function FillTiles(blocks, count)
	local columns = math.max(LEAST_ACROSS, math.ceil(math.sqrt(count)))
	local full = PAD + SEAM.width + columns * (TILE.width + SEAM.width)
	local start = PAD + (count > columns and SEAM.width or 0)
	local left, top, tallest, widest = start, -PAD, 0, 0
	local index, previous = 0, nil
	for _, rows in ipairs(blocks) do
		local width = MostInARow(rows) * (TILE.width + SEAM.width) - SEAM.width
		if left > start and left + width > full then
			left, top, tallest = start, top - tallest * (TILE.height + TILE.rowGap), 0
		end
		width, index = FillBlock(rows, left, top, index, previous, count)
		left = left + width + SEAM.width
		tallest, widest = math.max(tallest, #rows), math.max(widest, left - SEAM.width)
		previous = rows[#rows][#rows[#rows]]
	end
	return index, widest, tallest * (TILE.height + TILE.rowGap) - TILE.rowGap - top
end

local function Fill()
	local blocks = DamageMeter.Blocks()
	local count = #OpenWindows()
	local used, width, height = FillTiles(blocks, count)
	for index = used + 1, #tiles do
		tiles[index]:Hide()
		tiles[index].seam:Hide()
	end
	PaintLayouts()

	panel.add:SetPoint('TOPLEFT', width + ADD.gap, -PAD)
	panel.add:SetShown(count < DamageMeter.MOST_WINDOWS)
	panel.hint:SetText(count > 1 and 'Drag one on another to swap their lists.' or 'Pick a layout, or add another window.')
	panel.lock:SetValue(BUI.GetDB().damageMeter.locked)

	local least = math.max(panel.hint:GetStringWidth(), #LAYOUTS * (LAYOUT.size + LAYOUT.gap) - LAYOUT.gap) + PAD * 2
	width, height = math.max(width + ADD.gap + ADD.width + PAD, least), height + PAD + LAYOUT_HEIGHT + HINT_HEIGHT + FOOT.row * 2
	panel:SetSize(width, height)
	-- fifteen in a row don't fit on the screen
	panel:SetScale(math.min(1, UIParent:GetWidth() / width, UIParent:GetHeight() / height))
end

function Open(window)
	window:HideBreakdown()
	panel.window = window
	Fill()
	DamageMeter.ShowPanel(panel, window, window.cog)
end

function DamageMeter.ToggleOverview(window)
	if not panel then BuildPanel() end
	local wasOpen = panel:IsShown() and panel.window == window
	panel:Hide()
	if not wasOpen then Open(window) end
end
