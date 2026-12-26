local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout
local Motion = BUILib.Motion
local Widget = BUILib.Widget

local ROW = { height = 44, compact = 38 }
local CAPTION = { height = 44, drop = 5, buttonGap = 10, lineGap = 12 }
local CELL = { height = 36, inset = 8, pad = 10, minWidth = 190, columns = 2, switchX = 12, labelX = 62, labelInset = 6, packGap = 24 }
local ICON_SIZE = 24
local CONTROL_GAP = 12
local SWITCH_ROOM = 60
local PICKER = { gap = 10, room = 190, swatch = 22, colorWidth = 112 }
local HALF_LINE_INSET = 10
local NEST = { line = 4, indent = 22 }

local DRAG = { titleX = 44, grabber = 12, chevron = 10, countGap = 10, indent = 20 }
local GHOST = { lift = 10, edge = 2, tintAlpha = 0.3 }
local DIM_ALPHA = 0.35
local TINT_ALPHA = 0.07
local PAIR_DEPTH = 0.75
local SLIDE_TIME = 0.16
local DROP_TIME = 0.24
local SMOOTH = { easing = Motion.Ease.outCubic }

local GRID = { head = 32, row = 34, group = 24, pad = 10, box = 26, gap = 8 }

Layout.DRAG_TITLE_X = DRAG.titleX

local Section = Layout.TableSection
local Board = setmetatable({}, { __index = Section })
Board.__index = Board

local function IndexOf(list, item)
	for index, value in ipairs(list) do
		if value == item then return index end
	end
end

local function OffsetOf(frame)
	local _, _, _, _, y = frame:GetPoint(1)
	return y
end

local function IndentOf(row)
	return row.dragGroup and DRAG.indent or 0
end

local function VerticalLine(window, parent, role, x, inset)
	local line = window:Fill(parent, role, 'ARTWORK')
	line:SetPoint('TOPLEFT', x, -inset)
	line:SetPoint('BOTTOMLEFT', x, inset)
	Widget.HairlineWidth(line)
	return line
end

local function RowIcon(row, x, art)
	local icon = row:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(ICON_SIZE, ICON_SIZE)
	icon:SetPoint('LEFT', x, 0)
	if type(art) == 'function' then
		art(icon)
	else
		icon:SetTexture(art)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	return icon
end

-- the controls line up over all rows, the title gets what's left
local function AttachTools(row, placer, textWidth, title, subtitle)
	row.controls = placer.controls
	row.tools = { widths = placer.widths }

	function row.tools.Place(slots)
		local width = textWidth - IndentOf(row) - placer.Place(slots)
		title:SetWidth(width)
		if subtitle then subtitle:SetWidth(width) end
	end
end

-- hides with its rows when a search finds none of them
function Board:AddHeading(height)
	local heading = Section.AddRow(self, '')
	heading:SetHeight(height)
	self.rows[#self.rows].kind = 'caption'
	return heading
end

function Board:AddCaption(text, tip, buttons)
	local kit = self.kit
	local caption = self:AddHeading(CAPTION.height)
	Layout.RowTip(caption, tip)
	local label = kit.Text(caption, text:upper(), 11, 'text', nil, 'title')
	label:SetPoint('LEFT', 0, -CAPTION.drop)
	local line = kit.CaptionLine(caption, label)
	if not buttons then
		line:SetPoint('RIGHT', 0, -CAPTION.drop)
		return caption, line
	end

	local leftmost
	for index = #buttons, 1, -1 do
		local spec = buttons[index]
		local button = kit.Button(caption, spec.text, spec.style, spec.onClick, spec.icon, spec.active)
		if leftmost then
			button:SetPoint('RIGHT', leftmost, 'LEFT', -CAPTION.buttonGap, 0)
		else
			button:SetPoint('RIGHT', 0, -CAPTION.drop)
		end
		leftmost = button
	end
	line:SetPoint('RIGHT', leftmost, 'LEFT', -CAPTION.lineGap, 0)
	return caption
end

-- one switch for everything under the heading, Count says how many of them are on
function Board:AddSwitchCaption(text, get, set, Count)
	local kit = self.kit
	local caption, line = self:AddCaption(text)
	local switch = kit.Switch(caption, get, set)
	switch:SetPoint('RIGHT', -kit.ROW_INSET, -CAPTION.drop)
	local count = kit.Text(caption, '', 11, 'text')
	count:SetPoint('RIGHT', switch, 'LEFT', -CAPTION.lineGap, 0)
	kit.Bind(caption, function()
		local words = Count()
		count:SetText(words)
		line:SetPoint('RIGHT', words == '' and switch or count, 'LEFT', -CAPTION.lineGap, 0)
	end)
	return caption
end

function Board:AddSwitch(label, get, set, tip, room)
	local kit = self.kit
	local cell = CreateFrame('Button', nil, self.panel)
	cell:SetHeight(CELL.height)
	cell.room = room or 0
	local switch = kit.Switch(cell, get, set)
	switch:SetPoint('LEFT', CELL.switchX, 0)
	switch.track:EnableMouse(false)

	cell.label = kit.Text(cell, label, 12, 'text')
	cell.label:SetPoint('LEFT', CELL.labelX, 0)
	cell.label:SetPoint('RIGHT', -(CELL.labelInset + cell.room), 0)
	cell.label:SetWordWrap(false)

	cell:SetScript('OnClick', function() switch.track:Click() end)
	Layout.RowTip(cell, tip)
	table.insert(self.rows, { kind = 'cell', frame = cell, search = label:lower() })
	return switch, cell
end

function Board:AddRow(name, sub, room, search)
	local kit = self.kit
	local row = Section.AddRow(self, search or (sub and (name .. ' ' .. sub) or name))
	if self.compact then
		Layout.RowTip(row, sub)
		sub = nil
	end
	if not sub then row:SetHeight(self.compact and self.compactRow or ROW.height) end

	local title, subtitle = kit.RowTitle(row, name, sub, kit.ROW_INSET, room and (self.panelWidth - kit.ROW_INSET * 2 - room - CONTROL_GAP))
	return row, title, subtitle
end

-- for the row that went in last
function Board:ShowWhen(isWanted)
	self.rows[#self.rows].isWanted = isWanted
end

function Board:AddSwitchRow(name, sub, get, set, room)
	local kit = self.kit
	local row, title = self:AddRow(name, sub, SWITCH_ROOM + (room or 0))
	local switch = kit.Switch(row, get, set)
	switch:SetPoint('RIGHT', -kit.ROW_INSET, 0)
	switch.track:EnableMouse(false)

	row:EnableMouse(true)
	row:SetScript('OnMouseUp', function(_, button)
		if button == 'LeftButton' and row:IsMouseOver() then switch.track:Click() end
	end)
	return switch, row, title
end

function Board:AddPicker(name, sub, spec)
	local kit = self.kit
	local row = self:AddRow(name, sub, spec.width + PICKER.room, spec.search)
	local dropdown
	dropdown = kit.Dropdown(row, spec.width, function() return spec.items(dropdown) end)
	dropdown:SetPoint('RIGHT', -kit.ROW_INSET, 0)

	local sample = spec.sample and spec.sample(row, PICKER.swatch)
	if sample then sample:SetPoint('RIGHT', dropdown, 'LEFT', -PICKER.gap, 0) end

	local reset = kit.IconButton(row, 'reset', spec.resetTip, spec.reset)
	reset:SetPoint('RIGHT', sample or dropdown, 'LEFT', -PICKER.gap, 0)

	local readout
	if spec.readout then
		readout = kit.Text(row, '', 11, 'muted')
		readout:SetPoint('RIGHT', reset, 'LEFT', -PICKER.gap, 0)
	end

	kit.Bind(row, function()
		dropdown.label:SetText(spec.label())
		reset:SetActive(spec.custom())
		if readout then readout:SetText(spec.readout()) end
		if spec.paint then spec.paint(sample) end
	end)
	return row
end

function Board:AddColor(name, sub, spec)
	return self:AddPicker(name, sub, {
		width = PICKER.colorWidth,
		sample = function(row, size) return self.kit.Swatch(row, size, spec.pick) end,
		paint = function(swatch) swatch.fill:SetVertexColor(spec.get()) end,
		label = function() return spec.custom() and 'Custom' or 'Default' end,
		readout = function()
			local red, green, blue, alpha = spec.get()
			return ('%s   %d%%'):format(Layout.HexColor(red, green, blue), math.round(alpha * 100))
		end,
		custom = spec.custom,
		reset = spec.reset,
		resetTip = 'Back to default',
		items = function(dropdown)
			local isCustom = spec.custom()
			return {
				{ text = 'Default', checked = not isCustom, callback = spec.reset },
				{ text = 'Custom color', checked = isCustom, callback = function() spec.pick(dropdown) end },
			}
		end,
	})
end

-- two short settings on one row, line in the middle
function Board:AddHalves()
	local row = Section.AddRow(self, '')
	row:SetHeight(self.compactRow)
	local middle = math.floor(self.panelWidth / 2)

	local left = CreateFrame('Frame', nil, row)
	left:SetPoint('LEFT')
	left:SetSize(middle, self.compactRow)
	local right = CreateFrame('Frame', nil, row)
	right:SetPoint('RIGHT')
	right:SetSize(self.panelWidth - middle, self.compactRow)
	return left, right, VerticalLine(self.window, row, 'captionLine', middle, HALF_LINE_INSET)
end

-- a half goes into the row that's already there, the search has to find both
local function ToolRow(board, half, words)
	if not half then return Section.AddRow(board, words) end

	local entry = board.rows[#board.rows]
	entry.search = entry.search .. ' ' .. words:lower()
	return half
end

-- a search has to find what's behind the icons too
local function AddOptionWords(board, tools)
	local entry = board.rows[#board.rows]
	for _, tool in ipairs(tools) do
		for _, option in ipairs(tool.options or {}) do
			-- the ones with a button are the resets, every row has those
			if not option.text then entry.search = entry.search .. ' ' .. option.label:lower() end
		end
	end
end

function Board:AddTools(name, sub, tools, after, icon)
	local kit = self.kit
	local row = ToolRow(self, tools.half, sub and (name .. ' ' .. sub) or name)
	AddOptionWords(self, tools)
	if self.compact then
		Layout.RowTip(row, sub)
		sub = nil
		row:SetHeight(self.compactRow)
	end

	local x = kit.ROW_INSET
	if tools.nested then
		VerticalLine(self.window, row, 'rule', x + NEST.line, 0)
		x = x + NEST.indent
	end
	if tools.disabled then Layout.DisableWhen(self.window, tools.disabled, row, { row }):SetAllPoints(row) end
	if icon then
		row.icon = RowIcon(row, x, icon)
		x = x + ICON_SIZE + CONTROL_GAP
	end

	local title, subtitle = kit.RowTitle(row, name, sub, x)
	local placer = kit.Tools(row, tools, after)
	local width = tools.half and row:GetWidth() or self.panelWidth
	AttachTools(row, placer, width - x - kit.ROW_INSET - CONTROL_GAP, title, subtitle)
	if tools.half then row.tools.Place(placer.widths) end
	return row, title, subtitle
end

local function Ghost(drag)
	if drag.ghost then return drag.ghost end

	local board = drag.board
	local kit = board.kit
	local ghost = CreateFrame('Frame', nil, board.panel)
	ghost:SetFrameLevel(board.panel:GetFrameLevel() + GHOST.lift)
	ghost:SetSize(board.panelWidth, board.dragRow)
	kit.Fill(ghost, 'control'):SetAllPoints()
	ghost.tint = kit.Fill(ghost, 'positive', 'BACKGROUND', 1)
	ghost.tint:SetAllPoints()
	ghost.tint:SetAlpha(GHOST.tintAlpha)
	ghost.tint:Hide()
	ghost.edge = kit.Fill(ghost, 'accent', 'ARTWORK', 1)
	ghost.edge:SetPoint('TOPLEFT')
	ghost.edge:SetPoint('BOTTOMLEFT')
	ghost.edge:SetWidth(GHOST.edge)

	kit.Glyph(ghost, 'grabber', DRAG.grabber, 'text'):SetPoint('LEFT', kit.ROW_INSET, 0)
	ghost.icon = RowIcon(ghost, DRAG.titleX)
	ghost.label = kit.Text(ghost, '', 12, 'text')
	ghost.sub = kit.Text(ghost, '', 11, 'muted')
	ghost:Hide()
	drag.ghost = ghost
	return ghost
end

local function CopyText(text, source)
	text:SetShown(source ~= nil)
	if not source then return end

	BUILib.WriteFont(text, source:GetFont())
	local point, _, _, x, y = source:GetPoint(1)
	text:ClearAllPoints()
	text:SetPoint(point, x, y)
	text:SetWidth(source:GetWidth())
	text:SetWordWrap(false)
	text:SetText(source:GetText())
end

local function TintOf(drag, row)
	if row == drag.pair then return drag.pairing.tint end

	local header = row.dragHeader and row or row.dragGroup
	return header and header.dragTint
end

local function PaintTint(drag, row)
	local tint = TintOf(drag, row)
	row.groupTint:SetShown(tint ~= nil)
	if not tint then return end

	local red, green, blue = tint()
	row.groupTint:SetVertexColor(red, green, blue, TINT_ALPHA)
	row.groupTint:SetPoint('TOPLEFT', -IndentOf(row), 0)
end

local function AddTint(drag, row)
	row.groupTint = row:CreateTexture(nil, 'BACKGROUND', nil, 2)
	row.groupTint:SetTexture(Widget.WHITE)
	row.groupTint:SetPoint('BOTTOMRIGHT')
	drag.board.kit.Bind(row.groupTint, function() PaintTint(drag, row) end)
end

-- red means letting go here takes it out of its group
local function DropRole(drag)
	local dragging = drag.dragging
	if not dragging or dragging.dragHeader then return end

	local tint = TintOf(drag, drag.pair or drag.target or dragging)
	if tint then return function(region) region:SetVertexColor(tint()) end end
	return drag.origin and 'danger'
end

local function PaintGhost(drag)
	local ghost, board = drag.ghost, drag.board
	if drag.dragging then
		local indent = IndentOf(drag.dragging)
		if Motion.Goal(ghost, 'x') ~= indent then
			Motion.To(ghost, 'x', indent, SLIDE_TIME, SMOOTH)
			Motion.To(ghost, 'width', board.panelWidth - indent, SLIDE_TIME, SMOOTH)
		end
	end

	local role = DropRole(drag)
	ghost.tint:SetShown(role ~= nil)
	if role then board.window:Paint(ghost.tint, role) end
	board.window:Paint(ghost.edge, role or 'accent')
end

local function PaintGroups(drag)
	local places = {}
	for _, row in ipairs(drag.rows) do
		PaintTint(drag, row)
		if row.place then
			local list = row.dragGroup or drag
			places[list] = (places[list] or 0) + 1
			row.place:SetText(places[list])
		end
	end
	if drag.ghost then PaintGhost(drag) end
end

function Layout.ShiftBlock(list, from, delta, count)
	local block = {}
	for index = 1, count do block[index] = table.remove(list, from) end
	for index = count, 1, -1 do table.insert(list, from + delta, block[index]) end
end

-- a header counts together with everything in its group
local function BlockSize(rows, index)
	local head = rows[index]
	local count = 1
	if not head.dragHeader then return count end

	while rows[index + count] and rows[index + count].dragGroup == head do count = count + 1 end
	return count
end

local function BlockHeight(rows, index)
	local height = 0
	for position = index, index + BlockSize(rows, index) - 1 do
		if rows[position]:IsShown() then height = height + rows[position]:GetHeight() end
	end
	return height
end

local function BlockBefore(rows, index)
	local row = rows[index - 1]
	if not row then return nil end
	return row.dragGroup and IndexOf(rows, row.dragGroup) or index - 1
end

-- where it's sliding to, not where it is right now
local function SlotOf(row)
	return Motion.Goal(row, 'y') or OffsetOf(row)
end

local function Reorder(drag, from, delta, count)
	local rows, boardRows = drag.rows, drag.board.rows
	local before = {}
	for _, row in ipairs(rows) do before[row] = OffsetOf(row) end

	local first = 1
	while boardRows[first].frame ~= rows[from] do first = first + 1 end
	Layout.ShiftBlock(boardRows, first, delta, count)
	Layout.ShiftBlock(rows, from, delta, count)
	drag.onMove(from, delta, count)

	for _, row in ipairs(rows) do
		local target = OffsetOf(row)
		if before[row] ~= target then Motion.To(row, 'y', target, SLIDE_TIME, { from = before[row], easing = SMOOTH.easing }) end
	end
end

local function MoveTo(drag, to, group)
	local dragging = drag.dragging
	local from = IndexOf(drag.rows, dragging)
	if from == to and dragging.dragGroup == group then return end

	dragging.dragGroup = group
	Reorder(drag, from, to - from, 1)
	PaintGroups(drag)
end

-- dropping on a loose row makes a group, go nearly past it to swap places instead
local function IsPairing(drag, over, centre)
	if not drag.pairing or over == drag.dragging or over.dragGroup then return false end

	local depth = (SlotOf(over) - centre) / over:GetHeight()
	if IndexOf(drag.rows, over) < IndexOf(drag.rows, drag.dragging) then depth = 1 - depth end
	return depth < PAIR_DEPTH
end

-- hands back the middle of it
local function MoveGhost(drag)
	local board = drag.board
	local _, cursorY = GetCursorPosition()
	local y = cursorY / board.frame:GetEffectiveScale() + drag.grabOffset - board.panel:GetTop()
	Motion.To(drag.ghost, 'y', y, 0)
	return y - board.dragRow / 2
end

local function TrackRow(drag)
	local centre = MoveGhost(drag)
	local over, first, last
	for _, row in ipairs(drag.rows) do
		if row:IsShown() then
			local top = SlotOf(row)
			if centre <= top and centre >= top - row:GetHeight() then over = row end
			first = first or row
			last = row
		end
	end

	local target, pair
	if over and over.dragHeader then
		target = over
	elseif over and IsPairing(drag, over, centre) then
		pair = over
	elseif over then
		MoveTo(drag, IndexOf(drag.rows, over), over.dragGroup)
	elseif centre > SlotOf(first) then
		MoveTo(drag, 1, nil)
	elseif centre < SlotOf(last) - last:GetHeight() then
		MoveTo(drag, #drag.rows, nil)
	end
	if target == drag.target and pair == drag.pair then return end

	drag.target, drag.pair = target, pair
	PaintGroups(drag)
end

local function TrackBlock(drag)
	local rows = drag.rows
	local centre = MoveGhost(drag)
	local from = IndexOf(rows, drag.dragging)
	local count = BlockSize(rows, from)
	local previous, following = BlockBefore(rows, from), from + count
	if previous and centre > SlotOf(rows[previous]) - ROW.height then
		Reorder(drag, from, previous - from, count)
	elseif rows[following] and centre <= SlotOf(drag.dragging) - BlockHeight(rows, following) then
		Reorder(drag, from, BlockSize(rows, following), count)
	end
end

local function StartDrag(drag, row, Track, dimmed, title, subtitle, icon)
	Widget.HideTip()
	local board, ghost = drag.board, Ghost(drag)
	local indent = IndentOf(row)
	Motion.Finish(ghost, 'y')
	ghost:ClearAllPoints()
	ghost:SetPoint('TOPLEFT', board.panel, 'TOPLEFT', 0, OffsetOf(row))
	Motion.To(ghost, 'x', indent, 0)
	Motion.To(ghost, 'width', board.panelWidth - indent, 0)
	Motion.To(ghost, 'alpha', 1, 0)

	ghost.icon:SetShown(icon ~= nil)
	ghost.icon:SetTexture(icon)
	CopyText(ghost.label, title)
	CopyText(ghost.sub, subtitle)
	ghost:Show()

	drag.dragging = row
	drag.origin = row.dragGroup
	drag.grabOffset = row:GetTop() - row.pressY / board.frame:GetEffectiveScale()
	drag.dimmed = dimmed
	for _, frame in ipairs(dimmed) do Motion.To(frame, 'alpha', DIM_ALPHA, 0) end

	PaintGroups(drag)
	Track(drag)
	row:SetScript('OnUpdate', function() Track(drag) end)
end

local function JoinTarget(drag, row)
	local rows, header = drag.rows, drag.target
	drag.target = nil
	if not header or row.dragGroup == header then return end

	local headerIndex = IndexOf(rows, header)
	local to = headerIndex + BlockSize(rows, headerIndex)
	if IndexOf(rows, row) < to then to = to - 1 end
	MoveTo(drag, to, header)
end

-- into a folded group it lands on the header, its own row is hidden
local function LandingSpot(row)
	return SlotOf(row:IsShown() and row or row.dragGroup)
end

local function EndDrag(drag, row)
	row:SetScript('OnUpdate', nil)
	JoinTarget(drag, row)
	local pair = drag.pair
	drag.dragging, drag.origin, drag.pair = nil, nil, nil
	if pair then return drag.pairing.join(pair, row) end

	drag.onDrop()
	PaintGroups(drag)

	local ghost = drag.ghost
	Motion.To(ghost, 'y', LandingSpot(row), DROP_TIME, { easing = SMOOTH.easing, onComplete = ghost.Hide })
	Motion.To(ghost, 'alpha', 0, DROP_TIME, SMOOTH)
	for _, frame in ipairs(drag.dimmed) do Motion.To(frame, 'alpha', 1, DROP_TIME, SMOOTH) end
end

local function ShowGrip(row, isShown)
	row.grip:SetShown(isShown)
	row.place:SetShown(not isShown)
	if row.onHover then row.onHover(isShown) end
end

local function Grip(drag, row)
	if drag.gripped == row then return end

	if drag.gripped then ShowGrip(drag.gripped, false) end
	drag.gripped = row
	ShowGrip(row, true)
	drag.watcher:Show()
end

-- pairing is optional, it has the tint and the join for a row dropped on another
function Board:DragList(onMove, onDrop, pairing)
	local watcher = CreateFrame('Frame', nil, self.panel)
	watcher:Hide()
	local drag = { board = self, rows = {}, onMove = onMove, onDrop = onDrop, pairing = pairing, watcher = watcher }
	self.drag = drag

	-- the buttons on a row steal its OnLeave, so this looks for itself
	watcher:SetScript('OnUpdate', function()
		local row = drag.gripped
		if row:IsMouseOver() or drag.dragging == row then return end

		ShowGrip(row, false)
		drag.gripped = nil
		watcher:Hide()
	end)
end

local function DraggableRow(board, search, height)
	local drag = board.drag
	local row = Section.AddRow(board, search)
	row:SetHeight(height)
	table.insert(drag.rows, row)

	row:EnableMouse(true)
	row:RegisterForDrag('LeftButton')
	row:SetScript('OnMouseDown', function()
		local _, cursorY = GetCursorPosition()
		row.pressY = cursorY
		row.wasDragged = false
	end)
	row:SetScript('OnDragStop', function() EndDrag(drag, row) end)
	return row
end

function Board:AddDragRow(label, room, sub, icon, group)
	local kit, drag = self.kit, self.drag
	local row = DraggableRow(self, sub and (label .. ' ' .. sub) or label, self.dragRow)
	row.dragGroup = group
	AddTint(drag, row)

	row.grip = kit.Glyph(row, 'grabber', DRAG.grabber, 'muted')
	row.grip:SetPoint('LEFT', kit.ROW_INSET, 0)
	row.grip:Hide()
	row.place = kit.Text(row, '', 11, 'muted')
	row.place:SetPoint('CENTER', row.grip)
	row:SetScript('OnEnter', function() Grip(drag, row) end)
	if self.compact then
		Layout.RowTip(row, sub)
		sub = nil
	end

	local textX = DRAG.titleX
	if icon then
		row.icon = RowIcon(row, DRAG.titleX, icon)
		textX = textX + ICON_SIZE + CONTROL_GAP
	end
	row.textWidth = self.panelWidth - textX - kit.ROW_INSET - CONTROL_GAP
	local title, subtitle = kit.RowTitle(row, label, sub, textX, row.textWidth - room)
	row:SetScript('OnDragStart', function() StartDrag(drag, row, TrackRow, { row }, title, subtitle, icon) end)
	return row, title, subtitle
end

function Board:AddDragTools(label, sub, icon, tools, after, group)
	local row, title, subtitle = self:AddDragRow(label, 0, sub, icon, group)
	AddOptionWords(self, tools)
	AttachTools(row, self.kit.Tools(row, tools, after), row.textWidth, title, subtitle)

	-- the mouse can land on a button without ever touching the row
	for _, control in pairs(row.controls) do
		if control:IsObjectType('Button') then control:HookScript('OnEnter', function() Grip(self.drag, row) end) end
	end
	return row, title, subtitle
end

function Board:AddDragHeader(label, sub, tools, after, isFolded, onFold, tint)
	local kit, drag = self.kit, self.drag
	local row = DraggableRow(self, label, ROW.height)
	row.dragHeader = true
	row.dragFolded = isFolded
	row.dragTint = tint
	row.dragEntry = self.rows[#self.rows]
	row.dragEntry.kind = 'header'
	kit.Fill(row, 'secondary'):SetAllPoints()
	AddTint(drag, row)
	kit.Hover(row)

	local chevron = kit.Glyph(row, 'dropdown', DRAG.chevron, 'muted')
	chevron:SetPoint('LEFT', kit.ROW_INSET, 0)
	local function Turn()
		chevron:SetRotation(isFolded() and math.pi / 2 or 0)
	end
	Turn()

	local title = kit.Text(row, label, 13, 'text', nil, 'title')
	title:SetPoint('LEFT', DRAG.titleX, 0)
	title:SetWordWrap(false)
	local count = kit.Text(row, sub, 11, 'muted')
	count:SetPoint('LEFT', title, 'RIGHT', DRAG.countGap, 0)
	count:SetWordWrap(false)
	row.tools = kit.Tools(row, tools, after)

	row:SetScript('OnMouseUp', function(_, button)
		if button ~= 'LeftButton' or row.wasDragged or not row:IsMouseOver() then return end

		onFold()
		Turn()
	end)
	row:SetScript('OnDragStart', function()
		row.wasDragged = true
		local rows = drag.rows
		local from = IndexOf(rows, row)
		StartDrag(drag, row, TrackBlock, { unpack(rows, from, from + BlockSize(rows, from) - 1) }, title)
	end)
	return row, title, count
end

local function CellWidth(cell)
	return CELL.labelX + math.ceil(cell.label:GetUnboundedStringWidth()) + CELL.labelInset + cell.room
end

-- cells sit shoulder to shoulder if every bunch of them fits on one line
local function Packs(board, room)
	local run = 0
	for _, row in ipairs(board.rows) do
		if row.kind == 'cell' then
			run = run + (run > 0 and CELL.packGap or 0) + CellWidth(row.frame)
			if run > room then return false end
		else
			run = 0
		end
	end
	return true
end

local function CountColumns(board, room)
	local widest = CELL.minWidth
	for _, row in ipairs(board.rows) do
		if row.kind == 'cell' then widest = math.max(widest, CellWidth(row.frame)) end
	end
	return math.clamp(math.floor(room / widest), 1, CELL.columns)
end

-- a row brings its caption or its group header along
local function MatchRows(board, query)
	local dragging = board.drag and board.drag.dragging
	local shown = 0
	local caption
	for _, row in ipairs(board.rows) do
		local isWanted = not row.isWanted or row.isWanted()
		local isMatch = isWanted and (query == '' or row.search:find(query, 1, true) ~= nil)
		row.isMatch = isMatch and row.kind ~= 'caption'
		if row.kind == 'caption' then
			caption = row
		elseif isMatch and row.kind ~= 'header' then
			local group = row.frame.dragGroup
			local owner = group and group.dragEntry or caption
			if owner then owner.isMatch = true end
			shown = shown + 1
			if group and query == '' and group.dragFolded() and row.frame ~= dragging then row.isMatch = false end
		end
	end
	return shown
end

local function PlaceTools(board)
	local slots = {}
	for _, row in ipairs(board.rows) do
		if row.isMatch and row.frame.tools then
			for slot, width in pairs(row.frame.tools.widths) do slots[slot] = math.max(slots[slot] or 0, width) end
		end
	end
	for _, row in ipairs(board.rows) do
		if row.isMatch and row.frame.tools then row.frame.tools.Place(slots) end
	end
end

local function Band(board, index)
	local band = board.bands[index]
	if not band then
		band = board.window:Fill(board.panel, 'panel')
		band:SetSize(board.panelWidth, CELL.height)
		board.bands[index] = band
	end
	return band
end

local function PlaceRows(board)
	local room = board.panelWidth - CELL.inset * 2
	local isPacked = Packs(board, room)
	local columns = CountColumns(board, room)
	local height = board.headHeight or 0
	local lines, stripes = 0, 0
	local column, x = 0, CELL.inset
	local last

	local function EndLine()
		if column == 0 then return end

		lines = lines + 1
		stripes = stripes + 1
		local band = Band(board, lines)
		band:SetPoint('TOPLEFT', 0, -height)
		band:SetShown(stripes % 2 == 1)
		height = height + CELL.height
		column, x = 0, CELL.inset
	end

	local function PlaceCell(cell)
		if not last and not board.headHeight then height = CELL.pad end
		local width = isPacked and CellWidth(cell) or math.floor(room / columns)
		cell:SetPoint('TOPLEFT', x, -height)
		cell:SetWidth(width)
		column = column + 1
		x = x + width + (isPacked and CELL.packGap or 0)
		if not isPacked and column == columns then EndLine() end
	end

	local function PlaceRow(row)
		EndLine()
		local isHead = row.kind == 'caption' or row.kind == 'header'
		stripes = isHead and 0 or stripes + 1
		row.stripe:SetShown(board.striped and stripes % 2 == 1)

		local indent = IndentOf(row.frame)
		row.frame:SetPoint('TOPLEFT', indent, -height)
		row.frame:SetWidth(board.panelWidth - indent)
		height = height + row.frame:GetHeight()
	end

	for _, row in ipairs(board.rows) do
		row.frame:SetShown(row.isMatch)
		if row.isMatch then
			row.frame:ClearAllPoints()
			if row.kind == 'cell' then PlaceCell(row.frame) else PlaceRow(row) end
			last = row
		end
	end
	EndLine()
	for index = lines + 1, #board.bands do board.bands[index]:Hide() end
	return last and last.kind == 'cell' and height + CELL.pad or height
end

function Board:Layout(y, query)
	self:Measure()
	if MatchRows(self, query) == 0 and query ~= '' then
		self.frame:Hide()
		return y
	end

	PlaceTools(self)
	local height = PlaceRows(self)
	if self.drag then PaintGroups(self.drag) end
	return self:Place(y, height)
end

local Grid = setmetatable({ headHeight = GRID.head }, { __index = Section })
Grid.__index = Grid

function Grid:AddGroup(label)
	local row = Section.AddRow(self, '')
	row:SetHeight(GRID.group)
	self.window:Fill(row, 'gridGroup', 'BACKGROUND', 1):SetAllPoints()
	self.kit.Text(row, label:upper(), 10, 'muted', nil, 'title'):SetPoint('LEFT', GRID.pad, 0)
	return row
end

local function ToolCell(kit, tools, after, align)
	return { build = function(row, x, cellWidth)
		local controls = {}
		local total = -GRID.gap
		for index, tool in ipairs(tools) do
			local control = kit.Tool(row, tool, after)
			if Layout.ToolSlot(tool) == 'input' then control:SetWidth(cellWidth) end
			controls[index] = control
			total = total + control:GetWidth() + GRID.gap
		end

		if align == 'CENTER' then
			x = x + math.floor((cellWidth - total) / 2)
		elseif align == 'RIGHT' then
			x = x + cellWidth - total
		end
		for _, control in ipairs(controls) do
			control:SetPoint('LEFT', x, 0)
			x = x + control:GetWidth() + GRID.gap
		end
	end }
end

function Grid:AddTools(name, sub, tools, after)
	local bySlot = {}
	for _, tool in ipairs((Layout.ToolsInOrder(tools))) do
		local slot = Layout.ToolSlot(tool)
		bySlot[slot] = bySlot[slot] or {}
		table.insert(bySlot[slot], tool)
	end

	local cells = {}
	for index, column in ipairs(self.columns) do
		if column.slot == 'name' then
			cells[index] = { text = name, tip = sub }
		elseif column.slot == 'sub' then
			cells[index] = { text = sub or '', role = 'muted', tip = sub }
		else
			cells[index] = ToolCell(self.kit, bySlot[column.slot] or {}, after, column.align)
		end
	end
	return self:AddLine(cells, name .. ' ' .. (sub or ''))
end

-- looks like text, but you can select it to copy. typing puts it right back
local function CopyCell(kit, row, x, width, text)
	local box = CreateFrame('Frame', nil, row)
	box:SetSize(width, GRID.box)
	box:SetPoint('LEFT', x, 0)
	kit.Box(box, 'textbox', 'inputEdge')

	local edit = kit.EditBox(box)
	edit:SetPoint('LEFT', GRID.pad, 0)
	edit:SetPoint('RIGHT', -GRID.pad, 0)
	edit:SetHeight(GRID.box)
	edit:SetText(text)
	edit:SetScript('OnTextChanged', function(_, userInput)
		if userInput then edit:SetText(text) end
	end)
	edit:SetScript('OnEnterPressed', edit.ClearFocus)
	edit:SetScript('OnEscapePressed', edit.ClearFocus)
	edit:SetScript('OnEditFocusGained', function() edit:HighlightText() end)
	edit:SetScript('OnEditFocusLost', function() edit:HighlightText(0, 0) end)
	kit.ClickToType(box, edit)
end

local function TextCell(kit, row, column, cell)
	local label = kit.Text(row, cell.text, 12, cell.role or 'text', column.width - GRID.pad * 2)
	label:SetPoint('LEFT', column.x + GRID.pad, 0)
	label:SetJustifyH(column.align)
	label:SetWordWrap(false)

	local hover = CreateFrame('Frame', nil, row)
	hover:SetPoint('TOPLEFT', column.x, 0)
	hover:SetPoint('BOTTOMLEFT', column.x, 0)
	hover:SetWidth(column.width)
	Layout.RowTip(hover, function() return cell.tip or label:IsTruncated() and cell.text end)
end

function Grid:AddLine(cells, search)
	local row = Section.AddRow(self, search)
	row:SetHeight(self.rowHeight)
	for index, cell in ipairs(cells) do
		local column = self.columns[index]
		local x, width = column.x + GRID.pad, column.width - GRID.pad * 2
		if type(cell) ~= 'table' then
			TextCell(self.kit, row, column, { text = cell })
		elseif cell.build then
			cell.build(row, x, width)
		elseif cell.copy then
			CopyCell(self.kit, row, x, width, cell.copy)
		else
			TextCell(self.kit, row, column, cell)
		end
	end
	return row
end

local function GridHead(grid)
	local head = grid.window:Fill(grid.panel, 'gridHead', 'BACKGROUND', 1)
	head:SetPoint('TOPLEFT')
	head:SetPoint('TOPRIGHT')
	head:SetHeight(GRID.head)

	local underline = grid.window:Fill(grid.panel, 'rule', 'ARTWORK')
	underline:SetPoint('TOPLEFT', 0, -(GRID.head - 1))
	underline:SetPoint('TOPRIGHT', 0, -(GRID.head - 1))
	Widget.HairlineHeight(underline)
end

local function GridColumn(grid, spec, x)
	local width = spec.width or (grid.panelWidth - x)
	local align = spec.align or (spec.slot == 'swatch' and 'RIGHT' or 'LEFT')
	local title = grid.kit.Text(grid.panel, spec.title, 12, 'text', width - GRID.pad * 2, 'title')
	title:SetPoint('LEFT', grid.panel, 'TOPLEFT', x + GRID.pad, -GRID.head / 2)
	title:SetJustifyH(align)
	title:SetWordWrap(false)
	if x > 0 then VerticalLine(grid.window, grid.panel, 'rule', x, 0) end
	return { x = x, width = width, align = align, slot = spec.slot }
end

Layout.ExtendKit(function(kit)
	function kit.Board(parent, width, spec)
		local board = setmetatable(kit.Section(parent, width, spec), Board)
		board.compact = spec.compact
		board.striped = spec.striped ~= false
		board.compactRow = spec.compactRow or ROW.compact
		board.dragRow = spec.dragRow or (spec.compact and board.compactRow or ROW.height)
		board.bands = {}
		return board
	end

	function kit.Grid(parent, width, spec)
		local grid = setmetatable(kit.Section(parent, width, { title = spec.title, description = spec.description }), Grid)
		grid.rowHeight = spec.rowHeight or GRID.row
		grid.columns = {}
		GridHead(grid)

		local x = 0
		for index, columnSpec in ipairs(spec.columns) do
			local column = GridColumn(grid, columnSpec, x)
			grid.columns[index] = column
			x = x + column.width
		end
		return grid
	end
end)
