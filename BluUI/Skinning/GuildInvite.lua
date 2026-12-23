local _, BUI = ...

local Skin = BUI.Skinning

local PADDING_X, PADDING_Y = Skin.TIP_PADDING_X, Skin.TIP_PADDING_Y
local INVITE = { width = 320, tabard = 62, textGap = 12, lineGap = 4, pointsGap = 6, blockGap = 10, rowGap = 12, buttonHeight = 22, buttonGap = 8, shield = 18 }
local TOP = PADDING_Y + Skin.TIP_TITLE_BLOCK
local ROOM = INVITE.width - PADDING_X * 2

local context = Skin.Define('guildinvite', {
	name = 'Guild Invite',
	description = 'The guild invitation prompt in the dark shell: tabard, guild name in white, achievement points and the reputation warning laid out cleanly, flat buttons, and a countdown until the invite expires.',
	icon = 'Interface/Icons/INV_Shirt_GuildTabard_01',
})

local title, countdownText
-- Blizzard keeps its own clock and declines at 60
local countdown = Skin.Countdown(function() return 60 - GuildInviteFrame.elapsed end)

local function Height(fontString)
	return math.round(fontString:GetStringHeight())
end

local function Place(region, point, relativeTo, relativePoint, x, y)
	region:ClearAllPoints()
	region:SetPoint(point, relativeTo, relativePoint, x, y)
end

local function PlaceNames(frame)
	local inviter, invite, guild, points = GuildInviteFrameInviterName, GuildInviteFrameInviteText, GuildInviteFrameGuildName, frame.Points
	local left = PADDING_X + INVITE.tabard + INVITE.textGap
	local width = INVITE.width - left - PADDING_X
	for _, text in ipairs({ inviter, invite, guild }) do
		text:SetSize(width, 0)
		text:SetJustifyH('LEFT')
		text:SetWordWrap(false)
	end
	Place(inviter, 'TOPLEFT', frame, 'TOPLEFT', left, -TOP)
	Place(invite, 'TOPLEFT', inviter, 'BOTTOMLEFT', 0, -INVITE.lineGap)
	Place(guild, 'TOPLEFT', invite, 'BOTTOMLEFT', 0, -INVITE.lineGap)

	points:SetSize(width, INVITE.shield)
	points.Text:SetHeight(0)
	points.Icon:SetSize(INVITE.shield, INVITE.shield)
	Place(points, 'TOPLEFT', guild, 'BOTTOMLEFT', 0, -INVITE.pointsGap)
	Place(points.Title, 'LEFT', points, 'LEFT', 0, 0)
	Place(points.Text, 'LEFT', points.Title, 'RIGHT', 6, 0)
	Place(points.Icon, 'LEFT', points.Text, 'RIGHT', 4, 0)
	return Height(inviter) + Height(invite) + Height(guild) + INVITE.lineGap * 2 + INVITE.pointsGap + INVITE.shield
end

local function PlaceWarning(frame, top)
	local warning = GuildInviteFrameWarningText
	Place(warning, 'TOPLEFT', frame, 'TOPLEFT', PADDING_X, -top - INVITE.blockGap)
	warning:SetSize(ROOM, 0)
	warning:SetJustifyH('LEFT')
	warning:SetWordWrap(true)
	return (warning:GetText() or '') ~= '' and INVITE.blockGap + Height(warning) or 0
end

local function LayoutInvite(frame)
	Place(GuildInviteFrameTabardBackground, 'TOPLEFT', frame, 'TOPLEFT', PADDING_X, -TOP)
	local height = TOP + math.max(INVITE.tabard, PlaceNames(frame))
	height = height + PlaceWarning(frame, height)

	local buttonWidth = math.floor((ROOM - INVITE.buttonGap) / 2)
	GuildInviteFrameJoinButton:SetSize(buttonWidth, INVITE.buttonHeight)
	GuildInviteFrameDeclineButton:SetSize(buttonWidth, INVITE.buttonHeight)
	Place(GuildInviteFrameJoinButton, 'BOTTOMLEFT', frame, 'BOTTOMLEFT', PADDING_X, PADDING_Y)
	Place(GuildInviteFrameDeclineButton, 'BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -PADDING_X, PADDING_Y)
	frame:SetSize(INVITE.width, height + INVITE.rowGap + INVITE.buttonHeight + PADDING_Y)
end

local function InstallInvite(frame)
	context.Keep(GuildInviteFrameTabardBackground)
	context.Keep(GuildInviteFrameTabardBorder)
	context.Keep(GuildInviteFrameTabardEmblem)

	title = context.Own(frame:CreateFontString(nil, 'OVERLAY'))
	title:SetPoint('TOPLEFT', frame, 'TOPLEFT', PADDING_X, -PADDING_Y)
	Skin.TipFont(title, 'title')
	title:SetText('Guild invitation')
	countdownText = context.Own(frame:CreateFontString(nil, 'OVERLAY'))
	countdownText:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -PADDING_X, -PADDING_Y)
	countdownText:SetJustifyH('RIGHT')
	Skin.TipFont(countdownText, 'body')
	countdown.Add(countdownText)
	context.ShowOwned(context.Enabled())

	frame:HookScript('OnHide', countdown.Stop)
	-- a second invite can come in while the first one is still up
	frame:HookScript('OnEvent', context.Guard(function(_, event)
		if event == 'GUILD_INVITE_REQUEST' then LayoutInvite(frame) end
	end))
end

local function SkinInvite(frame)
	context.FadeArt(frame)
	context.Shell(frame)
	Skin.TipTitleLine(frame)
	Skin.TipFont(GuildInviteFrameInviterName, 'body')
	Skin.TipFont(GuildInviteFrameInviteText, 'label')
	Skin.TipFont(GuildInviteFrameGuildName, 'title')
	Skin.TipFont(frame.Points.Title, 'label')
	Skin.TipFont(frame.Points.Text, 'body')
	Skin.TipFont(GuildInviteFrameWarningText, 'body')
	GuildInviteFrameWarningText:SetTextColor(0.94, 0.62, 0.42, 1)
	context.Button(GuildInviteFrameJoinButton)
	context.Button(GuildInviteFrameDeclineButton)
end

context.Window('GuildInviteFrame', {
	skin = SkinInvite,
	show = function(frame)
		LayoutInvite(frame)
		countdown.Start()
	end,
	install = InstallInvite,
})

context.OnDisable(function()
	countdown.Stop()
	local line = GuildInviteFrame._buiTipLine
	if line then line:Hide() end
end)
