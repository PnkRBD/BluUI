local BUILib = LibStub("BUILib")
if not BUILib.__loadChildren then return end
local Widget = BUILib.Widget

function Widget.AttachLockOverlay(frame, options)
	if frame._lockedOverlay then return frame._lockedOverlay, frame._lockedText end
	options = options or {}
	local overlay = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	if frame._gridCellOffset then
		local rowPad = frame._gridRowPad or 0
		overlay:SetPoint("TOPLEFT", -frame._gridCellOffset, rowPad)
		overlay:SetPoint("BOTTOMRIGHT", 4, -rowPad)
	elseif options.nonGridPad then
		overlay:SetPoint("TOPLEFT", -options.nonGridPad, 0)
		overlay:SetPoint("BOTTOMRIGHT", options.nonGridPad, 0)
	else
		local leftPadding = 4
		local width = frame:GetWidth() or 0
		if width > 0 and width < 80 then leftPadding = 96 - width end
		overlay:SetPoint("TOPLEFT", -leftPadding, 0)
		overlay:SetPoint("BOTTOMRIGHT", 4, 0)
	end
	overlay:SetBackdrop({ bgFile = Widget.WHITE })
	overlay:SetBackdropColor(0, 0, 0, 0.85)
	overlay:EnableMouse(true)
	overlay:SetFrameLevel(options.frameLevel or (frame:GetFrameLevel() + 50))
	local text = overlay:CreateFontString(nil, "OVERLAY")
	BUILib.WriteFont(text, BUILib.Font, 12, "")
	text:SetPoint("CENTER")
	text:SetText("LOCKED")
	text:SetTextColor(1, 1, 1, 1)
	overlay:Hide()
	frame._lockedOverlay = overlay
	frame._lockedText = text
	return overlay, text
end
