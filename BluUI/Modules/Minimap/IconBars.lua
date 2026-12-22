local _, BUI = ...

local Pixel = BUI.Pixel
local AddonButtons = BUI.AddonButtons
local BUILib = BUI.BUILibClient
local WoWMinimap = _G.Minimap

local IconBars = {}
BUI.MinimapIconBars = IconBars

local MAX_BARS = 6
local MAX_PER_LINE = 40
local OUTSIDE_GAP = 1
local FLYOUT_COLUMNS = 6
local FLYOUT_PAD = 6
local HIDE_DELAY = 0.3
local OVERLAP_SLACK = 0.5
local DOTS_SCALE = 0.7
local TILE_COLOR = { 0.06, 0.06, 0.07, 1 }
local ERROR_COLOR = { 0.937, 0.267, 0.267, 1 }
local FIRST_BAR = { 'queue', 'mail', 'crafting', 'missions', 'LibDBIcon10_BluUI', 'LibDBIcon10_BluUILoot' }
local NEW_BAR_LOOK = { size = 20, spacing = 2, perLine = 0, background = true }
local NEW_BAR_PLACES = {
	{ 'BOTTOMLEFT', 'RIGHT' },
	{ 'TOPRIGHT', 'DOWN' },
	{ 'TOPLEFT', 'DOWN' },
	{ 'BOTTOMRIGHT', 'UP' },
	{ 'TOPLEFT', 'RIGHT' },
	{ 'BOTTOMRIGHT', 'LEFT' },
}

local MIRROR_LEFT_RIGHT = { BOTTOMLEFT = 'BOTTOMRIGHT', BOTTOMRIGHT = 'BOTTOMLEFT', TOPLEFT = 'TOPRIGHT', TOPRIGHT = 'TOPLEFT' }
local MIRROR_TOP_BOTTOM = { BOTTOMLEFT = 'TOPLEFT', BOTTOMRIGHT = 'TOPRIGHT', TOPLEFT = 'BOTTOMLEFT', TOPRIGHT = 'BOTTOMRIGHT' }

IconBars.MAX = MAX_BARS
IconBars.MAX_PER_LINE = MAX_PER_LINE

local strips = {}
local guests = {}
local buttons = {}
local inFlyout = {}
local flyout, flyoutButton, flyoutGuest
local flyoutOpen = false
local idleTime = 0

local function Config()
	return BUI.GetDB().interface.iconBars
end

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

function IconBars.Zoom(key)
	return (key and Config().zoom[key] or 100) / 100
end

local function PlaceButton(strip, button, layout, slot, edge, bordered)
	local frame = strip.frame
	AddonButtons.Dress(button, frame, layout.size, edge, frame:GetFrameLevel() + 2, IconBars.Zoom(button:GetName()), bordered)
	local original = button._buiOriginalFuncs
	original.ClearAllPoints(button)
	original.SetPoint(button, layout.corner, frame, layout.corner, slot[1], slot[2])
	button:Show()
	return button
end

local function PlaceGuest(strip, guest, cell, layout, slot, edge, bordered)
	local size = layout.size
	cell:SetSize(size, size)
	cell:ClearAllPoints()
	cell:SetPoint(layout.corner, strip.frame, layout.corner, slot[1], slot[2])
	cell:SetFrameLevel(strip.frame:GetFrameLevel() + 2)
	cell.clip:SetPoint('TOPLEFT', edge, -edge)
	cell.clip:SetPoint('BOTTOMRIGHT', -edge, edge)
	Pixel.ApplyBorder(cell, 1, 0, 0, 0, bordered and 1 or 0)
	cell:Show()
	guest.Place(cell, size - edge * 2)
	return cell
end

local function Fill(strip, entries, layout, look)
	local edge = Pixel.PixelSize(1)
	local bordered = look.background
	local color = look.tileColor
	local cellCount = 0
	for index = 1, #entries do
		local entry = entries[index]
		local slot = layout.slots[index]
		local holder
		if entry.GetObjectType then
			holder = PlaceButton(strip, entry, layout, slot, edge, bordered)
		else
			cellCount = cellCount + 1
			holder = PlaceGuest(strip, entry, Cell(strip, cellCount), layout, slot, edge, bordered)
		end

		local tile = Tile(strip, index)
		if bordered then
			tile:ClearAllPoints()
			tile:SetPoint('TOPLEFT', holder, 'TOPLEFT', edge, -edge)
			tile:SetPoint('BOTTOMRIGHT', holder, 'BOTTOMRIGHT', -edge, edge)
			tile:SetVertexColor(color[1], color[2], color[3], color[4])
			tile:Show()
		else
			tile:Hide()
		end
	end
	for index = #entries + 1, #strip.tiles do strip.tiles[index]:Hide() end
	for index = cellCount + 1, #strip.cells do strip.cells[index]:Hide() end
end

local function Clear(strip)
	for index = 1, #strip.tiles do strip.tiles[index]:Hide() end
	for index = 1, #strip.cells do strip.cells[index]:Hide() end
	strip.frame:Hide()
end

function IconBars.FillLook(bar)
	for key, value in pairs(NEW_BAR_LOOK) do
		if bar[key] == nil then bar[key] = value end
	end
	bar.tileColor = bar.tileColor or { TILE_COLOR[1], TILE_COLOR[2], TILE_COLOR[3], TILE_COLOR[4] }
	return bar
end

function IconBars.Seed(config)
	if not config.seeded or not config.bars[1] then
		config.seeded = true
		config.bars[1] = IconBars.FillLook({ name = 'Map icons', corner = 'BOTTOMLEFT', grow = 'RIGHT', offsetX = 0, offsetY = 0, items = CopyTable(FIRST_BAR) })
	end
	return config.bars
end

function IconBars.List()
	return IconBars.Seed(Config())
end

local function BarCorner(bar)
	local horizontal = bar.grow == 'RIGHT' or bar.grow == 'LEFT'
	if not bar.outside then return bar.corner, horizontal end
	return (horizontal and MIRROR_TOP_BOTTOM or MIRROR_LEFT_RIGHT)[bar.corner], horizontal
end

local function IconsPerLine(bar, room, step, gap)
	if bar.perLine > 0 then return bar.perLine end
	return math.max(1, math.floor((room + gap) / step))
end

local function Extent(count, size, gap)
	return math.max(1, count * size + (count - 1) * gap)
end

local function MapBorder(measure)
	return measure(math.max(0, BUI.GetDB().interface.minimapBorderWidth or 0))
end

function IconBars.Arrange(bar, count, measure, room)
	local size, gap = measure(bar.size), measure(bar.spacing)
	local step = size + gap
	local corner, horizontal = BarCorner(bar)
	local perLine = IconsPerLine(bar, room, step, gap)

	local alongExtent = Extent(math.min(count, perLine), size, gap)
	local acrossExtent = Extent(math.ceil(count / perLine), size, gap)
	local directionX = corner:find('RIGHT') and -1 or 1
	local directionY = corner:find('TOP') and -1 or 1
	local insetX, insetY = 0, 0
	if bar.outside then
		local border = MapBorder(measure)
		local away = border + measure(OUTSIDE_GAP)
		insetX = horizontal and -directionX * border or directionX * away
		insetY = horizontal and directionY * away or -directionY * border
	end

	local layout = {
		size = size,
		corner = corner,
		mapPoint = bar.corner,
		width = horizontal and alongExtent or acrossExtent,
		height = horizontal and acrossExtent or alongExtent,
		x = insetX + measure(bar.offsetX),
		y = insetY + measure(bar.offsetY),
		slots = {},
	}

	for index = 1, count do
		local along = ((index - 1) % perLine) * step
		local across = math.floor((index - 1) / perLine) * step
		if horizontal then
			layout.slots[index] = { along * directionX, across * directionY }
		else
			layout.slots[index] = { across * directionX, along * directionY }
		end
	end
	return layout
end

local function BarBox(layout, mapWidth, mapHeight)
	local x = (layout.mapPoint:find('RIGHT') and mapWidth or 0) + layout.x
	local y = (layout.mapPoint:find('TOP') and mapHeight or 0) + layout.y
	local left = layout.corner:find('RIGHT') and x - layout.width or x
	local bottom = layout.corner:find('TOP') and y - layout.height or y
	return { left = left, bottom = bottom, right = left + layout.width, top = bottom + layout.height }
end

local function Overlap(box, other)
	local apartAcross = box.left >= other.right - OVERLAP_SLACK or box.right <= other.left + OVERLAP_SLACK
	local apartUp = box.bottom >= other.top - OVERLAP_SLACK or box.top <= other.bottom + OVERLAP_SLACK
	return not apartAcross and not apartUp
end

local function BackUp(box, other, grow, gap)
	local across, up = 0, 0
	if grow == 'DOWN' then
		up = other.top + gap - box.bottom
	elseif grow == 'UP' then
		up = other.bottom - gap - box.top
	elseif grow == 'RIGHT' then
		across = other.left - gap - box.right
	else
		across = other.right + gap - box.left
	end
	box.left, box.right = box.left + across, box.right + across
	box.bottom, box.top = box.bottom + up, box.top + up
	return across, up
end

function IconBars.Settle(bars, layouts, mapWidth, mapHeight)
	local placed = {}
	for index, bar in ipairs(bars) do
		local layout = layouts[index]
		if layout and #layout.slots > 0 then
			local box = BarBox(layout, mapWidth, mapHeight)
			local gap = Pixel.Scale(bar.spacing)
			layout.movedX, layout.movedY = 0, 0
			for _, other in ipairs(placed) do
				if Overlap(box, other) then
					local across, up = BackUp(box, other, bar.grow, gap)
					layout.movedX, layout.movedY = layout.movedX + across, layout.movedY + up
				end
			end
			layout.x, layout.y = layout.x + layout.movedX, layout.y + layout.movedY
			placed[#placed + 1] = box
		end
	end
end

local function Stow(entry)
	if entry.GetObjectType then AddonButtons.Park(entry) else entry.Park() end
end

local function ParkFlyout()
	for index = 1, #inFlyout do Stow(inFlyout[index]) end
end

function IconBars.Shows(bar)
	return not bar.hidden
end

function IconBars.Home()
	local bars = IconBars.List()
	for index, bar in ipairs(bars) do
		if bar.flyout and IconBars.Shows(bar) then return index end
	end
	for index, bar in ipairs(bars) do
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
	if self:IsMouseOver() or flyoutButton:IsMouseOver() then
		idleTime = 0
		return
	end
	idleTime = idleTime + elapsed
	if idleTime >= HIDE_DELAY then CloseFlyout() end
end

local function FlyoutGrid(size, gap)
	local count = #inFlyout
	local pad = Pixel.Scale(FLYOUT_PAD)
	local step = size + gap
	local layout = {
		size = size,
		corner = 'TOPLEFT',
		width = pad * 2 + Extent(math.min(count, FLYOUT_COLUMNS), size, gap),
		height = pad * 2 + Extent(math.ceil(count / FLYOUT_COLUMNS), size, gap),
		slots = {},
	}

	for index = 1, count do
		local column = (index - 1) % FLYOUT_COLUMNS
		local row = math.floor((index - 1) / FLYOUT_COLUMNS)
		layout.slots[index] = { pad + column * step, -(pad + row * step) }
	end
	return layout
end

local function StartsLow(wantLow, low, high, span, limit)
	local fitsFromLow = low + span <= limit
	local fitsFromHigh = high - span >= 0
	if wantLow and not fitsFromLow and fitsFromHigh then return false end
	if not wantLow and not fitsFromHigh and fitsFromLow then return true end
	return wantLow
end

local function AnchorFlyout(home, gap)
	local corner, horizontal = BarCorner(home)
	local top, left = corner:find('TOP') ~= nil, corner:find('LEFT') ~= nil
	local buttonLeft = flyoutButton:GetLeft()
	if buttonLeft then
		local screenScale = UIParent:GetEffectiveScale()
		local buttonScale = flyoutButton:GetEffectiveScale() / screenScale
		local flyoutScale = flyout.frame:GetEffectiveScale() / screenScale
		if horizontal then
			local width = flyout.frame:GetWidth() * flyoutScale
			local low = buttonLeft * buttonScale
			local high = flyoutButton:GetRight() * buttonScale
			left = StartsLow(left, low, high, width, UIParent:GetWidth())
		else
			local height = flyout.frame:GetHeight() * flyoutScale
			local low = flyoutButton:GetBottom() * buttonScale
			local high = flyoutButton:GetTop() * buttonScale
			local fromBottom = StartsLow(not top, low, high, height, UIParent:GetHeight())
			top = not fromBottom
		end
	end
	local edge = top and 'TOP' or 'BOTTOM'
	local side = left and 'LEFT' or 'RIGHT'
	local frame = flyout.frame

	frame:ClearAllPoints()
	if horizontal then return frame:SetPoint(edge .. side, flyoutButton, (top and 'BOTTOM' or 'TOP') .. side, 0, top and -gap or gap) end
	frame:SetPoint(edge .. side, flyoutButton, edge .. (left and 'RIGHT' or 'LEFT'), left and gap or -gap, 0)
end

local function LayoutFlyout()
	local home = IconBars.List()[IconBars.Home()]
	local size, gap = Pixel.Scale(home.size), Pixel.Scale(math.max(0, home.spacing))
	local layout = FlyoutGrid(size, gap)

	flyout.frame:SetSize(layout.width, layout.height)
	AnchorFlyout(home, gap)
	Fill(flyout, inFlyout, layout, home)
	flyout.frame:Show()
end

local function OpenFlyout()
	if #inFlyout == 0 then return end
	flyoutOpen = true
	idleTime = 0
	LayoutFlyout()
	flyout.frame:SetScript('OnUpdate', WatchFlyout)
end

-- BugSack keeps its error count in here, 0 when wiped
local function WatchErrors()
	local broker = LibStub('LibDataBroker-1.1')

	local function Paint(count)
		flyoutButton.errorTile:SetShown((tonumber(count) or 0) > 0)
	end

	broker.RegisterCallback(IconBars, 'LibDataBroker_AttributeChanged_BugSack_text', function(_, _, _, count) Paint(count) end)

	local bugSack = broker:GetDataObjectByName('BugSack')
	Paint(bugSack and bugSack.text)
end

local function Create()
	if flyout then return end
	flyout = NewStrip('BUI_MinimapIconFlyout', 110, 'BackdropTemplate')
	flyout.frame:EnableMouse(true)
	flyout.frame:SetClampedToScreen(true)
	Pixel.SetTemplate(flyout.frame, 0.06, 0.06, 0.06, 0.95, 0.12, 0.12, 0.12, 1)

	flyoutButton = CreateFrame('Button', nil, UIParent)
	flyoutButton:Hide()
	flyoutButton.errorTile = flyoutButton:CreateTexture(nil, 'BACKGROUND')
	flyoutButton.errorTile:SetPoint('CENTER')
	flyoutButton.errorTile:SetColorTexture(unpack(ERROR_COLOR))
	flyoutButton.glyph = flyoutButton:CreateTexture(nil, 'ARTWORK')
	flyoutButton.glyph:SetPoint('CENTER')
	flyoutButton.glyph:SetTexture(BUILib.GetLibMedia('more'))
	flyoutButton:SetScript('OnEnter', OpenFlyout)
	flyoutButton:SetScript('OnClick', function()
		if flyoutOpen then CloseFlyout() else OpenFlyout() end
	end)
	flyoutGuest = {
		Place = function(cell, size)
			flyoutButton:SetParent(cell)
			flyoutButton:ClearAllPoints()
			flyoutButton:SetAllPoints(cell)
			flyoutButton:SetFrameLevel(cell:GetFrameLevel() + 3)
			flyoutButton.errorTile:SetSize(size, size)
			flyoutButton.glyph:SetSize(size * DOTS_SCALE, size * DOTS_SCALE)
			flyoutButton:Show()
		end,
	}

	WatchErrors()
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
		local list = {}
		for _, key in ipairs(bars[barIndex].items) do
			local entry = byKey[key]
			if entry and not placed[key] and not IconBars.Parked(bars[barIndex], key) then
				placed[key] = true
				if shows then list[#list + 1] = entry else Stow(entry) end
			end
		end
		entries[barIndex] = list
	end

	wipe(inFlyout)
	for index = 1, #guests do
		if not placed[guests[index].key] then inFlyout[#inFlyout + 1] = guests[index].guest end
	end
	for index = 1, #buttons do
		local name = buttons[index]:GetName()
		if not (name and placed[name]) then inFlyout[#inFlyout + 1] = buttons[index] end
	end
	return entries
end

function IconBars.Refresh()
	if not flyout then return end
	local bars = IconBars.List()
	local entries = Compose(bars)
	local home = IconBars.Home()
	local mapScale = WoWMinimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local room = WoWMinimap:GetWidth() * mapScale
	if home and #inFlyout > 0 then table.insert(entries[home], 1, flyoutGuest) end
	local layouts = {}
	for index, bar in ipairs(bars) do layouts[index] = IconBars.Arrange(bar, #entries[index], Pixel.Scale, room) end
	IconBars.Settle(bars, layouts, room, WoWMinimap:GetHeight() * mapScale)
	for index = 1, MAX_BARS do
		local bar = bars[index]
		if bar then
			local strip = Strip(index)
			local list = entries[index]
			local layout = layouts[index]
			local frame = strip.frame
			frame:SetSize(layout.width, layout.height)
			frame:ClearAllPoints()
			frame:SetPoint(layout.corner, WoWMinimap, layout.mapPoint, layout.x, layout.y)
			Fill(strip, list, layout, bar)
			frame:SetShown(#list > 0)
		elseif strips[index] then
			Clear(strips[index])
		end
	end

	if #inFlyout == 0 or not home then
		flyoutButton:Hide()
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

function IconBars.SetButtons(list)
	buttons = list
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
		if bar.parked then
			for _, key in ipairs(keys) do bar.parked[key] = nil end
		end
	end
	local target = barIndex and bars[barIndex]
	if target then
		for _, key in ipairs(keys) do target.items[#target.items + 1] = key end
	end
	IconBars.Refresh()
end

function IconBars.Parked(bar, key)
	return bar.parked ~= nil and bar.parked[key] == true
end

function IconBars.Park(bar, key, parked)
	if not bar.parked then bar.parked = {} end
	bar.parked[key] = parked or nil
	IconBars.Refresh()
end

function IconBars.SetHome(barIndex)
	for index, bar in ipairs(IconBars.List()) do
		bar.flyout = index == barIndex or nil
	end
	IconBars.Refresh()
end

local function FreePlace(bars)
	local used = {}
	for _, bar in ipairs(bars) do used[bar.corner .. bar.grow] = true end

	for _, place in ipairs(NEW_BAR_PLACES) do
		if not used[place[1] .. place[2]] then return place end
	end
	return NEW_BAR_PLACES[1]
end

function IconBars.Add()
	local bars = IconBars.List()
	if #bars >= MAX_BARS then return end

	local place = FreePlace(bars)
	bars[#bars + 1] = IconBars.FillLook({ name = 'Bar ' .. (#bars + 1), corner = place[1], grow = place[2], offsetX = 0, offsetY = 0, items = {} })
	IconBars.Refresh()
	return #bars
end

function IconBars.Remove(index)
	local bars = IconBars.List()
	if #bars < 2 or not bars[index] then return end
	table.remove(bars, index)
	IconBars.Refresh()
end

Pixel.OnScaleChange('MinimapIconBars', IconBars.Refresh)
