local _, BUI = ...

local GetSpellName, GetSpellTexture = C_Spell.GetSpellName, C_Spell.GetSpellTexture
local debugprofilestop = debugprofilestop

local IconSearch = {}
BUI.IconSearch = IconSearch

-- the game has no list of spells, so try every number
local LAST_SPELL = 1200000
local BUDGET_MS = 1

-- three plain lists, a table per spell eats a lot more memory
local names, lowerNames, icons = {}, {}, {}
local seen = {}
local waiting = {}
local scanner
local scanned = 0
local ready = false

local function AddSpell(spellID)
	local name = GetSpellName(spellID)
	local icon = name and GetSpellTexture(spellID)
	if not icon or icon == 0 then return end

	seen[name] = seen[name] or {}
	if seen[name][icon] then return end
	seen[name][icon] = true
	local index = #names + 1
	names[index], lowerNames[index], icons[index] = name, name:lower(), icon
end

local function Finish()
	scanner:SetScript('OnUpdate', nil)
	seen = nil
	ready = true
	for _, OnReady in ipairs(waiting) do OnReady() end
end

local function Scan()
	local deadline = debugprofilestop() + BUDGET_MS
	while scanned < LAST_SPELL do
		scanned = scanned + 1
		AddSpell(scanned)
		if scanned % 128 == 0 and debugprofilestop() > deadline then return end
	end
	Finish()
end

function IconSearch.Ready()
	return ready
end

function IconSearch.Progress()
	return scanned / LAST_SPELL
end

function IconSearch.EnsureIndex(onReady)
	if ready then
		if onReady then onReady() end
		return
	end
	if onReady then table.insert(waiting, onReady) end
	if scanner then return end
	scanner = CreateFrame('Frame')
	scanner:SetScript('OnUpdate', Scan)
end

-- names that start with it come first
function IconSearch.Search(query, cap)
	query = query:lower()
	local starting, containing = {}, {}
	for index, name in ipairs(lowerNames) do
		local position = name:find(query, 1, true)
		if position == 1 then
			table.insert(starting, index)
			if #starting == cap then break end
		elseif position and #containing < cap * 4 then
			table.insert(containing, index)
		end
	end

	tAppendAll(starting, containing)
	local results, taken = {}, {}
	for _, index in ipairs(starting) do
		local icon = icons[index]
		if not taken[icon] then
			taken[icon] = true
			table.insert(results, { icon = icon, name = names[index] })
			if #results == cap then break end
		end
	end
	return results
end
