local BUI = BluUI
local BUILib = BUI.BUILibClient
local Layout, Modals = BUILib.Layout, BUILib.Modals
local AuraLists = BUI.AuraLists
local UnitFrames = BUI.UnitFrames
local Kit = BUI.OptionsKit
local Repaint, Option, Toggle, OnUnlessOff = Kit.Repaint, Kit.Option, Kit.Toggle, Kit.OnUnlessOff
local Color, Eye = Kit.Color, Kit.Eye
local MENU, HalfMenu, PairedBoard = Kit.MENU, Kit.HalfMenu, Kit.PairedBoard

local PAGE_WIDTH = 960
-- the more colors a row has, the less is left for the tag
local TAG_FIELD = { normal = 160, colors = 112, status = 84, copy = 118 }
local NAME_INPUT_WIDTH = 200
local TEXT_RANGE = 50
local ICON_RANGE = 50
local TAG_RANGE = 200
local AURA_RANGE = 500
local POSITION_RANGE_X = 4000
local POSITION_RANGE_Y = 3000
local ALPHA = { min = 0.1, max = 1, step = 0.05 }
local PREVIEW = { height = 150, pairWidth = 340, width = 620, frame = 80, boss = 72, gap = 18 }

local UNITS = {
	{ key = 'player', label = 'Player', icon = 'profile', title = 'Player frame' },
	{ key = 'target', label = 'Target', icon = 'crosshair', title = 'Target frame' },
	{ key = 'targettarget', label = 'Target of target', icon = 'targettarget', title = 'Target of target' },
	{ key = 'focus', label = 'Focus', icon = 'viewfinder', title = 'Focus frame' },
	{ key = 'pet', label = 'Pet', icon = 'paw', title = 'Pet frame' },
	{ key = 'boss', label = 'Boss', icon = 'skull', title = 'Boss frames' },
}
local TAB_IDS = { 'general', 'tags', 'player', 'target', 'targettarget', 'focus', 'pet', 'boss', 'filters', 'party', 'raid', 'hotSlots' }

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

-- how healthy and full the examples are
local EXAMPLE = { health = 84.32, power = 60.4 }
-- the last one is for tags that show nothing on their own
local TAG_GROUPS = {
	{ name = 'Names', tags = {
		{ '[name]', 'Full name' },
		{ '[name:short]', 'Ten letters' },
		{ '[name:short5]', 'Five letters' },
		{ '[classcolor]', 'Class color, goes first', '[classcolor][name]' },
		{ '[target]', 'Target name' },
		{ '[name:target>]', 'Name and target' },
		{ '[name5:target5>]', 'Both cut to five' },
		{ '[name8:target>]', 'Name cut to eight' },
	} },
	{ name = 'Health', tags = {
		{ '[hp]', 'Health' },
		{ '[hp:short]', 'Short' },
		{ '[maxhp]', 'Maximum' },
		{ '[maxhp:short]', 'Maximum, short' },
		{ '[missinghp]', 'Missing' },
		{ '[missinghp:short]', 'Missing, short' },
		{ '[perhp]', 'Percent' },
		{ '[perhp:1]', 'Percent, one decimal' },
		{ '[perhp:2]', 'Percent, two decimals' },
		{ '[absorbs]', 'Absorb shield' },
		{ '[healabsorbs]', 'Healing absorbed' },
		{ '[incomingheals]', 'Incoming heals' },
		{ '[healthcolor]', 'Health color, goes first', '[healthcolor][perhp]' },
	} },
	{ name = 'Power', tags = {
		{ '[pp]', 'Power' },
		{ '[pp:short]', 'Short' },
		{ '[maxpp]', 'Maximum' },
		{ '[maxpp:short]', 'Maximum, short' },
		{ '[missingpp]', 'Missing' },
		{ '[perpp]', 'Percent' },
		{ '[perpp:1]', 'Percent, one decimal' },
		{ '[powertype]', 'Type' },
		{ '[powercolor]', 'Power color, goes first', '[powercolor][powertype]' },
		{ '[classpower]', 'Your class resource' },
	} },
	{ name = 'Mana', tags = {
		{ '[mana]', 'Mana' },
		{ '[mana:short]', 'Short' },
		{ '[maxmana]', 'Maximum' },
		{ '[maxmana:short]', 'Maximum, short' },
		{ '[permana]', 'Percent' },
		{ '[permana:1]', 'Percent, one decimal' },
	} },
	{ name = 'Player', tags = {
		{ '[class]', 'Class in capitals' },
		{ '[classname]', 'Class name' },
		{ '[race]', 'Race' },
		{ '[level]', 'Level' },
		{ '[smartlevel]', 'Level with elite mark' },
		{ '[levelcolor]', 'Level color, goes first', '[levelcolor][level]' },
		{ '[spec]', 'Specialization' },
		{ '[itemlevel]', 'Item level' },
		{ '[title]', 'Title' },
		{ '[server]', 'Realm' },
		{ '[role]', 'Role icon' },
		{ '[role:text]', 'Role text' },
		{ '[group]', 'Raid group' },
		{ '[leader]', 'Group leader' },
		{ '[pvp]', 'PvP on' },
		{ '[sex]', 'Male or female' },
	} },
	{ name = 'Creature', tags = {
		{ '[creature]', 'Pet family or type' },
		{ '[creaturefamily]', 'Pet family' },
		{ '[creaturetype]', 'Creature type' },
		{ '[classification]', 'Boss, rare or elite', 'Boss' },
		{ '[shortclassification]', 'Boss, rare, elite, short' },
		{ '[difficulty]', 'Instance difficulty' },
	} },
	{ name = 'Status', tags = {
		{ '[status]', 'Dead, ghost or offline', 'GHOST' },
		{ '[dead]', 'Dead or ghost', 'DEAD' },
		{ '[offline]', 'Disconnected', 'OFFLINE' },
		{ '[afk]', 'Away', 'AFK' },
		{ '[afktime]', 'Time away' },
		{ '[dnd]', 'Do not disturb', 'DND' },
		{ '[combat]', 'In combat' },
		{ '[resting]', 'Resting' },
		{ '[combattime]', 'Combat timer' },
		{ '[threat]', 'Threat on the target' },
		{ '[threatcolor]', 'Threat color, goes first', '[threatcolor][name]' },
		{ '[range]', 'Distance to the unit' },
	} },
}

local selected = 'general'
local tagUnit = 'player'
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

local function TagInput(db, key, placeholder, width)
	return {
		kind = 'input', width = width, square = true, placeholder = placeholder,
		get = function() return db[key] or '' end,
		set = function(text) db[key] = text ~= '' and text or nil end,
		default = function() return BUI.FactoryOf(db)[key] or '' end,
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
		elseif selected == 'general' or selected == 'filters' then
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

local function LookRow(settings, page)
	local function Refresh()
		ApplySync()
		RefreshFrames()
		RefreshPreview()
		page:Rebuild('target')
		page:Rebuild('pet')
	end

	return { name = 'Look and behavior', tip = 'Texture, font, tooltips, targeting and sync', Refresh = Refresh, tools = {
		{ icon = 'text', title = 'Look', options = {
			Option(settings, 'Bar texture', 'texture', { entries = textures, width = MENU.wide }),
			Option(settings, 'Font', 'font', { entries = fonts, width = MENU.wide }),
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
	} }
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

local function AbsorbRow(settings, absorb)
	return { name = absorb.title, tip = absorb.sub, Refresh = RefreshFrames, tools = {
		Color(settings, 'Fill color', absorb.prefix .. 'Color'),
		{ title = absorb.title, options = {
			Option(settings, 'Texture', absorb.prefix .. 'Overlay', { entries = ABSORB_TEXTURES }),
			Option(settings, 'Direction', absorb.prefix .. 'Direction', { entries = ABSORB_DIRECTIONS }),
		} },
		PreviewEye('player', absorb.spotlight),
		OnUnlessOff(settings, nil, absorb.prefix .. 'Enabled'),
	} }
end

local function BarBoard(ui, parent, width, page)
	local settings = Settings()
	local rows = {
		LookRow(settings, page),
		{ name = 'Health bar', tip = 'Health, background and border colors', Refresh = RefreshFrames, tools = {
			Color(settings, 'Health', 'healthColor'),
			Color(settings, 'Background', 'bgColor'),
			Color(settings, 'Border', 'borderColor'),
			{ title = 'Health bar', options = { Toggle(settings, 'Fill with the class color', 'classColorHealth') } },
		} },
		{ name = 'Transparent health', tip = 'See through health fill', Refresh = RefreshFrames, tools = {
			{ title = 'Transparent health', options = { FillOpacity(settings) } },
			Toggle(settings, nil, 'transparentHealth'),
		} },
		{ name = 'Power bar', tip = 'Power fill and background colors', Refresh = RefreshFrames, tools = {
			Color(settings, 'Power', 'powerColor'),
			PowerBackground(settings),
			{ title = 'Power bar', options = {
				Toggle(settings, 'Color by resource type, mana blue, energy yellow', 'classColorPower'),
				Toggle(settings, 'Color by class or reaction', 'useClassColorPowerBar'),
			} },
		} },
	}
	for _, absorb in ipairs(ABSORBS) do table.insert(rows, AbsorbRow(settings, absorb)) end
	return PairedBoard(ui, parent, width, 'Frames', rows)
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

local function DispelBoard(ui, parent, width)
	local settings = Settings()
	local player = settings.player
	local function Refresh()
		RefreshFrames()
		UnitFrames.RefreshDispelPreview()
		BUI.GroupFrames.Refresh('party')
		BUI.GroupFrames.Refresh('raid')
	end

	local colors = {}
	for index, typeName in ipairs(DISPEL_TYPES) do colors[index] = DispelColor(typeName, typeName .. ', shared with the party and raid frames') end
	tAppendAll(colors, {
		{ title = 'Type colors', options = { Toggle(player, 'Cleanse callouts, FD, TURT and SF prompts', 'debuffHighlightTypeText') } },
		DispelPreviewEye(),
	})
	return PairedBoard(ui, parent, width, 'Dispels', {
		{ name = 'Dispel highlight', tip = 'Frame reaction to a dispellable debuff', Refresh = Refresh, tools = {
			{ title = 'Dispel highlight', options = {
				Option(player, 'Style', 'debuffHighlightStyle', { entries = DISPEL_STYLES }),
				Option(player, 'Show', 'debuffHighlightClassFilter', { entries = DISPEL_SOURCES }),
				Option(settings, 'Bar tint opacity %', 'dispelOpacity', { min = 0, max = 100, step = 5 }),
				Toggle(settings, 'Blend multiple types instead of showing the top one', 'dispelBlend', { separator = true }),
			} },
			DispelPreviewEye(),
			Toggle(player, nil, 'debuffHighlightBar'),
		} },
		{ name = 'Type colors', tip = 'One color per debuff type, shared with the party and raid frames', Refresh = Refresh, tools = colors },
	})
end

local function IconTool(settings, title, prefix, maxSize)
	return { title = title, options = {
		Option(settings, 'Position', prefix .. 'Position', { entries = BUI.C.ANCHOR_POINT_OPTIONS }),
		Option(settings, 'Size', prefix .. 'Size', { min = 8, max = maxSize, step = 1 }),
		Offset(settings, 'Horizontal', prefix .. 'OffsetX', ICON_RANGE),
		Offset(settings, 'Vertical', prefix .. 'OffsetY', ICON_RANGE),
	} }
end

local function IconBoard(ui, parent, width)
	local settings = Settings()
	return PairedBoard(ui, parent, width, 'Icons', {
		{ name = 'Raid icon', tip = 'Raid target marker on each frame', Refresh = RefreshFrames, tools = {
			IconTool(settings, 'Raid icon', 'raidIcon', 50),
			{
				get = function() return settings.raidIconMode ~= 'off' end,
				set = function(value) settings.raidIconMode = value and 'icon' or 'off' end,
				default = function() return BUI.FactoryOf(settings).raidIconMode ~= 'off' end,
			},
		} },
		{ name = 'Leader icon', tip = 'Leader and assist crown on the frames', Refresh = RefreshFrames, tools = {
			IconTool(settings, 'Leader icon', 'leaderIcon', 32),
			OnUnlessOff(settings, nil, 'leaderIconEnabled'),
		} },
	})
end

local function SampleText(ui, sample)
	return { slot = 'swatch', build = function(row)
		local box = CreateFrame('Frame', nil, row)
		local words = ui.Text(box, sample, 12, 'muted')
		words:SetPoint('LEFT')
		box:SetSize(math.ceil(words:GetStringWidth()), ui.Height(words))
		return box
	end }
end

local function ReferenceBoard(ui, parent, width)
	local board = ui.Board(parent, width, { compact = true, title = 'Tag reference' })
	for _, group in ipairs(TAG_GROUPS) do
		board:AddCaption(group.name)
		local rows = {}
		for index, entry in ipairs(group.tags) do
			local tag, name, example = unpack(entry)
			local sample = UnitFrames.ParsePreviewTags(example or tag, EXAMPLE.health, EXAMPLE.power)
			rows[index] = { name = name, tip = tag .. ' looks like ' .. sample, tools = {
				SampleText(ui, sample),
				{ slot = 'input', build = function(row) return ui.CopyBox(row, TAG_FIELD.copy, tag) end },
			} }
		end
		Kit.AddPairs(board, rows)
	end
	return board
end

local function DefaultTagRow(text, Refresh)
	local settings, prefix = Settings(), text.prefix
	local tools = {}
	if text.color then
		tools[1] = Color(settings, 'Text color', text.color)
	else
		for index, status in ipairs(STATUSES) do tools[index] = Color(settings.statusColors, status, status) end
	end
	tAppendAll(tools, {
		TagInput(settings, prefix .. 'Format', text.emptyTag, text.color and TAG_FIELD.normal or TAG_FIELD.status),
		{ icon = 'text', title = text.label, options = {
			Option(settings, 'Text size', prefix .. 'TextSize', { min = 8, max = text.maxSize, step = 1 }),
		} },
		Kit.Position({
			Option(settings, 'Anchor', prefix .. 'Position', { entries = BUI.C.TEXT_PLACEMENT_OPTIONS }),
			Offset(settings, 'Horizontal', prefix .. 'OffsetX', TEXT_RANGE),
			Offset(settings, 'Vertical', prefix .. 'OffsetY', TEXT_RANGE),
		}),
	})
	return { name = text.label, tip = text.defaultSub or text.sub, tools = tools, Refresh = Refresh }
end

local function DefaultTagsBoard(ui, parent, width, page)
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

	return PairedBoard(ui, parent, width, 'Default tags', {
		DefaultTagRow(TEXTS.name, Refresh),
		DefaultTagRow(TEXTS.health, Refresh),
		DefaultTagRow(TEXTS.power, Refresh),
		DefaultTagRow(TEXTS.status, RefreshStatus),
	})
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

local function TagRow(tags, index, page)
	local entry = tags[index]
	local label = entry.name or ('Tag ' .. index)
	local function Remove()
		table.remove(tags, index)
		RefreshFrames()
		page:RebuildCurrent()
	end
	return { name = label, tip = entry.tag, Refresh = RefreshFrames, tools = {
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
	} }
end

local function CustomTagsBoard(ui, parent, width, page)
	local tags = Settings()[tagUnit].customTags
	local units = {}
	for index, unit in ipairs(UNITS) do units[index] = { value = unit.key, text = unit.label } end

	local rows = { { name = 'Frame', tip = 'Which frame these tags belong to', tools = {
		{ text = 'New tag', icon = 'plus', onClick = function()
			table.insert(tags, NewTag(#tags + 1))
			RefreshFrames()
			page:RebuildCurrent()
		end },
		{
			entries = units, width = MENU.text,
			get = function() return tagUnit end,
			set = function(value)
				tagUnit = value
				RefreshPreview()
				Kit.RebuildPane(page)
			end,
		},
	} } }
	for index in ipairs(tags) do table.insert(rows, TagRow(tags, index, page)) end

	-- no Defaults here, it would write a shipped tag over your own
	local board = ui.Board(parent, width, { compact = true, title = 'Custom tags' })
	Kit.AddPairs(board, rows)
	return board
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

local function ColorRow(unitSettings, name, tip, colorLabel, key)
	return { name = name, tip = tip, Refresh = RefreshFrames, tools = {
		Color(unitSettings, colorLabel, key .. 'Color'),
		Toggle(unitSettings, nil, key),
	} }
end

local function FrameRow(unit, unitSettings)
	return { name = unit.title, tip = 'Position, size, preview and on or off', Refresh = RefreshFrames, tools = {
		PositionTool(unit.key, unitSettings),
		{ icon = 'resize', title = unit.title, options = {
			Option(unitSettings, 'Width', 'width', { min = 50, max = 1500, step = 1 }),
			Option(unitSettings, 'Height', 'height', { min = 1, max = 500, step = 1 }),
		} },
		{ title = unit.title, options = {
			Toggle(unitSettings, 'Hide the raid icon', 'hideRaidIcon'),
			Toggle(unitSettings, 'Hide the level', 'hideLevel'),
		} },
		PreviewEye(unit.key),
		OnUnlessOff(unitSettings, nil, 'enabled'),
	} }
end

local function PowerRow(unitSettings)
	return { name = 'Power bar', tip = 'Resource bar under the health bar', Refresh = RefreshFrames, tools = {
		{ icon = 'resize', title = 'Power bar', options = { Option(unitSettings, 'Bar height', 'powerHeight', { min = 1, max = 20, step = 1 }) } },
		Toggle(unitSettings, nil, 'showPower'),
	} }
end

local function PortraitRow(unitSettings)
	return { name = 'Portrait', tip = 'A face at the end of the frame, or a 3D model in the bar', Refresh = RefreshFrames, tools = {
		HalfMenu(unitSettings, 'portrait', UnitFrames.PORTRAITS, MENU.text),
		{ title = 'Portrait', options = {
			Option(unitSettings, 'Zoom %', 'portraitZoom', {
				min = 50, max = 300, step = 5,
				disabled = function() return unitSettings.portrait ~= 'behind' end,
			}),
			Toggle(unitSettings, 'Class icon instead of the face', 'portraitClassIcon', {
				disabled = function() return unitSettings.portrait ~= 'inside' end,
			}),
		} },
	} }
end

local function RangeRow(unitSettings)
	return { name = 'Range fade', tip = 'Fade the frame while the unit is out of your range', Refresh = RefreshFrames, tools = {
		{ title = 'Range fade', options = {
			Option(unitSettings, 'In range opacity', 'rangeInsideAlpha', ALPHA),
			Option(unitSettings, 'Out of range opacity', 'rangeOutsideAlpha', ALPHA),
		} },
		Toggle(unitSettings, nil, 'rangeFade'),
	} }
end

local function PetColorRow()
	local settings = Settings()
	return { name = 'Pet colors', tip = 'Health, power, backgrounds and border', Refresh = RefreshFrames, tools = {
		Color(settings, 'Health', 'petHealthColor'),
		Color(settings, 'Health background', 'petBgColor'),
		Color(settings, 'Power', 'petPowerColor'),
		Color(settings, 'Power background', 'petPowerBgColor'),
		Color(settings, 'Border', 'petBorderColor'),
	} }
end

local function StackingRow(boss)
	return { name = 'Stacking', tip = 'Direction and spacing', Refresh = RefreshFrames, tools = {
		HalfMenu(boss, 'growthDirection', STACKINGS, MENU.wide),
		{ title = 'Stacking', options = { Option(boss, 'Spacing', 'spacing', { min = 0, max = 100, step = 1 }) } },
	} }
end

-- everything under the frame's own row
local FRAME_ROWS = {
	player = function(unitSettings)
		return {
			PowerRow(unitSettings),
			PortraitRow(unitSettings),
			ColorRow(unitSettings, 'Power prediction', 'Preview the power cost of your cast', 'Prediction color', 'powerPrediction'),
			ColorRow(unitSettings, 'Combat border', 'Recolor the border while in combat', 'Combat border color', 'combatBorder'),
			ColorRow(unitSettings, 'Aggro border', 'Recolor the border when you have aggro', 'Aggro border color', 'aggroBorder'),
		}
	end,
	target = function(unitSettings) return { PowerRow(unitSettings), PortraitRow(unitSettings), RangeRow(unitSettings) } end,
	targettarget = function(unitSettings) return { PowerRow(unitSettings) } end,
	focus = function(unitSettings) return { PowerRow(unitSettings), RangeRow(unitSettings) } end,
	pet = function(unitSettings) return { PowerRow(unitSettings), PetColorRow() } end,
	boss = function(unitSettings)
		return {
			StackingRow(unitSettings),
			PowerRow(unitSettings),
			RangeRow(unitSettings),
			ColorRow(unitSettings, 'Target border', 'Outline on the boss you target', 'Border color', 'targetBorder'),
			ColorRow(unitSettings, 'Mouseover border', 'Outline on the boss under your mouse', 'Border color', 'mouseoverBorder'),
		}
	end,
}

local function FrameBoard(ui, parent, width, unit)
	local unitSettings = Settings()[unit.key]
	local rows = FRAME_ROWS[unit.key](unitSettings)
	table.insert(rows, 1, FrameRow(unit, unitSettings))
	local note = IsDriven(unit.key) and 'This frame copies the player frame. To edit it on its own, turn that off under General, Look and behavior.' or nil
	return PairedBoard(ui, parent, width, 'Frame', rows, note)
end

-- empty on the frame means the default tags, so picking the same thing empties it again
local function Inherit(unitSettings, label, key, extra)
	local function Read(source)
		if source[key] ~= nil then return source[key] end
		return Settings()[key]
	end

	return Mixin({
		label = label,
		get = function() return Read(unitSettings) end,
		set = function(value)
			if value == Settings()[key] then value = nil end
			unitSettings[key] = value
		end,
		default = function() return Read(BUI.FactoryOf(unitSettings)) end,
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

local function TextRow(unitSettings, text, colors, extra)
	local key = text.prefix .. 'Format'
	local fieldWidth = #colors > 0 and TAG_FIELD.colors or TAG_FIELD.normal
	local tools = { TagInput(unitSettings, key, Settings()[key] or text.emptyTag, fieldWidth) }
	tAppendAll(tools, colors)
	tAppendAll(tools, { TextPlacement(unitSettings, text, extra), Toggle(unitSettings, nil, text.shown) })
	return { name = text.label, tip = text.sub .. '. Leave the tag empty to follow the Tags page.', tools = tools, Refresh = RefreshFrames }
end

local function TextBoard(ui, parent, width, unitKey)
	local unitSettings = Settings()[unitKey]
	local nameColors = {
		Color(unitSettings, 'Friendly', 'friendlyNameColor'),
		Color(unitSettings, 'Neutral', 'neutralNameColor'),
		Color(unitSettings, 'Hostile', 'hostileNameColor'),
	}
	local nameOptions = { Toggle(unitSettings, 'Class or reaction color', 'classColorName') }
	if unitKey == 'player' or unitKey == 'pet' then
		table.insert(nameOptions, Option(unitSettings, 'Custom name', 'customName', { kind = 'input', width = NAME_INPUT_WIDTH, placeholder = 'Real name' }))
	end
	return PairedBoard(ui, parent, width, 'Text', {
		TextRow(unitSettings, TEXTS.name, nameColors, nameOptions),
		TextRow(unitSettings, TEXTS.health, {}, {}),
		TextRow(unitSettings, TEXTS.status, {}, {}),
		TextRow(unitSettings, TEXTS.power, {}, {}),
	})
end

local function AuraOption(unitSettings, prefix, label, name, extra)
	local key, sharedKey = prefix .. name, AURA_SHARED[name]
	local function Read(source)
		if source[key] ~= nil then return source[key] end
		if sharedKey then return source[sharedKey] end
		return AURA_UNSET[name]
	end

	return Mixin({
		label = label,
		get = function() return Read(unitSettings) end,
		set = function(value) unitSettings[key] = value end,
		default = function() return Read(BUI.FactoryOf(unitSettings)) end,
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
	local function Most(source) return source[maxKey] or 8 end
	-- never set means they all go in one row
	local function PerRow(source) return source[prefix .. 'sPerRow'] or Most(source) end

	return {
		AuraOption(unitSettings, prefix, 'Icon size', 'IconSize', { min = 12, max = 80, step = 1 }),
		AuraOption(unitSettings, prefix, 'Spacing', 'Spacing', { min = 0, max = 10, step = 1 }),
		{
			label = 'Max of each kind', min = 1, max = prefix == 'debuff' and 16 or 32, step = 1,
			get = function() return Most(unitSettings) end,
			set = function(value) unitSettings[maxKey] = value end,
			default = function() return Most(BUI.FactoryOf(unitSettings)) end,
		},
		AuraOption(unitSettings, prefix, 'Hide longer than', 'MaxDuration', { entries = AuraLists.MAX_DURATIONS }),
		AuraOption(unitSettings, prefix, 'Per row', 'sPerRow', {
			min = 1, max = 16, step = 1,
			get = function() return PerRow(unitSettings) end,
			default = function() return PerRow(BUI.FactoryOf(unitSettings)) end,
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

local function AuraRow(ui, unit, prefix)
	local unitKey = unit.key
	local isDebuff = prefix == 'debuff'
	local unitSettings = Settings()[unitKey]
	local title = isDebuff and 'Debuffs' or 'Buffs'
	local tools = {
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
	}
	local filter = AuraLists.Rules(ui, {
		title = ('%s %s'):format(unit.label, title:lower()),
		row = (unitKey == 'player' and 'player' or 'enemy') .. title,
		settings = unitSettings,
		key = isDebuff and 'debuffRules' or 'buffRules',
		getRules = function() return UnitFrames.GetAuraRules(unitKey, isDebuff) end,
		polarity = isDebuff and 'HARMFUL' or 'HELPFUL',
		onChanged = RefreshFrames,
	})
	if filter then table.insert(tools, filter) end
	return { name = title, tip = title:sub(1, -2) .. ' icons attached to the frame', tools = tools, Refresh = RefreshFrames }
end

local function AuraBoard(ui, parent, width, unit)
	return PairedBoard(ui, parent, width, 'Auras', {
		AuraRow(ui, unit, 'debuff'),
		AuraRow(ui, unit, 'buff'),
		{ name = 'Flow', tip = 'How buffs and debuffs share space', Refresh = RefreshFrames, tools = {
			HalfMenu(Settings()[unit.key], 'auraFlow', AURA_FLOWS, MENU.wide),
		} },
	})
end

local function CastTextRow(castbar)
	return { name = 'Text', tip = 'Timer, spell name and size', Refresh = RefreshFrames, tools = {
		{ icon = 'text', title = 'Text', options = {
			Toggle(castbar, 'Show timer', 'showTimer'),
			OnUnlessOff(castbar, 'Show total time', 'showTotalTime'),
			OnUnlessOff(castbar, 'Countdown', 'countdown'),
			Toggle(castbar, 'Show spell name', 'showSpellName'),
			{
				label = 'Name length, 0 for no limit', min = 0, max = 30, step = 1,
				get = function() return castbar.spellNameMaxLength or 0 end,
				set = function(value) castbar.spellNameMaxLength = value > 0 and value or nil end,
				default = function() return BUI.FactoryOf(castbar).spellNameMaxLength or 0 end,
			},
			Option(castbar, 'Text size', 'textSize', { min = 8, max = 24, step = 1 }),
		} },
	} }
end

local function KickColorRow(castbar)
	return { name = 'Cast colors', tip = 'Bar color by interrupt state', Refresh = RefreshFrames, tools = {
		Color(castbar, 'Interrupt soon', 'interruptWindowColor'),
		Color(castbar, 'Can interrupt', 'interruptReadyColor'),
		Color(castbar, 'Interrupt on cooldown', 'interruptOnCDColor'),
		Color(castbar, 'Not interruptible', 'interruptColor'),
		Eye('Preview the ready line and the voice lines', function() return BUI.CastBar.IsPreviewingInterrupt('boss') end, function(value)
			if value then BUI.CastBar.PreviewInterrupt('boss') else BUI.CastBar.StopInterruptPreview('boss') end
		end),
	} }
end

local function ReadyLineRow(castbar)
	return { name = 'Ready line', tip = 'Line marking when your kick is back up', Refresh = RefreshFrames, tools = {
		Color(castbar, 'Line color', 'interruptTickColor'),
		{ title = 'Ready line', options = {
			Option(castbar, 'Line width', 'interruptTickWidth', { min = 1, max = 6, step = 1 }),
			OnUnlessOff(castbar, 'Show interrupt window', 'interruptWindow'),
		} },
		OnUnlessOff(castbar, nil, 'interruptTick'),
	} }
end

local function CastBarBoard(ui, parent, width)
	local castbar = BUI.CastBar.GetSettings('boss')
	local bossColors = {}
	for index = 1, 5 do bossColors[index] = Color(castbar.bossColors, 'Boss ' .. index, index) end
	table.insert(bossColors, Toggle(castbar, nil, 'useIndividualColors'))

	return PairedBoard(ui, parent, width, 'Cast bar', {
		{ name = 'Cast bar', tip = 'Texture, size and layer', Refresh = RefreshFrames, tools = {
			HalfMenu(castbar, 'texture', textures, MENU.text),
			{ title = 'Cast bar', options = {
				Option(castbar, 'Height', 'height', { min = 4, max = 50, step = 1 }),
				Option(castbar, 'Border size', 'borderSize', { min = 0, max = 5, step = 1 }),
				Option(castbar, 'Layer', 'frameStrata', { entries = BUI.C.STRATA_OPTIONS }),
			} },
			Toggle(castbar, nil, 'enabled'),
		} },
		{ name = 'Spell icon', tip = 'The spell icon beside the bar', Refresh = RefreshFrames, tools = { Toggle(castbar, nil, 'showIcon') } },
		CastTextRow(castbar),
		{ name = 'Colors', tip = 'Bar and border', Refresh = RefreshFrames, tools = {
			Color(castbar, 'Bar color', 'barColor'),
			Color(castbar, 'Border color', 'borderColor'),
		} },
		{ name = 'Per boss colors', tip = 'A distinct bar color for each boss', Refresh = RefreshFrames, tools = bossColors },
		KickColorRow(castbar),
		ReadyLineRow(castbar),
	})
end

local function UnitBoards(ui, parent, width, unitKey)
	local _, unit = FindInTableIf(UNITS, function(entry) return entry.key == unitKey end)
	local boards = { FrameBoard(ui, parent, width, unit), TextBoard(ui, parent, width, unitKey) }
	if UnitFrames.AURA_UNITS[unitKey] then table.insert(boards, AuraBoard(ui, parent, width, unit)) end
	if unitKey == 'boss' then table.insert(boards, CastBarBoard(ui, parent, width)) end
	return boards
end

local function BuildPane(ui, _, parent, width, item, page)
	local id = item.id
	if IsGroupPane(id) then return BUI.GroupFramesPage.Build(ui, parent, width, id, page) end
	if id == 'filters' then return AuraLists.FilterBoards(ui, parent, width, page, RefreshFilters) end
	if id == 'tags' then
		return { DefaultTagsBoard(ui, parent, width, page), CustomTagsBoard(ui, parent, width, page), ReferenceBoard(ui, parent, width) }
	end
	if id == 'general' then
		return {
			BarBoard(ui, parent, width, page),
			DispelBoard(ui, parent, width),
			IconBoard(ui, parent, width),
			BUI.GroupFramesPage.GeneralBoard(ui, parent, width),
		}
	end
	return UnitBoards(ui, parent, width, id)
end

local function RailGroups()
	local units = {}
	for index, unit in ipairs(UNITS) do units[index] = { id = unit.key, label = unit.label, icon = unit.icon } end
	return {
		{ title = 'Settings', items = {
			{ id = 'general', label = 'General', icon = 'cog' },
			{ id = 'tags', label = 'Tags', icon = 'text' },
			{ id = 'filters', label = 'Filters', icon = 'filter' },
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
