local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

function Controls.TextBox(parent, text, onEnter, tooltip, width)
	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container:SetSize(width, BUILib.ROW_HEIGHT)

	local box = CreateFrame('EditBox', nil, container)
	box:SetAllPoints()
	box:EnableMouse(true)
	box:SetAutoFocus(false)
	box:SetTextInsets(10, 10, 0, 0)
	BUILib.WriteFont(box, BUILib.Font, 12, '')
	box:SetTextColor(unpack(Theme.text.primary))
	box:SetText(text)
	container.editbox = box

	local SetHighlighted = Widget.RoundedInput(box)

	box:SetScript('OnEnter', function() SetHighlighted(true) end)
	box:SetScript('OnLeave', function()
		-- still typing, keep it lit
		if not box:HasFocus() then SetHighlighted(false) end
	end)
	box:SetScript('OnEditFocusGained', function() SetHighlighted(true) end)
	box:SetScript('OnEditFocusLost', function() SetHighlighted(false) end)
	box:SetScript('OnEscapePressed', box.ClearFocus)
	box:SetScript('OnEnterPressed', function()
		box:ClearFocus()
		if onEnter then onEnter(box:GetText()) end
	end)

	if tooltip then Widget.Tooltip(box, tooltip) end

	return Widget.Wrap(container)
end
