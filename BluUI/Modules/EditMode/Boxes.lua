local _, BUI = ...

local EditMode = BUI.EditMode
local Pixel = BUI.Pixel

-- the last number is how dark the box over a piece is
local DARK = { 0.03, 0.03, 0.045, 0.94 }
-- also while you're about to hang something on it
local POINTED = { 0.067, 0.122, 0.188, 0.95 }
local PICKED = { 0.09, 0.169, 0.271, 0.95 }
local PICKED_LINE = { 0.498, 0.639, 0.8 }
-- the whole box of one that hangs on something
local LINKED = { 0.063, 0.204, 0.196, 0.95 }
-- beside is how far a name that doesn't fit sits from its box, when a pile is spread out
local NAME = { biggest = 17, smallest = 11, pad = 8, beside = 6 }
local NAME_SPOTS = { 'CENTER', 'TOP', 'BOTTOM' }
-- on the spot of a piece that stays put while it grows: a corner there, a line on a side, a plus in the middle
local MARK = { arm = 20, thick = 3, plus = 14 }
-- above the alerts, some of those sit on the same layer
local FIRST_LEVEL = 1000
-- one of a pile that is spread out goes over the curtain that hides the rest
local SPREAD_LIFT = 600
-- in pixels, the names come up from the top bar outwards
local SWEEP = { speed = 2850, soft = 700 }

local boxes = {}
-- the ones something hangs on, as of the last time they all got painted
local carries = {}
local sweepStart

local Box = {}

-- part of a row either way: it hangs on something, or something hangs on it
function Box:ShowsLink()
	local isAsked = EditMode.selected == self.thing or BUI.GetDB().editMode.anchors and not EditMode.IsPulling()
	return isAsked and (carries[self.thing] == true or self.thing:Parent() ~= nil)
end

local function NoteCarriers()
	wipe(carries)
	for _, thing in ipairs(EditMode.things) do
		local parent = EditMode.IsVisible(thing) and thing:Parent()
		if parent then carries[parent] = true end
	end
end

-- something is about to hang on it, or you point at it in the report
local function IsLit(thing)
	return EditMode.pullOver == thing or EditMode.pointedOut == thing
end

function Box:Paint()
	local isPicked, isUnder = EditMode.selected == self.thing, IsLit(self.thing)
	local isLinked = isUnder or self:ShowsLink()
	local isPointed = isUnder or EditMode.pointed == self.thing
	self.fill:SetColorTexture(unpack(isPicked and PICKED or isPointed and POINTED or isLinked and LINKED or DARK))
	-- or you can't see what you change
	local isClear = isPicked and EditMode.isTuning and not self.isSpread
	self.fill:SetShown(not isClear)
	self.words:SetShown(not isClear)
	local isLined = isPicked or isLinked
	local red, green, blue = 1, 1, 1
	if isLined then red, green, blue = unpack(isLinked and EditMode.LINKED or PICKED_LINE) end
	-- a faint one around the rest, so two on top of each other stay two
	Pixel.ApplyBorder(self, 1, red, green, blue, isLined and 1 or 0.09)
end

function Box:SetFont(size)
	self.fontSize = size
	Pixel.ApplyFont(self.name, size, BUI.C.FONT_PATH, 'OUTLINE')
	self.nameWidth, self.nameHeight = self.name:GetStringWidth(), self.name:GetStringHeight()
end

function Box:FitName()
	local room = math.min((self.width - NAME.pad) / self.fullWidth, self.height / self.fullHeight)
	local size = math.clamp(math.floor(NAME.biggest * room), NAME.smallest, NAME.biggest)
	if size ~= self.fontSize then self:SetFont(size) end
end

-- how big it is at full size is all it takes to know what fits later
function Box:SetName(name)
	if self.name:GetText() == name then return end
	self.name:SetText(name)
	self:SetFont(NAME.biggest)
	self.fullWidth, self.fullHeight = self.nameWidth, self.nameHeight
	if self.left then self:FitName() end
end

-- whatever happens to the thing itself, the box sits on top of it. one of a pile that is spread out is flown by the pile
-- tells if it moved, and if it got another size
function Box:Follow()
	if self.isSpread then return false end
	local left, bottom, width, height = self.thing:Rect()
	self:SetShown(left ~= nil)
	if not left then return false end
	-- on whole pixels. a piece can sit between two, and then the line around it is thicker on one side than the other
	local right, top = Pixel.Snap(left + width), Pixel.Snap(bottom + height)
	left, bottom = Pixel.Snap(left), Pixel.Snap(bottom)
	width, height = Pixel.Snap(right - left), Pixel.Snap(top - bottom)
	if left == self.left and bottom == self.bottom and width == self.width and height == self.height then return false end

	local hasNewSize = width ~= self.width or height ~= self.height
	self.left, self.bottom, self.width, self.height = left, bottom, width, height
	self:SetPoint('BOTTOMLEFT', left, bottom)
	self:SetSize(width, height)
	if hasNewSize then self:FitName() end
	return true, hasNewSize
end

function Box:PutAt(left, bottom)
	self.left, self.bottom = left, bottom
	self:SetPoint('BOTTOMLEFT', left, bottom)
end

-- part of a pile that is spread out: you can only pick it, and for the handles, the lines and the rest it is not there
function Box:SetSpread(isSpread)
	self.isSpread = isSpread
	if isSpread then return end

	self:SetAlpha(1)
	self:EnableMouse(true)
end

function Box:NameRect(spot)
	local width, height = self.nameWidth, self.nameHeight
	local x, y = EditMode.PointOn(spot, self.left, self.bottom, self.width, self.height)
	local offsetX, offsetY = EditMode.PointOn(spot, 0, 0, width, height)
	return x - offsetX, y - offsetY, width, height
end

function Box:NameMiddle()
	return EditMode.PointOn('CENTER', self:NameRect(self.spot))
end

function Box:PutName(spot)
	if spot == self.spot then return end
	self.spot = spot
	self.name:ClearAllPoints()
	if spot == 'BESIDE' then return self.name:SetPoint('LEFT', self, 'RIGHT', NAME.beside, 0) end
	self.name:SetPoint(spot)
end

-- at the smallest size it gets
function Box:HoldsName()
	return self.nameWidth + NAME.pad <= self.width and self.nameHeight <= self.height
end

-- what its name takes up beside it. only in a pile that is spread out, everywhere else it runs over the edges
function Box:NameRoom()
	return self:HoldsName() and 0 or NAME.beside + self.nameWidth
end

local function PutArm(arm, point, width, height, isShown)
	arm:ClearAllPoints()
	arm:SetPoint(point)
	arm:SetSize(width, height)
	arm:SetShown(isShown)
end

function Box:PutMark(point)
	if point == self.pinned then return end
	self.pinned = point
	local isFlat = point:find('TOP') or point:find('BOTTOM')
	local isUpright = point:find('LEFT') or point:find('RIGHT')
	local isMiddle = not isFlat and not isUpright
	local length = isMiddle and MARK.plus or isFlat and isUpright and MARK.arm or MARK.arm * 2
	PutArm(self.flat, point, length, MARK.thick, isFlat or isMiddle)
	PutArm(self.upright, point, MARK.thick, length, isUpright or isMiddle)
end

-- does the name land on one of those boxes when it sits there
function Box:IsNameCovered(spot, others, first)
	local left, bottom, width, height = self:NameRect(spot)
	local right, top = left + width, bottom + height
	for index = first, #others do
		local other = others[index]
		local isApartAcross = left >= other.left + other.width or other.left >= right
		local isApartUp = bottom >= other.bottom + other.height or other.bottom >= top
		if not isApartAcross and not isApartUp then return true end
	end
	return false
end

-- above the lines when one runs through, or you can't read it anymore
function Box:LiftName()
	local level = math.max(self.level, self.isCrossed and EditMode.LINES_LEVEL or 0) + 1
	if level == self.wordsLevel then return end
	self.wordsLevel = level
	self.words:SetFrameLevel(level)
end

function Box:IsOnLine(fromX, fromY, toX, toY)
	local across, up = toX - fromX, toY - fromY
	local x, y = self.left + self.width / 2 - fromX, self.bottom + self.height / 2 - fromY
	if math.abs(x * 2 - across) > math.abs(across) + self.width then return false end
	if math.abs(y * 2 - up) > math.abs(up) + self.height then return false end
	-- and not just past one of the corners
	return math.abs(across * y - up * x) * 2 <= math.abs(across) * self.height + math.abs(up) * self.width
end

local function OnEnter(box)
	EditMode.pointed = box.thing
	box:Paint()
	EditMode.RefreshStatus()
end

local function OnLeave(box)
	EditMode.pointed = nil
	box:Paint()
	EditMode.RefreshStatus()
end

local function OnMouseDown(box, button)
	EditMode.Select(box.thing)
	if box.isSpread then return end
	if button == 'RightButton' then EditMode.SetTuning(true) end
	if button == 'LeftButton' then EditMode.Press('move') end
end

local function NewArm(box)
	local arm = box:CreateTexture(nil, 'ARTWORK')
	arm:SetColorTexture(1, 1, 1)
	return arm
end

local function NewBox(thing)
	local box = Mixin(CreateFrame('Frame', nil, EditMode.cover), Box)
	box.thing = thing
	box.level = box:GetFrameLevel()
	box:EnableMouse(true)
	box.fill = box:CreateTexture(nil, 'BACKGROUND')
	box.fill:SetAllPoints()
	if thing.Pinned then box.flat, box.upright = NewArm(box), NewArm(box) end

	box.words = CreateFrame('Frame', nil, box)
	box.words:SetAllPoints()
	box.name = box.words:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(box.name, NAME.biggest, BUI.C.FONT_PATH, 'OUTLINE')
	box.name:SetWordWrap(false)
	box:PutName('CENTER')

	box:SetScript('OnEnter', OnEnter)
	box:SetScript('OnLeave', OnLeave)
	box:SetScript('OnMouseDown', OnMouseDown)
	boxes[thing] = box
	return box
end

function EditMode.BoxOf(thing)
	local box = boxes[thing]
	if box and box:IsShown() and not box.isSpread then return box end
end

-- in the middle, unless something smaller or its own mark sits right there
local function FreeSpot(shown, index)
	local box = shown[index]
	for _, spot in ipairs(NAME_SPOTS) do
		if spot ~= box.pinned and not box:IsNameCovered(spot, shown, index + 1) then return spot end
	end
	return 'CENTER'
end

-- small ones on top, or a big one keeps you from grabbing them. the name goes in between
local function Stack()
	local shown, hasPile = {}, false
	for _, box in pairs(boxes) do
		if box:IsShown() then table.insert(shown, box) end
		if box.isSpread then hasPile = true end
	end
	table.sort(shown, function(first, second) return first.width * first.height > second.width * second.height end)
	for index, box in ipairs(shown) do
		-- the game moves the words along with it
		box.level, box.wordsLevel = FIRST_LEVEL + index * 2 + (box.isSpread and SPREAD_LIFT or 0), nil
		box:SetFrameLevel(box.level)
		if box.isSpread then
			box:PutName(box:HoldsName() and 'CENTER' or 'BESIDE')
		-- behind the curtain nothing makes room for the pile that flies over it, or goes back when it left
		elseif not hasPile then
			box:PutName(FreeSpot(shown, index))
		end
	end
end

-- a bar you threw out since the last time isn't in the list anymore, nobody else would hide its box
function EditMode.HideBoxes()
	for _, box in pairs(boxes) do box:Hide() end
end

function EditMode.RefreshBoxes()
	NoteCarriers()
	for _, thing in ipairs(EditMode.things) do
		if EditMode.IsVisible(thing) then
			local box = boxes[thing] or NewBox(thing)
			box:SetName(thing.name)
			if thing.Pinned then box:PutMark(thing:Pinned()) end
			box:Follow()
			box:Paint()
		-- one you hid in a pile that is spread out stays there, faint
		elseif boxes[thing] and not boxes[thing].isSpread then
			boxes[thing]:Hide()
		end
	end
	Stack()
	EditMode.RefreshPiles()
end

-- you can throw a bar out or turn something off on its page while this is open
local function PutAway(box)
	box:Hide()
	if EditMode.selected == box.thing then EditMode.Select(nil) end
end

function EditMode.FollowBoxes(things)
	local hasMoved, hasNewSize = false, false
	for _, thing in ipairs(things) do
		local box = boxes[thing]
		if box and EditMode.IsVisible(thing) then
			local moved, resized = box:Follow()
			if moved then hasMoved = true end
			if resized then hasNewSize = true end
		elseif box and box:IsShown() and not box.isSpread then
			PutAway(box)
			hasMoved = true
		end
	end
	return hasMoved, hasNewSize
end

-- only the ones that are still there, a bar you threw out can't tell what it hangs on
function EditMode.PaintBoxes()
	NoteCarriers()
	for _, thing in ipairs(EditMode.things) do
		local box = boxes[thing]
		if box and EditMode.IsVisible(thing) then box:Paint() end
	end
end

-- one that never had a place has nothing to measure
function EditMode.MarkCrossed(fromX, fromY, toX, toY)
	for _, box in pairs(boxes) do
		if box.left and box:IsOnLine(fromX, fromY, toX, toY) and box:IsShown() then box.isCrossed = true end
	end
end

-- after all the lines are there, the marks are for the ones drawn just now
function EditMode.LiftNames()
	for _, box in pairs(boxes) do
		box:LiftName()
		box.isCrossed = nil
	end
end

function EditMode.StartSweep()
	sweepStart = GetTime()
	EditMode.StepSweep()
end

function EditMode.StepSweep()
	if not sweepStart then return end
	local screenWidth, screenHeight = UIParent:GetSize()
	local front = (GetTime() - sweepStart) * SWEEP.speed
	for _, box in pairs(boxes) do
		-- a pile that is spread out says how bright its own are
		if box.left and not box.isSpread then
			local x, y = box.left + box.width / 2 - screenWidth / 2, screenHeight - box.bottom - box.height / 2
			box:SetAlpha(math.clamp((front - math.sqrt(x * x + y * y)) / SWEEP.soft, 0, 1))
		end
	end
	if front > screenWidth + screenHeight + SWEEP.soft then sweepStart = nil end
end

-- everything it can line up with, not itself and not what comes along
function EditMode.BoxesAround(thing)
	local others = {}
	for other in pairs(boxes) do
		local box = EditMode.BoxOf(other)
		if box and not other:HangsOn(thing) then table.insert(others, box) end
	end
	return others
end

function EditMode.BoxUnderMouse(among)
	local found
	for _, box in ipairs(among) do
		if box:IsMouseOver() and (not found or box.level > found.level) then found = box end
	end
	return found
end
