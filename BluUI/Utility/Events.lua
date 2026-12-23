local _, BUI = ...

local pairs, next, xpcall = pairs, next, xpcall

local Events = {}
BUI.Events = Events

local TALENT_EVENTS = {
	'ACTIVE_TALENT_GROUP_CHANGED', 'TRAIT_CONFIG_CREATED', 'TRAIT_CONFIG_UPDATED',
	'PLAYER_TALENT_UPDATE', 'PLAYER_PVP_TALENT_UPDATE', 'WAR_MODE_STATUS_UPDATE',
}
local TALENT_WAIT = 3
local SETTLE_DELAY = 0.35
local DRAIN_MILLISECONDS = 1

local isProfiling = C_CVar.GetCVarBool('scriptProfile')
local eventFrame = CreateFrame('Frame')
local always, once = {}, {}

local function RunAll(callbacks, ...)
	for _, callback in pairs(callbacks) do xpcall(callback, geterrorhandler(), ...) end
end

local function Add(list, event, key, callback)
	list[event] = list[event] or {}
	list[event][key] = callback
	eventFrame:RegisterEvent(event)
end

local function Remove(list, event, key)
	local callbacks = list[event]
	if not callbacks then return end
	callbacks[key] = nil
	if not next(callbacks) then list[event] = nil end
end

local function StopIfUnused(event)
	if not always[event] and not once[event] then eventFrame:UnregisterEvent(event) end
end

eventFrame:SetScript('OnEvent', function(_, event, ...)
	if always[event] then RunAll(always[event], event, ...) end

	local waiting = once[event]
	if not waiting then return end
	-- cleared first, one of them may ask to go again
	once[event] = nil
	RunAll(waiting, event, ...)
	StopIfUnused(event)
end)

-- a frame per event and unit, frames can't be deleted so the old ones get reused
local unitFrames, spareFrames = {}, {}

local function OnUnitEvent(frame, ...)
	RunAll(frame.callbacks, ...)
end

local function UnitFrame(event, unit)
	unitFrames[event] = unitFrames[event] or {}
	local frame = unitFrames[event][unit]
	if frame then return frame end

	frame = table.remove(spareFrames) or CreateFrame('Frame')
	frame.callbacks = {}
	frame:SetScript('OnEvent', OnUnitEvent)
	frame:RegisterUnitEvent(event, unit)
	unitFrames[event][unit] = frame
	return frame
end

local function RemoveUnits(event, key)
	local frames = unitFrames[event]
	if not frames then return end
	for unit, frame in pairs(frames) do
		frame.callbacks[key] = nil
		if not next(frame.callbacks) then
			frame:UnregisterAllEvents()
			frames[unit] = nil
			table.insert(spareFrames, frame)
		end
	end
	if not next(frames) then unitFrames[event] = nil end
end

-- with script profiling on every listener gets a function of its own
local function Separate(callback)
	if not isProfiling then return callback end
	return function(...) callback(...) end
end

function Events:Register(event, key, callback)
	Add(always, event, key, Separate(callback))
end

function Events:RegisterUnit(event, units, key, callback)
	callback = Separate(callback)
	if type(units) == 'string' then units = { units } end
	for _, unit in ipairs(units) do UnitFrame(event, unit).callbacks[key] = callback end
end

function Events:Once(event, key, callback)
	Add(once, event, key, callback)
end

function Events:Unregister(event, key)
	Remove(always, event, key)
	Remove(once, event, key)
	StopIfUnused(event)
	RemoveUnits(event, key)
end

function Events:UnregisterAll(key)
	for _, list in ipairs({ always, once, unitFrames }) do
		for event in pairs(list) do self:Unregister(event, key) end
	end
end

function Events:OnLogin(key, callback, module)
	self:Once('PLAYER_LOGIN', key, function(...)
		if not module or BUI.IsModuleEnabled(module) then callback(...) end
	end)
end

local talentCallbacks = {}
local talentTimer

local RunTalentCallbacks = BUI.Dispatcher.New(function()
	talentTimer:Cancel()
	talentTimer = nil
	RunAll(talentCallbacks)
end)

-- SPELLS_CHANGED comes last, the timer is for when it never does
local function OnTalentEvent()
	if talentTimer then talentTimer:Cancel() end
	talentTimer = C_Timer.NewTimer(TALENT_WAIT, RunTalentCallbacks)
end

local function OnSpellsChanged()
	if talentTimer then RunTalentCallbacks() end
end

function Events:OnTalentBurst(key, callback)
	if not next(talentCallbacks) then
		for _, event in ipairs(TALENT_EVENTS) do self:Register(event, 'Events.Talents', OnTalentEvent) end
		self:Register('SPELLS_CHANGED', 'Events.Talents', OnSpellsChanged)
	end
	talentCallbacks[key] = callback
end

local queue = {}
local draining
local isSettling = false

local drainer = CreateFrame('Frame')
drainer:Hide()

-- asking twice keeps your place in line, the newest callback wins
local function Enqueue(callback, key)
	for _, task in ipairs(queue) do
		if task.key == key then
			task.callback = callback
			return
		end
	end
	table.insert(queue, { key = key, callback = callback })
end

local function StartDrain()
	isSettling = false
	if InCombatLockdown() or draining or not queue[1] then return end
	draining, queue = queue, {}
	drainer:Show()
end

local function DrainSoon()
	if isSettling then return end
	isSettling = true
	C_Timer.After(SETTLE_DELAY, StartDrain)
end

local function StopDrain()
	draining = nil
	drainer:Hide()
end

-- back in combat, what's left goes to the front of the line
local function PutBack()
	local newer = queue
	queue = draining
	for _, task in ipairs(newer) do Enqueue(task.callback, task.key) end
	StopDrain()
end

drainer:SetScript('OnUpdate', function()
	if InCombatLockdown() then return PutBack() end

	local deadline = debugprofilestop() + DRAIN_MILLISECONDS
	while draining[1] do
		xpcall(table.remove(draining, 1).callback, geterrorhandler())
		if debugprofilestop() > deadline then return end
	end
	StopDrain()
	if queue[1] then DrainSoon() end
end)

function Events:AfterCombat(callback, key)
	if not InCombatLockdown() then return callback() end
	Enqueue(callback, key)
end

function Events:AfterCombatSettled(callback, key)
	Enqueue(callback, key)
	if not InCombatLockdown() then DrainSoon() end
end

Events:Register('PLAYER_REGEN_ENABLED', 'Events.Queue', function()
	if queue[1] then DrainSoon() end
end)
