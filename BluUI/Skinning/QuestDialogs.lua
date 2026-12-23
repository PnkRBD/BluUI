local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning
local Painter = BUI.Painter

local QUEST_TITLE_SCALE = 1.25
local SECTION_SCALE = 1.1
local PANEL = { inset = 6, top = -65, bottom = 28, barInset = 4, barLevel = 10, rowPad = 10, iconX = 3 }
local GREETING = { pad = 8, textGap = 4, breakX = 22 }
local GOSSIP = { pad = 8, spacing = 12, divider = 1, barSpace = 20 }
local GREETING_CARD = { left = GREETING.pad, right = GREETING.pad }
local GOSSIP_CARD = { top = -5, bottom = -5 }
local ITEM_HIGHLIGHT = { x = 8, y = -7, width = 147, height = 41, alpha = 0.12 }
local HTML_SIZES = { P = 12, H1 = 16, H2 = 14, H3 = 13 }
local PROGRESS_ITEMS = 6
local SHORT_MONEY_COLOR = { 0.9, 0.35, 0.35, 1 }
local COMPLETE_SUFFIX = '(' .. COMPLETE .. ')'

local QUEST_PANELS = { 'QuestFrameGreetingPanel', 'QuestFrameDetailPanel', 'QuestFrameProgressPanel', 'QuestFrameRewardPanel' }
local QUEST_SCROLLS = { 'QuestGreetingScrollFrame', 'QuestDetailScrollFrame', 'QuestProgressScrollFrame', 'QuestRewardScrollFrame' }
local QUEST_BUTTONS = {
	'QuestFrameAcceptButton', 'QuestFrameDeclineButton', 'QuestFrameCompleteButton',
	'QuestFrameGoodbyeButton', 'QuestFrameCompleteQuestButton', 'QuestFrameGreetingGoodbyeButton',
}
local PANEL_TEXTS = {
	GreetingText = { kind = 'body', scale = 1 },
	QuestProgressText = { kind = 'body', scale = 1 },
	CurrentQuestsText = { kind = 'title', scale = SECTION_SCALE },
	AvailableQuestsText = { kind = 'title', scale = SECTION_SCALE },
	QuestProgressRequiredItemsText = { kind = 'title', scale = SECTION_SCALE },
	QuestProgressTitleText = { kind = 'title', scale = QUEST_TITLE_SCALE },
}
local INFO_HEADERS = { 'QuestInfoDescriptionHeader', 'QuestInfoObjectivesHeader' }
local INFO_BODIES = {
	'QuestInfoQuestType', 'QuestInfoObjectivesText', 'QuestInfoRewardText', 'QuestInfoGroupSize',
	'QuestInfoDescriptionText', 'QuestInfoTimerText', 'QuestInfoSpellObjectiveLearnLabel',
}
local REWARD_TEXTS = { 'ItemChooseText', 'ItemReceiveText', 'PlayerTitleText', 'QuestSessionBonusReward' }
local REWARD_ITEMS = { 'HonorFrame', 'WarModeBonusFrame', 'ArtifactXPFrame', 'SkillPointFrame' }
local REWARD_ART = { 'NameFrame', 'IconOverlay', 'IconOverlay2', 'IconBorder' }
local COINS = { 'GoldButton', 'SilverButton', 'CopperButton' }
local PLAYER_TITLE_ART = { 'FrameLeft', 'FrameCenter', 'FrameRight' }
local FRIENDSHIP_ART = { 'BarBorder', 'BarRingBackground', 'BarCircle', 'Notch1', 'Notch2', 'Notch3', 'Notch4' }
local MODEL_SCENE_ART = { 'ModelBackground', 'ModelNameDivider', 'ModelNameBackground', 'ShadowOverlay', 'Border', 'TopBarBg' }
local GOSSIP_MEASURES = { 'greetingTextFrame', 'titleOptionButton', 'availableQuestButton', 'activeQuestButton' }
local ADVENTURE_ART = { 'Background', 'Rewards' }

local context = Skin.Define('questdialogs', {
	name = 'Quest Dialogs',
	description = 'NPC quest offers, turn-ins, gossip menus, readable books and the quest offers on the Prey scouting map: dark shells, library style text and buttons, and framed reward icons. Only visible while talking to an NPC or reading an object, so there is no preview.',
	icon = 'Interface/QuestFrame/UI-QuestLog-BookIcon',
	newLook = true,
})
local Hook, Guard, Enabled = context.Hook, context.Guard, context.Enabled
local Fade, FadeRegions, FadeKeys = context.Fade, context.FadeRegions, context.FadeKeys
local Shell, Card, Button, ScrollBar = context.Shell, context.Card, context.Button, context.ScrollBar
local Title, Body, Face = context.Title, context.Body, context.Face

local panelTexts, questParents = {}, {}
local breakLine

local function FadeArtExcept(frame, first, second)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region ~= first and region ~= second and region:IsObjectType('Texture') and not region:IsObjectType('MaskTexture') then Fade(region) end
	end
end

local function FaceMoney(frame)
	for _, key in ipairs(COINS) do Face(frame[key].Text) end
end

local function WidenScroll(frame, scroll, scrollBar)
	scroll:ClearAllPoints()
	scroll:SetPoint('TOPLEFT', frame, 'TOPLEFT', PANEL.inset, PANEL.top)
	scroll:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -PANEL.inset, PANEL.bottom)

	scrollBar:ClearAllPoints()
	scrollBar:SetPoint('TOPRIGHT', scroll, 'TOPRIGHT', -PANEL.barInset, -PANEL.barInset)
	scrollBar:SetPoint('BOTTOMRIGHT', scroll, 'BOTTOMRIGHT', -PANEL.barInset, PANEL.barInset)
	scrollBar:SetFrameLevel(scroll:GetFrameLevel() + PANEL.barLevel)
	scrollBar:SetHideIfUnscrollable(true)
	Fade(scrollBar.Back)
	Fade(scrollBar.Forward)
end

local function SkinFriendshipBar(bar)
	FadeKeys(bar, FRIENDSHIP_ART)
	FadeArtExcept(bar, bar.icon, bar.Bar)
	bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	Shell(bar)
end

local function SkinListRow(button, inset)
	local text = button:GetFontString()
	text:SetFixedColor(true)
	Body(text)
	Fade(button:GetHighlightTexture())
	Card(button, inset)
end

local function SkinRewardItem(button)
	if button._buiRewardIcon then return end
	button._buiRewardIcon = true
	for _, key in ipairs(REWARD_ART) do Fade(button[key]) end
	Skin.SquareIcon(button, button.Icon)
	Face(button.Name)
	Skin.TipCount(button.Count)
end

local function SkinSpellReward(button)
	if button._buiSpellReward then return end
	button._buiSpellReward = true
	FadeArtExcept(button, button.Icon)
	Skin.SquareIcon(button, button.Icon)
	Face(button.Name)
end

local function SkinFollowerReward(button)
	if button._buiFollowerReward then return end
	button._buiFollowerReward = true
	Fade(button.BG)
	Face(button.Name)
end

local function SkinReputationReward(button)
	if button._buiReputationReward then return end
	button._buiReputationReward = true
	Fade(button.NameFrame)
	Skin.SquareIcon(button, button.Icon)
	Face(button.Name)
	Face(button.RewardAmount)
end

local function SkinItemHighlight(highlight)
	if highlight._buiItemHighlight then return end
	highlight._buiItemHighlight = true
	FadeRegions(highlight)
	local fill = context.Keep(highlight:CreateTexture(nil, 'BACKGROUND'))
	fill:SetPoint('TOPLEFT', highlight, 'TOPLEFT', ITEM_HIGHLIGHT.x, ITEM_HIGHLIGHT.y)
	fill:SetSize(ITEM_HIGHLIGHT.width, ITEM_HIGHLIGHT.height)
	Skin.SelectedTexture(fill, ITEM_HIGHLIGHT.alpha)
end

local function SkinRewards(rewards)
	for _, key in ipairs(REWARD_ITEMS) do SkinRewardItem(rewards[key]) end
	Fade(rewards.ArtifactXPFrame.Overlay)

	local skill = rewards.SkillPointFrame
	Fade(skill.CircleBackground)
	Fade(skill.CircleBackgroundGlow)
	Face(skill.ValueText)

	local playerTitle = rewards.TitleFrame
	FadeKeys(playerTitle, PLAYER_TITLE_ART)
	Skin.SquareIcon(playerTitle, playerTitle.Icon)
	Face(playerTitle.Name)

	Face(rewards.XPFrame.ValueText)
	FaceMoney(rewards.MoneyFrame)
	SkinItemHighlight(rewards.ItemHighlight)
end

local function RefreshQualityEdge(button)
	Skin.SetIconEdgeQuality(button.Icon, button.IconBorder)
end

local function OnItemButtonQuality(button)
	if button._buiRewardIcon then RefreshQualityEdge(button) end
end

local function RefreshRewards()
	local rewards = QuestInfoRewardsFrame
	for _, button in ipairs(rewards.RewardButtons) do
		SkinRewardItem(button)
		RefreshQualityEdge(button)
	end
	for header in rewards.spellHeaderPool:EnumerateActive() do Body(header) end
	for button in rewards.spellRewardPool:EnumerateActive() do SkinSpellReward(button) end
	for button in rewards.followerRewardPool:EnumerateActive() do SkinFollowerReward(button) end
	for button in rewards.reputationRewardPool:EnumerateActive() do SkinReputationReward(button) end
end

-- finished lines only differ by the word Blizzard puts behind them
local function RefreshObjectives()
	for _, objective in ipairs(QuestInfoObjectivesFrame.Objectives) do
		if objective:IsShown() then
			local isFinished = objective:GetText():sub(-#COMPLETE_SUFFIX) == COMPLETE_SUFFIX
			Skin.TipFont(objective, isFinished and 'label' or 'body')
		end
	end
end

local function RefreshMoneyLabel(label, required)
	Body(label)
	if required > GetMoney() then label:SetTextColor(unpack(SHORT_MONEY_COLOR)) end
end

local function RefreshQuestInfo()
	Skin.TipFont(QuestInfoTitleHeader, 'title', QUEST_TITLE_SCALE)
	for _, name in ipairs(INFO_HEADERS) do Skin.TipFont(_G[name], 'title', SECTION_SCALE) end
	for _, name in ipairs(INFO_BODIES) do Body(_G[name]) end

	local rewards = QuestInfoRewardsFrame
	Skin.TipFont(rewards.Header, 'title', SECTION_SCALE)
	for _, key in ipairs(REWARD_TEXTS) do Body(rewards[key]) end
	Body(rewards.XPFrame.ReceiveText)

	RefreshMoneyLabel(QuestInfoRequiredMoneyText, C_QuestLog.GetRequiredMoney())
	RefreshObjectives()
	RefreshRewards()
end
Skin.RefreshQuestInfoText = RefreshQuestInfo

-- the quest log borrows these same texts, WorldMap.lua looks after them there
local function IsOnQuestFrame()
	return questParents[QuestInfoRewardsFrame:GetParent()] == true
end

local function OnQuestInfo(_, parentFrame)
	if questParents[parentFrame] then RefreshQuestInfo() end
end

local function OnRewards()
	if IsOnQuestFrame() then RefreshRewards() end
end

local function RefreshPanelText(fontString)
	local style = panelTexts[fontString]
	if style then Skin.TipFont(fontString, style.kind, style.scale) end
end

local function GreetingWidth()
	return QuestFrame:GetWidth() - 2 * PANEL.inset
end

local function LayoutGreetingRow(button, width)
	SkinListRow(button, GREETING_CARD)
	button:SetWidth(width)

	local icon, text = button.Icon, button:GetFontString()
	icon:ClearAllPoints()
	icon:SetPoint('LEFT', GREETING.pad + PANEL.iconX, 0)
	text:ClearAllPoints()
	text:SetPoint('LEFT', icon, 'RIGHT', GREETING.textGap, 0)
	text:SetPoint('RIGHT', -GREETING.pad - PANEL.iconX, 0)
	button:SetHeight(math.max(button:GetTextHeight() + 2, icon:GetHeight()) + PANEL.rowPad)
end

local function RefreshGreeting()
	local width = GreetingWidth()
	for button in QuestFrameGreetingPanel.titleButtonPool:EnumerateActive() do LayoutGreetingRow(button, width) end
	breakLine:SetShown(QuestGreetingFrameHorizontalBreak:IsShown())
end

local function CreateBreakLine()
	local texture = QuestGreetingFrameHorizontalBreak
	local left = GREETING.pad - GREETING.breakX
	local right = GREETING.breakX + texture:GetWidth() - GreetingWidth() + GREETING.pad
	breakLine = context.Line(texture:GetParent(), texture, false, left, right)
end

local function RefreshProgress()
	RefreshMoneyLabel(QuestProgressRequiredMoneyText, GetQuestMoneyToGet())
	for index = 1, PROGRESS_ITEMS do RefreshQualityEdge(_G['QuestProgressItem' .. index]) end
end

local function SkinModelScene()
	FadeKeys(QuestModelScene, MODEL_SCENE_ART)
	Shell(QuestModelScene)
	Title(QuestNPCModelNameText)
	Fade(QuestModelScene.ModelTextFrame.TextBackground)
	Shell(QuestModelScene.ModelTextFrame)
	Body(QuestNPCModelText)
	ScrollBar(QuestNPCModelTextScrollFrame.ScrollBar)
end

local function SkinQuestFrame(frame)
	context.Chrome(frame)
	Fade(QuestFramePortrait)
	Skin.TipFont(frame.AccountCompletedNotice.Text, 'label')
	SkinFriendshipBar(frame.FriendshipStatusBar)
	for _, name in ipairs(QUEST_PANELS) do FadeRegions(_G[name]) end
	for _, name in ipairs(QUEST_SCROLLS) do
		local scroll = _G[name]
		FadeRegions(scroll)
		Shell(scroll)
		ScrollBar(scroll.ScrollBar)
		WidenScroll(frame, scroll, scroll.ScrollBar)
	end
	for _, name in ipairs(QUEST_BUTTONS) do Button(_G[name]) end

	for fontString in pairs(panelTexts) do RefreshPanelText(fontString) end
	Fade(QuestGreetingFrameHorizontalBreak)
	Skin.TipFont(QuestProgressRequiredMoneyText, 'label')
	FaceMoney(QuestProgressRequiredMoneyFrame)
	for index = 1, PROGRESS_ITEMS do SkinRewardItem(_G['QuestProgressItem' .. index]) end
	SkinRewards(QuestInfoRewardsFrame)
	SkinSpellReward(QuestInfoSpellObjectiveFrame)
	FaceMoney(QuestInfoRequiredMoneyDisplay)
	SkinModelScene()
end

local function ShowQuestFrame()
	if QuestFrameGreetingPanel:IsShown() then RefreshGreeting() end
	if QuestFrameProgressPanel:IsShown() then RefreshProgress() end
	if IsOnQuestFrame() then RefreshQuestInfo() end
end

local function HookQuestFrame()
	for name, style in pairs(PANEL_TEXTS) do panelTexts[_G[name]] = style end
	questParents[QuestDetailScrollChildFrame] = true
	questParents[QuestRewardScrollChildFrame] = true
	CreateBreakLine()
	QuestFrameGreetingPanel:HookScript('OnShow', Guard(RefreshGreeting))
	Hook('QuestInfo_Display', OnQuestInfo)
	Hook('QuestInfo_ShowRewards', OnRewards)
	Hook('QuestFrame_SetTextColor', RefreshPanelText)
	Hook('QuestFrame_SetTitleTextColor', RefreshPanelText)
	Hook('QuestFrameProgressItems_Update', RefreshProgress)
	Hook('SetItemButtonQuality', OnItemButtonQuality)
end

local function SkinGossipRow(row)
	local greeting = row.GreetingText
	if greeting then
		greeting:SetFixedColor(true)
		Body(greeting)
		greeting:ClearAllPoints()
		greeting:SetPoint('TOPLEFT', PANEL.iconX, 0)
	elseif row.GetFontString then
		SkinListRow(row, GOSSIP_CARD)
		row.Icon:ClearAllPoints()
		row.Icon:SetPoint('LEFT', row, 'LEFT', PANEL.iconX, 0)
	end
end

local function FaceGossipMeasure(measure)
	if not measure or measure._buiMeasure then return false end
	measure._buiMeasure = true
	if measure.GreetingText then
		Face(measure.GreetingText)
	elseif measure.GetFontString then
		Face(measure:GetFontString())
	end
	return true
end

-- Blizzard sizes the rows with spare copies of them, those need our font too or the text won't fit
local function FaceGossipMeasures(scrollBox)
	local provider = scrollBox:GetDataProvider()
	if not provider then return end
	local isChanged = false
	for _, elementData in provider:EnumerateEntireRange() do
		for _, key in ipairs(GOSSIP_MEASURES) do
			if FaceGossipMeasure(elementData[key]) then isChanged = true end
		end
	end
	if isChanged then scrollBox:Rebuild(ScrollBoxConstants.RetainScrollPosition) end
end

local function RefreshGossip()
	local scrollBox = GossipFrame.GreetingPanel.ScrollBox
	Skin.ForEachScrollFrame(scrollBox, SkinGossipRow)
	FaceGossipMeasures(scrollBox)
end

local function PadGossip(scrollBox, scrollBar)
	local right = scrollBar:IsShown() and GOSSIP.barSpace or GOSSIP.pad
	scrollBox:GetView():SetPadding(GOSSIP.pad, GOSSIP.pad, GOSSIP.pad, right, GOSSIP.spacing)
end

local function ShapeGossip(scrollBox, scrollBar)
	local view = scrollBox:GetView()
	local Measure = view:GetElementExtentCalculator()
	view:SetElementExtentCalculator(function(dataIndex, elementData)
		if Enabled() and elementData.buttonType == GOSSIP_BUTTON_TYPE_DIVIDER then return GOSSIP.divider end
		return Measure(dataIndex, elementData)
	end)

	PadGossip(scrollBox, scrollBar)
	local function Repad()
		PadGossip(scrollBox, scrollBar)
		scrollBox:FullUpdate()
	end
	scrollBar:HookScript('OnShow', Repad)
	scrollBar:HookScript('OnHide', Repad)
	if view:GetDataProvider() then scrollBox:Rebuild(ScrollBoxConstants.RetainScrollPosition) end
end

local function SkinGossipFrame(frame)
	local panel = frame.GreetingPanel
	context.Chrome(frame)
	SkinFriendshipBar(frame.FriendshipStatusBar)
	FadeRegions(panel)
	Shell(panel.ScrollBox)
	ScrollBar(panel.ScrollBar)
	WidenScroll(frame, panel.ScrollBox, panel.ScrollBar)
	Button(panel.GoodbyeButton)
	ShapeGossip(panel.ScrollBox, panel.ScrollBar)
	Skin.SweepScrollBox(panel.ScrollBox, Guard(SkinGossipRow))
end

local function HookGossip(frame)
	Hook(frame, 'Update', function()
		if frame:IsShown() then RefreshGossip() end
	end)
end

-- the page is built on QuestFont, that one never gets slug
local function RefreshPage()
	for element, size in pairs(HTML_SIZES) do
		ItemTextPageText:SetFont(element, BUILib.Font, size, '')
		ItemTextPageText:SetTextColor(element, Painter.Color('skinText'))
	end
end

local function SkinBook(frame)
	context.Chrome(frame)
	Body(ItemTextCurrentPage)
	Shell(ItemTextScrollFrame)
	ScrollBar(ItemTextScrollFrame.ScrollBar)
	RefreshPage()
	context.PageButton(ItemTextPrevPageButton, 'previous')
	context.PageButton(ItemTextNextPageButton, 'next')

	local bar, color = ItemTextStatusBar, Skin.SELECTED_COLOR
	FadeRegions(bar)
	bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	bar:SetStatusBarColor(color[1], color[2], color[3], 1)
	Shell(bar)
end

local function HookBook(frame)
	frame:HookScript('OnEvent', Guard(function(_, event)
		if event == 'ITEM_TEXT_BEGIN' then RefreshPage() end
	end))
end

local function RefreshAdventure(dialog)
	for reward in dialog.rewardPool:EnumerateActive() do
		Fade(reward.ItemNameBG)
		Fade(reward.Overlay)
		Skin.SquareIcon(reward, reward.Icon)
		Face(reward.Name)
		Skin.TipCount(reward.Count)
	end
end

local function SkinAdventure(dialog)
	FadeKeys(dialog, ADVENTURE_ART)
	Shell(dialog)
	context.Close(dialog.CloseButton)
	Button(dialog.AcceptButton)
	Button(dialog.DeclineButton)
	ScrollBar(dialog.Details.ScrollBar)

	local child = dialog.Details.Child
	Skin.TipFont(child.TitleHeader, 'title', QUEST_TITLE_SCALE)
	Skin.TipFont(child.ObjectivesHeader, 'title', SECTION_SCALE)
	Body(child.DescriptionText)
	Body(child.ObjectivesText)
	Skin.TipFont(dialog.RewardsHeader, 'title', SECTION_SCALE)
	SkinModelScene()
end

local function HookAdventure(dialog)
	Hook(dialog, 'RefreshRewards', function()
		if dialog:IsShown() then RefreshAdventure(dialog) end
	end)
end

context.Window('QuestFrame', { install = HookQuestFrame, skin = SkinQuestFrame, show = ShowQuestFrame })
context.Window('GossipFrame', { install = HookGossip, skin = SkinGossipFrame, show = RefreshGossip })
context.Window('ItemTextFrame', { install = HookBook, skin = SkinBook, show = RefreshPage })
context.Window('AdventureMapQuestChoiceDialog', { install = HookAdventure, skin = SkinAdventure, show = RefreshAdventure })
