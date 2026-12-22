local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events

local KeyReroll = {}
Auras.KeyReroll = KeyReroll

local EVENT_KEY = 'KeyReroll'
-- the new key lands in your bags a bit after the run ends
local WATCH_SECONDS = 60
local SAMPLE_KEY = '|cffa335ee[Keystone: Your new key]|r'

local tracker
local oldMap, oldLevel
local newLink
local shownUntil, watchUntil = 0, 0

local function GetDB() return BUI.GetDB().keyReroll end

local function OwnedKey()
	return C_MythicPlus.GetOwnedKeystoneChallengeMapID(), C_MythicPlus.GetOwnedKeystoneLevel()
end

local function FindKeyLink()
	for bag = BACKPACK_CONTAINER, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local item = C_Container.GetContainerItemID(bag, slot)
			if item and C_Item.IsItemKeystoneByID(item) then return C_Container.GetContainerItemLink(bag, slot) end
		end
	end
end

local function IsShowing()
	return GetTime() < shownUntil
end

local function Text(settings)
	return ('%s\n%s'):format(settings.customText, newLink or FindKeyLink() or SAMPLE_KEY)
end

local function RememberKey()
	oldMap, oldLevel = OwnedKey()
	newLink = nil
end

local function OnBags()
	local map, level = OwnedKey()
	local changed = map and (map ~= oldMap or level ~= oldLevel)
	local late = GetTime() > watchUntil
	if not late and not changed then return end

	Events:Unregister('BAG_UPDATE_DELAYED', EVENT_KEY)
	if late then return end
	newLink = FindKeyLink()
	shownUntil = GetTime() + GetDB().duration
	tracker.RecheckActive()
	C_Timer.After(GetDB().duration, tracker.RecheckActive)
end

local function OnKeyDone()
	watchUntil = GetTime() + WATCH_SECONDS
	Events:Register('BAG_UPDATE_DELAYED', EVENT_KEY, OnBags)
	OnBags()
end

local function OnWorld()
	if C_ChallengeMode.IsChallengeModeActive() then RememberKey() end
end

local function WatchEvents()
	if not GetDB().enabled then
		Events:UnregisterAll(EVENT_KEY)
		return
	end
	Events:Register('CHALLENGE_MODE_START', EVENT_KEY, RememberKey)
	Events:Register('CHALLENGE_MODE_COMPLETED', EVENT_KEY, OnKeyDone)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, OnWorld)
	OnWorld()
end

function KeyReroll.Refresh()
	if tracker then return tracker.Refresh() end
	tracker = Auras.CreateTextTracker({
		settings = 'keyReroll',
		frameName = 'BUI_KeyReroll',
		IsActive = IsShowing,
		IsReady = IsShowing,
		Text = Text,
		WatchEvents = WatchEvents,
	})
end

Auras.Add('keyReroll', KeyReroll)
