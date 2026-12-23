local _, BUI = ...

local ipairs, pairs = ipairs, pairs

local Skin = BUI.Skinning
local Pixel = BUI.Pixel
local Painter = BUI.Painter
local IsSecret = BUI.Tools.IsSecretValue
local sharedMedia = LibStub('LibSharedMedia-3.0')

local SKIN_ID = 'tooltips'
local LIBRARY_FONT_OPTION = 'LIBRARY'
local TOOLTIP_NAMES = {
	'GameTooltip', 'ShoppingTooltip1', 'ShoppingTooltip2', 'ItemRefTooltip', 'ItemRefShoppingTooltip1', 'ItemRefShoppingTooltip2',
	'EmbeddedItemTooltip', 'FriendsTooltip', 'QuickKeybindTooltip', 'GameSmallHeaderTooltip', 'SettingsTooltip', 'LibDBIconTooltip',
}
local SCALED_TOOLTIPS = { 'GameTooltip', 'ShoppingTooltip1', 'ShoppingTooltip2', 'ItemRefTooltip', 'ItemRefShoppingTooltip1', 'ItemRefShoppingTooltip2' }
local FONT_SIZE_DELTA = { GameTooltipHeaderText = 1, GameTooltipText = 0, GameTooltipTextSmall = -1 }
local HEALTH_PLACES = {
	{ value = 'name', text = 'Next to the name' },
	{ value = 'bottom', text = 'Bottom line' },
	{ value = 'off', text = 'Off' },
}
local KINDS = {
	{ key = 'world', label = 'In the world', about = 'Players, creatures and objects like feasts you point at' },
	{ key = 'units', label = 'Unit frames', about = 'Player, target, party and raid frames' },
	{ key = 'actions', label = 'Action bars', about = 'Spells and items on your bars' },
	{ key = 'bags', label = 'Bags and bank', about = 'Items in your bags and bank' },
	{ key = 'cdm', label = 'Cooldown Manager', about = 'Icons and bars in the cooldown manager' },
}
local WHERE_CHOICES = {
	{ value = 'default', text = 'Game default' },
	{ value = 'cursor', text = 'At the cursor' },
	{ value = 'cursorLeft', text = 'Left of the cursor' },
	{ value = 'cursorRight', text = 'Right of the cursor' },
	{ value = 'beside', text = 'Next to it' },
}
local SHOW_CHOICES = {
	{ value = 'always', text = 'Show' },
	{ value = 'shift', text = 'Hold Shift' },
	{ value = 'never', text = 'Hide' },
}
local COMPARE_SIDES = { RIGHT = -1, TOPRIGHT = -1, LEFT = 1, TOPLEFT = 1 }
local COMPARE_GAP = 2
local CURSOR_ANCHORS = {
	cursor = { anchor = 'ANCHOR_CURSOR', side = 0 },
	cursorLeft = { anchor = 'ANCHOR_CURSOR_LEFT', side = -1 },
	cursorRight = { anchor = 'ANCHOR_CURSOR_RIGHT', side = 1 },
}
local ROLE_NAMES = { TANK = 'Tank', HEALER = 'Healer', DAMAGER = 'Damage' }
local REACTION_COLOURS = {
	hostile = { 0.95, 0.4, 0.42 },
	neutral = { 1, 0.84, 0.4 },
	friendly = { 0.42, 0.85, 0.58 },
	tapped = { 0.6, 0.6, 0.66 },
}
local LEVEL_COLOURS = {
	impossible = { 1, 0.4, 0.42 },
	verydifficult = { 1, 0.62, 0.35 },
	difficult = { 1, 0.86, 0.42 },
	standard = { 0.45, 0.85, 0.6 },
	trivial = { 0.6, 0.6, 0.66 },
}
local GUILD_COLOUR = { 0.72, 0.62, 1 }
local HORDE_COLOUR = { 0.95, 0.38, 0.38 }
local ALLIANCE_COLOUR = { 0.38, 0.62, 1 }
local AWAY_COLOUR = { 1, 0.62, 0.25 }
local CLASS_ICON_PLACES = {
	{ value = 'corner', text = 'In the corner' },
	{ value = 'name', text = 'Before the name' },
	{ value = 'off', text = 'Off' },
}
local CORNER_ICON_SIZE = 18
local CORNER_ICON_OUT = 10
local INLINE_ICON_SIZE = 14
local GUILD_LINE_SEARCH = 4
local MOUNT_AURA_SEARCH = 40
local PAGE_GROUPS = {
	{ title = 'General', items = {
		{ id = 'text', label = 'Font', icon = 'text' },
		{ id = 'panel', label = 'Colors', icon = 'palette' },
		{ id = 'position', label = 'Anchors', icon = 'location' },
	} },
	{ title = 'Content', items = {
		{ id = 'health', label = 'Health', icon = 'plus' },
		{ id = 'units', label = 'Unit info', icon = 'party' },
		{ id = 'lines', label = 'IDs', icon = 'textbar' },
	} },
}
local ID_LABELS = {
	[Enum.TooltipDataType.Item] = 'Item ID',
	[Enum.TooltipDataType.Toy] = 'Item ID',
	[Enum.TooltipDataType.Spell] = 'Spell ID',
	[Enum.TooltipDataType.Macro] = 'Spell ID',
	[Enum.TooltipDataType.UnitAura] = 'Spell ID',
	[Enum.TooltipDataType.Mount] = 'Mount ID',
	[Enum.TooltipDataType.Unit] = 'NPC ID',
	[Enum.TooltipDataType.Currency] = 'Currency ID',
	[Enum.TooltipDataType.Achievement] = 'Achievement ID',
	[Enum.TooltipDataType.Quest] = 'Quest ID',
	[Enum.TooltipDataType.BattlePet] = 'Pet ID',
}

local context = Skin.Define(SKIN_ID, {
	name = 'Tooltips',
	description = 'Game tooltips for items, spells, units and links: dark shell, thin border, window font, flat health bar.',
	icon = 'Interface/Icons/INV_Misc_Note_01',
	page = SKIN_ID,
})
context.info.rail = { groups = PAGE_GROUPS }
local Guard = context.Guard

local function WeakKeys()
	return setmetatable({}, { __mode = 'k' })
end

local Tooltip = { shells = WeakKeys(), dressed = WeakKeys(), hooked = WeakKeys(), faded = WeakKeys(), tints = WeakKeys(), scales = WeakKeys(), fonts = {} }
local Place = {}
local Unit = {}

local function Settings()
	return BUI.GetDB().skinning.tooltipSettings
end

function Tooltip.FillColor()
	local settings = Settings()
	local color = settings.backgroundColor or Skin.PALETTE.panel
	return color[1], color[2], color[3], settings.opacity / 100
end

function Tooltip.EdgeColor(frame)
	local settings = Settings()
	if not settings.border then return 0, 0, 0, 0 end
	local tint = Tooltip.tints[frame]
	if tint and tint.on then return tint[1], tint[2], tint[3], 1 end
	local color = settings.borderColor or Skin.PALETTE.edge
	return color[1], color[2], color[3], color[4] or 1
end

function Tooltip.NewShell(frame, edgeLayer)
	local shell = { edges = {} }
	shell.fill = frame:CreateTexture(nil, 'BACKGROUND', nil, -8)
	shell.fill:SetAllPoints()
	for index = 1, 4 do shell.edges[index] = frame:CreateTexture(nil, edgeLayer) end
	local top, bottom, left, right = shell.edges[1], shell.edges[2], shell.edges[3], shell.edges[4]
	top:SetPoint('TOPLEFT')
	top:SetPoint('TOPRIGHT')
	bottom:SetPoint('BOTTOMLEFT')
	bottom:SetPoint('BOTTOMRIGHT')
	left:SetPoint('TOPLEFT')
	left:SetPoint('BOTTOMLEFT')
	right:SetPoint('TOPRIGHT')
	right:SetPoint('BOTTOMRIGHT')
	Tooltip.shells[frame] = shell
	return shell
end

function Tooltip.PaintEdges(frame)
	local shell = Tooltip.shells[frame]
	if not shell then return end
	local red, green, blue, alpha = Tooltip.EdgeColor(frame)
	for _, line in ipairs(shell.edges) do line:SetColorTexture(red, green, blue, alpha) end
end

function Tooltip.PaintShell(frame, shell)
	local pixel = Pixel.PixelSizeFor(frame, 1)
	shell.fill:SetColorTexture(Tooltip.FillColor())
	for index, line in ipairs(shell.edges) do
		if index <= 2 then line:SetHeight(pixel) else line:SetWidth(pixel) end
	end
	Tooltip.PaintEdges(frame)
end

function Tooltip.ShowShell(frame, edgeLayer)
	local shell = Tooltip.shells[frame] or Tooltip.NewShell(frame, edgeLayer or 'BORDER')
	Tooltip.PaintShell(frame, shell)
	shell.fill:Show()
	for _, line in ipairs(shell.edges) do line:Show() end
end

function Tooltip.HideShell(frame)
	local shell = Tooltip.shells[frame]
	if not shell then return end
	shell.fill:Hide()
	for _, line in ipairs(shell.edges) do line:Hide() end
end

function Tooltip.SetTint(tooltip, red, green, blue)
	local tint = Tooltip.tints[tooltip]
	if not tint then
		if not red then return end
		tint = {}
		Tooltip.tints[tooltip] = tint
	end
	local on = red ~= nil
	if tint.on == on and tint[1] == red and tint[2] == green and tint[3] == blue then return end
	tint.on = on
	tint[1], tint[2], tint[3] = red, green, blue
	Tooltip.PaintEdges(tooltip)
end

function Tooltip.QualityColor(data)
	local item = data.hyperlink or data.id
	if IsSecret(item) or not item then return nil end
	local quality = C_Item.GetItemQualityByID(item)
	if IsSecret(quality) or not quality then return nil end
	local color = quality > 1 and ITEM_QUALITY_COLORS[quality]
	if not color then return nil end
	return color.r, color.g, color.b
end

function Tooltip.ClassColor(data)
	local guid = data.guid
	if IsSecret(guid) or not guid then return nil end
	local _, classFile = GetPlayerInfoByGUID(guid)
	if IsSecret(classFile) or not classFile then return nil end
	local color = C_ClassColor.GetClassColor(classFile)
	if not color then return nil end
	return color.r, color.g, color.b
end

function Tooltip.ContentColor(data)
	local settings = Settings()
	local kind = data.type
	if IsSecret(kind) or not kind then return nil end
	if kind == Enum.TooltipDataType.Item and settings.qualityBorder then return Tooltip.QualityColor(data) end
	if kind == Enum.TooltipDataType.Unit and settings.classBorder then return Tooltip.ClassColor(data) end
	return nil
end

function Tooltip.NpcID(data)
	local guid = data.guid
	if IsSecret(guid) or not guid then return nil end
	local kind, _, _, _, _, npcID = strsplit('-', guid)
	if kind ~= 'Creature' and kind ~= 'Vehicle' then return nil end
	return tonumber(npcID)
end

function Tooltip.MacroSpellID(data)
	local lines = data.lines
	if not lines or issecrettable(lines) then return nil end
	local first = lines[1]
	if not first or issecrettable(first) then return nil end
	return first.tooltipID
end

function Tooltip.IDLine(data)
	local kind = data.type
	if IsSecret(kind) or not kind then return nil end
	local label = ID_LABELS[kind]
	if not label then return nil end
	local id
	if kind == Enum.TooltipDataType.Unit then
		id = Tooltip.NpcID(data)
	elseif kind == Enum.TooltipDataType.Macro then
		id = Tooltip.MacroSpellID(data)
	else
		id = data.id
	end
	if IsSecret(id) or not id or type(id) ~= 'number' or id <= 0 then return nil end
	return label, id
end

function Tooltip.AddID(tooltip, data)
	if not Settings().showIDs then return end
	local label, id = Tooltip.IDLine(data)
	if not label then return end
	local labelRed, labelGreen, labelBlue = Painter.Color('skinLabel')
	local valueRed, valueGreen, valueBlue = Painter.Color('skinText')
	tooltip:AddDoubleLine(label, tostring(id), labelRed, labelGreen, labelBlue, valueRed, valueGreen, valueBlue)
end

function Tooltip.HealthText(data)
	local kind = data.type
	if IsSecret(kind) or kind ~= Enum.TooltipDataType.Unit then return nil end
	local guid = data.guid
	if IsSecret(guid) or not guid then return nil end
	local unit = UnitTokenFromGUID(guid)
	if IsSecret(unit) or not unit then return nil end
	local dead = UnitIsDeadOrGhost(unit)
	if not IsSecret(dead) and dead then return DEAD end
	local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
	if type(percent) ~= 'number' then return nil end
	return ('%.0f%%'):format(percent)
end

function Tooltip.AddHealth(tooltip, data)
	local place = Settings().healthText
	if place ~= 'name' and place ~= 'bottom' then return end
	local text = Tooltip.HealthText(data)
	if not text then return end
	local red, green, blue = Painter.Color('skinText')
	if place == 'bottom' then
		local labelRed, labelGreen, labelBlue = Painter.Color('skinLabel')
		tooltip:AddDoubleLine('Health', text, labelRed, labelGreen, labelBlue, red, green, blue)
		return
	end
	local name = tooltip:GetName()
	local right = name and _G[name .. 'TextRight1']
	if not right then return end
	right:SetText(text)
	right:SetTextColor(red, green, blue)
	right:Show()
end

function Unit.Token(data)
	local kind = data.type
	if IsSecret(kind) or kind ~= Enum.TooltipDataType.Unit then return nil end
	local guid = data.guid
	if IsSecret(guid) or not guid then return nil end
	local unit = UnitTokenFromGUID(guid)
	if IsSecret(unit) or not unit then return nil end
	return unit
end

function Unit.ColouredName(unit)
	local name = UnitName(unit)
	if IsSecret(name) or not name then return nil end
	local _, classFile = UnitClass(unit)
	if IsSecret(classFile) or not classFile then return name end
	local colour = C_ClassColor.GetClassColor(classFile)
	if not colour then return name end
	return colour:WrapTextInColorCode(name)
end

function Unit.AddLine(tooltip, label, text)
	local labelRed, labelGreen, labelBlue = Painter.Color('skinLabel')
	local valueRed, valueGreen, valueBlue = Painter.Color('skinText')
	tooltip:AddDoubleLine(label, text, labelRed, labelGreen, labelBlue, valueRed, valueGreen, valueBlue)
end

function Unit.AddTarget(tooltip, unit)
	local target = unit .. 'target'
	local exists = UnitExists(target)
	if IsSecret(exists) or not exists then return end
	local isYou = UnitIsUnit(target, 'player')
	if IsSecret(isYou) then return end
	if isYou then return Unit.AddLine(tooltip, 'Target', 'You') end
	local name = Unit.ColouredName(target)
	if name then Unit.AddLine(tooltip, 'Target', name) end
end

function Unit.GroupMembers()
	local members = { 'player' }
	if IsInRaid() then
		for index = 1, GetNumGroupMembers() do members[#members + 1] = 'raid' .. index end
		return members
	end
	for index = 1, GetNumSubgroupMembers() do members[#members + 1] = 'party' .. index end
	return members
end

function Unit.AddTargetedBy(tooltip, unit)
	if not IsInGroup() then return end
	local names = {}
	for _, member in ipairs(Unit.GroupMembers()) do
		local targeting = UnitIsUnit(member .. 'target', unit)
		if not IsSecret(targeting) and targeting then
			local name = Unit.ColouredName(member)
			if name then names[#names + 1] = name end
		end
	end
	if #names == 0 then return end
	Unit.AddLine(tooltip, ('Targeted by (%d)'):format(#names), table.concat(names, ', '))
end

function Unit.AddRole(tooltip, unit)
	if not IsInGroup() then return end
	local role = UnitGroupRolesAssigned(unit)
	if IsSecret(role) then return end
	local name = ROLE_NAMES[role]
	if name then Unit.AddLine(tooltip, 'Role', name) end
end

function Unit.MountOf(unit)
	for index = 1, MOUNT_AURA_SEARCH do
		local aura = C_UnitAuras.GetAuraDataByIndex(unit, index, 'HELPFUL')
		if not aura or issecrettable(aura) then return nil end
		local spellID = aura.spellId
		if IsSecret(spellID) then return nil end
		local mountID = C_MountJournal.GetMountFromSpell(spellID)
		if mountID then return mountID end
	end
	return nil
end

function Unit.AddMount(tooltip, unit)
	-- keys and raids lock auras out of combat too
	if InCombatLockdown() or BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked() then return end
	local mountID = Unit.MountOf(unit)
	if not mountID then return end
	local name, _, icon, _, _, _, _, _, _, _, isCollected = C_MountJournal.GetMountInfoByID(mountID)
	if not name then return end
	local text = ('|T%s:0|t %s'):format(icon, name)
	if not isCollected then
		local red, green, blue = Painter.Color('skinLabel')
		text = ('%s |cff%02x%02x%02x(not collected)|r'):format(text, math.floor(red * 255), math.floor(green * 255), math.floor(blue * 255))
	end
	Unit.AddLine(tooltip, 'Mount', text)
end

function Unit.AddMythicScore(tooltip, unit)
	local summary = C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
	if not summary or issecrettable(summary) then return end
	local score = summary.currentSeasonScore
	if IsSecret(score) or type(score) ~= 'number' or score <= 0 then return end
	local colour = C_ChallengeMode.GetDungeonScoreRarityColor(score)
	local text = colour and colour:WrapTextInColorCode(tostring(score)) or tostring(score)
	Unit.AddLine(tooltip, 'Mythic+ score', text)
end

function Unit.ShowGuildRank(tooltip, unit)
	local guildName, rankName = GetGuildInfo(unit)
	if IsSecret(guildName) or IsSecret(rankName) or not guildName or not rankName then return end
	local tooltipName = tooltip:GetName()
	if not tooltipName then return end
	for index = 2, GUILD_LINE_SEARCH do
		local left = _G[tooltipName .. 'TextLeft' .. index]
		local text = left and left:GetText()
		if not IsSecret(text) and text and text:find(guildName, 1, true) then
			local right = _G[tooltipName .. 'TextRight' .. index]
			if not right then return end
			right:SetText(rankName)
			right:SetTextColor(Painter.Color('skinLabel'))
			right:Show()
			return
		end
	end
end

function Unit.HideTitle(tooltip, unit)
	local tooltipName = tooltip:GetName()
	local line = tooltipName and _G[tooltipName .. 'TextLeft1']
	if not line then return end
	local text = line:GetText()
	local titled = UnitPVPName(unit)
	local plain = UnitName(unit)
	if IsSecret(text) or IsSecret(titled) or IsSecret(plain) then return end
	if not text or not titled or not plain or titled == plain then return end
	local start = text:find(titled, 1, true)
	if not start then return end
	line:SetText(text:sub(1, start - 1) .. plain .. text:sub(start + #titled))
end

function Unit.ColourName(tooltip, unit)
	local _, classFile = UnitClass(unit)
	if IsSecret(classFile) or not classFile then return end
	local colour = C_ClassColor.GetClassColor(classFile)
	local tooltipName = tooltip:GetName()
	local line = colour and tooltipName and _G[tooltipName .. 'TextLeft1']
	if not line then return end
	line:SetTextColor(colour.r, colour.g, colour.b)
end

function Unit.LevelPattern()
	local levelFormat = TOOLTIP_UNIT_LEVEL
	if type(levelFormat) ~= 'string' or not levelFormat:find('%s', 1, true) then return nil end
	local escaped = levelFormat:gsub('[%^%$%(%)%.%[%]%*%+%-%?]', '%%%0')
	local pattern = escaped:gsub('%%s', '()([%%d%%?]+)()', 1)
	return pattern
end
Unit.levelPattern = Unit.LevelPattern()

function Unit.ReactionColour(unit)
	local tapped = UnitIsTapDenied(unit)
	if IsSecret(tapped) then return nil end
	if tapped then return REACTION_COLOURS.tapped end
	local reaction = UnitReaction(unit, 'player')
	if IsSecret(reaction) or type(reaction) ~= 'number' then return nil end
	if reaction <= 3 then return REACTION_COLOURS.hostile end
	if reaction == 4 then return REACTION_COLOURS.neutral end
	return REACTION_COLOURS.friendly
end

function Unit.LevelColour(unit)
	local level = UnitEffectiveLevel(unit)
	if IsSecret(level) or type(level) ~= 'number' then return nil end
	if level <= 0 then return LEVEL_COLOURS.impossible end
	local gameColour = GetCreatureDifficultyColor(level)
	for bucket, colour in pairs(QuestDifficultyColors) do
		if colour == gameColour then return LEVEL_COLOURS[bucket] end
	end
	return nil
end

function Unit.ColourLevel(line, text, unit)
	local pattern = Unit.levelPattern
	if not pattern then return false end
	local numberStart, level, numberEnd = text:match(pattern)
	if not numberStart then return false end
	local colour = Unit.LevelColour(unit)
	if not colour then return true end
	local code = ('|cff%02x%02x%02x'):format(math.floor(colour[1] * 255), math.floor(colour[2] * 255), math.floor(colour[3] * 255))
	line:SetText(text:sub(1, numberStart - 1) .. code .. level .. '|r' .. text:sub(numberEnd))
	return true
end

function Unit.PlayerParts(unit)
	local guildName = GetGuildInfo(unit)
	if IsSecret(guildName) then guildName = nil end
	local className, classFile = UnitClass(unit)
	if IsSecret(className) or IsSecret(classFile) or not classFile then return guildName end
	return guildName, className, C_ClassColor.GetClassColor(classFile)
end

function Unit.ColourLine(line, text, unit, guildName, className, classColour)
	if guildName and text:find(guildName, 1, true) then
		line:SetTextColor(GUILD_COLOUR[1], GUILD_COLOUR[2], GUILD_COLOUR[3])
		return
	end
	if Unit.ColourLevel(line, text, unit) then return end
	if className and classColour and text:find(className, 1, true) then
		line:SetTextColor(classColour.r, classColour.g, classColour.b)
	end
end

function Unit.ColourLines(tooltip, unit, isPlayer)
	local tooltipName = tooltip:GetName()
	if not tooltipName then return end
	local guildName, className, classColour
	if isPlayer then
		guildName, className, classColour = Unit.PlayerParts(unit)
	else
		local colour = Unit.ReactionColour(unit)
		local nameLine = _G[tooltipName .. 'TextLeft1']
		if colour and nameLine then nameLine:SetTextColor(colour[1], colour[2], colour[3]) end
	end
	for index = 2, tooltip:NumLines() do
		local line = _G[tooltipName .. 'TextLeft' .. index]
		local text = line and line:GetText()
		if text and not IsSecret(text) then Unit.ColourLine(line, text, unit, guildName, className, classColour) end
	end
end

function Unit.ColourCode(colour)
	return ('|cff%02x%02x%02x'):format(math.floor(colour[1] * 255), math.floor(colour[2] * 255), math.floor(colour[3] * 255))
end

function Unit.NameLine(tooltip)
	local tooltipName = tooltip:GetName()
	local line = tooltipName and _G[tooltipName .. 'TextLeft1']
	if not line then return nil, nil end
	local text = line:GetText()
	if IsSecret(text) or not text then return nil, nil end
	return line, text
end

function Unit.ClassAtlas(unit)
	local _, classFile = UnitClass(unit)
	if IsSecret(classFile) or not classFile then return nil end
	if GetClassAtlas then return GetClassAtlas(classFile) end
	return 'classicon-' .. classFile:lower()
end

Unit.corners = WeakKeys()

function Unit.Corner(tooltip)
	local corner = Unit.corners[tooltip]
	if corner then return corner end
	corner = {}
	corner.edge = tooltip:CreateTexture(nil, 'OVERLAY', nil, 6)
	corner.edge:SetColorTexture(0, 0, 0, 1)
	corner.icon = tooltip:CreateTexture(nil, 'OVERLAY', nil, 7)
	corner.icon:SetSize(CORNER_ICON_SIZE, CORNER_ICON_SIZE)
	corner.icon:SetPoint('TOPLEFT', tooltip, 'TOPLEFT', -CORNER_ICON_OUT, CORNER_ICON_OUT)
	Unit.corners[tooltip] = corner
	return corner
end

function Unit.HideCorner(tooltip)
	local corner = Unit.corners[tooltip]
	if not corner then return end
	corner.icon:Hide()
	corner.edge:Hide()
end

function Unit.ShowCorner(tooltip, atlas)
	local corner = Unit.Corner(tooltip)
	local pixel = Pixel.PixelSizeFor(tooltip, 1)
	corner.edge:ClearAllPoints()
	corner.edge:SetPoint('TOPLEFT', corner.icon, 'TOPLEFT', -pixel, pixel)
	corner.edge:SetPoint('BOTTOMRIGHT', corner.icon, 'BOTTOMRIGHT', pixel, -pixel)
	corner.icon:SetAtlas(atlas)
	corner.icon:Show()
	corner.edge:Show()
end

function Unit.AddClassIcon(tooltip, unit, place)
	if place ~= 'corner' and place ~= 'name' then return end
	local atlas = Unit.ClassAtlas(unit)
	if not atlas then return end
	if place == 'corner' then return Unit.ShowCorner(tooltip, atlas) end
	local line, text = Unit.NameLine(tooltip)
	if line then line:SetText(CreateAtlasMarkup(atlas, INLINE_ICON_SIZE, INLINE_ICON_SIZE) .. ' ' .. text) end
end

function Unit.SpecIcon(classID, text)
	for index = 1, GetNumSpecializationsForClassID(classID) do
		local _, name, _, icon = GetSpecializationInfoForClassID(classID, index)
		if name and text:sub(1, #name) == name then return icon end
	end
	return nil
end

function Unit.AddSpecIcon(tooltip, unit)
	local tooltipName = tooltip:GetName()
	local className, _, classID = UnitClass(unit)
	if not tooltipName or IsSecret(className) or IsSecret(classID) or not className or not classID then return end
	for index = 2, tooltip:NumLines() do
		local line = _G[tooltipName .. 'TextLeft' .. index]
		local text = line and line:GetText()
		if text and not IsSecret(text) and text:find(className, 1, true) then
			local icon = Unit.SpecIcon(classID, text)
			if icon then
				line:SetText(('|T%s:%d:%d|t %s'):format(icon, INLINE_ICON_SIZE, INLINE_ICON_SIZE, text))
				return
			end
		end
	end
end

function Unit.ColourFaction(tooltip)
	local tooltipName = tooltip:GetName()
	if not tooltipName then return end
	for index = 2, tooltip:NumLines() do
		local line = _G[tooltipName .. 'TextLeft' .. index]
		local text = line and line:GetText()
		if text and not IsSecret(text) then
			local colour = (text == FACTION_HORDE and HORDE_COLOUR) or (text == FACTION_ALLIANCE and ALLIANCE_COLOUR)
			if colour then line:SetTextColor(colour[1], colour[2], colour[3]) end
		end
	end
end

function Unit.AddAwayTag(tooltip, unit)
	local away = UnitIsAFK(unit)
	local busy = UnitIsDND(unit)
	local tag
	if not IsSecret(away) and away then
		tag = CHAT_FLAG_AFK
	elseif not IsSecret(busy) and busy then
		tag = CHAT_FLAG_DND
	end
	if not tag then return end
	local line, text = Unit.NameLine(tooltip)
	if line then line:SetText(('%s %s%s|r'):format(text, Unit.ColourCode(AWAY_COLOUR), tag)) end
end

function Unit.Decorate(tooltip, data)
	if tooltip ~= _G.GameTooltip then return end
	Unit.HideCorner(tooltip)
	local unit = Unit.Token(data)
	if not unit then return end
	local settings = Settings()
	local isPlayer = UnitIsPlayer(unit)
	if IsSecret(isPlayer) then return end
	if isPlayer and not settings.showTitles then Unit.HideTitle(tooltip, unit) end
	if isPlayer then Unit.AddClassIcon(tooltip, unit, settings.classIcon) end
	if isPlayer and settings.classNames then Unit.ColourName(tooltip, unit) end
	if settings.lineColors then Unit.ColourLines(tooltip, unit, isPlayer) end
	if isPlayer and settings.specIcon then Unit.AddSpecIcon(tooltip, unit) end
	if settings.factionColors then Unit.ColourFaction(tooltip) end
	if isPlayer and settings.awayTags then Unit.AddAwayTag(tooltip, unit) end
	if isPlayer and settings.showGuildRank then Unit.ShowGuildRank(tooltip, unit) end
	if settings.showRole then Unit.AddRole(tooltip, unit) end
	if settings.showTarget then Unit.AddTarget(tooltip, unit) end
	if settings.showTargetedBy then Unit.AddTargetedBy(tooltip, unit) end
	if isPlayer and settings.showMount then Unit.AddMount(tooltip, unit) end
	if isPlayer and settings.showMythicScore then Unit.AddMythicScore(tooltip, unit) end
end

function Tooltip.OnData(tooltip, data)
	if tooltip:IsForbidden() or not Tooltip.dressed[tooltip] then return end
	if not data or issecrettable(data) then return end
	Tooltip.SetTint(tooltip, Tooltip.ContentColor(data))
	Tooltip.AddHealth(tooltip, data)
	Unit.Decorate(tooltip, data)
	Tooltip.AddID(tooltip, data)
	Place.Apply(tooltip)
end

function Place.Kind(owner)
	if not owner or owner:IsForbidden() then return nil end
	if owner == UIParent or owner == WorldFrame then return 'world' end
	if owner.GetBagID or owner.GetBankTabID then return 'bags' end
	if owner.GetCooldownID then return 'cdm' end
	if owner.unit or owner:GetAttribute('unit') then return 'units' end
	if owner.action or owner:GetAttribute('action') then return 'actions' end
	return nil
end

function Place.Where(kind)
	local entry = Settings().placement[kind]
	if InCombatLockdown() then return entry.combatWhere end
	return entry.where
end

function Place.Show(kind)
	local entry = Settings().placement[kind]
	if InCombatLockdown() then return entry.combatShow end
	return entry.show
end

function Place.Mute(tooltip)
	Place.muted = true
	tooltip:SetAlpha(0)
end

function Place.Unmute(tooltip)
	if not Place.muted then return end
	Place.muted = nil
	tooltip:SetAlpha(1)
end

function Place.Hidden(tooltip)
	if tooltip ~= _G.GameTooltip or tooltip:IsForbidden() then return false end
	local kind = Place.Kind(tooltip:GetOwner())
	if not kind then return false end
	local show = Place.Show(kind)
	if show == 'always' then return false end
	if show == 'shift' and IsShiftKeyDown() then return false end
	return true
end

function Place.PreCall(tooltip)
	if not context.Enabled() or not Place.Hidden(tooltip) then return end
	Place.Mute(tooltip)
	return true
end

function Place.Beside(tooltip, owner)
	local settings = Settings()
	tooltip:ClearAllPoints()
	tooltip:SetPoint('BOTTOMLEFT', owner, 'TOPRIGHT', settings.cursorOffsetX, settings.cursorOffsetY)
end

function Place.Apply(tooltip)
	if tooltip ~= _G.GameTooltip then return end
	Place.Unmute(tooltip)
	local owner = tooltip:GetOwner()
	local kind = Place.Kind(owner)
	if not kind then return end
	local where = Place.Where(kind)
	if where == 'default' or tooltip:IsAnchoringRestricted() then return end
	if CURSOR_ANCHORS[where] then return end
	if where == 'beside' and kind ~= 'world' then return Place.Beside(tooltip, owner) end
end

function Place.ToCursor(tooltip, owner)
	if tooltip ~= _G.GameTooltip or tooltip:IsForbidden() or tooltip:IsAnchoringRestricted() then return end
	local kind = Place.Kind(owner)
	if not kind then return end
	local cursor = CURSOR_ANCHORS[Place.Where(kind)]
	if not cursor then return end
	local settings = Settings()
	tooltip:SetOwner(owner, cursor.anchor, cursor.side * settings.cursorOffsetX, settings.cursorOffsetY)
end

function Place.OnDefaultAnchor(tooltip, parent)
	if not tooltip.GetAnchorType or tooltip:GetAnchorType() ~= 'ANCHOR_NONE' then return end
	Place.ToCursor(tooltip, parent)
end

function Place.CarryOldCursorSetting()
	local settings = Settings()
	if settings.atCursor == true then settings.placement.world.where = 'cursor' end
	settings.atCursor = nil
	if settings.cursorGap ~= nil then settings.cursorOffsetX = settings.cursorGap end
	settings.cursorGap = nil
end

function Tooltip.OnOwner(tooltip)
	Place.Unmute(tooltip)
	Unit.HideCorner(tooltip)
end

function Tooltip.OnHide(tooltip)
	Place.Unmute(tooltip)
	Tooltip.SetTint(tooltip, nil)
	Unit.HideCorner(tooltip)
end
Tooltip.OnHideGuarded = Guard(Tooltip.OnHide)

function Tooltip.DressHeader(header)
	if not header then return end
	for _, region in ipairs({ header:GetRegions() }) do
		if region:IsObjectType('Texture') then
			Tooltip.faded[region] = true
			region:SetAlpha(0)
		end
	end
	Tooltip.ShowShell(header)
end

function Tooltip.Dress(tooltip)
	local nineSlice = tooltip.NineSlice
	if nineSlice then nineSlice:SetAlpha(0) end
	if Tooltip.dressed[tooltip] then return end
	Tooltip.dressed[tooltip] = true
	Tooltip.ShowShell(tooltip)
	Tooltip.DressHeader(tooltip.CompareHeader)
	if Tooltip.hooked[tooltip] then return end
	Tooltip.hooked[tooltip] = true
	tooltip:HookScript('OnHide', Tooltip.OnHideGuarded)
end

function Tooltip.Undress(tooltip)
	local nineSlice = tooltip.NineSlice
	if nineSlice then nineSlice:SetAlpha(1) end
	Tooltip.HideShell(tooltip)
	if tooltip.CompareHeader then Tooltip.HideShell(tooltip.CompareHeader) end
end

function Tooltip.SpaceOne(compare)
	local gap = Pixel.PixelSizeFor(compare, COMPARE_GAP)
	for index = 1, compare:GetNumPoints() do
		local point, relativeTo, relativePoint, x, y = compare:GetPoint(index)
		local side = COMPARE_SIDES[point]
		if side and relativePoint ~= point and not IsSecret(x) and not IsSecret(y) then
			compare:SetPoint(point, relativeTo, relativePoint, x + side * gap, y)
		end
	end
end

function Tooltip.SpaceCompare(manager)
	local tooltip = manager.tooltip
	local shopping = tooltip and tooltip.shoppingTooltips
	if not shopping then return end
	for _, compare in ipairs(shopping) do
		if compare:IsShown() and not compare:IsForbidden() and not compare:IsAnchoringRestricted() then Tooltip.SpaceOne(compare) end
	end
end

function Tooltip.OnStyle(tooltip, _, embedded)
	if tooltip:IsForbidden() or embedded or tooltip.IsEmbedded then return end
	Tooltip.Dress(tooltip)
end

function Tooltip.HideBar()
	_G.GameTooltipStatusBar:SetAlpha(0)
end

function Tooltip.ShowBar()
	_G.GameTooltipStatusBar:SetAlpha(1)
end

function Tooltip.FontPath()
	local name = Settings().font
	if name == BUI.C.GLOBAL_OPTION then return BUI.GetGlobalFont() or BUI.WindowFont() end
	if name == LIBRARY_FONT_OPTION then return BUI.WindowFont() end
	return sharedMedia:Fetch('font', name, true) or BUI.WindowFont()
end

function Tooltip.DressFonts()
	local settings = Settings()
	local path = Tooltip.FontPath()
	-- small plain text goes blurry with slug
	local Write = settings.fontOutline and Pixel.SetFont or Pixel.SetPlainFont
	for name, delta in pairs(FONT_SIZE_DELTA) do
		local font = _G[name]
		if not Tooltip.fonts[name] then
			local file, size, oldFlags = font:GetFont()
			Tooltip.fonts[name] = { file = file, size = size, flags = oldFlags, shadow = { font:GetShadowColor() } }
		end
		font:SetShadowColor(0, 0, 0, 0)
		Write(font, path, settings.fontSize + delta, settings.fontOutline and 'OUTLINE' or '')
	end
end

function Tooltip.RestoreFonts()
	for name, saved in pairs(Tooltip.fonts) do
		local font = _G[name]
		local shadow = saved.shadow
		Pixel.SetPlainFont(font, saved.file, saved.size, saved.flags)
		font:SetShadowColor(shadow[1], shadow[2], shadow[3], shadow[4])
	end
end

function Tooltip.ApplyScale()
	local scale = Settings().scale / 100
	for _, name in ipairs(SCALED_TOOLTIPS) do
		local tooltip = _G[name]
		if tooltip and not tooltip:IsForbidden() then
			if not Tooltip.scales[tooltip] then Tooltip.scales[tooltip] = tooltip:GetScale() end
			tooltip:SetScale(scale)
		end
	end
end

function Tooltip.RestoreScale()
	for tooltip, scale in pairs(Tooltip.scales) do tooltip:SetScale(scale) end
	wipe(Tooltip.scales)
end

-- buffs outside the default frames have their own locked tooltip, the game only takes a backdrop for it
function Tooltip.DressAuras()
	_G.AuraContainerInbound.SetTooltipBackdrop({
		backdropInfo = {
			bgFile = BUI.C.FALLBACK_TEXTURE,
			edgeFile = BUI.C.FALLBACK_TEXTURE,
			edgeSize = Pixel.PixelSizeFor(UIParent, 1),
		},
		centerColor = CreateColor(Tooltip.FillColor()),
		borderColor = CreateColor(Tooltip.EdgeColor()),
	})
end

function Tooltip.Enable()
	Place.CarryOldCursorSetting()
	for _, name in ipairs(TOOLTIP_NAMES) do
		local tooltip = _G[name]
		if tooltip and not tooltip:IsForbidden() then Tooltip.Dress(tooltip) end
	end
	Tooltip.HideBar()
	Tooltip.ApplyScale()
	Tooltip.DressFonts()
	Tooltip.DressAuras()
end

function Tooltip.Disable()
	for tooltip in pairs(Tooltip.dressed) do Tooltip.Undress(tooltip) end
	for region in pairs(Tooltip.faded) do region:SetAlpha(1) end
	wipe(Tooltip.dressed)
	wipe(Tooltip.faded)
	wipe(Tooltip.tints)
	Tooltip.ShowBar()
	Tooltip.RestoreScale()
	Tooltip.RestoreFonts()
	_G.AuraContainerInbound.ResetTooltipStyle()
end

function Tooltip.Repaint()
	if not context.Enabled() then return end
	Tooltip.ApplyScale()
	for frame, shell in pairs(Tooltip.shells) do Tooltip.PaintShell(frame, shell) end
	Tooltip.DressFonts()
	Tooltip.DressAuras()
end

function Tooltip.OnToggle(enabled)
	if enabled then Tooltip.Enable() end
end

context.Hook('SharedTooltip_SetBackdropStyle', Tooltip.OnStyle)
context.Hook(_G.GameTooltip, 'SetOwner', Tooltip.OnOwner)
context.Hook('GameTooltip_SetDefaultAnchor', Place.OnDefaultAnchor)
if _G.GameTooltip.SetObjectTooltipPosition then
	context.Hook(_G.GameTooltip, 'SetObjectTooltipPosition', function(tooltip) Place.ToCursor(tooltip, tooltip:GetOwner()) end)
end
context.Hook(TooltipComparisonManager, 'AnchorShoppingTooltips', Tooltip.SpaceCompare)
context.Hook('ContainerFrameItemButton_CalculateItemTooltipAnchors', function(button, tooltip) Place.ToCursor(tooltip, button) end)
context.OnDisable(Tooltip.Disable)
Skin.OnToggle(SKIN_ID, Tooltip.OnToggle)
TooltipDataProcessor.AddTooltipPreCall(TooltipDataProcessor.AllTypes, Place.PreCall)
TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, Guard(Tooltip.OnData))
Painter.OnRepaint('Tooltips', Tooltip.Repaint)
Pixel.OnScaleChange('Tooltips', Tooltip.Repaint)

function context.info.buildBoards(ui, parent, width, item)
	local settings = Settings()
	local factory = BUI.FactoryOf(settings)

	local function Store(key)
		return function(value) settings[key] = value end
	end
	local function Read(key)
		return function() return settings[key] end
	end
	local function Shipped(key)
		if factory then return function() return factory[key] end end
	end
	local function BackgroundColor()
		local red, green, blue = Tooltip.FillColor()
		return red, green, blue, 1
	end
	local function BorderColor()
		local color = settings.borderColor or Skin.PALETTE.edge
		return color[1], color[2], color[3], color[4] or 1
	end
	local function ShippedBackground()
		local color = Skin.PALETTE.panel
		return color[1], color[2], color[3], 1
	end
	local function ShippedBorder()
		local color = Skin.PALETTE.edge
		return color[1], color[2], color[3], color[4] or 1
	end

	local function NewBoard(title)
		return BUI.ResetLinkBoard(ui, ui.Board(parent, width, { stacked = true, compact = true, title = title }), 'Reset all')
	end

	local build = {}

	function build.text()
		local fontItems = BUI.BuildFontDropdownItems(BUI.C.GLOBAL_OPTION)
		table.insert(fontItems, 1, { value = LIBRARY_FONT_OPTION, text = 'Window font' })
		local text = NewBoard('Font')
		text:AddTools('Font', 'Typeface, size and outline', {
			{ icon = 'text', tooltip = 'Font, size and outline', title = 'Font', options = {
				{ label = 'Font', entries = fontItems, get = Read('font'), set = Store('font'), default = Shipped('font') },
				{ label = 'Size', min = 9, max = 18, step = 1, get = Read('fontSize'), set = Store('fontSize'), default = Shipped('fontSize') },
				{ label = 'Outlined text', get = Read('fontOutline'), set = Store('fontOutline'), default = Shipped('fontOutline') },
			} },
		}, Guard(Tooltip.DressFonts))
		text:AddTools('Scale', 'Size of the whole tooltip, in percent', {
			{ slot = 'box', compact = true, min = 50, max = 200, step = 5, get = Read('scale'), set = Store('scale'), default = Shipped('scale') },
		}, Guard(Tooltip.Repaint))
		return { text }
	end

	function build.panel()
		local panel = NewBoard('Colors')
		local function BorderOff()
			return not settings.border
		end
		panel:AddTools('Background color', 'The box behind the text', {
			{ kind = 'colorbox', get = BackgroundColor, set = function(red, green, blue)
				settings.backgroundColor = { red, green, blue }
			end, default = ShippedBackground },
		}, Guard(Tooltip.Repaint))
		panel:AddTools('Background opacity', 'Lower shows more of the game through it', {
			{ slot = 'box', compact = true, min = 0, max = 100, step = 1, get = Read('opacity'), set = Store('opacity'), default = Shipped('opacity') },
		}, Guard(Tooltip.Repaint))
		panel:AddTools('Border', 'A thin line around the tooltip', {
			{ get = Read('border'), set = Store('border'), default = Shipped('border') },
		}, Guard(Tooltip.Repaint))
		panel:AddTools('Color', 'The color of that line', {
			nested = true,
			disabled = BorderOff,
			{ kind = 'colorbox', opacity = true, get = BorderColor, set = function(red, green, blue, alpha)
				settings.borderColor = { red, green, blue, alpha }
			end, default = ShippedBorder },
		}, Guard(Tooltip.Repaint))
		panel:AddTools('Item quality', 'Items use their quality color', {
			nested = true,
			disabled = BorderOff,
			{ get = Read('qualityBorder'), set = Store('qualityBorder'), default = Shipped('qualityBorder') },
		})
		panel:AddTools('Class color', 'Players use their class color', {
			nested = true,
			disabled = BorderOff,
			{ get = Read('classBorder'), set = Store('classBorder'), default = Shipped('classBorder') },
		})
		return { panel }
	end

	function build.health()
		local health = NewBoard('Health')
		health:AddTools('Health text', 'Where the percent shows', {
			{ entries = HEALTH_PLACES, get = Read('healthText'), set = Store('healthText'), default = Shipped('healthText') },
		})
		return { health }
	end

	function build.units()
		local units = NewBoard('Unit info')
		local spare
		-- two to a row
		local function Half()
			local half = spare
			spare = nil
			if not half then half, spare = units:AddHalves() end
			return half
		end
		local function Switch(label, about, key)
			units:AddTools(label, about, { half = Half(), { get = Read(key), set = Store(key), default = Shipped(key) } })
		end
		units:AddTools('Class icon', "An icon for the player's class", {
			{ entries = CLASS_ICON_PLACES, get = Read('classIcon'), set = Store('classIcon'), default = Shipped('classIcon') },
		})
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
		return { units }
	end

	function build.lines()
		local lines = NewBoard('IDs')
		lines:AddTools('Show IDs', 'The item, spell, NPC, quest, currency, mount or achievement ID', { { get = Read('showIDs'), set = Store('showIDs'), default = Shipped('showIDs') } })
		return { lines }
	end

	local function PlaceRead(kind, key)
		return function() return settings.placement[kind][key] end
	end
	local function PlaceStore(kind, key)
		return function(value) settings.placement[kind][key] = value end
	end
	local function PlaceShipped(kind, key)
		if factory then return function() return factory.placement[kind][key] end end
	end
	local function WhereChoices(kind)
		local choices = {}
		for _, choice in ipairs(WHERE_CHOICES) do
			if kind ~= 'world' or choice.value ~= 'beside' then choices[#choices + 1] = choice end
		end
		return choices
	end
	local function StateRow(board, kind, label, about, showKey, whereKey)
		board:AddTools(label, about, {
			{ entries = SHOW_CHOICES, get = PlaceRead(kind, showKey), set = PlaceStore(kind, showKey), default = PlaceShipped(kind, showKey) },
			{ entries = WhereChoices(kind), get = PlaceRead(kind, whereKey), set = PlaceStore(kind, whereKey), default = PlaceShipped(kind, whereKey) },
		})
	end

	function build.position()
		local place = NewBoard('Anchors')
		place:AddTools('Offset', 'How far from the cursor, for Left or Right of the cursor and Next to it', {
			{ tooltip = 'Offset', title = 'Offset', options = {
				{ label = 'Horizontal', min = -100, max = 100, step = 1, get = Read('cursorOffsetX'), set = Store('cursorOffsetX'), default = Shipped('cursorOffsetX') },
				{ label = 'Vertical', min = -100, max = 100, step = 1, get = Read('cursorOffsetY'), set = Store('cursorOffsetY'), default = Shipped('cursorOffsetY') },
			} },
		})
		for _, kind in ipairs(KINDS) do
			StateRow(place, kind.key, kind.label .. ', out of combat', kind.about, 'show', 'where')
			StateRow(place, kind.key, kind.label .. ', in combat', kind.about, 'combatShow', 'combatWhere')
		end
		return { place }
	end

	return build[item.id]()
end
