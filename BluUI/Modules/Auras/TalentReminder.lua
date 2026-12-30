local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events

local TalentReminder = {}
Auras.TalentReminder = TalentReminder

local EVENT_KEY = 'TalentReminder'

local alert

local function GetDB() return BUI.GetDB().talentReminder end

-- no spec yet at low level
local function Message()
	local index = C_SpecializationInfo.GetSpecialization()
	local spec, name
	if index then spec, name = C_SpecializationInfo.GetSpecializationInfo(index) end
	if not spec then return 'Check Talents' end
	return ('Check Talents (%s - %s)'):format(name, BUI.Tools.ActiveLoadoutName(spec))
end

local function Paint()
	alert.text:SetText(Message())
	alert:Fit()
end

local function AllowedHere()
	local db = GetDB()
	local _, instanceType = IsInInstance()
	if instanceType == 'raid' then return db.inRaids end
	if instanceType == 'party' then return db.inDungeons end
	return db.elsewhere
end

local function Remind()
	if TalentReminder.IsPlacing() or not AllowedHere() then return end
	Paint()
	alert:ShowFor(GetDB().duration)
end

local function OnWorld(_, isLogin, isReload)
	if not isLogin and not isReload and IsInInstance() then Remind() end
end

local function Build()
	if alert then return end
	alert = Auras.CreateTextAlert('BUI_TalentReminder', 300, 40)
	BUI.Dragging.MakeAnchoredAlert(alert, {
		settings = GetDB,
		onRightClick = function() TalentReminder.SetLocked(true) end,
	})
end

function TalentReminder.Disable()
	Events:UnregisterAll(EVENT_KEY)
	if alert then alert:Stop() end
end

function TalentReminder.Refresh()
	local db = GetDB()
	if not db.enabled then return TalentReminder.Disable() end

	Build()
	BUI.Anchor.ApplyPosition(alert, db)
	alert:Style(db.fontSize, db.font, db.textColor)
	BUI.Dragging.SetLocked(alert, db.locked)

	Events:UnregisterAll(EVENT_KEY)
	if db.onReadyCheck then Events:Register('READY_CHECK', EVENT_KEY, Remind) end
	if db.onCountdown then Events:Register('START_PLAYER_COUNTDOWN', EVENT_KEY, Remind) end
	if db.onInstance then Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, OnWorld) end

	if TalentReminder.IsPlacing() then
		Paint()
		alert:Hold()
	else
		alert:Stop()
	end
end

Auras.Add('talentReminder', TalentReminder, { settings = 'talentReminder' })

BUI.Anchor.Follow(EVENT_KEY, function() return GetDB().enabled and alert end, GetDB)
