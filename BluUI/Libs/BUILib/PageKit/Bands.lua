local BUILib = LibStub("BUILib")
if not BUILib.__loadChildren then return end
local Layout = BUILib.Layout
local PageKit = BUILib.PageKit

function PageKit.PreviewBand(pageFrame, width, height, top, noDivider)
	local pinned = CreateFrame("Frame", nil, pageFrame)
	pinned:SetSize(width or Layout.PAGE_CONTENT_W, height or Layout.PAGE_PREVIEW_H)
	pinned:SetPoint("TOP", pageFrame, "TOP", 0, -(top or PageKit.PAD))
	pinned:SetFrameLevel((pageFrame:GetFrameLevel() or 0) + 30)
	pinned:EnableMouse(true)
	pinned:RegisterForDrag("LeftButton")

	pinned:SetScript("OnDragStart", function(self)
		local window = BUILib.ClientOf(self).popupParent
		if window and window.StartMoving then window:StartMoving() end
	end)
	pinned:SetScript("OnDragStop", function(self)
		local window = BUILib.ClientOf(self).popupParent
		if window and window.StopMovingOrSizing then window:StopMovingOrSizing() end
	end)

	if not noDivider then
		local divider = pinned:CreateTexture(nil, "OVERLAY")
		divider:SetColorTexture(1, 1, 1, 0.1)
		BUILib.Widget.HairlineHeight(divider)
		divider:SetPoint("BOTTOMLEFT")
		divider:SetPoint("BOTTOMRIGHT")
	end

	return pinned
end
