local _, BUI = ...

local Auras = BUI.Auras

local DurabilityWarning = {}
Auras.DurabilityWarning = DurabilityWarning

local EVENT_KEY = 'DurabilityWarning'

local alert
local previewing = false

local function GetDB() return BUI.GetDB().durabilityWarning end

local function Update()
	local db = GetDB()
	local percent = BUI.Tools.LowestDurability()
	if percent > db.threshold and not previewing and not DurabilityWarning.IsPlacing() then
		alert:Hide()
		return
	end
	alert.text:SetText(db.showPercent and ('%s %d%%'):format(db.text, percent) or db.text)
	alert:Fit()
	alert:Show()
end

local UpdateSoon = BUI.Dispatcher.New(function()
	if GetDB().enabled then Update() end
end)

local function Build()
	if alert then return end
	alert = Auras.CreateTextAlert('BUI_DurabilityWarning', 200, 40)
	BUI.Dragging.MakeAnchoredAlert(alert, {
		settings = GetDB,
		onRightClick = function() DurabilityWarning.SetLocked(true) end,
	})
end

function DurabilityWarning.Disable()
	BUI.Events:UnregisterAll(EVENT_KEY)
	if alert then alert:Hide() end
end

function DurabilityWarning.Refresh()
	local db = GetDB()
	if not db.enabled then return DurabilityWarning.Disable() end

	Build()
	BUI.Anchor.ApplyPosition(alert, db)
	alert:Style(db.fontSize, db.font, db.textColor)
	BUI.Dragging.SetLocked(alert, db.locked)
	BUI.Events:Register('UPDATE_INVENTORY_DURABILITY', EVENT_KEY, UpdateSoon)
	BUI.Events:Register('PLAYER_EQUIPMENT_CHANGED', EVENT_KEY, UpdateSoon)
	Update()
end

-- on while the threshold popup is open, so you see what you're setting
function DurabilityWarning.SetPreview(on)
	previewing = on
	if GetDB().enabled and alert then Update() end
end

Auras.Add('durabilityWarning', DurabilityWarning, { settings = 'durabilityWarning' })

BUI.Anchor.Follow(EVENT_KEY, function() return GetDB().enabled and alert end, GetDB)
