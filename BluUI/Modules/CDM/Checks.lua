local _, BUI = ...

local CDM = BUI.CDM
local Modals = BUI.BUILibClient.Modals
local IsSecret, SafeNum = BUI.Tools.IsSecretValue, BUI.Tools.SafeNum

local VIEWER_CVAR = 'cooldownViewerEnabled'
local DATA_CHANGED = 'CooldownViewerSettings.OnDataChanged'
local callbackOwner = {}

local isDataLoaded = false
local waitingDone

local function AnyViewerEnabled()
	for _, key in ipairs(CDM.VIEWER_KEYS) do
		if CDM.IsViewerEnabled(key) then return true end
	end
	return false
end

function CDM.CheckDisabled(done)
	if not AnyViewerEnabled() or C_CVar.GetCVarBool(VIEWER_CVAR) then return done() end

	-- look again once the login has settled
	C_Timer.After(5, function()
		if C_CVar.GetCVarBool(VIEWER_CVAR) then return done() end
		Modals.Confirm({
			title = 'Cooldown Manager Disabled',
			message = "Blizzard's Cooldown Manager is turned off.\nBluUI's CDM requires it. Enable and reload?",
			confirmText = 'Enable & Reload',
			cancelText = 'Close',
			onConfirm = function()
				SetCVar(VIEWER_CVAR, '1')
				BUI.Reload()
			end,
			onCancel = done,
		})
	end)
end

local function AddSpells(spells, cooldownInfo)
	if not cooldownInfo then return spells end
	local spellID, overrideID = CDM.CooldownSpellIDs(cooldownInfo)
	if spellID then spells[spellID] = true end
	if overrideID then spells[overrideID] = true end

	local linked = cooldownInfo.linkedSpellIDs
	if not linked or IsSecret(linked) then return spells end
	for _, linkedID in ipairs(linked) do
		if SafeNum(linkedID) then spells[linkedID] = true end
	end
	return spells
end

local function SharesSpell(cooldownInfo, spells)
	for spellID in pairs(AddSpells({}, cooldownInfo)) do
		if spells[spellID] then return true end
	end
	return false
end

local function UtilityHasOwnSpells()
	local essential = {}
	for item in CDM.ViewerItems('essential') do AddSpells(essential, item.cooldownInfo) end
	for item in CDM.ViewerItems('utility') do
		if CDM.CooldownSpellIDs(item.cooldownInfo) and not SharesSpell(item.cooldownInfo, essential) then return true end
	end
	return false
end

local function OpenCooldownSettings()
	CooldownViewerSettings:SetShown(true)
end

local function PromptForUtility(done)
	if not UtilityHasOwnSpells() then return done() end
	Modals.CardPicker({
		title = 'Utility Cooldowns Detected',
		message = "Your Cooldown Manager (/cdm) has spells in its Utility section, but BluUI's Utility Viewer is turned off (/bui > CDM > Utility Viewer). Those spells are not shown anywhere until you pick one of these.",
		cards = {
			{
				recommended = true,
				icon = 134063,
				title = 'Open Cooldown Manager',
				desc = 'Move the spells from the Utility section into Essential, where the Essential Viewer shows them.',
				onClick = function() C_Timer.After(0, OpenCooldownSettings) end,
			},
			{
				icon = 136243,
				title = 'Enable Utility Viewer',
				desc = "Turn on BluUI's Utility Viewer (/bui > CDM > Utility Viewer) and reload the UI.",
				onClick = function()
					BUI.GetDB().cdm.utility.enabled = true
					BUI.Reload()
				end,
			},
		},
		onHide = done,
	})
end

local function AreViewersReady()
	return isDataLoaded and CooldownViewerSettings:GetDataProvider() ~= nil
end

local function PromptWhenReady()
	local done = waitingDone
	if not done or not AreViewersReady() then return end
	waitingDone = nil
	EventRegistry:UnregisterCallback(DATA_CHANGED, callbackOwner)
	PromptForUtility(done)
end

function CDM.CheckUtilityPrompt(done)
	if not AnyViewerEnabled() or CDM.IsViewerEnabled('utility') then return done() end
	if AreViewersReady() then return PromptForUtility(done) end
	waitingDone = done
	EventRegistry:RegisterCallback(DATA_CHANGED, function() C_Timer.After(0, PromptWhenReady) end, callbackOwner)
end

BUI.Events:Once('COOLDOWN_VIEWER_DATA_LOADED', 'CDM.Checks', function() isDataLoaded = true end)
