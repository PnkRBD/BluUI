local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Widget = BUILib.Widget
local Controls = BUILib.Controls
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local TAB = { buy = 1, buyback = 2, bulk = 3 }
local WIDTH = 480
local ROW = { height = 40, step = 42, icon = 32 }
local COST_ICON = 14
local MOST_AT_ONCE = 200
local BUY_DELAY = 0.2
local MONEY = 0
local COLORS = { short = { 0.9, 0.3, 0.3 }, cost = { 0.8, 0.8, 0.8 }, price = { 0.65, 0.65, 0.65 } }
local BLOCKED = { controls = 0.4, text = 0.6 }
local EVENT_KEY = 'Skinning.Merchant.Live'
local LIVE_EVENTS = { 'MERCHANT_UPDATE', 'BAG_UPDATE_DELAYED', 'PLAYER_MONEY', 'CURRENCY_DISPLAY_UPDATE' }
local REPAIR_EVENTS = { 'UPDATE_INVENTORY_DURABILITY', 'GUILDBANK_UPDATE_MONEY', 'GUILDBANK_UPDATE_WITHDRAWMONEY' }

local TYPE_FILTERS = {
	{ label = 'All' },
	{ label = 'Weapons', classID = 2 },
	{ label = 'Armor', classID = 4 },
	{ label = 'Consumables', classID = 0 },
	{ label = 'Bags', classID = 1 },
	{ label = 'Gems', classID = 3 },
	{ label = 'Recipes', classID = 9 },
	{ label = 'Trade Goods', classID = 7 },
	{ label = 'Reagents', classID = 5 },
	{ label = 'Mounts', classID = 15, subclassID = 5 },
	{ label = 'Misc', classID = 15, skippedSubclassID = 5 },
}

local context = Skin.Define('merchant', {
	name = 'Merchant',
	description = 'Replaces the default vendor window with a dark, searchable frame featuring bulk buy and type filters.',
	icon = 'Interface\\Icons\\INV_Misc_Coin_01',
})

local window
local pages = {}
local activeTab, typeFilter, searchText = TAB.buy, TYPE_FILTERS[1], ''
local isListNew = true
local owned = {}

local function PassesType(index)
	if not typeFilter.classID then return true end
	local itemID = GetMerchantItemID(index)
	if not itemID then return false end
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
	if classID ~= typeFilter.classID then return false end
	if typeFilter.subclassID then return subclassID == typeFilter.subclassID end
	return subclassID ~= typeFilter.skippedSubclassID
end

local function PassesSearch(name)
	return name:lower():find(searchText, 1, true) ~= nil
end

local function CountOwned(cost)
	if cost.currencyID then
		local currency = C_CurrencyInfo.GetCurrencyInfo(cost.currencyID)
		return currency and currency.quantity or 0
	end
	if cost.itemID then return C_Item.GetItemCount(cost.itemID, false, false, true) end
	return GetMoney()
end

local function Left(budget, cost)
	budget[cost.key] = budget[cost.key] or CountOwned(cost)
	return budget[cost.key]
end

local function MostUnits(item, budget)
	if item.isLocked then return 0 end
	local units = item.stock
	for _, cost in ipairs(item.costs) do units = math.min(units, math.floor(Left(budget, cost) / cost.amount)) end
	return math.max(0, units)
end

local function Spend(item, budget, units)
	for _, cost in ipairs(item.costs) do budget[cost.key] = budget[cost.key] - cost.amount * units end
end

local function ReadCosts(item, info)
	local stack = math.max(1, info.stackCount)
	if not info.hasExtendedCost then
		item.stock = info.numAvailable < 0 and math.huge or info.numAvailable * stack
		if info.price > 0 then item.costs[1] = { key = MONEY, amount = info.price / stack } end
		return
	end

	item.stock = info.numAvailable < 0 and math.huge or info.numAvailable
	if info.price > 0 then item.costs[1] = { key = MONEY, amount = info.price } end
	for costIndex = 1, GetMerchantItemCostInfo(item.index) do
		local texture, amount, link = GetMerchantItemCostItem(item.index, costIndex)
		local currencyID = link and tonumber(link:match('currency:(%d+)'))
		local itemID = link and not currencyID and tonumber(link:match('item:(%d+)'))
		if amount and amount > 0 and (currencyID or itemID) then
			-- items count down from zero so they never share a key with a currency
			table.insert(item.costs, { key = currencyID or -itemID, amount = amount, currencyID = currencyID, itemID = itemID, texture = texture, link = link })
		end
	end
end

local function ReadItem(index, info)
	local item = {
		index = index, name = info.name, texture = info.texture, price = info.price, numAvailable = info.numAvailable,
		isLocked = not info.isPurchasable, isUsable = info.isUsable, hasExtendedCost = info.hasExtendedCost,
		color = { Skin.QualityColor(GetMerchantItemID(index)) }, costs = {},
	}
	ReadCosts(item, info)
	item.limit = MostUnits(item, owned)
	return item
end

local function VendorItems()
	wipe(owned)
	local items = {}
	for index = 1, GetMerchantNumItems() do
		local info = C_MerchantFrame.GetItemInfo(index)
		if info.name and PassesType(index) and PassesSearch(info.name) then table.insert(items, ReadItem(index, info)) end
	end
	return items
end

local function BuybackItems()
	local items = {}
	for index = 1, GetNumBuybackItems() do
		local name, texture, price = GetBuybackItemInfo(index)
		if name and PassesSearch(name) then
			local link = GetBuybackItemLink(index)
			local itemID = link and tonumber(link:match('item:(%d+)'))
			table.insert(items, { index = index, name = name, texture = texture, price = price, color = { Skin.QualityColor(itemID) } })
		end
	end
	return items
end

local function Text(parent, size, role)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUILib.Font, '')
	Painter.Text(text, role)
	return text
end

local function ShowLink(label)
	if not label.link then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
	GameTooltip:SetHyperlink(label.link)
	GameTooltip:Show()
end

local function IconLabel(parent, fontSize)
	local label = CreateFrame('Frame', nil, parent)
	label:SetSize(Scale(COST_ICON + 30), Scale(COST_ICON + 4))
	label:EnableMouse(true)
	label.icon = label:CreateTexture(nil, 'ARTWORK')
	label.icon:SetSize(Scale(COST_ICON), Scale(COST_ICON))
	label.icon:SetPoint('LEFT')
	Skin.CropIcon(label.icon)

	label.amount = Text(label, fontSize, 'skinText')
	label.amount:SetPoint('LEFT', label.icon, 'RIGHT', Scale(2), 0)
	label:SetScript('OnEnter', ShowLink)
	label:SetScript('OnLeave', GameTooltip_Hide)
	return label
end

local function PaintText(text, color)
	text:SetTextColor(color[1], color[2], color[3], 1)
end

local function PaintCost(label, cost)
	label.icon:SetTexture(cost.texture)
	label.amount:SetText(cost.amount)
	PaintText(label.amount, Left(owned, cost) < cost.amount and COLORS.short or COLORS.cost)
	label.link = cost.link
	label:Show()
end

local function ShowCosts(row, item)
	local shown, previous = 0, nil
	for _, cost in ipairs(item.costs) do
		-- money has no icon, that one is in the price already
		if cost.texture then
			shown = shown + 1
			row.costs[shown] = row.costs[shown] or IconLabel(row, 10)
			local label = row.costs[shown]
			PaintCost(label, cost)
			label:SetAlpha(item.limit > 0 and 1 or BLOCKED.text)
			label:ClearAllPoints()
			if previous then
				label:SetPoint('LEFT', previous, 'RIGHT', Scale(6), 0)
			elseif row.priceText:GetText() ~= '' then
				label:SetPoint('LEFT', row.priceText, 'RIGHT', Scale(6), 0)
			else
				label:SetPoint('LEFT', row.iconBorder, 'RIGHT', Scale(8), Scale(-8))
			end
			previous = label
		end
	end
	BUI.Tools.PoolHideFrom(row.costs, shown + 1)
end

local function ShowCurrencies()
	local shown, previous = 0, nil
	local currencies = activeTab ~= TAB.buyback and C_MerchantFrame.GetMerchantCurrencies() or {}
	table.sort(currencies)
	for _, currencyID in ipairs(currencies) do
		shown = shown + 1
		local label = window.currencies[shown]
		if not label then
			label = IconLabel(window, 11)
			label:SetFrameLevel(window:GetFrameLevel() + 10)
			window.currencies[shown] = label
		end

		local currency = C_CurrencyInfo.GetCurrencyInfo(currencyID)
		label.icon:SetTexture(currency.iconFileID)
		label.link = C_CurrencyInfo.GetCurrencyLink(currencyID)
		label.amount:SetText(currency.quantity)
		label.amount:SetWidth(0)
		label:SetWidth(Scale(COST_ICON + 5 + label.amount:GetStringWidth()))
		label:ClearAllPoints()
		if previous then
			label:SetPoint('LEFT', previous, 'RIGHT', Scale(12), 0)
		else
			label:SetPoint('BOTTOMLEFT', window, 'BOTTOMLEFT', Scale(16), Scale(36))
		end
		label:Show()
		previous = label
	end
	BUI.Tools.PoolHideFrom(window.currencies, shown + 1)
end

local function PaintRow(row, item)
	local isBlocked = item.limit <= 0
	local red, green, blue = unpack(item.color)
	if isBlocked then
		row.nameText:SetTextColor(Painter.Color('skinLabel'))
		row.iconBorder:SetBackdropBorderColor(0.5, 0.15, 0.15, 1)
	elseif not item.isUsable then
		row.nameText:SetTextColor(red * 0.7, green * 0.7, blue * 0.7, 1)
		row.iconBorder:SetBackdropBorderColor(red, green, blue, 0.5)
	else
		row.nameText:SetTextColor(red, green, blue, 1)
		row.iconBorder:SetBackdropBorderColor(red, green, blue, 1)
	end

	row.icon:SetDesaturated(isBlocked)
	PaintText(row.priceText, GetMoney() < item.price and COLORS.short or COLORS.price)
	row.priceText:SetAlpha(isBlocked and BLOCKED.text or 1)
	row.stepper:SetAlpha(isBlocked and BLOCKED.controls or 1)
	row.button:SetAlpha(isBlocked and BLOCKED.controls or 1)
end

local purchases = {}
local isPurchasing = false

local function PurchaseNext()
	local purchase = table.remove(purchases, 1)
	if not purchase or not window:IsShown() then
		wipe(purchases)
		isPurchasing = false
		return
	end
	BuyMerchantItem(purchase.index, purchase.count)
	C_Timer.After(BUY_DELAY, PurchaseNext)
end

local function Enqueue(item, units)
	local most = item.hasExtendedCost and 1 or math.max(1, GetMerchantItemMaxStack(item.index))
	while units > 0 do
		local count = math.min(units, most)
		table.insert(purchases, { index = item.index, count = count })
		units = units - count
	end
end

local function StartPurchases()
	if isPurchasing or not purchases[1] then return end
	isPurchasing = true
	PurchaseNext()
end

local function Warn(text)
	UIErrorsFrame:AddMessage(text, RED_FONT_COLOR:GetRGB())
end

-- the red line in the tooltip says what's missing
local function MissingRequirement(index)
	local tooltip = C_TooltipInfo.GetMerchantItem(index)
	for lineIndex, line in ipairs(tooltip and tooltip.lines or {}) do
		local color = line.leftColor
		local isRed = color and color.r > 0.9 and color.g < 0.3 and color.b < 0.3
		if lineIndex > 1 and isRed and line.leftText and line.leftText ~= '' then return line.leftText end
	end
end

local function LimitText(item)
	if item.isLocked then return MissingRequirement(item.index) or 'This item is locked.' end
	if item.numAvailable == 0 then return 'Sold out.' end
	if item.limit > MOST_AT_ONCE then return ('Up to %d at a time.'):format(MOST_AT_ONCE) end
	if item.limit < 1 then return "You can't afford this." end
	if item.limit == item.stock then return ('Only %d left.'):format(item.limit) end
	return ('You can only afford %d.'):format(item.limit)
end

local function BuyRow(row)
	local item = row.item
	if not item then return end
	-- a number still being typed counts too
	local valueBox = Widget.Unwrap(row.stepper).valueBox
	if valueBox:HasFocus() then valueBox:ClearFocus() end

	item.limit = MostUnits(item, {})
	if item.limit < math.max(1, row.count) then Warn(LimitText(item)) end
	local units = math.min(row.count, item.limit)
	if units < 1 then return end
	Enqueue(item, units)
	StartPurchases()
end

local function BuyAll()
	local budget, isShort = {}, false
	for _, row in ipairs(pages[TAB.bulk].rows) do
		if row:IsShown() and row.count > 0 and row.item and not row.item.isLocked then
			local units = math.min(row.count, MostUnits(row.item, budget))
			isShort = isShort or units < row.count
			if units > 0 then
				Spend(row.item, budget, units)
				Enqueue(row.item, units)
			end
		end
	end
	if isShort then Warn('Not enough for all of it, buying what you can afford.') end
	StartPurchases()
end

-- from the last one back, and it stops when the list won't get shorter
local function BuybackAll()
	local previousCount = math.huge
	local function BuybackNext()
		local count = GetNumBuybackItems()
		if not window:IsShown() or count == 0 or count >= previousCount or not GetBuybackItemInfo(count) then return end
		previousCount = count
		BuybackItem(count)
		C_Timer.After(BUY_DELAY, BuybackNext)
	end
	BuybackNext()
end

local function ListRow(parent, nameRight, GetLink, FillTip)
	local row = Skin.CreateListRow(parent, ROW.height, ROW.icon)
	row.nameText:SetPoint('RIGHT', row, 'RIGHT', Scale(-nameRight), 0)
	row:HookScript('OnClick', function()
		local link = row.item and GetLink(row.item.index)
		if not link then return end
		if IsModifiedClick('DRESSUP') then
			DressUpLink(link)
		elseif IsModifiedClick('CHATLINK') then
			ChatFrameUtil.InsertLink(link)
		end
	end)
	row:HookScript('OnEnter', function()
		if not row.item then return end
		GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
		FillTip(row.item.index)
		GameTooltip:Show()
	end)
	return row
end

local function RowButton(row, width, text, onClick)
	row.button = Skin.SmallButton(row, width, 22, text)
	row.button:SetPoint('RIGHT', row, 'RIGHT', Scale(-8), 0)
	row.button:SetScript('OnClick', onClick)
end

local function NewVendorRow(parent)
	local row = ListRow(parent, 170, GetMerchantItemLink, function(index) GameTooltip:SetMerchantItem(index) end)
	row.costs, row.count = {}, 0
	row.stockText = Text(row, 9, 'skinLabel')
	row.stockText:SetPoint('LEFT', row.nameText, 'RIGHT', Scale(4), 0)
	RowButton(row, 48, 'Buy', function() BuyRow(row) end)

	row.stepper = Controls.Stepper(row, 0, 0, MOST_AT_ONCE, 1, function(value) row.count = value end, 75, 22)
	row.stepper:ClearAllPoints()
	row.stepper:SetPoint('RIGHT', row.button, 'LEFT', Scale(-6), 0)
	row.OnLimit = function()
		if row.item then Warn(LimitText(row.item)) end
	end
	return row
end

local function NewBuybackRow(parent)
	local row = ListRow(parent, 80, GetBuybackItemLink, function(index) GameTooltip:SetBuybackItem(index) end)
	RowButton(row, 62, 'Buyback', function()
		if row.item then BuybackItem(row.item.index) end
	end)
	return row
end

local function PriceText(item)
	if item.price > 0 then return C_CurrencyInfo.GetCoinTextureString(item.price) end
	return item.hasExtendedCost and '' or 'Free'
end

local function ShowVendorItem(row, item, isSameItem)
	local least = activeTab == TAB.bulk and 0 or 1
	if not isSameItem then
		row.count = least
		row.stepper:SetValue(least)
	end
	row.stepper:SetMax(math.clamp(item.limit, least, MOST_AT_ONCE), row.OnLimit)
	PaintRow(row, item)
	row.stockText:SetText('x' .. item.numAvailable)
	row.stockText:SetShown(item.numAvailable > 0)
	ShowCosts(row, item)
end

local function ShowBuybackItem(row, item)
	PaintText(row.nameText, item.color)
	row.iconBorder:SetBackdropBorderColor(unpack(item.color))
end

local function ShowList(page, items)
	for index, item in ipairs(items) do
		local row = BUI.Tools.PoolGet(page.rows, index, page.NewRow, page.child)
		row:ClearAllPoints()
		row:SetPoint('TOPLEFT', 0, Scale(-(index - 1) * ROW.step))
		row:SetPoint('RIGHT')
		row.icon:SetTexture(item.texture)
		row.nameText:SetText(item.name)
		row.priceText:SetText(PriceText(item))

		local isSameItem = row.item and row.item.index == item.index
		row.item = item
		page.ShowItem(row, item, isSameItem)
		row:Show()
	end
	BUI.Tools.PoolHideFrom(page.rows, #items + 1)
	page.child:SetHeight(Scale(math.max(1, #items * ROW.step)))
end

local function RestoreScroll(scroll)
	if isListNew then
		scroll:SetVerticalScroll(0)
		return
	end
	local offset = scroll:GetVerticalScroll()
	C_Timer.After(0, function()
		local most = math.max(0, scroll:GetScrollChild():GetHeight() - scroll:GetHeight())
		scroll:SetVerticalScroll(math.min(offset, most))
	end)
end

local function RefreshRepair()
	local canRepair = CanMerchantRepair() and activeTab == TAB.buy
	local canGuildRepair = canRepair and IsInGuild() and CanGuildBankRepair()
	window.repairAll:SetShown(canRepair)
	window.guildRepair:SetShown(canGuildRepair)
	if canRepair then
		local cost, isDamaged = GetRepairAllCost()
		local repairAll = Widget.Unwrap(window.repairAll)
		repairAll:SetText(isDamaged and 'Repair All  ' .. C_CurrencyInfo.GetCoinTextureString(cost) or 'Repair All')
		repairAll:SetEnabled(isDamaged and GetMoney() >= cost)
		if canGuildRepair then
			-- below zero is no limit
			local allowance = GetGuildBankWithdrawMoney()
			Widget.Unwrap(window.guildRepair):SetEnabled(isDamaged and (allowance < 0 or allowance >= cost))
		end
	end

	local hasJunk = C_MerchantFrame.IsSellAllJunkEnabled() and C_MerchantFrame.GetNumJunkItems() > 0
	window.sellJunk:SetShown(hasJunk)
	if not hasJunk then return end
	local neighbor = canGuildRepair and window.guildRepair or canRepair and window.repairAll or pages[activeTab].footer
	window.sellJunk:ClearAllPoints()
	if neighbor then
		window.sellJunk:SetPoint('RIGHT', neighbor, 'LEFT', Scale(-6), 0)
	else
		window.sellJunk:SetPoint('BOTTOMRIGHT', Scale(-12), Scale(14))
	end
end

local function EmptyText()
	if activeTab == TAB.buyback then return 'No buyback items.' end
	if searchText ~= '' or typeFilter.classID then return 'No matching items.' end
	return 'This vendor has no items.'
end

local function ShowPage()
	for tab, page in ipairs(pages) do
		page.panel:SetShown(tab == activeTab)
		if page.footer then page.footer:SetShown(tab == activeTab) end
	end
end

local function Refresh()
	if not window:IsShown() then return end
	window.titleText:SetText(UnitName('npc') or 'Merchant')
	window.moneyText:SetText(C_CurrencyInfo.GetCoinTextureString(GetMoney()))
	ShowPage()
	RefreshRepair()
	ShowCurrencies()

	local page = pages[activeTab]
	local items = page.GetItems()
	ShowList(page, items)
	RestoreScroll(page.scroll)
	isListNew = false
	window.countText:SetText(#items .. ' items')
	window.emptyText:SetShown(#items == 0)
	window.emptyText:SetText(EmptyText())
end

local function RefreshFromTop()
	isListNew = true
	Refresh()
end

local function AddPage(tab, page)
	page.rows = {}
	page.panel = CreateFrame('Frame', nil, window.content)
	page.panel:SetAllPoints()
	page.scroll, page.child = Skin.CreateScrollArea(page.panel, ROW.height, 8)
	pages[tab] = page
end

local function LootFilters()
	local filters = {}
	local numSpecs = GetNumSpecializations()
	for spec = 1, numSpecs do
		local _, name = C_SpecializationInfo.GetSpecializationInfo(spec)
		if name then table.insert(filters, { label = name, filter = LE_LOOT_FILTER_SPEC1 + spec - 1 }) end
	end
	if numSpecs > 0 then table.insert(filters, { label = ALL_SPECS, filter = LE_LOOT_FILTER_CLASS }) end
	table.insert(filters, { label = ITEM_BIND_ON_EQUIP, filter = LE_LOOT_FILTER_BOE })
	table.insert(filters, { label = ALL, filter = LE_LOOT_FILTER_ALL })
	return filters
end

local function AddFilters()
	window.searchBox = Skin.CreateSearchBox(window, 150, function(text)
		searchText = text
		RefreshFromTop()
	end)
	window.searchBox:SetPoint('TOPLEFT', Scale(12), Scale(-74))

	window.typeDropdown = Skin.CreateDropdown(window, TYPE_FILTERS, function(filter)
		typeFilter = filter
		RefreshFromTop()
	end, 140)
	window.typeDropdown:SetPoint('LEFT', window.searchBox, 'RIGHT', Scale(6), 0)

	window.lootDropdown = Skin.CreateDropdown(window, LootFilters(), function(choice)
		SetMerchantFilter(choice.filter)
		RefreshFromTop()
	end, 140)
	window.lootDropdown:SetPoint('LEFT', window.typeDropdown, 'RIGHT', Scale(6), 0)
	window.lootDropdown.label:SetText(ALL)
end

local function FooterButton(text, width, onClick)
	local button = Controls.Button(window, text, width, onClick)
	button:SetPoint('BOTTOMRIGHT', Scale(-12), Scale(14))
	button:SetFrameLevel(window:GetFrameLevel() + 10)
	return button
end

local function BuildWindow()
	if window then return end
	window = Skin.CreateWindow({
		width = WIDTH, height = 560, title = 'Merchant', onClose = CloseMerchant,
		dbKey = 'merchant', x = Scale(-100), follow = 'MerchantFrame', contentTop = 104, contentBottom = 62,
	})
	window.currencies = {}
	window.countText = Text(window.titleBar, 11, 'skinLabel')
	window.countText:SetPoint('RIGHT', window.titleBar.closeBtn.frame, 'LEFT', Scale(-12), 0)
	window.tabBar = Controls.TabLineBar(window, { 'Buy', 'Buyback', 'Bulk Buy' }, TAB.buy, function(tab)
		activeTab = tab
		RefreshFromTop()
	end, WIDTH - 24)
	window.tabBar:SetPoint('TOPLEFT', Scale(12), Scale(-38))
	AddFilters()

	AddPage(TAB.buy, { NewRow = NewVendorRow, GetItems = VendorItems, ShowItem = ShowVendorItem })
	AddPage(TAB.buyback, {
		NewRow = NewBuybackRow, GetItems = BuybackItems, ShowItem = ShowBuybackItem,
		footer = FooterButton('Buyback All', 100, BuybackAll),
	})
	AddPage(TAB.bulk, {
		NewRow = NewVendorRow, GetItems = VendorItems, ShowItem = ShowVendorItem,
		footer = FooterButton('Buy All', 80, BuyAll),
	})
	window.repairAll = FooterButton('Repair All', 80, function() RepairAllItems(false) end)
	window.guildRepair = FooterButton('Guild Repair', 90, function() RepairAllItems(true) end)
	window.guildRepair:ClearAllPoints()
	window.guildRepair:SetPoint('RIGHT', window.repairAll, 'LEFT', Scale(-6), 0)
	window.sellJunk = FooterButton('Sell Junk', 80, function() C_MerchantFrame.SellAllJunkItems() end)
	window.sellJunk:Hide()

	window.emptyText = Text(window.content, 13, 'skinLabel')
	window.emptyText:SetPoint('CENTER', 0, Scale(20))
	window.moneyText = Text(window, 11, 'skinText')
	window.moneyText:SetPoint('BOTTOMLEFT', Scale(16), Scale(20))
	ShowPage()
end

local RefreshSoon = BUI.Dispatcher.New(Refresh)

local function OpenMerchant(frame)
	Skin.SuppressBlizzardFrame(frame)
	activeTab, typeFilter, searchText = TAB.buy, TYPE_FILTERS[1], ''
	isListNew = true
	window.tabBar:SetSelected(TAB.buy)
	window.searchBox.editBox:SetText('')
	window.searchBox.hint:Show()
	window.typeDropdown.label:SetText(typeFilter.label)
	window:Show()
	window.lootDropdown.label:SetText(ALL)
	SetMerchantFilter(LE_LOOT_FILTER_ALL)
	for _, event in ipairs(LIVE_EVENTS) do BUI.Events:Register(event, EVENT_KEY, RefreshSoon) end
	for _, event in ipairs(REPAIR_EVENTS) do BUI.Events:Register(event, EVENT_KEY, RefreshRepair) end
	C_Timer.After(0, Refresh)
end

-- the next vendor has other items behind the same numbers
local function ForgetItems()
	for _, page in ipairs(pages) do
		for _, row in ipairs(page.rows) do
			row.item = nil
			for _, label in ipairs(row.costs or {}) do label.link = nil end
		end
	end
end

local function CloseMerchantWindow(frame)
	BUI.Events:UnregisterAll(EVENT_KEY)
	if window then window:Hide() end
	Skin.RestoreBlizzardFrame(frame)
	ForgetItems()
end

context.Window('MerchantFrame', {
	skin = BuildWindow,
	show = OpenMerchant,
	install = function(frame)
		frame:HookScript('OnHide', CloseMerchantWindow)
		-- runs right after the currency buttons get made, and turns the mouse back on for long prices
		context.Hook('MerchantFrame_Update', function()
			if frame._buiSuppressActive then Skin.SuppressBlizzardFrame(frame) end
		end)
	end,
	enable = function(frame) Skin.ReserveWidth(frame, Scale(WIDTH), UIParent) end,
})

context.OnDisable(function()
	if window then window:Hide() end
	BUI.Events:UnregisterAll(EVENT_KEY)
	Skin.ReleaseWidth(MerchantFrame)
	Skin.RestoreBlizzardFrame(MerchantFrame)
end)
