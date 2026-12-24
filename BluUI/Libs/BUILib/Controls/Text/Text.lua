local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls

function Controls.Text(parent, text, size, color)
	local line = parent:CreateFontString(nil, 'OVERLAY')
	-- font goes on first, SetText errors without one
	BUILib.WriteFont(line, BUILib.Font, size, '')
	line:SetText(text)
	line:SetTextColor(unpack(color))
	return line
end
