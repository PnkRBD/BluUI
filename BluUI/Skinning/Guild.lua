local _, BUI = ...

local Painter = BUI.Painter
local Skin = BUI.Skinning

local PICKED_ALPHA = { row = 0.12, icon = 0.15 }
local CARD_INSET = { left = 6, right = 6, top = 3, bottom = 3 }
local SIDE_TAB = { width = 34, height = 34, iconWidth = 26, crop = true, dim = true }

local ENTRY_METHODS = { 'Init', 'SetAddCommunity', 'SetFindCommunity', 'SetGuildFinder' }
local BUTTON_SLICES = { 'Left', 'Middle', 'Right' }
local OPTION_ROWS = { 'ShouldListClub', 'AutoAcceptApplications', 'MaxLevelOnly', 'MinIlvlOnly' }
local POSTING_DROPDOWNS = { 'ClubFocusDropdown', 'LookingForDropdown', 'LanguageDropdown' }

local context = Skin.Define('guild', {
	name = 'Guild & Communities',
	description = 'The Guild & Communities window with its chat, roster, perks, guild info, finder and dialogs; also skins the Guild Bank and Guild Control windows, which only open at a guild vault.',
	icon = 'Interface/Icons/achievement_guildperk_everybodysfriend',
	newLook = true,
})
local Hook, Guard, Keep, Once = context.Hook, context.Guard, context.Keep, context.Once
local Fade, FadeRegions, FadeKeys, FadeArt = context.Fade, context.FadeRegions, context.FadeKeys, context.FadeArt
local Shell, Button, Close, Dropdown, EditBox, CheckBox = context.Shell, context.Button, context.Close, context.Dropdown, context.EditBox, context.CheckBox
local ScrollBar, TextBox, Face, Title = context.ScrollBar, context.TextBox, context.Face, context.Title

local function Each(frame, keys, SkinPiece)
	for _, key in ipairs(keys) do SkinPiece(frame[key]) end
end

local function Label(fontString)
	Skin.TipFont(fontString, 'label')
end

-- only the text sitting right on the frame
local function OwnText(frame)
	Skin.TipFaceTree(frame, 1)
end

-- the lists hand out the same rows again, once each is enough
local function Rows(list, SkinRow)
	ScrollBar(list.ScrollBar)
	Skin.SweepScrollBox(list.ScrollBox, Guard(function(row) Once(row, SkinRow) end))
end

local function WhiteHover(button)
	local highlight = Keep(button:GetHighlightTexture())
	if not highlight then return end
	highlight:SetBlendMode('BLEND')
	highlight:SetColorTexture(1, 1, 1, 0.06)
end

local function RowHover(button)
	local highlight = Keep(button:GetHighlightTexture())
	if not highlight then return end
	highlight:SetBlendMode('BLEND')
	Skin.RowHighlight(button)
end

local function Picked(texture, alpha)
	texture:SetBlendMode('BLEND')
	Skin.SelectedTexture(texture, alpha)
end

local function FrameIcon(parent, icon)
	Skin.SquareIcon(parent, Keep(icon))
end

local function IconButton(button)
	Keep(button.icon or button.Icon)
	Button(button)
end

local function SizedCheckBox(check)
	if check then CheckBox(check, math.floor(check:GetHeight() / 4)) end
end

local function LabeledDropdown(dropdown)
	if not dropdown then return end
	Dropdown(dropdown)
	Label(dropdown.Label)
end

local function OptionRow(row)
	if not row then return end
	SizedCheckBox(row.Button or row.CheckButton)
	Face(row.Label)
	if not row.EditBox then return end
	EditBox(row.EditBox)
	Face(row.EditBox.Text)
end

local function ShellBox(box)
	Fade(box.NineSlice)
	Shell(box)
end

local function Dialog(dialog, title)
	FadeKeys(dialog, { 'BG' })
	Shell(dialog)
	Title(title)
end

local function SelectorButtons(dialog)
	FadeKeys(dialog, { 'Selector' })
	Button(dialog.Selector.OkayButton)
	Button(dialog.Selector.CancelButton)
end

-- the close button is the one without text
local function DialogButtons(frame)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsObjectType('Button') then
			local text = child:GetText()
			if text and text ~= '' then
				Button(child)
			else
				Close(child)
			end
		end
	end
end

local tabGroups = {}

local function RefreshTabs(tabs)
	for _, tab in ipairs(tabs) do Skin.SetSideTabSelected(tab, tab:GetChecked()) end
	Skin.LayoutSideTabs(CommunitiesFrame, tabs, -36)
end

local function SideTabs(host, keys, HookTabs)
	local tabs = tabGroups[host]
	if not tabs then
		tabs = {}
		Each(host, keys, function(tab) table.insert(tabs, tab) end)
		tabGroups[host] = tabs
		HookTabs(tabs, function() RefreshTabs(tabs) end)
	end
	for _, tab in ipairs(tabs) do context.SideTab(tab, SIDE_TAB) end
	RefreshTabs(tabs)
end

local function RefreshEntry(entry)
	entry.CircleMask:Hide()
	Picked(entry.Selection, PICKED_ALPHA.row)
	for _, edge in ipairs(entry.Icon._buiIconFrame) do edge:SetShown(entry.Icon:IsShown()) end
end

local function FitToCard(texture, entry)
	texture:ClearAllPoints()
	texture:SetPoint('TOPLEFT', entry, 'TOPLEFT', CARD_INSET.left + 1, -CARD_INSET.top - 1)
	texture:SetPoint('BOTTOMRIGHT', entry, 'BOTTOMRIGHT', -CARD_INSET.right - 1, CARD_INSET.bottom + 1)
end

local function EntryArt(entry)
	Fade(entry.Background)
	Fade(entry.IconRing)
	WhiteHover(entry)
	FitToCard(entry:GetHighlightTexture(), entry)
	FitToCard(entry.Selection, entry)
	FrameIcon(entry, entry.Icon)
	Face(entry.Name)
end

local function ListEntry(entry)
	Once(entry, EntryArt)
	if not entry._buiListEntry then
		entry._buiListEntry = true
		for _, method in ipairs(ENTRY_METHODS) do Hook(entry, method, RefreshEntry) end
	end
	context.Card(entry, CARD_INSET)
	RefreshEntry(entry)
end

local function CommunitiesList(list)
	FadeKeys(list, { 'Bg', 'TopFiligree', 'BottomFiligree' })
	FadeRegions(list.FilligreeOverlay)
	FadeArt(list.InsetFrame)
	Shell(list, { left = 1 })
	ScrollBar(list.ScrollBar)
	Skin.SweepScrollBox(list.ScrollBox, Guard(ListEntry))
end

local function ColumnHeader(header)
	FadeKeys(header, BUTTON_SLICES)
	WhiteHover(header)
	Face(header:GetFontString())
end

local function ColumnHeaders(display)
	for _, header in ipairs({ display:GetChildren() }) do
		if header:IsObjectType('Button') then Once(header, ColumnHeader) end
	end
end

local function Columns(display)
	FadeRegions(display)
	ColumnHeaders(display)
	if display._buiColumns then return end
	display._buiColumns = true
	Hook(display, 'LayoutColumns', ColumnHeaders)
end

local function MemberRow(row)
	Fade(row:GetNormalTexture())
	RowHover(row)
	Each(row, { 'Level', 'Zone', 'Rank', 'Note', 'GuildInfo' }, Face)
	Face(row.NameFrame.Name)
	local header = row.ProfessionHeader
	FadeKeys(header, BUTTON_SLICES)
	Face(header.Name)
	Face(header.AllRecipes:GetFontString())
	IconButton(row.CancelInvitationButton)
end

local function HideWatermark(list)
	list.WatermarkFrame:Hide()
end

local function MemberList(list)
	FadeArt(list.InsetFrame)
	Shell(list, { top = -3 })
	Fade(list.WatermarkFrame.Watermark)
	HideWatermark(list)
	if not list._buiWatermarkHooked then
		list._buiWatermarkHooked = true
		Hook(list, 'UpdateWatermark', HideWatermark)
	end
	Label(list.MemberCount)
	CheckBox(list.ShowOfflineButton)
	Columns(list.ColumnDisplay)
	Rows(list, MemberRow)
end

local function MemberDetail(detail)
	FadeKeys(detail, { 'Border' })
	Shell(detail)
	OwnText(detail)
	Title(detail.Name)
	Close(detail.CloseButton)
	Button(detail.RemoveButton)
	Button(detail.GroupInviteButton)
	Dropdown(detail.RankDropdown)
	ShellBox(detail.NoteBackground)
	ShellBox(detail.OfficerNoteBackground)
	Face(detail.NoteBackground.PersonalNoteText)
	Face(detail.OfficerNoteBackground.OfficerNoteText)
end

local function Chat(frame)
	FadeArt(frame.Chat.InsetFrame)
	Shell(frame.Chat.InsetFrame)
	ScrollBar(frame.Chat.ScrollBar)
	Button(JumpToUnreadButton)
	FadeKeys(frame.ChatEditBox, { 'Left', 'Mid', 'Right' })
	EditBox(frame.ChatEditBox, { left = -2, right = -3, top = 2, bottom = 10 })
	frame.ChatEditBox:SetTextInsets(6, 6, 0, 8)
end

local function PerkRow(row)
	Keep(row.Icon)
	FadeRegions(row)
	FadeRegions(row.NormalBorder)
	FadeRegions(row.DisabledBorder)
	FrameIcon(row, row.Icon)
	Face(row.Name)
end

local function RewardRow(row)
	Fade(row:GetNormalTexture())
	RowHover(row)
	FrameIcon(row, row.Icon)
	Face(row.Name)
	Face(row.SubText)
end

local function FactionBar(faction)
	local bar = faction.Bar
	Label(faction.Label)
	FadeKeys(bar, { 'Left', 'Right', 'Middle', 'Shadow' })
	Painter.Fill(bar.BG, 'skinBackground')
	Skin.TipIconFrame(bar, bar.BG)
	Skin.SelectedTexture(bar.Progress, 1)
	Face(bar.Label)
end

local function Benefits(benefits)
	FadeRegions(benefits)
	FadeRegions(benefits.Perks)
	Title(benefits.Perks.TitleText)
	Rows(benefits.Perks, PerkRow)
	Fade(benefits.Rewards.Bg)
	Title(benefits.Rewards.TitleText)
	Rows(benefits.Rewards, RewardRow)
	Fade(benefits.GuildRewardsTutorialButton)
	benefits.GuildRewardsTutorialButton:EnableMouse(false)
	Face(benefits.GuildAchievementPointDisplay.SumText)
	FactionBar(benefits.FactionFrame)
end

local function GuildInfo(info)
	FadeRegions(info)
	OwnText(info)
	Title(info.TitleText)
	Label(info.Header1Label)
	Label(info.Header2Label)
	for _, challenge in ipairs(info.Challenges) do
		Face(challenge.label)
		Face(challenge.count)
	end
	ScrollBar(info.MOTDScrollFrame.ScrollBar)
	context.Body(info.MOTDScrollFrame.MOTD)
	ScrollBar(info.DetailsFrame.ScrollBar)
	Face(info.DetailsFrame:GetScrollChild().Details)
	Face(info.EditMOTDButton:GetFontString())
	Face(info.EditDetailsButton:GetFontString())
end

local function NewsRow(row)
	if not row._buiNewsRow then
		row._buiNewsRow = true
		RowHover(row)
		Face(row.text)
		Face(row.dash)
	end
	Fade(row.header)
end

local function BossModel(model)
	FadeRegions(model)
	Shell(model)
	Face(model.BossName)
	FadeRegions(model.TextFrame)
	Shell(model.TextFrame)
	Face(model.TextFrame.BossLocationText)
end

local function GuildNews(news)
	FadeRegions(news)
	OwnText(news)
	Title(news.TitleText)
	Face(news.NoNews)
	Face(news.SetFiltersButton:GetFontString())
	RowHover(news.GMImpeachButton)
	Face(news.GMImpeachButton.Text)
	ScrollBar(news.ScrollBar)
	Skin.SweepScrollBox(news.ScrollBox, Guard(NewsRow))
	BossModel(news.BossModel)
end

local function NewsFilters(filters)
	FadeArt(filters)
	Shell(filters)
	Title(filters.Title)
	Close(filters.CloseButton)
	for _, check in ipairs(filters.GuildNewsFilterButtons) do CheckBox(check) end
end

local function TextWindow(frame, title)
	FadeArt(frame)
	Shell(frame)
	Title(title)
	DialogButtons(frame)
	ShellBox(frame.Container)
	ScrollBar(frame.Container.ScrollFrame.ScrollBar)
end

local function StreamDialog(dialog)
	Dialog(dialog, dialog.TitleLabel)
	Each(dialog, { 'NameLabel', 'DescriptionLabel', 'TypeLabel' }, Label)
	EditBox(dialog.NameEdit)
	TextBox(dialog.Description)
	CheckBox(dialog.TypeCheckbox)
	Each(dialog, { 'Accept', 'Delete', 'Cancel' }, Button)
end

local function StreamEntry(entry)
	Face(entry.StreamName)
	WhiteHover(entry)
	SizedCheckBox(entry.ShowNotificationsButton)
	SizedCheckBox(entry.HideNotificationsButton)
end

local function StreamEntries(dialog)
	for _, entry in ipairs({ dialog.ScrollFrame.Child:GetChildren() }) do
		if entry.StreamName then Once(entry, StreamEntry) end
	end
end

local function NotificationDialog(dialog)
	Fade(dialog.BG)
	SelectorButtons(dialog)
	Shell(dialog)
	Title(dialog.TitleLabel)
	Dropdown(dialog.CommunitiesListDropdown)
	ScrollBar(dialog.ScrollFrame.ScrollBar)
	local child = dialog.ScrollFrame.Child
	Face(child.SettingsLabel)
	CheckBox(child.QuickJoinButton)
	Button(child.NoneButton)
	Button(child.AllButton)
	if not dialog._buiRefreshHooked then
		dialog._buiRefreshHooked = true
		Hook(dialog, 'Refresh', StreamEntries)
	end
	StreamEntries(dialog)
end

local function MessageBox(frame, inputKey)
	FadeRegions(frame)
	Label(frame.Label)
	TextBox(frame[inputKey])
end

local function RecruitmentDialog(dialog)
	Dialog(dialog, dialog.DialogLabel)
	Each(dialog, OPTION_ROWS, OptionRow)
	Each(dialog, POSTING_DROPDOWNS, LabeledDropdown)
	MessageBox(dialog.RecruitmentMessageFrame, 'RecruitmentMessageInput')
	Button(dialog.Accept)
	Button(dialog.Cancel)
end

local function SettingsDialog(dialog)
	Dialog(dialog, dialog.DialogLabel)
	Fade(dialog.IconPreviewRing)
	dialog.CircleMask:Hide()
	Each(dialog, { 'NameLabel', 'ShortNameLabel', 'DescriptionLabel', 'MessageOfTheDayLabel' }, Label)
	Face(dialog.ClubFinderPostingBannedError)
	FrameIcon(dialog, dialog.IconPreview)
	EditBox(dialog.NameEdit)
	EditBox(dialog.ShortNameEdit)
	TextBox(dialog.Description)
	TextBox(dialog.MessageOfTheDay)
	OptionRow(dialog.CrossFactionToggle)
	Each(dialog, OPTION_ROWS, OptionRow)
	Each(dialog, POSTING_DROPDOWNS, LabeledDropdown)
	Each(dialog, { 'ChangeAvatarButton', 'Delete', 'Accept', 'Cancel' }, Button)
end

local function AvatarButton(button)
	if not button.Icon or button._buiAvatar then return end
	button._buiAvatar = true
	WhiteHover(button)
	FrameIcon(button, button.Icon)
	Picked(button.Selected, PICKED_ALPHA.icon)
end

local function AvatarRow(row)
	if row.Icon then return AvatarButton(row) end
	for _, child in ipairs({ row:GetChildren() }) do AvatarButton(child) end
end

local function AvatarPicker(dialog)
	FadeRegions(dialog)
	SelectorButtons(dialog)
	Shell(dialog)
	OwnText(dialog)
	ScrollBar(dialog.ScrollBar)
	Skin.SweepScrollBox(dialog.ScrollBox, Guard(AvatarRow))
end

local function TicketRow(row)
	Fade(row.Stripe)
	RowHover(row)
	Each(row, { 'Creator', 'Link', 'Expires', 'Uses' }, Face)
	Button(row.CopyLinkButton)
	IconButton(row.RevokeButton)
end

local function TicketManager(dialog)
	Keep(dialog.Icon)
	Keep(dialog.CircleMask):Hide()
	FadeRegions(dialog)
	FrameIcon(dialog, dialog.Icon)
	Shell(dialog)
	OwnText(dialog)
	Title(dialog.DialogLabel)
	Each(dialog, { 'LinkToChat', 'Copy', 'GenerateLinkButton', 'Close' }, Button)
	Dropdown(dialog.ExpiresDropdown)
	Dropdown(dialog.UsesDropdown)
	IconButton(dialog.MaximizeButton)

	local manager = dialog.InviteManager
	FadeRegions(manager.ArtOverlay)
	Columns(manager.ColumnDisplay)
	Fade(manager.ScrollBox.Background)
	Rows(manager, TicketRow)
end

local function ApplicantRow(row)
	Fade(row:GetNormalTexture())
	RowHover(row)
	Each(row, { 'Name', 'Level', 'ItemLevel', 'Note', 'AllSpec', 'RequestStatus' }, Face)
	IconButton(row.CancelInvitationButton)
	Button(row.InviteButton)
	Face(row.InviteButton.Text)
end

local function ApplicantList(list)
	FadeArt(list.InsetFrame)
	Shell(list)
	Columns(list.ColumnDisplay)
	Rows(list, ApplicantRow)
end

local function RequestSpecs(request)
	if not request.SpecsPool then return end
	for spec in request.SpecsPool:EnumerateActive() do
		SizedCheckBox(spec.Checkbox)
		Face(spec.SpecName)
	end
end

local function RequestToJoin(request)
	if not request then return end
	Dialog(request, request.DialogLabel)
	Each(request, { 'ClubName', 'ClubDescription', 'ClubDescription2', 'ErrorDescription', 'RecruitingSpecDescriptions' }, Face)
	MessageBox(request.MessageFrame, 'MessageScroll')
	Button(request.Apply)
	Button(request.Cancel)
	RequestSpecs(request)
	if request._buiRequest then return end
	request._buiRequest = true
	Hook(request, 'Initialize', RequestSpecs)
end

local function WarningDialog(warning)
	if not warning then return end
	FadeKeys(warning, { 'BG' })
	Shell(warning)
	Face(warning.DialogLabel)
	Button(warning.Accept)
	Button(warning.Cancel)
end

local function Invitation(invitation)
	Each(invitation, { 'Icon', 'GuildBannerBackground', 'GuildBannerShadow', 'GuildBannerBorder', 'GuildBannerEmblemLogo', 'CircleMask' }, Keep)
	invitation.CircleMask:Hide()
	FadeRegions(invitation)
	FrameIcon(invitation, invitation.Icon)
	FadeArt(invitation.InsetFrame)
	Shell(invitation)
	Title(invitation.InvitationText)
	Skin.TipFace(invitation.Name, 'title', 1.5)
	Each(invitation, { 'Type', 'MemberCount', 'Leader', 'Description' }, Face)
	Each(invitation, { 'AcceptButton', 'DeclineButton', 'ApplyButton' }, Button)
	WarningDialog(invitation.WarningDialog)
	RequestToJoin(invitation.RequestToJoinFrame)
end

local function GuildCardArt(card)
	Fade(card.CardBackground)
	Shell(card)
	OwnText(card)
	Title(card.Name)
	Button(card.RequestJoin)
end

local function GuildCard(card)
	Once(card, GuildCardArt)
end

local function RefreshCardPages(cards)
	Skin.RefreshPageButtons(cards.PreviousPage, cards.NextPage)
end

local function GuildCards(cards)
	for _, card in ipairs(cards.Cards) do GuildCard(card) end
	Skin.TipPageButtons(cards.PreviousPage, cards.NextPage)
	if not cards._buiLayoutHooked then
		cards._buiLayoutHooked = true
		Hook(cards, 'RefreshLayout', RefreshCardPages)
	end
	Title(cards.SearchingSpinner.Label)
end

local function CommunityCard(card)
	Fade(card.Background)
	Fade(card.LogoBorder)
	card.CircleMask:Hide()
	WhiteHover(card)
	FrameIcon(card, card.CommunityLogo)
	Shell(card)
	OwnText(card)
	Title(card.Name)
	Face(card.RequestJoin.InvitedString)
end

local function FinderOptions(options)
	Title(options.PendingTextFrame.Text)
	Each(options, { 'ClubFilterDropdown', 'ClubSizeDropdown', 'SortByDropdown' }, LabeledDropdown)
	Each(options, { 'TankRoleFrame', 'HealerRoleFrame', 'DpsRoleFrame' }, function(role) SizedCheckBox(role.Checkbox) end)
	EditBox(options.SearchBox, { left = -5, top = 7, bottom = 7 })
	Button(options.Search)
end

local function HookFinderTabs(tabs, Refresh)
	for _, tab in ipairs(tabs) do Hook(tab, 'SetTab', Refresh) end
end

local function Finder(finder)
	FinderOptions(finder.OptionsList)
	GuildCards(finder.GuildCards)
	GuildCards(finder.PendingGuildCards)
	Rows(finder.CommunityCards, CommunityCard)
	Rows(finder.PendingCommunityCards, CommunityCard)
	RequestToJoin(finder.RequestToJoinFrame)
	FadeArt(finder.InsetFrame)
	Skin.TipFace(finder.InsetFrame.GuildDescription, 'title')
	Skin.TipFace(finder.InsetFrame.ErrorDescription, 'title')
	FadeArt(finder.DisabledFrame)
	Skin.TipFace(finder.DisabledFrame.Title, 'title', 2)
	Skin.TipFace(finder.DisabledFrame.Description, 'title')
	SideTabs(finder, { 'ClubFinderSearchTab', 'ClubFinderPendingTab' }, HookFinderTabs)
end

local function NameChange(frame)
	FadeRegions(frame)
	Shell(frame)
	OwnText(frame)
	Title(frame.RenameText)
	Close(frame.CloseButton)
	Button(frame.Button)
	EditBox(frame.EditBox)
end

local function MainFrame(frame)
	context.Chrome(frame)
	Keep(frame.PortraitOverlay.CircleMask)
	FadeRegions(frame.PortraitOverlay)
	SideTabs(frame, { 'ChatTab', 'RosterTab', 'GuildBenefitsTab', 'GuildInfoTab' }, function(_, Refresh)
		Hook(frame, 'UpdateCommunitiesTabs', Refresh)
	end)
	Each(frame, { 'StreamDropdown', 'GuildMemberListDropdown', 'CommunityMemberListDropdown', 'CommunitiesListDropdown' }, Dropdown)

	local addToChat = frame.AddToChatButton
	FadeRegions(addToChat)
	Shell(addToChat)
	Skin.TipArrow(addToChat, true)
	Label(addToChat.Label)
	Button(frame.InviteButton)
	Button(frame.GuildLogButton)
	Each(frame.CommunitiesControlFrame, { 'CommunitiesSettingsButton', 'GuildControlButton', 'GuildRecruitmentButton' }, Button)

	local expiration = frame.PostingExpirationText
	OwnText(expiration)
	Fade(expiration.InfoButton)
	expiration.InfoButton:EnableMouse(false)
end

local function SkinCommunities(frame)
	MainFrame(frame)
	CommunitiesList(frame.CommunitiesList)
	Chat(frame)
	MemberList(frame.MemberList)
	MemberDetail(frame.GuildMemberDetailFrame)
	Benefits(frame.GuildBenefitsFrame)
	FadeRegions(frame.GuildDetailsFrame)
	GuildInfo(frame.GuildDetailsFrame.Info)
	GuildNews(frame.GuildDetailsFrame.News)
	NewsFilters(CommunitiesGuildNewsFiltersFrame)

	TextWindow(CommunitiesGuildLogFrame, CommunitiesGuildLogFrameTitle)
	context.Body(CommunitiesGuildLogFrame.Container.ScrollFrame.Child.HTMLFrame)
	TextWindow(CommunitiesGuildTextEditFrame, CommunitiesGuildTextEditFrame.Title)
	Face(CommunitiesGuildTextEditFrame.Container.ScrollFrame.EditBox)

	StreamDialog(frame.EditStreamDialog)
	NotificationDialog(frame.NotificationSettingsDialog)
	RecruitmentDialog(frame.RecruitmentDialog)
	SettingsDialog(CommunitiesSettingsDialog)
	AvatarPicker(CommunitiesAvatarPickerDialog)
	TicketManager(CommunitiesTicketManagerDialog)
	ApplicantList(frame.ApplicantList)
	Each(frame, { 'InvitationFrame', 'TicketFrame', 'ClubFinderInvitationFrame' }, Invitation)
	Finder(frame.GuildFinderFrame)
	Finder(frame.CommunityFinderFrame)
	Each(frame, { 'GuildNameChangeFrame', 'CommunityNameChangeFrame', 'GuildPostingChangeFrame', 'CommunityPostingChangeFrame' }, NameChange)
end

local function BankSlotArt(button)
	Fade(button:GetNormalTexture())
	Fade(button.IconBorder)
	Fade(button.IconOverlay)
end

local function BankSlot(button)
	Once(button, BankSlotArt)
	if button._buiBankSlot then return end
	button._buiBankSlot = true
	local fill = context.Own(button:CreateTexture(nil, 'BACKGROUND'))
	fill:SetAllPoints(button.icon)
	Painter.Fill(fill, 'skinBackground')
	FrameIcon(button, button.icon)
end

local function RefreshBankSlots(frame)
	if frame.mode ~= 'bank' then return end
	local tab = GetCurrentGuildBankTab()
	for _, column in ipairs(frame.Columns) do
		for _, button in ipairs(column.Buttons) do
			if button._buiBankSlot then
				local _, _, _, _, quality = GetGuildBankItemInfo(tab, button:GetID())
				Skin.CropIcon(button.icon)
				Skin.SetIconEdgeRarity(button.icon, quality)
			end
		end
	end
end

local function BankTab(tab)
	tab._buiBankTab = true
	FadeRegions(tab)
	local button = tab.Button
	Fade(button.NormalTexture)
	Fade(button:GetPushedTexture())
	Fade(button:GetCheckedTexture())
	WhiteHover(button)
	Skin.CropIcon(button.IconTexture)
	Shell(button, 1)
	Skin.TipCount(button.Count)
end

local function RefreshBankTabs(frame)
	for _, tab in ipairs(frame.BankTabs) do
		if tab._buiBankTab then
			Skin.CropIcon(tab.Button.IconTexture)
			Skin.TipShellEdges(tab.Button, tab.Button:GetChecked() == true)
		end
	end
end

local function BankIcon(button)
	Keep(button.Icon)
	Keep(button.SelectedTexture)
	WhiteHover(button)
	FadeRegions(button)
	FrameIcon(button, button.Icon)
	if button.SelectedTexture then Picked(button.SelectedTexture, PICKED_ALPHA.icon) end
end

local function BankPopup(popup)
	local box, picked = popup.BorderBox, popup.BorderBox.SelectedIconArea
	Fade(popup.BG)
	FadeKeys(popup, { 'BorderBox' })
	Shell(popup)
	Label(box.EditBoxHeaderText)
	Face(box.IconSelectionText)
	FadeKeys(box.IconSelectorEditBox, { 'IconSelectorPopupNameLeft', 'IconSelectorPopupNameMiddle', 'IconSelectorPopupNameRight' })
	EditBox(box.IconSelectorEditBox)
	Dropdown(box.IconTypeDropdown)
	Button(box.OkayButton)
	Button(box.CancelButton)

	Keep(picked.SelectedIconButton.Icon)
	FadeRegions(picked.SelectedIconButton)
	FrameIcon(picked.SelectedIconButton, picked.SelectedIconButton.Icon)
	Skin.TipFaceTree(picked, 3)
	Skin.TipFaceTree(box.IconDragArea, 2)
	FadeRegions(popup.IconSelector)
	Rows(popup.IconSelector, BankIcon)
end

local function SkinBank(frame)
	context.Chrome(frame)
	FadeRegions(frame.Emblem)
	Face(frame.TabTitle)
	Label(frame.LimitLabel)
	Face(frame.ErrorMessage)
	for _, column in ipairs(frame.Columns) do
		Fade(column.Background)
		for _, button in ipairs(column.Buttons) do BankSlot(button) end
	end
	FadeRegions(frame.MoneyFrameBG)
	Label(frame.MoneyFrameBG.LimitLabel)
	Face(frame.MoneyFrameBG.UnlimitedLabel)
	Button(frame.DepositButton)
	Button(frame.WithdrawButton)

	Skin.RegisterTabStrip(frame, { GuildBankFrameTab1, GuildBankFrameTab2, GuildBankFrameTab3, GuildBankFrameTab4 }, context)
	for _, tab in ipairs(frame.BankTabs) do BankTab(tab) end
	OwnText(frame.BuyInfo)
	Button(frame.BuyInfo.PurchaseButton)
	ScrollBar(frame.Log.ScrollBar)
	Button(frame.Info.SaveButton)
	ScrollBar(frame.Info.ScrollFrame.ScrollBar)
	Face(frame.Info.ScrollFrame.EditBox)
	EditBox(GuildItemSearchBox)
	BankPopup(GuildBankPopupFrame)
end

local function RefreshBank(frame)
	Skin.RefreshTabStrip(frame)
	RefreshBankTabs(frame)
	RefreshBankSlots(frame)
end

local function RankRow(row)
	EditBox(row.nameBox)
	Label(row.rankLabel)
	Each(row, { 'deleteButton', 'downButton', 'upButton' }, IconButton)
end

local function RankRows()
	for rank = 1, GuildControlGetNumRanks() do
		local row = _G['GuildControlUIRankOrderFrameRank' .. rank]
		if row then Once(row, RankRow) end
	end
end

local function PermissionRow(row)
	local owned = row.owned
	FrameIcon(owned, owned.tabIcon)
	Face(owned.tabName)
	CheckBox(owned.viewCB)
	CheckBox(owned.depositCB)
	EditBox(owned.editBox)
	Label(_G[owned.editBox:GetName() .. 'LabelText'])
	OwnText(row.buy)
	Button(row.buy.button)
end

-- Blizzard makes these as the guild buys tabs
local function PermissionRows()
	local index = 1
	while _G['GuildControlBankTab' .. index] do
		Once(_G['GuildControlBankTab' .. index], PermissionRow)
		index = index + 1
	end
end

local function DiscordLinked(panel)
	OwnText(panel)
	Title(panel.linkedTitle)
	OptionRow(panel.SeparateStream)
	Button(panel.button)
end

local function DiscordUnlinked(panel)
	Face(panel.unlinkedTitle)
	Button(panel.button)
end

local function DiscordPanels()
	if DiscordLinkFrame then Once(DiscordLinkFrame, DiscordLinked) end
	if DiscordUnlinkFrame then Once(DiscordUnlinkFrame, DiscordUnlinked) end
end

local function TextDropdown(dropdown)
	Dropdown(dropdown)
	OwnText(dropdown)
end

local function RankPermissions(permissions)
	TextDropdown(permissions.dropdown)
	Face(permissions.OfficerPermissions)
	Label(GuildControlUIRankSettingsFrameBankLabel)
	CheckBox(permissions.OfficerCheckbox)
	for flag = 1, NUM_RANK_FLAGS do CheckBox(_G['GuildControlUIRankSettingsFrameCheckbox' .. flag]) end
	EditBox(permissions.goldBox)
	OwnText(permissions.goldBox)
end

local function SkinControl(frame)
	FadeArt(frame)
	Shell(frame)
	Title(GuildControlUITitle)
	Close(GuildControlUICloseButton)
	Dropdown(frame.dropdown)
	FadeRegions(GuildControlUIHbar)
	Button(frame.orderFrame.newButton)
	Button(frame.orderFrame.dupButton)

	local inset = frame.bankTabFrame.inset
	TextDropdown(frame.bankTabFrame.dropdown)
	FadeArt(inset)
	Shell(inset)
	ScrollBar(inset.scrollFrame.ScrollBar)

	local discord = frame.discordFrame
	TextDropdown(discord.serverDropdown)
	TextDropdown(discord.channelDropdown)
	Button(discord.channelButton)
	Face(discord.channelListTitle)
	Face(discord.noChannelsError)
	RankPermissions(frame.rankPermFrame)
end

context.Window('CommunitiesFrame', {
	skin = SkinCommunities,
	show = function()
		for _, tabs in pairs(tabGroups) do RefreshTabs(tabs) end
	end,
})

context.Window('GuildBankFrame', {
	skin = SkinBank,
	show = RefreshBank,
	install = function(frame)
		Hook(frame, 'Update', RefreshBankSlots)
		Hook(frame, 'UpdateTabs', RefreshBankTabs)
	end,
})

context.Window('GuildControlUI', {
	skin = SkinControl,
	show = function()
		RankRows()
		PermissionRows()
		DiscordPanels()
	end,
	install = function()
		Hook('GuildControlUI_RankOrder_Update', RankRows)
		Hook('GuildControlUI_BankTabPermissions_Update', PermissionRows)
		Hook('GuildControlUI_Discord_Update', DiscordPanels)
	end,
})
