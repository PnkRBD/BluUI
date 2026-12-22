local _, BUI = ...

local Pixel = BUI.Pixel
local IconBars = BUI.MinimapIconBars

local Flyout = {}
BUI.MinimapFlyout = Flyout

local COLUMNS = 6
local PAD = 6
local HIDE_DELAY = 0.3
local DOTS_SCALE = 0.7

local box, strip, button
local icons = {}
local idleTime = 0

-- the three dots, they sit on a bar like any other icon
local dots = {}
Flyout.dots = dots

function dots:Place(cell, size)
	button:SetParent(cell)
	button:ClearAllPoints()
	button:SetAllPoints(cell)
	button:SetFrameLevel(cell:GetFrameLevel() + 3)
	button.errorTile:SetSize(size, size)
	button.glyph:SetSize(size * DOTS_SCALE, size * DOTS_SCALE)
	button:Show()
end

function dots:Park()
	button:Hide()
end

local function Close()
	box:Hide()
	for _, icon in ipairs(icons) do icon:Park() end
end

local function CloseWhenLeft(_, elapsed)
	if box:IsMouseOver() or button:IsMouseOver() then
		idleTime = 0
		return
	end
	idleTime = idleTime + elapsed
	if idleTime >= HIDE_DELAY then Close() end
end

-- low is the left or the bottom. flips only when the other way is the one that fits
local function FromLowEnd(wanted, low, high, span, limit)
	local fitsFromLow = low + span <= limit
	local fitsFromHigh = high - span >= 0
	if fitsFromLow == fitsFromHigh then return wanted end
	return fitsFromLow
end

local function PlaceBox(home, gap)
	local corner, horizontal = IconBars.Corner(home)
	local fromTop, fromLeft = corner:find('TOP') ~= nil, corner:find('LEFT') ~= nil
	box:ClearAllPoints()

	if horizontal then
		fromLeft = FromLowEnd(fromLeft, button:GetLeft(), button:GetRight(), box:GetWidth(), UIParent:GetWidth())
		local side = fromLeft and 'LEFT' or 'RIGHT'
		if fromTop then
			box:SetPoint('TOP' .. side, button, 'BOTTOM' .. side, 0, -gap)
		else
			box:SetPoint('BOTTOM' .. side, button, 'TOP' .. side, 0, gap)
		end
		return
	end

	fromTop = not FromLowEnd(not fromTop, button:GetBottom(), button:GetTop(), box:GetHeight(), UIParent:GetHeight())
	local edge = fromTop and 'TOP' or 'BOTTOM'
	if fromLeft then
		box:SetPoint(edge .. 'LEFT', button, edge .. 'RIGHT', gap, 0)
	else
		box:SetPoint(edge .. 'RIGHT', button, edge .. 'LEFT', -gap, 0)
	end
end

local function Open()
	if #icons == 0 then return end

	idleTime = 0
	local home = IconBars.List()[IconBars.Home()]
	local spacing = math.max(0, home.spacing)
	local grid = { corner = 'TOPLEFT', grow = 'RIGHT', size = home.size, spacing = spacing, perLine = COLUMNS, offsetX = 0, offsetY = 0 }
	local layout = IconBars.Arrange(grid, #icons, Pixel.Scale)
	local pad = Pixel.Scale(PAD)

	box:SetSize(layout.width + pad * 2, layout.height + pad * 2)
	PlaceBox(home, Pixel.Scale(spacing))
	strip.frame:SetPoint('TOPLEFT', pad, -pad)
	strip:Fill(icons, layout, home)
	box:Show()
end

-- home is false when there's no bar left to hold the dots
function Flyout.SetIcons(loose, home)
	icons = loose
	if box:IsShown() and home and #icons > 0 then return Open() end

	if not home then dots:Park() end
	Close()
end

-- BugSack keeps its error count in here, 0 when wiped
local function WatchErrors()
	local broker = LibStub('LibDataBroker-1.1')

	local function Paint(count)
		button.errorTile:SetShown((tonumber(count) or 0) > 0)
	end

	broker.RegisterCallback(Flyout, 'LibDataBroker_AttributeChanged_BugSack_text', function(_, _, _, count) Paint(count) end)

	local bugSack = broker:GetDataObjectByName('BugSack')
	Paint(bugSack and bugSack.text)
end

local function CreateButton()
	button = CreateFrame('Button', nil, UIParent)
	button:Hide()
	button.errorTile = button:CreateTexture(nil, 'BACKGROUND')
	button.errorTile:SetPoint('CENTER')
	button.errorTile:SetColorTexture(0.42, 0.08, 0.09, 1)
	button.glyph = button:CreateTexture(nil, 'ARTWORK')
	button.glyph:SetPoint('CENTER')
	button.glyph:SetTexture(BUI.BUILibClient.GetLibMedia('more'))
	button:SetScript('OnEnter', Open)
	button:SetScript('OnClick', function()
		if box:IsShown() then Close() else Open() end
	end)
end

function Flyout.Create()
	box = CreateFrame('Frame', 'BUI_MinimapIconFlyout', UIParent, 'BackdropTemplate')
	box:SetFrameStrata('MEDIUM')
	box:SetFrameLevel(110)
	box:EnableMouse(true)
	box:SetClampedToScreen(true)
	box:Hide()
	box:SetScript('OnUpdate', CloseWhenLeft)
	Pixel.SetTemplate(box, 0.06, 0.06, 0.06, 0.95, 0.12, 0.12, 0.12, 1)

	strip = BUI.MinimapIconStrip.New(nil, box, 111)
	CreateButton()
	WatchErrors()
end
