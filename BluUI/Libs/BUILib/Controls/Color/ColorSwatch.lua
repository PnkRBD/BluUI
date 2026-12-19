local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local CHECKER = { size = 7, light = 0.62, dark = 0.3 }

local function DrawChecker(button)
	for index = 1, 4 do
		local light = index == 1 or index == 4
		local right = index == 2 or index == 4
		local lower = index >= 3
		local shade = light and CHECKER.light or CHECKER.dark

		local square = button:CreateTexture(nil, 'ARTWORK')
		square:SetColorTexture(shade, shade, shade, 1)
		square:SetSize(CHECKER.size, CHECKER.size)
		square:SetPoint('TOPLEFT', right and (2 + CHECKER.size) or 2, lower and -(2 + CHECKER.size) or -2)
	end
end

function Controls.ColorSwatch(parent, options)
	local color = { options.r, options.g, options.b, options.a }

	local swatch = Widget.New(parent, 'Button', nil, { bg = { 0, 0, 0, 1 }, border = Theme.border.hover, size = { 18, 18 } })
	local button = swatch.frame
	DrawChecker(button)

	local fill = swatch:CreateFill('OVERLAY', unpack(color))
	fill:SetPoint('TOPLEFT', 2, -2)
	fill:SetPoint('BOTTOMRIGHT', -2, 2)

	local function Paint(red, green, blue, alpha)
		color[1], color[2], color[3], color[4] = red, green, blue, alpha
		Widget.SetColor(fill, red, green, blue, alpha)
	end

	button:SetScript('OnClick', function()
		local red, green, blue, alpha = unpack(color)
		Controls.OpenColorPicker({
			r = red, g = green, b = blue, a = alpha,
			anchorTo = button,
			callback = function(newRed, newGreen, newBlue, newAlpha, cancelled)
				Paint(newRed, newGreen, newBlue, newAlpha)
				options.callback(newRed, newGreen, newBlue, newAlpha, cancelled)
			end,
		})
	end)

	if options.tooltip then Widget.Tooltip(button, options.tooltip) end

	function button:SetColor(red, green, blue, alpha)
		Paint(red, green, blue, alpha)
	end

	return Widget.Wrap(button)
end
