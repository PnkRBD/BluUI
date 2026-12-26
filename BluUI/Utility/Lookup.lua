local _, BUI = ...

local Lookup = {}
BUI.Lookup = Lookup

local MISSING_ICON = 134400
local MAX_HITS = 10
local GEAR_SLOTS = 19
-- the game throws an error at anything bigger
local BIGGEST_ID = 999999999
-- your bags, then the bank tabs, then the warband ones
local LAST_BAG = Enum.BagIndex.AccountBankTab_9

Lookup.VENOM_COLOR = { 0.45, 1, 0.25 }

-- links, wowhead addresses, whatever people paste
local function LinkedID(input, kind)
	return tonumber(input:match(kind .. ':(%d+)') or input:match(kind .. '=(%d+)') or input:match(kind .. '/(%d+)'))
end

local function ItemIcon(itemID)
	local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
	if name then return icon, name end
	-- the name isn't loaded yet, the icon always is
	C_Item.RequestLoadItemDataByID(itemID)
	return (select(5, C_Item.GetItemInfoInstant(itemID)))
end

function Lookup.GetItemInfo(itemID)
	itemID = tonumber(itemID)
	if not itemID then return nil end
	local icon, name = ItemIcon(itemID)
	return icon, name, itemID
end

function Lookup.GetSpellInfo(spellID)
	spellID = tonumber(spellID)
	if not spellID then return nil end
	local spell = C_Spell.GetSpellInfo(spellID)
	if not spell then return MISSING_ICON, nil, spellID end
	return spell.iconID, spell.name, spellID
end

local qualities = {}

function Lookup.CraftedQualityInfo(itemID)
	-- nil can mean not loaded yet, so only keep real answers
	if not qualities[itemID] then
		qualities[itemID] = C_TradeSkillUI.GetItemCraftedQualityInfo(itemID) or C_TradeSkillUI.GetItemReagentQualityInfo(itemID)
	end
	return qualities[itemID]
end

function Lookup.CraftedQuality(itemID)
	local info = Lookup.CraftedQualityInfo(itemID)
	if not info then return 0 end
	return info.quality, info.iconInventory
end

-- the same little mark the auction house puts behind a name
function Lookup.RankMark(itemID)
	local info = Lookup.CraftedQualityInfo(itemID)
	return info and ' ' .. CreateAtlasMarkup(info.iconChat, 17, 15, 1, 0) or ''
end

local venomstones = {}

local function IsVenomstone(itemID)
	if venomstones[itemID] == nil then
		local name = C_Item.GetItemNameByID(itemID)
		if not name then return false end
		venomstones[itemID] = name:find('Venomstone', 1, true) ~= nil
	end
	return venomstones[itemID]
end

function Lookup.ItemCountColor(itemID)
	if itemID and IsVenomstone(itemID) then return unpack(Lookup.VENOM_COLOR) end
end

function Lookup.ParseSpellInput(input)
	if input == '' then return nil end
	local spellID = tonumber(input) or LinkedID(input, 'spell')
	if spellID then return spellID end

	local itemID = LinkedID(input, 'item')
	local itemSpellID = itemID and select(2, C_Item.GetItemSpell(itemID))
	if itemSpellID then return itemSpellID end
	local spell = C_Spell.GetSpellInfo(input)
	return spell and spell.spellID
end

function Lookup.ParseItemInput(input)
	local itemID = LinkedID(input, 'item') or tonumber(input:match('^%d+$'))
	if not itemID or itemID > BIGGEST_ID then return nil end
	return (C_Item.GetItemInfoInstant(itemID))
end

-- a bare number counts as an item only when you own it
function Lookup.ParseSpellOrItemInput(input)
	if input == '' then return nil end
	local itemID = LinkedID(input, 'item')
	if itemID then return itemID, true end
	local spellID = LinkedID(input, 'spell')
	if spellID then return spellID, false end

	local number = tonumber(input)
	if number then
		local owned = C_Item.GetItemInfo(number) and C_Item.GetItemCount(number, true) > 0
		return number, owned or false
	end

	local spell = C_Spell.GetSpellInfo(input)
	if spell then return spell.spellID, false end
	itemID = C_Item.GetItemInfoInstant(input)
	if itemID then return itemID, true end
end

local function SpellHit(spellID, isItem)
	local spell = C_Spell.GetSpellInfo(spellID)
	return {
		id = spellID,
		name = spell and spell.name or 'Spell ' .. spellID,
		icon = spell and spell.iconID or MISSING_ICON,
		isItem = isItem,
	}
end

local Search = {}

local function NewSearch(query, cap, viewerKey)
	return Mixin({ needle = query:lower(), cap = cap or MAX_HITS, passives = viewerKey == 'buffs', hits = {}, seen = {} }, Search)
end

function Search:Matches(name)
	return name:lower():find(self.needle, 1, true) ~= nil
end

function Search:IsFull()
	return #self.hits >= self.cap
end

function Search:Add(id, name, icon, isItem)
	self.seen[isItem and 'i' .. id or id] = true
	table.insert(self.hits, { id = id, name = isItem and name .. ' [Item]' or name, icon = icon, isItem = isItem })
	return self:IsFull()
end

function Search:AddFlyout(flyoutID)
	local _, _, count = GetFlyoutInfo(flyoutID)
	for index = 1, count do
		local spellID, _, known = GetFlyoutSlotInfo(flyoutID, index)
		if spellID and known and not self.seen[spellID] then
			local spell = C_Spell.GetSpellInfo(spellID)
			if spell and self:Matches(spell.name) and self:Add(spellID, spell.name, spell.iconID) then return true end
		end
	end
	return false
end

-- all of these say true once there's enough, and that stops the loop
function Search:AddBookItem(item)
	if item.itemType == Enum.SpellBookItemType.Flyout then return self:AddFlyout(item.actionID) end
	if not item.spellID or self.seen[item.spellID] or not self:Matches(item.name) then return false end
	return self:Add(item.spellID, item.name, item.iconID)
end

function Search:AddTalent(configID, entryID)
	local entry = C_Traits.GetEntryInfo(configID, entryID)
	local talent = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
	local spellID = talent and talent.spellID
	if not spellID or self.seen[spellID] then return false end
	local spell = C_Spell.GetSpellInfo(spellID)
	if not spell or not self:Matches(spell.name) then return false end
	if not self.passives and C_Spell.IsSpellPassive(spellID) then return false end
	return self:Add(spellID, spell.name, spell.iconID)
end

function Search:AddTree(configID, treeID)
	for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
		local node = C_Traits.GetNodeInfo(configID, nodeID)
		for _, entryID in ipairs(node and node.entryIDs or {}) do
			if self:AddTalent(configID, entryID) then return true end
		end
	end
	return false
end

function Search:AddTalents()
	local configID, specID = C_ClassTalents.GetActiveConfigID(), PlayerUtil.GetCurrentSpecID()
	if not configID or not specID then return end

	local trees = {}
	local specTreeID = C_ClassTalents.GetTraitTreeForSpec(specID)
	if specTreeID then trees[specTreeID] = true end
	local loadout = C_Traits.GetConfigInfo(configID)
	for _, treeID in ipairs(loadout and loadout.treeIDs or {}) do trees[treeID] = true end
	for treeID in pairs(trees) do
		if self:AddTree(configID, treeID) then return end
	end
end

function Search:AddBags()
	for bag = 0, LAST_BAG do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local item = C_Container.GetContainerItemInfo(bag, slot)
			if item and not self.seen['i' .. item.itemID] and self:Matches(item.itemName) then
				if self:Add(item.itemID, item.itemName, item.iconFileID, true) then return end
			end
		end
	end
end

function Search:AddGear()
	for slot = 1, GEAR_SLOTS do
		local itemID = GetInventoryItemID('player', slot)
		if itemID and not self.seen['i' .. itemID] then
			local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(itemID)
			if name and self:Matches(name) and self:Add(itemID, name, icon, true) then return end
		end
	end
end

function Search:AddSpells()
	BUI.Tools.EachSpellBookItem(function(item) return self:AddBookItem(item) end)
	if not self:IsFull() then self:AddTalents() end
end

function Lookup.SearchSpells(query, maxHits, viewerKey)
	if query == '' then return {} end
	local spellID = tonumber(query) or LinkedID(query, 'spell')
	if spellID then return { SpellHit(spellID) } end

	local search = NewSearch(query, maxHits, viewerKey)
	search:AddSpells()
	if #search.hits == 0 then
		local spell = C_Spell.GetSpellInfo(query)
		if spell then search:Add(spell.spellID, spell.name, spell.iconID) end
	end
	return search.hits
end

local function ItemHit(itemID, unnamed)
	local icon, name = ItemIcon(itemID)
	return { id = itemID, name = name and name .. ' [Item]' or unnamed, icon = icon or MISSING_ICON, isItem = true }
end

function Lookup.SearchSpellsAndItems(query, maxHits, viewerKey)
	if query == '' then return {} end
	local itemID = LinkedID(query, 'item')
	if itemID then return { ItemHit(itemID, 'Item ' .. itemID) } end
	local spellID = LinkedID(query, 'spell')
	if spellID then return { SpellHit(spellID, false) } end
	local number = tonumber(query)
	if number then return { SpellHit(number, false), ItemHit(number, 'Item ' .. number .. ' [Item]') } end

	local search = NewSearch(query, maxHits, viewerKey)
	search:AddSpells()
	if not search:IsFull() then search:AddBags() end
	if not search:IsFull() then search:AddGear() end
	return search.hits
end
