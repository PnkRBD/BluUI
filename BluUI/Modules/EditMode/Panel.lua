local _, BUI = ...

local EditMode = BUI.EditMode
local Skin = BUI.Skinning
local Kit = Skin.Kit
local Controls = BUI.BUILibClient.Controls
local Widget = BUI.BUILibClient.Widget

local HEADER, INSET = 38, 14
-- shade is every other one, pointed the one under your mouse
local ROW = { height = 34, inset = 16, shade = 0.05, pointed = 0.08 }
-- same size as the words in a button or a box you type in
local TEXT = { title = 13, label = 12, heading = 10 }
local CONTROL = 26
-- numbers and menus sit in something darker than the row
local WELL = 0.6
local STEPPER = { button = 24, field = 56 }
local MENU = { width = 150, list = 200, pad = 8, arrow = 9 }
local SLIDE = { width = 90, number = 38, button = 18, gap = 4 }
local TINT = { width = 40, height = 22 }
local SIGN = { size = 9, idle = 0.65 }
local WORD = { icon = 14, gap = 8, shade = 0.1 }
local ON_LINE = 2
local UNUSABLE = 0.4
-- once a button is on screen the game gives back 48.000004 for a width of 48
local WIDTH_FUZZ = 0.01

local Panel = {}
EditMode.Panel = Panel
Panel.HEADER, Panel.INSET, Panel.ROW, Panel.TEXT = HEADER, INSET, ROW.height, TEXT

-- sits over everything and goes where you drag it
function Panel.Bare(height)
	local window = CreateFrame('Frame', nil, EditMode.stage)
	window:SetFrameStrata('DIALOG')
	window:SetHeight(height)
	BUI.Dragging.MakeDraggable(window, {
		clamp = true,
		keepPlacement = true,
		skipClickThrough = true,
		wholePixels = true,
	})
	window:EnableMouse(true)
	return window
end

-- same dark as the top bar. solid for the ones you read a lot on
function Panel.DarkBack(window, isSolid)
	local band = BUI.BUILibClient.Layout.BAND
	BUI.Pixel.SetTemplate(window, band.shade, band.shade, band.shade, isSolid and 1 or band.alpha, 1, 1, 1, band.line)
end

function Panel.Window(width, height, title)
	local window = Panel.Bare(height)
	window:SetWidth(width)
	Kit.Box(window, 'page', 'edge')
	window.title = Kit.Text(window, title, TEXT.title, 'text')
	window.title:SetPoint('LEFT', window, 'TOPLEFT', INSET, -HEADER / 2)
	return window
end

-- puts the ones you see in a row and makes the window as wide as they are. a number is just room
function Panel.LineUp(window, pieces, gap, pad)
	local x = pad or INSET
	for _, piece in ipairs(pieces) do
		if type(piece) == 'number' then
			x = x + piece
		elseif piece:IsShown() then
			piece:ClearAllPoints()
			piece:SetPoint('LEFT', x, 0)
			-- rounded up as it is, that hair would make every piece one wider the second time
			x = x + math.ceil(piece:GetWidth() - WIDTH_FUZZ) + gap
		end
	end
	-- room that was read off a button has it too
	window:SetWidth(Widget.EvenSize(x - WIDTH_FUZZ))
end

-- puts them under each other from top down, tells where the last one ends
function Panel.StackUp(pieces, top)
	for _, piece in ipairs(pieces) do
		piece:ClearAllPoints()
		piece:SetPoint('TOPLEFT', 0, -top)
		piece:SetPoint('RIGHT')
		piece:Show()
		top = top + piece:GetHeight()
	end
	return top
end

-- no box around it, only lights up when you're on it. the icon is up to you
function Panel.WordButton(parent, size, text, OnClick, icon)
	local button = CreateFrame('Button', nil, parent)
	local x = size.pad
	if icon then
		Kit.SharpIcon(button, icon, 'text'):SetPoint('CENTER', button, 'LEFT', x + WORD.icon / 2, 0)
		x = x + WORD.icon + WORD.gap
	end
	local label = Kit.Text(button, '', size.text, 'text')
	label:SetPoint('LEFT', x, 0)
	button:SetHeight(size.height)
	function button.SetWord(word)
		label:SetText(word)
		button:SetWidth(x + math.ceil(label:GetStringWidth()) + size.pad)
	end
	button.SetWord(text)

	local shade = Kit.Fill(button, 'text', 'HIGHLIGHT')
	shade:SetAllPoints()
	shade:SetAlpha(WORD.shade)
	button:SetScript('OnClick', OnClick)
	return button
end

function Panel.IconButton(parent, icon, size, tip, OnClick)
	local button = Controls.SharpButton(parent, icon, size, tip, OnClick)
	-- you want to know what a grey one does too
	button:SetMotionScriptsWhileDisabled(true)
	return button
end

function Panel.SetUsable(button, isUsable)
	button:SetEnabled(isUsable)
	button:SetAlpha(isUsable and 1 or UNUSABLE)
end

-- the white line under one that's on
function Panel.OnLine(button, inset)
	local line = Kit.Fill(button, 'text', 'ARTWORK')
	line:SetPoint('BOTTOMLEFT', inset, 0)
	line:SetPoint('BOTTOMRIGHT', -inset, 0)
	line:SetHeight(ON_LINE)
	return line
end

-- names in a line of grey words
function Panel.White(text)
	return ('|cffffffff%s|r'):format(text)
end

function Panel.Heading(parent, text)
	local heading = CreateFrame('Frame', nil, parent)
	heading:SetHeight(25)
	heading.text = Kit.Text(heading, text, TEXT.heading, 'muted')
	heading.text:SetPoint('BOTTOMLEFT', INSET, 4)
	return heading
end

local function Shade(row, alpha)
	local shade = Kit.Fill(row, 'text', 'BACKGROUND')
	shade:SetAllPoints()
	shade:SetAlpha(alpha)
	shade:Hide()
	return shade
end

local function Row(parent, label)
	local row = CreateFrame('Frame', nil, parent)
	row:SetHeight(ROW.height)
	row.stripe, row.pointed = Shade(row, ROW.shade), Shade(row, ROW.pointed)
	row:EnableMouseMotion(true)
	row:SetScript('OnEnter', function() row.pointed:Show() end)
	row:SetScript('OnLeave', function() row.pointed:Hide() end)
	row.label = Kit.Text(row, label, TEXT.label, 'text')
	row.label:SetPoint('LEFT', ROW.inset, 0)
	return row
end

-- or the row goes dark again as soon as you're on its switch
local function PassMouse(frame)
	frame:SetPropagateMouseMotion(true)
	for _, child in ipairs({ frame:GetChildren() }) do PassMouse(child) end
end

local function Place(row, control)
	control:SetPoint('RIGHT', -ROW.inset, 0)
	PassMouse(control)
	row.control = control
	return row
end

function Panel.SetRowOn(row, isOn)
	row:SetAlpha(isOn and 1 or 0.45)
	row.shield:SetShown(not isOn)
end

-- sits over a greyed out row and takes the clicks
local function AddShield(row)
	row.shield = CreateFrame('Frame', nil, row)
	row.shield:SetAllPoints()
	row.shield:SetFrameLevel(row:GetFrameLevel() + 20)
	row.shield:EnableMouse(true)
	row.shield:Hide()
	return row
end

local function Well(parent)
	local well = parent:CreateTexture(nil, 'BACKGROUND', nil, 1)
	well:SetAllPoints()
	well:SetColorTexture(0, 0, 0, WELL)
end

-- only the sign, it lights up when you're on it
local function StepButton(parent, width, icon, OnClick)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(width, CONTROL)
	local sign = Kit.Glyph(button, icon, SIGN.size, 'text')
	sign:SetPoint('CENTER')
	sign:SetAlpha(SIGN.idle)
	button:SetScript('OnEnter', function() sign:SetAlpha(1) end)
	button:SetScript('OnLeave', function() sign:SetAlpha(SIGN.idle) end)
	button:SetScript('OnClick', OnClick)
	return button
end

-- shift goes ten at a time, with the arrow keys too
function Panel.StepSize()
	return IsShiftKeyDown() and 10 or 1
end

function Panel.StepperRow(parent, label, Read, Write)
	local row = AddShield(Row(parent, label))
	local stepper = CreateFrame('Frame', nil, row)
	stepper:SetSize(STEPPER.button * 2 + STEPPER.field, CONTROL)
	Well(stepper)

	local edit = Kit.EditBox(stepper)
	edit:SetSize(STEPPER.field, CONTROL)
	edit:SetPoint('CENTER')
	edit:SetJustifyH('CENTER')

	-- from the number you see, a drag leaves it somewhere in between
	StepButton(stepper, STEPPER.button, 'minus', function() Write(math.round(Read()) - Panel.StepSize()) end):SetPoint('LEFT')
	StepButton(stepper, STEPPER.button, 'plus', function() Write(math.round(Read()) + Panel.StepSize()) end):SetPoint('RIGHT')

	function row.Refresh()
		if not edit:HasFocus() then edit:SetText(math.round(Read())) end
	end
	edit:SetScript('OnEnterPressed', function()
		local typed = tonumber(edit:GetText())
		edit:ClearFocus()
		if typed then Write(typed) end
	end)
	edit:SetScript('OnEscapePressed', edit.ClearFocus)
	-- it loses that too when the row goes away, and then there's nothing to read
	edit:SetScript('OnEditFocusLost', function()
		if row:IsVisible() then row.Refresh() end
	end)
	return Place(row, stepper)
end

-- the character window repaints every switch there is, ours can only read while its row is up
function Panel.SwitchRow(parent, Read, Write)
	local row = Row(parent)
	local isOn = Read()
	local switch = Kit.Switch(row, function() return isOn end, Write)
	function row.Refresh()
		isOn = Read()
		switch.Refresh()
	end
	return Place(row, switch)
end

function Panel.MenuRow(parent, Items, ReadText)
	local row = Row(parent)
	local menu = CreateFrame('Button', nil, row)
	menu:SetSize(MENU.width, CONTROL)
	Well(menu)
	local arrow = Kit.Glyph(menu, 'dropdown', MENU.arrow, 'text')
	arrow:SetPoint('RIGHT', -MENU.pad, 0)
	local text = Kit.Text(menu, '', TEXT.label, 'text')
	text:SetPoint('LEFT', MENU.pad, 0)
	text:SetPoint('RIGHT', arrow, 'LEFT', -MENU.pad, 0)
	text:SetWordWrap(false)
	menu:SetScript('OnClick', function()
		Skin.ContextMenu(Items(), { anchor = menu, width = MENU.list, offsetY = -4 })
	end)
	function row.Refresh()
		text:SetText(ReadText())
	end
	return Place(row, menu)
end

local function NumberBox(slide)
	local box = CreateFrame('Frame', nil, slide)
	box:SetSize(SLIDE.number, CONTROL)
	box:SetPoint('RIGHT')
	Well(box)
	local number = Kit.Text(box, '', TEXT.label, 'text')
	number:SetPoint('CENTER')
	return number
end

-- Finish is for when you let go of it
function Panel.SliderRow(parent, Read, Write, Finish)
	local row = Row(parent)
	local slide = CreateFrame('Frame', nil, row)
	slide:SetSize(SLIDE.width + SLIDE.button * 2 + SLIDE.gap * 4 + SLIDE.number, CONTROL)
	local bar = Kit.SliderBar(slide, SLIDE.width, CONTROL)
	bar:SetPoint('LEFT', SLIDE.button + SLIDE.gap, 0)
	local number = NumberBox(slide)

	local function Step(distance)
		local min, max = bar:GetMinMaxValues()
		Write(math.clamp(math.round(Read()) + distance, min, max))
		Finish()
	end
	StepButton(slide, SLIDE.button, 'minus', function() Step(-Panel.StepSize()) end):SetPoint('LEFT')
	StepButton(slide, SLIDE.button, 'plus', function() Step(Panel.StepSize()) end):SetPoint('LEFT', bar, 'RIGHT', SLIDE.gap, 0)

	bar:SetScript('OnMouseUp', Finish)
	bar:SetScript('OnValueChanged', function(_, value, isYou)
		number:SetText(value)
		if isYou then Write(value) end
	end)
	function row.SetRange(min, max)
		bar:SetMinMaxValues(min, max)
	end
	function row.Refresh()
		bar:SetValue(math.round(Read()))
		number:SetText(math.round(Read()))
	end
	return Place(row, slide)
end

function Panel.TintRow(parent, Read, OnClick)
	local row = Row(parent)
	local swatch = Kit.Swatch(row, TINT.height, OnClick)
	swatch:SetWidth(TINT.width)
	function row.Refresh()
		swatch.fill:SetVertexColor(Read())
	end
	return Place(row, swatch)
end
