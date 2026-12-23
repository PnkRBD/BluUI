local _, BUI = ...

local ipairs, pairs, wipe = ipairs, pairs, wipe
local sort = table.sort

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local SafeNum = BUI.Tools.SafeNum
local FrameData, GetFrameData = CDM.FrameData, CDM.GetFrameData

-- icons you never dragged come after the ones you did
local UNSORTED = 99999

local iconLists = { essential = {}, utility = {}, buffs = {} }
local isListed = {}
local position, rank = {}, {}

local function ByGame(left, right)
	local leftIndex, rightIndex = left.layoutIndex or 0, right.layoutIndex or 0
	if leftIndex ~= rightIndex then return leftIndex < rightIndex end
	local leftData, rightData = FrameData[left], FrameData[right]
	return (leftData and leftData.trackSeq or 0) < (rightData and rightData.trackSeq or 0)
end

local function ByRank(left, right)
	if rank[left] ~= rank[right] then return rank[left] < rank[right] end
	return ByGame(left, right)
end

local function CollectIcons(key, list)
	wipe(list)
	local customIcons, customCount = CDM.Custom.GetIcons(key)
	for index = 1, customCount do
		if customIcons[index]:IsShown() then list[#list + 1] = customIcons[index] end
	end
	-- a cooldown can be hidden by the game and still have a spell, a buff can't
	for item in CDM.ViewerItems(key) do
		local isBuff = key == 'buffs'
		local wanted = item.Icon and (isBuff or item.Cooldown) and (item:IsShown() or not isBuff and item.cooldownInfo)
		if wanted then list[#list + 1] = item end
	end
end

local function SortIcons(key, list)
	local order = CDM.GetIconOrder(CDM.GetSettings(key))
	if not order or #order == 0 then return sort(list, ByGame) end

	for index, id in ipairs(order) do position[id] = index end
	for _, icon in ipairs(list) do
		local sortKey = CDM.GetSortKey(icon)
		rank[icon] = sortKey and position[sortKey] or UNSORTED
	end
	sort(list, ByRank)
	wipe(position)
	wipe(rank)
end

function CDM.GetViewerIcons(key)
	local list = iconLists[key]
	if isListed[key] then return list end
	CollectIcons(key, list)
	SortIcons(key, list)
	isListed[key] = true
	return list
end

function CDM.InvalidateIconCache(key)
	if key then isListed[key] = nil else wipe(isListed) end
end

-- what an icon is saved under. in a fight the ids can be secret, then the last ones we saw count
local function EntryIDs(icon)
	local iconData = GetFrameData(icon)
	if iconData.customIcon then return iconData.customKey end

	local cooldownInfo = icon.cooldownInfo
	if not cooldownInfo then return nil end
	local baseID, overrideID = CDM.CooldownSpellIDs(cooldownInfo)
	local cooldownID = SafeNum(cooldownInfo.cooldownID)
	if baseID or overrideID then
		iconData.knownBaseID, iconData.knownOverrideID, iconData.knownCooldownID = baseID, overrideID, cooldownID
	elseif cooldownID == nil or iconData.knownCooldownID == cooldownID then
		return iconData.knownBaseID, iconData.knownOverrideID
	end
	return baseID, overrideID
end

local function IsHiddenByUser(key, hiddenIcons, entryID, overrideID)
	return CDM.IsIconHiddenEffective(key, hiddenIcons, entryID) or overrideID ~= nil and CDM.IsIconHiddenEffective(key, hiddenIcons, overrideID)
end

function CDM.IsIconHiddenByUser(key, hiddenIcons, icon)
	return IsHiddenByUser(key, hiddenIcons, EntryIDs(icon))
end

-- nil when it has nothing to count, or the game won't say
local function CountLeft(iconData, spellID)
	if iconData.itemID and iconData.iconType ~= 'trinket' then return C_Item.GetItemCount(iconData.itemID) end
	local charges = spellID and C_Spell.GetSpellCharges(spellID)
	return charges and charges.maxCharges > 0 and SafeNum(charges.currentCharges) or nil
end

function CDM.HideWhenZeroChanged(key)
	local settings = CDM.GetSettings(key)
	if not settings.enabled or not CDM.Viewer(key):IsShown() then return false end

	local hideWhenZero = CDM.GetHideWhenZero(settings)
	for index, icon in ipairs(CDM.GetViewerIcons(key)) do
		local baseID, overrideID = EntryIDs(icon)
		local entryID = baseID or overrideID
		if entryID and hideWhenZero[entryID] and not settings.hiddenSlots[index] then
			local iconData = FrameData[icon]
			local isZero = CountLeft(iconData, iconData.customSpellID or entryID) == 0
			if iconData.zeroHidden ~= isZero then return true end
		end
	end
	return false
end

local function HideIcon(icon, anchor)
	local iconData, skinVersion = FrameData[icon], CDM.state.skinVersion
	iconData.hidden = true
	if iconData.procGlow then CDM.StopProcGlow(icon) end
	if iconData.hiddenParked and iconData.anchor == anchor and iconData.hiddenSkinVer == skinVersion then return end
	iconData.hiddenParked, iconData.hiddenSkinVer = true, skinVersion

	iconData.anchor = anchor
	iconData.posCornerX, iconData.posCornerY = 0, 0
	icon:ClearAllPoints()
	icon:SetPoint('TOPLEFT', anchor, 'TOPLEFT', 0, 0)
	icon:SetAlpha(0)
	icon:EnableMouse(false)
	if icon._tooltipOverlay then icon._tooltipOverlay:EnableMouse(false) end
end

local function UnhideIcon(icon)
	local iconData = FrameData[icon]
	if not iconData.hidden then return end
	iconData.hidden, iconData.hiddenParked = nil, nil
	CDM.ReclaimShownIconStyle(icon)
	CDM.ResumeProcGlow(icon, iconData)
end

-- the list only has the ones that are up, the rest gets sorted out here
local function HideInactiveBuffs(anchor, hiddenIcons)
	for icon in CDM.ViewerItems('buffs') do
		if not icon:IsShown() then
			if CDM.IsIconHiddenByUser('buffs', hiddenIcons, icon) then HideIcon(icon, anchor) else UnhideIcon(icon) end
		end
	end
end

local UpdateHiddenCustomBuffs = BUI.Dispatcher.New(function()
	local icons, count = CDM.Custom.GetIcons('buffs')
	for index = 1, count do
		if not icons[index]:IsShown() then CDM.Custom.UpdateIcon(icons[index]) end
	end
end)

local function WakeCustomBuffs()
	local icons, count = CDM.Custom.GetIcons('buffs')
	for index = 1, count do
		local spellID = not icons[index]:IsShown() and FrameData[icons[index]].customSpellID
		if spellID and (BUI.Tools.GetAuraStacks(spellID) or 0) > 0 then return UpdateHiddenCustomBuffs() end
	end
end

-- the last check can swap the spell on the icon, so it comes in from outside
local function IsUnwanted(icon, settings, showOnlyOnCD, entryID, spellID)
	if FrameData[icon].customIcon and not CDM.IsAlwaysShow(settings, entryID) and not CDM.Custom.IsEquippedOrKnownOrInBagsIcon(icon) then return true end
	return entryID and showOnlyOnCD[entryID] and not CDM.IsShowOnlyOnCDActive(spellID)
end

local visible = {}

-- sorts out who gets a place, the rest gets hidden
local function FilterIcons(key, anchor, settings)
	local isBuff = key == 'buffs'
	local hiddenIcons, hiddenSlots = CDM.GetHiddenIcons(settings), settings.hiddenSlots
	local showOnlyOnCD, hideWhenZero = CDM.GetShowOnlyOnCD(settings), CDM.GetHideWhenZero(settings)
	local most = CDM.RowCapacity(settings, not isBuff) or math.huge
	local tooltips = BUI.GetDB().cdm.showTooltips ~= false

	wipe(visible)
	for index, icon in ipairs(CDM.GetViewerIcons(key)) do
		local baseID, overrideID = EntryIDs(icon)
		local iconData, entryID = FrameData[icon], baseID or overrideID
		local spellID = iconData.customSpellID or entryID
		local hide = hiddenSlots[index] or IsHiddenByUser(key, hiddenIcons, baseID, overrideID)
			or not isBuff and IsUnwanted(icon, settings, showOnlyOnCD, entryID, spellID)
		if not isBuff and not hiddenSlots[index] and entryID and hideWhenZero[entryID] then
			iconData.zeroHidden = CountLeft(iconData, spellID) == 0
			hide = hide or iconData.zeroHidden
		end

		if hide or #visible >= most then
			HideIcon(icon, anchor)
		else
			UnhideIcon(icon)
			local hover = icon._tooltipOverlay or icon
			if hover:IsMouseMotionEnabled() ~= tooltips then hover:SetMouseMotionEnabled(tooltips) end
			visible[#visible + 1] = icon
		end
	end
	return #visible
end

local function Span(count, size, spacing)
	return count * size + (count - 1) * spacing
end

local function Measure(anchor, settings)
	anchor._cachedScaledW = Pixel.Scale(settings.iconWidth)
	anchor._cachedScaledH = Pixel.Scale(settings.iconHeight)
	anchor._cachedScaledSpacing = Pixel.Scale(settings.spacing)
end

local function SetBox(anchor, width, height)
	anchor:SetSize(width, height)
	anchor._layoutW, anchor._layoutH = width, height
end

-- no icons at all, whatever hangs on it still needs a width
local function Collapse(key, anchor, settings)
	local columns = settings.iconsPerRow > 0 and settings.iconsPerRow or 8
	local width = Span(columns, anchor._cachedScaledW, anchor._cachedScaledSpacing)
	local height = anchor._cachedScaledH
	if settings.vertical then width, height = height, width end

	SetBox(anchor, width, height)
	anchor._row1W, anchor._topRowW, anchor._bottomRowW = width, width, width
	anchor._row1CenterOffsetX, anchor._topRowCenterOffsetX, anchor._bottomRowCenterOffsetX = 0, 0, 0
	anchor._topEdgeOffset, anchor._bottomEdgeOffset = 0, 0
	CDM.ApplyAnchorPosition(key)
	anchor:Hide()
end

-- the grid of the last layout: icons per row, and the most in any of them
local rows = {}
local widest = 0

local function FillRows(settings, count, isBuff)
	local perRow = settings.iconsPerRow > 0 and settings.iconsPerRow or count
	local row2, row3 = settings.row2Count, settings.row3Count
	if isBuff then row2, row3 = nil, nil end

	wipe(rows)
	widest = 0
	while count > 0 do
		local size = CDM.NextRowSize(#rows + 1, count, perRow, row2, row3)
		rows[#rows + 1] = size
		widest = math.max(widest, size)
		count = count - size
	end
end

local function RowLeft(anchor, settings, row)
	if row > 1 and row == #rows and settings.centerLastRow == false then return 0 end
	return Pixel.Snap((anchor._layoutW - Span(rows[row], anchor._cachedScaledW, anchor._cachedScaledSpacing)) / 2)
end

-- how wide a row is, and how far its middle is from the middle of the box
local function RowShape(anchor, settings, row)
	if settings.vertical then return anchor._layoutW, 0 end
	local width = Span(rows[row], anchor._cachedScaledW, anchor._cachedScaledSpacing)
	return width, Pixel.Snap(RowLeft(anchor, settings, row) + width / 2 - anchor._layoutW / 2)
end

local function SizeAnchor(anchor, settings, isBuff)
	local width, height, spacing = anchor._cachedScaledW, anchor._cachedScaledH, anchor._cachedScaledSpacing
	local vertical, growUp = settings.vertical, settings.rowGrowth == 'Up'
	if vertical then
		SetBox(anchor, Span(#rows, width, spacing), Span(widest, height, spacing))
	else
		SetBox(anchor, Span(widest, width, spacing), height)
	end

	-- the box is only one row high, the others stick out
	local overhang = vertical and 0 or -Pixel.Snap((#rows - 1) * (height + spacing))
	anchor._topEdgeOffset = growUp and overhang or 0
	anchor._bottomEdgeOffset = growUp and 0 or overhang

	anchor._row1W, anchor._row1CenterOffsetX = RowShape(anchor, settings, 1)
	if vertical and settings.iconsPerRow > 0 then anchor._row1W = Span(rows[1], width, spacing) end
	anchor._topRowW, anchor._topRowCenterOffsetX = RowShape(anchor, settings, growUp and #rows or 1)
	anchor._bottomRowW, anchor._bottomRowCenterOffsetX = RowShape(anchor, settings, growUp and 1 or #rows)
	if isBuff then anchor._row1CenterOffsetX, anchor._topRowCenterOffsetX, anchor._bottomRowCenterOffsetX = 0, 0, 0 end
end

local function PlaceIcon(icon, anchor, left, top, alpha)
	local iconData = FrameData[icon]
	local width, height = anchor._cachedScaledW, anchor._cachedScaledH
	local wasParked = iconData.parked
	if wasParked or iconData.anchor ~= anchor or iconData.posCornerX ~= left or iconData.posCornerY ~= -top
		or iconData.sizeW ~= width or iconData.sizeH ~= height then
		iconData.parked, iconData.anchor = nil, anchor
		iconData.posCornerX, iconData.posCornerY = left, -top
		iconData.sizeW, iconData.sizeH = width, height
		icon:SetScale(1)
		icon:SetSize(width, height)
		icon:ClearAllPoints()
		icon:SetPoint('TOPLEFT', anchor, 'TOPLEFT', left, -top)
	end
	icon:SetAlpha(alpha)
	if wasParked then CDM.ResumeProcGlow(icon, iconData) end
end

-- a single column always runs down, whatever the growth says
local function PlaceGrid(anchor, settings, alpha)
	local width, height, spacing = anchor._cachedScaledW, anchor._cachedScaledH, anchor._cachedScaledSpacing
	local stepX, stepY = width + spacing, height + spacing
	local vertical = settings.vertical
	local growUp = settings.rowGrowth == 'Up' and not (vertical and settings.iconsPerRow <= 0)
	if growUp then stepY = -stepY end

	local first = 0
	for row, size in ipairs(rows) do
		local left, top
		if vertical then
			local reach = (Span(size, height, spacing) - height) / 2
			left = (row - 1) * stepX
			top = Pixel.Snap(anchor._layoutH / 2 - (growUp and -reach or reach) - height / 2)
		else
			left, top = RowLeft(anchor, settings, row), Pixel.Snap((row - 1) * stepY)
		end
		for index = 0, size - 1 do
			local x, y = index * stepX, 0
			if vertical then x, y = 0, index * stepY end
			PlaceIcon(visible[first + index + 1], anchor, left + x, top + y, alpha)
		end
		first = first + size
	end
end

-- buffs are one row out of the middle, however many rows are set
local function PlaceBuffs(anchor, settings, count, alpha)
	local width, height, spacing = anchor._cachedScaledW, anchor._cachedScaledH, anchor._cachedScaledSpacing
	local stepX, stepY = Pixel.Snap(width + spacing), Pixel.Snap(height + spacing)
	local startX = Pixel.Snap(-((count - 1) * stepX) / 2)
	if settings.vertical then startX, stepX = 0, 0 else stepY = 0 end
	if settings.rowGrowth ~= 'Up' then stepY = -stepY end

	for index = 1, count do
		local x, y = startX + (index - 1) * stepX, (index - 1) * stepY
		local left = Pixel.Snap(anchor._layoutW / 2 + x - width / 2)
		local top = Pixel.Snap(anchor._layoutH / 2 - y - height / 2)
		PlaceIcon(visible[index], anchor, left, top, alpha)
	end
end

local function LayBuffs(anchor, settings, count)
	if count == 0 then return anchor:Hide() end
	if not anchor._opacityHidden then anchor:Show() end
	for _, icon in ipairs(visible) do CDM.SkinIcon(icon, settings, 'buffs') end
	PlaceBuffs(anchor, settings, count, CDM.GetContextualOpacity() / 100)
end

function CDM.CenterBuffsNow()
	local anchor, settings = CDM.Anchors.buffs, CDM.GetSettings('buffs')
	if not anchor or not settings.enabled then return end
	Measure(anchor, settings)
	CDM.InvalidateIconCache('buffs')
	LayBuffs(anchor, settings, FilterIcons('buffs', anchor, settings))
end

CDM.MarkBuffCenterDirty = BUI.Dispatcher.New(CDM.CenterBuffsNow)

-- true when the buffs got their places, so nobody has to do them again
function CDM.ApplyIconPositions(key)
	local anchor, settings = CDM.Anchors[key], CDM.GetSettings(key)
	if not anchor or not settings.enabled then return end
	local isBuff = key == 'buffs'
	if isBuff then HideInactiveBuffs(anchor, CDM.GetHiddenIcons(settings)) end
	Measure(anchor, settings)
	if not CDM.Viewer(key):IsShown() then return anchor:Hide() end

	if isBuff then WakeCustomBuffs() end
	if #CDM.GetViewerIcons(key) == 0 then return Collapse(key, anchor, settings) end
	local count = FilterIcons(key, anchor, settings)
	if count == 0 then return anchor:Hide() end

	FillRows(settings, count, isBuff)
	SizeAnchor(anchor, settings, isBuff)
	CDM.ApplyAnchorPosition(key)
	if isBuff then
		LayBuffs(anchor, settings, count)
		return true
	end

	if not anchor._opacityHidden then anchor:Show() end
	for _, icon in ipairs(visible) do
		if not icon:IsShown() then icon:Show() end
		CDM.SkinIcon(icon, settings, key)
	end
	PlaceGrid(anchor, settings, CDM.GetContextualOpacity() / 100)
end

function CDM.LayoutAllViewers()
	for _, key in ipairs(CDM.VIEWER_KEYS) do CDM.ApplyIconPositions(key) end
end

local SHAPE_FIELDS = {
	'_layoutW', '_layoutH', '_row1W', '_topRowW', '_topEdgeOffset', '_bottomEdgeOffset', '_row1CenterOffsetX',
	'_topRowCenterOffsetX', '_bottomRowCenterOffsetX', '_snappedCenterX', '_snappedCenterY',
}
local lastShapes = { essential = {}, utility = {}, buffs = {} }

local function Remember(shape, anchor, field)
	if shape[field] == anchor[field] then return false end
	shape[field] = anchor[field]
	return true
end

local function ShapeChanged(key, anchor)
	local shape, name = lastShapes[key], anchor:GetName()
	local changed = Remember(shape, anchor, '_bottomRowW') and BUI.Anchor.ReadsBottomWidth(name)
	for _, field in ipairs(SHAPE_FIELDS) do changed = Remember(shape, anchor, field) or changed end
	return changed and BUI.Anchor.IsFollowed(name)
end

function CDM.NotifyDependents()
	local changed = false
	for key, anchor in pairs(CDM.Anchors) do changed = ShapeChanged(key, anchor) or changed end
	if changed then
		CDM.NotifyAnchoredFrames()
		BUI.Anchor.OnAnchorSizeChanged()
	end
	CDM.Keybinds.Apply()
end

function CDM.RefreshLayoutOnly()
	CDM.InvalidateIconCache()
	CDM.LayoutAllViewers()
	CDM.NotifyDependents()
	if CDM.state.initialized then CDM.NotifyAnchoredFrames() end
	CDM.RefreshBuffsPreview()
	CDM.CenterBuffsNow()
end
