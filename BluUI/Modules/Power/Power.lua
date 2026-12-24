local _, BUI = ...

local Primary = {}
BUI.Power.Primary = Primary

local Anchor = BUI.Anchor
local ClassPowers = BUI.ClassPowers
local Events = BUI.Events
local Pixel = BUI.Pixel
local Prediction = BUI.PowerPrediction
local SafeNum = BUI.Tools.SafeNum
local Shared = BUI.Power.Shared
local ReadColor = Shared.ReadColor

local MANA = Enum.PowerType.Mana
local EVENT_KEY = 'Power'

local _, playerClass = UnitClass('player')
local frame, text, box, barText, deficit, prediction
-- all of these are set by Style
local powerType, anchorWidth, lowPowerCurve
local fillAlpha = 1
-- what's on the bar now, nil makes the next event repaint
local shownPower, shownMax
local shownForm

local function GetDB() return BUI.Power.GetPrimaryDB() end
local function Spot() return Anchor.ModePos(GetDB(), not GetDB().barMode) end

local function BarColor(settings)
	if settings.classColorPower then
		local color = RAID_CLASS_COLORS[playerClass]
		return color.r, color.g, color.b
	end
	local key = BUI.Colors.PowerKey(powerType)
	if key then return BUI.Colors.Get(key) end
	return ReadColor(settings, 'barColor')
end

local function UpdateOpacity()
	frame:SetAlpha(BUI.Visibility.GetContextualOpacity('PowerBar') / 100)
end

local function ShowValue(label, settings, power)
	if powerType == MANA then
		local percent = UnitPowerPercent('player', MANA, false, CurveConstants.ScaleTo100)
		label:SetFormattedText(settings.hidePercentSign and '%.0f' or '%.0f%%', percent)
	else
		label:SetFormattedText('%d', power)
	end
	label:Show()
end

local function LowPowerColor()
	return UnitPowerPercent('player', powerType, false, lowPowerCurve):GetRGB()
end

local function Update()
	local settings = GetDB()
	local power = UnitPower('player', powerType)
	box:SetShown(settings.barMode)
	text:SetShown(not settings.barMode)
	if not settings.barMode then
		ShowValue(text, settings, power)
		if lowPowerCurve then text:SetTextColor(LowPowerColor()) end
		return
	end

	box.bar:SetMinMaxValues(0, UnitPowerMax('player', powerType))
	box.bar:SetValue(power)
	if lowPowerCurve then
		local red, green, blue = LowPowerColor()
		box.bar:GetStatusBarTexture():SetVertexColor(red, green, blue, fillAlpha)
	end
	if settings.barHideText then return barText:Hide() end
	ShowValue(barText, settings, power)
end

-- fires for every power you have, and also when nothing changed
local function OnPower(_, _, token)
	if token ~= ClassPowers.PowerToken(powerType) then return end
	local power, max = SafeNum(UnitPower('player', powerType)), SafeNum(UnitPowerMax('player', powerType))
	if power and max and power == shownPower and max == shownMax then return end
	shownPower, shownMax = power, max
	Update()
end

local function StyleNumber(settings)
	lowPowerCurve = Shared.LowPowerCurve(settings, ReadColor(settings, 'textColor'))
	Pixel.ApplyFont(text, settings.textSize, BUI.GetPowerFont())
	text:SetTextColor(ReadColor(settings, 'textColor'))
	if BUI.Power.Container.HasMember('primary') then return frame:SetSize(Pixel.Scale(120), settings.textSize) end

	local padding = Shared.IsAnchored(settings, true) and 0 or 20
	frame:SetSize(Pixel.Scale(120 + padding), Pixel.Scale(50 + padding))
end

local function StyleBarText(settings)
	local x, y = Pixel.Scale(settings.barTextOffsetX), settings.barTextOffsetY
	Pixel.ApplyFont(barText, settings.barTextSize, BUI.GetPowerFont())
	barText:SetTextColor(ReadColor(settings, 'barTextColor'))
	barText:ClearAllPoints()
	if settings.barTextAbove then
		barText:SetPoint('BOTTOM', box, 'TOP', x, Pixel.Scale(2 + y))
	else
		barText:SetPoint('CENTER', box, 'CENTER', x, Pixel.Scale(y))
	end
end

-- the see through bar only has a background where it's empty, or the fill would sit on top of it
local function StyleDeficit(settings)
	local fill = box.bar:GetStatusBarTexture()
	deficit:SetPoint('TOPLEFT', fill, 'TOPRIGHT')
	deficit:SetPoint('BOTTOMLEFT', fill, 'BOTTOMRIGHT')
	deficit:SetPoint('RIGHT')
	deficit:SetColorTexture(ReadColor(settings, 'barBgColor'))
	deficit:SetShown(settings.transparentBar)
end

local function StyleBar(settings)
	local width, height = anchorWidth or Pixel.Scale(settings.barWidth), Pixel.Scale(settings.barHeight)
	local isTransparent = settings.transparentBar
	box:SetSize(width, height)
	frame:SetSize(width, height)

	local red, green, blue, alpha = ReadColor(settings, 'barBgColor')
	local edge = Shared.StyleBar(box, settings, red, green, blue, isTransparent and 0 or alpha)
	red, green, blue = BarColor(settings)
	fillAlpha = isTransparent and settings.barFillOpacity / 100 or 1
	box.bar:SetStatusBarColor(red, green, blue, fillAlpha)
	lowPowerCurve = Shared.LowPowerCurve(settings, red, green, blue)

	Prediction.Restyle(prediction, BUI.GetGlobalTexture(), ReadColor(settings, 'predictionColor'))
	StyleDeficit(settings)
	StyleBarText(settings)
	Shared.StyleTicks(box, settings, edge)
end

local function Style()
	local settings = GetDB()
	powerType = ClassPowers.GetPrimaryPowerType()
	anchorWidth = Anchor.GetAnchorWidth(frame, settings)
	shownPower = nil
	frame:SetFrameStrata(settings.barMode and 'LOW' or settings.frameStrata)
	barText:GetParent():SetFrameStrata(settings.textStrata)
	if settings.barMode then StyleBar(settings) else StyleNumber(settings) end
end

local function Restyle()
	if not frame or not GetDB().enabled then return end
	Anchor.ApplyPosition(frame, Spot())
	Style()
end

local function Build()
	if frame then return end
	frame = Shared.NewFrame('BUI_PowerBar', Spot, function() Primary.SetLocked(true) end)
	text = frame:CreateFontString(nil, 'OVERLAY')
	text:SetPoint('CENTER')
	box = Shared.NewBar(frame)
	box:SetPoint('CENTER')
	deficit = box.bar:CreateTexture(nil, 'BACKGROUND')
	barText = Shared.NewText(box, 150)
	prediction = Prediction.Attach(box.bar, {
		enabled = function() return GetDB().showPrediction end,
		powerType = function() return powerType end,
	})
end

local function ShowForForm()
	shownForm = GetShapeshiftFormID()
	Update()
	frame:SetShown(not ClassPowers.IsPrimaryHiddenForForm())
end

local function OnPowerType()
	if ClassPowers.GetPrimaryPowerType() ~= powerType then Style() end
	ShowForForm()
end

-- this one fires a lot without the form changing
local function OnForm()
	if GetShapeshiftFormID() ~= shownForm then OnPowerType() end
end

local function OnWorld()
	ClassPowers.UpdateSpecID()
	-- the spec isn't always known at login
	if ClassPowers.IsPrimaryOff() then return Primary.Apply() end
	Style()
	ShowForForm()
	-- not everything is in yet, do it once more when the first auras show up
	Events:RegisterUnit('UNIT_AURA', 'player', EVENT_KEY, function()
		Events:Unregister('UNIT_AURA', EVENT_KEY)
		Style()
		ShowForForm()
	end)
end

local function WatchEvents()
	Events:RegisterUnit('UNIT_POWER_FREQUENT', 'player', EVENT_KEY, OnPower)
	Events:RegisterUnit('UNIT_MAXPOWER', 'player', EVENT_KEY, Update)
	Events:RegisterUnit('UNIT_DISPLAYPOWER', 'player', EVENT_KEY, OnPowerType)
	Events:Register('PLAYER_ENTERING_WORLD', EVENT_KEY, OnWorld)
	if not ClassPowers.IsDruid() then return end
	Events:Register('UPDATE_SHAPESHIFT_FORM', EVENT_KEY, OnForm)
	Events:Register('UPDATE_SHAPESHIFT_FORMS', EVENT_KEY, OnPowerType)
end

local function Disable()
	Events:UnregisterAll(EVENT_KEY)
	BUI.Visibility.Unregister('PowerBar')
	if not frame then return end
	frame:Hide()
	Prediction.SetActive(prediction, false)
end

function Primary.Apply()
	local settings = GetDB()
	if not settings.enabled or ClassPowers.IsPrimaryOff() or not BUI.IsModuleEnabled('power') then return Disable() end

	Build()
	WatchEvents()
	BUI.Visibility.Register('PowerBar', UpdateOpacity, true)
	UpdateOpacity()
	Restyle()
	Prediction.SetActive(prediction, settings.barMode and settings.showPrediction)
	BUI.Dragging.SetLocked(frame, settings.locked)
	ShowForForm()
end

function Primary.SetLocked(locked)
	if not frame then return end
	GetDB().locked = locked
	BUI.Dragging.SetLocked(frame, locked)
	BUI.NotifyModuleChange('powerBar')
end

local function OnAnchorChanged()
	local settings = GetDB()
	local spot = Spot()
	if not settings.enabled or not Anchor.ShouldRefreshOnAnchorChange(spot) then return end
	Anchor.ApplyPosition(frame, spot)
	if Anchor.GetAnchorWidth(frame, settings) ~= anchorWidth then Style() end
end

Events:OnLogin('PowerBar', function()
	-- other things can be anchored to it, so it exists even when it's off
	Build()
	Anchor.RegisterCallback('PowerBar', OnAnchorChanged)
	Pixel.OnScaleChange('PowerBar', Restyle)
	Primary.Apply()
	C_Timer.After(0, Restyle)
end, 'power')
