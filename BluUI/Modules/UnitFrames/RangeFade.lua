local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local Scheduler = BUI.Scheduler
local Range = BUI.Range

local TICK_KEY = 'UnitFrames.RangeFade'
local FRAME_KEYS = { 'target', 'focus', 'boss1', 'boss2', 'boss3', 'boss4', 'boss5' }
local FRAME_TYPES = { 'target', 'focus', 'boss', 'boss', 'boss', 'boss', 'boss' }
local UNIT_TYPES = { 'target', 'focus', 'boss' }

local function AnyFadeEnabled()
	for index = 1, #UNIT_TYPES do
		if UnitFrames.GetUnitSettings(UNIT_TYPES[index]).rangeFade then return true end
	end
	return false
end

local function Paint(frame)
	frame:SetAlpha((frame._ufOpacity or 1) * (frame._ufRangeAlpha or 1))
end

function UnitFrames.ApplyFrameOpacity(frame, opacity)
	frame._ufOpacity = opacity
	Paint(frame)
end

local function Tick()
	local active = false
	for index = 1, #FRAME_KEYS do
		local frame = UnitFrames[FRAME_KEYS[index]]
		local unit = frame and frame.unit
		if unit and UnitExists(unit) then
			local settings = UnitFrames.GetUnitSettings(FRAME_TYPES[index])
			if settings.rangeFade then
				active = true
				local factor = Range.InAttackRange(unit) and settings.rangeInsideAlpha or settings.rangeOutsideAlpha
				if frame._ufRangeAlpha ~= factor then
					frame._ufRangeAlpha = factor
					Paint(frame)
				end
			elseif frame._ufRangeAlpha then
				frame._ufRangeAlpha = nil
				Paint(frame)
			end
		end
	end
	if not active then Scheduler.SetUpdateEnabled(TICK_KEY, false) end
end

local function Wake()
	local enabled = AnyFadeEnabled()
	Scheduler.SetUpdateEnabled(TICK_KEY, enabled)
	if enabled then Tick() end
end

function UnitFrames.RefreshRangeFade()
	for index = 1, #FRAME_KEYS do
		local frame = UnitFrames[FRAME_KEYS[index]]
		if frame then
			frame._ufRangeAlpha = nil
			Paint(frame)
		end
	end
	Wake()
end

Scheduler.RegisterUpdate(TICK_KEY, Tick, Range.POLL_SECONDS, false)
BUI.Events:Register('PLAYER_TARGET_CHANGED', 'UF.RangeFade', Wake)
BUI.Events:Register('PLAYER_FOCUS_CHANGED', 'UF.RangeFade', Wake)
BUI.Events:Register('INSTANCE_ENCOUNTER_ENGAGE_UNIT', 'UF.RangeFade', Wake)
BUI.Events:Register('PLAYER_ENTERING_WORLD', 'UF.RangeFade', Wake)
