local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Modals, Widget = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Widget
local ClassPowers = BUI.ClassPowers
local Events = BUI.Events
local Pixel = BUI.Pixel
local Power = BUI.Power
local Container, Primary, Secondary, Shared = Power.Container, Power.Primary, Power.Secondary, Power.Shared
local ReadColor = Shared.ReadColor
local SafeNum = BUI.Tools.SafeNum
local Kit = BUI.OptionsKit
local Setting, Option, Toggle, Color = Kit.Setting, Kit.Option, Kit.Toggle, Kit.Color

local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local SOURCE_WIDTH = 190
local SLIDER_WIDTH = 184
local LOOK_WIDTH = 160
local TEXT_OFFSET = 50
local EVENT_KEY = 'Pages.PowerPreview'

-- loose bars are the ones that aren't in the stack
local PREVIEW = { height = 200, inset = 12, menu = 122, gap = 10, looseGap = 14, numberWidth = 120, hoverAlpha = 0.6 }
local PREVIEW_ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\cottage_blur.tga' }
local PREVIEW_EVENTS = { 'UNIT_POWER_FREQUENT', 'UNIT_POWER_POINT_CHARGE', 'UNIT_MAXPOWER', 'UNIT_DISPLAYPOWER', 'UNIT_AURA' }

local RAIL_GROUPS = {
	{ title = 'Bars', items = {
		{ id = 'primary', label = 'Primary', icon = 'drop' },
		{ id = 'secondary', label = 'Secondary', icon = 'more' },
		{ id = 'stacking', label = 'Stacking', icon = 'order' },
	} },
}
local PANE_OF = { primary = 'primary', secondary = 'secondary', castbar = 'stacking' }

local PowerType = Enum.PowerType
local POWER_SOURCES = {
	{ value = PowerType.Mana, text = 'Mana' },
	{ value = PowerType.Rage, text = 'Rage' },
	{ value = PowerType.Focus, text = 'Focus' },
	{ value = PowerType.Energy, text = 'Energy' },
	{ value = PowerType.RunicPower, text = 'Runic Power' },
	{ value = PowerType.LunarPower, text = 'Astral Power' },
	{ value = PowerType.Maelstrom, text = 'Maelstrom' },
	{ value = PowerType.Insanity, text = 'Insanity' },
	{ value = PowerType.Fury, text = 'Fury' },
	{ value = PowerType.Pain, text = 'Pain' },
}
local POWER_NAMES = {}
for _, source in ipairs(POWER_SOURCES) do POWER_NAMES[source.value] = source.text end

local CAT_FORM = 1
local DRUID_ROWS = {
	{ { label = 'Human form', form = 0 }, { label = 'Bear form', form = 5 } },
	{ { label = 'Cat form', form = CAT_FORM }, { label = 'Travel form', form = 3 } },
	{ { label = 'Moonkin form', form = 31 } },
}
local DRUID_POWERS = {
	{ value = 'none', text = 'None' },
	{ value = PowerType.Mana, text = 'Mana' },
	{ value = PowerType.Rage, text = 'Rage' },
	{ value = PowerType.Energy, text = 'Energy' },
	{ value = PowerType.LunarPower, text = 'Astral Power' },
}
local DRUID_RESOURCES = {
	{ value = 'none', text = 'None' },
	{ value = 'combo', text = 'Combo Points' },
	{ value = 'casterMana', text = 'Mana' },
}

local SCOPES = { 'spec', 'class', 'profile' }
local BAR_OR_NUMBER = { { value = true, text = 'Bar' }, { value = false, text = 'Number' } }
local SEGMENTS_OR_NUMBER = { { value = true, text = 'Segments' }, { value = false, text = 'Number' } }
local CASTBAR_SPACE = { { value = false, text = 'Close up' }, { value = true, text = 'Keep space' } }
-- the stack can't hang off something that hangs off the stack
local OWN_ANCHORS = { BUI_Castbar_player = true, BUI_PowerBarAny = true }

local selected = 'primary'
local rail, preview
-- the resource the secondary pane is about, nil when the class has none
local editConfig
local fonts

-- the spec or class the settings belong to, nothing when it's the whole profile
local function ScopeOwner()
	local scope = Power.GetScope()
	if scope == 'class' then return (UnitClass('player')) end
	if scope ~= 'spec' then return nil end
	local specIndex = C_SpecializationInfo.GetSpecialization()
	return specIndex and select(2, C_SpecializationInfo.GetSpecializationInfo(specIndex))
end

local function Not(value) return not value end

local function Inverse(db, label, key, extra)
	local option = Setting(db, label, key, Not, extra)
	option.set = function(value)
		db[key] = not value
		if option.onChange then option.onChange() end
	end
	return option
end

-- colors saved as barColorR, barColorG and so on, Fallback is for the ones that ship empty
local function Channels(db, name, label, extra)
	local swatch = Mixin({ kind = 'swatch', label = label }, extra or {})
	local function Read(settings)
		local red, green, blue, alpha = ReadColor(settings, name)
		if red == nil then red, green, blue = swatch.Fallback() end
		return red, green, blue, swatch.opacity and alpha or 1
	end
	swatch.get = function() return Read(db) end
	swatch.set = function(red, green, blue, alpha)
		db[name .. 'R'], db[name .. 'G'], db[name .. 'B'] = red, green, blue
		if swatch.opacity then db[name .. 'A'] = alpha end
	end
	swatch.default = function() return Read(BUI.FactoryOf(db)) end
	return swatch
end

-- the ones on the Appearance page, changing one here changes it everywhere
local function StoreColor(key, label, extra)
	return Mixin({
		kind = 'swatch', label = label, tip = 'Shared with every bar that shows it',
		get = function() return BUI.Colors.Get(key) end,
		set = function(red, green, blue)
			local color = BUI.Colors.GetStore()[key]
			color.r, color.g, color.b = red, green, blue
			BUI.ApplyColors()
		end,
		default = function() return BUI.Colors.Default(key) end,
	}, extra or {})
end

local function MainColor(db, key, name, label, extra)
	if key then return StoreColor(key, label, extra) end
	return Channels(db, name, label, extra)
end

local function Range(db, label, key, min, max, extra)
	return Option(db, label, key, Mixin({ min = min, max = max, step = 1, width = SLIDER_WIDTH }, extra or {}))
end

local function FontOption(key)
	local general = BUI.GetDB().general
	return {
		label = 'Font', entries = fonts, width = MENU_WIDTH,
		get = function() return general[key] or BUI.C.GLOBAL_OPTION end,
		set = function(value) general[key] = value ~= BUI.C.GLOBAL_OPTION and value or nil end,
		default = function() return BUI.FactoryOf(general)[key] or BUI.C.GLOBAL_OPTION end,
	}
end

local function LayerOption(db, key)
	return Option(db, 'Layer', key, { entries = BUI.C.STRATA_OPTIONS, width = MENU_WIDTH, tip = 'How far in front the text sits' })
end

local function OffsetRow(db, xKey, yKey)
	return {
		Range(db, 'Left or right', xKey, -TEXT_OFFSET, TEXT_OFFSET),
		Range(db, 'Up or down', yKey, -TEXT_OFFSET, TEXT_OFFSET),
	}
end

local function LookOption(db, key, choices, page, isInverse)
	local Make = isInverse and Inverse or Toggle
	return Make(db, 'Look', key, {
		kind = 'choice', width = LOOK_WIDTH, choices = choices,
		onChange = function() Kit.RebuildPane(page) end,
	})
end

-- AutoName says what automatic means right now, a druid's changes with the form
local function SourceOption(db, AutoName, Changed)
	local automatic = { value = 'auto' }
	local entries = { automatic }
	tAppendAll(entries, POWER_SOURCES)
	entries[#entries + 1] = { value = 'none', text = 'None, hidden' }
	return {
		label = 'Shows', entries = entries, width = SOURCE_WIDTH,
		get = function()
			local name = AutoName()
			automatic.text = name and 'Automatic, ' .. name or 'Automatic'
			return db.source or 'auto'
		end,
		set = function(value)
			db.source = value ~= 'auto' and value or nil
			Changed()
		end,
		default = function() return BUI.FactoryOf(db).source or 'auto' end,
	}
end

local function Group(ui, parent, width, title, rows, Apply)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, { compact = true, title = title }))
	for _, options in ipairs(rows) do Kit.AddRow(board, options, Apply) end
	return board
end

-- in the stack it gets its place and width from there
local function AddPlace(board, key, db, isNumber, selfTag, Apply)
	if Container.HasMember(key) then return end
	board:AddTools('Position', 'It has its own spot while it is not in the stack', {
		BUI.PositionTool(BUI.Anchor.ModePos(db, isNumber), { selfTag = selfTag, matchWidth = true }),
	}, Apply)
end

local function TakesStackWidth(key)
	return function() return Container.HasMember(key) and Container.GetDB().matchWidth end
end

local function TickGroup(ui, parent, width, db, Apply)
	local editor
	local function BuildEditor(row)
		editor = Widget.Unwrap(Controls.TickEditor(row, {
			get = function() return db.tickMarks end,
			color = function() return unpack(db.tickMarkColor) end,
			width = function() return db.tickMarkWidth end,
			onChange = Apply,
		}))
		return editor
	end
	local function Refresh()
		Apply()
		editor.Refresh()
	end

	local board = Group(ui, parent, width, 'Tick marks', {})
	board:AddTools('Click the line to add one, right-click a mark to take it off', 'Drag a mark to move it', {
		{ build = BuildEditor },
		{ icon = 'x', size = Layout.ERASE_SIZE, tooltip = 'Clear every tick mark', hover = 'danger', onClick = function()
			wipe(db.tickMarks)
			Refresh()
		end },
	})
	Kit.AddRow(board, { Range(db, 'Tick width', 'tickMarkWidth', 1, 4), Color(db, 'Tick color', 'tickMarkColor') }, Refresh)
	return board
end

local function LowPowerGroup(ui, parent, width, db, Apply)
	local extra = { disabled = function() return not db.lowPowerEnabled end }
	return Group(ui, parent, width, 'Low power', {
		{ Toggle(db, 'Change color when low', 'lowPowerEnabled') },
		{ Range(db, 'Low below, %', 'lowPowerThreshold', 5, 95, extra), Channels(db, 'lowPowerColor', 'Low color', extra) },
		{ Range(db, 'Medium below, %', 'highPowerThreshold', 5, 95, extra), Channels(db, 'medPowerColor', 'Medium color', extra) },
	}, Apply)
end

local function DruidGroup(ui, parent, width, picks, choices, AutoName, Apply)
	local rows = {}
	for index, forms in ipairs(DRUID_ROWS) do
		rows[index] = {}
		for _, entry in ipairs(forms) do
			local entries = { { value = 'auto', text = 'Automatic, ' .. AutoName(entry.form) } }
			tAppendAll(entries, choices)
			table.insert(rows[index], {
				label = entry.label, entries = entries, width = SOURCE_WIDTH,
				get = function() return picks[entry.form] or 'auto' end,
				set = function(value) picks[entry.form] = value ~= 'auto' and value or nil end,
				default = function() return 'auto' end,
			})
		end
	end
	return Group(ui, parent, width, 'Druid forms', rows, Apply)
end

local function PrimaryAutoName()
	if ClassPowers.SkipsMana() then return 'hidden' end
	return POWER_NAMES[ClassPowers.GetAutoPowerType()]
end

local function DruidPowerName(form)
	return POWER_NAMES[ClassPowers.GetDruidAutoPowerForForm(form)]
end

local function PrimaryColors(db)
	local function IsClassColored() return db.classColorPower end
	local function IsSolid() return not db.transparentBar end
	local colorKey = BUI.Colors.PowerKey(ClassPowers.GetPrimaryPowerType())
	return {
		{
			Toggle(db, 'Class color', 'classColorPower'),
			MainColor(db, colorKey, 'barColor', 'Bar color', { disabled = IsClassColored }),
		},
		{
			Channels(db, 'barBgColor', 'Background', { opacity = true }),
			Toggle(db, 'Transparent bar', 'transparentBar', { tip = 'You can see through the filled part' }),
		},
		{
			Range(db, 'Fill opacity, %', 'barFillOpacity', 0, 100, { step = 5, disabled = IsSolid }),
			Toggle(db, 'Prediction', 'showPrediction', { tip = 'Incoming power while you cast' }),
		},
		{ Channels(db, 'predictionColor', 'Prediction color', { opacity = true, disabled = function() return not db.showPrediction end }) },
	}
end

local function PrimaryText(db)
	local percentSign = Inverse(db, 'Percent sign', 'hidePercentSign', {
		tip = 'Only mana shows as a percent',
		disabled = function() return ClassPowers.GetPrimaryPowerType() ~= PowerType.Mana end,
	})
	if not db.barMode then
		return {
			{ percentSign, FontOption('powerFont') },
			{ Range(db, 'Text size', 'textSize', 10, 50), Channels(db, 'textColor', 'Text color') },
		}
	end
	return {
		{ Inverse(db, 'Show the value', 'barHideText'), percentSign },
		{ FontOption('powerFont'), Range(db, 'Text size', 'barTextSize', 8, 50) },
		{ Channels(db, 'barTextColor', 'Text color'), Toggle(db, 'Above the bar', 'barTextAbove') },
		OffsetRow(db, 'barTextOffsetX', 'barTextOffsetY'),
	}
end

local function PrimaryGroups(ui, parent, width, page)
	local db = Power.GetPrimaryDB()
	BUI.SetFactory(db, BUI.ExportImport.FactoryProfile().powerBar)
	local function Apply()
		Primary.Apply()
		preview:Refresh()
	end

	local rows = {
		{ Toggle(db, 'Show it', 'enabled'), SourceOption(db, PrimaryAutoName, function() Kit.RebuildPane(page) end) },
		{ LookOption(db, 'barMode', BAR_OR_NUMBER, page), LayerOption(db, db.barMode and 'textStrata' or 'frameStrata') },
	}
	if db.barMode then
		rows[3] = {
			Range(db, 'Width', 'barWidth', 50, 400, { disabled = TakesStackWidth('primary') }),
			Range(db, 'Height', 'barHeight', 4, 40),
		}
	end
	local bar = Group(ui, parent, width, 'Bar', rows, Apply)
	AddPlace(bar, 'primary', db, not db.barMode, 'BUI_PowerBar', Apply)

	local groups = { bar }
	if db.barMode then table.insert(groups, Group(ui, parent, width, 'Colors', PrimaryColors(db), Apply)) end
	table.insert(groups, Group(ui, parent, width, 'Text', PrimaryText(db), Apply))
	if db.barMode then table.insert(groups, TickGroup(ui, parent, width, db, Apply)) end
	table.insert(groups, LowPowerGroup(ui, parent, width, db, Apply))
	if ClassPowers.IsDruid() then
		table.insert(groups, DruidGroup(ui, parent, width, db.formPowerOverrides, DRUID_POWERS, DruidPowerName, Apply))
	end
	return groups
end

local function IsNumber(db, config)
	if config.mode == 'bar' then return not db[config.prefix .. 'BarMode'] end
	return db[config.prefix .. 'NumberOnly']
end

local function DruidResourceName(form)
	if form == CAT_FORM then return 'Combo Points' end
	return ClassPowers.IsBalance() and 'Mana' or 'None'
end

local function SecondaryAutoName()
	for _, config in ipairs(Secondary.GetConfigsForClass()) do
		if config.check() then return config.label end
	end
end

local function NumberRows(db, config)
	local prefix = config.prefix
	local size = Range(db, 'Text size', config.id == 'runes' and 'runeTextSize' or 'textSize', 10, 50)
	local color = Channels(db, prefix .. 'TextColor', 'Text color', {
		disabled = function() return db.useClassColor end,
		Fallback = function() return Secondary.GetResourceColor(config) end,
	})
	local rows = {
		{ Toggle(db, 'Class color', 'useClassColor', { tip = 'The color of your class resource' }), color },
		{ FontOption('secondaryPowerFont'), size },
	}
	if config.id == 'stagger' then
		rows[3] = { Toggle(db, 'Show the value', 'staggerShowValue'), Toggle(db, 'Show the percent', 'staggerShowPercent') }
	elseif config.mode == 'bar' then
		rows[3] = { Toggle(db, 'Show the percent', prefix .. 'ShowPercent') }
	else
		rows[3] = { Toggle(db, 'Show the maximum', prefix .. 'ShowMax') }
	end
	return rows
end

local function ResourceColors(db, config)
	local prefix = config.prefix
	local background = Channels(db, prefix .. 'BgColor', 'Background', { opacity = true })
	if config.id == 'stagger' then
		return {
			{ Channels(db, 'staggerLightColor', 'Light, under 30%'), Channels(db, 'staggerModerateColor', 'Moderate, 30 to 60%') },
			{ Channels(db, 'staggerHeavyColor', 'Heavy, 60% and up'), background },
		}
	end
	if config.id == 'runes' then
		return { { Channels(db, 'runeColor', 'Ready'), Channels(db, 'runeRechargingColor', 'Recharging') }, { background } }
	end

	local color = MainColor(db, BUI.Colors.ResourceKey(config), prefix .. 'Color', config.mode == 'bar' and 'Bar color' or 'Active color')
	if config.id == 'combo' then return { { color, Channels(db, 'comboChargedColor', 'Charged color') }, { background } } end
	return { { color, background } }
end

local function ResourceText(db, config)
	local prefix = config.prefix
	local font = FontOption('secondaryPowerFont')
	if config.id == 'runes' then
		return {
			{ Toggle(db, 'Show the cooldown', 'showRuneCooldown'), font },
			{ Range(db, 'Text size', 'runeCooldownSize', 6, 20), Channels(db, 'runeCooldownColor', 'Text color') },
		}
	end

	local isPoints = config.mode == 'point'
	local rows = {
		{ Inverse(db, isPoints and 'Show the count' or 'Text on the bar', prefix .. 'HideBarText'), font },
		{ Range(db, 'Text size', prefix .. (isPoints and 'CenterTextSize' or 'ValueSize'), 8, 50), Channels(db, prefix .. 'ValueColor', 'Text color') },
		OffsetRow(db, prefix .. 'ValueOffsetX', prefix .. 'ValueOffsetY'),
	}
	if config.id == 'stagger' then
		table.insert(rows, 2, { Toggle(db, 'Show the value', 'staggerShowValue'), Toggle(db, 'Show the percent', 'staggerShowPercent') })
	elseif not isPoints then
		table.insert(rows, 2, {
			Toggle(db, 'Show the percent', prefix .. 'ShowPercent'),
			Inverse(db, 'Percent sign', prefix .. 'HidePercentSign', { disabled = function() return not db[prefix .. 'ShowPercent'] end }),
		})
	end
	return rows
end

local function AddResourceSize(rows, db, config)
	local prefix = config.prefix
	local extra = { disabled = TakesStackWidth('secondary') }
	if config.mode == 'bar' then
		table.insert(rows, { Range(db, 'Width', prefix .. 'BarWidth', 50, 400, extra), Range(db, 'Height', prefix .. 'BarHeight', 4, 40) })
	else
		table.insert(rows, { Range(db, 'Width', prefix .. 'TotalWidth', 100, 400, extra), Range(db, 'Height', prefix .. 'Height', 4, 30) })
		table.insert(rows, { Range(db, 'Space between', prefix .. 'Spacing', 0, 20) })
	end
end

local function SecondaryGroups(ui, parent, width, page)
	local db = Power.GetSecondaryDB()
	BUI.SetFactory(db, BUI.ExportImport.FactoryProfile().secondaryPower)
	local function Apply()
		Secondary.Apply()
		preview:Refresh()
	end

	local config = Secondary.GetActiveConfig() or Secondary.GetConfigsForClass()[1]
	editConfig = config
	local source = SourceOption(db, SecondaryAutoName, function()
		if db.source == PowerType.Mana then db.overrideShowPercent = true end
		Kit.RebuildPane(page)
	end)
	local rows = { { Toggle(db, 'Show it', 'enabled'), source } }
	if not config then return { Group(ui, parent, width, 'Bar', rows, Apply) } end

	local isBar, isNumber = config.mode == 'bar', IsNumber(db, config)
	local look
	if isBar then
		look = LookOption(db, config.prefix .. 'BarMode', BAR_OR_NUMBER, page)
	else
		look = LookOption(db, config.prefix .. 'NumberOnly', SEGMENTS_OR_NUMBER, page, true)
	end
	table.insert(rows, { look, LayerOption(db, 'textStrata') })
	if not isNumber then AddResourceSize(rows, db, config) end
	local bar = Group(ui, parent, width, 'Bar', rows, Apply)
	AddPlace(bar, 'secondary', db, isNumber, 'BUI_SecondaryPower', Apply)

	local groups = { bar }
	if isNumber then
		table.insert(groups, Group(ui, parent, width, 'Text', NumberRows(db, config), Apply))
	else
		table.insert(groups, Group(ui, parent, width, 'Colors', ResourceColors(db, config), Apply))
		table.insert(groups, Group(ui, parent, width, 'Text', ResourceText(db, config), Apply))
		if isBar and config.id ~= 'stagger' then
			table.insert(groups, TickGroup(ui, parent, width, db, Apply))
			table.insert(groups, LowPowerGroup(ui, parent, width, db, Apply))
		end
	end
	if ClassPowers.IsDruid() then
		table.insert(groups, DruidGroup(ui, parent, width, db.formOverrides, DRUID_RESOURCES, DruidResourceName, Apply))
	end
	return groups
end

-- shows the real bar while you drag it, even in the wrong spec or form
local function EditPreview()
	local isEditing = selected == 'secondary' and editConfig and not Power.GetSecondaryDB().locked
	local isHidden = isEditing and Secondary.GetActiveConfig() ~= editConfig
	Secondary.SetEditPreview(isHidden and editConfig.id or nil)
end

local function IsUnlocked()
	return not (Container.GetDB().locked and Power.GetPrimaryDB().locked and Power.GetSecondaryDB().locked)
end

-- the stack moves as one, only the bars outside it move on their own
local function SetUnlocked(isUnlocked)
	Container.SetLocked(not (isUnlocked and Container.IsEnabled()))
	Primary.SetLocked(not isUnlocked or Container.HasMember('primary'))
	Secondary.SetLocked(not isUnlocked or Container.HasMember('secondary'))
	EditPreview()
end

local function ApplyStack()
	Container.ApplyAll()
	preview:Refresh()
end

-- the other panes show a position and a width only while their bar is loose
local function RebuildPanes(page)
	BUILib.Defer(function() page:Rebuild() end)
end

local function StackOption(settings, page)
	local option = Toggle(settings, 'Stack the bars', 'enabled', { tip = 'They move as one' })
	option.set = function(value)
		Container.SetEnabled(value)
		RebuildPanes(page)
	end
	return option
end

local function StackGroup(ui, parent, width, settings, page)
	local function IsOff() return not settings.enabled end
	local function HasOwnWidths()
		return IsOff() or not settings.matchWidth or settings.matchAnchorWidth and settings.anchorFrame ~= ''
	end
	local unlock = {
		label = 'Unlock to drag', tip = 'Right-click a bar to lock it again',
		get = IsUnlocked, set = SetUnlocked,
	}
	local board = Group(ui, parent, width, 'Stack', {
		{ StackOption(settings, page), unlock },
		{ Range(settings, 'Width', 'width', 60, 600, { disabled = HasOwnWidths }), Toggle(settings, 'All the same width', 'matchWidth', { disabled = IsOff }) },
	}, ApplyStack)

	local frames = tFilter(BUI.C.ANCHOR_FRAMES, function(frame) return not OWN_ANCHORS[frame.tag] end, true)
	local entries = { { value = '', text = 'The screen' } }
	for _, frame in ipairs(frames) do table.insert(entries, { value = frame.tag, text = frame.desc }) end
	local left, right = board:AddHalves()
	board:AddTools('Space between bars', nil, { half = left, disabled = IsOff, Range(settings, nil, 'gap', -10, 40) }, ApplyStack)
	board:AddTools('Attached to', 'The pin has the exact spot', {
		half = right, disabled = IsOff,
		BUI.PositionTool(settings, { frames = frames, matchWidth = true }),
		Option(settings, nil, 'anchorFrame', { entries = entries, width = MENU_WIDTH }),
	}, ApplyStack)
	return board
end

local function MemberName(key)
	if key == 'castbar' then return 'Player cast bar' end
	-- a druid's changes with every form
	if ClassPowers.IsDruid() then return key == 'primary' and 'Primary power' or 'Secondary power' end
	if key == 'primary' then return POWER_NAMES[ClassPowers.GetPrimaryPowerType()] or 'Primary power' end
	local config = Secondary.GetDisplayConfig()
	return config and (POWER_NAMES[config.id == 'override' and config.power] or config.label) or 'Secondary power'
end

local function CastbarSpaceOption(settings)
	local option = Setting(settings, nil, 'castbarMode', function(mode) return mode == 'hold' end, {
		kind = 'choice', slot = 'button', width = 180, choices = CASTBAR_SPACE,
	})
	option.set = function(keepsSpace) settings.castbarMode = keepsSpace and 'hold' or 'collapse' end
	return option
end

local function OrderGroup(ui, parent, width, settings, page)
	local board = Group(ui, parent, width, 'Order, drag to change it', {})
	local order = CopyTable(settings.order)
	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(order, index, delta, count)
		page:Resize()
	end, function()
		settings.order = CopyTable(order)
		ApplyStack()
	end)

	for _, key in ipairs(order) do
		local isCastbar = key == 'castbar'
		local tools = {
			Kit.Position({ Option(settings.offsets, 'Up or down', key, { min = -100, max = 100, step = 1, default = function() return 0 end }) }),
			Toggle(settings.attached, nil, key, { onChange = function() RebuildPanes(page) end }),
		}
		if isCastbar then table.insert(tools, 1, CastbarSpaceOption(settings)) end
		local tip = isCastbar and 'Close up or keep its space while you are not casting' or 'The switch takes it out of the stack'
		board:AddDragTools(MemberName(key), tip, nil, tools, ApplyStack)
	end
	return board
end

local function StackingGroups(ui, parent, width, page)
	local settings = Container.GetDB()
	BUI.SetFactory(settings, BUI.ExportImport.FactoryProfile().powerBar.stackLab)
	return { StackGroup(ui, parent, width, settings, page), OrderGroup(ui, parent, width, settings, page) }
end

local PANES = { primary = PrimaryGroups, secondary = SecondaryGroups, stacking = StackingGroups }

local function LowPowerTint(db, percent, color)
	if not db.lowPowerEnabled then return color end
	if percent < db.lowPowerThreshold then return { ReadColor(db, 'lowPowerColor') } end
	if percent < db.highPowerThreshold then return { ReadColor(db, 'medPowerColor') } end
	return color
end

-- secret and empty ones get a made up value
local function KnownValue(value, max)
	value, max = SafeNum(value), SafeNum(max)
	if value and max and max > 0 then return value, max end
	return 70, 100
end

local function PrimaryColor(db, powerType)
	if db.classColorPower then return { BUI.Tools.GetUnitClassColor('player') } end
	local key = BUI.Colors.PowerKey(powerType)
	return key and { BUI.Colors.Get(key) } or { ReadColor(db, 'barColor') }
end

local function PrimaryLook()
	local db = Power.GetPrimaryDB()
	if not db.enabled or ClassPowers.IsPrimaryOff() or ClassPowers.IsPrimaryHiddenForForm() then return nil end

	local powerType = ClassPowers.GetPrimaryPowerType()
	local value, max = KnownValue(UnitPower('player', powerType), UnitPowerMax('player', powerType))
	local percent = math.round(value / max * 100)
	local text = powerType == PowerType.Mana and percent .. (db.hidePercentSign and '' or '%') or value
	if not db.barMode then
		return {
			height = db.textSize, text = text, textSize = db.textSize, font = BUI.GetPowerFont(),
			textColor = LowPowerTint(db, percent, { ReadColor(db, 'textColor') }),
		}
	end

	local color = LowPowerTint(db, percent, PrimaryColor(db, powerType))
	return {
		settings = db, width = db.barWidth, height = db.barHeight, count = 1, spacing = 0,
		Fill = function() return color, value / max end,
		background = { ReadColor(db, 'barBgColor') },
		fillAlpha = db.transparentBar and db.barFillOpacity / 100 or nil,
		prediction = db.showPrediction and { ReadColor(db, 'predictionColor') } or nil,
		hasTicks = true,
		text = not db.barHideText and text or nil, textSize = db.barTextSize, font = BUI.GetPowerFont(),
		textColor = { ReadColor(db, 'barTextColor') }, isTextAbove = db.barTextAbove,
		textX = db.barTextOffsetX, textY = db.barTextOffsetY,
	}
end

local function LiveValue(config)
	if not config.check() then return nil end
	if config.getValue then return config.getValue() end
	return UnitPower('player', config.power), UnitPowerMax('player', config.power)
end

local function PointValue(config)
	local value, max = LiveValue(config)
	max = SafeNum(max) or 0
	if max < 1 then max = config.max end
	return SafeNum(value) or math.ceil(max * 0.6), max
end

-- how full it is in percent, and what it says
local function BarValue(db, config)
	local prefix = config.prefix
	local value, max, percent = LiveValue(config)
	value, max = KnownValue(value, max)
	percent = SafeNum(percent) or value / max * 100
	local amount = db[prefix .. 'ShowValue'] and AbbreviateNumbers(value) or nil
	if not db[prefix .. 'ShowPercent'] then return percent, amount end

	local share = math.round(percent) .. (db[prefix .. 'HidePercentSign'] and '' or '%')
	if config.id == 'stagger' and amount then return percent, ('%s (%s)'):format(amount, share) end
	return percent, share
end

local function NumberLook(db, config, text)
	local color = { ReadColor(db, config.prefix .. 'TextColor') }
	if db.useClassColor or not color[1] then color = { Secondary.GetResourceColor(config) } end
	local size = config.id == 'runes' and db.runeTextSize or db.textSize
	return { height = size, text = text, textSize = size, textColor = color, font = BUI.GetSecondaryPowerFont() }
end

local function ResourceLook(db, config, look)
	local prefix = config.prefix
	return Mixin({
		settings = db,
		background = { ReadColor(db, prefix .. 'BgColor') },
		font = BUI.GetSecondaryPowerFont(), textColor = { ReadColor(db, prefix .. 'ValueColor') },
		textX = db[prefix .. 'ValueOffsetX'], textY = db[prefix .. 'ValueOffsetY'],
	}, look)
end

local function ResourceBarLook(db, config)
	local prefix = config.prefix
	local percent, text = BarValue(db, config)
	if IsNumber(db, config) then return NumberLook(db, config, text or '') end

	local isStagger = config.id == 'stagger'
	local color = { Secondary.GetBarColor(config) }
	if not isStagger then color = LowPowerTint(db, percent, color) end
	return ResourceLook(db, config, {
		width = db[prefix .. 'BarWidth'], height = db[prefix .. 'BarHeight'], count = 1, spacing = 0,
		Fill = function() return color, percent / 100 end,
		hasTicks = not isStagger,
		text = not db[prefix .. 'HideBarText'] and text or nil, textSize = db[prefix .. 'ValueSize'],
	})
end

local function RuneFill(db, ready)
	local readyColor, rechargingColor = { ReadColor(db, 'runeColor') }, { ReadColor(db, 'runeRechargingColor') }
	return function(index)
		if index <= ready then return readyColor, 1 end
		return rechargingColor, 0.55
	end
end

local function PointFill(db, config, value)
	local color, chargedColor = { Secondary.GetBarColor(config) }, { ReadColor(db, 'comboChargedColor') }
	local isCharged = {}
	if config.id == 'combo' and config.check() then isCharged = tInvert(GetUnitChargedPowerPoints('player') or {}) end
	return function(index)
		return isCharged[index] and chargedColor or color, index <= value and 1 or 0
	end
end

local function PointsLook(db, config)
	local prefix = config.prefix
	local value, max = PointValue(config)
	if IsNumber(db, config) then return NumberLook(db, config, db[prefix .. 'ShowMax'] and value .. '/' .. max or value) end

	local look = {
		width = db[prefix .. 'TotalWidth'], height = db[prefix .. 'Height'], count = max, spacing = db[prefix .. 'Spacing'],
	}
	if config.id == 'runes' then
		look.Fill = RuneFill(db, value)
		look.cooldown = db.showRuneCooldown and value < max and value + 1 or nil
	else
		look.Fill = PointFill(db, config, value)
		look.text = not db[prefix .. 'HideBarText'] and value or nil
		look.textSize = db[prefix .. 'CenterTextSize']
	end
	return ResourceLook(db, config, look)
end

local function SecondaryLook()
	local db = Power.GetSecondaryDB()
	local config = db.enabled and Secondary.GetDisplayConfig()
	if not config then return nil end
	return config.mode == 'bar' and ResourceBarLook(db, config) or PointsLook(db, config)
end

local function CastbarLook()
	local settings = BUI.CastBar.GetSettings('player')
	if not settings.enabled or not Container.HasMember('castbar') then return nil end
	local color = settings.useClassColor and { BUI.Tools.GetUnitClassColor('player') } or { BUI.UnpackColor(settings.barColor) }
	return {
		settings = settings, width = settings.width, height = settings.height, count = 1, spacing = 0,
		Fill = function() return color, 0.55 end,
		background = { BUI.UnpackColor(settings.bgColor) },
		text = 'Cast', textSize = 11, textColor = { 1, 1, 1 }, font = BUI.GetGlobalFont(), textX = 0, textY = 0,
	}
end

local LOOKS = { primary = PrimaryLook, secondary = SecondaryLook, castbar = CastbarLook }

local function WriteText(label, text, size, color, font)
	Pixel.ApplyFont(label, size, font)
	label:SetText(text)
	label:SetTextColor(color[1], color[2], color[3])
end

local Slot = {}

function Slot:BuildBox(index)
	local box = Shared.NewBar(self.frame)
	box.bar:SetMinMaxValues(0, 1)
	self.boxes[index] = box
	return box
end

function Slot:DrawBoxes(look)
	local gap = look.spacing
	-- with no spacing the borders share a pixel
	if gap == 0 then gap = -Pixel.Scale(Pixel.ClampBorder(look.settings.borderSize)) end
	local width = (look.width - (look.count - 1) * gap) / look.count
	local red, green, blue, alpha = unpack(look.background)
	for index = 1, look.count do
		local box = self.boxes[index] or self:BuildBox(index)
		local color, fraction = look.Fill(index)
		box:SetSize(width, look.height)
		box:SetPoint('LEFT', (index - 1) * (width + gap), 0)
		box.edge = Shared.StyleBar(box, look.settings, red, green, blue, look.fillAlpha and 0 or alpha)
		box.bar:SetStatusBarColor(color[1], color[2], color[3], look.fillAlpha or 1)
		box.bar:SetValue(fraction)
	end
	for index, box in ipairs(self.boxes) do box:SetShown(index <= look.count) end
	if look.cooldown then self.cooldown:SetPoint('CENTER', self.boxes[look.cooldown]) end
end

-- the empty part behind a see through bar, and the bit your cast is about to give you
function Slot:DrawRest(look)
	local bar = self.boxes[1].bar
	local fill = bar:GetStatusBarTexture()
	if not self.empty then
		self.empty = bar:CreateTexture(nil, 'BACKGROUND')
		self.prediction = bar:CreateTexture(nil, 'ARTWORK', nil, 1)
	end
	self.empty:SetPoint('TOPLEFT', fill, 'TOPRIGHT')
	self.empty:SetPoint('BOTTOMRIGHT', bar)
	self.empty:SetColorTexture(unpack(look.background))
	self.empty:SetShown(look.fillAlpha ~= nil)

	local _, fraction = look.Fill(1)
	self.prediction:SetPoint('TOPLEFT', fill, 'TOPRIGHT')
	self.prediction:SetPoint('BOTTOMLEFT', fill, 'BOTTOMRIGHT')
	self.prediction:SetWidth(look.width * math.min(0.15, 1 - fraction))
	self.prediction:SetShown(look.prediction ~= nil and fraction < 1)
	if look.prediction then self.prediction:SetColorTexture(unpack(look.prediction)) end
end

function Slot:DrawText(look)
	self.text:SetShown(look.text ~= nil)
	if not look.text then return end

	WriteText(self.text, look.text, look.textSize, look.textColor, look.font)
	self.text:ClearAllPoints()
	if look.isTextAbove then
		self.text:SetPoint('BOTTOM', self.frame, 'TOP', look.textX, 2 + look.textY)
	else
		self.text:SetPoint('CENTER', look.textX or 0, look.textY or 0)
	end
end

function Slot:Draw(look)
	self.frame:SetSize(look.width or PREVIEW.numberWidth, look.height)
	self.frame:SetPoint('CENTER', 0, look.y)
	self.cooldown:SetShown(look.cooldown ~= nil)
	if look.cooldown then
		local db = look.settings
		WriteText(self.cooldown, '3.4', db.runeCooldownSize, { ReadColor(db, 'runeCooldownColor') }, look.font)
	end
	if look.count then
		self:DrawBoxes(look)
		self:DrawRest(look)
		if look.hasTicks then Shared.StyleTicks(self.boxes[1], look.settings, self.boxes[1].edge) end
	else
		for _, box in ipairs(self.boxes) do box:Hide() end
	end
	self:DrawText(look)
	self.frame:Show()
end

-- a click on a bar opens its page
local function BuildSlot(stage, key)
	local frame = CreateFrame('Button', nil, stage)
	local slot = Mixin({ frame = frame, boxes = {} }, Slot)
	slot.text = Shared.NewText(frame, 10)
	slot.cooldown = Shared.NewText(frame, 10)
	local edge = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
	edge:SetAllPoints()
	edge:SetFrameLevel(frame:GetFrameLevel() + 20)
	Pixel.SetTemplate(edge, 0, 0, 0, 0, 1, 1, 1, PREVIEW.hoverAlpha, 1)
	edge:Hide()
	frame:SetScript('OnEnter', function() edge:Show() end)
	frame:SetScript('OnLeave', function() edge:Hide() end)
	frame:SetScript('OnClick', function() rail:Select(PANE_OF[key]) end)
	return slot
end

local Preview = {}

-- top to bottom, the ones in the stack first
function Preview:Looks()
	local settings = Container.GetDB()
	local stacked, loose = {}, {}
	for _, key in ipairs(settings.order) do
		local look = LOOKS[key]()
		if look then
			look.key = key
			look.isLoose = not Container.HasMember(key)
			if not look.isLoose and settings.matchWidth then look.width = settings.width end
			table.insert(look.isLoose and loose or stacked, look)
		end
	end
	tAppendAll(stacked, loose)
	return stacked
end

local function GapAbove(look, previous, settings)
	if not previous then return 0 end
	if look.isLoose then return PREVIEW.looseGap end
	-- touching bars share one border
	return settings.gap == 0 and -Pixel.Scale(1) or settings.gap
end

function Preview:Refresh()
	local settings = Container.GetDB()
	local looks = self:Looks()
	local bottom = 0
	for index, look in ipairs(looks) do
		local top = bottom - GapAbove(look, looks[index - 1], settings)
		look.y = top - look.height / 2 + (look.isLoose and 0 or settings.offsets[look.key])
		bottom = top - look.height
	end

	for _, slot in pairs(self.slots) do slot.frame:Hide() end
	for _, look in ipairs(looks) do
		look.y = look.y - bottom / 2
		self.slots[look.key]:Draw(look)
	end
	self.nothing:SetShown(#looks == 0)
end

local function ScopeText(scope)
	if scope == 'profile' then return 'Whole profile' end
	if scope == 'class' then return 'Every ' .. UnitClass('player') end
	local specIndex = C_SpecializationInfo.GetSpecialization()
	local name = specIndex and select(2, C_SpecializationInfo.GetSpecializationInfo(specIndex))
	return name and name .. ' only' or 'This spec only'
end

local function ScopeItems()
	local items = {}
	for index, scope in ipairs(SCOPES) do
		items[index] = {
			text = ScopeText(scope), checked = scope == Power.GetScope(),
			callback = function()
				Power.SetScope(scope)
				Kit.RebuildPage()
			end,
		}
	end
	return items
end

local function ConfirmCopy(source)
	Modals.Confirm({
		parent = Kit.Window().frame,
		title = 'Copy power setup',
		message = ('Overwrite the %s power setup with the one saved for %s?'):format(ScopeOwner() or 'current', source.text),
		confirmText = 'Copy',
		cancelText = 'Cancel',
		onConfirm = function()
			Power.CopyFrom(source.value)
			Kit.RebuildPage()
		end,
	})
end

local function CopyItems()
	local items = {}
	for index, source in ipairs(Power.ListCopySources()) do
		items[index] = { text = source.text, callback = function() ConfirmCopy(source) end }
	end
	return items
end

local function AddMenus(stage, ui)
	local copy = ui.Dropdown(stage, PREVIEW.menu, CopyItems)
	copy:SetPoint('TOPRIGHT', -PREVIEW.inset, -PREVIEW.inset)
	copy.label:SetText('Copy from...')
	Layout.RowTip(copy, 'Overwrites these settings with another setup, it asks first')

	local scope = ui.Dropdown(stage, PREVIEW.menu, ScopeItems)
	ui.Shadowed(stage, 'Settings for', 12):SetPoint('RIGHT', scope, 'LEFT', -PREVIEW.gap, 0)
	ui.Bind(scope, function()
		scope.label:SetText(ScopeText(Power.GetScope()))
		-- the first spec you set up has nothing to copy from
		local canCopy = #Power.ListCopySources() > 0
		copy:SetShown(canCopy)
		scope:ClearAllPoints()
		if canCopy then
			scope:SetPoint('RIGHT', copy, 'LEFT', -PREVIEW.gap, 0)
		else
			scope:SetPoint('TOPRIGHT', -PREVIEW.inset, -PREVIEW.inset)
		end
	end)
end

local function BuildPreview(card, ui)
	local stage = CreateFrame('Frame', nil, card)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	preview = Mixin({ slots = {} }, Preview)
	for key in pairs(LOOKS) do preview.slots[key] = BuildSlot(stage, key) end
	preview.nothing = ui.Shadowed(stage, 'No bars to show', 12)
	preview.nothing:SetPoint('CENTER')
	AddMenus(stage, ui)
	ui.Bind(stage, function() preview:Refresh() end)

	local QueueUpdate = BUI.Dispatcher.New(function()
		if stage:IsVisible() then preview:Refresh() end
	end)
	stage:HookScript('OnShow', function()
		for _, event in ipairs(PREVIEW_EVENTS) do Events:RegisterUnit(event, 'player', EVENT_KEY, QueueUpdate) end
		Events:Register('RUNE_POWER_UPDATE', EVENT_KEY, QueueUpdate)
		-- what automatic means is different in every form
		if ClassPowers.IsDruid() then Events:Register('UPDATE_SHAPESHIFT_FORM', EVENT_KEY, Kit.Repaint) end
	end)
	stage:HookScript('OnHide', function() Events:UnregisterAll(EVENT_KEY) end)
end

local function BuildPage(pageFrame)
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	local page = Layout.Page(pageFrame, PAGE_WIDTH)
	local isEnabled = BUI.IsModuleEnabled('power')
	rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
		plain = true,
		title = 'Power',
		placeholder = 'Search power settings...',
		tabs = { 'primary', 'secondary', 'stacking' },
		disabled = function() return not isEnabled end,
		tools = {
			{ icon = 'eye', tooltip = 'Unlock the bars to drag them, right-click one to lock it again', get = IsUnlocked, set = SetUnlocked },
			{
				icon = 'enable',
				get = function() return BUI.IsModuleEnabled('power') end,
				set = function(value) BUI.ModulesPage.ConfirmReload('power', value, Kit.Repaint) end,
			},
		},
		preview = { height = PREVIEW.height, art = PREVIEW_ART, build = BuildPreview },
		rail = { groups = RAIL_GROUPS, tall = true, selected = selected },
		build = function(ui, _, parent, width, item, railPage)
			return PANES[item.id](ui, parent, width, railPage)
		end,
	})
	hooksecurefunc(rail, 'Select', function(_, id)
		selected = id
		EditPreview()
		Kit.Repaint()
	end)
	pageFrame._page = rail.adapter
	for _, key in ipairs({ 'powerBar', 'secondaryPower', 'powerStack' }) do BUI.OnModuleChange(key, Kit.Repaint) end
	EditPreview()
	page:AutoRefresh()
end

BUI.PageEngine.RegisterPage('power', {
	title = 'Power',
	buttonText = 'Power',
	icon = 'drop',
	OnBuild = BuildPage,
	-- nothing stays unlocked once you leave
	OnHide = function()
		Secondary.SetEditPreview(nil)
		if IsUnlocked() then SetUnlocked(false) end
	end,
})
