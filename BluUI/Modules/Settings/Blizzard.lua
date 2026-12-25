local _, BUI = ...

local Settings = BUI.Settings

local SKIP_KEYS = { ESCAPE = true, SPACE = true, ENTER = true }
-- Nebulous Voidcore, a new season may bring a new one
local BONUS_ROLL = 3418
local ROLLS = { height = 20, x = -36, y = 24, gap = 6, level = 300 }

local roleCheckHooked = false
local bonusRolls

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

local function ReadBonusRolls()
	local currency = C_CurrencyInfo.GetCurrencyInfo(BONUS_ROLL)
	local earned, cap = BUI.Currency.Progress(BONUS_ROLL, currency)
	local progress = cap and (' (%d/%d)'):format(earned, cap) or ''
	bonusRolls.icon:SetTexture(currency.iconFileID)
	bonusRolls.text:SetText('Bonus rolls: ' .. currency.quantity .. progress)
	bonusRolls:SetWidth(ROLLS.height + ROLLS.gap + bonusRolls.text:GetStringWidth())
end

local function BuildBonusRolls()
	local Skin = BUI.Skinning
	bonusRolls = CreateFrame('Frame', nil, WeeklyRewardsFrame)
	bonusRolls:SetHeight(ROLLS.height)
	bonusRolls:SetPoint('BOTTOMRIGHT', ROLLS.x, ROLLS.y)
	bonusRolls:SetFrameLevel(WeeklyRewardsFrame:GetFrameLevel() + ROLLS.level)
	bonusRolls:EnableMouse(true)
	bonusRolls:Hide()

	bonusRolls.icon = bonusRolls:CreateTexture(nil, 'ARTWORK')
	bonusRolls.icon:SetSize(ROLLS.height, ROLLS.height)
	bonusRolls.icon:SetPoint('LEFT')
	Skin.SquareIcon(bonusRolls, bonusRolls.icon)
	bonusRolls.text = bonusRolls:CreateFontString(nil, 'OVERLAY')
	bonusRolls.text:SetPoint('LEFT', bonusRolls.icon, 'RIGHT', ROLLS.gap, 0)
	Skin.TipFont(bonusRolls.text, 'body', 1.2)

	bonusRolls:SetScript('OnShow', function()
		BUI.Events:Register('CURRENCY_DISPLAY_UPDATE', 'Settings.BonusRolls', ReadBonusRolls)
		ReadBonusRolls()
	end)
	bonusRolls:SetScript('OnHide', function() BUI.Events:UnregisterAll('Settings.BonusRolls') end)
	bonusRolls:SetScript('OnEnter', function()
		GameTooltip:SetOwner(bonusRolls, 'ANCHOR_TOP')
		GameTooltip:SetCurrencyByID(BONUS_ROLL)
		GameTooltip:Show()
	end)
	bonusRolls:SetScript('OnLeave', GameTooltip_Hide)
end

-- the vault isn't there until you open it
function Settings.VaultBonusRolls(enabled)
	if not enabled and not bonusRolls then return end
	EventUtil.ContinueOnAddOnLoaded('Blizzard_WeeklyRewards', function()
		if not bonusRolls then BuildBonusRolls() end
		bonusRolls:SetShown(BUI.GetDB().interface.vaultBonusRolls)
	end)
end

EventUtil.ContinueOnAddOnLoaded('Blizzard_AuctionHouseUI', function()
	AuctionHouseFrame:HookScript('OnShow', FilterCurrentExpansion)
end)
