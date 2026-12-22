local _, BUI = ...

local BuffTracking = BUI.BuffTracking
local BeastCycle = BuffTracking.BeastCycle
local CDM = BUI.CDM
local Engine = BUI.AuraEngine
local Events = BUI.Events
local Pixel = BUI.Pixel
local Scheduler = BUI.Scheduler

local KillCommandOverlay = {}
BuffTracking.KillCommandOverlay = KillCommandOverlay

local EVENT_KEY = 'BuffTrackingKCO'
local WAKE_KEY = 'KCO.Wake'
-- beast mastery and survival have their own
local KILL_COMMANDS = { 34026, 259489 }
local PREVIEW_READY_SECONDS = 4
local PREVIEW_TICK_SECONDS = 8

local icon, overlay
-- look for the icon again and restyle on the next pass
local stale = true
local previewing = false
local previewIndex = 1
local started = false
local awake = false
local QueueSync

local function GetSettings() return BUI.GetDB().killCommandOverlay end

local function IsKillCommand(candidate)
	for _, spellID in ipairs(KILL_COMMANDS) do
		if CDM.IconMatchesSpell(candidate, spellID) then return true end
	end
	return false
end

local function FindIcon()
	for _, spellID in ipairs(KILL_COMMANDS) do
		local found = CDM.FindIconForSpell(spellID, true)
		if found then return found end
	end
end

local function CreateOverlay()
	local frame = CreateFrame('Frame', nil, UIParent)
	local cooldown = CreateFrame('Cooldown', nil, frame, 'CooldownFrameTemplate')
	cooldown:SetAllPoints()
	return {
		frame = frame,
		-- only the preview uses this one, live it's a Blizzard aura button
		cooldown = cooldown,
		beast = frame:CreateFontString(nil, 'OVERLAY', nil, 7),
		timer = Engine.NewAuraDriver(frame),
	}
end

local function StyleTimer(cooldown)
	local settings = GetSettings()
	local color, anchor = settings.timerColor, settings.timerAnchor
	cooldown:SetDrawSwipe(false)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(false)
	cooldown:SetCountdownMillisecondsThreshold(settings.showDecimals and settings.decimalThreshold or 0)

	local number = BUI.Tools.CooldownFontString(cooldown)
	if not number then return end
	BUI.SetFont(number, BUI.GetGlobalFont(), settings.timerSize, 'OUTLINE')
	number:SetTextColor(color.r, color.g, color.b, 1)
	number:ClearAllPoints()
	number:SetPoint(anchor, icon.Icon, anchor, Pixel.Scale(settings.timerOffsetX), Pixel.Scale(settings.timerOffsetY))
end

local function TimerStamp(settings)
	local color = settings.timerColor
	return table.concat({
		settings.timerSize, settings.timerAnchor, settings.timerOffsetX, settings.timerOffsetY,
		settings.showDecimals and settings.decimalThreshold or 0,
		('%.2f:%.2f:%.2f'):format(color.r, color.g, color.b),
		BUI.GetGlobalFont(), math.floor(icon:GetWidth() + 0.5),
	}, '|')
end

local function SyncTimer(wanted)
	-- an icon that was never laid out is 0 wide
	local width, height = icon:GetSize()
	if width <= 0 then width = 40 end
	if height <= 0 then height = 40 end
	Engine.SyncAuraCooldownDriver(overlay.timer, wanted, BeastCycle.SPELLS, overlay.stamp, width, height, StyleTimer)
end

local function PlaceOverlay(settings)
	local frame, beast = overlay.frame, overlay.beast
	frame:SetFrameStrata(icon:GetFrameStrata())
	frame:SetFrameLevel(icon:GetFrameLevel() + CDM.GLOW_LAYER + 1)
	frame:SetAllPoints(icon)
	frame:Show()

	StyleTimer(overlay.cooldown)
	Pixel.ApplyFont(beast, settings.beastSize, BUI.GetGlobalFont(), 'OUTLINE')
	beast:ClearAllPoints()
	beast:SetPoint(settings.beastAnchor, icon.Icon, settings.beastAnchor, Pixel.Scale(settings.beastOffsetX), Pixel.Scale(settings.beastOffsetY))

	overlay.stamp = TimerStamp(settings)
	if overlay.icon ~= icon then overlay.timer.stamp = nil end
	overlay.icon = icon
	-- made ahead of time, it can't be made while auras are secret
	SyncTimer(settings.showTimer and not previewing)
end

local function CheckIcon(settings)
	if icon and not IsKillCommand(icon) then stale = true end
	if not stale then return end
	stale = false
	icon = FindIcon()
	if not icon then return end
	overlay = overlay or CreateOverlay()
	PlaceOverlay(settings)
end

local function ShowBeast(beast)
	overlay.beast:SetShown(beast ~= nil)
	if not beast then return end
	local color = BeastCycle.Color(beast)
	overlay.beast:SetText(beast.short)
	overlay.beast:SetTextColor(color.r, color.g, color.b, 1)
end

local function PaintPreview(settings)
	local elapsed = GetTime() % (PREVIEW_READY_SECONDS + PREVIEW_TICK_SECONDS)
	local start, seconds = GetTime() - elapsed, PREVIEW_READY_SECONDS
	local ready = elapsed < PREVIEW_READY_SECONDS
	if not ready then start, seconds = start + PREVIEW_READY_SECONDS, PREVIEW_TICK_SECONDS end

	overlay.frame:Show()
	overlay.cooldown:SetCooldown(start, seconds)
	overlay.cooldown:SetShown(settings.showTimer)
	SyncTimer(false)
	ShowBeast(ready and settings.showBeastName and BeastCycle.BEASTS[previewIndex] or nil)
end

-- true while there is something to keep an eye on
local function Paint()
	local settings = GetSettings()
	local wanted = settings.enabled or previewing
	if wanted then CheckIcon(settings) end
	if not overlay then return false end
	if not wanted or not icon then
		overlay.frame:Hide()
		if icon then SyncTimer(false) end
		return false
	end
	if previewing then
		PaintPreview(settings)
		return true
	end

	overlay.cooldown:Hide()
	BeastCycle.Poll()
	local phase = BeastCycle.Phase()
	if phase == 'off' then
		ShowBeast(nil)
		return false
	end
	overlay.frame:SetShown(icon:IsShown())
	if not icon:IsShown() then return false end

	SyncTimer(settings.showTimer)
	ShowBeast(settings.showBeastName and BeastCycle.ReadyBeast() or nil)
	return true
end

local function Sync()
	Scheduler.SetUpdateEnabled(EVENT_KEY, Paint())
	local wanted = previewing or (GetSettings().enabled and BeastCycle.IsTalented())
	if wanted == awake then return end
	awake = wanted
	if wanted then
		Events:RegisterUnit('UNIT_AURA', 'player', WAKE_KEY, QueueSync)
		Events:Register('SPELL_UPDATE_COOLDOWN', WAKE_KEY, QueueSync)
	else
		Events:UnregisterAll(WAKE_KEY)
	end
end

QueueSync = BUI.Dispatcher.New(Sync)

local function MarkStale()
	stale = true
end

local function Recheck()
	stale = true
	QueueSync()
end

function KillCommandOverlay.Refresh()
	-- only hunters with the module on get this far
	if not started then return end
	stale = true
	Sync()
end

function KillCommandOverlay.StartPreview()
	previewing = true
	previewIndex = previewIndex % #BeastCycle.BEASTS + 1
	Sync()
end

function KillCommandOverlay.StopPreview()
	previewing = false
	Sync()
end

function KillCommandOverlay.IsPreviewing() return previewing end

if not BuffTracking.Hunter.PlayerIsHunter then return end

Events:OnLogin(EVENT_KEY, function()
	started = true
	Scheduler.RegisterUpdate(EVENT_KEY, Sync, 1, false)
	CDM.OnTrackedIconsChanged(function(viewer)
		if viewer ~= 'buffs' then Recheck() end
	end)
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', EVENT_KEY, Recheck)
	Events:Register('TRAIT_CONFIG_UPDATED', EVENT_KEY, Recheck)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, Recheck)
	Events:Register('PLAYER_REGEN_DISABLED', EVENT_KEY, MarkStale)
	Events:Register('PLAYER_REGEN_ENABLED', EVENT_KEY, Recheck)
	Events:Register('COOLDOWN_VIEWER_DATA_LOADED', EVENT_KEY, Recheck)
	KillCommandOverlay.Refresh()
end, 'buffTracking')
