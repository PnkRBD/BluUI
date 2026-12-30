local _, BUI = ...

local Secondary = {}
BUI.Power.Secondary = Secondary

local Anchor = BUI.Anchor
local ClassPowers = BUI.ClassPowers
local Events = BUI.Events
local Pixel = BUI.Pixel
local Scheduler = BUI.Scheduler
local Shared = BUI.Power.Shared
local Tools = BUI.Tools
local SafeNum = Tools.SafeNum

local EVENT_KEY = 'SecondaryPower'
local FORM_KEY = 'SecondaryPowerForms'
local RUNE_TICK = 0.05
local DESTRUCTION = 267

local PowerType = Enum.PowerType
local _, playerClass = UnitClass('player')

local frame, text
-- one box per point, and one big bar for things like mana and stagger
local segments = {}
local wideBar
-- the resource on screen
local active
local previewID
-- set by Style
local anchorWidth, styledMax, lowPowerCurve, lowTextCurve
local fillAlpha = 1
-- what's on screen now, nil makes the next event repaint
local shownPower, shownMax
local Style

local function GetDB() return BUI.Power.GetSecondaryDB() end
local function Setting(resource, name) return GetDB()[resource.prefix .. name] end
local function SettingColor(resource, name) return Shared.ReadColor(GetDB(), resource.prefix .. name) end
local function IsStacked() return BUI.Power.Container.HasMember('secondary') end

local stagger = { value = 0, max = 1, percent = 0 }

local function ReadStagger()
	local value = UnitStagger('player') or 0
	if Tools.IsSecretValue(value) then return end
	stagger.value = value
	stagger.max = math.max(UnitHealthMax('player'), 1)
	stagger.percent = value / stagger.max * 100
end

local function StaggerColor()
	ReadStagger()
	local grade = stagger.percent >= 60 and 'Heavy' or stagger.percent >= 30 and 'Moderate' or 'Light'
	return Shared.ReadColor(GetDB(), 'stagger' .. grade .. 'Color')
end

-- sorted so the next one to come up is always on the left
local runes = {}
for index = 1, 6 do runes[index] = { ends = 0, duration = 0 } end
local isRecharging = false

local function ReadRunes()
	isRecharging = false
	for index, rune in ipairs(runes) do
		local start, duration, isReady = GetRuneCooldown(index)
		if isReady or not start then
			rune.ends = 0
		else
			rune.ends, rune.duration = start + duration, duration
			isRecharging = true
		end
	end
	table.sort(runes, function(left, right) return left.ends < right.ends end)
end

local function CountRunes()
	local ready = 0
	for index = 1, 6 do
		local _, _, isReady = GetRuneCooldown(index)
		if isReady then ready = ready + 1 end
	end
	return ready, 6
end

local function MaelstromStacks()
	return Tools.GetAuraStacks(344179) or 0, 10
end

local function IcicleStacks()
	return Tools.GetAuraStacks(205473) or 0, C_Spell.GetSpellMaxCumulativeAuraApplications(205473) or 5
end

-- one of two buffs, whichever is up
local function DevourerFragments()
	local stacks = Tools.GetAuraStacks(1225789) or 0
	if stacks == 0 then stacks = Tools.GetAuraStacks(1227702) or 0 end
	return stacks, C_SpellBook.IsSpellKnown(1247534) and 35 or 50
end

local function Always() return true end

-- mode     point is one box each, bar is one long one
-- prefix   what its settings start with
-- specs    leave it out when the whole class has it
-- secret   we're not allowed to do math on the value
local RESOURCES = {
	{ id = 'runes', label = 'Runes', classes = { 'DEATHKNIGHT' }, mode = 'point', prefix = 'rune', max = 6, getValue = CountRunes },
	{
		id = 'combo', label = 'Combo Points', classes = { 'ROGUE', 'DRUID' }, mode = 'point', prefix = 'combo', max = 7, power = PowerType.ComboPoints,
		check = function() return playerClass == 'ROGUE' or ClassPowers.IsInCatForm() end,
	},
	{ id = 'holy', label = 'Holy Power', classes = { 'PALADIN' }, mode = 'point', prefix = 'holy', max = 5, power = PowerType.HolyPower },
	{ id = 'arcane', label = 'Arcane Charges', classes = { 'MAGE' }, specs = { 62 }, mode = 'point', prefix = 'arcane', max = 4, power = PowerType.ArcaneCharges },
	{ id = 'shard', label = 'Soul Shards', classes = { 'WARLOCK' }, mode = 'point', prefix = 'shard', max = 5, power = PowerType.SoulShards },
	{ id = 'essence', label = 'Essence', classes = { 'EVOKER' }, mode = 'point', prefix = 'essence', max = 6, power = PowerType.Essence },
	{ id = 'chi', label = 'Chi', classes = { 'MONK' }, specs = { 269 }, mode = 'point', prefix = 'chi', max = 6, power = PowerType.Chi },
	{ id = 'mwStacks', label = 'Maelstrom Weapon', classes = { 'SHAMAN' }, specs = { 263 }, mode = 'point', prefix = 'mwStacks', max = 10, getValue = MaelstromStacks },
	{ id = 'icicles', label = 'Icicles', classes = { 'MAGE' }, specs = { 64 }, mode = 'point', prefix = 'icicles', max = 5, getValue = IcicleStacks },
	-- shadow, elemental and balance, their main bar shows something else
	{ id = 'casterMana', label = 'Mana', classes = { 'PRIEST', 'SHAMAN', 'DRUID' }, specs = { 258, 262, 102 }, mode = 'bar', prefix = 'casterMana', power = PowerType.Mana },
	{
		id = 'stagger', label = 'Stagger', classes = { 'MONK' }, specs = { 268 }, mode = 'bar', prefix = 'stagger', getColor = StaggerColor,
		getValue = function()
			ReadStagger()
			return stagger.value, stagger.max, stagger.percent
		end,
	},
	{ id = 'soulFrags', label = 'Soul Fragments', classes = { 'DEMONHUNTER' }, specs = { 1480 }, mode = 'bar', prefix = 'soulFrags', getValue = DevourerFragments },
	{
		id = 'vengeanceFrags', label = 'Soul Fragments', classes = { 'DEMONHUNTER' }, specs = { 581 }, mode = 'point', prefix = 'vengeanceFrags', max = 6, secret = true,
		getValue = function() return C_Spell.GetSpellCastCount(228477), 6 end,
	},
}
-- when you pick a power type yourself
local override = { id = 'override', label = 'Override', mode = 'bar', prefix = 'override', check = Always }

local classResources = {}
for _, resource in ipairs(RESOURCES) do
	if tContains(resource.classes, playerClass) then
		local specs = resource.specs
		resource.check = resource.check or (specs and function() return tContains(specs, ClassPowers.GetSpecID()) end) or Always
		classResources[#classResources + 1] = resource
	end
end

function Secondary.GetConfigsForClass() return classResources end
function Secondary.ClassHasSecondary() return classResources[1] ~= nil end

local function FindResource(id)
	for _, resource in ipairs(classResources) do
		if resource.id == id then return resource end
	end
end

local function PickedSource()
	local source = GetDB().source
	if type(source) ~= 'number' then return nil end
	override.power = source
	return override
end

function Secondary.GetActiveConfig()
	local picked = PickedSource()
	if picked then return picked end
	for _, resource in ipairs(classResources) do
		if resource.check() then return resource end
	end
end

function Secondary.GetDisplayConfig()
	local settings = GetDB()
	if settings.source == 'none' then return nil end
	local picked = PickedSource()
	if picked then return picked end
	local formPick = ClassPowers.FormPick(settings.formOverrides)
	if formPick then return FindResource(formPick) end
	return previewID and FindResource(previewID) or Secondary.GetActiveConfig()
end

function Secondary.HasSecondary()
	return BUI.IsModuleEnabled('power') and Secondary.GetDisplayConfig() ~= nil
end

function Secondary.GetResourceColor(resource)
	-- runes don't have one, their colors are on the power page
	local key = BUI.Colors.ResourceKey(resource)
	if key then return BUI.Colors.Get(key) end
	return SettingColor(resource, 'Color')
end

function Secondary.GetBarColor(resource)
	if resource.getColor then return resource.getColor() end
	if GetDB().classColorBar then return Tools.GetUnitClassColor('player') end
	return Secondary.GetResourceColor(resource)
end

function Secondary.IsNumber(resource)
	if resource.mode == 'bar' then return not Setting(resource, 'BarMode') end
	return Setting(resource, 'NumberOnly')
end

function Secondary.Spot()
	return Anchor.ModePos(GetDB(), active and Secondary.IsNumber(active))
end

-- looking at it on the settings page without being in the right spec or form
local function IsPreviewing(resource)
	return resource.id == previewID and not resource.check()
end

local function UpdateOpacity()
	frame:SetAlpha(BUI.Visibility.GetContextualOpacity('SecondaryPower') / 100)
end

-- count is how many boxes to show, nil when it's a number or the wide bar
local function ShowPart(count, showWideBar)
	for index, box in ipairs(segments) do box:SetShown(index <= (count or 0)) end
	if wideBar then wideBar:SetShown(showWideBar == true) end
end

local function ReadPower(resource)
	if resource.getValue then return resource.getValue() end
	return UnitPower('player', resource.power), UnitPowerMax('player', resource.power)
end

local function ReadPoints(resource)
	local points, max = ReadPower(resource)
	max = SafeNum(max) or resource.max
	if max == 0 then max = resource.max end
	if resource.secret then return points, max end

	if IsPreviewing(resource) then return math.ceil(max * 0.6), max end
	-- destruction gets its shards in tenths
	if resource.id == 'shard' and ClassPowers.GetSpecID() == DESTRUCTION then
		points = (SafeNum(UnitPower('player', PowerType.SoulShards, true)) or 0) / 10
	end
	return SafeNum(points) or 0, max
end

-- [classpower] only hears what your class can have, a made-up one changes with your auras
local function CountEvents(resource)
	if resource.id == 'runes' then return ' RUNE_POWER_UPDATE' end
	return resource.power and ' UNIT_POWER_FREQUENT' or ' UNIT_AURA'
end

local countEvents = 'PLAYER_SPECIALIZATION_CHANGED' .. (ClassPowers.IsDruid() and ' UPDATE_SHAPESHIFT_FORM' or '')
for _, resource in ipairs(classResources) do
	if resource.mode == 'point' then countEvents = countEvents .. CountEvents(resource) end
end

-- only yours, so only on your own frame. works with the bar turned off too
BUI.UnitFrames.AddTag('classpower', countEvents, function(unit)
	if unit ~= 'player' and unit ~= 'vehicle' then return '' end
	local resource = Secondary.GetActiveConfig()
	if not resource or resource.mode ~= 'point' then return '' end
	return ('%s'):format((ReadPoints(resource)))
end, '3')

local function PaintRuneTime(box, rune)
	local remaining = rune.ends - GetTime()
	box.bar:SetValue(math.clamp(1 - remaining / rune.duration, 0, 1))
	if box.cooldown:IsShown() then box.cooldown:SetFormattedText('%.1f', math.max(0, remaining)) end
end

local function PaintRune(box, rune)
	local isReady = rune.ends == 0
	box.isReady = isReady
	local red, green, blue = SettingColor(active, isReady and 'Color' or 'RechargingColor')
	box.bar:SetStatusBarColor(red, green, blue, fillAlpha)
	box.cooldown:SetShown(not isReady and GetDB().showRuneCooldown)
	if isReady then return box.bar:SetValue(1) end
	PaintRuneTime(box, rune)
end

local function PaintRunes()
	ReadRunes()
	for index, rune in ipairs(runes) do PaintRune(segments[index], rune) end
	Scheduler.SetUpdateEnabled(EVENT_KEY, isRecharging)
end

local function TickRunes()
	ReadRunes()
	for index, rune in ipairs(runes) do
		local box = segments[index]
		if box.isReady ~= (rune.ends == 0) then
			PaintRune(box, rune)
		elseif not box.isReady then
			PaintRuneTime(box, rune)
		end
	end
	if not isRecharging then Scheduler.SetUpdateEnabled(EVENT_KEY, false) end
end

-- each box fills from its own number to the next, so we never have to compare the points
local function PaintPoints(points, max)
	local red, green, blue = Secondary.GetBarColor(active)
	for index = 1, max do
		local bar = segments[index].bar
		bar:SetValue(points)
		bar:SetStatusBarColor(red, green, blue, fillAlpha)
	end
	if active.id ~= 'combo' then return end
	red, green, blue = SettingColor(active, 'ChargedColor')
	for _, index in ipairs(GetUnitChargedPowerPoints('player') or {}) do
		if index <= max then segments[index].bar:SetStatusBarColor(red, green, blue, fillAlpha) end
	end
end

local function ShowCount(points, max, withMax)
	if withMax then return text:SetFormattedText('%s/%s', points, max) end
	text:SetFormattedText('%s', points)
end

local function UpdatePoints()
	local points, max = ReadPoints(active)
	if Secondary.IsNumber(active) then
		ShowPart()
		text:Show()
		return ShowCount(points, max, Setting(active, 'ShowMax'))
	end

	if max ~= styledMax then Style() end
	ShowPart(max)
	if active.id == 'runes' then
		text:Hide()
		return PaintRunes()
	end
	PaintPoints(points, max)
	local showsCount = not Setting(active, 'HideBarText')
	text:SetShown(showsCount)
	if showsCount then ShowCount(points, max, GetDB().barShowMax) end
end

local function PreviewBar(max, percent)
	max = max and max > 0 and max or 100
	local value = math.floor(max * 0.7 + 0.5)
	return value, percent and 25 or value / max * 100
end

-- known is the plain value, nil while the real one is secret
local function ReadBar()
	local value, max, percent = ReadPower(active)
	local known, knownMax = SafeNum(value), SafeNum(max)
	if IsPreviewing(active) then
		known, percent = PreviewBar(knownMax, percent)
	elseif not percent and known and knownMax and knownMax > 0 then
		percent = known / knownMax * 100
	elseif not percent then
		percent = UnitPowerPercent('player', active.power, true, CurveConstants.ScaleTo100)
	end
	return value, known, percent
end

local function ShowBarValue(label, value, known, percent)
	local showsValue = Setting(active, 'ShowValue')
	local percentFormat = Setting(active, 'HidePercentSign') and '%.0f' or '%.0f%%'
	-- mana is a percent, never the amount, the same as on the main bar
	if Setting(active, 'ShowPercent') or active.power == PowerType.Mana then
		if active.id ~= 'stagger' or not showsValue then return label:SetFormattedText(percentFormat, percent) end
		return label:SetFormattedText('%d (' .. percentFormat .. ')', known, percent)
	end
	if not showsValue then return label:SetText('') end
	label:SetFormattedText('%s', known and AbbreviateNumbers(known) or value)
end

local function LowPowerColor(curve)
	return UnitPowerPercent('player', active.power, false, curve):GetRGB()
end

local function UpdateBar()
	local value, known, percent = ReadBar()
	local isNumber = Secondary.IsNumber(active)
	ShowPart(nil, not isNumber)
	text:SetShown(isNumber)
	ShowBarValue(isNumber and text or wideBar.value, value, known, percent)
	if isNumber then return end

	wideBar.bar:SetValue(percent)
	if active.getColor then
		local red, green, blue = active.getColor()
		wideBar.bar:SetStatusBarColor(red, green, blue, fillAlpha)
	elseif lowPowerCurve then
		local red, green, blue = LowPowerColor(lowPowerCurve)
		wideBar.bar:GetStatusBarTexture():SetVertexColor(red, green, blue, fillAlpha)
	end
	if lowTextCurve then wideBar.value:SetTextColor(LowPowerColor(lowTextCurve)) end
end

local function Update()
	-- a late aura update can land after it was turned off
	if not active then return end
	if active.mode == 'point' then UpdatePoints() else UpdateBar() end
end

local function NewSegment(index)
	local box = Shared.NewBar(frame)
	if active.id == 'runes' then
		box.bar:SetMinMaxValues(0, 1)
		box.cooldown = Shared.NewText(box, 20)
	else
		box.bar:SetMinMaxValues(index - 1, index)
	end
	segments[index] = box
	return box
end

local function NumberSize()
	return active.id == 'runes' and GetDB().runeTextSize or GetDB().textSize
end

local function StyleNumber()
	local settings = GetDB()
	local x, y = settings.textOffsetX, settings.textOffsetY
	if active.id == 'runes' then x, y = settings.runeTextOffsetX, settings.runeTextOffsetY end
	if Shared.IsAnchored(settings, true) then x, y = 0, 0 end
	text:ClearAllPoints()
	text:SetPoint('CENTER', frame, 'CENTER', x, y)
	Pixel.ApplyFont(text, NumberSize(), BUI.GetSecondaryPowerFont())

	local red, green, blue = SettingColor(active, 'TextColor')
	if settings.useClassColor or not red then red, green, blue = Secondary.GetResourceColor(active) end
	text:SetTextColor(red, green, blue)
end

-- with no spacing the borders share a pixel
local function VisibleGap(edge)
	local gap = Pixel.Scale(Setting(active, 'Spacing'))
	return gap == 0 and -edge or gap
end

-- rounds the end of every box instead of its width, so they add up to the whole bar
local function FitWidths(count, gap)
	local total = anchorWidth - (count - 1) * gap
	local widths, filled = {}, 0
	for index = 1, count do
		local stop = Pixel.Scale(index * total / count)
		widths[index] = stop - filled
		filled = stop
	end
	return widths
end

local function EvenWidths(count)
	local total = Setting(active, 'TotalWidth') - (count - 1) * Setting(active, 'Spacing')
	local widths = {}
	for index = 1, count do widths[index] = Pixel.Scale(total / count) end
	return widths
end

local function LeftEdge(widths, gap)
	local total = (#widths - 1) * gap
	for _, width in ipairs(widths) do total = total + width end
	if anchorWidth then return Pixel.Snap(-total / 2) end
	local half = widths[1] / 2
	return Pixel.Snap(half - total / 2) - half
end

local function BarOffsets()
	if IsStacked() or Shared.IsAnchored(GetDB()) then return 0, 0 end
	return Setting(active, 'BarOffsetX'), Setting(active, 'BarOffsetY')
end

local function StyleCooldown(cooldown)
	Pixel.ApplyFont(cooldown, GetDB().runeCooldownSize, BUI.GetSecondaryPowerFont())
	cooldown:SetTextColor(SettingColor(active, 'CooldownColor'))
end

-- the number on top of a bar, or over it
local function StyleValue(label, parent, x, y, size, height)
	x, y = x + Setting(active, 'ValueOffsetX'), y + Setting(active, 'ValueOffsetY')
	label:ClearAllPoints()
	if GetDB().barTextAbove then
		label:SetPoint('BOTTOM', parent, 'CENTER', x, y + height / 2 + Pixel.Scale(2))
	else
		label:SetPoint('CENTER', parent, 'CENTER', x, y)
	end
	Pixel.ApplyFont(label, size, BUI.GetSecondaryPowerFont())
	label:SetTextColor(SettingColor(active, 'ValueColor'))
end

local function StyleSegments()
	local settings = GetDB()
	local height = Pixel.Scale(Setting(active, 'Height'))
	local gap = VisibleGap(Pixel.Scale(Pixel.ClampBorder(settings.borderSize)))
	local widths = anchorWidth and FitWidths(styledMax, gap) or EvenWidths(styledMax)
	local x, y = BarOffsets()
	local left = LeftEdge(widths, gap) + x
	for index, width in ipairs(widths) do
		local box = segments[index] or NewSegment(index)
		box:SetSize(width, height)
		box:SetPoint('CENTER', left + width / 2, y)
		Shared.StyleBar(box, settings, SettingColor(active, 'BgColor'))
		if box.cooldown then StyleCooldown(box.cooldown) end
		left = left + width + gap
	end
	if active.id ~= 'runes' then StyleValue(text, frame, x, y, Setting(active, 'CenterTextSize'), height) end
	return anchorWidth or Pixel.Scale(Setting(active, 'TotalWidth')), height
end

local function StyleWideBar()
	local settings = GetDB()
	if not wideBar then
		wideBar = Shared.NewBar(frame)
		wideBar.bar:SetMinMaxValues(0, 100)
		wideBar.value = Shared.NewText(wideBar, 20)
	end
	local width, height = anchorWidth or Pixel.Scale(Setting(active, 'BarWidth')), Pixel.Scale(Setting(active, 'BarHeight'))
	wideBar:SetSize(width, height)
	wideBar:SetPoint('CENTER', BarOffsets())
	local edge = Shared.StyleBar(wideBar, settings, SettingColor(active, 'BgColor'))
	local red, green, blue = Secondary.GetBarColor(active)
	wideBar.bar:SetStatusBarColor(red, green, blue, fillAlpha)
	lowPowerCurve = active.power and Shared.LowPowerCurve(settings, red, green, blue)
	lowTextCurve = lowPowerCurve and settings.lowPowerText and Shared.LowPowerCurve(settings, SettingColor(active, 'ValueColor'))

	StyleValue(wideBar.value, wideBar, 0, 0, Setting(active, 'ValueSize'), height)
	wideBar.value:SetShown(not Setting(active, 'HideBarText'))
	Shared.StyleTicks(wideBar, settings, edge)
	return width, height
end

local function StyleLayers()
	local strata = GetDB().textStrata
	text:GetParent():SetFrameStrata(strata)
	if wideBar then wideBar.value:GetParent():SetFrameStrata(strata) end
	for _, box in ipairs(segments) do
		if box.cooldown then box.cooldown:GetParent():SetFrameStrata(strata) end
	end
end

Style = function()
	if not active then return end
	local isNumber, isPoints = Secondary.IsNumber(active), active.mode == 'point'
	anchorWidth = Anchor.GetAnchorWidth(frame, GetDB())
	fillAlpha = Shared.FillAlpha(GetDB())
	shownPower = nil
	if isPoints then styledMax = select(2, ReadPoints(active)) end

	local width, height = 120, 50
	if isNumber then
		StyleNumber()
	elseif isPoints then
		width, height = StyleSegments()
	else
		width, height = StyleWideBar()
	end
	StyleLayers()

	if IsStacked() then return frame:SetSize(width, isNumber and NumberSize() or height) end
	-- free numbers are a bit bigger so they're easier to grab
	local padding = isNumber and not Shared.IsAnchored(GetDB(), true) and 20 or 0
	frame:SetSize(width + padding, height + padding)
end

local function Restyle()
	if not frame or not GetDB().enabled then return end
	Anchor.ApplyPosition(frame, Secondary.Spot())
	Style()
end

local function Build()
	if frame then return end
	frame = Shared.NewFrame('BUI_SecondaryPower', Secondary.Spot, function() Secondary.SetLocked(true) end)
	frame:SetFrameStrata('LOW')
	text = Shared.NewText(frame, 100)
end

-- fires for every power you have, and also when nothing changed
local function OnPower(_, _, token)
	if token ~= ClassPowers.PowerToken(active.power) then return end
	local power, max = SafeNum(UnitPower('player', active.power, true)), SafeNum(UnitPowerMax('player', active.power, true))
	if power and max and power == shownPower and max == shownMax then return end
	shownPower, shownMax = power, max
	Update()
end

local UpdateSoon = BUI.Dispatcher.New(Update)

local function WatchPower()
	Events:UnregisterAll(EVENT_KEY)
	if active.id == 'runes' then return Events:Register('RUNE_POWER_UPDATE', EVENT_KEY, Update) end
	if not active.power then return Events:RegisterUnit('UNIT_AURA', 'player', EVENT_KEY, UpdateSoon) end

	Events:RegisterUnit('UNIT_POWER_FREQUENT', 'player', EVENT_KEY, OnPower)
	Events:RegisterUnit('UNIT_MAXPOWER', 'player', EVENT_KEY, Update)
	if active.id == 'combo' then Events:RegisterUnit('UNIT_POWER_POINT_CHARGE', 'player', EVENT_KEY, Update) end
end

local function Disable()
	Events:UnregisterAll(EVENT_KEY)
	BUI.Visibility.Unregister('SecondaryPower')
	if frame then frame:Hide() end
end

function Secondary.Apply()
	local settings = GetDB()
	ClassPowers.UpdateSpecID()
	active = Secondary.GetDisplayConfig()
	Scheduler.SetUpdateEnabled(EVENT_KEY, false)
	if not settings.enabled or not Secondary.HasSecondary() then return Disable() end

	Build()
	WatchPower()
	BUI.Visibility.Register('SecondaryPower', UpdateOpacity, true)
	UpdateOpacity()
	Restyle()
	Update()
	BUI.Dragging.SetLocked(frame, settings.locked)
	frame:Show()
end

function Secondary.SetEditPreview(id)
	if previewID == id then return end
	previewID = id
	Secondary.Apply()
end

function Secondary.UpdateAppearance()
	if not frame or not frame:IsShown() then return end
	Style()
	Update()
end

function Secondary.SetLocked(locked)
	if not frame then return end
	GetDB().locked = locked
	BUI.Dragging.SetLocked(frame, locked)
	BUI.NotifyModuleChange('secondaryPower')
end

local function OnForm()
	if Secondary.GetDisplayConfig() ~= active then Secondary.Apply() end
end

local function OnAnchorChanged()
	local settings = GetDB()
	local spot = Secondary.Spot()
	if not frame or not settings.enabled or not Anchor.ShouldRefreshOnAnchorChange(spot) then return end
	Anchor.ApplyPosition(frame, spot)
	if Anchor.GetAnchorWidth(frame, settings) ~= anchorWidth then Style() end
end

Events:OnLogin('SecondaryPower', function()
	Events:Register('PLAYER_ENTERING_WORLD', FORM_KEY, Secondary.Apply)
	if ClassPowers.IsDruid() then
		Events:Register('UPDATE_SHAPESHIFT_FORM', FORM_KEY, OnForm)
		Events:Register('UPDATE_SHAPESHIFT_FORMS', FORM_KEY, OnForm)
		Events:RegisterUnit('UNIT_DISPLAYPOWER', 'player', FORM_KEY, OnForm)
	end
	if playerClass == 'DEATHKNIGHT' then Scheduler.RegisterUpdate(EVENT_KEY, TickRunes, RUNE_TICK, false) end
	Anchor.RegisterCallback('SecondaryPower', OnAnchorChanged)
	Pixel.OnScaleChange('SecondaryPower', Restyle)
	Secondary.Apply()
	C_Timer.After(0, Restyle)
end, 'power')
