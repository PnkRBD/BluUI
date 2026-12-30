local _, BUI = ...

local CastBar = BUI.CastBar
local Container = BUI.Power.Container
local EditMode = BUI.EditMode
local Knob = EditMode.Knob
local UnitFrames = BUI.UnitFrames

-- bosses have theirs under the frame, those don't go anywhere
local BARS = {
	{ unit = 'player', name = 'Player cast bar' },
	{ unit = 'target', name = 'Target cast bar' },
	{ unit = 'focus', name = 'Focus cast bar' },
}

local function BarKnobs(GetSettings)
	return {
		{
			name = 'Look',
			Knob.Switch('Class color', 'useClassColor'),
			Knob.OwnTint('Bar color', 'barColor', 'useClassColor', GetSettings),
			Knob.Tint('Background', 'bgColor'),
			Knob.Tint('Border', 'borderColor'),
			Knob.Slide('Border size', 'borderSize', 0, 5),
			Knob.Switch('Spell icon', 'showIcon'),
		},
		{
			name = 'Text',
			Knob.Switch('Spell name', 'showSpellName'),
			Knob.Slide('Text size', 'textSize', 8, 24),
			Knob.Tint('Text color', 'textColor'),
			Knob.Switch('Timer', 'showTimer'),
		},
	}
end

function EditMode.CanCast(unit)
	if not UnitFrames[unit] or not UnitFrames.GetUnitSettings(unit).enabled then return false end
	return CastBar.GetSettings(unit).enabled and BUI.IsModuleEnabled('castBars')
end

local function AddBar(unit, name)
	local function GetSettings() return CastBar.GetSettings(unit) end
	local function Box() return UnitFrames[unit].Castbar.box end
	local function IsInStack() return unit == 'player' and UnitFrames.player ~= nil and Container.HasMember('castbar') end
	EditMode.Add({
		key = 'castBar.' .. unit,
		group = 'Cast bars',
		name = name,
		page = 'castbars',
		row = unit,
		matches = { width = true },
		sizes = {
			{ label = 'Width', key = 'width', axis = 'width', min = 100, max = 500 },
			{ label = 'Height', key = 'height', axis = 'height', min = 4, max = 50 },
		},
		knobs = BarKnobs(GetSettings),
		IsOn = function() return EditMode.CanCast(unit) and not IsInStack() end,
		Current = function() return IsInStack() and EditMode.byKey['power.stack'] end,
		Frame = Box,
		-- the icon hangs off the left side of the box
		Rect = function()
			local left, bottom, width, height = EditMode.RectOf(Box())
			if not left then return nil end
			local icon = Box()._castbarIconWidth * EditMode.ScaleOn(Box())
			return left - icon, bottom, width + icon, height
		end,
		Settings = GetSettings,
		Place = function() CastBar.PlaceFree(Box(), GetSettings()) end,
		Apply = function() CastBar.Apply(UnitFrames[unit]) end,
		Preview = function(_, isOn)
			if isOn then UnitFrames.ShowSampleCast(UnitFrames[unit], 1) else UnitFrames.HideSampleCast(UnitFrames[unit]) end
		end,
	})
end

for _, bar in ipairs(BARS) do AddBar(bar.unit, bar.name) end
