local _, BUI = ...

local IsSecret = BUI.Tools.IsSecretValue
local Skin = BUI.Skinning

local Readout = {}
Skin.Readout = Readout

local MAX_GEMS = 4
local GOLD, SILVER = { 1, 0.82, 0 }, { 0.75, 0.75, 0.75 }
local QUESTION_MARK = 134400
local MARK_GAP = '  '
local TIER_MARK = GREEN_FONT_COLOR:WrapTextInColorCode('Tier')
local EMBELLISHED_MARK = NORMAL_FONT_COLOR:WrapTextInColorCode('Embellished')
local ATLAS_MARKUP = '|A:[^|]+|a'

local TRACK_COLORS = {
	explorer = { 0.62, 0.62, 0.62 },
	adventurer = { 1, 1, 1 },
	veteran = { 0.12, 1, 0 },
	champion = { 0, 0.44, 0.87 },
	hero = { 0.64, 0.21, 0.93 },
	myth = { 1, 0.5, 0 },
}
-- the names are translated, the ids aren't
local TRACK_IDS = {
	[970] = 'explorer', [971] = 'adventurer', [972] = 'veteran',
	[973] = 'champion', [974] = 'hero', [978] = 'myth',
}
Readout.MISSING_COLOR = { 0.898, 0.286, 0.286, 1 }

local SOCKET_TYPES = {
	EMPTY_SOCKET_META = 'Meta',
	EMPTY_SOCKET_RED = 'Red',
	EMPTY_SOCKET_YELLOW = 'Yellow',
	EMPTY_SOCKET_BLUE = 'Blue',
	EMPTY_SOCKET_PRISMATIC = 'Prismatic',
	EMPTY_SOCKET_TINKER = 'Tinker',
	EMPTY_SOCKET_PRIMORDIAL = 'Primordial',
	EMPTY_SOCKET_DOMINATION = 'Domination',
	EMPTY_SOCKET_CYPHER = 'Cypher',
	EMPTY_SOCKET_HYDRAULIC = 'Hydraulic',
	EMPTY_SOCKET_COGWHEEL = 'Cogwheel',
}

local GEAR_STATS = {
	'ITEM_MOD_STRENGTH_SHORT', 'ITEM_MOD_AGILITY_SHORT', 'ITEM_MOD_INTELLECT_SHORT', 'ITEM_MOD_STAMINA_SHORT',
	'ITEM_MOD_CRIT_RATING_SHORT', 'ITEM_MOD_HASTE_RATING_SHORT', 'ITEM_MOD_MASTERY_RATING_SHORT', 'ITEM_MOD_VERSATILITY',
	'ITEM_MOD_CR_LIFESTEAL_SHORT', 'ITEM_MOD_CR_AVOIDANCE_SHORT', 'ITEM_MOD_CR_SPEED_SHORT',
}

local function EscapePattern(text)
	return (text:gsub('([%(%)%.%[%]%^%$%*%+%-%?%%])', '%%%1'))
end

-- turns Blizzard's own tooltip wording into something we can match
local function LinePattern(format, text, number)
	return '^' .. EscapePattern(format):gsub('%%%%s', text):gsub('%%%%d', number) .. '$'
end

local ENCHANT_LINE = LinePattern(ENCHANTED_TOOLTIP_LINE, '(.+)', '%%d+')
local UPGRADE_LINE = LinePattern(ITEM_UPGRADE_TOOLTIP_FORMAT, '(.-)', '(%%d+)')
local LIMIT_LINE = LinePattern(ITEM_LIMIT_CATEGORY_MULTIPLE, '(.-)', '%%d+')
local STAT_LINE = '^%s*%+([%d' .. EscapePattern(LARGE_NUMBER_SEPERATOR) .. ']+)%s+(.+)$'

local function StripMarkup(text)
	if not text then return '' end
	text = text:gsub('|cn.-:(.-)|r', '%1')
	text = text:gsub('|c%x%x%x%x%x%x%x%x', '')
	text = text:gsub('|r', '')
	return text
end

local function PlainLine(line)
	return (StripMarkup(line.leftText):gsub('^%s*[%+&]%s*', ''))
end

local function TooltipLines(unit, slotID, link)
	local tooltip = unit and C_TooltipInfo.GetInventoryItem(unit, slotID) or C_TooltipInfo.GetHyperlink(link)
	return tooltip and tooltip.lines
end

local function UpgradeTrack(text)
	local track, current, maximum = text:match(UPGRADE_LINE)
	if track then return track, current, maximum end
	track, current, maximum = text:match('(%a+)%s+(%d+)%s*/%s*(%d+)%s*$')
	if track and TRACK_COLORS[track:lower()] then return track, current, maximum end
end

local function VenomforgedTrack(text)
	local _, stop = text:find('Venomforged', 1, true)
	if not stop then return end
	for word in text:sub(stop + 1):gmatch('%a+') do
		if TRACK_COLORS[word:lower()] then return word end
	end
end

local function ReadTrack(text)
	local track, current, maximum = UpgradeTrack(text)
	if track then return track .. ' ' .. current .. '/' .. maximum, TRACK_COLORS[track:lower():match('^(%a+)')] end
	track = VenomforgedTrack(text)
	if track then return 'Venomforged ' .. track, BUI.Lookup.VENOM_COLOR end
end

local function IsEmbellished(text)
	local category = text:match(LIMIT_LINE)
	return category ~= nil and category:find('Embellish', 1, true) ~= nil
end

-- anything the tooltip words couldn't tell us
local function FillFromUpgrade(scan, link)
	local info = C_Item.GetItemUpgradeInfo(link)
	if not info or not info.trackString or info.maxLevel == 0 then return end
	scan.text = scan.text or ('%s %d/%d'):format(info.trackString, info.currentLevel, info.maxLevel)
	scan.color = TRACK_COLORS[TRACK_IDS[info.trackStringID]]
end

local function ScanTrack(lines, link)
	local scan = {}
	for _, line in ipairs(lines) do
		local text = PlainLine(line)
		if not scan.text then scan.text, scan.color = ReadTrack(text) end
		scan.embellished = scan.embellished or IsEmbellished(text)
	end
	if not scan.color then FillFromUpgrade(scan, link) end
	return scan
end

local function ScanEnchant(lines)
	for _, line in ipairs(lines) do
		local text = PlainLine(line)
		local enchant = text:match(ENCHANT_LINE)
		if not enchant and line.type == Enum.TooltipDataLineType.ItemEnchantmentPermanent then enchant = text end
		if enchant and enchant ~= '' then return (enchant:gsub('^Enchanted:%s*', '')) end
	end
end

local function TrackLine(scan, link, marksFirst)
	local parts = {}
	if select(16, C_Item.GetItemInfo(link)) then table.insert(parts, TIER_MARK) end
	if scan.embellished then table.insert(parts, EMBELLISHED_MARK) end
	if scan.text then table.insert(parts, marksFirst and #parts + 1 or 1, scan.text) end
	if #parts > 0 then return table.concat(parts, MARK_GAP) end
end

-- reading a tooltip is slow and the same link always says the same thing
local tracks, enchants = {}, {}

function Readout.Read(unit, slotID, link, wantEnchant, marksFirst)
	local enchantID = wantEnchant and link:match('item:%d+:([1-9]%d*)')
	local track, enchant = tracks[link], enchantID and enchants[enchantID]
	if not track or enchantID and not enchant then
		local lines = TooltipLines(unit, slotID, link)
		if not lines then return nil, nil, enchant or '' end
		track = track or ScanTrack(lines, link)
		-- a half loaded item is missing lines, look again next time
		if C_Item.IsItemDataCachedByID(link) then tracks[link] = track end
		if enchantID and not enchant then
			enchant = ScanEnchant(lines)
			enchants[enchantID] = enchant
		end
	end
	return TrackLine(track, link, marksFirst), track.color, enchant or ''
end

function Readout.CanHaveEnchant(slot, link)
	if slot.enchant ~= 'weapon' then return slot.enchant == true end
	return select(6, C_Item.GetItemInfoInstant(link)) == Enum.ItemClass.Weapon
end

function Readout.AtEnchantLevel(unit)
	local level = UnitLevel(unit)
	return not IsSecret(level) and level >= GetMaxLevelForPlayerExpansion()
end

function Readout.PaintEnchant(label, hover, enchant)
	local icons = ''
	for icon in enchant:gmatch(ATLAS_MARKUP) do icons = icons .. icon end
	local name = enchant:gsub(ATLAS_MARKUP, ''):gsub('^%s+', ''):gsub('%s+$', ''):gsub('^Enchant%s+[^%-]+%-%s*', '')
	label:SetText(icons ~= '' and icons .. ' ' .. name or name)
	local red, green, blue = BUI.Painter.Color('skinText')
	label:SetTextColor(red, green, blue, 0.95)
	hover.tooltip = name
end

function Readout.PaintMissingEnchant(label, hover)
	label:SetText('No Enchant')
	label:SetTextColor(unpack(Readout.MISSING_COLOR))
	hover.tooltip = 'Enchant missing'
end

local function StatLine(line)
	local text = StripMarkup(line.leftText):gsub('|T[^|]+|t', ''):gsub(ATLAS_MARKUP, '')
	return text:match(STAT_LINE)
end

function Readout.GearStats(unit, slotID, link)
	local stats = {}
	for _, line in ipairs(TooltipLines(unit, slotID, link) or {}) do
		local amount, names = StatLine(line)
		if amount then
			amount = tonumber((amount:gsub('%D', '')))
			for _, key in ipairs(GEAR_STATS) do
				if names:find(_G[key], 1, true) then stats[key] = (stats[key] or 0) + amount end
			end
		end
	end
	return stats
end

local function CountSockets(link)
	local total, kind = 0, nil
	for stat, count in pairs(C_Item.GetItemStats(link) or {}) do
		local name = SOCKET_TYPES[stat]
		if name and count > 0 then
			total = total + count
			kind = kind or name
		end
	end
	return total, kind
end

local function ReadSockets(link)
	local sockets, taken = {}, {}
	if not link then return sockets end
	for index = 1, MAX_GEMS do
		local _, gem = C_Item.GetItemGem(link, index)
		if gem then
			taken[index] = true
			table.insert(sockets, { index = index, link = gem, icon = C_Item.GetItemIconByID(gem) or QUESTION_MARK })
		end
	end

	local total, kind = CountSockets(link)
	local free = 0
	for _ = #sockets + 1, total do
		repeat free = free + 1 until not taken[free]
		table.insert(sockets, { index = free, icon = 'Interface\\ItemSocketingFrame\\UI-EmptySocket-' .. kind })
	end
	return sockets
end

local function ShowGemTip(gem)
	if not gem.link and not gem.onClick then return end
	GameTooltip:SetOwner(gem, 'ANCHOR_RIGHT')
	if gem.link then
		GameTooltip:SetHyperlink(gem.link)
	else
		GameTooltip:SetText('Empty socket', 1, 1, 1)
	end
	if gem.onClick then
		GameTooltip:AddLine(gem.link and 'Click to swap it for a gem in your bags.' or 'Click to add a gem from your bags.', 0.7, 0.7, 0.7)
	end
	GameTooltip:Show()
end

local function OnGemMouseUp(gem, button)
	if button == 'LeftButton' and gem:IsMouseOver() then gem:onClick() end
end

local function NewGem(metrics)
	local gem = CreateFrame('Frame', nil, metrics.parent, 'BackdropTemplate')
	gem:SetSize(metrics.size, metrics.size)
	gem:SetFrameLevel(metrics.parent:GetFrameLevel() + 1)
	BUI.Pixel.SetTemplate(gem, 0, 0, 0, 1)
	gem.icon = gem:CreateTexture(nil, 'ARTWORK')
	gem.icon:SetPoint('TOPLEFT', 1, -1)
	gem.icon:SetPoint('BOTTOMRIGHT', -1, 1)
	gem:EnableMouse(true)
	gem:SetScript('OnEnter', ShowGemTip)
	gem:SetScript('OnLeave', GameTooltip_Hide)
	gem.onClick = metrics.onClick
	if gem.onClick then gem:SetScript('OnMouseUp', OnGemMouseUp) end
	return gem
end

local function PaintGem(gem, socket)
	gem.icon:SetTexture(socket.icon)
	if not socket.link then
		gem.icon:SetTexCoord(0, 1, 0, 1)
		gem:SetBackdropBorderColor(SILVER[1], SILVER[2], SILVER[3], 0.6)
		return
	end
	Skin.CropIcon(gem.icon)
	local isRare = (C_Item.GetItemQualityByID(socket.link) or 0) >= Enum.ItemQuality.Rare
	local red, green, blue = unpack(isRare and GOLD or SILVER)
	gem:SetBackdropBorderColor(red, green, blue, 1)
end

function Readout.RefreshGems(labels, link, metrics)
	local sockets, gems = ReadSockets(link), labels.gems
	for index, socket in ipairs(sockets) do
		local gem = gems[index] or NewGem(metrics)
		gems[index] = gem
		gem.link, gem.socket, gem.labels = socket.link, socket.index, labels
		PaintGem(gem, socket)
		gem:ClearAllPoints()
		gem:SetPoint('BOTTOMRIGHT', labels.button, 'BOTTOMRIGHT', -metrics.inset, metrics.inset + (index - 1) * (metrics.size + metrics.pad))
		gem:Show()
	end
	for index = #sockets + 1, #gems do gems[index]:Hide() end
end
