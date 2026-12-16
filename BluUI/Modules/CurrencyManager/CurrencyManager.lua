local _, BUI = ...
local PoolGet, PoolHideFrom = BUI.Tools.PoolGet, BUI.Tools.PoolHideFrom
local Pixel   = BUI.Pixel
local Painter = BUI.Painter
local Skin    = BUI.Skinning

local BUILib   = BluUI.BUILibClient
local Colors   = BUILib.Colors
local FONT     = BUILib.Font

local PANEL_W       = 360
local ROW_H         = 26
local ROW_GAP       = 4
local ICON_SIZE     = 20
local HEADER_H      = 22
local FOLD_SIZE     = 10
local FOLD_INDENT   = 12
local WALLET_H      = 28
local WEEKLY_COLOR  = '44bbff'
local ACCOUNT_COLOR = 'ffd200'
local WARBAND_LIST  = Enum.CurrencyFilterType.DiscoveredAndAllAccountTransferable

local context = Skin.Define('currencyManager', {
    name = 'Currency Manager',
    description = 'Currency list beside the Character frame.',
    icon = 'Interface\\Icons\\INV_Misc_Coin_01',
    newLook = true,
})

BUI.CurrencyManager = {}

local panel, slide
local rowPool, headerPool = {}, {}
local searchText = ''
local hideUnused = false
local listed = false
local RefreshContent

local function InsertChatLink(link)
    if not link or ChatFrameUtil.InsertLink(link) then return end
    local editBox = ChatFrameUtil.ChooseBoxForSend()
    if BUI.Tools.IsChatHeaderSecret(editBox) then return end
    ChatFrameUtil.ActivateChat(editBox)
    editBox:Insert(link)
end

local function SetTracked(listIndex, tracked)
    local limit = BackpackTokenFrame:GetMaxTokensWatched()
    if tracked and GetNumWatchedTokens() >= limit then
        UIErrorsFrame:AddMessage(TOO_MANY_WATCHED_TOKENS:format(limit), 1, 0.1, 0.1, 1)
        return
    end
    C_CurrencyInfo.SetCurrencyBackpack(listIndex, tracked)
    RefreshContent()
end

local function ListWarbandCurrencies()
    if InCombatLockdown() then return end
    local set = C_CurrencyInfo.GetCurrencyFilter() == WARBAND_LIST
    if set and listed then return end
    if set then C_CurrencyInfo.SetCurrencyFilter(Enum.CurrencyFilterType.DiscoveredOnly) end
    C_CurrencyInfo.SetCurrencyFilter(WARBAND_LIST)
    listed = true
end

local Warband = {
    PARK_X = -20000,
    PARK_W = 300,
    PARK_H = 8000,
    POPUP_GAP = 16,
    TRANSFER_GAP = 2,
    PICK = '/click BUI_WarbandPick\n/click BUI_WarbandTransfer',
    RELOAD = '/click CharacterFrameTab1\n/click CharacterFrameTab3',
}

function Warband.Linked()
    return CharacterFrame._buiSuppressActive == true and Skin.GetCharacterFrame() ~= nil and Skin.IsSkinEnabled('characterFrame')
end

function Warband.Tab(id)
    return CharacterFrame:GetTab(id)
end

function Warband.Holders(currencyID)
    if not C_CurrencyInfo.IsAccountCharacterCurrencyDataReady() then return {} end
    return C_CurrencyInfo.FetchCurrencyDataFromAccountCharacters(currencyID) or {}
end

function Warband.HeldElsewhere(currencyID)
    for _, holder in ipairs(Warband.Holders(currencyID)) do
        if holder.quantity > 0 then return true end
    end
    return false
end

function Warband.AddHolders(tooltip, currencyID)
    local holders = Warband.Holders(currencyID)
    table.sort(holders, function(a, b) return a.quantity > b.quantity end)
    local titled = false
    for _, holder in ipairs(holders) do
        if holder.quantity > 0 then
            if not titled then
                titled = true
                GameTooltip_AddBlankLineToTooltip(tooltip)
                GameTooltip_AddNormalLine(tooltip, 'Your other characters')
            end
            tooltip:AddDoubleLine(holder.characterName, BreakUpLargeNumbers(holder.quantity), 1, 1, 1, 1, 1, 1)
        end
    end
    if Warband.Linked() then
        GameTooltip_AddBlankLineToTooltip(tooltip)
        GameTooltip_AddInstructionLine(tooltip, 'Click to transfer')
    end
end

function Warband.Helper(name, target)
    local button = CreateFrame('Button', name, UIParent, 'SecureActionButtonTemplate')
    button:RegisterForClicks('AnyUp', 'AnyDown')
    button:SetAttribute('type', 'click')
    button:SetAttribute('useOnKeyDown', false)
    if target then button:SetAttribute('clickbutton', target) end
    button:Hide()
    return button
end

function Warband.RestoreMouse(frame)
    local saved = CharacterFrame._buiSavedChildMouse
    if not saved then return end
    for child, enabled in pairs(saved) do
        if child == frame or child:GetParent() == frame then child:EnableMouse(enabled) end
    end
end

function Warband.SkinPopup(popup)
    local transfer = popup.CurrencyTransferToggleButton
    context.FadeRegions(popup.Border)
    context.Shell(popup)
    context.Title(popup.Title)
    context.CheckBox(popup.InactiveCheckbox)
    context.CheckBox(popup.BackpackCheckbox)
    context.Button(transfer)
    for _, child in ipairs({ popup:GetChildren() }) do
        if child:IsObjectType('Button') and not child:IsObjectType('CheckButton') and child ~= transfer then context.Close(child) end
    end
end

function Warband.Fit()
    if Warband.fitted or InCombatLockdown() or TokenFrame:IsVisible() then return end
    local box, popup = TokenFrame.ScrollBox, TokenFramePopup
    box:ClearAllPoints()
    box:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', Warband.PARK_X, 0)
    box:SetSize(Warband.PARK_W, Warband.PARK_H)
    popup:SetIgnoreParentAlpha(true)
    popup:SetFrameStrata('DIALOG')
    popup:SetClampedToScreen(true)
    Warband.RestoreMouse(popup)
    if not Warband.pick then
        Warband.SkinPopup(popup)
        Warband.pick = Warband.Helper('BUI_WarbandPick')
        Warband.Helper('BUI_WarbandTransfer', popup.CurrencyTransferToggleButton)
    end
    Warband.fitted = true
end

function Warband.Unfit()
    if not Warband.fitted or TokenFrame:IsVisible() then return end
    local box, popup, inset = TokenFrame.ScrollBox, TokenFramePopup, CharacterFrame.Inset
    box:ClearAllPoints()
    box:SetPoint('TOPLEFT', inset, 'TOPLEFT', 4, -4)
    box:SetPoint('BOTTOMRIGHT', inset, 'BOTTOMRIGHT', -22, 2)
    popup:SetIgnoreParentAlpha(false)
    popup:SetFrameStrata(TokenFrame:GetFrameStrata())
    popup:ClearAllPoints()
    popup:SetPoint('TOPLEFT', TokenFrame, 'TOPRIGHT', 3, -28)
    Warband.fitted = false
end

function Warband.Hold()
    local sheet = Skin.GetCharacterFrame()
    local _, relativeTo = sheet:GetPoint(1)
    Warband.spot = relativeTo == CharacterFrame and { sheet:GetLeft(), sheet:GetTop() } or nil
end

function Warband.Pin()
    local spot, sheet = Warband.spot, Skin.GetCharacterFrame()
    Warband.spot = nil
    if not spot or not sheet then return end
    local _, relativeTo = sheet:GetPoint(1)
    if relativeTo ~= CharacterFrame then return end
    sheet:ClearAllPoints()
    sheet:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', spot[1], spot[2])
    Warband.pinned = spot
    C_Timer.After(0, Warband.Ride)
end

function Warband.Holding(sheet)
    local spot = Warband.pinned
    local _, relativeTo, relativePoint, x, y = sheet:GetPoint(1)
    if relativeTo == CharacterFrame then return true end
    return relativeTo == UIParent and relativePoint == 'BOTTOMLEFT' and math.abs(x - spot[1]) < 0.5 and math.abs(y - spot[2]) < 0.5
end

function Warband.Ride()
    local spot, sheet = Warband.pinned, Skin.GetCharacterFrame()
    if not spot or not sheet or not Warband.Holding(sheet) then return end
    local left, top = CharacterFrame:GetLeft(), CharacterFrame:GetTop()
    if not left or BUI.Tools.IsSecretValue(left) or BUI.Tools.IsSecretValue(top) then return end
    local ratio = CharacterFrame:GetEffectiveScale() / sheet:GetEffectiveScale()
    sheet:ClearAllPoints()
    sheet:SetPoint('TOPLEFT', CharacterFrame, 'TOPLEFT', spot[1] - left * ratio, spot[2] - top * ratio)
end

function Warband.Release()
    local sheet = Warband.pinned and Skin.GetCharacterFrame()
    if sheet and Warband.Holding(sheet) then
        sheet:ClearAllPoints()
        sheet:SetPoint('TOPLEFT', CharacterFrame, 'TOPLEFT', 0, 0)
    end
    Warband.pinned = nil
end

function Warband.Entry(currencyID)
    for _, frame in ipairs({ TokenFrame.ScrollBox.ScrollTarget:GetChildren() }) do
        local data = frame:IsShown() and frame.elementData
        if data and not data.isHeader and data.currencyID == currencyID then
            local info = C_CurrencyInfo.GetCurrencyListInfo(data.currencyIndex)
            if info and info.currencyID == currencyID then return frame end
            return
        end
    end
end

function Warband.RowAction(row)
    if not row._isTransferable or not Warband.Linked() then return end
    if not TokenFrame:IsVisible() then
        Warband.Fit()
        return 'click', Warband.Tab(CHARACTER_FRAME_TAB.Currency)
    end
    if IsModifierKeyDown() then return 'macro', '' end
    local entry = Warband.fitted and Warband.Entry(row._currencyID)
    if not entry then return 'macro', Warband.RELOAD end
    Warband.pick:SetAttribute('clickbutton', entry)
    Warband.Hold()
    return 'macro', Warband.PICK
end

function Warband.AfterClick(row)
    if not Warband.Linked() then return end
    if InCombatLockdown() then
        UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1, 1)
        return
    end
    local popup = TokenFramePopup
    if CurrencyTransferMenu:IsShown() or not popup:IsShown() then return end
    if popup.CurrencyTransferToggleButton:IsEnabled() then
        popup:Hide()
        return
    end
    popup:ClearAllPoints()
    popup:SetPoint('TOPLEFT', row, 'TOPRIGHT', Pixel.Scale(Warband.POPUP_GAP), 0)
end

function Warband.PlaceTransfer()
    if Warband.placing or not CurrencyTransferMenu:IsShown() then return end
    local anchor = panel and panel:IsShown() and panel or Skin.GetCharacterFrame() or CharacterFrame
    Warband.placing = true
    CurrencyTransferMenu:ClearAllPoints()
    CurrencyTransferMenu:SetPoint('TOPLEFT', anchor, 'TOPRIGHT', Pixel.Scale(Warband.TRANSFER_GAP), 0)
    CurrencyTransferMenu:SetFrameStrata('DIALOG')
    CurrencyTransferMenu:SetClampedToScreen(true)
    Warband.placing = false
end

function Warband.KeepTransfer()
    if Warband.Linked() then Warband.PlaceTransfer() end
end

function Warband.OnTransferShown()
    if not Warband.Linked() then return end
    Warband.Pin()
    if TokenFramePopup:IsShown() then TokenFramePopup:Hide() end
    Warband.PlaceTransfer()
    C_Timer.After(0, Warband.PlaceTransfer)
end

function Warband.Follow()
    if not Warband.Linked() or not Skin.IsSkinEnabled('currencyManager') then return end
    local shown = TokenFrame:IsVisible()
    if shown == slide.IsOpen() then return end
    if shown then slide.Open() else slide.Close() end
end

function Warband.Defer()
    C_Timer.After(0, Warband.Follow)
end

local function ShowRowMenu(row)
    local listIndex = row._listIndex
    local items = { { title = true, text = row._name } }
    if row._discovered then
        items[#items + 1] = {
            text = 'Track on Backpack',
            checked = row._tracked,
            callback = function() SetTracked(listIndex, not row._tracked) end,
        }
        items[#items + 1] = {
            text = 'Mark as Unused',
            checked = row._unused,
            callback = function()
                C_CurrencyInfo.SetCurrencyUnused(listIndex, not row._unused)
                RefreshContent()
            end,
        }
    end
    items[#items + 1] = { separator = true }
    items[#items + 1] = {
        text = 'Link in Chat',
        callback = function() InsertChatLink(C_CurrencyInfo.GetCurrencyListLink(listIndex)) end,
    }
    Skin.ContextMenu(items, { atCursor = true, width = 240 })
end

local RowEnter = function(self)
    if CurrencyTransferMenu:IsShown() then
        GameTooltip:SetOwner(self, 'ANCHOR_NONE')
        GameTooltip:SetPoint('TOPRIGHT', self, 'TOPLEFT', -6, 0)
    else
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
    end
    GameTooltip:SetCurrencyToken(self._listIndex)
    if self._isTransferable then Warband.AddHolders(GameTooltip, self._currencyID) end
    GameTooltip:Show()
end

local RowClick = function(self, mouseButton)
    GameTooltip:Hide()
    if mouseButton == 'RightButton' then
        ShowRowMenu(self)
    elseif self._isTransferable then
        Warband.AfterClick(self)
    end
end

local function CreateRow(parent)
    local row = CreateFrame('Button', nil, parent)
    row:SetHeight(Pixel.Scale(ROW_H))
    row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    row:SetScript('OnEnter', RowEnter)
    row:SetScript('OnLeave', GameTooltip_Hide)
    row:SetScript('OnClick', RowClick)
    BUI.SecureRelay.Attach(row, { action = Warband.RowAction, fresh = true })
    Skin.CardRow(row)

    local icon = row:CreateTexture(nil, 'ARTWORK')
    icon:SetSize(Pixel.Scale(ICON_SIZE), Pixel.Scale(ICON_SIZE))
    icon:SetPoint('LEFT', Pixel.Scale(5), 0)
    Skin.CropIcon(icon)
    Skin.TipIconFrame(row, icon)
    row.icon = icon

    local quantityText = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(quantityText, 11, FONT, '')
    quantityText:SetPoint('RIGHT', Pixel.Scale(-8), 0)
    quantityText:SetJustifyH('RIGHT')
    Painter.Text(quantityText, 'skinText')
    row.qtyText = quantityText

    local warband = row:CreateTexture(nil, 'OVERLAY')
    warband:SetSize(Pixel.Scale(18), Pixel.Scale(18))
    warband:SetPoint('RIGHT', quantityText, 'LEFT', Pixel.Scale(-8), 0)
    warband:SetAtlas('warbands-transferable-icon')
    row.warbandIcon = warband

    local name = row:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(name, 11, FONT, '')
    name:SetPoint('LEFT', icon, 'RIGHT', Pixel.Scale(8), 0)
    name:SetPoint('RIGHT', warband, 'LEFT', Pixel.Scale(-8), 0)
    name:SetJustifyH('LEFT')
    name:SetWordWrap(false)
    row.nameText = name
    return row
end

local function PaintHideButton(text)
    if hideUnused then
        text:SetTextColor(Colors.GetAccent())
    else
        text:SetTextColor(Painter.Color('skinLabel'))
    end
end

local function BuildWallet()
    local wallet = CreateFrame('Frame', nil, panel, 'BackdropTemplate')
    wallet:SetPoint('TOPLEFT', Pixel.Scale(12), Pixel.Scale(-78))
    wallet:SetPoint('TOPRIGHT', Pixel.Scale(-12), Pixel.Scale(-78))
    wallet:SetHeight(Pixel.Scale(WALLET_H))
    Painter.Custom(wallet, Skin.PaintPanelBackdrop)

    local walletLabel = wallet:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(walletLabel, 11, FONT, '')
    walletLabel:SetPoint('LEFT', Pixel.Scale(8), 0)
    Painter.Text(walletLabel, 'skinLabel')
    walletLabel:SetText('Wallet')

    local hideButton = CreateFrame('Button', nil, wallet)
    hideButton:SetPoint('LEFT', walletLabel, 'RIGHT', Pixel.Scale(14), 0)
    hideButton:SetSize(Pixel.Scale(90), Pixel.Scale(20))
    local hideText = hideButton:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(hideText, 11, FONT, '')
    hideText:SetPoint('LEFT')
    hideText:SetText('Hide Unused')
    Painter.Custom(hideText, PaintHideButton)
    hideButton:SetScript('OnEnter', function() hideText:SetAlpha(0.85) end)
    hideButton:SetScript('OnLeave', function() hideText:SetAlpha(1) end)
    hideButton:SetScript('OnClick', function()
        hideUnused = not hideUnused
        PaintHideButton(hideText)
        RefreshContent()
        panel.scroll:SetVerticalScroll(0)
    end)

    local moneyText = wallet:CreateFontString(nil, 'OVERLAY')
    Pixel.ApplyFont(moneyText, 12, FONT, '')
    moneyText:SetPoint('RIGHT', Pixel.Scale(-8), 0)
    moneyText:SetJustifyH('RIGHT')
    Painter.Text(moneyText, 'skinText')
    panel.moneyText = moneyText
end

local function BuildPanel()
    if panel then return end
    panel = Skin.CreatePanelWindow('Currency', function() slide.Close(true) end)
    BUI.SecureRelay.Attach(panel.titleBar.closeBtn.frame, { action = BUI.CurrencyManager.LeaveAction, fresh = true })
    panel.searchBox = Skin.CreateSearchBox(panel, PANEL_W - 24, function(text)
        searchText = text
        RefreshContent()
        panel.scroll:SetVerticalScroll(0)
    end)
    panel.searchBox:SetPoint('TOPLEFT', Pixel.Scale(12), Pixel.Scale(-44))
    BuildWallet()

    local area
    area, panel.scroll, panel.child = Skin.CreateListArea(panel, 114, ROW_H)
    panel.emptyText = Skin.CreateEmptyText(panel, area)
end

local function HeaderClick(self)
    C_CurrencyInfo.ExpandCurrencyList(self._listIndex, self._folded)
    RefreshContent()
end

local function HeaderEnter(self) self:SetAlpha(0.85) end
local function HeaderLeave(self) self:SetAlpha(1) end

local function CreateHeader(parent)
    local header = Skin.CreateListHeader(parent, HEADER_H)
    local chevron = header:CreateTexture(nil, 'OVERLAY')
    chevron:SetTexture(BUILib.GetLibMedia('dropdown'))
    chevron:SetSize(Pixel.Scale(FOLD_SIZE), Pixel.Scale(FOLD_SIZE))
    Painter.Tint(chevron, 'skinLabel')
    header.chevron = chevron
    header.text:ClearAllPoints()
    header.text:SetPoint('LEFT', chevron, 'RIGHT', Pixel.Scale(6), 0)
    header:EnableMouse(true)
    header:SetScript('OnMouseUp', HeaderClick)
    header:SetScript('OnEnter', HeaderEnter)
    header:SetScript('OnLeave', HeaderLeave)
    return header
end

local function PlaceRow(frame, y)
    frame:ClearAllPoints()
    frame:SetPoint('TOPLEFT', panel.child, 'TOPLEFT', 0, -y)
    frame:SetPoint('TOPRIGHT', panel.child, 'TOPRIGHT', 0, -y)
    frame:Show()
end

local function AddHeader(headerIndex, y, info)
    headerIndex = headerIndex + 1
    local header = PoolGet(headerPool, headerIndex, CreateHeader, panel.child)
    header:SetTitle(info.name)
    header._listIndex, header._folded = info.listIndex, not info.isHeaderExpanded
    header.chevron:SetRotation(header._folded and math.pi / 2 or 0)
    header.chevron:SetPoint('LEFT', Pixel.Scale(FOLD_INDENT * info.currencyListDepth), 0)
    PlaceRow(header, y)
    return headerIndex, y + HEADER_H + ROW_GAP
end

local function FlushHeaders(pending, headerIndex, y)
    for _, info in ipairs(pending) do headerIndex, y = AddHeader(headerIndex, y, info) end
    wipe(pending)
    return headerIndex, y
end

local function QuantityLabel(info, dimHex)
    local label = BreakUpLargeNumbers(info.quantity)
    if info.maxQuantity > 0 then
        label = label .. ' |cff' .. dimHex .. '/|r ' .. BreakUpLargeNumbers(info.maxQuantity)
    end
    if info.canEarnPerWeek and info.maxWeeklyQuantity > 0 then
        label = ('%s  |cff%s(%s/%s wk)|r'):format(label, WEEKLY_COLOR,
            BreakUpLargeNumbers(info.quantityEarnedThisWeek), BreakUpLargeNumbers(info.maxWeeklyQuantity))
    end
    return label
end

local function FillRow(row, info, listIndex, dimHex)
    row.icon:SetTexture(info.iconFileID)
    local name = info.name
    if info.isAccountWide then name = ('%s  |cff%s[|r|cff%sA|r|cff%s]|r'):format(name, dimHex, ACCOUNT_COLOR, dimHex) end
    row.nameText:SetText(name)
    local color = ITEM_QUALITY_COLORS[info.quality]
    row.nameText:SetTextColor(color.r, color.g, color.b)
    row.nameText:SetAlpha(info.isTypeUnused and 0.5 or 1)
    row.warbandIcon:SetShown(info.isAccountTransferable)
    row.warbandIcon:SetAlpha((info.transferPercentage or 100) < 100 and 0.55 or 1)
    row.qtyText:SetText(QuantityLabel(info, dimHex))

    row._listIndex = listIndex
    row._currencyID = info.currencyID
    row._name = info.name
    row._isTransferable = info.isAccountTransferable
    row._discovered = info.discovered
    row._tracked = info.isShowInBackpack
    row._unused = info.isTypeUnused
end

local function IsUnused(info)
    if info.isTypeUnused then return true end
    if info.quantity > 0 then return false end
    return not (info.isAccountTransferable and Warband.HeldElsewhere(info.currencyID))
end

RefreshContent = function()
    if not panel or not panel:IsShown() then return end
    panel.moneyText:SetText(C_CurrencyInfo.GetCoinTextureString(GetMoney()))

    local dimHex = BUI.Hex(Painter.Color('skinLabel'))
    local headerIndex, rowIndex, y = 0, 0, 0
    local pending = {}
    for listIndex = 1, C_CurrencyInfo.GetCurrencyListSize() do
        local info = C_CurrencyInfo.GetCurrencyListInfo(listIndex)
        if info and info.isHeader then
            while #pending > 0 and pending[#pending].currencyListDepth >= info.currencyListDepth do pending[#pending] = nil end
            info.listIndex = listIndex
            if info.isHeaderExpanded then
                pending[#pending + 1] = info
            elseif searchText == '' then
                headerIndex, y = FlushHeaders(pending, headerIndex, y)
                headerIndex, y = AddHeader(headerIndex, y, info)
            end
        elseif info and (searchText == '' or info.name:lower():find(searchText, 1, true))
            and not (hideUnused and IsUnused(info)) then
            headerIndex, y = FlushHeaders(pending, headerIndex, y)
            rowIndex = rowIndex + 1
            local row = PoolGet(rowPool, rowIndex, CreateRow, panel.child)
            FillRow(row, info, listIndex, dimHex)
            PlaceRow(row, y)
            y = y + ROW_H + ROW_GAP
        end
    end

    PoolHideFrom(headerPool, headerIndex + 1)
    PoolHideFrom(rowPool, rowIndex + 1)
    panel.child:SetHeight(math.max(1, y))
    panel.emptyText:SetShown(rowIndex == 0 and headerIndex == 0)
    panel.emptyText:SetText(searchText ~= '' and 'No matching currencies.' or 'No currencies.')
end

local QueueRefresh = BUI.Dispatcher.New(RefreshContent)

local EVENTS = {
    CURRENCY_DISPLAY_UPDATE = QueueRefresh,
    PLAYER_MONEY = QueueRefresh,
    ACCOUNT_CHARACTER_CURRENCY_DATA_RECEIVED = QueueRefresh,
}

slide = BUI.SlidePanel.New({
    skin = 'currencyManager',
    width = PANEL_W,
    hiddenX = -PANEL_W,
    panel = function() return panel end,
    build = BuildPanel,
    onOpen = function()
        for event, handler in pairs(EVENTS) do BUI.Events:Register(event, 'CurrencyManager', handler) end
        ListWarbandCurrencies()
        C_CurrencyInfo.RequestCurrencyDataForAccountCharacters()
        RefreshContent()
        panel.scroll:SetVerticalScroll(0)
    end,
    onClose = function()
        for event in pairs(EVENTS) do BUI.Events:Unregister(event, 'CurrencyManager') end
        if Warband.fitted and TokenFramePopup:IsShown() then TokenFramePopup:Hide() end
    end,
})

function BUI.CurrencyManager.Toggle()
    slide.Toggle()
end

function BUI.CurrencyManager.SheetAction()
    if not Skin.IsSkinEnabled('currencyManager') or not Warband.Linked() then return end
    local shown = TokenFrame:IsVisible()
    if slide.IsOpen() then
        if shown then return 'click', Warband.Tab(CHARACTER_FRAME_TAB.Character) end
        return
    end
    if shown then return end
    ListWarbandCurrencies()
    Warband.Fit()
    return 'click', Warband.Tab(CHARACTER_FRAME_TAB.Currency)
end

function BUI.CurrencyManager.LeaveAction()
    if not Warband.Linked() or not TokenFrame:IsVisible() then return end
    return 'click', Warband.Tab(CHARACTER_FRAME_TAB.Character)
end

TokenFrame:HookScript('OnShow', Warband.Defer)
TokenFrame:HookScript('OnHide', function()
    if Warband.Linked() then Warband.Fit() else Warband.Unfit() end
    Warband.Defer()
end)
CurrencyTransferMenu:HookScript('OnShow', Warband.OnTransferShown)
CurrencyTransferMenu:HookScript('OnHide', Warband.Release)
hooksecurefunc(CurrencyTransferMenu, 'SetPoint', Warband.KeepTransfer)
Skin.OnToggle('characterFrame', function(enabled)
    if not enabled then Warband.Unfit() end
end)

context.OnDisable(function() slide.Close(true) end)
