local _, BUI = ...

local Pixel = BUI.Pixel
local Events = BUI.Events

local DamageMeter = BUI.DamageMeter
local Fights, Runs = DamageMeter.Fights, DamageMeter.Runs
local windows, OpenWindows = DamageMeter.windows, DamageMeter.OpenWindows

local MOST_WINDOWS = 90
local BLIZZARD_METER = 'damageMeterEnabled'

local function Settings()
	return BUI.GetDB().damageMeter
end

local function BuildWindow(index)
	local window = DamageMeter.NewWindow(index)
	windows[index] = window
	BUI.Dragging.MakeDraggable(window.frame, {
		wholePixels = true,
		skipClickThrough = true,
		keepPlacement = true,
		isLocked = function() return Settings().locked or window.mirrored end,
		onPositionChanged = function() DamageMeter.Dropped(window) end,
	})
	-- empty space in the window has to pick the right one to drag too
	local frame = window.frame
	window.startDrag, window.stopDrag = frame:GetScript('OnDragStart'), frame:GetScript('OnDragStop')
	window:LetDrag(frame)
	return window
end

local function Draw()
	if not BUI.IsModuleEnabled('damageMeter') then return end
	for _, window in ipairs(windows) do
		if window.frame:IsShown() then window:Draw() end
	end
end

-- the wait is a setting, so no shared dispatcher here
local drawQueued = false

local function RunQueuedDraw()
	drawQueued = false
	Draw()
end

local function QueueDraw()
	if drawQueued then return end
	drawQueued = true
	C_Timer.After(Settings().updateEvery, RunQueuedDraw)
end

local function ShowPresent()
	for _, window in ipairs(OpenWindows()) do window:ShowSpan() end
end

-- a run that just finished stays up on the current ones till the next pull
local function ShowAfterClear()
	local last = Settings().backToLive and Runs.last or nil
	for _, window in ipairs(OpenWindows()) do window:ShowSpan(nil, window:Choice().span == 'current' and last or nil) end
end

local function ClearAll()
	if not DamageMeter.IsTesting() then Runs.Forget() end
	Fights.Clear()
end

function DamageMeter.Clear()
	if not Settings().confirmClear then
		ClearAll()
		return
	end
	BUI.Modals.Confirm({
		title = 'Clear all fights?',
		message = 'The damage meter starts over from nothing.',
		confirmText = 'Clear',
		cancelText = 'Cancel',
		fullscreen = true,
		onConfirm = ClearAll,
	})
end

local SHOWN_WHEN = {
	always = function() return true end,
	combat = function(inFight) return inFight end,
	group = function() return IsInGroup() end,
	instance = function() return (IsInInstance()) end,
}

local function ShowWindows(inFight)
	local settings = Settings()
	local shown = DamageMeter.IsTesting() or SHOWN_WHEN[settings.show](inFight)
	for _, window in ipairs(windows) do window.frame:SetShown(shown and window:IsOpen()) end
	if shown then return end
	for _, window in ipairs(windows) do window:HideBreakdown() end
end

function DamageMeter.UpdateShown()
	ShowWindows(InCombatLockdown())
	Draw()
end
local UpdateShown = DamageMeter.UpdateShown

local CLICKS_THROUGH = {
	never = function() return false end,
	combat = function(inFight) return inFight end,
	always = function() return true end,
}

-- unlocked you're moving it around, so then it keeps the mouse
local function UpdateClicks(inFight)
	local settings = Settings()
	local clickThrough = settings.locked and CLICKS_THROUGH[settings.clickThrough](inFight)
	for _, window in ipairs(windows) do window:LetClicksThrough(clickThrough) end
end

local hideTimer

local function StopHiding()
	if hideTimer then hideTimer:Cancel() end
	hideTimer = nil
end

local clock

local function DrawTimes()
	for _, window in ipairs(windows) do
		if window.frame:IsShown() then window:DrawTime() end
	end
end

local function StopClock()
	if clock then clock:Cancel() end
	clock = nil
end

-- damage comes in uneven, the time can't wait for it. once a second would skip one now and then
local function StartClock()
	StopClock()
	local showsTime = false
	for _, window in ipairs(OpenWindows()) do showsTime = showsTime or window:Settings().showTime end
	if showsTime then clock = C_Timer.NewTicker(0.2, DrawTimes) end
end

local function FightStarted()
	if DamageMeter.IsTesting() then DamageMeter.SetTesting(false) end
	Runs.last = nil
	StartClock()
	StopHiding()
	-- the lockdown isn't on yet when this fires
	ShowWindows(true)
	UpdateClicks(true)
	DamageMeter.LeaveAfterBoss()
	if Settings().backToLive then ShowPresent() end
end

local function FightEnded()
	StopClock()
	QueueDraw()
	UpdateClicks(false)
	local settings = Settings()
	if settings.show ~= 'combat' then return end
	StopHiding()
	hideTimer = C_Timer.NewTimer(settings.stayFor, UpdateShown)
end

local function Swap(one, other, fields)
	for _, field in ipairs(fields) do one[field], other[field] = other[field], one[field] end
end

local function SwapWithNext(window)
	local open = OpenWindows()
	local other = open[tIndexOf(open, window) % #open + 1]
	Swap(window:Choice(), other:Choice(), { 'kind', 'span' })
	Swap(window, other, { 'player', 'scroll', 'past', 'afterBoss' })
	Draw()
	BUI.NotifyModuleChange('damageMeterLists')
end

local function ClosedWindow()
	for _, window in ipairs(windows) do
		if not window:IsOpen() then return window end
	end
end

function DamageMeter.AddWindow(from)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	local closed = ClosedWindow()
	local index = closed and closed.index or #windows + 1
	local choices, like = Settings().windows, from:Choice()
	local choice = choices[index] or { kind = 'damage', span = 'current', width = like.width, height = like.height }
	choices[index] = choice
	choice.shown, choice.slot = true, false
	local window = closed or BuildWindow(index)
	DamageMeter.LinkTo(window, from)
	DamageMeter.Refresh()
	BUI.NotifyModuleChange('damageMeterWindows')
end

function DamageMeter.CloseWindow(window)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	local choice = window:Choice()
	choice.shown, choice.slot = false, false
	DamageMeter.Refresh()
	BUI.NotifyModuleChange('damageMeterWindows')
end

function DamageMeter.ToggleLock()
	local settings = Settings()
	settings.locked = not settings.locked
	DamageMeter.DropStretches()
	UpdateClicks(InCombatLockdown())
	for _, window in ipairs(OpenWindows()) do window:ShowButtons() end
	DamageMeter.Place()
	BUI.NotifyModuleChange('damageMeterLook')
end

local function OpenSettings()
	if not BUI.PageEngine.EnsureLoaded() then return end
	BUI.PageEngine.Show()
	BUI.PageEngine.NavigateToID('damagemeter')
end

local function MenuItems(window)
	local items = {}
	local count = #OpenWindows()
	if count < MOST_WINDOWS then
		table.insert(items, { text = 'Add a window', callback = function() DamageMeter.AddWindow(window) end })
	end
	if window.index > 1 then
		table.insert(items, { text = 'Close this window', callback = function() DamageMeter.CloseWindow(window) end })
	end
	if count > 1 then
		local isLinked = DamageMeter.IsLinked(window)
		table.insert(items, { text = 'Linked', checked = isLinked, callback = function() DamageMeter.ToggleLink(window) end })
		table.insert(items, { text = 'Swap with the next', callback = function() SwapWithNext(window) end })
	end
	table.insert(items, { text = 'Lock in place', checked = Settings().locked, callback = DamageMeter.ToggleLock })
	table.insert(items, { separator = true })
	table.insert(items, { text = 'Settings', callback = OpenSettings })
	return items
end

-- not the cog, that hides with the mouse and takes the menu with it
function DamageMeter.OpenMenu(window)
	BUI.Skinning.ContextMenu(MenuItems(window), {
		anchor = window.header,
		point = 'TOPRIGHT',
		relPt = 'BOTTOMRIGHT',
		offsetY = -Pixel.Scale(2),
		width = Pixel.Scale(170),
		compact = true,
	})
end

-- two meters is one too many, theirs comes back when ours goes off
local function SwapBlizzardMeter()
	local ours = BUI.IsModuleEnabled('damageMeter')
	local account = BUI.db.global
	if ours and C_CVar.GetCVarBool(BLIZZARD_METER) then
		account.blizzardMeterWasOn = true
		C_CVar.SetCVar(BLIZZARD_METER, '0')
	elseif not ours and account.blizzardMeterWasOn then
		account.blizzardMeterWasOn = nil
		C_CVar.SetCVar(BLIZZARD_METER, '1')
	end
end

-- the last pull has to end first, or it starts the new list
local function ClearSoon()
	Events:AfterCombat(C_DamageMeter.ResetAllCombatSessions, 'DamageMeter.Clear')
end

local CLEAR_ON = {
	clearOnKey = { events = { 'CHALLENGE_MODE_START' }, Clear = ClearSoon },
	clearOnFinish = { events = { 'CHALLENGE_MODE_COMPLETED', 'LFG_COMPLETION_REWARD' }, Clear = Runs.Finish },
	clearOnGroup = { events = { 'GROUP_JOINED' }, Clear = ClearSoon },
}

local function WatchClears()
	local settings = Settings()
	for key, moment in pairs(CLEAR_ON) do
		if settings[key] then
			for _, event in ipairs(moment.events) do Events:Register(event, 'DamageMeter', moment.Clear) end
		end
	end
end

local function Watch()
	Events:UnregisterAll('DamageMeter')
	Events:Register('DAMAGE_METER_COMBAT_SESSION_UPDATED', 'DamageMeter', QueueDraw)
	Events:Register('DAMAGE_METER_CURRENT_SESSION_UPDATED', 'DamageMeter', QueueDraw)
	Events:Register('DAMAGE_METER_RESET', 'DamageMeter', ShowAfterClear)
	Events:Register('PLAYER_REGEN_DISABLED', 'DamageMeter', FightStarted)
	-- names and death times open up once the fight is over
	Events:Register('PLAYER_REGEN_ENABLED', 'DamageMeter', FightEnded)
	WatchClears()
	DamageMeter.WatchSwitches()

	local show = Settings().show
	if show == 'group' then Events:Register('GROUP_ROSTER_UPDATE', 'DamageMeter', UpdateShown) end
	if show == 'instance' then Events:Register('PLAYER_ENTERING_WORLD', 'DamageMeter', UpdateShown) end
	Pixel.OnScaleChange('DamageMeter', DamageMeter.Refresh)
end

local function TurnOff()
	if DamageMeter.IsTesting() then DamageMeter.SetTesting(false) end
	StopClock()
	StopHiding()
	Events:UnregisterAll('DamageMeter')
	Pixel.OnScaleChange('DamageMeter', nil)
	for _, window in ipairs(windows) do window.frame:Hide() end
end

function DamageMeter.Refresh()
	local enabled = BUI.IsModuleEnabled('damageMeter')
	DamageMeter.Themes.LeaveGone()
	-- theirs throws errors if we switch it mid-fight
	Events:AfterCombat(SwapBlizzardMeter, 'DamageMeter.Blizzard')
	if not enabled then
		TurnOff()
		return
	end

	for index = #windows + 1, #Settings().windows do BuildWindow(index) end
	Watch()
	StopHiding()
	StopClock()
	if InCombatLockdown() then StartClock() end
	ShowWindows(InCombatLockdown())
	for _, window in ipairs(OpenWindows()) do window:Style() end
	UpdateClicks(InCombatLockdown())
	DamageMeter.WatchChat()
	DamageMeter.Place()
	DamageMeter.SwitchForRole()
	Draw()
end

Events:OnLogin('DamageMeter', DamageMeter.Refresh)
BUI.RegisterModuleControl('damageMeter', DamageMeter.Refresh)
