local _, BUI = ...

local Minimap = {}
BUI.Minimap = Minimap

local Pixel = BUI.Pixel
local Events = BUI.Events
local WoWMinimap = _G.Minimap

local SQUARE_MASK = BUI.C.FALLBACK_TEXTURE
local SCREEN_OFFSET = -20
local TOOLTIP_GAP = 2
local EDGE_ROOM = 5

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

function Minimap.GetPosition()
	local settings = Settings()
	return settings.minimapScreenX or SCREEN_OFFSET, settings.minimapScreenY or SCREEN_OFFSET
end

function Minimap.ApplyPosition()
	if not Minimap.IsLive() then return end

	local x, y = Minimap.GetPosition()
	Pixel.SetScale(WoWMinimap, Settings().minimapScale / 100)
	WoWMinimap:ClearAllPoints()
	BUI.Anchor.PlaceOnPixels(WoWMinimap, 'TOPRIGHT', UIParent, 'TOPRIGHT', x, y)
	UpdateBorder()
	BUI.Datatext.AnchorMinimapBar()
end

function Minimap.SetPositionX(x)
	Settings().minimapScreenX = x
	Minimap.ApplyPosition()
end

function Minimap.SetPositionY(y)
	Settings().minimapScreenY = y
	Minimap.ApplyPosition()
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

function Minimap.SetSizePixels(pixels)
	Settings().minimapScale = pixels / FullSizePixels() * 100
	Minimap.ApplyPosition()
end

function Minimap.SetBorderWidth(width)
	Settings().minimapBorderWidth = width
	if not Minimap.IsLive() then return end

	UpdateBorder()
	BUI.MinimapIconBars.Refresh()
end

function Minimap.ToggleRotation(enabled)
	C_CVar.SetCVar('rotateMinimap', enabled and '1' or '0')
end

local function MapEdge(below)
	local edge = border:IsShown() and border or WoWMinimap
	local textBar = _G.BUI_DatatextMinimap
	if not textBar or not textBar:IsShown() then return edge end

	local textScale, edgeScale = textBar:GetEffectiveScale(), edge:GetEffectiveScale()
	local sticksOut
	if below then
		sticksOut = textBar:GetBottom() * textScale < edge:GetBottom() * edgeScale
	else
		sticksOut = textBar:GetTop() * textScale > edge:GetTop() * edgeScale
	end
	return sticksOut and textBar or edge
end

-- tooltips go beside the map, not on top of it
function Minimap.TooltipByMap(owner)
	if not GameTooltip:IsShown() or GameTooltip:GetOwner() ~= owner then return end

	local _, middle = WoWMinimap:GetCenter()
	local mapIsLow = middle * WoWMinimap:GetEffectiveScale() < UIParent:GetTop() * UIParent:GetEffectiveScale() / 2
	GameTooltip:ClearAllPoints()
	if mapIsLow then
		GameTooltip:SetPoint('BOTTOM', MapEdge(false), 'TOP', 0, TOOLTIP_GAP)
	else
		GameTooltip:SetPoint('TOP', MapEdge(true), 'BOTTOM', 0, -TOOLTIP_GAP)
	end
end

local function MakeDraggable(overlay)
	local startX, startY, startCursorX, startCursorY

	local function DragMap()
		local cursorX, cursorY = GetCursorPosition()
		local uiScale = UIParent:GetEffectiveScale()
		local mapSize = WoWMinimap:GetWidth() * Settings().minimapScale / 100
		local x = startX + (cursorX - startCursorX) / uiScale
		local y = startY + (cursorY - startCursorY) / uiScale

		WoWMinimap:ClearAllPoints()
		WoWMinimap:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT',
			math.clamp(x, mapSize + EDGE_ROOM - GetScreenWidth(), 0),
			math.clamp(y, mapSize + EDGE_ROOM - GetScreenHeight(), 0))
	end

	overlay:RegisterForDrag('LeftButton')
	overlay:SetScript('OnDragStart', function()
		startX, startY = Minimap.GetPosition()
		startCursorX, startCursorY = GetCursorPosition()
		overlay:SetScript('OnUpdate', DragMap)
	end)
	overlay:SetScript('OnDragStop', function()
		overlay:SetScript('OnUpdate', nil)

		local settings = Settings()
		local _, _, _, x, y = WoWMinimap:GetPoint()
		settings.minimapScreenX, settings.minimapScreenY = x, y
		Minimap.ApplyPosition()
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
