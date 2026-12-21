local _, BUI = ...

local KeyReroll = {}
BUI.Auras.KeyReroll = KeyReroll

local SETTINGS_KEY  = 'keyReroll'
local FRAME_NAME    = 'BUI_KeyReroll'
local EVENT_KEY     = 'KeyReroll'
local WATCH_SECONDS = 60
local POLL_INTERVAL = 0.5
local SAMPLE_KEY    = '|cffa335ee[Keystone: Your new key]|r'

local tracker
local keyBefore = { mapID = nil, level = nil }
local keyLink
local shownUntil = 0
local watchUntil = 0

local function GetSettings() return BUI.GetDB()[SETTINGS_KEY] end

local function OwnedKey()
    return C_MythicPlus.GetOwnedKeystoneChallengeMapID(), C_MythicPlus.GetOwnedKeystoneLevel()
end

local function FindKeyLink()
    for bag = BACKPACK_CONTAINER, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local itemID = C_Container.GetContainerItemID(bag, slot)
            if itemID and C_Item.IsItemKeystoneByID(itemID) then
                return C_Container.GetContainerItemLink(bag, slot)
            end
        end
    end
    return nil
end

local function Showing()
    return GetTime() < shownUntil
end

local function GetStacks()
    return Showing() and 1 or 0
end

local function MessageText(settings)
    return ('%s\n%s'):format(settings.customText or '', keyLink or FindKeyLink() or SAMPLE_KEY)
end

local function RememberKey()
    keyBefore.mapID, keyBefore.level = OwnedKey()
    keyLink = nil
end

local function StopWatching()
    watchUntil = 0
    BUI.Events:Unregister('BAG_UPDATE_DELAYED', EVENT_KEY)
end

local function ShowNewKey()
    StopWatching()
    keyLink = FindKeyLink()
    local duration = GetSettings().duration or 15
    shownUntil = GetTime() + duration
    if tracker then tracker.RecheckActive() end
    C_Timer.After(duration, function()
        if tracker then tracker.RecheckActive() end
    end)
end

local function OnBags()
    if GetTime() > watchUntil then return StopWatching() end
    local mapID, level = OwnedKey()
    if not mapID then return end
    if mapID == keyBefore.mapID and level == keyBefore.level then return end
    ShowNewKey()
end

local function OnKeyDone()
    watchUntil = GetTime() + WATCH_SECONDS
    BUI.Events:Register('BAG_UPDATE_DELAYED', EVENT_KEY, OnBags)
    OnBags()
end

local function OnWorld()
    if C_ChallengeMode.IsChallengeModeActive() then RememberKey() end
end

local function SyncEvents()
    if not GetSettings().enabled then
        BUI.Events:UnregisterAll(EVENT_KEY)
        watchUntil = 0
        return
    end
    BUI.Events:Register('CHALLENGE_MODE_START', EVENT_KEY, RememberKey)
    BUI.Events:Register('CHALLENGE_MODE_COMPLETED', EVENT_KEY, OnKeyDone)
    BUI.Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, OnWorld)
end

function KeyReroll.Refresh()
    if tracker then tracker.Refresh() end
end

BUI.Events:OnLogin(EVENT_KEY, function()
    local Display = BUI.BuffTracking.Display

    tracker = Display.CreateTracker({
        settingsKey    = SETTINGS_KEY,
        frameName      = FRAME_NAME,
        getStacks      = GetStacks,
        isActive       = Showing,
        getCustomText  = MessageText,
        maxStacks      = 1,
        textOnly       = true,
        selfDriven     = true,
        updateInterval = POLL_INTERVAL,
    })
    local trackerRefresh = tracker.Refresh
    tracker.Refresh = function()
        SyncEvents()
        trackerRefresh()
    end
    tracker.Initialize()
    OnWorld()
end, 'auras')
