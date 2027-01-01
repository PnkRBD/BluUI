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
-- in seconds, reach 1 is how far the game lets you inspect
local INSPECT = { delay = 0.3, retry = 2, keep = 120, reach = 1 }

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
	item = 'Item ID',
	spell = 'Spell ID',
	npc = 'NPC ID',
	quest = 'Quest ID',
	achievement = 'Achievement ID',
	currency = 'Currency ID',
	mount = 'Mount ID',
	pet = 'Pet ID',
}
local ID_KINDS = {
	[DataType.Item] = 'item',
	[DataType.Toy] = 'item',
	[DataType.Spell] = 'spell',
	[DataType.Macro] = 'spell',
	[DataType.UnitAura] = 'spell',
	[DataType.Mount] = 'mount',
	[DataType.Unit] = 'npc',
	[DataType.Currency] = 'currency',
	[DataType.Achievement] = 'achievement',
	[DataType.Quest] = 'quest',
	[DataType.BattlePet] = 'pet',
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
local AWAY_COLOR = { 1, 0.62, 0.25 }
-- the Warband icon behind the score label, it sits half on the text
local SCORE_ICON = '%s*|TInterface\\AddOns\\RaiderIO\\icons\\icons:[^|]*|t$'

local context = Skin.Define(SKIN_ID, {
	name = 'Tooltips',
	description = 'Game tooltips for items, spells, units and links: dark shell, thin border, window font, flat health bar.',
	icon = 'Interface/Icons/INV_Misc_Note_01',
	page = SKIN_ID,
})
local Enabled, Guard = context.Enabled, context.Guard

-- everything we know about a tooltip stays in here, a field on the tooltip itself taints it
local function WeakKeys()
	return setmetatable({}, { __mode = 'k' })
end
local shells, dressed, hooked, faded, tints, scales, corners = WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys(), WeakKeys()
local queueEntries = WeakKeys()
local fonts, mountSources = {}, {}
local isMuted, isCentered = false, false

local Tooltip, Unit, Place = {}, {}, {}
-- the options page paints its samples with these
BUI.TooltipSkin = Tooltip
Tooltip.WINDOW_FONT, Tooltip.ROLE_NAMES, Tooltip.ID_LABELS = WINDOW_FONT, ROLE_NAMES, ID_LABELS
Tooltip.CORNER_ICON, Tooltip.INLINE_ICON_SIZE = CORNER_ICON, INLINE_ICON_SIZE
Tooltip.COLORS = { reaction = REACTION_COLORS, level = LEVEL_COLORS, faction = FACTION_COLORS, away = AWAY_COLOR }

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

-- the game can lock a tooltip later on, after that even asking for its scale is an error
local function ShellOf(frame)
	return not frame:IsForbidden() and shells[frame] or nil
end

local function PaintEdges(frame)
	local shell = ShellOf(frame)
	if not shell then return end
	local red, green, blue, alpha = Tooltip.EdgeColor(frame)
	for _, edge in ipairs(shell.edges) do edge:SetColorTexture(red, green, blue, alpha) end
end

local function PaintShell(frame)
	local shell = ShellOf(frame)
	if not shell then return end
	local pixel = Pixel.PixelSizeFor(frame, 1)
	local top, bottom, left, right = unpack(shell.edges)
	top:SetHeight(pixel)
	bottom:SetHeight(pixel)
	left:SetWidth(pixel)
	right:SetWidth(pixel)
	shell.fill:SetColorTexture(Tooltip.FillColor())
	PaintEdges(frame)
end

local function SetShellShown(frame, isShown)
	local shell = ShellOf(frame)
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

local function ColorCode(red, green, blue)
	return ('|cff%02x%02x%02x'):format(math.floor(red * 255), math.floor(green * 255), math.floor(blue * 255))
end

function Tooltip.PairText(label, text)
	return ('%s%s:|r %s'):format(ColorCode(Painter.Color('skinLabel')), label, text)
end

-- one line, the game leaves a huge gap between left and right text
local function AddPair(tooltip, label, text)
	local red, green, blue = Painter.Color('skinText')
	tooltip:AddLine(Tooltip.PairText(label, text), red, green, blue)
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
	local settings = Settings()
	if not settings.showIDs or IsSecret(data.type) or not data.type then return end
	local kind = ID_KINDS[data.type]
	if not kind or not settings.ids[kind] then return end

	local id = data.id
	if data.type == DataType.Unit then
		id = NpcID(data)
	elseif data.type == DataType.Macro then
		id = MacroSpellID(data)
	end
	if IsSecret(id) or type(id) ~= 'number' or id <= 0 then return end
	AddPair(tooltip, ID_LABELS[kind], tostring(id))
end

function Tooltip.AddMaxStack(tooltip, data)
	if not Settings().showMaxStack or IsSecret(data.type) or data.type ~= DataType.Item then return end
	if IsSecret(data.id) or not data.id then return end
	local most = C_Item.GetItemMaxStackSizeByID(data.id)
	-- nobody needs a 1 on their sword
	if most and most > 1 then AddPair(tooltip, 'Max stack', tostring(most)) end
end

function Unit.FromGUID(guid)
	local unit = UnitTokenFromGUID(guid)
	if IsSecret(unit) then return nil end
	return unit
end

function Unit.Token(data)
	if IsSecret(data.type) or data.type ~= DataType.Unit then return nil end
	if IsSecret(data.guid) or not data.guid then return nil end
	return Unit.FromGUID(data.guid)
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
	-- dungeons and raids keep it a secret, no point asking 20 people
	if not IsInGroup() or C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Map) then return end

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

-- the game keeps it as one text, like 'Vendor: Somebody|nZone: Somewhere' with colors in it
function Tooltip.MountSource(mountID)
	if mountSources[mountID] then return mountSources[mountID] end
	local _, _, source = C_MountJournal.GetMountInfoExtraByID(mountID)
	local lines = {}
	for line in (source or ''):gsub('|n', '\n'):gmatch('[^\r\n]+') do
		local plain = strtrim((line:gsub('|cn[^:]*:', ''):gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')))
		local label, text = plain:match('^(.-):%s*(.+)$')
		if plain ~= '' then table.insert(lines, { label = label or 'From', text = text or plain }) end
	end
	mountSources[mountID] = lines
	return lines
end

function Unit.AddMount(unit)
	-- keys and raids lock auras out of combat too
	if InCombatLockdown() or BUI.Tools.ShouldAurasBeSecret() or BUI.Tools.AuraQueriesBlocked() then return end
	local mountID = Unit.MountID(unit)
	if not mountID then return end
	local name, _, _, _, _, _, _, _, _, _, isCollected = C_MountJournal.GetMountInfoByID(mountID)
	if not name then return end

	-- red when you don't have it, spelled out it made the tooltip way too wide
	if not isCollected then name = ColorCode(Painter.Color('danger')) .. name .. '|r' end
	AddPair(GameTooltip, 'Mount', name)
	if not Settings().showMountSource then return end
	for _, line in ipairs(Tooltip.MountSource(mountID)) do AddPair(GameTooltip, line.label, line.text) end
end

-- the game doesn't know somebody's item level until you inspect them
local ItemLevel = { known = {} }

function ItemLevel.CanAsk(unit)
	if InCombatLockdown() or not CanInspect(unit) or not CheckInteractDistance(unit, INSPECT.reach) then return false end
	-- asking about somebody else empties an open inspect window. neither exists until you use it once
	if InspectFrame and InspectFrame.unit then return false end
	return not (PlayerSpellsFrame and PlayerSpellsFrame:IsInspecting())
end

function ItemLevel.OnReady(_, guid)
	if guid ~= ItemLevel.asked then return end
	BUI.Events:Unregister('INSPECT_READY', SKIN_ID)
	local unit = Unit.FromGUID(guid)
	local level = unit and C_PaperDollInfo.GetInspectItemLevel(unit) or 0
	if level == 0 then return end

	local person = ItemLevel.known[guid]
	person.level, person.askAgain = tostring(math.floor(level)), GetTime() + INSPECT.keep
	-- still on them, so fill in the dots
	if ItemLevel.shown == guid then _G['GameTooltipTextLeft' .. ItemLevel.line]:SetText(Tooltip.PairText('Item level', person.level)) end
end

function ItemLevel.Ask(guid)
	local unit = ItemLevel.shown == guid and Unit.FromGUID(guid)
	if not unit or not ItemLevel.CanAsk(unit) then
		ItemLevel.known[guid].askAgain = 0
		return
	end
	ItemLevel.asked = guid
	BUI.Events:Register('INSPECT_READY', SKIN_ID, ItemLevel.OnReady)
	NotifyInspect(unit)
end

function ItemLevel.Add(unit, guid)
	local isYou = UnitIsUnit(unit, 'player')
	if IsSecret(isYou) then return end
	if isYou then
		local _, equipped = GetAverageItemLevel()
		return AddPair(GameTooltip, 'Item level', tostring(math.floor(equipped)))
	end

	local person = ItemLevel.known[guid] or { askAgain = 0 }
	local canAsk = ItemLevel.CanAsk(unit)
	if not person.level and not canAsk then return end
	AddPair(GameTooltip, 'Item level', person.level or '...')
	ItemLevel.shown, ItemLevel.line = guid, GameTooltip:NumLines()

	-- unit frames fill theirs in again five times a second
	if not canAsk or GetTime() < person.askAgain then return end
	person.askAgain = GetTime() + INSPECT.retry
	ItemLevel.known[guid] = person
	C_Timer.After(INSPECT.delay, function() ItemLevel.Ask(guid) end)
end

function Unit.AddMythicScore(unit)
	local summary = C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
	if not summary or issecrettable(summary) then return end
	local score = summary.currentSeasonScore
	if IsSecret(score) or type(score) ~= 'number' or score <= 0 then return end
	local color = C_ChallengeMode.GetDungeonScoreRarityColor(score)
	AddPair(GameTooltip, 'Mythic+ score', color and color:WrapTextInColorCode(tostring(score)) or tostring(score))
end

function Unit.DropScoreIcon(tooltip, label)
	if IsSecret(label) or type(label) ~= 'string' then return end
	local text, found = label:gsub(SCORE_ICON, '')
	if found > 0 then _G['GameTooltipTextLeft' .. tooltip:NumLines()]:SetText(text) end
end

function Tooltip.GuildText(settings, guildName, rankName)
	local color = settings.lineColors and ColorCode(unpack(settings.guildColor)) or ''
	local text = ('<%s%s|r>'):format(color, guildName)
	if settings.showGuildRank and rankName then text = ('%s [%s%s|r]'):format(text, color, rankName) end
	return text
end

-- the title can be on either side. names are only letters, so nothing to escape
function Tooltip.TitledName(settings, titled, name)
	if not settings.showTitles then return name end
	if not settings.titleColor then return titled end
	local color = ColorCode(unpack(settings.titleColor))
	return color .. titled:gsub(name, '|r%0' .. color, 1) .. '|r'
end

function Unit.WriteTitle(unit)
	local line, text = ReadLine(1)
	local titled = UnitPVPName(unit)
	local plain = UnitName(unit)
	if not line or IsSecret(titled) or IsSecret(plain) or not titled or not plain or titled == plain then return end
	local first = text:find(titled, 1, true)
	if first then line:SetText(text:sub(1, first - 1) .. Tooltip.TitledName(Settings(), titled, plain) .. text:sub(first + #titled)) end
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

-- turns 'Level %s' into a pattern that finds the number and what comes after it
local function LevelPattern()
	if not TOOLTIP_UNIT_LEVEL:find('%s', 1, true) then return nil end
	local escaped = TOOLTIP_UNIT_LEVEL:gsub('[%^%$%(%)%.%[%]%*%+%-%?]', '%%%0')
	return '^' .. escaped:gsub('%%s', '([%%d%%?]+)(.*)', 1)
end
local levelPattern = LevelPattern()

-- '90 Night Elf', everybody knows the number is the level
function Unit.WriteLevel(line, text, unit)
	if not levelPattern then return false end
	local level, rest = text:match(levelPattern)
	if not level then return false end
	local color = Settings().lineColors and Unit.LevelColor(unit)
	if color then level = ColorCode(unpack(color)) .. level .. '|r' end
	line:SetText(level .. rest:gsub('%s*%(' .. PLAYER .. '%)$', ''))
	return true
end

function Unit.WritePlayerLines(unit)
	local settings = Settings()
	local guildName, rankName = GetGuildInfo(unit)
	if IsSecret(guildName) or IsSecret(rankName) then guildName = nil end
	local className, classFile = UnitClass(unit)
	if IsSecret(className) then className = nil end
	local classColor = settings.lineColors and ClassColor(classFile)

	for index = 2, GameTooltip:NumLines() do
		local line, text = ReadLine(index)
		if line then
			if guildName and text:find(guildName, 1, true) then
				line:SetText(Tooltip.GuildText(settings, guildName, rankName))
			elseif not Unit.WriteLevel(line, text, unit) and className and classColor and text:find(className, 1, true) then
				line:SetTextColor(classColor.r, classColor.g, classColor.b)
			end
		end
	end
end

function Unit.WriteCreatureLines(unit)
	local color = Settings().lineColors and Unit.ReactionColor(unit)
	if color then ColorLine(GameTooltipTextLeft1, color) end
	for index = 2, GameTooltip:NumLines() do
		local line, text = ReadLine(index)
		if line then Unit.WriteLevel(line, text, unit) end
	end
end

-- true keeps the line out. emptying it afterwards would leave a hole
function Unit.SkipFaction(tooltip, line)
	if tooltip ~= GameTooltip or not Enabled() or Settings().showFaction then return end
	if issecrettable(line) or IsSecret(line.leftText) or not FACTION_COLORS[line.leftText] then return end
	local data = tooltip:GetProcessingTooltipInfo().tooltipData
	local unit = not issecrettable(data) and Unit.Token(data)
	local isPlayer = unit and UnitIsPlayer(unit)
	return not IsSecret(isPlayer) and isPlayer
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

-- what the last player left behind
function Unit.Clear(tooltip)
	if tooltip == GameTooltip then ItemLevel.shown = nil end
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
	Unit.Clear(GameTooltip)
	local unit = Unit.Token(data)
	if not unit then return end
	local isPlayer = UnitIsPlayer(unit)
	if IsSecret(isPlayer) then return end

	local settings = Settings()
	if isPlayer then
		if settings.titleColor or not settings.showTitles then Unit.WriteTitle(unit) end
		Unit.AddClassIcon(unit)
		if settings.classNames then Unit.ColorName(unit) end
		Unit.WritePlayerLines(unit)
		if settings.specIcon then Unit.AddSpecIcon(unit) end
	else
		Unit.WriteCreatureLines(unit)
	end
	if settings.factionColors then Unit.ColorFaction() end
	if isPlayer and settings.awayTags then Unit.AddAwayTag(unit) end
	if settings.showRole then Unit.AddRole(unit) end
	if settings.showTarget then Unit.AddTarget(unit) end
	if settings.showTargetedBy then Unit.AddTargetedBy(unit) end
	if isPlayer and settings.showMount then Unit.AddMount(unit) end
	if isPlayer and settings.showItemLevel then ItemLevel.Add(unit, data.guid) end
	if isPlayer and settings.showMythicScore then Unit.AddMythicScore(unit) end
end

local function KindOf(owner)
	if not owner or owner:IsForbidden() then return nil end
	if owner == UIParent or owner == WorldFrame then return 'world' end
	if owner.tooltipKind then return owner.tooltipKind end
	if owner.GetBagID or owner.GetBankTabID then return 'bags' end
	if owner.GetCooldownID then return 'cdm' end
	-- a line of text or a texture can have a tooltip too, and only frames have attributes
	if not owner.GetAttribute then return nil end
	if owner.unit or owner:GetAttribute('unit') then return 'units' end
	if owner.action or owner:GetAttribute('action') then return 'actions' end
end

-- the default spot is a frame, so every tooltip lands right no matter how it is scaled
local spot = CreateFrame('Frame', nil, UIParent)
spot:SetSize(1, 1)

-- away from the wall, a saved 0 is one pixel off it
local function WallStep(point)
	local x = point:find('LEFT') and 1 or point:find('RIGHT') and -1 or 0
	local y = point:find('BOTTOM') and 1 or point:find('TOP') and -1 or 0
	return x, y
end

local function ScaleTo(frame)
	return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function NearestCorner(frame)
	local x, y = frame:GetCenter()
	local middleX, middleY = UIParent:GetCenter()
	local scale = ScaleTo(frame)
	return (y * scale > middleY and 'TOP' or 'BOTTOM') .. (x * scale > middleX and 'RIGHT' or 'LEFT')
end

-- the one every profile shares, or this profile's own
function Tooltip.SavedSpot()
	local settings, shared = Settings(), BUI.db.global.tooltipSpot
	return shared.isShared and not settings.ownSpot and shared or settings
end

local function CopySpot(from, to)
	to.defaultSpot, to.spotX, to.spotY = from.defaultSpot, from.spotX, from.spotY
end

-- starts where this profile has it. the others keep their own saved, for when it's switched off again
function Tooltip.ShareSpot(isShared)
	local settings, shared = Settings(), BUI.db.global.tooltipSpot
	if isShared then
		CopySpot(settings, shared)
		settings.ownSpot = false
	end
	shared.isShared = isShared
end

-- one that never had its own stays where it is
function Tooltip.SetOwnSpot(isOwn)
	local settings = Settings()
	if isOwn and settings.defaultSpot == 'game' then CopySpot(BUI.db.global.tooltipSpot, settings) end
	settings.ownSpot = isOwn
end

function Tooltip.MoveSpot()
	local saved = Tooltip.SavedSpot()
	local point = saved.defaultSpot
	if point == 'game' then return end
	local pixel = Pixel.PixelSize(1)
	local stepX, stepY = WallStep(point)
	spot:ClearAllPoints()
	spot:SetPoint(point, Pixel.Snap(saved.spotX + stepX * pixel), Pixel.Snap(saved.spotY + stepY * pixel))
end

-- which side it counts from and which way that goes, no side when it's in the middle
function Tooltip.SpotWall(key)
	local point = Tooltip.SavedSpot().defaultSpot
	local stepX, stepY = WallStep(point)
	local step = key == 'spotX' and stepX or key == 'spotY' and stepY
	if point == 'game' or step == 0 then return nil, 1 end
	if key == 'spotX' then return step > 0 and 'LEFT' or 'RIGHT', step end
	return step > 0 and 'BOTTOM' or 'TOP', step
end

-- for the sliders, there 0 touches the edge
function Tooltip.SpotDistance(key)
	local side, step = Tooltip.SpotWall(key)
	return Tooltip.SavedSpot()[key] * step + (side and Pixel.PixelSize(1) or 0)
end

function Tooltip.SetSpotDistance(key, distance)
	local side, step = Tooltip.SpotWall(key)
	Tooltip.SavedSpot()[key] = (distance - (side and Pixel.PixelSize(1) or 0)) * step
end

-- the spot of a tooltip that stays put, the rest of it grows away from there
function Tooltip.PinnedSpot()
	local point = Tooltip.SavedSpot().defaultSpot
	return point == 'game' and NearestCorner(GameTooltipDefaultContainer) or point
end

-- the test one on the options page goes where the real ones do
function Tooltip.HangTest(frame)
	local isGame = Tooltip.SavedSpot().defaultSpot == 'game'
	frame:ClearAllPoints()
	frame:SetPoint(Tooltip.PinnedSpot(), isGame and GameTooltipDefaultContainer or spot)
end

-- the closest corner stays put, a longer tooltip grows away from it
function Tooltip.SpotOf(frame)
	local scale, pixel = ScaleTo(frame), Pixel.PixelSize(1)
	local point = NearestCorner(frame)
	local stepX, stepY = WallStep(point)
	local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
	local screenWidth, screenHeight = UIParent:GetSize()
	local left = Pixel.OffTheWall(frame:GetLeft() * scale, width, screenWidth)
	local bottom = Pixel.OffTheWall(frame:GetBottom() * scale, height, screenHeight)
	return point, stepX > 0 and left - pixel or left + width + pixel - screenWidth, stepY > 0 and bottom - pixel or bottom + height + pixel - screenHeight
end

function Tooltip.SaveSpot(frame)
	local saved = Tooltip.SavedSpot()
	saved.defaultSpot, saved.spotX, saved.spotY = Tooltip.SpotOf(frame)
	Tooltip.MoveSpot()
end

local function PlacementOf(kind)
	local placement = Settings().placement[kind]
	return placement.show, placement.where
end

-- only the game tooltip ever gets muted
local function Unmute()
	if not isMuted then return end
	isMuted = false
	GameTooltip:SetAlpha(1)
end

local IS_HELD = { shift = IsShiftKeyDown, ctrl = IsControlKeyDown, alt = IsAltKeyDown }

-- with the combat rule switched on, in a fight it wins over every place's own
local function ShowRule(kind)
	local settings = Settings()
	if settings.combatRule and InCombatLockdown() then return settings.combatShow end
	return (PlacementOf(kind))
end

local function IsHidden(kind)
	local show = ShowRule(kind)
	if show == 'always' then return false end
	return show == 'never' or not IS_HELD[show]()
end

local function ShouldHide(tooltip)
	if tooltip ~= GameTooltip or tooltip:IsForbidden() then return false end
	local kind = KindOf(tooltip:GetOwner())
	return kind ~= nil and IsHidden(kind)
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
	local x, y = settings.cursorOffsetX, settings.cursorOffsetY
	GameTooltip:ClearAllPoints()
	-- both of them, that's how Blizzard's bags do it too
	GameTooltip:SetAnchorType('ANCHOR_RIGHT', x, y)
	GameTooltip:SetPoint('BOTTOMLEFT', owner, 'TOPRIGHT', x, y)
end

-- the game ignores a distance when it's right at the cursor. on the right side it doesn't, so go there and take half the width off
function Place.Center(tooltip, width)
	if not isCentered or tooltip:IsAnchoringRestricted() then return end
	-- no math with a secret width, that one goes without the distance
	if IsSecret(width) then return tooltip:SetAnchorType('ANCHOR_CURSOR') end
	local settings = Settings()
	tooltip:SetAnchorType('ANCHOR_CURSOR_RIGHT', settings.atCursorX - math.round(width / 2), settings.atCursorY)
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
	isCentered = where == 'cursor' and (settings.atCursorX ~= 0 or settings.atCursorY ~= 0)
	Place.Center(tooltip, tooltip:GetWidth())
end

-- for everything that isn't sent to the cursor or next to its icon
function Place.ToSpot(tooltip, owner)
	local point = Tooltip.SavedSpot().defaultSpot
	if point == 'game' or tooltip:IsForbidden() or tooltip:IsAnchoringRestricted() then return end
	local kind = KindOf(owner)
	if kind then
		local _, where = PlacementOf(kind)
		if CURSOR_ANCHORS[where] or where == 'beside' then return end
	end
	tooltip:ClearAllPoints()
	tooltip:SetPoint(point, spot)
end

function Place.OnDefaultAnchor(tooltip, parent)
	if tooltip ~= GameTooltip or tooltip:GetAnchorType() ~= 'ANCHOR_NONE' then return end
	Place.ToCursor(tooltip, parent)
	Place.ToSpot(tooltip, parent)
end

-- for tips we write line by line, the game has no data for those. false when it should stay away
function Tooltip.Open(owner, anchor)
	local where = 'beside'
	if Enabled() then
		if IsHidden(owner.tooltipKind) then return false end
		where = select(2, PlacementOf(owner.tooltipKind))
	end
	if where == 'beside' then
		GameTooltip:SetOwner(owner, anchor)
	else
		GameTooltip_SetDefaultAnchor(GameTooltip, owner)
	end
	return true
end

-- feasts and such, the game has its own way for those
function Place.OnObject(tooltip)
	local owner = tooltip:GetOwner()
	Place.ToCursor(tooltip, owner)
	Place.ToSpot(tooltip, owner)
end

-- cut the game's fade short. one with map widgets on it has to go by itself or those break
function Place.OnFade(tooltip)
	local widgets = tooltip.widgetContainer
	if Settings().hideInstantly and not (widgets and widgets.widgetSetID) then tooltip:Hide() end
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
	Tooltip.AddMaxStack(tooltip, data)
	Tooltip.AddID(tooltip, data)
	if tooltip == GameTooltip then Place.Beside() end
end

function Tooltip.OnHide(tooltip)
	if tooltip == GameTooltip then Unmute() end
	SetTint(tooltip, nil)
	Unit.Clear(tooltip)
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
	if tooltip:IsForbidden() then return end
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
	-- the game may have moved it to make room
	if manager.tooltip == GameTooltip then Place.Center(GameTooltip, GameTooltip:GetWidth()) end
end

function Tooltip.FontPath()
	local name = Settings().font
	if name == BUI.C.GLOBAL_OPTION then return BUI.GetGlobalFont() end
	return name ~= WINDOW_FONT and BUI.FetchFont(name) or BUI.WindowFont()
end

function Tooltip.DressFonts()
	local settings = Settings()
	local path = Tooltip.FontPath()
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
	for tooltip, scale in pairs(scales) do
		if not tooltip:IsForbidden() then tooltip:SetScale(scale) end
	end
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
		centerColor = CreateColor(Tooltip.FillColor()),
		borderColor = CreateColor(Tooltip.EdgeColor()),
	})
end

function Tooltip.Enable()
	Place.CarryOldCursorSetting()
	for _, name in ipairs(TOOLTIPS) do
		local tooltip = _G[name]
		if tooltip and not tooltip:IsForbidden() then Tooltip.Dress(tooltip) end
	end
	GameTooltipStatusBar:SetAlpha(0)
	Tooltip.MoveSpot()
	Tooltip.ApplyScale()
	Tooltip.DressFonts()
	Tooltip.DressQueueEntries()
	Tooltip.DressAuras()
end

function Tooltip.Disable()
	Unmute()
	for tooltip in pairs(dressed) do
		Tooltip.Undress(tooltip)
		Unit.Clear(tooltip)
	end
	for region in pairs(faded) do
		if not region:IsForbidden() then region:SetAlpha(1) end
	end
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
	Tooltip.MoveSpot()
	Tooltip.ApplyScale()
	for frame in pairs(shells) do PaintShell(frame) end
	Tooltip.DressFonts()
	Tooltip.DressAuras()
end

-- if they're on at all stays yours, that one needs a reload
function Tooltip.CopyFrom(name)
	BUI.GetDB().skinning.tooltipSettings = BUI.ImportParts.Take(name, 'skinning').tooltipSettings
	Place.CarryOldCursorSetting()
	Tooltip.Repaint()
end

context.Hook('SharedTooltip_SetBackdropStyle', Tooltip.OnStyle)
context.Hook('GameTooltip_SetDefaultAnchor', Place.OnDefaultAnchor)
context.Hook('ContainerFrameItemButton_CalculateItemTooltipAnchors', function(button, tooltip) Place.ToCursor(tooltip, button) end)
context.Hook(GameTooltip, 'SetObjectTooltipPosition', Place.OnObject)
context.Hook(GameTooltip, 'SetOwner', function()
	isCentered = false
	Unmute()
	Unit.Clear(GameTooltip)
end)
context.Hook(GameTooltip, 'FadeOut', Place.OnFade)
context.Hook(GameTooltip, 'AddDoubleLine', Unit.DropScoreIcon)
GameTooltip:HookScript('OnSizeChanged', Guard(Place.Center))
context.Hook(QueueStatusFrame, 'GetEntry', Tooltip.DressQueueEntries)
context.Hook(TooltipComparisonManager, 'AnchorShoppingTooltips', Tooltip.OnCompare)
TooltipDataProcessor.AddTooltipPreCall(TooltipDataProcessor.AllTypes, Place.OnBeforeData)
TooltipDataProcessor.AddLinePreCall(Enum.TooltipDataLineType.None, Unit.SkipFaction)
TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, Guard(Tooltip.OnData))

context.OnDisable(Tooltip.Disable)
Skin.OnToggle(SKIN_ID, function(isEnabled)
	if isEnabled then Tooltip.Enable() end
end)
Painter.OnRepaint('Tooltips', Tooltip.Repaint)
Pixel.OnScaleChange('Tooltips', Tooltip.Repaint)
