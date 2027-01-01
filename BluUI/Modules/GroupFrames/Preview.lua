local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local AbbreviateNumbers = AbbreviateNumbers

local PREVIEW_COUNT = 5
local LIVE_ELEMENTS = { 'Health', 'AbsorbBars', 'Power', 'BluHpTextDirect' }

local TANKS = {
	{ name = 'Bolvar',   class = 'DEATHKNIGHT', powerType = 'RUNIC_POWER', maxPower = 100 },
	{ name = 'Turalyon', class = 'PALADIN',     powerType = 'MANA',        maxPower = 520000 },
	{ name = 'Broll',    class = 'DRUID',       powerType = 'RAGE',        maxPower = 100 },
	{ name = 'Kayn',     class = 'DEMONHUNTER', powerType = 'FURY',        maxPower = 120 },
}

local HEALERS = {
	{ name = 'Tyrande',   class = 'PRIEST',  powerType = 'MANA', maxPower = 540000 },
	{ name = 'Malfurion', class = 'DRUID',   powerType = 'MANA', maxPower = 530000 },
	{ name = 'Uther',     class = 'PALADIN', powerType = 'MANA', maxPower = 520000 },
	{ name = 'Kalecgos',  class = 'EVOKER',  powerType = 'MANA', maxPower = 510000 },
}

local DAMAGERS = {
	{ name = 'Valeera', class = 'ROGUE',       powerType = 'ENERGY', maxPower = 100 },
	{ name = 'Jaina',   class = 'MAGE',        powerType = 'MANA',   maxPower = 500000 },
	{ name = 'Rexxar',  class = 'HUNTER',      powerType = 'FOCUS',  maxPower = 100 },
	{ name = 'Illidan', class = 'DEMONHUNTER', powerType = 'FURY',   maxPower = 120 },
	{ name = 'Thrall',  class = 'SHAMAN',      powerType = 'MANA',   maxPower = 500000 },
	{ name = 'Varian',  class = 'WARRIOR',     powerType = 'RAGE',   maxPower = 100 },
	{ name = 'Chen',    class = 'MONK',        powerType = 'ENERGY', maxPower = 100 },
	{ name = 'Khadgar', class = 'MAGE',        powerType = 'MANA',   maxPower = 500000 },
}

local SLOTS = {
	{ role = 'TANK',    pool = TANKS,    poolShift = 0, health = 0.58, power = 0.52, absorb = 0.22, maxHealth = 12400000, leader = true },
	{ role = 'HEALER',  pool = HEALERS,  poolShift = 0, health = 0.92, power = 0.61, absorb = 0,    maxHealth = 8800000 },
	{ role = 'DAMAGER', pool = DAMAGERS, poolShift = 0, health = 1.00, power = 0.27, absorb = 0,    maxHealth = 9300000 },
	{ role = 'DAMAGER', pool = DAMAGERS, poolShift = 3, health = 0.71, power = 0.86, absorb = 0.13, maxHealth = 9000000 },
	{ role = 'DAMAGER', pool = DAMAGERS, poolShift = 5, health = 0.44, power = 0.59, absorb = 0,    maxHealth = 8600000 },
}

local OFF_GROUP_TANK_SLOT = { role = 'DAMAGER', pool = DAMAGERS, poolShift = 7, health = 0.83, power = 0.44, absorb = 0, maxHealth = 9200000 }

local HEALTH_SHIFT = { 0, -0.12, 0.05, -0.21, 0.02, -0.06, 0.11, -0.16 }
local POWER_SHIFT  = { 0, 0.14, -0.09, 0.22, -0.18, 0.07, -0.24, 0.12 }

local decoys = {}
local active = { party = false, raid = false }

-- one for each frame. the party and the first raid group are the same five, and in the test fight each of them moves on its own
local function DecoyFor(child, slotIndex, groupIndex)
	if decoys[child] then return decoys[child] end

	local slot = SLOTS[slotIndex]
	if slot.role == 'TANK' and groupIndex > 1 then slot = OFF_GROUP_TANK_SLOT end
	local member = slot.pool[(slot.poolShift + groupIndex - 1) % #slot.pool + 1]
	local shift = (groupIndex - 1) % #HEALTH_SHIFT + 1
	decoys[child] = {
		name = member.name,
		class = member.class,
		role = slot.role,
		powerType = member.powerType,
		maxPower = member.maxPower,
		maxHealth = slot.maxHealth,
		leader = slot.leader,
		health = math.clamp(slot.health + HEALTH_SHIFT[shift], 0.12, 1),
		power = math.clamp(slot.power + POWER_SHIFT[shift], 0.08, 1),
		absorb = slot.absorb,
	}
	return decoys[child]
end

local function Amount(value)
	value = math.floor(value)
	return value > 0 and AbbreviateNumbers(value) or ''
end

local TAGS = {
	['blu:hp'] = function(decoy) return Amount(decoy.health * decoy.maxHealth) end,
	['blu:hpmax'] = function(decoy) return Amount(decoy.maxHealth) end,
	['blu:hppct'] = function(decoy) return ('%d%%'):format(math.round(decoy.health * 100)) end,
	['blu:hppct:1'] = function(decoy) return ('%.1f%%'):format(decoy.health * 100) end,
	['blu:hpmissing'] = function(decoy) return Amount(decoy.maxHealth - math.floor(decoy.health * decoy.maxHealth)) end,
	['blu:absorb'] = function(decoy) return Amount(decoy.absorb * decoy.maxHealth) end,
	['blu:pwr'] = function(decoy) return Amount(decoy.power * decoy.maxPower) end,
	['blu:pwrmax'] = function(decoy) return Amount(decoy.maxPower) end,
	['blu:pwrpct'] = function(decoy) return ('%d%%'):format(math.round(decoy.power * 100)) end,
	['blu:pwrpct:1'] = function(decoy) return ('%.1f%%'):format(decoy.power * 100) end,
}

function GroupFrames.FillTags(text, decoy)
	return (text:gsub('%[([^%]]+)%]', function(tag) return TAGS[tag] and TAGS[tag](decoy) end))
end

local function SetSampleText(child, fontString, text)
	child:Untag(fontString)
	fontString:SetText(text)
end

local function PaintText(child, decoy, settings)
	local limit = settings.nameMaxLength
	SetSampleText(child, child.NameText, limit > 0 and BUI.Tools.TruncateName(decoy.name, limit) or decoy.name)
	SetSampleText(child, child.HpText, GroupFrames.FillTags(GroupFrames.HealthTag(settings), decoy))
	SetSampleText(child, child.PowerText, GroupFrames.FillTags(settings.pwrText.format, decoy))
	SetSampleText(child, child.StatusText, '')
end

local function PaintBars(child, decoy, settings)
	local health = child.Health
	health:SetMinMaxValues(0, 1)
	health:SetValue(decoy.health)
	health:Show()
	health.offline = nil
	health:PostUpdateColor(child.unit)

	BUI.UnitFrames.FillAbsorb(child.Absorb, 1, decoy.absorb)
	child.Absorb:SetShown(settings.absorb.enabled and decoy.absorb > 0)
	child.HealAbsorb:Hide()

	GroupFrames.FillDecoyPower(child.Power, decoy)
end

local function StopLiveElements(child)
	for _, element in ipairs(LIVE_ELEMENTS) do
		if child:IsElementEnabled(element) then child:DisableElement(element) end
	end
end

function GroupFrames.RepaintPreviewChild(child)
	if not child.decoy then return end
	local settings = GroupFrames.SettingsForFrame(child)
	StopLiveElements(child)
	PaintText(child, child.decoy, settings)
	PaintBars(child, child.decoy, settings)
end

-- for the test fight in edit mode
function GroupFrames.MoveSample(child, health)
	child.Health:SetValue(health)
	local decoy = child.decoy
	if math.round(health * 100) == math.round(decoy.health * 100) then return end
	decoy.health = health
	GroupFrames.RepaintPreviewChild(child)
end

-- an empty seat pretends to be you, oUF won't touch a frame without a unit
local function BorrowUnit(child)
	if child:GetAttribute('unit') then return end
	child.lentUnit = { unit = child.unit, rawUnit = child.__unit }
	child.unit = 'player'
	child.__unit = 'player'
end

local function ReturnUnit(child)
	local lent = child.lentUnit
	if not lent then return end
	child.lentUnit = nil
	-- someone may have joined into this seat meanwhile
	local joined = child:GetAttribute('unit')
	child.unit = joined or lent.unit
	child.__unit = joined or lent.rawUnit
end

local function StartSample(child, slotIndex, groupIndex)
	local entering = not child.decoy
	child.decoy = DecoyFor(child, slotIndex, groupIndex)
	StopLiveElements(child)
	if entering then
		child:EnableMouse(false)
		BorrowUnit(child)
		child:Show()
	end

	local settings = GroupFrames.SettingsForFrame(child)
	GroupFrames.ApplyGeometry(child, settings)
	GroupFrames.ApplyFrameColors(child, settings, child.unit)
	GroupFrames.ApplyTextColors(child, settings)
	child:UpdateAllElements('BluPreview')
	if entering then GroupFrames.RewireAuras(child, child.unit) end
	GroupFrames.RepaintPreviewChild(child)
end

local function StopSample(child)
	if not child.decoy then return end
	child.decoy = nil
	child:EnableMouse(true)
	ReturnUnit(child)
	GroupFrames.RewireAuras(child, child.unit)
	for _, element in ipairs({ 'Health', 'AbsorbBars' }) do
		if not child:IsElementEnabled(element) then child:EnableElement(element, child:GetAttribute('oUF-guessUnit')) end
	end

	local settings = GroupFrames.SettingsForFrame(child)
	GroupFrames.ApplyGeometry(child, settings)
	GroupFrames.ApplyFrameColors(child, settings, child.unit)
	GroupFrames.ApplyAbsorbToChild(child, settings)
	GroupFrames.ApplyTextToChild(child, settings)
	if child.unit then child:UpdateAllElements('BluPreview') end
end

local function FillHeader(header, groupIndex)
	local people = 0
	GroupFrames.ForEachHeaderChild(header, function(child)
		if child:GetAttribute('unit') then people = people + 1 end
	end)
	-- a start below 1 makes the header show that many empty seats
	header:SetAttribute('startingIndex', people - (PREVIEW_COUNT - 1))

	local slot = 0
	GroupFrames.ForEachHeaderChild(header, function(child)
		slot = slot + 1
		if slot <= PREVIEW_COUNT then
			StartSample(child, slot, groupIndex)
		else
			StopSample(child)
		end
	end)
end

local function EmptyHeader(header)
	GroupFrames.ForEachHeaderChild(header, StopSample)
	header:SetAttribute('startingIndex', 1)
end

local function FillParty()
	FillHeader(GroupFrames.headers.party, 1)
end

local function FillRaid()
	for groupIndex, header in ipairs(GroupFrames.PreviewRaidHeaders()) do FillHeader(header, groupIndex) end
end

function GroupFrames.ResetSamples()
	wipe(decoys)
	if active.party then FillParty() end
	if active.raid then FillRaid() end
end

function GroupFrames.SyncPreviewChildren()
	if not active.party and not active.raid then return end
	BUI.Events:AfterCombat(function()
		if active.party then FillParty() end
		if active.raid then FillRaid() end
	end, 'GF.SyncPreview')
end

local function ReapplySamples()
	GroupFrames.ReapplyIndicatorPreviews()
	GroupFrames.ReapplyAuraPreviews()
end

local function ShowParty(shown)
	if not GroupFrames.headers.party or active.party == shown then return end
	active.party = shown
	if shown then
		GroupFrames.ApplyPartyVisibility()
		FillParty()
		ReapplySamples()
	else
		EmptyHeader(GroupFrames.headers.party)
		GroupFrames.ApplyPartyVisibility()
	end
end

local function ShowRaid(shown)
	if not GroupFrames.headers.raid or active.raid == shown then return end
	active.raid = shown
	if shown then
		GroupFrames.ApplyRaidVisibility()
		FillRaid()
		ReapplySamples()
	else
		for _, header in ipairs(GroupFrames.headers.raid) do EmptyHeader(header) end
		GroupFrames.ApplyRaidVisibility()
	end
end

function GroupFrames.SetPartyPreview(shown)
	BUI.Events:AfterCombat(function() ShowParty(shown) end, 'GF.PartyPreview')
end

function GroupFrames.SetRaidPreview(shown)
	BUI.Events:AfterCombat(function() ShowRaid(shown) end, 'GF.RaidPreview')
end

function GroupFrames.IsPartyPreviewShown()
	return active.party
end

function GroupFrames.IsRaidPreviewShown()
	return active.raid
end
