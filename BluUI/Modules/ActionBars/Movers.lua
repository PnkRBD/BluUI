local _, BUI = ...

local ActionBars = BUI.ActionBars
local Pixel = BUI.Pixel

local SNAP_DISTANCE = 10
local MOVER = { level = 30, red = 0.3, green = 0.62, blue = 1, alpha = 0.26, activeAlpha = 0.42 }
local LABEL = { size = 18, smallest = 8, padding = 6 }
local HINT_SIZE = 11
local HINT_TEXT = 'drag to move  ·  right-click to lock'
local CENTERED_HINT = 'centered  ·  drag up or down'

local unlocked = false
local inCombat = false
local unlockedBars = {}
local openedByEditMode = false
local dragging
local listeners = {}

-- everything below works in UIParent units, bars have their own scale
local function UIScale(frame)
	return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function UIRect(frame)
	local left, bottom, width, height = frame:GetRect()
	if not left then return nil end

	local scale = UIScale(frame)
	return left * scale, (left + width) * scale, (bottom + height) * scale, bottom * scale
end

local function CursorUI()
	local cursorX, cursorY = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	return cursorX / scale, cursorY / scale
end

local guides = CreateFrame('Frame', nil, UIParent)
guides:SetFrameStrata('TOOLTIP')
guides:SetAllPoints()

local function GuideLine(place)
	local line = guides:CreateTexture(nil, 'OVERLAY')
	line:SetTexture(BUI.C.FALLBACK_TEXTURE)
	line:SetVertexColor(MOVER.red, MOVER.green, MOVER.blue, 0.8)
	line:Hide()

	return function(position)
		line:SetShown(position ~= nil)
		if not position then return end

		line:ClearAllPoints()
		place(line, position)
	end
end

local ShowVerticalGuide = GuideLine(function(line, position)
	line:SetWidth(Pixel.PixelSize(1))
	line:SetPoint('TOPLEFT', position, 0)
	line:SetPoint('BOTTOMLEFT', position, 0)
end)

local ShowHorizontalGuide = GuideLine(function(line, position)
	line:SetHeight(Pixel.PixelSize(1))
	line:SetPoint('BOTTOMLEFT', 0, position)
	line:SetPoint('BOTTOMRIGHT', 0, position)
end)

-- closest edge wins, one of these per axis
local snapX, snapY = {}, {}

local function Consider(snap, target, edge)
	local distance = target - edge
	if math.abs(distance) > snap.reach then return end
	if snap.guide and math.abs(distance) >= math.abs(snap.distance) then return end

	snap.distance, snap.guide = distance, target
end

local function ResetSnap(snap, reach)
	snap.reach, snap.distance, snap.guide = reach, 0, nil
end

local function SnapToBar(other, gap, left, right, top, bottom)
	local otherLeft, otherRight, otherTop, otherBottom = UIRect(other.header)
	if not otherLeft then return end

	if bottom - snapY.reach <= otherTop and top + snapY.reach >= otherBottom then
		Consider(snapX, otherRight + gap, left)
		Consider(snapX, otherLeft - gap, right)
	end
	Consider(snapX, otherLeft, left)
	Consider(snapX, otherRight, right)
	Consider(snapX, (otherLeft + otherRight) / 2, (left + right) / 2)

	if left - snapX.reach <= otherRight and right + snapX.reach >= otherLeft then
		Consider(snapY, otherTop + gap, bottom)
		Consider(snapY, otherBottom - gap, top)
	end
	Consider(snapY, otherTop, top)
	Consider(snapY, otherBottom, bottom)
	Consider(snapY, (otherTop + otherBottom) / 2, (top + bottom) / 2)
end

local function FindSnap(bar, left, right, top, bottom, lockedX)
	local settings = ActionBars.GetSettings()
	local reach = Pixel.Scale(SNAP_DISTANCE)
	ResetSnap(snapX, reach)
	ResetSnap(snapY, reach)
	if not settings.snapBars or IsShiftKeyDown() then return end

	local screenWidth, screenHeight = UIParent:GetSize()
	Consider(snapX, 0, left)
	Consider(snapX, screenWidth, right)
	Consider(snapX, screenWidth / 2, (left + right) / 2)
	Consider(snapY, 0, bottom)
	Consider(snapY, screenHeight, top)
	Consider(snapY, screenHeight / 2, (top + bottom) / 2)

	local gap = settings.snapGap > 0 and Pixel.PixelSize(settings.snapGap) or 0
	for _, other in pairs(ActionBars.bars) do
		if other ~= bar and not other.empty and other.header:IsShown() and ActionBars.GetBarSettings(other.key).enabled then
			SnapToBar(other, gap, left, right, top, bottom)
		end
	end
	if lockedX then ResetSnap(snapX, reach) end
end

local function SavePosition(header, settings)
	local centerX, centerY = header:GetCenter()
	local screenX, screenY = UIParent:GetCenter()
	if not centerX or not screenX then return end

	local scale = UIScale(header)
	settings.anchorFrame = ''
	settings.posX = settings.centerHorizontally and 0 or BUI.Round((centerX - screenX / scale) * 1000) / 1000
	settings.posY = BUI.Round((centerY - screenY / scale) * 1000) / 1000
end

local function TellListeners(...)
	for _, listener in pairs(listeners) do listener(...) end
end

local Mover = {}

function Mover:Paint(active)
	self.fill:SetVertexColor(MOVER.red, MOVER.green, MOVER.blue, active and MOVER.activeAlpha or MOVER.alpha)
	Pixel.ApplyBorder(self, 1, MOVER.red, MOVER.green, MOVER.blue, 1)
end

function Mover:RefreshHint()
	self.hint:SetText(ActionBars.GetBarSettings(self.bar.key).centerHorizontally and CENTERED_HINT or HINT_TEXT)
end

-- shrinks the text until it fits, says no when even the smallest is too big
local function FitText(text, size, maxWidth, maxHeight)
	for tryout = size, LABEL.smallest, -1 do
		Pixel.ApplyFont(text, tryout, BUI.C.FONT_PATH, 'OUTLINE')
		local scale = text:GetEffectiveScale()
		if text:GetStringWidth() * scale <= maxWidth and text:GetStringHeight() * scale <= maxHeight then return true end
	end
	return false
end

function Mover:Fit()
	local scale = self:GetEffectiveScale()
	local width, height = self:GetWidth() * scale - LABEL.padding, self:GetHeight() * scale - LABEL.padding
	if width <= 0 or height <= 0 then return end

	self.label:SetShown(FitText(self.label, LABEL.size, width, height))
	self.hintFits = FitText(self.hint, HINT_SIZE, width, height)
	if not self.hintFits then self.hint:Hide() end
end

function Mover:Lift()
	local header = self.bar.header
	local level = header:GetFrameLevel()
	for _, child in ipairs({ header:GetChildren() }) do
		if child ~= self then level = math.max(level, child:GetFrameLevel()) end
	end
	self:SetFrameLevel(level + MOVER.level)
end

function Mover:Drag()
	local cursorX, cursorY = CursorUI()
	local screenX, screenY = UIParent:GetCenter()
	local halfWidth, halfHeight = self.halfWidth, self.halfHeight

	-- line the corner up with a real pixel or the borders go blurry
	local pixel = Pixel.PixelSize(1)
	local left = BUI.Round((self.grabX + cursorX - halfWidth) / pixel) * pixel
	local top = BUI.Round((self.grabY + cursorY + halfHeight) / pixel) * pixel
	if self.lockedX then left = UIParent:GetWidth() / 2 - halfWidth end

	FindSnap(self.bar, left, left + halfWidth * 2, top, top - halfHeight * 2, self.lockedX)
	local offsetX = left + halfWidth + snapX.distance - screenX
	local offsetY = top - halfHeight + snapY.distance - screenY

	local header = self.bar.header
	local scale = UIScale(header)
	header:ClearAllPoints()
	header:SetPoint('CENTER', offsetX / scale, offsetY / scale)
	ShowVerticalGuide(snapX.guide)
	ShowHorizontalGuide(snapY.guide)
	self.hint:SetText(('%d, %d%s'):format(offsetX, offsetY, (snapX.guide or snapY.guide) and '   snapped' or ''))
end

function Mover:StartDrag()
	local header = self.bar.header
	local centerX, centerY = header:GetCenter()
	if InCombatLockdown() or dragging or not centerX then return end

	local scale = UIScale(header)
	local cursorX, cursorY = CursorUI()
	dragging = self
	self.grabX, self.grabY = centerX * scale - cursorX, centerY * scale - cursorY
	self.halfWidth, self.halfHeight = header:GetWidth() * scale / 2, header:GetHeight() * scale / 2
	self.lockedX = ActionBars.GetBarSettings(self.bar.key).centerHorizontally
	self:Paint(true)
	self.hint:Show()
	self:SetScript('OnUpdate', self.Drag)
end

function Mover:StopDrag()
	if dragging ~= self then return end

	dragging = nil
	self:SetScript('OnUpdate', nil)
	ShowVerticalGuide(nil)
	ShowHorizontalGuide(nil)
	self:Paint(self:IsMouseOver())
	self:RefreshHint()
	self.hint:SetShown(self:IsMouseOver())

	SavePosition(self.bar.header, ActionBars.GetBarSettings(self.bar.key))
	ActionBars.PositionBar(self.bar)
	TellListeners('position', self.bar.key)
end

function Mover:OnEnter()
	self:Paint(true)
	if self.hintFits then self.hint:Show() end
	if self.label:IsShown() then return end

	-- no room for the name, put it in a tooltip
	GameTooltip:SetOwner(self, 'ANCHOR_TOP')
	GameTooltip:SetText(self.bar.label)
	GameTooltip:Show()
end

function Mover:OnLeave()
	if dragging == self then return end

	self:Paint(false)
	self.hint:Hide()
	if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end

function Mover:OnMouseUp(mouseButton)
	if mouseButton ~= 'RightButton' or dragging then return end

	if unlocked then ActionBars.SetMoversUnlocked(false) else ActionBars.SetBarUnlocked(self.bar.key, false) end
end

local function MoverText(mover, size)
	local text = mover:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUI.C.FONT_PATH, 'OUTLINE')
	text:SetIgnoreParentScale(true)
	return text
end

local function CreateMover(bar)
	local mover = Mixin(CreateFrame('Frame', nil, bar.header), Mover)
	mover.bar = bar
	mover:SetAllPoints()
	mover:EnableMouse(true)
	mover:RegisterForDrag('LeftButton')
	mover:Hide()

	mover.fill = mover:CreateTexture(nil, 'BACKGROUND')
	mover.fill:SetAllPoints()
	mover.fill:SetTexture(BUI.C.FALLBACK_TEXTURE)

	mover.label = MoverText(mover, LABEL.size)
	mover.label:SetPoint('CENTER')
	mover.label:SetText(bar.label)
	mover.label:SetTextColor(1, 1, 1)
	mover.hint = MoverText(mover, HINT_SIZE)
	mover.hint:SetPoint('TOP', mover.label, 'BOTTOM', 0, -2)
	mover.hint:SetTextColor(0.85, 0.85, 0.85)
	mover.hint:Hide()

	mover:SetScript('OnSizeChanged', mover.Fit)
	mover:SetScript('OnEnter', mover.OnEnter)
	mover:SetScript('OnLeave', mover.OnLeave)
	mover:SetScript('OnMouseUp', mover.OnMouseUp)
	mover:SetScript('OnDragStart', mover.StartDrag)
	mover:SetScript('OnDragStop', mover.StopDrag)
	return mover
end

local function ShowMover(bar)
	if not bar.forcedShown then
		bar.forcedShown = true
		ActionBars.ForceBarShown(bar)
	end

	-- most people never unlock a thing, so don't build it until they do
	bar.mover = bar.mover or CreateMover(bar)
	bar.mover:Paint(false)
	bar.mover:RefreshHint()
	bar.mover:Lift()
	bar.mover:Fit()
	bar.mover:Show()
end

local function HideMover(bar)
	if bar.mover then bar.mover:Hide() end
	if not bar.forcedShown or InCombatLockdown() then return end

	bar.forcedShown = nil
	if bar.visibility then ActionBars.SetBarActive(bar, ActionBars.GetBarSettings(bar.key).enabled) end
end

function ActionBars.MoversUnlocked()
	return unlocked
end

function ActionBars.BarUnlocked(key)
	return unlocked or unlockedBars[key] == true
end

function ActionBars.RefreshMovers()
	local allowed = BUI.IsModuleEnabled('actionBars') and not inCombat and not InCombatLockdown()
	for _, bar in pairs(ActionBars.bars) do
		if allowed and ActionBars.BarUnlocked(bar.key) and ActionBars.GetBarSettings(bar.key).enabled then
			ShowMover(bar)
		else
			HideMover(bar)
		end
	end
end

function ActionBars.SetBarUnlocked(key, wanted)
	if (unlockedBars[key] == true) == wanted then return end

	unlockedBars[key] = wanted or nil
	if dragging and dragging.bar.key == key and not ActionBars.BarUnlocked(key) then dragging:StopDrag() end
	ActionBars.RefreshMovers()
	TellListeners('barUnlocked', key, wanted)
end

function ActionBars.SetMoversUnlocked(wanted)
	if unlocked == wanted then return end

	unlocked = wanted
	if not wanted then
		wipe(unlockedBars)
		if dragging then dragging:StopDrag() end
	end
	ActionBars.RefreshMovers()
	TellListeners('unlocked', wanted)
end

function ActionBars.OnMoversChanged(key, listener)
	listeners[key] = listener
end

-- this fires a moment before InCombatLockdown turns true, so keep our own flag
BUI.Events:Register('PLAYER_REGEN_DISABLED', 'ActionBars.Movers', function()
	inCombat = true
	if dragging then dragging:StopDrag() end
	ActionBars.RefreshMovers()
end)
BUI.Events:Register('PLAYER_REGEN_ENABLED', 'ActionBars.Movers', function()
	inCombat = false
	ActionBars.RefreshMovers()
end)

EditModeManagerFrame:HookScript('OnShow', function()
	if unlocked or not BUI.IsModuleEnabled('actionBars') then return end

	openedByEditMode = true
	ActionBars.SetMoversUnlocked(true)
end)
EditModeManagerFrame:HookScript('OnHide', function()
	if not openedByEditMode then return end

	openedByEditMode = false
	ActionBars.SetMoversUnlocked(false)
end)
