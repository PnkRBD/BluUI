local _, BUI = ...

local Pixel = BUI.Pixel
local Skin = BUI.Skinning
local Dragging = BUI.Dragging
local PlaceOnPixels = BUI.Anchor.PlaceOnPixels

local BLIZZARD_CONTAINERS = { MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer }
local EVENT_KEY = 'Skinning.XPBar'
local BACKGROUND_SHADE = 0.05
local RENOWN_COLOR = { r = 0, g = 0.68, b = 0.94 }
local PARAGON_COLOR = { r = 0, g = 0.75, b = 0.44 }
local EDGE_POINTS = {
	TOP = { 'TOPLEFT', 'TOPRIGHT' }, BOTTOM = { 'BOTTOMLEFT', 'BOTTOMRIGHT' },
	LEFT = { 'TOPLEFT', 'BOTTOMLEFT' }, RIGHT = { 'TOPRIGHT', 'BOTTOMRIGHT' },
}

local context = Skin.Define('experiencebar', {
	name = 'Experience Bar',
	description = 'Replaces the Blizzard status tracking bars with a minimal dark bar. Supports edge anchoring and free drag positioning.',
	icon = 'Interface\\Icons\\Achievement_Level_80',
})

local barFrame, xpBar, restedBar, reputationBar, bars
local xpText, reputationText, statTicker
local stats = {}

local session = { online = 0, login = 0, gained = 0 }
local lastXP, lastMax = 0, 0
local levelSeconds, levelReadAt
local isPlayedMuted = false

-- we ask for the played time at login, nobody wants that in chat
local DisplayTimePlayed = ChatFrameUtil.DisplayTimePlayed
function ChatFrameUtil.DisplayTimePlayed(...)
	if isPlayedMuted then
		isPlayedMuted = false
		return
	end
	return DisplayTimePlayed(...)
end

local function Settings()
	return BUI.GetDB().skinning.experiencebarSettings
end

local function IsAtMaxLevel()
	return GameRulesUtil.IsPlayerAtEffectiveMaxLevel()
end

local function IsPlacing()
	local settings = Settings()
	return settings.position == 'FREE' and not settings.locked
end

local function IsVertical()
	local position = Settings().position
	return position == 'LEFT' or position == 'RIGHT'
end

local function SetThickness(region, size)
	if IsVertical() then
		region:SetWidth(size)
	else
		region:SetHeight(size)
	end
end

-- a pixel around the outside and one between the bars
local function FrameThickness(count, size)
	return count * size + (count + 1) * Pixel.PixelSize(1)
end

local function PlaceFrame()
	local settings = Settings()
	local position = settings.position
	barFrame:ClearAllPoints()

	if position == 'FREE' then
		barFrame:SetWidth(settings.barWidth)
		PlaceOnPixels(barFrame, 'CENTER', UIParent, 'CENTER', settings.posX, settings.posY)
	elseif settings.fullWidth or IsVertical() then
		for _, point in ipairs(EDGE_POINTS[position]) do barFrame:SetPoint(point, UIParent, point) end
	else
		barFrame:SetWidth(settings.barWidth)
		PlaceOnPixels(barFrame, position, UIParent, position, 0, 0)
	end
	Dragging.SetLocked(barFrame, not IsPlacing())
end

local function SessionTime()
	if session.login == 0 then return 0 end
	return session.online + time() - session.login
end

local function SaveSession()
	local character = BUI.db.char
	character.xpSessionOnline = SessionTime()
	character.xpSessionGained = session.gained
end

local function StartSession()
	if session.login > 0 then return end
	session.login = time()
	local character = BUI.db.char
	if character.xpSessionOnline then
		session.online = character.xpSessionOnline
		session.gained = character.xpSessionGained
	end
	lastXP, lastMax = UnitXP('player'), UnitXPMax('player')
	SaveSession()
	isPlayedMuted = true
	RequestTimePlayed()
end

local function ClearSession()
	session.online, session.login, session.gained = 0, time(), 0
	SaveSession()
end

local function ShortNumber(number)
	if number >= 1e6 then return ('%.2fM'):format(number / 1e6) end
	if number >= 1e4 then return ('%.1fK'):format(number / 1e3) end
	return ('%d'):format(number)
end

local function ShortTime(seconds)
	if seconds < 60 then return ('%ds'):format(seconds) end
	local minutes = math.floor(seconds / 60)
	if minutes < 60 then return ('%dm'):format(minutes) end
	local hours = math.floor(minutes / 60)
	minutes = minutes - hours * 60
	if minutes > 0 then return ('%dh %dm'):format(hours, minutes) end
	return ('%dh'):format(hours)
end

local function LevelProgress()
	return UnitXP('player'), math.max(1, UnitXPMax('player')), GetXPExhaustion() or 0
end

local function HideStats()
	for _, label in pairs(stats) do label:Hide() end
end

local function UpdateStats()
	if IsAtMaxLevel() then
		HideStats()
		return
	end

	local current, needed, rested = LevelProgress()
	local levelTime = levelSeconds and ShortTime(levelSeconds + GetTime() - levelReadAt) or '...'
	stats.timeLevel:SetFormattedText('Time this level: %s', levelTime)

	local sessionTime = SessionTime()
	stats.timeSession:SetFormattedText('Time this session: %s', ShortTime(sessionTime))

	local remaining = needed - current
	if sessionTime > 120 and session.gained > 0 and remaining > 0 then
		local perHour = session.gained / sessionTime * 3600
		stats.levelingIn:SetFormattedText('Leveling in: %s (%s remaining | %s XP/Hour)',
			ShortTime(remaining / perHour * 3600), ShortNumber(remaining), ShortNumber(perHour))
	else
		stats.levelingIn:SetText('Leveling in: --')
	end

	local restedPercent = math.floor(rested / needed * 100)
	local restedText = restedPercent > 0 and ('|cff4488ff%d%%|r'):format(restedPercent) or '0%'
	stats.completed:SetFormattedText('Completed: |cff00ff80%d%%|r - Rested: %s', math.floor(current / needed * 100), restedText)
	for _, label in pairs(stats) do label:Show() end
end

local function UpdateXP()
	local isLeveling = not IsAtMaxLevel()
	xpBar:SetShown(isLeveling)
	if not isLeveling then
		restedBar:Hide()
		xpText:SetText('')
		return
	end

	local current, needed, rested = LevelProgress()
	xpBar:SetMinMaxValues(0, needed)
	xpBar:SetValue(current)

	local restedText = ''
	local showsRested = rested > 0 and Settings().showRestedXP
	restedBar:SetShown(showsRested)
	if showsRested then
		restedBar:SetMinMaxValues(0, needed)
		restedBar:SetValue(math.min(current + rested, needed))
		restedText = (' (|cff4488ff%.1f%% rested|r)'):format(math.floor(rested / needed * 1000 + 0.5) / 10)
	end
	xpText:SetFormattedText('Lv %d   %s / %s (%s)   %d%%%s',
		UnitLevel('player'), ShortNumber(current), ShortNumber(needed),
		ShortNumber(needed - current), math.floor(current / needed * 100), restedText)
end

local function ParagonProgress(factionID, name)
	if not C_Reputation.IsFactionParagonForCurrentPlayer(factionID) then return end
	local value, threshold, _, hasReward = C_Reputation.GetFactionParagonInfo(factionID)
	if threshold <= 0 then return end
	local label = name .. '  Paragon' .. (hasReward and ' |cff00ff00Reward!|r' or '')
	return 0, threshold, value % threshold, label, PARAGON_COLOR
end

-- low end, high end, where you are, and a label and color when it isn't a plain faction
local function ReputationProgress(data)
	local factionID, name = data.factionID, data.name
	local renown = C_Reputation.IsMajorFaction(factionID) and C_MajorFactions.GetMajorFactionData(factionID)
	local renownLabel = renown and ('%s  Renown %d'):format(name, renown.renownLevel)
	if renown and renown.renownLevelThreshold > 0 then
		return 0, renown.renownLevelThreshold, renown.renownReputationEarned, renownLabel, RENOWN_COLOR
	end
	local low, high, current, label, color = ParagonProgress(factionID, name)
	if high then return low, high, current, label, color end
	if renown then return 0, 1, 1, renownLabel .. '  (Max)', RENOWN_COLOR end

	local friend = C_GossipInfo.GetFriendshipReputation(factionID)
	if friend.friendshipFactionID > 0 then
		if (friend.nextThreshold or 0) > 0 then return friend.reactionThreshold, friend.nextThreshold, friend.standing end
		return 0, 1, 1, name .. '  (Max)'
	end
	return data.currentReactionThreshold, data.nextReactionThreshold, data.currentStanding
end

local function UpdateReputation()
	local data = C_Reputation.GetWatchedFactionData()
	reputationBar:SetShown(data ~= nil)
	if not data then
		reputationText:SetText('')
		return
	end

	local low, high, current, label, color = ReputationProgress(data)
	local range = math.max(1, high - low)
	local value = math.clamp(current - low, 0, range)
	reputationBar:SetMinMaxValues(0, range)
	reputationBar:SetValue(value)

	color = color or FACTION_BAR_COLORS[data.reaction]
	reputationBar:SetStatusBarColor(color.r, color.g, color.b)
	reputationText:SetFormattedText('%s  %s / %s  (%d%%)',
		label or data.name, ShortNumber(value), ShortNumber(range), math.floor(value / range * 100))
end

local function UpdateAll()
	UpdateXP()
	UpdateReputation()
end

local function PlaceStat(label, relativeTo, side, isAbove, x, gap)
	local near, far = isAbove and 'BOTTOM' or 'TOP', isAbove and 'TOP' or 'BOTTOM'
	label:SetJustifyH(side)
	label:SetPoint(near .. side, relativeTo, far .. side, Pixel.Scale(x), Pixel.Scale(isAbove and gap or -gap))
end

local function PlaceStatsBeside(position)
	local isLeft = position == 'LEFT'
	stats.timeLevel:SetJustifyH('LEFT')
	stats.timeLevel:SetPoint(isLeft and 'TOPLEFT' or 'TOPRIGHT', barFrame, isLeft and 'TOPRIGHT' or 'TOPLEFT', Pixel.Scale(isLeft and 6 or -6), Pixel.Scale(-6))
	PlaceStat(stats.timeSession, stats.timeLevel, 'LEFT', false, 0, 4)
	PlaceStat(stats.levelingIn, stats.timeSession, 'LEFT', false, 0, 4)
	PlaceStat(stats.completed, stats.levelingIn, 'LEFT', false, 0, 4)
end

local function PlaceStats()
	for _, label in pairs(stats) do label:ClearAllPoints() end
	local position = Settings().position
	if IsVertical() then return PlaceStatsBeside(position) end

	local isAbove = position ~= 'TOP'
	PlaceStat(stats.timeLevel, barFrame, 'LEFT', isAbove, 8, 6)
	PlaceStat(stats.timeSession, barFrame, 'RIGHT', isAbove, -8, 6)
	if position == 'FREE' then
		PlaceStat(stats.levelingIn, barFrame, 'LEFT', false, 8, 6)
		PlaceStat(stats.completed, barFrame, 'RIGHT', false, -8, 6)
	else
		PlaceStat(stats.levelingIn, stats.timeLevel, 'LEFT', isAbove, 0, 4)
		PlaceStat(stats.completed, stats.timeSession, 'RIGHT', isAbove, 0, 4)
	end
end

local function PlaceFirst(bar)
	local edge = Pixel.PixelSize(1)
	bar:SetPoint('TOPLEFT', barFrame, 'TOPLEFT', edge, -edge)
	if IsVertical() then
		bar:SetPoint('BOTTOMLEFT', barFrame, 'BOTTOMLEFT', edge, edge)
	else
		bar:SetPoint('TOPRIGHT', barFrame, 'TOPRIGHT', -edge, -edge)
	end
end

local function PlaceAfter(bar, previous)
	local edge = Pixel.PixelSize(1)
	if IsVertical() then
		bar:SetPoint('TOPLEFT', previous, 'TOPRIGHT', edge, 0)
		bar:SetPoint('BOTTOMLEFT', previous, 'BOTTOMRIGHT', edge, 0)
	else
		bar:SetPoint('TOPLEFT', previous, 'BOTTOMLEFT', 0, -edge)
		bar:SetPoint('TOPRIGHT', previous, 'BOTTOMRIGHT', 0, -edge)
	end
end

local function PlaceDivider(divider, isShown)
	divider:SetShown(isShown)
	if not isShown then return end
	divider:ClearAllPoints()
	divider:SetPoint('TOPLEFT', reputationBar, 'TOPLEFT')
	divider:SetPoint(IsVertical() and 'BOTTOMLEFT' or 'TOPRIGHT', reputationBar)
	divider:SetSize(0, 0)
	SetThickness(divider, Pixel.PixelSize(1))
end

local function PlaceBars()
	local isLeveling = not IsAtMaxLevel()
	local hasReputation = C_Reputation.GetWatchedFactionData() ~= nil
	local height = Settings().barHeight
	for _, bar in ipairs(bars) do
		bar:ClearAllPoints()
		bar:SetOrientation(IsVertical() and 'VERTICAL' or 'HORIZONTAL')
		SetThickness(bar, height)
	end

	if isLeveling then
		PlaceFirst(xpBar)
		restedBar:SetAllPoints(xpBar)
	end
	if hasReputation and isLeveling then
		PlaceAfter(reputationBar, xpBar)
	elseif hasReputation then
		PlaceFirst(reputationBar)
	end
	PlaceDivider(reputationBar.divider, hasReputation and isLeveling)

	local hasBars = isLeveling or hasReputation
	if hasBars or IsPlacing() then SetThickness(barFrame, FrameThickness(isLeveling and hasReputation and 2 or 1, height)) end
	barFrame:SetShown(hasBars or IsPlacing())
	PlaceStats()
end

local function ApplySettings()
	if not context.Enabled() then return end
	local settings = Settings()
	local xpColor, restedColor = settings.xpColor, settings.restedColor
	xpBar:SetStatusBarColor(xpColor[1], xpColor[2], xpColor[3], 0.85)
	restedBar:SetStatusBarColor(restedColor[1], restedColor[2], restedColor[3], 0.5)
	for _, background in ipairs({ barFrame.background, reputationBar.background }) do
		background:SetColorTexture(BACKGROUND_SHADE, BACKGROUND_SHADE, BACKGROUND_SHADE, settings.bgOpacity / 100)
	end

	Pixel.ApplyFont(xpText, settings.fontSize, nil, 'OUTLINE')
	Pixel.ApplyFont(reputationText, settings.fontSize, nil, 'OUTLINE')
	for _, label in pairs(stats) do Pixel.ApplyFont(label, math.max(settings.fontSize, 10), nil, 'OUTLINE') end

	PlaceFrame()
	PlaceBars()
	UpdateAll()
end

Skin.ExperienceBar = { Settings = Settings, Place = PlaceFrame, Refresh = ApplySettings }

local function OnEnter()
	local settings = Settings()
	for _, bar in ipairs(bars) do SetThickness(bar, settings.hoverHeight) end
	if not IsVertical() then
		xpText:Show()
		reputationText:Show()
	end

	local count = (xpBar:IsShown() and 1 or 0) + (reputationBar:IsShown() and 1 or 0)
	if count > 0 then
		local thickness = FrameThickness(count, settings.hoverHeight)
		local grown = thickness - barFrame:GetHeight()
		SetThickness(barFrame, thickness)
		-- the top edge stays put, it grows downwards
		if settings.position == 'FREE' then
			barFrame:ClearAllPoints()
			PlaceOnPixels(barFrame, 'CENTER', UIParent, 'CENTER', settings.posX, settings.posY - grown / 2)
		end
	end
	UpdateStats()
	statTicker:Show()
end

local function HideHover()
	xpText:Hide()
	reputationText:Hide()
	HideStats()
	statTicker:Hide()
end

local function OnLeave()
	HideHover()
	PlaceBars()
	PlaceFrame()
end

local function OnRightClick()
	if IsPlacing() then
		Settings().locked = true
		ApplySettings()
	elseif CharacterFrame:IsShown() then
		ToggleCharacter('ReputationFrame', true)
	end
end

local function OnDragged(x, y)
	local settings = Settings()
	if not settings.centerH then settings.posX = x end
	settings.posY = y
end

local function NewBar(level)
	local bar = CreateFrame('StatusBar', nil, barFrame)
	bar:SetStatusBarTexture(BUI.C.FALLBACK_TEXTURE)
	bar:SetFrameLevel(barFrame:GetFrameLevel() + level)
	bar:Hide()
	return bar
end

local function BarText(bar)
	local text = bar:CreateFontString(nil, 'OVERLAY')
	text:SetPoint('CENTER')
	text:SetTextColor(1, 1, 1, 1)
	text:Hide()
	return text
end

local function BuildBars()
	restedBar, xpBar, reputationBar = NewBar(1), NewBar(2), NewBar(2)
	bars = { restedBar, xpBar, reputationBar }
	reputationBar.background = reputationBar:CreateTexture(nil, 'BACKGROUND')
	reputationBar.background:SetAllPoints()
	reputationBar.divider = reputationBar:CreateTexture(nil, 'OVERLAY')
	reputationBar.divider:SetColorTexture(0, 0, 0, 1)
	xpText, reputationText = BarText(xpBar), BarText(reputationBar)
end

local function BuildStats()
	for _, key in ipairs({ 'timeLevel', 'timeSession', 'levelingIn', 'completed' }) do
		stats[key] = barFrame:CreateFontString(nil, 'OVERLAY')
		stats[key]:SetTextColor(1, 1, 1, 0.9)
		stats[key]:Hide()
	end

	local sinceTick = 0
	statTicker = CreateFrame('Frame')
	statTicker:Hide()
	statTicker:SetScript('OnUpdate', function(_, elapsed)
		sinceTick = sinceTick + elapsed
		if sinceTick < 0.5 then return end
		sinceTick = 0
		UpdateStats()
	end)
end

local function BuildFrame()
	local edge = Pixel.PixelSize(1)
	barFrame = CreateFrame('Frame', 'BUI_ExperienceBar', UIParent)
	barFrame:SetHeight(FrameThickness(1, Settings().barHeight))
	barFrame:SetFrameStrata('MEDIUM')
	barFrame:SetFrameLevel(5)
	barFrame.background = barFrame:CreateTexture(nil, 'BACKGROUND')
	barFrame.background:SetPoint('TOPLEFT', edge, -edge)
	barFrame.background:SetPoint('BOTTOMRIGHT', -edge, edge)
	Pixel.ApplyBorder(barFrame, 1, 0, 0, 0, 1)
	BuildBars()
	BuildStats()

	barFrame:EnableMouse(true)
	barFrame:SetScript('OnEnter', OnEnter)
	barFrame:SetScript('OnLeave', OnLeave)
	Dragging.MakeDraggable(barFrame, {
		isLocked = function() return not IsPlacing() end,
		onPositionChanged = OnDragged,
		lockHorizontal = function() return Settings().centerH end,
		getLockedX = function() return 0 end,
		onRightClick = OnRightClick,
		showHint = true,
		showUnlockedBg = true,
		hintText = 'Drag to Reposition | Right-Click to Lock',
		skipClickThrough = true,
	})
	BUI.SecureRelay.Attach(barFrame, {
		button = 'RightButton',
		forward = 'OnMouseUp',
		action = function()
			if not IsPlacing() then return 'click', CharacterMicroButton end
		end,
	})
	barFrame:Hide()
end

local function CountXP()
	local xp = UnitXP('player')
	local gained = xp - lastXP
	-- it starts over at 0 after a level
	if gained < 0 then gained = gained + lastMax end
	if gained > 0 then
		session.gained = session.gained + gained
		SaveSession()
	end
	lastXP, lastMax = xp, UnitXPMax('player')
end

local function SetLevelTime(seconds)
	levelSeconds, levelReadAt = seconds, GetTime()
end

local RefreshFaction = BUI.Dispatcher.New(function()
	if not context.Enabled() then return end
	PlaceBars()
	PlaceFrame()
	UpdateAll()
end)

local EVENTS = {
	UPDATE_EXHAUSTION = nop,
	-- only a reload carries the session on
	PLAYER_ENTERING_WORLD = function(isInitialLogin)
		StartSession()
		if isInitialLogin then ClearSession() end
		PlaceBars()
	end,
	PLAYER_LEVEL_UP = function()
		SetLevelTime(0)
		lastMax = UnitXPMax('player')
	end,
	PLAYER_LOGOUT = SaveSession,
	TIME_PLAYED_MSG = function(_, levelTime) SetLevelTime(levelTime) end,
}

local function ThenUpdate(run)
	return context.Guard(function(_, ...)
		run(...)
		UpdateAll()
	end)
end

local function Enable()
	if not barFrame then
		BuildFrame()
		for event, run in pairs(EVENTS) do BUI.Events:Register(event, EVENT_KEY, ThenUpdate(run)) end
		BUI.Events:Register('UPDATE_FACTION', EVENT_KEY, RefreshFaction)
		BUI.Events:RegisterUnit('PLAYER_XP_UPDATE', 'player', EVENT_KEY, ThenUpdate(CountXP))
	end
	StartSession()
	ApplySettings()
end

-- our own SetAlpha lands here too
local function HoldAlpha(frame, alpha)
	if alpha == 0 or frame._buiReasserting then return end
	frame._buiReasserting = true
	frame:SetAlpha(0)
	frame._buiReasserting = nil
end

local function WatchAlpha(frame)
	context.Hook(frame, 'SetAlpha', HoldAlpha)
end

context.Window('StatusTrackingBarManager', { install = WatchAlpha, enable = Enable, show = Skin.SuppressBlizzardFrame })
context.Window('MainStatusTrackingBarContainer', { install = WatchAlpha, show = Skin.SuppressBlizzardFrame })
context.Window('SecondaryStatusTrackingBarContainer', { install = WatchAlpha, show = Skin.SuppressBlizzardFrame })

context.OnDisable(function()
	if not barFrame then return end
	barFrame:Hide()
	HideHover()
	Skin.RestoreBlizzardFrame(StatusTrackingBarManager)
	StatusTrackingBarManager:UpdateBarsShown()
	for _, frame in ipairs(BLIZZARD_CONTAINERS) do
		Skin.RestoreBlizzardFrame(frame)
		frame:ApplySystemAnchor()
	end
end)

local function Setting(label, key, apply, extra)
	local option = extra or {}
	option.label = label
	option.get = function() return Settings()[key] end
	option.set = function(value)
		Settings()[key] = value
		if apply then apply(value) end
	end
	return option
end

local function ColorSetting(label, key)
	return {
		kind = 'swatch', label = label,
		get = function()
			local color = Settings()[key]
			return color[1], color[2], color[3], 1
		end,
		set = function(red, green, blue)
			Settings()[key] = { red, green, blue }
			ApplySettings()
		end,
	}
end

local function CenterHorizontally(value)
	if value then Settings().posX = 0 end
	if barFrame then barFrame:RefreshDragState() end
	ApplySettings()
end

context.info.settings = {
	Setting('Position', 'position', ApplySettings, { entries = {
		{ value = 'BOTTOM', text = 'Bottom Edge' },
		{ value = 'TOP', text = 'Top Edge' },
		{ value = 'LEFT', text = 'Left Edge' },
		{ value = 'RIGHT', text = 'Right Edge' },
		{ value = 'FREE', text = 'Free Position' },
	} }),
	Setting('Full width on the top or bottom edge', 'fullWidth', ApplySettings),
	Setting('Center horizontally when free', 'centerH', CenterHorizontally),
	Setting('Locked when free', 'locked', ApplySettings),
	Setting('Bar height', 'barHeight', ApplySettings, { separator = true, min = 2, max = 24, step = 1 }),
	Setting('Hover height', 'hoverHeight', nil, { min = 10, max = 40, step = 1 }),
	Setting('Font size', 'fontSize', ApplySettings, { min = 6, max = 18, step = 1 }),
	Setting('Bar width', 'barWidth', ApplySettings, { min = 500, max = 1500, step = 1 }),
	ColorSetting('XP bar color', 'xpColor'),
	Setting('Show rested XP', 'showRestedXP', ApplySettings),
	ColorSetting('Rested XP color', 'restedColor'),
	Setting('Background opacity', 'bgOpacity', ApplySettings, { min = 0, max = 100, step = 1 }),
}
