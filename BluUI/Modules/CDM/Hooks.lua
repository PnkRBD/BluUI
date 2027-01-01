local _, BUI = ...

local ipairs, wipe = ipairs, wipe

local CDM = BUI.CDM
local IsSecret = BUI.Tools.IsSecretValue
local FrameData, GetFrameData = CDM.FrameData, CDM.GetFrameData

function CDM.Viewer(key)
	return _G[CDM.VIEWERS[key]]
end

function CDM.ViewerItems(key)
	return CDM.Viewer(key).itemFramePool:EnumerateActive()
end

function CDM.BarItems()
	return BuffBarCooldownViewer.itemFramePool:EnumerateActive()
end

local function IsViewerIcon(item, key)
	return item.Icon and (key == 'buffs' or item.Cooldown)
end

-- they go back to a pool and come out again, so the hooks only go on once
local function HookIcon(icon, key)
	local iconData = GetFrameData(icon)
	if iconData.iconHooked then return end
	iconData.iconHooked = true
	iconData.viewerKey = key

	if key ~= 'buffs' then return icon.Cooldown:HookScript('OnCooldownDone', CDM.OnCooldownWidgetDone) end
	hooksecurefunc(icon, 'Show', CDM.MarkBuffCenterDirty)
	hooksecurefunc(icon, 'Hide', CDM.MarkBuffCenterDirty)
	hooksecurefunc(icon, 'SetShown', CDM.MarkBuffCenterDirty)
end

-- invisible in the corner of our anchor until the layout gives it a place
local function Park(icon, anchor)
	local iconData = FrameData[icon]
	iconData.parked = true
	iconData.posCornerX, iconData.posCornerY = 0, 0
	iconData.sizeW, iconData.sizeH = anchor._cachedScaledW, anchor._cachedScaledH

	icon:EnableMouse(false)
	icon:SetAlpha(0)
	icon:ClearAllPoints()
	icon:SetPoint('TOPLEFT', anchor, 'TOPLEFT', 0, 0)
	icon:SetSize(iconData.sizeW, iconData.sizeH)
end

local function AdoptIcon(icon, key)
	HookIcon(icon, key)
	icon:SetScale(1)

	local anchor, iconData = CDM.Anchors[key], FrameData[icon]
	local placed = key ~= 'buffs' and iconData.anchor == anchor and not iconData.parked and not iconData.hidden
	if placed and iconData.skinVer == CDM.state.skinVersion then return end
	CDM.SkinIcon(icon, CDM.GetSettings(key), key)
	Park(icon, anchor)
end

local function OnItemAcquired(viewer, item)
	local key = FrameData[viewer].viewerKey
	if not IsViewerIcon(item, key) then return end
	CDM.TrackIcon(key, item)
	if CDM.IsViewerEnabled(key) then AdoptIcon(item, key) end
end

-- Blizzard just moved all of them to its own grid
local function OnViewerLayout(viewer)
	local unplaced = false
	for icon in viewer.itemFramePool:EnumerateActive() do
		local iconData = FrameData[icon]
		if iconData.anchor then
			icon:ClearAllPoints()
			icon:SetPoint('TOPLEFT', iconData.anchor, 'TOPLEFT', iconData.posCornerX, iconData.posCornerY)
		else
			unplaced = true
		end
	end
	if unplaced and FrameData[viewer].viewerKey == 'buffs' then CDM.MarkBuffCenterDirty() end
end

local function CooldownIDsChanged(viewer)
	local changed = false
	for icon in viewer.itemFramePool:EnumerateActive() do
		local iconData, cooldownID = FrameData[icon], icon.cooldownID
		if not IsSecret(cooldownID) and iconData.seenCooldownID ~= cooldownID then
			iconData.seenCooldownID = cooldownID
			changed = true
		end
	end
	return changed
end

local function OnViewerDataSet(viewer)
	if not CooldownIDsChanged(viewer) then return end
	local key = FrameData[viewer].viewerKey
	CDM.MarkDirty(key)
	CDM.PressHighlight.Invalidate(key)
	CDM.RecheckAssistHighlight()
end

local function PlacementChanged(viewer)
	local changed = false
	for icon in viewer.itemFramePool:EnumerateActive() do
		local iconData, layoutIndex = FrameData[icon], icon.layoutIndex
		local included = (icon:IsShown() or icon.cooldownInfo) and true or false
		if IsSecret(icon.cooldownID) then
			changed = true
		elseif iconData.seenLayoutIndex ~= layoutIndex or iconData.seenIncluded ~= included then
			iconData.seenLayoutIndex, iconData.seenIncluded = layoutIndex, included
			changed = true
		end
	end
	return changed
end

local stillActive = {}

local function DropReleasedIcons(viewer, key)
	if not CDM.IsViewerEnabled(key) then return end
	for icon in viewer.itemFramePool:EnumerateActive() do stillActive[icon] = true end

	-- backwards, dropping one moves the last into its place
	local icons, count = CDM.GetTrackedIcons(key)
	for index = count, 1, -1 do
		local icon = icons[index]
		if not stillActive[icon] and not FrameData[icon].customIcon then CDM.UntrackIcon(key, icon) end
	end
	wipe(stillActive)
end

local activeCount, seenChurn = {}, {}

local function OnViewerRebuilt(viewer)
	local key = FrameData[viewer].viewerKey
	if key ~= 'buffs' then CDM.Keybinds.ScheduleRebuild() end

	local count = viewer.itemFramePool:GetNumActive()
	if count ~= activeCount[key] then
		activeCount[key] = count
		DropReleasedIcons(viewer, key)
	end

	local moved = key ~= 'buffs' and PlacementChanged(viewer)
	local churn = CDM.GetIconChurn(key)
	if not moved and churn == seenChurn[key] then return CDM.MarkLayoutDirty(key) end
	seenChurn[key] = churn
	CDM.MarkDirty(key)
end

local function OnViewerShownChanged(viewer)
	local viewerData, shown = FrameData[viewer], viewer:IsShown()
	if viewerData.seenShown == shown then return end
	viewerData.seenShown = shown
	CDM.MarkDirty(viewerData.viewerKey)
end

-- the game hangs its pandemic marker 6 outside its own 50 icon, at any size. ours gets that much of its own size
local PANDEMIC_OUT = 6 / 50

local function OnPandemicPlaced(viewer, marker, icon)
	if not CDM.IsViewerEnabled(FrameData[viewer].viewerKey) then return end
	local width, height = icon:GetSize()
	local x, y = width * PANDEMIC_OUT, height * PANDEMIC_OUT
	marker:ClearAllPoints()
	marker:SetPoint('TOPLEFT', icon, 'TOPLEFT', -x, y)
	marker:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', x, -y)
end

local function HookViewer(viewer, key)
	local isNew = not FrameData[viewer]
	local viewerData = GetFrameData(viewer)
	if isNew then
		viewerData.viewerKey = key
		hooksecurefunc(viewer, 'Show', OnViewerShownChanged)
		hooksecurefunc(viewer, 'Hide', OnViewerShownChanged)
		hooksecurefunc(viewer, 'SetShown', OnViewerShownChanged)
		hooksecurefunc(viewer, 'OnAcquireItemFrame', OnItemAcquired)
		hooksecurefunc(viewer, 'RefreshData', OnViewerDataSet)
		hooksecurefunc(viewer, 'Layout', OnViewerLayout)
		hooksecurefunc(viewer, 'RefreshLayout', OnViewerRebuilt)
		hooksecurefunc(viewer, 'AnchorPandemicStateFrame', OnPandemicPlaced)
	end

	for item in viewer.itemFramePool:EnumerateActive() do
		if IsViewerIcon(item, key) then
			CDM.TrackIcon(key, item)
			if isNew then AdoptIcon(item, key) else HookIcon(item, key) end
		end
	end
	viewerData.seenShown = viewer:IsShown()
	CDM.MarkDirty(key)
end

function CDM.HookViewers()
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		if CDM.IsViewerEnabled(key) then HookViewer(CDM.Viewer(key), key) end
	end
end

function CDM.HookBarViewer(onAcquire, onRebuilt, onLayout)
	hooksecurefunc(BuffBarCooldownViewer, 'OnAcquireItemFrame', onAcquire)
	hooksecurefunc(BuffBarCooldownViewer, 'RefreshLayout', onRebuilt)
	-- the proc alerts have nothing to do on a layout
	if onLayout then hooksecurefunc(BuffBarCooldownViewer, 'Layout', onLayout) end
end
