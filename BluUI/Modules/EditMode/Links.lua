local _, BUI = ...

local EditMode = BUI.EditMode

-- the dot on what a piece hangs on, and the bigger one two that touch share. least is the room a line needs
local DOT = { size = 6, seam = 8 }
local LEAST = 4

local function Middle(box)
	return box.left + box.width / 2, box.bottom + box.height / 2
end

-- where a line from its middle to somewhere else comes out of the box
local function Leaves(box, toX, toY)
	local x, y = Middle(box)
	local across, up = toX - x, toY - y
	local sideways = across ~= 0 and box.width / 2 / math.abs(across) or math.huge
	local upright = up ~= 0 and box.height / 2 / math.abs(up) or math.huge
	local reach = math.min(sideways, upright)
	return x + across * reach, y + up * reach
end

-- from edge to edge on the line between the two middles. nothing when they touch or sit on each other
local function Between(box, parentBox)
	local x, y = Middle(box)
	local onX, onY = Middle(parentBox)
	local length = math.sqrt((onX - x) ^ 2 + (onY - y) ^ 2)
	if length == 0 then return nil end

	local fromX, fromY = Leaves(box, onX, onY)
	local toX, toY = Leaves(parentBox, x, y)
	local room = ((toX - fromX) * (onX - x) + (toY - fromY) * (onY - y)) / length
	if room < LEAST then return nil end
	return fromX, fromY, toX, toY
end

-- the middle of what the two have in common, for two that touch that's the edge they share
local function Seam(box, parentBox)
	local left, right = math.max(box.left, parentBox.left), math.min(box.left + box.width, parentBox.left + parentBox.width)
	local bottom, top = math.max(box.bottom, parentBox.bottom), math.min(box.bottom + box.height, parentBox.bottom + parentBox.height)
	return (left + right) / 2, (bottom + top) / 2
end

-- only between the two boxes, with a dot on the one it hangs on
local function DrawLink(thing)
	local box = EditMode.BoxOf(thing)
	local parent = box and thing:Parent()
	local parentBox = parent and EditMode.BoxOf(parent)
	if not parentBox then return end

	local fromX, fromY, toX, toY = Between(box, parentBox)
	if not fromX then
		local x, y = Seam(box, parentBox)
		return EditMode.Dot(x, y, DOT.seam)
	end
	EditMode.Dash(fromX, fromY, toX, toY)
	EditMode.Dot(toX, toY, DOT.size)
	EditMode.MarkCrossed(fromX, fromY, toX, toY)
end

-- the one you picked, or all of them
local function DrawLinks()
	if BUI.GetDB().editMode.anchors then
		for _, thing in ipairs(EditMode.things) do DrawLink(thing) end
	elseif EditMode.selected then
		DrawLink(EditMode.selected)
	end
end

-- a marker you're pulling has a line of its own
function EditMode.RefreshLinks()
	if EditMode.IsPulling() then return end
	EditMode.StartDashes()
	DrawLinks()
	EditMode.EndDashes()
	EditMode.LiftNames()
end

-- to the marker on your mouse, or to the spot it goes to. from the name, there's no other box yet
function EditMode.ShowPull(x, y, hasMarker)
	EditMode.StartDashes()
	if x then
		local fromX, fromY = EditMode.BoxOf(EditMode.selected):NameMiddle()
		EditMode.Dash(fromX, fromY, x, y)
		EditMode.MarkCrossed(fromX, fromY, x, y)
	end
	EditMode.EndDashes()
	EditMode.LiftNames()
	EditMode.ShowMarker(hasMarker and x or nil, y)
end
