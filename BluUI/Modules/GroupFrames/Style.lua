local _, BUI = ...

local GroupFrames = BUI.GroupFrames
local UnitFrames = BUI.UnitFrames
local Pixel = BUI.Pixel
local Scale = Pixel.Scale

local UnitHealth = UnitHealth
local UnitHealthMax = UnitHealthMax
local UnitIsConnected = UnitIsConnected
local UnitIsDeadOrGhost = UnitIsDeadOrGhost
local UnitIsUnit = UnitIsUnit
local UnitInRange = UnitInRange

local NAME_TAG = '[blu:name]'
local STATUS_TAG = '[blu:status]'
local BAR_CROP = 0.01
local BACKGROUND_DIM = 0.25

local CLICK_MODES = {
	down = { 'AnyDown' },
	up = { 'AnyUp' },
	both = { 'AnyDown', 'AnyUp' },
}

local function BackgroundColor(settings, unit, frame)
	local color = settings.bgColor
	local alpha = settings.transparentHealth and 0 or color[4]
	if settings.classColorBackground then
		local red, green, blue = GroupFrames.ClassColor(unit, frame)
		if red then return red, green, blue, alpha end
	end
	return color[1], color[2], color[3], alpha
end

local function HealthColor(settings, unit, frame)
	if settings.useClassColor then
		local red, green, blue = GroupFrames.ClassColor(unit, frame)
		if red then return red, green, blue end
	end
	return unpack(settings.healthColor, 1, 3)
end

function GroupFrames.ApplyFrameColors(frame, settings, unit)
	-- next health paint starts from scratch
	frame.Health.offline = nil
	Pixel.SetBackgroundColor(frame, BackgroundColor(settings, unit, frame))
	Pixel.SetBorderColor(frame, unpack(settings.borderColor, 1, 4))
end

local function SyncUnitClass(frame)
	local class
	if frame.decoy then
		class = frame.decoy.class
	elseif frame.unit then
		class = select(2, UnitClass(frame.unit))
	end
	if frame.class == class then return end
	frame.class = class
	GroupFrames.ApplyTextColors(frame, GroupFrames.SettingsForFrame(frame))
end

local function ColorHealth(frame, unit, offline, dead)
	local health = frame.Health
	local settings = GroupFrames.SettingsForFrame(frame)
	local transparent = settings.transparentHealth
	local deadColor = dead and settings.deadBackground and settings.deadBackgroundColor

	if deadColor then
		local red, green, blue, alpha = unpack(deadColor, 1, 4)
		health:SetStatusBarColor(red, green, blue, alpha)
		health.bg:SetVertexColor(red, green, blue, transparent and 0 or alpha)
	else
		local red, green, blue = 0.5, 0.5, 0.5
		if not offline then red, green, blue = HealthColor(settings, unit, frame) end
		health:SetStatusBarColor(red, green, blue, transparent and settings.healthOpacity / 100 or 1)
		health.bg:SetVertexColor(red * BACKGROUND_DIM, green * BACKGROUND_DIM, blue * BACKGROUND_DIM, transparent and 0 or 1)
	end

	health:GetStatusBarTexture():SetDesaturated(offline)
	health.Deficit:SetShown(transparent)
	health.Deficit:SetVertexColor(unpack(deadColor or settings.bgColor, 1, 4))
end

local function PaintHealth(health, unit, offline)
	local frame = health.__owner
	local live = unit and not frame.decoy
	offline = live and offline or false
	local deadOrGhost = live and UnitIsDeadOrGhost(unit) or false
	if live and (deadOrGhost or frame.wasDead ~= deadOrGhost or frame.wasOffline ~= offline) then
		GroupFrames.SyncLifeState(frame, deadOrGhost, offline)
	end
	if offline then health:SetValue(0) end

	-- colors only change with these three, not on every tick
	local dead = deadOrGhost and not offline
	if health.offline == offline and health.dead == dead and health.class == frame.class then return end
	health.offline, health.dead, health.class = offline, dead, frame.class
	ColorHealth(frame, unit, offline, dead)
	GroupFrames.ReflowAuraVisibility(frame)
end

local function PostUpdateHealthColor(health, unit)
	PaintHealth(health, unit, unit and not UnitIsConnected(unit))
end

local function UpdateHealthColor(frame, event, unit)
	if not unit or frame.__unit ~= unit then return end
	local health = frame.Health
	local isTick = event == 'UNIT_HEALTH' or event == 'UNIT_MAXHEALTH'
	if isTick and health.offline ~= nil then
		PaintHealth(health, unit, health.offline)
	else
		PostUpdateHealthColor(health, unit)
	end
	GroupFrames.PaintDirectHealth(frame, unit)
end

local function UpdateHealthValue(frame, event, unit)
	if not unit or frame.__unit ~= unit then return end
	local health = frame.Health
	if event ~= 'UNIT_HEALTH' then health:SetMinMaxValues(0, UnitHealthMax(unit)) end
	health:SetValue(UnitHealth(unit), health.smoothing)
end

-- a release or a res doesn't always come with a health event
local function CatchUpHealth(frame, _, unit)
	if unit ~= frame.unit or not frame:IsElementEnabled('Health') then return end
	local health = frame.Health
	local dead = not health.offline and UnitIsDeadOrGhost(unit) or false
	if health.dead == dead then return end
	health:ForceUpdate()
	if frame:IsElementEnabled('AbsorbBars') then frame.AbsorbBars:ForceUpdate() end
end

local function ApplyFillDirection(health, settings)
	local fill = UnitFrames.FillDirection(settings.fillDirection)
	health:SetOrientation(fill.orientation)
	health:SetReverseFill(fill.reverse)
	health:SetRotatesTexture(fill.orientation == 'VERTICAL')
	health.Deficit:ClearAllPoints()
	UnitFrames.AttachSide(health.Deficit, fill.start, health:GetStatusBarTexture(), fill.lead)
	UnitFrames.AttachSide(health.Deficit, fill.lead, health, fill.lead)
end

local function CreateBar(frame, texture)
	local bar = CreateFrame('StatusBar', nil, frame)
	bar:SetStatusBarTexture(texture)
	bar:GetStatusBarTexture():SetTexCoord(BAR_CROP, 1 - BAR_CROP, BAR_CROP, 1 - BAR_CROP)
	bar.smoothing = UnitFrames.GetBarSmoothing()
	bar.bg = bar:CreateTexture(nil, 'BACKGROUND')
	bar.bg:SetAllPoints()
	bar.bg:SetTexture(texture)
	return bar
end

local function CreateHealth(frame, settings, texture)
	local health = CreateBar(frame, texture)
	-- the missing part of the bar when health is see-through
	health.Deficit = health:CreateTexture(nil, 'ARTWORK', nil, -1)
	health.Deficit:SetTexture(texture)
	health.Deficit:Hide()
	ApplyFillDirection(health, settings)
	frame.Health = health
	return health
end

local function BuildHealth(frame, settings, texture)
	local health = CreateHealth(frame, settings, texture)
	health.PostUpdateColor = PostUpdateHealthColor
	health.UpdateColor = UpdateHealthColor
	health.Override = UpdateHealthValue
	frame:RegisterEvent('UNIT_FLAGS', CatchUpHealth)
	frame:RegisterEvent('PLAYER_FLAGS_CHANGED', CatchUpHealth)
end

local function ApplyAbsorb(bar, health, absorbSettings, fill)
	UnitFrames.ApplyAbsorbVisual(bar, absorbSettings.texture, absorbSettings.color)
	UnitFrames.AnchorAbsorb(bar, health, health:GetStatusBarTexture(), absorbSettings.direction, fill)
	bar:SetShown(absorbSettings.enabled)
end

function GroupFrames.ApplyAbsorbToChild(child, settings)
	local fill = UnitFrames.FillDirection(settings.fillDirection)
	ApplyAbsorb(child.Absorb, child.Health, settings.absorb, fill)
	ApplyAbsorb(child.HealAbsorb, child.Health, settings.healAbsorb, fill)
	if child.unit and child:IsElementEnabled('AbsorbBars') then child.AbsorbBars:ForceUpdate() end
end

local function BuildAbsorb(frame, settings)
	local clip = CreateFrame('Frame', nil, frame.Health)
	clip:SetAllPoints()
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(frame.Health:GetFrameLevel() + 1)

	frame.Absorb = CreateFrame('StatusBar', nil, clip)
	frame.Absorb:SetFrameLevel(clip:GetFrameLevel() + 1)
	UnitFrames.AddAbsorbExcess(frame.Absorb)
	frame.HealAbsorb = CreateFrame('StatusBar', nil, clip)
	frame.HealAbsorb:SetFrameLevel(clip:GetFrameLevel() + 2)
	GroupFrames.ApplyAbsorbToChild(frame, settings)
	frame.AbsorbBars = { Damage = frame.Absorb, Heal = frame.HealAbsorb }
end

function GroupFrames.TintPowerBackground(power, red, green, blue)
	power.bg:SetVertexColor(red * BACKGROUND_DIM, green * BACKGROUND_DIM, blue * BACKGROUND_DIM)
end

local function PostUpdatePowerColor(power, _, color, red, green, blue)
	if color then red, green, blue = color:GetRGB() end
	if red then GroupFrames.TintPowerBackground(power, red, green, blue) end
end

local function BuildPower(frame, texture)
	local power = CreateBar(frame, texture)
	power.colorPower = true
	power.displayAltPower = true
	power.GetDisplayPower = function(_, unit) return GroupFrames.DisplayPowerType(unit) end
	power.PostUpdateColor = PostUpdatePowerColor
	frame.Power = power
end

local function PowerAllowed(settings, frame)
	local isEmpty = not frame.unit and not frame.decoy
	return not settings.healerOnlyPower or isEmpty or GroupFrames.FrameRole(frame) == 'HEALER'
end

local function WantsPowerBar(settings, frame)
	return settings.showPower and settings.powerHeight > 0 and PowerAllowed(settings, frame)
end

local function JustifyFor(anchor)
	if anchor:find('RIGHT') then return 'RIGHT' end
	if anchor:find('LEFT') then return 'LEFT' end
	return 'CENTER'
end

function GroupFrames.ApplyTextSettings(text, parent, textSettings, font)
	text:SetShadowColor(0, 0, 0, 0)
	text:SetShadowOffset(0, 0)
	BUI.SetFont(text, font, textSettings.size, textSettings.outline)
	text:SetJustifyH(JustifyFor(textSettings.anchor))
	text:SetWordWrap(false)
	text:ClearAllPoints()
	text:SetPoint(textSettings.anchor, parent, textSettings.anchor, Scale(textSettings.offsetX), Scale(textSettings.offsetY))
end

local function StyleTexts(frame, settings)
	local font = BUI.GetFontByName(settings.font)
	GroupFrames.ApplyTextSettings(frame.NameText, frame.Health, settings.name, font)
	GroupFrames.ApplyTextSettings(frame.HpText, frame.Health, settings.hpText, font)
	GroupFrames.ApplyTextSettings(frame.StatusText, frame.Health, settings.statusText, font)
	GroupFrames.ApplyTextSettings(frame.PowerText, frame, settings.pwrText, font)
end

local function ColorText(text, classColored, color, frame)
	if classColored then
		local red, green, blue = GroupFrames.ClassColor(frame.unit, frame)
		if red then
			text:SetTextColor(red, green, blue, 1)
			return
		end
	end
	text:SetTextColor(unpack(color, 1, 4))
end

function GroupFrames.ApplyTextColors(frame, settings)
	ColorText(frame.NameText, settings.classColorNames, settings.name.color, frame)
	ColorText(frame.HpText, settings.hpText.classColor, settings.hpText.color, frame)
	ColorText(frame.PowerText, settings.pwrText.classColor, settings.pwrText.color, frame)
end

-- the absorb part of the health text has its own color
function GroupFrames.HealthTag(settings)
	local format = settings.hpText.format
	if not format:find('blu:absorb', 1, true) then return format end

	local color = settings.absorbColor
	local hex = ('%02x%02x%02x%02x'):format(color[4] * 255, color[1] * 255, color[2] * 255, color[3] * 255)
	return (format:gsub('%[blu:absorb%]', '|c' .. hex .. '[blu:absorb]|r'))
end

local function Retag(frame, text, tag, shown)
	frame:Untag(text)
	if shown and not frame.decoy then frame:Tag(text, tag) end
end

function GroupFrames.RetagHealth(child, settings)
	local text, direct = child.HpText, GroupFrames.DirectHealth(settings)
	if not direct then
		if child:IsElementEnabled('BluHpTextDirect') then child:DisableElement('BluHpTextDirect') end
		Retag(child, text, GroupFrames.HealthTag(settings), settings.showHpText)
		return
	end

	child:Untag(text)
	if child.decoy then return end
	if not child:IsElementEnabled('BluHpTextDirect') then child:EnableElement('BluHpTextDirect') end
	text.direct = direct
	if child.__unit and text.ForceUpdate then
		text:ForceUpdate()
	else
		text:SetText('')
	end
end

function GroupFrames.ApplyTextToChild(child, settings)
	StyleTexts(child, settings)

	Retag(child, child.NameText, NAME_TAG, settings.showName)
	child.NameText:SetShown(settings.showName)
	GroupFrames.RetagHealth(child, settings)
	child.HpText:SetShown(settings.showHpText)
	Retag(child, child.StatusText, STATUS_TAG, settings.showStatusText)
	child.StatusText:SetShown(settings.showStatusText)

	local showPower = settings.showPwrText and PowerAllowed(settings, child)
	Retag(child, child.PowerText, settings.pwrText.format, showPower)
	child.PowerText:SetShown(showPower)

	GroupFrames.ApplyTextColors(child, settings)
	child:UpdateTags()
end

local function OnNameUpdate(frame)
	GroupFrames.ApplyTextColors(frame, GroupFrames.SettingsForFrame(frame))
end

local function TextLayer(frame)
	local layer = CreateFrame('Frame', nil, frame.Health)
	layer:SetAllPoints()
	layer:SetFrameLevel(frame.Health:GetFrameLevel() + 5)
	return layer
end

local function BuildText(frame, settings)
	local layer = TextLayer(frame)
	for _, field in ipairs({ 'NameText', 'HpText', 'StatusText', 'PowerText' }) do
		frame[field] = layer:CreateFontString(nil, 'OVERLAY')
	end
	StyleTexts(frame, settings)
	GroupFrames.ApplyTextColors(frame, settings)

	-- power waits for ApplyGeometry, which knows the role
	Retag(frame, frame.NameText, NAME_TAG, settings.showName)
	Retag(frame, frame.StatusText, STATUS_TAG, settings.showStatusText)
	if not GroupFrames.DirectHealth(settings) then
		Retag(frame, frame.HpText, GroupFrames.HealthTag(settings), settings.showHpText)
	end
	frame:RegisterEvent('UNIT_NAME_UPDATE', OnNameUpdate)
end

local function PlaceBars(frame, settings, hasPower)
	local health, power = frame.Health, frame.Power
	local edge = Pixel.PixelSize(1)
	power:SetShown(hasPower)
	health:ClearAllPoints()
	health:SetPoint('TOPLEFT', edge, -edge)
	if not hasPower then
		health:SetPoint('BOTTOMRIGHT', -edge, edge)
		return
	end

	local height = Scale(settings.powerHeight)
	health:SetPoint('TOPRIGHT', -edge, -edge)
	health:SetPoint('BOTTOM', frame, 'BOTTOM', 0, height + edge)
	power:ClearAllPoints()
	power:SetPoint('TOPLEFT', health, 'BOTTOMLEFT')
	power:SetPoint('TOPRIGHT', health, 'BOTTOMRIGHT')
	power:SetHeight(height)
end

local function SyncPowerElement(frame, wanted)
	local isEnabled = frame:IsElementEnabled('Power')
	if not wanted then
		if isEnabled then frame:DisableElement('Power') end
	elseif not isEnabled and not frame.decoy then
		frame:EnableElement('Power', frame:GetAttribute('oUF-guessUnit'))
		if frame.unit then frame.Power:ForceUpdate() end
	end
end

local function SyncPowerText(frame, settings, shown)
	local text = frame.PowerText
	local tagged = text.UpdateTag ~= nil
	local wanted = shown and not frame.decoy
	if tagged and not wanted then
		frame:Untag(text)
	elseif wanted and not tagged then
		frame:Tag(text, settings.pwrText.format)
		if UnitExists(frame.unit) then text:UpdateTag() end
	end
	text:SetShown(shown)
end

function GroupFrames.ApplyGeometry(frame, settings)
	local width, height = Scale(GroupFrames.FrameWidth(settings)), Scale(settings.height)
	local currentWidth, currentHeight = frame:GetSize()
	local resized = math.abs(currentWidth - width) > 0.1 or math.abs(currentHeight - height) > 0.1
	if resized and not InCombatLockdown() then frame:SetSize(width, height) end

	local hasPower = WantsPowerBar(settings, frame)
	PlaceBars(frame, settings, hasPower)
	SyncPowerElement(frame, hasPower)
	SyncPowerText(frame, settings, settings.showPwrText and PowerAllowed(settings, frame))
	frame.NameText:SetShown(settings.showName)
	frame.HpText:SetShown(settings.showHpText)
end

local function TextureHealth(health, settings, texture)
	health:SetStatusBarTexture(texture)
	health.bg:SetTexture(texture)
	health.Deficit:SetTexture(texture)
	ApplyFillDirection(health, settings)
end

function GroupFrames.ApplyBarTextures(child, settings)
	local texture = BUI.Tools.ResolveBarTexture(settings.statusbarTexture)
	TextureHealth(child.Health, settings, texture)
	if not child.Power then return end
	child.Power:SetStatusBarTexture(texture)
	child.Power.bg:SetTexture(texture)
end

function GroupFrames.FillDecoyPower(power, decoy)
	local red, green, blue = BUI.oUF.colors.power[decoy.powerType]:GetRGB()
	power:SetMinMaxValues(0, 1)
	power:SetValue(decoy.power)
	power:SetStatusBarColor(red, green, blue)
	GroupFrames.TintPowerBackground(power, red, green, blue)
end

local function BuildStageDetails(member, settings, layer)
	BuildPower(member, BUI.Tools.ResolveBarTexture(settings.statusbarTexture))
	for _, field in ipairs({ 'HpText', 'StatusText', 'PowerText' }) do
		member[field] = layer:CreateFontString(nil, 'OVERLAY')
	end
	GroupFrames.BuildIndicators(member, settings)
	member.Selection = BUI.Tools.OutlineFrame(member, GroupFrames.Layers.selection)
	if member.section ~= 'party' then return end
	member.ThreatIndicator = BUI.Tools.AggroOutline(member, GroupFrames.Layers.aggro)
	GroupFrames.BuildKeystone(member, settings)
end

-- only a drawing for the settings window, nobody sits in it
function GroupFrames.StageMember(parent, section, decoy)
	local member = CreateFrame('Frame', nil, parent)
	member.section, member.decoy = section, decoy
	member.auraSamples = {}
	Pixel.SetTemplate(member, 0, 0, 0, 0, 0, 0, 0, 0, 1)

	local settings = GroupFrames.GetDB()[section]
	local health = CreateHealth(member, settings, BUI.Tools.ResolveBarTexture(settings.statusbarTexture))
	local edge = Pixel.PixelSize(1)
	health:SetPoint('TOPLEFT', edge, -edge)
	health:SetPoint('BOTTOMRIGHT', -edge, edge)
	health:SetMinMaxValues(0, 1)
	health:SetValue(decoy.health)

	local textParent = health
	if decoy.absorb then
		BuildAbsorb(member, settings)
		textParent = TextLayer(member)
	end
	member.NameText = textParent:CreateFontString(nil, 'OVERLAY')
	-- Setup only needs a bar and a name
	if decoy.power then BuildStageDetails(member, settings, textParent) end
	return member
end

local function PaintStageShields(member, settings)
	local width, height = member:GetSize()
	local isVertical = UnitFrames.FillDirection(settings.fillDirection).orientation == 'VERTICAL'
	GroupFrames.ApplyAbsorbToChild(member, settings)
	if member.Power and member.Power:IsShown() then height = height - member.Power:GetHeight() end
	UnitFrames.FitAbsorbBars(member, (isVertical and height or width) - Pixel.PixelSize(1) * 2, isVertical)
	UnitFrames.FillAbsorb(member.Absorb, 1, member.decoy.absorb)
	UnitFrames.FillAbsorb(member.HealAbsorb, 1, member.decoy.healAbsorb)
end

local function PaintStageTexts(member, settings)
	local decoy = member.decoy
	StyleTexts(member, settings)
	GroupFrames.ApplyTextColors(member, settings)
	member.HpText:SetText(decoy.status and '' or GroupFrames.FillTags(GroupFrames.HealthTag(settings), decoy))
	member.HpText:SetShown(settings.showHpText)
	member.PowerText:SetText(GroupFrames.FillTags(settings.pwrText.format, decoy))
	member.PowerText:SetShown(settings.showPwrText and PowerAllowed(settings, member))
	member.StatusText:SetText(decoy.status and UnitFrames.StatusText(decoy.status) or '')
	member.StatusText:SetShown(settings.showStatusText)
end

local function PaintStageAggro(member, settings)
	local outline = member.ThreatIndicator
	if not outline then return end
	GroupFrames.ApplyAggroToChild(member, settings)
	if not outline.wanted or not member.decoy.hasAggro then return end
	outline.empty = false
	outline:Fill()
end

local function PaintStageDetails(member, settings)
	PlaceBars(member, settings, WantsPowerBar(settings, member))
	GroupFrames.FillDecoyPower(member.Power, member.decoy)
	PaintStageTexts(member, settings)
	PaintStageAggro(member, settings)
	GroupFrames.PaintStageIndicators(member, settings)
	GroupFrames.PaintStageDispel(member)
	GroupFrames.ApplyKeystoneToChild(member, settings)
end

function GroupFrames.PaintStageMember(member, settings)
	local name, limit = member.NameText, settings.nameMaxLength
	GroupFrames.ApplyBarTextures(member, settings)
	GroupFrames.ApplyFrameColors(member, settings)
	ColorHealth(member, nil, false, member.decoy.status == 'Dead')
	GroupFrames.ApplyTextSettings(name, member.Health, settings.name, BUI.GetFontByName(settings.font))
	ColorText(name, settings.classColorNames, settings.name.color, member)
	name:SetText(limit > 0 and BUI.Tools.TruncateName(member.decoy.name, limit) or member.decoy.name)
	name:SetShown(settings.showName)
	member:SetSize(Scale(GroupFrames.FrameWidth(settings)), Scale(settings.height))
	if member.Power then PaintStageDetails(member, settings) end
	if member.Absorb then PaintStageShields(member, settings) end
end

local function UpdateRange(frame)
	local unit, range = frame.unit, frame.Range
	if not unit then return end

	if UnitIsUnit(unit, 'player') then
		frame:SetAlpha(range.insideAlpha)
	elseif not UnitIsConnected(unit) then
		frame:SetAlpha(range.fadeOffline and range.outsideAlpha or range.insideAlpha)
	elseif not range.enabled then
		frame:SetAlpha(range.insideAlpha)
	else
		-- in range can be secret, so Blizzard does the picking
		local inRange = UnitInRange(unit)
		frame:SetAlphaFromBoolean(inRange, range.insideAlpha, range.outsideAlpha)
	end
end

local function BuildRange(frame)
	frame.Range = Mixin({ Override = UpdateRange }, GroupFrames.GetDB().range)
	frame:RegisterEvent('UNIT_PHASE', UpdateRange)
end

function GroupFrames.RefreshRange()
	GroupFrames.EachChild(function(child)
		Mixin(child.Range, GroupFrames.GetDB().range)
		UpdateRange(child)
	end)
end

local function UpdateAggro(frame, _, unit)
	if unit and unit ~= frame.unit then return end
	local outline = frame.ThreatIndicator
	if outline.wanted and frame.unit then
		outline.empty = false
		outline:TrackThreat(frame.unit)
	elseif not outline.empty then
		outline.empty = true
		outline:Empty()
	end
end

function GroupFrames.ApplyAggroToChild(child, settings)
	local outline = child.ThreatIndicator
	if not outline then return end
	local aggro = settings.aggroBorder
	local role = GroupFrames.PlayerRole()
	local red, green, blue, alpha = unpack(aggro.color, 1, 4)
	outline:SetLook(red, green, blue, alpha, aggro.thickness)
	outline.wanted = aggro.enabled and (not aggro.tankOrHealerOnly or role == 'TANK' or role == 'HEALER')
	UpdateAggro(child)
end

local function SetClicks(frame, mode)
	if frame.clickMode == mode then return end
	frame.clickMode = mode
	frame:RegisterForClicks(unpack(CLICK_MODES[mode]))
end

function GroupFrames.RefreshClickMode()
	BUI.Events:AfterCombat(function()
		local mode = GroupFrames.GetDB().clickMode
		GroupFrames.EachChild(function(child) SetClicks(child, mode) end)
	end, 'GF.ClickMode')
end

local function SecureClicks(frame)
	BUI.Events:AfterCombat(function()
		if frame:GetFrameStrata() ~= 'LOW' then frame:SetFrameStrata('LOW') end
		SetClicks(frame, GroupFrames.GetDB().clickMode)
	end, 'GF.SecureClicks:' .. tostring(frame))
end

local function OnShow(frame)
	if frame.clickMode == GroupFrames.GetDB().clickMode and frame:GetFrameStrata() == 'LOW' then return end
	C_Timer.After(0, function() SecureClicks(frame) end)
end

local function OnAttributeChanged(frame, name, unit)
	if name ~= 'unit' then return end
	if unit then
		SyncUnitClass(frame)
		PostUpdateHealthColor(frame.Health, frame.unit)
	end
	GroupFrames.RebindAuraUnit(frame, unit)
end

local function TooltipAnchor(frame)
	if GroupFrames.SettingsForFrame(frame).showUnitTooltips then return frame end
end

function GroupFrames.Style(frame, unit)
	local settings = GroupFrames.SettingsForFrame(frame)
	local texture = BUI.Tools.ResolveBarTexture(settings.statusbarTexture)
	frame.auras = {}
	frame.auraSamples = {}
	C_Timer.After(0, function() SecureClicks(frame) end)
	BUI.Tools.HookUnitTooltip(frame, TooltipAnchor)

	Pixel.SetTemplate(frame, 0, 0, 0, 0, 0, 0, 0, 0, 1)
	BuildHealth(frame, settings, texture)
	GroupFrames.ApplyFrameColors(frame, settings, unit)
	BuildPower(frame, texture)
	BuildText(frame, settings)
	BuildAbsorb(frame, settings)
	GroupFrames.BuildIndicators(frame, settings)
	GroupFrames.BuildSelection(frame)
	if GroupFrames.SectionForFrame(frame) == 'party' then
		frame.ThreatIndicator = BUI.Tools.AggroOutline(frame, GroupFrames.Layers.aggro)
		frame.ThreatIndicator.Override = UpdateAggro
		GroupFrames.BuildKeystone(frame, settings)
	end
	BuildRange(frame)
	frame.PreUpdate = SyncUnitClass
end

BUI.oUF:RegisterInitCallback(function(frame)
	if frame.style ~= GroupFrames.STYLE_NAME then return end
	frame:HookScript('OnAttributeChanged', OnAttributeChanged)
	frame:HookScript('OnShow', OnShow)
	local settings = GroupFrames.SettingsForFrame(frame)
	GroupFrames.ApplyGeometry(frame, settings)
	GroupFrames.ApplyAggroToChild(frame, settings)
	GroupFrames.ApplyIndicatorsToChild(frame, settings)
end)

BUI.Events:RegisterUnit('PLAYER_SPECIALIZATION_CHANGED', 'player', 'GroupFrames.Aggro', function()
	local party = GroupFrames.GetDB().party
	GroupFrames.EachPartyChild(function(child) GroupFrames.ApplyAggroToChild(child, party) end)
end)
