local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local PADDING = 6
local ROW = { height = 28, compact = 22, inset = 10, icon = 14, iconColumn = 22 }
local TITLE = { height = 24, gap = 1 }
local LINE = { height = 11, inset = PADDING + 8 }
local MARK = { check = 12, remove = 10, gap = 8 }
local TRACK = { width = 4, inset = 4 }
local WHITE = { 1, 1, 1, 1 }
local CLEAR = { 0, 0, 0, 0 }

-- one menu for everybody
local menu, look
local rows = { used = 0 }
local titles = { used = 0 }
local lines = { used = 0 }

local function RoundedLook()
	return {
		square = false,
		fill = Theme.bg.dark,
		edge = Theme.border.light,
		line = Theme.border.light,
		hover = Theme.bg.hover,
		selected = { 1, 1, 1, 0.12 },
		text = Theme.text.primary,
		muted = Theme.text.muted,
		disabled = Theme.text.disabled,
		thumb = Theme.scrollbar.thumb,
		check = 'Interface\\RaidFrame\\ReadyCheck-Ready',
		checkColor = WHITE,
		font = BUILib.Font,
	}
end

local function WindowLook(window, surface)
	local text = { window:Color(surface and 'controlText' or 'text') }
	local faint = { window:Color('faint') }
	local windowLook = {
		square = true,
		fill = { window:Color(surface or 'input') },
		line = { 1, 1, 1, 0.1 },
		hover = BUILib.Layout.SOLID_HOVER,
		selected = { 1, 1, 1, 0.06 },
		text = text,
		muted = { window:Color('muted') },
		disabled = faint,
		thumb = faint,
		check = BUILib.GetLibMedia('check'),
		checkColor = text,
		font = window:FontPath('control'),
	}
	if surface then return windowLook end

	-- options window menus, same dark as the box they drop out of
	windowLook.outline = { window:Color('inputEdge') }
	windowLook.line = windowLook.outline
	windowLook.hover = { window:Color('hover') }
	windowLook.selected = CLEAR
	return windowLook
end

local function CleanTitle(title)
	title = Widget.StripColorCodes(title)
	local previous
	repeat
		previous = title
		title = title:gsub('%s*%[[^%]]*%]%s*$', '')
		title = title:gsub('%s*%([^%)]*%)%s*$', '')
	until title == previous
	return title
end

local function Close()
	if not menu.isOpen then return end

	menu.isOpen = false
	menu:SetScript('OnUpdate', nil)
	Widget.HideMenuAnimated(menu)
end

local function PaintRow(row, hovered)
	local color
	if hovered then
		color = look.hover
	elseif row.item.checked == true then
		color = look.selected
	end

	local fill = look.square and row.flat or row.round
	fill:SetShown(color ~= nil)
	if color then fill:SetVertexColor(unpack(color)) end
end

local function ShowMarks(row)
	local item = row.item
	local isChecked = item.checked == true
	row.check:SetShown(isChecked)
	if isChecked then
		row.check:SetTexture(look.check)
		row.check:SetVertexColor(unpack(item.disabled and look.disabled or look.checkColor))
		row.check:SetDesaturated(item.disabled and true or false)
	end
	row.sub:SetText(item.sub)
end

local function RowEnter(row)
	PaintRow(row, true)
	if row.item.onEnter then row.item.onEnter(row, row.item) end
end

local function RowLeave(row)
	PaintRow(row, false)
	if row.item.onLeave then row.item.onLeave(row, row.item) end
end

local function RowClick(row)
	local item = row.item
	local keepOpen = item.callback and item.callback(item) == true
	if not keepOpen then return Close() end

	-- the click can open another menu on these same rows
	if row.item ~= item then return end
	ShowMarks(row)
	PaintRow(row, row:IsMouseOver())
end

local function RemoveEnter(remove)
	PaintRow(remove:GetParent(), true)
	remove.glyph:SetVertexColor(1, 0.4, 0.4)
	Widget.ShowTip(remove, 'Remove')
end

local function RemoveLeave(remove)
	PaintRow(remove:GetParent(), false)
	remove.glyph:SetVertexColor(unpack(look.muted))
	Widget.HideTip()
end

local function RemoveClick(remove)
	local item = remove:GetParent().item
	local keepOpen = item.onRemove(item) == true
	if not keepOpen then Close() end
end

local function RemoveButton(row)
	local remove = CreateFrame('Button', nil, row)
	remove:SetSize(20, 20)
	remove:SetPoint('CENTER', row, 'RIGHT', -(ROW.inset + MARK.remove / 2), 0)
	remove:SetScript('OnEnter', RemoveEnter)
	remove:SetScript('OnLeave', RemoveLeave)
	remove:SetScript('OnClick', RemoveClick)

	remove.glyph = remove:CreateTexture(nil, 'OVERLAY')
	remove.glyph:SetSize(MARK.remove, MARK.remove)
	remove.glyph:SetPoint('CENTER')
	Widget.SetGlyph(remove.glyph, BUILib.GetLibMedia('x'))
	return remove
end

local function Row()
	local row = CreateFrame('Button', nil, menu.list)
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('OnLeave', RowLeave)
	row:SetScript('OnClick', RowClick)

	row.round = Widget.DrawCardShape(row, 6, WHITE, CLEAR, 'BACKGROUND', 0, 0)
	row.flat = row:CreateTexture(nil, 'BACKGROUND')
	row.flat:SetTexture(Widget.WHITE)
	row.flat:SetAllPoints()

	row.icon = row:CreateTexture(nil, 'ARTWORK')
	row.icon:SetSize(ROW.icon, ROW.icon)
	row.icon:SetPoint('LEFT', ROW.inset, 0)
	row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	row.check = row:CreateTexture(nil, 'OVERLAY')
	row.check:SetSize(MARK.check, MARK.check)
	row.remove = RemoveButton(row)

	row.sub = row:CreateFontString(nil, 'OVERLAY')
	row.sub:SetJustifyH('RIGHT')
	row.sub:SetPoint('RIGHT', -(ROW.inset + MARK.check + MARK.gap), 0)

	row.text = row:CreateFontString(nil, 'OVERLAY')
	row.text:SetJustifyH('LEFT')
	row.text:SetWordWrap(false)
	return row
end

local function Title()
	local title = CreateFrame('Frame', nil, menu.list)
	title:SetHeight(TITLE.height)
	title.text = title:CreateFontString(nil, 'OVERLAY')
	title.text:SetJustifyH('LEFT')
	title.text:SetWordWrap(false)
	title.text:SetPoint('RIGHT', -ROW.inset, 0)
	return title
end

local function Line()
	local line = menu.list:CreateTexture(nil, 'ARTWORK')
	line:SetTexture(Widget.WHITE)
	Widget.HairlineHeight(line)
	return line
end

local function Next(pool, Build)
	pool.used = pool.used + 1
	local piece = pool[pool.used] or Build()
	pool[pool.used] = piece
	piece:ClearAllPoints()
	piece:Show()
	return piece
end

local function Empty(pool)
	for _, piece in ipairs(pool) do piece:Hide() end
	pool.used = 0
end

local function AddRow(item, y, size)
	local row = Next(rows, Row)
	row.item = item
	row:SetSize(size.innerWidth, size.rowHeight)
	row:SetPoint('TOPLEFT', PADDING, y)
	row:EnableMouse(not item.disabled)
	row.round:Hide()
	row.flat:Hide()

	BUILib.WriteFont(row.text, item.fontPath or look.font, 12, '')
	BUILib.WriteFont(row.sub, look.font, 11, '')
	row.text:SetPoint('LEFT', size.textLeft, 0)
	row.text:SetPoint('RIGHT', -size.textRight, 0)
	row.text:SetText(item.text)
	row.text:SetTextColor(unpack(item.disabled and look.disabled or item.color or look.text))
	row.sub:SetTextColor(unpack(item.disabled and look.disabled or look.muted))

	row.icon:SetShown(item.icon ~= nil)
	if item.icon then Widget.SetGlyph(row.icon, item.icon) end

	row.remove:SetShown(item.onRemove ~= nil)
	row.remove.glyph:SetVertexColor(unpack(look.muted))
	row.check:SetPoint('RIGHT', item.onRemove and -(ROW.inset + MARK.remove + MARK.gap) or -ROW.inset, 0)

	ShowMarks(row)
	PaintRow(row, false)
end

local function AddTitle(item, y, size)
	local title = Next(titles, Title)
	title:SetWidth(size.innerWidth)
	title:SetPoint('TOPLEFT', PADDING, y)
	BUILib.WriteFont(title.text, look.font, 11, '')
	title.text:SetTextColor(unpack(look.muted))
	title.text:SetPoint('LEFT', size.textLeft, 0)
	title.text:SetText(CleanTitle(item.text or item.title))
end

local function AddLine(y, size)
	local line = Next(lines, Line)
	y = y - math.floor(LINE.height / 2)
	line:SetPoint('BOTTOMLEFT', menu.list, 'TOPLEFT', LINE.inset, y)
	line:SetPoint('BOTTOMRIGHT', menu.list, 'TOPRIGHT', -(LINE.inset + size.trackSpace), y)
	line:SetVertexColor(unpack(look.line))
end

local function AddItems(items, size)
	local y = -PADDING
	for _, item in ipairs(items) do
		if item.separator then
			AddLine(y, size)
			y = y - LINE.height
		elseif item.title then
			AddTitle(item, y, size)
			y = y - TITLE.height - TITLE.gap
		else
			AddRow(item, y, size)
			y = y - size.rowHeight
		end
	end
end

local function Measure(items, options)
	local rowHeight = options.compact and ROW.compact or ROW.height
	local height = PADDING * 2
	local hasIcons, hasMarks, hasRemove

	for index, item in ipairs(items) do
		if item.separator then
			height = height + LINE.height
		elseif item.title then
			local nextItem = items[index + 1]
			height = height + TITLE.height
			if nextItem and not nextItem.separator then height = height + TITLE.gap end
		else
			height = height + rowHeight
			hasIcons = hasIcons or item.icon
			hasMarks = hasMarks or item.checked ~= nil or item.sub
			hasRemove = hasRemove or item.onRemove
		end
	end

	local width = math.min(options.width, 360)
	local visibleHeight = math.min(height, PADDING * 2 + 12 * ROW.height)
	local trackSpace = height > visibleHeight and TRACK.width + TRACK.inset * 2 or 0
	local textRight = ROW.inset
	if hasMarks then textRight = textRight + MARK.check + MARK.gap end
	if hasRemove then textRight = textRight + MARK.remove + MARK.gap end

	return {
		width = width,
		height = height,
		visibleHeight = visibleHeight,
		rowHeight = rowHeight,
		trackSpace = trackSpace,
		innerWidth = width - PADDING * 2 - trackSpace,
		textLeft = ROW.inset + (hasIcons and ROW.iconColumn or 0),
		textRight = textRight,
	}
end

-- alt+z hides it too, and it shouldn't come back with the interface
local function MenuHidden()
	menu:Hide()
	menu.isOpen = false
	menu:SetScript('OnUpdate', nil)

	local onClose = menu.onClose
	menu.onClose = nil
	if onClose then onClose() end
end

local function ScrollBar(scrollFrame)
	local track = CreateFrame('Frame', nil, menu)
	track:SetWidth(TRACK.width)
	track:SetPoint('TOPRIGHT', -TRACK.inset, -PADDING)
	track:SetPoint('BOTTOMRIGHT', -TRACK.inset, PADDING)
	track:Hide()
	menu.trackFill = track:CreateTexture(nil, 'BACKGROUND')
	menu.trackFill:SetTexture(Widget.WHITE)
	menu.trackFill:SetAllPoints()

	local thumb = CreateFrame('Frame', nil, track)
	thumb:SetWidth(TRACK.width)
	thumb:SetPoint('TOP')
	thumb:Hide()
	menu.thumbFill = thumb:CreateTexture(nil, 'ARTWORK')
	menu.thumbFill:SetTexture(Widget.WHITE)
	menu.thumbFill:SetAllPoints()

	return Widget.ScrollLogic(scrollFrame, menu.list, track, thumb, { step = ROW.height * 2, draggable = true })
end

local function BuildMenu()
	menu = CreateFrame('Frame', nil, UIParent)
	menu:SetClampedToScreen(true)
	menu:EnableMouse(true)
	menu:EnableMouseWheel(true)
	menu:Hide()

	menu.shadows = {
		Widget.DrawCardShape(menu, 10, { 0, 0, 0, 0.3 }, CLEAR, 'BACKGROUND', -7, -2),
		(Widget.DrawCardShape(menu, 14, { 0, 0, 0, 0.12 }, CLEAR, 'BACKGROUND', -6, -6)),
	}
	menu.fill, menu.edge = Widget.DrawCardShape(menu, 8, WHITE, WHITE, 'BACKGROUND', 0, 0)
	menu.square = menu:CreateTexture(nil, 'BACKGROUND')
	menu.square:SetTexture(Widget.WHITE)
	menu.square:SetAllPoints()
	menu.outline = menu:CreateTexture(nil, 'BACKGROUND', nil, -1)
	menu.outline:SetTexture(Widget.WHITE)
	Widget.PixelPoint(menu.outline, 'TOPLEFT', menu, 'TOPLEFT', -1, 1)
	Widget.PixelPoint(menu.outline, 'BOTTOMRIGHT', menu, 'BOTTOMRIGHT', 1, -1)

	local scrollFrame = CreateFrame('ScrollFrame', nil, menu)
	scrollFrame:SetAllPoints()
	menu.list = CreateFrame('Frame', nil, scrollFrame)
	scrollFrame:SetScrollChild(menu.list)
	menu.scrollFrame = scrollFrame
	menu.scrollLogic = ScrollBar(scrollFrame)

	menu:SetScript('OnMouseWheel', function(_, delta) menu.scrollLogic.DoScroll(delta) end)
	menu:SetScript('OnShow', menu.Raise)
	menu:SetScript('OnHide', MenuHidden)
end

local function PaintMenu()
	menu.fill:SetShown(not look.square)
	menu.edge:SetShown(not look.square)
	for _, shadow in ipairs(menu.shadows) do shadow:SetShown(not look.square) end
	menu.square:SetShown(look.square)
	menu.outline:SetShown(look.outline ~= nil)

	if look.square then
		menu.square:SetVertexColor(unpack(look.fill))
	else
		menu.fill:SetVertexColor(unpack(look.fill))
		menu.edge:SetVertexColor(unpack(look.edge))
	end
	if look.outline then menu.outline:SetVertexColor(unpack(look.outline)) end

	local red, green, blue, alpha = unpack(look.line)
	menu.trackFill:SetVertexColor(red, green, blue, alpha * 0.5)
	menu.thumbFill:SetVertexColor(unpack(look.thumb))
end

local function PlaceMenu(options, host)
	Widget.MatchScale(menu, host or UIParent)
	Widget.LiftAbove(menu, host)
	menu:ClearAllPoints()
	if options.anchor then
		menu:SetPoint(options.point or 'TOPLEFT', options.anchor, options.relPt or 'BOTTOMLEFT', options.offsetX or 0, options.offsetY or -2)
	else
		local x, y = GetCursorPosition()
		local scale = menu:GetEffectiveScale()
		menu:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', x / scale, y / scale)
	end
	Widget.PinToPixels(menu)
end

local function WatchClicks(anchor, host)
	local anchorTop = anchor and anchor:GetTop()
	local armed = not Controls.MouseDown()

	menu:SetScript('OnUpdate', function()
		if host and not host:IsVisible() or Widget.AnchorMoved(anchor, anchorTop) then return Close() end

		-- the click that opened it doesn't count
		local down = Controls.MouseDown()
		if not armed then
			armed = not down
		elseif down and not menu:IsMouseOver() then
			Close()
		end
	end)
end

function Controls.ContextMenu(items, options)
	if not menu then BuildMenu() end

	local wasOpen = menu.isOpen
	local previousClose = menu.onClose
	menu.onClose = options.onClose
	if wasOpen and previousClose then previousClose() end

	look = options.window and WindowLook(options.window, options.surface) or RoundedLook()
	PaintMenu()

	local size = Measure(items, options)
	menu:SetSize(size.width, size.visibleHeight)
	menu.list:SetSize(size.width, size.height)
	Empty(rows)
	Empty(titles)
	Empty(lines)
	AddItems(items, size)

	menu.scrollLogic.Stop()
	menu.scrollFrame:SetVerticalScroll(0)
	BUILib.Defer(menu.scrollLogic.UpdateThumb)

	local host = options.anchor or options.window and options.window.frame
	PlaceMenu(options, host)
	WatchClicks(options.anchor, host)

	menu.isOpen = true
	if not wasOpen then Widget.ShowMenuAnimated(menu) end
end

function Controls.ContextMenuIsMouseOver()
	return menu ~= nil and menu.isOpen and menu:IsMouseOver()
end
