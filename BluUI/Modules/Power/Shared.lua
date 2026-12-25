local _, BUI = ...

local Shared = {}
BUI.Power.Shared = Shared

local Anchor = BUI.Anchor
local Dragging = BUI.Dragging
local Pixel = BUI.Pixel

-- 'barColor' reads barColorR, barColorG, barColorB and barColorA
function Shared.ReadColor(settings, name)
	return settings[name .. 'R'], settings[name .. 'G'], settings[name .. 'B'], settings[name .. 'A']
end

-- low, medium, then the normal color, nil when it's turned off
function Shared.LowPowerCurve(settings, red, green, blue)
	if not settings.lowPowerEnabled then return nil end
	local curve = C_CurveUtil.CreateColorCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0, CreateColor(Shared.ReadColor(settings, 'lowPowerColor')))
	curve:AddPoint(settings.lowPowerThreshold / 100, CreateColor(Shared.ReadColor(settings, 'medPowerColor')))
	curve:AddPoint(settings.highPowerThreshold / 100, CreateColor(red, green, blue))
	return curve
end

-- numbers can hang off something else than the bar does
function Shared.IsAnchored(settings, isNumber)
	return BUI.ResolveAnchorFrame(isNumber and settings.textAnchorFrame or settings.anchorFrame) ~= nil
end

function Shared.NewBar(parent)
	local box = CreateFrame('Frame', nil, parent, 'BackdropTemplate')
	box:EnableMouse(false)
	box.bar = CreateFrame('StatusBar', nil, box)
	return box
end

-- texts sit on their own frame so they get their own layer
function Shared.NewText(parent, levels)
	local overlay = CreateFrame('Frame', nil, parent)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(parent:GetFrameLevel() + levels)
	overlay:EnableMouse(false)
	local text = overlay:CreateFontString(nil, 'OVERLAY')
	text:SetPoint('CENTER')
	return text, overlay
end

function Shared.FillAlpha(settings)
	return settings.transparentBar and settings.barFillOpacity / 100 or 1
end

-- a see through bar only has a background where it's empty, or the fill would sit on top of it
local function StyleEmpty(box, isSeeThrough, ...)
	local bar = box.bar
	box.empty = box.empty or bar:CreateTexture(nil, 'BACKGROUND')
	local fill = bar:GetStatusBarTexture()
	box.empty:SetPoint('TOPLEFT', fill, 'TOPRIGHT')
	box.empty:SetPoint('BOTTOMLEFT', fill, 'BOTTOMRIGHT')
	box.empty:SetPoint('RIGHT')
	box.empty:SetColorTexture(...)
	box.empty:SetShown(isSeeThrough)
end

function Shared.StyleBar(box, settings, red, green, blue, alpha)
	local size = Pixel.ClampBorder(settings.borderSize)
	local edge = Pixel.Scale(size)
	local border = settings.borderColor
	local isSeeThrough = settings.transparentBar == true
	Pixel.SetTemplate(box, red, green, blue, isSeeThrough and 0 or alpha, border[1], border[2], border[3], border[4], size)
	box.bar:SetPoint('TOPLEFT', edge, -edge)
	box.bar:SetPoint('BOTTOMRIGHT', -edge, edge)
	box.bar:SetStatusBarTexture(BUI.GetGlobalTexture())
	StyleEmpty(box, isSeeThrough, red, green, blue, alpha)
	return edge
end

function Shared.StyleTicks(box, settings, edge)
	local bar = box.bar
	local color = settings.tickMarkColor
	local width, height = box:GetWidth() - edge * 2, box:GetHeight() - edge * 2
	local marks = settings.showTicks and settings.tickMarks or {}
	bar.ticks = bar.ticks or {}
	for index, percent in ipairs(marks) do
		local tick = bar.ticks[index] or bar:CreateTexture(nil, 'OVERLAY')
		local offset = Pixel.Scale(width * percent / 100)
		bar.ticks[index] = tick
		tick:SetColorTexture(color[1], color[2], color[3], color[4])
		tick:SetSize(Pixel.Scale(settings.tickMarkWidth), height)
		tick:SetPoint('TOP', bar, 'TOPLEFT', offset, 0)
		tick:SetPoint('BOTTOM', bar, 'BOTTOMLEFT', offset, 0)
		tick:Show()
	end
	for index = #marks + 1, #bar.ticks do bar.ticks[index]:Hide() end
end

function Shared.MakeDraggable(frame, IsLocked, OnDrop, OnRightClick)
	Dragging.MakeDraggable(frame, {
		showHint = true,
		showUnlockedBg = true,
		isLocked = IsLocked,
		onPositionChanged = OnDrop,
		onRightClick = OnRightClick,
	})
end

-- Spot gives the settings the position is saved in, it's not the same for bars and numbers
function Shared.NewFrame(name, Spot, OnRightClick)
	local frame = CreateFrame('Frame', name, UIParent)
	frame:SetSize(Pixel.Scale(120), Pixel.Scale(50))
	frame:Hide()
	frame:EnableMouse(true)
	frame:HookScript('OnShow', Anchor.OnAnchorSizeChanged)
	frame:HookScript('OnHide', Anchor.OnAnchorSizeChanged)

	local function OnDrop()
		-- the stack decides where its bars go
		if BUI.Power.Container.PlaceMember(frame) then return end
		Anchor.SaveDrop(frame, Spot())
	end
	Shared.MakeDraggable(frame, function() return Spot().locked end, OnDrop, OnRightClick)
	return frame
end
