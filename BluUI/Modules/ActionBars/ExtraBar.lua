local _, BUI = ...

local ActionBars = BUI.ActionBars
local Pixel = BUI.Pixel

local EVENT_KEY = 'ActionBars.ExtraBar'
local EMPTY_SIZE = 52

local extraBar
local QueueMeasure

local function ArtTextures()
	return { ExtraActionButton1.style, ZoneAbilityFrame.Style }
end

local function ZoneButtons()
	return { ZoneAbilityFrame.SpellButtonContainer:GetChildren() }
end

-- the real buttons sit one level deeper than on the other Blizzard bars
local function MouseFrames()
	local frames = ZoneButtons()
	table.insert(frames, ExtraActionButton1)
	tAppendAll(frames, { ExtraAbilityContainer:GetChildren() })
	return frames
end

local function StyleText(button, text, name)
	local settings = ActionBars.GetSettings()
	local color, anchor = settings[name .. 'Color'], settings[name .. 'Anchor']
	Pixel.ApplyFont(text, settings[name .. 'FontSize'], BUI.GetAddonFont(), 'OUTLINE')
	text:SetTextColor(color[1], color[2], color[3], color[4])
	text:SetSize(0, 0)
	text:ClearAllPoints()
	text:SetPoint(anchor, button, anchor, settings[name .. 'OffsetX'], settings[name .. 'OffsetY'])
	text:SetJustifyH(ActionBars.JustifyForAnchor(anchor))
end

local function StyleHotkey(button)
	StyleText(button, button.HotKey, 'hotkey')
	local key = BUI.Keybinds.Format(GetBindingKey(button.commandName)) or ''
	button.HotKey:SetText(key)
	button.HotKey:SetShown(key ~= '' and extraBar:Settings().showHotkey)
end

local function FillButton(button, regions)
	for _, region in ipairs(regions) do
		region:ClearAllPoints()
		region:SetAllPoints(button)
	end
end

-- Blizzard's art already has a frame drawn in it
local function ShowBorder(button)
	if extraBar:Settings().blizzardArt then Pixel.HideBorder(button) else Pixel.ShowBorder(button) end
end

local function StyleExtraButton(button)
	button._buiBar = 'extra'
	ActionBars.SkinButtonArt(button)
	FillButton(button, { button.lossOfControlCooldown, button.chargeCooldown, button.QuickKeybindHighlightTexture })
	StyleText(button, button.Count, 'count')
	StyleHotkey(button)
	ShowBorder(button)
end

local function StyleZoneButton(button)
	button._buiBar = 'extra'
	button._buiExtraStyled = true
	button.NormalTexture:SetAlpha(0)
	button.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	ActionBars.FlattenStateTexture(button:GetHighlightTexture(), 1, 1, 1, 0.15)
	FillButton(button, { button.Cooldown, button.ChargeCooldown })
	ActionBars.StyleCooldown(button.Cooldown)
	StyleText(button, button.Count, 'count')
	ActionBars.ApplyBorder(button)
	ShowBorder(button)
end

local function ApplyArt()
	local artAlpha = extraBar:Settings().blizzardArt and 1 or 0
	for _, texture in ipairs(ArtTextures()) do texture:SetAlpha(artAlpha) end
	StyleExtraButton(ExtraActionButton1)
	for _, button in ipairs(ZoneButtons()) do StyleZoneButton(button) end
end

local function RefreshArt()
	if extraBar:Active() then ApplyArt() end
end

local function OnHotkeysUpdated(button)
	if extraBar:Active() then StyleHotkey(button) end
end

-- Blizzard makes zone buttons as it needs them, a new one still takes clicks
local function ReapplyMouse()
	extraBar.bar.mouse = nil
	ActionBars.ApplyBarMouse(extraBar.bar)
end

local function OnZoneAbilitiesUpdated()
	if not extraBar:Active() then return end

	for button in ZoneAbilityFrame.SpellButtonContainer:EnumerateActive() do
		if not button._buiExtraStyled then
			StyleZoneButton(button)
			ActionBars.HookFadeFrames(extraBar.bar, { button })
			ActionBars.RunSecure('ExtraBar.Mouse', ReapplyMouse)
		end
	end
end

local function Measure()
	if not extraBar:Owned() or not extraBar:Enabled() then return end
	if InCombatLockdown() then return ActionBars.RunSecure('ExtraBar.Measure', QueueMeasure) end

	local width, height = 0, 0
	if ExtraAbilityContainer:IsShown() then width, height = ExtraAbilityContainer:GetSize() end
	extraBar:Apply(function()
		extraBar.bar.header:SetSize(math.max(EMPTY_SIZE, width), math.max(EMPTY_SIZE, height))
	end)
end

-- Blizzard's frame manager would keep stacking it with the bottom bars
local function LeaveFrameManager()
	local header = extraBar.bar.header
	local centerX, centerY = header:GetCenter()
	local screenX, screenY = UIParent:GetCenter()
	if not centerX or not screenX then return end

	local ratio = header:GetEffectiveScale() / UIParent:GetEffectiveScale()
	BUI.LeaveFrameManager(ExtraAbilityContainer, 'CENTER', 'CENTER', centerX * ratio - screenX, centerY * ratio - screenY)
end

local function Retake(self)
	if not self:Enabled() then return end
	if InCombatLockdown() then
		return ActionBars.RunSecure('ExtraBar.Retake', function() Retake(self) end)
	end

	local header = self.bar.header
	self:Apply(function()
		ExtraAbilityContainer:SetParent(header)
		ExtraAbilityContainer:ClearAllPoints()
		ExtraAbilityContainer:SetPoint('CENTER', header)
		Pixel.SetScale(header, self:Settings().scale / 100)
		header:Show()
	end)
	ActionBars.PositionBar(self.bar)
	self:SyncHover()
	ActionBars.HookFadeFrames(self.bar, { ExtraActionButton1, unpack(ZoneButtons()) })
	ApplyArt()
	LeaveFrameManager()
	QueueMeasure()
end

local function Release(self)
	self:Apply(function()
		ExtraAbilityContainer:SetParent(UIParent)
		ExtraAbilityContainer:ClearAllPoints()
		ExtraAbilityContainer:SetPoint('BOTTOM', 0, 150)
	end)
	for _, texture in ipairs(ArtTextures()) do texture:SetAlpha(1) end
end

local function OnBlizzardAnchor()
	if extraBar:Active() then Retake(extraBar) end
end

local function OnBlizzardLayout()
	if extraBar:Active() then QueueMeasure() end
end

local function OnFrameAdded()
	RefreshArt()
	OnBlizzardLayout()
end

local function InstallHooks()
	ExtraAbilityContainer:SetScript('OnShow', nil)
	ExtraAbilityContainer:HookScript('OnHide', OnBlizzardLayout)
	hooksecurefunc(ExtraAbilityContainer, 'ApplySystemAnchor', OnBlizzardAnchor)
	hooksecurefunc(ExtraAbilityContainer, 'Layout', OnBlizzardLayout)
	hooksecurefunc(ExtraAbilityContainer, 'AddFrame', OnFrameAdded)
	hooksecurefunc(ExtraAbilityContainer, 'RemoveFrame', OnBlizzardLayout)
	hooksecurefunc(ExtraActionButton1, 'UpdateHotkeys', OnHotkeysUpdated)
	hooksecurefunc(ZoneAbilityFrame, 'UpdateDisplayedZoneAbilities', OnZoneAbilitiesUpdated)
	BUI.Events:Register('UPDATE_EXTRA_ACTIONBAR', EVENT_KEY, RefreshArt)
	BUI.Events:Register('ZONE_CHANGED_NEW_AREA', EVENT_KEY, RefreshArt)
end

extraBar = ActionBars.NewBlizzardBar({
	key = 'extra',
	frameName = 'BUI_ExtraBar',
	Frame = function() return ExtraAbilityContainer end,
	MouseFrames = MouseFrames,
	Retake = Retake,
	Release = Release,
	InstallHooks = InstallHooks,
})
QueueMeasure = BUI.Dispatcher.New(Measure)

function ActionBars.RefreshExtraBar()
	-- the extra button is protected, unlike the bags and the menu
	ActionBars.RunSecure('ExtraBar.Refresh', function() extraBar:Refresh() end)
end
