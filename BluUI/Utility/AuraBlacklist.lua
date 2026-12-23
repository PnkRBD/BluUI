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

local function BuildGroupSet(polarity)
	local set = {}
	for spellID in pairs(AuraBlacklist.Curated(polarity)) do set[spellID] = true end
	for spellID, mode in pairs(Overrides(polarity)) do set[spellID] = mode == 'hide' or nil end
	return set
end

-- a new table only after a change, the group frames compare it to know
function AuraBlacklist.GroupSet(polarity)
	groupSets[polarity] = groupSets[polarity] or BuildGroupSet(polarity)
	return groupSets[polarity]
end

function AuraBlacklist.Set(scope, polarity)
	return UsesGroupList(scope) and AuraBlacklist.GroupSet(polarity) or UnitList(polarity)
end

function AuraBlacklist.UnitSet(polarity)
	return AuraBlacklist.Set('unit', polarity)
end

-- on friends Blizzard only lets us hide a debuff that's never secret
function AuraBlacklist.HidesOnFriendly(spellID, polarity)
	return polarity == 'HELPFUL' or C_Secrets.GetSpellAuraSecrecy(spellID) == Enum.SecrecyLevel.NeverSecret
end

function AuraBlacklist.UserAdd(scope, polarity, spellID)
	if UsesGroupList(scope) then
		Overrides(polarity)[spellID] = not AuraBlacklist.Curated(polarity)[spellID] and 'hide' or nil
	else
		UnitList(polarity)[spellID] = true
	end
	AuraBlacklist.Invalidate()
end

function AuraBlacklist.UserRemove(scope, polarity, spellID)
	local list = UsesGroupList(scope) and Overrides(polarity) or UnitList(polarity)
	list[spellID] = nil
	AuraBlacklist.Invalidate()
end

function AuraBlacklist.SetBuiltInHidden(polarity, spellID, hidden)
	Overrides(polarity)[spellID] = not hidden and 'show' or nil
	AuraBlacklist.Invalidate()
end

function AuraBlacklist.SetShared(shared)
	if AuraBlacklist.IsShared() == shared then return end
	BUI.GetDB().auraFilters.shareBlacklists = shared
	if not shared then return end
	for polarity in pairs(KINDS) do
		for spellID, hidden in pairs(UnitList(polarity)) do
			if hidden then AuraBlacklist.UserAdd('group', polarity, spellID) end
		end
	end
end

function AuraBlacklist.ShowsBuiltIns(scope, polarity)
	return UsesGroupList(scope) and next(AuraBlacklist.Curated(polarity)) ~= nil
end

function AuraBlacklist.UserEntries(scope, polarity)
	local entries = {}
	if not UsesGroupList(scope) then
		for spellID, hidden in pairs(UnitList(polarity)) do
			if hidden then entries[#entries + 1] = spellID end
		end
		return entries
	end

	for spellID, mode in pairs(Overrides(polarity)) do
		if mode == 'hide' and not AuraBlacklist.Curated(polarity)[spellID] then entries[#entries + 1] = spellID end
	end
	return entries
end

function AuraBlacklist.BuiltInEntries(polarity)
	local entries = {}
	for spellID in pairs(AuraBlacklist.Curated(polarity)) do
		entries[#entries + 1] = { id = spellID, hidden = Overrides(polarity)[spellID] ~= 'show' }
	end
	return entries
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
