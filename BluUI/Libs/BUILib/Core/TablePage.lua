local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Layout = BUILib.Layout
local Widget = BUILib.Widget

local ROW = { height = 58, inset = 20, titleLift = 7, subDrop = 7 }
local AVATAR_X = 19
local NAME_X = 63

local CONTROL_HEIGHT = 30
local COMPACT_HEIGHT = 20
local SWITCH = { width = 40, height = 22 }
local BUTTON = { textX = 14, iconX = 12, icon = 12, iconTextX = 32, pad = 14 }
local SLIDER = { knob = 12, track = 4, gap = 6, step = 22, sign = 9, box = 40 }
local FIELD = { pad = 12, radius = 4 }
local SEARCH = { width = 224, height = 34, icon = 14 }
local CARD_RADIUS = 8
local RING = { size = 16, inset = 14, check = 9 }

local TABS = { height = 30, gap = 40, margin = 8 }
local HEADER = { size = 22, plainSize = 24, back = 30, gap = 26, plainGap = 12, toolGap = 14, toolInset = 20, labelGap = 12 }
local PREVIEW = { gap = 16, plainHeight = 264 }

local SECTION = { pad = 24, titleDrop = 2, captionGap = 12, buttonGap = 10, textGap = 8, sideGap = 40, panelGap = 20 }
local COLUMNS = { height = 36, y = 12, size = 11 }
local BOTTOM_GAP = 24

local DISABLED = { alpha = 0.35, lift = 20 }

local BUTTON_STYLES = {
	primary = { fill = 'accent', text = 'onAccent', solid = true },
	control = { text = 'text', outlined = true },
	secondary = { fill = 'secondary', text = 'secondaryText' },
	danger = { fill = 'secondary', text = 'danger' },
}

Layout.ERASE_SIZE = 24
Layout.TOOL_GLYPH = 14
Layout.SOLID_HOVER = { 1, 1, 1, 0.12 }

function Layout.HexColor(red, green, blue)
	return ('#%02X%02X%02X'):format(math.round(red * 255), math.round(green * 255), math.round(blue * 255))
end

function Layout.RowTip(row, tip)
	if not tip then return end

	row:EnableMouse(true)
	row:HookScript('OnLeave', Widget.HideTip)
	row:HookScript('OnEnter', function()
		if type(tip) == 'function' then
			Widget.ShowTip(row, tip())
		else
			Widget.ShowTip(row, tip)
		end
	end)
end

local extensions = {}

function Layout.ExtendKit(AddPieces)
	table.insert(extensions, AddPieces)
end

-- everything a page builds its rows with, painted by whichever window it's for
function Layout.TableKit(window)
	local kit = { ROW_INSET = ROW.inset, AVATAR_X = AVATAR_X, NAME_X = NAME_X }
	for _, AddPieces in ipairs(extensions) do AddPieces(kit, window) end
	return kit
end

Layout.ExtendKit(function(kit, window)
	function kit.Bind(region, update)
		return window:Bind(region, update)
	end

	function kit.Fill(parent, role, layer, subLayer)
		return window:Fill(parent, role, layer, subLayer)
	end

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
		return window:Paint(disc, role)
	end

	-- runs on from a title, whoever asks for it says where it stops
	function kit.CaptionLine(parent, label)
		local line = window:Fill(parent, 'captionLine', 'ARTWORK')
		line:SetPoint('LEFT', label, 'RIGHT', SECTION.captionGap, 0)
		Widget.HairlineHeight(line)
		return line
	end

	local function PaintRule(rule)
		if window:Separators() == 'solid' then
			rule:SetTexture(Widget.WHITE)
			rule:SetHorizTile(false)
		else
			rule:SetTexture(BUILib.GetLibMedia('dots'), 'REPEAT', 'REPEAT', 'NEAREST')
			rule:SetHorizTile(true)
		end
		rule:SetVertexColor(window:Color('dots'))
	end

	function kit.DottedRule(parent)
		local rule = parent:CreateTexture(nil, 'ARTWORK')
		Widget.HairlineHeight(rule)
		return window:Bind(rule, PaintRule)
	end

	function kit.Box(frame, fillRole, edgeRole)
		window:Fill(frame, fillRole):SetAllPoints()
		local edges = {}
		for index = 1, 4 do edges[index] = window:Fill(frame, edgeRole, 'BACKGROUND', 1) end

		local top, bottom, left, right = unpack(edges)
		top:SetPoint('TOPLEFT')
		top:SetPoint('TOPRIGHT')
		bottom:SetPoint('BOTTOMLEFT')
		bottom:SetPoint('BOTTOMRIGHT')
		left:SetPoint('TOPLEFT')
		left:SetPoint('BOTTOMLEFT')
		right:SetPoint('TOPRIGHT')
		right:SetPoint('BOTTOMRIGHT')

		Widget.HairlineHeight(top)
		Widget.HairlineHeight(bottom)
		Widget.HairlineWidth(left)
		Widget.HairlineWidth(right)
		return edges
	end

	function kit.RoundBox(frame, radius, fillRole, edgeRole)
		local white = { 1, 1, 1, 1 }
		local fill, edge = Widget.DrawCardShape(frame, radius, white, white, 'BACKGROUND', 0, 0)
		window:Paint(fill, fillRole)
		return window:Paint(edge, edgeRole)
	end

	function kit.Hover(button, solid)
		local overlay = button:CreateTexture(nil, 'BACKGROUND', nil, 1)
		overlay:SetAllPoints()
		if solid then
			overlay:SetColorTexture(unpack(Layout.SOLID_HOVER))
		else
			overlay:SetTexture(Widget.WHITE)
			window:Paint(overlay, 'hover')
		end
		overlay:Hide()
		button:SetScript('OnEnter', function() overlay:Show() end)
		button:SetScript('OnLeave', function() overlay:Hide() end)
	end
end)

Layout.ExtendKit(function(kit, window)
	-- dark box, thin outline, brighter outline under the mouse
	local function OutlinedBox(button)
		local edges = kit.Box(button, 'input', 'inputEdge')
		local function PaintEdges(role)
			for _, edge in ipairs(edges) do window:Paint(edge, role) end
		end
		button:SetScript('OnEnter', function() PaintEdges('faint') end)
		button:SetScript('OnLeave', function() PaintEdges('inputEdge') end)
	end

	function kit.Switch(parent, get, set)
		local switch = Widget.Unwrap(Controls.SwitchToggle(parent, get(), set, SWITCH.width, SWITCH.height))
		function switch.Refresh()
			switch:SetValue(get())
		end
		window:Bind(switch, switch.Refresh)
		return switch
	end

	-- with active given the button is lit or not, and only shows its icon while lit
	function kit.Button(parent, text, style, onClick, icon, active)
		local look = BUTTON_STYLES[style or 'secondary']
		local button = CreateFrame('Button', nil, parent)
		button:SetHeight(CONTROL_HEIGHT)
		button:SetScript('OnClick', function() onClick() end)

		local fill
		if look.outlined then
			OutlinedBox(button)
		else
			fill = window:Fill(button, look.fill)
			fill:SetAllPoints()
			kit.Hover(button, look.solid)
		end

		if icon then
			button.glyph = kit.Glyph(button, icon, BUTTON.icon, look.text)
			button.glyph:SetPoint('LEFT', BUTTON.iconX, 0)
		end
		local label = kit.Text(button, text, 12, look.text, nil, 'control')
		local minWidth = 0

		local function Refresh()
			local isLit = true
			if active then
				isLit = active()
				look = BUTTON_STYLES[isLit and 'primary' or 'secondary']
				window:Paint(fill, look.fill)
			end

			window:Paint(label, look.text)
			if icon then
				window:Paint(button.glyph, look.text)
				button.glyph:SetShown(isLit)
			end

			local textX = icon and isLit and BUTTON.iconTextX or BUTTON.textX
			local width = Widget.EvenSize(textX + label:GetStringWidth() + BUTTON.pad)
			label:ClearAllPoints()
			if width < minWidth then
				label:SetPoint('CENTER', (textX - BUTTON.pad) / 2, 0)
			else
				label:SetPoint('LEFT', textX, 0)
			end
			button:SetWidth(math.max(width, minWidth))
		end
		window:Bind(button, Refresh)

		function button:SetText(newText)
			label:SetText(newText)
			Refresh()
		end

		function button:SetMinWidth(width)
			minWidth = width
			Refresh()
		end

		return button
	end

	function kit.Dropdown(parent, width, items)
		local button = CreateFrame('Button', nil, parent)
		button:SetSize(width, CONTROL_HEIGHT)
		OutlinedBox(button)

		button.label = kit.Text(button, '', 12, 'text', nil, 'control')
		button.label:SetPoint('LEFT', 12, 0)
		button.label:SetPoint('RIGHT', -28, 0)
		button.label:SetWordWrap(false)
		kit.Glyph(button, 'dropdown', 9, 'text'):SetPoint('RIGHT', -12, 0)

		button:SetScript('OnClick', function()
			Controls.ContextMenu(items(), { anchor = button, width = math.max(button:GetWidth(), 170), offsetY = -4, window = window })
		end)
		return button
	end

	function kit.IconButton(parent, icon, tooltip, onClick, hoverRole, size, idleRole)
		hoverRole = hoverRole or 'accent'
		idleRole = idleRole or 'text'

		local button = CreateFrame('Button', nil, parent)
		button:SetSize(math.max(22, size or 0), 22)
		local glyph = kit.Glyph(button, icon, Layout.TOOL_GLYPH, idleRole)
		glyph:SetPoint('CENTER')
		button.glyph = glyph

		button:SetScript('OnEnter', function()
			window:Paint(glyph, hoverRole)
			Widget.ShowTip(button, tooltip)
		end)
		button:SetScript('OnLeave', function()
			window:Paint(glyph, idleRole)
			Widget.HideTip()
		end)
		button:SetScript('OnClick', function() onClick() end)
		button.SetActive = button.SetShown
		return button
	end

	local function SwatchFrame(frameType, parent, size)
		local swatch = CreateFrame(frameType, nil, parent)
		swatch:SetSize(size, size)
		kit.Fill(swatch, 'rule', 'ARTWORK'):SetAllPoints()
		return swatch
	end

	local function SwatchColor(swatch)
		local color = swatch:CreateTexture(nil, 'ARTWORK', nil, 1)
		color:SetTexture(Widget.WHITE)
		return color
	end

	function kit.Swatch(parent, size, onClick)
		local swatch = SwatchFrame('Button', parent, size)
		swatch:SetScript('OnClick', onClick)
		swatch.fill = SwatchColor(swatch)
		Widget.PixelPoint(swatch.fill, 'TOPLEFT', nil, nil, 1, -1)
		Widget.PixelPoint(swatch.fill, 'BOTTOMRIGHT', nil, nil, -1, 1)
		return swatch
	end

	function kit.SplitSwatch(parent, size)
		local swatch = SwatchFrame('Frame', parent, size)
		swatch.left = SwatchColor(swatch)
		Widget.PixelPoint(swatch.left, 'TOPLEFT', nil, nil, 1, -1)
		Widget.PixelPoint(swatch.left, 'BOTTOMRIGHT', swatch, 'BOTTOM', 0, 1)
		swatch.right = SwatchColor(swatch)
		Widget.PixelPoint(swatch.right, 'TOPLEFT', swatch, 'TOP', 0, -1)
		Widget.PixelPoint(swatch.right, 'BOTTOMRIGHT', nil, nil, -1, 1)
		return swatch
	end
end)

local function NumberPattern(step)
	local decimals = 0
	while decimals < 3 and math.abs(step - math.round(step)) > 0.0001 do
		step = step * 10
		decimals = decimals + 1
	end
	return '%.' .. decimals .. 'f'
end

local function StepButton(kit, window, parent, icon)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(SLIDER.step, SLIDER.step)
	window:Fill(button, 'secondary'):SetAllPoints()
	kit.Hover(button)

	local sign = kit.Glyph(button, icon, SLIDER.sign, 'secondaryText')
	sign:SetPoint('CENTER')

	local function Rest()
		sign:SetPoint('CENTER')
		window:Paint(sign, button:IsMouseOver() and 'text' or 'secondaryText')
	end

	button:HookScript('OnEnter', Rest)
	button:HookScript('OnLeave', Rest)
	button:SetScript('OnMouseUp', Rest)
	button:SetScript('OnMouseDown', function()
		sign:SetPoint('CENTER', 0, -1)
		window:Paint(sign, 'accent')
	end)
	return button
end

local function NumberBox(kit, window, parent, spec)
	local box = CreateFrame('Frame', nil, parent)
	box:SetSize(spec.boxWidth or SLIDER.box, SLIDER.step)
	box:SetPoint('RIGHT')
	if spec.compact then
		kit.Box(box, 'input', 'inputEdge')
	else
		window:Fill(box, 'input'):SetAllPoints()
	end

	box.edit = kit.EditBox(box)
	box.edit:SetAllPoints()
	box.edit:SetJustifyH('CENTER')
	box.edit:SetMaxLetters(spec.precise and 24 or 8)
	return box
end

local function SliderBar(kit, window, parent, spec, step)
	local bar = CreateFrame('Slider', nil, parent)
	bar:SetOrientation('HORIZONTAL')
	bar:SetHeight(parent:GetHeight())
	bar:SetMinMaxValues(spec.min, spec.max)
	bar:SetValueStep(step)
	bar:SetObeyStepOnDrag(true)
	bar:SetThumbTexture(BUILib.GetLibMedia('smoothdisc'))

	local knob = bar:GetThumbTexture()
	knob:SetSize(SLIDER.knob, SLIDER.knob)
	knob:SetDrawLayer('OVERLAY')
	window:Paint(knob, 'text')

	local track = window:Fill(bar, 'control', 'ARTWORK')
	track:SetPoint('LEFT', SLIDER.knob / 2, 0)
	track:SetPoint('RIGHT', -SLIDER.knob / 2, 0)
	track:SetHeight(SLIDER.track)

	local fill = window:Fill(bar, 'accent', 'ARTWORK', 1)
	fill:SetPoint('LEFT', track)
	fill:SetPoint('RIGHT', knob, 'CENTER')
	fill:SetHeight(SLIDER.track)
	return bar
end

local function Slider(kit, window, parent, width, spec)
	local frame = CreateFrame('Frame', nil, parent)
	frame:SetSize(width, spec.compact and COMPACT_HEIGHT or CONTROL_HEIGHT)

	-- some ends depend on another setting
	if spec.range then spec.min, spec.max = spec.range() end
	local step = spec.step or 1
	local pattern = NumberPattern(step)
	local box = NumberBox(kit, window, frame, spec)
	local bar = SliderBar(kit, window, frame, spec, step)
	local plus = StepButton(kit, window, frame, 'plus')
	local minus = StepButton(kit, window, frame, 'minus')
	plus:SetPoint('RIGHT', box, 'LEFT', -SLIDER.gap, 0)
	minus:SetPoint('LEFT')
	bar:SetPoint('LEFT', minus, 'RIGHT', SLIDER.gap, 0)
	bar:SetPoint('RIGHT', plus, 'LEFT', -SLIDER.gap, 0)
	frame.slider = bar

	local function Snap(value)
		return math.clamp(spec.min + math.round((value - spec.min) / step) * step, spec.min, spec.max)
	end

	-- a precise one keeps what was typed, only dragging goes in steps
	local function Settle(value)
		return spec.precise and math.clamp(value, spec.min, spec.max) or Snap(value)
	end

	local isMovingBar = false

	local function ShowNumber(value)
		box.edit:SetText(spec.format and spec.format(value) or pattern:format(value))
	end

	local function Show(value)
		isMovingBar = true
		bar:SetValue(value)
		isMovingBar = false
		ShowNumber(value)
	end

	local function Set(value)
		Show(value)
		spec.set(value)
	end

	bar:SetScript('OnValueChanged', function(_, value, userInput)
		if isMovingBar then return end

		value = Snap(value)
		ShowNumber(value)
		if userInput then spec.set(value) end
	end)
	minus:SetScript('OnClick', function() Set(Snap(bar:GetValue() - step)) end)
	plus:SetScript('OnClick', function() Set(Snap(bar:GetValue() + step)) end)

	box.edit:SetScript('OnEnterPressed', function(edit)
		local typed = tonumber(edit:GetText())
		if typed then Set(Settle(typed)) end
		edit:ClearFocus()
	end)
	box.edit:SetScript('OnEscapePressed', box.edit.ClearFocus)
	box.edit:SetScript('OnEditFocusLost', function() ShowNumber(Settle(spec.get())) end)
	window:Bind(frame, function()
		if spec.range then
			spec.min, spec.max = spec.range()
			isMovingBar = true
			bar:SetMinMaxValues(spec.min, spec.max)
		end
		Show(Settle(spec.get()))
	end)
	return frame
end

local function Input(kit, window, parent, width, spec)
	local box = CreateFrame('Frame', nil, parent)
	box:SetSize(width, CONTROL_HEIGHT)
	if spec.square then
		kit.Box(box, 'textbox', 'inputEdge')
	else
		kit.RoundBox(box, FIELD.radius, 'textbox', 'inputEdge')
	end

	local edit = kit.EditBox(box)
	edit:SetPoint('LEFT', FIELD.pad, 0)
	edit:SetPoint('RIGHT', -FIELD.pad, 0)
	edit:SetHeight(CONTROL_HEIGHT)
	box.edit = edit
	local hint = kit.Hint(edit, spec.placeholder, 'faint')

	local function Show()
		edit:SetText(spec.get())
		hint:SetShown(edit:GetText() == '')
	end

	local function Commit()
		edit:HighlightText(0, 0)
		hint:SetShown(edit:GetText() == '')
		if edit:GetText() ~= spec.get() then spec.set(edit:GetText()) end
	end

	edit:SetScript('OnTextChanged', function() hint:SetShown(edit:GetText() == '') end)
	edit:SetScript('OnEditFocusLost', Commit)
	edit:SetScript('OnEnterPressed', edit.ClearFocus)
	edit:SetScript('OnEscapePressed', function()
		Show()
		edit:ClearFocus()
	end)

	kit.ClickToType(box, edit)
	window:Bind(box, Show)
	return box
end

local function Search(kit, window, parent, placeholder, onChange)
	local box = CreateFrame('Frame', nil, parent)
	box:SetSize(SEARCH.width, CONTROL_HEIGHT)
	kit.Box(box, 'input', 'inputEdge')

	local icon = box:CreateTexture(nil, 'ARTWORK')
	icon:SetTexture('Interface\\Common\\UI-Searchbox-Icon')
	icon:SetSize(SEARCH.icon, SEARCH.icon)
	icon:SetPoint('LEFT', 12, -1)
	window:Paint(icon, 'muted')

	local edit = kit.EditBox(box)
	edit:SetPoint('LEFT', icon, 'RIGHT', 8, 1)
	edit:SetPoint('RIGHT', -30, 0)
	edit:SetHeight(20)
	local hint = kit.Hint(edit, placeholder, 'muted')

	local clear = CreateFrame('Button', nil, box)
	clear:SetSize(22, 22)
	clear:SetPoint('RIGHT', -6, 0)
	clear:Hide()
	local cross = kit.Glyph(clear, 'x', 10, 'faint')
	cross:SetPoint('CENTER')

	local function Changed()
		local text = edit:GetText()
		hint:SetShown(text == '')
		clear:SetShown(text ~= '')
		onChange(text:lower())
	end

	local function Clear()
		edit:SetText('')
		edit:ClearFocus()
		Changed()
	end

	clear:SetScript('OnEnter', function() window:Paint(cross, 'text') end)
	clear:SetScript('OnLeave', function() window:Paint(cross, 'faint') end)
	clear:SetScript('OnClick', Clear)
	edit:SetScript('OnEscapePressed', Clear)
	edit:SetScript('OnEnterPressed', edit.ClearFocus)
	edit:SetScript('OnTextChanged', function(_, userInput)
		if userInput then Changed() end
	end)
	kit.ClickToType(box, edit)
	return box
end

Layout.ExtendKit(function(kit, window)
	function kit.EditBox(parent)
		local edit = CreateFrame('EditBox', nil, parent)
		edit:SetAutoFocus(false)
		BUILib.WriteFont(edit, BUILib.Font, 12, '')
		window:Paint(edit, 'text')
		return window:SetFontRole(edit, 'control')
	end

	-- the grey text while the field is empty
	function kit.Hint(edit, text, role)
		local hint = kit.Text(edit, text, 12, role)
		hint:SetPoint('LEFT')
		hint:SetPoint('RIGHT')
		hint:SetWordWrap(false)
		return hint
	end

	function kit.ClickToType(box, edit)
		box:EnableMouse(true)
		box:SetScript('OnMouseDown', function() edit:SetFocus() end)
	end

	function kit.Slider(parent, width, spec)
		return Slider(kit, window, parent, width, spec)
	end

	function kit.Input(parent, width, spec)
		return Input(kit, window, parent, width, spec)
	end

	function kit.Search(parent, placeholder, onChange)
		return Search(kit, window, parent, placeholder, onChange)
	end
end)

local function Tab(kit, window, parent, text)
	local tab = CreateFrame('Button', nil, parent)
	tab.label = kit.Text(tab, text, 13, 'muted', nil, 'title')
	tab.label:SetPoint('TOP', 0, -4)
	tab:SetSize(math.ceil(tab.label:GetStringWidth()), TABS.height)

	tab.underline = window:Fill(tab, 'text', 'OVERLAY')
	tab.underline:SetPoint('BOTTOMLEFT', 0, -1)
	tab.underline:SetPoint('BOTTOMRIGHT', 0, -1)
	tab.underline:SetHeight(2)
	return tab
end

Layout.ExtendKit(function(kit, window)
	local function Avatar(parent, size)
		local avatar = CreateFrame('Frame', nil, parent)
		avatar:SetSize(size, size)
		kit.Disc(avatar, size, 'secondary'):SetPoint('CENTER')
		return avatar
	end

	function kit.IconAvatar(parent, size, icon)
		local avatar = Avatar(parent, size)
		kit.Glyph(avatar, icon, 13, 'secondaryText', 'OVERLAY'):SetPoint('CENTER')
		return avatar
	end

	function kit.Initials(parent, size, text)
		local avatar = Avatar(parent, size)
		window:Text(avatar, text, 11, 'secondaryText'):SetPoint('CENTER')
		return avatar
	end

	function kit.Status(parent, text)
		local status = CreateFrame('Frame', nil, parent)
		kit.Disc(status, 7, 'accent'):SetPoint('LEFT')
		local label = kit.Text(status, text, 12, 'text')
		label:SetPoint('LEFT', 14, 0)

		window:Bind(status, function()
			-- it can get here before the label did, and then it measures the old font
			window:Paint(label, 'text')
			status:SetSize(14 + math.ceil(label:GetStringWidth()), 16)
		end)
		return status
	end

	function kit.RowTitle(row, name, sub, x, width)
		local title = kit.Text(row, name, 12, 'text', width)
		title:SetPoint('LEFT', x, sub and ROW.titleLift or 0)
		title:SetWordWrap(false)
		if not sub then return title end

		local subtitle = kit.Text(row, sub, 11, 'muted', width)
		subtitle:SetPoint('LEFT', x, -ROW.subDrop)
		subtitle:SetWordWrap(false)
		return title, subtitle
	end

	function kit.PreviewBand(parent, width, height)
		local band = CreateFrame('Frame', nil, parent)
		band:SetSize(width, height)
		kit.RoundBox(band, CARD_RADIUS, 'card', 'cardEdge')
		return band
	end

	function kit.ChoiceCard(parent, x, y, width, height, isPicked, onClick)
		local card = CreateFrame('Button', nil, parent)
		card:SetPoint('TOPLEFT', x, -y)
		card:SetSize(width, height)
		card:SetScript('OnClick', onClick)

		local edge = kit.RoundBox(card, CARD_RADIUS, 'card', isPicked and 'accent' or 'cardEdge')
		card.ring = kit.Disc(card, RING.size, isPicked and 'accent' or 'faint')
		card.ring:SetPoint('TOPRIGHT', -RING.inset, -RING.inset)
		if isPicked then
			kit.Glyph(card, 'check', RING.check, 'onAccent', 'OVERLAY'):SetPoint('CENTER', card.ring)
		else
			kit.Disc(card, RING.size - 3, 'card', 'ARTWORK', 1):SetPoint('CENTER', card.ring)
			card:SetScript('OnEnter', function() window:Paint(edge, 'faint') end)
			card:SetScript('OnLeave', function() window:Paint(edge, 'cardEdge') end)
		end
		return card
	end

	-- hands back where the content starts, and a way to pick a tab from outside
	function kit.Tabs(parent, y, labels, onSelect)
		local bottom = y + TABS.height
		local rule = kit.DottedRule(parent)
		rule:SetPoint('TOPLEFT', 0, -bottom)
		rule:SetPoint('TOPRIGHT', 0, -bottom)

		local tabs = {}
		local selected = 1

		local function Refresh()
			for index, tab in ipairs(tabs) do
				local isSelected = index == selected
				window:Paint(tab.label, (isSelected or tab:IsMouseOver()) and 'text' or 'muted')
				tab.underline:SetShown(isSelected)
			end
		end

		local function Select(index)
			selected = index
			Refresh()
			onSelect(index)
		end

		local x = 0
		for index, text in ipairs(labels) do
			local tab = Tab(kit, window, parent, text)
			tab:SetPoint('TOPLEFT', x, -y)
			tab:SetScript('OnEnter', Refresh)
			tab:SetScript('OnLeave', Refresh)
			tab:SetScript('OnClick', function() Select(index) end)
			tabs[index] = tab
			x = x + tab:GetWidth() + TABS.gap
		end
		Refresh()
		return bottom + 1, Select
	end
end)

local Section = {}
Section.__index = Section
Layout.TableSection = Section

function Section:AddRow(search)
	local row = CreateFrame('Frame', nil, self.panel)
	row:SetSize(self.panelWidth, ROW.height)
	local stripe = self.window:Fill(row, 'panel')
	stripe:SetAllPoints()
	table.insert(self.rows, { frame = row, stripe = stripe, search = search:lower() })
	return row
end

function Section:Layout(y, query)
	self:Measure()
	local shown, height = 0, self.headHeight
	for _, row in ipairs(self.rows) do
		local isMatch = query == '' or row.search:find(query, 1, true) ~= nil
		row.frame:SetShown(isMatch)
		if isMatch then
			shown = shown + 1
			row.stripe:SetShown(shown % 2 == 1)
			row.frame:ClearAllPoints()
			row.frame:SetPoint('TOPLEFT', 0, -height)
			height = height + row.frame:GetHeight()
		end
	end

	if shown == 0 and query ~= '' then
		self.frame:Hide()
		return y
	end
	return self:Place(y, height)
end

function Section:Place(y, panelHeight)
	self.panel:SetHeight(panelHeight)
	local height = self.panelTop + panelHeight + (self.isLast and 0 or SECTION.pad + 1)
	self.frame:ClearAllPoints()
	self.frame:SetPoint('TOPLEFT', 0, -y)
	self.frame:SetHeight(height)
	self.frame:Show()
	return y + height
end

local function ButtonsWidth(section)
	local width = 0
	for _, button in ipairs(section.buttons) do width = width + button:GetWidth() + SECTION.buttonGap end
	return width
end

-- the line stops before the buttons and the reset link
local function EndTitleLine(section)
	if not section.line then return end

	local room = ButtonsWidth(section)
	local link = section.titleLink
	if link and link:IsShown() then room = room + link:GetWidth() + SECTION.buttonGap end
	if room > 0 then room = room - SECTION.buttonGap + SECTION.captionGap end
	section.line:SetPoint('RIGHT', section.strip, 'RIGHT', -room, 0)
end

function Section:AddTitleLink(link)
	self.titleLink = link
	if self.buttons[1] then
		link:SetPoint('RIGHT', self.buttons[1], 'LEFT', -SECTION.buttonGap, 0)
	else
		link:SetPoint('TOPRIGHT', 0, -(SECTION.pad + SECTION.titleDrop))
	end
	link:HookScript('OnShow', function() EndTitleLine(self) end)
	link:HookScript('OnHide', function() EndTitleLine(self) end)
	EndTitleLine(self)
end

function Section:Measure()
	local Height = self.kit.Height
	local titleHeight = Height(self.title)
	local headHeight = self.line and SECTION.titleDrop + titleHeight or 0
	if self.description then
		self.description:SetWidth(self.panelWidth - ButtonsWidth(self) - SECTION.sideGap)
		headHeight = headHeight + SECTION.textGap + Height(self.description)
	end

	local rightmost = self.buttons[#self.buttons]
	if rightmost then
		-- no description, so the button sits level with the title
		local drop = self.description and 0 or math.floor((CONTROL_HEIGHT - titleHeight) / 2)
		rightmost:ClearAllPoints()
		rightmost:SetPoint('BOTTOMRIGHT', self.frame, 'TOPRIGHT', 0, -(SECTION.pad + headHeight + drop))
	end

	self.panelTop = SECTION.pad + headHeight + (headHeight > 0 and SECTION.panelGap or 0)
	self.panel:ClearAllPoints()
	self.panel:SetPoint('TOPLEFT', 0, -self.panelTop)
	EndTitleLine(self)
end

local function SectionTitle(section, text)
	local kit, frame = section.kit, section.frame
	-- upper would wreck a color code
	local caption = text and (text:find('|', 1, true) and text or text:upper())
	section.title = kit.Text(frame, caption, 11, 'text', nil, 'title')
	section.title:SetPoint('TOPLEFT', 0, -(SECTION.pad + SECTION.titleDrop))

	-- as tall as the title, or the line hangs crooked
	section.strip = CreateFrame('Frame', nil, frame)
	section.strip:SetPoint('TOPLEFT', section.title)
	section.strip:SetPoint('BOTTOMLEFT', section.title)
	section.strip:SetWidth(section.panelWidth)
	if text then section.line = kit.CaptionLine(section.strip, section.title) end
end

local function SectionButtons(section, buttons)
	for index, spec in ipairs(buttons) do
		section.buttons[index] = section.kit.Button(section.frame, spec.text, spec.style, spec.onClick, spec.icon, spec.active)
	end
	for index = #buttons - 1, 1, -1 do
		section.buttons[index]:SetPoint('RIGHT', section.buttons[index + 1], 'LEFT', -SECTION.buttonGap, 0)
	end
end

local function SectionColumns(section, columns)
	local panel = section.panel
	section.headHeight = COLUMNS.height
	for _, column in ipairs(columns) do
		local text, x = unpack(column)
		section.kit.Text(panel, text:upper(), COLUMNS.size, 'text', nil, 'title'):SetPoint('TOPLEFT', x, -COLUMNS.y)
	end

	local underline = section.window:Fill(panel, 'rule', 'ARTWORK')
	underline:SetPoint('TOPLEFT', ROW.inset, -(COLUMNS.height - 1))
	underline:SetPoint('TOPRIGHT', -ROW.inset, -(COLUMNS.height - 1))
	Widget.HairlineHeight(underline)
end

Layout.ExtendKit(function(kit, window)
	function kit.Section(parent, width, spec)
		local frame = CreateFrame('Frame', nil, parent)
		frame:SetWidth(width)
		local section = setmetatable({ kit = kit, window = window, frame = frame, panelWidth = width, rows = {}, buttons = {} }, Section)

		SectionTitle(section, spec.title)
		if spec.buttons then SectionButtons(section, spec.buttons) end
		if spec.description then
			section.description = kit.Text(frame, spec.description, 12, 'muted')
			section.description:SetWordWrap(true)
			section.description:SetSpacing(4)
			section.description:SetPoint('TOPLEFT', section.title, 'BOTTOMLEFT', 0, -SECTION.textGap)
		end

		section.panel = CreateFrame('Frame', nil, frame)
		section.panel:SetWidth(width)
		section:Measure()
		if spec.columns then SectionColumns(section, spec.columns) end
		return section
	end
end)

-- hands back the leftmost one, the search box goes next to it
local function HeaderTools(kit, window, parent, tools, anchor)
	local gap = HEADER.toolInset
	for index = #tools, 1, -1 do
		local spec = tools[index]
		local tool
		if spec.icon == 'enable' then
			tool = kit.Switch(parent, spec.get, function(value)
				spec.set(value)
				window:Repaint()
			end)
		else
			tool = kit.Tool(parent, spec)
		end

		if anchor then
			tool:SetPoint('RIGHT', anchor, 'LEFT', -gap, 0)
		else
			tool:SetPoint('RIGHT', parent, 'TOPRIGHT', 0, -SEARCH.height / 2)
		end
		anchor = tool
		gap = HEADER.toolGap

		if spec.icon == 'enable' then
			anchor = kit.Text(parent, spec.label or 'Enabled', 13, 'text')
			anchor:SetPoint('RIGHT', tool, 'LEFT', -HEADER.labelGap, 0)
		end
	end
	return anchor
end

local function BackButton(kit, window, parent, back)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(HEADER.back, HEADER.back)
	button:SetPoint('TOPLEFT', 0, -2)
	button:SetScript('OnClick', back.onClick)

	local disc = kit.Disc(button, HEADER.back, 'text')
	disc:SetAllPoints()
	local chevron = kit.Glyph(button, 'dropdown', 12, 'page', 'OVERLAY')
	chevron:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	chevron:SetPoint('CENTER', -1, 0)

	button:SetScript('OnEnter', function()
		window:Paint(disc, 'accent')
		Widget.ShowTip(button, 'Back to ' .. back.label)
	end)
	button:SetScript('OnLeave', function()
		window:Paint(disc, 'text')
		Widget.HideTip()
	end)
	return button
end

-- name on the left, picture right under it, no lines anywhere
local function PlainHead(kit, window, head, spec, onSearch, inset)
	kit.Text(head, spec.title, HEADER.plainSize, 'text'):SetPoint('LEFT', head, 'TOPLEFT', 0, -SEARCH.height / 2)
	local leftmost = HeaderTools(kit, window, head, spec.tools)
	if onSearch then kit.Search(head, spec.placeholder, onSearch):SetPoint('RIGHT', leftmost, 'LEFT', -HEADER.toolInset, 0) end

	local top = SEARCH.height + HEADER.plainGap
	local preview = spec.preview
	if not preview then return top, top, {} end

	local height = preview.height or PREVIEW.plainHeight
	local card = kit.ArtCard(head, head:GetWidth() - inset, height, preview.art, preview.title)
	card:SetPoint('TOPLEFT', inset, -top)
	preview.build(card, kit)
	return top, top + height, { card }
end

local function RuledHead(kit, window, head, spec, onSearch, inset)
	local back = spec.back and BackButton(kit, window, head, spec.back)
	local title = kit.Text(head, spec.title, HEADER.size, 'text')
	if back then
		title:SetPoint('LEFT', back, 'RIGHT', 12, 0)
	else
		title:SetPoint('LEFT', head, 'TOPLEFT', 0, -SEARCH.height / 2)
	end

	local search = onSearch and kit.Search(head, spec.placeholder, onSearch)
	if search then search:SetPoint('RIGHT', head, 'TOPRIGHT', 0, -SEARCH.height / 2) end
	if spec.tools then HeaderTools(kit, window, head, spec.tools, search) end

	local function Rule(y)
		local rule = kit.DottedRule(head)
		rule:SetPoint('TOPLEFT', inset, -y)
		rule:SetPoint('TOPRIGHT', 0, -y)
		return rule
	end

	local top = SEARCH.height + HEADER.gap
	Rule(top)
	top = top + 1
	local preview = spec.preview
	if not preview then return top, top, {} end

	local band = kit.PreviewBand(head, head:GetWidth() - inset, preview.height)
	band:SetPoint('TOPLEFT', inset, -(top + PREVIEW.gap))
	preview.build(band, kit)
	local bottom = top + PREVIEW.gap + preview.height + PREVIEW.gap
	return top, bottom + 1, { band, Rule(bottom) }
end

-- the frame stays put at the top of the page, the block under it is what scrolls
function Layout.PinnedHead(tab, kit, window, spec, onSearch, inset)
	local block = CreateFrame('Frame', nil, tab.child)
	block:SetWidth(tab.width)
	local frame = CreateFrame('Frame', nil, tab.pinned)
	frame:SetPoint('TOPLEFT')
	frame:SetSize(tab.width, 1)

	local Head = spec.plain and PlainHead or RuledHead
	local shortHeight, fullHeight, previewParts = Head(kit, window, frame, spec, onSearch, inset or 0)
	local head = { frame = frame, block = block, shortHeight = shortHeight }

	function head.ShowPreview(isShown)
		for _, part in ipairs(previewParts) do part:SetShown(isShown) end
		local height = isShown and fullHeight or shortHeight
		tab:SetPinnedHeight(height)
		return height
	end

	-- the block gets centered, the head isn't in there and has to follow
	local function Align()
		local blockLeft, pinnedLeft = block:GetLeft(), tab.pinned:GetLeft()
		if blockLeft and pinnedLeft then frame:SetPoint('TOPLEFT', math.floor(blockLeft - pinnedLeft + 0.5), 0) end
	end

	local function AlignNextFrame()
		BUILib.Defer(Align)
	end
	tab.frame:HookScript('OnSizeChanged', AlignNextFrame)
	tab.frame:HookScript('OnShow', AlignNextFrame)

	local function Settle()
		Align()
		tab:Refresh()
	end

	function head.FitBlock(height)
		block:SetHeight(height)
		block.layoutHeight = height
		BUILib.Defer(Settle)
	end

	function head.AddBlock(topMargin)
		Layout.Add(tab, block, topMargin)
		Settle()
	end

	head.height = head.ShowPreview(true)
	return head
end

-- a sheet over it eats the clicks, the frames in dims go pale
function Layout.DisableWhen(window, isDisabled, parent, dims)
	local blocker = CreateFrame('Frame', nil, parent)
	blocker:SetFrameLevel(parent:GetFrameLevel() + DISABLED.lift)
	blocker:EnableMouse(true)
	blocker:EnableMouseWheel(true)
	window:Bind(blocker, function()
		local isOff = isDisabled()
		blocker:SetShown(isOff)
		for _, frame in ipairs(dims) do frame:SetAlpha(isOff and DISABLED.alpha or 1) end
	end)
	return blocker
end

function Layout.TablePage(tab, shell, spec)
	local window = shell.window
	local kit = Layout.TableKit(window)
	local page = { tabContents = {}, currentTab = 1 }
	local panes = {}
	local query = ''
	local contentTop = 0
	local SelectTab

	local head = Layout.PinnedHead(tab, kit, window, spec, function(text)
		query = text
		page:Resize()
	end)

	local function BuildPane(index)
		local frame = CreateFrame('Frame', nil, head.block)
		frame:SetAllPoints()
		frame:SetShown(index == page.currentTab)
		panes[index] = { frame = frame, sections = spec.tabs[index].build(kit, shell, frame, tab.width, page) }
	end

	function page:Resize()
		local y = contentTop
		for _, section in ipairs(panes[self.currentTab].sections) do y = section:Layout(y, query) end
		head.FitBlock(y + BOTTOM_GAP)
	end

	function page:SetTab(index)
		if SelectTab and panes[index] then SelectTab(index) end
	end

	function page:RebuildCurrent()
		local frame = panes[self.currentTab].frame
		frame:Hide()
		frame:SetParent(nil)
		BuildPane(self.currentTab)
		self:Resize()
	end

	if #spec.tabs > 1 then
		local labels = {}
		for index, pane in ipairs(spec.tabs) do labels[index] = pane.label end
		contentTop, SelectTab = kit.Tabs(head.block, 0, labels, function(index)
			panes[page.currentTab].frame:Hide()
			page.currentTab = index
			panes[index].frame:Show()
			page:Resize()
		end)
	end

	for index in ipairs(spec.tabs) do
		page.tabContents[index] = tab
		BuildPane(index)
	end
	if spec.disabled then Layout.DisableWhen(window, spec.disabled, head.block, { head.block }):SetAllPoints() end

	page:Resize()
	head.AddBlock(SelectTab and TABS.margin or -Layout.DEFAULT_PADDING)
	return page
end
