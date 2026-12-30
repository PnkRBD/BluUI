local _, BUI = ...

local Container = {}
BUI.Power.Container = Container

local Anchor = BUI.Anchor
local Dragging = BUI.Dragging
local Events = BUI.Events
local Pixel = BUI.Pixel
local Shared = BUI.Power.Shared

local EVENT_KEY = 'StackLab'
local MIN_WIDTH = 20
local FRAME_NAMES = {
	primary = 'BUI_PowerBar',
	secondary = 'BUI_SecondaryPower',
	castbar = 'BUI_Castbar_player',
}
local NEW_STACK = {
	enabled = false,
	order = { 'primary', 'secondary', 'castbar' },
	attached = { primary = true, secondary = true, castbar = false },
	gap = 0,
	width = 230,
	matchWidth = true,
	matchAnchorWidth = false,
	castbarMode = 'collapse',
	locked = true,
	posX = 0,
	posY = -220,
	centerHorizontally = true,
	anchorFrame = '',
	anchorPoint = 'BOTTOM',
	anchorOffsetX = 0,
	anchorOffsetY = 0,
}

local stack
-- how far down each bar sits
local tops = {}
local hooked = {}
local lastLayout
-- the stack grows when you cast, these keep the other bars from moving
local fullHeight, idleHeight = 0, 0
-- where the cast bar sits: top, bottom or middle, nil when it doesn't come and go
local castbarSide

local function FrameFor(key) return _G[FRAME_NAMES[key]] end
local function CastbarSettings() return BUI.CastBar.GetSettings('player') end

function Container.GetDB()
	local powerBar = BUI.Power.GetPrimaryDB()
	if not powerBar.stackLab then powerBar.stackLab = CopyTable(NEW_STACK) end
	local settings = powerBar.stackLab
	-- the default profile was exported before these existed
	if not settings.offsets then settings.offsets = { primary = 0, secondary = 0, castbar = 0 } end
	settings.keepSpace = settings.keepSpace or {}
	return settings
end

function Container.IsEnabled()
	return Container.GetDB().enabled
end

function Container.HasMember(key)
	local settings = Container.GetDB()
	return settings.enabled and settings.attached[key] or false
end

-- the cast bar comes and goes, so that one always counts
local function IsUsed(key)
	local frame = FrameFor(key)
	if not frame or not Container.HasMember(key) then return false end
	return frame:IsShown() or key == 'castbar' and CastbarSettings().enabled
end

function Container.HasBars()
	return ContainsIf(Container.GetDB().order, IsUsed)
end

Container.QueueRelayout = BUI.Dispatcher.New(function() Container.Relayout() end)

local function MemberKey(frame)
	if not stack or not stack:IsShown() then return nil end
	for key in pairs(FRAME_NAMES) do
		if frame == FrameFor(key) and Container.HasMember(key) then return key end
	end
end

local function StackWidth(settings)
	return Anchor.GetAnchorWidth(stack, settings) or Pixel.Scale(settings.width)
end

-- the icon hangs off the left of the cast bar and isn't part of its width
local function IconWidth(frame)
	return frame._castbarIconWidth or 0
end

local function PlaceCastbar(frame, settings, top)
	local iconWidth = IconWidth(frame)
	if not settings.matchWidth then return frame:SetPoint('TOP', stack, 'TOP', iconWidth / 2, top) end
	frame:SetWidth(math.max(Pixel.Scale(MIN_WIDTH), StackWidth(settings) - iconWidth))
	frame:SetPoint('TOPRIGHT', stack, 'TOPRIGHT', 0, top)
end

-- Anchor asks this first for every frame it places, false means it's not ours
function Container.PlaceMember(frame)
	local key = MemberKey(frame)
	if not key then return false end
	local top = tops[key] or 0
	frame:ClearAllPoints()
	if key == 'castbar' then
		PlaceCastbar(frame, Container.GetDB(), top)
	else
		frame:SetPoint('TOP', stack, 'TOP', 0, top)
	end
	frame._anchorTarget = stack
	frame._isAnchored = true
	return true
end

-- nil when it's not in the stack, false when it is but keeps a width of its own
function Container.GetMemberWidth(frame)
	if not MemberKey(frame) then return nil end
	local settings = Container.GetDB()
	return settings.matchWidth and StackWidth(settings)
end

-- the cast bar had its own setting before the others could do it
local function KeepsSpace(settings, key)
	if key == 'castbar' then return settings.castbarMode == 'hold' end
	return settings.keepSpace[key]
end

local function IsBarOn(key)
	if key == 'castbar' then return CastbarSettings().enabled end
	return (key == 'primary' and BUI.Power.GetPrimaryDB() or BUI.Power.GetSecondaryDB()).enabled
end

local function TakesSpace(key, settings)
	local frame = FrameFor(key)
	if not frame or not settings.attached[key] then return false end
	return IsBarOn(key) and (KeepsSpace(settings, key) or frame:IsShown())
end

local function MemberHeight(key)
	local frame = FrameFor(key)
	if key == 'castbar' and not frame:IsShown() then return Pixel.ScaleEven(CastbarSettings().height) end
	return frame:GetHeight()
end

local function MemberBorder(key)
	local settings = key == 'castbar' and CastbarSettings() or key == 'secondary' and BUI.Power.GetSecondaryDB() or BUI.Power.GetPrimaryDB()
	return Pixel.Scale(Pixel.ClampBorder(settings.borderSize))
end

-- gives the height and the bars that take up space, top to bottom
local function Measure(settings, skipCastbar)
	local gap = Pixel.Scale(settings.gap)
	local placed, spots = {}, {}
	local y, highest, lowest = 0, 0, 0
	for _, key in ipairs(settings.order) do
		if TakesSpace(key, settings) and not (skipCastbar and key == 'castbar') then
			local previous = placed[#placed]
			if previous then
				y = y - gap
				-- touching bars share one border
				if gap == 0 then y = y + math.min(MemberBorder(previous), MemberBorder(key)) end
			end
			local top = y + Pixel.Scale(settings.offsets[key])
			y = y - MemberHeight(key)
			highest = math.max(highest, top)
			lowest = math.min(lowest, top - MemberHeight(key))
			spots[key] = top
			placed[#placed + 1] = key
		elseif settings.attached[key] and FrameFor(key) then
			-- hidden ones wait where they'd come in
			spots[key] = #placed > 0 and y - gap or y
		end
	end
	for key, top in pairs(spots) do spots[key] = top - highest end
	return highest - math.min(lowest, y), placed, spots
end

local function OnMemberVisibility(frame)
	local settings, key = Container.GetDB(), hooked[frame]
	if not Container.HasMember(key) or KeepsSpace(settings, key) then return end
	Container.Relayout()
end

local function HookMembers(settings)
	for key in pairs(FRAME_NAMES) do
		local frame = FrameFor(key)
		if frame and not hooked[frame] and (key ~= 'castbar' or settings.attached.castbar) then
			hooked[frame] = key
			frame:HookScript('OnShow', OnMemberVisibility)
			frame:HookScript('OnHide', OnMemberVisibility)
			frame:HookScript('OnSizeChanged', Container.QueueRelayout)
		end
	end
end

local function PlaceFree(settings)
	local x, y = Pixel.Scale(settings.centerHorizontally and 0 or settings.posX), Pixel.Scale(settings.posY)
	stack:ClearAllPoints()
	if castbarSide == 'top' then
		stack:SetPoint('BOTTOM', UIParent, 'CENTER', x, y - idleHeight / 2)
	elseif castbarSide then
		stack:SetPoint('TOP', UIParent, 'CENTER', x, y + idleHeight / 2)
	else
		stack:SetPoint('CENTER', UIParent, 'CENTER', x, y)
	end
	stack._anchorTarget = nil
	stack._isAnchored = false
end

-- hung by its middle it would grow both ways
local function AnchorShift(settings)
	local point, growth = settings.anchorPoint, (fullHeight - idleHeight) / 2
	if point:find('TOP') or point:find('BOTTOM') then return 0 end
	return castbarSide == 'top' and growth or castbarSide == 'bottom' and -growth or 0
end

function Container.PlaceStack()
	local settings = Container.GetDB()
	if settings.anchorFrame == '' then return PlaceFree(settings) end

	local offsetY = settings.anchorOffsetY + AnchorShift(settings)
	Anchor.ApplyPosition(stack, setmetatable({ anchorOffsetY = offsetY }, { __index = settings }))
end

-- saved as the middle of the stack while you're not casting
local function SaveFreeSpot(settings, x, y)
	-- centered ones only move up and down
	if Anchor.HoldsCenter(settings) then x = 0 end
	local growth = (fullHeight - idleHeight) / 2
	if castbarSide then y = castbarSide == 'top' and y - growth or y + growth end
	settings.posX, settings.posY = x, y
end

local function OnDrop()
	local settings = Container.GetDB()
	local x, y = Dragging.GetCenterOffset(stack)
	local offsetX, offsetY = Anchor.SaveDragOffsets(stack, settings)
	if offsetX then
		settings.anchorOffsetX = BUI.Round(offsetX)
		settings.anchorOffsetY = BUI.Round(offsetY - AnchorShift(settings))
	else
		SaveFreeSpot(settings, x, y)
	end
	Container.PlaceStack()
end

-- a secure frame anchored to the stack locks it in combat
local function IsLockedDown()
	return stack and InCombatLockdown() and stack:IsProtected()
end

local function ShowStack()
	if IsLockedDown() then return end
	if stack then return stack:Show() end
	stack = CreateFrame('Frame', 'BUI_StackLab', UIParent)
	stack:SetSize(Pixel.Scale(230), Pixel.Scale(30))
	stack:SetFrameStrata('LOW')
	Shared.MakeDraggable(stack, function() return Container.GetDB().locked end, OnDrop, function() Container.SetLocked(true) end)
end

local function MeasureHeights(settings, height, placed)
	fullHeight = #placed > 0 and math.max(height, 1) or Pixel.Scale(20)
	idleHeight = fullHeight
	castbarSide = nil
	local index = tIndexOf(placed, 'castbar')
	if not index or KeepsSpace(settings, 'castbar') or #placed == 1 then return end
	castbarSide = index == 1 and 'top' or index == #placed and 'bottom' or 'middle'
	idleHeight = math.max(Measure(settings, true), 1)
end

local function VisibleWidth(settings)
	if settings.matchWidth then return StackWidth(settings) end
	local width = 0
	for key in pairs(tops) do
		local frame = FrameFor(key)
		width = math.max(width, frame:GetWidth() + (key == 'castbar' and IconWidth(frame) or 0))
	end
	return width
end

local function PlaceMembers()
	for key in pairs(tops) do Container.PlaceMember(FrameFor(key)) end
end

-- things anchored to the stack only need to know when it really changed
local function TellAnchors(settings, width, height)
	local layout = ('%.1f|%.1f'):format(width, height)
	for _, key in ipairs(settings.order) do layout = layout .. '|' .. (tops[key] and ('%.1f'):format(tops[key]) or '') end
	if layout == lastLayout then return end
	lastLayout = layout
	Anchor.OnAnchorSizeChanged()
end

function Container.Relayout()
	local settings = Container.GetDB()
	local isLockedDown = IsLockedDown()
	if isLockedDown then Events:AfterCombat(Container.Relayout, 'Power.Container relayout') end
	if not settings.enabled then
		if stack and not isLockedDown then stack:Hide() end
		return
	end

	ShowStack()
	HookMembers(settings)
	local height, placed, spots = Measure(settings)
	tops = spots
	if isLockedDown then return PlaceMembers() end

	MeasureHeights(settings, height, placed)
	Container.PlaceStack()
	local width = VisibleWidth(settings)
	stack:SetSize(math.max(width, Pixel.Scale(MIN_WIDTH)), fullHeight)
	PlaceMembers()
	TellAnchors(settings, width, height)
end

local function RestyleMembers()
	BUI.Power.ReapplyAll()
	local player = BUI.UnitFrames.player
	if player then BUI.CastBar.Apply(player) end
end

function Container.ApplyAll()
	if not Container.IsEnabled() then return end
	ShowStack()
	RestyleMembers()
	Container.Relayout()
end

-- the stack can be a different one now, or gone
function Container.Reload()
	lastLayout = nil
	if Container.IsEnabled() then return Container.ApplyAll() end
	Container.Relayout()
	RestyleMembers()
	Anchor.OnAnchorSizeChanged()
end

function Container.SetEnabled(isOn)
	Container.GetDB().enabled = isOn
	Container.Reload()
end

-- what 'Power bar' means when you anchor something to it
function Container.AnchorFrame()
	if stack and Container.IsEnabled() then return stack end
	local primary, secondary = FrameFor('primary'), FrameFor('secondary')
	if primary and primary:IsShown() then return primary end
	if secondary and secondary:IsShown() then return secondary end
	return primary or secondary
end

function Container.SetLocked(locked)
	Container.GetDB().locked = locked
	if stack then Dragging.SetLocked(stack, locked) end
	BUI.NotifyModuleChange('powerStack')
end

local function RelayoutSoon()
	if Container.IsEnabled() or (stack and stack:IsShown()) then Container.QueueRelayout() end
end

local shownForm

local function OnForm()
	local form = GetShapeshiftFormID()
	if form == shownForm then return end
	shownForm = form
	RelayoutSoon()
end

Events:OnLogin(EVENT_KEY, function()
	Anchor.RegisterCallback(EVENT_KEY, function()
		local settings = Container.GetDB()
		if stack and settings.enabled and settings.anchorFrame ~= '' then Container.QueueRelayout() end
	end)
	if BUI.ClassPowers.IsDruid() then
		Events:Register('UPDATE_SHAPESHIFT_FORM', EVENT_KEY, OnForm)
		Events:Register('UPDATE_SHAPESHIFT_FORMS', EVENT_KEY, RelayoutSoon)
		Events:RegisterUnit('UNIT_DISPLAYPOWER', 'player', EVENT_KEY, RelayoutSoon)
	end
	C_Timer.After(0.3, Container.ApplyAll)
end)
