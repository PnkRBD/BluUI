local _, BUI = ...

local BuffTracking = BUI.BuffTracking
local Display = BuffTracking.Display
local Events = BUI.Events
local IsSecret = BUI.Tools.IsSecretValue
local IsSpellKnown = C_SpellBook.IsSpellKnown

if select(2, UnitClass('player')) ~= 'DRUID' then return end

local EVENT_KEY = 'BuffTrackingDruid'
local RESTORATION = 4
local LIFEBLOOM = 33763
local FLOURISH = 197721
local REGROWTH = 8936
local NATURES_SWIFTNESS = 132158
local UNDERGROWTH = 392301
local OVERGROWTH = 203651
-- regrowth, rebirth and entangling roots all eat nature's swiftness
local SWIFTNESS_SPENDERS = { [REGROWTH] = true, [20484] = true, [339] = true }
local LIFEBLOOM_SECONDS = 15
local PANDEMIC_SECONDS = 4.5
local FLOURISH_SECONDS = 6

local tracker
-- all timed from the casts, nothing is read off the target
local lifeblooms = {}
local sentCast, sentTarget
local swiftnessArmed = false

local function GetSettings() return BUI.GetDB().druidLifebloom end

local function IsRestoration()
	return BuffTracking.IsSpec('DRUID', RESTORATION)
end

local function RefreshDue()
	local now, refreshSeconds = GetTime(), GetSettings().refreshSeconds
	for _, bloom in ipairs(lifeblooms) do
		if bloom.expires - now <= refreshSeconds then return 1 end
	end
	return 0
end

local function CancelTimers(bloom)
	for _, timer in ipairs(bloom.timers) do timer:Cancel() end
end

local function Remove(bloom)
	CancelTimers(bloom)
	tDeleteItem(lifeblooms, bloom)
end

local function ClearAll()
	for _, bloom in ipairs(lifeblooms) do CancelTimers(bloom) end
	wipe(lifeblooms)
	sentCast, sentTarget = nil, nil
	swiftnessArmed = false
	tracker.Update()
end

local function PlaySound()
	local settings = GetSettings()
	if IsRestoration() and settings.enabled then Display.Announce(settings) end
end

local function StartTimer(seconds, callback)
	return C_Timer.NewTimer(math.max(seconds, 0), callback)
end

local function StartTimers(bloom)
	local settings = GetSettings()
	local left = bloom.expires - GetTime()
	bloom.timers = {
		StartTimer(left - settings.soundSeconds, PlaySound),
		StartTimer(left - settings.refreshSeconds, tracker.Update),
		StartTimer(left, function()
			Remove(bloom)
			tracker.Update()
		end),
	}
end

local function BloomOn(target)
	for _, bloom in ipairs(lifeblooms) do
		if bloom.target == target then return bloom end
	end
end

local function SoonestBloom()
	local soonest
	for _, bloom in ipairs(lifeblooms) do
		if not soonest or bloom.expires < soonest.expires then soonest = bloom end
	end
	return soonest
end

-- the one this cast refreshes or pushes out. No target means the game hid it, then we guess
local function ReplacedBy(target)
	local refreshed = target and BloomOn(target)
	if refreshed then return refreshed end
	local soonest = SoonestBloom()
	if not soonest then return end
	local limit = IsSpellKnown(UNDERGROWTH) and 2 or 1
	if #lifeblooms >= limit then return soonest end
	if not target and soonest.expires - GetTime() <= GetSettings().refreshSeconds then return soonest end
end

local function OnLifebloom(target)
	local now = GetTime()
	local expires = now + LIFEBLOOM_SECONDS
	local replaced = ReplacedBy(target)
	if replaced then
		if not target or replaced.target == target then
			expires = expires + math.clamp(replaced.expires - now, 0, PANDEMIC_SECONDS)
		end
		Remove(replaced)
	end

	local bloom = { target = target, expires = expires }
	StartTimers(bloom)
	table.insert(lifeblooms, bloom)
	tracker.Update()
end

local function OnFlourish()
	for _, bloom in ipairs(lifeblooms) do
		bloom.expires = bloom.expires + FLOURISH_SECONDS
		CancelTimers(bloom)
		StartTimers(bloom)
	end
	tracker.Update()
end

local function OnCastSent(_, _, target, castGUID, spellID)
	if spellID ~= LIFEBLOOM and spellID ~= REGROWTH then return end
	if not IsSecret(target) then sentCast, sentTarget = castGUID, target end
end

local function OnCast(_, _, castGUID, spellID)
	local target
	if castGUID == sentCast then
		target = sentTarget
		sentCast, sentTarget = nil, nil
	end

	if spellID == LIFEBLOOM then
		OnLifebloom(target)
	elseif spellID == FLOURISH then
		OnFlourish()
	elseif spellID == NATURES_SWIFTNESS then
		swiftnessArmed = true
	elseif swiftnessArmed and SWIFTNESS_SPENDERS[spellID] then
		swiftnessArmed = false
		if spellID == REGROWTH and IsSpellKnown(OVERGROWTH) then OnLifebloom(target) end
	end
end

local function WatchCasts()
	if IsRestoration() and GetSettings().enabled then
		Events:RegisterUnit('UNIT_SPELLCAST_SENT', 'player', EVENT_KEY, OnCastSent)
		Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', 'player', EVENT_KEY, OnCast)
	else
		Events:Unregister('UNIT_SPELLCAST_SENT', EVENT_KEY)
		Events:Unregister('UNIT_SPELLCAST_SUCCEEDED', EVENT_KEY)
	end
end

Events:OnLogin(EVENT_KEY, function()
	tracker = Display.CreateTracker({
		settingsKey = 'druidLifebloom',
		frameName = 'BUI_DruidLifebloom',
		getStacks = RefreshDue,
		isActive = IsRestoration,
		onRecheck = WatchCasts,
		quiet = true,
	})
	tracker.Refresh()
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', EVENT_KEY, ClearAll)
end, 'buffTracking')
