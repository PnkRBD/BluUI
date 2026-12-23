local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Widget = BUILib.Widget
local Skin = BUI.Skinning
local Readout = Skin.Readout
local IsSecretValue = BUI.Tools.IsSecretValue
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local PALETTE = Skin.PALETTE
local CARD = { fill = PALETTE.card, edge = PALETTE.edge }

local context = Skin.Define('characterFrame', {
    name = 'Character Frame',
    description = 'Replaces the default character paperdoll with a dark sheet: item level, upgrade track, enchant and gem readouts beside each slot, and a sidebar with stats, titles and equipment sets.',
    icon = 'Interface\\Icons\\INV_Chest_Plate03',
    newLook = true,
})

local function HasConflictingCharSheet()
    return C_AddOns.IsAddOnLoaded('ChonkyCharacterSheet')
end

local FRAME_LEVEL   = 100
local SLOT_SIZE     = 40
local SLOT_GAP      = 6
local LABEL_ZONE_W  = 100
local MODEL_GAP     = 6
local MODEL_HEIGHT  = 384
local MODEL_WIDTH   = 186 + (LABEL_ZONE_W - MODEL_GAP) * 2
local STATS_W       = 264
local STATS_GAP     = 22
local TOP_Y         = -60
local BOTTOM_PAD    = 12
local HEADER = { BAR_H = 48, LEVEL_X = 13, LEVEL_SIZE = 30, NAME_SIZE = 16, SPEC_SIZE = 11, NAME_GAP = 6, SUBTITLE_GAP = 1 }

local LEFT_X  = 22
local MODEL_X = LEFT_X + SLOT_SIZE + MODEL_GAP
local RIGHT_X = MODEL_X + MODEL_WIDTH + MODEL_GAP
local STATS_X = RIGHT_X + SLOT_SIZE + STATS_GAP
local FRAME_WIDTH  = STATS_X + STATS_W + LEFT_X
local FRAME_HEIGHT = -(TOP_Y + 6) + MODEL_HEIGHT + 6 + SLOT_SIZE + BOTTOM_PAD + 4

local ILVL_SIZE     = 11
local TRACK_SIZE    = 10
local ENCHANT_SIZE  = 9
local ROW_SIZE      = 11
local BIG_ILVL_SIZE, BIG_ILVL_DROP = 34, 4
local INFO_SIZE     = 11
local LIST_SIZE     = 10

local ROW_HEIGHT     = 16
local RATING_COL_W   = 30
local COLUMN_GAP     = 3
local HEADER_HEIGHT  = 16
local SECTION_GAP    = 12
local HEADER_ROW_GAP = 4
local LIST_ROW_H     = 24
local LIST_ROW_GAP   = 4
local PANE_GAP       = 8
local HEADLINE_PAD   = 10
local SEARCH_H       = 24
local BUTTON_H       = 24
local TOGGLE_SIZE    = 28

local GEM_SIZE  = 14
local GEM_PAD   = 1
local LABEL_GAP_X    = MODEL_GAP + 5
local GEM_INSET, ENCHANT_NAME_W = 2, LABEL_ZONE_W - LABEL_GAP_X - 8
local LABEL_LINE_Y   = 13

local ART = {
    PIECE_WIDTH = 256, TOP_HEIGHT = 256, BOTTOM_HEIGHT = 128,
    OVERLAY_ALPHA = { BLOODELF = 0.8, NIGHTELF = 0.6, SCOURGE = 0.3, TROLL = 0.6, ORC = 0.6, WORGEN = 0.5, GOBLIN = 0.6 },
    OVERLAY_DEFAULT = 0.7,
    SHADE_ALPHA = 0.55,
}
local MISSING_COLOR = Readout.MISSING_COLOR
local SECTION_COLORS = {
    Attributes = { 0.55, 0.85, 0.55 },
    Secondary  = { 0.45, 0.72, 1 },
    Tertiary   = { 1, 0.72, 0.3 },
    Attack     = { 1, 0.45, 0.4 },
    Defense    = { 0.7, 0.55, 1 },
    PvP        = { 0.95, 0.6, 0.8 },
}

local SLOTS = {
    { id = 'HeadSlot',          col = 'left',   row = 1, enchant = true },
    { id = 'NeckSlot',          col = 'left',   row = 2 },
    { id = 'ShoulderSlot',      col = 'left',   row = 3, enchant = true },
    { id = 'BackSlot',          col = 'left',   row = 4 },
    { id = 'ChestSlot',         col = 'left',   row = 5, enchant = true },
    { id = 'ShirtSlot',         col = 'left',   row = 6, cosmetic = true },
    { id = 'TabardSlot',        col = 'left',   row = 7, cosmetic = true },
    { id = 'WristSlot',         col = 'left',   row = 8 },
    { id = 'HandsSlot',         col = 'right',  row = 1 },
    { id = 'WaistSlot',         col = 'right',  row = 2 },
    { id = 'LegsSlot',          col = 'right',  row = 3, enchant = true },
    { id = 'FeetSlot',          col = 'right',  row = 4, enchant = true },
    { id = 'Finger0Slot',       col = 'right',  row = 5, enchant = true },
    { id = 'Finger1Slot',       col = 'right',  row = 6, enchant = true },
    { id = 'Trinket0Slot',      col = 'right',  row = 7 },
    { id = 'Trinket1Slot',      col = 'right',  row = 8 },
    { id = 'MainHandSlot',      col = 'bottom', row = 1, enchant = true },
    { id = 'SecondaryHandSlot', col = 'bottom', row = 2, enchant = 'weapon' },
}

local EQUIPMENT_SLOT_NAMES = {
    'Head', 'Neck', 'Shoulder', 'Shirt', 'Chest', 'Waist', 'Legs', 'Feet', 'Wrist', 'Hands',
    'Finger 1', 'Finger 2', 'Trinket 1', 'Trinket 2', 'Back', 'Main Hand', 'Off Hand', 'Ranged', 'Tabard',
}

local NO_TITLE = -1
local CONQUEST_CURRENCY, QUESTION_MARK_ICON = 1602, 134400

local frame, model, sidebar, overlay
local slotLabels = {}

local function Sheet()
    return BUI.GetDB().skinning.characterSheet
end

local function SheetScale()
    return Sheet().scale / 100
end
local sections = {}
local orderList

function Skin.GetCharacterFrame()
    return frame
end

local function ReadItemLevel(inventorySlot, link)
    local location = ItemLocation:CreateFromEquipmentSlot(inventorySlot)
    if location:IsValid() and C_Item.DoesItemExist(location) then
        local level = C_Item.GetCurrentItemLevel(location)
        if level and level > 0 then return level end
    end
    return C_Item.GetDetailedItemLevelInfo(link) or 0
end

local function SlotAnchor(info)
    if info.col == 'left' then
        return LEFT_X, TOP_Y - (info.row - 1) * (SLOT_SIZE + SLOT_GAP)
    elseif info.col == 'right' then
        return RIGHT_X, TOP_Y - (info.row - 1) * (SLOT_SIZE + SLOT_GAP)
    end
    local centerX = MODEL_X + math.floor(MODEL_WIDTH / 2)
    local x = centerX - SLOT_SIZE - SLOT_GAP / 2 + (info.row - 1) * (SLOT_SIZE + SLOT_GAP)
    return x, TOP_Y - MODEL_HEIGHT
end

local function SlotSides(info)
    if info.col == 'left' or (info.col == 'bottom' and info.row == 2) then
        return 'RIGHT', 'LEFT'
    end
    return 'LEFT', 'RIGHT'
end

local function PopupSide(info)
    if info.col == 'left' then return 'LEFT', 'RIGHT' end
    if info.col == 'right' then return 'RIGHT', 'LEFT' end
    return SlotSides(info)
end

local CONTEXT_DIM_ALPHA = 0.75

local function HideTexture(texture)
    if not texture or texture._buiHidden then return end
    texture._buiHidden = true
    texture:SetTexture('')
    texture:SetVertexColor(1, 1, 1, 0)
    texture:SetAlpha(0)
    texture:Hide()
    texture.Show = texture.Hide
    texture.SetShown = function(self, shown) if not shown then self:Hide() end end
    texture.SetAtlas = function(self) self:Hide() end
    texture.SetTexture = function(self) self:Hide() end
    texture.SetAlpha = function() end
end

local function HideBlizzardDecorations(button)
    local icon, contextOverlay = button.icon, button.ItemContextOverlay
    if not contextOverlay._buiContext then
        contextOverlay._buiContext = true
        contextOverlay:ClearAllPoints()
        contextOverlay:SetPoint('TOPLEFT', 1, -1)
        contextOverlay:SetPoint('BOTTOMRIGHT', -1, 1)
        contextOverlay:SetColorTexture(0, 0, 0, CONTEXT_DIM_ALPHA)
    end
    for _, region in ipairs({ button:GetRegions() }) do
        if region ~= icon and region ~= contextOverlay and not region._buiOurs and region:GetObjectType() == 'Texture' then
            HideTexture(region)
        end
    end
    for _, child in ipairs({ button:GetChildren() }) do
        if child ~= button.Cooldown then
            child:Hide()
            child.Show = child.Hide
        end
    end
end

local qualityColors = {}

local function QualityColor(quality)
    if not quality or quality <= 1 then return nil end
    local color = qualityColors[quality]
    if not color then
        local red, green, blue = C_Item.GetItemQualityColor(quality)
        color = { red, green, blue }
        qualityColors[quality] = color
    end
    return color
end

local function PaintSlotBorder(button)
    local color = button._buiHighlightColor or button._buiQualityColor or PALETTE.edge
    button:SetBackdropBorderColor(color[1], color[2], color[3], 1)
end

local function PaintSlot(button)
    Skin.PaintPanelBackdrop(button)
    PaintSlotBorder(button)
end

local SlotEnter = function(self)
    self:SetBackdropBorderColor(unpack(Skin.HoverColor()))
end

local function StyleSlotButton(button)
    if button._buiStyled then return end
    button._buiStyled = true

    button.backgroundTextureName = nil
    Mixin(button, BackdropTemplateMixin)

    local existing = {}
    for _, region in ipairs({ button:GetRegions() }) do existing[region] = true end

    Painter.Custom(button, PaintSlot)

    for _, region in ipairs({ button:GetRegions() }) do
        if not existing[region] then region._buiOurs = true end
    end

    HideBlizzardDecorations(button)

    local icon = button.icon
    icon:ClearAllPoints()
    icon:SetPoint('TOPLEFT', 1, -1)
    icon:SetPoint('BOTTOMRIGHT', -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    button:HookScript('OnEnter', SlotEnter)
    button:HookScript('OnLeave', PaintSlotBorder)
end

local BAG = {
    MARKER_KEY = 'characterFrameArrow', MARKER_W = 10, MARKER_H = 24, MARKER_GAP = 2, MARKER_IDLE_ALPHA = 0.85, EMPTY_ALPHA = 0.45,
    LIGHT_MARKER = 0.6, ARROW_LIGHT = { 1, 1, 1, 0.85 }, ARROW_DARK = { 0, 0, 0, 0.6 },
    COLS = 5, CELL = 40, GAP = 4, PAD = 8, POPUP_TOP = 24, POPUP_MAX = 15, POPUP_LINGER = 0.35,
}
BAG.POPUP_W = BAG.PAD * 2 + BAG.COLS * BAG.CELL + (BAG.COLS - 1) * BAG.GAP
function BAG.MarkerColor()
    return BUI.GetDB().skinning[BAG.MARKER_KEY] or Skin.HoverColor()
end
function BAG.ArrowShade(color)
    return (0.299 * color[1] + 0.587 * color[2] + 0.114 * color[3]) > BAG.LIGHT_MARKER and BAG.ARROW_DARK or BAG.ARROW_LIGHT
end
function BAG.RestAlpha(marker)
    marker:SetAlpha(marker.count > 0 and BAG.MARKER_IDLE_ALPHA or BAG.EMPTY_ALPHA)
end

local bagItemsBySlot = {}
local bagPopup
local flyoutScratch = {}

local function ByLevelThenName(left, right)
    if left.level ~= right.level then return left.level > right.level end
    return left.name < right.name
end

local function ScanSlot(slotID, list)
    wipe(flyoutScratch)
    GetInventoryItemsForSlot(slotID, flyoutScratch)
    for location, itemID in pairs(flyoutScratch) do
        local place = EquipmentManager_GetLocationData(location)
        local link = place.isBags and not place.isBank and C_Container.GetContainerItemLink(place.bag, place.slot)
        if link then
            local itemLocation = ItemLocation:CreateFromBagAndSlot(place.bag, place.slot)
            local level = C_Item.DoesItemExist(itemLocation) and C_Item.GetCurrentItemLevel(itemLocation) or 0
            list[#list + 1] = {
                location = location, slotID = slotID, link = link, level = level, corner = level > 0 and tostring(level) or '',
                icon = C_Item.GetItemIconByID(itemID), quality = C_Item.GetItemQualityByID(link) or 1,
                name = link:match('%[(.-)%]') or '?',
            }
        end
    end
    table.sort(list, ByLevelThenName)
end

local function ScanBags()
    for slotName in pairs(slotLabels) do
        local list = bagItemsBySlot[slotName]
        if list then wipe(list) else list = {}; bagItemsBySlot[slotName] = list end
        ScanSlot(GetInventorySlotInfo(slotName), list)
    end
end

local function EquipBagItem(entry)
    if InCombatLockdown() then
        BUI.Print('Gear cannot change during combat.')
        return
    end
    local action = EquipmentManager_EquipItemByLocation(entry.location, entry.slotID)
    if action then EquipmentManager_RunAction(action) end
    if bagPopup then bagPopup:Hide() end
end

local function EnsureBagPopup()
    if bagPopup then return bagPopup end
    bagPopup = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
    bagPopup:SetFrameStrata('DIALOG')
    bagPopup:SetClampedToScreen(true)
    bagPopup:EnableMouse(true)
    bagPopup:SetWidth(Pixel.Scale(BAG.POPUP_W))
    Painter.Custom(bagPopup, Skin.PaintPanelBackdrop)
    bagPopup.title = bagPopup:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(bagPopup.title, LIST_SIZE, BUILib.Font, '')
    bagPopup.title:SetPoint('TOPLEFT', Pixel.Scale(8), Pixel.Scale(-6))
    Painter.Text(bagPopup.title, 'skinLabel')
    bagPopup.rows = {}
    bagPopup.away = 0
    bagPopup:SetScript('OnUpdate', function(self, elapsed)
        if self:IsMouseOver() or self.owner:IsMouseOver() then
            self.away = 0
            return
        end
        self.away = self.away + elapsed
        if self.away > BAG.POPUP_LINGER then self:Hide() end
    end)
    bagPopup:Hide()
    return bagPopup
end

local function BagPopupCell(index)
    local cell = bagPopup.rows[index]
    if cell then return cell end
    cell = CreateFrame('Button', nil, bagPopup, 'BackdropTemplate')
    cell:SetSize(Pixel.Scale(BAG.CELL), Pixel.Scale(BAG.CELL))
    local column = (index - 1) % BAG.COLS
    local rowIndex = math.floor((index - 1) / BAG.COLS)
    cell:SetPoint('TOPLEFT', bagPopup, 'TOPLEFT',
        Pixel.Scale(BAG.PAD + column * (BAG.CELL + BAG.GAP)),
        -Pixel.Scale(BAG.POPUP_TOP + rowIndex * (BAG.CELL + BAG.GAP)))
    Skin.PaintPanelBackdrop(cell)
    cell.icon = cell:CreateTexture(nil, 'ARTWORK')
    cell.icon:SetPoint('TOPLEFT', 1, -1)
    cell.icon:SetPoint('BOTTOMRIGHT', -1, 1)
    cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cell.hover = cell:CreateTexture(nil, 'OVERLAY')
    cell.hover:SetAllPoints()
    cell.hover:SetColorTexture(1, 1, 1, 0.15)
    cell.hover:Hide()
    cell.level = cell:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(cell.level, LIST_SIZE, BUILib.Font, 'OUTLINE')
    cell.level:SetPoint('BOTTOMRIGHT', Pixel.Scale(-3), Pixel.Scale(2))
    cell.level:SetTextColor(1, 1, 1, 1)
    cell:SetScript('OnEnter', function(self)
        self.hover:Show()
        GameTooltip:SetOwner(self, self.tipAnchor)
        GameTooltip:SetHyperlink(self.entry.link)
        GameTooltip:Show()
    end)
    cell:SetScript('OnLeave', function(self) self.hover:Hide(); GameTooltip:Hide() end)
    cell:SetScript('OnClick', function(self) bagPopup.onPick(self.entry, bagPopup.owner) end)
    bagPopup.rows[index] = cell
    return cell
end

local function ShowPickPopup(owner, labels, title, list, onPick)
    local popup = EnsureBagPopup()
    popup.owner, popup.onPick = owner, onPick
    popup.title:SetText(title)
    local side, opposite = PopupSide(labels.info)
    local popupPixels = (popup:GetWidth() + Pixel.Scale(4)) * popup:GetEffectiveScale()
    local buttonScale = labels.button:GetEffectiveScale()
    local buttonLeft, buttonRight = labels.button:GetLeft(), labels.button:GetRight()
    local screenPixels = UIParent:GetWidth() * UIParent:GetEffectiveScale()
    if side == 'LEFT' and buttonLeft * buttonScale < popupPixels then
        side, opposite = 'RIGHT', 'LEFT'
    elseif side == 'RIGHT' and screenPixels - buttonRight * buttonScale < popupPixels then
        side, opposite = 'LEFT', 'RIGHT'
    end
    local tipAnchor = side == 'RIGHT' and 'ANCHOR_RIGHT' or 'ANCHOR_LEFT'
    local count = math.min(#list, BAG.POPUP_MAX)
    for index = 1, count do
        local entry, cell = list[index], BagPopupCell(index)
        cell.entry, cell.tipAnchor = entry, tipAnchor
        cell.icon:SetTexture(entry.icon)
        local red, green, blue = C_Item.GetItemQualityColor(entry.quality)
        cell:SetBackdropBorderColor(red, green, blue, 1)
        cell.level:SetText(entry.corner)
        cell:Show()
    end
    for index = count + 1, #popup.rows do popup.rows[index]:Hide() end
    local rowCount = math.ceil(count / BAG.COLS)
    local gridHeight = rowCount > 0 and (rowCount * BAG.CELL + (rowCount - 1) * BAG.GAP + BAG.PAD) or BAG.PAD
    popup:SetHeight(Pixel.Scale(BAG.POPUP_TOP + gridHeight))
    local sign = side == 'RIGHT' and 1 or -1
    popup:ClearAllPoints()
    popup:SetPoint('TOP' .. opposite, labels.button, 'TOP' .. side, Pixel.Scale(4 * sign), 0)
    popup.away = 0
    popup:Show()
end

local function TogglePickPopup(owner)
    if bagPopup and bagPopup:IsShown() and bagPopup.owner == owner then
        bagPopup:Hide()
        return true
    end
end

local function ToggleBagPopup(labels)
    if TogglePickPopup(labels.bagMarker) then return end
    local list = bagItemsBySlot[labels.info.id]
    if not list or #list == 0 then return end
    ShowPickPopup(labels.bagMarker, labels, ('In bags (%d)'):format(#list), list, EquipBagItem)
end

local GEMS = { EVENTS = { 'SOCKET_INFO_UPDATE', 'SOCKET_INFO_SUCCESS', 'SOCKET_INFO_FAILURE', 'SOCKET_INFO_CLOSE' } }
GEMS.list, GEMS.byItem = {}, {}
GEMS.events = CreateFrame('Frame')

local function ByQualityThenName(left, right)
    if left.quality ~= right.quality then return left.quality > right.quality end
    return left.name < right.name
end

local function ScanGems()
    local list, byItem = GEMS.list, GEMS.byItem
    wipe(list)
    wipe(byItem)
    for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not info.isLocked then
                local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(info.itemID)
                if classID == Enum.ItemClass.Gem and subclassID ~= Enum.ItemGemSubclass.Artifactrelic then
                    local entry = byItem[info.itemID]
                    if entry then
                        entry.count = entry.count + info.stackCount
                    else
                        entry = { bag = bag, slot = slot, link = info.hyperlink, icon = info.iconFileID, quality = info.quality or 1, name = info.itemName, count = info.stackCount }
                        byItem[info.itemID] = entry
                        list[#list + 1] = entry
                    end
                end
            end
        end
    end
    for _, entry in ipairs(list) do entry.corner = entry.count > 1 and tostring(entry.count) or '' end
    table.sort(list, ByQualityThenName)
    return list
end

local function EndSocketing()
    GEMS.events:UnregisterAllEvents()
    GEMS.job = nil
end

local function PlaceGem(job)
    ClearCursor()
    C_Container.PickupContainerItem(job.bag, job.slot)
    C_ItemSocketInfo.ClickSocketButton(job.socket)
    if CursorHasItem() then ClearCursor() end
    if not C_ItemSocketInfo.GetNewSocketLink(job.socket) then
        BUI.Print('That gem does not fit this socket.')
        C_ItemSocketInfo.CloseSocketInfo()
        return
    end
    if C_ItemSocketInfo.GetSocketItemBoundTradeable() then
        StaticPopup_Show('END_BOUND_TRADEABLE', nil, nil, 'gem')
    elseif C_ItemSocketInfo.GetExistingSocketInfo(job.socket) then
        StaticPopup_Show('CONFIRM_ACCEPT_SOCKETS')
    else
        C_ItemSocketInfo.AcceptSockets()
        PlaySound(SOUNDKIT.JEWEL_CRAFTING_FINALIZE)
    end
end

GEMS.events:SetScript('OnEvent', function(_, event)
    local job = GEMS.job
    if event == 'SOCKET_INFO_UPDATE' then
        if job.placed then return end
        job.placed = true
        PlaceGem(job)
    elseif event == 'SOCKET_INFO_CLOSE' then
        EndSocketing()
    else
        C_ItemSocketInfo.CloseSocketInfo()
    end
end)

local function SocketGem(entry, gem)
    if bagPopup then bagPopup:Hide() end
    if InCombatLockdown() then
        BUI.Print('Gems cannot change during combat.')
        return
    end
    GEMS.job = { bag = entry.bag, slot = entry.slot, socket = gem.socket }
    for _, event in ipairs(GEMS.EVENTS) do GEMS.events:RegisterEvent(event) end
    SocketInventoryItem(GetInventorySlotInfo(gem.labels.info.id))
end

local function ToggleGemPopup(gem)
    if TogglePickPopup(gem) then return end
    local list = ScanGems()
    if #list == 0 then
        BUI.Print('No gems in your bags.')
        return
    end
    ShowPickPopup(gem, gem.labels, (gem.link and 'Swap gem (%d in bags)' or 'Gems in bags (%d)'):format(#list), list, SocketGem)
end

local function RefreshBagAlternatives()
    ScanBags()
    local color, empty = BAG.MarkerColor(), Skin.MUTED_COLOR
    local shade, emptyShade = BAG.ArrowShade(color), BAG.ArrowShade(empty)
    for _, labels in pairs(slotLabels) do
        local list = bagItemsBySlot[labels.info.id]
        local marker = labels.bagMarker
        marker.count = list and #list or 0
        local filled = marker.count > 0
        local fill, arrow = filled and color or empty, filled and shade or emptyShade
        marker.bar:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
        marker.arrow:SetVertexColor(arrow[1], arrow[2], arrow[3], arrow[4])
        BAG.RestAlpha(marker)
        marker:Show()
    end
    if bagPopup and bagPopup:IsShown() then bagPopup:Hide() end
end

local function SyncGemDim(labels)
    local alpha = labels.button.ItemContextOverlay:IsShown() and 0.25 or 1
    for _, gem in ipairs(labels.gems) do gem:SetAlpha(alpha) end
end

local Highlight = {
    SCRIM = 0.55, MISSING_SCRIM = 0.8, AMOUNT_SIZE = 11, MISSING_SIZE = 9,
    KEYS = {
        ['Strength']        = { key = 'ITEM_MOD_STRENGTH_SHORT',       short = 'STR' },
        ['Agility']         = { key = 'ITEM_MOD_AGILITY_SHORT',        short = 'AGI' },
        ['Intellect']       = { key = 'ITEM_MOD_INTELLECT_SHORT',      short = 'INT' },
        ['Stamina']         = { key = 'ITEM_MOD_STAMINA_SHORT',        short = 'STAM' },
        ['Critical Strike'] = { key = 'ITEM_MOD_CRIT_RATING_SHORT',    short = 'CRIT' },
        ['Haste']           = { key = 'ITEM_MOD_HASTE_RATING_SHORT',   short = 'HASTE' },
        ['Mastery']         = { key = 'ITEM_MOD_MASTERY_RATING_SHORT', short = 'MASTERY' },
        ['Versatility']     = { key = 'ITEM_MOD_VERSATILITY',          short = 'VERS' },
        ['Leech']           = { key = 'ITEM_MOD_CR_LIFESTEAL_SHORT',   short = 'LEECH' },
        ['Avoidance']       = { key = 'ITEM_MOD_CR_AVOIDANCE_SHORT',   short = 'AVOID' },
        ['Speed']           = { key = 'ITEM_MOD_CR_SPEED_SHORT',       short = 'SPEED' },
    },
}

function Highlight.Key(stat)
    local name = type(stat.name) == 'function' and stat.name() or stat.name
    return Highlight.KEYS[name]
end

function Highlight.Current()
    if not Sheet().gearStats then return nil end
    if Highlight.hover then return Highlight.hover, Highlight.hoverColor end
    return Highlight.pinned, Highlight.pinnedColor
end

function Highlight.PaintSlot(labels, gear, color)
    local badge, button = labels.badge, labels.button
    local slotID = GetInventorySlotInfo(labels.info.id)
    local link = not labels.info.cosmetic and GetInventoryItemLink('player', slotID)
    local amount
    if link then
        if not labels.gear then labels.gear = Readout.GearStats('player', slotID, link) end
        amount = labels.gear[gear.key]
    end
    button._buiHighlightColor = amount and color or nil
    PaintSlotBorder(button)
    if not link then
        badge:Hide()
        return
    end
    badge.scrim:SetColorTexture(0, 0, 0, amount and Highlight.SCRIM or Highlight.MISSING_SCRIM)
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

function Highlight.Clear()
    for _, labels in pairs(slotLabels) do
        labels.badge:Hide()
        if labels.button._buiHighlightColor then
            labels.button._buiHighlightColor = nil
            PaintSlotBorder(labels.button)
        end
    end
end

function Highlight.Reapply()
    local stat, color = Highlight.Current()
    if not stat then
        Highlight.Clear()
        return
    end
    local gear = Highlight.Key(stat)
    for _, labels in pairs(slotLabels) do Highlight.PaintSlot(labels, gear, color) end
end

function Highlight.MarkRow(row)
    if row.stat == Highlight.pinned then
        local color = row.sectionColor
        row.label:SetTextColor(color[1], color[2], color[3], 1)
    else
        row.label:SetTextColor(Painter.Color('skinText'))
    end
end

function Highlight.MarkRows()
    for _, section in ipairs(sections) do
        for index = 1, section.rowCount do Highlight.MarkRow(section.rows[index]) end
    end
end

function Highlight.Hover(row)
    local stat = row and row.stat
    if stat and not Highlight.Key(stat) then stat = nil end
    Highlight.hover, Highlight.hoverColor = stat, stat and row.sectionColor or nil
    Highlight.Reapply()
end

function Highlight.Pin(row)
    local stat = row.stat
    if not Sheet().gearStats or not stat or not Highlight.Key(stat) then return false end
    if Highlight.pinned == stat then
        Highlight.pinned, Highlight.pinnedColor = nil, nil
    else
        Highlight.pinned, Highlight.pinnedColor = stat, row.sectionColor
    end
    Highlight.MarkRows()
    Highlight.Reapply()
    return true
end

function Highlight.Reset()
    Highlight.hover, Highlight.hoverColor, Highlight.pinned, Highlight.pinnedColor = nil, nil, nil, nil
    Highlight.MarkRows()
    Highlight.Clear()
end

local function BuildSlotLabels(button, info)
    local labels = { info = info, button = button, gems = {} }
    local outer, inner = SlotSides(info)
    local sign = outer == 'RIGHT' and 1 or -1

    local markerRoom = info.col == 'bottom' and BAG.MARKER_W + BAG.MARKER_GAP or 0
    local gapX = Pixel.Scale((LABEL_GAP_X + markerRoom) * sign)
    local lineY = Pixel.Scale(LABEL_LINE_Y)

    labels.ilvl = overlay:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(labels.ilvl, ILVL_SIZE, BUILib.Font, '')
    labels.ilvl:SetJustifyH(inner)
    labels.ilvl:SetPoint(inner, button, outer, gapX, lineY)

    labels.track = overlay:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(labels.track, TRACK_SIZE, BUILib.Font, '')
    labels.track:SetJustifyH(inner)
    labels.track:SetPoint(inner, button, outer, gapX, 0)

    labels.enchant = overlay:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(labels.enchant, ENCHANT_SIZE, BUILib.Font, '')
    labels.enchant:SetJustifyH(inner)
    labels.enchant:SetWordWrap(false)
    labels.enchant:SetWidth(Pixel.Scale(ENCHANT_NAME_W))
    labels.enchant:SetPoint(inner, button, outer, gapX, -lineY)

    labels.enchantHover = CreateFrame('Frame', nil, overlay)
    labels.enchantHover:SetSize(Pixel.Scale(ENCHANT_NAME_W), Pixel.Scale(14))
    labels.enchantHover:SetPoint(inner, button, outer, gapX, -lineY)
    labels.enchantHover:EnableMouse(true)
    labels.enchantHover:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        if self.slot and GetInventoryItemLink('player', self.slot) then
            GameTooltip:SetInventoryItem('player', self.slot)
        elseif self.tooltip ~= '' then
            GameTooltip:SetText(self.tooltip, 1, 1, 1, 1, true)
        else
            GameTooltip:Hide()
            return
        end
        GameTooltip:Show()
    end)
    labels.enchantHover:SetScript('OnLeave', function() GameTooltip:Hide() end)
    labels.enchantHover:Hide()

    local popupSide, slotSide = PopupSide(info)
    local popupSign = popupSide == 'RIGHT' and 1 or -1
    local marker = CreateFrame('Button', nil, overlay)
    labels.bagMarker = marker
    marker:SetSize(Pixel.Scale(BAG.MARKER_W), Pixel.Scale(BAG.MARKER_H))
    marker:SetPoint(slotSide, button, popupSide, popupSign * Pixel.Scale(BAG.MARKER_GAP), 0)
    marker:SetFrameLevel(button:GetFrameLevel() + 6)
    marker.bar = marker:CreateTexture(nil, 'ARTWORK')
    marker.bar:SetAllPoints()
    marker.arrow = Skin.TipArrow(marker, true, popupSign * math.pi / 2)
    marker:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, popupSide == 'RIGHT' and 'ANCHOR_RIGHT' or 'ANCHOR_LEFT')
        if self.count > 0 then
            self:SetAlpha(1)
            GameTooltip:SetText(string.format('%d in bags for this slot', self.count), 1, 1, 1)
            GameTooltip:AddLine('Click to pick one to equip.', 0.7, 0.7, 0.7)
        else
            GameTooltip:SetText('Nothing in bags for this slot', 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    marker:SetScript('OnLeave', function(self)
        BAG.RestAlpha(self)
        GameTooltip:Hide()
    end)
    marker:SetScript('OnClick', function() ToggleBagPopup(labels) end)
    marker:Hide()

    local badge = CreateFrame('Frame', nil, overlay)
    labels.badge = badge
    badge:SetPoint('TOPLEFT', button, 'TOPLEFT', 1, -1)
    badge:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', -1, 1)
    badge:SetFrameLevel(overlay:GetFrameLevel() + 2)
    badge.scrim = badge:CreateTexture(nil, 'BACKGROUND')
    badge.scrim:SetAllPoints()
    badge.amount = badge:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(badge.amount, Highlight.AMOUNT_SIZE, BUILib.Font, 'OUTLINE')
    badge.amount:SetPoint('CENTER')
    badge.missing = badge:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(badge.missing, Highlight.MISSING_SIZE, BUILib.Font, 'OUTLINE')
    badge.missing:SetPoint('CENTER')
    badge.missing:SetJustifyH('CENTER')
    badge.missing:SetTextColor(MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3], 1)
    badge:Hide()

    local contextOverlay = button.ItemContextOverlay
    local function Sync() SyncGemDim(labels) end
    hooksecurefunc(contextOverlay, 'Show', Sync)
    hooksecurefunc(contextOverlay, 'Hide', Sync)
    hooksecurefunc(contextOverlay, 'SetShown', Sync)

    return labels
end

local gemMetrics
local plainColor = {}

local function RefreshGems(labels, link)
    Readout.RefreshGems(labels, link, gemMetrics)
    SyncGemDim(labels)
end

local function ShowReadouts(labels)
    local sheet = Sheet()
    labels.ilvl:SetShown(sheet.ilvl)
    labels.track:SetShown(sheet.track)
    labels.enchant:SetShown(sheet.enchants)
    if not sheet.enchants then labels.enchantHover:Hide() end
end

local function RefreshSlot(labels)
    local info, button = labels.info, labels.button
    labels.gear = nil
    local inventorySlot = GetInventorySlotInfo(info.id)
    local link = GetInventoryItemLink('player', inventorySlot)
    local qualityColor = link and QualityColor(C_Item.GetItemQualityByID(link))
    button._buiQualityColor = qualityColor
    PaintSlotBorder(button)
    ShowReadouts(labels)

    if not link or info.cosmetic then
        labels.ilvl:SetText('')
        labels.track:SetText('')
        labels.enchant:SetText('')
        labels.enchantHover:Hide()
        RefreshGems(labels, nil)
        return
    end

    local canEnchant = Readout.CanHaveEnchant(info, link)
    local trackText, trackColor, enchant = Readout.Read('player', inventorySlot, link, canEnchant, labels.track:GetJustifyH() == 'RIGHT')
    local color = trackColor or qualityColor
    if not color then
        color = plainColor
        color[1], color[2], color[3] = Painter.Color('skinText')
    end

    local level = ReadItemLevel(inventorySlot, link)
    labels.ilvl:SetText(level > 0 and tostring(level) or '')
    labels.ilvl:SetTextColor(color[1], color[2], color[3], 0.9)

    labels.track:SetText(trackText or '')
    labels.track:SetTextColor(color[1], color[2], color[3], 0.6)

    local hover = labels.enchantHover
    local sheet = Sheet()
    if enchant ~= '' then
        Readout.PaintEnchant(labels.enchant, hover, enchant)
        hover.slot = inventorySlot
        hover:SetShown(sheet.enchants)
    elseif canEnchant and Readout.AtEnchantLevel('player') then
        Readout.PaintMissingEnchant(labels.enchant, hover)
        hover.slot = nil
        hover:SetShown(sheet.enchants)
    else
        labels.enchant:SetText('')
        hover:Hide()
    end

    RefreshGems(labels, sheet.gems and link or nil)
end

local function PlaceSlotButtons()
    for _, info in ipairs(SLOTS) do
        local button = _G['Character' .. info.id]
        button:SetParent(frame)
        button:ClearAllPoints()
        button:SetSize(SLOT_SIZE, SLOT_SIZE)
        local x, y = SlotAnchor(info)
        button:SetPoint('TOPLEFT', frame, 'TOPLEFT', x, y)
        button:SetFrameStrata(frame:GetFrameStrata())
        button:SetFrameLevel(frame:GetFrameLevel() + 3)
        button:SetAlpha(1)
        button:EnableMouse(true)
        button:Show()
        StyleSlotButton(button)
        slotLabels[info.id] = BuildSlotLabels(button, info)
    end

    C_Timer.After(0, function()
        for _, labels in pairs(slotLabels) do HideBlizzardDecorations(labels.button) end
    end)
end

local function FormatBigNumber(number)
    if number == nil then return '0' end
    if IsSecretValue(number) then return string.format('%s', AbbreviateNumbers(number)) end
    return BreakUpLargeNumbers(number)
end

local STAT_UNAVAILABLE = 'n/a'

local function SecretText(format, value)
    return { format = format, value = value }
end

local function FormatPct(value)
    if value == nil then return '0.00%' end
    if IsSecretValue(value) then return SecretText('%.2f%%', value) end
    return string.format('%.2f%%', value)
end

local function FormatRating(value)
    if value == nil then return '0' end
    if IsSecretValue(value) then return SecretText('%.0f', value) end
    return tostring(math.floor(value + 0.5))
end

local function FormatDecimal(value)
    if value == nil then return '0.00' end
    if IsSecretValue(value) then return SecretText('%.2f', value) end
    return string.format('%.2f', value)
end

local function SetStatText(fontString, text)
    if type(text) ~= 'table' then
        fontString:SetText(text or '')
        return
    end
    if not pcall(fontString.SetFormattedText, fontString, text.format, text.value) then
        fontString:SetText(STAT_UNAVAILABLE)
    end
end

local function DurabilityColor(percent)
    if percent > 50 then return (100 - percent) / 50, 1, 0 end
    return 1, percent / 50, 0
end

local PRIMARY_NAMES = { [1] = 'Strength', [2] = 'Agility', [3] = 'Stamina', [4] = 'Intellect' }

local function PrimaryStatIndex()
    local specIndex = C_SpecializationInfo.GetSpecialization()
    if specIndex then
        local _, _, _, _, _, primary = C_SpecializationInfo.GetSpecializationInfo(specIndex)
        if primary then return primary end
    end
    return 4
end

local function IsBrewmaster()
    return PlayerUtil.GetCurrentSpecID() == 268
end

local function PctStat(name, percentFn, ratingID, tooltip, title)
    if type(tooltip) == 'string' then
        local template = tooltip
        tooltip = function()
            local value = percentFn()
            if value == nil or IsSecretValue(value) then return nil end
            return template:format(value)
        end
    end
    return {
        name = name,
        value = function() return FormatRating(GetCombatRating(ratingID)) end,
        percent = function() return FormatPct(percentFn()) end,
        detail = function()
            local rating = GetCombatRating(ratingID)
            if rating == nil or IsSecretValue(rating) then return nil end
            return FormatRating(rating) .. ' rating'
        end,
        tooltip = tooltip,
        title = title,
        ratingID = ratingID,
    }
end

local function ArmorReduction()
    local armor = select(3, UnitArmor('player'))
    if armor == nil or IsSecretValue(armor) then return nil end
    local reduction = C_PaperDollInfo.GetArmorEffectiveness(armor, UnitLevel('player'))
    if reduction == nil or IsSecretValue(reduction) then return nil end
    return FormatPct(reduction * 100) .. ' physical damage reduced'
end

local Stat = { DETAIL_STEP = 100, TIP_GAP = 6 }

function Stat.MasterySpell()
    local specIndex = C_SpecializationInfo.GetSpecialization()
    local spells = specIndex and C_SpecializationInfo.GetSpecializationMasterySpells(specIndex)
    return spells and spells[1]
end

function Stat.HasMana()
    local mana = UnitPowerMax('player', Enum.PowerType.Mana)
    return not IsSecretValue(mana) and mana > 0
end

function Stat.UsesSpellPower() return PrimaryStatIndex() == 4 end
function Stat.UsesAttackPower() return PrimaryStatIndex() ~= 4 end

local STAT_SECTIONS = {
    {
        title = 'Attributes',
        stats = {
            { name = function() return PRIMARY_NAMES[PrimaryStatIndex()] or 'Primary' end, value = function() return FormatBigNumber((select(2, UnitStat('player', PrimaryStatIndex())))) end },
            { name = 'Stamina', value = function() return FormatBigNumber((select(2, UnitStat('player', 3)))) end },
            { name = 'Health',  value = function() return FormatBigNumber(UnitHealthMax('player')) end },
            { name = 'Mana', shown = Stat.HasMana, value = function() return FormatBigNumber(UnitPowerMax('player', Enum.PowerType.Mana)) end },
        },
    },
    {
        title = 'Secondary',
        stats = {
            PctStat('Critical Strike', GetCritChance, CR_CRIT_MELEE,
                'Your attacks and spells have a %.2f%% chance to critically strike, dealing double damage or healing.'),
            PctStat('Haste', GetHaste, CR_HASTE_MELEE,
                'Your attacks and casts are %.2f%% faster, and resources that scale with haste generate that much quicker.'),
            PctStat('Mastery', GetMasteryEffect, CR_MASTERY,
                function()
                    local masterySpell = Stat.MasterySpell()
                    local description = masterySpell and C_Spell.GetSpellDescription(masterySpell)
                    if description and description ~= '' then return description end
                end,
                function()
                    local masterySpell = Stat.MasterySpell()
                    return masterySpell and C_Spell.GetSpellName(masterySpell)
                end),
            PctStat('Versatility', function() return GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE) end, CR_VERSATILITY_DAMAGE_DONE,
                function()
                    local done = GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE)
                    if done == nil or IsSecretValue(done) then return nil end
                    local taken = GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_TAKEN)
                    if taken == nil or IsSecretValue(taken) then
                        return ('Increases your damage and healing done by %.2f%%.'):format(done)
                    end
                    return ('Increases your damage and healing done by %.2f%%, and reduces damage you take by %.2f%%.'):format(done, taken)
                end),
        },
    },
    {
        title = 'Tertiary',
        stats = {
            PctStat('Leech', GetLifesteal, CR_LIFESTEAL,
                'Heals you for %.2f%% of the damage and healing you deal.'),
            PctStat('Avoidance', GetAvoidance, CR_AVOIDANCE,
                'Reduces the damage you take from area effects by %.2f%%.'),
            PctStat('Speed', GetSpeed, CR_SPEED,
                'Increases your movement speed by %.2f%% above base run speed.'),
        },
    },
    {
        title = 'Attack',
        stats = {
            { name = 'Spell Power', shown = Stat.UsesSpellPower, value = function() return FormatBigNumber(GetSpellBonusDamage(7)) end },
            { name = 'Attack Power', shown = Stat.UsesAttackPower, value = function()
                local base, positive, negative = UnitAttackPower('player')
                if IsSecretValue(base) or IsSecretValue(positive) or IsSecretValue(negative) then return FormatBigNumber(base) end
                return FormatBigNumber((base or 0) + (positive or 0) + (negative or 0))
            end },
            { name = 'Attack Speed', value = function() return FormatDecimal((UnitAttackSpeed('player'))) end },
        },
    },
    {
        title = 'Defense',
        stats = {
            { name = 'Armor', value = function() return FormatBigNumber((select(3, UnitArmor('player')))) end, detail = ArmorReduction },
            { name = 'Dodge', value = function() return FormatPct(GetDodgeChance()) end },
            { name = 'Parry', value = function() return FormatPct(GetParryChance()) end },
            { name = 'Block', value = function() return FormatPct(GetBlockChance()) end },
            { name = 'Stagger', shown = IsBrewmaster, value = function() return FormatPct(C_PaperDollInfo.GetStaggerPercentage('player')) end },
        },
    },
    {
        title = 'PvP',
        stats = {
            { name = 'Honor Level', value = function() return tostring(UnitHonorLevel('player')) end },
            { name = 'Honor', value = function()
                return FormatBigNumber(UnitHonor('player')) .. '/' .. FormatBigNumber(UnitHonorMax('player'))
            end },
            { name = 'Conquest', value = function()
                local info = C_CurrencyInfo.GetCurrencyInfo(CONQUEST_CURRENCY)
                return FormatBigNumber(info and info.quantity or 0)
            end },
        },
    },
}

function Stat.Anchor(row)
    GameTooltip:SetOwner(row, 'ANCHOR_NONE')
    GameTooltip:SetPoint('TOPLEFT', Stat.TipHost(), 'TOPRIGHT', Pixel.Scale(Stat.TIP_GAP), 0)
end

function Stat.Fit()
    local right = GameTooltip:GetRight()
    if not right or right * GameTooltip:GetEffectiveScale() <= UIParent:GetRight() * UIParent:GetEffectiveScale() then return end
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint('TOPRIGHT', frame, 'TOPLEFT', -Pixel.Scale(Stat.TIP_GAP), 0)
end

function Stat.Tooltip(self)
    local stat = self.stat
    if not stat then return end
    local detail = stat.detail and stat.detail()
    local blurb = stat.tooltip
    if type(blurb) == 'function' then blurb = blurb() end
    local dr = stat.ratingID and BUI.TrueStats.Get(stat.ratingID)
    local gear = Sheet().gearStats and Highlight.Key(stat)
    if not detail and not blurb and not dr and not gear then return end
    local heading = stat.title
    if type(heading) == 'function' then heading = heading() end
    local red, green, blue = unpack(self.sectionColor)
    Stat.Anchor(self)
    GameTooltip:SetText(heading or self.label:GetText(), red, green, blue)
    if detail then GameTooltip:AddLine(detail, red, green, blue) end
    if blurb then
        local highlighted = blurb:gsub('(%d+%.?%d*%%)', '|cff' .. BUI.Hex(red, green, blue) .. '%1|r')
        GameTooltip:AddLine(highlighted, 0.8, 0.8, 0.8, true)
    end
    if dr then
        red, green, blue = BUI.TrueStats.PenaltyColor(dr.penalty)
        GameTooltip:AddLine(' ')
        GameTooltip:AddDoubleLine('Effective rating', FormatRating(dr.effective), 0.8, 0.8, 0.8, red, green, blue)
        GameTooltip:AddDoubleLine('Lost to diminishing returns',
            FormatRating(dr.wasted) .. '  ' .. math.floor(dr.penalty * 100 + 0.5) .. '%', 0.8, 0.8, 0.8, red, green, blue)
        if dr.toNext > 0 and dr.nextPenalty < 1 then
            local nextRed, nextGreen, nextBlue = BUI.TrueStats.PenaltyColor(dr.nextPenalty)
            GameTooltip:AddDoubleLine('Until ' .. math.floor(dr.nextPenalty * 100 + 0.5) .. '% penalty',
                FormatRating(dr.toNext), 0.8, 0.8, 0.8, nextRed, nextGreen, nextBlue)
        end
        if self.detailed then
            GameTooltip:AddLine(' ')
            local step = BUI.TrueStats.GainFrom(stat.ratingID, Stat.DETAIL_STEP)
            if step then
                GameTooltip:AddDoubleLine('+' .. Stat.DETAIL_STEP .. ' rating gives', FormatPct(step), 0.6, 0.6, 0.6, red, green, blue)
            end
            local toWhole = BUI.TrueStats.CostOfNext(stat.ratingID, 1)
            if toWhole and toWhole > 0 then
                GameTooltip:AddDoubleLine('Next +1% costs', FormatRating(toWhole) .. ' rating', 0.6, 0.6, 0.6, 0.9, 0.9, 0.95)
            end
            if BUI.TrueStats.IsDamageRating(stat.ratingID) then
                local costs = BUI.TrueStats.DamageCosts()
                if costs then
                    GameTooltip:AddDoubleLine('Rating per +1%', costs, 0.6, 0.6, 0.6, 0.9, 0.9, 0.95)
                end
            elseif stat.ratingID == CR_MASTERY then
                GameTooltip:AddLine('Mastery damage per point is spec specific, so it will not line up with the others.', 0.55, 0.55, 0.6, true)
            end
        else
            GameTooltip:AddLine('Hold Ctrl for details', 0.45, 0.45, 0.5)
        end
    end
    if gear then
        GameTooltip:AddLine(Highlight.pinned == stat and 'Click to unpin it from your gear' or 'Click to pin it on your gear', 0.45, 0.45, 0.5)
    end
    GameTooltip:Show()
    Stat.Fit()
end

Stat.Watch = function(self)
    local held = IsControlKeyDown() == true
    if held ~= self.detailed then
        self.detailed = held
        Stat.Tooltip(self)
    end
end

Stat.Enter = function(self)
    self.detailed = IsControlKeyDown() == true
    Stat.Tooltip(self)
    if self.stat and self.stat.ratingID then self:SetScript('OnUpdate', Stat.Watch) end
    Highlight.Hover(self)
end

Stat.Leave = function(self)
    self:SetScript('OnUpdate', nil)
    GameTooltip:Hide()
    Highlight.Hover(nil)
end

Stat.Click = function(self, mouseButton)
    if mouseButton ~= 'LeftButton' or not Highlight.Pin(self) then return end
    Stat.Tooltip(self)
end

local function CreateStatRow(parent)
    local row = CreateFrame('Frame', nil, parent)
    row:SetHeight(Pixel.Scale(ROW_HEIGHT))
    row:EnableMouse(true)

    row.label = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(row.label, ROW_SIZE, BUILib.Font, '')
    row.label:SetPoint('LEFT', 0, 0)
    Painter.Text(row.label, 'skinText')

    row.value = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(row.value, ROW_SIZE, BUILib.Font, '')
    row.value:SetPoint('RIGHT', 0, 0)
    row.value:SetJustifyH('RIGHT')

    row.separator = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(row.separator, ROW_SIZE, BUILib.Font, '')
    row.separator:SetPoint('RIGHT', row, 'RIGHT', -Pixel.Scale(RATING_COL_W), 0)
    row.separator:SetText('|')
    Painter.Text(row.separator, 'skinLabel')
    row.separator:Hide()

    row.percent = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(row.percent, ROW_SIZE, BUILib.Font, '')
    row.percent:SetPoint('RIGHT', row.separator, 'LEFT', -Pixel.Scale(COLUMN_GAP), 0)
    row.percent:SetJustifyH('RIGHT')

    row:SetScript('OnEnter', Stat.Enter)
    row:SetScript('OnLeave', Stat.Leave)
    row:SetScript('OnMouseUp', Stat.Click)
    return row
end

local LayoutSections

local function BuildSection(parent, definition)
    local section = {
        definition = definition,
        container = CreateFrame('Frame', nil, parent),
        rows = {},
        rowCount = 0,
        collapsed = false,
    }
    local color = SECTION_COLORS[definition.title]
    section.header = Skin.CreateListHeader(section.container, HEADER_HEIGHT)
    section.header:SetTitle(definition.title)
    Painter.Custom(section.header.text, function(text) text:SetTextColor(color[1], color[2], color[3], 1) end)
    section.header:SetPoint('TOPLEFT')
    section.header:SetPoint('TOPRIGHT')
    section.header:EnableMouse(true)
    section.header:SetScript('OnMouseUp', function()
        section.collapsed = not section.collapsed
        LayoutSections()
    end)
    return section
end

local function FillSection(section)
    local color = SECTION_COLORS[section.definition.title]
    local count = 0
    for _, stat in ipairs(section.definition.stats) do
        if not stat.shown or stat.shown() then
            count = count + 1
            local row = section.rows[count]
            if not row then
                row = CreateStatRow(section.container)
                section.rows[count] = row
            end
            row.stat = stat
            row.label:SetText(type(stat.name) == 'function' and stat.name() or stat.name)
            row.sectionColor = color
            row.value:SetTextColor(color[1], color[2], color[3], 1)
            row.percent:SetTextColor(color[1], color[2], color[3], 1)
            Highlight.MarkRow(row)
        end
    end
    for index = count + 1, #section.rows do section.rows[index]:Hide() end
    section.rowCount = count
end

LayoutSections = function()
    if not sidebar then return end
    local scrollChild = sidebar.statsScroll.child
    local sheet = Sheet()
    local shownSections, order = sheet.sections, sheet.sectionOrder
    local rank = {}
    for index, title in ipairs(order) do rank[title] = index end
    table.sort(sections, function(left, right) return (rank[left.definition.title] or 99) < (rank[right.definition.title] or 99) end)
    if orderList and orderList.order ~= order then orderList:SetOrder(order) end
    local offsetY = 0
    for _, section in ipairs(sections) do
        local visible = shownSections[section.definition.title] ~= false
        section.container:SetShown(visible)
        if visible then
            local height = HEADER_HEIGHT
            if not section.collapsed then
                local rowY = -(HEADER_HEIGHT + HEADER_ROW_GAP)
                for index = 1, section.rowCount do
                    local row = section.rows[index]
                    row:ClearAllPoints()
                    row:SetPoint('TOPLEFT', section.container, 'TOPLEFT', 0, Pixel.Scale(rowY))
                    row:SetPoint('TOPRIGHT', section.container, 'TOPRIGHT', 0, Pixel.Scale(rowY))
                    row:Show()
                    rowY = rowY - ROW_HEIGHT
                end
                height = HEADER_HEIGHT + HEADER_ROW_GAP + section.rowCount * ROW_HEIGHT
            else
                for index = 1, section.rowCount do section.rows[index]:Hide() end
            end
            section.container:ClearAllPoints()
            section.container:SetPoint('TOPLEFT', scrollChild, 'TOPLEFT', 0, Pixel.Scale(offsetY))
            section.container:SetPoint('TOPRIGHT', scrollChild, 'TOPRIGHT', 0, Pixel.Scale(offsetY))
            section.container:SetHeight(Pixel.Scale(height))
            section.header.text:SetAlpha(section.collapsed and 0.6 or 1)
            offsetY = offsetY - height - SECTION_GAP
        end
    end
    scrollChild:SetHeight(Pixel.Scale(-offsetY + 4))
end

local function CreateListRow(parent)
    local row = CreateFrame('Button', nil, parent)
    row:SetHeight(Pixel.Scale(LIST_ROW_H))
    Skin.CardRow(row)
    row.text = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(row.text, LIST_SIZE, BUILib.Font, '')
    row.text:SetPoint('LEFT', Pixel.Scale(8), 0)
    row.text:SetPoint('RIGHT', Pixel.Scale(-8), 0)
    row.text:SetJustifyH('LEFT')
    row.text:SetWordWrap(false)
    Painter.Text(row.text, 'skinText')
    return row
end

local function PlaceListRow(row, parent, index, height)
    local offsetY = -Pixel.Scale((index - 1) * (height + LIST_ROW_GAP))
    row:ClearAllPoints()
    row:SetPoint('TOPLEFT', parent, 'TOPLEFT', 0, offsetY)
    row:SetPoint('TOPRIGHT', parent, 'TOPRIGHT', 0, offsetY)
    row:Show()
end

local function CreateScrollList(parent, topOffset)
    local area = CreateFrame('Frame', nil, parent)
    area:SetPoint('TOPLEFT', parent, 'TOPLEFT', 0, Pixel.Scale(-topOffset))
    area:SetPoint('BOTTOMRIGHT')
    local scroll, child = Skin.CreateScrollArea(area, LIST_ROW_H, 0)
    scroll.child = child
    return area, scroll
end

local function PaneTop()
    return Skin.DropdownHeight() + PANE_GAP
end

local RefreshTitles, RefreshSets

local function ShowPane(key)
    for paneKey, pane in pairs(sidebar.panes) do pane:SetShown(paneKey == key) end
    for _, tab in ipairs(sidebar.tabs) do Skin.SetSegmentSelected(tab, tab.key == key) end
    if key == 'titles' then RefreshTitles() elseif key == 'sets' then RefreshSets(true) end
end


local Titles = { entries = {}, dirty = true }

function Titles.ByKey(left, right)
    if left.index == NO_TITLE then return true end
    if right.index == NO_TITLE then return false end
    return left.key < right.key
end

function Titles.Collect()
    local entries = Titles.entries
    Titles.dirty = false
    wipe(entries)
    entries[1] = { index = NO_TITLE, label = 'No Title', key = 'no title' }
    for titleIndex = 1, GetNumTitles() do
        local name = IsTitleKnown(titleIndex) and GetTitleName(titleIndex)
        if name then
            local label = name:gsub('%%s', ''):gsub('^%s+', ''):gsub('%s+$', '')
            entries[#entries + 1] = { index = titleIndex, label = label, key = label:lower() }
        end
    end
    table.sort(entries, Titles.ByKey)
end

Titles.Pick = function(self)
    SetCurrentTitle(self.titleIndex)
    for _, other in ipairs(sidebar.panes.titles.rows) do Skin.SetActiveEdge(other, other.titleIndex == self.titleIndex) end
end

local function BuildTitlesPane(parent)
    local pane = CreateFrame('Frame', nil, parent)
    pane:SetAllPoints()
    pane:Hide()

    local top = PaneTop()
    local search = Skin.CreateSearchBox(pane, STATS_W, function() RefreshTitles() end)
    search:SetPoint('TOPLEFT', pane, 'TOPLEFT', 0, Pixel.Scale(-top))
    search:SetPoint('TOPRIGHT', pane, 'TOPRIGHT', 0, Pixel.Scale(-top))
    search.hint:SetText('Search titles')
    search.editBox:SetMaxLetters(24)
    pane.search = search.editBox

    pane.area, pane.scroll = CreateScrollList(pane, top + SEARCH_H + PANE_GAP)
    pane.rows = {}
    return pane
end

RefreshTitles = function()
    local pane = sidebar and sidebar.panes.titles
    if not pane or not pane:IsShown() then return end
    if Titles.dirty then Titles.Collect() end

    local filter = pane.search:GetText():lower()
    local current = GetCurrentTitle()
    if current <= 0 then current = NO_TITLE end

    local child = pane.scroll.child
    local visible = 0
    for _, entry in ipairs(Titles.entries) do
        if filter == '' or entry.key:find(filter, 1, true) then
            visible = visible + 1
            local row = pane.rows[visible]
            if not row then
                row = CreateListRow(child)
                row:SetScript('OnClick', Titles.Pick)
                pane.rows[visible] = row
            end
            row.titleIndex = entry.index
            row.text:SetText(entry.label)
            Skin.SetActiveEdge(row, entry.index == current)
            PlaceListRow(row, child, visible, LIST_ROW_H)
        end
    end
    for index = visible + 1, #pane.rows do pane.rows[index]:Hide() end
    child:SetHeight(Pixel.Scale(math.max(1, visible * (LIST_ROW_H + LIST_ROW_GAP))))
end


local selectedSetID, equippedSetID

local function MissingSetItems(setID)
    local items = C_EquipmentSet.GetItemIDs(setID)
    local missing = {}
    if not items then return missing end
    for slot, itemID in pairs(items) do
        if itemID and itemID > 0 and GetInventoryItemID('player', slot) ~= itemID then
            if C_Item.GetItemCount(itemID, true, true) == 0 then
                local name = C_Item.GetItemInfo(itemID) or ('item ' .. itemID)
                missing[#missing + 1] = (EQUIPMENT_SLOT_NAMES[slot] or 'Slot') .. ': ' .. name
            end
        end
    end
    return missing
end

local function InCombatNotice()
    if not InCombatLockdown() then return false end
    BUI.Print('Equipment sets cannot change during combat.')
    return true
end

local function NameDialog(text, button, apply)
    local dialog = {
        text = text, button1 = button, button2 = 'Cancel',
        hasEditBox = true, editBoxWidth = 200,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        EditBoxOnEscapePressed = function(editBox) editBox:GetParent():Hide() end,
    }
    function dialog.OnAccept(popup)
        local name = popup.EditBox:GetText():gsub('^%s+', ''):gsub('%s+$', '')
        if name ~= '' and not InCombatLockdown() then apply(name, popup.data) end
    end
    function dialog.EditBoxOnEnterPressed(editBox)
        local popup = editBox:GetParent()
        dialog.OnAccept(popup)
        popup:Hide()
    end
    return dialog
end

StaticPopupDialogs['BUI_NEW_EQUIPMENT_SET'] = NameDialog('Name for the new equipment set:', 'Create', function(name)
    C_EquipmentSet.CreateEquipmentSet(name, QUESTION_MARK_ICON)
end)

StaticPopupDialogs['BUI_RENAME_EQUIPMENT_SET'] = NameDialog('Rename %s to:', 'Rename', function(name, setID)
    C_EquipmentSet.ModifyEquipmentSet(setID, name)
end)

StaticPopupDialogs['BUI_DELETE_EQUIPMENT_SET'] = {
    text = 'Delete the equipment set %s?',
    button1 = 'Delete', button2 = 'Cancel',
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnAccept = function(dialog)
        if InCombatLockdown() then return end
        C_EquipmentSet.DeleteEquipmentSet(dialog.data)
    end,
}

local function EquipSet(setID)
    if not setID or InCombatNotice() then return end
    EquipmentManager_EquipSet(setID)
end

local function EditSetIcon(setID, setName)
    if InCombatNotice() then return end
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
    popup.origName = setName
    popup:Show()
end

local function ShowSetMenu(row)
    local setID, setName = row.setID, row.setName
    local assigned = C_EquipmentSet.GetEquipmentSetAssignedSpec(setID)
    local items = {
        { title = true, text = setName },
        { text = 'Equip', callback = function() EquipSet(setID) end },
        { separator = true },
        { title = true, text = 'Assign to spec' },
    }
    for specIndex = 1, GetNumSpecializations() do
        local _, specName = C_SpecializationInfo.GetSpecializationInfo(specIndex)
        items[#items + 1] = {
            text = specName,
            checked = assigned == specIndex,
            callback = function()
                if InCombatNotice() then return end
                C_EquipmentSet.AssignSpecToEquipmentSet(setID, specIndex)
                RefreshSets()
            end,
        }
    end
    items[#items + 1] = {
        text = 'No spec',
        checked = not assigned,
        callback = function()
            if InCombatNotice() then return end
            C_EquipmentSet.UnassignEquipmentSetSpec(setID)
            RefreshSets()
        end,
    }
    items[#items + 1] = { separator = true }
    items[#items + 1] = {
        text = 'Rename',
        callback = function()
            if InCombatNotice() then return end
            local dialog = StaticPopup_Show('BUI_RENAME_EQUIPMENT_SET', setName)
            if dialog then dialog.data = setID end
        end,
    }
    items[#items + 1] = {
        text = 'Change Icon',
        callback = function() EditSetIcon(setID, setName) end,
    }
    items[#items + 1] = {
        text = 'Delete',
        callback = function()
            if InCombatNotice() then return end
            local dialog = StaticPopup_Show('BUI_DELETE_EQUIPMENT_SET', setName)
            if dialog then dialog.data = setID end
        end,
    }
    Skin.ContextMenu(items, { atCursor = true, width = 200 })
end


local SET = {
    ROW_H = 36, ROW_ICON = 28,
    GRID_COLS = 9, GRID_ICON = 24, GRID_GAP = 3, GRID_PAD = 4, BLOCK_GAP = 8,
    GRID_ORDER = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17 },
}
function SET.CreateCell(parent)
    local cell = CreateFrame('Button', nil, parent, 'BackdropTemplate')
    cell:SetSize(Pixel.Scale(SET.GRID_ICON), Pixel.Scale(SET.GRID_ICON))
    Skin.PaintPanelBackdrop(cell)
    cell.icon = cell:CreateTexture(nil, 'ARTWORK')
    cell.icon:SetPoint('TOPLEFT', 1, -1)
    cell.icon:SetPoint('BOTTOMRIGHT', -1, 1)
    cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cell:SetScript('OnEnter', function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
        GameTooltip:SetItemByID(self.itemID)
        if self.missing then GameTooltip:AddLine('Not in your bags', 1, 0.4, 0.4) end
        GameTooltip:Show()
    end)
    cell:SetScript('OnLeave', function() GameTooltip:Hide() end)
    return cell
end

function SET.CreateRow(pane)
    local row = CreateListRow(pane.scroll.child)
    row:SetHeight(Pixel.Scale(SET.ROW_H))

    row.iconFrame = CreateFrame('Frame', nil, row, 'BackdropTemplate')
    row.iconFrame:SetSize(Pixel.Scale(SET.ROW_ICON), Pixel.Scale(SET.ROW_ICON))
    row.iconFrame:SetPoint('LEFT', Pixel.Scale(4), 0)
    Painter.Custom(row.iconFrame, Skin.PaintPanelBackdrop)
    row.icon = row.iconFrame:CreateTexture(nil, 'ARTWORK')
    row.icon:SetPoint('TOPLEFT', 1, -1)
    row.icon:SetPoint('BOTTOMRIGHT', -1, 1)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    row.marker = row:CreateTexture(nil, 'ARTWORK')
    row.marker:SetSize(Pixel.Scale(14), Pixel.Scale(14))
    row.marker:SetPoint('RIGHT', Pixel.Scale(-8), 0)
    Widget.SetGlyph(row.marker, BUILib.GetLibMedia('check'))
    Painter.Tint(row.marker, 'positive')

    row.text:ClearAllPoints()
    row.text:SetPoint('TOPLEFT', row.iconFrame, 'TOPRIGHT', Pixel.Scale(8), Pixel.Scale(-1))
    row.text:SetPoint('RIGHT', row.marker, 'LEFT', Pixel.Scale(-6), 0)
    Pixel.ApplyFont(row.text, LIST_SIZE + 1, BUILib.Font, '')

    row.status = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(row.status, LIST_SIZE - 1, BUILib.Font, '')
    row.status:SetPoint('TOPLEFT', row.text, 'BOTTOMLEFT', 0, Pixel.Scale(-2))
    row.status:SetPoint('RIGHT', row.marker, 'LEFT', Pixel.Scale(-6), 0)
    row.status:SetJustifyH('LEFT')
    row.status:SetWordWrap(false)
    Painter.Text(row.status, 'skinLabel')

    row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    row:SetScript('OnClick', function(self, mouseButton)
        selectedSetID = self.setID
        RefreshSets()
        if mouseButton == 'RightButton' then ShowSetMenu(self) end
    end)
    row:SetScript('OnDoubleClick', function(self) EquipSet(self.setID) end)
    row:HookScript('OnEnter', function(self)
        local missing = MissingSetItems(self.setID)
        GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
        GameTooltip:SetText(self.setName, 1, 1, 1)
        if #missing == 0 then
            GameTooltip:AddLine('All items available', 0.5, 0.9, 0.5)
        else
            GameTooltip:AddLine('Missing:', 1, 0.4, 0.4)
            for _, line in ipairs(missing) do GameTooltip:AddLine(line, 0.8, 0.8, 0.8) end
        end
        GameTooltip:AddLine(' ')
        GameTooltip:AddLine('Double-click to equip, right-click for spec binding.', 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    row:HookScript('OnLeave', GameTooltip_Hide)
    return row
end

local function SheetButton(parent, width, label, tooltip, onClick)
    local button = Skin.SmallButton(parent, width, BUTTON_H, label)
    button:SetScript('OnClick', onClick)
    button:HookScript('OnEnter', function(self)
        Widget.ShowTip(self, tooltip, { anchor = 'TOP' })
    end)
    button:HookScript('OnLeave', function() Widget.HideTip() end)
    return button
end

local function BuildSetsPane(parent)
    local pane = CreateFrame('Frame', nil, parent)
    pane:SetAllPoints()
    pane:Hide()

    local buttonWidth = math.floor((STATS_W - SET.BLOCK_GAP * 2) / 3)
    pane.equipButton = SheetButton(pane, buttonWidth, 'Equip', 'Equip the selected set', function() EquipSet(selectedSetID) end)
    pane.equipButton:SetPoint('BOTTOMLEFT')
    pane.saveButton = SheetButton(pane, buttonWidth, 'Save', 'Overwrite the selected set with what you are wearing', function()
        if not selectedSetID or InCombatNotice() then return end
        C_EquipmentSet.SaveEquipmentSet(selectedSetID)
        BUI.Print('Equipment set updated with your current gear.')
        RefreshSets()
    end)
    pane.saveButton:SetPoint('BOTTOM')
    pane.newButton = SheetButton(pane, buttonWidth, 'New', 'Save what you are wearing as a new set', function()
        if InCombatNotice() then return end
        StaticPopup_Show('BUI_NEW_EQUIPMENT_SET')
    end)
    pane.newButton:SetPoint('BOTTOMRIGHT')

    local gridRows = math.ceil(#SET.GRID_ORDER / SET.GRID_COLS)
    local gridHeight = gridRows * SET.GRID_ICON + (gridRows - 1) * SET.GRID_GAP + SET.GRID_PAD * 2
    local gridWidth = SET.GRID_COLS * SET.GRID_ICON + (SET.GRID_COLS - 1) * SET.GRID_GAP
    pane.grid = CreateFrame('Frame', nil, pane)
    pane.grid:SetHeight(Pixel.Scale(gridHeight))
    pane.grid:SetPoint('BOTTOMLEFT', pane.equipButton, 'TOPLEFT', 0, Pixel.Scale(SET.BLOCK_GAP))
    pane.grid:SetPoint('BOTTOMRIGHT', pane.newButton, 'TOPRIGHT', 0, Pixel.Scale(SET.BLOCK_GAP))
    BUILib.Skin.Shell(pane.grid, CARD)
    pane.cells = {}
    local startX = math.floor((STATS_W - gridWidth) / 2)
    for index in ipairs(SET.GRID_ORDER) do
        local column = (index - 1) % SET.GRID_COLS
        local rowIndex = math.floor((index - 1) / SET.GRID_COLS)
        local cell = SET.CreateCell(pane.grid)
        cell:SetPoint('TOPLEFT', pane.grid, 'TOPLEFT',
            Pixel.Scale(startX + column * (SET.GRID_ICON + SET.GRID_GAP)),
            Pixel.Scale(-(SET.GRID_PAD + rowIndex * (SET.GRID_ICON + SET.GRID_GAP))))
        pane.cells[index] = cell
    end

    pane.area, pane.scroll = CreateScrollList(pane, PaneTop())
    pane.area:SetPoint('BOTTOMRIGHT', pane.grid, 'TOPRIGHT', 0, Pixel.Scale(SET.BLOCK_GAP))
    pane.rows = {}
    pane.empty = pane:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(pane.empty, LIST_SIZE, BUILib.Font, '')
    pane.empty:SetPoint('TOP', pane.area, 'TOP', 0, Pixel.Scale(-12))
    Painter.Text(pane.empty, 'skinLabel')
    pane.empty:SetText('No equipment sets yet.')
    pane.empty:Hide()
    return pane
end

function SET.RefreshGrid(pane)
    local items = selectedSetID and C_EquipmentSet.GetItemIDs(selectedSetID)
    pane.grid:SetShown(items ~= nil)
    local edge = PALETTE.edge
    for index, slot in ipairs(SET.GRID_ORDER) do
        local cell = pane.cells[index]
        local itemID = items and items[slot]
        local border = edge
        if itemID and itemID > 0 then
            cell.itemID = itemID
            cell.icon:SetTexture(C_Item.GetItemIconByID(itemID) or QUESTION_MARK_ICON)
            local equipped = GetInventoryItemID('player', slot) == itemID
            local inBags = equipped or C_Item.GetItemCount(itemID, true, true) > 0
            cell.missing = not inBags
            cell.icon:SetDesaturated(not inBags)
            cell.icon:SetAlpha(inBags and 1 or 0.55)
            if not inBags then border = MISSING_COLOR end
            cell:Show()
        else
            cell.itemID = nil
            cell.missing = nil
            cell.icon:SetTexture(nil)
            cell:SetShown(items ~= nil)
        end
        cell:SetBackdropBorderColor(border[1], border[2], border[3], 1)
    end
end

RefreshSets = function(followEquipped)
    local pane = sidebar and sidebar.panes.sets
    if not pane or not pane:IsShown() then return end

    local child = pane.scroll.child
    local equippedHex = BUI.Hex(Painter.Color('positive'))
    local missingHex = BUI.Hex(MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3])
    local count = 0
    local chosenSetID = BUI.db.char.chosenEquipmentSet
    local anyEquipped, selectedStillExists
    for _, setID in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do
        local name, iconFileID, _, isEquipped, numItems, numEquipped, _, numLost = C_EquipmentSet.GetEquipmentSetInfo(setID)
        if name and name ~= '' then
            count = count + 1
            if isEquipped and not chosenSetID then
                chosenSetID = setID
                BUI.db.char.chosenEquipmentSet = setID
            end
            local equipped = isEquipped or setID == chosenSetID
            if setID == chosenSetID then
                anyEquipped = setID
            elseif isEquipped and not anyEquipped then
                anyEquipped = setID
            end
            if setID == selectedSetID then selectedStillExists = true end
            local row = pane.rows[count] or SET.CreateRow(pane)
            pane.rows[count] = row
            row.setID, row.setName = setID, name
            row.text:SetText(name)
            row.icon:SetTexture(iconFileID)
            local assignedSpec = C_EquipmentSet.GetEquipmentSetAssignedSpec(setID)
            local specName = assignedSpec and select(2, C_SpecializationInfo.GetSpecializationInfo(assignedSpec))
            local status
            row.marker:SetShown(equipped)
            if equipped then
                status = ('|cff%sEquipped|r'):format(equippedHex)
            elseif numLost > 0 then
                status = ('|cff%s%d missing|r'):format(missingHex, numLost)
            else
                status = ('%d/%d'):format(numEquipped, numItems)
            end
            if specName then status = status .. '  ||  ' .. specName end
            row.status:SetText(status)
            PlaceListRow(row, child, count, SET.ROW_H)
        end
    end
    local follow = followEquipped or anyEquipped ~= equippedSetID
    equippedSetID = anyEquipped
    if (follow and anyEquipped) or not selectedStillExists then selectedSetID = anyEquipped end
    for index = 1, count do Skin.SetActiveEdge(pane.rows[index], pane.rows[index].setID == selectedSetID) end
    for index = count + 1, #pane.rows do pane.rows[index]:Hide() end
    pane.empty:SetShown(count == 0)
    child:SetHeight(Pixel.Scale(math.max(1, count * (SET.ROW_H + LIST_ROW_GAP))))
    SET.RefreshGrid(pane)
end


local LootSpec = {
    CURRENT_ICON = 132222,
    SHORT = {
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
    },
}

function LootSpec.Name()
    local lootSpecID = GetLootSpecialization()
    if lootSpecID and lootSpecID ~= 0 then
        local _, name = GetSpecializationInfoByID(lootSpecID)
        return LootSpec.SHORT[lootSpecID] or name or '?', false
    end
    local specIndex = C_SpecializationInfo.GetSpecialization()
    local specID, name
    if specIndex then specID, name = C_SpecializationInfo.GetSpecializationInfo(specIndex) end
    return LootSpec.SHORT[specID] or name or 'None', true
end

function LootSpec.OpenMenu(anchor)
    if InCombatLockdown() then return end
    local lootSpecID = GetLootSpecialization()
    local currentName = LootSpec.Name()
    local activeHex, idleHex = BUI.Hex(Painter.Color('skinTitle')), BUI.Hex(Painter.Color('skinLabel'))
    local function Active(text, isActive)
        return '|cff' .. (isActive and activeHex or idleHex) .. text .. '|r'
    end
    local items = {
        { title = 'Loot Specialization' },
        {
            text = Active('Current Specialization (' .. currentName .. ')', lootSpecID == 0),
            icon = LootSpec.CURRENT_ICON,
            callback = function() SetLootSpecialization(0) end,
        },
        { separator = true },
    }
    for specIndex = 1, GetNumSpecializations() do
        local specID, name, _, icon = C_SpecializationInfo.GetSpecializationInfo(specIndex)
        if specID then
            items[#items + 1] = {
                text = Active(name, lootSpecID == specID),
                icon = icon,
                callback = function() SetLootSpecialization(specID) end,
            }
        end
    end
    Skin.ContextMenu(items, { anchor = anchor, point = 'TOPRIGHT', relPt = 'BOTTOMRIGHT', offsetY = -4, width = 230 })
end

local function InfoLine(parent, anchor)
    local text = parent:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(text, INFO_SIZE, BUILib.Font, '')
    text:SetJustifyH('RIGHT')
    text:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, Pixel.Scale(-2))
    Painter.Text(text, 'skinText')
    return text
end

local function BuildStatsPane(parent)
    local pane = CreateFrame('Frame', nil, parent)
    pane:SetAllPoints()

    local top = PaneTop()
    local stackHeight = INFO_SIZE * 4 + 6
    local headlineHeight = stackHeight + HEADLINE_PAD * 2
    local headline = CreateFrame('Frame', nil, pane)
    headline:SetPoint('TOPLEFT', pane, 'TOPLEFT', 0, Pixel.Scale(-top))
    headline:SetPoint('TOPRIGHT', pane, 'TOPRIGHT', 0, Pixel.Scale(-top))
    headline:SetHeight(Pixel.Scale(headlineHeight))
    BUILib.Skin.Shell(headline, CARD)

    pane.ilvl = headline:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(pane.ilvl, BIG_ILVL_SIZE, BUILib.Font, '')
    pane.ilvl:SetJustifyH('LEFT')
    pane.ilvl:SetPoint('LEFT', headline, 'LEFT', Pixel.Scale(HEADLINE_PAD), -Pixel.Scale(BIG_ILVL_DROP))
    Painter.Text(pane.ilvl, 'skinTitle')

    pane.ilvlInfo = { equipped = 0, total = 0, pvp = 0 }
    local ilvlHit = CreateFrame('Button', nil, headline)
    ilvlHit:SetPoint('TOPLEFT', pane.ilvl, 'TOPLEFT', 0, 0)
    ilvlHit:SetPoint('BOTTOMRIGHT', pane.ilvl, 'BOTTOMRIGHT', 0, 0)
    ilvlHit:SetScript('OnEnter', function(self)
        local info = pane.ilvlInfo
        local rows = {
            { left = 'Equipped', right = ('%.2f'):format(info.equipped) },
            { left = 'Average (bags included)', right = ('%.2f'):format(info.total), rightColor = { Painter.Color('skinTitle') } },
        }
        if info.pvp > 0 then rows[#rows + 1] = { left = 'PvP', right = ('%.2f'):format(info.pvp), rightColor = { Painter.Color('positive') } } end
        Widget.ShowTipRows(self, 'Item Level', rows, { anchor = 'BOTTOM' })
    end)
    ilvlHit:SetScript('OnLeave', function() Widget.HideTip() end)
    pane.ilvlHit = ilvlHit

    pane.score = headline:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(pane.score, INFO_SIZE, BUILib.Font, '')
    pane.score:SetJustifyH('RIGHT')
    pane.score:SetPoint('TOPRIGHT', headline, 'TOPRIGHT', -Pixel.Scale(HEADLINE_PAD), -Pixel.Scale(HEADLINE_PAD))
    Painter.Text(pane.score, 'skinText')
    pane.pvpIlvl = InfoLine(headline, pane.score)
    pane.durability = InfoLine(headline, pane.pvpIlvl)

    local lootSpec = CreateFrame('Button', nil, headline)
    lootSpec:SetHeight(Pixel.Scale(INFO_SIZE + 2))
    lootSpec:SetWidth(Pixel.Scale(80))
    lootSpec:SetPoint('TOPRIGHT', pane.durability, 'BOTTOMRIGHT', 0, Pixel.Scale(-2))
    lootSpec.text = lootSpec:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(lootSpec.text, INFO_SIZE, BUILib.Font, '')
    lootSpec.text:SetJustifyH('RIGHT')
    lootSpec.text:SetPoint('TOPRIGHT')
    Painter.Text(lootSpec.text, 'skinText')
    lootSpec:SetScript('OnClick', function(self) LootSpec.OpenMenu(self) end)
    lootSpec:SetScript('OnEnter', function(self)
        self.text:SetTextColor(Painter.Color('skinTitle'))
        Widget.ShowTip(self, 'Click to change your loot specialization', { anchor = 'LEFT' })
    end)
    lootSpec:SetScript('OnLeave', function(self)
        self.text:SetTextColor(Painter.Color('skinText'))
        Widget.HideTip()
    end)
    pane.lootSpec = lootSpec

    pane.area, pane.scroll = CreateScrollList(pane, top + headlineHeight + PANE_GAP)
    sidebar.statsScroll = pane.scroll

    for _, definition in ipairs(STAT_SECTIONS) do
        sections[#sections + 1] = BuildSection(pane.scroll.child, definition)
    end
    return pane
end

local function BuildSidebar(parent)
    sidebar = CreateFrame('Frame', nil, parent)
    sidebar:SetPoint('TOPLEFT', parent, 'TOPLEFT', STATS_X, TOP_Y + 6)
    sidebar:SetPoint('BOTTOMLEFT', parent, 'BOTTOMLEFT', STATS_X, SLOT_SIZE + BOTTOM_PAD + 10)
    sidebar:SetWidth(STATS_W)

    local strip = CreateFrame('Frame', nil, sidebar)
    strip:SetPoint('TOPLEFT')
    sidebar.tabs = {}
    sidebar.panes = {}
    local definitions = { { key = 'stats', label = 'Character' }, { key = 'titles', label = 'Titles' }, { key = 'sets', label = 'Sets' } }
    for index, definition in ipairs(definitions) do
        local tab = CreateFrame('Button', nil, strip)
        tab.key = definition.key
        tab:SetScript('OnClick', function() ShowPane(definition.key) end)
        sidebar.tabs[index] = tab
    end
    Skin.SegmentStrip(strip, sidebar.tabs, STATS_W)
    for index, tab in ipairs(sidebar.tabs) do
        Skin.SetSegmentSelected(tab, false)
        tab:SetText(definitions[index].label)
    end

    sidebar.panes.stats = BuildStatsPane(sidebar)
    sidebar.panes.titles = BuildTitlesPane(sidebar)
    sidebar.panes.sets = BuildSetsPane(sidebar)
    ShowPane('stats')
    return sidebar
end

local function RefreshHeader()
    local pane = sidebar and sidebar.panes.stats
    if not pane then return end

    local total, equipped, pvp = GetAverageItemLevel()
    if IsSecretValue(equipped) or IsSecretValue(total) then
        pane.ilvl:SetText('')
        pane.ilvlHit:EnableMouse(false)
    else
        pane.ilvl:SetFormattedText('%.2f', equipped)
        pane.ilvlInfo.equipped = equipped
        pane.ilvlInfo.total = total
        pane.ilvlInfo.pvp = IsSecretValue(pvp) and 0 or pvp
        pane.ilvlHit:EnableMouse(true)
    end
    if not IsSecretValue(pvp) and pvp > 0 then
        pane.pvpIlvl:SetFormattedText('PvP iLvl: |cff%s%d|r', BUI.Hex(Painter.Color('positive')), math.floor(pvp))
    else
        pane.pvpIlvl:SetText('')
    end

    local score = C_ChallengeMode.GetOverallDungeonScore()
    if score and not IsSecretValue(score) and score > 0 then
        pane.score:SetText('M+ Score: ' .. BUI.Tools.DungeonScoreColor(score):WrapTextInColorCode(math.floor(score)))
    else
        pane.score:SetText('')
    end

    local percent = BUI.Tools.LowestDurability()
    local red, green, blue = DurabilityColor(percent)
    pane.durability:SetFormattedText('Durability: |cff%02x%02x%02x%d%%|r', red * 255, green * 255, blue * 255, percent)

    local lootName = LootSpec.Name()
    pane.lootSpec.text:SetFormattedText('Loot Spec: |cff%s%s|r', BUI.Hex(Painter.Color('skinTitle')), lootName)
    pane.lootSpec:SetWidth(pane.lootSpec.text:GetStringWidth() + Pixel.Scale(2))
end

local function RefreshStats()
    if not sidebar then return end
    for _, section in ipairs(sections) do
        FillSection(section)
        for index = 1, section.rowCount do
            local row = section.rows[index]
            SetStatText(row.value, row.stat.value())
            local hasPercent = row.stat.percent ~= nil
            SetStatText(row.percent, hasPercent and row.stat.percent() or '')
            row.separator:SetShown(hasPercent)
        end
    end
    LayoutSections()
end

local function MakeToggleButton(parent, options)
    local button = Skin.SmallButton(parent, TOGGLE_SIZE, TOGGLE_SIZE, '')
    button:SetFrameLevel(parent:GetFrameLevel() + 5)
    local texture = button:CreateTexture(nil, 'ARTWORK')
    texture:SetPoint('TOPLEFT', 2, -2)
    texture:SetPoint('BOTTOMRIGHT', -2, 2)
    if options.atlas then
        local info = C_Texture.GetAtlasInfo(options.atlas)
        local crop = options.crop
        local spanX, spanY = info.rightTexCoord - info.leftTexCoord, info.bottomTexCoord - info.topTexCoord
        texture:SetTexture(info.file)
        texture:SetTexCoord(info.leftTexCoord + spanX * crop[1], info.leftTexCoord + spanX * crop[2], info.topTexCoord + spanY * crop[3], info.topTexCoord + spanY * crop[4])
    else
        texture:SetTexture(options.icon)
        texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    button:HookScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_TOP')
        GameTooltip:SetText(options.title, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:HookScript('OnLeave', GameTooltip_Hide)
    button:SetScript('OnClick', options.onClick or function() BUI[options.module].Toggle() end)
    if options.relay then BUI.SecureRelay.Attach(button, { action = BUI.CurrencyManager[options.relay], fresh = true }) end
    return button
end

local TOGGLES = {
    { key = 'PortalManager', icon = 'Interface\\Icons\\Spell_Arcane_PortalDalaran', title = 'Portals', module = 'PortalManager', relay = 'LeaveAction' },
    { key = 'CurrencyManager', icon = 'Interface\\Icons\\INV_Misc_Coin_01', title = 'Currency', module = 'CurrencyManager', relay = 'SheetAction' },
    { key = 'ReputationManager', icon = 'Interface\\Icons\\Achievement_Reputation_01', title = 'Reputation', module = 'ReputationManager', relay = 'LeaveAction' },
    { key = 'GreatVault', atlas = 'gficon-chest-evergreen-greatvault-complete', crop = { 0.173, 0.858, 0.093, 0.872 }, title = 'Great Vault', onClick = function() WeeklyRewards_ShowUI() end },
}
local toggleButtons = {}

local function LayoutToggles()
    local shown = Sheet().buttons
    local previous
    for index, toggle in ipairs(TOGGLES) do
        local button = toggleButtons[index]
        button:ClearAllPoints()
        button:SetShown(shown[toggle.key] ~= false)
        if button:IsShown() then
            if previous then
                button:SetPoint('RIGHT', previous, 'LEFT', Pixel.Scale(-6), 0)
            else
                button:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', Pixel.Scale(-10), Pixel.Scale(10))
            end
            previous = button
        end
    end
end

local function RaceBackgroundPath()
    local _, fileName = UnitRace('player')
    return DressUpTexturePath(fileName), fileName
end

local function BuildModelBackground(parent)
    local art = CreateFrame('Frame', nil, parent)
    art:SetPoint('TOPLEFT', parent, 'TOPLEFT', MODEL_X, TOP_Y + 6)
    art:SetSize(MODEL_WIDTH, MODEL_HEIGHT)

    local scale = math.max(MODEL_WIDTH / ART.PIECE_WIDTH, MODEL_HEIGHT / (ART.TOP_HEIGHT + ART.BOTTOM_HEIGHT))
    local cropX = (1 - MODEL_WIDTH / (ART.PIECE_WIDTH * scale)) / 2
    local cropY = ((ART.TOP_HEIGHT + ART.BOTTOM_HEIGHT) * scale - MODEL_HEIGHT) / 2
    local topHeight, bottomHeight = ART.TOP_HEIGHT * scale, ART.BOTTOM_HEIGHT * scale
    local function Piece(height, top, bottom)
        local texture = art:CreateTexture(nil, 'BACKGROUND')
        texture:SetSize(MODEL_WIDTH, height)
        texture:SetTexCoord(cropX, 1 - cropX, top, bottom)
        return texture
    end
    art.pieces = {
        Piece(topHeight - cropY, cropY / topHeight, 1),
        Piece(bottomHeight - cropY, 0, 1 - cropY / bottomHeight),
    }
    art.pieces[1]:SetPoint('TOPLEFT', art, 'TOPLEFT', 0, 0)
    art.pieces[2]:SetPoint('TOPLEFT', art.pieces[1], 'BOTTOMLEFT', 0, 0)

    art.overlay = art:CreateTexture(nil, 'BORDER')
    art.overlay:SetAllPoints()
    art.overlay:SetColorTexture(0, 0, 0, 1)

    for _, side in ipairs({ 'LEFT', 'RIGHT' }) do
        local shade = art:CreateTexture(nil, 'ARTWORK')
        shade:SetPoint('TOP' .. side)
        shade:SetPoint('BOTTOM' .. side)
        shade:SetWidth(LABEL_ZONE_W)
        shade:SetColorTexture(1, 1, 1, 1)
        local dark, clear = CreateColor(0, 0, 0, ART.SHADE_ALPHA), CreateColor(0, 0, 0, 0)
        if side == 'LEFT' then
            shade:SetGradient('HORIZONTAL', dark, clear)
        else
            shade:SetGradient('HORIZONTAL', clear, dark)
        end
    end

    local edges = {}
    for edgeIndex = 1, 4 do
        edges[edgeIndex] = art:CreateTexture(nil, 'OVERLAY')
        Painter.Fill(edges[edgeIndex], 'skinBorder')
    end
    edges[1]:SetPoint('TOPLEFT'); edges[1]:SetPoint('TOPRIGHT'); edges[1]:SetHeight(1)
    edges[2]:SetPoint('BOTTOMLEFT'); edges[2]:SetPoint('BOTTOMRIGHT'); edges[2]:SetHeight(1)
    edges[3]:SetPoint('TOPLEFT'); edges[3]:SetPoint('BOTTOMLEFT'); edges[3]:SetWidth(1)
    edges[4]:SetPoint('TOPRIGHT'); edges[4]:SetPoint('BOTTOMRIGHT'); edges[4]:SetWidth(1)
    BUILib.Skin.AlignEdges(art, nil, edges)

    local path, fileName = RaceBackgroundPath()
    art.pieces[1]:SetTexture(path .. 1)
    art.pieces[2]:SetTexture(path .. 3)
    art.overlay:SetAlpha(ART.OVERLAY_ALPHA[strupper(fileName)] or ART.OVERLAY_DEFAULT)
    return art
end

local function BuildModel(parent)
    local art = BuildModelBackground(parent)

    local playerModel = CreateFrame('PlayerModel', nil, parent)
    playerModel:SetFrameLevel(art:GetFrameLevel() + 1)
    playerModel:SetSize(MODEL_WIDTH, MODEL_HEIGHT)
    playerModel:SetPoint('TOPLEFT', parent, 'TOPLEFT', MODEL_X, TOP_Y + 6)
    playerModel:SetUnit('player')
    playerModel:SetPortraitZoom(0)
    playerModel:SetCamDistanceScale(1.0)
    playerModel:SetPosition(0, 0, 0)
    playerModel:SetRotation(0)
    playerModel:EnableMouse(true)
    playerModel:EnableMouseWheel(true)
    playerModel.facing = 0
    playerModel.scale = 1.0
    playerModel.art = art

    playerModel:SetScript('OnMouseDown', function(self, button)
        if button == 'LeftButton' then
            self.dragStartX = GetCursorPosition()
            self.dragStartFacing = self.facing
        elseif button == 'RightButton' then
            self.facing = 0
            self.scale = 1.0
            self:SetFacing(0)
            self:SetCamDistanceScale(1.0)
            self:SetPosition(0, 0, 0)
        end
    end)
    playerModel:SetScript('OnMouseUp', function(self) self.dragStartX = nil end)
    playerModel:SetScript('OnHide', function(self) self.dragStartX = nil end)
    playerModel:SetScript('OnUpdate', function(self)
        if not self.dragStartX then return end
        local cursorX = GetCursorPosition()
        self.facing = self.dragStartFacing + (cursorX - self.dragStartX) / 60
        self:SetFacing(self.facing)
    end)
    playerModel:SetScript('OnMouseWheel', function(self, delta)
        local newScale = self.scale + (delta > 0 and -0.1 or 0.1)
        if newScale < 0.4 then newScale = 0.4 elseif newScale > 2.0 then newScale = 2.0 end
        self.scale = newScale
        self:SetCamDistanceScale(newScale)
    end)
    return playerModel
end

local function RefreshModel()
    if not model or not frame or not frame:IsShown() then return end
    model:SetUnit('player')
    model:SetPortraitZoom(0)
    model:SetPosition(0, 0, 0)
    model:SetFacing(model.facing)
    model:SetCamDistanceScale(model.scale)
end

local Placement = { dragged = false }

function Placement.Mode()
    return Skin.PositionMode()
end

function Placement.Home()
    if frame then Skin.HomePosition(frame, 'characterFrame', nil, nil, nil, CharacterFrame) end
end

function Placement.OnDragStart()
    Placement.dragged = true
end

function Placement.OnDragStop()
    if Placement.Mode() == 'remember' then Skin.SavePosition(frame, 'characterFrame') end
end

function Placement.OnShow()
    if Placement.Mode() ~= 'session' or not Placement.dragged then Placement.Home() end
end

function Placement.OnHide()
    if Placement.Mode() == 'reset' then
        Placement.Home()
        Placement.dragged = false
    end
end

local function PaintAmbience(parent)
    parent.tint = parent:CreateTexture(nil, 'BACKGROUND', nil, 1)
    parent.tint:SetPoint('TOPLEFT', Pixel.Scale(1), Pixel.Scale(-1))
    parent.tint:SetPoint('BOTTOMRIGHT', Pixel.Scale(-1), Pixel.Scale(1))
    parent.tint:SetTexture(Widget.WHITE)
    parent.tint:Hide()
end

local function ApplyBackground()
    if not frame or not frame.tint then return end
    local skinning = BUI.GetDB().skinning
    local tint = skinning.characterFrameTint
    if skinning.characterFrameTintEnabled and tint then
        frame.tint:SetVertexColor(tint[1], tint[2], tint[3], tint[4])
        frame.tint:Show()
    else
        frame.tint:Hide()
    end
end

local function ApplyRaceArt()
    if not model then return end
    local shown = Sheet().raceArt
    for _, piece in ipairs(model.art.pieces) do piece:SetShown(shown) end
    model.art.overlay:SetShown(shown)
end

local settingsSlide

local function ApplyScale()
    if frame then
        local left, top, before = frame:GetLeft(), frame:GetTop(), frame:GetEffectiveScale()
        Pixel.SetScale(frame, SheetScale())
        local _, relativeTo = frame:GetPoint(1)
        if left and relativeTo == UIParent then
            local ratio = before / frame:GetEffectiveScale()
            frame:ClearAllPoints()
            frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left * ratio, top * ratio)
            Placement.OnDragStop()
        end
    end
    if context.Enabled() and not HasConflictingCharSheet() then
        Skin.ReserveWidth(CharacterFrame, FRAME_WIDTH * SheetScale(), CharacterFrame)
    end
    settingsSlide.Refit()
end

local ResetSheet

local function IconButton(parent, icon, tooltip, onClick)
    return BUILib.Controls.Icon(parent, {
        icon = icon, size = 20, iconScale = 0.7, idleColor = { Painter.Color('skinLabel') },
        tooltip = tooltip, onClick = onClick,
    }).frame
end

local closeHome

local function BindBlizzardClose(closeIcon)
    local blizzardClose = CharacterFrame.CloseButton
    if not closeHome then
        closeHome = { blizzardClose:GetPoint(1) }
        closeHome.strata, closeHome.level = blizzardClose:GetFrameStrata(), blizzardClose:GetFrameLevel()
        closeHome.width, closeHome.height = blizzardClose:GetSize()
        blizzardClose:HookScript('OnEnter', function() closeIcon:GetScript('OnEnter')(closeIcon) end)
        blizzardClose:HookScript('OnLeave', function() closeIcon:GetScript('OnLeave')(closeIcon) end)
    end
    blizzardClose.__buiKeepMouse = true
    blizzardClose:SetIgnoreParentAlpha(true)
    blizzardClose:SetAlpha(0)
    blizzardClose:ClearAllPoints()
    blizzardClose:SetPoint('TOPLEFT', closeIcon, 'TOPLEFT')
    blizzardClose:SetPoint('BOTTOMRIGHT', closeIcon, 'BOTTOMRIGHT')
    blizzardClose:SetFrameStrata(closeIcon:GetFrameStrata())
    blizzardClose:SetFrameLevel(closeIcon:GetFrameLevel() + 1)
    blizzardClose:EnableMouse(true)
    blizzardClose:Show()
end

local function ReleaseBlizzardClose()
    if not closeHome then return end
    local blizzardClose = CharacterFrame.CloseButton
    blizzardClose:SetIgnoreParentAlpha(false)
    blizzardClose:SetAlpha(1)
    blizzardClose:ClearAllPoints()
    blizzardClose:SetPoint(unpack(closeHome, 1, 5))
    blizzardClose:SetFrameStrata(closeHome.strata)
    blizzardClose:SetFrameLevel(closeHome.level)
    blizzardClose:SetSize(closeHome.width, closeHome.height)
end

local function BuildFrame()
    frame = CreateFrame('Frame', nil, CharacterFrame, 'BackdropTemplate')
    frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    Painter.Custom(frame, Skin.PaintPanelBackdrop)
    frame:SetIgnoreParentAlpha(true)
    frame.__buiKeepMouse = true
    frame:SetPoint('CENTER')
    frame:SetFrameStrata('HIGH')
    frame:SetFrameLevel(FRAME_LEVEL)
    frame:SetScale(SheetScale())

    local dragger = CreateFrame('Frame', nil, frame)
    dragger:Hide()
    local function BeginSheetDrag()
        if bagPopup then bagPopup:Hide() end
        Placement.OnDragStart()
        local scale = frame:GetEffectiveScale()
        local left, top = frame:GetLeft(), frame:GetTop()
        local cursorX, cursorY = GetCursorPosition()
        local grabX, grabY = cursorX / scale - left, cursorY / scale - top
        dragger:SetScript('OnUpdate', function()
            local x, y = GetCursorPosition()
            local toSheet = UIParent:GetEffectiveScale() / scale
            local screenWidth, screenHeight = UIParent:GetWidth() * toSheet, UIParent:GetHeight() * toSheet
            local width, height = frame:GetWidth(), frame:GetHeight()
            local newLeft = math.min(math.max(x / scale - grabX, 0), screenWidth - width)
            local newTop = math.min(math.max(y / scale - grabY, height), screenHeight)
            frame:ClearAllPoints()
            frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', newLeft, newTop)
        end)
        dragger:Show()
    end
    local function EndSheetDrag()
        dragger:SetScript('OnUpdate', nil)
        dragger:Hide()
        Placement.OnDragStop()
    end
    frame:EnableMouse(true)
    frame:RegisterForDrag('LeftButton')
    frame:SetScript('OnDragStart', BeginSheetDrag)
    frame:SetScript('OnDragStop', EndSheetDrag)
    frame:HookScript('OnHide', function() if dragger:IsShown() then EndSheetDrag() end end)
    PaintAmbience(frame)
    ApplyBackground()
    Placement.Home()

    local titleBar = Skin.CreateTitleBar(frame, UnitName('player'), HEADER.BAR_H, function()
        if CharacterFrame:IsShown() then HideUIPanel(CharacterFrame) end
    end)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag('LeftButton')
    titleBar:SetScript('OnDragStart', BeginSheetDrag)
    titleBar:SetScript('OnDragStop', EndSheetDrag)

    local cog = IconButton(frame, 'cog', 'Sheet settings', function() settingsSlide.Toggle() end)
    cog:SetPoint('RIGHT', titleBar.closeBtn.frame, 'LEFT', Pixel.Scale(-4), 0)
    cog:SetFrameLevel(frame:GetFrameLevel() + 10)
    BUI.SecureRelay.Attach(cog, { action = BUI.CurrencyManager.LeaveAction, fresh = true })

    titleBar.closeBtn.frame:EnableMouse(false)
    BindBlizzardClose(titleBar.closeBtn.frame)

    frame.levelText = titleBar:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(frame.levelText, HEADER.LEVEL_SIZE, BUILib.Font, '')
    frame.levelText:SetPoint('LEFT', titleBar, 'LEFT', Pixel.Scale(HEADER.LEVEL_X), 0)
    Painter.Text(frame.levelText, 'skinText')

    frame.titleText:ClearAllPoints()
    Pixel.ApplyFont(frame.titleText, HEADER.NAME_SIZE, BUILib.Font, '')
    frame.titleText:SetPoint('BOTTOMLEFT', frame.levelText, 'RIGHT', Pixel.Scale(HEADER.NAME_GAP), 0)
    Painter.Custom(frame.titleText, function(text)
        local _, classFile = UnitClass('player')
        text:SetTextColor(C_ClassColor.GetClassColor(classFile):GetRGB())
    end)
    frame.subText = frame:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(frame.subText, HEADER.SPEC_SIZE, BUILib.Font, '')
    frame.subText:SetPoint('TOPLEFT', frame.titleText, 'BOTTOMLEFT', 0, Pixel.Scale(-HEADER.SUBTITLE_GAP))
    Painter.Text(frame.subText, 'skinLabel')

    model = BuildModel(frame)
    ApplyRaceArt()

    overlay = CreateFrame('Frame', nil, frame)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(frame:GetFrameLevel() + 8)
    gemMetrics = { parent = overlay, size = Pixel.Scale(GEM_SIZE), pad = Pixel.Scale(GEM_PAD), inset = Pixel.Scale(GEM_INSET), onClick = ToggleGemPopup }

    BuildSidebar(frame)

    for index, toggle in ipairs(TOGGLES) do toggleButtons[index] = MakeToggleButton(frame, toggle) end
    LayoutToggles()

    PlaceSlotButtons()
end

local function UpdateSubtitle()
    if not frame then return end
    frame.titleText:SetText(UnitPVPName('player') or UnitName('player'))
    local level = UnitLevel('player')
    frame.levelText:SetText(IsSecretValue(level) and '' or level)
    local _, classFile = UnitClass('player')
    local className = LOCALIZED_CLASS_NAMES_MALE[classFile]
    local specIndex = C_SpecializationInfo.GetSpecialization()
    local specName = specIndex and select(2, C_SpecializationInfo.GetSpecializationInfo(specIndex))
    frame.subText:SetText(specName and (specName .. ' ' .. className) or className)
end

local function RefreshSlots()
    for _, info in ipairs(SLOTS) do
        local labels = slotLabels[info.id]
        if labels then RefreshSlot(labels) end
    end
    Highlight.Reapply()
end

local function RefreshAll()
    if not frame then return end
    RefreshSlots()
    RefreshBagAlternatives()
    RefreshHeader()
    RefreshStats()
    RefreshTitles()
    RefreshSets(true)
end

ResetSheet = function()
    local skinning = BUI.GetDB().skinning
    local factory = BUI.ExportImport.FactoryProfile().skinning
    for _, key in ipairs({ 'characterSheet', 'characterFrameTintEnabled', 'characterFrameTint', BAG.MARKER_KEY }) do
        local value = factory[key]
        skinning[key] = type(value) == 'table' and CopyTable(value) or value
    end
    ApplyScale()
    ApplyRaceArt()
    ApplyBackground()
    LayoutSections()
    LayoutToggles()
    RefreshAll()
    Skin.KitWindow:Repaint()
end

local SETTINGS_WIDTH = 380
local settingsPanel

local function BuildSettingsPanel()
    local kit = Skin.Kit
    local TINT_DEFAULT = { 0.45, 0.45, 0.6, 0.15 }
    local ROW_H, TEXT_X, SLIDER_W, POPOVER_W = 48, 12, 180, 240
    local ORDER_W, ORDER_ROW, ORDER_GAP = 150, 22, 4

    local function ResetScale()
        Sheet().scale = BUI.ExportImport.FactoryProfile().skinning.characterSheet.scale
        ApplyScale()
        Skin.KitWindow:Repaint()
    end

    local function SheetOption(label, key, apply)
        return {
            label = label,
            get = function() return Sheet()[key] end,
            set = function(value)
                Sheet()[key] = value
                apply()
            end,
        }
    end

    local function ListedOption(label, list, key, apply)
        return {
            label = label,
            get = function() return Sheet()[list][key] ~= false end,
            set = function(value)
                Sheet()[list][key] = value
                apply()
            end,
        }
    end

    local readouts = {
        SheetOption('Item level', 'ilvl', RefreshSlots),
        SheetOption('Upgrade track', 'track', RefreshSlots),
        SheetOption('Enchants', 'enchants', RefreshSlots),
        SheetOption('Gems', 'gems', RefreshSlots),
    }
    local sections, corners = {}, {}
    for _, definition in ipairs(STAT_SECTIONS) do
        local option = ListedOption(definition.title, 'sections', definition.title, LayoutSections)
        local color = SECTION_COLORS[definition.title]
        option.color = function(disc) disc:SetVertexColor(color[1], color[2], color[3], 1) end
        sections[#sections + 1] = option
    end
    for _, toggle in ipairs(TOGGLES) do
        corners[#corners + 1] = ListedOption(toggle.title, 'buttons', toggle.key, LayoutToggles)
    end
    local raceArt = SheetOption('Race background', 'raceArt', ApplyRaceArt)
    local gearStats = SheetOption('Stat on gear', 'gearStats', Highlight.Reset)
    local tint = {
        get = function() return BUI.GetDB().skinning.characterFrameTintEnabled == true end,
        set = function(value)
            local skinning = BUI.GetDB().skinning
            skinning.characterFrameTintEnabled = value
            skinning.characterFrameTint = skinning.characterFrameTint or TINT_DEFAULT
            ApplyBackground()
        end,
    }

    local function Shown(options)
        local count = 0
        for _, option in ipairs(options) do
            if option.get() then count = count + 1 end
        end
        return ('%d of %d shown'):format(count, #options)
    end

    local function TintColor()
        return unpack(BUI.GetDB().skinning.characterFrameTint or TINT_DEFAULT)
    end

    local function SetTintColor(red, green, blue, alpha)
        BUI.GetDB().skinning.characterFrameTint = { red, green, blue, alpha }
        ApplyBackground()
    end

    local function MarkerColor()
        local color = BAG.MarkerColor()
        return color[1], color[2], color[3], color[4] or 1
    end

    local function SetMarkerColor(red, green, blue, alpha)
        BUI.GetDB().skinning[BAG.MARKER_KEY] = { red, green, blue, alpha }
        RefreshBagAlternatives()
    end

    local function ResetMarker()
        BUI.GetDB().skinning[BAG.MARKER_KEY] = nil
        RefreshBagAlternatives()
        Skin.KitWindow:Repaint()
    end

    local function Picker(title, options)
        return { icon = 'cog', tooltip = 'Choose ' .. title:lower(), title = title, width = POPOVER_W, options = options }
    end

    local function OrderList(parent)
        local items = {}
        for index, definition in ipairs(STAT_SECTIONS) do items[index] = { key = definition.title, label = definition.title } end
        orderList = Skin.CreateOrderList(parent, { items = items, order = Sheet().sectionOrder, width = ORDER_W, rowHeight = ORDER_ROW, gap = ORDER_GAP, onChange = LayoutSections })
        return orderList
    end

    local function Slider(parent)
        local scale
        scale = kit.Slider(parent, SLIDER_W, {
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

    settingsPanel = Skin.CreatePanelWindow('Sheet settings', function() settingsSlide.Close(true) end)
    local _, _, child = Skin.CreateListArea(settingsPanel, 44, ROW_H)
    local y = 0
    local function Row(name, sub, tools, height)
        local row = CreateFrame('Frame', nil, child)
        row:SetPoint('TOPLEFT', child, 'TOPLEFT', 0, -y)
        row:SetPoint('TOPRIGHT', child, 'TOPRIGHT', 0, -y)
        row:SetHeight(height or ROW_H)
        if y > 0 then
            local rule = row:CreateTexture(nil, 'BACKGROUND')
            rule:SetHeight(Pixel.PixelSize(1))
            rule:SetPoint('TOPLEFT')
            rule:SetPoint('TOPRIGHT')
            Painter.Fill(rule, 'skinBorder')
        end
        local _, subtitle = kit.RowTitle(row, name, sub, TEXT_X)
        kit.Tools(row, tools).Place({})
        y = y + (height or ROW_H)
        return subtitle
    end
    local function Counted(subtitle, options)
        kit.Bind(subtitle, function(label) label:SetText(Shown(options)) end)
    end

    Row('Scale', 'Size of the sheet', {
        { build = Slider },
        { icon = 'reset', tooltip = 'Reset sheet size', onClick = ResetScale },
    })
    Row('Slot readouts', 'Item level, track, enchants, gems', { Picker('Slot readouts', readouts) })
    Counted(Row('Stats sections', Shown(sections), { Picker('Stats sections', sections) }), sections)
    Row('Section order', 'Drag to arrange top to bottom', { { build = OrderList } }, Pixel.Scale(#STAT_SECTIONS * (ORDER_ROW + ORDER_GAP) - ORDER_GAP) + 16)
    Row('Stat on gear', 'Hover a stat to see it on every slot, click to pin it', { gearStats })
    Counted(Row('Corner buttons', Shown(corners), { Picker('Corner buttons', corners) }), corners)
    Row('Race background', 'Art behind your character', { raceArt })
    Row('Tint', 'Color wash over the sheet', {
        { kind = 'swatch', opacity = true, tooltip = 'Tint color', get = TintColor, set = SetTintColor },
        tint,
    })
    Row('Bag swap marker', 'Marks better gear in your bags', {
        { kind = 'swatch', opacity = true, tooltip = 'Marker color', get = MarkerColor, set = SetMarkerColor },
        { icon = 'reset', tooltip = 'Reset marker color', onClick = ResetMarker },
    })
    Row('Defaults', 'Put every setting above back to its default', {
        { kind = 'button', text = 'Reset all', style = 'danger', onClick = function()
            BUILib.Modals.Confirm({
                parent = frame,
                title = 'Reset sheet settings',
                message = 'Scale, readouts, sections, stat on gear, corner buttons, background, tint and the bag marker all go back to their defaults.',
                confirmText = 'Reset', cancelText = 'Cancel',
                onConfirm = ResetSheet,
            })
        end },
    })
    child:SetHeight(y)
end

settingsSlide = BUI.SlidePanel.New({
    skin = 'characterFrame',
    width = SETTINGS_WIDTH,
    hiddenX = -SETTINGS_WIDTH,
    panel = function() return settingsPanel end,
    build = BuildSettingsPanel,
    onOpen = function() Skin.KitWindow:Repaint() end,
})

function Stat.TipHost()
    if settingsSlide.IsOpen() and settingsPanel and settingsPanel:IsShown() then return settingsPanel end
    return frame
end

local function IsOpen()
    return frame ~= nil and frame:IsVisible()
end

local pendingRefresh, refreshRunners = {}, {}

local function QueueRefresh(key, callback)
    if pendingRefresh[key] or not IsOpen() then return end
    pendingRefresh[key] = true
    local runner = refreshRunners[key]
    if not runner then
        runner = function()
            pendingRefresh[key] = nil
            if IsOpen() then callback() end
        end
        refreshRunners[key] = runner
    end
    C_Timer.After(0, runner)
end

local On = {}

function On.Bags() QueueRefresh('bags', RefreshBagAlternatives) end
function On.EquipmentRefresh() RefreshSlots(); RefreshHeader(); RefreshSets(); On.Bags() end
function On.Equipment() QueueRefresh('equipment', On.EquipmentRefresh) end
function On.ItemInfo() QueueRefresh('slots', RefreshSlots) end
function On.Stats() QueueRefresh('stats', RefreshStats) end
function On.Sets() QueueRefresh('sets', RefreshSets) end
function On.FollowEquippedSet() RefreshSets(true) end
function On.Swap() QueueRefresh('swap', On.FollowEquippedSet) end
function On.ChosenSet(_, succeeded, setID)
    if succeeded and setID then BUI.db.char.chosenEquipmentSet = setID end
end
function On.Header() QueueRefresh('header', RefreshHeader) end
function On.Model() QueueRefresh('model', RefreshModel) end
function On.TitlesRefresh() RefreshTitles(); UpdateSubtitle() end
function On.Titles()
    Titles.dirty = true
    QueueRefresh('titles', On.TitlesRefresh)
end
function On.Name() if IsOpen() then UpdateSubtitle() end end
function On.Level() On.Name(); On.Equipment() end
function On.Spec()
    if IsOpen() then UpdateSubtitle(); RefreshStats(); RefreshHeader() end
end

On.OPEN_KEY = 'Skinning.CharacterFrame.Open'
On.events = {
    PLAYER_EQUIPMENT_CHANGED = On.Equipment,
    PLAYER_AVG_ITEM_LEVEL_UPDATE = On.Equipment,
    SOCKET_INFO_UPDATE = On.Equipment,
    GET_ITEM_INFO_RECEIVED = On.ItemInfo,
    EQUIPMENT_SETS_CHANGED = On.Sets,
    EQUIPMENT_SWAP_FINISHED = On.Swap,
    UPDATE_INVENTORY_DURABILITY = On.Header,
    CHALLENGE_MODE_COMPLETED = On.Header,
    PLAYER_LOOT_SPEC_UPDATED = On.Header,
    COMBAT_RATING_UPDATE = On.Stats,
    PLAYER_REGEN_ENABLED = On.Stats,
    TRANSMOGRIFY_SUCCESS = On.Model,
    BAG_UPDATE_DELAYED = On.Bags,
}
On.playerEvents = {
    UNIT_INVENTORY_CHANGED = On.Equipment,
    UNIT_STATS = On.Stats,
    UNIT_NAME_UPDATE = On.Name,
    UNIT_LEVEL = On.Level,
    UNIT_MODEL_CHANGED = On.Model,
    PLAYER_SPECIALIZATION_CHANGED = On.Spec,
}

function On.Listen(open)
    if not open then
        BUI.Events:UnregisterAll(On.OPEN_KEY)
        return
    end
    for event, handler in pairs(On.events) do BUI.Events:Register(event, On.OPEN_KEY, handler) end
    for event, handler in pairs(On.playerEvents) do BUI.Events:RegisterUnit(event, 'player', On.OPEN_KEY, handler) end
end

BUI.Events:RegisterUnit('KNOWN_TITLES_UPDATE', 'player', 'Skinning.CharacterFrame', On.Titles)
BUI.Events:Register('EQUIPMENT_SWAP_FINISHED', 'Skinning.CharacterFrame.ChosenSet', On.ChosenSet)

local function ShowSkin()
    if HasConflictingCharSheet() then return end
    if not frame then BuildFrame() end
    On.Listen(true)
    UpdateSubtitle()
    Placement.OnShow()
    if not frame:IsShown() then frame:Show() end
    if model then model.facing, model.scale = 0, 1.0 end
    RefreshModel()
    RefreshAll()
end

local function HideSkin()
    On.Listen(false)
    Placement.OnHide()
    if frame then frame:Hide() end
    if bagPopup then bagPopup:Hide() end
    Highlight.Reset()
    settingsSlide.Close(true)
end

local function ApplySkin()
    if not context.Enabled() or HasConflictingCharSheet() then return end
    if not CharacterFrame._buiSuppressActive then Skin.SuppressBlizzardFrame(CharacterFrame) end
    context.Fade(CharacterModelScene)
    context.Fade(CharacterModelScene.ControlFrame)
    C_Timer.After(0, function()
        if CharacterFrame:IsShown() then ShowSkin() end
    end)
end

context.Window('CharacterFrame', {
    show = ApplySkin,
    install = function(blizzard)
        blizzard:HookScript('OnHide', context.Guard(HideSkin))
    end,
    enable = function(blizzard)
        if not HasConflictingCharSheet() then Skin.ReserveWidth(blizzard, FRAME_WIDTH * SheetScale(), blizzard) end
    end,
})

context.OnDisable(function()
    HideSkin()
    Skin.ReleaseWidth(CharacterFrame)
    ReleaseBlizzardClose()
    Skin.RestoreBlizzardFrame(CharacterFrame)
end)
