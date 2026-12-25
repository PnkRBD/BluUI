local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local Datatext = BUI.Datatext
local Kit = BUI.OptionsKit
local Option, Toggle, Range, Color = Kit.Option, Kit.Toggle, Kit.Range, Kit.TableColor

local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local CHOICE_WIDTH = 160
local TEXT_WIDTH = 184
local ADD_MENU_WIDTH = 170
local OFFSET = 1500
local GAP = { icon = 12, label = 12, option = 24 }

local PREVIEW_INSET = 18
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

-- how much you see of it is in the color picker
local function FillColor(config)
	local function Read(settings)
		local color = settings.bgColor
		return color.r, color.g, color.b, settings.bgAlpha
	end
	return {
		kind = 'swatch', label = 'Background', tooltip = 'Background', opacity = true,
		get = function() return Read(config) end,
		set = function(red, green, blue, alpha)
			config.bgColor = { r = red, g = green, b = blue }
			config.bgAlpha = alpha
		end,
		default = function() return Read(BUI.FactoryOf(config)) end,
	}
end

local function SizeOptions(config)
	local tip = not Datatext.IsPanel(config) and 'Zero fits it to the text' or nil
	local extra = { tip = tip, disabled = function() return config.mirrorChat end }
	return { Range(config, 'Width', 'width', 0, 1200, extra), Range(config, 'Height', 'height', 0, 600, extra) }
end

local function BorderColor(config)
	local color = Color(config, 'Border color', 'borderColor', true)
	color.disabled = function() return not config.border end
	return color
end

local function FontOption(config, fontEntries)
	return Option(config, 'Font', 'font', { entries = fontEntries, width = MENU_WIDTH })
end

local function LayoutOptions(config)
	return {
		Range(config, 'Space between', 'spacing', 0, 160),
		Option(config, 'Lined up', 'align', { entries = ALIGNMENTS, width = MENU_WIDTH, tip = 'Where the text sits when the bar is wider than it needs' }),
		DirectionOption(config),
	}
end

local function MouseOptions(config)
	return {
		Toggle(config, 'Only on mouseover', 'mouseover'),
		Toggle(config, 'Hide tooltips in combat', 'hideHoversInCombat'),
		Toggle(config, 'Roster tooltips', 'rosterTooltips', { tip = 'More about someone when you point at them in the friends or guild list' }),
	}
end

-- the minimap bar has all of it on one row
function BUI.DatatextBarTools(config, fontEntries)
	local text = { FontOption(config, fontEntries), Range(config, 'Text size', 'fontSize', 8, 24), Color(config, 'Value color', 'colorValue') }
	tAppendAll(text, LayoutOptions(config))
	local bar = SizeOptions(config)
	tAppendAll(bar, { Toggle(config, 'Border', 'border'), BorderColor(config) })
	tAppendAll(bar, MouseOptions(config))
	return { FillColor(config), Kit.Letters('Text', text), Kit.Cog('Bar', bar) }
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

local function PositionOptions(config)
	local function IsMirrored() return config.mirrorChat end
	local function IsTaken() return config.alignMinimap or config.mirrorChat end

	-- the reset is for the whole row, it shouldn't throw your bar in a corner
	local options = {
		SpotOption(config, IsTaken),
		Kit.Pixels(Range(config, 'Left or right', 'x', -OFFSET, OFFSET, { disabled = IsMirrored, noReset = true })),
		Kit.Pixels(Range(config, 'Up or down', 'y', -OFFSET, OFFSET, { disabled = IsTaken, noReset = true })),
		Toggle(config, 'Under the minimap', 'alignMinimap', { disabled = IsMirrored }),
	}
	if Datatext.IsPanel(config) then
		table.insert(options, Toggle(config, 'Mirror the chat window', 'mirrorChat', { tip = 'As big as your chat, on the other side of the screen' }))
	end
	return options
end

local function LayerOptions(config)
	return {
		Option(config, 'Layer', 'strata', { entries = BUI.C.STRATA_OPTIONS, width = MENU_WIDTH, tip = 'How far in front it sits' }),
		Range(config, 'Frame level', 'frameLevel', 0, 100, { tip = 'Which one is in front on the same layer' }),
	}
end

-- no default on this one, a reset shouldn't hide the bar
local function ShowSwitch(config)
	return {
		get = function() return config.enabled == true end,
		set = function(value) config.enabled = value end,
	}
end

local function NameOption(config)
	return {
		kind = 'input', placeholder = 'Name', width = TEXT_WIDTH,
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

-- a panel is a bar without the text
local function SettingsBoard(ui, parent, width, config, index)
	local isPanel = Datatext.IsPanel(config)
	local name = isPanel and 'Panel' or 'Bar'
	local board = Kit.Board(ui, parent, width, config.name)
	local cog = LayerOptions(config)
	if isPanel then table.insert(cog, Toggle(config, 'Only on mouseover', 'mouseover')) end
	board:AddTools(name, 'Where it sits, how big it is and what is behind it', {
		FillColor(config),
		Kit.Position(PositionOptions(config)),
		Kit.Size(name, SizeOptions(config)),
		Kit.Cog(name, cog),
		ShowSwitch(config),
	}, Apply)
	board:AddTools('Border', nil, { BorderColor(config), Toggle(config, nil, 'border') }, Apply)

	if isPanel then
		board:AddTools('Title', 'Leave it empty for no title', {
			Color(config, 'Title color', 'titleColor'),
			Option(config, nil, 'title', { kind = 'input', placeholder = 'No title', width = TEXT_WIDTH }),
			Kit.Position({
				Option(config, 'Spot', 'titleAnchor', { entries = Kit.SPOTS, width = MENU_WIDTH }),
				Kit.Pixels(Range(config, 'Left or right', 'titleX', -300, 300)),
				Kit.Pixels(Range(config, 'Up or down', 'titleY', -300, 300)),
			}),
			Kit.Letters('Title', { Range(config, 'Text size', 'titleSize', 8, 32) }),
		}, Apply)
	else
		board:AddTools('Text', 'Its font, and how the datatexts are laid out', {
			Color(config, 'Value color', 'colorValue'),
			FontOption(config, fonts),
			Kit.Letters('Text', { Range(config, 'Text size', 'fontSize', 8, 24) }),
			Kit.Cog('Text', LayoutOptions(config)),
		}, Apply)
		board:AddTools('Mouse', 'What happens when you point at it', { Kit.Cog('Mouse', MouseOptions(config)) }, Apply)
	end

	board:AddTools('Name', nil, {
		NameOption(config),
		{ text = 'Delete', onClick = function() ConfirmDelete(config, index) end },
	})
	return board
end

local function Panes(ui, _, parent, width, item, page)
	-- the page opens on the plus when there are no bars left
	if not item.index then return {} end

	local config = Datatext.GetBars()[item.index]
	if not BUI.FactoryOf(config) then BUI.SetFactory(config, Datatext.NewBarDefaults(config.kind)) end
	local settings = SettingsBoard(ui, parent, width, config, item.index)
	if Datatext.IsPanel(config) then return { settings } end
	return { BUI.DatatextsBoard(ui, parent, width, config, page, Apply), settings }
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
	local room, roomDown = card:GetWidth() - PREVIEW_INSET * 2, card:GetHeight() - PREVIEW_INSET * 2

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
		local top = (card:GetHeight() / scale - frame:GetHeight()) / 2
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
			preview = { art = PREVIEW_ART, build = BuildPreview },
			rail = { groups = RailGroups(), selected = config and LineID(config, selected) or 'newbar', tall = true },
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
