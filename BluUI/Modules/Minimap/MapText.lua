local _, BUI = ...

local Minimap = BUI.Minimap
local Pixel = BUI.Pixel
local WoWMinimap = _G.Minimap

local TEXT_INSET = 5
local SAMPLE_DIFFICULTY = 'M+10'
local GOLD = { 1, 0.82, 0 }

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

Minimap.TEXT_BOX_HEIGHT = 16

local clockTimer
local placingBanner = false

local function Settings()
	return BUI.GetDB().interface
end

local function NewText(name)
	local frame = CreateFrame('Frame', name, WoWMinimap)
	frame.text = frame:CreateFontString(nil, 'OVERLAY')
	frame:Hide()
	return frame
end

local clock = NewText('BUI_MinimapClock')
local zone = NewText('BUI_MinimapZone')
local difficulty = NewText('BUI_MinimapDifficulty')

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

-- offsets count in the frame's own scale, so a big icon would drift without the divide
local function PlaceOnMap(frame, key, side)
	local settings = Settings()
	local scale = frame:GetScale()
	local anchor = settings[key .. 'Anchor']
	local anchorSide, insetX, insetY = Minimap.TextSpot(anchor)
	local point = anchor:gsub(anchorSide, side or anchorSide)
	frame:ClearAllPoints()
	local x, y = Pixel.Scale(settings[key .. 'X'] + insetX), Pixel.Scale(settings[key .. 'Y'] + insetY)
	frame:SetPoint(point, WoWMinimap, anchor, x / scale, y / scale)
	return side or anchorSide
end

local function PaintText(frame, key, side)
	local settings = Settings()
	side = PlaceOnMap(frame, key, side)
	frame:SetHeight(Pixel.Scale(Minimap.TEXT_BOX_HEIGHT))
	frame:SetFrameLevel(WoWMinimap:GetFrameLevel() + 10)
	Pixel.ApplyFont(frame.text, settings[key .. 'Size'], BUI.GetFontByName(settings[key .. 'Font']))
	frame.text:ClearAllPoints()
	frame.text:SetPoint(side, frame, side)
	frame.text:SetJustifyH(side)
end

local function Write(frame, text)
	frame.text:SetText(text)
	frame:SetWidth(frame.text:GetStringWidth() + 4)
end

local function ClockText()
	local settings = Settings()
	local hour, minute
	if settings.minimapClockServer then
		hour, minute = GetGameTime()
	else
		hour, minute = tonumber(date('%H')), tonumber(date('%M'))
	end

	if settings.minimapClock24h then return ('%02d:%02d'):format(hour, minute) end
	return ('%d:%02d%s'):format((hour + 11) % 12 + 1, minute, hour >= 12 and 'pm' or 'am')
end

local function TickClock()
	local text = ClockText()
	-- sized for all eights, or it shuffles around every minute
	Write(clock, (text:gsub('%d', '8')))
	clock.text:SetText(text)
	clockTimer = C_Timer.NewTimer(60 - tonumber(date('%S')), TickClock)
end

function Minimap.RefreshClock()
	local settings = Settings()
	local shown = Minimap.IsLive() and settings.minimapClock
	clock:SetShown(shown)
	if clockTimer then clockTimer:Cancel() end
	if not shown then return end

	local color = settings.minimapClockColor
	PaintText(clock, 'minimapClock')
	clock.text:SetTextColor(color.r, color.g, color.b)
	TickClock()
end

local function UpdateZone()
	local settings = Settings()
	Write(zone, GetMinimapZoneText())
	if settings.minimapZoneColorCustom then
		local color = settings.minimapZoneColor
		zone.text:SetTextColor(color.r, color.g, color.b)
	else
		zone.text:SetTextColor(unpack(ZONE_COLORS[C_PvP.GetZonePVPInfo()] or GOLD))
	end
end
zone:SetScript('OnEvent', UpdateZone)

function Minimap.RefreshZoneText()
	local shown = Minimap.IsLive() and Settings().minimapZone
	zone:SetShown(shown)
	if not shown then return zone:UnregisterAllEvents() end

	PaintText(zone, 'minimapZone')
	UpdateZone()
	FrameUtil.RegisterFrameForEvents(zone, ZONE_EVENTS)
end

local function DifficultyLetter(difficultyID)
	if DIFFICULTY_LETTERS[difficultyID] then return DIFFICULTY_LETTERS[difficultyID] end

	local _, _, isHeroic, isChallengeMode = GetDifficultyInfo(difficultyID)
	if isChallengeMode then return 'M+' end
	return isHeroic and 'H' or 'N'
end

local function DifficultyLabel()
	local _, instanceType, difficultyID, _, maxPlayers = GetInstanceInfo()
	if instanceType == 'none' or difficultyID == 0 then return nil end

	local letter = DifficultyLetter(difficultyID)
	if difficultyID == 8 then
		local level = C_ChallengeMode.GetActiveKeystoneInfo()
		return level > 0 and letter .. level or letter, letter
	end
	return maxPlayers > 5 and letter .. maxPlayers or letter, letter
end

local function UpdateDifficulty()
	local label, letter = DifficultyLabel()
	difficulty:SetShown(label ~= nil)
	if not label then return end

	Write(difficulty, label)
	difficulty.text:SetTextColor(unpack(LETTER_COLORS[letter] or GOLD))
end
difficulty:SetScript('OnEvent', UpdateDifficulty)

-- for the preview, there's nothing to show in town
function Minimap.DifficultySample()
	local label, letter = DifficultyLabel()
	if not label then label, letter = SAMPLE_DIFFICULTY, 'M+' end
	return label, LETTER_COLORS[letter] or GOLD
end

-- dragged past the middle it grows the other way
function Minimap.DifficultySide()
	local settings = Settings()
	local side, insetX = Minimap.TextSpot(settings.minimapDifficultyAnchor)
	if side == 'RIGHT' and Pixel.Scale(settings.minimapDifficultyX + insetX) < -WoWMinimap:GetWidth() / 2 then return 'LEFT' end
	return side
end

local function PlaceBanner()
	if not Minimap.IsLive() then return end

	local banner = _G.MinimapCluster.InstanceDifficulty
	local settings = Settings()
	placingBanner = true
	if settings.minimapHideDifficulty or settings.minimapDifficultyStyle ~= 'icon' then
		Minimap.Park(banner)
	else
		banner:SetParent(WoWMinimap)
		banner:SetScale(settings.minimapDifficultyIconScale / 100)
		banner:SetAlpha(1)
		PlaceOnMap(banner, 'minimapDifficultyIcon')
		banner:SetFrameLevel(WoWMinimap:GetFrameLevel() + 5)
		banner:Show()
	end
	placingBanner = false
end

-- Edit Mode likes to move it back
function Minimap.WatchBanner()
	local banner = _G.MinimapCluster.InstanceDifficulty
	local function Reassert()
		if not placingBanner then PlaceBanner() end
	end
	hooksecurefunc(banner, 'SetPoint', Reassert)
	hooksecurefunc(banner, 'SetScale', Reassert)
end

function Minimap.RefreshDifficulty()
	local settings = Settings()
	local letters = Minimap.IsLive() and not settings.minimapHideDifficulty and settings.minimapDifficultyStyle ~= 'icon'
	PlaceBanner()
	if not letters then
		difficulty:Hide()
		return difficulty:UnregisterAllEvents()
	end

	PaintText(difficulty, 'minimapDifficulty', Minimap.DifficultySide())
	UpdateDifficulty()
	FrameUtil.RegisterFrameForEvents(difficulty, DIFFICULTY_EVENTS)
end
