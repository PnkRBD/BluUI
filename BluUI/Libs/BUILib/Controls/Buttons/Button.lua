local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

function Controls.Button(parent, text, width, onClick)
	local normal = Theme.button.normal

	local wrapped = Widget.New(parent, 'Button', { raw = true, size = { Widget.EvenSize(width), BUILib.ROW_HEIGHT } })
	local button = wrapped.frame

	local shape = Widget.DrawCardShape(button, 6, normal, Theme.border.default, 'BACKGROUND', 0, 0)
	local label = wrapped:CreateText({ text = text })
	label:SetPoint('CENTER')

	local function PaintShape(color)
		shape:SetVertexColor(unpack(color))
	end

	-- grows when the text needs it, never shrinks back
	local function FitText()
		local needed = label:GetStringWidth() + 24
		if needed > button:GetWidth() then button:SetWidth(Widget.EvenSize(needed)) end
	end

	button:HookScript('OnEnter', function() PaintShape(Theme.button.hover) end)
	button:HookScript('OnLeave', function() PaintShape(normal) end)
	button:SetScript('OnMouseDown', function()
		if button:IsEnabled() then label:SetPoint('CENTER', 1, -1) end
	end)
	button:SetScript('OnMouseUp', function() label:SetPoint('CENTER') end)
	button:SetScript('OnClick', onClick)

	function button:SetText(newText)
		label:SetText(newText)
		FitText()
	end

	function button:SetEnabled(enabled)
		if enabled then
			button:Enable()
			label:SetTextColor(unpack(Theme.text.primary))
			PaintShape(normal)
		else
			button:Disable()
			label:SetTextColor(unpack(Theme.text.disabled))
			PaintShape(Theme.control.disabled)
		end
	end

	FitText()
	return wrapped
end
