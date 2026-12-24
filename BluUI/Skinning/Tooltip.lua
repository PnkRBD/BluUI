local _, BUI = ...

local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local IsSecret = BUI.Tools.IsSecretValue
local DataType = Enum.TooltipDataType

local SKIN_ID = 'tooltips'
local WINDOW_FONT = 'LIBRARY'
local INLINE_ICON_SIZE = 14
local CORNER_ICON = { size = 18, out = 10 }

local TOOLTIPS = {
	'GameTooltip', 'ShoppingTooltip1', 'ShoppingTooltip2', 'ItemRefTooltip', 'ItemRefShoppingTooltip1', 'ItemRefShoppingTooltip2',
	'EmbeddedItemTooltip', 'FriendsTooltip', 'QuickKeybindTooltip', 'GameSmallHeaderTooltip', 'SettingsTooltip', 'LibDBIconTooltip',
	'QueueStatusFrame',
}
local SCALED_TOOLTIPS = { 'GameTooltip', 'ShoppingTooltip1', 'ShoppingTooltip2', 'ItemRefTooltip', 'ItemRefShoppingTooltip1', 'ItemRefShoppingTooltip2', 'QueueStatusFrame' }
local FONT_SIZES = { GameTooltipHeaderText = 'titleSize', GameTooltipText = 'fontSize', GameTooltipTextSmall = 'smallSize' }
-- the queue pop-up on the minimap eye writes its own text
local QUEUE_FONTS = {
	Title = { ours = 'GameTooltipHeaderText', blizzard = 'GameFontHighlightLarge' },
	Status = { ours = 'GameTooltipText', blizzard = 'GameFontNormal' },
	SubTitle = { ours = 'GameTooltipText', blizzard = 'GameFontNormal' },
	TimeInQueue = { ours = 'GameTooltipText', blizzard = 'GameFontNormal' },
	AverageWait = { ours = 'GameTooltipText', blizzard = 'GameFontNormal' },
	ExtraText = { ours = 'GameTooltipTextSmall', blizzard = 'GameFontDisableSmall' },
}
local QUEUE_COUNT_FONT = { ours = 'GameTooltipText', blizzard = 'GameFontHighlight' }
local QUEUE_COUNTS = { 'TanksFound', 'HealersFound', 'DamagersFound' }
local COMPARE_GAP = 2
local COMPARE_SIDES = { RIGHT = -1, TOPRIGHT = -1, LEFT = 1, TOPLEFT = 1 }
local CURSOR_ANCHORS = {
	cursor = { anchor = 'ANCHOR_CURSOR', side = 0 },
	cursorLeft = { anchor = 'ANCHOR_CURSOR_LEFT', side = -1 },
	cursorRight = { anchor = 'ANCHOR_CURSOR_RIGHT', side = 1 },
}

local ROLE_NAMES = { TANK = 'Tank', HEALER = 'Healer', DAMAGER = 'Damage' }
local ID_LABELS = {
	[DataType.Item] = 'Item ID',
	[DataType.Toy] = 'Item ID',
	[DataType.Spell] = 'Spell ID',
	[DataType.Macro] = 'Spell ID',
	[DataType.UnitAura] = 'Spell ID',
	[DataType.Mount] = 'Mount ID',
	[DataType.Unit] = 'NPC ID',
	[DataType.Currency] = 'Currency ID',
	[DataType.Achievement] = 'Achievement ID',
	[DataType.Quest] = 'Quest ID',
	[DataType.BattlePet] = 'Pet ID',
}

local REACTION_COLORS = {
	hostile = { 0.95, 0.4, 0.42 },
	neutral = { 1, 0.84, 0.4 },
	friendly = { 0.42, 0.85, 0.58 },
	tapped = { 0.6, 0.6, 0.66 },
}
-- same keys as Blizzard's QuestDifficultyColors
local LEVEL_COLORS = {
	impossible = { 1, 0.4, 0.42 },
	verydifficult = { 1, 0.62, 0.35 },
	difficult = { 1, 0.86, 0.42 },
	standard = { 0.45, 0.85, 0.6 },
	trivial = { 0.6, 0.6, 0.66 },
}
local FACTION_COLORS = { [FACTION_HORDE] = { 0.95, 0.38, 0.38 }, [FACTION_ALLIANCE] = { 0.38, 0.62, 1 } }
local GUILD_COLOR = { 0.72, 0.62, 1 }
local AWAY_COLOR = { 1, 0.62, 0.25 }

local PAGE_GROUPS = {
	{ title = 'General', items = {
		{ id = 'text', label = 'Font', icon = 'text' },
		{ id = 'panel', label = 'Colors', icon = 'palette' },
		{ id = 'position', label = 'Anchors', icon = 'location' },
		{ id = 'content', label = 'Content', icon = 'party' },
	} },
}
-- these share one page, everything else has its own
local CONTENT = { 'health', 'units', 'lines' }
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
	{ value = 'never', text = 'Hide' },
}
local WORLD_CHOICES = {
	{ value = 'default', text = 'Game default' },
	{ value = 'cursor', text = 'At the cursor' },
	{ value = 'cursorLeft', text = 'Left of the cursor' },
	{ value = 'cursorRight', text = 'Right of the cursor' },
}
local WHERE_CHOICES = CopyTable(WORLD_CHOICES)
table.insert(WHERE_CHOICES, { value = 'beside', text = 'Next to it' })
local KINDS = {
	{ key = 'world', label = 'In the world', about = 'Players, creatures and objects like feasts you point at' },
	{ key = 'units', label = 'Unit frames', about = 'Player, target, party and raid frames' },
	{ key = 'actions', label = 'Action bars', about = 'Spells and items on your bars' },
	{ key = 'bags', label = 'Bags and bank', about = 'Items in your bags and bank' },
	{ key = 'cdm', label = 'Cooldown Manager', about = 'Icons and bars in the cooldown manager' },
}

local context = Skin.Define(SKIN_ID, {
	name = 'Tooltips',
	description = 'Game tooltips for items, spells, units and links: dark shell, thin border, window font, flat health bar.',
	icon = 'Interface/Icons/INV_Misc_Note_01',
	page = SKIN_ID,
})
context.info.rail = { groups = PAGE_GROUPS }
local Enabled, Guard = context.Enabled, context.Guard

-- everything we know about a tooltip stays in here, a field on the tooltip itself taints it
local function WeakKeys()
	return setmetatable({}, { __mode = 'k' })
end
local shells, dressed, hooked, faded, tints, scales, corners = WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys()
local queueEntries = WeakKeys()
local fonts = {}
local isMuted = false

local Tooltip, Unit, Place = {}, {}, {}

local function Settings()
	return BUI.GetDB().skinning.tooltipSettings
end

local function FillColor()
	local settings = Settings()
	local color = settings.backgroundColor or Skin.PALETTE.panel
	return color[1], color[2], color[3], settings.opacity / 100
end

local function EdgeColor(frame)
	local settings = Settings()
	if not settings.border then return 0, 0, 0, 0 end
	local tint = tints[frame]
	if tint then return tint[1], tint[2], tint[3], 1 end
	local color = settings.borderColor or Skin.PALETTE.edge
	return color[1], color[2], color[3], color[4] or 1
end

local function NewShell(frame)
	local fill = frame:CreateTexture(nil, 'BACKGROUND', nil, -8)
	fill:SetAllPoints()
	local edges = {}
	for index = 1, 4 do edges[index] = frame:CreateTexture(nil, 'BORDER') end

	local top, bottom, left, right = unpack(edges)
	top:SetPoint('TOPLEFT')
	top:SetPoint('TOPRIGHT')
	bottom:SetPoint('BOTTOMLEFT')
	bottom:SetPoint('BOTTOMRIGHT')
	left:SetPoint('TOPLEFT')
	left:SetPoint('BOTTOMLEFT')
	right:SetPoint('TOPRIGHT')
	right:SetPoint('BOTTOMRIGHT')
	return { fill = fill, edges = edges }
end

local function PaintEdges(frame)
	local shell = shells[frame]
	if not shell then return end
	local red, green, blue, alpha = EdgeColor(frame)
	for _, edge in ipairs(shell.edges) do edge:SetColorTexture(red, green, blue, alpha) end
end

local function PaintShell(frame)
	local shell = shells[frame]
	local pixel = Pixel.PixelSizeFor(frame, 1)
	local top, bottom, left, right = unpack(shell.edges)
	top:SetHeight(pixel)
	bottom:SetHeight(pixel)
	left:SetWidth(pixel)
	right:SetWidth(pixel)
	shell.fill:SetColorTexture(FillColor())
	PaintEdges(frame)
end

local function SetShellShown(frame, isShown)
	local shell = shells[frame]
	if not shell then return end
	shell.fill:SetShown(isShown)
	for _, edge in ipairs(shell.edges) do edge:SetShown(isShown) end
end

local function ShowShell(frame)
	shells[frame] = shells[frame] or NewShell(frame)
	PaintShell(frame)
	SetShellShown(frame, true)
end

local function SetTint(tooltip, red, green, blue)
	local tint = tints[tooltip]
	if not tint and not red then return end
	if tint and tint[1] == red and tint[2] == green and tint[3] == blue then return end
	tints[tooltip] = red and { red, green, blue } or nil
	PaintEdges(tooltip)
end

local function AddPair(tooltip, label, text)
	local labelRed, labelGreen, labelBlue = Painter.Color('skinLabel')
	local red, green, blue = Painter.Color('skinText')
	tooltip:AddDoubleLine(label, text, labelRed, labelGreen, labelBlue, red, green, blue)
end

local function ColorCode(red, green, blue)
	return ('|cff%02x%02x%02x'):format(math.floor(red * 255), math.floor(green * 255), math.floor(blue * 255))
end

local function QualityColor(data)
	local item = data.hyperlink or data.id
	if IsSecret(item) or not item then return nil end
	local quality = C_Item.GetItemQualityByID(item)
	if IsSecret(quality) or not quality or quality <= 1 then return nil end
	return ITEM_QUALITY_COLORS[quality]
end

local function ClassColor(classFile)
	if IsSecret(classFile) or not classFile then return nil end
	return C_ClassColor.GetClassColor(classFile)
end

local function UnitColor(unit)
	local _, classFile = UnitClass(unit)
	return ClassColor(classFile)
end

local function ContentColor(data)
	if IsSecret(data.type) then return nil end
	local settings = Settings()
	local color
	if data.type == DataType.Item and settings.qualityBorder then
		color = QualityColor(data)
	elseif data.type == DataType.Unit and settings.classBorder and not IsSecret(data.guid) and data.guid then
		local _, classFile = GetPlayerInfoByGUID(data.guid)
		color = ClassColor(classFile)
	end
	if color then return color.r, color.g, color.b end
end

local function NpcID(data)
	if IsSecret(data.guid) or not data.guid then return nil end
	local kind, _, _, _, _, npcID = strsplit('-', data.guid)
	if kind == 'Creature' or kind == 'Vehicle' then return tonumber(npcID) end
end

local function MacroSpellID(data)
	if not data.lines or issecrettable(data.lines) then return nil end
	local first = data.lines[1]
	if not first or issecrettable(first) then return nil end
	return first.tooltipID
end

function Tooltip.AddID(tooltip, data)
	if not Settings().showIDs or IsSecret(data.type) or not data.type then return end
	local label = ID_LABELS[data.type]
	if not label then return end

	local id = data.id
	if data.type == DataType.Unit then
		id = NpcID(data)
	elseif data.type == DataType.Macro then
		id = MacroSpellID(data)
	end
	if IsSecret(id) or type(id) ~= 'number' or id <= 0 then return end
	AddPair(tooltip, label, tostring(id))
end

function Unit.Token(data)
	if IsSecret(data.type) or data.type ~= DataType.Unit then return nil end
	if IsSecret(data.guid) or not data.guid then return nil end
	local unit = UnitTokenFromGUID(data.guid)
	if IsSecret(unit) then return nil end
	return unit
end

-- the percent can be secret. formatting it is fine, looking at it is not
local function HealthText(data)
	local unit = Unit.Token(data)
	if not unit then return nil end
	local isDead = UnitIsDeadOrGhost(unit)
	if not IsSecret(isDead) and isDead then return DEAD end
	local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
	if type(percent) == 'number' then return ('%.0f%%'):format(percent) end
end

function Tooltip.AddHealth(tooltip, data)
	local place = Settings().healthText
	if place ~= 'name' and place ~= 'bottom' then return end
	local text = HealthText(data)
	if not text then return end
	if place == 'bottom' then return AddPair(tooltip, 'Health', text) end

	local name = tooltip:GetName()
	local right = name and _G[name .. 'TextRight1']
	if not right then return end
	right:SetText(text)
	local red, green, blue = Painter.Color('skinText')
	right:SetTextColor(red, green, blue)
	right:Show()
end

-- the unit extras only ever go on GameTooltip
local function ReadLine(index)
	local line = _G['GameTooltipTextLeft' .. index]
	local text = line and line:GetText()
	if IsSecret(text) or not text then return nil end
	return line, text
end

local function ColorLine(line, color)
	line:SetTextColor(color[1], color[2], color[3])
end

function Unit.Name(unit)
	local name = UnitName(unit)
	if IsSecret(name) or not name then return nil end
	local color = UnitColor(unit)
	return color and color:WrapTextInColorCode(name) or name
end

function Unit.AddTarget(unit)
	local target = unit .. 'target'
	local exists = UnitExists(target)
	if IsSecret(exists) or not exists then return end
	local isYou = UnitIsUnit(target, 'player')
	if IsSecret(isYou) then return end
	local name = isYou and 'You' or Unit.Name(target)
	if name then AddPair(GameTooltip, 'Target', name) end
end

function Unit.AddTargetedBy(unit)
	if not IsInGroup() then return end

	local names = {}
	local function Check(member)
		local isTargeting = UnitIsUnit(member .. 'target', unit)
		if not IsSecret(isTargeting) and isTargeting then table.insert(names, Unit.Name(member)) end
	end
	Check('player')
	if IsInRaid() then
		for index = 1, GetNumGroupMembers() do Check('raid' .. index) end
	else
		for index = 1, GetNumSubgroupMembers() do Check('party' .. index) end
	end
	if #names > 0 then AddPair(GameTooltip, ('Targeted by (%d)'):format(#names), table.concat(names, ', ')) end
end

function Unit.AddRole(unit)
	if not IsInGroup() then return end
	local role = UnitGroupRolesAssigned(unit)
	if not IsSecret(role) and ROLE_NAMES[role] then AddPair(GameTooltip, 'Role', ROLE_NAMES[role]) end
end

function Unit.MountID(unit)
	for index = 1, 40 do
		local aura = C_UnitAuras.GetAuraDataByIndex(unit, index, 'HELPFUL')
		if not aura or issecrettable(aura) or IsSecret(aura.spellId) then return nil end
		local mountID = C_MountJournal.GetMountFromSpell(aura.spellId)
		if mountID then return mountID end
	end
end

function Unit.AddMount(unit)
	-- keys and raids lock auras out of combat too
	if InCombatLockdown() or BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked() then return end
	local mountID = Unit.MountID(unit)
	if not mountID then return end
	local name, _, icon, _, _, _, _, _, _, _, isCollected = C_MountJournal.GetMountInfoByID(mountID)
	if not name then return end

	local text = ('|T%s:0|t %s'):format(icon, name)
	if not isCollected then text = ('%s %s(not collected)|r'):format(text, ColorCode(Painter.Color('skinLabel'))) end
	AddPair(GameTooltip, 'Mount', text)
end

function Unit.AddMythicScore(unit)
	local summary = C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
	if not summary or issecrettable(summary) then return end
	local score = summary.currentSeasonScore
	if IsSecret(score) or type(score) ~= 'number' or score <= 0 then return end
	local color = C_ChallengeMode.GetDungeonScoreRarityColor(score)
	AddPair(GameTooltip, 'Mythic+ score', color and color:WrapTextInColorCode(tostring(score)) or tostring(score))
end

function Unit.ShowGuildRank(unit)
	local guildName, rankName = GetGuildInfo(unit)
	if IsSecret(guildName) or IsSecret(rankName) or not guildName or not rankName then return end
	for index = 2, 4 do
		local line, text = ReadLine(index)
		if line and text:find(guildName, 1, true) then
			local right = _G['GameTooltipTextRight' .. index]
			right:SetText(rankName)
			right:SetTextColor(Painter.Color('skinLabel'))
			right:Show()
			return
		end
	end
end

function Unit.HideTitle(unit)
	local line, text = ReadLine(1)
	local titled = UnitPVPName(unit)
	local plain = UnitName(unit)
	if not line or IsSecret(titled) or IsSecret(plain) or not titled or not plain or titled == plain then return end
	local first = text:find(titled, 1, true)
	if first then line:SetText(text:sub(1, first - 1) .. plain .. text:sub(first + #titled)) end
end

function Unit.ColorName(unit)
	local color = UnitColor(unit)
	if color then GameTooltipTextLeft1:SetTextColor(color.r, color.g, color.b) end
end

function Unit.ReactionColor(unit)
	local isTapped = UnitIsTapDenied(unit)
	if IsSecret(isTapped) then return nil end
	if isTapped then return REACTION_COLORS.tapped end
	local reaction = UnitReaction(unit, 'player')
	if IsSecret(reaction) or type(reaction) ~= 'number' then return nil end
	if reaction <= 3 then return REACTION_COLORS.hostile end
	return reaction == 4 and REACTION_COLORS.neutral or REACTION_COLORS.friendly
end

function Unit.LevelColor(unit)
	local level = UnitEffectiveLevel(unit)
	if IsSecret(level) or type(level) ~= 'number' then return nil end
	if level <= 0 then return LEVEL_COLORS.impossible end
	return LEVEL_COLORS[FindInTable(QuestDifficultyColors, GetCreatureDifficultyColor(level))]
end

-- turns 'Level %s' into a pattern that finds the number and where it sits
local function LevelPattern()
	if not TOOLTIP_UNIT_LEVEL:find('%s', 1, true) then return nil end
	local escaped = TOOLTIP_UNIT_LEVEL:gsub('[%^%$%(%)%.%[%]%*%+%-%?]', '%%%0')
	return (escaped:gsub('%%s', '()([%%d%%?]+)()', 1))
end
local levelPattern = LevelPattern()

function Unit.ColorLevel(line, text, unit)
	if not levelPattern then return false end
	local first, level, after = text:match(levelPattern)
	if not first then return false end
	local color = Unit.LevelColor(unit)
	if color then line:SetText(text:sub(1, first - 1) .. ColorCode(unpack(color)) .. level .. '|r' .. text:sub(after)) end
	return true
end

function Unit.ColorPlayerLines(unit)
	local guildName = GetGuildInfo(unit)
	if IsSecret(guildName) then guildName = nil end
	local className, classFile = UnitClass(unit)
	if IsSecret(className) then className = nil end
	local classColor = ClassColor(classFile)

	for index = 2, GameTooltip:NumLines() do
		local line, text = ReadLine(index)
		if line then
			if guildName and text:find(guildName, 1, true) then
				ColorLine(line, GUILD_COLOR)
			elseif not Unit.ColorLevel(line, text, unit) and className and classColor and text:find(className, 1, true) then
				line:SetTextColor(classColor.r, classColor.g, classColor.b)
			end
		end
	end
end

function Unit.ColorCreatureLines(unit)
	local color = Unit.ReactionColor(unit)
	if color then ColorLine(GameTooltipTextLeft1, color) end
	for index = 2, GameTooltip:NumLines() do
		local line, text = ReadLine(index)
		if line then Unit.ColorLevel(line, text, unit) end
	end
end

function Unit.ColorFaction()
	for index = 2, GameTooltip:NumLines() do
		local line, text = ReadLine(index)
		if line and FACTION_COLORS[text] then ColorLine(line, FACTION_COLORS[text]) end
	end
end

local function CreateCorner()
	local icon = GameTooltip:CreateTexture(nil, 'OVERLAY', nil, 7)
	icon:SetSize(CORNER_ICON.size, CORNER_ICON.size)
	icon:SetPoint('TOPLEFT', GameTooltip, 'TOPLEFT', -CORNER_ICON.out, CORNER_ICON.out)
	local edge = GameTooltip:CreateTexture(nil, 'OVERLAY', nil, 6)
	edge:SetColorTexture(0, 0, 0, 1)
	corners[GameTooltip] = { icon = icon, edge = edge }
end

function Unit.HideCorner(tooltip)
	local corner = corners[tooltip]
	if not corner then return end
	corner.icon:Hide()
	corner.edge:Hide()
end

function Unit.ShowCorner(atlas)
	if not corners[GameTooltip] then CreateCorner() end
	local corner = corners[GameTooltip]
	local pixel = Pixel.PixelSizeFor(GameTooltip, 1)
	corner.edge:ClearAllPoints()
	corner.edge:SetPoint('TOPLEFT', corner.icon, 'TOPLEFT', -pixel, pixel)
	corner.edge:SetPoint('BOTTOMRIGHT', corner.icon, 'BOTTOMRIGHT', pixel, -pixel)
	corner.icon:SetAtlas(atlas)
	corner.icon:Show()
	corner.edge:Show()
end

function Unit.AddClassIcon(unit)
	local place = Settings().classIcon
	if place ~= 'corner' and place ~= 'name' then return end
	local _, classFile = UnitClass(unit)
	if IsSecret(classFile) or not classFile then return end

	local atlas = GetClassAtlas(classFile)
	if place == 'corner' then return Unit.ShowCorner(atlas) end
	local line, text = ReadLine(1)
	if line then line:SetText(CreateAtlasMarkup(atlas, INLINE_ICON_SIZE, INLINE_ICON_SIZE) .. ' ' .. text) end
end

function Unit.SpecIcon(classID, text)
	for index = 1, GetNumSpecializationsForClassID(classID) do
		local _, name, _, icon = GetSpecializationInfoForClassID(classID, index)
		if name and text:sub(1, #name) == name then return icon end
	end
end

function Unit.AddSpecIcon(unit)
	local className, _, classID = UnitClass(unit)
	if IsSecret(className) or IsSecret(classID) or not className or not classID then return end
	for index = 2, GameTooltip:NumLines() do
		local line, text = ReadLine(index)
		local icon = line and text:find(className, 1, true) and Unit.SpecIcon(classID, text)
		if icon then
			line:SetText(('|T%s:%d:%d|t %s'):format(icon, INLINE_ICON_SIZE, INLINE_ICON_SIZE, text))
			return
		end
	end
end

function Unit.AwayTag(unit)
	local isAway = UnitIsAFK(unit)
	if not IsSecret(isAway) and isAway then return CHAT_FLAG_AFK end
	local isBusy = UnitIsDND(unit)
	if not IsSecret(isBusy) and isBusy then return CHAT_FLAG_DND end
end

function Unit.AddAwayTag(unit)
	local tag = Unit.AwayTag(unit)
	local line, text = ReadLine(1)
	if tag and line then line:SetText(('%s %s%s|r'):format(text, ColorCode(unpack(AWAY_COLOR)), tag)) end
end

-- the order matters: each step reads the text the one before it left behind
function Unit.Decorate(data)
	Unit.HideCorner(GameTooltip)
	local unit = Unit.Token(data)
	if not unit then return end
	local isPlayer = UnitIsPlayer(unit)
	if IsSecret(isPlayer) then return end

	local settings = Settings()
	if isPlayer then
		if not settings.showTitles then Unit.HideTitle(unit) end
		Unit.AddClassIcon(unit)
		if settings.classNames then Unit.ColorName(unit) end
		if settings.lineColors then Unit.ColorPlayerLines(unit) end
		if settings.specIcon then Unit.AddSpecIcon(unit) end
	elseif settings.lineColors then
		Unit.ColorCreatureLines(unit)
	end
	if settings.factionColors then Unit.ColorFaction() end
	if isPlayer and settings.awayTags then Unit.AddAwayTag(unit) end
	if isPlayer and settings.showGuildRank then Unit.ShowGuildRank(unit) end
	if settings.showRole then Unit.AddRole(unit) end
	if settings.showTarget then Unit.AddTarget(unit) end
	if settings.showTargetedBy then Unit.AddTargetedBy(unit) end
	if isPlayer and settings.showMount then Unit.AddMount(unit) end
	if isPlayer and settings.showMythicScore then Unit.AddMythicScore(unit) end
end

local function KindOf(owner)
	if not owner or owner:IsForbidden() then return nil end
	if owner == UIParent or owner == WorldFrame then return 'world' end
	if owner.GetBagID or owner.GetBankTabID then return 'bags' end
	if owner.GetCooldownID then return 'cdm' end
	if owner.unit or owner:GetAttribute('unit') then return 'units' end
	if owner.action or owner:GetAttribute('action') then return 'actions' end
end

local function PlacementOf(kind)
	local placement = Settings().placement[kind]
	if InCombatLockdown() then return placement.combatShow, placement.combatWhere end
	return placement.show, placement.where
end

-- only the game tooltip ever gets muted
local function Unmute()
	if not isMuted then return end
	isMuted = false
	GameTooltip:SetAlpha(1)
end

local function ShouldHide(tooltip)
	if tooltip ~= GameTooltip or tooltip:IsForbidden() then return false end
	local kind = KindOf(tooltip:GetOwner())
	if not kind then return false end
	local show = PlacementOf(kind)
	return show ~= 'always' and not (show == 'shift' and IsShiftKeyDown())
end

-- true tells the game to leave the tooltip empty. Guard would swallow it, so this one checks the skin itself
function Place.OnBeforeData(tooltip)
	if not Enabled() or not ShouldHide(tooltip) then return end
	isMuted = true
	tooltip:SetAlpha(0)
	return true
end

function Place.Beside()
	Unmute()
	local owner = GameTooltip:GetOwner()
	local kind = KindOf(owner)
	if not kind or kind == 'world' or GameTooltip:IsAnchoringRestricted() then return end
	local _, where = PlacementOf(kind)
	if where ~= 'beside' then return end

	local settings = Settings()
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint('BOTTOMLEFT', owner, 'TOPRIGHT', settings.cursorOffsetX, settings.cursorOffsetY)
end

-- only right behind the game's own SetOwner, anywhere else ours would wipe the lines
function Place.ToCursor(tooltip, owner)
	if tooltip ~= GameTooltip or tooltip:IsForbidden() or tooltip:IsAnchoringRestricted() then return end
	local kind = KindOf(owner)
	if not kind then return end
	local _, where = PlacementOf(kind)
	local cursor = CURSOR_ANCHORS[where]
	if not cursor then return end
	local settings = Settings()
	tooltip:SetOwner(owner, cursor.anchor, cursor.side * settings.cursorOffsetX, settings.cursorOffsetY)
end

function Place.OnDefaultAnchor(tooltip, parent)
	if tooltip == GameTooltip and tooltip:GetAnchorType() == 'ANCHOR_NONE' then Place.ToCursor(tooltip, parent) end
end

function Place.CarryOldCursorSetting()
	local settings = Settings()
	if settings.atCursor == true then settings.placement.world.where = 'cursor' end
	settings.atCursor = nil
	if settings.cursorGap ~= nil then settings.cursorOffsetX = settings.cursorGap end
	settings.cursorGap = nil
end

function Tooltip.OnData(tooltip, data)
	if tooltip:IsForbidden() or not dressed[tooltip] or not data or issecrettable(data) then return end
	SetTint(tooltip, ContentColor(data))
	Tooltip.AddHealth(tooltip, data)
	if tooltip == GameTooltip then Unit.Decorate(data) end
	Tooltip.AddID(tooltip, data)
	if tooltip == GameTooltip then Place.Beside() end
end

function Tooltip.OnHide(tooltip)
	if tooltip == GameTooltip then Unmute() end
	SetTint(tooltip, nil)
	Unit.HideCorner(tooltip)
end

function Tooltip.DressHeader(header)
	for _, region in ipairs({ header:GetRegions() }) do
		if region:IsObjectType('Texture') then
			faded[region] = true
			region:SetAlpha(0)
		end
	end
	ShowShell(header)
end

function Tooltip.Dress(tooltip)
	if tooltip.NineSlice then tooltip.NineSlice:SetAlpha(0) end
	if dressed[tooltip] then return end
	dressed[tooltip] = true
	ShowShell(tooltip)
	if tooltip.CompareHeader then Tooltip.DressHeader(tooltip.CompareHeader) end

	if hooked[tooltip] then return end
	hooked[tooltip] = true
	tooltip:HookScript('OnHide', Guard(Tooltip.OnHide))
end

function Tooltip.Undress(tooltip)
	if tooltip.NineSlice then tooltip.NineSlice:SetAlpha(1) end
	SetShellShown(tooltip, false)
	if tooltip.CompareHeader then SetShellShown(tooltip.CompareHeader, false) end
end

function Tooltip.OnStyle(tooltip, _, isEmbedded)
	if not tooltip:IsForbidden() and not isEmbedded and not tooltip.IsEmbedded then Tooltip.Dress(tooltip) end
end

local function SpaceCompare(compare)
	local gap = Pixel.PixelSizeFor(compare, COMPARE_GAP)
	for index = 1, compare:GetNumPoints() do
		local point, relativeTo, relativePoint, x, y = compare:GetPoint(index)
		local side = COMPARE_SIDES[point]
		if side and relativePoint ~= point and not IsSecret(x) and not IsSecret(y) then
			compare:SetPoint(point, relativeTo, relativePoint, x + side * gap, y)
		end
	end
end

-- Blizzard puts the compare tooltips edge to edge
function Tooltip.OnCompare(manager)
	local compares = manager.tooltip and manager.tooltip.shoppingTooltips
	for _, compare in ipairs(compares or {}) do
		if compare:IsShown() and not compare:IsForbidden() and not compare:IsAnchoringRestricted() then SpaceCompare(compare) end
	end
end

local function FontPath()
	local name = Settings().font
	if name == BUI.C.GLOBAL_OPTION then return BUI.GetGlobalFont() end
	return name ~= WINDOW_FONT and BUI.FetchFont(name) or BUI.WindowFont()
end

function Tooltip.DressFonts()
	local settings = Settings()
	local path = FontPath()
	-- small plain text goes blurry with slug
	local Write = settings.fontOutline and Pixel.SetFont or Pixel.SetPlainFont
	for name, sizeKey in pairs(FONT_SIZES) do
		local font = _G[name]
		if not fonts[name] then
			local file, size, flags = font:GetFont()
			fonts[name] = { file = file, size = size, flags = flags, shadow = { font:GetShadowColor() } }
		end
		font:SetShadowColor(0, 0, 0, 0)
		Write(font, path, settings[sizeKey], settings.fontOutline and 'OUTLINE' or '')
	end
end

function Tooltip.RestoreFonts()
	for name, saved in pairs(fonts) do
		Pixel.SetPlainFont(_G[name], saved.file, saved.size, saved.flags)
		_G[name]:SetShadowColor(unpack(saved.shadow))
	end
end

local function SetQueueFonts(entry, look)
	for key, font in pairs(QUEUE_FONTS) do entry[key]:SetFontObject(font[look]) end
	for _, key in ipairs(QUEUE_COUNTS) do entry[key].Count:SetFontObject(QUEUE_COUNT_FONT[look]) end
end

function Tooltip.DressQueueEntries()
	for entry in QueueStatusFrame.statusEntriesPool:EnumerateActive() do
		if not queueEntries[entry] then
			queueEntries[entry] = true
			SetQueueFonts(entry, 'ours')
		end
	end
end

function Tooltip.UndressQueueEntries()
	for entry in pairs(queueEntries) do SetQueueFonts(entry, 'blizzard') end
	wipe(queueEntries)
end

function Tooltip.ApplyScale()
	for _, name in ipairs(SCALED_TOOLTIPS) do
		local tooltip = _G[name]
		if not tooltip:IsForbidden() then
			scales[tooltip] = scales[tooltip] or tooltip:GetScale()
			tooltip:SetScale(Settings().scale / 100)
		end
	end
end

function Tooltip.RestoreScale()
	for tooltip, scale in pairs(scales) do tooltip:SetScale(scale) end
	wipe(scales)
end

-- buffs outside the default frames have their own locked tooltip, the game only takes a backdrop for it
function Tooltip.DressAuras()
	AuraContainerInbound.SetTooltipBackdrop({
		backdropInfo = {
			bgFile = BUI.C.FALLBACK_TEXTURE,
			edgeFile = BUI.C.FALLBACK_TEXTURE,
			edgeSize = Pixel.PixelSizeFor(UIParent, 1),
		},
		centerColor = CreateColor(FillColor()),
		borderColor = CreateColor(EdgeColor()),
	})
end

function Tooltip.Enable()
	Place.CarryOldCursorSetting()
	for _, name in ipairs(TOOLTIPS) do
		local tooltip = _G[name]
		if tooltip and not tooltip:IsForbidden() then Tooltip.Dress(tooltip) end
	end
	GameTooltipStatusBar:SetAlpha(0)
	Tooltip.ApplyScale()
	Tooltip.DressFonts()
	Tooltip.DressQueueEntries()
	Tooltip.DressAuras()
end

function Tooltip.Disable()
	Unmute()
	for tooltip in pairs(dressed) do
		Tooltip.Undress(tooltip)
		Unit.HideCorner(tooltip)
	end
	for region in pairs(faded) do region:SetAlpha(1) end
	wipe(dressed)
	wipe(faded)
	wipe(tints)
	GameTooltipStatusBar:SetAlpha(1)
	Tooltip.RestoreScale()
	Tooltip.RestoreFonts()
	Tooltip.UndressQueueEntries()
	AuraContainerInbound.ResetTooltipStyle()
end

function Tooltip.Repaint()
	if not Enabled() then return end
	Tooltip.ApplyScale()
	for frame in pairs(shells) do PaintShell(frame) end
	Tooltip.DressFonts()
	Tooltip.DressAuras()
end

context.Hook('SharedTooltip_SetBackdropStyle', Tooltip.OnStyle)
context.Hook('GameTooltip_SetDefaultAnchor', Place.OnDefaultAnchor)
context.Hook('ContainerFrameItemButton_CalculateItemTooltipAnchors', function(button, tooltip) Place.ToCursor(tooltip, button) end)
context.Hook(GameTooltip, 'SetObjectTooltipPosition', function() Place.ToCursor(GameTooltip, GameTooltip:GetOwner()) end)
context.Hook(GameTooltip, 'SetOwner', function()
	Unmute()
	Unit.HideCorner(GameTooltip)
end)
context.Hook(QueueStatusFrame, 'GetEntry', Tooltip.DressQueueEntries)
context.Hook(TooltipComparisonManager, 'AnchorShoppingTooltips', Tooltip.OnCompare)
TooltipDataProcessor.AddTooltipPreCall(TooltipDataProcessor.AllTypes, Place.OnBeforeData)
TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, Guard(Tooltip.OnData))

context.OnDisable(Tooltip.Disable)
Skin.OnToggle(SKIN_ID, function(isEnabled)
	if isEnabled then Tooltip.Enable() end
end)
Painter.OnRepaint('Tooltips', Tooltip.Repaint)
Pixel.OnScaleChange('Tooltips', Tooltip.Repaint)

local Boards = {}

local function Bind(settings, factory, key)
	return {
		get = function() return settings[key] end,
		set = function(value) settings[key] = value end,
		default = function() return factory[key] end,
	}
end

local function BindColor(settings, key, role, hasOpacity)
	local function Read(color)
		return color[1], color[2], color[3], hasOpacity and color[4] or 1
	end
	return {
		kind = 'colorbox',
		opacity = hasOpacity,
		get = function() return Read(settings[key] or Skin.PALETTE[role]) end,
		set = function(red, green, blue, alpha) settings[key] = { red, green, blue, hasOpacity and alpha or nil } end,
		default = function() return Read(Skin.PALETTE[role]) end,
	}
end

function Boards.text(NewBoard, settings, factory)
	local fontItems = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
	table.insert(fontItems, 1, { value = WINDOW_FONT, text = 'Window font' })

	local function SizeRow(board, label, about, key)
		board:AddTools(label, about, {
			Mixin(Bind(settings, factory, key), { slot = 'box', compact = true, min = 8, max = 24, step = 1 }),
		}, Guard(Tooltip.DressFonts))
	end

	local board = NewBoard('Font')
	board:AddTools('Font', 'Typeface and outline', {
		{ icon = 'text', title = 'Font', options = {
			Mixin(Bind(settings, factory, 'font'), { label = 'Font', entries = fontItems }),
			Mixin(Bind(settings, factory, 'fontOutline'), { label = 'Outlined text' }),
		} },
	}, Guard(Tooltip.DressFonts))
	SizeRow(board, 'Large text', 'The name at the top of a tooltip', 'titleSize')
	SizeRow(board, 'Normal text', 'Everything under the name', 'fontSize')
	SizeRow(board, 'Small text', 'Small print, like the last line of the queue tooltip', 'smallSize')
	board:AddTools('Scale', 'Size of the whole tooltip, in percent', {
		Mixin(Bind(settings, factory, 'scale'), { slot = 'box', compact = true, min = 50, max = 200, step = 5 }),
	}, Guard(Tooltip.Repaint))
	return board
end

function Boards.panel(NewBoard, settings, factory)
	local Repaint = Guard(Tooltip.Repaint)
	local function HasNoBorder()
		return not settings.border
	end

	local board = NewBoard('Colors')
	board:AddTools('Background color', 'The box behind the text', { BindColor(settings, 'backgroundColor', 'panel') }, Repaint)
	board:AddTools('Background opacity', 'Lower shows more of the game through it', {
		Mixin(Bind(settings, factory, 'opacity'), { slot = 'box', compact = true, min = 0, max = 100, step = 1 }),
	}, Repaint)
	board:AddTools('Border', 'A thin line around the tooltip', { Bind(settings, factory, 'border') }, Repaint)
	board:AddTools('Color', 'The color of that line', {
		nested = true,
		disabled = HasNoBorder,
		BindColor(settings, 'borderColor', 'edge', true),
	}, Repaint)
	board:AddTools('Item quality', 'Items use their quality color', { nested = true, disabled = HasNoBorder, Bind(settings, factory, 'qualityBorder') })
	board:AddTools('Class color', 'Players use their class color', { nested = true, disabled = HasNoBorder, Bind(settings, factory, 'classBorder') })
	return board
end

function Boards.health(NewBoard, settings, factory)
	local board = NewBoard('Health')
	board:AddTools('Health text', 'Where the percent shows', { Mixin(Bind(settings, factory, 'healthText'), { entries = HEALTH_CHOICES }) })
	return board
end

function Boards.units(NewBoard, settings, factory)
	local board = NewBoard('Unit info')
	board:AddTools('Class icon', "An icon for the player's class", { Mixin(Bind(settings, factory, 'classIcon'), { entries = CLASS_ICON_CHOICES }) })

	-- two to a row
	local spare
	local function Switch(label, about, key)
		local half = spare
		if half then
			spare = nil
		else
			half, spare = board:AddHalves()
		end
		board:AddTools(label, about, { half = half, Bind(settings, factory, key) })
	end
	Switch('Spec icon', 'The spec icon at the start of the spec line', 'specIcon')
	Switch('Class colour names', 'Player names in their class colour', 'classNames')
	Switch('Colored lines', 'Creature names by friend or foe, guild, spec and level in color', 'lineColors')
	Switch('Faction colour', 'Horde in red, Alliance in blue', 'factionColors')
	Switch('Away and busy tags', '<AFK> or <DND> after the name', 'awayTags')
	Switch('Target', 'Who the unit is targeting, in their class colour', 'showTarget')
	Switch('Targeted by', 'Who in your group or raid is targeting the unit', 'showTargetedBy')
	Switch('Role', 'Tank, healer or damage for people in your group', 'showRole')
	Switch('Guild rank', "The player's rank beside their guild", 'showGuildRank')
	Switch('Player titles', 'Show titles in player names. Off shows the plain name', 'showTitles')
	Switch('Mount', 'What a player is riding, and whether you have it', 'showMount')
	Switch('Mythic+ score', 'Their Mythic+ rating this season, in its rarity color', 'showMythicScore')
	return board
end

function Boards.lines(NewBoard, settings, factory)
	local board = NewBoard('IDs')
	board:AddTools('Show IDs', 'The item, spell, NPC, quest, currency, mount or achievement ID', { Bind(settings, factory, 'showIDs') })
	return board
end

function Boards.position(NewBoard, settings, factory)
	local board = NewBoard('Anchors')
	board:AddTools('Offset', 'How far from the cursor, for Left or Right of the cursor and Next to it', {
		{ tooltip = 'Offset', title = 'Offset', options = {
			Mixin(Bind(settings, factory, 'cursorOffsetX'), { label = 'Horizontal', min = -100, max = 100, step = 1 }),
			Mixin(Bind(settings, factory, 'cursorOffsetY'), { label = 'Vertical', min = -100, max = 100, step = 1 }),
		} },
	})

	local function AddRow(kind, state, showKey, whereKey)
		local placement, shipped = settings.placement[kind.key], factory.placement[kind.key]
		board:AddTools(kind.label .. state, kind.about, {
			Mixin(Bind(placement, shipped, showKey), { entries = SHOW_CHOICES }),
			Mixin(Bind(placement, shipped, whereKey), { entries = kind.key == 'world' and WORLD_CHOICES or WHERE_CHOICES }),
		})
	end
	for _, kind in ipairs(KINDS) do
		AddRow(kind, ', out of combat', 'show', 'where')
		AddRow(kind, ', in combat', 'combatShow', 'combatWhere')
	end
	return board
end

function context.info.buildBoards(ui, parent, width, item)
	local settings = Settings()
	local function NewBoard(title)
		return BUI.ResetLinkBoard(ui, ui.Board(parent, width, { compact = true, title = title }), 'Reset all')
	end

	local boards = {}
	for index, id in ipairs(item.id == 'content' and CONTENT or { item.id }) do
		boards[index] = Boards[id](NewBoard, settings, BUI.FactoryOf(settings))
	end
	return boards
end
