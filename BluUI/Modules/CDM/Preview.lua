local _, BUI = ...

local CDM = BUI.CDM
local Pixel = BUI.Pixel

local ICON_COUNT = 7

local preview

local function CreateIcon(parent, index)
	local icon = CreateFrame('Frame', nil, parent)
	icon.Icon = icon:CreateTexture(nil, 'ARTWORK')
	icon.Icon:SetTexture(CDM.PreviewIcons[(index - 1) % #CDM.PreviewIcons + 1])

	local overlay = CreateFrame('Frame', nil, icon)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(icon:GetFrameLevel() + 20)
	icon.count = overlay:CreateFontString(nil, 'OVERLAY')
	icon.timer = overlay:CreateFontString(nil, 'OVERLAY')
	return icon
end

local function StyleText(icon, text, content, settings, prefix)
	local point, color = settings[prefix .. 'Position'], settings[prefix .. 'Color']
	text:ClearAllPoints()
	text:SetPoint(point, icon.Icon, point, settings[prefix .. 'OffsetX'], settings[prefix .. 'OffsetY'])
	Pixel.ApplyFont(text, settings[prefix .. 'Size'], BUI.GetCDMFont())
	text:SetText(content)
	text:SetTextColor(color[1], color[2], color[3], color[4])
end

local function StyleIcon(icon, index, settings)
	local edge, color = Pixel.Scale(settings.borderSize), settings.borderColor
	icon:SetSize(Pixel.Scale(settings.iconWidth), Pixel.Scale(settings.iconHeight))
	icon.Icon:ClearAllPoints()
	icon.Icon:SetPoint('TOPLEFT', edge, -edge)
	icon.Icon:SetPoint('BOTTOMRIGHT', -edge, edge)
	icon.Icon:SetTexCoord(CDM.GetAspectTexCoords(settings.zoom, settings.iconWidth, settings.iconHeight, settings.keepAspectRatio))

	if settings.borderSize > 0 then
		Pixel.ApplyBorder(icon, settings.borderSize, color[1], color[2], color[3], color[4])
	else
		Pixel.HideBorder(icon)
	end

	-- no numbers on the first one
	StyleText(icon, icon.count, index > 1 and index or '', settings, 'text')
	StyleText(icon, icon.timer, index > 1 and index + 3 or '', settings, 'cooldownText')
end

local function LayoutIcons(settings)
	local width, height, gap = Pixel.Scale(settings.iconWidth), Pixel.Scale(settings.iconHeight), Pixel.Scale(settings.spacing)
	local perRow = settings.iconsPerRow > 0 and settings.iconsPerRow or ICON_COUNT
	local rowStep = (settings.rowGrowth == 'Up' and 1 or -1) * (height + gap)
	local rowCount, columnCount = CDM.RowMetrics(ICON_COUNT, perRow, settings.row2Count, settings.row3Count)

	local index = 0
	for row = 1, rowCount do
		local rowSize = CDM.NextRowSize(row, ICON_COUNT - index, perRow, settings.row2Count, settings.row3Count)
		local rowWidth = rowSize * width + (rowSize - 1) * gap
		for column = 0, rowSize - 1 do
			index = index + 1
			local icon = preview.icons[index]
			StyleIcon(icon, index, settings)
			icon:ClearAllPoints()
			icon:SetPoint('CENTER', math.floor((width - rowWidth) / 2 + column * (width + gap)), math.floor(rowStep * (row - 1)))
		end
	end
	-- one row high like the real one, the others stick out
	preview:SetSize(columnCount * (width + gap) - gap, height)
end

local function PlacePreview()
	local settings = CDM.GetSettings('buffs')

	-- edit mode brings its own box, and it has to be on top
	local isEditing = BUI.EditMode.isOpen
	preview:SetFrameStrata(isEditing and 'MEDIUM' or 'TOOLTIP')
	preview:EnableMouse(not isEditing)
	preview.title:SetShown(not isEditing)

	preview.isAnchored = BUI.ResolveAnchorFrame(settings.anchorFrame) ~= nil
	if preview.isAnchored then
		BUI.Anchor.ApplyPosition(preview, settings)
		preview.title:SetText('Anchored to Frame | Right-Click to Lock')
		return
	end
	preview:ClearAllPoints()
	preview:SetPoint('CENTER', settings.centerHorizontally and 0 or settings.positionX, settings.positionY)
	preview.title:SetText('Drag to Reposition | Right-Click to Lock')
end

local function UpdatePreview()
	LayoutIcons(CDM.GetSettings('buffs'))
	PlacePreview()
end

local function SavePosition()
	local settings = CDM.GetSettings('buffs')
	local x, y = preview:GetCenter()
	local screenX, screenY = UIParent:GetCenter()
	if not settings.centerHorizontally then settings.positionX = x - screenX end
	settings.positionY = y - screenY
	CDM.RefreshAll()
end

local function OnDragStart()
	if not preview.isAnchored then preview:StartMoving() end
end

local function OnDragStop()
	preview:StopMovingOrSizing()
	if not preview.isAnchored then SavePosition() end
end

local function OnMouseUp(_, button)
	if button ~= 'RightButton' then return end
	preview:Hide()
	BUI.NotifyModuleChange('cdmBuffsPreview')
end

local function CreatePreview()
	preview = CreateFrame('Frame', 'BUI_CDM_BuffsPreview', UIParent)
	CDM.state.buffsPreview = preview
	preview:SetMovable(true)
	preview:RegisterForDrag('LeftButton')
	preview:SetClampedToScreen(true)

	preview.title = preview:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(preview.title, 11, BUI.GetGlobalFont())
	preview.title:SetPoint('BOTTOM', preview, 'TOP', 0, Pixel.Scale(5))

	preview.icons = {}
	for index = 1, ICON_COUNT do preview.icons[index] = CreateIcon(preview, index) end

	preview:SetScript('OnDragStart', OnDragStart)
	preview:SetScript('OnDragStop', OnDragStop)
	preview:SetScript('OnMouseUp', OnMouseUp)
end

function CDM.ShowBuffsPreview()
	if not preview then CreatePreview() end
	preview:Show()
	UpdatePreview()
end

function CDM.HideBuffsPreview()
	if preview then preview:Hide() end
end

function CDM.RefreshBuffsPreview()
	if preview and preview:IsShown() then UpdatePreview() end
end

-- when it only moves, the icons don't have to be drawn again
function CDM.PlaceBuffsPreview()
	if preview and preview:IsShown() then PlacePreview() end
end
