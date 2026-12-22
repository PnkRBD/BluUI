local _, BUI = ...

local AuraBlacklist = {}
BUI.AuraBlacklist = AuraBlacklist

local POL_KEY = { HARMFUL = 'debuff', HELPFUL = 'buff' }

local curatedCache

function AuraBlacklist.Curated(polarity)
	if not curatedCache then
		local registry = BUI.GroupFrames.AuraRegistry
		local harmful = {}
		for _, set in ipairs({ registry.debuffBlacklist, registry.satedIDs, registry.deserterIDs, registry.skyridingIDs }) do
			for spellID in pairs(set) do harmful[spellID] = true end
		end
		curatedCache = { HARMFUL = harmful, HELPFUL = {} }
	end
	return curatedCache[polarity]
end

local function Overrides(polarity)
	return BUI.GetDB().groupFrames.blacklistOverrides[POL_KEY[polarity]]
end

local function UnitFilters()
	return BUI.GetDB().auraFilters
end

local function UnitOwn(polarity)
	local filters = UnitFilters()
	return polarity == 'HARMFUL' and filters.debuffBlacklist or filters.buffBlacklist
end

function AuraBlacklist.IsShared()
	return UnitFilters().shareBlacklists == true
end

local function EditsSharedStore(scope)
	return scope == 'group' or AuraBlacklist.IsShared()
end

local setCache = {}

function AuraBlacklist.Invalidate()
	wipe(setCache)
end

function AuraBlacklist.GroupSet(polarity)
	local set = setCache[polarity]
	if not set then
		set = {}
		for spellID in pairs(AuraBlacklist.Curated(polarity)) do set[spellID] = true end
		for spellID, mode in pairs(Overrides(polarity)) do
			if mode == 'hide' then set[spellID] = true
			elseif mode == 'show' then set[spellID] = nil end
		end
		setCache[polarity] = set
	end
	return set
end

function AuraBlacklist.UnitSet(polarity)
	if AuraBlacklist.IsShared() then return AuraBlacklist.GroupSet(polarity) end
	return UnitOwn(polarity)
end

function AuraBlacklist.Set(scope, polarity)
	if scope == 'group' then return AuraBlacklist.GroupSet(polarity) end
	return AuraBlacklist.UnitSet(polarity)
end

function AuraBlacklist.HidesOnFriendly(spellID, polarity)
	return polarity == 'HELPFUL' or C_Secrets.GetSpellAuraSecrecy(spellID) == Enum.SecrecyLevel.NeverSecret
end

function AuraBlacklist.UserAdd(scope, polarity, spellID)
	if EditsSharedStore(scope) then
		local overrides = Overrides(polarity)
		if AuraBlacklist.Curated(polarity)[spellID] then overrides[spellID] = nil
		else overrides[spellID] = 'hide' end
	else
		UnitOwn(polarity)[spellID] = true
	end
	AuraBlacklist.Invalidate()
end

function AuraBlacklist.UserRemove(scope, polarity, spellID)
	if EditsSharedStore(scope) then
		Overrides(polarity)[spellID] = nil
	else
		UnitOwn(polarity)[spellID] = nil
	end
	AuraBlacklist.Invalidate()
end

function AuraBlacklist.SetBuiltInHidden(polarity, spellID, hidden)
	local overrides = Overrides(polarity)
	if hidden then
		overrides[spellID] = nil
	else
		overrides[spellID] = 'show'
	end
	AuraBlacklist.Invalidate()
end

function AuraBlacklist.SetShared(on)
	local filters = UnitFilters()
	on = on and true or false
	if filters.shareBlacklists == on then return end
	filters.shareBlacklists = on
	if on then
		for polarity in pairs(POL_KEY) do
			for spellID, active in pairs(UnitOwn(polarity)) do
				if active then AuraBlacklist.UserAdd('group', polarity, spellID) end
			end
		end
	end
	AuraBlacklist.Invalidate()
end

function AuraBlacklist.ShowsBuiltIns(scope, polarity)
	return EditsSharedStore(scope) and next(AuraBlacklist.Curated(polarity)) ~= nil
end

function AuraBlacklist.UserEntries(scope, polarity)
	local entries = {}
	if EditsSharedStore(scope) then
		local curated = AuraBlacklist.Curated(polarity)
		for spellID, mode in pairs(Overrides(polarity)) do
			if mode == 'hide' and not curated[spellID] then entries[#entries + 1] = spellID end
		end
	else
		for spellID, active in pairs(UnitOwn(polarity)) do
			if active then entries[#entries + 1] = spellID end
		end
	end
	return entries
end

function AuraBlacklist.BuiltInEntries(polarity)
	local entries = {}
	local overrides = Overrides(polarity)
	for spellID in pairs(AuraBlacklist.Curated(polarity)) do
		entries[#entries + 1] = { id = spellID, hidden = overrides[spellID] ~= 'show' }
	end
	return entries
end

-- names the debuff search can find, the spellbook wont have them
function AuraBlacklist.KnownDebuffs()
	local ids = {}
	for spellID in pairs(AuraBlacklist.Curated('HARMFUL')) do ids[#ids + 1] = spellID end
	for spellID in pairs(BUI.GroupFrames.AuraRegistry.otherOpenDebuffs) do ids[#ids + 1] = spellID end
	return ids
end

function AuraBlacklist.RefreshConsumers(scope)
	AuraBlacklist.Invalidate()
	local shared = AuraBlacklist.IsShared()
	if (scope ~= 'unit' or shared) and BUI.GroupFrames.IsActive() then
		BUI.GroupFrames.Refresh()
	end
	if (scope ~= 'group' or shared) and BUI.IsModuleEnabled('unitFrames') then
		BUI.UnitFrames.InvalidateFilterCache()
		BUI.UnitFrames:Refresh()
	end
end
