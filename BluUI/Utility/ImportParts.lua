local _, BUI = ...

local CopyClean, MergeDefaults = BUI.ExportImport.CopyClean, BUI.ExportImport.MergeDefaults
local COMPANIONS = BUI.ExportImport.CompanionKeys

local ImportParts = {}
BUI.ImportParts = ImportParts

-- not in here means nobody can import it
local PARTS = {
	{ name = 'Core', sections = {
		{ key = 'general', name = 'Theme & Fonts' },
		{ key = 'windowTheme', name = 'Window Look' },
		{ key = 'modules', name = 'Module Toggles' },
		{ key = 'interface', name = 'Interface & Minimap' },
		{ key = 'skinning', name = 'Skinning' },
		{ key = 'dashboardPage', name = 'Dashboard' },
		{ key = 'colors', name = 'Colors' },
	}},
	{ name = 'Frames', sections = {
		{ key = 'unitFrames', name = 'Unit Frames' },
		{ key = 'groupFrames', name = 'Group Frames' },
		{ key = 'castBars', name = 'Cast Bars' },
		{ key = 'actionBars', name = 'Action Bars' },
	}},
	{ name = 'Cooldowns and power', sections = {
		{ key = 'cdm', name = 'Cooldown Manager' },
		{ key = 'powerBar', name = 'Primary Power' },
		{ key = 'secondaryPower', name = 'Secondary Power' },
	}},
	{ name = 'Auras and tracking', sections = {
		{ key = 'customBars', name = 'Custom Bars' },
		{ key = 'auras', name = 'Warning Auras' },
		{ key = 'auraFilters', name = 'Aura Filters' },
		{ key = 'cdAnnouncer', name = 'CD Announcer' },
		{ key = 'cooldownFlash', name = 'Cooldown Flash' },
		{ key = 'bloodlust', name = 'Bloodlust Tracker' },
		{ key = 'gatewayAlert', name = 'Gateway Alert' },
		{ key = 'keystoneReminder', name = 'Keystone Reminder' },
		{ key = 'keyReroll', name = 'Key Re-roll' },
		{ key = 'privateWarning', name = 'Private Warning' },
		{ key = 'durabilityWarning', name = 'Durability Warning' },
		{ key = 'talentReminder', name = 'Talent Reminder' },
		{ key = 'secondaryStats', name = 'Secondary Stats' },
		{ key = 'auraGroups', name = 'Aura Groups' },
	}},
	{ name = 'On screen', sections = {
		{ key = 'datatextBars', name = 'Datatext Bars' },
		{ key = 'cursor', name = 'Cursor' },
		{ key = 'crosshair', name = 'Crosshair' },
		{ key = 'markers', name = 'Markers' },
		{ key = 'buffFrames', name = 'Buffs & Debuffs' },
		{ key = 'gcdHistory', name = 'GCD History' },
	}},
	{ name = 'Automation and social', sections = {
		{ key = 'social', name = 'Social' },
		{ key = 'premadeGroups', name = 'Premade Groups' },
		{ key = 'mythicLoot', name = 'Mythic+ Loot' },
		{ key = 'automation', name = 'Automation' },
		{ key = 'combatLogging', name = 'Combat Logging' },
		{ key = 'keySummary', name = 'Summary After a Key' },
	}},
	{ name = 'Combat', sections = {
		{ key = 'damageMeter', name = 'Damage Meter' },
		{ key = 'combatMessage', name = 'Combat Message' },
		{ key = 'combatTimer', name = 'Combat Timer' },
		{ key = 'combatRes', name = 'Combat Rez' },
	}},
	{ name = 'Buff tracking', sections = {
		{ key = 'hunterTip', name = 'Hunter Tip' },
		{ key = 'hunterPreciseShots', name = 'Hunter Precise Shots' },
		{ key = 'hunterLockAndLoad', name = 'Hunter Lock and Load' },
		{ key = 'hunterBulletstorm', name = 'Hunter Bulletstorm' },
		{ key = 'hunterKillCommand', name = 'Hunter Kill Command' },
		{ key = 'hunterCobraFang', name = 'Hunter Cobra Fang' },
		{ key = 'hunterRaptorSwipe', name = 'Hunter Raptor Swipe' },
		{ key = 'hunterRaptorPrompt', name = 'Hunter Raptor Prompt' },
		{ key = 'hunterChakram', name = 'Hunter Moonlight Chakram' },
		{ key = 'packLeader', name = 'Pack Leader' },
		{ key = 'smartMisdirect', name = 'Smart Misdirection' },
		{ key = 'misdirectAlert', name = 'Misdirect Alert' },
		{ key = 'petAlert', name = 'Pet Alert' },
		{ key = 'killCommandOverlay', name = 'Pack Leader Overlay on KC' },
		{ key = 'monkVivaciousVivification', name = 'Monk Vivacious Vivification' },
		{ key = 'druidLifebloom', name = 'Druid Lifebloom Refresh' },
		{ key = 'druidClearcasting', name = 'Druid Clearcasting' },
		{ key = 'mageArcaneSalvo', name = 'Mage Arcane Salvo' },
		{ key = 'mageFreezing', name = 'Mage Freezing' },
		{ key = 'paladinInfusionOfLight', name = 'Paladin Infusion of Light' },
		{ key = 'paladinHandOfDivinity', name = 'Paladin Hand of Divinity' },
		{ key = 'paladinEmpyreanLegacy', name = 'Paladin Empyrean Legacy' },
		{ key = 'paladinBeaconOfLight', name = 'Paladin Beacon of Light' },
		{ key = 'paladinBeaconOfFaith', name = 'Paladin Beacon of Faith' },
		{ key = 'paladinBeaconOfVirtue', name = 'Paladin Beacon of Virtue' },
	}},
	{ name = 'Layout', sections = {
		{ key = 'editMode', name = 'Edit Mode' },
		{ key = 'framePositions', name = 'Frame Positions' },
		{ key = 'moveFrames', name = 'Moved Blizzard Frames' },
		{ key = 'alerts', name = 'Alert Position' },
		{ key = 'uiScale', name = 'UI Scale' },
	}},
}

-- with the defaults back in, nobody saves those
local function Filled(settings, key)
	local default = BUI.Defaults.profile[key]
	if settings == nil then return BUI.Tools.DeepCopy(default) end
	local filled = CopyClean(settings)
	if type(filled) == 'table' and type(default) == 'table' then MergeDefaults(filled, default) end
	return filled
end

local function IsSame(left, right)
	if type(left) ~= 'table' or type(right) ~= 'table' then return left == right end
	return tCompare(left, right, math.huge)
end
ImportParts.IsSame = IsSame

function ImportParts.Take(name, key)
	return Filled(BUI.db.profiles[name][key], key)
end

-- one part out of another profile, the rest of yours stays
function ImportParts.CopyFrom(name, key)
	BUI.GetDB()[key] = ImportParts.Take(name, key)
end

function ImportParts.Read(text)
	local data, problem = BUI.ExportImport.DecodeImportString(text)
	if not data then return nil, problem end
	return {
		name = BUI.ExportImport.ProfileName(data), data = data, text = strtrim(text):sub(1, 200),
		-- older ones just say 2
		madeWith = type(data._version) == 'string' and 'made with v' .. data._version or '',
	}
end

-- every part of what somebody sent, and what in it isn't the same as in the profile it goes into
function ImportParts.Compare(data, profile)
	local function IsThere(section)
		return data[section.key] ~= nil
	end
	local function IsDifferent(key)
		return data[key] ~= nil and not IsSame(Filled(profile[key], key), Filled(data[key], key))
	end
	local function IsChanged(section)
		return IsDifferent(section.key) or ContainsIf(COMPANIONS[section.key] or {}, IsDifferent)
	end

	local parts = {}
	for index, part in ipairs(PARTS) do
		local changed = tFilter(part.sections, IsChanged, true)
		parts[index] = { name = part.name, isThere = ContainsIf(part.sections, IsThere), changed = changed, isWanted = #changed > 0 }
	end
	return parts
end

function ImportParts.Wanted(parts)
	local sections = {}
	for _, part in ipairs(parts) do
		if part.isWanted then
			for _, section in ipairs(part.changed) do table.insert(sections, section.key) end
		end
	end
	return sections
end
