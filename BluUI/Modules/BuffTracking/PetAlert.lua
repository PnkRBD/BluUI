local _, BUI = ...
local IsSecret = BUI.Tools.IsSecretValue

local PA = {}
BUI.BuffTracking.PetAlert = PA

local GetTime = GetTime
local UnitIsDead = UnitIsDead
local UnitIsUnit = UnitIsUnit
local UnitExists = UnitExists
local UnitCanAttack = UnitCanAttack
local InCombatLockdown = InCombatLockdown
local C_Timer_NewTimer = C_Timer.NewTimer

local key = 'petAlert'
local events = 'BuffTrackingPetAlert'
local grace = 0.5

local alerting, watching = false, false
local idleSince, timer, tracker

local function ShouldAlert()
	if not InCombatLockdown() then return end
	if not UnitExists('pet') or UnitIsDead('pet') then return end
	if not UnitExists('target') or UnitIsDead('target') or not UnitCanAttack('player', 'target') then return end
	if not UnitExists('pettarget') then return end

	local sameTarget = UnitIsUnit('pettarget', 'target')
	if IsSecret(sameTarget) then return end

	return not sameTarget
end

local function StopTimer()
	if timer and not timer:IsCancelled() then
		timer:Cancel()
	end

	timer = nil
end

local function SetAlerting(value)
	if alerting == value then return end

	alerting = value

	if tracker then
		tracker.Update()
	end
end

local function Reset()
	StopTimer()
	idleSince = nil
	SetAlerting(false)
end

local function Check()
	if not ShouldAlert() then
		Reset()
		return
	end

	local now = GetTime()
	if not idleSince then idleSince = now end

	local waited = now - idleSince
	if waited >= grace then
		StopTimer()
		SetAlerting(true)
	elseif not timer or timer:IsCancelled() then
		timer = C_Timer_NewTimer(grace - waited, Check)
	end
end

local function GetStacks()
	return alerting and 1 or 0
end

local function UpdateEvents()
	local enabled = BUI.GetDB()[key].enabled == true
	if enabled == watching then return end

	watching = enabled

	if not enabled then
		BUI.Events:UnregisterAll(events)
		Reset()
		return
	end

	BUI.Events:RegisterUnit('UNIT_TARGET', 'pet', events, Check)
	BUI.Events:RegisterUnit('UNIT_FLAGS', 'pet', events, Check)
	BUI.Events:RegisterUnit('UNIT_FLAGS', 'target', events, Check)
	BUI.Events:RegisterUnit('UNIT_PET', 'player', events, Check)
	BUI.Events:Register('PLAYER_TARGET_CHANGED', events, Check)
	BUI.Events:Register('PLAYER_REGEN_DISABLED', events, Check)
	BUI.Events:Register('PLAYER_REGEN_ENABLED', events, Check)
	BUI.Events:Register('PLAYER_ENTERING_WORLD', events, Check)

	Check()
end

function PA:Create()
	local Display = BUI.BuffTracking.Display

	tracker = Display.CreateTracker({
		settingsKey = key,
		frameName = 'BUI_BuffTrackingPetAlert',
		getStacks = GetStacks,
		isActive = Display.AlwaysActive,
		maxStacks = 1,
		textOnly = true,
		selfDriven = true,
		onRecheck = UpdateEvents,
	})

	return tracker
end
