local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local CLEAR = { 0, 0, 0, 0 }
local CHECK_SIZES = { mini = 14, compact = 20, midsize = 21 }
local SWITCH_OFF = { 0.22, 0.23, 0.26, 1 }
local OVERSHOOT = 1.70158
local KNOB_OFF_X = 2
local KNOB_ON_X = 20

local function EaseOut(progress)
	return 1 - (1 - progress) * (1 - progress)
end

local function Overshoot(progress)
	local shifted = progress - 1
	return 1 + (OVERSHOOT + 1) * shifted * shifted * shifted + OVERSHOOT * shifted * shifted
end

local function Snap(toggle)
	toggle.container:SetScript('OnUpdate', nil)
	toggle.progress = toggle.on and 1 or 0
	toggle.Paint()
end

local function Slide(toggle)
	local from = toggle.progress
	local to = toggle.on and 1 or 0
	local started = GetTime()

	toggle.container:SetScript('OnUpdate', function(container)
		local elapsed = (GetTime() - started) / toggle.duration
		if elapsed >= 1 then
			toggle.progress = to
			container:SetScript('OnUpdate', nil)
		else
			toggle.progress = math.lerp(from, to, toggle.ease(elapsed))
		end
		toggle.Paint()
	end)
end

local function Wire(toggle, clickFrame, onChange, tooltip)
	local container = toggle.container

	clickFrame:SetScript('OnClick', function()
		toggle.on = not toggle.on
		Slide(toggle)
		if onChange then onChange(toggle.on) end
	end)
	if tooltip then Widget.Tooltip(clickFrame, tooltip) end

	Snap(toggle)
	Theme.RegisterAccentElement(container, toggle.Paint)

	function container:GetValue() return toggle.on end

	function container:SetValue(value)
		value = value and true or false
		if value == toggle.on then return end

		toggle.on = value
		Snap(toggle)
	end
end

function Controls.Toggle(parent, checked, onChange, tooltip, width)
	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container:SetSize(width, BUILib.TOGGLE_HEIGHT)

	local track = CreateFrame('Button', nil, container, 'BackdropTemplate')
	track:SetSize(36, BUILib.TOGGLE_HEIGHT - 4)
	track:SetPoint('LEFT')
	Widget.HairlineBackdrop(track)

	local knob = track:CreateTexture(nil, 'OVERLAY')
	knob:SetSize(14, 14)
	knob:SetTexture(Widget.WHITE)

	local toggle = { container = container, on = checked or false, duration = 0.12, ease = EaseOut }

	function toggle.Paint()
		local progress = toggle.progress
		local red, green, blue = Theme.GetAccent()
		local offTrack = Theme.control.trackOff
		local offBorder = Theme.border.default
		local offKnob = Theme.text.muted

		track:SetBackdropColor(math.lerp(offTrack[1], red * 0.6, progress), math.lerp(offTrack[2], green * 0.6, progress), math.lerp(offTrack[3], blue * 0.6, progress), 1)
		track:SetBackdropBorderColor(math.lerp(offBorder[1], red, progress), math.lerp(offBorder[2], green, progress), math.lerp(offBorder[3], blue, progress), 1)
		knob:SetVertexColor(math.lerp(offKnob[1], red, progress), math.lerp(offKnob[2], green, progress), math.lerp(offKnob[3], blue, progress), 1)
		knob:ClearAllPoints()
		knob:SetPoint('LEFT', track, 'LEFT', math.lerp(KNOB_OFF_X, KNOB_ON_X, progress), 0)
	end

	Wire(toggle, track, onChange, tooltip)
	return Widget.Wrap(container)
end

function Controls.StampCheckbox(parent, label, checked, onChange, tooltip, sizeName)
	local size = CHECK_SIZES[sizeName or 'midsize']

	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container._noGridStretch = true

	local track = CreateFrame('Button', nil, container)
	PixelUtil.SetSize(track, size, size)
	track:SetPoint('LEFT')

	local stroke = Widget.DrawCardShape(track, 5, { 0.38, 0.38, 0.40, 1 }, CLEAR, 'BACKGROUND', 0, 0)
	local fill = Widget.DrawCardShape(track, 4, { 0.05, 0.055, 0.06, 1 }, CLEAR, 'BACKGROUND', 2, 1)

	local markSize = math.floor(size * 0.72 + 0.5)
	local mark = track:CreateTexture(nil, 'ARTWORK')
	mark:SetTexture(BUILib.GetLibMedia('check'))
	mark:SetSize(markSize, markSize)
	mark:SetPoint('CENTER')

	local labelWidth = 0
	if label then
		container.label = Controls.Text(container, label, BUILib.FONT_SIZE, Theme.text.primary)
		container.label:SetPoint('LEFT', track, 'RIGHT', 8, 0)
		labelWidth = math.ceil(container.label:GetStringWidth()) + 8
	end
	container:SetSize(size + labelWidth, size + 4)

	local hovered = false
	local toggle = { container = container, on = checked or false, duration = 0.14, ease = EaseOut }

	function toggle.Paint()
		local progress = toggle.progress
		local pop = toggle.on and (1 - progress) or 0
		local grown = markSize * (1 + 0.25 * pop)
		local red, green, blue = Theme.GetAccent()
		local rim = hovered and 0.52 or 0.38

		mark:SetSize(grown, grown)
		mark:SetVertexColor(1, 1, 1, 1)
		mark:SetAlpha(progress)
		Widget.SetShapeColor(stroke, math.lerp(rim, red, progress), math.lerp(rim, green, progress), math.lerp(rim, blue, progress), 1)
		Widget.SetShapeColor(fill, math.lerp(0.05, red * 0.7, progress), math.lerp(0.055, green * 0.7, progress), math.lerp(0.06, blue * 0.7, progress), 1)

		if not container.label then return end
		local textColor = toggle.on and Theme.text.primary or Theme.text.muted
		container.label:SetTextColor(unpack(textColor))
	end

	track:SetScript('OnEnter', function()
		hovered = true
		toggle.Paint()
	end)
	track:SetScript('OnLeave', function()
		hovered = false
		toggle.Paint()
	end)

	Wire(toggle, track, onChange, tooltip)
	return Widget.Wrap(container)
end

function Controls.IconToggle(parent, checked, onChange, options)
	local on = checked and true or false

	local button = CreateFrame('Button', nil, Widget.Unwrap(parent))
	button:SetSize(options.size, options.size)
	button:RegisterForClicks('AnyUp')

	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(options.iconSize, options.iconSize)
	icon:SetPoint('CENTER')
	Widget.SetGlyph(icon, options.texture)

	local function Paint()
		if not on then
			icon:SetVertexColor(0.45, 0.45, 0.48, 0.7)
			return
		end

		local red, green, blue = Theme.GetAccent()
		icon:SetVertexColor(red, green, blue, 1)
	end

	button:SetScript('OnClick', function()
		on = not on
		Paint()
		onChange(on)
	end)
	button:SetScript('OnEnter', function()
		if not on then icon:SetVertexColor(0.7, 0.7, 0.72, 1) end
		if options.tooltip then Widget.ShowTip(button, options.tooltip) end
	end)
	button:SetScript('OnLeave', function()
		Paint()
		if options.tooltip then Widget.HideTip() end
	end)

	Theme.RegisterAccentElement(button, Paint)
	Paint()

	function button:SetValue(value)
		on = value and true or false
		Paint()
	end

	return Widget.Wrap(button)
end

function Controls.SwitchToggle(parent, checked, onChange, width, height)
	local knobSize = height - 6
	local travel = width - knobSize - 6

	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container._noGridStretch = true
	container:SetSize(width, height)

	local track = CreateFrame('Button', nil, container)
	track:SetSize(width, height)
	track:SetPoint('LEFT')
	container.track = track

	local glow = track:CreateTexture(nil, 'ARTWORK', nil, -1)
	glow:SetTexture(BUILib.GetLibMedia('pillglow'))
	glow:SetSize(width * 2, height * 2)
	glow:SetPoint('CENTER')
	glow:SetVertexColor(1, 1, 1, 0)

	local pill = track:CreateTexture(nil, 'ARTWORK')
	pill:SetAllPoints()
	pill:SetTexture(BUILib.GetLibMedia('pill'))
	pill:SetVertexColor(unpack(SWITCH_OFF))

	local knob = CreateFrame('Frame', nil, track)
	knob:SetSize(knobSize, knobSize)
	knob:SetFrameLevel(track:GetFrameLevel() + 2)

	local shadow = knob:CreateTexture(nil, 'ARTWORK', nil, 1)
	shadow:SetTexture(BUILib.GetLibMedia('knobshadow'))
	shadow:SetSize(knobSize + 8, knobSize + 8)
	shadow:SetPoint('CENTER', 0, -1)
	shadow:SetVertexColor(0, 0, 0, 0.45)

	local face = knob:CreateTexture(nil, 'ARTWORK', nil, 2)
	face:SetTexture(BUILib.GetLibMedia('knob'))
	face:SetAllPoints()

	for _, texture in ipairs({ pill, shadow, face }) do
		texture:SetSnapToPixelGrid(false)
		texture:SetTexelSnappingBias(0)
	end

	local toggle = { container = container, on = checked or false, duration = 0.18, ease = Overshoot }

	function toggle.Paint()
		local progress = toggle.progress
		local settled = math.clamp(progress, 0, 1)
		local stretch = 4 * settled * (1 - settled)
		local red, green, blue = Theme.GetAccent()

		knob:SetSize(knobSize * (1 + 0.15 * stretch), knobSize * (1 - 0.05 * stretch))
		knob:ClearAllPoints()
		knob:SetPoint('LEFT', track, 'LEFT', 3 + travel * progress, 0)
		pill:SetVertexColor(math.lerp(SWITCH_OFF[1], red, settled), math.lerp(SWITCH_OFF[2], green, settled), math.lerp(SWITCH_OFF[3], blue, settled), 1)
		glow:SetVertexColor(red, green, blue, 0.2 * settled)
	end

	Wire(toggle, track, onChange)
	return Widget.Wrap(container)
end
