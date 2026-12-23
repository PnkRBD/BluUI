local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local context = Skin.Define('greatvault', {
	name = 'Great Vault',
	description = 'The Great Vault window: dark shell, faded gold chrome, library style row titles and progress text, framed reward icons. Reward slots keep their own art.',
	icon = 'Interface/Icons/INV_Box_01',
})
local Hook = context.Hook
local Fade, FadeRegions, Shell = context.Fade, context.FadeRegions, context.Shell
local Body, Face = context.Body, context.Face

local function ReplaceDivider(divider)
	Fade(divider)
	divider._buiDividerLine = divider._buiDividerLine or context.Line(divider:GetParent(), divider, false, 40, 40, 'BORDER')
end

local function DimLocked(cover)
	if cover._buiDim then return end
	cover._buiDim = true
	for _, region in ipairs({ cover:GetRegions() }) do
		if region:IsObjectType('Texture') then
			region:ClearAllPoints()
			region:SetPoint('TOPLEFT', 2, -2)
			region:SetPoint('BOTTOMRIGHT', -2, 2)
			Skin.FlatTexture(region, 0, 0, 0, 0.55)
		end
	end
end

local function FrameIcon(item, link)
	Skin.SquareIcon(item, item.Icon)
	Skin.SetIconEdgeItemQuality(item.Icon, link)
end

local function SkinReward(item)
	if not item._buiItem then
		item._buiItem = true
		context.Keep(item.Icon)
		context.Keep(item.IconOverlay)
	end
	FadeRegions(item)
	FrameIcon(item, item.displayedItemDBID and C_WeeklyRewards.GetItemHyperlink(item.displayedItemDBID))
	Face(item.Name)
end

local function SkinActivity(activity)
	local kind = (activity.unlocked or activity.hasRewards) and 'body' or 'label'
	Skin.TipFont(activity.Threshold, kind)
	Skin.TipFont(activity.Progress, kind)
	if not activity._buiActivity then
		activity._buiActivity = true
		Hook(activity.ItemFrame, 'SetDisplayedItem', SkinReward)
	end
	SkinReward(activity.ItemFrame)
end

local function SkinConcession(concession)
	local rewards = concession.RewardsFrame
	Fade(concession.Background)
	Fade(concession.SelectedTexture)
	DimLocked(concession.UnselectedFrame)
	Shell(concession, 2)
	Skin.TipFont(rewards.Label, 'label')
	Skin.TipFont(rewards.Text, concession.unlocked and 'body' or 'label')
end

-- the consolation prize sits in the same list as the real rewards
local function RefreshActivities(frame)
	for _, activity in ipairs(frame.Activities) do
		if activity.RewardsFrame then
			SkinConcession(activity)
		else
			SkinActivity(activity)
		end
	end
end

local function SkinRowHeader(header)
	Fade(header.Border)
	Fade(header.Background)
	header.Background:SetAlpha(0.45)
	Skin.TipFont(header.Name, 'title', 1.5)
end

local function SkinOverlay(frame)
	local overlay = frame.Overlay
	if not overlay then return end
	Fade(overlay.Background)
	Fade(overlay.NineSlice)
	Fade(overlay.ModelScene)
	Shell(overlay)
	Skin.TipFont(overlay.Title, 'title', 1.3)
	Body(overlay.Text)
end

local function SkinWarning(warning)
	Fade(warning.NineSlice)
	Shell(warning)
	Body(warning.Description)
end

local function RefreshConfirm(confirm)
	local item, extras = confirm.ItemFrame, confirm.AlsoItemsFrame
	Fade(item.NameFrame)
	Fade(item.IconBorder)
	FrameIcon(item, item.itemHyperlink)
	Face(item.Name)
	Skin.TipCount(item.Count)

	Body(extras.Text)
	if extras.pool then
		for extra in extras.pool:EnumerateActive() do
			Fade(extra.IconBorder)
			FrameIcon(extra, extra.itemHyperlink)
		end
	end
	Skin.TipFaceTree(confirm.CurrencyFrame, 2)
end

local function SkinConfirm(frame)
	local confirm = frame.confirmSelectionFrame
	if not confirm then return end
	if not confirm._buiConfirm then
		confirm._buiConfirm = true
		Hook(confirm, 'RefreshRewards', RefreshConfirm)
	end
	RefreshConfirm(confirm)
end

context.Window('WeeklyRewardsFrame', {
	skin = function(frame)
		Fade(frame.Background)
		Fade(frame.BorderShadow)
		FadeRegions(frame.BorderContainer)
		ReplaceDivider(frame.Divider1)
		ReplaceDivider(frame.Divider2)
		Shell(frame, { all = 8, bottom = -14 })

		Skin.TipFont(frame.HeaderFrame.Text, 'title', 1.3)
		Fade(frame.HeaderFrame.HeaderDivider)
		Body(frame.PreviousRewardNotification)
		SkinRowHeader(frame.RaidFrame)
		SkinRowHeader(frame.MythicFrame)
		SkinRowHeader(frame.PVPFrame)
		SkinRowHeader(frame.WorldFrame)
		Skin.TipFont(frame.ConcessionsFrame.HeaderText, 'title')
		context.Button(frame.SelectRewardButton)
		context.Close(frame.CloseButton)
		SkinWarning(WeeklyRewardExpirationWarningDialog)
	end,
	show = function(frame)
		RefreshActivities(frame)
		SkinOverlay(frame)
		SkinConfirm(frame)
	end,
	install = function(frame)
		Hook(frame, 'Refresh', RefreshActivities)
		Hook(frame, 'SetUpActivity', function(_, header)
			SkinRowHeader(header)
			RefreshActivities(frame)
		end)
		Hook(frame, 'UpdateOverlay', SkinOverlay)
		Hook(frame, 'SelectReward', SkinConfirm)
		WeeklyRewardExpirationWarningDialog:HookScript('OnShow', context.Guard(SkinWarning))
	end,
})
