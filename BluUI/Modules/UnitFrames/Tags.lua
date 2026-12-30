local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local Pixel = BUI.Pixel
local Tools = BUI.Tools
local Range = BUI.Range
local Hex = BUI.Hex
local IsSecret = Tools.IsSecretValue
local Tags = BUI.oUF.Tags
local sharedMedia = LibStub('LibSharedMedia-3.0')

local AbbreviateNumbers = AbbreviateNumbers
local UnitHealth = UnitHealth
local UnitHealthMax = UnitHealthMax
local UnitHealthPercent = UnitHealthPercent
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitName = UnitName
local UnitPower = UnitPower
local UnitPowerMax = UnitPowerMax
local UnitPowerPercent = UnitPowerPercent

local MANA = Enum.PowerType.Mana
local SCALE_TO_100 = CurveConstants.ScaleTo100
local COMBAT_ICON = '|TInterface\\AddOns\\BluUI\\Media\\Textures\\combat:14:14|t'
local ROLE_ICON = '|TInterface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES:14:14:0:0:64:64:%s|t'
local TICK_SECONDS = 0.1
local MIXED_RANGE_SECONDS = 0.25
local SHORT_NAME_LENGTH = 10
local SAMPLE = {
	name = 'Bluetempest', color = '|cffaad372', target = 'Ragnaros', targetColor = '|cffc79c6e',
	health = 5000000, power = 100, powerColor = '|cff4d85e6', mana = 80.4, absorb = 60000000, healAbsorb = 12000000, incomingHeal = 25000000,
}

UnitFrames.TAG_FIELDS = { 'Name', 'HealthText', 'PowerText', 'LevelText', 'StatusText' }

local HEALTH = 'UNIT_HEALTH UNIT_MAXHEALTH UNIT_CONNECTION'
local POWER = 'UNIT_POWER_FREQUENT UNIT_MAXPOWER UNIT_DISPLAYPOWER'
local MAX_POWER = 'UNIT_MAXPOWER UNIT_DISPLAYPOWER'
local NAME = 'UNIT_NAME_UPDATE'
local ROLE = 'PLAYER_ROLES_ASSIGNED GROUP_ROSTER_UPDATE'

local samples = {}

-- sample is what the previews show, text or a function of the fake health and power
local function AddTag(tag, events, Read, sample)
	Tags.Methods['bui:' .. tag] = Read
	Tags.Events['bui:' .. tag] = events
	samples[tag] = sample
end
-- [classpower] is added by the power bars, they know what your class has
UnitFrames.AddTag = AddTag

-- 1234567 as 1.23M instead of 1M
local decimalNumbers = { breakpointData = {} }
for index, row in ipairs({
	{ 1e12, 'T', 1e10, 100 },
	{ 1e11, 'B', 1e8, 10 },
	{ 1e10, 'B', 1e8, 10 },
	{ 1e9, 'B', 1e7, 100 },
	{ 1e8, 'M', 1e5, 10 },
	{ 1e7, 'M', 1e5, 10 },
	{ 1e6, 'M', 1e4, 100 },
	{ 1e5, 'K', 100, 10 },
	{ 1e4, 'K', 100, 10 },
	{ 1e3, 'K', 10, 100 },
}) do
	decimalNumbers.breakpointData[index] = {
		breakpoint = row[1],
		abbreviation = row[2],
		significandDivisor = row[3],
		fractionDivisor = row[4],
		abbreviationIsGlobal = false,
	}
end

local useDecimals = false

function UnitFrames.RefreshAbbreviationSetting()
	useDecimals = BUI.GetDB().general.showDecimalAbbreviations
end

local function Abbreviate(number)
	if useDecimals then return AbbreviateNumbers(number, decimalNumbers) end
	return AbbreviateNumbers(number)
end

local function ShortOrBlank(number)
	return Tools.BlankAtZero(number, Abbreviate(number))
end

-- the plain number and its :short version, saysDead swaps the number for "Dead"
local function AddNumberTag(tag, events, Read, sample, saysDead)
	AddTag(tag, events, function(unit)
		if saysDead and UnitIsDeadOrGhost(unit) then return 'Dead' end
		return Read(unit)
	end, function(...) return ('%d'):format(math.round(sample(...))) end)

	AddTag(tag .. ':short', events, function(unit)
		if saysDead and UnitIsDeadOrGhost(unit) then return 'Dead' end
		return Abbreviate(Read(unit))
	end, function(...) return Abbreviate(math.round(sample(...))) end)
end

local function SampleHealth(health) return health * SAMPLE.health end
local function SampleMissing(health) return (100 - health) * SAMPLE.health end

AddNumberTag('maxhp', 'UNIT_MAXHEALTH', function(unit) return UnitHealthMax(unit) end, function() return 100 * SAMPLE.health end)
AddNumberTag('pp', POWER, function(unit) return UnitPower(unit) end, function(_, power) return power * SAMPLE.power end)
AddNumberTag('maxpp', MAX_POWER, function(unit) return UnitPowerMax(unit) end, function() return 100 * SAMPLE.power end)
AddNumberTag('mana', POWER, function(unit) return UnitPower(unit, MANA) end, function() return SAMPLE.mana * SAMPLE.power end)
AddNumberTag('maxmana', 'UNIT_MAXPOWER', function(unit) return UnitPowerMax(unit, MANA) end, function() return 100 * SAMPLE.power end)

AddNumberTag('hp', HEALTH, function(unit) return UnitHealth(unit) end, SampleHealth, true)
AddTag('missinghp', HEALTH, function(unit) return C_StringUtil.TruncateWhenZero(UnitHealthMissing(unit)) end, function(health) return ('%d'):format(SampleMissing(health)) end)
AddTag('missinghp:short', HEALTH, function(unit) return ShortOrBlank(UnitHealthMissing(unit)) end, function(health) return Abbreviate(SampleMissing(health)) end)
AddTag('absorbs', 'UNIT_ABSORB_AMOUNT_CHANGED', function(unit) return ShortOrBlank(UnitGetTotalAbsorbs(unit)) end, function() return Abbreviate(SAMPLE.absorb) end)
AddTag('healabsorbs', 'UNIT_HEAL_ABSORB_AMOUNT_CHANGED', function(unit) return ShortOrBlank(UnitGetTotalHealAbsorbs(unit)) end, function() return Abbreviate(SAMPLE.healAbsorb) end)
-- nothing comes back for some units, the game guards it the same way on its own frames
AddTag('incomingheals', 'UNIT_HEAL_PREDICTION', function(unit) return ShortOrBlank(UnitGetIncomingHeals(unit) or 0) end, function() return Abbreviate(SAMPLE.incomingHeal) end)

-- [perhp], or [perhp:1] for 84.3. people type any number
local PERCENTS = {
	perhp = { events = HEALTH, Read = function(unit) return UnitHealthPercent(unit, true, SCALE_TO_100) end, Sample = function(health) return health end },
	perpp = { events = POWER, Read = function(unit) return UnitPowerPercent(unit, nil, true, SCALE_TO_100) end, Sample = function(_, power) return power end },
	permana = { events = POWER, Read = function(unit) return UnitPowerPercent(unit, MANA, true, SCALE_TO_100) end, Sample = function() return SAMPLE.mana end },
}

local function AddPercentTag(tag, percent, decimals)
	-- %d and not %.0f, or 19.6% says 20 when you can execute already
	local pattern = decimals and '%.' .. decimals .. 'f' or '%d'
	AddTag(tag, percent.events, function(unit) return pattern:format(percent.Read(unit)) end, function(...) return pattern:format(percent.Sample(...)) end)
end

for tag, percent in pairs(PERCENTS) do AddPercentTag(tag, percent) end

AddTag('powertype', 'UNIT_DISPLAYPOWER', function(unit)
	local _, token = UnitPowerType(unit)
	return token and (_G[token] or token) or ''
end, 'Mana')

AddTag('name', NAME, function(unit) return UnitName(unit) or '' end, SAMPLE.name)
AddTag('level', 'UNIT_LEVEL PLAYER_LEVEL_UP', function(unit)
	local level = UnitLevel(unit)
	return level == -1 and '??' or level
end, '90')
AddTag('class', NAME, function(unit) return select(2, UnitClass(unit)) or '' end, 'HUNTER')
AddTag('classname', NAME, function(unit) return UnitClass(unit) or '' end, 'Hunter')
AddTag('race', NAME, function(unit) return UnitRace(unit) or '' end, 'Night Elf')
AddTag('creature', NAME, function(unit) return UnitCreatureFamily(unit) or UnitCreatureType(unit) or '' end, 'Cat')
AddTag('creaturefamily', NAME, function(unit) return UnitCreatureFamily(unit) or '' end, 'Cat')
AddTag('creaturetype', NAME, function(unit) return UnitCreatureType(unit) or '' end, 'Beast')
-- monsters don't come from a realm
AddTag('server', NAME, function(unit)
	if not UnitIsPlayer(unit) then return '' end
	return select(2, UnitName(unit)) or GetRealmName()
end, 'Tarren Mill')

local CLASSIFICATIONS = { worldboss = 'Boss', rareelite = 'Rare+', elite = '+', rare = 'Rare' }
AddTag('classification', 'UNIT_CLASSIFICATION_CHANGED', function(unit) return CLASSIFICATIONS[UnitClassification(unit)] or '' end, '')

AddTag('title', NAME, function(unit)
	local titled, name = UnitPVPName(unit), UnitName(unit)
	if IsSecret(titled) or IsSecret(name) or not titled or not name or titled == name then return '' end
	return (titled:gsub(name, ''):gsub('^%s+', ''):gsub('%s+$', ''):gsub(',%s*$', ''))
end, 'the Exalted')

AddTag('itemlevel', 'INSPECT_READY PLAYER_AVG_ITEM_LEVEL_UPDATE UNIT_NAME_UPDATE', function(unit)
	local itemLevel = unit == 'player' and select(2, GetAverageItemLevel()) or C_PaperDollInfo.GetInspectItemLevel(unit)
	return itemLevel > 0 and ('%d'):format(itemLevel) or ''
end, '320')

AddTag('spec', 'PLAYER_SPECIALIZATION_CHANGED UNIT_NAME_UPDATE', function(unit)
	if unit == 'player' then
		local index = C_SpecializationInfo.GetSpecialization()
		return index and select(2, C_SpecializationInfo.GetSpecializationInfo(index)) or ''
	end
	local specID = C_SpecializationInfo.GetInspectSpecialization(unit)
	if IsSecret(specID) or specID <= 0 then return '' end
	return select(2, GetSpecializationInfoByID(specID)) or ''
end, 'Marksmanship')

AddTag('difficulty', 'PLAYER_DIFFICULTY_CHANGED ZONE_CHANGED_NEW_AREA', function()
	local difficultyID = select(3, GetInstanceInfo())
	return difficultyID ~= 0 and GetDifficultyInfo(difficultyID) or ''
end, 'Mythic')

local ROLES = {
	TANK = { text = 'Tank', icon = ROLE_ICON:format('0:19:22:41') },
	HEALER = { text = 'Healer', icon = ROLE_ICON:format('20:39:1:20') },
	DAMAGER = { text = 'DPS', icon = ROLE_ICON:format('20:39:22:41') },
}

local function RolePart(part)
	return function(unit)
		local role = ROLES[UnitGroupRolesAssigned(unit)]
		return role and role[part] or ''
	end
end

AddTag('role', ROLE, RolePart('icon'), ROLES.DAMAGER.icon)
AddTag('role:text', ROLE, RolePart('text'), ROLES.DAMAGER.text)

AddTag('threat', 'UNIT_THREAT_LIST_UPDATE UNIT_THREAT_SITUATION_UPDATE PLAYER_TARGET_CHANGED', function()
	if not UnitExists('target') then return '' end
	local percent = select(3, UnitDetailedThreatSituation('player', 'target'))
	if IsSecret(percent) or not percent then return '' end
	return ('%d%%'):format(percent)
end, '42%')
AddTag('range', 'PLAYER_TARGET_CHANGED PLAYER_FOCUS_CHANGED', function(unit) return Range.DisplayText(unit) end, '|cff2bff6225-30|r')
AddTag('combat', 'UNIT_FLAGS PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED', function(unit) return UnitAffectingCombat(unit) and COMBAT_ICON or '' end, COMBAT_ICON)

function UnitFrames.StatusText(status)
	local color = UnitFrames.GetSettings().statusColors[status]
	return '|cff' .. Hex(color[1], color[2], color[3]) .. status:upper() .. '|r'
end

local function DeadText(unit)
	if UnitIsGhost(unit) then return UnitFrames.StatusText('Ghost') end
	return UnitIsDead(unit) and UnitFrames.StatusText('Dead') or ''
end

local function OfflineText(unit)
	return UnitIsConnected(unit) and '' or UnitFrames.StatusText('Offline')
end

AddTag('status', 'UNIT_CONNECTION', function(unit) return UnitIsConnected(unit) and DeadText(unit) or OfflineText(unit) end, '')
AddTag('dead', nil, DeadText, '')
AddTag('offline', 'UNIT_CONNECTION', OfflineText, '')
AddTag('afk', 'PLAYER_FLAGS_CHANGED', function(unit) return UnitIsAFK(unit) and UnitFrames.StatusText('AFK') or '' end, '')
AddTag('dnd', 'PLAYER_FLAGS_CHANGED', function(unit) return UnitIsDND(unit) and UnitFrames.StatusText('DND') or '' end, '')

-- the library does these, we only fake them in previews
local FROM_LIBRARY = {
	group = '3', powercolor = SAMPLE.powerColor, missingpp = '3960', smartlevel = '90+', shortclassification = 'R+',
	leader = 'L', pvp = 'PvP', sex = 'Female', threatcolor = '|cffff9900',
}

-- targettarget uses the target's name colors, a vehicle uses yours
local function NameColorSettings(unit)
	local owner = unit:gsub('target$', ''):gsub('%d+$', '')
	if owner == '' then owner = 'target' end
	return UnitFrames.GetUnitSettings(owner) or UnitFrames.GetUnitSettings('player')
end

-- class color for players, the rest by what they think of you
local function UnitColor(unit, colorSettings)
	if UnitIsPlayer(unit) then return Tools.GetUnitClassColor(unit) end
	local reaction = UnitReaction(unit, 'player')
	if reaction then return UnitFrames.ReactionColor(colorSettings, reaction) end
end

-- for whatever you put behind it
AddTag('classcolor', NAME .. ' UNIT_FACTION', function(unit)
	local red, green, blue = UnitColor(unit, NameColorSettings(unit))
	return red and '|cff' .. Hex(red, green, blue) or ''
end, SAMPLE.color)

-- red when nearly dead, yellow at half, green when full
local healthColors = C_CurveUtil.CreateColorCurve()
healthColors:AddPoint(0, CreateColor(1, 0.2, 0.2))
healthColors:AddPoint(0.5, CreateColor(1, 0.9, 0.2))
healthColors:AddPoint(1, CreateColor(0.3, 1, 0.3))

local function ColorCode(color) return '|c' .. C_ColorUtil.GenerateTextColorCode(color) end

AddTag('healthcolor', HEALTH, function(unit) return ColorCode(UnitHealthPercent(unit, true, healthColors)) end, function(health) return ColorCode(healthColors:Evaluate(health / 100)) end)

-- the way the game colors a level, only for what you can attack
AddTag('levelcolor', 'UNIT_LEVEL PLAYER_LEVEL_UP UNIT_FACTION', function(unit)
	if not UnitCanAttack('player', unit) then return '' end
	local level = UnitEffectiveLevel(unit)
	return ColorCode(GetCreatureDifficultyColor(level > 0 and level or math.huge))
end, '|cffffd100')

local function ColoredTargetName(unit, limit)
	local target = unit .. 'target'
	local name = UnitName(target)
	if not IsSecret(name) and (not name or name == '') then return end
	if limit then name = Tools.TruncateName(name, limit) end

	local red, green, blue = UnitColor(target, NameColorSettings(unit))
	if not red then return name end
	return C_StringUtil.WrapString(name, '|cff' .. Hex(red, green, blue), '|r')
end

AddTag('target', 'UNIT_TARGET UNIT_NAME_UPDATE', function(unit) return ColoredTargetName(unit) or '' end, SAMPLE.targetColor .. SAMPLE.target .. '|r')

-- [name:short5], people type any number
local function AddShortNameTag(tag, limit)
	AddTag(tag, NAME, function(unit)
		local name = UnitName(unit)
		return name and Tools.TruncateName(name, limit) or ''
	end, Tools.TruncateName(SAMPLE.name, limit))
end

-- [name5:target8>], both numbers and the arrow are optional
local function AddNameAndTargetTag(tag, nameLimit, targetLimit, separator)
	local pair = '%s |cFFFFFFFF' .. (separator ~= '' and separator or '>'):gsub('%%', '%%%%') .. '|r %s'
	local function Cut(name, limit) return limit and Tools.TruncateName(name, limit) or name end

	AddTag(tag, 'UNIT_TARGET UNIT_NAME_UPDATE', function(unit)
		local name = Cut(UnitName(unit) or '', nameLimit)
		local target = ColoredTargetName(unit, targetLimit)
		if not target then return name end
		return pair:format(name, target)
	end, pair:format(Cut(SAMPLE.name, nameLimit), SAMPLE.targetColor .. Cut(SAMPLE.target, targetLimit) .. '|r'))
end

local function KnowsTag(tag)
	if samples[tag] then return true end
	local shortLength = tag:match('^name:short(%d*)$')
	if shortLength then
		AddShortNameTag(tag, tonumber(shortLength) or SHORT_NAME_LENGTH)
		return true
	end
	local percent, decimals = tag:match('^(per%a+):(%d)$')
	if PERCENTS[percent] then
		AddPercentTag(tag, PERCENTS[percent], decimals)
		return true
	end
	local nameLimit, targetLimit, separator = tag:match('^name(%d*):target(%d*)(.*)$')
	if not nameLimit then return false end
	AddNameAndTargetTag(tag, tonumber(nameLimit), tonumber(targetLimit), separator)
	return true
end

local function ReadSample(tag, health, power)
	if not KnowsTag(tag) then return FROM_LIBRARY[tag] end
	local sample = samples[tag]
	if type(sample) == 'function' then return sample(health, power) end
	return sample
end

function UnitFrames.ParsePreviewTags(format, health, power)
	return (format:gsub('%[(.-)%]', function(tag) return ReadSample(tag, health, power) end))
end

for _, event in ipairs({ 'INSPECT_READY', 'PLAYER_AVG_ITEM_LEVEL_UPDATE', 'PLAYER_DIFFICULTY_CHANGED', 'ZONE_CHANGED_NEW_AREA', 'PLAYER_ROLES_ASSIGNED', 'UPDATE_SHAPESHIFT_FORM' }) do
	Tags.SharedEvents[event] = true
end
Tags.SharedEvents.UNIT_THREAT_LIST_UPDATE = 'target'

-- no event fires for these, so we tick them ourselves
local tagged = {}
local ticking = { resting = {}, combattime = {}, afktime = {} }

local function CollectTicking()
	for name, list in pairs(ticking) do
		wipe(list)
		for fontString, frame in pairs(tagged) do
			-- anybody can be away, the other two are only about you
			local isLive = fontString.UpdateTag and (name == 'afktime' or frame.unitType == 'player')
			if isLive and fontString.tagText:find(name, 1, true) then list[#list + 1] = fontString end
		end
	end
end

local function UpdateTicking(name)
	for _, fontString in ipairs(ticking[name]) do
		if fontString.UpdateTag and fontString:IsVisible() then fontString:UpdateTag() end
	end
end

-- the zzz, one letter lights up after the other
local RESTING_STEPS = {
	{ 1, 0.5, 0.3 }, { 0.8, 0.7, 0.3 }, { 0.55, 1, 0.37 },
	{ 0.4, 0.8, 0.55 }, { 0.3, 0.55, 1 }, { 0.3, 0.4, 0.8 },
	{ 0.3, 0.3, 0.55 }, { 0.3, 0.3, 0.37 }, { 0.37, 0.3, 0.3 },
	{ 0.55, 0.3, 0.3 }, { 0.75, 0.37, 0.3 }, { 0.9, 0.4, 0.3 },
}
local resting = { texts = {}, step = 1 }

local function BuildRestingTexts(red, green, blue)
	for index, step in ipairs(RESTING_STEPS) do
		local text = ''
		for letter, brightness in ipairs(step) do
			text = text .. '|cff' .. Hex(red * brightness, green * brightness, blue * brightness) .. (letter == 1 and 'Z' or 'z') .. '|r'
		end
		resting.texts[index] = text
	end
end

BuildRestingTexts(1, 1, 1)

AddTag('resting', 'PLAYER_UPDATE_RESTING', function(unit)
	if unit ~= 'player' and unit ~= 'vehicle' then return '' end
	return IsResting() and resting.texts[resting.step] or ''
end, function() return resting.texts[1] end)

local function NextRestingStep()
	resting.step = resting.step % #RESTING_STEPS + 1
	UpdateTicking('resting')
end

local function StopResting()
	if not resting.ticker then return end
	resting.ticker:Cancel()
	resting.ticker = nil
	UpdateTicking('resting')
end

local function CheckResting()
	CollectTicking()
	if not IsResting() or InCombatLockdown() or UnitAffectingCombat('player') or #ticking.resting == 0 then
		StopResting()
	elseif not resting.ticker then
		resting.step = 1
		resting.ticker = C_Timer.NewTicker(TICK_SECONDS, NextRestingStep)
	end
end

for _, event in ipairs({ 'PLAYER_UPDATE_RESTING', 'PLAYER_ENTERING_WORLD', 'PLAYER_REGEN_DISABLED', 'PLAYER_REGEN_ENABLED' }) do
	BUI.Events:Register(event, 'UF.Tags.Resting', CheckResting)
end

-- keeps counting while you're dead and the group is still at it
local combat = { text = '' }

AddTag('combattime', 'PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED', function() return combat.text end, '01:23.4')

local function UpdateCombatTime()
	local seconds = GetTime() - combat.start
	combat.text = ('%02d:%02d.%d'):format(math.floor(seconds / 60), math.floor(seconds % 60), math.floor(seconds * 10 % 10))
	UpdateTicking('combattime')
end

local function StopWatchingGroup()
	if not combat.watchingGroup then return end
	combat.watchingGroup = false
	BUI.Events:UnregisterAll('UF.Tags.GroupCombat')
end

local function StartCombatTime()
	StopWatchingGroup()
	if combat.ticker then return end
	CollectTicking()
	if #ticking.combattime == 0 then return end
	combat.start = GetTime()
	UpdateCombatTime()
	combat.ticker = C_Timer.NewTicker(TICK_SECONDS, UpdateCombatTime)
end

local function StopCombatTime()
	StopWatchingGroup()
	if not combat.ticker then return end
	combat.ticker:Cancel()
	combat.ticker = nil
	combat.text = ''
	CollectTicking()
	UpdateTicking('combattime')
end

local CheckGroupCombat = BUI.Dispatcher.New(function()
	if UnitAffectingCombat('player') then
		StopWatchingGroup()
	elseif not Tools.IsGroupInCombat() then
		StopCombatTime()
	end
end)

local function WatchGroupUnits()
	BUI.Events:RegisterUnit('UNIT_FLAGS', Tools.GroupWatchUnits(), 'UF.Tags.GroupCombat', CheckGroupCombat)
	CheckGroupCombat()
end

local function OnLeftCombat()
	if not combat.ticker or not IsInGroup() or not Tools.IsGroupInCombat() then
		StopCombatTime()
	elseif not combat.watchingGroup then
		combat.watchingGroup = true
		BUI.Events:Register('PLAYER_DEAD', 'UF.Tags.GroupCombat', CheckGroupCombat)
		BUI.Events:Register('GROUP_ROSTER_UPDATE', 'UF.Tags.GroupCombat', WatchGroupUnits)
		WatchGroupUnits()
	end
end

BUI.Events:Register('PLAYER_REGEN_DISABLED', 'UF.Tags.CombatTime', StartCombatTime)
BUI.Events:Register('PLAYER_REGEN_ENABLED', 'UF.Tags.CombatTime', OnLeftCombat)
BUI.Events:Register('PLAYER_ENTERING_WORLD', 'UF.Tags.CombatTime', function()
	if UnitAffectingCombat('player') then StartCombatTime() else OnLeftCombat() end
end)

-- the game doesn't say since when, so it counts from the moment we saw it
local away = { since = {} }

local function TickAway()
	away.isAnyone = false
	CollectTicking()
	UpdateTicking('afktime')
	if away.isAnyone then return end
	away.ticker:Cancel()
	away.ticker = nil
end

AddTag('afktime', 'PLAYER_FLAGS_CHANGED', function(unit)
	local guid = UnitGUID(unit)
	if IsSecret(guid) or not guid then return '' end
	if not UnitIsAFK(unit) then
		away.since[guid] = nil
		return ''
	end

	away.since[guid] = away.since[guid] or GetTime()
	away.isAnyone = true
	away.ticker = away.ticker or C_Timer.NewTicker(1, TickAway)
	local seconds = GetTime() - away.since[guid]
	return ('%d:%02d'):format(math.floor(seconds / 60), math.floor(seconds % 60))
end, '2:31')

function UnitFrames.ResolveTextFormat(unitSettings, key)
	local value = unitSettings[key]
	if value and value ~= '' then return value end
	return UnitFrames.GetSettings()[key]
end

-- range has no events either. alone it can take its time, next to health it can't
local function RangeInterval(text)
	if not text:find('[bui:range]', 1, true) then return end
	local others = text:gsub('%[bui:range%]', '')
	return others:find('[', 1, true) and MIXED_RANGE_SECONDS or Range.POLL_SECONDS
end

local function ApplyTag(frame, fontString, format)
	-- tags we don't know are left for the library, it has its own
	local text = format:gsub('%[(.-)%]', function(tag)
		if KnowsTag(tag) then return '[bui:' .. tag .. ']' end
	end)
	fontString.tagText = text
	fontString.frequentUpdates = RangeInterval(text)
	tagged[fontString] = frame
	frame:Tag(fontString, text)
end

local function CustomFont(entry)
	if not entry.font or entry.font == BUI.C.GLOBAL_OPTION then return UnitFrames.GetFont() end
	return sharedMedia:Fetch('font', entry.font, true) or UnitFrames.GetFont()
end

local function StyleCustomTag(fontString, entry, overlay)
	local point, color = entry.point, entry.color
	Pixel.ApplyFont(fontString, entry.fontSize, CustomFont(entry))
	fontString:SetDrawLayer(entry.drawLayer, entry.drawSubLevel)
	fontString:ClearAllPoints()
	fontString:SetPoint(point, overlay, point, entry.x, entry.y)
	fontString:SetJustifyH(point:match('LEFT') or point:match('RIGHT') or 'CENTER')
	fontString:SetTextColor(color[1], color[2], color[3], color[4] or 1)
	fontString:SetWordWrap(false)
	fontString:SetNonSpaceWrap(false)
	if entry.tag:find('[resting]', 1, true) then BuildRestingTexts(color[1], color[2], color[3]) end
end

function UnitFrames.ApplyCustomTags(frame)
	frame.customTags = frame.customTags or {}
	for _, fontString in pairs(frame.customTags) do
		frame:Untag(fontString)
		fontString:Hide()
	end

	for index, entry in ipairs(UnitFrames.GetUnitSettings(frame.unitType).customTags) do
		if entry.tag and entry.tag ~= '' and entry.enabled ~= false then
			local fontString = frame.customTags[index] or frame.TextOverlay:CreateFontString(nil, 'OVERLAY')
			frame.customTags[index] = fontString
			StyleCustomTag(fontString, entry, frame.TextOverlay)
			ApplyTag(frame, fontString, entry.tag)
			fontString:Show()
		end
	end
end

function UnitFrames.TagFontStrings(frame)
	local settings, unitSettings = UnitFrames.GetSettings(), UnitFrames.GetUnitSettings(frame.unitType)
	for _, key in ipairs(UnitFrames.TAG_FIELDS) do frame:Untag(frame[key]) end

	-- only you and your pet get a custom name box
	if unitSettings.customName and unitSettings.customName ~= '' then
		frame.Name:SetText(unitSettings.customName)
	else
		ApplyTag(frame, frame.Name, UnitFrames.ResolveTextFormat(unitSettings, 'nameFormat'))
	end
	ApplyTag(frame, frame.HealthText, UnitFrames.ResolveTextFormat(unitSettings, 'healthFormat'))
	ApplyTag(frame, frame.PowerText, UnitFrames.ResolveTextFormat(unitSettings, 'powerFormat'))
	ApplyTag(frame, frame.StatusText, UnitFrames.ResolveTextFormat(unitSettings, 'statusFormat'))
	ApplyTag(frame, frame.LevelText, settings.levelFormat)
	UnitFrames.ApplyCustomTags(frame)

	-- maybe that was a new zzz tag
	if frame.unitType == 'player' then CheckResting() end
end
