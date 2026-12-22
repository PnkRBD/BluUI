local _, BUI = ...

local ActionBars = BUI.ActionBars

local BLIZZARD_BARS = {
	{ 'MainActionBar', 'ActionButton' },
	{ 'MultiBarBottomLeft', 'MultiBarBottomLeftButton' },
	{ 'MultiBarBottomRight', 'MultiBarBottomRightButton' },
	{ 'MultiBarRight', 'MultiBarRightButton' },
	{ 'MultiBarLeft', 'MultiBarLeftButton' },
	{ 'MultiBar5', 'MultiBar5Button' },
	{ 'MultiBar6', 'MultiBar6Button' },
	{ 'MultiBar7', 'MultiBar7Button' },
}
local CONTROLLER_BAR_EVENTS = {
	'PLAYER_ENTERING_WORLD', 'UPDATE_BONUS_ACTIONBAR', 'UPDATE_VEHICLE_ACTIONBAR', 'UPDATE_OVERRIDE_ACTIONBAR',
	'ACTIONBAR_PAGE_CHANGED', 'PET_BATTLE_CLOSE', 'PET_BATTLE_OPENING_START', 'UNIT_DISPLAYPOWER',
}
local CONTROLLER_STANCE_EVENTS = { 'UPDATE_SHAPESHIFT_FORM', 'UPDATE_SHAPESHIFT_FORMS', 'UPDATE_SHAPESHIFT_USABLE' }

local hider = CreateFrame('Frame', 'BUI_ActionBarHider', UIParent)
hider:Hide()

local suppressed = {}

-- Edit Mode swaps Hide for its own on some of these, HideBase is the real one
local function HideFrame(frame)
	if frame.HideBase then frame:HideBase() else frame:Hide() end
end

local function Rehide(frame)
	ActionBars.RunSecure('Rehide.' .. frame:GetName(), function() HideFrame(frame) end)
end

local function SnapParent(frame, parent)
	if parent == hider then return end

	ActionBars.RunSecure('Reparent.' .. frame:GetName(), function() frame:SetParent(hider) end)
end

local function Suppress(frame)
	if suppressed[frame] then return end
	suppressed[frame] = true

	frame:UnregisterAllEvents()
	frame:SetParent(hider)
	frame:HookScript('OnShow', Rehide)
	hooksecurefunc(frame, 'SetParent', SnapParent)
	HideFrame(frame)
end

local function SuppressButtons(prefix)
	for index = 1, ActionBars.BUTTONS_PER_PAGE do
		local button = _G[prefix .. index]
		button:UnregisterAllEvents()
		button:SetAttribute('statehidden', true)
	end
end

local function AllBarsSuppressed()
	for _, names in ipairs(BLIZZARD_BARS) do
		if not suppressed[_G[names[1]]] then return false end
	end
	return true
end

local function DropControllerEvents(events)
	for _, event in ipairs(events) do ActionBarController:UnregisterEvent(event) end
end

-- the controller still has to run any Blizzard bar that's left
local function DetachController()
	if AllBarsSuppressed() then DropControllerEvents(CONTROLLER_BAR_EVENTS) end
	if not suppressed[StanceBar] then return end

	DropControllerEvents(CONTROLLER_STANCE_EVENTS)
	if suppressed[PossessActionBar] then ActionBarController:UnregisterEvent('UPDATE_POSSESS_BAR') end
end

-- both of these only get called out of combat, RunSecure sees to that
function ActionBars.HideBlizzardFrame(frame)
	Suppress(frame)
	DetachController()
end

function ActionBars.HideBlizzardBars()
	for barIndex, names in ipairs(BLIZZARD_BARS) do
		local barName, buttonPrefix = names[1], names[2]
		if ActionBars.GetBarSettings(barIndex).enabled then
			Suppress(_G[barName])
			SuppressButtons(buttonPrefix)
		end
	end
	if ActionBars.GetBarSettings(1).enabled then
		Suppress(PossessActionBar)
		Suppress(OverrideActionBar)
	end
	DetachController()
end
