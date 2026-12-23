local _, BUI = ...

local Painter = BUI.Painter
local Skin = BUI.Skinning

local BAR_HEIGHT = 2
-- Blizzard's own border hangs over the bar by this much
local BAR_OVERHANG = 4

local context = Skin.Define('instanceabandon', {
	name = 'Abandon Instance Vote',
	description = 'The vote to abandon a dungeon, with a countdown by the title and a white timer line under it.',
	icon = 'Interface/Icons/INV_Misc_Key_03',
	newLook = true,
})

local countdown = Skin.Countdown(function() return InstanceAbandonPopup.timeleft end)

local function PlaceBar(popup, point, relativeTo, relativePoint, x, y, height)
	local border = popup.ProgressBarBorder
	border:ClearAllPoints()
	border:SetPoint(point .. 'LEFT', relativeTo, relativePoint .. 'LEFT', x, y)
	border:SetPoint(point .. 'RIGHT', relativeTo, relativePoint .. 'RIGHT', -x, y)
	border:SetHeight(height)
end

local function FitTitle(popup)
	popup.Text:SetWidth(popup:GetWidth() - Skin.TIP_PADDING_X * 2)
	popup:Layout()
end

local function SkinPopup(popup)
	context.Fade(popup.BG)
	context.Fade(popup.ProgressBarBorder)
	context.Shell(popup)
	context.Button(popup.ButtonContainer.Button1)
	context.Button(popup.ButtonContainer.Button2)
	context.Title(popup.Text)
	popup.Text:SetJustifyH('LEFT')
	context.Body(InstanceAbandonFrame.VoteText)
	context.Body(InstanceAbandonFrame.ResponseText)
	Painter.Text(InstanceAbandonFrame.ResponseText, 'skinTitle')

	PlaceBar(popup, 'TOP', popup.Text, 'BOTTOM', -BAR_OVERHANG, -4, BAR_HEIGHT)
	popup.ProgressBarFill:SetHeight(BAR_HEIGHT)
	Skin.SelectedTexture(popup.ProgressBarFill, 1)
	FitTitle(popup)
end

local function InstallPopup(popup)
	local text = context.Own(popup:CreateFontString(nil, 'OVERLAY'))
	text.ignoreInLayout = true
	text:SetPoint('TOPRIGHT', popup.Text, 'TOPRIGHT')
	context.Face(text)
	countdown.Add(text)

	local track = context.Own(popup:CreateTexture(nil, 'BACKGROUND', nil, -7))
	track.ignoreInLayout = true
	track:SetPoint('LEFT', popup.ProgressBarBorder, 'LEFT', BAR_OVERHANG, 0)
	track:SetPoint('RIGHT', popup.ProgressBarBorder, 'RIGHT', -BAR_OVERHANG, 0)
	track:SetHeight(BAR_HEIGHT)
	Painter.Fill(track, 'skinLine')

	popup:HookScript('OnHide', countdown.Stop)
	context.Hook(popup, 'Resize', FitTitle)
	context.Hook('StaticPopup_SetProgressBarTime', function(dialog)
		if dialog == popup then countdown.Start() end
	end)
	context.Hook(InstanceAbandonFrame, 'Refresh', function(votes)
		context.Body(votes.VoteText)
		if popup:IsShown() then popup:Layout() end
	end)
end

context.Window('InstanceAbandonPopup', { skin = SkinPopup, show = countdown.Start, install = InstallPopup })

-- Blizzard only sets these once, so hand them back the way they came
context.OnDisable(function()
	local popup = InstanceAbandonPopup
	countdown.Stop()
	popup.Text:SetJustifyH('CENTER')
	PlaceBar(popup, 'BOTTOM', popup, 'BOTTOM', 4, 4, 18)
	popup.ProgressBarFill:SetHeight(11)
	popup.ProgressBarFill:SetAtlas('ui-frame-lfg-progressbar-fill-green')
end)
