local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Widget = BUILib.Widget

local OWNER = 'Skinning.SavedRecipes'
local BUTTON_HEIGHT = BUI.Premade.BUTTON_H
local PANEL = {
	width = 344, gap = 4, edge = 12, title = 36, topGap = 10, trackGap = 8, listGap = 8,
	footer = 112, footerGap = 8, buy = 32, scanFooter = 78, buttonGap = 6, scan = 92,
}
local INNER_WIDTH = PANEL.width - PANEL.edge * 2
local BODY_TOP = PANEL.title + PANEL.topGap + BUTTON_HEIGHT + PANEL.trackGap
local RECIPE_BOX = { height = 30, icon = 18 }
local ROW = { height = 46, icon = 28, bar = 2, textGap = 9, needGap = 8 }
local ROW_INSET = (ROW.height - ROW.icon) / 2
local PIP = { width = 20, height = 16, gap = 2 }
local KEEP = { width = 40, height = 16, label = 28, tick = 10 }
local HEADING = { height = 26, gap = 4 }
local SPINNER = { size = 14, gap = 8, turnSeconds = 1 }
local OPENER = { width = 156, height = 32, inset = 12, arrow = 10 }
local SAVE_SWITCH = { width = 40, height = 22, font = 11, labelGap = 10, right = 10, top = 28, craftingDrop = 10 }
local ORDER_BUTTON = { size = 16, glyph = 10, tickScale = 0.75, starRoom = 24 }
local LIST_MARK = { size = 12, right = 4, gap = 4, nameLeft = 21 }
local SAVED_BUTTON = { width = 76, gap = 8, menuWidth = 280 }

local NEXT_ROW_ALPHA = 0.05
local DONE_ALPHA = 0.45
local BOUGHT_COLOR = { 0.44, 0.82, 0.55 }

local QUOTE_WAIT = 10
local PRICE_TICK, PRICE_WAIT, PRICE_TRIES = 0.25, 4, 2
local BROWSE_WAIT = 8
local DEFAULT_KEEP = 20
local FINDS_PER_KIND = 15

local BUY_TIP = 'Buys what you are missing, one item per click. You can also roll the mouse wheel over it.'
local SCAN_TIP = 'Finds items to add in your bags and on the auction house, and checks the prices on your list again.'
local COST_WORDS = { owned = 'Have it', bought = 'Bought', unsold = 'Not sold', pricing = 'Loading...', none = 'None for sale' }
local IS_DONE = { owned = true, bought = true, unsold = true }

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

local Saved, Materials, Purchase = {}, {}, {}
local Prices = { asked = {}, ready = {}, queue = {}, tries = {} }
local Panel = { rows = {}, bought = {} }
local Restock = { rows = {}, headings = {}, mail = {} }
-- the rows in the order window are Blizzard's, our buttons on them are kept here
local Orders = { controls = setmetatable({}, { __mode = 'k' }) }
local Crafting = { marks = setmetatable({}, { __mode = 'k' }) }

local function UseBodyFont(fontString, size)
	Pixel.ApplyFont(fontString, size, BUI.ThemeFontPath('body'), '')
end

local function Label(parent, size, role, justify)
	return BUI.Premade.Text(parent, size, role, justify or 'LEFT', BUI.ThemeFontPath('body'))
end

local function Button(parent, width, height, text, fontSize)
	local button = Skin.SmallButton(parent, width, height, text)
	UseBodyFont(button.label, fontSize)
	return button
end

local function SetButtonEnabled(button, isEnabled)
	button:SetEnabled(isEnabled)
	Painter.Text(button.label, isEnabled and 'skinText' or 'skinLabel')
end

local function HideFrom(frames, first)
	for index = first, #frames do frames[index]:Hide() end
end

local function OpenMenu(anchor, width, items)
	Skin.ContextMenu(items, { width = width, anchor = anchor, point = 'TOPLEFT', relPt = 'BOTTOMLEFT', offsetY = Pixel.Scale(-2), compact = true })
end

-- to the nearest silver, nobody cares about the copper
local function MoneyText(copper)
	return GetMoneyString(math.floor(copper / 100 + 0.5) * 100, true)
end

local function RecipeColor(entry)
	local quality = entry.quality or (entry.itemID and C_Item.GetItemQualityByID(entry.itemID))
	local color = quality and ITEM_QUALITY_COLORS[quality]
	if not color then return 1, 1, 1 end
	return color.r, color.g, color.b
end

local function ShowItemTip(owner, entry)
	if not entry.itemID then return end
	GameTooltip:SetOwner(owner, 'ANCHOR_RIGHT', Pixel.Scale(PANEL.edge * 2), 0)
	GameTooltip:SetItemByID(entry.itemID)
	GameTooltip:Show()
end

local function HideItemTip()
	GameTooltip:Hide()
end

function Saved.List()
	local global = BUI.db.global
	global.savedRecipes = global.savedRecipes or {}
	return global.savedRecipes
end

-- a recraft has the same spell as the recipe, both can be saved
function Saved.Find(recipe)
	for index, entry in ipairs(Saved.List()) do
		if entry.spellID == recipe.spellID and entry.isRecraft == recipe.isRecraft then return entry, index end
	end
end

function Saved.OnChange()
	Orders.Refresh()
	Crafting.Paint()
	Crafting.PaintList()
	Panel.Refresh()
end

function Saved.Add(option)
	if Saved.Find(option) then return end
	table.insert(Saved.List(), {
		spellID = option.spellID, isRecraft = option.isRecraft, itemID = option.itemID, name = option.itemName,
		quality = option.quality, icon = option.icon, lineRanks = {},
	})
	Saved.OnChange()
end

function Saved.Remove(recipe)
	local _, index = Saved.Find(recipe)
	if not index then return end
	table.remove(Saved.List(), index)
	Saved.OnChange()
end

function Saved.Toggle(option)
	if Saved.Find(option) then
		Saved.Remove(option)
	else
		Saved.Add(option)
	end
end

-- the same fields as the options in Blizzard's order list
function Saved.OptionFor(spellID, isRecraft)
	local schematic = C_TradeSkillUI.GetRecipeSchematic(spellID, isRecraft)
	if not schematic then return nil end
	local name = isRecraft and PROFESSIONS_ORDER_RECRAFT_TITLE_FMT:format(schematic.name) or schematic.name
	local itemID = schematic.outputItemID
	local quality = itemID and C_Item.GetItemQualityByID(itemID)
	return { spellID = spellID, isRecraft = isRecraft or nil, itemID = itemID, itemName = name, quality = quality, icon = schematic.icon }
end

function Saved.MenuItem(entry, callback)
	return {
		text = entry.name, color = { RecipeColor(entry) }, recipe = entry, callback = callback,
		itemID = entry.itemID, onEnter = ShowItemTip, onLeave = HideItemTip,
	}
end

-- a recraft keeps the sparks and extras that are already in the item
function Materials.IsWanted(slot, isRecraft)
	if slot.orderSource == Enum.CraftingOrderReagentSource.Crafter then return false end
	if slot.reagentType == Enum.CraftingReagentType.Basic then return true end
	return not isRecraft and slot.reagentType == Enum.CraftingReagentType.Modifying and slot.required
end

function Materials.Lines(entry)
	local lines, rankCount = {}, 1
	local schematic = C_TradeSkillUI.GetRecipeSchematic(entry.spellID, entry.isRecraft == true)
	for _, slot in ipairs(schematic and schematic.reagentSlotSchematics or {}) do
		local itemIDs = {}
		for _, reagent in ipairs(slot.reagents) do
			if reagent.itemID then table.insert(itemIDs, reagent.itemID) end
		end
		if Materials.IsWanted(slot, entry.isRecraft) and #itemIDs > 0 then
			local isRanked = slot.reagentType == Enum.CraftingReagentType.Basic and #itemIDs > 1
			table.insert(lines, { key = slot.slotIndex, itemIDs = itemIDs, count = slot.quantityRequired, isRanked = isRanked })
			if isRanked then rankCount = math.max(rankCount, #itemIDs) end
		end
	end
	return lines, rankCount
end

-- bags, bank, reagent bank and the warband bank
function Materials.Owned(itemID)
	return C_Item.GetItemCount(itemID, true, false, true, true)
end

function Materials.Have(line, itemID)
	if line.isRanked then return Materials.Owned(itemID) end
	local have = 0
	for _, anyOf in ipairs(line.itemIDs) do have = have + Materials.Owned(anyOf) end
	return have
end

function Materials.IsSold(itemID)
	local bindType = select(14, C_Item.GetItemInfo(itemID))
	if bindType then return TRADEABLE_BINDS[bindType] == true end
	Panel.waitingForItems = true
	C_Item.RequestLoadItemDataByID(itemID)
	return true
end

function Materials.Standing(view)
	if Panel.bought[view.key] then return 'bought' end
	if view.missing == 0 then return 'owned' end
	if not Materials.IsSold(view.itemID) then return 'unsold' end
	local cost, available = Prices.Cost(view.itemID, view.missing)
	if not cost then return 'pricing' end
	if available == 0 then return 'none' end
	view.cost, view.available = cost, available
	return available < view.missing and 'short' or 'ready'
end

function Materials.View(entry, line, rankCount)
	local rank = 1
	if line.isRanked then rank = math.min(entry.lineRanks[line.key] or entry.rank or rankCount, #line.itemIDs) end
	local itemID = line.itemIDs[rank]
	local have = Materials.Have(line, itemID)
	local view = {
		key = (entry.isRecraft and 'recraft:' or '') .. entry.spellID .. ':' .. line.key, line = line, rank = rank, itemID = itemID,
		count = line.count, have = have, missing = math.max(0, line.count - have),
	}
	view.standing = Materials.Standing(view)
	return view
end

function Materials.Views(entry)
	local lines, rankCount = Materials.Lines(entry)
	local views = {}
	for index, line in ipairs(lines) do views[index] = Materials.View(entry, line, rankCount) end
	return views, rankCount
end

function Prices.StopTicker()
	if Prices.ticker then Prices.ticker:Cancel() end
	Prices.ticker = nil
end

function Prices.StartTicker()
	Prices.ticker = Prices.ticker or C_Timer.NewTicker(PRICE_TICK, Prices.Pump)
end

function Prices.Send(itemID)
	Prices.inFlight = itemID
	Prices.sentAt = GetTime()
	Prices.tries[itemID] = (Prices.tries[itemID] or 0) + 1
	C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(itemID), PRICE_SORTS, false)
end

function Prices.GiveUpWaiting()
	local itemID = Prices.inFlight
	Prices.inFlight = nil
	if (Prices.tries[itemID] or 0) < PRICE_TRIES then
		table.insert(Prices.queue, 1, itemID)
	else
		Prices.Arrived(itemID)
	end
end

-- one question at a time
function Prices.Pump()
	if not Panel.atAuctionHouse then return Prices.StopTicker() end
	if Prices.inFlight then
		if GetTime() - Prices.sentAt < PRICE_WAIT then return end
		Prices.GiveUpWaiting()
	end
	if Restock.browsing then return Restock.PumpBrowse() end
	if #Prices.queue == 0 then return Prices.StopTicker() end
	if C_AuctionHouse.IsThrottledMessageSystemReady() then Prices.Send(table.remove(Prices.queue, 1)) end
end

function Prices.Ask(itemID)
	if Prices.asked[itemID] then return end
	Prices.asked[itemID] = true
	table.insert(Prices.queue, itemID)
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
			local taken = math.min(result.quantity - result.numOwnerItems, remaining)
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
	if Purchase.state == 'quote' then C_AuctionHouse.CancelCommoditiesPurchase() end
	Prices.AskAgain(Purchase.view.itemID)
	Purchase.End(note)
end

-- the game only takes this one from a real click or wheel notch
function Purchase.Start(view)
	Purchase.state = 'quote'
	Purchase.view = view
	Purchase.note = nil
	Purchase.timer = C_Timer.NewTimer(QUOTE_WAIT, function() Purchase.Fail('No answer from the auction house. Press Buy again.') end)
	C_AuctionHouse.StartCommoditiesPurchase(view.itemID, view.missing)
end

function Purchase.OnQuote(_, totalPrice)
	if Purchase.state ~= 'quote' then return end
	local view = Purchase.view
	if totalPrice > view.cost then return Purchase.Fail('The price went up. Press Buy again.') end
	Purchase.state = 'confirm'
	C_AuctionHouse.ConfirmCommoditiesPurchase(view.itemID, view.missing)
end

function Purchase.OnBought()
	if Purchase.state ~= 'confirm' then return end
	local view = Purchase.view
	if view.record then
		Restock.NoteBought(view)
	else
		Panel.bought[view.key] = true
	end
	Purchase.End()
end

function Panel.Picked()
	if not tContains(Saved.List(), Panel.pickedRecipe) then Panel.pickedRecipe = Saved.List()[1] end
	return Panel.pickedRecipe
end

function Panel.PaintAfterChange()
	Purchase.note = nil
	Panel.Paint()
end

function Panel.OpenRecipeMenu(box)
	local picked, items = Panel.Picked(), {}
	local function Pick(item)
		Panel.pickedRecipe = item.recipe
		Panel.PaintAfterChange()
	end
	local function Remove(item)
		Saved.Remove(item.recipe)
		if #Saved.List() == 0 then return false end
		Panel.OpenRecipeMenu(box)
		return true
	end
	for index, entry in ipairs(Saved.List()) do
		items[index] = Mixin(Saved.MenuItem(entry, Pick), { checked = entry == picked, onRemove = Remove })
	end
	OpenMenu(box, box:GetWidth(), items)
end

function Panel.PickRank(rank)
	local entry = Panel.Picked()
	if not entry then return end
	entry.rank = rank
	wipe(entry.lineRanks)
	Panel.PaintAfterChange()
end

function Panel.Pip(row, rank)
	local pip = Skin.ToggleButton(row, PIP.width, PIP.height, tostring(rank))
	UseBodyFont(pip.label, 10)
	pip:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMRIGHT', Pixel.Scale(ROW.textGap + (rank - 1) * (PIP.width + PIP.gap)), 0)
	pip:SetScript('OnClick', function()
		row.entry.lineRanks[row.view.line.key] = rank
		Panel.PaintAfterChange()
	end)
	return pip
end

function Panel.BaseRow()
	local row = CreateFrame('Frame', nil, Panel.frame.child)
	row:SetHeight(Pixel.Scale(ROW.height))
	row:SetScript('OnEnter', function() ShowItemTip(row, row.view) end)
	row:SetScript('OnLeave', HideItemTip)
	row:SetMouseMotionEnabled(true)
	row:SetMouseClickEnabled(false)

	row.band = row:CreateTexture(nil, 'BACKGROUND')
	row.band:SetAllPoints()
	row.band:SetColorTexture(1, 1, 1, NEXT_ROW_ALPHA)
	row.bar = Painter.Fill(row:CreateTexture(nil, 'ARTWORK'), 'skinTitle')
	row.bar:SetPoint('TOPLEFT')
	row.bar:SetPoint('BOTTOMLEFT')
	row.bar:SetWidth(Pixel.Scale(ROW.bar))

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Pixel.Scale(ROW.icon), Pixel.Scale(ROW.icon))
	row.icon:SetPoint('LEFT', Pixel.Scale(PANEL.edge), 0)
	Skin.SquareIcon(row, row.icon, 1)

	row.cost = Label(row, 12, 'skinText', 'RIGHT')
	row.cost:SetPoint('TOPRIGHT', -Pixel.Scale(PANEL.edge), -Pixel.Scale(ROW_INSET))
	row.name = Label(row, 12, 'skinText')
	row.name:SetPoint('TOPLEFT', row.icon, 'TOPRIGHT', Pixel.Scale(ROW.textGap), 0)
	row.name:SetPoint('TOPRIGHT', row.cost, 'TOPLEFT', -Pixel.Scale(ROW.textGap), 0)
	row.need = Label(row, 10, 'skinLabel')
	return row
end

function Panel.Row(index)
	local row = Panel.BaseRow()
	local top = -(index - 1) * Pixel.Scale(ROW.height)
	row:SetPoint('TOPLEFT', 0, top)
	row:SetPoint('TOPRIGHT', 0, top)
	row.each = Label(row, 10, 'skinLabel', 'RIGHT')
	row.each:SetPoint('BOTTOMRIGHT', -Pixel.Scale(PANEL.edge), Pixel.Scale(ROW_INSET))
	row.pips = {}
	for rank = 1, 3 do row.pips[rank] = Panel.Pip(row, rank) end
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

function Panel.RowAlpha(view)
	return IS_DONE[view.standing] and DONE_ALPHA or 1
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
	if view.standing == 'bought' then
		row.cost:SetTextColor(unpack(BOUGHT_COLOR))
	else
		Painter.Text(row.cost, view.standing == 'ready' and 'skinText' or 'skinLabel')
	end

	local alpha = Panel.RowAlpha(view)
	row.icon:SetAlpha(alpha)
	row.name:SetAlpha(alpha)
	row.need:SetAlpha(alpha)
	row.band:SetShown(isNext)
	row.bar:SetShown(isNext)
	row:Show()
end

function Panel.PaintPips(row, view)
	local pipCount = view.line.isRanked and #view.line.itemIDs or 0
	for rank, pip in ipairs(row.pips) do
		pip:SetShown(rank <= pipCount)
		pip.on = rank == view.rank
		Skin.PaintToggle(pip)
		pip:SetAlpha(Panel.RowAlpha(view))
	end
	row.need:ClearAllPoints()
	if pipCount == 0 then
		row.need:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMRIGHT', Pixel.Scale(ROW.textGap), Pixel.Scale(2))
	else
		row.need:SetPoint('LEFT', row.pips[pipCount], 'RIGHT', Pixel.Scale(ROW.needGap), 0)
	end
end

function Panel.PaintRow(row, entry, view, isNext)
	row.entry = entry
	Panel.PaintBaseRow(row, view, isNext)
	row.need:SetText(Panel.NeedText(view))
	row.each:SetText(Panel.EachText(view))
	Panel.PaintPips(row, view)
end

function Panel.Count(views)
	local counts = { total = 0, bought = 0, forSale = 0 }
	for _, view in ipairs(views) do
		if view.standing == 'ready' then
			counts.total = counts.total + view.cost
			counts.forSale = counts.forSale + 1
			counts.next = counts.next or view
		elseif view.standing == 'bought' then
			counts.bought = counts.bought + 1
			counts.forSale = counts.forSale + 1
		elseif view.standing == 'pricing' then
			counts.isPricing = true
		end
	end
	return counts
end

function Panel.BuyText(counts)
	local left = counts.forSale - counts.bought
	if Purchase.state then return 'Buying...', true end
	if left > 0 then return ('Buy all (%d)'):format(left), false end
	if counts.isPricing then return 'Loading...', true end
	return 'Buy all', false
end

function Panel.NextText(counts)
	if Purchase.state then return 'Buying ' .. (C_Item.GetItemNameByID(Purchase.view.itemID) or ''), '' end
	if Purchase.note then return Purchase.note, '' end
	if counts.next then
		local name = C_Item.GetItemNameByID(counts.next.itemID) or ''
		return ('Next: %s ×%d'):format(name, counts.next.missing), ('%d of %d'):format(counts.bought + 1, counts.forSale)
	end
	return counts.isPricing and 'Checking prices' or 'Nothing left to buy', ''
end

function Panel.PaintFooter(views)
	local panel, counts = Panel.frame, Panel.Count(views)
	local nextText, progress = Panel.NextText(counts)
	local buyText, isBusy = Panel.BuyText(counts)
	panel.total:SetText(counts.total > 0 and MoneyText(counts.total) or '')
	panel.next:SetText(nextText)
	panel.progress:SetText(progress)
	panel.buy.label:SetText(buyText)
	panel.spinner:SetShown(isBusy)
	panel.spinner.turn:SetPlaying(isBusy)
	SetButtonEnabled(panel.buy, counts.next ~= nil and not Purchase.state)
	Panel.nextView = counts.next
	return counts.next
end

function Panel.Tab()
	return BUI.db.global.savedRecipesTab or 'recipes'
end

function Panel.PickTab(index)
	BUI.db.global.savedRecipesTab = index == 2 and 'restock' or 'recipes'
	Restock.CloseScan()
	Panel.frame.scroll:SetVerticalScroll(0)
	Panel.PaintAfterChange()
end

function Panel.SetListTop(top)
	local panel, offset = Panel.frame, -Pixel.Scale(top)
	panel.area:SetPoint('TOPLEFT', 0, offset)
	panel.rule:SetPoint('TOPLEFT', 0, offset)
	panel.rule:SetPoint('TOPRIGHT', 0, offset)
end

function Panel.PaintTrack(entry, rankCount)
	local tracks = Panel.frame.tracks
	for count, track in pairs(tracks) do track:SetShown(count == rankCount) end
	local top = BODY_TOP + RECIPE_BOX.height + PANEL.listGap
	local track = tracks[rankCount]
	if track then
		track.Select(math.min(entry.rank or rankCount, rankCount))
		top = top + PANEL.trackGap + BUTTON_HEIGHT
	end
	Panel.SetListTop(top)
end

function Panel.HideRecipe()
	for _, track in pairs(Panel.frame.tracks) do track:Hide() end
	Panel.frame.recipe:Hide()
	HideFrom(Panel.rows, 1)
end

function Panel.PaintNothing()
	local panel = Panel.frame
	Panel.HideRecipe()
	panel.footer:Hide()
	panel.rule:Hide()
	panel.empty:SetText('No saved recipes')
	panel.empty:Show()
end

function Panel.PaintRecipe()
	local panel, entry = Panel.frame, Panel.Picked()
	Restock.HideParts()
	if not entry then return Panel.PaintNothing() end

	panel.empty:Hide()
	panel.recipe:Show()
	panel.footer:Show()
	panel.rule:Show()
	panel.recipe.label:SetText(entry.name)
	panel.recipe.label:SetTextColor(RecipeColor(entry))
	panel.recipe.icon:SetTexture(entry.itemID and C_Item.GetItemIconByID(entry.itemID) or entry.icon)

	local views, rankCount = Materials.Views(entry)
	local nextView = Panel.PaintFooter(views)
	Panel.PaintTrack(entry, rankCount)
	for index, view in ipairs(views) do
		if view.standing == 'pricing' then Prices.Ask(view.itemID) end
		Panel.rows[index] = Panel.rows[index] or Panel.Row(index)
		Panel.PaintRow(Panel.rows[index], entry, view, view == nextView)
	end
	HideFrom(Panel.rows, #views + 1)
	panel.child:SetHeight(math.max(Pixel.PixelSize(1), #views * Pixel.Scale(ROW.height)))
end

function Panel.Paint()
	local panel = Panel.frame
	if not panel or not panel:IsShown() then return end
	Panel.waitingForItems = false
	local isRestock = Panel.Tab() == 'restock'
	panel.titleText:SetText(isRestock and 'Restock' or 'Saved recipes')
	panel.tabs.Select(isRestock and 2 or 1)
	if isRestock then
		Restock.Paint()
	else
		Panel.PaintRecipe()
	end
end
Panel.PaintSoon = BUI.Dispatcher.New(Panel.Paint)

function Panel.Buy()
	local view = Panel.nextView
	if Purchase.state or not view then return end
	if view.cost > GetMoney() then
		Purchase.note = 'Not enough gold.'
	else
		Purchase.Start(view)
	end
	Panel.Paint()
end

function Restock.List()
	local global = BUI.db.global
	global.restock = global.restock or {}
	return global.restock
end

function Restock.Find(itemID)
	for index, entry in ipairs(Restock.List()) do
		if entry.itemID == itemID then return entry, index end
	end
end

-- bought things sit in the mailbox for a while, or they'd get bought twice
function Restock.InMail(itemID, have)
	local order = Restock.mail[itemID]
	if not order then return 0 end
	local collected = math.max(0, have - order.haveBefore)
	return math.max(0, order.count - collected)
end

function Restock.NoteBought(view)
	local have = Materials.Owned(view.itemID)
	Restock.mail[view.itemID] = { haveBefore = have, count = Restock.InMail(view.itemID, have) + view.missing }
end

-- a box being typed in doesn't get repainted, so kick it out before the list moves
function Restock.DropFocus()
	for _, row in ipairs(Restock.rows) do
		if row.keep:HasFocus() then row.keep:ClearFocus() end
	end
end

function Restock.IsConsumable(itemID)
	local classID = select(6, C_Item.GetItemInfoInstant(itemID))
	return classID == Enum.ItemClass.Consumable or classID == Enum.ItemClass.ItemEnhancement
end

function Restock.Kind(itemID)
	local classID, subclassID = select(6, C_Item.GetItemInfoInstant(itemID))
	if classID == Enum.ItemClass.ItemEnhancement then return ENHANCEMENT_KIND end
	return classID == Enum.ItemClass.Consumable and CONSUMABLE_KINDS[subclassID] or OTHER_KIND
end

function Restock.Add(itemID, keep)
	if Restock.Find(itemID) then return end
	Restock.DropFocus()
	table.insert(Restock.List(), { itemID = itemID, keep = keep })
end

function Restock.AddFromPlayer(item)
	local itemID = C_Item.GetItemInfoInstant(item)
	if not itemID then return end
	local maxStack = select(8, C_Item.GetItemInfo(itemID))
	if maxStack == 1 then return end
	Restock.Add(itemID, DEFAULT_KEEP)
	Panel.PaintAfterChange()
end

function Restock.TakesItems()
	return Panel.frame:IsShown() and Panel.Tab() == 'restock' and not Restock.found
end

function Restock.OnItemLink(link)
	if not link or not IsModifiedClick('CHATLINK') then return end
	if Restock.TakesItems() and not ChatFrameUtil.GetActiveWindow() then Restock.AddFromPlayer(link) end
end

function Restock.OnDrop()
	if not Restock.TakesItems() then return end
	local cursorType, itemID = GetCursorInfo()
	if cursorType ~= 'item' then return end
	ClearCursor()
	Restock.AddFromPlayer(itemID)
end

function Restock.Remove(itemID)
	Restock.DropFocus()
	local _, index = Restock.Find(itemID)
	if index then table.remove(Restock.List(), index) end
	Panel.PaintAfterChange()
end

function Restock.BagFinds()
	local finds, seen = {}, {}
	for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local itemID = info and not info.isBound and info.itemID
			if itemID and not seen[itemID] and not Restock.Find(itemID) and Restock.IsConsumable(itemID) then
				seen[itemID] = true
				if C_AuctionHouse.IsSellItemValid(ItemLocation:CreateFromBagAndSlot(bag, slot), false) then
					table.insert(finds, { itemID = itemID, keep = math.max(1, Materials.Owned(itemID)), ticked = true, inBags = true })
				end
			end
		end
	end
	return finds
end

function Restock.AuctionFinds()
	local known, byKind = {}, {}
	for _, entry in ipairs(Restock.List()) do known[entry.itemID] = true end
	for _, find in ipairs(Restock.found) do known[find.itemID] = true end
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
	for _, finds in pairs(Restock.AuctionFinds()) do
		table.sort(finds, function(left, right) return left.forSale > right.forSale end)
		for index = 1, math.min(#finds, FINDS_PER_KIND) do table.insert(Restock.found, finds[index]) end
	end
	Panel.PaintSoon()
end

function Restock.FailBrowse()
	if not Restock.browsing then return end
	Restock.browsing = nil
	Restock.scanNote = 'The auction house did not answer. Scan again.'
	Panel.PaintSoon()
end

function Restock.PumpBrowse()
	if Restock.browsing == 'sent' then
		if GetTime() - Restock.browseSentAt > BROWSE_WAIT then Restock.FailBrowse() end
		return
	end
	if not C_AuctionHouse.IsThrottledMessageSystemReady() then return end
	Restock.browsing = 'sent'
	Restock.browseSentAt = GetTime()
	C_AuctionHouse.SendBrowseQuery(BROWSE_QUERY)
end

function Restock.Scan()
	if Purchase.state then return end
	Restock.DropFocus()
	Restock.found = Restock.BagFinds()
	Restock.browsing = 'wanted'
	Restock.scanNote = nil
	for _, entry in ipairs(Restock.List()) do Prices.AskAgain(entry.itemID) end
	Prices.StartTicker()
	Prices.Pump()
	Panel.frame.scroll:SetVerticalScroll(0)
	Panel.PaintAfterChange()
end

function Restock.CloseScan()
	Restock.DropFocus()
	Restock.found = nil
	Restock.browsing = nil
	Restock.scanNote = nil
end

function Restock.CancelScan()
	Restock.CloseScan()
	Panel.Paint()
end

function Restock.AddFound()
	for _, find in ipairs(Restock.found) do
		if find.ticked then Restock.Add(find.itemID, find.keep) end
	end
	Restock.CloseScan()
	Panel.frame.scroll:SetVerticalScroll(0)
	Panel.Paint()
end

function Restock.KeepBox(row)
	local box = CreateFrame('EditBox', nil, row)
	box:SetSize(Pixel.Scale(KEEP.width), Pixel.Scale(KEEP.height))
	Skin.PaintBackdrop(box, Skin.PALETTE.panel)
	UseBodyFont(box, 10)
	Painter.Text(box, 'skinText')
	box:SetJustifyH('CENTER')
	box:SetNumeric(true)
	box:SetMaxLetters(4)
	box:SetAutoFocus(false)
	box:SetScript('OnEnterPressed', box.ClearFocus)
	box:SetScript('OnEscapePressed', box.ClearFocus)
	box:SetScript('OnEditFocusGained', function() box:HighlightText() end)
	box:SetScript('OnEditFocusLost', function() box:SetText(tostring(row.record.keep)) end)
	box:SetScript('OnTextChanged', function(_, isTyped)
		local keep = tonumber(box:GetText())
		if not isTyped or not keep then return end
		row.record.keep = keep
		Purchase.note = nil
		Panel.PaintSoon()
	end)
	return box
end

function Restock.Tick(row)
	local tick = Skin.SmallButton(row, KEEP.height, KEEP.height, '')
	tick.mark = Painter.Tint(tick:CreateTexture(nil, 'OVERLAY'), 'skinText')
	tick.mark:SetTexture(BUILib.GetLibMedia('check'))
	tick.mark:SetSize(Pixel.Scale(KEEP.tick), Pixel.Scale(KEEP.tick))
	tick.mark:SetPoint('CENTER')
	tick:SetScript('OnClick', function()
		row.record.ticked = not row.record.ticked
		Panel.Paint()
	end)
	return tick
end

function Restock.Row()
	local row = Panel.BaseRow()
	row.keep = Restock.KeepBox(row)
	row.keep:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMRIGHT', Pixel.Scale(ROW.textGap + KEEP.label), 0)
	row.need:SetPoint('LEFT', row.keep, 'RIGHT', Pixel.Scale(ROW.needGap), 0)
	local keepLabel = Label(row, 10, 'skinLabel')
	keepLabel:SetText('Keep')
	keepLabel:SetPoint('LEFT', row.keep, 'LEFT', -Pixel.Scale(KEEP.label), 0)

	row.remove = BUILib.Controls.Icon(row, {
		preset = 'close', size = KEEP.height, idleColor = { Painter.Color('skinLabel') },
		tooltip = 'Remove', onClick = function() Restock.Remove(row.record.itemID) end,
	}).frame
	row.tick = Restock.Tick(row)
	for _, button in ipairs({ row.remove, row.tick }) do
		button:SetPoint('BOTTOMRIGHT', -Pixel.Scale(PANEL.edge), Pixel.Scale(ROW_INSET))
	end
	return row
end

function Restock.View(record)
	local itemID = record.itemID
	local have = Materials.Owned(itemID)
	local inMail = Restock.InMail(itemID, have)
	local view = {
		key = 'restock:' .. itemID, itemID = itemID, count = record.keep, have = have,
		inMail = inMail, missing = math.max(0, record.keep - have - inMail), record = record,
	}
	if Restock.found then return view end
	view.standing = inMail > 0 and view.missing == 0 and 'bought' or Materials.Standing(view)
	return view
end

function Restock.NeedText(view)
	local text = ('have %d'):format(view.have)
	if view.inMail > 0 then text = ('%s, %d in the mail'):format(text, view.inMail) end
	if view.missing > 0 and not Restock.found then text = ('%s, buys %d'):format(text, view.missing) end
	local rank = C_TradeSkillUI.GetItemReagentQualityByItemInfo(view.itemID) or C_TradeSkillUI.GetItemCraftedQualityByItemInfo(view.itemID)
	return rank and ('Rank %d, %s'):format(rank, text) or text
end

function Restock.PaintRow(row, view, isNext)
	local record, isScan = view.record, Restock.found ~= nil
	row.record = record
	Panel.PaintBaseRow(row, view, isNext)
	row.need:SetText(Restock.NeedText(view))
	if isScan then row.cost:SetText(record.price and MoneyText(record.price) or '') end
	if not row.keep:HasFocus() then row.keep:SetText(tostring(record.keep)) end
	row.remove:SetShown(not isScan)
	row.tick:SetShown(isScan)
	row.tick.mark:SetShown(record.ticked == true)
end

function Restock.Groups()
	local groups = {}
	for kind, title in ipairs(KINDS) do
		groups[kind] = { title = Restock.found and 'Auction house: ' .. title or title, views = {} }
	end
	local bags = { title = 'In your bags', views = {} }
	for _, record in ipairs(Restock.found or Restock.List()) do
		local group = record.inBags and bags or groups[Restock.Kind(record.itemID)]
		table.insert(group.views, Restock.View(record))
	end
	table.insert(groups, 1, bags)
	return groups
end

function Restock.PaintHeading(index, title, top)
	local heading = Restock.headings[index] or Label(Panel.frame.child, 11, 'skinLabel')
	Restock.headings[index] = heading
	heading:SetText(title)
	heading:SetPoint('BOTTOMLEFT', Panel.frame.child, 'TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(top + HEADING.height - HEADING.gap))
	heading:Show()
end

function Restock.PaintGroups(groups, nextView)
	local top, rowCount, headingCount = 0, 0, 0
	for _, group in ipairs(groups) do
		if #group.views > 0 then
			headingCount = headingCount + 1
			Restock.PaintHeading(headingCount, group.title, top)
			top = top + HEADING.height
		end
		for _, view in ipairs(group.views) do
			rowCount = rowCount + 1
			local row = Restock.rows[rowCount] or Restock.Row()
			Restock.rows[rowCount] = row
			row:SetPoint('TOPLEFT', 0, -Pixel.Scale(top))
			row:SetPoint('TOPRIGHT', 0, -Pixel.Scale(top))
			Restock.PaintRow(row, view, view == nextView)
			top = top + ROW.height
		end
	end
	HideFrom(Restock.rows, rowCount + 1)
	HideFrom(Restock.headings, headingCount + 1)
	Panel.frame.child:SetHeight(math.max(Pixel.PixelSize(1), Pixel.Scale(top)))
	return rowCount
end

function Restock.PaintScanFooter()
	local panel, ticked = Panel.frame, 0
	for _, find in ipairs(Restock.found) do
		if find.ticked then ticked = ticked + 1 end
	end
	panel.addFound.label:SetText(ticked > 0 and ('Add %d'):format(ticked) or 'Add')
	SetButtonEnabled(panel.addFound, ticked > 0)
	panel.scanNote:SetText(Restock.browsing and 'Scanning the auction house...' or Restock.scanNote or '')
end

function Restock.PaintListFooter(groups)
	local views = {}
	for _, group in ipairs(groups) do tAppendAll(views, group.views) end
	for _, view in ipairs(views) do
		if view.standing == 'pricing' then Prices.Ask(view.itemID) end
	end
	return Panel.PaintFooter(views)
end

function Restock.HideParts()
	local panel = Panel.frame
	HideFrom(Restock.rows, 1)
	HideFrom(Restock.headings, 1)
	panel.strip:Hide()
	panel.scanFooter:Hide()
	panel.area:SetPoint('BOTTOMRIGHT', panel.footer, 'TOPRIGHT')
end

function Restock.PaintParts(isScan)
	local panel = Panel.frame
	Panel.HideRecipe()
	panel.rule:Show()
	panel.strip:Show()
	panel.stripText:SetText(isScan and 'Tick what you want to keep stocked' or 'Shift-click or drop an item here')
	panel.scan:SetShown(not isScan)
	panel.footer:SetShown(not isScan)
	panel.scanFooter:SetShown(isScan)
	panel.area:SetPoint('BOTTOMRIGHT', isScan and panel.scanFooter or panel.footer, 'TOPRIGHT')
	Panel.SetListTop(BODY_TOP + BUTTON_HEIGHT + PANEL.listGap)
end

function Restock.Paint()
	local isScan, groups = Restock.found ~= nil, Restock.Groups()
	Restock.PaintParts(isScan)
	local nextView
	if isScan then
		Restock.PaintScanFooter()
	else
		nextView = Restock.PaintListFooter(groups)
	end
	local rowCount = Restock.PaintGroups(groups, nextView)
	Panel.frame.empty:SetText(isScan and 'Nothing new to add' or 'Nothing to restock yet')
	Panel.frame.empty:SetShown(rowCount == 0 and not Restock.browsing)
end

function Panel.Dismiss()
	Panel.isDismissed = true
	Panel.frame:Hide()
	Panel.opener:Show()
end

function Panel.RecipeBox(panel)
	local box = Button(panel, INNER_WIDTH, RECIPE_BOX.height, '', 12)
	box:SetPoint('TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(BODY_TOP))
	box.icon = box:CreateTexture(nil, 'ARTWORK')
	box.icon:SetSize(Pixel.Scale(RECIPE_BOX.icon), Pixel.Scale(RECIPE_BOX.icon))
	box.icon:SetPoint('LEFT', Pixel.Scale(6), 0)
	Skin.SquareIcon(box, box.icon, 1)
	box.label:ClearAllPoints()
	box.label:SetPoint('LEFT', box.icon, 'RIGHT', Pixel.Scale(8), 0)
	box.label:SetPoint('RIGHT', Pixel.Scale(-22), 0)
	box.label:SetJustifyH('LEFT')
	box.label:SetWordWrap(false)
	Skin.TipArrow(box)

	box:SetScript('OnClick', Panel.OpenRecipeMenu)
	box:HookScript('OnEnter', function()
		local entry = Panel.Picked()
		if entry then ShowItemTip(box, entry) end
	end)
	box:HookScript('OnLeave', HideItemTip)
	return box
end

function Panel.Segments(panel, labels, OnPick)
	local segments = Skin.Segments(panel, INNER_WIDTH, BUTTON_HEIGHT, labels, OnPick)
	for _, segment in ipairs(segments.segments) do UseBodyFont(segment.label, 11) end
	return segments
end

function Panel.RankTrack(panel, labels)
	local track = Panel.Segments(panel, labels, Panel.PickRank)
	track:SetPoint('TOPLEFT', panel.recipe, 'BOTTOMLEFT', 0, -Pixel.Scale(PANEL.trackGap))
	track:Hide()
	return track
end

function Panel.Spinner(button)
	local spinner = Painter.Tint(button:CreateTexture(nil, 'OVERLAY'), 'skinText')
	spinner:SetTexture(BUILib.GetLibMedia('reload'))
	spinner:SetSize(Pixel.Scale(SPINNER.size), Pixel.Scale(SPINNER.size))
	spinner:SetPoint('RIGHT', button.label, 'LEFT', -Pixel.Scale(SPINNER.gap), 0)
	spinner:Hide()

	spinner.turn = spinner:CreateAnimationGroup()
	spinner.turn:SetLooping('REPEAT')
	local rotation = spinner.turn:CreateAnimation('Rotation')
	rotation:SetDegrees(-360)
	rotation:SetDuration(SPINNER.turnSeconds)
	return spinner
end

local function Rule(parent)
	local rule = Painter.Fill(parent:CreateTexture(nil, 'ARTWORK'), 'skinBorder')
	rule:SetHeight(Pixel.PixelSize(1))
	return rule
end

function Panel.Footer(panel, height)
	local footer = CreateFrame('Frame', nil, panel)
	footer:SetPoint('BOTTOMLEFT')
	footer:SetPoint('BOTTOMRIGHT')
	footer:SetHeight(Pixel.Scale(height))
	local rule = Rule(footer)
	rule:SetPoint('TOPLEFT')
	rule:SetPoint('TOPRIGHT')
	return footer
end

function Panel.BuildBuyFooter(panel)
	local edge, gap = Pixel.Scale(PANEL.edge), Pixel.Scale(PANEL.footerGap)
	local footer = Panel.Footer(panel, PANEL.footer)
	local buy = Button(footer, INNER_WIDTH, PANEL.buy, 'Buy all', 13)
	panel.footer = footer
	panel.buy = buy
	panel.spinner = Panel.Spinner(buy)
	buy:SetPoint('BOTTOMLEFT', edge, edge)
	buy:SetScript('OnClick', Panel.Buy)
	buy:EnableMouseWheel(true)
	buy:SetScript('OnMouseWheel', Panel.Buy)
	buy:SetMotionScriptsWhileDisabled(true)
	buy:HookScript('OnEnter', function() Widget.ShowTip(buy, BUY_TIP) end)
	buy:HookScript('OnLeave', Widget.HideTip)

	panel.progress = Label(footer, 11, 'skinLabel', 'RIGHT')
	panel.progress:SetPoint('BOTTOMRIGHT', buy, 'TOPRIGHT', 0, gap)
	panel.next = Label(footer, 11, 'skinLabel')
	panel.next:SetPoint('BOTTOMLEFT', buy, 'TOPLEFT', 0, gap)
	panel.next:SetPoint('BOTTOMRIGHT', panel.progress, 'BOTTOMLEFT', -gap, 0)

	local totalLabel = Label(footer, 12, 'skinLabel')
	totalLabel:SetText('Total')
	totalLabel:SetPoint('BOTTOMLEFT', panel.next, 'TOPLEFT', 0, gap)
	panel.total = Label(footer, 15, 'skinText', 'RIGHT')
	panel.total:SetPoint('BOTTOMRIGHT', panel.progress, 'TOPRIGHT', 0, gap)
end

function Panel.BuildScanStrip(panel)
	local strip = CreateFrame('Frame', nil, panel)
	strip:SetPoint('TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(BODY_TOP))
	strip:SetSize(Pixel.Scale(INNER_WIDTH), Pixel.Scale(BUTTON_HEIGHT))
	local scan = Button(strip, PANEL.scan, BUTTON_HEIGHT, 'Scan', 11)
	scan:SetPoint('RIGHT')
	scan:SetScript('OnClick', Restock.Scan)
	scan:HookScript('OnEnter', function() Widget.ShowTip(scan, SCAN_TIP) end)
	scan:HookScript('OnLeave', Widget.HideTip)
	panel.strip = strip
	panel.scan = scan
	panel.stripText = Label(strip, 11, 'skinLabel')
	panel.stripText:SetPoint('LEFT')
end

function Panel.BuildScanFooter(panel)
	local edge, buttonWidth = Pixel.Scale(PANEL.edge), (INNER_WIDTH - PANEL.buttonGap) / 2
	local footer = Panel.Footer(panel, PANEL.scanFooter)
	local cancel = Button(footer, buttonWidth, PANEL.buy, 'Cancel', 13)
	cancel:SetPoint('BOTTOMLEFT', edge, edge)
	cancel:SetScript('OnClick', Restock.CancelScan)
	local add = Button(footer, buttonWidth, PANEL.buy, 'Add', 13)
	add:SetPoint('BOTTOMRIGHT', -edge, edge)
	add:SetScript('OnClick', Restock.AddFound)
	panel.scanFooter = footer
	panel.addFound = add
	panel.scanNote = Label(footer, 11, 'skinLabel')
	panel.scanNote:SetPoint('BOTTOMLEFT', cancel, 'TOPLEFT', 0, Pixel.Scale(PANEL.footerGap))
end

function Panel.Build()
	local panel = Skin.CreatePanelWindow('Saved recipes', Panel.Dismiss)
	Panel.frame = panel
	panel:SetWidth(Pixel.Scale(PANEL.width))
	panel:EnableMouse(true)
	panel.tabs = Panel.Segments(panel, { 'Recipes', 'Restock' }, Panel.PickTab)
	panel.tabs:SetPoint('TOPLEFT', Pixel.Scale(PANEL.edge), -Pixel.Scale(PANEL.title + PANEL.topGap))
	panel.recipe = Panel.RecipeBox(panel)
	panel.tracks = { [2] = Panel.RankTrack(panel, { 'Rank 1', 'Rank 2' }), [3] = Panel.RankTrack(panel, { 'Rank 1', 'Rank 2', 'Rank 3' }) }
	Panel.BuildScanStrip(panel)

	panel.rule = Rule(panel)
	panel.area = CreateFrame('Frame', nil, panel)
	panel.scroll, panel.child = Skin.CreateScrollArea(panel.area, ROW.height, 0)
	panel.empty = Skin.CreateEmptyText(panel, panel)
	Panel.BuildBuyFooter(panel)
	Panel.BuildScanFooter(panel)

	panel:SetScript('OnReceiveDrag', Restock.OnDrop)
	panel:SetScript('OnMouseUp', Restock.OnDrop)
	hooksecurefunc('HandleModifiedItemClick', Restock.OnItemLink)
end

function Panel.Open()
	if not Panel.frame then Panel.Build() end
	local panel, gap = Panel.frame, Pixel.Scale(PANEL.gap)
	panel:SetPoint('TOPLEFT', AuctionHouseFrame, 'TOPRIGHT', gap, 0)
	panel:SetPoint('BOTTOMLEFT', AuctionHouseFrame, 'BOTTOMRIGHT', gap, 0)
	panel:SetFrameStrata(AuctionHouseFrame:GetFrameStrata())
	panel:Show()
	Panel.opener:Hide()
	Panel.Paint()
end

function Panel.Refresh()
	if not Panel.atAuctionHouse or Panel.isDismissed or not Panel.opener then return end
	local isShown = Panel.frame and Panel.frame:IsShown()
	if isShown or #Saved.List() > 0 or #Restock.List() > 0 then Panel.Open() end
end

function Panel.Opener()
	local opener = Button(AuctionHouseFrame, OPENER.width, OPENER.height, 'Recipes and restock', 11)
	opener.label:ClearAllPoints()
	opener.label:SetPoint('LEFT', Pixel.Scale(OPENER.inset), 0)
	opener:SetPoint('TOPLEFT', AuctionHouseFrame, 'TOPRIGHT', Pixel.Scale(PANEL.gap), 0)
	opener:SetScript('OnClick', function()
		Panel.isDismissed = false
		Panel.Open()
	end)

	local arrow = Painter.Tint(opener:CreateTexture(nil, 'OVERLAY'), 'skinLabel')
	arrow:SetTexture(BUILib.GetLibMedia('dropdown'))
	arrow:SetSize(Pixel.Scale(OPENER.arrow), Pixel.Scale(OPENER.arrow))
	arrow:SetPoint('RIGHT', -Pixel.Scale(OPENER.inset), 0)
	arrow:SetRotation(math.pi / 2)
	return opener
end

-- a frame later, Blizzard's window may not be loaded yet
Panel.OpenSoon = BUI.Dispatcher.New(function()
	if not Panel.atAuctionHouse or not AuctionHouseFrame then return end
	Panel.opener = Panel.opener or Panel.Opener()
	Panel.opener:Show()
	Panel.Refresh()
end)

local function OnItemResults(itemKey)
	Prices.Arrived(itemKey.itemID)
end

local function OnNoneForSale()
	Purchase.Fail('None for sale right now.')
end

local LIVE_EVENTS = {
	COMMODITY_SEARCH_RESULTS_UPDATED = Prices.Arrived,
	COMMODITY_SEARCH_RESULTS_ADDED = Prices.Arrived,
	ITEM_SEARCH_RESULTS_UPDATED = OnItemResults,
	ITEM_SEARCH_RESULTS_ADDED = OnItemResults,
	AUCTION_HOUSE_THROTTLED_SYSTEM_READY = Prices.Pump,
	AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = Restock.ReadBrowse,
	AUCTION_HOUSE_BROWSE_FAILURE = Restock.FailBrowse,
	COMMODITY_PRICE_UPDATED = Purchase.OnQuote,
	COMMODITY_PRICE_UNAVAILABLE = OnNoneForSale,
	COMMODITY_PRICE_UNAVAILABLE_SELF_FOUND = OnNoneForSale,
	COMMODITY_PURCHASE_SUCCEEDED = Purchase.OnBought,
	BAG_UPDATE_DELAYED = Panel.PaintSoon,
}

-- this one doesn't say which item it was
function LIVE_EVENTS.COMMODITY_SEARCH_RESULTS_RECEIVED()
	if Prices.inFlight then Prices.Arrived(Prices.inFlight) end
end

function LIVE_EVENTS.COMMODITY_PURCHASE_FAILED()
	Purchase.Fail('The purchase failed. Press Buy again.')
end

function LIVE_EVENTS.GET_ITEM_INFO_RECEIVED()
	if Panel.waitingForItems then Panel.PaintSoon() end
end

local function OnLiveEvent(event, ...)
	LIVE_EVENTS[event](...)
end

local function OnAuctionShow()
	if not BUI.GetDB().automation.ahRestockPanel then
		if Panel.opener then Panel.opener:Hide() end
		return
	end
	Panel.atAuctionHouse = true
	Panel.isDismissed = false
	wipe(Panel.bought)
	Prices.Forget()
	for event in pairs(LIVE_EVENTS) do BUI.Events:Register(event, OWNER, OnLiveEvent) end
	Panel.OpenSoon()
end

local function OnAuctionClosed()
	if not Panel.atAuctionHouse then return end
	Panel.atAuctionHouse = false
	Purchase.Fail()
	Purchase.note = nil
	Restock.CloseScan()
	for event in pairs(LIVE_EVENTS) do BUI.Events:Unregister(event, OWNER) end
	if Panel.frame then Panel.frame:Hide() end
end

function Orders.SaveSwitch(form)
	local switch
	switch = Widget.Unwrap(BUILib.Controls.SwitchToggle(form, false, function(isOn)
		if isOn then Saved.Add(switch.option) else Saved.Remove(switch.option) end
	end, SAVE_SWITCH.width, SAVE_SWITCH.height))
	switch:SetFrameLevel(form:GetFrameLevel() + 5)

	local label = switch:CreateFontString(nil, 'OVERLAY')
	UseBodyFont(label, SAVE_SWITCH.font)
	Painter.Text(label, 'skinLabel')
	label:SetText('Saved recipe')
	label:SetPoint('RIGHT', switch, 'LEFT', -Pixel.Scale(SAVE_SWITCH.labelGap), 0)
	return switch
end

-- no option means there's nothing to save, like a recraft with no item in it yet
function Orders.PaintSwitch(switch, option)
	switch.option = option
	switch:SetShown(option ~= nil)
	if option then switch:SetValue(Saved.Find(option) ~= nil) end
end

function Orders.AddButton(control)
	local add = Skin.SmallButton(control, ORDER_BUTTON.size, ORDER_BUTTON.size, '')
	local glyph = Painter.Tint(add:CreateTexture(nil, 'OVERLAY'), 'skinLabel')
	add:SetAllPoints()
	Widget.SetGlyph(glyph, BUILib.GetLibMedia('plus'))
	glyph:SetSize(Pixel.Scale(ORDER_BUTTON.glyph), Pixel.Scale(ORDER_BUTTON.glyph))
	glyph:SetPoint('CENTER')
	add:SetScript('OnClick', function() Saved.Toggle(control.option) end)
	add:HookScript('OnEnter', function()
		Painter.Tint(glyph, 'skinText')
		Widget.ShowTip(add, 'Save recipe')
	end)
	add:HookScript('OnLeave', function()
		Painter.Tint(glyph, 'skinLabel')
		Widget.HideTip()
	end)
	return add
end

function Orders.RemoveButton(control)
	local remove = BUILib.Controls.Icon(control, {
		icon = 'check', size = ORDER_BUTTON.size, iconScale = ORDER_BUTTON.tickScale, idleColor = { Painter.Color('skinText') },
		hoverColor = { Painter.Color('skinText') }, tooltip = 'Remove', onClick = function() Saved.Toggle(control.option) end,
	}).frame
	remove:SetAllPoints()
	remove:HookScript('OnEnter', function() Widget.SetGlyph(remove.icon, BUILib.GetLibMedia('x')) end)
	remove:HookScript('OnLeave', function() Widget.SetGlyph(remove.icon, BUILib.GetLibMedia('check')) end)
	return remove
end

function Orders.RowControl(row)
	local control = CreateFrame('Frame', nil, row)
	control:SetSize(Pixel.Scale(ORDER_BUTTON.size), Pixel.Scale(ORDER_BUTTON.size))
	control:SetFrameLevel(row:GetFrameLevel() + 5)
	control:SetPoint('RIGHT', -ORDER_BUTTON.starRoom, 0)
	control.add = Orders.AddButton(control)
	control.remove = Orders.RemoveButton(control)
	return control
end

function Orders.PaintRow(row)
	local option = row.option
	if not option or not option.spellID then return end
	local control = Orders.controls[row] or Orders.RowControl(row)
	Orders.controls[row] = control
	local isSaved = Saved.Find(option) ~= nil
	control.option = option
	control.add:SetShown(not isSaved)
	control.remove:SetShown(isSaved)
end

function Orders.PaintRows()
	Skin.ForEachScrollFrame(Orders.scrollBox, Orders.PaintRow)
end

function Orders.PaintForm()
	local order = ProfessionsCustomerOrdersFrame.Form.order
	local canSave = order and order.spellID
	Orders.PaintSwitch(Orders.formSwitch, canSave and Saved.OptionFor(order.spellID, order.isRecraft) or nil)
end

function Orders.Refresh()
	if not Orders.scrollBox then return end
	local count, button = #Saved.List(), Orders.savedButton
	button.label:SetText(('Saved %d'):format(count))
	Painter.Text(button.label, count > 0 and 'skinText' or 'skinLabel')
	Orders.PaintRows()
	Orders.PaintForm()
end

function Orders.OpenSavedMenu(button)
	if #Saved.List() == 0 then return end
	local items = { { title = 'Click a recipe to remove it' } }
	for _, entry in ipairs(Saved.List()) do
		table.insert(items, Saved.MenuItem(entry, function() Saved.Remove(entry) end))
	end
	OpenMenu(button, Pixel.Scale(SAVED_BUTTON.menuWidth), items)
end

function Orders.Install()
	local page, form = ProfessionsCustomerOrdersFrame.BrowseOrders, ProfessionsCustomerOrdersFrame.Form
	Orders.scrollBox = page.RecipeList.ScrollBox
	Orders.savedButton = Button(page.SearchBar, SAVED_BUTTON.width, BUTTON_HEIGHT, '', 11)
	Orders.savedButton:SetPoint('LEFT', page.SearchBar.SearchBox, 'RIGHT', Pixel.Scale(SAVED_BUTTON.gap), 0)
	Orders.savedButton:SetScript('OnClick', Orders.OpenSavedMenu)
	Orders.formSwitch = Orders.SaveSwitch(form)
	Orders.formSwitch:SetPoint('TOPRIGHT', -SAVE_SWITCH.right, SAVE_SWITCH.top)
	hooksecurefunc(form, 'Init', Orders.PaintForm)
	-- a recraft only knows its recipe once you put the item in
	hooksecurefunc(form, 'InitSchematic', Orders.PaintForm)
	hooksecurefunc(Orders.scrollBox, 'Update', Orders.PaintRows)
	Orders.Refresh()
end

function Crafting.Mark(row)
	local mark = Painter.Tint(row:CreateTexture(nil, 'OVERLAY', nil, 7), 'skinText')
	mark:SetTexture(BUILib.GetLibMedia('bookmark'))
	mark:SetSize(Pixel.Scale(LIST_MARK.size), Pixel.Scale(LIST_MARK.size))
	Crafting.marks[row] = mark
	return mark
end

-- a long name gets cut before it runs under the bookmark
function Crafting.KeepClear(row, taken)
	local count = row.Count:IsShown() and row.Count:GetStringWidth() or 0
	local room = row:GetWidth() - LIST_MARK.nameLeft - count - taken
	row.Label:SetWidth(math.min(row.Label:GetWidth(), room))
end

function Crafting.PaintRow(row, node)
	local recipe = node:GetData().recipeInfo
	if not recipe then return end
	-- old recipes have ranks, the page opens and saves the best one you know
	local best = Professions.GetHighestLearnedRecipe(recipe) or recipe
	local mark = Crafting.marks[row] or Crafting.Mark(row)
	local isSaved = Saved.Find({ spellID = best.recipeID }) ~= nil
	mark:SetShown(isSaved)
	if not isSaved then return end
	-- the lock is at the end of the row too
	local lock = row.LockedIcon:IsShown() and row.LockedIcon:GetWidth() or 0
	local right = lock + Pixel.Scale(LIST_MARK.right)
	mark:SetPoint('RIGHT', -right, 0)
	Crafting.KeepClear(row, right + Pixel.Scale(LIST_MARK.size + LIST_MARK.gap))
end

function Crafting.PaintList()
	Skin.ForEachScrollFrame(Crafting.scrollBox, Crafting.PaintRow)
end

function Crafting.Paint()
	if not Crafting.switch then return end
	local form = ProfessionsFrame.CraftingPage.SchematicForm
	local info = form:GetRecipeInfo()
	-- the empty recraft page counts as a recipe too, there's nothing in it to save
	local canSave = info and info.recipeID and not info.isRecraft
	Orders.PaintSwitch(Crafting.switch, canSave and Saved.OptionFor(info.recipeID, form.isRecraft == true) or nil)
end

function Crafting.Install()
	local form = ProfessionsFrame.CraftingPage.SchematicForm
	Crafting.switch = Orders.SaveSwitch(form)
	Crafting.switch:SetPoint('TOPRIGHT', form.TrackRecipeCheckbox.Text, 'BOTTOMRIGHT', 0, -Pixel.Scale(SAVE_SWITCH.craftingDrop))
	Crafting.scrollBox = ProfessionsFrame.CraftingPage.RecipeList.ScrollBox
	ScrollUtil.AddInitializedFrameCallback(Crafting.scrollBox, function(_, row, node) Crafting.PaintRow(row, node) end, OWNER)
	hooksecurefunc(form, 'Init', Crafting.Paint)
	Crafting.Paint()
end

BUI.SavedRecipes = {}

function BUI.SavedRecipes.ApplyPanelSetting()
	if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then return end
	OnAuctionClosed()
	OnAuctionShow()
end

BUI.Events:Register('AUCTION_HOUSE_SHOW', OWNER, OnAuctionShow)
BUI.Events:Register('AUCTION_HOUSE_CLOSED', OWNER, OnAuctionClosed)
EventUtil.ContinueOnAddOnLoaded('Blizzard_ProfessionsCustomerOrders', Orders.Install)
EventUtil.ContinueOnAddOnLoaded('Blizzard_Professions', Crafting.Install)
