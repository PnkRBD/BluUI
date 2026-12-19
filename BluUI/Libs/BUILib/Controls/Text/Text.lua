local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Widget = BUILib.Widget

function Controls.Text(parent, text, size, color)
	local fontString = Widget.Unwrap(parent):CreateFontString(nil, 'OVERLAY')
	BUILib.WriteFont(fontString, BUILib.GetFont(), size, '')
	fontString:SetText(text)
	fontString:SetTextColor(unpack(color))
	return fontString
end
