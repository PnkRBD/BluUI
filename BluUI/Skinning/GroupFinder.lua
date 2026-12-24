local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Painter = BUI.Painter
local Skin = BUI.Skinning
local SELECTED = Skin.SELECTED_COLOR

local GROUP_BUTTONS, PVP_BUTTONS = 4, 5
local HOVER_ALPHA = 0.06
local PICKED_ALPHA = 0.12
local ACTIVITY_TEXT_SIZE = 14
local BOTTOM_ROW_PAD = 8
local SEARCH_ROW = { height = 22, minHeight = 8, gap = 6, top = -58 }

local BOTTOM_POINTS = { BOTTOM = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }
local TOP_POINTS = { TOP = true, TOPLEFT = true, TOPRIGHT = true }

local LIST_OPTIONS = { 'ItemLevel', 'MythicPlusRating', 'PVPRating', 'PvpItemLevel', 'VoiceChat', 'PrivateGroup', 'CrossFactionGroup' }
local APPLICANT_HEADERS = { 'NameColumnHeader', 'RoleColumnHeader', 'ItemLevelColumnHeader', 'RatingColumnHeader' }
local HONOR_BUTTONS = { 'RandomBGButton', 'RandomEpicBGButton', 'Arena1Button', 'BrawlButton', 'BrawlButton2' }
local CONQUEST_BUTTONS = { 'RatedSoloShuffle', 'RatedBGBlitz', 'Arena2v2', 'Arena3v3', 'RatedBG' }
local BONUS_ART = { 'ShadowOverlay', 'WorldBattlesTexture' }

local pickedPvpButton

local context = Skin.Define('groupfinder', {
	name = 'Group Finder',
	description = 'Dungeons & Raids, PvP and Mythic+ window with its side menu, queue panels and Premade Groups.',
	icon = 'Interface/LFGFrame/UI-LFG-PORTRAIT',
	newLook = true,
})
local Hook, Keep, Once = context.Hook, context.Keep, context.Once
local Fade, FadeRegions, FadeKeys, FadeArt = context.Fade, context.FadeRegions, context.FadeKeys, context.FadeArt
local Shell, Button, Dropdown, EditBox, CheckBox = context.Shell, context.Button, context.Dropdown, context.EditBox, context.CheckBox
local ScrollBar, Face, Title, Body = context.ScrollBar, context.Face, context.Title, context.Body

local function Each(frame, keys, SkinPiece)
	for _, key in ipairs(keys) do SkinPiece(frame[key]) end
end

local function FaceSize(fontString, size)
	if not fontString then return end
	fontString:SetShadowColor(0, 0, 0, 0)
	BUI.SetFont(fontString, BUILib.Font, size, '')
end

local function FillInside(texture, parent)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', parent, 'TOPLEFT', 1, -1)
	texture:SetPoint('BOTTOMRIGHT', parent, 'BOTTOMRIGHT', -1, 1)
end

local function WhiteHover(texture, button)
	texture:SetColorTexture(1, 1, 1, HOVER_ALPHA)
	FillInside(texture, button)
end

local function IconButton(button)
	Keep(button.Icon)
	Button(button)
end

local function ShellBox(box)
	FadeArt(box)
	Shell(box)
end

local function NoticeText(popup)
	for _, region in ipairs({ popup:GetRegions() }) do
		if region:IsObjectType('FontString') then Painter.Text(region, 'skinTitle') end
	end
end

-- Blizzard's text is black for the parchment, and the page shows through our normal fill
local function Notice(popup)
	FadeRegions(popup)
	Shell(popup)
	BUILib.Skin.SetShellFill(popup, Skin.PALETTE.menu)
	NoticeText(popup)
	Button(popup.Leave)
end

local function RoundIcon(holder)
	Fade(holder.Border)
	Fade(holder.Ring)
	if holder.CircleMask then holder.CircleMask:Hide() end
	Skin.SquareIcon(holder, holder.Icon)
end

-- the PvE and PvP side buttons are the same thing with other capitals
local function MenuButtonName(button)
	return button.name or button.Name
end

local function SetMenuButtonPicked(button, picked)
	Skin.SetActiveEdge(button, picked)
	Painter.Text(MenuButtonName(button), picked and 'skinTitle' or 'skinText')
end

local function MenuButton(button)
	if not button._buiMenuButton then
		button._buiMenuButton = true
		button.CircleMask:Hide()
		local icon = button.icon or button.Icon
		icon:ClearAllPoints()
		icon:SetPoint('LEFT', button, 'LEFT', 10, 0)
		icon:SetSize(40, 40)
		Skin.SquareIcon(button, icon)
		WhiteHover(button:GetHighlightTexture(), button)
		FaceSize(MenuButtonName(button), 13)
	end
	Fade(button.bg or button.Background)
	Fade(button.ring or button.Ring)
	context.Card(button)
end

local function RefreshMenu(frame, prefix, count, picked)
	for index = 1, count do
		local button = frame[prefix .. index]
		if button._buiMenuButton then SetMenuButtonPicked(button, index == picked) end
	end
end

local function RefreshGroupMenu()
	RefreshMenu(GroupFinderFrame, 'groupButton', GROUP_BUTTONS, GroupFinderFrame.selectionIndex)
end

local function RefreshPvpMenu()
	RefreshMenu(PVPQueueFrame, 'CategoryButton', PVP_BUTTONS, pickedPvpButton)
end

local function OnPvpButtonPicked(index)
	pickedPvpButton = index
	RefreshPvpMenu()
end

local function RoleButtons(queueName)
	for _, key in ipairs({ 'RoleButtonTank', 'RoleButtonHealer', 'RoleButtonDPS', 'RoleButtonLeader' }) do
		Skin.TipRoleButton(context, _G[queueName .. key])
	end
end

local function RewardArt(item)
	Fade(item.NameFrame)
	Fade(item.IconOverlay)
	Skin.SquareIcon(item, item.Icon)
	Face(item.Name)
	Face(item.Count)
end

local function RewardItem(item)
	Once(item, RewardArt)
end

local function RewardList(scrollFrame)
	ScrollBar(scrollFrame.ScrollBar)
	local rewards = _G[scrollFrame:GetName() .. 'ChildFrame']
	Each(rewards, { 'title', 'rewardsLabel' }, Title)
	Each(rewards, { 'description', 'rewardsDescription', 'xpLabel' }, Body)
	Face(rewards.xpAmount)
	RewardItem(rewards.MoneyReward)
end

local function OnRewardItem(rewards, _, index)
	RewardItem(_G[rewards:GetName() .. 'Item' .. index])
end

local function DungeonCheck(row)
	CheckBox(row.enableButton, 2)
end

local function DungeonRow(row, isPartial)
	Once(row, DungeonCheck)
	Skin.TipCheckGlyph(row.enableButton, isPartial)
	Face(row.instanceName)
	Face(row.level)
end

-- 1 is Blizzard's "only some of these are ticked"
local function OnDungeonRow(row, dungeonID, _, checkedList)
	DungeonRow(row, checkedList and checkedList[dungeonID] == 1)
end

local function SweepDungeonRows(list)
	Skin.ForEachScrollFrame(list.ScrollBox, function(row) DungeonRow(row, false) end)
end

local function Backfill(cover)
	local name = cover:GetName()
	Button(_G[name .. 'BackfillButton'])
	Button(_G[name .. 'NoBackfillButton'])
	Skin.TipFaceTree(cover, 1)
end

local function EdgeOffset(frame, points)
	for index = 1, frame:GetNumPoints() do
		local point, _, _, _, y = frame:GetPoint(index)
		if points[point] then return y end
	end
end

-- things hanging off the inset go up with it, leave those alone
local function RaiseBottom(frame, lift, inset)
	if frame._buiRaised then return end
	local anchors = {}
	local hasTop, hasBottom = false, false
	for index = 1, frame:GetNumPoints() do
		local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
		if TOP_POINTS[point] then hasTop = true end
		if BOTTOM_POINTS[point] then
			if inset and relativeTo == inset then return end
			hasBottom = true
			y = y + lift
		end
		anchors[index] = { point, relativeTo or frame:GetParent(), relativePoint, x, y }
	end
	if not hasBottom then return end

	frame._buiRaised = true
	local height = frame:GetHeight()
	frame:ClearAllPoints()
	for _, anchor in ipairs(anchors) do frame:SetPoint(unpack(anchor)) end
	if not hasTop then frame:SetHeight(height - lift) end
end

local function PadButtonRow(buttons)
	local tallest = 0
	for _, button in ipairs(buttons) do
		if button:GetNumPoints() > 0 then
			local point, relativeTo, relativePoint, x = button:GetPoint(1)
			button:SetPoint(point, relativeTo or button:GetParent(), relativePoint, x, BOTTOM_ROW_PAD)
			tallest = math.max(tallest, button:GetHeight())
		end
	end
	return tallest
end

local function PadBottomRow(inset, buttons, lists)
	if inset._buiBottomRow then return end
	local insetBottom = EdgeOffset(inset, BOTTOM_POINTS)
	if not insetBottom then return end
	local rowHeight = PadButtonRow(buttons)
	if rowHeight <= 0 then return end

	inset._buiBottomRow = true
	local lift = BOTTOM_ROW_PAD + rowHeight + BOTTOM_ROW_PAD - insetBottom
	if lift <= 0 then return end
	RaiseBottom(inset, lift)
	for _, list in ipairs(lists or {}) do RaiseBottom(list, lift, inset) end
end

local function PaintRoleBand(texture)
	local red, green, blue = unpack(SELECTED)
	texture:SetColorTexture(1, 1, 1, 1)
	texture:SetGradient('VERTICAL', CreateColor(red, green, blue, 0), CreateColor(red, green, blue, 0.08))
end

local function RoleBand(texture, frame)
	Keep(texture)
	texture:ClearAllPoints()
	texture:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -10, -28)
	texture:SetSize(321, 64)
	Painter.Custom(texture, PaintRoleBand)
end

local function DungeonFinder()
	local queue, inset = LFDQueueFrame, LFDParentFrame.Inset
	RoleBand(LFDParentFrameRoleBackground, LFDParentFrame)
	FadeRegions(LFDParentFrame)
	ShellBox(inset)
	FadeRegions(queue)
	RoleButtons('LFDQueueFrame')
	Dropdown(queue.TypeDropdown)
	Face(LFDQueueFrameTypeDropdownName)

	RewardList(LFDQueueFrameRandomScrollFrame)
	ScrollBar(queue.Specific.ScrollBar)
	ScrollBar(queue.Follower.ScrollBar)
	Title(LFDQueueFrameFollowerTitle)
	Body(LFDQueueFrameFollowerDescription)

	Button(LFDQueueFrameFindGroupButton)
	PadBottomRow(inset, { LFDQueueFrameFindGroupButton }, { LFDQueueFrameRandomScrollFrame, queue.Specific, queue.Follower })
	Backfill(queue.PartyBackfill)
	Fade(LFDQueueFrameNoLFDWhileLFRBlackFilter)
	Face(LFDQueueFrameNoLFDWhileLFRDescription)
	Button(LFDQueueFrameNoLFDWhileLFRLeaveQueueButton)
end

local function RaidFinder()
	local queue, cover = RaidFinderQueueFrame, RaidFinderFrame.NoRaidsCover
	RoleBand(RaidFinderFrameRoleBackground, RaidFinderFrame)
	FadeRegions(RaidFinderFrame)
	FadeArt(RaidFinderFrame.Inset)
	ShellBox(RaidFinderFrameBottomInset)
	FadeRegions(cover)
	Title(cover.Label)
	FadeRegions(queue)
	RoleButtons('RaidFinderQueueFrame')
	Dropdown(queue.SelectionDropdown)
	Face(RaidFinderQueueFrameSelectionDropdownName)

	RewardList(RaidFinderQueueFrameScrollFrame)
	Backfill(queue.PartyBackfill)
	Fade(RaidFinderQueueFrameIneligibleFrameBlackFilter)
	Face(RaidFinderQueueFrameIneligibleFrame.description)
	Button(RaidFinderQueueFrameIneligibleFrame.leaveQueueButton)
	Button(RaidFinderFrameFindRaidButton)
	PadBottomRow(RaidFinderFrameBottomInset, { RaidFinderFrameFindRaidButton }, { RaidFinderQueueFrameScrollFrame })
end

local function CategoryArt(button)
	Fade(button.Cover)
	Fade(button.SelectedTexture)
	FillInside(button.Icon, button)
	WhiteHover(button.HighlightTexture, button)
	Face(button.Label)
end

local function CategoryButton(button)
	Once(button, CategoryArt)
end

local function OnCategoryButton(selection, index, categoryID, filters)
	local button = selection.CategoryButtons[index]
	if not button then return end
	CategoryButton(button)
	Shell(button)
	Skin.TipShellEdges(button, selection.selectedCategory == categoryID and selection.selectedFilters == filters)
end

local function SearchEntryStatus(entry)
	local cover = CreateFrame('Frame', nil, entry)
	cover:SetAllPoints()
	cover:SetFrameLevel(entry:GetFrameLevel() + 10)
	cover:Hide()

	local plate = Painter.Fill(cover:CreateTexture(nil, 'BACKGROUND'), 'skinBackground')
	plate:SetAllPoints()
	plate:SetAlpha(0.8)

	cover.label = cover:CreateFontString(nil, 'OVERLAY')
	cover.label:SetPoint('CENTER')
	FaceSize(cover.label, 14)
	Painter.Text(cover.label, 'skinTitle')
	return cover
end

local function SearchEntry(entry)
	Fade(entry.ResultBG)
	Skin.SelectedTexture(entry.Highlight, HOVER_ALPHA)
	Each(entry, { 'Name', 'ActivityName', 'Playstyle', 'ExpirationTime', 'PendingLabel' }, Face)
	IconButton(entry.CancelButton)
	entry._buiStatus = entry._buiStatus or SearchEntryStatus(entry)
end

local function FilterReason(resultID, result)
	local filter = C_LFGList.GetAdvancedFilter()
	local counts = C_LFGList.GetSearchResultMemberCounts(resultID)
	if filter.needsTank and counts.TANK ~= 0 then return 'TANK TAKEN' end
	if filter.needsHealer and counts.HEALER ~= 0 then return 'HEALER TAKEN' end
	if filter.needsDamage and counts.DAMAGER >= 3 then return 'DPS FULL' end
	if filter.needsMyClass and counts[UnitClassBase('player')] > 0 then return 'HAS YOUR CLASS' end
	if filter.hasTank and counts.TANK == 0 then return 'NO TANK' end
	if filter.hasHealer and counts.HEALER == 0 then return 'NO HEALER' end
	if filter.minimumRating > (result.leaderOverallDungeonScore or 0) then return 'LEADER RATING TOO LOW' end
	return 'NO LONGER MATCHES'
end

local function UnavailableReason(entry)
	if entry.isApplication then return end
	if entry.PendingLabel:IsShown() then return entry.PendingLabel:GetText():upper() end
	local resultID = entry.resultID
	-- everything about a group is secret while chat is locked
	if not resultID or C_ChatInfo.InChatMessagingLockdown() or not C_LFGList.HasSearchResultInfo(resultID) then return end
	local result = C_LFGList.GetSearchResultInfo(resultID)
	if result.isDelisted then return 'DELISTED' end
	if entry.isNowFilteredOut then return FilterReason(resultID, result) end
end

local function PaintSearchEntryBackground(entry, reason)
	local background = entry.BackgroundTexture
	background:SetBlendMode('BLEND')
	if reason then
		background:SetColorTexture(0, 0, 0, 0)
	elseif entry.isApplication then
		background:SetColorTexture(0.25, 0.8, 0.35, 0.14)
	elseif entry.isSelected then
		local red, green, blue = unpack(Skin.SELECTED_COLOR)
		background:SetColorTexture(red, green, blue, PICKED_ALPHA)
	end
end

local function OnSearchEntry(entry)
	Once(entry, SearchEntry)
	local reason = UnavailableReason(entry)
	for _, key in ipairs({ 'Name', 'ActivityName', 'Playstyle', 'ExpirationTime', 'DataDisplay', 'VoiceChat' }) do
		entry[key]:SetAlpha(reason and 0.45 or 1)
	end
	entry.PendingLabel:SetAlpha(reason and 0 or 1)
	entry._buiStatus.label:SetText(reason)
	entry._buiStatus:SetShown(reason ~= nil)
	PaintSearchEntryBackground(entry, reason)
end

local function ApplicantButtons(applicant)
	IconButton(applicant.DeclineButton)
	Button(applicant.InviteButton)
	IconButton(applicant.InviteButtonSmall)
end

local function OnApplicant(applicant)
	Once(applicant, ApplicantButtons)
end

local function OnAutoComplete(panel)
	for _, child in ipairs({ panel.AutoCompleteFrame:GetChildren() }) do
		if child:IsObjectType('Button') then Button(child) end
	end
end

local function SearchRowHeight(panel)
	local insetTop = EdgeOffset(panel.ResultsInset, TOP_POINTS)
	local room = insetTop and SEARCH_ROW.top - insetTop - SEARCH_ROW.gap
	if not room or room <= SEARCH_ROW.minHeight then return SEARCH_ROW.height end
	return math.min(room, SEARCH_ROW.height)
end

local function AlignSearchRow(panel)
	if panel._buiSearchRow then return end
	panel._buiSearchRow = true
	local box, refresh, filter = panel.SearchBox, panel.RefreshButton, panel.FilterButton
	local height = SearchRowHeight(panel)

	filter:SetHeight(height)
	filter:ClearAllPoints()
	filter:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -8, SEARCH_ROW.top)
	refresh:ClearAllPoints()
	refresh:SetSize(height, height)
	refresh:SetPoint('RIGHT', filter, 'LEFT', -SEARCH_ROW.gap, 0)
	box:ClearAllPoints()
	box:SetPoint('TOPLEFT', panel, 'TOPLEFT', 12, SEARCH_ROW.top)
	box:SetPoint('BOTTOMRIGHT', refresh, 'BOTTOMLEFT', -SEARCH_ROW.gap, 0)
end

local function SearchPanel(panel)
	Dropdown(panel.FilterButton)
	EditBox(panel.SearchBox)
	IconButton(panel.RefreshButton)
	AlignSearchRow(panel)
	PadBottomRow(panel.ResultsInset, { panel.BackButton, panel.SignUpButton, panel.BackToGroupButton })
	ShellBox(panel.ResultsInset)
	ScrollBar(panel.ScrollBar)
	Each(panel, { 'BackButton', 'SignUpButton', 'BackToGroupButton' }, Button)
	Button(panel.ScrollBox.StartGroupButton)
	ShellBox(panel.AutoCompleteFrame)
end

local function ApplicationViewer(viewer)
	Fade(viewer.InfoBackground)
	Face(viewer.EntryName)
	Face(viewer.PrivateGroup)
	CheckBox(viewer.AutoAcceptButton)
	ShellBox(viewer.Inset)
	Each(viewer, APPLICANT_HEADERS, function(header)
		FadeRegions(header)
		Face(header.Label)
	end)
	IconButton(viewer.RefreshButton)
	Each(viewer, { 'RemoveEntryButton', 'EditButton', 'BrowseGroupsButton' }, Button)
	ScrollBar(viewer.ScrollBar)
end

local function ActivityPicker(dialog)
	FadeArt(dialog.BorderFrame)
	ShellBox(dialog)
	EditBox(dialog.EntryBox)
	ScrollBar(dialog.ScrollBar)
	Button(dialog.SelectButton)
	Button(dialog.CancelButton)
end

local function EntryCreation(creation)
	FadeArt(creation.Inset)
	EditBox(creation.Name)
	context.TextBox(creation.Description)
	Each(creation, { 'GroupDropdown', 'ActivityDropdown', 'PlayStyleDropdown' }, Dropdown)
	Each(creation, LIST_OPTIONS, function(option)
		CheckBox(option.CheckButton)
		EditBox(option.EditBox)
		Dropdown(option.Dropdown)
	end)
	Button(creation.ListGroupButton)
	Button(creation.CancelButton)
	ActivityPicker(creation.ActivityFinder.Dialog)
end

local function PremadeGroups()
	local category, nothing = LFGListFrame.CategorySelection, LFGListFrame.NothingAvailable
	FadeArt(category.Inset)
	Button(category.FindGroupButton)
	Button(category.StartGroupButton)
	PadBottomRow(category.Inset, { category.FindGroupButton, category.StartGroupButton })
	FadeArt(nothing.Inset)
	Skin.TipFaceTree(nothing, 1)
	SearchPanel(LFGListFrame.SearchPanel)
	ApplicationViewer(LFGListFrame.ApplicationViewer)
	EntryCreation(LFGListFrame.EntryCreation)
end

local function ActivityArt(button)
	Skin.SelectedTexture(button.SelectedTexture, PICKED_ALPHA)
	FillInside(button.SelectedTexture, button)
	WhiteHover(button.HighlightTexture, button)
	FaceSize(button.Title, ACTIVITY_TEXT_SIZE)
	FaceSize(button.TeamSizeText, ACTIVITY_TEXT_SIZE)
	Each(button, { 'LevelRequirement', 'TeamTypeText', 'CurrentRating' }, Face)
	RoundIcon(button.Reward)
	FadeRegions(button.Reward.EnlistmentBonus)
	Shell(button)
end

local function ActivityButton(button)
	if button then Once(button, ActivityArt) end
end

local function BattlegroundArt(row)
	Fade(row.Bg)
	Fade(row.Border)
	Skin.SelectedTexture(row.SelectedTexture, PICKED_ALPHA)
	Skin.RowHighlight(row)
	Skin.CropIcon(row.Icon)
	Each(row, { 'SizeText', 'InfoText', 'NameText' }, Face)
end

local function BattlegroundRow(row)
	Once(row, BattlegroundArt)
end

local function BattlegroundRows(scrollBox)
	Skin.ForEachScrollFrame(scrollBox, BattlegroundRow)
end

local function RefreshConquestBar(bar)
	bar.Border:SetAlpha(0)
	bar.Background:SetAlpha(0)
	bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	bar:SetStatusBarColor(SELECTED[1], SELECTED[2], SELECTED[3], 1)
end

local function ConquestBar(bar)
	FadeKeys(bar, { 'Border', 'Background' })
	Shell(bar)
	Face(bar.Label)
	RefreshConquestBar(bar)
	RoundIcon(bar.Reward)
	bar.Reward:ClearAllPoints()
	bar.Reward:SetPoint('LEFT', bar, 'RIGHT')
	if bar._buiConquestHooked then return end
	bar._buiConquestHooked = true
	Hook(bar, 'Update', RefreshConquestBar)
end

local function QueuePanel(panel)
	FadeRegions(panel)
	FadeArt(panel.Inset)
	for _, key in ipairs({ 'TankIcon', 'HealerIcon', 'DPSIcon' }) do Skin.TipRoleButton(context, panel.RoleList[key]) end
	Dropdown(panel.TypeDropdown)
	Button(panel.QueueButton)
	Button(panel.JoinButton)
	ConquestBar(panel.ConquestBar)
end

local function HonorPanel()
	QueuePanel(HonorFrame)
	ScrollBar(HonorFrame.SpecificScrollBar)
	BattlegroundRows(HonorFrame.SpecificScrollBox)
	FadeKeys(HonorFrame.BonusFrame, BONUS_ART)
	Each(HonorFrame.BonusFrame, HONOR_BUTTONS, ActivityButton)
end

local function ConquestPanel()
	QueuePanel(ConquestFrame)
	Each(ConquestFrame, CONQUEST_BUTTONS, ActivityButton)
end

local function TrainingPanel()
	local bonus, specific = TrainingGroundsFrame.BonusTrainingGroundList, TrainingGroundsFrame.SpecificTrainingGroundList
	QueuePanel(TrainingGroundsFrame)
	FadeKeys(bonus, BONUS_ART)
	for _, button in ipairs(bonus.BonusTrainingGroundButtons) do ActivityButton(button) end
	ScrollBar(specific.ScrollBar)
	BattlegroundRows(specific.ScrollBox)
end

local function SkinPvp(frame)
	FadeRegions(frame)
	for index = 1, PVP_BUTTONS do MenuButton(PVPQueueFrame['CategoryButton' .. index]) end
	RefreshPvpMenu()

	local side = PVPQueueFrame.HonorInset
	ShellBox(side)
	RoundIcon(side.RatedPanel.SeasonRewardFrame)
	Button(side.PlunderstormPanel.PlunderstoreButton)

	HonorPanel()
	ConquestPanel()
	TrainingPanel()
	FadeArt(PlunderstormFrame.Inset)
	Button(PlunderstormFrame.StartQueue)
	Notice(PVPQueueFrame.NewSeasonPopup)
	RoundIcon(PVPQueueFrame.NewSeasonPopup.SeasonRewardFrame)
end

local function InstallPvp()
	Hook('HonorFrameSpecificList_Update', function() BattlegroundRows(HonorFrame.SpecificScrollBox) end)
	Hook('PVPQueueFrame_SelectButton', OnPvpButtonPicked)
	Hook(PVPSpecificTrainingGroundButtonMixin, 'Initialize', BattlegroundRow)
	-- the description lines only get made on show
	PVPQueueFrame.NewSeasonPopup:HookScript('OnShow', context.Guard(NoticeText))
end

local function DungeonIconArt(dungeon)
	for _, region in ipairs({ dungeon:GetRegions() }) do
		if region ~= dungeon.Icon and region:IsObjectType('Texture') then Fade(region) end
	end
	Skin.SquareIcon(dungeon, dungeon.Icon)
end

local function DungeonIcon(dungeon)
	Once(dungeon, DungeonIconArt)
end

local function OnChallengesUpdated(frame)
	for _, dungeon in ipairs(frame.DungeonIcons or {}) do DungeonIcon(dungeon) end
end

-- the big keystone art has no key, only its atlas gives it away
local function KeystoneBackdrop(frame)
	if frame._buiKeystoneBackdrop then return frame._buiKeystoneBackdrop end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType('Texture') and region:GetAtlas() == 'ChallengeMode-KeystoneFrame' then
			frame._buiKeystoneBackdrop = region
			return region
		end
	end
end

local function HideKeystoneArt(frame)
	local backdrop = KeystoneBackdrop(frame)
	if backdrop then backdrop:SetAlpha(0) end
	frame.InstructionBackground:SetAlpha(0)
	frame.Divider:SetAlpha(0)
end

local function Keystone(frame)
	HideKeystoneArt(frame)
	Shell(frame)
	context.Close(frame.CloseButton)
	Button(frame.StartButton)
	FaceSize(frame.PowerLevel, 20)
	FaceSize(frame.DungeonName, 20)
	FaceSize(frame.TimeLimit, 14)
end

local function SkinChallenges(frame)
	FadeRegions(frame)
	FadeArt(ChallengesFrameInset)
	OnChallengesUpdated(frame)
	Notice(frame.SeasonChangeNoticeFrame)
	frame.SeasonChangeNoticeFrame:SetAllPoints(ChallengesFrameInset)
	if ChallengesKeystoneFrame:IsShown() then Keystone(ChallengesKeystoneFrame) end
end

local function InstallChallenges(frame)
	Hook(frame, 'Update', OnChallengesUpdated)
	ChallengesKeystoneFrame:HookScript('OnShow', context.Guard(Keystone))
	Hook(ChallengesKeystoneFrame, 'Reset', HideKeystoneArt)
end

local function SkinPVE(frame)
	context.Chrome(frame)
	FadeRegions(frame.shadows)
	Shell(frame.Inset)
	Skin.RegisterTabStrip(frame, { frame.tab1, frame.tab2, frame.tab3 }, context)
	for index = 1, GROUP_BUTTONS do MenuButton(GroupFinderFrame['groupButton' .. index]) end
	RefreshGroupMenu()
	DungeonFinder()
	RaidFinder()
	PremadeGroups()
end

local function RefreshPVE(frame)
	RefreshGroupMenu()
	Skin.RefreshTabStrip(frame)
	SweepDungeonRows(LFDQueueFrame.Specific)
	SweepDungeonRows(LFDQueueFrame.Follower)
end

local function InstallPVE()
	Hook('LFGRewardsFrame_SetItemButton', OnRewardItem)
	Hook('LFGDungeonListButton_SetDungeon', OnDungeonRow)
	Hook('GroupFinderFrame_SelectGroupButton', RefreshGroupMenu)
	Hook('LFGListCategorySelection_AddButton', OnCategoryButton)
	Hook('LFGListSearchEntry_Update', OnSearchEntry)
	Hook('LFGListApplicationViewer_UpdateApplicant', OnApplicant)
	Hook('LFGListSearchPanel_UpdateAutoComplete', OnAutoComplete)
end

context.Window('PVEFrame', { skin = SkinPVE, show = RefreshPVE, install = InstallPVE })
context.Window('PVPUIFrame', { skin = SkinPvp, install = InstallPvp })
context.Window('ChallengesFrame', { skin = SkinChallenges, install = InstallChallenges })
