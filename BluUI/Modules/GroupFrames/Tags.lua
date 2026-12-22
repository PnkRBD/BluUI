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
local HEALTH_EVENTS = 'UNIT_HEALTH UNIT_MAXHEALTH UNIT_CONNECTION'
local POWER_EVENTS = 'UNIT_POWER_UPDATE UNIT_MAXPOWER UNIT_DISPLAYPOWER UNIT_CONNECTION'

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

local function Percent(percent)
	if percent == nil then return '' end
	return ('%d%%'):format(percent)
end

AddNumberTag('blu:hp', HEALTH_EVENTS, function(unit)
	return AbbreviateNumbers(UnitHealth(unit))
end)

AddNumberTag('blu:hpmax', 'UNIT_MAXHEALTH UNIT_CONNECTION', function(unit)
	return AbbreviateNumbers(UnitHealthMax(unit))
end)

AddNumberTag('blu:hppct', HEALTH_EVENTS, function(unit)
	return Percent(UnitHealthPercent(unit, true, SCALE_100))
end)

AddNumberTag('blu:hpmissing', HEALTH_EVENTS, function(unit)
	local missing = UnitHealthMissing(unit)
	if IsSecret(missing) then
		-- can't compare a secret with 0, Blizzard's helper can
		local text = C_StringUtil.TruncateWhenZero(missing)
		if IsSecret(text) or text == '' then return text end
	elseif missing <= 0 then
		return ''
	end
	return AbbreviateNumbers(missing)
end)

AddNumberTag('blu:absorb', 'UNIT_ABSORB_AMOUNT_CHANGED UNIT_CONNECTION', function(unit)
	local absorb = UnitGetTotalAbsorbs(unit)
	if not IsSecret(absorb) and absorb <= 0 then return '' end
	return AbbreviateNumbers(absorb)
end)

AddNumberTag('blu:pwr', POWER_EVENTS, function(unit)
	return AbbreviateNumbers(UnitPower(unit, GroupFrames.DisplayPowerType(unit)))
end)

AddNumberTag('blu:pwrmax', 'UNIT_MAXPOWER UNIT_DISPLAYPOWER UNIT_CONNECTION', function(unit)
	return AbbreviateNumbers(UnitPowerMax(unit, GroupFrames.DisplayPowerType(unit)))
end)

AddNumberTag('blu:pwrpct', POWER_EVENTS, function(unit)
	return Percent(UnitPowerPercent(unit, GroupFrames.DisplayPowerType(unit), true, SCALE_100))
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

-- plain percent skips the tag system, it changes on every health tick
function GroupFrames.IsDirectHealth(settings)
	return settings.showHpText and settings.hpText.format == '[blu:hppct]'
end

local function PaintPercent(text, unit, blank)
	if blank then return text:SetText('') end
	local percent = UnitHealthPercent(unit, true, SCALE_100)
	if percent == nil then return text:SetText('') end
	text:SetFormattedText('%.0f%%', percent)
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
	local text = frame.HpText
	if not text or not GroupFrames.IsDirectHealth(GroupFrames.SettingsForFrame(frame)) then return end
	text.__owner = frame
	text.ForceUpdate = ForceUpdate
	text.direct = true
	return true
end

local function Disable(frame)
	if frame.HpText then frame.HpText.direct = nil end
end

oUF:AddElement('BluHpTextDirect', Update, Enable, Disable)
