local _, BUI = ...

local Premade = BUI.Premade
local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local LibDataBroker = LibStub('LibDataBroker-1.1')
local LibDBIcon = LibStub('LibDBIcon-1.0')

local Text, Look, BESIDE, Strip = Premade.Text, Premade.Look, Premade.BESIDE, Premade.Strip
local BUTTON_H = Premade.BUTTON_H

local OWNER = 'Skinning.MythicLoot'
local WINDOW = {
	width = 780, height = 600, level = 400, edge = 12, titleH = 36, barGap = 10, listGap = 10, footerH = 46,
	nameGap = 10, nameW = 196, tileX = 252, headerH = 28, headerInset = 6, ruleGap = 8, slotReach = 8,
	specW = 160, slotW = 110, levelW = 170, wantedW = 90, tabW = 84, gap = 6, crown = 16, crownStroke = 3, cells = 6, bandsW = 170,
}
local LAYOUTS = {
	regular = { rowH = 58, rowPad = 6, art = 30, tile = 32, tileGap = 6, slotH = 12, upgradeSize = 13 },
	compact = { rowH = 48, rowPad = 3, art = 26, tile = 30, tileGap = 4, slotH = 11, upgradeSize = 12 },
}
local KEY_LEVELS = { 2, 3, 4, 5, 6, 7, 8, 9, 10 }
local RAID_FILTER = bit.bor(Enum.LFGListFilter.Recommended, Enum.LFGListFilter.PvE)
local TOOLTIP_GAP = 4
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
local CROWN_SMALL = BUI.C.MEDIA_PATH .. 'crown_16'
local CROWN_LARGE = BUI.C.MEDIA_PATH .. 'crown_32'
local function Crown(texture)
	texture:SetTexture(CROWN_SMALL)
end
local KEYSTONE_ICON = 'Interface\\Icons\\INV_Relics_Hourglass'
local EMPTY_ALPHA = 0.4
local SAME_ALPHA = 0.45
local LIVE_EVENTS = { 'EJ_LOOT_DATA_RECIEVED', 'CHALLENGE_MODE_MAPS_UPDATE', 'PLAYER_EQUIPMENT_CHANGED' }

local Loot = {}
BUI.MythicLoot = Loot

local Journal = {}
local window
local rows, headers, entries, equipped = {}, {}, {}, {}
local state = { tab = 'dungeons', slot = nil, keyLevel = 10, raidDifficulty = 3, wantedOnly = false }
Loot.SLOT_BY_FILTER = {}
for _, slot in ipairs(SLOTS) do Loot.SLOT_BY_FILTER[slot.filter] = slot end

local function DescriptionFont()
	return BUI.ThemeFontPath('body')
end

local function Settings()
	return BUI.GetDB().mythicLoot
end

local function Layout()
	if Settings().compactRows then return LAYOUTS.compact end
	return LAYOUTS.regular
end

local Bands = {
	gap = 4,
	strong = 1.7,
	shade = {},
	list = {
		{ key = 'faint', label = 'Faint bands' },
		{ key = 'lines', label = 'Thin lines' },
		{ key = 'strong', label = 'Strong bands' },
		{ key = 'boxes', label = 'Row boxes' },
		{ key = 'none', label = 'No bands' },
	},
}

function Bands.Picked()
	return Settings().rowBand or 'none'
end

function Bands.Label()
	local picked = Bands.Picked()
	for _, band in ipairs(Bands.list) do
		if band.key == picked then return 'Rows: ' .. band.label end
	end
	return 'Rows'
end

function Bands.Gap()
	if Bands.Picked() == 'boxes' then return Pixel.Scale(Bands.gap) end
	return 0
end

function Bands.Fill(row, colour, alpha, inset)
	row.fill:ClearAllPoints()
	row.fill:SetPoint('TOPLEFT', inset, -inset)
	row.fill:SetPoint('BOTTOMRIGHT', -inset, inset)
	row.fill:SetColorTexture(colour[1], colour[2], colour[3], alpha)
end

function Bands.PaintRow(row, striped)
	local band = Bands.Picked()
	local panel, card, edge = Skin.PALETTE.panel, Skin.PALETTE.card, Skin.PALETTE.edge
	row.rim:SetShown(band == 'boxes')
	row.line:SetShown(band == 'lines')
	row.lit = nil
	if band == 'boxes' then
		row.rim:SetColorTexture(edge[1], edge[2], edge[3], edge[4])
		Bands.Fill(row, card, card[4], Pixel.PixelSize(1))
	elseif band == 'strong' then
		Bands.Fill(row, Look.Shade(Bands.shade, Bands.strong), striped and panel[4] or 0, 0)
	elseif band == 'faint' then
		Bands.Fill(row, Look.Shade(Bands.shade, BESIDE.stripe), striped and panel[4] or 0, 0)
	else
		Bands.Fill(row, panel, 0, 0)
	end
end

function Bands.PaintBlank(blank)
	local panel, card, edge = Skin.PALETTE.panel, Skin.PALETTE.card, Skin.PALETTE.edge
	if Bands.Picked() == 'boxes' then
		blank.fill:SetColorTexture(panel[1], panel[2], panel[3], panel[4])
		Skin.SetIconEdgeColor(blank.fill, edge[1], edge[2], edge[3])
	else
		blank.fill:SetColorTexture(card[1], card[2], card[3], card[4])
		Skin.SetIconEdgeColor(blank.fill, panel[1], panel[2], panel[3])
	end
end

function Bands.Hover()
	local hover = Look.Shade(Bands.shade, Bands.strong)
	for _, row in ipairs(rows) do
		local lit = row:IsShown() and row:IsMouseOver()
		if lit ~= row.lit then
			row.lit = lit
			row.fill:SetColorTexture(hover[1], hover[2], hover[3], lit and hover[4] or 0)
		end
	end
end

function Bands.Watch()
	window.child:SetScript('OnUpdate', Bands.Picked() == 'none' and Bands.Hover or nil)
end

local function Wanted()
	local char = BUI.db.char
	if not char.lootWanted then char.lootWanted = {} end
	return char.lootWanted
end

local function CountWanted()
	local count = 0
	for _ in pairs(Wanted()) do count = count + 1 end
	return count
end

local function PlayerSpec()
	local _, _, classID = UnitClass('player')
	local index = C_SpecializationInfo.GetSpecialization()
	local specID = index and C_SpecializationInfo.GetSpecializationInfo(index)
	return classID, specID or 0
end

local function ClassColour(classID)
	local info = C_CreatureInfo.GetClassInfo(classID)
	return info and C_ClassColor.GetClassColor(info.classFile)
end

local function SpecOfClass(classID, index)
	local specID, specName = C_SpecializationInfo.GetSpecializationInfo(index, false, false, nil, nil, nil, classID)
	return specID, specName
end

function Journal.Save()
	local classID, specID = EJ_GetLootFilter()
	return { classID = classID, specID = specID, slot = C_EncounterJournal.GetSlotFilter(), difficulty = EJ_GetDifficulty(), tier = EJ_GetCurrentTier() }
end

Journal.GUIDE_EVENTS = { 'EJ_DIFFICULTY_UPDATE', 'EJ_LOOT_DATA_RECIEVED' }

function Journal.HoldGuide(held)
	local guide = EncounterJournal
	if not guide then return end
	for _, event in ipairs(Journal.GUIDE_EVENTS) do
		if held then
			guide:UnregisterEvent(event)
		else
			guide:RegisterEvent(event)
		end
	end
end

function Journal.Restore(saved)
	EJ_SetLootFilter(saved.classID, saved.specID)
	C_EncounterJournal.SetSlotFilter(saved.slot)
	EJ_SelectTier(saved.tier)
	local guide = EncounterJournal
	if guide and guide.instanceID then EJ_SelectInstance(guide.instanceID) end
	if saved.difficulty and EJ_IsValidInstanceDifficulty(saved.difficulty) then EJ_SetDifficulty(saved.difficulty) end
end

Journal.listed = {}

function Journal.ScanTiers(isRaid)
	local scan = { byMap = {}, byName = {} }
	for tier = EJ_GetNumTiers(), 1, -1 do
		EJ_SelectTier(tier)
		local index = 1
		local instanceID, name, _, _, _, _, _, _, _, _, instanceMapID = EJ_GetInstanceByIndex(index, isRaid)
		while instanceID do
			local entry = { instanceID = instanceID, tier = tier }
			if instanceMapID and not scan.byMap[instanceMapID] then scan.byMap[instanceMapID] = entry end
			if name and not scan.byName[name] then scan.byName[name] = entry end
			index = index + 1
			instanceID, name, _, _, _, _, _, _, _, _, instanceMapID = EJ_GetInstanceByIndex(index, isRaid)
		end
	end
	return scan
end

function Journal.Listed(instanceMapID, isRaid, name)
	local scan = Journal.listed[isRaid]
	if not scan then
		scan = Journal.ScanTiers(isRaid)
		if next(scan.byMap) then Journal.listed[isRaid] = scan end
	end
	local entry = scan.byMap[instanceMapID]
	local named = name and scan.byName[name]
	if named and (not entry or named.tier > entry.tier) then entry = named end
	if entry then return entry.instanceID, entry.tier end
	if not instanceMapID then return end
	return C_EncounterJournal.GetInstanceForGameMap(instanceMapID)
end

function Journal.Select(target)
	if target.tier then EJ_SelectTier(target.tier) end
	EJ_SelectInstance(target.instanceID)
	EJ_SetDifficulty(target.difficulty)
	if target.keyLevel then C_EncounterJournal.SetPreviewMythicPlusLevel(target.keyLevel) end
end

function Journal.ReadSelected(target)
	local season = C_SeasonInfo.GetCurrentDisplaySeasonID()
	local loot, missing, foreign = {}, {}, 0
	local count = EJ_GetNumLoot()
	for index = 1, count do
		local info = C_EncounterJournal.GetLootInfoByIndex(index)
		local owner = info.encounterID and select(6, EJ_GetEncounterInfo(info.encounterID))
		local inSeason = not info.displaySeasonID or not season or season == 0 or info.displaySeasonID == season
		local gear = info.filterType and Loot.SLOT_BY_FILTER[info.filterType] ~= nil
		if owner and owner ~= target.instanceID then
			foreign = foreign + 1
		elseif not info.name then
			if info.itemID then missing[#missing + 1] = info.itemID end
		elseif info.itemID and inSeason and gear then
			loot[#loot + 1] = info
		end
	end
	local ready = count > 0 and (foreign == 0 or #loot > 0)
	return loot, ready, missing
end

function Journal.Dungeons()
	local dungeons = {}
	for _, mapID in ipairs(C_ChallengeMode.GetMapTable()) do
		local name, _, _, texture, _, instanceMapID = C_ChallengeMode.GetMapUIInfo(mapID)
		local instanceID, tier = Journal.Listed(instanceMapID, false, name)
		if instanceID then
			local _, _, _, _, _, buttonImage = EJ_GetInstanceInfo(instanceID)
			dungeons[#dungeons + 1] = { mapID = mapID, name = name, icon = texture or buttonImage, instanceID = instanceID, tier = tier }
		end
	end
	table.sort(dungeons, function(left, right) return left.name < right.name end)
	return dungeons
end

function Journal.Raids()
	local current, recommended, seen = {}, {}, {}
	local category = Premade.RAID_CATEGORY
	for _, groupID in ipairs(C_LFGList.GetAvailableActivityGroups(category, RAID_FILTER)) do
		for _, activityID in ipairs(C_LFGList.GetAvailableActivities(category, groupID, RAID_FILTER)) do
			local info = C_LFGList.GetActivityInfoTable(activityID)
			local instanceID, tier
			if info then instanceID, tier = Journal.Listed(info.mapID, true) end
			if instanceID and not seen[instanceID] then
				seen[instanceID] = true
				local raid = { instanceID = instanceID, tier = tier, name = EJ_GetInstanceInfo(instanceID) }
				recommended[#recommended + 1] = raid
				if info.isCurrentRaidActivity then current[#current + 1] = raid end
			end
		end
	end
	if #current > 0 then return current end
	return recommended
end

function Journal.Bosses(raid)
	EJ_SelectInstance(raid.instanceID)
	local bosses = {}
	local index = 1
	local name, _, encounterID = EJ_GetEncounterInfoByIndex(index, raid.instanceID)
	while encounterID do
		local _, _, _, _, portrait = EJ_GetCreatureInfo(1, encounterID)
		bosses[#bosses + 1] = { name = name, raid = raid.name, icon = portrait, encounterID = encounterID }
		index = index + 1
		name, _, encounterID = EJ_GetEncounterInfoByIndex(index, raid.instanceID)
	end
	return bosses
end

local Reader = {
	frame = CreateFrame('Frame'), settle = CreateFrame('Frame'),
	MAX_WAITS = 15, MAX_FOLLOW_UPS = 3, QUIET = 0.4,
	followUps = 0, missing = {}, unread = {}, gaveUp = {}, cache = {},
}
Reader.frame:Hide()
Reader.settle:Hide()

function Reader.Targets()
	local targets, list = {}, {}
	if state.tab == 'dungeons' then
		local dungeons = Journal.Dungeons()
		for _, dungeon in ipairs(dungeons) do
			dungeon.items = {}
			dungeon.keyLinks = {}
			list[#list + 1] = dungeon
			targets[#targets + 1] = { pass = 'list', row = dungeon, instanceID = dungeon.instanceID, tier = dungeon.tier, difficulty = DifficultyUtil.ID.DungeonMythic }
		end
		for _, dungeon in ipairs(dungeons) do
			targets[#targets + 1] = { pass = 'key', row = dungeon, instanceID = dungeon.instanceID, tier = dungeon.tier, difficulty = DifficultyUtil.ID.DungeonChallenge, keyLevel = state.keyLevel }
		end
		return targets, list
	end
	for _, raid in ipairs(Journal.Raids()) do
		raid.pass = 'raid'
		raid.difficulty = RAID_DIFFICULTIES[state.raidDifficulty].id
		raid.bosses = Journal.Bosses(raid)
		targets[#targets + 1] = raid
		for _, boss in ipairs(raid.bosses) do
			boss.items = {}
			list[#list + 1] = boss
		end
	end
	return targets, list
end

function Reader.Settle()
	Reader.quiet = Reader.QUIET
	Reader.settle:Show()
end

function Reader.AnyOpen(keys)
	for key in pairs(keys) do
		if not Reader.gaveUp[key] then return true end
	end
	return false
end

function Reader.Waiting()
	return Reader.AnyOpen(Reader.missing) or Reader.AnyOpen(Reader.unread)
end

function Reader.Stop()
	Reader.frame:Hide()
	Journal.HoldGuide(false)
	if Reader.saved then Journal.Restore(Reader.saved) end
	Reader.saved = nil
end

function Reader.ItemTail(link)
	return link and link:match('item:%d+:([^|]+)')
end

function Reader.LearnKeyTail(keyTails, tail, keyTail)
	if not tail or not keyTail then return end
	if keyTails[tail] == nil then
		keyTails[tail] = keyTail
	elseif keyTails[tail] ~= keyTail then
		keyTails[tail] = false
	end
end

function Reader.UseKeyLinks(list)
	local keyTails = {}
	for _, row in ipairs(list) do
		local keyLinks = row.keyLinks or {}
		for _, info in ipairs(row.items) do
			local keyLink = keyLinks[info.itemID]
			if keyLink then
				Reader.LearnKeyTail(keyTails, Reader.ItemTail(info.link), Reader.ItemTail(keyLink))
				info.link = keyLink
				info.keyed = true
			end
		end
	end
	for _, row in ipairs(list) do
		for _, info in ipairs(row.items) do
			local tail = not info.keyed and Reader.ItemTail(info.link)
			local keyTail = tail and keyTails[tail]
			if keyTail then
				info.link = info.link:gsub('item:%d+:[^|]+', 'item:' .. info.itemID .. ':' .. keyTail)
				info.keyed = true
			end
		end
	end
end

function Reader.Finish()
	Reader.Stop()
	Reader.UseKeyLinks(Reader.list)
	local itemsLoading = Reader.AnyOpen(Reader.missing)
	local retry = Reader.Waiting() and Reader.followUps < Reader.MAX_FOLLOW_UPS
	if retry then
		Reader.Settle()
	else
		Reader.cache[Reader.readKey] = Reader.list
		for key in pairs(Reader.missing) do Reader.gaveUp[key] = true end
		for key in pairs(Reader.unread) do Reader.gaveUp[key] = true end
	end
	if retry and itemsLoading then
		entries = {}
	else
		entries = Reader.list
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

function Reader.Keep(target, loot)
	if target.pass == 'list' then
		target.row.items = loot
		return
	end
	if target.pass == 'key' then
		for _, info in ipairs(loot) do target.row.keyLinks[info.itemID] = info.link end
		return
	end
	for _, boss in ipairs(target.bosses) do
		for _, info in ipairs(loot) do
			if info.encounterID == boss.encounterID then boss.items[#boss.items + 1] = info end
		end
	end
end

function Reader.Step()
	local target = Reader.targets[Reader.index]
	local key = 'instance:' .. target.instanceID .. ':' .. target.difficulty
	local loot, ready, missing = Journal.ReadSelected(target)
	local patience = Reader.gaveUp[key] and 0 or Reader.MAX_WAITS
	if not ready and Reader.waits < patience then
		Reader.waits = Reader.waits + 1
		return
	end
	if ready then
		Reader.gaveUp[key] = nil
		for _, itemID in ipairs(missing) do Reader.missing['item:' .. itemID] = true end
	else
		Reader.unread[key] = true
		loot = {}
	end
	Reader.Keep(target, loot)
	Reader.Next()
end
Reader.frame:SetScript('OnUpdate', Reader.Step)

function Reader.Key()
	local level = state.tab == 'dungeons' and state.keyLevel or state.raidDifficulty
	return table.concat({ state.tab, state.classID or 0, state.specID or 0, level }, ':')
end

function Reader.Start()
	Reader.readKey = Reader.Key()
	Reader.saved = Reader.saved or Journal.Save()
	Journal.HoldGuide(true)
	EJ_SetLootFilter(state.classID, state.specID)
	C_EncounterJournal.ResetSlotFilter()
	Reader.targets, Reader.list = Reader.Targets()
	Reader.index = 0
	wipe(Reader.missing)
	wipe(Reader.unread)
	Reader.frame:Show()
	Reader.Next()
end

function Reader.FollowUp()
	if not window or not window:IsShown() then return end
	if Reader.followUps >= Reader.MAX_FOLLOW_UPS then return end
	Reader.followUps = Reader.followUps + 1
	Reader.Start()
end

function Reader.WaitQuiet(_, elapsed)
	Reader.quiet = Reader.quiet - elapsed
	if Reader.quiet > 0 or Reader.frame:IsShown() then return end
	Reader.settle:Hide()
	Reader.FollowUp()
end
Reader.settle:SetScript('OnUpdate', Reader.WaitQuiet)

local function EquippedLevels()
	wipe(equipped)
	for _, slot in ipairs(SLOTS) do
		local lowest
		for _, inventorySlot in ipairs(slot.inventory) do
			local link = GetInventoryItemLink('player', inventorySlot)
			local level = link and C_Item.GetDetailedItemLevelInfo(link) or 0
			if not lowest or level < lowest then lowest = level end
		end
		equipped[slot.filter] = lowest or 0
	end
end

local function VaultLevel()
	if state.tab ~= 'dungeons' then return nil end
	local weekly = C_MythicPlus.GetRewardLevelForDifficultyLevel(state.keyLevel)
	if weekly and weekly > 0 then return weekly end
	return nil
end

local function UpgradeOf(info)
	local level = Loot.vaultLevel or (info.link and C_Item.GetDetailedItemLevelInfo(info.link))
	local yours = equipped[info.filterType]
	if not level or not yours then return nil end
	return level - yours, yours, level
end

local function Shown(info)
	if state.slot and info.filterType ~= state.slot then return false end
	local wanted = Wanted()[info.itemID] == true
	if state.wantedOnly and not wanted then return false end
	if Settings().upgradesOnly and not wanted then
		local upgrade = UpgradeOf(info)
		if upgrade and upgrade <= 0 then return false end
	end
	return true
end

local function PlaceTooltip(tile)
	local scale = window:GetEffectiveScale()
	local ratio = scale / GameTooltip:GetEffectiveScale()
	local roomLeft = window:GetLeft() * scale
	local roomRight = UIParent:GetRight() * UIParent:GetEffectiveScale() - window:GetRight() * scale
	local up = tile:GetHeight() * ratio
	if roomRight >= roomLeft then
		local across = (window:GetRight() - tile:GetRight()) * ratio + TOOLTIP_GAP
		GameTooltip:SetOwner(tile, 'ANCHOR_BOTTOMRIGHT', across, up)
	else
		local across = (window:GetLeft() - tile:GetLeft()) * ratio - TOOLTIP_GAP
		GameTooltip:SetOwner(tile, 'ANCHOR_BOTTOMLEFT', across, up)
	end
end

local function TileEnter(tile)
	local info = tile.info
	PlaceTooltip(tile)
	if info.link then GameTooltip:SetHyperlink(info.link) else GameTooltip:SetItemByID(info.itemID) end
	local boss = info.encounterID and EJ_GetEncounterInfo(info.encounterID)
	if boss then GameTooltip:AddLine('Drops from ' .. boss, NORMAL_FONT_COLOR:GetRGB()) end
	if Loot.vaultLevel then GameTooltip:AddLine(('Vault item level %d'):format(Loot.vaultLevel), NORMAL_FONT_COLOR:GetRGB()) end
	local upgrade, yours = UpgradeOf(info)
	if upgrade and upgrade > 0 then
		GameTooltip:AddLine(('%d item levels over yours (%d)'):format(upgrade, yours), GREEN_FONT_COLOR:GetRGB())
	elseif upgrade then
		GameTooltip:AddLine(('Not better than yours (%d)'):format(yours), GRAY_FONT_COLOR:GetRGB())
	end
	GameTooltip:AddLine(Wanted()[info.itemID] and 'Wanted. Click to unmark.' or 'Click to mark it wanted.', GRAY_FONT_COLOR:GetRGB())
	GameTooltip:Show()
end

local function TileClick(tile)
	local info = tile.info
	if IsModifiedClick() and info.link then
		HandleModifiedItemClick(info.link)
		return
	end
	local wanted = Wanted()
	wanted[info.itemID] = not wanted[info.itemID] or nil
	Loot.Paint()
	if tile:IsMouseOver() then TileEnter(tile) end
end

local function NewTile(row)
	local tile = CreateFrame('Button', nil, row)
	tile:RegisterForClicks('LeftButtonUp')
	tile.icon = tile:CreateTexture(nil, 'ARTWORK')
	tile.icon:SetPoint('TOP')
	Skin.SquareIcon(tile, tile.icon, 1)
	tile.slot = Text(tile, 9, 'skinLabel', 'CENTER', DescriptionFont())
	tile.slot:SetPoint('TOP', tile.icon, 'BOTTOM', 0, Pixel.Scale(-2))
	tile.crown = tile:CreateTexture(nil, 'OVERLAY', nil, 2)
	Crown(tile.crown)
	tile.crown:SetSize(Pixel.Scale(WINDOW.crown), Pixel.Scale(WINDOW.crown))
	tile.crown:SetPoint('CENTER', tile.icon, 'TOPRIGHT', Pixel.Scale(-2), Pixel.Scale(-2))
	tile.crownStroke = tile:CreateTexture(nil, 'OVERLAY', nil, 1)
	Crown(tile.crownStroke)
	tile.crownStroke:SetVertexColor(0, 0, 0, 1)
	tile.crownStroke:SetSize(Pixel.Scale(WINDOW.crown + WINDOW.crownStroke), Pixel.Scale(WINDOW.crown + WINDOW.crownStroke))
	tile.crownStroke:SetPoint('CENTER', tile.crown)
	tile.upgrade = tile:CreateFontString(nil, 'OVERLAY')
	tile.upgrade:SetPoint('BOTTOMRIGHT', tile.icon, 'BOTTOMRIGHT', Pixel.Scale(1), Pixel.Scale(1))
	tile:SetScript('OnEnter', TileEnter)
	tile:SetScript('OnLeave', GameTooltip_Hide)
	tile:SetScript('OnClick', TileClick)
	return tile
end

local function SizeTile(tile, layout)
	if tile.layout == layout then return end
	tile.layout = layout
	tile:SetSize(Pixel.Scale(layout.tile), Pixel.Scale(layout.tile + layout.slotH))
	tile.icon:SetSize(Pixel.Scale(layout.tile), Pixel.Scale(layout.tile))
	Pixel.ApplyFont(tile.upgrade, layout.upgradeSize, BUILib.Font, 'OUTLINE')
	tile.upgrade:SetTextColor(1, 1, 1)
end

local function FillTile(tile, info, layout)
	tile.info = info
	SizeTile(tile, layout)
	tile.icon:SetTexture(info.icon or C_Item.GetItemIconByID(info.itemID))
	Skin.SetIconEdgeItemQuality(tile.icon, info.link or info.itemID)
	local settings = Settings()
	local slot = Loot.SLOT_BY_FILTER[info.filterType]
	tile.slot:SetText(settings.slotNames and slot and (slot.short or slot.label) or '')
	local wanted = Wanted()[info.itemID] == true
	tile.crown:SetShown(wanted)
	tile.crownStroke:SetShown(wanted)
	local upgrade = UpgradeOf(info)
	tile.upgrade:SetText(settings.upgrades and upgrade and upgrade > 0 and ('+' .. upgrade) or '')
	local faded = settings.fadeOthers and upgrade and upgrade <= 0 and not wanted
	tile:SetAlpha(faded and SAME_ALPHA or 1)
	tile:Show()
end

local function NewBlank(row)
	local blank = CreateFrame('Frame', nil, row)
	blank.fill = blank:CreateTexture(nil, 'ARTWORK')
	blank.fill:SetAllPoints()
	Skin.SquareIcon(blank, blank.fill, 1)
	return blank
end

local function NewRow(parent)
	local row = CreateFrame('Frame', nil, parent)
	row.rim = row:CreateTexture(nil, 'BACKGROUND', nil, -1)
	row.rim:SetAllPoints()
	row.fill = row:CreateTexture(nil, 'BACKGROUND')
	row.fill:SetAllPoints()
	row.line = Premade.Rule(row)
	row.line:SetHeight(Pixel.PixelSize(1))
	row.line:SetPoint('BOTTOMLEFT')
	row.line:SetPoint('BOTTOMRIGHT')
	row.art = row:CreateTexture(nil, 'ARTWORK')
	Skin.SquareIcon(row, row.art, 1)
	row.name = Text(row, 13, 'skinTitle')
	row.name:SetPoint('LEFT', row.art, 'RIGHT', Pixel.Scale(WINDOW.nameGap), 0)
	row.name:SetWidth(Pixel.Scale(WINDOW.nameW))
	row.tiles = {}
	row.blanks = {}
	return row
end

local function SizeRow(row, layout)
	if row.layout == layout then return end
	row.layout = layout
	row.art:SetSize(Pixel.Scale(layout.art), Pixel.Scale(layout.art))
	row.art:ClearAllPoints()
	row.art:SetPoint('LEFT', Pixel.Scale(layout.rowPad), 0)
end

local function PlaceCell(cell, index, perLine, step, lineStep, inset)
	local column = (index - 1) % perLine
	local line = math.floor((index - 1) / perLine)
	cell:ClearAllPoints()
	cell:SetPoint('TOPLEFT', Pixel.Scale(WINDOW.tileX) + column * step, -inset - line * lineStep)
end

local function ShownItems(entry)
	local items = {}
	for _, info in ipairs(entry.items) do
		if Shown(info) then items[#items + 1] = info end
	end
	return items
end

local function PlaceRow(row, entry, items, top, width, striped)
	local layout = Layout()
	SizeRow(row, layout)
	local dim = #items == 0 and EMPTY_ALPHA or 1
	row.art:SetTexture(entry.icon or KEYSTONE_ICON)
	row.art:SetAlpha(dim)
	row.name:SetText(entry.name)
	row.name:SetAlpha(dim)

	local tileSize = Pixel.Scale(layout.tile)
	local step = Pixel.Scale(layout.tile + layout.tileGap)
	local lineStep = Pixel.Scale(layout.tile + layout.slotH + layout.tileGap)
	local room = width - Pixel.Scale(WINDOW.tileX + layout.rowPad * 2)
	local perLine = math.max(1, math.floor((room + Pixel.Scale(layout.tileGap)) / step))
	local boxes = Settings().emptyBoxes
	local cells = math.max(#items, boxes and WINDOW.cells or 0)
	local lines = math.max(1, math.ceil(cells / perLine))

	local reach = Settings().slotNames and Pixel.Scale(WINDOW.slotReach) or 0
	local inked = (lines - 1) * lineStep + tileSize
	local height = math.max(Pixel.Scale(layout.rowH), inked + reach + Pixel.Scale(layout.rowPad * 2))
	if #items == 0 then reach = 0 end
	local inset = Pixel.Snap((height - inked - reach) / 2)

	for itemIndex, info in ipairs(items) do
		local tile = row.tiles[itemIndex] or NewTile(row)
		row.tiles[itemIndex] = tile
		PlaceCell(tile, itemIndex, perLine, step, lineStep, inset)
		FillTile(tile, info, layout)
	end
	for itemIndex = #items + 1, #row.tiles do row.tiles[itemIndex]:Hide() end

	for blankIndex = 1, cells - #items do
		local blank = row.blanks[blankIndex] or NewBlank(row)
		row.blanks[blankIndex] = blank
		blank:SetSize(tileSize, tileSize)
		PlaceCell(blank, #items + blankIndex, perLine, step, lineStep, inset)
		Bands.PaintBlank(blank)
		blank:SetAlpha(dim)
		blank:Show()
	end
	for blankIndex = cells - #items + 1, #row.blanks do row.blanks[blankIndex]:Hide() end

	row:ClearAllPoints()
	row:SetPoint('TOPLEFT', 0, -top)
	row:SetSize(width, height)
	Bands.PaintRow(row, striped)
	row:Show()
	return height
end

local function NewHeader(parent)
	local header = CreateFrame('Frame', nil, parent)
	header.name = Text(header, 12, 'skinTitle')
	header.name:SetPoint('LEFT', Pixel.Scale(WINDOW.headerInset), 0)
	header.rule = Premade.Rule(header)
	header.rule:SetHeight(Pixel.PixelSize(1))
	header.rule:SetPoint('LEFT', header.name, 'RIGHT', Pixel.Scale(WINDOW.ruleGap), 0)
	header.rule:SetPoint('RIGHT', Pixel.Scale(-WINDOW.headerInset), 0)
	return header
end

local function PlaceHeader(index, name, top, width)
	local header = headers[index] or NewHeader(window.child)
	headers[index] = header
	local height = Pixel.Scale(WINDOW.headerH)
	header.name:SetText(name)
	header:ClearAllPoints()
	header:SetPoint('TOPLEFT', 0, -top)
	header:SetSize(width, height)
	header:Show()
	return height
end

local function KeyLevelText(level)
	local weekly, endOfRun = C_MythicPlus.GetRewardLevelForDifficultyLevel(level)
	if endOfRun and endOfRun > 0 then return ('+%d  ·  %d  ·  vault %d'):format(level, endOfRun, weekly) end
	return ('+%d  ·  vault %d'):format(level, weekly)
end

local function SpecLabel()
	local _, specName = GetSpecializationInfoByID(state.specID)
	local classInfo = C_CreatureInfo.GetClassInfo(state.classID)
	local className = classInfo and classInfo.className or ''
	local label = specName and (specName .. ' ' .. className) or className
	local colour = ClassColour(state.classID)
	return colour and colour:WrapTextInColorCode(label) or label
end

local function LevelLabel()
	if state.tab == 'raids' then return RAID_DIFFICULTIES[state.raidDifficulty].label end
	return KeyLevelText(state.keyLevel)
end

function Loot.Paint()
	if not window or not window:IsShown() then return end
	EquippedLevels()
	Loot.vaultLevel = VaultLevel()
	window.spec.label:SetText(SpecLabel())
	window.slotBox.label:SetText(state.slot and Loot.SLOT_BY_FILTER[state.slot].label or 'All slots')
	window.level.label:SetText(LevelLabel())
	window.bands.label:SetText(Bands.Label())
	Bands.Watch()
	local starred = CountWanted()
	window.wanted.label:SetText(starred > 0 and ('Wanted ' .. starred) or 'Wanted')
	window.wanted.on = state.wantedOnly
	Skin.PaintToggle(window.wanted)
	window.tabs.Select(state.tab == 'dungeons' and 1 or 2)

	local child = window.child
	local width = child:GetWidth()
	local top, placed, headed = 0, 0, 0
	local raid, raidRows = nil, 0
	for _, entry in ipairs(entries) do
		local items = ShownItems(entry)
		if #items > 0 or Settings().emptyDungeons then
			if entry.raid and entry.raid ~= raid then
				raid = entry.raid
				raidRows = 0
				headed = headed + 1
				top = top + PlaceHeader(headed, raid, top, width)
			end
			placed = placed + 1
			raidRows = raidRows + 1
			local row = rows[placed] or NewRow(child)
			rows[placed] = row
			top = top + PlaceRow(row, entry, items, top, width, raidRows % 2 == 1) + Bands.Gap()
		end
	end
	for index = placed + 1, #rows do rows[index]:Hide() end
	for index = headed + 1, #headers do headers[index]:Hide() end
	child:SetHeight(math.max(top, Pixel.PixelSize(1)))

	local loading = Reader.settle:IsShown() or Reader.frame:IsShown()
	window.empty:SetText(loading and 'Loading...' or 'No loot found.')
	window.empty:SetShown(#entries == 0)
end

function Loot.Refresh()
	if not window or not window:IsShown() then return end
	Reader.followUps = 0
	local cached = Reader.cache[Reader.Key()]
	if not cached then return Reader.Start() end
	if Reader.frame:IsShown() then Reader.Stop() end
	Reader.settle:Hide()
	entries = cached
	Loot.Paint()
end

local QueuePaint = BUI.Dispatcher.New(Loot.Paint)

local function OnLiveEvent(event)
	if event == 'PLAYER_EQUIPMENT_CHANGED' then return QueuePaint() end
	local reading = Reader.frame:IsShown()
	if event == 'EJ_LOOT_DATA_RECIEVED' and not reading and not Reader.Waiting() then return end
	Reader.Settle()
end

local function Menu(anchor, items)
	Skin.ContextMenu(items, { width = math.max(anchor:GetWidth(), Pixel.Scale(160)), anchor = anchor, point = 'TOPLEFT', relPt = 'BOTTOMLEFT', offsetY = Pixel.Scale(-2), compact = true })
end

local function CloseOnClickAway(key, isInside, close)
	BUI.Events:Register('GLOBAL_MOUSE_DOWN', key, function()
		if not isInside() then close() end
	end)
end

local Picker = { lift = 50, classW = 150, specW = 160, rowH = 22, pad = 4, tick = 10 }

function Picker.RowLeave(row)
	if row ~= Picker.active then row.lit:Hide() end
end

function Picker.Row(parent, width)
	local row = CreateFrame('Button', nil, parent)
	row:SetSize(Pixel.Scale(width - Picker.pad * 2), Pixel.Scale(Picker.rowH))
	row.lit = row:CreateTexture(nil, 'BACKGROUND')
	row.lit:SetAllPoints()
	row.lit:SetColorTexture(1, 1, 1, Premade.ALPHA.lit)
	row.lit:Hide()
	row.text = Text(row, 11, 'skinText', nil, DescriptionFont())
	row.text:SetPoint('LEFT', Pixel.Scale(8), 0)
	row:SetScript('OnLeave', Picker.RowLeave)
	return row
end

function Picker.Panel()
	local panel = CreateFrame('Frame', nil, window, 'BackdropTemplate')
	panel:SetFrameLevel(window:GetFrameLevel() + Picker.lift)
	Skin.PaintBackdrop(panel, Skin.PALETTE.panel)
	panel:EnableMouse(true)
	panel:Hide()
	panel.rows = {}
	return panel
end

function Picker.SpecEnter(row)
	row.lit:Show()
end

function Picker.Pick(row)
	state.classID, state.specID = row.classID, row.specID
	Picker.Close()
	Loot.Refresh()
end

function Picker.ShowSpecs(classRow)
	if Picker.active and Picker.active ~= classRow then Picker.active.lit:Hide() end
	Picker.active = classRow
	classRow.lit:Show()
	local specs = Picker.specs
	local classID = classRow.classID
	local choices = { { specID = 0, name = 'All specs' } }
	for index = 1, C_SpecializationInfo.GetNumSpecializationsForClassID(classID) do
		local specID, specName = SpecOfClass(classID, index)
		choices[#choices + 1] = { specID = specID, name = specName }
	end
	for index, entry in ipairs(choices) do
		local row = specs.rows[index]
		if not row then
			row = Picker.Row(specs, Picker.specW)
			row.tick = row:CreateTexture(nil, 'OVERLAY')
			row.tick:SetSize(Pixel.Scale(Picker.tick), Pixel.Scale(Picker.tick))
			row.tick:SetPoint('RIGHT', Pixel.Scale(-8), 0)
			BUILib.Widget.SetGlyph(row.tick, BUILib.GetLibMedia('check'))
			row:SetScript('OnEnter', Picker.SpecEnter)
			row:SetScript('OnClick', Picker.Pick)
			specs.rows[index] = row
		end
		row.classID, row.specID = classID, entry.specID
		row.text:SetText(entry.name)
		local colour = entry.specID ~= 0 and ClassColour(classID)
		if colour then
			row.text:SetTextColor(colour:GetRGB())
		else
			Painter.Text(row.text, 'skinText')
		end
		row.tick:SetVertexColor(Look.Lifted())
		row.tick:SetShown(state.classID == classID and state.specID == entry.specID)
		row:SetPoint('TOPLEFT', Pixel.Scale(Picker.pad), -Pixel.Scale(Picker.pad + (index - 1) * Picker.rowH))
		row:Show()
	end
	for index = #choices + 1, #specs.rows do specs.rows[index]:Hide() end
	specs:SetSize(Pixel.Scale(Picker.specW), Pixel.Scale(Picker.pad * 2 + #choices * Picker.rowH))
	specs:ClearAllPoints()
	specs:SetPoint('TOPLEFT', classRow, 'TOPRIGHT', Pixel.Scale(Picker.pad + 2), Pixel.Scale(Picker.pad))
	specs:Show()
end

function Picker.Build()
	local classes = Picker.Panel()
	Picker.classes, Picker.specs = classes, Picker.Panel()
	local sorted = {}
	for classIndex = 1, GetNumClasses() do
		local info = C_CreatureInfo.GetClassInfo(classIndex)
		if info then sorted[#sorted + 1] = info end
	end
	table.sort(sorted, function(left, right) return left.className < right.className end)
	for _, info in ipairs(sorted) do
		local row = Picker.Row(classes, Picker.classW)
		row.classID = info.classID
		row.text:SetText(info.className)
		local colour = ClassColour(info.classID)
		if colour then row.text:SetTextColor(colour:GetRGB()) end
		Skin.TipArrow(row, false, math.pi / 2)
		row:SetPoint('TOPLEFT', Pixel.Scale(Picker.pad), -Pixel.Scale(Picker.pad + #classes.rows * Picker.rowH))
		row:SetScript('OnEnter', Picker.ShowSpecs)
		row:SetScript('OnClick', Picker.ShowSpecs)
		classes.rows[#classes.rows + 1] = row
	end
	classes:SetSize(Pixel.Scale(Picker.classW), Pixel.Scale(Picker.pad * 2 + #classes.rows * Picker.rowH))
end

function Picker.Inside()
	return Picker.classes:IsMouseOver() or Picker.specs:IsMouseOver() or window.spec:IsMouseOver()
end

function Picker.Close()
	BUI.Events:Unregister('GLOBAL_MOUSE_DOWN', OWNER .. '.Picker')
	if not Picker.classes then return end
	Picker.classes:Hide()
	Picker.specs:Hide()
end

function Picker.Toggle()
	if Picker.classes and Picker.classes:IsShown() then return Picker.Close() end
	if not Picker.classes then Picker.Build() end
	local classes = Picker.classes
	classes:ClearAllPoints()
	classes:SetPoint('TOPLEFT', window.spec, 'BOTTOMLEFT', 0, -Pixel.Scale(2))
	classes:Show()
	for _, row in ipairs(classes.rows) do
		if row.classID == state.classID then Picker.ShowSpecs(row) end
	end
	CloseOnClickAway(OWNER .. '.Picker', Picker.Inside, Picker.Close)
end

local Options = {}

function Options.On(check)
	local item = check.item
	if item.get then return item.get() end
	return Settings()[item.key] == true
end

function Options.Flip(check)
	local item = check.item
	local value = not Options.On(check)
	if item.set then
		item.set(value)
	else
		Settings()[item.key] = value
	end
	if item.apply then item.apply() end
	check:GetParent():Refresh()
end

function Options.IconShown()
	return not BUI.GetDB().general.lootButton.hide
end

function Options.ShowIcon(shown)
	BUI.GetDB().general.lootButton.hide = not shown
	if shown then
		LibDBIcon:Show(Loot.BUTTON_NAME)
	else
		LibDBIcon:Hide(Loot.BUTTON_NAME)
	end
	BUI.AddonButtons.Refresh()
end

function Options.PlaceLink()
	Strip.PlaceLootLink()
end

function Options.Others()
	local settings = Settings()
	if settings.upgradesOnly then return 'hide' end
	if settings.fadeOthers then return 'fade' end
	return 'show'
end

function Options.OthersOn(check)
	return Options.Others() == check.item.key
end

function Options.PickOthers(check)
	local settings = Settings()
	settings.upgradesOnly = check.item.key == 'hide'
	settings.fadeOthers = check.item.key == 'fade'
	Loot.Paint()
	check:GetParent():Refresh()
end

function Options.RowsOn(check)
	return Settings().compactRows == check.item.compact
end

function Options.PickRows(check)
	Settings().compactRows = check.item.compact
	Loot.Paint()
	check:GetParent():Refresh()
end

Premade.Panel.SECTIONS.loot = {
	{
		title = 'Show', column = 1, onClick = Options.Flip, isOn = Options.On,
		items = {
			{ key = 'slotNames', label = 'Slot names', apply = Loot.Paint },
			{ key = 'upgrades', label = 'Item level gain', apply = Loot.Paint },
			{ key = 'emptyBoxes', label = 'Empty boxes', apply = Loot.Paint },
			{ key = 'emptyDungeons', label = 'Empty dungeons', apply = Loot.Paint },
		},
	},
	{
		title = 'Not an upgrade', column = 2, onClick = Options.PickOthers, isOn = Options.OthersOn,
		items = { { key = 'show', label = 'Show' }, { key = 'fade', label = 'Fade' }, { key = 'hide', label = 'Hide' } },
	},
	{
		title = 'Rows', column = 3, onClick = Options.PickRows, isOn = Options.RowsOn,
		items = { { label = 'Regular', compact = false }, { label = 'Compact', compact = true } },
	},
	{
		title = 'Buttons', column = 4, onClick = Options.Flip, isOn = Options.On,
		items = {
			{ label = 'Minimap', get = Options.IconShown, set = Options.ShowIcon },
			{ key = 'premadeLink', label = 'Premade Groups', apply = Options.PlaceLink },
		},
	},
}

function Options.Inside()
	return Options.panel:IsMouseOver() or window.cog:IsMouseOver()
end

function Options.Close()
	BUI.Events:Unregister('GLOBAL_MOUSE_DOWN', OWNER .. '.Options')
	if Options.panel then Options.panel:Hide() end
end

function Options.Toggle()
	if Options.panel and Options.panel:IsShown() then return Options.Close() end
	Options.panel = Options.panel or Premade.Panel.BuildFilters('loot', window)
	Options.panel:ClearAllPoints()
	Options.panel:SetPoint('TOPRIGHT', window.cog, 'BOTTOMRIGHT', 0, -Pixel.Scale(4))
	Options.panel:Refresh()
	Options.panel:Show()
	CloseOnClickAway(OWNER .. '.Options', Options.Inside, Options.Close)
end

function Loot.SlotMenu()
	local items = { { text = 'All slots', checked = state.slot == nil, callback = function() state.slot = nil Loot.Paint() end } }
	for _, slot in ipairs(SLOTS) do
		items[#items + 1] = { text = slot.label, checked = state.slot == slot.filter, callback = function() state.slot = slot.filter Loot.Paint() end }
	end
	Menu(window.slotBox, items)
end

function Loot.LevelMenu()
	local items = {}
	if state.tab == 'raids' then
		for index, difficulty in ipairs(RAID_DIFFICULTIES) do
			items[#items + 1] = { text = difficulty.label, checked = state.raidDifficulty == index, callback = function() state.raidDifficulty = index Loot.Refresh() end }
		end
	else
		for _, level in ipairs(KEY_LEVELS) do
			items[#items + 1] = {
				text = KeyLevelText(level),
				checked = state.keyLevel == level,
				callback = function() state.keyLevel = level Loot.Refresh() end,
			}
		end
	end
	Menu(window.level, items)
end

function Loot.BandMenu()
	local items = {}
	for _, band in ipairs(Bands.list) do
		items[#items + 1] = {
			text = band.label,
			checked = Bands.Picked() == band.key,
			callback = function() Settings().rowBand = band.key Loot.Paint() end,
		}
	end
	local box = window.bands
	Skin.ContextMenu(items, { width = box:GetWidth(), anchor = box, point = 'BOTTOMLEFT', relPt = 'TOPLEFT', offsetY = Pixel.Scale(2), compact = true })
end

local function Box(parent, width, onClick)
	local box = Skin.SmallButton(parent, width, BUTTON_H, '')
	Pixel.ApplyFont(box.label, 11, DescriptionFont(), '')
	box.label:ClearAllPoints()
	box.label:SetPoint('LEFT', Pixel.Scale(10), 0)
	box.label:SetPoint('RIGHT', Pixel.Scale(-22), 0)
	box.label:SetJustifyH('LEFT')
	box.label:SetWordWrap(false)
	Skin.TipArrow(box)
	box:SetScript('OnClick', onClick)
	return box
end

local function PickTab(index)
	state.tab = index == 1 and 'dungeons' or 'raids'
	window.scroll:SetVerticalScroll(0)
	Loot.Refresh()
end

local function OpenGuide()
	ToggleEncounterJournal()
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

	local barTop = -Pixel.Scale(WINDOW.titleH + WINDOW.barGap)
	window.spec = Box(window, WINDOW.specW, Picker.Toggle)
	window.spec:SetPoint('TOPLEFT', Pixel.Scale(WINDOW.edge), barTop)
	window.slotBox = Box(window, WINDOW.slotW, Loot.SlotMenu)
	window.slotBox:SetPoint('LEFT', window.spec, 'RIGHT', Pixel.Scale(WINDOW.gap), 0)
	window.level = Box(window, WINDOW.levelW, Loot.LevelMenu)
	window.level:SetPoint('LEFT', window.slotBox, 'RIGHT', Pixel.Scale(WINDOW.gap), 0)
	window.wanted = Skin.ToggleButton(window, WINDOW.wantedW, BUTTON_H, 'Wanted')
	Pixel.ApplyFont(window.wanted.label, 11, DescriptionFont(), '')
	window.wanted.label:ClearAllPoints()
	window.wanted.label:SetPoint('CENTER', Pixel.Scale(WINDOW.crown / 2 + 2), 0)
	window.wanted.crown = window.wanted:CreateTexture(nil, 'OVERLAY')
	Crown(window.wanted.crown)
	window.wanted.crown:SetSize(Pixel.Scale(WINDOW.crown), Pixel.Scale(WINDOW.crown))
	window.wanted.crown:SetPoint('RIGHT', window.wanted.label, 'LEFT', Pixel.Scale(-4), 0)
	window.wanted:SetPoint('LEFT', window.level, 'RIGHT', Pixel.Scale(WINDOW.gap), 0)
	window.wanted:SetScript('OnClick', function()
		state.wantedOnly = not state.wantedOnly
		Loot.Paint()
	end)
	window.tabs = Skin.Segments(window, WINDOW.tabW * 2, BUTTON_H, { 'Dungeons', 'Raids' }, PickTab)
	window.tabs:SetPoint('TOPRIGHT', Pixel.Scale(-WINDOW.edge), barTop)
	for _, segment in ipairs(window.tabs.segments) do Pixel.ApplyFont(segment.label, 11, DescriptionFont(), '') end

	local area = CreateFrame('Frame', nil, window)
	area:SetPoint('TOPLEFT', Pixel.Scale(WINDOW.edge - 8), barTop - Pixel.Scale(BUTTON_H + WINDOW.listGap - 8))
	area:SetPoint('BOTTOMRIGHT', Pixel.Scale(8 - WINDOW.edge), Pixel.Scale(WINDOW.footerH))
	window.scroll, window.child = Skin.CreateScrollArea(area, LAYOUTS.regular.rowH, 8)
	window.empty = Skin.CreateEmptyText(window, area)

	window.bands = Box(window, WINDOW.bandsW, Loot.BandMenu)
	window.bands:SetPoint('BOTTOMLEFT', Pixel.Scale(WINDOW.edge), Pixel.Scale(WINDOW.edge))
	window.bands:Hide()

	local guide = Skin.SmallButton(window, 130, BUTTON_H, 'Adventure Guide')
	Pixel.ApplyFont(guide.label, 11, DescriptionFont(), '')
	guide:SetPoint('BOTTOMRIGHT', Pixel.Scale(-WINDOW.edge), Pixel.Scale(WINDOW.edge))
	guide:SetScript('OnClick', OpenGuide)

	window:HookScript('OnHide', function()
		BUI.Events:UnregisterAll(OWNER)
		Picker.Close()
		Options.Close()
		if Reader.frame:IsShown() then Reader.Stop() end
		Reader.settle:Hide()
	end)
	window.child:HookScript('OnSizeChanged', QueuePaint)
end

function Loot.Open()
	if not window then Build() end
	if not state.classID then state.classID, state.specID = PlayerSpec() end
	window:Show()
	window:Raise()
	for _, event in ipairs(LIVE_EVENTS) do BUI.Events:Register(event, OWNER, OnLiveEvent) end
	C_MythicPlus.RequestMapInfo()
	Loot.Refresh()
	Loot.Paint()
end

function Loot.Close()
	if window then window:Hide() end
end

function Loot.Toggle()
	if window and window:IsShown() then
		Loot.Close()
	else
		Loot.Open()
	end
end

Loot.BUTTON_NAME = 'BluUILoot'
Loot.launcher = LibDataBroker:NewDataObject(Loot.BUTTON_NAME, {
	type = 'launcher',
	text = 'Mythic+ loot',
	icon = CROWN_LARGE,
	OnClick = function(_, button)
		if button == 'LeftButton' then Loot.Toggle() end
	end,
	OnTooltipShow = function(tooltip)
		tooltip:AddLine('Mythic+ loot', 1, 1, 1)
		tooltip:AddLine('Click to open. /bui ml opens it too.', 0.7, 0.7, 0.7)
	end,
})

BUI.Events:OnLogin('MythicLoot.Button', function()
	LibDBIcon:Register(Loot.BUTTON_NAME, Loot.launcher, BUI.GetDB().general.lootButton)
end)
