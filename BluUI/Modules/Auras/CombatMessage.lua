local _, BUI = ...

local Auras = BUI.Auras

local CombatMessage = {}
BUI.CombatMessage = CombatMessage

local EVENT_KEY = 'CombatMessage'

local alert

local function GetDB() return BUI.GetDB().combatMessage end

local function Paint(entering)
	local db = GetDB()
	alert.text:SetText(entering and '+ Combat' or '- Combat')
	alert.text:SetTextColor(unpack(entering and db.enterColor or db.leaveColor))
end

local function OnCombat(event)
	if CombatMessage.IsPlacing() then return end
	Paint(event == 'PLAYER_REGEN_DISABLED')
	alert:ShowFor(GetDB().fadeTime)
end

local function Build()
	if alert then return end
	alert = Auras.CreateTextAlert('BUI_CombatMessage', 120, 30)
	BUI.Dragging.MakeAnchoredAlert(alert, {
		settings = GetDB,
		onRightClick = function() CombatMessage.SetLocked(true) end,
	})
end

function CombatMessage.Disable()
	BUI.Events:UnregisterAll(EVENT_KEY)
	if alert then alert:Stop() end
end

function CombatMessage.Refresh()
	local db = GetDB()
	if not db.enabled then return CombatMessage.Disable() end

	Build()
	BUI.Anchor.ApplyPosition(alert, db)
	BUI.Pixel.ApplyFont(alert.text, db.fontSize, BUI.GetModuleFont(db))
	BUI.Dragging.SetLocked(alert, db.locked)
	BUI.Events:Register('PLAYER_REGEN_DISABLED', EVENT_KEY, OnCombat)
	BUI.Events:Register('PLAYER_REGEN_ENABLED', EVENT_KEY, OnCombat)

	-- keeps one up so you can drag it
	if CombatMessage.IsPlacing() then
		Paint(true)
		alert:Hold()
	else
		alert:Stop()
	end
end

Auras.Add('combatMessage', CombatMessage, { settings = 'combatMessage' })

BUI.Anchor.Follow('CombatMessage', function() return GetDB().enabled and alert end, GetDB)
