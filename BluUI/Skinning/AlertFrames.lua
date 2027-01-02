local _, BUI = ...

local ipairs = ipairs

local Skin = BUI.Skinning

local ICON_KEYS = { 'Icon', 'dungeonTexture', 'QuestTexture' }
local PART_KEYS = { 'Icon', 'Shield', 'lootItem' }
local KEEP_KEYS = {
	'RollTypeIcon', 'SpecIcon', 'heroicIcon', 'DigsiteTypeTexture', 'EmblemIcon', 'GuildTabardEmblem',
	'MissionType', 'Portrait', 'DieIcon', 'Banner', 'Checkmark',
}
local EFFECT_KEYS = {
	'Background2', 'Background3', 'Ring1', 'Particles1', 'Particles2', 'Particles3', 'Starglow',
	'Sheen', 'BorderGlow', 'BaseQualityBorder', 'UpgradeQualityBorder', 'Glow', 'LightRays', 'LightRays2', 'Sparkles',
}
-- blizzard turns these back on for every single toast
local RESHOWN_KEYS = { 'glow', 'shine', 'Background', 'BGAtlas', 'PvPBackground', 'RatedPvPBackground' }
local TITLE_KEYS = { 'Label', 'Title', 'Unlocked', 'ToastText', 'completionText', 'HeaderLabel', 'CollectedLabel', 'CompletedLabel' }
local BODY_KEYS = {
	'Name', 'Amount', 'instanceName', 'dungeonName', 'QuestName', 'ZoneName', 'DigsiteType',
	'Description', 'GuildName', 'DecorName', 'TaskName',
}

local context = Skin.Define('alerts', {
	name = 'Alert Toasts',
	description = 'Loot, money, achievement and other reward pop-ups in a dark card with a framed icon.',
	icon = 'Interface/Icons/INV_Misc_Bag_10',
	unlock = {
		tooltip = 'Unlock position. Drag the toast window, then click again to lock.',
		get = function() return Skin.ToastAnchors.IsUnlocked('alerts') end,
		set = function(value) Skin.ToastAnchors.SetUnlocked('alerts', value) end,
	},
})
local FadeRegions, Keep = context.FadeRegions, context.Keep

local skinned = {}

local function Each(frame, keys, Act)
	for _, key in ipairs(keys) do
		if frame[key] then Act(frame[key]) end
	end
end

local function EachToast(container, Act)
	for _, subSystem in ipairs(container.alertFrameSubSystems) do
		local pool = subSystem.alertFramePool
		if pool then
			for toast in pool:EnumerateActive() do
				if not toast:IsForbidden() then Act(toast) end
			end
		end
	end
end

local function Hide(region) region:Hide() end

local function ToastIcon(toast)
	if toast.lootItem then return toast.lootItem.Icon end

	for _, key in ipairs(ICON_KEYS) do
		local icon = toast[key]
		if icon then
			if icon:IsObjectType('Texture') then return icon end
			return icon.Texture
		end
	end
end

local function FadeArt(part)
	Each(part, KEEP_KEYS, Keep)
	FadeRegions(part)
end

local function SkinToast(toast)
	local icon = Keep(ToastIcon(toast))
	FadeArt(toast)
	Each(toast, PART_KEYS, FadeArt)
	Each(toast, EFFECT_KEYS, Hide)

	context.Shell(toast)
	Skin.HoverEdge(toast)
	if icon and not icon:GetAtlas() then Skin.SquareIcon(toast, icon) end

	Skin.TipFaceTree(toast, 2)
	Each(toast, TITLE_KEYS, context.Title)
	Each(toast, BODY_KEYS, context.Body)
	if toast.lootItem then Skin.TipCount(toast.lootItem.Count) end
end

local function ShowToast(toast)
	if toast.tradeSkillID then
		toast.Icon:SetMask('')
		Skin.CropIcon(toast.Icon)
	end
	if not skinned[toast] then
		skinned[toast] = true
		SkinToast(toast)
	end

	Each(toast, RESHOWN_KEYS, Hide)
	if toast.hyperlink then Skin.SetIconEdgeItemQuality(ToastIcon(toast), toast.hyperlink) end
	if toast.Shield then context.Face(toast.Shield.Points) end
end

local function SkinRewards(toast)
	if not toast.RewardFrames then return end

	for _, button in ipairs(toast.RewardFrames) do
		if not skinned[button] then
			skinned[button] = true
			local icon = Keep(button.texture)
			icon:RemoveMaskTexture(button.CircleMask)
			FadeRegions(button)
			Skin.SquareIcon(button, icon)
		end
	end
end

context.Window('AlertFrame', {
	install = function(frame)
		context.Hook(frame, 'AddAlertFrame', function(_, toast)
			if not toast:IsForbidden() then ShowToast(toast) end
		end)
		context.Hook('StandardRewardAlertFrame_AdjustRewardAnchors', SkinRewards)
	end,
	enable = function(frame) EachToast(frame, ShowToast) end,
})

context.OnDisable(function() wipe(skinned) end)

-- a toast only ever hangs by its bottom, the point the game sets too. one by its top would still be there on the game's next pass,
-- and that pass goes over the toasts in another order, so two would end up hanging on each other
local function StackDown(container)
	local saved = BUI.GetDB().alerts
	if saved.positioned ~= true or saved.posY <= 0 then return end

	local above
	EachToast(container, function(toast)
		toast:ClearAllPoints()
		if above then
			toast:SetPoint('BOTTOM', above, 'BOTTOM', 0, -toast:GetHeight() - 10)
		else
			toast:SetPoint('BOTTOM', container.baseAnchorFrame, 'TOP', 0, 10)
		end
		above = toast
	end)
end

Skin.ToastAnchors.Register({
	key = 'alerts',
	label = 'ALERT FRAMES',
	defaultY = 180,
	point = 'BOTTOM',
	sample = 'toast',
	sampleRelativePoint = 'TOP',
	config = function() return BUI.GetDB().alerts end,
	frame = function() return AlertFrame end,
	apply = function(frame, anchor)
		frame:ClearAllPoints()
		frame:SetAllPoints(anchor)
	end,
	hooks = function(reapply)
		hooksecurefunc(AlertFrame, 'UpdateAnchors', reapply)
		hooksecurefunc(AlertFrame, 'UpdateAnchors', StackDown)
	end,
})
