local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local IDLE_COLOR = { 0.7, 0.7, 0.72 }
local SHARP = { alpha = 0.9, shade = 0.1 }

-- close goes red under the mouse, clear only goes white
local PRESETS = {
	close = { icon = 'x', iconScale = 0.62, idleColor = Theme.text.muted, hoverColor = { 1, 0.4, 0.4 } },
	clear = { icon = 'x', iconScale = 0.8, idleColor = Theme.text.muted, hoverColor = { 1, 1, 1 } },
}

function Controls.Icon(parent, options)
	local preset = PRESETS[options.preset]
	if preset then options = Mixin({}, preset, options) end

	local size = options.size
	local idleColor = options.idleColor or IDLE_COLOR
	local hoverColor = options.hoverColor
	local tooltip = options.tooltip

	local button = CreateFrame('Button', nil, Widget.Unwrap(parent))
	button:SetSize(size, size)
	button:RegisterForClicks('AnyUp')

	local inset = math.round(size * (1 - (options.iconScale or 1)) / 2)
	local icon = button:CreateTexture(nil, 'ARTWORK')
	icon:SetPoint('TOPLEFT', inset, -inset)
	icon:SetPoint('BOTTOMRIGHT', -inset, inset)
	Widget.SetGlyph(icon, options.texture or BUILib.GetLibMedia(options.icon or 'cog'))
	button.icon = icon

	local function ShowIdle()
		icon:SetVertexColor(unpack(idleColor))
	end

	local function ShowHover()
		if hoverColor then
			icon:SetVertexColor(unpack(hoverColor))
		else
			local red, green, blue = Theme.GetAccent()
			icon:SetVertexColor(red, green, blue, 1)
		end
	end

	button:SetScript('OnEnter', function()
		ShowHover()
		if tooltip then Widget.ShowTip(button, tooltip) end
	end)
	button:SetScript('OnLeave', function()
		ShowIdle()
		if tooltip then Widget.HideTip() end
	end)

	function button:SetCallback(onClick)
		button:SetScript('OnClick', function() onClick(button) end)
	end

	function button:SetIdleColor(red, green, blue, alpha)
		idleColor = { red, green, blue, alpha }
		if not button:IsMouseOver() then ShowIdle() end
	end

	if options.onClick then button:SetCallback(options.onClick) end
	ShowIdle()
	return Widget.Wrap(button)
end

function Controls.SharpButton(parent, name, size, tooltip, onClick)
	local button = CreateFrame('Button', nil, parent)
	button:SetSize(size, size)
	local icon = Widget.SharpIcon(button, name)
	icon:SetPoint('CENTER')
	icon:SetAlpha(SHARP.alpha)
	local shade = button:CreateTexture(nil, 'HIGHLIGHT')
	shade:SetColorTexture(1, 1, 1, SHARP.shade)
	shade:SetAllPoints()
	button:SetScript('OnClick', function() onClick() end)
	button:SetScript('OnEnter', function() Widget.ShowTip(button, tooltip) end)
	button:SetScript('OnLeave', Widget.HideTip)
	return button
end
