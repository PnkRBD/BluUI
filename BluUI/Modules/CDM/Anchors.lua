local _, BUI = ...

local ipairs, pairs, wipe = ipairs, pairs, wipe

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Widget = LibStub('BUILib').Widget
local EditModeOverride = LibStub('LibEditModeOverride-1.0')

local NAMES = {
	essential = 'BUI_EssentialCooldownViewer',
	utility = 'BUI_UtilityCooldownViewer',
	buffs = 'BUI_BuffCooldownViewer',
}
local SAVE_DELAY = 1
-- half a unit off still counts as the same spot
local CLOSE_ENOUGH = 0.5

local Anchors = {}
CDM.Anchors = Anchors

local function WantedSpot(settings)
	return settings.centerHorizontally and 0 or settings.positionX, settings.positionY
end

-- by its corner, or an odd width ends up between two pixels
local function PlaceFree(anchor, x, y)
	local pixel = Pixel.PixelSize(1)
	local centerX, centerY = UIParent:GetCenter()
	anchor._anchorTarget = nil
	local halfWidth, halfHeight = anchor._layoutW / 2, anchor._layoutH / 2
	local left = Widget.SnapX(centerX + x - halfWidth, pixel) - centerX
	local top = Widget.SnapY(centerY + y + halfHeight, pixel) - centerY
	anchor._snappedCenterX, anchor._snappedCenterY = left + halfWidth, top - halfHeight

	if anchor.placedLeft == left and anchor.placedTop == top then return end
	anchor.placedLeft, anchor.placedTop = left, top
	anchor:ClearAllPoints()
	anchor:SetPoint('TOPLEFT', UIParent, 'CENTER', left, top)
end

function CDM.ApplyAnchorPosition(key)
	local anchor = Anchors[key]
	if not anchor then return end

	local settings = CDM.GetSettings(key)
	local target = BUI.ResolveAnchorFrame(settings.anchorFrame)
	if target then
		anchor.placedLeft, anchor.placedTop = nil, nil
		if BUI.Anchor.ApplyPosition(anchor, settings) then
			anchor.wasAttached = true
			return
		end
	elseif anchor.wasAttached and settings.anchorFrame ~= '' then
		-- its frame went away, stay where we are
		return
	end
	PlaceFree(anchor, WantedSpot(settings))
end

function CDM.CreateAnchor(key)
	local settings = CDM.GetSettings(key)
	local width, height, spacing = Pixel.Scale(settings.iconWidth), Pixel.Scale(settings.iconHeight), Pixel.Scale(settings.spacing)
	local columns = settings.iconsPerRow > 0 and settings.iconsPerRow or 8

	local anchor = CreateFrame('Frame', NAMES[key], UIParent)
	anchor:SetFrameStrata('MEDIUM')
	anchor._cachedScaledW, anchor._cachedScaledH, anchor._cachedScaledSpacing = width, height, spacing
	anchor._layoutW, anchor._layoutH = columns * width + (columns - 1) * spacing, height
	anchor._topEdgeOffset, anchor._bottomEdgeOffset, anchor._row1CenterOffsetX = 0, 0, 0
	anchor:SetSize(anchor._layoutW, anchor._layoutH)
	Anchors[key] = anchor
	CDM.ApplyAnchorPosition(key)
end

-- Blizzard's own frame goes along in Edit Mode, last spot we know it has
local savedSpots = {}
local waiting = {}
local timers = {}

local function IsSavedAt(viewer, x, y)
	local systemInfo = viewer.systemInfo
	if not systemInfo or systemInfo.isInDefaultPosition then return false end
	local saved = systemInfo.anchorInfo
	return saved ~= nil and saved.point == 'CENTER' and saved.relativeTo == 'UIParent' and saved.relativePoint == 'CENTER'
		and math.abs(saved.offsetX - x) < CLOSE_ENOUGH and math.abs(saved.offsetY - y) < CLOSE_ENOUGH
end

local function MoveInLayout(viewer, x, y)
	EditModeOverride:LoadLayouts()
	if not EditModeOverride:CanEditActiveLayout() or not EditModeOverride:HasEditModeSettings(viewer) then return false end
	EditModeOverride:ReanchorFrame(viewer, 'CENTER', UIParent, 'CENTER', x, y)
	return true
end

-- true when the layout has to be written
local function SaveSpot(key)
	local viewer, saved = CDM.Viewer(key), savedSpots[key]
	local x, y = WantedSpot(CDM.GetSettings(key))
	if saved and saved.x == x and saved.y == y then return false end

	local isThere = IsSavedAt(viewer, x, y)
	if not isThere and not MoveInLayout(viewer, x, y) then return false end
	savedSpots[key] = { x = x, y = y }
	return not isThere
end

local function SaveWaiting()
	if InCombatLockdown() then return BUI.Events:AfterCombat(SaveWaiting, 'CDM.EditModeSave') end
	if not EditModeOverride:IsReady() or EditModeManagerFrame:IsShown() then return end

	local changed = false
	for key in pairs(waiting) do changed = SaveSpot(key) or changed end
	wipe(waiting)
	if changed then EditModeOverride:SaveOnly() end
end

function CDM.SaveToEditModeLayout(key)
	if not CDM.IsViewerEnabled(key) then return end
	waiting[key] = true
	BUI.Tools.ReplaceTimer(timers, 'save', SAVE_DELAY, SaveWaiting)
end

function CDM.ForgetEditModeAnchors()
	wipe(savedSpots)
end

function CDM.ApplyAllPositions()
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		CDM.ApplyAnchorPosition(key)
		CDM.SaveToEditModeLayout(key)
	end
end

function CDM.ApplyPosition(key)
	CDM.ApplyAnchorPosition(key)
	CDM.SaveToEditModeLayout(key)
	CDM.MarkLayoutDirty(key)
	if key == 'buffs' then CDM.RefreshBuffsPreview() end
end

function CDM.OnCenterHorizontallyChanged(key, enabled)
	local settings = CDM.GetSettings(key)
	settings.centerHorizontally = enabled
	if enabled then settings.positionX = 0 end

	CDM.ApplyPosition(key)
	if key == 'buffs' then CDM.RefreshAll(true) end
end
