local _, BUI = ...

local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local Dragging = {}
BUI.Dragging = Dragging

local HINT = 'Drag to Reposition | Right-Click to Lock'
local PRESS_SLOP = 3
local OUT_OF_REACH = 10000

local samples = {}

-- edit mode wants to see it, that's not the same as you unlocking it
function Dragging.SetSample(key, isShown)
	samples[key] = isShown or nil
end

function Dragging.HasSample(key)
	return samples[key] == true
end

function Dragging.GetCenterOffset(frame)
	local parentX, parentY = UIParent:GetCenter()
	local x, y
	if frame.dragOptions and frame.dragOptions.snapCenter then
		local left, bottom = frame:GetLeft(), frame:GetBottom()
		if not left or not bottom then return 0, 0 end
		x, y = left + frame:GetWidth() / 2, bottom + frame:GetHeight() / 2
	else
		x, y = frame:GetCenter()
		if not x or not y then return 0, 0 end
	end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return Scale(x * scale - parentX), Scale(y * scale - parentY)
end

local function CenterAt(frame, x, y)
	local scale = frame:GetScale()
	frame:ClearAllPoints()
	frame:SetPoint('CENTER', UIParent, 'CENTER', x / scale, y / scale)
end

-- with the sides locked it only goes up and down
local function DragOffset(frame)
	local x, y = Dragging.GetCenterOffset(frame)
	if frame.dragLockHorizontal and frame.dragLockedX then x = frame.dragLockedX end
	return x, y
end

local function FollowDrag(frame)
	local x, y = DragOffset(frame)
	if frame.dragLockHorizontal and frame.dragLockedX then CenterAt(frame, x, y) end
	local options = frame.dragOptions
	if options.onDragging then options.onDragging(x, y) end
end

-- StartMoving stops between pixels, text snaps there and pictures don't, so they slide apart
local function FollowCursor(frame)
	if InCombatLockdown() and frame:IsProtected() then return end
	local scale = frame:GetEffectiveScale()
	local cursorX, cursorY = GetCursorPosition()
	local grab = frame.dragGrab
	if cursorX == grab.lastX and cursorY == grab.lastY then return end
	grab.lastX, grab.lastY = cursorX, cursorY
	BUI.BUILibClient.Widget.PlaceOnPixels(frame, grab.left + (cursorX - grab.x) / scale, grab.top + (cursorY - grab.y) / scale)
end

local function Track(frame, OnUpdate)
	frame.dragTracking = true
	frame:SetScript('OnUpdate', OnUpdate)
end

local function StartDrag(frame)
	if frame.dragActive then return end
	local options = frame.dragOptions
	local isLocked = frame.dragLocked
	if options.isLocked then isLocked = options.isLocked() end
	if isLocked or InCombatLockdown() and frame:IsProtected() then return end

	frame.dragActive = true
	frame.dragMoved = true
	if frame.dragLockHorizontal then frame.dragLockedX = Scale(options.getLockedX()) end

	if options.wholePixels then
		local x, y = GetCursorPosition()
		frame.dragGrab = { left = frame:GetLeft(), top = frame:GetTop(), x = x, y = y }
		return Track(frame, FollowCursor)
	end
	frame:StartMoving()
	if not options.keepPlacement then frame:SetUserPlaced(false) end
	if frame.dragLockHorizontal or options.onDragging then Track(frame, FollowDrag) end
end

local function StopDrag(frame)
	if not frame.dragActive then return end
	frame:StopMovingOrSizing()
	frame.dragActive = false
	if frame.dragTracking then
		frame.dragTracking = nil
		frame:SetScript('OnUpdate', nil)
	end

	local options = frame.dragOptions
	local x, y = DragOffset(frame)
	if not options.keepPlacement then CenterAt(frame, x, y) end
	if options.onPositionChanged then options.onPositionChanged(x, y) end
end

local function PulledAway(frame)
	local x, y = GetCursorPosition()
	local movedX, movedY = x - frame.pressX, y - frame.pressY
	return movedX * movedX + movedY * movedY >= PRESS_SLOP * PRESS_SLOP
end

-- a few pixels still count as a click
local function WatchPress(frame)
	local isDown = IsMouseButtonDown('LeftButton')
	if isDown and not frame.dragActive and not PulledAway(frame) then return end
	frame:SetScript('OnUpdate', nil)
	if isDown then StartDrag(frame) end
end

local function OnMouseDown(frame, button)
	if button ~= 'LeftButton' or frame.dragActive then return end
	frame.pressX, frame.pressY = GetCursorPosition()
	frame:SetScript('OnUpdate', WatchPress)
end

local function OnMouseUp(frame, button)
	local options = frame.dragOptions
	if button == 'LeftButton' and options.moveOnPress then
		if frame:GetScript('OnUpdate') == WatchPress then frame:SetScript('OnUpdate', nil) end
		StopDrag(frame)
	elseif button == 'RightButton' and not frame.dragActive and options.onRightClick then
		options.onRightClick()
	end
end

local function SetReach(frame, isClickThrough)
	local inset = isClickThrough and OUT_OF_REACH or 0
	frame:SetHitRectInsets(inset, inset, inset, inset)
end

-- children lose the mouse either way, locked or not
local function SetChildrenReach(isClickThrough, ...)
	for index = 1, select('#', ...) do
		local child = select(index, ...)
		if not child:IsForbidden() and not child._buiSkipMouseWalk then
			if not child._keepMouseForTooltip then
				child:EnableMouse(false)
				SetReach(child, isClickThrough)
			end
			SetChildrenReach(isClickThrough, child:GetChildren())
		end
	end
end

-- edit mode has its own box on top of everything you can unlock
local function ShowLocked(frame)
	local isLocked = frame.dragLocked or frame.dragHint and BUI.EditMode.isOpen
	if not (frame.dragOptions and frame.dragOptions.skipClickThrough) then
		frame:EnableMouse(not isLocked)
		SetReach(frame, isLocked)
		SetChildrenReach(isLocked, frame:GetChildren())
	end
	if frame.dragUnlockBg then frame.dragUnlockBg:SetShown(not isLocked) end
	if frame.dragHint then frame.dragHint:SetShown(not isLocked) end
end

local function NewHint(frame, text)
	local hint = CreateFrame('Frame', nil, frame)
	hint:SetClampedToScreen(true)
	hint:SetFrameLevel(frame:GetFrameLevel() + 10)
	hint:SetPoint('BOTTOM', frame, 'TOP', 0, Scale(5))
	hint:SnapSize(120, 20)

	hint.text = hint:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(hint.text, 11)
	hint.text:SetPoint('CENTER')
	hint.text:SetTextColor(1, 1, 1, 1)
	hint.text:SetText(text or HINT)
	C_Timer.After(0, function()
		hint:SnapSize(hint.text:GetStringWidth() + 16, 20)
	end)
	return hint
end

local function NewShade(frame)
	local shade = frame:CreateTexture(nil, 'BACKGROUND')
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.3)
	return shade
end

local function RefreshDragState(frame)
	local options = frame.dragOptions
	if options.isLocked then frame.dragLocked = options.isLocked() end
	if options.lockHorizontal then frame.dragLockHorizontal = options.lockHorizontal() end
	ShowLocked(frame)
end

function Dragging.MakeDraggable(frame, options)
	frame.dragOptions = options
	frame.dragLocked = false
	frame:SetMovable(true)
	frame:RegisterForDrag('LeftButton')
	if options.clamp then frame:SetClampedToScreen(true) end
	if options.showUnlockedBg then frame.dragUnlockBg = frame.dragUnlockBg or NewShade(frame) end
	if options.showHint then frame.dragHint = frame.dragHint or NewHint(frame, options.hintText) end

	frame:SetScript('OnDragStart', StartDrag)
	frame:SetScript('OnDragStop', StopDrag)
	if options.moveOnPress then frame:SetScript('OnMouseDown', OnMouseDown) end
	if options.onRightClick or options.moveOnPress then frame:SetScript('OnMouseUp', OnMouseUp) end

	frame.RefreshDragState = RefreshDragState
	frame:RefreshDragState()
end

-- buttons cover the window under them, so they hand drags and right clicks to it
function Dragging.PassTo(button, window)
	button:RegisterForDrag('LeftButton')
	for _, script in ipairs({ 'OnDragStart', 'OnDragStop', 'OnMouseUp' }) do
		button:SetScript(script, function(_, ...) window:GetScript(script)(window, ...) end)
	end
end

function Dragging.Release(frame)
	for _, script in ipairs({ 'OnDragStart', 'OnDragStop', 'OnMouseDown', 'OnMouseUp', 'OnUpdate' }) do frame:SetScript(script, nil) end
	frame:SetMovable(false)
	frame:RegisterForDrag()
	if frame.dragHint then frame.dragHint:Hide() end
	if frame.dragUnlockBg then frame.dragUnlockBg:Hide() end
	frame.dragActive = nil
	frame.dragLocked = nil
	frame.dragOptions = nil
	frame.RefreshDragState = nil
end

function Dragging.MakeAnchoredAlert(frame, options)
	Dragging.MakeDraggable(frame, {
		showHint = true,
		showUnlockedBg = true,
		isLocked = options.isLocked or function() return options.settings().locked end,
		onRightClick = options.onRightClick,
		onPositionChanged = function() BUI.Anchor.SaveDrop(frame, options.settings()) end,
	})
end

function Dragging.SetLocked(frame, locked)
	frame.dragLocked = locked
	ShowLocked(frame)
end

function Dragging.SaveCenterPosition(frame, settings)
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local x, y = frame:GetCenter()
	local parentX, parentY = UIParent:GetCenter()
	settings.posX = settings.centerHorizontally and 0 or BUI.Round(x * scale - parentX)
	settings.posY = BUI.Round(y * scale - parentY)
end

local function KeepCentered(frame)
	local _, y = frame:GetCenter()
	local _, parentY = UIParent:GetCenter()
	if y then CenterAt(frame, 0, BUI.Round(y - parentY)) end
end

local function StopCentering(frame)
	if not frame.dragCentering then return end
	frame.dragCentering = nil
	frame:SetScript('OnUpdate', nil)
end

function Dragging.EnableAnchorDrag(frame, options)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:RegisterForDrag('LeftButton')
	frame:SetScript('OnDragStart', function()
		frame:StartMoving()
		frame:SetUserPlaced(false)
		if not options.isCentered() then return end
		frame.dragCentering = true
		frame:SetScript('OnUpdate', KeepCentered)
	end)
	frame:SetScript('OnDragStop', function()
		frame:StopMovingOrSizing()
		StopCentering(frame)
		options.onSave()
	end)
	frame:SetScript('OnMouseDown', function(_, button)
		if button == 'RightButton' then options.onRightClick() end
	end)
end

function Dragging.DisableAnchorDrag(frame)
	StopCentering(frame)
	frame:EnableMouse(false)
	frame:SetMovable(false)
	frame:RegisterForDrag()
	for _, script in ipairs({ 'OnDragStart', 'OnDragStop', 'OnMouseDown' }) do frame:SetScript(script, nil) end
end
