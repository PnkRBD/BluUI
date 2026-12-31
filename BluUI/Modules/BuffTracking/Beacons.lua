local _, BUI = ...

local BuffTracking = BUI.BuffTracking
local Display = BuffTracking.Display
local Engine = BUI.AuraEngine
local Events = BUI.Events
local Tools = BUI.Tools
local IsSpellKnown = C_SpellBook.IsSpellKnown

if select(2, UnitClass('player')) ~= 'PALADIN' then return end

local HOLY = 1
-- takes the place of the other two and only lasts seconds, so its reminder is for casting it
local BEACON_OF_VIRTUE = 200025
local WINDOW_WIDTH = 1200

local BEACONS = {
	{ key = 'paladinBeaconOfLight', frame = 'BUI_PaladinBeaconOfLight', spell = 53563 },
	{ key = 'paladinBeaconOfFaith', frame = 'BUI_PaladinBeaconOfFaith', spell = 156910 },
}
local EVENTS = {
	'GROUP_ROSTER_UPDATE', 'PLAYER_ENTERING_WORLD', 'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED',
	'PLAYER_UPDATE_RESTING', 'ZONE_CHANGED_NEW_AREA', 'PLAYER_DEAD', 'PLAYER_ALIVE', 'PLAYER_UNGHOST',
}

local function IsWanted(settings)
	if not settings.showText or UnitIsDeadOrGhost('player') then return false end
	if settings.showOnlyInCombat and not Display.IsInCombat() then return false end
	if settings.groupOnly and not IsInGroup() then return false end
	return not (settings.hideInTown and Tools.IsInTown())
end

local function CreateReminder(beacon)
	local tracker = Display.NewTracker({
		settingsKey = beacon.key,
		frameName = beacon.frame,
		selfDriven = true,
		isActive = function()
			return BuffTracking.IsSpec('PALADIN', HOLY) and IsSpellKnown(beacon.spell) and not IsSpellKnown(BEACON_OF_VIRTUE)
		end,
	})
	local frame = tracker.frame
	local window = Engine.NewMissingWindow(frame, beacon.spell, 'HELPFUL|PLAYER')
	window:SetPoint('CENTER')
	local text = window.callout:CreateFontString(nil, 'OVERLAY')
	tracker.text = text
	text:SetPoint('CENTER')

	local function IsOn()
		return tracker.GetSettings().enabled and tracker.IsActive()
	end

	function tracker.Style()
		local settings = tracker.GetSettings()
		local height = settings.textSize * 2
		frame:SnapSize(height)
		window:SetSize(WINDOW_WIDTH, height)
		window.callout:SetSize(WINDOW_WIDTH, height)
		Display.StyleText(text, settings)
		text:SetText(settings.customText)
	end

	function tracker.Update()
		local settings = tracker.GetSettings()
		local placing = tracker.IsPlacing()
		local watching = not placing and IsOn() and IsWanted(settings)
		frame:SetShown(placing or watching)
		-- the beacon can be on anyone, so the whole group gets watched
		if watching then Engine.WatchMissing(window, Tools.GroupWatchUnits()) else Engine.StopMissing(window) end
	end

	local UpdateSoon = BUI.Dispatcher.New(tracker.Update)

	function tracker.Repaint()
		if IsOn() then
			for _, event in ipairs(EVENTS) do Events:Register(event, beacon.key, UpdateSoon) end
		else
			Events:UnregisterAll(beacon.key)
		end
		tracker.Update()
	end

	-- the spellbook is the last one to hear about new talents
	Events:OnTalentBurst(beacon.key, tracker.RecheckActive)
	tracker.Refresh()
end

-- up while you can cast it
local function CreateVirtueReminder()
	local key = 'paladinBeaconOfVirtue'
	local tracker, UpdateSoon

	tracker = Display.CreateTracker({
		settingsKey = key,
		frameName = 'BUI_PaladinBeaconOfVirtue',
		selfDriven = true,
		quiet = true,
		isActive = function() return BuffTracking.IsSpec('PALADIN', HOLY) and IsSpellKnown(BEACON_OF_VIRTUE) end,
		getStacks = function()
			return IsWanted(tracker.GetSettings()) and Tools.IsSpellOnCooldown(BEACON_OF_VIRTUE) == false and 1 or 0
		end,
		onRecheck = function()
			if not (tracker.GetSettings().enabled and tracker.IsActive()) then return Events:UnregisterAll(key) end
			for _, event in ipairs(EVENTS) do Events:Register(event, key, UpdateSoon) end
			Events:Register('SPELL_UPDATE_COOLDOWN', key, UpdateSoon)
		end,
	})
	UpdateSoon = BUI.Dispatcher.New(tracker.Update)
	Events:OnTalentBurst(key, tracker.RecheckActive)
	tracker.Refresh()
end

Events:OnLogin('BuffTrackingBeacons', function()
	for _, beacon in ipairs(BEACONS) do CreateReminder(beacon) end
	CreateVirtueReminder()
end, 'buffTracking')
