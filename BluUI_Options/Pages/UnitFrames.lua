local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Modals = BUILib.Layout, BUILib.Modals
local AuraLists = BUI.AuraLists
local UnitFrames = BUI.UnitFrames
local Kit = BUI.OptionsKit
local Repaint, Option, Toggle, OnUnlessOff = Kit.Repaint, Kit.Option, Kit.Toggle, Kit.OnUnlessOff
local Color, Menu, Eye = Kit.Color, Kit.Menu, Kit.Eye
local ToolGrid = BUI.ToolGrid

local PAGE_WIDTH = 960
local WIDE_MENU = 200
local TAG_INPUT_WIDTH = 300
local NAME_INPUT_WIDTH = 200
local TAB_STRIP_GAP = 12
local TEXT_RANGE = 50
local ICON_RANGE = 50
local TAG_RANGE = 200
local AURA_RANGE = 500
local POSITION_RANGE_X = 4000
local POSITION_RANGE_Y = 3000
local ALPHA = { min = 0.1, max = 1, step = 0.05 }
local PREVIEW = { height = 150, pairWidth = 340, width = 620, frame = 80, boss = 72, gap = 18 }

local NAME = { 'Setting', 'name', 130 }
local SHOWS = { 'Shows', 'sub' }
local RESET = { '', 'reset', 42, 'CENTER' }
local PREVIEW_EYE = { 'Preview', 'toggle', 50, 'CENTER' }
local ENABLED = { 'Enabled', 'switch', 70, 'CENTER' }

local function Colors(width)
	return { 'Colors', 'swatch', width }
end

local function Icons(width)
	return { 'Options', 'icon', width, 'CENTER' }
end

local FRAME_COLUMNS = { NAME, SHOWS, Colors(140), Icons(110), RESET, PREVIEW_EYE, ENABLED }
local TEXT_COLUMNS = { { 'Text', 'name', 110 }, { 'Tag', 'input' }, Colors(100), Icons(60), RESET, ENABLED }
local INDICATOR_COLUMNS = { NAME, SHOWS, Icons(70), RESET, ENABLED }
local BAR_COLUMNS = { NAME, SHOWS, Colors(100), Icons(60), RESET, PREVIEW_EYE, ENABLED }
local DISPEL_COLUMNS = { NAME, SHOWS, Colors(140), Icons(60), RESET, PREVIEW_EYE, ENABLED }
local DEFAULT_TAG_COLUMNS = {
	{ 'Tag', 'name', 80 },
	{ 'Shows', 'sub', 140 },
	{ 'Color', 'swatch', 136 },
	{ 'Format', 'input', 200 },
	{ 'Placement', 'icon', 80, 'CENTER' },
	{ '', 'reset', nil, 'CENTER' },
}

local UNITS = {
	{ key = 'player', label = 'Player', icon = 'profile', title = 'Player frame', description = 'Position, texts, indicators and auras for your own frame.' },
	{ key = 'target', label = 'Target', icon = 'crosshair', title = 'Target frame', description = 'Layout and auras for your current target.' },
	{ key = 'targettarget', label = 'Target of target', icon = 'targettarget', title = 'Target of target', description = 'Compact frame showing what your target is targeting.' },
	{ key = 'focus', label = 'Focus', icon = 'viewfinder', title = 'Focus frame', description = 'Layout and auras for your focus.' },
	{ key = 'pet', label = 'Pet', icon = 'paw', title = 'Pet frame', description = 'Layout and colors for your pet.' },
	{ key = 'boss', label = 'Boss', icon = 'skull', title = 'Boss frames', description = 'Up to five stacked frames for boss encounters.' },
}
local TAB_IDS = { 'appearance', 'tags', 'player', 'target', 'targettarget', 'focus', 'pet', 'boss', 'filters', 'general', 'party', 'raid', 'groupFilters', 'hotSlots' }

local LAYERS = {
	{ value = 'BACKGROUND', text = 'Background' },
	{ value = 'BORDER', text = 'Border' },
	{ value = 'ARTWORK', text = 'Artwork' },
	{ value = 'OVERLAY', text = 'Overlay' },
	{ value = 'HIGHLIGHT', text = 'Highlight' },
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
local ABSORBS = {
	{ prefix = 'shield', spotlight = 'absorb', title = 'Damage absorb', sub = 'Absorb shield overlay on the health bar' },
	{ prefix = 'healAbsorb', spotlight = 'healAbsorb', title = 'Heal absorb', sub = 'Heal absorb overlay on the health bar' },
}
local DISPEL_STYLES = {
	{ value = 'bar', text = 'Tint the whole bar' },
	{ value = 'top', text = 'Fade from the top' },
	{ value = 'bottom', text = 'Fade from the bottom' },
}
local DISPEL_SOURCES = {
	{ value = true, text = 'Dispellable by me' },
	{ value = false, text = 'All dispel types' },
}
local DISPEL_TYPES = { 'Bleed', 'Poison', 'Disease', 'Curse', 'Magic' }

local PORTRAITS = {
	{ value = 'none', text = 'None' },
	{ value = 'inside', text = 'Inside the frame' },
	{ value = 'behind', text = 'Behind the bar' },
}

local GROWTHS_X = { { value = 'LEFT', text = 'Left' }, { value = 'RIGHT', text = 'Right' } }
local GROWTHS_Y = { { value = 'UP', text = 'Up' }, { value = 'DOWN', text = 'Down' } }
local STACKINGS = { { value = 'DOWN', text = 'Down, boss one on top' }, { value = 'UP', text = 'Up, boss one at the bottom' } }
local STACK_POINTS = {
	{ value = 'TOPLEFT', text = 'Top left' },
	{ value = 'TOP', text = 'Top' },
	{ value = 'TOPRIGHT', text = 'Top right' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
	{ value = 'BOTTOMLEFT', text = 'Bottom left' },
	{ value = 'BOTTOM', text = 'Bottom' },
	{ value = 'BOTTOMRIGHT', text = 'Bottom right' },
}
local AURA_FLOWS = {
	{ value = 'separate', text = 'Each in its own spot' },
	{ value = 'debuffsOnBuffs', text = 'Debuffs stacked on buffs' },
	{ value = 'buffsOnDebuffs', text = 'Buffs stacked on debuffs' },
	{ value = 'debuffsAfterBuffs', text = 'One row, buffs first' },
	{ value = 'buffsAfterDebuffs', text = 'One row, debuffs first' },
}
-- buffIconSize isn't there until somebody touches it, then it's one of these
local AURA_SHARED = {
	IconSize = 'auraIconSize', Spacing = 'auraSpacing',
	ShowStack = 'auraShowStack', StackSize = 'auraStackSize',
	ShowCd = 'auraShowCd', CdSize = 'auraCdSize',
}
local AURA_UNSET = {
	AnchorPoint = 'BOTTOMLEFT', GrowthX = 'RIGHT', GrowthY = 'DOWN', OffsetX = 0, OffsetY = 0,
	MaxDuration = 0, SortMethod = 'default',
	StackPos = 'BOTTOMRIGHT', StackOffsetX = 0, StackOffsetY = 0,
	CdPos = 'CENTER', CdOffsetX = 0, CdOffsetY = 0,
	ShowDecimals = false, DecimalThreshold = 5,
}

-- what a frame can have different from the default tags
local OVERRIDES = { 'Position', 'TextSize', 'OffsetX', 'OffsetY' }
local TEXTS = {
	name = {
		prefix = 'name', label = 'Name', title = 'Name', sub = 'Unit name on the health bar', emptyTag = '[name]',
		shown = 'showName', color = 'nameColor', maxSize = 20,
	},
	health = {
		prefix = 'health', label = 'Health', title = 'Health text', sub = 'Health value on the bar', emptyTag = '[hp:short] • [perhp]%',
		shown = 'showHealthText', color = 'healthTextColor', maxSize = 20,
	},
	status = {
		prefix = 'status', label = 'Status', title = 'Status text', sub = 'Dead, Ghost or Offline over the bar', emptyTag = '[status]',
		defaultSub = 'Dead, Ghost, Offline, AFK and DND', shown = 'showStatusText', maxSize = 24,
	},
	power = {
		prefix = 'power', label = 'Power', title = 'Power text', sub = 'Resource value on the power bar', emptyTag = '[perpp]%',
		shown = 'showPowerText', color = 'powerTextColor', maxSize = 20,
	},
}
local STATUSES = { 'Dead', 'Ghost', 'Offline', 'AFK', 'DND' }

local TAG_GROUPS = {
	{ name = 'Names', tags = {
		{ '[name]', 'Full name', 'Bluetempest' },
		{ '[name:short]', 'Ten letters', 'Bluetempes' },
		{ '[name:short5]', 'Five letters', 'Bluet' },
		{ '[name:target>]', 'Name then target', 'Blue.. > Ragn..' },
		{ '[name5:target5>]', 'Both cut to five letters', 'Bluet > Ragni' },
		{ '[name8:target>]', 'Eight letters then the full target', 'Bluetemp > Ragnaros' },
	} },
	{ name = 'Health', tags = {
		{ '[hp]', 'Health', '75000' },
		{ '[hp:short]', 'Abbreviated', '75K' },
		{ '[maxhp]', 'Maximum', '100000' },
		{ '[maxhp:short]', 'Maximum abbreviated', '100K' },
		{ '[perhp]', 'Percent', '75' },
	} },
	{ name = 'Power', tags = {
		{ '[pp]', 'Power', '9000' },
		{ '[pp:short]', 'Abbreviated', '9K' },
		{ '[maxpp]', 'Maximum', '10000' },
		{ '[maxpp:short]', 'Maximum abbreviated', '10K' },
		{ '[perpp]', 'Percent', '60' },
		{ '[powertype]', 'Type', 'Mana' },
	} },
	{ name = 'Mana', tags = {
		{ '[mana]', 'Mana', '8000' },
		{ '[mana:short]', 'Abbreviated', '8K' },
		{ '[maxmana]', 'Maximum', '10000' },
		{ '[permana]', 'Percent', '80' },
	} },
	{ name = 'Player', tags = {
		{ '[class]', 'Class in capitals', 'HUNTER' },
		{ '[classname]', 'Class name', 'Hunter' },
		{ '[race]', 'Race', 'Night Elf' },
		{ '[level]', 'Level', '80' },
		{ '[spec]', 'Specialization', 'Marksmanship' },
		{ '[itemlevel]', 'Item level', '639' },
		{ '[title]', 'Title', 'the Exalted' },
		{ '[role]', 'Role icon', 'icon' },
		{ '[role:text]', 'Role text', 'DPS' },
	} },
	{ name = 'Creature', tags = {
		{ '[creature]', 'Pet family or creature type', 'Cat' },
		{ '[creaturefamily]', 'Pet family', 'Cat' },
		{ '[creaturetype]', 'Creature type', 'Beast' },
		{ '[classification]', 'Classification', 'Boss' },
		{ '[difficulty]', 'Instance difficulty', 'Mythic' },
	} },
	{ name = 'Status', tags = {
		{ '[status]', 'Dead, ghost or offline', 'Dead' },
		{ '[dead]', 'Dead', 'Dead' },
		{ '[offline]', 'Disconnected', 'Offline' },
		{ '[afk]', 'Away', 'AFK' },
		{ '[combat]', 'In combat', '!' },
		{ '[resting]', 'Resting', 'zzz' },
	} },
	{ name = 'Live', tags = {
		{ '[combattime]', 'Combat timer', '01:23' },
		{ '[threat]', 'Threat on the target', '42%' },
		{ '[range]', 'Distance to the unit', '25-30' },
	} },
	{ name = 'Other', tags = {
		{ '[server]', 'Realm', 'Kazzak' },
		{ '[absorbs]', 'Absorb shield', '5K' },
		{ '[hpabsorb]', 'Health plus absorb', '492000' },
		{ '[hpabsorb:short]', 'Health plus absorb abbreviated', '492K' },
		{ '[target]', 'Target name', 'Ragnaros' },
		{ '[group]', 'Raid group', '3' },
	} },
}

local selected = 'appearance'
local tagUnit = 'player'
local tagsTab = 1
local preview
local fonts, textures

local function Settings()
	return BUI.GetDB().unitFrames
end

local function IsGroupPane(id)
	return ContainsIf(BUI.GroupFramesPage.items, function(item) return item.id == id end)
end

local function RefreshPreview()
	if preview then preview:Update() end
end

local function Offset(db, label, key, range)
	return Kit.Pixels(Option(db, label, key, { min = -range, max = range, step = 1 }))
end

local function AskReload(title, message)
	Modals.Confirm({
		parent = Kit.Window().frame,
		title = title,
		message = message,
		confirmText = 'Reload', cancelText = 'Later',
		onConfirm = BUI.Reload,
	})
end

local function TagInput(db, key, placeholder)
	return {
		kind = 'input', width = TAG_INPUT_WIDTH, placeholder = placeholder,
		get = function() return db[key] or '' end,
		set = function(text) db[key] = text ~= '' and text or nil end,
	}
end

local function PreviewEye(unitKey, spotlight)
	local function IsShown()
		return UnitFrames.IsPreviewShown(unitKey) and (not spotlight or UnitFrames.GetPreviewSpotlight() == spotlight)
	end
	return Eye('Show a movable preview of this frame in the world', IsShown, function(value)
		UnitFrames.SetPreviewSpotlight(value and spotlight or nil)
		if not value then
			UnitFrames.HidePreview(unitKey)
		elseif UnitFrames.IsPreviewShown(unitKey) then
			UnitFrames.UpdatePreviews()
		else
			UnitFrames.ShowPreview(unitKey)
		end
		RefreshPreview()
	end)
end

local function DispelPreviewEye()
	return Eye('Cycle the dispel colors on your frame', UnitFrames.IsDispelPreviewing, function(value)
		if value then UnitFrames.StartDispelPreview() else UnitFrames.StopDispelPreview() end
	end)
end

-- target and pet can copy the player frame, these stay their own
local UNMIRRORED = tInvert({
	'enabled', 'width', 'height', 'position', 'spacing', 'growthDirection', 'customName',
	'anchorFrame', 'anchorPoint', 'anchorOffsetX', 'anchorOffsetY', 'matchAnchorWidth', 'matchAnchorHeight',
})

local function IsMirrored(key)
	return not UNMIRRORED[key] and not tostring(key):find('^_')
end

local function Mirror(source, destination)
	for key, value in pairs(source) do
		if IsMirrored(key) then
			destination[key] = type(value) == 'table' and CopyTable(value) or value
		end
	end
end

local function IsDriven(unitKey)
	local stash = Settings()._syncStash
	return stash ~= nil and stash[unitKey] ~= nil
end

-- the player has settings the others never had, those go back to the defaults
local function Unmirror(saved, unitSettings)
	for key in pairs(unitSettings) do
		if IsMirrored(key) then unitSettings[key] = nil end
	end
	Mirror(BUI.FactoryOf(unitSettings) or {}, unitSettings)
	Mirror(saved, unitSettings)
end

local function SetDriven(unitKey, driven)
	if driven == IsDriven(unitKey) then return end

	local settings = Settings()
	settings._syncStash = settings._syncStash or {}
	local stash = settings._syncStash
	if driven then
		stash[unitKey] = {}
		Mirror(settings[unitKey], stash[unitKey])
		Mirror(settings.player, settings[unitKey])
	else
		Unmirror(stash[unitKey], settings[unitKey])
		stash[unitKey] = nil
	end
end

local function ApplySync()
	local settings = Settings()
	local isOn = settings.syncPlayerTarget == true
	SetDriven('target', isOn)
	SetDriven('pet', isOn and not settings.excludePetFromSync)
end

local function PropagatePlayer()
	local settings = Settings()
	if IsDriven('target') then Mirror(settings.player, settings.target) end
	if IsDriven('pet') then Mirror(settings.player, settings.pet) end
end

local RefreshFrames = BUI.Dispatcher.NewDelayed(function()
	PropagatePlayer()
	UnitFrames.Refresh()
	UnitFrames.UpdatePreviews()
	RefreshPreview()
end, 0.1)

local function RefreshFilters()
	UnitFrames.InvalidateFilterCache()
	PropagatePlayer()
	for unitType in pairs(UnitFrames.AURA_UNITS) do
		local frame = UnitFrames[unitType]
		if frame then UnitFrames.RefreshAuraLayout(frame) end
	end
	UnitFrames.EachBoss(UnitFrames.RefreshAuraLayout)
	UnitFrames.UpdatePreviews()
	RefreshPreview()
end

local function StagePair(stage, captions)
	local playerX, targetX = UnitFrames.StagePair(stage, PREVIEW.pairWidth, PREVIEW.frame, PREVIEW.gap)
	for index, x in ipairs({ playerX, targetX }) do
		captions[index]:ClearAllPoints()
		captions[index]:SetPoint('CENTER', stage, 'CENTER', x, 16 - PREVIEW.height / 2)
		captions[index]:Show()
	end
end

local function StageBosses(stage)
	local boss = Settings().boss
	local first, _, height = UnitFrames.StageInto(stage, 'boss', 1, PREVIEW.width, PREVIEW.boss)
	local second = UnitFrames.StageInto(stage, 'boss', 2, PREVIEW.width, PREVIEW.boss)
	local offset = (height + boss.spacing * first:GetScale()) / 2
	if boss.growthDirection ~= 'DOWN' then offset = -offset end
	UnitFrames.PlaceStaged(first, stage, 0, offset)
	UnitFrames.PlaceStaged(second, stage, 0, -offset)
end

local function BuildPreview(band, kit)
	local group = BUI.GroupPreview(band, kit)
	local stage = CreateFrame('Frame', nil, band)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	local captions = { kit.Text(stage, 'PLAYER', 9, 'faint'), kit.Text(stage, 'TARGET', 9, 'faint') }
	local note = kit.Text(stage, '', 12, 'muted')
	note:SetPoint('CENTER')

	function band:Update()
		local isGroup = selected == 'party' or selected == 'raid'
		group:SetShown(isGroup)
		stage:SetShown(not isGroup)
		if isGroup then return group:Paint(selected) end

		note:SetText('')
		for _, caption in ipairs(captions) do caption:Hide() end
		if UnitFrames.StageLocked() then return note:SetText('Preview after combat') end

		UnitFrames.ClearStage(stage)
		if IsGroupPane(selected) then
			note:SetText('Open Party or Raid to see them here')
		elseif selected == 'appearance' or selected == 'filters' then
			StagePair(stage, captions)
		elseif selected == 'boss' or selected == 'tags' and tagUnit == 'boss' then
			StageBosses(stage)
		else
			local frame = UnitFrames.StageInto(stage, selected == 'tags' and tagUnit or selected, nil, PREVIEW.width, PREVIEW.frame)
			UnitFrames.PlaceStaged(frame, stage, 0, 0)
		end
	end
	function band:ShowHidden(polarity)
		group:SetHiddenKind(polarity)
		band:Update()
	end
	band:HookScript('OnShow', band.Update)
	UnitFrames.WatchStage(stage, function() band:Update() end)
	return band
end

local function AddLookRow(grid, settings, page)
	grid:AddTools('Look and behavior', 'Texture, font, tooltips, targeting and sync', {
		{ icon = 'text', title = 'Look', options = {
			Option(settings, 'Bar texture', 'texture', { entries = textures, width = WIDE_MENU }),
			Option(settings, 'Font', 'font', { entries = fonts, width = WIDE_MENU }),
		} },
		{ title = 'Behavior', options = {
			OnUnlessOff(settings, 'Tooltips on the frame and its auras', 'showTooltips'),
			OnUnlessOff(settings, 'Clicking a frame targets its unit', 'clickToTarget', { onChange = UnitFrames.ApplyClickToTarget }),
			Toggle(BUI.GetDB().general, 'Abbreviate numbers with one decimal, 7.5K', 'showDecimalAbbreviations', {
				onChange = UnitFrames.RefreshAbbreviationSetting,
			}),
			Toggle(settings, 'Target and pet copy the player frame look', 'syncPlayerTarget', { separator = true }),
			Toggle(settings, 'Keep the pet independent', 'excludePetFromSync'),
		} },
	}, function()
		ApplySync()
		RefreshFrames()
		RefreshPreview()
		page:Rebuild('target')
		page:Rebuild('pet')
	end)
end

local function FillOpacity(settings)
	local function Percent(source) return math.floor(source.healthBarAlpha * 100) end
	return {
		label = 'Fill opacity %', min = 0, max = 100, step = 5,
		get = function() return Percent(settings) end,
		set = function(value) settings.healthBarAlpha = value / 100 end,
		default = function() return Percent(BUI.FactoryOf(settings)) end,
	}
end

-- no color of its own until you pick one, it borrows the health background
local function PowerBackground(settings)
	local function Read(color) return color[1], color[2], color[3], color[4] or 1 end
	return Color(settings, 'Background', 'powerBgColor', {
		get = function() return Read(settings.powerBgColor or settings.bgColor) end,
		default = function() return Read(BUI.FactoryOf(settings).bgColor) end,
	})
end

local function BarGrid(ui, parent, width, page)
	local settings = Settings()
	local description = 'Texture, font, behavior, bar colors and absorbs. The eye shows a movable preview of the player frame.'
	local grid = ToolGrid(ui, parent, width, 'Frames', description, BAR_COLUMNS)
	AddLookRow(grid, settings, page)
	grid:AddTools('Health bar', 'Health, background and border colors', {
		Color(settings, 'Health', 'healthColor'),
		Color(settings, 'Background', 'bgColor'),
		Color(settings, 'Border', 'borderColor'),
		{ title = 'Health bar', options = { Toggle(settings, 'Fill with the class color', 'classColorHealth') } },
	}, RefreshFrames)
	grid:AddTools('Transparent health', 'See through health fill', {
		{ title = 'Transparent health', options = { FillOpacity(settings) } },
		Toggle(settings, nil, 'transparentHealth'),
	}, RefreshFrames)
	for _, absorb in ipairs(ABSORBS) do
		grid:AddTools(absorb.title, absorb.sub, {
			Color(settings, 'Fill color', absorb.prefix .. 'Color'),
			{ title = absorb.title, options = {
				Option(settings, 'Texture', absorb.prefix .. 'Overlay', { entries = ABSORB_TEXTURES }),
				Option(settings, 'Direction', absorb.prefix .. 'Direction', { entries = ABSORB_DIRECTIONS }),
			} },
			PreviewEye('player', absorb.spotlight),
			OnUnlessOff(settings, nil, absorb.prefix .. 'Enabled'),
		}, RefreshFrames)
	end
	grid:AddTools('Power bar', 'Power fill and background colors', {
		Color(settings, 'Power', 'powerColor'),
		PowerBackground(settings),
		{ title = 'Power bar', options = {
			Toggle(settings, 'Color by resource type, mana blue, energy yellow', 'classColorPower'),
			Toggle(settings, 'Color by class or reaction', 'useClassColorPowerBar'),
		} },
	}, RefreshFrames)
	return grid
end

local function DispelColor(typeName, tooltip)
	local key = BUI.AuraEngine.DispelColorKey(typeName)
	local stored = BUI.Colors.GetStore()[key]
	return {
		kind = 'swatch', tooltip = tooltip, opacity = true,
		get = function() return stored.r, stored.g, stored.b, stored.a end,
		set = function(red, green, blue, alpha) stored.r, stored.g, stored.b, stored.a = red, green, blue, alpha end,
		default = function() return BUI.Colors.Default(key) end,
	}
end

local function DispelGrid(ui, parent, width)
	local settings = Settings()
	local player = settings.player
	local function Refresh()
		RefreshFrames()
		UnitFrames.RefreshDispelPreview()
		BUI.GroupFrames.Refresh('party')
		BUI.GroupFrames.Refresh('raid')
	end

	local grid = ToolGrid(ui, parent, width, 'Dispels', 'Color your own frame when a dispellable debuff lands.', DISPEL_COLUMNS)
	grid:AddTools('Dispel highlight', 'Frame reaction to a dispellable debuff', {
		{ title = 'Dispel highlight', options = {
			Option(player, 'Style', 'debuffHighlightStyle', { entries = DISPEL_STYLES }),
			Option(player, 'Show', 'debuffHighlightClassFilter', { entries = DISPEL_SOURCES }),
			Option(settings, 'Bar tint opacity %', 'dispelOpacity', { min = 0, max = 100, step = 5 }),
			Toggle(settings, 'Blend multiple types instead of showing the top one', 'dispelBlend', { separator = true }),
		} },
		DispelPreviewEye(),
		Toggle(player, nil, 'debuffHighlightBar'),
	}, Refresh)

	local tools = {}
	for index, typeName in ipairs(DISPEL_TYPES) do tools[index] = DispelColor(typeName, typeName .. ', shared with the party and raid frames') end
	table.insert(tools, { title = 'Type colors', options = {
		Toggle(player, 'Cleanse callouts, FD, TURT and SF prompts', 'debuffHighlightTypeText'),
	} })
	table.insert(tools, DispelPreviewEye())
	grid:AddTools('Type colors', 'One color per debuff type, shared with the party and raid frames', tools, Refresh)
	return grid
end

local function IconTool(settings, title, prefix, maxSize)
	return { title = title, options = {
		Option(settings, 'Position', prefix .. 'Position', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Option(settings, 'Size', prefix .. 'Size', { min = 8, max = maxSize, step = 1 }),
		Offset(settings, 'Horizontal', prefix .. 'OffsetX', ICON_RANGE),
		Offset(settings, 'Vertical', prefix .. 'OffsetY', ICON_RANGE),
	} }
end

local function IndicatorGrid(ui, parent, width)
	local settings = Settings()
	local grid = ToolGrid(ui, parent, width, 'Indicators', 'Icons layered on every frame.', INDICATOR_COLUMNS)
	grid:AddTools('Raid icon', 'Raid target marker on each frame', {
		IconTool(settings, 'Raid icon', 'raidIcon', 50),
		{
			get = function() return settings.raidIconMode ~= 'off' end,
			set = function(value) settings.raidIconMode = value and 'icon' or 'off' end,
			default = function() return BUI.FactoryOf(settings).raidIconMode ~= 'off' end,
		},
	}, RefreshFrames)
	grid:AddTools('Leader icon', 'Leader and assist crown on the frames', {
		IconTool(settings, 'Leader icon', 'leaderIcon', 32),
		OnUnlessOff(settings, nil, 'leaderIconEnabled'),
	}, RefreshFrames)
	return grid
end

local function ReferenceGrid(ui, parent, width)
	local grid = ui.Grid(parent, width, {
		title = 'Tag reference',
		description = 'Every text tag with a sample. Search by name or tag, then click a tag and press Ctrl+C to copy it.',
		columns = {
			{ title = '#', width = 40, align = 'RIGHT' },
			{ title = 'Name', width = math.floor(width * 0.36) },
			{ title = 'Sample', width = math.floor(width * 0.30) },
			{ title = 'Tag' },
		},
	})
	local line = 0
	for _, group in ipairs(TAG_GROUPS) do
		grid:AddGroup(group.name)
		for _, entry in ipairs(group.tags) do
			local tag, name, sample = unpack(entry)
			line = line + 1
			grid:AddLine({
				{ text = tostring(line), role = 'faint' },
				name,
				{ text = sample, role = 'muted' },
				{ copy = tag },
			}, strjoin(' ', name, sample, tag))
		end
	end
	return grid
end

local function IsSameColor(first, second)
	return first[1] == second[1] and first[2] == second[2] and first[3] == second[3] and (first[4] or 1) == (second[4] or 1)
end

local function IsDefaultChanged(settings, text)
	local factory, prefix = BUI.FactoryOf(settings), text.prefix
	for _, suffix in ipairs(OVERRIDES) do
		if settings[prefix .. suffix] ~= factory[prefix .. suffix] then return true end
	end
	if settings[prefix .. 'Format'] ~= factory[prefix .. 'Format'] then return true end
	if text.color then return not IsSameColor(settings[text.color], factory[text.color]) end
	for status, color in pairs(factory.statusColors) do
		if not IsSameColor(settings.statusColors[status], color) then return true end
	end
	return false
end

local function RestoreDefault(settings, text)
	local factory, prefix = BUI.FactoryOf(settings), text.prefix
	for _, suffix in ipairs(OVERRIDES) do settings[prefix .. suffix] = factory[prefix .. suffix] end
	settings[prefix .. 'Format'] = factory[prefix .. 'Format']
	if text.color then
		settings[text.color] = CopyTable(factory[text.color])
	else
		for status, color in pairs(factory.statusColors) do settings.statusColors[status] = CopyTable(color) end
	end
end

local function AddDefaultRow(ui, grid, text, after)
	local settings, prefix = Settings(), text.prefix
	local tools = {}
	if text.color then
		tools[1] = Color(settings, 'Text color', text.color)
	else
		for index, status in ipairs(STATUSES) do tools[index] = Color(settings.statusColors, status, status) end
	end

	local input = TagInput(settings, prefix .. 'Format', text.emptyTag)
	input.square = true
	local reset = BUI.ResetTool(ui, 'Changed from the factory default, click to restore it', function() return IsDefaultChanged(settings, text) end, function()
		RestoreDefault(settings, text)
		after()
	end)
	reset.slot = 'reset'
	tAppendAll(tools, {
		input,
		{ icon = 'text', title = text.label, options = {
			Option(settings, 'Text size', prefix .. 'TextSize', { min = 8, max = text.maxSize, step = 1 }),
		} },
		Kit.Position({
			Option(settings, 'Anchor', prefix .. 'Position', { entries = BUI.C.TEXT_PLACEMENT_OPTIONS }),
			Offset(settings, 'Horizontal', prefix .. 'OffsetX', TEXT_RANGE),
			Offset(settings, 'Vertical', prefix .. 'OffsetY', TEXT_RANGE),
		}),
		reset,
	})
	grid:AddTools(text.label, text.defaultSub or text.sub, tools, after)
end

local function DefaultTagsGrid(ui, parent, width, page)
	local function Refresh()
		RefreshFrames()
		for _, unit in ipairs(UNITS) do page:Rebuild(unit.key) end
		Repaint()
	end
	local function RefreshStatus()
		Refresh()
		UnitFrames.RefreshLifeVisuals()
		BUI.GroupFrames.RefreshAll()
	end

	local description = 'Format, color, size and position every frame falls back on. Type in a format box to change it. A frame overrides only what it changes on its own pane.'
	local grid = ToolGrid(ui, parent, width, 'Default tags', description, DEFAULT_TAG_COLUMNS)
	AddDefaultRow(ui, grid, TEXTS.name, Refresh)
	AddDefaultRow(ui, grid, TEXTS.health, Refresh)
	AddDefaultRow(ui, grid, TEXTS.power, Refresh)
	AddDefaultRow(ui, grid, TEXTS.status, RefreshStatus)
	return grid
end

local function NewTag(index)
	return {
		name = 'Tag ' .. index, tag = '[name]', enabled = true,
		point = 'CENTER', x = 0, y = 0,
		fontSize = 12, color = { 1, 1, 1, 1 },
		drawLayer = 'OVERLAY', drawSubLevel = 0,
	}
end

local function TagTextOptions(entry, page)
	return {
		Color(entry, 'Text color', 'color'),
		{
			label = 'Name', kind = 'input', placeholder = 'Name',
			get = function() return entry.name or '' end,
			set = function(text)
				entry.name = text ~= '' and text or nil
				page:RebuildCurrent()
			end,
		},
		{
			label = 'Tag', kind = 'input', placeholder = '[name]',
			get = function() return entry.tag or '' end,
			set = function(text)
				entry.tag = text
				page:RebuildCurrent()
			end,
		},
		{
			label = 'Font', entries = fonts,
			get = function() return entry.font or BUI.C.GLOBAL_OPTION end,
			set = function(value) entry.font = value ~= BUI.C.GLOBAL_OPTION and value or nil end,
		},
		Option(entry, 'Size', 'fontSize', { min = 6, max = 48, step = 1 }),
		Option(entry, 'Layer', 'drawLayer', { entries = LAYERS }),
		Option(entry, 'Sublevel', 'drawSubLevel', { min = -7, max = 7, step = 1 }),
	}
end

local function AddTagRow(board, tags, index, page)
	local entry = tags[index]
	local label = entry.name or ('Tag ' .. index)
	local function Remove()
		table.remove(tags, index)
		RefreshFrames()
		page:RebuildCurrent()
	end
	board:AddTools(label, entry.tag or '', {
		{ icon = 'text', title = label, options = TagTextOptions(entry, page) },
		Kit.Position({
			Option(entry, 'Anchor', 'point', { entries = BUI.C.ANCHOR_POINT_OPTIONS_SHORT }),
			Offset(entry, 'Horizontal', 'x', TAG_RANGE),
			Offset(entry, 'Vertical', 'y', TAG_RANGE),
		}),
		OnUnlessOff(entry, nil, 'enabled'),
		{ slot = 'erase', icon = 'x', size = Layout.ERASE_SIZE, hover = 'danger', tooltip = 'Remove this tag', onClick = function()
			Modals.Confirm({
				parent = Kit.Window().frame,
				title = 'Remove ' .. label,
				message = 'Remove this tag from the frame? There is no undo.',
				confirmText = 'Remove', cancelText = 'Cancel',
				onConfirm = Remove,
			})
		end },
	}, RefreshFrames)
end

local function CustomTagsBoard(ui, parent, width, page)
	local tags = Settings()[tagUnit].customTags
	local units = {}
	for index, unit in ipairs(UNITS) do units[index] = { value = unit.key, text = unit.label } end

	local board = ui.Board(parent, width, {
		title = 'Custom tags',
		description = 'Extra text elements driven by tags, attached to one frame. The preview above shows them in place.',
	})
	board:AddTools('Frame', 'Which frame these tags belong to', {
		{ text = 'New tag', icon = 'plus', onClick = function()
			table.insert(tags, NewTag(#tags + 1))
			RefreshFrames()
			page:RebuildCurrent()
		end },
		{
			entries = units,
			get = function() return tagUnit end,
			set = function(value)
				tagUnit = value
				RefreshPreview()
				Kit.RebuildPane(page)
			end,
		},
	})
	for index in ipairs(tags) do AddTagRow(board, tags, index, page) end
	if #tags == 0 then board:AddRow('No custom tags yet', 'Use New tag to add one to this frame') end
	return board
end

local function TagBoards(ui, parent, width, page)
	local strip = CreateFrame('Frame', nil, parent)
	strip:SetWidth(width)
	local top, Select = ui.Tabs(strip, 0, { 'Reference sheet', 'Default tags', 'Custom tags' }, function(index)
		if index == tagsTab then return end
		tagsTab = index
		page:RebuildCurrent()
	end)
	strip:SetHeight(top + TAB_STRIP_GAP)
	Select(tagsTab)
	local boards = { ReferenceGrid, DefaultTagsGrid, CustomTagsBoard }
	return { strip, boards[tagsTab](ui, parent, width, page) }
end

local function FilterBoards(ui, parent, width, page)
	local filters = BUI.GetDB().auraFilters
	local shared = ui.Board(parent, width, { title = 'Filters', description = 'Pinned auras always show, blacklisted auras never do.' })
	AuraLists.ShareCell(shared, 'Share blacklists with the group frames')
	local hidePets = Toggle(filters, "Hide my pet's debuffs", 'hidePetDebuffs', { onChange = RefreshFilters })
	shared:AddSwitch(hidePets.label, hidePets.get, hidePets.set, 'Pet and summon debuffs stay off')
	return {
		shared,
		AuraLists.Pinned(ui, parent, width, page, {
			polarity = 'HELPFUL', title = 'Pinned buffs', list = filters.buffWhitelist, onChange = RefreshFilters,
			description = 'Shown first on friendly units, on top of the buffs you picked under What shows. Blizzard does not let addons pick out enemy buffs by spell.',
			only = Toggle(filters, 'Only show pinned buffs', 'buffWhitelistOnly', {
				tip = 'Only your pinned buffs show. Enemies then show no buffs, since Blizzard blocks picking their buffs by spell',
			}),
			anyone = Toggle(filters, "Show anyone's pinned buffs", 'buffPinsAnyone', { tip = 'Off shows only the ones you or your pet cast' }),
		}),
		AuraLists.Blacklist(ui, parent, width, page, {
			scope = 'unit', polarity = 'HELPFUL', title = 'Buff blacklist', onChange = RefreshFilters,
			description = 'Buffs that never show on friendly unit frames. Blizzard does not let addons hide enemy buffs by spell.',
		}),
		AuraLists.Pinned(ui, parent, width, page, {
			polarity = 'HARMFUL', title = 'Pinned debuffs', list = filters.debuffWhitelist, onChange = RefreshFilters,
			description = 'Shown first on enemies, on top of the debuffs you picked under What shows. Blizzard does not let addons pick out debuffs on you or your group by spell.',
			only = Toggle(filters, 'Only show pinned debuffs', 'debuffWhitelistOnly', {
				tip = 'Only your pinned debuffs show. You and your group then show no debuffs, since Blizzard blocks picking those by spell',
			}),
			anyone = Toggle(filters, "Show anyone's pinned debuffs", 'debuffPinsAnyone', { tip = 'Off shows only the ones you or your pet cast' }),
		}),
		AuraLists.Blacklist(ui, parent, width, page, {
			scope = 'unit', polarity = 'HARMFUL', title = 'Debuff blacklist', onChange = RefreshFilters,
			description = 'Debuffs that never show on the unit frames.',
		}),
	}
end

local AXES = { posX = 'x', posY = 'y' }

local function Place(unitSettings, axis, value)
	local position = unitSettings.position
	position[axis], position.point, position.relPoint = value, 'CENTER', 'CENTER'
end

-- the unit frames keep x and y one table deeper than the position box wants them
local function FlatSettings(unitSettings, frame)
	return setmetatable({}, {
		__index = function(_, key)
			if AXES[key] then return unitSettings.position[AXES[key]] end
			return unitSettings[key]
		end,
		__newindex = function(_, key, value)
			if AXES[key] then return Place(unitSettings, AXES[key], value) end
			if key == 'anchorFrame' and BUI.Anchor.WouldCycle(frame, BUI.ResolveAnchorFrame(value)) then return end
			unitSettings[key] = value
		end,
	})
end

local function AxisOption(unitSettings, label, axis, range)
	return Kit.Pixels({
		label = label, min = -range, max = range, step = 1,
		get = function() return unitSettings.position[axis] end,
		set = function(value) Place(unitSettings, axis, value) end,
	})
end

local function PositionTool(unitKey, unitSettings)
	if unitKey == 'boss' then
		return Kit.Position({
			AxisOption(unitSettings, 'Horizontal', 'x', POSITION_RANGE_X),
			AxisOption(unitSettings, 'Vertical', 'y', POSITION_RANGE_Y),
		})
	end

	local frame = UnitFrames[unitKey]
	local choices = BUI.AnchorFramesExcept('BUI_' .. unitKey:gsub('^%l', string.upper) .. 'Frame')
	if unitKey == 'targettarget' then
		choices = {
			{ tag = 'BUI_TargetFrame', desc = 'Target frame' },
			{ tag = 'BUI_PlayerFrame', desc = 'Player frame' },
			{ tag = 'BUI_FocusFrame', desc = 'Focus frame' },
		}
	end
	return BUI.PositionTool(FlatSettings(unitSettings, frame), {
		frames = tFilter(choices, function(choice) return not BUI.Anchor.WouldCycle(frame, BUI.Anchor.Find(choice.tag)) end, true),
		noCenter = true, matchWidth = true, matchHeight = true,
		rangeX = POSITION_RANGE_X, rangeY = POSITION_RANGE_Y,
	})
end

local function AddColorRow(grid, unitSettings, title, sub, colorLabel, key)
	grid:AddTools(title, sub, {
		Color(unitSettings, colorLabel, key .. 'Color'),
		Toggle(unitSettings, nil, key),
	}, RefreshFrames)
end

local function AddPetColors(grid)
	local settings = Settings()
	grid:AddTools('Pet colors', 'Health, power, backgrounds and border', {
		Color(settings, 'Health', 'petHealthColor'),
		Color(settings, 'Health background', 'petBgColor'),
		Color(settings, 'Power', 'petPowerColor'),
		Color(settings, 'Power background', 'petPowerBgColor'),
		Color(settings, 'Border', 'petBorderColor'),
	}, RefreshFrames)
end

local function AddPortraitRow(grid, unitSettings)
	grid:AddTools('Portrait', 'A face at the end of the frame, or a 3D model in the bar', {
		Option(unitSettings, nil, 'portrait', { entries = PORTRAITS, width = 140, slot = 'swatch' }),
		{ title = 'Portrait', options = {
			Option(unitSettings, 'Zoom %', 'portraitZoom', {
				min = 50, max = 300, step = 5,
				disabled = function() return unitSettings.portrait ~= 'behind' end,
			}),
			Toggle(unitSettings, 'Class icon instead of the face', 'portraitClassIcon', {
				disabled = function() return unitSettings.portrait ~= 'inside' end,
			}),
		} },
	}, RefreshFrames)
end

local function FrameGrid(ui, parent, width, unit)
	local key = unit.key
	local unitSettings = Settings()[key]
	local description = unit.description
	if IsDriven(key) then
		description = description .. ' This frame copies the player frame, turn off the sync on Appearance to edit it on its own.'
	end

	local grid = ToolGrid(ui, parent, width, unit.title, description, FRAME_COLUMNS)
	grid:AddTools('Frame', 'Position, size, preview and on or off', {
		PositionTool(key, unitSettings),
		{ icon = 'resize', title = unit.title, options = {
			Option(unitSettings, 'Width', 'width', { min = 50, max = 1500, step = 1 }),
			Option(unitSettings, 'Height', 'height', { min = 1, max = 500, step = 1 }),
		} },
		{ title = unit.title, options = {
			Toggle(unitSettings, 'Hide the raid icon', 'hideRaidIcon'),
			Toggle(unitSettings, 'Hide the level', 'hideLevel'),
		} },
		PreviewEye(key),
		OnUnlessOff(unitSettings, nil, 'enabled'),
	}, RefreshFrames)
	grid:AddTools('Power bar', 'Resource bar under the health bar', {
		{ icon = 'resize', title = 'Power bar', options = { Option(unitSettings, 'Bar height', 'powerHeight', { min = 1, max = 20, step = 1 }) } },
		Toggle(unitSettings, nil, 'showPower'),
	}, RefreshFrames)
	if key == 'player' or key == 'target' then AddPortraitRow(grid, unitSettings) end

	if key == 'player' then
		AddColorRow(grid, unitSettings, 'Power prediction', 'Preview the power cost of your cast', 'Prediction color', 'powerPrediction')
		AddColorRow(grid, unitSettings, 'Combat border', 'Recolor the border while in combat', 'Combat border color', 'combatBorder')
		AddColorRow(grid, unitSettings, 'Aggro border', 'Recolor the border when you have aggro', 'Aggro border color', 'aggroBorder')
	elseif key == 'boss' then
		AddColorRow(grid, unitSettings, 'Target border', 'Outline on the boss you target', 'Border color', 'targetBorder')
		AddColorRow(grid, unitSettings, 'Mouseover border', 'Outline on the boss under your mouse', 'Border color', 'mouseoverBorder')
	elseif key == 'pet' then
		AddPetColors(grid)
	end
	if key == 'target' or key == 'focus' or key == 'boss' then
		grid:AddTools('Range fade', 'Fade the frame while the unit is out of your range', {
			Option(unitSettings, 'In range opacity', 'rangeInsideAlpha', ALPHA),
			Option(unitSettings, 'Out of range opacity', 'rangeOutsideAlpha', ALPHA),
			Toggle(unitSettings, nil, 'rangeFade'),
		}, RefreshFrames)
	end
	return grid
end

-- empty on the frame means the default tags
local function Inherit(unitSettings, label, key, extra)
	return Mixin({
		label = label,
		get = function()
			if unitSettings[key] ~= nil then return unitSettings[key] end
			return Settings()[key]
		end,
		set = function(value) unitSettings[key] = value end,
	}, extra)
end

local function TextPlacement(unitSettings, text, options)
	local prefix, offset = text.prefix, { min = -TEXT_RANGE, max = TEXT_RANGE, step = 1 }
	tAppendAll(options, {
		Inherit(unitSettings, 'Position', prefix .. 'Position', { entries = BUI.C.TEXT_PLACEMENT_OPTIONS, separator = #options > 0 }),
		Inherit(unitSettings, 'Text size', prefix .. 'TextSize', { min = 8, max = text.maxSize, step = 1 }),
		Kit.Pixels(Inherit(unitSettings, 'Horizontal', prefix .. 'OffsetX', offset)),
		Kit.Pixels(Inherit(unitSettings, 'Vertical', prefix .. 'OffsetY', offset)),
	})
	return { icon = 'text', title = text.title, options = options }
end

local function FollowTool(ui, unitSettings, prefix)
	local settings = Settings()
	local function HasOverrides()
		return ContainsIf(OVERRIDES, function(suffix)
			local own = unitSettings[prefix .. suffix]
			return own ~= nil and own ~= settings[prefix .. suffix]
		end)
	end
	local tool = BUI.ResetTool(ui, 'This frame overrides the default size or position, click to follow the defaults again', HasOverrides, function()
		for _, suffix in ipairs(OVERRIDES) do unitSettings[prefix .. suffix] = nil end
		RefreshFrames()
		Repaint()
	end)
	tool.slot = 'reset'
	return tool
end

local function AddTextRow(ui, grid, unitSettings, text, colors, extra)
	local key = text.prefix .. 'Format'
	local tools = { TagInput(unitSettings, key, Settings()[key] or text.emptyTag) }
	tAppendAll(tools, colors)
	tAppendAll(tools, {
		TextPlacement(unitSettings, text, extra),
		FollowTool(ui, unitSettings, text.prefix),
		Toggle(unitSettings, nil, text.shown),
	})
	grid:AddTools(text.label, text.sub, tools, RefreshFrames)
end

local function TextGrid(ui, parent, width, unitKey)
	local unitSettings = Settings()[unitKey]
	local description = 'Name, health, status and power texts. Type a tag to override the default for this frame, leave it empty to follow the Tags pane.'
	local grid = ToolGrid(ui, parent, width, 'Text', description, TEXT_COLUMNS)
	local nameColors = {
		Color(unitSettings, 'Friendly', 'friendlyNameColor'),
		Color(unitSettings, 'Neutral', 'neutralNameColor'),
		Color(unitSettings, 'Hostile', 'hostileNameColor'),
	}
	local nameOptions = { Toggle(unitSettings, 'Class or reaction color', 'classColorName') }
	if unitKey == 'player' or unitKey == 'pet' then
		table.insert(nameOptions, Option(unitSettings, 'Custom name', 'customName', { kind = 'input', width = NAME_INPUT_WIDTH, placeholder = 'Real name' }))
	end
	AddTextRow(ui, grid, unitSettings, TEXTS.name, nameColors, nameOptions)
	AddTextRow(ui, grid, unitSettings, TEXTS.health, {}, {})
	AddTextRow(ui, grid, unitSettings, TEXTS.status, {}, {})
	AddTextRow(ui, grid, unitSettings, TEXTS.power, {}, {})
	return grid
end

local function AuraOption(unitSettings, prefix, label, name, extra)
	local key, sharedKey = prefix .. name, AURA_SHARED[name]
	return Mixin({
		label = label,
		get = function()
			if unitSettings[key] ~= nil then return unitSettings[key] end
			if sharedKey then return unitSettings[sharedKey] end
			return AURA_UNSET[name]
		end,
		set = function(value) unitSettings[key] = value end,
	}, extra or {})
end

local function AuraOffset(unitSettings, prefix, label, name, range)
	return Kit.Pixels(AuraOption(unitSettings, prefix, label, name, { min = -range, max = range, step = 1 }))
end

-- a new corner turns the growth with it
local function AuraAnchorOption(unitSettings, prefix)
	return AuraOption(unitSettings, prefix, 'Anchor point', 'AnchorPoint', { entries = BUI.C.ANCHOR_POINT_OPTIONS, set = function(value)
		unitSettings[prefix .. 'AnchorPoint'] = value
		if value:find('RIGHT') then
			unitSettings[prefix .. 'GrowthX'] = 'LEFT'
		elseif value:find('LEFT') then
			unitSettings[prefix .. 'GrowthX'] = 'RIGHT'
		end
		if value:find('TOP') then
			unitSettings[prefix .. 'GrowthY'] = 'UP'
		elseif value:find('BOTTOM') then
			unitSettings[prefix .. 'GrowthY'] = 'DOWN'
		end
	end })
end

local function AuraSizeOptions(unitSettings, prefix)
	local maxKey = prefix == 'debuff' and 'maxDebuffs' or 'maxBuffs'
	local function Most() return unitSettings[maxKey] or 8 end

	return {
		AuraOption(unitSettings, prefix, 'Icon size', 'IconSize', { min = 12, max = 80, step = 1 }),
		AuraOption(unitSettings, prefix, 'Spacing', 'Spacing', { min = 0, max = 10, step = 1 }),
		{
			label = 'Max of each kind', min = 1, max = prefix == 'debuff' and 16 or 32, step = 1,
			get = Most,
			set = function(value) unitSettings[maxKey] = value end,
		},
		AuraOption(unitSettings, prefix, 'Hide longer than', 'MaxDuration', { entries = AuraLists.MAX_DURATIONS }),
		-- never set means they all go in one row
		AuraOption(unitSettings, prefix, 'Per row', 'sPerRow', {
			min = 1, max = 16, step = 1,
			get = function() return unitSettings[prefix .. 'sPerRow'] or Most() end,
		}),
	}
end

local function AuraTextOptions(unitSettings, prefix)
	local options = {
		AuraOption(unitSettings, prefix, 'Sort by', 'SortMethod', { entries = BUI.AuraEngine.SortMethodItems() }),
		AuraOption(unitSettings, prefix, 'Stack count', 'ShowStack'),
		AuraOption(unitSettings, prefix, 'Stack size', 'StackSize', { min = 6, max = 32, step = 1 }),
		AuraOption(unitSettings, prefix, 'Stack position', 'StackPos', { entries = STACK_POINTS }),
		AuraOffset(unitSettings, prefix, 'Stack horizontal', 'StackOffsetX', TEXT_RANGE),
		AuraOffset(unitSettings, prefix, 'Stack vertical', 'StackOffsetY', TEXT_RANGE),
		AuraOption(unitSettings, prefix, 'Cooldown text', 'ShowCd'),
		AuraOption(unitSettings, prefix, 'Cooldown size', 'CdSize', { min = 6, max = 32, step = 1 }),
		AuraOption(unitSettings, prefix, 'Cooldown position', 'CdPos', { entries = STACK_POINTS }),
		AuraOffset(unitSettings, prefix, 'Cooldown horizontal', 'CdOffsetX', TEXT_RANGE),
		AuraOffset(unitSettings, prefix, 'Cooldown vertical', 'CdOffsetY', TEXT_RANGE),
		AuraOption(unitSettings, prefix, 'Decimals', 'ShowDecimals'),
		AuraOption(unitSettings, prefix, 'Decimals under seconds', 'DecimalThreshold', { min = 1, max = 30, step = 1 }),
	}
	if prefix == 'debuff' then
		table.insert(options, 1, Toggle(unitSettings, 'Reverse swipe', 'auraReverseSwipe'))
		table.insert(options, 2, OnUnlessOff(unitSettings, 'Color by type', 'showDebuffType'))
	end
	return options
end

local function AddAuraRow(ui, board, unit, prefix)
	local unitKey = unit.key
	local isDebuff = prefix == 'debuff'
	local unitSettings = Settings()[unitKey]
	local title = isDebuff and 'Debuffs' or 'Buffs'
	board:AddTools(title, isDebuff and 'Debuff icons attached to the frame' or 'Buff icons attached to the frame', {
		AuraLists.Rules(ui, {
			title = ('%s %s'):format(unit.label, title:lower()),
			row = (unitKey == 'player' and 'player' or 'enemy') .. title,
			settings = unitSettings,
			key = isDebuff and 'debuffRules' or 'buffRules',
			getRules = function() return UnitFrames.GetAuraRules(unitKey, isDebuff) end,
			polarity = isDebuff and 'HARMFUL' or 'HELPFUL',
			onChanged = RefreshFrames,
		}),
		Kit.Position({
			AuraAnchorOption(unitSettings, prefix),
			AuraOption(unitSettings, prefix, 'Grow', 'GrowthX', { entries = GROWTHS_X }),
			AuraOption(unitSettings, prefix, 'Rows grow', 'GrowthY', { entries = GROWTHS_Y }),
			AuraOffset(unitSettings, prefix, 'Horizontal', 'OffsetX', AURA_RANGE),
			AuraOffset(unitSettings, prefix, 'Vertical', 'OffsetY', AURA_RANGE),
		}),
		{ icon = 'resize', title = title, options = AuraSizeOptions(unitSettings, prefix) },
		{ icon = 'text', title = title, options = AuraTextOptions(unitSettings, prefix) },
		Toggle(unitSettings, nil, isDebuff and 'showDebuffs' or 'showBuffs'),
	}, RefreshFrames)
end

local function AuraBoard(ui, parent, width, unit)
	local board = ui.Board(parent, width, {
		title = 'Auras',
		description = 'Debuff and buff icons attached to the frame. The filter icon has a switch for every kind.',
	})
	AddAuraRow(ui, board, unit, 'debuff')
	AddAuraRow(ui, board, unit, 'buff')
	board:AddTools('Flow', 'How buffs and debuffs share space', { Menu(Settings()[unit.key], 'auraFlow', AURA_FLOWS, 230) }, RefreshFrames)
	return board
end

local function StackingBoard(ui, parent, width)
	local boss = Settings().boss
	local board = ui.Board(parent, width, { title = 'Stacking', description = 'How the five boss frames stack.' })
	board:AddTools('Stacking', 'Direction and spacing', {
		Menu(boss, 'growthDirection', STACKINGS, 220),
		{ title = 'Stacking', options = { Option(boss, 'Spacing', 'spacing', { min = 0, max = 100, step = 1 }) } },
	}, RefreshFrames)
	return board
end

local function AddCastTextRow(board, castbar)
	board:AddTools('Text', 'Timer, spell name and size', {
		{ icon = 'text', title = 'Text', options = {
			Toggle(castbar, 'Show timer', 'showTimer'),
			OnUnlessOff(castbar, 'Show total time', 'showTotalTime'),
			OnUnlessOff(castbar, 'Countdown', 'countdown'),
			Toggle(castbar, 'Show spell name', 'showSpellName'),
			{
				label = 'Name length, 0 for no limit', min = 0, max = 30, step = 1,
				get = function() return castbar.spellNameMaxLength or 0 end,
				set = function(value) castbar.spellNameMaxLength = value > 0 and value or nil end,
			},
			Option(castbar, 'Text size', 'textSize', { min = 8, max = 24, step = 1 }),
		} },
	}, RefreshFrames)
end

local function AddKickRows(board, castbar)
	board:AddTools('Cast colors', 'Bar color by interrupt state', {
		Color(castbar, 'Interrupt soon', 'interruptWindowColor'),
		Color(castbar, 'Can interrupt', 'interruptReadyColor'),
		Color(castbar, 'Interrupt on cooldown', 'interruptOnCDColor'),
		Color(castbar, 'Not interruptible', 'interruptColor'),
		Eye('Preview the ready line and the voice lines', function() return BUI.CastBar.IsPreviewingInterrupt('boss') end, function(value)
			if value then BUI.CastBar.PreviewInterrupt('boss') else BUI.CastBar.StopInterruptPreview('boss') end
		end),
	}, RefreshFrames)
	board:AddTools('Ready line', 'Line marking when your kick is back up', {
		Color(castbar, 'Line color', 'interruptTickColor'),
		{ title = 'Ready line', options = {
			Option(castbar, 'Line width', 'interruptTickWidth', { min = 1, max = 6, step = 1 }),
			OnUnlessOff(castbar, 'Show interrupt window', 'interruptWindow'),
		} },
		OnUnlessOff(castbar, nil, 'interruptTick'),
	}, RefreshFrames)
end

local function CastBarBoard(ui, parent, width)
	local castbar = BUI.CastBar.GetSettings('boss')
	local board = ui.Board(parent, width, { title = 'Cast bar', description = 'The cast bar on each boss frame.' })
	board:AddTools('Cast bar', 'Texture, size and layer', {
		Menu(castbar, 'texture', textures),
		{ title = 'Cast bar', options = {
			Option(castbar, 'Height', 'height', { min = 4, max = 50, step = 1 }),
			Option(castbar, 'Border size', 'borderSize', { min = 0, max = 5, step = 1 }),
			Option(castbar, 'Layer', 'frameStrata', { entries = BUI.C.STRATA_OPTIONS }),
		} },
		Toggle(castbar, nil, 'enabled'),
	}, RefreshFrames)
	local icon = Toggle(castbar, 'Spell icon', 'showIcon', { onChange = RefreshFrames })
	board:AddSwitch(icon.label, icon.get, icon.set, 'The spell icon beside the bar')
	AddCastTextRow(board, castbar)
	board:AddTools('Colors', 'Bar and border', {
		Color(castbar, 'Bar color', 'barColor'),
		Color(castbar, 'Border color', 'borderColor'),
	}, RefreshFrames)

	local bossColors = {}
	for index = 1, 5 do bossColors[index] = Color(castbar.bossColors, 'Boss ' .. index, index) end
	table.insert(bossColors, Toggle(castbar, nil, 'useIndividualColors'))
	board:AddTools('Per boss colors', 'A distinct bar color for each boss', bossColors, RefreshFrames)
	AddKickRows(board, castbar)
	return board
end

local function UnitBoards(ui, parent, width, unitKey)
	local _, unit = FindInTableIf(UNITS, function(entry) return entry.key == unitKey end)
	local boards = { FrameGrid(ui, parent, width, unit), TextGrid(ui, parent, width, unitKey) }
	if UnitFrames.AURA_UNITS[unitKey] then table.insert(boards, AuraBoard(ui, parent, width, unit)) end
	if unitKey == 'boss' then
		table.insert(boards, StackingBoard(ui, parent, width))
		table.insert(boards, CastBarBoard(ui, parent, width))
	end
	return boards
end

local function BuildPane(ui, _, parent, width, item, page)
	local id = item.id
	if IsGroupPane(id) then return BUI.GroupFramesPage.Build(ui, parent, width, id, page) end
	if id == 'tags' then return TagBoards(ui, parent, width, page) end
	if id == 'filters' then return FilterBoards(ui, parent, width, page) end
	if id == 'appearance' then
		return { BarGrid(ui, parent, width, page), DispelGrid(ui, parent, width), IndicatorGrid(ui, parent, width) }
	end
	return UnitBoards(ui, parent, width, id)
end

local function RailGroups()
	local units = {}
	for index, unit in ipairs(UNITS) do units[index] = { id = unit.key, label = unit.label, icon = unit.icon } end
	return {
		{ title = 'Settings', items = {
			{ id = 'appearance', label = 'Appearance', icon = 'cog' },
			{ id = 'tags', label = 'Tags', icon = 'text' },
			{ id = 'filters', label = 'Filters', icon = 'x' },
		} },
		{ title = 'Units', items = units },
		{ title = 'Groups', items = BUI.GroupFramesPage.items },
	}
end

local function ToggleTestMode()
	UnitFrames.TestMode.Toggle()
	if UnitFrames.TestMode.IsActive() then
		Modals.Message({
			parent = Kit.Window().frame,
			title = 'Test mode',
			message = 'Every frame is shown with sample data. Type /buitest to close it.',
			buttonText = 'Got it',
		})
	end
end

local function PageTools(settings)
	return {
		{ text = 'Test mode', onClick = ToggleTestMode },
		{
			icon = 'enable', label = 'Unit frames', tooltip = 'Turn the unit frames on or off, needs a reload',
			get = function() return settings.enabled == true end,
			set = function(value)
				settings.enabled = value
				AskReload(value and 'Unit frames on' or 'Unit frames off', 'This needs a reload of the interface. Reload now?')
			end,
		},
		BUI.GroupFramesPage.EnableTool(),
	}
end

local function OnBuild(pageFrame)
	fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	textures = BUI.BuildTextureDropdownItems(BUI.C.GLOBAL_OPTION)
	BUI.GroupFramesPage.Init()
	local settings = Settings()
	local isOn = settings.enabled == true
	local page = Layout.Page(pageFrame, PAGE_WIDTH)
	local rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
		title = 'Unit Frames',
		placeholder = 'Search frame settings...',
		tabs = TAB_IDS,
		disabled = function(item) return not isOn or (IsGroupPane(item.id) and not BUI.GroupFramesPage.IsOn()) end,
		tools = PageTools(settings),
		preview = { height = PREVIEW.height, build = function(band, kit) preview = BuildPreview(band, kit) end },
		rail = { groups = RailGroups(), selected = selected },
		build = BuildPane,
	})
	hooksecurefunc(rail, 'Select', function(_, id)
		selected = id
		Repaint()
		RefreshPreview()
	end)
	pageFrame._page = rail.adapter
	BUI.OnModuleChange('unitFramePreview', Repaint)
	RefreshPreview()
	page:AutoRefresh()
end

local function OnHide()
	UnitFrames.LockAllPreviews()
	BUI.GroupFrames.CloseAllPreviews()
	BUI.CastBar.StopInterruptPreview('boss')
	UnitFrames.StopDispelPreview()
end

-- the group frames page is drawn in here too and borrows these
BUI.UnitFramesPage = {
	ABSORB_TEXTURES = ABSORB_TEXTURES,
	ABSORB_DIRECTIONS = ABSORB_DIRECTIONS,
	DISPEL_TYPES = DISPEL_TYPES,
	DispelColor = DispelColor,
	Offset = Offset,
	AskReload = AskReload,
	RefreshPreview = RefreshPreview,
	ShowHidden = function(polarity) preview:ShowHidden(polarity) end,
}

BUI.PageEngine.RegisterPage('unitframes', {
	title = 'Unit Frames',
	buttonText = 'Unit Frames',
	icon = 'profile',
	OnBuild = OnBuild,
	OnHide = OnHide,
})
