local _, BUI = ...

local EditMode = BUI.EditMode
local Knob = EditMode.Knob

local WIDTH_ONLY = { width = true }

local ALERTS = {
	{ key = 'hunterRaptorSwipe', name = 'Raptor Swipe' },
	{ key = 'hunterRaptorPrompt', name = 'Raptor Prompt' },
	{ key = 'hunterPreciseShots', name = 'Precise Shots' },
	{ key = 'hunterLockAndLoad', name = 'Lock and Load' },
	{ key = 'hunterBulletstorm', name = 'Bulletstorm' },
	{ key = 'hunterKillCommand', name = 'Kill Command' },
	{ key = 'hunterCobraFang', name = 'Cobra Fang' },
	{ key = 'hunterChakram', name = 'Moonlight Chakram' },
	{ key = 'misdirectAlert', name = 'Misdirect alert' },
	{ key = 'petAlert', name = 'Pet alert' },
	{ key = 'monkVivaciousVivification', name = 'Vivacious Vivification' },
	{ key = 'druidClearcasting', name = 'Clearcasting' },
	{ key = 'druidLifebloom', name = 'Lifebloom refresh' },
	{ key = 'paladinInfusionOfLight', name = 'Infusion of Light' },
	{ key = 'paladinHandOfDivinity', name = 'Hand of Divinity' },
	{ key = 'paladinEmpyreanLegacy', name = 'Empyrean Legacy' },
	{ key = 'paladinBeaconOfLight', name = 'Beacon of Light' },
	{ key = 'paladinBeaconOfFaith', name = 'Beacon of Faith' },
}

for _, alert in ipairs(ALERTS) do EditMode.AddTracker(alert.key, { name = alert.name }) end

local BLOCK_SIZES = {
	{ label = 'Bar width', key = 'barWidth', axis = 'width', min = 30, max = 200 },
	{ label = 'Bar height', key = 'barHeight', axis = 'height', min = 4, max = 50 },
}
local SPLIT_SIZES = {
	{ label = 'Bar width', key = 'barWidth', axis = 'width', min = 2, max = 40 },
	{ label = 'Bar height', key = 'barHeight', axis = 'height', min = 6, max = 50 },
}

local NUMBER_SPOTS = {
	{ value = 'NONE', text = 'No number' },
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Middle' },
	{ value = 'RIGHT', text = 'Right' },
}
local SHOWN_AS = Knob.Choice('Shown as', 'displayMode', { { value = 'TEXT', text = 'Number' }, { value = 'BARS', text = 'Bars' } })
local TEXT_COLOR = Knob.Tint('Text color', 'textColor')
local FILLED = Knob.Tint('Filled color', 'filledColor')
local EMPTY = Knob.Tint('Empty color', 'emptyColor')
local BORDER = Knob.Tint('Border', 'borderColor')
local COLOR_BY_STACKS = Knob.Switch('Color by stack count', 'colorByStacks')

-- a bar for every stack
local BLOCK_BARS = { {
	name = 'Look', SHOWN_AS, COLOR_BY_STACKS, FILLED, EMPTY, BORDER,
	Knob.Slide('Bar spacing', 'barSpacing', 0, 20), Knob.Slide('Border size', 'borderThickness', 0, 4),
} }
local BLOCK_NUMBER = { { name = 'Look', SHOWN_AS }, { name = 'Text', TEXT_COLOR, COLOR_BY_STACKS } }
-- one bar with lines in it
local SPLIT_BAR = {
	{
		name = 'Look', SHOWN_AS, FILLED, EMPTY, BORDER,
		Knob.Slide('Line size', 'barSpacing', 1, 6), Knob.Slide('Border size', 'borderThickness', 0, 2),
	},
	{
		name = 'Text',
		Knob.Choice('Number', 'numberSpot', NUMBER_SPOTS),
		Knob.Tint('Number color', 'numberColor'),
		Knob.Slide('Number size', 'numberSize', 6, 32),
	},
}
local SPLIT_NUMBER = { { name = 'Look', SHOWN_AS }, { name = 'Text', TEXT_COLOR } }

local function AddSplitBar(key, name)
	EditMode.AddTracker(key, {
		name = name, matches = WIDTH_ONLY, barSizes = SPLIT_SIZES, barKnobs = SPLIT_BAR, numberKnobs = SPLIT_NUMBER,
	})
end

local BEASTS = { from = function(thing) return thing:Settings().beastColors end }

-- these can be bars or a number, the number has the usual text size
EditMode.AddTracker('hunterTip', {
	name = 'Tip of the Spear', matches = WIDTH_ONLY, barSizes = BLOCK_SIZES, barKnobs = BLOCK_BARS, numberKnobs = BLOCK_NUMBER,
})
AddSplitBar('mageArcaneSalvo', 'Arcane Salvo')
AddSplitBar('mageFreezing', 'Freezing')
EditMode.AddTracker('packLeader', {
	name = 'Pack Leader',
	sizes = {
		{ label = 'Icon size', key = 'iconSize', axis = 'both', min = 16, max = 64 },
		{ label = 'Next icon size', key = 'nextIconSize', axis = 'text', min = 8, max = 64 },
	},
	knobs = {
		{
			name = 'Look',
			Knob.Slide('Spacing', 'spacing', 0, 16),
			Knob.Switch('Show the next icon', 'showNextIcon'),
			Knob.Switch('Glow when ready', 'glowOnReady'),
			Knob.Solid('Wyvern', 'wyvern', BEASTS),
			Knob.Solid('Bear', 'bear', BEASTS),
			Knob.Solid('Boar', 'boar', BEASTS),
		},
		{
			name = 'Text',
			Knob.Switch('Countdown text', 'showCountdownText'),
			Knob.Switch('Next and USE! text', 'showNextText'),
			Knob.Slide('Label size', 'labelTextSize', 6, 32),
		},
	},
})
