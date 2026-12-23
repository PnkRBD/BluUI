local _, BUI = ...

local Skin = BUI.Skinning
local Painter = BUI.Painter

local ROW_ALPHA = { selected = 0.12, hover = 0.08 }
local ICON_HOVER_ALPHA = 0.2
local ROW_INSET = { left = 2, right = 2, top = 1, bottom = 1 }
local SUMMARY_INSET = 1
local BID_COIN_LEFT = -5
local PROGRESS_INSET = -1
local CONTROL_HEIGHT = 22
local NAME_SCALE = 1.2
local CATEGORY_SCALE = 12 / 11
local SEARCHING_SCALE = 1.5
local CATEGORY_LEVELS = { category = 1, subCategory = 2, subSubCategory = 3 }

local PANEL_ART = { 'Background', 'NineSlice' }
local MONEY_ART = { 'MoneyFrameInset', 'MoneyFrameBorder' }
local SELL_TAB_ART = { 'CreateAuctionTabLeft', 'CreateAuctionTabMiddle', 'CreateAuctionTabRight' }
local MULTISELL_ART = { 'Fill', 'Left', 'Right', 'Middle' }
local PROGRESS_ART = { 'DropShadow', 'TextBorder', 'Background', 'Border' }

local LABELS = { 'Label', 'LabelTitle' }
local SMALL_LABELS = { 'Subtext', 'PerItemPostfix' }
local CELL_TEXTS = { 'Text', 'ExtraInfo', 'Prefix' }
local MONEY_TEXTS = { 'GoldDisplay', 'SilverDisplay', 'CopperDisplay' }
local PRICE_COINS = { 'GoldBox', 'SilverBox', 'CopperBox' }
local BID_COINS = { 'gold', 'silver', 'copper' }
local SELL_CONTROLS = { 'QuantityInput', 'PriceInput', 'Duration', 'Deposit', 'TotalPrice' }
local BUY_CONTROLS = { 'QuantityInput', 'UnitPrice', 'TotalPrice' }
local DIALOG_BUTTONS = { 'BuyNowButton', 'CancelButton', 'OkayButton' }
local AUCTION_TABS = { 'AuctionsTab', 'BidsTab' }
local AUCTION_LISTS = { 'AllAuctionsList', 'BidsList', 'ItemList', 'CommoditiesList' }

local context = Skin.Define('auctionhouse', {
	name = 'Auction House',
	description = 'The auction house with card lists, flat tables and library inputs.',
	icon = 'Interface/Icons/INV_Misc_Coin_01',
	newLook = true,
})
local Hook, Once = context.Hook, context.Once
local Fade, FadeKeys, FadeRegions = context.Fade, context.FadeKeys, context.FadeRegions
local Shell, Card, Button, ToolButton, Tab = context.Shell, context.Card, context.Button, context.ToolButton, context.Tab
local Dropdown, EditBox, CheckBox, ScrollBar = context.Dropdown, context.EditBox, context.CheckBox, context.ScrollBar
local Title, Body, Face = context.Title, context.Body, context.Face

local ourFonts, fontCount = {}, 0

-- Blizzard swaps font objects on these texts all day, so every font object gets a copy in our font
local function OurFont(fontObject)
	local font = ourFonts[fontObject]
	if font then return font end
	fontCount = fontCount + 1
	font = CreateFont('BUI_AuctionHouseFont' .. fontCount)
	font:CopyFontObject(fontObject)
	Face(font)
	ourFonts[fontObject], ourFonts[font] = font, font
	return font
end

local function UseOurFont(fontString)
	local current = fontString:GetFontObject()
	local font = OurFont(current)
	if font ~= current then fontString:SetFontObject(font) end
end

local function HoldFont(fontString)
	if not fontString._buiLibraryFont then
		fontString._buiLibraryFont = true
		Hook(fontString, 'SetFontObject', UseOurFont)
	end
	UseOurFont(fontString)
end

local function HoldMoneyFont(display)
	for _, key in ipairs(MONEY_TEXTS) do
		local coin = display[key]
		HoldFont(coin.Text)
		coin:UpdateWidth()
	end
end
Skin.HoldMoneyFont = HoldMoneyFont

local function BarInset(control)
	return (control:GetHeight() - CONTROL_HEIGHT) / 2
end

local function BarInsets(control)
	local inset = BarInset(control)
	return { top = inset, bottom = inset }
end

local function InputInsets(box, left)
	local _, _, top, bottom = box:GetTextInsets()
	local inset, lift = BarInset(box), (bottom - top) / 2
	return { left = left, top = inset - lift, bottom = inset + lift }
end

local function SkinPanel(frame)
	FadeKeys(frame, PANEL_ART)
	Shell(frame)
end

local function SkinScrollPanel(panel)
	SkinPanel(panel)
	ScrollBar(panel.ScrollBar)
end

local function SkinIcon(owner)
	Fade(owner.IconBorder)
	Skin.SquareIcon(owner, owner.Icon)
end

local function SkinItemButton(button)
	if not button._buiItemButton then
		button._buiItemButton = true
		button.Icon:RemoveMaskTexture(button.IconMask or button.CircleMask)
	end
	Fade(button.EmptyBackground)
	Fade(button.IconOverlay)
	Fade(button:GetPushedTexture())
	Skin.FlatTexture(button:GetHighlightTexture(), 1, 1, 1, ICON_HOVER_ALPHA)
	SkinIcon(button)
	Skin.TipCount(button.Count)
end

local function SkinItemDisplay(display)
	FadeRegions(display)
	SkinPanel(display)
	SkinItemButton(display.ItemButton)
	Skin.TipFont(display.Name, 'title', NAME_SCALE)
end

local function SkinCoinBoxes(frame, keys, coinKey, left)
	for _, key in ipairs(keys) do
		local box = frame[key]
		for _, region in ipairs({ box:GetRegions() }) do
			if region ~= box[coinKey] and region:IsObjectType('Texture') then Fade(region) end
		end
		EditBox(box, InputInsets(box, left))
	end
end

-- a label with some mix of box, coins, dropdown and money next to it
local function SkinControl(control)
	for _, key in ipairs(LABELS) do Skin.TipFont(control[key], 'label') end
	for _, key in ipairs(SMALL_LABELS) do Skin.TipFont(control[key], 'label') end

	local input, coins, dropdown, money = control.InputBox, control.MoneyInputFrame, control.Dropdown, control.MoneyDisplayFrame
	if input then
		EditBox(input, InputInsets(input))
		Button(control.MaxButton)
	end
	if coins then SkinCoinBoxes(coins, PRICE_COINS, 'Icon') end
	if dropdown then
		Shell(dropdown, BarInsets(dropdown))
		Dropdown(dropdown, true)
	end
	if money then HoldMoneyFont(money) end
end

local function SkinBidFrame(frame)
	SkinCoinBoxes(frame.BidAmount, BID_COINS, 'texture', BID_COIN_LEFT)
	Button(frame.BidButton)
end

local function SkinItemList(list)
	SkinScrollPanel(list)
	Body(list.ResultsText)
	Skin.TipFont(list.LoadingSpinner.SearchingText, 'title', SEARCHING_SCALE)
	ToolButton(list.RefreshFrame.RefreshButton)
	Skin.TipFont(list.RefreshFrame.TotalQuantity, 'label')
end

local function SkinSearchBar(bar)
	local favorites, box, filter, search = bar.FavoritesSearchButton, bar.SearchBox, bar.FilterButton, bar.SearchButton
	ToolButton(favorites, BarInset(favorites))
	EditBox(box, BarInsets(box))
	Skin.TipFont(box.Instructions, 'label')
	Shell(filter, BarInsets(filter))
	context.TextDropdown(filter, true)
	Shell(search, BarInsets(search))
	Button(search)
end

local function SkinSellBase(frame)
	SkinPanel(frame)
	FadeKeys(frame, SELL_TAB_ART)
	Title(frame.CreateAuctionLabel)
	SkinItemDisplay(frame.ItemDisplay)
	Button(frame.PostButton)
end

local function SkinSell(frame)
	SkinSellBase(frame)
	for _, key in ipairs(SELL_CONTROLS) do SkinControl(frame[key]) end
end

local function SkinItemSell(frame)
	SkinSell(frame)
	SkinControl(frame.SecondaryPriceInput)
	local check = frame.BuyoutModeCheckButton
	CheckBox(check, BarInset(check))
	Body(check.Text)
end

local function SkinItemBuy(frame)
	Button(frame.BackButton)
	SkinItemDisplay(frame.ItemDisplay)
	Button(frame.BuyoutFrame.BuyoutButton)
	SkinBidFrame(frame.BidFrame)
	SkinItemList(frame.ItemList)
end

local function SkinCommoditiesBuy(frame)
	local display = frame.BuyDisplay
	Button(frame.BackButton)
	SkinPanel(display)
	SkinItemDisplay(display.ItemDisplay)
	for _, key in ipairs(BUY_CONTROLS) do SkinControl(display[key]) end
	Button(display.BuyButton)
	SkinItemList(frame.ItemList)
end

local function SkinBuyDialog(dialog)
	FadeRegions(dialog.Border)
	Fade(dialog.Notification.Button:GetHighlightTexture())
	Shell(dialog)
	dialog.DarkOverlay:SetAllPoints()
	Title(dialog.ItemDisplay.ItemText)
	HoldMoneyFont(dialog.PriceFrame)
	for _, key in ipairs(DIALOG_BUTTONS) do Button(dialog[key]) end
	Face(dialog.TimeLeftText)
end

local function SkinAuctions(frame)
	for _, key in ipairs(AUCTION_TABS) do Tab(frame[key]) end
	Button(frame.CancelAuctionButton)
	Button(frame.BuyoutFrame.BuyoutButton)
	SkinBidFrame(frame.BidFrame)
	SkinScrollPanel(frame.SummaryList)
	SkinItemDisplay(frame.ItemDisplay)
	for _, key in ipairs(AUCTION_LISTS) do SkinItemList(frame[key]) end
	frame._buiTabsSkinned = true
end

local function SkinTokenResults(frame)
	SkinPanel(frame)
	Skin.TipFont(frame.BuyoutLabel, 'label')
	HoldFont(frame.BuyoutPrice)
	SkinItemDisplay(frame.TokenDisplay)
	Button(frame.Buyout)
	ScrollBar(frame.DummyScrollBar)
end

local function SkinTokenSell(frame)
	SkinSellBase(frame)
	Skin.TipFont(frame.BuyoutPriceLabel, 'label')
	HoldFont(frame.MarketPrice)
	Skin.TipFont(frame.EstimatedTime, 'label')
	Body(frame.TimeToSell)
	SkinPanel(frame.DummyItemList)
	ScrollBar(frame.DummyItemList.DummyScrollBar)
	ToolButton(frame.DummyRefreshButton)
end

local function SkinMultisell(frame)
	local bar = frame.ProgressBar
	FadeKeys(frame, MULTISELL_ART)
	FadeKeys(bar, PROGRESS_ART)
	Shell(frame)
	Shell(bar, PROGRESS_INSET)
	Painter.Fill(bar:GetStatusBarTexture(), 'skinTitle')
	Skin.SquareIcon(bar, bar.Icon)
	Body(bar.Text)
	context.Close(frame.CancelButton)
end

local function SkinWindow(frame)
	context.Chrome(frame)
	FadeKeys(frame, MONEY_ART)
	Shell(frame.MoneyFrameBorder)
	HoldMoneyFont(frame.MoneyFrameBorder.MoneyFrame)
	HoldMoneyFont(frame.DummyMoneyDisplayFrame)
	Skin.RegisterTabStrip(frame, frame.Tabs, context)

	SkinSearchBar(frame.SearchBar)
	SkinScrollPanel(frame.CategoriesList)
	SkinItemList(frame.BrowseResultsFrame.ItemList)
	SkinTokenResults(frame.WoWTokenResults)
	SkinCommoditiesBuy(frame.CommoditiesBuyFrame)
	SkinItemBuy(frame.ItemBuyFrame)
	SkinItemSell(frame.ItemSellFrame)
	SkinItemList(frame.ItemSellList)
	SkinSell(frame.CommoditiesSellFrame)
	SkinItemList(frame.CommoditiesSellList)
	SkinTokenSell(frame.WoWTokenSellFrame)
	SkinAuctions(frame.AuctionsFrame)
	SkinBuyDialog(frame.BuyDialog)
	SkinMultisell(_G.AuctionHouseMultisellProgressFrame)
end

local function RefreshAuctionTabs(frame)
	for _, key in ipairs(AUCTION_TABS) do
		local tab = frame[key]
		Skin.TipTabSelected(tab, tab:GetID() == frame.selectedTab)
	end
end

local function RefreshWindow(frame)
	Skin.RefreshTabStrip(frame)
	RefreshAuctionTabs(frame.AuctionsFrame)
end

-- fires for every tabbed window in the game
local function OnTabsUpdated(frame)
	if frame._buiTabsSkinned then RefreshAuctionTabs(frame) end
end

local function OnItemButtonQuality(button, quality)
	if button._buiItemButton then Skin.SetIconEdgeRarity(button.Icon, quality) end
end

local function OnLabelColor(control, color)
	if color ~= NORMAL_FONT_COLOR then return end
	for _, key in ipairs(LABELS) do Painter.Text(control[key], 'skinLabel') end
end

local function OnNotificationText(notification)
	Body(notification.Text)
end

local function IsPicked(level)
	local _, subCategory, subSubCategory = AuctionHouseFrame.CategoriesList:GetSelectedCategory()
	if level == 1 then return subCategory == nil end
	return level == 3 or subSubCategory == nil
end

local function OnCategoryButton(button, info)
	local level, isSelected = CATEGORY_LEVELS[info.type], info.selected == true
	Skin.FlatCategoryButton(context, button, level, isSelected, isSelected and IsPicked(level), level == 1 and CATEGORY_SCALE or nil)
end

local function FitToCard(texture)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', ROW_INSET.left, -ROW_INSET.top)
	texture:SetPoint('BOTTOMRIGHT', -ROW_INSET.right, ROW_INSET.bottom)
end

local function OnRowSelected(highlight, isShown)
	Skin.SetActiveEdge(highlight:GetParent(), isShown)
end

local function SkinRow(row)
	Fade(row:GetNormalTexture())
	Card(row, ROW_INSET)

	local selected, hover = row.SelectedHighlight, row.HighlightTexture
	selected:SetBlendMode('BLEND')
	Skin.SelectedTexture(selected, ROW_ALPHA.selected)
	FitToCard(selected)
	hover:SetBlendMode('BLEND')
	Skin.FlatTexture(hover, 1, 1, 1, ROW_ALPHA.hover)
	FitToCard(hover)

	if row._buiRow then return end
	row._buiRow = true
	Hook(selected, 'SetShown', OnRowSelected)
	Hook(selected, 'Hide', OnRowSelected)
end

local function OnRowPopulated(row)
	Once(row, SkinRow)
end

local function SkinCell(cell)
	for _, key in ipairs(CELL_TEXTS) do
		if cell[key] then HoldFont(cell[key]) end
	end
	if cell.MoneyDisplay then HoldMoneyFont(cell.MoneyDisplay) end
	if cell.Icon and cell.IconBorder then SkinIcon(cell) end
end

-- every table in the game goes through here, only auction rows have GetItemList
local function OnCellsArranged(_, row)
	if not row.GetItemList then return end
	for _, cell in ipairs(row.cells) do Once(cell, SkinCell) end
end

local function SkinSummaryLine(line)
	SkinIcon(line)
	Fade(line.SelectedHighlight)
	Fade(line.HighlightTexture)
	Card(line, SUMMARY_INSET)
	Body(line.Text)
end

local function OnSummaryLine(line)
	Once(line, SkinSummaryLine)
end

local function HookWindow(frame)
	Hook(frame.BuyDialog.Notification, 'SetNotificationText', OnNotificationText)
	Hook(frame.ItemSellFrame.PriceInput, 'SetLabelColor', OnLabelColor)
	Hook('AuctionHouseFilterButton_SetUp', OnCategoryButton)
	Hook(AuctionHouseItemListLineMixin, 'Populate', OnRowPopulated)
	Hook(TableBuilderMixin, 'ArrangeCells', OnCellsArranged)
	Hook(AuctionHouseTableHeaderStringMixin, 'Init', context.TableHeader)
	Hook(AuctionHouseAuctionsSummaryLineMixin, 'Init', OnSummaryLine)
	Hook(AuctionHouseAuctionsSummaryLineMixin, 'SetSelected', Skin.SetActiveEdge)
	Hook('PanelTemplates_UpdateTabs', OnTabsUpdated)
	Hook('SetItemButtonQuality', OnItemButtonQuality)
end

context.Window('AuctionHouseFrame', { skin = SkinWindow, show = RefreshWindow, install = HookWindow })
context.OnDisable(function()
	if AuctionHouseFrame then AuctionHouseFrame.AuctionsFrame._buiTabsSkinned = nil end
	Skin.HideFlatCategories(context)
end)
