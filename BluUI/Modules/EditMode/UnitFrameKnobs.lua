local _, BUI = ...

local EditMode = BUI.EditMode
local GroupFrames = BUI.GroupFrames
local Knob = EditMode.Knob
local UnitFrames = BUI.UnitFrames

local TEXT_SIZE = { min = 8, max = 20 }
local AURA_SIZE = { min = 12, max = 80 }
local GROUP_TEXT_SIZE = { min = 6, max = 28 }
local GROUP_AURA_SIZE = { min = 10, max = 48 }
local ROLE_SIZE = { min = 6, max = 48 }

local PORTRAITS = {
	{ value = 'none', text = 'None' },
	{ value = 'inside', text = 'Inside the frame' },
	{ value = 'behind', text = 'Behind the bar' },
}
local OFF = 'off'
local HEALTH_TEXTS = { { value = OFF, text = 'Off' } }
tAppendAll(HEALTH_TEXTS, GroupFrames.HEALTH_FORMATS)

local HAS_PORTRAIT = { player = true, target = true }

-- target and pet can copy the player, then what you change on one of them is for all of them
local function WriteUnit(unit, key, value)
	local settings = UnitFrames.GetSettings()
	settings[unit][key] = value
	local copies = settings._syncStash
	if not copies or unit ~= 'player' and not copies[unit] then return end
	settings.player[key] = value
	for copy in pairs(copies) do settings[copy][key] = value end
end

-- the same size as all the others means it goes along with those again
local function UnitTextSize(unit, label, key)
	return Knob.Slide(label, nil, TEXT_SIZE.min, TEXT_SIZE.max, {
		get = function() return UnitFrames.TextSetting(UnitFrames.GetUnitSettings(unit), key) end,
		set = function(size)
			if size == UnitFrames.GetSettings()[key] then size = nil end
			WriteUnit(unit, key, size)
		end,
	})
end

-- some units never had these saved
local function AuraSwitch(unit, label, key)
	return Knob.Switch(label, nil, {
		get = function() return UnitFrames.GetUnitSettings(unit)[key] == true end,
		set = function(isOn) WriteUnit(unit, key, isOn) end,
	})
end

local function AuraSize(unit, label, key)
	return Knob.Slide(label, nil, AURA_SIZE.min, AURA_SIZE.max, {
		get = function()
			local settings = UnitFrames.GetUnitSettings(unit)
			return settings[key] or settings.auraIconSize
		end,
		set = function(size) WriteUnit(unit, key, size) end,
	})
end

-- one color for all of them, only the pet has its own. both are saved with the module, not with the unit
local FROM_MODULE = { from = UnitFrames.GetSettings }
local ALL_COLORS = {
	Knob.Switch('Class colors', 'classColorHealth', FROM_MODULE),
	Knob.OwnTint('Health', 'healthColor', 'classColorHealth', UnitFrames.GetSettings),
	Knob.Tint('Background', 'bgColor', FROM_MODULE),
	Knob.Tint('Border', 'borderColor', FROM_MODULE),
}
local PET_COLORS = {
	Knob.Tint('Health', 'petHealthColor', FROM_MODULE),
	Knob.Tint('Background', 'petBgColor', FROM_MODULE),
	Knob.Tint('Power', 'petPowerColor', FROM_MODULE),
	Knob.Tint('Border', 'petBorderColor', FROM_MODULE),
}

local function UnitLook(unit)
	local look = { name = 'Look', Knob.Switch('Power bar', 'showPower'), Knob.Slide('Power height', 'powerHeight', 1, 20) }
	if HAS_PORTRAIT[unit] then table.insert(look, Knob.Choice('Portrait', 'portrait', PORTRAITS)) end
	if unit == 'boss' then table.insert(look, Knob.Slide('Space between', 'spacing', 0, 100)) end
	tAppendAll(look, unit == 'pet' and PET_COLORS or ALL_COLORS)
	return look
end

local function UnitText(unit)
	local text = { name = 'Text', Knob.Switch('Name', 'showName'), UnitTextSize(unit, 'Name size', 'nameTextSize') }
	if unit ~= 'pet' then table.insert(text, Knob.Switch('Class color name', 'classColorName')) end
	tAppendAll(text, {
		Knob.Switch('Health text', 'showHealthText'),
		UnitTextSize(unit, 'Health text size', 'healthTextSize'),
		Knob.Switch('Power text', 'showPowerText'),
		UnitTextSize(unit, 'Power text size', 'powerTextSize'),
	})
	return text
end

local function UnitIcons(unit)
	local icons = { name = 'Icons' }
	if UnitFrames.AURA_UNITS[unit] then
		tAppendAll(icons, {
			AuraSwitch(unit, 'Buffs', 'showBuffs'), AuraSize(unit, 'Buff size', 'buffIconSize'),
			AuraSwitch(unit, 'Debuffs', 'showDebuffs'), AuraSize(unit, 'Debuff size', 'debuffIconSize'),
		})
	end
	table.insert(icons, Knob.Switch('Raid icon', nil, {
		get = function() return not UnitFrames.GetUnitSettings(unit).hideRaidIcon end,
		set = function(isOn) WriteUnit(unit, 'hideRaidIcon', not isOn) end,
	}))
	return icons
end

function EditMode.UnitFrameKnobs(unit)
	local function GetSettings() return UnitFrames.GetUnitSettings(unit) end
	local function Write(key, value) WriteUnit(unit, key, value) end
	return Knob.From(GetSettings, { UnitLook(unit), UnitText(unit), UnitIcons(unit) }, Write)
end

-- below 100 only does something with the transparent look, so that comes on with it
local function HealthFill(GetSettings)
	return Knob.Slide('Health fill', nil, 0, 100, {
		get = function()
			local settings = GetSettings()
			return settings.transparentHealth and settings.healthOpacity or 100
		end,
		set = function(percent)
			local settings = GetSettings()
			settings.transparentHealth = settings.transparentHealth or percent < 100
			settings.healthOpacity = percent
		end,
	})
end

-- a solid bar never shows this color, so that needs the transparent look too
local function MissingHealth(GetSettings)
	return Knob.Tint('Missing health', 'bgColor', {
		from = GetSettings,
		set = function(...)
			local settings = GetSettings()
			settings.bgColor = { ... }
			if not settings.transparentHealth then settings.transparentHealth, settings.healthOpacity = true, 100 end
		end,
	})
end

local function HealthText(GetSettings)
	return Knob.Choice('Health text', nil, HEALTH_TEXTS, {
		get = function()
			local settings = GetSettings()
			return settings.showHpText and settings.hpText.format or OFF
		end,
		set = function(format)
			local settings = GetSettings()
			settings.showHpText = format ~= OFF
			if settings.showHpText then settings.hpText.format = format end
		end,
	})
end

function EditMode.GroupFrameKnobs(section)
	local function GetSettings() return GroupFrames.GetDB()[section] end
	-- name, hpText, buffs and such have a table of their own in there
	local function Part(name)
		return { from = function() return GetSettings()[name] end }
	end

	local look = { name = 'Look', Knob.Switch('Class colors', 'useClassColor'), HealthFill(GetSettings) }
	local text = {
		name = 'Text',
		Knob.Switch('Names', 'showName'),
		Knob.Slide('Name size', 'size', GROUP_TEXT_SIZE.min, GROUP_TEXT_SIZE.max, Part('name')),
		HealthText(GetSettings),
		Knob.Slide('Health text size', 'size', GROUP_TEXT_SIZE.min, GROUP_TEXT_SIZE.max, Part('hpText')),
	}
	if section == 'party' then
		tAppendAll(look, { MissingHealth(GetSettings), Knob.Tint('Border', 'borderColor') })
		table.insert(text, Knob.Switch('Mythic+ key', 'showKeystone'))
	end
	tAppendAll(look, {
		Knob.Switch('Shields', 'enabled', Part('absorb')),
		Knob.Switch('Power bar', 'showPower'),
		Knob.Slide('Space between', 'spacing', 0, 40),
	})
	if section == 'raid' then
		tAppendAll(look, { Knob.Slide('Group spacing', 'groupSpacing', 0, 40), Knob.Slide('Groups per row', 'groupsPerRow', 1, 8) })
	end

	return Knob.From(GetSettings, { look, text, {
		name = 'Icons',
		Knob.Switch('Role', 'enabled', Part('roleIcon')),
		Knob.Slide('Role size', 'size', ROLE_SIZE.min, ROLE_SIZE.max, Part('roleIcon')),
		Knob.Switch('Leader', 'enabled', Part('leaderIcon')),
		Knob.Switch('Buffs', 'enabled', Part('buffs')),
		Knob.Slide('Buff size', 'size', GROUP_AURA_SIZE.min, GROUP_AURA_SIZE.max, Part('buffs')),
		Knob.Switch('Debuffs', 'enabled', Part('debuffs')),
		Knob.Slide('Debuff size', 'size', GROUP_AURA_SIZE.min, GROUP_AURA_SIZE.max, Part('debuffs')),
	} })
end
