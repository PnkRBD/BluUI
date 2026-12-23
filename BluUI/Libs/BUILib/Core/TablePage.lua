local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget

Layout.ERASE_SIZE = 24

local PANEL_SHARE = 0.385
local LEFT_WIDTH = 300
local LEFT_GAP = 40
local AVATAR_X = 19
local NAME_X = 63
local SECTION_PAD = 32
local STACK_PAD = 24
local CAPTION_SIZE = 11
local CAPTION_LINE_GAP = 12
local ROW_GAP = 1
Layout.ROW_GAP = ROW_GAP
local TITLE_DROP = 2
local STACK_GAP = 20
local TABLE_HEAD = 36
local COLUMN_FONT = 11
local COLUMN_Y = 12
local ROW_HEIGHT = 58
local ROW_INSET = 20
local TITLE_LIFT = 7
local SUB_DROP = 7
local CONTROL_HEIGHT = 30
local TAB_HEIGHT = 30
local TAB_GAP = 40
local TABS_MARGIN = 8
local BUTTON_GAP = 10
local HEADER_GAP = 26
local PLAIN_TITLE = 24
local PLAIN_GAP = 12
local PLAIN_PREVIEW = 264
local BOTTOM_GAP = 24
local PREVIEW_GAP = 16
local PREVIEW_RADIUS = 8
local CHOICE_RING = 16
local CHOICE_RING_INSET = 14
local CHOICE_CHECK = 9
local INPUT_RADIUS = 4
local DISABLED_ALPHA = 0.35
local BLOCKER_LEVEL = 20
local SEARCH_WIDTH, SEARCH_HEIGHT = 224, 34
local SOLID_HOVER = { 1, 1, 1, 0.12 }
Layout.SOLID_HOVER = SOLID_HOVER
local SWITCH_WIDTH, SWITCH_HEIGHT = 40, 22
local SLIDER_KNOB = 12
local SLIDER_TRACK = 4
local SLIDER_GAP = 6
local SLIDER_STEP = 22
local SLIDER_BOX = 40
local COMPACT_HEIGHT = 20
local STEP_SIGN = 9
local TOGGLE_SIZE = 22
local TOOL_GLYPH = 14
Layout.TOOL_GLYPH = TOOL_GLYPH
local TOGGLE_GAP = 14
local TOGGLE_INSET = 20
local ENABLE_GAP = 12
local BUTTON_STYLES = {
	primary = { fill = 'accent', text = 'onAccent', solid = true },
	control = { text = 'text', outlined = true },
	secondary = { fill = 'secondary', text = 'secondaryText' },
	danger = { fill = 'secondary', text = 'danger' },
}

Layout.TableKitExtensions = {}

local function Hex(red, green, blue)
	return ('#%02X%02X%02X'):format(math.floor(red * 255 + 0.5), math.floor(green * 255 + 0.5), math.floor(blue * 255 + 0.5))
end
Layout.HexColor = Hex

local Section = {}
Section.__index = Section
Layout.TableSection = Section

function Section:AddRow(search)
	local row = CreateFrame('Frame', nil, self.panel)
	row:SetSize(self.panelWidth, ROW_HEIGHT)
	local stripe = self.window:Fill(row, 'panel')
	stripe:SetPoint('TOPLEFT')
	stripe:SetPoint('BOTTOMRIGHT')
	self.rows[#self.rows + 1] = { frame = row, stripe = stripe, search = search:lower() }
	return row
end

function Section:Layout(y, query)
	self:Measure()
	local shown, panelHeight = 0, self.headHeight or TABLE_HEAD
	for _, row in ipairs(self.rows) do
		local match = query == '' or row.search:find(query, 1, true) ~= nil
		row.frame:SetShown(match)
		if match then
			row.frame:ClearAllPoints()
			row.frame:SetPoint('TOPLEFT', 0, -panelHeight)
			shown = shown + 1
			row.stripe:SetShown(shown % 2 == 1)
			panelHeight = panelHeight + row.frame:GetHeight()
		end
	end
	if shown == 0 and query ~= '' then
		self.frame:Hide()
		return y
	end
	return self:Place(y, panelHeight)
end

function Section:SetLast(last)
	self.last = last
end

function Section:Place(y, panelHeight)
	self.panel:SetHeight(panelHeight)
	local tail = self.last and 0 or self.pad + 1
	local height = self.pad + math.max(self.leftHeight, self.panelTop - self.pad + panelHeight) + tail
	self.frame:ClearAllPoints()
	self.frame:SetPoint('TOPLEFT', 0, -y)
	self.frame:SetHeight(height)
	self.frame:Show()
	return y + height
end

function Layout.TableKit(window)
	local kit = { ROW_INSET = ROW_INSET, AVATAR_X = AVATAR_X, NAME_X = NAME_X }

	function kit.Bind(region, update) return window:Bind(region, update) end

	function kit.Text(parent, text, size, role, width, fontRole)
		local label = window:Text(parent, text, size, role, fontRole)
		label:SetJustifyH('LEFT')
		if width then
			label:SetWidth(width)
			label:SetWordWrap(true)
		end
		return label
	end

	function kit.Height(label)
		return math.ceil(label:GetStringHeight())
	end

	-- runs on from a title, whoever asks for it says where it stops
	function kit.CaptionLine(parent, label)
		local line = window:Fill(parent, 'captionLine', 'ARTWORK')
		line:SetPoint('LEFT', label, 'RIGHT', CAPTION_LINE_GAP, 0)
		Widget.HairlineHeight(line)
		return line
	end

	function kit.Glyph(parent, name, size, role, layer)
		local glyph = parent:CreateTexture(nil, layer or 'ARTWORK')
		Widget.SetGlyph(glyph, BUILib.GetLibMedia(name))
		glyph:SetSize(size, size)
		return window:Paint(glyph, role)
	end

	function kit.Disc(parent, size, role, layer, subLayer)
		local disc = parent:CreateTexture(nil, layer or 'ARTWORK', nil, subLayer or 0)
		disc:SetTexture(BUILib.GetLibMedia('smoothdisc'))
		disc:SetSize(size, size)
		if role then window:Paint(disc, role) end
		return disc
	end

	local function Overlay(button, solid)
		local overlay = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
		overlay:SetAllPoints()
		if solid then
			overlay:SetColorTexture(SOLID_HOVER[1], SOLID_HOVER[2], SOLID_HOVER[3], SOLID_HOVER[4])
		else
			overlay:SetTexture(Widget.WHITE)
			window:Paint(overlay, 'hover')
		end
		overlay:Hide()
		button:SetScript('OnEnter', function() overlay:Show() end)
		button:SetScript('OnLeave', function() overlay:Hide() end)
	end
	kit.Hover = Overlay

	function kit.Fill(parent, role, layer, subLayer)
		return window:Fill(parent, role, layer, subLayer)
	end

	function kit.Switch(parent, get, set)
		local switch = Widget.Unwrap(Controls.SwitchToggle(parent, get(), set, SWITCH_WIDTH, SWITCH_HEIGHT))
		local function Refresh() switch:SetValue(get()) end
		window:Bind(switch, Refresh)
		switch.Refresh = Refresh
		return switch
	end

	local function Stepper(parent, plus)
		local button = CreateFrame('Button', nil, parent)
		button:SetSize(SLIDER_STEP, SLIDER_STEP)
		window:Fill(button, 'secondary'):SetAllPoints()
		Overlay(button)
		local sign = kit.Glyph(button, plus and 'plus' or 'minus', STEP_SIGN, 'secondaryText')
		sign:SetPoint('CENTER')
		local function Rest(self)
			sign:SetPoint('CENTER')
			window:Paint(sign, self:IsMouseOver() and 'text' or 'secondaryText')
		end
		button:HookScript('OnEnter', Rest)
		button:HookScript('OnLeave', Rest)
		button:SetScript('OnMouseDown', function()
			sign:SetPoint('CENTER', 0, -1)
			window:Paint(sign, 'accent')
		end)
		button:SetScript('OnMouseUp', Rest)
		return button
	end

	function kit.Slider(parent, width, spec)
		local compact = spec.compact
		local height = compact and COMPACT_HEIGHT or CONTROL_HEIGHT
		local frame = CreateFrame('Frame', nil, parent)
		frame:SetSize(width, height)
		local step = spec.step or 1
		local decimals, unit = 0, step
		while math.abs(unit - math.floor(unit + 0.5)) > 0.0001 and decimals < 3 do
			unit, decimals = unit * 10, decimals + 1
		end
		local pattern = '%.' .. decimals .. 'f'
		local function Clamp(value)
			return math.max(spec.min, math.min(spec.max, value))
		end
		local function Snap(value)
			return Clamp(spec.min + math.floor((value - spec.min) / step + 0.5) * step)
		end
		local function Settle(value)
			if spec.precise then return Clamp(value) end
			return Snap(value)
		end

		local box = CreateFrame('Frame', nil, frame)
		box:SetSize(spec.boxWidth or SLIDER_BOX, SLIDER_STEP)
		box:SetPoint('RIGHT')
		if compact then
			kit.Box(box, 'input', 'inputEdge')
		else
			window:Fill(box, 'input'):SetAllPoints()
		end
		local edit = CreateFrame('EditBox', nil, box)
		edit:SetAllPoints()
		edit:SetAutoFocus(false)
		edit:SetJustifyH('CENTER')
		edit:SetMaxLetters(spec.precise and 24 or 8)
		BUILib.WriteFont(edit, window.font, 12, '')
		window:Paint(edit, 'text')
		window:SetFontRole(edit, 'control')

		local slider = CreateFrame('Slider', nil, frame)
		slider:SetOrientation('HORIZONTAL')
		local plus = Stepper(frame, true)
		plus:SetPoint('RIGHT', box, 'LEFT', -SLIDER_GAP, 0)
		local minus = Stepper(frame, false)
		minus:SetPoint('LEFT')
		slider:SetPoint('LEFT', minus, 'RIGHT', SLIDER_GAP, 0)
		slider:SetPoint('RIGHT', plus, 'LEFT', -SLIDER_GAP, 0)
		slider:SetHeight(height)
		slider:SetMinMaxValues(spec.min, spec.max)
		slider:SetValueStep(step)
		slider:SetObeyStepOnDrag(true)
		slider:SetThumbTexture(BUILib.GetLibMedia('smoothdisc'))
		local thumb = slider:GetThumbTexture()
		thumb:SetSize(SLIDER_KNOB, SLIDER_KNOB)
		thumb:SetDrawLayer('OVERLAY')
		window:Paint(thumb, 'text')
		local track = kit.Fill(slider, 'control', 'ARTWORK')
		track:SetPoint('LEFT', SLIDER_KNOB / 2, 0)
		track:SetPoint('RIGHT', -SLIDER_KNOB / 2, 0)
		track:SetHeight(SLIDER_TRACK)
		local fill = kit.Fill(slider, 'accent', 'ARTWORK', 1)
		fill:SetPoint('LEFT', track)
		fill:SetPoint('RIGHT', thumb, 'CENTER')
		fill:SetHeight(SLIDER_TRACK)

		local function Show(value)
			edit:SetText(spec.format and spec.format(value) or pattern:format(value))
		end
		local holding = false
		local function Set(value, typed)
			value = typed and Settle(value) or Snap(value)
			holding = true
			slider:SetValue(value)
			holding = false
			Show(value)
			spec.set(value)
		end
		slider:SetScript('OnValueChanged', function(_, value, userInput)
			if holding then return end
			value = Snap(value)
			Show(value)
			if userInput then spec.set(value) end
		end)
		minus:SetScript('OnClick', function() Set(slider:GetValue() - step) end)
		plus:SetScript('OnClick', function() Set(slider:GetValue() + step) end)
		edit:SetScript('OnEnterPressed', function(self)
			local typed = tonumber(self:GetText())
			if typed then Set(typed, true) else Show(Settle(spec.get())) end
			self:ClearFocus()
		end)
		edit:SetScript('OnEscapePressed', function(self) self:ClearFocus() end)
		edit:SetScript('OnEditFocusLost', function() Show(Settle(spec.get())) end)
		window:Bind(frame, function()
			local value = Settle(spec.get())
			holding = true
			slider:SetValue(value)
			holding = false
			Show(value)
		end)
		frame.slider = slider
		return frame
	end

	function kit.Box(frame, fillRole, edgeRole)
		window:Fill(frame, fillRole, 'BACKGROUND', 0):SetAllPoints()
		local edges = {}
		for index = 1, 4 do edges[index] = window:Fill(frame, edgeRole, 'BACKGROUND', 1) end
		edges[1]:SetPoint('TOPLEFT')
		edges[1]:SetPoint('TOPRIGHT')
		Widget.HairlineHeight(edges[1])
		edges[2]:SetPoint('BOTTOMLEFT')
		edges[2]:SetPoint('BOTTOMRIGHT')
		Widget.HairlineHeight(edges[2])
		edges[3]:SetPoint('TOPLEFT')
		edges[3]:SetPoint('BOTTOMLEFT')
		Widget.HairlineWidth(edges[3])
		edges[4]:SetPoint('TOPRIGHT')
		edges[4]:SetPoint('BOTTOMRIGHT')
		Widget.HairlineWidth(edges[4])
		return edges
	end

	function kit.Input(parent, width, spec)
		local box = CreateFrame('Frame', nil, parent)
		box:SetSize(width, CONTROL_HEIGHT)
		if spec.square then
			kit.Box(box, 'textbox', 'inputEdge')
		else
			local fill, edge = Widget.DrawCardShape(box, INPUT_RADIUS, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, 0)
			window:Paint(fill, 'textbox')
			window:Paint(edge, 'inputEdge')
		end
		local edit = CreateFrame('EditBox', nil, box)
		edit:SetPoint('LEFT', 12, 0)
		edit:SetPoint('RIGHT', -12, 0)
		edit:SetHeight(CONTROL_HEIGHT)
		edit:SetAutoFocus(false)
		BUILib.WriteFont(edit, window.font, 12, '')
		window:Paint(edit, 'text')
		window:SetFontRole(edit, 'control')
		local hint = kit.Text(edit, spec.placeholder, 12, 'faint')
		hint:SetPoint('LEFT')
		hint:SetPoint('RIGHT')
		hint:SetJustifyH('LEFT')
		hint:SetWordWrap(false)
		local function Show()
			local text = spec.get()
			edit:SetText(text)
			hint:SetShown(text == '')
		end
		local function Commit(self)
			self:HighlightText(0, 0)
			hint:SetShown(self:GetText() == '')
			if self:GetText() ~= spec.get() then spec.set(self:GetText()) end
		end
		edit:SetScript('OnTextChanged', function(self) hint:SetShown(self:GetText() == '') end)
		edit:SetScript('OnEnterPressed', function(self)
			Commit(self)
			self:ClearFocus()
		end)
		edit:SetScript('OnEscapePressed', function(self)
			Show()
			self:ClearFocus()
		end)
		edit:SetScript('OnEditFocusLost', Commit)
		box:EnableMouse(true)
		box:SetScript('OnMouseDown', function() edit:SetFocus() end)
		window:Bind(box, Show)
		box.edit = edit
		return box
	end

	-- dark box, thin outline, brighter outline under the mouse
	local function OutlinedBox(button)
		local edges = kit.Box(button, 'input', 'inputEdge')
		local function PaintEdges(role)
			for _, edge in ipairs(edges) do window:Paint(edge, role) end
		end
		button:SetScript('OnEnter', function() PaintEdges('faint') end)
		button:SetScript('OnLeave', function() PaintEdges('inputEdge') end)
	end

	function kit.Button(parent, text, style, onClick, icon, active)
		local look = BUTTON_STYLES[style or 'secondary']
		local button = CreateFrame('Button', nil, parent)
		local fill
		if look.outlined then
			OutlinedBox(button)
		else
			fill = window:Fill(button, look.fill)
			fill:SetAllPoints()
			Overlay(button, look.solid)
		end
		if icon then
			button.glyph = kit.Glyph(button, icon, 12, look.text)
			button.glyph:SetPoint('LEFT', 12, 0)
		end
		local label = kit.Text(button, text, 12, look.text, nil, 'control')
		button:SetHeight(CONTROL_HEIGHT)
		local minWidth = 0
		local function Measure()
			local lit = true
			if active then
				lit = active() == true
				look = BUTTON_STYLES[lit and 'primary' or 'secondary']
				window:Paint(fill, look.fill)
			end
			local textX = 14
			if button.glyph then
				button.glyph:SetShown(lit)
				window:Paint(button.glyph, look.text)
				if lit then textX = 32 end
			end
			window:Paint(label, look.text)
			local width = Widget.EvenSize(textX + label:GetStringWidth() + 14)
			label:ClearAllPoints()
			if width < minWidth then
				label:SetPoint('CENTER', (textX - 14) / 2, 0)
				width = minWidth
			else
				label:SetPoint('LEFT', textX, 0)
			end
			button:SetWidth(width)
		end
		window:Bind(button, Measure)
		button:SetScript('OnClick', function() onClick() end)
		function button:SetText(newText)
			label:SetText(newText)
			Measure()
		end
		function button:SetMinWidth(width)
			minWidth = width
			Measure()
		end
		return button
	end

	function kit.Dropdown(parent, width, items)
		local button = CreateFrame('Button', nil, parent)
		button:SetSize(width, CONTROL_HEIGHT)
		OutlinedBox(button)
		local label = kit.Text(button, '', 12, 'text', nil, 'control')
		label:SetPoint('LEFT', 12, 0)
		label:SetPoint('RIGHT', -28, 0)
		label:SetWordWrap(false)
		kit.Glyph(button, 'dropdown', 9, 'text'):SetPoint('RIGHT', -12, 0)
		button:SetScript('OnClick', function(self)
			Controls.ContextMenu(items(), { anchor = self, width = math.max(self:GetWidth(), 170), offsetY = -4, window = window })
		end)
		button.label = label
		return button
	end

	function kit.IconButton(parent, icon, tooltip, onClick, hoverRole, size, idleRole)
		local button = CreateFrame('Button', nil, parent)
		button:SetSize(size and math.max(22, size) or 22, 22)
		local glyph = kit.Glyph(button, icon, TOOL_GLYPH, idleRole or 'text')
		glyph:SetPoint('CENTER')
		button:SetScript('OnEnter', function(self)
			window:Paint(glyph, hoverRole or 'accent')
			Widget.ShowTip(self, tooltip)
		end)
		button:SetScript('OnLeave', function()
			window:Paint(glyph, idleRole or 'text')
			Widget.HideTip()
		end)
		button:SetScript('OnClick', function() onClick() end)
		button.glyph = glyph
		function button:SetActive(active)
			self:SetShown(active)
		end
		return button
	end

	local function SwatchFill(swatch, layer, subLayer)
		local fill = swatch:CreateTexture(nil, layer, nil, subLayer)
		fill:SetTexture(Widget.WHITE)
		return fill
	end

	function kit.Swatch(parent, size, onClick)
		local swatch = CreateFrame('Button', nil, parent)
		swatch:SetSize(size, size)
		swatch:SetScript('OnClick', onClick)
		kit.Fill(swatch, 'rule', 'ARTWORK', 0):SetAllPoints()
		swatch.fill = SwatchFill(swatch, 'ARTWORK', 1)
		Widget.PixelPoint(swatch.fill, 'TOPLEFT', nil, nil, 1, -1)
		Widget.PixelPoint(swatch.fill, 'BOTTOMRIGHT', nil, nil, -1, 1)
		return swatch
	end

	function kit.SplitSwatch(parent, size)
		local swatch = CreateFrame('Frame', nil, parent)
		swatch:SetSize(size, size)
		kit.Fill(swatch, 'rule', 'ARTWORK', 0):SetAllPoints()
		swatch.left = SwatchFill(swatch, 'ARTWORK', 1)
		Widget.PixelPoint(swatch.left, 'TOPLEFT', nil, nil, 1, -1)
		Widget.PixelPoint(swatch.left, 'BOTTOMRIGHT', swatch, 'BOTTOM', 0, 1)
		swatch.right = SwatchFill(swatch, 'ARTWORK', 1)
		Widget.PixelPoint(swatch.right, 'TOPLEFT', swatch, 'TOP', 0, -1)
		Widget.PixelPoint(swatch.right, 'BOTTOMRIGHT', nil, nil, -1, 1)
		return swatch
	end

	function kit.IconAvatar(parent, size, icon)
		local avatar = CreateFrame('Frame', nil, parent)
		avatar:SetSize(size, size)
		kit.Disc(avatar, size, 'secondary'):SetPoint('CENTER')
		kit.Glyph(avatar, icon, 13, 'secondaryText', 'OVERLAY'):SetPoint('CENTER')
		return avatar
	end

	function kit.Initials(parent, size, text, fontRole)
		local avatar = CreateFrame('Frame', nil, parent)
		avatar:SetSize(size, size)
		kit.Disc(avatar, size, 'secondary'):SetPoint('CENTER')
		window:Text(avatar, text, 11, 'secondaryText', fontRole):SetPoint('CENTER')
		return avatar
	end

	function kit.Status(parent, text)
		local status = CreateFrame('Frame', nil, parent)
		kit.Disc(status, 7, 'accent'):SetPoint('LEFT')
		local label = kit.Text(status, text, 12, 'text')
		label:SetPoint('LEFT', 14, 0)
		window:Bind(status, function()
			window:Paint(label, 'text')
			status:SetSize(14 + math.ceil(label:GetStringWidth()), 16)
		end)
		return status
	end

	function kit.RowTitle(row, name, sub, x, width)
		local title = kit.Text(row, name, 12, 'text', width)
		title:SetPoint('LEFT', x, sub and TITLE_LIFT or 0)
		title:SetWordWrap(false)
		local subtitle
		if sub then
			subtitle = kit.Text(row, sub, 11, 'muted', width)
			subtitle:SetPoint('LEFT', x, -SUB_DROP)
			subtitle:SetWordWrap(false)
		end
		return title, subtitle
	end

	function kit.Search(parent, placeholder, onChange)
		local box = CreateFrame('Frame', nil, parent)
		box:SetSize(SEARCH_WIDTH, CONTROL_HEIGHT)
		kit.Box(box, 'input', 'inputEdge')
		local icon = box:CreateTexture(nil, 'ARTWORK')
		icon:SetTexture('Interface\\Common\\UI-Searchbox-Icon')
		icon:SetSize(14, 14)
		icon:SetPoint('LEFT', 12, -1)
		window:Paint(icon, 'muted')
		local edit = CreateFrame('EditBox', nil, box)
		edit:SetPoint('LEFT', icon, 'RIGHT', 8, 1)
		edit:SetPoint('RIGHT', -30, 0)
		edit:SetHeight(20)
		edit:SetAutoFocus(false)
		BUILib.WriteFont(edit, window.font, 12, '')
		window:Paint(edit, 'text')
		window:SetFontRole(edit, 'control')
		local hint = kit.Text(edit, placeholder, 12, 'muted')
		hint:SetPoint('LEFT')
		hint:SetPoint('RIGHT')
		hint:SetJustifyH('LEFT')
		hint:SetWordWrap(false)
		local clear = CreateFrame('Button', nil, box)
		clear:SetSize(22, 22)
		clear:SetPoint('RIGHT', -6, 0)
		local cross = kit.Glyph(clear, 'x', 10, 'faint')
		cross:SetPoint('CENTER')
		clear:SetScript('OnEnter', function() window:Paint(cross, 'text') end)
		clear:SetScript('OnLeave', function() window:Paint(cross, 'faint') end)
		clear:Hide()
		local function Changed(self)
			local text = self:GetText()
			hint:SetShown(text == '')
			clear:SetShown(text ~= '')
			onChange(text:lower())
		end
		clear:SetScript('OnClick', function()
			edit:SetText('')
			edit:ClearFocus()
			Changed(edit)
		end)
		edit:SetScript('OnTextChanged', function(self, userInput)
			if userInput then Changed(self) end
		end)
		edit:SetScript('OnEscapePressed', function(self)
			self:SetText('')
			self:ClearFocus()
			Changed(self)
		end)
		edit:SetScript('OnEnterPressed', function(self) self:ClearFocus() end)
		box:EnableMouse(true)
		box:SetScript('OnMouseDown', function() edit:SetFocus() end)
		return box
	end

	function kit.Toggle(parent, spec)
		local toggle = Widget.Unwrap(Controls.IconToggle(parent, spec.get(), function(value)
			spec.set(value)
			window:Repaint()
		end, { texture = BUILib.GetLibMedia(spec.icon), tooltip = spec.tooltip, size = TOGGLE_SIZE, iconSize = TOOL_GLYPH }))
		window:Bind(toggle, function() toggle:SetValue(spec.get()) end)
		return toggle
	end

	-- anchors right to left, hands back whatever ended up leftmost
	local function HeaderTools(parent, tools, anchor)
		local gap = TOGGLE_INSET
		for index = #tools, 1, -1 do
			local spec = tools[index]
			local tool, leftmost
			if spec.icon == 'enable' then
				tool = kit.Switch(parent, spec.get, function(value)
					spec.set(value)
					window:Repaint()
				end)
				leftmost = kit.Text(parent, spec.label or 'Enabled', 13, 'text')
				leftmost:SetPoint('RIGHT', tool, 'LEFT', -ENABLE_GAP, 0)
			else
				tool = kit.Tool(parent, spec)
				leftmost = tool
			end
			if anchor then
				tool:SetPoint('RIGHT', anchor, 'LEFT', -gap, 0)
			else
				tool:SetPoint('RIGHT', parent, 'TOPRIGHT', 0, -SEARCH_HEIGHT / 2)
			end
			anchor, gap = leftmost, TOGGLE_GAP
		end
		return anchor
	end

	function kit.PlainHeader(parent, title, placeholder, onSearch, tools)
		kit.Text(parent, title, PLAIN_TITLE, 'text'):SetPoint('LEFT', parent, 'TOPLEFT', 0, -SEARCH_HEIGHT / 2)
		local leftmost = HeaderTools(parent, tools)
		if onSearch then kit.Search(parent, placeholder, onSearch):SetPoint('RIGHT', leftmost, 'LEFT', -TOGGLE_INSET, 0) end
		return SEARCH_HEIGHT
	end

	function kit.Header(parent, icon, title, placeholder, onSearch, tools, back)
		local badge
		if back then
			badge = CreateFrame('Button', nil, parent)
			badge:SetSize(30, 30)
			local disc = kit.Disc(badge, 30, 'text')
			disc:SetAllPoints()
			local chevron = kit.Glyph(badge, 'dropdown', 12, 'page', 'OVERLAY')
			chevron:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
			chevron:SetPoint('CENTER', -1, 0)
			badge:SetScript('OnEnter', function(self)
				window:Paint(disc, 'accent')
				Widget.ShowTip(self, 'Back to ' .. back.label)
			end)
			badge:SetScript('OnLeave', function()
				window:Paint(disc, 'text')
				Widget.HideTip()
			end)
			badge:SetScript('OnClick', back.onClick)
		elseif icon then
			badge = kit.Disc(parent, 30, 'text')
			kit.Glyph(parent, icon, 14, 'page', 'OVERLAY'):SetPoint('CENTER', badge)
		end
		local heading = kit.Text(parent, title, 22, 'text')
		if badge then
			badge:SetPoint('TOPLEFT', 0, -2)
			heading:SetPoint('LEFT', badge, 'RIGHT', 12, 0)
		else
			heading:SetPoint('LEFT', parent, 'TOPLEFT', 0, -SEARCH_HEIGHT / 2)
		end
		local search = onSearch and kit.Search(parent, placeholder, onSearch)
		if search then search:SetPoint('RIGHT', parent, 'TOPRIGHT', 0, -SEARCH_HEIGHT / 2) end
		if tools then HeaderTools(parent, tools, search) end
		return SEARCH_HEIGHT
	end

	function kit.Tabs(parent, y, labels, onSelect)
		local rule = kit.DottedRule(parent)
		rule:SetPoint('TOPLEFT', 0, -(y + TAB_HEIGHT))
		rule:SetPoint('TOPRIGHT', 0, -(y + TAB_HEIGHT))
		local tabs, selected, x = {}, 1, 0
		local function Refresh()
			for index, tab in ipairs(tabs) do
				local active = index == selected
				window:Paint(tab.label, (active or tab:IsMouseOver()) and 'text' or 'muted')
				tab.underline:SetShown(active)
			end
		end
		local function Select(index)
			selected = index
			Refresh()
			onSelect(index)
		end
		for index, text in ipairs(labels) do
			local tab = CreateFrame('Button', nil, parent)
			tab.label = kit.Text(tab, text, 13, 'muted', nil, 'title')
			tab.label:SetPoint('TOP', 0, -4)
			tab:SetSize(math.ceil(tab.label:GetStringWidth()), TAB_HEIGHT)
			tab:SetPoint('TOPLEFT', x, -y)
			tab.underline = window:Fill(tab, 'text', 'OVERLAY')
			tab.underline:SetPoint('BOTTOMLEFT', 0, -1)
			tab.underline:SetPoint('BOTTOMRIGHT', 0, -1)
			tab.underline:SetHeight(2)
			tab:SetScript('OnEnter', Refresh)
			tab:SetScript('OnLeave', Refresh)
			tab:SetScript('OnClick', function() Select(index) end)
			tabs[index] = tab
			x = x + tab:GetWidth() + TAB_GAP
		end
		Refresh()
		return y + TAB_HEIGHT + 1, Select
	end

	function kit.DottedRule(parent)
		local rule = parent:CreateTexture(nil, 'ARTWORK')
		Widget.HairlineHeight(rule)
		return window:Bind(rule, function(region)
			if window:Separators() == 'solid' then
				region:SetTexture(Widget.WHITE)
				region:SetHorizTile(false)
			else
				region:SetTexture(BUILib.GetLibMedia('dots'), 'REPEAT', 'REPEAT', 'NEAREST')
				region:SetHorizTile(true)
			end
			region:SetVertexColor(window:Color('dots'))
		end)
	end

	function kit.PreviewBand(parent, width, height)
		local band = CreateFrame('Frame', nil, parent)
		band:SetSize(width, height)
		local fill, edge = Widget.DrawCardShape(band, PREVIEW_RADIUS, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, 0)
		window:Paint(fill, 'card')
		window:Paint(edge, 'cardEdge')
		return band
	end

	function kit.ChoiceCard(parent, x, y, width, height, selected, onClick)
		local card = CreateFrame('Button', nil, parent)
		card:SetPoint('TOPLEFT', x, -y)
		card:SetSize(width, height)
		local fill, edge = Widget.DrawCardShape(card, PREVIEW_RADIUS, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }, 'BACKGROUND', 0, 0)
		window:Paint(fill, 'card')
		local edgeRole = selected and 'accent' or 'cardEdge'
		window:Paint(edge, edgeRole)
		card:SetScript('OnEnter', function() if not selected then window:Paint(edge, 'faint') end end)
		card:SetScript('OnLeave', function() window:Paint(edge, edgeRole) end)
		card:SetScript('OnClick', onClick)
		local ring = kit.Disc(card, CHOICE_RING, selected and 'accent' or 'faint')
		ring:SetPoint('TOPRIGHT', -CHOICE_RING_INSET, -CHOICE_RING_INSET)
		card.ring = ring
		if selected then
			kit.Glyph(card, 'check', CHOICE_CHECK, 'onAccent', 'OVERLAY'):SetPoint('CENTER', ring)
		else
			kit.Disc(card, CHOICE_RING - 3, 'card', 'ARTWORK', 1):SetPoint('CENTER', ring)
		end
		return card
	end

	function kit.Section(parent, width, spec)
		local frame = CreateFrame('Frame', nil, parent)
		frame:SetWidth(width)
		local stacked = spec.stacked
		local pad = stacked and STACK_PAD or SECTION_PAD
		local panelX = stacked and 0 or math.floor(width * PANEL_SHARE)
		local section = setmetatable({ window = window, frame = frame, rows = {}, buttons = {}, panelWidth = width - panelX, pad = pad, headHeight = spec.columns and TABLE_HEAD or nil }, Section)

		local caption = spec.title and (spec.title:find('|', 1, true) and spec.title or spec.title:upper())
		local title = kit.Text(frame, caption, CAPTION_SIZE, 'text', nil, 'title')
		title:SetPoint('TOPLEFT', 0, -(pad + TITLE_DROP))

		-- as tall as the title, or the line hangs crooked
		local strip = CreateFrame('Frame', nil, frame)
		strip:SetPoint('TOPLEFT', title)
		strip:SetPoint('BOTTOMLEFT', title)
		strip:SetWidth(width)
		local line = stacked and spec.title and kit.CaptionLine(strip, title)

		-- stops before the buttons and the reset link
		function section:EndTitleLine()
			if not line then return end
			local room = 0
			for _, button in ipairs(self.buttons) do room = room + button:GetWidth() + BUTTON_GAP end
			if self.titleLink and self.titleLink:IsShown() then room = room + self.titleLink:GetWidth() + BUTTON_GAP end
			if room > 0 then room = room - BUTTON_GAP + CAPTION_LINE_GAP end
			line:SetPoint('RIGHT', strip, 'RIGHT', -room, 0)
		end

		function section:AddTitleLink(link)
			self.titleLink = link
			if self.buttons[1] then
				link:SetPoint('RIGHT', self.buttons[1], 'LEFT', -BUTTON_GAP, 0)
			else
				link:SetPoint('TOPRIGHT', 0, -(pad + TITLE_DROP))
			end
			link:HookScript('OnShow', function() self:EndTitleLine() end)
			link:HookScript('OnHide', function() self:EndTitleLine() end)
			self:EndTitleLine()
		end

		for _, buttonSpec in ipairs(spec.buttons or {}) do
			section.buttons[#section.buttons + 1] = kit.Button(frame, buttonSpec.text, buttonSpec.style, buttonSpec.onClick, buttonSpec.icon, buttonSpec.active)
		end
		if stacked then
			for index = #section.buttons - 1, 1, -1 do
				section.buttons[index]:SetPoint('RIGHT', section.buttons[index + 1], 'LEFT', -BUTTON_GAP, 0)
			end
		else
			for index = 2, #section.buttons do
				section.buttons[index]:SetPoint('LEFT', section.buttons[index - 1], 'RIGHT', BUTTON_GAP, 0)
			end
		end

		local description, descriptionGap
		if spec.description then
			descriptionGap = stacked and 8 or 16
			description = kit.Text(frame, spec.description, 12, 'muted')
			description:SetWordWrap(true)
			description:SetSpacing(4)
			description:SetPoint('TOPLEFT', title, 'BOTTOMLEFT', 0, -descriptionGap)
		end

		local panel = CreateFrame('Frame', nil, frame)
		panel:SetWidth(section.panelWidth)
		section.panel = panel

		function section:Measure()
			local buttonsWidth = 0
			if stacked then
				for _, button in ipairs(self.buttons) do buttonsWidth = buttonsWidth + button:GetWidth() + BUTTON_GAP end
			end
			local leftHeight = spec.title and (TITLE_DROP + kit.Height(title)) or 0
			if description then
				description:SetWidth(stacked and (width - buttonsWidth - LEFT_GAP) or math.min(LEFT_WIDTH, panelX - LEFT_GAP))
				leftHeight = leftHeight + descriptionGap + kit.Height(description)
			end
			local rightmost = self.buttons[#self.buttons]
			if stacked and rightmost then
				rightmost:ClearAllPoints()
				-- no description, so the button sits level with the title
				local drop = description and 0 or math.floor((CONTROL_HEIGHT - kit.Height(title)) / 2)
				rightmost:SetPoint('BOTTOMRIGHT', frame, 'TOPRIGHT', 0, -(pad + leftHeight + drop))
			elseif self.buttons[1] then
				self.buttons[1]:ClearAllPoints()
				self.buttons[1]:SetPoint('TOPLEFT', 0, -(pad + leftHeight + 28))
				leftHeight = leftHeight + 28 + CONTROL_HEIGHT
			end
			self.leftHeight = leftHeight
			self.panelTop = stacked and (pad + leftHeight + (leftHeight > 0 and STACK_GAP or 0)) or pad
			panel:ClearAllPoints()
			panel:SetPoint('TOPLEFT', panelX, -self.panelTop)
			self:EndTitleLine()
		end
		section:Measure()
		if spec.columns then
			for _, column in ipairs(spec.columns) do
				kit.Text(panel, column[1]:upper(), COLUMN_FONT, 'text', nil, 'title'):SetPoint('TOPLEFT', column[2], -COLUMN_Y)
			end
			local underline = window:Fill(panel, 'rule', 'ARTWORK')
			underline:SetPoint('TOPLEFT', ROW_INSET, -(TABLE_HEAD - 1))
			underline:SetPoint('TOPRIGHT', -ROW_INSET, -(TABLE_HEAD - 1))
			Widget.HairlineHeight(underline)
		end

		return section
	end

	for _, extend in ipairs(Layout.TableKitExtensions) do extend(kit, window) end
	return kit
end

-- name on the left, picture right under it, no lines anywhere
local function PlainHead(tab, kit, spec, block, onSearch, inset)
	local head = CreateFrame('Frame', nil, tab.pinned)
	head:SetPoint('TOPLEFT')
	head:SetSize(tab.width, 1)
	local headTop = kit.PlainHeader(head, spec.title, spec.placeholder, onSearch, spec.tools) + PLAIN_GAP
	local preview = spec.preview
	local previewHeight = preview and preview.height or PLAIN_PREVIEW
	local card
	if preview then
		card = kit.ArtCard(head, tab.width - inset, previewHeight, preview.art, preview.title)
		card:SetPoint('TOPLEFT', inset, -headTop)
		preview.build(card, kit)
	end
	local function ShowPreview(shown)
		shown = card ~= nil and shown
		if card then card:SetShown(shown) end
		local height = headTop + (shown and previewHeight or 0)
		tab:SetPinnedHeight(height)
		return height
	end
	return head, ShowPreview(true), Layout.AlignPinned(tab, head, block), headTop, ShowPreview
end

function Layout.PinnedHead(tab, kit, spec, block, onSearch, inset)
	inset = inset or 0
	if spec.plain then return PlainHead(tab, kit, spec, block, onSearch, inset) end
	local head = CreateFrame('Frame', nil, tab.pinned)
	head:SetPoint('TOPLEFT')
	head:SetSize(tab.width, 1)
	local top = kit.Header(head, spec.icon, spec.title, spec.placeholder, onSearch, spec.tools, spec.back) + HEADER_GAP
	local rule = kit.DottedRule(head)
	rule:SetPoint('TOPLEFT', inset, -top)
	rule:SetPoint('TOPRIGHT', 0, -top)
	top = top + 1
	local headTop = top
	local band, under
	if spec.preview then
		band = kit.PreviewBand(head, tab.width - inset, spec.preview.height)
		band:SetPoint('TOPLEFT', inset, -(top + PREVIEW_GAP))
		spec.preview.build(band, kit)
		top = top + PREVIEW_GAP + spec.preview.height + PREVIEW_GAP
		under = kit.DottedRule(head)
		under:SetPoint('TOPLEFT', inset, -top)
		under:SetPoint('TOPRIGHT', 0, -top)
		top = top + 1
	end
	tab:SetPinnedHeight(top)
	local previewTop = top
	local function ShowPreview(shown)
		if not band then return headTop end
		band:SetShown(shown)
		under:SetShown(shown)
		local height = shown and previewTop or headTop
		tab:SetPinnedHeight(height)
		return height
	end
	return head, top, Layout.AlignPinned(tab, head, block), headTop, ShowPreview
end

function Layout.DisableWhen(window, isDisabled, parent, dims)
	local blocker = CreateFrame('Frame', nil, parent)
	blocker:SetFrameLevel(parent:GetFrameLevel() + BLOCKER_LEVEL)
	blocker:EnableMouse(true)
	blocker:EnableMouseWheel(true)
	window:Bind(blocker, function()
		local dimmed = isDisabled()
		blocker:SetShown(dimmed)
		for _, frame in ipairs(dims) do frame:SetAlpha(dimmed and DISABLED_ALPHA or 1) end
	end)
	return blocker
end

function Layout.AlignPinned(tab, head, block)
	local function Align()
		local blockLeft, pinnedLeft = block:GetLeft(), tab.pinned:GetLeft()
		if not blockLeft or not pinnedLeft then return end
		head:SetPoint('TOPLEFT', math.floor(blockLeft - pinnedLeft + 0.5), 0)
	end
	local function AlignNextFrame()
		BUILib.Defer(Align)
	end
	tab.frame:HookScript('OnSizeChanged', AlignNextFrame)
	tab.frame:HookScript('OnShow', AlignNextFrame)
	return Align
end

function Layout.TablePage(tab, shell, spec)
	local kit = Layout.TableKit(shell.window)
	local block = CreateFrame('Frame', nil, tab.child)
	block:SetWidth(tab.width)
	local query, current, contentTop = '', 1, 0
	local panes, labels = {}, {}
	local page = { tabContents = {}, currentTab = 1 }
	local Resize, selectTab
	local _, _, Align = Layout.PinnedHead(tab, kit, spec, block, function(text)
		query = text
		Resize()
	end)

	local function Place()
		local y = contentTop
		for _, section in ipairs(panes[current].sections) do y = section:Layout(y, query) end
		return y + BOTTOM_GAP
	end

	for index, pane in ipairs(spec.tabs) do labels[index] = pane.label end
	if #labels > 1 then
		contentTop, selectTab = kit.Tabs(block, 0, labels, function(index)
			panes[current].frame:Hide()
			current = index
			page.currentTab = index
			panes[current].frame:Show()
			Resize()
		end)
	end

	for index, pane in ipairs(spec.tabs) do
		local frame = CreateFrame('Frame', nil, block)
		frame:SetAllPoints()
		frame:SetShown(index == current)
		page.tabContents[index] = tab
		panes[index] = { frame = frame, sections = pane.build(kit, shell, frame, tab.width, page) }
	end
	if spec.disabled then Layout.DisableWhen(shell.window, spec.disabled, block, { block }):SetAllPoints() end

	Resize = function()
		local height = Place()
		block:SetHeight(height)
		block.layoutHeight = height
		BUILib.Defer(function()
			Align()
			tab:Refresh()
		end)
	end
	function page:SetTab(index)
		if selectTab and panes[index] then selectTab(index) end
	end
	function page:Resize()
		Resize()
	end
	function page:RebuildCurrent()
		local old = panes[current].frame
		old:Hide()
		old:SetParent(nil)
		local frame = CreateFrame('Frame', nil, block)
		frame:SetAllPoints()
		panes[current] = { frame = frame, sections = spec.tabs[current].build(kit, shell, frame, tab.width, page) }
		Resize()
	end
	Resize()
	Layout.Add(tab, block, selectTab and TABS_MARGIN or -Layout.DEFAULT_PADDING)
	Align()
	tab:Refresh()
	return page
end
