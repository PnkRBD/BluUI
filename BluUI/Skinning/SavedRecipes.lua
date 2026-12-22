local _, BUI = ...

local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local BUILib = BluUI.BUILibClient
local Text = BUI.Premade.Text
local BUTTON_H = BUI.Premade.BUTTON_H

local OWNER = 'Skinning.SavedRecipes'
local ORDERS_ADDON = 'Blizzard_ProfessionsCustomerOrders'
local PANEL = {
	width = 344, gap = 4, edge = 12, titleH = 36, topGap = 10, boxH = 30, boxIcon = 18, trackGap = 8, listGap = 8,
	rowH = 46, icon = 28, textGap = 9, lineGap = 4, pipW = 20, pipH = 16, pipGap = 2, needGap = 8,
	footerH = 112, buyH = 32, footerGap = 8, bar = 2,
}
local ROW_CONTROL = { size = 16, glyph = 10, tickScale = 0.75, starRoom = 24 }
local FORM_CONTROL = { width = 136, buttonW = 104, height = 22, font = 11, tick = 12, tickGap = 8, gap = 4 }
local CRAFTING_DROP = 10
local PROFESSIONS_ADDON = 'Blizzard_Professions'
local SAVED_BUTTON = { width = 76, gap = 8 }
local OPENER = { width = 156, height = 32, inset = 12, arrow = 10 }
local MENU_W = 280
local BUY_TIP = 'Buys what you are missing, one item per click. You can also roll the mouse wheel over it.'
local SCAN_TIP = 'Finds items to add in your bags and on the auction house, and checks the prices on your list again.'
local TABS = { 'recipes', 'restock' }
local TAB_TITLES = { recipes = 'Saved recipes', restock = 'Restock' }
local RESTOCK = {
	boxW = 40, boxH = 16, labelW = 28, tick = 10, headingH = 26, headingGap = 4, scanW = 92, footerH = 78, buttonGap = 6,
}
local KINDS = { 'Potions', 'Flasks', 'Food', 'Oils and runes', 'Enhancements', 'Other' }
local ENHANCEMENT_KIND, OTHER_KIND = 5, 6
local CONSUMABLE_KINDS = {
	[Enum.ItemConsumableSubclass.Potion] = 1,
	[Enum.ItemConsumableSubclass.Elixir] = 2,
	[Enum.ItemConsumableSubclass.Flasksphials] = 2,
	[Enum.ItemConsumableSubclass.Fooddrink] = 3,
	[Enum.ItemConsumableSubclass.Scroll] = 4,
	[Enum.ItemConsumableSubclass.Itemenhancement] = 4,
	[Enum.ItemConsumableSubclass.ItemenhancementTemporary] = 4,
	[Enum.ItemConsumableSubclass.VantusRune] = 4,
	[Enum.ItemConsumableSubclass.Other] = 4,
}
local DEFAULT_KEEP = 20
local FINDS_PER_KIND = 15
local BROWSE_WAIT = 8
local SPINNER = { size = 14, gap = 8, turnSeconds = 1 }
local QUOTE_WAIT = 10
local PRICE_TICK = 0.25
local PRICE_WAIT = 4
local PRICE_TRIES = 2
local NEXT_ROW_ALPHA = 0.05
local DONE_ALPHA = 0.45
local BOUGHT_COLOUR = { 0.44, 0.82, 0.55 }
local TRADEABLE_BINDS = { [Enum.ItemBind.None] = true, [Enum.ItemBind.OnEquip] = true, [Enum.ItemBind.OnUse] = true }
local PRICE_SORTS = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
local BROWSE_QUERY = {
	searchString = '',
	sorts = PRICE_SORTS,
	filters = {
		Enum.AuctionHouseFilter.CurrentExpansionOnly, Enum.AuctionHouseFilter.PoorQuality, Enum.AuctionHouseFilter.CommonQuality,
		Enum.AuctionHouseFilter.UncommonQuality, Enum.AuctionHouseFilter.RareQuality, Enum.AuctionHouseFilter.EpicQuality,
		Enum.AuctionHouseFilter.LegendaryQuality, Enum.AuctionHouseFilter.ArtifactQuality,
	},
	itemClassFilters = { { classID = Enum.ItemClass.Consumable }, { classID = Enum.ItemClass.ItemEnhancement } },
}
local LIVE_EVENTS = {
	'AUCTION_HOUSE_BROWSE_RESULTS_UPDATED', 'AUCTION_HOUSE_BROWSE_FAILURE',
	'COMMODITY_SEARCH_RESULTS_UPDATED', 'COMMODITY_SEARCH_RESULTS_ADDED', 'COMMODITY_SEARCH_RESULTS_RECEIVED',
	'ITEM_SEARCH_RESULTS_UPDATED', 'ITEM_SEARCH_RESULTS_ADDED', 'AUCTION_HOUSE_THROTTLED_SYSTEM_READY',
	'COMMODITY_PRICE_UPDATED', 'COMMODITY_PRICE_UNAVAILABLE', 'COMMODITY_PRICE_UNAVAILABLE_SELF_FOUND',
	'COMMODITY_PURCHASE_SUCCEEDED', 'COMMODITY_PURCHASE_FAILED', 'BAG_UPDATE_DELAYED', 'GET_ITEM_INFO_RECEIVED',
}
local COST_WORDS = {
	owned = 'Have it', bought = 'Bought', unsold = 'Not sold', pricing = 'Loading...', none = 'None for sale',
}

local Recipes = {}
BUI.SavedRecipes = Recipes

local Saved = {}
local Materials = {}
local Prices = { asked = {}, ready = {}, queue = {}, tries = {} }
local Purchase = {}
local Panel = { rows = {}, bought = {} }
local Restock = { rows = {}, headings = {}, mail = {} }
local Orders = { controls = setmetatable({}, { __mode = 'k' }) }
local Crafting = {}
local Live = {}

local function BodyFont()
	return BUI.ThemeFontPath('body')
end

local function MoneyText(copper)
	local silver = math.floor(copper / 100 + 0.5)
	return GetMoneyString(silver * 100, true)
end

local function QualityColour(quality)
	local colour = quality and ITEM_QUALITY_COLORS[quality]
	if not colour then return 1, 1, 1 end
	return colour.r, colour.g, colour.b
end

local function RecipeColour(entry)
	local quality = entry.quality or (entry.itemID and C_Item.GetItemQualityByID(entry.itemID))
	return QualityColour(quality)
end

local function ShowRecipeItem(owner, entry)
	if not entry.itemID then return end
	GameTooltip:SetOwner(owner, 'ANCHOR_RIGHT', Pixel.Scale(PANEL.edge * 2), 0)
	GameTooltip:SetItemByID(entry.itemID)
	GameTooltip:Show()
end

local function HideRecipeItem()
	GameTooltip:Hide()
end

function Saved.List()
	local global = BUI.db.global
	if not global.savedRecipes then global.savedRecipes = {} end
	return global.savedRecipes
end

function Saved.Find(spellID)
	for index, entry in ipairs(Saved.List()) do
		if entry.spellID == spellID then return entry, index end
	end
end

function Saved.Add(option)
	if Saved.Find(option.spellID) then return end
	local list = Saved.List()
	list[#list + 1] = {
		spellID = option.spellID, itemID = option.itemID, name = option.itemName, quality = option.quality, icon = option.icon, lineRanks = {},
	}
	Recipes.Changed()
end

function Saved.Remove(spellID)
	local _, index = Saved.Find(spellID)
	if not index then return end
	table.remove(Saved.List(), index)
	Recipes.Changed()
end

function Materials.ItemIDs(slot)
	local itemIDs = {}
	for _, reagent in ipairs(slot.reagents) do
		if reagent.itemID then itemIDs[#itemIDs + 1] = reagent.itemID end
	end
	return itemIDs
end

function Materials.Wanted(slot)
	if slot.orderSource == Enum.CraftingOrderReagentSource.Crafter then return false end
	if slot.reagentType == Enum.CraftingReagentType.Basic then return true end
	return slot.reagentType == Enum.CraftingReagentType.Modifying and slot.required
end

function Materials.Lines(entry)
	local lines, rankCount = {}, 1
	local schematic = C_TradeSkillUI.GetRecipeSchematic(entry.spellID, false)
	if not schematic or not schematic.reagentSlotSchematics then return lines, rankCount end
	for _, slot in ipairs(schematic.reagentSlotSchematics) do
		local itemIDs = Materials.ItemIDs(slot)
		if Materials.Wanted(slot) and #itemIDs > 0 then
			local ranked = slot.reagentType == Enum.CraftingReagentType.Basic and #itemIDs > 1
			lines[#lines + 1] = { key = slot.slotIndex, itemIDs = itemIDs, count = slot.quantityRequired, ranked = ranked }
			if ranked then rankCount = math.max(rankCount, #itemIDs) end
		end
	end
	return lines, rankCount
end

function Materials.Rank(entry, line, rankCount)
	if not line.ranked then return 1 end
	local wanted = entry.lineRanks[line.key] or entry.rank or rankCount
	return math.min(wanted, #line.itemIDs)
end

function Materials.Owned(itemID)
	return C_Item.GetItemCount(itemID, true, false, true, true)
end

function Materials.Have(line, itemID)
	if line.ranked then return Materials.Owned(itemID) end
	local have = 0
	for _, alternative in ipairs(line.itemIDs) do
		have = have + Materials.Owned(alternative)
	end
	return have
end

function Materials.Sold(itemID)
	local bindType = select(14, C_Item.GetItemInfo(itemID))
	if bindType == nil then
		Panel.waitingForItems = true
		C_Item.RequestLoadItemDataByID(itemID)
		return true
	end
	return TRADEABLE_BINDS[bindType] == true
end

function Materials.Standing(view)
	if Panel.bought[view.key] then return 'bought' end
	if view.missing == 0 then return 'owned' end
	if not Materials.Sold(view.itemID) then return 'unsold' end
	local cost, available = Prices.Cost(view.itemID, view.missing)
	if cost == nil then return 'pricing' end
	if available == 0 then return 'none' end
	view.cost, view.available = cost, available
	if available < view.missing then return 'short' end
	return 'ready'
end

function Materials.View(entry, line, rankCount)
	local rank = Materials.Rank(entry, line, rankCount)
	local itemID = line.itemIDs[rank]
	local have = Materials.Have(line, itemID)
	local view = {
		key = entry.spellID .. ':' .. line.key, line = line, rank = rank, itemID = itemID,
		count = line.count, have = have, missing = math.max(0, line.count - have),
	}
	view.standing = Materials.Standing(view)
	return view
end

function Materials.Views(entry)
	local lines, rankCount = Materials.Lines(entry)
	local views = {}
	for index, line in ipairs(lines) do
		views[index] = Materials.View(entry, line, rankCount)
	end
	return views, rankCount
end

function Prices.StopTicker()
	if Prices.ticker then Prices.ticker:Cancel() end
	Prices.ticker = nil
end

function Prices.StartTicker()
	if Prices.ticker then return end
	Prices.ticker = C_Timer.NewTicker(PRICE_TICK, Prices.Pump)
end

function Prices.Send(itemID)
	Prices.inFlight = itemID
	Prices.sentAt = GetTime()
	Prices.tries[itemID] = (Prices.tries[itemID] or 0) + 1
	local itemKey = C_AuctionHouse.MakeItemKey(itemID)
	C_AuctionHouse.SendSearchQuery(itemKey, PRICE_SORTS, false)
end

function Prices.GiveUpWaiting()
	local itemID = Prices.inFlight
	Prices.inFlight = nil
	if Prices.tries[itemID] < PRICE_TRIES then
		table.insert(Prices.queue, 1, itemID)
		return
	end
	Prices.Arrived(itemID)
end

function Prices.Pump()
	if not Panel.atAuctionHouse then
		Prices.StopTicker()
		return
	end
	if Prices.inFlight then
		if GetTime() - Prices.sentAt < PRICE_WAIT then return end
		Prices.GiveUpWaiting()
	end
	if Restock.browsing then
		Restock.PumpBrowse()
		return
	end
	if #Prices.queue == 0 then
		Prices.StopTicker()
		return
	end
	if not C_AuctionHouse.IsThrottledMessageSystemReady() then return end
	Prices.Send(table.remove(Prices.queue, 1))
end

function Prices.Ask(itemID)
	if Prices.asked[itemID] then return end
	Prices.asked[itemID] = true
	Prices.queue[#Prices.queue + 1] = itemID
	Prices.StartTicker()
	Prices.Pump()
end

function Prices.AskAgain(itemID)
	Prices.asked[itemID] = nil
	Prices.ready[itemID] = nil
	Prices.tries[itemID] = nil
	Prices.Ask(itemID)
end

function Prices.Arrived(itemID)
	if not Prices.asked[itemID] then return end
	Prices.ready[itemID] = true
	if Prices.inFlight == itemID then Prices.inFlight = nil end
	Panel.PaintSoon()
end

function Prices.Cost(itemID, quantity)
	if not Prices.ready[itemID] then return nil end
	local remaining, total = quantity, 0
	for index = 1, C_AuctionHouse.GetNumCommoditySearchResults(itemID) do
		local result = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, index)
		if result then
			local forSale = result.quantity - result.numOwnerItems
			local taken = math.min(forSale, remaining)
			total = total + result.unitPrice * taken
			remaining = remaining - taken
			if remaining <= 0 then break end
		end
	end
	return total, quantity - remaining
end

function Prices.Forget()
	Prices.StopTicker()
	Prices.inFlight = nil
	wipe(Prices.asked)
	wipe(Prices.ready)
	wipe(Prices.queue)
	wipe(Prices.tries)
end

function Purchase.End(note)
	if Purchase.timer then Purchase.timer:Cancel() end
	Purchase.timer = nil
	Purchase.state = nil
	Purchase.view = nil
	Purchase.note = note
	Panel.PaintSoon()
end

function Purchase.Fail(note)
	if not Purchase.state then return end
	local itemID = Purchase.view.itemID
	if Purchase.state == 'quote' then C_AuctionHouse.CancelCommoditiesPurchase() end
	Prices.AskAgain(itemID)
	Purchase.End(note)
end

function Purchase.TimedOut()
	Purchase.timer = nil
	Purchase.Fail('No answer from the auction house. Press Buy again.')
end

function Purchase.Start(view)
	Purchase.state = 'quote'
	Purchase.view = view
	Purchase.note = nil
	Purchase.timer = C_Timer.NewTimer(QUOTE_WAIT, Purchase.TimedOut)
	C_AuctionHouse.StartCommoditiesPurchase(view.itemID, view.missing)
end

function Purchase.OnQuote(totalPrice)
	if Purchase.state ~= 'quote' then return end
	local view = Purchase.view
	if totalPrice > view.cost then
		Purchase.Fail('The price went up. Press Buy again.')
		return
	end
	Purchase.state = 'confirm'
	C_AuctionHouse.ConfirmCommoditiesPurchase(view.itemID, view.missing)
end

function Purchase.Done()
	if Purchase.state ~= 'confirm' then return end
	local view = Purchase.view
	if view.record then
		Restock.NoteBought(view)
	else
		Panel.bought[view.key] = true
	end
	Purchase.End(nil)
end

function Panel.Picked()
	local entry = Panel.pickedSpellID and Saved.Find(Panel.pickedSpellID)
	if entry then return entry end
	entry = Saved.List()[1]
	Panel.pickedSpellID = entry and entry.spellID
	return entry
end

function Panel.Pick(item)
	Panel.pickedSpellID = item.spellID
	Purchase.note = nil
	Panel.Paint()
end

function Panel.RemoveFromMenu(item)
	Saved.Remove(item.spellID)
	if #Saved.List() == 0 then return false end
	Panel.RecipeMenu(Panel.frame.recipe)
	return true
end

function Panel.RecipeMenu(box)
	local picked = Panel.Picked()
	local items = {}
	for _, entry in ipairs(Saved.List()) do
		local red, green, blue = RecipeColour(entry)
		items[#items + 1] = {
			text = entry.name, color = { red, green, blue }, spellID = entry.spellID, checked = entry == picked, callback = Panel.Pick,
			itemID = entry.itemID, onEnter = ShowRecipeItem, onLeave = HideRecipeItem, onRemove = Panel.RemoveFromMenu,
		}
	end
	Skin.ContextMenu(items, { width = box:GetWidth(), anchor = box, point = 'TOPLEFT', relPt = 'BOTTOMLEFT', offsetY = Pixel.Scale(-2), compact = true })
end

function Panel.PickRank(rank)
	local entry = Panel.Picked()
	if not entry then return end
	entry.rank = rank
	wipe(entry.lineRanks)
	Purchase.note = nil
	Panel.Paint()
end

function Panel.OnPip(pip)
	local row = pip:GetParent()
	row.entry.lineRanks[row.view.line.key] = pip.rank
	Purchase.note = nil
	Panel.Paint()
end

function Panel.NewPip(row, rank)
	local pip = Skin.ToggleButton(row, PANEL.pipW, PANEL.pipH, tostring(rank))
	Pixel.ApplyFont(pip.label, 10, BodyFont(), '')
	pip.rank = rank
	pip:SetScript('OnClick', Panel.OnPip)
	return pip
end

function Panel.OnRowEnter(row)
	ShowRecipeItem(row, row.view)
end

function Panel.NewBaseRow(parent)
	local row = CreateFrame('Frame', nil, parent)
	row:SetHeight(Pixel.Scale(PANEL.rowH))
	row:SetScript('OnEnter', Panel.OnRowEnter)
	row:SetScript('OnLeave', HideRecipeItem)
	row:SetMouseMotionEnabled(true)
	row:SetMouseClickEnabled(false)

	row.band = row:CreateTexture(nil, 'BACKGROUND')
	row.band:SetAllPoints()
	row.band:SetColorTexture(1, 1, 1, NEXT_ROW_ALPHA)
	row.bar = row:CreateTexture(nil, 'ARTWORK')
	row.bar:SetPoint('TOPLEFT')
	row.bar:SetPoint('BOTTOMLEFT')
	row.bar:SetWidth(Pixel.Scale(PANEL.bar))
	Painter.Fill(row.bar, 'skinTitle')

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Pixel.Scale(PANEL.icon), Pixel.Scale(PANEL.icon))
	row.icon:SetPoint('LEFT', Pixel.Scale(PANEL.edge), 0)
	Skin.SquareIcon(row, row.icon, 1)

	row.cost = Text(row, 12, 'skinText', 'RIGHT', BodyFont())
	row.cost:SetPoint('TOPRIGHT', row, 'TOPRIGHT', -Pixel.Scale(PANEL.edge), -Pixel.Scale((PANEL.rowH - PANEL.icon) / 2))
	row.name = Text(row, 12, 'skinText', 'LEFT', BodyFont())
	row.name:SetPoint('TOPLEFT', row.icon, 'TOPRIGHT', Pixel.Scale(PANEL.textGap), 0)
	row.name:SetPoint('TOPRIGHT', row.cost, 'TOPLEFT', -Pixel.Scale(PANEL.textGap), 0)

	row.need = Text(row, 10, 'skinLabel', 'LEFT', BodyFont())
	return row
end

function Panel.NewRow(parent)
	local row = Panel.NewBaseRow(parent)
	row.each = Text(row, 10, 'skinLabel', 'RIGHT', BodyFont())
	row.each:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -Pixel.Scale(PANEL.edge), Pixel.Scale((PANEL.rowH - PANEL.icon) / 2))

	row.pips = {}
	for rank = 1, 3 do
		local pip = Panel.NewPip(row, rank)
		local offset = (rank - 1) * (PANEL.pipW + PANEL.pipGap)
		pip:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMRIGHT', Pixel.Scale(PANEL.textGap + offset), 0)
		row.pips[rank] = pip
	end
	return row
end

function Panel.CostText(view)
	if Purchase.view and Purchase.view.key == view.key then return 'Buying...' end
	if view.standing == 'ready' then return MoneyText(view.cost) end
	if view.standing == 'short' then return ('Only %d for sale'):format(view.available) end
	return COST_WORDS[view.standing]
end

function Panel.NeedText(view)
	if view.have == 0 then return ('×%d'):format(view.count) end
	if view.missing == 0 then return ('×%d, have %d'):format(view.count, view.have) end
	return ('×%d more, have %d'):format(view.missing, view.have)
end

function Panel.EachText(view)
	if view.standing ~= 'ready' or view.missing < 2 then return '' end
	return MoneyText(view.cost / view.missing) .. ' each'
end

function Panel.PaintPips(row, view)
	local shownCount = view.line.ranked and #view.line.itemIDs or 0
	for rank, pip in ipairs(row.pips) do
		pip:SetShown(rank <= shownCount)
		pip.on = rank == view.rank
		Skin.PaintToggle(pip)
	end
	row.need:ClearAllPoints()
	if shownCount == 0 then
		row.need:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMRIGHT', Pixel.Scale(PANEL.textGap), Pixel.Scale(2))
	else
		row.need:SetPoint('LEFT', row.pips[shownCount], 'RIGHT', Pixel.Scale(PANEL.needGap), 0)
	end
end

function Panel.RowAlpha(view)
	local settled = view.standing == 'owned' or view.standing == 'bought' or view.standing == 'unsold'
	return settled and DONE_ALPHA or 1
end

function Panel.PaintBaseRow(row, view, isNext)
	row.view = view
	local name = C_Item.GetItemNameByID(view.itemID)
	if not name then
		Panel.waitingForItems = true
		C_Item.RequestLoadItemDataByID(view.itemID)
	end
	row.icon:SetTexture(C_Item.GetItemIconByID(view.itemID))
	row.name:SetText(name or '')
	row.cost:SetText(Panel.CostText(view))

	local alpha = Panel.RowAlpha(view)
	row.icon:SetAlpha(alpha)
	row.name:SetAlpha(alpha)
	row.need:SetAlpha(alpha)

	if view.standing == 'bought' then
		row.cost:SetTextColor(unpack(BOUGHT_COLOUR))
	elseif view.standing == 'ready' then
		Painter.Text(row.cost, 'skinText')
	else
		Painter.Text(row.cost, 'skinLabel')
	end
	row.band:SetShown(isNext)
	row.bar:SetShown(isNext)
	row:Show()
end

function Panel.PaintRow(row, entry, view, isNext)
	row.entry = entry
	Panel.PaintBaseRow(row, view, isNext)
	row.need:SetText(Panel.NeedText(view))
	row.each:SetText(Panel.EachText(view))
	Panel.PaintPips(row, view)
	local alpha = Panel.RowAlpha(view)
	for _, pip in ipairs(row.pips) do pip:SetAlpha(alpha) end
end

function Panel.StillPricing(views)
	for _, view in ipairs(views) do
		if view.standing == 'pricing' then return true end
	end
	return false
end

function Panel.BuyLabel(views, left)
	if Purchase.state then return 'Buying...', true end
	if left > 0 then return ('Buy all (%d)'):format(left), false end
	if Panel.StillPricing(views) then return 'Loading...', true end
	return 'Buy all', false
end

function Panel.PaintSpinner(busy)
	local spinner = Panel.frame.spinner
	spinner:SetShown(busy)
	spinner.turn:SetPlaying(busy)
end

function Panel.NextWords(views, nextView, boughtCount, forSaleCount)
	if Purchase.state then
		local name = C_Item.GetItemNameByID(Purchase.view.itemID) or ''
		return ('Buying %s'):format(name), ''
	end
	if Purchase.note then return Purchase.note, '' end
	if nextView then
		local name = C_Item.GetItemNameByID(nextView.itemID) or ''
		local words = ('Next: %s ×%d'):format(name, nextView.missing)
		local progress = ('%d of %d'):format(boughtCount + 1, forSaleCount)
		return words, progress
	end
	if Panel.StillPricing(views) then return 'Checking prices', '' end
	return 'Nothing left to buy', ''
end

function Panel.PaintFooter(views)
	local panel = Panel.frame
	local total, boughtCount, forSaleCount, nextView = 0, 0, 0, nil
	for _, view in ipairs(views) do
		if view.standing == 'ready' then
			total = total + view.cost
			forSaleCount = forSaleCount + 1
			nextView = nextView or view
		elseif view.standing == 'bought' then
			boughtCount = boughtCount + 1
			forSaleCount = forSaleCount + 1
		end
	end
	Panel.nextView = nextView
	panel.total:SetText(total > 0 and MoneyText(total) or '')
	local words, progress = Panel.NextWords(views, nextView, boughtCount, forSaleCount)
	panel.next:SetText(words)
	panel.progress:SetText(progress)

	local label, busy = Panel.BuyLabel(views, forSaleCount - boughtCount)
	panel.buy.label:SetText(label)
	Panel.PaintSpinner(busy)
	local canBuy = nextView ~= nil and not Purchase.state
	panel.buy:SetEnabled(canBuy)
	Painter.Text(panel.buy.label, canBuy and 'skinText' or 'skinLabel')
	return nextView
end

function Panel.BuyTip(button)
	BUILib.Widget.ShowTip(button, BUY_TIP)
end

function Panel.Tab()
	return BUI.db.global.savedRecipesTab or 'recipes'
end

function Panel.PickTab(index)
	BUI.db.global.savedRecipesTab = TABS[index]
	Restock.CloseScan()
	Purchase.note = nil
	Panel.frame.scroll:SetVerticalScroll(0)
	Panel.Paint()
end

function Panel.PaintTab(tab)
	local panel = Panel.frame
	panel.titleText:SetText(TAB_TITLES[tab])
	panel.tabs.Select(tab == 'restock' and 2 or 1)
end

function Panel.BodyTop()
	return PANEL.titleH + PANEL.topGap + BUTTON_H + PANEL.trackGap
end

function Panel.SetListTop(top)
	local panel = Panel.frame
	local offset = -Pixel.Scale(top)
	panel.area:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, offset)
	panel.rule:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, offset)
	panel.rule:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', 0, offset)
end

function Panel.PaintTrack(entry, rankCount)
	local panel = Panel.frame
	for count, track in pairs(panel.tracks) do
		track:SetShown(count == rankCount)
	end
	local track = panel.tracks[rankCount]
	if track then track.Select(math.min(entry.rank or rankCount, rankCount)) end

	local top = Panel.BodyTop() + PANEL.boxH + PANEL.listGap
	if track then top = top + PANEL.trackGap + BUTTON_H end
	Panel.SetListTop(top)
end

function Panel.PaintEmpty()
	local panel = Panel.frame
	for _, row in ipairs(Panel.rows) do row:Hide() end
	for _, track in pairs(panel.tracks) do track:Hide() end
	panel.recipe:Hide()
	panel.footer:Hide()
	panel.rule:Hide()
	panel.empty:SetText('No saved recipes')
	panel.empty:Show()
end

function Panel.Paint()
	local panel = Panel.frame
	if not panel or not panel:IsShown() then return end
	Panel.waitingForItems = nil
	local tab = Panel.Tab()
	Panel.PaintTab(tab)
	if tab == 'restock' then
		Restock.Paint()
		return
	end

	Restock.HideRows()
	panel.strip:Hide()
	panel.scanFooter:Hide()
	panel.area:SetPoint('BOTTOMRIGHT', panel.footer, 'TOPRIGHT')
	local entry = Panel.Picked()
	if not entry then
		Panel.PaintEmpty()
		return
	end
	panel.empty:Hide()
	panel.recipe:Show()
	panel.footer:Show()
	panel.rule:Show()

	local red, green, blue = RecipeColour(entry)
	panel.recipe.label:SetText(entry.name)
	panel.recipe.label:SetTextColor(red, green, blue)
	local itemIcon = entry.itemID and C_Item.GetItemIconByID(entry.itemID)
	panel.recipe.icon:SetTexture(itemIcon or entry.icon)

	local views, rankCount = Materials.Views(entry)
	Panel.PaintTrack(entry, rankCount)
	local nextView = Panel.PaintFooter(views)

	local rowHeight = Pixel.Scale(PANEL.rowH)
	for index, view in ipairs(views) do
		if view.standing == 'pricing' then Prices.Ask(view.itemID) end
		local row = Panel.rows[index]
		if not row then
			row = Panel.NewRow(panel.child)
			row:SetPoint('TOPLEFT', panel.child, 'TOPLEFT', 0, -(index - 1) * rowHeight)
			row:SetPoint('TOPRIGHT', panel.child, 'TOPRIGHT', 0, -(index - 1) * rowHeight)
			Panel.rows[index] = row
		end
		Panel.PaintRow(row, entry, view, view == nextView)
	end
	for index = #views + 1, #Panel.rows do Panel.rows[index]:Hide() end
	panel.child:SetHeight(math.max(Pixel.PixelSize(1), #views * rowHeight))
end

Panel.PaintSoon = BUI.Dispatcher.New(Panel.Paint)

function Panel.OnBuy()
	if Purchase.state then return end
	local view = Panel.nextView
	if not view then return end
	if view.cost > GetMoney() then
		Purchase.note = 'Not enough gold.'
		Panel.Paint()
		return
	end
	Purchase.Start(view)
	Panel.Paint()
end

function Panel.Dismiss()
	Panel.dismissed = true
	if Panel.frame then Panel.frame:Hide() end
	Panel.opener:Show()
end

function Panel.OnRecipeBoxEnter(box)
	local entry = Panel.Picked()
	if entry then ShowRecipeItem(box, entry) end
end

function Panel.BuildRecipeBox(panel, innerWidth)
	local box = Skin.SmallButton(panel, innerWidth, PANEL.boxH, '')
	box:SetPoint('TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(Panel.BodyTop()))
	box.icon = box:CreateTexture(nil, 'ARTWORK')
	box.icon:SetSize(Pixel.Scale(PANEL.boxIcon), Pixel.Scale(PANEL.boxIcon))
	box.icon:SetPoint('LEFT', Pixel.Scale(6), 0)
	Skin.SquareIcon(box, box.icon, 1)
	Pixel.ApplyFont(box.label, 12, BodyFont(), '')
	box.label:ClearAllPoints()
	box.label:SetPoint('LEFT', box.icon, 'RIGHT', Pixel.Scale(8), 0)
	box.label:SetPoint('RIGHT', Pixel.Scale(-22), 0)
	box.label:SetJustifyH('LEFT')
	box.label:SetWordWrap(false)
	Skin.TipArrow(box)
	box:SetScript('OnClick', Panel.RecipeMenu)
	box:HookScript('OnEnter', Panel.OnRecipeBoxEnter)
	box:HookScript('OnLeave', HideRecipeItem)
	return box
end

function Panel.BuildTrack(panel, innerWidth, rankCount)
	local labels = {}
	for rank = 1, rankCount do labels[rank] = 'Rank ' .. rank end
	local track = Skin.Segments(panel, innerWidth, BUTTON_H, labels, Panel.PickRank)
	track:SetPoint('TOPLEFT', panel.recipe, 'BOTTOMLEFT', 0, -Pixel.Scale(PANEL.trackGap))
	for _, segment in ipairs(track.segments) do Pixel.ApplyFont(segment.label, 11, BodyFont(), '') end
	track:Hide()
	return track
end

function Panel.BuildSpinner(button)
	local spinner = button:CreateTexture(nil, 'OVERLAY')
	spinner:SetTexture(BUILib.GetLibMedia('reload'))
	spinner:SetSize(Pixel.Scale(SPINNER.size), Pixel.Scale(SPINNER.size))
	spinner:SetPoint('RIGHT', button.label, 'LEFT', -Pixel.Scale(SPINNER.gap), 0)
	Painter.Tint(spinner, 'skinText')
	spinner:Hide()

	spinner.turn = spinner:CreateAnimationGroup()
	spinner.turn:SetLooping('REPEAT')
	local rotation = spinner.turn:CreateAnimation('Rotation')
	rotation:SetDegrees(-360)
	rotation:SetDuration(SPINNER.turnSeconds)
	return spinner
end

function Panel.FooterLine(footer)
	local line = footer:CreateTexture(nil, 'ARTWORK')
	line:SetPoint('TOPLEFT')
	line:SetPoint('TOPRIGHT')
	line:SetHeight(Pixel.PixelSize(1))
	Painter.Fill(line, 'skinBorder')
end

function Panel.BuildFooter(panel, innerWidth)
	local footer = CreateFrame('Frame', nil, panel)
	footer:SetPoint('BOTTOMLEFT')
	footer:SetPoint('BOTTOMRIGHT')
	footer:SetHeight(Pixel.Scale(PANEL.footerH))
	panel.footer = footer
	Panel.FooterLine(footer)

	local edge = Pixel.Scale(PANEL.edge)
	panel.buy = Skin.SmallButton(footer, innerWidth, PANEL.buyH, 'Buy all')
	Pixel.ApplyFont(panel.buy.label, 13, BodyFont(), '')
	panel.buy:SetPoint('BOTTOMLEFT', edge, edge)
	panel.buy:SetScript('OnClick', Panel.OnBuy)
	panel.buy:EnableMouseWheel(true)
	panel.buy:SetScript('OnMouseWheel', Panel.OnBuy)
	panel.buy:SetMotionScriptsWhileDisabled(true)
	panel.buy:HookScript('OnEnter', Panel.BuyTip)
	panel.buy:HookScript('OnLeave', BUILib.Widget.HideTip)
	panel.spinner = Panel.BuildSpinner(panel.buy)

	panel.next = Text(footer, 11, 'skinLabel', 'LEFT', BodyFont())
	panel.next:SetPoint('BOTTOMLEFT', panel.buy, 'TOPLEFT', 0, Pixel.Scale(PANEL.footerGap))
	panel.progress = Text(footer, 11, 'skinLabel', 'RIGHT', BodyFont())
	panel.progress:SetPoint('BOTTOMRIGHT', panel.buy, 'TOPRIGHT', 0, Pixel.Scale(PANEL.footerGap))
	panel.next:SetPoint('BOTTOMRIGHT', panel.progress, 'BOTTOMLEFT', -Pixel.Scale(PANEL.footerGap), 0)

	local totalLabel = Text(footer, 12, 'skinLabel', 'LEFT', BodyFont())
	totalLabel:SetText('Total')
	totalLabel:SetPoint('BOTTOMLEFT', panel.next, 'TOPLEFT', 0, Pixel.Scale(PANEL.footerGap))
	panel.total = Text(footer, 15, 'skinText', 'RIGHT', BodyFont())
	panel.total:SetPoint('BOTTOMRIGHT', panel.progress, 'TOPRIGHT', 0, Pixel.Scale(PANEL.footerGap))
end

function Restock.List()
	local global = BUI.db.global
	if not global.restock then global.restock = {} end
	return global.restock
end

function Restock.Find(itemID)
	for index, entry in ipairs(Restock.List()) do
		if entry.itemID == itemID then return entry, index end
	end
end

function Restock.Key(itemID)
	return 'restock:' .. itemID
end

function Restock.InMail(itemID, have)
	local order = Restock.mail[itemID]
	if not order then return 0 end
	local collected = math.max(0, have - order.haveBefore)
	return math.max(0, order.count - collected)
end

function Restock.NoteBought(view)
	local have = Materials.Owned(view.itemID)
	local waiting = Restock.InMail(view.itemID, have)
	Restock.mail[view.itemID] = { haveBefore = have, count = waiting + view.missing }
end

function Restock.ClearKeepFocus()
	for _, row in ipairs(Restock.rows) do
		if row.keep:HasFocus() then row.keep:ClearFocus() end
	end
end

function Restock.Kind(itemID)
	local classID, subclassID = select(6, C_Item.GetItemInfoInstant(itemID))
	if classID == Enum.ItemClass.ItemEnhancement then return ENHANCEMENT_KIND end
	if classID == Enum.ItemClass.Consumable then return CONSUMABLE_KINDS[subclassID] or OTHER_KIND end
	return OTHER_KIND
end

function Restock.IsConsumable(itemID)
	local classID = select(6, C_Item.GetItemInfoInstant(itemID))
	return classID == Enum.ItemClass.Consumable or classID == Enum.ItemClass.ItemEnhancement
end

function Restock.Add(itemID, keep)
	if Restock.Find(itemID) then return end
	Restock.ClearKeepFocus()
	local list = Restock.List()
	list[#list + 1] = { itemID = itemID, keep = keep }
end

function Restock.AddFromPlayer(item)
	local itemID = C_Item.GetItemInfoInstant(item)
	if not itemID then return end
	local maxStack = select(8, C_Item.GetItemInfo(itemID))
	if maxStack == 1 then return end
	Restock.Add(itemID, DEFAULT_KEEP)
	Purchase.note = nil
	Panel.Paint()
end

function Restock.IsOpen()
	local panel = Panel.frame
	return panel ~= nil and panel:IsShown() and Panel.Tab() == 'restock' and not Restock.found
end

function Restock.OnItemLink(link)
	if not link or not IsModifiedClick('CHATLINK') then return end
	if not Restock.IsOpen() or ChatFrameUtil.GetActiveWindow() then return end
	Restock.AddFromPlayer(link)
end

function Restock.OnDrop()
	if not Restock.IsOpen() then return end
	local cursorType, itemID = GetCursorInfo()
	if cursorType ~= 'item' then return end
	ClearCursor()
	Restock.AddFromPlayer(itemID)
end

function Restock.OnRemove(button)
	local row = button:GetParent()
	local itemID = row.record.itemID
	Restock.ClearKeepFocus()
	local _, index = Restock.Find(itemID)
	if index then table.remove(Restock.List(), index) end
	Purchase.note = nil
	Panel.Paint()
end

function Restock.OnTick(button)
	local record = button:GetParent().record
	record.ticked = not record.ticked
	Panel.Paint()
end

function Restock.OnKeepTyped(box, userInput)
	local keep = tonumber(box:GetText())
	if not userInput or not keep then return end
	box:GetParent().record.keep = keep
	Purchase.note = nil
	Panel.PaintSoon()
end

function Restock.OnKeepDone(box)
	box:SetText(tostring(box:GetParent().record.keep))
end

function Restock.BagFinds()
	local finds, seen = {}, {}
	for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local itemID = info and not info.isBound and info.itemID
			if itemID and not seen[itemID] and not Restock.Find(itemID) and Restock.IsConsumable(itemID) then
				seen[itemID] = true
				local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
				if C_AuctionHouse.IsSellItemValid(location, false) then
					finds[#finds + 1] = { itemID = itemID, keep = math.max(1, Materials.Owned(itemID)), ticked = true, inBags = true }
				end
			end
		end
	end
	return finds
end

local function MostForSale(left, right)
	return left.forSale > right.forSale
end

function Restock.AuctionFinds(known)
	local byKind = {}
	for _, result in ipairs(C_AuctionHouse.GetBrowseResults()) do
		local itemID = result.itemKey.itemID
		if not known[itemID] and result.minPrice > 0 and Restock.IsConsumable(itemID) then
			known[itemID] = true
			local kind = Restock.Kind(itemID)
			byKind[kind] = byKind[kind] or {}
			table.insert(byKind[kind], { itemID = itemID, keep = DEFAULT_KEEP, ticked = false, price = result.minPrice, forSale = result.totalQuantity })
		end
	end
	return byKind
end

function Restock.ReadBrowse()
	if Restock.browsing ~= 'sent' then return end
	Restock.browsing = nil
	local known = {}
	for _, entry in ipairs(Restock.List()) do known[entry.itemID] = true end
	for _, find in ipairs(Restock.found) do known[find.itemID] = true end
	for _, finds in pairs(Restock.AuctionFinds(known)) do
		table.sort(finds, MostForSale)
		for index = 1, math.min(#finds, FINDS_PER_KIND) do
			table.insert(Restock.found, finds[index])
		end
	end
	Panel.PaintSoon()
end

function Restock.BrowseFailed()
	if not Restock.browsing then return end
	Restock.browsing = nil
	Restock.scanNote = 'The auction house did not answer. Scan again.'
	Panel.PaintSoon()
end

function Restock.PumpBrowse()
	if Restock.browsing == 'sent' then
		if GetTime() - Restock.browseSentAt > BROWSE_WAIT then Restock.BrowseFailed() end
		return
	end
	if not C_AuctionHouse.IsThrottledMessageSystemReady() then return end
	Restock.browsing = 'sent'
	Restock.browseSentAt = GetTime()
	C_AuctionHouse.SendBrowseQuery(BROWSE_QUERY)
end

function Restock.Scan()
	if Purchase.state then return end
	Restock.ClearKeepFocus()
	Restock.found = Restock.BagFinds()
	Restock.browsing = 'wanted'
	Restock.scanNote = nil
	Purchase.note = nil
	for _, entry in ipairs(Restock.List()) do Prices.AskAgain(entry.itemID) end
	Prices.StartTicker()
	Prices.Pump()
	Panel.frame.scroll:SetVerticalScroll(0)
	Panel.Paint()
end

function Restock.CloseScan()
	Restock.ClearKeepFocus()
	Restock.found = nil
	Restock.browsing = nil
	Restock.scanNote = nil
end

function Restock.OnCancelScan()
	Restock.CloseScan()
	Panel.Paint()
end

function Restock.OnAddFound()
	for _, find in ipairs(Restock.found) do
		if find.ticked then Restock.Add(find.itemID, find.keep) end
	end
	Restock.CloseScan()
	Panel.frame.scroll:SetVerticalScroll(0)
	Panel.Paint()
end

function Restock.NewKeepBox(row)
	local box = CreateFrame('EditBox', nil, row)
	box:SetSize(Pixel.Scale(RESTOCK.boxW), Pixel.Scale(RESTOCK.boxH))
	Skin.PaintBackdrop(box, Skin.PALETTE.panel)
	Pixel.ApplyFont(box, 10, BodyFont(), '')
	Painter.Text(box, 'skinText')
	box:SetJustifyH('CENTER')
	box:SetNumeric(true)
	box:SetMaxLetters(4)
	box:SetAutoFocus(false)
	box:SetScript('OnEnterPressed', box.ClearFocus)
	box:SetScript('OnEscapePressed', box.ClearFocus)
	box:SetScript('OnTextChanged', Restock.OnKeepTyped)
	box:SetScript('OnEditFocusGained', function(self) self:HighlightText() end)
	box:SetScript('OnEditFocusLost', Restock.OnKeepDone)
	return box
end

function Restock.NewRow(parent)
	local row = Panel.NewBaseRow(parent)
	local bottom = Pixel.Scale((PANEL.rowH - PANEL.icon) / 2)

	row.keep = Restock.NewKeepBox(row)
	local keepLabel = Text(row, 10, 'skinLabel', 'LEFT', BodyFont())
	keepLabel:SetText('Keep')
	keepLabel:SetPoint('LEFT', row.keep, 'LEFT', -Pixel.Scale(RESTOCK.labelW), 0)
	row.keep:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMRIGHT', Pixel.Scale(PANEL.textGap + RESTOCK.labelW), 0)
	row.need:SetPoint('LEFT', row.keep, 'RIGHT', Pixel.Scale(PANEL.needGap), 0)

	row.remove = BUILib.Controls.Icon(row, {
		preset = 'close', size = RESTOCK.boxH, idleColor = { Painter.Color('skinLabel') },
		tooltip = 'Remove', onClick = Restock.OnRemove,
	}).frame
	row.remove:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -Pixel.Scale(PANEL.edge), bottom)

	row.tick = Skin.SmallButton(row, RESTOCK.boxH, RESTOCK.boxH, '')
	row.tick:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -Pixel.Scale(PANEL.edge), bottom)
	row.tick:SetScript('OnClick', Restock.OnTick)
	row.tick.mark = row.tick:CreateTexture(nil, 'OVERLAY')
	row.tick.mark:SetTexture(BUILib.GetLibMedia('check'))
	row.tick.mark:SetSize(Pixel.Scale(RESTOCK.tick), Pixel.Scale(RESTOCK.tick))
	row.tick.mark:SetPoint('CENTER')
	Painter.Tint(row.tick.mark, 'skinText')
	return row
end

function Restock.View(record)
	local itemID = record.itemID
	local have = Materials.Owned(itemID)
	local inMail = Restock.InMail(itemID, have)
	local view = {
		key = Restock.Key(itemID), itemID = itemID, count = record.keep, have = have,
		inMail = inMail, missing = math.max(0, record.keep - have - inMail), record = record,
	}
	if Restock.found then return view end
	if inMail > 0 and view.missing == 0 then
		view.standing = 'bought'
	else
		view.standing = Materials.Standing(view)
	end
	return view
end

function Restock.NeedText(view)
	local words = ('have %d'):format(view.have)
	if view.inMail > 0 then words = ('%s, %d in the mail'):format(words, view.inMail) end
	if view.missing > 0 and not Restock.found then words = ('%s, buys %d'):format(words, view.missing) end
	local rank = C_TradeSkillUI.GetItemReagentQualityByItemInfo(view.itemID) or C_TradeSkillUI.GetItemCraftedQualityByItemInfo(view.itemID)
	if rank then words = ('Rank %d, %s'):format(rank, words) end
	return words
end

function Restock.PaintRow(row, view, isNext)
	local record = view.record
	local finding = Restock.found ~= nil
	row.record = record
	Panel.PaintBaseRow(row, view, isNext)
	row.need:SetText(Restock.NeedText(view))
	if finding then row.cost:SetText(record.price and MoneyText(record.price) or '') end
	if not row.keep:HasFocus() then row.keep:SetText(tostring(record.keep)) end
	row.remove:SetShown(not finding)
	row.tick:SetShown(finding)
	row.tick.mark:SetShown(record.ticked == true)
end

function Restock.Groups()
	local groups = {}
	if Restock.found then
		groups[1] = { title = 'In your bags', views = {} }
		for kind, title in ipairs(KINDS) do groups[kind + 1] = { title = 'Auction house: ' .. title, views = {} } end
		for _, find in ipairs(Restock.found) do
			local index = find.inBags and 1 or Restock.Kind(find.itemID) + 1
			table.insert(groups[index].views, Restock.View(find))
		end
		return groups
	end
	for kind, title in ipairs(KINDS) do groups[kind] = { title = title, views = {} } end
	for _, entry in ipairs(Restock.List()) do
		table.insert(groups[Restock.Kind(entry.itemID)].views, Restock.View(entry))
	end
	return groups
end

function Restock.Heading(index)
	local heading = Restock.headings[index]
	if heading then return heading end
	heading = Text(Panel.frame.child, 11, 'skinLabel', 'LEFT', BodyFont())
	Restock.headings[index] = heading
	return heading
end

function Restock.Row(index)
	local row = Restock.rows[index]
	if row then return row end
	row = Restock.NewRow(Panel.frame.child)
	Restock.rows[index] = row
	return row
end

function Restock.HideRows()
	for _, row in ipairs(Restock.rows) do row:Hide() end
	for _, heading in ipairs(Restock.headings) do heading:Hide() end
end

function Restock.PaintGroups(groups, nextView)
	local child = Panel.frame.child
	local offset, rowIndex, headingIndex = 0, 0, 0
	for _, group in ipairs(groups) do
		if #group.views > 0 then
			headingIndex = headingIndex + 1
			local heading = Restock.Heading(headingIndex)
			heading:SetText(group.title)
			heading:ClearAllPoints()
			heading:SetPoint('BOTTOMLEFT', child, 'TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(offset + RESTOCK.headingH - RESTOCK.headingGap))
			heading:Show()
			offset = offset + RESTOCK.headingH
			for _, view in ipairs(group.views) do
				rowIndex = rowIndex + 1
				local row = Restock.Row(rowIndex)
				row:ClearAllPoints()
				row:SetPoint('TOPLEFT', child, 'TOPLEFT', 0, -Pixel.Scale(offset))
				row:SetPoint('TOPRIGHT', child, 'TOPRIGHT', 0, -Pixel.Scale(offset))
				Restock.PaintRow(row, view, view == nextView)
				offset = offset + PANEL.rowH
			end
		end
	end
	for index = rowIndex + 1, #Restock.rows do Restock.rows[index]:Hide() end
	for index = headingIndex + 1, #Restock.headings do Restock.headings[index]:Hide() end
	child:SetHeight(math.max(Pixel.PixelSize(1), Pixel.Scale(offset)))
	return rowIndex
end

function Restock.PaintScanFooter()
	local panel = Panel.frame
	local tickedCount = 0
	for _, find in ipairs(Restock.found) do
		if find.ticked then tickedCount = tickedCount + 1 end
	end
	panel.addFound.label:SetText(tickedCount > 0 and ('Add %d'):format(tickedCount) or 'Add')
	panel.addFound:SetEnabled(tickedCount > 0)
	Painter.Text(panel.addFound.label, tickedCount > 0 and 'skinText' or 'skinLabel')
	panel.scanNote:SetText(Restock.browsing and 'Scanning the auction house...' or Restock.scanNote or '')
end

function Restock.PaintParts()
	local panel = Panel.frame
	local finding = Restock.found ~= nil
	for _, row in ipairs(Panel.rows) do row:Hide() end
	for _, track in pairs(panel.tracks) do track:Hide() end
	panel.recipe:Hide()
	panel.rule:Show()
	panel.strip:Show()
	panel.scan:SetShown(not finding)
	panel.stripText:SetText(finding and 'Tick what you want to keep stocked' or 'Shift-click or drop an item here')
	panel.footer:SetShown(not finding)
	panel.scanFooter:SetShown(finding)
	panel.area:SetPoint('BOTTOMRIGHT', finding and panel.scanFooter or panel.footer, 'TOPRIGHT')
	Panel.SetListTop(Panel.BodyTop() + BUTTON_H + PANEL.listGap)
end

function Restock.Paint()
	local panel = Panel.frame
	Restock.PaintParts()
	local groups = Restock.Groups()
	local nextView
	if Restock.found then
		Restock.PaintScanFooter()
	else
		local views = {}
		for _, group in ipairs(groups) do
			for _, view in ipairs(group.views) do
				views[#views + 1] = view
				if view.standing == 'pricing' then Prices.Ask(view.itemID) end
			end
		end
		nextView = Panel.PaintFooter(views)
	end
	local shownCount = Restock.PaintGroups(groups, nextView)
	local emptyWords = Restock.found and 'Nothing new to add' or 'Nothing to restock yet'
	panel.empty:SetText(emptyWords)
	panel.empty:SetShown(shownCount == 0 and not Restock.browsing)
end

function Restock.Build(panel, innerWidth)
	local edge = Pixel.Scale(PANEL.edge)
	local strip = CreateFrame('Frame', nil, panel)
	strip:SetPoint('TOPLEFT', edge, -Pixel.Scale(Panel.BodyTop()))
	strip:SetSize(Pixel.Scale(innerWidth), Pixel.Scale(BUTTON_H))
	panel.strip = strip
	panel.stripText = Text(strip, 11, 'skinLabel', 'LEFT', BodyFont())
	panel.stripText:SetPoint('LEFT')
	panel.scan = Skin.SmallButton(strip, RESTOCK.scanW, BUTTON_H, 'Scan')
	Pixel.ApplyFont(panel.scan.label, 11, BodyFont(), '')
	panel.scan:SetPoint('RIGHT')
	panel.scan:SetScript('OnClick', Restock.Scan)
	panel.scan:HookScript('OnEnter', function(button) BUILib.Widget.ShowTip(button, SCAN_TIP) end)
	panel.scan:HookScript('OnLeave', BUILib.Widget.HideTip)

	local footer = CreateFrame('Frame', nil, panel)
	footer:SetPoint('BOTTOMLEFT')
	footer:SetPoint('BOTTOMRIGHT')
	footer:SetHeight(Pixel.Scale(RESTOCK.footerH))
	panel.scanFooter = footer
	Panel.FooterLine(footer)

	local buttonWidth = (innerWidth - RESTOCK.buttonGap) / 2
	local cancel = Skin.SmallButton(footer, buttonWidth, PANEL.buyH, 'Cancel')
	Pixel.ApplyFont(cancel.label, 13, BodyFont(), '')
	cancel:SetPoint('BOTTOMLEFT', edge, edge)
	cancel:SetScript('OnClick', Restock.OnCancelScan)
	panel.addFound = Skin.SmallButton(footer, buttonWidth, PANEL.buyH, 'Add')
	Pixel.ApplyFont(panel.addFound.label, 13, BodyFont(), '')
	panel.addFound:SetPoint('BOTTOMRIGHT', -edge, edge)
	panel.addFound:SetScript('OnClick', Restock.OnAddFound)
	panel.scanNote = Text(footer, 11, 'skinLabel', 'LEFT', BodyFont())
	panel.scanNote:SetPoint('BOTTOMLEFT', cancel, 'TOPLEFT', 0, Pixel.Scale(PANEL.footerGap))

	panel:SetScript('OnReceiveDrag', Restock.OnDrop)
	panel:SetScript('OnMouseUp', Restock.OnDrop)
	hooksecurefunc('HandleModifiedItemClick', Restock.OnItemLink)
end

function Panel.Build()
	local panel = Skin.CreatePanelWindow('Saved recipes', Panel.Dismiss)
	panel:SetWidth(Pixel.Scale(PANEL.width))
	panel:EnableMouse(true)
	Panel.frame = panel

	local innerWidth = PANEL.width - PANEL.edge * 2
	panel.tabs = Skin.Segments(panel, innerWidth, BUTTON_H, { 'Recipes', 'Restock' }, Panel.PickTab)
	panel.tabs:SetPoint('TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(PANEL.titleH + PANEL.topGap))
	for _, segment in ipairs(panel.tabs.segments) do Pixel.ApplyFont(segment.label, 11, BodyFont(), '') end
	panel.recipe = Panel.BuildRecipeBox(panel, innerWidth)
	panel.tracks = { [2] = Panel.BuildTrack(panel, innerWidth, 2), [3] = Panel.BuildTrack(panel, innerWidth, 3) }
	Panel.BuildFooter(panel, innerWidth)
	Restock.Build(panel, innerWidth)

	panel.rule = panel:CreateTexture(nil, 'ARTWORK')
	panel.rule:SetHeight(Pixel.PixelSize(1))
	Painter.Fill(panel.rule, 'skinBorder')

	panel.area = CreateFrame('Frame', nil, panel)
	panel.scroll, panel.child = Skin.CreateScrollArea(panel.area, PANEL.rowH, 0)
	panel.empty = Skin.CreateEmptyText(panel, panel)
end

function Panel.Dock()
	local panel = Panel.frame
	local auction = AuctionHouseFrame
	local gap = Pixel.Scale(PANEL.gap)
	panel:ClearAllPoints()
	panel:SetPoint('TOPLEFT', auction, 'TOPRIGHT', gap, 0)
	panel:SetPoint('BOTTOMLEFT', auction, 'BOTTOMRIGHT', gap, 0)
	panel:SetFrameStrata(auction:GetFrameStrata())
end

function Panel.Open()
	if not Panel.frame then Panel.Build() end
	Panel.Dock()
	Panel.frame:Show()
	Panel.opener:Hide()
	Panel.Paint()
end

function Panel.Refresh()
	if not Panel.atAuctionHouse or Panel.dismissed then return end
	if not AuctionHouseFrame then return end
	local shown = Panel.frame ~= nil and Panel.frame:IsShown()
	if not shown and #Saved.List() == 0 and #Restock.List() == 0 then return end
	Panel.Open()
end

function Panel.PopOut()
	Panel.dismissed = false
	Panel.Open()
end

function Panel.BuildOpener()
	if Panel.opener then return end
	local auction = AuctionHouseFrame
	local opener = Skin.SmallButton(auction, OPENER.width, OPENER.height, 'Recipes and restock')
	Pixel.ApplyFont(opener.label, 11, BodyFont(), '')
	opener.label:ClearAllPoints()
	opener.label:SetPoint('LEFT', Pixel.Scale(OPENER.inset), 0)
	opener:SetPoint('TOPLEFT', auction, 'TOPRIGHT', Pixel.Scale(PANEL.gap), 0)
	opener:SetScript('OnClick', Panel.PopOut)

	local arrow = opener:CreateTexture(nil, 'OVERLAY')
	arrow:SetSize(Pixel.Scale(OPENER.arrow), Pixel.Scale(OPENER.arrow))
	arrow:SetPoint('RIGHT', -Pixel.Scale(OPENER.inset), 0)
	arrow:SetTexture(BUILib.GetLibMedia('dropdown'))
	arrow:SetRotation(math.pi / 2)
	Painter.Tint(arrow, 'skinLabel')
	Panel.opener = opener
end

function Panel.OnAuctionReady()
	if not Panel.atAuctionHouse or not AuctionHouseFrame then return end
	Panel.BuildOpener()
	Panel.opener:Show()
	Panel.Refresh()
end

Panel.ReadySoon = BUI.Dispatcher.New(Panel.OnAuctionReady)

function Live.COMMODITY_SEARCH_RESULTS_UPDATED(itemID)
	Prices.Arrived(itemID)
end

Live.COMMODITY_SEARCH_RESULTS_ADDED = Live.COMMODITY_SEARCH_RESULTS_UPDATED

function Live.COMMODITY_SEARCH_RESULTS_RECEIVED()
	if Prices.inFlight then Prices.Arrived(Prices.inFlight) end
end

function Live.ITEM_SEARCH_RESULTS_UPDATED(itemKey)
	Prices.Arrived(itemKey.itemID)
end

Live.ITEM_SEARCH_RESULTS_ADDED = Live.ITEM_SEARCH_RESULTS_UPDATED

function Live.AUCTION_HOUSE_THROTTLED_SYSTEM_READY()
	Prices.Pump()
end

function Live.AUCTION_HOUSE_BROWSE_RESULTS_UPDATED()
	Restock.ReadBrowse()
end

function Live.AUCTION_HOUSE_BROWSE_FAILURE()
	Restock.BrowseFailed()
end

function Live.COMMODITY_PRICE_UPDATED(_, totalPrice)
	Purchase.OnQuote(totalPrice)
end

function Live.COMMODITY_PRICE_UNAVAILABLE()
	Purchase.Fail('None for sale right now.')
end

Live.COMMODITY_PRICE_UNAVAILABLE_SELF_FOUND = Live.COMMODITY_PRICE_UNAVAILABLE

function Live.COMMODITY_PURCHASE_SUCCEEDED()
	Purchase.Done()
end

function Live.COMMODITY_PURCHASE_FAILED()
	Purchase.Fail('The purchase failed. Press Buy again.')
end

function Live.BAG_UPDATE_DELAYED()
	Panel.PaintSoon()
end

function Live.GET_ITEM_INFO_RECEIVED()
	if Panel.waitingForItems then Panel.PaintSoon() end
end

local function OnLiveEvent(event, ...)
	Live[event](...)
end

function Panel.Enabled()
	return BUI.GetDB().automation.ahRestockPanel
end

function Panel.OnAuctionShow()
	if not Panel.Enabled() then
		if Panel.opener then Panel.opener:Hide() end
		return
	end
	Panel.atAuctionHouse = true
	Panel.dismissed = false
	wipe(Panel.bought)
	Prices.Forget()
	for _, event in ipairs(LIVE_EVENTS) do BUI.Events:Register(event, OWNER, OnLiveEvent) end
	Panel.ReadySoon()
end

function Panel.OnAuctionClosed()
	if not Panel.atAuctionHouse then return end
	Panel.atAuctionHouse = false
	if Purchase.state then Purchase.Fail(nil) end
	Purchase.note = nil
	Restock.CloseScan()
	for _, event in ipairs(LIVE_EVENTS) do BUI.Events:Unregister(event, OWNER) end
	if Panel.frame then Panel.frame:Hide() end
end

function Orders.Page()
	local frame = ProfessionsCustomerOrdersFrame
	return frame and frame.BrowseOrders
end

function Orders.OnButton(button)
	local option = button:GetParent().option
	if Saved.Find(option.spellID) then
		Saved.Remove(option.spellID)
	else
		Saved.Add(option)
	end
end

function Orders.NewControl(parent, look)
	local control = CreateFrame('Frame', nil, parent)
	control:SetSize(Pixel.Scale(look.width), Pixel.Scale(look.height))
	control:SetFrameLevel(parent:GetFrameLevel() + 5)

	control.button = Skin.SmallButton(control, look.buttonW, look.height, '')
	Pixel.ApplyFont(control.button.label, look.font, BodyFont(), '')
	control.button:SetPoint('RIGHT')
	control.button:SetScript('OnClick', Orders.OnButton)

	control.tick = control:CreateTexture(nil, 'OVERLAY')
	control.tick:SetTexture(BUILib.GetLibMedia('check'))
	control.tick:SetSize(Pixel.Scale(look.tick), Pixel.Scale(look.tick))
	control.tick:SetPoint('RIGHT', control.button, 'LEFT', -Pixel.Scale(look.tickGap), 0)
	Painter.Tint(control.tick, 'skinText')
	return control
end

function Orders.PaintControl(control, option, saved)
	control.option, control.isSaved = option, saved
	control.button.label:SetText(saved and 'Remove' or 'Save recipe')
	Painter.Text(control.button.label, saved and 'skinText' or 'skinLabel')
	control.tick:SetShown(saved)
end

function Orders.OnAddEnter(button)
	Painter.Tint(button.glyph, 'skinText')
	BUILib.Widget.ShowTip(button, 'Save recipe')
end

function Orders.OnAddLeave(button)
	Painter.Tint(button.glyph, 'skinLabel')
	BUILib.Widget.HideTip()
end

function Orders.OnRemoveEnter(button)
	BUILib.Widget.SetGlyph(button.icon, BUILib.GetLibMedia('x'))
end

function Orders.OnRemoveLeave(button)
	BUILib.Widget.SetGlyph(button.icon, BUILib.GetLibMedia('check'))
end

function Orders.NewRowControl(row)
	local control = CreateFrame('Frame', nil, row)
	local size = Pixel.Scale(ROW_CONTROL.size)
	control:SetSize(size, size)
	control:SetFrameLevel(row:GetFrameLevel() + 5)
	control:SetPoint('RIGHT', row, 'RIGHT', -ROW_CONTROL.starRoom, 0)

	local add = Skin.SmallButton(control, ROW_CONTROL.size, ROW_CONTROL.size, '')
	add:SetAllPoints()
	add.glyph = add:CreateTexture(nil, 'OVERLAY')
	BUILib.Widget.SetGlyph(add.glyph, BUILib.GetLibMedia('plus'))
	add.glyph:SetSize(Pixel.Scale(ROW_CONTROL.glyph), Pixel.Scale(ROW_CONTROL.glyph))
	add.glyph:SetPoint('CENTER')
	Painter.Tint(add.glyph, 'skinLabel')
	add:SetScript('OnClick', Orders.OnButton)
	add:HookScript('OnEnter', Orders.OnAddEnter)
	add:HookScript('OnLeave', Orders.OnAddLeave)
	control.add = add

	local remove = BUILib.Controls.Icon(control, {
		icon = 'check', size = ROW_CONTROL.size, iconScale = ROW_CONTROL.tickScale, idleColor = { Painter.Color('skinText') },
		hoverColor = { Painter.Color('skinText') }, tooltip = 'Remove', onClick = Orders.OnButton,
	}).frame
	remove:SetAllPoints()
	remove:HookScript('OnEnter', Orders.OnRemoveEnter)
	remove:HookScript('OnLeave', Orders.OnRemoveLeave)
	control.remove = remove
	return control
end

function Orders.PaintRow(row)
	local option = row.option
	if not option or not option.spellID then return end
	local control = Orders.controls[row]
	if not control then
		control = Orders.NewRowControl(row)
		Orders.controls[row] = control
	end
	local saved = Saved.Find(option.spellID) ~= nil
	if control.option == option and control.isSaved == saved then return end
	control.option, control.isSaved = option, saved
	control.add:SetShown(not saved)
	control.remove:SetShown(saved)
end

function Saved.OptionFor(spellID)
	local schematic = C_TradeSkillUI.GetRecipeSchematic(spellID, false)
	if not schematic then return nil end
	local itemID = schematic.outputItemID
	local quality = itemID and C_Item.GetItemQualityByID(itemID)
	return { spellID = spellID, itemID = itemID, itemName = schematic.name, quality = quality, icon = schematic.icon }
end

function Orders.FormOption(form)
	local order = form.order
	if not order or not order.spellID or order.isRecraft then return nil end
	return Saved.OptionFor(order.spellID)
end

function Orders.PaintForm()
	local control = Orders.formControl
	if not control then return end
	local option = Orders.FormOption(Orders.form)
	control:SetShown(option ~= nil)
	if not option then return end
	Orders.PaintControl(control, option, Saved.Find(option.spellID) ~= nil)
end

function Orders.BuildFormControl(form)
	local control = Orders.NewControl(form, FORM_CONTROL)
	control:SetPoint('LEFT', form.BackButton, 'RIGHT', Pixel.Scale(FORM_CONTROL.gap), 0)
	Orders.form = form
	Orders.formControl = control
	hooksecurefunc(form, 'Init', Orders.PaintForm)
end

function Orders.PaintSavedButton()
	local button = Orders.savedButton
	if not button then return end
	local count = #Saved.List()
	button.label:SetText(('Saved %d'):format(count))
	Painter.Text(button.label, count > 0 and 'skinText' or 'skinLabel')
end

function Orders.RemoveFromMenu(item)
	Saved.Remove(item.spellID)
end

function Orders.SavedMenu(button)
	local list = Saved.List()
	if #list == 0 then return end
	local items = { { title = 'Click a recipe to remove it' } }
	for _, entry in ipairs(list) do
		local red, green, blue = RecipeColour(entry)
		items[#items + 1] = {
			text = entry.name, color = { red, green, blue }, spellID = entry.spellID, callback = Orders.RemoveFromMenu,
			itemID = entry.itemID, onEnter = ShowRecipeItem, onLeave = HideRecipeItem,
		}
	end
	Skin.ContextMenu(items, { width = Pixel.Scale(MENU_W), anchor = button, point = 'TOPLEFT', relPt = 'BOTTOMLEFT', offsetY = Pixel.Scale(-2), compact = true })
end

function Orders.BuildSavedButton(searchBar)
	local button = Skin.SmallButton(searchBar, SAVED_BUTTON.width, BUTTON_H, '')
	Pixel.ApplyFont(button.label, 11, BodyFont(), '')
	button:SetPoint('LEFT', searchBar.SearchBox, 'RIGHT', Pixel.Scale(SAVED_BUTTON.gap), 0)
	button:SetScript('OnClick', Orders.SavedMenu)
	Orders.savedButton = button
end

function Orders.Sweep()
	Skin.ForEachScrollFrame(Orders.Page().RecipeList.ScrollBox, Orders.PaintRow)
end

function Orders.Refresh()
	if not Orders.installed then return end
	Orders.Sweep()
	Orders.PaintSavedButton()
	Orders.PaintForm()
end

function Orders.Install()
	if Orders.installed then return end
	local page = Orders.Page()
	if not page then return end
	Orders.installed = true
	Orders.BuildSavedButton(page.SearchBar)
	Orders.BuildFormControl(ProfessionsCustomerOrdersFrame.Form)
	hooksecurefunc(page.RecipeList.ScrollBox, 'Update', Orders.Sweep)
	Orders.Refresh()
end

function Crafting.Option()
	local info = Crafting.form:GetRecipeInfo()
	if not info or not info.recipeID or info.isRecraft then return nil end
	return Saved.OptionFor(info.recipeID)
end

function Crafting.Paint()
	local control = Crafting.control
	if not control then return end
	local option = Crafting.Option()
	control:SetShown(option ~= nil)
	if not option then return end
	Orders.PaintControl(control, option, Saved.Find(option.spellID) ~= nil)
end

function Crafting.Install()
	if Crafting.control then return end
	local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local form = page and page.SchematicForm
	if not form then return end
	Crafting.form = form
	local control = Orders.NewControl(form, FORM_CONTROL)
	control:SetPoint('TOPRIGHT', form.TrackRecipeCheckbox.Text, 'BOTTOMRIGHT', 0, -Pixel.Scale(CRAFTING_DROP))
	Crafting.control = control
	hooksecurefunc(form, 'Init', Crafting.Paint)
	Crafting.Paint()
end

function Recipes.ApplyPanelSetting()
	if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then return end
	Panel.OnAuctionClosed()
	Panel.OnAuctionShow()
end

function Recipes.Changed()
	Orders.Refresh()
	Crafting.Paint()
	Panel.Refresh()
end

BUI.Events:Register('AUCTION_HOUSE_SHOW', OWNER, Panel.OnAuctionShow)
BUI.Events:Register('AUCTION_HOUSE_CLOSED', OWNER, Panel.OnAuctionClosed)
EventUtil.ContinueOnAddOnLoaded(ORDERS_ADDON, Orders.Install)
EventUtil.ContinueOnAddOnLoaded(PROFESSIONS_ADDON, Crafting.Install)
