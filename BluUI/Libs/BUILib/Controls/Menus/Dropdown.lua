local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local ROW_HEIGHT = 22
local INSET = Widget.PANEL_INSET

-- a popover won't close while one of these is open
Controls.openMenus = 0

function Controls.MouseDown()
	return IsMouseButtonDown('LeftButton') or IsMouseButtonDown('RightButton')
end

local function RowEnter(row)
	row.hover:Show()
	row.text:SetTextColor(1, 1, 1)
	if row.item.tip then Widget.ShowTip(row, row.item.tip) end
end

local function RowLeave(row)
	row.hover:Hide()
	if not row.selected then row.text:SetTextColor(unpack(Theme.text.secondary)) end
	if row.item.tip then Widget.HideTip() end
end

local function Row(menu, index)
	local top = -(index - 1) * ROW_HEIGHT
	local row = CreateFrame('Button', nil, menu.list)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint('TOPLEFT', 0, top)
	row:SetPoint('TOPRIGHT', 0, top)
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('OnLeave', RowLeave)
	row:SetScript('OnClick', function() menu.Choose(row.item.value) end)

	row.text = row:CreateFontString(nil, 'OVERLAY')
	row.text:SetPoint('LEFT', 6, 0)

	row.mark = row:CreateTexture(nil, 'BACKGROUND')
	row.mark:SetAllPoints()
	row.mark:SetColorTexture(1, 1, 1, 0.06)

	row.hover = row:CreateTexture(nil, 'BACKGROUND', nil, 1)
	row.hover:SetAllPoints()
	row.hover:SetColorTexture(unpack(BUILib.Layout.SOLID_HOVER))
	row.hover:Hide()

	menu.rows[index] = row
	return row
end

local function ScrollBar(menu, scrollFrame)
	local track = CreateFrame('Frame', nil, menu, 'BackdropTemplate')
	track:SetWidth(6)
	track:SetPoint('TOPRIGHT', -INSET, -INSET)
	track:SetPoint('BOTTOMRIGHT', -INSET, INSET)
	track:SetBackdrop({ bgFile = Widget.WHITE })
	track:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
	track:Hide()

	local thumb = CreateFrame('Frame', nil, track, 'BackdropTemplate')
	thumb:SetSize(6, 20)
	thumb:SetPoint('TOP')
	thumb:SetBackdrop({ bgFile = Widget.WHITE })
	thumb:SetBackdropColor(0.4, 0.4, 0.4, 1)

	return Widget.ScrollLogic(scrollFrame, menu.list, track, thumb, {
		step = ROW_HEIGHT * 2,
		onShow = function(needed)
			scrollFrame:SetPoint('BOTTOMRIGHT', needed and -(INSET + 8) or -INSET, INSET)
		end,
	})
end

local function CloseMenu(menu)
	menu:SetScript('OnUpdate', nil)
	menu.arrow:SetTexCoord(0, 1, 0, 1)
	Widget.HideMenuAnimated(menu)
end

local function WatchMenu(menu)
	local button = menu.button
	local buttonGone = not button:IsVisible() or Widget.AnchorMoved(button, menu.buttonTop)
	local clickedAway = Controls.MouseDown() and not button:IsMouseOver() and not menu:IsMouseOver()
	if buttonGone or clickedAway then CloseMenu(menu) end
end

local function MenuShown(menu)
	Controls.openMenus = Controls.openMenus + 1
	menu:Raise()
	menu.buttonTop = menu.button:GetTop()
	menu:SetScript('OnUpdate', WatchMenu)
end

local function MenuHidden(menu)
	Controls.openMenus = Controls.openMenus - 1
	menu:SetScript('OnUpdate', nil)
end

local function Menu(button, arrow, Choose)
	local menu = CreateFrame('Frame', nil, UIParent)
	BUILib.Float(menu)
	menu.button = button
	menu.arrow = arrow
	menu.Choose = Choose
	menu.rows = {}
	Widget.DrawCardShape(menu, Widget.INPUT_RADIUS, Theme.bg.input, Theme.border.input, 'BACKGROUND', 0, 0)
	Widget.LiftAbove(menu, button:GetParent())
	menu:SetClampedToScreen(true)
	menu:EnableMouseWheel(true)
	menu:Hide()

	local scrollFrame = CreateFrame('ScrollFrame', nil, menu)
	scrollFrame:SetPoint('TOPLEFT', INSET, -INSET)
	scrollFrame:SetPoint('BOTTOMRIGHT', -INSET, INSET)

	menu.list = CreateFrame('Frame', nil, scrollFrame)
	scrollFrame:SetScrollChild(menu.list)

	menu.scrollFrame = scrollFrame
	menu.scrollLogic = ScrollBar(menu, scrollFrame)
	menu:SetScript('OnMouseWheel', function(_, delta) menu.scrollLogic.DoScroll(delta) end)
	menu:SetScript('OnShow', MenuShown)
	menu:SetScript('OnHide', MenuHidden)
	return menu
end

local function FillMenu(menu, items, value)
	local width = menu.button:GetWidth()
	menu:SetSize(width, math.min(#items, 10) * ROW_HEIGHT + INSET * 2)
	menu.list:SetSize(width - INSET * 2, #items * ROW_HEIGHT)

	for index, item in ipairs(items) do
		local row = menu.rows[index] or Row(menu, index)
		row.item = item
		row.selected = item.value == value
		BUILib.WriteFont(row.text, item.fontPath or BUILib.Font, 11, '')
		row.text:SetText(item.text)
		row.text:SetTextColor(unpack(row.selected and Theme.text.primary or Theme.text.secondary))
		row.mark:SetShown(row.selected)
		row:Show()
	end
	for index = #items + 1, #menu.rows do menu.rows[index]:Hide() end

	menu.scrollFrame:SetVerticalScroll(0)
	BUILib.Defer(menu.scrollLogic.UpdateThumb)
end

local function PlaceMenu(menu)
	local button = menu.button
	Widget.MatchScale(menu, button)
	menu:ClearAllPoints()
	if button:GetBottom() < menu:GetHeight() + 50 then
		menu:SetPoint('BOTTOMLEFT', button, 'TOPLEFT', 0, 2)
	else
		menu:SetPoint('TOPLEFT', button, 'BOTTOMLEFT', 0, -2)
	end
end

function Controls.Dropdown(parent, items, value, onSelect, tooltip, width)
	if value == nil and items[1] then value = items[1].value end

	local button = CreateFrame('Button', nil, Widget.Unwrap(parent))
	button:SetSize(width, BUILib.ROW_HEIGHT)
	local SetHighlighted = Widget.RoundedInput(button)

	local text = button:CreateFontString(nil, 'OVERLAY')
	text:SetPoint('LEFT', 10, 0)
	text:SetPoint('RIGHT', -25, 0)
	text:SetJustifyH('LEFT')
	text:SetTextColor(unpack(Theme.text.primary))

	local arrow = button:CreateTexture(nil, 'OVERLAY')
	arrow:SetTexture(BUILib.GetLibMedia('dropdown'))
	arrow:SetSize(11, 11)
	arrow:SetPoint('RIGHT', -10, 0)
	arrow:SetVertexColor(unpack(Theme.text.secondary))

	local menu

	local function ShowValue()
		local _, item = FindInTableIf(items, function(entry) return entry.value == value end)
		BUILib.WriteFont(text, item and item.fontPath or BUILib.Font, BUILib.FONT_SIZE, '')
		text:SetText(item and item.text or value or '')
	end

	local function Choose(newValue)
		value = newValue
		ShowValue()

		-- picking can move the button, the menu fades out where it was
		local left, top = menu:GetLeft(), menu:GetTop()
		menu:ClearAllPoints()
		menu:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
		CloseMenu(menu)
		onSelect(newValue)
	end

	button:SetScript('OnClick', function()
		menu = menu or Menu(button, arrow, Choose)
		if menu:IsShown() then return CloseMenu(menu) end

		FillMenu(menu, items, value)
		PlaceMenu(menu)
		arrow:SetTexCoord(0, 1, 1, 0)
		Widget.ShowMenuAnimated(menu)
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
