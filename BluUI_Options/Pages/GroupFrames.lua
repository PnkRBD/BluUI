local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout = BUILib.Layout
local AuraLists = BUI.AuraLists
local GroupFrames = BUI.GroupFrames
local Shared = BUI.UnitFramesPage
local Kit = BUI.OptionsKit
local Option, Toggle, Color, Menu, Eye = Kit.Option, Kit.Toggle, Kit.Color, Kit.Menu, Kit.Eye
local Offset = Shared.Offset

local WIDE_MENU = 200
local TEXT_RANGE = 100
local ICON_RANGE = 80
local AURA_RANGE = 200
local POSITION_RANGE = 2000
local HOT_INPUT_WIDTH = 220
local HOT_STYLE_WIDTH = 110
local PARTY_FIELDS = { posX = 'x', posY = 'y' }
local ALPHA = { min = 0.1, max = 1, step = 0.05 }
local GAP = { min = 0, max = 40, step = 1 }
local POWER_HEIGHT = { min = 0, max = 16, step = 1 }
local THICKNESS = { min = 1, max = 6, step = 1 }

local OUTLINES = {
	{ value = '', text = 'None' },
	{ value = 'OUTLINE', text = 'Outline' },
	{ value = 'THICKOUTLINE', text = 'Thick outline' },
	{ value = 'MONOCHROME', text = 'Monochrome' },
}
local HP_FORMATS = {
	{ value = '[blu:hppct]', text = 'Percent, 60%' },
	{ value = '[blu:hp]', text = 'Current, 45k' },
	{ value = '[blu:hp]/[blu:hpmax]', text = 'Current and max, 45k/75k' },
	{ value = '[blu:hpmissing]', text = 'Missing, 30k' },
	{ value = '[blu:absorb]', text = 'Absorb shield, 30k' },
	{ value = '[blu:hp] [blu:absorb]', text = 'Health and absorb' },
}
local POWER_FORMATS = {
	{ value = '[blu:pwr]', text = 'Current, 45k' },
	{ value = '[blu:pwrpct]', text = 'Percent, 60%' },
	{ value = '[blu:pwr]/[blu:pwrmax]', text = 'Current and max, 45k/75k' },
}
local GROWTHS = {
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'UP', text = 'Up' },
	{ value = 'DOWN', text = 'Down' },
}
local FILL_DIRECTIONS = {
	{ value = 'RIGHT', text = 'Left to right' },
	{ value = 'LEFT', text = 'Right to left' },
	{ value = 'UP', text = 'Bottom to top' },
	{ value = 'DOWN', text = 'Top to bottom' },
}
local DISPEL_MODES = {
	{ value = 'off', text = 'Off' },
	{ value = 'bar', text = 'Tint the whole bar' },
	{ value = 'top', text = 'Fade from the top' },
	{ value = 'bottom', text = 'Fade from the bottom' },
}
local DISPEL_SOURCES = {
	{ value = 'mine', text = 'Dispellable by me' },
	{ value = 'all', text = 'All magic, curse, disease and poison' },
}
local CLICK_MODES = {
	{ value = 'down', text = 'On key down' },
	{ value = 'up', text = 'On key up' },
	{ value = 'both', text = 'Both' },
}
local SORT_BYS = {
	{ value = 'GROUP', text = 'Party slot' },
	{ value = 'ASSIGNEDROLE', text = 'Role' },
	{ value = 'CLASS', text = 'Class' },
}
local ROLE_ORDERS = {
	{ value = 'TANK,HEALER,DAMAGER', text = 'Tank, healer, damage' },
	{ value = 'HEALER,TANK,DAMAGER', text = 'Healer, tank, damage' },
	{ value = 'TANK,DAMAGER,HEALER', text = 'Tank, damage, healer' },
	{ value = 'HEALER,DAMAGER,TANK', text = 'Healer, damage, tank' },
	{ value = 'DAMAGER,TANK,HEALER', text = 'Damage, tank, healer' },
	{ value = 'DAMAGER,HEALER,TANK', text = 'Damage, healer, tank' },
}
local CLASS_ORDERS = {
	{ value = 'DEATHKNIGHT,DEMONHUNTER,DRUID,EVOKER,HUNTER,MAGE,MONK,PALADIN,PRIEST,ROGUE,SHAMAN,WARLOCK,WARRIOR', text = 'Alphabetical' },
	{ value = 'DEATHKNIGHT,PALADIN,WARRIOR,HUNTER,SHAMAN,EVOKER,DEMONHUNTER,DRUID,MONK,ROGUE,MAGE,PRIEST,WARLOCK', text = 'Plate, mail, leather, cloth' },
	{ value = 'MAGE,PRIEST,WARLOCK,DEMONHUNTER,DRUID,MONK,ROGUE,HUNTER,SHAMAN,EVOKER,DEATHKNIGHT,PALADIN,WARRIOR', text = 'Cloth, leather, mail, plate' },
}
local ROLE_ICONS = {
	{ value = 'all', text = 'Everyone' },
	{ value = 'tank', text = 'Tanks only' },
	{ value = 'healer', text = 'Healers only' },
	{ value = 'tankhealer', text = 'Tanks and healers' },
}
local RAID_LAYOUTS = {
	{ value = 'GROUPS', text = 'By raid group' },
	{ value = 'ROLE', text = 'One list by role' },
	{ value = 'CLASS', text = 'One list by class' },
	{ value = 'NAME', text = 'One list by name' },
}
local RAID_GROUPS = { { value = 'off', text = 'Hidden in a raid' } }
for group = 1, 8 do table.insert(RAID_GROUPS, { value = tostring(group), text = 'Shown as raid group ' .. group }) end
local INDICATORS = {
	{ key = 'roleIcon', kind = 'role', label = 'Role icon' },
	{ key = 'leaderIcon', kind = 'leader', label = 'Leader and assist' },
	{ key = 'raidTargetIcon', kind = 'raidTarget', label = 'Raid marker' },
	{ key = 'resurrectIcon', kind = 'resurrect', label = 'Resurrect' },
	{ key = 'summonIcon', kind = 'summon', label = 'Summon' },
	{ key = 'readyCheckIcon', kind = 'readyCheck', label = 'Ready check' },
	{ key = 'combatIcon', kind = 'combat', label = 'Combat' },
}
local ABSORBS = {
	{ key = 'absorb', title = 'Damage absorb', description = 'Shield bar layered on the health bar' },
	{ key = 'healAbsorb', title = 'Heal absorb', description = 'Incoming heal absorbs shown against health' },
}
local BORDERS = {
	{ key = 'targetBorder', title = 'Target border', description = 'Outline on your current target' },
	{ key = 'mouseoverBorder', title = 'Mouseover border', description = 'Outline on the hovered frame' },
}
local AURA_KINDS = {
	{ key = 'buffs', polarity = 'HELPFUL', title = 'Buffs', description = 'Helpful auras on each member' },
	{ key = 'debuffs', polarity = 'HARMFUL', title = 'Debuffs', description = 'Harmful auras on each member' },
	{ key = 'bigDef', polarity = 'HELPFUL', title = 'Defensives', description = 'Major defensive cooldowns' },
	{ key = 'crowdControl', polarity = 'HARMFUL', title = 'Crowd control', description = 'Stuns, fears and other loss of control' },
}
local HOT_SECTIONS = { { key = 'party', label = 'Party' }, { key = 'raid', label = 'Raid' } }
local HOT_STYLES = { { value = 'square', text = 'Square' }, { value = 'icon', text = 'Icon' } }

local fonts, textures, moduleLoaded
local hotSpec

local function Settings()
	return BUI.GetDB().groupFrames
end

local function IsOn()
	return moduleLoaded and Settings().enabled == true
end

local function Refresher(key)
	return function()
		GroupFrames.Refresh(key)
		Shared.RefreshPreview()
		if key == 'raid' then BUI.UnitFrames.RefreshLifeVisuals() end
	end
end

local function Recolorer(key)
	return function()
		GroupFrames.RefreshColors()
		Shared.RefreshPreview()
		if key == 'raid' then BUI.UnitFrames.RefreshLifeVisuals() end
	end
end

local function AddSwitch(board, db, key, label, tip, apply)
	local option = Toggle(db, label, key, { onChange = apply })
	board:AddSwitch(label, option.get, option.set, tip)
end

local function PositionTool(section, key)
	if key == 'party' then
		return BUI.PositionTool(section, {
			selfTag = 'BUI_GroupParty', fields = PARTY_FIELDS, noCenter = true, matchWidth = true,
			rangeX = POSITION_RANGE, rangeY = POSITION_RANGE,
		})
	end
	return Kit.Position({
		Offset(section, 'Horizontal', 'x', POSITION_RANGE),
		Offset(section, 'Vertical', 'y', POSITION_RANGE),
	})
end

local function AddMainRow(board, section, key, title, Refresh)
	board:AddTools(title, 'On or off, unlock to drag, and position', {
		PositionTool(section, key),
		Eye('Unlock the frames to drag them, right-click them to lock', function() return GroupFrames.IsMoverUnlocked(key) end, function(value)
			GroupFrames.SetMoverUnlocked(key, value)
		end),
		Toggle(section, nil, 'enabled'),
	}, Refresh)
end

local function AddPowerRow(board, section, Refresh)
	board:AddTools('Power bar', 'Resource bar under the health bar', {
		{ icon = 'resize', title = 'Power bar', options = {
			Option(section, 'Bar height', 'powerHeight', POWER_HEIGHT),
			Toggle(section, 'Mana on healers only', 'healerOnlyPower'),
		} },
		Toggle(section, nil, 'showPower'),
	}, Refresh)
end

local function SizeOptions(section)
	return {
		Option(section, 'Width', 'width', { min = 50, max = 300, step = 1 }),
		Option(section, 'Height', 'height', { min = 18, max = 80, step = 1 }),
		Option(section, 'Frame spacing', 'spacing', GAP),
	}
end

local function PartyBoard(ui, parent, width)
	local section, Refresh = Settings().party, Refresher('party')
	local board = ui.Board(parent, width, {
		title = 'Party frames',
		description = 'Compact party frames with auras, dispels and indicators. The eye shows and unlocks them, drag them into place and right-click to lock.',
	})
	AddMainRow(board, section, 'party', 'Party frames', Refresh)
	board:AddTools('Sorting', 'How party members are ordered', {
		Menu(section, 'sortBy', SORT_BYS),
		{ title = 'Sorting', options = {
			Option(section, 'Role order', 'roleOrder', { entries = ROLE_ORDERS }),
			Option(section, 'Class order', 'classOrder', { entries = CLASS_ORDERS }),
		} },
	}, Refresh)
	board:AddTools('Visibility', 'When the party frames show', {
		Menu(section, 'raidGroup', RAID_GROUPS, WIDE_MENU),
		{ title = 'Visibility', options = {
			Toggle(section, 'Show yourself in the party', 'showPlayer'),
			Toggle(section, 'Show while solo', 'showSolo'),
		} },
	}, Refresh)
	board:AddTools('Layout', 'Growth, size and spacing', {
		Menu(section, 'growDirection', GROWTHS),
		{ icon = 'resize', title = 'Size', options = SizeOptions(section) },
	}, Refresh)
	AddPowerRow(board, section, Refresh)
	return board
end

local function RaidLayoutMenu(section)
	return {
		entries = RAID_LAYOUTS, width = WIDE_MENU,
		get = function() return section.raidWideSorting and section.wideSortBy or 'GROUPS' end,
		set = function(value)
			section.raidWideSorting = value ~= 'GROUPS'
			if section.raidWideSorting then section.wideSortBy = value end
		end,
	}
end

local function AddLargeRaidRow(board, large, Refresh)
	board:AddTools('Large raid layout', 'Different sizing once the raid grows', {
		{ title = 'Large raid', options = {
			Option(large, 'Switch at raid size', 'threshold', { min = 11, max = 40, step = 1 }),
			Option(large, 'Width', 'width', { min = 40, max = 300, step = 1 }),
			Option(large, 'Height', 'height', { min = 14, max = 80, step = 1 }),
			Option(large, 'Power height', 'powerHeight', POWER_HEIGHT),
			Option(large, 'Frame spacing', 'spacing', GAP),
			Option(large, 'Group spacing', 'groupSpacing', GAP),
			Option(large, 'Groups per row', 'groupsPerRow', { min = 1, max = 8, step = 1 }),
		} },
		Toggle(large, nil, 'enabled'),
	}, Refresh)
end

local function RaidBoard(ui, parent, width)
	local section, Refresh = Settings().raid, Refresher('raid')
	local board = ui.Board(parent, width, {
		title = 'Raid frames',
		description = 'Group based raid frames for 10 to 40 players. The eye shows and unlocks them, drag them into place and right-click to lock.',
	})
	AddMainRow(board, section, 'raid', 'Raid frames', Refresh)
	board:AddTools('Role icons', 'Who gets a tank, healer or damage icon', { Menu(section, 'roleIconFilter', ROLE_ICONS) }, Refresh)
	AddSwitch(board, section, 'clampGroups', 'Fit groups to the instance', 'Skip groups past the instance size cap', Refresh)
	board:AddTools('Sorting', 'A grouped grid, or one list sorted across the raid', {
		RaidLayoutMenu(section),
		{ title = 'Sorting', options = {
			Option(section, 'Role order', 'roleOrder', { entries = ROLE_ORDERS }),
			Option(section, 'Class order', 'classOrder', { entries = CLASS_ORDERS }),
			Option(section, 'Units per column', 'wideUnitsPerColumn', { min = 5, max = 40, step = 5 }),
		} },
	}, Refresh)
	AddLargeRaidRow(board, section.large, Refresh)

	local sizing = SizeOptions(section)
	table.insert(sizing, Option(section, 'Group spacing', 'groupSpacing', GAP))
	table.insert(sizing, Option(section, 'Groups per row', 'groupsPerRow', { min = 1, max = 8, step = 1 }))
	board:AddTools('Layout', 'Size, spacing and growth', {
		{ icon = 'resize', title = 'Size', options = sizing },
		{ title = 'Layout', options = {
			Toggle(section, 'Vertical layout', 'vertical'),
			Toggle(section, 'Grow upward', 'growUp'),
		} },
	}, Refresh)
	AddPowerRow(board, section, Refresh)
	return board
end

local function AddAbsorbRow(board, settings, absorb, Recolor)
	board:AddTools(absorb.title, absorb.description, {
		Color(settings, 'Bar color', 'color'),
		{ title = absorb.title, options = {
			Option(settings, 'Texture', 'texture', { entries = Shared.ABSORB_TEXTURES }),
			Option(settings, 'Direction', 'direction', { entries = Shared.ABSORB_DIRECTIONS }),
		} },
		Toggle(settings, nil, 'enabled'),
	}, Recolor)
end

local function AddBorderRow(board, settings, title, description, Recolor, extra)
	board:AddTools(title, description, {
		Color(settings, 'Border color', 'color'),
		{ title = title, options = { Option(settings, 'Thickness', 'thickness', THICKNESS), extra } },
		Toggle(settings, nil, 'enabled'),
	}, Recolor)
end

local function LookBoard(ui, parent, width, key)
	local section, Recolor = Settings()[key], Recolorer(key)
	local board = ui.Board(parent, width, {
		title = 'Appearance',
		description = 'Colors, absorbs and the borders that mark your target and mouseover.',
	})
	board:AddTools('Health bar', 'Fill direction and texture', {
		Menu(section, 'fillDirection', FILL_DIRECTIONS),
		Menu(section, 'statusbarTexture', textures, WIDE_MENU),
	}, Refresher(key))
	board:AddTools('Health and colors', 'Bar, border and background colors', {
		Color(section, 'Health', 'healthColor'),
		Color(section, 'Border', 'borderColor'),
		Color(section, 'Background', 'bgColor'),
		Color(section, 'Dead background', 'deadBackgroundColor'),
		{ title = 'Health and colors', options = {
			Toggle(section, 'Class color the health', 'useClassColor'),
			Toggle(section, 'Class color the names', 'classColorNames'),
			Toggle(section, 'Class color the background', 'classColorBackground'),
			Toggle(section, 'Transparent health', 'transparentHealth'),
			Toggle(section, 'Color the background when dead', 'deadBackground'),
			Option(section, 'Health fill opacity %', 'healthOpacity', { min = 0, max = 100, step = 1 }),
		} },
	}, Recolor)
	for _, absorb in ipairs(ABSORBS) do AddAbsorbRow(board, section[absorb.key], absorb, Recolor) end
	for _, border in ipairs(BORDERS) do AddBorderRow(board, section[border.key], border.title, border.description, Recolor) end
	if key == 'party' then
		local onlyTanks = Toggle(section.aggroBorder, 'Only as tank or healer', 'tankOrHealerOnly')
		AddBorderRow(board, section.aggroBorder, 'Aggro border', 'Outline on members the enemies are hitting', Recolor, onlyTanks)
	end
	return board
end

local function TextTool(text, extra)
	local options = {
		Option(text, 'Size', 'size', { min = 6, max = 28, step = 1 }),
		Option(text, 'Outline', 'outline', { entries = OUTLINES }),
		Option(text, 'Anchor', 'anchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Offset(text, 'Horizontal', 'offsetX', TEXT_RANGE),
		Offset(text, 'Vertical', 'offsetY', TEXT_RANGE),
	}
	tAppendAll(options, extra)
	return { icon = 'text', title = 'Text', options = options }
end

local function KeystoneTool(text)
	return { icon = 'text', title = 'Text', options = {
		Option(text, 'Size', 'size', { min = 6, max = 28, step = 1 }),
		Option(text, 'Anchor', 'anchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Offset(text, 'Horizontal', 'offsetX', TEXT_RANGE),
		Offset(text, 'Vertical', 'offsetY', TEXT_RANGE),
		Color(text, 'Key color', 'color'),
	} }
end

local function ValueTool(text)
	return TextTool(text, { Color(text, 'Text color', 'color'), Toggle(text, 'Class color', 'classColor') })
end

local function TextBoard(ui, parent, width, key)
	local section, Refresh, Recolor = Settings()[key], Refresher(key), Recolorer(key)
	local function RefreshBoth()
		Refresh()
		Recolor()
	end

	local board = ui.Board(parent, width, { title = 'Text', description = 'Names, values and status labels on the frames.' })
	board:AddTools('Font', 'Shared by all text on the frames', { Menu(section, 'font', fonts, WIDE_MENU) }, Refresh)
	board:AddTools('Name', nil, {
		TextTool(section.name, {
			Color(section.name, 'Name color', 'color'),
			Option(section, 'Max letters, 0 for all', 'nameMaxLength', { min = 0, max = 20, step = 1 }),
		}),
		Toggle(section, nil, 'showName'),
	}, Refresh)
	board:AddTools('Health text', nil, {
		Color(section, 'Absorb color', 'absorbColor'),
		Menu(section.hpText, 'format', HP_FORMATS, WIDE_MENU),
		ValueTool(section.hpText),
		Toggle(section, nil, 'showHpText'),
	}, RefreshBoth)
	board:AddTools('Power text', nil, {
		Menu(section.pwrText, 'format', POWER_FORMATS, WIDE_MENU),
		ValueTool(section.pwrText),
		Toggle(section, nil, 'showPwrText'),
	}, RefreshBoth)
	board:AddTools('Status text', 'Dead, ghost, offline, AFK and DND labels. The colors live on the Unit Frames Appearance pane.', {
		TextTool(section.statusText, {}),
		Toggle(section, nil, 'showStatusText'),
	}, Refresh)
	if key == 'party' then
		board:AddTools('Mythic+ key', 'Party keystones, hidden once a run starts', {
			KeystoneTool(section.keystone),
			Toggle(section, nil, 'showKeystone'),
		}, Refresh)
	end
	return board
end

-- anchorPoint and relativePoint are saved apart, the menu only knows the pair
local PLACEMENT_BY_POINTS = {}
for _, item in ipairs(BUI.C.TEXT_PLACEMENT_OPTIONS) do
	local point, relativePoint = BUI.Tools.ResolvePlacement(item.value)
	PLACEMENT_BY_POINTS[point .. ':' .. relativePoint] = item.value
end

local function IsOutside(settings)
	return settings.anchorPoint ~= settings.relativePoint
end

local function PlacementOf(settings)
	return PLACEMENT_BY_POINTS[settings.anchorPoint .. ':' .. settings.relativePoint]
end

local function PlacementOption(settings)
	return {
		label = 'Anchor', entries = BUI.C.TEXT_PLACEMENT_OPTIONS,
		get = function() return PlacementOf(settings) end,
		default = function() return PlacementOf(BUI.FactoryOf(settings)) end,
		set = function(value)
			local wasOutside = IsOutside(settings)
			settings.anchorPoint, settings.relativePoint = BUI.Tools.ResolvePlacement(value)
			if IsOutside(settings) == wasOutside then return end

			-- outside starts at the shipped gap, inside at 0
			local factory = not wasOutside and BUI.FactoryOf(settings)
			settings.offsetX = factory and factory.offsetX or 0
			settings.offsetY = factory and factory.offsetY or 0
		end,
	}
end

-- anchor first, it moves the offsets
local function AuraIconOptions(settings)
	return {
		PlacementOption(settings),
		Option(settings, 'Grow', 'growDirection', { entries = GROWTHS }),
		Offset(settings, 'Horizontal', 'offsetX', AURA_RANGE),
		Offset(settings, 'Vertical', 'offsetY', AURA_RANGE),
		Option(settings, 'Icon size', 'size', { min = 10, max = 48, step = 1 }),
		Option(settings, 'Icon spacing', 'spacing', { min = 0, max = 10, step = 1 }),
		Option(settings, 'Per row', 'perRow', { min = 1, max = 20, step = 1 }),
		Option(settings, 'Row spacing', 'rowSpacing', { min = 0, max = 10, step = 1 }),
		Option(settings, 'Max of each kind', 'max', { min = 1, max = 20, step = 1 }),
		Option(settings, 'Hide longer than', 'maxDuration', { entries = AuraLists.MAX_DURATIONS }),
	}
end

local function AuraTextOptions(settings)
	return {
		Option(settings, 'Sort by', 'sortMethod', { entries = BUI.AuraEngine.SortMethodItems() }),
		Option(settings, 'Stack size', 'stackSize', { min = 6, max = 24, step = 1 }),
		Option(settings, 'Stack position', 'stackPos', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Offset(settings, 'Stack horizontal', 'stackOffsetX', TEXT_RANGE),
		Offset(settings, 'Stack vertical', 'stackOffsetY', TEXT_RANGE),
		Toggle(settings, 'Show timer', 'showTimer'),
		Option(settings, 'Cooldown size', 'cdSize', { min = 6, max = 24, step = 1 }),
		Option(settings, 'Cooldown position', 'cdPos', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Offset(settings, 'Cooldown horizontal', 'cdOffsetX', TEXT_RANGE),
		Offset(settings, 'Cooldown vertical', 'cdOffsetY', TEXT_RANGE),
		Toggle(settings, 'Decimals', 'showCooldownDecimals'),
		Option(settings, 'Decimals under seconds', 'cooldownDecimalThreshold', { min = 1, max = 30, step = 1 }),
	}
end

local function AddAuraRow(ui, board, key, kind, Refresh)
	local settings = Settings()[key][kind.key]
	local title = ('%s %s'):format(key == 'party' and 'Party' or 'Raid', kind.title:lower())
	local function ShowHidden() Shared.ShowHidden(kind.polarity) end

	local tools = {
		AuraLists.Placement(ui, { title = title, options = AuraIconOptions(settings), onChanged = Refresh, onOpen = ShowHidden }),
		{ icon = 'text', title = kind.title, options = AuraTextOptions(settings) },
		Eye('Show sample icons on the frames', function() return GroupFrames.IsAuraPreviewing(key, kind.key) end, function(value)
			GroupFrames.PreviewAuraKind(key, kind.key, value)
		end),
		Toggle(settings, nil, 'enabled'),
	}
	local filter = AuraLists.Rules(ui, {
		title = title,
		row = kind.key,
		polarity = kind.polarity,
		settings = settings,
		key = 'rules',
		getRules = function() return GroupFrames.ContainerRules(settings, kind.key) end,
		onChanged = Refresh,
		onOpen = ShowHidden,
	})
	if filter then table.insert(tools, filter) end
	board:AddTools(kind.title, kind.description, tools, Refresh)
end

local function AuraBoard(ui, parent, width, key)
	local function Refresh()
		GroupFrames.Refresh(key, true)
		Shared.RefreshPreview()
	end

	local board = ui.Board(parent, width, {
		title = 'Auras',
		description = 'The filter icon picks what shows, the cog is where it shows. The eye puts sample icons on the real frames.',
	})
	for _, kind in ipairs(AURA_KINDS) do AddAuraRow(ui, board, key, kind, Refresh) end
	return board
end

local function SetDispelMode(border, value)
	local isOn = value ~= 'off'
	if border.matchPlayer then
		local player = BUI.GetDB().unitFrames.player
		player.debuffHighlightBar = isOn
		if isOn then player.debuffHighlightStyle = value end
		BUI.UnitFrames:Refresh()
		return
	end
	border.tintBar = isOn
	if isOn then border.tintStyle = value end
end

local function DispelModeMenu(section)
	return {
		entries = DISPEL_MODES,
		get = function()
			local isTinted, style = GroupFrames.DispelLook(section)
			return isTinted and style or 'off'
		end,
		set = function(value) SetDispelMode(section.dispelBorder, value) end,
	}
end

local function DispelOptions(border, badge)
	return {
		Toggle(border, 'Match the player frame', 'matchPlayer'),
		Option(border, 'Trigger', 'source', { entries = DISPEL_SOURCES, separator = true }),
		Toggle(border, 'Dispel icon', 'showBadge'),
		Option(badge, 'Icon size', 'size', { min = 10, max = 48, step = 1 }),
		Option(badge, 'Icon anchor', 'anchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Offset(badge, 'Icon horizontal', 'offsetX', AURA_RANGE),
		Offset(badge, 'Icon vertical', 'offsetY', AURA_RANGE),
		Option(BUI.GetDB().unitFrames, 'Bar tint opacity %', 'dispelOpacity', {
			min = 0, max = 100, step = 5, separator = true,
			onChange = function() BUI.UnitFrames:Refresh() end,
		}),
	}
end

local function DispelBoard(ui, parent, width, key)
	local section = Settings()[key]
	local function Refresh()
		GroupFrames.RestyleAllDispelBadges()
		GroupFrames.Refresh(key, true)
		Shared.RefreshPreview()
	end

	local board = ui.Board(parent, width, { title = 'Dispels', description = 'Color the frame while a member has a dispellable debuff.' })
	board:AddTools('Dispel highlight', 'How the frame reacts, following the player frame unless told otherwise', {
		DispelModeMenu(section),
		{ title = 'Dispel highlight', options = DispelOptions(section.dispelBorder, section.dispelBadge) },
		Eye('Cycle the dispel colors on the party frames', GroupFrames.IsDispelPreviewActive, function(value)
			if value then GroupFrames.StartDispelPartyPreview() else GroupFrames.StopDispelPreview() end
		end),
	}, Refresh)

	local colors = { { icon = 'reset', tooltip = 'Back to the default colors', onClick = function()
		BUI.Colors.ResetGroup('Dispel Types')
		BUI.ApplyColors()
		Refresh()
		Kit.Repaint()
	end } }
	for _, typeName in ipairs(Shared.DISPEL_TYPES) do table.insert(colors, Shared.DispelColor(typeName, typeName)) end
	board:AddTools('Dispel type colors', 'Shared with the unit frames and the color editor', colors, Refresh)
	return board
end

local function IndicatorBoard(ui, parent, width, key)
	local board = ui.Board(parent, width, {
		title = 'Indicators',
		description = 'Icons layered on each frame. The eye previews one on the frames.',
	})
	for _, indicator in ipairs(INDICATORS) do
		local settings = Settings()[key][indicator.key]
		board:AddTools(indicator.label, nil, {
			Menu(settings, 'anchor', BUI.C.ANCHOR_POINT_OPTIONS),
			{ title = indicator.label, options = {
				Option(settings, 'Size', 'size', { min = 6, max = 48, step = 1 }),
				Offset(settings, 'Horizontal', 'offsetX', ICON_RANGE),
				Offset(settings, 'Vertical', 'offsetY', ICON_RANGE),
			} },
			Eye('Preview it on the frames', function() return GroupFrames.IsIndicatorPreviewing(indicator.kind) end, function(value)
				GroupFrames.PreviewIndicator(indicator.kind, value)
				Shared.RefreshPreview()
			end),
			Toggle(settings, nil, 'enabled'),
		}, Refresher(key))
	end
	return board
end

local function TooltipBoard(ui, parent, width, key)
	local section, Refresh = Settings()[key], Refresher(key)
	local board = ui.Board(parent, width, { title = 'Tooltips', description = 'What hovering shows.' })
	AddSwitch(board, section, 'showUnitTooltips', 'Unit tooltips', 'Tooltip when hovering a frame', Refresh)
	AddSwitch(board, section, 'showAuraTooltips', 'Aura tooltips', 'Tooltips on buff and debuff icons', Refresh)
	return board
end

local function FrameBoards(ui, parent, width, key)
	local MainBoard = key == 'party' and PartyBoard or RaidBoard
	return {
		MainBoard(ui, parent, width),
		LookBoard(ui, parent, width, key),
		TextBoard(ui, parent, width, key),
		AuraBoard(ui, parent, width, key),
		DispelBoard(ui, parent, width, key),
		IndicatorBoard(ui, parent, width, key),
		TooltipBoard(ui, parent, width, key),
	}
end

local function HideBlizzard(value)
	Settings().hideBlizzardFrames = value
	if not value then
		Shared.AskReload('Bring the Blizzard frames back', 'The Blizzard party and raid frames only come back after a reload. Reload now?')
	elseif GroupFrames.IsActive() then
		GroupFrames.HideBlizzardFrames()
	end
end

local function GeneralBoard(ui, parent, width)
	local settings = Settings()
	local range = settings.range
	local board = ui.Board(parent, width, {
		title = 'Group frames',
		description = 'Party and raid frames rebuilt, replacing the Blizzard group frames.',
	})
	if C_AddOns.IsAddOnLoaded('BluFrames') then
		board:AddRow('Standalone Blu Frames detected', 'This module stays idle while the standalone addon runs. Remove it, then reload')
	end
	board:AddSwitch('Hide the Blizzard frames', function() return settings.hideBlizzardFrames end, HideBlizzard, 'Replace the default party and raid frames')
	board:AddTools('Click casting', 'When clicks on frames register', { Menu(settings, 'clickMode', CLICK_MODES) }, GroupFrames.RefreshClickMode)
	board:AddTools('Fade out of range', 'Dim members you cannot reach', {
		{ title = 'Range fading', options = {
			Toggle(range, 'Fade offline members', 'fadeOffline'),
			Option(range, 'In range opacity', 'insideAlpha', ALPHA),
			Option(range, 'Out of range opacity', 'outsideAlpha', ALPHA),
		} },
		Toggle(range, nil, 'enabled'),
	}, GroupFrames.RefreshRange)
	return board
end

local function FilterBoards(ui, parent, width, page)
	local settings = Settings()
	local shared = ui.Board(parent, width, { title = 'Blacklists', description = 'Auras that never show on the frames.' })
	AuraLists.ShareCell(shared, 'Share blacklists with the unit frames')
	return {
		AuraLists.Pinned(ui, parent, width, page, {
			polarity = 'HELPFUL', title = 'Pinned buffs',
			description = 'Shown first in the buff row. Blizzard blocks picking debuffs on your group by spell, so buffs only.',
			list = settings.buffPins,
			onChange = function() GroupFrames.RefreshAuras() end,
			only = Toggle(settings, 'Only show pinned buffs', 'buffPinsOnly', { tip = 'The buff row shows nothing but your pinned buffs' }),
		}),
		shared,
		AuraLists.Blacklist(ui, parent, width, page, {
			scope = 'group', polarity = 'HARMFUL', title = 'Debuff blacklist',
			description = 'Debuffs that never show on the frames.',
		}),
		AuraLists.Blacklist(ui, parent, width, page, {
			scope = 'group', polarity = 'HELPFUL', title = 'Buff blacklist',
			description = 'Buffs that never show on the frames.',
		}),
	}
end

local function HotSpecItems()
	local items = {}
	for index, specID in ipairs(GroupFrames.HotSlots.SPECS) do
		local _, name, _, _, _, _, className = GetSpecializationInfoByID(specID)
		items[index] = { value = specID, text = name .. ' ' .. className }
	end
	return items
end

local function StartingHotSpec()
	local current = PlayerUtil.GetCurrentSpecID()
	return tContains(GroupFrames.HotSlots.SPECS, current) and current or GroupFrames.HotSlots.SPECS[1]
end

local function HotLayoutBoard(ui, parent, width)
	local board = ui.Board(parent, width, {
		title = 'HoT slots',
		description = 'Your own HoTs in fixed spots on each frame. An empty spot means that HoT is missing.',
	})
	for _, section in ipairs(HOT_SECTIONS) do
		local slots = Settings()[section.key].hotSlots
		board:AddTools(section.label, nil, {
			Menu(slots, 'anchor', BUI.C.ANCHOR_POINT_OPTIONS),
			{ title = section.label .. ' HoT slots', options = {
				Option(slots, 'Size', 'size', { min = 4, max = 24, step = 1 }),
				Option(slots, 'Spacing', 'spacing', { min = 0, max = 8, step = 1 }),
				Option(slots, 'Grow', 'growth', { entries = GROWTHS }),
				Offset(slots, 'Horizontal', 'offsetX', ICON_RANGE),
				Offset(slots, 'Vertical', 'offsetY', ICON_RANGE),
			} },
			Toggle(slots, nil, 'enabled'),
		}, function() GroupFrames.RefreshAuras(section.key) end)
	end
	return board
end

local function RefreshHots()
	GroupFrames.HotSlots.Invalidate()
	GroupFrames.RefreshAuras()
end

local function AddHotSpellRow(board, entry, OnRemove)
	local name = C_Spell.GetSpellName(entry.id) or ('Spell ' .. entry.id)
	board:AddDragTools(name, 'Spell ' .. entry.id, C_Spell.GetSpellTexture(entry.id), {
		{
			entries = HOT_STYLES, width = HOT_STYLE_WIDTH,
			get = function() return entry.style or 'square' end,
			set = function(value) entry.style = value end,
		},
		{
			kind = 'swatch', tooltip = 'Square color',
			get = function() return entry.color[1], entry.color[2], entry.color[3], 1 end,
			set = function(red, green, blue) entry.color = { red, green, blue } end,
		},
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Remove ' .. name, onClick = OnRemove },
	}, RefreshHots)
end

local function HotSpellBoard(ui, parent, width, page)
	local HotSlots = GroupFrames.HotSlots
	hotSpec = hotSpec or StartingHotSpec()
	local list = HotSlots.EditableSpellsFor(hotSpec)
	local function Rebuild()
		RefreshHots()
		Kit.RebuildPane(page)
	end

	local board = ui.Board(parent, width, {
		title = 'Spells',
		description = 'Slot order for the spec, drag a row to reorder it. Squares use their color, icons show the spell.',
	})
	board:AddTools('Spec', 'The healer spec you are editing', {
		{
			entries = HotSpecItems(), width = WIDE_MENU,
			get = function() return hotSpec end,
			set = function(value)
				hotSpec = value
				Kit.RebuildPane(page)
			end,
		},
		{ text = 'Reset', onClick = function()
			HotSlots.ResetSpells(hotSpec)
			Rebuild()
		end },
	})

	local addRow = board:AddRow('Add a spell', 'Name, ID or spell link', HOT_INPUT_WIDTH)
	local search = BUI.SpellSearch(ui, addRow, HOT_INPUT_WIDTH, { spellsOnly = true, onPick = function(hit)
		if ContainsIf(list, function(entry) return entry.id == hit.id end) then return end
		table.insert(list, { id = hit.id, color = { 1, 1, 1 } })
		Rebuild()
	end })
	search:SetPoint('RIGHT', -ui.ROW_INSET, 0)

	board:DragList(function(index, delta, count)
		Layout.ShiftBlock(list, index, delta, count)
		page:Resize()
	end, RefreshHots)
	for index, entry in ipairs(list) do
		AddHotSpellRow(board, entry, function()
			table.remove(list, index)
			Rebuild()
		end)
	end
	if #list == 0 then board:AddRow('No spells', 'Search above to add one') end
	return board
end

BUI.GroupFramesPage = {
	IsOn = IsOn,
	items = {
		{ id = 'general', label = 'General', icon = 'cog' },
		{ id = 'groupFilters', label = 'Filters', icon = 'x' },
		{ id = 'party', label = 'Party', icon = 'party' },
		{ id = 'raid', label = 'Raid', icon = 'raid' },
		{ id = 'hotSlots', label = 'HoT slots', icon = 'sparkle' },
	},
}

function BUI.GroupFramesPage.Build(ui, parent, width, id, page)
	if id == 'general' then return { GeneralBoard(ui, parent, width) } end
	if id == 'groupFilters' then return FilterBoards(ui, parent, width, page) end
	if id == 'hotSlots' then return { HotLayoutBoard(ui, parent, width), HotSpellBoard(ui, parent, width, page) } end
	return FrameBoards(ui, parent, width, id)
end

function BUI.GroupFramesPage.EnableTool()
	return {
		icon = 'enable', label = 'Group frames', tooltip = 'Turn the group frames on or off', get = IsOn,
		set = function(value)
			if not moduleLoaded then return BUI.ModulesPage.ConfirmReload('groupFrames', value, Kit.Repaint) end

			Settings().enabled = value
			GroupFrames.SetEnabledLive(value)
			if not value then
				Shared.AskReload('Group frames off', 'The frames are hidden now, but the Blizzard party and raid frames only come back after a reload. Reload now?')
			end
		end,
	}
end

function BUI.GroupFramesPage.Init()
	moduleLoaded = BUI.IsModuleEnabled('groupFrames')
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	textures = BUI.BuildTextureDropdownItems(BUI.C.GLOBAL_OPTION)
end
