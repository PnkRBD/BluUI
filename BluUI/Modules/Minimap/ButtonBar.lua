local _, BUI = ...

local Pixel = BUI.Pixel
local AddonButtons = BUI.AddonButtons
local WoWMinimap = _G.Minimap

local ButtonBar = {}
BUI.MinimapButtonBar = ButtonBar

local ANCHORS = {
	BOTTOM = { START = { 'TOPLEFT', 'BOTTOMLEFT' }, CENTER = { 'TOP', 'BOTTOM' }, END = { 'TOPRIGHT', 'BOTTOMRIGHT' }, horizontal = true,  dirX = 1,  dirY = -1 },
	TOP    = { START = { 'BOTTOMLEFT', 'TOPLEFT' }, CENTER = { 'BOTTOM', 'TOP' }, END = { 'BOTTOMRIGHT', 'TOPRIGHT' }, horizontal = true,  dirX = 1,  dirY = 1  },
	LEFT   = { START = { 'TOPRIGHT', 'TOPLEFT' },   CENTER = { 'RIGHT', 'LEFT' }, END = { 'BOTTOMRIGHT', 'BOTTOMLEFT' }, horizontal = false, dirX = -1, dirY = -1 },
	RIGHT  = { START = { 'TOPLEFT', 'TOPRIGHT' },   CENTER = { 'LEFT', 'RIGHT' }, END = { 'BOTTOMLEFT', 'BOTTOMRIGHT' }, horizontal = false, dirX = 1,  dirY = -1 },
}

local frame
local tiles = {}
local cells = {}
local buttons = {}
local guests = {}

local function Config()
	return BUI.GetDB().interface.buttonBar
end

function ButtonBar.Arrange(config, count, measure, firstGroup)
	local anchor = ANCHORS[config.side]
	local size, gap = measure(config.size), measure(config.spacing)
	local perLine = config.perLine > 0 and config.perLine or math.max(1, count)
	local lineCount = math.min(count, perLine)
	local crossCount = math.ceil(count / perLine)

	local split = 0
	if firstGroup and firstGroup > 0 and firstGroup < count and crossCount == 1 then split = measure(config.groupGap) end

	local lineExtent = math.max(1, lineCount * size + (lineCount - 1) * gap + split)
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
		local line, cross = (index - 1) % perLine, math.floor((index - 1) / perLine)
		local x, y = line * step, cross * step
		if index > (firstGroup or count) then x = x + split end
		if not anchor.horizontal then x, y = y, x end
		layout.slots[index] = { x * anchor.dirX, y * anchor.dirY }
	end
	return layout
end

local function Create()
	if frame then return end

	frame = CreateFrame('Frame', 'BUI_MinimapButtonBar', UIParent)
	frame:SetFrameStrata('MEDIUM')
	frame:SetFrameLevel(100)
	frame:EnableMouse(false)
end

local function Tile(index)
	local tile = tiles[index]
	if not tile then
		tile = frame:CreateTexture(nil, 'BACKGROUND')
		tile:SetTexture('Interface\\Buttons\\WHITE8x8')
		tiles[index] = tile
	end
	return tile
end

local function Cell(index)
	local cell = cells[index]
	if not cell then
		cell = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
		cell.host = CreateFrame('Frame', nil, cell, 'ResizeLayoutFrame')
		cell.host:SetPoint('CENTER')
		cell.host:SetSize(1, 1)
		cells[index] = cell
	end
	return cell
end

local function PlaceButton(button, size, edge, corner, x, y)
	AddonButtons.Dress(button, frame, size, size - edge * 2, size, frame:GetFrameLevel() + 2)

	local original = button._buiOriginalFuncs
	original.ClearAllPoints(button)
	original.SetPoint(button, corner, frame, corner, x, y)
	button:Show()
	return button
end

local function PlaceGuest(guest, cell, size, edge, corner, x, y)
	cell:SetSize(size, size)
	cell:ClearAllPoints()
	cell:SetPoint(corner, frame, corner, x, y)
	cell:SetFrameLevel(frame:GetFrameLevel() + 2)
	Pixel.ApplyBorder(cell, 1, 0, 0, 0, 1)
	cell:Show()

	guest.Place(cell, size - edge * 2)
	return cell
end

function ButtonBar.Refresh()
	if not frame then
		if #guests == 0 then return end
		Create()
	end

	local config = Config()
	local guestsFirst = config.mapIconsFirst
	local firstCount = guestsFirst and #guests or #buttons
	local count = #guests + #buttons
	local layout = ButtonBar.Arrange(config, count, Pixel.Scale, firstCount)

	frame:SetSize(layout.width, layout.height)
	frame:ClearAllPoints()
	frame:SetPoint(layout.point, WoWMinimap, layout.relativePoint, layout.x, layout.y)

	local edge = Pixel.PixelSize(1)
	local background = config.background
	local guestIndex, buttonIndex = 0, 0

	for index = 1, count do
		local slot = layout.slots[index]
		local holder

		if (index <= firstCount) == guestsFirst then
			guestIndex = guestIndex + 1
			holder = PlaceGuest(guests[guestIndex], Cell(guestIndex), layout.size, edge, layout.corner, slot[1], slot[2])
		else
			buttonIndex = buttonIndex + 1
			holder = PlaceButton(buttons[buttonIndex], layout.size, edge, layout.corner, slot[1], slot[2])
		end

		local tile = Tile(index)
		tile:ClearAllPoints()
		tile:SetPoint('TOPLEFT', holder, 'TOPLEFT', edge, -edge)
		tile:SetPoint('BOTTOMRIGHT', holder, 'BOTTOMRIGHT', -edge, edge)
		tile:SetVertexColor(background[1], background[2], background[3], background[4])
		tile:Show()
	end

	for index = count + 1, #tiles do tiles[index]:Hide() end
	for index = guestIndex + 1, #cells do cells[index]:Hide() end
	frame:SetShown(count > 0)
end

function ButtonBar.SetGuests(list)
	local same = #list == #guests
	for index = 1, #list do
		if list[index] ~= guests[index] then same = false end
	end
	if same then return end

	wipe(guests)
	for index = 1, #list do guests[index] = list[index] end
	ButtonBar.Refresh()
end

function ButtonBar.Show()
	Create()
end

function ButtonBar.Hide()
	buttons = {}
	ButtonBar.Refresh()
end

function ButtonBar.Layout(list)
	buttons = list
	ButtonBar.Refresh()
end

AddonButtons.Register('BAR', ButtonBar)
Pixel.OnScaleChange('MinimapButtonBar', ButtonBar.Refresh)
