local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel

local MOST_SIZES = 3
local FROM = {
	TOPLEFT = 'top left', TOP = 'top', TOPRIGHT = 'top right', LEFT = 'left', CENTER = 'middle', RIGHT = 'right',
	BOTTOMLEFT = 'bottom left', BOTTOM = 'bottom', BOTTOMRIGHT = 'bottom right',
}

local from, center, across, down
local sizeRows = {}

local function WriteNumber(isSideways, value)
	local x, y = EditMode.selected:Numbers()
	EditMode.Change(EditMode.selected, function(thing)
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
		EditMode.Change(EditMode.selected, function(thing) thing:WriteSize(row.size, value) end)
	end)
	sizeRows[index] = row
end

-- the two numbers are a distance, people read them as a spot on the screen
local function CountsFrom(thing)
	local parent, side = thing:Parent()
	if not parent then return 'From the screen' end
	return ('From the %s of %s'):format(FROM[(BUI.Anchor.ResolveAnchorPoint(side))], parent.name)
end

local function Build(window)
	from = Panel.Heading(window, '')
	from.text:SetPoint('BOTTOMRIGHT', -Panel.INSET, 4)
	from.text:SetJustifyH('LEFT')
	from.text:SetWordWrap(false)
	center = Panel.SwitchRow(window, function() return EditMode.selected:StaysCentered() end, function(isOn)
		EditMode.Change(EditMode.selected, function(thing) thing:SetCentered(isOn) end)
	end)
	center.label:SetText('Center horizontally')
	across = Panel.StepperRow(window, 'Horizontal offset', function() return (EditMode.selected:Numbers()) end, function(value)
		WriteNumber(true, value)
	end)
	down = Panel.StepperRow(window, 'Vertical offset', function() return (select(2, EditMode.selected:Numbers())) end, function(value)
		WriteNumber(false, value)
	end)
	for index = 1, MOST_SIZES do SizeRow(window, index) end
end

local function IsMatched(thing, size)
	if size.axis == 'both' then return thing:Matches('width') or thing:Matches('height') end
	return thing:Matches(size.axis)
end

function EditMode.HidePlaceRows()
	from:Hide()
	center:Hide()
	across:Hide()
	down:Hide()
	BUI.Tools.PoolHideFrom(sizeRows, 1)
end

function EditMode.PlaceRows(window, thing)
	if not across then Build(window) end
	local hasPlace = thing:Rect() ~= nil
	local rows = { from }
	from.text:SetText(CountsFrom(thing))
	if thing:CanCenter() then table.insert(rows, center) end
	table.insert(rows, across)
	table.insert(rows, down)
	-- in the middle there's nothing to set sideways
	Panel.SetRowOn(across, hasPlace and not thing:StaysCentered())
	Panel.SetRowOn(down, hasPlace)
	for index, size in ipairs(thing.sizes) do
		local row = sizeRows[index]
		row.size = size
		row.label:SetText(size.label)
		Panel.SetRowOn(row, not IsMatched(thing, size))
		table.insert(rows, row)
	end
	return rows
end
