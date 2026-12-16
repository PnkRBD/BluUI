local _, BUI = ...

local Minimap = {}
BUI.Minimap = Minimap

local Pixel = BUI.Pixel
local Events = BUI.Events
local WoWMinimap = _G.Minimap
local SQUARE_MASK = BUI.C.FALLBACK_TEXTURE
local DEFAULT_GOLD = { 1, 0.82, 0 }

local zoneColors = {
	sanctuary = { 0.41, 0.80, 0.94 },
	friendly  = { 0.10, 1.00, 0.10 },
	hostile   = { 1.00, 0.10, 0.10 },
	contested = { 1.00, 0.70, 0.00 },
}

local difficultyPrefix = {
	[1] = 'N', [2] = 'H', [3] = 'N', [4] = 'N',
	[5] = 'H', [6] = 'H', [7] = 'LFR', [8] = 'M+',
	[9] = 'N', [14] = 'N', [15] = 'H', [16] = 'M',
	[17] = 'LFR', [23] = 'M', [24] = 'TW', [33] = 'TW',
	[151] = 'TW', [152] = 'N', [205] = 'N', [208] = 'D',
}

local prefixColors = {
	N      = { 0.12, 1.00, 0.00 },
	H      = { 0.78, 0.13, 1.00 },
	LFR    = { 0.12, 1.00, 0.00 },
	M      = { 1.00, 0.50, 0.00 },
	['M+'] = { 1.00, 0.50, 0.00 },
	TW     = { 0.00, 0.80, 0.80 },
}

local zoneEvents = { 'ZONE_CHANGED', 'ZONE_CHANGED_INDOORS', 'ZONE_CHANGED_NEW_AREA' }
local difficultyEvents = {
	'PLAYER_ENTERING_WORLD', 'UPDATE_INSTANCE_INFO', 'ZONE_CHANGED_NEW_AREA',
	'PLAYER_DIFFICULTY_CHANGED', 'INSTANCE_GROUP_SIZE_CHANGED',
	'CHALLENGE_MODE_START', 'CHALLENGE_MODE_COMPLETED',
}

local FOLIO_BASE = 32
local FALLBACK_ICON = 24
local PREVIEW_DIFFICULTY = 'M+10'
local TEXT_INSET, TEXT_BOX_HEIGHT = 5, 16

local hiddenParent = CreateFrame('Frame', nil, nil, 'ResizeLayoutFrame')
hiddenParent:Hide()

local backdropFrame, clockFrame, zoneFrame, difficultyFrame, unlockOverlay
local clockTicker, alignmentTimer
local clockUse24h, clockUseServerTime = false, false

local function GetConfig()
	return BUI.GetDB().interface
end

local function GetTextFont(key)
	return BUI.GetFontByName(GetConfig()[key])
end

local function IsEnabled()
	return BUI.IsModuleEnabled('minimap')
end

local function RegisterEvents(key, events, handler)
	for eventIndex = 1, #events do
		Events:Register(events[eventIndex], key, handler)
	end
end

local function PositionText(frame, fontString, squareCorner, squareX, squareY, offsetX, offsetY)
	frame:ClearAllPoints()
	fontString:ClearAllPoints()
	local side = squareCorner:find('LEFT') and 'LEFT' or 'RIGHT'
	frame:SetPoint(squareCorner, WoWMinimap, squareCorner, Pixel.Scale(squareX + offsetX), Pixel.Scale(squareY + offsetY))
	fontString:SetPoint(side)
	fontString:SetJustifyH(side)
end

local function Park(element, keepParent)
	element:Hide()
	element:SetAlpha(0)
	if not keepParent then element:SetParent(hiddenParent) end
end

local function SuppressBlizzardChrome()
	local cluster = _G.MinimapCluster
	Park(_G.MinimapBackdrop)
	Park(_G.MinimapZoneText)
	Park(_G.GameTimeFrame)
	Park(_G.TimeManagerClockButton)
	Park(_G.AddonCompartmentFrame)
	Park(cluster.ZoneTextButton)
	Park(cluster.Tracking)
	Park(WoWMinimap.ZoomHitArea)
	cluster:EnableMouse(false)

	for _, zoom in ipairs({ WoWMinimap.ZoomIn, WoWMinimap.ZoomOut }) do
		Park(zoom, true)
		zoom:EnableMouse(false)
	end

	cluster.IndicatorFrame.MailFrame:SetParent(hiddenParent)
	cluster.IndicatorFrame.CraftingOrderFrame:SetParent(hiddenParent)
	Park(cluster.InstanceDifficulty)

	local keep = { [WoWMinimap] = true, [_G.ExpansionLandingPageMinimapButton] = true }
	for _, parent in ipairs({ cluster, cluster.MinimapContainer }) do
		for _, child in pairs({ parent:GetChildren() }) do
			if not keep[child] then Park(child, true) end
		end
	end
end

local function CreateBackdrop()
	if backdropFrame then return end

	backdropFrame = CreateFrame('Frame', 'BUI_MinimapBackdrop', UIParent)
	backdropFrame:SetFrameStrata('BACKGROUND')
	backdropFrame:SetFrameLevel(0)

	local texture = backdropFrame:CreateTexture(nil, 'BACKGROUND')
	texture:SetAllPoints()
	texture:SetColorTexture(0, 0, 0, 1)
end

local backdropAnnounced

local function UpdateBackdrop()
	if not backdropFrame then return end

	local borderWidth = GetConfig().minimapBorderWidth
	if borderWidth <= 0 then
		backdropFrame:Hide()
	else
		local padding = Pixel.Scale(borderWidth)
		backdropFrame:ClearAllPoints()
		backdropFrame:SetPoint('TOPLEFT',     WoWMinimap, 'TOPLEFT',     -padding,  padding)
		backdropFrame:SetPoint('BOTTOMRIGHT', WoWMinimap, 'BOTTOMRIGHT',  padding, -padding)
		backdropFrame:Show()
	end

	local shown = backdropFrame:IsShown()
	if shown ~= backdropAnnounced then
		backdropAnnounced = shown
		BUI.Datatext.AnchorMinimapBar()
	end
end

local function ApplyShape()
	WoWMinimap:SetMaskTexture(SQUARE_MASK)
	_G.MinimapCompassTexture:Hide()
	WoWMinimap:SetArchBlobRingScalar(0)
	WoWMinimap:SetArchBlobRingAlpha(0)
	WoWMinimap:SetQuestBlobRingScalar(0)
	WoWMinimap:SetQuestBlobRingAlpha(0)

	_G.GetMinimapShape = function() return 'SQUARE' end

	local hybrid = _G.HybridMinimap
	if hybrid and hybrid.MapCanvas and hybrid.CircleMask then
		hybrid.MapCanvas:SetUseMaskTexture(false)
		hybrid.CircleMask:SetTexture(SQUARE_MASK)
		hybrid.MapCanvas:SetUseMaskTexture(true)
	end

	local LDBIcon = LibStub('LibDBIcon-1.0')
	for _, name in ipairs(LDBIcon:GetButtonList()) do LDBIcon:Refresh(name) end
end

local function ReparentMinimap()
	WoWMinimap:SetFrameStrata('LOW')
	WoWMinimap:SetFrameLevel(2)
	WoWMinimap:SetFixedFrameStrata(true)
	WoWMinimap:SetFixedFrameLevel(true)
	WoWMinimap:SetParent(UIParent)
end

local function FormatTime(hour, minute)
	if clockUse24h then
		return string.format('%02d:%02d', hour, minute)
	end
	local suffix = hour >= 12 and 'pm' or 'am'
	hour = hour % 12
	if hour == 0 then hour = 12 end
	return string.format('%d:%02d%s', hour, minute, suffix)
end

local function UpdateClock()
	if not clockFrame or not clockFrame:IsShown() then return end
	local hour, minute
	if clockUseServerTime then
		hour, minute = GetGameTime()
	else
		hour, minute = tonumber(date('%H')), tonumber(date('%M'))
	end
	local text = FormatTime(hour, minute)
	clockFrame.text:SetText((text:gsub('%d', '8')))
	clockFrame:SetWidth(clockFrame.text:GetStringWidth() + 4)
	clockFrame.text:SetText(text)
end

local function StopClock()
	if clockTicker then
		clockTicker:Cancel()
		clockTicker = nil
	end
	if alignmentTimer then
		alignmentTimer:Cancel()
		alignmentTimer = nil
	end
end

local function BeginMinuteAlignedTicker()
	alignmentTimer = nil
	if not clockFrame or not clockFrame:IsShown() then return end
	UpdateClock()
	clockTicker = C_Timer.NewTicker(60, UpdateClock)
end

local function StartClock()
	StopClock()
	UpdateClock()
	local secondsToNextMinute = 60 - tonumber(date('%S'))
	if secondsToNextMinute <= 0 then secondsToNextMinute = 60 end
	alignmentTimer = C_Timer.NewTimer(secondsToNextMinute, BeginMinuteAlignedTicker)
end

local function CreateClock()
	if clockFrame then return end
	clockFrame = CreateFrame('Frame', 'BUI_MinimapClock', WoWMinimap)
	clockFrame:SetSize(Pixel.Scale(60), Pixel.Scale(TEXT_BOX_HEIGHT))
	clockFrame:SetFrameLevel(WoWMinimap:GetFrameLevel() + 10)
	clockFrame.text = clockFrame:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(clockFrame.text, 12, GetTextFont('minimapClockFont'))
	clockFrame:Hide()
end

function Minimap.RefreshClock()
	if not clockFrame or not clockFrame:IsShown() then return end
	local config = GetConfig()
	Pixel.ApplyFont(clockFrame.text, config.minimapClockSize, GetTextFont('minimapClockFont'))
	local color = config.minimapClockColor
	clockFrame.text:SetTextColor(color.r, color.g, color.b)
	PositionText(clockFrame, clockFrame.text, 'TOPRIGHT', -TEXT_INSET, -TEXT_INSET, config.minimapClockX, config.minimapClockY)
	clockFrame.text:ClearAllPoints()
	clockFrame.text:SetPoint('LEFT', clockFrame, 'LEFT', Pixel.Scale(2), 0)
	clockFrame.text:SetJustifyH('LEFT')
	UpdateClock()
end

function Minimap.ToggleClock(enabled)
	if not IsEnabled() then
		if clockFrame then clockFrame:Hide() end
		StopClock()
		return
	end
	if not enabled and not clockFrame then return end
	if not clockFrame then CreateClock() end
	clockFrame:SetShown(enabled)
	if enabled then
		Minimap.RefreshClock()
		StartClock()
	else
		StopClock()
	end
end

function Minimap.SetClockFormat(use24h)
	clockUse24h = use24h
	if clockFrame then UpdateClock() end
end

function Minimap.SetClockSource(useServer)
	clockUseServerTime = useServer
	if clockFrame then UpdateClock() end
end

local function UpdateZoneText()
	if not zoneFrame or not zoneFrame:IsShown() then return end
	zoneFrame.text:SetText(GetMinimapZoneText())
	local config = GetConfig()
	if config.minimapZoneColorCustom then
		local customColor = config.minimapZoneColor
		zoneFrame.text:SetTextColor(customColor.r, customColor.g, customColor.b)
	else
		local color = zoneColors[C_PvP.GetZonePVPInfo()] or DEFAULT_GOLD
		zoneFrame.text:SetTextColor(color[1], color[2], color[3])
	end
	zoneFrame:SetWidth(zoneFrame.text:GetStringWidth() + 4)
end

local function CreateZoneText()
	if zoneFrame then return end
	zoneFrame = CreateFrame('Frame', 'BUI_MinimapZone', WoWMinimap)
	zoneFrame:SetSize(Pixel.Scale(100), Pixel.Scale(TEXT_BOX_HEIGHT))
	zoneFrame:SetFrameLevel(WoWMinimap:GetFrameLevel() + 10)
	zoneFrame.text = zoneFrame:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(zoneFrame.text, 11, GetTextFont('minimapZoneFont'))
	zoneFrame.text:SetJustifyH('CENTER')
	zoneFrame:Hide()
end

function Minimap.RefreshZoneText()
	if not zoneFrame or not zoneFrame:IsShown() then return end
	local config = GetConfig()
	Pixel.ApplyFont(zoneFrame.text, config.minimapZoneSize, GetTextFont('minimapZoneFont'))
	PositionText(zoneFrame, zoneFrame.text, 'TOPLEFT', TEXT_INSET, -TEXT_INSET, config.minimapZoneX, config.minimapZoneY)
	UpdateZoneText()
end

function Minimap.ToggleZoneText(enabled)
	if not IsEnabled() then
		if zoneFrame then zoneFrame:Hide() end
		return
	end
	if not enabled and not zoneFrame then return end
	if not zoneFrame then CreateZoneText() end
	zoneFrame:SetShown(enabled)
	if enabled then
		Minimap.RefreshZoneText()
		RegisterEvents('MinimapZone', zoneEvents, UpdateZoneText)
	else
		Events:UnregisterAll('MinimapZone')
	end
end

local function GetDifficultyPrefix(difficultyID)
	if difficultyID == 0 then return nil end
	local prefix = difficultyPrefix[difficultyID]
	if prefix then return prefix end
	local _, _, isHeroic, isChallengeMode = GetDifficultyInfo(difficultyID)
	if isChallengeMode then return 'M+' end
	if isHeroic then return 'H' end
	return 'N'
end

local function CreateDifficultyText()
	if difficultyFrame then return end
	difficultyFrame = CreateFrame('Frame', 'BUI_MinimapDifficulty', WoWMinimap)
	difficultyFrame:SetSize(Pixel.Scale(60), Pixel.Scale(TEXT_BOX_HEIGHT))
	difficultyFrame:SetFrameLevel(WoWMinimap:GetFrameLevel() + 10)
	difficultyFrame.text = difficultyFrame:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(difficultyFrame.text, 12, GetTextFont('minimapDifficultyFont'))
	difficultyFrame:Hide()
end

local function LettersActive()
	return not GetConfig().minimapHideDifficulty
end

function Minimap.RefreshDifficulty()
	if not difficultyFrame then return end
	local config = GetConfig()
	Pixel.ApplyFont(difficultyFrame.text, config.minimapDifficultySize, GetTextFont('minimapDifficultyFont'))
	PositionText(difficultyFrame, difficultyFrame.text, 'BOTTOMRIGHT', -TEXT_INSET, TEXT_INSET, config.minimapDifficultyX, config.minimapDifficultyY)
end

local function DifficultyLabel()
	local _, instanceType, difficultyID, _, maxPlayers = GetInstanceInfo()
	if instanceType == 'none' then return nil end
	local prefix = GetDifficultyPrefix(difficultyID)
	if not prefix then return nil end
	if difficultyID == 8 then
		local level = C_ChallengeMode.GetActiveKeystoneInfo()
		return level > 0 and string.format('%s%d', prefix, level) or prefix, prefix
	end
	if maxPlayers > 5 then return string.format('%s%d', prefix, maxPlayers), prefix end
	return prefix, prefix
end

local function UpdateDifficultyText()
	if not difficultyFrame then return end
	local label, prefix = DifficultyLabel()
	if not label then
		difficultyFrame:Hide()
		return
	end

	local color = prefixColors[prefix] or DEFAULT_GOLD
	difficultyFrame.text:SetText(label)
	difficultyFrame.text:SetTextColor(color[1], color[2], color[3])
	difficultyFrame:SetWidth(difficultyFrame.text:GetStringWidth() + 4)
	difficultyFrame:Show()
end

function Minimap.DifficultySample()
	local label, prefix = DifficultyLabel()
	if not label then label, prefix = PREVIEW_DIFFICULTY, 'M+' end
	return label, prefixColors[prefix] or DEFAULT_GOLD
end

local function GetMailFrame()
	return _G.MinimapCluster.IndicatorFrame.MailFrame
end

local function GetCraftingOrderFrame()
	return _G.MinimapCluster.IndicatorFrame.CraftingOrderFrame
end

function Minimap.ToggleTextDifficulty(enabled)
	if not IsEnabled() then
		if difficultyFrame then difficultyFrame:Hide() end
		return
	end
	if not enabled and not difficultyFrame then return end
	if not difficultyFrame then CreateDifficultyText() end
	difficultyFrame:SetShown(enabled)

	if enabled then
		Minimap.RefreshDifficulty()
		RegisterEvents('MinimapDiff', difficultyEvents, UpdateDifficultyText)
		UpdateDifficultyText()
	else
		Events:UnregisterAll('MinimapDiff')
	end
end

local function SizeQueueEye(frame, target)
	local eye = frame.Eye
	local frameWidth = frame:GetWidth()
	local eyeWidth = eye:GetWidth()
	if eyeWidth > frameWidth then frameWidth = eyeWidth end
	if frameWidth <= 1 then return end
	eye:SetScale(target / (frameWidth * frame:GetScale()))
end

local indicators = {
	{
		key = 'queue',
		hide = 'minimapHideQueue',
		Resolve = function() return _G.QueueStatusButton end,
		atlas = 'groupfinder-eye-single',
	},
	{
		key = 'mail',
		hide = 'minimapHideMail',
		Resolve = GetMailFrame,
		icon = 'Interface\\Icons\\INV_Letter_15',
	},
	{
		key = 'crafting',
		hide = 'minimapHideCrafting',
		Resolve = GetCraftingOrderFrame,
		icon = 'Interface\\Icons\\Trade_BlackSmithing',
	},
	{
		key = 'missions',
		hide = 'minimapHideGarrison',
		Resolve = function() return _G.ExpansionLandingPageMinimapButton end,
		icon = 'Interface\\Icons\\INV_Misc_Book_09',
	},
}

local function IndicatorHidden(indicator)
	return GetConfig()[indicator.hide]
end

local function FindIndicator(key)
	for indicatorIndex = 1, #indicators do
		if indicators[indicatorIndex].key == key then return indicators[indicatorIndex] end
	end
end

function Minimap.ApplyIndicatorArt(texture, key)
	local indicator = FindIndicator(key)
	local atlas = indicator.atlas or key == 'missions' and _G.ExpansionLandingPageMinimapButton:GetNormalTexture():GetAtlas()
	if atlas then
		texture:SetAtlas(atlas)
		texture:SetTexCoord(0, 1, 0, 1)
	else
		texture:SetTexture(indicator.icon)
		texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
end

local function Footprint(indicator, frame)
	if indicator.key == 'missions' then return FOLIO_BASE, FOLIO_BASE end
	local width, height = frame._buiNativeW, frame._buiNativeH
	if width <= 1 or height <= 1 then return FALLBACK_ICON, FALLBACK_ICON end
	return width, height
end

local function PlaceInCell(indicator, frame)
	local cell = indicator.cell
	local fit = indicator.cellSize
	if frame:GetParent() ~= cell.host then frame:SetParent(cell.host) end

	local width, height = Footprint(indicator, frame)
	local zoomed = fit * BUI.MinimapIconBars.Zoom(indicator.key)
	local scale = zoomed / math.max(width, height)
	frame:SetSize(frame._buiNativeW, frame._buiNativeH)
	if frame:GetScale() ~= scale then frame:SetScale(scale) end
	if indicator.key == 'queue' then SizeQueueEye(frame, zoomed) end

	local point, relativeTo = frame:GetPoint(1)
	if frame:GetNumPoints() ~= 1 or point ~= 'CENTER' or relativeTo ~= cell then
		frame:ClearAllPoints()
		frame:SetPoint('CENTER', cell, 'CENTER')
	end
	frame:SetFrameStrata(cell:GetFrameStrata())
	frame:SetFrameLevel(cell:GetFrameLevel() + 2)
end

local function PositionIndicator(indicator)
	local frame = indicator.Resolve()
	if indicator.cell and not IndicatorHidden(indicator) then return PlaceInCell(indicator, frame) end
	if frame:GetParent() ~= hiddenParent then frame:SetParent(hiddenParent) end
end

local repositionLock = {}

local function HookSetPoint(frame, key, repositionCallback)
	local function Reassert()
		if not repositionLock[key] and IsEnabled() then
			repositionLock[key] = true
			repositionCallback()
			repositionLock[key] = false
		end
	end
	hooksecurefunc(frame, 'SetPoint', Reassert)
	hooksecurefunc(frame, 'SetScale', Reassert)
end

local landingTamed = false
local function TameLandingButton()
	if landingTamed then return end
	landingTamed = true
	local button = _G.ExpansionLandingPageMinimapButton

	local clamping = false
	local function Clamp()
		if clamping then return end
		clamping = true
		button:SetSize(FOLIO_BASE, FOLIO_BASE)
		clamping = false
	end
	Clamp()
	hooksecurefunc(button, 'SetSize', Clamp)
end

Minimap.TEXT_INSET, Minimap.TEXT_BOX_HEIGHT = TEXT_INSET, TEXT_BOX_HEIGHT

local barGuests = {}

local function IsGuest(indicator)
	return not IndicatorHidden(indicator) and indicator.Resolve():IsShown()
end

local function SyncBarGuests()
	wipe(barGuests)
	for indicatorIndex = 1, #indicators do
		local indicator = indicators[indicatorIndex]
		indicator.guesting = IsGuest(indicator)
		if indicator.guesting then
			barGuests[#barGuests + 1] = indicator.entry
		else
			indicator.entry.guest.Park()
		end
	end
	BUI.MinimapIconBars.SetGuests(barGuests)
end

local function WatchIndicator(indicator)
	local frame = indicator.Resolve()
	frame._buiNativeW, frame._buiNativeH = frame:GetSize()
	HookSetPoint(frame, indicator.key, function() PositionIndicator(indicator) end)

	indicator.entry = { key = indicator.key, guest = {
		Place = function(cell, size)
			indicator.cell, indicator.cellSize = cell, size
			PositionIndicator(indicator)
		end,
		Park = function()
			indicator.cell = nil
			PositionIndicator(indicator)
		end,
	} }
	local function Changed()
		if IsGuest(indicator) ~= indicator.guesting then SyncBarGuests() end
	end
	hooksecurefunc(frame, 'Show', Changed)
	hooksecurefunc(frame, 'Hide', Changed)
	hooksecurefunc(frame, 'SetShown', Changed)
end

local function PositionAllIndicators()
	if not IsEnabled() then return end
	for indicatorIndex = 1, #indicators do
		local indicator = indicators[indicatorIndex]
		if not indicator.entry then WatchIndicator(indicator) end
	end
	TameLandingButton()
	SyncBarGuests()
end

local DEFAULT_SCREEN_OFFSET = -20

function Minimap.ApplyPosition()
	if not IsEnabled() then return end
	local interfaceDB = GetConfig()
	local scale = interfaceDB.minimapScale / 100
	local x = interfaceDB.minimapScreenX or DEFAULT_SCREEN_OFFSET
	local y = interfaceDB.minimapScreenY or DEFAULT_SCREEN_OFFSET

	Pixel.SetScale(WoWMinimap, scale)
	WoWMinimap:ClearAllPoints()
	BUI.Anchor.PlaceOnPixels(WoWMinimap, 'TOPRIGHT', UIParent, 'TOPRIGHT', x, y)
	UpdateBackdrop()
end

local function SetScale(percent)
	GetConfig().minimapScale = percent
	Minimap.ApplyPosition()
end

function Minimap.GetSizePixels()
	return BUI.Round(WoWMinimap:GetWidth() / Pixel.PixelSizeFor(WoWMinimap, 1))
end

function Minimap.SetSizePixels(pixels)
	SetScale(pixels * Pixel.PixelSizeFor(WoWMinimap:GetParent(), 1) / WoWMinimap:GetWidth() * 100)
end

function Minimap.SetPositionX(x)
	GetConfig().minimapScreenX = x
	Minimap.ApplyPosition()
end

function Minimap.SetPositionY(y)
	GetConfig().minimapScreenY = y
	Minimap.ApplyPosition()
end

function Minimap.GetPosition()
	local interfaceDB = GetConfig()
	return interfaceDB.minimapScreenX or DEFAULT_SCREEN_OFFSET, interfaceDB.minimapScreenY or DEFAULT_SCREEN_OFFSET
end

function Minimap.SetBorderWidth(width)
	GetConfig().minimapBorderWidth = width
	if IsEnabled() then UpdateBackdrop() end
end

Pixel.OnScaleChange('Minimap', function()
	if IsEnabled() then UpdateBackdrop() end
end)

function Minimap.ToggleRotation(enabled)
	C_CVar.SetCVar('rotateMinimap', enabled and '1' or '0')
end

local function ReplayMailNotification(element)
	if element:IsShown() then element:TryPlayMailNotification() end
end

function Minimap.ApplyVisibility()
	local mail = GetMailFrame()
	local mailWasHidden = mail:GetParent() == hiddenParent
	PositionAllIndicators()
	if mailWasHidden and mail:GetParent() ~= hiddenParent then ReplayMailNotification(mail) end
end

function Minimap.IsUnlocked()
	return unlockOverlay and unlockOverlay:IsShown()
end

local function CreateUnlockOverlay()
	unlockOverlay = CreateFrame('Frame', 'BUI_MinimapUnlock', WoWMinimap, 'BackdropTemplate')
	unlockOverlay:SetAllPoints()
	unlockOverlay:SetFrameStrata('TOOLTIP')
	unlockOverlay:SetFrameLevel(500)
	Pixel.SetTemplate(unlockOverlay, 0.1, 0.6, 0.1, 0.3, 0.1, 0.8, 0.1, 1)
	unlockOverlay:EnableMouse(true)
	unlockOverlay:RegisterForDrag('LeftButton')

	unlockOverlay.text = unlockOverlay:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(unlockOverlay.text, 11, BUI.GetGlobalFont())
	unlockOverlay.text:SetPoint('CENTER')
	unlockOverlay.text:SetText('Drag to Reposition\nRight-Click to Lock')
	unlockOverlay.text:SetJustifyH('CENTER')

	local startX, startY, startCursorX, startCursorY = 0, 0, 0, 0

	unlockOverlay:SetScript('OnDragStart', function(self)
		startX, startY = Minimap.GetPosition()
		startCursorX, startCursorY = GetCursorPosition()
		self.dragging = true
	end)

	unlockOverlay:SetScript('OnUpdate', function(self)
		if not self.dragging then return end
		local cursorX, cursorY = GetCursorPosition()
		local uiScale = UIParent:GetEffectiveScale()
		local deltaX = (cursorX - startCursorX) / uiScale
		local deltaY = (cursorY - startCursorY) / uiScale

		local minimapScale = GetConfig().minimapScale / 100
		local minimapSize = WoWMinimap:GetWidth() * minimapScale
		local screenWidth, screenHeight = GetScreenWidth(), GetScreenHeight()

		local newX = math.min(0, math.max(-(screenWidth - minimapSize - 5), startX + deltaX))
		local newY = math.min(0, math.max(-(screenHeight - minimapSize - 5), startY + deltaY))

		WoWMinimap:ClearAllPoints()
		WoWMinimap:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', newX, newY)
		UpdateBackdrop()
	end)

	unlockOverlay:SetScript('OnDragStop', function(self)
		self.dragging = false
		local _, _, _, x, y = WoWMinimap:GetPoint()
		local interfaceDB = GetConfig()
		interfaceDB.minimapScreenX = x
		interfaceDB.minimapScreenY = y
		Minimap.ApplyPosition()
	end)

	unlockOverlay:SetScript('OnMouseUp', function(_, button)
		if button == 'RightButton' then
			Minimap.ToggleUnlock(false)
			BUI.NotifyModuleChange('minimapLock')
		end
	end)
end

function Minimap.ToggleUnlock(unlock)
	if unlock then
		if not unlockOverlay then CreateUnlockOverlay() end
		WoWMinimap:SetMovable(true)
		unlockOverlay:Show()
	else
		if unlockOverlay then
			unlockOverlay:Hide()
			unlockOverlay.dragging = false
		end
		WoWMinimap:SetMovable(false)
	end
end

function Minimap.SetAddonButtons(mode)
	GetConfig().addonButtons = mode
	if IsEnabled() then BUI.AddonButtons.SetMode(mode) end
end

local function Enable()
	local interfaceDB = GetConfig()

	ReparentMinimap()
	SuppressBlizzardChrome()
	CreateBackdrop()
	ApplyShape()
	WoWMinimap:EnableMouseWheel(true)

	BUI.MinimapMenu.Setup()

	Minimap.ApplyPosition()
	Minimap.ToggleRotation(interfaceDB.rotateMinimap)
	Minimap.SetClockFormat(interfaceDB.minimapClock24h)
	Minimap.SetClockSource(interfaceDB.minimapClockServer)

	Minimap.ToggleClock(interfaceDB.minimapClock)
	Minimap.ToggleZoneText(interfaceDB.minimapZone)
	BUI.AddonButtons.SetMode(interfaceDB.addonButtons)
	Minimap.ToggleTextDifficulty(LettersActive())

	PositionAllIndicators()
	ReplayMailNotification(GetMailFrame())
end

function Minimap.ApplySettings()
	local config = GetConfig()
	if clockFrame      then Pixel.ApplyFont(clockFrame.text,      config.minimapClockSize, GetTextFont('minimapClockFont')) end
	if zoneFrame       then Pixel.ApplyFont(zoneFrame.text,       config.minimapZoneSize,  GetTextFont('minimapZoneFont')) end
	if difficultyFrame then Pixel.ApplyFont(difficultyFrame.text, config.minimapDifficultySize, GetTextFont('minimapDifficultyFont')) end
end

local initialized = false

function Minimap.Initialize()
	if not initialized then
		initialized = true

		local lastWidth, lastHeight = 0, 0
		WoWMinimap:HookScript('OnSizeChanged', function(_, width, height)
			if not IsEnabled() then return end
			width, height = math.floor(width + 0.5), math.floor(height + 0.5)
			if width == lastWidth and height == lastHeight then return end
			lastWidth, lastHeight = width, height
			UpdateBackdrop()
			BUI.MinimapIconBars.Refresh()
		end)

		Events:Register('PLAYER_ENTERING_WORLD', 'MinimapDeferred', function()
			if IsEnabled() then
				PositionAllIndicators()
				UpdateBackdrop()
			end
		end)

		Events:Register('EDIT_MODE_LAYOUTS_UPDATED', 'MinimapEditMode', function()
			if IsEnabled() then
				PositionAllIndicators()
			end
		end)

		EditModeManagerFrame:HookScript('OnHide', function()
			if IsEnabled() then
				PositionAllIndicators()
			end
		end)

		Events:Register('DISPLAY_SIZE_CHANGED', 'MinimapResolution', function()
			if IsEnabled() then Minimap.ApplyPosition() end
		end)

		local farmHud = _G.FarmHud
		if farmHud then
			farmHud:HookScript('OnShow', function()
				if not IsEnabled() then return end
				if backdropFrame then backdropFrame:Hide() end
				WoWMinimap:SetMaskTexture('Textures\\MinimapMask')
			end)
			farmHud:HookScript('OnHide', function()
				if not IsEnabled() then return end
				UpdateBackdrop()
				ApplyShape()
			end)
		end

		if not _G.HybridMinimap then
			Events:Register('ADDON_LOADED', 'MinimapHybrid', function(_, addon)
				if addon ~= 'Blizzard_HybridMinimap' then return end
				if IsEnabled() then ApplyShape() end
				Events:Unregister('ADDON_LOADED', 'MinimapHybrid')
			end)
		end
	end

	Enable()
end

Events:OnLogin('Minimap', Minimap.Initialize, 'minimap')
