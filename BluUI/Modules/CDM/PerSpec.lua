local _, BUI = ...

local ipairs, pairs, next, type, tostring = ipairs, pairs, next, type, tostring

local CDM = BUI.CDM
local IconEngine = BUI.IconEngine

-- what you get when nothing is saved, so don't write in it
local EMPTY = {}
local CHANGED_PER_SPEC = { 'hiddenIcons', 'iconOverrides', 'buffTracking' }

-- hidden on utility until you switch them on
local UTILITY_AUTO_SLOTS = {
	[IconEngine.RacialEntry(1)] = true,
	[IconEngine.TrinketEntry(1)] = true,
	[IconEngine.TrinketEntry(2)] = true,
}

local function Read(settings, field)
	local specs = settings[field]
	return specs and specs[CDM.GetBuildKey()] or EMPTY
end

local function SpecTable(settings, field)
	local specs = GetOrCreateTableEntry(settings, field)
	return (GetOrCreateTableEntry(specs, CDM.GetBuildKey()))
end

local function Write(settings, field, id, value)
	SpecTable(settings, field)[id] = value
end

-- buffs have a list per spec and one for every spec, the other two a single list
local function IsBuffs(settings)
	return BUI.GetDB().cdm.buffs == settings
end

local function AddEntry(list, entry)
	local wanted = tostring(entry)
	for _, value in ipairs(list) do
		if tostring(value) == wanted then return end
	end
	table.insert(list, entry)
end

local function RemoveEntry(list, entry)
	local unwanted = tostring(entry)
	for index = #list, 1, -1 do
		if tostring(list[index]) == unwanted then table.remove(list, index) end
	end
end

local function RemoveFromSpecs(settings, entry)
	for _, list in pairs(settings.customSpells) do
		if type(list) == 'table' then RemoveEntry(list, entry) end
	end
end

local function RemoveFromShared(settings, entry)
	if settings.customSpellsGlobal then RemoveEntry(settings.customSpellsGlobal, entry) end
end

function CDM.GetCustomSpells(settings)
	if not IsBuffs(settings) then return settings.customSpells end
	local own, shared = Read(settings, 'customSpells'), settings.customSpellsGlobal
	if not shared or not shared[1] then return own end
	if not own[1] then return shared end

	local both = CopyTable(own, true)
	for _, entry in ipairs(shared) do AddEntry(both, entry) end
	return both
end

function CDM.AddCustomSpell(settings, entry, asGlobal)
	if not IsBuffs(settings) then return AddEntry(settings.customSpells, entry) end
	if asGlobal then
		RemoveFromSpecs(settings, entry)
		AddEntry(GetOrCreateTableEntry(settings, 'customSpellsGlobal'), entry)
	else
		RemoveFromShared(settings, entry)
		AddEntry(SpecTable(settings, 'customSpells'), entry)
	end
end

function CDM.RemoveCustomSpell(settings, entry)
	if not IsBuffs(settings) then return RemoveEntry(settings.customSpells, entry) end
	RemoveFromShared(settings, entry)
	RemoveFromSpecs(settings, entry)
end

function CDM.ClearAllCustomSpells(settings)
	settings.customSpells = {}
	if not IsBuffs(settings) then return end
	settings.customSpellsGlobal = {}
	settings.manualBuffs = {}
	settings.manualBuffsGlobal = {}
end

-- your own spells on every spec, and what you hid, changed and moved on this one
function CDM.ResetIcons(settings)
	local buildKey = CDM.GetBuildKey()
	CDM.ClearAllCustomSpells(settings)
	CDM.SetIconOrder(settings, {})
	for _, field in ipairs(CHANGED_PER_SPEC) do
		if settings[field] then settings[field][buildKey] = nil end
	end
end

function CDM.GetManualBuffs(settings)
	local own, shared = Read(settings, 'manualBuffs'), settings.manualBuffsGlobal
	if not shared or not next(shared) then return own end
	if not next(own) then return shared end

	local both = CopyTable(shared, true)
	MergeTable(both, own)
	return both
end

function CDM.GetManualBuffScope(settings, id)
	local shared = settings.manualBuffsGlobal
	if shared and shared[id] then return shared[id], 'global' end
	local own = Read(settings, 'manualBuffs')[id]
	return own, own and 'spec'
end

local function ForgetManualBuff(settings, id)
	if settings.manualBuffsGlobal then settings.manualBuffsGlobal[id] = nil end
	for _, buffs in pairs(settings.manualBuffs or EMPTY) do
		if type(buffs) == 'table' then buffs[id] = nil end
	end
end

function CDM.SetManualBuff(settings, id, buff, asGlobal)
	if not buff then
		ForgetManualBuff(settings, id)
		CDM.RemoveCustomSpell(settings, id)
		return
	end

	if asGlobal then
		ForgetManualBuff(settings, id)
		GetOrCreateTableEntry(settings, 'manualBuffsGlobal')[id] = buff
	else
		if settings.manualBuffsGlobal then settings.manualBuffsGlobal[id] = nil end
		Write(settings, 'manualBuffs', id, buff)
	end
	CDM.AddCustomSpell(settings, id, asGlobal)
end

function CDM.GetIconOrder(settings)
	return settings.iconOrder[CDM.GetBuildKey()]
end

-- icons you don't have right now keep a place at the end
function CDM.SetIconOrder(settings, order)
	local key = CDM.GetBuildKey()
	local old = settings.iconOrder[key]
	if old and #order > 0 then
		local listed = tInvert(order)
		for _, id in ipairs(old) do
			if not listed[id] then table.insert(order, id) end
		end
	end
	settings.iconOrder[key] = order
end

function CDM.GetHiddenIcons(settings) return Read(settings, 'hiddenIcons') end
function CDM.GetIconOverrides(settings) return Read(settings, 'iconOverrides') end
function CDM.GetBuffTracking(settings) return Read(settings, 'buffTracking') end
function CDM.GetShowOnlyOnCD(settings) return Read(settings, 'showOnlyOnCD') end
function CDM.GetAlwaysShow(settings) return Read(settings, 'alwaysShow') end
function CDM.GetHideWhenZero(settings) return Read(settings, 'hideWhenZero') end
function CDM.GetChoiceNodes(settings) return Read(settings, 'choiceNodes') end

function CDM.IsShowOnlyOnCD(settings, id) return Read(settings, 'showOnlyOnCD')[id] == true end
function CDM.IsAlwaysShow(settings, id) return Read(settings, 'alwaysShow')[id] == true end
function CDM.IsHideWhenZero(settings, id) return Read(settings, 'hideWhenZero')[id] == true end

function CDM.SetHiddenIcon(settings, id, hidden) Write(settings, 'hiddenIcons', id, hidden and true or false) end
function CDM.SetIconOverride(settings, id, texture) Write(settings, 'iconOverrides', id, texture) end
function CDM.SetBuffTracking(settings, id, spellID) Write(settings, 'buffTracking', id, spellID) end
function CDM.SetShowOnlyOnCD(settings, id, enabled) Write(settings, 'showOnlyOnCD', id, enabled or nil) end
function CDM.SetAlwaysShow(settings, id, enabled) Write(settings, 'alwaysShow', id, enabled or nil) end
function CDM.SetHideWhenZero(settings, id, enabled) Write(settings, 'hideWhenZero', id, enabled or nil) end
function CDM.SetChoiceNode(settings, id, activeID) Write(settings, 'choiceNodes', id, activeID) end

function CDM.IsIconHiddenEffective(viewerKey, hiddenIcons, id)
	local hidden = hiddenIcons[id]
	if hidden == nil then return viewerKey == 'utility' and UTILITY_AUTO_SLOTS[id] == true end
	return hidden == true
end

-- a potion saved as a number, '123' or 'item:123' is the same potion
function CDM.PotionPrioKey(storedValue)
	return tonumber(storedValue) or IconEngine.GetItemEntryID(storedValue) or storedValue
end

function CDM.GetPotionPrioFor(storedValue)
	return Read(BUI.GetDB().cdm, 'potionPrio')[CDM.PotionPrioKey(storedValue)]
end

function CDM.SetSharedPotionPrio(storedValue, priority)
	Write(BUI.GetDB().cdm, 'potionPrio', CDM.PotionPrioKey(storedValue), priority)
end

function CDM.GetTrinketBlacklist(settings) return (GetOrCreateTableEntry(settings, 'trinketBlacklist')) end
function CDM.GetRacialBlacklist(settings) return (GetOrCreateTableEntry(settings, 'racialBlacklist')) end

function CDM.IsTrinketBlacklisted(settings, itemID)
	return settings.trinketBlacklist ~= nil and settings.trinketBlacklist[itemID] == true
end

function CDM.IsRacialBlacklisted(settings, spellID)
	return settings.racialBlacklist ~= nil and settings.racialBlacklist[spellID] == true
end

function CDM.SetTrinketBlacklisted(settings, itemID, enabled)
	CDM.GetTrinketBlacklist(settings)[itemID] = enabled or nil
end

function CDM.SetRacialBlacklisted(settings, spellID, enabled)
	CDM.GetRacialBlacklist(settings)[spellID] = enabled or nil
end
