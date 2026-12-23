local _, BUI = ...

local Reputation = BUI.ReputationManager
local COLORS = Reputation.COLORS
local Skin = BUI.Skinning
local Painter = BUI.Painter
local Pixel = BUI.Pixel
local Scale = Pixel.Scale
local BUILib = BUI.BUILibClient
local PanelText = BUI.Datatext.PanelText
local PoolGet, PoolHideFrom = BUI.Tools.PoolGet, BUI.Tools.PoolHideFrom

local WIDTH = 380
local ROW = { height = 32, gap = 4 }
local HEADER_HEIGHT = 22
local INDENT = 12

local panel, slide
local rows, headers = {}, {}
local rowCount, headerCount, listHeight = 0, 0, 0
local searchText = ''
local folded = {}
local Refresh

local skin = Skin.Define('reputationManager', {
	name = 'Reputation Manager',
	description = 'Faction list beside the Character frame.',
	icon = 'Interface\\Icons\\Achievement_Reputation_01',
	newLook = true,
})

local function RefreshFromTop()
	Refresh()
	panel.scroll:SetVerticalScroll(0)
end

local function OpenRenown(factionID)
	if not EncounterJournal then EncounterJournal_LoadUI() end
	if not EncounterJournal:IsShown() then ShowUIPanel(EncounterJournal) end
	EJ_ContentTab_Select(EncounterJournal.JourneysTab:GetID())
	EncounterJournalJourneysFrame:ResetView(nil, factionID)
end

-- 0 is nobody
local function ToggleWatched(faction)
	C_Reputation.SetWatchedFactionByIndex(faction.isWatched and 0 or faction.index)
	Refresh()
end

local function ShowRowMenu(row)
	local faction, standing = row.faction, row.standing
	local items = {
		{ title = true, text = faction.name },
		{ text = 'Show Reputation Journey', callback = function() Reputation.Journey.Open(faction, standing) end },
	}
	if C_Reputation.IsMajorFaction(faction.factionID) then
		table.insert(items, { text = 'View Renown', callback = function() OpenRenown(faction.factionID) end })
	end
	table.insert(items, { separator = true })
	table.insert(items, {
		text = faction.isWatched and 'Stop Watching' or 'Set as Watched (XP Bar)',
		callback = function() ToggleWatched(faction) end,
	})
	Skin.ContextMenu(items, { atCursor = true, width = 220 })
end

local function AddRewardLine(questID)
	-- not there yet the first time, it is on the next hover
	if not HaveQuestRewardData(questID) then C_QuestLog.RequestLoadQuestByID(questID) end
	local name, icon, count, quality = GetQuestLogRewardInfo(1, questID)
	if not name then return end
	local color = ITEM_QUALITY_COLORS[quality]
	local amount = count > 1 and count .. 'x ' or ''
	GameTooltip:AddLine(('|T%s:14|t %s%s'):format(icon, amount, name), color.r, color.g, color.b)
end

local function AddParagonLines(faction)
	local paragon = Reputation.Paragon(faction.factionID)
	if not paragon then return end
	GameTooltip:AddLine(' ')
	GameTooltip:AddLine('Paragon  ' .. Reputation.ProgressText(paragon.current, paragon.max), unpack(COLORS.paragon))
	GameTooltip:AddLine(PARAGON_REPUTATION_TOOLTIP_TEXT:format(faction.name), 0.7, 0.7, 0.7, true)
	AddRewardLine(paragon.questID)
	if paragon.hasReward then GameTooltip:AddLine('Reward ready to collect', 0.2, 1, 0.2) end
end

local function RowEnter(row)
	local faction = row.faction
	GameTooltip:SetOwner(row, 'ANCHOR_RIGHT')
	GameTooltip:SetText(faction.name, 1, 1, 1)
	GameTooltip:AddLine(row.standing.label, 0.7, 0.7, 0.7, true)
	if faction.isAccountWide then GameTooltip:AddLine('Warband Reputation', unpack(COLORS.warband)) end
	if faction.description ~= '' then
		GameTooltip:AddLine(' ')
		GameTooltip:AddLine(faction.description, 0.7, 0.7, 0.7, true)
	end
	AddParagonLines(faction)
	GameTooltip:AddLine(' ')
	GameTooltip:AddLine('|cff888888Right-click for options|r')
	GameTooltip:Show()
end

-- the font has no star, so the raid marker it is
local function NewStar(row)
	local star = row:CreateTexture(nil, 'OVERLAY')
	star:SetTexture('Interface\\TargetingFrame\\UI-RaidTargetingIcon_1')
	star:SetSize(Scale(11), Scale(11))
	star:SetPoint('BOTTOMRIGHT', Scale(-6), Scale(6))
	return star
end

local function NewWarbandMark(row)
	local mark = row:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(mark, 9, BUILib.Font, 'OUTLINE')
	mark:SetPoint('TOPLEFT', Scale(8), Scale(-5))
	mark:SetTextColor(unpack(COLORS.warband))
	mark:SetText('W')
	return mark
end

local function NewBar(row)
	local bar = CreateFrame('StatusBar', nil, row)
	bar:SetPoint('BOTTOMLEFT', Scale(6), Scale(3))
	bar:SetPoint('BOTTOMRIGHT', Scale(-6), Scale(3))
	bar:SetHeight(Pixel.PixelSize(2))
	bar:SetStatusBarTexture(BUILib.Widget.WHITE)
	local track = bar:CreateTexture(nil, 'BACKGROUND')
	track:SetAllPoints()
	Painter.Fill(track, 'skinBorder')
	return bar
end

local function NewRow(parent)
	local row = CreateFrame('Button', nil, parent)
	row:SetHeight(Scale(ROW.height))
	row:RegisterForClicks('RightButtonUp')
	row:SetScript('OnEnter', RowEnter)
	row:SetScript('OnLeave', GameTooltip_Hide)
	row:SetScript('OnClick', ShowRowMenu)
	Skin.CardRow(row)

	row.watched = NewStar(row)
	row.warband = NewWarbandMark(row)
	row.progress = PanelText(row, 10, 'skinLabel')
	row.progress:SetPoint('TOPRIGHT', Scale(-8), Scale(-5))
	row.name = PanelText(row, 11)
	row.name:SetJustifyH('LEFT')
	row.name:SetWordWrap(false)
	row.label = PanelText(row, 9)
	row.label:SetPoint('TOPLEFT', row.name, 'BOTTOMLEFT', 0, Scale(-1))
	row.bar = NewBar(row)
	return row
end

local function NewHeader(parent)
	return Skin.CreateListHeader(parent, HEADER_HEIGHT)
end

local function AddToList(frame, height, indent)
	frame:ClearAllPoints()
	frame:SetPoint('TOPLEFT', Scale(indent), -listHeight)
	frame:SetPoint('TOPRIGHT', 0, -listHeight)
	frame:Show()
	listHeight = listHeight + height + ROW.gap
end

local function AddHeader(name, indent)
	headerCount = headerCount + 1
	local header = PoolGet(headers, headerCount, NewHeader, panel.child)
	header:SetTitle(name)
	AddToList(header, HEADER_HEIGHT, indent)
end

local function FillBar(bar, standing)
	local red, green, blue = unpack(standing.color)
	bar:SetMinMaxValues(0, standing.max)
	bar:SetValue(standing.current)
	bar:SetStatusBarColor(red, green, blue, 0.9)
end

local function AddRow(faction)
	rowCount = rowCount + 1
	local row = PoolGet(rows, rowCount, NewRow, panel.child)
	local standing = Reputation.Standing(faction)
	row.faction, row.standing = faction, standing
	row.watched:SetShown(faction.isWatched)
	row.warband:SetShown(faction.isAccountWide)

	-- the W pushes the name over
	row.name:ClearAllPoints()
	if faction.isAccountWide then
		row.name:SetPoint('TOPLEFT', row.warband, 'TOPRIGHT', Scale(4), 0)
	else
		row.name:SetPoint('TOPLEFT', Scale(8), Scale(-5))
	end
	row.name:SetPoint('RIGHT', row.progress, 'LEFT', Scale(-6), 0)
	row.name:SetText(faction.name)
	row.name:SetTextColor(unpack(standing.color))
	row.label:SetText(standing.label)
	row.label:SetTextColor(unpack(standing.color))

	local hasBar = standing.max > 0
	row.progress:SetText(hasBar and Reputation.ProgressText(standing.current, standing.max) or '')
	row.bar:SetShown(hasBar)
	if hasBar then FillBar(row.bar, standing) end
	-- a child sits under a heading that's under a heading
	AddToList(row, ROW.height, faction.isChild and not faction.isHeader and INDENT or 0)
end

local function FillList()
	-- they wait here until a row under them turns up
	local heading, subheading
	for index = 1, C_Reputation.GetNumFactions() do
		local faction = C_Reputation.GetFactionDataByIndex(index)
		if faction and faction.isHeader and not faction.isHeaderWithRep then
			if faction.isChild then
				subheading = faction.name
			else
				heading, subheading = faction.name, nil
			end
		elseif faction and faction.name:lower():find(searchText, 1, true) then
			if heading then AddHeader(heading, 0) end
			if subheading and faction.isChild and not faction.isHeader then AddHeader(subheading, INDENT) end
			heading, subheading = nil, nil
			faction.index = index
			AddRow(faction)
		end
	end
end

Refresh = function()
	if not panel:IsShown() then return end
	rowCount, headerCount, listHeight = 0, 0, 0
	FillList()
	PoolHideFrom(headers, headerCount + 1)
	PoolHideFrom(rows, rowCount + 1)
	panel.child:SetHeight(math.max(1, listHeight))
	panel.emptyText:SetShown(rowCount == 0)
	panel.emptyText:SetText(searchText ~= '' and 'No matching factions.' or 'No factions tracked.')
end

-- unfolding one can bring up more folded ones, so the count moves
local function UnfoldHeadings()
	local index = 1
	while index <= C_Reputation.GetNumFactions() do
		local faction = C_Reputation.GetFactionDataByIndex(index)
		if faction and faction.isHeader and faction.isCollapsed then
			folded[faction.name] = true
			C_Reputation.ExpandFactionHeader(index)
		end
		index = index + 1
	end
end

-- it's blizzard's list too, leave it how it was. bottom up or the numbers shift
local function FoldHeadings()
	if not next(folded) then return end
	for index = C_Reputation.GetNumFactions(), 1, -1 do
		local faction = C_Reputation.GetFactionDataByIndex(index)
		if faction and faction.isHeader and folded[faction.name] then C_Reputation.CollapseFactionHeader(index) end
	end
	wipe(folded)
end

local function BuildPanel()
	panel = Skin.CreatePanelWindow('Reputation', function() slide.Close(true) end)
	local searchBox = Skin.CreateSearchBox(panel, WIDTH - 24, function(text)
		searchText = text
		RefreshFromTop()
	end)
	searchBox:SetPoint('TOPLEFT', Scale(12), Scale(-44))

	local area, scroll, child = Skin.CreateListArea(panel, 78, ROW.height)
	panel.scroll, panel.child = scroll, child
	panel.emptyText = Skin.CreateEmptyText(panel, area)
end

local QueueRefresh = BUI.Dispatcher.New(Refresh)

slide = BUI.SlidePanel.New({
	skin = 'reputationManager',
	width = function() return Scale(WIDTH) end,
	hiddenX = -WIDTH,
	panel = function() return panel end,
	build = BuildPanel,
	onOpen = function()
		for _, event in ipairs({ 'UPDATE_FACTION', 'MAJOR_FACTION_UNLOCKED', 'MAJOR_FACTION_RENOWN_LEVEL_CHANGED' }) do
			BUI.Events:Register(event, 'ReputationManager', QueueRefresh)
		end
		UnfoldHeadings()
		RefreshFromTop()
	end,
	onClose = function()
		BUI.Events:UnregisterAll('ReputationManager')
		FoldHeadings()
		Reputation.Journey.Close()
	end,
})
Reputation.Toggle = slide.Toggle

skin.OnDisable(function() slide.Close(true) end)
