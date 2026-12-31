local _, BUI = ...

local ipairs, wipe = ipairs, wipe

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Anchor = BUI.Anchor

local ART_PREFIX = 'UI-HUD-CoolDownManager'
local ICON_GAP = 1
local NARROWEST = 20
local SMALLEST_TEXT = 6
local TRIES = 5

local PREVIEW_BARS = {
	{ icon = 136048, name = 'Bloodlust', stacks = '3', seconds = 15 },
	{ icon = 135994, name = 'Avenging Wrath', stacks = '', seconds = 12 },
	{ icon = 136018, name = 'Bestial Wrath', stacks = '2', seconds = 9 },
	{ icon = 136085, name = 'Rapid Fire', stacks = '', seconds = 6 },
	{ icon = 135936, name = 'Arcane Power', stacks = '5', seconds = 3 },
}

-- so none of them is empty before the test fight is over
local SLOWER = 16

local skinned = setmetatable({}, { __mode = 'k' })
local hooked = setmetatable({}, { __mode = 'k' })
local overlays = setmetatable({}, { __mode = 'k' })

local function Settings()
	return BUI.GetDB().cdm.buffBars
end

local function IconSpace(settings)
	return settings.showIcon and settings.iconSize + ICON_GAP or 0
end

local function ItemHeight(settings)
	return math.max(settings.showIcon and settings.iconSize or 0, settings.barHeight)
end

local function AnchorWidth(anchor, point)
	local bottomWidth
	if point:find('^BOTTOM') then
		Anchor.NoteBottomWidthRead(anchor)
		bottomWidth = anchor._bottomRowW
	end
	return bottomWidth or anchor._topRowW or anchor._row1W or anchor:GetWidth()
end

local function BarWidth(settings)
	local anchor = settings.matchAnchorWidth and BUI.ResolveAnchorFrame(settings.anchorFrame)
	local width = anchor and AnchorWidth(anchor, settings.anchorPoint) - IconSpace(settings) or 0
	return width >= NARROWEST and width or settings.barWidth
end

-- the corner the bars start from and stack away from
local function Corner(settings)
	local side = settings.anchorPoint:match('LEFT') or settings.anchorPoint:match('RIGHT') or ''
	return (settings.growDirection == 'UP' and 'BOTTOM' or 'TOP') .. side
end

local function StackAt(frame, parent, settings, index)
	local step = ItemHeight(settings) + settings.spacing
	if settings.growDirection ~= 'UP' then step = -step end
	local corner = Corner(settings)
	frame:ClearAllPoints()
	frame:SetPoint(corner, parent, corner, 0, (index - 1) * step)
end

local function PlaceAt(frame, anchor, settings)
	frame:ClearAllPoints()
	if anchor then
		local anchorPoint = Anchor.ResolveAnchorPoint(settings.anchorPoint)
		frame:SetPoint(Corner(settings), anchor, anchorPoint, settings.anchorOffsetX, settings.anchorOffsetY)
	else
		local x = settings.centerHorizontally and 0 or settings.positionX
		frame:SetPoint(settings.growDirection == 'UP' and 'BOTTOM' or 'TOP', UIParent, 'CENTER', x, settings.positionY)
	end
end

local SPOT_SETTINGS = { 'anchorPoint', 'anchorOffsetX', 'anchorOffsetY', 'growDirection', 'centerHorizontally', 'positionX', 'positionY' }
local placed = {}
local viewerMoved = true
local isPlacing = false

local function NeedsPlacing(settings, anchor)
	local changed = viewerMoved or placed.anchor ~= anchor
	viewerMoved, placed.anchor = false, anchor
	for _, setting in ipairs(SPOT_SETTINGS) do
		if placed[setting] ~= settings[setting] then
			placed[setting] = settings[setting]
			changed = true
		end
	end
	return changed
end

local tries = 0
local isRetrying = false
local PlaceViewer

local function Retry()
	isRetrying = false
	PlaceViewer()
end

function PlaceViewer()
	local settings = Settings()
	if not settings.skinEnabled then return end

	local anchor = BUI.ResolveAnchorFrame(settings.anchorFrame)
	if NeedsPlacing(settings, anchor) then
		isPlacing = true
		PlaceAt(BuffBarCooldownViewer, anchor, settings)
		isPlacing = false
	end

	if anchor then
		tries = 0
	elseif settings.anchorFrame ~= '' and not isRetrying and tries < TRIES then
		-- the frame it wants may still be on its way
		tries = tries + 1
		isRetrying = true
		C_Timer.After(1, Retry)
	end
end

local PlaceViewerSoon = BUI.Dispatcher.New(PlaceViewer)
local fittedWidth

local function FitItem(item, settings, barWidth)
	local bar, duration = item.Bar, item.Bar.Duration
	local showIcon, point = settings.showIcon, settings.durationPoint
	fittedWidth = barWidth
	item:SetSize(IconSpace(settings) + barWidth, ItemHeight(settings))
	item.Icon:SetShown(showIcon)

	bar:ClearAllPoints()
	if showIcon then
		bar:SetPoint('LEFT', item.Icon, 'RIGHT', ICON_GAP, 0)
	else
		bar:SetPoint('LEFT', item, 'LEFT', 0, 0)
	end
	bar:SetSize(barWidth, settings.barHeight)
	bar.Name:SetShown(settings.showName)

	duration:ClearAllPoints()
	duration:SetPoint(point, bar, point, settings.durationOffsetX, settings.durationOffsetY)
	duration:SetShown(settings.showDuration)
end

local function Overlay(bar)
	if overlays[bar] then return overlays[bar] end
	local border = CreateFrame('Frame', nil, bar)
	border:SetFrameLevel(bar:GetFrameLevel() + 1)
	border:SetAllPoints(bar)
	border.text = CreateFrame('Frame', nil, border)
	border.text:SetAllPoints(bar)
	overlays[bar] = border
	return border
end

local function StyleBorder(frame, settings)
	local color = settings.borderColor
	Pixel.ApplyBorder(frame, settings.borderSize, color[1], color[2], color[3], color[4])
	if settings.borderSize <= 0 then Pixel.HideBorder(frame) end
end

local function StyleIcon(icon, settings)
	local texture = icon.Icon
	icon:SetSize(settings.iconSize, settings.iconSize)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', icon, 'TOPLEFT', 1, -1)
	texture:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', -1, 1)
	StyleBorder(icon, settings)
end

local function BarColor(settings)
	if settings.useClassColor then
		local red, green, blue = BUI.Tools.GetUnitClassColor('player')
		if red then return red, green, blue, 1 end
	end
	return unpack(settings.barColor)
end

local function StyleBar(bar, settings)
	local texture, color = BUI.GetGlobalTexture(), settings.bgColor
	bar:SetStatusBarTexture(texture)
	bar:SetStatusBarColor(BarColor(settings))
	bar.BarBG:SetTexture(texture)
	bar.BarBG:SetVertexColor(color[1], color[2], color[3], color[4])
	bar.BarBG:ClearAllPoints()
	bar.BarBG:SetAllPoints(bar)
	StyleBorder(Overlay(bar), settings)
end

local function StyleText(text, size)
	Pixel.ApplyFont(text, math.max(SMALLEST_TEXT, size), BUI.GetCDMFont())
end

local function StyleStacks(item, settings)
	local stacks, color, point = item.Icon.Applications, settings.stackColor, settings.stackPoint
	local target = settings.showIcon and settings.stackAttach == 'ICON' and item.Icon or item.Bar
	stacks:SetParent(Overlay(item.Bar).text)
	StyleText(stacks, settings.stackSize)
	stacks:ClearAllPoints()
	stacks:SetPoint(point, target, point, settings.stackOffsetX, settings.stackOffsetY)
	stacks:SetTextColor(color[1], color[2], color[3], color[4])
	stacks:SetShown(settings.showStacks)
end

local function StyleItem(item, settings, barWidth)
	FitItem(item, settings, barWidth)
	if settings.showIcon then StyleIcon(item.Icon, settings) end
	StyleBar(item.Bar, settings)
	StyleStacks(item, settings)
	StyleText(item.Bar.Name, settings.nameSize)
	StyleText(item.Bar.Duration, settings.durationSize)
end

local function StripArt(icon)
	for _, region in ipairs({ icon:GetRegions() }) do
		local atlas = region:IsObjectType('Texture') and region:GetAtlas()
		if atlas and atlas:find(ART_PREFIX, 1, true) then
			region:SetTexture(nil)
			region:SetAtlas(nil)
			region:Hide()
		end
	end
	CDM.RemoveMasks(icon.Icon)
end

local function HideAgain(region)
	region:Hide()
end

local function HidePip(pip)
	pip:Hide()
	pip:SetAlpha(0)
end

local shownItems = {}

local function ByLayoutIndex(left, right)
	return (left.layoutIndex or 0) < (right.layoutIndex or 0)
end

local function Restack()
	local settings = Settings()
	if not settings.skinEnabled then return end
	PlaceViewer()

	wipe(shownItems)
	for item in CDM.BarItems() do
		if item:IsShown() then table.insert(shownItems, item) end
	end
	table.sort(shownItems, ByLayoutIndex)
	for index, item in ipairs(shownItems) do StackAt(item, BuffBarCooldownViewer, settings, index) end
end

local needsRefit = false
local RefitItems

local RestackSoon = BUI.Dispatcher.New(function()
	if not needsRefit then return Restack() end
	needsRefit = false
	RefitItems()
end)

local function RefitSoon()
	needsRefit = true
	RestackSoon()
end

local function HookItem(item)
	if hooked[item] then return end
	hooked[item] = true
	hooksecurefunc(item, 'Show', RestackSoon)
	hooksecurefunc(item, 'Hide', RestackSoon)
	hooksecurefunc(item, 'SetShown', RestackSoon)
	hooksecurefunc(item.DebuffBorder, 'Show', HideAgain)
	hooksecurefunc(item.Bar.Pip, 'Show', HidePip)
end

local function SkinItem(item)
	local settings = Settings()
	if skinned[item] or not settings.skinEnabled then return end
	skinned[item] = true

	HookItem(item)
	item.DebuffBorder:Hide()
	HidePip(item.Bar.Pip)
	if settings.showIcon then StripArt(item.Icon) end
	StyleItem(item, settings, BarWidth(settings))
end

function RefitItems()
	local settings = Settings()
	if not settings.skinEnabled then return end
	local barWidth = BarWidth(settings)
	for item in CDM.BarItems() do
		if skinned[item] then FitItem(item, settings, barWidth) else SkinItem(item) end
	end
	Restack()
end

local shelf

local function PreviewBar(parent)
	local item = CreateFrame('Frame', nil, parent)
	local icon = CreateFrame('Frame', nil, item)
	icon:SetPoint('LEFT', item, 'LEFT', 0, 0)
	icon.Icon = icon:CreateTexture(nil, 'ARTWORK')
	icon.Applications = icon:CreateFontString(nil, 'OVERLAY')

	local bar = CreateFrame('StatusBar', nil, item)
	bar:SetMinMaxValues(0, 1)
	bar.BarBG = bar:CreateTexture(nil, 'BACKGROUND')
	bar.Name = bar:CreateFontString(nil, 'OVERLAY')
	bar.Name:SetPoint('LEFT', bar, 'LEFT', 4, 0)
	bar.Duration = bar:CreateFontString(nil, 'OVERLAY')

	item.Icon, item.Bar = icon, bar
	-- they get measured long before anybody asks to see them
	item:Hide()
	return item
end

local function PreviewShelf()
	if shelf then return shelf end
	shelf = CreateFrame('Frame', 'BUI_BuffBarRack', UIParent)
	shelf:SetSize(1, 1)
	shelf:SetFrameStrata(BuffBarCooldownViewer:GetFrameStrata())
	shelf:SetFrameLevel(BuffBarCooldownViewer:GetFrameLevel() + 1)
	shelf.items = {}
	for index in ipairs(PREVIEW_BARS) do shelf.items[index] = PreviewBar(shelf) end
	return shelf
end

local function ShowTimeLeft(item, index, spent)
	local seconds = PREVIEW_BARS[index].seconds
	local left = math.max(1, math.ceil(seconds - spent))
	item.Bar:SetValue((0.15 + index * 0.17 % 0.85) * (1 - spent / (seconds + SLOWER)))
	if left == item.shownLeft then return end
	item.shownLeft = left
	item.Bar.Duration:SetText(left .. 's')
end

local function FillPreviewBar(item, index)
	local buff = PREVIEW_BARS[index]
	item.Icon.Icon:SetTexture(buff.icon)
	item.Icon.Applications:SetText(buff.stacks)
	item.Bar.Name:SetText(buff.name)
	ShowTimeLeft(item, index, 0)
end

local function PlaceShelf(settings)
	PlaceAt(shelf, BUI.ResolveAnchorFrame(settings.anchorFrame), settings)
end

-- where the bars go and how big they are, whether you see the samples or not
local function LayOutShelf()
	local settings = Settings()
	local items, barWidth = PreviewShelf().items, BarWidth(settings)
	PlaceShelf(settings)
	for index, item in ipairs(items) do
		StyleItem(item, settings, barWidth)
		StackAt(item, shelf, settings, index)
	end
	return items
end

function CDM.ShowBuffBarPreview()
	for index, item in ipairs(LayOutShelf()) do
		FillPreviewBar(item, index)
		item:Show()
	end
end

-- edit mode measures these. the game's own frame is as big as the buffs you have up, with none it says nothing about your settings
function CDM.BuffBarSamples()
	return shelf and shelf.items or LayOutShelf()
end

-- for the test fight in edit mode
function CDM.RunBuffBarPreview(spent)
	for index, item in ipairs(shelf.items) do ShowTimeLeft(item, index, spent) end
end

function CDM.HideBuffBarPreview()
	if not shelf then return end
	for _, item in ipairs(shelf.items) do item:Hide() end
end

function CDM.IsBuffBarPreviewShown()
	return shelf ~= nil and shelf.items[1]:IsShown()
end

-- hidden ones too, they still tell how big the bars are
local function RefreshPreview()
	if shelf then LayOutShelf() end
end

function CDM.RepositionBuffBarRack()
	PlaceViewer()
	CDM.EditModeLock.SyncBarsLock()
	if shelf then PlaceShelf(Settings()) end
end

function CDM.RefreshBuffBarSkin()
	for item in CDM.BarItems() do
		skinned[item] = nil
		SkinItem(item)
	end
	Restack()
	RefreshPreview()
end

local function OnItemAcquired(_, item)
	SkinItem(item)
	RestackSoon()
end

local function OnAnchorsChanged()
	tries = 0
	PlaceViewer()

	local settings = Settings()
	if not settings.skinEnabled or BarWidth(settings) == fittedWidth then return end
	RefitSoon()
	RefreshPreview()
end

local function OnViewerMoved()
	if isPlacing then return end
	viewerMoved = true
	PlaceViewerSoon()
end

function CDM.InitBuffBarSkin()
	CDM.HookBarViewer(OnItemAcquired, RefitSoon, RestackSoon)
	Anchor.RegisterCallback('CDM.BuffBarSkin', OnAnchorsChanged)

	for item in CDM.BarItems() do SkinItem(item) end
	Restack()

	hooksecurefunc(BuffBarCooldownViewer, 'SetPoint', OnViewerMoved)
	hooksecurefunc(BuffBarCooldownViewer, 'UpdateSystem', PlaceViewer)
end
