local _, BUI = ...

local Pixel = BUI.Pixel
local AddonButtons = BUI.AddonButtons
local BUILib = BUI.BUILibClient
local WoWMinimap = _G.Minimap

local ButtonBar = {}
BUI.MinimapButtonBar = ButtonBar

local IconBars = {}
BUI.MinimapIconBars = IconBars

local SIDES = {
	BOTTOM = { START = { 'TOPLEFT', 'BOTTOMLEFT' }, CENTER = { 'TOP', 'BOTTOM' }, END = { 'TOPRIGHT', 'BOTTOMRIGHT' }, horizontal = true,  dirX = 1,  dirY = -1 },
	TOP    = { START = { 'BOTTOMLEFT', 'TOPLEFT' }, CENTER = { 'BOTTOM', 'TOP' }, END = { 'BOTTOMRIGHT', 'TOPRIGHT' }, horizontal = true,  dirX = 1,  dirY = 1  },
	LEFT   = { START = { 'TOPRIGHT', 'TOPLEFT' },   CENTER = { 'RIGHT', 'LEFT' }, END = { 'BOTTOMRIGHT', 'BOTTOMLEFT' }, horizontal = false, dirX = -1, dirY = -1 },
	RIGHT  = { START = { 'TOPLEFT', 'TOPRIGHT' },   CENTER = { 'LEFT', 'RIGHT' }, END = { 'BOTTOMLEFT', 'BOTTOMRIGHT' }, horizontal = false, dirX = 1,  dirY = -1 },
}

local MAX_BARS = 6
local INSET = 4
local FLYOUT_COLUMNS = 6
local FLYOUT_PAD = 6
local HIDE_DELAY = 0.3
local MORE_GLYPH = 0.7
local TILE_COLOR = { 0.06, 0.06, 0.07, 1 }
local FIRST_BAR = { 'queue', 'mail', 'crafting', 'missions' }
local CORNERS = {
	{ 'BOTTOMLEFT', 'RIGHT' }, { 'TOPRIGHT', 'DOWN' }, { 'TOPLEFT', 'DOWN' }, { 'BOTTOMRIGHT', 'UP' }, { 'TOPLEFT', 'RIGHT' }, { 'BOTTOMRIGHT', 'LEFT' },
}

local ACROSS = { BOTTOMLEFT = 'BOTTOMRIGHT', BOTTOMRIGHT = 'BOTTOMLEFT', TOPLEFT = 'TOPRIGHT', TOPRIGHT = 'TOPLEFT' }
local OVER = { BOTTOMLEFT = 'TOPLEFT', BOTTOMRIGHT = 'TOPRIGHT', TOPLEFT = 'BOTTOMLEFT', TOPRIGHT = 'BOTTOMRIGHT' }

IconBars.MAX = MAX_BARS

local function NewStrip(name, level, template)
	local frame = CreateFrame('Frame', name, UIParent, template)
	frame:SetFrameStrata('MEDIUM')
	frame:SetFrameLevel(level)
	frame:Hide()
	return { frame = frame, tiles = {}, cells = {} }
end

local function Tile(strip, index)
	local tile = strip.tiles[index]
	if not tile then
		tile = strip.frame:CreateTexture(nil, 'BACKGROUND', nil, 1)
		tile:SetTexture('Interface\\Buttons\\WHITE8x8')
		strip.tiles[index] = tile
	end
	return tile
end

local function Cell(strip, index)
	local cell = strip.cells[index]
	if not cell then
		cell = CreateFrame('Frame', nil, strip.frame, 'BackdropTemplate')
		cell.clip = CreateFrame('Frame', nil, cell)
		cell.clip:SetClipsChildren(true)
		cell.host = CreateFrame('Frame', nil, cell.clip, 'ResizeLayoutFrame')
		cell.host:SetPoint('CENTER', cell)
		cell.host:SetSize(1, 1)
		strip.cells[index] = cell
	end
	return cell
end

local function PlaceButton(strip, button, size, edge, corner, x, y, zoom)
	local frame = strip.frame
	AddonButtons.Dress(button, frame, size, size - edge * 2, size, frame:GetFrameLevel() + 2, zoom)
	local original = button._buiOriginalFuncs
	original.ClearAllPoints(button)
	original.SetPoint(button, corner, frame, corner, x, y)
	button:Show()
	return button
end

local function PlaceGuest(strip, guest, cell, size, edge, corner, x, y)
	cell:SetSize(size, size)
	cell:ClearAllPoints()
	cell:SetPoint(corner, strip.frame, corner, x, y)
	cell:SetFrameLevel(strip.frame:GetFrameLevel() + 2)
	cell.clip:SetPoint('TOPLEFT', edge, -edge)
	cell.clip:SetPoint('BOTTOMRIGHT', -edge, edge)
	Pixel.ApplyBorder(cell, 1, 0, 0, 0, 1)
	cell:Show()
	guest.Place(cell, size - edge * 2)
	return cell
end

local function Fill(strip, entries, layout, color, zoom)
	local edge = Pixel.PixelSize(1)
	local cellCount = 0
	for index = 1, #entries do
		local entry = entries[index]
		local slot = layout.slots[index]
		local holder
		if entry.GetObjectType then
			holder = PlaceButton(strip, entry, layout.size, edge, layout.corner, slot[1], slot[2], zoom and zoom(entry:GetName()))
		else
			cellCount = cellCount + 1
			holder = PlaceGuest(strip, entry, Cell(strip, cellCount), layout.size, edge, layout.corner, slot[1], slot[2])
		end
		local tile = Tile(strip, index)
		tile:ClearAllPoints()
		tile:SetPoint('TOPLEFT', holder, 'TOPLEFT', edge, -edge)
		tile:SetPoint('BOTTOMRIGHT', holder, 'BOTTOMRIGHT', -edge, edge)
		tile:SetVertexColor(color[1], color[2], color[3], color[4])
		tile:Show()
	end
	for index = #entries + 1, #strip.tiles do strip.tiles[index]:Hide() end
	for index = cellCount + 1, #strip.cells do strip.cells[index]:Hide() end
end

local beside
local besideButtons = {}

local function BesideConfig()
	return BUI.GetDB().interface.buttonBar
end

function ButtonBar.Arrange(config, count, measure)
	local anchor = SIDES[config.side]
	local size, gap = measure(config.size), measure(config.spacing)
	local perLine = config.perLine > 0 and config.perLine or math.max(1, count)
	local lineCount = math.min(count, perLine)
	local crossCount = math.ceil(count / perLine)
	local lineExtent = math.max(1, lineCount * size + (lineCount - 1) * gap)
	local crossExtent = math.max(1, crossCount * size + (crossCount - 1) * gap)
	local mapGap = measure(config.gap)
	local points = anchor[config.align]
	local layout = {
		size = size,
		width = anchor.horizontal and lineExtent or crossExtent,
		height = anchor.horizontal and crossExtent or lineExtent,
		point = points[1],
		relativePoint = points[2],
		x = measure(config.offsetX) + ((config.side == 'LEFT' and -mapGap) or (config.side == 'RIGHT' and mapGap) or 0),
		y = measure(config.offsetY) + ((config.side == 'TOP' and mapGap) or (config.side == 'BOTTOM' and -mapGap) or 0),
		corner = (anchor.dirY == 1 and 'BOTTOM' or 'TOP') .. (anchor.dirX == -1 and 'RIGHT' or 'LEFT'),
		slots = {},
	}
	local step = size + gap
	for index = 1, count do
		local x, y = ((index - 1) % perLine) * step, math.floor((index - 1) / perLine) * step
		if not anchor.horizontal then x, y = y, x end
		layout.slots[index] = { x * anchor.dirX, y * anchor.dirY }
	end
	return layout
end

function ButtonBar.Refresh()
	if not beside then return end
	local config = BesideConfig()
	local count = #besideButtons
	local layout = ButtonBar.Arrange(config, count, Pixel.Scale)
	local frame = beside.frame
	frame:SetSize(layout.width, layout.height)
	frame:ClearAllPoints()
	frame:SetPoint(layout.point, WoWMinimap, layout.relativePoint, layout.x, layout.y)
	Fill(beside, besideButtons, layout, config.background)
	frame:SetShown(count > 0)
end

function ButtonBar.Show()
	if not beside then beside = NewStrip('BUI_MinimapButtonBar', 100) end
end

function ButtonBar.Hide()
	besideButtons = {}
	ButtonBar.Refresh()
end

function ButtonBar.Layout(list)
	besideButtons = list
	ButtonBar.Refresh()
end

AddonButtons.Register('BAR', ButtonBar)
Pixel.OnScaleChange('MinimapButtonBar', ButtonBar.Refresh)

local strips = {}
local guests = {}
local buttons = {}
local inFlyout = {}
local flyout, more, moreGuest
local flyoutOpen = false
local pinning = false
local idle = 0

local function Config()
	return BUI.GetDB().interface.iconBars
end

function IconBars.Zoom(key)
	return (key and Config().zoom[key] or 100) / 100
end

function IconBars.List()
	local config = Config()
	if not config.seeded or not config.bars[1] then
		config.seeded = true
		config.bars[1] = { name = 'Map icons', corner = 'BOTTOMLEFT', grow = 'RIGHT', offsetX = 0, offsetY = 0, items = CopyTable(FIRST_BAR) }
	end
	return config.bars
end

local function BarCorner(bar)
	local horizontal = bar.grow == 'RIGHT' or bar.grow == 'LEFT'
	if not bar.outside then return bar.corner, horizontal end
	return (horizontal and OVER or ACROSS)[bar.corner], horizontal
end

function IconBars.Arrange(config, bar, count, measure, room)
	local size, gap = measure(config.size), measure(config.spacing)
	local step = size + gap
	local corner, horizontal = BarCorner(bar)
	local outside = bar.outside
	local inset = measure(INSET)
	local perLine = math.max(1, math.floor((room - (outside and 0 or inset * 2) + gap) / step))
	local lineCount = math.min(count, perLine)
	local crossCount = math.ceil(count / perLine)
	local lineExtent = math.max(1, lineCount * size + (lineCount - 1) * gap)
	local crossExtent = math.max(1, crossCount * size + (crossCount - 1) * gap)
	local dirX = corner:find('RIGHT') and -1 or 1
	local dirY = corner:find('TOP') and -1 or 1
	local layout = {
		size = size,
		corner = corner,
		mapPoint = bar.corner,
		width = horizontal and lineExtent or crossExtent,
		height = horizontal and crossExtent or lineExtent,
		x = ((outside and horizontal) and 0 or dirX * inset) + measure(bar.offsetX),
		y = ((outside and not horizontal) and 0 or dirY * inset) + measure(bar.offsetY),
		slots = {},
	}
	for index = 1, count do
		local along, across = ((index - 1) % perLine) * step, math.floor((index - 1) / perLine) * step
		if horizontal then
			layout.slots[index] = { along * dirX, across * dirY }
		else
			layout.slots[index] = { across * dirX, along * dirY }
		end
	end
	return layout
end

local function Stow(entry)
	if entry.GetObjectType then AddonButtons.Park(entry) else entry.Park() end
end

local function ParkFlyout()
	for index = 1, #inFlyout do Stow(inFlyout[index]) end
end

function IconBars.Shows(bar)
	return not (pinning and bar.hidden)
end

function IconBars.Home()
	for index, bar in ipairs(IconBars.List()) do
		if IconBars.Shows(bar) then return index end
	end
end

local function CloseFlyout()
	flyoutOpen = false
	if flyout then
		flyout.frame:SetScript('OnUpdate', nil)
		flyout.frame:Hide()
	end
	ParkFlyout()
end

local function WatchFlyout(self, elapsed)
	if self:IsMouseOver() or more:IsMouseOver() then
		idle = 0
		return
	end
	idle = idle + elapsed
	if idle >= HIDE_DELAY then CloseFlyout() end
end

local function LayoutFlyout()
	local config = Config()
	local size, gap = Pixel.Scale(config.size), Pixel.Scale(config.spacing)
	local count = #inFlyout
	local columns = math.min(count, FLYOUT_COLUMNS)
	local rows = math.ceil(count / FLYOUT_COLUMNS)
	local pad = Pixel.Scale(FLYOUT_PAD)
	local layout = {
		size = size,
		corner = 'TOPLEFT',
		width = pad * 2 + columns * size + (columns - 1) * gap,
		height = pad * 2 + rows * size + (rows - 1) * gap,
		slots = {},
	}
	for index = 1, count do
		local column, row = (index - 1) % FLYOUT_COLUMNS, math.floor((index - 1) / FLYOUT_COLUMNS)
		layout.slots[index] = { pad + column * (size + gap), -(pad + row * (size + gap)) }
	end
	local frame = flyout.frame
	local corner, horizontal = BarCorner(IconBars.List()[IconBars.Home()])
	local top, left = corner:find('TOP'), corner:find('LEFT')
	local edge, side = top and 'TOP' or 'BOTTOM', left and 'LEFT' or 'RIGHT'
	frame:SetSize(layout.width, layout.height)
	frame:ClearAllPoints()
	if horizontal then
		frame:SetPoint(edge .. side, more, (top and 'BOTTOM' or 'TOP') .. side, 0, top and -gap or gap)
	else
		frame:SetPoint(edge .. side, more, edge .. (left and 'RIGHT' or 'LEFT'), left and gap or -gap, 0)
	end
	Fill(flyout, inFlyout, layout, TILE_COLOR, IconBars.Zoom)
	frame:Show()
end

local function OpenFlyout()
	if #inFlyout == 0 then return end
	flyoutOpen = true
	idle = 0
	LayoutFlyout()
	flyout.frame:SetScript('OnUpdate', WatchFlyout)
end

local function Create()
	if flyout then return end
	flyout = NewStrip('BUI_MinimapIconFlyout', 110, 'BackdropTemplate')
	flyout.frame:EnableMouse(true)
	flyout.frame:SetClampedToScreen(true)
	Pixel.SetTemplate(flyout.frame, 0.06, 0.06, 0.06, 0.95, 0.12, 0.12, 0.12, 1)

	more = CreateFrame('Button', nil, UIParent)
	more:Hide()
	more.glyph = more:CreateTexture(nil, 'ARTWORK')
	more.glyph:SetPoint('CENTER')
	more.glyph:SetTexture(BUILib.GetLibMedia('more'))
	more:SetScript('OnEnter', OpenFlyout)
	more:SetScript('OnClick', function()
		if flyoutOpen then CloseFlyout() else OpenFlyout() end
	end)
	moreGuest = {
		Place = function(cell, size)
			more:SetParent(cell)
			more:ClearAllPoints()
			more:SetAllPoints(cell)
			more:SetFrameLevel(cell:GetFrameLevel() + 3)
			more.glyph:SetSize(size * MORE_GLYPH, size * MORE_GLYPH)
			more:Show()
		end,
	}
end

local function Strip(index)
	local strip = strips[index]
	if not strip then
		strip = NewStrip('BUI_MinimapIconBar' .. index, 100)
		strips[index] = strip
	end
	return strip
end

local function Compose(bars)
	local byKey, placed, entries = {}, {}, {}
	for index = 1, #guests do byKey[guests[index].key] = guests[index].guest end
	for index = 1, #buttons do
		local name = buttons[index]:GetName()
		if name then byKey[name] = buttons[index] end
	end
	for barIndex = 1, #bars do
		local shows = IconBars.Shows(bars[barIndex])
		local list = not pinning and entries[1] or {}
		for _, key in ipairs(bars[barIndex].items) do
			local entry = byKey[key]
			if entry and not placed[key] then
				placed[key] = true
				if shows then list[#list + 1] = entry else Stow(entry) end
			end
		end
		entries[barIndex] = (pinning or barIndex == 1) and list or {}
	end
	wipe(inFlyout)
	local rest = pinning and inFlyout or entries[1]
	for index = 1, #guests do
		if not placed[guests[index].key] then rest[#rest + 1] = guests[index].guest end
	end
	for index = 1, #buttons do
		local name = buttons[index]:GetName()
		if not (name and placed[name]) then inFlyout[#inFlyout + 1] = buttons[index] end
	end
	return entries
end

function IconBars.Refresh()
	if not flyout then return end
	local config = Config()
	local bars = IconBars.List()
	local entries = Compose(bars)
	local home = IconBars.Home()
	local room = WoWMinimap:GetWidth() * WoWMinimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
	for index = 1, MAX_BARS do
		local bar = bars[index]
		if bar then
			local strip = Strip(index)
			local list = entries[index]
			if index == home and #inFlyout > 0 then table.insert(list, 1, moreGuest) end
			local layout = IconBars.Arrange(config, bar, #list, Pixel.Scale, room)
			local frame = strip.frame
			frame:SetSize(layout.width, layout.height)
			frame:ClearAllPoints()
			frame:SetPoint(layout.corner, WoWMinimap, layout.mapPoint, layout.x, layout.y)
			Fill(strip, list, layout, TILE_COLOR, IconBars.Zoom)
			frame:SetShown(#list > 0)
		elseif strips[index] then
			Fill(strips[index], {}, { slots = {} }, TILE_COLOR)
			strips[index].frame:Hide()
		end
	end
	if #inFlyout == 0 or not home then
		more:Hide()
		CloseFlyout()
	elseif flyoutOpen then
		LayoutFlyout()
	else
		ParkFlyout()
	end
end

function IconBars.SetGuests(list)
	Create()
	guests = list
	IconBars.Refresh()
end

function IconBars.Live()
	local live = {}
	for index = 1, #guests do live[guests[index].key] = true end
	for index = 1, #buttons do
		local name = buttons[index]:GetName()
		if name then live[name] = true end
	end
	return live
end

function IconBars.BarOf(key)
	for index, bar in ipairs(IconBars.List()) do
		for _, item in ipairs(bar.items) do
			if item == key then return index end
		end
	end
end

function IconBars.Pin(keys, barIndex)
	local bars = IconBars.List()
	local moving = {}
	for _, key in ipairs(keys) do moving[key] = true end
	for _, bar in ipairs(bars) do
		for position = #bar.items, 1, -1 do
			if moving[bar.items[position]] then table.remove(bar.items, position) end
		end
	end
	local target = barIndex and bars[barIndex]
	if target then
		for _, key in ipairs(keys) do target.items[#target.items + 1] = key end
	end
	IconBars.Refresh()
end

function IconBars.Add()
	local bars = IconBars.List()
	if #bars >= MAX_BARS then return end
	local used = {}
	for _, bar in ipairs(bars) do used[bar.corner .. bar.grow] = true end
	local corner, grow = CORNERS[1][1], CORNERS[1][2]
	for _, pair in ipairs(CORNERS) do
		if not used[pair[1] .. pair[2]] then
			corner, grow = pair[1], pair[2]
			break
		end
	end
	bars[#bars + 1] = { name = 'Bar ' .. (#bars + 1), corner = corner, grow = grow, offsetX = 0, offsetY = 0, items = {} }
	IconBars.Refresh()
	return #bars
end

function IconBars.Remove(index)
	local bars = IconBars.List()
	if #bars < 2 or not bars[index] then return end
	table.remove(bars, index)
	IconBars.Refresh()
end

AddonButtons.Register('ICONBAR', {
	Show = function() pinning = true end,
	Hide = function()
		pinning = false
		buttons = {}
		IconBars.Refresh()
	end,
	Layout = function(list)
		buttons = list
		IconBars.Refresh()
	end,
})
Pixel.OnScaleChange('MinimapIconBars', IconBars.Refresh)
