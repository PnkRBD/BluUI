local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events
local Tools = BUI.Tools

local CombatTimer = {}
BUI.CombatTimer = CombatTimer

local EVENT_KEY = 'CombatTimer'
local GROUP_KEY = 'CombatTimer.Group'

local alert
local inCombat = false
local startTime = 0
local shownStep, laidOutHours
local sampleTime = 0

local function GetDB() return BUI.GetDB().combatTimer end

-- starts on the left of a width made of 8s, so the text doesn't shake while it counts
local function LayOut(withHours)
	if withHours == laidOutHours then return end
	laidOutHours = withHours
	local tail = GetDB().showMilliseconds and '.8' or ''
	local text = alert.text
	text:SetText('88:88:88' .. tail)
	local longest = text:GetStringWidth()
	if not withHours then text:SetText('88:88' .. tail) end
	text:ClearAllPoints()
	text:SetPoint('LEFT', alert, 'CENTER', -text:GetStringWidth() / 2, 0)
	alert:SnapSize(longest + 40, text:GetStringHeight() + 20)
end

local function Paint()
	local elapsed = inCombat and GetTime() - startTime or sampleTime
	local showsTenths = GetDB().showMilliseconds
	local step = math.floor(showsTenths and elapsed * 10 or elapsed)
	if step == shownStep then return end
	shownStep = step

	local total = math.floor(elapsed)
	local hours, minutes, seconds = math.floor(total / 3600), math.floor(total / 60) % 60, total % 60
	local clock = ('%02d:%02d'):format(minutes, seconds)
	if hours > 0 then clock = ('%02d:%s'):format(hours, clock) end
	if showsTenths then clock = ('%s.%d'):format(clock, step % 10) end
	LayOut(hours > 0)
	alert.text:SetText(clock)
end

-- for the test fight in edit mode
function CombatTimer.SetSampleTime(seconds)
	sampleTime = seconds
	Paint()
end

local function Repaint()
	shownStep, laidOutHours = nil, nil
	Paint()
end

local function StopWatchingGroup()
	Events:UnregisterAll(GROUP_KEY)
end

local function Finish()
	StopWatchingGroup()
	inCombat = false
	BUI.Scheduler.SetUpdateEnabled(EVENT_KEY, false)
	Paint()
	alert:SetShown(CombatTimer.IsPlacing())
end

local function OnGroupChange()
	if InCombatLockdown() then
		StopWatchingGroup()
	elseif not Tools.IsGroupInCombat() then
		Finish()
	end
end

local function WatchUnits()
	Events:RegisterUnit('UNIT_FLAGS', Tools.GroupWatchUnits(), GROUP_KEY, OnGroupChange)
end

local function OnRoster()
	WatchUnits()
	OnGroupChange()
end

local function OnCombatStart()
	StopWatchingGroup()
	if not inCombat then
		inCombat = true
		startTime = GetTime()
		Paint()
	end
	BUI.Scheduler.SetUpdateEnabled(EVENT_KEY, true)
	alert:Show()
end

-- you're out, but it keeps going while the group still fights
local function OnCombatEnd()
	if not Tools.IsGroupInCombat() then return Finish() end
	WatchUnits()
	Events:Register('PLAYER_DEAD', GROUP_KEY, OnGroupChange)
	Events:Register('GROUP_ROSTER_UPDATE', GROUP_KEY, OnRoster)
end

local function Build()
	if alert then return end
	alert = Auras.CreateTextAlert('BUI_CombatTimer', 80, 40)
	alert.text:SetJustifyH('LEFT')
	BUI.Dragging.MakeAnchoredAlert(alert, {
		settings = GetDB,
		onRightClick = function() CombatTimer.SetLocked(true) end,
	})
end

function CombatTimer.Disable()
	inCombat = false
	StopWatchingGroup()
	Events:UnregisterAll(EVENT_KEY)
	BUI.Scheduler.SetUpdateEnabled(EVENT_KEY, false)
	if alert then alert:Hide() end
end

function CombatTimer.Refresh()
	local db = GetDB()
	if not db.enabled then return CombatTimer.Disable() end

	Build()
	BUI.Pixel.ApplyFont(alert.text, db.fontSize, BUI.GetModuleFont(db))
	alert.text:SetTextColor(db.colorR, db.colorG, db.colorB)
	BUI.Anchor.ApplyPosition(alert, db)
	BUI.Dragging.SetLocked(alert, db.locked)

	BUI.Scheduler.RegisterUpdate(EVENT_KEY, Paint, db.showMilliseconds and 0.05 or 0.1, inCombat)
	Events:Register('PLAYER_REGEN_DISABLED', EVENT_KEY, OnCombatStart)
	Events:Register('PLAYER_REGEN_ENABLED', EVENT_KEY, OnCombatEnd)
	Events:Register('ENCOUNTER_END', EVENT_KEY, Finish)

	Repaint()
	alert:SetShown(inCombat or CombatTimer.IsPlacing())
	-- a new font measures wrong until the next frame
	C_Timer.After(0, Repaint)
end

Auras.Add('combatTimer', CombatTimer, { settings = 'combatTimer' })

BUI.Anchor.Follow('CombatTimer', function() return GetDB().enabled and alert end, GetDB)
