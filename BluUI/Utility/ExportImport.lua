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
	datatextBars = { 'datatextBarsInit', 'datatextMinimap' },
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

ExportImport.Pack = Pack

local function Inflate(text)
	local decoded = LibDeflate:DecodeForPrint(text)
	if not decoded then return nil, 'Failed to decode string' end
	local inflated = LibDeflate:DecompressDeflate(decoded)
	if not inflated then return nil, 'Failed to decompress' end
	return inflated
end

-- only for what we packed ourselves
function ExportImport.Unpack(text)
	local _, data = LibSerialize:Deserialize((Inflate(text)))
	return data
end

function ExportImport.DecodeImportString(text)
	text = strtrim(text)
	if text:sub(1, #PROFILE_PREFIX) ~= PROFILE_PREFIX then return nil, 'Not a BluUI profile' end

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

function ExportImport.CollectSettings(name)
	local profile = DeepCopy(BUI.db.profiles[name])
	-- only the one you're on has its defaults in there
	MergeDefaults(profile, BUI.Defaults.profile)

	local data = { _version = BUI.Version, _addon = 'BluUI', _profileName = name }
	for key, value in pairs(profile) do
		if IsSetting(key) and key ~= 'chatHistory' then data[key] = CopyClean(value) end
	end
	data._migrations = MigrationMarkers(profile.general)
	local saved = FindSavedTheme(profile.windowTheme.name)
	if saved then data._savedTheme = { name = saved.name, theme = CopyClean(saved.theme) } end
	return data
end

function ExportImport.PackSettings(data)
	return PROFILE_PREFIX .. Pack(data)
end

function ExportImport.ExportSettings(name)
	local data = ExportImport.CollectSettings(name)
	-- your layouts, they have nothing to do with a profile you aren't on
	if name == BUI.db:GetCurrentProfile() then data._cdmLayoutData = BUI.CDM.Profiles.ExportCurrent() end
	return ExportImport.PackSettings(data)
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
		BUI.FitToScreen(factoryProfile)
	end
	return factoryProfile
end

-- runs the getter with the shipped profile in place of yours
function BUI.ShippedRead(read)
	local GetDB = BUI.GetDB
	local shipped = ExportImport.FactoryProfile()
	BUI.GetDB = function() return shipped end
	local isFine, first, second, third, fourth = pcall(read)
	BUI.GetDB = GetDB
	if isFine then return first, second, third, fourth end
end

-- what it would look like, without switching to it
function ExportImport.ReadProfile(data)
	local profile = {}
	CopySettings(data, profile)
	RestoreMigrationMarkers(profile, data)
	BUI.MigrateProfile(profile)
	return profile
end

local function ApplyShipped(profile, data)
	CopySettings(data, profile)
	BUI.FitToScreen(profile)
	RestoreMigrationMarkers(profile, data)
	BUI.CustomBars.AdoptProfileSpells()
end

function ExportImport.ApplyDefaultProfile(profile)
	ApplyShipped(profile, ShippedData())
end

function ExportImport.ApplyInstall(profile, install)
	ApplyShipped(profile, ExportImport.DecodeImportString(install.data))
	if install.row2Count then profile.cdm.essential.row2Count = install.row2Count end
end

local function RefreshWindow()
	BUI.ApplyScale()
	BUI.Scale.SyncButtons()
	BUI.BUILibClient.SetFont(BUI.WindowFont())

	local window = BUI.PageEngine.window
	if window then
		-- the look first, rows are as tall as their text
		window.theme = BUI.GetDB().windowTheme
		-- the old pages still read the profile you left, painting those breaks
		BUI.PageEngine.RebuildAllPages()
		window:Repaint()
	end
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
	BUI.Datatext.Initialize()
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

function ExportImport.ProfileName(data)
	local name = type(data._profileName) == 'string' and strtrim(data._profileName) or ''
	if name == '' or strlenutf8(name) > NAME_LIMIT then return FALLBACK_NAME end
	return name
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
		KeepImportedLook(profile.windowTheme, ExportImport.ProfileName(data))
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

local function ShowResult(profileName, note)
	local message = "Now on '" .. profileName .. "'. "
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

function ExportImport.LoadProfile(name, data, sections)
	-- its undo would write into what's about to be replaced
	BUI.EditMode.Close()
	BUI._suppressProfileCallback = true
	BUI.SpecProfiles.SwitchTo(name)
	BUI._suppressProfileCallback = nil
	ApplySections(BUI.GetDB(), data, sections)
end

function ExportImport.FinishImport(name, data)
	ExportImport.RefreshAllModules()
	OfferCDMLayouts(data._cdmLayoutData, function(note) ShowResult(name, note) end)
end
