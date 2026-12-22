local _, BUI = ...

local ActionBars = BUI.ActionBars
local LibActionButton = LibStub('LibActionButton-1.0-BluUI')

local GAP_INTERVAL = 0.1
local CLOSE_ENOUGH = 0.01

local function TargetAlpha(bar)
	if ActionBars.BarUnlocked(bar.key) or ActionBars.KeybindModeActive() then return 1 end
	if bar.contentHidden then return 0 end

	local barSettings = ActionBars.GetBarSettings(bar.key)
	local alpha = barSettings.alpha / 100
	if barSettings.fadeEnabled and not bar.hovered then alpha = alpha * barSettings.fadeAlpha / 100 end
	return alpha
end

local function StopFade(bar)
	bar.fading = false
	bar.header:SetScript('OnUpdate', nil)
end

local function StepFade(header)
	local bar = header._buiFadeBar
	local progress = (GetTime() - bar.fadeStart) / bar.fadeSeconds
	if progress >= 1 then
		header:SetAlpha(bar.fadeTarget)
		return StopFade(bar)
	end

	local eased = progress * progress * (3 - 2 * progress)
	header:SetAlpha(bar.fadeFrom + (bar.fadeTarget - bar.fadeFrom) * eased)
end

local function AtTarget(bar, target)
	if bar.fadeTarget ~= target then return false end
	-- a hidden bar doesn't tick, so a fade on one never finishes
	if bar.fading and bar.header:IsShown() then return true end
	return math.abs(bar.header:GetAlpha() - target) < CLOSE_ENOUGH
end

local function FadeTo(bar, target, seconds)
	if AtTarget(bar, target) then return end

	StopFade(bar)
	bar.fadeTarget = target
	local current = bar.header:GetAlpha()
	if seconds <= 0 or math.abs(current - target) < CLOSE_ENOUGH then return bar.header:SetAlpha(target) end

	bar.fading = true
	bar.fadeFrom, bar.fadeStart, bar.fadeSeconds = current, GetTime(), seconds
	bar.header:SetScript('OnUpdate', StepFade)
end

local function ApplyBar(bar)
	local barSettings = ActionBars.GetBarSettings(bar.key)
	if barSettings.enabled then FadeTo(bar, TargetAlpha(bar), barSettings.fadeDuration) end
end

local function SetHovered(bar, hovered)
	if bar.hovered == hovered then return end

	bar.hovered = hovered
	ApplyBar(bar)
end

-- the open flyout and the bar it came from, ours or Blizzard's
local function OpenFlyout()
	local flyout = LibActionButton.flyoutHandler
	if not flyout or not flyout:IsShown() then flyout = SpellFlyout end
	if not flyout or not flyout:IsShown() then return nil end

	local owner = flyout:GetParent()
	return owner and owner._buiFadeBar, flyout
end

local function CursorOverBar(bar)
	if bar.header:IsMouseOver() then return true end

	local flyoutBar, flyout = OpenFlyout()
	return flyoutBar == bar and flyout:IsMouseOver()
end

local function StopGapWatch(bar)
	if not bar.gapWatch then return end

	bar.gapWatch:Cancel()
	bar.gapWatch = nil
end

-- mouse is in the gap between two buttons, nothing tells us when it leaves
local function StartGapWatch(bar)
	if bar.gapWatch then return end

	bar.gapWatch = C_Timer.NewTicker(GAP_INTERVAL, function()
		if bar.hoverCount == 0 and CursorOverBar(bar) then return end

		StopGapWatch(bar)
		if bar.hoverCount == 0 then SetHovered(bar, false) end
	end)
end

local function Enter(bar)
	if not bar then return end

	bar.hoverCount = bar.hoverCount + 1
	StopGapWatch(bar)
	SetHovered(bar, true)
end

local function Leave(bar)
	if not bar then return end

	bar.hoverCount = math.max(0, bar.hoverCount - 1)
	if bar.hoverCount > 0 or bar.leavePending then return end

	-- wait a frame, the next button's OnEnter comes after this
	bar.leavePending = true
	C_Timer.After(0, function()
		bar.leavePending = nil
		if bar.hoverCount > 0 then return end
		if CursorOverBar(bar) then StartGapWatch(bar) else SetHovered(bar, false) end
	end)
end

local function OnFrameEnter(frame)
	Enter(frame._buiFadeBar)
end

local function OnFrameLeave(frame)
	Leave(frame._buiFadeBar)
end

local function OnFlyoutButtonEnter()
	Enter((OpenFlyout()))
end

local function OnFlyoutButtonLeave()
	Leave((OpenFlyout()))
end

local function OnFlyoutHidden(flyout)
	local owner = flyout:GetParent()
	local bar = owner and owner._buiFadeBar
	if bar and bar.hoverCount == 0 and not bar.header:IsMouseOver() then SetHovered(bar, false) end
end

function ActionBars.HookFadeFrames(bar, frames)
	for _, frame in ipairs(frames) do
		frame._buiFadeBar = bar
		if not frame._buiFadeHooked then
			frame._buiFadeHooked = true
			frame:HookScript('OnEnter', OnFrameEnter)
			frame:HookScript('OnLeave', OnFrameLeave)
		end
	end
end

local function HookFlyoutButton(button)
	if button._buiFadeHooked then return end
	button._buiFadeHooked = true
	button:HookScript('OnEnter', OnFlyoutButtonEnter)
	button:HookScript('OnLeave', OnFlyoutButtonLeave)

	local flyout = LibActionButton.flyoutHandler
	if flyout and not flyout._buiFadeHooked then
		flyout._buiFadeHooked = true
		flyout:HookScript('OnHide', OnFlyoutHidden)
	end
end

local function HookBar(bar)
	if not bar.fadeHooked then
		bar.fadeHooked = true
		bar.header:HookScript('OnShow', function() ApplyBar(bar) end)
		ActionBars.HookFadeFrames(bar, { bar.header })
		ActionBars.HookFadeFrames(bar, bar.buttons)
	end
	for _, button in ipairs(LibActionButton.FlyoutButtons) do HookFlyoutButton(button) end
end

local function SyncHeaderMotion(bar, barSettings)
	local wanted = barSettings.enabled and barSettings.fadeEnabled
	if bar.headerMotion == wanted then return end
	if InCombatLockdown() and bar.header:IsProtected() then
		return ActionBars.RunSecure('FadeMotion', ActionBars.RefreshFade)
	end

	bar.headerMotion = wanted
	bar.header:SetMouseMotionEnabled(wanted)
end

local function RefreshBar(bar)
	local barSettings = ActionBars.GetBarSettings(bar.key)
	HookBar(bar)
	SyncHeaderMotion(bar, barSettings)
	if not barSettings.enabled then return end

	if barSettings.fadeEnabled then bar.hovered = CursorOverBar(bar) else StopGapWatch(bar) end
	ApplyBar(bar)
end

function ActionBars.RefreshBarFade(key)
	local bar = ActionBars.bars[key]
	if bar then RefreshBar(bar) end
end

function ActionBars.RefreshFade()
	for _, bar in pairs(ActionBars.bars) do RefreshBar(bar) end
end

-- a class with no stances, the bar's still there but shouldn't look like it
function ActionBars.SetBarContentHidden(bar, hidden)
	if bar.contentHidden == hidden then return end

	bar.contentHidden = hidden
	ActionBars.ApplyBarMouse(bar)
	StopFade(bar)
	bar.fadeTarget = nil
	FadeTo(bar, TargetAlpha(bar), 0)
	RefreshBar(bar)
end

LibActionButton.RegisterCallback('ActionBars.Fade', 'OnFlyoutButtonCreated', function(_, button) HookFlyoutButton(button) end)
ActionBars.OnMoversChanged('fade', ActionBars.RefreshFade)
