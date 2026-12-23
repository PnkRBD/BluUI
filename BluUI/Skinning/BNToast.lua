local _, BUI = ...

local Skin = BUI.Skinning

local isPreviewing = false

local function ShowPreview()
	if InCombatLockdown() then return end
	isPreviewing = true
	-- 5 is a new invite, blizzard keeps the name for it to itself
	BNToastFrame:AddToast(5)
	C_Timer.After(0.05, function()
		if isPreviewing and BNToastFrame:IsShown() then AlertFrame_PauseOutAnimation(BNToastFrame) end
	end)
end

local function HidePreview()
	isPreviewing = false
	if BNToastFrame:IsShown() then AlertFrame_PlayOutAnimation(BNToastFrame, 0) end
end

local context = Skin.Define('bnetToast', {
	name = 'Battle.net Toasts',
	description = 'The small pop-up when a Battle.net friend comes online, goes offline, broadcasts or sends an invite: dark shell, framed portrait, library font, flat close button.',
	icon = 'Interface/FriendsFrame/Battlenet-Battleneticon',
	unlock = {
		tooltip = 'Show a test toast held on screen so you can drag it where you want. Click again to dismiss it.',
		get = function() return isPreviewing and BNToastFrame:IsShown() end,
		set = function(value)
			if value then
				ShowPreview()
			else
				HidePreview()
			end
		end,
	},
})
local Fade, Shell, Body = context.Fade, context.Shell, context.Body

local function SkinTooltip(tooltip)
	context.FadeRegions(tooltip)
	Fade(tooltip.NineSlice)
	Shell(tooltip)
	Body(tooltip.Text)
end

context.Window('BNToastFrame', {
	skin = function(toast)
		if toast.backdropInfo then
			toast._buiBackdrop = toast.backdropInfo
			toast:SetBackdrop(nil)
		end
		Fade(BNToastFrameGlowFrame)
		Shell(toast)
		context.Close(toast.CloseButton)
		Body(toast.TopLine)
		Body(toast.MiddleLine)
		Body(toast.BottomLine)
		Body(toast.DoubleLine)
		Body(toast.Text)
		Skin.TipIconFrame(toast, toast.IconTexture)
		Skin.SetIconEdgeThickness(toast.IconTexture, 1)
		SkinTooltip(toast.TooltipFrame)
	end,
})

context.OnDisable(function()
	local toast = BNToastFrame
	if toast._buiBackdrop then
		toast:SetBackdrop(toast._buiBackdrop)
		toast._buiBackdrop = nil
	end
	Skin.SetIconEdgeThickness(toast.IconTexture, 0)
end)
