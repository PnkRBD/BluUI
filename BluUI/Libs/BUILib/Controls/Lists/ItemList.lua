local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Modals = BUILib.Modals
local Theme = BUILib.Theme
local Widget = BUILib.Widget
local FONT_SIZE = BUILib.FONT_SIZE

local LIST = { gap = 4, inputHeight = 26, rowHeight = 30, stride = 31, slideSeconds = 0.15 }
local PICKER = { cardWidth = 220, cardHeight = 180, gap = 20, padding = 35, icon = 48 }
local ICON_CROP = { 0.08, 0.92, 0.08, 0.92 }
local CARD_BORDER = { 0.4, 0.4, 0.4, 1 }
local REMOVABLE_COLOR = { 1, 0.6, 0.2 }
local QUESTION_MARK_ICON = 134400

local function CardText(parent, text, size)
	local fontString = parent:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(fontString, BUILib.GetFont(), size, '')
	fontString:SetWidth(PICKER.cardWidth - 20)
	fontString:SetText(text)
	fontString:SetJustifyH('CENTER')
	fontString:SetWordWrap(true)
	fontString:SetMaxLines(2)
	return fontString
end

local function PickerCard(parent, option, onClick)
	local card = Widget.New(parent, 'Button', nil, { bg = Theme.bg.card, border = CARD_BORDER, size = { PICKER.cardWidth, PICKER.cardHeight } }).frame
	card:SetClipsChildren(true)

	local content = CreateFrame('Frame', nil, card)
	content:SetPoint('LEFT', 8, 0)
	content:SetPoint('RIGHT', -8, 0)
	content:SetPoint('CENTER')

	local icon = Widget.Icon(content, option.icon, PICKER.icon, Widget.ICON_ZOOM, true)
	icon:SetPoint('TOP', 0, -4)

	local titleTop = PICKER.icon + 16
	local title = CardText(content, option.name, 14)
	title:SetPoint('TOP', 0, -titleTop)
	title:SetTextColor(1, 1, 1, 1)

	local descriptionTop = titleTop + math.ceil(title:GetStringHeight()) + 2
	local description = CardText(content, option.label .. ': ' .. option.id, 12)
	description:SetPoint('TOP', 0, -descriptionTop)
	description:SetTextColor(unpack(Theme.text.muted))

	content:SetHeight(Widget.EvenSize(descriptionTop + 4))

	card:SetScript('OnEnter', function() card:SetBackdropBorderColor(Theme.GetAccent()) end)
	card:SetScript('OnLeave', function() card:SetBackdropBorderColor(unpack(CARD_BORDER)) end)
	card:SetScript('OnClick', onClick)
	return card
end

local function PickerOptions(itemID, spellID)
	local options = {}

	local spellName = C_Spell.GetSpellName(spellID)
	if spellName then
		local spellIcon = C_Spell.GetSpellTexture(spellID) or QUESTION_MARK_ICON
		table.insert(options, { type = 'spell', id = spellID, name = spellName, icon = spellIcon, label = 'Spell ID' })
	end

	local itemName, _, _, _, _, _, _, _, _, itemIcon = C_Item.GetItemInfo(itemID)
	if not itemName then
		itemIcon = select(5, C_Item.GetItemInfoInstant(itemID))
		C_Item.RequestLoadItemDataByID(itemID)
	end
	table.insert(options, { type = 'item', id = itemID, name = itemName or ('Item ' .. itemID), icon = itemIcon or QUESTION_MARK_ICON, label = 'Item ID' })
	return options
end

local function ShowDragDropPicker(parent, itemID, spellID, onSelect, forceShow)
	local options = PickerOptions(itemID, spellID)
	if #options == 1 and not forceShow then return onSelect(options[1].type, options[1].id) end

	local width = #options * PICKER.cardWidth + (#options - 1) * PICKER.gap + PICKER.padding * 2
	local bounded = parent ~= nil
	local overlay, dialog, Close = Modals.CreateBase(width, 290, bounded, parent)
	if not bounded then
		overlay:SetFrameStrata('FULLSCREEN_DIALOG')
		overlay:SetFrameLevel(500)
		dialog:SetFrameLevel(510)
	end

	Modals.CreateTitle(dialog, 'Choose Type to Add')

	local cards = CreateFrame('Frame', nil, dialog)
	cards:SetSize(width - PICKER.padding * 2, PICKER.cardHeight)
	cards:SetPoint('CENTER', 0, 5)
	for index, option in ipairs(options) do
		local card = PickerCard(cards, option, function()
			Close()
			onSelect(option.type, option.id)
		end)
		card:SetPoint('TOPLEFT', (index - 1) * (PICKER.cardWidth + PICKER.gap), 0)
	end

	local cancel = Modals.CreateButton(dialog, 'Cancel', Modals.BTN_CANCEL, 100)
	cancel:SetPoint('BOTTOM', 0, 15)
	cancel:SetScript('OnClick', Close)

	overlay:SetScript('OnKeyDown', function(_, key)
		if key == 'ESCAPE' then Close() end
	end)
	overlay:Show()
end

Controls.ShowDragDropPicker = ShowDragDropPicker

function Controls.AttachAutocomplete(editBox, search, onSelect, anchor)
	local dropdown = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
	Widget.HairlineBackdrop(dropdown)
	dropdown:SetBackdropColor(0.12, 0.12, 0.12, 0.98)
	dropdown:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
	dropdown:Hide()
	dropdown:SetScript('OnShow', function() BUILib._popupCount = (BUILib._popupCount or 0) + 1 end)
	dropdown:SetScript('OnHide', function() BUILib._popupCount = math.max(0, (BUILib._popupCount or 0) - 1) end)

	local rows = {}
	for index = 1, 10 do
		local top = -2 - (index - 1) * 28
		local row = CreateFrame('Button', nil, dropdown)
		row:SetHeight(28)
		row:SetPoint('TOPLEFT', 2, top)
		row:SetPoint('TOPRIGHT', -2, top)

		local highlight = Widget.Create(row, 1, 1, 1, 0)
		highlight:SetAllPoints()

		row.icon = row:CreateTexture(nil, 'ARTWORK')
		row.icon:SetSize(22, 22)
		row.icon:SetPoint('LEFT', 6, 0)
		row.icon:SetTexCoord(unpack(ICON_CROP))

		row.label = row:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(row.label, BUILib.Font, 12, '')
		row.label:SetPoint('LEFT', row.icon, 'RIGHT', 8, 0)
		row.label:SetTextColor(1, 1, 1)

		row.idText = row:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(row.idText, BUILib.Font, 11, '')
		row.idText:SetPoint('RIGHT', -8, 0)
		row.idText:SetTextColor(0.5, 0.5, 0.5)

		row:SetScript('OnEnter', function() Widget.SetColor(highlight, 1, 1, 1, 0.1) end)
		row:SetScript('OnLeave', function() Widget.SetColor(highlight, 1, 1, 1, 0) end)
		row:SetScript('OnClick', function()
			dropdown:Hide()
			editBox:SetText('')
			editBox:ClearFocus()
			onSelect(row.item)
		end)
		row:Hide()
		rows[index] = row
	end

	local function ShowResults(results)
		local count = math.min(#results, 10)
		for index, row in ipairs(rows) do
			local item = results[index]
			row.item = item
			row:SetShown(index <= count)
			if index <= count then
				row.icon:SetTexture(item.icon or QUESTION_MARK_ICON)
				row.label:SetText(item.name or 'Unknown')
				row.idText:SetText(item.id or '')
			end
		end
		if count == 0 then return dropdown:Hide() end

		local host = anchor or editBox:GetParent()
		dropdown:SetFrameStrata(host:GetFrameStrata())
		dropdown:SetFrameLevel(host:GetFrameLevel() + 20)
		Widget.MatchScale(dropdown, host)
		dropdown:SetHeight(count * 28 + 4)
		dropdown:ClearAllPoints()
		dropdown:SetPoint('TOPLEFT', host, 'BOTTOMLEFT', 0, -2)
		dropdown:SetPoint('TOPRIGHT', host, 'BOTTOMRIGHT', 0, -2)
		dropdown:Show()
	end

	editBox:HookScript('OnTextChanged', function(_, userInput)
		if not userInput then return end

		local text = editBox:GetText()
		if #text < 2 then return dropdown:Hide() end
		ShowResults(search(text))
	end)
	editBox:HookScript('OnEscapePressed', function() dropdown:Hide() end)
	editBox:HookScript('OnEditFocusLost', function()
		C_Timer.After(0.15, function()
			if not dropdown:IsMouseOver() then dropdown:Hide() end
		end)
	end)
end

local function NewInputRow(parent, width, hint, onAdd, onDrop, search, onSearchSelect)
	local inputWidget = Widget.New(parent, 'Frame', nil, { bg = Theme.bg.input, border = Theme.border.input, size = { width, LIST.inputHeight } })
	local input = inputWidget.frame
	input:SetPoint('TOPLEFT', 0, 0)
	input:EnableMouse(true)
	input:SetScript('OnMouseDown', function(_, mouseButton)
		if mouseButton == 'LeftButton' then onDrop() end
	end)
	input:SetScript('OnReceiveDrag', onDrop)

	local SetHovered = inputWidget:SetupHoverBorder(nil, Theme.border.input)

	local editBox = CreateFrame('EditBox', nil, input)
	editBox:SetPoint('LEFT', 10, 0)
	editBox:SetPoint('RIGHT', -10, 0)
	editBox:SetHeight(20)
	editBox:SetAutoFocus(false)
	BUILib.WriteFont(editBox, BUILib.Font, FONT_SIZE, '')
	editBox:SetTextColor(unpack(Theme.text.primary))

	local placeholder = editBox:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(placeholder, BUILib.Font, FONT_SIZE, '')
	placeholder:SetPoint('LEFT')
	placeholder:SetText(hint)
	placeholder:SetTextColor(unpack(Theme.text.muted))

	local function Submit()
		local text = editBox:GetText()
		if text == '' then return end

		onAdd(text)
		editBox:SetText('')
		editBox:ClearFocus()
	end

	editBox:SetScript('OnEscapePressed', editBox.ClearFocus)
	editBox:SetScript('OnEnter', function() SetHovered(true) end)
	editBox:SetScript('OnLeave', function()
		if not editBox:HasFocus() then SetHovered(false) end
	end)
	editBox:SetScript('OnEditFocusGained', function() SetHovered(true) end)
	editBox:SetScript('OnEditFocusLost', function() SetHovered(false) end)
	editBox:SetScript('OnTextChanged', function() placeholder:SetShown(editBox:GetText() == '') end)
	editBox:SetScript('OnEnterPressed', Submit)
	editBox:SetScript('OnReceiveDrag', onDrop)
	editBox:SetScript('OnMouseDown', function(_, mouseButton)
		if mouseButton == 'LeftButton' and not onDrop() then editBox:SetFocus() end
	end)

	local add = Controls.Button(parent, 'Add', 50, Submit)
	add:SetHeight(LIST.inputHeight)
	add:SetPoint('LEFT', input, 'RIGHT', 4, 0)

	Controls.AttachAutocomplete(editBox, search, onSearchSelect)
end

local function ModalParentOf(frame)
	local ancestor = frame
	while ancestor do
		if ancestor:GetFrameStrata() == 'HIGH' then return ancestor end
		if ancestor._buiWindow or ancestor.Close then return ancestor end
		ancestor = ancestor:GetParent()
	end
	return frame
end

local function PaintRowState(row, enabled)
	row.icon:SetDesaturated(not enabled)
	row.icon:SetAlpha(enabled and 1 or 0.5)
	if enabled then
		row.name:SetTextColor(unpack(row.customColor or Theme.text.primary))
	else
		row.name:SetTextColor(unpack(Theme.text.disabled))
	end
end

local function ShowRowTooltip(entry, hideID)
	local id = entry.id
	GameTooltip_SetDefaultAnchor(GameTooltip, UIParent)
	if type(id) == 'number' then
		GameTooltip:SetSpellByID(id)
	else
		GameTooltip:SetText(entry.name or '')
	end
	if entry.tip then GameTooltip:AddLine(entry.tip, 1, 1, 1, true) end
	if id and not hideID then GameTooltip:AddLine('ID: ' .. tostring(id), 0.5, 0.5, 0.5) end
	GameTooltip:Show()
end

function Controls.ItemList(parent, options)
	local width = options.width
	local height = options.height
	local onAdd = options.onAdd
	local showCheckbox = options.showCheckbox
	local hideID = options.hideID
	local listTop = onAdd and (LIST.inputHeight + LIST.gap) or 0

	local container = CreateFrame('Frame', nil, parent)
	container:SetSize(width, listTop + height + 12)

	local function AddDroppedItem(itemID)
		if not options.noDragPicker then
			local _, itemSpellID = C_Item.GetItemSpell(itemID)
			if itemSpellID then
				return ShowDragDropPicker(ModalParentOf(parent), itemID, itemSpellID, function(kind, id)
					onAdd((kind == 'item' and 'item:' or 'spell:') .. id)
				end)
			end
		end
		onAdd('item:' .. itemID)
	end

	local function HandleDrop()
		if not onAdd then return false end

		local infoType, id, _, spellID = GetCursorInfo()
		if infoType == 'item' and id then
			ClearCursor()
			AddDroppedItem(id)
			return true
		end
		if infoType == 'spell' then
			ClearCursor()
			if spellID then onAdd('spell:' .. spellID) end
			return true
		end
		return false
	end

	local function DropOnLeftClick(_, mouseButton)
		if mouseButton == 'LeftButton' then HandleDrop() end
	end

	if onAdd then NewInputRow(container, width - 54, options.hint, onAdd, HandleDrop, options.searchFunc, options.onSearchSelect) end

	local listFrame = Widget.New(container, 'Frame', nil, { bg = Theme.bg.dark, border = Theme.border.default, size = { width, height } }).frame
	listFrame:SetPoint('TOPLEFT', 0, -listTop)
	listFrame:EnableMouse(true)
	listFrame:SetScript('OnMouseDown', DropOnLeftClick)
	listFrame:SetScript('OnReceiveDrag', HandleDrop)

	local scroll = Controls.ScrollFrame(listFrame, width, height)
	scroll:SetPoint('TOPLEFT', 0, 0)
	scroll.child:EnableMouse(true)
	scroll.child:SetScript('OnMouseDown', DropOnLeftClick)
	scroll.child:SetScript('OnReceiveDrag', HandleDrop)

	local data = {}
	local rowWidth = width - 14
	local iconLeft = showCheckbox and 32 or 6
	local draggedIndex
	local lastYByItem = setmetatable({}, { __mode = 'k' })
	local RenderVisible

	local ghost
	if options.orderable then
		ghost = Widget.New(UIParent, 'Frame', nil, { bg = Theme.bg.hover, border = Theme.border.hover, size = { rowWidth, LIST.rowHeight } }).frame
		ghost:SetFrameStrata(BUILib.GetPopupStrata())
		ghost:SetFrameLevel(BUILib.GetPopupLevel())
		ghost:SetAlpha(0.95)
		ghost:Hide()

		ghost.icon = ghost:CreateTexture(nil, 'ARTWORK')
		ghost.icon:SetSize(28, 28)
		ghost.icon:SetPoint('LEFT', iconLeft, 0)
		ghost.icon:SetTexCoord(unpack(ICON_CROP))

		ghost.label = ghost:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(ghost.label, BUILib.Font, FONT_SIZE, '')
		ghost.label:SetPoint('LEFT', ghost.icon, 'RIGHT', 10, 0)
		ghost.label:SetTextColor(unpack(Theme.text.primary))
	end

	local function FollowDrag()
		local scale = UIParent:GetEffectiveScale()
		local cursorX, cursorY = GetCursorPosition()
		cursorX = cursorX / scale
		cursorY = cursorY / scale
		ghost:ClearAllPoints()
		ghost:SetPoint('CENTER', UIParent, 'BOTTOMLEFT', cursorX, cursorY)

		local target = math.floor((scroll.child:GetTop() - cursorY) / LIST.stride) + 1
		target = math.max(1, math.min(#data, target))
		if target == draggedIndex then return end

		table.insert(data, target, table.remove(data, draggedIndex))
		draggedIndex = target
		RenderVisible()
	end

	local function AddCheckbox(row)
		local box = Widget.New(row, 'Button', nil, { bg = Theme.bg.input, border = Theme.border.input, size = { 18, 18 } }).frame
		box:SetPoint('LEFT', 6, 0)

		row.checkMark = Widget.Create(box, Theme.GetAccent())
		row.checkMark:SetSize(12, 12)
		row.checkMark:SetPoint('CENTER')

		box:SetScript('OnClick', function()
			row.enabled = not row.enabled
			row.data.enabled = row.enabled
			row.checkMark:SetShown(row.enabled)
			PaintRowState(row, row.enabled)
			options.onCheckboxChange(row.data.id, row.enabled, row)
		end)
		box:SetScript('OnEnter', function()
			local red, green, blue = Theme.GetAccent()
			box:SetBackdropBorderColor(red, green, blue, 1)
		end)
		box:SetScript('OnLeave', function() box:SetBackdropBorderColor(unpack(Theme.border.input)) end)

		function row:SetLocked(locked)
			box:SetAlpha(locked and 0.3 or 1)
			box:EnableMouse(not locked)
		end
	end

	local function NewRow()
		local row = Widget.New(scroll.child, 'Frame', nil, { bg = Theme.bg.light, border = Theme.border.default, size = { rowWidth, LIST.rowHeight } }).frame
		row:EnableMouse(true)
		if showCheckbox then AddCheckbox(row) end

		local iconFrame = Widget.New(row, 'Frame', nil, { bg = Theme.bg.dark, border = Theme.border.default, size = { 26, 26 } }).frame
		iconFrame:SetPoint('LEFT', iconLeft, 0)
		row.icon = iconFrame:CreateTexture(nil, 'ARTWORK')
		row.icon:SetSize(24, 24)
		row.icon:SetPoint('CENTER')
		row.icon:SetTexture(QUESTION_MARK_ICON)
		row.icon:SetTexCoord(unpack(ICON_CROP))

		if options.onIconClick then
			iconFrame:EnableMouse(true)
			iconFrame:SetScript('OnMouseDown', function(_, mouseButton)
				if mouseButton == 'LeftButton' then options.onIconClick(row.data.id, row) end
			end)
			iconFrame:SetScript('OnEnter', function() iconFrame:SetBackdropBorderColor(unpack(Theme.border.hover)) end)
			iconFrame:SetScript('OnLeave', function() iconFrame:SetBackdropBorderColor(unpack(Theme.border.default)) end)
		end

		row.name = row:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(row.name, BUILib.Font, FONT_SIZE, '')
		row.name:SetPoint('LEFT', iconFrame, 'RIGHT', 8, 0)
		row.name:SetPoint('RIGHT', row, 'RIGHT', hideID and -32 or -90, 0)
		row.name:SetJustifyH('LEFT')
		row.name:SetTextColor(unpack(Theme.text.primary))

		row.id = row:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(row.id, BUILib.Font, 10, '')
		row.id:SetPoint('RIGHT', -28, 0)
		row.id:SetTextColor(unpack(Theme.text.muted))

		if options.onRowRightClick then
			row:SetScript('OnMouseUp', function(_, mouseButton)
				if mouseButton == 'RightButton' then options.onRowRightClick(row.data.id, row) end
			end)
		end

		row:SetScript('OnEnter', function()
			row:SetBackdropColor(unpack(Theme.bg.hover))
			row:SetBackdropBorderColor(unpack(Theme.border.hover))
			ShowRowTooltip(row.data, hideID)
		end)
		row:SetScript('OnLeave', function()
			if draggedIndex ~= row.dataIndex then
				row:SetBackdropColor(unpack(Theme.bg.light))
				row:SetBackdropBorderColor(unpack(Theme.border.default))
			end
			GameTooltip:Hide()
		end)

		if options.orderable then
			row:RegisterForDrag('LeftButton')
			row:SetScript('OnDragStart', function()
				draggedIndex = row.dataIndex
				ghost.icon:SetTexture(row.icon:GetTexture())
				ghost.label:SetText(row.name:GetText())
				ghost:Show()
				listFrame:SetScript('OnUpdate', FollowDrag)
			end)
			row:SetScript('OnDragStop', function()
				draggedIndex = nil
				ghost:Hide()
				listFrame:SetScript('OnUpdate', nil)
				RenderVisible()
				options.onReorder(data)
			end)
		end

		row.xBtn = Controls.Icon(row, { preset = 'close', size = 24, onClick = function() container:RemoveItem(row.data) end })
		row.xBtn:SetPoint('RIGHT', -4, 0)

		row:Hide()
		return row
	end

	local pool = {}
	local poolSize = math.ceil(height / LIST.stride) + 4
	for index = 1, poolSize do pool[index] = NewRow() end

	local function Bind(row, entry, index)
		local dragged = draggedIndex == index
		row.dataIndex = index
		row.data = entry
		row.icon:SetTexture(entry.icon or QUESTION_MARK_ICON)
		row.name:SetText(entry.name)
		row.id:SetShown(not hideID)
		if not hideID then row.id:SetText('ID: ' .. entry.id) end
		row.xBtn:SetShown(entry.removable ~= false)
		row.customColor = entry.removable == true and REMOVABLE_COLOR or nil

		if showCheckbox then
			row.enabled = entry.enabled
			row.checkMark:SetShown(entry.enabled)
			PaintRowState(row, entry.enabled)
			row:SetLocked(entry.locked)
		else
			PaintRowState(row, true)
		end

		row:SetBackdropColor(unpack(dragged and Theme.bg.hover or Theme.bg.light))
		row:SetBackdropBorderColor(unpack(Theme.border.default))
		if options.onBindRow then options.onBindRow(row, entry, index) end
		row:SetAlpha(dragged and 0.2 or 1)
		row:Show()
	end

	local function PlaceRow(row, entry, index)
		local targetY = -(index - 1) * LIST.stride
		local previousY = lastYByItem[entry]
		lastYByItem[entry] = targetY
		row:SetScript('OnUpdate', nil)
		row:ClearAllPoints()

		local isDragged = draggedIndex and data[draggedIndex] == entry
		if not previousY or previousY == targetY or isDragged then
			row:SetPoint('TOPLEFT', scroll.child, 'TOPLEFT', 0, targetY)
			return
		end

		local slideOffset = previousY - targetY
		local startTime = GetTime()
		row:SetPoint('TOPLEFT', scroll.child, 'TOPLEFT', 0, targetY + slideOffset)
		row:SetScript('OnUpdate', function()
			local progress = (GetTime() - startTime) / LIST.slideSeconds
			row:ClearAllPoints()
			if progress >= 1 then
				row:SetScript('OnUpdate', nil)
				row:SetPoint('TOPLEFT', scroll.child, 'TOPLEFT', 0, targetY)
				return
			end

			local eased = 1 - (1 - progress) * (1 - progress)
			row:SetPoint('TOPLEFT', scroll.child, 'TOPLEFT', 0, targetY + slideOffset * (1 - eased))
		end)
	end

	function RenderVisible()
		local viewHeight = height - 8
		local maxScroll = math.max(0, #data * LIST.stride - viewHeight)
		local scrollOffset = math.min(scroll.scrollFrame:GetVerticalScroll(), maxScroll)
		local first = math.max(1, math.floor(scrollOffset / LIST.stride) + 1)
		local last = math.min(#data, math.ceil((scrollOffset + viewHeight) / LIST.stride))

		local used = 0
		for index = first, last do
			used = used + 1
			if used <= poolSize then
				Bind(pool[used], data[index], index)
				PlaceRow(pool[used], data[index], index)
			end
		end
		for index = used + 1, poolSize do pool[index]:Hide() end
	end

	local function UpdateLayout()
		scroll:SetChildHeight(math.max(height, #data * LIST.stride))
		RenderVisible()
	end

	local layoutPending = false
	local function RequestLayout()
		if layoutPending then return end

		layoutPending = true
		C_Timer.After(0, function()
			layoutPending = false
			UpdateLayout()
		end)
	end

	hooksecurefunc(scroll.scrollFrame, 'SetVerticalScroll', RenderVisible)

	function container:AddItem(icon, name, id, removable, enabled)
		local entry = { icon = icon, name = name, id = id, removable = removable, enabled = enabled }
		table.insert(data, entry)
		RequestLayout()

		local item = { data = entry }
		function item:SetLocked(locked)
			entry.locked = locked
		end
		return item
	end

	function container:RemoveItem(entry)
		for index, existing in ipairs(data) do
			if existing == entry then
				table.remove(data, index)
				options.onRemove(entry)
				break
			end
		end
		UpdateLayout()
	end

	function container:ClearItems()
		wipe(data)
		RequestLayout()
	end

	function container:GetItems() return data end

	return Widget.Wrap(container)
end
