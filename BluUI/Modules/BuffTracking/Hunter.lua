local _, BUI = ...

local BuffTracking = BUI.BuffTracking
local BeastCycle = BuffTracking.BeastCycle
local Display = BuffTracking.Display
local Events = BUI.Events
local Tools = BUI.Tools
local GetPlayerAuraBySpellID = C_UnitAuras.GetPlayerAuraBySpellID
local IsSpellKnown = C_SpellBook.IsSpellKnown
local GetTime = GetTime

local Hunter = {}
BuffTracking.Hunter = Hunter

Hunter.PlayerIsHunter = select(2, UnitClass('player')) == 'HUNTER'

local EVENT_KEY = 'BuffTrackingHunter'
local BEAST_MASTERY, MARKSMANSHIP, SURVIVAL = 1, 2, 3

local PRECISE_SHOTS = { [260242] = true }
local LOCK_AND_LOAD = { [194594] = true }
local NATURES_ALLY = { [1273126] = true, [1276720] = true }
local COBRA_FANG_BUFF = 1299389
local COBRA_FANG = { [COBRA_FANG_BUFF] = true }
local COBRA_FANG_LIST = { COBRA_FANG_BUFF }
local BULLETSTORM = { 389020, 471419, 471574 }
local TIP_OF_THE_SPEAR = 260286
local RAPTOR_SWIPE = 1273155
local MOONLIGHT_CHAKRAM_BUFF = 1264946

local AIMED_SHOT = 19434
local RAPID_FIRE = 257044
local TRUESHOT = 288613
local COBRA_SHOT = 193455
local BARBED_SHOT = 217200
local TAKEDOWN = 1250646
local SURVIVAL_KILL_COMMAND = 259489
local MOONLIGHT_CHAKRAM = 1264949

local CHAKRAM_TALENT = 1264902
local CANT_MISS_TALENT = 1253830
local ACCURACY_BY_VOLUME_TALENT = 471428

local BULLETSTORM_SECONDS = 15
local COBRA_FANG_MAX = 4
local COBRA_FANG_PER_BARBED_SHOT = 2

-- nil while the module is off
local spec
local scan
local hasChakram = false
local chakramSeconds = 15
local chakramShowAt, chakramUntil = 0, 0
local chakramTimers = {}
local tipStacks = 0
local cobraStacks = 0
-- aimed shots left, nil when bulletstorm is down
local bulletstormShots
local bulletstormUntil = 0

function Hunter.IsBeastMastery() return spec == BEAST_MASTERY end
function Hunter.IsMarksmanshipHunter() return spec == MARKSMANSHIP end
function Hunter.IsSurvivalHunter() return spec == SURVIVAL end
function Hunter.IsBeastMasteryOrSurvival() return spec == BEAST_MASTERY or spec == SURVIVAL end

if not Hunter.PlayerIsHunter then return end

local function CanReadAuras()
	return not Tools.ShouldAurasBeSecret() and not Tools.AuraQueriesBlocked()
end

local function IsBuffUp(spellID)
	if CanReadAuras() then return GetPlayerAuraBySpellID(spellID) ~= nil end
	return scan.HasAura(spellID) == true
end

local function AnyUp(spells)
	for spellID in pairs(spells) do
		if IsBuffUp(spellID) then return true end
	end
	return false
end

-- up or not, plus the stacks when we may read them. nil when there's no way to tell
local function ReadStackBuff(spells)
	if CanReadAuras() then
		for _, spellID in ipairs(spells) do
			local aura = GetPlayerAuraBySpellID(spellID)
			if aura then
				local stacks = Tools.SafeNum(aura.applications)
				return true, stacks and stacks > 0 and stacks or nil
			end
		end
		return false
	end

	local isUp
	for _, spellID in ipairs(spells) do
		local found = scan.HasAura(spellID)
		if found then return true end
		if found == false then isUp = false end
	end
	return isUp
end

local function TipStacks()
	if not Tools.AuraQueriesBlocked() then
		tipStacks = Tools.GetAuraStacks('player', TIP_OF_THE_SPEAR) or tipStacks
	end
	return tipStacks
end

-- 2 means it's up but there's no tip left to spend on it
local function RaptorSwipeStacks()
	if not IsBuffUp(RAPTOR_SWIPE) then return 0 end
	return TipStacks() == 0 and 2 or 1
end

local function RaptorSwipeText(settings, stacks)
	return stacks == 2 and settings.customTextAlt or settings.customText
end

local function RaptorPromptStacks()
	if TipStacks() > 0 or IsBuffUp(RAPTOR_SWIPE) then return 0 end
	return Tools.IsSpellOnCooldown(SURVIVAL_KILL_COMMAND) and 1 or 0
end

local function MaxBulletstormShots()
	return IsSpellKnown(ACCURACY_BY_VOLUME_TALENT) and 2 or 1
end

local function StartBulletstorm(shots)
	bulletstormShots = shots
	bulletstormUntil = GetTime() + BULLETSTORM_SECONDS
end

local function BulletstormStacks()
	local isUp, stacks = ReadStackBuff(BULLETSTORM)
	if isUp == false or (isUp == nil and GetTime() > bulletstormUntil) then
		bulletstormShots = nil
	elseif isUp and not bulletstormShots then
		StartBulletstorm(stacks or MaxBulletstormShots())
	elseif stacks then
		bulletstormShots = stacks
	end
	return bulletstormShots or 0
end

local function CobraFangStacks()
	local isUp, stacks = ReadStackBuff(COBRA_FANG_LIST)
	if isUp == false then
		cobraStacks = 0
	elseif stacks then
		cobraStacks = math.min(stacks, COBRA_FANG_MAX)
	end
	return cobraStacks
end

local function UpdateChakram()
	Display.GetTracker('hunterChakram').Update()
end

-- survival sees it the whole time, marksmanship only near the end
local function SetChakramWindow(untilTime)
	local now = GetTime()
	chakramUntil = untilTime
	chakramShowAt = spec == MARKSMANSHIP and untilTime - BUI.GetDB().hunterChakram.lastCallSeconds or now

	Tools.ReplaceTimer(chakramTimers, 'show', math.max(0, chakramShowAt - now), UpdateChakram)
	Tools.ReplaceTimer(chakramTimers, 'hide', math.max(0, untilTime - now), UpdateChakram)
end

local function ReadChakramBuff()
	if chakramUntil == 0 or not CanReadAuras() then return end
	local aura = GetPlayerAuraBySpellID(MOONLIGHT_CHAKRAM_BUFF)
	local expires = aura and Tools.SafeNum(aura.expirationTime)
	if expires and math.abs(expires - chakramUntil) > 0.1 then SetChakramWindow(expires) end
end

local function ChakramStacks()
	if GetTime() >= chakramUntil then chakramUntil = 0 end
	ReadChakramBuff()
	local now = GetTime()
	return now >= chakramShowAt and now < chakramUntil and 1 or 0
end

local function OnChakramCast(spellID)
	if spellID == MOONLIGHT_CHAKRAM then
		chakramUntil = 0
	elseif spellID == (spec == MARKSMANSHIP and TRUESHOT or TAKEDOWN) then
		SetChakramWindow(GetTime() + chakramSeconds)
	end
end

-- counted from casts for when the buffs can't be read
local function OnCast(_, _, _, spellID)
	if hasChakram and BUI.GetDB().hunterChakram.enabled then OnChakramCast(spellID) end

	if spec == MARKSMANSHIP then
		if spellID == RAPID_FIRE then
			StartBulletstorm(MaxBulletstormShots())
		elseif spellID == AIMED_SHOT and bulletstormShots then
			bulletstormShots = math.max(bulletstormShots - 1, 0)
		end
	elseif spec == BEAST_MASTERY then
		if spellID == BARBED_SHOT then
			cobraStacks = math.min(cobraStacks + COBRA_FANG_PER_BARBED_SHOT, COBRA_FANG_MAX)
		elseif spellID == COBRA_SHOT then
			cobraStacks = 0
		end
	end
end

local function WatchCasts()
	local profile = BUI.GetDB()
	local wanted = (spec == MARKSMANSHIP and profile.hunterBulletstorm.enabled)
		or (spec == BEAST_MASTERY and profile.hunterCobraFang.enabled)
		or (hasChakram and profile.hunterChakram.enabled)
	if wanted then
		Events:RegisterUnit('UNIT_SPELLCAST_SUCCEEDED', 'player', EVENT_KEY, OnCast)
	else
		Events:Unregister('UNIT_SPELLCAST_SUCCEEDED', EVENT_KEY)
	end
end

local ALERTS = {
	{ settingsKey = 'hunterTip', frameName = 'BUI_BuffTrackingHunterTip', isActive = Hunter.IsSurvivalHunter, getStacks = TipStacks, bars = 3 },
	{ settingsKey = 'hunterRaptorSwipe', frameName = 'BUI_BuffTrackingHunterRS', isActive = Hunter.IsSurvivalHunter, getStacks = RaptorSwipeStacks, getText = RaptorSwipeText },
	{ settingsKey = 'hunterRaptorPrompt', frameName = 'BUI_BuffTrackingHunterRaptorPrompt', isActive = Hunter.IsSurvivalHunter, getStacks = RaptorPromptStacks },
	{ settingsKey = 'hunterPreciseShots', frameName = 'BUI_BuffTrackingHunterPS', isActive = Hunter.IsMarksmanshipHunter, spells = PRECISE_SHOTS },
	{ settingsKey = 'hunterLockAndLoad', frameName = 'BUI_BuffTrackingHunterLnL', isActive = Hunter.IsMarksmanshipHunter, spells = LOCK_AND_LOAD },
	{ settingsKey = 'hunterBulletstorm', frameName = 'BUI_BuffTrackingHunterBS', isActive = Hunter.IsMarksmanshipHunter, getStacks = BulletstormStacks, counted = true },
	{ settingsKey = 'hunterKillCommand', frameName = 'BUI_BuffTrackingHunterKC', isActive = Hunter.IsBeastMasteryOrSurvival, spells = NATURES_ALLY },
	{ settingsKey = 'hunterCobraFang', frameName = 'BUI_BuffTrackingHunterCF', isActive = Hunter.IsBeastMastery, getStacks = CobraFangStacks, counted = true, spells = COBRA_FANG },
	{ settingsKey = 'hunterChakram', frameName = 'BUI_BuffTrackingHunterChakram', isActive = function() return hasChakram end, getStacks = ChakramStacks },
}

local function CreateAlert(alert)
	alert.onRecheck = WatchCasts
	alert.getStacks = alert.getStacks or function() return AnyUp(alert.spells) and 1 or 0 end
	Display.CreateTracker(alert).Refresh()
end

local function ReadTalents()
	hasChakram = (spec == MARKSMANSHIP or spec == SURVIVAL) and IsSpellKnown(CHAKRAM_TALENT)
	chakramSeconds = IsSpellKnown(CANT_MISS_TALENT) and 17 or 15
	BeastCycle.ReadTalent(Hunter.IsBeastMasteryOrSurvival())
end

local function ReadSpec()
	spec = C_SpecializationInfo.GetSpecialization()
	ReadTalents()
	tipStacks = 0
	cobraStacks = 0
	bulletstormShots = nil
	chakramUntil = 0
end

local glowColor = {}

local function CobraShotGlowColor()
	local settings = BUI.GetDB().hunterCobraFang
	if not settings.glowIcon then return nil end
	local color = settings.glowColor
	glowColor[1], glowColor[2], glowColor[3], glowColor[4] = color.r, color.g, color.b, color.a
	return glowColor
end

local function WatchedSpells()
	local spells = Mixin({ [RAPTOR_SWIPE] = true }, BeastCycle.SPELLS, PRECISE_SHOTS, LOCK_AND_LOAD, NATURES_ALLY, COBRA_FANG)
	for _, spellID in ipairs(BULLETSTORM) do spells[spellID] = true end
	return spells
end

Events:OnLogin(EVENT_KEY, function()
	scan = BuffTracking.NewCDMScan(WatchedSpells(), ReadTalents)
	BeastCycle.Start(IsBuffUp)
	ReadSpec()
	BUI.CDM.RegisterProcGlowColor(COBRA_SHOT, CobraShotGlowColor)

	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', EVENT_KEY, function()
		ReadSpec()
		BeastCycle.Restart()
	end)
	Events:Register('PLAYER_TALENT_UPDATE', EVENT_KEY, ReadTalents)
	Events:Register('TRAIT_CONFIG_UPDATED', EVENT_KEY, ReadTalents)

	for _, alert in ipairs(ALERTS) do CreateAlert(alert) end
	scan.ScheduleRebuild()
	Display.RecheckAllActive()
end, 'buffTracking')
