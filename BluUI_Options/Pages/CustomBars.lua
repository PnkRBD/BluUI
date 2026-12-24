local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Modals, Widget = BUILib.Layout, BUILib.Modals, BUILib.Widget
local CustomBars = BUI.CustomBars
local IconEngine = BUI.IconEngine
local Pixel = BUI.Pixel

local MENU_WIDTH = 150
local PICK_WIDTH = 260
local NAME_WIDTH = 300
local ROW_TOOLS = { inset = 18, size = 22, gap = 12, room = 156 }
local TEXT_OFFSET = { min = -20, max = 20, step = 1 }
local UNKNOWN_ICON = 134400

local ID_PREFIX = 'customBar'
local NEW_ID = ID_PREFIX .. 'New'
local IMPORT_ID = ID_PREFIX .. 'Import'

local GROW_OPTIONS = {
	{ value = 'LEFT', text = 'Grow left' },
	{ value = 'RIGHT', text = 'Grow right' },
}
local ROW_OPTIONS = {
	{ value = 'DOWN', text = 'Down' },
	{ value = 'UP', text = 'Up' },
}

local ANCHORS = { { tag = 'Mouse', desc = 'Mouse cursor' } }
tAppendAll(ANCHORS, BUI.C.ANCHOR_FRAMES)

local Kit = BUI.OptionsKit
local RebuildPage, Option, Toggle = Kit.RebuildPage, Kit.Option, Kit.Toggle
local fonts
local selectedIndex = 1
local isImporting = false
local importCharacter
-- what got unticked, per character
local importSkips = {}
local railIcons = {}
local preview

local function Bars()
	return BUI.GetDB().customBars
end

local function Current()
	local bars = Bars()
	if not bars[selectedIndex] then selectedIndex = math.max(1, #bars) end
	return bars[selectedIndex]
end

local function Apply()
	CustomBars.RefreshBar(selectedIndex)
	preview:Update()
end

local function Describe(id, isItem)
	local Find = isItem and BUI.Lookup.GetItemInfo or BUI.Lookup.GetSpellInfo
	local icon, name = Find(id)
	return icon or UNKNOWN_ICON, name or ((isItem and 'Item ' or 'Spell ') .. id)
end

local ENTRIES = {}

function ENTRIES.slot(slot)
	local entry = {
		name = 'Trinket ' .. tIndexOf(IconEngine.TRINKET_SLOTS, slot),
		icon = UNKNOWN_ICON,
		sub = 'Nothing equipped',
		hideKey = CustomBars.SlotKey(slot),
		itemID = GetInventoryItemID('player', slot),
	}
	if entry.itemID then entry.icon, entry.sub = Describe(entry.itemID, true) end
	return entry
end

function ENTRIES.racial(spellID)
	local icon, name = Describe(spellID, false)
	return { icon = icon, name = name, sub = 'Racial, added automatically', hideKey = CustomBars.RacialKey(spellID) }
end

function ENTRIES.custom(stored)
	local id, isItem, isExplicitSpell = IconEngine.ExtractSpellItemID(stored)
	if not id then return end

	local icon, name = Describe(id, isItem)
	local kind, itemID = IconEngine.ClassifyAsSpellOrItem(id, isItem, nil, isExplicitSpell)
	local sub = (isItem and 'Item ' or 'Spell ') .. id
	if kind == 'spell' and not IconEngine.IsKnownSpell(id) then
		sub = sub .. ', not known'
	elseif kind == 'trinket' and not C_Item.IsEquippedItem(itemID) then
		sub = sub .. ', not equipped'
	end
	return {
		stored = stored,
		id = id,
		icon = icon,
		name = name,
		sub = sub,
		hideKey = id,
		isConsumable = kind == 'consumable',
		isPotion = isItem and BUI.CDM.Custom.IsPotionItem(id),
	}
end

local function Entries(bar)
	local entries = {}
	CustomBars.ForEachIcon(bar, function(kind, value)
		local entry = ENTRIES[kind](value)
		if entry then table.insert(entries, entry) end
	end)
	return entries
end

-- what doesn't show right now has no row, but it keeps its place in the list
local function SaveOrder(spells, entries)
	local order = {}
	for index, entry in ipairs(entries) do order[index] = entry.stored or entry.hideKey end

	local isListed = tInvert(order)
	for _, stored in ipairs(spells) do
		if not isListed[stored] then table.insert(order, stored) end
	end
	wipe(spells)
	tAppendAll(spells, order)
end

local function FirstIcon(bar)
	for _, entry in ipairs(Entries(bar)) do
		if entry.icon ~= UNKNOWN_ICON then return entry.icon end
	end
end

local function RailIconChanged()
	return FirstIcon(Current()) ~= railIcons[selectedIndex]
end

local function RefreshList(page)
	if RailIconChanged() then RebuildPage() else Kit.RebuildPane(page) end
end

local function PlayerSpecs()
	local specs = {}
	for index = 1, GetNumSpecializations() do
		local specID, name = C_SpecializationInfo.GetSpecializationInfo(index)
		specs[index] = { key = tostring(specID), name = name }
	end
	return specs
end

-- only the specs it's hidden for are saved
local function ShowForSpec(bar, hideKey, specKey, isShown)
	local specs = bar.iconSpecs[hideKey] or {}
	if isShown then
		specs[specKey] = nil
	else
		specs[specKey] = false
	end
	bar.iconSpecs[hideKey] = next(specs) ~= nil and specs or nil
end

local function IsShownForSpec(bar, hideKey, specKey)
	local specs = bar.iconSpecs[hideKey]
	return not specs or specs[specKey] ~= false
end

local function SpecSuffix(bar, hideKey, specs)
	local names = {}
	for _, spec in ipairs(specs) do
		if IsShownForSpec(bar, hideKey, spec.key) then table.insert(names, spec.name) end
	end
	if #names == #specs then return '' end
	if #names == 0 then return ', no spec' end
	return ', ' .. table.concat(names, ' and ') .. ' only'
end

local function ConfirmDelete(index)
	local name = Bars()[index].name
	Modals.Confirm({
		parent = Kit.Window().frame,
		title = 'Delete ' .. name,
		message = 'Delete "' .. name .. '"? Its tracked spells and items go with it.',
		confirmText = 'Delete',
		cancelText = 'Cancel',
		onConfirm = function()
			CustomBars.DeleteBar(index)
			selectedIndex = math.max(1, index - 1)
			RebuildPage()
		end,
	})
end

local function NameOption(bar)
	return {
		label = 'Name',
		kind = 'input',
		placeholder = 'Name',
		get = function() return bar.name end,
		set = function(name)
			if name == '' then return end
			bar.name = name
			RebuildPage()
		end,
	}
end

local function FontMenu()
	local general = BUI.GetDB().general
	return {
		entries = fonts,
		width = MENU_WIDTH,
		get = function() return general.trackingFont or BUI.C.GLOBAL_OPTION end,
		set = function(value) general.trackingFont = value ~= BUI.C.GLOBAL_OPTION and value or nil end,
	}
end

local function AddSwitch(board, option, tip, After)
	board:AddSwitch(option.label, option.get, function(value)
		option.set(value)
		Apply()
		if After then After() end
	end, tip)
end

-- prefix is cooldownText or stackText, the rest of the keys are the same
local function AddTextRow(board, bar, name, sub, prefix, biggest, switchKey)
	board:AddTools(name, sub, {
		{ icon = 'text', title = name, options = {
			Option(bar, 'Size', prefix .. 'Size', { min = 8, max = biggest, step = 1 }),
			Option(bar, 'Position', prefix .. 'Position', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
			Kit.Pixels(Option(bar, 'Horizontal', prefix .. 'OffsetX', TEXT_OFFSET)),
			Kit.Pixels(Option(bar, 'Vertical', prefix .. 'OffsetY', TEXT_OFFSET)),
		} },
		Kit.OnUnlessOff(bar, nil, switchKey),
	}, Apply)
end

local function AddLookRows(board, bar)
	board:AddTools('Icons', 'Size, border and opacity', {
		Kit.Color(bar, 'Border color', 'borderColor'),
		{ title = 'Icons', options = {
			Option(bar, 'Icon size', 'iconSize', { min = 20, max = 80, step = 1 }),
			Option(bar, 'Spacing', 'spacing', { min = -20, max = 20, step = 1 }),
			{
				label = 'Zoom %',
				min = 0,
				max = 20,
				step = 1,
				get = function() return math.round(bar.zoom * 100) end,
				set = function(value) bar.zoom = value / 100 end,
			},
			Option(bar, 'Border size', 'borderSize', { min = 0, max = 5, step = 1 }),
			Option(bar, 'Opacity %', 'barOpacity', { min = 0, max = 100, step = 1 }),
		} },
	}, Apply)
	board:AddTools('Layout', 'Grow direction, rows and layering', {
		Kit.Menu(bar, 'growDirection', GROW_OPTIONS),
		{ title = 'Layout', options = {
			Option(bar, 'Row growth', 'growVertical', { entries = ROW_OPTIONS }),
			Option(bar, 'Icons per row, 0 for one row', 'maxPerRow', { min = 0, max = 20, step = 1 }),
			Option(bar, 'Strata', 'frameStrata', { entries = BUI.C.STRATA_OPTIONS }),
			Option(bar, 'Frame level', 'frameLevel', { min = 0, max = 100, step = 1 }),
		} },
	}, Apply)
	board:AddTools('Font', 'Cooldown and stack text on every bar', { FontMenu() }, CustomBars.RefreshAllBars)
	AddTextRow(board, bar, 'Cooldown text', 'Time left on each icon', 'cooldownText', 24, 'showCooldownText')
	AddTextRow(board, bar, 'Stack text', 'Charges and item counts', 'stackText', 20, 'showStackText')
end

local function SettingsBoard(ui, parent, width, bar, index, page)
	local function ListChanged()
		RefreshList(page)
	end

	local board = ui.Board(parent, width, {
		title = bar.name,
		description = 'A row of icons for the cooldowns, trinkets and potions you pick. Unlock it with the eye to drag it, right-click it to lock it again.',
		buttons = {
			{ text = 'Duplicate', icon = 'copy', onClick = function()
				selectedIndex = CustomBars.DuplicateBar(index)
				RebuildPage()
			end },
			{ text = 'Delete', style = 'danger', onClick = function() ConfirmDelete(index) end },
		},
	})
	board:AddTools('Bar', 'Name, position and on or off', {
		{ icon = 'pencil', title = 'Bar', options = { NameOption(bar) } },
		BUI.PositionTool(bar, { noCenter = true, frames = ANCHORS }),
		Kit.Eye('Unlock to drag it', function() return not bar.locked end, function(value)
			bar.locked = not value
			Apply()
		end),
		Toggle(bar, nil, 'enabled'),
	}, Apply)
	AddSwitch(board, Toggle(bar, 'Racials', 'showRacials'), 'Add the racial abilities you know', ListChanged)
	AddSwitch(board, Toggle(bar, 'Hide when not in bags', 'hideIfNotInBags'), 'Skip items you have none of')
	AddSwitch(board, Kit.OnUnlessOff(bar, 'Tooltips', 'showTooltips'), 'Show the tooltip when hovering an icon')
	AddSwitch(board, Toggle(bar, 'Hide the global cooldown', 'hideGCD'), 'No cooldown swipe while only the global cooldown is running')
	board:AddTools('Trinkets', 'Add your equipped trinkets', {
		{ title = 'Trinkets', options = { Toggle(bar, 'Usable trinkets only', 'trinketsUsableOnly') } },
		Toggle(bar, nil, 'showTrinkets', { onChange = ListChanged }),
	}, Apply)
	AddLookRows(board, bar)
	return board
end

local function EntryOptions(bar, entry, specs)
	local options = {}
	for index, spec in ipairs(specs) do
		options[index] = {
			label = 'Show as ' .. spec.name,
			get = function() return IsShownForSpec(bar, entry.hideKey, spec.key) end,
			set = function(value) ShowForSpec(bar, entry.hideKey, spec.key, value) end,
		}
	end
	if entry.isConsumable then
		table.insert(options, {
			label = 'Hide when you have none',
			get = function() return bar.hideWhenZero[entry.id] == true end,
			set = function(value) bar.hideWhenZero[entry.id] = value or nil end,
		})
	end
	if entry.itemID then
		table.insert(options, {
			label = 'Skip this trinket',
			get = function() return bar.trinketBlacklist[entry.itemID] == true end,
			set = function(value) bar.trinketBlacklist[entry.itemID] = value or nil end,
		})
	end
	return options
end

local function PotionButton(ui, row, bar, entry, page)
	local label = BUI.CDMPotionTitle(entry.id)
	if BUI.CDM.GetPotionPrioFor(entry.stored) then label = label .. ', customized' end
	return ui.IconButton(row, 'cog', label, function()
		BUI.ShowCDMPotionModal(entry.id, entry.stored, true, function()
			Apply()
			page:RebuildCurrent()
		end)
	end)
end

local function RemoveButton(ui, row, bar, entry, page)
	return ui.IconButton(row, 'x', 'Remove ' .. entry.name, function()
		table.remove(bar.customSpells, tIndexOf(bar.customSpells, entry.stored))
		Apply()
		RefreshList(page)
	end, 'danger', Layout.ERASE_SIZE)
end

local function ShowOnBarEye(ui, row, bar, entry)
	return ui.Tool(row, {
		icon = 'eye',
		tooltip = 'Show on the bar',
		get = function() return bar.hiddenIcons[entry.hideKey] ~= true end,
		set = function(value)
			bar.hiddenIcons[entry.hideKey] = not value or nil
			Apply()
		end,
	})
end

local function AddEntryRow(ui, board, bar, entry, specs, page)
	local row, title, subtitle = board:AddDragRow(entry.name, ROW_TOOLS.room, entry.sub, entry.icon)
	local x = ROW_TOOLS.inset
	local function Put(tool, size)
		tool:SetPoint('RIGHT', -x, 0)
		x = x + size + ROW_TOOLS.gap
	end

	-- trinkets and racials put themselves in, nothing to remove there
	if entry.stored then
		Put(RemoveButton(ui, row, bar, entry, page), Layout.ERASE_SIZE)
	else
		x = x + Layout.ERASE_SIZE + ROW_TOOLS.gap
	end
	Put(ShowOnBarEye(ui, row, bar, entry), ROW_TOOLS.size)
	if entry.isPotion then Put(PotionButton(ui, row, bar, entry, page), ROW_TOOLS.size) end
	Put(ui.Tool(row, { title = entry.name, options = EntryOptions(bar, entry, specs) }, Apply), ROW_TOOLS.size)

	ui.Bind(row, function()
		local isHidden = bar.hiddenIcons[entry.hideKey] == true
		local isSkipped = entry.itemID and bar.trinketBlacklist[entry.itemID]
		row.icon:SetDesaturated(isHidden)
		title:SetAlpha(isHidden and 0.45 or 1)
		subtitle:SetAlpha(isHidden and 0.45 or 1)
		subtitle:SetText(entry.sub .. (isSkipped and ', skipped' or '') .. SpecSuffix(bar, entry.hideKey, specs))
	end)
end

-- lined up with the rows you can drag
local function PlainRow(ui, board, search, title, sub)
	local row = Layout.TableSection.AddRow(board, search)
	ui.RowTitle(row, title, sub, Layout.DRAG_TITLE_X, NAME_WIDTH)
	return row
end

local function AddSearchRow(ui, board, spells, page)
	local row = PlainRow(ui, board, 'add a spell or item', 'Add a spell or item', 'Name, ID or link')
	local search = BUI.SpellSearch(ui, row, PICK_WIDTH, { onPick = function(hit)
		local stored = hit.isItem and IconEngine.ItemEntry(hit.id) or IconEngine.SpellEntry(hit.id)
		if tContains(spells, stored) then return end
		table.insert(spells, stored)
		Apply()
		RefreshList(page)
	end })
	search:SetPoint('RIGHT', -ui.ROW_INSET, 0)
end

local function TrackedBoard(ui, parent, width, bar, page)
	local spells, entries, specs = bar.customSpells, Entries(bar), PlayerSpecs()
	local board = ui.Board(parent, width, {
		title = 'Tracked spells and items',
		description = 'Top to bottom here is first to last on the bar. Drag a row to reorder it. Type a name, paste an ID or a link, then press Enter.',
		columns = { { 'Spell or item', Layout.DRAG_TITLE_X } },
	})
	AddSearchRow(ui, board, spells, page)

	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(entries, index, delta, count)
		page:Resize()
	end, function()
		SaveOrder(spells, entries)
		Apply()
		if RailIconChanged() then RebuildPage() end
	end)
	for _, entry in ipairs(entries) do AddEntryRow(ui, board, bar, entry, specs, page) end
	if #entries == 0 then
		PlainRow(ui, board, 'nothing tracked yet', 'Nothing tracked yet', 'Search above to add a spell or an item')
	end
	return board
end

local function Import()
	local picks = {}
	for _, bar in ipairs(CustomBars.GetBarInfoForCharacter(importCharacter)) do
		if not importSkips[importCharacter][bar.index] then table.insert(picks, bar.index) end
	end
	if #picks == 0 then return end

	CustomBars.CopyBarsFromCharacter(importCharacter, picks)
	selectedIndex = #Bars()
	isImporting = false
	RebuildPage()
end

local function CharacterMenu(characters)
	local entries = {}
	for index, character in ipairs(characters) do entries[index] = { value = character, text = character } end
	return {
		entries = entries,
		width = PICK_WIDTH,
		get = function() return importCharacter end,
		set = function(value) importCharacter = value end,
	}
end

local function ImportBoard(ui, parent, width, page)
	local characters = CustomBars.GetOtherCharacters()
	local board = ui.Board(parent, width, {
		title = 'Import',
		description = 'Copy custom bars from another character on this account. Copies keep their icons and settings and land at the center of the screen.',
		buttons = #characters > 0 and { { text = 'Import', icon = 'copy', style = 'primary', onClick = Import } } or nil,
	})
	if #characters == 0 then
		board:AddRow('Nothing to import', 'No other character on this account has custom bars yet')
		return board
	end

	if not tContains(characters, importCharacter) then importCharacter = characters[1] end
	board:AddTools('Character', 'Where to copy from', { CharacterMenu(characters) }, function() page:RebuildCurrent() end)

	local skips = GetOrCreateTableEntry(importSkips, importCharacter)
	board:AddCaption('Bars to copy')
	for _, bar in ipairs(CustomBars.GetBarInfoForCharacter(importCharacter)) do
		board:AddSwitch(bar.name .. '  (' .. bar.count .. ')', function() return not skips[bar.index] end, function(value)
			skips[bar.index] = not value or nil
		end, bar.count .. ' tracked spells and items')
	end
	return board
end

local function EmptyNote(bar)
	if not bar then
		return Current() and 'Pick a bar from the rail to see it here' or 'Nothing here yet, start a bar from the rail or import one'
	end
	if #Entries(bar) > 0 then return 'Nothing on this bar shows for this character right now' end
	return 'Nothing on this bar yet, add a spell or an item below'
end

local Preview = {}

function Preview:Icon(index)
	if not self.icons[index] then
		local icon = CreateFrame('Frame', nil, self)
		icon.texture = icon:CreateTexture(nil, 'ARTWORK')
		Widget.PixelPoint(icon.texture, 'TOPLEFT', nil, nil, 1, -1)
		Widget.PixelPoint(icon.texture, 'BOTTOMRIGHT', nil, nil, -1, 1)
		self.icons[index] = icon
	end
	return self.icons[index]
end

function Preview:Arrange(bar, textures)
	local count = #textures
	local perRow = bar.maxPerRow > 0 and math.min(bar.maxPerRow, count) or count
	local rows = math.ceil(count / perRow)
	local step = bar.iconSize + bar.spacing
	local scale = math.min(1,
		(self:GetWidth() - 40) / (perRow * step - bar.spacing),
		(self:GetHeight() - 20) / (rows * step - bar.spacing))

	local size = math.floor(bar.iconSize * scale)
	step = size + math.floor(bar.spacing * scale + 0.5)
	local left, top = -(perRow - 1) * step / 2, (rows - 1) * step / 2
	for index = 1, count do
		local column, row = (index - 1) % perRow, math.floor((index - 1) / perRow)
		if bar.growDirection == 'LEFT' then column = perRow - 1 - column end
		if bar.growVertical == 'UP' then row = rows - 1 - row end

		local icon = self:Icon(index)
		icon:SetSize(size, size)
		icon:ClearAllPoints()
		icon:SetPoint('CENTER', left + column * step, top - row * step)
		icon.texture:SetTexture(textures[index])
	end
end

function Preview:Update()
	local bar = not isImporting and Current() or nil
	local textures = bar and CustomBars.ShownIcons(bar) or {}
	for index, icon in ipairs(self.icons) do icon:SetShown(index <= #textures) end
	self.note:SetShown(#textures == 0)
	if #textures == 0 then return self.note:SetText(EmptyNote(bar)) end

	self:Arrange(bar, textures)
	local zoom, border = bar.zoom, bar.borderColor
	for index = 1, #textures do
		local icon = self.icons[index]
		icon.texture:SetTexCoord(zoom, 1 - zoom, zoom, 1 - zoom)
		Pixel.ApplyBorder(icon, bar.borderSize, border[1], border[2], border[3], border[4] or 1)
	end
end

local function PreviewStage(band, kit)
	preview = Mixin(CreateFrame('Frame', nil, band), Preview)
	preview:SetAllPoints()
	preview.icons = {}
	preview.note = kit.Text(preview, '', 12, 'muted')
	preview.note:SetPoint('CENTER')
	return preview
end

local function Pane(ui, parent, width, item, page)
	if item.id == NEW_ID then
		selectedIndex = CustomBars.AddBar()
		isImporting = false
		RebuildPage()
		return {}
	end
	if item.id == IMPORT_ID then return { ImportBoard(ui, parent, width, page) } end

	local bar = Bars()[item.index]
	return { SettingsBoard(ui, parent, width, bar, item.index, page), TrackedBoard(ui, parent, width, bar, page) }
end

local function RailGroup(canAdd)
	local items = {}
	wipe(railIcons)
	for index, bar in ipairs(Bars()) do
		railIcons[index] = FirstIcon(bar)
		items[index] = { id = ID_PREFIX .. index, label = bar.name, texture = railIcons[index], icon = 'capsule', index = index }
	end
	if canAdd then table.insert(items, { id = NEW_ID, label = 'New bar', icon = 'plus' }) end
	table.insert(items, { id = IMPORT_ID, label = 'Import', icon = 'copy' })
	return { title = 'Custom bars', items = items }
end

local function Owns(id)
	return id:sub(1, #ID_PREFIX) == ID_PREFIX
end

local function Select(id)
	isImporting = id == IMPORT_ID
	selectedIndex = tonumber(id:match('%d+$')) or selectedIndex
end

local function BarID()
	return Current() and ID_PREFIX .. selectedIndex or IMPORT_ID
end

local function ActiveID()
	return isImporting and IMPORT_ID or BarID()
end

local function Prepare(fontEntries)
	fonts = fontEntries
	BUI.OnModuleChange('customBars', Kit.Repaint)
end

-- the cooldown manager page puts these in its own rail
BUI.CustomBarsPage = {
	IMPORT_ID = IMPORT_ID,
	Owns = Owns,
	RailGroup = RailGroup,
	Select = Select,
	BarID = BarID,
	ActiveID = ActiveID,
	Pane = Pane,
	PreviewStage = PreviewStage,
	Prepare = Prepare,
}
