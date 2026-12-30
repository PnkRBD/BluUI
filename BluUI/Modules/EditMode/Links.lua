local _, BUI = ...

local EditMode = BUI.EditMode

-- a line runs right through both, so not on the one you change the looks of
local function IsInTheWay(thing, parent)
	return EditMode.isTuning and (EditMode.selected == thing or EditMode.selected == parent)
end

local function DrawFrom(box, x, y)
	local fromX, fromY = box:NameMiddle()
	EditMode.Dash(fromX, fromY, x, y)
	EditMode.MarkCrossed(fromX, fromY, x, y)
end

-- from name to name, two that touch would have no line at all
local function DrawLink(thing)
	local box = EditMode.BoxOf(thing)
	local parent = box and thing:Parent()
	local parentBox = parent and EditMode.BoxOf(parent)
	if not parentBox or IsInTheWay(thing, parent) then return end

	DrawFrom(box, parentBox:NameMiddle())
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

-- to the marker on your mouse, or to the spot it goes to
function EditMode.ShowPull(x, y, hasMarker)
	EditMode.StartDashes()
	if x then DrawFrom(EditMode.BoxOf(EditMode.selected), x, y) end
	EditMode.EndDashes()
	EditMode.LiftNames()
	EditMode.ShowMarker(hasMarker and x or nil, y)
end
