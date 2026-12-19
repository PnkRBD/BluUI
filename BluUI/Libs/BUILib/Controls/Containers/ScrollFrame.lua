local BUILib = LibStub('BUILib')
if not BUILib.__loadChildren then return end
local Controls = BUILib.Controls
local Theme = BUILib.Theme
local Widget = BUILib.Widget

local function OuterScrollBox(container)
	local ancestor = container:GetParent()
	while ancestor do
		if ancestor._buiScrollContainer then return ancestor end
		ancestor = ancestor:GetParent()
	end
end

function Controls.ScrollFrame(parent, width, height, childWidth)
	local container = CreateFrame('Frame', nil, Widget.Unwrap(parent))
	if width and height then
		container:SetSize(width, height)
	else
		container:SetAllPoints()
	end
	container._buiScrollContainer = true

	local scrollFrame = CreateFrame('ScrollFrame', nil, container)
	scrollFrame:SetPoint('TOPLEFT', 4, -4)
	scrollFrame:SetPoint('BOTTOMRIGHT', -4, 4)

	local child = CreateFrame('Frame', nil, scrollFrame)
	child:SetSize(childWidth or (width or 700) - 24, 100)
	scrollFrame:SetScrollChild(child)

	local track = CreateFrame('Frame', nil, container, 'BackdropTemplate')
	track:SetPoint('TOPRIGHT', -4, -4)
	track:SetPoint('BOTTOMRIGHT', -4, 4)
	track:SetWidth(8)
	track:SetBackdrop({ bgFile = Widget.WHITE })
	track:SetBackdropColor(unpack(Theme.scrollbar.track))
	track:Hide()

	local thumb = Widget.New(container, 'Frame', nil, { bg = Theme.scrollbar.thumb, border = Theme.scrollbar.border, size = { 6, 40 } }).frame
	thumb:SetPoint('TOP', track, 'TOP', 0, 0)
	thumb:SetFrameLevel(track:GetFrameLevel() + 5)
	thumb:EnableMouse(true)
	thumb:SetMovable(true)
	thumb:SetHitRectInsets(-4, -4, 0, 0)
	thumb:Hide()
	thumb:SetScript('OnEnter', function() thumb:SetBackdropColor(unpack(Theme.scrollbar.thumbHover)) end)
	thumb:SetScript('OnLeave', function() thumb:SetBackdropColor(unpack(Theme.scrollbar.thumb)) end)

	local scrollLogic = Widget.ScrollLogic(scrollFrame, child, track, thumb, { draggable = true })
	local Refresh = scrollLogic.UpdateThumb

	container:EnableMouseWheel(true)
	container:SetScript('OnMouseWheel', function(_, delta)
		local range = math.max(0, child:GetHeight() - scrollFrame:GetHeight())
		local position = scrollFrame:GetVerticalScroll()
		local atEdge = (delta < 0 and position >= range - 1) or (delta > 0 and position <= 1)
		if range > 1 and not atEdge then
			scrollLogic.DoScroll(delta)
			return
		end

		local outer = OuterScrollBox(container)
		if outer then
			outer:GetScript('OnMouseWheel')(outer, delta)
		else
			scrollLogic.DoScroll(delta)
		end
	end)

	scrollFrame:SetScript('OnScrollRangeChanged', Refresh)
	scrollFrame:SetScript('OnSizeChanged', Refresh)
	child:SetScript('OnSizeChanged', Refresh)
	BUILib.Defer(Refresh)

	container.scrollFrame = scrollFrame
	container.child = child

	function container:SetChildHeight(newHeight)
		child:SetHeight(newHeight)
	end

	function container:ScrollToTop()
		scrollLogic.ScrollTo(0)
	end

	function container:UpdateScroll()
		Refresh()
	end

	return Widget.Wrap(container)
end
