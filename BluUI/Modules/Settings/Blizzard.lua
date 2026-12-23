local _, BUI = ...

local Settings = BUI.Settings

local SKIP_KEYS = { ESCAPE = true, SPACE = true, ENTER = true }

local roleCheckHooked = false

local function HookWhile(enabled, frame, script, handler)
	local hooked = BUI:IsHooked(frame, script)
	if enabled and not hooked then
		BUI:SecureHookScript(frame, script, handler)
	elseif hooked and not enabled then
		BUI:Unhook(frame, script)
	end
end

local function HideToggle(frame)
	return function(enabled)
		if enabled then frame:Hide() end
		HookWhile(enabled, frame, 'OnShow', function(self) self:Hide() end)
	end
end

Settings.HideTalkingHead = HideToggle(TalkingHeadFrame)
Settings.HideRestedSleep = HideToggle(PlayerFrame.PlayerFrameContent.PlayerFrameContentContextual.PlayerRestLoop)
Settings.HideZoneText = HideToggle(ZoneTextFrame)

function Settings.HideErrorMessages(enabled)
	if enabled then
		UIErrorsFrame:UnregisterEvent('UI_ERROR_MESSAGE')
	else
		UIErrorsFrame:RegisterEvent('UI_ERROR_MESSAGE')
	end
end

local function SkipToggle(enabled, frame, button)
	HookWhile(enabled, frame, 'OnKeyUp', function(_, key)
		if SKIP_KEYS[key] then button:Click() end
	end)
	-- a frame later, it hasn't started playing yet
	HookWhile(enabled, frame, 'OnShow', function()
		C_Timer.After(0, function()
			if frame:IsShown() then button:Click() end
		end)
	end)
end

function Settings.SkipMovies(enabled)
	SkipToggle(enabled, CinematicFrame, CinematicFrameCloseDialogConfirmButton)
	SkipToggle(enabled, MovieFrame, MovieFrame.CloseDialog.Buttons.ConfirmButton)
end

function Settings.AutoConfirmRole(enabled)
	if not enabled or roleCheckHooked then return end
	roleCheckHooked = true
	LFDRoleCheckPopupAcceptButton:HookScript('OnShow', function(self)
		if BUI.GetDB().social.autoConfirmRole then self:Click() end
	end)
end

function Settings.CastOnKeyDown(enabled)
	BUI.Events:AfterCombat(function() C_CVar.SetCVar('ActionButtonUseKeyDown', enabled and '1' or '0') end, 'Settings.CastOnKeyDown')
end

function Settings.SpellQueueWindow(milliseconds)
	C_CVar.SetCVar('SpellQueueWindow', milliseconds)
end

-- off and on again so the new value shows up
function Settings.SetCombatText(cvar, value)
	C_CVar.SetCVar(cvar, value)
	if C_CVar.GetCVarBool('enableFloatingCombatText') then
		C_CVar.SetCVar('enableFloatingCombatText', 0)
		C_CVar.SetCVar('enableFloatingCombatText', 1)
	end
	if CombatText_UpdateDisplayedMessages then CombatText_UpdateDisplayedMessages() end
end

local function FilterCurrentExpansion()
	if not BUI.GetDB().automation.ahCurrentExpansionOnly then return end
	g_auctionHouseFilters.filters[Enum.AuctionHouseFilter.CurrentExpansionOnly] = true
	AuctionHouseFrame.SearchBar:UpdateClearFiltersButton()
end

function Settings.CurrentExpansionOnly()
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then FilterCurrentExpansion() end
end

EventUtil.ContinueOnAddOnLoaded('Blizzard_AuctionHouseUI', function()
	AuctionHouseFrame:HookScript('OnShow', FilterCurrentExpansion)
end)
