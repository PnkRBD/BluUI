local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Motion = BUILib.Motion
local Widget = BUILib.Widget

local TOOL_GAP = 12
local GROUP_GAP = 8
local TOGGLE_SIZE = 22
local SWATCH_SIZE = 18
local CONTROL_HEIGHT = 30
local CONTROL_WIDTH = 200
local COMPACT_SLIDER = 224
local MENU_WIDTH = 150
local COLOR_BOX = { width = 200, swatch = 20, pad = 5, gap = 8 }
local CHOICE = { inset = 3, slideTime = 0.18 }
local POPOVER = { width = 360, pad = 16, row = 34, separator = 6, title = 24, titleFont = 11, drop = 4, dot = 8, labelGap = 16 }

local SLOT_ORDER = { 'box', 'erase', 'switch', 'icon', 'button', 'menu', 'slider', 'input', 'swatch' }
local ALIGNED = { box = true, erase = true, switch = true }
local KIND_SLOTS = { options = 'icon', custom = 'menu', colorbox = 'box', choice = 'box' }

-- same order on every row, icons not listed sit between the T and the cog
local ICON_ORDER = { location = 1, resize = 2, text = 3, cog = 5, eye = 6, x = 7 }
local OTHER_ICONS = 4
-- same icon, same name, whatever row it's on
local ICON_NAMES = { location = 'Position', resize = 'Size', text = 'Text', cog = 'Options', pencil = 'Rename', sound = 'Sound' }

local open

local function Kind(tool)
	if tool.kind then return tool.kind end
	if tool.build then return 'custom' end
	if tool.options then return 'options' end
	if tool.text then return 'button' end
	if tool.entries then return 'menu' end
	if tool.min or tool.range then return 'slider' end
	if tool.onClick then return 'icon' end
	if tool.icon then return 'toggle' end
	return 'switch'
end

function Layout.ToolSlot(tool)
	local kind = Kind(tool)
	return tool.slot or KIND_SLOTS[kind] or kind
end

local function IconPlace(tool)
	local icon = tool.icon or tool.options and 'cog'
	return ICON_ORDER[icon] or OTHER_ICONS
end

function Layout.ToolsInOrder(tools)
	local sorted, given = {}, {}
	for index, tool in ipairs(tools) do
		sorted[index] = tool
		given[tool] = index
	end

	table.sort(sorted, function(first, second)
		local firstPlace, secondPlace = IconPlace(first), IconPlace(second)
		if firstPlace ~= secondPlace then return firstPlace < secondPlace end
		return given[first] < given[second]
	end)
	return sorted, given
end

local function EntryText(entries, value)
	for _, entry in ipairs(entries) do
		if entry.value == value then return entry.text end
	end
	return value
end

local function PaintSwatch(swatch, tool)
	local red, green, blue, alpha = tool.get()
	swatch.fill:SetVertexColor(red, green, blue, tool.opacity and alpha or 1)
end

local function IsOverPopover(frame, anchor)
	return frame:IsMouseOver() or anchor:IsMouseOver() or Controls.ContextMenuIsMouseOver() or Controls.ColorPickerIsMouseOver()
end

local function CloseOpen()
	if open then Widget.HideMenuAnimated(open) end
	open = nil
end

-- the click that opened it doesn't count as a click next to it
local function WatchClicks(frame, anchor, spec)
	local isArmed
	frame:SetScript('OnUpdate', function()
		if not isArmed then
			isArmed = not Controls.MouseDown()
		elseif Controls.MouseDown() and not IsOverPopover(frame, anchor) then
			CloseOpen()
		end
	end)

	frame:SetScript('OnShow', function()
		if spec.onShow then spec.onShow(frame) end
		isArmed = not Controls.MouseDown()
	end)
	frame:SetScript('OnHide', function()
		frame:Hide()
		if open == frame then open = nil end
		if spec.onHide then spec.onHide() end
	end)
	anchor:HookScript('OnHide', function()
		if open == frame then frame:Hide() end
	end)
end

local function PopoverFrame(kit, window, anchor, fromLeft)
	local frame = CreateFrame('Frame', nil, window.frame)
	frame._paintOwner = anchor
	frame:SetFrameStrata(BUILib.GetPopupStrata())
	frame:SetFrameLevel(BUILib.GetPopupLevel())
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	frame:SetScript('OnMouseWheel', nop)
	-- not the page colour, that one is glass and the rows show through
	kit.Box(frame, 'input', 'inputEdge')

	local side = fromLeft and 'LEFT' or 'RIGHT'
	frame:SetPoint('TOP' .. side, anchor, 'BOTTOM' .. side, 0, -POPOVER.drop)
	frame:Hide()
	return frame
end

local function PopoverTitle(kit, frame, text)
	local caption = CreateFrame('Frame', nil, frame)
	caption:SetPoint('TOPLEFT', POPOVER.pad, -POPOVER.pad)
	caption:SetPoint('TOPRIGHT', -POPOVER.pad, -POPOVER.pad)
	caption:SetHeight(POPOVER.titleFont)
	local title = kit.Text(caption, text:upper(), POPOVER.titleFont, 'text', nil, 'title')
	title:SetPoint('LEFT')
	kit.CaptionLine(caption, title):SetPoint('RIGHT')
end

local function PopoverSeparator(kit, frame, y)
	local rule = kit.DottedRule(frame)
	rule:SetPoint('TOPLEFT', POPOVER.pad, -y)
	rule:SetPoint('TOPRIGHT', -POPOVER.pad, -y)
end

-- tip is for why it's off
local function GreyOut(window, spec, parent, frame)
	local blocker = Layout.DisableWhen(window, spec.disabled, parent, { frame })
	blocker:SetAllPoints(frame)
	Layout.RowTip(blocker, spec.disabledTip)
end

-- hands back the row and how wide it wants to be
local function OptionRow(kit, window, frame, option, after)
	local row = CreateFrame('Frame', nil, frame)
	local control = kit.Tool(row, option, after, true)
	control:SetPoint('RIGHT')

	local leftmost, room = control, control:GetWidth()
	if option.color then
		leftmost = kit.Disc(row, POPOVER.dot, option.color)
		leftmost:SetPoint('RIGHT', control, 'LEFT', -POPOVER.labelGap, 0)
		room = room + POPOVER.labelGap + POPOVER.dot
	end

	local label = kit.Text(row, option.label, 12, 'text')
	label:SetPoint('LEFT')
	label:SetPoint('RIGHT', leftmost, 'LEFT', -POPOVER.labelGap, 0)
	label:SetWordWrap(false)
	-- label is the longest it gets then, that's what the box is sized for
	if option.labelNow then kit.Bind(row, function() label:SetText(option.labelNow()) end) end
	Layout.RowTip(row, option.tip)
	if option.disabled then GreyOut(window, option, row, row) end
	return row, math.ceil(label:GetUnboundedStringWidth()) + POPOVER.labelGap + room
end

local function BuildPopover(kit, window, anchor, spec, after)
	local frame = PopoverFrame(kit, window, anchor, spec.fromLeft)
	local width = (spec.width or POPOVER.width) - POPOVER.pad * 2
	local y = POPOVER.pad
	if spec.title then
		PopoverTitle(kit, frame, spec.title)
		y = y + POPOVER.title
	end

	local rows = {}
	-- with a build of its own the options are only there for the search
	for index, option in ipairs(not spec.build and spec.options or {}) do
		if option.separator then
			PopoverSeparator(kit, frame, y + POPOVER.separator)
			y = y + POPOVER.separator * 2
		end

		local row, wanted = OptionRow(kit, window, frame, option, after)
		row:SetPoint('TOPLEFT', POPOVER.pad, -y)
		rows[index] = row
		width = math.max(width, wanted)
		y = y + POPOVER.row
	end
	for _, row in ipairs(rows) do row:SetSize(width, POPOVER.row) end

	frame:SetWidth(width + POPOVER.pad * 2)
	if spec.build then
		spec.build(frame, POPOVER.pad, y, width)
	else
		frame:SetHeight(y - (POPOVER.row - CONTROL_HEIGHT) / 2 + POPOVER.pad)
	end
	WatchClicks(frame, anchor, spec)
	return frame
end

local function ChoiceHalf(kit, box, choice, x, width)
	local half = CreateFrame('Button', nil, box)
	half:SetFrameLevel(box:GetFrameLevel() + 2)
	half:SetPoint('TOPLEFT', x, 0)
	half:SetSize(width, CONTROL_HEIGHT)
	half.value = choice.value
	half.fillX = x + CHOICE.inset
	half.label = kit.Text(half, choice.text, 11, 'muted', nil, 'control')
	BUILib.KeepPlain(half.label)
	half.label:SetPoint('CENTER')
	return half
end

-- for two named things, plain on and off is always kit.Switch
local function Choice(kit, window, parent, tool, Set)
	local halfWidth = tool.width / 2
	local box = CreateFrame('Frame', nil, parent)
	box:SetSize(tool.width, CONTROL_HEIGHT)
	kit.Box(box, 'input', 'inputEdge')

	local fill = CreateFrame('Frame', nil, box)
	fill:SetFrameLevel(box:GetFrameLevel() + 1)
	fill:SetSize(halfWidth - CHOICE.inset * 2, CONTROL_HEIGHT - CHOICE.inset * 2)
	fill:SetPoint('TOPLEFT', CHOICE.inset, -CHOICE.inset)
	kit.Fill(fill, 'text', 'ARTWORK'):SetAllPoints()

	local halves = {}

	-- the text turns dark once the slider is mostly under it
	local function PaintHalf(half)
		local _, _, _, x = fill:GetPoint(1)
		if math.abs(x - half.fillX) < halfWidth / 2 then
			window:Paint(half.label, 'card')
		else
			window:Paint(half.label, half:IsMouseOver() and 'text' or 'muted')
		end
	end

	local function PaintHalves()
		for _, half in ipairs(halves) do PaintHalf(half) end
	end

	for index, choice in ipairs(tool.choices) do
		local half = ChoiceHalf(kit, box, choice, (index - 1) * halfWidth, halfWidth)
		half:SetScript('OnEnter', PaintHalf)
		half:SetScript('OnLeave', PaintHalf)
		half:SetScript('OnClick', function()
			if (tool.get() == true) ~= half.value then Set(half.value) end
		end)
		halves[index] = half
	end

	local slideTime = 0
	kit.Bind(box, function()
		local isOn = tool.get() == true
		for _, half in ipairs(halves) do
			if half.value == isOn then
				Motion.To(fill, 'x', half.fillX, slideTime, { easing = Motion.Ease.outCubic, onUpdate = PaintHalves, onComplete = PaintHalves })
			end
		end
		slideTime = CHOICE.slideTime
		PaintHalves()
	end)
	return box
end

Layout.ExtendKit(function(kit, window)
	local function Setter(tool, after)
		return function(...)
			tool.set(...)
			if after then after() end
		end
	end

	local function RepaintingSetter(tool, after)
		local Set = Setter(tool, after)
		return function(...)
			Set(...)
			window:Repaint()
		end
	end

	local function ColorPicker(tool, after)
		local Set = RepaintingSetter(tool, after)
		return function(anchor)
			local red, green, blue, alpha = tool.get()
			Controls.OpenColorPicker({
				r = red, g = green, b = blue, a = alpha, hasOpacity = tool.opacity == true, anchorTo = anchor,
				callback = function(newRed, newGreen, newBlue, newAlpha, isCancelled)
					if isCancelled then
						Set(red, green, blue, alpha)
					else
						Set(newRed, newGreen, newBlue, newAlpha)
					end
				end,
			})
		end
	end

	function kit.Menu(parent, width, tool, after)
		local Set = RepaintingSetter(tool, after)
		local dropdown = kit.Dropdown(parent, width, function()
			local current = tool.get()
			local items = {}
			for index, entry in ipairs(tool.entries) do
				items[index] = { title = entry.title, text = entry.text, fontPath = entry.fontPath, checked = entry.value == current, callback = function() Set(entry.value) end }
			end
			return items
		end, tool.listWidth)
		kit.Bind(dropdown, function() dropdown.label:SetText(EntryText(tool.entries, tool.get())) end)
		return dropdown
	end

	function kit.ColorSwatch(parent, tool, after)
		local swatch = kit.Swatch(parent, SWATCH_SIZE, ColorPicker(tool, after))
		Layout.RowTip(swatch, tool.tooltip)
		kit.Bind(swatch, function() PaintSwatch(swatch, tool) end)
		return swatch
	end

	local function ColorBox(parent, tool, after)
		local box = CreateFrame('Button', nil, parent)
		box:SetSize(COLOR_BOX.width, CONTROL_HEIGHT)
		box:SetScript('OnClick', ColorPicker(tool, after))
		kit.Box(box, 'input', 'inputEdge')
		kit.Hover(box)
		Layout.RowTip(box, tool.tooltip)

		local swatch = kit.Swatch(box, COLOR_BOX.swatch)
		swatch:EnableMouse(false)
		swatch:SetPoint('LEFT', COLOR_BOX.pad, 0)
		local code = kit.Text(box, '', 12, 'text', nil, 'control')
		code:SetPoint('LEFT', swatch, 'RIGHT', COLOR_BOX.gap, 0)
		kit.Glyph(box, 'dropdown', 9, 'muted'):SetPoint('RIGHT', -12, 0)

		kit.Bind(box, function()
			PaintSwatch(swatch, tool)
			code:SetText(Layout.HexColor(tool.get()))
		end)
		return box
	end

	local function Toggle(parent, tool)
		local toggle = Widget.Unwrap(Controls.IconToggle(parent, tool.get(), RepaintingSetter(tool), {
			texture = BUILib.GetLibMedia(tool.icon), tooltip = tool.tooltip, size = TOGGLE_SIZE, iconSize = Layout.TOOL_GLYPH,
		}))
		window:Bind(toggle, function() toggle:SetValue(tool.get()) end)
		return toggle
	end

	function kit.Popover(anchor, spec, after)
		local isShown = anchor.popover and anchor.popover:IsShown()
		CloseOpen()
		if isShown then return end

		anchor.popover = anchor.popover or BuildPopover(kit, window, anchor, spec, after)
		open = anchor.popover
		Widget.HideTip()
		window:Repaint()
		Widget.ShowMenuAnimated(open)
	end

	local byKind = { colorbox = ColorBox, swatch = kit.ColorSwatch, toggle = Toggle }

	function byKind.custom(parent, tool)
		return tool.build(parent)
	end

	function byKind.options(parent, tool, after)
		local icon = tool.icon or 'cog'
		local button
		button = kit.IconButton(parent, icon, ICON_NAMES[icon] or tool.tooltip, function() kit.Popover(button, tool, after) end, tool.hover, tool.size)
		return button
	end

	function byKind.icon(parent, tool)
		return kit.IconButton(parent, tool.icon, tool.tooltip, tool.onClick, tool.hover, tool.size)
	end

	function byKind.button(parent, tool)
		local button = kit.Button(parent, tool.text, tool.style, tool.onClick, tool.icon)
		Layout.RowTip(button, tool.tooltip)
		return button
	end

	function byKind.menu(parent, tool, after)
		return kit.Menu(parent, tool.width or MENU_WIDTH, tool, after)
	end

	function byKind.choice(parent, tool, after)
		return Choice(kit, window, parent, tool, RepaintingSetter(tool, after))
	end

	function byKind.slider(parent, tool, after, isCompact)
		isCompact = isCompact or tool.compact
		local width = tool.width or (isCompact and COMPACT_SLIDER or CONTROL_WIDTH)
		return kit.Slider(parent, width, { min = tool.min, max = tool.max, range = tool.range, step = tool.step, get = tool.get, set = Setter(tool, after), compact = isCompact })
	end

	function byKind.input(parent, tool, after)
		return kit.Input(parent, tool.width or CONTROL_WIDTH, { placeholder = tool.placeholder, square = tool.square, get = tool.get, set = Setter(tool, after) })
	end

	function byKind.switch(parent, tool, after)
		return kit.Switch(parent, tool.get, RepaintingSetter(tool, after))
	end

	function kit.Tool(parent, tool, after, isCompact)
		return byKind[Kind(tool)](parent, tool, after, isCompact)
	end

	function kit.Tools(row, tools, after)
		local sorted, given = Layout.ToolsInOrder(tools)
		local controls, groups, widths = {}, {}, {}
		for _, tool in ipairs(sorted) do
			local control = kit.Tool(row, tool, after)
			-- a column per icon left holes in the rows, so they all go together
			local slot = Layout.ToolSlot(tool)
			if slot == 'toggle' then slot = 'icon' end
			if tool.disabled and tool.disabled ~= tools.disabled then GreyOut(window, tool, row, control) end
			controls[tool.key or given[tool]] = control
			groups[slot] = groups[slot] or {}
			table.insert(groups[slot], control)
			widths[slot] = (widths[slot] and widths[slot] + GROUP_GAP or 0) + control:GetWidth()
		end

		-- right to left, slots has how wide the lined up ones are on the whole board
		local function Place(slots)
			local used = 0
			for _, slot in ipairs(SLOT_ORDER) do
				local group = groups[slot]
				local width = group and (not ALIGNED[slot] and widths[slot] or slots[slot])
				if width then
					local right = -kit.ROW_INSET - used
					for index = #group, 1, -1 do
						group[index]:ClearAllPoints()
						group[index]:SetPoint('RIGHT', right, 0)
						right = right - group[index]:GetWidth() - GROUP_GAP
					end
					used = used + width + TOOL_GAP
				end
			end
			return used
		end

		return { controls = controls, widths = widths, Place = Place }
	end
end)
