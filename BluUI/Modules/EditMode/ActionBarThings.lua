local _, BUI = ...

local ActionBars = BUI.ActionBars
local EditMode = BUI.EditMode
local Knob = EditMode.Knob

local BUTTON_SIZE = { min = 20, max = 64 }
local VEHICLE_SIZE = { min = 24, max = 80 }
local SCALE = { min = 50, max = 200 }

local MICRO_BUTTONS = 13

-- the opacity isn't in here, a bar is always fully there while you're moving it
local CLICK_THROUGH = Knob.Switch('Click through', 'clickThrough')
local HIDE_EMPTY = Knob.Switch('Hide empty', 'hideEmptyButtons')
local HOTKEYS = Knob.Switch('Hotkeys', 'showHotkey')
local COOLDOWN_TEXT = Knob.Switch('Cooldown text', 'showCooldownText')
local COOLDOWN_SIZE = Knob.Slide('Cooldown size', 'cooldownFontSize', 8, 24)
local SPACING = Knob.Slide('Spacing', 'spacing', 0, 16)

local function Buttons(most)
	return Knob.Slide('Buttons', 'buttonCount', 1, most)
end

local function PerRow(most)
	return Knob.Slide('Per row', 'buttonsPerRow', 1, most)
end

local BAR_OPTIONS = {
	{ name = 'Look', Buttons(12), PerRow(12), SPACING, HIDE_EMPTY, CLICK_THROUGH },
	{ name = 'Text', HOTKEYS, Knob.Switch('Macro text', 'showMacroText'), COOLDOWN_TEXT, COOLDOWN_SIZE },
}
local STANCE_OPTIONS = {
	{ name = 'Look', Buttons(10), PerRow(10), SPACING, CLICK_THROUGH },
	{ name = 'Text', HOTKEYS, COOLDOWN_TEXT, COOLDOWN_SIZE },
}
local PET_OPTIONS = {
	{ name = 'Look', Buttons(10), PerRow(10), SPACING, HIDE_EMPTY, CLICK_THROUGH },
	{ name = 'Text', HOTKEYS, COOLDOWN_TEXT, COOLDOWN_SIZE },
}
local MICRO_OPTIONS = { {
	name = 'Look', PerRow(MICRO_BUTTONS), Knob.Slide('Spacing', 'spacing', -3, 12), Knob.Switch('Vertical', 'vertical'), CLICK_THROUGH,
} }

-- in the order they sit in the list
local OTHER_BARS = {
	{ key = 'stance', name = 'Stance bar', size = BUTTON_SIZE, knobs = STANCE_OPTIONS },
	{ key = 'pet', name = 'Pet bar', size = BUTTON_SIZE, knobs = PET_OPTIONS },
	{ key = 'vehicle', name = 'Vehicle exit', size = VEHICLE_SIZE, knobs = { { name = 'Look', CLICK_THROUGH } } },
	{
		key = 'extra', name = 'Extra action', ShowSample = ActionBars.ShowExtraSample,
		knobs = { { name = 'Look', Knob.Switch('Blizzard art', 'blizzardArt'), CLICK_THROUGH } },
	},
	{ key = 'micro', name = 'Micro menu', knobs = MICRO_OPTIONS },
	{ key = 'bags', name = 'Bag bar', knobs = { { name = 'Look', Knob.Switch('Single bag', 'singleBag') } } },
}

-- the height is only there when you gave it one, so it has to grow along. by the shape the button had
-- before you started, from the last rounded one it adds up while you pull
local function GrowHeight(shape, settings, size)
	if settings.buttonSize ~= shape.size or settings.buttonHeight ~= shape.height then shape.ratio = settings.buttonHeight / settings.buttonSize end
	shape.size, shape.height = size, math.max(1, BUI.Round(size * shape.ratio))
	settings.buttonHeight = shape.height
end

local function ButtonSize(key, limits)
	local shape = {}
	return {
		label = 'Button size', axis = 'both', min = limits.min, max = limits.max,
		get = function() return ActionBars.GetBarSettings(key).buttonSize end,
		set = function(value)
			local settings = ActionBars.GetBarSettings(key)
			if settings.buttonHeight > 0 then GrowHeight(shape, settings, value) end
			settings.buttonSize = value
		end,
	}
end

local function AddBar(bar)
	local key, limits = bar.key, bar.size
	EditMode.Add({
		key = 'actionBar.' .. key,
		group = 'Action bars',
		name = bar.name,
		page = 'actionbars',
		row = bar.row or key,
		sizes = { limits and ButtonSize(key, limits) or { label = 'Scale %', key = 'scale', axis = 'both', min = SCALE.min, max = SCALE.max } },
		knobs = bar.knobs,
		IsOn = function()
			local settings = ActionBars.GetBarSettings(key)
			return ActionBars.bars[key] ~= nil and settings.enabled and not settings.hidden and BUI.IsModuleEnabled('actionBars')
		end,
		Frame = function() return ActionBars.bars[key].header end,
		Settings = function() return ActionBars.GetBarSettings(key) end,
		Place = function() ActionBars.PositionBar(ActionBars.bars[key]) end,
		Apply = function() ActionBars.RefreshOnly(key) end,
		Preview = function(_, isOn)
			ActionBars.SetBarForced(ActionBars.bars[key], isOn)
			if bar.ShowSample then bar.ShowSample(isOn) end
		end,
	})
end

for index = 1, ActionBars.BAR_COUNT do
	AddBar({ key = index, row = 'bar' .. index, name = 'Bar ' .. index, size = BUTTON_SIZE, knobs = BAR_OPTIONS })
end
for _, bar in ipairs(OTHER_BARS) do AddBar(bar) end
