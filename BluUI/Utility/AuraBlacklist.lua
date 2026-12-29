local _, BUI = ...

local AuraBlacklist = {}
BUI.AuraBlacklist = AuraBlacklist

-- the group frames save what differs from the built-in list, 'hide' or 'show' by spell.
-- the unit frames have a plain list of their own, unless both share the group one
local KINDS = { HARMFUL = 'debuff', HELPFUL = 'buff' }

local curated
local groupSets = {}

function AuraBlacklist.Curated(polarity)
	if not curated then
		local registry = BUI.GroupFrames.AuraRegistry
		local harmful = {}
		for _, spells in ipairs({ registry.debuffBlacklist, registry.satedIDs, registry.deserterIDs, registry.skyridingIDs }) do
			for spellID in pairs(spells) do harmful[spellID] = true end
		end
		curated = { HARMFUL = harmful, HELPFUL = {} }
	end
	return curated[polarity]
end

local function Overrides(polarity)
	return BUI.GetDB().groupFrames.blacklistOverrides[KINDS[polarity]]
end

local function UnitList(polarity)
	return BUI.GetDB().auraFilters[KINDS[polarity] .. 'Blacklist']
end

function AuraBlacklist.IsShared()
	return BUI.GetDB().auraFilters.shareBlacklists == true
end

local function UsesGroupList(scope)
	return scope == 'group' or AuraBlacklist.IsShared()
end

function AuraBlacklist.Invalidate()
	wipe(groupSets)
end

function AuraBlacklist.WithBuiltIns(polarity, overrides)
	local set = CopyTable(AuraBlacklist.Curated(polarity))
	for spellID, mode in pairs(overrides) do set[spellID] = mode == 'hide' or nil end
	return set
end

-- a new table only after a change, the group frames compare it to know
function AuraBlacklist.GroupSet(polarity)
	groupSets[polarity] = groupSets[polarity] or AuraBlacklist.WithBuiltIns(polarity, Overrides(polarity))
	return groupSets[polarity]
end

function AuraBlacklist.UnitSet(polarity)
	return AuraBlacklist.IsShared() and AuraBlacklist.GroupSet(polarity) or UnitList(polarity)
end

-- on friends Blizzard only lets us hide a debuff that's never secret
function AuraBlacklist.HidesOnFriendly(spellID, polarity)
	return polarity == 'HELPFUL' or C_Secrets.GetSpellAuraSecrecy(spellID) == Enum.SecrecyLevel.NeverSecret
end

local function SetHidden(scope, polarity, spellID, hidden)
	if UsesGroupList(scope) then
		local isBuiltIn = AuraBlacklist.Curated(polarity)[spellID] == true
		local mode = hidden and 'hide' or 'show'
		-- only what's different from the built-in list gets saved
		Overrides(polarity)[spellID] = hidden ~= isBuiltIn and mode or nil
	else
		UnitList(polarity)[spellID] = hidden or nil
	end
	AuraBlacklist.Invalidate()
end

-- where the pins are saved. no debuffs for the group, Blizzard won't let us pick those
local function PinPlaces(scope, polarity)
	local profile = BUI.GetDB()
	local places = {}
	if scope == 'unit' or AuraBlacklist.IsShared() then
		local kind = KINDS[polarity]
		table.insert(places, { settings = profile.auraFilters, list = kind .. 'Whitelist', only = kind .. 'WhitelistOnly' })
	end
	if polarity == 'HELPFUL' and UsesGroupList(scope) then
		table.insert(places, { settings = profile.groupFrames, list = 'buffPins', only = 'buffPinsOnly' })
	end
	return places
end

-- 'pin', 'hide' or nothing. a pin wins if it's somehow on both
function AuraBlacklist.RuleOf(scope, polarity, spellID)
	for _, place in ipairs(PinPlaces(scope, polarity)) do
		if place.settings[place.list][spellID] then return 'pin' end
	end
	local hidden = scope == 'group' and AuraBlacklist.GroupSet(polarity) or AuraBlacklist.UnitSet(polarity)
	return hidden[spellID] and 'hide' or nil
end

function AuraBlacklist.SetRule(scope, polarity, spellID, rule)
	for _, place in ipairs(PinPlaces(scope, polarity)) do place.settings[place.list][spellID] = rule == 'pin' or nil end
	SetHidden(scope, polarity, spellID, rule == 'hide')
end

function AuraBlacklist.ListedSpells(scope, polarity)
	local listed = CopyTable(scope == 'group' and AuraBlacklist.GroupSet(polarity) or AuraBlacklist.UnitSet(polarity))
	for _, place in ipairs(PinPlaces(scope, polarity)) do MergeTable(listed, place.settings[place.list]) end
	return GetKeysArray(listed)
end

function AuraBlacklist.ShowsOnlyPins(scope, polarity)
	local place = PinPlaces(scope, polarity)[1]
	return place.settings[place.only] == true
end

function AuraBlacklist.SetOnlyPins(scope, polarity, isOnly)
	for _, place in ipairs(PinPlaces(scope, polarity)) do place.settings[place.only] = isOnly end
end

-- both start with the list they had together
local function Split(filters)
	for polarity, kind in pairs(KINDS) do filters[kind .. 'Blacklist'] = CopyTable(AuraBlacklist.GroupSet(polarity)) end
	filters.shareBlacklists = false
end

local function Join(filters, groupFrames)
	for polarity in pairs(KINDS) do
		for spellID, hidden in pairs(UnitList(polarity)) do
			if hidden then SetHidden('group', polarity, spellID, true) end
		end
	end
	MergeTable(filters.buffWhitelist, groupFrames.buffPins)
	MergeTable(groupFrames.buffPins, filters.buffWhitelist)
	local isOnly = filters.buffWhitelistOnly and groupFrames.buffPinsOnly
	filters.buffWhitelistOnly, groupFrames.buffPinsOnly = isOnly, isOnly
	filters.shareBlacklists = true
end

function AuraBlacklist.SetShared(shared)
	if AuraBlacklist.IsShared() == shared then return end
	local profile = BUI.GetDB()
	if shared then
		Join(profile.auraFilters, profile.groupFrames)
	else
		Split(profile.auraFilters)
	end
end

-- names the debuff search can find, the spellbook wont have them
function AuraBlacklist.KnownDebuffs()
	local spells = CopyTable(AuraBlacklist.Curated('HARMFUL'))
	MergeTable(spells, BUI.GroupFrames.AuraRegistry.otherOpenDebuffs)
	return GetKeysArray(spells)
end

function AuraBlacklist.RefreshConsumers(scope)
	local shared = AuraBlacklist.IsShared()
	if (scope ~= 'unit' or shared) and BUI.GroupFrames.IsActive() then BUI.GroupFrames.Refresh() end
	if (scope ~= 'group' or shared) and BUI.IsModuleEnabled('unitFrames') then
		BUI.UnitFrames.InvalidateFilterCache()
		BUI.UnitFrames:Refresh()
	end
end
