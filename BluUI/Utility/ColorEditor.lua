local _, BUI = ...

local Engine = BUI.AuraEngine

local Colors = {}
BUI.Colors = Colors

local function Dispel(token)
	return { key = Engine.DispelColorKey(token), label = token, def = Engine.DISPEL_DEFAULTS[token] }
end

Colors.GROUPS = {
	{ name = 'Power', colors = {
		{ key = 'astral', label = 'Astral Power', def = { 0.3, 0.52, 0.9 } },
		{ key = 'energy', label = 'Energy', def = { 1, 0.85, 0.1 } },
		{ key = 'focus', label = 'Focus', def = { 1, 0.5, 0.25 } },
		{ key = 'fury', label = 'Fury', def = { 0.79, 0.26, 0.99 } },
		{ key = 'insanity', label = 'Insanity', def = { 0.4, 0, 0.8 } },
		{ key = 'maelstrom', label = 'Maelstrom', def = { 0, 0.5, 1 } },
		{ key = 'mana', label = 'Mana', def = { 0.2, 0.4, 0.95 } },
		{ key = 'pain', label = 'Pain', def = { 1, 0.61, 0 } },
		{ key = 'rage', label = 'Rage', def = { 0.78, 0.25, 0.25 } },
		{ key = 'runicpower', label = 'Runic Power', def = { 0, 0.82, 1 } },
	} },
	{ name = 'Class Resources', colors = {
		{ key = 'arcane', label = 'Arcane Charges', def = { 0.1, 0.45, 0.95 } },
		{ key = 'chi', label = 'Chi', def = { 0.55, 0.9, 0.7 } },
		{ key = 'combo', label = 'Combo Points', def = { 0.9, 0.3, 0.3 } },
		{ key = 'essence', label = 'Essence', def = { 0.39, 0.78, 0.88 } },
		{ key = 'holypower', label = 'Holy Power', def = { 0.95, 0.9, 0.6 } },
		{ key = 'icicles', label = 'Icicles', def = { 0.455, 0.851, 0.965 } },
		{ key = 'mw', label = 'Maelstrom Weapon', def = { 0, 0.5, 1 } },
		{ key = 'soulfrag', label = 'Soul Fragments', def = { 0.74, 0.27, 0.99 } },
		{ key = 'soulshards', label = 'Soul Shards', def = { 0.58, 0.36, 0.62 } },
	} },
	{ name = 'Dispel Types', colors = {
		Dispel('Bleed'),
		Dispel('Curse'),
		Dispel('Disease'),
		Dispel('Magic'),
		Dispel('Poison'),
	} },
}

local POWER_KEYS = {
	[Enum.PowerType.Mana] = 'mana',
	[Enum.PowerType.Rage] = 'rage',
	[Enum.PowerType.Focus] = 'focus',
	[Enum.PowerType.Energy] = 'energy',
	[Enum.PowerType.RunicPower] = 'runicpower',
	[Enum.PowerType.LunarPower] = 'astral',
	[Enum.PowerType.Maelstrom] = 'maelstrom',
	[Enum.PowerType.Insanity] = 'insanity',
	[Enum.PowerType.Fury] = 'fury',
	[Enum.PowerType.Pain] = 'pain',
}
local RESOURCE_KEYS = {
	combo = 'combo',
	holy = 'holypower',
	arcane = 'arcane',
	shard = 'soulshards',
	soulFrags = 'soulfrag',
	vengeanceFrags = 'soulfrag',
	chi = 'chi',
	essence = 'essence',
	mwStacks = 'mw',
	icicles = 'icicles',
}

local entries = {}
for _, group in ipairs(Colors.GROUPS) do
	for _, entry in ipairs(group.colors) do entries[entry.key] = entry end
end

local filledStore

-- the bars ask for a color all day, so fill in the missing ones once per profile
function Colors.GetStore()
	local settings = BUI.GetDB()
	settings.colors = settings.colors or {}
	local store = settings.colors
	if store == filledStore then return store end

	for key, entry in pairs(entries) do
		if not store[key] then
			local red, green, blue = unpack(entry.def)
			store[key] = { r = red, g = green, b = blue, a = 1 }
		end
	end
	filledStore = store
	return store
end

function Colors.Get(key)
	local color = Colors.GetStore()[key]
	return color.r, color.g, color.b, color.a or 1
end

function Colors.Default(key)
	local red, green, blue = unpack(entries[key].def)
	return red, green, blue, 1
end

function Colors.Set(key, red, green, blue, alpha)
	local color = Colors.GetStore()[key]
	color.r, color.g, color.b, color.a = red, green, blue, alpha
end

function Colors.Reset(key)
	Colors.Set(key, Colors.Default(key))
end

function Colors.ResetGroup(name)
	for _, group in ipairs(Colors.GROUPS) do
		if group.name == name then
			for _, entry in ipairs(group.colors) do Colors.Reset(entry.key) end
		end
	end
end

-- the picker never hands back exactly the same number
function Colors.IsSame(red, green, blue, otherRed, otherGreen, otherBlue)
	return math.abs(red - otherRed) + math.abs(green - otherGreen) + math.abs(blue - otherBlue) < 0.01
end

function Colors.IsChanged(key)
	local red, green, blue, alpha = Colors.Get(key)
	return alpha < 0.99 or not Colors.IsSame(red, green, blue, Colors.Default(key))
end

function Colors.IsGroupChanged(group)
	for _, entry in ipairs(group.colors) do
		if Colors.IsChanged(entry.key) then return true end
	end
	return false
end

function Colors.PowerKey(powerType)
	return POWER_KEYS[powerType]
end

function Colors.ResourceKey(resource)
	return RESOURCE_KEYS[resource.id] or POWER_KEYS[resource.power]
end

function BUI.ApplyColors()
	Engine.InvalidateDispelPalette()
	BUI.Power.Primary.Apply()
	BUI.Power.Secondary.UpdateAppearance()
	BUI.UnitFrames:Refresh()
	BUI.UnitFrames.RefreshDispelPreview()
	BUI.GroupFrames.RefreshColors()
	BUI.GroupFrames.RestyleAllDispelBadges()
	Engine.RepaintDispelBorders()
	BUI.BuffFrames.Refresh()
end
