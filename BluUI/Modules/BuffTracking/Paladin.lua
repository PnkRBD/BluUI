local _, BUI = ...

local Paladin = {}
BUI.BuffTracking.Paladin = Paladin

local SETTINGS_KEY = 'paladinInfusionOfLight'
local FRAME_NAME   = 'BUI_PaladinInfusionOfLight'
local BUFF_ID      = 54149
local HOLY         = 1
local TRACKED_SPELL_IDS = { [BUFF_ID] = true }

local playerIsPaladin = select(2, UnitClass('player')) == 'PALADIN'
local isHoly = false

function Paladin.IsHoly() return isHoly end

if not playerIsPaladin then return end

local scan

local function DetectSpec()
    isHoly = C_SpecializationInfo.GetSpecialization() == HOLY
end

local function GetStacks()
    if not isHoly then return 0 end
    local entry = scan.GetEntry(BUFF_ID)
    if entry ~= nil and scan.FrameHasAura(entry) then return 1 end
    return 0
end

function Paladin.Initialize()
    DetectSpec()
    scan = BUI.BuffTracking.NewCDMScan(TRACKED_SPELL_IDS)
    scan.Build()
    local Display = BUI.BuffTracking.Display
    local tracker = Display.CreateTracker({
        settingsKey  = SETTINGS_KEY,
        frameName    = FRAME_NAME,
        auraSpellSet = TRACKED_SPELL_IDS,
        getStacks    = GetStacks,
        isActive     = Paladin.IsHoly,
        maxStacks    = 1,
        textOnly     = true,
    })
    tracker.Initialize()
    BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'BuffTrackingPaladin', DetectSpec)
end

BUI.Events:OnLogin('BuffTrackingPaladin', Paladin.Initialize, 'buffTracking')
