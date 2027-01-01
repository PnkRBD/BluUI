local _, BUI = ...

local EditMode = BUI.EditMode
local Panel = EditMode.Panel
local Pixel = BUI.Pixel
local Kit = BUI.Skinning.Kit
local Motion = BUI.BUILibClient.Motion
local Widget = BUI.BUILibClient.Widget

-- this many on top of each other is a pile. a loose one that lies this near it counts too
local LEAST, NEAR = 2, 12
local EDGE = 8
local LILAC = { 0.8, 0.549, 0.91 }
-- the number on a pile. level is over everything a pile spreads out
local MARK = { height = 22, round = 9, pad = 7, icon = 14, gap = 3, text = 12, level = 1790, line = { 0.8, 0.549, 0.91, 0.6 } }
-- how far the line around a pile stays from its pieces. the number sits half over that line, so half of it has to fit in there
local AROUND = 12
-- what it's filled with, and what's written on it
local LOOKS = {
	closed = { fill = EditMode.PLUM, text = { 1, 1, 1 } },
	open = { fill = LILAC, text = { 0, 0, 0 } },
	hidden = { fill = { 0.03, 0.03, 0.03, 0.9 }, text = LILAC },
}
-- the two words over an open row
local BAR = { height = 26, pad = 10, gap = 6, text = Panel.TEXT.label }
-- beside is from the pile to the row, apart from one column to the next. faint is one you hid
local ROW = { gap = 6, eye = 22, eyeGap = 4, beside = 46, apart = 12, faint = 0.4 }
-- in seconds, there and back
local SLIDE = 0.2
-- goes over everything else while a pile is open, so the pile is all there is to look at
local CURTAIN = { level = 1450, dark = 0.85, fade = 0.2 }

-- the pile that's spread out
local open
-- the piles you hid whole: which pieces, and where the number was
local hiddenPiles = {}
local markers, outlines, eyes = {}, {}, {}
-- hung on something, or carrying something. those are where you put them
local tied = {}
local marked, outlined = 0, 0
local bar, curtain
-- the number the mouse is on, and what its tooltip says
local pointed, told
-- the boxes of the open pile on their way somewhere
local flight = { moves = {} }

function EditMode.IsSpread(thing)
	return open ~= nil and open.spotOf[thing] ~= nil
end

local function EyeOf(box)
	if eyes[box] then return eyes[box] end

	local eye = CreateFrame('Button', nil, box)
	eye:SetSize(ROW.eye, ROW.eye)
	-- or it's lost on whatever is behind it
	EditMode.PaintPlum(eye)
	Kit.SharpIcon(eye, 'eye', 'text'):SetPoint('CENTER')
	local function ShowTip()
		Widget.ShowTip(eye, EditMode.IsVisible(box.thing) and 'Hide it while you edit' or 'Show it')
	end
	eye:SetScript('OnClick', function()
		EditMode.SetHidden({ box.thing }, EditMode.IsVisible(box.thing))
		ShowTip()
	end)
	eye:SetScript('OnEnter', ShowTip)
	eye:SetScript('OnLeave', Widget.HideTip)
	eyes[box] = eye
	return eye
end

-- one you hid stays where it is, faint, and can't be picked
local function PaintRow()
	for _, box in ipairs(open.boxes) do
		local isThere = EditMode.IsVisible(box.thing)
		box:SetAlpha(isThere and 1 or ROW.faint)
		box:EnableMouse(isThere)
		local eye = EyeOf(box)
		-- after its name when that sits beside the box
		eye:SetPoint('LEFT', box, 'RIGHT', box:NameRoom() + ROW.eyeGap, 0)
		eye:SetShown(not open.isLeaving)
	end
end

-- under each other, a new column when the screen runs out. tells how wide and tall it all got
local function Columns(pile, room)
	local x, y, wide, width, height = 0, 0, 0, 0, 0
	for index, box in ipairs(pile.boxes) do
		-- a low one gets a line as tall as its eye, and sits in the middle of it
		local tall = math.max(box.height, ROW.eye)
		if y > 0 and y + tall > room then
			x, y, wide = x + wide + ROW.apart, 0, 0
		end

		pile.spots[index] = { x = x, y = y + (tall + box.height) / 2 }
		y = y + tall
		wide = math.max(wide, box.width + box:NameRoom() + ROW.eyeGap + ROW.eye)
		width, height = math.max(width, x + wide), math.max(height, y)
		y = y + ROW.gap
	end
	return width, height
end

-- in a row beside the pile, on the left when the right has no room. the two words go in a line over the first one
local function LayOut(pile)
	local screenWidth, screenHeight = UIParent:GetSize()
	local highest = screenHeight - EDGE - BAR.height - ROW.gap
	pile.spots = {}
	local width, height = Columns(pile, highest - EDGE)
	local left = pile.right + ROW.beside
	if left + width > screenWidth - EDGE then left = pile.left - ROW.beside - width end
	left = math.max(left, EDGE)
	local top = math.min(math.max(pile.y, height + EDGE), highest)

	for index, box in ipairs(pile.boxes) do
		local spot = pile.spots[index]
		spot.x, spot.y = Pixel.Snap(left + spot.x), Pixel.Snap(top - spot.y)
		pile.spotOf[box.thing] = spot
	end
	left = math.min(left, screenWidth - EDGE - bar:GetWidth())
	bar:SetPoint('BOTTOMLEFT', EditMode.cover, 'BOTTOMLEFT', Pixel.Snap(left), Pixel.Snap(top + ROW.gap))
end

-- the pieces themselves go to their spots in one step. they are under the curtain, and moving a raid along every frame was slow.
-- one that hangs on another of the pile goes after it first. one you hid on the way has nothing to measure and stays
local function Spread()
	for _, thing in ipairs(open.things) do
		if thing:Parent() then EditMode.CatchUp(thing, false) end
		local spot = open.spotOf[thing]
		local left, bottom = thing:Rect()
		if left then thing:MoveBy(spot.x - left, spot.y - bottom) end
	end
end

local function Depth(thing)
	local depth, parent = 0, thing:Parent()
	while parent do
		depth, parent = depth + 1, parent:Parent()
	end
	return depth
end

-- one that hangs on another comes after it
local function InOrder(boxes)
	local things, depths = {}, {}
	for index, box in ipairs(boxes) do
		things[index] = box.thing
		depths[box.thing] = Depth(box.thing)
	end
	table.sort(things, function(first, second) return depths[first] < depths[second] end)
	return things
end

-- what that saves is kept, to write back when the pile closes
local function MoveOut()
	EditMode.Watch()
	Spread()
	open.changes = EditMode.WhatChanged()
end

-- everything the pile saved goes back to what it was, and the frames go where that says right away.
-- one that closes before the boxes got there never moved a piece
local function BringHome(pile)
	if not pile.changes then return end
	EditMode.WriteChanges(pile.changes, 'old')
	pile.changes = nil
	for _, thing in ipairs(EditMode.WithFollowers(pile.things)) do thing:Place() end
	EditMode.SettleLinks()
end

local function Fly(_, part)
	for _, move in ipairs(flight.moves) do
		move.box:PutAt(move.fromX + (move.x - move.fromX) * part, move.fromY + (move.y - move.fromY) * part)
	end
end
Motion.RegisterProperty('pileFlight', nop, Fly)

-- only the name boxes fly, from where each one is now to its spot in the list
local function FlyTo(spots, OnDone)
	flight.moves = {}
	for index, box in ipairs(open.boxes) do
		flight.moves[index] = { box = box, fromX = box.left, fromY = box.bottom, x = spots[index].x, y = spots[index].y }
	end
	Motion.To(flight, 'pileFlight', 1, SLIDE, { from = 0, easing = Motion.Ease.outCubic, onComplete = OnDone })
end

local function ShowCurtain(isShown)
	if isShown then
		curtain:Show()
		return Motion.To(curtain, 'alpha', 1, CURTAIN.fade)
	end
	Motion.To(curtain, 'alpha', 0, CURTAIN.fade, { onComplete = function() curtain:Hide() end })
end

local function PutBack()
	local pile = open
	open = nil
	for _, box in ipairs(pile.boxes) do
		box:SetSpread(false)
		eyes[box]:Hide()
	end
	bar:Hide()
	Motion.To(curtain, 'alpha', 0, 0)
	curtain:Hide()
	EditMode.Refresh()
end

-- on its way back or into its number, nothing to click anymore
local function Leave()
	open.isLeaving = true
	for _, box in ipairs(open.boxes) do eyes[box]:Hide() end
	bar:Hide()
	ShowCurtain(false)
end

-- the boxes fly out into a row, and the pieces are put under them when they get there
local function Open(pile)
	-- another pile that was open, or a step
	EditMode.FinishStep()
	pile.things, pile.spotOf, pile.homes = InOrder(pile.boxes), {}, {}
	if EditMode.selected and not tContains(pile.things, EditMode.selected) then EditMode.selected = nil end

	open = pile
	for index, box in ipairs(pile.boxes) do
		pile.homes[index] = { x = box.left, y = box.bottom }
		box:SetSpread(true)
	end
	LayOut(pile)
	bar:Show()
	ShowCurtain(true)
	EditMode.Refresh()
	FlyTo(pile.spots, MoveOut)
end

-- the pieces go home while the curtain is still dark
local function Close()
	Leave()
	BringHome(open)
	FlyTo(open.homes, PutBack)
end

-- the whole pile goes into its number and is out of your way
local function HideAll()
	local things, into = { unpack(open.things) }, {}
	table.insert(hiddenPiles, { things = things, x = open.x, y = open.y })
	-- under the tab, each with its right end where the tab ends
	for index, box in ipairs(open.boxes) do into[index] = { x = open.x - box.width, y = open.y - box.height } end
	Leave()
	BringHome(open)
	FlyTo(into, function()
		-- hidden first, or the number finds nothing hidden and goes
		EditMode.SetHidden(things, true)
		PutBack()
	end)
end

local function OnClick(marker)
	if open and open.isLeaving then return end
	if marker.record then
		EditMode.SetHidden(marker.record.things, false)
	elseif marker.pile == open then
		Close()
	else
		Open(marker.pile)
	end
end

-- what a click on the number does
local function TipOf(marker)
	if marker.record then return 'Show them again' end
	if marker.pile == open then return 'Put them back' end
	return #marker.pile.boxes .. ' on top of each other\nClick to spread them out'
end

local function Tell(marker)
	pointed, told = marker, TipOf(marker)
	Widget.ShowTip(marker, told)
end

local function StopTelling()
	pointed = nil
	Widget.HideTip()
end

local function NewMarker()
	local marker = CreateFrame('Button', nil, EditMode.cover)
	marker:SetFrameLevel(MARK.level)
	marker:SetHeight(MARK.height)
	marker.fill = Widget.DrawCardShape(marker, MARK.round, EditMode.PLUM, MARK.line, 'BACKGROUND', 0, 0)
	marker.icon = Widget.SharpIcon(marker, 'stack')
	marker.icon:SetPoint('CENTER', marker, 'LEFT', MARK.pad + MARK.icon / 2, 0)
	marker.count = marker:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(marker.count, MARK.text, BUI.C.FONT_PATH, '')
	marker.count:SetPoint('LEFT', MARK.pad + MARK.icon + MARK.gap, 0)
	marker:SetScript('OnClick', OnClick)
	marker:SetScript('OnEnter', Tell)
	marker:SetScript('OnLeave', StopTelling)
	return marker
end

-- right and bottom is the corner it stands on, pushed in when that's off the screen
local function Mark(look, text, right, bottom)
	marked = marked + 1
	local marker = BUI.Tools.PoolGet(markers, marked, NewMarker)
	marker.pile, marker.record = nil, nil
	marker.count:SetText(text)
	marker.count:SetTextColor(unpack(look.text))
	marker.icon:SetVertexColor(unpack(look.text))
	marker.fill:SetVertexColor(unpack(look.fill))

	local width = MARK.pad * 2 + MARK.icon + MARK.gap + math.ceil(marker.count:GetStringWidth())
	local screenWidth, screenHeight = UIParent:GetSize()
	local x = math.clamp(right - width, EDGE, screenWidth - EDGE - width)
	local y = math.clamp(bottom + MARK.height, EDGE + MARK.height, screenHeight - EDGE)
	marker:SetWidth(width)
	marker:SetPoint('TOPLEFT', EditMode.cover, 'BOTTOMLEFT', Pixel.Snap(x), Pixel.Snap(y))
	marker:Show()
	return marker
end

-- top down, that's the order they stand in when the pile opens
local function IsHigher(first, second)
	local firstTop, secondTop = first.bottom + first.height, second.bottom + second.height
	if firstTop ~= secondTop then return firstTop > secondTop end
	return first.left < second.left
end

local function NewOutline()
	local outline = CreateFrame('Frame', nil, EditMode.cover)
	outline:SetFrameLevel(MARK.level - 1)
	Pixel.ApplyBorder(outline, 1, unpack(MARK.line))
	return outline
end

-- around the whole pile, so you see what the number counts
local function Outline(pile)
	outlined = outlined + 1
	local outline = BUI.Tools.PoolGet(outlines, outlined, NewOutline)
	local line = pile.line
	outline:SetPoint('BOTTOMLEFT', EditMode.cover, 'BOTTOMLEFT', line.left, line.bottom)
	outline:SetSize(line.right - line.left, line.top - line.bottom)
	outline:Show()
end

-- the line goes around every piece and its name, and stops at the edge of the screen. the number sits on its top right corner
local function NewPile(boxes)
	local pile = { boxes = boxes, left = math.huge, right = -math.huge }
	local bottom, top = math.huge, -math.huge
	for _, box in ipairs(boxes) do
		local nameLeft, nameBottom, nameWidth, nameHeight = box:NameRect(box.spot)
		pile.left, pile.right = math.min(pile.left, box.left, nameLeft), math.max(pile.right, box.left + box.width, nameLeft + nameWidth)
		bottom, top = math.min(bottom, box.bottom, nameBottom), math.max(top, box.bottom + box.height, nameBottom + nameHeight)
	end
	table.sort(boxes, IsHigher)

	local screenWidth, screenHeight = UIParent:GetSize()
	pile.line = {
		left = Pixel.Snap(math.max(pile.left - AROUND, 0)), right = Pixel.Snap(math.min(pile.right + AROUND, screenWidth)),
		bottom = Pixel.Snap(math.max(bottom - AROUND, 0)), top = Pixel.Snap(math.min(top + AROUND, screenHeight)),
	}
	pile.x, pile.y = pile.line.right, pile.line.top - MARK.height / 2
	return pile
end

-- what goes with this one, and with those. the list grows while it's gone through
local function Gather(first, shown, taken, GoTogether)
	local boxes = { first }
	taken[first] = true
	for _, box in ipairs(boxes) do
		for _, other in ipairs(shown) do
			if not taken[other] and GoTogether(box, other) then
				taken[other] = true
				table.insert(boxes, other)
			end
		end
	end
	return boxes
end

local function NoteTied()
	wipe(tied)
	for _, thing in ipairs(EditMode.things) do
		local parent = thing:IsOn() and thing:Parent()
		if parent then tied[thing], tied[parent] = true, true end
	end
end

-- it is on one of the pile, or it is loose and only a few pixels from it. one you hung up only counts when it is really on it
local function ComesAlong(member, other)
	if EditMode.AreStacked(member, other) then return true end
	return not tied[other.thing] and EditMode.AreNear(member, other, NEAR)
end

-- the ones really on top of each other, and with them the loose ones lying against those. a layout of pieces that only touch is not a pile
local function FindPiles()
	local shown, stacked, joined, piles = {}, {}, {}, {}
	NoteTied()
	for _, thing in ipairs(EditMode.things) do
		local box = EditMode.BoxOf(thing)
		if box then table.insert(shown, box) end
	end
	for _, box in ipairs(shown) do
		local isPile = not stacked[box] and #Gather(box, shown, stacked, EditMode.AreStacked) >= LEAST
		if isPile and not joined[box] then table.insert(piles, NewPile(Gather(box, shown, joined, ComesAlong))) end
	end
	return piles
end

local function CountLeft(pile)
	local count = 0
	for _, box in ipairs(pile.boxes) do
		if EditMode.IsVisible(box.thing) then count = count + 1 end
	end
	return count
end

-- a click beside the pile closes it, and nothing under it can be picked meanwhile
local function BuildCurtain()
	curtain = CreateFrame('Frame', nil, EditMode.cover)
	curtain:SetAllPoints()
	curtain:SetFrameLevel(CURTAIN.level)
	curtain:EnableMouse(true)
	curtain:SetScript('OnMouseDown', EditMode.ClosePile)
	local dark = curtain:CreateTexture(nil, 'BACKGROUND')
	dark:SetAllPoints()
	dark:SetColorTexture(0, 0, 0, CURTAIN.dark)
	curtain:SetAlpha(0)
	curtain:Hide()
end

-- Put back closes the row, Hide all takes the whole pile off the screen while you edit
local function BuildBar()
	bar = CreateFrame('Frame', nil, EditMode.cover)
	bar:SetFrameLevel(MARK.level)
	local back = Panel.WordButton(bar, BAR, 'Put back', Close)
	local hide = Panel.WordButton(bar, BAR, 'Hide all', HideAll)
	back:SetPoint('LEFT')
	hide:SetPoint('LEFT', back, 'RIGHT', BAR.gap, 0)
	EditMode.PaintPlum(back)
	EditMode.PaintPlum(hide)
	bar:SetSize(back:GetWidth() + BAR.gap + hide:GetWidth(), BAR.height)
	bar:Hide()
end

-- a number on every pile. while one is open that's the only one, the rest is behind the curtain
function EditMode.RefreshPiles()
	if not bar then
		BuildCurtain()
		BuildBar()
	end
	marked, outlined = 0, 0
	if open then
		Mark(LOOKS.open, CountLeft(open), open.x, open.y).pile = open
		PaintRow()
	else
		for _, pile in ipairs(FindPiles()) do
			Mark(LOOKS.closed, #pile.boxes, pile.x, pile.y).pile = pile
			Outline(pile)
		end
		for index = #hiddenPiles, 1, -1 do
			local record = hiddenPiles[index]
			local count = EditMode.CountHidden(record.things)
			-- they all came back some other way
			if count == 0 then
				table.remove(hiddenPiles, index)
			else
				Mark(LOOKS.hidden, count .. ' hidden', record.x, record.y).record = record
			end
		end
	end
	BUI.Tools.PoolHideFrom(markers, marked + 1)
	BUI.Tools.PoolHideFrom(outlines, outlined + 1)
	-- a click turns the number under the mouse into another one. its frame may be on another pile by now
	local isStillThere = pointed and pointed:IsShown() and pointed:IsMouseOver()
	if isStillThere and TipOf(pointed) ~= told then Tell(pointed) end
end

-- tells if there was one to close
function EditMode.ClosePile()
	if not open then return false end
	if not open.isLeaving then Close() end
	return true
end

-- right now and without the flight: something else is about to change, or edit mode goes to another mode or closes
function EditMode.DropPile()
	if not open then return end
	flight.moves = {}
	Motion.To(flight, 'pileFlight', 1, 0)
	BringHome(open)
	PutBack()
end
