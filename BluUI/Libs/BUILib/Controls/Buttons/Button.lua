local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Widget = BUILib.Widget
local Theme = BUILib.Theme

local RADIUS = 6
local TEXT_PAD = 24

local function PaintShape(shape, color)
	Widget.SetShapeColor(shape, color[1], color[2], color[3], color[4] or 1)
end

function Controls.Button(parent, text, width, onClick)
	local normal = Theme.button.normal
	local hover = Theme.button.hover

	local self = Widget.New(parent, 'Button', nil, { raw = true, size = { width, BUILib.ROW_HEIGHT } })
	local button = self.frame
	button._noGridStretch = true

	local fill = Widget.RoundedShape(button, RADIUS, normal, Theme.border.default, 'BACKGROUND', 0, 0)
	button:HookScript('OnEnter', function() PaintShape(fill, hover) end)
	button:HookScript('OnLeave', function() PaintShape(fill, normal) end)

	local label = self:CreateText({ text = text })
	label:SetPoint('CENTER')

	local function TextWidth()
		return label:GetStringWidth() + TEXT_PAD
	end

	button:SetWidth(Widget.EvenSize(math.max(width, TextWidth())))

	button:SetScript('OnMouseDown', function()
		if button:IsEnabled() then label:SetPoint('CENTER', 1, -1) end
	end)
	button:SetScript('OnMouseUp', function() label:SetPoint('CENTER') end)
	button:SetScript('OnClick', onClick)

	function button:SetText(newText)
		label:SetText(newText)
		local needed = TextWidth()
		if needed > button:GetWidth() then button:SetWidth(Widget.EvenSize(needed)) end
	end

	function button:SetEnabled(enabled)
		local background = enabled and normal or Theme.control.disabled
		local textColor = enabled and Theme.text.primary or Theme.text.disabled

		if enabled then
			button:Enable()
		else
			button:Disable()
		end
		label:SetTextColor(unpack(textColor))
		PaintShape(fill, background)
	end

	return self
end
