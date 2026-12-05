local ADDON_NAME, BUI = ...

BluUI = BUI
BUI.ADDON_NAME = ADDON_NAME

function BUI.Print(message) print(BUI.C.CHAT_PREFIX .. message) end

local LibEMO = LibStub('LibEditModeOverride-1.0')
local leftWithInfo = setmetatable({}, { __mode = 'k' })

function BUI.LeaveFrameManager(frame, point, relativePoint, offsetX, offsetY)
	local systemInfo = frame.systemInfo
	if not (systemInfo and systemInfo.isInDefaultPosition) then return end
	if leftWithInfo[frame] == systemInfo then return end
	if InCombatLockdown() or not LibEMO:IsReady() then return end
	leftWithInfo[frame] = systemInfo
	LibEMO:LoadLayouts()
	if not LibEMO:CanEditActiveLayout() or not LibEMO:HasEditModeSettings(frame) then return end
	LibEMO:ReanchorFrame(frame, point, UIParent, relativePoint, offsetX, offsetY)
	LibEMO:SaveOnly()
end

function BUI.GetDB()
	return BUI.db and BUI.db.profile
end

function BUI.GetAceDB()
	return BUI.db
end

function BUI.IsModuleEnabled(key)
	local db = BUI.GetDB()
	return not db or db.modules[key] ~= false
end

local bootedModules

function BUI.BootedModules()
	return bootedModules
end

BUI.ModuleControls = {}
function BUI.RegisterModuleControl(key, handler) BUI.ModuleControls[key] = handler end
function BUI.ApplyModuleRuntime(key)
	local handler = BUI.ModuleControls[key]
	if not handler then return false end
	handler(BUI.IsModuleEnabled(key))
	return true
end

function BUI.SetModuleEnabled(key, enabled)
	BUI.GetDB().modules[key] = enabled and true or false
	return BUI.ApplyModuleRuntime(key)
end

local moduleChangeListeners = {}

function BUI.OnModuleChange(key, callback) moduleChangeListeners[key] = callback end
function BUI.NotifyModuleChange(key)
	local callback = moduleChangeListeners[key]
	if callback then callback() end
end

local BUILib     = LibStub('BUILib')
local AceAddon = LibStub('AceAddon-3.0')
local AceDB    = LibStub('AceDB-3.0')
BUI.BUILibClient = BUILib.NewClient('BluUI', {
	getDB     = BUI.GetDB,
	mediaPath = BUI.C.MEDIA_PATH,
	font      = BUI.C.FONT_PATH,
	default   = true,
})
BUI.Modals = BUI.BUILibClient.Modals
BUILib.Controls.SetColorPickerDB(BUI.GetDB)
BUI.Version = C_AddOns.GetAddOnMetadata(ADDON_NAME, 'Version')

local reloadRefused = false

local function NoteReloadRefused(_, addonName, blockedCall)
	if addonName == ADDON_NAME and blockedCall == 'Reload()' then reloadRefused = true end
end

function BUI.Reload()
	reloadRefused = false
	BUI.Events:Register('ADDON_ACTION_BLOCKED', 'Core.Reload', NoteReloadRefused)
	ReloadUI()
	BUI.Events:Unregister('ADDON_ACTION_BLOCKED', 'Core.Reload')
	if reloadRefused then BUI.Print('The game refused the reload from this button. Type /reload instead.') end
end

local Addon = AceAddon:NewAddon('BluUI')
LibStub('AceHook-3.0'):Embed(BUI)

local SCALE_FLOOR, SCALE_CEILING = 0.35, 1.15

local function ClampScale(value)
	if value < SCALE_FLOOR then return SCALE_FLOOR end
	if value > SCALE_CEILING then return SCALE_CEILING end
	return value
end

function BUI.ScaleBounds()
	return SCALE_FLOOR, SCALE_CEILING
end

function BUI.ClampedUIScale()
	return ClampScale(BUI.Pixel.PerfectScale())
end

function BUI.AppliedUIScale()
	local db = BUI.GetDB()
	local saved = db and db.uiScale.scale
	local best = BUI.ClampedUIScale()
	if saved and BUI.ApproxEqual(saved, best) then return best end
	if saved then return ClampScale(saved) end
	return best
end

function BUI.ApplyScale()
	local newScale = BUI.AppliedUIScale()
	BUI.Events:AfterCombat(function()
		if BUI.ApproxEqual(UIParent:GetScale(), newScale, 0.000001) then return end
		BUI._applyingScale = true
		UIParent:SetScale(newScale)
		BUI._applyingScale = false
		BUI.Minimap.ApplyPosition()
	end, 'ApplyScale.SetScale')
end

function BUI:OnNewProfile(_, db)
	if BUI._suppressProfileCallback then return end
	BUI.ExportImport.ApplyDefaultProfile(rawget(db, 'profile'))
end

function BUI:OnProfileChanged(event)
	if BUI._suppressProfileCallback then return end
	if event == 'OnProfileReset' then BUI.ExportImport.ApplyDefaultProfile(BUI.GetDB()) end

	BUI.MigrateProfile(BUI.GetDB())
	BUI.Skinning.SeedSkinStates()
	BUI.PageEngine.RebuildAllPages()
	BUI.ExportImport.RefreshAllModules()
end

local function AdoptOldDB(legacyDatabase)
	local copy = CopyTable(legacyDatabase)
	BUI.FixLegacyValues(copy)
	return copy
end

function BUI.ImportAzorProfiles()
	if type(AzortharionUI_DB) == 'table' then
		BluUI_DB.__forceAdoptOnLoad = true
	else
		C_AddOns.EnableAddOn('AzortharionUI')
		BluUI_DB.__forceAdoptOnLoad = 'disableAfter'
	end
	BUI.Reload()
end

local function PromptAzorImport()
	BUI.Modals.Confirm({
		title = 'AzortharionUI Detected',
		message = 'Import your AzortharionUI profiles into BluUI?',
		confirmText = 'Import & Reload', cancelText = 'Not Now', fullscreen = true,
		onConfirm = BUI.ImportAzorProfiles,
		onCancel = function()
			BluUI_DB.__azorImportDeclined = true
			BUI.Print('Skipped. Import later from the Profiles page.')
		end,
	})
end

local PREVIEW_LOCKS = { 'combatTimer', 'combatRes', 'combatMessage', 'secondaryStats', 'keystoneReminder', 'privateWarning', 'durabilityWarning', 'talentReminder', 'auras', 'gcdHistory', 'markers' }
local AURA_PREVIEW_LOCKS = { 'lowHpLocked', 'markLocked' }

local function ClosePreviews(profile)
	for _, settings in pairs(profile) do
		if type(settings) == 'table' and settings.showAnchor == true then settings.showAnchor = false end
	end
	for _, key in ipairs(PREVIEW_LOCKS) do
		local settings = profile[key]
		if type(settings) == 'table' and settings.locked == false then settings.locked = true end
	end
	local auras = profile.auras
	if type(auras) ~= 'table' then return end
	for _, key in ipairs(AURA_PREVIEW_LOCKS) do
		if auras[key] == false then auras[key] = true end
	end
end

function Addon:OnInitialize()
	local forcedAdopt = BluUI_DB and BluUI_DB.__forceAdoptOnLoad
	if BluUI_DB then BluUI_DB.__forceAdoptOnLoad = nil end

	if forcedAdopt and type(AzortharionUI_DB) == 'table' then
		BluUI_DB = AdoptOldDB(AzortharionUI_DB)
		BluUI_DB.__adoptedLegacySettings_v2 = true
		if forcedAdopt == 'disableAfter' then
			C_AddOns.DisableAddOn('AzortharionUI')
			C_Timer.After(1, function()
				BUI.Print('Profiles copied, reloading.')
				C_Timer.After(1.5, BUI.Reload)
			end)
		else
			C_Timer.After(1, function()
				BUI.Print('Copied your AzortharionUI profiles.')
			end)
		end
	elseif forcedAdopt then
		C_Timer.After(1, function()
			BUI.Print('AzortharionUI did not load. Enable it and retry.')
		end)
	elseif type(AzortharionUI_DB) == 'table'
		and not (BluUI_DB and (BluUI_DB.__adoptedLegacySettings_v2 or BluUI_DB.__azorImportDeclined)) then
		BUI.Events:Once('PLAYER_ENTERING_WORLD', 'AzorImportPrompt', function()
			C_Timer.After(2, PromptAzorImport)
		end)
	end

	local savedVariables = BluUI_DB or {}
	local charKey = UnitName('player') .. ' - ' .. GetRealmName()
	local isNewChar = not (savedVariables.profileKeys and savedVariables.profileKeys[charKey])
	local knownProfiles = {}
	for name in pairs(savedVariables.profiles or {}) do knownProfiles[name] = true end

	BUI.db = AceDB:New('BluUI_DB', BUI.Defaults, true)

	BUI.BUILibClient.SetCardStyle('datasheet')

	if isNewChar and BUI.db.global.defaultProfile then
		local target = BUI.db.global.defaultProfile
		if target ~= BUI.db:GetCurrentProfile() then
			BUI.db:SetProfile(target)
		end
	end
	if not knownProfiles[BUI.db:GetCurrentProfile()] then
		BUI.ExportImport.ApplyDefaultProfile(BUI.db.profile)
	end
	BUI.db.RegisterCallback(BUI, 'OnNewProfile', 'OnNewProfile')

	for _, event in ipairs({ 'OnProfileChanged', 'OnProfileCopied', 'OnProfileReset' }) do
		BUI.db.RegisterCallback(BUI, event, 'OnProfileChanged')
	end

	BUI.RunMigrations()
	BUI.Skinning.SeedSkinStates()

	BUI.Print('Using profile: |cff' .. BUI.C.COLOR_PINK .. BUI.db:GetCurrentProfile() .. '|r')
	BUI.InitializeMinimapButton()
end

function Addon:OnEnable()
	BUI.SpecProfiles.ApplyOnLogin()
	ClosePreviews(BUI.db.profile)
	BUI.Pixel.Sync()
	BUI.ApplyScale()
	BUI.BUILibClient.SetFont(BUI.WindowFont())

	BUI.BUILibClient.defaultWidth = BUI.C.PAGE_CONTENT_W
	BUI.BUILibClient.bodyFont = BUI.GetGlobalFont()

	bootedModules = {}
	for key, enabled in pairs(BUI.GetDB().modules) do bootedModules[key] = enabled ~= false end

	if BUI.IsModuleEnabled('actionBars') then BUI.ActionBars.Initialize() end
	if BUI.IsModuleEnabled('unitFrames') then BUI.UnitFrames:Initialize() end
	if BUI.IsModuleEnabled('groupFrames') then BUI.GroupFrames.Initialize() end
	if BUI.IsModuleEnabled('cdm') then BUI.CDM.Initialize() end
	if BUI.IsModuleEnabled('castBars') then C_Timer.After(0.1, BUI.CastBar.RefreshAll) end

	BUI.BUILibClient.Layout.SetStyle(BUI.db.global.layoutStyle)

	local function ReassertBUILib()
		BUILib.SetDefaultClient(BUI.BUILibClient)
		BUI.BUILibClient.Colors.RefreshAccent()
	end
	ReassertBUILib()

	local lastSpecID
	BUI.Events:Register('PLAYER_ENTERING_WORLD', 'Core.SpecPageRebuildSeed', function()
		if lastSpecID == nil then lastSpecID = PlayerUtil.GetCurrentSpecID() end
		if lastSpecID then BUI.Events:Unregister('PLAYER_ENTERING_WORLD', 'Core.SpecPageRebuildSeed') end
	end)
	BUI.Events:OnTalentBurst('Core.SpecPageRebuild', function()
		local specID = PlayerUtil.GetCurrentSpecID()
		if not specID or specID == lastSpecID then return end
		lastSpecID = specID
		BUI.PageEngine.RebuildAllPages()
	end)

	BUI.ReassertBUILib = ReassertBUILib
	local pink = BUI.C.COLOR_PINK
	BUI.Print('Loaded! Type |cff' .. pink .. '/bui|r, |cff' .. pink .. '/blu|r, or |cff' .. pink .. '/bluui|r to open menu!')

	BUI.Events:Once('PLAYER_ENTERING_WORLD', 'Core', function()
		ReassertBUILib()
		local scaleBefore = UIParent:GetScale()
		BUI.ApplyScale()
		if not BUI.ApproxEqual(scaleBefore, UIParent:GetScale()) then
			BUI.ExportImport.RefreshAllModules()
		else
			if BUI.IsModuleEnabled('unitFrames') then BUI.UnitFrames.RefreshAnchoredFrames() end
			BUI.GroupFrames.RefreshPartyAnchor()
			BUI.Skinning.RefreshAll()
		end
		if BUI.IsModuleEnabled('cdm') then BUI.QueueStartupCheck(BUI.CDM.CheckDisabled) end
		BUI.QueueStartupCheck(BUI.CheckPlatynatorPrompt)
		if BUI.IsModuleEnabled('cdm') then BUI.QueueStartupCheck(BUI.CDM.CheckUtilityPrompt) end
	end)
end
