local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local CLEAR = { 0, 0, 0, 0 }
local CHECK_SIZES = { compact = 20, midsize = 21 }
local SWITCH_OFF = { 0.22, 0.23, 0.26 }
local OVERSHOOT = 1.70158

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

	toggle.container:SetScript('OnUpdate', function()
		local elapsed = (GetTime() - started) / toggle.duration
		if elapsed >= 1 then return Snap(toggle) end

		toggle.progress = math.lerp(from, to, toggle.ease(elapsed))
		toggle.Paint()
	end)
end

local function Wire(toggle, track, onChange)
	local container = toggle.container

	track:SetScript('OnClick', function()
		toggle.on = not toggle.on
		Slide(toggle)
		if onChange then onChange(toggle.on) end
	end)

	Snap(toggle)
	Theme.RegisterAccentElement(container, toggle.Paint)

	function container:GetValue() return toggle.on end

	function container:SetValue(value)
		value = value and true or false
		-- no change, let a slide that's still going finish
		if value == toggle.on then return end

		toggle.on = value
		Snap(toggle)
	end
end

function Controls.StampCheckbox(parent, text, checked, onChange, tooltip, sizeName)
	local size = CHECK_SIZES[sizeName or 'midsize']
	local markSize = math.round(size * 0.72)

	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container:SetSize(size, size + 4)

	local track = CreateFrame('Button', nil, container)
	PixelUtil.SetSize(track, size, size)
	track:SetPoint('LEFT')

	local stroke = Widget.DrawCardShape(track, 5, CLEAR, CLEAR, 'BACKGROUND', 0, 0)
	local fill = Widget.DrawCardShape(track, 4, CLEAR, CLEAR, 'BACKGROUND', 2, 1)

	local mark = track:CreateTexture(nil, 'ARTWORK')
	mark:SetTexture(BUILib.GetLibMedia('check'))
	mark:SetPoint('CENTER')

	local label
	if text then
		label = Controls.Text(container, text, BUILib.FONT_SIZE, Theme.text.primary)
		label:SetPoint('LEFT', track, 'RIGHT', 8, 0)
		container:SetWidth(size + 8 + math.ceil(label:GetStringWidth()))
		container.label = label
	end

	local hovered = false
	local toggle = { container = container, on = checked or false, duration = 0.14, ease = EaseOut }

	function toggle.Paint()
		local progress = toggle.progress
		local pop = toggle.on and 0.25 * (1 - progress) or 0
		local rim = hovered and 0.52 or 0.38
		local red, green, blue = Theme.GetAccent()

		mark:SetSize(markSize * (1 + pop), markSize * (1 + pop))
		mark:SetAlpha(progress)
		stroke:SetVertexColor(math.lerp(rim, red, progress), math.lerp(rim, green, progress), math.lerp(rim, blue, progress), 1)
		fill:SetVertexColor(math.lerp(0.05, red * 0.7, progress), math.lerp(0.055, green * 0.7, progress), math.lerp(0.06, blue * 0.7, progress), 1)
		if label then label:SetTextColor(unpack(toggle.on and Theme.text.primary or Theme.text.muted)) end
	end

	track:SetScript('OnEnter', function()
		hovered = true
		toggle.Paint()
	end)
	track:SetScript('OnLeave', function()
		hovered = false
		toggle.Paint()
	end)

	Wire(toggle, track, onChange)
	if tooltip then Widget.Tooltip(track, tooltip) end
	return Widget.Wrap(container)
end

function Controls.IconToggle(parent, on, onChange, options)
	local button = CreateFrame('Button', nil, Widget.Unwrap(parent))
	button:SetSize(options.size, options.size)
	button:RegisterForClicks('AnyUp')

	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetSize(options.iconSize, options.iconSize)
	icon:SetPoint('CENTER')
	Widget.SetGlyph(icon, options.texture)

	local function Paint()
		if not on then return icon:SetVertexColor(0.72, 0.72, 0.76, 1) end

		local red, green, blue = Theme.GetAccent()
		icon:SetVertexColor(red, green, blue, 1)
	end

	button:SetScript('OnClick', function()
		on = not on
		Paint()
		onChange(on)
	end)
	button:SetScript('OnEnter', function()
		if not on then icon:SetVertexColor(0.95, 0.95, 0.95, 1) end
		if options.tooltip then Widget.ShowTip(button, options.tooltip) end
	end)
	button:SetScript('OnLeave', function()
		Paint()
		if options.tooltip then Widget.HideTip() end
	end)

	Theme.RegisterAccentElement(button, Paint)
	Paint()

	function button:SetValue(value)
		on = value
		Paint()
	end

	return Widget.Wrap(button)
end

local function Pill(track, width, height)
	local glow = track:CreateTexture(nil, 'ARTWORK', nil, -1)
	glow:SetTexture(BUILib.GetLibMedia('pillglow'))
	glow:SetSize(width * 2, height * 2)
	glow:SetPoint('CENTER')

	local pill = track:CreateTexture(nil, 'ARTWORK')
	pill:SetTexture(BUILib.GetLibMedia('pill'))
	pill:SetAllPoints()
	return pill, glow
end

local function Knob(track, size)
	local knob = CreateFrame('Frame', nil, track)
	knob:SetFrameLevel(track:GetFrameLevel() + 2)

	local shadow = knob:CreateTexture(nil, 'ARTWORK', nil, 1)
	shadow:SetTexture(BUILib.GetLibMedia('knobshadow'))
	shadow:SetSize(size + 8, size + 8)
	shadow:SetPoint('CENTER', 0, -1)
	shadow:SetVertexColor(0, 0, 0, 0.45)

	local face = knob:CreateTexture(nil, 'ARTWORK', nil, 2)
	face:SetTexture(BUILib.GetLibMedia('knob'))
	face:SetAllPoints()
	return knob, shadow, face
end

function Controls.SwitchToggle(parent, checked, onChange, width, height)
	local knobSize = height - 6
	local travel = width - knobSize - 6

	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	container:SetSize(width, height)

	local track = CreateFrame('Button', nil, container)
	track:SetSize(width, height)
	track:SetPoint('LEFT')
	container.track = track

	local pill, glow = Pill(track, width, height)
	local knob, shadow, face = Knob(track, knobSize)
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
		knob:SetPoint('LEFT', 3 + travel * progress, 0)
		pill:SetVertexColor(math.lerp(SWITCH_OFF[1], red, settled), math.lerp(SWITCH_OFF[2], green, settled), math.lerp(SWITCH_OFF[3], blue, settled), 1)
		glow:SetVertexColor(red, green, blue, 0.2 * settled)
	end

	Wire(toggle, track, onChange)
	return Widget.Wrap(container)
end
