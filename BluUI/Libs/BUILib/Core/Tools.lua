local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget
local Motion = BUILib.Motion

local TOOL_GAP = 12
local GROUP_GAP = 8
local SLOT_ORDER = { 'box', 'erase', 'switch', 'toggle', 'position', 'reset', 'settings', 'text', 'icon', 'button', 'menu', 'slider', 'input', 'swatch' }
local ALIGNED = { box = true, erase = true, switch = true, toggle = true, position = true, reset = true, settings = true, text = true }
local BOX_KINDS = { colorbox = true, barslider = true, onoff = true }
local BOX_WIDTH = 200
local BOX_SWATCH = 20
local BOX_PAD = 5
local BOX_INSET = 2
local BAR_FILL_ALPHA = 0.35
local ON_OFF = { { value = false, text = 'Off' }, { value = true, text = 'On' } }
local SLIDE_TIME = 0.18
local MENU_WIDTH = 150
local SWATCH_SIZE = 18
local CONTROL_HEIGHT = 30
local POP_WIDTH = 360
local POP_PAD = 16
local POP_ROW = 34
local POP_GROUP = 12
local POP_TITLE = 24
local POP_CONTROL = 200
local POP_SLIDER = 224
local POP_RADIUS = 8
local POP_OFFSET = 4
local POP_DOT = 8
local LABEL_GAP = 16

local active

local function Close()
	if active and active:IsShown() then Widget.HideMenuAnimated(active) end
	active = nil
end

local function Named(entries, value)
	for _, entry in ipairs(entries) do
		if entry.value == value then return entry.text end
	end
	return value
end

local function Kind(tool)
	if tool.kind then return tool.kind end
	if tool.build then return 'custom' end
	if tool.options then return 'options' end
	if tool.text then return 'button' end
	if tool.entries then return 'menu' end
	if tool.min then return 'slider' end
	if tool.onClick then return 'icon' end
	if tool.icon then return 'toggle' end
	return 'switch'
end

local function Slot(tool)
	if tool.slot then return tool.slot end
	local kind = Kind(tool)
	if kind == 'options' then return 'icon' end
	if kind == 'custom' then return 'menu' end
	if BOX_KINDS[kind] then return 'box' end
	return kind
end

local function Hex(red, green, blue)
	return ('#%02X%02X%02X'):format(math.floor(red * 255 + 0.5), math.floor(green * 255 + 0.5), math.floor(blue * 255 + 0.5))
end
Layout.ToolSlot = Slot

local function OverPopup(frame, anchor)
	return frame:IsMouseOver() or anchor:IsMouseOver() or Controls.ContextMenuIsMouseOver() or Controls.ColorPickerIsMouseOver()
end

Layout.TableKitExtensions[#Layout.TableKitExtensions + 1] = function(kit, window)
	local function Changed(tool, after, repaint)
		return function(value)
			tool.set(value)
			if after then after() end
			if repaint then window:Repaint() end
		end
	end

	function kit.Menu(parent, width, tool, after)
		local dropdown = kit.Dropdown(parent, width, function()
			local current = tool.get()
			local items = {}
			for _, entry in ipairs(tool.entries) do
				items[#items + 1] = { title = entry.title, text = entry.text, checked = entry.value == current, callback = function()
					tool.set(entry.value)
					if after then after() end
					window:Repaint()
				end }
			end
			return items
		end)
		kit.Bind(dropdown, function() dropdown.label:SetText(Named(tool.entries, tool.get())) end)
		return dropdown
	end

	local function PickColor(anchor, tool, after)
		local red, green, blue, alpha = tool.get()
		Controls.OpenColorPicker({
			r = red, g = green, b = blue, a = alpha, hasOpacity = tool.opacity == true, anchorTo = anchor,
			callback = function(newRed, newGreen, newBlue, newAlpha, cancelled)
				if cancelled then tool.set(red, green, blue, alpha) else tool.set(newRed, newGreen, newBlue, newAlpha) end
				if after then after() end
				window:Repaint()
			end,
		})
	end

	function kit.ColorSwatch(parent, tool, after)
		local swatch = kit.Swatch(parent, SWATCH_SIZE, function(self) PickColor(self, tool, after) end)
		if tool.tooltip then
			swatch:SetScript('OnEnter', function(self) Widget.ShowTip(self, tool.tooltip) end)
			swatch:SetScript('OnLeave', Widget.HideTip)
		end
		kit.Bind(swatch, function()
			local red, green, blue, alpha = tool.get()
			swatch.fill:SetVertexColor(red, green, blue, tool.opacity and alpha or 1)
		end)
		return swatch
	end

	local function ControlBox(parent, frameType)
		local box = CreateFrame(frameType or 'Frame', nil, parent)
		box:SetSize(BOX_WIDTH, CONTROL_HEIGHT)
		kit.Box(box, 'input', 'inputEdge')
		return box
	end

	function kit.ColorBox(parent, tool, after)
		local box = ControlBox(parent, 'Button')
		kit.Hover(box)
		local swatch = kit.Swatch(box, BOX_SWATCH)
		swatch:EnableMouse(false)
		swatch:SetPoint('LEFT', BOX_PAD, 0)
		local code = kit.Text(box, '', 12, 'text', nil, 'control')
		code:SetPoint('LEFT', swatch, 'RIGHT', 8, 0)
		kit.Glyph(box, 'dropdown', 9, 'muted'):SetPoint('RIGHT', -12, 0)
		box:SetScript('OnClick', function(self) PickColor(self, tool, after) end)
		if tool.tooltip then
			box:HookScript('OnEnter', function(self) Widget.ShowTip(self, tool.tooltip) end)
			box:HookScript('OnLeave', Widget.HideTip)
		end
		kit.Bind(box, function()
			local red, green, blue, alpha = tool.get()
			swatch.fill:SetVertexColor(red, green, blue, tool.opacity and alpha or 1)
			code:SetText(Hex(red, green, blue))
		end)
		return box
	end

	function kit.BarSlider(parent, tool, after)
		local box = ControlBox(parent)
		local step = tool.step or 1
		local set = Changed(tool, after)
		local slider = CreateFrame('Slider', nil, box)
		slider:SetAllPoints()
		slider:SetOrientation('HORIZONTAL')
		slider:SetMinMaxValues(tool.min, tool.max)
		slider:SetValueStep(step)
		slider:SetObeyStepOnDrag(true)
		slider:SetThumbTexture(Widget.WHITE)
		local thumb = slider:GetThumbTexture()
		thumb:SetSize(2, CONTROL_HEIGHT - 2)
		thumb:SetDrawLayer('OVERLAY')
		window:Paint(thumb, 'text')
		local fill = kit.Fill(slider, 'accent', 'ARTWORK')
		fill:SetPoint('LEFT', 1, 0)
		fill:SetPoint('RIGHT', thumb, 'CENTER')
		fill:SetHeight(CONTROL_HEIGHT - 2)
		fill:SetAlpha(BAR_FILL_ALPHA)
		local readout = CreateFrame('Frame', nil, box)
		readout:SetAllPoints()
		readout:SetFrameLevel(slider:GetFrameLevel() + 2)
		local number = kit.Text(readout, '', 12, 'text', nil, 'control')
		local fontPath, fontSize = number:GetFont()
		BUILib.WriteFont(number, fontPath, fontSize, 'OUTLINE')
		number:SetPoint('RIGHT', -(BOX_PAD + 6), 0)
		local function Snap(value)
			local snapped = tool.min + math.floor((value - tool.min) / step + 0.5) * step
			return math.max(tool.min, math.min(tool.max, snapped))
		end
		local function Show(value)
			number:SetText(step >= 1 and ('%d'):format(value) or ('%.2f'):format(value))
		end
		local holding = false
		slider:SetScript('OnValueChanged', function(_, value, userInput)
			if holding then return end
			value = Snap(value)
			Show(value)
			if userInput then set(value) end
		end)
		if tool.tooltip then
			slider:SetScript('OnEnter', function(self) Widget.ShowTip(self, tool.tooltip) end)
			slider:SetScript('OnLeave', Widget.HideTip)
		end
		kit.Bind(box, function()
			local value = Snap(tool.get())
			holding = true
			slider:SetValue(value)
			holding = false
			Show(value)
		end)
		return box
	end

	function kit.OnOff(parent, tool, after)
		local width = tool.width or BOX_WIDTH
		local box = ControlBox(parent)
		box:SetWidth(width)
		local set = Changed(tool, after, true)
		local halfWidth = (width - BOX_INSET * 2) / 2
		local fill = CreateFrame('Frame', nil, box)
		fill:SetFrameLevel(box:GetFrameLevel() + 1)
		fill:SetSize(halfWidth, CONTROL_HEIGHT - BOX_INSET * 2)
		fill:SetPoint('TOPLEFT', BOX_INSET, -BOX_INSET)
		kit.Fill(fill, 'text', 'ARTWORK'):SetAllPoints()
		local halves = {}
		local function PickedHalf()
			local current = tool.get() == true
			for _, half in ipairs(halves) do
				if half.value == current then return half end
			end
		end
		local function Covered(half)
			local _, _, _, x = fill:GetPoint(1)
			return math.abs(x - half.offset) < halfWidth / 2
		end
		local function PaintHalf(half)
			if Covered(half) then
				window:Paint(half.label, 'card')
			else
				window:Paint(half.label, half:IsMouseOver() and 'text' or 'muted')
			end
		end
		local function PaintHalves()
			for _, half in ipairs(halves) do PaintHalf(half) end
		end
		for index, choice in ipairs(tool.choices or ON_OFF) do
			local half = CreateFrame('Button', nil, box)
			half:SetFrameLevel(box:GetFrameLevel() + 2)
			half.offset = BOX_INSET + (index - 1) * halfWidth
			half:SetPoint('TOPLEFT', half.offset, -BOX_INSET)
			half:SetSize(halfWidth, CONTROL_HEIGHT - BOX_INSET * 2)
			half.value = choice.value
			half.label = kit.Text(half, choice.text, 12, 'muted', nil, 'control')
			half.label:SetPoint('CENTER')
			half:SetScript('OnClick', function()
				if (tool.get() == true) ~= choice.value then set(choice.value) end
			end)
			half:SetScript('OnEnter', PaintHalf)
			half:SetScript('OnLeave', PaintHalf)
			halves[index] = half
		end
		local placed = false
		kit.Bind(box, function()
			local picked = PickedHalf()
			if not picked then return end
			local duration = placed and SLIDE_TIME or 0
			placed = true
			Motion.To(fill, 'x', picked.offset, duration, { easing = Motion.Ease.outCubic, onUpdate = PaintHalves, onComplete = PaintHalves })
			PaintHalves()
		end)
		return box
	end

	local function BuildPopover(anchor, spec, after)
		local frame = CreateFrame('Frame', nil, window.frame)
		frame._paintOwner = anchor
		frame:SetFrameStrata(BUILib.GetPopupStrata())
		frame:SetFrameLevel(BUILib.GetPopupLevel())
		frame:SetClampedToScreen(true)
		frame:EnableMouse(true)
		frame:EnableMouseWheel(true)
		frame:SetScript('OnMouseWheel', function() end)
		frame:SetPoint('TOPRIGHT', anchor, 'BOTTOMRIGHT', 0, -POP_OFFSET)
		frame:Hide()
		local fill, edge = Widget.DrawCardShape(frame, POP_RADIUS, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, 0)
		window:Paint(fill, 'page')
		window:Paint(edge, 'edge')
		local width = spec.width or POP_WIDTH
		local y = POP_PAD
		if spec.title then
			kit.Text(frame, spec.title:upper(), 9, 'faint'):SetPoint('TOPLEFT', POP_PAD, -y)
			y = y + POP_TITLE
		end
		local rows = {}
		for _, option in ipairs(spec.options or {}) do
			if option.separator then
				y = y + POP_GROUP / 2
				local rule = kit.DottedRule(frame)
				rule:SetPoint('TOPLEFT', POP_PAD, -y)
				rule:SetPoint('TOPRIGHT', -POP_PAD, -y)
				y = y + POP_GROUP / 2
			end
			local row = CreateFrame('Frame', nil, frame)
			row:SetPoint('TOPLEFT', POP_PAD, -y)
			local control = kit.Tool(row, option, after, true)
			control:SetPoint('RIGHT')
			local leftmost, room = control, control:GetWidth()
			if option.color then
				local dot = kit.Disc(row, POP_DOT, option.color)
				dot:SetPoint('RIGHT', control, 'LEFT', -LABEL_GAP, 0)
				leftmost, room = dot, room + LABEL_GAP + POP_DOT
			end
			local label = kit.Text(row, option.label, 12, 'text')
			label:SetPoint('LEFT')
			label:SetPoint('RIGHT', leftmost, 'LEFT', -LABEL_GAP, 0)
			label:SetJustifyH('LEFT')
			label:SetWordWrap(false)
			width = math.max(width, math.ceil(label:GetUnboundedStringWidth()) + LABEL_GAP + room + POP_PAD * 2)
			if option.disabled then Layout.DisableWhen(window, option.disabled, row, { row }):SetAllPoints(row) end
			rows[#rows + 1] = row
			y = y + POP_ROW
		end
		for _, row in ipairs(rows) do row:SetSize(width - POP_PAD * 2, POP_ROW) end
		if spec.build then
			frame:SetWidth(width)
			spec.build(frame, POP_PAD, y, width - POP_PAD * 2)
		else
			frame:SetSize(width, y - (POP_ROW - CONTROL_HEIGHT) / 2 + POP_PAD)
		end
		local watcher = CreateFrame('Frame')
		frame:SetScript('OnShow', function(self)
			if spec.onShow then spec.onShow() end
			local armed = not (IsMouseButtonDown('LeftButton') or IsMouseButtonDown('RightButton'))
			watcher:SetScript('OnUpdate', function()
				local down = IsMouseButtonDown('LeftButton') or IsMouseButtonDown('RightButton')
				if not armed then
					armed = not down
				elseif down and not OverPopup(self, anchor) then
					Close()
				end
			end)
		end)
		frame:SetScript('OnHide', function(self)
			watcher:SetScript('OnUpdate', nil)
			if active == self then active = nil end
			if spec.onHide then spec.onHide() end
		end)
		anchor:HookScript('OnHide', function()
			if active == frame then frame:Hide() end
		end)
		return frame
	end

	function kit.Popover(anchor, spec, after)
		if anchor.popover and anchor.popover:IsShown() then
			Close()
			return
		end
		Close()
		anchor.popover = anchor.popover or BuildPopover(anchor, spec, after)
		active = anchor.popover
		window:Repaint()
		Widget.ShowMenuAnimated(active)
	end

	function kit.Tool(parent, tool, after, compact)
		local kind = Kind(tool)
		if kind == 'custom' then
			return tool.build(parent)
		elseif kind == 'options' then
			local button
			button = kit.IconButton(parent, tool.icon or 'cog', tool.tooltip, function() kit.Popover(button, tool, after) end, tool.hover, tool.size)
			return button
		elseif kind == 'icon' then
			return kit.IconButton(parent, tool.icon, tool.tooltip, tool.onClick, tool.hover, tool.size)
		elseif kind == 'toggle' then
			return kit.Toggle(parent, tool)
		elseif kind == 'button' then
			local button = kit.Button(parent, tool.text, tool.style, tool.onClick, tool.icon)
			if tool.tooltip then
				button:HookScript('OnEnter', function(self) Widget.ShowTip(self, tool.tooltip) end)
				button:HookScript('OnLeave', Widget.HideTip)
			end
			return button
		elseif kind == 'menu' then
			return kit.Menu(parent, tool.width or MENU_WIDTH, tool, after)
		elseif kind == 'swatch' then
			return kit.ColorSwatch(parent, tool, after)
		elseif kind == 'colorbox' then
			return kit.ColorBox(parent, tool, after)
		elseif kind == 'barslider' then
			return kit.BarSlider(parent, tool, after)
		elseif kind == 'onoff' then
			return kit.OnOff(parent, tool, after)
		elseif kind == 'slider' then
			return kit.Slider(parent, tool.width or (compact and POP_SLIDER or POP_CONTROL), { min = tool.min, max = tool.max, step = tool.step, get = tool.get, set = Changed(tool, after), compact = compact })
		elseif kind == 'input' then
			return kit.Input(parent, tool.width or POP_CONTROL, { placeholder = tool.placeholder, square = tool.square, get = tool.get, set = Changed(tool, after) })
		end
		return kit.Switch(parent, tool.get, Changed(tool, after, true))
	end

	function kit.Tools(row, tools, after)
		local controls, groups, widths = {}, {}, {}
		for index, tool in ipairs(tools) do
			local control = kit.Tool(row, tool, after)
			controls[tool.key or index] = control
			local slot = Slot(tool)
			local group = groups[slot] or {}
			groups[slot] = group
			group[#group + 1] = control
			widths[slot] = (widths[slot] and (widths[slot] + GROUP_GAP) or 0) + control:GetWidth()
		end
		local function Place(slots)
			local x, used = -kit.ROW_INSET, 0
			for _, slot in ipairs(SLOT_ORDER) do
				local width = widths[slot]
				if width and ALIGNED[slot] then width = slots[slot] end
				if width then
					local right = x
					for position = #(groups[slot] or {}), 1, -1 do
						local control = groups[slot][position]
						control:ClearAllPoints()
						control:SetPoint('RIGHT', right, 0)
						right = right - control:GetWidth() - GROUP_GAP
					end
					x = x - width - TOOL_GAP
					used = used + width + TOOL_GAP
				end
			end
			return used
		end
		return { controls = controls, widths = widths, Place = Place }
	end
end
