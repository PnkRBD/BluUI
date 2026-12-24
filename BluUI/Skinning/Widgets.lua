local _, BUI = ...

local Pixel = BUI.Pixel
local Painter = BUI.Painter
local Skin = BUI.Skinning
local BUILib = BluUI.BUILibClient
local Controls = BUILib.Controls
local Motion = BUILib.Motion

local PALETTE = Skin.PALETTE

local SCROLL_BAR_WIDTH = 6
local THUMB_IDLE = { 0.35, 0.35, 0.35, 0.8 }
local THUMB_HOVER = { 0.5, 0.5, 0.5, 0.9 }

local function Label(parent, size, role)
	local label = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(label, size, BUILib.Font, '')
	Painter.Text(label, role)
	return label
end

local function PaintBackdrop(frame, fill)
	Painter.Custom(frame, function(target) Skin.ApplyBackdrop(target, fill, PALETTE.edge) end)
end
Skin.PaintBackdrop = PaintBackdrop

local function HoverBorder(frame)
	frame:SetBackdropBorderColor(unpack(Skin.HoverColor()))
end

local function RestBorder(frame)
	frame:SetBackdropBorderColor(unpack(PALETTE.edge))
end

function Skin.SmallButton(parent, width, height, text)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(Pixel.Scale(width), Pixel.Scale(height))
	PaintBackdrop(button, PALETTE.panel)
	button.label = Label(button, 11, 'skinText')
	button.label:SetPoint('CENTER')
	button.label:SetText(text)
	button:HookScript('OnEnter', HoverBorder)
	button:HookScript('OnLeave', RestBorder)
	return button
end

local function BlockInset()
	return Pixel.PixelSize(1) + Pixel.Scale(2)
end

local function PaintLabel(button)
	local role = button.on and 'skinBackground' or button:IsMouseOver() and 'skinTitle' or 'skinLabel'
	Painter.Text(button.label, role)
end

function Skin.PaintToggle(button)
	button.block:SetShown(button.on)
	PaintLabel(button)
end

function Skin.ToggleButton(parent, width, height, text)
	local button = Skin.SmallButton(parent, width, height, text)
	local inset = BlockInset()
	Pixel.KeepPlain(button.label)
	button.block = Painter.Fill(button:CreateTexture(nil, 'BACKGROUND', nil, 1), 'skinTitle')
	button.block:SetPoint('TOPLEFT', inset, -inset)
	button.block:SetPoint('BOTTOMRIGHT', -inset, inset)
	button:HookScript('OnEnter', Skin.PaintToggle)
	button:HookScript('OnLeave', Skin.PaintToggle)
	Skin.PaintToggle(button)
	return button
end

local function Segment(holder, text)
	local segment = CreateFrame('Button', nil, holder)
	segment:SetFrameLevel(holder:GetFrameLevel() + 2)
	segment.label = Label(segment, 11, 'skinLabel')
	Pixel.KeepPlain(segment.label)
	segment.label:SetPoint('CENTER')
	segment.label:SetText(text)
	segment:SetScript('OnEnter', PaintLabel)
	segment:SetScript('OnLeave', PaintLabel)
	PaintLabel(segment)
	return segment
end

local function SlidingBlock(holder, width, height)
	local inset = BlockInset()
	local block = CreateFrame('Frame', nil, holder)
	block:SetFrameLevel(holder:GetFrameLevel() + 1)
	block:SetSize(width - inset * 2, height - inset * 2)
	block:SetPoint('TOPLEFT', inset, -inset)
	block:Hide()
	Painter.Fill(block:CreateTexture(nil, 'ARTWORK'), 'skinTitle'):SetAllPoints()
	return block
end

function Skin.Segments(parent, width, height, labels, onPick)
	width, height = Pixel.Scale(width), Pixel.Scale(height)
	local holder = CreateFrame('Frame', nil, parent)
	holder:SetSize(width, height)
	PaintBackdrop(holder, PALETTE.panel)
	holder.segments = {}

	local segmentWidth = width / #labels
	local block = SlidingBlock(holder, segmentWidth, height)
	local picked

	-- the label under the block goes dark while it slides past
	local function PaintLabels()
		local _, _, _, blockLeft = block:GetPoint(1)
		local covered = math.round(blockLeft / segmentWidth) + 1
		for index, segment in ipairs(holder.segments) do
			segment.on = index == covered
			PaintLabel(segment)
		end
	end
	local slide = { easing = Motion.Ease.outCubic, onUpdate = PaintLabels, onComplete = PaintLabels }

	function holder.Select(index)
		if index == picked then return end
		local duration = picked and holder:IsVisible() and 0.18 or 0
		picked = index
		block:Show()
		Motion.To(block, 'x', (index - 1) * segmentWidth + BlockInset(), duration, slide)
	end

	for index, text in ipairs(labels) do
		local segment = Segment(holder, text)
		segment:SetPoint('TOPLEFT', (index - 1) * segmentWidth, 0)
		segment:SetSize(segmentWidth, height)
		segment:SetScript('OnClick', function()
			holder.Select(index)
			onPick(index)
		end)
		holder.segments[index] = segment
	end
	return holder
end

local function ScrollTrack(parent, padding)
	local track = CreateFrame('Frame', nil, parent)
	track:SetWidth(Pixel.Scale(SCROLL_BAR_WIDTH))
	track:SetPoint('TOPRIGHT', Pixel.Scale(-2), Pixel.Scale(-padding))
	track:SetPoint('BOTTOMRIGHT', Pixel.Scale(-2), Pixel.Scale(padding))
	track:EnableMouse(true)
	local fill = track:CreateTexture(nil, 'BACKGROUND')
	fill:SetAllPoints()
	fill:SetColorTexture(0.08, 0.08, 0.08, 0.5)
	return track
end

local function ScrollThumb(track)
	local thumb = CreateFrame('Frame', nil, track)
	thumb:SetSize(Pixel.Scale(SCROLL_BAR_WIDTH), Pixel.Scale(40))
	thumb:SetPoint('TOP')
	thumb:EnableMouse(true)
	thumb:RegisterForDrag('LeftButton')
	local fill = thumb:CreateTexture(nil, 'OVERLAY')
	fill:SetAllPoints()
	fill:SetColorTexture(unpack(THUMB_IDLE))
	thumb:SetScript('OnEnter', function() fill:SetColorTexture(unpack(THUMB_HOVER)) end)
	thumb:SetScript('OnLeave', function() fill:SetColorTexture(unpack(THUMB_IDLE)) end)
	return thumb
end

-- how far down the track the mouse is, 0 to 1
local function CursorOnTrack(track, thumb)
	local thumbHeight = thumb:GetHeight()
	local room = track:GetHeight() - thumbHeight
	if room <= 0 then return 0 end
	local _, cursorY = GetCursorPosition()
	local fromBottom = cursorY / track:GetEffectiveScale() - track:GetBottom() - thumbHeight / 2
	return math.clamp(1 - fromBottom / room, 0, 1)
end

function Skin.CreateScrollArea(parent, rowHeight, padding)
	local scroll = CreateFrame('ScrollFrame', nil, parent)
	scroll:SetPoint('TOPLEFT', Pixel.Scale(padding), Pixel.Scale(-padding))
	scroll:SetPoint('BOTTOMRIGHT', Pixel.Scale(-padding), Pixel.Scale(padding))

	local child = CreateFrame('Frame', nil, scroll)
	local contentHeight = Pixel.PixelSize(1)
	child:SetHeight(contentHeight)
	scroll:SetScrollChild(child)

	local track = ScrollTrack(parent, padding)
	local thumb = ScrollThumb(track)

	local function MaxScroll()
		return math.max(0, contentHeight - scroll:GetHeight())
	end

	local function ScrollToCursor()
		scroll:SetVerticalScroll(math.round(CursorOnTrack(track, thumb) * MaxScroll()))
	end

	local function FitContent(width)
		local maxScroll, height = MaxScroll(), scroll:GetHeight()
		track:SetShown(maxScroll > 0)
		if maxScroll > 0 then
			width = width - Pixel.Scale(20)
			thumb:SetHeight(math.max(20, track:GetHeight() * (height / (height + maxScroll))))
		end
		if width > 0 then child:SetWidth(width) end
	end

	-- the list just sets how tall it got, the rest follows from that
	hooksecurefunc(child, 'SetHeight', function(_, height)
		contentHeight = height
		FitContent(scroll:GetWidth())
		if scroll:GetVerticalScroll() > MaxScroll() then scroll:SetVerticalScroll(MaxScroll()) end
	end)

	thumb:SetScript('OnDragStart', function() thumb:SetScript('OnUpdate', ScrollToCursor) end)
	thumb:SetScript('OnDragStop', function() thumb:SetScript('OnUpdate', nil) end)
	track:SetScript('OnMouseDown', function(_, button)
		if button == 'LeftButton' then ScrollToCursor() end
	end)

	scroll:EnableMouseWheel(true)
	scroll:SetScript('OnMouseWheel', function(_, delta)
		scroll:SetVerticalScroll(math.clamp(scroll:GetVerticalScroll() - delta * rowHeight * 2, 0, MaxScroll()))
	end)
	scroll:SetScript('OnSizeChanged', function(_, width) FitContent(width) end)
	scroll:SetScript('OnVerticalScroll', function(_, offset)
		local maxScroll = MaxScroll()
		if maxScroll <= 0 then return end
		thumb:ClearAllPoints()
		thumb:SetPoint('TOP', track, 'TOP', 0, -(offset / maxScroll) * (track:GetHeight() - thumb:GetHeight()))
	end)
	return scroll, child
end

function Skin.CreateSearchBox(parent, width, onSearch)
	local box = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	box:SetSize(Pixel.Scale(width), Pixel.Scale(24))
	PaintBackdrop(box, PALETTE.panel)

	local hint = Label(box, 11, 'skinLabel')
	hint:SetPoint('LEFT', Pixel.Scale(8), 0)
	hint:SetText('Search...')

	local editBox = CreateFrame('EditBox', nil, box)
	editBox:SetAllPoints()
	editBox:SetTextInsets(8, 8, 0, 0)
	Pixel.ApplyFont(editBox, 11, BUILib.Font, '')
	Painter.Text(editBox, 'skinText')
	editBox:SetAutoFocus(false)
	editBox:SetScript('OnTextChanged', function(_, userInput)
		if not userInput then return end
		local text = editBox:GetText():lower()
		hint:SetShown(text == '')
		onSearch(text)
	end)
	editBox:SetScript('OnEscapePressed', function()
		editBox:SetText('')
		editBox:ClearFocus()
		hint:Show()
		onSearch('')
	end)
	editBox:SetScript('OnEnterPressed', editBox.ClearFocus)

	box:SetScript('OnEnter', HoverBorder)
	box:SetScript('OnLeave', function()
		if not editBox:HasFocus() then RestBorder(box) end
	end)
	editBox:SetScript('OnEditFocusGained', function() HoverBorder(box) end)
	editBox:SetScript('OnEditFocusLost', function() RestBorder(box) end)

	box.editBox, box.hint = editBox, hint
	return box
end

function Skin.CreateTitleBar(frame, title, height, onClose)
	local bar = CreateFrame('Frame', nil, frame)
	bar:SetPoint('TOPLEFT', Pixel.Scale(1), Pixel.Scale(-1))
	bar:SetPoint('TOPRIGHT', Pixel.Scale(-1), Pixel.Scale(-1))
	bar:SetHeight(Pixel.Scale(height))

	frame.titleText = bar:CreateFontString(nil, 'OVERLAY')
	Skin.TipFont(frame.titleText, 'title', 14 / 12)
	frame.titleText:SetPoint('LEFT', Pixel.Scale(12), 0)
	frame.titleText:SetText(title)

	bar.closeBtn = Controls.Icon(frame, { preset = 'close', size = 20, onClick = onClose })
	bar.closeBtn:SetPoint('RIGHT', bar, 'RIGHT', Pixel.Scale(-8), 0)
	bar.closeBtn:SetFrameLevel(frame:GetFrameLevel() + 10)
	return bar
end

-- what the settings window calls a window, just enough of one for its menus and rows
local MENU_WINDOW = {}

function MENU_WINDOW:Color(role)
	if role == 'defaultBackground' then return BUI.Premade.Look.DefaultBackground() end
	return BUI.ThemeColor(role)
end

function MENU_WINDOW:FontPath(fontRole)
	return BUI.ThemeFontPath(fontRole)
end

function Skin.ContextMenu(items, menu)
	menu.window = MENU_WINDOW
	menu.surface = menu.surface or 'skinBackground'
	Controls.ContextMenu(items, menu)
end

local KIT_ROLES = { page = 'skinBackground', edge = 'skinBorder', rule = 'skinBorder', text = 'skinText', muted = 'skinLabel', faint = 'skinLabel' }
local kitBinds = setmetatable({}, { __mode = 'k' })
local KitWindow = setmetatable({ frame = UIParent }, { __index = function(_, key) return key == 'font' and BUILib.Font or nil end })

function KitWindow:Paint(region, role)
	if type(role) == 'function' then return Painter.Custom(region, role) end
	local Brush = region.SetTextColor and Painter.Text or Painter.Tint
	return Brush(region, KIT_ROLES[role] or role)
end

function KitWindow:Bind(region, update)
	kitBinds[region] = update
	update(region)
	return region
end

function KitWindow:Repaint()
	for region, update in pairs(kitBinds) do update(region) end
end

function KitWindow:Fill(parent, role, layer, subLayer)
	local texture = parent:CreateTexture(nil, layer or 'BACKGROUND', nil, subLayer or 0)
	texture:SetTexture(BUILib.Widget.WHITE)
	return Painter.Tint(texture, KIT_ROLES[role] or role)
end

function KitWindow:Text(parent, text, size, role)
	local label = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(label, size, BUILib.Font, '')
	label:SetText(text)
	return self:Paint(label, role)
end

function KitWindow:SetFontRole(region, fontRole)
	local _, size, flags = region:GetFont()
	BUI.SetFont(region, BUI.ThemeFontPath(fontRole), size, flags)
	return region
end

Skin.KitWindow = KitWindow
Skin.Kit = BUILib.Layout.TableKit(KitWindow)

local function Window(title, onClose, level)
	local frame = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
	PaintBackdrop(frame, PALETTE.panel)
	frame:SetFrameLevel(level)
	frame:Hide()
	frame.titleBar = Skin.CreateTitleBar(frame, title, 36, onClose)
	return frame
end

function Skin.CreatePanelWindow(title, onClose)
	return Window(title, onClose, 50)
end

function Skin.CreateWindow(spec)
	local frame = Window(spec.title, spec.onClose, 100)
	frame:SetSize(Pixel.Scale(spec.width), Pixel.Scale(spec.height))
	Skin.MakeDraggable(frame, spec.dbKey, 'CENTER', spec.x, 0, spec.follow)
	frame:SetFrameStrata('DIALOG')

	local content = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
	PaintBackdrop(content, PALETTE.panel)
	content:SetPoint('TOPLEFT', Pixel.Scale(12), Pixel.Scale(-spec.contentTop))
	content:SetPoint('BOTTOMRIGHT', Pixel.Scale(-12), Pixel.Scale(spec.contentBottom))
	frame.content = content
	return frame
end

function Skin.CreateListArea(frame, top, rowHeight)
	local area = CreateFrame('Frame', nil, frame)
	area:SetPoint('TOPLEFT', Pixel.Scale(8), Pixel.Scale(-top))
	area:SetPoint('BOTTOMRIGHT', Pixel.Scale(-8), Pixel.Scale(12))
	return area, Skin.CreateScrollArea(area, rowHeight, 4)
end

function Skin.CreateEmptyText(parent, area)
	local label = Label(parent, 11, 'skinLabel')
	label:SetPoint('CENTER', area)
	label:Hide()
	return label
end

local function SetHeaderTitle(header, title)
	header.text:SetText(title:upper())
end

function Skin.CreateListHeader(parent, height)
	local header = CreateFrame('Frame', nil, parent)
	header:SetHeight(Pixel.Scale(height))
	header.text = Label(header, 10, 'skinLabel')
	header.text:SetPoint('LEFT')
	header.SetTitle = SetHeaderTitle

	local line = Painter.Fill(header:CreateTexture(nil, 'BACKGROUND'), 'skinBorder')
	line:SetHeight(Pixel.PixelSize(1))
	line:SetPoint('LEFT', header.text, 'RIGHT', Pixel.Scale(8), 0)
	line:SetPoint('RIGHT')
	return header
end

function Skin.CreateListRow(parent, height, iconSize)
	local row = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	row:SetHeight(Pixel.Scale(height))
	PaintBackdrop(row, PALETTE.card)

	row.iconBorder = CreateFrame('Frame', nil, row, 'BackdropTemplate')
	row.iconBorder:SetSize(Pixel.Scale(iconSize + 2), Pixel.Scale(iconSize + 2))
	row.iconBorder:SetPoint('LEFT', Pixel.Scale(4), 0)
	Skin.PaintPanelBackdrop(row.iconBorder)

	row.icon = row.iconBorder:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(Pixel.Scale(iconSize), Pixel.Scale(iconSize))
	row.icon:SetPoint('CENTER')
	Skin.CropIcon(row.icon)

	row.nameText = row:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(row.nameText, 12, BUILib.Font, '')
	row.nameText:SetPoint('LEFT', row.iconBorder, 'RIGHT', Pixel.Scale(8), Pixel.Scale(6))
	row.nameText:SetJustifyH('LEFT')
	row.nameText:SetWordWrap(false)

	row.priceText = Label(row, 10, 'skinLabel')
	row.priceText:SetPoint('LEFT', row.iconBorder, 'RIGHT', Pixel.Scale(8), Pixel.Scale(-8))

	row:SetScript('OnEnter', HoverBorder)
	row:SetScript('OnLeave', function()
		RestBorder(row)
		GameTooltip:Hide()
	end)
	return row
end

local MENU_ROW = 22

local function MenuRow(menu, index, text, onClick)
	local row = CreateFrame('Button', nil, menu)
	row:SetHeight(Pixel.Scale(MENU_ROW))
	row:SetPoint('TOPLEFT', Pixel.Scale(2), Pixel.Scale(-(index - 1) * MENU_ROW - 2))
	row:SetPoint('RIGHT', menu, 'RIGHT', Pixel.Scale(-2), 0)
	row:SetScript('OnClick', onClick)

	local label = Label(row, 11, 'skinText')
	label:SetPoint('LEFT', Pixel.Scale(8), 0)
	label:SetJustifyH('LEFT')
	label:SetText(text)

	local highlight = row:CreateTexture(nil, 'HIGHLIGHT')
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.06)
end

-- shuts by itself once the mouse has been gone for a moment
local function CloseWhenLeft(menu, dropdown, Close)
	local gone = 0
	local function Watch(_, elapsed)
		gone = gone + elapsed
		if dropdown:IsMouseOver() or menu:IsMouseOver() then gone = 0 end
		if gone <= 0.3 then return end
		Close()
		RestBorder(dropdown)
	end
	menu:SetScript('OnShow', function()
		gone = 0
		menu:SetScript('OnUpdate', Watch)
	end)
	menu:SetScript('OnHide', function() menu:SetScript('OnUpdate', nil) end)
end

function Skin.CreateDropdown(parent, items, onSelect, width)
	width = Pixel.Scale(width or 148)
	local dropdown = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	dropdown:SetSize(width, Pixel.Scale(24))
	PaintBackdrop(dropdown, PALETTE.panel)
	local arrow = Skin.TipArrow(dropdown)

	local label = Label(dropdown, 11, 'skinText')
	label:SetPoint('LEFT', Pixel.Scale(8), 0)
	label:SetPoint('RIGHT', Pixel.Scale(-16), 0)
	label:SetJustifyH('LEFT')
	label:SetText(items[1] and items[1].label or '')
	dropdown.label = label

	local menu = CreateFrame('Frame', nil, dropdown, 'BackdropTemplate')
	menu:SetFrameStrata('FULLSCREEN_DIALOG')
	menu:SetFixedFrameStrata(true)
	menu:SetPoint('TOPLEFT', dropdown, 'BOTTOMLEFT', 0, Pixel.Scale(-2))
	menu:SetSize(width, Pixel.Scale(#items * MENU_ROW + 4))
	PaintBackdrop(menu, PALETTE.menu)
	menu:Hide()

	local function ShowMenu(shown)
		menu:SetShown(shown)
		arrow:SetRotation(shown and math.pi or 0)
	end
	CloseWhenLeft(menu, dropdown, function() ShowMenu(false) end)

	for index, item in ipairs(items) do
		MenuRow(menu, index, item.label, function()
			label:SetText(item.label)
			ShowMenu(false)
			onSelect(item)
		end)
	end

	dropdown:EnableMouse(true)
	dropdown:SetScript('OnMouseDown', function() ShowMenu(not menu:IsShown()) end)
	dropdown:SetScript('OnEnter', HoverBorder)
	dropdown:SetScript('OnLeave', function()
		if not menu:IsShown() then RestBorder(dropdown) end
	end)
	return dropdown
end

local SLIDE = { easing = Motion.Ease.outCubic }

local function CursorInList(list)
	local _, cursorY = GetCursorPosition()
	return cursorY / list:GetEffectiveScale() - list:GetTop()
end

local function PlaceItems(list, duration, dragged)
	for index, key in ipairs(list.order) do
		local item = list.items[key]
		if item ~= dragged then Motion.To(item, 'y', -(index - 1) * list.step, duration, SLIDE) end
	end
end

local function FollowDrag(item)
	local list = item.list
	local last = #list.order - 1
	local y = math.clamp(CursorInList(list) - list.grab, -last * list.step, 0)
	Motion.To(item, 'y', y, 0)

	local target = math.clamp(math.round(-y / list.step), 0, last) + 1
	local index = tIndexOf(list.order, item.key)
	if target == index then return end
	table.remove(list.order, index)
	table.insert(list.order, target, item.key)
	PlaceItems(list, 0.16, item)
	list.onChange(list.order)
end

local function StartItemDrag(item)
	local list = item.list
	local _, _, _, _, y = item:GetPoint(1)
	list.dragging = item
	list.grab = CursorInList(list) - y
	item:SetFrameLevel(list:GetFrameLevel() + 3)
	HoverBorder(item)
	item:SetScript('OnUpdate', FollowDrag)
end

local function StopItemDrag(item)
	local list = item.list
	item:SetScript('OnUpdate', nil)
	list.dragging = nil
	item:SetFrameLevel(list:GetFrameLevel() + 1)
	if not item:IsMouseOver() then RestBorder(item) end
	Motion.To(item, 'y', -(tIndexOf(list.order, item.key) - 1) * list.step, 0.24, SLIDE)
end

local function OnItemLeave(item)
	if item.list.dragging ~= item then RestBorder(item) end
end

local function OrderItem(list, entry, width, height)
	local item = CreateFrame('Button', nil, list)
	item.key, item.list = entry.key, list
	item:SetSize(width, height)
	item:SetPoint('TOPLEFT', list, 'TOPLEFT', 0, 0)
	item:SetFrameLevel(list:GetFrameLevel() + 1)
	PaintBackdrop(item, PALETTE.card)

	local grip = item:CreateTexture(nil, 'OVERLAY')
	BUILib.Widget.SetGlyph(grip, BUILib.GetLibMedia('grabber'))
	grip:SetSize(Pixel.Scale(14), Pixel.Scale(14))
	grip:SetPoint('LEFT', Pixel.Scale(8), 0)
	Painter.Tint(grip, 'skinLabel')

	local label = Label(item, 11, 'skinText')
	label:SetPoint('LEFT', grip, 'RIGHT', Pixel.Scale(8), 0)
	label:SetPoint('RIGHT', Pixel.Scale(-8), 0)
	label:SetJustifyH('LEFT')
	label:SetWordWrap(false)
	label:SetText(entry.label)

	item:RegisterForDrag('LeftButton')
	item:SetScript('OnDragStart', StartItemDrag)
	item:SetScript('OnDragStop', StopItemDrag)
	item:SetScript('OnEnter', HoverBorder)
	item:SetScript('OnLeave', OnItemLeave)
	return item
end

local function SetListOrder(list, order)
	if list.dragging then return end
	list.order = order
	PlaceItems(list, 0)
end

function Skin.CreateOrderList(parent, spec)
	local width, height, gap = Pixel.Scale(spec.width), Pixel.Scale(spec.rowHeight), Pixel.Scale(spec.gap)
	local list = CreateFrame('Frame', nil, parent)
	list.step = height + gap
	list:SetSize(width, #spec.items * list.step - gap)
	list.onChange, list.items = spec.onChange, {}
	for _, entry in ipairs(spec.items) do list.items[entry.key] = OrderItem(list, entry, width, height) end
	list.SetOrder = SetListOrder
	list:SetOrder(spec.order)
	return list
end
