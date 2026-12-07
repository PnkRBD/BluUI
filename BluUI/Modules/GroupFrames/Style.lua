local _, BUI = ...

local GroupFrames    = BUI.GroupFrames
local UnitFrames     = BUI.UnitFrames
local Util  = GroupFrames.Util
local Pixel = BUI.Pixel

local CreateFrame              = CreateFrame
local UnitHealth               = UnitHealth
local UnitHealthMax            = UnitHealthMax
local UnitIsConnected          = UnitIsConnected
local UnitIsDeadOrGhost        = UnitIsDeadOrGhost
local UnitIsUnit               = UnitIsUnit
local UnitInRange              = UnitInRange
local InCombatLockdown         = InCombatLockdown

local NAME_TAG   = "[blu:name]"
local STATUS_TAG = "[blu:status]"

local function ResolveBackgroundColor(settings, unit, frame)
	local background = settings.bgColor
	if settings.classColorBackground then
		local red, green, blue = Util.ClassColor(unit, frame)
		if red then return red, green, blue, background[4] end
	end
	return background[1], background[2], background[3], background[4]
end

local function PickHealthColor(settings, unit, frame)
	if settings.useClassColor then
		local classRed, classGreen, classBlue = Util.ClassColor(unit, frame)
		if classRed then return classRed, classGreen, classBlue end
	end
	local healthColor = settings.healthColor
	return healthColor[1], healthColor[2], healthColor[3]
end

local function HealthAlphaFor(settings)
	return settings.transparentHealth and (settings.healthOpacity / 100) or 1
end

local function ApplyFrameColors(frame, settings, unit)
	frame.Health._inOffline = nil
	local red, green, blue, alpha = ResolveBackgroundColor(settings, unit, frame)
	if settings.transparentHealth then alpha = 0 end
	local borderColor = settings.borderColor
	Pixel.SetBackgroundColor(frame, red, green, blue, alpha)
	Pixel.SetBorderColor(frame, borderColor[1], borderColor[2], borderColor[3], borderColor[4])
end
GroupFrames.ApplyFrameColors = ApplyFrameColors

local function BuildBackdrop(frame, unit)
	local settings = GroupFrames.SettingsForFrame(frame)
	local red, green, blue, alpha = ResolveBackgroundColor(settings, unit, frame)
	if settings.transparentHealth then alpha = 0 end
	local borderColor = settings.borderColor
	Pixel.SetTemplate(frame, red, green, blue, alpha, borderColor[1], borderColor[2], borderColor[3], borderColor[4], 1)
end

local function CatchUpHealth(frame, _, eventUnit)
	if eventUnit ~= frame.unit then return end
	if not frame:IsElementEnabled("Health") then return end
	local health = frame.Health
	local dead = (not health._inOffline and UnitIsDeadOrGhost(frame.unit)) and true or false
	if health._inDead == dead then return end
	health:ForceUpdate()
	if frame:IsElementEnabled("AbsorbBars") then frame.AbsorbBars:ForceUpdate() end
end

local function SyncUnitClass(frame)
	local class = Util.FrameClass(frame, frame.unit)
	if frame._bluClass == class then return end
	frame._bluClass = class
	GroupFrames.ApplyTextColors(frame, GroupFrames.SettingsForFrame(frame))
end

local function PaintHealth(self, updatedUnit, offline)
	local owner = self.__owner
	local live = not owner._preview and updatedUnit
	offline = (live and offline) and true or false
	local deadOrGhost = (live and UnitIsDeadOrGhost(updatedUnit)) and true or false
	if live and (deadOrGhost or owner._bluWasDead ~= deadOrGhost or owner._bluWasOffline ~= offline) then
		GroupFrames.SyncLifeState(owner, deadOrGhost, offline)
	end
	if offline then self:SetValue(0) end
	local dead = deadOrGhost and not offline
	local class = owner._bluClass
	if self._inOffline == offline and self._inDead == dead and self._inClass == class then return end
	self._inOffline, self._inDead, self._inClass = offline, dead, class

	local ownerSettings = GroupFrames.SettingsForFrame(owner)
	local deadColor = (dead and ownerSettings.deadBackground) and ownerSettings.deadBackgroundColor or false
	local transparent = ownerSettings.transparentHealth and true or false
	local alpha = HealthAlphaFor(ownerSettings)

	local backgroundRed, backgroundGreen, backgroundBlue
	if offline then backgroundRed, backgroundGreen, backgroundBlue = 0.5, 0.5, 0.5
	else backgroundRed, backgroundGreen, backgroundBlue = PickHealthColor(ownerSettings, updatedUnit, owner) end

	local red, green, blue = backgroundRed, backgroundGreen, backgroundBlue
	if deadColor then red, green, blue = deadColor[1], deadColor[2], deadColor[3] end

	self:SetStatusBarColor(red, green, blue, deadColor and (deadColor[4] or 1) or alpha)

	local backgroundAlpha = transparent and 0 or 1
	if deadColor then
		self.bg:SetVertexColor(deadColor[1], deadColor[2], deadColor[3], transparent and 0 or (deadColor[4] or 1))
	else
		self.bg:SetVertexColor(backgroundRed * self.bg.multiplier, backgroundGreen * self.bg.multiplier, backgroundBlue * self.bg.multiplier, backgroundAlpha)
	end

	self:GetStatusBarTexture():SetDesaturated(offline)
	self.Deficit:SetShown(transparent)
	local deficitColor = deadColor or ownerSettings.bgColor
	self.Deficit:SetVertexColor(deficitColor[1], deficitColor[2], deficitColor[3], deficitColor[4] or 1)
	GroupFrames.ReflowAuraVisibility(owner)
end

local function PostUpdateHealthColor(self, updatedUnit)
	PaintHealth(self, updatedUnit, updatedUnit and not UnitIsConnected(updatedUnit))
end

local HEALTH_TICK_EVENTS = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true }

local function UpdateHealthColor(frame, event, unit)
	if not unit or frame.__unit ~= unit then return end
	local health = frame.Health
	local offline = health._inOffline
	if HEALTH_TICK_EVENTS[event] and offline ~= nil then
		PaintHealth(health, unit, offline)
	else
		PostUpdateHealthColor(health, unit)
	end
	GroupFrames.PaintDirectHp(frame, unit)
end

local function UpdateHealthValue(frame, event, unit)
	if not unit or frame.__unit ~= unit then return end
	local health = frame.Health
	if event ~= "UNIT_HEALTH" then health:SetMinMaxValues(0, UnitHealthMax(unit)) end
	health:SetValue(UnitHealth(unit), health.smoothing)
end

local function FillSpec(settings)
	return UnitFrames.FillDirection(settings.fillDirection)
end

local function ApplyFillDirection(healthBar, settings)
	local fillSpec = FillSpec(settings)
	healthBar:SetOrientation(fillSpec.orientation)
	healthBar:SetReverseFill(fillSpec.reverse)
	healthBar:SetRotatesTexture(fillSpec.orientation == "VERTICAL")
	local deficit = healthBar.Deficit
	deficit:ClearAllPoints()
	UnitFrames.AttachSide(deficit, fillSpec.start, healthBar:GetStatusBarTexture(), fillSpec.lead)
	UnitFrames.AttachSide(deficit, fillSpec.lead, healthBar, fillSpec.lead)
end

local function BuildHealth(frame, unit)
	local settings  = GroupFrames.SettingsForFrame(frame)
	local texture = BUI.Tools.ResolveBarTexture(settings.statusbarTexture)

	local edge = Pixel.Scale(Pixel.ClampBorder(1))
	local healthBar = CreateFrame("StatusBar", nil, frame)
	healthBar:SetStatusBarTexture(texture)
	healthBar:SetPoint("TOPLEFT", edge, -edge)
	healthBar:SetPoint("TOPRIGHT", -edge, -edge)
	local healthTexture = healthBar:GetStatusBarTexture()
	healthTexture:SetTexCoord(0.01, 0.99, 0.01, 0.99)

	healthBar.bg = healthBar:CreateTexture(nil, "BACKGROUND")
	healthBar.bg:SetAllPoints()
	healthBar.bg:SetTexture(texture)
	healthBar.bg.multiplier = 0.25

	healthBar.smoothing = UnitFrames.GetBarSmoothing()

	local deficit = healthBar:CreateTexture(nil, "ARTWORK", nil, -1)
	deficit:SetTexture(texture)
	deficit:Hide()
	healthBar.Deficit = deficit
	ApplyFillDirection(healthBar, settings)

	healthBar.PostUpdateColor = PostUpdateHealthColor
	healthBar.UpdateColor = UpdateHealthColor
	healthBar.Override = UpdateHealthValue

	frame.Health = healthBar
	frame:RegisterEvent("UNIT_FLAGS", CatchUpHealth)
	frame:RegisterEvent("PLAYER_FLAGS_CHANGED", CatchUpHealth)
end

local function ApplyAbsorbLook(bar, health, config, settings)
	UnitFrames.ApplyAbsorbVisual(bar, config.texture, config.color)
	UnitFrames.AnchorAbsorb(bar, health, health:GetStatusBarTexture(), config.direction, FillSpec(settings))
end

local function BuildAbsorb(frame, unit)
	local settings = GroupFrames.SettingsForFrame(frame)

	local clip = CreateFrame("Frame", nil, frame.Health)
	clip:SetAllPoints(frame.Health)
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(frame.Health:GetFrameLevel() + 1)

	local absorb = CreateFrame("StatusBar", nil, clip)
	absorb:SetFrameLevel(clip:GetFrameLevel() + 1)
	UnitFrames.AddAbsorbExcess(absorb)
	ApplyAbsorbLook(absorb, frame.Health, settings.absorb, settings)
	absorb:SetShown(settings.absorb.enabled)
	frame.Absorb = absorb

	local healAbsorb = CreateFrame("StatusBar", nil, clip)
	healAbsorb:SetFrameLevel(clip:GetFrameLevel() + 2)
	ApplyAbsorbLook(healAbsorb, frame.Health, settings.healAbsorb, settings)
	healAbsorb:SetShown(settings.healAbsorb.enabled)
	frame.HealAbsorb = healAbsorb
	frame.AbsorbBars = { Damage = absorb, Heal = healAbsorb }
end

function GroupFrames.ApplyAbsorbToChild(child, settings)
	ApplyAbsorbLook(child.Absorb, child.Health, settings.absorb, settings)
	child.Absorb:SetShown(settings.absorb.enabled)
	ApplyAbsorbLook(child.HealAbsorb, child.Health, settings.healAbsorb, settings)
	child.HealAbsorb:SetShown(settings.healAbsorb.enabled)
	if child.unit and child:IsElementEnabled("AbsorbBars") then child.AbsorbBars:ForceUpdate() end
end

local function PowerRoleAllowed(healerOnly, frame)
	if not healerOnly or not frame.unit then return true end
	return Util.FrameRole(frame) == "HEALER"
end

function GroupFrames.TintPowerBackground(power, red, green, blue)
	local multiplier = power.bg.multiplier
	power.bg:SetVertexColor(red * multiplier, green * multiplier, blue * multiplier)
end

local function PostUpdatePowerColor(self, _, color, red, green, blue)
	if color then red, green, blue = color:GetRGB() end
	if red then GroupFrames.TintPowerBackground(self, red, green, blue) end
end

local function BuildPower(frame, unit)
	local settings  = GroupFrames.SettingsForFrame(frame)
	local texture = BUI.Tools.ResolveBarTexture(settings.statusbarTexture)

	local powerBar = CreateFrame("StatusBar", nil, frame)
	powerBar:SetStatusBarTexture(texture)
	powerBar:GetStatusBarTexture():SetTexCoord(0.01, 0.99, 0.01, 0.99)

	powerBar.bg = powerBar:CreateTexture(nil, "BACKGROUND")
	powerBar.bg:SetAllPoints()
	powerBar.bg:SetTexture(texture)
	powerBar.bg.multiplier = 0.25

	powerBar.colorPower = true
	powerBar.displayAltPower = true
	powerBar.GetDisplayPower = function(_, unit) return Util.DisplayPowerType(unit) end
	powerBar.PostUpdateColor = PostUpdatePowerColor
	powerBar.smoothing = UnitFrames.GetBarSmoothing()

	frame.Power = powerBar
end

local function ApplyText(fontString, parent, textSettings, fontFile)
	local applied = BUI.ApplySlug(textSettings.outline)
	fontString:SetFont(fontFile, textSettings.size, applied)
	BUI.SmoothSlug(fontString, applied)
	fontString:SetShadowColor(0, 0, 0, 0)
	fontString:SetShadowOffset(0, 0)
	fontString:SetJustifyH(Util.JustifyFor(textSettings.anchor))
	fontString:SetWordWrap(false)
	fontString:ClearAllPoints()
	fontString:SetPoint(textSettings.anchor, parent, textSettings.anchor, Pixel.Scale(textSettings.offsetX), Pixel.Scale(textSettings.offsetY))
end

GroupFrames.ApplyTextSettings = ApplyText

local function ReTag(frame, fontString, tag, shown)
	frame:Untag(fontString)
	if frame._preview or not shown then return end
	frame:Tag(fontString, tag)
end

local function PowerTextShown(settings, frame)
	return settings.showPwrText and PowerRoleAllowed(settings.healerOnlyPower, frame)
end

local function SyncPowerTag(frame, shown)
	local powerText = frame.PowerText
	if shown and not frame._preview then
		if powerText.UpdateTag then return end
		frame:Tag(powerText, GroupFrames.SettingsForFrame(frame).pwrText.format)
		if UnitExists(frame.unit) then powerText:UpdateTag() end
	elseif powerText.UpdateTag then
		frame:Untag(powerText)
	end
end

local function ApplyTextColor(fontString, useClass, customColor, unit, frame)
	if useClass then
		local red, green, blue = Util.ClassColor(unit, frame)
		if red then
			fontString:SetTextColor(red, green, blue, 1)
			return
		end
	end
	fontString:SetTextColor(customColor[1], customColor[2], customColor[3], customColor[4] or 1)
end

function GroupFrames.ApplyTextColors(child, settings)
	ApplyTextColor(child.NameText,  settings.classColorNames,    settings.name.color,    child.unit, child)
	ApplyTextColor(child.HpText,    settings.hpText.classColor,  settings.hpText.color,  child.unit, child)
	ApplyTextColor(child.PowerText, settings.pwrText.classColor, settings.pwrText.color, child.unit, child)
end

local function InjectAbsorbColor(tagFormat, color)
	if not tagFormat:find("blu:absorb", 1, true) then return tagFormat end
	local hex = ("%02x%02x%02x%02x"):format((color[4] or 1) * 255, color[1] * 255, color[2] * 255, color[3] * 255)
	return (tagFormat:gsub("%[blu:absorb%]", "|c" .. hex .. "[blu:absorb]|r"))
end
GroupFrames.InjectAbsorbColor = InjectAbsorbColor

function GroupFrames.ReTagHp(child, settings)
	local hpText = child.HpText
	local format = settings.hpText.format
	if settings.showHpText and GroupFrames.IsDirectHpFormat(format) then
		child:Untag(hpText)
		if child._preview then return end
		if not child:IsElementEnabled("BluHpTextDirect") then
			child:EnableElement("BluHpTextDirect")
		end
		if child.__unit and hpText.ForceUpdate then hpText:ForceUpdate() else hpText:SetText("") end
		return
	end
	if child:IsElementEnabled("BluHpTextDirect") then
		child:DisableElement("BluHpTextDirect")
	end
	ReTag(child, hpText, InjectAbsorbColor(format, settings.absorbColor), settings.showHpText)
end

function GroupFrames.ApplyTextToChild(child, settings)
	local fontFile = BUI.GetFontByName(settings.font)

	ApplyText(child.NameText, child.Health, settings.name, fontFile)
	ReTag(child, child.NameText, NAME_TAG, settings.showName)
	child.NameText:SetShown(settings.showName)

	ApplyText(child.HpText, child.Health, settings.hpText, fontFile)
	GroupFrames.ReTagHp(child, settings)
	child.HpText:SetShown(settings.showHpText)

	ApplyText(child.StatusText, child.Health, settings.statusText, fontFile)
	ReTag(child, child.StatusText, STATUS_TAG, settings.showStatusText)
	child.StatusText:SetShown(settings.showStatusText)

	local shown = PowerTextShown(settings, child)
	ApplyText(child.PowerText, child, settings.pwrText, fontFile)
	ReTag(child, child.PowerText, settings.pwrText.format, shown)
	child.PowerText:SetShown(shown)

	GroupFrames.ApplyTextColors(child, settings)
	child:UpdateTags()
end

local function RecolorOnNameUpdate(frame)
	GroupFrames.ApplyTextColors(frame, GroupFrames.SettingsForFrame(frame))
end

local function BuildText(frame, unit)
	local settings = GroupFrames.SettingsForFrame(frame)
	local fontFile = BUI.GetFontByName(settings.font)

	local textLayer = CreateFrame("Frame", nil, frame.Health)
	textLayer:SetAllPoints()
	textLayer:SetFrameLevel(frame.Health:GetFrameLevel() + 5)

	local name = textLayer:CreateFontString(nil, "OVERLAY")
	ApplyText(name, frame.Health, settings.name, fontFile)
	frame.NameText = name
	if settings.showName then frame:Tag(name, NAME_TAG) end

	local hpText = textLayer:CreateFontString(nil, "OVERLAY")
	ApplyText(hpText, frame.Health, settings.hpText, fontFile)
	frame.HpText = hpText
	frame.HpTextDirect = hpText
	if settings.showHpText and not GroupFrames.IsDirectHpFormat(settings.hpText.format) then
		frame:Tag(hpText, InjectAbsorbColor(settings.hpText.format, settings.absorbColor))
	end

	local statusText = textLayer:CreateFontString(nil, "OVERLAY")
	ApplyText(statusText, frame.Health, settings.statusText, fontFile)
	frame.StatusText = statusText
	if settings.showStatusText then frame:Tag(statusText, STATUS_TAG) end

	local pwrText = textLayer:CreateFontString(nil, "OVERLAY")
	ApplyText(pwrText, frame, settings.pwrText, fontFile)
	frame.PowerText = pwrText

	GroupFrames.ApplyTextColors(frame, settings)

	frame:RegisterEvent("UNIT_NAME_UPDATE", RecolorOnNameUpdate)
end

function GroupFrames.ApplyGeometry(frame, settings)
	local width, height = Pixel.Scale(GroupFrames.FrameWidth(settings)), Pixel.Scale(settings.height)
	local currentWidth, currentHeight = frame:GetSize()
	if math.abs(currentWidth - width) > 0.1 or math.abs(currentHeight - height) > 0.1 then
		if not InCombatLockdown() then
			frame:SetSize(width, height)
		end
	end

	local healthBar = frame.Health
	local edge = Pixel.Scale(Pixel.ClampBorder(1))
	local hasPower = settings.showPower and settings.powerHeight > 0
		and PowerRoleAllowed(settings.healerOnlyPower, frame)

	if hasPower then
		local powerHeight = Pixel.Scale(settings.powerHeight)
		healthBar:ClearAllPoints()
		healthBar:SetPoint("TOPLEFT", edge, -edge)
		healthBar:SetPoint("TOPRIGHT", -edge, -edge)
		healthBar:SetPoint("BOTTOM", frame, "BOTTOM", 0, powerHeight + edge)

		frame.Power:ClearAllPoints()
		frame.Power:SetPoint("TOPLEFT", healthBar, "BOTTOMLEFT", 0, 0)
		frame.Power:SetPoint("TOPRIGHT", healthBar, "BOTTOMRIGHT", 0, 0)
		frame.Power:SetHeight(powerHeight)
		if not frame._preview and not frame:IsElementEnabled("Power") then
			frame:EnableElement("Power", frame:GetAttribute("oUF-guessUnit"))
			if frame.unit then frame.Power:ForceUpdate() end
		end
		frame.Power:Show()
	else
		healthBar:ClearAllPoints()
		healthBar:SetPoint("TOPLEFT", edge, -edge)
		healthBar:SetPoint("BOTTOMRIGHT", -edge, edge)
		if frame:IsElementEnabled("Power") then
			frame:DisableElement("Power")
		end
		frame.Power:Hide()
	end

	local shown = PowerTextShown(settings, frame)
	SyncPowerTag(frame, shown)
	frame.PowerText:SetShown(shown)
	frame.NameText:SetShown(settings.showName)
	frame.HpText:SetShown(settings.showHpText)
end

function GroupFrames.ApplyBarTextures(child, settings)
	local texture = BUI.Tools.ResolveBarTexture(settings.statusbarTexture)
	child.Health:SetStatusBarTexture(texture)
	child.Health.bg:SetTexture(texture)
	child.Health.Deficit:SetTexture(texture)
	child.Power:SetStatusBarTexture(texture)
	child.Power.bg:SetTexture(texture)
	ApplyFillDirection(child.Health, settings)
end

local function RangeOverride(self)
	local unit = self.unit
	if not unit then return end
	local element = self.Range

	if UnitIsUnit(unit, "player") then
		self:SetAlpha(element.insideAlpha)
		return
	end
	if not UnitIsConnected(unit) then
		self:SetAlpha(element.fadeOffline and element.outsideAlpha or element.insideAlpha)
		return
	end
	if not element.rangeFade then
		self:SetAlpha(element.insideAlpha)
		return
	end

	local inRange = UnitInRange(unit)
	self:SetAlphaFromBoolean(inRange, element.insideAlpha, element.outsideAlpha)
end

local function BuildRangeFade(frame)
	local rangeSettings = GroupFrames.GetDB().range
	frame.Range = {
		insideAlpha  = rangeSettings.insideAlpha,
		outsideAlpha = rangeSettings.outsideAlpha,
		rangeFade    = rangeSettings.enabled,
		fadeOffline  = rangeSettings.fadeOffline,
		Override     = RangeOverride,
	}
	frame:RegisterEvent("UNIT_PHASE", RangeOverride)
end

local function TankOrHealer()
	local role = Util.PlayerSpecRole()
	return role == "TANK" or role == "HEALER"
end

local function UpdateAggro(frame, _, unit)
	if unit and unit ~= frame.unit then return end
	local outline = frame.ThreatIndicator
	if outline.wanted and frame.unit then
		outline._bluEmpty = false
		outline:TrackThreat(frame.unit)
	elseif not outline._bluEmpty then
		outline._bluEmpty = true
		outline:Empty()
	end
end

local function BuildAggro(frame)
	local outline = BUI.Tools.AggroOutline(frame, GroupFrames.Layers.aggro)
	outline.Override = UpdateAggro
	frame.ThreatIndicator = outline
end

function GroupFrames.ApplyAggroToChild(child, settings)
	local outline = child.ThreatIndicator
	if not outline then return end
	local aggro = settings.aggroBorder
	local color = aggro.color
	outline:SetLook(color[1], color[2], color[3], color[4], aggro.thickness)
	outline.wanted = aggro.enabled and (not aggro.tankOrHealerOnly or TankOrHealer())
	UpdateAggro(child)
end

local function RefreshAggro()
	local party = GroupFrames.GetDB().party
	GroupFrames.EachPartyChild(function(child) GroupFrames.ApplyAggroToChild(child, party) end)
end

BUI.Events:RegisterUnit("PLAYER_SPECIALIZATION_CHANGED", "player", "GroupFrames.Aggro", RefreshAggro)

function GroupFrames.RefreshRange()
	local rangeSettings = GroupFrames.GetDB().range
	local function ApplyToChild(child)
		local range = child.Range
		if not range then return end
		range.insideAlpha  = rangeSettings.insideAlpha
		range.outsideAlpha = rangeSettings.outsideAlpha
		range.rangeFade    = rangeSettings.enabled
		range.fadeOffline  = rangeSettings.fadeOffline
		RangeOverride(child)
	end
	GroupFrames.EachChild(ApplyToChild)
end

local CLICK_MODES = {
	down = { "AnyDown" },
	up   = { "AnyUp" },
	both = { "AnyDown", "AnyUp" },
}

local function SetClicks(frame, mode)
	if frame._bluClicksMode == mode then return end
	frame:RegisterForClicks(unpack(CLICK_MODES[mode]))
	frame._bluClicksMode = mode
end

function GroupFrames.RefreshClickMode()
	GroupFrames.AfterCombat(function()
		local mode = GroupFrames.GetDB().clickMode
		GroupFrames.EachChild(function(child) SetClicks(child, mode) end)
	end, "GF.ClickMode")
end

local function ApplySecureClicks(frame)
	if InCombatLockdown() then GroupFrames.AfterCombat(function() ApplySecureClicks(frame) end, "GF.SecureClicks:" .. tostring(frame)); return end
	if frame:GetFrameStrata() ~= "LOW" then frame:SetFrameStrata("LOW") end
	SetClicks(frame, GroupFrames.GetDB().clickMode)
end

local function TooltipAnchor(frame)
	if GroupFrames.SettingsForFrame(frame).showUnitTooltips then return frame end
end

local ShowClicks = function(self)
	if self._bluClicksMode == GroupFrames.GetDB().clickMode and self:GetFrameStrata() == "LOW" then return end
	C_Timer.After(0, function() ApplySecureClicks(self) end)
end

local function GroupFrameStyle(frame, unit)
	C_Timer.After(0, function() ApplySecureClicks(frame) end)

	BUI.Tools.HookUnitTooltip(frame, TooltipAnchor)

	BuildBackdrop(frame, unit)
	BuildHealth(frame, unit)
	BuildPower(frame, unit)
	BuildText(frame, unit)
	BuildAbsorb(frame, unit)
	GroupFrames.BuildIndicators(frame)
	GroupFrames.BuildSelection(frame, unit)
	if GroupFrames.SectionForFrame(frame) == "party" then BuildAggro(frame) end
	BuildRangeFade(frame)
	GroupFrames.BuildKeystone(frame, unit)

	frame.PreUpdate = SyncUnitClass
end

GroupFrames.Style = GroupFrameStyle

local UnitChanged = function(frame, unit)
	if unit then
		SyncUnitClass(frame)
		PostUpdateHealthColor(frame.Health, frame.unit)
	end
	GroupFrames.RebindAuraUnit(frame, unit)
end

local function OnAttributeChanged(frame, name, value)
	if name ~= "unit" then return end
	UnitChanged(frame, value)
end

BUI.oUF:RegisterInitCallback(function(frame)
	if frame.style ~= GroupFrames.STYLE_NAME then return end
	frame:HookScript("OnAttributeChanged", OnAttributeChanged)
	frame:HookScript("OnShow", ShowClicks)
	local settings = GroupFrames.SettingsForFrame(frame)
	GroupFrames.ApplyGeometry(frame, settings)
	GroupFrames.ApplyAggroToChild(frame, settings)
	GroupFrames.ApplyIndicatorsToChild(frame, settings)
end)

BUI.Perf.Track('GroupFrames.OnAttributeChanged', OnAttributeChanged)
BUI.Perf.Track('GroupFrames.ShowClicks', ShowClicks)
BUI.Perf.Track('GroupFrames.ApplySecureClicks', ApplySecureClicks)
