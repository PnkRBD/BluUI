local BUILib = LibStub('BUILib')
local Layout = BUILib.Layout
local Modals = BUILib.Modals
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local DIALOG = { width = 440, height = 190, inputHeight = 210, padding = 24, titleY = -22 }
local BUTTON = { width = 90, height = 30, gap = 10, bottom = 20 }
local CARD = { width = 220, height = 150, gap = 16 }
local NUMBER = { width = 520, gap = 22, rail = 4, trackHeight = 22, tick = 6 }
local SETTINGS = { padding = 16, titleHeight = 40, buttonHeight = 56 }

Modals.BTN_CONFIRM = { 0.3, 1, 0.3, 1 }
Modals.BTN_CANCEL = { 1, 1, 1, 1 }
Modals.BTN_NEUTRAL = { 0.5, 0.5, 0.5, 1 }
Modals.BTN_PRIMARY = { 1, 1, 1, 1 }
Modals.BTN_WARNING = { 1, 0.6, 0.3, 1 }

-- a pop-up outside the settings window has no window to ask, it takes the skin colors
local SKIN_ROLES = { card = 'skinBackground', rule = 'skinBorder', text = 'skinTitle', muted = 'skinText' }

local function WindowOf(frame)
	while frame and not frame.window do frame = frame:GetParent() end
	return frame and frame.window
end

local function Color(dialog, role)
	if dialog.window then return dialog.window:Color(role) end
	return BUILib.themeColor(SKIN_ROLES[role])
end

local function FontOf(dialog, tier)
	return dialog.window and dialog.window:FontPath(tier) or BUILib.Font
end

local function Text(parent, font, size, flags)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	text:SetShadowColor(0, 0, 0, 0)
	BUILib.WriteFont(text, font, size, flags or '')
	return text
end

local function Fill(frame, layer, subLayer)
	local fill = frame:CreateTexture(nil, layer or 'BACKGROUND', nil, subLayer)
	fill:SetTexture(Widget.WHITE)
	return fill
end

local function Edge(frame, from, to, KeepThin)
	local edge = Fill(frame, 'BACKGROUND', 1)
	edge:SetPoint(from)
	edge:SetPoint(to)
	KeepThin(edge)
	return edge
end

local function Edges(frame)
	return {
		Edge(frame, 'TOPLEFT', 'TOPRIGHT', Widget.HairlineHeight),
		Edge(frame, 'BOTTOMLEFT', 'BOTTOMRIGHT', Widget.HairlineHeight),
		Edge(frame, 'TOPLEFT', 'BOTTOMLEFT', Widget.HairlineWidth),
		Edge(frame, 'TOPRIGHT', 'BOTTOMRIGHT', Widget.HairlineWidth),
	}
end

local function Divider(dialog, point, inset, y)
	local divider = Fill(dialog, 'ARTWORK')
	divider:SetPoint(point .. 'LEFT', inset, y)
	divider:SetPoint(point .. 'RIGHT', -inset, y)
	Widget.HairlineHeight(divider)
	return divider
end

local function AccentDivider(dialog, inset, y)
	local red, green, blue = Theme.GetAccent()
	Divider(dialog, 'TOP', inset, y):SetVertexColor(red, green, blue, 0.25)
end

local function CloseButton(dialog, offset, Close)
	BUILib.Controls.Icon(dialog, { preset = 'close', size = 28, onClick = Close }):SetPoint('TOPRIGHT', -offset, -offset)
end

local function OnEscape(overlay, Run)
	overlay:SetScript('OnKeyDown', function(_, key)
		local isEscape = key == 'ESCAPE'
		if not InCombatLockdown() then overlay:SetPropagateKeyboardInput(not isEscape) end
		if isEscape then Run() end
	end)
end

local function FadeIn(overlay)
	local group = overlay:CreateAnimationGroup()
	local fade = group:CreateAnimation('Alpha')
	fade:SetFromAlpha(0)
	fade:SetToAlpha(1)
	fade:SetDuration(0.12)
	fade:SetSmoothing('OUT')
	group:Play()
end

local function Overlay(host)
	local overlay = CreateFrame('Frame', nil, host or UIParent, 'BackdropTemplate')
	overlay:SetAllPoints(host or UIParent)
	overlay:SetFrameStrata(host and host:GetFrameStrata() or 'FULLSCREEN_DIALOG')
	overlay:SetFrameLevel(host and host:GetFrameLevel() + 100 or 100)
	overlay:SetBackdrop(Widget.BACKDROP_BORDERLESS)
	overlay:SetBackdropColor(0, 0, 0, 0.6)
	overlay:EnableMouse(true)

	-- the keyboard is off limits in combat, no escape key then
	if not InCombatLockdown() then
		overlay:EnableKeyboard(true)
		overlay:SetPropagateKeyboardInput(true)
	end
	FadeIn(overlay)
	return overlay
end

function Modals.CreateBase(width, height, bounded, parent)
	parent = parent or BUILib.popupParent
	local overlay = Overlay(bounded and parent)

	local dialog = CreateFrame('Frame', nil, overlay)
	dialog:SetSize(Widget.EvenSize(width), Widget.EvenSize(height))
	dialog:SetPoint('CENTER')
	dialog:SetFrameLevel(overlay:GetFrameLevel() + 10)
	dialog:EnableMouse(true)
	dialog.window = WindowOf(parent)

	local fill = Fill(dialog)
	fill:SetAllPoints()
	fill:SetVertexColor(Color(dialog, 'card'))
	Widget.SetRectColor(Edges(dialog), Color(dialog, 'rule'))

	local function Close()
		overlay:Hide()
	end
	OnEscape(overlay, Close)
	return overlay, dialog, Close
end

local function SkinButton(button, fill, isWarning)
	local edges = Edges(button)
	local function Leave()
		Widget.SetRectColor(edges, BUILib.themeColor('skinBorder'))
	end

	Leave()
	fill:SetVertexColor(BUILib.themeColor('skinBackground'))
	if isWarning then
		button.text:SetTextColor(unpack(Modals.BTN_WARNING))
	else
		button.text:SetTextColor(BUILib.themeColor('skinText'))
	end
	button:SetScript('OnEnter', function() Widget.SetRectColor(edges, Theme.GetAccent()) end)
	button:SetScript('OnLeave', Leave)
end

local function WindowButton(button, fill, window, color)
	local hover = Fill(button, 'BACKGROUND', 1)
	hover:SetAllPoints()
	hover:Hide()

	if color == Modals.BTN_CONFIRM then
		fill:SetVertexColor(window:Color('accent'))
		hover:SetVertexColor(1, 1, 1, 0.12)
		button.text:SetTextColor(window:Color('onAccent'))
	else
		fill:SetVertexColor(window:Color('secondary'))
		hover:SetVertexColor(window:Color('hover'))
		button.text:SetTextColor(window:Color(color == Modals.BTN_WARNING and 'danger' or 'secondaryText'))
	end
	button:SetScript('OnEnter', function() hover:Show() end)
	button:SetScript('OnLeave', function() hover:Hide() end)
end

function Modals.CreateButton(dialog, text, color, width)
	local button = CreateFrame('Button', nil, dialog)
	button:SetSize(width or BUTTON.width, BUTTON.height)
	local fill = Fill(button)
	fill:SetAllPoints()

	button.text = Text(button, FontOf(dialog, 'control'), 12)
	button.text:SetPoint('CENTER')
	button.text:SetText(text)

	if dialog.window then
		WindowButton(button, fill, dialog.window, color)
	else
		SkinButton(button, fill, color == Modals.BTN_WARNING)
	end
	return button
end

function Modals.CreateTitle(dialog, text)
	local title = Text(dialog, FontOf(dialog, 'title'), 15)
	title:SetPoint('TOPLEFT', DIALOG.padding, DIALOG.titleY)
	title:SetPoint('TOPRIGHT', -DIALOG.padding, DIALOG.titleY)
	title:SetJustifyH('LEFT')
	title:SetText(text)
	title:SetTextColor(Color(dialog, 'text'))
	dialog.title = title
	return title
end

function Modals.CreateMessage(dialog, text, justify, y)
	local message = Text(dialog, FontOf(dialog, 'body'), 12)
	message:SetSpacing(4)
	message:SetWidth(dialog:GetWidth() - DIALOG.padding * 2)
	message:SetJustifyH(justify or 'LEFT')
	message:SetText(text or '')
	message:SetTextColor(Color(dialog, 'muted'))
	if justify == 'CENTER' then
		message:SetPoint('TOP', dialog.title, 'BOTTOM', 0, y or -8)
	else
		message:SetPoint('TOPLEFT', dialog.title, 'BOTTOMLEFT', 0, y or -8)
	end
	return message
end

function Modals.CreateInput(dialog, text, width, height)
	local input = CreateFrame('EditBox', nil, dialog)
	input:SetSize(width, height or 34)
	input:SetAutoFocus(true)
	BUILib.WriteFont(input, FontOf(dialog, 'control'), 12, '')
	input:SetTextColor(Color(dialog, 'text'))
	input:SetTextInsets(12, 12, 0, 0)

	local fill = Fill(input)
	fill:SetAllPoints()
	if dialog.window then
		fill:SetVertexColor(dialog.window:Color('input'))
	else
		fill:SetVertexColor(unpack(Theme.bg.input))
	end

	input:SetText(text or '')
	input:HighlightText()
	return input
end

function Modals.LayoutButtons(dialog, buttons, Close, bottom)
	local used = DIALOG.padding * 2 - BUTTON.gap
	local previous
	for _, spec in ipairs(buttons) do
		local button = Modals.CreateButton(dialog, spec.text, spec.color)
		local fitted = math.ceil(button.text:GetStringWidth() + 28)
		button:SetWidth(Widget.EvenSize(math.max(spec.width or BUTTON.width, fitted)))
		button:SetScript('OnClick', function()
			if spec.onClick then spec.onClick(Close) else Close() end
		end)

		if previous then
			button:SetPoint('RIGHT', previous, 'LEFT', -BUTTON.gap, 0)
		else
			button:SetPoint('BOTTOMRIGHT', dialog, 'BOTTOMRIGHT', -DIALOG.padding, bottom or BUTTON.bottom)
		end
		used = used + BUTTON.gap + button:GetWidth()
		previous = button
	end
	if dialog:GetWidth() < used then dialog:SetWidth(used) end
end

local function MessageDialog(settings, height)
	local overlay, dialog, Close = Modals.CreateBase(settings.width or DIALOG.width, settings.height or height, not settings.fullscreen, settings.parent)
	Modals.CreateTitle(dialog, settings.title)
	return overlay, dialog, Close, Modals.CreateMessage(dialog, settings.message)
end

function Modals.Confirm(settings)
	local overlay, dialog, Close = MessageDialog(settings, DIALOG.height)

	local function CloseThen(Run)
		return function()
			Close()
			if Run then Run() end
		end
	end

	local function Confirm()
		settings.onConfirm()
		Close()
	end

	local Cancel = CloseThen(settings.onCancel)
	local buttons = { { text = settings.confirmText, color = Modals.BTN_CONFIRM, onClick = Confirm } }
	if settings.laterText then
		table.insert(buttons, { text = settings.laterText, color = Modals.BTN_PRIMARY, onClick = CloseThen(settings.onLater) })
	end
	table.insert(buttons, { text = settings.cancelText or 'Cancel', color = Modals.BTN_CANCEL, onClick = Cancel })
	Modals.LayoutButtons(dialog, buttons)
	OnEscape(overlay, Cancel)
end

function Modals.Message(settings)
	local overlay, dialog, Close = MessageDialog(settings, DIALOG.height)
	Modals.LayoutButtons(dialog, { { text = settings.buttonText or 'OK', color = Modals.BTN_CONFIRM } }, Close)
	return overlay
end

local function InputBelow(dialog, message, text)
	local input = Modals.CreateInput(dialog, text, dialog:GetWidth() - DIALOG.padding * 2)
	input:SetPoint('TOPLEFT', message, 'BOTTOMLEFT', 0, -12)
	return input
end

function Modals.Input(settings)
	local _, dialog, Close, message = MessageDialog(settings, DIALOG.inputHeight)
	local input = InputBelow(dialog, message, settings.defaultText)
	if settings.maxLetters then input:SetMaxLetters(settings.maxLetters) end

	local function Confirm()
		local text = input:GetText()
		Close()
		settings.onConfirm(text)
	end

	input:SetScript('OnEnterPressed', Confirm)
	input:SetScript('OnEscapePressed', Close)
	Modals.LayoutButtons(dialog, {
		{ text = settings.confirmText or 'OK', color = Modals.BTN_CONFIRM, onClick = Confirm },
		{ text = settings.cancelText or 'Cancel', color = Modals.BTN_CANCEL },
	}, Close)
end

function Modals.Copy(settings)
	local _, dialog, Close, message = MessageDialog(settings, DIALOG.inputHeight)
	local input = InputBelow(dialog, message, settings.text)
	input:SetScript('OnEnterPressed', Close)
	input:SetScript('OnEscapePressed', Close)
	input:SetScript('OnTextChanged', function(_, isTyped)
		if not isTyped then return end
		input:SetText(settings.text)
		input:HighlightText()
	end)
	Modals.LayoutButtons(dialog, { { text = settings.buttonText or 'Done', color = Modals.BTN_CONFIRM } }, Close)
end

local function Card(parent, spec, Close)
	local red, green, blue = Theme.GetAccent()
	local card = CreateFrame('Button', nil, parent, 'BackdropTemplate')
	card:SetSize(CARD.width, CARD.height)
	Widget.HairlineBackdrop(card)
	card:SetBackdropColor(unpack(Theme.bg.card))
	card:SetBackdropBorderColor(unpack(Theme.border.default))

	if spec.recommended then
		local badge = Text(card, BUILib.Font, 10, 'OUTLINE')
		badge:SetPoint('TOP', 0, -10)
		badge:SetText('RECOMMENDED')
		badge:SetTextColor(red, green, blue, 1)
	end
	Widget.Icon(card, spec.icon, 32):SetPoint('TOP', 0, -28)

	local title = Text(card, BUILib.Font, 13, 'OUTLINE')
	title:SetPoint('TOP', 0, -68)
	title:SetWidth(CARD.width - 20)
	title:SetText(spec.title)
	title:SetTextColor(unpack(Theme.text.primary))

	local description = Text(card, BUILib.Font, 10)
	description:SetPoint('TOP', title, 'BOTTOM', 0, -6)
	description:SetWidth(CARD.width - 24)
	description:SetSpacing(2)
	description:SetText(spec.desc)
	description:SetTextColor(unpack(Theme.text.secondary))

	card:SetScript('OnEnter', function() card:SetBackdropBorderColor(red, green, blue, 1) end)
	card:SetScript('OnLeave', function() card:SetBackdropBorderColor(unpack(Theme.border.default)) end)
	card:SetScript('OnClick', function()
		spec.onClick()
		Close()
	end)
	return card
end

function Modals.CardPicker(settings)
	local cardsWidth = #settings.cards * (CARD.width + CARD.gap) - CARD.gap
	local overlay, dialog, Close = Modals.CreateBase(cardsWidth + 60, 340, false)

	-- hiding the whole interface hides this too, so only the first time counts
	local hasHidden = false
	overlay:HookScript('OnHide', function()
		if hasHidden then return end
		hasHidden = true
		settings.onHide()
	end)

	local title = Text(dialog, FontOf(dialog, 'title'), 15)
	title:SetPoint('TOP', 0, DIALOG.titleY)
	title:SetText(settings.title)
	title:SetTextColor(Theme.GetAccent())
	dialog.title = title
	local message = Modals.CreateMessage(dialog, settings.message, 'CENTER')

	local row = CreateFrame('Frame', nil, dialog)
	row:SetSize(cardsWidth, CARD.height)
	row:SetPoint('TOP', message, 'BOTTOM', 0, -16)
	for index, spec in ipairs(settings.cards) do
		Card(row, spec, Close):SetPoint('TOPLEFT', (index - 1) * (CARD.width + CARD.gap), 0)
	end
end

local function SetNumber(number, value, isTyping)
	number.value = math.clamp(value, number.min, number.max)
	local text = number.Format(number.value)
	local x = (number.value - number.min) / (number.max - number.min) * number.width

	number.readout:SetText(text)
	number.hint:SetText(number.Describe(number.value, number.Format))
	number.fill:SetWidth(math.max(1, x))
	number.knob:SetPoint('CENTER', number.track, 'LEFT', x, 0)
	if not isTyping then number.field:SetText(text) end
	number.PaintField(false)
	number.PaintMarks()
end

-- at least two decimals stay, zeros after that go
local function NumberFormatter(decimals)
	local pattern = '%.' .. decimals .. 'f'
	return function(value)
		return (pattern:format(value):gsub('(%.%d%d.-)0*$', '%1'))
	end
end

local function NumberHeader(dialog, settings, Close)
	local title = Text(dialog, BUILib.Font, 16)
	title:SetPoint('TOPLEFT', DIALOG.padding, -DIALOG.padding)
	title:SetText(settings.title)
	title:SetTextColor(unpack(Theme.text.primary))
	local y = DIALOG.padding + math.ceil(title:GetStringHeight()) + 6

	local message = Text(dialog, BUILib.getBodyFont(), 12)
	message:SetPoint('TOPLEFT', DIALOG.padding, -y)
	message:SetWidth(NUMBER.width - DIALOG.padding * 2 - 40)
	message:SetJustifyH('LEFT')
	message:SetSpacing(3)
	message:SetText(settings.message)
	message:SetTextColor(unpack(Theme.text.muted))
	y = y + math.ceil(message:GetStringHeight()) + 18

	CloseButton(dialog, 10, Close)
	AccentDivider(dialog, DIALOG.padding, -y)
	return y + NUMBER.gap
end

local function AddReadout(number, dialog, y)
	local red, green, blue = Theme.GetAccent()
	number.readout = Text(dialog, BUILib.Font, 32)
	number.readout:SetPoint('TOP', 0, -y)
	number.readout:SetTextColor(red, green, blue, 1)

	number.hint = Text(dialog, BUILib.getBodyFont(), 11)
	number.hint:SetPoint('TOP', 0, -(y + 38))
	number.hint:SetTextColor(unpack(Theme.text.muted))
	return y + 49 + NUMBER.gap
end

local function AddTrack(number, dialog, y)
	local track = CreateFrame('Button', nil, dialog)
	track:SetPoint('TOPLEFT', DIALOG.padding, -y)
	track:SetSize(number.width, NUMBER.trackHeight)
	number.track = track

	local rail = Fill(track, 'ARTWORK')
	rail:SetPoint('LEFT')
	rail:SetPoint('RIGHT')
	rail:SetHeight(NUMBER.rail)
	rail:SetVertexColor(unpack(Theme.control.track))

	local red, green, blue = Theme.GetAccent()
	number.fill = Fill(track, 'ARTWORK', 1)
	number.fill:SetPoint('LEFT')
	number.fill:SetHeight(NUMBER.rail)
	number.fill:SetVertexColor(red, green, blue, 1)

	number.knob = track:CreateTexture(nil, 'OVERLAY')
	number.knob:SetTexture(BUILib.GetLibMedia('smoothdisc'))
	number.knob:SetSize(14, 14)
	number.knob:SetVertexColor(unpack(Theme.text.primary))

	local function SetFromCursor()
		local x = GetCursorPosition() / track:GetEffectiveScale()
		local fraction = Saturate((x - track:GetLeft()) / track:GetWidth())
		SetNumber(number, math.lerp(number.min, number.max, fraction))
	end

	local function Drag()
		if IsMouseButtonDown('LeftButton') then return SetFromCursor() end
		track:SetScript('OnUpdate', nil)
	end

	track:SetScript('OnMouseDown', function()
		SetFromCursor()
		number.field:ClearFocus()
		track:SetScript('OnUpdate', Drag)
	end)
	track:EnableMouseWheel(true)
	track:SetScript('OnMouseWheel', function(_, delta)
		SetNumber(number, number.value + delta * (number.max - number.min) / 200)
	end)
	return y + NUMBER.trackHeight
end

local function SortedMarks(number, presets)
	local marks = {}
	for _, preset in ipairs(presets) do
		local value = math.clamp(preset.value, number.min, number.max)
		local same = FindValueInTableIf(marks, function(mark) return math.abs(mark.value - value) < 0.0005 end)
		if same then
			same.label = same.label .. ' / ' .. preset.label
		else
			table.insert(marks, { value = value, label = preset.label, x = (value - number.min) / (number.max - number.min) * number.width })
		end
	end
	table.sort(marks, function(first, second) return first.value < second.value end)
	return marks
end

-- pushed right until nothing overlaps, then back left until the last one fits
local function SpreadMarks(marks, width)
	local left = 0
	for _, mark in ipairs(marks) do
		mark.left = math.max(left, math.min(width - mark.width, mark.x - mark.width / 2))
		left = mark.left + mark.width + 10
	end

	local right = width
	for index = #marks, 1, -1 do
		local mark = marks[index]
		mark.left = math.min(mark.left, right - mark.width)
		right = mark.left - 10
	end
end

local function AddMark(number, dialog, mark)
	mark.tick = Fill(dialog, 'ARTWORK')
	mark.tick:SetSize(1, NUMBER.tick)
	mark.tick:SetPoint('TOP', number.track, 'TOPLEFT', mark.x, -(NUMBER.trackHeight / 2 + NUMBER.rail / 2 + 2))

	local button = CreateFrame('Button', nil, dialog)
	mark.text = Text(button, BUILib.getBodyFont(), 10)
	mark.text:SetPoint('CENTER')
	mark.text:SetText(mark.label)
	mark.width = math.ceil(mark.text:GetStringWidth()) + 8
	mark.button = button
	button:SetSize(mark.width, 16)

	button:SetScript('OnEnter', function() mark.text:SetTextColor(unpack(Theme.text.primary)) end)
	button:SetScript('OnLeave', number.PaintMarks)
	button:SetScript('OnClick', function()
		SetNumber(number, mark.value)
		number.field:ClearFocus()
	end)
end

local function AddMarks(number, dialog, presets, y)
	local red, green, blue = Theme.GetAccent()
	local marks = SortedMarks(number, presets)

	function number.PaintMarks()
		for _, mark in ipairs(marks) do
			if math.abs(number.value - mark.value) < 0.0000005 then
				mark.tick:SetVertexColor(red, green, blue, 1)
				mark.text:SetTextColor(red, green, blue, 1)
			else
				mark.tick:SetVertexColor(unpack(Theme.control.trackOff))
				mark.text:SetTextColor(unpack(Theme.text.muted))
			end
		end
	end

	for _, mark in ipairs(marks) do AddMark(number, dialog, mark) end
	SpreadMarks(marks, number.width)
	y = y + NUMBER.tick + 2
	for _, mark in ipairs(marks) do mark.button:SetPoint('TOPLEFT', DIALOG.padding + mark.left, -y) end
	return y + 16 + NUMBER.gap
end

local function AddField(number, dialog, y)
	local label = Text(dialog, BUILib.getBodyFont(), 12)
	label:SetPoint('TOPLEFT', DIALOG.padding, -(y + 8))
	label:SetText('Exact value')
	label:SetTextColor(unpack(Theme.text.primary))

	local field = CreateFrame('EditBox', nil, dialog)
	field:SetSize(200, 30)
	field:SetPoint('TOPRIGHT', -DIALOG.padding, -y)
	field:SetAutoFocus(false)
	BUILib.WriteFont(field, BUILib.Font, 13, '')
	field:SetTextColor(unpack(Theme.text.primary))
	field:SetTextInsets(10, 10, 0, 0)
	field:SetJustifyH('RIGHT')
	BUILib.Skin.Shell(field, { fill = Theme.bg.input, edge = Theme.border.input })
	number.field = field

	local accent = { Theme.GetAccent() }
	local hasFocus = false
	function number.PaintField(isWrong)
		local edge = hasFocus and accent or Theme.border.input
		BUILib.Skin.SetShellEdges(field, isWrong and Modals.BTN_WARNING or edge)
	end

	field:SetScript('OnTextChanged', function(_, isTyped)
		if not isTyped then return end
		local value = tonumber(field:GetText())
		if value and value >= number.min and value <= number.max then
			SetNumber(number, value, true)
		else
			number.PaintField(true)
		end
	end)
	field:SetScript('OnEditFocusGained', function()
		hasFocus = true
		number.PaintField(false)
		field:HighlightText()
	end)
	field:SetScript('OnEditFocusLost', function()
		hasFocus = false
		field:SetText(number.Format(number.value))
		number.PaintField(false)
	end)
	return y + 30
end

function Modals.Number(settings)
	local _, dialog, Close = Modals.CreateBase(NUMBER.width, 400, true, settings.parent)
	local number = {
		min = settings.min,
		max = settings.max,
		width = NUMBER.width - DIALOG.padding * 2,
		Describe = settings.hint,
		Format = NumberFormatter(settings.decimals),
	}

	local y = NumberHeader(dialog, settings, Close)
	y = AddReadout(number, dialog, y)
	y = AddTrack(number, dialog, y)
	y = AddMarks(number, dialog, settings.presets, y)
	y = AddField(number, dialog, y)
	dialog:SetHeight(Widget.EvenSize(y + 68))

	local function Confirm()
		Close()
		settings.onConfirm(number.value)
	end

	number.field:SetScript('OnEnterPressed', Confirm)
	number.field:SetScript('OnEscapePressed', Close)
	Modals.LayoutButtons(dialog, {
		{ text = settings.confirmText, color = Modals.BTN_CONFIRM, onClick = Confirm },
		{ text = 'Cancel', color = Modals.BTN_CANCEL },
	}, Close)
	SetNumber(number, settings.value)
end

local function SettingsHeader(dialog, text, Close)
	local red, green, blue = Theme.GetAccent()
	local title = Text(dialog, BUILib.Font, 15, 'OUTLINE')
	title:SetPoint('TOPLEFT', SETTINGS.padding, -12)
	title:SetText(text)
	title:SetTextColor(red, green, blue, 1)
	CloseButton(dialog, 8, Close)
	AccentDivider(dialog, 1, -SETTINGS.titleHeight)
end

local function SettingsContent(dialog, width)
	local area = CreateFrame('Frame', nil, dialog)
	area:SetPoint('TOPLEFT', 0, -SETTINGS.titleHeight - 1)
	area:SetPoint('BOTTOMRIGHT', 0, SETTINGS.buttonHeight)

	local scrollFrame = CreateFrame('ScrollFrame', nil, area)
	scrollFrame:SetPoint('TOPLEFT', 4, -8)
	scrollFrame:SetPoint('BOTTOMRIGHT', -14, 4)
	local scrollChild = CreateFrame('Frame', nil, scrollFrame)
	scrollChild:SetSize(width - 24, 100)
	scrollFrame:SetScrollChild(scrollChild)
	local scrollBar = Widget.ScrollBar(area, scrollFrame, scrollChild, 8)
	area:EnableMouseWheel(true)
	area:SetScript('OnMouseWheel', function(_, delta) scrollBar.DoScroll(delta) end)

	local contentWidth = width - SETTINGS.padding * 2 - 18
	local child = CreateFrame('Frame', nil, scrollChild)
	child:SetPoint('TOPLEFT', SETTINGS.padding, 0)
	child:SetSize(contentWidth, 100)

	-- the first control hangs under this one
	local top = CreateFrame('Frame', nil, child)
	top:SetPoint('TOPLEFT', 0, 0)
	top:SetPoint('TOPRIGHT', 0, 0)
	top:SetHeight(1)

	return Layout.ApplyContentMixin({
		dialog = dialog,
		child = child,
		width = contentWidth,
		contentWidth = contentWidth,
		y = 0,
		lastControl = top,
		Refresh = function(content)
			local height = content:GetContentHeight() + SETTINGS.padding
			child:SetHeight(height)
			scrollChild:SetHeight(height)
			scrollBar.UpdateThumb()
		end,
	})
end

-- menus opened from this pop-up have to sit on top of it, until it closes
local function LiftPopups(overlay, dialog)
	local strata, level, parent = BUILib.popupStrata, BUILib.popupLevel, BUILib.popupParent
	BUILib.SetPopupParent(dialog)
	overlay:HookScript('OnHide', function()
		BUILib.popupStrata, BUILib.popupLevel, BUILib.popupParent = strata, level, parent
	end)
end

function Modals.Settings(settings)
	local overlay, dialog, Close = Modals.CreateBase(settings.width, settings.height, not settings.fullscreen, settings.parent)
	SettingsHeader(dialog, settings.title, Close)
	local content = SettingsContent(dialog, settings.width)
	content.overlay = overlay

	Divider(dialog, 'BOTTOM', 1, SETTINGS.buttonHeight):SetVertexColor(0.12, 0.12, 0.12, 1)
	Modals.LayoutButtons(dialog, settings.buttons, Close, (SETTINGS.buttonHeight - BUTTON.height) / 2)
	LiftPopups(overlay, dialog)
	BUILib.Defer(function() content:Refresh() end)
	return content, Close
end
