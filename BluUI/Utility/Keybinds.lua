local _, BUI = ...

local Keybinds = {}
BUI.Keybinds = Keybinds

-- STRG is ctrl on a german keyboard
local MODIFIERS = { SHIFT = 'S', CTRL = 'C', ALT = 'A', STRG = 'C' }

local KEYS = {
	MOUSEWHEELUP = 'WU',
	MOUSEWHEELDOWN = 'WD',
	NUMPADPLUS = 'N+',
	NUMPADMINUS = 'N-',
	NUMPADDIVIDE = 'N/',
	NUMPADMULTIPLY = 'N*',
	NUMPADDECIMAL = 'N.',
	NUMPADENTER = 'NE',
	PAGEUP = 'PU',
	PAGEDOWN = 'PD',
	INSERT = 'Ins',
	DELETE = 'Del',
	SPACE = 'Spc',
	SPACEBAR = 'Spc',
	ESCAPE = 'Esc',
	BACKSPACE = 'BkSp',
	CAPSLOCK = 'Caps',
	HOME = 'Hm',
	END = 'End',
}

-- the ones with a number behind them
local NUMBERED = { MOUSEBUTTON = 'M', BUTTON = 'M', NUMPAD = 'N' }

local shortened = {}

local function Shorten(binding)
	local modifiers = ''
	local key = binding:upper()
	local modifier, rest = key:match('^(%a+)%-(.*)$')
	while MODIFIERS[modifier] do
		modifiers = modifiers .. MODIFIERS[modifier]
		key = rest
		modifier, rest = key:match('^(%a+)%-(.*)$')
	end

	local word, number = key:match('^(%a+)(%d+)$')
	local prefix = NUMBERED[word]
	return modifiers .. (KEYS[key] or prefix and prefix .. number or key)
end

function Keybinds.Format(binding)
	if not binding or binding == '' then return nil end
	shortened[binding] = shortened[binding] or Shorten(binding)
	return shortened[binding]
end
