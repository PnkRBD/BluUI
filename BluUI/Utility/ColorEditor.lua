local _, BUI = ...

local Engine = BUI.AuraEngine

local Colors = {}
BUI.Colors = Colors

local function Dispel(token)
	return { key = Engine.DispelColorKey(token), label = token, def = Engine.DISPEL_DEFAULTS[token] }
end

local GROUPS = {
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
for _, group in ipairs(GROUPS) do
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

local function Reset(key)
	local color = Colors.GetStore()[key]
	color.r, color.g, color.b, color.a = Colors.Default(key)
end

function Colors.ResetGroup(name)
	for _, group in ipairs(GROUPS) do
		if group.name == name then
			for _, entry in ipairs(group.colors) do Reset(entry.key) end
		end
	end
end

local function Card(entry)
	local color = Colors.GetStore()[entry.key]
	return {
		label = entry.label,
		def = entry.def,
		get = function() return color.r, color.g, color.b, color.a end,
		set = function(red, green, blue, alpha) color.r, color.g, color.b, color.a = red, green, blue, alpha end,
		reset = function() Reset(entry.key) end,
	}
end

-- the page sorts these, so it can't have ours
function Colors.BuildCards()
	local cards = {}
	for groupIndex, group in ipairs(GROUPS) do
		local colors = {}
		for index, entry in ipairs(group.colors) do colors[index] = Card(entry) end
		cards[groupIndex] = { name = group.name, colors = colors }
	end
	return cards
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
