local _, BUI = ...

local Pixel = BUI.Pixel
local DamageMeter = BUI.DamageMeter
local Window = DamageMeter.Window
local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget

local GRIP_SIZE = 13
local GRIP_COLOR = DamageMeter.GREY
local BAR = { room = 8, line = 2, color = { 0.65, 0.65, 0.69, 0.35 }, hover = { 1, 1, 1, 0.9 } }

-- where each bar sits, and which way you pull it to make things bigger
local SIDES = {
	left = { from = 'TOPLEFT', to = 'BOTTOMLEFT', x = -1, y = 0 },
	right = { from = 'TOPRIGHT', to = 'BOTTOMRIGHT', x = 1, y = 0 },
	top = { from = 'TOPLEFT', to = 'TOPRIGHT', x = 0, y = -1 },
	bottom = { from = 'BOTTOMLEFT', to = 'BOTTOMRIGHT', x = 0, y = 1 },
}
local CORNER = { x = 1, y = 1 }

-- the options page uses the same ones
DamageMeter.LIMITS = {
	width = { 140, 1200 },
	height = { 80, 900 },
}

-- what's being pulled right now
local pull

-- size is the saved one, or the one it gets from the chat
local function SetSize(window, size, width, height)
	if size.width == width and size.height == height then return end
	local rowsBefore = window:VisibleRows()
	size.width, size.height = width, height
	window:Resize()
	if window:VisibleRows() ~= rowsBefore then window:Draw() end
end

-- everything grows together, by how big it already is. whole pixels, or the text jiggles
local function PullEdge(right, down)
	if pull.rows[1][1].fitted then DamageMeter.StopSizing(pull.rows, pull.left, pull.top) end
	-- it stops one pixel from the edge of the screen
	local wider, taller = math.min(right * pull.x, pull.roomAcross), math.min(down * pull.y, pull.roomDown)
	local width = Pixel.Snap(math.clamp(pull.width + wider, pull.width * pull.least.width, pull.width * pull.most.width))
	local height = Pixel.Snap(math.clamp(pull.height + taller, pull.height * pull.least.height, pull.height * pull.most.height))
	if width == pull.lastWidth and height == pull.lastHeight then return end
	pull.lastWidth, pull.lastHeight = width, height
	local boxes = DamageMeter.Lay(pull.rows, width, height, pull.starts)
	for window, box in pairs(boxes) do SetSize(window, window:Choice(), box.width, box.height) end
	if pull.x >= 0 and pull.y >= 0 then return end

	-- left and top grow away from the corner they're pinned by, so that one has to move along
	local first = pull.rows[1][1]
	local spot = first:Choice()
	if pull.x < 0 then spot.left = pull.left + pull.width - width end
	if pull.y < 0 then spot.top = pull.top - pull.height + height end
	Widget.PlaceOnPixels(first.frame, spot.left, spot.top)
end

local function Shift(members, side, change)
	for _, window in ipairs(members) do
		local choice, size = window:Choice(), pull.starts[window][side] + change
		if window.fitted then
			choice[side] = size
		else
			SetSize(window, choice, side == 'width' and size or choice.width, side == 'height' and size or choice.height)
		end
	end
end

-- one side gets what the other gives up
local function PullSplit(right, down)
	local split = pull.split
	local side = split.side
	local smallest, biggest = DamageMeter.SMALLEST[side], DamageMeter.LIMITS[side][2]
	local first, second = pull.starts[split.first[1]], pull.starts[split.second[1]]
	local least = math.max(smallest - first[side], second[side] - biggest)
	local most = math.min(biggest - first[side], second[side] - smallest)
	-- a small one can already be past the limit
	local move = Pixel.Snap(math.clamp(side == 'width' and right or down, math.min(least, 0), math.max(most, 0)))
	if move == pull.lastMove then return end
	pull.lastMove = move
	local isFitted = split.first[1].fitted ~= nil
	if isFitted then DamageMeter.KeepShownSizes(pull.rows) end
	Shift(split.first, side, move)
	Shift(split.second, side, -move)
	if not isFitted then return end
	for window, box in pairs(DamageMeter.ChatBoxes(pull.rows)) do SetSize(window, window.fitted, box.width, box.height) end
end

local function FollowCursor()
	local x, y = GetCursorPosition()
	if x == pull.lastX and y == pull.lastY then return end
	pull.lastX, pull.lastY = x, y
	pull.Apply((x - pull.cursorX) / pull.scale, (pull.cursorY - y) / pull.scale)
	DamageMeter.MoveTools(pull.rows)
end

-- how much smaller and bigger all of them together can get, before one hits its limit
local function FindLimits(side)
	local smallest, biggest = unpack(DamageMeter.LIMITS[side])
	local least, most = 0, math.huge
	for _, start in pairs(pull.starts) do
		least = math.max(least, smallest / start[side])
		most = math.min(most, biggest / start[side])
	end
	pull.least[side], pull.most[side] = math.min(least, 1), math.max(most, 1)
end

-- one that touches the edge already has nowhere to go
local function RoomLeft(distance)
	return math.max(distance - Pixel.PixelSize(1), 0)
end

local function StartPull(handle, window, way, split)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	local rows = DamageMeter.Rows(window)
	local edges = DamageMeter.Edges(rows)
	local x, y = GetCursorPosition()
	rows[1][1].frame:SetClampedToScreen(false)
	pull = {
		handle = handle,
		Apply = split and PullSplit or PullEdge,
		split = split,
		rows = rows,
		x = way.x,
		y = way.y,
		left = edges.left,
		top = edges.top,
		width = edges.right - edges.left,
		height = edges.top - edges.bottom,
		roomAcross = RoomLeft(way.x < 0 and edges.left or UIParent:GetWidth() - edges.right),
		roomDown = RoomLeft(way.y < 0 and UIParent:GetHeight() - edges.top or edges.bottom),
		scale = window.frame:GetEffectiveScale(),
		cursorX = x,
		cursorY = y,
		lastX = x,
		lastY = y,
		lastMove = 0,
		starts = {},
		least = {},
		most = {},
	}
	for _, member in ipairs(DamageMeter.Flat(rows)) do
		local width, height = member:Size()
		pull.starts[member] = { width = width, height = height }
	end
	FindLimits('width')
	FindLimits('height')
	handle:SetScript('OnUpdate', FollowCursor)
end

local function StopPull(handle)
	if not pull or pull.handle ~= handle then return end
	handle:SetScript('OnUpdate', nil)
	DamageMeter.DropOldGaps(pull.rows)
	pull = nil
	DamageMeter.Refresh()
	BUI.NotifyModuleChange('damageMeterLook')
end

local function LetPull(handle, window, Start)
	handle:SetScript('OnMouseDown', function(_, button)
		if button == 'LeftButton' then Start() end
	end)
	handle:SetScript('OnMouseUp', StopPull)
	handle:SetScript('OnHide', StopPull)
	window:WatchMouse(handle)
end

function Window:BuildGrip()
	local grip = CreateFrame('Button', nil, self.frame)
	grip:SetSize(GRIP_SIZE, GRIP_SIZE)
	grip:SetPoint('BOTTOMRIGHT', -2, 2)
	-- the rows go all the way down, and the bars run through the corner
	grip:SetFrameLevel(self.frame:GetFrameLevel() + 11)
	self.grip = grip

	local dots = grip:CreateTexture(nil, 'OVERLAY')
	dots:SetAllPoints()
	dots:SetTexture(BUILib.GetLibMedia('grabber'))
	dots:SetVertexColor(unpack(GRIP_COLOR))
	grip:SetScript('OnEnter', function() dots:SetVertexColor(1, 1, 1) end)
	grip:SetScript('OnLeave', function() dots:SetVertexColor(unpack(GRIP_COLOR)) end)
	LetPull(grip, self, function() StartPull(grip, self, CORNER) end)
end

function Window:BuildEdgeBar(side)
	local bar = CreateFrame('Button', nil, self.frame)
	bar:SetFrameLevel(self.frame:GetFrameLevel() + 10)
	bar.line = bar:CreateTexture(nil, 'OVERLAY')
	bar.line:SetColorTexture(unpack(BAR.color))
	bar:SetScript('OnEnter', function() bar.line:SetColorTexture(unpack(BAR.hover)) end)
	bar:SetScript('OnLeave', function() bar.line:SetColorTexture(unpack(BAR.color)) end)
	LetPull(bar, self, function() StartPull(bar, self, side, bar.split) end)

	local start, finish = 'LEFT', 'RIGHT'
	if side.x ~= 0 then
		start, finish = 'TOP', 'BOTTOM'
		bar:SetWidth(BAR.room)
		bar.line:SetWidth(BAR.line)
	else
		bar:SetHeight(BAR.room)
		bar.line:SetHeight(BAR.line)
	end
	bar:SetPoint(start, self.frame, side.from)
	bar:SetPoint(finish, self.frame, side.to)
	bar.line:SetPoint(start)
	bar.line:SetPoint(finish)
	return bar
end

function Window:BuildBars()
	self.bars = {}
	for name, side in pairs(SIDES) do self.bars[name] = self:BuildEdgeBar(side) end
end

-- two linked ones share the bar between them, and it belongs to the first.
-- between two rows it moves the whole row
function Window:ShowBars(rows, number, slot)
	local row = rows[number]
	local beside, below = row[slot + 1], rows[number + 1]
	local bars = self.bars
	bars.right.split = beside and { side = 'width', first = { self }, second = { beside } } or nil
	bars.bottom.split = below and { side = 'height', first = row, second = below } or nil
	bars.right:Show()
	bars.bottom:Show()
	bars.left:SetShown(slot == 1)
	bars.top:SetShown(number == 1)
end

function Window:HideBars()
	for _, bar in pairs(self.bars) do bar:Hide() end
end
