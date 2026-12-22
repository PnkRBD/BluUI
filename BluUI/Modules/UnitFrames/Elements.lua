local _, BUI = ...

local UnitFrames = BUI.UnitFrames
local Pixel = BUI.Pixel
local SetColorTex = BUI.Tools.SetColorTex
local TextSetting = UnitFrames.TextSetting

local TEXT_MARGIN = { x = 4, y = 1 }

function UnitFrames.StyleBar(bar)
	bar:SetStatusBarTexture(UnitFrames.GetTexture())
	bar:GetStatusBarTexture():SetTexCoord(0.01, 0.99, 0.01, 0.99)
end

local function EdgeSize()
	return Pixel.Scale(Pixel.ClampBorder(UnitFrames.GetSettings().borderSize))
end

local function FrameSize(unitSettings)
	return Pixel.Scale(unitSettings.width), BUI.Anchor.GetAnchorHeight(unitSettings) or Pixel.Scale(unitSettings.height)
end

local function LayoutBars(frame, unitSettings, height)
	local edge = EdgeSize()
	local powerHeight = Pixel.Scale(unitSettings.powerHeight)

	local health = frame.Health
	health:ClearAllPoints()
	health:SetPoint('TOPLEFT', frame, 'TOPLEFT', edge, -edge)
	health:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -edge, -edge)
	if unitSettings.showPower then
		local healthHeight = height - edge * 3 - powerHeight
		health:SetHeight(healthHeight)

		local separator = frame.PowerBorderFrame
		separator:SetHeight(edge)
		separator:ClearAllPoints()
		separator:SetPoint('TOPLEFT', frame, 'TOPLEFT', edge, -(edge + healthHeight))
		separator:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -edge, -(edge + healthHeight))
	else
		health:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -edge, edge)
	end

	local power = frame.Power
	power:ClearAllPoints()
	power:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', edge, edge)
	power:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -edge, edge)
	power:SetHeight(powerHeight)
end

local function FitNameWidth(frame)
	local width = frame.TextOverlay:GetWidth()
	if width > 0 then frame.Name:SetWidth(width - 8) end
end

-- its anchor got taller, so the bars have to follow
function UnitFrames.FitAnchoredHeight(frame)
	local unitSettings = UnitFrames.GetUnitSettings(frame.unitType)
	local width, height = FrameSize(unitSettings)
	frame:SetSize(width, height)
	UnitFrames.ApplyPosition(frame)
	LayoutBars(frame, unitSettings, height)
	FitNameWidth(frame)
	if frame.Castbar then BUI.CastBar.RepositionCastbar(frame, frame.unitType) end
end

local function StyleBackground(frame, settings)
	local isPet = frame.unitType == 'pet'
	local color = isPet and settings.petBgColor or settings.bgColor
	local powerColor = isPet and settings.petPowerBgColor or settings.powerBgColor or color
	local edge = EdgeSize()

	SetColorTex(frame.FrameBG, color[1], color[2], color[3], settings.transparentHealth and 0 or color[4])
	frame.FrameBG:ClearAllPoints()
	frame.FrameBG:SetPoint('TOPLEFT', frame, 'TOPLEFT', edge, -edge)
	frame.FrameBG:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -edge, edge)
	SetColorTex(frame.PowerBG, unpack(powerColor, 1, 4))

	-- a see through health bar needs its own background for the missing part
	SetColorTex(frame.Health.Deficit, unpack(settings.bgColor, 1, 4))
	frame.Health.Deficit:SetShown(settings.transparentHealth)
end

local function StyleBorder(frame, settings)
	local red, green, blue, alpha = UnitFrames.BorderColor(frame.unitType, InCombatLockdown())
	Pixel.ApplyBorder(frame, settings.borderSize, red, green, blue, alpha)
	SetColorTex(frame.PowerBorder, red, green, blue, alpha)
end

local function StylePower(frame, settings, unitSettings)
	local power, shown = frame.Power, unitSettings.showPower
	power.colorPower = settings.classColorPower
	if not shown then
		frame:DisableElement('Power')
	elseif not frame:IsElementEnabled('Power') then
		frame:EnableElement('Power')
		power:ForceUpdate()
	end
	power:SetShown(shown)
	frame.PowerBG:SetShown(shown)
	frame.PowerBorderFrame:SetShown(shown)

	if not power.prediction then return end
	BUI.PowerPrediction.Restyle(power.prediction, UnitFrames.GetTexture(), unpack(unitSettings.powerPredictionColor, 1, 4))
	BUI.PowerPrediction.SetActive(power.prediction, unitSettings.powerPrediction)
end

local function StyleAbsorb(frame, bar, settings, prefix)
	UnitFrames.ApplyAbsorbVisual(bar, settings[prefix .. 'Overlay'], settings[prefix .. 'Color'])
	UnitFrames.AnchorAbsorb(bar, frame.Health, frame.Health:GetStatusBarTexture(), settings[prefix .. 'Direction'])
	bar:SetShown(settings[prefix .. 'Enabled'])
end

local function StyleAbsorbs(frame, settings)
	StyleAbsorb(frame, frame.Absorb, settings, 'shield')
	StyleAbsorb(frame, frame.HealAbsorb, settings, 'healAbsorb')
	UnitFrames.ApplyAbsorbVisual(frame.AbsorbBars.Overflow, settings.shieldOverlay, settings.shieldColor, 1)
	UnitFrames.SetAbsorbOverflow(frame, settings.shieldEnabled and settings.shieldDirection == 'right')
end

local function StyleText(fontString, parent, unitSettings, prefix)
	Pixel.ApplyFont(fontString, TextSetting(unitSettings, prefix .. 'TextSize'), UnitFrames.GetFont())
	local point, relativePoint, marginX, marginY, justify = BUI.Tools.ResolvePlacement(TextSetting(unitSettings, prefix .. 'Position'), TEXT_MARGIN.x, TEXT_MARGIN.y)
	local x = TextSetting(unitSettings, prefix .. 'OffsetX') + marginX
	local y = TextSetting(unitSettings, prefix .. 'OffsetY') + marginY
	fontString:ClearAllPoints()
	fontString:SetPoint(point, parent, relativePoint, Pixel.Scale(x), Pixel.Scale(y))
	fontString:SetJustifyH(justify)
end

local function StyleLevel(frame, settings, unitSettings)
	local level, position = frame.LevelText, settings.levelPosition
	Pixel.ApplyFont(level, settings.levelTextSize, UnitFrames.GetFont())
	level:ClearAllPoints()
	level:SetPoint(position, frame, position, Pixel.Scale(settings.levelOffsetX), Pixel.Scale(settings.levelOffsetY))
	level:SetJustifyH(position:match('LEFT') or position:match('RIGHT') or 'CENTER')
	level:SetShown(settings.showLevel and not unitSettings.hideLevel)
end

local function StyleTexts(frame, settings, unitSettings)
	StyleText(frame.Name, frame.TextOverlay, unitSettings, 'name')
	StyleText(frame.HealthText, frame.TextOverlay, unitSettings, 'health')
	StyleText(frame.StatusText, frame.TextOverlay, unitSettings, 'status')
	StyleText(frame.PowerText, frame.Power, unitSettings, 'power')
	StyleLevel(frame, settings, unitSettings)
	FitNameWidth(frame)

	frame.HealthText:SetTextColor(unpack(settings.healthTextColor, 1, 3))
	frame.PowerText:SetTextColor(unpack(settings.powerTextColor, 1, 3))
	frame.Name:SetShown(unitSettings.showName)
	frame.HealthText:SetShown(unitSettings.showHealthText)
	frame.StatusText:SetShown(unitSettings.showStatusText)
	frame.PowerText:SetShown(unitSettings.showPower and unitSettings.showPowerText)
end

local function PlaceGroupIcon(frame, icon, settings)
	local point, size = settings.leaderIconPosition, Pixel.Scale(settings.leaderIconSize)
	icon.muted = not settings.leaderIconEnabled
	icon:SetSize(size, size)
	icon:ClearAllPoints()
	icon:SetPoint(point, frame, point, Pixel.Scale(settings.leaderIconOffsetX), Pixel.Scale(settings.leaderIconOffsetY))
	icon:ForceUpdate()
end

local function StyleIcons(frame, settings, unitSettings)
	local marker = frame.RaidTargetIndicator
	marker.muted = settings.raidIconMode == 'off' or unitSettings.hideRaidIcon
	marker:SnapSize(settings.raidIconSize)
	marker:ClearAllPoints()
	marker:SetPoint('CENTER', frame, settings.raidIconPosition, Pixel.Scale(settings.raidIconOffsetX), Pixel.Scale(settings.raidIconOffsetY))
	if marker.muted then marker:Hide() end

	PlaceGroupIcon(frame, frame.LeaderIndicator, settings)
	PlaceGroupIcon(frame, frame.AssistantIndicator, settings)
end

local function StyleCastbar(frame)
	if not frame.Castbar then return end
	if frame.bossIndex then
		BUI.CastBar.ApplyBossCastbar(frame, frame.bossIndex)
	else
		BUI.CastBar.ApplyCastbar(frame, frame.unitType)
	end
end

function UnitFrames.ApplySettings(frame)
	local settings, unitSettings = UnitFrames.GetSettings(), UnitFrames.GetUnitSettings(frame.unitType)
	local width, height = FrameSize(unitSettings)

	frame:SetSize(width, height)
	if not frame.staged then UnitFrames.ApplyPosition(frame) end
	UnitFrames.ApplyFrameOpacity(frame, BUI.Visibility.GetContextualOpacity('UnitFrames') / 100)

	LayoutBars(frame, unitSettings, height)
	UnitFrames.StyleBar(frame.Health)
	UnitFrames.StyleBar(frame.Power)
	frame.Health.smoothing = UnitFrames.GetBarSmoothing()
	frame.Power.smoothing = UnitFrames.GetBarSmoothing()

	StyleBorder(frame, settings)
	StyleBackground(frame, settings)
	StylePower(frame, settings, unitSettings)
	StyleAbsorbs(frame, settings)
	StyleTexts(frame, settings, unitSettings)
	StyleIcons(frame, settings, unitSettings)
	StyleCastbar(frame)
	if frame.bossIndex and not frame.staged then UnitFrames.ApplyBossOutlines(frame) end

	if frame.frozen then return end
	UnitFrames.TagFontStrings(frame)
	if UnitFrames.AURA_UNITS[frame.unitType] then UnitFrames.RefreshAuraLayout(frame) end
	frame:UpdateAllElements('SettingsRefresh')
end
