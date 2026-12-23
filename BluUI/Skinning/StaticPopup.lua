local _, BUI = ...

local Skin = BUI.Skinning

local SCALE_KEY = 'staticpopupScale'
local DIALOG_COUNT = 4
local RESURRECTS = { RESURRECT = true, RESURRECT_NO_SICKNESS = true, RESURRECT_NO_TIMER = true }

local context = Skin.Define('staticpopup', {
	name = 'Popups',
	description = 'Resurrect, release, confirm and other Blizzard popup dialogs drawn like the BluUI tooltip.',
	icon = 'Interface/Icons/INV_Misc_Note_02',
})

local function AcceptPulse(button)
	local pulse = button:CreateAnimationGroup()
	pulse:SetLooping('BOUNCE')
	for _, edge in ipairs(button._buiShell.edges) do
		local fade = pulse:CreateAnimation('Alpha')
		fade:SetTarget(edge)
		fade:SetFromAlpha(1)
		fade:SetToAlpha(0.15)
		fade:SetDuration(0.6)
		fade:SetSmoothing('IN_OUT')
	end

	-- the hover color would wipe it on the way out
	button:HookScript('OnLeave', function()
		if pulse:IsPlaying() then Skin.TipShellEdges(button, true) end
	end)
	return pulse
end

local function StopPulse(dialog)
	local button = dialog.ButtonContainer.Button1
	local pulse = button._buiAcceptPulse
	if not pulse or not pulse:IsPlaying() then return end
	pulse:Stop()
	Skin.TipShellEdges(button, false)
end

-- a res is easy to miss, so its accept button pulses
local function RefreshPulse(dialog)
	if not RESURRECTS[dialog.which] then return StopPulse(dialog) end
	local button = dialog.ButtonContainer.Button1
	Skin.TipShellEdges(button, true)
	button._buiAcceptPulse = button._buiAcceptPulse or AcceptPulse(button)
	if not button._buiAcceptPulse:IsPlaying() then button._buiAcceptPulse:Play() end
end

local function SkinDialog(dialog)
	context.FadeRegions(dialog)
	context.Fade(dialog.BG)
end

local function RefreshDialog(dialog)
	local scale = BUI.GetDB().skinning[SCALE_KEY]
	context.Shell(dialog)
	Skin.TipFont(dialog.Text, 'body', scale)
	for index = 1, 4 do context.Button(dialog.ButtonContainer['Button' .. index], scale) end
	context.Button(dialog.ExtraButton, scale)
	RefreshPulse(dialog)
end

local function RefreshShown()
	if not context.Enabled() then return end
	for index = 1, DIALOG_COUNT do
		local dialog = _G['StaticPopup' .. index]
		if dialog:IsShown() then RefreshDialog(dialog) end
	end
end

for index = 1, DIALOG_COUNT do
	context.Window('StaticPopup' .. index, {
		skin = SkinDialog,
		show = RefreshDialog,
		install = function(dialog) dialog:HookScript('OnHide', StopPulse) end,
	})
end

context.OnDisable(function()
	for index = 1, DIALOG_COUNT do StopPulse(_G['StaticPopup' .. index]) end
end)

context.info.settings = { Skin.ScaleOption(SCALE_KEY, RefreshShown) }
