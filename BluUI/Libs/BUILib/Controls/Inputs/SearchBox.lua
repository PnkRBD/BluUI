local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

function Controls.SearchBox(parent, placeholder, onSearch, width)
	local search = Widget.New(parent, 'Frame', nil, { bg = Theme.bg.input, border = Theme.border.input, size = { width, BUILib.ROW_HEIGHT } })
	local container = search.frame

	local function Highlight()
		container:SetBackdropBorderColor(Theme.GetAccent())
	end

	local function Unhighlight()
		container:SetBackdropBorderColor(unpack(Theme.border.input))
	end

	container:SetScript('OnEnter', Highlight)
	container:SetScript('OnLeave', Unhighlight)

	local icon = container:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(16, 16)
	icon:SetPoint('LEFT', 10, 0)
	icon:SetTexture('Interface\\Common\\UI-Searchbox-Icon')
	icon:SetVertexColor(unpack(Theme.text.muted))

	local clear = Controls.Icon(container, { preset = 'clear', size = 20 })
	clear:SetPoint('RIGHT', -6, 0)
	clear:HookScript('OnEnter', Highlight)
	clear:HookScript('OnLeave', Unhighlight)
	clear:Hide()

	local editBox = CreateFrame('EditBox', nil, container)
	editBox:SetPoint('LEFT', icon, 'RIGHT', 8, 0)
	editBox:SetPoint('RIGHT', clear.frame, 'LEFT', -6, 0)
	editBox:SetHeight(20)
	editBox:SetAutoFocus(false)
	editBox:EnableMouse(true)
	BUILib.WriteFont(editBox, BUILib.Font, 12, '')
	editBox:SetTextColor(unpack(Theme.text.primary))
	container.editbox = editBox

	local hint = editBox:CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(hint, BUILib.Font, 12, '')
	hint:SetPoint('LEFT')
	hint:SetText(placeholder)
	hint:SetTextColor(unpack(Theme.text.muted))

	editBox:SetScript('OnEnter', Highlight)
	editBox:SetScript('OnLeave', function()
		if not editBox:HasFocus() then Unhighlight() end
	end)
	editBox:SetScript('OnEditFocusGained', Highlight)
	editBox:SetScript('OnEditFocusLost', Unhighlight)
	editBox:SetScript('OnEscapePressed', editBox.ClearFocus)
	editBox:SetScript('OnTextChanged', function()
		local text = editBox:GetText()
		hint:SetShown(text == '')
		clear:SetShown(text ~= '')
		onSearch(text)
	end)

	clear:SetScript('OnClick', function()
		editBox:SetText('')
		editBox:ClearFocus()
	end)

	function container:SetValue(text)
		editBox:SetText(text)
	end

	return search
end
