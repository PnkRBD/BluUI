local _, BUI = ...

local Skin = BUI.Skinning
local SELECTED_COLOR, MUTED_COLOR = Skin.SELECTED_COLOR, Skin.MUTED_COLOR

local HOLD_SECONDS = 3
local HOLD_LABEL = ('Hold the dice for %d seconds to roll'):format(HOLD_SECONDS)

local context = Skin.Define('bonusroll', {
	name = 'Bonus Roll',
	description = 'The bonus roll prompt in the dark shell with a framed icon, a white timer and an optional hold-to-roll on the dice.',
	icon = 'Interface/Icons/INV_Misc_Coin_19',
	newLook = true,
	unlock = {
		tooltip = 'Unlock position. Drag the bonus roll window, then click again to lock.',
		get = function() return Skin.ToastAnchors.IsUnlocked('bonusroll') end,
		set = function(value) Skin.ToastAnchors.SetUnlocked('bonusroll', value) end,
	},
})
local Title, Body = context.Title, context.Body

local rollButton, RollClick, specIcon, hint, sweep
local isHolding = false
local heldFor, shownSecond = 0, 0

local function WantsHold()
	return BUI.GetDB().skinning.bonusrollHoldToRoll ~= false
end

local function NeedsHold()
	return context.Enabled() and WantsHold()
end

local function ShowHint(text, role)
	hint:SetText(text)
	BUI.Painter.Text(hint, role)
	hint:Show()
end

local function ShowIdleHint()
	if isHolding then return end
	if NeedsHold() then
		ShowHint('HOLD TO ROLL', 'skinLabel')
	else
		hint:Hide()
	end
end

local function StopHold()
	isHolding = false
	rollButton:SetScript('OnUpdate', nil)
	sweep:Clear()
	sweep:Hide()
end

local function ShowSecond(second)
	if second == shownSecond then return end
	shownSecond = second
	sweep.count:SetFormattedText('%d', second)
end

local function OnHoldUpdate(button, elapsed)
	heldFor = heldFor + elapsed
	if heldFor < HOLD_SECONDS then
		ShowSecond(math.ceil(HOLD_SECONDS - heldFor))
		return
	end
	StopHold()
	hint:Hide()
	RollClick(button, 'LeftButton')
end

local function StartHold(button, mouseButton)
	if mouseButton ~= 'LeftButton' or not button:IsEnabled() or not NeedsHold() then return end

	isHolding, heldFor = true, 0
	ShowSecond(HOLD_SECONDS)
	sweep:Show()
	sweep:SetCooldown(GetTime(), HOLD_SECONDS)
	ShowHint('KEEP HOLDING', 'skinTitle')
	button:SetScript('OnUpdate', OnHoldUpdate)
end

local function CancelHold()
	if not isHolding then return end
	StopHold()
	ShowHint('HOLD TO ROLL', 'danger')
	C_Timer.After(0.8, ShowIdleHint)
end

local function ShowHoldTip()
	if not NeedsHold() then return end
	GameTooltip:AddLine(HOLD_LABEL .. '. Let go to cancel.', unpack(MUTED_COLOR, 1, 3))
	GameTooltip:Show()
end

local function SyncSpecEdge()
	Skin.SetIconEdgeThickness(specIcon, specIcon:IsShown() and 1 or 0)
end

local function ClickRoll(...)
	if not NeedsHold() then RollClick(...) end
end

local function Hint(button)
	local text = button:GetParent():CreateFontString(nil, 'OVERLAY')
	Skin.TipFont(text, 'label', 0.8)
	text:SetPoint('TOP', button, 'BOTTOM', 0, -1)
	return text
end

local function Sweep(button)
	local cooldown = CreateFrame('Cooldown', nil, button, 'CooldownFrameTemplate')
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetDrawSwipe(true)
	cooldown:SetReverse(true)
	cooldown:SetHideCountdownNumbers(true)
	cooldown:SetSwipeColor(SELECTED_COLOR[1], SELECTED_COLOR[2], SELECTED_COLOR[3], 0.3)

	cooldown.count = cooldown:CreateFontString(nil, 'OVERLAY')
	Skin.TipFont(cooldown.count, 'title', 1.5)
	cooldown.count:SetPoint('CENTER')
	return cooldown
end

local function SkinTimer(frame, timer)
	timer:ClearAllPoints()
	timer:SetPoint('BOTTOMLEFT', frame, 1, 1)
	timer:SetPoint('BOTTOMRIGHT', frame, -1, 1)
	timer:SetHeight(3)
	timer:SetStatusBarTexture(BUI.GetGlobalTexture())
	timer:SetStatusBarColor(SELECTED_COLOR[1], SELECTED_COLOR[2], SELECTED_COLOR[3], 1)
end

local function SkinRoll(frame)
	local prompt, rolling = frame.PromptFrame, frame.RollingFrame
	context.FadeKeys(frame, { 'Background', 'LootSpinnerBG', 'IconBorder', 'SpecRing' })
	context.Fade(frame.BlackBackgroundHoist.Background)
	context.Shell(frame)

	Skin.TipIconFrame(prompt, prompt.Icon)
	Skin.SquareIcon(frame, specIcon)
	SyncSpecEdge()

	Title(prompt.InfoFrame.Label)
	Body(prompt.InfoFrame.Cost)
	Skin.TipFont(frame.CurrentCountFrame.Text, 'label')
	Title(rolling.Label)
	Title(rolling.LootSpinnerFinalText)
	SkinTimer(frame, prompt.Timer)
end

-- blizzard shoves the timer below the frame, where our shell covers it
local function RaiseTimer(frame)
	frame.PromptFrame.Timer:SetFrameLevel(frame:GetFrameLevel() + 1)
end

local function InstallRoll(frame)
	local prompt = frame.PromptFrame
	rollButton, specIcon = prompt.RollButton, frame.SpecIcon
	RollClick = rollButton:GetScript('OnClick')
	hint = Hint(rollButton)
	sweep = Sweep(rollButton)

	rollButton:HookScript('OnMouseDown', StartHold)
	rollButton:HookScript('OnMouseUp', CancelHold)
	rollButton:HookScript('OnEnter', ShowHoldTip)
	rollButton:HookScript('OnShow', ShowIdleHint)
	rollButton:HookScript('OnHide', function()
		if isHolding then StopHold() end
	end)
	context.Hook(prompt.Icon, 'SetTexture', Skin.CropIcon)
	context.Hook(specIcon, 'Show', SyncSpecEdge)
	context.Hook(specIcon, 'Hide', SyncSpecEdge)
end

context.Window('BonusRollFrame', {
	skin = SkinRoll,
	show = RaiseTimer,
	install = InstallRoll,
	enable = function()
		rollButton:SetScript('OnClick', ClickRoll)
		ShowIdleHint()
	end,
})

context.OnDisable(function()
	if not rollButton then return end
	rollButton:SetScript('OnClick', RollClick)
	StopHold()
	hint:Hide()
	Skin.SetIconEdgeThickness(specIcon, 0)
end)

Skin.ToastAnchors.Register({
	key = 'bonusroll',
	label = 'BONUS ROLL',
	point = 'CENTER',
	sample = 'bonus',
	followFrame = true,
	defaultY = 340,
	frame = function() return BonusRollFrame end,
	hooks = function(reapply) hooksecurefunc(BottomManagedFrameContainer, 'Layout', reapply) end,
})

context.info.settings = {
	{
		label = HOLD_LABEL,
		get = WantsHold,
		set = function(value)
			BUI.GetDB().skinning.bonusrollHoldToRoll = value
			if hint then ShowIdleHint() end
		end,
	},
}
