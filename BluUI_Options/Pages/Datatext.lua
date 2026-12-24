local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Datatext = BUI.Datatext
local Pixel = BUI.Pixel
local Kit = BUI.OptionsKit
local Option, Color = Kit.Option, Kit.TableColor

local SAMPLE = { height = 56, maxWidth = 710 }
local PANEL_SAMPLE = { height = 24, maxWidth = 120, gap = 10 }
local ICON = { erase = Layout.ERASE_SIZE, tool = 22, gap = 12 }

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

local BAR_ROWS = {
	text = { 'Text', 'Name, font, value color, size, spacing and direction' },
	size = { 'Size and border', 'And what the mouse does' },
}
local PANEL_ROWS = {
	text = { 'Title', 'Name, title text, color and placement' },
	size = { 'Size and border', 'And whether it only shows on mouseover' },
}

local selected = 1
-- which rail line opens which bar
local indexByID
local preview
local fonts

local function Current()
	local bars = Datatext.GetBars()
	if not bars[selected] then selected = 1 end
	return bars[selected]
end

local function Apply()
	Datatext.Apply()
	preview:Update()
end

local function ConfirmDelete(config, index)
	BUILib.Modals.Confirm({
		parent = Kit.Window().frame,
		title = 'Delete ' .. config.name,
		message = 'Delete "' .. config.name .. '"? This cannot be undone.',
		confirmText = 'Delete', cancelText = 'Cancel',
		onConfirm = function()
			Datatext.DeleteBar(index)
			selected = 1
			Kit.RebuildPage()
		end,
	})
end

-- how see-through it is gets saved next to the color, not in it
local function BackgroundColor(config)
	local function Channels(settings)
		local color = settings.bgColor
		if color then return color.r, color.g, color.b, settings.bgAlpha end
	end

	return {
		kind = 'swatch', label = 'Background color', tooltip = 'Background color', opacity = true,
		get = function() return Channels(config) end,
		set = function(red, green, blue, alpha)
			config.bgColor = { r = red, g = green, b = blue }
			config.bgAlpha = alpha
		end,
		default = function() return Channels(BUI.FactoryOf(config) or {}) end,
	}
end

local function PositionTool(config)
	local anchor = {
		label = 'Anchor', entries = BUI.C.ANCHOR_POINT_OPTIONS_SHORT,
		get = function() return config.point end,
		set = function(value)
			config.point, config.relPoint = value, value
			config.alignMinimap = false
		end,
	}
	local center = {
		label = 'Center horizontally',
		get = function() return CENTERED[config.point] == true and config.x == 0 end,
		set = function(value)
			if not value then return end
			config.point = CENTER_POINT[config.point] or config.point
			config.relPoint = config.point
			config.x = 0
		end,
	}
	local options = {
		anchor,
		Kit.Pixels(Option(config, 'Horizontal', 'x', { min = -1500, max = 1500, step = 1 })),
		Kit.Pixels(Option(config, 'Vertical', 'y', { min = -1500, max = 1500, step = 1 })),
		center,
		Option(config, 'Align below the minimap', 'alignMinimap'),
	}
	if Datatext.IsPanel(config) then table.insert(options, Option(config, 'Mirror the chat window', 'mirrorChat')) end
	table.insert(options, Option(config, 'Strata', 'strata', { entries = BUI.C.STRATA_OPTIONS }))
	table.insert(options, Option(config, 'Frame level', 'frameLevel', { min = 0, max = 100, step = 1 }))
	return Kit.Position(options)
end

local function NameOption(config)
	return {
		label = 'Name', kind = 'input', placeholder = 'Name',
		get = function() return config.name end,
		set = function(name)
			if name == '' then return end
			config.name = name
			Kit.RebuildPage()
		end,
	}
end

-- the minimap page has these too, its bar has no name to change
function BUI.DatatextBarTools(config, fontEntries, nameOption)
	local textOptions = {
		Option(config, 'Font', 'font', { entries = fontEntries, width = 150, separator = nameOption ~= nil }),
		Color(config, 'Value color', 'colorValue', true),
		Option(config, 'Font size', 'fontSize', { min = 8, max = 24, step = 1 }),
		Option(config, 'Spacing', 'spacing', { min = 0, max = 160, step = 1 }),
		Option(config, 'Orientation', 'orientation', { entries = ORIENTATIONS, separator = true }),
		Option(config, 'Align', 'align', { entries = ALIGNMENTS }),
	}
	if nameOption then table.insert(textOptions, 1, nameOption) end
	return {
		BackgroundColor(config),
		{ icon = 'text', title = 'Text', options = textOptions },
		{ title = 'Bar', options = {
			Option(config, 'Width', 'width', { min = 0, max = 1200, step = 1 }),
			Option(config, 'Height', 'height', { min = 0, max = 600, step = 1 }),
			Option(config, 'Border', 'border', { separator = true }),
			Color(config, 'Border color', 'borderColor', true),
			Option(config, 'Only on mouseover', 'mouseover', { separator = true }),
			Option(config, 'Hide tooltips in combat', 'hideHoversInCombat'),
			Option(config, 'Roster tooltips', 'rosterTooltips'),
		} },
	}
end

local function PanelTools(config)
	return {
		BackgroundColor(config),
		{ icon = 'text', title = 'Title', options = {
			NameOption(config),
			Option(config, 'Title', 'title', { kind = 'input', placeholder = 'No title' }),
			Color(config, 'Title color', 'titleColor', false),
			Option(config, 'Anchor', 'titleAnchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS_SHORT }),
			Option(config, 'Size', 'titleSize', { min = 8, max = 32, step = 1 }),
			Kit.Pixels(Option(config, 'Horizontal offset', 'titleX', { min = -300, max = 300, step = 1 })),
			Kit.Pixels(Option(config, 'Vertical offset', 'titleY', { min = -300, max = 300, step = 1 })),
		} },
		{ title = 'Panel', options = {
			Option(config, 'Width', 'width', { min = 0, max = 1200, step = 1 }),
			Option(config, 'Height', 'height', { min = 0, max = 600, step = 1 }),
			Option(config, 'Border', 'border', { separator = true }),
			Color(config, 'Border color', 'borderColor', true),
			Option(config, 'Only on mouseover', 'mouseover', { separator = true }),
		} },
	}
end

-- the colored box in the preview, the border is a bigger one behind it
local function SampleBox(cell)
	local edge = cell:CreateTexture(nil, 'BACKGROUND', nil, 0)
	local fill = cell:CreateTexture(nil, 'BACKGROUND', nil, 1)
	fill:SetPoint('LEFT', 1, 0)
	edge:SetPoint('CENTER', fill)
	return fill, edge
end

local function PaintBox(fill, edge, config, width, height, alpha)
	local background, border = config.bgColor, config.borderColor
	fill:SetSize(width, height)
	fill:SetColorTexture(background.r, background.g, background.b, alpha)
	edge:SetSize(width + 2, height + 2)
	edge:SetColorTexture(border.r, border.g, border.b, border.a)
end

local function SampleText(cell)
	local text = cell:CreateFontString(nil, 'OVERLAY')
	text:SetWordWrap(false)
	text:SetJustifyH('LEFT')
	return text
end

-- both samples hand back a paint function, that one says how wide it got
local function BarSample(kit, cell, config)
	local fill, edge = SampleBox(cell)
	local ruler = cell:CreateFontString(nil, 'ARTWORK')
	ruler:SetAlpha(0)
	ruler:SetPoint('LEFT')
	local note = kit.Text(cell, 'No datatexts on this bar yet', 12, 'faint')
	note:SetPoint('LEFT')
	local parts = {}

	local function Measure(texts, font)
		local widths = {}
		Pixel.ApplyFont(ruler, config.fontSize, font, '')
		for index, text in ipairs(texts) do
			ruler:SetText(text)
			widths[index] = math.ceil(ruler:GetStringWidth())
		end
		return widths
	end

	return function()
		local texts = Datatext.BuildTexts(config, 'Sample')
		local isEmpty = #texts == 0
		for index = #texts + 1, #parts do parts[index]:Hide() end
		fill:SetShown(not isEmpty)
		edge:SetShown(not isEmpty and config.border)
		note:SetShown(isEmpty)
		if isEmpty then return math.ceil(note:GetStringWidth()) end

		local font = BUI.GetModuleFont(config)
		local widths = Measure(texts, font)
		local cells, barWidth = Datatext.LayoutRow(widths, {
			spacing = Pixel.Scale(config.spacing),
			inset = Pixel.Scale(Datatext.LAYOUT.rowInset),
			align = config.align,
			width = config.width > 0 and math.min(Pixel.Scale(config.width), SAMPLE.maxWidth) or nil,
		})
		local height = Pixel.Scale(config.fontSize + Datatext.LAYOUT.lineExtra)
		for index, text in ipairs(texts) do
			local part = parts[index] or SampleText(cell)
			parts[index] = part
			Pixel.ApplyFont(part, config.fontSize, font, '')
			part:SetText(text)
			part:SetPoint('LEFT', cell, 'LEFT', math.floor(cells[index].left + 1.5), 0)
			part:SetSize(widths[index] + 1, height)
			part:Show()
		end
		PaintBox(fill, edge, config, math.ceil(barWidth), height, config.bgAlpha)
		return math.ceil(barWidth) + 2
	end
end

local function PanelSample(kit, cell, config)
	local fill, edge = SampleBox(cell)
	local caption = kit.Text(cell, '', 12, 'muted')
	caption:SetPoint('LEFT', fill, 'RIGHT', PANEL_SAMPLE.gap, 0)
	caption:SetWordWrap(false)

	return function()
		-- 0 means nobody picked a size yet
		local width = config.width > 0 and config.width or 200
		local height = config.height > 0 and config.height or 100
		local sampleWidth = math.clamp(math.round(width * PANEL_SAMPLE.height / height), PANEL_SAMPLE.height, PANEL_SAMPLE.maxWidth)
		PaintBox(fill, edge, config, sampleWidth, PANEL_SAMPLE.height, math.max(config.bgAlpha, 0.15))
		edge:SetShown(config.border)
		caption:SetText(width .. ' x ' .. height .. (config.title ~= '' and '   ' .. config.title or ''))
		return sampleWidth + 2 + PANEL_SAMPLE.gap + math.ceil(caption:GetStringWidth())
	end
end

local function BuildPreview(card, kit)
	preview = card
	local samples = {}
	local note = kit.Text(card, 'Nothing here yet, add a bar or a panel from the rail', 12, 'muted')
	note:SetPoint('CENTER')

	local function NewSample(config)
		local cell = CreateFrame('Frame', nil, card)
		cell:SetPoint('CENTER')
		cell:SetSize(1, SAMPLE.height)
		cell:SetClipsChildren(true)
		local Sample = Datatext.IsPanel(config) and PanelSample or BarSample
		return { cell = cell, Paint = Sample(kit, cell, config) }
	end

	function card:Update()
		for _, sample in pairs(samples) do sample.cell:Hide() end
		local config = Current()
		note:SetShown(not config)
		if not config then return end

		local sample = samples[config] or NewSample(config)
		samples[config] = sample
		sample.cell:Show()
		sample.cell:SetWidth(math.clamp(sample.Paint(), 1, SAMPLE.maxWidth))
	end
	card:HookScript('OnShow', card.Update)
end

local function EntryOptions(entry, config)
	local options = {}
	for index, option in ipairs(entry.options) do
		local settings = option.shared and BUI.GetDB() or config
		options[index] = Option(settings, option.label, option.key, { entries = option.entries })
	end
	return { title = entry.name, options = options }
end

local function LabelEye(entry, config, after)
	return {
		icon = 'eye', tooltip = 'Show "' .. entry.label .. '" before the value',
		get = function() return not config[entry.hideLabel] end,
		set = function(value)
			config[entry.hideLabel] = not value or nil
			after()
		end,
	}
end

local function IsReordered(config)
	return config.order ~= nil and not tCompare(Datatext.ResolveOrder(config), Datatext.ResolveOrder({}))
end

local function OpenAddMenu(anchor, entries, onPick)
	local menu = {}
	for index, entry in ipairs(entries) do
		menu[index] = { text = entry.name, callback = function() onPick(entry) end }
	end
	-- lines up with the right side, it would hang off the page otherwise
	BUILib.Controls.ContextMenu(menu, {
		anchor = anchor, width = 170, point = 'TOPRIGHT', relPt = 'BOTTOMRIGHT', offsetY = -4, window = Kit.Window(),
	})
end

local function AddDatatext(ui, board, config, entry, after, onRemove)
	local room = ICON.erase + ICON.gap + ICON.tool
	local cogRoom = entry.options and ICON.gap + ICON.tool or 0
	local row = board:AddDragRow(entry.name, room + cogRoom)
	local remove = ui.IconButton(row, 'x', 'Take ' .. entry.name .. ' off the bar', onRemove, 'danger', ICON.erase)
	remove:SetPoint('RIGHT', -ui.ROW_INSET, 0)

	local right = -(ui.ROW_INSET + ICON.erase + ICON.gap)
	ui.Tool(row, LabelEye(entry, config, after)):SetPoint('RIGHT', right, 0)
	if entry.options then ui.Tool(row, EntryOptions(entry, config), after):SetPoint('RIGHT', right - ICON.tool - ICON.gap, 0) end
end

-- after is what applies it, the minimap bar has its own
function BUI.DatatextsBoard(ui, parent, width, config, page, after)
	local order = Datatext.ResolveOrder(config)
	local onBar, offBar = {}, {}
	for _, id in ipairs(order) do
		local entry = Datatext.Get(id)
		if config[entry.show] then table.insert(onBar, id) else table.insert(offBar, entry) end
	end

	local function Rebuild()
		after()
		page:RebuildCurrent()
	end

	local function Add(entry)
		config[entry.show] = true
		tDeleteItem(order, entry.id)
		table.insert(order, entry.id)
		config.order = order
		Rebuild()
	end

	-- the ones that are off keep their place in the list
	local function Move(index, delta, count)
		Layout.ShiftBlock(onBar, index, delta, count)
		local slot = 0
		for position, id in ipairs(order) do
			if config[Datatext.Get(id).show] then
				slot = slot + 1
				order[position] = onBar[slot]
			end
		end
		config.order = order
		page:Resize()
	end

	local board
	local addButton = { text = 'Add', style = 'control', icon = 'plus', onClick = function() OpenAddMenu(board.buttons[1], offBar, Add) end }
	board = ui.Board(parent, width, {
		compact = true,
		title = 'Datatexts',
		buttons = #offBar > 0 and { addButton } or nil,
	})
	board:AddTitleLink(BUI.ResetLink(ui, board.frame, 'Default order', function()
		config.order = nil
		Rebuild()
	end, function() return IsReordered(config) end))
	board:DragList(Move, function()
		after()
		Kit.Repaint()
	end)

	for _, id in ipairs(onBar) do
		local entry = Datatext.Get(id)
		AddDatatext(ui, board, config, entry, after, function()
			config[entry.show] = false
			Rebuild()
		end)
	end
	if #onBar == 0 then board:AddRow('Nothing on this bar yet', 'Click Add to put one on it') end
	return board
end

local function SettingsBoard(ui, parent, width, config, index)
	if not BUI.FactoryOf(config) then BUI.SetFactory(config, Datatext.NewBarDefaults(config.kind)) end
	local board = BUI.ResetLinkBoard(ui, ui.Board(parent, width, { compact = true, title = config.name }), 'Reset all')
	local isPanel = Datatext.IsPanel(config)
	local rows = isPanel and PANEL_ROWS or BAR_ROWS
	local background, text, size = unpack(isPanel and PanelTools(config) or BUI.DatatextBarTools(config, fonts, NameOption(config)))
	local delete = {
		icon = 'x', size = ICON.erase, hover = 'danger', tooltip = 'Delete ' .. config.name,
		onClick = function() ConfirmDelete(config, index) end,
	}

	-- no default on this one, a reset shouldn't hide the bar
	local show = {
		get = function() return config.enabled == true end,
		set = function(value) config.enabled = value end,
	}

	local left, right = board:AddHalves()
	board:AddTools('Show it', nil, { half = left, show }, Apply)
	board:AddTools('Position', 'Anchor, offsets and layering. The eye up top lets you drag it', { half = right, PositionTool(config) }, Apply)

	left, right = board:AddHalves()
	board:AddTools(rows.text[1], rows.text[2], { half = left, text }, Apply)
	board:AddTools('Background', nil, { half = right, background }, Apply)

	left, right = board:AddHalves()
	board:AddTools(rows.size[1], rows.size[2], { half = left, size }, Apply)
	board:AddTools('Delete ' .. config.name, nil, { half = right, delete }, Apply)
	return board
end

local function Panes(ui, _, parent, width, item, page)
	if item.newKind then
		selected = Datatext.AddBar(item.newKind)
		Kit.RebuildPage()
		return {}
	end

	local config = Datatext.GetBars()[item.index]
	local boards = { SettingsBoard(ui, parent, width, config, item.index) }
	if not Datatext.IsPanel(config) then table.insert(boards, BUI.DatatextsBoard(ui, parent, width, config, page, Apply)) end
	return boards
end

local function LineID(config, index)
	return (Datatext.IsPanel(config) and 'panel' or 'bar') .. index
end

local function RailGroups()
	indexByID = {}
	local bars, panels = {}, {}
	for index, config in ipairs(Datatext.GetBars()) do
		local isPanel = Datatext.IsPanel(config)
		local item = { id = LineID(config, index), label = config.name, icon = isPanel and 'panel' or 'textbar', index = index }
		indexByID[item.id] = index
		table.insert(isPanel and panels or bars, item)
	end
	table.insert(bars, { id = 'newbar', label = 'New bar', icon = 'plus', newKind = 'TEXT' })
	table.insert(panels, { id = 'newpanel', label = 'New panel', icon = 'plus', newKind = 'PANEL' })
	return {
		{ title = 'Bars', items = bars },
		{ title = 'Panels', items = panels },
	}
end

local function PageTools()
	return {
		{
			icon = 'eye', tooltip = 'Unlock to drag it',
			get = function()
				local config = Current()
				return config ~= nil and not config.lock
			end,
			set = function(value)
				local config = Current()
				if not config then return end
				config.lock = not value
				Datatext.Apply()
			end,
		},
		{
			icon = 'enable', get = Datatext.ModuleEnabled,
			set = function(value)
				BUI.SetModuleEnabled('datatext', value)
				preview:Update()
			end,
		},
	}
end

BUI.PageEngine.RegisterPage('datatext', {
	title = 'Datatext',
	buttonText = 'Datatext',
	icon = 'textbar',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		local page = Layout.Page(pageFrame, 960)
		local config = Current()
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			plain = true,
			title = 'Datatext',
			placeholder = 'Search datatext settings...',
			disabled = function() return not Datatext.ModuleEnabled() end,
			tools = PageTools(),
			preview = { title = 'Live preview', height = 110, build = BuildPreview },
			rail = { groups = RailGroups(), selected = config and LineID(config, selected) or 'newbar', width = 176, tall = true },
			build = Panes,
		})

		-- the preview follows whichever bar you have open
		local Select = rail.Select
		function rail:Select(id)
			selected = indexByID[id] or selected
			Select(self, id)
			Kit.Repaint()
			preview:Update()
		end

		pageFrame._page = page
		preview:Update()
		BUI.OnModuleChange('datatext', Kit.Repaint)
		page:AutoRefresh()
	end,
})
