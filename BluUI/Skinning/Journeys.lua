local _, BUI = ...

local Skin = BUI.Skinning
local SELECTED, MUTED, BODY = Skin.SELECTED_COLOR, Skin.MUTED_COLOR, Skin.BODY_COLOR

local HEADING_SCALE = { small = 1.15, medium = 1.2, large = 1.3 }
local CARD_INSET = 4
local SIDE_TAB = { iconKeys = { 'selected', 'unselected' }, iconWidth = 26, iconHeight = 23, width = 34, height = 34 }

local MAIN_ART = { 'Bg', 'TopTileStreaks', 'inset', 'InsetBorderBottomLeft', 'InsetBorderBottomRight', 'InsetBorderBottom', 'InsetBorderLeft', 'InsetBorderRight' }
local THRESHOLD_ART = { 'BarBackground', 'BarBackgroundGlow', 'BarBorder', 'BarBorderGlow', 'BarFillGlow' }

local bossFills = {}

local context = Skin.Define('journeys', {
	name = 'Journeys',
	description = 'The Adventure Guide: renown cards, dungeon and raid tiles, boss lists, encounter overviews, abilities, loot tables, search and the suggested content pages.',
	icon = 'Interface/EncounterJournal/UI-EJ-PortraitIcon',
})
local Hook, Guard, Keep, Once = context.Hook, context.Guard, context.Keep, context.Once
local Fade, FadeRegions, FadeKeys, FadeStates = context.Fade, context.FadeRegions, context.FadeKeys, context.FadeStates
local Shell, Button, Close, Dropdown = context.Shell, context.Button, context.Close, context.Dropdown
local ScrollBar, Face, Body, Title = context.ScrollBar, context.Face, context.Body, context.Title

local function Label(fontString)
	Skin.TipFont(fontString, 'label')
end

local function Heading(fontString, scale)
	Skin.TipFont(fontString, 'title', scale)
end

local function PictureTitle(fontString, scale)
	Heading(fontString, scale)
	BUI.Pixel.ShadowText(fontString, 1, 1)
end

local function SetColor(fontString, color)
	fontString:SetTextColor(unpack(color))
end

local function List(list, SkinRow)
	ScrollBar(list.ScrollBar)
	Skin.SweepScrollBox(list.ScrollBox, Guard(SkinRow))
end

local function MainFrame(frame)
	Fade(frame.NineSlice)
	FadeKeys(frame, MAIN_ART)
	FadeRegions(frame)
	Fade(frame.PortraitContainer.portrait)
	Shell(frame)
	Title(frame.TitleContainer.TitleText)
	Close(frame.CloseButton)
	Dropdown(frame.LootJournalViewDropdown)
end

local function NavButtonArt(button)
	FadeRegions(button)
	FadeStates(button)
	Shell(button)
	Body(button.text)
	Skin.TipNavArrow(button.MenuArrowButton)
end

local function NavButton(button)
	Once(button, NavButtonArt)
end

local function OnNavButtonAdded(navBar)
	if navBar == EncounterJournal.navBar then NavButton(navBar.navList[#navBar.navList]) end
end

local function NavigationBar(navBar)
	FadeRegions(navBar)
	Fade(navBar.overlay)
	NavButton(navBar.homeButton)
	for _, button in ipairs(navBar.navList) do NavButton(button) end
end

local function SearchResultArt(row)
	FadeStates(row)
	Fade(row.iconFrame)
	Skin.SquareIcon(row, row.icon)
	Heading(row.name, HEADING_SCALE.small)
	Label(row.path)
	Label(row.resultType)
end

local function SearchResult(row)
	Once(row, SearchResultArt)
end

local function Search(frame)
	context.EditBox(frame.searchBox)
	FadeRegions(frame.searchResults)
	Shell(frame.searchResults)
	List(frame.searchResults, SearchResult)
end

local function TileArt(tile)
	FadeStates(tile)
	Skin.TipIconFrame(tile, tile.bgImage)
	PictureTitle(tile.name, HEADING_SCALE.medium)
	Body(tile.range)
end

local function InstanceTile(tile)
	Once(tile, TileArt)
end

local function InstanceSelect(select)
	FadeKeys(select, { 'bg', 'evergreenBg' })
	Heading(select.Title, HEADING_SCALE.medium)
	Dropdown(select.ExpansionDropdown)
	List(select, InstanceTile)
end

local function RefreshSideTabs()
	local page = EncounterJournal.encounter.info
	local tabs = { page.overviewTab, page.lootTab, page.bossTab, page.modelTab }
	for index, tab in ipairs(tabs) do
		context.SideTab(tab, SIDE_TAB)
		Skin.SetSideTabSelected(tab, page.tab == index)
	end
	Skin.LayoutSideTabs(page, tabs, -6)
end

local function OnTabEnabled(tab, isEnabled)
	if not tab._buiSideTab then return end
	tab.selected:SetAlpha(isEnabled and 1 or 0.35)
	tab.unselected:SetAlpha(isEnabled and 1 or 0.35)
end

-- the picked boss is only a locked highlight at Blizzard
local function BossFill(button)
	local fill = Keep(button:CreateTexture(nil, 'ARTWORK', nil, -1))
	fill:SetAllPoints(button)
	fill:Hide()
	table.insert(bossFills, fill)
	Hook(button, 'LockHighlight', function() fill:Show() end)
	Hook(button, 'UnlockHighlight', function() fill:Hide() end)
	return fill
end

local function BossArt(button)
	Button(button, 1.2)
end

local function BossButton(button)
	Once(button, BossArt)
	button._buiBossFill = button._buiBossFill or BossFill(button)
	Skin.SelectedTexture(button._buiBossFill, 0.12)
	button._buiBossFill:SetShown(EncounterJournal.encounterID == button.encounterID)
end

local function RefreshLootQuality(item)
	Skin.SetIconEdgeQuality(item.icon, item.IconBorder)
end

local function LootArt(item)
	Keep(item.icon)
	FadeKeys(item, { 'bossTexture', 'bosslessTexture' })
	Fade(item.IconBorder)
	Skin.SquareIcon(item, item.icon)
	Skin.TipFace(item.name, 'title')
	Body(item.armorType)
	Body(item.slot)
	Body(item.boss)
	Shell(item, 1)
end

local function LootRow(item)
	if not item.IconBorder then return end
	Once(item, LootArt)
	if not item._buiLoot then
		item._buiLoot = true
		Hook(item, 'Init', RefreshLootQuality)
	end
	RefreshLootQuality(item)
end

local function PaintAbilityHeader(button)
	SetColor(button.title, button:GetParent().expanded and SELECTED or MUTED)
	SetColor(button.expandedIcon, BODY)
end

local function AbilityArt(header)
	local button = header.button
	Keep(button.abilityIcon)
	Button(button)
	for _, child in ipairs({ button:GetChildren() }) do
		Keep(child.icon)
		FadeRegions(child)
	end
	Skin.TipFace(button.expandedIcon, 'title')
	Skin.TipFace(button.title, 'title')
	Body(header.description)
	Fade(header.descriptionBG)
	Fade(header.descriptionBGBottom)
	Body(header.overviewDescription.Text)
end

local function AbilityHeader(header)
	local button = header.button
	Once(header, AbilityArt)
	if not header._buiHeader then
		header._buiHeader = true
		button:HookScript('OnShow', Guard(PaintAbilityHeader))
	end
	PaintAbilityHeader(button)
end

local function SweepAbilityHeaders()
	local encounter = EncounterJournal.encounter
	for _, header in pairs(encounter.usedHeaders) do AbilityHeader(header) end
	for _, header in ipairs(encounter.overviewFrame.overviews) do AbilityHeader(header) end
end

local function OnBullets(object)
	for _, bullet in ipairs(object:GetParent().Bullets or {}) do
		if not bullet._buiBullet then
			bullet._buiBullet = true
			Body(bullet.Text)
			bullet.Bullet:SetSize(4, 4)
			Skin.SelectedTexture(bullet.Bullet, 1)
		end
	end
end

local function PaintLore()
	EncounterJournal.encounter.instance.LoreScrollingFont:SetTextColor(CreateColor(BODY[1], BODY[2], BODY[3]))
end

local function OnInstanceDisplayed()
	RefreshSideTabs()
	PaintLore()
end

local function PlaceFilteredLoot()
	local loot = EncounterJournal.encounter.info.LootContainer
	if not loot.classClearFilter:IsShown() then return end
	loot.ScrollBox:SetPoint('TOPLEFT', loot.classClearFilter, 'BOTTOMLEFT', 14, -4)
end

local function InstancePage(instance)
	Keep(instance.loreBG)
	FadeRegions(instance)
	PictureTitle(instance.title, 1.6)
	Keep(instance.mapButton.texture)
	FadeRegions(instance.mapButton)
	Body(_G[instance.mapButton:GetName() .. 'Text'])
	ScrollBar(instance.LoreScrollBar)
	PaintLore()
end

local function OverviewPage(scroll)
	local page = scroll.child
	ScrollBar(scroll.ScrollBar)
	Body(page.loreDescription)
	Fade(page.header)
	Title(_G[page:GetName() .. 'Title'])
	Body(page.overviewDescription.Text)
end

local function LootPage(loot)
	local clearFilter = loot.classClearFilter
	Dropdown(loot.filter)
	Dropdown(loot.slotFilter)
	FadeRegions(clearFilter)
	Shell(clearFilter)
	Face(clearFilter.text)
	Close((clearFilter:GetChildren()))
	List(loot, LootRow)
end

local function EncounterPage(page)
	Keep(page.difficultyIcon)
	FadeRegions(page)
	Shell(page)
	Heading(page.encounterTitle, HEADING_SCALE.medium)
	Heading(page.instanceTitle, HEADING_SCALE.medium)
	Keep(page.instanceButton.icon)
	FadeRegions(page.instanceButton)
	Dropdown(page.difficulty)
	ScrollBar(page.BossesScrollBar)
	Skin.SweepScrollBox(page.BossesScrollBox, Guard(BossButton))

	OverviewPage(page.overviewScroll)
	ScrollBar(page.detailsScroll.ScrollBar)
	Body(page.detailsScroll.child.description)
	LootPage(page.LootContainer)
	FadeRegions(page.model)
	PictureTitle(page.model.imageTitle)
	RefreshSideTabs()
end

local function CardArt(card)
	FadeStates(card)
	Shell(card, CARD_INSET)
	Heading(card.RenownCardFactionName or card.JourneyCardName, HEADING_SCALE.small)
	Body(card.RenownCardFactionLevel or card.JourneyCardLevel)
end

local function JourneyCard(card)
	Once(card, CardArt)
	if card._buiCard then return end
	card._buiCard = true
	card:HookScript('OnEnter', Guard(function() Skin.TipShellEdges(card, Skin.HoverColor()) end))
	card:HookScript('OnLeave', Guard(function() Skin.TipShellEdges(card, false) end))
end

local function JourneyDivider(entry)
	Fade(entry.CategoryDivider)
	entry._buiDivider = entry._buiDivider or context.Line(entry, entry, false, 14, 31)
end

local function JourneyEntry(entry)
	if entry.RenownCardFactionName or entry.JourneyCardName then
		JourneyCard(entry)
	elseif entry.CategoryName then
		Heading(entry.CategoryName, HEADING_SCALE.large)
	elseif entry.CategoryDivider then
		JourneyDivider(entry)
	end
end

local function Journeys(journeys)
	ScrollBar(journeys.ScrollBar)
	Skin.FadeTree(journeys.BorderFrame)
	Skin.SweepScrollBox(journeys.JourneysList, Guard(JourneyEntry))
	Button(journeys.JourneyProgress.OverviewBtn)
	Button(journeys.JourneyOverview.OverviewBtn)
end

-- finished ones get our grey, the rest keep Blizzard's color
local function OnActivityTextColor(texts, activity)
	if activity and activity.completed then
		Label(texts.NameText)
		Label(texts.ConditionsText)
	else
		Skin.TipFace(texts.NameText, 'title')
		Face(texts.ConditionsText)
	end
end

local function ActivityArt(row)
	Fade(row:GetNormalTexture())
	Fade(row.Ribbon)
	Fade(row.RibbonStacked)
	row:GetHighlightTexture():SetBlendMode('BLEND')
	row:GetHighlightTexture():SetColorTexture(1, 1, 1, 0.07)
	Shell(row, CARD_INSET)
	Title(row.Points)
	OnActivityTextColor(row.TextContainer)
end

local function ActivityRow(row)
	Once(row, ActivityArt)
	if row._buiActivity then return end
	row._buiActivity = true
	Hook(row.TextContainer, 'UpdateTextColor', OnActivityTextColor)
end

local function ThresholdArt(threshold)
	FadeKeys(threshold, THRESHOLD_ART)
	Fade(threshold.BarEnd.line)
	Shell(threshold)
	for _, bar in ipairs({ threshold.ThresholdBar, threshold.BonusThresholdBar }) do
		bar:SetStatusBarTexture(BUI.GetGlobalTexture())
		bar:SetStatusBarColor(SELECTED[1], SELECTED[2], SELECTED[3], 1)
	end
	Body(threshold.TextContainer.Points)
	Body(threshold.TextContainer.ProgressText)
end

local function ThresholdBar(threshold)
	Once(threshold, ThresholdArt)
end

local function MonthlyActivities(monthly)
	ScrollBar(monthly.FilterList.ScrollBar)
	FadeRegions(monthly.ThemeContainer)
	Heading(monthly.HeaderContainer.Title, HEADING_SCALE.large)
	Body(monthly.HeaderContainer.Month)
	Body(monthly.HeaderContainer.TimeLeft)
	ThresholdBar(monthly.ThresholdContainer)
	List(monthly, ActivityRow)
end

local function Suggestions(suggestions)
	for index = 1, 3 do
		local suggestion = suggestions['Suggestion' .. index]
		Button(suggestion.button)
		Skin.TipFaceTree(suggestion.title, 1, 'title')
		Skin.TipFaceTree(suggestion.description, 1)
	end
end

local function SkinFrame(frame)
	MainFrame(frame)
	Search(frame)
	NavigationBar(frame.navBar)
	Skin.RegisterTabStrip(frame, {
		frame.JourneysTab,
		frame.MonthlyActivitiesTab,
		frame.suggestTab,
		frame.dungeonsTab,
		frame.raidsTab,
		frame.LootJournalTab,
		frame.TutorialsTab,
	}, context)
	InstanceSelect(frame.instanceSelect)
	InstancePage(frame.encounter.instance)
	EncounterPage(frame.encounter.info)
	SweepAbilityHeaders()
	Journeys(frame.JourneysFrame)
	MonthlyActivities(frame.MonthlyActivitiesFrame)
	Suggestions(frame.suggestFrame)
end

local function ShowFrame(frame)
	Skin.RefreshTabStrip(frame)
	RefreshSideTabs()
	PlaceFilteredLoot()
end

local function InstallHooks()
	Hook('NavBar_AddButton', OnNavButtonAdded)
	Hook('EncounterJournal_SetTab', RefreshSideTabs)
	Hook('EncounterJournal_SetTabEnabled', OnTabEnabled)
	Hook('EncounterJournal_DisplayInstance', OnInstanceDisplayed)
	Hook('EncounterJournal_UpdateFilterString', PlaceFilteredLoot)
	Hook('EncounterJournal_ToggleHeaders', SweepAbilityHeaders)
	Hook('EncounterJournal_SetUpOverview', SweepAbilityHeaders)
	Hook('EncounterJournal_SetBullets', OnBullets)
end

context.Window('EncounterJournal', { install = InstallHooks, skin = SkinFrame, show = ShowFrame })

context.OnDisable(function()
	for _, fill in ipairs(bossFills) do fill:Hide() end
end)
