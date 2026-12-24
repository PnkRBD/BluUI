local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local WIDTH = 272
local PAD = 14
local INNER = WIDTH - PAD * 2
local TOP = { title = 17, wheel = 46, readouts = 252, adjust = 306, brightness = 326, opacity = 364, rule = 408, ruleAlone = 370 }
local WHEEL = { size = 200, inner = 52, outer = 97 }
local DOT = { size = 16, stride = 18, count = 13 }
local SECTION_HEIGHT = 46
local LABEL_HEIGHT = 14
local GAP = 8

local EDGE = { 0.19, 0.2, 0.23, 1 }
local TEXT = { 0.93, 0.94, 0.95, 1 }
local LABEL = { 0.5, 0.53, 0.58, 1 }
local DOT_EDGE = { 0.02, 0.022, 0.026, 1 }
local SHADOW = { 0, 0, 0, 0.5 }
local WHITE = { 1, 1, 1, 1 }

local CLASSES = {
	'DEATHKNIGHT', 'DEMONHUNTER', 'DRUID', 'EVOKER', 'HUNTER',
	'MAGE', 'MONK', 'PALADIN', 'PRIEST', 'ROGUE',
	'SHAMAN', 'WARLOCK', 'WARRIOR',
}

local PERCENT = {
	Write = function(fraction) return math.round(fraction * 100) .. '%' end,
	Read = function(text)
		local number = tonumber(text:match('%d+%.?%d*'))
		return number and number / 100
	end,
}

local DEGREES = {
	Write = function(fraction) return math.round(fraction * 360) .. '°' end,
	Read = function(text)
		local number = tonumber(text:match('%d+%.?%d*'))
		return number and number / 360 % 1
	end,
}

local BYTE = {
	Write = function(fraction) return tostring(math.round(fraction * 255)) end,
	Read = function(text)
		local number = tonumber(text:match('%d+'))
		return number and number / 255
	end,
}

local BRIGHTNESS = { label = 'Brightness', key = 'value', unit = PERCENT, tooltip = 'Click to type a value' }
local OPACITY = { label = 'Opacity', key = 'opacity', unit = PERCENT, tooltip = 'Click to type a value' }

local READOUTS = {
	{ label = 'H', key = 'hue', unit = DEGREES, tooltip = 'Hue, the angle around the ring. Click to type a value in degrees.' },
	{ label = 'S', key = 'saturation', unit = PERCENT, tooltip = 'Saturation, how far the color sits from white. Click to type a percentage.' },
	{ label = 'V', key = 'value', unit = PERCENT, tooltip = 'Value, how bright the color is. Click to type a percentage.' },
	{ label = 'R', key = 'red', unit = BYTE, tooltip = 'Red, 0 to 255. Click to type a value.' },
	{ label = 'G', key = 'green', unit = BYTE, tooltip = 'Green, 0 to 255. Click to type a value.' },
	{ label = 'B', key = 'blue', unit = BYTE, tooltip = 'Blue, 0 to 255. Click to type a value.' },
}

local BLACK = { 0, 0, 0, 1 }
local brightEnd = { 0, 0, 0, 1 }
local clearEnd = { 0, 0, 0, 0 }
local solidEnd = { 0, 0, 0, 1 }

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
	local value = math.max(red, green, blue)
	local spread = value - math.min(red, green, blue)
	if spread == 0 then return 0, 0, value end

	local sector
	if value == red then
		sector = (green - blue) / spread % 6
	elseif value == green then
		sector = (blue - red) / spread + 2
	else
		sector = (red - green) / spread + 4
	end
	return sector / 6 % 1, spread / value, value
end

local function SameColor(color, red, green, blue)
	return math.abs(color[1] - red) < 0.01 and math.abs(color[2] - green) < 0.01 and math.abs(color[3] - blue) < 0.01
end

-- older saves have gaps where a color was removed
local function Favorites()
	local general = BUILib.getDB().general
	local stored = general.colorPickerFavorites or {}
	local slots = GetKeysArray(stored)
	table.sort(slots)

	local list = {}
	for index, slot in ipairs(slots) do list[index] = stored[slot] end
	general.colorPickerFavorites = list
	return list
end

local function AddRecent(red, green, blue, opacity)
	for index = #recentColors, 1, -1 do
		if SameColor(recentColors[index], red, green, blue) then table.remove(recentColors, index) end
	end
	table.insert(recentColors, 1, { red, green, blue, opacity })
	recentColors[DOT.count + 1] = nil
end

local function Solid(parent, layer, subLevel, color)
	local texture = parent:CreateTexture(nil, layer, nil, subLevel)
	texture:SetTexture(Widget.WHITE)
	texture:SetVertexColor(unpack(color))
	return texture
end

local function Edge(parent, layer, subLevel, color, from, to, KeepThin)
	local edge = Solid(parent, layer, subLevel, color)
	edge:SetPoint(from)
	edge:SetPoint(to)
	KeepThin(edge)
end

local function Box(parent, layer, fillColor, edgeColor)
	local fill = Solid(parent, layer, 0, fillColor)
	fill:SetAllPoints()
	Edge(parent, layer, 1, edgeColor, 'TOPLEFT', 'TOPRIGHT', Widget.HairlineHeight)
	Edge(parent, layer, 1, edgeColor, 'BOTTOMLEFT', 'BOTTOMRIGHT', Widget.HairlineHeight)
	Edge(parent, layer, 1, edgeColor, 'TOPLEFT', 'BOTTOMLEFT', Widget.HairlineWidth)
	Edge(parent, layer, 1, edgeColor, 'TOPRIGHT', 'BOTTOMRIGHT', Widget.HairlineWidth)
	return fill
end

local function Disc(parent, size, subLevel)
	local disc = parent:CreateTexture(nil, 'OVERLAY', nil, subLevel)
	disc:SetTexture(BUILib.GetLibMedia('smoothdisc'))
	disc:SetSize(size, size)
	disc:SetPoint('CENTER')
	return disc
end

local function Knob(parent)
	local knob = CreateFrame('Frame', nil, parent)
	knob:SetSize(14, 14)
	knob:SetFrameLevel(parent:GetFrameLevel() + 5)

	local shadow = Disc(knob, 16, 0)
	shadow:SetVertexColor(unpack(SHADOW))
	Disc(knob, 14, 1)
	knob.fill = Disc(knob, 10, 2)
	return knob
end

local function CrossArm(cross, width, height)
	local shadow = Solid(cross, 'OVERLAY', 0, SHADOW)
	shadow:SetSize(width + 2, height + 2)
	shadow:SetPoint('CENTER')

	local arm = Solid(cross, 'OVERLAY', 1, WHITE)
	arm:SetSize(width, height)
	arm:SetPoint('CENTER')
end

local function Cross(parent)
	local cross = CreateFrame('Frame', nil, parent)
	cross:SetSize(14, 14)
	cross:SetFrameLevel(parent:GetFrameLevel() + 5)
	CrossArm(cross, 14, 2)
	CrossArm(cross, 2, 14)
	return cross
end

local function Link(parent, text, onClick)
	local link = CreateFrame('Button', nil, parent)
	local label = Controls.Text(link, text, 10, TEXT)
	label:SetPoint('RIGHT')
	link:SetSize(math.ceil(label:GetStringWidth()), LABEL_HEIGHT)

	local function Paint()
		if link:IsMouseOver() then
			label:SetTextColor(Theme.GetAccent())
		else
			label:SetTextColor(unpack(TEXT))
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

local function Dot(parent)
	local dot = CreateFrame('Button', nil, parent)
	dot:SetSize(DOT.size, DOT.size)
	dot:RegisterForClicks('LeftButtonUp', 'RightButtonUp')

	dot.ring = Solid(dot, 'ARTWORK', 0, { 1, 1, 1, 0.95 })
	Widget.PixelPoint(dot.ring, 'TOPLEFT', dot, 'TOPLEFT', -1, 1)
	Widget.PixelPoint(dot.ring, 'BOTTOMRIGHT', dot, 'BOTTOMRIGHT', 1, -1)
	dot.ring:Hide()

	local edge = Solid(dot, 'ARTWORK', 1, DOT_EDGE)
	edge:SetAllPoints()

	dot.fill = Solid(dot, 'ARTWORK', 2, WHITE)
	Widget.PixelPoint(dot.fill, 'TOPLEFT', dot, 'TOPLEFT', 1, -1)
	Widget.PixelPoint(dot.fill, 'BOTTOMRIGHT', dot, 'BOTTOMRIGHT', -1, 1)

	dot:SetScript('OnEnter', function()
		dot.ring:Show()
		if dot.tooltip then Widget.ShowTip(dot, dot.tooltip) end
	end)
	dot:SetScript('OnLeave', function()
		dot.ring:SetShown(dot.isCurrent)
		Widget.HideTip()
	end)
	return dot
end

local function ShowDots(section, colors)
	for index, dot in ipairs(section.dots) do
		local color = colors[index]
		dot.color = color
		dot:SetShown(color ~= nil)
		if color then dot.fill:SetVertexColor(color[1], color[2], color[3], 1) end
	end
end

local function Pill(parent)
	local pill = CreateFrame('Button', nil, parent)
	pill:SetSize(28, 14)
	pill.fill = Box(pill, 'ARTWORK', WHITE, DOT_EDGE)
	return pill
end

local function Button(parent, text, onClick)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(80, 28)

	button.fill = Solid(button, 'BACKGROUND', 0, { 0.16, 0.17, 0.2, 1 })
	button.fill:SetAllPoints()

	local hover = Solid(button, 'BACKGROUND', 2, { 1, 1, 1, 0.1 })
	hover:SetAllPoints()
	hover:Hide()

	button.label = Controls.Text(button, text, 12, { 0.86, 0.88, 0.9, 1 })
	button.label:SetPoint('CENTER')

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
	box:SetTextColor(unpack(TEXT))

	local underline = Solid(box, 'ARTWORK', 0, WHITE)
	underline:SetPoint(justify == 'RIGHT' and 'BOTTOMRIGHT' or 'BOTTOM')
	Widget.HairlineHeight(underline)
	underline:Hide()

	local measure = Controls.Text(box, '', fontSize, TEXT)
	measure:Hide()

	box:SetScript('OnTextChanged', function()
		measure:SetText(box:GetText())
		underline:SetWidth(math.max(8, math.ceil(measure:GetStringWidth())))
	end)
	box:SetScript('OnEscapePressed', box.ClearFocus)
	box:SetScript('OnEditFocusGained', function()
		underline:SetVertexColor(Theme.GetAccent())
		underline:Show()
		box:HighlightText()
	end)
	box:SetScript('OnEditFocusLost', function()
		underline:Hide()
		picker:Paint()
	end)

	-- don't type over somebody who is typing
	function box:ShowValue(text)
		if not box:HasFocus() then box:SetText(text) end
	end
	return box
end

local Picker = {}

function Picker:Label(text, color)
	return Controls.Text(self, text, 10, color)
end

function Picker:ValueBox(parent, field, width, justify)
	local box = UnderlinedBox(parent, width, 18, 12, justify)
	box.field = field
	box:SetHitRectInsets(-8, -4, -4, -2)
	Widget.Tooltip(box, field.tooltip)
	box:SetScript('OnEnterPressed', function()
		local fraction = field.unit.Read(box:GetText())
		box:ClearFocus()
		if fraction then self:Set(field.key, math.clamp(fraction, 0, 1)) end
	end)

	table.insert(self.valueBoxes, box)
	return box
end

function Picker:Slider(field, top)
	local row = CreateFrame('Frame', nil, self)
	row:SetSize(INNER, 32)
	row:SetPoint('TOPLEFT', PAD, -top)

	local label = Controls.Text(row, field.label, 11, TEXT)
	label:SetPoint('TOPLEFT')
	local box = self:ValueBox(row, field, 60, 'RIGHT')
	box:SetPoint('TOPRIGHT', 0, 2)

	local track = CreateFrame('Frame', nil, row)
	track:SetSize(INNER, 8)
	track:SetPoint('BOTTOMLEFT')
	row.track = track
	if field == OPACITY then
		local checker = track:CreateTexture(nil, 'BACKGROUND')
		checker:SetTexture(BUILib.GetLibMedia('checker'), 'REPEAT', 'REPEAT', 'NEAREST')
		checker:SetHorizTile(true)
		checker:SetVertTile(true)
		checker:SetPoint('TOPLEFT', 4, 0)
		checker:SetPoint('BOTTOMRIGHT', -4, 0)
	end
	row.pieces = Widget.DrawRoundedRect(track, 4, { 0.14, 0.15, 0.175, 1 }, 'ARTWORK', 0, 0)
	row.knob = Knob(track)

	Draggable(track, function()
		local x = GetCursorPosition() / track:GetEffectiveScale() - track:GetLeft()
		self:Set(field.key, math.clamp(x / track:GetWidth(), 0, 1))
	end)
	return row
end

function Picker:Section(caption, index, onClick)
	local section = { dots = {} }
	local top = -13 - (index - 1) * SECTION_HEIGHT

	section.top = top
	section.caption = self:Label(caption:upper(), LABEL)
	section.caption:SetPoint('TOPLEFT', self.rule, 'TOPLEFT', 0, top)

	for slot = 1, DOT.count do
		local dot = Dot(self)
		dot:SetPoint('TOPLEFT', self.rule, 'TOPLEFT', (slot - 1) * DOT.stride, top - LABEL_HEIGHT - 4)
		dot:SetScript('OnClick', function(_, mouseButton) onClick(dot.color, mouseButton, slot) end)
		section.dots[slot] = dot
	end

	table.insert(self.sections, section)
	return section
end

function Picker:AddLink(section, text, emptyText, onClick)
	section.link = Link(self, text, onClick)
	section.link:SetPoint('TOPRIGHT', self.rule, 'TOPRIGHT', 0, section.top)
	section.hint = self:Label(emptyText, { 0.36, 0.38, 0.42, 1 })
	section.hint:SetPoint('LEFT', self.rule, 'TOPLEFT', 0, section.top - LABEL_HEIGHT - 4 - DOT.size / 2)
end

function Picker:BuildTitle()
	local title = Controls.Text(self, 'Color', 13, TEXT)
	title:SetPoint('TOPLEFT', PAD, -TOP.title)

	self.after = Pill(self)
	self.after:SetPoint('TOPRIGHT', -PAD, -TOP.title)
	self.before = Pill(self)
	self.before:SetPoint('RIGHT', self.after, 'LEFT', -4, 0)
	self.before:SetScript('OnClick', function() self:SetColor(unpack(self.original)) end)
	Widget.Tooltip(self.before, 'Back to the color you started with')
end

function Picker:BuildWheel()
	local wheel = CreateFrame('Frame', nil, self)
	wheel:SetSize(WHEEL.size, WHEEL.size)
	wheel:SetPoint('TOP', 0, -TOP.wheel)
	self.wheel = wheel

	local ring = wheel:CreateTexture(nil, 'ARTWORK')
	ring:SetTexture(BUILib.GetLibMedia('wheel'))
	ring:SetAllPoints()
	ring:SetTexCoord(28 / 256, 228 / 256, 28 / 256, 228 / 256)
	self.cross = Cross(wheel)

	Draggable(wheel, function()
		local scale = wheel:GetEffectiveScale()
		local cursorX, cursorY = GetCursorPosition()
		local centerX, centerY = wheel:GetCenter()
		local x, y = cursorX / scale - centerX, cursorY / scale - centerY
		local distance = math.sqrt(x * x + y * y)
		self.saturation = math.clamp((distance - WHEEL.inner) / (WHEEL.outer - WHEEL.inner), 0, 1)
		self:Set('hue', math.atan2(y, x) / (2 * math.pi) % 1)
	end)
end

function Picker:BuildCenter()
	-- the hole in the ring isn't part of it
	local center = CreateFrame('Frame', nil, self.wheel)
	center:SetSize(96, 96)
	center:SetPoint('CENTER')
	center:EnableMouse(true)

	self.sample = Controls.Text(center, 'COLOR', 18, LABEL)
	self.sample:SetPoint('CENTER', 0, 16)

	local hexBox = UnderlinedBox(center, 120, 24, 18, 'CENTER')
	hexBox:SetPoint('CENTER', 0, -8)
	hexBox:SetMaxLetters(7)
	hexBox:SetScript('OnEnterPressed', function()
		local hex = hexBox:GetText():match('^%s*#?(%x%x%x%x%x%x)%s*$')
		hexBox:ClearFocus()
		if not hex then return end

		local red, green, blue = CreateColorFromRGBHexString(hex):GetRGB()
		self:SetColor(red, green, blue, self.opacity)
	end)
	self.hexBox = hexBox

	local copy = CreateFrame('Button', nil, center)
	local label = Controls.Text(copy, 'Copy', 10, TEXT)
	label:SetPoint('CENTER')
	copy:SetSize(math.ceil(label:GetStringWidth()), LABEL_HEIGHT)
	copy:SetPoint('CENTER', 0, -26)
	copy:SetScript('OnClick', function() hexBox:SetFocus() end)
	Widget.Tooltip(copy, 'Selects the hex so Ctrl+C copies it')
end

function Picker:BuildReadouts()
	local readouts = CreateFrame('Frame', nil, self)
	readouts:SetSize(INNER, 42)
	readouts:SetPoint('TOPLEFT', PAD, -TOP.readouts)

	for index, field in ipairs(READOUTS) do
		local column = (index - 1) % 3
		local line = math.floor((index - 1) / 3)
		local label = Controls.Text(readouts, field.label, 11, LABEL)
		local labelWidth = label:GetStringWidth()
		local middle = (column + 0.5) * INNER / 3
		label:SetPoint('TOPLEFT', math.floor(middle - (labelWidth + 52) / 2), -2 - line * 24)

		local box = self:ValueBox(readouts, field, 46, 'CENTER')
		box:SetPoint('LEFT', label, 'RIGHT', 6, 0)
		box:SetHitRectInsets(-labelWidth - 10, -4, -4, -2)
	end
end

function Picker:BuildSliders()
	local caption = self:Label('ADJUST', LABEL)
	caption:SetPoint('TOPLEFT', PAD, -TOP.adjust)
	self.brightnessSlider = self:Slider(BRIGHTNESS, TOP.brightness)
	self.opacitySlider = self:Slider(OPACITY, TOP.opacity)

	-- everything below hangs off this line, it moves up when there's no opacity
	self.rule = self:CreateTexture(nil, 'ARTWORK')
	self.rule:SetTexture(BUILib.GetLibMedia('dots'), 'REPEAT', 'REPEAT', 'NEAREST')
	self.rule:SetHorizTile(true)
	self.rule:SetWidth(INNER)
	Widget.HairlineHeight(self.rule)
	self.rule:SetVertexColor(unpack(EDGE))
end

function Picker:BuildSaved()
	self.saved = self:Section('Saved', 1, function(color, mouseButton, slot)
		if mouseButton ~= 'RightButton' then return self:SetColor(unpack(color)) end

		table.remove(Favorites(), slot)
		Widget.HideTip()
		self:ShowSaved()
		self:Paint()
	end)
	for _, dot in ipairs(self.saved.dots) do dot.tooltip = 'Right-click to remove' end

	self:AddLink(self.saved, 'Save this color', 'Nothing saved yet', function()
		table.insert(Favorites(), { self.red, self.green, self.blue, self.opacity })
		self:ShowSaved()
		self:Paint()
	end)
end

function Picker:BuildRecent()
	self.recent = self:Section('Recent', 2, function(color) self:SetColor(unpack(color)) end)
	self:AddLink(self.recent, 'Clear', 'Colors you pick show up here', function()
		wipe(recentColors)
		self:ShowRecent()
		self:Paint()
	end)
end

function Picker:BuildClasses()
	local classes = self:Section('Class colors', 3, function(color) self:SetColor(color[1], color[2], color[3], self.opacity) end)
	local colors = {}
	for index, class in ipairs(CLASSES) do
		colors[index] = { RAID_CLASS_COLORS[class]:GetRGB() }
		classes.dots[index].tooltip = LOCALIZED_CLASS_NAMES_MALE[class]
	end
	ShowDots(classes, colors)
end

function Picker:BuildButtons()
	local done = Button(self, 'Done', function() self:Finish() end)
	done:SetPoint('BOTTOMRIGHT', -PAD, PAD)
	local cancel = Button(self, 'Cancel', function() self:Hide() end)
	cancel:SetPoint('RIGHT', done, 'LEFT', -8, 0)

	local function PaintDone()
		local red, green, blue = Theme.GetAccent()
		done.fill:SetVertexColor(red, green, blue, 1)
		done.label:SetTextColor(Theme.ReadableOn(red, green, blue))
	end
	PaintDone()
	Theme.RegisterAccentElement(done, PaintDone)
end

function Picker:Set(key, fraction)
	self[key] = fraction
	if key == 'red' or key == 'green' or key == 'blue' then self:TakeRGB(self.red, self.green, self.blue) end
	self:Preview()
end

function Picker:TakeRGB(red, green, blue)
	local hue, saturation, value = RGBtoHSV(red, green, blue)
	-- greys have no hue, leave the ring where it was
	if saturation > 0 then self.hue = hue end
	self.saturation = saturation
	self.value = value
end

function Picker:SetColor(red, green, blue, opacity)
	self:TakeRGB(red, green, blue)
	self.opacity = self.hasOpacity and opacity or 1
	self:Preview()
end

function Picker:Preview()
	self:Paint()
	self.callback(self.red, self.green, self.blue, self.opacity, false, 'preview')
end

function Picker:PaintSlider(slider, from, to, fraction, knobOpacity)
	Widget.PaintGradientRect(slider.track, slider.pieces, from, to)
	slider.knob:SetPoint('CENTER', slider.track, 'LEFT', fraction * INNER, 0)
	slider.knob.fill:SetVertexColor(self.red, self.green, self.blue, knobOpacity)
end

function Picker:PaintSliders()
	brightEnd[1], brightEnd[2], brightEnd[3] = HSVtoRGB(self.hue, self.saturation, 1)
	self:PaintSlider(self.brightnessSlider, BLACK, brightEnd, self.value, 1)
	if not self.hasOpacity then return end

	clearEnd[1], clearEnd[2], clearEnd[3] = self.red, self.green, self.blue
	solidEnd[1], solidEnd[2], solidEnd[3] = self.red, self.green, self.blue
	self:PaintSlider(self.opacitySlider, clearEnd, solidEnd, self.opacity, self.opacity)
end

function Picker:PaintDots()
	for _, section in ipairs(self.sections) do
		for _, dot in ipairs(section.dots) do
			dot.isCurrent = dot.color ~= nil and SameColor(dot.color, self.red, self.green, self.blue)
			dot.ring:SetShown(dot.isCurrent)
		end
	end
end

function Picker:Paint()
	local red, green, blue = HSVtoRGB(self.hue, self.saturation, self.value)
	self.red, self.green, self.blue = red, green, blue

	local angle = self.hue * 2 * math.pi
	local radius = math.lerp(WHEEL.inner, WHEEL.outer, self.saturation)
	self.cross:SetPoint('CENTER', math.cos(angle) * radius, math.sin(angle) * radius)

	self.before.fill:SetVertexColor(unpack(self.original))
	self.after.fill:SetVertexColor(red, green, blue, self.opacity)
	self.sample:SetTextColor(red, green, blue, 1)
	self.hexBox:ShowValue(BUILib.Layout.HexColor(red, green, blue))
	for _, box in ipairs(self.valueBoxes) do box:ShowValue(box.field.unit.Write(self[box.field.key])) end

	self:PaintSliders()
	self:PaintDots()
end

function Picker:ShowSaved()
	local favorites = Favorites()
	ShowDots(self.saved, favorites)
	self.saved.hint:SetShown(#favorites == 0)
	self.saved.link:SetShown(#favorites < DOT.count)
end

function Picker:ShowRecent()
	ShowDots(self.recent, recentColors)
	self.recent.hint:SetShown(#recentColors == 0)
	self.recent.link:SetShown(#recentColors > 0)
end

function Picker:FitOpacity()
	local ruleTop = self.hasOpacity and TOP.rule or TOP.ruleAlone
	self.opacitySlider:SetShown(self.hasOpacity)
	self.rule:SetPoint('TOPLEFT', PAD, -ruleTop)
	self:SetHeight(ruleTop + 13 + SECTION_HEIGHT * 3 + 44)
end

local function PopoverOf(region)
	local parent = region:GetParent()
	while parent do
		if parent._paintOwner then return parent end
		parent = parent:GetParent()
	end
end

local function SpotBeside(popover, width, screenWidth)
	local left = popover:GetRight() + GAP
	if left + width > screenWidth - GAP then left = popover:GetLeft() - GAP - width end
	return left, popover:GetTop()
end

local function SpotBelow(anchor, width, height, screenWidth)
	local left = anchor:GetLeft()
	local top = anchor:GetBottom() - GAP
	if left + width > screenWidth - GAP then left = anchor:GetRight() - width end
	if top - height < GAP then top = anchor:GetTop() + GAP + height end
	return left, top
end

function Picker:Place(anchor)
	Widget.MatchScale(self, anchor)
	local toAnchor = UIParent:GetEffectiveScale() / anchor:GetEffectiveScale()
	local screenWidth, screenHeight = UIParent:GetWidth() * toAnchor, UIParent:GetHeight() * toAnchor
	local width, height = self:GetSize()

	local popover = PopoverOf(anchor)
	local left, top
	if popover then
		left, top = SpotBeside(popover, width, screenWidth)
	else
		left, top = SpotBelow(anchor, width, height, screenWidth)
	end

	left = math.max(GAP, math.min(left, screenWidth - width - GAP))
	top = math.max(height + GAP, math.min(top, screenHeight - GAP))
	self:ClearAllPoints()
	self:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', math.round(left), math.round(top))
end

function Picker:Finish()
	AddRecent(self.red, self.green, self.blue, self.opacity)
	self.confirmed = true
	self.callback(self.red, self.green, self.blue, self.opacity, false, 'commit')
	self:Hide()
end

function Picker:WatchClicks()
	if not self.anchor:IsVisible() then return self:Finish() end

	local down = Controls.MouseDown()
	if down and not self.wasDown and not self:IsMouseOver() then
		-- that same click is about to open it again
		if self.anchor:IsMouseOver() then
			lastClosedAnchor = self.anchor
			lastClosedTime = GetTime()
		end
		self:Finish()
	end
	self.wasDown = down
end

-- alt+z hides it too, stay down or it comes back dead
function Picker:Closed()
	self:Hide()
	if not self.confirmed then
		local red, green, blue, opacity = unpack(self.original)
		self.callback(red, green, blue, opacity, true, 'cancel')
	end
	self.confirmed = nil
	self.callback = nil
	self.anchor = nil
end

local function BuildPicker()
	picker = Mixin(CreateFrame('Frame', 'BUILibColorPicker', UIParent), Picker)
	BUILib.Float(picker)
	picker.valueBoxes = {}
	picker.sections = {}
	picker:SetWidth(WIDTH)
	picker:EnableMouse(true)
	picker:Hide()
	Box(picker, 'BACKGROUND', { 0.055, 0.06, 0.068, 0.98 }, EDGE)

	picker:BuildTitle()
	picker:BuildWheel()
	picker:BuildCenter()
	picker:BuildReadouts()
	picker:BuildSliders()
	picker:BuildSaved()
	picker:BuildRecent()
	picker:BuildClasses()
	picker:BuildButtons()

	picker.fade = picker:CreateAnimationGroup()
	local fadeIn = picker.fade:CreateAnimation('Alpha')
	fadeIn:SetFromAlpha(0)
	fadeIn:SetToAlpha(1)
	fadeIn:SetDuration(0.12)
	fadeIn:SetSmoothing('OUT')

	picker:SetScript('OnUpdate', picker.WatchClicks)
	picker:SetScript('OnHide', picker.Closed)
	table.insert(UISpecialFrames, 'BUILibColorPicker')
end

function Controls.OpenColorPicker(options)
	local anchor = options.anchorTo
	if anchor == lastClosedAnchor and GetTime() - lastClosedTime < 0.5 then
		lastClosedAnchor = nil
		return
	end

	if not picker then BuildPicker() end
	if picker:IsShown() then picker:Finish() end

	local red, green, blue = options.r, options.g, options.b
	picker.hasOpacity = options.hasOpacity ~= false
	picker.opacity = picker.hasOpacity and options.a or 1
	picker.original = { red, green, blue, picker.opacity }
	picker.hue, picker.saturation, picker.value = RGBtoHSV(red, green, blue)
	picker.callback = options.callback
	picker.anchor = anchor
	picker.wasDown = Controls.MouseDown()

	picker:FitOpacity()
	picker:ShowSaved()
	picker:ShowRecent()
	picker:Paint()
	picker:SetFrameStrata(BUILib.GetPopupStrata())
	picker:SetFrameLevel(BUILib.GetPopupLevel())
	picker:Place(anchor)
	picker:Show()
	picker:Raise()
	picker.fade:Play()
end

function Controls.ColorPickerIsMouseOver()
	return picker ~= nil and picker:IsShown() and picker:IsMouseOver()
end
