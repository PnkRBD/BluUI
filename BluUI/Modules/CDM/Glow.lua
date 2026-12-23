local _, BUI = ...

local CDM = BUI.CDM
local Pixel = BUI.Pixel
local Events = BUI.Events
local FrameData = CDM.FrameData
local GetFrameData = CDM.GetFrameData
local GlowManager = BUI.GlowManager

local GLOW_KEY = 'BUI_CDMProc'
local WAIT_KEY = 'CDM.Glow.Wait'
local NO_TUNING = {}

CDM.GLOW_LAYER = 15

CDM.GLOW_TYPES = {
	{ id = 'pixel', name = 'Pixel' },
	{ id = 'autocast', name = 'Autocast' },
	{ id = 'button', name = 'Button' },
	{ id = 'proc', name = 'Proc' },
}

local procColors = {}
local preview

local function GlowSettings()
	return BUI.GetDB().cdm.glow
end

function CDM.HideBlizzardGlow(icon)
	local alert = icon.SpellActivationAlert
	if not alert or not GlowSettings().enabled then return end
	alert:Hide()
	alert.ProcLoopFlipbook:Hide()
	alert.ProcStartFlipbook:Hide()
end

local function ShowBlizzardGlow(icon)
	local alert = icon.SpellActivationAlert
	if not alert then return end
	alert:Show()
	alert:SetAlpha(1)
	alert.ProcLoopFlipbook:Show()
	alert.ProcStartFlipbook:Show()
end

-- a glow colour that changes on its own, getColor hands over the current one
function CDM.RegisterProcGlowColor(spellID, getColor)
	procColors[spellID] = getColor
end

local function HasSpellName(spellID, name)
	return spellID ~= nil and C_Spell.GetSpellName(spellID) == name
end

local function RegisteredColor(icon)
	local spellID = CDM.GetStableSpellID(icon)
	local baseID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
	for registeredID, GetColor in pairs(procColors) do
		local name = C_Spell.GetSpellName(registeredID)
		if spellID == registeredID or CDM.IconMatchesSpell(icon, registeredID)
			or (name and (HasSpellName(spellID, name) or HasSpellName(baseID, name) or HasSpellName(overrideID, name))) then
			return GetColor()
		end
	end
end

local function SpellTuning(icon)
	local entries, spellID = GlowSettings().perSpell, CDM.GetStableSpellID(icon)
	return entries and spellID and entries[spellID] or NO_TUNING
end

local function SameColor(first, second)
	return first == second or first[1] == second[1] and first[2] == second[2] and first[3] == second[3] and (first[4] or 1) == (second[4] or 1)
end

local function PixelLength(icon, lines)
	local settings = CDM.GetSettings(FrameData[icon].viewerKey)
	return settings and GlowManager.PixelLength(Pixel.Scale(settings.iconWidth), Pixel.Scale(settings.iconHeight), lines)
end

local function StartGlow(icon, style, color, tuning)
	local settings = GlowSettings()
	local lines = tuning.lines or settings.lines
	local length = style == 'pixel' and PixelLength(icon, lines) or nil
	GlowManager.Start(icon, style, color, tuning.speed or settings.speed, lines, tuning.thickness or settings.thickness, GLOW_KEY, CDM.GLOW_LAYER, length)
end

-- without iconGlow it uses what's saved for the spell
function CDM.StartProcGlow(icon, iconGlow)
	local settings = GlowSettings()
	if not (iconGlow or settings).enabled or CDM.HighlightsSuppressed() then return end
	local width, height = icon:GetSize()
	if width < 1 or height < 1 then return end

	local tuning = iconGlow or SpellTuning(icon)
	local style = GlowManager.STYLES[tuning.style] and tuning.style or settings.type
	local color = tuning.color or not iconGlow and RegisteredColor(icon) or settings.color

	local frameData = GetFrameData(icon)
	if frameData.glowActive then
		if frameData.glowType == style and SameColor(frameData.glowColor, color) then return end
		GlowManager.Stop(icon, frameData.glowType, GLOW_KEY)
	end

	CDM.HideBlizzardGlow(icon)
	StartGlow(icon, style, color, tuning)
	frameData.glowActive = true
	frameData.glowType = style
	frameData.glowColor = color
	frameData.procGlow = nil
end

function CDM.StopProcGlow(icon)
	local frameData = FrameData[icon]
	if not frameData or not frameData.glowActive then return end
	GlowManager.Stop(icon, frameData.glowType, GLOW_KEY)
	frameData.glowActive = nil
	frameData.glowType = nil
	frameData.glowColor = nil
	frameData.procGlow = nil
end

local isWaiting = false

local TryAgain = BUI.Dispatcher.New(function()
	if not isWaiting or CDM.HighlightsSuppressed() then return end
	isWaiting = false
	Events:UnregisterAll(WAIT_KEY)
	CDM.ForAllIcons(function(icon) CDM.ResumeProcGlow(icon, FrameData[icon]) end)
end)

-- nothing glows while you cast outside a fight, so it has to start after
local function WaitForCast()
	if isWaiting then return end
	isWaiting = true
	Events:RegisterUnit('UNIT_SPELLCAST_STOP', 'player', WAIT_KEY, TryAgain)
	Events:RegisterUnit('UNIT_SPELLCAST_CHANNEL_STOP', 'player', WAIT_KEY, TryAgain)
	for _, event in ipairs({ 'PLAYER_REGEN_DISABLED', 'PLAYER_ALIVE', 'PLAYER_UNGHOST' }) do Events:Register(event, WAIT_KEY, TryAgain) end
end

local function StartBlizzardProc(icon, frameData)
	CDM.HideBlizzardGlow(icon)
	if frameData.hidden or frameData.parked then return end
	if CDM.HighlightsSuppressed() then return WaitForCast() end
	CDM.StartProcGlow(icon)
	frameData.procGlow = frameData.glowActive
end

function CDM.ResumeProcGlow(icon, frameData)
	if not frameData.procPending or frameData.glowActive or not GlowSettings().enabled then return end
	if not frameData.hidden and not frameData.parked then StartBlizzardProc(icon, frameData) end
end

local function RestartGlow(icon)
	local frameData = FrameData[icon]
	-- that one belongs to an alert
	if frameData.glowActive and not frameData.procGlow then return end
	if not frameData.procPending then return end
	CDM.StopProcGlow(icon)
	if GlowSettings().enabled then
		StartBlizzardProc(icon, frameData)
	else
		ShowBlizzardGlow(icon)
	end
end

function CDM.RefreshActiveGlows()
	CDM.ForAllIcons(RestartGlow)
	CDM.RefreshGlowPreview()
end

-- action buttons come through here too, ours sit right in a viewer
local function IsViewerIcon(frame)
	local parent = frame:GetParent()
	local viewerKey = parent and CDM.ViewerNameToKey[parent:GetName() or '']
	return viewerKey and CDM.IsViewerEnabled(viewerKey)
end

function CDM.SetupGlowHooks()
	local ended = {}
	local StopEnded = BUI.Dispatcher.New(function()
		for icon in pairs(ended) do CDM.StopProcGlow(icon) end
		wipe(ended)
	end)

	hooksecurefunc(ActionButtonSpellAlertManager, 'ShowAlert', function(_, frame)
		if not IsViewerIcon(frame) then return end
		local frameData = GetFrameData(frame)
		frameData.procPending = true
		if not GlowSettings().enabled then return end
		ended[frame] = nil
		if not frameData.glowActive then StartBlizzardProc(frame, frameData) end
	end)

	hooksecurefunc(ActionButtonSpellAlertManager, 'HideAlert', function(_, frame)
		if not IsViewerIcon(frame) then return end
		local frameData = GetFrameData(frame)
		frameData.procPending = nil
		if not frameData.procGlow then return end
		ended[frame] = true
		StopEnded()
	end)
end

local function CreatePreviewIcon(parent)
	local icon = CreateFrame('Frame', nil, parent)
	icon:SetSize(Pixel.Scale(50), Pixel.Scale(50))
	icon:SetPoint('CENTER')

	local background = icon:CreateTexture(nil, 'BACKGROUND')
	background:SetAllPoints()
	background:SetColorTexture(0.1, 0.1, 0.1, 1)

	icon.Icon = icon:CreateTexture(nil, 'ARTWORK')
	icon.Icon:SetAllPoints()
	icon.Icon:SetTexture('Interface\\Icons\\Spell_Fire_Fireball02')
	icon.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Pixel.ApplyBorder(icon, 1, 0, 0, 0, 1)
	return icon
end

local function CreatePreview()
	preview = CreateFrame('Frame', 'BUI_GlowPreview', UIParent)
	CDM.glowPreview = preview
	preview:SetSize(Pixel.Scale(60), Pixel.Scale(60))
	preview:SetPoint('CENTER', 0, Pixel.Scale(100))
	preview:SetFrameStrata('HIGH')
	preview:SetFrameLevel(100)
	preview.icon = CreatePreviewIcon(preview)

	BUI.Dragging.MakeDraggable(preview, {
		showHint = true,
		showUnlockedBg = true,
		hintText = 'Drag to Reposition | Right-Click to Lock',
		onRightClick = CDM.HideGlowPreview,
	})
end

function CDM.ShowGlowPreview()
	if not preview then CreatePreview() end
	preview:Show()
	CDM.RefreshGlowPreview()
end

function CDM.HideGlowPreview()
	if not preview then return end
	CDM.StopProcGlow(preview.icon)
	preview:Hide()
	BUI.NotifyModuleChange('cdmGlowPreview')
end

function CDM.RefreshGlowPreview()
	if not preview or not preview:IsShown() then return end
	CDM.StopProcGlow(preview.icon)
	CDM.StartProcGlow(preview.icon)
end
