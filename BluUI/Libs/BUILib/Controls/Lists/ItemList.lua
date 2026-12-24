local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Modals = BUILib.Modals
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local ROW = { height = 30, stride = 31 }
local INPUT_HEIGHT = 26
local RESULT_HEIGHT = 28
local CARD = { width = 220, height = 180, gap = 20, padding = 35, icon = 48, border = { 0.4, 0.4, 0.4, 1 } }
local REMOVABLE_COLOR = { 1, 0.6, 0.2 }
local QUESTION_MARK_ICON = 134400

local function CroppedIcon(parent, size)
	local icon = parent:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(size, size)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	return icon
end

local function CardText(parent, text, size, color)
	local line = Controls.Text(parent, text, size, color)
	line:SetWidth(CARD.width - 20)
	line:SetJustifyH('CENTER')
	line:SetWordWrap(true)
	line:SetMaxLines(2)
	return line
end

local function Card(parent, choice, onClick)
	local card = Widget.New(parent, 'Button', { bg = Theme.bg.card, border = CARD.border, size = { CARD.width, CARD.height } }).frame
	card:SetClipsChildren(true)

	local content = CreateFrame('Frame', nil, card)
	content:SetPoint('LEFT', 8, 0)
	content:SetPoint('RIGHT', -8, 0)
	content:SetPoint('CENTER')

	local icon = Widget.Icon(content, choice.icon, CARD.icon)
	icon:SetPoint('TOP', 0, -4)

	local titleTop = CARD.icon + 16
	local title = CardText(content, choice.name, 14, Theme.text.primary)
	title:SetPoint('TOP', 0, -titleTop)

	local noteTop = titleTop + math.ceil(title:GetStringHeight()) + 2
	local note = CardText(content, choice.label .. ': ' .. choice.id, 12, Theme.text.muted)
	note:SetPoint('TOP', 0, -noteTop)
	content:SetHeight(Widget.EvenSize(noteTop + 4))

	card:SetScript('OnEnter', function() card:SetBackdropBorderColor(Theme.GetAccent()) end)
	card:SetScript('OnLeave', function() card:SetBackdropBorderColor(unpack(CARD.border)) end)
	card:SetScript('OnClick', onClick)
	return card
end

local function SpellAndItem(itemID, spellID)
	local choices = {}

	local spellName = C_Spell.GetSpellName(spellID)
	if spellName then
		local icon = C_Spell.GetSpellTexture(spellID) or QUESTION_MARK_ICON
		table.insert(choices, { type = 'spell', id = spellID, name = spellName, icon = icon, label = 'Spell ID' })
	end

	local itemName, _, _, _, _, _, _, _, _, itemIcon = C_Item.GetItemInfo(itemID)
	if not itemName then
		itemIcon = select(5, C_Item.GetItemInfoInstant(itemID))
		C_Item.RequestLoadItemDataByID(itemID)
	end
	table.insert(choices, { type = 'item', id = itemID, name = itemName or 'Item ' .. itemID, icon = itemIcon or QUESTION_MARK_ICON, label = 'Item ID' })
	return choices
end

function Controls.ShowDragDropPicker(parent, itemID, spellID, onSelect, forceShow)
	local choices = SpellAndItem(itemID, spellID)
	if #choices == 1 and not forceShow then return onSelect(choices[1].type, choices[1].id) end

	local cardsWidth = #choices * (CARD.width + CARD.gap) - CARD.gap
	local overlay, dialog, Close = Modals.CreateBase(cardsWidth + CARD.padding * 2, 290, parent ~= nil, parent)
	if not parent then
		overlay:SetFrameLevel(500)
		dialog:SetFrameLevel(510)
	end
	Modals.CreateTitle(dialog, 'Choose Type to Add')

	local cards = CreateFrame('Frame', nil, dialog)
	cards:SetSize(cardsWidth, CARD.height)
	cards:SetPoint('CENTER', 0, 5)
	for index, choice in ipairs(choices) do
		local card = Card(cards, choice, function()
			Close()
			onSelect(choice.type, choice.id)
		end)
		card:SetPoint('TOPLEFT', (index - 1) * (CARD.width + CARD.gap), 0)
	end

	local cancel = Modals.CreateButton(dialog, 'Cancel', Modals.BTN_CANCEL, 100)
	cancel:SetPoint('BOTTOM', 0, 15)
	cancel:SetScript('OnClick', Close)

	overlay:SetScript('OnKeyDown', function(_, key)
		if key == 'ESCAPE' then Close() end
	end)
end

local function ResultRow(dropdown, index)
	local top = -2 - (index - 1) * RESULT_HEIGHT
	local row = CreateFrame('Button', nil, dropdown)
	row:SetHeight(RESULT_HEIGHT)
	row:SetPoint('TOPLEFT', 2, top)
	row:SetPoint('TOPRIGHT', -2, top)

	local highlight = Widget.Create(row, 1, 1, 1, 0.1)
	highlight:SetAllPoints()
	highlight:Hide()
	row:SetScript('OnEnter', function() highlight:Show() end)
	row:SetScript('OnLeave', function() highlight:Hide() end)

	row.icon = CroppedIcon(row, 22)
	row.icon:SetPoint('LEFT', 6, 0)

	row.name = Controls.Text(row, '', 12, Theme.text.primary)
	row.name:SetPoint('LEFT', row.icon, 'RIGHT', 8, 0)

	row.id = Controls.Text(row, '', 11, Theme.text.muted)
	row.id:SetPoint('RIGHT', -8, 0)
	return row
end

local function ResultsDropdown(anchor, onPick)
	local dropdown = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
	Widget.HairlineBackdrop(dropdown)
	dropdown:SetBackdropColor(0.12, 0.12, 0.12, 0.98)
	dropdown:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
	dropdown:Hide()
	dropdown:SetScript('OnShow', function() Controls.openMenus = Controls.openMenus + 1 end)
	dropdown:SetScript('OnHide', function() Controls.openMenus = Controls.openMenus - 1 end)

	local rows = {}
	for index = 1, 10 do
		local row = ResultRow(dropdown, index)
		row:SetScript('OnClick', function() onPick(row.result) end)
		rows[index] = row
	end

	function dropdown:ShowResults(results)
		if #results == 0 then return self:Hide() end

		for index, row in ipairs(rows) do
			local result = results[index]
			row:SetShown(result ~= nil)
			if result then
				row.result = result
				row.icon:SetTexture(result.icon)
				row.name:SetText(result.name)
				row.id:SetText(result.id)
			end
		end

		self:SetFrameStrata(anchor:GetFrameStrata())
		self:SetFrameLevel(anchor:GetFrameLevel() + 20)
		Widget.MatchScale(self, anchor)
		self:SetHeight(math.min(#results, #rows) * RESULT_HEIGHT + 4)
		self:ClearAllPoints()
		self:SetPoint('TOPLEFT', anchor, 'BOTTOMLEFT', 0, -2)
		self:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, -2)
		self:Show()
	end

	return dropdown
end

function Controls.AttachAutocomplete(editBox, search, onSelect, anchor)
	local dropdown
	dropdown = ResultsDropdown(anchor, function(result)
		dropdown:Hide()
		editBox:SetText('')
		editBox:ClearFocus()
		onSelect(result)
	end)

	editBox:HookScript('OnTextChanged', function(_, userInput)
		if not userInput then return end

		local text = editBox:GetText()
		if #text < 2 then return dropdown:Hide() end
		dropdown:ShowResults(search(text))
	end)
	editBox:HookScript('OnEscapePressed', function() dropdown:Hide() end)
	editBox:HookScript('OnEditFocusLost', function()
		-- clicking a result takes the focus first
		C_Timer.After(0.15, function()
			if not dropdown:IsMouseOver() then dropdown:Hide() end
		end)
	end)
end

local List = {}

function List:AddDroppedItem(itemID)
	local onAdd = self.options.onAdd
	local _, spellID = C_Item.GetItemSpell(itemID)
	if not spellID or self.options.noDragPicker then return onAdd('item:' .. itemID) end

	Controls.ShowDragDropPicker(self:GetParent(), itemID, spellID, function(kind, id) onAdd(kind .. ':' .. id) end)
end

function List:TakeDrop()
	local kind, id, _, spellID = GetCursorInfo()
	if kind ~= 'item' and kind ~= 'spell' then return false end

	ClearCursor()
	if kind == 'item' then
		self:AddDroppedItem(id)
	elseif spellID then
		self.options.onAdd('spell:' .. spellID)
	end
	return true
end

function List:AcceptDrops(frame)
	if not self.options.onAdd then return end

	frame:SetScript('OnReceiveDrag', function() self:TakeDrop() end)
	frame:SetScript('OnMouseDown', function(_, mouseButton)
		if mouseButton == 'LeftButton' then self:TakeDrop() end
	end)
end

function List:AddInput()
	local options = self.options
	local box = Widget.New(self, 'Frame', { bg = Theme.bg.input, border = Theme.border.input, size = { options.width - 54, INPUT_HEIGHT } })
	local input = box.frame
	input:SetPoint('TOPLEFT')
	input:EnableMouse(true)
	self:AcceptDrops(input)

	local editBox = CreateFrame('EditBox', nil, input)
	editBox:SetPoint('LEFT', 10, 0)
	editBox:SetPoint('RIGHT', -10, 0)
	editBox:SetHeight(20)
	editBox:SetAutoFocus(false)
	BUILib.WriteFont(editBox, BUILib.Font, BUILib.FONT_SIZE, '')
	editBox:SetTextColor(unpack(Theme.text.primary))

	local placeholder = Controls.Text(editBox, options.hint, BUILib.FONT_SIZE, Theme.text.muted)
	placeholder:SetPoint('LEFT')

	local function Submit()
		local text = editBox:GetText()
		if text == '' then return end

		options.onAdd(text)
		editBox:SetText('')
		editBox:ClearFocus()
	end

	local SetHovered = box:SetupHoverBorder()
	editBox:SetScript('OnEnter', function() SetHovered(true) end)
	editBox:SetScript('OnLeave', function()
		if not editBox:HasFocus() then SetHovered(false) end
	end)
	editBox:SetScript('OnEditFocusGained', function() SetHovered(true) end)
	editBox:SetScript('OnEditFocusLost', function() SetHovered(false) end)
	editBox:SetScript('OnEscapePressed', editBox.ClearFocus)
	editBox:SetScript('OnEnterPressed', Submit)
	editBox:SetScript('OnTextChanged', function() placeholder:SetShown(editBox:GetText() == '') end)
	editBox:SetScript('OnReceiveDrag', function() self:TakeDrop() end)
	editBox:SetScript('OnMouseDown', function(_, mouseButton)
		if mouseButton == 'LeftButton' and not self:TakeDrop() then editBox:SetFocus() end
	end)

	local add = Controls.Button(self, 'Add', 50, Submit)
	add:SetHeight(INPUT_HEIGHT)
	add:SetPoint('LEFT', input, 'RIGHT', 4, 0)

	Controls.AttachAutocomplete(editBox, options.searchFunc, options.onSearchSelect, input)
end

local function PaintRow(row, enabled)
	local color = Theme.text.disabled
	if enabled then color = row.data.removable == true and REMOVABLE_COLOR or Theme.text.primary end

	row.name:SetTextColor(unpack(color))
	row.icon:SetDesaturated(not enabled)
	row.icon:SetAlpha(enabled and 1 or 0.5)
end

local function RowEnter(row)
	local entry = row.data
	row:SetBackdropColor(unpack(Theme.bg.hover))
	row:SetBackdropBorderColor(unpack(Theme.border.hover))

	GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
	if type(entry.id) == 'number' then
		GameTooltip:SetSpellByID(entry.id)
	else
		GameTooltip:SetText(entry.name)
	end
	if entry.tip then GameTooltip:AddLine(entry.tip, 1, 1, 1, true) end
	if not row.list.options.hideID then GameTooltip:AddLine('ID: ' .. entry.id, 0.5, 0.5, 0.5) end
	GameTooltip:Show()
end

local function RowLeave(row)
	GameTooltip:Hide()
	if row.list.dragged == row.index then return end

	row:SetBackdropColor(unpack(Theme.bg.light))
	row:SetBackdropBorderColor(unpack(Theme.border.default))
end

local function AddCheckbox(row)
	local box = Widget.New(row, 'Button', { bg = Theme.bg.input, border = Theme.border.input, size = { 18, 18 } }).frame
	box:SetPoint('LEFT', 6, 0)
	row.box = box

	row.checkMark = Widget.Create(box, Theme.GetAccent())
	row.checkMark:SetSize(12, 12)
	row.checkMark:SetPoint('CENTER')

	box:SetScript('OnClick', function()
		local entry = row.data
		entry.enabled = not entry.enabled
		row.checkMark:SetShown(entry.enabled)
		PaintRow(row, entry.enabled)
		row.list.options.onCheckboxChange(entry.id, entry.enabled, row)
	end)
	box:SetScript('OnEnter', function()
		local red, green, blue = Theme.GetAccent()
		box:SetBackdropBorderColor(red, green, blue, 1)
	end)
	box:SetScript('OnLeave', function() box:SetBackdropBorderColor(unpack(Theme.border.input)) end)
end

local function AddIcon(row, left)
	local onIconClick = row.list.options.onIconClick
	local frame = Widget.New(row, 'Frame', { bg = Theme.bg.dark, border = Theme.border.default, size = { 26, 26 } }).frame
	frame:SetPoint('LEFT', left, 0)
	row.icon = CroppedIcon(frame, 24)
	row.icon:SetPoint('CENTER')
	if not onIconClick then return end

	frame:EnableMouse(true)
	frame:SetScript('OnEnter', function() frame:SetBackdropBorderColor(unpack(Theme.border.hover)) end)
	frame:SetScript('OnLeave', function() frame:SetBackdropBorderColor(unpack(Theme.border.default)) end)
	frame:SetScript('OnMouseDown', function(_, mouseButton)
		if mouseButton == 'LeftButton' then onIconClick(row.data.id, row) end
	end)
end

function List:Row()
	local options = self.options
	local row = Widget.New(self.child, 'Frame', { bg = Theme.bg.light, border = Theme.border.default, size = { options.width - 14, ROW.height } }).frame
	row.list = self
	row:EnableMouse(true)
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('OnLeave', RowLeave)

	if options.showCheckbox then AddCheckbox(row) end
	AddIcon(row, self.iconLeft)

	row.name = Controls.Text(row, '', BUILib.FONT_SIZE, Theme.text.primary)
	row.name:SetPoint('LEFT', row.icon, 'RIGHT', 9, 0)
	row.name:SetPoint('RIGHT', options.hideID and -32 or -90, 0)
	row.name:SetJustifyH('LEFT')

	row.id = Controls.Text(row, '', 10, Theme.text.muted)
	row.id:SetPoint('RIGHT', -28, 0)
	row.id:SetShown(not options.hideID)

	row.xBtn = Controls.Icon(row, { preset = 'close', size = 24, onClick = function() self:RemoveItem(row.data) end })
	row.xBtn:SetPoint('RIGHT', -4, 0)

	if options.onRowRightClick then
		row:SetScript('OnMouseUp', function(_, mouseButton)
			if mouseButton == 'RightButton' then options.onRowRightClick(row.data.id, row) end
		end)
	end

	if options.orderable then
		row:RegisterForDrag('LeftButton')
		row:SetScript('OnDragStart', function() self:StartDrag(row) end)
		row:SetScript('OnDragStop', function() self:StopDrag() end)
	end
	return row
end

function List:FillRow(row, entry, index)
	local options = self.options
	local isDragged = self.dragged == index
	row.index = index
	row.data = entry
	row.icon:SetTexture(entry.icon)
	row.name:SetText(entry.name)
	row.id:SetText('ID: ' .. entry.id)
	row.xBtn:SetShown(entry.removable ~= false)

	if options.showCheckbox then
		row.checkMark:SetShown(entry.enabled)
		row.box:SetAlpha(entry.locked and 0.3 or 1)
		row.box:EnableMouse(not entry.locked)
		PaintRow(row, entry.enabled)
	else
		PaintRow(row, true)
	end

	row:SetBackdropColor(unpack(isDragged and Theme.bg.hover or Theme.bg.light))
	row:SetBackdropBorderColor(unpack(Theme.border.default))
	row:SetAlpha(isDragged and 0.2 or 1)
	if options.onBindRow then options.onBindRow(row, entry, index) end
	row:Show()
end

local function PutRow(row, y)
	row:ClearAllPoints()
	row:SetPoint('TOPLEFT', 0, y)
end

local function SlideRow(row)
	local progress = (GetTime() - row.slideStart) / 0.15
	if progress >= 1 then
		row:SetScript('OnUpdate', nil)
		PutRow(row, row.data.y)
	else
		PutRow(row, math.lerp(row.data.y, row.slideFrom, (1 - progress) * (1 - progress)))
	end
end

function List:PlaceRow(row, entry, index)
	local previous = entry.y
	entry.y = -(index - 1) * ROW.stride

	if not previous or previous == entry.y or self.dragged == index then
		row:SetScript('OnUpdate', nil)
		PutRow(row, entry.y)
	else
		row.slideFrom = previous
		row.slideStart = GetTime()
		row:SetScript('OnUpdate', SlideRow)
		PutRow(row, previous)
	end
end

function List:ShowRows()
	local entries = self.entries
	local viewHeight = self.options.height - 8
	local furthest = math.max(0, #entries * ROW.stride - viewHeight)
	local offset = math.min(self.scrollFrame:GetVerticalScroll(), furthest)
	local first = math.floor(offset / ROW.stride) + 1
	local last = math.min(#entries, math.ceil((offset + viewHeight) / ROW.stride))

	for index = first, last do
		local slot = index - first + 1
		local row = self.rows[slot] or self:Row()
		self.rows[slot] = row
		self:FillRow(row, entries[index], index)
		self:PlaceRow(row, entries[index], index)
	end
	for slot = last - first + 2, #self.rows do self.rows[slot]:Hide() end
end

function List:Refresh()
	self.child:SetHeight(math.max(self.options.height, #self.entries * ROW.stride))
	self:ShowRows()
end

function List:RefreshSoon()
	if self.refreshing then return end

	self.refreshing = true
	C_Timer.After(0, function()
		self.refreshing = false
		self:Refresh()
	end)
end

function List:Ghost()
	local ghost = Widget.New(UIParent, 'Frame', { bg = Theme.bg.hover, border = Theme.border.hover, size = { self.options.width - 14, ROW.height } }).frame
	ghost:SetFrameStrata(BUILib.GetPopupStrata())
	ghost:SetFrameLevel(BUILib.GetPopupLevel())
	ghost:SetAlpha(0.95)

	ghost.icon = CroppedIcon(ghost, 28)
	ghost.icon:SetPoint('LEFT', self.iconLeft, 0)
	ghost.name = Controls.Text(ghost, '', BUILib.FONT_SIZE, Theme.text.primary)
	ghost.name:SetPoint('LEFT', ghost.icon, 'RIGHT', 10, 0)
	return ghost
end

function List:StartDrag(row)
	self.dragged = row.index
	self.ghost = self.ghost or self:Ghost()
	self.ghost.icon:SetTexture(row.data.icon)
	self.ghost.name:SetText(row.data.name)
	self.ghost:Show()
	self:SetScript('OnUpdate', self.FollowDrag)
end

function List:FollowDrag()
	local scale = UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	self.ghost:ClearAllPoints()
	self.ghost:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', x / scale, y / scale)

	local target = math.floor((self.child:GetTop() - y / scale) / ROW.stride) + 1
	target = math.clamp(target, 1, #self.entries)
	if target == self.dragged then return end

	table.insert(self.entries, target, table.remove(self.entries, self.dragged))
	self.dragged = target
	self:ShowRows()
end

function List:StopDrag()
	self.dragged = nil
	self.ghost:Hide()
	self:SetScript('OnUpdate', nil)
	self:ShowRows()
	self.options.onReorder(self.entries)
end

function List:AddItem(icon, name, id, removable, enabled)
	local entry = { icon = icon, name = name, id = id, removable = removable, enabled = enabled }
	table.insert(self.entries, entry)
	self:RefreshSoon()

	local item = { data = entry }
	function item:SetLocked(locked)
		entry.locked = locked
	end
	return item
end

function List:RemoveItem(entry)
	-- a right-click menu can hold a row that's gone by now
	local index = tIndexOf(self.entries, entry)
	if index then
		table.remove(self.entries, index)
		self.options.onRemove(entry)
	end
	self:Refresh()
end

function List:ClearItems()
	wipe(self.entries)
	self:RefreshSoon()
end

function List:GetItems()
	return self.entries
end

function Controls.ItemList(parent, options)
	local width = options.width
	local height = options.height
	local top = options.onAdd and INPUT_HEIGHT + 4 or 0

	local list = Mixin(CreateFrame('Frame', nil, parent), List)
	list.options = options
	list.entries = {}
	list.rows = {}
	list.iconLeft = options.showCheckbox and 32 or 6
	list:SetSize(width, top + height + 12)

	if options.onAdd then list:AddInput() end

	local box = Widget.New(list, 'Frame', { bg = Theme.bg.dark, border = Theme.border.default, size = { width, height } }).frame
	box:SetPoint('TOPLEFT', 0, -top)
	box:EnableMouse(true)

	local scroll = Controls.ScrollFrame(box, width, height)
	scroll:SetPoint('TOPLEFT', 0, 0)
	list.child = scroll.child
	list.scrollFrame = scroll.scrollFrame
	list.child:EnableMouse(true)
	hooksecurefunc(list.scrollFrame, 'SetVerticalScroll', function() list:ShowRows() end)
	list:AcceptDrops(box)
	list:AcceptDrops(list.child)
	return Widget.Wrap(list)
end
