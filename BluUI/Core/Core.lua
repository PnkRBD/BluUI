local ADDON_NAME, BUI = ...

BluUI = BUI
BUI.ADDON_NAME = ADDON_NAME

function BUI.Print(message)
	print(BUI.C.CHAT_PREFIX .. message)
end

local LibEMO = LibStub('LibEditModeOverride-1.0')
local leftWithInfo = setmetatable({}, { __mode = 'k' })

-- Blizzard drags it back unless Edit Mode has a spot saved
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

-- nil at first, Pixel.lua asks too early
function BUI.GetDB()
	return BUI.db and BUI.db.profile
end

function BUI.IsModuleEnabled(key)
	return BUI.db.profile.modules[key] ~= false
end

BUI.ModuleControls = {}

function BUI.RegisterModuleControl(key, apply)
	BUI.ModuleControls[key] = apply
end

function BUI.SetModuleEnabled(key, enabled)
	BUI.db.profile.modules[key] = enabled

	local apply = BUI.ModuleControls[key]
	if apply then apply(enabled) end
end

local moduleChangeListeners = {}

function BUI.OnModuleChange(key, callback)
	moduleChangeListeners[key] = callback
end

function BUI.NotifyModuleChange(key)
	local callback = moduleChangeListeners[key]
	if callback then callback() end
end

local BUILib = LibStub('BUILib')
BUI.BUILibClient = BUILib.NewClient({
	getDB = BUI.GetDB,
	font = BUI.C.FONT_PATH,
})
BUI.Modals = BUI.BUILibClient.Modals
BUI.Version = C_AddOns.GetAddOnMetadata(ADDON_NAME, 'Version')

local reloadRefused = false

local function NoteReloadRefused(_, addonName, blockedCall)
	if addonName == ADDON_NAME and blockedCall == 'Reload()' then reloadRefused = true end
end

-- sometimes Blizzard just says no and doesn't tell you
function BUI.Reload()
	reloadRefused = false
	BUI.Events:Register('ADDON_ACTION_BLOCKED', 'Core.Reload', NoteReloadRefused)
	ReloadUI()
	BUI.Events:Unregister('ADDON_ACTION_BLOCKED', 'Core.Reload')
	if reloadRefused then BUI.Print('The game refused the reload from this button. Type /reload instead.') end
end

local Addon = LibStub('AceAddon-3.0'):NewAddon('BluUI')
LibStub('AceHook-3.0'):Embed(BUI)

local SCALE_FLOOR, SCALE_CEILING = 0.35, 1.15

function BUI.ScaleBounds()
	return SCALE_FLOOR, SCALE_CEILING
end

function BUI.ClampedUIScale()
	return math.clamp(BUI.Pixel.PerfectScale(), SCALE_FLOOR, SCALE_CEILING)
end

function BUI.AppliedUIScale()
	local db = BUI.GetDB()
	local saved = db and db.uiScale.scale
	local best = BUI.ClampedUIScale()
	if not saved or BUI.ApproxEqual(saved, best) then return best end
	return math.clamp(saved, SCALE_FLOOR, SCALE_CEILING)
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
	BUI.ExportImport.ApplyDefaultProfile(db.profile)
end

local LOCKED_MOVERS = {
	'combatTimer', 'combatRes', 'combatMessage', 'secondaryStats', 'keystoneReminder', 'privateWarning',
	'durabilityWarning', 'talentReminder', 'auras', 'gcdHistory', 'markers',
}

-- people log out with previews open
local function ClosePreviews(profile)
	for _, settings in pairs(profile) do
		if type(settings) == 'table' and settings.showAnchor then settings.showAnchor = false end
	end
	for _, key in ipairs(LOCKED_MOVERS) do profile[key].locked = true end
	profile.auras.lowHpLocked = true
	profile.auras.markLocked = true
end

function BUI:OnProfileChanged(event)
	-- its undo holds on to tables of the profile you just left
	BUI.EditMode.Close()
	if BUI._suppressProfileCallback then return end
	if event == 'OnProfileReset' then BUI.ExportImport.ApplyDefaultProfile(BUI.db.profile) end

	BUI.MigrateProfile(BUI.db.profile)
	ClosePreviews(BUI.db.profile)
	BUI.Skinning.SeedSkinStates()
	BUI.PageEngine.RebuildAllPages()
	BUI.ExportImport.RefreshAllModules()
end

local function OpenSavedSettings()
	local saved = BluUI_DB or {}
	local characterKey = UnitName('player') .. ' - ' .. GetRealmName()

	-- check now, AceDB adds them the second it opens
	local isNewCharacter = not (saved.profileKeys and saved.profileKeys[characterKey])
	local knownProfiles = CopyTable(saved.profiles or {}, true)

	BUI.db = LibStub('AceDB-3.0'):New('BluUI_DB', BUI.Defaults, true)

	local defaultProfile = BUI.db.global.defaultProfile
	if isNewCharacter and defaultProfile and defaultProfile ~= BUI.db:GetCurrentProfile() then
		BUI.db:SetProfile(defaultProfile)
	end
	if not knownProfiles[BUI.db:GetCurrentProfile()] then
		BUI.ExportImport.ApplyDefaultProfile(BUI.db.profile)
	end
end

function Addon:OnInitialize()
	OpenSavedSettings()

	BUI.db.RegisterCallback(BUI, 'OnNewProfile', 'OnNewProfile')
	for _, event in ipairs({ 'OnProfileChanged', 'OnProfileCopied', 'OnProfileReset' }) do
		BUI.db.RegisterCallback(BUI, event, 'OnProfileChanged')
	end
	-- the old profile gets emptied right after this, the pages still read it
	BUI.db.RegisterCallback(BUI, 'OnProfileShutdown', BUI.PageEngine.MarkPagesStale)

	BUI.RunMigrations()
	BUI.Skinning.SeedSkinStates()

	BUI.Print('Using profile: |cff' .. BUI.C.COLOR_PINK .. BUI.db:GetCurrentProfile() .. '|r')
end

function BUI.ReassertBUILib()
	BUI.BUILibClient.Colors.RefreshAccent()
end

local function StartModules()
	BUI.bootedModules = CopyTable(BUI.db.profile.modules)

	if BUI.IsModuleEnabled('actionBars') then BUI.ActionBars.Initialize() end
	if BUI.IsModuleEnabled('unitFrames') then BUI.UnitFrames:Initialize() end
	if BUI.IsModuleEnabled('groupFrames') then BUI.GroupFrames.Initialize() end
	if BUI.IsModuleEnabled('cdm') then BUI.CDM.Initialize() end
	if BUI.IsModuleEnabled('castBars') then C_Timer.After(0.1, BUI.CastBar.RefreshAll) end
end

local function RebuildPagesOnSpecChange()
	local lastSpecID
	BUI.Events:Register('PLAYER_ENTERING_WORLD', 'Core.SpecPageRebuildSeed', function()
		lastSpecID = lastSpecID or PlayerUtil.GetCurrentSpecID()
		if lastSpecID then BUI.Events:Unregister('PLAYER_ENTERING_WORLD', 'Core.SpecPageRebuildSeed') end
	end)
	BUI.Events:OnTalentBurst('Core.SpecPageRebuild', function()
		local specID = PlayerUtil.GetCurrentSpecID()
		if not specID or specID == lastSpecID then return end
		lastSpecID = specID
		BUI.PageEngine.RebuildAllPages()
	end)
end

local function ScaleOnEnteringWorld()
	local scaleBefore = UIParent:GetScale()
	BUI.ApplyScale()
	if not BUI.ApproxEqual(scaleBefore, UIParent:GetScale()) then
		BUI.ExportImport.RefreshAllModules()
		return
	end

	if BUI.IsModuleEnabled('unitFrames') then BUI.UnitFrames.RefreshAnchoredFrames() end
	BUI.GroupFrames.RefreshPartyAnchor()
	BUI.Skinning.RefreshAll()
end

local function QueueStartupChecks()
	local cdmEnabled = BUI.IsModuleEnabled('cdm')
	if cdmEnabled then BUI.QueueStartupCheck(BUI.CDM.CheckDisabled) end
	BUI.QueueStartupCheck(BUI.CheckPlatynatorPrompt)
	if cdmEnabled then BUI.QueueStartupCheck(BUI.CDM.CheckUtilityPrompt) end
end

function Addon:OnEnable()
	BUI.SpecProfiles.ApplyOnLogin()
	BUI.InitializeMinimapButton()
	ClosePreviews(BUI.db.profile)
	BUI.Pixel.Sync()
	BUI.ApplyScale()
	BUI.BUILibClient.SetFont(BUI.WindowFont())

	StartModules()
	BUI.Events:AfterCombat(BUI.ImportBartenderProfile, 'Core.BartenderProfile')
	BUI.ReassertBUILib()
	RebuildPagesOnSpecChange()

	local pink = '|cff' .. BUI.C.COLOR_PINK
	BUI.Print('Loaded! Type ' .. pink .. '/bui|r, ' .. pink .. '/blu|r, or ' .. pink .. '/bluui|r to open menu!')

	BUI.Events:Once('PLAYER_ENTERING_WORLD', 'Core', function()
		BUI.ReassertBUILib()
		ScaleOnEnteringWorld()
		QueueStartupChecks()
	end)
end
