local _, BUI = ...

local Portals = BUI.PortalManager
local PartyKeys = BUI.PartyKeys
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Scale = Pixel.Scale
local Colors = BUI.BUILibClient.Colors

local WIDTH = 300
local ROW = { height = 34, gap = 4, icon = 26 }
local LIST_TOP = 96
local CAST_ALPHA = 0.45

local panel, slide
local activeList
local rows = {}
local cast, castRow, clickedUnit
local castDriver = CreateFrame('Frame')

function Portals.ShowsPartyKeys()
	return BUI.GetDB().skinning.portalManagerPartyKeys ~= false
end

-- two people can hold the same dungeon, so go by the one you clicked
local function RowFor(spellID)
	local match
	for _, row in ipairs(rows) do
		if row:IsShown() and row.spellID == spellID then
			if row.unit == clickedUnit then return row end
			match = match or row
		end
	end
	return match
end

local function FillCast()
	-- hiding the driver can still let one last update through
	if not castRow then return end

	local progress = math.min(1, (GetTime() - cast.start) / cast.length)
	castRow.castFill:SetWidth(math.max(1, (castRow:GetWidth() - Scale(2)) * progress))
end

-- rows move around when the list sorts itself again
local function FollowCast()
	if castRow then
		castRow.castFill:Hide()
		castRow.castEdge:Hide()
	end
	castRow = cast and RowFor(cast.spellID)
	castDriver:SetShown(castRow ~= nil)
	if not castRow then return end

	local red, green, blue = Colors.GetAccent()
	castRow.castFill:SetVertexColor(red, green, blue, CAST_ALPHA)
	castRow.castFill:Show()
	castRow.castEdge:Show()
	FillCast()
end

local function OnCastStart(_, _, _, spellID)
	local _, _, _, startTime, endTime = UnitCastingInfo('player')
	if not startTime then return end
	cast = { spellID = spellID, start = startTime / 1000, length = (endTime - startTime) / 1000 }
	FollowCast()
end

local function OnCastEnd()
	cast = nil
	FollowCast()
end

local function RowEnter(row)
	if not row.spellID then return end
	GameTooltip:SetOwner(row, 'ANCHOR_NONE')
	GameTooltip:SetPoint('TOPRIGHT', row, 'TOPLEFT', -6, 0)
	GameTooltip:SetSpellByID(row.spellID)
	GameTooltip:Show()
end

local function NewText(parent, size, justify)
	local text = parent:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(text, size, BUI.BUILibClient.Font, '')
	text:SetJustifyH(justify or 'LEFT')
	return text
end

local function AddCastFill(row)
	local fill = row:CreateTexture(nil, 'BACKGROUND', nil, 1)
	fill:SetPoint('TOPLEFT', Scale(1), Scale(-1))
	fill:SetPoint('BOTTOMLEFT', Scale(1), Scale(1))
	fill:SetTexture(BUI.GetGlobalTexture())
	fill:Hide()

	local edge = row:CreateTexture(nil, 'BACKGROUND', nil, 2)
	edge:SetPoint('TOPRIGHT', fill)
	edge:SetPoint('BOTTOMRIGHT', fill)
	edge:SetWidth(Pixel.PixelSize(1))
	edge:SetColorTexture(1, 1, 1, 0.9)
	edge:Hide()
	row.castFill, row.castEdge = fill, edge
end

local function AddRow()
	local row = Portals.SpellButton(panel.child)
	row:SetHeight(Scale(ROW.height))
	row:SetPoint('TOPLEFT', 0, Scale(-#rows * (ROW.height + ROW.gap)))
	row:SetPoint('RIGHT')
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('PostClick', function() clickedUnit = row.unit end)
	Skin.CardRow(row)
	AddCastFill(row)
	row.icon:SetSize(Scale(ROW.icon), Scale(ROW.icon))
	row.icon:SetPoint('LEFT', Scale(4), 0)

	row.name = NewText(row, 11)
	row.name:SetWordWrap(false)
	row.level = NewText(row, 11)
	row.level:SetPoint('BOTTOMLEFT', row.icon, 'BOTTOMRIGHT', Scale(8), 0)
	row.level:SetWidth(Scale(40))
	row.detail = NewText(row, 11, 'RIGHT')
	row.detail:SetPoint('BOTTOMRIGHT', Scale(-8), Scale(4))
	row.detail:SetWidth(Scale(104))
	rows[#rows + 1] = row
end

local function FillRow(row, item)
	Portals.SetPortal(row, item.entry)
	row.unit = item.unit
	row.name:SetText(item.name)
	Painter.Text(row.name, row.known and 'skinText' or 'skinLabel')

	local twoLines = item.level or item.detail
	row.name:ClearAllPoints()
	row.name:SetPoint('RIGHT', Scale(-8), 0)
	if twoLines then
		row.name:SetPoint('TOPLEFT', row.icon, 'TOPRIGHT', Scale(8), Scale(-1))
	else
		row.name:SetPoint('LEFT', row.icon, 'RIGHT', Scale(8), 0)
	end

	Painter.Text(row.level, 'skinText')
	Painter.Text(row.detail, 'skinLabel')
	row.level:SetText(item.level or '')
	row.detail:SetText(item.detail or '')
	if item.run then row.level:SetTextColor(Portals.RunColor(item.run)) end
	if item.unit then
		local red, green, blue = BUI.Tools.GetUnitClassColor(item.unit)
		if red then row.detail:SetTextColor(red, green, blue) end
	end
end

local function PortalItem(entry, order)
	local item = { entry = entry, name = entry.name, order = order, keyLevel = 0, score = 0 }
	local run = Portals.BestRun(entry)
	if run then
		item.run, item.keyLevel, item.score = run, run.level, run.score
		item.level = ('+'):rep(math.max(1, run.chests)) .. run.level
		item.detail = Portals.RunTime(run)
	elseif Portals.HasKey(entry) then
		item.detail = 'no run'
	end
	return item
end

local function PartyItem(unit, order)
	local item = { unit = unit, name = 'No key', detail = UnitName(unit), order = order, keyLevel = 0, score = 0 }
	local key = PartyKeys.ForUnit(unit)
	local dungeon = key and key.level > 0 and C_ChallengeMode.GetMapUIInfo(key.mapID)
	if dungeon then
		item.entry, item.name = Portals.FindEntry(dungeon), dungeon
		item.keyLevel, item.level = key.level, '+' .. key.level
	end
	return item
end

local function BestFirst(first, second)
	if first.keyLevel ~= second.keyLevel then return first.keyLevel > second.keyLevel end
	if first.score ~= second.score then return first.score > second.score end
	return first.order < second.order
end

local function ListItems()
	local items = {}
	if activeList.isParty then
		for _, unit in ipairs(PartyKeys.UNITS) do
			if UnitExists(unit) then items[#items + 1] = PartyItem(unit, #items + 1) end
		end
	else
		for index, entry in ipairs(activeList.entries) do items[index] = PortalItem(entry, index) end
	end
	table.sort(items, BestFirst)
	return items
end

local function ScoreText(score, isPrevious)
	local color = BUI.Tools.DungeonScoreColor(score)
	if RaiderIO then
		local red, green, blue = RaiderIO.GetScoreColor(score, isPrevious)
		if red then color = CreateColor(red, green, blue) end
	end
	return color:WrapTextInColorCode(('%d'):format(score))
end

local function PreviousScore()
	local profile = RaiderIO and RaiderIO.GetProfile('player')
	local keys = profile and profile.mythicKeystoneProfile
	return keys and keys.previousScore or 0
end

local function PartySummary(items)
	local reported = 0
	for _, item in ipairs(items) do
		if item.level then reported = reported + 1 end
	end
	return ('Keys reported |cffffffff%d/%d|r'):format(reported, #items)
end

local function SeasonSummary(items)
	local runs, timed, best, dungeons = 0, 0, 0, 0
	for _, item in ipairs(items) do
		if Portals.HasKey(item.entry) then dungeons = dungeons + 1 end
		if item.run then
			runs = runs + 1
			best = math.max(best, item.run.level)
			if item.run.chests > 0 then timed = timed + 1 end
		end
	end
	if dungeons == 0 then return '' end

	local parts = { 'Score ' .. ScoreText(C_ChallengeMode.GetOverallDungeonScore()) }
	local previous = PreviousScore()
	if previous > 0 then table.insert(parts, 'Prev ' .. ScoreText(previous, true)) end
	if runs > 0 then
		table.insert(parts, ('Best |cffffffff+%d|r'):format(best))
		table.insert(parts, ('Timed |cffffffff%d/%d|r'):format(timed, dungeons))
	end
	return table.concat(parts, '  ||  ')
end

local function Refresh()
	if not panel or not panel:IsShown() then return end
	local items = ListItems()
	panel.summary:SetText(activeList.isParty and PartySummary(items) or SeasonSummary(items))

	-- can't touch secure buttons now, this runs again when the fight ends
	local inCombat = InCombatLockdown()
	panel.combatText:SetShown(inCombat)
	if inCombat then return end

	while #rows < #items do AddRow() end
	for index, row in ipairs(rows) do
		if items[index] then FillRow(row, items[index]) else row:Hide() end
	end
	panel.child:SetHeight(Scale(math.max(1, #items * (ROW.height + ROW.gap))))
	Portals.ShowCooldowns(rows)
	FollowCast()
end

local function Lists()
	local lists = {}
	if Portals.ShowsPartyKeys() then table.insert(lists, { label = 'Party Keys', isParty = true }) end
	table.insert(lists, { label = 'Current Season', entries = Portals.SeasonEntries(Portals.CurrentSeason()) })
	for _, season in ipairs(BUI.PortalData.seasons) do
		table.insert(lists, { label = season.name, entries = Portals.SeasonEntries(season) })
	end
	for _, expansion in ipairs(BUI.PortalData.expansions) do
		table.insert(lists, { label = expansion.name, entries = expansion.entries })
	end
	return lists
end

-- everyone answers this, so never ask from Refresh or it goes round forever
local function AskParty()
	if activeList.isParty then PartyKeys.Request() end
end

local function ShowList(list)
	activeList = list
	AskParty()
	Refresh()
	panel.scroll:SetVerticalScroll(0)
end

local function AddDropdown()
	local lists = Lists()
	activeList = lists[1]
	panel.dropdown = Skin.CreateDropdown(panel, lists, ShowList, 170)
	panel.dropdown:SetPoint('TOPLEFT', Scale(12), Scale(-44))
end

local function BuildPanel()
	panel = Skin.CreatePanelWindow('Portals', function() slide.Close(true) end)
	AddDropdown()

	panel.combatText = NewText(panel, 11)
	panel.combatText:SetPoint('RIGHT', panel, 'TOPRIGHT', Scale(-14), Scale(-56))
	panel.combatText:SetText('In combat')
	Painter.Text(panel.combatText, 'danger')

	panel.summary = NewText(panel, 10)
	panel.summary:SetPoint('TOPLEFT', Scale(14), Scale(-74))
	panel.summary:SetPoint('RIGHT', Scale(-14), 0)
	Painter.Text(panel.summary, 'skinLabel')

	local _, scroll, child = Skin.CreateListArea(panel, LIST_TOP, ROW.height)
	panel.scroll, panel.child = scroll, child
end

-- the dropdown can't change its choices, so it gets a new one
local function RebuildLists()
	if not panel then return end
	panel.dropdown:Hide()
	AddDropdown()
	if panel:IsShown() then ShowList(activeList) end
end

local QueueRefresh = BUI.Dispatcher.New(Refresh)

local EVENTS = {
	SPELL_UPDATE_COOLDOWN = BUI.Dispatcher.New(function() Portals.ShowCooldowns(rows) end),
	SPELLS_CHANGED = QueueRefresh,
	GROUP_ROSTER_UPDATE = function()
		AskParty()
		QueueRefresh()
	end,
	PLAYER_REGEN_ENABLED = QueueRefresh,
	PLAYER_REGEN_DISABLED = function() slide.Close(true) end,
	CHALLENGE_MODE_MAPS_UPDATE = function()
		Portals.ReadMaps()
		QueueRefresh()
	end,
}
local CAST_EVENTS = {
	UNIT_SPELLCAST_START = OnCastStart,
	UNIT_SPELLCAST_STOP = OnCastEnd,
	UNIT_SPELLCAST_SUCCEEDED = OnCastEnd,
	UNIT_SPELLCAST_INTERRUPTED = OnCastEnd,
	UNIT_SPELLCAST_FAILED = OnCastEnd,
}

castDriver:Hide()
castDriver:SetScript('OnUpdate', FillCast)

slide = BUI.SlidePanel.New({
	skin = 'portalManager',
	width = WIDTH,
	hiddenX = -WIDTH,
	panel = function() return panel end,
	build = BuildPanel,
	onOpen = function()
		for event, handler in pairs(EVENTS) do BUI.Events:Register(event, 'PortalManager', handler) end
		for event, handler in pairs(CAST_EVENTS) do BUI.Events:RegisterUnit(event, 'player', 'PortalManager', handler) end
		PartyKeys.Listen('PortalManager', QueueRefresh)
		C_MythicPlus.RequestMapInfo()
		Portals.ReadMaps()
		ShowList(activeList)
	end,
	onClose = function()
		BUI.Events:UnregisterAll('PortalManager')
		PartyKeys.Listen('PortalManager', nil)
		OnCastEnd()
	end,
})
Portals.Toggle = slide.Toggle

local skin = Skin.Define('portalManager', {
	name = 'Portal Manager',
	description = 'Dungeon and raid portals beside the Character frame and the Premade Groups list.',
	icon = 'Interface\\Icons\\Spell_Arcane_PortalDalaran',
	newLook = true,
	settings = {
		{
			label = "Show the party's keys",
			get = Portals.ShowsPartyKeys,
			set = function(value)
				BUI.GetDB().skinning.portalManagerPartyKeys = value
				RebuildLists()
				if BUI.IsModuleEnabled('auras') then BUI.Auras.KeystoneReminder.Refresh() end
			end,
		},
	},
})

skin.OnDisable(function()
	slide.Close(true)
	Portals.HideStrip()
end)
