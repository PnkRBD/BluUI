local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel

local MOST_SIZES = 3

-- what it hangs on is in the small bar already
local across, down
local sizeRows = {}

local function Change(Run)
	EditMode.Change(EditMode.selected, Run)
end

local function WriteNumber(isSideways, value)
	local thing = EditMode.selected
	local x, y = thing:Numbers()
	Change(function()
		if isSideways then thing:SetNumbers(value, y) else thing:SetNumbers(x, value) end
	end)
end

-- a matched one shows what it really is, not what it would be on its own
local function ReadShown(size)
	local thing = EditMode.selected
	if size.axis ~= 'text' and size.axis ~= 'both' and thing:Matches(size.axis) then
		local _, _, width, height = thing:Rect()
		return size.axis == 'width' and width or height
	end
	return thing:ReadSize(size)
end

local function SizeRow(window, index)
	local row
	row = Panel.StepperRow(window, '', function() return ReadShown(row.size) end, function(value)
		Change(function() EditMode.selected:WriteSize(row.size, value) end)
	end)
	sizeRows[index] = row
end

local function Build(window)
	across = Panel.StepperRow(window, 'Horizontal', function() return (EditMode.selected:Numbers()) end, function(value)
		WriteNumber(true, value)
	end)
	down = Panel.StepperRow(window, 'Vertical', function() return (select(2, EditMode.selected:Numbers())) end, function(value)
		WriteNumber(false, value)
	end)
	for index = 1, MOST_SIZES do SizeRow(window, index) end
end

local function IsMatched(thing, size)
	if size.axis == 'both' then return thing:Matches('width') or thing:Matches('height') end
	return thing:Matches(size.axis)
end

function EditMode.HidePlaceRows()
	across:Hide()
	down:Hide()
	BUI.Tools.PoolHideFrom(sizeRows, 1)
end

function EditMode.PlaceRows(window, thing)
	if not across then Build(window) end
	local rows = { across, down }
	for _, row in ipairs(rows) do Panel.SetRowOn(row, thing:Rect() ~= nil) end
	for index, size in ipairs(thing.sizes) do
		local row = sizeRows[index]
		row.size = size
		row.label:SetText(size.label)
		Panel.SetRowOn(row, not IsMatched(thing, size))
		table.insert(rows, row)
	end
	return rows
end
