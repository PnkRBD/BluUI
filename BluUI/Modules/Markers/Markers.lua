local _, BUI = ...

local Pixel = BUI.Pixel
local Events = BUI.Events
local Anchor = BUI.Anchor
local BUILib = BUI.BUILibClient

local Markers = {}
BUI.Markers = Markers

local WHITE = 'Interface\\Buttons\\WHITE8x8'

-- the game counts the ones on heads and the ones on the floor differently
local MARKS = {
	{ name = 'Skull', raid = 8, world = 8, tint = { 1, 1, 1 } },
	{ name = 'Cross', raid = 7, world = 4, tint = { 1, 0.14, 0.14 } },
	{ name = 'Square', raid = 6, world = 1, tint = { 0, 0.44, 0.87 } },
	{ name = 'Moon', raid = 5, world = 7, tint = { 0.41, 0.8, 0.94 } },
	{ name = 'Triangle', raid = 4, world = 2, tint = { 0.24, 0.88, 0.25 } },
	{ name = 'Diamond', raid = 3, world = 3, tint = { 0.64, 0.19, 0.79 } },
	{ name = 'Circle', raid = 2, world = 6, tint = { 1, 0.49, 0.04 } },
	{ name = 'Star', raid = 1, world = 5, tint = { 1, 1, 0 } },
}

local bar
local marks, controls = {}, {}
local hovered = false

local function Settings()
	return BUI.GetDB().markers
end

local function ShowTip(tile)
	if not Settings().tooltips or not BUI.TooltipSkin.Open(tile, 'ANCHOR_TOP') then return end
	GameTooltip:AddLine(tile.title, 1, 1, 1)
	for _, line in ipairs(tile.lines) do GameTooltip:AddLine(line, 0.7, 0.7, 0.7) end
	GameTooltip:Show()
end

-- a line under every marker that's on the floor
local function UpdateLines()
	for index, mark in ipairs(MARKS) do
		marks[index].line:SetAlphaFromBoolean(IsRaidMarkerActive(mark.world), 1, 0)
	end
end

local function UpdateLinesSoon()
	C_Timer.After(0.2, UpdateLines)
end

local function UpdateLead()
	local allowed = not IsInGroup() or UnitIsGroupLeader('player') or UnitIsGroupAssistant('player')
	local alpha = allowed and 1 or 0.35
	controls.ready:SetAlpha(alpha)
	controls.timer:SetAlpha(alpha)
end

local function IsPlacing()
	return not Settings().locked or BUI.Dragging.HasSample('markers')
end

-- the tiles are secure, so the bar can't come or go in a fight
local function UpdateShown()
	local wanted = IsPlacing() or not Settings().onlyInGroup or IsInGroup()
	bar:SetShown(BUI.IsModuleEnabled('markers') and wanted)
end

local function UpdateShownSoon()
	Events:AfterCombat(UpdateShown, 'Markers.Visibility')
end

local function WantedAlpha()
	local settings = Settings()
	if IsPlacing() then return 1 end
	local alpha = settings.alpha / 100 * BUI.Visibility.GetContextualOpacity('Markers') / 100
	if settings.fadeEnabled and not hovered then alpha = alpha * settings.fadeAlpha / 100 end
	return alpha
end

local function ApplyAlpha(instant)
	local settings = Settings()
	local seconds = settings.fadeEnabled and not instant and settings.fadeDuration or 0
	bar.fader:Stop()
	local current, wanted = bar:GetAlpha(), WantedAlpha()
	if seconds <= 0 or math.abs(current - wanted) < 0.01 then
		bar:SetAlpha(wanted)
		return
	end
	bar.fade:SetFromAlpha(current)
	bar.fade:SetToAlpha(wanted)
	bar.fade:SetDuration(seconds)
	bar.fader:Play()
end

-- a frame later, or going from one tile to the next counts as leaving
local CheckHover = BUI.Dispatcher.New(function()
	if not Settings().fadeEnabled or bar:IsMouseOver() == hovered then return end
	hovered = not hovered
	ApplyAlpha()
end)

local function WatchHover(frame)
	frame:HookScript('OnEnter', CheckHover)
	frame:HookScript('OnLeave', CheckHover)
end

local function DressTile(tile, title, lines)
	Pixel.SetTemplate(tile, 0.07, 0.07, 0.08, 0.92)
	tile:SetHighlightTexture(WHITE)
	tile:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.12)
	tile:SetPushedTexture(WHITE)
	tile:GetPushedTexture():SetVertexColor(1, 1, 1, 0.2)
	tile.title, tile.lines, tile.tooltipKind = title, lines, 'markers'
	tile:SetScript('OnEnter', ShowTip)
	tile:SetScript('OnLeave', GameTooltip_Hide)
	WatchHover(tile)
end

local function AddGlyph(tile, name, red, green, blue)
	tile.glyph = tile:CreateTexture(nil, 'ARTWORK')
	BUILib.Widget.SetGlyph(tile.glyph, BUILib.GetLibMedia(name))
	tile.glyph:SetVertexColor(red, green, blue)
	tile.glyph:SetPoint('CENTER')
end

-- clicks like 'type1' or 'shift-type2', the game reads the macro next to it
local function NewSecureTile(name, macros)
	local tile = CreateFrame('Button', 'BUI_Marker' .. name, bar, 'SecureActionButtonTemplate')
	tile:RegisterForClicks('AnyUp', 'AnyDown')
	for click, macro in pairs(macros) do
		tile:SetAttribute(click, 'macro')
		tile:SetAttribute(click:gsub('type', 'macrotext'), macro)
	end
	tile:SetScript('PostClick', UpdateLinesSoon)
	return tile
end

local function NewMark(mark)
	local tile = NewSecureTile(mark.name, {
		type1 = '/tm ' .. mark.raid,
		['shift-type1'] = '/wm ' .. mark.world,
		['shift-type2'] = '/cwm ' .. mark.world,
	})
	DressTile(tile, _G['BINDING_NAME_RAIDTARGET' .. mark.raid], {
		'Click: mark target',
		'Shift-Click: place world marker',
		'Shift-Right-Click: clear world marker',
	})
	tile.icon = tile:CreateTexture(nil, 'ARTWORK')
	tile.icon:SetTexture('interface\\targetingframe\\ui-raidtargetingicon_' .. mark.raid)
	tile.icon:SetTexCoord(0.09, 0.91, 0.09, 0.91)

	local red, green, blue = unpack(mark.tint)
	tile.line = tile:CreateTexture(nil, 'OVERLAY')
	tile.line:SetColorTexture(red, green, blue, 0.95)
	tile.line:SetAlpha(0)
	return tile
end

local function NewClear()
	local clear = NewSecureTile('Clear', { type1 = '/tm 0', ['shift-type1'] = '/cwm all' })
	DressTile(clear, 'Clear', { 'Click: remove mark from target', 'Shift-Click: clear all world markers' })
	AddGlyph(clear, 'x', 0.92, 0.3, 0.3)
	return clear
end

local function NewReady()
	local ready = CreateFrame('Button', 'BUI_MarkerReadyCheck', bar)
	DressTile(ready, READY_CHECK, { 'Click: start a ready check', 'Requires lead or assist' })
	AddGlyph(ready, 'check', 0.35, 0.85, 0.45)
	ready:SetScript('OnClick', function() DoReadyCheck() end)
	return ready
end

local function StartCountdown(_, button)
	local settings = Settings()
	local seconds = button == 'RightButton' and settings.countdownTime2 or settings.countdownTime
	-- zero stops the one that's running
	if IsShiftKeyDown() then
		C_PartyInfo.DoCountdown(0)
	elseif seconds > 0 then
		C_PartyInfo.DoCountdown(seconds)
	end
end

local function NewTimer()
	local timer = CreateFrame('Button', 'BUI_MarkerCountdown', bar)
	timer:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
	DressTile(timer, 'Countdown', {})
	timer.text = timer:CreateFontString(nil, 'OVERLAY')
	timer.text:SetPoint('CENTER')
	timer:SetScript('OnClick', StartCountdown)
	return timer
end

-- covers the tiles while it's unlocked, or they eat the drag
local function BuildCover()
	local Start, Stop = bar:GetScript('OnDragStart'), bar:GetScript('OnDragStop')
	local cover = CreateFrame('Frame', nil, bar)
	cover:SetAllPoints()
	cover:SetFrameLevel(bar:GetFrameLevel() + 5)
	cover:EnableMouse(true)
	cover:RegisterForDrag('LeftButton')
	cover:SetScript('OnDragStart', function() Start(bar) end)
	cover:SetScript('OnDragStop', function() Stop(bar) end)
	cover:SetScript('OnMouseUp', function(_, button)
		if button == 'RightButton' then Markers.SetLocked(true) end
	end)
	bar.cover = cover
end

local function FitTile(tile, size)
	local edge = Pixel.PixelSize(1)
	tile:SetSize(size, size)
	for _, region in ipairs({ tile:GetHighlightTexture(), tile:GetPushedTexture() }) do
		region:SetPoint('TOPLEFT', edge, -edge)
		region:SetPoint('BOTTOMRIGHT', -edge, edge)
	end
	if tile.icon then
		tile.icon:SetPoint('TOPLEFT', 2 * edge, -2 * edge)
		tile.icon:SetPoint('BOTTOMRIGHT', -2 * edge, 2 * edge)
		tile.line:SetPoint('BOTTOMLEFT', edge, edge)
		tile.line:SetPoint('BOTTOMRIGHT', -edge, edge)
		tile.line:SetHeight(Pixel.PixelSize(2))
	else
		local glyphSize = Pixel.ScaleEven(math.floor(size / 2))
		if tile.glyph then tile.glyph:SetSize(glyphSize, glyphSize) end
	end
end

local function PaintTimer()
	local settings, timer = Settings(), controls.timer
	Pixel.ApplyFont(timer.text, math.max(10, math.floor(settings.iconSize * 0.55)))
	timer.text:SetTextColor(BUILib.Theme.GetAccent())
	timer.text:SetText(settings.countdownTime)
end

local function UpdateTimerTip()
	local settings, lines = Settings(), {}
	-- zero means that button does nothing
	if settings.countdownTime > 0 then table.insert(lines, ('Click: %ds countdown'):format(settings.countdownTime)) end
	if settings.countdownTime2 > 0 then table.insert(lines, ('Right-Click: %ds countdown'):format(settings.countdownTime2)) end
	table.insert(lines, 'Shift-Click: cancel countdown')
	controls.timer.lines = lines
end

local function ShownTiles()
	local shown = CopyTable(marks, true)
	for _, name in ipairs({ 'clear', 'ready', 'timer' }) do
		controls[name]:SetShown(Settings().showControls)
		if Settings().showControls then table.insert(shown, controls[name]) end
	end
	return shown
end

-- matching a wider frame spreads the tiles out, never squeezes them
local function TileGap(count, size, divider)
	local settings = Settings()
	local gap = Pixel.Scale(math.max(1, settings.spacing))
	local width = count * size + (count - 1) * gap + divider
	local wanted = Anchor.GetAnchorWidth(bar, settings) or width
	return gap + math.max(wanted - width, 0) / (count - 1)
end

local function ApplyLayout()
	local settings = Settings()
	Anchor.ApplyPosition(bar, settings)
	PaintTimer()

	local tiles = ShownTiles()
	local size = Pixel.ScaleEven(settings.iconSize)
	local divider = settings.showControls and Pixel.Scale(10) or 0
	local gap = TileGap(#tiles, size, divider)
	local x = 0
	for index, tile in ipairs(tiles) do
		if index == #marks + 1 then
			bar.divider:SetPoint('CENTER', bar, 'LEFT', x + divider / 2, 0)
			x = x + divider
		end
		FitTile(tile, size)
		tile:SetPoint('LEFT', x, 0)
		x = x + size + gap
	end
	bar.divider:SetSize(Pixel.PixelSize(1), size - Pixel.Scale(6))
	bar.divider:SetShown(settings.showControls)
	bar:SetSize(x - gap, size)
end

local function FollowAnchor()
	if InCombatLockdown() or not Anchor.ShouldRefreshOnAnchorChange(Settings()) then return end
	ApplyLayout()
end

local function Build()
	bar = CreateFrame('Frame', 'BUI_MarkerBar', UIParent)
	bar:SetFrameStrata('MEDIUM')
	bar:SetClampedToScreen(true)
	bar:EnableMouse(true)
	WatchHover(bar)
	bar.divider = bar:CreateTexture(nil, 'ARTWORK')
	bar.divider:SetColorTexture(1, 1, 1, 0.14)
	bar.fader = bar:CreateAnimationGroup()
	bar.fader:SetToFinalAlpha(true)
	bar.fade = bar.fader:CreateAnimation('Alpha')
	bar.fade:SetSmoothing('IN_OUT')

	for index, mark in ipairs(MARKS) do marks[index] = NewMark(mark) end
	controls.clear, controls.ready, controls.timer = NewClear(), NewReady(), NewTimer()

	BUI.Dragging.MakeDraggable(bar, {
		skipClickThrough = true,
		showHint = true,
		showUnlockedBg = true,
		isLocked = function() return Settings().locked end,
		onPositionChanged = function() Anchor.SaveDrop(bar, Settings()) end,
	})
	BuildCover()
	BUI.Visibility.Register('Markers', ApplyAlpha, true)
	Anchor.RegisterCallback('Markers', FollowAnchor)
end

local function OnGroupChanged()
	UpdateShownSoon()
	UpdateLead()
	UpdateLines()
end

local function Watch(enabled)
	Events:UnregisterAll('Markers')
	if not enabled then return end
	Events:Register('RAID_TARGET_UPDATE', 'Markers', UpdateLines)
	Events:Register('GROUP_ROSTER_UPDATE', 'Markers', OnGroupChanged)
	Events:Register('PARTY_LEADER_CHANGED', 'Markers', UpdateLead)
	Events:Register('PLAYER_ENTERING_WORLD', 'Markers', OnGroupChanged)
end

function Markers.Refresh()
	local enabled = BUI.IsModuleEnabled('markers')
	if not bar then
		if not enabled then return end
		if InCombatLockdown() then
			Events:AfterCombat(Markers.Refresh, 'Markers.Build')
			return
		end
		Build()
	end

	Watch(enabled)
	if enabled then
		Events:AfterCombat(ApplyLayout, 'Markers.Layout')
		UpdateTimerTip()
		bar:RefreshDragState()
		bar.cover:SetShown(not Settings().locked and not BUI.EditMode.isOpen)
		hovered = Settings().fadeEnabled and bar:IsMouseOver()
		ApplyAlpha(true)
	end
	OnGroupChanged()
end

function Markers.SetLocked(locked)
	Settings().locked = locked
	BUI.NotifyModuleChange('markerLock')
	Markers.Refresh()
end

Events:OnLogin('Markers', Markers.Refresh)
BUI.RegisterModuleControl('markers', Markers.Refresh)
