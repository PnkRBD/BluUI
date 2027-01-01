local _, BUI = ...

local EditMode = BUI.EditMode
local Pixel = BUI.Pixel

local GRID = { alpha = 0.09, middle = 0.35 }
local DASH = { length = 7, gap = 5 }
-- the tip of the marker isn't quite at the bottom of its picture
local MARKER_TIP = 2
local FADE_IN = 0.35
-- how far apart the lines can be
EditMode.GRID_SIZES = { 10, 20, 40, 80 }
EditMode.LINES_LEVEL = 1400
-- teal means linked, or about to be
EditMode.LINKED = { 0.18, 0.66, 0.63 }

local stage, ground, lines
-- one for every size you've looked at
local grids = {}
local guides, dashes, dots = {}, {}, {}
local drawn, shown = 0, 0
local dotted, dotsShown = 0, 0

-- a click on nothing lets go of what you had, and still turns the camera
local function BuildGround()
	ground = CreateFrame('Frame', nil, stage)
	ground:SetAllPoints()
	ground:SetFrameStrata('BACKGROUND')
	ground:SetFrameLevel(0)
	ground:SetPropagateMouseClicks(true)
	ground:SetPropagateMouseMotion(true)
	ground:SetScript('OnMouseDown', function()
		if EditMode.ShowsBoxes() then EditMode.Select(nil) end
	end)
end

local function GridLine(grid, offset, isUpright)
	local line = grid:CreateTexture(nil, 'BORDER')
	line:SetColorTexture(1, 1, 1, offset == 0 and GRID.middle or GRID.alpha)
	if isUpright then
		line:SetWidth(Pixel.PixelSize(1))
		line:SetPoint('TOP', offset, 0)
		line:SetPoint('BOTTOM', offset, 0)
	else
		line:SetHeight(Pixel.PixelSize(1))
		line:SetPoint('LEFT', 0, offset)
		line:SetPoint('RIGHT', 0, offset)
	end
end

local function BuildGrid(step)
	local grid = CreateFrame('Frame', nil, ground)
	grid:SetAllPoints()
	local halfWidth, halfHeight = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
	GridLine(grid, 0, true)
	GridLine(grid, 0, false)
	for offset = step, halfWidth, step do
		GridLine(grid, offset, true)
		GridLine(grid, -offset, true)
	end
	for offset = step, halfHeight, step do
		GridLine(grid, offset, false)
		GridLine(grid, -offset, false)
	end
	grids[step] = grid
end

function EditMode.RefreshGrid()
	local settings = BUI.GetDB().editMode
	if settings.grid and not grids[settings.gridSize] then BuildGrid(settings.gridSize) end
	for step, grid in pairs(grids) do grid:SetShown(settings.grid and step == settings.gridSize) end
end

local function NewLine(thickness, red, green, blue)
	local line = lines:CreateLine(nil, 'ARTWORK')
	line:SetColorTexture(red, green, blue)
	line:SetThickness(Pixel.PixelSize(thickness))
	line:Hide()
	return line
end

local function DrawLine(line, fromX, fromY, toX, toY)
	line:SetStartPoint('BOTTOMLEFT', lines, fromX, fromY)
	line:SetEndPoint('BOTTOMLEFT', lines, toX, toY)
	line:Show()
end

function EditMode.ShowGuides(x, y)
	guides.upright:SetShown(x ~= nil)
	guides.flat:SetShown(y ~= nil)
	if x then DrawLine(guides.upright, x, 0, x, UIParent:GetHeight()) end
	if y then DrawLine(guides.flat, 0, y, UIParent:GetWidth(), y) end
end

function EditMode.StartDashes()
	drawn, dotted = 0, 0
end

-- hides what's left of the last time
function EditMode.EndDashes()
	for index = drawn + 1, shown do
		dashes[index]:Hide()
		dashes[index].fromX = nil
	end
	for index = dotted + 1, dotsShown do dots[index]:Hide() end
	shown, dotsShown = drawn, dotted
end

-- with all the anchors on only a few of them move, the rest is where it was
local function PutDash(dash, fromX, fromY, toX, toY)
	if dash.fromX == fromX and dash.fromY == fromY and dash.toX == toX and dash.toY == toY then return end
	dash.fromX, dash.fromY, dash.toX, dash.toY = fromX, fromY, toX, toY
	DrawLine(dash, fromX, fromY, toX, toY)
end

-- the game has no dashed lines, so it's a row of short ones
function EditMode.Dash(fromX, fromY, toX, toY)
	local x, y = toX - fromX, toY - fromY
	local length = math.sqrt(x * x + y * y)
	for start = 0, length - 1, DASH.length + DASH.gap do
		local finish = math.min(start + DASH.length, length)
		drawn = drawn + 1
		dashes[drawn] = dashes[drawn] or NewLine(2, unpack(EditMode.LINKED))
		local startX, startY = fromX + x * start / length, fromY + y * start / length
		PutDash(dashes[drawn], startX, startY, fromX + x * finish / length, fromY + y * finish / length)
	end
end

local function NewDot()
	local dot = lines:CreateTexture(nil, 'OVERLAY')
	dot:SetTexture(BUI.BUILibClient.GetLibMedia('smoothdisc'))
	dot:SetVertexColor(unpack(EditMode.LINKED))
	return dot
end

-- round, at the end of a line
function EditMode.Dot(x, y, size)
	dotted = dotted + 1
	dots[dotted] = dots[dotted] or NewDot()
	local dot = dots[dotted]
	dot:SetSize(size, size)
	dot:SetPoint('CENTER', lines, 'BOTTOMLEFT', x, y)
	dot:Show()
end

function EditMode.ShowMarker(x, y)
	guides.pin:SetShown(x ~= nil)
	if x then guides.pin:SetPoint('BOTTOM', lines, 'BOTTOMLEFT', x, y - MARKER_TIP) end
end

-- over everything while you aim, or your click would pick something
local function BuildCatcher()
	local catcher = CreateFrame('Frame', nil, stage)
	catcher:SetAllPoints()
	catcher:SetFrameStrata('TOOLTIP')
	catcher:EnableMouse(true)
	catcher:SetScript('OnMouseDown', function() EditMode.DropPress() end)
	catcher:Hide()
	EditMode.catcher = catcher
end

function EditMode.FadeInStage()
	stage:Show()
	BUI.BUILibClient.Motion.To(stage, 'alpha', 1, FADE_IN, { from = 0 })
end

function EditMode.BuildStage(OnUpdate)
	stage = CreateFrame('Frame', nil, UIParent)
	stage:SetAllPoints()
	stage:SetFrameStrata('HIGH')
	stage:Hide()
	stage:SetScript('OnUpdate', OnUpdate)
	BuildGround()
	BuildCatcher()

	-- the boxes, the lines and everything you pull, so it can all go away at once
	EditMode.cover = CreateFrame('Frame', nil, stage)
	EditMode.cover:SetAllPoints()
	lines = CreateFrame('Frame', nil, EditMode.cover)
	lines:SetAllPoints()
	lines:SetFrameLevel(EditMode.LINES_LEVEL)
	guides.upright, guides.flat = NewLine(1, 1, 1, 1), NewLine(1, 1, 1, 1)
	guides.pin = BUI.BUILibClient.Widget.SharpIcon(lines, 'pin', 'OVERLAY')
	guides.pin:Hide()
	return stage
end
