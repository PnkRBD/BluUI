local _, BUI = ...

local Paladin = {}
BUI.BuffTracking.Paladin = Paladin

local INFUSION_KEY   = 'paladinInfusionOfLight'
local INFUSION_FRAME = 'BUI_PaladinInfusionOfLight'
local INFUSION_BUFF  = 54149
local DIVINITY_KEY   = 'paladinHandOfDivinity'
local DIVINITY_FRAME = 'BUI_PaladinHandOfDivinity'
local DIVINITY_BUFF  = 414273
local LEGACY_KEY     = 'paladinEmpyreanLegacy'
local LEGACY_FRAME   = 'BUI_PaladinEmpyreanLegacy'
local LEGACY_BUFF    = 387178
local HOLY           = 1
local INFUSION_SPELLS = { [INFUSION_BUFF] = true }
local DIVINITY_SPELLS = { [DIVINITY_BUFF] = true }
local LEGACY_SPELLS = { [LEGACY_BUFF] = true }
local TRACKED_SPELL_IDS = { [INFUSION_BUFF] = true, [DIVINITY_BUFF] = true, [LEGACY_BUFF] = true }

local playerIsPaladin = select(2, UnitClass('player')) == 'PALADIN'
local isHoly = false

function Paladin.IsHoly() return isHoly end

if not playerIsPaladin then return end

local scan

local function DetectSpec()
    isHoly = C_SpecializationInfo.GetSpecialization() == HOLY
end

local function BuffStacks(spellID)
    if not isHoly then return 0 end
    local entry = scan.GetEntry(spellID)
    if entry ~= nil and scan.FrameHasAura(entry) then return 1 end
    return 0
end

local function InfusionStacks() return BuffStacks(INFUSION_BUFF) end
local function DivinityStacks() return BuffStacks(DIVINITY_BUFF) end
local function LegacyActive() return BuffStacks(LEGACY_BUFF) end

local function CreateAlert(settingsKey, frameName, spellSet, getStacks, counted)
    BUI.BuffTracking.Display.CreateTracker({
        settingsKey  = settingsKey,
        frameName    = frameName,
        auraSpellSet = spellSet,
        stackDriver  = counted,
        getStacks    = getStacks,
        getCustomText = counted and BUI.BuffTracking.Display.CountText or nil,
        isActive     = Paladin.IsHoly,
        maxStacks    = 1,
        textOnly     = true,
    }).Initialize()
end

function Paladin.Initialize()
    DetectSpec()
    scan = BUI.BuffTracking.NewCDMScan(TRACKED_SPELL_IDS)
    scan.Build()
    CreateAlert(INFUSION_KEY, INFUSION_FRAME, INFUSION_SPELLS, InfusionStacks, true)
    CreateAlert(DIVINITY_KEY, DIVINITY_FRAME, DIVINITY_SPELLS, DivinityStacks, true)
    CreateAlert(LEGACY_KEY, LEGACY_FRAME, LEGACY_SPELLS, LegacyActive, false)
    BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'BuffTrackingPaladin', DetectSpec)
end

BUI.Events:OnLogin('BuffTrackingPaladin', Paladin.Initialize, 'buffTracking')
