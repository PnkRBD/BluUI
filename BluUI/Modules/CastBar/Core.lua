local _, BUI = ...

BUI.CastBar = {}
local CastBar = BUI.CastBar
local Pixel = BUI.Pixel
local UnpackColor = BUI.UnpackColor
local IsSecret = BUI.Tools.IsSecretValue

local TimeProperty = Enum.DurationTextBindingProperty

local TEXT_INSET = 4
local DECIMALS_UNDER = 60
local END_HOLD = 0.5
-- one letter, accents and all
local LETTER = '[^\128-\191][\128-\191]*'

local boxes = {}

function CastBar.GetSettings(barType)
	return BUI.GetDB().castBars[barType]
end

-- the options page draws its sample bar with this too
function CastBar.StyleText(bar, name, time, settings)
	local font = BUI.GetFontByName(settings.font)
	local offsetY = -Pixel.Scale(settings.textOffsetY)
	for _, text in ipairs({ name, time }) do
		Pixel.ApplyFont(text, settings.textSize, font)
		text:SetTextColor(unpack(settings.textColor))
		text:SetWordWrap(false)
		text:ClearAllPoints()
	end
	time:SetPoint('RIGHT', bar, 'RIGHT', Pixel.Scale(settings.textOffsetX - TEXT_INSET), offsetY)
	name:SetPoint('LEFT', bar, 'LEFT', Pixel.Scale(TEXT_INSET + settings.textOffsetX), offsetY)
	name:SetPoint('RIGHT', time, 'LEFT', -Pixel.Scale(TEXT_INSET), 0)
end

local function StyleTime(castbar, settings)
	local formatter = BUI.TimeFormat.GetFormatter(DECIMALS_UNDER)
	local property = settings.countdown and TimeProperty.RemainingDuration or TimeProperty.ElapsedDuration
	local parts = { { property = property, formatter = formatter } }
	if settings.showTotalTime then parts[2] = { property = TimeProperty.TotalDuration, formatter = formatter } end
	castbar.Time.binding:SetTextFormat(settings.showTotalTime and '{} / {}' or '{}', parts)
end

local function DrawBackdrop(frame, settings)
	local red, green, blue, alpha = UnpackColor(settings.bgColor)
	local edgeRed, edgeGreen, edgeBlue, edgeAlpha = UnpackColor(settings.borderColor)
	Pixel.SetTemplate(frame, red, green, blue, alpha, edgeRed, edgeGreen, edgeBlue, edgeAlpha, settings.borderSize)
end

function CastBar.Style(castbar, settings)
	local box, iconBox = castbar.box, castbar.iconBox
	local height = Pixel.ScaleEven(settings.height)
	local edge = Pixel.Scale(settings.borderSize)

	DrawBackdrop(box, settings)
	castbar:ClearAllPoints()
	castbar:SetPoint('TOPLEFT', box, 'TOPLEFT', edge, -edge)
	castbar:SetPoint('BOTTOMRIGHT', box, 'BOTTOMRIGHT', -edge, edge)
	castbar:SetStatusBarTexture(BUI.Tools.ResolveBarTexture(settings.texture))

	iconBox:SetShown(settings.showIcon)
	iconBox:SetSize(height, height)
	iconBox:ClearAllPoints()
	iconBox:SetPoint('RIGHT', box, 'LEFT', -Pixel.PixelSize(1), 0)
	castbar.Icon:SetSize(height - edge * 2, height - edge * 2)
	if settings.borderSize > 0 then DrawBackdrop(iconBox, settings) else iconBox:SetBackdrop(nil) end

	CastBar.StyleText(castbar, castbar.Text, castbar.Time, settings)
	StyleTime(castbar, settings)
end

function CastBar.BarColor(castbar, settings)
	if castbar.bossIndex then
		return settings.useIndividualColors and settings.bossColors[castbar.bossIndex] or settings.barColor
	end
	local spellID = castbar.spellID
	local spellColor = settings.useSpellColors and not IsSecret(spellID) and settings.spellColors[spellID]
	if spellColor then return spellColor end

	local red, green, blue
	if settings.useClassColor then red, green, blue = BUI.Tools.GetUnitClassColor(castbar.barType) end
	return red and { red, green, blue, 1 } or settings.barColor
end

local function TargetName(unit)
	if C_Secrets.CanCompareUnitTokens(unit, 'player') and UnitIsUnit(unit, 'player') then return '|cffff2020YOU|r' end
	local name = UnitName(unit)
	local red, green, blue = BUI.Tools.GetUnitClassColor(unit)
	return red and CreateColor(red, green, blue):WrapTextInColorCode(name) or name
end

local function ShortName(name, limit)
	if not limit then return name end
	-- can't count letters in a hidden name, only chop it
	if IsSecret(name) then return BUI.Tools.TruncateName(name, limit) end
	return name:match('^' .. LETTER:rep(limit)) or name
end

local function WriteName(castbar, settings, unit)
	local name = ShortName(castbar.spellName, settings.spellNameMaxLength)
	local target = unit .. 'target'
	if settings.showCastTarget and (IsSecret(name) or name ~= '') and UnitExists(target) then
		name = ('%s > %s'):format(name, TargetName(target))
	end
	castbar.Text:SetText(name)
end

local function StartCast(castbar, unit)
	local settings = CastBar.GetSettings(castbar.barType)
	local color = CastBar.BarColor(castbar, settings)
	if castbar.kick then
		CastBar.TrackKicks(castbar, settings, color, unit)
	else
		castbar:SetStatusBarColor(unpack(color))
		CastBar.StartStageColors(castbar, settings)
	end
	CastBar.ShowChannelTicks(castbar, settings)

	WriteName(castbar, settings, unit)
	castbar.Text:SetShown(settings.showSpellName)
	castbar.Time:SetShown(settings.showTimer)
	castbar.box:Show()
end

local function EndCast(castbar)
	if castbar.kick then CastBar.ForgetKicks(castbar) else CastBar.StopStageColors(castbar) end
end

local function FailCast(castbar)
	EndCast(castbar)
	if not castbar.bossIndex then castbar:SetStatusBarColor(0.8, 0.2, 0.2, 1) end
end

local function InterruptCast(castbar)
	EndCast(castbar)
	castbar:SetStatusBarColor(1, 0, 0, 1)
end

-- oUF asks this before it touches the bar. while a sample cast is painted on it a real cast stays off,
-- and a refresh of the frame doesn't put it away for having no cast
local function TakesCasts(castbar, unit)
	local frame = castbar.__owner
	return frame.__unit == unit and not BUI.UnitFrames.HasSampleCast(frame)
end

local function OnHide(castbar)
	EndCast(castbar)
	CastBar.HideStages(castbar)
	CastBar.HideChannelTicks(castbar)
	castbar.box:Hide()
end

-- hiding the bar alone isn't enough, OnHide doesn't run when the unit frame is already gone
function CastBar.Hide(castbar)
	castbar.holdTime = nil
	castbar:Hide()
	castbar.box:Hide()
end

local function BoxOpacity()
	return BUI.Visibility.GetContextualOpacity('CastBars') / 100
end

function CastBar.Build(frame, level, name)
	local box = CreateFrame('Frame', name, frame, 'BackdropTemplate')
	box:SetFrameLevel(level)
	box:SetIgnoreParentAlpha(true)
	box:SetAlpha(BoxOpacity())
	box:Hide()
	boxes[#boxes + 1] = box

	local iconBox = CreateFrame('Frame', nil, box, 'BackdropTemplate')
	local icon = iconBox:CreateTexture(nil, 'ARTWORK')
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetPoint('CENTER')

	local castbar = CreateFrame('StatusBar', nil, box)
	castbar:SetFrameLevel(level + 1)
	local textLayer = CreateFrame('Frame', nil, box)
	textLayer:SetFrameLevel(level + 20)

	local spellName = textLayer:CreateFontString(nil, 'OVERLAY')
	spellName:SetJustifyH('LEFT')
	local time = textLayer:CreateFontString(nil, 'OVERLAY')
	time:SetJustifyH('RIGHT')

	castbar.box, castbar.iconBox, castbar.textLayer = box, iconBox, textLayer
	castbar.barType, castbar.bossIndex = frame.unitType, frame.bossIndex
	castbar.channelTicks = {}
	-- oUF looks for these by name
	castbar.Icon, castbar.Text, castbar.Time = icon, spellName, time
	castbar.timeToHold = END_HOLD
	castbar.ShouldShow = TakesCasts
	castbar.PostCastStart = StartCast
	castbar.PostCastStop = EndCast
	castbar.PostCastFail = FailCast
	castbar.PostCastInterrupted = InterruptCast
	castbar:HookScript('OnHide', OnHide)
	castbar:HookScript('OnSizeChanged', CastBar.PlaceChannelTicks)

	-- a cast can start before the settings are in, and text without a font errors
	CastBar.StyleText(castbar, spellName, time, CastBar.GetSettings(castbar.barType))
	frame.Castbar = castbar
	return castbar
end

BUI.Visibility.Register('CastBars', function()
	local opacity = BoxOpacity()
	for _, box in ipairs(boxes) do box:SetAlpha(opacity) end
end, true)
