local _, BUI = ...

local BuffTracking = BUI.BuffTracking
local BeastCycle = BuffTracking.BeastCycle
local Display = BuffTracking.Display
local Hunter = BuffTracking.Hunter
local Engine = BUI.AuraEngine
local Events = BUI.Events
local Pixel = BUI.Pixel

if not Hunter.PlayerIsHunter then return end

local WHITE = 'Interface\\Buttons\\WHITE8X8'
local QUESTION_MARK = 134400
local GLOW_THICKNESS = 2
local HOWL_COLOR = { r = 0.95, g = 0.78, b = 0.35 }
-- border is how bright the beast color gets
local LOOKS = {
	active = { alpha = 1, border = 1, borderAlpha = 1 },
	preview = { alpha = 0.85, border = 0.7, borderAlpha = 0.85 },
	inactive = { alpha = 0.35, border = 0, borderAlpha = 1, gray = true },
}

local root, current, upcoming
local swipe, swipeSize, swipeStamp
-- nil while hidden, so coming back on screen doesn't flash
local lastPhase, lastBeast

local function GetSettings() return BUI.GetDB().packLeader end

local function BeastIcon(parent)
	local icon = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	local black = icon:CreateTexture(nil, 'BACKGROUND')
	black:SetAllPoints()
	BUI.Tools.SetColorTex(black, 0, 0, 0, 1)
	icon.art = icon:CreateTexture(nil, 'ARTWORK')
	icon.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	return icon
end

local function SizeIcon(icon, size)
	local edge = Pixel.PixelSize(1)
	icon:SetSize(size, size)
	icon.art:SetPoint('TOPLEFT', edge, -edge)
	icon.art:SetPoint('BOTTOMRIGHT', -edge, edge)
end

local function PaintIcon(icon, spellID, color, look)
	icon.art:SetTexture(C_Spell.GetSpellTexture(spellID) or QUESTION_MARK)
	icon.art:SetAlpha(look.alpha)
	icon.art:SetDesaturated(look.gray == true)
	Pixel.ApplyBorder(icon, 1, color.r * look.border, color.g * look.border, color.b * look.border, look.borderAlpha)
end

local function GlowEdge(glow, point, x, y, otherPoint, otherX, otherY)
	local edge = glow:CreateTexture(nil, 'OVERLAY')
	edge:SetTexture(WHITE)
	edge:SetBlendMode('ADD')
	edge:SetPoint(point, x, y)
	edge:SetPoint(otherPoint, otherX, otherY)
	table.insert(glow.edges, edge)
	return edge
end

local function AddGlow(icon)
	local glow = CreateFrame('Frame', nil, icon)
	glow:SetAllPoints()
	glow:Hide()
	glow.edges = {}
	GlowEdge(glow, 'TOPLEFT', 0, 0, 'TOPRIGHT', 0, 0):SetHeight(GLOW_THICKNESS)
	GlowEdge(glow, 'BOTTOMLEFT', 0, 0, 'BOTTOMRIGHT', 0, 0):SetHeight(GLOW_THICKNESS)
	GlowEdge(glow, 'TOPLEFT', 0, -GLOW_THICKNESS, 'BOTTOMLEFT', 0, GLOW_THICKNESS):SetWidth(GLOW_THICKNESS)
	GlowEdge(glow, 'TOPRIGHT', 0, -GLOW_THICKNESS, 'BOTTOMRIGHT', 0, GLOW_THICKNESS):SetWidth(GLOW_THICKNESS)

	glow.pulse = glow:CreateAnimationGroup()
	glow.pulse:SetLooping('BOUNCE')
	local fade = glow.pulse:CreateAnimation('Alpha')
	fade:SetFromAlpha(0.15)
	fade:SetToAlpha(1)
	fade:SetDuration(0.4)
	fade:SetSmoothing('IN_OUT')
	icon.glow = glow
end

local function AddFlash(icon)
	icon.flash = icon:CreateTexture(nil, 'OVERLAY', nil, 7)
	icon.flash:SetTexture(WHITE)
	icon.flash:SetBlendMode('ADD')
	icon.flash:SetAllPoints()
	icon.flash:SetAlpha(0)

	icon.flashFade = icon.flash:CreateAnimationGroup()
	local fade = icon.flashFade:CreateAnimation('Alpha')
	fade:SetFromAlpha(0.65)
	fade:SetToAlpha(0)
	fade:SetDuration(0.45)
	fade:SetSmoothing('OUT')
end

local function StartGlow(color)
	local glow = current.glow
	for _, edge in ipairs(glow.edges) do edge:SetVertexColor(color.r, color.g, color.b, 1) end
	glow:Show()
	if not glow.pulse:IsPlaying() then glow.pulse:Play() end
end

local function StopGlow()
	current.glow.pulse:Stop()
	current.glow:Hide()
end

local function Flash(color)
	current.flash:SetVertexColor(color.r * 1.3, color.g * 1.3, color.b * 1.3)
	current.flashFade:Stop()
	current.flashFade:Play()
end

local function StyleSwipe(cooldown)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetSwipeColor(0, 0, 0, 0.6)
	cooldown:SetHideCountdownNumbers(not GetSettings().showCountdownText)
end

-- Blizzard runs the countdown, we may not be allowed to read it
local function SyncSwipe(wanted)
	Engine.SyncAuraCooldownDriver(swipe, wanted, BeastCycle.SPELLS, swipeStamp, swipeSize, swipeSize, StyleSwipe)
end

local function PlaceLabel(label, size, point, relativePoint, x, y)
	Pixel.ApplyFont(label, size, BUI.GetGlobalFont(), 'OUTLINE')
	label:ClearAllPoints()
	label:SetPoint(point, current, relativePoint, Pixel.Scale(x), Pixel.Scale(y))
end

local function Style()
	local settings = GetSettings()
	local size, nextSize = settings.iconSize, settings.nextIconSize
	SizeIcon(current, size)
	SizeIcon(upcoming, nextSize)
	upcoming:SetPoint('LEFT', current, 'RIGHT', settings.spacing, 0)
	upcoming:SetShown(settings.showNextIcon)
	root:SetSize(settings.showNextIcon and size + settings.spacing + nextSize or size, size)

	swipeSize = math.max(size - 2 * Pixel.PixelSize(1), 10)
	swipeStamp = math.floor(swipeSize + 0.5) .. '|' .. (settings.showCountdownText and 1 or 0)

	PlaceLabel(current.name, settings.labelTextSize, 'BOTTOM', 'TOP', settings.topTextOffsetX, settings.topTextOffsetY)
	PlaceLabel(current.hint, settings.labelTextSize, 'TOP', 'BOTTOM', settings.bottomTextOffsetX, settings.bottomTextOffsetY)
	current.hint:SetShown(settings.showNextText)
end

local function Hide()
	root:Hide()
	StopGlow()
	SyncSwipe(false)
	lastPhase = nil
end

local function PaintIcons(phase, beast)
	local upNext = BeastCycle.BeastAfter(beast)
	if phase == 'ticking' then
		upNext = beast
		PaintIcon(current, BeastCycle.COUNTDOWN, HOWL_COLOR, LOOKS.active)
	else
		PaintIcon(current, beast.spell, BeastCycle.Color(beast), phase == 'ready' and LOOKS.active or LOOKS.inactive)
	end
	PaintIcon(upcoming, upNext.spell, BeastCycle.Color(upNext), LOOKS.preview)
end

local function Paint()
	local settings = GetSettings()
	local placing = Display.GetTracker('packLeader').IsPlacing()
	local phase = BeastCycle.Phase()
	if not placing then
		if not settings.enabled or not BeastCycle.IsTalented() then return Hide() end
		if settings.showOnlyInCombat and (phase == 'off' or not Display.IsInCombat()) then
			-- has to exist before the pull, it can't be made while auras are secret
			SyncSwipe(true)
			return Hide()
		end
	end

	root:Show()
	SyncSwipe(settings.enabled)

	local beast = BeastCycle.ReadyBeast() or BeastCycle.NextBeast()
	local color = BeastCycle.Color(beast)
	PaintIcons(phase, beast)
	current.name:SetText(beast.name)
	current.name:SetTextColor(color.r, color.g, color.b, 1)
	current.hint:SetText(phase == 'ready' and 'USE!' or 'Next')

	if phase == 'ready' and settings.glowOnReady then
		StartGlow(color)
	else
		StopGlow()
	end
	local isNew = phase ~= lastPhase or beast ~= lastBeast
	if phase == 'ready' and lastPhase and isNew and settings.animateTransitions then Flash(color) end
	lastPhase, lastBeast = phase, beast
end

local function Update()
	BeastCycle.Poll()
	if BeastCycle.TakeChange() then Paint() end
end

Events:OnLogin('BuffTrackingPackLeader', function()
	local tracker = Display.NewTracker({
		settingsKey = 'packLeader',
		frameName = 'BUI_PackLeader',
		isActive = Hunter.IsBeastMasteryOrSurvival,
	})
	tracker.Style, tracker.Repaint, tracker.Update = Style, Paint, Update

	root = tracker.frame
	current, upcoming = BeastIcon(root), BeastIcon(root)
	current:SetPoint('TOPLEFT')
	current.name = current:CreateFontString(nil, 'OVERLAY')
	current.hint = current:CreateFontString(nil, 'OVERLAY')
	AddGlow(current)
	AddFlash(current)
	swipe = Engine.NewAuraDriver(current)
	tracker.Refresh()

	-- for 'only in combat'
	Events:Register('PLAYER_REGEN_DISABLED', 'BuffTrackingPackLeader', BeastCycle.MarkChanged)
	Events:Register('PLAYER_REGEN_ENABLED', 'BuffTrackingPackLeader', BeastCycle.MarkChanged)
	Events:Register('PLAYER_ENTERING_WORLD', 'BuffTrackingPackLeader', BeastCycle.MarkChanged)
end, 'buffTracking')
