local _, BUI = ...

local ActionBars = BUI.ActionBars
local Pixel = BUI.Pixel
local LibActionButton = LibStub('LibActionButton-1.0-BluUI')

local ICON_CROP = 0.08
local BLIZZARD_BUTTON_SIZE = 45
local CAST_FRAME_KEYS = { 'SpellCastAnimFrame', 'InterruptDisplay', 'TargetReticleAnimFrame', 'CooldownFlash' }
local TEMPLATE_SCRIPTS = { 'OnAttributeChanged', 'OnEvent', 'OnUpdate', 'OnMouseDown', 'OnMouseUp', 'OnHide', 'OnShow' }

local function TextBlock(settings, name)
	local anchor = settings[name .. 'Anchor']
	return {
		font = { font = BUI.GetAddonFont(), size = settings[name .. 'FontSize'], flags = 'OUTLINE' },
		color = settings[name .. 'Color'],
		position = { anchor = anchor, relAnchor = anchor, offsetX = settings[name .. 'OffsetX'], offsetY = settings[name .. 'OffsetY'] },
		justifyH = ActionBars.JustifyForAnchor(anchor),
	}
end

function ActionBars.BuildButtonConfig(barIndex, buttonIndex)
	local settings = ActionBars.GetSettings()
	local barSettings = ActionBars.GetBarSettings(barIndex)
	return {
		outOfRangeColoring = 'button',
		tooltip = 'enabled',
		showGrid = not barSettings.hideEmptyButtons,
		keyBoundTarget = ActionBars.COMMAND_FOR_BAR[barIndex] .. buttonIndex,
		actionButtonUI = true,
		assistedHighlight = settings.showAssistedCombat,
		spellCastVFX = settings.castAnimation,
		cooldownCount = barSettings.showCooldownText,
		hideElements = {
			macro = not barSettings.showMacroText,
			hotkey = not barSettings.showHotkey,
			equipped = true,
			border = true,
			borderIfEmpty = true,
		},
		text = {
			hotkey = TextBlock(settings, 'hotkey'),
			count = TextBlock(settings, 'count'),
			macro = TextBlock(settings, 'macro'),
		},
	}
end

-- the extra button and the vehicle button don't have half of these textures
function ActionBars.FlattenStateTexture(texture, red, green, blue, alpha)
	if not texture then return end

	texture:SetAtlas(nil)
	texture:SetTexture(BUI.C.FALLBACK_TEXTURE)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetVertexColor(red, green, blue, alpha)
	texture:ClearAllPoints()
	texture:SetAllPoints(texture:GetParent())
end

function ActionBars.ApplyBorder(button)
	local settings = ActionBars.GetSettings()
	local color = settings.borderColor
	Pixel.ApplyBorder(button, settings.borderSize, color[1], color[2], color[3], color[4])
end

-- for the ones the button library doesn't run: extra, pet and stance
function ActionBars.StyleText(button, text, name)
	local settings = ActionBars.GetSettings()
	local color, anchor = settings[name .. 'Color'], settings[name .. 'Anchor']
	Pixel.ApplyFont(text, settings[name .. 'FontSize'], BUI.GetAddonFont(), 'OUTLINE')
	text:SetTextColor(color[1], color[2], color[3], color[4])
	text:SetSize(0, 0)
	text:ClearAllPoints()
	text:SetPoint(anchor, button, anchor, settings[name .. 'OffsetX'], settings[name .. 'OffsetY'])
	text:SetJustifyH(ActionBars.JustifyForAnchor(anchor))
end

-- the button library writes plain fonts, ours go over them
function ActionBars.StyleTexts(button)
	local texts = button.config.text
	for region, block in pairs({ [button.HotKey] = texts.hotkey, [button.Count] = texts.count, [button.Name] = texts.macro }) do
		Pixel.ApplyFont(region, block.font.size, block.font.font, block.font.flags)
	end
end

-- crops the long side so a wide button doesn't squash its icon
function ActionBars.ApplyIconCrop(button)
	local width, height = button:GetSize()
	local halfWidth, halfHeight = 0.5 - ICON_CROP, 0.5 - ICON_CROP
	if width > 0 and height > 0 and math.abs(width - height) > 0.5 then
		halfWidth = halfWidth * math.min(1, width / height)
		halfHeight = halfHeight * math.min(1, height / width)
	end
	button.icon:SetTexCoord(0.5 - halfWidth, 0.5 + halfWidth, 0.5 - halfHeight, 0.5 + halfHeight)
end

local function CoverButton(texture, button)
	if not texture then return end

	texture:ClearAllPoints()
	texture:SetAllPoints(button)
end

local function ScaleBlizzardGlows(button, scale, showAssistedCombat)
	local rotation = button.AssistedCombatRotationFrame
	if rotation then
		rotation:SetScale(scale)
		rotation:ClearAllPoints()
		rotation:SetPoint('CENTER')
		rotation:SetAlpha(showAssistedCombat and 1 or 0)
	end
	if button.AssistedCombatHighlightFrame then button.AssistedCombatHighlightFrame:SetScale(scale) end
	if button.SpellActivationAlert then button.SpellActivationAlert:SetScale(scale) end
	for _, key in ipairs(CAST_FRAME_KEYS) do
		if button[key] then button[key]:SetScale(scale) end
	end
end

local function FitButtonOverlays(button)
	local width = button:GetWidth()
	if width == 0 then return end

	-- the button library puts these two back to 52 wide on every update
	CoverButton(button.HighlightTexture, button)
	CoverButton(button.CheckedTexture, button)

	local showAssistedCombat = ActionBars.GetSettings().showAssistedCombat
	local rotation, highlight, alert = button.AssistedCombatRotationFrame, button.AssistedCombatHighlightFrame, button.SpellActivationAlert
	if highlight and not showAssistedCombat then highlight:Hide() end

	-- Blizzard only makes these frames when it needs them, so watch for new ones
	if button._buiFitWidth == width and button._buiFitAssist == showAssistedCombat and button._buiFitRotation == rotation
		and button._buiFitHighlight == highlight and button._buiFitAlert == alert then return end
	button._buiFitWidth, button._buiFitAssist = width, showAssistedCombat
	button._buiFitRotation, button._buiFitHighlight, button._buiFitAlert = rotation, highlight, alert
	ScaleBlizzardGlows(button, width / BLIZZARD_BUTTON_SIZE, showAssistedCombat)
end

local function StripTemplateArt(button)
	if button.NormalTexture then
		button.NormalTexture:SetTexture()
		button.NormalTexture:SetAlpha(0)
	end
	if button.IconMask then button.icon:RemoveMaskTexture(button.IconMask) end
	if button.SlotArt then
		button.SlotArt:SetAlpha(0)
		button.SlotArt:Hide()
	end
	if button.Flash then
		ActionBars.FlattenStateTexture(button.Flash, 1, 0.6, 0.2, 0.35)
		button.Flash:Hide()
	end
	if button.Border then button.Border:Hide() end
	if button.LevelLinkLockIcon then button.LevelLinkLockIcon:Hide() end
	button.cooldown:ClearAllPoints()
	button.cooldown:SetAllPoints(button)
end

local stylingCooldown = false

local function SwipeAllowed(cooldown)
	if cooldown.currentCooldownType and cooldown.currentCooldownType == COOLDOWN_TYPE_LOSS_OF_CONTROL then return false end

	local castFrame = cooldown:GetParent().SpellCastAnimFrame
	return not (castFrame and castFrame:IsShown())
end

local function ApplyCooldownStyle(cooldown)
	if stylingCooldown or (cooldown._buiSwipeApplied and cooldown._buiTextStyled) then return end

	stylingCooldown = true
	if SwipeAllowed(cooldown) then
		local color = ActionBars.GetSettings().swipeColor
		cooldown:SetSwipeColor(color[1], color[2], color[3], color[4])
		cooldown._buiSwipeApplied = true
	end
	ActionBars.StyleCooldownText(cooldown:GetParent(), cooldown)
	stylingCooldown = false
end

-- red is loss of control and no alpha is the cast bar, those stay Blizzard's
local function OnSwipeColorSet(cooldown, red, _, _, alpha)
	if stylingCooldown then return end

	cooldown._buiSwipeApplied = nil
	if alpha == 0 or red > 0 then return end
	ApplyCooldownStyle(cooldown)
end

function ActionBars.StyleCooldown(cooldown)
	if not cooldown._buiStyleHooked then
		cooldown._buiStyleHooked = true
		hooksecurefunc(cooldown, 'SetSwipeColor', OnSwipeColorSet)
		hooksecurefunc(cooldown, 'SetCooldown', ApplyCooldownStyle)
		hooksecurefunc(cooldown, 'SetCooldownFromDurationObject', ApplyCooldownStyle)
	end
	cooldown._buiTextStyled = nil
	cooldown._buiSwipeApplied = nil
	ApplyCooldownStyle(cooldown)
end

function ActionBars.EmptyButtonColor()
	local settings = ActionBars.GetSettings()
	if not settings.emptyButtonBackground then return 0, 0, 0, 0 end

	local color = settings.emptyButtonColor
	return color[1], color[2], color[3], color[4]
end

local function PaintEmptyFill(button)
	if not button._buiEmptyFill then
		button._buiEmptyFill = button:CreateTexture(nil, 'BACKGROUND', nil, -1)
		button._buiEmptyFill:SetAllPoints()
	end
	button._buiEmptyFill:SetColorTexture(ActionBars.EmptyButtonColor())
end

local function SyncEmptyFill(button)
	-- the vehicle button is never empty, it has no fill
	if not button._buiEmptyFill then return end

	button._buiEmptyFill:SetShown(not button:HasAction())
	button.SlotBackground:SetAlpha(0)
	button.SlotBackground:Hide()
end

function ActionBars.SyncEmptyButtonAlpha(button)
	SyncEmptyFill(button)
	local visible = button.config.showGrid or button:HasAction() or GetCursorInfo()
	button:SetAlpha(visible and 1 or 0)
end

function ActionBars.SyncButtonBorder(button)
	local settings = ActionBars.GetSettings()
	local state = (button:HasAction() or settings.emptyButtonBackground) and 'shown' or 'hidden'
	if button._buiBorderState == state then return end

	button._buiBorderState = state
	if state == 'hidden' then return Pixel.HideBorder(button) end

	local color = settings.borderColor
	Pixel.SetBorderColor(button, color[1], color[2], color[3], color[4])
end

function ActionBars.SkinButtonArt(button)
	local settings = ActionBars.GetSettings()
	local press = settings.pressColor
	local pressAlpha = settings.showKeyPresses and settings.pressOpacity / 100 or 0
	local checkedAlpha = button.config and button.config.actionButtonUI and 0 or 0.3

	StripTemplateArt(button)
	ActionBars.ApplyIconCrop(button)
	ActionBars.StyleCooldown(button.cooldown)
	ActionBars.FlattenStateTexture(button.HighlightTexture, 1, 1, 1, 0.15)
	ActionBars.FlattenStateTexture(button.PushedTexture, press[1], press[2], press[3], pressAlpha)
	ActionBars.FlattenStateTexture(button.CheckedTexture, 1, 1, 1, checkedAlpha)
	ActionBars.FlattenStateTexture(button.SpellHighlightTexture, 1, 0.85, 0.3, 0.35)
	ActionBars.FlattenStateTexture(button.NewActionTexture, 1, 1, 1, 0.2)
	ActionBars.ApplyBorder(button)
end

function ActionBars.SkinButton(button)
	ActionBars.SkinButtonArt(button)
	PaintEmptyFill(button)
	SyncEmptyFill(button)
	button._buiBorderState = nil
	ActionBars.SyncButtonBorder(button)
	FitButtonOverlays(button)
end

function ActionBars.ApplyHotkeyText(button)
	local command = button.config.keyBoundTarget
	if not command then return end

	local text = BUI.Keybinds.Format(GetBindingKey(command)) or ''
	button._formattedHotkey = text
	if button.HotKey:GetText() ~= text then button.HotKey:SetText(text) end
end

-- pet and stance buttons, Blizzard's template with its brain taken out
local function StoredHasAction(button)
	return button._hasAction == true
end

local function StoredSpellId(button)
	return button._spellID
end

local function NeutralizeTemplateButton(button)
	button:UnregisterAllEvents()
	for _, script in ipairs(TEMPLATE_SCRIPTS) do
		if button:HasScript(script) then button:SetScript(script, nil) end
	end
	if button.Arrow then
		button.Arrow:SetAlpha(0)
		button.Arrow:Hide()
	end
	if button.BorderShadow then button.BorderShadow:Hide() end
	if button.AutoCastOverlay then button.AutoCastOverlay:Hide() end
end

function ActionBars.NewTemplateButton(bar, index, template)
	local button = CreateFrame('CheckButton', bar.frameName .. 'Button' .. index, bar.header, template)
	button:SetID(index)
	NeutralizeTemplateButton(button)
	button.HasAction = StoredHasAction
	button.GetSpellId = StoredSpellId
	button._buiBar = bar.key
	button.config = { showGrid = true, keyBoundTarget = bar.command .. index }
	button:SetScript('OnLeave', GameTooltip_Hide)
	ActionBars.TrackKeyPresses(button)
	bar.buttons[index] = button
	return button
end

function ActionBars.StyleTemplateButtons(bar)
	local showHotkey = ActionBars.GetBarSettings(bar.key).showHotkey
	local clicks = GetCVarBool('ActionButtonUseKeyDown') and 'AnyDown' or 'AnyUp'
	for _, button in ipairs(bar.buttons) do
		button:RegisterForClicks(clicks)
		ActionBars.SkinButton(button)
		ActionBars.StyleText(button, button.HotKey, 'hotkey')
		button.HotKey:SetShown(showHotkey)
		ActionBars.ApplyHotkeyText(button)
	end
end

local clickThroughSuspended = false

-- full takes clicks, hover only does tooltips, off is an empty stance bar
local function WantedMouse(bar)
	if bar.contentHidden then return 'off' end
	if clickThroughSuspended or not ActionBars.GetBarSettings(bar.key).clickThrough then return 'full' end
	return 'hover'
end

function ActionBars.ApplyBarMouse(bar)
	local mouse = WantedMouse(bar)
	if bar.mouse == mouse then return end
	if InCombatLockdown() then
		return ActionBars.RunSecure('Mouse.' .. bar.key, function() ActionBars.ApplyBarMouse(bar) end)
	end

	bar.mouse = mouse
	for _, frame in ipairs(bar.MouseFrames and bar.MouseFrames() or bar.buttons) do
		frame:SetMouseClickEnabled(mouse == 'full')
		frame:SetMouseMotionEnabled(mouse ~= 'off')
	end
end

function ActionBars.SetClickThroughSuspended(suspended)
	clickThroughSuspended = suspended
	for _, bar in pairs(ActionBars.bars) do
		-- Blizzard's own buttons can't be bound from here
		if not bar.MouseFrames then ActionBars.ApplyBarMouse(bar) end
	end
end

function ActionBars.ApplyButtonLock(button)
	button:SetAttribute('buttonlock', ActionBars.GetSettings().lockButtons)
end

function ActionBars.ApplyPickupKey()
	local key = ActionBars.GetSettings().pickupKey
	if GetModifiedClick('PICKUPACTION') ~= key then SetModifiedClick('PICKUPACTION', key) end
end

function ActionBars.ApplyButtonConfig(bar)
	for buttonIndex, button in ipairs(bar.buttons) do
		button:UpdateConfig(ActionBars.BuildButtonConfig(bar.key, buttonIndex))
		ActionBars.StyleTexts(button)
		ActionBars.ApplyButtonLock(button)
		ActionBars.SkinButton(button)
		ActionBars.ApplyHotkeyText(button)
		ActionBars.SyncEmptyButtonAlpha(button)
	end
end

local function SkinFlyoutButton(button)
	button._buiBar = 'flyout'
	if button:GetScale() ~= 1 and not InCombatLockdown() then button:SetScale(1) end

	local config = ActionBars.BuildButtonConfig(1, 1)
	config.keyBoundTarget = nil
	config.hideElements.hotkey = true
	config.hideElements.macro = true
	button:UpdateConfig(config)
	ActionBars.StyleTexts(button)

	ActionBars.SkinButton(button)
	button._formattedHotkey = ''
	ActionBars.SyncEmptyButtonAlpha(button)
	if not button._buiFlyoutCrop then
		button._buiFlyoutCrop = true
		button:HookScript('OnSizeChanged', ActionBars.ApplyIconCrop)
	end
end

-- runs after the library's own layout and resizes it to match our buttons
local FLYOUT_LAYOUT = [[
	self:RunAttribute("BUI_LABHandleFlyout", ...)
	if not self:IsShown() then return end
	local parent = self:GetAttribute("flyoutParentHandle")
	local width = parent and parent:GetAttribute("buiFlyoutWidth")
	if not width then return end
	local height = parent:GetAttribute("buiFlyoutHeight") or width
	local gap = parent:GetAttribute("buiFlyoutGap") or 0
	local direction = parent:GetAttribute("flyoutDirection") or "UP"
	local count, previous = 0, nil
	for index = 1, self:GetAttribute("numFlyoutButtons") do
		local button = self:GetFrameRef("flyoutButton" .. index)
		if not button or not button:IsShown() then break end
		count = index
		button:SetScale(1)
		button:SetWidth(width)
		button:SetHeight(height)
		button:ClearAllPoints()
		if direction == "UP" then
			button:SetPoint("BOTTOM", previous or self, previous and "TOP" or "BOTTOM", 0, gap)
		elseif direction == "DOWN" then
			button:SetPoint("TOP", previous or self, previous and "BOTTOM" or "TOP", 0, -gap)
		elseif direction == "LEFT" then
			button:SetPoint("RIGHT", previous or self, previous and "LEFT" or "RIGHT", -gap, 0)
		else
			button:SetPoint("LEFT", previous or self, previous and "RIGHT" or "LEFT", gap, 0)
		end
		previous = button
	end
	if direction == "UP" or direction == "DOWN" then
		self:SetWidth(width)
		self:SetHeight((height + gap) * count + gap)
	else
		self:SetWidth((width + gap) * count + gap)
		self:SetHeight(height)
	end
]]

local function PrepareFlyoutFrame()
	local flyout = LibActionButton.flyoutHandler
	if not flyout then return end

	if flyout.Background then flyout.Background:Hide() end
	if flyout:GetAttribute('HandleFlyout') == FLYOUT_LAYOUT then return end
	flyout:SetAttribute('BUI_LABHandleFlyout', flyout:GetAttribute('HandleFlyout'))
	flyout:SetAttribute('HandleFlyout', FLYOUT_LAYOUT)
end

function ActionBars.RefreshFlyoutButtons()
	PrepareFlyoutFrame()
	for _, button in ipairs(LibActionButton.FlyoutButtons) do SkinFlyoutButton(button) end
end

local function ResyncAllButtons()
	ActionBars.ForEachButton(function(button)
		if button.UpdateAction then button:UpdateAction(true) end
	end)
end

local QueueOverlayFit = BUI.Dispatcher.New(function() ActionBars.ForEachButton(FitButtonOverlays) end)
local QueueEmptyButtons = BUI.Dispatcher.New(function() ActionBars.ForEachButton(ActionBars.SyncEmptyButtonAlpha) end)
local QueueHotkeyText = BUI.Dispatcher.New(function() ActionBars.ForEachButton(ActionBars.ApplyHotkeyText) end)
local QueueResync = BUI.Dispatcher.New(function() ActionBars.RunSecure('Resync', ResyncAllButtons) end)

EventRegistry:RegisterCallback('AssistedCombatManager.OnSetActionSpell', QueueOverlayFit, ActionBars)
EventRegistry:RegisterCallback('AssistedCombatManager.OnAssistedHighlightSpellChange', QueueOverlayFit, ActionBars)
EventRegistry:RegisterCallback('AssistedCombatManager.OnSetUseAssistedHighlight', QueueOverlayFit, ActionBars)

BUI.Events:Register('ACTIONBAR_SHOWGRID', 'ActionBars.GridSync', QueueEmptyButtons)
BUI.Events:Register('ACTIONBAR_HIDEGRID', 'ActionBars.GridSync', QueueEmptyButtons)
BUI.Events:Register('UPDATE_BINDINGS', 'ActionBars.HotkeyText', QueueHotkeyText)

-- icons can go stale after a wipe
for _, event in ipairs({ 'ENCOUNTER_END', 'PLAYER_ALIVE', 'PLAYER_UNGHOST' }) do
	BUI.Events:Register(event, 'ActionBars.Resync', QueueResync)
end

LibActionButton.RegisterCallback(ActionBars, 'OnFlyoutButtonCreated', function(_, button)
	if BUI.IsModuleEnabled('actionBars') then SkinFlyoutButton(button) end
end)

LibActionButton.RegisterCallback(ActionBars, 'OnButtonUpdate', function(_, button)
	-- still being built, or not one of ours
	if not button._formattedHotkey then return end

	if button.HotKey:GetText() ~= button._formattedHotkey then button.HotKey:SetText(button._formattedHotkey) end
	ActionBars.SyncButtonBorder(button)
	FitButtonOverlays(button)
	ActionBars.SyncEmptyButtonAlpha(button)
	ActionBars.SyncItemRank(button)
end)
