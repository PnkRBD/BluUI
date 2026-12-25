local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Datatext = BUI.Datatext
local Kit = BUI.OptionsKit
local Option, Toggle, Range, Color = Kit.Option, Kit.Toggle, Kit.Range, Kit.TableColor

local PAGE_WIDTH = 960
local RAIL_WIDTH = 176
local MENU_WIDTH = 150
local CHOICE_WIDTH = 160
local TEXT_WIDTH = 184
local ADD_MENU_WIDTH = 170
local OFFSET = 1500
local GAP = { icon = 12, label = 12, option = 24 }

local PREVIEW = { height = 170, inset = 18 }
local PREVIEW_ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\foundry_blur.tga' }

local DIRECTIONS = {
	{ value = false, text = 'Across' },
	{ value = true, text = 'Down' },
}
local ALIGNMENTS = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'SPREAD', text = 'Spread evenly' },
}

local selected = 1
-- which rail line opens which bar
local indexByID
local fonts
local UpdatePreview

local function Current()
	local bars = Datatext.GetBars()
	if not bars[selected] then selected = 1 end
	return bars[selected]
end

local function Apply()
	Datatext.Apply()
	UpdatePreview()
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

local function DirectionOption(config)
	local option = Kit.Setting(config, 'Direction', 'orientation', function(value) return value == 'VERTICAL' end, {
		kind = 'choice', width = CHOICE_WIDTH, choices = DIRECTIONS,
	})
	option.set = function(isDown) config.orientation = isDown and 'VERTICAL' or 'HORIZONTAL' end
	return option
end

-- goes from 0 to 1 in the profile
local function OpacityOption(config)
	local option = Kit.Setting(config, 'Opacity, %', 'bgAlpha', function(value) return math.round(value * 100) end, {
		min = 0, max = 100, step = 1, width = TEXT_WIDTH,
	})
	option.set = function(percent) config.bgAlpha = percent / 100 end
	return option
end

local function SizeRow(config)
	local tip = not Datatext.IsPanel(config) and 'Zero fits it to the text' or nil
	local extra = { tip = tip, disabled = function() return config.mirrorChat end }
	return { Range(config, 'Width', 'width', 0, 1200, extra), Range(config, 'Height', 'height', 0, 600, extra) }
end

local function BorderRow(config)
	local color = Color(config, 'Border color', 'borderColor', true)
	color.disabled = function() return not config.border end
	return { Toggle(config, 'Border', 'border'), color }
end

local function TextRows(config, fontEntries)
	return {
		{ Option(config, 'Font', 'font', { entries = fontEntries, width = MENU_WIDTH }), Range(config, 'Text size', 'fontSize', 8, 24) },
		{ Color(config, 'Value color', 'colorValue'), Range(config, 'Space between', 'spacing', 0, 160) },
		{ Option(config, 'Lined up', 'align', { entries = ALIGNMENTS, width = MENU_WIDTH, tip = 'Where the text sits when the bar is wider than it needs' }) },
	}
end

local function MouseRows(config)
	return {
		{ Toggle(config, 'Only on mouseover', 'mouseover'), Toggle(config, 'Hide tooltips in combat', 'hideHoversInCombat') },
		{ Toggle(config, 'Roster tooltips', 'rosterTooltips', { tip = 'More about someone when you point at them in the friends or guild list' }) },
	}
end

local function FlatOptions(rows)
	local options = {}
	for _, row in ipairs(rows) do tAppendAll(options, row) end
	return options
end

-- the minimap bar keeps these behind its icons, with the opacity in the color
function BUI.DatatextBarTools(config, fontEntries)
	local function Fill(settings)
		local color = settings.bgColor
		return color.r, color.g, color.b, settings.bgAlpha
	end

	local textRows, barRows = TextRows(config, fontEntries), { SizeRow(config), BorderRow(config) }
	table.insert(textRows, { DirectionOption(config) })
	tAppendAll(barRows, MouseRows(config))
	return {
		{
			kind = 'swatch', label = 'Background color', tooltip = 'Background color', opacity = true,
			get = function() return Fill(config) end,
			set = function(red, green, blue, alpha)
				config.bgColor = { r = red, g = green, b = blue }
				config.bgAlpha = alpha
			end,
			default = function() return Fill(BUI.FactoryOf(config)) end,
		},
		{ icon = 'text', title = 'Text', options = FlatOptions(textRows) },
		{ title = 'Bar', options = FlatOptions(barRows) },
	}
end

local function SideOf(spot) return spot:match('LEFT') or spot:match('RIGHT') end
local function EdgeOf(spot) return spot:match('TOP') or spot:match('BOTTOM') end

local function SpotOption(config, isTaken)
	return {
		label = 'Spot', entries = Kit.SPOTS, width = MENU_WIDTH, disabled = isTaken,
		get = function() return config.point end,
		set = function(spot)
			-- same side, same distance. a new one starts from zero
			if SideOf(spot) ~= SideOf(config.point) then config.x = 0 end
			if EdgeOf(spot) ~= EdgeOf(config.point) then config.y = 0 end
			config.point, config.relPoint = spot, spot
		end,
	}
end

local function PositionRows(config)
	local function IsMirrored() return config.mirrorChat end
	local function IsTaken() return config.alignMinimap or config.mirrorChat end

	local rows = {
		{ SpotOption(config, IsTaken), Toggle(config, 'Under the minimap', 'alignMinimap', { disabled = IsMirrored }) },
		{
			Kit.Pixels(Range(config, 'Left or right', 'x', -OFFSET, OFFSET, { disabled = IsMirrored })),
			Kit.Pixels(Range(config, 'Up or down', 'y', -OFFSET, OFFSET, { disabled = IsTaken })),
		},
		{
			Option(config, 'Layer', 'strata', { entries = BUI.C.STRATA_OPTIONS, width = MENU_WIDTH, tip = 'How far in front it sits' }),
			Range(config, 'Frame level', 'frameLevel', 0, 100, { tip = 'Which one is in front on the same layer' }),
		},
	}
	if Datatext.IsPanel(config) then
		table.insert(rows, { Toggle(config, 'Mirror the chat window', 'mirrorChat', { tip = 'As big as your chat, on the other side of the screen' }) })
	end
	return rows
end

local function ShowOption(config)
	-- no default on this one, a reset shouldn't hide the bar
	return {
		label = 'Show it',
		get = function() return config.enabled == true end,
		set = function(value) config.enabled = value end,
	}
end

local function NameOption(config)
	return {
		label = 'Name', kind = 'input', placeholder = 'Name', width = TEXT_WIDTH,
		get = function() return config.name end,
		set = function(name)
			if name == '' then return end
			config.name = name
			Kit.RebuildPage()
		end,
	}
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

-- everything sits on the row, right to left
local function AddDatatext(ui, board, config, entry, after, onRemove)
	local row = board:AddDragRow(entry.name, 0)
	local leftmost = ui.IconButton(row, 'x', 'Take ' .. entry.name .. ' off the bar', onRemove, 'danger', Layout.ERASE_SIZE)
	leftmost:SetPoint('RIGHT', -ui.ROW_INSET, 0)
	local function Add(control, gap)
		control:SetPoint('RIGHT', leftmost, 'LEFT', -gap, 0)
		leftmost = control
	end

	Add(ui.Tool(row, LabelEye(entry, config, after)), GAP.icon)
	if not entry.options then return end
	for index = #entry.options, 1, -1 do
		local option = entry.options[index]
		local settings = option.shared and BUI.GetDB() or config
		Add(ui.Tool(row, Option(settings, nil, option.key, { entries = option.entries, width = MENU_WIDTH }), after), GAP.option)
		Add(ui.Text(row, option.label, 12, 'text'), GAP.label)
	end
end

local function IsReordered(config)
	return config.order ~= nil and not tCompare(Datatext.ResolveOrder(config), Datatext.ResolveOrder({}))
end

local function OpenAddMenu(button, entries, onPick)
	local menu = {}
	for index, entry in ipairs(entries) do
		menu[index] = { text = entry.name, callback = function() onPick(entry) end }
	end
	BUILib.Controls.ContextMenu(menu, { anchor = button, width = ADD_MENU_WIDTH, offsetY = -4, window = Kit.Window() })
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

	local board = ui.Board(parent, width, { compact = true, title = 'Datatexts' })
	if #offBar > 0 then Kit.AddPlus(ui, board, 'Add a datatext', function(button) OpenAddMenu(button, offBar, Add) end) end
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
	if #onBar == 0 then board:AddRow('Nothing on this bar yet', 'Click the plus to add one') end
	return board
end

local function BarRows(config)
	return {
		{ ShowOption(config), DirectionOption(config) },
		SizeRow(config),
		{ Color(config, 'Background', 'bgColor'), OpacityOption(config) },
		BorderRow(config),
	}
end

local function PanelRows(config)
	local rows = BarRows(config)
	rows[1][2] = Toggle(config, 'Only on mouseover', 'mouseover')
	return rows
end

local function TitleRows(config)
	return {
		{ Option(config, 'Title', 'title', { kind = 'input', placeholder = 'No title', width = TEXT_WIDTH }), Color(config, 'Title color', 'titleColor') },
		{ Range(config, 'Text size', 'titleSize', 8, 32), Option(config, 'Spot', 'titleAnchor', { entries = Kit.SPOTS, width = MENU_WIDTH }) },
		{
			Kit.Pixels(Range(config, 'Left or right', 'titleX', -300, 300)),
			Kit.Pixels(Range(config, 'Up or down', 'titleY', -300, 300)),
		},
	}
end

local function Panes(ui, _, parent, width, item, page)
	-- the page opens on the plus when there are no bars left
	if not item.index then return {} end

	local config = Datatext.GetBars()[item.index]
	if not BUI.FactoryOf(config) then BUI.SetFactory(config, Datatext.NewBarDefaults(config.kind)) end
	local boards = {}
	local function Add(title, rows)
		table.insert(boards, Kit.Group(ui, parent, width, title, rows, Apply))
	end

	if Datatext.IsPanel(config) then
		Add('Panel', PanelRows(config))
		Add('Title', TitleRows(config))
	else
		boards[1] = BUI.DatatextsBoard(ui, parent, width, config, page, Apply)
		Add('Bar', BarRows(config))
		Add('Text', TextRows(config, fonts))
		Add('Mouse', MouseRows(config))
	end
	Add('Position', PositionRows(config))
	Add(config.name, { {
		NameOption(config),
		{ label = 'Delete ' .. config.name, text = 'Delete', onClick = function() ConfirmDelete(config, item.index) end },
	} })
	return boards
end

local function NoteText(config)
	if not config then return 'Nothing here yet, add a bar or a panel on the left' end
	if not config.enabled then return config.name .. ' is off' end
end

local function BuildPreview(card, ui)
	local sample = Datatext.NewSample(card)
	local frame = sample.frame
	local note = ui.Shadowed(card, '', 12)
	note:SetPoint('CENTER')
	local room, roomDown = card:GetWidth() - PREVIEW.inset * 2, PREVIEW.height - PREVIEW.inset * 2

	function UpdatePreview()
		local config = Current()
		local text = NoteText(config)
		local isDrawn = not text and Datatext.DrawSample(sample, config, room, roomDown)
		note:SetText(text or 'Nothing on this bar yet')
		note:SetShown(not isDrawn)
		frame:SetShown(isDrawn)
		if not isDrawn then return end

		local scale = frame:GetScale()
		local left = (card:GetWidth() / scale - frame:GetWidth()) / 2
		local top = (PREVIEW.height / scale - frame:GetHeight()) / 2
		frame:SetPoint('TOPLEFT', Kit.SnapTo(frame, left), -Kit.SnapTo(frame, top))
	end
	ui.Bind(card, UpdatePreview)
	-- a font that wasn't loaded yet measures wrong
	card:SetScript('OnShow', UpdatePreview)
end

local function LineID(config, index)
	return (Datatext.IsPanel(config) and 'panel' or 'bar') .. index
end

local function AddBar(kind)
	selected = Datatext.AddBar(kind)
	Kit.RebuildPage()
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
	table.insert(bars, { id = 'newbar', label = 'New bar', icon = 'plus', onClick = function() AddBar('TEXT') end })
	table.insert(panels, { id = 'newpanel', label = 'New panel', icon = 'plus', onClick = function() AddBar('PANEL') end })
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
			set = function(value) BUI.SetModuleEnabled('datatext', value) end,
		},
	}
end

BUI.PageEngine.RegisterPage('datatext', {
	title = 'Datatext',
	buttonText = 'Datatext',
	icon = 'textbar',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		local config = Current()
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			plain = true,
			title = 'Datatext',
			placeholder = 'Search datatext settings...',
			disabled = function() return not Datatext.ModuleEnabled() end,
			tools = PageTools(),
			preview = { height = PREVIEW.height, art = PREVIEW_ART, build = BuildPreview },
			rail = { groups = RailGroups(), selected = config and LineID(config, selected) or 'newbar', width = RAIL_WIDTH, tall = true },
			build = Panes,
		})

		-- the preview follows whichever bar you have open
		hooksecurefunc(rail, 'Select', function(_, id)
			selected = indexByID[id] or selected
			Kit.Repaint()
		end)

		pageFrame._page = page
		BUI.OnModuleChange('datatext', Kit.Repaint)
		page:AutoRefresh()
	end,
})
