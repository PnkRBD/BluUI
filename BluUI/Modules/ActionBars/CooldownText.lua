local _, BUI = ...

local ActionBars = BUI.ActionBars

local function ApplyThresholds(cooldown, settings)
	local threshold = settings.cooldownThreshold
	local decimals = settings.showCooldownDecimals and settings.cooldownDecimalThreshold or 0
	cooldown:SetCountdownMillisecondsThreshold(decimals)

	-- once a cooldown has a formatter it needs a new one to go back to plain
	local wanted = threshold > 0 or decimals > 0
	if wanted or cooldown._buiFormatter then
		cooldown._buiFormatter = wanted
		cooldown:SetCountdownFormatter(BUI.TimeFormat.GetFormatter(decimals, threshold, settings.cooldownThresholdColor))
	end
end

function ActionBars.StyleCooldownText(button, cooldown)
	-- flyout buttons have no bar, they copy bar 1
	local barSettings = ActionBars.GetBarSettings(button._buiBar) or ActionBars.GetBarSettings(1)
	cooldown:SetHideCountdownNumbers(not barSettings.showCooldownText)

	local text = BUI.Tools.CooldownFontString(cooldown)
	if not text then return end
	local fontReset = BUI.Pixel.ApplyFont(text, barSettings.cooldownFontSize, BUI.GetAddonFont(), 'OUTLINE')
	if cooldown._buiTextStyled and not fontReset then return end
	cooldown._buiTextStyled = true

	local settings = ActionBars.GetSettings()
	local color, anchor = settings.cooldownColor, settings.cooldownAnchor
	text:SetTextColor(color[1], color[2], color[3], color[4])
	text:ClearAllPoints()
	text:SetPoint(anchor, button, anchor, settings.cooldownOffsetX, settings.cooldownOffsetY)
	text:SetJustifyH(ActionBars.JustifyForAnchor(anchor))
	text:SetDrawLayer('OVERLAY', 7)
	ApplyThresholds(cooldown, settings)
end

local function RefreshButton(button)
	local cooldown = button.cooldown
	-- the vehicle button has none
	if not cooldown then return end

	cooldown._buiTextStyled = nil
	cooldown._buiSwipeApplied = nil
	ActionBars.StyleCooldownText(button, cooldown)
end

function ActionBars.RefreshCooldownText()
	ActionBars.ForEachButton(RefreshButton)
end

function ActionBars.RefreshBarCooldownText(key)
	local bar = ActionBars.bars[key]
	if not bar then return end

	for _, button in ipairs(bar.buttons) do RefreshButton(button) end
end
