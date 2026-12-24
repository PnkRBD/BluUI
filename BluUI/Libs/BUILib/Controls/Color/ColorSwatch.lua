local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local SQUARE = 7

-- only shows through when the color isn't solid
local function DrawChecker(button)
	for line = 0, 1 do
		for column = 0, 1 do
			local shade = line == column and 0.62 or 0.3
			local square = button:CreateTexture(nil, 'ARTWORK')
			square:SetColorTexture(shade, shade, shade, 1)
			square:SetSize(SQUARE, SQUARE)
			square:SetPoint('TOPLEFT', 2 + column * SQUARE, -2 - line * SQUARE)
		end
	end
end

function Controls.ColorSwatch(parent, options)
	local color = { options.r, options.g, options.b, options.a }

	local swatch = Widget.New(parent, 'Button', { bg = { 0, 0, 0, 1 }, border = Theme.border.hover, size = { 18, 18 } })
	local button = swatch.frame
	DrawChecker(button)

	local fill = swatch:CreateFill('OVERLAY', unpack(color))
	fill:SetPoint('TOPLEFT', 2, -2)
	fill:SetPoint('BOTTOMRIGHT', -2, 2)

	function button:SetColor(red, green, blue, alpha)
		color[1], color[2], color[3], color[4] = red, green, blue, alpha
		fill:SetVertexColor(red, green, blue, alpha)
	end

	button:SetScript('OnClick', function()
		Controls.OpenColorPicker({
			r = color[1], g = color[2], b = color[3], a = color[4],
			anchorTo = button,
			callback = function(red, green, blue, alpha, cancelled)
				button:SetColor(red, green, blue, alpha)
				options.callback(red, green, blue, alpha, cancelled)
			end,
		})
	end)

	if options.tooltip then Widget.Tooltip(button, options.tooltip) end

	return Widget.Wrap(button)
end
