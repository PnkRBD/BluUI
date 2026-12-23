local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Premade = BUI.Premade
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local LibDBIcon = LibStub('LibDBIcon-1.0')
local Text = Premade.Text

local OWNER = 'Skinning.MythicLoot'
local BUTTON_NAME = 'BluUILoot'
local BUTTON_HEIGHT = Premade.BUTTON_H
local WINDOW = {
	width = 780, height = 600, level = 400, edge = 12, title = 36, barGap = 10, listGap = 10, footer = 46, gap = 6,
	spec = 160, slot = 110, keyLevel = 170, wanted = 90, tab = 84, guide = 130,
}
local ROW = { nameGap = 10, nameWidth = 196, tilesX = 252, slotReach = 8, emptyBoxes = 6, emptyAlpha = 0.4 }
local HEADER = { height = 28, inset = 6, ruleGap = 8 }
local CROWN = { size = 16, stroke = 3 }
local PICKER = { lift = 50, classWidth = 150, specWidth = 160, row = 22, pad = 4, tick = 10 }
local LAYOUTS = {
	regular = { row = 58, pad = 6, art = 30, tile = 32, gap = 6, slot = 12, upgrade = 13 },
	compact = { row = 48, pad = 3, art = 26, tile = 30, gap = 4, slot = 11, upgrade = 12 },
}
local HOVER_SHADE = 1.7
local NO_UPGRADE_ALPHA = 0.45
local TOOLTIP_GAP = 4

local MAX_WAITS, MAX_RETRIES = 15, 3
local QUIET_TIME = 0.4

local KEY_LEVELS = { 2, 3, 4, 5, 6, 7, 8, 9, 10 }
local RAID_FILTER = bit.bor(Enum.LFGListFilter.Recommended, Enum.LFGListFilter.PvE)
local RAID_DIFFICULTIES = {
	{ id = DifficultyUtil.ID.PrimaryRaidLFR, label = 'Raid Finder' },
	{ id = DifficultyUtil.ID.PrimaryRaidNormal, label = 'Normal' },
	{ id = DifficultyUtil.ID.PrimaryRaidHeroic, label = 'Heroic' },
	{ id = DifficultyUtil.ID.PrimaryRaidMythic, label = 'Mythic' },
}
local SLOTS = {
	{ filter = Enum.ItemSlotFilterType.Head, label = 'Head', inventory = { INVSLOT_HEAD } },
	{ filter = Enum.ItemSlotFilterType.Neck, label = 'Neck', inventory = { INVSLOT_NECK } },
	{ filter = Enum.ItemSlotFilterType.Shoulder, label = 'Shoulder', inventory = { INVSLOT_SHOULDER } },
	{ filter = Enum.ItemSlotFilterType.Cloak, label = 'Back', inventory = { INVSLOT_BACK } },
	{ filter = Enum.ItemSlotFilterType.Chest, label = 'Chest', inventory = { INVSLOT_CHEST } },
	{ filter = Enum.ItemSlotFilterType.Wrist, label = 'Wrist', inventory = { INVSLOT_WRIST } },
	{ filter = Enum.ItemSlotFilterType.Hand, label = 'Hands', inventory = { INVSLOT_HAND } },
	{ filter = Enum.ItemSlotFilterType.Waist, label = 'Waist', inventory = { INVSLOT_WAIST } },
	{ filter = Enum.ItemSlotFilterType.Legs, label = 'Legs', inventory = { INVSLOT_LEGS } },
	{ filter = Enum.ItemSlotFilterType.Feet, label = 'Feet', inventory = { INVSLOT_FEET } },
	{ filter = Enum.ItemSlotFilterType.Finger, label = 'Ring', inventory = { INVSLOT_FINGER1, INVSLOT_FINGER2 } },
	{ filter = Enum.ItemSlotFilterType.Trinket, label = 'Trinket', inventory = { INVSLOT_TRINKET1, INVSLOT_TRINKET2 } },
	{ filter = Enum.ItemSlotFilterType.MainHand, label = 'Main hand', short = 'MH', inventory = { INVSLOT_MAINHAND } },
	{ filter = Enum.ItemSlotFilterType.OffHand, label = 'Off hand', short = 'OH', inventory = { INVSLOT_OFFHAND } },
}
local SLOT_BY_FILTER = {}
for _, slot in ipairs(SLOTS) do SLOT_BY_FILTER[slot.filter] = slot end

local GUIDE_EVENTS = { 'EJ_DIFFICULTY_UPDATE', 'EJ_LOOT_DATA_RECIEVED' }
local LIVE_EVENTS = { 'EJ_LOOT_DATA_RECIEVED', 'CHALLENGE_MODE_MAPS_UPDATE', 'PLAYER_EQUIPMENT_CHANGED' }

local Loot = {}
BUI.MythicLoot = Loot

local window, vaultLevel
local rows, headers, entries, equipped = {}, {}, {}, {}
local state = { tab = 'dungeons', slot = nil, keyLevel = 10, raidDifficulty = 3, wantedOnly = false }

local function Settings()
	return BUI.GetDB().mythicLoot
end

local function BodyFont()
	return BUI.ThemeFontPath('body')
end

local function Wanted()
	local char = BUI.db.char
	char.lootWanted = char.lootWanted or {}
	return char.lootWanted
end

local function PlayerSpec()
	local _, _, classID = UnitClass('player')
	local index = C_SpecializationInfo.GetSpecialization()
	local specID = index and C_SpecializationInfo.GetSpecializationInfo(index)
	return classID, specID or 0
end

local function ClassColor(classID)
	return C_ClassColor.GetClassColor(C_CreatureInfo.GetClassInfo(classID).classFile)
end

local Journal = { scans = {} }

function Journal.Save()
	local classID, specID = EJ_GetLootFilter()
	return { classID = classID, specID = specID, slot = C_EncounterJournal.GetSlotFilter(), difficulty = EJ_GetDifficulty(), tier = EJ_GetCurrentTier() }
end

function Journal.Restore(saved)
	EJ_SetLootFilter(saved.classID, saved.specID)
	C_EncounterJournal.SetSlotFilter(saved.slot)
	EJ_SelectTier(saved.tier)
	if EncounterJournal and EncounterJournal.instanceID then EJ_SelectInstance(EncounterJournal.instanceID) end
	if saved.difficulty and EJ_IsValidInstanceDifficulty(saved.difficulty) then EJ_SetDifficulty(saved.difficulty) end
end

-- we flip through the same journal the Adventure Guide shows, so it has to look away for a second
function Journal.HoldGuide(isHeld)
	if not EncounterJournal then return end
	for _, event in ipairs(GUIDE_EVENTS) do
		if isHeld then
			EncounterJournal:UnregisterEvent(event)
		else
			EncounterJournal:RegisterEvent(event)
		end
	end
end

function Journal.ScanTiers(isRaid)
	local scan = { byMap = {}, byName = {} }
	for tier = EJ_GetNumTiers(), 1, -1 do
		EJ_SelectTier(tier)
		local index = 1
		local instanceID, name, _, _, _, _, _, _, _, _, mapID = EJ_GetInstanceByIndex(index, isRaid)
		while instanceID do
			local entry = { instanceID = instanceID, tier = tier }
			if mapID and not scan.byMap[mapID] then scan.byMap[mapID] = entry end
			if name and not scan.byName[name] then scan.byName[name] = entry end
			index = index + 1
			instanceID, name, _, _, _, _, _, _, _, _, mapID = EJ_GetInstanceByIndex(index, isRaid)
		end
	end
	return scan
end

-- an old dungeon that is back this season is in there twice, the newest one wins
function Journal.Find(mapID, isRaid, name)
	local scan = Journal.scans[isRaid]
	if not scan then
		scan = Journal.ScanTiers(isRaid)
		if next(scan.byMap) then Journal.scans[isRaid] = scan end
	end

	local entry = scan.byMap[mapID]
	local named = name and scan.byName[name]
	if named and (not entry or named.tier > entry.tier) then entry = named end
	if entry then return entry.instanceID, entry.tier end
	if mapID then return C_EncounterJournal.GetInstanceForGameMap(mapID) end
end

function Journal.Select(target)
	if target.tier then EJ_SelectTier(target.tier) end
	EJ_SelectInstance(target.instanceID)
	EJ_SetDifficulty(target.difficulty)
	if target.keyLevel then C_EncounterJournal.SetPreviewMythicPlusLevel(target.keyLevel) end
end

local function IsInSeason(info, season)
	return not info.displaySeasonID or not season or season == 0 or info.displaySeasonID == season
end

-- right after a switch the journal can still hand out the loot of the last instance
function Journal.ReadLoot(target)
	local loot, missing, hasForeign = {}, {}, false
	local count, season = EJ_GetNumLoot(), C_SeasonInfo.GetCurrentDisplaySeasonID()
	for index = 1, count do
		local info = C_EncounterJournal.GetLootInfoByIndex(index)
		local owner = info.encounterID and select(6, EJ_GetEncounterInfo(info.encounterID))
		if owner and owner ~= target.instanceID then
			hasForeign = true
		elseif info.itemID and not info.name then
			table.insert(missing, info.itemID)
		elseif info.itemID and IsInSeason(info, season) and SLOT_BY_FILTER[info.filterType] then
			table.insert(loot, info)
		end
	end
	return loot, missing, count > 0 and (not hasForeign or #loot > 0)
end

function Journal.Dungeons()
	local dungeons = {}
	for _, challengeID in ipairs(C_ChallengeMode.GetMapTable()) do
		local name, _, _, texture, _, mapID = C_ChallengeMode.GetMapUIInfo(challengeID)
		local instanceID, tier = Journal.Find(mapID, false, name)
		if instanceID then
			local _, _, _, _, _, buttonImage = EJ_GetInstanceInfo(instanceID)
			table.insert(dungeons, { name = name, icon = texture or buttonImage, instanceID = instanceID, tier = tier, items = {}, keyLinks = {} })
		end
	end
	table.sort(dungeons, function(left, right) return left.name < right.name end)
	return dungeons
end

function Journal.Raids()
	local current, recommended, seen = {}, {}, {}
	for _, groupID in ipairs(C_LFGList.GetAvailableActivityGroups(Premade.RAID_CATEGORY, RAID_FILTER)) do
		for _, activityID in ipairs(C_LFGList.GetAvailableActivities(Premade.RAID_CATEGORY, groupID, RAID_FILTER)) do
			local info = C_LFGList.GetActivityInfoTable(activityID)
			local instanceID, tier
			if info then instanceID, tier = Journal.Find(info.mapID, true) end
			if instanceID and not seen[instanceID] then
				seen[instanceID] = true
				local raid = { instanceID = instanceID, tier = tier, name = EJ_GetInstanceInfo(instanceID) }
				table.insert(recommended, raid)
				if info.isCurrentRaidActivity then table.insert(current, raid) end
			end
		end
	end
	return #current > 0 and current or recommended
end

function Journal.Bosses(raid)
	EJ_SelectInstance(raid.instanceID)
	local bosses = {}
	local name, _, encounterID = EJ_GetEncounterInfoByIndex(1, raid.instanceID)
	while encounterID do
		local _, _, _, _, portrait = EJ_GetCreatureInfo(1, encounterID)
		table.insert(bosses, { name = name, raid = raid.name, icon = portrait, encounterID = encounterID, items = {} })
		name, _, encounterID = EJ_GetEncounterInfoByIndex(#bosses + 1, raid.instanceID)
	end
	return bosses
end

-- one instance a frame, and it waits when the game hasn't got the loot yet
local Reader = { stepper = CreateFrame('Frame'), timer = CreateFrame('Frame'), retries = 0, missing = {}, unread = {}, gaveUp = {}, cache = {} }
Reader.stepper:Hide()
Reader.timer:Hide()

-- dungeons get read twice: Mythic has the full list, the keystone difficulty has links with the right item level
function Reader.DungeonTargets()
	local dungeons, targets = Journal.Dungeons(), {}
	for _, dungeon in ipairs(dungeons) do
		table.insert(targets, { pass = 'list', dungeon = dungeon, instanceID = dungeon.instanceID, tier = dungeon.tier, difficulty = DifficultyUtil.ID.DungeonMythic })
	end
	for _, dungeon in ipairs(dungeons) do
		table.insert(targets, { pass = 'key', dungeon = dungeon, instanceID = dungeon.instanceID, tier = dungeon.tier, difficulty = DifficultyUtil.ID.DungeonChallenge, keyLevel = state.keyLevel })
	end
	return targets, dungeons
end

function Reader.RaidTargets()
	local raids, bosses = Journal.Raids(), {}
	for _, raid in ipairs(raids) do
		raid.pass, raid.difficulty = 'raid', RAID_DIFFICULTIES[state.raidDifficulty].id
		raid.bosses = Journal.Bosses(raid)
		tAppendAll(bosses, raid.bosses)
	end
	return raids, bosses
end

local KEEP = {}

function KEEP.list(target, loot)
	target.dungeon.items = loot
end

function KEEP.key(target, loot)
	for _, info in ipairs(loot) do target.dungeon.keyLinks[info.itemID] = info.link end
end

function KEEP.raid(target, loot)
	for _, boss in ipairs(target.bosses) do
		for _, info in ipairs(loot) do
			if info.encounterID == boss.encounterID then table.insert(boss.items, info) end
		end
	end
end

local function LinkTail(link)
	return link and link:match('item:%d+:([^|]+)')
end

-- false once two items don't agree on it
local function LearnKeyTail(keyTails, tail, keyTail)
	if not tail or not keyTail then return end
	if keyTails[tail] == nil then
		keyTails[tail] = keyTail
	elseif keyTails[tail] ~= keyTail then
		keyTails[tail] = false
	end
end

-- not every item shows up on the keystone difficulty, the rest borrow the link ending of an item like them
function Reader.UseKeyLinks(list)
	local keyTails, leftover = {}, {}
	for _, entry in ipairs(list) do
		for _, info in ipairs(entry.items) do
			local keyLink = entry.keyLinks and entry.keyLinks[info.itemID]
			if keyLink then
				LearnKeyTail(keyTails, LinkTail(info.link), LinkTail(keyLink))
				info.link = keyLink
			else
				table.insert(leftover, info)
			end
		end
	end
	for _, info in ipairs(leftover) do
		local tail = LinkTail(info.link)
		local keyTail = tail and keyTails[tail]
		if keyTail then info.link = info.link:gsub('item:%d+:[^|]+', 'item:' .. info.itemID .. ':' .. keyTail) end
	end
end

function Reader.HasOpen(keys)
	for key in pairs(keys) do
		if not Reader.gaveUp[key] then return true end
	end
	return false
end

function Reader.IsWaiting()
	return Reader.HasOpen(Reader.missing) or Reader.HasOpen(Reader.unread)
end

function Reader.Key()
	return table.concat({ state.tab, state.classID, state.specID, state.tab == 'dungeons' and state.keyLevel or state.raidDifficulty }, ':')
end

function Reader.Stop()
	Reader.stepper:Hide()
	Journal.HoldGuide(false)
	if Reader.saved then Journal.Restore(Reader.saved) end
	Reader.saved = nil
end

function Reader.RetrySoon()
	Reader.quietLeft = QUIET_TIME
	Reader.timer:Show()
end

function Reader.Finish()
	Reader.Stop()
	Reader.UseKeyLinks(Reader.list)
	entries = Reader.list
	if Reader.IsWaiting() and Reader.retries < MAX_RETRIES then
		if Reader.HasOpen(Reader.missing) then entries = {} end
		Reader.RetrySoon()
	else
		Reader.cache[Reader.readKey] = Reader.list
		for key in pairs(Reader.missing) do Reader.gaveUp[key] = true end
		for key in pairs(Reader.unread) do Reader.gaveUp[key] = true end
	end
	Loot.Paint()
end

function Reader.Next()
	Reader.index = Reader.index + 1
	Reader.waits = 0
	local target = Reader.targets[Reader.index]
	if not target then return Reader.Finish() end
	Journal.Select(target)
end

function Reader.Step()
	local target = Reader.targets[Reader.index]
	local key = 'instance:' .. target.instanceID .. ':' .. target.difficulty
	local loot, missing, isReady = Journal.ReadLoot(target)
	if not isReady and not Reader.gaveUp[key] and Reader.waits < MAX_WAITS then
		Reader.waits = Reader.waits + 1
		return
	end

	if isReady then
		Reader.gaveUp[key] = nil
		for _, itemID in ipairs(missing) do Reader.missing['item:' .. itemID] = true end
	else
		Reader.unread[key] = true
		loot = {}
	end
	KEEP[target.pass](target, loot)
	Reader.Next()
end

function Reader.Start()
	Reader.readKey = Reader.Key()
	Reader.saved = Reader.saved or Journal.Save()
	Journal.HoldGuide(true)
	EJ_SetLootFilter(state.classID, state.specID)
	C_EncounterJournal.ResetSlotFilter()
	local Targets = state.tab == 'dungeons' and Reader.DungeonTargets or Reader.RaidTargets
	Reader.targets, Reader.list = Targets()
	Reader.index = 0
	wipe(Reader.missing)
	wipe(Reader.unread)
	Reader.stepper:Show()
	Reader.Next()
end

function Reader.CountQuiet(elapsed)
	Reader.quietLeft = Reader.quietLeft - elapsed
	if Reader.quietLeft > 0 or Reader.stepper:IsShown() then return end
	Reader.timer:Hide()
	if Reader.retries >= MAX_RETRIES then return end
	Reader.retries = Reader.retries + 1
	Reader.Start()
end

Reader.stepper:SetScript('OnUpdate', Reader.Step)
Reader.timer:SetScript('OnUpdate', function(_, elapsed) Reader.CountQuiet(elapsed) end)

local function ReadEquipped()
	for _, slot in ipairs(SLOTS) do
		local lowest = math.huge
		for _, inventorySlot in ipairs(slot.inventory) do
			local link = GetInventoryItemLink('player', inventorySlot)
			lowest = math.min(lowest, link and C_Item.GetDetailedItemLevelInfo(link) or 0)
		end
		equipped[slot.filter] = lowest
	end
end

local function ReadVaultLevel()
	vaultLevel = nil
	if state.tab ~= 'dungeons' then return end
	local weekly = C_MythicPlus.GetRewardLevelForDifficultyLevel(state.keyLevel)
	if weekly and weekly > 0 then vaultLevel = weekly end
end

local function Upgrade(info)
	local level = vaultLevel or (info.link and C_Item.GetDetailedItemLevelInfo(info.link))
	local yours = equipped[info.filterType]
	if level then return level - yours, yours end
end

local function IsListed(info)
	if state.slot and info.filterType ~= state.slot then return false end
	if Wanted()[info.itemID] then return true end
	if state.wantedOnly then return false end
	local upgrade = Settings().upgradesOnly and Upgrade(info)
	return not upgrade or upgrade > 0
end

local function ListedItems(entry)
	local items = {}
	for _, info in ipairs(entry.items) do
		if IsListed(info) then table.insert(items, info) end
	end
	return items
end

-- beside the window at the height of the tile. the anchor names matter, the compare tooltips go outward from them
local function PlaceTooltip(tile)
	local scale = window:GetEffectiveScale()
	local ratio = scale / GameTooltip:GetEffectiveScale()
	local roomLeft = window:GetLeft() * scale
	local roomRight = UIParent:GetRight() * UIParent:GetEffectiveScale() - window:GetRight() * scale
	local up = tile:GetHeight() * ratio
	if roomRight >= roomLeft then
		GameTooltip:SetOwner(tile, 'ANCHOR_BOTTOMRIGHT', (window:GetRight() - tile:GetRight()) * ratio + TOOLTIP_GAP, up)
	else
		GameTooltip:SetOwner(tile, 'ANCHOR_BOTTOMLEFT', (window:GetLeft() - tile:GetLeft()) * ratio - TOOLTIP_GAP, up)
	end
end

local function ShowTileTip(tile)
	local info = tile.info
	PlaceTooltip(tile)
	if info.link then GameTooltip:SetHyperlink(info.link) else GameTooltip:SetItemByID(info.itemID) end

	local boss = info.encounterID and EJ_GetEncounterInfo(info.encounterID)
	if boss then GameTooltip:AddLine('Drops from ' .. boss, NORMAL_FONT_COLOR:GetRGB()) end
	if vaultLevel then GameTooltip:AddLine(('Vault item level %d'):format(vaultLevel), NORMAL_FONT_COLOR:GetRGB()) end
	local upgrade, yours = Upgrade(info)
	if upgrade and upgrade > 0 then
		GameTooltip:AddLine(('%d item levels over yours (%d)'):format(upgrade, yours), GREEN_FONT_COLOR:GetRGB())
	elseif upgrade then
		GameTooltip:AddLine(('Not better than yours (%d)'):format(yours), GRAY_FONT_COLOR:GetRGB())
	end
	GameTooltip:AddLine(Wanted()[info.itemID] and 'Wanted. Click to unmark.' or 'Click to mark it wanted.', GRAY_FONT_COLOR:GetRGB())
	GameTooltip:Show()
end

local function OnTileClick(tile)
	local info = tile.info
	if IsModifiedClick() and info.link then
		HandleModifiedItemClick(info.link)
		return
	end
	local wanted = Wanted()
	wanted[info.itemID] = not wanted[info.itemID] or nil
	Loot.Paint()
	if tile:IsMouseOver() then ShowTileTip(tile) end
end

local function Crown(parent, size, subLayer)
	local crown = parent:CreateTexture(nil, 'OVERLAY', nil, subLayer)
	crown:SetTexture(BUI.C.MEDIA_PATH .. 'crown_16')
	crown:SetSize(Pixel.Scale(size), Pixel.Scale(size))
	return crown
end

local function Tile(row, layout)
	local tile = CreateFrame('Button', nil, row)
	tile:RegisterForClicks('LeftButtonUp')
	tile.icon = tile:CreateTexture(nil, 'ARTWORK')
	tile.icon:SetPoint('TOP')
	Skin.SquareIcon(tile, tile.icon, 1)
	tile.slot = Text(tile, 9, 'skinLabel', 'CENTER', BodyFont())
	tile.slot:SetPoint('TOP', tile.icon, 'BOTTOM', 0, Pixel.Scale(-2))

	tile.crown = Crown(tile, CROWN.size, 2)
	tile.crown:SetPoint('CENTER', tile.icon, 'TOPRIGHT', Pixel.Scale(-2), Pixel.Scale(-2))
	tile.crownStroke = Crown(tile, CROWN.size + CROWN.stroke, 1)
	tile.crownStroke:SetVertexColor(0, 0, 0, 1)
	tile.crownStroke:SetPoint('CENTER', tile.crown)

	tile.upgrade = tile:CreateFontString(nil, 'OVERLAY')
	tile.upgrade:SetPoint('BOTTOMRIGHT', tile.icon, 'BOTTOMRIGHT', Pixel.Scale(1), Pixel.Scale(1))
	tile:SetScript('OnEnter', ShowTileTip)
	tile:SetScript('OnLeave', GameTooltip_Hide)
	tile:SetScript('OnClick', OnTileClick)
	return tile
end

local function SizeTile(tile, layout)
	if tile.layout == layout then return end
	tile.layout = layout
	tile:SetSize(Pixel.Scale(layout.tile), Pixel.Scale(layout.tile + layout.slot))
	tile.icon:SetSize(Pixel.Scale(layout.tile), Pixel.Scale(layout.tile))
	Pixel.ApplyFont(tile.upgrade, layout.upgrade, BUILib.Font, 'OUTLINE')
	tile.upgrade:SetTextColor(1, 1, 1)
end

local function FillTile(tile, info, layout)
	local settings = Settings()
	local slot = SLOT_BY_FILTER[info.filterType]
	local isWanted = Wanted()[info.itemID] == true
	local upgrade = Upgrade(info)
	tile.info = info
	SizeTile(tile, layout)
	tile.icon:SetTexture(info.icon or C_Item.GetItemIconByID(info.itemID))
	Skin.SetIconEdgeItemQuality(tile.icon, info.link or info.itemID)
	tile.slot:SetText(settings.slotNames and (slot.short or slot.label) or '')
	tile.crown:SetShown(isWanted)
	tile.crownStroke:SetShown(isWanted)
	tile.upgrade:SetText(settings.upgrades and upgrade and upgrade > 0 and '+' .. upgrade or '')

	local isFaded = settings.fadeOthers and upgrade and upgrade <= 0 and not isWanted
	tile:SetAlpha(isFaded and NO_UPGRADE_ALPHA or 1)
	tile:Show()
end

local function EmptyBox(row)
	local box = CreateFrame('Frame', nil, row)
	box.fill = box:CreateTexture(nil, 'ARTWORK')
	box.fill:SetAllPoints()
	Skin.SquareIcon(box, box.fill, 1)
	return box
end

local function FillEmptyBox(box, size, alpha)
	local card, panel = Skin.PALETTE.card, Skin.PALETTE.panel
	box:SetSize(size, size)
	box.fill:SetColorTexture(unpack(card))
	Skin.SetIconEdgeColor(box.fill, panel[1], panel[2], panel[3])
	box:SetAlpha(alpha)
	box:Show()
end

local function PaintLight(light)
	local panel = Skin.PALETTE.panel
	light:SetColorTexture(panel[1] * HOVER_SHADE, panel[2] * HOVER_SHADE, panel[3] * HOVER_SHADE, panel[4])
end

local function Row(parent)
	local row = CreateFrame('Frame', nil, parent)
	row.light = Painter.Custom(row:CreateTexture(nil, 'BACKGROUND'), PaintLight)
	row.light:SetAllPoints()
	row.light:Hide()
	row.art = row:CreateTexture(nil, 'ARTWORK')
	Skin.SquareIcon(row, row.art, 1)
	row.name = Text(row, 13, 'skinTitle')
	row.name:SetPoint('LEFT', row.art, 'RIGHT', Pixel.Scale(ROW.nameGap), 0)
	row.name:SetWidth(Pixel.Scale(ROW.nameWidth))
	row.tiles, row.boxes = {}, {}
	return row
end

-- the tiles sit on top of the row and eat its OnEnter
local function LightHoveredRow()
	for _, row in ipairs(rows) do row.light:SetShown(row:IsMouseOver()) end
end

local function FillRowHead(row, entry, layout, alpha)
	row.art:SetSize(Pixel.Scale(layout.art), Pixel.Scale(layout.art))
	row.art:SetPoint('LEFT', Pixel.Scale(layout.pad), 0)
	row.art:SetTexture(entry.icon or Premade.FALLBACK_ICON)
	row.art:SetAlpha(alpha)
	row.name:SetText(entry.name)
	row.name:SetAlpha(alpha)
end

-- where the tiles go: how many fit on a line, how far apart, and how high the row gets
local function RowGrid(layout, width, itemCount)
	local settings = Settings()
	local step, lineStep = Pixel.Scale(layout.tile + layout.gap), Pixel.Scale(layout.tile + layout.slot + layout.gap)
	local room = width - Pixel.Scale(ROW.tilesX + layout.pad * 2)
	local perLine = math.max(1, math.floor((room + Pixel.Scale(layout.gap)) / step))
	local cells = math.max(itemCount, settings.emptyBoxes and ROW.emptyBoxes or 0)
	local lines = math.max(1, math.ceil(cells / perLine))

	local reach = settings.slotNames and Pixel.Scale(ROW.slotReach) or 0
	local tilesHeight = (lines - 1) * lineStep + Pixel.Scale(layout.tile)
	local height = math.max(Pixel.Scale(layout.row), tilesHeight + reach + Pixel.Scale(layout.pad * 2))
	if itemCount == 0 then reach = 0 end
	return { cells = cells, perLine = perLine, step = step, lineStep = lineStep, height = height, top = Pixel.Snap((height - tilesHeight - reach) / 2) }
end

local function PlaceCell(cell, index, grid)
	local column, line = (index - 1) % grid.perLine, math.floor((index - 1) / grid.perLine)
	cell:ClearAllPoints()
	cell:SetPoint('TOPLEFT', Pixel.Scale(ROW.tilesX) + column * grid.step, -grid.top - line * grid.lineStep)
end

local function HideFrom(frames, first)
	for index = first, #frames do frames[index]:Hide() end
end

local function PlaceRow(row, entry, items, top, width)
	local layout = Settings().compactRows and LAYOUTS.compact or LAYOUTS.regular
	local grid = RowGrid(layout, width, #items)
	local alpha = #items == 0 and ROW.emptyAlpha or 1
	FillRowHead(row, entry, layout, alpha)

	for index, info in ipairs(items) do
		row.tiles[index] = row.tiles[index] or Tile(row)
		PlaceCell(row.tiles[index], index, grid)
		FillTile(row.tiles[index], info, layout)
	end
	HideFrom(row.tiles, #items + 1)

	local boxCount = grid.cells - #items
	for index = 1, boxCount do
		row.boxes[index] = row.boxes[index] or EmptyBox(row)
		PlaceCell(row.boxes[index], #items + index, grid)
		FillEmptyBox(row.boxes[index], Pixel.Scale(layout.tile), alpha)
	end
	HideFrom(row.boxes, boxCount + 1)

	row:SetPoint('TOPLEFT', 0, -top)
	row:SetSize(width, grid.height)
	row:Show()
	return grid.height
end

local function Header(parent)
	local header = CreateFrame('Frame', nil, parent)
	header.name = Text(header, 12, 'skinTitle')
	header.name:SetPoint('LEFT', Pixel.Scale(HEADER.inset), 0)
	header.rule = Premade.Rule(header)
	header.rule:SetHeight(Pixel.PixelSize(1))
	header.rule:SetPoint('LEFT', header.name, 'RIGHT', Pixel.Scale(HEADER.ruleGap), 0)
	header.rule:SetPoint('RIGHT', Pixel.Scale(-HEADER.inset), 0)
	return header
end

local function PlaceHeader(index, name, top, width)
	headers[index] = headers[index] or Header(window.child)
	local header, height = headers[index], Pixel.Scale(HEADER.height)
	header.name:SetText(name)
	header:SetPoint('TOPLEFT', 0, -top)
	header:SetSize(width, height)
	header:Show()
	return height
end

local function PaintList()
	local child, showsEmpty = window.child, Settings().emptyDungeons
	local width = child:GetWidth()
	local top, rowCount, headerCount, raid = 0, 0, 0, nil
	for _, entry in ipairs(entries) do
		local items = ListedItems(entry)
		if #items > 0 or showsEmpty then
			if entry.raid and entry.raid ~= raid then
				raid = entry.raid
				headerCount = headerCount + 1
				top = top + PlaceHeader(headerCount, raid, top, width)
			end
			rowCount = rowCount + 1
			rows[rowCount] = rows[rowCount] or Row(child)
			top = top + PlaceRow(rows[rowCount], entry, items, top, width)
		end
	end
	HideFrom(rows, rowCount + 1)
	HideFrom(headers, headerCount + 1)
	child:SetHeight(math.max(top, Pixel.PixelSize(1)))
end

local function KeyLevelText(level)
	local weekly, endOfRun = C_MythicPlus.GetRewardLevelForDifficultyLevel(level)
	if endOfRun and endOfRun > 0 then return ('+%d  ·  %d  ·  vault %d'):format(level, endOfRun, weekly) end
	return ('+%d  ·  vault %d'):format(level, weekly)
end

local function SpecText()
	local _, specName = GetSpecializationInfoByID(state.specID)
	local className = C_CreatureInfo.GetClassInfo(state.classID).className
	local text = specName and specName .. ' ' .. className or className
	local color = ClassColor(state.classID)
	return color and color:WrapTextInColorCode(text) or text
end

local function PaintBar()
	local wantedCount = 0
	for _ in pairs(Wanted()) do wantedCount = wantedCount + 1 end
	window.spec.label:SetText(SpecText())
	window.slot.label:SetText(state.slot and SLOT_BY_FILTER[state.slot].label or 'All slots')
	window.level.label:SetText(state.tab == 'raids' and RAID_DIFFICULTIES[state.raidDifficulty].label or KeyLevelText(state.keyLevel))
	window.wanted.label:SetText(wantedCount > 0 and 'Wanted ' .. wantedCount or 'Wanted')
	window.wanted.on = state.wantedOnly
	Skin.PaintToggle(window.wanted)
	window.tabs.Select(state.tab == 'dungeons' and 1 or 2)
end

function Loot.Paint()
	if not window:IsShown() then return end
	ReadEquipped()
	ReadVaultLevel()
	PaintBar()
	PaintList()
	window.empty:SetText((Reader.timer:IsShown() or Reader.stepper:IsShown()) and 'Loading...' or 'No loot found.')
	window.empty:SetShown(#entries == 0)
end

function Loot.Refresh()
	if not window:IsShown() then return end
	Reader.retries = 0
	local cached = Reader.cache[Reader.Key()]
	if not cached then return Reader.Start() end
	if Reader.stepper:IsShown() then Reader.Stop() end
	Reader.timer:Hide()
	entries = cached
	Loot.Paint()
end

local QueuePaint = BUI.Dispatcher.New(Loot.Paint)

local function OnLiveEvent(event)
	if event == 'PLAYER_EQUIPMENT_CHANGED' then return QueuePaint() end
	if event == 'EJ_LOOT_DATA_RECIEVED' and not Reader.stepper:IsShown() and not Reader.IsWaiting() then return end
	Reader.RetrySoon()
end

local function MenuItem(text, key, value, Apply)
	return { text = text, checked = state[key] == value, callback = function()
		state[key] = value
		Apply()
	end }
end

local function OpenMenu(anchor, items)
	Skin.ContextMenu(items, {
		width = math.max(anchor:GetWidth(), Pixel.Scale(160)), anchor = anchor,
		point = 'TOPLEFT', relPt = 'BOTTOMLEFT', offsetY = Pixel.Scale(-2), compact = true,
	})
end

local function OpenSlotMenu(box)
	local items = { MenuItem('All slots', 'slot', nil, Loot.Paint) }
	for _, slot in ipairs(SLOTS) do table.insert(items, MenuItem(slot.label, 'slot', slot.filter, Loot.Paint)) end
	OpenMenu(box, items)
end

local function OpenLevelMenu(box)
	local items = {}
	if state.tab == 'raids' then
		for index, difficulty in ipairs(RAID_DIFFICULTIES) do table.insert(items, MenuItem(difficulty.label, 'raidDifficulty', index, Loot.Refresh)) end
	else
		for _, level in ipairs(KEY_LEVELS) do table.insert(items, MenuItem(KeyLevelText(level), 'keyLevel', level, Loot.Refresh)) end
	end
	OpenMenu(box, items)
end

local function CloseOnClickAway(key, IsInside, Close)
	BUI.Events:Register('GLOBAL_MOUSE_DOWN', key, function()
		if not IsInside() then Close() end
	end)
end

local Picker = {}

function Picker.Panel()
	local panel = CreateFrame('Frame', nil, window, 'BackdropTemplate')
	panel:SetFrameLevel(window:GetFrameLevel() + PICKER.lift)
	Skin.PaintBackdrop(panel, Skin.PALETTE.panel)
	panel:EnableMouse(true)
	panel:Hide()
	panel.rows = {}
	return panel
end

function Picker.AddRow(panel, width)
	local row = CreateFrame('Button', nil, panel)
	row:SetSize(Pixel.Scale(width - PICKER.pad * 2), Pixel.Scale(PICKER.row))
	row:SetPoint('TOPLEFT', Pixel.Scale(PICKER.pad), -Pixel.Scale(PICKER.pad + #panel.rows * PICKER.row))
	row.light = row:CreateTexture(nil, 'BACKGROUND')
	row.light:SetAllPoints()
	row.light:SetColorTexture(1, 1, 1, Premade.ALPHA.lit)
	row.light:Hide()
	row.text = Text(row, 11, 'skinText', nil, BodyFont())
	row.text:SetPoint('LEFT', Pixel.Scale(8), 0)
	row:SetScript('OnLeave', function()
		if row ~= Picker.active then row.light:Hide() end
	end)
	table.insert(panel.rows, row)
	return row
end

function Picker.SizePanel(panel, width, rowCount)
	panel:SetSize(Pixel.Scale(width), Pixel.Scale(PICKER.pad * 2 + rowCount * PICKER.row))
end

function Picker.PickSpec(row)
	state.classID, state.specID = row.classID, row.specID
	Picker.Close()
	Loot.Refresh()
end

function Picker.AddSpecRow()
	local row = Picker.AddRow(Picker.specs, PICKER.specWidth)
	row.tick = row:CreateTexture(nil, 'OVERLAY')
	row.tick:SetSize(Pixel.Scale(PICKER.tick), Pixel.Scale(PICKER.tick))
	row.tick:SetPoint('RIGHT', Pixel.Scale(-8), 0)
	BUILib.Widget.SetGlyph(row.tick, BUILib.GetLibMedia('check'))
	row:SetScript('OnEnter', function() row.light:Show() end)
	row:SetScript('OnClick', Picker.PickSpec)
	return row
end

function Picker.FillSpecRow(index, classID, specID, name)
	local row = Picker.specs.rows[index] or Picker.AddSpecRow()
	row.classID, row.specID = classID, specID
	row.text:SetText(name)
	local color = specID ~= 0 and ClassColor(classID)
	if color then
		row.text:SetTextColor(color:GetRGB())
	else
		Painter.Text(row.text, 'skinText')
	end
	row.tick:SetVertexColor(Premade.Look.Lifted())
	row.tick:SetShown(state.classID == classID and state.specID == specID)
	row:Show()
end

function Picker.ShowSpecs(classRow)
	if Picker.active and Picker.active ~= classRow then Picker.active.light:Hide() end
	Picker.active = classRow
	classRow.light:Show()

	local specs, classID = Picker.specs, classRow.classID
	local specCount = C_SpecializationInfo.GetNumSpecializationsForClassID(classID)
	Picker.FillSpecRow(1, classID, 0, 'All specs')
	for index = 1, specCount do
		local specID, specName = C_SpecializationInfo.GetSpecializationInfo(index, false, false, nil, nil, nil, classID)
		Picker.FillSpecRow(index + 1, classID, specID, specName)
	end
	HideFrom(specs.rows, specCount + 2)
	Picker.SizePanel(specs, PICKER.specWidth, specCount + 1)
	specs:ClearAllPoints()
	specs:SetPoint('TOPLEFT', classRow, 'TOPRIGHT', Pixel.Scale(PICKER.pad + 2), Pixel.Scale(PICKER.pad))
	specs:Show()
end

function Picker.Build()
	local classes = Picker.Panel()
	Picker.classes, Picker.specs = classes, Picker.Panel()
	classes:SetPoint('TOPLEFT', window.spec, 'BOTTOMLEFT', 0, -Pixel.Scale(2))

	local infos = {}
	for classIndex = 1, GetNumClasses() do
		local info = C_CreatureInfo.GetClassInfo(classIndex)
		if info then table.insert(infos, info) end
	end
	table.sort(infos, function(left, right) return left.className < right.className end)
	for _, info in ipairs(infos) do
		local row = Picker.AddRow(classes, PICKER.classWidth)
		row.classID = info.classID
		row.text:SetText(info.className)
		local color = ClassColor(info.classID)
		if color then row.text:SetTextColor(color:GetRGB()) end
		Skin.TipArrow(row, false, math.pi / 2)
		row:SetScript('OnEnter', Picker.ShowSpecs)
		row:SetScript('OnClick', Picker.ShowSpecs)
	end
	Picker.SizePanel(classes, PICKER.classWidth, #classes.rows)
end

function Picker.IsInside()
	return Picker.classes:IsMouseOver() or Picker.specs:IsMouseOver() or window.spec:IsMouseOver()
end

function Picker.Close()
	BUI.Events:Unregister('GLOBAL_MOUSE_DOWN', OWNER .. '.Picker')
	if not Picker.classes then return end
	Picker.classes:Hide()
	Picker.specs:Hide()
end

function Picker.Toggle()
	if not Picker.classes then Picker.Build() end
	if Picker.classes:IsShown() then return Picker.Close() end
	Picker.classes:Show()
	for _, row in ipairs(Picker.classes.rows) do
		if row.classID == state.classID then Picker.ShowSpecs(row) end
	end
	CloseOnClickAway(OWNER .. '.Picker', Picker.IsInside, Picker.Close)
end

local Options = {}

local function RefreshOptions(check)
	check:GetParent():Refresh()
end

function Options.IsOn(check)
	return Settings()[check.item.key]
end

function Options.Flip(check)
	local settings, key = Settings(), check.item.key
	settings[key] = not settings[key]
	Loot.Paint()
	RefreshOptions(check)
end

function Options.IsOthersPicked(check)
	local settings = Settings()
	return check.item.key == (settings.upgradesOnly and 'hide' or settings.fadeOthers and 'fade' or 'show')
end

function Options.PickOthers(check)
	local settings = Settings()
	settings.upgradesOnly = check.item.key == 'hide'
	settings.fadeOthers = check.item.key == 'fade'
	Loot.Paint()
	RefreshOptions(check)
end

function Options.IsRowsPicked(check)
	return Settings().compactRows == check.item.compact
end

function Options.PickRows(check)
	Settings().compactRows = check.item.compact
	Loot.Paint()
	RefreshOptions(check)
end

function Options.IsButtonOn(check)
	if check.item.key == 'premadeLink' then return Settings().premadeLink end
	return not BUI.GetDB().general.lootButton.hide
end

function Options.FlipButton(check)
	if check.item.key == 'premadeLink' then
		Settings().premadeLink = not Settings().premadeLink
		Premade.Strip.PlaceLootLink()
	else
		local saved = BUI.GetDB().general.lootButton
		saved.hide = not saved.hide
		if saved.hide then LibDBIcon:Hide(BUTTON_NAME) else LibDBIcon:Show(BUTTON_NAME) end
		BUI.AddonButtons.Refresh()
	end
	RefreshOptions(check)
end

Premade.Panel.SECTIONS.loot = {
	{
		title = 'Show', column = 1, onClick = Options.Flip, isOn = Options.IsOn,
		items = {
			{ key = 'slotNames', label = 'Slot names' },
			{ key = 'upgrades', label = 'Item level gain' },
			{ key = 'emptyBoxes', label = 'Empty boxes' },
			{ key = 'emptyDungeons', label = 'Empty dungeons' },
		},
	},
	{
		title = 'Not an upgrade', column = 2, onClick = Options.PickOthers, isOn = Options.IsOthersPicked,
		items = { { key = 'show', label = 'Show' }, { key = 'fade', label = 'Fade' }, { key = 'hide', label = 'Hide' } },
	},
	{
		title = 'Rows', column = 3, onClick = Options.PickRows, isOn = Options.IsRowsPicked,
		items = { { label = 'Regular', compact = false }, { label = 'Compact', compact = true } },
	},
	{
		title = 'Buttons', column = 4, onClick = Options.FlipButton, isOn = Options.IsButtonOn,
		items = { { key = 'minimap', label = 'Minimap' }, { key = 'premadeLink', label = 'Premade Groups' } },
	},
}

function Options.IsInside()
	return Options.panel:IsMouseOver() or window.cog:IsMouseOver()
end

function Options.Close()
	BUI.Events:Unregister('GLOBAL_MOUSE_DOWN', OWNER .. '.Options')
	if Options.panel then Options.panel:Hide() end
end

function Options.Toggle()
	Options.panel = Options.panel or Premade.Panel.BuildFilters('loot', window)
	if Options.panel:IsShown() then return Options.Close() end
	Options.panel:ClearAllPoints()
	Options.panel:SetPoint('TOPRIGHT', window.cog, 'BOTTOMRIGHT', 0, -Pixel.Scale(4))
	Options.panel:Refresh()
	Options.panel:Show()
	CloseOnClickAway(OWNER .. '.Options', Options.IsInside, Options.Close)
end

local function UseBodyFont(label)
	Pixel.ApplyFont(label, 11, BodyFont(), '')
end

local function DropBox(width, OnClick)
	local box = Skin.SmallButton(window, width, BUTTON_HEIGHT, '')
	local label = box.label
	UseBodyFont(label)
	label:ClearAllPoints()
	label:SetPoint('LEFT', Pixel.Scale(10), 0)
	label:SetPoint('RIGHT', Pixel.Scale(-22), 0)
	label:SetJustifyH('LEFT')
	label:SetWordWrap(false)
	Skin.TipArrow(box)
	box:SetScript('OnClick', OnClick)
	return box
end

local function WantedToggle()
	local toggle = Skin.ToggleButton(window, WINDOW.wanted, BUTTON_HEIGHT, 'Wanted')
	UseBodyFont(toggle.label)
	toggle.label:ClearAllPoints()
	toggle.label:SetPoint('CENTER', Pixel.Scale(CROWN.size / 2 + 2), 0)
	Crown(toggle, CROWN.size):SetPoint('RIGHT', toggle.label, 'LEFT', Pixel.Scale(-4), 0)
	toggle:SetScript('OnClick', function()
		state.wantedOnly = not state.wantedOnly
		Loot.Paint()
	end)
	return toggle
end

local function Tabs()
	local tabs = Skin.Segments(window, WINDOW.tab * 2, BUTTON_HEIGHT, { 'Dungeons', 'Raids' }, function(index)
		state.tab = index == 1 and 'dungeons' or 'raids'
		window.scroll:SetVerticalScroll(0)
		Loot.Refresh()
	end)
	for _, segment in ipairs(tabs.segments) do UseBodyFont(segment.label) end
	return tabs
end

local function BuildBar(top)
	local gap = Pixel.Scale(WINDOW.gap)
	window.spec = DropBox(WINDOW.spec, Picker.Toggle)
	window.spec:SetPoint('TOPLEFT', Pixel.Scale(WINDOW.edge), top)
	window.slot = DropBox(WINDOW.slot, OpenSlotMenu)
	window.slot:SetPoint('LEFT', window.spec, 'RIGHT', gap, 0)
	window.level = DropBox(WINDOW.keyLevel, OpenLevelMenu)
	window.level:SetPoint('LEFT', window.slot, 'RIGHT', gap, 0)
	window.wanted = WantedToggle()
	window.wanted:SetPoint('LEFT', window.level, 'RIGHT', gap, 0)
	window.tabs = Tabs()
	window.tabs:SetPoint('TOPRIGHT', Pixel.Scale(-WINDOW.edge), top)
end

local function BuildList(top)
	local area = CreateFrame('Frame', nil, window)
	area:SetPoint('TOPLEFT', Pixel.Scale(WINDOW.edge - 8), top)
	area:SetPoint('BOTTOMRIGHT', Pixel.Scale(8 - WINDOW.edge), Pixel.Scale(WINDOW.footer))
	window.scroll, window.child = Skin.CreateScrollArea(area, LAYOUTS.regular.row, 8)
	window.child:HookScript('OnSizeChanged', QueuePaint)
	window.child:SetScript('OnUpdate', LightHoveredRow)
	window.empty = Skin.CreateEmptyText(window, area)
end

local function BuildGuideButton()
	local guide = Skin.SmallButton(window, WINDOW.guide, BUTTON_HEIGHT, 'Adventure Guide')
	UseBodyFont(guide.label)
	guide:SetPoint('BOTTOMRIGHT', Pixel.Scale(-WINDOW.edge), Pixel.Scale(WINDOW.edge))
	guide:SetScript('OnClick', function() ToggleEncounterJournal() end)
end

-- Alt+Z hides us too, so everything starts here and not in Open
local function OnShow()
	for _, event in ipairs(LIVE_EVENTS) do BUI.Events:Register(event, OWNER, OnLiveEvent) end
	C_MythicPlus.RequestMapInfo()
	Loot.Refresh()
	Loot.Paint()
end

local function OnHide()
	BUI.Events:UnregisterAll(OWNER)
	Picker.Close()
	Options.Close()
	if Reader.stepper:IsShown() then Reader.Stop() end
	Reader.timer:Hide()
end

local function Build()
	window = Skin.CreatePanelWindow('Mythic+ loot', Loot.Close)
	window:SetSize(Pixel.Scale(WINDOW.width), Pixel.Scale(WINDOW.height))
	window:SetFrameStrata('FULLSCREEN_DIALOG')
	window:SetFrameLevel(WINDOW.level)
	Skin.MakeDraggable(window, 'mythicLoot', 'CENTER', 0, 0)
	_G.BUI_MythicLoot = window
	table.insert(UISpecialFrames, 'BUI_MythicLoot')

	window.cog = BUILib.Controls.Icon(window.titleBar, {
		icon = 'cog', size = 20, iconScale = 0.7, idleColor = { Painter.Color('skinLabel') },
		tooltip = 'Options', onClick = Options.Toggle,
	}).frame
	window.cog:SetPoint('RIGHT', window.titleBar.closeBtn.frame, 'LEFT', Pixel.Scale(-6), 0)

	local barTop = -Pixel.Scale(WINDOW.title + WINDOW.barGap)
	BuildBar(barTop)
	BuildList(barTop - Pixel.Scale(BUTTON_HEIGHT + WINDOW.listGap - 8))
	BuildGuideButton()
	window:HookScript('OnShow', OnShow)
	window:HookScript('OnHide', OnHide)
end

function Loot.Open()
	if not window then Build() end
	if not state.classID then state.classID, state.specID = PlayerSpec() end
	window:Show()
	window:Raise()
end

function Loot.Close()
	window:Hide()
end

function Loot.Toggle()
	if window and window:IsShown() then
		Loot.Close()
	else
		Loot.Open()
	end
end

local launcher = LibStub('LibDataBroker-1.1'):NewDataObject(BUTTON_NAME, {
	type = 'launcher',
	text = 'Mythic+ loot',
	icon = BUI.C.MEDIA_PATH .. 'crown_32',
	OnClick = function(_, button)
		if button == 'LeftButton' then Loot.Toggle() end
	end,
	OnTooltipShow = function(tooltip)
		tooltip:AddLine('Mythic+ loot', 1, 1, 1)
		tooltip:AddLine('Click to open. /bui ml opens it too.', 0.7, 0.7, 0.7)
	end,
})
BUI.Events:OnLogin('MythicLoot.Button', function()
	LibDBIcon:Register(BUTTON_NAME, launcher, BUI.GetDB().general.lootButton)
end)

-- same as the settings button, a new profile brings its own
function Loot.RefreshButton()
	LibDBIcon:Refresh(BUTTON_NAME, BUI.GetDB().general.lootButton)
end
