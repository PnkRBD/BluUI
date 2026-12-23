local _, BUI = ...

-- math.round takes a second number for the digits, so don't let extra values through
function BUI.Round(value)
	return math.round(value)
end

function BUI.ApproxEqual(first, second, epsilon)
	return math.abs(first - second) < (epsilon or 0.001)
end

function BUI.Hex(red, green, blue)
	return ('%02x%02x%02x'):format(math.round(red * 255), math.round(green * 255), math.round(blue * 255))
end

function BUI.UnpackColor(color)
	return color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1
end
