local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local Scheduler = BUI.Scheduler
local Range = BUI.Range

local TICK_KEY = 'UnitFrames.RangeFade'
local FADING = { 'target', 'focus', 'boss1', 'boss2', 'boss3', 'boss4', 'boss5' }
local WAKE_EVENTS = { 'PLAYER_TARGET_CHANGED', 'PLAYER_FOCUS_CHANGED', 'INSTANCE_ENCOUNTER_ENGAGE_UNIT', 'PLAYER_ENTERING_WORLD' }

local function SetRangeAlpha(frame, alpha)
	if frame.rangeAlpha == alpha then return end
	frame.rangeAlpha = alpha
	UnitFrames.PaintOpacity(frame)
end

local function Tick()
	local anyFading = false
	for _, key in ipairs(FADING) do
		local frame = UnitFrames[key]
		if frame and frame.unit and UnitExists(frame.unit) then
			local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
			if unitSettings.rangeFade then
				anyFading = true
				SetRangeAlpha(frame, Range.InAttackRange(frame.unit) and unitSettings.rangeInsideAlpha or unitSettings.rangeOutsideAlpha)
			else
				SetRangeAlpha(frame, nil)
			end
		end
	end
	-- nobody to watch, sleep until there is
	if not anyFading then Scheduler.SetUpdateEnabled(TICK_KEY, false) end
end

local function Wake()
	local settings = UnitFrames.GetSettings()
	local isUsed = settings.target.rangeFade or settings.focus.rangeFade or settings.boss.rangeFade
	Scheduler.SetUpdateEnabled(TICK_KEY, isUsed)
	if isUsed then Tick() end
end

function UnitFrames.RefreshRangeFade()
	for _, key in ipairs(FADING) do
		if UnitFrames[key] then SetRangeAlpha(UnitFrames[key], nil) end
	end
	Wake()
end

Scheduler.RegisterUpdate(TICK_KEY, Tick, Range.POLL_SECONDS, false)
for _, event in ipairs(WAKE_EVENTS) do BUI.Events:Register(event, 'UF.RangeFade', Wake) end
