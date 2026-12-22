local _, BUI = ...

local ActionBars = BUI.ActionBars
local GlowManager = BUI.GlowManager
local Plain = ActionBars.Plain
local LibActionButton = LibStub('LibActionButton-1.0-BluUI')

local GLOW_KEY = '_BUIProc'
local GLOW_LAYER = 12
local EVENT_KEY = 'ActionBars.ProcGlow'
local IsSpellOverlayed = C_SpellActivationOverlay.IsSpellOverlayed

local pendingSpells = {}
local pendingAll = false

local function TintGlow(button, color)
	local glow = button['_ProcGlow' .. GLOW_KEY]
	for _, texture in ipairs({ glow.ProcStart, glow.ProcLoop }) do
		texture:SetDesaturated(true)
		texture:SetVertexColor(color[1], color[2], color[3], 1)
	end
end

local function ShowGlow(button)
	if button._buiProcGlow then return end

	local settings = ActionBars.GetSettings()
	local style = GlowManager.STYLES[settings.procGlowStyle] and settings.procGlowStyle or 'proc'
	local color, lines, length = settings.procGlowColor, settings.procGlowLines, nil
	if style == 'pixel' then
		local width, height = button:GetSize()
		length = GlowManager.PixelLength(width, height, lines)
	elseif style == 'autocast' then
		lines = math.max(1, math.floor(lines / 2))
	end

	button._buiProcGlow = style
	GlowManager.Start(button, style, color, settings.procGlowSpeed, lines, settings.procGlowThickness, GLOW_KEY, GLOW_LAYER, length, true)
	if style == 'proc' then TintGlow(button, color) end
	-- the button library puts its own glow up too
	if button.__LBGoverlay then button.__LBGoverlay:Hide() end
end

local function HideGlow(button)
	local style = button._buiProcGlow
	if not style then return end

	button._buiProcGlow = nil
	GlowManager.Stop(button, style, GLOW_KEY)
end

local function IsOverlayed(spellID)
	spellID = Plain(spellID)
	return spellID ~= nil and Plain(IsSpellOverlayed(spellID)) == true
end

local function IsPending(spellID)
	spellID = Plain(spellID)
	return spellID ~= nil and pendingSpells[spellID]
end

-- a flyout glows when anything inside it does
local function AnyButtonSpell(button, test)
	if test(button:GetSpellId()) then return true end
	if button._state_type ~= 'action' or not button._state_action then return false end

	local actionType, flyoutID = GetActionInfo(button._state_action)
	if actionType ~= 'flyout' or not flyoutID then return false end

	local _, _, slotCount = GetFlyoutInfo(flyoutID)
	for slotIndex = 1, slotCount or 0 do
		if test(GetFlyoutSlotInfo(flyoutID, slotIndex)) then return true end
	end
	return false
end

local function SyncGlow(button)
	local wanted = ActionBars.GetSettings().procGlow and BUI.IsModuleEnabled('actionBars') and AnyButtonSpell(button, IsOverlayed)
	if wanted then ShowGlow(button) else HideGlow(button) end
end

function ActionBars.RefreshProcGlow()
	ActionBars.ForEachButton(function(button)
		-- stop it first or a running glow keeps its old look
		HideGlow(button)
		SyncGlow(button)
	end)
end

local QueueSync = BUI.Dispatcher.New(function()
	ActionBars.ForEachButton(function(button)
		if pendingAll or AnyButtonSpell(button, IsPending) then SyncGlow(button) end
	end)
	wipe(pendingSpells)
	pendingAll = false
end)

local function OnOverlayGlowChanged(_, spellID)
	spellID = Plain(spellID)
	-- can't read which spell it was, check them all
	if spellID then pendingSpells[spellID] = true else pendingAll = true end
	QueueSync()
end

BUI.Events:Register('SPELL_ACTIVATION_OVERLAY_GLOW_SHOW', EVENT_KEY, OnOverlayGlowChanged)
BUI.Events:Register('SPELL_ACTIVATION_OVERLAY_GLOW_HIDE', EVENT_KEY, OnOverlayGlowChanged)

LibActionButton.RegisterCallback('ActionBars.Glow', 'OnButtonUpdate', function(_, button)
	if button._buiBar then SyncGlow(button) end
end)
