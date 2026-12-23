local _, BUI = ...

local BUILib = BUI.BUILibClient
local Widget = BUILib.Widget
local Skin = BUI.Skinning
local Readout = Skin.Readout
local IsSecret = BUI.Tools.IsSecretValue
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local PALETTE = Skin.PALETTE
local CARD = { fill = PALETTE.card, edge = PALETTE.edge }

local TOP, SIDE, BOTTOM = -60, 22, 12
local LABEL_ZONE = 100
local SLOT = { size = 40, gap = 6 }
local MODEL = { gap = 6, height = 384 }
MODEL.width = 186 + (LABEL_ZONE - MODEL.gap) * 2
MODEL.x = SIDE + SLOT.size + MODEL.gap
SLOT.rightX = MODEL.x + MODEL.width + MODEL.gap
local SIDEBAR = { width = 264, gap = 22, paneGap = 8 }
SIDEBAR.x = SLOT.rightX + SLOT.size + SIDEBAR.gap
local SHEET = {
	level = 100,
	width = SIDEBAR.x + SIDEBAR.width + SIDE,
	height = MODEL.height + SLOT.size + BOTTOM + 64,
}

local HEADER = { height = 48, levelX = 13, levelSize = 30, nameSize = 16, nameGap = 6, specSize = 11, specGap = 1 }
local LABEL = { itemLevel = 11, track = 10, enchant = 9, x = MODEL.gap + 5, y = 13, enchantWidth = 81, enchantHeight = 14 }
local BADGE = { amount = 11, missing = 9, shade = 0.55, missingShade = 0.8 }
local GEM = { size = 14, pad = 1, inset = 2, dimAlpha = 0.25 }
local MARKER = { width = 10, height = 24, gap = 2, idleAlpha = 0.85, emptyAlpha = 0.45, light = 0.6, onDark = { 1, 1, 1, 0.85 }, onLight = { 0, 0, 0, 0.6 } }
local HEADLINE = { size = 34, drop = 4, pad = 10, info = 11, lineGap = 2 }
local STAT = { height = 16, size = 11, ratingWidth = 30, gap = 3, header = 16, headerGap = 4, sectionGap = 12, tipGap = 6, step = 100 }
local LIST = { size = 10, height = 24, gap = 4, search = 24 }
local TOGGLE = { size = 28, gap = 6, edge = 10 }


local NO_TITLE = -1
local QUESTION_MARK = 134400
local MISSING_COLOR = Readout.MISSING_COLOR
local MARKER_KEY = 'characterFrameArrow'
local OPEN_KEY = 'Skinning.CharacterFrame.Open'

local SLOTS = {
	{ id = 'HeadSlot', column = 'left', row = 1, enchant = true },
	{ id = 'NeckSlot', column = 'left', row = 2 },
	{ id = 'ShoulderSlot', column = 'left', row = 3, enchant = true },
	{ id = 'BackSlot', column = 'left', row = 4 },
	{ id = 'ChestSlot', column = 'left', row = 5, enchant = true },
	{ id = 'ShirtSlot', column = 'left', row = 6, cosmetic = true },
	{ id = 'TabardSlot', column = 'left', row = 7, cosmetic = true },
	{ id = 'WristSlot', column = 'left', row = 8 },
	{ id = 'HandsSlot', column = 'right', row = 1 },
	{ id = 'WaistSlot', column = 'right', row = 2 },
	{ id = 'LegsSlot', column = 'right', row = 3, enchant = true },
	{ id = 'FeetSlot', column = 'right', row = 4, enchant = true },
	{ id = 'Finger0Slot', column = 'right', row = 5, enchant = true },
	{ id = 'Finger1Slot', column = 'right', row = 6, enchant = true },
	{ id = 'Trinket0Slot', column = 'right', row = 7 },
	{ id = 'Trinket1Slot', column = 'right', row = 8 },
	{ id = 'MainHandSlot', column = 'bottom', row = 1, enchant = true },
	{ id = 'SecondaryHandSlot', column = 'bottom', row = 2, enchant = 'weapon' },
}


local GEAR_STATS = {
	['Strength'] = { key = 'ITEM_MOD_STRENGTH_SHORT', short = 'STR' },
	['Agility'] = { key = 'ITEM_MOD_AGILITY_SHORT', short = 'AGI' },
	['Intellect'] = { key = 'ITEM_MOD_INTELLECT_SHORT', short = 'INT' },
	['Stamina'] = { key = 'ITEM_MOD_STAMINA_SHORT', short = 'STAM' },
	['Critical Strike'] = { key = 'ITEM_MOD_CRIT_RATING_SHORT', short = 'CRIT' },
	['Haste'] = { key = 'ITEM_MOD_HASTE_RATING_SHORT', short = 'HASTE' },
	['Mastery'] = { key = 'ITEM_MOD_MASTERY_RATING_SHORT', short = 'MASTERY' },
	['Versatility'] = { key = 'ITEM_MOD_VERSATILITY', short = 'VERS' },
	['Leech'] = { key = 'ITEM_MOD_CR_LIFESTEAL_SHORT', short = 'LEECH' },
	['Avoidance'] = { key = 'ITEM_MOD_CR_AVOIDANCE_SHORT', short = 'AVOID' },
	['Speed'] = { key = 'ITEM_MOD_CR_SPEED_SHORT', short = 'SPEED' },
}


local TOGGLES = {
	{ key = 'PortalManager', icon = 'Interface\\Icons\\Spell_Arcane_PortalDalaran', title = 'Portals', relay = 'LeaveAction' },
	{ key = 'CurrencyManager', icon = 'Interface\\Icons\\INV_Misc_Coin_01', title = 'Currency', relay = 'SheetAction' },
	{ key = 'ReputationManager', icon = 'Interface\\Icons\\Achievement_Reputation_01', title = 'Reputation', relay = 'LeaveAction' },
	{ key = 'GreatVault', atlas = 'gficon-chest-evergreen-greatvault-complete', crop = { 0.173, 0.858, 0.093, 0.872 }, title = 'Great Vault' },
}

local frame, model, sidebar, overlay, picker, gemMetrics
local settingsSlide, settingsPanel, orderList
local slotLabels, toggleButtons, sections = {}, {}, {}
local hovered, pinned
local wasDragged = false
local RefreshTitles, RefreshSets, LayoutSections

local context = Skin.Define('characterFrame', {
	name = 'Character Frame',
	description = 'Replaces the default character paperdoll with a dark sheet: item level, upgrade track, enchant and gem readouts beside each slot, and a sidebar with stats, titles and equipment sets.',
	icon = 'Interface\\Icons\\INV_Chest_Plate03',
	newLook = true,
})

local function HasOtherSheet()
	return C_AddOns.IsAddOnLoaded('ChonkyCharacterSheet')
end

local function Skinning()
	return BUI.GetDB().skinning
end

local function Sheet()
	return Skinning().characterSheet
end

local function SheetScale()
	return Sheet().scale / 100
end

function Skin.GetCharacterFrame()
	return frame
end

local function IsOpen()
	return frame ~= nil and frame:IsVisible()
end

local function Text(parent, size, role, flags)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUILib.Font, flags or '')
	if role then Painter.Text(text, role) end
	return text
end

local function FitIcon(icon)
	icon:SetPoint('TOPLEFT', 1, -1)
	icon:SetPoint('BOTTOMRIGHT', -1, 1)
	Skin.CropIcon(icon)
end

local function Icon(parent)
	local icon = parent:CreateTexture(nil, 'ARTWORK')
	FitIcon(icon)
	return icon
end

local function SpanTop(region, parent, y)
	region:SetPoint('TOPLEFT', parent, 'TOPLEFT', 0, y)
	region:SetPoint('TOPRIGHT', parent, 'TOPRIGHT', 0, y)
end

local function SlotSpot(slot)
	if slot.column == 'bottom' then
		local center = MODEL.x + math.floor(MODEL.width / 2)
		return center - SLOT.size - SLOT.gap / 2 + (slot.row - 1) * (SLOT.size + SLOT.gap), TOP - MODEL.height
	end
	return slot.column == 'left' and SIDE or SLOT.rightX, TOP - (slot.row - 1) * (SLOT.size + SLOT.gap)
end

-- both of these: the side of the slot it goes on, then the side that touches the slot
local function LabelSides(slot)
	if slot.column == 'left' or slot.column == 'bottom' and slot.row == 2 then return 'RIGHT', 'LEFT' end
	return 'LEFT', 'RIGHT'
end

local function PopupSides(slot)
	if slot.column == 'left' then return 'LEFT', 'RIGHT' end
	if slot.column == 'right' then return 'RIGHT', 'LEFT' end
	return LabelSides(slot)
end

local function ReadItemLevel(inventorySlot, link)
	local location = ItemLocation:CreateFromEquipmentSlot(inventorySlot)
	if location:IsValid() and C_Item.DoesItemExist(location) then
		local level = C_Item.GetCurrentItemLevel(location)
		if level and level > 0 then return level end
	end
	return C_Item.GetDetailedItemLevelInfo(link) or 0
end

local function HideTexture(texture)
	if texture._buiHidden then return end
	texture._buiHidden = true
	texture:SetTexture('')
	texture:SetVertexColor(1, 1, 1, 0)
	texture:SetAlpha(0)
	texture:Hide()
	texture.Show = texture.Hide
	texture.SetShown = function(_, shown)
		if not shown then texture:Hide() end
	end
	texture.SetAtlas = texture.Hide
	texture.SetTexture = texture.Hide
	texture.SetAlpha = function() end
end

-- Blizzard dims slots that don't fit what you're doing, that one stays
local function FitContextOverlay(dim)
	dim:ClearAllPoints()
	dim:SetPoint('TOPLEFT', 1, -1)
	dim:SetPoint('BOTTOMRIGHT', -1, 1)
	dim:SetColorTexture(0, 0, 0, 0.75)
end

local function HideSlotArt(button)
	for _, region in ipairs({ button:GetRegions() }) do
		local isKept = region == button.icon or region == button.ItemContextOverlay or region._buiOurs
		if not isKept and region:GetObjectType() == 'Texture' then HideTexture(region) end
	end
	for _, child in ipairs({ button:GetChildren() }) do
		if child ~= button.Cooldown then
			child:Hide()
			child.Show = child.Hide
		end
	end
end

local function SlotQualityColor(link)
	local quality = C_Item.GetItemQualityByID(link)
	if not quality or quality <= 1 then return end
	return { C_Item.GetItemQualityColor(quality) }
end

local function PaintSlotBorder(button)
	local color = button._buiHighlightColor or button._buiQualityColor or PALETTE.edge
	button:SetBackdropBorderColor(color[1], color[2], color[3], 1)
end

local function PaintSlot(button)
	Skin.PaintPanelBackdrop(button)
	PaintSlotBorder(button)
end

local function LightSlot(button)
	button:SetBackdropBorderColor(unpack(Skin.HoverColor()))
end

local function StyleSlot(button)
	button.backgroundTextureName = nil
	Mixin(button, BackdropTemplateMixin)

	local wasThere = tInvert({ button:GetRegions() })
	Painter.Custom(button, PaintSlot)
	for _, region in ipairs({ button:GetRegions() }) do
		if not wasThere[region] then region._buiOurs = true end
	end

	HideSlotArt(button)
	FitContextOverlay(button.ItemContextOverlay)
	button.icon:ClearAllPoints()
	FitIcon(button.icon)
	button:HookScript('OnEnter', LightSlot)
	button:HookScript('OnLeave', PaintSlotBorder)
end

local function HidePicker()
	if picker then picker:Hide() end
end

local ShowPicker
do
	local POPUP = { columns = 5, cell = 40, gap = 4, pad = 8, top = 24, most = 15, linger = 0.35 }

	local function HidePickerWhenLeft(popup, elapsed)
		if popup:IsMouseOver() or popup.owner:IsMouseOver() then
			popup.away = 0
			return
		end
		popup.away = popup.away + elapsed
		if popup.away > POPUP.linger then popup:Hide() end
	end

	local function BuildPicker()
		picker = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
		picker:SetFrameStrata('DIALOG')
		picker:SetClampedToScreen(true)
		picker:EnableMouse(true)
		picker:SetWidth(Pixel.Scale(POPUP.pad * 2 + POPUP.columns * (POPUP.cell + POPUP.gap) - POPUP.gap))
		Painter.Custom(picker, Skin.PaintPanelBackdrop)
		picker.title = Text(picker, LIST.size, 'skinLabel')
		picker.title:SetPoint('TOPLEFT', Pixel.Scale(8), Pixel.Scale(-6))
		picker.cells = {}
		picker:SetScript('OnUpdate', HidePickerWhenLeft)
		picker:Hide()
	end

	local function PickerCell(index)
		local cell = CreateFrame('Button', nil, picker, 'BackdropTemplate')
		local column, row = (index - 1) % POPUP.columns, math.floor((index - 1) / POPUP.columns)
		local spacing = POPUP.cell + POPUP.gap
		cell:SetSize(Pixel.Scale(POPUP.cell), Pixel.Scale(POPUP.cell))
		cell:SetPoint('TOPLEFT', picker, 'TOPLEFT', Pixel.Scale(POPUP.pad + column * spacing), -Pixel.Scale(POPUP.top + row * spacing))
		Skin.PaintPanelBackdrop(cell)
		cell.icon = Icon(cell)

		local hover = cell:CreateTexture(nil, 'OVERLAY')
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.15)
		hover:Hide()
		cell.corner = Text(cell, LIST.size, nil, 'OUTLINE')
		cell.corner:SetPoint('BOTTOMRIGHT', Pixel.Scale(-3), Pixel.Scale(2))
		cell.corner:SetTextColor(1, 1, 1, 1)

		cell:SetScript('OnEnter', function()
			hover:Show()
			GameTooltip:SetOwner(cell, picker.tipAnchor)
			GameTooltip:SetHyperlink(cell.entry.link)
			GameTooltip:Show()
		end)
		cell:SetScript('OnLeave', function()
			hover:Hide()
			GameTooltip:Hide()
		end)
		cell:SetScript('OnClick', function() picker.onPick(cell.entry, picker.owner) end)
		return cell
	end

	local function FillPicker(list)
		local count = math.min(#list, POPUP.most)
		for index = 1, count do
			local entry = list[index]
			local cell = picker.cells[index] or PickerCell(index)
			picker.cells[index] = cell
			cell.entry = entry
			cell.icon:SetTexture(entry.icon)
			local red, green, blue = C_Item.GetItemQualityColor(entry.quality)
			cell:SetBackdropBorderColor(red, green, blue, 1)
			cell.corner:SetText(entry.corner)
			cell:Show()
		end
		for index = count + 1, #picker.cells do picker.cells[index]:Hide() end
		local rows = math.ceil(count / POPUP.columns)
		picker:SetHeight(Pixel.Scale(POPUP.top + rows * (POPUP.cell + POPUP.gap) - POPUP.gap + POPUP.pad))
	end

	-- flips over when it would hang off the screen
	local function PlacePicker(labels)
		local button = labels.button
		local side, slotSide = PopupSides(labels.slot)
		local needed = (picker:GetWidth() + Pixel.Scale(4)) * picker:GetEffectiveScale()
		local scale = button:GetEffectiveScale()
		local screen = UIParent:GetWidth() * UIParent:GetEffectiveScale()
		local room = side == 'LEFT' and button:GetLeft() * scale or screen - button:GetRight() * scale
		if room < needed then side, slotSide = slotSide, side end

		picker.tipAnchor = 'ANCHOR_' .. side
		picker:ClearAllPoints()
		picker:SetPoint('TOP' .. slotSide, button, 'TOP' .. side, Pixel.Scale(side == 'RIGHT' and 4 or -4), 0)
	end

	function ShowPicker(owner, labels, title, list, onPick)
		if not picker then BuildPicker() end
		picker.owner, picker.onPick, picker.away = owner, onPick, 0
		picker.title:SetText(title)
		PlacePicker(labels)
		FillPicker(list)
		picker:Show()
	end
end

local function ClosesPicker(owner)
	if not picker or not picker:IsShown() or picker.owner ~= owner then return false end
	picker:Hide()
	return true
end

local BagItemsFor, ToggleBagPicker
do
	local function ByLevel(first, second)
		if first.level ~= second.level then return first.level > second.level end
		return first.name < second.name
	end

	local function BagItem(location, itemID, slotID)
		local place = EquipmentManager_GetLocationData(location)
		if not place.isBags or place.isBank then return end
		local link = C_Container.GetContainerItemLink(place.bag, place.slot)
		if not link then return end
		local itemLocation = ItemLocation:CreateFromBagAndSlot(place.bag, place.slot)
		local level = C_Item.DoesItemExist(itemLocation) and C_Item.GetCurrentItemLevel(itemLocation) or 0
		return {
			location = location, slotID = slotID, link = link, level = level,
			corner = level > 0 and tostring(level) or '',
			icon = C_Item.GetItemIconByID(itemID),
			quality = C_Item.GetItemQualityByID(link) or 1,
			name = link:match('%[(.-)%]') or '?',
		}
	end

	function BagItemsFor(slotID)
		local list, found = {}, {}
		GetInventoryItemsForSlot(slotID, found)
		for location, itemID in pairs(found) do
			local item = BagItem(location, itemID, slotID)
			if item then table.insert(list, item) end
		end
		table.sort(list, ByLevel)
		return list
	end

	local function EquipBagItem(item)
		if InCombatLockdown() then
			BUI.Print('Gear cannot change during combat.')
			return
		end
		local action = EquipmentManager_EquipItemByLocation(item.location, item.slotID)
		if action then EquipmentManager_RunAction(action) end
		HidePicker()
	end

	function ToggleBagPicker(labels)
		if ClosesPicker(labels.marker) then return end
		local list = labels.bagItems
		if #list > 0 then ShowPicker(labels.marker, labels, ('In bags (%d)'):format(#list), list, EquipBagItem) end
	end
end

local ToggleGemPicker
do
	local SOCKET_EVENTS = { 'SOCKET_INFO_UPDATE', 'SOCKET_INFO_SUCCESS', 'SOCKET_INFO_FAILURE', 'SOCKET_INFO_CLOSE' }
	local listener = CreateFrame('Frame')
	local job

	local function ByQuality(first, second)
		if first.quality ~= second.quality then return first.quality > second.quality end
		return first.name < second.name
	end

	local function IsGem(itemID)
		local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(itemID)
		return class == Enum.ItemClass.Gem and subclass ~= Enum.ItemGemSubclass.Artifactrelic
	end

	local function GemsInBags()
		local list, known = {}, {}
		local function Add(bag, slot)
			local item = C_Container.GetContainerItemInfo(bag, slot)
			if not item or item.isLocked or not IsGem(item.itemID) then return end
			local gem = known[item.itemID]
			if gem then
				gem.count = gem.count + item.stackCount
				return
			end
			gem = { bag = bag, slot = slot, link = item.hyperlink, icon = item.iconFileID, quality = item.quality or 1, name = item.itemName, count = item.stackCount }
			known[item.itemID] = gem
			table.insert(list, gem)
		end
		for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
			for slot = 1, C_Container.GetContainerNumSlots(bag) do Add(bag, slot) end
		end
		for _, gem in ipairs(list) do gem.corner = gem.count > 1 and tostring(gem.count) or '' end
		table.sort(list, ByQuality)
		return list
	end

	local function PlaceGem(job)
		ClearCursor()
		C_Container.PickupContainerItem(job.bag, job.slot)
		C_ItemSocketInfo.ClickSocketButton(job.socket)
		if CursorHasItem() then ClearCursor() end
		if not C_ItemSocketInfo.GetNewSocketLink(job.socket) then
			BUI.Print('That gem does not fit this socket.')
			C_ItemSocketInfo.CloseSocketInfo()
		elseif C_ItemSocketInfo.GetSocketItemBoundTradeable() then
			StaticPopup_Show('END_BOUND_TRADEABLE', nil, nil, 'gem')
		elseif C_ItemSocketInfo.GetExistingSocketInfo(job.socket) then
			StaticPopup_Show('CONFIRM_ACCEPT_SOCKETS')
		else
			C_ItemSocketInfo.AcceptSockets()
			PlaySound(SOUNDKIT.JEWEL_CRAFTING_FINALIZE)
		end
	end

	listener:SetScript('OnEvent', function(_, event)
		if event == 'SOCKET_INFO_CLOSE' then
			listener:UnregisterAllEvents()
			job = nil
		elseif event ~= 'SOCKET_INFO_UPDATE' then
			C_ItemSocketInfo.CloseSocketInfo()
		elseif not job.isPlaced then
			job.isPlaced = true
			PlaceGem(job)
		end
	end)

	local function SocketGem(item, gem)
		HidePicker()
		if InCombatLockdown() then
			BUI.Print('Gems cannot change during combat.')
			return
		end
		job = { bag = item.bag, slot = item.slot, socket = gem.socket }
		for _, event in ipairs(SOCKET_EVENTS) do listener:RegisterEvent(event) end
		SocketInventoryItem(GetInventorySlotInfo(gem.labels.slot.id))
	end

	function ToggleGemPicker(gem)
		if ClosesPicker(gem) then return end
		local list = GemsInBags()
		if #list == 0 then
			BUI.Print('No gems in your bags.')
			return
		end
		local title = gem.link and 'Swap gem (%d in bags)' or 'Gems in bags (%d)'
		ShowPicker(gem, gem.labels, title:format(#list), list, SocketGem)
	end
end

local function MarkerColor()
	return Skinning()[MARKER_KEY] or Skin.HoverColor()
end

local function ArrowColor(color)
	local brightness = 0.299 * color[1] + 0.587 * color[2] + 0.114 * color[3]
	return brightness > MARKER.light and MARKER.onLight or MARKER.onDark
end

local function RestMarker(marker)
	marker:SetAlpha(marker.count > 0 and MARKER.idleAlpha or MARKER.emptyAlpha)
end

local function RefreshBagItems()
	for _, labels in ipairs(slotLabels) do
		local marker = labels.marker
		labels.bagItems = BagItemsFor(labels.inventorySlot)
		marker.count = #labels.bagItems
		local color = marker.count > 0 and MarkerColor() or Skin.MUTED_COLOR
		marker.bar:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
		marker.arrow:SetVertexColor(unpack(ArrowColor(color)))
		RestMarker(marker)
		marker:Show()
	end
	HidePicker()
end

local function DimGems(labels)
	local alpha = labels.button.ItemContextOverlay:IsShown() and GEM.dimAlpha or 1
	for _, gem in ipairs(labels.gems) do gem:SetAlpha(alpha) end
end

local function RefreshGems(labels, link)
	Readout.RefreshGems(labels, link, gemMetrics)
	DimGems(labels)
end

local function Resolve(value)
	if type(value) == 'function' then return value() end
	return value
end

local function GearStat(stat)
	return GEAR_STATS[Resolve(stat.name)]
end

local ShowStatOnSlot
do
	local function PaintBadge(badge, amount, gear, color)
		badge.shade:SetColorTexture(0, 0, 0, amount and BADGE.shade or BADGE.missingShade)
		badge.amount:SetShown(amount ~= nil)
		badge.missing:SetShown(amount == nil)
		if amount then
			badge.amount:SetText('+' .. BreakUpLargeNumbers(amount))
			badge.amount:SetTextColor(color[1], color[2], color[3], 1)
		else
			badge.missing:SetText('NO\n' .. gear.short)
		end
		badge:Show()
	end

	function ShowStatOnSlot(labels, gear, color)
		local slotID = labels.inventorySlot
		local link = not labels.slot.cosmetic and GetInventoryItemLink('player', slotID)
		if link and not labels.gearStats then labels.gearStats = Readout.GearStats('player', slotID, link) end
		local amount = link and labels.gearStats[gear.key] or nil
		labels.button._buiHighlightColor = amount and color or nil
		PaintSlotBorder(labels.button)
		if link then
			PaintBadge(labels.badge, amount, gear, color)
		else
			labels.badge:Hide()
		end
	end
end

local function ClearStatOnGear()
	for _, labels in ipairs(slotLabels) do
		labels.badge:Hide()
		if labels.button._buiHighlightColor then
			labels.button._buiHighlightColor = nil
			PaintSlotBorder(labels.button)
		end
	end
end

local function RefreshStatOnGear()
	local shown = Sheet().gearStats and (hovered or pinned)
	if not shown then return ClearStatOnGear() end
	local gear = GearStat(shown.stat)
	for _, labels in ipairs(slotLabels) do ShowStatOnSlot(labels, gear, shown.color) end
end

local function IsPinned(stat)
	return pinned ~= nil and pinned.stat == stat
end

local function PaintStatName(row)
	if IsPinned(row.stat) then
		row.label:SetTextColor(row.color[1], row.color[2], row.color[3], 1)
	else
		row.label:SetTextColor(Painter.Color('skinText'))
	end
end

local function PaintStatNames()
	for _, section in ipairs(sections) do
		for index = 1, section.rowCount do PaintStatName(section.rows[index]) end
	end
end

local function HoverStat(row)
	hovered = row and GearStat(row.stat) and { stat = row.stat, color = row.color } or nil
	RefreshStatOnGear()
end

local function PinStat(row)
	if IsPinned(row.stat) then
		pinned = nil
	else
		pinned = { stat = row.stat, color = row.color }
	end
	PaintStatNames()
	RefreshStatOnGear()
end

local function ForgetStatOnGear()
	hovered, pinned = nil, nil
	PaintStatNames()
	ClearStatOnGear()
end

local SlotLabels
do
	local function SlotText(labels, size, y)
		local text = Text(overlay, size)
		text:SetJustifyH(labels.near)
		text:SetPoint(labels.near, labels.button, labels.far, labels.x, y)
		return text
	end

	local function EnchantHover(labels, y)
		local hover = CreateFrame('Frame', nil, overlay)
		hover:SetSize(Pixel.Scale(LABEL.enchantWidth), Pixel.Scale(LABEL.enchantHeight))
		hover:SetPoint(labels.near, labels.button, labels.far, labels.x, y)
		hover:EnableMouse(true)
		hover:SetScript('OnEnter', function()
			GameTooltip:SetOwner(hover, 'ANCHOR_RIGHT')
			if hover.slot and GetInventoryItemLink('player', hover.slot) then
				GameTooltip:SetInventoryItem('player', hover.slot)
			elseif hover.tooltip ~= '' then
				GameTooltip:SetText(hover.tooltip, 1, 1, 1, 1, true)
			else
				GameTooltip:Hide()
				return
			end
			GameTooltip:Show()
		end)
		hover:SetScript('OnLeave', GameTooltip_Hide)
		hover:Hide()
		return hover
	end

	local function BagMarker(labels)
		local side, slotSide = PopupSides(labels.slot)
		local sign = side == 'RIGHT' and 1 or -1
		local marker = CreateFrame('Button', nil, overlay)
		marker:SetSize(Pixel.Scale(MARKER.width), Pixel.Scale(MARKER.height))
		marker:SetPoint(slotSide, labels.button, side, sign * Pixel.Scale(MARKER.gap), 0)
		marker:SetFrameLevel(labels.button:GetFrameLevel() + 6)
		marker.bar = marker:CreateTexture(nil, 'ARTWORK')
		marker.bar:SetAllPoints()
		marker.arrow = Skin.TipArrow(marker, true, sign * math.pi / 2)

		marker:SetScript('OnEnter', function()
			GameTooltip:SetOwner(marker, 'ANCHOR_' .. side)
			if marker.count > 0 then
				marker:SetAlpha(1)
				GameTooltip:SetText(('%d in bags for this slot'):format(marker.count), 1, 1, 1)
				GameTooltip:AddLine('Click to pick one to equip.', 0.7, 0.7, 0.7)
			else
				GameTooltip:SetText('Nothing in bags for this slot', 1, 1, 1)
			end
			GameTooltip:Show()
		end)
		marker:SetScript('OnLeave', function()
			RestMarker(marker)
			GameTooltip:Hide()
		end)
		marker:SetScript('OnClick', function() ToggleBagPicker(labels) end)
		marker:Hide()
		return marker
	end

	local function StatBadge(button)
		local badge = CreateFrame('Frame', nil, overlay)
		badge:SetPoint('TOPLEFT', button, 'TOPLEFT', 1, -1)
		badge:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', -1, 1)
		badge:SetFrameLevel(overlay:GetFrameLevel() + 2)
		badge.shade = badge:CreateTexture(nil, 'BACKGROUND')
		badge.shade:SetAllPoints()
		badge.amount = Text(badge, BADGE.amount, nil, 'OUTLINE')
		badge.amount:SetPoint('CENTER')
		badge.missing = Text(badge, BADGE.missing, nil, 'OUTLINE')
		badge.missing:SetPoint('CENTER')
		badge.missing:SetJustifyH('CENTER')
		badge.missing:SetTextColor(MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3], 1)
		badge:Hide()
		return badge
	end

	function SlotLabels(button, slot)
		local far, near = LabelSides(slot)
		local x = LABEL.x
		if slot.column == 'bottom' then x = x + MARKER.width + MARKER.gap end
		local labels = {
			slot = slot, button = button, gems = {}, inventorySlot = GetInventorySlotInfo(slot.id),
			far = far, near = near, x = Pixel.Scale(far == 'RIGHT' and x or -x),
		}
		local y = Pixel.Scale(LABEL.y)
		labels.itemLevel = SlotText(labels, LABEL.itemLevel, y)
		labels.track = SlotText(labels, LABEL.track, 0)
		labels.enchant = SlotText(labels, LABEL.enchant, -y)
		labels.enchant:SetWordWrap(false)
		labels.enchant:SetWidth(Pixel.Scale(LABEL.enchantWidth))
		labels.enchantHover = EnchantHover(labels, -y)
		labels.marker = BagMarker(labels)
		labels.badge = StatBadge(button)

		local function Dim() DimGems(labels) end
		for _, method in ipairs({ 'Show', 'Hide', 'SetShown' }) do hooksecurefunc(button.ItemContextOverlay, method, Dim) end
		return labels
	end
end

local function ClearSlotText(labels)
	labels.itemLevel:SetText('')
	labels.track:SetText('')
	labels.enchant:SetText('')
	labels.enchantHover:Hide()
	RefreshGems(labels, nil)
end

local function PaintSlotEnchant(labels, enchant, canEnchant)
	local text, hover = labels.enchant, labels.enchantHover
	if enchant ~= '' then
		Readout.PaintEnchant(text, hover, enchant)
		hover.slot = labels.inventorySlot
	elseif canEnchant and Readout.AtEnchantLevel('player') then
		Readout.PaintMissingEnchant(text, hover)
		hover.slot = nil
	else
		text:SetText('')
		hover:Hide()
		return
	end
	hover:SetShown(Sheet().enchants)
end

local function RefreshSlot(labels)
	local sheet, slotID = Sheet(), labels.inventorySlot
	local link = GetInventoryItemLink('player', slotID)
	local quality = link and SlotQualityColor(link) or nil
	labels.gearStats = nil
	labels.button._buiQualityColor = quality
	PaintSlotBorder(labels.button)
	labels.itemLevel:SetShown(sheet.ilvl)
	labels.track:SetShown(sheet.track)
	labels.enchant:SetShown(sheet.enchants)
	if not link or labels.slot.cosmetic then return ClearSlotText(labels) end

	local canEnchant = Readout.CanHaveEnchant(labels.slot, link)
	local track, trackColor, enchant = Readout.Read('player', slotID, link, canEnchant, labels.near == 'RIGHT')
	local red, green, blue = unpack(trackColor or quality or { Painter.Color('skinText') })
	local level = ReadItemLevel(slotID, link)
	labels.itemLevel:SetText(level > 0 and tostring(level) or '')
	labels.itemLevel:SetTextColor(red, green, blue, 0.9)
	labels.track:SetText(track or '')
	labels.track:SetTextColor(red, green, blue, 0.6)
	PaintSlotEnchant(labels, enchant, canEnchant)
	RefreshGems(labels, sheet.gems and link or nil)
end

local function RefreshSlots()
	for _, labels in ipairs(slotLabels) do RefreshSlot(labels) end
	RefreshStatOnGear()
end

local function TakeSlotButtons()
	for _, slot in ipairs(SLOTS) do
		local button = _G['Character' .. slot.id]
		local x, y = SlotSpot(slot)
		button:SetParent(frame)
		button:ClearAllPoints()
		button:SetSize(SLOT.size, SLOT.size)
		button:SetPoint('TOPLEFT', frame, 'TOPLEFT', x, y)
		button:SetFrameStrata(frame:GetFrameStrata())
		button:SetFrameLevel(frame:GetFrameLevel() + 3)
		button:SetAlpha(1)
		button:EnableMouse(true)
		button:Show()
		StyleSlot(button)
		table.insert(slotLabels, SlotLabels(button, slot))
	end

	C_Timer.After(0, function()
		for _, labels in ipairs(slotLabels) do HideSlotArt(labels.button) end
	end)
end

local STAT_SECTIONS, AddDiminishing
do
	local STAMINA, INTELLECT = 3, 4
	local PRIMARY_NAMES = { 'Strength', 'Agility', 'Stamina', 'Intellect' }

	-- a secret can be shown but not looked at, SetStatText lets the game do the formatting
	local function Format(pattern, value)
		if IsSecret(value) then return { pattern = pattern, value = value } end
		return pattern:format(value or 0)
	end

	local function BigNumber(value)
		if IsSecret(value) then return string.format('%s', AbbreviateNumbers(value)) end
		return value and BreakUpLargeNumbers(value) or '0'
	end

	local function Percent(value) return Format('%.2f%%', value) end

	local function Rating(value)
		if IsSecret(value) then return Format('%.0f', value) end
		return tostring(math.floor((value or 0) + 0.5))
	end

	local function Known(value)
		if value ~= nil and not IsSecret(value) then return value end
	end

	local function PrimaryStat()
		local spec = C_SpecializationInfo.GetSpecialization()
		return spec and select(6, C_SpecializationInfo.GetSpecializationInfo(spec)) or INTELLECT
	end

	local function IsCaster() return PrimaryStat() == INTELLECT end
	local function IsNotCaster() return not IsCaster() end

	local function PrimaryName()
		return PRIMARY_NAMES[PrimaryStat()] or 'Primary'
	end

	local function UnitStatText(index)
		local _, value = UnitStat('player', index)
		return BigNumber(value)
	end

	local function HasMana()
		local mana = Known(UnitPowerMax('player', Enum.PowerType.Mana))
		return mana ~= nil and mana > 0
	end

	local function AttackPower()
		local base, positive, negative = UnitAttackPower('player')
		if IsSecret(base) or IsSecret(positive) or IsSecret(negative) then return BigNumber(base) end
		return BigNumber((base or 0) + (positive or 0) + (negative or 0))
	end

	local function Armor()
		local _, _, armor = UnitArmor('player')
		return armor
	end

	local function ArmorReduction()
		local armor = Known(Armor())
		local reduction = armor and Known(C_PaperDollInfo.GetArmorEffectiveness(armor, UnitLevel('player')))
		return reduction and Percent(reduction * 100) .. ' physical damage reduced'
	end

	local function MasterySpell()
		local spec = C_SpecializationInfo.GetSpecialization()
		local spells = spec and C_SpecializationInfo.GetSpecializationMasterySpells(spec)
		return spells and spells[1]
	end

	local function MasteryName()
		local spell = MasterySpell()
		return spell and C_Spell.GetSpellName(spell)
	end

	local function MasteryBlurb()
		local spell = MasterySpell()
		local description = spell and C_Spell.GetSpellDescription(spell)
		if description ~= '' then return description end
	end

	local function VersatilityBonus() return GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE) end

	local function VersatilityBlurb()
		local done, taken = Known(VersatilityBonus()), Known(GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_TAKEN))
		if not done then return end
		if not taken then return ('Increases your damage and healing done by %.2f%%.'):format(done) end
		return ('Increases your damage and healing done by %.2f%%, and reduces damage you take by %.2f%%.'):format(done, taken)
	end

	local function PercentBlurb(sentence, GetPercent)
		return function()
			local percent = Known(GetPercent())
			return percent and sentence:format(percent)
		end
	end

	local function RatingStat(name, ratingID, GetPercent, blurb, title)
		return {
			name = name, title = title, ratingID = ratingID,
			value = function() return Rating(GetCombatRating(ratingID)) end,
			percent = function() return Percent(GetPercent()) end,
			detail = function()
				local rating = Known(GetCombatRating(ratingID))
				return rating and Rating(rating) .. ' rating'
			end,
			blurb = type(blurb) == 'string' and PercentBlurb(blurb, GetPercent) or blurb,
		}
	end

	STAT_SECTIONS = {
		{ title = 'Attributes', color = { 0.55, 0.85, 0.55 }, stats = {
			{ name = PrimaryName, value = function() return UnitStatText(PrimaryStat()) end },
			{ name = 'Stamina', value = function() return UnitStatText(STAMINA) end },
			{ name = 'Health', value = function() return BigNumber(UnitHealthMax('player')) end },
			{ name = 'Mana', shown = HasMana, value = function() return BigNumber(UnitPowerMax('player', Enum.PowerType.Mana)) end },
		} },
		{ title = 'Secondary', color = { 0.45, 0.72, 1 }, stats = {
			RatingStat('Critical Strike', CR_CRIT_MELEE, GetCritChance, 'Your attacks and spells have a %.2f%% chance to critically strike, dealing double damage or healing.'),
			RatingStat('Haste', CR_HASTE_MELEE, GetHaste, 'Your attacks and casts are %.2f%% faster, and resources that scale with haste generate that much quicker.'),
			RatingStat('Mastery', CR_MASTERY, GetMasteryEffect, MasteryBlurb, MasteryName),
			RatingStat('Versatility', CR_VERSATILITY_DAMAGE_DONE, VersatilityBonus, VersatilityBlurb),
		} },
		{ title = 'Tertiary', color = { 1, 0.72, 0.3 }, stats = {
			RatingStat('Leech', CR_LIFESTEAL, GetLifesteal, 'Heals you for %.2f%% of the damage and healing you deal.'),
			RatingStat('Avoidance', CR_AVOIDANCE, GetAvoidance, 'Reduces the damage you take from area effects by %.2f%%.'),
			RatingStat('Speed', CR_SPEED, GetSpeed, 'Increases your movement speed by %.2f%% above base run speed.'),
		} },
		{ title = 'Attack', color = { 1, 0.45, 0.4 }, stats = {
			{ name = 'Spell Power', shown = IsCaster, value = function() return BigNumber(GetSpellBonusDamage(7)) end },
			{ name = 'Attack Power', shown = IsNotCaster, value = AttackPower },
			{ name = 'Attack Speed', value = function() return Format('%.2f', (UnitAttackSpeed('player'))) end },
		} },
		{ title = 'Defense', color = { 0.7, 0.55, 1 }, stats = {
			{ name = 'Armor', value = function() return BigNumber(Armor()) end, detail = ArmorReduction },
			{ name = 'Dodge', value = function() return Percent(GetDodgeChance()) end },
			{ name = 'Parry', value = function() return Percent(GetParryChance()) end },
			{ name = 'Block', value = function() return Percent(GetBlockChance()) end },
			{ name = 'Stagger', shown = function() return PlayerUtil.GetCurrentSpecID() == 268 end, value = function() return Percent(C_PaperDollInfo.GetStaggerPercentage('player')) end },
		} },
		{ title = 'PvP', color = { 0.95, 0.6, 0.8 }, stats = {
			{ name = 'Honor Level', value = function() return tostring(UnitHonorLevel('player')) end },
			{ name = 'Honor', value = function() return BigNumber(UnitHonor('player')) .. '/' .. BigNumber(UnitHonorMax('player')) end },
			{ name = 'Conquest', value = function()
				local conquest = C_CurrencyInfo.GetCurrencyInfo(Constants.CurrencyConsts.CONQUEST_CURRENCY_ID)
				return BigNumber(conquest and conquest.quantity)
			end },
		} },
	}

	local function AddPair(left, right, red, green, blue)
		GameTooltip:AddDoubleLine(left, right, 0.6, 0.6, 0.6, red, green, blue)
	end

	local function AddRatingDetails(ratingID, red, green, blue)
		GameTooltip:AddLine(' ')
		local gain = BUI.TrueStats.GainFrom(ratingID, STAT.step)
		if gain then AddPair('+' .. STAT.step .. ' rating gives', Percent(gain), red, green, blue) end
		local cost = BUI.TrueStats.CostOfNext(ratingID, 1)
		if cost and cost > 0 then AddPair('Next +1% costs', Rating(cost) .. ' rating', 0.9, 0.9, 0.95) end

		if BUI.TrueStats.IsDamageRating(ratingID) then
			local costs = BUI.TrueStats.DamageCosts()
			if costs then AddPair('Rating per +1%', costs, 0.9, 0.9, 0.95) end
		elseif ratingID == CR_MASTERY then
			GameTooltip:AddLine('Mastery damage per point is spec specific, so it will not line up with the others.', 0.55, 0.55, 0.6, true)
		end
	end

	local function WholePercent(share) return math.floor(share * 100 + 0.5) .. '%' end

	function AddDiminishing(reading, ratingID, isDetailed)
		local red, green, blue = BUI.TrueStats.PenaltyColor(reading.penalty)
		local function Add(left, right, r, g, b)
			GameTooltip:AddDoubleLine(left, right, 0.8, 0.8, 0.8, r, g, b)
		end
		GameTooltip:AddLine(' ')
		Add('Effective rating', Rating(reading.effective), red, green, blue)
		Add('Lost to diminishing returns', Rating(reading.wasted) .. '  ' .. WholePercent(reading.penalty), red, green, blue)
		if reading.toNext > 0 and reading.nextPenalty < 1 then
			Add('Until ' .. WholePercent(reading.nextPenalty) .. ' penalty', Rating(reading.toNext), BUI.TrueStats.PenaltyColor(reading.nextPenalty))
		end
		if isDetailed then
			AddRatingDetails(ratingID, red, green, blue)
		else
			GameTooltip:AddLine('Hold Ctrl for details', 0.45, 0.45, 0.5)
		end
	end
end

local StatRow
do
	local function TipHost()
		if settingsSlide.IsOpen() and settingsPanel and settingsPanel:IsShown() then return settingsPanel end
		return frame
	end

	local function KeepTipOnScreen()
		local right = GameTooltip:GetRight()
		if not right or right * GameTooltip:GetEffectiveScale() <= UIParent:GetRight() * UIParent:GetEffectiveScale() then return end
		GameTooltip:ClearAllPoints()
		GameTooltip:SetPoint('TOPRIGHT', frame, 'TOPLEFT', -Pixel.Scale(STAT.tipGap), 0)
	end

	local function ShowStatTip(row)
		local stat = row.stat
		local detail, blurb = Resolve(stat.detail), Resolve(stat.blurb)
		local reading = stat.ratingID and BUI.TrueStats.Get(stat.ratingID)
		local canPin = Sheet().gearStats and GearStat(stat)
		if not detail and not blurb and not reading and not canPin then return end

		local red, green, blue = unpack(row.color)
		GameTooltip:SetOwner(row, 'ANCHOR_NONE')
		GameTooltip:SetPoint('TOPLEFT', TipHost(), 'TOPRIGHT', Pixel.Scale(STAT.tipGap), 0)
		GameTooltip:SetText(Resolve(stat.title) or row.label:GetText(), red, green, blue)
		if detail then GameTooltip:AddLine(detail, red, green, blue) end
		if blurb then
			blurb = blurb:gsub('(%d+%.?%d*%%)', '|cff' .. BUI.Hex(red, green, blue) .. '%1|r')
			GameTooltip:AddLine(blurb, 0.8, 0.8, 0.8, true)
		end
		if reading then AddDiminishing(reading, stat.ratingID, row.isDetailed) end
		if canPin then GameTooltip:AddLine(IsPinned(stat) and 'Click to unpin it from your gear' or 'Click to pin it on your gear', 0.45, 0.45, 0.5) end
		GameTooltip:Show()
		KeepTipOnScreen()
	end

	local function WatchControlKey(row)
		local isDown = IsControlKeyDown() == true
		if isDown == row.isDetailed then return end
		row.isDetailed = isDown
		ShowStatTip(row)
	end

	local function OnStatEnter(row)
		row.isDetailed = IsControlKeyDown() == true
		ShowStatTip(row)
		if row.stat.ratingID then row:SetScript('OnUpdate', WatchControlKey) end
		HoverStat(row)
	end

	local function OnStatLeave(row)
		row:SetScript('OnUpdate', nil)
		GameTooltip:Hide()
		HoverStat(nil)
	end

	local function OnStatClick(row, mouseButton)
		if mouseButton ~= 'LeftButton' or not Sheet().gearStats or not GearStat(row.stat) then return end
		PinStat(row)
		ShowStatTip(row)
	end

	function StatRow(section)
		local row = CreateFrame('Frame', nil, section.container)
		row:SetHeight(Pixel.Scale(STAT.height))
		row:EnableMouse(true)
		row.color = section.color
		local red, green, blue = unpack(section.color)

		row.label = Text(row, STAT.size, 'skinText')
		row.label:SetPoint('LEFT', 0, 0)
		row.value = Text(row, STAT.size)
		row.value:SetPoint('RIGHT', 0, 0)
		row.value:SetJustifyH('RIGHT')
		row.value:SetTextColor(red, green, blue, 1)
		row.separator = Text(row, STAT.size, 'skinLabel')
		row.separator:SetPoint('RIGHT', row, 'RIGHT', -Pixel.Scale(STAT.ratingWidth), 0)
		row.separator:SetText('|')
		row.separator:Hide()
		row.percent = Text(row, STAT.size)
		row.percent:SetPoint('RIGHT', row.separator, 'LEFT', -Pixel.Scale(STAT.gap), 0)
		row.percent:SetJustifyH('RIGHT')
		row.percent:SetTextColor(red, green, blue, 1)

		row:SetScript('OnEnter', OnStatEnter)
		row:SetScript('OnLeave', OnStatLeave)
		row:SetScript('OnMouseUp', OnStatClick)
		return row
	end
end

local function StatSection(parent, definition)
	local section = {
		title = definition.title, stats = definition.stats, color = definition.color,
		container = CreateFrame('Frame', nil, parent), rows = {}, rowCount = 0, isCollapsed = false,
	}
	local red, green, blue = unpack(definition.color)
	local header = Skin.CreateListHeader(section.container, STAT.header)
	header:SetTitle(definition.title)
	Painter.Custom(header.text, function(text) text:SetTextColor(red, green, blue, 1) end)
	header:SetPoint('TOPLEFT')
	header:SetPoint('TOPRIGHT')
	header:EnableMouse(true)
	header:SetScript('OnMouseUp', function()
		section.isCollapsed = not section.isCollapsed
		LayoutSections()
	end)
	section.header = header
	return section
end

local function SetStatText(text, value)
	if type(value) ~= 'table' then
		text:SetText(value or '')
	elseif not pcall(text.SetFormattedText, text, value.pattern, value.value) then
		text:SetText('n/a')
	end
end

local function FillStatRow(row, stat)
	row.stat = stat
	row.label:SetText(Resolve(stat.name))
	PaintStatName(row)
	SetStatText(row.value, stat.value())
	SetStatText(row.percent, Resolve(stat.percent))
	row.separator:SetShown(stat.percent ~= nil)
end

local function FillSection(section)
	local count = 0
	for _, stat in ipairs(section.stats) do
		if not stat.shown or stat.shown() then
			count = count + 1
			section.rows[count] = section.rows[count] or StatRow(section)
			FillStatRow(section.rows[count], stat)
		end
	end
	for index = count + 1, #section.rows do section.rows[index]:Hide() end
	section.rowCount = count
end

local function SortSections()
	local order = Sheet().sectionOrder
	local place = tInvert(order)
	table.sort(sections, function(first, second) return (place[first.title] or 99) < (place[second.title] or 99) end)
	if orderList and orderList.order ~= order then orderList:SetOrder(order) end
end

local function LayoutRows(section)
	for index = 1, section.rowCount do
		local row = section.rows[index]
		row:ClearAllPoints()
		SpanTop(row, section.container, Pixel.Scale(-(STAT.header + STAT.headerGap + (index - 1) * STAT.height)))
		row:SetShown(not section.isCollapsed)
	end
	section.header.text:SetAlpha(section.isCollapsed and 0.6 or 1)
	return section.isCollapsed and STAT.header or STAT.header + STAT.headerGap + section.rowCount * STAT.height
end

function LayoutSections()
	local child, y = sidebar.panes.stats.scroll.child, 0
	SortSections()
	for _, section in ipairs(sections) do
		local isShown = Sheet().sections[section.title] ~= false
		section.container:SetShown(isShown)
		if isShown then
			local height = LayoutRows(section)
			section.container:ClearAllPoints()
			SpanTop(section.container, child, Pixel.Scale(-y))
			section.container:SetHeight(Pixel.Scale(height))
			y = y + height + STAT.sectionGap
		end
	end
	child:SetHeight(Pixel.Scale(y + 4))
end

local function RefreshStats()
	for _, section in ipairs(sections) do FillSection(section) end
	LayoutSections()
end

local function Pane(parent)
	local pane = CreateFrame('Frame', nil, parent)
	pane:SetAllPoints()
	return pane
end

local function PaneTop()
	return Skin.DropdownHeight() + SIDEBAR.paneGap
end

local function AddScrollList(pane, top)
	pane.area = CreateFrame('Frame', nil, pane)
	pane.area:SetPoint('TOPLEFT', pane, 'TOPLEFT', 0, Pixel.Scale(-top))
	pane.area:SetPoint('BOTTOMRIGHT')
	local scroll, child = Skin.CreateScrollArea(pane.area, LIST.height, 0)
	scroll.child = child
	pane.scroll = scroll
	pane.rows = {}
end

local function ListRow(parent, height)
	local row = CreateFrame('Button', nil, parent)
	row:SetHeight(Pixel.Scale(height))
	Skin.CardRow(row)
	row.text = Text(row, LIST.size, 'skinText')
	row.text:SetPoint('LEFT', Pixel.Scale(8), 0)
	row.text:SetPoint('RIGHT', Pixel.Scale(-8), 0)
	row.text:SetJustifyH('LEFT')
	row.text:SetWordWrap(false)
	return row
end

local function PlaceListRow(row, parent, index, height)
	row:ClearAllPoints()
	SpanTop(row, parent, -Pixel.Scale((index - 1) * (height + LIST.gap)))
	row:Show()
end

local function FinishList(pane, count, height)
	for index = count + 1, #pane.rows do pane.rows[index]:Hide() end
	pane.scroll.child:SetHeight(Pixel.Scale(math.max(1, count * (height + LIST.gap))))
end

local TitlesPane, ReloadTitles
do
	local titles

	local function ByName(first, second)
		if first.index == NO_TITLE then return true end
		if second.index == NO_TITLE then return false end
		return first.key < second.key
	end

	local function KnownTitles()
		local list = { { index = NO_TITLE, label = 'No Title', key = 'no title' } }
		for index = 1, GetNumTitles() do
			local name = IsTitleKnown(index) and GetTitleName(index)
			if name then
				local label = strtrim((name:gsub('%%s', '')))
				table.insert(list, { index = index, label = label, key = label:lower() })
			end
		end
		table.sort(list, ByName)
		return list
	end

	local function PickTitle(row)
		SetCurrentTitle(row.titleIndex)
		for _, other in ipairs(sidebar.panes.titles.rows) do Skin.SetActiveEdge(other, other == row) end
	end

	local function TitleRow(parent)
		local row = ListRow(parent, LIST.height)
		row:SetScript('OnClick', PickTitle)
		return row
	end

	function RefreshTitles()
		local pane = sidebar.panes.titles
		if not pane:IsShown() then return end
		titles = titles or KnownTitles()
		local filter, count = pane.search:GetText():lower(), 0
		local current = GetCurrentTitle()
		if current <= 0 then current = NO_TITLE end
		for _, title in ipairs(titles) do
			if title.key:find(filter, 1, true) then
				count = count + 1
				local row = pane.rows[count] or TitleRow(pane.scroll.child)
				pane.rows[count] = row
				row.titleIndex = title.index
				row.text:SetText(title.label)
				Skin.SetActiveEdge(row, title.index == current)
				PlaceListRow(row, pane.scroll.child, count, LIST.height)
			end
		end
		FinishList(pane, count, LIST.height)
	end

	function ReloadTitles()
		titles = nil
	end

	function TitlesPane(parent)
		local pane, top = Pane(parent), PaneTop()
		pane:Hide()
		local search = Skin.CreateSearchBox(pane, SIDEBAR.width, function() RefreshTitles() end)
		SpanTop(search, pane, Pixel.Scale(-top))
		search.hint:SetText('Search titles')
		search.editBox:SetMaxLetters(24)
		pane.search = search.editBox
		AddScrollList(pane, top + LIST.search + SIDEBAR.paneGap)
		return pane
	end
end

local function InCombatNotice()
	if not InCombatLockdown() then return false end
	BUI.Print('Equipment sets cannot change during combat.')
	return true
end

local function PopupDialog(text, button)
	return {
		text = text, button1 = button, button2 = 'Cancel',
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
end

local function NameDialog(text, button, SaveName)
	local dialog = PopupDialog(text, button)
	dialog.hasEditBox, dialog.editBoxWidth = true, 200
	function dialog.OnAccept(popup)
		local name = strtrim(popup.EditBox:GetText())
		if name ~= '' and not InCombatLockdown() then SaveName(name, popup.data) end
	end
	function dialog.EditBoxOnEscapePressed(editBox)
		editBox:GetParent():Hide()
	end
	function dialog.EditBoxOnEnterPressed(editBox)
		local popup = editBox:GetParent()
		dialog.OnAccept(popup)
		popup:Hide()
	end
	return dialog
end

StaticPopupDialogs.BUI_NEW_EQUIPMENT_SET = NameDialog('Name for the new equipment set:', 'Create', function(name)
	C_EquipmentSet.CreateEquipmentSet(name, QUESTION_MARK)
end)
StaticPopupDialogs.BUI_RENAME_EQUIPMENT_SET = NameDialog('Rename %s to:', 'Rename', function(name, setID)
	C_EquipmentSet.ModifyEquipmentSet(setID, name)
end)
StaticPopupDialogs.BUI_DELETE_EQUIPMENT_SET = PopupDialog('Delete the equipment set %s?', 'Delete')
StaticPopupDialogs.BUI_DELETE_EQUIPMENT_SET.OnAccept = function(popup)
	if not InCombatLockdown() then C_EquipmentSet.DeleteEquipmentSet(popup.data) end
end

local SetsPane
do
	local SET = { height = 36, icon = 28, marker = 14, button = 24, blockGap = 8, columns = 9, cell = 24, cellGap = 3, cellPad = 4 }
	local SET_SLOT_NAMES = {
		'Head', 'Neck', 'Shoulder', 'Shirt', 'Chest', 'Waist', 'Legs', 'Feet', 'Wrist', 'Hands',
		'Finger 1', 'Finger 2', 'Trinket 1', 'Trinket 2', 'Back', 'Main Hand', 'Off Hand', 'Ranged', 'Tabard',
	}
	local SET_CELLS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17 }
	local selected, lastWorn

	local function IsWorn(slot, itemID)
		return GetInventoryItemID('player', slot) == itemID
	end

	-- counts the bank too
	local function IsOwned(itemID)
		return C_Item.GetItemCount(itemID, true, true) > 0
	end

	local function MissingItems(setID)
		local missing = {}
		for slot, itemID in pairs(C_EquipmentSet.GetItemIDs(setID) or {}) do
			if itemID > 0 and not IsWorn(slot, itemID) and not IsOwned(itemID) then
				local name = C_Item.GetItemInfo(itemID) or 'item ' .. itemID
				table.insert(missing, (SET_SLOT_NAMES[slot] or 'Slot') .. ': ' .. name)
			end
		end
		return missing
	end

	local function EquipSet(setID)
		if setID and not InCombatNotice() then EquipmentManager_EquipSet(setID) end
	end

	local function EditSetIcon(setID, name)
		local popup = GearManagerPopupFrame
		popup:Hide()
		popup:SetParent(UIParent)
		popup:SetFrameStrata('DIALOG')
		popup:EnableMouse(true)
		popup:ClearAllPoints()
		popup:SetPoint('TOPLEFT', frame, 'TOPRIGHT', Pixel.Scale(4), 0)
		Skin.TipIconPopup(context, popup)
		popup.mode = IconSelectorPopupFrameModes.Edit
		popup.setID = setID
		popup.origName = name
		popup:Show()
	end

	local function ShowSetMenu(row)
		local setID, name = row.setID, row.setName
		local assigned = C_EquipmentSet.GetEquipmentSetAssignedSpec(setID)
		local items = {}
		local function Add(text, Run, checked)
			table.insert(items, {
				text = text, checked = checked,
				callback = function()
					if not InCombatNotice() then Run() end
				end,
			})
		end

		table.insert(items, { title = true, text = name })
		Add('Equip', function() EquipmentManager_EquipSet(setID) end)
		table.insert(items, { separator = true })
		table.insert(items, { title = true, text = 'Assign to spec' })
		for spec = 1, GetNumSpecializations() do
			local _, specName = C_SpecializationInfo.GetSpecializationInfo(spec)
			Add(specName, function()
				C_EquipmentSet.AssignSpecToEquipmentSet(setID, spec)
				RefreshSets()
			end, assigned == spec)
		end
		Add('No spec', function()
			C_EquipmentSet.UnassignEquipmentSetSpec(setID)
			RefreshSets()
		end, not assigned)
		table.insert(items, { separator = true })
		Add('Rename', function() StaticPopup_Show('BUI_RENAME_EQUIPMENT_SET', name, nil, setID) end)
		Add('Change Icon', function() EditSetIcon(setID, name) end)
		Add('Delete', function() StaticPopup_Show('BUI_DELETE_EQUIPMENT_SET', name, nil, setID) end)
		Skin.ContextMenu(items, { atCursor = true, width = 200 })
	end

	local function ShowSetTip(row)
		local missing = MissingItems(row.setID)
		GameTooltip:SetOwner(row, 'ANCHOR_LEFT')
		GameTooltip:SetText(row.setName, 1, 1, 1)
		if #missing == 0 then
			GameTooltip:AddLine('All items available', 0.5, 0.9, 0.5)
		else
			GameTooltip:AddLine('Missing:', 1, 0.4, 0.4)
			for _, line in ipairs(missing) do GameTooltip:AddLine(line, 0.8, 0.8, 0.8) end
		end
		GameTooltip:AddLine(' ')
		GameTooltip:AddLine('Double-click to equip, right-click for spec binding.', 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end

	local function SetRow(parent)
		local row = ListRow(parent, SET.height)
		local iconFrame = CreateFrame('Frame', nil, row, 'BackdropTemplate')
		iconFrame:SetSize(Pixel.Scale(SET.icon), Pixel.Scale(SET.icon))
		iconFrame:SetPoint('LEFT', Pixel.Scale(4), 0)
		Painter.Custom(iconFrame, Skin.PaintPanelBackdrop)
		row.icon = Icon(iconFrame)

		row.marker = row:CreateTexture(nil, 'ARTWORK')
		row.marker:SetSize(Pixel.Scale(SET.marker), Pixel.Scale(SET.marker))
		row.marker:SetPoint('RIGHT', Pixel.Scale(-8), 0)
		Widget.SetGlyph(row.marker, BUILib.GetLibMedia('check'))
		Painter.Tint(row.marker, 'positive')

		row.text:ClearAllPoints()
		row.text:SetPoint('TOPLEFT', iconFrame, 'TOPRIGHT', Pixel.Scale(8), Pixel.Scale(-1))
		row.text:SetPoint('RIGHT', row.marker, 'LEFT', Pixel.Scale(-6), 0)
		Pixel.ApplyFont(row.text, LIST.size + 1, BUILib.Font, '')
		row.status = Text(row, LIST.size - 1, 'skinLabel')
		row.status:SetPoint('TOPLEFT', row.text, 'BOTTOMLEFT', 0, Pixel.Scale(-2))
		row.status:SetPoint('RIGHT', row.marker, 'LEFT', Pixel.Scale(-6), 0)
		row.status:SetJustifyH('LEFT')
		row.status:SetWordWrap(false)

		row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
		row:SetScript('OnClick', function(_, mouseButton)
			selected = row.setID
			RefreshSets()
			if mouseButton == 'RightButton' then ShowSetMenu(row) end
		end)
		row:SetScript('OnDoubleClick', function() EquipSet(row.setID) end)
		row:HookScript('OnEnter', ShowSetTip)
		row:HookScript('OnLeave', GameTooltip_Hide)
		return row
	end

	local function GridCell(grid)
		local cell = CreateFrame('Button', nil, grid, 'BackdropTemplate')
		cell:SetSize(Pixel.Scale(SET.cell), Pixel.Scale(SET.cell))
		Skin.PaintPanelBackdrop(cell)
		cell.icon = Icon(cell)
		cell:SetScript('OnEnter', function()
			if not cell.itemID then return end
			GameTooltip:SetOwner(cell, 'ANCHOR_LEFT')
			GameTooltip:SetItemByID(cell.itemID)
			if cell.isMissing then GameTooltip:AddLine('Not in your bags', 1, 0.4, 0.4) end
			GameTooltip:Show()
		end)
		cell:SetScript('OnLeave', GameTooltip_Hide)
		return cell
	end

	local function AddGrid(pane)
		local spacing = SET.cell + SET.cellGap
		local rows = math.ceil(#SET_CELLS / SET.columns)
		local left = math.floor((SIDEBAR.width - SET.columns * spacing + SET.cellGap) / 2)
		pane.grid = CreateFrame('Frame', nil, pane)
		pane.grid:SetHeight(Pixel.Scale(rows * spacing - SET.cellGap + SET.cellPad * 2))
		pane.grid:SetPoint('BOTTOMLEFT', pane.equip, 'TOPLEFT', 0, Pixel.Scale(SET.blockGap))
		pane.grid:SetPoint('BOTTOMRIGHT', pane.new, 'TOPRIGHT', 0, Pixel.Scale(SET.blockGap))
		BUILib.Skin.Shell(pane.grid, CARD)
		pane.cells = {}
		for index in ipairs(SET_CELLS) do
			local column, row = (index - 1) % SET.columns, math.floor((index - 1) / SET.columns)
			local cell = GridCell(pane.grid)
			cell:SetPoint('TOPLEFT', pane.grid, 'TOPLEFT', Pixel.Scale(left + column * spacing), Pixel.Scale(-(SET.cellPad + row * spacing)))
			pane.cells[index] = cell
		end
	end

	local function PaneButton(pane, label, tooltip, onClick)
		local width = math.floor((SIDEBAR.width - SET.blockGap * 2) / 3)
		local button = Skin.SmallButton(pane, width, SET.button, label)
		button:SetScript('OnClick', onClick)
		button:HookScript('OnEnter', function() Widget.ShowTip(button, tooltip, { anchor = 'TOP' }) end)
		button:HookScript('OnLeave', function() Widget.HideTip() end)
		return button
	end

	local function SaveSelected()
		if not selected or InCombatNotice() then return end
		C_EquipmentSet.SaveEquipmentSet(selected)
		BUI.Print('Equipment set updated with your current gear.')
		RefreshSets()
	end

	local function AskNewSet()
		if not InCombatNotice() then StaticPopup_Show('BUI_NEW_EQUIPMENT_SET') end
	end

	function SetsPane(parent)
		local pane = Pane(parent)
		pane:Hide()
		pane.equip = PaneButton(pane, 'Equip', 'Equip the selected set', function() EquipSet(selected) end)
		pane.equip:SetPoint('BOTTOMLEFT')
		pane.save = PaneButton(pane, 'Save', 'Overwrite the selected set with what you are wearing', SaveSelected)
		pane.save:SetPoint('BOTTOM')
		pane.new = PaneButton(pane, 'New', 'Save what you are wearing as a new set', AskNewSet)
		pane.new:SetPoint('BOTTOMRIGHT')
		AddGrid(pane)

		AddScrollList(pane, PaneTop())
		pane.area:SetPoint('BOTTOMRIGHT', pane.grid, 'TOPRIGHT', 0, Pixel.Scale(SET.blockGap))
		pane.empty = Text(pane, LIST.size, 'skinLabel')
		pane.empty:SetPoint('TOP', pane.area, 'TOP', 0, Pixel.Scale(-12))
		pane.empty:SetText('No equipment sets yet.')
		pane.empty:Hide()
		return pane
	end

	local function FillCell(cell, slot, itemID)
		cell.itemID, cell.isMissing = itemID, nil
		if not itemID then
			cell.icon:SetTexture(nil)
			return
		end
		cell.isMissing = not IsWorn(slot, itemID) and not IsOwned(itemID)
		cell.icon:SetTexture(C_Item.GetItemIconByID(itemID) or QUESTION_MARK)
		cell.icon:SetDesaturated(cell.isMissing)
		cell.icon:SetAlpha(cell.isMissing and 0.55 or 1)
	end

	local function RefreshGrid(pane)
		local items = selected and C_EquipmentSet.GetItemIDs(selected)
		pane.grid:SetShown(items ~= nil)
		for index, slot in ipairs(SET_CELLS) do
			local cell, itemID = pane.cells[index], items and items[slot]
			FillCell(cell, slot, itemID and itemID > 0 and itemID or nil)
			local border = cell.isMissing and MISSING_COLOR or PALETTE.edge
			cell:SetBackdropBorderColor(border[1], border[2], border[3], 1)
		end
	end

	local function SetStatus(setID, isWorn, items, worn, lost)
		local status = ('%d/%d'):format(worn, items)
		if lost > 0 then status = ('|cff%s%d missing|r'):format(BUI.Hex(unpack(MISSING_COLOR)), lost) end
		if isWorn then status = ('|cff%sEquipped|r'):format(BUI.Hex(Painter.Color('positive'))) end
		local spec = C_EquipmentSet.GetEquipmentSetAssignedSpec(setID)
		local _, specName
		if spec then _, specName = C_SpecializationInfo.GetSpecializationInfo(spec) end
		return specName and status .. '  ||  ' .. specName or status
	end

	-- two sets with the same gear both count as equipped, the one picked last wins
	local function FillSets(pane)
		local character = BUI.db.char
		local count, worn, hasSelected = 0, nil, false
		for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do
			local name, icon, _, isEquipped, items, itemsWorn, _, itemsLost = C_EquipmentSet.GetEquipmentSetInfo(setID)
			if name and name ~= '' then
				count = count + 1
				if isEquipped then character.chosenEquipmentSet = character.chosenEquipmentSet or setID end
				local isChosen = setID == character.chosenEquipmentSet
				local isWorn = isEquipped or isChosen
				if isChosen or isWorn and not worn then worn = setID end
				if setID == selected then hasSelected = true end

				local row = pane.rows[count] or SetRow(pane.scroll.child)
				pane.rows[count] = row
				row.setID, row.setName = setID, name
				row.text:SetText(name)
				row.icon:SetTexture(icon)
				row.marker:SetShown(isWorn)
				row.status:SetText(SetStatus(setID, isWorn, items, itemsWorn, itemsLost))
				PlaceListRow(row, pane.scroll.child, count, SET.height)
			end
		end
		return count, worn, hasSelected
	end

	function RefreshSets(followWorn)
		local pane = sidebar.panes.sets
		if not pane:IsShown() then return end
		local count, worn, hasSelected = FillSets(pane)
		if worn ~= lastWorn then followWorn = true end
		lastWorn = worn
		if followWorn and worn or not hasSelected then selected = worn end
		for index = 1, count do Skin.SetActiveEdge(pane.rows[index], pane.rows[index].setID == selected) end
		FinishList(pane, count, SET.height)
		pane.empty:SetShown(count == 0)
		RefreshGrid(pane)
	end
end

local function AddItemLevel(pane, headline)
	pane.itemLevel = Text(headline, HEADLINE.size, 'skinTitle')
	pane.itemLevel:SetJustifyH('LEFT')
	pane.itemLevel:SetPoint('LEFT', headline, 'LEFT', Pixel.Scale(HEADLINE.pad), -Pixel.Scale(HEADLINE.drop))

	local hover = CreateFrame('Button', nil, headline)
	hover:SetPoint('TOPLEFT', pane.itemLevel, 'TOPLEFT', 0, 0)
	hover:SetPoint('BOTTOMRIGHT', pane.itemLevel, 'BOTTOMRIGHT', 0, 0)
	hover:SetScript('OnEnter', function()
		local rows = {
			{ left = 'Equipped', right = ('%.2f'):format(hover.equipped) },
			{ left = 'Average (bags included)', right = ('%.2f'):format(hover.total), rightColor = { Painter.Color('skinTitle') } },
		}
		if hover.pvp > 0 then table.insert(rows, { left = 'PvP', right = ('%.2f'):format(hover.pvp), rightColor = { Painter.Color('positive') } }) end
		Widget.ShowTipRows(hover, 'Item Level', rows, { anchor = 'BOTTOM' })
	end)
	hover:SetScript('OnLeave', function() Widget.HideTip() end)
	pane.itemLevelHover = hover
end

local function InfoLine(headline, above)
	local text = Text(headline, HEADLINE.info, 'skinText')
	text:SetJustifyH('RIGHT')
	if above then
		text:SetPoint('TOPRIGHT', above, 'BOTTOMRIGHT', 0, Pixel.Scale(-HEADLINE.lineGap))
	else
		text:SetPoint('TOPRIGHT', headline, 'TOPRIGHT', -Pixel.Scale(HEADLINE.pad), -Pixel.Scale(HEADLINE.pad))
	end
	return text
end

local LootSpecName, LootSpecButton
do
	local SHORT_SPECS = {
		[250] = 'Blood', [251] = 'Frost', [252] = 'Unholy',
		[577] = 'Havoc', [581] = 'Veng', [1480] = 'Devour',
		[102] = 'Boomy', [103] = 'Feral', [104] = 'Guard', [105] = 'Resto',
		[1467] = 'Dev', [1468] = 'Pres', [1473] = 'Aug',
		[253] = 'BM', [254] = 'Marks', [255] = 'Surv',
		[62] = 'Arcane', [63] = 'Fire', [64] = 'Frost',
		[268] = 'Brew', [270] = 'MW', [269] = 'WW',
		[65] = 'Holy', [66] = 'Prot', [70] = 'Ret',
		[256] = 'Disc', [257] = 'Holy', [258] = 'Shadow',
		[259] = 'Sin', [260] = 'Outlaw', [261] = 'Sub',
		[262] = 'Ele', [263] = 'Enh', [264] = 'Resto',
		[265] = 'Aff', [266] = 'Demo', [267] = 'Destro',
		[71] = 'Arms', [72] = 'Fury', [73] = 'Prot',
	}
	local CURRENT_SPEC_ICON = 132222

	function LootSpecName()
		local lootSpec = GetLootSpecialization()
		if lootSpec and lootSpec ~= 0 then
			local _, name = GetSpecializationInfoByID(lootSpec)
			return SHORT_SPECS[lootSpec] or name or '?'
		end
		local spec = C_SpecializationInfo.GetSpecialization()
		if not spec then return 'None' end
		local specID, name = C_SpecializationInfo.GetSpecializationInfo(spec)
		return SHORT_SPECS[specID] or name or 'None'
	end

	local function ShowLootSpecMenu(anchor)
		if InCombatLockdown() then return end
		local current = GetLootSpecialization()
		local function Entry(label, specID, icon)
			local hex = BUI.Hex(Painter.Color(current == specID and 'skinTitle' or 'skinLabel'))
			return { text = '|cff' .. hex .. label .. '|r', icon = icon, callback = function() SetLootSpecialization(specID) end }
		end

		local items = {
			{ title = 'Loot Specialization' },
			Entry('Current Specialization (' .. LootSpecName() .. ')', 0, CURRENT_SPEC_ICON),
			{ separator = true },
		}
		for spec = 1, GetNumSpecializations() do
			local specID, name, _, icon = C_SpecializationInfo.GetSpecializationInfo(spec)
			if specID then table.insert(items, Entry(name, specID, icon)) end
		end
		Skin.ContextMenu(items, { anchor = anchor, point = 'TOPRIGHT', relPt = 'BOTTOMRIGHT', offsetY = -4, width = 230 })
	end

	function LootSpecButton(headline, above)
		local button = CreateFrame('Button', nil, headline)
		button:SetSize(Pixel.Scale(80), Pixel.Scale(HEADLINE.info + 2))
		button:SetPoint('TOPRIGHT', above, 'BOTTOMRIGHT', 0, Pixel.Scale(-HEADLINE.lineGap))
		button.text = Text(button, HEADLINE.info, 'skinText')
		button.text:SetJustifyH('RIGHT')
		button.text:SetPoint('TOPRIGHT')
		button:SetScript('OnClick', ShowLootSpecMenu)
		button:SetScript('OnEnter', function()
			button.text:SetTextColor(Painter.Color('skinTitle'))
			Widget.ShowTip(button, 'Click to change your loot specialization', { anchor = 'LEFT' })
		end)
		button:SetScript('OnLeave', function()
			button.text:SetTextColor(Painter.Color('skinText'))
			Widget.HideTip()
		end)
		return button
	end
end

local function StatsPane(parent)
	local pane, top = Pane(parent), PaneTop()
	local height = HEADLINE.info * 4 + HEADLINE.lineGap * 3 + HEADLINE.pad * 2
	local headline = CreateFrame('Frame', nil, pane)
	SpanTop(headline, pane, Pixel.Scale(-top))
	headline:SetHeight(Pixel.Scale(height))
	BUILib.Skin.Shell(headline, CARD)
	AddItemLevel(pane, headline)
	pane.score = InfoLine(headline)
	pane.pvpItemLevel = InfoLine(headline, pane.score)
	pane.durability = InfoLine(headline, pane.pvpItemLevel)
	pane.lootSpec = LootSpecButton(headline, pane.durability)

	AddScrollList(pane, top + height + SIDEBAR.paneGap)
	for _, definition in ipairs(STAT_SECTIONS) do table.insert(sections, StatSection(pane.scroll.child, definition)) end
	return pane
end

local function ShowPane(key)
	for paneKey, pane in pairs(sidebar.panes) do pane:SetShown(paneKey == key) end
	for _, tab in ipairs(sidebar.tabs) do Skin.SetSegmentSelected(tab, tab.key == key) end
	if key == 'titles' then RefreshTitles() end
	if key == 'sets' then RefreshSets(true) end
end

local function BuildSidebar()
	sidebar = CreateFrame('Frame', nil, frame)
	sidebar:SetPoint('TOPLEFT', frame, 'TOPLEFT', SIDEBAR.x, TOP + 6)
	sidebar:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', SIDEBAR.x, SLOT.size + BOTTOM + 10)
	sidebar:SetWidth(SIDEBAR.width)

	local strip = CreateFrame('Frame', nil, sidebar)
	strip:SetPoint('TOPLEFT')
	sidebar.tabs = {}
	for index, key in ipairs({ 'stats', 'titles', 'sets' }) do
		local tab = CreateFrame('Button', nil, strip)
		tab.key = key
		tab:SetScript('OnClick', function() ShowPane(key) end)
		sidebar.tabs[index] = tab
	end
	Skin.SegmentStrip(strip, sidebar.tabs, SIDEBAR.width)

	sidebar.panes = { stats = StatsPane(sidebar), titles = TitlesPane(sidebar), sets = SetsPane(sidebar) }
	ShowPane('stats')
	-- text after the first ShowPane, there's no font on these before it
	for index, label in ipairs({ 'Character', 'Titles', 'Sets' }) do sidebar.tabs[index]:SetText(label) end
end

local function DurabilityColor(percent)
	if percent > 50 then return (100 - percent) / 50, 1, 0 end
	return 1, percent / 50, 0
end

local function RefreshItemLevel(pane)
	local total, equipped, pvp = GetAverageItemLevel()
	local hover = pane.itemLevelHover
	if IsSecret(pvp) then pvp = 0 end
	if IsSecret(equipped) or IsSecret(total) then
		pane.itemLevel:SetText('')
		hover:EnableMouse(false)
	else
		pane.itemLevel:SetFormattedText('%.2f', equipped)
		hover.equipped, hover.total, hover.pvp = equipped, total, pvp
		hover:EnableMouse(true)
	end

	if pvp > 0 then
		pane.pvpItemLevel:SetFormattedText('PvP iLvl: |cff%s%d|r', BUI.Hex(Painter.Color('positive')), math.floor(pvp))
	else
		pane.pvpItemLevel:SetText('')
	end
end

local function RefreshHeader()
	local pane = sidebar.panes.stats
	RefreshItemLevel(pane)
	local score = C_ChallengeMode.GetOverallDungeonScore()
	if score and not IsSecret(score) and score > 0 then
		pane.score:SetText('M+ Score: ' .. BUI.Tools.DungeonScoreColor(score):WrapTextInColorCode(math.floor(score)))
	else
		pane.score:SetText('')
	end

	local percent = BUI.Tools.LowestDurability()
	pane.durability:SetFormattedText('Durability: |cff%s%d%%|r', BUI.Hex(DurabilityColor(percent)), percent)
	pane.lootSpec.text:SetFormattedText('Loot Spec: |cff%s%s|r', BUI.Hex(Painter.Color('skinTitle')), LootSpecName())
	pane.lootSpec:SetWidth(pane.lootSpec.text:GetStringWidth() + Pixel.Scale(2))
end

local ToggleButton
do
	local function PaintToggle(texture, toggle)
		if not toggle.atlas then
			texture:SetTexture(toggle.icon)
			Skin.CropIcon(texture)
			return
		end
		local atlas = C_Texture.GetAtlasInfo(toggle.atlas)
		local left, right, top, bottom = unpack(toggle.crop)
		local width, height = atlas.rightTexCoord - atlas.leftTexCoord, atlas.bottomTexCoord - atlas.topTexCoord
		texture:SetTexture(atlas.file)
		texture:SetTexCoord(atlas.leftTexCoord + width * left, atlas.leftTexCoord + width * right, atlas.topTexCoord + height * top, atlas.topTexCoord + height * bottom)
	end

	local function OpenToggle(toggle)
		if toggle.key == 'GreatVault' then
			WeeklyRewards_ShowUI()
		else
			BUI[toggle.key].Toggle()
		end
	end

	function ToggleButton(toggle)
		local button = Skin.SmallButton(frame, TOGGLE.size, TOGGLE.size, '')
		button:SetFrameLevel(frame:GetFrameLevel() + 5)
		local texture = button:CreateTexture(nil, 'ARTWORK')
		texture:SetPoint('TOPLEFT', 2, -2)
		texture:SetPoint('BOTTOMRIGHT', -2, 2)
		PaintToggle(texture, toggle)
		button:HookScript('OnEnter', function()
			GameTooltip:SetOwner(button, 'ANCHOR_TOP')
			GameTooltip:SetText(toggle.title, 1, 1, 1)
			GameTooltip:Show()
		end)
		button:HookScript('OnLeave', GameTooltip_Hide)
		button:SetScript('OnClick', function() OpenToggle(toggle) end)
		if toggle.relay then BUI.SecureRelay.Attach(button, { action = BUI.CurrencyManager[toggle.relay], fresh = true }) end
		return button
	end
end

local function LayoutToggles()
	local previous
	for index, toggle in ipairs(TOGGLES) do
		local button = toggleButtons[index]
		local isShown = Sheet().buttons[toggle.key] ~= false
		button:ClearAllPoints()
		button:SetShown(isShown)
		if isShown and previous then button:SetPoint('RIGHT', previous, 'LEFT', Pixel.Scale(-TOGGLE.gap), 0) end
		if isShown and not previous then button:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', Pixel.Scale(-TOGGLE.edge), Pixel.Scale(TOGGLE.edge)) end
		if isShown then previous = button end
	end
end

local BuildModel
do
	local ART = {
		width = 256, top = 256, bottom = 128, shade = 0.55, dark = 0.7,
		darkByRace = { BLOODELF = 0.8, NIGHTELF = 0.6, SCOURGE = 0.3, TROLL = 0.6, ORC = 0.6, WORGEN = 0.5, GOBLIN = 0.6 },
	}
	local ART_EDGES = {
		{ 'TOPLEFT', 'TOPRIGHT', 'SetHeight' },
		{ 'BOTTOMLEFT', 'BOTTOMRIGHT', 'SetHeight' },
		{ 'TOPLEFT', 'BOTTOMLEFT', 'SetWidth' },
		{ 'TOPRIGHT', 'BOTTOMRIGHT', 'SetWidth' },
	}

	local function AddArtShade(art, side)
		local shade = art:CreateTexture(nil, 'ARTWORK')
		shade:SetPoint('TOP' .. side)
		shade:SetPoint('BOTTOM' .. side)
		shade:SetWidth(LABEL_ZONE)
		shade:SetColorTexture(1, 1, 1, 1)
		local dark, clear = CreateColor(0, 0, 0, ART.shade), CreateColor(0, 0, 0, 0)
		if side == 'LEFT' then
			shade:SetGradient('HORIZONTAL', dark, clear)
		else
			shade:SetGradient('HORIZONTAL', clear, dark)
		end
	end

	local function AddArtEdges(art)
		local edges = {}
		for index, edge in ipairs(ART_EDGES) do
			local from, to, setSize = unpack(edge)
			local line = art:CreateTexture(nil, 'OVERLAY')
			Painter.Fill(line, 'skinBorder')
			line:SetPoint(from)
			line:SetPoint(to)
			line[setSize](line, 1)
			edges[index] = line
		end
		BUILib.Skin.AlignEdges(art, nil, edges)
	end

	-- 1 is the top left piece, 3 the bottom left
	local function RaceArt()
		local art = CreateFrame('Frame', nil, frame)
		art:SetPoint('TOPLEFT', frame, 'TOPLEFT', MODEL.x, TOP + 6)
		art:SetSize(MODEL.width, MODEL.height)

		local scale = math.max(MODEL.width / ART.width, MODEL.height / (ART.top + ART.bottom))
		local cropX = (1 - MODEL.width / (ART.width * scale)) / 2
		local cropY = ((ART.top + ART.bottom) * scale - MODEL.height) / 2
		local topHeight, bottomHeight = ART.top * scale, ART.bottom * scale
		local _, race = UnitRace('player')
		local path = DressUpTexturePath(race)
		local function Piece(file, height, top, bottom)
			local texture = art:CreateTexture(nil, 'BACKGROUND')
			texture:SetTexture(path .. file)
			texture:SetSize(MODEL.width, height)
			texture:SetTexCoord(cropX, 1 - cropX, top, bottom)
			return texture
		end
		local upper = Piece(1, topHeight - cropY, cropY / topHeight, 1)
		upper:SetPoint('TOPLEFT', art, 'TOPLEFT', 0, 0)
		local lower = Piece(3, bottomHeight - cropY, 0, 1 - cropY / bottomHeight)
		lower:SetPoint('TOPLEFT', upper, 'BOTTOMLEFT', 0, 0)

		local dark = art:CreateTexture(nil, 'BORDER')
		dark:SetAllPoints()
		dark:SetColorTexture(0, 0, 0, 1)
		dark:SetAlpha(ART.darkByRace[strupper(race)] or ART.dark)
		art.pieces = { upper, lower, dark }

		AddArtShade(art, 'LEFT')
		AddArtShade(art, 'RIGHT')
		AddArtEdges(art)
		return art
	end

	local function TurnModel()
		model.facing = model.dragFacing + (GetCursorPosition() - model.dragX) / 60
		model:SetFacing(model.facing)
	end

	local function StopTurning()
		model:SetScript('OnUpdate', nil)
	end

	local function OnModelMouseDown(_, mouseButton)
		if mouseButton == 'LeftButton' then
			model.dragX, model.dragFacing = GetCursorPosition(), model.facing
			model:SetScript('OnUpdate', TurnModel)
		elseif mouseButton == 'RightButton' then
			model.facing, model.scale = 0, 1
			model:SetFacing(0)
			model:SetCamDistanceScale(1)
			model:SetPosition(0, 0, 0)
		end
	end

	function BuildModel()
		local art = RaceArt()
		model = CreateFrame('PlayerModel', nil, frame)
		model.art, model.facing, model.scale = art, 0, 1
		model:SetFrameLevel(art:GetFrameLevel() + 1)
		model:SetSize(MODEL.width, MODEL.height)
		model:SetPoint('TOPLEFT', frame, 'TOPLEFT', MODEL.x, TOP + 6)
		model:EnableMouse(true)
		model:EnableMouseWheel(true)
		model:SetScript('OnMouseDown', OnModelMouseDown)
		model:SetScript('OnMouseUp', StopTurning)
		model:SetScript('OnHide', StopTurning)
		model:SetScript('OnMouseWheel', function(_, delta)
			model.scale = math.clamp(model.scale + (delta > 0 and -0.1 or 0.1), 0.4, 2)
			model:SetCamDistanceScale(model.scale)
		end)
	end
end

local function RefreshModel()
	model:SetUnit('player')
	model:SetPortraitZoom(0)
	model:SetPosition(0, 0, 0)
	model:SetFacing(model.facing)
	model:SetCamDistanceScale(model.scale)
end

local function ApplyRaceArt()
	for _, piece in ipairs(model.art.pieces) do piece:SetShown(Sheet().raceArt) end
end

local function ApplyTint()
	local tint = Skinning().characterFrameTint
	if not tint or not Skinning().characterFrameTintEnabled then return frame.tint:Hide() end
	frame.tint:SetVertexColor(unpack(tint))
	frame.tint:Show()
end

local function PlaceSheet()
	Skin.HomePosition(frame, 'characterFrame', nil, nil, nil, CharacterFrame)
end

local function SaveSheetPlace()
	if Skin.PositionMode() == 'remember' then Skin.SavePosition(frame, 'characterFrame') end
end

-- keep the top left corner where it was
local function ScaleSheet()
	local left, top, before = frame:GetLeft(), frame:GetTop(), frame:GetEffectiveScale()
	Pixel.SetScale(frame, SheetScale())
	local _, relativeTo = frame:GetPoint(1)
	if not left or relativeTo ~= UIParent then return end
	local ratio = before / frame:GetEffectiveScale()
	frame:ClearAllPoints()
	frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left * ratio, top * ratio)
	SaveSheetPlace()
end

local function ReserveRoom()
	Skin.ReserveWidth(CharacterFrame, SHEET.width * SheetScale(), CharacterFrame)
end

local function ApplyScale()
	ScaleSheet()
	if context.Enabled() then ReserveRoom() end
	settingsSlide.Refit()
end

local AddDragging
do
	local dragger = CreateFrame('Frame')
	dragger:Hide()

	dragger:SetScript('OnUpdate', function()
		local cursorX, cursorY = GetCursorPosition()
		local scale = frame:GetEffectiveScale()
		local toSheet = UIParent:GetEffectiveScale() / scale
		local width, height = frame:GetSize()
		local left = math.min(math.max(cursorX / scale - dragger.grabX, 0), UIParent:GetWidth() * toSheet - width)
		local top = math.min(math.max(cursorY / scale - dragger.grabY, height), UIParent:GetHeight() * toSheet)
		frame:ClearAllPoints()
		frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
	end)

	local function StartDrag()
		HidePicker()
		wasDragged = true
		local cursorX, cursorY = GetCursorPosition()
		local scale = frame:GetEffectiveScale()
		dragger.grabX, dragger.grabY = cursorX / scale - frame:GetLeft(), cursorY / scale - frame:GetTop()
		dragger:Show()
	end

	local function StopDrag()
		if not dragger:IsShown() then return end
		dragger:Hide()
		SaveSheetPlace()
	end

	function AddDragging(handle)
		handle:EnableMouse(true)
		handle:RegisterForDrag('LeftButton')
		handle:SetScript('OnDragStart', StartDrag)
		handle:SetScript('OnDragStop', StopDrag)
		handle:HookScript('OnHide', StopDrag)
	end
end

local BindCloseButton, ReleaseCloseButton
do
	local home, isHooked

	local function HookHover(close, ours)
		if isHooked then return end
		isHooked = true
		close:HookScript('OnEnter', function()
			if home then ours:GetScript('OnEnter')(ours) end
		end)
		close:HookScript('OnLeave', function() ours:GetScript('OnLeave')(ours) end)
	end

	-- their x sits on top of ours, see-through, and takes the click
	function BindCloseButton()
		if home then return end
		local close, ours = CharacterFrame.CloseButton, frame.closeButton
		home = {
			point = { close:GetPoint(1) }, size = { close:GetSize() },
			strata = close:GetFrameStrata(), level = close:GetFrameLevel(),
		}
		HookHover(close, ours)
		close.__buiKeepMouse = true
		close:SetIgnoreParentAlpha(true)
		close:SetAlpha(0)
		close:ClearAllPoints()
		close:SetPoint('TOPLEFT', ours, 'TOPLEFT')
		close:SetPoint('BOTTOMRIGHT', ours, 'BOTTOMRIGHT')
		close:SetFrameStrata(ours:GetFrameStrata())
		close:SetFrameLevel(ours:GetFrameLevel() + 1)
		close:EnableMouse(true)
		close:Show()
		ours:EnableMouse(false)
	end

	function ReleaseCloseButton()
		if not home then return end
		local close = CharacterFrame.CloseButton
		close:SetIgnoreParentAlpha(false)
		close:SetAlpha(1)
		close:ClearAllPoints()
		close:SetPoint(unpack(home.point, 1, 5))
		close:SetFrameStrata(home.strata)
		close:SetFrameLevel(home.level)
		close:SetSize(unpack(home.size))
		home = nil
	end
end

local function AddHeaderText(titleBar)
	frame.levelText = Text(titleBar, HEADER.levelSize, 'skinText')
	frame.levelText:SetPoint('LEFT', titleBar, 'LEFT', Pixel.Scale(HEADER.levelX), 0)
	frame.titleText:ClearAllPoints()
	Pixel.ApplyFont(frame.titleText, HEADER.nameSize, BUILib.Font, '')
	frame.titleText:SetPoint('BOTTOMLEFT', frame.levelText, 'RIGHT', Pixel.Scale(HEADER.nameGap), 0)
	Painter.Custom(frame.titleText, function(text)
		local _, class = UnitClass('player')
		text:SetTextColor(C_ClassColor.GetClassColor(class):GetRGB())
	end)
	frame.specText = Text(frame, HEADER.specSize, 'skinLabel')
	frame.specText:SetPoint('TOPLEFT', frame.titleText, 'BOTTOMLEFT', 0, Pixel.Scale(-HEADER.specGap))
end

local function BuildTitleBar()
	local titleBar = Skin.CreateTitleBar(frame, UnitName('player'), HEADER.height, function()
		if CharacterFrame:IsShown() then HideUIPanel(CharacterFrame) end
	end)
	local close = titleBar.closeBtn.frame
	frame.closeButton = close
	AddDragging(titleBar)

	local cog = BUILib.Controls.Icon(frame, {
		icon = 'cog', size = 20, iconScale = 0.7, idleColor = { Painter.Color('skinLabel') },
		tooltip = 'Sheet settings', onClick = function() settingsSlide.Toggle() end,
	}).frame
	cog:SetPoint('RIGHT', close, 'LEFT', Pixel.Scale(-4), 0)
	cog:SetFrameLevel(frame:GetFrameLevel() + 10)
	BUI.SecureRelay.Attach(cog, { action = BUI.CurrencyManager.LeaveAction, fresh = true })
	AddHeaderText(titleBar)
end

local function BuildFrame()
	frame = CreateFrame('Frame', nil, CharacterFrame, 'BackdropTemplate')
	frame.__buiKeepMouse = true
	frame:SetSize(SHEET.width, SHEET.height)
	Painter.Custom(frame, Skin.PaintPanelBackdrop)
	frame:SetIgnoreParentAlpha(true)
	frame:SetFrameStrata('HIGH')
	frame:SetFrameLevel(SHEET.level)
	frame:SetScale(SheetScale())
	AddDragging(frame)

	frame.tint = frame:CreateTexture(nil, 'BACKGROUND', nil, 1)
	frame.tint:SetPoint('TOPLEFT', Pixel.Scale(1), Pixel.Scale(-1))
	frame.tint:SetPoint('BOTTOMRIGHT', Pixel.Scale(-1), Pixel.Scale(1))
	frame.tint:SetTexture(Widget.WHITE)
	ApplyTint()
	PlaceSheet()

	BuildTitleBar()
	BuildModel()
	ApplyRaceArt()
	overlay = CreateFrame('Frame', nil, frame)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(frame:GetFrameLevel() + 8)
	gemMetrics = { parent = overlay, size = Pixel.Scale(GEM.size), pad = Pixel.Scale(GEM.pad), inset = Pixel.Scale(GEM.inset), onClick = ToggleGemPicker }
	BuildSidebar()
	for index, toggle in ipairs(TOGGLES) do toggleButtons[index] = ToggleButton(toggle) end
	LayoutToggles()
	TakeSlotButtons()
end

local function RefreshNames()
	local level = UnitLevel('player')
	local _, class = UnitClass('player')
	local className = LOCALIZED_CLASS_NAMES_MALE[class]
	local spec = C_SpecializationInfo.GetSpecialization()
	local specName = spec and select(2, C_SpecializationInfo.GetSpecializationInfo(spec))
	frame.titleText:SetText(UnitPVPName('player') or UnitName('player'))
	frame.levelText:SetText(IsSecret(level) and '' or level)
	frame.specText:SetText(specName and specName .. ' ' .. className or className)
end

local function RefreshAll()
	RefreshSlots()
	RefreshBagItems()
	RefreshHeader()
	RefreshStats()
	RefreshTitles()
	RefreshSets(true)
end

local function ResetSheet()
	local defaults = BUI.ExportImport.FactoryProfile().skinning
	for _, key in ipairs({ 'characterSheet', 'characterFrameTintEnabled', 'characterFrameTint', MARKER_KEY }) do
		local value = defaults[key]
		Skinning()[key] = type(value) == 'table' and CopyTable(value) or value
	end
	ApplyScale()
	ApplyRaceArt()
	ApplyTint()
	LayoutToggles()
	RefreshAll()
	Skin.KitWindow:Repaint()
end

local BuildSettings
do
	local PANEL = { header = 44, row = 48, text = 12, slider = 180, popover = 240 }
	local ORDER = { width = 150, row = 22, gap = 4 }
	local DEFAULT_TINT = { 0.45, 0.45, 0.6, 0.15 }

	local function Option(label, List, key, Apply)
		return {
			label = label,
			get = function() return List()[key] ~= false end,
			set = function(value)
				List()[key] = value
				Apply()
			end,
		}
	end

	local function ReadoutOptions()
		return {
			Option('Item level', Sheet, 'ilvl', RefreshSlots),
			Option('Upgrade track', Sheet, 'track', RefreshSlots),
			Option('Enchants', Sheet, 'enchants', RefreshSlots),
			Option('Gems', Sheet, 'gems', RefreshSlots),
		}
	end

	local function SectionOptions()
		local options = {}
		for index, definition in ipairs(STAT_SECTIONS) do
			local option = Option(definition.title, function() return Sheet().sections end, definition.title, LayoutSections)
			local red, green, blue = unpack(definition.color)
			option.color = function(disc) disc:SetVertexColor(red, green, blue, 1) end
			options[index] = option
		end
		return options
	end

	local function ToggleOptions()
		local options = {}
		for index, toggle in ipairs(TOGGLES) do
			options[index] = Option(toggle.title, function() return Sheet().buttons end, toggle.key, LayoutToggles)
		end
		return options
	end

	local function CountShown(options)
		local count = 0
		for _, option in ipairs(options) do
			if option.get() then count = count + 1 end
		end
		return ('%d of %d shown'):format(count, #options)
	end

	local function Picker(title, options)
		return { icon = 'cog', tooltip = 'Choose ' .. title:lower(), title = title, width = PANEL.popover, options = options }
	end

	local function ResetTool(tooltip, Reset)
		return {
			icon = 'reset', tooltip = tooltip,
			onClick = function()
				Reset()
				Skin.KitWindow:Repaint()
			end,
		}
	end

	local function TintSwatch()
		return {
			kind = 'swatch', opacity = true, tooltip = 'Tint color',
			get = function() return unpack(Skinning().characterFrameTint or DEFAULT_TINT) end,
			set = function(...)
				Skinning().characterFrameTint = { ... }
				ApplyTint()
			end,
		}
	end

	local function TintSwitch()
		return {
			get = function() return Skinning().characterFrameTintEnabled == true end,
			set = function(value)
				Skinning().characterFrameTintEnabled = value
				Skinning().characterFrameTint = Skinning().characterFrameTint or DEFAULT_TINT
				ApplyTint()
			end,
		}
	end

	local function MarkerSwatch()
		return {
			kind = 'swatch', opacity = true, tooltip = 'Marker color',
			get = function() return BUI.UnpackColor(MarkerColor()) end,
			set = function(...)
				Skinning()[MARKER_KEY] = { ... }
				RefreshBagItems()
			end,
		}
	end

	local function ResetMarker()
		Skinning()[MARKER_KEY] = nil
		RefreshBagItems()
	end

	local function ResetScale()
		Sheet().scale = BUI.ExportImport.FactoryProfile().skinning.characterSheet.scale
		ApplyScale()
	end

	-- scaling the sheet while the slider is held drags the slider away from the cursor
	local function ScaleSlider(parent)
		local scale
		scale = Skin.Kit.Slider(parent, PANEL.slider, {
			min = 80, max = 130, step = 1,
			format = function(value) return value .. '%' end,
			get = function() return Sheet().scale end,
			set = function(value)
				Sheet().scale = value
				if not scale.slider:IsDraggingThumb() then ApplyScale() end
			end,
		})
		scale.slider:HookScript('OnMouseUp', ApplyScale)
		return scale
	end

	local function SectionOrder(parent)
		local items = {}
		for index, definition in ipairs(STAT_SECTIONS) do items[index] = { key = definition.title, label = definition.title } end
		orderList = Skin.CreateOrderList(parent, {
			items = items, order = Sheet().sectionOrder, onChange = LayoutSections,
			width = ORDER.width, rowHeight = ORDER.row, gap = ORDER.gap,
		})
		return orderList
	end

	local function AskReset()
		BUILib.Modals.Confirm({
			parent = frame,
			title = 'Reset sheet settings',
			message = 'Scale, readouts, sections, stat on gear, corner buttons, background, tint and the bag marker all go back to their defaults.',
			confirmText = 'Reset', cancelText = 'Cancel',
			onConfirm = ResetSheet,
		})
	end

	local function AddRule(row)
		local rule = row:CreateTexture(nil, 'BACKGROUND')
		rule:SetHeight(Pixel.PixelSize(1))
		rule:SetPoint('TOPLEFT')
		rule:SetPoint('TOPRIGHT')
		Painter.Fill(rule, 'skinBorder')
	end

	function BuildSettings()
		settingsPanel = Skin.CreatePanelWindow('Sheet settings', function() settingsSlide.Close(true) end)
		local _, _, child = Skin.CreateListArea(settingsPanel, PANEL.header, PANEL.row)
		local y = 0

		local function Row(title, note, tools, height)
			local row = CreateFrame('Frame', nil, child)
			SpanTop(row, child, -y)
			row:SetHeight(height or PANEL.row)
			if y > 0 then AddRule(row) end
			local _, subtitle = Skin.Kit.RowTitle(row, title, note, PANEL.text)
			Skin.Kit.Tools(row, tools).Place({})
			y = y + row:GetHeight()
			return subtitle
		end

		local function CountedRow(title, options)
			local subtitle = Row(title, CountShown(options), { Picker(title, options) })
			Skin.Kit.Bind(subtitle, function(label) label:SetText(CountShown(options)) end)
		end

		Row('Scale', 'Size of the sheet', { { build = ScaleSlider }, ResetTool('Reset sheet size', ResetScale) })
		Row('Slot readouts', 'Item level, track, enchants, gems', { Picker('Slot readouts', ReadoutOptions()) })
		CountedRow('Stats sections', SectionOptions())
		Row('Section order', 'Drag to arrange top to bottom', { { build = SectionOrder } }, Pixel.Scale(#STAT_SECTIONS * (ORDER.row + ORDER.gap) - ORDER.gap) + 16)
		Row('Stat on gear', 'Hover a stat to see it on every slot, click to pin it', { Option('Stat on gear', Sheet, 'gearStats', ForgetStatOnGear) })
		CountedRow('Corner buttons', ToggleOptions())
		Row('Race background', 'Art behind your character', { Option('Race background', Sheet, 'raceArt', ApplyRaceArt) })
		Row('Tint', 'Color wash over the sheet', { TintSwatch(), TintSwitch() })
		Row('Bag swap marker', 'Marks better gear in your bags', { MarkerSwatch(), ResetTool('Reset marker color', ResetMarker) })
		Row('Defaults', 'Put every setting above back to its default', { { kind = 'button', text = 'Reset all', style = 'danger', onClick = AskReset } })
		child:SetHeight(y)
	end
end

settingsSlide = BUI.SlidePanel.New({
	skin = 'characterFrame',
	width = 380,
	hiddenX = -380,
	panel = function() return settingsPanel end,
	build = BuildSettings,
	onOpen = function() Skin.KitWindow:Repaint() end,
})

local ListenWhileOpen
do
	-- these come in bursts, once a frame is plenty
	local function Later(Refresh)
		local Queue = BUI.Dispatcher.New(function()
			if IsOpen() then Refresh() end
		end)
		return function()
			if IsOpen() then Queue() end
		end
	end

	local RefreshBagsLater = Later(RefreshBagItems)
	local RefreshHeaderLater = Later(RefreshHeader)
	local RefreshStatsLater = Later(RefreshStats)
	local RefreshModelLater = Later(RefreshModel)
	local RefreshGearLater = Later(function()
		RefreshSlots()
		RefreshHeader()
		RefreshSets()
		RefreshBagsLater()
	end)
	local RefreshTitlesLater = Later(function()
		RefreshTitles()
		RefreshNames()
	end)

	local function OnName()
		if IsOpen() then RefreshNames() end
	end

	local function OnLevel()
		OnName()
		RefreshGearLater()
	end

	local function OnSpec()
		if not IsOpen() then return end
		RefreshNames()
		RefreshStats()
		RefreshHeader()
	end

	local EVENTS = {
		PLAYER_EQUIPMENT_CHANGED = RefreshGearLater,
		PLAYER_AVG_ITEM_LEVEL_UPDATE = RefreshGearLater,
		SOCKET_INFO_UPDATE = RefreshGearLater,
		GET_ITEM_INFO_RECEIVED = Later(RefreshSlots),
		EQUIPMENT_SETS_CHANGED = Later(function() RefreshSets() end),
		EQUIPMENT_SWAP_FINISHED = Later(function() RefreshSets(true) end),
		UPDATE_INVENTORY_DURABILITY = RefreshHeaderLater,
		CHALLENGE_MODE_COMPLETED = RefreshHeaderLater,
		PLAYER_LOOT_SPEC_UPDATED = RefreshHeaderLater,
		COMBAT_RATING_UPDATE = RefreshStatsLater,
		PLAYER_REGEN_ENABLED = RefreshStatsLater,
		TRANSMOGRIFY_SUCCESS = RefreshModelLater,
		BAG_UPDATE_DELAYED = RefreshBagsLater,
	}
	local PLAYER_EVENTS = {
		UNIT_INVENTORY_CHANGED = RefreshGearLater,
		UNIT_STATS = RefreshStatsLater,
		UNIT_NAME_UPDATE = OnName,
		UNIT_LEVEL = OnLevel,
		UNIT_MODEL_CHANGED = RefreshModelLater,
		PLAYER_SPECIALIZATION_CHANGED = OnSpec,
	}

	function ListenWhileOpen()
		for event, OnEvent in pairs(EVENTS) do BUI.Events:Register(event, OPEN_KEY, OnEvent) end
		for event, OnEvent in pairs(PLAYER_EVENTS) do BUI.Events:RegisterUnit(event, 'player', OPEN_KEY, OnEvent) end
	end

	BUI.Events:RegisterUnit('KNOWN_TITLES_UPDATE', 'player', 'Skinning.CharacterFrame', function()
		ReloadTitles()
		RefreshTitlesLater()
	end)
	BUI.Events:Register('EQUIPMENT_SWAP_FINISHED', 'Skinning.CharacterFrame.ChosenSet', function(_, succeeded, setID)
		if succeeded and setID then BUI.db.char.chosenEquipmentSet = setID end
	end)
end

local function ShowSheet()
	if not frame then BuildFrame() end
	BindCloseButton()
	ListenWhileOpen()
	RefreshNames()
	if Skin.PositionMode() ~= 'session' or not wasDragged then PlaceSheet() end
	frame:Show()
	model.facing, model.scale = 0, 1
	RefreshModel()
	RefreshAll()
end

local function HideSheet()
	BUI.Events:UnregisterAll(OPEN_KEY)
	if frame then
		if Skin.PositionMode() == 'reset' then
			PlaceSheet()
			wasDragged = false
		end
		frame:Hide()
		HidePicker()
		ForgetStatOnGear()
	end
	settingsSlide.Close(true)
end

context.Window('CharacterFrame', {
	show = function()
		if HasOtherSheet() then return end
		if not CharacterFrame._buiSuppressActive then Skin.SuppressBlizzardFrame(CharacterFrame) end
		context.Fade(CharacterModelScene)
		context.Fade(CharacterModelScene.ControlFrame)
		C_Timer.After(0, function()
			if CharacterFrame:IsShown() then ShowSheet() end
		end)
	end,
	install = function() CharacterFrame:HookScript('OnHide', context.Guard(HideSheet)) end,
	enable = function()
		if not HasOtherSheet() then ReserveRoom() end
	end,
})

context.OnDisable(function()
	HideSheet()
	Skin.ReleaseWidth(CharacterFrame)
	ReleaseCloseButton()
	Skin.RestoreBlizzardFrame(CharacterFrame)
end)
