local _, BUI = ...

local GetTime = GetTime
local HUGE = math.huge

local Scheduler = {}
BUI.Scheduler = Scheduler

local updates, byName = {}, {}
local isLoading = true
local nextDue = HUGE
local wakeTimer
local wakeAt = HUGE

-- only shown for the one frame that has something to run, a timer covers the wait
local pump = CreateFrame('Frame', 'BUI_SchedulerPump')
pump:Hide()

local function Wake()
	wakeTimer = nil
	wakeAt = HUGE
	if nextDue < HUGE and not isLoading then pump:Show() end
end

local function PlanWake()
	nextDue = HUGE
	for _, update in ipairs(updates) do
		if update.active and update.due < nextDue then nextDue = update.due end
	end
	if nextDue == HUGE then return pump:Hide() end
	if nextDue >= wakeAt then return end

	if wakeTimer then wakeTimer:Cancel() end
	wakeAt = nextDue
	wakeTimer = C_Timer.NewTimer(math.max(nextDue - GetTime(), 0), Wake)
end

local function RunDue()
	pump:Hide()
	if isLoading then return end

	local now = GetTime()
	-- counted up front, one that gets added by a callback waits for the next round
	for index = 1, #updates do
		local update = updates[index]
		if update.active and now >= update.due then
			update.due = now + update.interval
			xpcall(update.callback, geterrorhandler())
		end
	end
	PlanWake()
end

local function OnLoadingEvent(_, event)
	local wasLoading = isLoading
	isLoading = event == 'LOADING_SCREEN_ENABLED'
	if isLoading then
		pump:Hide()
	elseif wasLoading and nextDue < HUGE then
		pump:Show()
	end
end

function Scheduler.RegisterUpdate(name, callback, interval, active)
	local update = byName[name]
	if not update then
		update = {}
		byName[name] = update
		table.insert(updates, update)
	end
	update.callback = callback
	update.interval = interval
	update.due = GetTime()
	update.active = active ~= false
	PlanWake()
end

function Scheduler.SetUpdateEnabled(name, enabled)
	local update = byName[name]
	if not update or update.active == enabled then return end
	update.active = enabled
	if enabled then update.due = GetTime() end
	PlanWake()
end

pump:SetScript('OnUpdate', RunDue)
pump:SetScript('OnEvent', OnLoadingEvent)
FrameUtil.RegisterFrameForEvents(pump, { 'LOADING_SCREEN_ENABLED', 'LOADING_SCREEN_DISABLED', 'PLAYER_ENTERING_WORLD' })
