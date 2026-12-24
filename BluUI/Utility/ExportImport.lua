local _, BUI = ...

local LibSerialize = LibStub('LibSerialize')
local LibDeflate = LibStub('LibDeflate')
local DeepCopy = BUI.Tools.DeepCopy

local ExportImport = {}
BUI.ExportImport = ExportImport

local PROFILE_PREFIX = 'BUI2='
local THEME_PREFIX = 'BUITHEME='
local FALLBACK_NAME = 'Imported'
local NAME_LIMIT = 50

-- settings without a checkbox of their own, they come along with these
local COMPANIONS = {
	powerBar = { 'powerScope', 'powerVariants' },
	secondaryPower = { 'powerScope', 'powerVariants' },
	datatextBars = { 'datatextBarsInit', 'datatextEnabled', 'datatextMinimap' },
	skinning = { 'chatGeometry' },
	social = {
		'socialShowBattleTag', 'socialAdvancedView', 'socialCollapsedSections', 'socialInGameOnly', 'socialFavoritesOnly', 'socialHideApp',
		'datatextSortState', 'guildTooltipScore', 'guildTooltipRanks',
	},
}
ExportImport.CompanionKeys = COMPANIONS

-- anything starting with _ is ours, not a setting
local function IsSetting(key)
	return type(key) == 'string' and not key:match('^_')
end

local function CopyClean(source)
	if type(source) ~= 'table' then return source end
	local copy = {}
	for key, value in pairs(source) do
		if type(key) ~= 'string' or IsSetting(key) then copy[key] = CopyClean(value) end
	end
	return copy
end
ExportImport.CopyClean = CopyClean

local function MergeDefaults(saved, defaults)
	for key, value in pairs(defaults) do
		if saved[key] == nil then
			saved[key] = DeepCopy(value)
		elseif type(value) == 'table' and type(saved[key]) == 'table' then
			MergeDefaults(saved[key], value)
		end
	end
end
ExportImport.MergeDefaults = MergeDefaults

local function CopySettings(source, profile, wanted)
	for key, value in pairs(source) do
		if IsSetting(key) and (not wanted or wanted[key]) then profile[key] = CopyClean(value) end
	end
	MergeDefaults(profile, BUI.Defaults.profile)
end

local function Pack(data)
	return LibDeflate:EncodeForPrint(LibDeflate:CompressDeflate(LibSerialize:Serialize(data)))
end

local function Inflate(text)
	local decoded = LibDeflate:DecodeForPrint(text)
	if not decoded then return nil, 'Failed to decode string' end
	local inflated = LibDeflate:DecompressDeflate(decoded)
	if not inflated then return nil, 'Failed to decompress' end
	return inflated
end

function ExportImport.DecodeImportString(text)
	text = strtrim(text)
	if text:sub(1, #PROFILE_PREFIX) ~= PROFILE_PREFIX then return nil, 'Not a BUI2 string' end

	local inflated, problem = Inflate(text:sub(#PROFILE_PREFIX + 1))
	if not inflated then return nil, problem end
	local success, data = LibSerialize:Deserialize(inflated)
	if not success then return nil, 'Failed to deserialize: ' .. tostring(data) end
	if type(data) ~= 'table' then return nil, 'Invalid data format' end
	if data._addon ~= 'BluUI' then return nil, 'Not a BluUI profile' end
	return data
end

local function CleanColor(color)
	if type(color) ~= 'table' then return nil end
	for index = 1, 3 do
		if type(color[index]) ~= 'number' then return nil end
	end
	return { color[1], color[2], color[3], type(color[4]) == 'number' and color[4] or 1 }
end

-- comes from other people, only take what we know
local function CleanTheme(source)
	local theme = { mode = 'dark' }
	if type(source.dark) == 'table' then
		theme.dark = {}
		for role, color in pairs(source.dark) do
			if type(role) == 'string' then theme.dark[role] = CleanColor(color) end
		end
	end
	if type(source.fonts) == 'table' then
		theme.fonts = {}
		for role, name in pairs(source.fonts) do
			if type(role) == 'string' and type(name) == 'string' then theme.fonts[role] = name end
		end
	end
	if source.edgeAccent == false then theme.edgeAccent = false end
	if source.separators == 'solid' then theme.separators = 'solid' end
	return theme
end

function ExportImport.ExportTheme(name, theme)
	return THEME_PREFIX .. Pack({ name = name, theme = CleanTheme(theme) })
end

function ExportImport.DecodeTheme(text)
	text = strtrim(text)
	if text:sub(1, #THEME_PREFIX) ~= THEME_PREFIX then return nil, 'Not a BluUI theme string' end
	local inflated = Inflate(text:sub(#THEME_PREFIX + 1))
	if not inflated then return nil, 'Could not read the theme string' end
	local success, data = LibSerialize:Deserialize(inflated)
	if not success or type(data) ~= 'table' or type(data.theme) ~= 'table' then return nil, 'Not a BluUI theme string' end
	return CleanTheme(data.theme), type(data.name) == 'string' and data.name or nil
end

local function FindSavedTheme(name)
	for _, saved in ipairs(BUI.db.global.savedThemes) do
		if saved.name == name then return saved end
	end
end

local function SaveTheme(name, theme)
	table.insert(BUI.db.global.savedThemes, { name = name, theme = CopyClean(theme), time = time() })
end

local function AdoptSavedTheme(entry)
	if type(entry) ~= 'table' or type(entry.name) ~= 'string' or type(entry.theme) ~= 'table' then return end
	if not FindSavedTheme(entry.name) then SaveTheme(entry.name, entry.theme) end
end

local function IsCustomLook(look)
	for key, value in pairs(look) do
		if key ~= 'name' and key ~= 'mode' and (type(value) ~= 'table' or next(value) ~= nil) then return true end
	end
	return false
end

-- a look without a name goes in the saved themes, or it's gone the first time you pick another
local function KeepImportedLook(look, profileName)
	if look.name or not IsCustomLook(look) then return end
	for _, saved in ipairs(BUI.db.global.savedThemes) do
		if BUI.SameThemeLook(saved.theme, look) then
			look.name = saved.name
			return
		end
	end

	local base = profileName .. ' (imported)'
	local name, copy = base, 1
	while FindSavedTheme(name) do
		copy = copy + 1
		name = base .. ' ' .. copy
	end
	SaveTheme(name, look)
	look.name = name
end

-- the default drops out of lists too, put it back so nobody gets holes
local function FillLists(settings, defaults)
	for key, value in pairs(defaults) do
		if settings[key] == nil then
			if type(key) == 'number' then settings[key] = value end
		elseif type(value) == 'table' and type(settings[key]) == 'table' then
			FillLists(settings[key], value)
		end
	end
end

-- what already got migrated, or it all runs again on the other side
local function MigrationMarkers(general)
	local markers = {}
	for key, value in pairs(general) do
		if type(key) == 'string' and not IsSetting(key) then markers[key] = value end
	end
	return markers
end

local function RestoreMigrationMarkers(profile, data)
	for key, value in pairs(data._migrations or {}) do profile.general[key] = value end
end

function ExportImport.ExportSettings()
	local profile, name = BUI.GetDB(), BUI.db:GetCurrentProfile()
	local data = { _version = 2, _addon = 'BluUI', _profileName = name }
	for key, value in pairs(profile) do
		if IsSetting(key) and key ~= 'chatHistory' then data[key] = CopyClean(value) end
	end
	FillLists(data, BUI.Defaults.profile)

	data._migrations = MigrationMarkers(profile.general)
	data._cdmLayoutData = BUI.CDM.Profiles.ExportCurrent()
	local saved = FindSavedTheme(profile.windowTheme.name)
	if saved then data._savedTheme = { name = saved.name, theme = CopyClean(saved.theme) } end
	return PROFILE_PREFIX .. Pack(data), name
end

local shippedData, factoryProfile

local function ShippedData()
	shippedData = shippedData or ExportImport.DecodeImportString(BUI.DefaultProfileString)
	return shippedData
end

function ExportImport.FactoryProfile()
	if not factoryProfile then
		factoryProfile = {}
		CopySettings(ShippedData(), factoryProfile)
	end
	return factoryProfile
end

function ExportImport.ApplyDefaultProfile(profile)
	CopySettings(ShippedData(), profile)
	RestoreMigrationMarkers(profile, ShippedData())
	BUI.CustomBars.AdoptProfileSpells()
end

local function RefreshWindow()
	BUI.ApplyScale()
	BUI.Scale.SyncButtons()
	BUI.BUILibClient.SetFont(BUI.WindowFont())
	if BUI.PageEngine.window then BUI.PageEngine.window:ApplyTheme(BUI.GetDB().windowTheme) end
	-- after the font, the rows are as tall as their text
	BUI.PageEngine.RebuildAllPages()
	BUI.Painter.Repaint()
end

function ExportImport.RefreshAllModules()
	local On = BUI.IsModuleEnabled
	if On('unitFrames') then
		BUI.UnitFrames.InvalidateFilterCache()
		BUI.UnitFrames:Refresh()
	end
	if On('groupFrames') then BUI.GroupFrames.OnProfileChanged() end
	if On('actionBars') then BUI.ActionBars.Refresh() end
	if On('cdm') then
		BUI.CDM.RefreshAll(true)
		BUI.CDM.RefreshAssistHighlight()
		BUI.CDM.PressHighlight.Refresh()
		BUI.CDM.RefreshProcMsgWatcher()
	end
	BUI.Power.Primary.Apply()
	BUI.Power.Secondary.Apply()
	BUI.GCDHistory.Toggle(On('streamerTools') and BUI.GetDB().gcdHistory.enabled)

	BUI.Auras.RefreshAll()
	BUI.Bloodlust.Refresh()
	BUI.CooldownFlash.Reload()
	BUI.BuffFrames.Initialize()
	BUI.CDAnnouncer.Initialize()
	BUI.Markers.Refresh()
	if On('datatext') then BUI.Datatext.Initialize() end
	if On('cursor') then BUI.MouseCursor.Initialize() end
	BUI.RefreshMinimapButton()
	BUI.MythicLoot.RefreshButton()
	if On('minimap') then BUI.Minimap.Initialize() end
	if On('cdm') then
		BUI.CustomBars.Initialize()
		BUI.CustomBars.RefreshAllBars()
	end
	if On('buffTracking') then BUI.BuffTracking.Display.RefreshAll() end
	BUI.DamageMeter.Refresh()
	BUI.Skinning.RefreshAll()
	BUI.MoveFrames.Refresh()

	RefreshWindow()
	if On('cdm') then
		BUI.CDM.ApplyAllPositions()
		BUI.CDM.NotifyDependents()
	end
	BUI.CombatLogging.Refresh()
	BUI.Settings.Apply()
end

local function HasStringKeys(candidate)
	for key in pairs(candidate) do
		if type(key) == 'string' then return true end
	end
	return false
end

local function Classify(saved, defaults, prefix, unknown, deprecated)
	for key, value in pairs(saved) do
		if IsSetting(key) then
			local path = prefix and prefix .. '.' .. key or key
			local default = defaults[key]
			if BUI.DeprecatedKeys[path] then
				table.insert(deprecated, path)
			elseif default == nil and not BUI.NilDefaultKeys[key] and not BUI.LiveOverrideKeys[path] then
				table.insert(unknown, path)
			elseif type(value) == 'table' and type(default) == 'table' and HasStringKeys(default) then
				Classify(value, default, path, unknown, deprecated)
			end
		end
	end

	-- in a list everybody looks like the first one
	local first = defaults[1]
	if type(first) ~= 'table' or not HasStringKeys(first) then return end
	for key, value in pairs(saved) do
		if type(key) == 'number' and type(value) == 'table' then
			Classify(value, first, prefix .. '[' .. key .. ']', unknown, deprecated)
		end
	end
end

function ExportImport.ClassifyData(data)
	local unknown, deprecated = {}, {}
	Classify(data, BUI.Defaults.profile, nil, unknown, deprecated)
	table.sort(unknown)
	table.sort(deprecated)
	return unknown, deprecated
end

local function ProfileName(name)
	name = type(name) == 'string' and strtrim(name) or ''
	if name == '' or strlenutf8(name) > NAME_LIMIT then return FALLBACK_NAME end
	return name
end

function ExportImport.ImportSettings(text, overwrite)
	local data, problem = ExportImport.DecodeImportString(text)
	if not data then return false, problem end
	local name = ProfileName(data._profileName)
	local taken = not overwrite and tContains(BUI.db:GetProfiles(), name)
	return taken and 'conflict' or 'chooser', name, data
end

local function ApplySections(profile, data, sections)
	local wanted = {}
	for _, key in ipairs(sections) do
		wanted[key] = true
		for _, companion in ipairs(COMPANIONS[key] or {}) do wanted[companion] = true end
	end

	CopySettings(data, profile, wanted)
	RestoreMigrationMarkers(profile, data)
	if wanted.customBars and data.customBars then BUI.CustomBars.AdoptProfileSpells() end
	if wanted.windowTheme then
		AdoptSavedTheme(data._savedTheme)
		KeepImportedLook(profile.windowTheme, ProfileName(data._profileName))
	end
end

local function OfferCDMLayouts(layouts, OnDone)
	if not layouts or layouts == '' then
		OnDone()
		return
	end
	local Profiles = BUI.CDM.Profiles
	BUI.Modals.Confirm({
		title = 'Cooldown Manager Layouts',
		message = 'This profile includes Cooldown Manager layouts.',
		confirmText = 'Add to Mine',
		laterText = 'Replace Everything',
		cancelText = 'Skip',
		fullscreen = true,
		onConfirm = function()
			local added, result = Profiles.ImportLayoutString(layouts)
			OnDone(added and 'Added ' .. result .. ' Cooldown Manager layout(s) next to your existing ones.' or result)
		end,
		onLater = function()
			local backed, backup = Profiles.AutoBackupSnapshot()
			local applied, problem = Profiles.ApplyLayoutData(layouts)
			if not applied then
				OnDone(problem)
			elseif backed then
				OnDone("Cooldown Manager layouts applied, the previous ones were saved as snapshot '" .. backup .. "'.")
			else
				OnDone('Cooldown Manager layouts applied.')
			end
		end,
		onCancel = OnDone,
	})
end

local function ShowResult(profileName, count, note)
	local message = "Now on '" .. profileName .. "'. " .. count .. ' section(s) imported. '
	if note then message = message .. note .. ' ' end
	BUI.Modals.Confirm({
		title = 'Import Complete',
		message = message .. 'Reload to apply.',
		confirmText = 'Reload Now',
		cancelText = 'Later',
		fullscreen = true,
		onConfirm = BUI.Reload,
	})
end

function ExportImport.StartImport(data, profileName)
	local current = DeepCopy(BUI.db.profiles[profileName] or {})
	BUI.ImportChooser.ShowChooser(data, current, function(sections)
		if #sections == 0 then return end
		BUI._suppressProfileCallback = true
		BUI.db:SetProfile(profileName)
		BUI._suppressProfileCallback = nil
		ApplySections(BUI.GetDB(), data, sections)
		ExportImport.RefreshAllModules()
		OfferCDMLayouts(data._cdmLayoutData, function(note) ShowResult(profileName, #sections, note) end)
	end)
end
