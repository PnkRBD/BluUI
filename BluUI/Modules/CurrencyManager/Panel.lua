local _, BUI = ...

local Currency = BUI.CurrencyManager
local Transfer = Currency.Transfer
local Skin = BUI.Skinning
local Kit = Skin.KitWindow
local Painter = BUI.Painter
local PoolGet, PoolHideFrom = BUI.Tools.PoolGet, BUI.Tools.PoolHideFrom
local Tinted = WrapTextInColorCode
local Pixel = BUI.Pixel
local Scale = Pixel.Scale
local BUILib = BUI.BUILibClient

local WIDTH = 360
local ROW = { height = 26, gap = 4, icon = 20 }
local HEADER = { height = 22, arrow = 10, indent = 12 }
local WEEKLY_COLOR = 'ff44bbff'
local ACCOUNT_COLOR = 'ffffd200'

local panel, slide
local rows, headers = {}, {}
local rowCount, headerCount, listHeight = 0, 0, 0
local searchText = ''
local hideUnused = false
local dimColor
local Refresh

local function RefreshFromTop()
	Refresh()
	panel.scroll:SetVerticalScroll(0)
end

local function LinkInChat(index)
	local link = C_CurrencyInfo.GetCurrencyListLink(index)
	if ChatFrameUtil.InsertLink(link) then return end
	local editBox = ChatFrameUtil.ChooseBoxForSend()
	if BUI.Tools.IsChatHeaderSecret(editBox) then return end
	ChatFrameUtil.ActivateChat(editBox)
	editBox:Insert(link)
end

-- Blizzard's own count only catches up when the bag bar redraws
local function CountTracked(limit)
	local count = 0
	for slot = 1, limit do
		if C_CurrencyInfo.GetBackpackCurrencyInfo(slot) then count = count + 1 end
	end
	return count
end

local function ToggleTracked(info)
	local limit = BackpackTokenFrame:GetMaxTokensWatched()
	if not info.isShowInBackpack and CountTracked(limit) >= limit then
		UIErrorsFrame:AddMessage(TOO_MANY_WATCHED_TOKENS:format(limit), 1, 0.1, 0.1, 1)
		return
	end
	C_CurrencyInfo.SetCurrencyBackpack(info.index, not info.isShowInBackpack)
	Refresh()
end

local function ToggleUnused(info)
	C_CurrencyInfo.SetCurrencyUnused(info.index, not info.isTypeUnused)
	Refresh()
end

local function ShowRowMenu(info)
	local items = { { title = true, text = info.name } }
	-- can't track what only your alts have
	if info.discovered then
		table.insert(items, { text = 'Track on Backpack', checked = info.isShowInBackpack, callback = function() ToggleTracked(info) end })
		table.insert(items, { text = 'Mark as Unused', checked = info.isTypeUnused, callback = function() ToggleUnused(info) end })
	end
	table.insert(items, { separator = true })
	table.insert(items, { text = 'Link in Chat', callback = function() LinkInChat(info.index) end })
	Skin.ContextMenu(items, { atCursor = true, width = 240 })
end

local function RowEnter(row)
	-- the transfer window is on the right
	if CurrencyTransferMenu:IsShown() then
		GameTooltip:SetOwner(row, 'ANCHOR_NONE')
		GameTooltip:SetPoint('TOPRIGHT', row, 'TOPLEFT', -6, 0)
	else
		GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
	end
	GameTooltip:SetCurrencyToken(row.info.index)
	if row.info.isAccountTransferable then Transfer.AddHolders(row.info.currencyID) end
	GameTooltip:Show()
end

local function RowClick(row, button)
	GameTooltip:Hide()
	if button == 'RightButton' then
		ShowRowMenu(row.info)
	elseif row.info.isAccountTransferable then
		Transfer.AfterClick(row)
	end
end

local function NewRow(parent)
	local row = CreateFrame('Button', nil, parent)
	row:SetHeight(Scale(ROW.height))
	row:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('OnLeave', GameTooltip_Hide)
	row:SetScript('OnClick', RowClick)
	BUI.SecureRelay.Attach(row, { action = Transfer.RowAction, fresh = true })
	Skin.CardRow(row)

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Scale(ROW.icon), Scale(ROW.icon))
	row.icon:SetPoint('LEFT', Scale(5), 0)
	Skin.SquareIcon(row, row.icon)

	row.amount = Kit:Text(row, '', 11, 'skinText')
	row.amount:SetPoint('RIGHT', Scale(-8), 0)
	row.amount:SetJustifyH('RIGHT')

	row.warband = row:CreateTexture(nil, 'OVERLAY')
	row.warband:SetSize(Scale(18), Scale(18))
	row.warband:SetPoint('RIGHT', row.amount, 'LEFT', Scale(-8), 0)
	row.warband:SetAtlas('warbands-transferable-icon')

	-- quality colored, so a theme change has to leave this one alone
	row.name = row:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(row.name, 11, BUILib.Font, '')
	row.name:SetPoint('LEFT', row.icon, 'RIGHT', Scale(8), 0)
	row.name:SetPoint('RIGHT', row.warband, 'LEFT', Scale(-8), 0)
	row.name:SetJustifyH('LEFT')
	row.name:SetWordWrap(false)
	return row
end

-- the game remembers what's folded, their own tab shows the same
local function ToggleHeader(header)
	C_CurrencyInfo.ExpandCurrencyList(header.info.index, not header.info.isHeaderExpanded)
	Refresh()
end

local function NewHeader(parent)
	local header = Skin.CreateListHeader(parent, HEADER.height)
	header.arrow = header:CreateTexture(nil, 'OVERLAY')
	header.arrow:SetTexture(BUILib.GetLibMedia('dropdown'))
	header.arrow:SetSize(Scale(HEADER.arrow), Scale(HEADER.arrow))
	Painter.Tint(header.arrow, 'skinLabel')
	header.text:ClearAllPoints()
	header.text:SetPoint('LEFT', header.arrow, 'RIGHT', Scale(6), 0)
	header:EnableMouse(true)
	header:SetScript('OnMouseUp', ToggleHeader)
	header:SetScript('OnEnter', function() header:SetAlpha(0.85) end)
	header:SetScript('OnLeave', function() header:SetAlpha(1) end)
	return header
end

local function AddToList(frame, height)
	frame:ClearAllPoints()
	frame:SetPoint('TOPLEFT', 0, -listHeight)
	frame:SetPoint('TOPRIGHT', 0, -listHeight)
	frame:Show()
	listHeight = listHeight + height + ROW.gap
end

local function AddHeaders(waiting)
	for _, info in ipairs(waiting) do
		headerCount = headerCount + 1
		local header = PoolGet(headers, headerCount, NewHeader, panel.child)
		header.info = info
		header:SetTitle(info.name)
		header.arrow:SetRotation(info.isHeaderExpanded and 0 or math.pi / 2)
		header.arrow:SetPoint('LEFT', Scale(HEADER.indent * info.currencyListDepth), 0)
		AddToList(header, HEADER.height)
	end
	wipe(waiting)
end

local function AmountText(info)
	local text = BreakUpLargeNumbers(info.quantity)
	if info.maxQuantity > 0 then
		text = text .. ' ' .. Tinted('/', dimColor) .. ' ' .. BreakUpLargeNumbers(info.maxQuantity)
	end
	if info.canEarnPerWeek and info.maxWeeklyQuantity > 0 then
		local earned, limit = BreakUpLargeNumbers(info.quantityEarnedThisWeek), BreakUpLargeNumbers(info.maxWeeklyQuantity)
		text = text .. '  ' .. Tinted(('(%s/%s wk)'):format(earned, limit), WEEKLY_COLOR)
	end
	return text
end

local function AddRow(info)
	rowCount = rowCount + 1
	local row = PoolGet(rows, rowCount, NewRow, panel.child)
	row.info = info
	row.icon:SetTexture(info.iconFileID)
	row.amount:SetText(AmountText(info))

	local name = info.name
	if info.isAccountWide then
		name = name .. '  ' .. Tinted('[', dimColor) .. Tinted('A', ACCOUNT_COLOR) .. Tinted(']', dimColor)
	end
	local color = ITEM_QUALITY_COLORS[info.quality]
	row.name:SetText(name)
	row.name:SetTextColor(color.r, color.g, color.b)
	row.name:SetAlpha(info.isTypeUnused and 0.5 or 1)

	-- faded when moving it costs you some
	row.warband:SetShown(info.isAccountTransferable)
	row.warband:SetAlpha((info.transferPercentage or 100) < 100 and 0.55 or 1)
	AddToList(row, ROW.height)
end

local function IsUnused(info)
	if info.isTypeUnused then return true end
	if info.quantity > 0 then return false end
	return not (info.isAccountTransferable and Transfer.HeldElsewhere(info.currencyID))
end

local function IsWanted(info)
	if searchText ~= '' and not info.name:lower():find(searchText, 1, true) then return false end
	return not (hideUnused and IsUnused(info))
end

local function FillList()
	-- open headings wait here until a row under them turns up
	local waiting = {}
	for index = 1, C_CurrencyInfo.GetCurrencyListSize() do
		-- alt currencies come back empty until the game has their data
		local info = C_CurrencyInfo.GetCurrencyListInfo(index)
		if info then info.index = index end

		if info and info.isHeader then
			while #waiting > 0 and waiting[#waiting].currencyListDepth >= info.currencyListDepth do table.remove(waiting) end
			if info.isHeaderExpanded then
				table.insert(waiting, info)
			elseif searchText == '' then
				table.insert(waiting, info)
				AddHeaders(waiting)
			end
		elseif info and IsWanted(info) then
			AddHeaders(waiting)
			AddRow(info)
		end
	end
end

local function ShowMoney()
	panel.money:SetText(C_CurrencyInfo.GetCoinTextureString(GetMoney()))
end

Refresh = function()
	if not panel:IsShown() then return end
	ShowMoney()
	dimColor = 'ff' .. BUI.Hex(Painter.Color('skinLabel'))
	rowCount, headerCount, listHeight = 0, 0, 0
	FillList()

	PoolHideFrom(headers, headerCount + 1)
	PoolHideFrom(rows, rowCount + 1)
	panel.child:SetHeight(math.max(1, listHeight))
	panel.emptyText:SetShown(listHeight == 0)
	panel.emptyText:SetText(searchText ~= '' and 'No matching currencies.' or 'No currencies.')
end

local function PaintHideButton(text)
	if hideUnused then
		text:SetTextColor(BUILib.Colors.GetAccent())
	else
		text:SetTextColor(Painter.Color('skinLabel'))
	end
end

local function AddHideButton(wallet, label)
	local button = CreateFrame('Button', nil, wallet)
	button:SetPoint('LEFT', label, 'RIGHT', Scale(14), 0)
	button:SetSize(Scale(90), Scale(20))
	local text = Kit:Text(button, 'Hide Unused', 11, PaintHideButton)
	text:SetPoint('LEFT')
	button:SetScript('OnEnter', function() text:SetAlpha(0.85) end)
	button:SetScript('OnLeave', function() text:SetAlpha(1) end)
	button:SetScript('OnClick', function()
		hideUnused = not hideUnused
		PaintHideButton(text)
		RefreshFromTop()
	end)
end

local function AddWallet()
	local wallet = CreateFrame('Frame', nil, panel, 'BackdropTemplate')
	wallet:SetPoint('TOPLEFT', Scale(12), Scale(-78))
	wallet:SetPoint('TOPRIGHT', Scale(-12), Scale(-78))
	wallet:SetHeight(Scale(28))
	Painter.Custom(wallet, Skin.PaintPanelBackdrop)

	local label = Kit:Text(wallet, 'Wallet', 11, 'skinLabel')
	label:SetPoint('LEFT', Scale(8), 0)
	AddHideButton(wallet, label)

	panel.money = Kit:Text(wallet, '', 12, 'skinText')
	panel.money:SetPoint('RIGHT', Scale(-8), 0)
	panel.money:SetJustifyH('RIGHT')
end

local function BuildPanel()
	panel = Skin.CreatePanelWindow('Currency', function() slide.Close(true) end)
	Currency.panel = panel
	BUI.SecureRelay.Attach(panel.titleBar.closeBtn.frame, { action = Currency.LeaveAction, fresh = true })

	local searchBox = Skin.CreateSearchBox(panel, WIDTH - 24, function(text)
		searchText = text
		RefreshFromTop()
	end)
	searchBox:SetPoint('TOPLEFT', Scale(12), Scale(-44))
	AddWallet()

	local area, scroll, child = Skin.CreateListArea(panel, 114, ROW.height)
	panel.scroll, panel.child = scroll, child
	panel.emptyText = Skin.CreateEmptyText(panel, area)
end

local QueueRefresh = BUI.Dispatcher.New(Refresh)

local EVENTS = {
	CURRENCY_DISPLAY_UPDATE = QueueRefresh,
	ACCOUNT_CHARACTER_CURRENCY_DATA_RECEIVED = QueueRefresh,
	PLAYER_MONEY = ShowMoney,
}

slide = BUI.SlidePanel.New({
	skin = 'currencyManager',
	width = WIDTH,
	hiddenX = -WIDTH,
	panel = function() return panel end,
	build = BuildPanel,
	onOpen = function()
		for event, handler in pairs(EVENTS) do BUI.Events:Register(event, 'CurrencyManager', handler) end
		Transfer.ListWarband()
		C_CurrencyInfo.RequestCurrencyDataForAccountCharacters()
		RefreshFromTop()
	end,
	onClose = function()
		BUI.Events:UnregisterAll('CurrencyManager')
		Transfer.HidePopup()
	end,
})
Currency.slide = slide
Currency.Toggle = slide.Toggle
