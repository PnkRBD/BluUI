local _, BUI = ...

local EditMode = BUI.EditMode
local Pixel = BUI.Pixel

local REACH = 10
-- what's further away than this doesn't pull
local NEAR = 300

-- the side you're pulling, or all of it when you move it. 0 is left or bottom, 1 is right or top
local SIDE_PARTS = { [-1] = { 0 }, [0] = {}, [1] = { 1 } }
local ALL_PARTS = { 0, 0.5, 1 }

-- the closest one wins, one of these for sideways and one for up and down
local across, down = {}, {}

local function Start(snap, direction)
	snap.distance, snap.guide = nil, nil
	snap.parts = direction and SIDE_PARTS[direction] or ALL_PARTS
end

local function Consider(snap, edge, target, guide)
	local distance = target - edge
	if math.abs(distance) > REACH then return end
	if snap.distance and math.abs(distance) >= math.abs(snap.distance) then return end
	snap.distance, snap.guide = distance, guide or target
end

-- left on left, middle on middle, right on right
local function ConsiderEdges(snap, start, size, otherStart, otherSize)
	for _, part in ipairs(snap.parts) do Consider(snap, start + size * part, otherStart + otherSize * part) end
end

local function ConsiderGap(snap, start, size, otherStart, otherSize, gap)
	for _, part in ipairs(snap.parts) do
		if part == 0 then Consider(snap, start, otherStart + otherSize + gap, otherStart + otherSize) end
		if part == 1 then Consider(snap, start + size, otherStart - gap, otherStart) end
	end
end

local function RoomBetween(start, size, otherStart, otherSize)
	return math.max(otherStart - start - size, start - otherStart - otherSize)
end

local function ConsiderThing(box, gap, rect)
	local roomAcross = RoomBetween(rect.left, rect.width, box.left, box.width)
	local roomDown = RoomBetween(rect.bottom, rect.height, box.bottom, box.height)
	if math.max(roomAcross, roomDown) > NEAR then return end

	ConsiderEdges(across, rect.left, rect.width, box.left, box.width)
	ConsiderEdges(down, rect.bottom, rect.height, box.bottom, box.height)
	-- side by side only makes sense next to each other
	if roomDown <= REACH then ConsiderGap(across, rect.left, rect.width, box.left, box.width, gap) end
	if roomAcross <= REACH then ConsiderGap(down, rect.bottom, rect.height, box.bottom, box.height, gap) end
end

-- the lines go out from the middle. a piece next to it goes first
local function ConsiderGrid(snap, start, size, screen)
	if snap.distance then return end
	local step, middle = BUI.GetDB().editMode.gridSize, screen / 2
	for _, part in ipairs(snap.parts) do
		local edge = start + size * part
		if part ~= 0.5 then Consider(snap, edge, middle + math.round((edge - middle) / step) * step) end
	end
end

-- how far to push it, and where the lines go. the directions are only there while you size it
function EditMode.Snap(boxes, rect, directionAcross, directionUp)
	Start(across, directionAcross)
	Start(down, directionUp)
	local screenWidth, screenHeight = UIParent:GetSize()
	ConsiderEdges(across, rect.left, rect.width, 0, screenWidth)
	ConsiderEdges(down, rect.bottom, rect.height, 0, screenHeight)

	local settings = BUI.GetDB().editMode
	local gap = settings.gap > 0 and Pixel.PixelSize(settings.gap) or 0
	for _, box in ipairs(boxes) do ConsiderThing(box, gap, rect) end
	if settings.grid then
		ConsiderGrid(across, rect.left, rect.width, screenWidth)
		ConsiderGrid(down, rect.bottom, rect.height, screenHeight)
	end
	return across.distance or 0, down.distance or 0, across.guide, down.guide
end
