local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local ROW_HEIGHT = 22
local MAX_ROWS = 10
local SELECTED = { 1, 1, 1, 0.06 }

local function FindItem(items, value)
	for _, item in ipairs(items) do
		if item.value == value then return item end
	end
end

local function MouseDown()
	return IsMouseButtonDown('LeftButton') or IsMouseButtonDown('RightButton')
end

local function NewMenu(parentFrame, width)
	local inset = Widget.PANEL_INSET

	local menu = Widget.New(UIParent, 'Frame', nil, { raw = true, size = { width, 100 } }).frame
	Widget.RoundedPanel(menu, Widget.INPUT_RADIUS, Theme.bg.input, Theme.border.input)
	Widget.LiftAbove(menu, parentFrame)
	menu:SetClampedToScreen(true)
	menu:Hide()

	local scrollFrame = CreateFrame('ScrollFrame', nil, menu)
	scrollFrame:SetPoint('TOPLEFT', inset, -inset)
	scrollFrame:SetPoint('BOTTOMRIGHT', -inset, inset)

	local list = CreateFrame('Frame', nil, scrollFrame)
	list:SetWidth(width - inset * 2)
	scrollFrame:SetScrollChild(list)

	local track = CreateFrame('Frame', nil, menu, 'BackdropTemplate')
	track:SetWidth(6)
	track:SetPoint('TOPRIGHT', -inset, -inset)
	track:SetPoint('BOTTOMRIGHT', -inset, inset)
	track:SetBackdrop({ bgFile = Widget.WHITE })
	track:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
	track:Hide()

	local thumb = CreateFrame('Frame', nil, track, 'BackdropTemplate')
	thumb:SetSize(6, 20)
	thumb:SetPoint('TOP')
	thumb:SetBackdrop({ bgFile = Widget.WHITE })
	thumb:SetBackdropColor(0.4, 0.4, 0.4, 1)

	local scrollLogic = Widget.ScrollLogic(scrollFrame, list, track, thumb, {
		step = ROW_HEIGHT * 2,
		onShow = function(needed)
			scrollFrame:SetPoint('BOTTOMRIGHT', needed and -(inset + 8) or -inset, inset)
		end,
	})
	menu:EnableMouseWheel(true)
	menu:SetScript('OnMouseWheel', function(_, delta) scrollLogic.DoScroll(delta) end)

	return menu, scrollFrame, list, scrollLogic
end

local function RowEnter(row)
	row.hover:Show()
	row.text:SetTextColor(1, 1, 1)
	if row.tip then Widget.ShowTip(row, row.tip) end
end

local function RowLeave(row)
	row.hover:Hide()
	if not row.selected then row.text:SetTextColor(unpack(Theme.text.secondary)) end
	if row.tip then Widget.HideTip() end
end

local function NewRow(list)
	local row = CreateFrame('Button', nil, list)
	row:SetHeight(ROW_HEIGHT)
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('OnLeave', RowLeave)

	row.text = row:CreateFontString(nil, 'OVERLAY')
	row.text:SetPoint('LEFT', 6, 0)

	row.mark = row:CreateTexture(nil, 'BACKGROUND')
	row.mark:SetAllPoints()
	row.mark:SetColorTexture(unpack(SELECTED))

	row.hover = row:CreateTexture(nil, 'BACKGROUND', nil, 1)
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(unpack(BUILib.Layout.SOLID_HOVER))
	row.hover:Hide()

	return row
end

function Controls.Dropdown(parent, items, selected, onSelect, tooltip, width)
	local parentFrame = Widget.Unwrap(parent)
	local value = selected
	if value == nil and items[1] then value = items[1].value end

	local button = Widget.New(parentFrame, 'Button', nil, { raw = true, size = { width, BUILib.ROW_HEIGHT } }).frame
	local SetHighlighted = Widget.RoundedInput(button)

	local buttonText = button:CreateFontString(nil, 'OVERLAY')
	buttonText:SetPoint('LEFT', 10, 0)
	buttonText:SetPoint('RIGHT', -25, 0)
	buttonText:SetJustifyH('LEFT')
	buttonText:SetTextColor(unpack(Theme.text.primary))

	local arrow = button:CreateTexture(nil, 'OVERLAY')
	arrow:SetTexture(BUILib.GetLibMedia('dropdown'))
	arrow:SetSize(11, 11)
	arrow:SetPoint('RIGHT', -10, 0)
	arrow:SetVertexColor(unpack(Theme.text.secondary))

	local function SetArrowOpen(open)
		if open then
			arrow:SetTexCoord(0, 1, 1, 0)
		else
			arrow:SetTexCoord(0, 1, 0, 1)
		end
	end
	SetArrowOpen(false)

	local menu, scrollFrame, list, scrollLogic = NewMenu(parentFrame, width)
	local watcher = CreateFrame('Frame')
	local rows = {}

	local function Close()
		Widget.HideMenuAnimated(menu)
		SetArrowOpen(false)
	end

	menu:SetScript('OnShow', function()
		menu:Raise()
		BUILib._popupCount = (BUILib._popupCount or 0) + 1

		local buttonTop = button:GetTop()
		watcher:SetScript('OnUpdate', function()
			local anchorGone = not button:IsVisible() or Widget.AnchorMoved(button, buttonTop)
			local clickedAway = MouseDown() and not button:IsMouseOver() and not menu:IsMouseOver()
			if not anchorGone and not clickedAway then return end

			watcher:SetScript('OnUpdate', nil)
			Close()
		end)
	end)
	menu:SetScript('OnHide', function()
		BUILib._popupCount = math.max(0, BUILib._popupCount - 1)
		watcher:SetScript('OnUpdate', nil)
	end)

	local function ShowValue()
		local item = FindItem(items, value)
		buttonText:SetText(item and item.text or value or '')
		BUILib.WriteFont(buttonText, item and item.fontPath or BUILib.Font, BUILib.FONT_SIZE, '')
	end

	local function Choose(newValue)
		value = newValue
		ShowValue()

		local left, top = menu:GetLeft(), menu:GetTop()
		menu:ClearAllPoints()
		menu:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
		Close()
		onSelect(newValue)
	end

	local function Fill()
		for _, row in ipairs(rows) do row:Hide() end

		local menuWidth = button:GetWidth()
		menu:SetWidth(menuWidth)
		list:SetWidth(menuWidth - Widget.PANEL_INSET * 2)

		for index, item in ipairs(items) do
			local row = rows[index] or NewRow(list)
			rows[index] = row

			local top = -(index - 1) * ROW_HEIGHT
			local isSelected = item.value == value
			row:SetPoint('TOPLEFT', 0, top)
			row:SetPoint('TOPRIGHT', 0, top)
			BUILib.WriteFont(row.text, item.fontPath or BUILib.Font, 11, '')
			row.text:SetText(item.text)
			row.text:SetTextColor(unpack(isSelected and Theme.text.primary or Theme.text.secondary))
			row.mark:SetShown(isSelected)
			row.selected = isSelected
			row.tip = item.tip
			row:SetScript('OnClick', function() Choose(item.value) end)
			row:Show()
		end

		list:SetHeight(#items * ROW_HEIGHT)
		menu:SetHeight(math.min(#items, MAX_ROWS) * ROW_HEIGHT + Widget.PANEL_INSET * 2)
		scrollFrame:SetVerticalScroll(0)
		BUILib.Defer(scrollLogic.UpdateThumb)
	end

	local function PlaceMenu()
		Widget.MatchScale(menu, button)
		menu:ClearAllPoints()
		if button:GetBottom() < menu:GetHeight() + 50 then
			menu:SetPoint('BOTTOMLEFT', button, 'TOPLEFT', 0, 2)
		else
			menu:SetPoint('TOPLEFT', button, 'BOTTOMLEFT', 0, -2)
		end
	end

	button:SetScript('OnClick', function()
		if menu:IsShown() then
			Close()
			return
		end

		Fill()
		PlaceMenu()
		Widget.ShowMenuAnimated(menu)
		SetArrowOpen(true)
	end)
	button:SetScript('OnEnter', function()
		SetHighlighted(true)
		arrow:SetVertexColor(1, 1, 1)
	end)
	button:SetScript('OnLeave', function()
		SetHighlighted(false)
		arrow:SetVertexColor(unpack(Theme.text.secondary))
	end)
	if tooltip then Widget.Tooltip(button, tooltip) end

	ShowValue()
	return Widget.Wrap(button)
end
