local _, BUI = ...

local EditMode = BUI.EditMode

-- a few pixels on top of each other don't count
local SLACK = 3
-- this much of the smaller one has to be under the other before they're a pile. a corner over an edge is not
local COVERED = 0.25
local FAR = { step = 4, most = 700, room = 4 }
-- up and down go first
local DIRECTIONS = { { 0, 1 }, { 0, -1 }, { -1, 0 }, { 1, 0 } }

local function Overlaps(first, x, y, second, room)
	return x < second.left + second.width + room and second.left < x + first.width + room
		and y < second.bottom + second.height + room and second.bottom < y + first.height + room
end

function EditMode.DoOverlap(first, second)
	return Overlaps(first, first.left, first.bottom, second, -SLACK)
end

-- room is how far apart they can be
function EditMode.AreNear(first, second, room)
	return Overlaps(first, first.left, first.bottom, second, room)
end

function EditMode.AreStacked(first, second)
	local across = math.min(first.left + first.width, second.left + second.width) - math.max(first.left, second.left)
	local up = math.min(first.bottom + first.height, second.bottom + second.height) - math.max(first.bottom, second.bottom)
	if across <= 0 or up <= 0 then return false end
	return across * up >= COVERED * math.min(first.width * first.height, second.width * second.height)
end

local function IsFree(rect, x, y, others)
	for _, other in ipairs(others) do
		if Overlaps(rect, x, y, other, FAR.room) then return false end
	end
	return true
end

-- how far they can all go each way before the first one is off the screen
local function RoomFor(things)
	local screenWidth, screenHeight = UIParent:GetSize()
	local room = { left = math.huge, right = math.huge, down = math.huge, up = math.huge }
	for _, thing in ipairs(things) do
		local box = EditMode.BoxOf(thing)
		if box then
			room.left, room.right = math.min(room.left, box.left), math.min(room.right, screenWidth - box.left - box.width)
			room.down, room.up = math.min(room.down, box.bottom), math.min(room.up, screenHeight - box.bottom - box.height)
		end
	end
	return room
end

-- how far it is to the closest spot where it touches nothing
local function WayOut(rect, others, room)
	for far = FAR.step, FAR.most, FAR.step do
		for _, direction in ipairs(DIRECTIONS) do
			local x, y = direction[1] * far, direction[2] * far
			local isOnScreen = x >= -room.left and x <= room.right and y >= -room.down and y <= room.up
			if isOnScreen and IsFree(rect, rect.left + x, rect.bottom + y, others) then return x, y end
		end
	end
	return 0, 0
end

-- the ones that hang on it come along, so those can't be in the way. they do stay on the screen
function EditMode.GetOutOfTheWay(thing)
	local others = {}
	for _, box in ipairs(EditMode.BoxesAround(thing)) do
		if EditMode.IsInFight(box.thing) then table.insert(others, box) end
	end
	local all = EditMode.WithFollowers({ thing })
	thing:MoveBy(WayOut(EditMode.BoxOf(thing), others, RoomFor(all)))
	EditMode.BringAlong({ unpack(all, 2) }, false)
	EditMode.FollowBoxes(all)
end
