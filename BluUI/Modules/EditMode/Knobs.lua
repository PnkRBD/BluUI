local _, BUI = ...

local EditMode = BUI.EditMode
local ReadColor = BUI.Power.Shared.ReadColor

-- what the settings box can show for a piece, the lists themselves are with the things
local Knob = {}
EditMode.Knob = Knob

local function New(kind, label, key, extra)
	return Mixin({ kind = kind, label = label, key = key }, extra or {})
end

function Knob.Switch(label, key, extra)
	return New('switch', label, key, extra)
end

function Knob.Slide(label, key, min, max, extra)
	local knob = New('slide', label, key, extra)
	knob.min, knob.max = min, max
	return knob
end

function Knob.Choice(label, key, entries, extra)
	local knob = New('choice', label, key, extra)
	knob.entries = entries
	return knob
end

function Knob.Tint(label, key, extra)
	local knob = New('tint', label, key, extra)
	if knob.hasOpacity == nil then knob.hasOpacity = true end
	return knob
end

-- a color without an opacity
function Knob.Solid(label, key, extra)
	return New('tint', label, key, extra)
end

-- saved as what's hidden, but a switch says what you see
function Knob.Unless(label, key, GetSettings)
	return New('switch', label, nil, {
		get = function() return not GetSettings()[key] end,
		set = function(isOn) GetSettings()[key] = not isOn end,
	})
end

-- nothing saved means it's on
function Knob.OnUnlessOff(label, key, GetSettings)
	return New('switch', label, key, {
		from = GetSettings,
		get = function() return GetSettings()[key] ~= false end,
	})
end

-- saved as 0 to 1
function Knob.Percent(label, key, min, max, GetSettings)
	return Knob.Slide(label, nil, min, max, {
		get = function() return math.round(GetSettings()[key] * 100) end,
		set = function(percent) GetSettings()[key] = percent / 100 end,
	})
end

-- nobody sees your own color under the class color, so picking one turns that off
function Knob.OwnTint(label, key, classKey, GetSettings, extra)
	local knob = Knob.Tint(label, key, extra)
	knob.from = GetSettings
	knob.set = function(...)
		local settings = GetSettings()
		settings[key], settings[classKey] = { ... }, false
	end
	return knob
end

-- the ones saved as colorR, colorG and colorB
function Knob.Channels(label, name, GetSettings, hasOpacity)
	return New('tint', label, nil, {
		hasOpacity = hasOpacity,
		get = function()
			local red, green, blue, alpha = ReadColor(GetSettings(), name)
			return red, green, blue, hasOpacity and alpha or 1
		end,
		set = function(red, green, blue, alpha)
			local settings = GetSettings()
			settings[name .. 'R'], settings[name .. 'G'], settings[name .. 'B'] = red, green, blue
			if hasOpacity then settings[name .. 'A'] = alpha end
		end,
	})
end

local function Through(knob, Write)
	if knob.kind == 'tint' then return function(...) Write(knob.key, { ... }) end end
	return function(value) Write(knob.key, value) end
end

-- for a piece with its settings somewhere else. Write is for a change that goes to several places
function Knob.From(GetSettings, tabs, Write)
	for _, tab in ipairs(tabs) do
		for _, knob in ipairs(tab) do
			if not knob.from and not knob.get then
				knob.from = GetSettings
				if Write then knob.set = Through(knob, Write) end
			end
		end
	end
	return tabs
end
