local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local SIZE = {
	width = 272,
	pad = 14,
	wheel = 200,
	wheelInner = 52,
	wheelOuter = 97,
	wheelCrop = 28 / 256,
	readoutHeight = 18,
	readoutGap = 6,
	readoutBox = 46,
	knob = 14,
	cross = 14,
	crossArm = 2,
	sliderHeight = 32,
	sliderGap = 6,
	trackRadius = 4,
	rowHeight = 28,
	dot = 16,
	dotCount = 13,
	labelHeight = 14,
	gap = 12,
	anchorGap = 8,
	screenMargin = 8,
}
SIZE.inner = SIZE.width - SIZE.pad * 2

local COLOR = {
	edge = { 0.19, 0.2, 0.23, 1 },
	text = { 0.93, 0.94, 0.95, 1 },
	label = { 0.5, 0.53, 0.58, 1 },
	hint = { 0.36, 0.38, 0.42, 1 },
	dotEdge = { 0.02, 0.022, 0.026, 1 },
	knobShadow = { 0, 0, 0, 0.5 },
}

local CLASS_ORDER = {
	'DEATHKNIGHT', 'DEMONHUNTER', 'DRUID', 'EVOKER', 'HUNTER',
	'MAGE', 'MONK', 'PALADIN', 'PRIEST', 'ROGUE',
	'SHAMAN', 'WARLOCK', 'WARRIOR',
}

local UNDERLINE_POINT = { RIGHT = 'BOTTOMRIGHT', CENTER = 'BOTTOM' }

local recentColors = {}
local picker
local lastClosedAnchor, lastClosedTime

local function HSVtoRGB(hue, saturation, value)
	if saturation == 0 then return value, value, value end

	hue = hue * 6
	local sector = math.floor(hue)
	local fraction = hue - sector
	local low = value * (1 - saturation)
	local falling = value * (1 - saturation * fraction)
	local rising = value * (1 - saturation * (1 - fraction))

	if sector == 0 then return value, rising, low end
	if sector == 1 then return falling, value, low end
	if sector == 2 then return low, value, rising end
	if sector == 3 then return low, falling, value end
	if sector == 4 then return rising, low, value end
	return value, low, falling
end

local function RGBtoHSV(red, green, blue)
	local maxChannel = math.max(red, green, blue)
	local delta = maxChannel - math.min(red, green, blue)
	if maxChannel == 0 then return 0, 0, maxChannel end
	if delta == 0 then return 0, 0, maxChannel end

	local hue
	if maxChannel == red then
		hue = ((green - blue) / delta) % 6
	elseif maxChannel == green then
		hue = (blue - red) / delta + 2
	else
		hue = (red - green) / delta + 4
	end
	return (hue / 6) % 1, delta / maxChannel, maxChannel
end

local function Byte(fraction)
	return math.floor(fraction * 255 + 0.5)
end

local function RGBtoHex(red, green, blue)
	return ('%02X%02X%02X'):format(Byte(red), Byte(green), Byte(blue))
end

local function HexToRGB(text)
	local hex = text:match('^%s*#?(%x%x%x%x%x%x)%s*$')
	if not hex then return nil end

	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

local function Same(color, red, green, blue)
	return math.abs(color[1] - red) < 0.01 and math.abs(color[2] - green) < 0.01 and math.abs(color[3] - blue) < 0.01
end

local function Favorites()
	local general = Theme.GetDBGetter()().general
	local stored = general.colorPickerFavorites or {}

	local keys = {}
	for key in pairs(stored) do
		if type(key) == 'number' then table.insert(keys, key) end
	end
	table.sort(keys)

	local list = {}
	for _, key in ipairs(keys) do table.insert(list, stored[key]) end
	general.colorPickerFavorites = list
	return list
end

local function AddRecent(red, green, blue, alpha)
	for index = #recentColors, 1, -1 do
		if Same(recentColors[index], red, green, blue) then table.remove(recentColors, index) end
	end
	table.insert(recentColors, 1, { red, green, blue, alpha })
	recentColors[SIZE.dotCount + 1] = nil
end

local function Solid(parent, layer, subLevel)
	local texture = parent:CreateTexture(nil, layer, nil, subLevel)
	texture:SetTexture(Widget.WHITE)
	return texture
end

local EDGES = {
	{ 'TOPLEFT', 'TOPRIGHT', Widget.HairlineHeight },
	{ 'BOTTOMLEFT', 'BOTTOMRIGHT', Widget.HairlineHeight },
	{ 'TOPLEFT', 'BOTTOMLEFT', Widget.HairlineWidth },
	{ 'TOPRIGHT', 'BOTTOMRIGHT', Widget.HairlineWidth },
}

local function Panel(parent, fillColor, edgeColor, layer, subLevel)
	local fill = Solid(parent, layer, subLevel)
	fill:SetAllPoints()
	fill:SetVertexColor(unpack(fillColor))

	for _, side in ipairs(EDGES) do
		local edge = Solid(parent, layer, subLevel + 1)
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		side[3](edge)
		edge:SetVertexColor(unpack(edgeColor))
	end
	return fill
end

local function Disc(parent, size, subLevel)
	local disc = parent:CreateTexture(nil, 'OVERLAY', nil, subLevel)
	disc:SetTexture(BUILib.GetLibMedia('smoothdisc'))
	disc:SetSize(size, size)
	disc:SetPoint('CENTER')
	return disc
end

local function Checker(parent)
	local texture = parent:CreateTexture(nil, 'BACKGROUND', nil, 0)
	texture:SetTexture(BUILib.GetLibMedia('checker'), 'REPEAT', 'REPEAT', 'NEAREST')
	texture:SetHorizTile(true)
	texture:SetVertTile(true)
	return texture
end

local function Knob(parent)
	local knob = CreateFrame('Frame', nil, parent)
	knob:SetSize(SIZE.knob, SIZE.knob)
	knob:SetFrameLevel(parent:GetFrameLevel() + 5)

	Disc(knob, SIZE.knob + 2, 0):SetVertexColor(unpack(COLOR.knobShadow))
	Disc(knob, SIZE.knob, 1):SetVertexColor(1, 1, 1, 1)
	knob.fill = Disc(knob, SIZE.knob - 4, 2)
	return knob
end

local function Cross(parent)
	local cross = CreateFrame('Frame', nil, parent)
	cross:SetSize(SIZE.cross, SIZE.cross)
	cross:SetFrameLevel(parent:GetFrameLevel() + 5)

	local arms = { { SIZE.cross, SIZE.crossArm }, { SIZE.crossArm, SIZE.cross } }
	for _, arm in ipairs(arms) do
		local shadow = Solid(cross, 'OVERLAY', 0)
		shadow:SetSize(arm[1] + 2, arm[2] + 2)
		shadow:SetPoint('CENTER')
		shadow:SetVertexColor(unpack(COLOR.knobShadow))

		local bar = Solid(cross, 'OVERLAY', 1)
		bar:SetSize(arm[1], arm[2])
		bar:SetPoint('CENTER')
	end
	return cross
end

local function Label(parent, text, color, size)
	local label = parent:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(label, BUILib.Font, size or 10, '')
	label:SetTextColor(unpack(color))
	label:SetText(text)
	return label
end

local function Caption(parent, text)
	return Label(parent, text:upper(), COLOR.label)
end

local function DottedRule(parent)
	local rule = parent:CreateTexture(nil, 'ARTWORK')
	rule:SetTexture(BUILib.GetLibMedia('dots'), 'REPEAT', 'REPEAT', 'NEAREST')
	rule:SetHorizTile(true)
	rule:SetWidth(SIZE.inner)
	Widget.HairlineHeight(rule)
	rule:SetVertexColor(unpack(COLOR.edge))
	return rule
end

local function Link(parent, text, onClick)
	local link = CreateFrame('Button', nil, parent)
	local label = Label(link, text, COLOR.text)
	label:SetPoint('RIGHT')
	link:SetSize(math.ceil(label:GetStringWidth()), SIZE.labelHeight)

	local function Paint()
		if link:IsMouseOver() then
			label:SetTextColor(Theme.GetAccent())
		else
			label:SetTextColor(unpack(COLOR.text))
		end
	end

	link:SetScript('OnEnter', Paint)
	link:SetScript('OnLeave', Paint)
	link:SetScript('OnClick', onClick)
	Theme.RegisterAccentElement(label, Paint)
	return link
end

local function Draggable(region, onMove)
	region:EnableMouse(true)
	region:SetScript('OnMouseDown', function()
		onMove()
		region:SetScript('OnUpdate', function()
			if IsMouseButtonDown('LeftButton') then return onMove() end
			region:SetScript('OnUpdate', nil)
		end)
	end)
end

local function CursorOffset(region)
	local scale = region:GetEffectiveScale()
	local cursorX, cursorY = GetCursorPosition()
	local centerX, centerY = region:GetCenter()
	return cursorX / scale - centerX, cursorY / scale - centerY
end

local function CursorFraction(region)
	local cursorX = GetCursorPosition() / region:GetEffectiveScale()
	return math.clamp((cursorX - region:GetLeft()) / region:GetWidth(), 0, 1)
end

local function Dot(parent)
	local dot = CreateFrame('Button', nil, parent)
	dot:SetSize(SIZE.dot, SIZE.dot)
	dot:RegisterForClicks('LeftButtonUp', 'RightButtonUp')

	local ring = Solid(dot, 'ARTWORK', 0)
	Widget.PixelPoint(ring, 'TOPLEFT', dot, 'TOPLEFT', -1, 1)
	Widget.PixelPoint(ring, 'BOTTOMRIGHT', dot, 'BOTTOMRIGHT', 1, -1)
	ring:SetVertexColor(1, 1, 1, 0.95)
	ring:Hide()

	local edge = Solid(dot, 'ARTWORK', 1)
	edge:SetAllPoints()
	edge:SetVertexColor(unpack(COLOR.dotEdge))

	local fill = Solid(dot, 'ARTWORK', 2)
	Widget.PixelPoint(fill, 'TOPLEFT', dot, 'TOPLEFT', 1, -1)
	Widget.PixelPoint(fill, 'BOTTOMRIGHT', dot, 'BOTTOMRIGHT', -1, 1)

	function dot:SetColor(color)
		self.color = color
		if color then fill:SetVertexColor(color[1], color[2], color[3], 1) end
	end

	function dot:SetActive(active)
		self.active = active
		ring:SetShown(active)
	end

	dot:SetScript('OnEnter', function()
		ring:Show()
		if dot.tooltip then Widget.ShowTip(dot, dot.tooltip) end
	end)
	dot:SetScript('OnLeave', function()
		ring:SetShown(dot.active)
		Widget.HideTip()
	end)
	return dot
end

local function Pill(parent)
	local pill = CreateFrame('Button', nil, parent)
	pill:SetSize(28, 14)
	pill.fill = Panel(pill, { 1, 1, 1, 1 }, COLOR.dotEdge, 'ARTWORK', 0)
	return pill
end

local function Button(parent, text, onClick)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(80, SIZE.rowHeight)

	button.fill = Solid(button, 'BACKGROUND', 0)
	button.fill:SetAllPoints()
	button.fill:SetVertexColor(0.16, 0.17, 0.2, 1)

	local hover = Solid(button, 'BACKGROUND', 2)
	hover:SetAllPoints()
	hover:SetVertexColor(1, 1, 1, 0.1)
	hover:Hide()

	button.label = button:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(button.label, BUILib.Font, 12, '')
	button.label:SetPoint('CENTER')
	button.label:SetText(text)

	button:SetScript('OnEnter', function() hover:Show() end)
	button:SetScript('OnLeave', function() hover:Hide() end)
	button:SetScript('OnClick', onClick)
	return button
end

local function UnderlinedBox(parent, width, height, fontSize, justify)
	local box = CreateFrame('EditBox', nil, parent)
	box:SetSize(width, height)
	box:SetAutoFocus(false)
	BUILib.WriteFont(box, BUILib.Font, fontSize, '')
	box:SetJustifyH(justify)
	box:SetTextColor(unpack(COLOR.text))

	box.underline = Solid(box, 'ARTWORK', 0)
	box.underline:SetPoint(UNDERLINE_POINT[justify])
	Widget.HairlineHeight(box.underline)
	box.underline:Hide()

	local measure = box:CreateFontString(nil, 'ARTWORK')
	BUILib.WriteFont(measure, BUILib.Font, fontSize, '')
	measure:Hide()

	box:SetScript('OnTextChanged', function()
		measure:SetText(box:GetText())
		box.underline:SetWidth(math.max(8, math.ceil(measure:GetStringWidth())))
	end)
	box:SetScript('OnEscapePressed', box.ClearFocus)
	box:SetScript('OnEditFocusGained', function()
		box.underline:SetVertexColor(Theme.GetAccent())
		box.underline:Show()
		box:HighlightText()
	end)
	return box
end

local function ValueBox(parent, width, justify, tooltip)
	local box = UnderlinedBox(parent, width, 18, 12, justify)
	box:SetHitRectInsets(-8, -4, -4, -2)
	Widget.Tooltip(box, tooltip)
	return box
end

local function Slider(parent, spec)
	local row = CreateFrame('Frame', nil, parent)
	row:SetSize(SIZE.inner, SIZE.sliderHeight)
	row.spec = spec

	local label = Label(row, spec.label, COLOR.text, 11)
	label:SetPoint('TOPLEFT')
	row.value = ValueBox(row, 60, 'RIGHT', 'Click to type a value')
	row.value:SetPoint('TOPRIGHT', 0, 2)

	local track = CreateFrame('Frame', nil, row)
	track:SetSize(SIZE.inner, 8)
	track:SetPoint('BOTTOMLEFT')
	if spec.alpha then
		local checker = Checker(track)
		checker:SetPoint('TOPLEFT', SIZE.trackRadius, 0)
		checker:SetPoint('BOTTOMRIGHT', -SIZE.trackRadius, 0)
	end

	row.pieces = Widget.DrawRoundedRect(track, SIZE.trackRadius, { 0.14, 0.15, 0.175, 1 }, 'ARTWORK', 0, 0)
	row.track = track
	row.knob = Knob(track)
	return row
end

local function PopoverOf(region)
	local parent = region:GetParent()
	while parent do
		if parent._paintOwner then return parent end
		parent = parent:GetParent()
	end
end

local function Position(frame, anchor)
	frame:ClearAllPoints()
	local parentScale = UIParent:GetEffectiveScale()
	local scale = anchor:GetEffectiveScale()
	Widget.MatchScale(frame, anchor)

	local screenWidth = UIParent:GetWidth() * parentScale / scale
	local screenHeight = UIParent:GetHeight() * parentScale / scale
	local width = frame:GetWidth()
	local height = frame:GetHeight()
	local margin = SIZE.screenMargin
	local left, top

	local popover = PopoverOf(anchor)
	if popover then
		left = popover:GetRight() + SIZE.anchorGap
		if left + width > screenWidth - margin then left = popover:GetLeft() - SIZE.anchorGap - width end
		top = popover:GetTop()
	else
		left = anchor:GetLeft()
		if left + width > screenWidth - margin then left = anchor:GetRight() - width end
		top = anchor:GetBottom() - SIZE.anchorGap
		if top - height < margin then top = anchor:GetTop() + SIZE.anchorGap + height end
	end

	left = math.max(margin, math.min(left, screenWidth - width - margin))
	top = math.max(height + margin, math.min(top, screenHeight - margin))
	frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', math.floor(left + 0.5), math.floor(top + 0.5))
end

local function Percent(fraction)
	return math.floor(fraction * 100 + 0.5) .. '%'
end

local function FromPercent(text)
	local number = tonumber(text:match('%d+%.?%d*'))
	return number and number / 100
end

local function ByteText(fraction)
	return tostring(Byte(fraction))
end

local function FromByte(text)
	local number = tonumber(text:match('%d+'))
	return number and number / 255
end

local function Degrees(fraction)
	return math.floor(fraction * 360 + 0.5) .. '°'
end

local function FromDegrees(text)
	local number = tonumber(text:match('%d+%.?%d*'))
	return number and (number / 360) % 1
end

local function BuildPicker()
	local frame = CreateFrame('Frame', 'BUILibColorPicker', UIParent)
	frame:SetWidth(SIZE.width)
	frame:EnableMouse(true)
	frame:Hide()
	Panel(frame, { 0.055, 0.06, 0.068, 0.98 }, COLOR.edge, 'BACKGROUND', 0)

	local title = Label(frame, 'Color', COLOR.text, 13)
	local after = Pill(frame)
	local before = Pill(frame)
	Widget.Tooltip(before, 'Back to the color you started with')

	local wheel = CreateFrame('Frame', nil, frame)
	wheel:SetSize(SIZE.wheel, SIZE.wheel)
	local ring = wheel:CreateTexture(nil, 'ARTWORK')
	ring:SetTexture(BUILib.GetLibMedia('wheel'))
	ring:SetAllPoints()
	ring:SetTexCoord(SIZE.wheelCrop, 1 - SIZE.wheelCrop, SIZE.wheelCrop, 1 - SIZE.wheelCrop)
	local wheelKnob = Cross(wheel)

	local center = CreateFrame('Frame', nil, wheel)
	center:SetSize(96, 96)
	center:SetPoint('CENTER')
	center:EnableMouse(true)

	local swatchLabel = Label(center, 'COLOR', COLOR.label, 18)
	swatchLabel:SetPoint('CENTER', 0, 16)

	local hexBox = UnderlinedBox(center, 120, 24, 18, 'CENTER')
	hexBox:SetPoint('CENTER', 0, -8)
	hexBox:SetMaxLetters(7)

	local copy = CreateFrame('Button', nil, center)
	local copyLabel = Label(copy, 'Copy', COLOR.text)
	copyLabel:SetPoint('CENTER')
	copy:SetSize(math.ceil(copyLabel:GetStringWidth()), SIZE.labelHeight)
	copy:SetPoint('CENTER', 0, -26)
	copy:SetScript('OnClick', function() hexBox:SetFocus() end)
	Widget.Tooltip(copy, 'Selects the hex so Ctrl+C copies it')

	local function Current()
		return HSVtoRGB(frame.h, frame.s, frame.v)
	end

	local function SetChannel(channel, fraction)
		local rgb = { Current() }
		rgb[channel] = fraction
		local hue, saturation, value = RGBtoHSV(rgb[1], rgb[2], rgb[3])
		if saturation > 0 then frame.h = hue end
		frame.s = saturation
		frame.v = value
	end

	local black = { 0, 0, 0, 1 }
	local brightEnd = { 0, 0, 0, 1 }
	local clearEnd = { 0, 0, 0, 0 }
	local solidEnd = { 0, 0, 0, 1 }

	local specs = {
		{
			label = 'Brightness',
			get = function() return frame.v end,
			set = function(value) frame.v = value end,
			text = Percent,
			parse = FromPercent,
			ends = function()
				brightEnd[1], brightEnd[2], brightEnd[3] = HSVtoRGB(frame.h, frame.s, 1)
				return black, brightEnd
			end,
		},
		{
			label = 'Opacity',
			alpha = true,
			get = function() return frame.a end,
			set = function(value) frame.a = value end,
			text = Percent,
			parse = FromPercent,
			ends = function()
				local red, green, blue = Current()
				clearEnd[1], clearEnd[2], clearEnd[3] = red, green, blue
				solidEnd[1], solidEnd[2], solidEnd[3] = red, green, blue
				return clearEnd, solidEnd
			end,
		},
	}

	local sliders = {}
	for index, spec in ipairs(specs) do sliders[index] = Slider(frame, spec) end

	local readouts = CreateFrame('Frame', nil, frame)
	readouts:SetSize(SIZE.inner, SIZE.readoutHeight * 2 + SIZE.readoutGap)

	local readoutSpecs = {
		{
			label = 'H',
			tooltip = 'Hue, the angle around the ring. Click to type a value in degrees.',
			get = function() return frame.h end,
			set = function(value) frame.h = value end,
			text = Degrees,
			parse = FromDegrees,
		},
		{
			label = 'S',
			tooltip = 'Saturation, how far the color sits from white. Click to type a percentage.',
			get = function() return frame.s end,
			set = function(value) frame.s = value end,
			text = Percent,
			parse = FromPercent,
		},
		{
			label = 'V',
			tooltip = 'Value, how bright the color is. Click to type a percentage.',
			get = function() return frame.v end,
			set = function(value) frame.v = value end,
			text = Percent,
			parse = FromPercent,
		},
	}
	for channel, names in ipairs({ { 'R', 'Red' }, { 'G', 'Green' }, { 'B', 'Blue' } }) do
		table.insert(readoutSpecs, {
			label = names[1],
			tooltip = names[2] .. ', 0 to 255. Click to type a value.',
			get = function() return (select(channel, Current())) end,
			set = function(value) SetChannel(channel, value) end,
			text = ByteText,
			parse = FromByte,
		})
	end

	local column = SIZE.inner / 3
	for index, spec in ipairs(readoutSpecs) do
		local label = Label(readouts, spec.label, COLOR.label, 11)
		local labelWidth = label:GetStringWidth()
		local groupWidth = labelWidth + 6 + SIZE.readoutBox
		local slot = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		label:SetPoint('TOPLEFT', math.floor((slot + 0.5) * column - groupWidth / 2), -(row * (SIZE.readoutHeight + SIZE.readoutGap) + 2))

		spec.box = ValueBox(readouts, SIZE.readoutBox, 'CENTER', spec.tooltip)
		spec.box:SetPoint('LEFT', label, 'RIGHT', 6, 0)
		spec.box:SetHitRectInsets(-(labelWidth + 10), -4, -4, -2)
	end

	local adjustCaption = Caption(frame, 'Adjust')
	local rule = DottedRule(frame)

	local sections = {}
	local function Section(caption)
		local dots = {}
		for index = 1, SIZE.dotCount do dots[index] = Dot(frame) end
		local section = { label = Caption(frame, caption), dots = dots }
		table.insert(sections, section)
		return section
	end

	local saved = Section('Saved')
	local recent = Section('Recent')
	local classes = Section('Class colors')
	for index, token in ipairs(CLASS_ORDER) do
		local dot = classes.dots[index]
		dot:SetColor({ RAID_CLASS_COLORS[token]:GetRGB() })
		dot.tooltip = LOCALIZED_CLASS_NAMES_MALE[token]
	end
	saved.hint = Label(frame, 'Nothing saved yet', COLOR.hint)
	recent.hint = Label(frame, 'Colors you pick show up here', COLOR.hint)

	local function Render(notify)
		local red, green, blue = Current()

		local angle = frame.h * 2 * math.pi
		local radius = SIZE.wheelInner + frame.s * (SIZE.wheelOuter - SIZE.wheelInner)
		wheelKnob:ClearAllPoints()
		wheelKnob:SetPoint('CENTER', wheel, 'CENTER', math.cos(angle) * radius, math.sin(angle) * radius)

		for _, spec in ipairs(readoutSpecs) do
			if not spec.box:HasFocus() then spec.box:SetText(spec.text(spec.get())) end
		end

		for _, slider in ipairs(sliders) do
			if slider:IsShown() then
				local spec = slider.spec
				local fraction = spec.get()
				Widget.PaintGradientRect(slider.track, slider.pieces, 'HORIZONTAL', spec.ends())
				slider.knob:ClearAllPoints()
				slider.knob:SetPoint('CENTER', slider.track, 'LEFT', fraction * SIZE.inner, 0)
				slider.knob.fill:SetVertexColor(red, green, blue, spec.alpha and frame.a or 1)
				if not slider.value:HasFocus() then slider.value:SetText(spec.text(fraction)) end
			end
		end

		before.fill:SetVertexColor(unpack(frame.original))
		after.fill:SetVertexColor(red, green, blue, frame.a)
		swatchLabel:SetTextColor(red, green, blue, 1)
		if not hexBox:HasFocus() then hexBox:SetText('#' .. RGBtoHex(red, green, blue)) end

		for _, section in ipairs(sections) do
			for _, dot in ipairs(section.dots) do
				dot:SetActive(dot.color ~= nil and Same(dot.color, red, green, blue))
			end
		end

		if notify then frame.callback(red, green, blue, frame.a, false, 'preview') end
	end
	frame.Render = Render

	local function SetColor(red, green, blue, alpha)
		local hue, saturation, value = RGBtoHSV(red, green, blue)
		if saturation > 0 then frame.h = hue end
		frame.s = saturation
		frame.v = value
		frame.a = frame.hasOpacity and alpha or 1
		Render(true)
	end

	Draggable(wheel, function()
		local offsetX, offsetY = CursorOffset(wheel)
		local distance = math.sqrt(offsetX * offsetX + offsetY * offsetY)
		frame.h = (math.atan2(offsetY, offsetX) / (2 * math.pi)) % 1
		frame.s = math.clamp((distance - SIZE.wheelInner) / (SIZE.wheelOuter - SIZE.wheelInner), 0, 1)
		Render(true)
	end)

	local function Typed(box, spec)
		box:SetScript('OnEnterPressed', function()
			local fraction = spec.parse(box:GetText())
			box:ClearFocus()
			if not fraction then return end

			spec.set(math.clamp(fraction, 0, 1))
			Render(true)
		end)
		box:SetScript('OnEditFocusLost', function()
			box.underline:Hide()
			Render()
		end)
	end

	for _, slider in ipairs(sliders) do
		Draggable(slider.track, function()
			slider.spec.set(CursorFraction(slider.track))
			Render(true)
		end)
		Typed(slider.value, slider.spec)
	end
	for _, spec in ipairs(readoutSpecs) do Typed(spec.box, spec) end

	before:SetScript('OnClick', function() SetColor(unpack(frame.original)) end)

	hexBox:SetScript('OnEnterPressed', function()
		local red, green, blue = HexToRGB(hexBox:GetText())
		hexBox:ClearFocus()
		if red then SetColor(red, green, blue, frame.a) end
	end)
	hexBox:SetScript('OnEditFocusLost', function()
		hexBox.underline:Hide()
		Render()
	end)

	local function RefreshSaved()
		local favorites = Favorites()
		for index, dot in ipairs(saved.dots) do
			dot:SetColor(favorites[index])
			dot:SetShown(favorites[index] ~= nil)
		end
		saved.hint:SetShown(#favorites == 0)
		saved.link:SetShown(#favorites < SIZE.dotCount)
	end

	local function RefreshRecent()
		for index, dot in ipairs(recent.dots) do
			dot:SetColor(recentColors[index])
			dot:SetShown(recentColors[index] ~= nil)
		end
		recent.hint:SetShown(#recentColors == 0)
		recent.link:SetShown(#recentColors > 0)
	end

	saved.link = Link(frame, 'Save this color', function()
		local red, green, blue = Current()
		table.insert(Favorites(), { red, green, blue, frame.a })
		RefreshSaved()
		Render()
	end)
	recent.link = Link(frame, 'Clear', function()
		wipe(recentColors)
		RefreshRecent()
		Render()
	end)

	for _, dot in ipairs(classes.dots) do
		dot:SetScript('OnClick', function() SetColor(dot.color[1], dot.color[2], dot.color[3], frame.a) end)
	end
	for index, dot in ipairs(saved.dots) do
		dot.tooltip = 'Right-click to remove'
		dot:SetScript('OnClick', function(_, mouseButton)
			if mouseButton ~= 'RightButton' then return SetColor(unpack(dot.color)) end

			table.remove(Favorites(), index)
			Widget.HideTip()
			RefreshSaved()
			Render()
		end)
	end
	for _, dot in ipairs(recent.dots) do
		dot:SetScript('OnClick', function() SetColor(unpack(dot.color)) end)
	end

	local function Finish()
		local red, green, blue = Current()
		AddRecent(red, green, blue, frame.a)
		frame.confirmed = true
		frame.callback(red, green, blue, frame.a, false, 'commit')
		frame:Hide()
	end
	frame.Finish = Finish

	local cancel = Button(frame, 'Cancel', function() frame:Hide() end)
	cancel.label:SetTextColor(0.86, 0.88, 0.9, 1)
	local done = Button(frame, 'Done', Finish)

	local function PaintDone(_, red, green, blue)
		done.fill:SetVertexColor(red, green, blue, 1)
		done.label:SetTextColor(Theme.ReadableOn(red, green, blue))
	end
	PaintDone(nil, Theme.GetAccent())
	Theme.RegisterAccentElement(done, PaintDone)
	done:SetPoint('BOTTOMRIGHT', -SIZE.pad, SIZE.pad)
	cancel:SetPoint('RIGHT', done, 'LEFT', -8, 0)

	local watcher = CreateFrame('Frame', nil, frame)
	watcher:SetScript('OnUpdate', function()
		if not frame.anchor:IsVisible() then return Finish() end

		local down = IsMouseButtonDown('LeftButton') or IsMouseButtonDown('RightButton')
		if down and not frame.wasDown and not frame:IsMouseOver() then
			if frame.anchor:IsMouseOver() then
				lastClosedAnchor = frame.anchor
				lastClosedTime = GetTime()
			end
			Finish()
		end
		frame.wasDown = down
	end)

	frame:SetScript('OnHide', function()
		if not frame.confirmed then frame.cancel() end
		frame.confirmed = nil
		frame.cancel = nil
		frame.callback = nil
		frame.anchor = nil
	end)

	local function Place(top, region, x)
		region:ClearAllPoints()
		region:SetPoint('TOPLEFT', x or SIZE.pad, -top)
	end

	local function PlaceRight(top, region)
		region:ClearAllPoints()
		region:SetPoint('TOPRIGHT', frame, 'TOPLEFT', SIZE.pad + SIZE.inner, -top)
	end

	function frame.Layout()
		local y = SIZE.pad
		Place(y + 3, title)
		PlaceRight(y + 3, after)
		before:ClearAllPoints()
		before:SetPoint('RIGHT', after, 'LEFT', -4, 0)

		y = y + 20 + SIZE.gap
		Place(y, wheel, SIZE.pad + math.floor((SIZE.inner - SIZE.wheel) / 2))
		y = y + SIZE.wheel + 6
		Place(y, readouts)
		y = y + readouts:GetHeight() + SIZE.gap
		Place(y, adjustCaption)
		y = y + SIZE.labelHeight + 6

		for _, slider in ipairs(sliders) do
			local shown = not slider.spec.alpha or frame.hasOpacity
			slider:SetShown(shown)
			if shown then
				Place(y, slider)
				y = y + SIZE.sliderHeight + SIZE.sliderGap
			end
		end

		y = y + SIZE.gap - SIZE.sliderGap
		Place(y, rule)
		y = y + 1 + SIZE.gap

		for _, section in ipairs(sections) do
			Place(y, section.label)
			if section.link then PlaceRight(y, section.link) end
			y = y + SIZE.labelHeight + 4

			for index, dot in ipairs(section.dots) do
				dot:ClearAllPoints()
				dot:SetPoint('TOPLEFT', SIZE.pad + (index - 1) * (SIZE.dot + 2), -y)
			end
			if section.hint then
				section.hint:ClearAllPoints()
				section.hint:SetPoint('LEFT', frame, 'TOPLEFT', SIZE.pad, -(y + SIZE.dot / 2))
			end
			y = y + SIZE.dot + SIZE.gap
		end

		frame:SetHeight(y + 2 + SIZE.rowHeight + SIZE.pad)
		RefreshSaved()
		RefreshRecent()
	end

	frame.fade = frame:CreateAnimationGroup()
	local fadeIn = frame.fade:CreateAnimation('Alpha')
	fadeIn:SetFromAlpha(0)
	fadeIn:SetToAlpha(1)
	fadeIn:SetDuration(0.12)
	fadeIn:SetSmoothing('OUT')

	table.insert(UISpecialFrames, 'BUILibColorPicker')
	return frame
end

function Controls.OpenColorPicker(options)
	local anchor = options.anchorTo
	if anchor == lastClosedAnchor and GetTime() - lastClosedTime < 0.5 then
		lastClosedAnchor = nil
		return
	end

	picker = picker or BuildPicker()
	if picker:IsShown() then picker.Finish() end

	local red, green, blue = options.r, options.g, options.b
	local hasOpacity = options.hasOpacity ~= false
	local alpha = hasOpacity and (options.a or 1) or 1

	picker.hasOpacity = hasOpacity
	picker.original = { red, green, blue, alpha }
	picker.h, picker.s, picker.v = RGBtoHSV(red, green, blue)
	picker.a = alpha
	picker.callback = options.callback
	picker.cancel = function() options.callback(red, green, blue, alpha, true, 'cancel') end
	picker.anchor = anchor
	picker.wasDown = IsMouseButtonDown('LeftButton') or IsMouseButtonDown('RightButton')

	picker.Layout()
	picker.Render()
	picker:SetFrameStrata(BUILib.GetPopupStrata())
	picker:SetFrameLevel(BUILib.GetPopupLevel())
	Position(picker, anchor)
	picker:Show()
	picker:Raise()
	picker.fade:Play()
end

function Controls.ColorPickerIsMouseOver()
	return picker ~= nil and picker:IsShown() and picker:IsMouseOver()
end
