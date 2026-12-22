local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events
local IsSecret = BUI.Tools.IsSecretValue

local GatewayAlert = {}
Auras.GatewayAlert = GatewayAlert

local EVENT_KEY = 'GatewayAlert'
local SHARD = 188152
local LAST_SLOT = 180
local USABLE_EVENTS = { 'ACTIONBAR_UPDATE_USABLE', 'ACTIONBAR_UPDATE_STATE', 'PLAYER_DEAD', 'PLAYER_ALIVE', 'PLAYER_UNGHOST' }

local tracker
local watching = false
-- action bar slots with a control shard on them
local slots = {}

local function HoldsShard(slot)
	if not HasAction(slot) then return false end
	local kind, id = GetActionInfo(slot)
	if kind == 'item' then return id == SHARD end
	if kind ~= 'macro' or not id then return false end
	local _, link = GetMacroItem(id)
	return link ~= nil and tonumber(link:match('item:(%d+)')) == SHARD
end

local function ScanBars()
	wipe(slots)
	for slot = 1, LAST_SLOT do slots[slot] = HoldsShard(slot) or nil end
end

local function IsOnBar()
	return next(slots) ~= nil
end

-- the shard only lights up next to a gateway
local function IsReady()
	if UnitIsDeadOrGhost('player') then return false end
	for slot in pairs(slots) do
		local usable = IsUsableAction(slot)
		if not IsSecret(usable) and usable then return true end
	end
	return false
end

local Update = BUI.Dispatcher.New(function()
	if IsOnBar() then tracker.Update() end
end)

local WatchEvents

local Recheck = BUI.Dispatcher.New(function()
	WatchEvents()
	tracker.RecheckActive()
end)

local function Rescan()
	ScanBars()
	Recheck()
end

local function OnSlot(_, slot)
	if not slot or slot == 0 then return Rescan() end
	if slot > LAST_SLOT then return end
	local holds = HoldsShard(slot) or nil
	if holds == slots[slot] then return end
	slots[slot] = holds
	Recheck()
end

WatchEvents = function()
	Events:UnregisterAll(EVENT_KEY)
	local enabled = BUI.GetDB().gatewayAlert.enabled
	if not enabled then
		wipe(slots)
	elseif not watching then
		ScanBars()
	end
	watching = enabled
	if not enabled then return end

	Events:Register('ACTIONBAR_SLOT_CHANGED', EVENT_KEY, OnSlot)
	Events:Register('UPDATE_MACROS', EVENT_KEY, Rescan)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, Rescan)
	if not IsOnBar() then return end
	for _, event in ipairs(USABLE_EVENTS) do Events:Register(event, EVENT_KEY, Update) end
end

function GatewayAlert.Refresh()
	if tracker then return tracker.Refresh() end
	tracker = Auras.CreateTextTracker({
		settings = 'gatewayAlert',
		frameName = 'BUI_GatewayAlert',
		IsActive = IsOnBar,
		IsReady = IsReady,
		WatchEvents = WatchEvents,
	})
end

Auras.Add('gatewayAlert', GatewayAlert)
