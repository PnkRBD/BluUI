local _, BUI = ...

local EditMode = BUI.EditMode

local SLOP = 3
-- apart is for flat ones, or their spots sit on top of each other. the middle only right on it
local SPOT = { apart = 26, reach = 30, middle = 18 }

local press
-- where the mouse has the piece, before anything pulls at it
local dragged = {}

local function Cursor()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	return x / scale, y / scale
end

function EditMode.IsPressing()
	return press ~= nil and press.hasMoved
end

function EditMode.IsStretching()
	return EditMode.IsPressing() and press.kind == 'stretch'
end

function EditMode.IsPulling()
	return EditMode.IsPressing() and press.kind == 'pull'
end

function EditMode.IsAiming()
	return press ~= nil and press.isAiming == true
end

-- kind is move, stretch or pull. side is the box you pull
function EditMode.Press(kind, side)
	-- one that's still sliding would jump to where it was going
	EditMode.FinishSlide()
	local thing = EditMode.selected
	local left, bottom, width, height = thing:Rect()
	if not left then return end
	local x, y = Cursor()
	press = { kind = kind, side = side, thing = thing, x = x, y = y, left = left, bottom = bottom, width = width, height = height }
end

local function StartMoving()
	press.thing:StartWhereShown()
	press.numberX, press.numberY = press.thing:Numbers()
	press.scale = press.thing:NumberScale()
end

-- whole numbers, unless that would pull it off the line it snapped to
local function Settled(value, isSnapped)
	if isSnapped then return math.round(value * 10) / 10 end
	return math.round(value)
end

-- shift goes wherever you want
local function IsSnapping()
	return BUI.GetDB().editMode.snap and not IsShiftKeyDown()
end

local function Move(offsetX, offsetY)
	local left, bottom = press.left + offsetX, press.bottom + offsetY
	local snapX, snapY, guideX, guideY = 0, 0, nil, nil
	if IsSnapping() then
		dragged.left, dragged.bottom, dragged.width, dragged.height = left, bottom, press.width, press.height
		snapX, snapY, guideX, guideY = EditMode.Snap(press.others, dragged)
	end
	left = EditMode.FitOnScreen(left + snapX, press.width, UIParent:GetWidth())
	bottom = EditMode.FitOnScreen(bottom + snapY, press.height, UIParent:GetHeight())
	EditMode.ShowGuides(guideX, guideY)

	local x = press.numberX + (left - press.left) / press.scale
	local y = press.numberY + (bottom - press.bottom) / press.scale
	press.thing:SetNumbers(Settled(x, guideX ~= nil), Settled(y, guideY ~= nil))
	EditMode.BringAlong(press.followers, false)
end

-- a little wobble sideways doesn't count
local function CenterAgain()
	if not press.wasCentered then return end
	if math.abs((press.thing:Numbers())) < 1 then press.thing:SetCentered(true) end
end

-- it only lands there. pulling the marker is what hangs it on something
local function StopDragging()
	EditMode.ShowGuides(nil, nil)
	CenterAgain()
	press.thing:Apply()
end

-- icons get taller when you make them wider, that goes away from the point they hang by
local function GrowShares(side)
	if not side then return 0.5, 0.5 end
	local _, point = BUI.Anchor.ResolveAnchorPoint(side)
	local left = point:find('RIGHT') and 1 or point:find('LEFT') and 0 or 0.5
	local down = point:find('TOP') and 1 or point:find('BOTTOM') and 0 or 0.5
	return left, down
end

local function StartStretching()
	local thing = press.thing
	press.across, press.up = unpack(EditMode.GRIPS[press.side])
	local isFree = thing:IsFree()
	press.isWide, press.isTall = isFree and press.across ~= 0, isFree and press.up ~= 0
	press.both = not isFree and thing.sizes[1] or nil

	-- you're giving it a size of its own now
	if press.isWide or press.both then thing:FreeSize('width') end
	if press.isTall or press.both then thing:FreeSize('height') end
	press.bothStart = press.both and thing:ReadSize(press.both)

	local _, side = thing:Parent()
	press.growsLeft, press.growsDown = GrowShares(side)
end

-- how much of it goes to the left or down
local function ShareOf(direction, along, isBothSides)
	if direction == 0 then return along end
	if isBothSides then return 0.5 end
	return direction < 0 and 1 or 0
end

-- only the side you pull moves
local function HoldOtherSide(isBothSides)
	local thing = press.thing
	-- a new size starts over from the spot it had before it hung there
	if thing:IsLinked() then thing:FollowLink() end
	local left, bottom, width, height = thing:Rect()
	local wantedLeft = press.left - (width - press.width) * ShareOf(press.across, press.growsLeft, isBothSides)
	local wantedBottom = press.bottom - (height - press.height) * ShareOf(press.up, press.growsDown, isBothSides)
	thing:MoveBy(wantedLeft - left, wantedBottom - bottom)
end

-- only the side you pull, and only when it has a width or height of its own
local function SnapSide(offsetX, offsetY)
	if not IsSnapping() then
		EditMode.ShowGuides(nil, nil)
		return offsetX, offsetY
	end
	local across, up = press.isWide and press.across or 0, press.isTall and press.up or 0
	dragged.left, dragged.bottom = press.left + (across < 0 and offsetX or 0), press.bottom + (up < 0 and offsetY or 0)
	dragged.width, dragged.height = press.width + offsetX * across, press.height + offsetY * up
	local snapX, snapY, guideX, guideY = EditMode.Snap(press.others, dragged, across, up)
	EditMode.ShowGuides(guideX, guideY)
	return offsetX + snapX, offsetY + snapY
end

local function Stretch(offsetX, offsetY)
	offsetX, offsetY = SnapSide(offsetX, offsetY)
	local thing = press.thing
	local isBothSides = IsShiftKeyDown()
	local speed = isBothSides and 2 or 1
	local width = press.width + offsetX * press.across * speed
	local height = press.height + offsetY * press.up * speed
	local hasChanged = false
	if press.isWide then hasChanged = thing:FitAxis('width', width) end
	if press.isTall then hasChanged = thing:FitAxis('height', height) or hasChanged end
	if press.both then
		-- on a corner the longer pull wins
		local wider, taller = width / press.width, height / press.height
		local bigger = press.across == 0 and taller or press.up == 0 and wider or math.max(wider, taller)
		hasChanged = thing:WriteSize(press.both, press.bothStart * bigger)
	end
	if not hasChanged then return end
	HoldOtherSide(isBothSides)
	EditMode.BringAlong(press.followers, true)
end

local function StartPulling()
	EditMode.PaintBoxes()
	EditMode.catcher:SetShown(EditMode.IsAiming())
end

function EditMode.SpotsAround(box)
	local width, height = math.max(box.width, SPOT.apart * 2), math.max(box.height, SPOT.apart * 2)
	return box.left + (box.width - width) / 2, box.bottom + (box.height - height) / 2, width, height
end

local function ClosestSpot(box, x, y)
	local left, bottom, width, height = EditMode.SpotsAround(box)
	local closest, shortest
	for _, side in ipairs(EditMode.SIDES.outside) do
		local spotX, spotY = EditMode.PointOn(side.value, left, bottom, width, height)
		local distance = math.sqrt((spotX - x) ^ 2 + (spotY - y) ^ 2)
		local isClose = side.value ~= 'CENTER' or distance <= SPOT.middle
		if isClose and (not shortest or distance < shortest) then closest, shortest = side.value, distance end
	end
	return closest
end

-- a bit past the edge still counts, that's where the spots are
local function IsAround(box, x, y)
	local left, bottom, width, height = EditMode.SpotsAround(box)
	return x > left - SPOT.reach and x < left + width + SPOT.reach and y > bottom - SPOT.reach and y < bottom + height + SPOT.reach
end

local function BoxToLandOn(x, y)
	local box = EditMode.BoxUnderMouse(press.others)
	if box or not EditMode.pullOver then return box end
	local last = EditMode.BoxOf(EditMode.pullOver)
	if IsAround(last, x, y) then return last end
end

-- only the marker comes along, the piece stays until you let go
local function Pull(offsetX, offsetY)
	local x, y = press.x + offsetX, press.y + offsetY
	local box = BoxToLandOn(x, y)
	local parent, side = box and box.thing, box and ClosestSpot(box, x, y)
	if not box then EditMode.ShowPull(x, y, true) end
	if parent == EditMode.pullOver and side == EditMode.pullSide then return end

	EditMode.pullOver, EditMode.pullSide = parent, side
	if box then
		local spotX, spotY = EditMode.PointOn(side, EditMode.SpotsAround(box))
		EditMode.ShowPull(spotX, spotY, false)
	end
	EditMode.ShowSpots(box, side)
	EditMode.PaintBoxes()
	EditMode.RefreshStatus()
end

local function ShowMoved()
	press.thing:Apply()
	EditMode.CatchUp(press.thing, true)
	EditMode.BringAlong(press.followers, true)
end

local function StopPulling()
	if EditMode.pullOver then
		press.thing:Attach(EditMode.pullOver, EditMode.pullSide)
		press.thing:KeepOnScreen()
		ShowMoved()
	end
	EditMode.pullOver, EditMode.pullSide = nil, nil
	EditMode.ShowPull(nil)
	EditMode.ShowSpots(nil)
	EditMode.catcher:Hide()
end

local START = { move = StartMoving, stretch = StartStretching, pull = StartPulling }
local STEP = { move = Move, stretch = Stretch, pull = Pull }
local STOP = { move = StopDragging, stretch = StopDragging, pull = StopPulling }

-- a click that moved nothing has nothing new to show
local function Release()
	local hasMoved = press.hasMoved
	if hasMoved then
		STOP[press.kind]()
		EditMode.SettleLinks()
		EditMode.EndStep()
	end
	press = nil
	if hasMoved then EditMode.Refresh() end
end

function EditMode.DropPress()
	if press then Release() end
end

function EditMode.CancelPress()
	EditMode.TakeBack()
	ShowMoved()
	EditMode.pullOver = nil
	Release()
end

local function Begin()
	press.hasMoved = true
	EditMode.BeginStep({ press.thing })
	-- the step knows who comes along, the first of those is the piece itself
	press.followers = { unpack(EditMode.moving, 2) }
	press.others = EditMode.BoxesAround(press.thing)
	press.wasCentered = press.thing:StaysCentered()
	START[press.kind]()
	EditMode.RefreshWindows()
end

-- runs every frame while the stage is up
function EditMode.StepPress()
	if not press then return end
	if not press.isAiming and not IsMouseButtonDown('LeftButton') then
		if press.kind ~= 'pull' or press.hasMoved then return Release() end
		-- only a click on the marker, then it comes along until you click again
		press.isAiming = true
		Begin()
	end

	local x, y = Cursor()
	local offsetX, offsetY = x - press.x, y - press.y
	if not press.hasMoved then
		if math.abs(offsetX) < SLOP and math.abs(offsetY) < SLOP then return end
		Begin()
	end
	if x == press.lastX and y == press.lastY and IsShiftKeyDown() == press.lastShift then return end
	press.lastX, press.lastY, press.lastShift = x, y, IsShiftKeyDown()
	STEP[press.kind](offsetX, offsetY)
end
