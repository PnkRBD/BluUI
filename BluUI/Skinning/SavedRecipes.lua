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
	footerH = 112, buyH = 32, buyGap = 6, footerGap = 8, bar = 2,
}
local ROW_CONTROL = { size = 16, glyph = 10, tickScale = 0.75, starRoom = 24 }
local FORM_CONTROL = { width = 136, buttonW = 104, height = 22, font = 11, tick = 12, tickGap = 8, gap = 4 }
local CRAFTING_DROP = 10
local PROFESSIONS_ADDON = 'Blizzard_Professions'
local SAVED_BUTTON = { width = 76, gap = 8 }
local OPENER = { width = 132, height = 22, inset = 6, rise = 13 }
local MENU_W = 280
local BUY_ALL_TIP = 'Buys what every saved recipe is missing, one item per click. Roll the mouse wheel over it to go faster.'
local QUOTE_WAIT = 10
local PRICE_TICK = 0.25
local PRICE_WAIT = 4
local PRICE_TRIES = 2
local NEXT_ROW_ALPHA = 0.05
local DONE_ALPHA = 0.45
local BOUGHT_COLOUR = { 0.44, 0.82, 0.55 }
local TRADEABLE_BINDS = { [Enum.ItemBind.None] = true, [Enum.ItemBind.OnEquip] = true, [Enum.ItemBind.OnUse] = true }
local PRICE_SORTS = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
local LIVE_EVENTS = {
	'COMMODITY_SEARCH_RESULTS_UPDATED', 'COMMODITY_SEARCH_RESULTS_ADDED', 'COMMODITY_SEARCH_RESULTS_RECEIVED',
	'ITEM_SEARCH_RESULTS_UPDATED', 'ITEM_SEARCH_RESULTS_ADDED', 'AUCTION_HOUSE_THROTTLED_SYSTEM_READY',
	'COMMODITY_PRICE_UPDATED', 'COMMODITY_PRICE_UNAVAILABLE', 'COMMODITY_PRICE_UNAVAILABLE_SELF_FOUND',
	'COMMODITY_PURCHASE_SUCCEEDED', 'COMMODITY_PURCHASE_FAILED', 'BAG_UPDATE_DELAYED', 'GET_ITEM_INFO_RECEIVED',
}
local COST_WORDS = {
	owned = 'Have it', bought = 'Bought', unsold = 'Not sold', pricing = 'Checking', none = 'None for sale',
}

local Recipes = {}
BUI.SavedRecipes = Recipes

local Saved = {}
local Materials = {}
local Prices = { asked = {}, ready = {}, queue = {}, tries = {} }
local Purchase = {}
local Panel = { rows = {}, bought = {} }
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

function Materials.Have(line, itemID)
	if line.ranked then return C_Item.GetItemCount(itemID, true, false, true, true) end
	local have = 0
	for _, alternative in ipairs(line.itemIDs) do
		have = have + C_Item.GetItemCount(alternative, true, false, true, true)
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
	Panel.bought[Purchase.view.key] = true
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

function Panel.RemovePicked()
	local entry = Panel.Picked()
	if entry then Saved.Remove(entry.spellID) end
end

function Panel.RecipeMenu(box)
	local picked = Panel.Picked()
	local items = {}
	for _, entry in ipairs(Saved.List()) do
		local red, green, blue = RecipeColour(entry)
		items[#items + 1] = {
			text = entry.name, color = { red, green, blue }, spellID = entry.spellID, checked = entry == picked, callback = Panel.Pick,
		}
	end
	items[#items + 1] = { separator = true }
	items[#items + 1] = { text = 'Remove this recipe', callback = Panel.RemovePicked }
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

function Panel.NewRow(parent)
	local row = CreateFrame('Frame', nil, parent)
	row:SetHeight(Pixel.Scale(PANEL.rowH))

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

	row.each = Text(row, 10, 'skinLabel', 'RIGHT', BodyFont())
	row.each:SetPoint('BOTTOMRIGHT', row, 'BOTTOMRIGHT', -Pixel.Scale(PANEL.edge), Pixel.Scale((PANEL.rowH - PANEL.icon) / 2))
	row.need = Text(row, 10, 'skinLabel', 'LEFT', BodyFont())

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

function Panel.PaintRow(row, entry, view, isNext)
	row.entry, row.view = entry, view
	local name = C_Item.GetItemNameByID(view.itemID)
	if not name then
		Panel.waitingForItems = true
		C_Item.RequestLoadItemDataByID(view.itemID)
	end
	row.icon:SetTexture(C_Item.GetItemIconByID(view.itemID))
	row.name:SetText(name or '')
	row.cost:SetText(Panel.CostText(view))
	row.need:SetText(Panel.NeedText(view))
	row.each:SetText(Panel.EachText(view))
	Panel.PaintPips(row, view)

	local settled = view.standing == 'owned' or view.standing == 'bought' or view.standing == 'unsold'
	local alpha = settled and DONE_ALPHA or 1
	row.icon:SetAlpha(alpha)
	row.name:SetAlpha(alpha)
	row.need:SetAlpha(alpha)
	for _, pip in ipairs(row.pips) do pip:SetAlpha(alpha) end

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
	for _, view in ipairs(views) do
		if view.standing == 'pricing' then return 'Checking prices', '' end
	end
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

	local canBuy = nextView ~= nil and not Purchase.state
	panel.buy:SetEnabled(canBuy)
	Painter.Text(panel.buy.label, canBuy and 'skinText' or 'skinLabel')
	return nextView
end

function Panel.AllViews()
	local all = {}
	for _, entry in ipairs(Saved.List()) do
		local views = Materials.Views(entry)
		for _, view in ipairs(views) do
			view.entry = entry
			all[#all + 1] = view
		end
	end
	return all
end

function Panel.PaintBuyAll()
	local panel = Panel.frame
	local total, left, nextView = 0, 0, nil
	for _, view in ipairs(Panel.AllViews()) do
		if view.standing == 'pricing' then Prices.Ask(view.itemID) end
		if view.standing == 'ready' then
			total = total + view.cost
			left = left + 1
			nextView = nextView or view
		end
	end
	Panel.nextAllView = nextView
	Panel.allTotal = total
	panel.buyAll.label:SetText(left > 0 and ('Buy all (%d)'):format(left) or 'Buy all')
	local canBuy = nextView ~= nil and not Purchase.state
	panel.buyAll:SetEnabled(canBuy)
	Painter.Text(panel.buyAll.label, canBuy and 'skinText' or 'skinLabel')
end

function Panel.BuyAllTip(button)
	local lines = { BUY_ALL_TIP }
	if Panel.allTotal and Panel.allTotal > 0 then
		lines[#lines + 1] = 'All saved recipes: ' .. MoneyText(Panel.allTotal)
	end
	BUILib.Widget.ShowTip(button, table.concat(lines, '\n'))
end

function Panel.PaintTrack(entry, rankCount)
	local panel = Panel.frame
	for count, track in pairs(panel.tracks) do
		track:SetShown(count == rankCount)
	end
	local track = panel.tracks[rankCount]
	if track then track.Select(math.min(entry.rank or rankCount, rankCount)) end

	local top = PANEL.titleH + PANEL.topGap + PANEL.boxH + PANEL.listGap
	if track then top = top + PANEL.trackGap + BUTTON_H end
	panel.area:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, -Pixel.Scale(top))
	panel.rule:SetPoint('TOPLEFT', panel, 'TOPLEFT', 0, -Pixel.Scale(top))
	panel.rule:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', 0, -Pixel.Scale(top))
end

function Panel.PaintEmpty()
	local panel = Panel.frame
	for _, row in ipairs(Panel.rows) do row:Hide() end
	for _, track in pairs(panel.tracks) do track:Hide() end
	panel.recipe:Hide()
	panel.footer:Hide()
	panel.rule:Hide()
	panel.empty:Show()
end

function Panel.Paint()
	local panel = Panel.frame
	if not panel or not panel:IsShown() then return end
	Panel.waitingForItems = nil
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
	Panel.PaintBuyAll()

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

function Panel.OnBuyAll()
	if Purchase.state then return end
	local view = Panel.nextAllView
	if not view then return end
	if view.cost > GetMoney() then
		Purchase.note = 'Not enough gold.'
		Panel.Paint()
		return
	end
	Panel.pickedSpellID = view.entry.spellID
	Purchase.Start(view)
	Panel.Paint()
end

function Panel.Dismiss()
	Panel.dismissed = true
	if Panel.frame then Panel.frame:Hide() end
end

function Panel.BuildRecipeBox(panel, innerWidth)
	local box = Skin.SmallButton(panel, innerWidth, PANEL.boxH, '')
	box:SetPoint('TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(PANEL.titleH + PANEL.topGap))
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

function Panel.BuildFooter(panel, innerWidth)
	local footer = CreateFrame('Frame', nil, panel)
	footer:SetPoint('BOTTOMLEFT')
	footer:SetPoint('BOTTOMRIGHT')
	footer:SetHeight(Pixel.Scale(PANEL.footerH))
	panel.footer = footer

	local line = footer:CreateTexture(nil, 'ARTWORK')
	line:SetPoint('TOPLEFT')
	line:SetPoint('TOPRIGHT')
	line:SetHeight(Pixel.PixelSize(1))
	Painter.Fill(line, 'skinBorder')

	local edge = Pixel.Scale(PANEL.edge)
	local buttonWidth = (innerWidth - PANEL.buyGap) / 2
	panel.buy = Skin.SmallButton(footer, buttonWidth, PANEL.buyH, 'Buy')
	Pixel.ApplyFont(panel.buy.label, 13, BodyFont(), '')
	panel.buy:SetPoint('BOTTOMLEFT', edge, edge)
	panel.buy:SetScript('OnClick', Panel.OnBuy)
	panel.buy:EnableMouseWheel(true)
	panel.buy:SetScript('OnMouseWheel', Panel.OnBuy)

	panel.buyAll = Skin.SmallButton(footer, buttonWidth, PANEL.buyH, 'Buy all')
	Pixel.ApplyFont(panel.buyAll.label, 13, BodyFont(), '')
	panel.buyAll:SetPoint('BOTTOMRIGHT', -edge, edge)
	panel.buyAll:SetScript('OnClick', Panel.OnBuyAll)
	panel.buyAll:EnableMouseWheel(true)
	panel.buyAll:SetScript('OnMouseWheel', Panel.OnBuyAll)
	panel.buyAll:SetMotionScriptsWhileDisabled(true)
	panel.buyAll:HookScript('OnEnter', Panel.BuyAllTip)
	panel.buyAll:HookScript('OnLeave', BUILib.Widget.HideTip)

	panel.next = Text(footer, 11, 'skinLabel', 'LEFT', BodyFont())
	panel.next:SetPoint('BOTTOMLEFT', panel.buy, 'TOPLEFT', 0, Pixel.Scale(PANEL.footerGap))
	panel.progress = Text(footer, 11, 'skinLabel', 'RIGHT', BodyFont())
	panel.progress:SetPoint('BOTTOMRIGHT', panel.buyAll, 'TOPRIGHT', 0, Pixel.Scale(PANEL.footerGap))
	panel.next:SetPoint('BOTTOMRIGHT', panel.progress, 'BOTTOMLEFT', -Pixel.Scale(PANEL.footerGap), 0)

	local totalLabel = Text(footer, 12, 'skinLabel', 'LEFT', BodyFont())
	totalLabel:SetText('Total')
	totalLabel:SetPoint('BOTTOMLEFT', panel.next, 'TOPLEFT', 0, Pixel.Scale(PANEL.footerGap))
	panel.total = Text(footer, 15, 'skinText', 'RIGHT', BodyFont())
	panel.total:SetPoint('BOTTOMRIGHT', panel.progress, 'TOPRIGHT', 0, Pixel.Scale(PANEL.footerGap))
end

function Panel.Build()
	local panel = Skin.CreatePanelWindow('Saved recipes', Panel.Dismiss)
	panel:SetWidth(Pixel.Scale(PANEL.width))
	panel:EnableMouse(true)
	Panel.frame = panel

	local innerWidth = PANEL.width - PANEL.edge * 2
	panel.recipe = Panel.BuildRecipeBox(panel, innerWidth)
	panel.tracks = { [2] = Panel.BuildTrack(panel, innerWidth, 2), [3] = Panel.BuildTrack(panel, innerWidth, 3) }
	Panel.BuildFooter(panel, innerWidth)

	panel.rule = panel:CreateTexture(nil, 'ARTWORK')
	panel.rule:SetHeight(Pixel.PixelSize(1))
	Painter.Fill(panel.rule, 'skinBorder')

	panel.area = CreateFrame('Frame', nil, panel)
	panel.area:SetPoint('BOTTOMRIGHT', panel.footer, 'TOPRIGHT')
	panel.scroll, panel.child = Skin.CreateScrollArea(panel.area, PANEL.rowH, 0)
	panel.empty = Skin.CreateEmptyText(panel, panel)
	panel.empty:SetText('No saved recipes')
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
	Panel.Paint()
end

function Panel.Refresh()
	if not Panel.atAuctionHouse or Panel.dismissed then return end
	if not AuctionHouseFrame then return end
	local shown = Panel.frame ~= nil and Panel.frame:IsShown()
	if not shown and #Saved.List() == 0 then return end
	Panel.Open()
end

function Panel.Toggle()
	if Panel.frame and Panel.frame:IsShown() then
		Panel.Dismiss()
		return
	end
	Panel.dismissed = false
	Panel.Open()
end

function Panel.BuildOpener()
	if Panel.opener then return end
	local auction = AuctionHouseFrame
	local opener = Skin.SmallButton(auction.SearchBar, OPENER.width, OPENER.height, 'Saved recipes')
	Pixel.ApplyFont(opener.label, 11, BodyFont(), '')
	opener:SetPoint('BOTTOMLEFT', auction.CategoriesList, 'TOPLEFT', OPENER.inset, OPENER.rise)
	opener:SetScript('OnClick', Panel.Toggle)
	Panel.opener = opener
end

function Panel.OnAuctionReady()
	if not Panel.atAuctionHouse or not AuctionHouseFrame then return end
	Panel.BuildOpener()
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

function Panel.OnAuctionShow()
	Panel.atAuctionHouse = true
	Panel.dismissed = false
	wipe(Panel.bought)
	Prices.Forget()
	for _, event in ipairs(LIVE_EVENTS) do BUI.Events:Register(event, OWNER, OnLiveEvent) end
	Panel.ReadySoon()
end

function Panel.OnAuctionClosed()
	Panel.atAuctionHouse = false
	if Purchase.state then Purchase.Fail(nil) end
	Purchase.note = nil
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
		items[#items + 1] = { text = entry.name, color = { red, green, blue }, spellID = entry.spellID, callback = Orders.RemoveFromMenu }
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

function Recipes.Changed()
	Orders.Refresh()
	Crafting.Paint()
	Panel.Refresh()
end

BUI.Events:Register('AUCTION_HOUSE_SHOW', OWNER, Panel.OnAuctionShow)
BUI.Events:Register('AUCTION_HOUSE_CLOSED', OWNER, Panel.OnAuctionClosed)
EventUtil.ContinueOnAddOnLoaded(ORDERS_ADDON, Orders.Install)
EventUtil.ContinueOnAddOnLoaded(PROFESSIONS_ADDON, Crafting.Install)
