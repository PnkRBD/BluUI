local _, BUI = ...

local EditMode = BUI.EditMode
local Widget = BUI.BUILibClient.Widget

local LEVEL = 1500
local RIM, WHITE = { 0.07, 0.07, 0.07 }, { 1, 1, 1 }
-- reach is how far around it you can still grab it. slim ones have no room for corners
local GRIP = { size = 6, rim = 1, out = 4, reach = 6, slim = 16 }
-- the spot it links to, you can't miss that one
local LINK = { size = 12, rim = 1, color = { 1, 0.176, 0.608 } }
-- room is what it leaves free for the boxes
local PIN = { size = 24, room = 10, reach = 4 }

-- which way each box pulls, sideways and up
local GRIPS = {
	left = { -1, 0 }, right = { 1, 0 }, top = { 0, 1 }, bottom = { 0, -1 },
	topleft = { -1, 1 }, topright = { 1, 1 }, bottomleft = { -1, -1 }, bottomright = { 1, -1 },
}
EditMode.GRIPS = GRIPS

-- the pin goes on the side away from what it hangs on, that's the top unless it says so here
local PIN_SIDES = { BOTTOM = 'bottom', BOTTOMLEFT = 'bottom', BOTTOMRIGHT = 'bottom', LEFT = 'left', RIGHT = 'right' }
local SPARE_SIDES = { 'top', 'bottom', 'left', 'right' }

local grips, spots = {}, {}
local holder, pin, linkSpot

local function NewHandle(kind, size, reach)
	local handle = CreateFrame('Frame', nil, holder)
	handle:SetSize(size, size)
	handle:SetHitRectInsets(-reach, -reach, -reach, -reach)
	handle:EnableMouse(true)
	handle:SetScript('OnMouseDown', function(_, button)
		if button == 'LeftButton' then EditMode.Press(kind, handle.side) end
	end)
	return handle
end

-- out is how far it goes past the edge
local function Fill(frame, layer, out, color)
	local fill = frame:CreateTexture(nil, layer)
	fill:SetPoint('TOPLEFT', -out, out)
	fill:SetPoint('BOTTOMRIGHT', out, -out)
	fill:SetColorTexture(unpack(color))
end

-- small and white with a dark rim
local function DrawSquare(frame)
	Fill(frame, 'BACKGROUND', GRIP.rim, RIM)
	Fill(frame, 'ARTWORK', 0, WHITE)
end

local function NewGrip(side)
	local grip = NewHandle('stretch', GRIP.size, GRIP.reach)
	grip.side = side
	DrawSquare(grip)
	return grip
end

local function NewSpot(size)
	local spot = CreateFrame('Frame', nil, EditMode.cover)
	-- the line runs into it
	spot:SetFrameLevel(EditMode.LINES_LEVEL + 2)
	spot:SetSize(size, size)
	spot:Hide()
	return spot
end

local function NewSmallSpot()
	local spot = NewSpot(GRIP.size)
	DrawSquare(spot)
	return spot
end

local function NewLinkSpot()
	local spot = NewSpot(LINK.size)
	Fill(spot, 'BACKGROUND', LINK.rim * 2, RIM)
	Fill(spot, 'BORDER', LINK.rim, WHITE)
	Fill(spot, 'ARTWORK', 0, LINK.color)
	return spot
end

function EditMode.BuildHandles()
	holder = CreateFrame('Frame', nil, EditMode.cover)
	holder:SetAllPoints()
	holder:SetFrameLevel(LEVEL)
	for side in pairs(GRIPS) do grips[side] = NewGrip(side) end
	-- none in the middle, that one would sit right on the name
	for _, side in ipairs(EditMode.SIDES.outside) do
		if side.value ~= 'CENTER' then spots[side.value] = NewSmallSpot() end
	end
	linkSpot = NewLinkSpot()
	pin = NewHandle('pull', PIN.size, PIN.reach)
	-- its tip is at the bottom of the picture
	Widget.SharpIcon(pin, 'pin'):SetPoint('BOTTOM')
end

-- text and icons only have the one size, so any of them will do
local function CanPull(box, across, up)
	local thing = box.thing
	if #thing.sizes == 0 then return false end
	if across ~= 0 and up ~= 0 and math.min(box.width, box.height) < GRIP.slim then return false end
	if not thing:IsFree() then return true end
	return (across == 0 or thing:SizeFor('width') ~= nil) and (up == 0 or thing:SizeFor('height') ~= nil)
end

-- from the middle of the box
local function PinSpot(box, side)
	local across, up = unpack(GRIPS[side])
	local out = (#box.thing.sizes > 0 and PIN.room or 0) + PIN.size / 2
	return across * (box.width / 2 + out), up * (box.height / 2 + out)
end

local function IsOnScreen(box, side)
	local x, y = PinSpot(box, side)
	x, y = x + box.left + box.width / 2, y + box.bottom + box.height / 2
	local screenWidth, screenHeight = UIParent:GetSize()
	return x > PIN.size / 2 and x < screenWidth - PIN.size / 2 and y > PIN.size / 2 and y < screenHeight - PIN.size / 2
end

local function PinSide(box)
	local _, hangs = box.thing:Parent()
	local wanted = PIN_SIDES[hangs] or 'top'
	if IsOnScreen(box, wanted) then return wanted end
	for _, side in ipairs(SPARE_SIDES) do
		if IsOnScreen(box, side) then return side end
	end
	return wanted
end

function EditMode.RefreshHandles()
	local box = EditMode.selected and EditMode.BoxOf(EditMode.selected)
	holder:SetShown(box ~= nil)
	if not box then return end

	for side, grip in pairs(grips) do
		local across, up = unpack(GRIPS[side])
		grip:SetPoint('CENTER', box, 'CENTER', across * (box.width / 2 + GRIP.out), up * (box.height / 2 + GRIP.out))
		grip:SetShown(CanPull(box, across, up))
	end
	-- it's on your mouse then
	pin:SetShown(not EditMode.IsPulling())
	pin.side = PinSide(box)
	pin:SetPoint('CENTER', box, 'CENTER', PinSpot(box, pin.side))
end

local function PutSpot(spot, side, box)
	spot:SetPoint('CENTER', EditMode.stage, 'BOTTOMLEFT', EditMode.PointOn(side, EditMode.SpotsAround(box)))
end

-- where it can go on the one you're over, the pink one is where it goes
function EditMode.ShowSpots(box, picked)
	linkSpot:SetShown(box ~= nil)
	for side, spot in pairs(spots) do spot:SetShown(box ~= nil and side ~= picked) end
	if not box then return end

	PutSpot(linkSpot, picked, box)
	for side, spot in pairs(spots) do PutSpot(spot, side, box) end
end
