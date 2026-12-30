local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events

local PetWarnings = {}
Auras.PetWarnings = PetWarnings

local EVENT_KEY = 'PetWarnings'
local SACRIFICE_BUFF = 196099
local PLAY_DEAD = 209997
-- pets take a moment between two targets
local IDLE_GRACE = 0.5

local PET_CLASSES = { HUNTER = true, WARLOCK = true, DEATHKNIGHT = true }
-- marksmanship, blood and frost
local NO_PET_SPECS = { [254] = true, [250] = true, [251] = true }

local warning, health
local previewing = false
local shownMessage
local sawDead, sawSacrifice, sawPlayDead = false, false, false
local diedLast = false
local playDeadSlot
local idleSince

local class = select(2, UnitClass('player'))

local function GetDB() return BUI.GetDB().auras end

function PetWarnings.HasPetSpec()
	return PET_CLASSES[class] and not NO_PET_SPECS[PlayerUtil.GetCurrentSpecID()]
end

local function Build()
	if warning then return end
	warning = Auras.CreateTextAlert('BUI_PetWarning', 350, 50)
	warning:SetFrameLevel(100)
	BUI.Dragging.MakeAnchoredAlert(warning, {
		settings = GetDB,
		onRightClick = function() PetWarnings.SetLocked(true) end,
	})

	health = Auras.CreateTextAlert(nil, 350, 50)
	health:SetFrameLevel(99)
	health.text:SetText('***HEAL PET***')
end

local function Style(alert)
	local db = GetDB()
	BUI.Anchor.ApplyPosition(alert, db)
	alert:Style(db.fontSize, db.font, db.warningColor)
	alert:Fit()
end

local function Say(message)
	if message == shownMessage then return end
	shownMessage = message
	if message then
		warning.text:SetText(message)
		warning:Fit()
	end
	warning:SetShown(message ~= nil)
end

-- auras are secret in a fight, stick with the last answer then
local function HasSacrificeBuff()
	if class ~= 'WARLOCK' then return false end
	if BUI.Tools.ShouldAurasBeSecret() then return sawSacrifice end
	return C_UnitAuras.GetPlayerAuraBySpellID(SACRIFICE_BUFF) ~= nil
end

local function FindPlayDeadSlot()
	if class ~= 'HUNTER' or InCombatLockdown() then return end
	playDeadSlot = nil
	if not UnitExists('pet') then return end
	for slot = 1, NUM_PET_ACTION_SLOTS do
		local spellID = select(7, GetPetActionInfo(slot))
		if spellID == PLAY_DEAD then
			playDeadSlot = slot
			return
		end
	end
end

local function IsPlayingDead()
	if not playDeadSlot or not UnitExists('pet') then return false end
	return select(4, GetPetActionInfo(playDeadSlot)) == true
end

local ScheduleCheck

local function IsIdle(alive)
	if not GetDB().petAttackWarning.enabled or not alive or not InCombatLockdown() or UnitExists('pettarget') then
		idleSince = nil
		return false
	end
	if not idleSince then
		idleSince = GetTime()
		C_Timer.After(IDLE_GRACE + 0.05, ScheduleCheck)
	end
	return GetTime() - idleSince >= IDLE_GRACE
end

-- the message, and whether the low health text may show instead
local function FindProblem()
	local db = GetDB()
	local exists = UnitExists('pet')
	sawDead = exists and UnitIsDead('pet')
	if exists then diedLast = sawDead end
	-- a hunter pet that died and left still needs a revive
	local dead = sawDead or (class == 'HUNTER' and not exists and diedLast)
	local alive = exists and not dead

	sawSacrifice = HasSacrificeBuff()
	if sawSacrifice then
		return db.grimoireSacrificeWarning.enabled and alive and '***SACRIFICE PET***' or nil
	end

	sawPlayDead = IsPlayingDead()
	if sawPlayDead then
		return db.playDeadWarning.enabled and '***PLAYING DEAD***' or nil
	end

	if db.petDeadWarning.enabled and not alive then
		if not dead then return '***SUMMON PET***' end
		return class == 'HUNTER' and '***REVIVE PET***' or '***DEAD PET***'
	end
	if IsIdle(alive) then return '***PET NOT ATTACKING***' end
	return nil, db.petHealthWarning.enabled and alive
end

local function CheckPet()
	if previewing or not GetDB().petWarningsEnabled then return end
	local message, showsHealth
	local away = UnitIsDeadOrGhost('player') or IsMounted() or UnitInVehicle('player')
	if PetWarnings.HasPetSpec() and not away then message, showsHealth = FindProblem() end

	Say(message)
	if showsHealth then health:ShowBelow('pet', GetDB().petHealthWarning.threshold) end
	health:SetShown(showsHealth or false)
end

ScheduleCheck = BUI.Dispatcher.New(CheckPet)

local function OnPetHealth()
	local dead = UnitExists('pet') and UnitIsDead('pet')
	if dead ~= sawDead then
		ScheduleCheck()
	elseif health:IsShown() then
		health:ShowBelow('pet', GetDB().petHealthWarning.threshold)
	end
end

local CheckAuras = BUI.Dispatcher.New(function()
	if IsPlayingDead() ~= sawPlayDead or HasSacrificeBuff() ~= sawSacrifice then CheckPet() end
end)

local function OnPetBar()
	FindPlayDeadSlot()
	ScheduleCheck()
end

local OnSpec

local function WatchEvents()
	Events:UnregisterAll(EVENT_KEY)
	if not PET_CLASSES[class] then return end
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', EVENT_KEY, OnSpec)
	Events:Register('PLAYER_TALENT_UPDATE', EVENT_KEY, OnSpec)
	if not PetWarnings.HasPetSpec() then return end

	if class == 'WARLOCK' then Events:RegisterUnit('UNIT_AURA', 'player', EVENT_KEY, CheckAuras) end
	if class == 'HUNTER' then Events:RegisterUnit('UNIT_AURA', 'pet', EVENT_KEY, CheckAuras) end
	if GetDB().petAttackWarning.enabled then Events:RegisterUnit('UNIT_TARGET', 'pet', EVENT_KEY, ScheduleCheck) end
	Events:RegisterUnit('UNIT_HEALTH', 'pet', EVENT_KEY, OnPetHealth)
	Events:RegisterUnit('UNIT_FLAGS', 'pet', EVENT_KEY, ScheduleCheck)
	Events:RegisterUnit('UNIT_ENTERED_VEHICLE', 'player', EVENT_KEY, ScheduleCheck)
	Events:RegisterUnit('UNIT_EXITED_VEHICLE', 'player', EVENT_KEY, ScheduleCheck)
	for _, event in ipairs({ 'PLAYER_REGEN_DISABLED', 'PLAYER_ALIVE', 'PLAYER_DEAD', 'PLAYER_MOUNT_DISPLAY_CHANGED' }) do
		Events:Register(event, EVENT_KEY, ScheduleCheck)
	end

	Events:RegisterUnit('UNIT_PET', 'player', EVENT_KEY, OnPetBar)
	for _, event in ipairs({ 'PLAYER_REGEN_ENABLED', 'PLAYER_ENTERING_WORLD', 'PET_BAR_UPDATE' }) do
		Events:Register(event, EVENT_KEY, OnPetBar)
	end
	FindPlayDeadSlot()
end

OnSpec = BUI.Dispatcher.New(function()
	if not GetDB().petWarningsEnabled then return end
	WatchEvents()
	CheckPet()
end)

function PetWarnings.Disable()
	previewing = false
	Events:UnregisterAll(EVENT_KEY)
	if not warning then return end
	Say(nil)
	health:Hide()
end

function PetWarnings.Refresh()
	local db = GetDB()
	if not db.petWarningsEnabled then return PetWarnings.Disable() end

	Build()
	Style(warning)
	Style(health)
	BUI.Dragging.SetLocked(warning, db.locked)
	WatchEvents()
	previewing = PetWarnings.IsPlacing()
	if previewing then
		health:Hide()
		Say('**PET WARNING ANCHOR**')
	else
		CheckPet()
	end
end

Auras.Add('petWarnings', PetWarnings, { settings = 'auras' })

BUI.Anchor.Follow('Auras.Pet', function() return GetDB().petWarningsEnabled and warning end, GetDB)
BUI.Anchor.Follow('Auras.PetHealth', function() return GetDB().petWarningsEnabled and health end, GetDB)
