local BUI = BluUI
local BUILib = BUI.BUILibClient
local Controls, Layout, Modals, Widget = BUILib.Controls, BUILib.Layout, BUILib.Modals, BUILib.Widget
local ClassPowers = BUI.ClassPowers
local Events = BUI.Events
local Pixel = BUI.Pixel
local Power = BUI.Power
local Container, Primary, Secondary = Power.Container, Power.Primary, Power.Secondary
local ReadColor = Power.Shared.ReadColor
local SafeNum = BUI.Tools.SafeNum
local Kit = BUI.OptionsKit
local Window, Repaint, RebuildPage, RebuildPane = Kit.Window, Kit.Repaint, Kit.RebuildPage, Kit.RebuildPane
local Setting, Option, Toggle, OnUnlessOff, Color = Kit.Setting, Kit.Option, Kit.Toggle, Kit.OnUnlessOff, Kit.Color

local PAGE_WIDTH = 960
local PREVIEW_HEIGHT = 120
local MENU_WIDTH = 150
local SOURCE_WIDTH = 200
local COPY_WIDTH = 220
local CASTBAR_WIDTH = 250
local TEXT_OFFSET = 50
local STACK_TEXT = 10
local WHITE = 'Interface\\Buttons\\WHITE8x8'
local EVENT_KEY = 'Pages.PowerPreview'
local LABEL_KEY = 'Pages.PowerSourceLabels'
local STACKED_ABOUT = 'Source and on or off, its position comes from Stacking'
local FREE_ABOUT = 'Source, position and on or off'
local NUMBER_ABOUT = 'Size, color and font of the number'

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
local DRUID_FORMS = {
	{ label = 'Human form', form = 0 },
	{ label = 'Bear form', form = 5 },
	{ label = 'Cat form', form = CAT_FORM },
	{ label = 'Travel form', form = 3 },
	{ label = 'Moonkin form', form = 31 },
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
local SCOPES = {
	{ value = 'profile', text = 'Whole profile' },
	{ value = 'class', text = 'Per class' },
	{ value = 'spec', text = 'Per spec' },
}
local SCOPE_TAGS = { class = 'CLASS', spec = 'SPEC' }
local CASTBAR_MODES = {
	{ value = 'collapse', text = 'Collapse when not casting' },
	{ value = 'hold', text = 'Hold the space when not casting' },
}
-- the stack can't hang off something that hangs off the stack
local OWN_ANCHORS = { BUI_Castbar_player = true, BUI_PowerBarAny = true }
local MEMBER_TITLES = { primary = 'Primary power', secondary = 'Secondary power', castbar = 'Player cast bar' }

local PREVIEW_EVENTS = { 'UNIT_POWER_FREQUENT', 'UNIT_POWER_POINT_CHARGE', 'UNIT_MAXPOWER', 'UNIT_DISPLAYPOWER', 'UNIT_AURA' }
local GREY = { 0.45, 0.45, 0.5 }
local WHITE_TEXT = { 1, 1, 1 }
local BLACK = { 0, 0, 0, 1 }
local NO_FILL = { 0, 0, 0, 0 }

local selected = 'scope'
local preview
local editConfig
local copySource
local fonts
local autoLabels = {}

local function RefreshPreview()
	if preview then preview:Update() end
end

-- shows the real bar while you edit it, even in the wrong spec or form
local function EditPreview()
	local isEditing = selected == 'secondary' and editConfig and not Power.GetSecondaryDB().locked
	local isHidden = isEditing and Secondary.GetActiveConfig() ~= editConfig
	Secondary.SetEditPreview(isHidden and editConfig.id or nil)
end

local function RefreshAutoLabels()
	for _, Refresh in pairs(autoLabels) do Refresh() end
	local frame = BUI.PageEngine.frame
	if frame and frame:IsShown() then Repaint() end
end

Events:OnTalentBurst(LABEL_KEY, RefreshAutoLabels)
Events:Register('UPDATE_SHAPESHIFT_FORM', LABEL_KEY, RefreshAutoLabels)

-- the spec or class the settings belong to, nothing when it's the whole profile
local function ScopeOwner()
	local scope = Power.GetScope()
	if scope == 'class' then return (UnitClass('player')) end
	if scope ~= 'spec' then return nil end
	local specIndex = C_SpecializationInfo.GetSpecialization()
	return specIndex and select(2, C_SpecializationInfo.GetSpecializationInfo(specIndex))
end

local function ScopeStatus()
	local scope, owner = Power.GetScope(), ScopeOwner()
	if scope == 'spec' then return ('These settings apply to %s only, other specs keep their own.'):format(owner or 'this spec') end
	if scope == 'class' then return ('These settings apply to every %s on this profile.'):format(owner) end
	return 'These settings apply to every character on this profile.'
end

local function Not(value) return not value end

local function Inverse(db, label, key)
	local option = Setting(db, label, key, Not)
	option.set = function(value) db[key] = not value end
	return option
end

-- colors saved as barColorR, barColorG and so on, Fallback is for the ones that ship empty
local function Channels(db, name, label, hasOpacity, Fallback)
	local function Read(settings)
		local red, green, blue, alpha = ReadColor(settings, name)
		if red == nil then red, green, blue = Fallback() end
		return red, green, blue, hasOpacity and alpha or 1
	end
	return {
		kind = 'swatch', label = label, tooltip = label, opacity = hasOpacity,
		get = function() return Read(db) end,
		set = function(red, green, blue, alpha)
			db[name .. 'R'], db[name .. 'G'], db[name .. 'B'] = red, green, blue
			if hasOpacity then db[name .. 'A'] = alpha end
		end,
		default = function() return Read(BUI.FactoryOf(db)) end,
	}
end

-- the ones on the Appearance page, changing one here changes it everywhere
local function StoreColor(key, label)
	return {
		kind = 'swatch', label = label, tooltip = label,
		get = function() return BUI.Colors.Get(key) end,
		set = function(red, green, blue)
			local color = BUI.Colors.GetStore()[key]
			color.r, color.g, color.b = red, green, blue
			BUI.ApplyColors()
		end,
		default = function() return BUI.Colors.Default(key) end,
	}
end

local function MainColor(db, key, name, label)
	return key and StoreColor(key, label) or Channels(db, name, label)
end

local function FontMenu(key)
	local general = BUI.GetDB().general
	return {
		label = 'Font', entries = fonts, width = MENU_WIDTH,
		get = function() return general[key] or BUI.C.GLOBAL_OPTION end,
		set = function(value) general[key] = value ~= BUI.C.GLOBAL_OPTION and value or nil end,
		default = function() return BUI.FactoryOf(general)[key] or BUI.C.GLOBAL_OPTION end,
	}
end

local function Range(db, label, key, min, max)
	return Option(db, label, key, { min = min, max = max, step = 1 })
end

local function TextTool(title, fontKey, options, layer)
	table.insert(options, 1, FontMenu(fontKey))
	options[#options + 1] = layer
	return { icon = 'text', title = title, options = options }
end

local function Layer(db, key)
	return Option(db, 'Layer', key, { entries = BUI.C.STRATA_OPTIONS })
end

local function OffsetTool(db, xKey, yKey, extra)
	return Kit.Position({
		Kit.Pixels(Range(db, 'Horizontal', xKey, -TEXT_OFFSET, TEXT_OFFSET)),
		Kit.Pixels(Range(db, 'Vertical', yKey, -TEXT_OFFSET, TEXT_OFFSET)),
		extra,
	})
end

local function BarSize(db, widthKey, heightKey)
	return { title = 'Bar', options = {
		Range(db, 'Width', widthKey, 50, 400),
		Range(db, 'Height', heightKey, 4, 40),
	} }
end

local function UnlockEye(db, module, After)
	return { icon = 'eye', tooltip = 'Unlock to drag it', get = function() return not db.locked end, set = function(value)
		module.SetLocked(not value)
		if After then After() end
	end }
end

local function PowerSwitch(db, SetEnabled)
	local switch = Toggle(db, nil, 'enabled')
	switch.set = SetEnabled
	return switch
end

local function SourceEntries(key, Auto)
	local automatic = { value = 'auto' }
	local entries = { automatic }
	tAppendAll(entries, POWER_SOURCES)
	entries[#entries + 1] = { value = 'none', text = 'None, hidden' }

	local function Refresh()
		local name = Auto()
		automatic.text = name and 'Automatic, ' .. name or 'Automatic'
	end
	Refresh()
	autoLabels[key] = Refresh
	return entries
end

local function SourceMenu(db, entries, After)
	return {
		entries = entries, width = SOURCE_WIDTH,
		get = function() return db.source or 'auto' end,
		set = function(value)
			db.source = value ~= 'auto' and value or nil
			if After then After() end
		end,
		default = function() return BUI.FactoryOf(db).source or 'auto' end,
	}
end

local function BarPlace(db, isNumber, selfTag)
	return BUI.PositionTool(BUI.Anchor.ModePos(db, isNumber), { selfTag = selfTag, matchWidth = true })
end

local function AddTicks(board, db, Apply)
	local editor
	local function EditorTool(parent)
		editor = Widget.Unwrap(Controls.TickEditor(parent, {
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
	board:AddTools('Tick marks', 'Click the track to add a marker, drag markers to move them', {
		{ build = EditorTool },
		Color(db, 'Tick color', 'tickMarkColor'),
		{ title = 'Tick marks', options = { Range(db, 'Tick width', 'tickMarkWidth', 1, 4) } },
		{ icon = 'x', size = Layout.ERASE_SIZE, tooltip = 'Clear every tick mark', hover = 'danger', onClick = function()
			wipe(db.tickMarks)
			Refresh()
		end },
	}, Refresh)
end

local function AddLowPower(board, db, Apply)
	board:AddTools('Low power colors', 'Recolor the bar as power runs out', {
		Channels(db, 'medPowerColor', 'Medium'),
		Channels(db, 'lowPowerColor', 'Low'),
		{ title = 'Low power', options = {
			Range(db, 'Low below %', 'lowPowerThreshold', 5, 95),
			Range(db, 'Medium below %', 'highPowerThreshold', 5, 95),
		} },
		Toggle(db, nil, 'lowPowerEnabled'),
	}, Apply)
end

local function FormEntries(choices, automatic)
	local entries = { { value = 'auto', text = 'Automatic, ' .. automatic } }
	tAppendAll(entries, choices)
	return entries
end

local function DruidBoard(ui, parent, width, spec)
	local board = ui.Board(parent, width, { title = 'Druid forms', description = spec.description })
	local picks = spec.picks
	for _, row in ipairs(DRUID_FORMS) do
		board:AddTools(row.label, nil, { {
			entries = FormEntries(spec.choices, spec.Auto(row.form)), width = SOURCE_WIDTH,
			get = function() return picks[row.form] or 'auto' end,
			set = function(value) picks[row.form] = value ~= 'auto' and value or nil end,
		} }, spec.Apply)
	end
	return board
end

local function AddPrimaryBar(board, db, Apply)
	local colorKey = BUI.Colors.PowerKey(ClassPowers.GetPrimaryPowerType())
	board:AddSwitch('Class color', function() return db.classColorPower end, function(value)
		db.classColorPower = value
		Apply()
	end, 'Color the bar by your class instead of the power type')
	board:AddTools('Bar', 'Colors and size', {
		MainColor(db, colorKey, 'barColor', 'Bar color'),
		Channels(db, 'barBgColor', 'Background', true),
		BarSize(db, 'barWidth', 'barHeight'),
	}, Apply)
	board:AddTools('Transparent bar', 'See through bar fill', {
		{ title = 'Transparent bar', options = {
			Option(db, 'Fill opacity %', 'barFillOpacity', { min = 0, max = 100, step = 5 }),
		} },
		Toggle(db, nil, 'transparentBar'),
	}, Apply)
	board:AddTools('Prediction', 'Incoming power while you cast', {
		Channels(db, 'predictionColor', 'Prediction color', true),
		OnUnlessOff(db, nil, 'showPrediction'),
	}, Apply)
	AddTicks(board, db, Apply)
	board:AddTools('Bar text', 'The value on the bar', {
		TextTool('Bar text', 'powerFont', {
			Channels(db, 'barTextColor', 'Text color'),
			Range(db, 'Text size', 'barTextSize', 8, 50),
			Inverse(db, 'Percent sign', 'hidePercentSign'),
		}, Layer(db, 'textStrata')),
		OffsetTool(db, 'barTextOffsetX', 'barTextOffsetY', Toggle(db, 'Above the bar', 'barTextAbove')),
		Inverse(db, nil, 'barHideText'),
	}, Apply)
end

local function AddPrimaryNumber(board, db, Apply)
	board:AddTools('Text', NUMBER_ABOUT, {
		TextTool('Text', 'powerFont', {
			Channels(db, 'textColor', 'Text color'),
			Range(db, 'Text size', 'textSize', 10, 50),
			Inverse(db, 'Percent sign', 'hidePercentSign'),
		}, Layer(db, 'frameStrata')),
	}, Apply)
end

local function PrimaryBoards(ui, parent, width, page)
	local db = Power.GetPrimaryDB()
	BUI.SetFactory(db, BUI.ExportImport.FactoryProfile().powerBar)
	local function Apply()
		Primary.Apply()
		RefreshPreview()
	end

	local isStacked = Container.HasMember('primary')
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Primary power',
		description = 'Whatever your spec runs on. The eye lets you drag it, right-click the bar to lock it again.',
	}))
	local tools = {
		SourceMenu(db, SourceEntries('primary', function() return POWER_NAMES[ClassPowers.GetAutoPowerType()] end)),
		UnlockEye(db, Primary),
		PowerSwitch(db, Primary.Toggle),
	}
	if not isStacked then table.insert(tools, 2, BarPlace(db, not db.barMode, 'BUI_PowerBar')) end
	board:AddTools('Primary bar', isStacked and STACKED_ABOUT or FREE_ABOUT, tools, Apply)
	board:AddSwitch('Bar instead of a number', function() return db.barMode end, function(value)
		db.barMode = value
		Apply()
		RebuildPane(page)
	end, 'Off shows the plain value as text')

	local AddLook = db.barMode and AddPrimaryBar or AddPrimaryNumber
	AddLook(board, db, Apply)
	AddLowPower(board, db, Apply)
	if not ClassPowers.IsDruid() then return { board } end
	return { board, DruidBoard(ui, parent, width, {
		description = 'Which power the primary bar shows in each form.',
		picks = db.formPowerOverrides,
		choices = DRUID_POWERS,
		Auto = function(form) return POWER_NAMES[ClassPowers.GetDruidAutoPowerForForm(form)] end,
		Apply = Apply,
	}) }
end

local function IsNumber(db, config)
	if config.mode == 'bar' then return not db[config.prefix .. 'BarMode'] end
	return db[config.prefix .. 'NumberOnly']
end

local function AddModeSwitch(board, db, config, Changed)
	local isBar = config.mode == 'bar'
	board:AddSwitch(isBar and 'Bar instead of a number' or 'Segments instead of a number', function()
		return not IsNumber(db, config)
	end, function(value)
		if isBar then
			db[config.prefix .. 'BarMode'] = value
		else
			db[config.prefix .. 'NumberOnly'] = not value
		end
		Changed()
	end, 'Off shows the plain value as text')
end

local function AddSecondaryNumber(board, db, config, Apply)
	local prefix = config.prefix
	local isStagger, isRunes = config.id == 'stagger', config.id == 'runes'
	board:AddSwitch('Class color', function() return db.useClassColor end, function(value)
		db.useClassColor = value
		Apply()
	end, 'Color the number by your class resource')

	local color = Channels(db, prefix .. 'TextColor', 'Text color', nil, function() return Secondary.GetResourceColor(config) end)
	local size = Range(db, 'Text size', isRunes and 'runeTextSize' or 'textSize', 10, 50)
	local options
	if isStagger then
		options = {
			color,
			OnUnlessOff(db, 'Show the value', 'staggerShowValue'),
			OnUnlessOff(db, 'Show the percent', 'staggerShowPercent'),
			size,
		}
	elseif config.mode == 'bar' then
		options = { color, Toggle(db, 'Show the percent', prefix .. 'ShowPercent'), size }
	elseif isRunes then
		options = { color, size, Toggle(db, 'Show the maximum', 'runeShowMax') }
	else
		options = { color, Toggle(db, 'Show the maximum', prefix .. 'ShowMax'), size }
	end
	board:AddTools('Text', isStagger and 'Size, color and font' or NUMBER_ABOUT, {
		TextTool('Text', 'secondaryPowerFont', options, Layer(db, 'textStrata')),
	}, Apply)
end

-- the number drawn on top of a bar or its segments
local function AddValueText(board, db, prefix, name, about, options, Apply)
	table.insert(options, 1, Channels(db, prefix .. 'ValueColor', 'Text color'))
	board:AddTools(name, about, {
		TextTool(name, 'secondaryPowerFont', options, Layer(db, 'textStrata')),
		OffsetTool(db, prefix .. 'ValueOffsetX', prefix .. 'ValueOffsetY'),
		Inverse(db, nil, prefix .. 'HideBarText'),
	}, Apply)
end

local function AddStagger(board, db, _, Apply)
	board:AddTools('Bar', 'Stagger colors and size', {
		Channels(db, 'staggerLightColor', 'Light, under 30%'),
		Channels(db, 'staggerModerateColor', 'Moderate, 30 to 60%'),
		Channels(db, 'staggerHeavyColor', 'Heavy, 60% and up'),
		Channels(db, 'staggerBgColor', 'Background', true),
		BarSize(db, 'staggerBarWidth', 'staggerBarHeight'),
	}, Apply)
	AddValueText(board, db, 'stagger', 'Bar text', 'The stagger value on the bar', {
		OnUnlessOff(db, 'Show the value', 'staggerShowValue'),
		OnUnlessOff(db, 'Show the percent', 'staggerShowPercent'),
		Range(db, 'Text size', 'staggerValueSize', 8, 50),
	}, Apply)
end

local function AddSecondaryBar(board, db, config, Apply)
	local prefix = config.prefix
	board:AddTools('Bar', 'Colors and size', {
		MainColor(db, BUI.Colors.ResourceKey(config), prefix .. 'Color', 'Bar color'),
		Channels(db, prefix .. 'BgColor', 'Background', true),
		BarSize(db, prefix .. 'BarWidth', prefix .. 'BarHeight'),
	}, Apply)
	AddTicks(board, db, Apply)
	AddValueText(board, db, prefix, 'Bar text', 'The value on the bar', {
		Toggle(db, 'Show the percent', prefix .. 'ShowPercent'),
		Toggle(db, 'Hide the percent sign', prefix .. 'HidePercentSign'),
		Range(db, 'Text size', prefix .. 'ValueSize', 8, 50),
	}, Apply)
end

local function SegmentSize(db, prefix, title)
	return { title = title, options = {
		Range(db, 'Width', prefix .. 'TotalWidth', 100, 400),
		Range(db, 'Height', prefix .. 'Height', 4, 30),
		Range(db, 'Spacing', prefix .. 'Spacing', 0, 20),
	} }
end

local function AddRunes(board, db, _, Apply)
	board:AddTools('Runes', 'Colors, size and spacing', {
		Channels(db, 'runeColor', 'Ready'),
		Channels(db, 'runeRechargingColor', 'Recharging'),
		Channels(db, 'runeBgColor', 'Background', true),
		SegmentSize(db, 'rune', 'Runes'),
	}, Apply)
	board:AddTools('Rune cooldown', 'Countdown on recharging runes', {
		TextTool('Rune cooldown', 'secondaryPowerFont', {
			Channels(db, 'runeCooldownColor', 'Text color'),
			Range(db, 'Text size', 'runeCooldownSize', 6, 20),
		}, Layer(db, 'textStrata')),
		Toggle(db, nil, 'showRuneCooldown'),
	}, Apply)
end

local function AddSegments(board, db, config, Apply)
	local prefix = config.prefix
	local tools = {
		MainColor(db, BUI.Colors.ResourceKey(config), prefix .. 'Color', 'Active color'),
		Channels(db, prefix .. 'BgColor', 'Background', true),
		SegmentSize(db, prefix, 'Segments'),
	}
	if config.id == 'combo' then table.insert(tools, 2, Channels(db, 'comboChargedColor', 'Charged')) end
	board:AddTools('Segments', 'Colors, size and spacing', tools, Apply)
	AddValueText(board, db, prefix, 'Count', 'The number on the segments', {
		Range(db, 'Text size', prefix .. 'CenterTextSize', 8, 50),
	}, Apply)
end

local function SecondaryLook(db, config)
	if IsNumber(db, config) then return AddSecondaryNumber end
	if config.id == 'stagger' then return AddStagger end
	if config.id == 'runes' then return AddRunes end
	return config.mode == 'bar' and AddSecondaryBar or AddSegments
end

local function DruidResource(form)
	if form == CAT_FORM then return 'Combo Points' end
	return ClassPowers.IsBalance() and 'Mana' or 'None'
end

local function ClassResource()
	for _, config in ipairs(Secondary.GetConfigsForClass()) do
		if config.check() then return config.label end
	end
end

local function SecondaryDescription(config)
	if not config then return 'Your class has no secondary resource, only a manual source shows here.' end
	return config.label .. ' and the other class resources. The eye lets you drag it, right-click the bar to lock it again.'
end

local function AddSecondarySource(board, db, config, page, Apply)
	local isStacked = Container.HasMember('secondary')
	local tools = {
		SourceMenu(db, SourceEntries('secondary', ClassResource), function()
			if db.source == PowerType.Mana then db.overrideShowPercent = true end
			RebuildPane(page)
		end),
		UnlockEye(db, Secondary, EditPreview),
		PowerSwitch(db, Secondary.Toggle),
	}
	if config and not isStacked then table.insert(tools, 2, BarPlace(db, IsNumber(db, config), 'BUI_SecondaryPower')) end
	board:AddTools('Secondary bar', isStacked and STACKED_ABOUT or FREE_ABOUT, tools, Apply)
end

local function SecondaryBoards(ui, parent, width, page)
	local db = Power.GetSecondaryDB()
	BUI.SetFactory(db, BUI.ExportImport.FactoryProfile().secondaryPower)
	local function Apply()
		Secondary.Apply()
		RefreshPreview()
	end

	local config = Secondary.GetActiveConfig() or Secondary.GetConfigsForClass()[1]
	editConfig = config
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, { title = 'Secondary power', description = SecondaryDescription(config) }))
	AddSecondarySource(board, db, config, page, Apply)
	if not config then return { board } end

	AddModeSwitch(board, db, config, function()
		Apply()
		RebuildPane(page)
	end)
	SecondaryLook(db, config)(board, db, config, Apply)
	if config.mode == 'bar' and config.id ~= 'stagger' then AddLowPower(board, db, Apply) end
	if not ClassPowers.IsDruid() then return { board } end
	return { board, DruidBoard(ui, parent, width, {
		description = 'Which resource the secondary bar shows in each form.',
		picks = db.formOverrides,
		choices = DRUID_RESOURCES,
		Auto = DruidResource,
		Apply = Apply,
	}) }
end

local function ApplyStack()
	Container.ApplyAll()
	RefreshPreview()
end

local function StackBoard(ui, parent, width, settings)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Stacking',
		description = 'Stack the power bars and your cast bar into one container that moves as a unit. The eye lets you drag it, right-click it to lock it again.',
	}))
	local frames = tFilter(BUI.C.ANCHOR_FRAMES, function(frame) return not OWN_ANCHORS[frame.tag] end, true)
	board:AddTools('Stack', 'Position, width and the gap between every bar', {
		BUI.PositionTool(settings, { frames = frames, matchWidth = true }),
		{ title = 'Stack', options = {
			Range(settings, 'Width', 'width', 60, 600),
			Range(settings, 'Gap between every bar', 'gap', -10, 40),
			Toggle(settings, 'Match member widths', 'matchWidth'),
		} },
		UnlockEye(settings, Container),
		PowerSwitch(settings, Container.SetEnabled),
	}, ApplyStack)
	return board
end

local function MemberAbout(key)
	if key == 'castbar' then return 'Your casts' end
	if key == 'primary' then return POWER_NAMES[ClassPowers.GetPrimaryPowerType()] or 'Whatever your spec runs on' end
	local config = Secondary.GetDisplayConfig()
	return config and config.label or 'Your class resource'
end

local function MemberBoard(ui, parent, width, settings, page)
	local board = BUI.ResetBoard(ui, ui.Board(parent, width, {
		title = 'Bars',
		description = 'Top to bottom, drag a row to change the order. The pin moves one bar up or down on its own, the switch takes it out of the stack.',
	}))
	local order = CopyTable(settings.order)
	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(order, index, delta, count)
		page:Resize()
	end, function()
		settings.order = CopyTable(order)
		ApplyStack()
	end)

	for _, key in ipairs(order) do
		local tools = {
			Kit.Position({ Option(settings.offsets, 'Offset', key, { min = -100, max = 100, step = 1, default = function() return 0 end }) }),
			Toggle(settings.attached, nil, key),
		}
		if key == 'castbar' then
			table.insert(tools, 1, Option(settings, nil, 'castbarMode', { entries = CASTBAR_MODES, width = CASTBAR_WIDTH }))
		end
		board:AddDragTools(MEMBER_TITLES[key], MemberAbout(key), nil, tools, ApplyStack)
	end
	return board
end

local function StackingBoards(ui, parent, width, page)
	local settings = Container.GetDB()
	BUI.SetFactory(settings, BUI.ExportImport.FactoryProfile().powerBar.stackLab)
	return { StackBoard(ui, parent, width, settings), MemberBoard(ui, parent, width, settings, page) }
end

local function CopyLabel(sources)
	for _, source in ipairs(sources) do
		if source.value == copySource then return source.text end
	end
end

local function ConfirmCopy(sources)
	Modals.Confirm({
		parent = Window().frame,
		title = 'Copy power setup',
		message = ('Overwrite the %s power setup with the one saved for %s?'):format(ScopeOwner() or 'current', CopyLabel(sources)),
		confirmText = 'Copy',
		cancelText = 'Cancel',
		onConfirm = function()
			Power.CopyFrom(copySource)
			RebuildPage()
		end,
	})
end

local function AddCopyRow(board)
	local sources = Power.ListCopySources()
	if #sources == 0 then
		board:AddRow('Copy power setup', 'Nothing to copy from yet, other specs or classes have no saved setup')
		return
	end

	if not CopyLabel(sources) then copySource = sources[1].value end
	board:AddTools('Copy power setup', 'Overwrite this setup with the one saved for another spec or class', {
		{
			entries = sources, width = COPY_WIDTH,
			get = function() return copySource end,
			set = function(value) copySource = value end,
		},
		{ text = 'Copy', onClick = function() ConfirmCopy(sources) end },
	})
end

local function ScopeBoard(ui, parent, width)
	local board = ui.Board(parent, width, { title = 'Scope', description = ScopeStatus() })
	board:AddTools('Save power settings', 'Shared across the whole profile, or a separate setup per spec or class', { {
		entries = SCOPES, width = MENU_WIDTH,
		get = Power.GetScope,
		set = function(value)
			Power.SetScope(value)
			RebuildPage()
		end,
	} })
	AddCopyRow(board)
	board:AddTools('Power and resource colors', 'Bar colors for every power type and class resource', {
		{ text = 'Open Appearance', onClick = BUI.OpenAppearance },
	})
	return board
end

local function NewFill(parent, layer)
	local fill = parent:CreateTexture(nil, layer)
	fill:SetTexture(WHITE)
	return fill
end

local function NewBlock(stage)
	return { border = NewFill(stage, 'BACKGROUND'), background = NewFill(stage, 'BORDER'), fill = NewFill(stage, 'ARTWORK') }
end

local function HideBlocks(blocks)
	for _, block in ipairs(blocks) do
		for _, region in pairs(block) do region:Hide() end
	end
end

local function PaintBlock(block, width, height, color, background, borderColor)
	block.border:SetSize(width, height)
	block.border:SetVertexColor(unpack(borderColor))
	block.background:SetPoint('CENTER', block.border)
	block.background:SetVertexColor(unpack(background))
	block.fill:SetPoint('LEFT', block.background)
	block.fill:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
	block.border:Show()
	block.background:Show()
	block.fill:Show()
end

local function WriteText(label, text, size, color, font)
	Pixel.ApplyFont(label, size, font or BUI.GetSecondaryPowerFont())
	label:SetText(text)
	label:SetTextColor(color[1], color[2], color[3], 1)
	label:Show()
end

local function PlaceText(label, card, x, y)
	label:ClearAllPoints()
	label:SetPoint('CENTER', card.stage, 'CENTER', x, y)
end

local function BuildBar(card)
	local bar = CreateFrame('Frame', nil, card.stage)
	bar:SetPoint('CENTER')
	bar.background = NewFill(bar, 'BACKGROUND')
	bar.fill = NewFill(bar, 'ARTWORK')
	bar.fill:SetPoint('TOPLEFT')
	bar.fill:SetPoint('BOTTOMLEFT')
	bar.prediction = NewFill(bar, 'ARTWORK')
	bar.prediction:SetPoint('TOPLEFT', bar.fill, 'TOPRIGHT')
	bar.prediction:SetPoint('BOTTOMLEFT', bar.fill, 'BOTTOMRIGHT')
	bar.text = bar:CreateFontString(nil, 'OVERLAY')
	bar.ticks = {}
	card.bar = bar
end

local function DrawTicks(bar, db, width, height)
	for index, percent in ipairs(db.tickMarks) do
		local tick = bar.ticks[index] or NewFill(bar, 'OVERLAY')
		bar.ticks[index] = tick
		tick:SetSize(db.tickMarkWidth, height)
		tick:SetPoint('CENTER', bar, 'LEFT', width * percent / 100, 0)
		tick:SetVertexColor(unpack(db.tickMarkColor))
		tick:Show()
	end
	for index = #db.tickMarks + 1, #bar.ticks do bar.ticks[index]:Hide() end
end

local function DrawBarText(bar, look)
	bar.text:SetShown(look.text ~= nil)
	if not look.text then return end

	WriteText(bar.text, look.text, look.textSize, look.textColor, look.font)
	bar.text:ClearAllPoints()
	if look.isTextAbove then
		bar.text:SetPoint('BOTTOM', bar, 'TOP', look.textX, 2 + look.textY)
	else
		bar.text:SetPoint('CENTER', bar, 'CENTER', look.textX, look.textY)
	end
end

local function DrawBar(card, db, look)
	local bar, color = card.bar, look.color
	local fillWidth = math.max(0.5, look.width * math.clamp(look.fraction, 0, 1))
	bar:SetSize(look.width, look.height)
	bar.fill:SetWidth(fillWidth)
	bar.fill:SetVertexColor(color[1], color[2], color[3], look.fillAlpha or 1)
	bar.background:SetVertexColor(unpack(look.background))
	bar.background:SetPoint('BOTTOMRIGHT')
	if look.fillAlpha then
		bar.background:SetPoint('TOPLEFT', bar.fill, 'TOPRIGHT')
	else
		bar.background:SetPoint('TOPLEFT')
	end

	bar.prediction:SetShown(look.prediction ~= nil)
	if look.prediction then
		bar.prediction:SetWidth(math.clamp(look.width - fillWidth, 0.5, look.width * 0.15))
		bar.prediction:SetVertexColor(unpack(look.prediction))
	end
	DrawTicks(bar, db, look.width, look.height)
	DrawBarText(bar, look)
	bar:Show()
end

local function DrawSegments(card, look, GetFill)
	local db = Power.GetSecondaryDB()
	local edge = Pixel.ClampBorder(db.borderSize)
	-- with no spacing the borders share a pixel
	local gap = look.spacing == 0 and -edge or look.spacing
	local width = math.max(edge * 2 + 1, (look.width - (look.count - 1) * look.spacing) / look.count)
	local innerWidth, innerHeight = math.max(0.5, width - edge * 2), math.max(0.5, look.height - edge * 2)
	local left = -(look.count * width + (look.count - 1) * gap) / 2
	for index = 1, look.count do
		local block = card.segments[index] or NewBlock(card.stage)
		local color, fraction = GetFill(index)
		card.segments[index] = block
		block.border:SetPoint('LEFT', card.stage, 'CENTER', left, look.y or 0)
		block.background:SetSize(innerWidth, innerHeight)
		block.fill:SetSize(math.max(0.5, innerWidth * (fraction or 1)), innerHeight)
		PaintBlock(block, width, look.height, color, look.background, db.borderColor)
		left = left + width + gap
	end
	return width
end

local function FilledUpTo(value, color)
	return function(index) return index <= value and color or NO_FILL end
end

local function LowPowerTint(db, percent, color)
	if not db.lowPowerEnabled then return color end
	if percent < db.lowPowerThreshold then return { ReadColor(db, 'lowPowerColor') } end
	if percent < db.highPowerThreshold then return { ReadColor(db, 'medPowerColor') } end
	return color
end

-- secret and empty ones get a made up value
local function KnownValue(value, max, sample)
	value, max = SafeNum(value), SafeNum(max)
	if value and max and max > 0 then return value, max end
	return sample, 100
end

local function PrimaryValue(db, powerType)
	local current, max = KnownValue(UnitPower('player', powerType), UnitPowerMax('player', powerType), 70)
	local percent = math.round(current / max * 100)
	if powerType ~= PowerType.Mana then return current / max, percent, tostring(current) end
	return current / max, percent, percent .. (db.hidePercentSign and '' or '%')
end

local function PrimaryColor(db, powerType)
	if db.classColorPower then return { BUI.Tools.GetUnitClassColor('player') } end
	local key = BUI.Colors.PowerKey(powerType)
	return key and { BUI.Colors.Get(key) } or { ReadColor(db, 'barColor') }
end

local function DrawPrimary(card)
	local db = Power.GetPrimaryDB()
	local powerType = ClassPowers.GetPrimaryPowerType()
	local fraction, percent, text = PrimaryValue(db, powerType)
	if not db.barMode then
		local color = LowPowerTint(db, percent, { ReadColor(db, 'textColor') })
		WriteText(card.number, text, db.textSize, color, BUI.GetPowerFont())
		return
	end

	DrawBar(card, db, {
		width = db.barWidth, height = db.barHeight, fraction = fraction,
		color = LowPowerTint(db, percent, PrimaryColor(db, powerType)),
		fillAlpha = db.transparentBar and db.barFillOpacity / 100 or nil,
		background = { ReadColor(db, 'barBgColor') },
		prediction = db.showPrediction and { ReadColor(db, 'predictionColor') } or nil,
		text = not db.barHideText and text or nil,
		font = BUI.GetPowerFont(), textSize = db.barTextSize, textColor = { ReadColor(db, 'barTextColor') },
		textX = db.barTextOffsetX, textY = db.barTextOffsetY, isTextAbove = db.barTextAbove,
	})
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

local function BarValue(db, config, sample)
	local value, max = LiveValue(config)
	value, max = KnownValue(value, max, sample)
	local percent = math.round(value / max * 100)
	local prefix = config.prefix
	if db[prefix .. 'ShowPercent'] then
		return value / max, percent, percent .. (db[prefix .. 'HidePercentSign'] and '' or '%')
	end
	return value / max, percent, db[prefix .. 'ShowValue'] and tostring(value) or nil
end

local function StaggerValue(db, config)
	local value, _, percent = LiveValue(config)
	value, percent = SafeNum(value) or 188, SafeNum(percent) or 25
	local text = db.staggerShowValue and tostring(value) or nil
	if db.staggerShowPercent then
		local percentText = math.round(percent) .. '%'
		text = text and ('%s (%s)'):format(text, percentText) or percentText
	end
	return percent / 100, percent, text
end

local function NumberColor(db, config)
	local red, green, blue = ReadColor(db, config.prefix .. 'TextColor')
	if db.useClassColor or not red then return { Secondary.GetResourceColor(config) } end
	return { red, green, blue }
end

local function DrawSecondaryNumber(card, db, config, text)
	WriteText(card.number, text, config.id == 'runes' and db.runeTextSize or db.textSize, NumberColor(db, config))
end

local function DrawSecondaryBar(card, db, config)
	local prefix = config.prefix
	local isStagger = config.id == 'stagger'
	local GetValue = isStagger and StaggerValue or BarValue
	local fraction, percent, text = GetValue(db, config, 70)
	if IsNumber(db, config) then return DrawSecondaryNumber(card, db, config, text or '') end

	local color = { Secondary.GetBarColor(config) }
	DrawBar(card, db, {
		width = db[prefix .. 'BarWidth'], height = db[prefix .. 'BarHeight'], fraction = fraction,
		color = isStagger and color or LowPowerTint(db, percent, color),
		background = { ReadColor(db, prefix .. 'BgColor') },
		text = not db[prefix .. 'HideBarText'] and text or nil,
		textSize = db[prefix .. 'ValueSize'], textColor = { ReadColor(db, prefix .. 'ValueColor') },
		textX = db[prefix .. 'ValueOffsetX'], textY = db[prefix .. 'ValueOffsetY'],
	})
end

local function DrawRunes(card, db, look, ready)
	local readyColor, rechargingColor = { ReadColor(db, 'runeColor') }, { ReadColor(db, 'runeRechargingColor') }
	local width = DrawSegments(card, look, function(index)
		if index <= ready then return readyColor end
		return rechargingColor, 0.55
	end)
	if not db.showRuneCooldown or ready == look.count then return end

	WriteText(card.cooldown, '3.4', db.runeCooldownSize, { ReadColor(db, 'runeCooldownColor') })
	PlaceText(card.cooldown, card, -look.width / 2 + ready * (width + look.spacing) + width / 2, 0)
end

local function DrawPoints(card, db, config, look, value)
	local isCharged = {}
	if config.id == 'combo' and config.check() then isCharged = tInvert(GetUnitChargedPowerPoints('player') or {}) end
	local GetFill = FilledUpTo(value, { Secondary.GetBarColor(config) })
	local chargedColor = { ReadColor(db, 'comboChargedColor') }
	DrawSegments(card, look, function(index)
		return index <= value and isCharged[index] and chargedColor or GetFill(index)
	end)

	local prefix = config.prefix
	if db[prefix .. 'HideBarText'] then return end
	WriteText(card.count, value, db[prefix .. 'CenterTextSize'], { ReadColor(db, prefix .. 'ValueColor') })
	PlaceText(card.count, card, db[prefix .. 'ValueOffsetX'], db[prefix .. 'ValueOffsetY'])
end

local function SegmentLook(db, prefix, count)
	return {
		count = count,
		width = db[prefix .. 'TotalWidth'],
		height = db[prefix .. 'Height'],
		spacing = db[prefix .. 'Spacing'],
		background = { ReadColor(db, prefix .. 'BgColor') },
	}
end

local function DrawSecondaryPoints(card, db, config)
	local prefix = config.prefix
	local value, max = PointValue(config)
	if IsNumber(db, config) then
		return DrawSecondaryNumber(card, db, config, db[prefix .. 'ShowMax'] and value .. '/' .. max or value)
	end

	local look = SegmentLook(db, prefix, max)
	if config.id == 'runes' then return DrawRunes(card, db, look, value) end
	DrawPoints(card, db, config, look, value)
end

local function DrawSecondary(card)
	local db = Power.GetSecondaryDB()
	local config = Secondary.GetActiveConfig()
	if editConfig and editConfig.id == Secondary.GetEditPreview() then config = editConfig end
	if not config or db.source == 'none' then return WriteText(card.number, 'No secondary power', 16, GREY) end
	if config.mode == 'bar' then return DrawSecondaryBar(card, db, config) end
	DrawSecondaryPoints(card, db, config)
end

-- the stack draws every background solid
local function Solid(red, green, blue)
	return { red, green, blue, 1 }
end

local function CastbarMember()
	local settings = BUI.CastBar.GetSettings('player')
	if not settings.enabled then return nil end
	local color = settings.useClassColor and { BUI.Tools.GetUnitClassColor('player') } or { BUI.UnpackColor(settings.barColor) }
	return {
		width = settings.width, height = settings.height, fraction = 0.55,
		color = color, background = { BUI.UnpackColor(settings.bgColor) }, text = 'Cast',
	}
end

local function PrimaryMember()
	local db = Power.GetPrimaryDB()
	if not db.enabled or db.source == 'none' or ClassPowers.IsPrimaryHiddenForForm() then return nil end

	local powerType = ClassPowers.GetPrimaryPowerType()
	local fraction, _, text = PrimaryValue(db, powerType)
	local font = BUI.GetPowerFont()
	if not db.barMode then
		return { isNumber = true, height = db.textSize, color = { ReadColor(db, 'textColor') }, text = text, font = font }
	end
	return {
		width = db.barWidth, height = db.barHeight, fraction = fraction,
		color = PrimaryColor(db, powerType), background = Solid(ReadColor(db, 'barBgColor')), text = text, font = font,
	}
end

local function SecondaryMember()
	local db = Power.GetSecondaryDB()
	if not db.enabled or not Secondary.HasSecondary() then return nil end

	local config = Secondary.GetDisplayConfig()
	local prefix = config.prefix
	if IsNumber(db, config) then
		return {
			isNumber = true, height = config.id == 'runes' and db.runeTextSize or db.textSize,
			color = NumberColor(db, config), text = SafeNum((LiveValue(config))) or 3,
		}
	end

	local color = { Secondary.GetBarColor(config) }
	local background = Solid(ReadColor(db, prefix .. 'BgColor'))
	if config.mode == 'bar' then
		local fraction, _, text = BarValue(db, config, 60)
		return {
			width = db[prefix .. 'BarWidth'], height = db[prefix .. 'BarHeight'], fraction = fraction,
			color = color, background = background, text = text,
		}
	end

	local value, max = PointValue(config)
	local member = SegmentLook(db, prefix, max)
	member.value, member.color, member.background = value, color, background
	return member
end

local MEMBERS = { primary = PrimaryMember, secondary = SecondaryMember, castbar = CastbarMember }

local function DrawMemberBar(card, block, member)
	local edge = Pixel.Scale(1)
	local innerWidth, innerHeight = member.width - 2 * edge, member.height - 2 * edge
	block.border:SetPoint('CENTER', card.stage, 'CENTER', 0, member.y)
	block.background:SetSize(innerWidth, innerHeight)
	block.fill:SetSize(math.max(1, innerWidth * math.min(1, member.fraction)), innerHeight)
	PaintBlock(block, member.width, member.height, member.color, member.background, BLACK)
	WriteText(block.text, member.text or '', STACK_TEXT, WHITE_TEXT, member.font)
end

local function DrawMember(card, index, member)
	if member.count then
		DrawSegments(card, member, FilledUpTo(member.value, member.color))
		WriteText(card.count, member.value, STACK_TEXT, WHITE_TEXT)
		PlaceText(card.count, card, 0, member.y)
		return
	end

	local block = card.members[index]
	if not block then
		block = NewBlock(card.stage)
		block.text = card.stage:CreateFontString(nil, 'OVERLAY')
		card.members[index] = block
	end
	PlaceText(block.text, card, 0, member.y)
	if member.isNumber then return WriteText(block.text, member.text, member.height, member.color, member.font) end
	DrawMemberBar(card, block, member)
end

local function DrawStack(card)
	local settings = Container.GetDB()
	local members, height = {}, -settings.gap
	for _, key in ipairs(settings.order) do
		local member = settings.attached[key] and MEMBERS[key]()
		if member then
			if settings.matchWidth then member.width = settings.width end
			member.offset = settings.offsets[key]
			height = height + member.height + settings.gap
			members[#members + 1] = member
		end
	end
	if #members == 0 then return WriteText(card.number, 'Nothing attached to the stack', 16, GREY) end

	local top = height / 2
	for index, member in ipairs(members) do
		member.y = top - member.height / 2 + member.offset
		DrawMember(card, index, member)
		top = top - member.height - settings.gap
	end
end

local function UpdatePreview(card)
	card.bar:Hide()
	card.number:Hide()
	card.count:Hide()
	card.cooldown:Hide()
	HideBlocks(card.segments)
	HideBlocks(card.members)
	if selected == 'secondary' then return DrawSecondary(card) end
	if selected ~= 'primary' and Container.IsEnabled() then return DrawStack(card) end
	DrawPrimary(card)
end

local function BuildPreview(card)
	card.Update = UpdatePreview
	card.segments, card.members = {}, {}
	card.stage = CreateFrame('Frame', nil, card)
	card.stage:SetAllPoints()
	card.stage:SetClipsChildren(true)
	BuildBar(card)
	card.number = card.stage:CreateFontString(nil, 'OVERLAY')
	card.number:SetPoint('CENTER')
	card.count = card.stage:CreateFontString(nil, 'OVERLAY')
	card.cooldown = card.stage:CreateFontString(nil, 'OVERLAY')

	local QueueUpdate = BUI.Dispatcher.New(function()
		if card:IsVisible() then card:Update() end
	end)
	card:HookScript('OnShow', function()
		for _, event in ipairs(PREVIEW_EVENTS) do Events:RegisterUnit(event, 'player', EVENT_KEY, QueueUpdate) end
		Events:Register('RUNE_POWER_UPDATE', EVENT_KEY, QueueUpdate)
		QueueUpdate()
	end)
	card:HookScript('OnHide', function() Events:UnregisterAll(EVENT_KEY) end)
	return card
end

local function Panes(ui, _, parent, width, item, page)
	if item.id == 'primary' then return PrimaryBoards(ui, parent, width, page) end
	if item.id == 'secondary' then return SecondaryBoards(ui, parent, width, page) end
	if item.id == 'stacking' then return StackingBoards(ui, parent, width, page) end
	return { ScopeBoard(ui, parent, width) }
end

local RAIL_GROUPS = {
	{ title = 'Settings', items = {
		{ id = 'scope', label = 'Scope', icon = 'profile', count = function() return SCOPE_TAGS[Power.GetScope()] end },
	} },
	{ title = 'Bars', items = {
		{ id = 'primary', label = 'Primary', icon = 'power' },
		{ id = 'secondary', label = 'Secondary', icon = 'more' },
	} },
	{ title = 'Layout', items = {
		{ id = 'stacking', label = 'Stacking', icon = 'order' },
	} },
}

local function BuildPage(pageFrame)
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	local page = Layout.Page(pageFrame, PAGE_WIDTH)
	local isEnabled = BUI.IsModuleEnabled('power')
	local rail = Layout.RailPage(page:GetTab(1), { window = Window() }, {
		title = 'Power',
		placeholder = 'Search power settings...',
		tabs = { 'primary', 'secondary', 'stacking' },
		disabled = function() return not isEnabled end,
		tools = { {
			icon = 'enable', tooltip = 'Turn the power module on or off, needs a reload',
			get = function() return BUI.IsModuleEnabled('power') end,
			set = function(value) BUI.ModulesPage.ConfirmReload('power', value, Repaint) end,
		} },
		preview = { height = PREVIEW_HEIGHT, build = function(card) preview = BuildPreview(card) end },
		rail = { groups = RAIL_GROUPS, selected = selected },
		build = Panes,
	})
	hooksecurefunc(rail, 'Select', function(_, id)
		selected = id
		EditPreview()
		Repaint()
		RefreshPreview()
	end)
	pageFrame._page = rail.adapter
	for _, key in ipairs({ 'powerBar', 'secondaryPower', 'powerStack' }) do BUI.OnModuleChange(key, Repaint) end
	EditPreview()
	RefreshPreview()
	page:AutoRefresh()
end

-- nothing stays unlocked once you leave
local function LockAll()
	Secondary.SetEditPreview(nil)
	if not Container.GetDB().locked then Container.SetLocked(true) end
	if not Power.GetPrimaryDB().locked then Primary.SetLocked(true) end
	if not Power.GetSecondaryDB().locked then Secondary.SetLocked(true) end
end

BUI.PageEngine.RegisterPage('power', {
	title = 'Power',
	buttonText = 'Power',
	icon = 'power',
	OnBuild = BuildPage,
	OnHide = LockAll,
})
