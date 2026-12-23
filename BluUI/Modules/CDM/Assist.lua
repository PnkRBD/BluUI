local _, BUI = ...

local CDM = BUI.CDM
local Events = BUI.Events
local LibCustomGlow = LibStub('LibCustomGlow-1.0')

local EVENT_KEY = 'CDM.Assist'
local GLOW_KEY = '_BUIAssist'

local CAST_EVENTS = {
	'UNIT_SPELLCAST_START', 'UNIT_SPELLCAST_STOP', 'UNIT_SPELLCAST_CHANNEL_START', 'UNIT_SPELLCAST_CHANNEL_STOP',
}

local glowSettings = { duration = 1, key = GLOW_KEY, frameLevel = 14, startAnim = false }

local hooked = false
local litSpell, litIcon

local function IsEnabled()
	return GetCVarBool('assistedCombatHighlight')
end

local function ClearHighlight()
	if litIcon then BUI.GlowManager.Stop(litIcon, 'proc', GLOW_KEY) end
	litIcon = nil
end

local function Highlight(spellID)
	if not IsEnabled() or CDM.HighlightsSuppressed() then spellID = nil end
	if spellID == litSpell then return end
	litSpell = spellID

	local icon = spellID and CDM.FindIconForSpell(spellID, true) or nil
	if icon == litIcon then return end
	ClearHighlight()
	litIcon = icon
	if not icon then return end
	glowSettings.color = BUI.GetDB().cdm.assist.color
	LibCustomGlow.ProcGlow_Start(icon, glowSettings)
end

local function HighlightSuggestion()
	Highlight(AssistedCombatManager.lastNextCastSpellID)
end

-- same spell, but the icon could have moved
CDM.RecheckAssistHighlight = BUI.Dispatcher.New(function()
	litSpell = false
	HighlightSuggestion()
end)

local function InstallHooks()
	hooked = true
	hooksecurefunc(AssistedCombatManager, 'UpdateAllAssistedHighlightFramesForSpell', function(_, spellID) Highlight(spellID) end)
	EventRegistry:RegisterCallback('AssistedCombatManager.OnSetUseAssistedHighlight', CDM.RefreshAssistHighlight, {})
	CDM.OnTrackedIconsChanged(CDM.RecheckAssistHighlight)
end

local function UpdateEvents()
	if not IsEnabled() then return Events:UnregisterAll(EVENT_KEY) end
	for _, event in ipairs({ 'PLAYER_DEAD', 'PLAYER_UNGHOST', 'PLAYER_ALIVE' }) do Events:Register(event, EVENT_KEY, HighlightSuggestion) end
	for _, event in ipairs(CAST_EVENTS) do Events:RegisterUnit(event, 'player', EVENT_KEY, HighlightSuggestion) end
end

function CDM.RefreshAssistHighlight()
	if not hooked then InstallHooks() end
	UpdateEvents()
	ClearHighlight()
	litSpell = nil
	HighlightSuggestion()
end

CDM.InitAssistHighlight = CDM.RefreshAssistHighlight
