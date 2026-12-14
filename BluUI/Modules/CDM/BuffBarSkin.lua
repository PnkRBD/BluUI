local _, BUI = ...
local CDM = BUI.CDM

local Pixel = BUI.Pixel
local max = math.max
local sort = table.sort
local wipe = wipe

local BAR_ATLAS_PREFIX = 'UI-HUD-CoolDownManager'
local ICON_GAP = 1
local PREVIEW_COUNT = 5
local PREVIEW_ICONS = { 136048, 135994, 136018, 136085, 135936 }
local PREVIEW_NAMES = { 'Bloodlust', 'Avenging Wrath', 'Bestial Wrath', 'Rapid Fire', 'Arcane Power' }
local PREVIEW_STACKS = { '3', '', '2', '', '5' }

local skinned = setmetatable({}, { __mode = 'k' })
local hookedItems = setmetatable({}, { __mode = 'k' })
local layers = setmetatable({}, { __mode = 'k' })
local regions = {}
local stack = {}
local placed = {}

local hooked = false
local positioning = false
local viewerMoved = true
local refitPending = false
local retryQueued = false
local anchorRetries = 0
local fittedWidth
local previewShelf
local previewFrames

local function Settings()
	return BUI.GetDB().cdm.buffBars
end

local function EffectiveBarWidth(config)
	if not config.matchAnchorWidth or config.anchorFrame == '' then return config.barWidth end

	local anchor = BUI.ResolveAnchorFrame(config.anchorFrame, config.anchorPoint)
	if not anchor then return config.barWidth end

	local point = config.anchorPoint
	local anchorWidth
	if point == 'BOTTOM' or point == 'BOTTOMLEFT' or point == 'BOTTOMRIGHT' then
		BUI.Anchor.NoteBottomWidthRead(anchor)
		anchorWidth = anchor._bottomRowW or anchor._topRowW or anchor._row1W
	else
		anchorWidth = anchor._topRowW or anchor._row1W
	end
	anchorWidth = anchorWidth or anchor:GetWidth()

	local width = anchorWidth - (config.showIcon and (config.iconSize + ICON_GAP) or 0)
	if width >= 20 then return width end
	return config.barWidth
end

local function BarColor(config)
	if config.useClassColor then
		local red, green, blue = BUI.Tools.GetUnitClassColor('player')
		if red then return red, green, blue, 1 end
	end

	local color = config.barColor
	return color[1], color[2], color[3], color[4]
end

local function StripAtlases(frame)
	local list, count = CDM.PackInto(regions, frame:GetRegions())
	for index = 1, count do
		local region = list[index]
		if region:GetObjectType() == 'Texture' then
			local atlas = region:GetAtlas()
			if atlas and atlas:find(BAR_ATLAS_PREFIX) then
				region:SetTexture(nil)
				region:SetAtlas(nil)
				region:Hide()
			end
		end
	end
end

local function HorizontalSide(point)
	if point:find('LEFT', 1, true) then return 'LEFT' end
	if point:find('RIGHT', 1, true) then return 'RIGHT' end
	return ''
end

local function Corner(anchorPoint, goingUp)
	return (goingUp and 'BOTTOM' or 'TOP') .. HorizontalSide(anchorPoint)
end

local function ApplyAnchor(frame, config)
	local goingUp = config.growDirection == 'UP'
	local anchor = config.anchorFrame ~= '' and BUI.ResolveAnchorFrame(config.anchorFrame, config.anchorPoint)
	frame:ClearAllPoints()

	if anchor then
		local anchorPoint = BUI.Anchor.ResolveAnchorPoint(config.anchorPoint)
		frame:SetPoint(Corner(anchorPoint, goingUp), anchor, anchorPoint, config.anchorOffsetX, config.anchorOffsetY)
		return true
	end

	local x = config.centerHorizontally and 0 or config.positionX
	frame:SetPoint(goingUp and 'BOTTOM' or 'TOP', UIParent, 'CENTER', x, config.positionY)
	return false
end

local function PlacementCurrent(anchor, config)
	return not viewerMoved and anchor == placed.anchor and config.anchorPoint == placed.anchorPoint
		and config.anchorOffsetX == placed.offsetX and config.anchorOffsetY == placed.offsetY
		and config.growDirection == placed.growDirection and config.centerHorizontally == placed.centered
		and config.positionX == placed.positionX and config.positionY == placed.positionY
end

local PositionViewer

local function RetryAnchor()
	retryQueued = false
	PositionViewer()
end

function PositionViewer()
	local config = Settings()
	if not config.skinEnabled then return end

	local anchor = config.anchorFrame ~= '' and BUI.ResolveAnchorFrame(config.anchorFrame, config.anchorPoint)
	local resolved = anchor and true or false

	if not PlacementCurrent(anchor, config) then
		positioning = true
		resolved = ApplyAnchor(CDM.BarViewer(), config)
		positioning = false
		viewerMoved = false

		placed.anchor, placed.anchorPoint = anchor, config.anchorPoint
		placed.offsetX, placed.offsetY = config.anchorOffsetX, config.anchorOffsetY
		placed.growDirection, placed.centered = config.growDirection, config.centerHorizontally
		placed.positionX, placed.positionY = config.positionX, config.positionY
	end

	if resolved then
		anchorRetries = 0
	elseif config.anchorFrame ~= '' and not retryQueued and anchorRetries < 5 then
		anchorRetries = anchorRetries + 1
		retryQueued = true
		C_Timer.After(1, RetryAnchor)
	end
end

local QueueReposition = BUI.Dispatcher.New(PositionViewer)

local function FitBarItem(item, config, barWidth)
	local showIcon = config.showIcon
	local iconSize = config.iconSize
	local barHeight = config.barHeight
	local iconFrame = item.Icon
	local bar = item.Bar

	fittedWidth = barWidth
	item:SetSize((showIcon and (iconSize + ICON_GAP) or 0) + barWidth, max(showIcon and iconSize or 0, barHeight))
	iconFrame:SetShown(showIcon)

	bar:ClearAllPoints()
	if showIcon then
		bar:SetPoint('LEFT', iconFrame, 'RIGHT', ICON_GAP, 0)
	else
		bar:SetPoint('LEFT', item, 'LEFT', 0, 0)
	end
	bar:SetSize(barWidth, barHeight)
	bar.Name:SetShown(config.showName)

	local duration = bar.Duration
	local point = config.durationPoint
	duration:ClearAllPoints()
	duration:SetPoint(point, bar, point, config.durationOffsetX, config.durationOffsetY)
	duration:SetShown(config.showDuration)
end

local function BarLayers(bar)
	local layer = layers[bar]
	if layer then return layer end

	local border = CreateFrame('Frame', nil, bar)
	border:SetFrameLevel(bar:GetFrameLevel() + 1)

	local text = CreateFrame('Frame', nil, border)
	text:SetAllPoints(bar)

	layer = { border = border, text = text }
	layers[bar] = layer
	return layer
end

local function StyleBarParts(item, config, barWidth)
	local texture = BUI.GetGlobalTexture()
	local font = BUI.GetCDMFont()
	local border = config.borderColor
	local borderSize = config.borderSize
	local background = config.bgColor
	local showIcon = config.showIcon
	local iconFrame = item.Icon
	local bar = item.Bar

	FitBarItem(item, config, barWidth)

	if showIcon then
		local inner = iconFrame.Icon
		iconFrame:SetSize(config.iconSize, config.iconSize)
		inner:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		inner:ClearAllPoints()
		inner:SetPoint('TOPLEFT', iconFrame, 'TOPLEFT', 1, -1)
		inner:SetPoint('BOTTOMRIGHT', iconFrame, 'BOTTOMRIGHT', -1, 1)
		Pixel.ApplyBorder(iconFrame, borderSize, border[1], border[2], border[3], border[4])
		if borderSize <= 0 then Pixel.HideBorder(iconFrame) end
	end

	bar:SetStatusBarTexture(texture)
	bar:SetStatusBarColor(BarColor(config))
	bar.BarBG:SetTexture(texture)
	bar.BarBG:SetVertexColor(background[1], background[2], background[3], background[4])
	bar.BarBG:ClearAllPoints()
	bar.BarBG:SetAllPoints(bar)

	local layer = BarLayers(bar)
	layer.border:ClearAllPoints()
	layer.border:SetAllPoints(bar)
	Pixel.ApplyBorder(layer.border, borderSize, border[1], border[2], border[3], border[4])
	if borderSize <= 0 then Pixel.HideBorder(layer.border) end

	local stacks = iconFrame.Applications
	local point = config.stackPoint
	local target = (showIcon and config.stackAttach == 'ICON') and iconFrame or bar
	local stackColor = config.stackColor
	stacks:SetParent(layer.text)
	Pixel.ApplyFont(stacks, max(6, config.stackSize), font)
	stacks:ClearAllPoints()
	stacks:SetPoint(point, target, point, config.stackOffsetX, config.stackOffsetY)
	stacks:SetTextColor(stackColor[1], stackColor[2], stackColor[3], stackColor[4])
	stacks:SetShown(config.showStacks)

	Pixel.ApplyFont(bar.Name, max(6, config.nameSize), font)
	Pixel.ApplyFont(bar.Duration, max(6, config.durationSize), font)
end

local function ByLayoutIndex(left, right)
	return (left.layoutIndex or 0) < (right.layoutIndex or 0)
end

local function RestackItems()
	local config = Settings()
	if not config.skinEnabled then return end

	PositionViewer()

	local count = 0
	wipe(stack)
	for item in CDM.BarItems() do
		if item:IsShown() then
			count = count + 1
			stack[count] = item
		end
	end
	if count == 0 then return end

	sort(stack, ByLayoutIndex)

	local viewer = CDM.BarViewer()
	local goingUp = config.growDirection == 'UP'
	local corner = Corner(config.anchorPoint, goingUp)
	local step = (max(config.showIcon and config.iconSize or 0, config.barHeight) + config.spacing) * (goingUp and 1 or -1)
	for index = 1, count do
		local item = stack[index]
		item:ClearAllPoints()
		item:SetPoint(corner, viewer, corner, 0, (index - 1) * step)
	end
end

local function HideSelf(self)
	self:Hide()
end

local function HidePip(self)
	self:Hide()
	self:SetAlpha(0)
end

local QueueReflow

local function HookBarItem(item)
	if hookedItems[item] then return end
	hookedItems[item] = true

	hooksecurefunc(item, 'Show', QueueReflow)
	hooksecurefunc(item, 'Hide', QueueReflow)
	hooksecurefunc(item, 'SetShown', QueueReflow)
	hooksecurefunc(item.DebuffBorder, 'Show', HideSelf)
	hooksecurefunc(item.Bar.Pip, 'Show', HidePip)
end

local function SkinBarItem(item)
	if skinned[item] then return end

	local config = Settings()
	if not config.skinEnabled then return end

	skinned[item] = true
	HookBarItem(item)
	item.DebuffBorder:Hide()

	if config.showIcon then
		StripAtlases(item.Icon)
		CDM.RemoveMasks(item.Icon.Icon)
	end

	local pip = item.Bar.Pip
	pip:Hide()
	pip:SetAlpha(0)

	StyleBarParts(item, config, EffectiveBarWidth(config))
end

local function RefitActiveItems()
	local config = Settings()
	if not config.skinEnabled then return end

	local barWidth = EffectiveBarWidth(config)
	for item in CDM.BarItems() do
		if skinned[item] then
			FitBarItem(item, config, barWidth)
		else
			SkinBarItem(item)
		end
	end
	RestackItems()
end

QueueReflow = BUI.Dispatcher.New(function()
	if not refitPending then return RestackItems() end

	refitPending = false
	RefitActiveItems()
end)

local function QueueRefit()
	refitPending = true
	QueueReflow()
end

local function ApplyPreviewAnchor()
	if previewShelf then ApplyAnchor(previewShelf, Settings()) end
end

function CDM.RepositionBuffBarRack()
	PositionViewer()
	CDM.EditModeLock.SyncBarsLock()
	ApplyPreviewAnchor()
end

function CDM.RefreshBuffBarSkin()
	for item in CDM.BarItems() do
		skinned[item] = nil
		SkinBarItem(item)
	end
	RestackItems()
	if CDM.IsBuffBarPreviewShown() then CDM.ShowBuffBarPreview() end
end

local function OnBarItemAcquired(_, item)
	SkinBarItem(item)
	QueueReflow()
end

local function OnAnchorsChanged()
	anchorRetries = 0
	PositionViewer()

	local config = Settings()
	if not config.skinEnabled or EffectiveBarWidth(config) == fittedWidth then return end

	QueueRefit()
	if CDM.IsBuffBarPreviewShown() then CDM.ShowBuffBarPreview() end
end

local function OnViewerMoved()
	if positioning then return end

	viewerMoved = true
	if Settings().skinEnabled then QueueReposition() end
end

local function OnViewerSystemUpdated()
	if Settings().skinEnabled then PositionViewer() end
end

function CDM.InitBuffBarSkin()
	if hooked then return end
	hooked = true

	CDM.HookBarViewer(OnBarItemAcquired, QueueRefit, QueueReflow)
	BUI.Anchor.RegisterCallback('CDM.BuffBarSkin', OnAnchorsChanged)

	for item in CDM.BarItems() do SkinBarItem(item) end
	RestackItems()
	PositionViewer()

	local viewer = CDM.BarViewer()
	hooksecurefunc(viewer, 'SetPoint', OnViewerMoved)
	hooksecurefunc(viewer, 'UpdateSystem', OnViewerSystemUpdated)
end

local function PreviewShelf()
	if previewShelf then return previewShelf end

	local viewer = CDM.BarViewer()
	previewShelf = CreateFrame('Frame', 'BUI_BuffBarRack', UIParent)
	previewShelf:SetSize(1, 1)
	previewShelf:SetFrameStrata(viewer:GetFrameStrata())
	previewShelf:SetFrameLevel(viewer:GetFrameLevel() + 1)
	return previewShelf
end

local function BuildPreviewFrame(shelf)
	local frame = CreateFrame('Frame', nil, shelf)
	frame.Icon = CreateFrame('Frame', nil, frame)
	frame.Icon:SetPoint('LEFT', frame, 'LEFT', 0, 0)
	frame.Icon.Icon = frame.Icon:CreateTexture(nil, 'ARTWORK')
	frame.Icon.Applications = frame.Icon:CreateFontString(nil, 'OVERLAY')
	frame.Bar = CreateFrame('StatusBar', nil, frame)
	frame.Bar:SetMinMaxValues(0, 1)
	frame.Bar.BarBG = frame.Bar:CreateTexture(nil, 'BACKGROUND')
	frame.Bar.Name = frame.Bar:CreateFontString(nil, 'OVERLAY')
	frame.Bar.Name:SetPoint('LEFT', frame.Bar, 'LEFT', 4, 0)
	frame.Bar.Duration = frame.Bar:CreateFontString(nil, 'OVERLAY')
	return frame
end

function CDM.ShowBuffBarPreview()
	local config = Settings()
	local shelf = PreviewShelf()
	ApplyAnchor(shelf, config)

	local barWidth = EffectiveBarWidth(config)
	local goingUp = config.growDirection == 'UP'
	local corner = Corner(config.anchorPoint, goingUp)
	local step = (max(config.showIcon and config.iconSize or 0, config.barHeight) + config.spacing) * (goingUp and 1 or -1)
	previewFrames = previewFrames or {}

	for index = 1, PREVIEW_COUNT do
		local frame = previewFrames[index]
		if not frame then
			frame = BuildPreviewFrame(shelf)
			previewFrames[index] = frame
		end

		StyleBarParts(frame, config, barWidth)
		frame.Icon.Icon:SetTexture(PREVIEW_ICONS[index])
		frame.Icon.Applications:SetText(PREVIEW_STACKS[index])
		frame.Bar:SetValue(0.15 + (index * 0.17) % 0.85)
		frame.Bar.Name:SetText(PREVIEW_NAMES[index])
		frame.Bar.Duration:SetText(((PREVIEW_COUNT + 1 - index) * 3) .. 's')

		frame:ClearAllPoints()
		frame:SetPoint(corner, shelf, corner, 0, (index - 1) * step)
		frame:Show()
	end
end

function CDM.HideBuffBarPreview()
	if not previewFrames then return end
	for index = 1, #previewFrames do previewFrames[index]:Hide() end
end

function CDM.IsBuffBarPreviewShown()
	return previewFrames and previewFrames[1]:IsShown() or false
end
