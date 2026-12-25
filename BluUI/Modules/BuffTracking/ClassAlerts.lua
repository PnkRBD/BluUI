local _, BUI = ...

local BuffTracking = BUI.BuffTracking
local Display = BuffTracking.Display
local Events = BUI.Events
local Tools = BUI.Tools

local SPELLFIRE_SALVO = 1260616

local function MaxSalvo()
	return C_SpellBook.IsSpellKnown(SPELLFIRE_SALVO) and 25 or 20
end

local function MaxFreezing() return 20 end

-- spells is the buff to watch per spec, unit and filter are for the ones that aren't on you
local ALERTS = {
	DRUID = {
		{ key = 'druidClearcasting', frame = 'BUI_DruidClearcasting', spells = { [2] = 135700, [4] = 16870 } },
	},
	MAGE = {
		{ key = 'mageArcaneSalvo', frame = 'BUI_MageArcaneSalvo', spells = { [1] = 1242974 }, counted = true, maxStacks = MaxSalvo },
		{
			key = 'mageFreezing', frame = 'BUI_MageFreezing', spells = { [3] = 1221389 }, counted = true, maxStacks = MaxFreezing,
			unit = 'target', filter = 'HARMFUL|PLAYER',
		},
	},
	MONK = {
		{ key = 'monkVivaciousVivification', frame = 'BUI_MonkVivaciousVivification', spells = { [2] = 392883 } },
	},
	PALADIN = {
		{ key = 'paladinInfusionOfLight', frame = 'BUI_PaladinInfusionOfLight', spells = { [1] = 54149 }, counted = true },
		{ key = 'paladinHandOfDivinity', frame = 'BUI_PaladinHandOfDivinity', spells = { [1] = 414273 }, counted = true },
		{ key = 'paladinEmpyreanLegacy', frame = 'BUI_PaladinEmpyreanLegacy', spells = { [1] = 387178 } },
	},
}

local _, playerClass = UnitClass('player')
local alerts = ALERTS[playerClass]
-- stays nil while the module is off
local spec
local scan

function BuffTracking.IsSpec(class, index)
	return class == playerClass and index == spec
end

if not alerts then return end

local function ReadSpec()
	spec = C_SpecializationInfo.GetSpecialization()
end

local function Stacks(alert)
	local spellID = alert.spells[spec]
	if not spellID or alert.unit then return 0 end
	local stacks = not Tools.AuraQueriesBlocked() and Tools.GetAuraStacks(spellID)
	if not stacks then
		local isUp = scan.HasAura(spellID)
		-- can't tell, stick with the last answer or it dings again after every fight
		if isUp == nil then return alert.lastStacks or 0 end
		stacks = isUp and 1 or 0
	end
	alert.lastStacks = stacks
	return stacks
end

local function CreateAlert(alert)
	local spells = {}
	for _, spellID in pairs(alert.spells) do spells[spellID] = true end
	Display.CreateTracker({
		settingsKey = alert.key,
		frameName = alert.frame,
		spells = spells,
		counted = alert.counted,
		maxStacks = alert.maxStacks,
		unit = alert.unit,
		filter = alert.filter,
		getStacks = function() return Stacks(alert) end,
		isActive = function() return alert.spells[spec] ~= nil end,
	}).Refresh()
end

Events:OnLogin('ClassAlerts', function()
	ReadSpec()
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'ClassAlerts', ReadSpec)

	local watched = {}
	for _, alert in ipairs(alerts) do
		for _, spellID in pairs(alert.spells) do watched[spellID] = true end
	end
	scan = BuffTracking.NewCDMScan(watched)
	scan.Build()

	for _, alert in ipairs(alerts) do CreateAlert(alert) end
	-- lifebloom may have started before we knew the spec
	Display.RecheckAllActive()
end, 'buffTracking')
