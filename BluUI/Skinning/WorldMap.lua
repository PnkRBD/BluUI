local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local SELECTED = Skin.SELECTED_COLOR

local COLUMN = { left = 2, right = 304 }
COLUMN.text = COLUMN.left + 15
COLUMN.control = COLUMN.right - 12
local SEARCH = { width = 160, height = 22, gap = 8 }

local QUEST = { top = 2, bottom = 4 }
local HEADER = { top = 0, bottom = 0 }
local CAMPAIGN = { top = 2, bottom = 7, title = 16, next = 42, pad = 8 }
local MINIMAL = { top = -2, bottom = 2, next = 19, pad = 5 }
local STORY = { top = 12, bottom = 14 }

local CAMPAIGN_ART = { 'Background', 'TopFiligree', 'HighlightTexture', 'SelectedHighlight' }
local CALLINGS_ART = { 'Background', 'Divider', 'SelectedTexture', 'SelectedHighlight', 'HighlightTexture' }

local context = Skin.Define('worldmap', {
	name = 'World Map',
	description = 'The map and quest log frame in the dark shell, plus continent-map extras: zone name labels and dungeon/raid entrance pins.',
	newLook = true,
})
local Hook, Once, Guard, Keep = context.Hook, context.Once, context.Guard, context.Keep
local Fade, FadeRegions, FadeKeys = context.Fade, context.FadeRegions, context.FadeKeys
local Shell, Button, Card, CollapseButton = context.Shell, context.Button, context.Card, context.CollapseButton
local EditBox, ScrollBar, Face, Body = context.EditBox, context.ScrollBar, context.Face, context.Body

-- how Blizzard had it, for when the skin goes off
local clearedArt, checkMarks = {}, {}
local anchors, sizes = {}, {}

local sideTabs = {}
local rareScannerSearch, navBarCorner, navBarRoom

local function Each(frame, keys, SkinPiece)
	for _, key in ipairs(keys) do SkinPiece(frame[key]) end
end

local function TitleFace(fontString)
	Skin.TipFace(fontString, 'title')
end

local function ClearArt(texture)
	if not texture or clearedArt[texture] ~= nil then return end
	clearedArt[texture] = texture:GetAtlas() or false
	texture:SetTexture(nil)
end

local function RestoreArt()
	for texture, atlas in pairs(clearedArt) do
		if atlas then texture:SetAtlas(atlas, true) end
	end
	for check in pairs(checkMarks) do
		check:SetAtlas('questlog-icon-checkmark-yellow', true)
		check:SetVertexColor(1, 1, 1, 1)
		check:ClearAllPoints()
		check:SetPoint('CENTER', 1, 1)
	end
	wipe(clearedArt)
	wipe(checkMarks)
end

local function Place(region, ...)
	anchors[region] = anchors[region] or { region:GetPoint(1) }
	region:ClearAllPoints()
	region:SetPoint(...)
end

local function Resize(region, width, height)
	sizes[region] = sizes[region] or { region:GetSize() }
	region:SetSize(width, height)
end

local function RestoreLayout()
	for region, point in pairs(anchors) do
		region:ClearAllPoints()
		region:SetPoint(unpack(point))
	end
	for region, size in pairs(sizes) do region:SetSize(unpack(size)) end
	wipe(anchors)
	wipe(sizes)
end

-- every kind of row is indented its own way, these line them all up
local function Span(row)
	local left = row.leftPadding or 0
	return left, left + row:GetWidth()
end

local function ColumnCard(row, shape)
	local left, right = Span(row)
	Card(row, { left = COLUMN.left - left, right = right - COLUMN.right, top = shape.top, bottom = shape.bottom })
end

local function ColumnControl(control, row, relativePoint, y)
	local _, right = Span(row)
	Place(control, 'CENTER', row, relativePoint, COLUMN.control - right, y)
end

local function ColumnText(text, row, point, y)
	Place(text, point, row, 'TOPLEFT', COLUMN.text - Span(row), y)
end

local function Window(map)
	local toggle = map.SidePanelToggle
	FadeRegions(map)
	Shell(map)
	Shell(map.ScrollContainer)
	FadeRegions(toggle.OpenButton)
	FadeRegions(toggle.CloseButton)
	Skin.TipPageButtons(toggle.CloseButton, toggle.OpenButton)
end

local function Border(border)
	Fade(border.NineSlice)
	FadeKeys(border, { 'Bg', 'TopTileStreaks', 'InsetBorderTop', 'Underlay' })
	Fade(border.PortraitContainer.portrait)
	Skin.LeftTitle(border)
	context.Close(border.CloseButton)
	Skin.TipPageButton(border.MaximizeMinimizeFrame.MaximizeButton, 'expand')
	Skin.TipPageButton(border.MaximizeMinimizeFrame.MinimizeButton, 'condense')
end

local function PlaceTomTomCoords()
	if not TomTomWorldFrame then return end
	TomTomWorldFrame.Player:ClearAllPoints()
	TomTomWorldFrame.Player:SetPoint('LEFT', WorldMapFrame.BorderFrame.TitleContainer.TitleText, 'RIGHT', 16, 0)
end

local function NavButton(button)
	FadeRegions(button)
	Shell(button)
	Body(button.text)
	Skin.TipNavArrow(button.MenuArrowButton)
end

local function OnNavButtonAdded(navBar)
	if navBar == WorldMapFrame.NavBar then Once(navBar.navList[#navBar.navList], NavButton) end
end

local function NavigationBar(navBar)
	FadeRegions(navBar)
	Fade(navBar.overlay)
	Once(navBar.homeButton, NavButton)
	FadeRegions(navBar.overflowButton)
	Skin.TipPageButton(navBar.overflowButton, 'previous')
	Shell(navBar.overflowButton)
	for _, button in ipairs(navBar.navList) do Once(button, NavButton) end
end

local function RoundButton(button)
	local icon, ring = button.Icon, button.ActiveTexture
	Each(button, { 'Icon', 'IconOverlay', 'ActiveTexture', 'FilterCounterBanner' }, Keep)
	Button(button)
	icon:ClearAllPoints()
	icon:SetPoint('CENTER')
	if ring then
		ring:ClearAllPoints()
		ring:SetPoint('TOPLEFT', icon, 'TOPLEFT', -3, 3)
		ring:SetPoint('BOTTOMRIGHT', icon, 'BOTTOMRIGHT', 3, -3)
	end
	if button.FilterCounter then Body(button.FilterCounter.Count) end
end

local function MapOverlay(overlay)
	if overlay.CursorCoords then
		Body(overlay.CursorCoords.Label)
		Body(overlay.PlayerCoords.Label)
	elseif overlay.FilterCounter or overlay.ActiveTexture then
		RoundButton(overlay)
	elseif overlay.SetupMenu and overlay.Text then
		context.Dropdown(overlay)
	end
end

local function RefreshNavBarRoom()
	if not navBarCorner then return end
	local room = rareScannerSearch.EditBox:IsShown() and SEARCH.width + SEARCH.gap * 2 or 0
	if room == navBarRoom then return end
	navBarRoom = room
	local relativeTo, relativePoint, x, y = unpack(navBarCorner)
	WorldMapFrame.NavBar:SetPoint('BOTTOMRIGHT', relativeTo, relativePoint, x - room, y)
	NavBar_CheckLength(WorldMapFrame.NavBar)
end

local function FindRareScannerSearch(map)
	if rareScannerSearch or not RSSearchMixin then return end
	for _, child in ipairs({ map:GetChildren() }) do
		if child.OnLoad == RSSearchMixin.OnLoad then
			rareScannerSearch = child
			child.EditBox:HookScript('OnShow', RefreshNavBarRoom)
			child.EditBox:HookScript('OnHide', RefreshNavBarRoom)
			return
		end
	end
end

local function BottomRightAnchor(frame)
	for index = 1, frame:GetNumPoints() do
		local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
		if point == 'BOTTOMRIGHT' then return { relativeTo, relativePoint, x, y } end
	end
end

local function RareScannerSearch(map)
	FindRareScannerSearch(map)
	if not rareScannerSearch or navBarCorner then return end
	navBarCorner = BottomRightAnchor(map.NavBar)
	local editBox = rareScannerSearch.EditBox
	FadeRegions(editBox)
	EditBox(editBox)
	editBox:SetTextInsets(6, 6, 0, 0)
	Resize(editBox, SEARCH.width, SEARCH.height)
	Resize(rareScannerSearch, SEARCH.width, SEARCH.height)
	Place(rareScannerSearch, 'LEFT', map.NavBar, 'RIGHT', SEARCH.gap, 0)
	RefreshNavBarRoom()
end

local function ReleaseRareScannerSearch()
	if not navBarCorner then return end
	WorldMapFrame.NavBar:SetPoint('BOTTOMRIGHT', unpack(navBarCorner))
	navBarCorner, navBarRoom = nil, nil
	rareScannerSearch.EditBox:SetTextInsets(0, 0, 0, 0)
	NavBar_CheckLength(WorldMapFrame.NavBar)
end

local function SideTabs(questLog)
	sideTabs = { questLog.QuestsTab, questLog.EventsTab, questLog.MapLegendTab }
	for _, tab in ipairs(sideTabs) do context.CheckedSideTab(tab, { dim = true }) end
end

local function RefreshSideTabs()
	for _, tab in ipairs(sideTabs) do Skin.SetSideTabSelected(tab, QuestMapFrame.displayMode == tab.displayMode) end
	Skin.LayoutSideTabs(QuestMapFrame, sideTabs, -2)
end

local function TrackBox(checkbox)
	local check = checkbox.CheckMark
	for _, region in ipairs({ checkbox:GetRegions() }) do
		if region ~= check and region:IsObjectType('Texture') then ClearArt(region) end
	end
	checkMarks[check] = true
	BUILib.Widget.SetGlyph(check, BUILib.GetLibMedia('check'))
	check:SetSize(10, 10)
	check:ClearAllPoints()
	check:SetPoint('CENTER')
	check:SetVertexColor(SELECTED[1], SELECTED[2], SELECTED[3], 1)
	Shell(checkbox)
end

local function SyncRowHighlight(highlight)
	local row, isLit = highlight:GetParent(), highlight:IsShown()
	if row._buiLit == isLit then return end
	row._buiLit = isLit
	Skin.TipShellEdges(row, isLit and Skin.HoverColor())
end

local function QuestRow(row)
	Face(row.Text)
	Fade(row.HighlightTexture)
	ColumnCard(row, QUEST)
	TrackBox(row.Checkbox)
	ColumnControl(row.Checkbox, row, 'TOPRIGHT', -15)

	if not row._buiHighlightHooked then
		row._buiHighlightHooked = true
		for _, method in ipairs({ 'Show', 'Hide', 'SetShown' }) do Hook(row.HighlightTexture, method, SyncRowHighlight) end
	end
	row._buiLit = nil
	SyncRowHighlight(row.HighlightTexture)
end

local function ObjectiveLine(line)
	Face(line.Dash)
	Face(line.Text)
end

local function ListHeader(header)
	Fade(header:GetNormalTexture())
	Fade(header:GetHighlightTexture())
	TitleFace(header.ButtonText)
	CollapseButton(header.CollapseButton)
	ColumnControl(header.CollapseButton, header, 'RIGHT', 0)
	ColumnCard(header, HEADER)
end

local function CallingsHeader(header)
	FadeKeys(header, CALLINGS_ART)
	ListHeader(header)
end

-- the empty texture only makes the header grow so the card has some room below the text
local function NextObjective(header, shape)
	local objective = header.NextObjective
	local _, _, _, textX = objective.Text:GetPoint(1)
	Face(objective.Text)
	Place(objective, 'TOPLEFT', header, 'TOPLEFT', COLUMN.text - Span(header) - textX, -shape.next)
	if objective._buiPad then return end
	objective._buiPad = context.Own(objective:CreateTexture())
	objective._buiPad:SetSize(1, shape.pad + shape.bottom)
	objective._buiPad:SetPoint('TOPLEFT', objective.Text, 'BOTTOMLEFT')
end

local function CampaignHeader(header)
	FadeKeys(header, CAMPAIGN_ART)
	TitleFace(header.Text)
	Face(header.Progress)
	CollapseButton(header.CollapseButton)
	Resize(header.Background, header.Background:GetWidth(), 53)
	ColumnText(header.Text, header, 'LEFT', -CAMPAIGN.title)
	ColumnText(header.Progress, header, 'LEFT', -32)
	ColumnControl(header.CollapseButton, header, 'TOPRIGHT', -CAMPAIGN.title)
	NextObjective(header, CAMPAIGN)
	ColumnCard(header, CAMPAIGN)
end

local function MinimalCampaignHeader(header)
	Fade(header.Background)
	Fade(header.Highlight)
	TitleFace(header.Text)
	CollapseButton(header.CollapseButton)
	ColumnText(header.Text, header, 'LEFT', -9)
	ColumnControl(header.CollapseButton, header, 'TOPRIGHT', -10)
	NextObjective(header, MINIMAL)
	ColumnCard(header, MINIMAL)
end

local function StoryHeader(header)
	FadeKeys(header, { 'Background', 'Divider', 'HighlightTexture' })
	TitleFace(header.Text)
	Face(header.Progress)
	ColumnText(header.Text, header, 'TOPLEFT', -20)
	ColumnCard(header, STORY)
end

local function SweepPool(pool, SkinRow)
	for row in pool:EnumerateActive() do Once(row, SkinRow) end
end

local function SweepQuestLog()
	if not QuestMapFrame:IsVisible() then return end
	SweepPool(QuestScrollFrame.titleFramePool, QuestRow)
	SweepPool(QuestScrollFrame.objectiveFramePool, ObjectiveLine)
	SweepPool(QuestScrollFrame.headerFramePool, ListHeader)
	SweepPool(QuestScrollFrame.covenantCallingsHeaderFramePool, CallingsHeader)
	SweepPool(QuestScrollFrame.campaignHeaderFramePool, CampaignHeader)
	SweepPool(QuestScrollFrame.campaignHeaderMinimalFramePool, MinimalCampaignHeader)
end

local function QuestList(scroll)
	local search, separator = scroll.SearchBox, scroll.Contents.Separator
	Fade(scroll.Background)
	Fade(scroll.Edge)
	Skin.FadeTree(scroll.BorderFrame)

	local _, _, _, _, searchY = search:GetPoint(1)
	EditBox(search)
	Place(search, 'BOTTOMLEFT', scroll, 'TOPLEFT', COLUMN.left, searchY)
	Resize(search, COLUMN.right - COLUMN.left, search:GetHeight())
	ScrollBar(scroll.ScrollBar)
	Body(scroll.EmptyText)
	Body(scroll.NoSearchResultsText)

	Fade(separator.Divider)
	if not separator._buiDivider then
		local left, right = Span(separator)
		separator._buiDivider = context.Line(separator, separator, false, COLUMN.left - left, right - COLUMN.right, nil, 'skinLine')
	end
	StoryHeader(scroll.Contents.StoryHeader)
end

local function QuestDetails(details)
	local rewards = details.RewardsFrameContainer.RewardsFrame
	FadeKeys(details, { 'Bg', 'SealMaterialBG' })
	Skin.FadeTree(details.BorderFrame)
	FadeRegions(details.BackFrame)
	Button(details.BackFrame.BackButton)
	Each(details, { 'AbandonButton', 'ShareButton', 'TrackButton' }, Button)
	ScrollBar(details.ScrollFrame.ScrollBar)
	FadeKeys(rewards, { 'Bottom', 'Top', 'Background' })
	TitleFace(rewards.Label)
end

local function CampaignOverview(overview)
	Skin.FadeTree(overview.BorderFrame)
	Fade(overview.BG)
	Fade(overview.Header.Background)
	Fade(overview.Header.TopFiligree)
	TitleFace(overview.Header.Text)
	Face(overview.Header.Progress)
	ScrollBar(overview.ScrollFrame.ScrollBar)
	Fade(overview.ScrollFrame.TopShadow)
	Fade(overview.ScrollFrame.BottomShadow)
end

local function EventRow(row)
	if row.Name then
		Face(row.Name)
		Face(row.Location)
		Fade(row.Background)
		ClearArt(row.Background)
		ClearArt(row.Background2)
		Fade(row.Highlight)
		Card(row)
	elseif row.Label then
		Skin.TipFace(row.Label, row.Background and 'title' or 'body')
		Fade(row.Background)
	end
end

local function Events(events)
	FadeRegions(events)
	Skin.FadeTree(events.BorderFrame)
	Fade(events.ScrollBox.Background)
	Body(events.ScrollBox.EmptyText)
	ScrollBar(events.ScrollBar)
	TitleFace(events.TitleText)
	Skin.SweepScrollBox(events.ScrollBox, Guard(function(row) Once(row, EventRow) end))
end

local function LegendCategory(category)
	TitleFace(category.TitleText)
	for _, button in ipairs({ category:GetChildren() }) do
		if button.Icon and button.GetFontString then
			button:GetHighlightTexture():SetBlendMode('BLEND')
			Skin.SelectedTexture(button:GetHighlightTexture(), 0.07)
			Face(button:GetFontString())
		end
	end
end

local function Legend(legend)
	Skin.FadeTree(legend.BorderFrame)
	Fade(legend.ScrollFrame.Background)
	ScrollBar(legend.ScrollFrame.ScrollBar)
	TitleFace(legend.TitleText)
	for _, category in ipairs({ legend.ScrollFrame.ScrollChild:GetChildren() }) do
		if category.TitleText then LegendCategory(category) end
	end
end

local function QuestLog(questLog)
	local session = questLog.QuestSessionManagement
	Fade(questLog.VerticalSeparator)
	QuestList(questLog.QuestsFrame.ScrollFrame)
	QuestDetails(questLog.QuestsFrame.DetailsFrame)
	CampaignOverview(questLog.QuestsFrame.CampaignOverview)
	Events(questLog.EventsFrame)
	Legend(questLog.MapLegend)
	Fade(session.BG)
	Body(session.CommandText)
	Body(session.HelpText)
	SideTabs(questLog)
end

local function SkinMap(map)
	Window(map)
	Border(map.BorderFrame)
	NavigationBar(map.NavBar)
	for _, overlay in ipairs(map.overlayFrames) do MapOverlay(overlay) end
	QuestLog(QuestMapFrame)
end

local function RefreshMap(map)
	RareScannerSearch(map)
	PlaceTomTomCoords()
	SweepQuestLog()
	RefreshSideTabs()
end

local function IsInsideQuestLog(frame)
	for _ = 1, 6 do
		if not frame then return false end
		if frame == QuestMapFrame then return true end
		frame = frame:GetParent()
	end
	return false
end

local function HookCampaignHeader(mixin, SkinHeader)
	Hook(mixin, 'SetCampaign', function(header)
		if header:GetParent() == QuestScrollFrame.Contents then Once(header, SkinHeader) end
	end)
end

local function InstallMap()
	Hook('NavBar_AddButton', OnNavButtonAdded)
	Hook('QuestLogQuests_Update', SweepQuestLog)
	Hook('QuestInfo_Display', function(_, parentFrame)
		if IsInsideQuestLog(parentFrame) then Skin.RefreshQuestInfoText() end
	end)
	Hook(QuestMapFrame, 'ValidateTabs', RefreshSideTabs)
	if TomTom and TomTom.ShowHideWorldCoords then Hook(TomTom, 'ShowHideWorldCoords', PlaceTomTomCoords) end
end

HookCampaignHeader(CampaignHeaderMixin, CampaignHeader)
HookCampaignHeader(CampaignHeaderMinimalMixin, MinimalCampaignHeader)

context.Window('WorldMapFrame', { skin = SkinMap, show = RefreshMap, install = InstallMap })

context.OnDisable(function()
	ReleaseRareScannerSearch()
	RestoreArt()
	RestoreLayout()
	if TomTomWorldFrame and TomTom.ShowHideWorldCoords then TomTom:ShowHideWorldCoords() end
end)

Skin.OnToggle('worldmap', BUI.WorldMapOverlay.RefreshAll)

local function ExtraOption(label, key)
	return {
		label = label,
		get = function() return BUI.GetDB().interface[key] == true end,
		set = function(value)
			BUI.GetDB().interface[key] = value
			BUI.WorldMapOverlay.RefreshAll()
		end,
	}
end

context.info.settings = {
	ExtraOption('Zone names on continent maps', 'worldMapZoneNames'),
	ExtraOption('Dungeon and raid pins', 'worldMapDungeonPins'),
}
