local _, BUI = ...
local CDM = BUI.CDM

local IsSecret = BUI.Tools.IsSecretValue
local FrameData = CDM.FrameData
local GetFrameData = CDM.GetFrameData
local wipe = wipe

local cooldowns = setmetatable({}, { __mode = 'k' })
CDM.CDMCooldowns = cooldowns

local activeCount = {}
local seenChurn = {}
local stillActive = {}
local barAcquired = {}
local barRebuilt = {}
local barLaidOut = {}
local barHooked = false

function CDM.Viewer(key)
	return _G[CDM.VIEWERS[key]]
end

function CDM.ViewerItems(key)
	return CDM.Viewer(key).itemFramePool:EnumerateActive()
end

function CDM.BarViewer()
	return BuffBarCooldownViewer
end

function CDM.BarItems()
	return BuffBarCooldownViewer.itemFramePool:EnumerateActive()
end

local function IsViewerIcon(frame, key)
	if key == 'buffs' then return frame.Icon end
	return CDM.IsCooldownIcon(frame)
end

local function HookIcon(icon, key)
	local frameData = GetFrameData(icon)
	if frameData.iconHooked then return end

	frameData.iconHooked = true
	frameData.viewerKey = key

	if key ~= 'buffs' then return icon.Cooldown:HookScript('OnCooldownDone', CDM.OnCooldownWidgetDone) end

	hooksecurefunc(icon, 'Show', CDM.MarkBuffCenterDirty)
	hooksecurefunc(icon, 'Hide', CDM.MarkBuffCenterDirty)
	hooksecurefunc(icon, 'SetShown', CDM.MarkBuffCenterDirty)
end

local function SkinAndPark(frame, key)
	local anchor = CDM.Anchors[key]
	local frameData = GetFrameData(frame)

	HookIcon(frame, key)
	frame:SetScale(1)

	local placed = key ~= 'buffs' and frameData.anchor == anchor and not frameData.parked and not frameData.hidden
	if placed and frameData.skinVer == CDM.state.skinVersion then return end

	frameData.parked = true
	CDM.SkinIcon(frame, CDM.GetSettings(key), key)
	frame:EnableMouse(false)

	frameData.posCornerX = 0
	frameData.posCornerY = 0
	frameData.sizeW = anchor._cachedScaledW
	frameData.sizeH = anchor._cachedScaledH

	frame:SetAlpha(0)
	frame:ClearAllPoints()
	frame:SetPoint('TOPLEFT', anchor, 'TOPLEFT', 0, 0)
	frame:SetSize(frameData.sizeW, frameData.sizeH)
end

local function OnItemAcquired(viewer, frame)
	local key = FrameData[viewer].viewerKey
	if not IsViewerIcon(frame, key) then return end

	local frameData = FrameData[frame]
	if frameData then
		frameData.countFont = nil
		frameData.countFontNil = nil
	end

	CDM.TrackIcon(key, frame)

	if CDM.IsViewerEnabled(key) then SkinAndPark(frame, key) end
end

local function OnViewerLayout(viewer)
	local unplaced = false

	for frame in viewer.itemFramePool:EnumerateActive() do
		local frameData = FrameData[frame]
		local anchor = frameData.anchor

		if anchor then
			frame:ClearAllPoints()
			frame:SetPoint('TOPLEFT', anchor, 'TOPLEFT', frameData.posCornerX, frameData.posCornerY)
		else
			unplaced = true
		end
	end

	if unplaced and FrameData[viewer].viewerKey == 'buffs' then CDM.MarkBuffCenterDirty() end
end

local function CooldownIDsChanged(viewer)
	local changed = false

	for frame in viewer.itemFramePool:EnumerateActive() do
		local frameData = FrameData[frame]
		local cooldownID = frame.cooldownID

		if not IsSecret(cooldownID) and frameData.seenCooldownID ~= cooldownID then
			frameData.seenCooldownID = cooldownID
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

	for frame in viewer.itemFramePool:EnumerateActive() do
		local frameData = FrameData[frame]
		local layoutIndex = frame.layoutIndex
		local included = (frame:IsShown() or frame.cooldownInfo) and true or false

		if IsSecret(frame.cooldownID) then
			changed = true
		elseif frameData.seenLayoutIndex ~= layoutIndex or frameData.seenIncluded ~= included then
			frameData.seenLayoutIndex = layoutIndex
			frameData.seenIncluded = included
			changed = true
		end
	end

	return changed
end

local function DropReleasedIcons(viewer, key)
	if not CDM.IsViewerEnabled(key) then return end

	for frame in viewer.itemFramePool:EnumerateActive() do
		stillActive[frame] = true
	end

	local icons, count = CDM.GetTrackedIcons(key)
	for index = count, 1, -1 do
		local icon = icons[index]
		if not stillActive[icon] and not FrameData[icon].customIcon then CDM.UntrackIcon(key, icon) end
	end

	wipe(stillActive)
end

local function OnViewerRebuilt(viewer)
	local key = FrameData[viewer].viewerKey
	local count = viewer.itemFramePool:GetNumActive()
	if key ~= 'buffs' then CDM.Keybinds.ScheduleRebuild() end

	if count ~= activeCount[key] then
		activeCount[key] = count
		DropReleasedIcons(viewer, key)
	end

	local moved = key ~= 'buffs' and PlacementChanged(viewer)
	local churn = CDM.GetIconChurn(key)

	if moved or churn ~= seenChurn[key] then
		seenChurn[key] = churn
		return CDM.MarkDirty(key)
	end

	CDM.MarkLayoutDirty(key)
end

local function OnViewerShownChanged(viewer)
	local viewerData = FrameData[viewer]
	local shown = viewer:IsShown()
	if viewerData.seenShown == shown then return end

	viewerData.seenShown = shown
	CDM.MarkDirty(viewerData.viewerKey)
end

function CDM.HookViewer(viewer, key)
	local viewerData = GetFrameData(viewer)
	local fresh = not viewerData.hooked

	if fresh then
		viewerData.hooked = true
		viewerData.viewerKey = key

		hooksecurefunc(viewer, 'Show', OnViewerShownChanged)
		hooksecurefunc(viewer, 'Hide', OnViewerShownChanged)
		hooksecurefunc(viewer, 'SetShown', OnViewerShownChanged)
		hooksecurefunc(viewer, 'OnAcquireItemFrame', OnItemAcquired)
		hooksecurefunc(viewer, 'RefreshData', OnViewerDataSet)
		hooksecurefunc(viewer, 'Layout', OnViewerLayout)
		hooksecurefunc(viewer, 'RefreshLayout', OnViewerRebuilt)
	end

	for frame in viewer.itemFramePool:EnumerateActive() do
		if IsViewerIcon(frame, key) then
			CDM.TrackIcon(key, frame)
			if fresh then SkinAndPark(frame, key) else HookIcon(frame, key) end
		end
	end

	viewerData.seenShown = viewer:IsShown()
	CDM.MarkDirty(key)
end

function CDM.RestoreViewer(viewer, key)
	local viewerData = FrameData[viewer]
	if not viewerData or not viewerData.hooked then return end

	local icons, count = CDM.GetTrackedIcons(key)
	for index = 1, count do
		local icon = icons[index]
		local frameData = FrameData[icon]

		frameData.anchor = nil
		frameData.parked = nil
		frameData.hidden = nil
		frameData.hiddenParked = nil
		frameData.sizeW = nil
		frameData.sizeH = nil
		icon:SetAlpha(1)
	end

	CDM.UnskinViewer(key)
end

local function OnBarAcquired(viewer, item)
	for index = 1, #barAcquired do barAcquired[index](viewer, item) end
end

local function OnBarRebuilt(viewer)
	for index = 1, #barRebuilt do barRebuilt[index](viewer) end
end

local function OnBarLaidOut(viewer)
	for index = 1, #barLaidOut do barLaidOut[index](viewer) end
end

function CDM.HookBarViewer(onAcquire, onRebuilt, onLayout)
	barAcquired[#barAcquired + 1] = onAcquire
	barRebuilt[#barRebuilt + 1] = onRebuilt
	barLaidOut[#barLaidOut + 1] = onLayout
	if barHooked then return end

	barHooked = true
	hooksecurefunc(BuffBarCooldownViewer, 'OnAcquireItemFrame', OnBarAcquired)
	hooksecurefunc(BuffBarCooldownViewer, 'RefreshLayout', OnBarRebuilt)
	hooksecurefunc(BuffBarCooldownViewer, 'Layout', OnBarLaidOut)
end

local function ApplyCooldownStyle(cooldown, cooldownData)
	local icon = cooldown:GetParent()
	local iconData = FrameData[icon]
	local settings = CDM.GetSettings(iconData.viewerKey)

	CDM.AnchorCooldown(cooldown, cooldownData, icon, iconData.skinVer and settings.borderSize or 0)
	CDM.ApplyCooldownSwipeStyle(cooldown, settings)
	cooldownData.styleVer = CDM.state.skinVersion
end

function CDM.RestyleCooldown(cooldown)
	if not cooldowns[cooldown] then return end
	if EditModeManagerFrame:IsShown() then return end

	local cooldownData = FrameData[cooldown]
	if cooldownData.styleVer ~= CDM.state.skinVersion then ApplyCooldownStyle(cooldown, cooldownData) end

	cooldown:SetDrawSwipe(true)
end
