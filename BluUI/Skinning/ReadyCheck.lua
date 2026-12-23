local _, BUI = ...

local IsSecret = BUI.Tools.IsSecretValue
local BUILib = BluUI.BUILibClient
local Skin = BUI.Skinning

local SCALE_KEY = 'readycheckScale'
local EVENT_KEY = 'Skin.ReadyCheck'
local GREEN = BUILib.Skin.COUNTDOWN_GREEN_COLOR
-- before the scale setting
local PROMPT = { minWidth = 240, maxWidth = 360, buttonHeight = 22, buttonGap = 8, rowGap = 10, textHeight = 14 }

local context = Skin.Define('readycheck', {
	name = 'Ready Check',
	description = 'Ready check prompt drawn like the BluUI tooltip, with a countdown of the time left.',
	icon = 'Interface/RaidFrame/ReadyCheck-Ready',
})

local checkEnds = 0
local countdown = Skin.Countdown(function() return checkEnds - GetTime() end, GREEN)
local countdownText, initiatorName
local isRecoloring = false

local function Scale()
	return BUI.GetDB().skinning[SCALE_KEY]
end

local function ColorInitiator()
	local current = ReadyCheckFrameText:GetText()
	if not initiatorName or not current or IsSecret(current) or current:find('|c', 1, true) then return end
	local red, green, blue = BUI.Tools.GetUnitClassColor(initiatorName)
	if not red then return end

	local colored = '|cff' .. BUI.Hex(red, green, blue) .. initiatorName .. '|r'
	local recolored, count = current:gsub(initiatorName:gsub('%W', '%%%0'), colored, 1)
	if count == 0 then return end
	isRecoloring = true
	ReadyCheckFrameText:SetText(recolored)
	isRecoloring = false
end

local function Even(value)
	return value + value % 2
end

local function LayoutPrompt()
	local scale = Scale()
	local function Scaled(value)
		return math.round(value * scale)
	end
	local listener, text = ReadyCheckListenerFrame, ReadyCheckFrameText
	local paddingX, paddingY = Scaled(Skin.TIP_PADDING_X), Scaled(Skin.TIP_PADDING_Y)
	local textTop = paddingY + Scaled(Skin.TIP_TITLE_BLOCK)
	local buttonHeight = Scaled(PROMPT.buttonHeight)

	text:SetWidth(0)
	local textWidth = text:GetStringWidth()
	if IsSecret(textWidth) then return end
	local width = math.min(math.round(textWidth) + paddingX * 2, Scaled(PROMPT.maxWidth))
	width = Even(math.max(Scaled(PROMPT.minWidth), width))

	local title = listener.TitleContainer.TitleText
	title:ClearAllPoints()
	title:SetPoint('TOPLEFT', listener, 'TOPLEFT', paddingX, -paddingY)
	title:SetJustifyH('LEFT')
	countdownText:ClearAllPoints()
	countdownText:SetPoint('TOPRIGHT', listener, 'TOPRIGHT', -paddingX, -paddingY)

	text:SetWidth(width - paddingX * 2)
	text:SetJustifyH('CENTER')
	text:SetWordWrap(true)
	text:SetNonSpaceWrap(true)
	text:ClearAllPoints()
	text:SetPoint('TOPLEFT', listener, 'TOPLEFT', paddingX, -textTop)
	local textHeight = text:GetStringHeight()
	textHeight = IsSecret(textHeight) and Scaled(PROMPT.textHeight) or math.round(textHeight)

	local buttonWidth = math.floor((width - paddingX * 2 - Scaled(PROMPT.buttonGap)) / 2)
	ReadyCheckFrameYesButton:SetSize(buttonWidth, buttonHeight)
	ReadyCheckFrameYesButton:ClearAllPoints()
	ReadyCheckFrameYesButton:SetPoint('BOTTOMLEFT', listener, 'BOTTOMLEFT', paddingX, paddingY)
	ReadyCheckFrameNoButton:SetSize(buttonWidth, buttonHeight)
	ReadyCheckFrameNoButton:ClearAllPoints()
	ReadyCheckFrameNoButton:SetPoint('BOTTOMRIGHT', listener, 'BOTTOMRIGHT', -paddingX, paddingY)

	ReadyCheckFrame:SetSize(width, Even(textTop + textHeight + Scaled(PROMPT.rowGap) + buttonHeight + paddingY))
end

local function RefreshText()
	-- our own SetText lands here too
	if isRecoloring then return end
	ColorInitiator()
	LayoutPrompt()
end

local function SkinPrompt(listener)
	context.FadeRegions(listener)
	context.FadeRegions(listener.NineSlice)
	context.Fade(listener.PortraitContainer)
end

local function RefreshPrompt(listener)
	local scale = Scale()
	context.Shell(listener)
	Skin.TipTitleLine(listener, scale)
	Skin.TipFont(listener.TitleContainer.TitleText, 'title', scale)
	Skin.TipFont(ReadyCheckFrameText, 'body', scale)
	Skin.TipFont(countdownText, 'body', scale)
	countdownText:SetTextColor(unpack(GREEN))
	context.Button(ReadyCheckFrameYesButton, scale)
	context.Button(ReadyCheckFrameNoButton, scale)
	RefreshText()
end

local function InstallPrompt(listener)
	countdownText = context.Own(listener:CreateFontString(nil, 'OVERLAY'))
	Skin.TipFont(countdownText, 'body', Scale())
	countdownText:SetJustifyH('RIGHT')
	countdown.Add(countdownText)
	listener:HookScript('OnHide', countdown.Stop)
	context.Hook(ReadyCheckFrameText, 'SetText', RefreshText)
	context.Hook(ReadyCheckFrameText, 'SetFormattedText', RefreshText)

	BUI.Events:Register('READY_CHECK', EVENT_KEY, context.Guard(function(_, initiator, seconds)
		initiatorName = initiator
		ColorInitiator()
		checkEnds = GetTime() + seconds
		countdown.Start()
	end))
	BUI.Events:Register('READY_CHECK_FINISHED', EVENT_KEY, countdown.Stop)
end

context.Window('ReadyCheckListenerFrame', { skin = SkinPrompt, show = RefreshPrompt, install = InstallPrompt })

context.OnDisable(function()
	countdown.Stop()
	local line = ReadyCheckListenerFrame._buiTipLine
	if line then line:Hide() end
end)

context.info.settings = {
	Skin.ScaleOption(SCALE_KEY, function()
		if context.Enabled() and ReadyCheckListenerFrame:IsShown() then RefreshPrompt(ReadyCheckListenerFrame) end
	end),
}
