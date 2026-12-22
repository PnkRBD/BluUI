local _, BUI = ...

local BuffTracking = BUI.BuffTracking
local Display = BuffTracking.Display
local Dispatcher = BUI.Dispatcher
local Events = BUI.Events
local IsSecret = BUI.Tools.IsSecretValue
local ReplaceTimer = BUI.Tools.ReplaceTimer

local SmartMisdirect = {}
BuffTracking.SmartMisdirect = SmartMisdirect

local EVENT_KEY = 'SmartMisdirect'
local MISDIRECTION = 34477
local BUTTON_NAME = 'BUI_SmartMisdirect'
local MACRO_NAME = 'BluUI Misdirect'
local QUESTION_MARK = 134400
local FADE_IN_SECONDS = 0.25
local FADE_OUT_SECONDS = 0.6
local MENUS = { 'MENU_UNIT_PARTY', 'MENU_UNIT_RAID_PLAYER', 'MENU_UNIT_FOCUS', 'MENU_UNIT_TARGET' }

SmartMisdirect.TANK_METHOD_ITEMS = {
	{ value = 'roleOnly', text = 'Assigned Tank Role' },
	{ value = 'roleOrMain', text = 'Role Or Main Tank' },
	{ value = 'mainThenRole', text = 'Main Tank, Then Role' },
	{ value = 'mainOnly', text = 'Main Tank Only' },
}

BINDING_HEADER_BLUUI = 'BluUI'
_G['BINDING_NAME_CLICK ' .. BUTTON_NAME .. ':LeftButton'] = 'Smart Misdirection'

if not BuffTracking.Hunter.PlayerIsHunter then return end

local button, alert
-- who the button points at right now
local targetName
local wasMounted = false
local flashing = false
local flashTimers = {}

local function GetSettings() return BUI.GetDB().smartMisdirect end
local function GetAlertSettings() return BUI.GetDB().misdirectAlert end

local function FindGroupUnit(test, ...)
	local inRaid = IsInRaid()
	local prefix = inRaid and 'raid' or 'party'
	-- party units leave you out, raid units don't
	for index = 1, GetNumGroupMembers() - (inRaid and 0 or 1) do
		local unit = prefix .. index
		if UnitExists(unit) and test(unit, ...) then return unit end
	end
end

local function ReadName(unit)
	local name, realm = UnitName(unit)
	if IsSecret(name) or not name or name == '' then return nil end
	if IsSecret(realm) then realm = nil end
	return name, realm
end

local function CanTake(unit)
	return UnitIsVisible(unit) and not UnitIsUnit(unit, 'player')
end

local function IsRoleTank(unit)
	if not CanTake(unit) then return false end
	local role = UnitGroupRolesAssigned(unit)
	return not IsSecret(role) and role == 'TANK'
end

local function IsMainTank(unit)
	return CanTake(unit) and GetPartyAssignment('MAINTANK', unit, true)
end

local function IsAnyTank(unit)
	return IsMainTank(unit) or IsRoleTank(unit)
end

-- tried in order
local TANK_TESTS = {
	roleOnly = { IsRoleTank },
	roleOrMain = { IsAnyTank },
	mainThenRole = { IsMainTank, IsRoleTank },
	mainOnly = { IsMainTank },
}

local function FindTank(method)
	for _, test in ipairs(TANK_TESTS[method]) do
		local unit = FindGroupUnit(test)
		if unit then return unit end
	end
end

local function HasPinnedName(unit, wantedName, wantedRealm)
	if not CanTake(unit) then return false end
	local name, realm = ReadName(unit)
	if not name or strcmputf8i(name, wantedName) ~= 0 then return false end
	return wantedRealm == '' or (realm ~= nil and strcmputf8i(realm, wantedRealm) == 0)
end

local function FindPinned(settings)
	if settings.overrideName == '' then return nil end
	return FindGroupUnit(HasPinnedName, settings.overrideName, settings.overrideRealm)
end

local function PickTarget()
	local settings = GetSettings()
	if not settings.enabled then return nil end
	local pinned = FindPinned(settings)
	if pinned then return pinned end
	if settings.useFocus and UnitExists('focus') and UnitIsFriend('player', 'focus') and not UnitIsUnit('focus', 'player') then return 'focus' end
	local tank = settings.preferTank and FindTank(settings.tankMethod)
	if tank then return tank end
	if settings.fallbackPet and UnitExists('pet') and not UnitIsDead('pet') then return 'pet' end
end

local function AlertStacks()
	if not targetName then return 0 end
	return (flashing or GetAlertSettings().alertMode ~= 'flash') and 1 or 0
end

local function AlertText(settings)
	if not targetName or settings.customText == '' then return targetName end
	return settings.customText .. ' ' .. targetName
end

local function Flash()
	local settings = GetAlertSettings()
	if not targetName or not settings.enabled or settings.alertMode ~= 'flash' then return end
	local frame = alert.frame
	flashing = true
	alert.Update()
	UIFrameFadeRemoveFrame(frame)
	UIFrameFadeIn(frame, FADE_IN_SECONDS, 0, Display.Opacity())

	ReplaceTimer(flashTimers, 'fade', settings.flashSeconds, function()
		UIFrameFadeOut(frame, FADE_OUT_SECONDS, frame:GetAlpha(), 0)
	end)
	ReplaceTimer(flashTimers, 'done', settings.flashSeconds + FADE_OUT_SECONDS, function()
		UIFrameFadeRemoveFrame(frame)
		flashing = false
		alert.Update()
		frame:SetAlpha(Display.Opacity())
	end)
end

-- not in pvp, not while mounted and not right after getting off
local function ShouldFlash(mountedBefore)
	if IsMounted() or mountedBefore or not GetAlertSettings().flashOnTargetChange then return false end
	local _, instanceType = IsInInstance()
	return instanceType ~= 'pvp' and instanceType ~= 'arena'
end

local function ShowTarget(unit)
	local mountedBefore = wasMounted
	wasMounted = IsMounted()

	local name = unit and ReadName(unit) or nil
	if unit == 'pet' then name = name or 'Pet' end
	if name == targetName then return end
	targetName = name
	alert.MarkDirty()
	alert.Update()
	if ShouldFlash(mountedBefore) then Flash() end
end

local function AimButton()
	if InCombatLockdown() then return Events:AfterCombat(AimButton, 'SmartMisdirect.Apply') end

	local unit = PickTarget()
	local action = unit and 'spell' or nil
	button:SetAttribute('spell', C_Spell.GetOverrideSpell(MISDIRECTION))
	button:SetAttribute('type', action)
	button:SetAttribute('typerelease', action)
	button:SetAttribute('unit', unit)
	ShowTarget(unit)
end

local QueueAim = Dispatcher.New(AimButton)
local AimSoon = Dispatcher.NewDelayed(AimButton, 2)
local AimLate = Dispatcher.NewDelayed(AimButton, 5)

-- not everything is ready right after a loading screen
local function OnWorld()
	QueueAim()
	AimSoon()
	AimLate()
end

local function MacroText()
	local spellID = C_Spell.GetOverrideSpell(MISDIRECTION)
	local name = C_Spell.GetSpellName(spellID) or 'Misdirection'
	return '#showtooltip ' .. name .. '\n/click ' .. BUTTON_NAME .. ' LeftButton', C_Spell.GetSpellTexture(spellID) or QUESTION_MARK
end

local function SyncMacro()
	local index = GetMacroIndexByName(MACRO_NAME)
	if index == 0 then return end
	if InCombatLockdown() then return Events:AfterCombat(SyncMacro, 'SmartMisdirect.SyncMacro') end
	local body, icon = MacroText()
	local _, _, current = GetMacroInfo(index)
	if current ~= body then EditMacro(index, MACRO_NAME, icon, body) end
end

local QueueMacro = Dispatcher.New(SyncMacro)

function SmartMisdirect.CreateMacro()
	if InCombatLockdown() then return BUI.Print('Leave combat before creating the macro.') end
	local body, icon = MacroText()
	local index = GetMacroIndexByName(MACRO_NAME)
	if index > 0 then
		EditMacro(index, MACRO_NAME, icon, body)
	elseif GetNumMacros() >= Constants.MacroConsts.MAX_ACCOUNT_MACROS then
		return BUI.Print('No free account macro slots. Delete one and try again.')
	else
		index = CreateMacro(MACRO_NAME, icon, body, false)
	end
	if not index then return BUI.Print('Could not create the Misdirection macro.') end
	BUI.Print('Macro "' .. MACRO_NAME .. '" is on your cursor, drop it on an action bar.')
	PickupMacro(index)
end

local function Pin(name, realm)
	local settings = GetSettings()
	settings.overrideName, settings.overrideRealm = name, realm
	QueueAim()
end

local function Unpin() Pin('', '') end

local function AddMenuEntry(_, menu, context)
	local settings, unit = GetSettings(), context.unit
	if not settings.enabled or not unit then return end
	if not UnitExists(unit) or not UnitIsPlayer(unit) or UnitIsUnit(unit, 'player') then return end
	local member = FindGroupUnit(UnitIsUnit, unit)
	local name, realm
	if member then name, realm = ReadName(member) end
	if not name then return end

	menu:CreateDivider()
	menu:CreateTitle('Misdirection')
	local pinned = FindPinned(settings)
	if pinned and UnitIsUnit(pinned, member) then
		menu:CreateButton('Remove ' .. name .. ' as override', Unpin)
		return
	end
	menu:CreateButton('Set ' .. name .. ' as override', function() Pin(name, realm or '') end)
	if settings.overrideName ~= '' then menu:CreateButton('Remove override (' .. settings.overrideName .. ')', Unpin) end
end

local function OnCast(_, _, _, spellID)
	if spellID == MISDIRECTION or spellID == C_Spell.GetOverrideSpell(MISDIRECTION) then Flash() end
end

local function OnSpells()
	QueueMacro()
	QueueAim()
end

local function WatchEvents()
	QueueAim()
	if not GetSettings().enabled then return Events:UnregisterAll(EVENT_KEY) end

	Events:Register('GROUP_ROSTER_UPDATE', EVENT_KEY, QueueAim)
	Events:Register('PLAYER_ROLES_ASSIGNED', EVENT_KEY, QueueAim)
	Events:Register('PLAYER_FOCUS_CHANGED', EVENT_KEY, QueueAim)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, OnWorld)
	Events:Register('SPELLS_CHANGED', EVENT_KEY, OnSpells)
	Events:RegisterUnit('UNIT_PET', 'player', EVENT_KEY, QueueAim)
	if GetAlertSettings().flashOnCast then
		Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', 'player', EVENT_KEY, OnCast)
	else
		Events:Unregister('UNIT_SPELLCAST_SUCCEEDED', EVENT_KEY)
	end
end

function SmartMisdirect.Refresh()
	-- the settings page still works with the module off, there's just no button
	if button then WatchEvents() end
end

Events:OnLogin(EVENT_KEY, function()
	button = CreateFrame('Button', BUTTON_NAME, UIParent, 'SecureActionButtonTemplate')
	button:SetAttribute('pressAndHoldAction', '1')
	button:RegisterForClicks('LeftButtonDown', 'LeftButtonUp')
	button:SetSize(1, 1)
	button:SetPoint('TOPLEFT', -500, 500)
	button:SetAlpha(0)
	button:EnableMouse(false)

	for _, menu in ipairs(MENUS) do Menu.ModifyMenu(menu, AddMenuEntry) end

	alert = Display.CreateTracker({
		settingsKey = 'misdirectAlert',
		frameName = 'BUI_MisdirectAlert',
		getStacks = AlertStacks,
		getText = AlertText,
		onRecheck = WatchEvents,
		selfDriven = true,
	})
	alert.Refresh()
end, 'buffTracking')
