local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events

local LowHealth = {}
Auras.LowHealth = LowHealth

local EVENT_KEY = 'LowHealth'
local PLAYER_EVENTS = {
	'UNIT_SPELLCAST_START', 'UNIT_SPELLCAST_STOP',
	'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_CHANNEL_STOP',
}
local EVENTS = { 'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED', 'PLAYER_ALIVE', 'PLAYER_UNGHOST' }

local alert

local function GetDB() return BUI.GetDB().auras end

-- reads lowHpPosX and friends as posX
local place = BUI.Anchor.PrefixedSettings(GetDB, 'lowHp')
function LowHealth.Spot() return place end

-- stays quiet while you cast something out of combat
local function IsSuppressed()
	if UnitIsDeadOrGhost('player') then return true end
	if InCombatLockdown() then return false end
	return (UnitCastingInfo('player') or UnitChannelInfo('player')) ~= nil
end

local function Update()
	if LowHealth.IsPlacing() then
		alert:SetAlpha(1)
	elseif IsSuppressed() then
		alert:SetAlpha(0)
	else
		alert:ShowBelow('player', GetDB().lowHpThreshold)
	end
end

local UpdateSoon = BUI.Dispatcher.New(Update)

local function Build()
	if alert then return end
	alert = Auras.CreateTextAlert('BUI_LowHpWarning', 350, 50)
	alert:SetFrameLevel(99)
	BUI.Dragging.MakeAnchoredAlert(alert, {
		settings = LowHealth.Spot,
		isLocked = function() return GetDB().lowHpLocked end,
		onRightClick = function() LowHealth.SetLocked(true) end,
	})
end

function LowHealth.Disable()
	Events:UnregisterAll(EVENT_KEY)
	if alert then alert:Hide() end
end

function LowHealth.Refresh()
	local db = GetDB()
	if not db.lowHpWarning then return LowHealth.Disable() end

	Build()
	alert:Style(db.lowHpFontSize, db.lowHpFont, db.lowHpColor)
	alert.text:SetText(db.lowHpText)
	BUI.Anchor.ApplyPosition(alert, place)
	alert:Fit()
	BUI.Dragging.SetLocked(alert, db.lowHpLocked)

	Events:RegisterUnit('UNIT_HEALTH', 'player', EVENT_KEY, UpdateSoon)
	for _, event in ipairs(PLAYER_EVENTS) do Events:RegisterUnit(event, 'player', EVENT_KEY, Update) end
	for _, event in ipairs(EVENTS) do Events:Register(event, EVENT_KEY, Update) end

	alert:Show()
	Update()
end

Auras.Add('lowHp', LowHealth, { settings = 'auras', key = 'lowHpLocked' })

BUI.Anchor.Follow('Auras.LowHp', function() return GetDB().lowHpWarning and alert end, LowHealth.Spot)
