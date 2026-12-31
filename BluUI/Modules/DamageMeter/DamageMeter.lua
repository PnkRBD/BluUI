local _, BUI = ...

local Pixel = BUI.Pixel
local Events = BUI.Events

local DamageMeter = BUI.DamageMeter
local Fights, Runs = DamageMeter.Fights, DamageMeter.Runs
local windows, OpenWindows = DamageMeter.windows, DamageMeter.OpenWindows

DamageMeter.MOST_WINDOWS = 90
local NEW_KINDS = { 'damage', 'healing', 'taken', 'interrupts', 'deaths', 'dispels', 'avoidable', 'absorbs' }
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
		isLocked = function() return Settings().locked end,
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
	Fights.StartSharing()
	for _, window in ipairs(windows) do
		if window.frame:IsShown() then window:Draw() end
	end
	Fights.StopSharing()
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
	local settings = Settings()
	for _, window in ipairs(OpenWindows()) do
		if settings.liveFights then window.past = nil end
		if settings.liveSpells then window:ShowPlayers() else window:Draw() end
	end
end

-- a run that just finished stays up till the next pull, overall is empty by then too
local function ShowAfterClear()
	local last = Settings().backToLive and Runs.last or nil
	for _, window in ipairs(OpenWindows()) do window:ShowSpan(nil, last) end
end

-- the fight you died in, till you're fighting again
local diedIn

-- everybody died and somebody already pulls again. that starts from nothing, so yours stays up
local function KeepFight()
	for index, fight in ipairs(Fights.Past()) do
		if index > 1 and fight.id == diedIn then
			diedIn = nil
			for _, window in ipairs(OpenWindows()) do
				if window:Span() == 'current' then window.past = fight end
			end
		end
	end
end

local function FightChanged()
	if diedIn then KeepFight() end
	QueueDraw()
end

local function RememberFight()
	if not UnitIsDeadOrGhost('player') then return end
	local settings, newest = Settings(), Fights.Past()[1]
	-- with these off nothing would bring the live one back
	local comesBack = settings.backToLive and settings.liveFights
	-- you can die without a fight, like off a cliff
	if newest and comesBack then diedIn = newest.id end
end

local function MeterCleared()
	diedIn = nil
	Runs.ForgetPulls()
	ShowAfterClear()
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
	diedIn = nil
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
	RememberFight()
	QueueDraw()
	UpdateClicks(false)
	local settings = Settings()
	if settings.clearOnFinish then Runs.FightEnded() end
	if settings.show ~= 'combat' then return end
	StopHiding()
	hideTimer = C_Timer.NewTimer(settings.stayFor, UpdateShown)
end

local function Swap(one, other, fields)
	for _, field in ipairs(fields) do one[field], other[field] = other[field], one[field] end
end

function DamageMeter.SwapWindows(window, other)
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

-- a new one starts on a list you can't see yet
local function UnusedKind()
	local used = {}
	for _, window in ipairs(OpenWindows()) do used[window:Choice().kind] = true end
	for _, kind in ipairs(NEW_KINDS) do
		if not used[kind] then return kind end
	end
	return NEW_KINDS[1]
end

local function OpenNext(from)
	local closed = ClosedWindow()
	local index = closed and closed.index or #windows + 1
	local choices, like = Settings().windows, from:Choice()
	local choice = choices[index] or { kind = UnusedKind(), span = 'current' }
	choices[index] = choice
	Mixin(choice, { shown = true, slot = false, width = like.width, height = like.height })
	return closed or BuildWindow(index)
end

function DamageMeter.AddWindow(from)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	DamageMeter.LinkTo(OpenNext(from), from)
	DamageMeter.Refresh()
	BUI.NotifyModuleChange('damageMeterWindows')
end

-- edit mode knows them by number, so what they hang on trades along
local function TradeLinks(key, otherKey)
	local links = BUI.GetDB().editMode.links
	links[key], links[otherKey] = links[otherKey], links[key]
	for _, link in pairs(links) do
		if link.to == key then
			link.to = otherKey
		elseif link.to == otherKey then
			link.to = key
		end
	end
end

-- there's always a first one, so to close that the next one takes its place
local function TradePlaces(window)
	local choices, other = Settings().windows, OpenWindows()[2]
	choices[window.index], choices[other.index] = choices[other.index], choices[window.index]
	Swap(window, other, { 'player', 'scroll', 'past', 'afterBoss' })
	TradeLinks('damageMeter.' .. window.index, 'damageMeter.' .. other.index)
	DamageMeter.ForgetSides()
	return other
end

local function Close(window)
	if window.index == 1 then window = TradePlaces(window) end
	local choice = window:Choice()
	choice.shown, choice.slot = false, false
end

function DamageMeter.CloseWindow(window)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	Close(window)
	DamageMeter.Refresh()
	BUI.NotifyModuleChange('damageMeterWindows')
end

-- the linked ones first, then loose ones, then new ones. too many and the last ones close
local function GatherWindows(window, count)
	local block = DamageMeter.Block(window)
	local first = block[1]
	while #block > count do
		Close(block[#block])
		-- closing the very first one hands its place to another
		if not first:IsOpen() then first = windows[1] end
		block = DamageMeter.Block(first)
	end
	for _, rows in ipairs(DamageMeter.Blocks()) do
		local isLoose = #rows == 1 and #rows[1] == 1 and not tContains(block, rows[1][1])
		if isLoose and #block < count then table.insert(block, rows[1][1]) end
	end
	while #block < count do table.insert(block, OpenNext(first)) end
	return block
end

-- like { 1, 2 }, one on top and two below it
function DamageMeter.UseLayout(window, counts)
	DamageMeter.DropStretches()
	DamageMeter.SaveSpots()
	local total = 0
	for _, count in ipairs(counts) do total = total + count end
	local rows = DamageMeter.Rows(window)
	local spot = DamageMeter.Edges(rows)
	spot.gaps = rows[1][1]:Choice().gaps
	local block = GatherWindows(window, total)
	DamageMeter.LinkAs(block, counts, spot)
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
	Events:Register('DAMAGE_METER_CURRENT_SESSION_UPDATED', 'DamageMeter', FightChanged)
	Events:Register('DAMAGE_METER_RESET', 'DamageMeter', MeterCleared)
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
	DamageMeter.GiveRows()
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
	-- the chat's look they have is from before, and a profile you left gets its colors taken out. Place reads it again
	for _, window in ipairs(windows) do window.chatLook = nil end
	for _, window in ipairs(OpenWindows()) do window:Style() end
	UpdateClicks(InCombatLockdown())
	DamageMeter.WatchChat()
	DamageMeter.Place()
	DamageMeter.SwitchForRole()
	Draw()
end

-- not the saved runs, those are your character's. mirrored is about your chat, so that stays too
function DamageMeter.CopyFrom(name)
	local isMirrored = Settings().followChat == 'mirror'
	DamageMeter.DropStretches()
	DamageMeter.ForgetSides()
	BUI.ImportParts.CopyFrom(name, 'damageMeter')
	if isMirrored then Settings().followChat = 'mirror' end
	DamageMeter.Refresh()
end

Events:OnLogin('DamageMeter', DamageMeter.Refresh)
BUI.RegisterModuleControl('damageMeter', DamageMeter.Refresh)
