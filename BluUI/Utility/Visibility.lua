local _, BUI = ...

local Events = BUI.Events

local Visibility = {}
BUI.Visibility = Visibility

local TRAVEL_FORMS = { [3] = true, [27] = true, [29] = true }
local INSTANCES = { party = true, raid = true, arena = true, pvp = true }
local EVENTS = {
	'PLAYER_REGEN_ENABLED', 'PLAYER_REGEN_DISABLED', 'PLAYER_ENTERING_WORLD', 'ZONE_CHANGED_NEW_AREA',
	'PLAYER_MOUNT_DISPLAY_CHANGED', 'UPDATE_SHAPESHIFT_FORM', 'PLAYER_IS_GLIDING_CHANGED', 'UPDATE_OVERRIDE_ACTIONBAR',
	'PET_BATTLE_OPENING_START', 'PET_BATTLE_CLOSE', 'PLAYER_DEAD', 'PLAYER_ALIVE', 'PLAYER_UNGHOST',
	'PLAYER_CONTROL_GAINED', 'PLAYER_CONTROL_LOST',
}
local MOUNT_EVENTS = { PLAYER_MOUNT_DISPLAY_CHANGED = true, PLAYER_CONTROL_GAINED = true, PLAYER_ENTERING_WORLD = true }

local function InTravelForm()
	return TRAVEL_FORMS[GetShapeshiftFormID()]
end

Visibility.CONDITIONS = {
	petBattle = function() return C_PetBattles.IsInBattle() end,
	dead = function() return UnitIsDeadOrGhost('player') end,
	combat = function() return InCombatLockdown() or UnitAffectingCombat('player') end,
	vehicle = function() return UnitInVehicle('player') end,
	override = function() return HasOverrideActionBar() end,
	flying = function() return IsFlying() and not InTravelForm() end,
	mounted = function() return IsMounted() or InTravelForm() end,
	inInstance = function()
		local inInstance, kind = IsInInstance()
		return inInstance and INSTANCES[kind]
	end,
}
Visibility.DEFAULT_PRIORITY = { 'petBattle', 'dead', 'combat', 'vehicle', 'override', 'flying', 'mounted', 'inInstance' }

local modules = {}
local condition
local isRead, isApplied = false, false
local wantsInstant, isEntering = false, false
local flyWatcher

local function General()
	return BUI.GetDB().general
end

-- the first one that's true wins, nil is out of combat
local function ReadCondition()
	isRead = true
	condition = nil
	for _, name in ipairs(General().visibilityPriority) do
		local check = Visibility.CONDITIONS[name]
		if check and check() then
			condition = name
			return
		end
	end
end

function Visibility.GetContextualOpacity(key)
	if not isRead then ReadCondition() end
	local general = General()
	if general.visibilityModulesDisabled[key] == true then return 100 end
	return general.visibilityOpacity[condition or 'outOfCombat']
end

local function FindModule(key)
	for index, module in ipairs(modules) do
		if module.key == key then return index end
	end
end

-- opacityOnly ones get left alone while their number stays the same
function Visibility.Register(key, callback, opacityOnly)
	if FindModule(key) then return end
	local module = { key = key, callback = callback, opacityOnly = opacityOnly }
	table.insert(modules, module)
	if not isApplied then return end
	module.opacity = Visibility.GetContextualOpacity(key)
	callback(true)
end

function Visibility.Unregister(key)
	local index = FindModule(key)
	if index then table.remove(modules, index) end
end

function Visibility.GetRegisteredKeys()
	local keys = {}
	for index, module in ipairs(modules) do keys[index] = module.key end
	return keys
end

local function Apply(instant)
	local before = condition
	ReadCondition()
	if isApplied and not instant and condition == before then return end
	isApplied = true
	for _, module in ipairs(modules) do
		local opacity = Visibility.GetContextualOpacity(module.key)
		if instant or not module.opacityOnly or module.opacity ~= opacity then
			if xpcall(module.callback, geterrorhandler(), instant) then module.opacity = opacity end
		end
	end
end

local ApplySoon = BUI.Dispatcher.New(function()
	local instant = wantsInstant
	wantsInstant = false
	Apply(instant)
end)

function Visibility.Update(instant)
	if instant then wantsInstant = true end
	ApplySoon()
end

-- taking off and landing come from a macro condition
local function WatchFlying()
	if flyWatcher or #modules == 0 or InCombatLockdown() then return end
	local opacity = General().visibilityOpacity
	if opacity.flying == opacity.mounted then return end
	flyWatcher = CreateFrame('Frame', 'BUI_FlyStateDriver')
	flyWatcher:SetScript('OnAttributeChanged', function(_, name)
		if name == 'state-buiflying' then Visibility.Update() end
	end)
	RegisterStateDriver(flyWatcher, 'buiflying', '[flying] fly; [mounted] mounted; ground')
end

local inPetBattle = false
local petBattleListeners = {}

function Visibility.InPetBattle()
	return inPetBattle
end

function Visibility.OnPetBattle(key, callback)
	petBattleListeners[key] = callback
end

local function SetPetBattle(active)
	if inPetBattle == active then return end
	inPetBattle = active
	for _, callback in pairs(petBattleListeners) do callback(active) end
end

local function OnEvent(event)
	if event == 'PET_BATTLE_OPENING_START' or event == 'PET_BATTLE_CLOSE' then
		SetPetBattle(event == 'PET_BATTLE_OPENING_START')
	elseif event == 'PLAYER_ENTERING_WORLD' then
		SetPetBattle(C_PetBattles.IsInBattle())
		isEntering = true
		C_Timer.After(1, function() isEntering = false end)
	end

	Visibility.Update(isEntering)
	if MOUNT_EVENTS[event] then WatchFlying() end
end

for _, event in ipairs(EVENTS) do Events:Register(event, 'Visibility', OnEvent) end
Events:RegisterUnit('UNIT_ENTERED_VEHICLE', 'player', 'Visibility', OnEvent)
Events:RegisterUnit('UNIT_EXITED_VEHICLE', 'player', 'Visibility', OnEvent)
