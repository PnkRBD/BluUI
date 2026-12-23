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
	width = { 200, 600 },
	height = { 100, 620 },
}

-- what's being pulled right now
local pull

local function SetSize(window, width, height)
	local choice, limits = window:Choice(), DamageMeter.LIMITS
	local rowsBefore = window:VisibleRows()
	choice.width = math.clamp(width, limits.width[1], limits.width[2])
	choice.height = math.clamp(height, limits.height[1], limits.height[2])
	window:Resize()
	if window:VisibleRows() ~= rowsBefore then window:Draw() end
end

-- left and top grow away from the corner they're pinned by, so that one has to move along
local function MoveCorner()
	local wider, taller = 0, 0
	for index, window in ipairs(pull.block) do
		local choice, start = window:Choice(), pull.starts[index]
		if index == 1 or pull.across then wider = wider + choice.width - start.width end
		if index == 1 or not pull.across then taller = taller + choice.height - start.height end
	end
	local first = pull.block[1]
	local spot = first:Choice()
	if pull.x < 0 then spot.left = pull.left - wider end
	if pull.y < 0 then spot.top = pull.top + taller end
	Widget.PlaceOnPixels(first.frame, spot.left, spot.top)
end

-- linked ones share what you add, by how big they already are. whole pixels, or the text jiggles
local function PullEdge(right, down)
	-- it stops at the edge of the screen
	local across = pull.across
	local wider, taller = Pixel.Snap(math.min(right * pull.x, pull.roomAcross)), Pixel.Snap(math.min(down * pull.y, pull.roomDown))
	local left = across and wider or taller
	for index, window in ipairs(pull.block) do
		local start = pull.starts[index]
		local share = across and wider * start.width / pull.width or taller * start.height / pull.height
		-- the last one takes what's left, rounding each on its own adds up to a pixel too many
		share = index == #pull.block and left or Pixel.Snap(share)
		left = left - share
		SetSize(window, start.width + (across and share or wider), start.height + (across and taller or share))
	end
	if pull.x < 0 or pull.y < 0 then MoveCorner() end
end

-- one gets what the other gives up
local function PullSplit(right, down)
	local first, second = unpack(pull.starts)
	local across = pull.across
	local side = across and 'width' or 'height'
	local smallest, biggest = unpack(DamageMeter.LIMITS[side])
	local least = math.max(smallest - first[side], second[side] - biggest)
	local most = math.min(biggest - first[side], second[side] - smallest)
	local move = Pixel.Snap(math.clamp((across and right or down) * pull.ratio, least, most))
	local moveRight, moveDown = across and move or 0, across and 0 or move
	SetSize(pull.block[1], first.width + moveRight, first.height + moveDown)
	SetSize(pull.block[2], second.width - moveRight, second.height - moveDown)
	if pull.block[1].fitted then DamageMeter.Place() end
end

local function FollowCursor()
	local x, y = GetCursorPosition()
	if x == pull.lastX and y == pull.lastY then return end
	pull.lastX, pull.lastY = x, y
	pull.Apply((x - pull.cursorX) / pull.scale, (pull.cursorY - y) / pull.scale)
end

local function StartPull(handle, block, across, Apply, way)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	local first, last = block[1].frame, block[#block].frame
	local x, y = GetCursorPosition()
	first:SetClampedToScreen(false)
	pull = {
		handle = handle,
		Apply = Apply,
		block = block,
		across = across,
		x = way.x,
		y = way.y,
		left = first:GetLeft(),
		top = first:GetTop(),
		roomAcross = way.x < 0 and first:GetLeft() or UIParent:GetWidth() - last:GetRight(),
		roomDown = way.y < 0 and UIParent:GetHeight() - first:GetTop() or last:GetBottom(),
		scale = last:GetEffectiveScale(),
		cursorX = x,
		cursorY = y,
		lastX = x,
		lastY = y,
		starts = {},
		width = 0,
		height = 0,
	}
	local shown = 0
	for index, member in ipairs(block) do
		local choice = member:Choice()
		local width, height = member:Size()
		shown = shown + (across and width or height)
		pull.starts[index] = { width = choice.width, height = choice.height }
		pull.width = pull.width + choice.width
		pull.height = pull.height + choice.height
	end
	-- following the chat, what's on screen isn't your own size
	pull.ratio = (across and pull.width or pull.height) / shown
	handle:SetScript('OnUpdate', FollowCursor)
end

local function StopPull(handle)
	if not pull or pull.handle ~= handle then return end
	handle:SetScript('OnUpdate', nil)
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
	LetPull(grip, self, function()
		local block, across = DamageMeter.Block(self)
		StartPull(grip, block, across, PullEdge, CORNER)
	end)
end

function Window:StartBar(bar, side)
	if bar.neighbor then
		StartPull(bar, { self, bar.neighbor }, side.x ~= 0, PullSplit, side)
	else
		local block, across = DamageMeter.Block(self)
		StartPull(bar, block, across, PullEdge, side)
	end
end

function Window:BuildEdgeBar(side)
	local bar = CreateFrame('Button', nil, self.frame)
	bar:SetFrameLevel(self.frame:GetFrameLevel() + 10)
	bar.line = bar:CreateTexture(nil, 'OVERLAY')
	bar.line:SetColorTexture(unpack(BAR.color))
	bar:SetScript('OnEnter', function() bar.line:SetColorTexture(unpack(BAR.hover)) end)
	bar:SetScript('OnLeave', function() bar.line:SetColorTexture(unpack(BAR.color)) end)
	LetPull(bar, self, function() self:StartBar(bar, side) end)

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

-- two linked ones share the bar between them, and it belongs to the first
function Window:ShowBars(previous, neighbor, across)
	local onlyShared = self.fitted ~= nil
	local shared, hidden = across and 'right' or 'bottom', across and 'left' or 'top'
	for name, bar in pairs(self.bars) do
		bar.neighbor = name == shared and neighbor or nil
		if onlyShared then
			bar:SetShown(bar.neighbor ~= nil)
		else
			bar:SetShown(not (previous and name == hidden))
		end
	end
end

function Window:HideBars()
	for _, bar in pairs(self.bars) do bar:Hide() end
end
