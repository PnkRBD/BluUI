local _, BUI = ...

local DamageMeter = BUI.DamageMeter
local Edges = DamageMeter.Edges

-- this close and it goes there when you let go
local REACH = 30
-- with the mouse this far outside of them it still counts
local MOUSE_REACH = 50
local FILL, EDGE = { 1, 1, 1, 0.12 }, { 1, 1, 1, 0.9 }

-- what's being dragged, and everything it can land on
local drag
local outline

local function NewSpot(target, side)
	return { target = target, side = side }
end

-- the outside of a block, for when you drag one against it
local function AddEnds(ends, rows)
	local edges = Edges(rows)
	for _, row in ipairs(rows) do
		local first, last = row[1], row[#row]
		local top, bottom = first.frame:GetTop(), first.frame:GetBottom()
		table.insert(ends, Mixin(NewSpot(last, 'right'), { touching = 'left', at = edges.right, high = top, low = bottom }))
		table.insert(ends, Mixin(NewSpot(first, 'left'), { touching = 'right', at = edges.left, high = top, low = bottom }))
	end
	table.insert(ends, Mixin(NewSpot(rows[1][1], 'above'), { touching = 'bottom', at = edges.top, high = edges.right, low = edges.left }))
	table.insert(ends, Mixin(NewSpot(rows[#rows][1], 'below'), { touching = 'top', at = edges.bottom, high = edges.right, low = edges.left }))
end

-- how far it sticks out, nothing when one is as long as the other or fits in it
local function StickOut(high, low, otherHigh, otherLow)
	local above, below = high - otherHigh, low - otherLow
	if above * below <= 0 then return 0 end
	return math.min(math.abs(above), math.abs(below))
end

local function ClosestEnd(edges)
	local closest, shortest
	for _, spot in ipairs(drag.ends) do
		local gap = math.abs(edges[spot.touching] - spot.at)
		local isBeside = spot.touching == 'left' or spot.touching == 'right'
		local high, low = isBeside and edges.top or edges.right, isBeside and edges.bottom or edges.left
		local aside = StickOut(high, low, spot.high, spot.low)
		if gap < REACH and aside < REACH and (not shortest or gap + aside < shortest) then closest, shortest = spot, gap + aside end
	end
	return closest
end

-- across and down go from 0 to 1 over the window
local function SideOf(box, across, down)
	if down < 0.25 then return 'above' end
	if down > 0.75 then return 'below' end
	if across < 0.25 then return 'left' end
	if across > 0.75 then return 'right' end
	return down < box.half and 'above' or 'below'
end

-- the window under the mouse, or the one it's just next to
local function SpotUnderMouse()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	x, y = x / scale, y / scale
	local near, nearSide
	for _, box in ipairs(drag.boxes) do
		local across, down = (x - box.left) / box.width, (box.top - y) / box.height
		local isInside, isLevel = across > 0 and across < 1, down > 0 and down < 1
		if isInside and isLevel then return box.spots[SideOf(box, across, down)] end
		if isInside and box.isTop and y >= box.top and y < box.top + MOUSE_REACH then near, nearSide = box, 'above' end
		if isInside and box.isBottom and y <= box.bottom and y > box.bottom - MOUSE_REACH then near, nearSide = box, 'below' end
		if isLevel and box.isFirst and x <= box.left and x > box.left - MOUSE_REACH then near, nearSide = box, 'left' end
		if isLevel and box.isLast and x >= box.right and x < box.right + MOUSE_REACH then near, nearSide = box, 'right' end
	end
	return near and near.spots[nearSide]
end

-- working it out once per spot is enough, the others sit still while you drag
local function PlanFor(spot)
	if spot.plan == nil then spot.plan = DamageMeter.Plan(drag.held, spot.target, spot.side) or false end
	return spot.plan or nil
end

local function PlanNow(edges)
	local spot = SpotUnderMouse() or ClosestEnd(edges)
	return spot and PlanFor(spot)
end

local function ShowOutline(plan)
	local first = plan.boxes[drag.held[1][1]]
	local lastRow = drag.held[#drag.held]
	local last = plan.boxes[lastRow[#lastRow]]
	outline:ClearAllPoints()
	outline:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', plan.left + first.left, plan.top - first.top)
	outline:SetSize(last.left + last.width - first.left, last.top + last.height - first.top)
end

-- shows where it's going to end up, and how big
local function FollowDrag()
	-- against the edge of the screen it stops, the mouse doesn't
	local x, y = GetCursorPosition()
	local first, edges = drag.held[1][1].frame, drag.edges
	if x == drag.x and y == drag.y and edges.left == first:GetLeft() and edges.top == first:GetTop() then return end
	drag.x, drag.y = x, y
	Edges(drag.held, edges)
	DamageMeter.MoveTools(drag.held)

	local plan = PlanNow(edges)
	outline:SetAlpha(plan and 1 or 0)
	if not plan or plan == drag.shown then return end
	drag.shown = plan
	ShowOutline(plan)
end

local function BuildOutline()
	outline = CreateFrame('Frame', nil, UIParent)
	DamageMeter.PaintBox(DamageMeter.BuildBox(outline), FILL, EDGE)
	outline:SetScript('OnUpdate', FollowDrag)
end

local function AddBox(window, rows)
	local frame = window.frame
	local width, height = frame:GetSize()
	local number, slot = DamageMeter.WhereIs(rows, window)
	local isTop, isBottom = number == 1, number == #rows
	local spots = {}
	for _, side in ipairs({ 'left', 'right', 'above', 'below' }) do spots[side] = NewSpot(window, side) end
	table.insert(drag.boxes, {
		left = frame:GetLeft(), top = frame:GetTop(), width = width, height = height,
		right = frame:GetRight(), bottom = frame:GetBottom(),
		isTop = isTop, isBottom = isBottom, isFirst = slot == 1, isLast = slot == #rows[number],
		-- the top and bottom row lean outside, or between them gets twice the room
		half = isTop == isBottom and 0.5 or isTop and 0.67 or 0.33,
		spots = spots,
	})
end

function DamageMeter.WatchLanding(held)
	if not outline then BuildOutline() end
	drag = { held = held, edges = {}, ends = {}, boxes = {} }
	for _, rows in ipairs(DamageMeter.Blocks()) do
		if rows[1][1] ~= held[1][1] then
			AddEnds(drag.ends, rows)
			for _, window in ipairs(DamageMeter.Flat(rows)) do AddBox(window, rows) end
		end
	end
	-- goes away with the window when that hides
	outline:SetParent(held[1][1].frame)
	outline:SetFrameStrata('MEDIUM')
	outline:SetAlpha(0)
	outline:Show()
end

function DamageMeter.TakeLanding()
	outline:Hide()
	return PlanNow(Edges(drag.held))
end
