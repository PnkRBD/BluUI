local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local oUF = BUI.oUF
local Methods, Events = oUF.Tags.Methods, oUF.Tags.Events

local AbbreviateNumbers = AbbreviateNumbers
local UnitHealthPercent = UnitHealthPercent
local UnitIsConnected = UnitIsConnected
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local IsSecret = BUI.Tools.IsSecretValue
local SafeBool = BUI.Tools.SafeBool

local SCALE_100 = CurveConstants.ScaleTo100
local PERCENT, EXACT_PERCENT = '%d%%', '%.1f%%'
local HEALTH_EVENTS = 'UNIT_HEALTH UNIT_MAXHEALTH UNIT_CONNECTION'
local POWER_EVENTS = 'UNIT_POWER_UPDATE UNIT_MAXPOWER UNIT_DISPLAYPOWER UNIT_CONNECTION'

-- what you can pick, on the page and in edit mode
GroupFrames.HEALTH_FORMATS = {
	{ value = '[blu:hppct]', text = 'Percent, 60%' },
	{ value = '[blu:hppct:1]', text = 'Percent, 60.4%' },
	{ value = '[blu:hp]', text = 'Current, 45k' },
	{ value = '[blu:hp]/[blu:hpmax]', text = 'Current and max, 45k/75k' },
	{ value = '[blu:hpmissing]', text = 'Missing, 30k' },
	{ value = '[blu:absorb]', text = 'Absorb shield, 30k' },
	{ value = '[blu:hp] [blu:absorb]', text = 'Health and absorb' },
}

local function Status(unit)
	if SafeBool(UnitIsConnected(unit)) == false then return 'Offline' end
	if SafeBool(UnitIsDead(unit)) then return 'Dead' end
	if SafeBool(UnitIsGhost(unit)) then return 'Ghost' end
	if SafeBool(UnitIsAFK(unit)) then return 'AFK' end
	if SafeBool(UnitIsDND(unit)) then return 'DND' end
end

-- offline people have no numbers worth showing
local function AddNumberTag(name, events, Value)
	Events[name] = events
	Methods[name] = function(unit)
		if not unit or SafeBool(UnitIsConnected(unit)) == false then return '' end
		return Value(unit)
	end
end

local function ShortOrBlank(number)
	return BUI.Tools.BlankAtZero(number, AbbreviateNumbers(number))
end

local function AddPercentTags(name, events, Read)
	local function Add(tag, pattern)
		AddNumberTag(tag, events, function(unit)
			local percent = Read(unit)
			if percent == nil then return '' end
			return pattern:format(percent)
		end)
	end
	Add(name, PERCENT)
	Add(name .. ':1', EXACT_PERCENT)
end

AddNumberTag('blu:hp', HEALTH_EVENTS, function(unit)
	return AbbreviateNumbers(UnitHealth(unit))
end)

AddNumberTag('blu:hpmax', 'UNIT_MAXHEALTH UNIT_CONNECTION', function(unit)
	return AbbreviateNumbers(UnitHealthMax(unit))
end)

AddPercentTags('blu:hppct', HEALTH_EVENTS, function(unit)
	return UnitHealthPercent(unit, true, SCALE_100)
end)

AddNumberTag('blu:hpmissing', HEALTH_EVENTS, function(unit)
	return ShortOrBlank(UnitHealthMissing(unit))
end)

AddNumberTag('blu:absorb', 'UNIT_ABSORB_AMOUNT_CHANGED UNIT_CONNECTION', function(unit)
	return ShortOrBlank(UnitGetTotalAbsorbs(unit))
end)

AddNumberTag('blu:pwr', POWER_EVENTS, function(unit)
	return AbbreviateNumbers(UnitPower(unit, GroupFrames.DisplayPowerType(unit)))
end)

AddNumberTag('blu:pwrmax', 'UNIT_MAXPOWER UNIT_DISPLAYPOWER UNIT_CONNECTION', function(unit)
	return AbbreviateNumbers(UnitPowerMax(unit, GroupFrames.DisplayPowerType(unit)))
end)

AddPercentTags('blu:pwrpct', POWER_EVENTS, function(unit)
	return UnitPowerPercent(unit, GroupFrames.DisplayPowerType(unit), true, SCALE_100)
end)

Events['blu:status'] = 'UNIT_CONNECTION PLAYER_FLAGS_CHANGED'
Methods['blu:status'] = function(unit)
	local status = unit and Status(unit)
	return status and BUI.UnitFrames.StatusText(status) or ''
end

Events['blu:name'] = 'UNIT_NAME_UPDATE'
Methods['blu:name'] = function(unit)
	local name = unit and UnitName(unit)
	if not name or IsSecret(name) then return '' end
	local limit = GroupFrames.SettingsForFrame(_FRAME).nameMaxLength
	if limit > 0 then return BUI.Tools.TruncateName(name, limit) end
	return name
end

-- a percent on its own skips the tag system, it changes on every health tick
local DIRECT = { ['[blu:hppct]'] = PERCENT, ['[blu:hppct:1]'] = EXACT_PERCENT }

function GroupFrames.DirectHealth(settings)
	return settings.showHpText and DIRECT[settings.hpText.format]
end

local function PaintPercent(text, unit, blank)
	if blank then return text:SetText('') end
	local percent = UnitHealthPercent(unit, true, SCALE_100)
	if percent == nil then return text:SetText('') end
	text:SetFormattedText(text.direct, percent)
end

function GroupFrames.PaintDirectHealth(frame, unit)
	if not frame.HpText.direct then return end
	PaintPercent(frame.HpText, unit, frame.Health.offline or frame.Health.dead)
end

local function Update(frame, _, unit)
	if not unit or frame.__unit ~= unit then return end
	PaintPercent(frame.HpText, unit, not UnitIsConnected(unit) or UnitIsDeadOrGhost(unit))
end

local function ForceUpdate(text)
	Update(text.__owner, 'ForceUpdate', text.__owner.__unit)
end

local function Enable(frame)
	local text, direct = frame.HpText, GroupFrames.DirectHealth(GroupFrames.SettingsForFrame(frame))
	if not text or not direct then return end
	text.__owner = frame
	text.ForceUpdate = ForceUpdate
	text.direct = direct
	return true
end

local function Disable(frame)
	if frame.HpText then frame.HpText.direct = nil end
end

oUF:AddElement('BluHpTextDirect', Update, Enable, Disable)
