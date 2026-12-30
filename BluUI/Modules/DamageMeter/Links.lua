local _, BUI = ...

local Pixel = BUI.Pixel
local Anchor = BUI.Anchor
local Widget = BUI.BUILibClient.Widget
local IsSecret = BUI.Tools.IsSecretValue

local DamageMeter = BUI.DamageMeter

local NO_COLOR = { 0, 0, 0, 0 }
local TAB_LINE = { color = { 0, 0, 0 }, alpha = 0.22 }
local STEP_ASIDE = 20

local windows, OpenWindows = DamageMeter.windows, DamageMeter.OpenWindows
local Rows, Flat, Edges = DamageMeter.Rows, DamageMeter.Flat, DamageMeter.Edges

local function Settings()
	return BUI.GetDB().damageMeter
end

local function Spot(window)
	return { left = window.frame:GetLeft(), top = window.frame:GetTop() }
end

-- a mirrored one keeps the spot it had before
function DamageMeter.SaveSpots()
	for _, window in ipairs(OpenWindows()) do
		if not window.mirrored then Mixin(window:Choice(), Spot(window)) end
	end
end

function DamageMeter.DropStretches()
	for _, window in ipairs(windows) do window:DropStretch() end
end

-- half a pixel is only rounding, that would put decimals on the sliders
local function TakeSize(window, size)
	local choice = window:Choice()
	local least = Pixel.PixelSize(1) / 2
	if math.abs(choice.width - size.width) < least and math.abs(choice.height - size.height) < least then return end
	choice.width, choice.height = size.width, size.height
	window:Resize()
	window:Draw()
end

-- the options page can't size what the chat decides, only how linked ones split it
function DamageMeter.ChatDecides(index, side)
	local window = windows[index]
	if not window or not window.fitted then return false end
	local rows = Rows(window)
	if side == 'height' then return #rows == 1 end
	return #rows[DamageMeter.WhereIs(rows, window)] == 1
end

-- a row is one height all the way, and in a grid everything gets wider together
function DamageMeter.SetSize(index, side, value)
	local choice, window = Settings().windows[index], windows[index]
	local rows = window and Rows(window) or {}
	if #rows < 2 and (side == 'width' or not window) or side == 'width' and window.fitted then
		choice[side] = value
		return
	end
	if side == 'height' then
		for _, member in ipairs(rows[DamageMeter.WhereIs(rows, window)]) do member:Choice().height = value end
		return
	end
	DamageMeter.Grow(index, side, value)
end

-- all of them by as much as this one
function DamageMeter.Grow(index, side, value)
	local window = windows[index]
	local ratio = value / window:Choice()[side]
	for _, member in ipairs(Flat(Rows(window))) do member:Choice()[side] = member:Choice()[side] * ratio end
end

-- a grid follows the one the slider shows. a meter that's off has no windows, only their sizes
function DamageMeter.SetAllSizes(side, value)
	for index, choice in ipairs(Settings().windows) do
		local window = windows[index]
		local rows = window and window:IsOpen() and Rows(window) or {}
		if side == 'height' or #rows < 2 then
			choice[side] = value
		elseif window == (tContains(Flat(rows), windows[1]) and windows[1] or rows[1][1]) then
			DamageMeter.SetSize(index, side, value)
		end
	end
end

local chatBox

local function ChatPanel()
	local panel = _G.BUI_ChatPanel
	return panel and panel:IsShown() and panel or nil
end

-- in a fight the game can keep these to itself, then the last ones have to do
local function ReadChat()
	local chat = ChatPanel() or ChatFrame1
	local left, bottom, width, height = chat:GetRect()
	if not left or IsSecret(left) then return end
	chatBox = { left = left, top = bottom + height, width = width, height = height }
end

local function Fit(window, width, height)
	local old = window.fitted
	if old and old.width == width and old.height == height then return end
	window.fitted = { width = width, height = height }
	window:Resize()
	window:Draw()
end

local function Unfit(window)
	if not window.fitted then return end
	window.fitted = nil
	window:Resize()
	window:Draw()
end

local function ChatLook()
	if not Settings().chatLook or not ChatPanel() then return end
	local chat = BUI.GetDB().skinning.chatSettings
	return {
		fillColor = chat.bgColor,
		opacity = chat.bgAlpha * 100,
		fillTexture = chat.bgTexture ~= 'SOLID' and BUI.Tools.ResolveBarTexture(chat.bgTexture) or nil,
		borderColor = chat.showBorder and chat.borderColor or NO_COLOR,
		titleColor = TAB_LINE.color,
		titleAlpha = TAB_LINE.alpha,
		titleHeight = chat.insetTop,
	}
end

-- your own colors do nothing while the chat's are on. no index is all of them
function DamageMeter.HasChatLook(index)
	if index then return windows[index].chatLook ~= nil end
	for _, window in ipairs(OpenWindows()) do
		if not window.chatLook then return false end
	end
	return true
end

-- nil when the title bar has a height of its own
function DamageMeter.ChatTitleHeight(index)
	local look = windows[index or 1].chatLook
	return Settings().chatTitle and look and look.titleHeight or nil
end

local function MirroredSpot()
	local chat = BUI.GetDB().chatGeometry
	local gaps = chat and chat.gaps or {}
	return {
		left = UIParent:GetWidth() - chatBox.left - chatBox.width,
		top = chatBox.top,
		gaps = { LEFT = gaps.RIGHT, RIGHT = gaps.LEFT, TOP = gaps.TOP, BOTTOM = gaps.BOTTOM },
	}
end

-- how they split the chat's size right now
function DamageMeter.ChatBoxes(rows)
	return DamageMeter.LayOwn(rows, chatBox.width, chatBox.height)
end

-- what's on screen becomes the size you saved
function DamageMeter.KeepShownSizes(rows)
	for _, window in ipairs(Flat(rows)) do
		local width, height = window:Size()
		Mixin(window:Choice(), { width = width, height = height })
	end
end

-- the first window follows the chat, and everything linked to it
local function FollowChat(rows)
	local follow, block = Settings().followChat, Flat(rows)
	local isFollowing = follow ~= 'off' and tContains(block, windows[1])
	if isFollowing then ReadChat() end
	local look = isFollowing and ChatLook() or nil
	local isSized = isFollowing and follow ~= 'look' and chatBox ~= nil
	local boxes = isSized and DamageMeter.LayOwn(rows, chatBox.width, chatBox.height) or DamageMeter.LayOwn(rows)
	for _, window in ipairs(block) do
		local box = boxes[window]
		if isSized then
			Fit(window, box.width, box.height)
		else
			Unfit(window)
			TakeSize(window, box)
		end
		window.mirrored = isSized and follow == 'mirror'
		local ownBackground = DamageMeter.Themes.Of(window:Settings()).ownBackground
		window:TakeLook(not ownBackground and look or nil)
	end
end

local function PlaceBeside(window, previous, across)
	local frame = window.frame
	local pixel = Pixel.PixelSizeFor(frame, 1)
	frame:SetClampedToScreen(false)
	frame:ClearAllPoints()
	if across then
		frame:SetPoint('TOPLEFT', previous.frame, 'TOPRIGHT', -pixel, 0)
	else
		frame:SetPoint('TOPLEFT', previous.frame, 'BOTTOMLEFT', 0, pixel)
	end
end

local function HangOnFirst(rows)
	for number, row in ipairs(rows) do
		if number > 1 then PlaceBeside(row[1], rows[number - 1][1], false) end
		for slot = 2, #row do PlaceBeside(row[slot], row[slot - 1], true) end
	end
end

-- the rest hangs off the first one, so that one keeps all of them on the screen
local function PlaceBlock(rows)
	local first = rows[1][1]
	local frame, spot = first.frame, first.mirrored and MirroredSpot() or first:Choice()
	local pixel = Pixel.PixelSizeFor(frame, 1)
	local width, height = (1 - #rows[1]) * pixel, (1 - #rows) * pixel
	for _, window in ipairs(rows[1]) do width = width + window.frame:GetWidth() end
	for _, row in ipairs(rows) do height = height + row[1].frame:GetHeight() end

	frame:SetClampedToScreen(true)
	-- one pixel bigger than they are, so a drag stops that far from the edge of the screen
	local function Stop(side) return Anchor.DragStop(spot.gaps, side) * pixel end
	frame:SetClampRectInsets(-Stop('LEFT'), width - frame:GetWidth() + Stop('RIGHT'), Stop('TOP'), frame:GetHeight() - height - Stop('BOTTOM'))
	-- never moved, so bottom right, one above the other
	local left = spot.left or UIParent:GetWidth() - width - 20
	local top = spot.top or height + 40 + (first.index - 1) * (height + 20)
	local bottom
	left, bottom = Anchor.OffTheWalls(spot.gaps, left, top - height, width, height)
	Widget.PlaceOnPixels(frame, left, bottom + height)
	-- not before the first one is down, or two of them hang off each other
	HangOnFirst(rows)
end

local function ShowHandles(rows)
	local unlocked = DamageMeter.HasHandles()
	for number, row in ipairs(rows) do
		for slot, window in ipairs(row) do
			local isLast = number == #rows and slot == #row
			-- a title down there has its buttons in the corner
			window.grip:SetShown(unlocked and isLast and not window:Settings().titleBottom)
			if unlocked then window:ShowBars(rows, number, slot) else window:HideBars() end
		end
	end
end

function DamageMeter.Place()
	for _, rows in ipairs(DamageMeter.Blocks()) do
		FollowChat(rows)
		PlaceBlock(rows)
		ShowHandles(rows)
	end
	DamageMeter.ShowTools()
end

local function BlockBox(rows)
	local edges = Edges(rows)
	return { left = edges.left, bottom = edges.bottom, width = edges.right - edges.left, height = edges.top - edges.bottom }
end

function DamageMeter.DropOldGaps(rows)
	local gaps, box = rows[1][1]:Choice().gaps, BlockBox(rows)
	if gaps then Anchor.DropGaps(gaps, box.left, box.bottom, box.width, box.height) end
end

-- linked ones count as one, so it's the outside of all of them. hands back how far it can go too
function DamageMeter.EdgeDistance(index, edge)
	local box = BlockBox(Rows(windows[index]))
	if edge == 'left' then return box.left, UIParent:GetWidth() - box.width end
	return box.bottom, UIParent:GetHeight() - box.height
end

function DamageMeter.BlockRect(index)
	local box = BlockBox(Rows(windows[index]))
	return box.left, box.bottom, box.width, box.height
end

-- moving it away from the mirrored spot, it only keeps the chat's size then
local function StopMirroring(block)
	if not block[1].mirrored then return end
	Settings().followChat = 'size'
	for _, window in ipairs(block) do window.mirrored = false end
end

function DamageMeter.SetSpot(index, left, bottom)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	local rows = Rows(windows[index])
	StopMirroring(Flat(rows))
	local box = BlockBox(rows)
	Mixin(rows[1][1]:Choice(), {
		left = left,
		top = bottom + box.height,
		gaps = Anchor.EdgeGaps(left, bottom, box.width, box.height),
	})
	DamageMeter.Place()
end

function DamageMeter.SetEdgeDistance(index, edge, distance)
	local left, bottom = DamageMeter.BlockRect(index)
	if edge == 'left' then left = distance else bottom = distance end
	DamageMeter.SetSpot(index, left, bottom)
end

local PlaceLater = BUI.Dispatcher.New(function()
	if not BUI.IsModuleEnabled('damageMeter') or Settings().followChat == 'off' then return end
	DamageMeter.WatchChat()
	DamageMeter.DropStretches()
	DamageMeter.Place()
end)

local watched = {}

local function WatchFrame(frame)
	if watched[frame] then return end
	watched[frame] = true
	for _, script in ipairs({ 'OnSizeChanged', 'OnShow', 'OnHide' }) do frame:HookScript(script, PlaceLater) end
end

-- no checking every frame, the chat tells us when it moves
function DamageMeter.WatchChat()
	if Settings().followChat == 'off' then return end
	if not watched[ChatFrame1] then
		hooksecurefunc(ChatFrame1, 'SetPoint', PlaceLater)
		hooksecurefunc(ChatFrame1, 'StopMovingOrSizing', PlaceLater)
		-- our chat skin loads after this
		PlaceLater()
	end
	WatchFrame(ChatFrame1)
	local panel = _G.BUI_ChatPanel
	if not panel or watched[panel] then return end
	WatchFrame(panel)
	-- every change on the chat page puts it down again, colors too
	hooksecurefunc(panel, 'SetPoint', PlaceLater)
end

local function FreeGroup()
	local taken = {}
	for _, choice in ipairs(Settings().windows) do
		if choice.slot then taken[choice.group] = true end
	end
	local group = 1
	while taken[group] do group = group + 1 end
	return group
end

local function Link(rows)
	local group = FreeGroup()
	for number, row in ipairs(rows) do
		for slot, window in ipairs(row) do
			local choice = window:Choice()
			choice.row, choice.slot, choice.group = number, slot, group
			-- only the first one has those, and you get it from whoever asked
			choice.gaps = nil
		end
	end
end

-- following the chat, their own sizes only say how they split it
local function TakePlan(plan)
	Link(plan.rows)
	for window, box in pairs(plan.boxes) do TakeSize(window, plan.fitted and plan.sizes[window] or box) end
	Mixin(plan.rows[1][1]:Choice(), { left = plan.left, top = plan.top, gaps = plan.gaps })
end

-- the last one touched is on top, or you can't get at it
local function BringUp(block)
	for index = #block, 1, -1 do block[index].frame:Raise() end
end

local function StepAside(window, from)
	Mixin(window:Choice(), { slot = false, left = from.left + STEP_ASIDE, top = from.top - STEP_ASIDE })
end

-- every window the same size, as big as the smallest one is now. too big for the screen and they shrink
function DamageMeter.LinkAs(block, counts, spot)
	local width, height, most = math.huge, math.huge, math.max(unpack(counts))
	for _, window in ipairs(block) do
		width, height = math.min(width, window:Choice().width), math.min(height, window:Choice().height)
	end
	width = math.min(width, (UIParent:GetWidth() - 2) / most)
	height = math.min(height, (UIParent:GetHeight() - 2) / #counts)

	-- they share the pixel between them, so a row with fewer is a bit less than twice as wide
	local pixel, rows, used = Pixel.PixelSize(1), {}, 0
	local whole = most * (width - pixel)
	for number, count in ipairs(counts) do
		rows[number] = { unpack(block, used + 1, used + count) }
		used = used + count
		for _, window in ipairs(rows[number]) do Mixin(window:Choice(), { width = whole / count + pixel, height = height }) end
	end
	Link(rows)
	DamageMeter.ForgetSides()
	Mixin(block[1]:Choice(), { left = spot.left, top = spot.top, gaps = spot.gaps })
end

-- next to it if there's room, whatever side that is
function DamageMeter.LinkTo(window, other)
	local rows, held = Rows(other), { { window } }
	local last = rows[#rows]
	local tries = { { last[#last], 'right' }, { last[1], 'left' }, { last[1], 'below' }, { rows[1][1], 'above' } }
	local fallback
	for _, try in ipairs(tries) do
		local plan = DamageMeter.Plan(held, unpack(try))
		if plan and plan.isCalm then return TakePlan(plan) end
		fallback = fallback or plan
	end
	if fallback then return TakePlan(fallback) end
	StepAside(window, Spot(other))
end

-- out of a row it's just the one, between two rows everything below goes along
local function Split(window, other)
	local rows = Rows(window)
	local number, otherNumber = DamageMeter.WhereIs(rows, window), DamageMeter.WhereIs(rows, other)
	other.unlinked = { from = window, side = number == otherNumber and 'right' or 'below' }
	local loose = number == otherNumber and { { other } } or { unpack(rows, otherNumber) }
	StepAside(loose[1][1], Spot(loose[1][1]))
	local block = Flat(loose)
	if #block > 1 then Link(loose) end
	BringUp(block)
end

-- both ways around, either one can be the one that comes over
local OPPOSITE = { right = 'left', left = 'right', below = 'above', above = 'below' }

-- you moved them, so how they used to sit means nothing now
function DamageMeter.ForgetSides()
	for _, window in ipairs(windows) do window.unlinked = nil end
end

local function TryPlan(held, target, side)
	local plan = DamageMeter.Plan(held, target, side)
	if plan then TakePlan(plan) end
	return plan ~= nil
end

-- back to how they were before you took them apart
local function PutBack(rows, held)
	local block, others = Flat(rows), Flat(held)
	for _, window in ipairs(others) do
		local old = window.unlinked
		if old and tContains(block, old.from) then return TryPlan(held, old.from, old.side) end
	end
	for _, window in ipairs(block) do
		local old = window.unlinked
		if old and tContains(others, old.from) then return TryPlan(held, window, OPPOSITE[old.side]) end
	end
	return false
end

local function RowAt(rows, height)
	local closest, shortest
	for _, row in ipairs(rows) do
		local _, middle = row[1].frame:GetCenter()
		local gap = math.abs(middle - height)
		if not shortest or gap < shortest then closest, shortest = row, gap end
	end
	return closest
end

-- a tall block can't join a single row, but the single one fits in one of its rows
local function MergeBeside(rows, held, side)
	local still, moving = Edges(rows), Edges(held)
	local row, heldRow = RowAt(rows, (moving.top + moving.bottom) / 2), RowAt(held, (still.top + still.bottom) / 2)
	if side == 'left' then return TryPlan(held, row[1], 'left') or TryPlan(rows, heldRow[#heldRow], 'right') end
	return TryPlan(held, row[#row], 'right') or TryPlan(rows, heldRow[1], 'left')
end

local function MergeBetween(rows, held, side)
	return TryPlan(held, side == 'above' and rows[1][1] or rows[#rows][1], side)
end

-- how far apart the middles are, 1 is when they just touch
local function Distance(low, high, otherLow, otherHigh)
	return (otherLow + otherHigh - low - high) / (high - low + otherHigh - otherLow)
end

-- the other one comes over, to whichever side it's on now
local function Merge(window, other)
	local rows, held = Rows(window), Rows(other)
	if PutBack(rows, held) then return end
	local still, moving = Edges(rows), Edges(held)
	local across = Distance(still.left, still.right, moving.left, moving.right)
	local down = -Distance(still.bottom, still.top, moving.bottom, moving.top)
	local side, between = across < 0 and 'left' or 'right', down < 0 and 'above' or 'below'
	if math.abs(across) >= math.abs(down) then
		return MergeBeside(rows, held, side) or MergeBetween(rows, held, between)
	end
	return MergeBetween(rows, held, between) or MergeBeside(rows, held, side)
end

function DamageMeter.ToggleLink(window, other)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	if tContains(DamageMeter.Block(window), other) then Split(window, other) else Merge(window, other) end
	DamageMeter.Place()
	BUI.NotifyModuleChange('damageMeterWindows')
end

function DamageMeter.Dropped(window)
	DamageMeter.SaveSpots()
	DamageMeter.DropOldGaps(Rows(window))
	DamageMeter.ForgetSides()
	local plan = DamageMeter.TakeLanding()
	if plan then TakePlan(plan) end
	DamageMeter.Place()
	-- the preview has them in the same order
	BUI.NotifyModuleChange('damageMeterWindows')
end

-- pulling an edge makes the size your own, the chat's colors stay
function DamageMeter.StopSizing(rows, left, top)
	Settings().followChat = 'look'
	DamageMeter.KeepShownSizes(rows)
	for _, window in ipairs(Flat(rows)) do window.fitted, window.mirrored = nil, false end
	Mixin(rows[1][1]:Choice(), { left = left, top = top })
end

-- linked windows hang off the first one, so that's the one to drag
local function Dragged(window)
	return DamageMeter.Block(window)[1]
end

-- linked ones rise together, stacked ones also have to get out of each other's way
function DamageMeter.RaisedWith(window)
	local rows = Rows(window)
	for number, row in ipairs(rows) do
		for _, member in ipairs(row) do member.lift = #rows - number end
	end
	return Flat(rows)
end

function DamageMeter.StartDrag(window)
	DamageMeter.DropStretches()
	local dragged = Dragged(window)
	dragged.startDrag(dragged.frame)
	-- locked ones never start
	if not dragged.frame.dragActive then return end
	local rows = Rows(dragged)
	StopMirroring(Flat(rows))
	DamageMeter.DropOldGaps(rows)
	BringUp(Flat(rows))
	DamageMeter.WatchLanding(rows)
end

function DamageMeter.StopDrag(window)
	local dragged = Dragged(window)
	dragged.stopDrag(dragged.frame)
end
