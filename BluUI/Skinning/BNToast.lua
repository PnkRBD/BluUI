local _, BUI = ...

local Skin = BUI.Skinning

local isPreviewing = false

-- 5 is a new invite, blizzard keeps the name for it to itself
local function ShowInvite()
	BNToastFrame:AddToast(5)
end

-- the frame with two lines in it, the way the game fills one in. a real toast plays its sound every time
local function ShowSilent()
	local toast = BNToastFrame
	toast.MiddleLine:Hide()
	toast.DoubleLine:Hide()
	toast.TopLine:SetText('Battle.net toast')
	toast.TopLine:Show()
	toast.BottomLine:SetText(BN_TOAST_ONLINE)
	toast.BottomLine:SetPoint('TOPLEFT', toast.TopLine, 'BOTTOMLEFT', 0, -4)
	toast.BottomLine:Show()
	toast:SetHeight(50)
	AlertFrame_ShowNewAlert(toast)
end

local function HoldOnScreen(Show)
	if InCombatLockdown() then return end
	isPreviewing = true
	Show()
	C_Timer.After(0.05, function()
		if isPreviewing and BNToastFrame:IsShown() then AlertFrame_PauseOutAnimation(BNToastFrame) end
	end)
end

local function HidePreview()
	isPreviewing = false
	if BNToastFrame:IsShown() then AlertFrame_PlayOutAnimation(BNToastFrame, 0) end
end

local function SetPreview(isShown, Show)
	if isShown then HoldOnScreen(Show) else HidePreview() end
end

-- edit mode puts its box around a silent one
function Skin.SetBNToastSample(isShown)
	SetPreview(isShown, ShowSilent)
end

local context = Skin.Define('bnetToast', {
	name = 'Battle.net Toasts',
	description = 'The small pop-up when a Battle.net friend comes online, goes offline, broadcasts or sends an invite: dark shell, framed portrait, library font, flat close button.',
	icon = 'Interface/FriendsFrame/Battlenet-Battleneticon',
	unlock = {
		tooltip = 'Show a test toast held on screen so you can drag it where you want. Click again to dismiss it.',
		get = function() return isPreviewing and BNToastFrame:IsShown() end,
		set = function(value) SetPreview(value, ShowInvite) end,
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
