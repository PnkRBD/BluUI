local _, BUI = ...

local Auras = BUI.Auras
local Events = BUI.Events
local Pixel = BUI.Pixel
local IsSecret = BUI.Tools.IsSecretValue

local SecondaryStats = {}
Auras.SecondaryStats = SecondaryStats

local EVENT_KEY = 'SecondaryStats'
local FIRST_SPELL_SCHOOL = 2
local STAMINA = 3
local LINE_GAP = 2
local PAD = 6
local SAMPLE = { value = '888,888', rating = 88888, percent = 88.88 }

local EDGES = {
	LEFT = { point = 'TOPLEFT', inset = PAD },
	CENTER = { point = 'TOP', inset = 0 },
	RIGHT = { point = 'TOPRIGHT', inset = -PAD },
}
local FORMATS = {
	value = '%s: %%s',
	both = '%s: %%d (%%.2f%%%%)',
	percent = '%s: %%.2f%%%%',
	rating = '%s: %%d',
}
-- what you can pick, on the page and in edit mode
SecondaryStats.ALIGNMENTS = {
	{ value = 'LEFT', text = 'Left' },
	{ value = 'CENTER', text = 'Center' },
	{ value = 'RIGHT', text = 'Right' },
}
SecondaryStats.DISPLAYS = {
	{ value = 'both', text = 'Rating and percent' },
	{ value = 'percent', text = 'Percent' },
	{ value = 'rating', text = 'Rating' },
}
local PRIMARY_NAMES = { [1] = 'Strength', [2] = 'Agility', [4] = 'Intellect' }
local DEFAULT_ORDER = { 'primary', 'crit', 'haste', 'mastery', 'vers', 'stamina', 'leech', 'avoidance', 'speed' }

local STAT_EVENTS = {
	'COMBAT_RATING_UPDATE', 'MASTERY_UPDATE', 'LIFESTEAL_UPDATE', 'AVOIDANCE_UPDATE', 'SPEED_UPDATE',
	'ADDON_RESTRICTION_STATE_CHANGED',
}
local PLAYER_EVENTS = { 'UNIT_SPELL_HASTE', 'UNIT_ATTACK_SPEED', 'UNIT_STATS', 'UNIT_AURA', 'PLAYER_DAMAGE_DONE_MODS' }

local holder, measure
local lines = {}
local shown, showsCrit = 0, false
local inCombat = false
local primaryStat
local critRating, critSchool = CR_CRIT_MELEE, nil

local function GetDB() return BUI.GetDB().secondaryStats end

-- same pick as the character sheet: the weakest spell school, unless melee or ranged is higher
local function PickCrit()
	local melee = GetCritChance()
	if IsSecret(melee) then return end
	local school, spell = FIRST_SPELL_SCHOOL, GetSpellCritChance(FIRST_SPELL_SCHOOL)
	for index = FIRST_SPELL_SCHOOL + 1, MAX_SPELL_SCHOOLS do
		local chance = GetSpellCritChance(index)
		if chance < spell then school, spell = index, chance end
	end
	local ranged = GetRangedCritChance()
	if spell >= ranged and spell >= melee then
		critRating, critSchool = CR_CRIT_SPELL, school
	elseif ranged >= melee then
		critRating, critSchool = CR_CRIT_RANGED, nil
	else
		critRating, critSchool = CR_CRIT_MELEE, nil
	end
end

local function CritPercent()
	if critSchool then return GetSpellCritChance(critSchool) end
	if critRating == CR_CRIT_RANGED then return GetRangedCritChance() end
	return GetCritChance()
end

-- can't add up secret numbers, so the small extra goes missing then
local function VersPercent()
	local bonus = GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE)
	if IsSecret(bonus) then return bonus end
	return bonus + GetVersatilityBonus(CR_VERSATILITY_DAMAGE_DONE)
end

local function UnitStatText(index)
	local _, value = UnitStat('player', index)
	return BreakUpLargeNumbers(value)
end

-- Read gives the rating and the percent, plain ones only have a number
local STATS = {
	primary = { plain = true, Read = function() return UnitStatText(primaryStat) end },
	stamina = { plain = true, label = 'Stamina', Read = function() return UnitStatText(STAMINA) end },
	crit = { label = 'Crit', Read = function() return GetCombatRating(critRating), CritPercent() end },
	haste = { label = 'Haste', Read = function() return GetCombatRating(CR_HASTE_MELEE), GetHaste() end },
	mastery = { label = 'Mastery', Read = function() return GetCombatRating(CR_MASTERY), (GetMasteryEffect()) end },
	vers = { label = 'Vers', Read = function() return GetCombatRating(CR_VERSATILITY_DAMAGE_DONE), VersPercent() end },
	leech = { label = 'Leech', Read = function() return GetCombatRating(CR_LIFESTEAL), GetLifesteal() end },
	avoidance = { label = 'Avoidance', Read = function() return GetCombatRating(CR_AVOIDANCE), GetAvoidance() end },
	speed = { label = 'Speed', Read = function() return GetCombatRating(CR_SPEED), GetSpeed() end },
}

function SecondaryStats.Order()
	local order, seen = {}, {}
	local function Add(id)
		if not STATS[id] or seen[id] then return end
		seen[id] = true
		order[#order + 1] = id
	end
	for _, id in ipairs(GetDB().order) do Add(id) end
	for _, id in ipairs(DEFAULT_ORDER) do Add(id) end
	return order
end

local function Write(text, line, rating, percent)
	if line.mode == 'both' then
		text:SetFormattedText(line.format, rating, percent)
	else
		text:SetFormattedText(line.format, line.mode == 'percent' and percent or rating)
	end
end

local function Paint()
	if not holder:IsShown() then return end
	if showsCrit then PickCrit() end
	for index = 1, shown do
		local line = lines[index]
		Write(line, line, line.stat.Read())
	end
end

local PaintSoon = BUI.Dispatcher.New(Paint)

local function Build()
	if holder then return end
	holder = CreateFrame('Frame', 'BUI_SecondaryStats', UIParent)
	holder:SetFrameStrata('HIGH')
	holder:Hide()
	measure = holder:CreateFontString(nil, 'OVERLAY')
	measure:Hide()
	for index = 1, #DEFAULT_ORDER do lines[index] = holder:CreateFontString(nil, 'OVERLAY') end
	BUI.Dragging.MakeAnchoredAlert(holder, {
		settings = GetDB,
		onRightClick = function() SecondaryStats.SetLocked(true) end,
	})
end

local function FindPrimary()
	local spec = C_SpecializationInfo.GetSpecialization()
	primaryStat = spec and select(6, C_SpecializationInfo.GetSpecializationInfo(spec))
end

local function IsListed(id)
	return GetDB().stats[id].shown and (id ~= 'primary' or primaryStat ~= nil)
end

-- gives back how wide it gets with big numbers in it
local function StyleLine(line, id)
	local db = GetDB()
	local stat = STATS[id]
	line.stat = stat
	line.mode = stat.plain and 'value' or db.display
	line.format = FORMATS[line.mode]:format(stat.label or PRIMARY_NAMES[primaryStat])
	Pixel.ApplyFont(line, db.fontSize, BUI.GetModuleFont(db))
	line:SetJustifyH(db.align)
	line:SetTextColor(unpack(db.stats[id].color))
	Write(measure, line, stat.plain and SAMPLE.value or SAMPLE.rating, SAMPLE.percent)
	return measure:GetStringWidth()
end

local function Style()
	local db = GetDB()
	FindPrimary()
	Pixel.ApplyFont(measure, db.fontSize, BUI.GetModuleFont(db))
	shown, showsCrit = 0, IsListed('crit')
	local width = 1
	for _, id in ipairs(SecondaryStats.Order()) do
		if IsListed(id) then
			shown = shown + 1
			width = math.max(width, StyleLine(lines[shown], id))
		end
	end

	local step = measure:GetStringHeight() + LINE_GAP
	local edge = EDGES[db.align]
	for index, line in ipairs(lines) do
		line:SetShown(index <= shown)
		line:ClearAllPoints()
		line:SetPoint(edge.point, edge.inset, -PAD - (index - 1) * step)
	end
	holder:SnapSize(width + PAD * 2, math.max(step * shown - LINE_GAP, 1) + PAD * 2)
	BUI.Anchor.ApplyPosition(holder, db)
end

local function Update()
	local wanted = inCombat or not GetDB().combatOnly or SecondaryStats.IsPlacing()
	holder:SetShown(wanted and shown > 0 and not BUI.Visibility.InPetBattle())
	Paint()
end

local function Restyle()
	Style()
	Update()
end

local function OnCombat(event)
	inCombat = event == 'PLAYER_REGEN_DISABLED'
	Update()
end

function SecondaryStats.Disable()
	Events:UnregisterAll(EVENT_KEY)
	if holder then holder:Hide() end
end

function SecondaryStats.Refresh()
	local db = GetDB()
	if not db.enabled then return SecondaryStats.Disable() end

	Build()
	inCombat = InCombatLockdown()
	for _, event in ipairs(STAT_EVENTS) do Events:Register(event, EVENT_KEY, PaintSoon) end
	for _, event in ipairs(PLAYER_EVENTS) do Events:RegisterUnit(event, 'player', EVENT_KEY, PaintSoon) end
	Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', EVENT_KEY, Restyle)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, Restyle)
	Events:Register('PLAYER_REGEN_DISABLED', EVENT_KEY, OnCombat)
	Events:Register('PLAYER_REGEN_ENABLED', EVENT_KEY, OnCombat)
	BUI.Dragging.SetLocked(holder, db.locked)
	Restyle()
end

Auras.Add('secondaryStats', SecondaryStats, { settings = 'secondaryStats' })

BUI.Visibility.OnPetBattle(EVENT_KEY, function()
	if GetDB().enabled and holder then Update() end
end)
BUI.Anchor.Follow('Auras.SecondaryStats', function() return GetDB().enabled and holder end, GetDB)
