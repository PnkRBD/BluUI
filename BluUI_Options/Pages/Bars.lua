local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Theme = BUILib.Layout, BUILib.Theme
local CastBar = BUI.CastBar
local Pixel = BUI.Pixel

local PAGE_WIDTH = 960
local MENU_WIDTH = 160
local NAME_WIDTH = 300
local SEARCH_WIDTH = 260
local ERASE_INSET = 18
local TEXT_OFFSET = { min = -100, max = 100, step = 1 }
local LINE_WIDTH = { min = 1, max = 6, step = 1 }

local UNITS = { 'player', 'target', 'focus' }
local RAIL_GROUPS = {
	{ title = 'Bars', items = {
		{ id = 'player', label = 'Player', icon = 'profile' },
		{ id = 'target', label = 'Target', icon = 'crosshair' },
		{ id = 'focus', label = 'Focus', icon = 'viewfinder' },
	} },
}
local TITLES = { player = 'Player cast bar', target = 'Target cast bar', focus = 'Focus cast bar' }
local STAGE_LAYERS = {
	{ value = 'background', text = 'Background' },
	{ value = 'foreground', text = 'Bar fill' },
}

local Kit = BUI.OptionsKit
local Option, Toggle, OnUnlessOff, Color = Kit.Option, Kit.Toggle, Kit.OnUnlessOff, Kit.Color
local selectedUnit = 'player'
local preview
local fonts, textures

local function Selected()
	return CastBar.GetSettings(selectedUnit)
end

local function PreviewBar(band)
	local stage = CreateFrame('Frame', nil, band)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)

	local bar = CreateFrame('StatusBar', nil, stage)
	bar:SetPoint('CENTER')
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0.65)
	bar.background = bar:CreateTexture(nil, 'BACKGROUND')
	bar.background:SetAllPoints()

	bar.iconBox = CreateFrame('Frame', nil, stage)
	bar.iconBox:SetPoint('RIGHT', bar, 'LEFT', -2, 0)
	local icon = bar.iconBox:CreateTexture(nil, 'ARTWORK')
	icon:SetAllPoints()
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetTexture(136048)

	bar.name = bar:CreateFontString(nil, 'OVERLAY')
	bar.time = bar:CreateFontString(nil, 'OVERLAY')
	return bar
end

local function PaintPreviewBar(settings)
	local texture = BUI.Tools.ResolveBarTexture(settings.texture)
	preview:SetStatusBarTexture(texture)
	preview.background:SetTexture(texture)
	preview:SetSize(math.min(settings.width, PAGE_WIDTH - 120), settings.height)

	local red, green, blue
	if settings.useClassColor then red, green, blue = BUI.Tools.GetUnitClassColor('player') end
	if red then
		preview:SetStatusBarColor(red, green, blue, 1)
	else
		preview:SetStatusBarColor(unpack(settings.barColor))
	end
	preview.background:SetVertexColor(unpack(settings.bgColor))

	local border = settings.borderColor
	Pixel.ApplyBorder(preview, settings.borderSize, border[1], border[2], border[3], border[4] or 1)
end

local function RefreshPreview()
	local settings = Selected()
	PaintPreviewBar(settings)

	local iconBox = preview.iconBox
	iconBox:SetShown(settings.showIcon == true)
	iconBox:SetSize(settings.height, settings.height)

	-- it sets the fonts, so this goes before any text
	CastBar.StyleText(preview, preview.name, preview.time, settings)
	preview.name:SetText('Bloodlust')
	preview.time:SetText('1.4')
	preview.name:SetShown(settings.showSpellName)
	preview.time:SetShown(settings.showTimer)
end

local function Apply()
	for _, unit in ipairs(UNITS) do
		local frame = BUI.UnitFrames[unit]
		if frame then CastBar.Apply(frame) end
	end
	RefreshPreview()
end

local function Switch(board, settings, label, key, tip)
	board:AddSwitch(label, function() return settings[key] == true end, function(value)
		settings[key] = value
		Apply()
	end, tip)
end

local function NameLength(settings)
	return {
		label = 'Name length, 0 for no limit',
		min = 0,
		max = 30,
		step = 1,
		get = function() return settings.spellNameMaxLength or 0 end,
		set = function(value) settings.spellNameMaxLength = value > 0 and value or nil end,
	}
end

local function TextOptions(settings, unit)
	local options = {
		Option(settings, 'Font', 'font', { entries = fonts, width = MENU_WIDTH }),
		Color(settings, 'Text color', 'textColor'),
		Option(settings, 'Text size', 'textSize', { min = 8, max = 24, step = 1 }),
		Toggle(settings, 'Show timer', 'showTimer'),
		OnUnlessOff(settings, 'Show total time', 'showTotalTime'),
		OnUnlessOff(settings, 'Countdown', 'countdown'),
		Toggle(settings, 'Show spell name', 'showSpellName'),
		Toggle(settings, 'Show cast target', 'showCastTarget'),
		NameLength(settings),
		Option(settings, 'Text strata', 'textStrata', { entries = BUI.C.STRATA_OPTIONS }),
	}
	if unit == 'player' then
		table.insert(options, Toggle(settings, 'Show latency', 'showLatency'))
		table.insert(options, Color(settings, 'Latency color', 'latencyColor'))
	end
	return options
end

local function BarBoard(ui, parent, width, unit)
	local settings = CastBar.GetSettings(unit)
	local board = ui.Board(parent, width, {
		title = TITLES[unit],
		description = 'Size, colors, texture and text. Unlock it with the eye in the header to drag it, right-click it to lock it again.',
	})
	Switch(board, settings, 'Class color', 'useClassColor', 'Color the bar by your class instead of the bar color')
	Switch(board, settings, 'Spell icon', 'showIcon', 'The spell icon beside the bar')
	board:AddTools('Bar', 'Colors, texture, size and position', {
		Color(settings, 'Bar color', 'barColor'),
		Color(settings, 'Border color', 'borderColor'),
		Color(settings, 'Background color', 'bgColor'),
		Kit.Menu(settings, 'texture', textures, MENU_WIDTH),
		{ title = 'Bar', options = {
			Option(settings, 'Width', 'width', { min = 100, max = 500, step = 1 }),
			Option(settings, 'Height', 'height', { min = 4, max = 50, step = 1 }),
			Option(settings, 'Border size', 'borderSize', { min = 0, max = 5, step = 1 }),
			Option(settings, 'Strata', 'frameStrata', { entries = BUI.C.STRATA_OPTIONS }),
		} },
		BUI.PositionTool(settings, { matchWidth = true }),
	}, Apply)
	board:AddTools('Text', 'Font, color and what the bar shows', {
		Kit.Position({
			Kit.Pixels(Option(settings, 'Horizontal', 'textOffsetX', TEXT_OFFSET)),
			Kit.Pixels(Option(settings, 'Vertical', 'textOffsetY', TEXT_OFFSET)),
		}),
		{ icon = 'text', title = 'Text', options = TextOptions(settings, unit) },
	}, Apply)
	board:AddTools('Channel ticks', 'Tick marks on channeled casts', {
		Color(settings, 'Tick color', 'channelTickColor'),
		{ title = 'Channel ticks', options = { Option(settings, 'Tick width', 'channelTickWidth', LINE_WIDTH) } },
		Toggle(settings, nil, 'channelTicks'),
	}, Apply)
	return board
end

local function PreviewEye(unit)
	return Kit.Eye('Preview the ready line and the voice lines', function()
		return CastBar.IsPreviewingInterrupt(unit)
	end, function(value)
		if value then CastBar.PreviewInterrupt(unit) else CastBar.StopInterruptPreview(unit) end
	end)
end

local function SpokenText(settings, label, key, words)
	return {
		label = label,
		kind = 'input',
		placeholder = words,
		get = function() return settings[key] end,
		set = function(text) settings[key] = text ~= '' and text or words end,
	}
end

local function InterruptsBoard(ui, parent, width, unit)
	local settings = CastBar.GetSettings(unit)
	local board = ui.Board(parent, width, {
		title = 'Interrupts',
		description = 'Color the bar by whether you can kick the cast, mark when your kick is back, and hear about it.',
	})
	board:AddTools('Cast colors', 'Bar color by interrupt state', {
		Color(settings, 'Interrupt soon', 'interruptWindowColor'),
		Color(settings, 'Can interrupt', 'interruptReadyColor'),
		Color(settings, 'Interrupt on cooldown', 'interruptOnCDColor'),
		Color(settings, 'Not interruptible', 'interruptColor'),
	}, Apply)
	board:AddTools('Ready line', 'Line marking when your kick is back up', {
		Color(settings, 'Line color', 'interruptTickColor'),
		{ title = 'Ready line', options = {
			Option(settings, 'Line width', 'interruptTickWidth', LINE_WIDTH),
			OnUnlessOff(settings, 'Show interrupt window', 'interruptWindow'),
		} },
		PreviewEye(unit),
		OnUnlessOff(settings, nil, 'interruptTick'),
	}, Apply)
	board:AddTools('Interrupt voice', 'Spoken alerts when your kick is ready, or will be before the cast ends', {
		{ title = 'Interrupt voice', options = {
			Toggle(settings, 'Kick ready', 'interruptTTS'),
			SpokenText(settings, 'Ready text', 'interruptTTSText', 'Kick'),
			Toggle(settings, 'Kick soon', 'interruptTTSSoon'),
			SpokenText(settings, 'Soon text', 'interruptTTSSoonText', 'Kick soon'),
			Option(settings, 'Soon lead in seconds', 'interruptTTSSoonWindow', { min = 1, max = 10, step = 0.5 }),
		} },
		PreviewEye(unit),
	}, Apply)
	return board
end

local function StageTools(settings)
	-- nobody has any until they come here
	local colors, tools = settings.stageColors, {}
	for stage = 1, 4 do
		colors[stage] = colors[stage] or CopyTable(settings.barColor)
		tools[stage] = Color(colors, nil, stage, { tooltip = 'Stage ' .. stage })
	end

	table.insert(tools, {
		entries = STAGE_LAYERS,
		width = MENU_WIDTH,
		get = function() return settings.stageColorBackground ~= false and 'background' or 'foreground' end,
		set = function(value) settings.stageColorBackground = value == 'background' end,
	})
	table.insert(tools, Toggle(settings, nil, 'stageColorsEnabled'))
	return tools
end

local function EmpowerBoard(ui, parent, width)
	local settings = CastBar.GetSettings('player')
	local board = ui.Board(parent, width, {
		title = 'Empowered casts',
		description = 'Stage lines and per-stage tints for empowered spells.',
	})
	board:AddTools('Stage pips', 'Lines splitting the empower stages', {
		Color(settings, 'Pip color', 'pipColor'),
		{ title = 'Stage pips', options = {
			Option(settings, 'Line width', 'pipWidth', LINE_WIDTH),
			OnUnlessOff(settings, 'Glow', 'pipGlow'),
		} },
	}, Apply)
	board:AddTools('Stage colors', 'Tint the bar per empower stage', StageTools(settings), Apply)
	return board
end

local function ColoredSpells(settings)
	local spells = {}
	for spellID in pairs(settings.spellColors) do
		local icon, name = BUI.Lookup.GetSpellInfo(spellID)
		table.insert(spells, { id = spellID, icon = icon, name = name or ('Spell ' .. spellID) })
	end
	table.sort(spells, function(left, right) return left.name < right.name end)
	return spells
end

local function SpellRow(ui, section, colors, spell, page)
	local row = section:AddRow(spell.name)
	local icon = row:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(24, 24)
	icon:SetPoint('LEFT', ui.AVATAR_X, 0)
	icon:SetTexture(spell.icon)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	ui.RowTitle(row, spell.name, 'Spell ' .. spell.id, ui.NAME_X, NAME_WIDTH)

	local remove = ui.IconButton(row, 'x', 'Remove ' .. spell.name, function()
		colors[spell.id] = nil
		Apply()
		page:RebuildCurrent()
	end, 'danger', Layout.ERASE_SIZE)
	remove:SetPoint('RIGHT', -ERASE_INSET, 0)

	local swatch = ui.Tool(row, Color(colors, nil, spell.id, { tooltip = 'Bar color for ' .. spell.name }), Apply)
	swatch:SetPoint('RIGHT', -(ERASE_INSET + Layout.ERASE_SIZE + 12), 0)
end

local function SpellColorsSection(ui, parent, width, unit, page)
	local settings = CastBar.GetSettings(unit)
	local section = ui.Section(parent, width, {
		title = 'Custom spell colors',
		description = 'Give particular spells their own bar color. Type a name, paste an ID or a link, then press Enter.',
		columns = { { 'Spell', ui.AVATAR_X } },
	})

	local switchRow = section:AddRow('use custom spell colors')
	ui.RowTitle(switchRow, 'Use custom colors', 'Off keeps every cast on the bar color', ui.AVATAR_X, NAME_WIDTH)
	local switch = ui.Switch(switchRow, function() return settings.useSpellColors == true end, function(value)
		settings.useSpellColors = value
		Apply()
	end)
	switch:SetPoint('RIGHT', -ui.ROW_INSET, 0)

	local addRow = section:AddRow('add a spell')
	ui.RowTitle(addRow, 'Add a spell', 'Name, ID or spell link', ui.AVATAR_X, NAME_WIDTH)
	local search = BUI.SpellSearch(ui, addRow, SEARCH_WIDTH, { spellsOnly = true, onPick = function(hit)
		local red, green, blue = Theme.GetAccent()
		settings.spellColors[hit.id] = settings.spellColors[hit.id] or { red, green, blue, 1 }
		Apply()
		page:RebuildCurrent()
	end })
	search:SetPoint('RIGHT', -ui.ROW_INSET, 0)

	for _, spell in ipairs(ColoredSpells(settings)) do SpellRow(ui, section, settings.spellColors, spell, page) end
	return section
end

local function Pane(ui, _, parent, width, item, page)
	local unit = item.id
	local sections = { BarBoard(ui, parent, width, unit) }
	if unit ~= 'player' then
		table.insert(sections, InterruptsBoard(ui, parent, width, unit))
	elseif BUI.Tools.PlayerCanEmpower() then
		table.insert(sections, EmpowerBoard(ui, parent, width))
	end
	table.insert(sections, SpellColorsSection(ui, parent, width, unit, page))
	return sections
end

local function HeaderTools()
	return {
		{
			icon = 'enable',
			tooltip = 'Turn this cast bar on or off',
			get = function() return Selected().enabled == true end,
			set = function(value)
				Selected().enabled = value
				Apply()
			end,
		},
		{
			icon = 'eye',
			tooltip = 'Unlock to drag it',
			get = function() return not Selected().locked end,
			set = function(value)
				Selected().locked = not value
				Apply()
			end,
		},
	}
end

BUI.PageEngine.RegisterPage('castbars', {
	title = 'Cast Bars',
	buttonText = 'Cast Bars',
	icon = 'cast',
	OnBuild = function(pageFrame)
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		textures = BUI.BuildTextureDropdownItems(BUI.C.GLOBAL_OPTION)
		local page = Layout.Page(pageFrame, PAGE_WIDTH)
		local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
			title = 'Cast Bars',
			placeholder = 'Search cast bar settings...',
			tabs = UNITS,
			disabled = function() return Selected().enabled ~= true end,
			tools = HeaderTools(),
			preview = { height = 110, build = function(band)
				preview = PreviewBar(band)
				band:HookScript('OnShow', RefreshPreview)
				RefreshPreview()
			end },
			rail = { groups = RAIL_GROUPS, selected = selectedUnit },
			build = Pane,
		})

		local Select = rail.Select
		function rail:Select(id)
			selectedUnit = id
			Select(self, id)
			Kit.Repaint()
			RefreshPreview()
		end
		pageFrame._page = rail.adapter
		BUI.OnModuleChange('castBar', Kit.Repaint)
		page:AutoRefresh()
	end,
	OnHide = function()
		for _, unit in ipairs(UNITS) do CastBar.StopInterruptPreview(unit) end
	end,
})
