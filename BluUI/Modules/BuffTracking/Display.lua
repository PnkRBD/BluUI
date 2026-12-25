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

local trackers = {}
local inCombat = false
local watching = false

function Display.GetTracker(settingsKey) return trackers[settingsKey] end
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
	local settings = tracker.GetSettings()
	return settings.showAnchor or (settings.enabled and tracker.IsActive())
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
		SetDragging(GetSettings().showAnchor)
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

local function StyleText(text, settings)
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
	local driver = Engine.NewAuraDriver(tracker.frame)
	local stamp, width, height, countFormat
	local aura = {}

	local function StyleButton(label)
		local settings = tracker.GetSettings()
		StyleText(label, settings)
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
		StyleText(text, settings)
		text:SetText(countFormat:format(8))
		width = math.max(height, text:GetStringWidth() + Pixel.Scale(10))
	end

	function aura.Show()
		Sync(driver, true, config.spells, stamp, width, height, StyleButton, countFormat)
	end

	function aura.Hide() Sync(driver, false) end

	return aura
end

-- bars     how many stack bars, leave it out for a text alert
-- counted  the text shows the stack count
-- spells   buffs Blizzard can draw the text for
-- quiet    the caller plays the sound
function Display.CreateTracker(config)
	local tracker = Display.NewTracker(config)
	local frame = tracker.frame
	local text = frame:CreateFontString(nil, 'OVERLAY')
	text:SetPoint('CENTER')
	local aura = config.spells and AuraText(tracker, config, text)
	local bars = {}
	for index = 1, config.bars or 0 do bars[index] = StackBar(frame) end

	-- 'aura' or 'own', nil after a settings change
	local layout
	-- nil while hidden
	local lastStacks

	local function Hide()
		if aura then aura.Hide() end
		frame:Hide()
		lastStacks = nil
	end

	local function ShowAura(settings, stacks)
		frame:SetShown(settings.showText ~= false)
		if layout ~= 'aura' then
			layout = 'aura'
			frame:SnapSize(settings.textSize * 2)
			text:Hide()
		end
		if stacks > 0 and not lastStacks then Display.Announce(settings) end
		lastStacks = stacks > 0 and stacks or nil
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
			StyleText(text, settings)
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
		if stacks > 0 and not lastStacks and not config.quiet then Display.Announce(settings) end
		lastStacks = stacks

		local asBars = #bars > 0 and settings.displayMode == 'BARS'
		if layout ~= 'own' then StyleOwn(settings, asBars) end
		if asBars then return PaintBars(bars, settings, stacks) end

		local color = settings.colorByStacks and stacks > 0 and StackColor(settings, stacks) or settings.textColor
		text:SetText(TextFor(settings, stacks))
		text:SetTextColor(color.r, color.g, color.b, 1)
	end

	local function StaysHidden(settings, stacks)
		if #bars == 0 then return stacks == 0 end
		return (settings.showOnlyInCombat and not inCombat) or (settings.hideWhenEmpty and stacks == 0)
	end

	function tracker.Update()
		if not IsLive(tracker) then return Hide() end

		local settings = tracker.GetSettings()
		local placing = settings.showAnchor
		local stacks = config.getStacks()
		if aura and placing then aura.Hide() end
		if aura and not placing then
			aura.Show()
			return ShowAura(settings, stacks)
		end
		if not placing and StaysHidden(settings, stacks) then return Hide() end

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
		tracker.Update()
	end

	return tracker
end
