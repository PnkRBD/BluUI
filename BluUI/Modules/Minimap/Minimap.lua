local _, BUI = ...

local Minimap = {}
BUI.Minimap = Minimap

local Pixel = BUI.Pixel
local Events = BUI.Events
local WoWMinimap = _G.Minimap

local SQUARE_MASK = BUI.C.FALLBACK_TEXTURE
local GOLD = { 1, 0.82, 0 }
local FOLIO_SIZE = 32
local FALLBACK_ICON = 24
local SAMPLE_DIFFICULTY = 'M+10'
local TEXT_INSET = 5
local TEXT_BOX_HEIGHT = 16
local SCREEN_OFFSET = -20
local TOOLTIP_GAP = 2

local ZONE_COLORS = {
	sanctuary = { 0.41, 0.80, 0.94 },
	friendly = { 0.10, 1.00, 0.10 },
	hostile = { 1.00, 0.10, 0.10 },
	contested = { 1.00, 0.70, 0.00 },
}

local DIFFICULTY_LETTERS = {
	[1] = 'N', [2] = 'H', [3] = 'N', [4] = 'N',
	[5] = 'H', [6] = 'H', [7] = 'LFR', [8] = 'M+',
	[9] = 'N', [14] = 'N', [15] = 'H', [16] = 'M',
	[17] = 'LFR', [23] = 'M', [24] = 'TW', [33] = 'TW',
	[151] = 'TW', [152] = 'N', [205] = 'N', [208] = 'D',
}

local LETTER_COLORS = {
	N = { 0.12, 1.00, 0.00 },
	H = { 0.78, 0.13, 1.00 },
	LFR = { 0.12, 1.00, 0.00 },
	M = { 1.00, 0.50, 0.00 },
	['M+'] = { 1.00, 0.50, 0.00 },
	TW = { 0.00, 0.80, 0.80 },
}

local ZONE_EVENTS = { 'ZONE_CHANGED', 'ZONE_CHANGED_INDOORS', 'ZONE_CHANGED_NEW_AREA' }
local DIFFICULTY_EVENTS = {
	'PLAYER_ENTERING_WORLD', 'UPDATE_INSTANCE_INFO', 'ZONE_CHANGED_NEW_AREA',
	'PLAYER_DIFFICULTY_CHANGED', 'INSTANCE_GROUP_SIZE_CHANGED',
	'CHALLENGE_MODE_START', 'CHALLENGE_MODE_COMPLETED',
}

Minimap.TEXT_BOX_HEIGHT = TEXT_BOX_HEIGHT

local hiddenParent = CreateFrame('Frame', nil, nil, 'ResizeLayoutFrame')
hiddenParent:Hide()

local backdropFrame, clockFrame, zoneFrame, difficultyFrame, unlockOverlay
local backdropShown
local clockTicker, minuteTimer
local clockUse24h = false
local clockUseServerTime = false
local folioClamped = false
local initialized = false
local barGuests = {}

local function Settings()
	return BUI.GetDB().interface
end

local function Font(key)
	return BUI.GetFontByName(Settings()[key])
end

local function ModuleOn()
	return BUI.IsModuleEnabled('minimap')
end

local function ListenAll(key, events, handler)
	for _, event in ipairs(events) do Events:Register(event, key, handler) end
end

local function CreateTextFrame(name, width, fontKey)
	local frame = CreateFrame('Frame', name, WoWMinimap)
	frame:SetSize(Pixel.Scale(width), Pixel.Scale(TEXT_BOX_HEIGHT))
	frame:SetFrameLevel(WoWMinimap:GetFrameLevel() + 10)
	frame.text = frame:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(frame.text, 12, Font(fontKey))
	frame:Hide()
	return frame
end

local function Inset(anchor, low, high)
	if anchor:find(low) then return TEXT_INSET end
	if anchor:find(high) then return -TEXT_INSET end
	return 0
end

-- side to line the text up on, then how far in from the edge
function Minimap.TextSpot(anchor)
	local side = anchor:match('LEFT') or anchor:match('RIGHT') or 'CENTER'
	return side, Inset(anchor, 'LEFT', 'RIGHT'), Inset(anchor, 'BOTTOM', 'TOP')
end

local function PlaceTextFrame(frame, anchor, offsetX, offsetY)
	local side, insetX, insetY = Minimap.TextSpot(anchor)
	frame:ClearAllPoints()
	frame:SetPoint(anchor, WoWMinimap, anchor, Pixel.Scale(insetX + offsetX), Pixel.Scale(insetY + offsetY))
	return side
end

local function AlignText(frame, side)
	frame.text:ClearAllPoints()
	frame.text:SetPoint(side, frame, side)
	frame.text:SetJustifyH(side)
end

local function Park(element, keepParent)
	element:Hide()
	element:SetAlpha(0)
	if not keepParent then element:SetParent(hiddenParent) end
end

local function HideBlizzardParts()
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

	local fill = backdropFrame:CreateTexture(nil, 'BACKGROUND')
	fill:SetAllPoints()
	fill:SetColorTexture(0, 0, 0, 1)
end

local function UpdateBackdrop()
	if not backdropFrame then return end

	local borderWidth = Settings().minimapBorderWidth
	if borderWidth <= 0 then
		backdropFrame:Hide()
	else
		local padding = Pixel.Scale(borderWidth)
		backdropFrame:ClearAllPoints()
		backdropFrame:SetPoint('TOPLEFT', WoWMinimap, 'TOPLEFT', -padding, padding)
		backdropFrame:SetPoint('BOTTOMRIGHT', WoWMinimap, 'BOTTOMRIGHT', padding, -padding)
		backdropFrame:Show()
	end

	local shown = backdropFrame:IsShown()
	if shown == backdropShown then return end

	backdropShown = shown
	BUI.Datatext.AnchorMinimapBar()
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
	if clockUse24h then return ('%02d:%02d'):format(hour, minute) end

	local suffix = hour >= 12 and 'pm' or 'am'
	hour = hour % 12
	if hour == 0 then hour = 12 end
	return ('%d:%02d%s'):format(hour, minute, suffix)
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
	if clockTicker then clockTicker:Cancel() end
	if minuteTimer then minuteTimer:Cancel() end
	clockTicker, minuteTimer = nil, nil
end

local function TickEveryMinute()
	minuteTimer = nil
	if not clockFrame or not clockFrame:IsShown() then return end

	UpdateClock()
	clockTicker = C_Timer.NewTicker(60, UpdateClock)
end

local function StartClock()
	StopClock()
	UpdateClock()

	local untilNextMinute = 60 - tonumber(date('%S'))
	if untilNextMinute <= 0 then untilNextMinute = 60 end
	minuteTimer = C_Timer.NewTimer(untilNextMinute, TickEveryMinute)
end

function Minimap.RefreshClock()
	if not clockFrame or not clockFrame:IsShown() then return end

	local settings = Settings()
	local color = settings.minimapClockColor
	Pixel.ApplyFont(clockFrame.text, settings.minimapClockSize, Font('minimapClockFont'))
	clockFrame.text:SetTextColor(color.r, color.g, color.b)
	AlignText(clockFrame, PlaceTextFrame(clockFrame, settings.minimapClockAnchor, settings.minimapClockX, settings.minimapClockY))
	UpdateClock()
end

function Minimap.ToggleClock(enabled)
	if not ModuleOn() then
		if clockFrame then clockFrame:Hide() end
		return StopClock()
	end
	if not enabled and not clockFrame then return end

	if not clockFrame then clockFrame = CreateTextFrame('BUI_MinimapClock', 60, 'minimapClockFont') end
	clockFrame:SetShown(enabled)
	if not enabled then return StopClock() end

	Minimap.RefreshClock()
	StartClock()
end

function Minimap.SetClockFormat(use24h)
	clockUse24h = use24h
	UpdateClock()
end

function Minimap.SetClockSource(useServer)
	clockUseServerTime = useServer
	UpdateClock()
end

local function UpdateZoneText()
	if not zoneFrame or not zoneFrame:IsShown() then return end

	local settings = Settings()
	zoneFrame.text:SetText(GetMinimapZoneText())
	if settings.minimapZoneColorCustom then
		local color = settings.minimapZoneColor
		zoneFrame.text:SetTextColor(color.r, color.g, color.b)
	else
		local color = ZONE_COLORS[C_PvP.GetZonePVPInfo()] or GOLD
		zoneFrame.text:SetTextColor(color[1], color[2], color[3])
	end
	zoneFrame:SetWidth(zoneFrame.text:GetStringWidth() + 4)
end

function Minimap.RefreshZoneText()
	if not zoneFrame or not zoneFrame:IsShown() then return end

	local settings = Settings()
	Pixel.ApplyFont(zoneFrame.text, settings.minimapZoneSize, Font('minimapZoneFont'))
	AlignText(zoneFrame, PlaceTextFrame(zoneFrame, settings.minimapZoneAnchor, settings.minimapZoneX, settings.minimapZoneY))
	UpdateZoneText()
end

function Minimap.ToggleZoneText(enabled)
	if not ModuleOn() then
		if zoneFrame then zoneFrame:Hide() end
		return
	end
	if not enabled and not zoneFrame then return end

	if not zoneFrame then zoneFrame = CreateTextFrame('BUI_MinimapZone', 100, 'minimapZoneFont') end
	zoneFrame:SetShown(enabled)
	if not enabled then return Events:UnregisterAll('MinimapZone') end

	Minimap.RefreshZoneText()
	ListenAll('MinimapZone', ZONE_EVENTS, UpdateZoneText)
end

local function DifficultyLetter(difficultyID)
	if difficultyID == 0 then return nil end
	if DIFFICULTY_LETTERS[difficultyID] then return DIFFICULTY_LETTERS[difficultyID] end

	local _, _, isHeroic, isChallengeMode = GetDifficultyInfo(difficultyID)
	if isChallengeMode then return 'M+' end
	if isHeroic then return 'H' end
	return 'N'
end

local function DifficultyLabel()
	local _, instanceType, difficultyID, _, maxPlayers = GetInstanceInfo()
	if instanceType == 'none' then return nil end

	local letter = DifficultyLetter(difficultyID)
	if not letter then return nil end

	if difficultyID == 8 then
		local level = C_ChallengeMode.GetActiveKeystoneInfo()
		return level > 0 and letter .. level or letter, letter
	end
	if maxPlayers > 5 then return letter .. maxPlayers, letter end
	return letter, letter
end

local function UpdateDifficultyText()
	if not difficultyFrame then return end

	local label, letter = DifficultyLabel()
	if not label then return difficultyFrame:Hide() end

	local color = LETTER_COLORS[letter] or GOLD
	difficultyFrame.text:SetText(label)
	difficultyFrame.text:SetTextColor(color[1], color[2], color[3])
	difficultyFrame:SetWidth(difficultyFrame.text:GetStringWidth() + 4)
	difficultyFrame:Show()
end

local placingBanner = false
local bannerWatched = false

local function PlaceBanner()
	if not ModuleOn() then return end

	local banner = _G.MinimapCluster.InstanceDifficulty
	local settings = Settings()
	placingBanner = true
	if settings.minimapHideDifficulty or settings.minimapDifficultyStyle ~= 'icon' then
		Park(banner)
	else
		banner:SetParent(WoWMinimap)
		banner:SetScale(1)
		banner:SetAlpha(1)
		PlaceTextFrame(banner, settings.minimapDifficultyAnchor, settings.minimapDifficultyX, settings.minimapDifficultyY)
		banner:SetFrameLevel(WoWMinimap:GetFrameLevel() + 5)
		banner:Show()
	end
	placingBanner = false

	if bannerWatched then return end
	bannerWatched = true
	local function Reassert()
		if not placingBanner then PlaceBanner() end
	end
	hooksecurefunc(banner, 'SetPoint', Reassert)
	hooksecurefunc(banner, 'SetScale', Reassert)
end

-- dragged past the middle it grows the other way
function Minimap.DifficultySide()
	local settings = Settings()
	local side, insetX = Minimap.TextSpot(settings.minimapDifficultyAnchor)
	if side == 'RIGHT' and Pixel.Scale(settings.minimapDifficultyX + insetX) < -WoWMinimap:GetWidth() / 2 then return 'LEFT' end
	return side
end

function Minimap.RefreshDifficulty()
	PlaceBanner()
	if not difficultyFrame then return end

	local settings = Settings()
	local anchor = settings.minimapDifficultyAnchor
	local side = Minimap.DifficultySide()
	local anchorSide, insetX, insetY = Minimap.TextSpot(anchor)
	local point = side == anchorSide and anchor or anchor:gsub(anchorSide, side)
	Pixel.ApplyFont(difficultyFrame.text, settings.minimapDifficultySize, Font('minimapDifficultyFont'))
	difficultyFrame:ClearAllPoints()
	difficultyFrame:SetPoint(point, WoWMinimap, anchor, Pixel.Scale(settings.minimapDifficultyX + insetX), Pixel.Scale(settings.minimapDifficultyY + insetY))
	AlignText(difficultyFrame, side)
end

function Minimap.DifficultySample()
	local label, letter = DifficultyLabel()
	if not label then label, letter = SAMPLE_DIFFICULTY, 'M+' end
	return label, LETTER_COLORS[letter] or GOLD
end

function Minimap.ToggleTextDifficulty(enabled)
	if not ModuleOn() then
		if difficultyFrame then difficultyFrame:Hide() end
		return
	end
	PlaceBanner()
	local letters = enabled and Settings().minimapDifficultyStyle ~= 'icon'
	if not letters and not difficultyFrame then return end

	if not difficultyFrame then difficultyFrame = CreateTextFrame('BUI_MinimapDifficulty', 60, 'minimapDifficultyFont') end
	difficultyFrame:SetShown(letters)
	if not letters then return Events:UnregisterAll('MinimapDiff') end

	Minimap.RefreshDifficulty()
	ListenAll('MinimapDiff', DIFFICULTY_EVENTS, UpdateDifficultyText)
	UpdateDifficultyText()
end

local function FitQueueEye(frame, target)
	local eye = frame.Eye
	eye:SetFrameLevel(frame:GetFrameLevel() - 1)

	local width = math.max(frame:GetWidth(), eye:GetWidth())
	if width <= 1 then return end
	eye:SetScale(target / (width * frame:GetScale()))
end

local function RestoreMailIcon(frame)
	if HasNewMail() and not frame.MailIcon:IsShown() then frame:TryPlayMailNotification() end
end

local indicators = {
	{
		key = 'queue',
		hide = 'minimapHideQueue',
		Resolve = function() return _G.QueueStatusButton end,
		atlas = 'groupfinder-eye-single',
		Fit = FitQueueEye,
	},
	{
		key = 'mail',
		hide = 'minimapHideMail',
		Resolve = function() return _G.MinimapCluster.IndicatorFrame.MailFrame end,
		icon = 'Interface\\Icons\\INV_Letter_15',
		liveArt = true,
		artKey = 'MailIcon',
		OnShow = RestoreMailIcon,
	},
	{
		key = 'crafting',
		hide = 'minimapHideCrafting',
		Resolve = function() return _G.MinimapCluster.IndicatorFrame.CraftingOrderFrame end,
		icon = 'Interface\\Icons\\Trade_BlackSmithing',
		liveArt = true,
	},
	{
		key = 'missions',
		hide = 'minimapHideGarrison',
		Resolve = function() return _G.ExpansionLandingPageMinimapButton end,
		icon = 'Interface\\Icons\\INV_Misc_Book_09',
	},
}

local indicatorByKey = {}
for _, indicator in ipairs(indicators) do indicatorByKey[indicator.key] = indicator end

local function IndicatorHidden(indicator)
	return Settings()[indicator.hide]
end

local function ArtRegion(frame)
	local best, bestSize = nil, 0
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType('Texture') and region:GetDrawLayer() ~= 'HIGHLIGHT' then
			local size = math.max(region:GetWidth(), region:GetHeight())
			if size > bestSize then best, bestSize = region, size end
		end
	end
	return best, bestSize
end

local function IndicatorArt(indicator, frame)
	local region = indicator.artKey and frame[indicator.artKey]
	if region then return region, math.max(region:GetWidth(), region:GetHeight()) end
	return ArtRegion(frame)
end

local function LiveAtlas(indicator)
	if indicator.key == 'missions' then return _G.ExpansionLandingPageMinimapButton:GetNormalTexture():GetAtlas() end
	if not indicator.liveArt then return nil end
	local region = IndicatorArt(indicator, indicator.Resolve())
	return region and region:GetAtlas()
end

function Minimap.ApplyIndicatorArt(texture, key)
	local indicator = indicatorByKey[key]
	local atlas = indicator.atlas or LiveAtlas(indicator)
	if atlas then
		texture:SetAtlas(atlas)
		return texture:SetTexCoord(0, 1, 0, 1)
	end

	texture:SetTexture(indicator.icon)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function Footprint(indicator, frame)
	if indicator.key == 'missions' then return FOLIO_SIZE, FOLIO_SIZE end

	local width, height = frame._buiNativeW, frame._buiNativeH
	if width <= 1 or height <= 1 then return FALLBACK_ICON, FALLBACK_ICON end
	return width, height
end

function Minimap.IndicatorArtShare(key)
	local indicator = indicatorByKey[key]
	if not indicator or not indicator.liveArt then return 1 end
	local frame = indicator.Resolve()
	if not frame._buiNativeW then return 1 end
	local width, height = Footprint(indicator, frame)
	local _, artSize = IndicatorArt(indicator, frame)
	if artSize <= 0 then return 1 end
	return math.min(1, artSize / math.max(width, height))
end

local function PlaceInCell(indicator, frame)
	local cell = indicator.cell
	if frame:GetParent() ~= cell.host then frame:SetParent(cell.host) end

	local width, height = Footprint(indicator, frame)
	local fitted = indicator.cellSize * BUI.MinimapIconBars.Zoom(indicator.key)
	local scale = fitted / math.max(width, height)
	frame:SetSize(frame._buiNativeW, frame._buiNativeH)
	if frame:GetScale() ~= scale then frame:SetScale(scale) end

	local point, relativeTo = frame:GetPoint(1)
	if frame:GetNumPoints() ~= 1 or point ~= 'CENTER' or relativeTo ~= cell then
		frame:ClearAllPoints()
		frame:SetPoint('CENTER', cell, 'CENTER')
	end

	frame:SetFrameStrata(cell:GetFrameStrata())
	frame:SetFrameLevel(cell:GetFrameLevel() + 2)
	if indicator.Fit then indicator.Fit(frame, fitted) end
end

local function PositionIndicator(indicator)
	indicator.placing = true
	local frame = indicator.Resolve()
	if indicator.cell and not IndicatorHidden(indicator) then
		PlaceInCell(indicator, frame)
	elseif frame:GetParent() ~= hiddenParent then
		frame:SetParent(hiddenParent)
	end
	indicator.placing = false
end

local function ClampFolio()
	if folioClamped then return end
	folioClamped = true

	local folio = _G.ExpansionLandingPageMinimapButton
	local clamping = false
	local function Clamp()
		if clamping then return end
		clamping = true
		folio:SetSize(FOLIO_SIZE, FOLIO_SIZE)
		clamping = false
	end

	Clamp()
	hooksecurefunc(folio, 'SetSize', Clamp)
end

local function IsGuest(indicator)
	return not IndicatorHidden(indicator) and indicator.Resolve():IsShown()
end

local function SyncBarGuests()
	wipe(barGuests)
	for _, indicator in ipairs(indicators) do
		indicator.guesting = IsGuest(indicator)
		if indicator.guesting then
			barGuests[#barGuests + 1] = indicator.entry
		else
			indicator.entry.guest.Park()
		end
	end
	BUI.MinimapIconBars.SetGuests(barGuests)
end

local function MapEdge(lowest)
	local edge = backdropFrame and backdropFrame:IsShown() and backdropFrame or WoWMinimap
	local textBar = _G.BUI_DatatextMinimap
	if not textBar or not textBar:IsShown() or not textBar:GetBottom() then return edge end
	local textScale, edgeScale = textBar:GetEffectiveScale(), edge:GetEffectiveScale()
	if lowest and textBar:GetBottom() * textScale < edge:GetBottom() * edgeScale then return textBar end
	if not lowest and textBar:GetTop() * textScale > edge:GetTop() * edgeScale then return textBar end
	return edge
end

function Minimap.TooltipByMap(owner)
	if not GameTooltip:IsShown() or GameTooltip:GetOwner() ~= owner then return end
	local _, mapMiddle = WoWMinimap:GetCenter()
	if not mapMiddle then return end
	local mapInLowerHalf = mapMiddle * WoWMinimap:GetEffectiveScale() < UIParent:GetTop() * UIParent:GetEffectiveScale() / 2
	GameTooltip:ClearAllPoints()
	if mapInLowerHalf then
		GameTooltip:SetPoint('BOTTOM', MapEdge(false), 'TOP', 0, TOOLTIP_GAP)
	else
		GameTooltip:SetPoint('TOP', MapEdge(true), 'BOTTOM', 0, -TOOLTIP_GAP)
	end
end

local function WatchIndicator(indicator)
	local frame = indicator.Resolve()
	frame._buiNativeW, frame._buiNativeH = frame:GetSize()
	frame:HookScript('OnEnter', function(self)
		if indicator.cell then Minimap.TooltipByMap(self) end
	end)

	local function Reassert()
		if not indicator.placing then PositionIndicator(indicator) end
	end
	hooksecurefunc(frame, 'SetPoint', Reassert)
	hooksecurefunc(frame, 'SetScale', Reassert)
	if indicator.OnShow then frame:HookScript('OnShow', indicator.OnShow) end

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
	if not ModuleOn() then return end

	ClampFolio()
	for _, indicator in ipairs(indicators) do
		if not indicator.entry then WatchIndicator(indicator) end
	end
	SyncBarGuests()
end

Minimap.ApplyVisibility = PositionAllIndicators

function Minimap.GetPosition()
	local settings = Settings()
	return settings.minimapScreenX or SCREEN_OFFSET, settings.minimapScreenY or SCREEN_OFFSET
end

function Minimap.ApplyPosition()
	if not ModuleOn() then return end

	local x, y = Minimap.GetPosition()
	Pixel.SetScale(WoWMinimap, Settings().minimapScale / 100)
	WoWMinimap:ClearAllPoints()
	BUI.Anchor.PlaceOnPixels(WoWMinimap, 'TOPRIGHT', UIParent, 'TOPRIGHT', x, y)
	UpdateBackdrop()
	BUI.Datatext.AnchorMinimapBar()
end

function Minimap.GetSizePixels()
	return BUI.Round(WoWMinimap:GetWidth() / Pixel.PixelSizeFor(WoWMinimap, 1))
end

function Minimap.SizePixelsAt(scale)
	return BUI.Round(WoWMinimap:GetWidth() / Pixel.PixelSizeFor(WoWMinimap:GetParent(), 1) * scale / 100)
end

function Minimap.SetSizePixels(pixels)
	Settings().minimapScale = pixels * Pixel.PixelSizeFor(WoWMinimap:GetParent(), 1) / WoWMinimap:GetWidth() * 100
	Minimap.ApplyPosition()
end

function Minimap.SetPositionX(x)
	Settings().minimapScreenX = x
	Minimap.ApplyPosition()
end

function Minimap.SetPositionY(y)
	Settings().minimapScreenY = y
	Minimap.ApplyPosition()
end

function Minimap.SetBorderWidth(width)
	Settings().minimapBorderWidth = width
	if not ModuleOn() then return end
	UpdateBackdrop()
	BUI.MinimapIconBars.Refresh()
end

function Minimap.ToggleRotation(enabled)
	C_CVar.SetCVar('rotateMinimap', enabled and '1' or '0')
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

	local function DragMap()
		local cursorX, cursorY = GetCursorPosition()
		local uiScale = UIParent:GetEffectiveScale()
		local mapSize = WoWMinimap:GetWidth() * Settings().minimapScale / 100
		local x = math.min(0, math.max(-(GetScreenWidth() - mapSize - 5), startX + (cursorX - startCursorX) / uiScale))
		local y = math.min(0, math.max(-(GetScreenHeight() - mapSize - 5), startY + (cursorY - startCursorY) / uiScale))

		WoWMinimap:ClearAllPoints()
		WoWMinimap:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', x, y)
		UpdateBackdrop()
	end

	unlockOverlay:SetScript('OnDragStart', function(self)
		startX, startY = Minimap.GetPosition()
		startCursorX, startCursorY = GetCursorPosition()
		self:SetScript('OnUpdate', DragMap)
	end)

	unlockOverlay:SetScript('OnDragStop', function(self)
		self:SetScript('OnUpdate', nil)

		local settings = Settings()
		local _, _, _, x, y = WoWMinimap:GetPoint()
		settings.minimapScreenX, settings.minimapScreenY = x, y
		Minimap.ApplyPosition()
	end)

	unlockOverlay:SetScript('OnMouseUp', function(_, button)
		if button ~= 'RightButton' then return end

		Minimap.ToggleUnlock(false)
		BUI.NotifyModuleChange('minimapLock')
	end)
end

function Minimap.ToggleUnlock(unlock)
	if not unlock then
		if unlockOverlay then
			unlockOverlay:Hide()
			unlockOverlay:SetScript('OnUpdate', nil)
		end
		return WoWMinimap:SetMovable(false)
	end

	if not unlockOverlay then CreateUnlockOverlay() end
	WoWMinimap:SetMovable(true)
	unlockOverlay:Show()
end

function Minimap.ApplySettings()
	Minimap.RefreshClock()
	Minimap.RefreshZoneText()
	Minimap.RefreshDifficulty()
end

local function Enable()
	local settings = Settings()

	ReparentMinimap()
	HideBlizzardParts()
	CreateBackdrop()
	ApplyShape()
	WoWMinimap:EnableMouseWheel(true)

	BUI.MinimapMenu.Setup()

	Minimap.ApplyPosition()
	Minimap.ToggleRotation(settings.rotateMinimap)
	Minimap.SetClockFormat(settings.minimapClock24h)
	Minimap.SetClockSource(settings.minimapClockServer)

	Minimap.ToggleClock(settings.minimapClock)
	Minimap.ToggleZoneText(settings.minimapZone)
	BUI.AddonButtons.Start()
	Minimap.ToggleTextDifficulty(not settings.minimapHideDifficulty)

	PositionAllIndicators()
end

local function HookOnce()
	if initialized then return end
	initialized = true

	local lastWidth, lastHeight = 0, 0
	WoWMinimap:HookScript('OnSizeChanged', function(_, width, height)
		if not ModuleOn() then return end

		width, height = math.floor(width + 0.5), math.floor(height + 0.5)
		if width == lastWidth and height == lastHeight then return end

		lastWidth, lastHeight = width, height
		UpdateBackdrop()
		BUI.MinimapIconBars.Refresh()
	end)

	Events:Register('PLAYER_ENTERING_WORLD', 'MinimapDeferred', function()
		if not ModuleOn() then return end
		PositionAllIndicators()
		UpdateBackdrop()
	end)
	Events:Register('EDIT_MODE_LAYOUTS_UPDATED', 'MinimapEditMode', PositionAllIndicators)
	EditModeManagerFrame:HookScript('OnHide', PositionAllIndicators)

	Events:Register('DISPLAY_SIZE_CHANGED', 'MinimapResolution', Minimap.ApplyPosition)

	local farmHud = _G.FarmHud
	if farmHud then
		farmHud:HookScript('OnShow', function()
			if not ModuleOn() then return end
			if backdropFrame then backdropFrame:Hide() end
			WoWMinimap:SetMaskTexture('Textures\\MinimapMask')
		end)
		farmHud:HookScript('OnHide', function()
			if not ModuleOn() then return end
			UpdateBackdrop()
			ApplyShape()
		end)
	end

	if _G.HybridMinimap then return end
	Events:Register('ADDON_LOADED', 'MinimapHybrid', function(_, addon)
		if addon ~= 'Blizzard_HybridMinimap' then return end
		if ModuleOn() then ApplyShape() end
		Events:Unregister('ADDON_LOADED', 'MinimapHybrid')
	end)
end

function Minimap.Initialize()
	HookOnce()
	Enable()
end

Pixel.OnScaleChange('Minimap', function()
	if ModuleOn() then UpdateBackdrop() end
end)
Events:OnLogin('Minimap', Minimap.Initialize, 'minimap')
