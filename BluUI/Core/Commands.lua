local _, BUI = ...
local CM = {}

local print = print
local ipairs = ipairs
local format = format
local strlower = strlower
local strmatch = strmatch
local UIParent = UIParent
local InCombatLockdown = InCombatLockdown
local GetPhysicalScreenSize = GetPhysicalScreenSize
local C_Timer_After = C_Timer.After

local help = {
	{ '/bui', 'open/close the settings window' },
	{ '/bui center', 'recenter the settings window' },
	{ '/bui ?', 'this help' },
	{ '/bui install', 'run the setup wizard' },
	{ '/bui keybind', 'toggle action bar keybind mode (hover a button, press a key)' },
	{ '/bui ml', 'open/close Mythic+ loot' },
	{ '/bui scale reset', 'put the interface scale back to pixel perfect for your screen' },
	{ '/cdm', "toggle Blizzard's Cooldown Viewer settings" },
	{ '/rl', 'reload the UI' },
	{ '/edit', "open Blizzard's Edit Mode" },
	{ '/buitest', 'toggle unit frame test mode' },
}

function CM:Help()
	BUI.Print('Commands:')

	for _, line in ipairs(help) do
		print(format('  |cff%s%s|r  %s', BUI.C.COLOR_BRAND, line[1], line[2]))
	end
end

function CM:Center()
	BUI.PageEngine.Show()

	local frame = BUI.PageEngine.frame
	if not frame then return end

	frame:ClearAllPoints()
	frame:SetPoint('CENTER', UIParent)
	BUI.Print('Window centered.')
end

function CM:Scale(arg)
	if arg ~= 'reset' then return BUI.Print('/bui scale reset puts the interface scale back to pixel perfect.') end

	BUI.Scale.Reset()
	BUI.Print(format('Scale reset to pixel perfect for %d x %d.', GetPhysicalScreenSize()))
end

local commands = {
	['?'] = CM.Help,
	help = CM.Help,
	center = CM.Center,
	scale = CM.Scale,
	install = function() BUI.Installer.Open() end,
	keybind = function() BUI.ActionBars.ToggleKeybindMode() end,
	kb = function() BUI.ActionBars.ToggleKeybindMode() end,
	party = function() BUI.Auras.KeystoneReminder.ToggleTest() end,
	ml = function() BUI.MythicLoot.Toggle() end,
}

function CM:Slash(msg)
	local cmd, arg = strmatch(msg, '^%s*(%S*)%s*(.-)%s*$')
	local func = commands[strlower(cmd)]

	if func then
		func(CM, strlower(arg))
	else
		BUI.PageEngine.Toggle()
	end
end

local function toggleViewer()
	CooldownViewerSettings:SetShown(not CooldownViewerSettings:IsShown())
end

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

SlashCmdList.BUI = function(msg) CM:Slash(msg) end
SlashCmdList.BUICDM = function() C_Timer_After(0, toggleViewer) end
SlashCmdList.BUIRL = BUI.Reload
SlashCmdList.BUIEDIT = BUI.ToggleEditMode
SlashCmdList.BUITEST = function() BUI.UnitFrames.TestMode.Toggle() end
