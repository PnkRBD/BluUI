local _, BUI = ...

local CastBar = BUI.CastBar
local Colors = BUI.Colors
local EditMode = BUI.EditMode
local Knob = EditMode.Knob
local Power = BUI.Power
local Container = Power.Container
local Secondary = Power.Secondary

local GetPrimary, GetSecondary = Power.GetPrimaryDB, Power.GetSecondaryDB

-- what you can change on the power bars, PowerThings.lua says which one goes where
local Lists = {}
EditMode.PowerKnobs = Lists

local TEXT_SIZE = { min = 8, max = 50 }
local NUMBER_SIZE = { min = 10, max = 50 }

local function PrimaryKey()
	return Colors.PowerKey(BUI.ClassPowers.GetPrimaryPowerType())
end

local function ResourceKey()
	return Colors.ResourceKey(Secondary.GetDisplayConfig())
end

-- you can't pick an opacity in here, so the one it has stays
local function SetEverywhere(key, red, green, blue)
	local _, _, _, alpha = Colors.Get(key)
	Colors.Set(key, red, green, blue, alpha)
end

-- most of them come from the Appearance page, those are the same on every bar that shows it
local function MainTint(label, name, GetKey, GetSettings, classKey)
	local own = Knob.Channels(label, name, GetSettings)
	return Knob.Solid(label, nil, {
		get = function()
			local key = GetKey()
			if key then return Colors.Get(key) end
			return own.get()
		end,
		set = function(red, green, blue)
			local key = GetKey()
			if key then SetEverywhere(key, red, green, blue) else own.set(red, green, blue) end
			GetSettings()[classKey] = false
		end,
	})
end

local function PrimaryTint(label)
	return MainTint(label, 'barColor', PrimaryKey, GetPrimary, 'classColorPower')
end

function Lists.PrimaryBar()
	return Knob.From(GetPrimary, {
		{
			name = 'Look',
			Knob.Switch('Class color', 'classColorPower'),
			Knob.Channels('Background', 'barBgColor', GetPrimary, true),
			PrimaryTint('Bar color'),
		},
		{
			name = 'Text',
			Knob.Unless('Number', 'barHideText', GetPrimary),
			Knob.Slide('Text size', 'barTextSize', TEXT_SIZE.min, TEXT_SIZE.max),
			Knob.Channels('Text color', 'barTextColor', GetPrimary),
		},
	})
end

function Lists.PrimaryNumber()
	return { { name = 'Text', Knob.Channels('Text color', 'textColor', GetPrimary) } }
end

local function ResourceTint(label, resource)
	return MainTint(label, resource.prefix .. 'Color', ResourceKey, GetSecondary, 'classColorBar')
end

-- without one of its own the number has the color of the bar
local function NumberTint(label, resource)
	local own = Knob.Channels(label, resource.prefix .. 'TextColor', GetSecondary)
	return Knob.Solid(label, nil, {
		get = function()
			local red, green, blue, alpha = own.get()
			if red then return red, green, blue, alpha end
			return Secondary.GetResourceColor(resource)
		end,
		set = function(...)
			own.set(...)
			GetSecondary().useClassColor = false
		end,
	})
end

-- a color for every totem on the bar. one with charges has more slots than one
local function TotemTints()
	local tints, listed = {}, {}
	for _, slot in ipairs(Secondary.TotemSlots()) do
		if not listed[slot.key] then tints[#tints + 1] = Knob.Channels(C_Spell.GetSpellName(slot.spell), 'totem' .. slot.key .. 'Color', GetSecondary) end
		listed[slot.key] = true
	end
	return tints
end

local function StateTints(resource)
	if resource.id == 'runes' then
		return { Knob.Channels('Ready', 'runeColor', GetSecondary), Knob.Channels('Recharging', 'runeRechargingColor', GetSecondary) }
	end
	if resource.id == 'totems' then return TotemTints() end
	if resource.id == 'stagger' then
		return {
			Knob.Channels('Light, under 30%', 'staggerLightColor', GetSecondary),
			Knob.Channels('Moderate, 30 to 60%', 'staggerModerateColor', GetSecondary),
			Knob.Channels('Heavy, 60% and up', 'staggerHeavyColor', GetSecondary),
		}
	end
end

local function ResourceLook(resource)
	local prefix, states = resource.prefix, StateTints(resource)
	local look = states or { Knob.Switch('Class color', 'classColorBar') }
	look.name = 'Look'
	if resource.id == 'combo' then table.insert(look, Knob.Channels('Charged color', 'comboChargedColor', GetSecondary)) end
	table.insert(look, Knob.Channels('Background', prefix .. 'BgColor', GetSecondary, true))
	if resource.mode == 'point' then table.insert(look, Knob.Slide('Space between', prefix .. 'Spacing', 0, 20)) end
	if not states then table.insert(look, ResourceTint(resource.mode == 'bar' and 'Bar color' or 'Active color', resource)) end
	return look
end

-- for the boxes that fill up: the time on them
local function TimeText(time)
	return {
		name = 'Text',
		Knob.Switch('Cooldown', time.shown),
		Knob.Slide('Text size', time.size, 6, 20),
		Knob.Channels('Text color', time.color, GetSecondary),
	}
end

local function AddShownParts(text, resource, maxKey)
	if resource.id == 'stagger' then table.insert(text, Knob.Switch('Show the value', 'staggerShowValue')) end
	if resource.mode == 'point' then
		table.insert(text, Knob.Switch('Show the maximum', maxKey))
	else
		table.insert(text, Knob.Switch('Show the percent', resource.prefix .. 'ShowPercent'))
	end
end

local function BarTextKey(resource)
	return resource.prefix .. (resource.mode == 'point' and 'CenterTextSize' or 'ValueSize')
end

local function ResourceText(resource)
	local time = Secondary.TIMES[resource.id]
	if time then return TimeText(time) end
	local text = {
		name = 'Text',
		Knob.Unless('Number', resource.prefix .. 'HideBarText', GetSecondary),
		Knob.Slide('Text size', BarTextKey(resource), TEXT_SIZE.min, TEXT_SIZE.max),
		Knob.Channels('Text color', resource.prefix .. 'ValueColor', GetSecondary),
	}
	AddShownParts(text, resource, 'barShowMax')
	return text
end

function Lists.Resource(resource, isNumber)
	if not isNumber then return Knob.From(GetSecondary, { ResourceLook(resource), ResourceText(resource) }) end
	local text = { name = 'Text', Knob.Switch('Class color', 'useClassColor'), NumberTint('Text color', resource) }
	AddShownParts(text, resource, resource.prefix .. 'ShowMax')
	return Knob.From(GetSecondary, { text })
end

local FROM_PRIMARY = { from = GetPrimary }
local FROM_SECONDARY = { from = GetSecondary }

-- a color that's shared has to come last, so those wait in a list of their own
local function AddPrimaryPart(look, shared, text)
	if GetPrimary().barMode then
		table.insert(shared, PrimaryTint('Primary color'))
		table.insert(text, Knob.Unless('Primary number', 'barHideText', GetPrimary))
		table.insert(text, Knob.Slide('Primary size', 'barTextSize', TEXT_SIZE.min, TEXT_SIZE.max, FROM_PRIMARY))
	else
		table.insert(look, Knob.Channels('Primary color', 'textColor', GetPrimary))
		table.insert(text, Knob.Slide('Primary size', 'textSize', NUMBER_SIZE.min, NUMBER_SIZE.max, FROM_PRIMARY))
	end
end

-- runes, stagger and totems have a color for every state, that's too much for in here
local function AddSecondaryPart(look, shared, text, resource)
	if Secondary.IsNumber(resource) then
		local key = resource.id == 'runes' and 'runeTextSize' or 'textSize'
		table.insert(look, NumberTint('Secondary color', resource))
		table.insert(text, Knob.Slide('Secondary size', key, NUMBER_SIZE.min, NUMBER_SIZE.max, FROM_SECONDARY))
		return
	end
	if not StateTints(resource) then table.insert(shared, ResourceTint('Secondary color', resource)) end
	if Secondary.TIMES[resource.id] then return end
	table.insert(text, Knob.Unless('Secondary number', resource.prefix .. 'HideBarText', GetSecondary))
	table.insert(text, Knob.Slide('Secondary size', BarTextKey(resource), TEXT_SIZE.min, TEXT_SIZE.max, FROM_SECONDARY))
end

local function CastBarSettings() return CastBar.GetSettings('player') end

local function BuildStack(parts)
	local look = {
		name = 'Look',
		Knob.Slide('Space between', 'gap', -10, 40),
		Knob.Switch('All the same width', 'matchWidth'),
	}
	local shared, text = {}, { name = 'Text' }
	if parts.primary then AddPrimaryPart(look, shared, text) end
	if parts.resource then AddSecondaryPart(look, shared, text, parts.resource) end
	if parts.castBar then
		table.insert(look, Knob.OwnTint('Cast bar color', 'barColor', 'useClassColor', CastBarSettings))
		table.insert(text, Knob.Slide('Cast bar size', 'textSize', 8, 24, { from = CastBarSettings }))
	end
	tAppendAll(look, shared)
	return #text > 0 and { look, text } or { look }
end

local function LookOf(isBar) return isBar and 'bar' or 'number' end

local parts = {}
local stackKnobs

-- true when something else is in the stack than last time
local function ReadParts()
	local resource = Container.HasMember('secondary') and GetSecondary().enabled and Secondary.GetDisplayConfig()
	local primary = Container.HasMember('primary') and GetPrimary().enabled and LookOf(GetPrimary().barMode)
	local secondary = resource and LookOf(not Secondary.IsNumber(resource))
	local castBar = Container.HasMember('castbar') and CastBarSettings().enabled
	local isSame = resource == parts.resource and primary == parts.primary and secondary == parts.secondary and castBar == parts.castBar
	parts.resource, parts.primary, parts.secondary, parts.castBar = resource, primary, secondary, castBar
	return not isSame
end

function Lists.Stack()
	if ReadParts() or not stackKnobs then stackKnobs = BuildStack(parts) end
	return stackKnobs
end
