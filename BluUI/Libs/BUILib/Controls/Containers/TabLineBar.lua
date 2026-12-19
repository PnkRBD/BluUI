local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local ROW_HEIGHT = 32
local LINE_SHRINK = 12

function Controls.TabLineBar(parent, names, selected, onSelect, width)
	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container:SetSize(width, ROW_HEIGHT)

	local buttons = {}
	local sliding = false

	local function LineTarget(index, button)
		if index ~= selected then return 0 end
		if button.hovered then return button.fullWidth end

		return math.max(2, Widget.EvenSize(button.fullWidth - LINE_SHRINK))
	end

	local function SlideLines(_, elapsed)
		local step = 1 - math.exp(-16 * elapsed)
		local settled = true

		for index, button in ipairs(buttons) do
			local target = LineTarget(index, button)
			local lineWidth = math.lerp(button.lineWidth, target, step)
			if math.abs(target - lineWidth) < 0.5 then
				lineWidth = target
			else
				settled = false
			end

			button.lineWidth = lineWidth
			if lineWidth < 0.5 then
				button.line:Hide()
			else
				button.line:SetWidth(lineWidth)
				button.line:Show()
			end
		end

		if not settled then return end
		sliding = false
		container:SetScript('OnUpdate', nil)
	end

	local function Paint()
		for index, button in ipairs(buttons) do
			if index == selected then
				button.text:SetTextColor(unpack(Theme.text.primary))
			elseif button.hovered then
				button.text:SetTextColor(unpack(Theme.text.secondary))
			else
				button.text:SetTextColor(unpack(Theme.text.muted))
			end
		end

		if sliding then return end
		sliding = true
		container:SetScript('OnUpdate', SlideLines)
	end

	local x = 0
	for index, name in ipairs(names) do
		local button = CreateFrame('Button', nil, container)
		button:SetHeight(ROW_HEIGHT)

		button.text = button:CreateFontString(nil, 'OVERLAY')
		BUILib.WriteFont(button.text, BUILib.Font, 13, '')
		button.text:SetPoint('CENTER', 0, 2)
		button.text:SetText(name)
		button.text:SetTextColor(unpack(Theme.text.muted))

		button.fullWidth = Widget.EvenSize(button.text:GetStringWidth() + 24)
		button.lineWidth = 0
		button:SetWidth(button.fullWidth)
		button:SetPoint('TOPLEFT', x, 0)
		x = x + button.fullWidth

		button.line = Widget.CreateAccent(button)
		button.line:SetHeight(2)
		button.line:SetWidth(1)
		button.line:SetPoint('BOTTOM')
		button.line:Hide()

		button:SetScript('OnClick', function()
			selected = index
			Paint()
			onSelect(index)
		end)
		button:SetScript('OnEnter', function()
			button.hovered = true
			Paint()
		end)
		button:SetScript('OnLeave', function()
			button.hovered = nil
			Paint()
		end)

		buttons[index] = button
	end

	local baseLine = Widget.Create(container, unpack(Theme.border.default))
	Widget.HairlineHeight(baseLine)
	baseLine:SetPoint('BOTTOMLEFT')
	baseLine:SetPoint('BOTTOMRIGHT')

	Paint()

	function container:SetSelected(index)
		selected = index
		Paint()
	end

	return Widget.Wrap(container)
end
