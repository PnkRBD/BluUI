local _, BUI = ...

local CDM = BUI.CDM
local Pixel = BUI.Pixel

local ipairs, pairs = ipairs, pairs
local CreateFrame = CreateFrame
local UIParent = UIParent

local FrameData = CDM.FrameData
local GetFrameData = CDM.GetFrameData
local GLOW_LAYER = 15
CDM.GLOW_LAYER = GLOW_LAYER
local GLOW_KEY = 'BUI_CDMProc'

local SAA_CHILDREN = { 'ProcLoopFlipbook', 'ProcStartFlipbook' }
local SAA_CHILDREN_COUNT = #SAA_CHILDREN

CDM.GLOW_TYPES = {
	{ id = 'pixel',    name = 'Pixel'    },
	{ id = 'autocast', name = 'Autocast' },
	{ id = 'button',   name = 'Button'   },
	{ id = 'proc',     name = 'Proc'     },
}

local TypeLookup = {}
for _, entry in ipairs(CDM.GLOW_TYPES) do
	TypeLookup[entry.id] = entry
end

local function ReadGlowDB()
	return BUI.GetDB().cdm.glow
end

function CDM.HideBlizzardGlow(icon)
	if not ReadGlowDB().enabled then return end

	local spellAlert = icon.SpellActivationAlert
	if spellAlert then
		spellAlert:Hide()
		for childIndex = 1, SAA_CHILDREN_COUNT do
			spellAlert[SAA_CHILDREN[childIndex]]:Hide()
		end
	end
end

function CDM.ShowBlizzardGlow(icon)
	local spellAlert = icon.SpellActivationAlert
	if spellAlert then
		spellAlert:Show()
		spellAlert:SetAlpha(1)
		for childIndex = 1, SAA_CHILDREN_COUNT do
			spellAlert[SAA_CHILDREN[childIndex]]:Show()
		end
	end
end

local GlowManager = BUI.GlowManager

local function PixelLength(icon, lineCount)
	local frameData = FrameData[icon]
	local settings = frameData and frameData.viewerKey and BUI.GetDB().cdm[frameData.viewerKey]
	if not settings then return nil end
	return GlowManager.PixelLength(Pixel.Scale(settings.iconWidth), Pixel.Scale(settings.iconHeight), lineCount)
end

local function DispatchStart(icon, config)
	local glowType = config.type
	local length = glowType == 'pixel' and PixelLength(icon, config.lines) or nil
	GlowManager.Start(icon, glowType, config.color, config.speed, config.lines, config.thickness, GLOW_KEY, GLOW_LAYER, length)
end

local function DispatchStop(icon, glowType)
	GlowManager.Stop(icon, glowType, GLOW_KEY)
end

local function ColorsMatch(colorA, colorB)
	if colorA == colorB then return true end
	if not colorA or not colorB then return false end
	return colorA[1] == colorB[1] and colorA[2] == colorB[2] and colorA[3] == colorB[3] and (colorA[4] or 1) == (colorB[4] or 1)
end

local mergedGlowConfig = {}
local procColors = {}

function CDM.RegisterProcGlowColor(spellID, getColor)
	procColors[spellID] = getColor
end

local function SameSpellName(spellID, name)
	return spellID ~= nil and C_Spell.GetSpellName(spellID) == name
end

local function RegisteredProcColor(icon, spellID)
	local baseID, overrideID = CDM.CooldownSpellIDs(icon.cooldownInfo)
	for registeredID, getColor in pairs(procColors) do
		local name = C_Spell.GetSpellName(registeredID)
		if spellID == registeredID or CDM.IconMatchesSpell(icon, registeredID)
			or (name and (SameSpellName(spellID, name) or SameSpellName(baseID, name) or SameSpellName(overrideID, name))) then
			return getColor()
		end
	end
end

function CDM.StartProcGlow(icon, perIconGlow)
	if not icon.Icon then return end
	if CDM.HighlightsSuppressed() then return end
	local width, height = icon:GetSize()
	if width < 1 or height < 1 then return end

	local frameData = GetFrameData(icon)
	local globalConfig = ReadGlowDB()

	if perIconGlow then
		if not perIconGlow.enabled then return end
	elseif not globalConfig.enabled then
		return
	end

	local spellColor, spellStyle, spellEntry
	if not perIconGlow then
		local spellID = CDM.GetStableSpellID(icon)
		local perSpell = globalConfig.perSpell
		spellEntry = perSpell and spellID and perSpell[spellID] or nil
		if spellEntry then
			spellColor = spellEntry.color
			spellStyle = spellEntry.style
		end
		if not spellColor and next(procColors) then spellColor = RegisteredProcColor(icon, spellID) end
	end

	local tuning = spellEntry or perIconGlow
	local hasTuning = tuning and (tuning.speed or tuning.lines or tuning.thickness) or nil

	local overrideStyle = (perIconGlow and perIconGlow.style) or spellStyle
	local effectiveType = (overrideStyle and TypeLookup[overrideStyle] and overrideStyle)
		or globalConfig.type
	local effectiveColor = (perIconGlow and perIconGlow.color) or spellColor or globalConfig.color

	if frameData.glowActive
		and frameData.glowType == effectiveType
		and ColorsMatch(frameData.glowColor, effectiveColor) then
		return
	end

	if frameData.glowActive then
		DispatchStop(icon, frameData.glowType)
	end
	frameData.procGlow = nil

	CDM.HideBlizzardGlow(icon)

	if overrideStyle or spellColor or hasTuning or (perIconGlow and perIconGlow.color) then
		wipe(mergedGlowConfig)
		for key, value in pairs(globalConfig) do mergedGlowConfig[key] = value end
		mergedGlowConfig.perSpell = nil
		if hasTuning then
			if tuning.speed then mergedGlowConfig.speed = tuning.speed end
			if tuning.lines then mergedGlowConfig.lines = tuning.lines end
			if tuning.thickness then mergedGlowConfig.thickness = tuning.thickness end
		end
		if spellColor then mergedGlowConfig.color = spellColor end
		if perIconGlow and perIconGlow.color then mergedGlowConfig.color = perIconGlow.color end
		if overrideStyle and TypeLookup[overrideStyle] then mergedGlowConfig.type = overrideStyle end
		DispatchStart(icon, mergedGlowConfig)
	else
		DispatchStart(icon, globalConfig)
	end

	frameData.glowActive = true
	frameData.glowType   = effectiveType
	frameData.glowColor  = effectiveColor
end

function CDM.StopProcGlow(icon)
	local frameData = FrameData[icon]
	if not frameData or not frameData.glowActive then return end

	DispatchStop(icon, frameData.glowType)

	frameData.glowActive = nil
	frameData.glowType   = nil
	frameData.glowColor  = nil
	frameData.procGlow   = nil
end

local function StartBlizzardProc(icon, frameData)
	CDM.HideBlizzardGlow(icon)
	if frameData.hidden or frameData.parked then return end
	CDM.StartProcGlow(icon)
	frameData.procGlow = frameData.glowActive
end

function CDM.ResumeProcGlow(icon, frameData)
	if not frameData.procPending or frameData.glowActive or frameData.hidden or frameData.parked then return end
	if not ReadGlowDB().enabled then return end
	StartBlizzardProc(icon, frameData)
end

do
	local glowsEnabled = false

	local function ReapplyIcon(icon)
		local frameData = FrameData[icon]
		if not frameData or not frameData.glowActive then return end

		local wasProcGlow = frameData.procGlow
		CDM.StopProcGlow(icon)

		if glowsEnabled then
			CDM.HideBlizzardGlow(icon)
			CDM.StartProcGlow(icon)
			frameData.procGlow = wasProcGlow and frameData.glowActive
		else
			CDM.ShowBlizzardGlow(icon)
		end
	end

	function CDM.RefreshActiveGlows()
		glowsEnabled = ReadGlowDB().enabled
		CDM.ForAllIcons(ReapplyIcon)
		CDM.RefreshGlowPreview()
	end
end

local function FindViewerIcon(frame)
	local current = frame
	for _ = 1, 8 do
		local parent = current:GetParent()
		if not parent then return nil end
		local name = parent:GetName()
		local key = name and CDM.ViewerNameToKey[name]
		if key then return current, key end
		current = parent
	end
end

local function ResolveViewerIcon(frame)
	if not frame then return nil end
	local host = frame:GetParent()
	local frameData = GetFrameData(frame)
	if frameData.cdmGlowResolvedHost ~= host then
		frameData.cdmGlowResolvedHost = host
		frameData.cdmGlowResolvedIcon, frameData.cdmGlowResolvedKey = FindViewerIcon(frame)
	end
	local key = frameData.cdmGlowResolvedKey
	if key and CDM.IsViewerEnabled(key) then return frameData.cdmGlowResolvedIcon end
end

function CDM.SetupGlowHooks()
	local pendingHide = {}
	local DrainHides = BUI.Dispatcher.New(function()
		for icon in pairs(pendingHide) do
			pendingHide[icon] = nil
			CDM.StopProcGlow(icon)
		end
	end)

	BUI.Hook('Glow.ShowAlert', ActionButtonSpellAlertManager, 'ShowAlert', function(_, frame)
		local icon = ResolveViewerIcon(frame)
		if not icon then return end
		local frameData = GetFrameData(icon)
		frameData.procPending = true
		if not ReadGlowDB().enabled then return end

		pendingHide[icon] = nil

		if frameData.glowActive then return end

		StartBlizzardProc(icon, frameData)
	end)

	BUI.Hook('Glow.HideAlert', ActionButtonSpellAlertManager, 'HideAlert', function(_, frame)
		local icon = ResolveViewerIcon(frame)
		if not icon then return end
		local frameData = FrameData[icon]
		if not frameData then return end
		frameData.procPending = nil
		if not frameData.glowActive then return end
		pendingHide[icon] = true
		DrainHides()
	end)
end

do
	local preview

	local function EnsurePreview()
		if preview then return preview end

		local frame = CreateFrame('Frame', 'BUI_GlowPreview', UIParent)
		frame:SetSize(Pixel.Scale(60), Pixel.Scale(60))
		frame:SetPoint('CENTER', 0, Pixel.Scale(100))
		frame:SetFrameStrata('HIGH')
		frame:SetFrameLevel(100)

		local icon = CreateFrame('Frame', nil, frame)
		icon:SetSize(Pixel.Scale(50), Pixel.Scale(50))
		icon:SetPoint('CENTER')

		local background = icon:CreateTexture(nil, 'BACKGROUND')
		background:SetAllPoints()
		BUI.Tools.SetColorTex(background, 0.1, 0.1, 0.1, 1)

		local texture = icon:CreateTexture(nil, 'ARTWORK')
		texture:SetAllPoints()
		texture:SetTexture('Interface\\Icons\\Spell_Fire_Fireball02')
		texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		icon.Icon = texture

		Pixel.ApplyBorder(icon, 1, 0, 0, 0, 1)

		frame.previewIcon = icon

		BUI.Dragging.MakeDraggable(frame, {
			showHint      = true,
			showUnlockedBg = true,
			hintAnchor    = 'TOP',
			hintText      = 'Drag to Reposition | Right-Click to Lock',
			isLocked      = function() return false end,
			onRightClick  = function()
				CDM.HideGlowPreview()
			end,
			usePointPosition = true,
		})

		preview = frame
		CDM.glowPreview = frame
		return frame
	end

	function CDM.ShowGlowPreview()
		local previewFrame = EnsurePreview()
		previewFrame:Show()
		if previewFrame.dragUnlockBg then previewFrame.dragUnlockBg:Show() end
		if previewFrame.dragHint     then previewFrame.dragHint:Show()     end
		CDM.RefreshGlowPreview()
	end

	function CDM.HideGlowPreview()
		if not preview then return end
		if preview.previewIcon then
			CDM.StopProcGlow(preview.previewIcon)
		end
		preview:Hide()
		BUI.NotifyModuleChange('cdmGlowPreview')
	end

	function CDM.RefreshGlowPreview()
		if not preview or not preview:IsShown() then return end

		local icon = preview.previewIcon
		CDM.StopProcGlow(icon)

		if ReadGlowDB().enabled then
			CDM.StartProcGlow(icon)
		end
	end
end
