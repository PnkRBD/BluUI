local _, BUI = ...

local BuffFrames = BUI.BuffFrames
local EditMode = BUI.EditMode
local Knob = EditMode.Knob

local TIMER_PLACES = {
	{ value = 'below', text = 'Text' },
	{ value = 'icon', text = 'Cooldown numbers' },
	{ value = 'none', text = 'Hidden' },
}
local OPTIONS = {
	{
		name = 'Look',
		Knob.Slide('Per row', 'perRow', 1, 40),
		Knob.Slide('Rows', 'rows', 1, 8),
		Knob.Slide('Spacing', 'spacing', 0, 20),
		Knob.Slide('Row spacing', 'rowSpacing', 0, 40),
		Knob.Switch('Cooldown swipe', 'swipe'),
	},
	{
		name = 'Text',
		Knob.Choice('Timer', 'timer', TIMER_PLACES),
		Knob.Slide('Timer size', 'durationSize', 6, 24),
		Knob.Slide('Stack size', 'countSize', 6, 24),
	},
}

-- the frame is as big as the rows you allow, no matter how many buffs you have
local function AddFrame(key, name, frameName)
	local function GetSettings() return BUI.GetDB().buffFrames[key] end
	EditMode.Add({
		key = 'buffFrames.' .. key,
		group = 'Buffs',
		name = name,
		page = 'minimap',
		row = 'buffFrames',
		sizes = { { label = 'Icon size', key = 'size', axis = 'both', min = 16, max = 64 } },
		knobs = OPTIONS,
		IsOn = function() return _G[frameName] ~= nil and GetSettings().enabled and BUI.IsModuleEnabled('buffFrames') end,
		Frame = function() return _G[frameName] end,
		Settings = GetSettings,
		Apply = BuffFrames.Refresh,
	})
end

AddFrame('buffs', 'Buffs', 'BUI_BuffFrame')
AddFrame('debuffs', 'Debuffs', 'BUI_DebuffFrame')
