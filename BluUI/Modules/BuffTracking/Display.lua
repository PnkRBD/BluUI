local _, BUI = ...

local Anchor = BUI.Anchor
local Dragging = BUI.Dragging
local Events = BUI.Events
local Pixel = BUI.Pixel
local Scheduler = BUI.Scheduler

local Display = {}
BUI.BuffTracking.Display = Display

local STACK_COLORS = { 'stack1Color', 'stack2Color', 'stack3Color' }
local STACKS_TOKEN = '[stacks]'
-- how far each layer sits over the tracker, what Blizzard draws goes in between
local SPLIT_LEVELS = { own = 1, drawn = 5, top = 20 }
local BORDER_LINES = 4
local NUMBER_SPOTS = { LEFT = 4, CENTER = 0, RIGHT = -4 }
-- how full it looks while you drag it
local SAMPLE_SHARE = 0.6

-- what you can pick, on the page and in edit mode
Display.NUMBER_PLACES = {
	{ value = 'NONE', text = 'No number' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Middle' },
	{ value = 'RIGHT', text = 'Right' },
}

local trackers = {}
-- the ones that can be a bar, in the order they were made
local barTrackers = {}
local inCombat = false
local watching = false

function Display.GetTracker(settingsKey) return trackers[settingsKey] end

-- what 'Class bars' is when you anchor something to it. nothing on a character or spec without one
function Display.BarFrame()
	for _, tracker in ipairs(barTrackers) do
		if tracker.IsBar() then return tracker.frame end
	end
end
function Display.IsInCombat() return inCombat end

function Display.PlayAlert(settings)
	BUI.PlaySoundByName(settings.sound)
	if not settings.tts then return end
	BUI.TTS.Speak(settings.ttsText:match('%S') and settings.ttsText or settings.customText)
end

-- a few alerts have no playSound switch, those always play
function Display.Announce(settings)
	if settings.playSound ~= false then Display.PlayAlert(settings) end
end

local function IsLive(tracker)
	return tracker.IsPlacing() or (tracker.GetSettings().enabled and tracker.IsActive())
end

local UpdateAll = BUI.Dispatcher.New(function()
	for _, tracker in pairs(trackers) do
		if not tracker.selfDriven and IsLive(tracker) then tracker.Update() end
	end
end)

Display.RecheckAllActive = BUI.Dispatcher.New(function()
	for _, tracker in pairs(trackers) do tracker.RecheckActive() end
end)

function Display.RefreshAll()
	for _, tracker in pairs(trackers) do tracker.Refresh() end
end

local function AnyLive()
	for _, tracker in pairs(trackers) do
		if not tracker.selfDriven and IsLive(tracker) then return true end
	end
	return false
end

-- the busy events only run while something is on
local function WatchLive()
	local wanted = AnyLive()
	if wanted == watching then return end
	watching = wanted
	if not wanted then return Events:UnregisterAll('BuffTrackingLive') end

	Events:RegisterUnit('UNIT_AURA', 'player', 'BuffTrackingLive', UpdateAll)
	Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', 'player', 'BuffTrackingLive', UpdateAll)
	Events:Register('SPELL_UPDATE_CHARGES', 'BuffTrackingLive', UpdateAll)
end

local function OnCombat(event)
	inCombat = event == 'PLAYER_REGEN_DISABLED' or (event == 'PLAYER_ENTERING_WORLD' and UnitAffectingCombat('player'))
	WatchLive()
	UpdateAll()
end

function Display.Opacity()
	return BUI.Visibility.GetContextualOpacity('BuffTracking') / 100
end

local function UpdateOpacity()
	local opacity = Display.Opacity()
	for _, tracker in pairs(trackers) do tracker.frame:SetAlpha(opacity) end
end

local function Start()
	Events:Register('PLAYER_REGEN_DISABLED', 'BuffTrackingDisplay', OnCombat)
	Events:Register('PLAYER_REGEN_ENABLED', 'BuffTrackingDisplay', OnCombat)
	-- a reload mid fight never sends the combat event
	Events:Register('PLAYER_ENTERING_WORLD', 'BuffTrackingDisplay', OnCombat)
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'BuffTrackingDisplay', Display.RecheckAllActive)
	Events:Register('PLAYER_TALENT_UPDATE', 'BuffTrackingDisplay', Display.RecheckAllActive)
	Events:Register('TRAIT_CONFIG_UPDATED', 'BuffTrackingDisplay', Display.RecheckAllActive)
	BUI.Visibility.Register('BuffTracking', UpdateOpacity, true)
end

local function TrackerFrame(name)
	local frame = CreateFrame('Frame', name, UIParent)
	frame:SetFrameStrata('MEDIUM')
	frame:SetFrameLevel(10)
	frame:SetClampedToScreen(true)

	frame.shade = frame:CreateTexture(nil, 'BACKGROUND', nil, -8)
	frame.shade:SetAllPoints()
	BUI.Tools.SetColorTex(frame.shade, 0, 0, 0, 0.3)

	frame.hint = frame:CreateFontString(nil, 'OVERLAY')
	Pixel.ApplyFont(frame.hint, 10, BUI.GetGlobalFont(), 'OUTLINE')
	frame.hint:SetPoint('BOTTOM', frame, 'TOP', 0, Pixel.Scale(2))
	frame.hint:SetText('Drag to Reposition | Right-Click to Lock')
	return frame
end

-- the frame, dragging, anchoring and the slow tick every tracker needs
-- the caller adds Style (after a settings change), Repaint and Update
function Display.NewTracker(config)
	local key = config.settingsKey
	local frame = TrackerFrame(config.frameName)
	local tracker = { frame = frame, selfDriven = config.selfDriven }

	local function GetSettings() return BUI.GetDB()[key] end
	tracker.GetSettings = GetSettings

	function tracker.IsActive()
		return not config.isActive or config.isActive()
	end

	function tracker.IsPlacing()
		return GetSettings().showAnchor or Dragging.HasSample(key)
	end

	local function SetDragging(unlocked)
		frame.shade:SetShown(unlocked)
		frame.hint:SetShown(unlocked)
		if not unlocked then return Dragging.DisableAnchorDrag(frame) end

		Dragging.EnableAnchorDrag(frame, {
			isCentered = function()
				local settings = GetSettings()
				return settings.centerHorizontally and (not frame._isAnchored or Anchor.CentersOnAnchor(settings))
			end,
			onSave = function() Anchor.SaveDrop(frame, GetSettings()) end,
			onRightClick = function()
				GetSettings().showAnchor = false
				SetDragging(false)
				tracker.RecheckActive()
				BUI.NotifyModuleChange(key)
			end,
		})
	end

	function tracker.RecheckActive()
		Scheduler.SetUpdateEnabled(config.frameName, GetSettings().enabled and tracker.IsActive())
		WatchLive()
		tracker.Repaint()
	end

	function tracker.Refresh()
		tracker.Style()
		Anchor.ApplyPosition(frame, GetSettings())
		-- edit mode moves them with its own boxes
		SetDragging(GetSettings().showAnchor and not BUI.EditMode.isOpen)
		tracker.RecheckActive()
	end

	Anchor.Follow('BuffTracking.' .. key, function()
		local settings = GetSettings()
		return (settings.enabled or settings.showAnchor) and frame
	end, GetSettings, function()
		if not GetSettings().matchAnchorWidth then return end
		tracker.Style()
		tracker.Update()
	end)

	-- self driven ones call Update themselves, they only tick when they ask for it
	if config.interval or not config.selfDriven then
		Scheduler.RegisterUpdate(config.frameName, function() tracker.Update() end, config.interval or 1, false)
	end

	if not next(trackers) then Start() end
	trackers[key] = tracker
	return tracker
end

local function StackBar(frame)
	local bar = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
	bar.empty = bar:CreateTexture(nil, 'BACKGROUND')
	bar.fill = bar:CreateTexture(nil, 'ARTWORK')
	return bar
end

-- where a bar starts and how wide it is. matched ones split the room they get, down to the pixel
local function BarSlot(settings, index, count, matchedWidth)
	if not matchedWidth then
		return Pixel.Scale((index - 1) * (settings.barWidth + settings.barSpacing)), Pixel.Scale(settings.barWidth)
	end
	local gap = Pixel.Scale(settings.barSpacing)
	local share = (matchedWidth + gap) / count
	local left = Pixel.Snap((index - 1) * share)
	return left, Pixel.Snap(index * share) - gap - left
end

local function StyleBar(bar, settings, left, width)
	local thickness, border, empty = settings.borderThickness, settings.borderColor, settings.emptyColor
	local inset = Pixel.Scale(thickness)

	bar.fill:SetTexture(BUI.GetGlobalTexture())
	bar:SetSize(width, Pixel.Scale(settings.barHeight))
	bar:ClearAllPoints()
	bar:SetPoint('LEFT', left, 0)
	for _, texture in ipairs({ bar.empty, bar.fill }) do
		texture:SetPoint('TOPLEFT', inset, -inset)
		texture:SetPoint('BOTTOMRIGHT', -inset, inset)
	end

	if thickness > 0 then
		Pixel.ApplyBorder(bar, thickness, border.r, border.g, border.b, border.a)
	else
		Pixel.HideBorder(bar)
	end
	BUI.Tools.SetColorTex(bar.empty, empty.r, empty.g, empty.b, empty.a)
end

local function StackColor(settings, stacks)
	if not settings.colorByStacks then return settings.filledColor end
	return settings[STACK_COLORS[stacks] or 'stack3Color']
end

local function PaintBars(bars, settings, stacks)
	local color = StackColor(settings, stacks)
	for index, bar in ipairs(bars) do
		bar.fill:SetVertexColor(color.r, color.g, color.b, color.a)
		bar.fill:SetShown(index <= stacks)
		bar.empty:SetShown(index > stacks)
	end
end

-- one bar cut into stacks by lines, the first four lines are the border
local function SplitBar(parent, level)
	local bar = CreateFrame('Frame', nil, parent)
	bar:SetFrameLevel(level)
	bar.empty = bar:CreateTexture(nil, 'BACKGROUND')
	bar.fill = CreateFrame('StatusBar', nil, bar)
	bar.fill:SetFrameLevel(level + 1)
	bar.top = CreateFrame('Frame', nil, bar)
	bar.top:SetAllPoints()
	bar.top:SetFrameLevel(level + SPLIT_LEVELS.top)
	bar.number = bar.top:CreateFontString(nil, 'OVERLAY')
	bar.lines = {}
	return bar
end

local function Line(bar, index)
	bar.lines[index] = bar.lines[index] or bar.top:CreateTexture(nil, 'ARTWORK')
	return bar.lines[index]
end

local function PlaceLine(bar, index, left, top, width, height)
	local line = Line(bar, index)
	line:SetPoint('TOPLEFT', left, -top)
	line:SetSize(width, height)
end

-- Scale rounds down, a line of one would be gone on some screens
local function SplitEdges(settings)
	local thickness = settings.borderThickness
	return thickness > 0 and Pixel.PixelSize(thickness) or 0, Pixel.ClampBorder(settings.barSpacing)
end

local function PlaceSplitBar(bar, settings, stacks, width, height)
	local edge, gap = SplitEdges(settings)
	local inside, tall = width - edge * 2, height - edge * 2
	for _, region in ipairs({ bar.empty, bar.fill }) do
		region:SetPoint('TOPLEFT', edge, -edge)
		region:SetPoint('BOTTOMRIGHT', -edge, edge)
	end

	PlaceLine(bar, 1, 0, 0, width, edge)
	PlaceLine(bar, 2, 0, height - edge, width, edge)
	PlaceLine(bar, 3, 0, edge, edge, tall)
	PlaceLine(bar, 4, width - edge, edge, edge, tall)

	local room = BUI.Round(Pixel.ToPixels(inside))
	for stack = 1, stacks - 1 do
		local even = BUI.Round(stack * (room + gap) / stacks) - gap
		-- the fill ends between two pixels most of the time, the line has to hide that
		local fillEnd = room * stack / stacks
		local left = math.clamp(even, math.ceil(fillEnd) - gap, math.floor(fillEnd))
		PlaceLine(bar, BORDER_LINES + stack, edge + Pixel.FromPixels(left), edge, Pixel.FromPixels(gap), tall)
	end
end

local function PaintSplitBar(bar, settings, stacks, isWhole)
	local filled, empty, border = settings.filledColor, settings.emptyColor, settings.borderColor
	bar.fill:SetStatusBarTexture(BUI.GetGlobalTexture())
	bar.fill:SetStatusBarColor(filled.r, filled.g, filled.b, filled.a)
	BUI.Tools.SetColorTex(bar.empty, empty.r, empty.g, empty.b, empty.a)
	bar.empty:SetShown(isWhole)
	for index, line in ipairs(bar.lines) do
		local isWanted = index > BORDER_LINES or settings.borderThickness > 0
		BUI.Tools.SetColorTex(line, border.r, border.g, border.b, border.a)
		line:SetShown(isWhole and isWanted and index < BORDER_LINES + stacks)
	end

	local spot, ink = NUMBER_SPOTS[settings.numberSpot], settings.numberColor
	bar.number:SetAlpha(spot and 1 or 0)
	Pixel.ApplyFont(bar.number, settings.numberSize, BUI.GetModuleFont(settings), BUI.GetFontOutline())
	bar.number:SetTextColor(ink.r, ink.g, ink.b, ink.a)
	bar.number:ClearAllPoints()
	if spot then bar.number:SetPoint(settings.numberSpot, spot, 0) end
end

function Display.StyleText(text, settings)
	local color = settings.textColor
	Pixel.ApplyFont(text, settings.textSize, BUI.GetModuleFont(settings), BUI.GetFontOutline())
	text:SetTextColor(color.r, color.g, color.b, 1)
end

-- 'AiS' counts as 'AiS 2', '[stacks] left' as '2 left'
local function CountFormat(label)
	local escaped = label:gsub('%%', '%%%%')
	local start, stop = escaped:lower():find(STACKS_TOKEN, 1, true)
	if start then return escaped:sub(1, start - 1) .. '%d' .. escaped:sub(stop + 1) end
	return escaped == '' and '%d' or escaped .. ' %d'
end

-- Blizzard draws this one, so it keeps working when we're not allowed to read the buff
local function AuraText(tracker, config, text)
	local Engine = BUI.AuraEngine
	local Sync = config.counted and Engine.SyncAuraStackDriver or Engine.SyncAuraTextDriver
	local driver = Engine.NewAuraDriver(tracker.frame, config.unit, config.filter)
	local stamp, width, height, countFormat
	local aura = {}

	local function StyleButton(label)
		local settings = tracker.GetSettings()
		Display.StyleText(label, settings)
		if not config.counted then label:SetText(settings.customText) end
	end

	function aura.Style(settings)
		local color = settings.textColor
		stamp = table.concat({
			settings.customText, settings.textSize, BUI.GetModuleFont(settings), BUI.GetFontOutline(),
			('%.2f:%.2f:%.2f'):format(color.r, color.g, color.b),
		}, '|')
		height = settings.textSize * 2
		width = height
		if not config.counted then return end

		countFormat = CountFormat(settings.customText)
		Display.StyleText(text, settings)
		text:SetText(countFormat:format(8))
		width = math.max(height, text:GetStringWidth() + Pixel.Scale(10))
	end

	function aura.Show()
		Sync(driver, true, config.spells, stamp, width, height, StyleButton, countFormat)
	end

	function aura.Hide() Sync(driver, false) end

	return aura
end

local function ColorStamp(color)
	return ('%.2f:%.2f:%.2f:%.2f'):format(color.r, color.g, color.b, color.a)
end

-- ours is the empty bar, Blizzard fills one on top of it. that one hangs on to ours so it still
-- gets resized when we can't touch it
local function AuraBar(tracker, config)
	local Engine = BUI.AuraEngine
	local frame = tracker.frame
	local level = frame:GetFrameLevel()
	local driver = Engine.NewAuraDriver(frame, config.unit, config.filter)
	local own = SplitBar(frame, level + SPLIT_LEVELS.own)
	own:SetAllPoints()
	local stamp, stacks
	local bar = {}

	local function NewDrawn(button)
		return SplitBar(button, level + SPLIT_LEVELS.drawn)
	end

	local function StyleDrawn(drawn)
		local settings = tracker.GetSettings()
		drawn:SetAllPoints(own)
		drawn.empty:SetAllPoints(own.empty)
		drawn.fill:SetAllPoints(own.fill)
		for index, line in ipairs(own.lines) do Line(drawn, index):SetAllPoints(line) end
		PaintSplitBar(drawn, settings, stacks, settings.hideWhenEmpty)
	end

	function bar.Layout(settings)
		stacks = config.maxStacks()
		local edge, gap = SplitEdges(settings)
		local blocks = stacks * Pixel.Scale(settings.barWidth) + (stacks - 1) * Pixel.FromPixels(gap)
		local width = Anchor.GetAnchorWidth(frame, settings) or blocks + edge * 2
		local height = Pixel.Scale(settings.barHeight)
		frame:SetSize(width, height)
		PlaceSplitBar(own, settings, stacks, width, height)
		PaintSplitBar(own, settings, stacks, true)

		local placing = tracker.IsPlacing()
		local sample = placing and math.floor(stacks * SAMPLE_SHARE) or 0
		own.fill:SetMinMaxValues(0, stacks)
		own.fill:SetValue(sample)
		own.number:SetText(placing and sample or '')
		stamp = table.concat({
			stacks, tostring(settings.hideWhenEmpty), settings.borderThickness, settings.barSpacing, BUI.GetGlobalTexture(),
			settings.numberSpot, settings.numberSize, BUI.GetModuleFont(settings), BUI.GetFontOutline(),
			ColorStamp(settings.filledColor), ColorStamp(settings.emptyColor), ColorStamp(settings.borderColor), ColorStamp(settings.numberColor),
		}, '|')
	end

	function bar.Show(settings)
		local placing = tracker.IsPlacing()
		own:SetShown(placing or not settings.hideWhenEmpty)
		local width, height = frame:GetSize()
		Engine.SyncAuraBarDriver(driver, not placing, config.spells, stamp, width, height, StyleDrawn, NewDrawn, stacks)
	end

	function bar.Hide()
		own:Hide()
		Engine.SyncAuraBarDriver(driver, false)
	end

	return bar
end

-- bars       how many stack bars, leave it out for a text alert
-- maxStacks  gives the most stacks there can be, adds one bar split in that many
-- counted    the text shows the stack count
-- spells     buffs Blizzard can draw the text for
-- unit       who has them, you if you leave it out
-- quiet      the caller plays the sound
function Display.CreateTracker(config)
	local tracker = Display.NewTracker(config)
	local frame = tracker.frame
	local text = frame:CreateFontString(nil, 'OVERLAY')
	tracker.text = text
	text:SetPoint('CENTER')
	local aura = config.spells and AuraText(tracker, config, text)
	local splitBar = config.maxStacks and AuraBar(tracker, config)
	local bars = {}
	for index = 1, config.bars or 0 do bars[index] = StackBar(frame) end
	local canBeBar = splitBar ~= nil or #bars > 0
	local wasBar = false

	-- 'aura', 'split' or 'own', nil after a settings change
	local layout
	-- nil while hidden
	local lastStacks

	local function Hide()
		if aura then aura.Hide() end
		if splitBar then splitBar.Hide() end
		frame:Hide()
		lastStacks = nil
	end

	local function AnnounceNew(settings, stacks)
		if stacks > 0 and not lastStacks and not tracker.IsPlacing() then Display.Announce(settings) end
		lastStacks = stacks > 0 and stacks or nil
	end

	local function ShowAura(settings, stacks)
		frame:SetShown(settings.showText ~= false)
		if layout ~= 'aura' then
			layout = 'aura'
			frame:SnapSize(settings.textSize * 2)
			text:Hide()
		end
		AnnounceNew(settings, stacks)
	end

	local function LayOutSplit(settings)
		if layout == 'split' then return end
		layout = 'split'
		text:Hide()
		splitBar.Layout(settings)
	end

	local function ShowSplitBar(settings, stacks)
		frame:Show()
		LayOutSplit(settings)
		splitBar.Show(settings)
		AnnounceNew(settings, stacks)
	end

	local function StyleOwn(settings, asBars)
		layout = 'own'
		text:SetShown(not asBars)
		local matchedWidth = Anchor.GetAnchorWidth(frame, settings)
		for index, bar in ipairs(bars) do
			bar:SetShown(asBars)
			StyleBar(bar, settings, BarSlot(settings, index, #bars, matchedWidth))
		end
		if asBars then
			local width = matchedWidth or Pixel.Scale(#bars * settings.barWidth + (#bars - 1) * settings.barSpacing)
			frame:SetSize(width, Pixel.Scale(settings.barHeight))
		else
			Display.StyleText(text, settings)
			frame:SnapSize(settings.textSize * 2)
		end
	end

	local function TextFor(settings, stacks)
		if config.counted then return CountFormat(settings.customText):format(stacks) end
		local shown = config.getText and config.getText(settings, stacks)
		if shown and shown ~= '' then return shown end
		return settings.customText or stacks
	end

	local function PaintOwn(settings, stacks)
		if stacks > 0 and not lastStacks and not config.quiet and not tracker.IsPlacing() then Display.Announce(settings) end
		lastStacks = stacks

		local asBars = #bars > 0 and settings.displayMode == 'BARS'
		if layout ~= 'own' then StyleOwn(settings, asBars) end
		if asBars then return PaintBars(bars, settings, stacks) end

		local color = settings.colorByStacks and stacks > 0 and StackColor(settings, stacks) or settings.textColor
		text:SetText(TextFor(settings, stacks))
		text:SetTextColor(color.r, color.g, color.b, 1)
	end

	local function StaysHidden(settings, stacks)
		return stacks == 0 and (#bars == 0 or settings.hideWhenEmpty)
	end

	local function AsBar(settings)
		return canBeBar and settings.displayMode == 'BARS'
	end

	-- a bar keeps its size while it's away, so what hangs on it stays where it is
	local function PutAway(settings)
		Hide()
		if not AsBar(settings) then return end
		if splitBar then return LayOutSplit(settings) end
		if layout ~= 'own' then StyleOwn(settings, true) end
	end

	-- shown or not, it's the class bar of the character you're on
	function tracker.IsBar()
		local settings = tracker.GetSettings()
		return settings.enabled and tracker.IsActive() and AsBar(settings)
	end

	-- what hangs on 'Class bars' goes to another frame when this one starts or stops being it
	local function TellFollowers()
		local isBar = tracker.IsBar()
		if isBar == wasBar then return end
		wasBar = isBar
		Anchor.OnAnchorSizeChanged()
	end

	function tracker.Update()
		if not IsLive(tracker) then return Hide() end

		local settings = tracker.GetSettings()
		local placing = tracker.IsPlacing()
		local stacks = config.getStacks()
		if settings.showOnlyInCombat and not inCombat and not placing then return PutAway(settings) end

		local asSplit = splitBar and settings.displayMode == 'BARS'
		if aura and (placing or asSplit) then aura.Hide() end
		if asSplit then return ShowSplitBar(settings, stacks) end
		if splitBar then splitBar.Hide() end
		if aura and not placing then
			aura.Show()
			return ShowAura(settings, stacks)
		end
		if not placing and StaysHidden(settings, stacks) then return PutAway(settings) end

		frame:SetShown(placing or settings.showText ~= false)
		if stacks ~= lastStacks or layout ~= 'own' then PaintOwn(settings, stacks) end
	end

	-- for text that changes while the stacks don't
	function tracker.MarkDirty()
		layout = nil
	end

	function tracker.Style()
		layout = nil
		if aura then aura.Style(tracker.GetSettings()) end
	end

	function tracker.Repaint()
		if config.onRecheck then config.onRecheck() end
		-- talents change how many stacks there are
		if splitBar then layout = nil end
		tracker.Update()
		if canBeBar then TellFollowers() end
	end

	if canBeBar then table.insert(barTrackers, tracker) end
	return tracker
end
