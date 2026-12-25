local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Kit = BUI.OptionsKit
local Lookup = BUI.Lookup
local Restock = BUI.Restock

local FIRST_KEEP = 20
local KEEP = { width = 96, height = 30, input = 60, digits = 4 }

-- what people make and sell in Midnight, needs a new list next expansion
local CRAFTED = {
	237367, 237369, 237370, 237371, 237372, 237373, 238209, 239711, 239713, 240094, 240133, 240154, 240155, 240156,
	240157, 241286, 241287, 241288, 241289, 241292, 241293, 241294, 241295, 241296, 241297, 241298, 241299, 241300,
	241301, 241302, 241303, 241304, 241305, 241306, 241307, 241308, 241309, 241310, 241311, 241312, 241313, 241316,
	241317, 241320, 241321, 241322, 241323, 241324, 241325, 241326, 241327, 241334, 241338, 241339, 242272, 242273,
	242274, 242275, 242276, 242277, 242278, 242280, 242281, 242282, 242283, 242284, 242285, 242286, 242287, 242288,
	242289, 242290, 242291, 242292, 242293, 242294, 242295, 242296, 242297, 242298, 242299, 242300, 242301, 242302,
	242303, 242304, 242305, 242306, 242307, 242308, 242309, 243733, 243734, 243735, 243736, 243737, 243738, 244639,
	244640, 244641, 244642, 244643, 244644, 244645, 245794, 245795, 245796, 245797, 245798, 245799, 245800, 245879,
	245880, 248486, 255845, 255846, 255847, 255848, 257745, 257746, 257747, 257748, 257749, 257750, 257751, 257752,
	259085, 260232, 268954, 268955, 269586, 271883, 271884, 271886, 271887, 271889, 271890, 272194, 272195, 275258,
	275260, 275261, 275264, 275265, 275266, 277968, 277969, 287085, 288939, 288940, 288942, 288943, 288945, 288946,
}

local asked = {}
local finder
local RefreshSoon = BUI.Dispatcher.NewDelayed(function() finder.Refresh() end, 0.2)

local function WhenNamed(itemID, callback)
	Item:CreateFromItemID(itemID):ContinueOnItemLoad(callback)
end

local function FullName(itemID)
	local name, rank = C_Item.GetItemNameByID(itemID), Lookup.CraftedQuality(itemID)
	return rank > 0 and ('%s (rank %d)'):format(name, rank) or name
end

local function Entry(itemID)
	return {
		itemID = itemID, icon = C_Item.GetItemIconByID(itemID), name = FullName(itemID),
		plainName = C_Item.GetItemNameByID(itemID), rank = Lookup.CraftedQuality(itemID),
		-- gear and such, the panel only buys what comes in stacks
		blocked = C_Item.GetItemMaxStackSizeByID(itemID) == 1,
	}
end

local function BestRankFirst(left, right)
	if left.plainName ~= right.plainName then return left.plainName < right.plainName end
	return left.rank > right.rank
end

local function Entries(itemIDs)
	local entries = {}
	for _, itemID in ipairs(itemIDs) do
		if C_Item.GetItemNameByID(itemID) then
			table.insert(entries, Entry(itemID))
		elseif not asked[itemID] then
			-- the game only knows a name after you ask, so the first look fills in a bit later
			asked[itemID] = true
			WhenNamed(itemID, RefreshSoon)
		end
	end
	table.sort(entries, BestRankFirst)
	return entries
end

local function IsConsumable(itemID)
	local classID = select(6, C_Item.GetItemInfoInstant(itemID))
	return classID == Enum.ItemClass.Consumable or classID == Enum.ItemClass.ItemEnhancement
end

local function InBags()
	local found = {}
	for bag = BACKPACK_CONTAINER, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local item = C_Container.GetContainerItemInfo(bag, slot)
			if item and not item.isBound and IsConsumable(item.itemID) then found[item.itemID] = true end
		end
	end
	return found
end

local function AddGroup(list, heading, itemIDs)
	local entries = Entries(itemIDs)
	if #entries == 0 then return end
	table.insert(list, { heading = heading })
	tAppendAll(list, entries)
end

local function Everything()
	local list, bags = {}, InBags()
	AddGroup(list, 'In your bags', GetKeysArray(bags))
	for kind, heading in ipairs(Restock.KINDS) do
		AddGroup(list, heading, tFilter(CRAFTED, function(itemID) return not bags[itemID] and Restock.Kind(itemID) == kind end, true))
	end
	return list
end

local function Find(query)
	if query == '' then return Everything() end
	local exact = Lookup.ParseItemInput(query)
	if exact then return Entries({ exact }) end

	local found = InBags()
	for _, itemID in ipairs(CRAFTED) do found[itemID] = true end
	return tFilter(Entries(GetKeysArray(found)), function(entry) return entry.plainName:lower():find(query, 1, true) end, true)
end

local function Note(entry)
	if entry.blocked then return 'Not sold in stacks' end
	return Restock.Find(entry.itemID) and 'On the list' or ''
end

local function KeepBox(ui, row, entry)
	local box = CreateFrame('Frame', nil, row)
	box:SetSize(KEEP.width, KEEP.height)
	ui.Text(box, 'Keep', 12, 'text'):SetPoint('LEFT')

	local input = ui.Input(box, KEEP.input, {
		get = function() return tostring(entry.keep) end,
		set = function(text)
			Restock.SetKeep(entry, math.max(1, tonumber(text) or entry.keep))
			Kit.Repaint()
		end,
	})
	input:SetPoint('RIGHT')
	input.edit:SetNumeric(true)
	input.edit:SetMaxLetters(KEEP.digits)
	return box
end

local function AddItemRow(ui, board, entry, Refill)
	local itemID = entry.itemID
	local row, title = board:AddTools('Loading...', nil, {
		{ slot = 'button', build = function(parent) return KeepBox(ui, parent, entry) end },
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Take it off the list', onClick = function()
			Restock.Remove(itemID)
			Refill()
		end },
	}, nil, C_Item.GetItemIconByID(itemID))
	WhenNamed(itemID, function() title:SetText(FullName(itemID)) end)
	row:EnableMouse(true)
	row:SetScript('OnEnter', function() Kit.ShowItemTip(row, itemID) end)
	row:SetScript('OnLeave', function() GameTooltip:Hide() end)
end

local function AddItemRows(ui, board, Refill)
	local kinds = {}
	for index in ipairs(Restock.KINDS) do kinds[index] = {} end
	for _, entry in ipairs(Restock.List()) do table.insert(kinds[Restock.Kind(entry.itemID)], entry) end
	for kind, picked in ipairs(kinds) do
		if #picked > 0 then board:AddCaption(Restock.KINDS[kind]) end
		for _, entry in ipairs(picked) do AddItemRow(ui, board, entry, Refill) end
	end
	if #Restock.List() == 0 then board:AddRow('Nothing on the list yet') end
end

local RestockPage = {}
BUI.RestockPage = RestockPage

function RestockPage.Sections(ui, _, parent, width, page)
	local board = ui.Board(parent, width, {
		compact = true,
		title = 'Restock',
		description = 'What you always want on you, and how many. The auction house shows what you are short and buys it.',
	})

	local function Refill()
		Kit.ClearRows(board)
		AddItemRows(ui, board, Refill)
		page:Resize()
		Kit.Repaint()
	end

	finder = Kit.Finder(ui, {
		hint = 'Name, ID or item link', start = 'Loading...',
		Find = Find, Note = Note,
		Pick = function(entry, isListed)
			if isListed then
				Restock.Remove(entry.itemID)
			else
				Restock.Add(entry.itemID, FIRST_KEEP)
			end
			Refill()
		end,
	})
	Kit.AddPlus(ui, board, 'Add an item', function(button) ui.Popover(button, finder) end)
	AddItemRows(ui, board, Refill)
	return { board }
end
