local BUI = BluUI
local Layout = BUI.BUILibClient.Layout
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Widget = BUI.BUILibClient.Widget
local Skin = BUI.Skinning
local Tooltip = BUI.TooltipSkin
local Kit = BUI.OptionsKit
local Option, Toggle, Range, Group, SnapTo = Kit.Option, Kit.Toggle, Kit.Range, Kit.Group, Kit.SnapTo

local SKIN_ID = 'tooltips'
local PAGE_WIDTH = 960
local MENU_WIDTH = 150
local SHOW_WIDTH = 90
local WHERE_WIDTH = 128
local OFFSET = 100
local SLIDER_WIDTH = 184
local SPOT_RANGE = { x = 1500, y = 1000 }

local PREVIEW = { inset = 18, insetDown = 10, gap = 28, label = 24, outline = 5, dim = 0.45, hoverAlpha = 0.5, realGap = 6, menuLevel = 10 }
-- how much of the preview each one gets, stays put no matter what's in it
local SHARES = { player = 0.38, npc = 0.33, item = 0.29 }
local PREVIEW_ART = { file = 'Interface\\AddOns\\BluUI\\Media\\Textures\\library_blur.tga' }
local TIP = { padding = 10, lineGap = 2, columnGap = 24 }

local RAIL_GROUPS = {
	{ title = 'Tooltips', items = {
		{ id = 'look', label = 'Look', icon = 'palette' },
		{ id = 'content', label = 'Content', icon = 'textbar' },
		{ id = 'anchors', label = 'Anchors', icon = 'location' },
	} },
}

local HEALTH_CHOICES = {
	{ value = 'name', text = 'Next to the name' },
	{ value = 'bottom', text = 'Bottom line' },
	{ value = 'off', text = 'Off' },
}
local CLASS_ICON_CHOICES = {
	{ value = 'corner', text = 'In the corner' },
	{ value = 'name', text = 'Before the name' },
	{ value = 'off', text = 'Off' },
}
local SHOW_CHOICES = {
	{ value = 'always', text = 'Show' },
	{ value = 'shift', text = 'Hold Shift' },
	{ value = 'ctrl', text = 'Hold Ctrl' },
	{ value = 'alt', text = 'Hold Alt' },
	{ value = 'never', text = 'Hide' },
}
local WORLD_CHOICES = {
	{ value = 'default', text = 'Default spot' },
	{ value = 'cursor', text = 'At the cursor' },
	{ value = 'cursorLeft', text = 'Left of cursor' },
	{ value = 'cursorRight', text = 'Right of cursor' },
}
local SPOT_CHOICES = CopyTable(Kit.SPOTS)
table.insert(SPOT_CHOICES, 1, { value = 'game', text = 'Same as the game' })
local WHERE_CHOICES = CopyTable(WORLD_CHOICES)
table.insert(WHERE_CHOICES, { value = 'beside', text = 'Next to it' })
local PLACES = {
	{ key = 'world', label = 'In the world', tip = 'Players, creatures and objects like feasts you point at', choices = WORLD_CHOICES },
	{ key = 'units', label = 'Unit frames', tip = 'Player, target, party and raid frames', choices = WHERE_CHOICES },
	{ key = 'actions', label = 'Action bars', tip = 'Spells and items on your bars', choices = WHERE_CHOICES },
	{ key = 'bags', label = 'Bags and bank', tip = 'Items in your bags and bank', choices = WHERE_CHOICES },
	{ key = 'cdm', label = 'Cooldowns', tip = 'Icons and bars in the cooldown manager', choices = WHERE_CHOICES },
	{ key = 'markers', label = 'Markers', tip = 'Buttons on the marker bar', choices = WHERE_CHOICES },
}
-- what the reset hands to the row that does all six
local SHIPPED = 'shipped'
local IDS = { 'item', 'spell', 'npc', 'quest', 'achievement', 'currency', 'mount', 'pet' }

local SAMPLES = { 'player', 'npc', 'item' }
local SAMPLE_NAMES = { player = 'Player', npc = 'NPC', item = 'Items and spells' }
local LEGENDARY = Enum.ItemQuality.Legendary
-- legendary and it stacks, so it shows everything
local SPLINTER = { name = 'Splinter of Atiesh', id = 22726, maxStack = 40 }
local INVINCIBLE_ID = 363
local SAMPLE_SCORE = 2914
-- for when you have no title on, or the switch changes nothing
local SAMPLE_TITLE = 'Elder %s'
-- a guard from the other side, so the name is red and there is a faction to color
local GUARDS = {
	Horde = { name = 'Stormwind City Guard', id = 68, faction = FACTION_ALLIANCE },
	Alliance = { name = 'Orgrimmar Grunt', id = 3296, faction = FACTION_HORDE },
}

local WHITE = { 1, 1, 1 }

local selected = 'look'
local picked = 'player'
local rail, preview, test

local function Settings()
	return BUI.GetDB().skinning.tooltipSettings
end

-- nothing is saved until you pick one, the window's own color shows until then
local function PaletteColor(db, label, key, role, extra)
	local function Read(color)
		return color[1], color[2], color[3], color[4] or 1
	end
	return Mixin({
		kind = 'swatch', label = label, tooltip = label,
		get = function() return Read(db[key] or Skin.PALETTE[role]) end,
		set = function(red, green, blue, alpha) db[key] = { red, green, blue, alpha } end,
		default = function() return Read(Skin.PALETTE[role]) end,
	}, extra or {})
end

-- a title goes with the name until you pick a color, and back on the name's color it does again
local function TitleColor(settings)
	local function NameColor()
		if not settings.classNames then return Painter.Color('skinText') end
		local _, classFile = UnitClass('player')
		return C_ClassColor.GetClassColor(classFile):GetRGB()
	end
	return {
		kind = 'swatch', label = 'Title color', tooltip = 'Title color',
		get = function()
			if settings.titleColor then return unpack(settings.titleColor) end
			return NameColor()
		end,
		set = function(red, green, blue)
			local nameRed, nameGreen, nameBlue = NameColor()
			local isSame = red == nameRed and green == nameGreen and blue == nameBlue
			settings.titleColor = not isSame and { red, green, blue } or nil
		end,
		default = NameColor,
		disabled = function() return not settings.showTitles end,
	}
end

local function RefreshPreview()
	preview:Refresh()
end

local function ApplyLook()
	Tooltip.Repaint()
	preview:Refresh()
end

local function LookGroups(ui, parent, width)
	local settings = Settings()
	local fonts = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	table.insert(fonts, 1, { value = Tooltip.WINDOW_FONT, text = 'Window font' })
	local borderOnly = { disabled = function() return not settings.border end }
	local size = Kit.Size('Box', { Range(settings, 'Scale, %', 'scale', 50, 200, { step = 5, tip = 'The whole tooltip' }) })
	size.onShow = function(box) preview:ShowRealSize(box) end

	local board = Kit.Board(ui, parent, width, 'Look')
	board:AddTools('Text', 'The font and its sizes', {
		Kit.Menu(settings, 'font', fonts),
		Kit.Letters('Text', {
			Range(settings, 'Large text', 'titleSize', 8, 24, { tip = 'The name at the top' }),
			Range(settings, 'Normal text', 'fontSize', 8, 24, { tip = 'Everything under the name' }),
			Range(settings, 'Small text', 'smallSize', 8, 24, { tip = 'Small print, like the last line of the queue tooltip' }),
			Toggle(settings, 'Outlined text', 'fontOutline'),
		}),
	}, ApplyLook)
	board:AddTools('Box', 'What the text sits on', {
		PaletteColor(settings, 'Background', 'backgroundColor', 'panel'),
		size,
		Kit.Cog('Box', { Range(settings, 'Opacity, %', 'opacity', 0, 100) }),
	}, ApplyLook)
	board:AddTools('Border', 'The line around it', {
		PaletteColor(settings, 'Border color', 'borderColor', 'edge', { opacity = true, disabled = borderOnly.disabled }),
		Kit.Cog('Border', { Toggle(settings, 'Items: quality color', 'qualityBorder', borderOnly), Toggle(settings, 'Players: class color', 'classBorder', borderOnly) }),
		Toggle(settings, nil, 'border'),
	}, ApplyLook)
	return { board }
end

local function PlayerRows(settings)
	return {
		{
			Option(settings, 'Class icon', 'classIcon', { entries = CLASS_ICON_CHOICES, width = MENU_WIDTH }),
			Toggle(settings, 'Spec icon', 'specIcon'),
		},
		{
			Toggle(settings, 'Class color names', 'classNames'),
			Toggle(settings, 'Player titles', 'showTitles', { beside = TitleColor(settings) }),
		},
		{
			Toggle(settings, 'Guild rank', 'showGuildRank', {
				beside = Kit.Color(settings, 'Guild color', 'guildColor', {
					opacity = false,
					disabled = function() return not settings.lineColors end,
					disabledTip = 'Switch on Colored lines first',
				}),
			}),
			Toggle(settings, 'Away and busy tags', 'awayTags', { tip = '<AFK> or <DND> after the name' }),
		},
		{
			Toggle(settings, 'Mythic+ score', 'showMythicScore', { tip = 'Their rating this season' }),
			Toggle(settings, 'Item level', 'showItemLevel', { tip = 'Has to inspect them first, so it takes a second and only works up close and out of combat' }),
		},
		{
			Toggle(settings, 'Mount', 'showMount', { tip = 'What they are riding, red when you are missing it' }),
			Toggle(settings, 'Mount source', 'showMountSource', {
				tip = 'The vendor, boss or achievement it comes from',
				disabled = function() return not settings.showMount end,
			}),
		},
		{
			Toggle(settings, 'Role', 'showRole', { tip = 'Only for people in your group' }),
			Toggle(settings, 'Faction', 'showFaction', { tip = 'The Horde or Alliance line' }),
		},
	}
end

local function UnitRows(settings)
	return {
		{
			Option(settings, 'Health', 'healthText', { entries = HEALTH_CHOICES, width = MENU_WIDTH }),
			Toggle(settings, 'Colored lines', 'lineColors', { tip = 'Creature names by friend or foe, guild, spec and level' }),
		},
		{
			Toggle(settings, 'Target', 'showTarget', { tip = 'Who they are targeting' }),
			Toggle(settings, 'Targeted by', 'showTargetedBy', { tip = 'Who in your group is targeting them' }),
		},
		{
			Toggle(settings, 'Faction color', 'factionColors', {
				tip = 'Horde in red, Alliance in blue',
				-- players only have that line when it's switched on
				disabled = function() return picked == 'player' and not settings.showFaction end,
			}),
		},
	}
end

local function ContentGroups(ui, parent, width)
	local settings = Settings()
	local groups = {}
	local function Add(title, rows)
		table.insert(groups, Group(ui, parent, width, title, rows, RefreshPreview))
	end
	if picked == 'player' then Add('Players', PlayerRows(settings)) end
	if picked ~= 'item' then Add('Players and NPCs', UnitRows(settings)) end

	local ids = {}
	for index, kind in ipairs(IDS) do ids[index] = Toggle(settings.ids, Tooltip.ID_LABELS[kind], kind) end
	local idCog = Kit.Cog('IDs', ids)
	idCog.disabled = function() return not settings.showIDs end
	Add('NPCs, items and spells', {
		{
			Toggle(settings, 'Show IDs', 'showIDs', { tip = 'The cog has which ones', beside = idCog }),
			Toggle(settings, 'Max stack', 'showMaxStack', { tip = 'How many of an item fit in one bag slot' }),
		},
	})
	return groups
end

local function MoveTest()
	Tooltip.MoveSpot()
	if not test then return end
	test:Refresh()
	Tooltip.HangTest(test.tip)
end

-- in pixels, 0 touches the edge
local function SpotDistance(key, middleLabel, longest)
	return {
		label = 'From the bottom', step = 1, width = SLIDER_WIDTH,
		labelNow = function() return Kit.WALL_LABELS[Tooltip.SpotWall(key)] or middleLabel end,
		disabled = function() return Tooltip.SavedSpot().defaultSpot == 'game' end,
		range = function() return Tooltip.SpotWall(key) and 0 or -longest, longest end,
		get = function() return math.round(Pixel.ToPixels(Tooltip.SpotDistance(key))) end,
		set = function(pixels) Tooltip.SetSpotDistance(key, Pixel.FromPixels(pixels)) end,
		default = function() return Tooltip.SpotWall(key) and 1 or 0 end,
	}
end

-- a new spot starts one pixel off the edge
local function SpotOption(settings)
	local option = Option(settings, 'Spot', 'defaultSpot', { entries = SPOT_CHOICES, width = MENU_WIDTH })
	option.get = function() return Tooltip.SavedSpot().defaultSpot end
	option.set = function(value)
		local saved = Tooltip.SavedSpot()
		if value ~= saved.defaultSpot then saved.spotX, saved.spotY = 0, 0 end
		saved.defaultSpot = value
	end
	return option
end

-- no default on these two, a reset is only about the spot
local function ShareOptions(settings)
	local function IsShared() return BUI.db.global.tooltipSpot.isShared end
	return {
		label = 'Same spot on every profile', tip = 'Move it on one and it moves on all of them', separator = true,
		get = IsShared, set = Tooltip.ShareSpot,
	}, {
		label = 'Not on this profile', tip = 'This one keeps its own spot, the others still share',
		get = function() return IsShared() and settings.ownSpot end, set = Tooltip.SetOwnSpot,
		disabled = function() return not IsShared() end, disabledTip = 'Switch on the one above first',
	}
end

-- the pin and the eye at the end of the heading, right one first
local function AddSpotTools(ui, board, settings)
	local box = { title = 'Default spot', options = {
		SpotOption(settings),
		SpotDistance('spotX', 'Left or right', SPOT_RANGE.x),
		SpotDistance('spotY', 'Up or down', SPOT_RANGE.y),
		ShareOptions(settings),
	} }
	BUI.AddDefaults(box, MoveTest)

	board:AddTitleLink(ui.Tool(board.frame, Kit.Eye('Show a test tooltip, drag it where you want them', function()
		return test ~= nil and test.tip:IsShown()
	end, function(value) test:SetShown(value) end)))
	local pin
	pin = ui.IconButton(board.frame, 'location', 'Default spot', function() ui.Popover(pin, box, MoveTest) end)
	board:AddTitleLink(pin)
end

-- there is nothing to sit next to out in the world
local function ValueFor(place, value)
	return place.key == 'world' and value == 'beside' and 'default' or value
end

-- one menu for all six
local function EverythingMenu(placement, key, entries, width)
	local function IsChanged()
		for _, place in ipairs(PLACES) do
			local db = placement[place.key]
			if db[key] ~= BUI.FactoryOf(db)[key] then return true end
		end
		return false
	end

	return {
		entries = entries, width = width,
		get = function()
			local value = placement.units[key]
			for _, place in ipairs(PLACES) do
				if placement[place.key][key] ~= ValueFor(place, value) then return 'Mixed' end
			end
			return value
		end,
		set = function(value)
			for _, place in ipairs(PLACES) do
				local db = placement[place.key]
				db[key] = value == SHIPPED and BUI.FactoryOf(db)[key] or ValueFor(place, value)
			end
		end,
		default = function() return IsChanged() and SHIPPED or nil end,
	}
end

local function PlacementGroup(ui, parent, width, settings)
	local placement = settings.placement
	local board = Group(ui, parent, width, 'Where they show', {})
	AddSpotTools(ui, board, settings)
	board:AddTools('Everything', 'Changes all six below, also the ones you already set', {
		EverythingMenu(placement, 'show', SHOW_CHOICES, SHOW_WIDTH), EverythingMenu(placement, 'where', WHERE_CHOICES, WHERE_WIDTH),
	})
	-- a search doesn't look at the heading
	local entry = board.rows[#board.rows]
	entry.search = entry.search .. ' default spot position test tooltip same on every profile character'

	local combat = board:AddTools('In combat', 'While you are in a fight this wins over the Show menus below', {
		Option(settings, nil, 'combatShow', { entries = SHOW_CHOICES, width = WHERE_WIDTH, disabled = function() return not settings.combatRule end }),
		Toggle(settings, nil, 'combatRule'),
	})
	local line = ui.Fill(combat, 'captionLine', 'ARTWORK')
	line:SetPoint('BOTTOMLEFT')
	line:SetPoint('BOTTOMRIGHT')
	Widget.HairlineHeight(line)

	local function AddPlace(place, half)
		local db = placement[place.key]
		board:AddTools(place.label, place.tip, {
			half = half,
			Kit.Menu(db, 'show', SHOW_CHOICES, SHOW_WIDTH), Kit.Menu(db, 'where', place.choices, WHERE_WIDTH),
		})
	end
	for index = 1, #PLACES, 2 do
		local left, right = board:AddHalves()
		AddPlace(PLACES[index], left)
		AddPlace(PLACES[index + 1], right)
	end
	return board
end

local function DistanceGroup(ui, parent, width, title, settings, keyX, keyY)
	return Group(ui, parent, width, title, {
		{ Range(settings, 'Left or right', keyX, -OFFSET, OFFSET), Range(settings, 'Up or down', keyY, -OFFSET, OFFSET) },
	})
end

local function AnchorGroups(ui, parent, width)
	local settings = Settings()
	return {
		PlacementGroup(ui, parent, width, settings),
		DistanceGroup(ui, parent, width, 'Distance at the cursor', settings, 'atCursorX', 'atCursorY'),
		DistanceGroup(ui, parent, width, 'Distance beside the cursor or next to it', settings, 'cursorOffsetX', 'cursorOffsetY'),
		Group(ui, parent, width, 'When you look away', {
			{ Toggle(settings, 'Hide instantly', 'hideInstantly', { tip = 'Gone right away, no slow fade' }) },
		}),
	}
end

local PANES = { look = LookGroups, content = ContentGroups, anchors = AnchorGroups }

local function Colored(text, color)
	return CreateColor(color[1], color[2], color[3]):WrapTextInColorCode(text)
end

local function ClassColored(text, classFile)
	return C_ClassColor.GetClassColor(classFile):WrapTextInColorCode(text)
end

-- left and right text of every line, in the order the real one adds them
local Lines = {}

function Lines:Add(left, right, size, color)
	table.insert(self, { left = left, right = right, size = size or 'fontSize', color = color })
end

function Lines:AddPair(label, value)
	self:Add(Tooltip.PairText(label, value))
end

function Lines:AddTargets(settings, target)
	if settings.showTarget then self:AddPair('Target', target) end
	if settings.showTargetedBy then
		self:AddPair('Targeted by (2)', ClassColored('Anduin', 'PRIEST') .. ', ' .. ClassColored('Thrall', 'SHAMAN'))
	end
end

local function LineColor(settings, color)
	return settings.lineColors and color or WHITE
end

local function LevelText(settings, difficulty)
	return Colored(UnitLevel('player'), LineColor(settings, Tooltip.COLORS.level[difficulty]))
end

local function FactionText(settings, name)
	local color = settings.factionColors and Tooltip.COLORS.faction[name]
	return color and Colored(name, color) or name
end

local function PlayerName(settings, classFile)
	local plain, titled = UnitName('player'), UnitPVPName('player')
	if titled == plain then titled = SAMPLE_TITLE:format(plain) end
	local name = Tooltip.TitledName(settings, titled, plain)
	if settings.classIcon == 'name' then
		local size = Tooltip.INLINE_ICON_SIZE
		name = CreateAtlasMarkup(GetClassAtlas(classFile), size, size) .. ' ' .. name
	end
	if settings.awayTags then name = name .. ' ' .. Colored(CHAT_FLAG_AFK, Tooltip.COLORS.away) end
	return name
end

local function SpecText(settings, className, classFile)
	local specIndex = C_SpecializationInfo.GetSpecialization()
	local specName, icon, role, _
	-- fresh characters have no spec yet
	if specIndex then _, specName, _, icon, role = C_SpecializationInfo.GetSpecializationInfo(specIndex) end
	local text = specName and specName .. ' ' .. className or className
	if settings.lineColors then text = ClassColored(text, classFile) end
	if settings.specIcon and icon then
		local size = Tooltip.INLINE_ICON_SIZE
		text = ('|T%s:%d:%d|t %s'):format(icon, size, size, text)
	end
	return text, role
end

local function ScoreText()
	local color = C_ChallengeMode.GetDungeonScoreRarityColor(SAMPLE_SCORE)
	return color and color:WrapTextInColorCode(tostring(SAMPLE_SCORE)) or tostring(SAMPLE_SCORE)
end

-- you, with some made up numbers
local function PlayerSample(settings)
	local className, classFile = UnitClass('player')
	local lines = CreateFromMixins(Lines)
	local nameColor = settings.classNames and C_ClassColor.GetClassColor(classFile) or nil
	lines:Add(PlayerName(settings, classFile), settings.healthText == 'name' and '86%' or nil, 'titleSize', nameColor)

	local guildName, rankName = GetGuildInfo('player')
	if not guildName then guildName, rankName = 'Your guild', 'Member' end
	lines:Add(Tooltip.GuildText(settings, guildName, rankName))

	lines:Add(LevelText(settings, 'difficult') .. ' ' .. UnitRace('player'))
	local spec, role = SpecText(settings, className, classFile)
	lines:Add(spec)
	local _, faction = UnitFactionGroup('player')
	if settings.showFaction then lines:Add(FactionText(settings, faction)) end

	if settings.healthText == 'bottom' then lines:AddPair('Health', '86%') end
	if settings.showRole then lines:AddPair('Role', Tooltip.ROLE_NAMES[role or 'DAMAGER']) end
	lines:AddTargets(settings, ClassColored('Jaina', 'MAGE'))
	if settings.showMount then
		lines:AddPair('Mount', (C_MountJournal.GetMountInfoByID(INVINCIBLE_ID)))
		-- the real one shows all of it, there's no room for that in here
		local source = settings.showMountSource and Tooltip.MountSource(INVINCIBLE_ID)[1]
		if source then lines:AddPair(source.label, source.text) end
	end
	if settings.showItemLevel then
		local _, equipped = GetAverageItemLevel()
		lines:AddPair('Item level', tostring(math.floor(equipped)))
	end
	if settings.showMythicScore then lines:AddPair('Mythic+ score', ScoreText()) end

	return {
		lines = lines,
		border = settings.classBorder and C_ClassColor.GetClassColor(classFile) or nil,
		cornerIcon = settings.classIcon == 'corner' and GetClassAtlas(classFile) or nil,
	}
end

local function NpcSample(settings)
	-- pandas on the turtle have no side yet
	local guard = GUARDS[UnitFactionGroup('player')] or GUARDS.Horde
	local lines = CreateFromMixins(Lines)
	lines:Add(Colored(guard.name, LineColor(settings, Tooltip.COLORS.reaction.hostile)), settings.healthText == 'name' and '62%' or nil, 'titleSize')
	lines:Add(LevelText(settings, 'verydifficult') .. ' Elite Humanoid')
	lines:Add(FactionText(settings, guard.faction))
	if settings.healthText == 'bottom' then lines:AddPair('Health', '62%') end
	lines:AddTargets(settings, 'You')
	if settings.showIDs and settings.ids.npc then lines:AddPair(Tooltip.ID_LABELS.npc, tostring(guard.id)) end
	return { lines = lines }
end

local function ItemSample(settings)
	local quality = ITEM_QUALITY_COLORS[LEGENDARY]
	local lines = CreateFromMixins(Lines)
	lines:Add(Colored(SPLINTER.name, { quality.r, quality.g, quality.b }), nil, 'titleSize')
	lines:Add('Soulbound')
	lines:Add('Small print', nil, 'smallSize')
	if settings.showMaxStack then lines:AddPair('Max stack', tostring(SPLINTER.maxStack)) end
	if settings.showIDs and settings.ids.item then lines:AddPair(Tooltip.ID_LABELS.item, tostring(SPLINTER.id)) end
	return { lines = lines, border = settings.qualityBorder and quality or nil }
end

local BUILDERS = { player = PlayerSample, npc = NpcSample, item = ItemSample }

-- what makes a tooltip bigger, all switched on
local EVERYTHING = {
	fontOutline = true,
	showTitles = true,
	awayTags = true,
	classIcon = 'name',
	specIcon = true,
	showGuildRank = true,
	showFaction = true,
	showRole = true,
	showTarget = true,
	showTargetedBy = true,
	showMount = true,
	showMountSource = true,
	showItemLevel = true,
	showMythicScore = true,
	showMaxStack = true,
	showIDs = true,
	ids = { item = true, npc = true },
}

local Sample = {}

function Sample:NewLine(index)
	local line = { left = self.tip:CreateFontString(nil, 'OVERLAY'), right = self.tip:CreateFontString(nil, 'OVERLAY') }
	line.right:SetJustifyH('RIGHT')
	self.lines[index] = line
	return line
end

function Sample:WriteLine(index, content, settings)
	local line = self.lines[index] or self:NewLine(index)
	-- same split as the real one, small plain text goes blurry with slug
	local WriteFont = settings.fontOutline and Pixel.SetFont or Pixel.SetPlainFont
	local size, outline = settings[content.size], settings.fontOutline and 'OUTLINE' or ''
	local font = Tooltip.FontPath() .. size .. outline
	for _, side in ipairs({ 'left', 'right' }) do
		local text = line[side]
		-- setting the same font again redraws it, and that shows
		if line.font ~= font then WriteFont(text, Tooltip.FontPath(), size, outline) end
		text:SetText(content[side] or '')
		text:SetTextColor(Painter.Color('skinText'))
		text:Show()
	end
	if content.color then line.left:SetTextColor(content.color:GetRGB()) end
	line.font = font
	return line
end

function Sample:DrawCorner()
	local atlas = self.content.cornerIcon
	self.corner:SetShown(atlas ~= nil)
	self.cornerEdge:SetShown(atlas ~= nil)
	if not atlas then return end

	local pixel = Pixel.PixelSizeFor(self.tip, 1)
	self.corner:SetAtlas(atlas)
	self.cornerEdge:SetPoint('TOPLEFT', self.corner, -pixel, pixel)
	self.cornerEdge:SetPoint('BOTTOMRIGHT', self.corner, pixel, -pixel)
end

function Sample:DrawBox(settings)
	local border = self.content.border
	local red, green, blue, alpha = Tooltip.FillColor()
	local edgeRed, edgeGreen, edgeBlue, edgeAlpha = Tooltip.EdgeColor()
	if border and settings.border then edgeRed, edgeGreen, edgeBlue, edgeAlpha = border.r, border.g, border.b, 1 end
	Pixel.SetTemplate(self.tip, red, green, blue, alpha, edgeRed, edgeGreen, edgeBlue, edgeAlpha, 1)
end

-- every line is as tall as its font says, an icon in the text would push the rest down
function Sample:WriteLines(settings)
	local content = BUILDERS[self.key](settings)
	local edge = SnapTo(self.tip, TIP.padding - TIP.lineGap / 2)
	local width, y = 0, edge
	for index, entry in ipairs(content.lines) do
		local line = self:WriteLine(index, entry, settings)
		local height = SnapTo(self.tip, settings[entry.size] + TIP.lineGap)
		line.left:SetHeight(height)
		line.right:SetHeight(height)
		line.left:SetPoint('TOPLEFT', TIP.padding, -y)
		line.right:SetPoint('TOPRIGHT', -TIP.padding, -y)
		local rightWidth = entry.right and line.right:GetStringWidth() + TIP.columnGap or 0
		width = math.max(width, line.left:GetStringWidth() + rightWidth)
		y = y + height
	end
	self.content = content
	return SnapTo(self.tip, width + TIP.padding * 2), y + edge
end

-- the most it can ever need with these fonts
function Sample:Measure(settings, scale)
	self.tip:SetScale(scale)
	local most, tallest = 0, 0
	for _, healthText in ipairs({ 'name', 'bottom' }) do
		local full = setmetatable(Mixin({ healthText = healthText }, EVERYTHING), { __index = settings })
		local width, height = self:WriteLines(full)
		most, tallest = math.max(most, width), math.max(tallest, height)
	end
	return most, tallest
end

function Sample:DrawText(settings)
	local width, height = self:WriteLines(settings)
	for index = #self.content.lines + 1, #self.lines do
		self.lines[index].left:Hide()
		self.lines[index].right:Hide()
	end
	self.tip:SetSize(self.width or width, height)
end

function Sample:Draw(settings)
	self:DrawText(settings)
	self:DrawBox(settings)
	self:DrawCorner()
end

-- only Content has one picked, the other pages change all three
function Sample:PaintPicked()
	local isContent = selected == 'content'
	local isPicked = isContent and picked == self.key
	local isHovered = self.frame:IsMouseMotionFocus()
	self.label:SetText(isPicked and 'Editing: ' .. SAMPLE_NAMES[self.key] or SAMPLE_NAMES[self.key])
	self.frame:SetAlpha((isPicked or isHovered or not isContent) and 1 or PREVIEW.dim)
	self.outline:SetShown(isPicked or isHovered)
	self.outline:SetAlpha(isPicked and 1 or PREVIEW.hoverAlpha)
end

local function PickSample(key)
	if picked ~= key then
		picked = key
		rail:Rebuild('content')
	end
	rail:Select('content')
end

local function NewTip(parent, key)
	local tip = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	local sample = Mixin({ key = key, tip = tip, lines = {} }, Sample)
	local corner = Tooltip.CORNER_ICON
	sample.corner = tip:CreateTexture(nil, 'OVERLAY', nil, 7)
	sample.corner:SetSize(corner.size, corner.size)
	sample.corner:SetPoint('TOPLEFT', -corner.out, corner.out)
	sample.cornerEdge = tip:CreateTexture(nil, 'OVERLAY', nil, 6)
	sample.cornerEdge:SetColorTexture(0, 0, 0, 1)
	return sample
end

local function BuildSample(stage, ui, key)
	local frame = CreateFrame('Button', nil, stage)
	local sample = NewTip(frame, key)
	sample.frame = frame
	sample.label = ui.Shadowed(frame, SAMPLE_NAMES[key], 12)
	sample.label:SetPoint('TOP')

	sample.outline = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
	sample.outline:SetPoint('TOPLEFT', sample.tip, -PREVIEW.outline, PREVIEW.outline)
	sample.outline:SetPoint('BOTTOMRIGHT', sample.tip, PREVIEW.outline, -PREVIEW.outline)
	Pixel.SetTemplate(sample.outline, 0, 0, 0, 0, 1, 1, 1, 1, 1)

	frame:SetScript('OnEnter', function() sample:PaintPicked() end)
	frame:SetScript('OnLeave', function() sample:PaintPicked() end)
	frame:SetScript('OnClick', function() PickSample(key) end)
	return sample
end

local Preview = {}

function Preview:PaintPicked()
	for _, sample in ipairs(self.samples) do sample:PaintPicked() end
end

-- the boxes fill their share and stay that wide, only a scale under 100 shrinks them.
-- text that doesn't fit shrinks in all three, so they still match
function Preview:Fit(settings)
	local room = self.width - PREVIEW.inset * 2 - PREVIEW.gap * (#self.samples - 1)
	local roomDown = self.height - PREVIEW.insetDown * 2 - PREVIEW.label
	local boxScale = math.min(1, settings.scale / 100)
	local scale = boxScale
	-- text isn't exactly as wide at another scale, so the second round checks the first
	for _ = 1, 2 do
		for _, sample in ipairs(self.samples) do
			local width, height = sample:Measure(settings, scale)
			scale = math.min(scale, room * SHARES[sample.key] * boxScale / width, roomDown * boxScale / height)
		end
	end

	local x = PREVIEW.inset
	for _, sample in ipairs(self.samples) do
		local tip, width = sample.tip, room * SHARES[sample.key]
		tip:SetScale(scale)
		sample.width = SnapTo(tip, width * boxScale / scale)
		sample.frame:SetSize(width, roomDown + PREVIEW.label)
		sample.frame:SetPoint('TOPLEFT', SnapTo(self.stage, x), -PREVIEW.insetDown)
		tip:SetPoint('TOPLEFT', SnapTo(tip, width * (1 - boxScale) / 2 / scale), -SnapTo(tip, PREVIEW.label / scale))
		x = x + width + PREVIEW.gap
	end
end

-- switches aren't in here on purpose, none of them may move a box
function Preview:Refresh()
	local settings = Settings()
	local look = table.concat({
		Tooltip.FontPath(), settings.titleSize, settings.fontSize, settings.smallSize,
		settings.scale, self.stage:GetEffectiveScale(),
	}, ' ')
	if self.look ~= look then self:Fit(settings) end
	self.look = look
	for _, sample in ipairs(self.samples) do sample:Draw(settings) end
	self:PaintPicked()
	test:Refresh()
	if self.realSize then self:DrawRealSize(settings) end
end

function Preview:DrawRealSize(settings)
	local tip = self.realSize.tip
	tip:SetScale(UIParent:GetEffectiveScale() * settings.scale / 100)
	tip:SetPoint('TOPRIGHT', tip:GetParent(), 'BOTTOMRIGHT', 0, -PREVIEW.realGap * Pixel.PixelSizeFor(tip, 1))
	self.realSize:Draw(settings)
end

-- the preview is full at 100, so one as big as the real ones hangs under the slider
function Preview:ShowRealSize(box)
	if not self.realSize then
		self.realSize = NewTip(box, 'player')
		local tip = self.realSize.tip
		tip:SetIgnoreParentScale(true)
		tip:SetClampedToScreen(true)
		-- with no room down there it goes behind the slider, not over it
		tip:SetFrameLevel(box:GetFrameLevel() - 1)
	end
	self:DrawRealSize(Settings())
end

-- a pretend one on the screen, drag it where the real ones should go
local Test = {}

function Test:Refresh()
	if not self.tip:IsShown() then return end
	local settings = Settings()
	self.tip:SetScale(settings.scale / 100)
	-- a drag stops one pixel from the edge, the sliders can put it right at it
	local pixel = Pixel.PixelSizeFor(self.tip, 1)
	local function Stop(key, side)
		if Tooltip.SpotWall(key) ~= side then return pixel end
		return math.min(math.round(Pixel.ToPixels(Tooltip.SpotDistance(key))), 1) * pixel
	end
	self.tip:SetClampRectInsets(-Stop('spotX', 'LEFT'), Stop('spotX', 'RIGHT'), Stop('spotY', 'TOP'), -Stop('spotY', 'BOTTOM'))
	self:Draw(settings)
end

function Test:SetShown(isShown)
	self.tip:SetShown(isShown)
	Tooltip.HangTest(self.tip)
	self:Refresh()
end

local function BuildTest()
	test = Mixin(NewTip(UIParent, 'player'), Test)
	local tip = test.tip
	tip:SetFrameStrata('TOOLTIP')
	tip:Hide()
	BUI.Dragging.MakeDraggable(tip, {
		wholePixels = true, clamp = true, keepPlacement = true,
		showHint = true, hintText = 'Drag it, right-click when you are done',
		onPositionChanged = function()
			Tooltip.SaveSpot(tip)
			test:Refresh()
			Tooltip.HangTest(tip)
			Kit.Repaint()
		end,
		onRightClick = function()
			tip:Hide()
			Kit.Repaint()
		end,
	})
end

local function CopyFrom(name)
	Tooltip.CopyFrom(name)
	MoveTest()
end

-- bottom right, the item one never gets that long
local function AddCopyMenu(ui, stage)
	local menu = Kit.CopyMenu(ui, stage, {
		title = 'Copy tooltips', tip = 'Another profile, all of its tooltip settings. It asks first',
		Profiles = Kit.OtherProfiles, Copy = CopyFrom,
		Question = function(name)
			return ('Replace your tooltip settings with the ones from "%s"? That is everything in Look, Content and Anchors.'):format(name)
		end,
	})
	menu:SetPoint('BOTTOMRIGHT', -PREVIEW.inset, PREVIEW.insetDown)
	-- the boxes take clicks all the way down
	menu:SetFrameLevel(stage:GetFrameLevel() + PREVIEW.menuLevel)
	ui.Bind(menu, function() menu:SetShown(#Kit.OtherProfiles() > 0) end)
end

local function BuildPreview(card, ui)
	local stage = CreateFrame('Frame', nil, card)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	if not test then BuildTest() end
	preview = Mixin({ stage = stage, width = card:GetWidth(), height = card:GetHeight(), samples = {} }, Preview)
	for index, key in ipairs(SAMPLES) do preview.samples[index] = BuildSample(stage, ui, key) end
	AddCopyMenu(ui, stage)
	ui.Bind(stage, RefreshPreview)
	-- a font that wasn't loaded yet measures wrong, so look again every time it opens
	stage:SetScript('OnShow', function()
		preview.look = nil
		preview:Refresh()
	end)
end

local function BuildPage(pageFrame)
	local skin = Skin.GetSkinRegistry()[SKIN_ID]
	local page = Layout.Page(pageFrame, PAGE_WIDTH)
	rail = Layout.RailPage(page:GetTab(1), { window = Kit.Window() }, {
		plain = true,
		title = 'Tooltips',
		placeholder = 'Search tooltip settings...',
		tabs = { 'look', 'content', 'anchors' },
		disabled = function() return not Skin.IsSkinEnabled(SKIN_ID) end,
		tools = { {
			icon = 'enable',
			get = function() return Skin.IsSkinEnabled(SKIN_ID) end,
			set = function(value)
				Skin.SetSkinEnabled(SKIN_ID, value)
				if not value then BUI.SkinningPage.ConfirmReload(skin) end
			end,
		} },
		preview = { art = PREVIEW_ART, build = BuildPreview },
		rail = { groups = RAIL_GROUPS, tall = true, selected = selected },
		build = function(ui, _, parent, width, item) return PANES[item.id](ui, parent, width) end,
	})
	hooksecurefunc(rail, 'Select', function(_, id)
		selected = id
		preview:PaintPicked()
	end)
	pageFrame._page = rail.adapter
	page:AutoRefresh()
end

BUI.PageEngine.RegisterPage(SKIN_ID, {
	title = 'Tooltips',
	buttonText = 'Tooltips',
	icon = 'chat',
	OnBuild = BuildPage,
	-- the search opens Content expecting the player's settings
	OnHide = function()
		if picked == 'player' then return end
		picked = 'player'
		rail:Rebuild('content')
	end,
})
