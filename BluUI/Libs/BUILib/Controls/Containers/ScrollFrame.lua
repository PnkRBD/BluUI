local BUILib = LibStub('BUILib')
local Controls = BUILib.Controls
local Widget = BUILib.Widget

local scrollBoxes = {}

local function OuterScrollBox(box)
	local parent = box:GetParent()
	while parent and not scrollBoxes[parent] do parent = parent:GetParent() end
	return parent
end

-- at the end of a box inside a box the wheel goes on with the outer one
local function OnMouseWheel(box, delta)
	local range = box.child:GetHeight() - box.scrollFrame:GetHeight()
	local position = box.scrollFrame:GetVerticalScroll()
	local atEnd = delta < 0 and position >= range - 1 or delta > 0 and position <= 1
	local outer = (range <= 1 or atEnd) and OuterScrollBox(box)
	if outer then
		OnMouseWheel(outer, delta)
	else
		scrollBoxes[box].DoScroll(delta)
	end
end

function Controls.ScrollFrame(parent, width, height, childWidth)
	local box = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	if width and height then
		box:SetSize(width, height)
	else
		box:SetAllPoints()
	end

	local scrollFrame = CreateFrame('ScrollFrame', nil, box)
	scrollFrame:SetPoint('TOPLEFT', 4, -4)
	scrollFrame:SetPoint('BOTTOMRIGHT', -4, 4)

	local child = CreateFrame('Frame', nil, scrollFrame)
	child:SetSize(childWidth or (width or 700) - 24, 100)
	scrollFrame:SetScrollChild(child)

	local scrollBar, thumb = Widget.ScrollBar(box, scrollFrame, child, 6)
	thumb:SetHitRectInsets(-4, -4, 0, 0)

	local Refresh = scrollBar.UpdateThumb
	scrollFrame:SetScript('OnScrollRangeChanged', Refresh)
	scrollFrame:SetScript('OnSizeChanged', Refresh)
	child:SetScript('OnSizeChanged', Refresh)
	BUILib.Defer(Refresh)

	scrollBoxes[box] = scrollBar
	box:EnableMouseWheel(true)
	box:SetScript('OnMouseWheel', OnMouseWheel)

	box.scrollFrame = scrollFrame
	box.child = child
	box.UpdateScroll = Refresh

	function box:SetChildHeight(newHeight)
		child:SetHeight(newHeight)
	end

	function box:ScrollToTop()
		scrollBar.ScrollTo(0)
	end

	return Widget.Wrap(box)
end
