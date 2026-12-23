local _, BUI = ...

local Pixel = BUI.Pixel
local Widget = BUI.BUILibClient.Widget
local IsSecret = BUI.Tools.IsSecretValue

local DamageMeter = BUI.DamageMeter

local SNAP_DISTANCE = 14
local NO_COLOR = { 0, 0, 0, 0 }
local TAB_LINE = { color = { 0, 0, 0 }, alpha = 0.22 }
local STEP_ASIDE = 20

local windows = {}
DamageMeter.windows = windows

local function Settings()
	return BUI.GetDB().damageMeter
end

function DamageMeter.OpenWindows()
	local open = {}
	for _, window in ipairs(windows) do
		if window:IsOpen() then table.insert(open, window) end
	end
	return open
end
local OpenWindows = DamageMeter.OpenWindows

local function BySlot(left, right)
	return left:Choice().slot < right:Choice().slot
end

-- everything linked to this one, left to right or top to bottom. across is side by side
function DamageMeter.Block(window)
	local choice = window:Choice()
	if not choice.slot then return { window }, true end

	local block = {}
	for _, other in ipairs(OpenWindows()) do
		local otherChoice = other:Choice()
		if otherChoice.slot and otherChoice.group == choice.group then table.insert(block, other) end
	end
	if #block < 2 then return { window }, true end
	table.sort(block, BySlot)
	return block, choice.across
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

local function TakeSize(window, side, size)
	local choice = window:Choice()
	if choice[side] == size then return end
	choice[side] = size
	window:Resize()
	window:Draw()
end

-- side by side they're equally high, stacked equally wide
local function SharedSide(across)
	return across and 'height' or 'width'
end

-- the options page can't size what another window or the chat decides
function DamageMeter.TakesFromOther(index, side)
	local window = windows[index]
	if not window or not window:IsOpen() then return true end
	local block, across = DamageMeter.Block(window)
	local isShared = SharedSide(across) == side
	-- following the chat, all that's left is how linked ones split it
	if window.fitted then return #block == 1 or isShared end
	return block[1] ~= window and isShared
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

-- together they're as big as the chat, split the way their own sizes are
local function FitToChat(block, across)
	local width, height = chatBox.width, chatBox.height
	local side = across and 'width' or 'height'
	-- they sit one pixel over each other
	local whole = (across and width or height) + (#block - 1) * Pixel.PixelSizeFor(block[1].frame, 1)
	local total, left = 0, whole
	for _, window in ipairs(block) do total = total + window:Choice()[side] end
	for index, window in ipairs(block) do
		local share = index == #block and left or Pixel.Snap(whole * window:Choice()[side] / total)
		left = left - share
		Fit(window, across and share or width, across and height or share)
	end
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

local function MirroredSpot()
	return { left = UIParent:GetWidth() - chatBox.left - chatBox.width, top = chatBox.top }
end

-- the first window follows the chat, and everything linked to it
local function FollowChat(block, across)
	local follow = Settings().followChat
	local isFollowing = follow ~= 'off' and tContains(block, windows[1])
	if isFollowing then ReadChat() end
	isFollowing = isFollowing and chatBox ~= nil
	if isFollowing then
		FitToChat(block, across)
	else
		for _, window in ipairs(block) do Unfit(window) end
	end
	local look = isFollowing and ChatLook() or nil
	for _, window in ipairs(block) do
		window.mirrored = isFollowing and follow == 'mirror'
		local ownBackground = DamageMeter.Themes.Of(window:Settings()).ownBackground
		window:TakeLook(not ownBackground and look or nil)
	end
end

local function BlockSize(block, across)
	local width, height = block[1].frame:GetSize()
	for index = 2, #block do
		local nextWidth, nextHeight = block[index].frame:GetSize()
		if across then width = width + nextWidth else height = height + nextHeight end
	end
	return width, height
end

-- one pixel over each other, or the black line between them is double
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

-- the rest hangs off the first one, so that one keeps all of them on the screen
local function PlaceBlock(block, across)
	local first = block[1]
	local side, spot = SharedSide(across), first.mirrored and MirroredSpot() or first:Choice()
	for index = 2, #block do TakeSize(block[index], side, first:Choice()[side]) end

	local frame = first.frame
	local width, height = BlockSize(block, across)
	frame:SetClampedToScreen(true)
	frame:SetClampRectInsets(0, width - frame:GetWidth(), 0, frame:GetHeight() - height)
	-- never moved, so bottom right, one above the other
	local left = spot.left or UIParent:GetWidth() - width - 20
	local top = spot.top or height + 40 + (first.index - 1) * (height + 20)
	Widget.PlaceOnPixels(frame, left, top)
	for index = 2, #block do PlaceBeside(block[index], block[index - 1], across) end
end

local function ShowHandles(block, across)
	local unlocked = not Settings().locked
	for index, window in ipairs(block) do
		local neighbor = block[index + 1]
		-- the chat decides how big those are, and a title down there has its buttons in the corner
		window.grip:SetShown(unlocked and not neighbor and not window.fitted and not window:Settings().titleBottom)
		if unlocked then window:ShowBars(block[index - 1], neighbor, across) else window:HideBars() end
	end
end

function DamageMeter.Place()
	for _, window in ipairs(OpenWindows()) do
		local block, across = DamageMeter.Block(window)
		if block[1] == window then
			FollowChat(block, across)
			PlaceBlock(block, across)
			ShowHandles(block, across)
		end
	end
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

local function Edges(block)
	local first, last = block[1].frame, block[#block].frame
	return { left = first:GetLeft(), top = first:GetTop(), right = last:GetRight(), bottom = last:GetBottom() }
end

local function IsNear(one, other)
	return math.abs(one - other) < SNAP_DISTANCE
end

-- nil when they don't touch
local function Touch(held, still)
	if math.abs(held.top - still.top) < (held.top - held.bottom) / 2 then
		if IsNear(held.left, still.right) then return { across = true, heldFirst = false } end
		if IsNear(held.right, still.left) then return { across = true, heldFirst = true } end
	end
	if math.abs(held.left - still.left) < (held.right - held.left) / 2 then
		if IsNear(held.top, still.bottom) then return { across = false, heldFirst = false } end
		if IsNear(held.bottom, still.top) then return { across = false, heldFirst = true } end
	end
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

local function Link(first, second, across)
	local group, slot = FreeGroup(), 0
	for _, block in ipairs({ first, second }) do
		for _, window in ipairs(block) do
			slot = slot + 1
			local choice = window:Choice()
			choice.slot, choice.group, choice.across = slot, group, across
		end
	end
end

-- the one you dropped changes, not the one sitting still
local function Join(held, still, across, heldFirst)
	local side = SharedSide(across)
	for _, window in ipairs(held) do TakeSize(window, side, still[1]:Choice()[side]) end
	if not heldFirst then
		Link(still, held, across)
		return
	end

	local from, to = Edges(held), Edges(still)
	local pixel = Pixel.PixelSizeFor(held[1].frame, 1)
	local spot = held[1]:Choice()
	spot.left = across and from.left + to.left - from.right + pixel or to.left
	spot.top = across and to.top or from.top + to.top - from.bottom - pixel
	Link(held, still, across)
end

-- a row can't go under another one, only at the ends
local function FitsIn(block, isAcross, across)
	return #block == 1 or isAcross == across
end

local function LinkOnDrop(window)
	local held, heldAcross = DamageMeter.Block(window)
	for _, other in ipairs(OpenWindows()) do
		local still, stillAcross = DamageMeter.Block(other)
		if still[1] == other and not tContains(held, other) then
			local touch = Touch(Edges(held), Edges(still))
			if touch and FitsIn(held, heldAcross, touch.across) and FitsIn(still, stillAcross, touch.across) then
				Join(held, still, touch.across, touch.heldFirst)
				return
			end
		end
	end
end

local function StepAside(window, from)
	local choice = window:Choice()
	choice.slot = false
	choice.left, choice.top = from.left + STEP_ASIDE, from.top - STEP_ASIDE
end

-- a new one goes on the end, unless that's off the screen
function DamageMeter.LinkTo(window, other)
	local block, across = DamageMeter.Block(other)
	local width, height = BlockSize(block, across)
	local choice = window:Choice()
	local isFull = across and width + choice.width > UIParent:GetWidth() or not across and height + choice.height > UIParent:GetHeight()
	if isFull then
		StepAside(window, Spot(other))
	else
		Join({ window }, block, across, false)
	end
end

function DamageMeter.IsLinked(window)
	return #DamageMeter.Block(window) > 1
end

function DamageMeter.ToggleLink(window)
	DamageMeter.SaveSpots()
	if DamageMeter.IsLinked(window) then
		StepAside(window, Spot(window))
	else
		local open = OpenWindows()
		DamageMeter.LinkTo(window, open[1] ~= window and open[1] or open[2])
	end
	DamageMeter.Place()
end

function DamageMeter.Dropped(window)
	DamageMeter.SaveSpots()
	LinkOnDrop(window)
	DamageMeter.Place()
end

-- linked windows hang off the first one, so that's the one to drag
local function Dragged(window)
	return DamageMeter.Block(window)[1]
end

-- linked ones rise together, stacked ones also have to get out of each other's way
function DamageMeter.RaisedWith(window)
	local block, across = DamageMeter.Block(window)
	for index, member in ipairs(block) do member.lift = across and 0 or #block - index end
	return block
end

function DamageMeter.StartDrag(window)
	DamageMeter.DropStretches()
	local dragged = Dragged(window)
	dragged.startDrag(dragged.frame)
end

function DamageMeter.StopDrag(window)
	local dragged = Dragged(window)
	dragged.stopDrag(dragged.frame)
end
