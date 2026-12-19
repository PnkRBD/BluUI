local BUILib = LibStub("BUILib")
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout
local Controls = BUILib.Controls
local Theme = BUILib.Theme

local PositionInTab = Layout.PositionInTab
local COMPACT_MARGIN = Layout.COMPACT_MARGIN
local CONTROL_HEIGHT = Layout.CONTROL_HEIGHT

local LABEL_OFFSET = Layout.LABEL_OFFSET
local TOGGLE_HEIGHT = BUILib.TOGGLE_HEIGHT

Layout.HEIGHTS = {
	toggle = TOGGLE_HEIGHT, checkbox = TOGGLE_HEIGHT, slider = 70, sliderInput = 42, compactSlider = 42,
	button = CONTROL_HEIGHT, editbox = CONTROL_HEIGHT,
	editboxWithLabel = CONTROL_HEIGHT + LABEL_OFFSET,
	dropdown = CONTROL_HEIGHT, dropdownWithLabel = CONTROL_HEIGHT + LABEL_OFFSET,
	searchbox = CONTROL_HEIGHT, colorswatch = 26,
	statusindicator = 18, listitem = 60,
}
local HEIGHTS = Layout.HEIGHTS

local SHEET_MARGIN = 6
local SHEET_TOGGLE_W, SHEET_TOGGLE_H = 36, 18

local function IsSheet(tab) return tab.cardStyle == 'datasheet' or BUILib.IsDatasheet() end

local function SheetMargin(tab, def, labelOrDef)
	local explicit = type(labelOrDef) == 'table' and labelOrDef.topMargin ~= nil
	if IsSheet(tab) and not explicit then def.topMargin = SHEET_MARGIN end
	return def
end

function Layout.Toggle(tab, labelOrDef, checked, callback, description, indent)
	local def = Layout.ParseControlParams(labelOrDef, tab, {
		value = checked, callback = callback, desc = description,
		indent = indent or 0, enabled = true, topMargin = COMPACT_MARGIN,
	})
	local toggle, height
	if IsSheet(tab) then
		SheetMargin(tab, def, labelOrDef)
		toggle = Controls.SwitchToggle(tab.child, def.label, def.value, def.callback, def.indent, def.enabled ~= false, def.tooltip, SHEET_TOGGLE_W, SHEET_TOGGLE_H)
		height = SHEET_TOGGLE_H
	else
		toggle = Controls.Toggle(tab.child, def.label, def.value, def.callback, def.indent, def.enabled ~= false, def.tooltip, def.width, def.desc)
		height = HEIGHTS.toggle
	end
	PositionInTab(tab, toggle, height, def.topMargin)
	return toggle
end

function Layout.Dropdown(tab, labelOrDef, items, selected, callback, topMargin)
	local def = Layout.ParseControlParams(labelOrDef, tab, {
		items = items or {}, selected = selected or 1, callback = callback, topMargin = topMargin,
	})
	def.selected = def.value or def.selected
	if topMargin == nil then SheetMargin(tab, def, labelOrDef) end
	local dropdown = Controls.Dropdown(tab.child, def.label, def.items, def.selected, def.callback, def.tooltip, def.width)
	local height = def.label and HEIGHTS.dropdownWithLabel or HEIGHTS.dropdown
	PositionInTab(tab, dropdown, height, def.topMargin)
	return dropdown
end

function Layout.ColorSwatch(tab, labelOrDef, red, green, blue, alpha, callback, topMargin)
	local def = Layout.ParseControlParams(labelOrDef, tab, {
		r = red or 1, g = green or 1, b = blue or 1, a = alpha or 1,
		callback = callback, topMargin = topMargin, width = 150,
	})
	local swatch = Controls.ColorSwatch(tab.child, {
		r = def.r, g = def.g, b = def.b, a = def.a,
		callback = def.callback, label = def.label, tooltip = def.tooltip, width = def.width,
	})
	local height = HEIGHTS.colorswatch
	if IsSheet(tab) then
		if topMargin == nil then SheetMargin(tab, def, labelOrDef) end
		height = 18
	end
	PositionInTab(tab, swatch, height, def.topMargin)
	return swatch
end

function Layout.Text(tab, def)
	def = Layout.ParseControlParams(def, tab, {size = 12, color = Theme.text.primary})
	local text = Controls.Text(tab.child, def.text, def.size, def.color)
	PositionInTab(tab, text, def.size, def.topMargin)
	return text
end

function Layout.InfoBox(tab, textOrDef, infoType, topMargin)
	local def = Layout.ParseControlParams(textOrDef, tab, {
		infoType = infoType or "info", topMargin = topMargin,
	})
	def.text = def.text or (type(textOrDef) ~= "table" and textOrDef) or nil
	local control = Controls.InfoBox(tab.child, def.text, def.infoType, def.width)
	local height = control.layoutHeight or control:GetHeight() or 40
	PositionInTab(tab, control, height, def.topMargin)
	return control
end

function Layout.ItemList(tab, def)
	def = Layout.ParseControlParams(def, tab, {height = 100})
	local config = {
		showCheckbox = def.showCheckbox,
		onCheckboxChange = def.onCheckboxChange,
		onIconClick = def.onIconClick,
		onRowRightClick = def.onRowRightClick,
		noDragPicker = def.noDragPicker,
		onBindRow = def.onBindRow,
	}
	local control = Controls.ItemList(tab.child, def.hint, def.width, def.height, def.onAdd, def.onRemove, def.searchFunc, def.onSearchSelect, def.orderable, def.onReorder, nil, config)
	if def.items then
		for _, item in ipairs(def.items) do
			if type(item) == "string" then control:AddItem(nil, item, nil)
			elseif type(item) == "table" then control:AddItem(item.icon, item.name, item.id, item.removable, item.enabled) end
		end
	end
	local height = 44 + def.height
	PositionInTab(tab, control, height, def.topMargin)
	return control
end

function Layout.Preview(tab, def)
	def = Layout.ParseControlParams(def, tab, {height = 150})
	local control = Controls.Preview(tab.child, def.title, def.width, def.height, def.bgColor)
	PositionInTab(tab, control, def.height, def.topMargin)
	return control
end

function Layout.SettingsCard(tab, titleOrDef)
	local def
	if type(titleOrDef) == "table" then
		def = Layout.ParseControlParams(titleOrDef, tab, {topMargin = Layout.DEFAULT_MARGIN})
	else
		def = {title = titleOrDef, width = tab.width or 500, topMargin = Layout.DEFAULT_MARGIN}
	end

	local container, content = Controls.SettingsCard(tab.child, def)
	content.width = content.width or (def.width - 28)
	content.contentWidth = content.width

	if content.cardStyle == 'datasheet' and tab.lastControl and tab.lastControl.__datasheet then def.topMargin = -1 end

	local anchorTo, yOffset = tab:GetAnchor(def.topMargin)
	if anchorTo then container:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, yOffset)
	else container:SetPoint("TOPLEFT", Layout.DEFAULT_PADDING, yOffset - def.topMargin) end

	tab:SetLast(container, 0)
	tab:AddY(def.topMargin + (container.layoutHeight or 60))

	content.container = container
	content.parentTab = tab

	tab.__deferredRefresh = tab.__deferredRefresh or function()
		if tab.Refresh and not tab._isRefreshing then tab:Refresh() end
	end
	local originalRefresh = content.Refresh
	function content:Refresh()
		if originalRefresh then originalRefresh(self) end
		if tab.Refresh and not tab._isRefreshing then BUILib.Defer(tab.__deferredRefresh) end
	end
	content.__deferredSelfRefresh = function() content:Refresh() end
	BUILib.Defer(content.__deferredSelfRefresh)

	return content, container
end
