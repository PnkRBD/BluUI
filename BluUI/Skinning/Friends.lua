local _, BUI = ...

local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning

local ROW_BUTTON = { size = 24, inset = 2 }
local TAB_GAP = 4
local EDGE = { x = 10, y = 8 }

local STRETCH_BUTTON_ART = { 'TopLeft', 'TopRight', 'BottomLeft', 'BottomRight', 'TopMiddle', 'MiddleLeft', 'MiddleRight', 'BottomMiddle', 'MiddleMiddle' }
local SPLASH_ART = {
	'Background', 'PictureFrame', 'Watermark',
	'Bracket_TopLeft', 'Bracket_TopRight', 'Bracket_BottomLeft', 'Bracket_BottomRight',
	'PictureFrame_Bracket_TopLeft', 'PictureFrame_Bracket_TopRight', 'PictureFrame_Bracket_BottomLeft', 'PictureFrame_Bracket_BottomRight',
}
local FACTION_INVITE_ICONS = {
	['friendslist-invitebutton-horde-normal'] = 'Interface/FriendsFrame/PlusManz-Horde',
	['friendslist-invitebutton-alliance-normal'] = 'Interface/FriendsFrame/PlusManz-Alliance',
}


local context = Skin.Define('friends', {
	name = 'Contacts',
	description = 'The Contacts window and its Who, Raid, Quick Join and Recruit A Friend tabs: flat shell, boxed tabs, clean rows and dialogs.',
	icon = 'Interface/FriendsFrame/Battlenet-Portrait',
})
local Hook, Once = context.Hook, context.Once
local Fade, FadeRegions, FadeKeys, FadeArt = context.Fade, context.FadeRegions, context.FadeKeys, context.FadeArt
local Shell, Button, Close, Dropdown, EditBox = context.Shell, context.Button, context.Close, context.Dropdown, context.EditBox
local ScrollBar, Face, Title = context.ScrollBar, context.Face, context.Title

local function BorderedShell(frame)
	FadeRegions(frame)
	FadeArt(frame.Border)
	Shell(frame)
end

local function FillInside(texture, button)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', button, 'TOPLEFT', ROW_BUTTON.inset, -ROW_BUTTON.inset)
	texture:SetPoint('BOTTOMRIGHT', button, 'BOTTOMRIGHT', -ROW_BUTTON.inset, ROW_BUTTON.inset)
end

local function RowButton(button, highlight)
	button:SetSize(ROW_BUTTON.size, ROW_BUTTON.size)
	highlight:SetColorTexture(1, 1, 1, 0.25)
	highlight:SetAllPoints(button)
end

local function InviteButton(button)
	RowButton(button, button.HighlightTexture)
	button:ClearAllPoints()
	button:SetPoint('TOPRIGHT', button:GetParent(), 'TOPRIGHT', -4, -5)
	button._buiIcon = context.Keep(button:CreateTexture(nil, 'ARTWORK'))
	button._buiIcon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
	FillInside(button._buiIcon, button)
end

local function PaintInviteButton(button)
	local atlas = button.NormalTexture:GetAtlas()
	button._buiIcon:SetTexture(FACTION_INVITE_ICONS[atlas] or 'Interface/FriendsFrame/PlusManz-PlusManz')
	if button:IsEnabled() then
		button._buiIcon:SetVertexColor(1, 1, 1, 1)
	else
		button._buiIcon:SetVertexColor(0.45, 0.45, 0.5, 1)
	end
end

local function FriendRowArt(row)
	Fade(row.travelPassButton.NormalTexture)
	Fade(row.travelPassButton.PushedTexture)
	Fade(row.travelPassButton.DisabledTexture)
	Shell(row.travelPassButton)
	FadeKeys(row.summonButton, { 'SlotBackground', 'SlotArt', 'NormalTexture', 'Border', 'Flash' })
	Shell(row.summonButton)
end

local function FriendRow(row)
	if not row._buiFriendRow then
		row._buiFriendRow = true
		Skin.RowHighlight(row)
		Face(row.name)
		Face(row.info)
		InviteButton(row.travelPassButton)
		RowButton(row.summonButton, row.summonButton:GetHighlightTexture())
		Skin.CropIcon(row.summonButton.icon)
		FillInside(row.summonButton.icon, row.summonButton)
		row.gameIcon:SetSize(24, 24)
		row.gameIcon:ClearAllPoints()
		row.gameIcon:SetPoint('RIGHT', row.travelPassButton, 'LEFT', -6, 0)
	end
	Once(row, FriendRowArt)
	PaintInviteButton(row.travelPassButton)
end

local function InviteHeader(header)
	Skin.RowHighlight(header)
	Face(header:GetFontString())
	Fade(header.BG)
	FadeKeys(header, STRETCH_BUTTON_ART)
	Shell(header, 2)
end

local function InviteRow(row)
	if not row._buiInviteRow then
		row._buiInviteRow = true
		Face(row.Name)
		context.Keep(row.DeclineButton.Icon)
	end
	Button(row.DeclineButton)
	Button(row.AcceptButton)
end

-- one list, three kinds of rows, and spacers with none of these
local function FriendsListRow(row)
	if row.gameIcon then
		FriendRow(row)
	elseif row.DownArrow then
		Once(row, InviteHeader)
	elseif row.AcceptButton then
		InviteRow(row)
	end
end

local function WhoRow(row)
	if row._buiWhoRow then return end
	row._buiWhoRow = true
	Skin.RowHighlight(row)
	for _, fontString in ipairs(row.FontStrings) do Face(fontString) end
end

local function NameRow(row)
	if row._buiNameRow then return end
	row._buiNameRow = true
	Skin.RowHighlight(row)
	Face(row.name or row.Name)
end

local function QuickJoinRow(row)
	if not row._buiQuickJoinRow then
		row._buiQuickJoinRow = true
		Skin.SelectedTexture(row.Highlight, 0.14)
		Skin.SelectedTexture(row.Selected, 0.3)
	end
	Fade(row.Background)
	for _, member in ipairs(row.Members) do context.FaceOnce(member) end
	for _, queue in ipairs(row.Queues) do context.FaceOnce(queue) end
end

local function RecentAllyRow(row)
	if row._buiRecentAllyRow then return end
	row._buiRecentAllyRow = true
	Skin.RowHighlight(row)
	Skin.FlatTexture(row.NormalTexture, 1, 1, 1, 0.04)
	Skin.TipFaceTree(row.CharacterData, 1)
end

local function RaidInfoRow(row)
	if row._buiRaidRow then return end
	row._buiRaidRow = true
	Skin.TipFaceTree(row, 1)
end

local function SweepLists()
	Skin.ForEachScrollFrame(FriendsListFrame.ScrollBox, FriendsListRow)
	Skin.ForEachScrollFrame(WhoFrame.ScrollBox, WhoRow)
	Skin.ForEachScrollFrame(FriendsFrame.IgnoreListWindow.ScrollBox, NameRow)
	Skin.ForEachScrollFrame(QuickJoinFrame.ScrollBox, QuickJoinRow)
	Skin.ForEachScrollFrame(RecentAlliesFrame.List.ScrollBox, RecentAllyRow)
end

local function SweepRaidInfo()
	Skin.ForEachScrollFrame(RaidInfoFrame.ScrollBox, RaidInfoRow)
end

local function RefreshHeaderTabs()
	local tabSystem = FriendsTabHeader.TabSystem
	local hasResized = false
	for _, tab in ipairs(tabSystem.tabs) do
		context.Tab(tab)
		Skin.TipTabSelected(tab, tab.isSelected == true)
		if not tab._buiWidthFitted then
			tab._buiWidthFitted = true
			tab.Text:SetWidth(0)
			tab:UpdateTabWidth()
			hasResized = true
		end
	end
	if hasResized then tabSystem:MarkDirty() end
end

local function MainFrame(frame)
	Fade(frame.NineSlice)
	FadeKeys(frame, { 'Bg', 'TopTileStreaks', 'Inset' })
	Fade(frame.PortraitContainer.portrait)
	Fade(FriendsFrameIcon)
	Shell(frame)
	Title(frame.TitleContainer.TitleText)
	Title(FriendsFrameTitleText)
	Close(frame.CloseButton)
	Skin.RegisterTabStrip(frame, { FriendsFrameTab1, FriendsFrameTab2, FriendsFrameTab3, FriendsFrameTab4 }, context)
end

local function Broadcast(broadcast)
	FadeArt(broadcast.Border)
	Shell(broadcast)
	Skin.TipFaceTree(broadcast, 1)
	EditBox(broadcast.EditBox)
	Face(broadcast.EditBox.PromptText)
	Button(broadcast.UpdateButton)
	Button(broadcast.CancelButton)
end

local function Battlenet(battlenet)
	local menu, unavailable = battlenet.ContactsMenuButton, battlenet.UnavailableInfoFrame
	local height = Skin.DropdownHeight()
	FadeRegions(battlenet)
	Shell(battlenet)
	Face(battlenet.Tag)
	Face(battlenet.UnavailableLabel)
	if not battlenet._buiRowHeight then
		battlenet._buiRowHeight = true
		battlenet:SetHeight(height)
	end

	if not menu._buiTipArrow then
		BUILib.Skin.StripButton(menu)
		menu:SetSize(height, height)
	end
	Shell(menu)
	Skin.TipArrow(menu, true)

	FadeKeys(unavailable, Skin.PANEL_ART)
	Shell(unavailable)
	Title(unavailable.Label)
	Face(unavailable.Text)
	Broadcast(battlenet.BroadcastFrame)
end

local function PlaceFooterButton(button, point, x)
	local width, height = button:GetWidth(), FriendsFrameAddFriendButton:GetHeight()
	button:ClearAllPoints()
	button:SetSize(width, height)
	button:SetPoint(point, FriendsFrame, point, x, EDGE.y)
end

local function LayoutFriendsList(box)
	if box._buiLayout then return end
	box._buiLayout = true
	PlaceFooterButton(FriendsFrameAddFriendButton, 'BOTTOMLEFT', EDGE.x)
	PlaceFooterButton(FriendsFrameSendMessageButton, 'BOTTOMRIGHT', -EDGE.x)

	-- GetRight is nil as long as nothing has been laid out
	local boxRight, frameRight = box:GetRight(), FriendsFrame:GetRight()
	local x = boxRight and frameRight and boxRight - frameRight or -28
	local point, relativeTo, relativePoint, topX, topY = box:GetPoint(1)
	box:ClearAllPoints()
	box:SetPoint(point, relativeTo, relativePoint, topX, topY - TAB_GAP)
	box:SetPoint('BOTTOMRIGHT', FriendsFrame, 'BOTTOMRIGHT', x, EDGE.y * 2 + FriendsFrameAddFriendButton:GetHeight())
end

local function FriendsList(list)
	Face(list.FriendsDisabledText)
	ScrollBar(list.ScrollBar)
	Button(FriendsFrameAddFriendButton)
	Button(FriendsFrameSendMessageButton)
	LayoutFriendsList(list.ScrollBox)
end

local function IgnoreWindow(window)
	FadeArt(window)
	Shell(window)
	Title(window.TitleContainer.TitleText)
	Close(window.CloseButton)
	Button(window.UnignorePlayerButton)
	ScrollBar(window.ScrollBar)
end

local function Who(who)
	FadeRegions(who)
	FadeArt(WhoFrameListInset)
	Face(WhoFrameTotals)
	EditBox(WhoFrameEditBox)
	for index = 1, 4 do
		local header = _G['WhoFrameColumnHeader' .. index]
		FadeRegions(header)
		Face(header:GetFontString())
	end
	Dropdown(WhoFrameDropdown)
	Button(WhoFrameWhoButton)
	Button(WhoFrameAddFriendButton)
	Button(WhoFrameGroupInviteButton)
	ScrollBar(who.ScrollBar)
end

-- what hangs off another one in the set comes down with it
local function PadListTop(...)
	local set = {}
	for _, frame in ipairs({ ... }) do set[frame] = true end
	for frame in pairs(set) do Skin.PadVertical(frame, TAB_GAP, 0, set) end
end

local function RaidInfo(raidInfo)
	Fade(RaidInfoDetailHeader)
	Fade(RaidInfoDetailFooter)
	FadeArt(raidInfo.Border)
	FadeRegions(raidInfo.Header)
	Title(raidInfo.Header.Text)
	for _, label in ipairs({ RaidInfoInstanceLabel, RaidInfoIDLabel }) do
		FadeRegions(label)
		Face(label.text)
	end
	if not raidInfo._buiBackdrop then
		raidInfo._buiBackdrop = true
		BUI.Painter.Custom(raidInfo, Skin.PaintPanelBackdrop)
	end
	Close(RaidInfoCloseButton)
	ScrollBar(raidInfo.ScrollBar, true)
	Skin.TipBackdropButton(RaidInfoExtendButton)
	Skin.TipBackdropButton(RaidInfoCancelButton)
	SweepRaidInfo()
end

local function RaidTab(raid)
	Skin.TipBackdropButton(RaidFrameConvertToRaidButton)
	Skin.TipBackdropButton(RaidFrameRaidInfoButton)
	Face(RaidFrameAllAssistCheckButton.Text)
	Skin.TipFaceTree(raid.RoleCount, 2)
	ScrollBar(raid.RaidFrameNotInRaid.ScrollingDescriptionScrollBar, true)
	RaidInfo(RaidInfoFrame)
end

local function Rewards(rewards)
	for tab in rewards.rewardTabPool:EnumerateActive() do
		Fade(tab.Tab)
		Shell(tab, 2)
	end
	for reward in rewards.rewardPool:EnumerateActive() do
		Fade(reward.Button.IconOverlay)
		Skin.CropIcon(reward.Button.Icon)
		Skin.TipFaceTree(reward.Months, 1)
	end
end

local function RecruitList(list)
	Button(list.RecruitmentButton)
	FadeRegions(list.Header)
	Skin.TipFaceTree(list.Header, 1)
	FadeArt(list.ScrollFrameInset)
	Shell(list.ScrollFrameInset)
	ScrollBar(list.ScrollBar)
	PadListTop(list.Header, list.ScrollFrameInset, list.ScrollBox, list.ScrollBar)
end

local function RewardClaiming(claiming)
	local nextReward = claiming.NextRewardButton
	FadeRegions(claiming)
	FadeArt(claiming.Inset)
	Shell(claiming)
	Skin.TipFaceTree(claiming, 1)
	Button(claiming.ClaimOrViewRewardButton)
	Skin.CropIcon(nextReward.Icon)
	nextReward.CircleMask:Hide()
	Fade(nextReward.IconBorder)
	Fade(nextReward.IconOverlay)
end

local function RecruitmentDialog(dialog)
	BorderedShell(dialog)
	Skin.TipFaceTree(dialog, 1)
	Close(dialog.CloseButton)
	Button(dialog.GenerateOrCopyLinkButton)
	EditBox(dialog.EditBox)
end

local function RewardsWindow(rewards)
	BorderedShell(rewards)
	Skin.TipFaceTree(rewards, 2)
	Close(rewards.CloseButton)
	Button(rewards.ClaimLegacyRewardsButton)
	Rewards(rewards)
end

local function RecruitTab(recruit)
	RecruitList(recruit.RecruitList)
	RewardClaiming(recruit.RewardClaiming)
	FadeKeys(recruit.SplashFrame, SPLASH_ART)
	Shell(recruit.SplashFrame)
	Button(recruit.SplashFrame.OKButton)
	RecruitmentDialog(RecruitAFriendRecruitmentFrame)
	RewardsWindow(RecruitAFriendRewardsFrame)
end

local function SkinFriends(frame)
	MainFrame(frame)
	Battlenet(FriendsFrameBattlenetFrame)
	Dropdown(FriendsFrameStatusDropdown)
	FriendsList(FriendsListFrame)
	IgnoreWindow(frame.IgnoreListWindow)
	Who(WhoFrame)
	ScrollBar(RecentAlliesFrame.List.ScrollBar)
	PadListTop(RecentAlliesFrame.List.ScrollBox, RecentAlliesFrame.List.ScrollBar)
	Button(QuickJoinFrame.JoinQueueButton)
	ScrollBar(QuickJoinFrame.ScrollBar)
	RaidTab(RaidFrame)
	RecruitTab(RecruitAFriendFrame)
end

local function RefreshFriends(frame)
	RefreshHeaderTabs()
	Skin.RefreshTabStrip(frame)
	SweepLists()
end

local function SkinAddFriend(frame)
	BorderedShell(frame)
	Close(frame.CloseButton)
	Button(frame.InfoFrame.OkayButton)
	EditBox(frame.EntryFrame.NameEditBox)
	Button(frame.EntryFrame.AcceptButton)
	Button(frame.EntryFrame.CancelButton)
	Skin.TipFaceTree(frame, 5)
end

local function SkinBattleNetInvite(frame)
	BorderedShell(frame)
	Button(frame.SendButton)
	Button(frame.CancelButton)
	Skin.TipFaceTree(frame, 2)
end

local function SkinFriendsFriends(frame)
	BorderedShell(frame)
	FadeArt(frame.ScrollFrameBorder)
	Title(frame.Title)
	Dropdown(frame.FriendsDropdown)
	Button(frame.SendRequestButton)
	Button(frame.CloseButton)
	ScrollBar(frame.ScrollBar)
	Skin.TipFaceTree(frame.WaitFrame, 1)
end

local function SkinRolePicker(frame)
	FadeArt(frame)
	Shell(frame)
	Button(frame.AcceptButton)
	Button(frame.CancelButton)
	Close(frame.CloseButton)
	for _, role in ipairs({ 'Tank', 'Healer', 'DPS' }) do context.CheckBox(frame['RoleButton' .. role].CheckButton) end
	Skin.TipFaceTree(frame, 1)
end

local friendsWindow = { skin = SkinFriends, show = RefreshFriends }

function friendsWindow.install()
	Hook('FriendsFrame_Update', function()
		if not friendsWindow.skinned then return end
		RefreshHeaderTabs()
		SweepLists()
	end)
	Hook('RaidInfoFrame_Update', function()
		if friendsWindow.skinned then SweepRaidInfo() end
	end)
	Hook('FriendsFrame_UpdateFriendButton', FriendRow)
	Hook('FriendsFrame_UpdateFriendInviteButton', InviteRow)
	Hook('FriendsFrame_UpdateFriendInviteHeaderButton', InviteHeader)
	Hook('WhoList_InitButton', WhoRow)
	Hook('IgnoreList_InitButton', NameRow)
	Hook(QuickJoinButtonMixin, 'Init', QuickJoinRow)
	Hook(RecentAlliesEntryMixin, 'Initialize', RecentAllyRow)
	Hook(FriendsFriendsButtonMixin, 'Init', NameRow)
	Hook(RecruitAFriendRewardsFrame, 'UpdateRewards', Rewards)
end

context.Window('FriendsFrame', friendsWindow)
context.Window('AddFriendFrame', { skin = SkinAddFriend })
context.Window('BattleNetInviteFrame', { skin = SkinBattleNetInvite })
context.Window('FriendsFriendsFrame', {
	skin = SkinFriendsFriends,
	show = function(frame) Skin.ForEachScrollFrame(frame.ScrollBox, NameRow) end,
})
context.Window('QuickJoinRoleSelectionFrame', { skin = SkinRolePicker })
