local _, BUI = ...

local Minimap = {}
BUI.Minimap = Minimap

local Pixel = BUI.Pixel
local Events = BUI.Events
local WoWMinimap = _G.Minimap
local LDBIcon = LibStub('LibDBIcon-1.0')

local SQUARE_MASK = BUI.C.FALLBACK_TEXTURE
local SCREEN_OFFSET = -20

Minimap.ACROSS = { saved = 'minimapScreenX', touches = 'minimapTouchesX', low = 'LEFT', high = 'RIGHT', ScreenSize = UIParent.GetWidth }
Minimap.DOWN = { saved = 'minimapScreenY', touches = 'minimapTouchesY', low = 'BOTTOM', high = 'TOP', ScreenSize = UIParent.GetHeight }

local border, unlockOverlay
local started = false

-- Blizzard's icons tell their parent to lay itself out, a plain frame can't
local attic = CreateFrame('Frame', nil, nil, 'ResizeLayoutFrame')
attic:Hide()
Minimap.attic = attic

local function Settings()
	return BUI.GetDB().interface
end

-- switched on but not reloaded yet still counts as off
function Minimap.IsLive()
	return started and BUI.IsModuleEnabled('minimap')
end

function Minimap.Park(element, keepParent)
	element:Hide()
	element:SetAlpha(0)
	if not keepParent then element:SetParent(attic) end
end

local function HideBlizzardParts()
	local cluster = _G.MinimapCluster
	for _, part in ipairs({
		_G.MinimapBackdrop, _G.MinimapZoneText, _G.GameTimeFrame, _G.TimeManagerClockButton, _G.AddonCompartmentFrame,
		cluster.ZoneTextButton, cluster.Tracking, cluster.InstanceDifficulty, WoWMinimap.ZoomHitArea,
	}) do
		Minimap.Park(part)
	end

	for _, zoom in ipairs({ WoWMinimap.ZoomIn, WoWMinimap.ZoomOut }) do
		Minimap.Park(zoom, true)
		zoom:EnableMouse(false)
	end

	cluster.IndicatorFrame.MailFrame:SetParent(attic)
	cluster.IndicatorFrame.CraftingOrderFrame:SetParent(attic)

	cluster:EnableMouse(false)
	for _, parent in ipairs({ cluster, cluster.MinimapContainer }) do
		for _, child in ipairs({ parent:GetChildren() }) do Minimap.Park(child, true) end
	end
end

local function CreateBorder()
	border = CreateFrame('Frame', 'BUI_MinimapBackdrop', UIParent)
	border:SetFrameStrata('BACKGROUND')
	border:SetFrameLevel(0)
	border:Hide()

	local fill = border:CreateTexture(nil, 'BACKGROUND')
	fill:SetAllPoints()
	fill:SetColorTexture(0, 0, 0, 1)
end

local function UpdateBorder()
	local width = Pixel.Scale(Settings().minimapBorderWidth)
	local wasShown = border:IsShown()
	border:ClearAllPoints()
	border:SetPoint('TOPLEFT', WoWMinimap, 'TOPLEFT', -width, width)
	border:SetPoint('BOTTOMRIGHT', WoWMinimap, 'BOTTOMRIGHT', width, -width)
	border:SetShown(width > 0)

	-- the text bar hangs off the border when there is one
	if border:IsShown() ~= wasShown then BUI.Datatext.AnchorMinimapBar() end
end

local function ApplyShape()
	WoWMinimap:SetMaskTexture(SQUARE_MASK)
	_G.MinimapCompassTexture:Hide()
	WoWMinimap:SetArchBlobRingScalar(0)
	WoWMinimap:SetArchBlobRingAlpha(0)
	WoWMinimap:SetQuestBlobRingScalar(0)
	WoWMinimap:SetQuestBlobRingAlpha(0)

	-- other addons ask this before they drop pins on the map
	_G.GetMinimapShape = function() return 'SQUARE' end

	local hybrid = _G.HybridMinimap
	if not hybrid then return end

	hybrid.MapCanvas:SetUseMaskTexture(false)
	hybrid.CircleMask:SetTexture(SQUARE_MASK)
	hybrid.MapCanvas:SetUseMaskTexture(true)
end

local function ReparentMinimap()
	WoWMinimap:SetFrameStrata('LOW')
	WoWMinimap:SetFrameLevel(2)
	WoWMinimap:SetFixedFrameStrata(true)
	WoWMinimap:SetFixedFrameLevel(true)
	WoWMinimap:SetParent(UIParent)
end

function Minimap.GetSizePixels()
	return BUI.Round(WoWMinimap:GetWidth() / Pixel.PixelSizeFor(WoWMinimap, 1))
end

local function FullSizePixels()
	return WoWMinimap:GetWidth() / Pixel.PixelSizeFor(WoWMinimap:GetParent(), 1)
end

function Minimap.SizePixelsAt(scale)
	return BUI.Round(FullSizePixels() * scale / 100)
end

-- whole pixels, or the right side ends up half a pixel off
local function MapScale()
	return Minimap.SizePixelsAt(Settings().minimapScale) / FullSizePixels()
end

-- nobody has one saved until they pick it
function Minimap.GetSpot()
	return Settings().minimapSpot or 'TOPRIGHT'
end

-- the side of the screen it counts from, nil is from the middle
function Minimap.WallOf(axis)
	local spot = Minimap.GetSpot()
	return spot:match(axis.low) or spot:match(axis.high)
end

-- the border, the text bar or the icons, whatever sticks out of the map the most
local function ReachOf(side)
	local width = Pixel.Scale(Settings().minimapBorderWidth)
	return math.max(width, BUI.MinimapIconBars.Reach(side), BUI.Datatext.MapReach(side, width))
end

local function WallGap(side)
	return ReachOf(side) + Pixel.PixelSize(1)
end

-- a drag stops one pixel from the edge, only the slider goes closer
function Minimap.GetRange(axis)
	local room = axis.ScreenSize(UIParent) - WoWMinimap:GetWidth() * MapScale()
	local lowGap, highGap = WallGap(axis.low), WallGap(axis.high)
	if Minimap.WallOf(axis) then return Pixel.PixelSize(1), room - lowGap - highGap + Pixel.PixelSize(1) end
	return lowGap - room / 2, room / 2 - highGap
end

local function KeepOnScreen(axis, distance)
	return math.clamp(Pixel.Snap(distance), Minimap.GetRange(axis))
end

local function Direction(axis)
	return Minimap.WallOf(axis) == axis.high and -1 or 1
end

-- the map's own scale counts in its offsets
local function ToOffset(axis, distance)
	local wall = Minimap.WallOf(axis)
	if wall then distance = distance + ReachOf(wall) end
	return distance * Direction(axis) / MapScale()
end

local function FromOffset(axis, offset)
	local wall = Minimap.WallOf(axis)
	local distance = offset * Direction(axis) * MapScale()
	return wall and distance - ReachOf(wall) or distance
end

-- 0 touches the edge, or is dead center
function Minimap.GetDistance(axis)
	if Settings()[axis.touches] then return 0 end
	return KeepOnScreen(axis, FromOffset(axis, Settings()[axis.saved] or SCREEN_OFFSET))
end

local function GetDistances()
	return Minimap.GetDistance(Minimap.ACROSS), Minimap.GetDistance(Minimap.DOWN)
end

local function PlaceMap(across, down)
	local spot = Minimap.GetSpot()
	WoWMinimap:ClearAllPoints()
	BUI.Anchor.PlaceOnPixels(WoWMinimap, spot, UIParent, spot, ToOffset(Minimap.ACROSS, across), ToOffset(Minimap.DOWN, down))
end

function Minimap.ApplyPosition()
	if not Minimap.IsLive() then return end

	Pixel.SetScale(WoWMinimap, MapScale())
	PlaceMap(GetDistances())
	UpdateBorder()
	BUI.Datatext.AnchorMinimapBar()
end

-- 0 used to be one pixel off, so a saved 0 still is and touching has its own switch.
-- both stay at the edge no matter what the border or the bars do later
local function SaveDistance(axis, distance)
	local settings, wall = Settings(), Minimap.WallOf(axis)
	local isAtEdge = wall and distance <= Pixel.PixelSize(1)
	settings[axis.touches] = wall and distance == 0 or nil
	settings[axis.saved] = (isAtEdge or distance == 0) and 0 or ToOffset(axis, distance)
end

function Minimap.SetDistance(axis, distance)
	SaveDistance(axis, distance)
	Minimap.ApplyPosition()
end

local function SetDistances(across, down)
	SaveDistance(Minimap.ACROSS, across)
	SaveDistance(Minimap.DOWN, down)
	Minimap.ApplyPosition()
end

-- edit mode counts right and up, no matter which wall it's at. the + 0 is for -0
function Minimap.GetOffset()
	local across, down = GetDistances()
	return across * Direction(Minimap.ACROSS) + 0, down * Direction(Minimap.DOWN) + 0
end

function Minimap.SetOffset(x, y)
	SetDistances(x * Direction(Minimap.ACROSS), y * Direction(Minimap.DOWN))
end

local function HomeOf(axis)
	return Minimap.WallOf(axis) and Pixel.PixelSize(1) or 0
end

function Minimap.SetSpot(spot)
	Settings().minimapSpot = spot
	SetDistances(HomeOf(Minimap.ACROSS), HomeOf(Minimap.DOWN))
end

-- a new size or border stays as far from the edge as the old one
function Minimap.SetSizePixels(pixels)
	local across, down = GetDistances()
	Settings().minimapScale = pixels / FullSizePixels() * 100
	SetDistances(across, down)
end

function Minimap.SetBorderWidth(width)
	local across, down = GetDistances()
	Settings().minimapBorderWidth = width
	SetDistances(across, down)
	if Minimap.IsLive() then BUI.MinimapIconBars.Refresh() end
end

function Minimap.ToggleRotation(enabled)
	C_CVar.SetCVar('rotateMinimap', enabled and '1' or '0')
end

-- the side of the map with the most screen left
function Minimap.TipSide()
	local _, middle = WoWMinimap:GetCenter()
	return middle * WoWMinimap:GetEffectiveScale() < UIParent:GetHeight() * UIParent:GetEffectiveScale() / 2 and 'TOP' or 'BOTTOM'
end

-- everything you point at around the map opens in this one spot, in the corner and off the map
function Minimap.PlaceTip(tip)
	local middle = WoWMinimap:GetCenter()
	local isRight = middle * WoWMinimap:GetEffectiveScale() > UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2
	local wall, side = isRight and 'RIGHT' or 'LEFT', Minimap.TipSide()
	local scale = UIParent:GetEffectiveScale() / tip:GetEffectiveScale()
	local across, down = ReachOf(wall) * scale, WallGap(side) * scale
	tip:ClearAllPoints()
	if side == 'BOTTOM' then
		tip:SetPoint('TOP' .. wall, WoWMinimap, 'BOTTOM' .. wall, isRight and across or -across, -down)
	else
		tip:SetPoint('BOTTOM' .. wall, WoWMinimap, 'TOP' .. wall, isRight and across or -across, down)
	end
end

-- most addon buttons come from a library with its own tooltip, and the queue eye opens its own window
function Minimap.TooltipByMap(owner)
	if owner == QueueStatusButton then return Minimap.PlaceTip(QueueStatusFrame) end
	for _, tip in ipairs({ GameTooltip, LDBIcon.tooltip }) do
		if tip:IsShown() and tip:GetOwner() == owner then Minimap.PlaceTip(tip) end
	end
end

local function DragDistance(axis, start, moved)
	local distance = start + moved * Direction(axis)
	-- touching stays touching until you pull it away
	if start == 0 and Minimap.WallOf(axis) and distance < Pixel.PixelSize(1) then return 0 end
	return KeepOnScreen(axis, distance)
end

local function MakeDraggable(overlay)
	local startAcross, startDown, startCursorX, startCursorY, across, down

	local function DragMap()
		local cursorX, cursorY = GetCursorPosition()
		local uiScale = UIParent:GetEffectiveScale()
		across = DragDistance(Minimap.ACROSS, startAcross, (cursorX - startCursorX) / uiScale)
		down = DragDistance(Minimap.DOWN, startDown, (cursorY - startCursorY) / uiScale)
		PlaceMap(across, down)
	end

	overlay:RegisterForDrag('LeftButton')
	overlay:SetScript('OnDragStart', function()
		startAcross, startDown = GetDistances()
		across, down = startAcross, startDown
		startCursorX, startCursorY = GetCursorPosition()
		overlay:SetScript('OnUpdate', DragMap)
	end)
	overlay:SetScript('OnDragStop', function()
		overlay:SetScript('OnUpdate', nil)
		SetDistances(across, down)
	end)
end

local function CreateUnlockOverlay()
	unlockOverlay = CreateFrame('Frame', 'BUI_MinimapUnlock', WoWMinimap, 'BackdropTemplate')
	unlockOverlay:SetAllPoints()
	unlockOverlay:SetFrameStrata('TOOLTIP')
	unlockOverlay:SetFrameLevel(500)
	Pixel.SetTemplate(unlockOverlay, 0.1, 0.6, 0.1, 0.3, 0.1, 0.8, 0.1, 1)
	unlockOverlay:EnableMouse(true)

	local label = unlockOverlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(label, 11, BUI.GetGlobalFont())
	label:SetPoint('CENTER')
	label:SetText('Drag to Reposition\nRight-Click to Lock')
	label:SetJustifyH('CENTER')

	MakeDraggable(unlockOverlay)
	unlockOverlay:SetScript('OnMouseUp', function(_, button)
		if button ~= 'RightButton' then return end

		Minimap.ToggleUnlock(false)
		BUI.NotifyModuleChange('minimapLock')
	end)
	-- locked halfway through a drag
	unlockOverlay:SetScript('OnHide', function() unlockOverlay:SetScript('OnUpdate', nil) end)
end

function Minimap.IsUnlocked()
	return unlockOverlay and unlockOverlay:IsShown()
end

function Minimap.ToggleUnlock(unlock)
	if not unlockOverlay then
		if not unlock then return end
		CreateUnlockOverlay()
	end
	unlockOverlay:SetShown(unlock)
end

function Minimap.ApplySettings()
	Minimap.RefreshClock()
	Minimap.RefreshZoneText()
	Minimap.RefreshDifficulty()
end

-- it borrows the map for its own full screen view
local function WatchFarmHud()
	local farmHud = _G.FarmHud
	if not farmHud then return end

	farmHud:HookScript('OnShow', function()
		if not Minimap.IsLive() then return end
		border:Hide()
		WoWMinimap:SetMaskTexture('Textures\\MinimapMask')
	end)
	farmHud:HookScript('OnHide', function()
		if not Minimap.IsLive() then return end
		UpdateBorder()
		ApplyShape()
	end)
end

local function StartOnce()
	if started then return end
	started = true

	CreateBorder()
	Minimap.WatchBanner()
	Minimap.WatchIndicators()
	BUI.MinimapFlyout.Create()
	BUI.AddonButtons.Watch()
	BUI.MinimapMenu.Create()

	WoWMinimap:HookScript('OnSizeChanged', function()
		if not Minimap.IsLive() then return end
		UpdateBorder()
		BUI.MinimapIconBars.Refresh()
	end)

	Events:Register('PLAYER_ENTERING_WORLD', 'MinimapDeferred', function()
		if not Minimap.IsLive() then return end
		Minimap.RefreshIndicators()
		UpdateBorder()
	end)
	-- Edit Mode resets the spots up here
	Events:Register('EDIT_MODE_LAYOUTS_UPDATED', 'MinimapEditMode', Minimap.RefreshIndicators)
	EditModeManagerFrame:HookScript('OnHide', Minimap.RefreshIndicators)
	Events:Register('DISPLAY_SIZE_CHANGED', 'MinimapResolution', Minimap.ApplyPosition)

	WatchFarmHud()
	EventUtil.ContinueOnAddOnLoaded('Blizzard_HybridMinimap', function()
		if Minimap.IsLive() then ApplyShape() end
	end)
end

function Minimap.Initialize()
	StartOnce()

	ReparentMinimap()
	HideBlizzardParts()
	ApplyShape()
	WoWMinimap:EnableMouseWheel(true)
	Minimap.ApplyPosition()
	Minimap.ToggleRotation(Settings().rotateMinimap)

	BUI.AddonButtons.Start()
	Minimap.ApplySettings()
	Minimap.RefreshIndicators()
end

Pixel.OnScaleChange('Minimap', function()
	if Minimap.IsLive() then UpdateBorder() end
end)
Events:OnLogin('Minimap', Minimap.Initialize, 'minimap')
