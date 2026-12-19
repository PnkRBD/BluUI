local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local MINUS_SIGN = '\226\136\146'

local function CleanTypedNumber(editBox, userInput)
	if not userInput then return end

	local text = editBox:GetText()
	local number = text:gsub('[^%d%-]', ''):gsub('(.)%-', '%1')
	if number ~= text then editBox:SetText(number) end
end

function Controls.Stepper(parent, value, minValue, maxValue, step, onChange, width, height)
	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container:SetSize(width, height)

	local field = Widget.New(container, 'Frame', nil, { bg = Theme.bg.input, border = Theme.border.input }).frame
	field:SetAllPoints()
	field:EnableMouse(true)

	local function Highlight()
		field:SetBackdropBorderColor(Theme.GetAccent())
	end

	local function Unhighlight()
		field:SetBackdropBorderColor(unpack(Theme.border.input))
	end

	field:SetScript('OnEnter', Highlight)
	field:SetScript('OnLeave', Unhighlight)

	local function ButtonEnter(button)
		button:SetBackdropColor(unpack(Theme.bg.light))
		Highlight()
	end

	local function ButtonLeave(button)
		button:SetBackdropColor(unpack(Theme.bg.medium))
		Unhighlight()
	end

	local function Button(text, point, offset)
		local button = CreateFrame('Button', nil, field, 'BackdropTemplate')
		button:SetSize(height, height - 2)
		button:SetPoint(point, offset, 0)
		button:SetBackdrop({ bgFile = Widget.WHITE })
		button:SetBackdropColor(unpack(Theme.bg.medium))
		button:SetScript('OnEnter', ButtonEnter)
		button:SetScript('OnLeave', ButtonLeave)

		local label = button:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(label, BUILib.Font, 13, '')
		label:SetPoint('CENTER')
		label:SetText(text)
		label:SetTextColor(unpack(Theme.text.primary))

		return button
	end

	local minus = Button(MINUS_SIGN, 'LEFT', 1)
	local plus = Button('+', 'RIGHT', -1)

	local valueBox = CreateFrame('EditBox', nil, field)
	valueBox:SetPoint('LEFT', minus, 'RIGHT', 2, 0)
	valueBox:SetPoint('RIGHT', plus, 'LEFT', -2, 0)
	valueBox:SetHeight(height - 2)
	BUILib.WriteFont(valueBox, BUILib.Font, 12, '')
	valueBox:SetTextColor(unpack(Theme.text.primary))
	valueBox:SetJustifyH('CENTER')
	valueBox:SetAutoFocus(false)
	valueBox:SetMaxLetters(6)
	container.valueBox = valueBox

	if minValue < 0 then
		valueBox:SetScript('OnTextChanged', CleanTypedNumber)
	else
		valueBox:SetNumeric(true)
	end

	local onLimit

	local function ShowValue()
		valueBox:SetText(tostring(value))
	end

	local function Change(requested)
		if requested > maxValue and onLimit then onLimit() end

		value = math.clamp(requested, minValue, maxValue)
		ShowValue()
		onChange(value)
	end

	minus:SetScript('OnClick', function() Change(value - step) end)
	plus:SetScript('OnClick', function() Change(value + step) end)

	valueBox:SetScript('OnEnterPressed', valueBox.ClearFocus)
	valueBox:SetScript('OnEditFocusLost', function()
		Change(tonumber(valueBox:GetText()) or value)
	end)
	valueBox:SetScript('OnEscapePressed', function()
		valueBox:ClearFocus()
		ShowValue()
	end)

	function container:GetValue() return value end

	function container:SetValue(newValue)
		value = newValue
		ShowValue()
	end

	function container:SetMax(newMax, limitHandler)
		maxValue = math.max(minValue, newMax)
		onLimit = limitHandler
		if value <= maxValue then return end

		value = maxValue
		ShowValue()
		onChange(value)
	end

	ShowValue()
	return Widget.Wrap(container)
end
