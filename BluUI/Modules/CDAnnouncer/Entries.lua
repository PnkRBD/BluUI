local _, BUI = ...

local Tools = BUI.Tools

local CDAnnouncer = {}
BUI.CDAnnouncer = CDAnnouncer

-- shorter than this is just the global cooldown
local SHORTEST = 1.5
local COOLDOWN_TEXT = {
	{ pattern = '([%d%.]+) sec cooldown', seconds = 1 },
	{ pattern = '([%d%.]+) sec recharge', seconds = 1 },
	{ pattern = '([%d%.]+) min cooldown', seconds = 60 },
	{ pattern = '([%d%.]+) min recharge', seconds = 60 },
}
local DEFAULTS = {
	showIcon = true,
	showIconReady = true,
	showText = true,
	showTextReady = true,
	textAnchor = 'right',
	timeInIcon = false,
	iconTimeAnchor = 'CENTER',
	iconTimeX = 0,
	iconTimeY = 0,
	iconSize = 22,
	lowThreshold = 5,
	flashLow = false,
	countdownLow = false,
	countdownText = '[spell] in [time]',
	tts = false,
	ttsText = '[spell] ready',
	readyMode = 'flash',
	flashScope = 'both',
	glowDuration = 1,
	cdDisplayFormat = '[spell] [time]',
	readyDisplayFormat = '[spell] Ready',
	font = BUI.C.GLOBAL_OPTION,
	fontSize = 16,
	cdPhase = true,
	lowPhase = true,
	readyPhase = true,
	useCustomPos = false,
	posAnchor = 'CENTER',
	posX = 0,
	posY = 0,
}

local character
local durations, spellLooks, itemLooks = {}, {}, {}

-- every character has their own list inside the profile
local function Saved(key)
	character = character or UnitName('player') .. '-' .. GetRealmName()
	local slot = GetOrCreateTableEntry(BUI.GetDB().cdAnnouncer.charSpells, character)
	return (GetOrCreateTableEntry(slot, key))
end

function CDAnnouncer.GetSpells() return Saved('spells') end

-- when each one was pressed, so a reload can pick the countdown back up
function CDAnnouncer.GetCasts() return Saved('active') end

-- the talent you took when two share a node
function CDAnnouncer.ActiveID(entry)
	return entry.kind == 'item' and entry.spellID or Tools.GetActiveChoice(entry.spellID)
end

local function IsCastOf(entry, spellID)
	if entry.spellID == spellID then return true end
	if entry.aliases and tContains(entry.aliases, spellID) then return true end
	if entry.kind == 'item' then return false end
	if Tools.GetOverrideSpell(entry.spellID) == spellID or Tools.GetOverrideSpell(spellID) == entry.spellID then return true end

	for _, choice in ipairs(Tools.GetChoiceAlternatives(entry.spellID) or {}) do
		if choice.spellID == spellID then return true end
	end
	return false
end

function CDAnnouncer.FindEntry(spellID)
	for index, entry in ipairs(CDAnnouncer.GetSpells()) do
		if IsCastOf(entry, spellID) then return entry, index end
	end
end

function CDAnnouncer.ApplyEntryDefaults(entry)
	for key, value in pairs(DEFAULTS) do
		if entry[key] == nil then entry[key] = value end
	end
end

local function ReadCooldown(text)
	if not text or Tools.IsSecretValue(text) then return end
	for _, unit in ipairs(COOLDOWN_TEXT) do
		local amount = text:match(unit.pattern)
		if amount then return tonumber(amount) * unit.seconds end
	end
end

local function TooltipCooldown(tooltip)
	if not tooltip then return end
	for _, line in ipairs(tooltip.lines) do
		local seconds = ReadCooldown(line.leftText) or ReadCooldown(line.rightText)
		if seconds then return seconds end
	end
end

local function SpellCooldown(spellID)
	local seconds = TooltipCooldown(C_TooltipInfo.GetSpellByID(spellID))
	if seconds then return seconds end
	local base = (GetSpellBaseCooldown(spellID) or 0) / 1000
	if base > SHORTEST then return base end
end

local function ItemCooldown(itemID)
	local _, running = C_Container.GetItemCooldown(itemID)
	if running and running > SHORTEST then return running end
	local seconds = TooltipCooldown(C_TooltipInfo.GetItemByID(itemID))
	if seconds then return seconds end
	local _, spellID = C_Item.GetItemSpell(itemID)
	if spellID then return SpellCooldown(spellID) end
end

function CDAnnouncer.ResolveCooldownSeconds(id, kind)
	if kind == 'item' then return ItemCooldown(id) end
	return SpellCooldown(id)
end

function CDAnnouncer.Duration(entry)
	local activeID = CDAnnouncer.ActiveID(entry)
	if activeID == entry.spellID then return entry.duration end
	if durations[activeID] == nil then durations[activeID] = SpellCooldown(activeID) or false end
	return durations[activeID] or entry.duration
end

function CDAnnouncer.LearnDuration(entry)
	local seconds = CDAnnouncer.ResolveCooldownSeconds(entry.spellID, entry.kind)
	if seconds and seconds > SHORTEST then entry.duration = seconds end
end

-- name and icon, nothing while the game is still loading the item
function CDAnnouncer.Look(entry)
	local id = CDAnnouncer.ActiveID(entry)
	if entry.kind ~= 'item' then
		spellLooks[id] = spellLooks[id] or C_Spell.GetSpellInfo(id)
		return spellLooks[id]
	end
	if not itemLooks[id] then
		local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
		itemLooks[id] = name and { name = name, iconID = icon }
	end
	return itemLooks[id]
end

function CDAnnouncer.ForgetTalents()
	wipe(durations)
	wipe(spellLooks)
end

-- [name] and [spell] are the same thing
function CDAnnouncer.Fill(text, name, time)
	return (text:gsub('%[(%a+)%]', { spell = name, name = name, time = time }))
end

local function Exists(id, isItem)
	if isItem then return C_Item.GetItemInfo(id) ~= nil end
	return C_Spell.GetSpellInfo(id) ~= nil
end

local function Add(entry, id, isItem)
	if CDAnnouncer.FindEntry(id) or not Exists(id, isItem) then return end

	entry.spellID = id
	entry.kind = isItem and 'item' or 'spell'
	entry.enabled = true
	entry.aliases = nil
	entry.duration = CDAnnouncer.ResolveCooldownSeconds(id, entry.kind)
	CDAnnouncer.ApplyEntryDefaults(entry)
	table.insert(CDAnnouncer.GetSpells(), entry)
	CDAnnouncer.Refresh()
	return id
end

function CDAnnouncer.AddSpell(id, isItem)
	return Add({}, id, isItem)
end

function CDAnnouncer.DuplicateSpell(sourceID, id, isItem)
	local source = CDAnnouncer.FindEntry(sourceID)
	return Add(CopyTable(source), id, isItem)
end

function CDAnnouncer.RemoveSpell(spellID)
	local _, index = CDAnnouncer.FindEntry(spellID)
	table.remove(CDAnnouncer.GetSpells(), index)
	CDAnnouncer.Forget(spellID)
	CDAnnouncer.Refresh()
end

function CDAnnouncer.SetSpellEnabled(spellID, enabled)
	CDAnnouncer.FindEntry(spellID).enabled = enabled
	if not enabled then CDAnnouncer.Forget(spellID) end
	CDAnnouncer.Refresh()
end

function CDAnnouncer.ReorderSpells(orderedIDs)
	local spells, byID = CDAnnouncer.GetSpells(), {}
	for _, entry in ipairs(spells) do byID[entry.spellID] = entry end
	for index, spellID in ipairs(orderedIDs) do spells[index] = byID[spellID] end
	CDAnnouncer.Refresh()
end
