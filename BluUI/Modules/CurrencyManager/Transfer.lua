local _, BUI = ...

local Skin = BUI.Skinning
local Scale = BUI.Pixel.Scale

local Currency = {}
local Transfer = {}
BUI.CurrencyManager = Currency
Currency.Transfer = Transfer

-- only a real click on Blizzard's own list may move currency, so theirs sits
-- off screen, tall enough to have every row, and our clicks get passed on to it
local PARKED = { x = -20000, width = 300, height = 8000 }
local PICK_MACRO = '/click BUI_WarbandPick\n/click BUI_WarbandTransfer'
local OPEN_MACRO = '/click CharacterFrameTab3\n' .. PICK_MACRO
local RELOAD_MACRO = '/click CharacterFrameTab1\n' .. OPEN_MACRO
local WARBAND_LIST = Enum.CurrencyFilterType.DiscoveredAndAllAccountTransferable

local parked = false
local filterSet = false
-- our own SetPoint calls come back through the hook
local placing = false
local pickButton, transferButton
local wantedCurrency

local skin = Skin.Define('currencyManager', {
	name = 'Currency Manager',
	description = 'Currency list beside the Character frame.',
	icon = 'Interface\\Icons\\INV_Misc_Coin_01',
	newLook = true,
})

-- Blizzard's character frame is still open under our sheet, just invisible
local function UsesSheet()
	return CharacterFrame._buiSuppressActive and Skin.GetCharacterFrame() and Skin.IsSkinEnabled('characterFrame')
end

local function ClickTab(name)
	return 'click', CharacterFrame:GetTab(CHARACTER_FRAME_TAB[name])
end

function Transfer.ListWarband()
	if InCombatLockdown() then return end
	local isSet = C_CurrencyInfo.GetCurrencyFilter() == WARBAND_LIST
	if isSet and filterSet then return end
	-- already set at login still leaves out what only your alts have, flip it once
	if isSet then C_CurrencyInfo.SetCurrencyFilter(Enum.CurrencyFilterType.DiscoveredOnly) end
	C_CurrencyInfo.SetCurrencyFilter(WARBAND_LIST)
	filterSet = true
end

local function Holders(currencyID)
	return C_CurrencyInfo.IsAccountCharacterCurrencyDataReady() and C_CurrencyInfo.FetchCurrencyDataFromAccountCharacters(currencyID) or {}
end

function Transfer.HeldElsewhere(currencyID)
	for _, holder in ipairs(Holders(currencyID)) do
		if holder.quantity > 0 then return true end
	end
	return false
end

function Transfer.AddHolders(currencyID)
	local holders = Holders(currencyID)
	table.sort(holders, function(first, second) return first.quantity > second.quantity end)
	if holders[1] and holders[1].quantity > 0 then
		GameTooltip_AddBlankLineToTooltip(GameTooltip)
		GameTooltip_AddNormalLine(GameTooltip, 'Your other characters')
	end
	for _, holder in ipairs(holders) do
		if holder.quantity > 0 then
			GameTooltip:AddDoubleLine(holder.characterName, BreakUpLargeNumbers(holder.quantity), 1, 1, 1, 1, 1, 1)
		end
	end
	if not UsesSheet() then return end
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	GameTooltip_AddInstructionLine(GameTooltip, 'Click to transfer')
end

local function ClickHelper(name, target)
	local button = CreateFrame('Button', name, UIParent, 'SecureActionButtonTemplate')
	button:RegisterForClicks('AnyUp', 'AnyDown')
	button:SetAttribute('type', 'click')
	button:SetAttribute('useOnKeyDown', false)
	button:SetAttribute('clickbutton', target)
	button:Hide()
	return button
end

local function SkinPopup(popup)
	local transfer = popup.CurrencyTransferToggleButton
	skin.FadeRegions(popup.Border)
	skin.Shell(popup)
	skin.Title(popup.Title)
	skin.CheckBox(popup.InactiveCheckbox)
	skin.CheckBox(popup.BackpackCheckbox)
	skin.Button(transfer)
	for _, child in ipairs({ popup:GetChildren() }) do
		if child:GetObjectType() == 'Button' and child ~= transfer then skin.Close(child) end
	end
end

-- hiding the character frame turned the mouse off on everything in it
local function RestoreMouse(popup)
	for child, hadMouse in pairs(CharacterFrame._buiSavedChildMouse or {}) do
		if child == popup or child:GetParent() == popup then child:EnableMouse(hadMouse) end
	end
end

-- resizing their list while it shows taints it
local function Park()
	if parked or InCombatLockdown() or TokenFrame:IsVisible() then return end
	local list, popup = TokenFrame.ScrollBox, TokenFramePopup
	list:ClearAllPoints()
	list:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', PARKED.x, 0)
	list:SetSize(PARKED.width, PARKED.height)
	popup:SetIgnoreParentAlpha(true)
	popup:SetFrameStrata('DIALOG')
	popup:SetClampedToScreen(true)
	RestoreMouse(popup)
	if not pickButton then
		SkinPopup(popup)
		pickButton = ClickHelper('BUI_WarbandPick')
		transferButton = ClickHelper('BUI_WarbandTransfer')
	end
	parked = true
end

-- same spots Blizzard's xml gives them
local function Unpark()
	if not parked or TokenFrame:IsVisible() then return end
	local list, popup, inset = TokenFrame.ScrollBox, TokenFramePopup, CharacterFrame.Inset
	list:ClearAllPoints()
	list:SetPoint('TOPLEFT', inset, 'TOPLEFT', 4, -4)
	list:SetPoint('BOTTOMRIGHT', inset, 'BOTTOMRIGHT', -22, 2)
	popup:SetIgnoreParentAlpha(false)
	popup:SetFrameStrata(TokenFrame:GetFrameStrata())
	popup:ClearAllPoints()
	popup:SetPoint('TOPLEFT', TokenFrame, 'TOPRIGHT', 3, -28)
	parked = false
end

local function BlizzardRow(currencyID)
	for _, row in ipairs({ TokenFrame.ScrollBox.ScrollTarget:GetChildren() }) do
		local entry = row:IsShown() and row.elementData
		if entry and not entry.isHeader and entry.currencyID == currencyID then
			local current = C_CurrencyInfo.GetCurrencyListInfo(entry.currencyIndex)
			return current and current.currencyID == currencyID and row
		end
	end
end

-- no row means neither helper clicks, or an old popup would move the wrong currency
local function AimHelpers(row)
	pickButton:SetAttribute('clickbutton', row)
	transferButton:SetAttribute('clickbutton', row and TokenFramePopup.CurrencyTransferToggleButton)
end

-- runs in the middle of the macro, right after their tab opened
local function AimAtWanted()
	if parked and wantedCurrency and not InCombatLockdown() then AimHelpers(BlizzardRow(wantedCurrency)) end
end

function Transfer.RowAction(row)
	if not row.info.isAccountTransferable or not UsesSheet() then return end
	wantedCurrency = row.info.currencyID
	if not TokenFrame:IsVisible() then
		Park()
		if IsModifierKeyDown() or not parked then return ClickTab('Currency') end
		return 'macro', OPEN_MACRO
	end
	if IsModifierKeyDown() then return 'macro', '' end
	local target = parked and BlizzardRow(wantedCurrency)
	-- their list is out of date, leaving the tab and coming back redraws it
	if not target then return 'macro', RELOAD_MACRO end
	AimHelpers(target)
	return 'macro', PICK_MACRO
end

-- the popup only stays when it has to say why you can't transfer
function Transfer.AfterClick(row)
	if not UsesSheet() then return end
	if InCombatLockdown() then
		UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, 0.1, 0.1, 1)
		return
	end
	local popup = TokenFramePopup
	if CurrencyTransferMenu:IsShown() or not popup:IsShown() then return end
	if popup.CurrencyTransferToggleButton:IsEnabled() then
		popup:Hide()
		return
	end
	popup:ClearAllPoints()
	popup:SetPoint('TOPLEFT', row, 'TOPRIGHT', Scale(16), 0)
end

function Transfer.HidePopup()
	if parked and TokenFramePopup:IsShown() then TokenFramePopup:Hide() end
end

-- Blizzard puts the transfer window left of the character frame and shoves that
-- one over, so our sheet steps back by as much
local function SeatSheet()
	local sheet = Skin.GetCharacterFrame()
	if not sheet then return end
	local _, relativeTo = sheet:GetPoint(1)
	if relativeTo ~= CharacterFrame then return end
	local shift = 0
	if UsesSheet() and CurrencyTransferMenu:IsShown() then
		-- yes the typo is theirs
		local room = CurrencyTransferMenu:GetWidth() * CurrencyTransferMenu:GetScale() + GetUIPanelLayoutAttribute('PANEl_SPACING_X')
		shift = room * UIParent:GetEffectiveScale() / sheet:GetEffectiveScale()
	end
	sheet:ClearAllPoints()
	sheet:SetPoint('TOPLEFT', CharacterFrame, 'TOPLEFT', -shift, 0)
end

local function PlaceTransfer()
	if placing or not CurrencyTransferMenu:IsShown() then return end
	local panel = Currency.panel
	local anchor = panel and panel:IsShown() and panel or Skin.GetCharacterFrame() or CharacterFrame
	placing = true
	CurrencyTransferMenu:ClearAllPoints()
	CurrencyTransferMenu:SetPoint('TOPLEFT', anchor, 'TOPRIGHT', Scale(2), 0)
	CurrencyTransferMenu:SetFrameStrata('DIALOG')
	CurrencyTransferMenu:SetClampedToScreen(true)
	placing = false
end

local function OnTransferMoved()
	if UsesSheet() then PlaceTransfer() end
	SeatSheet()
end

local function OnTransferShown()
	SeatSheet()
	if not UsesSheet() then return end
	if TokenFramePopup:IsShown() then TokenFramePopup:Hide() end
	PlaceTransfer()
	C_Timer.After(0, PlaceTransfer)
end

local function FollowTab()
	if not UsesSheet() or not skin.Enabled() then return end
	local panel = Currency.slide
	local shown = TokenFrame:IsVisible()
	if shown == panel.IsOpen() then return end
	if shown then panel.Open() else panel.Close() end
end

local function FollowTabSoon()
	C_Timer.After(0, FollowTab)
end

-- the sheet's Currency button
function Currency.SheetAction()
	if not skin.Enabled() or not UsesSheet() then return end
	if Currency.slide.IsOpen() then return Currency.LeaveAction() end
	if TokenFrame:IsVisible() then return end
	Transfer.ListWarband()
	Park()
	return ClickTab('Currency')
end

-- back to the first tab, or C needs two presses to close the sheet
function Currency.LeaveAction()
	if UsesSheet() and TokenFrame:IsVisible() then return ClickTab('Character') end
end

TokenFrame:HookScript('OnShow', function()
	AimAtWanted()
	FollowTabSoon()
end)
TokenFrame:HookScript('OnHide', function()
	if UsesSheet() then Park() else Unpark() end
	FollowTabSoon()
end)
CurrencyTransferMenu:HookScript('OnShow', OnTransferShown)
CurrencyTransferMenu:HookScript('OnHide', SeatSheet)
hooksecurefunc(CurrencyTransferMenu, 'SetPoint', OnTransferMoved)
Skin.OnToggle('characterFrame', function(enabled)
	if not enabled then Unpark() end
end)
skin.OnDisable(function() Currency.slide.Close(true) end)
