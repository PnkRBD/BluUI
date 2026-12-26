local _, BUI = ...

local HELP = {
	{ '/bui', 'open/close the settings window' },
	{ '/bui center', 'recenter the settings window' },
	{ '/bui photo', 'hide everything but the settings window, close it to get the rest back' },
	{ '/bui ?', 'this help' },
	{ '/bui install', 'run the setup wizard' },
	{ '/bui keybind', 'toggle action bar keybind mode (hover a button, press a key)' },
	{ '/bui ml', 'open/close Mythic+ loot' },
	{ '/bui key', 'show how your last Mythic+ key went' },
	{ '/bui scale reset', 'put the interface scale back to pixel perfect for your screen' },
	{ '/cdm', "toggle Blizzard's Cooldown Viewer settings" },
	{ '/rl', 'reload the UI' },
	{ '/edit', "open Blizzard's Edit Mode" },
	{ '/buitest', 'toggle unit frame test mode' },
}

local function PrintHelp()
	BUI.Print('Commands:')
	for _, line in ipairs(HELP) do
		print(('  |cff%s%s|r  %s'):format(BUI.C.COLOR_BRAND, line[1], line[2]))
	end
end

local function CenterWindow()
	BUI.PageEngine.Show()

	local frame = BUI.PageEngine.frame
	if not frame then return end

	frame:ClearAllPoints()
	frame:SetPoint('CENTER', UIParent)
	BUI.Print('Window centered.')
end

local photoStage
local isPhoto = false

local function EndPhoto()
	if isPhoto then SetUIVisibility(true) end
end

-- alt-z and escape bring the interface back too, so this waits for it to show
local function LeaveStage()
	if not isPhoto then return end

	isPhoto = false
	BUI.BUILibClient.SetScreen(UIParent)
end

-- the world keeps its frames on screen when the interface hides
local function BuildPhotoStage()
	photoStage = CreateFrame('Frame', nil, WorldFrame)
	photoStage:SetAllPoints(UIParent)
	CreateFrame('Frame', nil, UIParent):SetScript('OnShow', LeaveStage)
	BUI.PageEngine.frame:HookScript('OnHide', EndPhoto)
	BUI.Events:Register('PLAYER_REGEN_DISABLED', 'Commands.Photo', EndPhoto)
end

local function TogglePhoto()
	if isPhoto then return EndPhoto() end
	if InCombatLockdown() then
		BUI.Print('Photo mode works out of combat.')
		return
	end
	if not BUI.PageEngine.EnsureLoaded() then return end

	BUI.PageEngine.Show()
	if not photoStage then BuildPhotoStage() end
	photoStage:SetScale(UIParent:GetEffectiveScale() / WorldFrame:GetEffectiveScale())
	BUI.BUILibClient.SetScreen(photoStage)
	isPhoto = true
	SetUIVisibility(false)
end

local function ResetScale(word)
	if word ~= 'reset' then
		BUI.Print('/bui scale reset puts the interface scale back to pixel perfect.')
		return
	end

	BUI.Scale.Reset()
	BUI.Print(('Scale reset to pixel perfect for %d x %d.'):format(GetPhysicalScreenSize()))
end

local commands = {
	['?'] = PrintHelp,
	help = PrintHelp,
	center = CenterWindow,
	photo = TogglePhoto,
	scale = ResetScale,
	install = function() BUI.Installer.Open() end,
	keybind = function() BUI.ActionBars.ToggleKeybindMode() end,
	party = function() BUI.Auras.KeystoneReminder.ToggleTest() end,
	ml = function() BUI.MythicLoot.Toggle() end,
	key = function() BUI.KeySummary.Toggle() end,
}
commands.kb = commands.keybind

-- typo? just open the window
local function RunCommand(typed)
	local name, rest = typed:match('^%s*(%S*)%s*(.-)%s*$')
	local command = commands[name:lower()]
	if command then
		command(rest:lower())
	else
		BUI.PageEngine.Toggle()
	end
end

function BUI.ToggleCooldownSettings()
	CooldownViewerSettings:SetShown(not CooldownViewerSettings:IsShown())
end

-- no Edit Mode in combat, try again after
function BUI.ToggleEditMode()
	if InCombatLockdown() then
		BUI.Print('Edit Mode opens when combat ends.')
		BUI.Events:AfterCombat(BUI.ToggleEditMode, 'Core.ToggleEditMode')
		return
	end

	EditModeManagerFrame:SetShown(not EditModeManagerFrame:IsShown())
end

SLASH_BUI1 = '/bui'
SLASH_BUI2 = '/blu'
SLASH_BUI3 = '/bluui'
SLASH_BUICDM1 = '/cdm'
SLASH_BUIRL1 = '/rl'
SLASH_BUIEDIT1 = '/edit'
SLASH_BUITEST1 = '/buitest'

SlashCmdList.BUI = RunCommand
SlashCmdList.BUICDM = function() C_Timer.After(0, BUI.ToggleCooldownSettings) end
SlashCmdList.BUIRL = BUI.Reload
SlashCmdList.BUIEDIT = BUI.ToggleEditMode
SlashCmdList.BUITEST = function() BUI.UnitFrames.TestMode.Toggle() end
