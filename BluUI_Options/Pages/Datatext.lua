local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Modals = BUILib.Controls, BUILib.Layout, BUILib.Modals
local Datatext = BUI.Datatext
local Pixel = BUI.Pixel

local PAGE_WIDTH = 960
local RAIL_WIDTH = 176
local PREVIEW_HEIGHT = 110
local SAMPLE_HEIGHT = 56
local SAMPLE_LIMIT = 710
local PANEL_SAMPLE = 24
local PANEL_SAMPLE_MAX = 120
local CAPTION_GAP = 10
local MENU_WIDTH = 150
local ADD_MENU_WIDTH = 170
local ERASE_SIZE = Layout.ERASE_SIZE
local TOOL_GAP = 12
local LIST_ROOM = ERASE_SIZE
local COG_ROOM = 22 + TOOL_GAP
local TOGGLE_ROOM = 22 + TOOL_GAP

local CENTERED = { TOP = true, CENTER = true, BOTTOM = true }
local CENTER_POINT = { TOPLEFT = 'TOP', TOPRIGHT = 'TOP', LEFT = 'CENTER', RIGHT = 'CENTER', BOTTOMLEFT = 'BOTTOM', BOTTOMRIGHT = 'BOTTOM' }

local ORIENTATIONS = {
	{ value = 'HORIZONTAL', text = 'Horizontal' },
	{ value = 'VERTICAL', text = 'Vertical' },
}

local ALIGNMENTS = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'SPREAD', text = 'Spread evenly' },
}

local selected
local items = {}
local preview
local fonts

local Kit = BUI.OptionsKit
local Window, Repaint, RebuildPage, Option, Swatch = Kit.Window, Kit.Repaint, Kit.RebuildPage, Kit.Option, Kit.TableColor

local function Bars()
	return Datatext.GetBars()
end

local function Current()
	local list = Bars()
	if not (selected and list[selected]) then selected = list[1] and 1 or nil end
	return selected and list[selected]
end

local function IndexOf(list, value)
	for position, candidate in ipairs(list) do
		if candidate == value then return position end
	end
end

local function RefreshPreview()
	if preview then preview:Update() end
end

local function Apply()
	Datatext.Apply()
	RefreshPreview()
end

local function Create(kind)
	selected = Datatext.AddBar(kind)
	RebuildPage()
end

local function ConfirmDelete(index)
	local config = Bars()[index]
	Modals.Confirm({
		parent = Window().frame,
		title = 'Delete ' .. config.name,
		message = 'Delete "' .. config.name .. '"? This cannot be undone.',
		confirmText = 'Delete', cancelText = 'Cancel',
		onConfirm = function()
			Datatext.DeleteBar(index)
			selected = nil
			RebuildPage()
		end,
	})
end

local function BackgroundSwatch(config)
	return {
		kind = 'swatch', label = 'Background color', tooltip = 'Background color', opacity = true,
		get = function()
			local color = config.bgColor
			return color.r, color.g, color.b, config.bgAlpha
		end,
		set = function(red, green, blue, alpha)
			config.bgColor = { r = red, g = green, b = blue }
			config.bgAlpha = alpha
		end,
		default = function()
			local shipped = BUI.FactoryOf(config)
			local color = shipped and shipped.bgColor
			if color then return color.r, color.g, color.b, shipped.bgAlpha end
		end,
	}
end

local function PositionTool(config)
	local options = {
		{ label = 'Anchor', entries = BUI.C.ANCHOR_POINT_OPTIONS_SHORT, get = function() return config.point end, set = function(value)
			config.point, config.relPoint = value, value
			config.alignMinimap = false
		end },
		Kit.Pixels(Option(config, 'Horizontal offset', 'x', { min = -1500, max = 1500, step = 1 })),
		Kit.Pixels(Option(config, 'Vertical offset', 'y', { min = -1500, max = 1500, step = 1 })),
		{ label = 'Center horizontally', get = function() return CENTERED[config.point] == true and config.x == 0 end, set = function(value)
			if not value then return end
			config.point = CENTER_POINT[config.point] or config.point
			config.relPoint = config.point
			config.x = 0
			Repaint()
		end },
		Option(config, 'Align below the minimap', 'alignMinimap'),
		Option(config, 'Strata', 'strata', { entries = BUI.C.STRATA_OPTIONS }),
		Option(config, 'Frame level', 'frameLevel', { min = 0, max = 100, step = 1 }),
	}
	if Datatext.IsPanel(config) then table.insert(options, 6, Option(config, 'Mirror the chat window', 'mirrorChat')) end
	return { icon = 'location', tooltip = 'Position and layering', title = 'Position', options = options }
end

local function NameOption(config)
	return { label = 'Name', kind = 'input', placeholder = 'Name', get = function() return config.name end, set = function(name)
		if name == '' then return end
		config.name = name
		RebuildPage()
	end }
end

local function TextBarTools(config, fontItems, nameOption)
	local textOptions = {
		Option(config, 'Font', 'font', { entries = fontItems, width = MENU_WIDTH, separator = nameOption ~= nil }),
		Swatch(config, 'Value color', 'colorValue', true),
		Option(config, 'Font size', 'fontSize', { min = 8, max = 24, step = 1 }),
		Option(config, 'Spacing', 'spacing', { min = 0, max = 160, step = 1 }),
		Option(config, 'Orientation', 'orientation', { entries = ORIENTATIONS, separator = true }),
		Option(config, 'Align', 'align', { entries = ALIGNMENTS }),
	}
	if nameOption then table.insert(textOptions, 1, nameOption) end
	return {
		BackgroundSwatch(config),
		{ icon = 'text', tooltip = nameOption and 'Name, font, size and flow' or 'Font, size and flow', title = 'Text', options = textOptions },
		{ tooltip = 'Size, border and behavior', title = 'Bar', options = {
			Option(config, 'Width', 'width', { min = 0, max = 1200, step = 1 }),
			Option(config, 'Height', 'height', { min = 0, max = 600, step = 1 }),
			Option(config, 'Border', 'border', { separator = true }),
			Swatch(config, 'Border color', 'borderColor', true),
			Option(config, 'Only on mouseover', 'mouseover', { separator = true }),
			Option(config, 'Hide tooltips in combat', 'hideHoversInCombat'),
			Option(config, 'Roster tooltips', 'rosterTooltips'),
		} },
	}
end

BUI.DatatextBarTools = TextBarTools

local function PanelTools(config)
	return {
		BackgroundSwatch(config),
		{ icon = 'text', tooltip = 'Name, title text, color and placement', title = 'Title', options = {
			NameOption(config),
			Option(config, 'Title', 'title', { kind = 'input', placeholder = 'No title' }),
			Swatch(config, 'Title color', 'titleColor', false),
			Option(config, 'Anchor', 'titleAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS_SHORT }),
			Option(config, 'Size', 'titleSize', { min = 8, max = 32, step = 1 }),
			Kit.Pixels(Option(config, 'Horizontal offset', 'titleX', { min = -300, max = 300, step = 1 })),
			Kit.Pixels(Option(config, 'Vertical offset', 'titleY', { min = -300, max = 300, step = 1 })),
		} },
		{ tooltip = 'Size and backdrop', title = 'Panel', options = {
			Option(config, 'Width', 'width', { min = 0, max = 1200, step = 1 }),
			Option(config, 'Height', 'height', { min = 0, max = 600, step = 1 }),
			Option(config, 'Border', 'border', { separator = true }),
			Swatch(config, 'Border color', 'borderColor', true),
			Option(config, 'Only on mouseover', 'mouseover', { separator = true }),
		} },
	}
end

local function BarSample(kit, cell, config)
	local edge = cell:CreateTexture(nil, 'BACKGROUND', nil, 0)
	local fill = cell:CreateTexture(nil, 'BACKGROUND', nil, 1)
	local parts = {}
	local sizer = cell:CreateFontString(nil, 'ARTWORK')
	sizer:SetAlpha(0)
	sizer:SetPoint('LEFT')
	local note = kit.Text(cell, 'No datatexts on this bar yet', 12, 'faint')
	note:SetPoint('LEFT')
	return function()
		local texts = Datatext.BuildTexts(config, 'Sample')
		local count = #texts
		for partIndex = count + 1, #parts do parts[partIndex]:Hide() end
		fill:SetShown(count > 0)
		edge:SetShown(count > 0 and config.border)
		note:SetShown(count == 0)
		if count == 0 then return math.ceil(note:GetStringWidth()) end
		local fontPath = BUI.GetModuleFont(config)
		Pixel.ApplyFont(sizer, config.fontSize, fontPath, '')
		local widths = {}
		for partIndex, text in ipairs(texts) do
			sizer:SetText(text)
			widths[partIndex] = math.ceil(sizer:GetStringWidth())
		end
		local cells, barWidth = Datatext.LayoutRow(widths, {
			spacing = Pixel.Scale(config.spacing),
			inset = Pixel.Scale(Datatext.LAYOUT.rowInset),
			align = config.align,
			width = config.width > 0 and math.min(Pixel.Scale(config.width), SAMPLE_LIMIT) or nil,
		})
		local barHeight = Pixel.Scale(config.fontSize + Datatext.LAYOUT.lineExtra)
		for partIndex = 1, count do
			local part = parts[partIndex]
			if not part then
				part = cell:CreateFontString(nil, 'OVERLAY')
				part:SetWordWrap(false)
				part:SetJustifyH('LEFT')
				parts[partIndex] = part
			end
			Pixel.ApplyFont(part, config.fontSize, fontPath, '')
			part:SetText(texts[partIndex])
			part:ClearAllPoints()
			part:SetPoint('LEFT', cell, 'LEFT', math.floor(cells[partIndex].left + 1.5), 0)
			part:SetSize(widths[partIndex] + 1, barHeight)
			part:Show()
		end
		fill:ClearAllPoints()
		fill:SetPoint('LEFT', 1, 0)
		fill:SetSize(math.ceil(barWidth), barHeight)
		fill:SetColorTexture(config.bgColor.r, config.bgColor.g, config.bgColor.b, config.bgAlpha)
		edge:ClearAllPoints()
		edge:SetPoint('CENTER', fill)
		edge:SetSize(math.ceil(barWidth) + 2, barHeight + 2)
		edge:SetColorTexture(config.borderColor.r, config.borderColor.g, config.borderColor.b, config.borderColor.a)
		return math.ceil(barWidth) + 2
	end
end

local function PanelSample(kit, cell, config)
	local edge = cell:CreateTexture(nil, 'BACKGROUND', nil, 0)
	local fill = cell:CreateTexture(nil, 'BACKGROUND', nil, 1)
	local caption = kit.Text(cell, '', 12, 'muted')
	caption:SetPoint('LEFT', fill, 'RIGHT', CAPTION_GAP, 0)
	caption:SetWordWrap(false)
	return function()
		local width = config.width > 0 and config.width or 200
		local height = config.height > 0 and config.height or 100
		local sampleWidth = math.max(PANEL_SAMPLE, math.min(PANEL_SAMPLE_MAX, math.floor(width * PANEL_SAMPLE / height + 0.5)))
		fill:ClearAllPoints()
		fill:SetPoint('LEFT', 1, 0)
		fill:SetSize(sampleWidth, PANEL_SAMPLE)
		fill:SetColorTexture(config.bgColor.r, config.bgColor.g, config.bgColor.b, math.max(config.bgAlpha, 0.15))
		edge:ClearAllPoints()
		edge:SetPoint('CENTER', fill)
		edge:SetSize(sampleWidth + 2, PANEL_SAMPLE + 2)
		edge:SetColorTexture(config.borderColor.r, config.borderColor.g, config.borderColor.b, config.borderColor.a)
		edge:SetShown(config.border)
		caption:SetText(width .. ' x ' .. height .. (config.title ~= '' and ('   ' .. config.title) or ''))
		return sampleWidth + 2 + CAPTION_GAP + math.ceil(caption:GetStringWidth())
	end
end

local function BuildPreview(band, kit)
	local samples = {}
	local note = kit.Text(band, '', 12, 'muted')
	note:SetPoint('CENTER')
	function band:Update()
		for _, sample in pairs(samples) do sample.cell:Hide() end
		local config = Current()
		note:SetShown(not config)
		if not config then
			note:SetText('Nothing here yet, add a bar or a panel from the rail')
			return
		end
		local sample = samples[config]
		if not sample then
			local cell = CreateFrame('Frame', nil, self)
			cell:SetPoint('CENTER')
			cell:SetSize(1, SAMPLE_HEIGHT)
			cell:SetClipsChildren(true)
			sample = { cell = cell, Update = Datatext.IsPanel(config) and PanelSample(kit, cell, config) or BarSample(kit, cell, config) }
			samples[config] = sample
		end
		sample.cell:Show()
		sample.cell:SetWidth(math.max(1, math.min(SAMPLE_LIMIT, sample.Update())))
	end
	band:HookScript('OnShow', function(self) self:Update() end)
	return band
end

local function DatatextOptions(entry, config)
	local options = {}
	for index, option in ipairs(entry.options) do
		local settings = option.shared and BUI.GetDB() or config
		options[index] = Option(settings, option.label, option.key, { entries = option.entries })
	end
	return { tooltip = entry.name .. ' settings', title = entry.name, options = options }
end

local function LabelToggle(entry, config, after)
	return { icon = 'eye', tooltip = 'Show "' .. entry.label .. '" before the value', get = function() return not config[entry.hideLabel] end, set = function(value)
		config[entry.hideLabel] = not value or nil
		after()
	end }
end

local function OrderChanged(config)
	if not config.order then return false end
	local current, standard = Datatext.ResolveOrder(config), Datatext.ResolveOrder({})
	for index = 1, #standard do
		if current[index] ~= standard[index] then return true end
	end
	return false
end

local function OpenAddMenu(anchor, entries, onPick)
	local menu = {}
	for _, entry in ipairs(entries) do
		menu[#menu + 1] = { text = entry.name, callback = function() onPick(entry) end }
	end
	-- lines up with the right side, it would hang off the page otherwise
	Controls.ContextMenu(menu, { anchor = anchor, width = ADD_MENU_WIDTH, point = 'TOPRIGHT', relPt = 'BOTTOMRIGHT', offsetY = -4, window = Window() })
end

local function DatatextsBoard(ui, parent, width, config, page, after)
	local order = Datatext.ResolveOrder(config)
	local active, off = {}, {}
	for _, id in ipairs(order) do
		local entry = Datatext.Get(id)
		if config[entry.show] then active[#active + 1] = id else off[#off + 1] = entry end
	end
	local function Add(entry)
		config[entry.show] = true
		table.remove(order, IndexOf(order, entry.id))
		order[#order + 1] = entry.id
		config.order = order
		after()
		page:RebuildCurrent()
	end
	local addButton
	local buttons = #off > 0 and { { text = 'Add', style = 'control', icon = 'plus', onClick = function() OpenAddMenu(addButton, off, Add) end } } or nil
	local board = ui.Board(parent, width, {
		stacked = true,
		compact = true,
		title = 'Datatexts',
		buttons = buttons,
	})
	addButton = board.buttons[1]
	local orderLink = BUI.ResetLink(ui, board.frame, 'Default order', function()
		config.order = nil
		after()
		page:RebuildCurrent()
	end, function() return OrderChanged(config) end)
	if addButton then
		orderLink:SetPoint('RIGHT', addButton, 'LEFT', -TOOL_GAP, 0)
	else
		orderLink:SetPoint('TOPRIGHT', board.frame, 'TOPRIGHT', 0, -ui.STACK_TITLE_TOP)
	end
	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(active, index, delta, count)
		local slot = 0
		for position, id in ipairs(order) do
			if config[Datatext.Get(id).show] then
				slot = slot + 1
				order[position] = active[slot]
			end
		end
		config.order = order
		page:Resize()
	end, function()
		after()
		Repaint()
	end)
	for _, id in ipairs(active) do
		local entry = Datatext.Get(id)
		local row = board:AddDragRow(entry.name, LIST_ROOM + TOGGLE_ROOM + (entry.options and COG_ROOM or 0))
		ui.IconButton(row, 'x', 'Take ' .. entry.name .. ' off the bar', function()
			config[entry.show] = false
			after()
			page:RebuildCurrent()
		end, 'danger', ERASE_SIZE):SetPoint('RIGHT', -ui.ROW_INSET, 0)
		local right = -(ui.ROW_INSET + LIST_ROOM + TOOL_GAP)
		ui.Tool(row, LabelToggle(entry, config, after)):SetPoint('RIGHT', right, 0)
		if entry.options then
			ui.Tool(row, DatatextOptions(entry, config), after):SetPoint('RIGHT', right - TOGGLE_ROOM, 0)
		end
	end
	if #active == 0 then
		board:AddRow('Nothing on this bar yet', 'Click Add to put one on it')
	end
	return board
end

BUI.DatatextsBoard = DatatextsBoard

local function SettingsBoard(ui, parent, width, config, index)
	if not BUI.FactoryOf(config) then BUI.SetFactory(config, Datatext.NewBarDefaults(config.kind)) end
	local board = BUI.ResetLinkBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = config.name }), 'Reset all')
	local function Row(name, about, half, ...)
		board:AddTools(name, about, { half = half, ... }, Apply)
	end

	local left, right = board:AddHalves()
	Row('Show it', nil, left, { get = function() return config.enabled == true end, set = function(value) config.enabled = value end })
	Row('Position', 'Anchor, offsets and layering. The eye up top lets you drag it', right, PositionTool(config))

	left, right = board:AddHalves()
	if Datatext.IsPanel(config) then
		local background, title, size = unpack(PanelTools(config))
		Row('Title', 'Name, title text, color and placement', left, title)
		Row('Background', nil, right, background)
		left, right = board:AddHalves()
		Row('Size and border', 'And whether it only shows on mouseover', left, size)
	else
		local background, text, size = unpack(TextBarTools(config, fonts, NameOption(config)))
		Row('Text', 'Name, font, value color, size, spacing and direction', left, text)
		Row('Background', nil, right, background)
		left, right = board:AddHalves()
		Row('Size and border', 'And what the mouse does', left, size)
	end
	Row('Delete ' .. config.name, nil, right, { icon = 'x', size = ERASE_SIZE, hover = 'danger', tooltip = 'Delete ' .. config.name, onClick = function() ConfirmDelete(index) end })
	return board
end

local function Panes(ui, _, parent, width, item, page)
	if item.id == 'newbar' or item.id == 'newpanel' then
		Create(item.id == 'newpanel' and 'PANEL' or 'TEXT')
		return {}
	end
	local config = Bars()[item.index]
	if item.kind == 'PANEL' then return { SettingsBoard(ui, parent, width, config, item.index) } end
	return { SettingsBoard(ui, parent, width, config, item.index), DatatextsBoard(ui, parent, width, config, page, Apply) }
end

local function RailGroups()
	items = {}
	local bars, panels = {}, {}
	for index, config in ipairs(Bars()) do
		local kind = Datatext.IsPanel(config) and 'PANEL' or 'TEXT'
		local item = { id = (kind == 'PANEL' and 'panel' or 'bar') .. index, label = config.name, icon = kind == 'PANEL' and 'panel' or 'textbar', kind = kind, index = index }
		items[item.id] = item
		local list = kind == 'PANEL' and panels or bars
		list[#list + 1] = item
	end
	bars[#bars + 1] = { id = 'newbar', label = 'New bar', icon = 'plus' }
	panels[#panels + 1] = { id = 'newpanel', label = 'New panel', icon = 'plus' }
	return {
		{ title = 'Bars', items = bars },
		{ title = 'Panels', items = panels },
	}
end

local function ActiveID()
	local current = Current()
	if not current then return 'newbar' end
	return (Datatext.IsPanel(current) and 'panel' or 'bar') .. selected
end

local function Activate(id)
	local item = items[id]
	if item then selected = item.index end
end

BUI.PageEngine.RegisterPage('datatext', {
	title = 'Datatext',
	buttonText = 'Datatext',
	icon = 'textbar',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		Current()
		local rail
		rail = Layout.RailPage(page:GetTab(1), { window = Window() }, {
			plain = true,
			title = 'Datatext',
			placeholder = 'Search datatext settings...',
			disabled = function() return not Datatext.ModuleEnabled() end,
			tools = {
				{ icon = 'eye', tooltip = 'Unlock the selected bar or panel to drag it, right-click it to lock', get = function()
					local current = Current()
					return current and not current.lock or false
				end, set = function(value)
					local current = Current()
					if not current then return end
					current.lock = not value
					Datatext.Apply()
				end },
				{ icon = 'enable', get = Datatext.ModuleEnabled, set = function(value)
					BUI.GetDB().datatextEnabled = value
					Apply()
				end },
			},
			preview = { title = 'Live preview', height = PREVIEW_HEIGHT, build = function(card, kit) preview = BuildPreview(card, kit) end },
			rail = { groups = RailGroups(), selected = ActiveID(), width = RAIL_WIDTH, tall = true },
			build = Panes,
		})
		local Select = rail.Select
		function rail:Select(id)
			Activate(id)
			Select(self, id)
			Repaint()
			RefreshPreview()
		end
		RefreshPreview()
		BUI.OnModuleChange('datatext', Repaint)
		page:AutoRefresh()
	end,
})
