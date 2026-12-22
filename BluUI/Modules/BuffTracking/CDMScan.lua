local _, BUI = ...

local Events = BUI.Events
local Tools = BUI.Tools
local IsSecret = Tools.IsSecretValue
local GetCooldownInfo = C_CooldownViewer.GetCooldownViewerCooldownInfo
local GetCategorySet = C_CooldownViewer.GetCooldownViewerCategorySet

BUI.BuffTracking = {}

local CATEGORIES = {
	Enum.CooldownViewerCategory.Essential,
	Enum.CooldownViewerCategory.Utility,
	Enum.CooldownViewerCategory.TrackedBuff,
	Enum.CooldownViewerCategory.TrackedBar,
}
local VIEWERS = { 'BuffBarCooldownViewer', 'BuffIconCooldownViewer' }
local REBUILD_EVENTS = {
	'COOLDOWN_VIEWER_DATA_LOADED', 'COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED',
	'PLAYER_TALENT_UPDATE', 'TRAIT_CONFIG_UPDATED',
}
local EMPTY_TRIES = 2

-- every scan shares this map, Blizzard shuffles the frames around all the time
local framesByID = {}
local mapStale = true
local hooked = false
local scanCount = 0

local function MarkStale()
	mapStale = true
end

local function HookViewers()
	if hooked then return end
	hooked = true
	for _, name in ipairs(VIEWERS) do
		hooksecurefunc(_G[name], 'RefreshLayout', MarkStale)
		hooksecurefunc(_G[name], 'RefreshData', MarkStale)
	end
end

local function MapFrames()
	wipe(framesByID)
	for _, name in ipairs(VIEWERS) do
		for frame in _G[name].itemFramePool:EnumerateActive() do
			local cooldownID = frame.cooldownID
			if cooldownID and not IsSecret(cooldownID) then framesByID[cooldownID] = frame end
		end
	end
	mapStale = false
end

local function FrameFor(entry)
	local frame = entry.frame
	if frame then
		local cooldownID = frame.cooldownID
		if IsSecret(cooldownID) or cooldownID == entry.cooldownID then return frame end
		mapStale = true
	end
	if mapStale then MapFrames() end
	entry.frame = framesByID[entry.cooldownID]
	return entry.frame
end

local function IsWatched(spells, spellID)
	return spellID and not IsSecret(spellID) and spells[spellID]
end

local function MatchedSpell(info, spells)
	if not info then return end
	if IsWatched(spells, info.spellID) then return info.spellID end
	if IsWatched(spells, info.overrideSpellID) then return info.overrideSpellID end
	for _, linkedID in ipairs(info.linkedSpellIDs) do
		if IsWatched(spells, linkedID) then return linkedID end
	end
end

-- tells if a buff is up by looking at Blizzard's own cooldown manager, that still works when auras are secret
function BUI.BuffTracking.NewCDMScan(spells, onRebuilt)
	local scan = {}
	local entries = {}
	local waiting, built = false, false
	local emptyTries = 0

	function scan.Build()
		waiting = Tools.ShouldAurasBeSecret()
		-- after a reload in a key there is nothing to keep yet, so look anyway
		if waiting and next(entries) then return end

		wipe(entries)
		HookViewers()
		MapFrames()
		for cooldownID, frame in pairs(framesByID) do
			local spellID = MatchedSpell(GetCooldownInfo(cooldownID), spells)
			if spellID then entries[spellID] = { frame = frame, cooldownID = cooldownID } end
		end
		for _, category in ipairs(CATEGORIES) do
			for _, cooldownID in ipairs(GetCategorySet(category, true)) do
				local spellID = MatchedSpell(GetCooldownInfo(cooldownID), spells)
				if spellID and not entries[spellID] then entries[spellID] = { cooldownID = cooldownID } end
			end
		end

		built = true
		if next(entries) then emptyTries = 0 end
		if onRebuilt then onRebuilt() end
	end

	scan.ScheduleRebuild = BUI.Dispatcher.New(scan.Build)

	-- nil means the buff isn't in the cooldown manager, so we can't tell
	function scan.HasAura(spellID)
		local entry = entries[spellID]
		local frame = entry and FrameFor(entry)
		if not frame then return nil end
		local auraID = frame.auraInstanceID
		if not auraID then return false end
		return IsSecret(auraID) or auraID > 0
	end

	scanCount = scanCount + 1
	local key = 'CDMScan' .. scanCount
	for _, event in ipairs(REBUILD_EVENTS) do Events:Register(event, key, scan.ScheduleRebuild) end
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', key, scan.ScheduleRebuild)
	Events:Register('PLAYER_REGEN_DISABLED', key, function()
		if next(entries) or (built and emptyTries >= EMPTY_TRIES) then return end
		emptyTries = emptyTries + 1
		scan.Build()
	end)
	Events:Register('PLAYER_REGEN_ENABLED', key, function()
		if waiting then scan.ScheduleRebuild() end
	end)
	EventRegistry:RegisterCallback('CooldownViewerSettings.OnDataChanged', scan.ScheduleRebuild, scan)

	return scan
end
