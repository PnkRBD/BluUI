local BUI = BluUI
local BUILib = BluUI.BUILibClient
local Modals = BUILib.Modals
local AuraLists = BUI.AuraLists
local GroupFrames = BUI.GroupFrames

local MENU_WIDTH = 150
local WIDE_MENU = 200
local TEXT_RANGE = 100
local ICON_RANGE = 80
local AURA_RANGE = 200
local POSITION_RANGE = 2000
local PARTY_FIELDS = { posX = 'x', posY = 'y' }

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
local ABSORB_TEXTURES = {
	{ value = 'Solid', text = 'Solid' },
	{ value = 'Stripes', text = 'Diagonal stripes' },
}
local ABSORB_DIRECTIONS = {
	{ value = 'right', text = 'Fill the empty area' },
	{ value = 'left', text = 'Reverse into health' },
	{ value = 'edge', text = 'From the bar edge' },
}
local DISPEL_MODES = {
	{ value = 'off', text = 'Off' },
	{ value = 'bar', text = 'Tint the whole bar' },
	{ value = 'top', text = 'Fade from the top' },
	{ value = 'bottom', text = 'Fade from the bottom' },
}
local TINT_MODES = { bar = true, top = true, bottom = true }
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
for group = 1, 8 do RAID_GROUPS[#RAID_GROUPS + 1] = { value = tostring(group), text = 'Shown as raid group ' .. group } end
local INDICATORS = {
	{ key = 'roleIcon', kind = 'role', label = 'Role icon' },
	{ key = 'leaderIcon', kind = 'leader', label = 'Leader and assist' },
	{ key = 'raidTargetIcon', kind = 'raidTarget', label = 'Raid marker' },
	{ key = 'resurrectIcon', kind = 'resurrect', label = 'Resurrect' },
	{ key = 'summonIcon', kind = 'summon', label = 'Summon' },
	{ key = 'readyCheckIcon', kind = 'readyCheck', label = 'Ready check' },
	{ key = 'combatIcon', kind = 'combat', label = 'Combat' },
}
local DISPEL_TYPES = { 'Bleed', 'Poison', 'Disease', 'Curse', 'Magic' }
local CONTAINERS = {
	{ key = 'buffs', title = 'Buffs', description = 'Helpful auras on each member' },
	{ key = 'debuffs', title = 'Debuffs', description = 'Harmful auras on each member' },
	{ key = 'bigDef', title = 'Defensives', description = 'Major defensive cooldowns' },
	{ key = 'crowdControl', title = 'Crowd control', description = 'Stuns, fears and other loss of control' },
}
local POLARITY = { buffs = 'HELPFUL', bigDef = 'HELPFUL', debuffs = 'HARMFUL', crowdControl = 'HARMFUL' }
local fonts, textures, moduleLoaded

local Kit = BUI.OptionsKit
local Window, Repaint, Option, Toggle, Color, Menu, Eye = Kit.Window, Kit.Repaint, Kit.Option, Kit.Toggle, Kit.Color, Kit.Menu, Kit.Eye

local function Config()
	return BUI.GetDB().groupFrames
end

local function TextOptions(text, extra)
	local options = {
		Option(text, 'Size', 'size', { min = 6, max = 28, step = 1 }),
		Option(text, 'Outline', 'outline', { entries = OUTLINES }),
		Option(text, 'Anchor', 'anchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Kit.Pixels(Option(text, 'Horizontal', 'offsetX', { min = -TEXT_RANGE, max = TEXT_RANGE, step = 1 })),
		Kit.Pixels(Option(text, 'Vertical', 'offsetY', { min = -TEXT_RANGE, max = TEXT_RANGE, step = 1 })),
	}
	if extra then
		for _, option in ipairs(extra) do options[#options + 1] = option end
	end
	return { icon = 'text', tooltip = 'Size and placement', title = 'Text', options = options }
end

local PLACEMENT_BY_POINTS = {}
for _, item in ipairs(BUI.C.TEXT_PLACEMENT_OPTIONS) do
	local point, relativePoint = BUI.Tools.ResolvePlacement(item.value)
	PLACEMENT_BY_POINTS[point .. ':' .. relativePoint] = item.value
end

local function Placement(settings)
	return { label = 'Anchor', entries = BUI.C.TEXT_PLACEMENT_OPTIONS, get = function() return PLACEMENT_BY_POINTS[settings.anchorPoint .. ':' .. settings.relativePoint] end, set = function(value)
		local wasOutside = settings.anchorPoint ~= settings.relativePoint
		settings.anchorPoint, settings.relativePoint = BUI.Tools.ResolvePlacement(value)
		local outside = settings.anchorPoint ~= settings.relativePoint
		if outside ~= wasOutside then
			local factory = outside and BUI.FactoryOf(settings)
			settings.offsetX = factory and factory.offsetX or 0
			settings.offsetY = factory and factory.offsetY or 0
		end
	end }
end

local function AurasBoards(ui, parent, width, key)
	local section = Config()[key]
	local sortItems = BUI.AuraEngine.SortMethodItems()
	local function Refresh() GroupFrames.Refresh(key, true) end
	local board = ui.Board(parent, width, {
		stacked = true,
		title = 'Auras',
		description = 'Buffs, debuffs, defensives and crowd control on each member. The eye shows sample icons on the frames.',
	})
	for _, container in ipairs(CONTAINERS) do
		local settings = section[container.key]
		board:AddTools(container.title, container.description, {
			AuraLists.Rules({
				getRules = function() return GroupFrames.ContainerRules(settings, container.key) end,
				polarity = POLARITY[container.key],
				withoutSorts = GroupFrames.FeedsExclusions(container.key),
				onChanged = Refresh,
			}),
			{ tooltip = 'Layout and sizing', title = container.title, options = {
				Option(settings, 'Max per rule', 'max', { min = 1, max = 20, step = 1 }),
				Option(settings, 'Hide longer than', 'maxDuration', { entries = AuraLists.MAX_DURATIONS }),
				Option(settings, 'Per row', 'perRow', { min = 1, max = 20, step = 1 }),
				Option(settings, 'Icon size', 'size', { min = 10, max = 48, step = 1 }),
				Option(settings, 'Icon spacing', 'spacing', { min = 0, max = 10, step = 1 }),
				Option(settings, 'Row spacing', 'rowSpacing', { min = 0, max = 10, step = 1 }),
				Option(settings, 'Grow', 'growDirection', { entries = GROWTHS }),
				Placement(settings),
				Kit.Pixels(Option(settings, 'Horizontal', 'offsetX', { min = -AURA_RANGE, max = AURA_RANGE, step = 1 })),
				Kit.Pixels(Option(settings, 'Vertical', 'offsetY', { min = -AURA_RANGE, max = AURA_RANGE, step = 1 })),
			} },
			{ icon = 'text', tooltip = 'Stacks, cooldown text and sorting', title = container.title, options = {
				{ label = 'Sort by', entries = sortItems, get = function() return settings.sortMethod end, set = function(value) settings.sortMethod = value end },
				Option(settings, 'Stack size', 'stackSize', { min = 6, max = 24, step = 1 }),
				Option(settings, 'Stack position', 'stackPos', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
				Kit.Pixels(Option(settings, 'Stack horizontal', 'stackOffsetX', { min = -TEXT_RANGE, max = TEXT_RANGE, step = 1 })),
				Kit.Pixels(Option(settings, 'Stack vertical', 'stackOffsetY', { min = -TEXT_RANGE, max = TEXT_RANGE, step = 1 })),
				Toggle(settings, 'Show timer', 'showTimer'),
				Option(settings, 'Cooldown size', 'cdSize', { min = 6, max = 24, step = 1 }),
				Option(settings, 'Cooldown position', 'cdPos', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
				Kit.Pixels(Option(settings, 'Cooldown horizontal', 'cdOffsetX', { min = -TEXT_RANGE, max = TEXT_RANGE, step = 1 })),
				Kit.Pixels(Option(settings, 'Cooldown vertical', 'cdOffsetY', { min = -TEXT_RANGE, max = TEXT_RANGE, step = 1 })),
				Toggle(settings, 'Decimals', 'showCooldownDecimals'),
				Option(settings, 'Decimals under seconds', 'cooldownDecimalThreshold', { min = 1, max = 30, step = 1 }),
			} },
			Eye('Show sample icons on the frames', function() return GroupFrames.IsAuraPreviewing(key, container.key) end, function(value) GroupFrames.PreviewAuraKind(key, container.key, value) end),
			Toggle(settings, nil, 'enabled'),
		}, Refresh)
	end

	local dispels = ui.Board(parent, width, {
		stacked = true,
		title = 'Dispels',
		description = 'Color the frame while a member has a dispellable debuff.',
	})
	local border, badge = section.dispelBorder, section.dispelBadge
	local function Badges() GroupFrames.RestyleAllDispelBadges() end
	local opacity = Option(BUI.GetDB().unitFrames, 'Bar tint opacity %', 'dispelOpacity', { min = 0, max = 100, step = 5, separator = true })
	local setOpacity = opacity.set
	opacity.set = function(value)
		setOpacity(value)
		BUI.UnitFrames:Refresh()
	end
	dispels:AddTools('Dispel highlight', 'How the frame reacts, following the player frame unless told otherwise', {
		{ entries = DISPEL_MODES, width = MENU_WIDTH, get = function()
			local wantTint, style = GroupFrames.DispelLook(section)
			return wantTint and style or 'off'
		end, set = function(value)
			if border.matchPlayer then
				local player = BUI.GetDB().unitFrames.player
				player.debuffHighlightBar = TINT_MODES[value] == true
				if player.debuffHighlightBar then player.debuffHighlightStyle = value end
				BUI.UnitFrames.InvalidateSettingsCache()
				BUI.UnitFrames:Refresh()
				return
			end
			border.tintBar = TINT_MODES[value] == true
			if border.tintBar then border.tintStyle = value end
		end },
		{ tooltip = 'Trigger, badge icon and opacity', title = 'Dispel highlight', options = {
			Toggle(border, 'Match the player frame', 'matchPlayer'),
			Option(border, 'Trigger', 'source', { entries = DISPEL_SOURCES, separator = true }),
			Toggle(border, 'Dispel icon', 'showBadge'),
			Option(badge, 'Icon size', 'size', { min = 10, max = 48, step = 1 }),
			Option(badge, 'Icon anchor', 'anchor', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
			Kit.Pixels(Option(badge, 'Icon horizontal', 'offsetX', { min = -AURA_RANGE, max = AURA_RANGE, step = 1 })),
			Kit.Pixels(Option(badge, 'Icon vertical', 'offsetY', { min = -AURA_RANGE, max = AURA_RANGE, step = 1 })),
			opacity,
		} },
		Eye('Cycle the dispel colors on the party frames', GroupFrames.IsDispelPreviewActive, function(value)
			if value then GroupFrames.StartDispelPartyPreview() else GroupFrames.StopDispelPreview() end
		end),
	}, function()
		Badges()
		Refresh()
	end)
	local store = BUI.Colors.GetStore()
	local swatches = {
		{ icon = 'reset', tooltip = 'Back to the default colors', onClick = function()
			BUI.Colors.ResetGroup('Dispel Types')
			BUI.ApplyColors()
			Badges()
			Refresh()
			Repaint()
		end },
	}
	for _, typeName in ipairs(DISPEL_TYPES) do
		local stored = store[BUI.AuraEngine.DispelColorKey(typeName)]
		swatches[#swatches + 1] = {
			kind = 'swatch', tooltip = typeName, opacity = true,
			get = function() return stored.r, stored.g, stored.b, stored.a end,
			set = function(red, green, blue, alpha) stored.r, stored.g, stored.b, stored.a = red, green, blue, alpha end,
		}
	end
	dispels:AddTools('Dispel type colors', 'Shared with the unit frames and the color editor', swatches, function()
		Badges()
		Refresh()
	end)
	return board, dispels
end

local function FramesBoard(ui, parent, width, key)
	local section = Config()[key]
	local isParty = key == 'party'
	local function Refresh()
		GroupFrames.Refresh(key)
		if not isParty then BUI.UnitFrames.RefreshLifeVisuals() end
	end
	local function Colors()
		GroupFrames.RefreshColors()
		if not isParty then BUI.UnitFrames.RefreshLifeVisuals() end
	end
	local board = ui.Board(parent, width, {
		stacked = true,
		title = isParty and 'Party frames' or 'Raid frames',
		description = isParty and 'Compact party frames with auras, dispels and indicators. The eye shows and unlocks them, drag them into place and right-click to lock.'
			or 'Group based raid frames for 10 to 40 players. The eye shows and unlocks them, drag them into place and right-click to lock.',
	})
	local position
	if isParty then
		position = BUI.PositionTool(section, { selfTag = 'BUI_GroupParty', fields = PARTY_FIELDS, noCenter = true, matchWidth = true, rangeX = POSITION_RANGE, rangeY = POSITION_RANGE })
	else
		position = { icon = 'location', tooltip = 'Position', title = 'Position', options = {
			Kit.Pixels(Option(section, 'Horizontal', 'x', { min = -POSITION_RANGE, max = POSITION_RANGE, step = 1 })),
			Kit.Pixels(Option(section, 'Vertical', 'y', { min = -POSITION_RANGE, max = POSITION_RANGE, step = 1 })),
		} }
	end
	board:AddTools(isParty and 'Party frames' or 'Raid frames', 'On or off, unlock to drag, and position', {
		position,
		Eye('Unlock the frames to drag them, right-click them to lock', function() return GroupFrames.IsMoverUnlocked(key) end, function(value)
			GroupFrames.SetMoverUnlocked(key, value)
		end),
		Toggle(section, nil, 'enabled'),
	}, Refresh)
	if isParty then
		board:AddTools('Sorting', 'How party members are ordered', {
			Menu(section, 'sortBy', SORT_BYS),
			{ tooltip = 'Role and class order', title = 'Sorting', options = {
				Option(section, 'Role order', 'roleOrder', { entries = ROLE_ORDERS }),
				Option(section, 'Class order', 'classOrder', { entries = CLASS_ORDERS }),
			} },
		}, Refresh)
		board:AddTools('Visibility', 'When the party frames show', {
			Menu(section, 'raidGroup', RAID_GROUPS, WIDE_MENU),
			{ tooltip = 'Yourself and solo play', title = 'Visibility', options = {
				Toggle(section, 'Show yourself in the party', 'showPlayer'),
				Toggle(section, 'Show while solo', 'showSolo'),
			} },
		}, Refresh)
	else
		board:AddTools('Role icons', 'Who gets a tank, healer or damage icon', { Menu(section, 'roleIconFilter', ROLE_ICONS) }, Refresh)
		board:AddSwitch('Fit groups to the instance', function() return section.clampGroups ~= false end, function(value)
			section.clampGroups = value
			Refresh()
		end, 'Skip groups past the instance size cap')
		board:AddTools('Sorting', 'A grouped grid, or one list sorted across the raid', {
			{ entries = RAID_LAYOUTS, width = WIDE_MENU, get = function() return section.raidWideSorting and section.wideSortBy or 'GROUPS' end, set = function(value)
				if value == 'GROUPS' then
					section.raidWideSorting = false
				else
					section.raidWideSorting = true
					section.wideSortBy = value
				end
			end },
			{ tooltip = 'Order and column size', title = 'Sorting', options = {
				Option(section, 'Role order', 'roleOrder', { entries = ROLE_ORDERS }),
				Option(section, 'Class order', 'classOrder', { entries = CLASS_ORDERS }),
				Option(section, 'Units per column', 'wideUnitsPerColumn', { min = 5, max = 40, step = 5 }),
			} },
		}, Refresh)
		local large = section.large
		board:AddTools('Large raid layout', 'Different sizing once the raid grows', {
			{ tooltip = 'Threshold and sizing', title = 'Large raid', options = {
				Option(large, 'Switch at raid size', 'threshold', { min = 11, max = 40, step = 1 }),
				Option(large, 'Width', 'width', { min = 40, max = 300, step = 1 }),
				Option(large, 'Height', 'height', { min = 14, max = 80, step = 1 }),
				Option(large, 'Power height', 'powerHeight', { min = 0, max = 16, step = 1 }),
				Option(large, 'Frame spacing', 'spacing', { min = 0, max = 40, step = 1 }),
				Option(large, 'Group spacing', 'groupSpacing', { min = 0, max = 40, step = 1 }),
				Option(large, 'Groups per row', 'groupsPerRow', { min = 1, max = 8, step = 1 }),
			} },
			Toggle(large, nil, 'enabled'),
		}, Refresh)
	end
	local sizing = {
		Option(section, 'Width', 'width', { min = 50, max = 300, step = 1 }),
		Option(section, 'Height', 'height', { min = 18, max = 80, step = 1 }),
		Option(section, 'Frame spacing', 'spacing', { min = 0, max = 40, step = 1 }),
	}
	local size = { icon = 'resize', tooltip = 'Size and spacing', title = 'Size', options = sizing }
	if isParty then
		board:AddTools('Layout', 'Growth, size and spacing', {
			{ entries = GROWTHS, get = function() return section.growDirection end, set = function(value)
				section.growDirection = value
			end },
			size,
		}, Refresh)
	else
		sizing[#sizing + 1] = Option(section, 'Group spacing', 'groupSpacing', { min = 0, max = 40, step = 1 })
		sizing[#sizing + 1] = Option(section, 'Groups per row', 'groupsPerRow', { min = 1, max = 8, step = 1 })
		board:AddTools('Layout', 'Size, spacing and growth', {
			size,
			{ tooltip = 'Direction', title = 'Layout', options = {
				Toggle(section, 'Vertical layout', 'vertical'),
				Toggle(section, 'Grow upward', 'growUp'),
			} },
		}, Refresh)
	end
	board:AddTools('Power bar', 'Resource bar under the health bar', {
		{ icon = 'resize', tooltip = 'Height and healer-only mana', title = 'Power bar', options = {
			Option(section, 'Bar height', 'powerHeight', { min = 0, max = 16, step = 1 }),
			Toggle(section, 'Mana on healers only', 'healerOnlyPower'),
		} },
		Toggle(section, nil, 'showPower'),
	}, Refresh)

	local look = ui.Board(parent, width, {
		stacked = true,
		title = 'Appearance',
		description = 'Colors, absorbs and the borders that mark your target and mouseover.',
	})
	look:AddTools('Health bar', 'Fill direction and texture', {
		Menu(section, 'fillDirection', FILL_DIRECTIONS),
		Menu(section, 'statusbarTexture', textures, WIDE_MENU),
	}, Refresh)
	look:AddTools('Health and colors', 'Bar, border and background colors', {
		Color(section, 'Health', 'healthColor'),
		Color(section, 'Border', 'borderColor'),
		Color(section, 'Background', 'bgColor'),
		Color(section, 'Dead background', 'deadBackgroundColor'),
		{ tooltip = 'Class colors and opacity', title = 'Health and colors', options = {
			Toggle(section, 'Class color the health', 'useClassColor'),
			Toggle(section, 'Class color the names', 'classColorNames'),
			Toggle(section, 'Class color the background', 'classColorBackground'),
			Toggle(section, 'Transparent health', 'transparentHealth'),
			Toggle(section, 'Color the background when dead', 'deadBackground'),
			Option(section, 'Health fill opacity %', 'healthOpacity', { min = 0, max = 100, step = 1 }),
		} },
	}, Colors)
	for _, absorb in ipairs({ { key = 'absorb', title = 'Damage absorb', description = 'Shield bar layered on the health bar' }, { key = 'healAbsorb', title = 'Heal absorb', description = 'Incoming heal absorbs shown against health' } }) do
		local settings = section[absorb.key]
		look:AddTools(absorb.title, absorb.description, {
			Color(settings, 'Bar color', 'color'),
			{ tooltip = 'Texture and direction', title = absorb.title, options = {
				Option(settings, 'Texture', 'texture', { entries = ABSORB_TEXTURES }),
				Option(settings, 'Direction', 'direction', { entries = ABSORB_DIRECTIONS }),
			} },
			Toggle(settings, nil, 'enabled'),
		}, Colors)
	end
	for _, border in ipairs({ { key = 'targetBorder', title = 'Target border', description = 'Outline on your current target' }, { key = 'mouseoverBorder', title = 'Mouseover border', description = 'Outline on the hovered frame' } }) do
		local settings = section[border.key]
		look:AddTools(border.title, border.description, {
			Color(settings, 'Border color', 'color'),
			{ tooltip = 'Thickness', title = border.title, options = { Option(settings, 'Thickness', 'thickness', { min = 1, max = 6, step = 1 }) } },
			Toggle(settings, nil, 'enabled'),
		}, Colors)
	end
	if isParty then
		local aggro = section.aggroBorder
		look:AddTools('Aggro border', 'Outline on members the enemies are hitting', {
			Color(aggro, 'Border color', 'color'),
			{ tooltip = 'Thickness and who sees it', title = 'Aggro border', options = {
				Option(aggro, 'Thickness', 'thickness', { min = 1, max = 6, step = 1 }),
				Toggle(aggro, 'Only as tank or healer', 'tankOrHealerOnly'),
			} },
			Toggle(aggro, nil, 'enabled'),
		}, Colors)
	end

	local text = ui.Board(parent, width, {
		stacked = true,
		title = 'Text',
		description = 'Names, values and status labels on the frames.',
	})
	text:AddTools('Font', 'Shared by all text on the frames', { Menu(section, 'font', fonts, WIDE_MENU) }, Refresh)
	text:AddTools('Name', nil, {
		Color(section.name, 'Name color', 'color'),
		TextOptions(section.name, { Option(section, 'Max letters, 0 for all', 'nameMaxLength', { min = 0, max = 20, step = 1 }) }),
		Toggle(section, nil, 'showName'),
	}, Refresh)
	text:AddTools('Health text', nil, {
		Color(section.hpText, 'Text color', 'color'),
		Color(section, 'Absorb color', 'absorbColor'),
		Menu(section.hpText, 'format', HP_FORMATS, WIDE_MENU),
		TextOptions(section.hpText, { Toggle(section.hpText, 'Class color', 'classColor') }),
		Toggle(section, nil, 'showHpText'),
	}, function()
		Refresh()
		Colors()
	end)
	text:AddTools('Power text', nil, {
		Color(section.pwrText, 'Text color', 'color'),
		Menu(section.pwrText, 'format', POWER_FORMATS, WIDE_MENU),
		TextOptions(section.pwrText, { Toggle(section.pwrText, 'Class color', 'classColor') }),
		Toggle(section, nil, 'showPwrText'),
	}, function()
		Refresh()
		Colors()
	end)
	local statusTools = {}
	statusTools[#statusTools + 1] = TextOptions(section.statusText)
	statusTools[#statusTools + 1] = Toggle(section, nil, 'showStatusText')
	text:AddTools('Status text', 'Dead, ghost, offline, AFK and DND labels. The colors live on the Unit Frames Appearance pane.', statusTools, Refresh)
	if isParty then
		local keystone = TextOptions(section.keystone)
		table.remove(keystone.options, 2)
		text:AddTools('Mythic+ key', 'Party keystones, hidden once a run starts', {
			Color(section.keystone, 'Key color', 'color'),
			keystone,
			Toggle(section, nil, 'showKeystone'),
		}, Refresh)
	end

	local indicators = ui.Board(parent, width, {
		stacked = true,
		title = 'Indicators',
		description = 'Icons layered on each frame. The eye previews one on the frames.',
	})
	for _, indicator in ipairs(INDICATORS) do
		local settings = section[indicator.key]
		indicators:AddTools(indicator.label, nil, {
			Menu(settings, 'anchor', BUI.C.ANCHOR_POINT_OPTIONS),
			{ tooltip = 'Size and offset', title = indicator.label, options = {
				Option(settings, 'Size', 'size', { min = 6, max = 48, step = 1 }),
				Kit.Pixels(Option(settings, 'Horizontal', 'offsetX', { min = -ICON_RANGE, max = ICON_RANGE, step = 1 })),
				Kit.Pixels(Option(settings, 'Vertical', 'offsetY', { min = -ICON_RANGE, max = ICON_RANGE, step = 1 })),
			} },
			Eye('Preview it on the frames', function() return GroupFrames.IsIndicatorPreviewing(indicator.kind) end, function(value) GroupFrames.PreviewIndicator(indicator.kind, value) end),
			Toggle(settings, nil, 'enabled'),
		}, Refresh)
	end

	local tooltips = ui.Board(parent, width, {
		stacked = true,
		title = 'Tooltips',
		description = 'What hovering shows.',
	})
	tooltips:AddSwitch('Unit tooltips', function() return section.showUnitTooltips == true end, function(value)
		section.showUnitTooltips = value
		Refresh()
	end, 'Tooltip when hovering a frame')
	tooltips:AddSwitch('Aura tooltips', function() return section.showAuraTooltips == true end, function(value)
		section.showAuraTooltips = value
		Refresh()
	end, 'Tooltips on buff and debuff icons')
	local auras, dispels = AurasBoards(ui, parent, width, key)
	return { board, look, text, auras, dispels, indicators, tooltips }
end

local function GeneralBoards(ui, parent, width)
	local config = Config()
	local board = ui.Board(parent, width, {
		stacked = true,
		title = 'Group frames',
		description = 'Party and raid frames rebuilt, replacing the Blizzard group frames.',
	})
	if C_AddOns.IsAddOnLoaded('BluFrames') then
		board:AddRow('Standalone Blu Frames detected', 'Your settings were imported, but the module stays idle while the standalone addon runs. Remove it, then reload')
	end
	board:AddSwitch('Hide the Blizzard frames', function() return config.hideBlizzardFrames ~= false end, function(value)
		config.hideBlizzardFrames = value
		if value then
			if GroupFrames.IsActive() then
				GroupFrames.HideBlizzardParty()
				GroupFrames.HideBlizzardRaid()
				GroupFrames.HideBlizzardRaidManager()
			end
			return
		end
		Modals.Confirm({
			parent = Window().frame,
			title = 'Bring the Blizzard frames back',
			message = 'The Blizzard party and raid frames only come back after a reload. Reload now?',
			confirmText = 'Reload', cancelText = 'Later',
			onConfirm = BUI.Reload,
		})
	end, 'Replace the default party and raid frames')
	board:AddTools('Click casting', 'When clicks on frames register', { Menu(config, 'clickMode', CLICK_MODES) }, GroupFrames.RefreshClickMode)
	local range = config.range
	board:AddTools('Fade out of range', 'Dim members you cannot reach', {
		{ tooltip = 'Opacity and offline fading', title = 'Range fading', options = {
			Toggle(range, 'Fade offline members', 'fadeOffline'),
			Option(range, 'In range opacity', 'insideAlpha', { min = 0.1, max = 1, step = 0.05 }),
			Option(range, 'Out of range opacity', 'outsideAlpha', { min = 0.1, max = 1, step = 0.05 }),
		} },
		Toggle(range, nil, 'enabled'),
	}, GroupFrames.RefreshRange)
	return { board }
end

local function FiltersBoards(ui, parent, width, page)
	local db = Config()
	local shared = ui.Board(parent, width, {
		stacked = true,
		title = 'Blacklists',
		description = 'Auras that never show on the frames.',
	})
	AuraLists.ShareCell(shared, 'Share blacklists with the unit frames')
	return {
		AuraLists.Pinned(ui, parent, width, page, {
			polarity = 'HELPFUL', title = 'Pinned buffs', description = 'Shown first in the buff row. Blizzard blocks picking debuffs on your group by spell, so buffs only.',
			get = function() return db.buffPins end, onChange = function() GroupFrames.RefreshAuras() end,
			only = { label = 'Only show pinned buffs', get = function() return db.buffPinsOnly == true end, set = function(value) db.buffPinsOnly = value end, tip = 'The buff row shows nothing but your pinned buffs' },
		}),
		shared,
		AuraLists.Blacklist(ui, parent, width, page, { scope = 'group', polarity = 'HARMFUL', title = 'Debuff blacklist', description = 'Debuffs that never show on the frames.' }),
		AuraLists.Blacklist(ui, parent, width, page, { scope = 'group', polarity = 'HELPFUL', title = 'Buff blacklist', description = 'Buffs that never show on the frames.' }),
	}
end

local HOT_SECTIONS = { { key = 'party', label = 'Party' }, { key = 'raid', label = 'Raid' } }
local HOT_STYLES = { { value = 'square', text = 'Square' }, { value = 'icon', text = 'Icon' } }
local HOT_INPUT_WIDTH = 220
local HOT_STYLE_WIDTH = 110
local hotSpec

local function HotSpecItems()
	local items = {}
	for _, specID in ipairs(GroupFrames.HotSlots.SPECS) do
		local _, name, _, _, _, _, className = GetSpecializationInfoByID(specID)
		items[#items + 1] = { value = specID, text = name .. ' ' .. className }
	end
	return items
end

local function DefaultHotSpec()
	local current = PlayerUtil.GetCurrentSpecID()
	for _, specID in ipairs(GroupFrames.HotSlots.SPECS) do
		if specID == current then return current end
	end
	return GroupFrames.HotSlots.SPECS[1]
end

local function HotLayoutBoard(ui, parent, width)
	local board = ui.Board(parent, width, {
		stacked = true,
		title = 'HoT slots',
		description = 'Your own HoTs in fixed spots on each frame. An empty spot means that HoT is missing.',
	})
	for _, section in ipairs(HOT_SECTIONS) do
		local slots = Config()[section.key].hotSlots
		board:AddTools(section.label, nil, {
			Menu(slots, 'anchor', BUI.C.ANCHOR_POINT_OPTIONS),
			{ tooltip = 'Size, spacing and offset', title = section.label .. ' HoT slots', options = {
				Option(slots, 'Size', 'size', { min = 4, max = 24, step = 1 }),
				Option(slots, 'Spacing', 'spacing', { min = 0, max = 8, step = 1 }),
				Option(slots, 'Grow', 'growth', { entries = GROWTHS }),
				Kit.Pixels(Option(slots, 'Horizontal', 'offsetX', { min = -ICON_RANGE, max = ICON_RANGE, step = 1 })),
				Kit.Pixels(Option(slots, 'Vertical', 'offsetY', { min = -ICON_RANGE, max = ICON_RANGE, step = 1 })),
			} },
			Toggle(slots, nil, 'enabled'),
		}, function() GroupFrames.RefreshAuras(section.key) end)
	end
	return board
end

local function HotSpellsBoard(ui, parent, width, page)
	local HotSlots = GroupFrames.HotSlots
	hotSpec = hotSpec or DefaultHotSpec()
	local list = HotSlots.EditableSpellsFor(hotSpec)
	local function Changed()
		HotSlots.Invalidate()
		GroupFrames.RefreshAuras()
	end
	local function Rebuild()
		Kit.RebuildPane(page)
	end
	local function Rebuilt()
		Changed()
		Rebuild()
	end
	local board = ui.Board(parent, width, {
		stacked = true,
		title = 'Spells',
		description = 'Slot order for the spec, drag a row to reorder it. Squares use their color, icons show the spell.',
	})
	board:AddTools('Spec', 'The healer spec you are editing', {
		{ entries = HotSpecItems(), width = WIDE_MENU, get = function() return hotSpec end, set = function(value)
			hotSpec = value
			Rebuild()
		end },
		{ text = 'Reset', onClick = function()
			HotSlots.ResetSpells(hotSpec)
			Rebuilt()
		end },
	})
	local addRow = board:AddRow('Add a spell', 'Name, ID or spell link', HOT_INPUT_WIDTH)
	BUI.SpellSearch(ui, addRow, HOT_INPUT_WIDTH, { spellsOnly = true, onPick = function(hit)
		for _, entry in ipairs(list) do
			if entry.id == hit.id then return end
		end
		list[#list + 1] = { id = hit.id, color = { 1, 1, 1 } }
		Rebuilt()
	end }):SetPoint('RIGHT', -ui.ROW_INSET, 0)
	board:DragList(function(index, delta, count)
		BUILib.Layout.ShiftBlock(list, index, delta, count)
		page:Resize()
	end, Changed)
	for index, entry in ipairs(list) do
		local name = C_Spell.GetSpellName(entry.id) or ('Spell ' .. entry.id)
		board:AddDragTools(name, 'Spell ' .. entry.id, C_Spell.GetSpellTexture(entry.id), {
			{ entries = HOT_STYLES, width = HOT_STYLE_WIDTH, get = function() return entry.style or 'square' end, set = function(value) entry.style = value end },
			{ kind = 'swatch', tooltip = 'Square color', get = function()
				local color = entry.color
				return color[1], color[2], color[3], 1
			end, set = function(red, green, blue) entry.color = { red, green, blue } end },
			{ slot = 'erase', icon = 'x', size = BUILib.Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Remove ' .. name, onClick = function()
				table.remove(list, index)
				Rebuilt()
			end },
		}, Changed)
	end
	if #list == 0 then board:AddRow('No spells', 'Search above to add one') end
	return board
end

local function Panes(ui, _, parent, width, item, page)
	if item.id == 'general' then return GeneralBoards(ui, parent, width) end
	if item.id == 'groupFilters' then return FiltersBoards(ui, parent, width, page) end
	if item.id == 'hotSlots' then return { HotLayoutBoard(ui, parent, width), HotSpellsBoard(ui, parent, width, page) } end
	return FramesBoard(ui, parent, width, item.id)
end

local ITEMS = {
	{ id = 'general', label = 'General', icon = 'cog' },
	{ id = 'groupFilters', label = 'Filters', icon = 'x' },
	{ id = 'party', label = 'Party', icon = 'party' },
	{ id = 'raid', label = 'Raid', icon = 'raid' },
	{ id = 'hotSlots', label = 'HoT slots', icon = 'sparkle' },
}

local function IsOn()
	return moduleLoaded and Config().enabled == true
end

local function EnableTool()
	return { icon = 'enable', label = 'Group frames', tooltip = 'Turn the group frames on or off', get = IsOn, set = function(value)
		if not moduleLoaded then return BUI.ModulesPage.ConfirmReload('groupFrames', value, Repaint) end
		Config().enabled = value
		GroupFrames.SetEnabledLive(value)
		if value then return end
		Modals.Confirm({
			parent = Window().frame,
			title = 'Group frames off',
			message = 'The frames are hidden now, but the Blizzard party and raid frames only come back after a reload. Reload now?',
			confirmText = 'Reload', cancelText = 'Later',
			onConfirm = BUI.Reload,
		})
	end }
end

BUI.GroupFramesPage = {
	items = ITEMS,
	IsOn = IsOn,
	EnableTool = EnableTool,
	Build = Panes,
	Init = function()
		moduleLoaded = BUI.IsModuleEnabled('groupFrames')
		fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		textures = BUI.BuildTextureDropdownItems(BUI.C.GLOBAL_OPTION)
	end,
}
