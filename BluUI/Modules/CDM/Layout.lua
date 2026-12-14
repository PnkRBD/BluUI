local _, BUI = ...
local CDM = BUI.CDM

local IsSecret = BUI.Tools.IsSecretValue
local SafeNum = BUI.Tools.SafeNum
local Pixel = BUI.Pixel
local FrameData = CDM.FrameData
local GetFrameData = CDM.GetFrameData
local sort = table.sort
local wipe = wipe

local gathered = {}
local orderPosition = {}
local rank = {}
local visible = {}
local iconCache = { essential = {}, utility = {}, buffs = {} }
local iconCacheValid = {}

local rowIcons = {}
local row = { count = 0 }
local rowForced = false
local buffOpacity = 100
local wakeQueued = false

local function ByLayoutIndex(left, right)
	local leftIndex = left.layoutIndex or left:GetID()
	local rightIndex = right.layoutIndex or right:GetID()
	if leftIndex ~= rightIndex then return leftIndex < rightIndex end

	local leftData, rightData = FrameData[left], FrameData[right]
	return (leftData and leftData.trackSeq or 0) < (rightData and rightData.trackSeq or 0)
end

local function ByRank(left, right)
	local leftRank, rightRank = rank[left], rank[right]
	if leftRank ~= rightRank then return leftRank < rightRank end
	return ByLayoutIndex(left, right)
end

local function GatherIcons(key)
	local count = 0
	local buffs = key == 'buffs'

	local customIcons, customCount = CDM.Custom.GetIcons(key)
	for index = 1, customCount do
		local icon = customIcons[index]
		if icon:IsShown() then
			count = count + 1
			gathered[count] = icon
		end
	end

	for frame in CDM.ViewerItems(key) do
		local isIcon = frame.Icon and (buffs or frame.Cooldown)
		if isIcon and (frame:IsShown() or (not buffs and frame.cooldownInfo)) then
			count = count + 1
			gathered[count] = frame
		end
	end

	for index = count + 1, #gathered do gathered[index] = nil end
end

local function SortIcons(key)
	local saved = CDM.GetIconOrder(CDM.GetSettings(key))
	if not saved or #saved == 0 then return sort(gathered, ByLayoutIndex) end

	for position, id in ipairs(saved) do orderPosition[id] = position end
	for index = 1, #gathered do
		local icon = gathered[index]
		local sortKey = CDM.GetSortKey(icon)
		rank[icon] = sortKey and orderPosition[sortKey] or 99999
	end

	sort(gathered, ByRank)
	wipe(orderPosition)
	wipe(rank)
end

function CDM.GetViewerIcons(key)
	local cached = iconCache[key]
	if iconCacheValid[key] then return cached end

	GatherIcons(key)
	SortIcons(key)

	local count = #gathered
	for index = 1, count do cached[index] = gathered[index] end
	for index = count + 1, #cached do cached[index] = nil end

	iconCacheValid[key] = true
	return cached
end

function CDM.InvalidateIconCache(key)
	if key then
		iconCacheValid[key] = nil
	else
		wipe(iconCacheValid)
	end
end

local function ResolveIconIDs(icon, frameData)
	local cooldownInfo = icon.cooldownInfo
	local baseID, overrideID = CDM.CooldownSpellIDs(cooldownInfo)

	if cooldownInfo then
		local cooldownID = SafeNum(cooldownInfo.cooldownID)
		if baseID or overrideID then
			frameData = frameData or GetFrameData(icon)
			frameData.knownBaseID, frameData.knownOverrideID, frameData.knownCooldownID = baseID, overrideID, cooldownID
		elseif frameData and (cooldownID == nil or frameData.knownCooldownID == cooldownID) then
			baseID, overrideID = frameData.knownBaseID, frameData.knownOverrideID
		end
	end

	local storedValue = frameData and SafeNum(frameData.storedValue)
	local customID = frameData and frameData.customSpellID
	return frameData, baseID, overrideID, storedValue, customID
end

local function IsHiddenByUser(key, hiddenIcons, frameData, baseID, overrideID, storedValue)
	if frameData and frameData.customIcon then
		local customKey = frameData.customKey
		return customKey ~= nil and CDM.IsIconHiddenEffective(key, hiddenIcons, customKey)
	end
	return (baseID and hiddenIcons[baseID]) or (overrideID and hiddenIcons[overrideID]) or (storedValue and hiddenIcons[storedValue]) or false
end

function CDM.IsIconHiddenByUser(key, hiddenIcons, icon)
	local frameData, baseID, overrideID, storedValue = ResolveIconIDs(icon, FrameData[icon])
	return IsHiddenByUser(key, hiddenIcons, frameData, baseID, overrideID, storedValue) and true or false
end

local function IconEntryKey(frameData, baseID, overrideID, storedValue)
	if frameData and frameData.customIcon then return frameData.customKey end
	return baseID or overrideID or storedValue
end

local function HideWhenZeroCount(frameData, spellID)
	if frameData and frameData.itemID and frameData.iconType ~= 'trinket' then return C_Item.GetItemCount(frameData.itemID) end
	if not spellID then return nil end

	local charges = C_Spell.GetSpellCharges(spellID)
	if charges and charges.maxCharges > 0 then return SafeNum(charges.currentCharges) end
	return nil
end

function CDM.HideWhenZeroChanged(key)
	local settings = CDM.GetSettings(key)
	if not settings.enabled then return false end
	if not CDM.Viewer(key):IsShown() then return false end

	local hideWhenZero = CDM.GetHideWhenZero(settings)
	local hiddenSlots = settings.hiddenSlots
	local icons = CDM.GetViewerIcons(key)

	for index = 1, #icons do
		if not hiddenSlots[index] then
			local icon = icons[index]
			local frameData, baseID, overrideID, storedValue, customID = ResolveIconIDs(icon, FrameData[icon])
			local entryKey = IconEntryKey(frameData, baseID, overrideID, storedValue)
			if entryKey and hideWhenZero[entryKey] then
				local count = HideWhenZeroCount(frameData, customID or baseID or overrideID)
				if IsSecret(count) or frameData.zeroHidden ~= (count == 0) then return true end
			end
		end
	end
	return false
end

local function ParkHiddenIcon(icon, frameData, anchor)
	frameData.hidden = true
	if frameData.procGlow then CDM.StopProcGlow(icon) end

	local skinVersion = CDM.state.skinVersion
	if frameData.hiddenParked and frameData.anchor == anchor and frameData.hiddenSkinVer == skinVersion then return end

	frameData.anchor = anchor
	frameData.selfPoint = 'TOPLEFT'
	frameData.relPoint = 'TOPLEFT'
	frameData.posCornerX = 0
	frameData.posCornerY = 0

	icon:ClearAllPoints()
	icon:SetPoint('TOPLEFT', anchor, 'TOPLEFT', 0, 0)
	icon:SetAlpha(0)
	icon:EnableMouse(false)
	if icon._tooltipOverlay then icon._tooltipOverlay:EnableMouse(false) end

	frameData.hiddenParked = true
	frameData.hiddenSkinVer = skinVersion
end

local function ClearHiddenIcon(icon, frameData)
	local wasHidden = frameData.hidden
	frameData.hidden = nil
	frameData.hiddenParked = nil
	if not wasHidden then return end

	CDM.ReclaimShownIconStyle(icon)
	CDM.ResumeProcGlow(icon, frameData)
end

local function ParkInactiveHiddenBuffs(anchor, hiddenIcons)
	for icon in CDM.ViewerItems('buffs') do
		if not icon:IsShown() then
			local frameData, baseID, overrideID, storedValue = ResolveIconIDs(icon, FrameData[icon])
			if IsHiddenByUser('buffs', hiddenIcons, frameData, baseID, overrideID, storedValue) then
				ParkHiddenIcon(icon, frameData, anchor)
			elseif frameData then
				ClearHiddenIcon(icon, frameData)
			end
		end
	end
end

local function UpdateHiddenCustomBuffs()
	wakeQueued = false

	local customIcons, customCount = CDM.Custom.GetIcons('buffs')
	for index = 1, customCount do
		local icon = customIcons[index]
		if not icon:IsShown() then CDM.Custom.UpdateIcon(icon) end
	end
end

local function WakeHiddenCustomBuffs()
	if wakeQueued then return end

	local customIcons, customCount = CDM.Custom.GetIcons('buffs')
	for index = 1, customCount do
		local icon = customIcons[index]
		local spellID = not icon:IsShown() and FrameData[icon].customSpellID
		if spellID and (BUI.Tools.GetAuraStacks('player', spellID) or 0) > 0 then
			wakeQueued = true
			return C_Timer.After(0, UpdateHiddenCustomBuffs)
		end
	end
end

local function FilterIcons(key, anchor, settings, icons)
	local buffs = key == 'buffs'
	local hiddenIcons = CDM.GetHiddenIcons(settings)
	local hiddenSlots = settings.hiddenSlots
	local showOnlyOnCD = not buffs and CDM.GetShowOnlyOnCD(settings)
	local hideWhenZero = not buffs and CDM.GetHideWhenZero(settings)
	local cap = CDM.RowCapacity(settings, not buffs)
	local kept, count = 0, 0

	for index = 1, #icons do
		local icon = icons[index]
		local frameData = FrameData[icon]
		local hide = hiddenSlots[index]

		if not hide then
			local baseID, overrideID, storedValue, customID
			frameData, baseID, overrideID, storedValue, customID = ResolveIconIDs(icon, frameData)
			hide = IsHiddenByUser(key, hiddenIcons, frameData, baseID, overrideID, storedValue)

			local entryKey = IconEntryKey(frameData, baseID, overrideID, storedValue)
			local spellID = customID or baseID or overrideID

			if not hide and not buffs and frameData and frameData.customIcon then
				local forced = frameData.customKey and CDM.IsAlwaysShow(settings, frameData.customKey)
				hide = not forced and not CDM.Custom.IsEquippedOrKnownOrInBagsIcon(icon)
			end

			if not hide and showOnlyOnCD and entryKey and showOnlyOnCD[entryKey] then
				hide = spellID and not CDM.IsShowOnlyOnCDActive(spellID)
			end

			if hideWhenZero and entryKey and hideWhenZero[entryKey] then
				local isZero = HideWhenZeroCount(frameData, spellID) == 0
				frameData.zeroHidden = isZero
				if isZero then hide = true end
			end
		end

		if not hide and cap then
			kept = kept + 1
			hide = kept > cap
		end

		if hide then
			ParkHiddenIcon(icon, frameData or GetFrameData(icon), anchor)
		else
			if frameData then ClearHiddenIcon(icon, frameData) end
			if not icon:IsMouseEnabled() then icon:EnableMouse(true) end

			local overlay = icon._tooltipOverlay
			if overlay and not overlay:IsMouseEnabled() then overlay:EnableMouse(true) end

			count = count + 1
			visible[count] = icon
		end
	end

	for index = count + 1, #visible do visible[index] = nil end
	return count
end

local function RowWidthOf(count, width, spacing)
	return count * width + (count > 1 and (count - 1) * spacing or 0)
end

local function RowLeftCorner(boxWidth, rowWidth)
	return Pixel.Snap((boxWidth - rowWidth) / 2)
end

local function IconCornerTop(boxHeight, iconHeight, y)
	return Pixel.Snap(boxHeight / 2 - y - iconHeight / 2)
end

local function RowCenterOffset(count, isLastRow, numRows, centerLastRow, totalWidth, width, spacing)
	local rowWidth = RowWidthOf(count, width, spacing)
	local leftAligned = isLastRow and numRows > 1 and centerLastRow == false
	local rowLeft = leftAligned and 0 or RowLeftCorner(totalWidth, rowWidth)
	return Pixel.Snap(rowLeft + rowWidth / 2 - totalWidth / 2)
end

local function CollapseAnchor(key, anchor, settings)
	local columns = settings.iconsPerRow > 0 and settings.iconsPerRow or 8
	local width = columns * anchor._cachedScaledW + (columns - 1) * anchor._cachedScaledSpacing
	local height = anchor._cachedScaledH
	if settings.vertical then width, height = height, width end

	anchor:SetSize(width, height)
	anchor._layoutW, anchor._layoutH = width, height
	CDM.ApplyAnchorPosition(key)

	anchor._row1W, anchor._topRowW, anchor._bottomRowW = width, width, width
	anchor._row1CenterOffsetX, anchor._topRowCenterOffsetX, anchor._bottomRowCenterOffsetX = 0, 0, 0
	anchor._topEdgeOffset, anchor._bottomEdgeOffset = 0, 0
	anchor:Hide()
end

local function SizeAnchor(key, anchor, settings, count)
	local buffs = key == 'buffs'
	local width, height, spacing = anchor._cachedScaledW, anchor._cachedScaledH, anchor._cachedScaledSpacing
	local stepY = height + spacing
	local vertical = settings.vertical
	local growUp = settings.rowGrowth == 'Up'
	local single = settings.iconsPerRow <= 0
	local perRow = single and count or settings.iconsPerRow

	local row2, row3
	if not buffs then row2, row3 = settings.row2Count, settings.row3Count end

	local numRows, maxCols = CDM.RowMetrics(count, perRow, row2, row3)
	local totalWidth, totalHeight
	if vertical then
		totalWidth = numRows * width + (numRows - 1) * spacing
		totalHeight = maxCols * height + (maxCols - 1) * spacing
	else
		totalWidth = maxCols * width + (maxCols - 1) * spacing
		totalHeight = numRows * height + (numRows - 1) * spacing
	end

	local boxHeight = vertical and totalHeight or height
	anchor:SetSize(totalWidth, boxHeight)
	anchor._layoutW, anchor._layoutH = totalWidth, boxHeight

	local firstCount = CDM.NextRowSize(1, count, perRow)
	local lastCount = firstCount
	if numRows > 1 then
		local placed = 0
		for rowIndex = 1, numRows - 1 do
			placed = placed + CDM.NextRowSize(rowIndex, count - placed, perRow, row2, row3)
		end
		lastCount = count - placed
	end

	local topCount = growUp and lastCount or firstCount
	local bottomCount = growUp and firstCount or lastCount
	anchor._row1W = (single and vertical) and totalWidth or RowWidthOf(firstCount, width, spacing)
	anchor._topRowW = vertical and totalWidth or RowWidthOf(topCount, width, spacing)
	anchor._bottomRowW = vertical and totalWidth or RowWidthOf(bottomCount, width, spacing)

	local upward = growUp and not (single and vertical)
	local topY, bottomY
	if vertical then
		local columnStart = -totalHeight / 2 + height / 2
		local columnEnd = columnStart + (maxCols - 1) * stepY
		if upward then topY, bottomY = columnEnd, columnStart else topY, bottomY = -columnStart, -columnEnd end
	elseif growUp then
		topY, bottomY = (numRows - 1) * stepY, 0
	else
		topY, bottomY = 0, -(numRows - 1) * stepY
	end
	anchor._topEdgeOffset = IconCornerTop(boxHeight, height, topY)
	anchor._bottomEdgeOffset = boxHeight - IconCornerTop(boxHeight, height, bottomY) - height

	if not buffs then
		if vertical then
			anchor._row1CenterOffsetX, anchor._topRowCenterOffsetX, anchor._bottomRowCenterOffsetX = 0, 0, 0
		else
			local centerLast = settings.centerLastRow
			anchor._row1CenterOffsetX = RowCenterOffset(firstCount, false, numRows, centerLast, totalWidth, width, spacing)
			anchor._topRowCenterOffsetX = RowCenterOffset(topCount, growUp, numRows, centerLast, totalWidth, width, spacing)
			anchor._bottomRowCenterOffsetX = RowCenterOffset(bottomCount, not growUp, numRows, centerLast, totalWidth, width, spacing)
		end
	end

	return numRows, perRow, totalWidth, totalHeight, upward
end

local function ApplyIconAlpha(icon, alpha)
	local current = icon:GetAlpha()
	if not IsSecret(current) and current == alpha then return end
	icon:SetAlpha(alpha)
end

local function PlaceIcon(icon, key, anchor, left, top, settings, opacity)
	local frameData = GetFrameData(icon)
	if not icon:IsShown() then icon:Show() end
	if frameData.skinVer ~= CDM.state.skinVersion then CDM.SkinIcon(icon, settings, key) end

	local width, height = anchor._cachedScaledW, anchor._cachedScaledH
	local anchorWidth, anchorHeight = anchor._layoutW, anchor._layoutH
	local unmoved = not frameData.parked and frameData.anchor == anchor
		and frameData.posCornerX == left and frameData.posCornerY == -top
		and frameData.sizeW == width and frameData.sizeH == height
		and frameData.anchorW == anchorWidth and frameData.anchorH == anchorHeight
	if unmoved then return ApplyIconAlpha(icon, opacity / 100) end

	frameData.anchor = anchor
	frameData.sizeW, frameData.sizeH = width, height
	frameData.anchorW, frameData.anchorH = anchorWidth, anchorHeight
	frameData.selfPoint = 'TOPLEFT'
	frameData.relPoint = 'TOPLEFT'
	frameData.posCornerX = left
	frameData.posCornerY = -top

	icon:SetScale(1)
	icon:SetSize(width, height)
	icon:ClearAllPoints()
	icon:SetPoint('TOPLEFT', anchor, 'TOPLEFT', left, -top)

	local wasParked = frameData.parked
	frameData.parked = nil
	frameData.hiddenParked = nil
	icon:SetAlpha(opacity / 100)
	if wasParked then CDM.ResumeProcGlow(icon, frameData) end
end

local function PlaceGrid(key, anchor, settings, count, opacity, numRows, perRow, totalWidth, totalHeight, upward)
	local width, height, spacing = anchor._cachedScaledW, anchor._cachedScaledH, anchor._cachedScaledSpacing
	local stepX, stepY = width + spacing, height + spacing
	local direction = upward and 1 or -1
	local vertical = settings.vertical
	local index, remaining = 1, count

	for rowIndex = 1, numRows do
		local rowSize = CDM.NextRowSize(rowIndex, remaining, perRow, settings.row2Count, settings.row3Count)
		remaining = remaining - rowSize

		if vertical then
			local columnHeight = rowSize * height + (rowSize - 1) * spacing
			local columnStart = -columnHeight / 2 + height / 2
			local left = RowLeftCorner(totalWidth, totalWidth) + (rowIndex - 1) * stepX
			local top = IconCornerTop(totalHeight, height, columnStart * direction)
			for column = 0, rowSize - 1 do
				PlaceIcon(visible[index], key, anchor, left, top - column * stepY * direction, settings, opacity)
				index = index + 1
			end
		else
			local rowWidth = rowSize * width + (rowSize - 1) * spacing
			local leftAligned = rowIndex == numRows and numRows > 1 and settings.centerLastRow == false
			local left = leftAligned and 0 or RowLeftCorner(totalWidth, rowWidth)
			local top = IconCornerTop(anchor._layoutH, height, (rowIndex - 1) * stepY * direction)
			for column = 0, rowSize - 1 do
				PlaceIcon(visible[index], key, anchor, left + column * stepX, top, settings, opacity)
				index = index + 1
			end
		end
	end
end

local function FitBuffIcon(icon, anchor, settings, width, height)
	local frameData = GetFrameData(icon)
	if frameData.skinVer ~= CDM.state.skinVersion then CDM.SkinIcon(icon, settings, 'buffs') end
	frameData.anchor = anchor

	local scale = icon:GetScale()
	if frameData.sizeW == width and frameData.sizeH == height and scale <= 1.01 and scale >= 0.99 then return end

	frameData.sizeW, frameData.sizeH = width, height
	icon:SetScale(1)
	icon:SetSize(width, height)
end

local function PlaceInRow(icon, anchor, x, y, alpha)
	local frameData = FrameData[icon]
	local left = Pixel.Snap(anchor._layoutW / 2 + x - frameData.sizeW / 2)
	local top = -Pixel.Snap(anchor._layoutH / 2 - y - frameData.sizeH / 2)
	local wasParked = frameData.parked

	if wasParked or frameData.posCornerX ~= left or frameData.posCornerY ~= top then
		frameData.selfPoint = 'TOPLEFT'
		frameData.relPoint = 'TOPLEFT'
		frameData.posCornerX = left
		frameData.posCornerY = top
		icon:ClearAllPoints()
		icon:SetPoint('TOPLEFT', anchor, 'TOPLEFT', left, top)
	end

	frameData.parked = nil
	icon:SetAlpha(alpha)
	if wasParked then CDM.ResumeProcGlow(icon, frameData) end
end

local function RowUnchanged(anchor, count, skinVersion)
	for index = 1, count do
		local icon = visible[index]
		if icon ~= rowIcons[index] then return false end

		local frameData = FrameData[icon]
		if not frameData or frameData.parked or frameData.anchor ~= anchor or frameData.skinVer ~= skinVersion then return false end
	end
	return true
end

local function LayRow(anchor, settings, count)
	if count == 0 then
		row.count = 0
		return anchor:Hide()
	end
	if not anchor._opacityHidden then anchor:Show() end

	local width = Pixel.Scale(settings.iconWidth)
	local height = Pixel.Scale(settings.iconHeight)
	local spacing = Pixel.Scale(settings.spacing)
	local vertical = settings.vertical
	local growUp = settings.rowGrowth == 'Up'
	local alpha = buffOpacity / 100
	local skinVersion = CDM.state.skinVersion
	anchor._cachedScaledW, anchor._cachedScaledH = width, height

	local sameInputs = not rowForced and count == row.count
		and width == row.width and height == row.height and spacing == row.spacing
		and vertical == row.vertical and growUp == row.growUp and alpha == row.alpha
		and anchor._layoutW == row.anchorWidth and anchor._layoutH == row.anchorHeight
	if sameInputs and RowUnchanged(anchor, count, skinVersion) then return end
	rowForced = false

	for index = 1, count do FitBuffIcon(visible[index], anchor, settings, width, height) end

	local stepX = Pixel.Snap(width + spacing)
	local stepY = Pixel.Snap(height + spacing)
	if vertical then
		local step = growUp and stepY or -stepY
		for index = 1, count do PlaceInRow(visible[index], anchor, 0, (index - 1) * step, alpha) end
	else
		local start = Pixel.Snap(-((count - 1) * stepX) / 2)
		for index = 1, count do PlaceInRow(visible[index], anchor, start + (index - 1) * stepX, 0, alpha) end
	end

	for index = 1, count do rowIcons[index] = visible[index] end
	for index = count + 1, #rowIcons do rowIcons[index] = nil end

	row.count, row.width, row.height, row.spacing = count, width, height, spacing
	row.vertical, row.growUp, row.alpha = vertical, growUp, alpha
	row.anchorWidth, row.anchorHeight = anchor._layoutW, anchor._layoutH
end

local function RecentreBuffs()
	local anchor = CDM.Anchors.buffs
	if not anchor then return end

	local settings = CDM.GetSettings('buffs')
	if not settings.enabled then return end

	CDM.InvalidateIconCache('buffs')
	LayRow(anchor, settings, FilterIcons('buffs', anchor, settings, CDM.GetViewerIcons('buffs')))
end

CDM.MarkBuffCenterDirty = BUI.Dispatcher.New(RecentreBuffs)

function CDM.CenterBuffsNow()
	rowForced = true
	RecentreBuffs()
end

CDM.SetupBuffCentering = CDM.CenterBuffsNow

function CDM.RefreshBuffOpacityCache()
	local opacity = CDM.GetContextualOpacity()
	if opacity == buffOpacity then return end

	buffOpacity = opacity
	rowForced = true
	CDM.MarkBuffCenterDirty()
end

function CDM.ApplyIconPositions(key)
	local anchor = CDM.Anchors[key]
	if not anchor then return end

	local settings = CDM.GetSettings(key)
	if not settings.enabled then return end

	local buffs = key == 'buffs'
	if buffs then ParkInactiveHiddenBuffs(anchor, CDM.GetHiddenIcons(settings)) end

	anchor._cachedScaledW = Pixel.Scale(settings.iconWidth)
	anchor._cachedScaledH = Pixel.Scale(settings.iconHeight)
	anchor._cachedScaledSpacing = Pixel.Scale(settings.spacing)

	if not CDM.Viewer(key):IsShown() then return anchor:Hide() end
	if buffs then WakeHiddenCustomBuffs() end

	local icons = CDM.GetViewerIcons(key)
	if #icons == 0 then return CollapseAnchor(key, anchor, settings) end

	local count = FilterIcons(key, anchor, settings, icons)
	if count == 0 then
		if buffs then row.count = 0 end
		return anchor:Hide()
	end

	local opacity = CDM.GetContextualOpacity()
	local numRows, perRow, totalWidth, totalHeight, upward = SizeAnchor(key, anchor, settings, count)
	CDM.ApplyAnchorPosition(key)
	if not anchor._opacityHidden then anchor:Show() end

	if not buffs then return PlaceGrid(key, anchor, settings, count, opacity, numRows, perRow, totalWidth, totalHeight, upward) end

	for index = 1, count do ApplyIconAlpha(visible[index], opacity / 100) end
	LayRow(anchor, settings, count)
	return true
end

function CDM.LayoutAllViewers()
	for index = 1, CDM.VIEWER_KEYS_COUNT do
		CDM.ApplyIconPositions(CDM.VIEWER_KEYS[index])
	end
end

local function AnchorChanged(anchor)
	local name = anchor:GetName()
	local followed = BUI.Anchor.IsFollowed(name)
	local size, offset, position = false, false, false

	local width, height = anchor:GetSize()
	local boxChanged = anchor._lastW ~= width or anchor._lastH ~= height
		or anchor._lastTopRowW ~= anchor._topRowW or anchor._lastRow1W ~= anchor._row1W
	if boxChanged or anchor._lastBottomRowW ~= anchor._bottomRowW then
		anchor._lastW, anchor._lastH = width, height
		anchor._lastTopRowW = anchor._topRowW
		anchor._lastRow1W = anchor._row1W
		anchor._lastBottomRowW = anchor._bottomRowW
		size = followed and (boxChanged or BUI.Anchor.ReadsBottomWidth(name))
	end

	local offsetChanged = anchor._lastTopOffset ~= anchor._topEdgeOffset or anchor._lastBottomOffset ~= anchor._bottomEdgeOffset
		or anchor._lastRow1Offset ~= anchor._row1CenterOffsetX
		or anchor._lastTopRowOffset ~= anchor._topRowCenterOffsetX
		or anchor._lastBottomRowOffset ~= anchor._bottomRowCenterOffsetX
	if offsetChanged then
		anchor._lastTopOffset = anchor._topEdgeOffset
		anchor._lastBottomOffset = anchor._bottomEdgeOffset
		anchor._lastRow1Offset = anchor._row1CenterOffsetX
		anchor._lastTopRowOffset = anchor._topRowCenterOffsetX
		anchor._lastBottomRowOffset = anchor._bottomRowCenterOffsetX
		offset = followed
	end

	if anchor._lastSnapX ~= anchor._snappedCenterX or anchor._lastSnapY ~= anchor._snappedCenterY then
		anchor._lastSnapX, anchor._lastSnapY = anchor._snappedCenterX, anchor._snappedCenterY
		position = followed
	end

	return size or offset or position
end

function CDM.NotifyDependents()
	local changed = false
	for index = 1, CDM.VIEWER_KEYS_COUNT do
		local anchor = CDM.Anchors[CDM.VIEWER_KEYS[index]]
		if anchor and AnchorChanged(anchor) then changed = true end
	end

	if changed then
		if CDM.state.initComplete then CDM.NotifyAnchoredFrames() end
		BUI.Anchor.OnAnchorSizeChanged()
	end
	CDM.Keybinds.Apply()
end

function CDM.RefreshLayoutOnly()
	CDM.InvalidateIconCache()
	CDM.LayoutAllViewers()
	CDM.NotifyDependents()
	if CDM.state.initComplete then CDM.NotifyAnchoredFrames() end
	CDM.RefreshBuffsPreview()
	CDM.SetupBuffCentering()
end
