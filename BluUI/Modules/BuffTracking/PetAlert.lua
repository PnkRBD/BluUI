local _, BUI = ...

local Display = BUI.BuffTracking.Display
local Events = BUI.Events
local IsSecret = BUI.Tools.IsSecretValue
local UnitCanAttack = UnitCanAttack
local UnitExists = UnitExists
local UnitIsDead = UnitIsDead
local UnitIsUnit = UnitIsUnit

if not BUI.BuffTracking.Hunter.PlayerIsHunter then return end

local EVENT_KEY = 'BuffTrackingPetAlert'
-- or every target swap would set it off
local GRACE_SECONDS = 0.5

local alerting = false
local tracker, timer

local function IsPetElsewhere()
	if not InCombatLockdown() then return false end
	if not UnitExists('pet') or UnitIsDead('pet') or not UnitExists('pettarget') then return false end
	if not UnitExists('target') or UnitIsDead('target') or not UnitCanAttack('player', 'target') then return false end
	local sameTarget = UnitIsUnit('pettarget', 'target')
	return not IsSecret(sameTarget) and not sameTarget
end

local function SetAlerting(value)
	if alerting == value then return end
	alerting = value
	tracker.Update()
end

local function Stop()
	if timer then timer:Cancel() end
	timer = nil
	SetAlerting(false)
end

local function Check()
	if not IsPetElsewhere() then return Stop() end
	if alerting or timer then return end
	timer = C_Timer.NewTimer(GRACE_SECONDS, function()
		timer = nil
		SetAlerting(IsPetElsewhere())
	end)
end

local function WatchEvents()
	if not BUI.GetDB().petAlert.enabled then
		Events:UnregisterAll(EVENT_KEY)
		return Stop()
	end

	Events:RegisterUnit('UNIT_TARGET', 'pet', EVENT_KEY, Check)
	Events:RegisterUnit('UNIT_FLAGS', { 'pet', 'target' }, EVENT_KEY, Check)
	Events:RegisterUnit('UNIT_PET', 'player', EVENT_KEY, Check)
	Events:Register('PLAYER_TARGET_CHANGED', EVENT_KEY, Check)
	Events:Register('PLAYER_REGEN_DISABLED', EVENT_KEY, Check)
	Events:Register('PLAYER_REGEN_ENABLED', EVENT_KEY, Check)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, Check)
	Check()
end

Events:OnLogin(EVENT_KEY, function()
	tracker = Display.CreateTracker({
		settingsKey = 'petAlert',
		frameName = 'BUI_BuffTrackingPetAlert',
		getStacks = function() return alerting and 1 or 0 end,
		onRecheck = WatchEvents,
		selfDriven = true,
	})
	tracker.Refresh()
end, 'buffTracking')
